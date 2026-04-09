from __future__ import annotations

import logging
import os
import re
import time
from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Any, Dict, Optional, Set

import cv2

from jetson_edge.camera import USBCamera
from jetson_edge.config import AppConfig
from jetson_edge.firebase_client import FirebaseRealtimeClient
from jetson_edge.model import ModelDecision, build_model_runtime


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def safe_id(value: str) -> str:
    return re.sub(r"[^a-zA-Z0-9_-]", "_", value)


@dataclass
class LiveSession:
    session_id: str
    round_name: str
    player_id: str
    player_name: str
    poomsae_id: str
    started_at: str
    major_error_events: int = 0
    major_error_units: int = 0
    captured_steps: Set[str] = field(default_factory=set)


class EdgeService:
    def __init__(self, config: AppConfig) -> None:
        self.logger = logging.getLogger(self.__class__.__name__)
        self.config = config

        self.firebase = FirebaseRealtimeClient(config)
        self.camera = USBCamera(
            device_index=config.camera.device_index,
            width=config.camera.width,
            height=config.camera.height,
            fps=config.camera.fps,
        )
        self.model = build_model_runtime(config)

        self.session: Optional[LiveSession] = None
        self.pending_start_signal: Optional[Dict[str, Any]] = None
        self.last_signal_timestamps: Dict[str, Optional[str]] = {
            "startSignal": None,
            "timerSignal": None,
            "resetSignal": None,
        }
        self.last_heartbeat_at = 0.0

        os.makedirs(self.config.output.local_buffer_dir, exist_ok=True)

    def run(self) -> None:
        self.camera.open()
        self.firebase.register_device()
        self.logger.info(
            "Jetson edge service started for room=%s device=%s view=%s",
            self.config.firebase.room_id,
            self.config.output.device_id,
            self.config.output.view,
        )

        while True:
            try:
                self._poll_control()
                self._heartbeat()

                if self.session is None:
                    time.sleep(0.25)
                    continue

                frame = self.camera.read()
                decision = self.model.process_frame(frame)
                if decision is not None:
                    self._handle_decision(frame, decision)

            except KeyboardInterrupt:
                self.logger.info("Shutting down edge service")
                self.camera.release()
                return
            except Exception as exc:
                self.logger.exception("Edge loop error: %s", exc)
                time.sleep(1.0)

    def _poll_control(self) -> None:
        state = self.firebase.get_control_state()
        for key in ("startSignal", "timerSignal", "resetSignal"):
            signal = state.get(key)
            if not isinstance(signal, dict):
                continue

            timestamp = signal.get("timestamp")
            if not timestamp or timestamp == self.last_signal_timestamps[key]:
                continue

            self.last_signal_timestamps[key] = str(timestamp)

            if key == "startSignal":
                self.pending_start_signal = signal
                self.logger.info("New start signal cached for player=%s", self._player_name(signal))
            elif key == "timerSignal":
                self._handle_timer_signal(signal)
            elif key == "resetSignal":
                self.logger.info("Reset signal received")
                self._end_session(reason="reset", write_score=False)

    def _handle_timer_signal(self, signal: Dict[str, Any]) -> None:
        action = str(signal.get("action", "")).lower()
        if action == "start":
            self._start_session(signal)
        elif action == "stop":
            self._end_session(reason="stop", write_score=True)

    def _start_session(self, timer_signal: Dict[str, Any]) -> None:
        round_name = str(timer_signal.get("round") or "firstRound")
        start_signal = self.pending_start_signal or {}
        player = start_signal.get("currentPlayer") if isinstance(start_signal.get("currentPlayer"), dict) else {}
        player_id = str(player.get("id") or "unknown_player")
        player_name = str(player.get("name") or "Unknown Player")
        poomsae_key = "poomsae02" if round_name == "secondRound" else "poomsae01"
        poomsae_id = str(start_signal.get(poomsae_key) or "poomsae_01")
        started_at = str(timer_signal.get("timestamp") or utc_now_iso())
        session_id = safe_id(
            f"{self.config.firebase.room_id}_{player_id}_{poomsae_id}_{round_name}_{started_at}"
        )

        self.session = LiveSession(
            session_id=session_id,
            round_name=round_name,
            player_id=player_id,
            player_name=player_name,
            poomsae_id=poomsae_id,
            started_at=started_at,
        )
        self.model.reset_session()

        self.firebase.start_session(
            {
                "sessionId": session_id,
                "roomId": self.config.firebase.room_id,
                "playerId": player_id,
                "playerName": player_name,
                "poomsaeId": poomsae_id,
                "round": round_name,
                "deviceId": self.config.output.device_id,
                "view": self.config.output.view,
                "startedAt": started_at,
                "status": "live",
            }
        )
        self.logger.info(
            "Live session started session_id=%s player=%s round=%s",
            session_id,
            player_name,
            round_name,
        )

    def _end_session(self, reason: str, write_score: bool) -> None:
        if self.session is None:
            return

        session = self.session
        accuracy_score = max(
            0.0,
            self.config.output.base_accuracy_score
            - (session.major_error_units * self.config.output.major_error_deduction),
        )
        presentation_score = self.config.output.base_presentation_score

        summary = {
            "sessionId": session.session_id,
            "roomId": self.config.firebase.room_id,
            "playerId": session.player_id,
            "playerName": session.player_name,
            "poomsaeId": session.poomsae_id,
            "round": session.round_name,
            "deviceId": self.config.output.device_id,
            "view": self.config.output.view,
            "reason": reason,
            "majorErrorEvents": session.major_error_events,
            "majorErrorUnits": session.major_error_units,
            "capturedSteps": sorted(session.captured_steps),
            "accuracyScore": round(accuracy_score, 2),
            "presentationScore": round(presentation_score, 2),
            "endedAt": utc_now_iso(),
            "status": "completed",
        }
        self.firebase.finalize_session(session.session_id, summary)

        if write_score and self.config.output.write_final_judge_score:
            self.firebase.write_ai_judge_score(
                round_name=session.round_name,
                accuracy_score=accuracy_score,
                presentation_score=presentation_score,
                metadata={
                    "sessionId": session.session_id,
                    "majorErrorEvents": session.major_error_events,
                    "majorErrorUnits": session.major_error_units,
                    "poomsaeId": session.poomsae_id,
                    "capturedSteps": sorted(session.captured_steps),
                },
            )

        self.logger.info(
            "Session finalized session_id=%s major_error_events=%s major_error_units=%s accuracy=%s presentation=%s",
            session.session_id,
            session.major_error_events,
            session.major_error_units,
            round(accuracy_score, 2),
            round(presentation_score, 2),
        )
        self.session = None

    def _handle_decision(self, frame, decision: ModelDecision) -> None:
        if self.session is None:
            return

        if decision.event_type == "major_error":
            self.session.major_error_events += 1
            self.session.major_error_units += max(1, decision.deduction_units)
            event_id = safe_id(f"major_{decision.label}_{utc_now_iso()}")
            self.firebase.publish_event(
                self.session.session_id,
                event_id,
                {
                    "sessionId": self.session.session_id,
                    "playerId": self.session.player_id,
                    "poomsaeId": self.session.poomsae_id,
                    "round": self.session.round_name,
                    "deviceId": self.config.output.device_id,
                    "view": self.config.output.view,
                    "eventType": "major_error",
                    "label": decision.label,
                    "expectedStep": decision.expected_step,
                    "reason": decision.reason,
                    "deductionUnits": decision.deduction_units,
                    "confidence": round(decision.confidence, 4),
                    "timestamp": utc_now_iso(),
                },
            )
            self.logger.info(
                "Major sequence error label=%s expected=%s reason=%s units=%s confidence=%.3f",
                decision.label,
                decision.expected_step,
                decision.reason,
                decision.deduction_units,
                decision.confidence,
            )
            return

        if decision.event_type == "step_capture":
            if decision.label in self.session.captured_steps:
                return

            image_path = self._save_snapshot(frame, decision.label)
            self.session.captured_steps.add(decision.label)
            event_id = safe_id(f"{decision.label}_{utc_now_iso()}")
            self.firebase.publish_event(
                self.session.session_id,
                event_id,
                {
                    "sessionId": self.session.session_id,
                    "playerId": self.session.player_id,
                    "playerName": self.session.player_name,
                    "poomsaeId": self.session.poomsae_id,
                    "round": self.session.round_name,
                    "deviceId": self.config.output.device_id,
                    "view": self.config.output.view,
                    "eventType": "step_capture",
                    "stepId": decision.label,
                    "expectedStep": decision.expected_step,
                    "reason": decision.reason,
                    "confidence": round(decision.confidence, 4),
                    "timestamp": utc_now_iso(),
                    "imagePath": image_path,
                },
            )
            self.logger.info(
                "Captured essential step step=%s expected=%s confidence=%.3f image=%s",
                decision.label,
                decision.expected_step,
                decision.confidence,
                image_path,
            )

    def _save_snapshot(self, frame, step_label: str) -> str:
        assert self.session is not None
        session_dir = os.path.join(self.config.output.local_buffer_dir, self.session.session_id)
        os.makedirs(session_dir, exist_ok=True)
        filename = f"{safe_id(step_label)}_{self.config.output.view}_{int(time.time() * 1000)}.jpg"
        image_path = os.path.join(session_dir, filename)
        cv2.imwrite(image_path, frame)
        return image_path

    def _heartbeat(self) -> None:
        now = time.monotonic()
        if now - self.last_heartbeat_at < self.config.output.heartbeat_interval_sec:
            return

        status = "live" if self.session is not None else "idle"
        current_session_id = self.session.session_id if self.session is not None else None
        self.firebase.heartbeat(status=status, current_session_id=current_session_id)
        self.last_heartbeat_at = now

    def _player_name(self, signal: Dict[str, Any]) -> str:
        player = signal.get("currentPlayer")
        if isinstance(player, dict):
            return str(player.get("name") or "Unknown Player")
        return "Unknown Player"

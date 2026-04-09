from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Dict, Optional, Set

import cv2
import numpy as np

from jetson_edge.config import AppConfig as EdgeAppConfig
from jetson_edge.model import ModelDecision, build_model_runtime
from realtime_api.config import RealtimeAPIConfig
from realtime_api.firebase_writer import FirebaseWriter
from realtime_api.storage import S3FrameStorage


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def safe_id(value: str) -> str:
    return "".join(ch if (ch.isalnum() or ch in "_-") else "_" for ch in value)


@dataclass
class SessionState:
    room_id: str
    session_id: str
    round_name: str
    player_id: str
    player_name: str
    poomsae_id: str
    started_at: str
    device_id: str
    view: str
    major_error_events: int = 0
    major_error_units: int = 0
    captured_steps: Set[str] = field(default_factory=set)


@dataclass
class ViewProcessor:
    view: str
    device_id: str
    runtime: object
    base_accuracy_score: float
    base_presentation_score: float
    major_error_deduction: float
    session: Optional[SessionState] = None


class RealtimeInferenceService:
    def __init__(self, config: RealtimeAPIConfig) -> None:
        self.config = config
        self.writer = FirebaseWriter(config)
        self.storage = S3FrameStorage(config.s3_bucket, config.s3_prefix)
        self.processors = self._build_processors(config)

    def _build_processors(self, config: RealtimeAPIConfig) -> Dict[str, ViewProcessor]:
        processors: Dict[str, ViewProcessor] = {}
        for path in [config.front_model_config_path, config.left_model_config_path]:
            edge_cfg = EdgeAppConfig.from_file(path)
            processors[edge_cfg.output.view] = ViewProcessor(
                view=edge_cfg.output.view,
                device_id=edge_cfg.output.device_id,
                runtime=build_model_runtime(edge_cfg),
                base_accuracy_score=edge_cfg.output.base_accuracy_score,
                base_presentation_score=edge_cfg.output.base_presentation_score,
                major_error_deduction=edge_cfg.output.major_error_deduction,
            )
        return processors

    def start_session(self, payload: Dict[str, str]) -> Dict[str, str]:
        processor = self._get_processor(payload["view"])
        processor.runtime.reset_session()
        processor.session = SessionState(
            room_id=payload["roomId"],
            session_id=payload["sessionId"],
            round_name=payload["round"],
            player_id=payload["playerId"],
            player_name=payload["playerName"],
            poomsae_id=payload["poomsaeId"],
            started_at=payload.get("startedAt") or utc_now_iso(),
            device_id=payload["deviceId"],
            view=payload["view"],
        )
        self.writer.start_session(
            processor.session.room_id,
            {
                "sessionId": processor.session.session_id,
                "roomId": processor.session.room_id,
                "playerId": processor.session.player_id,
                "playerName": processor.session.player_name,
                "poomsaeId": processor.session.poomsae_id,
                "round": processor.session.round_name,
                "deviceId": processor.session.device_id,
                "view": processor.session.view,
                "startedAt": processor.session.started_at,
                "status": "live",
                "source": "aws_realtime_api",
            }
        )
        return {"status": "started", "view": processor.view, "sessionId": processor.session.session_id}

    def stop_session(self, payload: Dict[str, str]) -> Dict[str, str]:
        processor = self._get_processor(payload["view"])
        if processor.session is None:
            return {"status": "ignored", "reason": "no_active_session", "view": processor.view}

        session = processor.session
        accuracy_score = max(
            0.0,
            processor.base_accuracy_score - (session.major_error_units * processor.major_error_deduction),
        )
        summary = {
            "sessionId": session.session_id,
            "roomId": session.room_id,
            "playerId": session.player_id,
            "playerName": session.player_name,
            "poomsaeId": session.poomsae_id,
            "round": session.round_name,
            "deviceId": session.device_id,
            "view": session.view,
            "reason": payload.get("reason") or "stop",
            "majorErrorEvents": session.major_error_events,
            "majorErrorUnits": session.major_error_units,
            "capturedSteps": sorted(session.captured_steps),
            "accuracyScore": round(accuracy_score, 2),
            "presentationScore": round(processor.base_presentation_score, 2),
            "endedAt": payload.get("endedAt") or utc_now_iso(),
            "status": "completed",
            "source": "aws_realtime_api",
        }
        self.writer.finalize_session(session.room_id, session.session_id, session.device_id, summary)
        processor.session = None
        return {"status": "stopped", "view": processor.view, "sessionId": session.session_id}

    def process_frame(self, payload: Dict[str, str], jpeg_bytes: bytes) -> Dict[str, str]:
        processor = self._get_processor(payload["view"])
        session = processor.session
        if session is None or session.session_id != payload["sessionId"]:
            raise ValueError("No active session for this view/session")

        frame = cv2.imdecode(np.frombuffer(jpeg_bytes, dtype=np.uint8), cv2.IMREAD_COLOR)
        if frame is None:
            raise ValueError("Could not decode JPEG frame")

        decision = processor.runtime.process_frame(frame)
        if decision is None:
            return {"status": "processed", "event": "none"}

        if decision.event_type == "major_error":
            session.major_error_events += 1
            session.major_error_units += max(1, decision.deduction_units)
            event_id = safe_id(f"major_{decision.label}_{utc_now_iso()}")
            self.writer.publish_event(
                session.room_id,
                session.session_id,
                event_id,
                {
                    "sessionId": session.session_id,
                    "playerId": session.player_id,
                    "poomsaeId": session.poomsae_id,
                    "round": session.round_name,
                    "deviceId": session.device_id,
                    "view": session.view,
                    "eventType": "major_error",
                    "label": decision.label,
                    "expectedStep": decision.expected_step,
                    "reason": decision.reason,
                    "deductionUnits": decision.deduction_units,
                    "confidence": round(decision.confidence, 4),
                    "timestamp": payload.get("timestamp") or utc_now_iso(),
                    "source": "aws_realtime_api",
                },
            )
            return {"status": "processed", "event": "major_error", "label": decision.label}

        session.captured_steps.add(decision.label)
        s3_uri = self.storage.upload_step_frame(
            session.room_id,
            session.session_id,
            session.view,
            decision.label,
            jpeg_bytes,
        )
        event_id = safe_id(f"step_{decision.label}_{utc_now_iso()}")
        self.writer.publish_event(
            session.room_id,
            session.session_id,
            event_id,
            {
                "sessionId": session.session_id,
                "playerId": session.player_id,
                "poomsaeId": session.poomsae_id,
                "round": session.round_name,
                "deviceId": session.device_id,
                "view": session.view,
                "eventType": "step_capture",
                "stepId": decision.label,
                "reason": decision.reason,
                "confidence": round(decision.confidence, 4),
                "timestamp": payload.get("timestamp") or utc_now_iso(),
                "imageUrl": s3_uri,
                "source": "aws_realtime_api",
            },
        )
        return {"status": "processed", "event": "step_capture", "label": decision.label, "imageUrl": s3_uri}

    def health(self) -> Dict[str, object]:
        return {
            "status": "ok",
            "views": sorted(self.processors.keys()),
            "activeSessions": {
                view: processor.session.session_id if processor.session else None
                for view, processor in self.processors.items()
            },
        }

    def _get_processor(self, view: str) -> ViewProcessor:
        if view not in self.processors:
            raise ValueError(f"Unsupported view: {view}")
        return self.processors[view]

from __future__ import annotations

import logging
from datetime import datetime, timezone
from typing import Any, Dict, Optional

import firebase_admin
from firebase_admin import credentials, db

from jetson_edge.config import AppConfig


class FirebaseRealtimeClient:
    def __init__(self, config: AppConfig) -> None:
        self.logger = logging.getLogger(self.__class__.__name__)
        self.config = config
        self.room_id = config.firebase.room_id
        self.device_id = config.output.device_id

        if not firebase_admin._apps:
            cred = credentials.Certificate(config.firebase.service_account_path)
            firebase_admin.initialize_app(
                cred,
                {"databaseURL": config.firebase.database_url},
            )

    def _timestamp(self) -> str:
        return datetime.now(timezone.utc).replace(microsecond=0).isoformat()

    def register_device(self) -> None:
        payload = {
            "deviceId": self.device_id,
            "view": self.config.output.view,
            "status": "idle",
            "lastSeen": self._timestamp(),
            "currentSessionId": None,
        }
        db.reference(f"rooms/{self.room_id}/edgeDevices/{self.device_id}").update(payload)

    def heartbeat(self, status: str, current_session_id: Optional[str]) -> None:
        payload = {
            "deviceId": self.device_id,
            "view": self.config.output.view,
            "status": status,
            "lastSeen": self._timestamp(),
            "currentSessionId": current_session_id,
        }
        db.reference(f"rooms/{self.room_id}/edgeDevices/{self.device_id}").update(payload)

    def get_control_state(self) -> Dict[str, Any]:
        base = f"rooms/{self.room_id}"
        return {
            "startSignal": db.reference(f"{base}/startSignal").get(),
            "timerSignal": db.reference(f"{base}/timerSignal").get(),
            "resetSignal": db.reference(f"{base}/resetSignal").get(),
        }

    def start_session(self, payload: Dict[str, Any]) -> None:
        db.reference(f"rooms/{self.room_id}/ai/currentSession").set(payload)

    def publish_event(self, session_id: str, event_id: str, payload: Dict[str, Any]) -> None:
        db.reference(f"rooms/{self.room_id}/ai/events/{session_id}/{event_id}").set(payload)

    def finalize_session(self, session_id: str, payload: Dict[str, Any]) -> None:
        db.reference(f"rooms/{self.room_id}/ai/deviceScores/{session_id}/{self.device_id}").set(payload)
        db.reference(f"rooms/{self.room_id}/ai/events/{session_id}/sessionSummary/{self.device_id}").set(payload)
        db.reference(f"rooms/{self.room_id}/ai/currentSession").delete()

    def write_ai_judge_score(
        self,
        round_name: str,
        accuracy_score: float,
        presentation_score: float,
        metadata: Dict[str, Any],
    ) -> None:
        if round_name == "secondRound":
            score_path = self.config.output.second_round_score_path
        else:
            score_path = self.config.output.first_round_score_path

        payload = {
            "Acc": round(accuracy_score, 2),
            "Pres": round(presentation_score, 2),
            "source": "jetson_ai",
            "deviceId": self.device_id,
            "view": self.config.output.view,
            "updatedAt": self._timestamp(),
            "meta": metadata,
        }
        db.reference(score_path).set(payload)

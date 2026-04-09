from __future__ import annotations

import logging
from datetime import datetime, timezone
from typing import Any, Dict

import firebase_admin
from firebase_admin import credentials, db

from realtime_api.config import RealtimeAPIConfig


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


class FirebaseWriter:
    def __init__(self, config: RealtimeAPIConfig) -> None:
        self.logger = logging.getLogger(self.__class__.__name__)
        self.config = config

        if not firebase_admin._apps:
            cred = credentials.Certificate(config.firebase_service_account_path)
            firebase_admin.initialize_app(
                cred,
                {"databaseURL": config.firebase_database_url},
            )

    def start_session(self, room_id: str, payload: Dict[str, Any]) -> None:
        db.reference(f"rooms/{room_id}/ai/currentSession").set(payload)

    def publish_event(self, room_id: str, session_id: str, event_id: str, payload: Dict[str, Any]) -> None:
        db.reference(f"rooms/{room_id}/ai/events/{session_id}/{event_id}").set(payload)

    def finalize_session(self, room_id: str, session_id: str, device_id: str, payload: Dict[str, Any]) -> None:
        db.reference(f"rooms/{room_id}/ai/deviceScores/{session_id}/{device_id}").set(payload)
        db.reference(f"rooms/{room_id}/ai/events/{session_id}/sessionSummary/{device_id}").set(payload)
        db.reference(f"rooms/{room_id}/ai/currentSession").delete()

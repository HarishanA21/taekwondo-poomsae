from __future__ import annotations

import json
import os
import tempfile
from dataclasses import dataclass
from pathlib import Path


@dataclass
class RealtimeAPIConfig:
    firebase_database_url: str
    firebase_service_account_path: str
    firebase_room_id: str
    s3_bucket: str
    s3_prefix: str
    api_key: str
    front_model_config_path: str
    left_model_config_path: str

    @classmethod
    def from_env(cls) -> "RealtimeAPIConfig":
        return cls(
            firebase_database_url=_require("FIREBASE_DATABASE_URL"),
            firebase_service_account_path=_resolve_service_account_path(),
            firebase_room_id=os.getenv("FIREBASE_ROOM_ID", ""),
            s3_bucket=_require("AWS_S3_BUCKET"),
            s3_prefix=os.getenv("AWS_S3_PREFIX", "poomsae-realtime"),
            api_key=os.getenv("REALTIME_API_KEY", ""),
            front_model_config_path=os.getenv("FRONT_MODEL_CONFIG_PATH", "jetson_edge/configs/front_view.json"),
            left_model_config_path=os.getenv("LEFT_MODEL_CONFIG_PATH", "jetson_edge/configs/left_view.json"),
        )


def _require(name: str) -> str:
    value = os.getenv(name)
    if value is None or not value.strip():
        raise ValueError(f"Missing required environment variable: {name}")
    return value


def _resolve_service_account_path() -> str:
    direct = os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH") or os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
    if direct:
        return direct

    raw_json = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON")
    if not raw_json:
        raise ValueError(
            "Missing Firebase credentials. Set FIREBASE_SERVICE_ACCOUNT_PATH, "
            "GOOGLE_APPLICATION_CREDENTIALS, or FIREBASE_SERVICE_ACCOUNT_JSON."
        )

    parsed = json.loads(raw_json)
    temp_path = Path(tempfile.gettempdir()) / "firebase-service-account.json"
    temp_path.write_text(json.dumps(parsed), encoding="utf-8")
    os.chmod(temp_path, 0o600)
    return str(temp_path)

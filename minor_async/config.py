from __future__ import annotations

import base64
import json
import os
import tempfile
from dataclasses import dataclass
from pathlib import Path


@dataclass
class FirebaseConfig:
    database_url: str
    service_account_path: str
    room_id: str = ""


@dataclass
class AsyncMinorConfig:
    firebase: FirebaseConfig
    manifest_table: str
    queue_url: str
    expected_views: tuple[str, ...]

    @classmethod
    def from_env(cls) -> "AsyncMinorConfig":
        return cls(
            firebase=FirebaseConfig(
                database_url=_require("FIREBASE_DATABASE_URL"),
                service_account_path=_resolve_service_account_path(),
                room_id=os.getenv("FIREBASE_ROOM_ID", ""),
            ),
            manifest_table=_require("MINOR_MANIFEST_TABLE"),
            queue_url=_require("MINOR_STEP_QUEUE_URL"),
            expected_views=tuple(_csv_env("MINOR_EXPECTED_VIEWS", ["front", "back", "left", "right"])),
        )


def _require(name: str) -> str:
    value = os.getenv(name)
    if value is None or not value.strip():
        raise ValueError(f"Missing required environment variable: {name}")
    return value


def _csv_env(name: str, default: list[str]) -> list[str]:
    value = os.getenv(name)
    if not value:
        return list(default)
    return [part.strip() for part in value.split(",") if part.strip()]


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

    resolved_json = _resolve_secret_reference(raw_json)
    try:
        parsed = json.loads(resolved_json)
    except json.JSONDecodeError as exc:
        raise ValueError(
            "FIREBASE_SERVICE_ACCOUNT_JSON must be a JSON blob or a Secrets Manager ARN."
        ) from exc

    temp_path = Path(tempfile.gettempdir()) / "firebase-service-account.json"
    temp_path.write_text(json.dumps(parsed), encoding="utf-8")
    os.chmod(temp_path, 0o600)
    return str(temp_path)


def _resolve_secret_reference(value: str) -> str:
    candidate = value.strip()
    if candidate.startswith("{"):
        return candidate

    if candidate.startswith("arn:aws:secretsmanager:"):
        import boto3

        response = boto3.client("secretsmanager").get_secret_value(SecretId=candidate)
        secret_string = response.get("SecretString")
        if isinstance(secret_string, str) and secret_string.strip():
            return secret_string

        secret_binary = response.get("SecretBinary")
        if secret_binary:
            if isinstance(secret_binary, (bytes, bytearray)):
                try:
                    return bytes(secret_binary).decode("utf-8")
                except UnicodeDecodeError:
                    return base64.b64decode(secret_binary).decode("utf-8")
            return base64.b64decode(str(secret_binary)).decode("utf-8")

        raise ValueError("Secrets Manager returned an empty value for FIREBASE_SERVICE_ACCOUNT_JSON.")

    return candidate

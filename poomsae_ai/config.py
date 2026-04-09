from __future__ import annotations

import json
import os
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Dict, List, Optional


@dataclass
class FirebaseConfig:
    database_url: str
    service_account_path: str
    room_id: str = ""
    room_binding_path: str = ""


@dataclass
class AggregatorConfig:
    poll_interval_sec: float = 1.0
    step_processing_mode: str = "direct"
    expected_views: List[str] = field(default_factory=lambda: ["front", "back", "left", "right"])
    required_views_count: int = 4
    min_views_after_timeout: int = 2
    bundle_timeout_sec: float = 2.5
    finalize_wait_sec: float = 5.0
    expected_device_summaries: int = 4
    major_error_quorum: int = 2
    base_accuracy_score: float = 4.0
    base_presentation_score: float = 6.0
    major_error_deduction: float = 0.3
    minor_total_deduction: float = 0.1
    first_round_score_path: str = "judges/poomsae1_left/Judge05"
    second_round_score_path: str = "judges/poomsae2_right/Judge05"
    write_final_judge_score: bool = True


@dataclass
class AppConfig:
    firebase: FirebaseConfig
    aggregator: AggregatorConfig

    @classmethod
    def from_file(cls, path: str) -> "AppConfig":
        data = json.loads(Path(path).read_text(encoding="utf-8"))
        return cls.from_mapping(data)

    @classmethod
    def from_mapping(cls, data: Dict[str, Any]) -> "AppConfig":
        firebase_data = dict(data.get("firebase") or {})
        aggregator_data = dict(data.get("aggregator") or {})
        firebase = FirebaseConfig(**firebase_data)
        aggregator = AggregatorConfig(**aggregator_data)
        return cls(firebase=firebase, aggregator=aggregator)

    @classmethod
    def from_env(cls) -> "AppConfig":
        firebase_data = {
            "database_url": _require_env("FIREBASE_DATABASE_URL"),
            "service_account_path": _resolve_service_account_path(),
            "room_id": os.getenv("FIREBASE_ROOM_ID", ""),
            "room_binding_path": os.getenv("FIREBASE_ROOM_BINDING_PATH", ""),
        }
        aggregator_data = {
            "poll_interval_sec": _env_float("AGG_POLL_INTERVAL_SEC", 1.0),
            "step_processing_mode": os.getenv("AGG_STEP_PROCESSING_MODE", "direct"),
            "expected_views": _env_list("AGG_EXPECTED_VIEWS", ["front", "back", "left", "right"]),
            "required_views_count": _env_int("AGG_REQUIRED_VIEWS_COUNT", 4),
            "min_views_after_timeout": _env_int("AGG_MIN_VIEWS_AFTER_TIMEOUT", 2),
            "bundle_timeout_sec": _env_float("AGG_BUNDLE_TIMEOUT_SEC", 2.5),
            "finalize_wait_sec": _env_float("AGG_FINALIZE_WAIT_SEC", 5.0),
            "expected_device_summaries": _env_int("AGG_EXPECTED_DEVICE_SUMMARIES", 4),
            "major_error_quorum": _env_int("AGG_MAJOR_ERROR_QUORUM", 2),
            "base_accuracy_score": _env_float("AGG_BASE_ACCURACY_SCORE", 4.0),
            "base_presentation_score": _env_float("AGG_BASE_PRESENTATION_SCORE", 6.0),
            "major_error_deduction": _env_float("AGG_MAJOR_ERROR_DEDUCTION", 0.3),
            "minor_total_deduction": _env_float("AGG_MINOR_TOTAL_DEDUCTION", 0.1),
            "first_round_score_path": os.getenv("AGG_FIRST_ROUND_SCORE_PATH", "judges/poomsae1_left/Judge05"),
            "second_round_score_path": os.getenv("AGG_SECOND_ROUND_SCORE_PATH", "judges/poomsae2_right/Judge05"),
            "write_final_judge_score": _env_bool("AGG_WRITE_FINAL_JUDGE_SCORE", True),
        }
        return cls.from_mapping({"firebase": firebase_data, "aggregator": aggregator_data})

    @classmethod
    def load(cls, path: Optional[str]) -> "AppConfig":
        if path:
            data = json.loads(Path(path).read_text(encoding="utf-8"))
            data = _apply_env_overrides(data)
            return cls.from_mapping(data)
        return cls.from_env()


def _apply_env_overrides(data: Dict[str, Any]) -> Dict[str, Any]:
    merged = {
        "firebase": dict(data.get("firebase") or {}),
        "aggregator": dict(data.get("aggregator") or {}),
    }

    if os.getenv("FIREBASE_DATABASE_URL"):
        merged["firebase"]["database_url"] = os.environ["FIREBASE_DATABASE_URL"]
    if os.getenv("FIREBASE_ROOM_ID"):
        merged["firebase"]["room_id"] = os.environ["FIREBASE_ROOM_ID"]
    if os.getenv("FIREBASE_ROOM_BINDING_PATH"):
        merged["firebase"]["room_binding_path"] = os.environ["FIREBASE_ROOM_BINDING_PATH"]

    service_account_path = _resolve_service_account_path(optional=True)
    if service_account_path:
        merged["firebase"]["service_account_path"] = service_account_path

    env_overrides = {
        "AGG_POLL_INTERVAL_SEC": ("poll_interval_sec", _env_float),
        "AGG_REQUIRED_VIEWS_COUNT": ("required_views_count", _env_int),
        "AGG_MIN_VIEWS_AFTER_TIMEOUT": ("min_views_after_timeout", _env_int),
        "AGG_BUNDLE_TIMEOUT_SEC": ("bundle_timeout_sec", _env_float),
        "AGG_FINALIZE_WAIT_SEC": ("finalize_wait_sec", _env_float),
        "AGG_EXPECTED_DEVICE_SUMMARIES": ("expected_device_summaries", _env_int),
        "AGG_MAJOR_ERROR_QUORUM": ("major_error_quorum", _env_int),
        "AGG_BASE_ACCURACY_SCORE": ("base_accuracy_score", _env_float),
        "AGG_BASE_PRESENTATION_SCORE": ("base_presentation_score", _env_float),
        "AGG_MAJOR_ERROR_DEDUCTION": ("major_error_deduction", _env_float),
        "AGG_MINOR_TOTAL_DEDUCTION": ("minor_total_deduction", _env_float),
        "AGG_WRITE_FINAL_JUDGE_SCORE": ("write_final_judge_score", _env_bool),
    }

    for env_name, (field_name, parser) in env_overrides.items():
        if os.getenv(env_name) is not None:
            merged["aggregator"][field_name] = parser(env_name, merged["aggregator"].get(field_name))

    if os.getenv("AGG_EXPECTED_VIEWS"):
        merged["aggregator"]["expected_views"] = _env_list(
            "AGG_EXPECTED_VIEWS",
            merged["aggregator"].get("expected_views") or ["front", "back", "left", "right"],
        )
    if os.getenv("AGG_STEP_PROCESSING_MODE"):
        merged["aggregator"]["step_processing_mode"] = os.environ["AGG_STEP_PROCESSING_MODE"]
    if os.getenv("AGG_FIRST_ROUND_SCORE_PATH"):
        merged["aggregator"]["first_round_score_path"] = os.environ["AGG_FIRST_ROUND_SCORE_PATH"]
    if os.getenv("AGG_SECOND_ROUND_SCORE_PATH"):
        merged["aggregator"]["second_round_score_path"] = os.environ["AGG_SECOND_ROUND_SCORE_PATH"]

    return merged


def _require_env(name: str) -> str:
    value = os.getenv(name)
    if value is None or not value.strip():
        raise ValueError(f"Missing required environment variable: {name}")
    return value


def _env_bool(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


def _env_int(name: str, default: int) -> int:
    value = os.getenv(name)
    if value is None or value == "":
        return default
    return int(value)


def _env_float(name: str, default: float) -> float:
    value = os.getenv(name)
    if value is None or value == "":
        return default
    return float(value)


def _env_list(name: str, default: List[str]) -> List[str]:
    value = os.getenv(name)
    if value is None or not value.strip():
        return list(default)
    return [item.strip() for item in value.split(",") if item.strip()]


def _resolve_service_account_path(optional: bool = False) -> Optional[str]:
    direct_path = os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH") or os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
    if direct_path:
        return direct_path

    json_blob = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON")
    if json_blob:
        parsed = json.loads(json_blob)
        temp_dir = Path(tempfile.gettempdir())
        temp_dir.mkdir(parents=True, exist_ok=True)
        target = temp_dir / "firebase-service-account.json"
        target.write_text(json.dumps(parsed), encoding="utf-8")
        os.chmod(target, 0o600)
        return str(target)

    if optional:
        return None
    raise ValueError(
        "Missing Firebase credentials. Set FIREBASE_SERVICE_ACCOUNT_PATH, "
        "GOOGLE_APPLICATION_CREDENTIALS, or FIREBASE_SERVICE_ACCOUNT_JSON."
    )

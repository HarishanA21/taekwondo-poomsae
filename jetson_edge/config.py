from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List


@dataclass
class FirebaseConfig:
    database_url: str
    service_account_path: str
    room_id: str


@dataclass
class CameraConfig:
    device_index: int
    width: int
    height: int
    fps: int


@dataclass
class ModelConfig:
    model_path: str
    runtime: str = "pose_sequence"
    label_map_path: str = ""
    input_width: int = 224
    input_height: int = 224
    sequence_length: int = 40
    feature_dim: int = 99
    frame_stride: int = 3
    confidence_threshold: float = 0.3
    essential_steps: List[str] = field(default_factory=list)
    wrong_sequence_labels: List[str] = field(default_factory=list)
    label_map: Dict[int, str] = field(default_factory=dict)
    expected_sequence: List[str] = field(default_factory=list)
    ignored_labels: List[str] = field(default_factory=lambda: ["neutral", "start"])
    smoothing_window: int = 5
    stability_required: int = 2
    target_threshold: float = 0.4
    skip_threshold: float = 0.8
    mediapipe_model_complexity: int = 1
    min_detection_confidence: float = 0.5
    min_tracking_confidence: float = 0.5


@dataclass
class OutputConfig:
    device_id: str
    view: str
    heartbeat_interval_sec: float
    local_buffer_dir: str
    judge_slot: str
    write_final_judge_score: bool
    first_round_score_path: str
    second_round_score_path: str
    base_accuracy_score: float
    base_presentation_score: float
    major_error_deduction: float


@dataclass
class AppConfig:
    firebase: FirebaseConfig
    camera: CameraConfig
    model: ModelConfig
    output: OutputConfig

    @classmethod
    def from_file(cls, path: str) -> "AppConfig":
        data = json.loads(Path(path).read_text(encoding="utf-8"))

        firebase = FirebaseConfig(**data["firebase"])
        camera = CameraConfig(**data["camera"])

        model_data = data["model"].copy()
        model_data["label_map"] = {
            int(key): value for key, value in model_data.get("label_map", {}).items()
        }
        model = ModelConfig(**model_data)

        output = OutputConfig(**data["output"])
        return cls(firebase=firebase, camera=camera, model=model, output=output)

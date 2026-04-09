from __future__ import annotations

import json
import time
from collections import deque
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional

import cv2
import mediapipe as mp
import numpy as np
import tensorflow as tf

from jetson_edge.config import AppConfig, ModelConfig


@dataclass
class ModelDecision:
    event_type: str
    label: str
    confidence: float
    expected_step: Optional[str] = None
    reason: str = ""
    deduction_units: int = 0
    scores: List[float] = field(default_factory=list)


class BaseModelRuntime:
    def reset_session(self) -> None:
        raise NotImplementedError

    def process_frame(self, frame_bgr: np.ndarray) -> Optional[ModelDecision]:
        raise NotImplementedError


class ImageClassificationRuntime(BaseModelRuntime):
    def __init__(self, config: ModelConfig) -> None:
        self.config = config
        self.label_map = dict(config.label_map)
        self.model = _ModelBackend(config.model_path)

    def reset_session(self) -> None:
        return

    def process_frame(self, frame_bgr: np.ndarray) -> Optional[ModelDecision]:
        image = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
        image = cv2.resize(image, (self.config.input_width, self.config.input_height))
        image = image.astype("float32") / 255.0
        batch = np.expand_dims(image, axis=0)
        scores = self.model.predict(batch)

        class_index = int(np.argmax(scores))
        confidence = float(scores[class_index])
        label = self.label_map.get(class_index, f"class_{class_index}")

        if confidence < self.config.confidence_threshold:
            return None
        if label in self.config.wrong_sequence_labels:
            return ModelDecision(
                event_type="major_error",
                label=label,
                confidence=confidence,
                reason="wrong_sequence_label",
                deduction_units=1,
                scores=scores.astype(float).tolist(),
            )
        if label in self.config.essential_steps:
            return ModelDecision(
                event_type="step_capture",
                label=label,
                confidence=confidence,
                reason="image_classifier_step",
                scores=scores.astype(float).tolist(),
            )
        return None


class PoseSequenceRuntime(BaseModelRuntime):
    LHIP = 23
    RHIP = 24
    NOSE = 0
    FEET = [27, 28, 29, 30, 31, 32]

    def __init__(self, config: ModelConfig) -> None:
        self.config = config
        self.label_map = self._load_label_map(config)
        self.expected_sequence = (
            list(config.expected_sequence)
            if config.expected_sequence
            else [f"step{i}" for i in range(1, 22)]
        )
        self.ignored_labels = set(config.ignored_labels)
        self.model = _ModelBackend(config.model_path)
        self.pose = mp.solutions.pose.Pose(
            model_complexity=config.mediapipe_model_complexity,
            smooth_landmarks=True,
            min_detection_confidence=config.min_detection_confidence,
            min_tracking_confidence=config.min_tracking_confidence,
        )
        self.reset_session()

    def reset_session(self) -> None:
        self.sequence_buffer = deque(maxlen=self.config.sequence_length)
        self.prediction_smooth = deque(maxlen=self.config.smoothing_window)
        self.frame_counter = 0
        self.stage_idx = 0
        self.last_detected_label: Optional[str] = None
        self.consecutive_count = 0
        self.last_event_signature: Optional[str] = None
        self.last_event_time = 0.0

    def process_frame(self, frame_bgr: np.ndarray) -> Optional[ModelDecision]:
        features = self._extract_pose_features(frame_bgr)
        if features is None:
            return None

        self.sequence_buffer.append(features)
        self.frame_counter += 1
        if len(self.sequence_buffer) < self.config.sequence_length:
            return None
        if self.frame_counter % self.config.frame_stride != 0:
            return None

        batch = np.asarray(self.sequence_buffer, dtype=np.float32)[None, ...]
        scores = self.model.predict(batch)
        self.prediction_smooth.append(scores)
        avg_scores = np.mean(self.prediction_smooth, axis=0)

        class_index = int(np.argmax(avg_scores))
        confidence = float(avg_scores[class_index])
        label = self.label_map.get(class_index, f"class_{class_index}")

        if label == self.last_detected_label:
            self.consecutive_count += 1
        else:
            self.last_detected_label = label
            self.consecutive_count = 1

        if confidence < self.config.confidence_threshold:
            return None
        if label in self.ignored_labels:
            return None
        if self.consecutive_count < self.config.stability_required:
            return None
        if self.stage_idx >= len(self.expected_sequence):
            return None

        expected_step = self.expected_sequence[self.stage_idx]
        if label == expected_step and confidence >= self.config.target_threshold:
            self.stage_idx += 1
            return ModelDecision(
                event_type="step_capture",
                label=label,
                confidence=confidence,
                expected_step=expected_step,
                reason="expected_step",
                scores=avg_scores.astype(float).tolist(),
            )

        try:
            detected_idx = self.expected_sequence.index(label)
        except ValueError:
            detected_idx = -1

        if detected_idx > self.stage_idx and confidence >= self.config.skip_threshold:
            missed_steps = detected_idx - self.stage_idx
            if missed_steps <= 2:
                signature = f"missed:{expected_step}:{label}:{detected_idx}"
                if self._should_emit(signature):
                    self.stage_idx = detected_idx
                    return ModelDecision(
                        event_type="major_error",
                        label=label,
                        confidence=confidence,
                        expected_step=expected_step,
                        reason="missed_steps",
                        deduction_units=missed_steps,
                        scores=avg_scores.astype(float).tolist(),
                    )
            else:
                signature = f"wrong:{expected_step}:{label}"
                if self._should_emit(signature):
                    return ModelDecision(
                        event_type="major_error",
                        label=label,
                        confidence=confidence,
                        expected_step=expected_step,
                        reason="wrong_order",
                        deduction_units=1,
                        scores=avg_scores.astype(float).tolist(),
                    )
        return None

    def _load_label_map(self, config: ModelConfig) -> Dict[int, str]:
        if config.label_map:
            return dict(config.label_map)
        if not config.label_map_path:
            raise ValueError("pose_sequence runtime requires model.label_map_path")
        data = json.loads(Path(config.label_map_path).read_text(encoding="utf-8"))
        return {int(key): value for key, value in data["id_to_label"].items()}

    def _extract_pose_features(self, frame_bgr: np.ndarray) -> Optional[np.ndarray]:
        rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
        result = self.pose.process(rgb)
        if not result.pose_landmarks:
            return None

        points = np.array(
            [[lm.x, lm.y, lm.z] for lm in result.pose_landmarks.landmark],
            dtype=np.float32,
        )
        root = (points[self.LHIP] + points[self.RHIP]) / 2.0
        centered = points - root
        feet_points = points[self.FEET]
        bottom = feet_points[np.argmax(feet_points[:, 1])]
        height = np.linalg.norm(points[self.NOSE] - bottom)
        if height < 1e-6:
            height = 1.0
        normalized = (centered / height).reshape(-1)
        return normalized.astype(np.float32)

    def _should_emit(self, signature: str) -> bool:
        now = time.monotonic()
        if signature == self.last_event_signature and (now - self.last_event_time) < 1.0:
            return False
        self.last_event_signature = signature
        self.last_event_time = now
        return True


class _ModelBackend:
    def __init__(self, model_path: str) -> None:
        self.model_path = model_path
        suffix = Path(model_path).suffix.lower()
        self.kind = suffix or "saved_model"
        self.model = None
        self.infer = None
        self.input_details = None
        self.output_details = None

        if suffix in {".h5", ".keras"}:
            self.kind = "keras"
            self.model = tf.keras.models.load_model(model_path, compile=False)
        elif suffix == ".tflite":
            self.kind = "tflite"
            interpreter = tf.lite.Interpreter(model_path=model_path)
            interpreter.allocate_tensors()
            self.model = interpreter
            self.input_details = interpreter.get_input_details()
            self.output_details = interpreter.get_output_details()
        elif suffix == ".onnx":
            self.kind = "onnx"
            try:
                import onnxruntime as ort
            except ImportError as exc:
                raise RuntimeError(
                    "ONNX model selected but onnxruntime is not installed"
                ) from exc
            self.model = ort.InferenceSession(model_path, providers=["CPUExecutionProvider"])
        else:
            self.kind = "saved_model"
            self.model = tf.saved_model.load(model_path)
            signatures = getattr(self.model, "signatures", {})
            if "serving_default" in signatures:
                self.infer = signatures["serving_default"]
            elif signatures:
                self.infer = next(iter(signatures.values()))
            else:
                raise RuntimeError("SavedModel does not expose an inference signature")

    def predict(self, batch: np.ndarray) -> np.ndarray:
        if self.kind == "keras":
            scores = self.model.predict(batch, verbose=0)
            return np.asarray(scores).squeeze()

        if self.kind == "tflite":
            self.model.set_tensor(self.input_details[0]["index"], batch.astype(np.float32))
            self.model.invoke()
            scores = self.model.get_tensor(self.output_details[0]["index"])
            return np.asarray(scores).squeeze()

        if self.kind == "onnx":
            input_name = self.model.get_inputs()[0].name
            scores = self.model.run(None, {input_name: batch.astype(np.float32)})[0]
            return np.asarray(scores).squeeze()

        outputs = self.infer(tf.convert_to_tensor(batch.astype(np.float32)))
        first_output = next(iter(outputs.values()))
        return np.asarray(first_output.numpy()).squeeze()


def build_model_runtime(config: AppConfig) -> BaseModelRuntime:
    if config.model.runtime == "image_classifier":
        return ImageClassificationRuntime(config.model)
    return PoseSequenceRuntime(config.model)

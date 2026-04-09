from __future__ import annotations

import io
import json
import logging
import os
import urllib.request
from dataclasses import asdict, dataclass, field
from typing import Dict, List, Optional
from urllib.parse import urlparse

import cv2
import mediapipe as mp
import numpy as np

from poomsae_ai.geometry import angle, distance, midpoint, safe_ratio
from poomsae_ai.poomsae_one_rules import POOMSAE_ONE_RULE_SET
from poomsae_ai.rules import MetricRule, StepRule, normalize_poomsae_id


LEFT_SHOULDER = 11
RIGHT_SHOULDER = 12
LEFT_ELBOW = 13
RIGHT_ELBOW = 14
LEFT_WRIST = 15
RIGHT_WRIST = 16
LEFT_HIP = 23
RIGHT_HIP = 24
LEFT_KNEE = 25
RIGHT_KNEE = 26
LEFT_ANKLE = 27
RIGHT_ANKLE = 28
NOSE = 0


@dataclass
class CheckResult:
    name: str
    passed: bool
    detail: str
    view: str
    critical: bool = False


@dataclass
class PoseObservation:
    view: str
    image_ref: str
    visibility: float
    body_height: float
    image_points: List[tuple[float, float]]


@dataclass
class StepEvaluation:
    poomsae_id: str
    step_id: str
    description: str
    technique: str
    stance: str
    acting_side: str
    views_received: List[str]
    pose_detected_views: List[str]
    missing_views: List[str]
    confidence: float
    checks: List[CheckResult] = field(default_factory=list)
    minor_error_detected: bool = False
    deduction: float = 0.0
    notes: List[str] = field(default_factory=list)

    def to_dict(self) -> Dict[str, object]:
        return {
            "poomsaeId": self.poomsae_id,
            "stepId": self.step_id,
            "description": self.description,
            "technique": self.technique,
            "stance": self.stance,
            "actingSide": self.acting_side,
            "viewsReceived": self.views_received,
            "poseDetectedViews": self.pose_detected_views,
            "missingViews": self.missing_views,
            "confidence": round(self.confidence, 4),
            "minorErrorDetected": self.minor_error_detected,
            "deduction": round(self.deduction, 4),
            "notes": self.notes,
            "checks": [asdict(check) for check in self.checks],
        }


class PoomsaeCloudScorer:
    def __init__(self) -> None:
        self.logger = logging.getLogger(self.__class__.__name__)
        self.pose = self._create_pose(self._resolve_model_complexity())
        # Front-view metric tolerances reduce false positives caused by slight camera/perspective drift.
        self.front_ratio_tolerance = self._resolve_front_tolerance(
            "POOMSAE_FRONT_RATIO_TOLERANCE",
            0.04,
            minimum=0.0,
            maximum=0.25,
        )
        self.front_angle_tolerance = self._resolve_front_tolerance(
            "POOMSAE_FRONT_ANGLE_TOLERANCE_DEG",
            8.0,
            minimum=0.0,
            maximum=45.0,
        )

    def _resolve_model_complexity(self) -> int:
        raw_value = os.getenv("POOMSAE_POSE_MODEL_COMPLEXITY", "1")
        try:
            model_complexity = int(raw_value)
        except ValueError:
            self.logger.warning(
                "Invalid POOMSAE_POSE_MODEL_COMPLEXITY=%s, falling back to 1",
                raw_value,
            )
            model_complexity = 1
        return max(0, min(model_complexity, 2))

    def _resolve_front_tolerance(
        self,
        env_name: str,
        default: float,
        *,
        minimum: float,
        maximum: float,
    ) -> float:
        raw_value = os.getenv(env_name)
        if raw_value is None or raw_value.strip() == "":
            return default
        try:
            value = float(raw_value)
        except ValueError:
            self.logger.warning("Invalid %s=%s, falling back to %.3f", env_name, raw_value, default)
            return default
        return max(minimum, min(value, maximum))

    def _create_pose(self, requested_complexity: int):
        candidates: List[int] = []
        for complexity in (requested_complexity, 1, 0):
            if complexity not in candidates:
                candidates.append(complexity)

        last_error: Optional[Exception] = None
        for complexity in candidates:
            try:
                pose = mp.solutions.pose.Pose(
                    static_image_mode=True,
                    model_complexity=complexity,
                    min_detection_confidence=0.5,
                    min_tracking_confidence=0.5,
                )
                if complexity != requested_complexity:
                    self.logger.warning(
                        "Falling back pose model_complexity from %s to %s",
                        requested_complexity,
                        complexity,
                    )
                return pose
            except Exception as exc:  # pragma: no cover - runtime fallback in Lambda
                last_error = exc
                self.logger.warning(
                    "Pose init failed for model_complexity=%s: %s",
                    complexity,
                    exc,
                )

        raise RuntimeError("Unable to initialize MediaPipe pose model.") from last_error

    def evaluate_step(
        self,
        step_id: str,
        image_refs_by_view: Dict[str, str],
        poomsae_id: str = "poomsae_01",
        expected_views: Optional[List[str]] = None,
    ) -> StepEvaluation:
        normalized_poomsae = normalize_poomsae_id(poomsae_id)
        if normalized_poomsae != POOMSAE_ONE_RULE_SET.poomsae_id:
            raise ValueError(f"Unsupported poomsae id: {poomsae_id}")
        if step_id not in POOMSAE_ONE_RULE_SET.steps:
            raise ValueError(f"Unsupported poomsae 1 step id: {step_id}")

        rule = POOMSAE_ONE_RULE_SET.steps[step_id]
        expected = list(expected_views or ["front", "back", "left", "right"])
        observations: Dict[str, PoseObservation] = {}
        notes: List[str] = []

        for view, image_ref in image_refs_by_view.items():
            try:
                observation = self._extract_pose(view, image_ref)
            except Exception as exc:
                self.logger.warning("Failed to read or process %s image %s: %s", view, image_ref, exc)
                notes.append(f"{view}: failed to read image")
                continue
            if observation is not None:
                observations[view] = observation
            else:
                notes.append(f"{view}: pose not detected")

        evaluation = StepEvaluation(
            poomsae_id=normalized_poomsae,
            step_id=step_id,
            description=rule.description,
            technique=rule.technique,
            stance=rule.stance,
            acting_side=rule.acting_side,
            views_received=sorted(image_refs_by_view),
            pose_detected_views=sorted(observations),
            missing_views=sorted([view for view in expected if view not in image_refs_by_view]),
            confidence=self._confidence_from_observations(observations),
            notes=notes,
        )

        if not observations:
            evaluation.notes.append("No valid pose detections were available for this step.")
            return evaluation

        checks = []
        checks.extend(self._evaluate_technique(rule, observations))
        checks.extend(self._evaluate_stance(rule, observations))
        checks.extend(self._evaluate_front_metrics(rule, observations))
        evaluation.checks = checks

        failed = [check for check in checks if not check.passed]
        critical_failed = [check for check in failed if check.critical]
        evaluation.minor_error_detected = bool(critical_failed or len(failed) >= 2)
        evaluation.deduction = 0.1 if evaluation.minor_error_detected else 0.0
        if rule.notes:
            evaluation.notes.append(rule.notes)
        return evaluation

    def _extract_pose(self, view: str, image_ref: str) -> Optional[PoseObservation]:
        image = self._load_image(image_ref)
        if image is None:
            return None
        rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
        result = self.pose.process(rgb)
        if not result.pose_landmarks:
            return None

        points = [(lm.x, lm.y) for lm in result.pose_landmarks.landmark]
        important_indices = [
            LEFT_SHOULDER,
            RIGHT_SHOULDER,
            LEFT_ELBOW,
            RIGHT_ELBOW,
            LEFT_WRIST,
            RIGHT_WRIST,
            LEFT_HIP,
            RIGHT_HIP,
            LEFT_KNEE,
            RIGHT_KNEE,
            LEFT_ANKLE,
            RIGHT_ANKLE,
            NOSE,
        ]
        visibility = float(
            np.mean(
                [
                    getattr(result.pose_landmarks.landmark[index], "visibility", 0.5)
                    for index in important_indices
                ]
            )
        )
        ankle_mid = midpoint(points[LEFT_ANKLE], points[RIGHT_ANKLE])
        body_height = max(distance(points[NOSE], ankle_mid), 1e-6)
        return PoseObservation(
            view=view,
            image_ref=image_ref,
            visibility=visibility,
            body_height=body_height,
            image_points=points,
        )

    def _load_image(self, image_ref: str) -> Optional[np.ndarray]:
        if image_ref.startswith("s3://"):
            return self._load_image_from_s3(image_ref)
        if image_ref.startswith("http://") or image_ref.startswith("https://"):
            with urllib.request.urlopen(image_ref) as response:
                data = response.read()
            buffer = np.asarray(bytearray(data), dtype=np.uint8)
            return cv2.imdecode(buffer, cv2.IMREAD_COLOR)
        image = cv2.imread(image_ref)
        return image

    def _load_image_from_s3(self, image_ref: str) -> Optional[np.ndarray]:
        parsed = urlparse(image_ref)
        bucket = parsed.netloc
        key = parsed.path.lstrip("/")
        if not bucket or not key:
            raise ValueError(f"Invalid S3 image ref: {image_ref}")
        try:
            import boto3
        except ImportError as exc:
            raise RuntimeError("boto3 is required for s3:// image refs") from exc

        s3 = boto3.client("s3")
        response = s3.get_object(Bucket=bucket, Key=key)
        data = response["Body"].read()
        buffer = np.asarray(bytearray(data), dtype=np.uint8)
        return cv2.imdecode(buffer, cv2.IMREAD_COLOR)

    def _confidence_from_observations(self, observations: Dict[str, PoseObservation]) -> float:
        if not observations:
            return 0.0
        return float(np.mean([obs.visibility for obs in observations.values()]))

    def _evaluate_technique(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        if rule.technique == "low_block":
            return self._check_low_block(rule, observations)
        if rule.technique == "middle_punch":
            return self._check_middle_punch(rule, observations)
        if rule.technique == "inward_block":
            return self._check_inward_block(rule, observations)
        if rule.technique == "high_block":
            return self._check_high_block(rule, observations)
        if rule.technique == "front_kick":
            return self._check_front_kick(rule, observations)
        if rule.technique == "finish_punch":
            return self._check_middle_punch(rule, observations)
        return []

    def _evaluate_stance(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        lateral = self._best_observation(observations, ["left", "right"])
        if lateral is None:
            return []

        lead_knee = self._knee_angle(lateral, rule.lead_side)
        back_side = "right" if rule.lead_side == "left" else "left"
        back_knee = self._knee_angle(lateral, back_side)
        span_ratio = self._stance_span_ratio(lateral)
        checks: List[CheckResult] = []

        if rule.stance == "front":
            checks.append(
                CheckResult(
                    name="front stance length",
                    passed=span_ratio >= 0.28,
                    detail=f"span ratio={span_ratio:.2f}",
                    view=lateral.view,
                )
            )
            checks.append(
                CheckResult(
                    name="front knee bent",
                    passed=lead_knee <= 165.0 or min(lead_knee, back_knee) <= 165.0,
                    detail=f"lead knee angle={lead_knee:.1f}",
                    view=lateral.view,
                )
            )
        elif rule.stance == "walking":
            checks.append(
                CheckResult(
                    name="walking stance length",
                    passed=0.16 <= span_ratio <= 0.55,
                    detail=f"span ratio={span_ratio:.2f}",
                    view=lateral.view,
                )
            )
        elif rule.stance == "kick":
            checks.append(
                CheckResult(
                    name="support leg stable",
                    passed=max(lead_knee, back_knee) >= 145.0,
                    detail=f"knee angles=({lead_knee:.1f}, {back_knee:.1f})",
                    view=lateral.view,
                )
            )
        return checks

    def _evaluate_front_metrics(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        frontal = self._best_observation(observations, ["front", "back"])
        if frontal is None or not rule.front_metrics:
            return []

        checks: List[CheckResult] = []
        for metric_rule in rule.front_metrics:
            value = self._front_metric_value(metric_rule.metric, frontal, rule)
            min_value, max_value = self._metric_bounds_with_tolerance(metric_rule)
            lower_ok = min_value is None or value >= min_value
            upper_ok = max_value is None or value <= max_value
            checks.append(
                CheckResult(
                    name=metric_rule.name,
                    passed=lower_ok and upper_ok,
                    detail=(
                        f"{self._format_metric_value(metric_rule.metric, value)}"
                        f"; expected {self._format_metric_bounds(metric_rule.metric, min_value, max_value)}"
                        + (f" ({metric_rule.notes})" if metric_rule.notes else "")
                    ),
                    view=frontal.view,
                    critical=metric_rule.critical,
                )
            )
        return checks

    def _check_low_block(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        frontal = self._best_observation(observations, ["front", "back", "left", "right"])
        if frontal is None:
            return []
        wrist = self._point(frontal, self._wrist_index(rule.acting_side))
        hip = self._point(frontal, self._hip_index(rule.acting_side))
        center_x = self._body_center_x(frontal)
        elbow_angle = self._elbow_angle(frontal, rule.acting_side)
        wrist_to_hip = self._distance_ratio(frontal, self._wrist_index(self._other_side(rule.acting_side)), self._hip_index(self._other_side(rule.acting_side)))
        is_outer_side = wrist[0] < center_x if rule.acting_side == "left" else wrist[0] > center_x

        return [
            CheckResult(
                name="blocking hand low enough",
                passed=wrist[1] > hip[1],
                detail=f"wrist_y={wrist[1]:.3f}, hip_y={hip[1]:.3f}",
                view=frontal.view,
                critical=True,
            ),
            CheckResult(
                name="blocking hand stays on block side",
                passed=is_outer_side,
                detail=f"wrist_x={wrist[0]:.3f}, center_x={center_x:.3f}",
                view=frontal.view,
                critical=True,
            ),
            CheckResult(
                name="blocking arm extended",
                passed=elbow_angle >= 105.0,
                detail=f"elbow angle={elbow_angle:.1f}",
                view=frontal.view,
            ),
            CheckResult(
                name="non-blocking fist chambered",
                passed=wrist_to_hip <= 0.30,
                detail=f"non-block wrist to hip ratio={wrist_to_hip:.2f}",
                view=frontal.view,
            ),
        ]

    def _check_middle_punch(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        frontal = self._best_observation(observations, ["front", "back"])
        lateral = self._best_observation(observations, ["left", "right"])
        primary = frontal or lateral
        if primary is None:
            return []

        shoulder = self._point(primary, self._shoulder_index(rule.acting_side))
        wrist = self._point(primary, self._wrist_index(rule.acting_side))
        hip = self._point(primary, self._hip_index(rule.acting_side))
        elbow_angle = self._elbow_angle(primary, rule.acting_side)
        chamber_ratio = self._distance_ratio(primary, self._wrist_index(self._other_side(rule.acting_side)), self._hip_index(self._other_side(rule.acting_side)))

        checks = [
            CheckResult(
                name="punching arm extended",
                passed=elbow_angle >= 140.0,
                detail=f"elbow angle={elbow_angle:.1f}",
                view=primary.view,
                critical=True,
            ),
            CheckResult(
                name="punch height centered",
                passed=shoulder[1] <= wrist[1] <= hip[1] + 0.05,
                detail=f"shoulder_y={shoulder[1]:.3f}, wrist_y={wrist[1]:.3f}, hip_y={hip[1]:.3f}",
                view=primary.view,
            ),
            CheckResult(
                name="non-punching fist chambered",
                passed=chamber_ratio <= 0.32,
                detail=f"non-punch wrist to hip ratio={chamber_ratio:.2f}",
                view=primary.view,
            ),
        ]

        if lateral is not None:
            extension = abs(self._point(lateral, self._wrist_index(rule.acting_side))[0] - self._point(lateral, self._shoulder_index(rule.acting_side))[0])
            extension_ratio = safe_ratio(extension, lateral.body_height)
            checks.append(
                CheckResult(
                    name="forward reach on side view",
                    passed=extension_ratio >= 0.10,
                    detail=f"reach ratio={extension_ratio:.2f}",
                    view=lateral.view,
                )
            )
        return checks

    def _check_inward_block(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        frontal = self._best_observation(observations, ["front", "back", "left", "right"])
        if frontal is None:
            return []
        wrist = self._point(frontal, self._wrist_index(rule.acting_side))
        shoulder = self._point(frontal, self._shoulder_index(rule.acting_side))
        hip = self._point(frontal, self._hip_index(rule.acting_side))
        center_x = self._body_center_x(frontal)
        elbow_angle = self._elbow_angle(frontal, rule.acting_side)
        center_distance_ratio = safe_ratio(abs(wrist[0] - center_x), frontal.body_height)
        return [
            CheckResult(
                name="block height near chest",
                passed=shoulder[1] <= wrist[1] <= hip[1],
                detail=f"shoulder_y={shoulder[1]:.3f}, wrist_y={wrist[1]:.3f}, hip_y={hip[1]:.3f}",
                view=frontal.view,
                critical=True,
            ),
            CheckResult(
                name="block crosses near centerline",
                passed=center_distance_ratio <= 0.18,
                detail=f"center distance ratio={center_distance_ratio:.2f}",
                view=frontal.view,
            ),
            CheckResult(
                name="blocking arm bent",
                passed=60.0 <= elbow_angle <= 150.0,
                detail=f"elbow angle={elbow_angle:.1f}",
                view=frontal.view,
            ),
        ]

    def _check_high_block(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        frontal = self._best_observation(observations, ["front", "back", "left", "right"])
        if frontal is None:
            return []
        wrist = self._point(frontal, self._wrist_index(rule.acting_side))
        nose = self._point(frontal, NOSE)
        elbow_angle = self._elbow_angle(frontal, rule.acting_side)
        center_x = self._body_center_x(frontal)
        return [
            CheckResult(
                name="blocking hand above face",
                passed=wrist[1] <= nose[1] + 0.02,
                detail=f"wrist_y={wrist[1]:.3f}, nose_y={nose[1]:.3f}",
                view=frontal.view,
                critical=True,
            ),
            CheckResult(
                name="high block elbow bent",
                passed=55.0 <= elbow_angle <= 150.0,
                detail=f"elbow angle={elbow_angle:.1f}",
                view=frontal.view,
            ),
            CheckResult(
                name="high block stays above same-side shoulder line",
                passed=(wrist[0] < center_x + 0.1) if rule.acting_side == "left" else (wrist[0] > center_x - 0.1),
                detail=f"wrist_x={wrist[0]:.3f}, center_x={center_x:.3f}",
                view=frontal.view,
            ),
        ]

    def _check_front_kick(self, rule: StepRule, observations: Dict[str, PoseObservation]) -> List[CheckResult]:
        lateral = self._best_observation(observations, ["left", "right", "front", "back"])
        if lateral is None:
            return []
        ankle = self._point(lateral, self._ankle_index(rule.acting_side))
        knee = self._point(lateral, self._knee_index(rule.acting_side))
        support_side = self._other_side(rule.acting_side)
        support_knee = self._point(lateral, self._knee_index(support_side))
        support_hip = self._point(lateral, self._hip_index(support_side))
        support_knee_angle = self._knee_angle(lateral, support_side)
        return [
            CheckResult(
                name="kicking leg rises above support knee",
                passed=ankle[1] <= support_knee[1] or knee[1] <= support_hip[1],
                detail=f"kick ankle_y={ankle[1]:.3f}, support knee_y={support_knee[1]:.3f}",
                view=lateral.view,
                critical=True,
            ),
            CheckResult(
                name="support leg stays stable",
                passed=support_knee_angle >= 145.0,
                detail=f"support knee angle={support_knee_angle:.1f}",
                view=lateral.view,
            ),
        ]

    def _best_observation(self, observations: Dict[str, PoseObservation], preferred_views: List[str]) -> Optional[PoseObservation]:
        candidates = [observations[view] for view in preferred_views if view in observations]
        if not candidates:
            return None
        return max(candidates, key=lambda obs: obs.visibility)

    def _point(self, observation: PoseObservation, index: int) -> tuple[float, float]:
        return observation.image_points[index]

    def _body_center_x(self, observation: PoseObservation) -> float:
        left = self._point(observation, LEFT_SHOULDER)
        right = self._point(observation, RIGHT_SHOULDER)
        return (left[0] + right[0]) / 2.0

    def _distance_ratio(self, observation: PoseObservation, a_index: int, b_index: int) -> float:
        return safe_ratio(distance(self._point(observation, a_index), self._point(observation, b_index)), observation.body_height)

    def _elbow_angle(self, observation: PoseObservation, side: str) -> float:
        return angle(
            self._point(observation, self._shoulder_index(side)),
            self._point(observation, self._elbow_index(side)),
            self._point(observation, self._wrist_index(side)),
        )

    def _knee_angle(self, observation: PoseObservation, side: str) -> float:
        return angle(
            self._point(observation, self._hip_index(side)),
            self._point(observation, self._knee_index(side)),
            self._point(observation, self._ankle_index(side)),
        )

    def _stance_span_ratio(self, observation: PoseObservation) -> float:
        left = self._point(observation, LEFT_ANKLE)
        right = self._point(observation, RIGHT_ANKLE)
        return safe_ratio(abs(left[0] - right[0]), observation.body_height)

    def _front_metric_value(self, metric: str, observation: PoseObservation, rule: StepRule) -> float:
        shoulder_mid = midpoint(self._point(observation, LEFT_SHOULDER), self._point(observation, RIGHT_SHOULDER))
        hip_mid = midpoint(self._point(observation, LEFT_HIP), self._point(observation, RIGHT_HIP))
        acting_side = rule.acting_side
        chamber_side = self._other_side(acting_side)
        support_side = chamber_side
        rear_side = self._other_side(rule.lead_side)

        if metric == "stance_width_ratio":
            return self._stance_span_ratio(observation)
        if metric == "lead_knee_angle":
            return self._knee_angle(observation, rule.lead_side)
        if metric == "rear_knee_angle":
            return self._knee_angle(observation, rear_side)
        if metric == "foot_level_ratio":
            return safe_ratio(
                abs(self._point(observation, LEFT_ANKLE)[1] - self._point(observation, RIGHT_ANKLE)[1]),
                observation.body_height,
            )
        if metric == "acting_wrist_height_from_hip_ratio":
            return safe_ratio(hip_mid[1] - self._point(observation, self._wrist_index(acting_side))[1], observation.body_height)
        if metric == "acting_wrist_height_from_shoulder_ratio":
            return safe_ratio(
                shoulder_mid[1] - self._point(observation, self._wrist_index(acting_side))[1],
                observation.body_height,
            )
        if metric == "acting_wrist_side_offset_ratio":
            return safe_ratio(
                abs(self._point(observation, self._wrist_index(acting_side))[0] - self._body_center_x(observation)),
                observation.body_height,
            )
        if metric == "acting_wrist_to_same_hip_ratio":
            return self._distance_ratio(observation, self._wrist_index(acting_side), self._hip_index(acting_side))
        if metric == "chamber_wrist_to_hip_ratio":
            return self._distance_ratio(observation, self._wrist_index(chamber_side), self._hip_index(chamber_side))
        if metric == "acting_elbow_angle":
            return self._elbow_angle(observation, acting_side)
        if metric == "chamber_elbow_angle":
            return self._elbow_angle(observation, chamber_side)
        if metric == "torso_center_offset_ratio":
            return safe_ratio(abs(shoulder_mid[0] - hip_mid[0]), observation.body_height)
        if metric == "kick_ankle_height_ratio":
            return safe_ratio(
                self._point(observation, self._ankle_index(support_side))[1]
                - self._point(observation, self._ankle_index(acting_side))[1],
                observation.body_height,
            )
        if metric == "kick_knee_height_ratio":
            return safe_ratio(
                hip_mid[1] - self._point(observation, self._knee_index(acting_side))[1],
                observation.body_height,
            )
        if metric == "support_knee_angle":
            return self._knee_angle(observation, support_side)
        if metric == "kicking_leg_angle":
            return self._knee_angle(observation, acting_side)
        raise ValueError(f"Unsupported front metric: {metric}")

    def _format_metric_value(self, metric: str, value: float) -> str:
        if metric.endswith("_angle"):
            return f"value={value:.1f}deg"
        return f"value={value:.2f}h"

    def _format_metric_range(self, metric_rule: MetricRule) -> str:
        return self._format_metric_bounds(
            metric_rule.metric,
            metric_rule.min_value,
            metric_rule.max_value,
        )

    def _format_metric_bounds(
        self,
        metric: str,
        min_value: Optional[float],
        max_value: Optional[float],
    ) -> str:
        if metric.endswith("_angle"):
            suffix = "deg"
            precision = 1
        else:
            suffix = "h"
            precision = 2
        lower = "*" if min_value is None else f"{min_value:.{precision}f}{suffix}"
        upper = "*" if max_value is None else f"{max_value:.{precision}f}{suffix}"
        return f"{lower}..{upper}"

    def _metric_bounds_with_tolerance(self, metric_rule: MetricRule) -> tuple[Optional[float], Optional[float]]:
        tolerance = self.front_angle_tolerance if metric_rule.metric.endswith("_angle") else self.front_ratio_tolerance
        min_value = None if metric_rule.min_value is None else metric_rule.min_value - tolerance
        max_value = None if metric_rule.max_value is None else metric_rule.max_value + tolerance
        return min_value, max_value

    def _shoulder_index(self, side: str) -> int:
        return LEFT_SHOULDER if side == "left" else RIGHT_SHOULDER

    def _elbow_index(self, side: str) -> int:
        return LEFT_ELBOW if side == "left" else RIGHT_ELBOW

    def _wrist_index(self, side: str) -> int:
        return LEFT_WRIST if side == "left" else RIGHT_WRIST

    def _hip_index(self, side: str) -> int:
        return LEFT_HIP if side == "left" else RIGHT_HIP

    def _knee_index(self, side: str) -> int:
        return LEFT_KNEE if side == "left" else RIGHT_KNEE

    def _ankle_index(self, side: str) -> int:
        return LEFT_ANKLE if side == "left" else RIGHT_ANKLE

    def _other_side(self, side: str) -> str:
        return "right" if side == "left" else "left"

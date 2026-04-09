from __future__ import annotations

from poomsae_ai.rules import MetricRule, PoomsaeRuleSet, StepRule


def _metric(
    name: str,
    metric: str,
    min_value: float | None = None,
    max_value: float | None = None,
    *,
    critical: bool = False,
    notes: str = "",
) -> MetricRule:
    return MetricRule(
        name=name,
        metric=metric,
        min_value=min_value,
        max_value=max_value,
        critical=critical,
        notes=notes,
    )


def _walking_low_block_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("front stance width ratio", "stance_width_ratio", 0.10, 0.36, critical=True),
        _metric("lead knee angle", "lead_knee_angle", 145.0, 180.0),
        _metric("rear knee angle", "rear_knee_angle", 145.0, 180.0),
        _metric("block wrist height from hip", "acting_wrist_height_from_hip_ratio", -0.12, 0.06, critical=True),
        _metric("block wrist side offset", "acting_wrist_side_offset_ratio", 0.06, 0.30),
        _metric("blocking elbow angle", "acting_elbow_angle", 95.0, 180.0),
        _metric("chamber fist to hip ratio", "chamber_wrist_to_hip_ratio", 0.00, 0.28),
        _metric("ankle level ratio", "foot_level_ratio", 0.00, 0.12),
    )


def _front_low_block_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("front stance width ratio", "stance_width_ratio", 0.18, 0.52, critical=True),
        _metric("lead knee angle", "lead_knee_angle", 125.0, 170.0, critical=True),
        _metric("rear knee angle", "rear_knee_angle", 145.0, 180.0),
        _metric("block wrist height from hip", "acting_wrist_height_from_hip_ratio", -0.12, 0.08, critical=True),
        _metric("block wrist side offset", "acting_wrist_side_offset_ratio", 0.06, 0.30),
        _metric("blocking elbow angle", "acting_elbow_angle", 95.0, 180.0),
        _metric("chamber fist to hip ratio", "chamber_wrist_to_hip_ratio", 0.00, 0.28),
    )


def _walking_middle_punch_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("front stance width ratio", "stance_width_ratio", 0.10, 0.36, critical=True),
        _metric("lead knee angle", "lead_knee_angle", 145.0, 180.0),
        _metric("rear knee angle", "rear_knee_angle", 145.0, 180.0),
        _metric("punch wrist height from hip", "acting_wrist_height_from_hip_ratio", 0.04, 0.24, critical=True),
        _metric("punch wrist side offset", "acting_wrist_side_offset_ratio", 0.10, 0.34),
        _metric("punch elbow angle", "acting_elbow_angle", 135.0, 180.0, critical=True),
        _metric("chamber fist to hip ratio", "chamber_wrist_to_hip_ratio", 0.00, 0.28),
        _metric("torso center offset ratio", "torso_center_offset_ratio", 0.00, 0.12),
    )


def _front_middle_punch_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("front stance width ratio", "stance_width_ratio", 0.18, 0.52, critical=True),
        _metric("lead knee angle", "lead_knee_angle", 125.0, 170.0, critical=True),
        _metric("rear knee angle", "rear_knee_angle", 145.0, 180.0),
        _metric("punch wrist height from hip", "acting_wrist_height_from_hip_ratio", 0.05, 0.24, critical=True),
        _metric("punch wrist side offset", "acting_wrist_side_offset_ratio", 0.10, 0.34),
        _metric("punch elbow angle", "acting_elbow_angle", 135.0, 180.0, critical=True),
        _metric("chamber fist to hip ratio", "chamber_wrist_to_hip_ratio", 0.00, 0.28),
        _metric("torso center offset ratio", "torso_center_offset_ratio", 0.00, 0.12),
    )


def _walking_inward_block_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("front stance width ratio", "stance_width_ratio", 0.10, 0.36, critical=True),
        _metric("lead knee angle", "lead_knee_angle", 145.0, 180.0),
        _metric("rear knee angle", "rear_knee_angle", 145.0, 180.0),
        _metric("block wrist height from hip", "acting_wrist_height_from_hip_ratio", 0.06, 0.26, critical=True),
        _metric("block wrist center distance", "acting_wrist_side_offset_ratio", 0.02, 0.16),
        _metric("blocking elbow angle", "acting_elbow_angle", 65.0, 150.0),
        _metric("chamber fist to hip ratio", "chamber_wrist_to_hip_ratio", 0.00, 0.30),
        _metric("torso center offset ratio", "torso_center_offset_ratio", 0.00, 0.12),
    )


def _walking_high_block_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("front stance width ratio", "stance_width_ratio", 0.10, 0.36, critical=True),
        _metric("lead knee angle", "lead_knee_angle", 145.0, 180.0),
        _metric("rear knee angle", "rear_knee_angle", 145.0, 180.0),
        _metric("block wrist height from hip", "acting_wrist_height_from_hip_ratio", 0.28, 0.60, critical=True),
        _metric("block wrist side offset", "acting_wrist_side_offset_ratio", 0.00, 0.22),
        _metric("blocking elbow angle", "acting_elbow_angle", 55.0, 155.0),
        _metric("chamber fist to hip ratio", "chamber_wrist_to_hip_ratio", 0.00, 0.32),
        _metric("torso center offset ratio", "torso_center_offset_ratio", 0.00, 0.14),
    )


def _front_kick_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("support foot width ratio", "stance_width_ratio", 0.00, 0.18),
        _metric("support knee angle", "support_knee_angle", 145.0, 180.0, critical=True),
        _metric("kick ankle height ratio", "kick_ankle_height_ratio", 0.20, 0.80, critical=True),
        _metric("kick knee lift ratio", "kick_knee_height_ratio", 0.00, 0.35),
        _metric("kicking leg angle", "kicking_leg_angle", 90.0, 180.0),
        _metric("torso center offset ratio", "torso_center_offset_ratio", 0.00, 0.18),
    )


def _finish_punch_metrics() -> tuple[MetricRule, ...]:
    return (
        _metric("finish stance width ratio", "stance_width_ratio", 0.18, 0.48, critical=True),
        _metric("lead knee angle", "lead_knee_angle", 135.0, 175.0),
        _metric("rear knee angle", "rear_knee_angle", 145.0, 180.0),
        _metric("finish punch height from hip", "acting_wrist_height_from_hip_ratio", 0.05, 0.22, critical=True),
        _metric("finish punch side offset", "acting_wrist_side_offset_ratio", 0.10, 0.34),
        _metric("finish elbow angle", "acting_elbow_angle", 135.0, 180.0, critical=True),
        _metric("chamber fist to hip ratio", "chamber_wrist_to_hip_ratio", 0.00, 0.28),
        _metric("ankle level ratio", "foot_level_ratio", 0.00, 0.12),
    )


POOMSAE_ONE_RULE_SET = PoomsaeRuleSet(
    poomsae_id="poomsae_01",
    display_name="Taegeuk Il Jang",
    aliases=[
        "taegeuk_il_jang",
        "taegeuk_1_jang",
        "il_jang",
        "poomsae_1",
        "poomsae01",
    ],
    steps={
        "step1": StepRule(
            "step1",
            "low_block",
            "left",
            "walking",
            "left",
            "Opening low block",
            front_metrics=_walking_low_block_metrics(),
        ),
        "step2": StepRule(
            "step2",
            "middle_punch",
            "right",
            "walking",
            "left",
            "Follow-up middle punch",
            front_metrics=_walking_middle_punch_metrics(),
        ),
        "step3": StepRule(
            "step3",
            "low_block",
            "right",
            "walking",
            "right",
            "Turned low block",
            front_metrics=_walking_low_block_metrics(),
        ),
        "step4": StepRule(
            "step4",
            "middle_punch",
            "left",
            "walking",
            "right",
            "Follow-up middle punch",
            front_metrics=_walking_middle_punch_metrics(),
        ),
        "step5": StepRule(
            "step5",
            "low_block",
            "left",
            "front",
            "left",
            "Front stance low block",
            front_metrics=_front_low_block_metrics(),
        ),
        "step6": StepRule(
            "step6",
            "middle_punch",
            "right",
            "front",
            "left",
            "Front stance middle punch",
            front_metrics=_front_middle_punch_metrics(),
        ),
        "step7": StepRule(
            "step7",
            "inward_block",
            "left",
            "walking",
            "right",
            "Inward middle block",
            front_metrics=_walking_inward_block_metrics(),
        ),
        "step8": StepRule(
            "step8",
            "middle_punch",
            "right",
            "walking",
            "right",
            "Middle punch after inward block",
            front_metrics=_walking_middle_punch_metrics(),
        ),
        "step9": StepRule(
            "step9",
            "inward_block",
            "right",
            "walking",
            "left",
            "Inward middle block",
            front_metrics=_walking_inward_block_metrics(),
        ),
        "step10": StepRule(
            "step10",
            "middle_punch",
            "left",
            "walking",
            "left",
            "Middle punch after inward block",
            front_metrics=_walking_middle_punch_metrics(),
        ),
        "step11": StepRule(
            "step11",
            "low_block",
            "right",
            "front",
            "right",
            "Front stance low block",
            front_metrics=_front_low_block_metrics(),
        ),
        "step12": StepRule(
            "step12",
            "middle_punch",
            "left",
            "front",
            "right",
            "Front stance middle punch",
            front_metrics=_front_middle_punch_metrics(),
        ),
        "step13": StepRule(
            "step13",
            "high_block",
            "left",
            "walking",
            "left",
            "High block transition",
            front_metrics=_walking_high_block_metrics(),
        ),
        "step14": StepRule(
            "step14",
            "front_kick",
            "right",
            "kick",
            "left",
            "Right front kick",
            front_metrics=_front_kick_metrics(),
        ),
        "step15": StepRule(
            "step15",
            "middle_punch",
            "right",
            "walking",
            "right",
            "Punch after right kick",
            front_metrics=_walking_middle_punch_metrics(),
        ),
        "step16": StepRule(
            "step16",
            "high_block",
            "right",
            "walking",
            "right",
            "Opposite high block",
            front_metrics=_walking_high_block_metrics(),
        ),
        "step17": StepRule(
            "step17",
            "front_kick",
            "left",
            "kick",
            "right",
            "Left front kick",
            front_metrics=_front_kick_metrics(),
        ),
        "step18": StepRule(
            "step18",
            "middle_punch",
            "left",
            "walking",
            "left",
            "Punch after left kick",
            front_metrics=_walking_middle_punch_metrics(),
        ),
        "step19": StepRule(
            "step19",
            "low_block",
            "left",
            "front",
            "left",
            "Final front stance low block",
            front_metrics=_front_low_block_metrics(),
        ),
        "step20": StepRule(
            "step20",
            "middle_punch",
            "right",
            "front",
            "right",
            "Final front stance punch",
            front_metrics=_front_middle_punch_metrics(),
        ),
        "step21": StepRule(
            "step21",
            "finish_punch",
            "right",
            "front",
            "right",
            "Final hold / finishing punch posture",
            notes="Front-view finish hold uses the same height-normalized thresholds as the final punch, with a slightly steadier stance window.",
            front_metrics=_finish_punch_metrics(),
        ),
    },
)

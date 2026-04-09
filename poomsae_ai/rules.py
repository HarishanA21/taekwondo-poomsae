from __future__ import annotations

from dataclasses import dataclass
from typing import Dict, List, Optional, Tuple


@dataclass(frozen=True)
class MetricRule:
    name: str
    metric: str
    min_value: Optional[float] = None
    max_value: Optional[float] = None
    critical: bool = False
    notes: str = ""


@dataclass(frozen=True)
class StepRule:
    step_id: str
    technique: str
    acting_side: str
    stance: str
    lead_side: str
    description: str
    notes: str = ""
    front_metrics: Tuple[MetricRule, ...] = ()


@dataclass(frozen=True)
class PoomsaeRuleSet:
    poomsae_id: str
    display_name: str
    aliases: List[str]
    steps: Dict[str, StepRule]

    def match(self, value: str) -> bool:
        normalized = normalize_poomsae_id(value)
        return normalized == self.poomsae_id or normalized in self.aliases


def normalize_poomsae_id(value: str | None) -> str:
    if value is None:
        return "poomsae_01"
    lowered = str(value).strip().lower().replace("-", " ").replace("_", " ")
    lowered = " ".join(lowered.split())
    if any(token in lowered for token in ["il jang", "iljang", "taegeuk 1", "taegeuk one", "poomsae 1", "poomsae01", "poomsae 01", "poomsae1"]):
        return "poomsae_01"
    if lowered.endswith("1"):
        return "poomsae_01"
    return lowered.replace(" ", "_") or "poomsae_01"

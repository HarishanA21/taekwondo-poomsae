from __future__ import annotations

import math
from typing import Tuple

import numpy as np


Point2 = Tuple[float, float]


def distance(a: Point2, b: Point2) -> float:
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2)


def angle(a: Point2, b: Point2, c: Point2) -> float:
    ab = np.array([a[0] - b[0], a[1] - b[1]], dtype=float)
    cb = np.array([c[0] - b[0], c[1] - b[1]], dtype=float)
    denom = (np.linalg.norm(ab) * np.linalg.norm(cb)) + 1e-9
    cosang = float(np.clip(np.dot(ab, cb) / denom, -1.0, 1.0))
    return math.degrees(math.acos(cosang))


def midpoint(a: Point2, b: Point2) -> Point2:
    return ((a[0] + b[0]) / 2.0, (a[1] + b[1]) / 2.0)


def safe_ratio(value: float, base: float) -> float:
    if abs(base) < 1e-9:
        return 0.0
    return value / base

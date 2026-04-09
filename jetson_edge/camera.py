from __future__ import annotations

import logging
from typing import Optional

import cv2
import numpy as np


class USBCamera:
    def __init__(self, device_index: int, width: int, height: int, fps: int) -> None:
        self.logger = logging.getLogger(self.__class__.__name__)
        self.device_index = device_index
        self.width = width
        self.height = height
        self.fps = fps
        self._capture: Optional[cv2.VideoCapture] = None

    def open(self) -> None:
        if self._capture is not None and self._capture.isOpened():
            return

        capture = cv2.VideoCapture(self.device_index, cv2.CAP_V4L2)
        if not capture.isOpened():
            self.logger.warning("V4L2 open failed, retrying with default backend")
            capture = cv2.VideoCapture(self.device_index)

        if not capture.isOpened():
            raise RuntimeError(f"Unable to open USB camera at index {self.device_index}")

        capture.set(cv2.CAP_PROP_FRAME_WIDTH, self.width)
        capture.set(cv2.CAP_PROP_FRAME_HEIGHT, self.height)
        capture.set(cv2.CAP_PROP_FPS, self.fps)
        capture.set(cv2.CAP_PROP_BUFFERSIZE, 1)

        self._capture = capture
        self.logger.info(
            "Camera opened on index=%s width=%s height=%s fps=%s",
            self.device_index,
            self.width,
            self.height,
            self.fps,
        )

    def read(self) -> np.ndarray:
        if self._capture is None or not self._capture.isOpened():
            raise RuntimeError("Camera is not open")

        ok, frame = self._capture.read()
        if not ok or frame is None:
            raise RuntimeError("Failed to read frame from USB camera")
        return frame

    def release(self) -> None:
        if self._capture is not None:
            self._capture.release()
            self._capture = None

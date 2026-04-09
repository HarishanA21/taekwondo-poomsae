from __future__ import print_function

import argparse
import json
import os
import time
from datetime import datetime

import cv2
import firebase_admin
import requests
from firebase_admin import credentials, db


def utc_now_iso():
    return datetime.utcnow().replace(microsecond=0).isoformat() + "Z"


def safe_id(value):
    return "".join(ch if (ch.isalnum() or ch in "_-") else "_" for ch in value)


def load_json(path):
    with open(path, "r") as handle:
        return json.load(handle)


class FirebaseControlClient(object):
    def __init__(self, config):
        self.config = config
        self.device_id = config["output"]["device_id"]
        self.room_id = config["firebase"].get("room_id")
        self.deployment_path = config["firebase"].get("deployment_path") or ""
        if not firebase_admin._apps:
            cred = credentials.Certificate(config["firebase"]["service_account_path"])
            firebase_admin.initialize_app(
                cred,
                {"databaseURL": config["firebase"]["database_url"]},
            )

    def current_deployment(self):
        if not self.deployment_path:
            return {}
        value = db.reference(self.deployment_path).get()
        if isinstance(value, dict):
            return value
        if isinstance(value, str) and value.strip():
            return {"currentRoomId": value.strip()}
        return {}

    def current_room_id(self):
        deployment = self.current_deployment()
        room_id = deployment.get("currentRoomId") or deployment.get("roomId") or self.room_id
        if room_id is None:
            return None
        room_id = str(room_id).strip()
        return room_id or None

    def control_state(self, room_id):
        base = "rooms/{0}".format(room_id)
        return {
            "startSignal": db.reference(base + "/startSignal").get(),
            "timerSignal": db.reference(base + "/timerSignal").get(),
            "resetSignal": db.reference(base + "/resetSignal").get(),
        }

    def heartbeat(self, status, current_session_id, room_id):
        if not room_id:
            return
        payload = {
            "deviceId": self.device_id,
            "view": self.config["output"]["view"],
            "status": status,
            "source": "capture_only",
            "lastSeen": utc_now_iso(),
            "currentSessionId": current_session_id,
        }
        db.reference(
            "rooms/{0}/edgeDevices/{1}".format(room_id, self.device_id)
        ).update(payload)


class RealtimeAPIClient(object):
    def __init__(self, config):
        self.config = config
        self.timeout = float(config["api"].get("request_timeout_sec", 3.0))
        self.session = requests.Session()

    def _headers(self, token):
        headers = {}
        if token:
            headers["x-api-key"] = token
        return headers

    def start_session(self, payload, base_url, token):
        response = self.session.post(
            base_url.rstrip("/") + "/v1/session/start",
            headers=self._headers(token),
            json=payload,
            timeout=self.timeout,
        )
        self._raise_for_status(response)

    def stop_session(self, payload, base_url, token):
        response = self.session.post(
            base_url.rstrip("/") + "/v1/session/stop",
            headers=self._headers(token),
            json=payload,
            timeout=self.timeout,
        )
        self._raise_for_status(response)

    def send_frame(self, payload, jpeg_bytes, base_url, token):
        files = {
            "frame": ("frame.jpg", jpeg_bytes, "image/jpeg"),
        }
        response = self.session.post(
            base_url.rstrip("/") + "/v1/frame",
            headers=self._headers(token),
            data=payload,
            files=files,
            timeout=self.timeout,
        )
        self._raise_for_status(response)

    def _raise_for_status(self, response):
        try:
            response.raise_for_status()
        except requests.HTTPError:
            body = ""
            try:
                body = response.text.strip()
            except Exception:
                body = ""
            if body:
                raise RuntimeError(
                    "HTTP {0} for {1}: {2}".format(
                        response.status_code,
                        response.url,
                        body,
                    )
                )
            raise


class CaptureNodeService(object):
    def __init__(self, config):
        self.config = config
        self.firebase = FirebaseControlClient(config)
        self.api = RealtimeAPIClient(config)
        self.camera = self._open_camera()
        self._configure_camera()

        self.session_info = None
        self.pending_start_signal = None
        self.last_signal_timestamps = {
            "startSignal": None,
            "timerSignal": None,
            "resetSignal": None,
        }
        self.last_heartbeat_at = 0.0
        self.last_frame_at = 0.0
        self.bound_room_id = None

    def _configure_camera(self):
        camera_cfg = self.config["camera"]
        fourcc = str(camera_cfg.get("fourcc") or "").strip()
        if fourcc:
            if len(fourcc) != 4:
                raise ValueError("camera.fourcc must be a 4-character code")
            self.camera.set(
                cv2.CAP_PROP_FOURCC,
                cv2.VideoWriter_fourcc(*fourcc),
            )
        self.camera.set(cv2.CAP_PROP_FRAME_WIDTH, int(camera_cfg["width"]))
        self.camera.set(cv2.CAP_PROP_FRAME_HEIGHT, int(camera_cfg["height"]))
        self.camera.set(cv2.CAP_PROP_FPS, int(camera_cfg["fps"]))

    def _open_camera(self):
        device_index = int(self.config["camera"]["device_index"])
        return cv2.VideoCapture(device_index)

    def _active_api_settings(self):
        deployment = self.firebase.current_deployment()
        base_url = deployment.get("apiBaseUrl") or self.config["api"].get("base_url") or ""
        token = deployment.get("apiAuthToken") or self.config["api"].get("auth_token") or ""
        return str(base_url).strip(), str(token).strip()

    def run(self):
        if not self.camera.isOpened():
            raise RuntimeError("Could not open camera device")

        while True:
            self._poll_control()
            self._heartbeat()

            if not self.session_info:
                time.sleep(0.1)
                continue

            interval = 1.0 / max(float(self.config["api"]["max_fps"]), 1.0)
            now = time.time()
            if (now - self.last_frame_at) < interval:
                time.sleep(0.005)
                continue

            ok, frame = self.camera.read()
            if not ok or frame is None:
                time.sleep(0.05)
                continue

            encode_params = [
                int(cv2.IMWRITE_JPEG_QUALITY),
                int(self.config["api"].get("jpeg_quality", 85)),
            ]
            ok, encoded = cv2.imencode(".jpg", frame, encode_params)
            if not ok:
                continue

            payload = {
                "sessionId": self.session_info["sessionId"],
                "roomId": self.session_info["roomId"],
                "playerId": self.session_info["playerId"],
                "playerName": self.session_info["playerName"],
                "poomsaeId": self.session_info["poomsaeId"],
                "round": self.session_info["round"],
                "deviceId": self.config["output"]["device_id"],
                "view": self.config["output"]["view"],
                "timestamp": utc_now_iso(),
            }

            try:
                base_url, token = self._active_api_settings()
                if not base_url:
                    time.sleep(0.2)
                    continue
                self.api.send_frame(payload, encoded.tobytes(), base_url, token)
                self.last_frame_at = now
            except Exception as exc:
                print("frame send failed:", exc)
                time.sleep(0.2)

    def _poll_control(self):
        room_id = self.firebase.current_room_id()
        if room_id != self.bound_room_id and self.session_info is None:
            self.bound_room_id = room_id
            self.pending_start_signal = None
            self.last_signal_timestamps = {
                "startSignal": None,
                "timerSignal": None,
                "resetSignal": None,
            }
        if not room_id:
            return
        state = self.firebase.control_state(room_id)
        for key in ("startSignal", "timerSignal", "resetSignal"):
            signal = state.get(key)
            if not isinstance(signal, dict):
                continue
            timestamp = signal.get("timestamp")
            if not timestamp or timestamp == self.last_signal_timestamps[key]:
                continue

            self.last_signal_timestamps[key] = timestamp
            if key == "startSignal":
                self.pending_start_signal = signal
            elif key == "timerSignal":
                action = str(signal.get("action", "")).lower()
                if action == "start":
                    self._start_session(signal)
                elif action == "stop":
                    self._stop_session("stop")
            elif key == "resetSignal":
                self._stop_session("reset")

    def _start_session(self, timer_signal):
        room_id = self.bound_room_id or self.firebase.current_room_id()
        if not room_id:
            raise RuntimeError("No room is currently assigned to this capture node")
        start_signal = self.pending_start_signal or {}
        player = start_signal.get("currentPlayer") or {}
        round_name = str(timer_signal.get("round") or "firstRound")
        poomsae_key = "poomsae02" if round_name == "secondRound" else "poomsae01"
        poomsae_id = str(start_signal.get(poomsae_key) or "poomsae_01")
        started_at = str(timer_signal.get("timestamp") or utc_now_iso())
        player_id = str(player.get("id") or "unknown_player")
        session_id = safe_id(
            "{0}_{1}_{2}_{3}_{4}".format(
                room_id,
                player_id,
                poomsae_id,
                round_name,
                started_at,
            )
        )

        self.session_info = {
            "sessionId": session_id,
            "roomId": room_id,
            "playerId": player_id,
            "playerName": str(player.get("name") or "Unknown Player"),
            "poomsaeId": poomsae_id,
            "round": round_name,
            "startedAt": started_at,
            "deviceId": self.config["output"]["device_id"],
            "view": self.config["output"]["view"],
        }
        try:
            base_url, token = self._active_api_settings()
            if not base_url:
                raise RuntimeError("No realtime API base URL configured")
            self.api.start_session(self.session_info, base_url, token)
        except Exception as exc:
            print("start session failed:", exc)

    def _stop_session(self, reason):
        if not self.session_info:
            return
        payload = dict(self.session_info)
        payload["reason"] = reason
        payload["endedAt"] = utc_now_iso()
        try:
            base_url, token = self._active_api_settings()
            if base_url:
                self.api.stop_session(payload, base_url, token)
        except Exception as exc:
            print("stop session failed:", exc)
        self.session_info = None

    def _heartbeat(self):
        now = time.time()
        interval = float(self.config["output"].get("heartbeat_interval_sec", 2.0))
        if (now - self.last_heartbeat_at) < interval:
            return
        status = "capturing" if self.session_info else "idle"
        current_session_id = self.session_info["sessionId"] if self.session_info else None
        room_id = self.session_info["roomId"] if self.session_info else self.firebase.current_room_id()
        self.firebase.heartbeat(status, current_session_id, room_id)
        self.last_heartbeat_at = now


def main():
    parser = argparse.ArgumentParser(description="Capture-only node for realtime v2")
    parser.add_argument("--config", required=True, help="Path to capture node config")
    args = parser.parse_args()

    config = load_json(args.config)
    service = CaptureNodeService(config)
    service.run()


if __name__ == "__main__":
    main()

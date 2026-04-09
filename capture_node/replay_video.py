from __future__ import print_function

import argparse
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


def _clean_optional_env(value):
    if value is None:
        return ""
    return str(value).strip().strip("\"' ")


def _find_default_service_account_path():
    direct_candidates = [
        _clean_optional_env(os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH", "")),
        _clean_optional_env(os.getenv("GOOGLE_APPLICATION_CREDENTIALS", "")),
    ]
    for candidate in direct_candidates:
        if candidate and os.path.isfile(candidate):
            return candidate

    script_dir = os.path.dirname(os.path.abspath(__file__))
    search_roots = [
        os.getcwd(),
        script_dir,
        os.path.abspath(os.path.join(script_dir, "..")),
    ]
    seen = set()
    for root in search_roots:
        root = os.path.abspath(root)
        if root in seen or not os.path.isdir(root):
            continue
        seen.add(root)
        for name in os.listdir(root):
            lowered = name.lower()
            if lowered.endswith(".json") and "firebase-adminsdk" in lowered:
                candidate = os.path.join(root, name)
                if os.path.isfile(candidate):
                    return candidate
    return ""


class SessionScoreTracker(object):
    def __init__(
        self,
        room_id,
        session_id,
        base_accuracy_score,
        major_deduction,
        minor_deduction,
        firebase_database_url="",
        firebase_service_account_path="",
        poll_interval_sec=1.5,
    ):
        self.room_id = room_id
        self.session_id = session_id
        self.base_accuracy_score = float(base_accuracy_score)
        self.major_deduction = float(major_deduction)
        self.minor_deduction = float(minor_deduction)
        self.poll_interval_sec = max(float(poll_interval_sec), 0.2)
        self.major_count = 0
        self.minor_count = 0
        self.cloud_step_result_count = 0
        self._last_poll_ts = 0.0
        self._warned_firebase = False
        self._enabled = bool(firebase_database_url and firebase_service_account_path)
        self._minor_ref = None

        if self._enabled:
            self._init_firebase(firebase_database_url, firebase_service_account_path)
        else:
            print(
                "score polling disabled: set --firebase-database-url and "
                "--firebase-service-account-path to enable live minor_count"
            )

    def _init_firebase(self, firebase_database_url, firebase_service_account_path):
        cred = credentials.Certificate(firebase_service_account_path)
        if not firebase_admin._apps:
            firebase_admin.initialize_app(cred, {"databaseURL": firebase_database_url})
        self._minor_ref = db.reference(
            "rooms/{0}/ai/cloudStepResults/{1}".format(self.room_id, self.session_id)
        )

    def on_frame_result(self, result):
        if str(result.get("event") or "") == "major_error":
            self.major_count += 1

    @staticmethod
    def _is_minor_detected(step_result):
        if not isinstance(step_result, dict):
            return False

        raw_minor = step_result.get("minorErrorDetected")
        if isinstance(raw_minor, str):
            raw_minor = raw_minor.strip().lower() in ("1", "true", "yes")
        if bool(raw_minor):
            return True

        try:
            return float(step_result.get("deduction") or 0.0) > 0.0
        except (TypeError, ValueError):
            return False

    def refresh_minor_count(self, now_ts):
        if not self._enabled or self._minor_ref is None:
            return
        if now_ts - self._last_poll_ts < self.poll_interval_sec:
            return
        self.refresh_minor_count_force(now_ts)

    def refresh_minor_count_force(self, now_ts):
        if not self._enabled or self._minor_ref is None:
            return
        self._last_poll_ts = now_ts
        try:
            items = self._minor_ref.get() or {}
            self.cloud_step_result_count = sum(
                1 for value in items.values() if isinstance(value, dict)
            )
            self.minor_count = sum(
                1
                for value in items.values()
                if self._is_minor_detected(value)
            )
        except Exception as exc:
            if not self._warned_firebase:
                self._warned_firebase = True
                print("score polling warning:", exc)

    def wait_for_cloud_results(self, expected_result_count, timeout_sec, settle_poll_sec=0.5):
        if (
            not self._enabled
            or self._minor_ref is None
            or expected_result_count <= 0
            or timeout_sec <= 0
        ):
            self.refresh_minor_count_force(time.time())
            return False

        deadline = time.time() + float(timeout_sec)
        while True:
            self.refresh_minor_count_force(time.time())
            if self.cloud_step_result_count >= int(expected_result_count):
                return True
            if time.time() >= deadline:
                return False
            time.sleep(min(float(settle_poll_sec), max(deadline - time.time(), 0.0)))

    def score_payload(self):
        score_value = max(
            0.0,
            self.base_accuracy_score
            - (self.major_count * self.major_deduction)
            - (self.minor_count * self.minor_deduction),
        )
        return {
            "score": round(score_value, 2),
            "major count": int(self.major_count),
            "minor_count": int(self.minor_count),
        }


class RealtimeAPIClient(object):
    def __init__(self, base_url, api_key, timeout):
        self.base_url = base_url.rstrip("/")
        self.api_key = api_key.strip()
        self.timeout = float(timeout)
        self.session = requests.Session()

    def _headers(self):
        headers = {}
        if self.api_key:
            headers["x-api-key"] = self.api_key
        return headers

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

    def start_session(self, payload):
        response = self.session.post(
            self.base_url + "/v1/session/start",
            headers=self._headers(),
            json=payload,
            timeout=self.timeout,
        )
        self._raise_for_status(response)
        return response.json()

    def stop_session(self, payload):
        response = self.session.post(
            self.base_url + "/v1/session/stop",
            headers=self._headers(),
            json=payload,
            timeout=self.timeout,
        )
        self._raise_for_status(response)
        return response.json()

    def send_frame(self, payload, jpeg_bytes):
        response = self.session.post(
            self.base_url + "/v1/frame",
            headers=self._headers(),
            data=payload,
            files={"frame": ("frame.jpg", jpeg_bytes, "image/jpeg")},
            timeout=self.timeout,
        )
        self._raise_for_status(response)
        return response.json()


def build_session_id(args):
    if args.session_id:
        return args.session_id
    return safe_id(
        "{0}_{1}_{2}_{3}_{4}".format(
            args.room_id,
            args.player_id,
            args.poomsae_id,
            args.round,
            utc_now_iso(),
        )
    )


def open_video(path, start_at_sec):
    cap = cv2.VideoCapture(path)
    if not cap.isOpened():
        raise RuntimeError("Could not open video: {0}".format(path))
    if start_at_sec > 0:
        cap.set(cv2.CAP_PROP_POS_MSEC, float(start_at_sec) * 1000.0)
    return cap


def main():
    parser = argparse.ArgumentParser(description="Replay a recorded video into the realtime API")
    parser.add_argument("--video", required=True, help="Path to recorded video file")
    parser.add_argument("--base-url", required=True, help="Realtime API base URL")
    parser.add_argument("--api-key", default="", help="Realtime API x-api-key")
    parser.add_argument("--room-id", required=True, help="Firebase room ID")
    parser.add_argument("--player-id", default="player_001", help="Player ID")
    parser.add_argument("--player-name", default="Test Player", help="Player name")
    parser.add_argument("--poomsae-id", default="poomsae_01", help="Poomsae ID")
    parser.add_argument("--round", default="firstRound", help="Round name")
    parser.add_argument("--device-id", default="capture-front-01", help="Device ID")
    parser.add_argument("--view", default="front", choices=["front", "left"], help="View name")
    parser.add_argument("--session-id", default="", help="Optional explicit session ID")
    parser.add_argument("--send-fps", type=float, default=8.0, help="Frame send rate")
    parser.add_argument("--max-frames", type=int, default=0, help="Optional frame limit")
    parser.add_argument("--start-at-sec", type=float, default=0.0, help="Optional seek time")
    parser.add_argument("--jpeg-quality", type=int, default=85, help="JPEG quality")
    parser.add_argument("--timeout", type=float, default=10.0, help="HTTP timeout in seconds")
    parser.add_argument("--show-preview", action="store_true", help="Show local video preview while replaying")
    parser.add_argument("--base-accuracy-score", type=float, default=4.0, help="Base accuracy score")
    parser.add_argument("--major-deduction", type=float, default=0.3, help="Major deduction per major mistake")
    parser.add_argument("--minor-deduction", type=float, default=0.1, help="Minor deduction per minor mistake")
    parser.add_argument("--score-poll-interval-sec", type=float, default=1.5, help="Minor score poll interval")
    parser.add_argument(
        "--minor-settle-timeout-sec",
        type=float,
        default=5.0,
        help="Seconds to wait after replay for async minor cloud results to arrive",
    )
    parser.add_argument(
        "--firebase-database-url",
        default=_clean_optional_env(os.getenv("FIREBASE_DATABASE_URL", "")),
        help="Firebase Realtime DB URL for live minor_count polling",
    )
    parser.add_argument(
        "--firebase-service-account-path",
        default=_find_default_service_account_path(),
        help="Service account JSON path for live minor_count polling",
    )
    args = parser.parse_args()

    if not os.path.exists(args.video):
        raise RuntimeError("Video file not found: {0}".format(args.video))

    client = RealtimeAPIClient(args.base_url, args.api_key, args.timeout)
    cap = open_video(args.video, args.start_at_sec)
    session_id = build_session_id(args)
    started_at = utc_now_iso()
    session_payload = {
        "sessionId": session_id,
        "roomId": args.room_id,
        "playerId": args.player_id,
        "playerName": args.player_name,
        "poomsaeId": args.poomsae_id,
        "round": args.round,
        "deviceId": args.device_id,
        "view": args.view,
        "startedAt": started_at,
    }

    print("starting session:", session_id)
    print(client.start_session(session_payload))

    score_tracker = SessionScoreTracker(
        room_id=args.room_id,
        session_id=session_id,
        base_accuracy_score=args.base_accuracy_score,
        major_deduction=args.major_deduction,
        minor_deduction=args.minor_deduction,
        firebase_database_url=args.firebase_database_url,
        firebase_service_account_path=args.firebase_service_account_path,
        poll_interval_sec=args.score_poll_interval_sec,
    )

    sent = 0
    none_events = 0
    step_events = 0
    major_events = 0
    send_interval = 1.0 / max(float(args.send_fps), 0.1)
    next_send_at = time.time()

    try:
        while True:
            ok, frame = cap.read()
            if not ok or frame is None:
                break

            if args.show_preview:
                cv2.imshow("Replay Preview", frame)
                if (cv2.waitKey(1) & 0xFF) == ord("q"):
                    break

            encode_params = [int(cv2.IMWRITE_JPEG_QUALITY), int(args.jpeg_quality)]
            ok, encoded = cv2.imencode(".jpg", frame, encode_params)
            if not ok:
                raise RuntimeError("Could not encode frame to JPEG")

            now = time.time()
            if now < next_send_at:
                time.sleep(next_send_at - now)
            payload = {
                "sessionId": session_id,
                "roomId": args.room_id,
                "playerId": args.player_id,
                "playerName": args.player_name,
                "poomsaeId": args.poomsae_id,
                "round": args.round,
                "deviceId": args.device_id,
                "view": args.view,
                "timestamp": utc_now_iso(),
            }
            result = client.send_frame(payload, encoded.tobytes())
            sent += 1
            event_name = str(result.get("event") or "none")
            if event_name == "step_capture":
                step_events += 1
            elif event_name == "major_error":
                major_events += 1
            else:
                none_events += 1
            score_tracker.on_frame_result(result)
            score_tracker.refresh_minor_count(time.time())
            print(
                "frame {0}: {1}, score: {2}".format(
                    sent,
                    result,
                    score_tracker.score_payload(),
                )
            )
            next_send_at = max(next_send_at + send_interval, time.time())

            if args.max_frames and sent >= args.max_frames:
                break
    finally:
        cap.release()
        if args.show_preview:
            cv2.destroyAllWindows()

    print("stopping session:", session_id)
    try:
        stop_payload = dict(session_payload)
        stop_payload["reason"] = "video_replay_complete"
        stop_payload["endedAt"] = utc_now_iso()
        print(client.stop_session(stop_payload))
    except Exception as exc:
        print("stop failed:", exc)

    if step_events > 0:
        print(
            "waiting for async cloudStepResults: have {0}/{1} step results".format(
                score_tracker.cloud_step_result_count,
                step_events,
            )
        )
        settled = score_tracker.wait_for_cloud_results(
            expected_result_count=step_events,
            timeout_sec=args.minor_settle_timeout_sec,
        )
        score_tracker.refresh_minor_count_force(time.time())
        if settled:
            print(
                "cloudStepResults settled: {0}/{1} received, minor_count={2}".format(
                    score_tracker.cloud_step_result_count,
                    step_events,
                    score_tracker.minor_count,
                )
            )
        else:
            print(
                "cloudStepResults timeout: {0}/{1} received, minor_count={2}".format(
                    score_tracker.cloud_step_result_count,
                    step_events,
                    score_tracker.minor_count,
                )
            )

    print(
        "summary: sent={0} none={1} step_capture={2} major_error={3} score={4}".format(
            sent,
            none_events,
            step_events,
            major_events,
            score_tracker.score_payload(),
        )
    )


if __name__ == "__main__":
    main()

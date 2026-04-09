from __future__ import annotations

import logging
import time
from collections import defaultdict
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

import firebase_admin
from firebase_admin import credentials, db

from poomsae_ai.config import AppConfig
from poomsae_ai.rules import normalize_poomsae_id
from poomsae_ai.scorer import PoomsaeCloudScorer


def parse_iso_datetime(value: str | None) -> Optional[datetime]:
    if not value:
        return None
    try:
        normalized = value.replace("Z", "+00:00")
        dt = datetime.fromisoformat(normalized)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    except Exception:
        return None


def _failed_checks_from_result(result: Dict[str, Any]) -> List[Dict[str, Any]]:
    return [
        check
        for check in result.get("checks", [])
        if isinstance(check, dict) and not check.get("passed", True)
    ]


def _minor_step_detail(step_result: Dict[str, Any]) -> Dict[str, Any]:
    failed_checks = _failed_checks_from_result(step_result)
    failed_views = sorted(
        {
            str(check.get("view"))
            for check in failed_checks
            if check.get("view") not in (None, "")
        }
    )
    failed_check_names = sorted(
        {
            str(check.get("name"))
            for check in failed_checks
            if check.get("name") not in (None, "")
        }
    )
    deduction = float(step_result.get("deduction") or 0.0)
    return {
        "deduction": round(deduction, 4),
        "failedViews": failed_views,
        "failedChecks": failed_check_names,
    }


class FirebaseAggregationService:
    def __init__(self, config: AppConfig) -> None:
        self.logger = logging.getLogger(self.__class__.__name__)
        self.config = config
        self.scorer = PoomsaeCloudScorer()

        if not firebase_admin._apps:
            cred = credentials.Certificate(config.firebase.service_account_path)
            firebase_admin.initialize_app(
                cred,
                {"databaseURL": config.firebase.database_url},
            )

    def run(self) -> None:
        if self.config.firebase.room_binding_path:
            self.logger.info(
                "Starting cloud aggregation with dynamic room binding path=%s",
                self.config.firebase.room_binding_path,
            )
        else:
            self.logger.info("Starting cloud aggregation for room=%s", self.config.firebase.room_id)
        while True:
            try:
                self.process_once()
            except KeyboardInterrupt:
                self.logger.info("Stopping cloud aggregation loop")
                return
            except Exception as exc:
                self.logger.exception("Aggregation loop error: %s", exc)
            time.sleep(self.config.aggregator.poll_interval_sec)

    def process_once(self) -> None:
        for room_id in self._resolve_room_ids():
            self._process_room(room_id)

    def _resolve_room_ids(self) -> List[str]:
        if self.config.firebase.room_binding_path:
            value = db.reference(self.config.firebase.room_binding_path).get()
            room_id = None
            if isinstance(value, str):
                room_id = value.strip()
            elif isinstance(value, dict):
                room_id = str(value.get("currentRoomId") or value.get("roomId") or "").strip()
            return [room_id] if room_id else []
        return [self.config.firebase.room_id] if self.config.firebase.room_id else []

    def _process_room(self, room_id: str) -> None:
        base = f"rooms/{room_id}/ai"
        events_root = db.reference(f"{base}/events").get() or {}
        cloud_results_root = db.reference(f"{base}/cloudStepResults").get() or {}
        device_scores_root = db.reference(f"{base}/deviceScores").get() or {}
        final_scores_root = db.reference(f"{base}/finalJudgeScores").get() or {}

        for session_id, session_events in events_root.items():
            if not isinstance(session_events, dict):
                continue

            cloud_results = cloud_results_root.get(session_id, {})
            device_scores = device_scores_root.get(session_id, {})
            final_score = final_scores_root.get(session_id)

            if self.config.aggregator.step_processing_mode == "direct":
                self._process_pending_steps(room_id, session_id, session_events, cloud_results, bool(device_scores))
            if final_score is None:
                self._maybe_finalize_session(room_id, session_id, session_events, device_scores, cloud_results)

    def _process_pending_steps(
        self,
        room_id: str,
        session_id: str,
        session_events: Dict[str, Any],
        cloud_results: Dict[str, Any],
        session_has_device_scores: bool,
    ) -> None:
        captures_by_step: Dict[str, Dict[str, Any]] = {}

        for event_id, payload in session_events.items():
            if event_id == "sessionSummary" or not isinstance(payload, dict):
                continue
            if payload.get("eventType") != "step_capture":
                continue

            step_id = str(payload.get("stepId") or "")
            view = str(payload.get("view") or "")
            if not step_id or not view:
                continue

            step_entry = captures_by_step.setdefault(
                step_id,
                {
                    "captures": {},
                    "timestamps": [],
                    "poomsaeId": payload.get("poomsaeId") or "poomsae_01",
                },
            )
            step_entry["captures"][view] = payload
            step_entry["timestamps"].append(payload.get("timestamp"))

        now = datetime.now(timezone.utc)
        for step_id, step_entry in captures_by_step.items():
            if step_id in cloud_results:
                continue

            captures = step_entry["captures"]
            timestamps = [parse_iso_datetime(ts) for ts in step_entry["timestamps"]]
            timestamps = [ts for ts in timestamps if ts is not None]
            earliest = min(timestamps) if timestamps else now
            age = (now - earliest).total_seconds()

            if len(captures) >= self.config.aggregator.required_views_count:
                self._score_and_store_step(room_id, session_id, step_id, step_entry)
            elif session_has_device_scores and len(captures) >= self.config.aggregator.min_views_after_timeout:
                if age >= self.config.aggregator.bundle_timeout_sec:
                    self._score_and_store_step(room_id, session_id, step_id, step_entry)
            elif age >= self.config.aggregator.bundle_timeout_sec and len(captures) >= self.config.aggregator.min_views_after_timeout:
                self._score_and_store_step(room_id, session_id, step_id, step_entry)

    def _score_and_store_step(self, room_id: str, session_id: str, step_id: str, step_entry: Dict[str, Any]) -> None:
        image_refs_by_view = {}
        for view, payload in step_entry["captures"].items():
            image_ref = payload.get("imageUrl") or payload.get("imagePath")
            if image_ref:
                image_refs_by_view[view] = str(image_ref)
        if not image_refs_by_view:
            return

        poomsae_id = normalize_poomsae_id(str(step_entry.get("poomsaeId") or "poomsae_01"))
        evaluation = self.scorer.evaluate_step(
            step_id=step_id,
            image_refs_by_view=image_refs_by_view,
            poomsae_id=poomsae_id,
            expected_views=self.config.aggregator.expected_views,
        )
        result = evaluation.to_dict()
        result["processedAt"] = datetime.now(timezone.utc).replace(microsecond=0).isoformat()
        result["minorErrorDetectedRaw"] = bool(result.get("minorErrorDetected"))
        result["minorConfirmationMode"] = "direct_view_evaluation"
        step_detail = _minor_step_detail(result)
        result["minorFailedViews"] = step_detail["failedViews"]
        result["minorFailedCheckNames"] = step_detail["failedChecks"]
        result["minorFailedChecks"] = _failed_checks_from_result(result)
        result["minorDetectionSummary"] = {
            "expectedViews": self.config.aggregator.expected_views,
            "failedViews": step_detail["failedViews"],
            "failedCheckCount": len(result["minorFailedChecks"]),
            "criticalFailedCheckCount": sum(
                1 for check in result["minorFailedChecks"] if bool(check.get("critical", False))
            ),
            "rawMinorDetected": bool(result["minorErrorDetectedRaw"]),
            "confirmedMinorDetected": bool(result["minorErrorDetected"]),
            "confirmationMode": result["minorConfirmationMode"],
        }
        result["deductionBreakdown"] = {
            "minorDeduction": float(result.get("deduction") or 0.0),
            "majorDeduction": 0.0,
            "totalDeduction": float(result.get("deduction") or 0.0),
        }

        db.reference(
            f"rooms/{room_id}/ai/cloudStepResults/{session_id}/{step_id}"
        ).set(result)
        self.logger.info(
            "Processed cloud step session=%s step=%s minor_error=%s views=%s",
            session_id,
            step_id,
            evaluation.minor_error_detected,
            sorted(image_refs_by_view),
        )

    def _maybe_finalize_session(
        self,
        room_id: str,
        session_id: str,
        session_events: Dict[str, Any],
        device_scores: Dict[str, Any],
        cloud_results: Dict[str, Any],
    ) -> None:
        if not isinstance(device_scores, dict) or not device_scores:
            return

        summaries = [value for value in device_scores.values() if isinstance(value, dict)]
        if len(summaries) < self.config.aggregator.expected_device_summaries:
            return

        latest_end = max(
            [parse_iso_datetime(summary.get("endedAt")) for summary in summaries if parse_iso_datetime(summary.get("endedAt")) is not None],
            default=None,
        )
        if latest_end is None:
            return

        now = datetime.now(timezone.utc)
        if (now - latest_end).total_seconds() < self.config.aggregator.finalize_wait_sec:
            return

        major_error_units, major_error_steps, major_units_by_step = self._calculate_major_error_units(session_events)
        major_deduction_total = major_error_units * self.config.aggregator.major_error_deduction
        major_deduction_by_step = {
            step_id: round(units * self.config.aggregator.major_error_deduction, 4)
            for step_id, units in major_units_by_step.items()
        }
        minor_error_steps = sorted(
            [
                step_id
                for step_id, result in cloud_results.items()
                if isinstance(result, dict) and result.get("minorErrorDetected")
            ]
        )
        minor_step_details = {
            step_id: _minor_step_detail(cloud_results[step_id])
            for step_id in minor_error_steps
            if isinstance(cloud_results.get(step_id), dict)
        }
        minor_raw_step_deduction_total = sum(
            detail["deduction"] for detail in minor_step_details.values()
        )
        # Apply minor deductions per detected minor-mistake step (0.1 each by default),
        # instead of a single capped deduction for the entire session.
        minor_deduction = minor_raw_step_deduction_total
        total_accuracy_deduction = major_deduction_total + minor_deduction

        sample_summary = summaries[0]
        round_name = str(sample_summary.get("round") or "firstRound")
        poomsae_id = normalize_poomsae_id(str(sample_summary.get("poomsaeId") or "poomsae_01"))
        player_id = str(sample_summary.get("playerId") or "unknown_player")
        player_name = str(sample_summary.get("playerName") or "Unknown Player")

        accuracy_score = max(
            0.0,
            self.config.aggregator.base_accuracy_score
            - total_accuracy_deduction,
        )
        presentation_score = self.config.aggregator.base_presentation_score

        processed_steps = sorted(
            [step_id for step_id, result in cloud_results.items() if isinstance(result, dict)]
        )
        final_payload = {
            "sessionId": session_id,
            "playerId": player_id,
            "playerName": player_name,
            "poomsaeId": poomsae_id,
            "round": round_name,
            "majorErrorUnits": major_error_units,
            "majorErrorSteps": major_error_steps,
            "minorErrorSteps": minor_error_steps,
            "majorUnitsByStep": major_units_by_step,
            "majorDeductionByStep": major_deduction_by_step,
            "minorStepDetails": minor_step_details,
            "majorDeductionTotal": round(major_deduction_total, 4),
            "minorDeductionTotal": round(minor_deduction, 4),
            "minorRawStepDeductionTotal": round(minor_raw_step_deduction_total, 4),
            "totalAccuracyDeduction": round(total_accuracy_deduction, 4),
            "deductionBreakdown": {
                "baseAccuracyScore": round(self.config.aggregator.base_accuracy_score, 4),
                "majorDeductionPerUnit": round(self.config.aggregator.major_error_deduction, 4),
                "majorErrorUnits": major_error_units,
                "majorDeductionTotal": round(major_deduction_total, 4),
                "minorDeductionMode": "per_step_sum",
                "minorRawStepDeductionTotal": round(minor_raw_step_deduction_total, 4),
                "minorDeductionApplied": round(minor_deduction, 4),
                "totalAccuracyDeduction": round(total_accuracy_deduction, 4),
            },
            "processedCloudSteps": processed_steps,
            "accuracyScore": round(accuracy_score, 2),
            "presentationScore": round(presentation_score, 2),
            "finalizedAt": now.replace(microsecond=0).isoformat(),
            "source": "cloud_aggregator",
        }

        db.reference(f"rooms/{room_id}/ai/finalJudgeScores/{session_id}").set(final_payload)

        if self.config.aggregator.write_final_judge_score:
            score_path = (
                self.config.aggregator.second_round_score_path
                if round_name == "secondRound"
                else self.config.aggregator.first_round_score_path
            )
            judge_payload = {
                "Acc": round(accuracy_score, 2),
                "Pres": round(presentation_score, 2),
                "source": "cloud_aggregator",
                "updatedAt": now.replace(microsecond=0).isoformat(),
                "meta": final_payload,
            }
            db.reference(score_path).set(judge_payload)

        self.logger.info(
            "Final AI judge written session=%s acc=%.2f pres=%.2f major_deduction=%.2f minor_deduction=%.2f",
            session_id,
            accuracy_score,
            presentation_score,
            major_deduction_total,
            minor_deduction,
        )

    def _calculate_major_error_units(self, session_events: Dict[str, Any]) -> tuple[int, List[str], Dict[str, int]]:
        step_views: Dict[str, Dict[str, int]] = defaultdict(dict)
        for event_id, payload in session_events.items():
            if event_id == "sessionSummary" or not isinstance(payload, dict):
                continue
            if payload.get("eventType") != "major_error":
                continue

            expected_step = str(payload.get("expectedStep") or payload.get("label") or event_id)
            view = str(payload.get("view") or payload.get("deviceId") or event_id)
            units = int(payload.get("deductionUnits") or 1)
            current = step_views[expected_step].get(view)
            if current is None or units > current:
                step_views[expected_step][view] = units

        counted_steps = []
        counted_units_by_step: Dict[str, int] = {}
        total_units = 0
        for expected_step, units_by_view in sorted(step_views.items()):
            if len(units_by_view) >= self.config.aggregator.major_error_quorum:
                units = max(units_by_view.values())
                total_units += units
                counted_steps.append(expected_step)
                counted_units_by_step[expected_step] = units
        return total_units, counted_steps, counted_units_by_step

from __future__ import annotations

import json
import logging
from datetime import datetime, timezone
from typing import Any, Dict, List

import firebase_admin
from firebase_admin import credentials, db

from minor_async.config import AsyncMinorConfig
from poomsae_ai.rules import normalize_poomsae_id
from poomsae_ai.scorer import PoomsaeCloudScorer

_SCORER: PoomsaeCloudScorer | None = None
LOGGER = logging.getLogger(__name__)
LOGGER.setLevel(logging.INFO)


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def _firebase_init(config: AsyncMinorConfig) -> None:
    if firebase_admin._apps:
        return
    cred = credentials.Certificate(config.firebase.service_account_path)
    firebase_admin.initialize_app(
        cred,
        {"databaseURL": config.firebase.database_url},
    )


def _resolve_poomsae_id(room_id: str, session_id: str) -> str:
    summaries = db.reference(f"rooms/{room_id}/ai/deviceScores/{session_id}").get() or {}
    for summary in summaries.values():
        if isinstance(summary, dict) and summary.get("poomsaeId"):
            return normalize_poomsae_id(str(summary["poomsaeId"]))
    return "poomsae_01"


def _confirm_both_views_failed(result: Dict[str, Any], expected_views: List[str]) -> bool:
    failed_views = set()
    for check in result.get("checks", []):
        if isinstance(check, dict) and not check.get("passed", True):
            view = check.get("view")
            if view:
                failed_views.add(str(view))
    return all(view in failed_views for view in expected_views)


def _failed_checks(result: Dict[str, Any]) -> List[Dict[str, Any]]:
    return [
        check
        for check in result.get("checks", [])
        if isinstance(check, dict) and not check.get("passed", True)
    ]


def _get_scorer() -> PoomsaeCloudScorer:
    global _SCORER
    if _SCORER is None:
        _SCORER = PoomsaeCloudScorer()
    return _SCORER


def handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    config = AsyncMinorConfig.from_env()
    _firebase_init(config)
    scorer = _get_scorer()
    processed = 0
    expected_views = list(config.expected_views)

    for record in event.get("Records", []):
        body = json.loads(record["body"])
        room_id = str(body.get("roomId") or config.firebase.room_id or "")
        if not room_id:
            raise ValueError("Missing roomId in worker payload and configuration")
        session_id = str(body["sessionId"])
        step_id = str(body["stepId"])
        poomsae_id = _resolve_poomsae_id(room_id, session_id)
        evaluation = scorer.evaluate_step(
            step_id=step_id,
            image_refs_by_view=body["images"],
            poomsae_id=poomsae_id,
            expected_views=expected_views,
        )
        result = evaluation.to_dict()
        result["processedAt"] = _utc_now_iso()
        result["minorErrorDetectedRaw"] = result["minorErrorDetected"]
        result["minorErrorDetected"] = _confirm_both_views_failed(result, expected_views)
        result["deduction"] = 0.1 if result["minorErrorDetected"] else 0.0
        result["minorConfirmationMode"] = "all_expected_views_failed"
        failed_checks = _failed_checks(result)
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
        result["minorFailedViews"] = failed_views
        result["minorFailedCheckNames"] = failed_check_names
        result["minorFailedChecks"] = failed_checks
        result["minorDetectionSummary"] = {
            "expectedViews": expected_views,
            "failedViews": failed_views,
            "failedCheckCount": len(failed_checks),
            "criticalFailedCheckCount": sum(
                1 for check in failed_checks if bool(check.get("critical", False))
            ),
            "rawMinorDetected": bool(result["minorErrorDetectedRaw"]),
            "confirmedMinorDetected": bool(result["minorErrorDetected"]),
            "confirmationMode": result["minorConfirmationMode"],
        }
        result["deductionBreakdown"] = {
            "minorDeduction": float(result["deduction"]),
            "majorDeduction": 0.0,
            "totalDeduction": float(result["deduction"]),
        }

        db.reference(
            f"rooms/{room_id}/ai/cloudStepResults/{session_id}/{step_id}"
        ).set(result)
        LOGGER.info(
            "cloudStepResult session=%s step=%s minor=%s deduction=%.2f failed_views=%s failed_checks=%s",
            session_id,
            step_id,
            result["minorErrorDetected"],
            result["deduction"],
            failed_views,
            failed_check_names,
        )
        print(
            json.dumps(
                {
                    "event": "cloudStepResult",
                    "sessionId": session_id,
                    "stepId": step_id,
                    "minorErrorDetected": result["minorErrorDetected"],
                    "deduction": result["deduction"],
                    "failedViews": failed_views,
                    "failedChecks": failed_check_names,
                }
            )
        )
        processed += 1

    return {"processed": processed}

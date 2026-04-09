from __future__ import annotations

import json
from datetime import datetime, timezone
from typing import Any, Dict, Optional
from urllib.parse import unquote_plus

import boto3

from minor_async.config import AsyncMinorConfig


dynamodb = boto3.resource("dynamodb")
sqs = boto3.client("sqs")


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def _parse_record(record: Dict[str, Any]) -> Optional[Dict[str, str]]:
    bucket = record.get("s3", {}).get("bucket", {}).get("name")
    key = unquote_plus(record.get("s3", {}).get("object", {}).get("key", ""))
    parts = key.split("/")
    if len(parts) < 5:
        return None

    room_id = parts[-5]
    session_id = parts[-4]
    view = parts[-3]
    step_id = parts[-2]
    if not bucket or not room_id or not session_id or not view or not step_id:
        return None

    return {
        "bucket": bucket,
        "key": key,
        "roomId": room_id,
        "sessionId": session_id,
        "view": view,
        "stepId": step_id,
    }


def handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    config = AsyncMinorConfig.from_env()
    table = dynamodb.Table(config.manifest_table)
    expected_views = list(config.expected_views)
    queued = 0

    for record in event.get("Records", []):
        parsed = _parse_record(record)
        if parsed is None or parsed["view"] not in expected_views:
            continue

        step_key = f"{parsed['sessionId']}#{parsed['stepId']}"
        update_expression = "SET #updatedAt=:updated, #bucket=:bucket, #view=:value"
        table.update_item(
            Key={"stepKey": step_key},
            UpdateExpression=update_expression,
            ExpressionAttributeNames={
                "#updatedAt": "updatedAt",
                "#bucket": "bucket",
                "#view": parsed["view"],
            },
            ExpressionAttributeValues={
                ":updated": _utc_now_iso(),
                ":bucket": parsed["bucket"],
                ":value": parsed["key"],
            },
        )

        item = table.get_item(Key={"stepKey": step_key}).get("Item", {})
        if not item or item.get("queued"):
            continue

        if all(item.get(view) for view in expected_views):
            message = {
                "roomId": parsed["roomId"],
                "sessionId": parsed["sessionId"],
                "stepId": parsed["stepId"],
                "bucket": item["bucket"],
                "images": {
                    view: f"s3://{item['bucket']}/{item[view]}"
                    for view in expected_views
                },
            }
            sqs.send_message(
                QueueUrl=config.queue_url,
                MessageBody=json.dumps(message),
            )
            table.update_item(
                Key={"stepKey": step_key},
                UpdateExpression="SET #queued=:queued, #queuedAt=:queuedAt",
                ExpressionAttributeNames={
                    "#queued": "queued",
                    "#queuedAt": "queuedAt",
                },
                ExpressionAttributeValues={
                    ":queued": True,
                    ":queuedAt": _utc_now_iso(),
                },
            )
            queued += 1

    return {"queuedJobs": queued}

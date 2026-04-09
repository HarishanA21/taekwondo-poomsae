from __future__ import annotations

from datetime import datetime, timezone

import boto3


def safe_id(value: str) -> str:
    return "".join(ch if (ch.isalnum() or ch in "_-/") else "_" for ch in value)


class S3FrameStorage:
    def __init__(self, bucket: str, prefix: str) -> None:
        self.bucket = bucket
        self.prefix = prefix.strip("/")
        self.client = boto3.client("s3")

    def upload_step_frame(self, room_id: str, session_id: str, view: str, step_id: str, image_bytes: bytes) -> str:
        ts = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
        key = "/".join(
            [
                part
                for part in [
                    self.prefix,
                    safe_id(room_id),
                    safe_id(session_id),
                    safe_id(view),
                    safe_id(step_id),
                    safe_id(ts) + ".jpg",
                ]
                if part
            ]
        )
        self.client.put_object(
            Bucket=self.bucket,
            Key=key,
            Body=image_bytes,
            ContentType="image/jpeg",
        )
        return f"s3://{self.bucket}/{key}"

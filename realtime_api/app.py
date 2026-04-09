from __future__ import annotations

from typing import Optional

from fastapi import FastAPI, File, Form, Header, HTTPException, UploadFile
from pydantic import BaseModel

from realtime_api.config import RealtimeAPIConfig
from realtime_api.service import RealtimeInferenceService


class SessionRequest(BaseModel):
    sessionId: str
    roomId: str
    playerId: str
    playerName: str
    poomsaeId: str
    round: str
    deviceId: str
    view: str
    startedAt: Optional[str] = None


class StopSessionRequest(SessionRequest):
    reason: Optional[str] = None
    endedAt: Optional[str] = None


config = RealtimeAPIConfig.from_env()
service = RealtimeInferenceService(config)
app = FastAPI(title="Poomsae Realtime API")


def _authorize(x_api_key: Optional[str]) -> None:
    if config.api_key and x_api_key != config.api_key:
        raise HTTPException(status_code=401, detail="invalid_api_key")


def _payload(model: BaseModel) -> dict:
    if hasattr(model, "model_dump"):
        return model.model_dump()
    return model.dict()


@app.get("/health")
def health() -> dict:
    return service.health()


@app.post("/v1/session/start")
def start_session(request: SessionRequest, x_api_key: Optional[str] = Header(default=None)) -> dict:
    _authorize(x_api_key)
    try:
        return service.start_session(_payload(request))
    except Exception as exc:
        raise HTTPException(status_code=400, detail=str(exc))


@app.post("/v1/session/stop")
def stop_session(request: StopSessionRequest, x_api_key: Optional[str] = Header(default=None)) -> dict:
    _authorize(x_api_key)
    try:
        return service.stop_session(_payload(request))
    except Exception as exc:
        raise HTTPException(status_code=400, detail=str(exc))


@app.post("/v1/frame")
async def upload_frame(
    sessionId: str = Form(...),
    roomId: str = Form(...),
    playerId: str = Form(...),
    playerName: str = Form(...),
    poomsaeId: str = Form(...),
    round: str = Form(...),
    deviceId: str = Form(...),
    view: str = Form(...),
    timestamp: Optional[str] = Form(default=None),
    frame: UploadFile = File(...),
    x_api_key: Optional[str] = Header(default=None),
) -> dict:
    _authorize(x_api_key)
    try:
        payload = {
            "sessionId": sessionId,
            "roomId": roomId,
            "playerId": playerId,
            "playerName": playerName,
            "poomsaeId": poomsaeId,
            "round": round,
            "deviceId": deviceId,
            "view": view,
            "timestamp": timestamp,
        }
        jpeg_bytes = await frame.read()
        return service.process_frame(payload, jpeg_bytes)
    except Exception as exc:
        raise HTTPException(status_code=400, detail=str(exc))

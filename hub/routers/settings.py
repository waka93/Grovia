from typing import Optional

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import AppSettings
from hub.schemas.settings import SettingsResponse, SettingsUpdate

router = APIRouter(prefix="/api/settings", tags=["settings"])

_DEFAULTS = {
    "suggestion_mode": "static",
    "irrigation_cap_seconds": "300",
    "gpt_api_key": "",
}


def _get(db: Session, key: str) -> str:
    row = db.get(AppSettings, key)
    return row.value if row else _DEFAULTS.get(key, "")


def _get_int(db: Session, key: str, default: int) -> int:
    try:
        return int(_get(db, key))
    except (ValueError, TypeError):
        return default


def _set(db: Session, key: str, value: str) -> None:
    row = db.get(AppSettings, key)
    if row:
        row.value = value
    else:
        db.add(AppSettings(key=key, value=value))
    db.commit()


def _get_mode(db: Session) -> str:
    raw = _get(db, "suggestion_mode")
    return raw if raw in ("static", "gpt") else "static"


def _redact_key(raw_key: str) -> Optional[str]:
    if not raw_key:
        return None
    return (raw_key[:4] + "***") if len(raw_key) > 4 else "***"


@router.get("", response_model=SettingsResponse)
def get_settings(db: Session = Depends(get_db)):
    return SettingsResponse(
        suggestion_mode=_get_mode(db),
        gpt_api_key=_redact_key(_get(db, "gpt_api_key")),
        irrigation_cap_seconds=_get_int(db, "irrigation_cap_seconds", 300),
    )


@router.put("", response_model=SettingsResponse)
def update_settings(body: SettingsUpdate, db: Session = Depends(get_db)):
    if body.suggestion_mode is not None:
        _set(db, "suggestion_mode", body.suggestion_mode)
    if body.gpt_api_key is not None:
        _set(db, "gpt_api_key", body.gpt_api_key)
    if body.irrigation_cap_seconds is not None:
        _set(db, "irrigation_cap_seconds", str(body.irrigation_cap_seconds))
    return SettingsResponse(
        suggestion_mode=_get_mode(db),
        gpt_api_key=_redact_key(_get(db, "gpt_api_key")),
        irrigation_cap_seconds=_get_int(db, "irrigation_cap_seconds", 300),
    )

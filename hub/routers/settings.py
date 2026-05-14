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


@router.get("", response_model=SettingsResponse)
def get_settings(db: Session = Depends(get_db)):
    raw_key = _get(db, "gpt_api_key")
    return SettingsResponse(
        suggestion_mode=_get(db, "suggestion_mode"),
        gpt_api_key=((raw_key[:4] + "***") if len(raw_key) > 4 else "***") if raw_key else None,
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
    raw_key = _get(db, "gpt_api_key")
    return SettingsResponse(
        suggestion_mode=_get(db, "suggestion_mode"),
        gpt_api_key=((raw_key[:4] + "***") if len(raw_key) > 4 else "***") if raw_key else None,
        irrigation_cap_seconds=_get_int(db, "irrigation_cap_seconds", 300),
    )

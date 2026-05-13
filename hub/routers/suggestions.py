from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import AppSettings
from hub.schemas.suggestion import SuggestionRequest, SuggestionResponse
from hub.services import gpt_suggestion_engine, static_suggestion_engine

router = APIRouter(prefix="/api/suggestions", tags=["suggestions"])


def _get_setting(db: Session, key: str, default: str = "") -> str:
    row = db.get(AppSettings, key)
    return row.value if row else default


@router.post("", response_model=SuggestionResponse)
def get_suggestions(body: SuggestionRequest, db: Session = Depends(get_db)):
    mode = _get_setting(db, "suggestion_mode", "static")
    readings = {mid: r.model_dump() for mid, r in body.readings.items()}
    thresholds = {mid: t.model_dump() for mid, t in body.thresholds.items()}

    if mode == "gpt":
        api_key = _get_setting(db, "gpt_api_key")
        if not api_key:
            raise HTTPException(status_code=400, detail="GPT API key not configured. Add an API key in settings.")
        engine = gpt_suggestion_engine.GptSuggestionEngine(api_key=api_key, db=db)
        suggestion_text, cached = engine.get_suggestion(body.plant_id, readings, thresholds)
        return SuggestionResponse(
            suggestions=[{"condition_code": None, "message": suggestion_text, "severity": "ok"}],
            engine="ai",
            cached=cached,
        )

    items = static_suggestion_engine.evaluate(readings, thresholds, db)
    return SuggestionResponse(suggestions=items, engine="static", cached=False)

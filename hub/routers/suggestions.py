from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from hub.db.database import SessionLocal, get_db
from hub.models.models import AppSettings, Plant
from hub.schemas.suggestion import SuggestionRequest, SuggestionResponse
from hub.services import static_suggestion_engine
from hub.services.gpt_suggestion_engine import (
    GptServiceUnavailableError,
    GptSuggestionEngine,
    GptTimeoutError,
)

router = APIRouter(prefix="/api/suggestions", tags=["suggestions"])

_cached_engine: "tuple[str, GptSuggestionEngine] | None" = None


def _get_setting(db: Session, key: str, default: str = "") -> str:
    row = db.get(AppSettings, key)
    return row.value if row else default


@router.post("", response_model=SuggestionResponse)
def get_suggestions(body: SuggestionRequest, db: Session = Depends(get_db)):
    # B3: validate plant_id exists in the DB before passing to engine or cache
    if db.get(Plant, body.plant_id) is None:
        raise HTTPException(status_code=404, detail="Plant not found")

    mode = _get_setting(db, "suggestion_mode", "static")
    readings = {mid: r.model_dump() for mid, r in body.readings.items()}
    thresholds = {mid: t.model_dump() for mid, t in body.thresholds.items()}

    if mode == "gpt":
        api_key = _get_setting(db, "gpt_api_key")
        if not api_key:
            raise HTTPException(status_code=400, detail="GPT API key not configured. Add an API key in settings.")
        global _cached_engine
        if _cached_engine is None or _cached_engine[0] != api_key:
            _cached_engine = (api_key, GptSuggestionEngine(api_key=api_key, session_factory=SessionLocal))
        engine = _cached_engine[1]
        try:
            suggestion_text, cached = engine.get_suggestion(body.plant_id, readings, thresholds, db=db)
        except GptTimeoutError:
            raise HTTPException(status_code=504, detail="OpenAI request timed out")
        except GptServiceUnavailableError:
            raise HTTPException(status_code=502, detail="Suggestion service unavailable")
        return SuggestionResponse(
            suggestions=[{"condition_code": None, "message": suggestion_text, "severity": "ok"}],
            engine="ai",
            cached=cached,
        )

    items = static_suggestion_engine.evaluate(readings, thresholds, db)
    return SuggestionResponse(suggestions=items, engine="static", cached=False)

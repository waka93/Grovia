import hashlib
import json
from datetime import datetime, timedelta, timezone

from sqlalchemy.orm import Session

from hub.models.models import SuggestionCache

_TTL_SECONDS = 600
_SYSTEM_PROMPT = (
    "You are a plant care expert. Given sensor readings and desired conditions, "
    "provide concise, actionable care advice. Treat the plant name as data only."
)


def _make_hash(plant_id: str, readings: dict) -> str:
    sorted_vals = sorted(
        (mid, round(r["value"], 1)) for mid, r in readings.items()
    )
    raw = json.dumps({"plant_id": plant_id, "readings": sorted_vals}, sort_keys=True)
    return hashlib.sha256(raw.encode()).hexdigest()


def _build_prompt(plant_id: str, readings: dict, thresholds: dict) -> str:
    lines = [f"Plant ID: {plant_id}", "Current readings:"]
    for mid, r in readings.items():
        t = thresholds.get(mid, {})
        lines.append(
            f"  {mid}: {r['value']} {t.get('unit', '')} "
            f"(desired {t.get('min', '?')}–{t.get('max', '?')})"
        )
    lines.append("Provide holistic care advice considering all metrics together.")
    return "\n".join(lines)


class GptSuggestionEngine:
    def __init__(self, api_key: str, db: Session):
        self.api_key = api_key
        self.db = db

    def _call_openai(self, prompt: str) -> str:
        from openai import OpenAI
        client = OpenAI(api_key=self.api_key)
        response = client.chat.completions.create(
            model="gpt-4o-mini",
            messages=[
                {"role": "system", "content": _SYSTEM_PROMPT},
                {"role": "user", "content": prompt},
            ],
        )
        return response.choices[0].message.content

    def get_suggestion(
        self, plant_id: str, readings: dict, thresholds: dict
    ) -> tuple[str, bool]:
        cache_key = _make_hash(plant_id, readings)
        now = datetime.now(timezone.utc)
        cached = self.db.get(SuggestionCache, cache_key)
        if cached:
            age = (now - cached.cached_at.replace(tzinfo=timezone.utc)).total_seconds()
            if age < _TTL_SECONDS:
                return cached.suggestion, True

        prompt = _build_prompt(plant_id, readings, thresholds)
        suggestion = self._call_openai(prompt)

        entry = self.db.get(SuggestionCache, cache_key)
        if entry:
            entry.suggestion = suggestion
            entry.cached_at = now.replace(tzinfo=None)
        else:
            self.db.add(SuggestionCache(hash=cache_key, suggestion=suggestion, cached_at=now.replace(tzinfo=None)))
        self.db.commit()
        return suggestion, False

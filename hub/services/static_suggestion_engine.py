import json
import logging

from sqlalchemy.orm import Session

from hub.models.models import MetricConfig

logger = logging.getLogger(__name__)

_DEFAULT_CONDITION_CODES: dict[str, dict[str, str]] = {
    "soil_moisture": {"LOW": "SOIL_DRY", "HIGH": "SOIL_WET"},
    "temperature": {"LOW": "TEMP_LOW", "HIGH": "TEMP_HIGH"},
    "light": {"LOW": "LIGHT_LOW", "HIGH": "LIGHT_HIGH"},
    "ph": {"LOW": "PH_LOW", "HIGH": "PH_HIGH"},
}

_MESSAGES: dict[str, str] = {
    "SOIL_DRY": "Soil moisture is critically low. Consider watering.",
    "SOIL_WET": "Soil moisture is too high. Reduce watering.",
    "TEMP_LOW": "Temperature is too low. Move to a warmer location.",
    "TEMP_HIGH": "Temperature is too high. Move to a cooler location.",
    "LIGHT_LOW": "Light level is too low. Move to a brighter spot.",
    "LIGHT_HIGH": "Light level is too high. Provide some shade.",
    "PH_LOW": "pH is too low. Adjust soil acidity.",
    "PH_HIGH": "pH is too high. Adjust soil alkalinity.",
    "OK": "Conditions are optimal.",
}


def evaluate(
    readings: dict[str, dict],
    thresholds: dict[str, dict],
    db: Session,
) -> list[dict]:
    suggestions = []
    for metric_id, reading in readings.items():
        if metric_id not in thresholds:
            continue
        t = thresholds[metric_id]
        value = reading["value"]
        min_val = t["min"]
        max_val = t["max"]

        db_metric = db.get(MetricConfig, metric_id)
        if db_metric:
            try:
                codes = json.loads(db_metric.condition_codes)
            except (json.JSONDecodeError, TypeError, ValueError):
                logger.warning("Corrupt condition_codes for metric %r; using defaults", metric_id)
                codes = _DEFAULT_CONDITION_CODES.get(metric_id, {})
        else:
            codes = _DEFAULT_CONDITION_CODES.get(metric_id, {})

        if not codes:
            continue

        if value < min_val:
            code = codes.get("LOW", f"{metric_id}_LOW")[:128]
            severity = "low"
        elif value > max_val:
            code = codes.get("HIGH", f"{metric_id}_HIGH")[:128]
            severity = "high"
        else:
            code = "OK"
            severity = "ok"

        suggestions.append({
            "condition_code": code,
            "message": _MESSAGES.get(code, code),
            "severity": severity,
        })
    return suggestions

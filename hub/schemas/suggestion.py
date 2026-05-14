import math
import re
from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator, model_validator

_METRIC_ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,128}$")


class ReadingInput(BaseModel):
    value: float
    timestamp: str = Field(..., max_length=64)

    @field_validator("value")
    @classmethod
    def value_must_be_finite(cls, v: float) -> float:
        if not math.isfinite(v):
            raise ValueError("value must be a finite number")
        return v

    @field_validator("timestamp")
    @classmethod
    def timestamp_must_be_iso8601(cls, v: str) -> str:
        try:
            datetime.fromisoformat(v.replace("Z", "+00:00"))
        except (ValueError, AttributeError):
            raise ValueError("timestamp must be a valid ISO-8601 datetime string")
        return v


class ThresholdInput(BaseModel):
    min: float
    max: float
    unit: str = Field(..., max_length=64)

    @field_validator("min", "max")
    @classmethod
    def bounds_must_be_finite(cls, v: float) -> float:
        if not math.isfinite(v):
            raise ValueError("threshold values must be finite numbers")
        return v

    @field_validator("unit")
    @classmethod
    def unit_no_control_chars(cls, v: str) -> str:
        if any(ord(c) < 32 for c in v):
            raise ValueError("unit must not contain control characters")
        return v

    @model_validator(mode="after")
    def max_must_be_gte_min(self) -> "ThresholdInput":
        if self.max < self.min:
            raise ValueError("max must be >= min")
        return self


class SuggestionRequest(BaseModel):
    plant_id: str = Field(..., max_length=255, pattern=r"^[A-Za-z0-9_-]{1,255}$")
    readings: dict[str, ReadingInput] = Field(default={}, max_length=50)
    thresholds: dict[str, ThresholdInput] = Field(default={}, max_length=50)

    @model_validator(mode="after")
    def validate_metric_keys(self) -> "SuggestionRequest":
        for key in list(self.readings) + list(self.thresholds):
            if not _METRIC_ID_RE.match(key):
                raise ValueError(f"metric_id key {key!r} must match [A-Za-z0-9_-]{{1,128}}")
        return self


class SuggestionItem(BaseModel):
    condition_code: Optional[str] = Field(default=None, max_length=128)  # M5: Optional — null in AI mode
    message: str = Field(..., max_length=8192)
    severity: Literal["ok", "low", "high"]


class SuggestionResponse(BaseModel):
    suggestions: list[SuggestionItem]
    engine: Literal["static", "ai"]
    cached: bool

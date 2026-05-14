import math
import re
from typing import Optional

from pydantic import BaseModel, Field, field_validator, model_validator

_METRIC_ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,128}$")


class ReadingInput(BaseModel):
    value: float
    timestamp: str

    @field_validator("value")
    @classmethod
    def value_must_be_finite(cls, v: float) -> float:
        if not math.isfinite(v):
            raise ValueError("value must be a finite number")
        return v


class ThresholdInput(BaseModel):
    min: float
    max: float
    unit: str

    @field_validator("min", "max")
    @classmethod
    def bounds_must_be_finite(cls, v: float) -> float:
        if not math.isfinite(v):
            raise ValueError("threshold values must be finite numbers")
        return v


class SuggestionRequest(BaseModel):
    plant_id: str = Field(..., max_length=255)
    readings: dict[str, ReadingInput] = Field(default={}, max_length=50)
    thresholds: dict[str, ThresholdInput] = Field(default={}, max_length=50)

    @model_validator(mode="after")
    def validate_metric_keys(self) -> "SuggestionRequest":
        for key in list(self.readings) + list(self.thresholds):
            if not _METRIC_ID_RE.match(key):
                raise ValueError(f"metric_id key {key!r} must match [A-Za-z0-9_-]{{1,128}}")
        return self


class SuggestionItem(BaseModel):
    condition_code: Optional[str] = None  # M5: Optional — null in AI mode
    message: str
    severity: str


class SuggestionResponse(BaseModel):
    suggestions: list[SuggestionItem]
    engine: str
    cached: bool

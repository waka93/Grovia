from typing import Optional

from pydantic import BaseModel, Field


class ReadingInput(BaseModel):
    value: float
    timestamp: str


class ThresholdInput(BaseModel):
    min: float
    max: float
    unit: str


class SuggestionRequest(BaseModel):
    plant_id: str = Field(..., max_length=255)  # B6
    readings: dict[str, ReadingInput]
    thresholds: dict[str, ThresholdInput]


class SuggestionItem(BaseModel):
    condition_code: Optional[str] = None  # M5: Optional — null in AI mode
    message: str
    severity: str


class SuggestionResponse(BaseModel):
    suggestions: list[SuggestionItem]
    engine: str
    cached: bool

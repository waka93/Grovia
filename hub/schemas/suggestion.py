from pydantic import BaseModel


class ReadingInput(BaseModel):
    value: float
    timestamp: str


class ThresholdInput(BaseModel):
    min: float
    max: float
    unit: str


class SuggestionRequest(BaseModel):
    plant_id: str
    readings: dict[str, ReadingInput]
    thresholds: dict[str, ThresholdInput]


class SuggestionItem(BaseModel):
    condition_code: str
    message: str
    severity: str


class SuggestionResponse(BaseModel):
    suggestions: list[SuggestionItem]
    engine: str
    cached: bool

from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field, model_validator


class MetricThresholdSchema(BaseModel):
    desired_min: float  # M8: removed ge=0 — negative temperatures are valid
    desired_max: float
    source: str

    @model_validator(mode="after")
    def max_must_be_gte_min(self) -> "MetricThresholdSchema":
        if self.desired_max < self.desired_min:
            raise ValueError("desired_max must be >= desired_min")
        return self


class PlantCreate(BaseModel):
    name: str = Field(..., max_length=255)
    species_id: str = Field(..., max_length=255)
    species_name: str = Field(..., max_length=255)
    type_id: str = Field(..., max_length=128)
    node_id: Optional[str] = Field(default=None, max_length=128, pattern=r"^[A-Za-z0-9_-]+$")
    thresholds: dict[str, MetricThresholdSchema] = {}
    photo_url: Optional[str] = Field(default=None, max_length=1024)


class PlantResponse(BaseModel):
    id: str
    name: str
    species_id: str
    species_name: str
    type_id: str
    node_id: Optional[str]  # B8: optional
    thresholds: dict[str, MetricThresholdSchema]
    photo_url: Optional[str]
    created_at: datetime

    model_config = {"from_attributes": True}

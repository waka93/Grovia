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
    name: str
    species_id: str
    species_name: str
    type_id: str
    node_id: Optional[str] = None  # B8: optional — plant can exist without a paired node
    thresholds: dict[str, MetricThresholdSchema] = {}
    photo_url: Optional[str] = None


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

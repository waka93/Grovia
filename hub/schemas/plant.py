from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class MetricThresholdSchema(BaseModel):
    desired_min: float = Field(ge=0)
    desired_max: float
    source: str


class PlantCreate(BaseModel):
    name: str
    species_id: str
    species_name: str
    type_id: str
    node_id: str
    thresholds: dict[str, MetricThresholdSchema] = {}
    photo_url: Optional[str] = None


class PlantResponse(BaseModel):
    id: str
    name: str
    species_id: str
    species_name: str
    type_id: str
    node_id: str
    thresholds: dict[str, MetricThresholdSchema]
    photo_url: Optional[str]
    created_at: datetime

    model_config = {"from_attributes": True}

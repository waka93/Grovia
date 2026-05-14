import math
import re
from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator, model_validator

_METRIC_ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,128}$")


class MetricThresholdSchema(BaseModel):
    desired_min: float  # M8: removed ge=0 — negative temperatures are valid
    desired_max: float
    source: Literal["openplantbook", "trefle", "manual"]

    @field_validator("desired_min", "desired_max")
    @classmethod
    def must_be_finite(cls, v: float) -> float:
        if not math.isfinite(v):
            raise ValueError("threshold values must be finite numbers")
        return v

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
    node_id: Optional[str] = Field(default=None, max_length=64, pattern=r"^[A-Za-z0-9_-]{1,64}$")
    thresholds: dict[str, MetricThresholdSchema] = Field(default={}, max_length=50)
    photo_url: Optional[str] = Field(default=None, max_length=1024)

    @field_validator("name", "species_name", "species_id", "type_id", mode="before")
    @classmethod
    def no_control_chars(cls, v: str) -> str:
        if any(ord(c) < 32 for c in str(v)):
            raise ValueError("must not contain control characters")
        return v

    @field_validator("photo_url", mode="before")
    @classmethod
    def validate_photo_url(cls, v: Optional[str]) -> Optional[str]:
        if v is not None and not str(v).startswith(("http://", "https://")):
            raise ValueError("photo_url must start with http:// or https://")
        return v

    @model_validator(mode="after")
    def validate_threshold_keys(self) -> "PlantCreate":
        for key in self.thresholds:
            if not _METRIC_ID_RE.match(key):
                raise ValueError(f"threshold metric_id {key!r} must match [A-Za-z0-9_-]{{1,128}}")
        return self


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

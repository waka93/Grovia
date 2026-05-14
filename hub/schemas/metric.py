import re
from datetime import datetime

from pydantic import BaseModel, Field, field_validator

_CONDITION_CODE_KEY_RE = re.compile(r"^[A-Za-z0-9_-]{1,64}$")


class MetricConfigCreate(BaseModel):
    id: str = Field(..., max_length=128, pattern=r"^[A-Za-z0-9_-]{1,128}$")
    label: str = Field(..., max_length=128)
    unit: str = Field(..., max_length=32)
    condition_codes: dict[str, str] = Field(..., max_length=20)
    sensor_type: str = Field(..., max_length=64)

    @field_validator("label", "unit", "sensor_type")
    @classmethod
    def no_control_chars(cls, v: str) -> str:
        if any(ord(c) < 32 for c in v):
            raise ValueError("must not contain control characters")
        return v

    @field_validator("condition_codes")
    @classmethod
    def validate_condition_code_lengths(cls, v: dict) -> dict:
        for key, value in v.items():
            if not _CONDITION_CODE_KEY_RE.match(key):
                raise ValueError(f"condition_codes key {key!r} must match [A-Za-z0-9_-]{{1,64}}")
            if len(value) > 128:
                raise ValueError(f"condition_codes value for {key!r} exceeds 128 characters")
            if any(ord(c) < 32 for c in value):
                raise ValueError(f"condition_codes value for {key!r} must not contain control characters")
        return v


class MetricConfigResponse(BaseModel):
    id: str
    label: str
    unit: str
    condition_codes: dict[str, str]
    sensor_type: str

    model_config = {"from_attributes": True}


# B11: used by GET /api/plants/{plant_id}/readings
class SensorReadingResponse(BaseModel):
    node_id: str
    metric_id: str
    value: float
    timestamp: datetime

    model_config = {"from_attributes": True}


# SensorNodeResponse moved to hub/schemas/node.py

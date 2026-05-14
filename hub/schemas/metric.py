from datetime import datetime

from pydantic import BaseModel, Field


class MetricConfigCreate(BaseModel):
    id: str = Field(..., max_length=128, pattern=r"^[A-Za-z0-9_-]{1,128}$")
    label: str = Field(..., max_length=128)
    unit: str = Field(..., max_length=32)
    condition_codes: dict[str, str] = Field(..., max_length=20)
    sensor_type: str = Field(..., max_length=64)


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

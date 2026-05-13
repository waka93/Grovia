from datetime import datetime

from pydantic import BaseModel


class MetricConfigCreate(BaseModel):
    id: str
    label: str
    unit: str
    condition_codes: dict[str, str]
    sensor_type: str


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

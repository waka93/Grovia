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

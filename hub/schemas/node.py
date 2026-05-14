from datetime import datetime
from typing import Optional

from pydantic import BaseModel


class SensorNodeResponse(BaseModel):
    id: str
    name: str
    metrics: list[str]
    actuators: list[str]
    last_seen: Optional[datetime]
    polling_interval_seconds: int
    firmware: Optional[str]

    model_config = {"from_attributes": True}

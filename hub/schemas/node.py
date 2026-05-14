from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel


class SensorNodeResponse(BaseModel):
    id: str
    name: str
    metrics: List[str]
    actuators: List[str]
    last_seen: Optional[datetime]
    polling_interval_seconds: int
    firmware: Optional[str]

    model_config = {"from_attributes": True}

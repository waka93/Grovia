import json

import hub.mqtt.client as _mqtt_mod
import hub.services.irrigation_monitor as _monitor_mod
from fastapi import APIRouter, Depends, HTTPException, Path
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import AppSettings, SensorNode
from hub.services.irrigation_monitor import _DEFAULT_CAP_SECONDS

router = APIRouter(prefix="/api/irrigation", tags=["irrigation"])

_NODE_ID_PATTERN = r"^[A-Za-z0-9_-]{1,64}$"


class IrrigationBody(BaseModel):
    actuator_id: str = Field(default="relay_1", max_length=64, pattern=r"^[A-Za-z0-9_-]+$")


def _get_cap(db: Session) -> int:
    row = db.get(AppSettings, "irrigation_cap_seconds")
    try:
        cap = int(row.value) if row else _DEFAULT_CAP_SECONDS
    except (ValueError, TypeError):
        cap = _DEFAULT_CAP_SECONDS
    return max(1, min(cap, 3600))


def _validate_actuator(node: SensorNode, actuator_id: str) -> None:
    try:
        registered = json.loads(node.actuators)
    except (json.JSONDecodeError, TypeError):
        registered = []
    if not registered or actuator_id not in registered:
        raise HTTPException(status_code=422, detail="Unknown actuator")


@router.post("/{node_id}/trigger", status_code=204)
def trigger_irrigation(
    node_id: str = Path(..., pattern=_NODE_ID_PATTERN),
    body: IrrigationBody = ...,
    db: Session = Depends(get_db),
):
    node = db.get(SensorNode, node_id)
    if node is None:
        raise HTTPException(status_code=404, detail="Node not found")

    _validate_actuator(node, body.actuator_id)

    cap = _get_cap(db)
    topic = f"grovia/nodes/{node_id}/actuators/{body.actuator_id}/command"
    payload = json.dumps({"action": "ON", "durationSeconds": cap})

    # Access module-level singletons at call time (not at import time — they start as None)
    client = _mqtt_mod.mqtt_client
    if client is not None:
        client.publish(topic, payload, qos=1)

    monitor = _monitor_mod.monitor_instance
    if monitor is not None:
        monitor.mark_triggered(node_id)
        monitor.add_active(node_id, body.actuator_id)
        monitor.schedule_safety_off(node_id, body.actuator_id, cap)


@router.post("/{node_id}/stop", status_code=204)
def stop_irrigation(
    node_id: str = Path(..., pattern=_NODE_ID_PATTERN),
    body: IrrigationBody = ...,
    db: Session = Depends(get_db),
):
    node = db.get(SensorNode, node_id)
    if node is None:
        raise HTTPException(status_code=404, detail="Node not found")

    _validate_actuator(node, body.actuator_id)

    topic = f"grovia/nodes/{node_id}/actuators/{body.actuator_id}/command"
    payload = json.dumps({"action": "OFF", "durationSeconds": 0})

    client = _mqtt_mod.mqtt_client
    if client is not None:
        client.publish(topic, payload, qos=1)

    monitor = _monitor_mod.monitor_instance
    if monitor is not None:
        monitor.clear_triggered(node_id)
        monitor.cancel_safety_off(node_id)

import json

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import AppSettings, SensorNode

router = APIRouter(prefix="/api/irrigation", tags=["irrigation"])

_DEFAULT_CAP_SECONDS = 300


class IrrigationBody(BaseModel):
    actuator_id: str = Field(default="relay_1", pattern=r"^[A-Za-z0-9_-]+$")  # B7


def _get_cap(db: Session) -> int:
    row = db.get(AppSettings, "irrigation_cap_seconds")
    return int(row.value) if row else _DEFAULT_CAP_SECONDS


def _validate_actuator(node: SensorNode, actuator_id: str) -> None:
    """B7: Raise 422 if actuator_id is not in the node's registered actuators."""
    try:
        registered = json.loads(node.actuators)
    except (json.JSONDecodeError, TypeError):
        registered = []
    if registered and actuator_id not in registered:
        raise HTTPException(status_code=422, detail="Unknown actuator")


@router.post("/{node_id}/trigger", status_code=204)
def trigger_irrigation(node_id: str, body: IrrigationBody, db: Session = Depends(get_db)):
    # B3: verify node is registered
    node = db.get(SensorNode, node_id)
    if node is None:
        raise HTTPException(status_code=404, detail="Node not found")

    # B7: validate actuator_id against registered actuators
    _validate_actuator(node, body.actuator_id)

    cap = _get_cap(db)
    topic = f"grovia/nodes/{node_id}/actuators/{body.actuator_id}/command"
    payload = json.dumps({"action": "ON", "durationSeconds": cap})

    # Import module-level singletons (set at startup)
    from hub.mqtt.client import mqtt_client
    from hub.services.irrigation_monitor import monitor_instance

    if mqtt_client is not None:
        mqtt_client.publish(topic, payload, qos=1)

    # Update debounce tracker so automatic monitor respects manual trigger
    if monitor_instance is not None:
        from datetime import datetime, timezone
        monitor_instance._last_triggered[node_id] = datetime.now(timezone.utc)


@router.post("/{node_id}/stop", status_code=204)
def stop_irrigation(node_id: str, body: IrrigationBody, db: Session = Depends(get_db)):
    # B3: verify node is registered
    node = db.get(SensorNode, node_id)
    if node is None:
        raise HTTPException(status_code=404, detail="Node not found")

    # B7: validate actuator_id against registered actuators
    _validate_actuator(node, body.actuator_id)

    topic = f"grovia/nodes/{node_id}/actuators/{body.actuator_id}/command"
    payload = json.dumps({"action": "OFF", "durationSeconds": 0})

    from hub.mqtt.client import mqtt_client
    from hub.services.irrigation_monitor import monitor_instance

    if mqtt_client is not None:
        mqtt_client.publish(topic, payload, qos=1)

    # Clear debounce so monitor can re-trigger when moisture is low again
    if monitor_instance is not None:
        monitor_instance._last_triggered.pop(node_id, None)

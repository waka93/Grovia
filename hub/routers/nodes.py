import json
import logging

from fastapi import APIRouter, Depends, HTTPException, Path
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import Plant, SensorNode
from hub.schemas.node import SensorNodeResponse

router = APIRouter(prefix="/api/nodes", tags=["nodes"])
logger = logging.getLogger(__name__)

_NODE_ID_PATTERN = r"^[A-Za-z0-9_-]{1,64}$"


class PairBody(BaseModel):
    plant_id: str = Field(..., max_length=255, pattern=r"^[A-Za-z0-9_-]{1,255}$")


class IntervalBody(BaseModel):
    seconds: int = Field(ge=10, le=86400)


@router.get("", response_model=list[SensorNodeResponse])
def list_nodes(db: Session = Depends(get_db)):
    result = []
    for n in db.query(SensorNode).all():
        try:
            result.append(SensorNodeResponse(
                id=n.id,
                name=n.name,
                metrics=json.loads(n.metrics),
                actuators=json.loads(n.actuators),
                last_seen=n.last_seen,
                polling_interval_seconds=n.polling_interval_seconds,
                firmware=n.firmware,
            ))
        except (json.JSONDecodeError, TypeError, ValueError):
            logger.warning("Skipping corrupt node record %r", n.id)
    return result


@router.post("/{node_id}/pair", status_code=204)
def pair_node(
    node_id: str = Path(..., pattern=_NODE_ID_PATTERN),
    body: PairBody = ...,
    db: Session = Depends(get_db),
):
    plant = db.get(Plant, body.plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")
    # B8: verify the sensor node is registered before pairing
    node = db.get(SensorNode, node_id)
    if node is None:
        raise HTTPException(status_code=404, detail="Node not found")
    plant.node_id = node_id
    db.commit()


@router.put("/{node_id}/interval", status_code=204)
def set_interval(
    node_id: str = Path(..., pattern=_NODE_ID_PATTERN),
    body: IntervalBody = ...,
    db: Session = Depends(get_db),
):
    node = db.get(SensorNode, node_id)
    if not node:
        raise HTTPException(status_code=404, detail="Node not found")
    node.polling_interval_seconds = body.seconds
    db.commit()

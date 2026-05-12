from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import Plant

router = APIRouter(prefix="/api/irrigation", tags=["irrigation"])


class IrrigationBody(BaseModel):
    actuator_id: str = "relay_1"


@router.post("/{node_id}/trigger", status_code=204)
def trigger_irrigation(node_id: str, body: IrrigationBody, db: Session = Depends(get_db)):
    pass


@router.post("/{node_id}/stop", status_code=204)
def stop_irrigation(node_id: str, body: IrrigationBody, db: Session = Depends(get_db)):
    pass

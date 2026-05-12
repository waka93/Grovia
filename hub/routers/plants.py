import json
import uuid
from datetime import datetime

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import Plant
from hub.schemas.plant import PlantCreate, PlantResponse

router = APIRouter(prefix="/api/plants", tags=["plants"])


def _to_response(plant: Plant) -> PlantResponse:
    return PlantResponse(
        id=plant.id,
        name=plant.name,
        species_id=plant.species_id,
        species_name=plant.species_name,
        type_id=plant.type_id,
        node_id=plant.node_id,
        thresholds=json.loads(plant.thresholds),
        photo_url=plant.photo_url,
        created_at=plant.created_at,
    )


@router.get("", response_model=list[PlantResponse])
def list_plants(db: Session = Depends(get_db)):
    return [_to_response(p) for p in db.query(Plant).all()]


@router.post("", response_model=PlantResponse, status_code=201)
def create_plant(body: PlantCreate, db: Session = Depends(get_db)):
    plant = Plant(
        id=str(uuid.uuid4()),
        name=body.name,
        species_id=body.species_id,
        species_name=body.species_name,
        type_id=body.type_id,
        node_id=body.node_id,
        thresholds=json.dumps({k: v.model_dump() for k, v in body.thresholds.items()}),
        photo_url=body.photo_url,
        created_at=datetime.utcnow(),
    )
    db.add(plant)
    db.commit()
    db.refresh(plant)
    return _to_response(plant)


@router.delete("/{plant_id}", status_code=204)
def delete_plant(plant_id: str, db: Session = Depends(get_db)):
    plant = db.get(Plant, plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")
    db.delete(plant)
    db.commit()

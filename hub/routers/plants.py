import json
import uuid
from datetime import datetime

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import MetricConfig, Plant, SensorReading
from hub.schemas.metric import MetricConfigResponse, SensorReadingResponse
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
    # M3: publish tombstone event
    from hub.mqtt.client import mqtt_client
    if mqtt_client is not None:
        mqtt_client.publish(
            "grovia/hub/events/plant_removed",
            json.dumps({"plant_id": plant_id}),
            qos=1,
        )


# B11: GET /api/plants/{plant_id}/metrics
@router.get("/{plant_id}/metrics", response_model=list[MetricConfigResponse])
def get_plant_metrics(plant_id: str, db: Session = Depends(get_db)):
    plant = db.get(Plant, plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")
    # Return all MetricConfig rows — mobile app filters client-side (RFC §B11)
    metrics = db.query(MetricConfig).all()
    return [
        MetricConfigResponse(
            id=m.id,
            label=m.label,
            unit=m.unit,
            condition_codes=json.loads(m.condition_codes),
            sensor_type=m.sensor_type,
        )
        for m in metrics
    ]


# B11: GET /api/plants/{plant_id}/readings
@router.get("/{plant_id}/readings", response_model=dict[str, SensorReadingResponse])
def get_plant_readings(plant_id: str, db: Session = Depends(get_db)):
    plant = db.get(Plant, plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")
    if not plant.node_id:
        return {}

    # For each metric, fetch the most recent reading for this plant's node
    result: dict[str, SensorReadingResponse] = {}
    # Get distinct metric_ids that have readings for this node
    subq = (
        db.query(SensorReading.metric_id)
        .filter(SensorReading.node_id == plant.node_id)
        .distinct()
    )
    for (metric_id,) in subq:
        latest = (
            db.query(SensorReading)
            .filter_by(node_id=plant.node_id, metric_id=metric_id)
            .order_by(SensorReading.timestamp.desc())
            .first()
        )
        if latest:
            result[metric_id] = SensorReadingResponse(
                node_id=latest.node_id,
                metric_id=latest.metric_id,
                value=latest.value,
                timestamp=latest.timestamp,
            )
    return result

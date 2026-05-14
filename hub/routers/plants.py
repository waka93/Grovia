import json
import logging
import uuid
from datetime import datetime, timezone

import hub.mqtt.client as _mqtt_mod
from fastapi import APIRouter, Depends, HTTPException, Path
from sqlalchemy.exc import IntegrityError
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import MetricConfig, Plant, PlantMetric, SensorNode, SensorReading
from hub.schemas.metric import MetricConfigResponse, SensorReadingResponse
from hub.schemas.plant import PlantCreate, PlantResponse

router = APIRouter(prefix="/api/plants", tags=["plants"])
logger = logging.getLogger(__name__)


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
    result = []
    for p in db.query(Plant).all():
        try:
            result.append(_to_response(p))
        except (json.JSONDecodeError, TypeError, ValueError):
            logger.warning("Skipping corrupt plant record %r", p.id)
    return result


@router.post("", response_model=PlantResponse, status_code=201)
def create_plant(body: PlantCreate, db: Session = Depends(get_db)):
    # B8: validate node_id if provided
    if body.node_id is not None:
        node = db.get(SensorNode, body.node_id)
        if node is None:
            raise HTTPException(status_code=404, detail="Node not found")

    plant = Plant(
        id=str(uuid.uuid4()),
        name=body.name,
        species_id=body.species_id,
        species_name=body.species_name,
        type_id=body.type_id,
        node_id=body.node_id,
        thresholds=json.dumps({k: v.model_dump() for k, v in body.thresholds.items()}),
        photo_url=body.photo_url,
        created_at=datetime.now(timezone.utc).replace(tzinfo=None),  # M16
    )
    db.add(plant)
    db.commit()
    db.refresh(plant)
    return _to_response(plant)


# B10: GET /api/plants/{plant_id} — placed before sub-routes to avoid routing conflicts.
# NOTE: This endpoint is not in the RFC but is required by the mobile client (RFC gap).
@router.get("/{plant_id}", response_model=PlantResponse)
def get_plant(plant_id: str = Path(..., max_length=255, pattern=r"^[A-Za-z0-9_-]{1,255}$"), db: Session = Depends(get_db)):
    plant = db.get(Plant, plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")
    try:
        return _to_response(plant)
    except (json.JSONDecodeError, TypeError, ValueError):
        logger.error("Corrupt plant record %r", plant_id)
        raise HTTPException(status_code=500, detail="Plant data is corrupt")


@router.delete("/{plant_id}", status_code=204)
def delete_plant(plant_id: str = Path(..., max_length=255, pattern=r"^[A-Za-z0-9_-]{1,255}$"), db: Session = Depends(get_db)):
    plant = db.get(Plant, plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")
    db.delete(plant)
    db.commit()
    # M3: publish tombstone event (access singleton at call time — starts as None)
    client = _mqtt_mod.mqtt_client
    if client is not None:
        client.publish(
            "grovia/hub/events/plant_removed",
            json.dumps({"plant_id": plant_id}),
            qos=1,
        )


class AssociateMetricBody(BaseModel):
    metric_id: str = Field(..., max_length=128, pattern=r"^[A-Za-z0-9_-]{1,128}$")


# B11: GET /api/plants/{plant_id}/metrics
@router.get("/{plant_id}/metrics", response_model=list[MetricConfigResponse])
def get_plant_metrics(plant_id: str = Path(..., max_length=255, pattern=r"^[A-Za-z0-9_-]{1,255}$"), db: Session = Depends(get_db)):
    plant = db.get(Plant, plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")

    # Return only explicitly associated metrics; empty list if none associated yet
    associations = db.query(PlantMetric).filter_by(plant_id=plant_id).all()
    metric_ids = {a.metric_id for a in associations}
    metrics = db.query(MetricConfig).filter(MetricConfig.id.in_(metric_ids)).all() if metric_ids else []

    result = []
    for m in metrics:
        try:
            result.append(MetricConfigResponse(
                id=m.id,
                label=m.label,
                unit=m.unit,
                condition_codes=json.loads(m.condition_codes),
                sensor_type=m.sensor_type,
            ))
        except (json.JSONDecodeError, TypeError, ValueError):
            logger.warning("Skipping corrupt metric record %r for plant %r", m.id, plant_id)
    return result


# B11: POST /api/plants/{plant_id}/metrics
@router.post("/{plant_id}/metrics", response_model=MetricConfigResponse, status_code=201)
def associate_plant_metric(plant_id: str = Path(..., max_length=255, pattern=r"^[A-Za-z0-9_-]{1,255}$"), body: AssociateMetricBody = ..., db: Session = Depends(get_db)):
    plant = db.get(Plant, plant_id)
    if not plant:
        raise HTTPException(status_code=404, detail="Plant not found")

    metric = db.get(MetricConfig, body.metric_id)
    if not metric:
        raise HTTPException(status_code=404, detail="MetricConfig not found")

    existing = db.get(PlantMetric, (plant_id, body.metric_id))
    if existing:
        raise HTTPException(status_code=409, detail="Metric already associated with plant")

    db.add(PlantMetric(plant_id=plant_id, metric_id=body.metric_id))
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Metric already associated with plant")
    try:
        return MetricConfigResponse(
            id=metric.id,
            label=metric.label,
            unit=metric.unit,
            condition_codes=json.loads(metric.condition_codes),
            sensor_type=metric.sensor_type,
        )
    except (json.JSONDecodeError, TypeError, ValueError):
        logger.error("Corrupt metric record %r", body.metric_id)
        raise HTTPException(status_code=500, detail="Metric data is corrupt")


# B11: GET /api/plants/{plant_id}/readings
@router.get("/{plant_id}/readings", response_model=dict[str, SensorReadingResponse])
def get_plant_readings(plant_id: str = Path(..., max_length=255, pattern=r"^[A-Za-z0-9_-]{1,255}$"), db: Session = Depends(get_db)):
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

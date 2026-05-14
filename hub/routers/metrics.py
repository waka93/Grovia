import json
import logging

import hub.mqtt.client as _mqtt_mod
from fastapi import APIRouter, Depends, HTTPException, Path
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.models.models import MetricConfig
from hub.schemas.metric import MetricConfigCreate, MetricConfigResponse

router = APIRouter(prefix="/api/metrics", tags=["metrics"])
logger = logging.getLogger(__name__)


def _to_response(m: MetricConfig) -> MetricConfigResponse:
    return MetricConfigResponse(
        id=m.id,
        label=m.label,
        unit=m.unit,
        condition_codes=json.loads(m.condition_codes),
        sensor_type=m.sensor_type,
    )


@router.get("", response_model=list[MetricConfigResponse])
def list_metrics(db: Session = Depends(get_db)):
    result = []
    for m in db.query(MetricConfig).all():
        try:
            result.append(_to_response(m))
        except (json.JSONDecodeError, TypeError, ValueError):
            logger.warning("Skipping corrupt metric record %r", m.id)
    return result


@router.post("", response_model=MetricConfigResponse, status_code=201)
def create_metric(body: MetricConfigCreate, db: Session = Depends(get_db)):
    if db.get(MetricConfig, body.id):
        raise HTTPException(status_code=409, detail="Metric config already exists")
    metric = MetricConfig(
        id=body.id,
        label=body.label,
        unit=body.unit,
        condition_codes=json.dumps(body.condition_codes),
        sensor_type=body.sensor_type,
    )
    db.add(metric)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Metric config already exists")
    return _to_response(metric)


@router.delete("/{metric_id}", status_code=204)
def delete_metric(metric_id: str = Path(..., max_length=128, pattern=r"^[A-Za-z0-9_-]{1,128}$"), db: Session = Depends(get_db)):
    metric = db.get(MetricConfig, metric_id)
    if not metric:
        raise HTTPException(status_code=404, detail="Metric not found")
    db.delete(metric)
    db.commit()
    # M3: publish tombstone event (access singleton at call time — starts as None)
    client = _mqtt_mod.mqtt_client
    if client is not None:
        client.publish(
            "grovia/hub/events/metric_removed",
            json.dumps({"metric_id": metric_id}),
            qos=1,
        )

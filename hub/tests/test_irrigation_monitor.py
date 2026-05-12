# Behavior: IrrigationMonitor — threshold trigger, stale skip, debounce, safety OFF (AC-6, ADR-002)

import json
import uuid
from datetime import datetime, timedelta, timezone
from unittest.mock import MagicMock

import pytest
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

from hub.db.database import Base
from hub.models.models import AppSettings as AppSettingsModel, Plant, SensorReading
from hub.services.irrigation_monitor import IrrigationMonitor


@pytest.fixture
def db_session():
    engine = create_engine("sqlite:///:memory:", connect_args={"check_same_thread": False})
    with engine.connect() as conn:
        conn.execute(text("PRAGMA journal_mode=WAL"))
        conn.commit()
    Base.metadata.create_all(bind=engine)
    Session = sessionmaker(bind=engine)
    session = Session()
    session.add(AppSettingsModel(key="irrigation_cap_seconds", value="300"))
    session.commit()
    yield session
    session.close()


def _add_plant(session, node_id, soil_min=40.0, soil_max=70.0):
    plant = Plant(
        id=str(uuid.uuid4()),
        name="Test Plant",
        species_id="sp-1",
        species_name="Species",
        type_id="type-1",
        node_id=node_id,
        thresholds=json.dumps({
            "soil_moisture": {"desired_min": soil_min, "desired_max": soil_max, "source": "manual"}
        }),
    )
    session.add(plant)
    session.commit()
    return plant


def _add_reading(session, node_id, value, age_seconds=0):
    ts = datetime.now(timezone.utc) - timedelta(seconds=age_seconds)
    reading = SensorReading(node_id=node_id, metric_id="soil_moisture", value=value, timestamp=ts)
    session.add(reading)
    session.commit()
    return reading


@pytest.mark.asyncio
async def test_moisture_below_threshold_publishes_on_command(db_session):
    mqtt = MagicMock()
    _add_plant(db_session, node_id="node-1", soil_min=40.0)
    _add_reading(db_session, node_id="node-1", value=20.0)

    await IrrigationMonitor(db_session=db_session, mqtt_client=mqtt).check_once()

    mqtt.publish.assert_called_once()
    topic, payload = mqtt.publish.call_args[0]
    assert "node-1" in topic
    assert "actuators" in topic
    parsed = json.loads(payload) if isinstance(payload, str) else payload
    assert parsed["action"] == "ON"


@pytest.mark.asyncio
async def test_moisture_within_range_does_not_trigger(db_session):
    mqtt = MagicMock()
    _add_plant(db_session, node_id="node-2", soil_min=40.0, soil_max=70.0)
    _add_reading(db_session, node_id="node-2", value=55.0)

    await IrrigationMonitor(db_session=db_session, mqtt_client=mqtt).check_once()

    mqtt.publish.assert_not_called()


@pytest.mark.asyncio
async def test_stale_reading_older_than_5_minutes_is_skipped(db_session):
    mqtt = MagicMock()
    _add_plant(db_session, node_id="node-3", soil_min=40.0)
    _add_reading(db_session, node_id="node-3", value=10.0, age_seconds=400)

    await IrrigationMonitor(db_session=db_session, mqtt_client=mqtt).check_once()

    mqtt.publish.assert_not_called()


@pytest.mark.asyncio
async def test_no_reading_at_all_is_skipped(db_session):
    mqtt = MagicMock()
    _add_plant(db_session, node_id="node-4", soil_min=40.0)

    await IrrigationMonitor(db_session=db_session, mqtt_client=mqtt).check_once()

    mqtt.publish.assert_not_called()


@pytest.mark.asyncio
async def test_debounce_suppresses_second_trigger_within_10_minutes(db_session):
    mqtt = MagicMock()
    _add_plant(db_session, node_id="node-5", soil_min=40.0)
    _add_reading(db_session, node_id="node-5", value=10.0)

    monitor = IrrigationMonitor(db_session=db_session, mqtt_client=mqtt)
    await monitor.check_once()
    mqtt.reset_mock()
    await monitor.check_once()  # second cycle — same node still dry, within 10 min debounce

    mqtt.publish.assert_not_called()


@pytest.mark.asyncio
async def test_on_command_includes_duration_capped_at_system_setting(db_session):
    mqtt = MagicMock()
    _add_plant(db_session, node_id="node-6", soil_min=40.0)
    _add_reading(db_session, node_id="node-6", value=10.0)

    await IrrigationMonitor(db_session=db_session, mqtt_client=mqtt).check_once()

    _, payload = mqtt.publish.call_args[0]
    parsed = json.loads(payload) if isinstance(payload, str) else payload
    assert parsed["durationSeconds"] == 300  # system cap default

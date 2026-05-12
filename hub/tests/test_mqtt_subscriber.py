# Behavior: MqttSubscriber deduplication and storage (ADR-002, RFC §Operational Considerations)

import json

import pytest
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

from hub.db.database import Base
from hub.models.models import SensorReading
from hub.mqtt.subscriber import MqttSubscriber


@pytest.fixture
def db_session():
    engine = create_engine("sqlite:///:memory:", connect_args={"check_same_thread": False})
    with engine.connect() as conn:
        conn.execute(text("PRAGMA journal_mode=WAL"))
        conn.commit()
    Base.metadata.create_all(bind=engine)
    Session = sessionmaker(bind=engine)
    session = Session()
    yield session
    session.close()


def _payload(value: float, ts: str = "2026-05-12T10:00:00Z") -> str:
    return json.dumps({"value": value, "unit": "%", "timestamp": ts})


def test_valid_reading_is_stored(db_session):
    sub = MqttSubscriber(db_session=db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(55.0))
    assert db_session.query(SensorReading).count() == 1


def test_duplicate_node_metric_timestamp_stored_only_once(db_session):
    sub = MqttSubscriber(db_session=db_session)
    msg = _payload(55.0, "2026-05-12T10:00:00Z")
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", msg)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", msg)
    assert db_session.query(SensorReading).count() == 1


def test_same_node_different_timestamp_stores_both(db_session):
    sub = MqttSubscriber(db_session=db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(55.0, "2026-05-12T10:00:00Z"))
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(58.0, "2026-05-12T10:01:00Z"))
    assert db_session.query(SensorReading).count() == 2


def test_different_nodes_same_timestamp_both_stored(db_session):
    sub = MqttSubscriber(db_session=db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(40.0))
    sub.handle_message("grovia/nodes/node-2/metrics/soil_moisture", _payload(40.0))
    assert db_session.query(SensorReading).count() == 2


def test_malformed_json_payload_is_silently_ignored(db_session):
    sub = MqttSubscriber(db_session=db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", "not-valid-json{{")
    assert db_session.query(SensorReading).count() == 0


def test_payload_missing_value_field_is_ignored(db_session):
    sub = MqttSubscriber(db_session=db_session)
    sub.handle_message(
        "grovia/nodes/node-1/metrics/soil_moisture",
        json.dumps({"unit": "%", "timestamp": "2026-05-12T10:00:00Z"}),
    )
    assert db_session.query(SensorReading).count() == 0

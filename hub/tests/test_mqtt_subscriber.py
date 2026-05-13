# Behavior: MqttSubscriber deduplication and storage (ADR-002, RFC §Operational Considerations)

import json
from datetime import datetime

import pytest
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

from hub.db.database import Base
from hub.models.models import SensorNode, SensorReading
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


def _make_subscriber(db_session):
    """B7: MqttSubscriber now takes a session_factory, not a session."""
    return MqttSubscriber(session_factory=lambda: db_session)


def _seed_node(db_session, node_id: str) -> None:
    """B9: All tests that call handle_message must seed a registered SensorNode."""
    node = SensorNode(
        id=node_id,
        name=f"Test Node {node_id}",
        metrics="[]",
        actuators="[]",
        polling_interval_seconds=60,
    )
    db_session.add(node)
    db_session.commit()


def _payload(value: float, ts: str = "2026-05-12T10:00:00Z") -> str:
    return json.dumps({"value": value, "unit": "%", "timestamp": ts})


def test_valid_reading_is_stored(db_session):
    _seed_node(db_session, "node-1")
    sub = _make_subscriber(db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(55.0))
    assert db_session.query(SensorReading).count() == 1


def test_duplicate_node_metric_timestamp_stored_only_once(db_session):
    _seed_node(db_session, "node-1")
    sub = _make_subscriber(db_session)
    msg = _payload(55.0, "2026-05-12T10:00:00Z")
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", msg)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", msg)
    assert db_session.query(SensorReading).count() == 1


def test_same_node_different_timestamp_stores_both(db_session):
    _seed_node(db_session, "node-1")
    sub = _make_subscriber(db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(55.0, "2026-05-12T10:00:00Z"))
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(58.0, "2026-05-12T10:01:00Z"))
    assert db_session.query(SensorReading).count() == 2


def test_different_nodes_same_timestamp_both_stored(db_session):
    _seed_node(db_session, "node-1")
    _seed_node(db_session, "node-2")
    sub = _make_subscriber(db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", _payload(40.0))
    sub.handle_message("grovia/nodes/node-2/metrics/soil_moisture", _payload(40.0))
    assert db_session.query(SensorReading).count() == 2


def test_malformed_json_payload_is_silently_ignored(db_session):
    _seed_node(db_session, "node-1")
    sub = _make_subscriber(db_session)
    sub.handle_message("grovia/nodes/node-1/metrics/soil_moisture", "not-valid-json{{")
    assert db_session.query(SensorReading).count() == 0


def test_payload_missing_value_field_is_ignored(db_session):
    _seed_node(db_session, "node-1")
    sub = _make_subscriber(db_session)
    sub.handle_message(
        "grovia/nodes/node-1/metrics/soil_moisture",
        json.dumps({"unit": "%", "timestamp": "2026-05-12T10:00:00Z"}),
    )
    assert db_session.query(SensorReading).count() == 0


def test_unregistered_node_reading_is_discarded(db_session):
    """B9: Reading from a node not in sensor_nodes table is silently dropped."""
    sub = _make_subscriber(db_session)
    # Do NOT seed any node — should be discarded
    sub.handle_message("grovia/nodes/unregistered-node/metrics/soil_moisture", _payload(55.0))
    assert db_session.query(SensorReading).count() == 0


def test_nan_value_is_rejected(db_session):
    """B10: NaN values must be rejected."""
    _seed_node(db_session, "node-1")
    sub = _make_subscriber(db_session)
    sub.handle_message(
        "grovia/nodes/node-1/metrics/soil_moisture",
        json.dumps({"value": float("nan"), "unit": "%", "timestamp": "2026-05-12T10:00:00Z"}),
    )
    assert db_session.query(SensorReading).count() == 0


def test_inf_value_is_rejected(db_session):
    """B10: Infinite values must be rejected."""
    _seed_node(db_session, "node-1")
    sub = _make_subscriber(db_session)
    sub.handle_message(
        "grovia/nodes/node-1/metrics/soil_moisture",
        json.dumps({"value": float("inf"), "unit": "%", "timestamp": "2026-05-12T10:00:00Z"}),
    )
    assert db_session.query(SensorReading).count() == 0

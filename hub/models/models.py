from datetime import datetime, timezone

from sqlalchemy import Column, DateTime, Float, ForeignKey, Index, Integer, String, Text, UniqueConstraint

from hub.db.database import Base


def _utcnow():
    """M16: timezone-aware utcnow that strips tzinfo for storage (SQLite compat)."""
    return datetime.now(timezone.utc).replace(tzinfo=None)


class Plant(Base):
    __tablename__ = "plants"
    id = Column(String, primary_key=True)
    name = Column(String, nullable=False)
    species_id = Column(String, nullable=False)
    species_name = Column(String, nullable=False)
    type_id = Column(String, nullable=False)
    node_id = Column(String, nullable=True)  # B8: optional — plant can exist without a node
    thresholds = Column(Text, nullable=False, default="{}")
    photo_url = Column(String, nullable=True)
    created_at = Column(DateTime, nullable=False, default=_utcnow)  # M16


class MetricConfig(Base):
    __tablename__ = "metric_configs"
    id = Column(String, primary_key=True)
    label = Column(String, nullable=False)
    unit = Column(String, nullable=False)
    condition_codes = Column(Text, nullable=False, default="{}")
    sensor_type = Column(String, nullable=False)


class PlantMetric(Base):
    """B11: join table linking plants to their associated metric configs."""
    __tablename__ = "plant_metrics"
    plant_id = Column(String, ForeignKey("plants.id", ondelete="CASCADE"), primary_key=True)
    metric_id = Column(String, ForeignKey("metric_configs.id", ondelete="CASCADE"), primary_key=True)


class SensorNode(Base):
    __tablename__ = "sensor_nodes"
    id = Column(String, primary_key=True)
    name = Column(String, nullable=False)
    metrics = Column(Text, nullable=False, default="[]")
    actuators = Column(Text, nullable=False, default="[]")
    last_seen = Column(DateTime, nullable=True)
    polling_interval_seconds = Column(Integer, nullable=False, default=60)
    firmware = Column(String, nullable=True)  # B1: populated from announce payload


class SensorReading(Base):
    __tablename__ = "sensor_readings"
    id = Column(Integer, primary_key=True, autoincrement=True)
    node_id = Column(String, nullable=False)
    metric_id = Column(String, nullable=False)
    value = Column(Float, nullable=False)
    timestamp = Column(DateTime, nullable=False)

    __table_args__ = (
        UniqueConstraint("node_id", "metric_id", "timestamp", name="uq_reading_dedup"),
        Index("ix_sensor_readings_node_metric_ts", "node_id", "metric_id", "timestamp"),
    )


class AppSettings(Base):
    __tablename__ = "app_settings"
    key = Column(String, primary_key=True)
    value = Column(Text, nullable=False)


class SuggestionCache(Base):
    __tablename__ = "suggestion_cache"
    hash = Column(String, primary_key=True)
    suggestion = Column(Text, nullable=False)
    cached_at = Column(DateTime, nullable=False)

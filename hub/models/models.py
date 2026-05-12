from datetime import datetime

from sqlalchemy import Column, DateTime, Float, Integer, String, Text

from hub.db.database import Base


class Plant(Base):
    __tablename__ = "plants"
    id = Column(String, primary_key=True)
    name = Column(String, nullable=False)
    species_id = Column(String, nullable=False)
    species_name = Column(String, nullable=False)
    type_id = Column(String, nullable=False)
    node_id = Column(String, nullable=False)
    thresholds = Column(Text, nullable=False, default="{}")
    photo_url = Column(String, nullable=True)
    created_at = Column(DateTime, nullable=False, default=datetime.utcnow)


class MetricConfig(Base):
    __tablename__ = "metric_configs"
    id = Column(String, primary_key=True)
    label = Column(String, nullable=False)
    unit = Column(String, nullable=False)
    condition_codes = Column(Text, nullable=False, default="{}")
    sensor_type = Column(String, nullable=False)


class SensorNode(Base):
    __tablename__ = "sensor_nodes"
    id = Column(String, primary_key=True)
    name = Column(String, nullable=False)
    metrics = Column(Text, nullable=False, default="[]")
    actuators = Column(Text, nullable=False, default="[]")
    last_seen = Column(DateTime, nullable=True)
    polling_interval_seconds = Column(Integer, nullable=False, default=60)


class SensorReading(Base):
    __tablename__ = "sensor_readings"
    id = Column(Integer, primary_key=True, autoincrement=True)
    node_id = Column(String, nullable=False)
    metric_id = Column(String, nullable=False)
    value = Column(Float, nullable=False)
    timestamp = Column(DateTime, nullable=False)


class AppSettings(Base):
    __tablename__ = "app_settings"
    key = Column(String, primary_key=True)
    value = Column(Text, nullable=False)


class SuggestionCache(Base):
    __tablename__ = "suggestion_cache"
    hash = Column(String, primary_key=True)
    suggestion = Column(Text, nullable=False)
    cached_at = Column(DateTime, nullable=False)

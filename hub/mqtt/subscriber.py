import json
from datetime import datetime, timezone

from sqlalchemy.orm import Session

from hub.models.models import SensorReading


class MqttSubscriber:
    def __init__(self, db_session: Session):
        self.db = db_session

    def handle_message(self, topic: str, payload: str) -> None:
        try:
            data = json.loads(payload)
            value = data["value"]
            ts_str = data["timestamp"]
        except (json.JSONDecodeError, KeyError):
            return

        try:
            parts = topic.split("/")
            node_id = parts[2]
            metric_id = parts[4]
        except IndexError:
            return

        try:
            ts = datetime.fromisoformat(ts_str.replace("Z", "+00:00")).replace(tzinfo=None)
        except (ValueError, AttributeError):
            return

        exists = (
            self.db.query(SensorReading)
            .filter_by(node_id=node_id, metric_id=metric_id, timestamp=ts)
            .first()
        )
        if exists:
            return

        self.db.add(SensorReading(node_id=node_id, metric_id=metric_id, value=float(value), timestamp=ts))
        self.db.commit()

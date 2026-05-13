import json
import math
from datetime import datetime, timezone
from typing import Callable

from hub.models.models import SensorNode, SensorReading


class MqttSubscriber:
    def __init__(self, session_factory: Callable):
        self.session_factory = session_factory

    def handle_message(self, topic: str, payload: str) -> None:
        try:
            data = json.loads(payload)
            value = float(data["value"])
            ts_str = data["timestamp"]
        except (json.JSONDecodeError, KeyError, ValueError):
            return

        # B10: reject non-finite values (NaN, Inf)
        if not math.isfinite(value):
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

        db = self.session_factory()
        try:
            # B9: discard readings from unregistered nodes
            node = db.get(SensorNode, node_id)
            if node is None:
                return

            exists = (
                db.query(SensorReading)
                .filter_by(node_id=node_id, metric_id=metric_id, timestamp=ts)
                .first()
            )
            if exists:
                return

            db.add(SensorReading(node_id=node_id, metric_id=metric_id, value=value, timestamp=ts))
            db.commit()
        finally:
            db.close()

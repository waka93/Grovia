import json
import logging
import math
import re
from datetime import datetime, timezone
from typing import Callable

from sqlalchemy.exc import IntegrityError

from hub.models.models import SensorNode, SensorReading

logger = logging.getLogger(__name__)

_MAX_LIST_LEN = 50
_MAX_ELEM_LEN = 64
_MAX_FIRMWARE_LEN = 128
_MAX_NODE_NAME_LEN = 64
_TOPIC_ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,64}$")


class MqttSubscriber:
    def __init__(self, session_factory: Callable):
        self.session_factory = session_factory

    def handle_message(self, topic: str, payload: str) -> None:
        try:
            data = json.loads(payload)
            value = float(data["value"])
            ts_str = data["timestamp"]
        except (json.JSONDecodeError, KeyError, ValueError, TypeError):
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

        if not _TOPIC_ID_RE.match(node_id) or not _TOPIC_ID_RE.match(metric_id):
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

            # M17/B1: update last_seen on reading arrival
            node.last_seen = datetime.now(timezone.utc).replace(tzinfo=None)

            exists = (
                db.query(SensorReading)
                .filter_by(node_id=node_id, metric_id=metric_id, timestamp=ts)
                .first()
            )
            if exists:
                db.commit()  # commit last_seen update
                return

            db.add(SensorReading(node_id=node_id, metric_id=metric_id, value=value, timestamp=ts))
            try:
                db.commit()
            except IntegrityError:
                db.rollback()  # duplicate detected by UniqueConstraint — safe to ignore
            except Exception:
                db.rollback()
                logger.exception("Failed to commit sensor reading for node=%s metric=%s", node_id, metric_id)
        finally:
            db.close()

    def handle_announce(self, topic: str, payload: str) -> None:
        """B1: Handle announce messages from sensor nodes.

        Topic: grovia/nodes/{node_id}/announce
        Payload JSON fields: nodeId, metrics (list[str]), actuators (list[str]),
                             firmware (str), pollingIntervalSeconds (int)
        """
        try:
            data = json.loads(payload)
        except (json.JSONDecodeError, ValueError):
            return

        if not isinstance(data, dict):
            return

        try:
            node_id = topic.split("/")[2]
        except IndexError:
            return

        if not _TOPIC_ID_RE.match(node_id):
            return

        def _sanitize_list(lst) -> list:
            if not isinstance(lst, list):
                return []
            result = []
            for e in lst[:_MAX_LIST_LEN]:
                s = str(e)[:_MAX_ELEM_LEN]
                if _TOPIC_ID_RE.match(s):
                    result.append(s)
            return result

        metrics = _sanitize_list(data.get("metrics", []))
        actuators = _sanitize_list(data.get("actuators", []))
        raw_firmware = data.get("firmware", None)
        if raw_firmware is not None:
            truncated = str(raw_firmware)[:_MAX_FIRMWARE_LEN]
            firmware = "".join(c for c in truncated if ord(c) >= 32)
        else:
            firmware = None
        raw_interval = data.get("pollingIntervalSeconds", 60)
        try:
            polling_interval = int(raw_interval)
        except (TypeError, ValueError):
            polling_interval = 60
        if not (10 <= polling_interval <= 86400):
            polling_interval = 60

        now = datetime.now(timezone.utc).replace(tzinfo=None)

        db = self.session_factory()
        try:
            node = db.get(SensorNode, node_id)
            if node is not None:
                # Upsert: update existing node
                node.last_seen = now
                node.metrics = json.dumps(metrics)
                node.actuators = json.dumps(actuators)
                node.polling_interval_seconds = polling_interval
                if firmware is not None:
                    node.firmware = firmware
            else:
                # INSERT new node — log a warning so operators are aware of auto-registration
                logger.warning(
                    "Auto-registering new sensor node from announce: node_id=%s "
                    "(Phase 1: unattended; verify this is a trusted device)",
                    node_id,
                )
                raw_name = str(data.get("nodeId", node_id))[:_MAX_NODE_NAME_LEN]
                node_name = raw_name if _TOPIC_ID_RE.match(raw_name) else node_id
                db.add(SensorNode(
                    id=node_id,
                    name=node_name,
                    metrics=json.dumps(metrics),
                    actuators=json.dumps(actuators),
                    last_seen=now,
                    polling_interval_seconds=polling_interval,
                    firmware=firmware,
                ))
            try:
                db.commit()
            except Exception:
                db.rollback()
                logger.exception("Failed to commit announce for node=%s", node_id)
        finally:
            db.close()

import asyncio
import json
import logging
import threading
from datetime import datetime, timedelta, timezone
from typing import Callable

from hub.models.models import AppSettings, Plant, SensorReading

_STALE_THRESHOLD_SECONDS = 300
_DEBOUNCE_SECONDS = 600
_DEFAULT_ACTUATOR = "relay_1"
_DEFAULT_CAP_SECONDS = 300

logger = logging.getLogger(__name__)

# Module-level singleton set by main.py at startup (used by B3 irrigation router)
monitor_instance: "IrrigationMonitor | None" = None


class IrrigationMonitor:
    def __init__(self, mqtt_client, session_factory: Callable | None = None, db_session=None):
        """Accept either session_factory (production) or db_session (tests/legacy).

        When db_session is supplied the monitor borrows the existing session and
        never closes it (the caller owns the lifecycle).  When session_factory is
        supplied the monitor creates and closes its own session on each cycle.
        """
        if session_factory is not None:
            self._session_factory = session_factory
            self._owns_session = True
        elif db_session is not None:
            # Borrow the caller's session; do NOT close it after each cycle.
            _sess = db_session
            self._session_factory = lambda: _sess
            self._owns_session = False
        else:
            raise ValueError("Either session_factory or db_session must be provided")
        self.mqtt = mqtt_client
        self._last_triggered: dict[str, datetime] = {}
        self._last_triggered_lock = threading.Lock()
        self._safety_tasks: dict[str, asyncio.Task] = {}
        self._active_irrigation: set[str] = set()  # nodes with a pending safety-OFF task
        self._active_lock = threading.Lock()
        self._stop = False

    def _get_cap(self, db) -> int:
        row = db.get(AppSettings, "irrigation_cap_seconds")
        return int(row.value) if row else _DEFAULT_CAP_SECONDS

    async def check_once(self) -> None:
        db = self._session_factory()
        try:
            now = datetime.now(timezone.utc)
            cap = self._get_cap(db)

            for plant in db.query(Plant).all():
                if not plant.node_id:
                    continue
                thresholds = json.loads(plant.thresholds)
                if "soil_moisture" not in thresholds:
                    continue
                threshold = thresholds["soil_moisture"]
                min_val = threshold["desired_min"]

                reading = (
                    db.query(SensorReading)
                    .filter_by(node_id=plant.node_id, metric_id="soil_moisture")
                    .order_by(SensorReading.timestamp.desc())
                    .first()
                )
                if not reading:
                    continue

                ts = reading.timestamp
                if ts.tzinfo is None:
                    ts = ts.replace(tzinfo=timezone.utc)
                if (now - ts).total_seconds() > _STALE_THRESHOLD_SECONDS:
                    continue

                if reading.value >= min_val:
                    continue

                with self._last_triggered_lock:
                    last = self._last_triggered.get(plant.node_id)
                if last and (now - last).total_seconds() < _DEBOUNCE_SECONDS:
                    continue

                node_id = plant.node_id
                topic = f"grovia/nodes/{node_id}/actuators/{_DEFAULT_ACTUATOR}/command"
                payload = json.dumps({"action": "ON", "durationSeconds": cap})
                self.mqtt.publish(topic, payload, qos=1)
                with self._last_triggered_lock:
                    self._last_triggered[node_id] = now

                # B5: cancel any pending safety-OFF task, schedule a new one
                if node_id in self._safety_tasks:
                    self._safety_tasks[node_id].cancel()

                async def _send_off(nid=node_id, cap_secs=cap, t=topic):
                    await asyncio.sleep(cap_secs)
                    self.mqtt.publish(t, json.dumps({"action": "OFF", "durationSeconds": 0}), qos=1)

                with self._active_lock:
                    self._active_irrigation.add(node_id)
                self._safety_tasks[node_id] = asyncio.create_task(_send_off())

                def _on_safety_done(t, nid=node_id):
                    self._safety_tasks.pop(nid, None)
                    with self._active_lock:
                        self._active_irrigation.discard(nid)

                self._safety_tasks[node_id].add_done_callback(_on_safety_done)
        finally:
            if self._owns_session:
                db.close()

    async def run(self) -> None:
        while not self._stop:
            try:
                await self.check_once()
            except Exception as e:
                # B4: log instead of swallowing
                logger.exception("IrrigationMonitor cycle failed: %s", e)
            await asyncio.sleep(30)

    def mark_triggered(self, node_id: str) -> None:
        """Thread-safe: record manual irrigation trigger for debounce tracking."""
        with self._last_triggered_lock:
            self._last_triggered[node_id] = datetime.now(timezone.utc)

    def clear_triggered(self, node_id: str) -> None:
        """Thread-safe: clear debounce entry so monitor can re-trigger."""
        with self._last_triggered_lock:
            self._last_triggered.pop(node_id, None)

    def add_active(self, node_id: str) -> None:
        """Thread-safe: mark node as actively irrigating for graceful-shutdown OFF broadcast."""
        with self._active_lock:
            self._active_irrigation.add(node_id)

    async def shutdown(self) -> None:
        """B2: Stop the run loop, cancel safety tasks, publish OFF to all recently triggered nodes."""
        self._stop = True

        # Cancel all pending safety-OFF tasks
        for task in self._safety_tasks.values():
            task.cancel()
        self._safety_tasks.clear()

        # Send OFF to all nodes with an active safety task (regardless of debounce window)
        with self._active_lock:
            active_snapshot = set(self._active_irrigation)
            self._active_irrigation.clear()
        for node_id in active_snapshot:
            topic = f"grovia/nodes/{node_id}/actuators/{_DEFAULT_ACTUATOR}/command"
            self.mqtt.publish(
                topic,
                json.dumps({"action": "OFF", "durationSeconds": 0}),
                qos=1,
            )

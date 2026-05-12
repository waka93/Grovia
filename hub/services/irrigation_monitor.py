import json
from datetime import datetime, timedelta, timezone

from sqlalchemy.orm import Session

from hub.models.models import AppSettings, Plant, SensorReading

_STALE_THRESHOLD_SECONDS = 300
_DEBOUNCE_SECONDS = 600
_DEFAULT_ACTUATOR = "relay_1"
_DEFAULT_CAP_SECONDS = 300


class IrrigationMonitor:
    def __init__(self, db_session: Session, mqtt_client):
        self.db = db_session
        self.mqtt = mqtt_client
        self._last_triggered: dict[str, datetime] = {}

    def _get_cap(self) -> int:
        row = self.db.get(AppSettings, "irrigation_cap_seconds")
        return int(row.value) if row else _DEFAULT_CAP_SECONDS

    async def check_once(self) -> None:
        now = datetime.now(timezone.utc)
        cap = self._get_cap()

        for plant in self.db.query(Plant).all():
            thresholds = json.loads(plant.thresholds)
            if "soil_moisture" not in thresholds:
                continue
            threshold = thresholds["soil_moisture"]
            min_val = threshold["desired_min"]

            reading = (
                self.db.query(SensorReading)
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

            last = self._last_triggered.get(plant.node_id)
            if last and (now - last).total_seconds() < _DEBOUNCE_SECONDS:
                continue

            topic = f"grovia/nodes/{plant.node_id}/actuators/{_DEFAULT_ACTUATOR}/command"
            payload = json.dumps({"action": "ON", "durationSeconds": cap})
            self.mqtt.publish(topic, payload)
            self._last_triggered[plant.node_id] = now

    async def run(self) -> None:
        import asyncio
        while True:
            try:
                await self.check_once()
            except Exception:
                pass
            await asyncio.sleep(30)

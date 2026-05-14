"""Grovia Hub — FastAPI application entry point.

Lifespan responsibilities:
  - Initialise the SQLite database
  - Connect the paho-mqtt client and start its network loop
  - Start MqttSubscriber (paho callback wired in this module)
  - Start IrrigationMonitor as an asyncio background task
  - Start MdnsAdvertiser (synchronous Zeroconf I/O, run in executor)
  - Start 30-day sensor-reading pruner background task
  - On shutdown: cancel tasks, publish OFF to active nodes, stop mDNS
"""

import asyncio
import logging
import os
from contextlib import asynccontextmanager

import paho.mqtt.client as mqtt
from fastapi import FastAPI

import hub.mqtt.client as mqtt_singleton
from hub.db.database import SessionLocal, init_db
from hub.routers import irrigation, metrics, nodes, plants, settings, species, suggestions
from hub.services.irrigation_monitor import IrrigationMonitor
from hub.services.mdns_advertiser import MdnsAdvertiser
from hub.services.pruner import prune_old_readings

import hub.services.irrigation_monitor as monitor_module
from hub.mqtt.subscriber import MqttSubscriber

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# B14: Custom access-log filter to suppress the access-log entry for PUT /api/settings
# ---------------------------------------------------------------------------

class _SettingsBodyFilter(logging.Filter):
    """Suppress uvicorn access log entries for PUT /api/settings.

    Operators who want full suppression should disable access logging entirely
    (``--no-access-log``). This filter redacts only the settings route so the
    rest of the access log remains useful.

    Note: The endpoint is kept in the OpenAPI schema so Flutter can discover it.
    """

    def filter(self, record: logging.LogRecord) -> bool:
        msg = record.getMessage()
        if "PUT /api/settings" in msg:
            return False
        return True


def _install_settings_log_filter() -> None:
    access_logger = logging.getLogger("uvicorn.access")
    access_logger.addFilter(_SettingsBodyFilter())


# ---------------------------------------------------------------------------
# Lifespan
# ---------------------------------------------------------------------------

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Install access-log filter (B14)
    _install_settings_log_filter()

    # Initialise database (creates tables, sets WAL mode, sets file permissions)
    init_db()

    # Skip network services in test environments (GROVIA_TESTING=1)
    _testing = os.getenv("GROVIA_TESTING", "0") == "1"

    if _testing:
        # In tests, DB is overridden via dependency_overrides; no network needed.
        yield
        return

    # --- MQTT client setup (B1) ---
    broker_host = os.getenv("MQTT_BROKER_HOST", "localhost")
    try:
        broker_port = int(os.getenv("MQTT_BROKER_PORT", "1883"))
    except ValueError:
        raise RuntimeError("MQTT_BROKER_PORT must be an integer")

    client = mqtt.Client(callback_api_version=mqtt.CallbackAPIVersion.VERSION2)
    mqtt_singleton.mqtt_client = client  # expose singleton for routers

    try:
        client.connect(broker_host, broker_port)
    except OSError as exc:
        logger.critical(
            "MQTT broker unreachable at %s:%s — sensor readings will not be received: %s",
            broker_host, broker_port, exc,
        )
    client.loop_start()

    # Wire MqttSubscriber (B7: uses session_factory, not a shared Session)
    subscriber = MqttSubscriber(session_factory=SessionLocal)

    def _on_message(_client, _userdata, msg):
        topic = msg.topic
        payload_str = msg.payload.decode("utf-8", errors="replace")
        try:
            if topic.endswith("/announce"):
                subscriber.handle_announce(topic, payload_str)
            else:
                subscriber.handle_message(topic, payload_str)
        except Exception:
            logger.exception("Error dispatching MQTT message on topic %s", topic)

    # B1: set on_message BEFORE subscribe to avoid race with retained announce messages
    client.on_message = _on_message
    client.subscribe("grovia/nodes/+/metrics/+")
    client.subscribe("grovia/nodes/+/announce")

    # --- IrrigationMonitor (B1, B7: uses session_factory) ---
    monitor = IrrigationMonitor(client, session_factory=SessionLocal, loop=asyncio.get_running_loop())
    monitor_module.monitor_instance = monitor  # expose singleton for routers (B3)
    irrigation_task = asyncio.create_task(monitor.run())

    # --- mDNS advertiser (B1: run synchronous Zeroconf I/O in executor) ---
    # M13: pass db_factory so advertiser can load/create a stable hub UUID
    advertiser = MdnsAdvertiser(port=8080, db_factory=SessionLocal, mqtt_port=broker_port)
    loop = asyncio.get_running_loop()
    try:
        await loop.run_in_executor(None, advertiser.start)
    except Exception as exc:
        logger.warning("mDNS advertisement failed — hub accessible by IP only: %s", exc)
        advertiser = None

    # --- 30-day pruner (M2, M15: inject SessionLocal) ---
    pruner_task = asyncio.create_task(prune_old_readings(SessionLocal))

    logger.info("Grovia Hub started. MQTT broker: %s:%s", broker_host, broker_port)

    yield

    # --- Shutdown (B2) ---
    logger.info("Grovia Hub shutting down…")

    # Cancel background tasks
    irrigation_task.cancel()
    pruner_task.cancel()
    # m3: await task cancellation before shutdown to avoid resource leaks
    await asyncio.gather(irrigation_task, pruner_task, return_exceptions=True)

    # Send OFF to all actively irrigating nodes and cancel safety tasks
    await monitor.shutdown()

    # Stop mDNS advertisement
    if advertiser is not None:
        try:
            await asyncio.get_running_loop().run_in_executor(None, advertiser.stop)
        except Exception:
            logger.exception("Error stopping mDNS advertiser")

    # Disconnect MQTT
    client.loop_stop()
    client.disconnect()

    logger.info("Grovia Hub stopped.")


app = FastAPI(title="Grovia Hub", lifespan=lifespan)

app.include_router(plants.router)
app.include_router(metrics.router)
app.include_router(nodes.router)
app.include_router(irrigation.router)
app.include_router(species.router)
app.include_router(settings.router)
app.include_router(suggestions.router)

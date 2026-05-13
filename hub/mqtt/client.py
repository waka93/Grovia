"""Module-level MQTT client singleton.

Set once at startup in main.py and imported by routers and services.
"""

from __future__ import annotations

import paho.mqtt.client as mqtt

# Populated by main.py lifespan on startup.
mqtt_client: mqtt.Client | None = None

# Grovia Sensor Node — MQTT Contract

Any microcontroller that implements the topics below is a valid Grovia sensor node.

## Topics

### Node announces itself on connect (retained)
```
Topic:   grovia/nodes/{nodeId}/announce
Payload: {"nodeId": "uuid", "metrics": ["soil_moisture"], "actuators": ["relay_1"],
          "firmware": "1.0.0", "pollingIntervalSeconds": 60}
Retain:  true
QoS:     1
```

### Node publishes a sensor reading
```
Topic:   grovia/nodes/{nodeId}/metrics/{metricId}
Payload: {"value": 65.2, "unit": "%", "timestamp": "2026-05-07T10:00:00Z"}
QoS:     1
```

### Hub commands an actuator
```
Topic:   grovia/nodes/{nodeId}/actuators/{actuatorId}/command
Payload: {"action": "ON" | "OFF", "durationSeconds": 120}
QoS:     1
```

### Node acknowledges an actuator command
```
Topic:   grovia/nodes/{nodeId}/actuators/{actuatorId}/ack
Payload: {"action": "ON" | "OFF", "status": "ok" | "error", "message": "..."}
QoS:     1
```

## Rules

- `nodeId` must be a UUID assigned at provisioning time and stable across reboots.
- `metricId` must match an id registered in the hub's `MetricConfig` table.
- All timestamps must be ISO 8601 UTC (e.g. `2026-05-07T10:00:00Z`).
- Duplicate readings (same nodeId + metricId + timestamp) are deduplicated by the hub.

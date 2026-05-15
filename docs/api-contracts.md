# Grovia Hub — REST API Contracts

Base URL: `http://<hub-host>:<port>` (discovered via mDNS or configured manually)  
Content-Type: `application/json` for all request bodies  
All timestamps are UTC ISO-8601 strings (e.g. `"2024-01-15T10:30:00"`)

---

## Plants

### GET /api/plants

List all plants.

**Response 200**
```json
[
  {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "name": "My Tomato",
    "species_id": "solanum-lycopersicum",
    "species_name": "Solanum lycopersicum",
    "type_id": "tomato",
    "node_id": "node-abc123",
    "thresholds": {
      "soil_moisture": {
        "desired_min": 30.0,
        "desired_max": 70.0,
        "source": "openplantbook"
      }
    },
    "photo_url": null,
    "created_at": "2024-01-15T10:30:00"
  }
]
```

Corrupt records are silently skipped (logged server-side).

---

### POST /api/plants

Create a new plant.

**Request body**
```json
{
  "name": "My Tomato",
  "species_id": "solanum-lycopersicum",
  "species_name": "Solanum lycopersicum",
  "type_id": "tomato",
  "node_id": null,
  "thresholds": {
    "soil_moisture": {
      "desired_min": 30.0,
      "desired_max": 70.0,
      "source": "manual"
    }
  },
  "photo_url": null
}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `name` | string | required, max 255 chars, no control characters |
| `species_id` | string | required, max 255 chars, no control characters |
| `species_name` | string | required, max 255 chars, no control characters |
| `type_id` | string | required, max 128 chars, no control characters |
| `node_id` | string \| null | optional, pattern `^[A-Za-z0-9_-]{1,64}$` |
| `thresholds` | object | optional (default `{}`), max 50 entries; keys match `^[A-Za-z0-9_-]{1,128}$` |
| `thresholds[*].desired_min` | float | required, must be finite; negative values are valid (e.g. temperatures) |
| `thresholds[*].desired_max` | float | required, must be finite; must be >= `desired_min` |
| `thresholds[*].source` | enum | required; one of `"openplantbook"`, `"trefle"`, `"manual"` |
| `photo_url` | string \| null | optional, max 1024 chars; must start with `http://` or `https://` |

**Response 201** — same shape as `GET /api/plants` item  
**Response 404** — `{"detail": "Node not found"}` if `node_id` is provided but does not exist  
**Response 422** — Pydantic validation error

---

### GET /api/plants/{plant_id}

Get a single plant by ID.

| Path param | Pattern |
|------------|---------|
| `plant_id` | `^[A-Za-z0-9_-]{1,255}$` |

**Response 200** — plant object (same shape as list item)  
**Response 404** — `{"detail": "Plant not found"}`  
**Response 500** — `{"detail": "Plant data is corrupt"}` if stored JSON is unparseable

---

### DELETE /api/plants/{plant_id}

Delete a plant. Cascades to associated `PlantMetric` rows; does not delete the paired sensor node.

| Path param | Pattern |
|------------|---------|
| `plant_id` | `^[A-Za-z0-9_-]{1,255}$` |

**Response 204** — no body  
**Response 404** — `{"detail": "Plant not found"}`

**MQTT side-effect:** publishes to `grovia/hub/events/plant_removed` (QoS 1) with payload:
```json
{"plant_id": "<plant_id>"}
```
The mobile app listens on `grovia/hub/events/+` and invalidates `plantListProvider` on receipt.

---

### GET /api/plants/{plant_id}/metrics

List metric configs associated with this plant. Returns an empty list if no metrics have been associated yet (a plant may exist without associated metrics).

| Path param | Pattern |
|------------|---------|
| `plant_id` | `^[A-Za-z0-9_-]{1,255}$` |

**Response 200**
```json
[
  {
    "id": "soil_moisture",
    "label": "Soil Moisture",
    "unit": "%",
    "condition_codes": {
      "SOIL_DRY": "low",
      "SOIL_WET": "high"
    },
    "sensor_type": "capacitive"
  }
]
```

**Response 404** — `{"detail": "Plant not found"}`

---

### POST /api/plants/{plant_id}/metrics

Associate an existing metric with a plant.

| Path param | Pattern |
|------------|---------|
| `plant_id` | `^[A-Za-z0-9_-]{1,255}$` |

**Request body**
```json
{"metric_id": "soil_moisture"}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `metric_id` | string | required, pattern `^[A-Za-z0-9_-]{1,128}$` |

**Response 201** — `MetricConfigResponse` for the associated metric  
**Response 404** — `{"detail": "Plant not found"}` or `{"detail": "MetricConfig not found"}`  
**Response 409** — `{"detail": "Metric already associated with plant"}`  
**Response 500** — `{"detail": "Metric data is corrupt"}`

---

### GET /api/plants/{plant_id}/readings

Get the most recent sensor reading per metric for this plant's paired node. Returns an empty object if the plant has no paired node.

| Path param | Pattern |
|------------|---------|
| `plant_id` | `^[A-Za-z0-9_-]{1,255}$` |

**Response 200** — map of `metric_id → SensorReadingResponse`
```json
{
  "soil_moisture": {
    "node_id": "node-abc123",
    "metric_id": "soil_moisture",
    "value": 45.2,
    "timestamp": "2024-01-15T10:28:00"
  },
  "temperature": {
    "node_id": "node-abc123",
    "metric_id": "temperature",
    "value": 22.1,
    "timestamp": "2024-01-15T10:28:05"
  }
}
```

**Response 404** — `{"detail": "Plant not found"}`

---

## Metrics

### GET /api/metrics

List all metric configurations.

**Response 200**
```json
[
  {
    "id": "soil_moisture",
    "label": "Soil Moisture",
    "unit": "%",
    "condition_codes": {
      "SOIL_DRY": "low",
      "SOIL_WET": "high"
    },
    "sensor_type": "capacitive"
  }
]
```

Corrupt records are silently skipped.

---

### POST /api/metrics

Create a new metric configuration.

**Request body**
```json
{
  "id": "soil_moisture",
  "label": "Soil Moisture",
  "unit": "%",
  "condition_codes": {
    "SOIL_DRY": "low",
    "SOIL_WET": "high"
  },
  "sensor_type": "capacitive"
}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `id` | string | required, pattern `^[A-Za-z0-9_-]{1,128}$` |
| `label` | string | required, max 128 chars, no control characters |
| `unit` | string | required, max 32 chars, no control characters |
| `condition_codes` | object | required, max 20 entries; keys match `^[A-Za-z0-9_-]{1,64}$`; values max 128 chars, no control characters |
| `sensor_type` | string | required, max 64 chars, no control characters |

**Response 201** — `MetricConfigResponse`  
**Response 409** — `{"detail": "Metric config already exists"}`  
**Response 422** — Pydantic validation error

---

### DELETE /api/metrics/{metric_id}

Delete a metric configuration.

| Path param | Pattern |
|------------|---------|
| `metric_id` | `^[A-Za-z0-9_-]{1,128}$` |

**Response 204** — no body  
**Response 404** — `{"detail": "Metric not found"}`

**MQTT side-effect:** publishes to `grovia/hub/events/metric_removed` (QoS 1) with payload:
```json
{"metric_id": "<metric_id>"}
```
The mobile app listens on `grovia/hub/events/+` and invalidates `plantMetricsProvider` and `allMetricsProvider` on receipt.

---

## Sensor Nodes

### GET /api/nodes

List all registered sensor nodes.

**Response 200**
```json
[
  {
    "id": "node-abc123",
    "name": "Bedroom Node",
    "metrics": ["soil_moisture", "temperature"],
    "actuators": ["relay_1"],
    "last_seen": "2024-01-15T10:28:05",
    "polling_interval_seconds": 60,
    "firmware": "1.2.3"
  }
]
```

| Field | Type | Notes |
|-------|------|-------|
| `id` | string | unique node identifier |
| `name` | string | human-readable name (set by firmware registration) |
| `metrics` | string[] | metric IDs the node can report |
| `actuators` | string[] | actuator IDs the node exposes (e.g. `"relay_1"`) |
| `last_seen` | datetime \| null | UTC timestamp of last MQTT message; null if never seen |
| `polling_interval_seconds` | integer | current configured polling interval |
| `firmware` | string \| null | firmware version string; null if not reported |

Corrupt records are silently skipped.

---

### POST /api/nodes/{node_id}/pair

Pair a sensor node with a plant (sets `Plant.node_id`).

| Path param | Pattern |
|------------|---------|
| `node_id` | `^[A-Za-z0-9_-]{1,64}$` |

**Request body**
```json
{"plant_id": "550e8400-e29b-41d4-a716-446655440000"}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `plant_id` | string | required, pattern `^[A-Za-z0-9_-]{1,255}$` |

**Response 204** — no body  
**Response 404** — `{"detail": "Plant not found"}` or `{"detail": "Node not found"}`

---

### PUT /api/nodes/{node_id}/interval

Update the polling interval for a node. The hub stores this value; the firmware reads it on next check-in.

| Path param | Pattern |
|------------|---------|
| `node_id` | `^[A-Za-z0-9_-]{1,64}$` |

**Request body**
```json
{"seconds": 120}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `seconds` | integer | required, 10–86400 (inclusive) |

**Response 204** — no body  
**Response 404** — `{"detail": "Node not found"}`  
**Response 422** — if `seconds` is outside [10, 86400]

---

## Irrigation

Both irrigation endpoints require the node to have the specified actuator registered in its `actuators` list.

### POST /api/irrigation/{node_id}/trigger

Start irrigation for a node. Publishes an MQTT ON command and registers the session with `IrrigationMonitor`, which enforces the safety cap and schedules an automatic OFF.

| Path param | Pattern |
|------------|---------|
| `node_id` | `^[A-Za-z0-9_-]{1,64}$` |

**Request body**
```json
{"actuator_id": "relay_1"}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `actuator_id` | string | optional (default `"relay_1"`), pattern `^[A-Za-z0-9_-]+$`, max 64 chars |

**Response 204** — no body  
**Response 404** — `{"detail": "Node not found"}`  
**Response 422** — `{"detail": "Unknown actuator"}` if `actuator_id` is not in the node's registered actuators

**MQTT side-effect:** publishes to `grovia/nodes/{node_id}/actuators/{actuator_id}/command` (QoS 1):
```json
{"action": "ON", "durationSeconds": <irrigation_cap_seconds>}
```
`irrigation_cap_seconds` is read from settings (default 300, range 1–3600).

---

### POST /api/irrigation/{node_id}/stop

Stop active irrigation for a node. Cancels the safety timer and publishes an MQTT OFF command.

| Path param | Pattern |
|------------|---------|
| `node_id` | `^[A-Za-z0-9_-]{1,64}$` |

**Request body**
```json
{"actuator_id": "relay_1"}
```

Same field constraints as `/trigger`.

**Response 204** — no body  
**Response 404** — `{"detail": "Node not found"}`  
**Response 422** — `{"detail": "Unknown actuator"}`

**MQTT side-effect:** publishes to `grovia/nodes/{node_id}/actuators/{actuator_id}/command` (QoS 1):
```json
{"action": "OFF", "durationSeconds": 0}
```

---

## Settings

### GET /api/settings

Get current hub settings.

**Response 200**
```json
{
  "suggestion_mode": "static",
  "gpt_api_key": "sk-p***",
  "irrigation_cap_seconds": 300
}
```

| Field | Type | Notes |
|-------|------|-------|
| `suggestion_mode` | `"static"` \| `"gpt"` | defaults to `"static"` |
| `gpt_api_key` | string \| null | first 4 chars shown, rest redacted as `***`; `null` if no key is set |
| `irrigation_cap_seconds` | integer | defaults to 300 |

---

### PUT /api/settings

Update one or more hub settings. All fields are optional; omitted fields are unchanged.

**Request body**
```json
{
  "suggestion_mode": "gpt",
  "gpt_api_key": "sk-proj-...",
  "irrigation_cap_seconds": 180
}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `suggestion_mode` | `"static"` \| `"gpt"` \| null | optional |
| `gpt_api_key` | string \| null | optional, max 512 chars, no control characters |
| `irrigation_cap_seconds` | integer \| null | optional, 1–3600 (inclusive) |

**Response 200** — updated `SettingsResponse` (same shape as GET, with `gpt_api_key` redacted)  
**Response 422** — Pydantic validation error

---

## Species

### GET /api/species/search

Search for plant species. Results are cached in an LRU cache (capacity 200) per query string.

**Query params**

| Param | Type | Constraints |
|-------|------|-------------|
| `q` | string | required, 1–200 chars |

**Response 200** — array of species results (shape defined by `SpeciesClient`):
```json
[
  {
    "id": "solanum-lycopersicum",
    "name": "Solanum lycopersicum",
    "common_name": "Tomato"
  }
]
```

**Response 422** — if `q` is empty or exceeds 200 chars

---

### GET /api/species/{species_id}/conditions

Fetch growth condition thresholds for a species from OpenPlantbook (with Trefle fallback). Results are cached in an LRU cache (capacity 200) per species ID.

| Path param | Pattern |
|------------|---------|
| `species_id` | `^[A-Za-z0-9_-]{1,128}$` |

**Response 200** — map of `metric_id → MetricThresholdSchema`:
```json
{
  "soil_moisture": {
    "desired_min": 30.0,
    "desired_max": 70.0,
    "source": "openplantbook"
  },
  "temperature": {
    "desired_min": 18.0,
    "desired_max": 30.0,
    "source": "openplantbook"
  }
}
```

---

## Suggestions

### POST /api/suggestions

Evaluate care suggestions for a plant based on current readings and thresholds. The engine used (static or AI) is determined by the hub's `suggestion_mode` setting.

**Request body**
```json
{
  "plant_id": "550e8400-e29b-41d4-a716-446655440000",
  "readings": {
    "soil_moisture": {
      "value": 22.5,
      "timestamp": "2024-01-15T10:28:00Z"
    }
  },
  "thresholds": {
    "soil_moisture": {
      "min": 30.0,
      "max": 70.0,
      "unit": "%"
    }
  }
}
```

| Field | Type | Constraints |
|-------|------|-------------|
| `plant_id` | string | required, pattern `^[A-Za-z0-9_-]{1,255}$` |
| `readings` | object | optional (default `{}`), max 50 entries; keys match `^[A-Za-z0-9_-]{1,128}$` |
| `readings[*].value` | float | required, must be finite |
| `readings[*].timestamp` | string | required, ISO-8601, max 64 chars |
| `thresholds` | object | optional (default `{}`), max 50 entries; keys match `^[A-Za-z0-9_-]{1,128}$` |
| `thresholds[*].min` | float | required, must be finite |
| `thresholds[*].max` | float | required, must be finite, >= `min` |
| `thresholds[*].unit` | string | required, max 64 chars, no control characters |

**Response 200 — static engine**
```json
{
  "suggestions": [
    {
      "condition_code": "SOIL_DRY",
      "message": "Soil moisture is low — consider watering.",
      "severity": "low"
    }
  ],
  "engine": "static",
  "cached": false
}
```

**Response 200 — AI engine**
```json
{
  "suggestions": [
    {
      "condition_code": null,
      "message": "Your tomato plant appears to need water. The soil moisture reading of 22.5% is below the desired minimum of 30%.",
      "severity": "ok"
    }
  ],
  "engine": "ai",
  "cached": true
}
```

| Field | Type | Notes |
|-------|------|-------|
| `suggestions[*].condition_code` | string \| null | condition code (static engine); `null` in AI mode |
| `suggestions[*].message` | string | human-readable suggestion, max 8192 chars |
| `suggestions[*].severity` | `"ok"` \| `"low"` \| `"high"` | static: `"low"` = below min, `"high"` = above max; AI: always `"ok"` |
| `engine` | `"static"` \| `"ai"` | which engine produced the response |
| `cached` | boolean | `true` if the AI response was served from the SHA-256 cache (10-min TTL) |

**Response 400** — `{"detail": "GPT API key not configured. Add an API key in settings."}` (AI mode only, no key set)  
**Response 404** — `{"detail": "Plant not found"}`  
**Response 502** — `{"detail": "Suggestion service unavailable"}` (AI mode, OpenAI unreachable)  
**Response 504** — `{"detail": "OpenAI request timed out"}` (AI mode, request timed out)  
**Response 422** — Pydantic validation error

---

## MQTT Event Bus (hub → mobile)

The hub publishes tombstone events to `grovia/hub/events/+`. The mobile client subscribes to this wildcard topic (QoS 1, persistent session via `cleanStart=false`).

| Topic | Trigger | Payload |
|-------|---------|---------|
| `grovia/hub/events/plant_removed` | `DELETE /api/plants/{id}` | `{"plant_id": "<id>"}` |
| `grovia/hub/events/metric_removed` | `DELETE /api/metrics/{id}` | `{"metric_id": "<id>"}` |

## MQTT Actuator Commands (hub → node)

The hub publishes actuator commands to `grovia/nodes/{node_id}/actuators/{actuator_id}/command` (QoS 1).

| Action | Trigger | Payload |
|--------|---------|---------|
| ON | `POST /api/irrigation/{node_id}/trigger` | `{"action": "ON", "durationSeconds": <cap>}` |
| OFF | `POST /api/irrigation/{node_id}/stop` or safety timer expiry | `{"action": "OFF", "durationSeconds": 0}` |

---

## Common Error Shape

All 4xx/5xx errors use FastAPI's default error envelope:

```json
{"detail": "<human-readable message>"}
```

Validation errors (422) use the extended Pydantic shape:

```json
{
  "detail": [
    {
      "type": "value_error",
      "loc": ["body", "thresholds", "soil_moisture", "desired_max"],
      "msg": "desired_max must be >= desired_min",
      "input": 20.0
    }
  ]
}
```

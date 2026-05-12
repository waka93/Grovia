# Behavior: Metric config CRUD via REST API (AC-5, AC-12, AC-13, PRD US-8, US-9)

VALID_METRIC = {
    "id": "soil_moisture",
    "label": "Soil Moisture",
    "unit": "%",
    "condition_codes": {"LOW": "SOIL_DRY", "HIGH": "SOIL_WET"},
    "sensor_type": "capacitive_moisture",
}


def test_add_and_list_metric_config(client):
    assert client.post("/api/metrics", json=VALID_METRIC).status_code == 201
    metrics = client.get("/api/metrics").json()
    assert any(m["id"] == "soil_moisture" for m in metrics)


def test_remove_metric_config_disappears_from_list(client):
    client.post("/api/metrics", json=VALID_METRIC)
    client.delete("/api/metrics/soil_moisture")
    metrics = client.get("/api/metrics").json()
    assert not any(m["id"] == "soil_moisture" for m in metrics)


def test_delete_nonexistent_metric_returns_404(client):
    assert client.delete("/api/metrics/not-a-metric").status_code == 404


def test_add_duplicate_metric_returns_409(client):
    client.post("/api/metrics", json=VALID_METRIC)
    assert client.post("/api/metrics", json=VALID_METRIC).status_code == 409


def test_metric_config_fields_are_preserved(client):
    client.post("/api/metrics", json=VALID_METRIC)
    metric = next(m for m in client.get("/api/metrics").json() if m["id"] == "soil_moisture")
    assert metric["label"] == "Soil Moisture"
    assert metric["unit"] == "%"
    assert metric["condition_codes"] == {"LOW": "SOIL_DRY", "HIGH": "SOIL_WET"}

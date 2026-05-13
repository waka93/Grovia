# Behavior: Plants CRUD via REST API (AC-3, AC-11, PRD US-2, US-7)

# B8: node_id removed — creating a plant without a node is a valid first step
VALID_PLANT = {
    "name": "Tomato #1",
    "species_id": "solanum-lycopersicum",
    "species_name": "Solanum lycopersicum",
    "type_id": "tomato",
    "thresholds": {
        "soil_moisture": {"desired_min": 40.0, "desired_max": 70.0, "source": "manual"}
    },
}


def test_add_plant_returns_plant_with_id(client):
    response = client.post("/api/plants", json=VALID_PLANT)
    assert response.status_code == 201
    body = response.json()
    assert body["name"] == "Tomato #1"
    assert "id" in body


def test_list_plants_includes_added_plant(client):
    client.post("/api/plants", json=VALID_PLANT)
    response = client.get("/api/plants")
    assert response.status_code == 200
    plants = response.json()
    assert len(plants) == 1
    assert plants[0]["name"] == "Tomato #1"


def test_delete_plant_removes_it_from_list(client):
    r = client.post("/api/plants", json=VALID_PLANT)
    plant_id = r.json()["id"]
    r = client.delete(f"/api/plants/{plant_id}")
    assert r.status_code == 204
    assert client.get("/api/plants").json() == []


def test_delete_nonexistent_plant_returns_404(client):
    response = client.delete("/api/plants/nonexistent-id")
    assert response.status_code == 404


def test_add_plant_with_missing_required_field_returns_422(client):
    payload = {**VALID_PLANT}
    del payload["name"]
    assert client.post("/api/plants", json=payload).status_code == 422


def test_add_plant_with_negative_threshold_is_valid(client):
    """M8: Negative desired_min is now valid (e.g. temperature in °C can be negative)."""
    payload = {
        **VALID_PLANT,
        "thresholds": {"temperature": {"desired_min": -5.0, "desired_max": 10.0, "source": "manual"}},
    }
    assert client.post("/api/plants", json=payload).status_code == 201


def test_add_plant_where_max_lt_min_returns_422(client):
    """M8: desired_max < desired_min must be rejected."""
    payload = {
        **VALID_PLANT,
        "thresholds": {"soil_moisture": {"desired_min": 70.0, "desired_max": 40.0, "source": "manual"}},
    }
    assert client.post("/api/plants", json=payload).status_code == 422


def test_multiple_plants_all_appear_in_list(client):
    plant_b = {**VALID_PLANT, "name": "Tomato #2"}
    client.post("/api/plants", json=VALID_PLANT)
    client.post("/api/plants", json=plant_b)
    plants = client.get("/api/plants").json()
    assert len(plants) == 2
    names = {p["name"] for p in plants}
    assert names == {"Tomato #1", "Tomato #2"}


def test_create_plant_with_unknown_node_returns_404(client):
    """B8: POST /api/plants with a node_id that doesn't exist must return 404."""
    payload = {**VALID_PLANT, "node_id": "nonexistent-node-uuid"}
    response = client.post("/api/plants", json=payload)
    assert response.status_code == 404
    assert "node" in response.json()["detail"].lower()

# Behavior: POST /api/suggestions — static condition codes and GPT with caching (AC-4, AC-15, AC-16, AC-17, ADR-007)

from unittest.mock import MagicMock, patch

SNAPSHOT = {
    "plant_id": "plant-uuid-1",
    "readings": {
        "soil_moisture": {"value": 20.0, "timestamp": "2026-05-12T10:00:00Z"}
    },
    "thresholds": {
        "soil_moisture": {"min": 40.0, "max": 70.0, "unit": "%"}
    },
}

IN_RANGE_SNAPSHOT = {
    **SNAPSHOT,
    "readings": {"soil_moisture": {"value": 55.0, "timestamp": "2026-05-12T10:00:00Z"}},
}


# --- Static engine ---

def test_static_mode_returns_soil_dry_code_when_moisture_low(client):
    client.put("/api/settings", json={"suggestion_mode": "static"})
    body = client.post("/api/suggestions", json=SNAPSHOT).json()
    assert body["engine"] == "static"
    codes = [s["condition_code"] for s in body["suggestions"]]
    assert "SOIL_DRY" in codes


def test_static_mode_returns_ok_severity_when_all_metrics_in_range(client):
    client.put("/api/settings", json={"suggestion_mode": "static"})
    body = client.post("/api/suggestions", json=IN_RANGE_SNAPSHOT).json()
    assert all(s["severity"] == "ok" for s in body["suggestions"])


def test_static_mode_makes_no_external_network_call(client):
    client.put("/api/settings", json={"suggestion_mode": "static"})
    # If any HTTP call is attempted this will raise — proving no network access
    with patch("httpx.AsyncClient.get", side_effect=AssertionError("network call in static mode")):
        with patch("httpx.AsyncClient.post", side_effect=AssertionError("network call in static mode")):
            response = client.post("/api/suggestions", json=SNAPSHOT)
    assert response.status_code == 200


# --- GPT engine ---

def test_gpt_mode_returns_ai_engine_and_suggestion_text(client):
    client.put("/api/settings", json={"suggestion_mode": "gpt", "gpt_api_key": "sk-test"})

    fake_reply = "Your tomato needs water urgently. Consider irrigating now."
    with patch("hub.services.gpt_suggestion_engine.GptSuggestionEngine._call_openai", return_value=fake_reply):
        body = client.post("/api/suggestions", json=SNAPSHOT).json()

    assert body["engine"] == "ai"
    assert body["suggestions"][0]["message"] == fake_reply


def test_gpt_mode_cache_hit_skips_openai_on_identical_snapshot(client):
    client.put("/api/settings", json={"suggestion_mode": "gpt", "gpt_api_key": "sk-test"})

    fake_reply = "Cached suggestion."
    with patch("hub.services.gpt_suggestion_engine.GptSuggestionEngine._call_openai", return_value=fake_reply) as mock_call:
        client.post("/api/suggestions", json=SNAPSHOT)   # first — cache miss
        body = client.post("/api/suggestions", json=SNAPSHOT).json()  # second — cache hit

    assert mock_call.call_count == 1
    assert body["cached"] is True


def test_gpt_mode_without_api_key_returns_400_with_message(client):
    client.put("/api/settings", json={"suggestion_mode": "gpt"})  # no key
    response = client.post("/api/suggestions", json=SNAPSHOT)
    assert response.status_code == 400
    assert "api key" in response.json()["detail"].lower()

# Behavior: Settings API — GPT key redaction and mode persistence (AC-14, AC-17, ADR-006)


def test_get_settings_redacts_gpt_api_key(client):
    client.put("/api/settings", json={"suggestion_mode": "static", "gpt_api_key": "sk-supersecret1234"})
    body = client.get("/api/settings").json()
    assert "sk-supersecret1234" not in str(body)
    # Redacted value must be present and start with *** (not empty — confirms a key is set)
    assert body["gpt_api_key"].startswith("***")


def test_suggestion_mode_persists(client):
    client.put("/api/settings", json={"suggestion_mode": "gpt", "gpt_api_key": "sk-test"})
    assert client.get("/api/settings").json()["suggestion_mode"] == "gpt"


def test_update_settings_mode_only_no_key_required(client):
    assert client.put("/api/settings", json={"suggestion_mode": "static"}).status_code == 200


def test_get_settings_returns_empty_key_indicator_when_no_key_set(client):
    client.put("/api/settings", json={"suggestion_mode": "static"})
    body = client.get("/api/settings").json()
    # gpt_api_key should be null or empty string — never the raw value
    assert body.get("gpt_api_key") in (None, "", "***")

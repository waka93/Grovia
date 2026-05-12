# Behavior: SpeciesClient OpenPlantbook → Trefle → manual fallback chain (AC-9, ADR-009)

from unittest.mock import AsyncMock, patch

import pytest

from hub.services.species_client import SpeciesClient

OPENPLANTBOOK_HIT = {
    "pid": "solanum-lycopersicum",
    "display_pid": "Solanum lycopersicum",
    "min_soil_moist": 40,
    "max_soil_moist": 70,
    "min_temp": 18,
    "max_temp": 30,
    "min_light_lux": 20000,
    "max_light_lux": 70000,
}

TREFLE_HIT = {
    "slug": "solanum-lycopersicum",
    "ground_humidity": 6,       # maps to 60% via mapping table
    "minimum_temperature": {"deg_c": 10},
    "maximum_temperature": {"deg_c": 35},
    "light": 8,                 # maps to 80 000 lux
    "ph_minimum": 5.5,
    "ph_maximum": 7.0,
}


@pytest.mark.asyncio
async def test_openplantbook_hit_returns_native_unit_thresholds():
    client = SpeciesClient(openplantbook_token="tok", trefle_token="tok2")
    with patch.object(client, "_fetch_openplantbook", new=AsyncMock(return_value=OPENPLANTBOOK_HIT)), \
         patch.object(client, "_fetch_trefle", new=AsyncMock(return_value=None)):
        results = await client.search("tomato")

    assert len(results) > 0
    thresholds = results[0]["thresholds"]
    assert thresholds["soil_moisture"]["desired_min"] == 40
    assert thresholds["soil_moisture"]["desired_max"] == 70
    assert thresholds["soil_moisture"]["source"] == "openplantbook"


@pytest.mark.asyncio
async def test_openplantbook_miss_falls_back_to_trefle():
    client = SpeciesClient(openplantbook_token="tok", trefle_token="tok2")
    with patch.object(client, "_fetch_openplantbook", new=AsyncMock(return_value=None)), \
         patch.object(client, "_fetch_trefle", new=AsyncMock(return_value=TREFLE_HIT)):
        results = await client.search("tomato")

    thresholds = results[0]["thresholds"]
    assert thresholds["soil_moisture"]["source"] == "trefle"
    # ground_humidity=6 → 6/10*100 = 60%
    assert thresholds["soil_moisture"]["desired_min"] == pytest.approx(60.0, abs=1)


@pytest.mark.asyncio
async def test_trefle_scales_are_mapped_to_real_units():
    client = SpeciesClient(openplantbook_token="tok", trefle_token="tok2")
    with patch.object(client, "_fetch_openplantbook", new=AsyncMock(return_value=None)), \
         patch.object(client, "_fetch_trefle", new=AsyncMock(return_value=TREFLE_HIT)):
        results = await client.search("tomato")

    thresholds = results[0]["thresholds"]
    # light=8 → 8/10*100000 = 80000 lux
    assert thresholds["light"]["desired_max"] == pytest.approx(80000, rel=0.05)
    # temperature is direct °C
    assert thresholds["temperature"]["desired_min"] == 10


@pytest.mark.asyncio
async def test_both_apis_unavailable_returns_empty_thresholds_with_manual_source():
    client = SpeciesClient(openplantbook_token="tok", trefle_token="tok2")
    with patch.object(client, "_fetch_openplantbook", new=AsyncMock(return_value=None)), \
         patch.object(client, "_fetch_trefle", new=AsyncMock(return_value=None)):
        results = await client.search("unknownplant")

    # Either empty results or a result with empty/manual thresholds
    if results:
        assert results[0]["thresholds"] == {} or all(
            v.get("source") == "manual" for v in results[0]["thresholds"].values()
        )


@pytest.mark.asyncio
async def test_trefle_5xx_is_treated_as_unavailable_falls_back_to_manual():
    client = SpeciesClient(openplantbook_token="tok", trefle_token="tok2")
    with patch.object(client, "_fetch_openplantbook", new=AsyncMock(return_value=None)), \
         patch.object(client, "_fetch_trefle", new=AsyncMock(side_effect=Exception("503 Service Unavailable"))):
        results = await client.search("tomato")

    if results:
        assert results[0]["thresholds"] == {} or all(
            v.get("source") == "manual" for v in results[0]["thresholds"].values()
        )

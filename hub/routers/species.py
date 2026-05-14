import asyncio
import os
from collections import OrderedDict
from typing import Optional

from fastapi import APIRouter, Depends, Path, Query

from hub.services.species_client import SpeciesClient

router = APIRouter(prefix="/api/species", tags=["species"])

# M1: module-level singleton + LRU caches
_client_instance: Optional[SpeciesClient] = None
_search_cache: OrderedDict[str, list] = OrderedDict()
_conditions_cache: OrderedDict[str, dict] = OrderedDict()
_SEARCH_CACHE_MAXSIZE = 200
_CONDITIONS_CACHE_MAXSIZE = 200
_cache_lock = asyncio.Lock()  # m2: lock to prevent concurrent cache mutations


def get_species_client() -> SpeciesClient:
    global _client_instance
    if _client_instance is None:
        _client_instance = SpeciesClient(
            openplantbook_token=os.getenv("OPENPLANTBOOK_TOKEN", ""),
            trefle_token=os.getenv("TREFLE_TOKEN", ""),
        )
    return _client_instance


def _lru_get(cache: OrderedDict, key: str):
    if key not in cache:
        return None
    cache.move_to_end(key)
    return cache[key]


def _lru_set(cache: OrderedDict, key: str, value, maxsize: int) -> None:
    if key in cache:
        cache.move_to_end(key)
    cache[key] = value
    if len(cache) > maxsize:
        cache.popitem(last=False)


@router.get("/search")
async def search_species(
    q: str = Query(..., min_length=1, max_length=200),
    client: SpeciesClient = Depends(get_species_client),
):
    async with _cache_lock:
        cached = _lru_get(_search_cache, q)
        if cached is not None:
            return cached
    # Cache miss: HTTP call is made outside the lock to avoid blocking other requests.
    # Two concurrent cache-misses for the same key both fetch and write — benign double-fetch;
    # the second write overwrites with identical data and the LRU cap still holds.
    results = await client.search(q)
    async with _cache_lock:
        _lru_set(_search_cache, q, results, _SEARCH_CACHE_MAXSIZE)
    return results


# B12: GET /api/species/{species_id}/conditions
@router.get("/{species_id}/conditions")
async def get_species_conditions(
    species_id: str = Path(..., pattern=r"^[A-Za-z0-9_-]{1,128}$"),
    client: SpeciesClient = Depends(get_species_client),
):
    async with _cache_lock:
        cached = _lru_get(_conditions_cache, species_id)
        if cached is not None:
            return cached
    result = await client.get_conditions(species_id)
    async with _cache_lock:
        _lru_set(_conditions_cache, species_id, result, _CONDITIONS_CACHE_MAXSIZE)
    return result

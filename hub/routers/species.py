import asyncio
import os
from typing import Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.services.species_client import SpeciesClient

router = APIRouter(prefix="/api/species", tags=["species"])

# M1: module-level singleton + search cache
_client_instance: Optional[SpeciesClient] = None
_search_cache: dict[str, list] = {}
_SEARCH_CACHE_MAXSIZE = 200
_cache_lock = asyncio.Lock()  # m2: lock to prevent concurrent cache mutations


def get_species_client() -> SpeciesClient:
    global _client_instance
    if _client_instance is None:
        _client_instance = SpeciesClient(
            openplantbook_token=os.getenv("OPENPLANTBOOK_TOKEN", ""),
            trefle_token=os.getenv("TREFLE_TOKEN", ""),
        )
    return _client_instance


@router.get("/search")
async def search_species(
    q: str = Query(..., min_length=1, max_length=200),  # M9
    db: Session = Depends(get_db),
):
    # m2: check cache under lock; release lock before the HTTP call
    async with _cache_lock:
        if q in _search_cache:
            return _search_cache[q]
    # Cache miss: perform HTTP call outside the lock
    client = get_species_client()
    results = await client.search(q)
    # Re-acquire lock to write the result
    async with _cache_lock:
        # M1: simple LRU-like cache — evict oldest entry if at capacity
        if len(_search_cache) >= _SEARCH_CACHE_MAXSIZE:
            oldest_key = next(iter(_search_cache))
            del _search_cache[oldest_key]
        _search_cache[q] = results
    return results


# B12: GET /api/species/{species_id}/conditions
@router.get("/{species_id}/conditions")
async def get_species_conditions(species_id: str, db: Session = Depends(get_db)):
    client = get_species_client()
    return await client.get_conditions(species_id)

import os

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from hub.db.database import get_db
from hub.services.species_client import SpeciesClient

router = APIRouter(prefix="/api/species", tags=["species"])


def _get_client() -> SpeciesClient:
    return SpeciesClient(
        openplantbook_token=os.getenv("OPENPLANTBOOK_TOKEN", ""),
        trefle_token=os.getenv("TREFLE_TOKEN", ""),
    )


@router.get("/search")
async def search_species(q: str, db: Session = Depends(get_db)):
    client = _get_client()
    return await client.search(q)

from contextlib import asynccontextmanager

from fastapi import FastAPI

from hub.db.database import init_db
from hub.routers import irrigation, metrics, nodes, plants, settings, species, suggestions


@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    yield


app = FastAPI(title="Grovia Hub", lifespan=lifespan)

app.include_router(plants.router)
app.include_router(metrics.router)
app.include_router(nodes.router)
app.include_router(irrigation.router)
app.include_router(species.router)
app.include_router(settings.router)
app.include_router(suggestions.router)

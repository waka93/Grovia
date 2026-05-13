"""M2: Background task that deletes SensorReading rows older than 30 days, runs daily.
M5: Also prunes SuggestionCache rows older than 30 days.
M15: Accepts session_factory parameter instead of importing SessionLocal directly.
"""

import asyncio
import logging
from datetime import datetime, timedelta, timezone
from typing import Callable

from hub.models.models import SensorReading, SuggestionCache

logger = logging.getLogger(__name__)


async def prune_old_readings(session_factory: Callable) -> None:
    """M15: session_factory is injected from main.py."""
    await asyncio.sleep(5)  # brief startup delay before first prune
    while True:
        db = session_factory()
        try:
            cutoff = datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(days=30)  # M16
            deleted_readings = (
                db.query(SensorReading)
                .filter(SensorReading.timestamp < cutoff)
                .delete()
            )
            # M5: also prune stale SuggestionCache entries
            deleted_cache = (
                db.query(SuggestionCache)
                .filter(SuggestionCache.cached_at < cutoff)
                .delete()
            )
            db.commit()
            logger.info(
                "Pruned %d sensor readings and %d suggestion cache entries older than 30 days",
                deleted_readings,
                deleted_cache,
            )
        except Exception as e:
            logger.exception("Failed to prune old data: %s", e)
            db.rollback()
        finally:
            db.close()
        await asyncio.sleep(86400)  # 24 hours until next prune

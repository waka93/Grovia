"""M2: Background task that deletes SensorReading rows older than 30 days, runs daily."""

import asyncio
import logging
from datetime import datetime, timedelta

from hub.db.database import SessionLocal
from hub.models.models import SensorReading

logger = logging.getLogger(__name__)


async def prune_old_readings() -> None:
    while True:
        await asyncio.sleep(86400)  # 24 hours
        db = SessionLocal()
        try:
            cutoff = datetime.utcnow() - timedelta(days=30)
            deleted = (
                db.query(SensorReading)
                .filter(SensorReading.timestamp < cutoff)
                .delete()
            )
            db.commit()
            logger.info("Pruned %d sensor readings older than 30 days", deleted)
        except Exception as e:
            logger.exception("Failed to prune old sensor readings: %s", e)
            db.rollback()
        finally:
            db.close()

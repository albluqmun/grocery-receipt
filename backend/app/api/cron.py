"""Daily jobs. Vercel calls them with GET (see vercel.json); not meant to be used by hand."""

from collections import Counter
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.dependencies import require_drive, require_gemini
from app.core.config import settings
from app.core.database import get_db
from app.schemas.enrichment import EnrichmentResult
from app.schemas.google_drive import DriveSyncResponse, SyncFileStatus
from app.services.enrichment import enrich_pending
from app.services.google_drive import sync_drive_folder
from app.services.healthcheck import send_signal

router = APIRouter(prefix="/cron", include_in_schema=False)

# About 200 s at the usual pace of Open Food Facts; a request can last 300 s
_ENRICH_LIMIT = 10


@asynccontextmanager
async def _signal_exceptions(url: str) -> AsyncIterator[None]:
    try:
        yield
    except Exception as exc:
        # Only the type: the text of an exception can carry private data
        await send_signal(url, ok=False, message=type(exc).__name__)
        raise


@router.get("/sync", response_model=DriveSyncResponse)
async def sync(
    db: AsyncSession = Depends(get_db),
    _gemini: None = Depends(require_gemini),
    _drive: None = Depends(require_drive),
):
    url = settings.healthcheck_sync_url
    async with _signal_exceptions(url):
        result = await sync_drive_folder(db)

    codes = Counter(r.error_code for r in result.results if r.status == SyncFileStatus.ERROR)
    summary = [f"errors={result.files_error}", *sorted(f"{c}={n}" for c, n in codes.items())]
    await send_signal(url, ok=result.files_error == 0, message=" ".join(summary))
    return result


@router.get("/enrich", response_model=EnrichmentResult)
async def enrich(
    db: AsyncSession = Depends(get_db),
    _gemini: None = Depends(require_gemini),
):
    url = settings.healthcheck_enrich_url
    async with _signal_exceptions(url):
        result = await enrich_pending(db, limit=_ENRICH_LIMIT)
        # get_db would commit after the response, too late to report a failure
        await db.commit()

    # Products that failed are not an error: they stay pending and are retried tomorrow
    await send_signal(url, ok=True, message=f"failed={result.failed}")
    return result

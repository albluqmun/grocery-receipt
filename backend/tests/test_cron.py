from unittest.mock import AsyncMock, patch

import pytest
from httpx import AsyncClient
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.config import settings
from app.models.product import Product
from app.schemas.enrichment import EnrichmentResult
from app.schemas.google_drive import (
    DriveSyncFileResult,
    DriveSyncResponse,
    SyncErrorCode,
    SyncFileStatus,
)

SYNC = "/api/v1/cron/sync"
ENRICH = "/api/v1/cron/enrich"
SYNC_URL = "https://hc.test/sync"
ENRICH_URL = "https://hc.test/enrich"


@pytest.fixture(autouse=True)
def _fake_settings(monkeypatch):
    monkeypatch.setattr(settings, "gemini_api_key", "fake-key")
    monkeypatch.setattr(settings, "google_drive_credentials_path", "/fake/credentials.json")
    monkeypatch.setattr(settings, "google_drive_credentials_json", "")
    monkeypatch.setattr(settings, "google_drive_folder_id", "fake-folder-id")
    monkeypatch.setattr(settings, "healthcheck_sync_url", SYNC_URL)
    monkeypatch.setattr(settings, "healthcheck_enrich_url", ENRICH_URL)


@pytest.fixture
def signal():
    with patch("app.api.cron.send_signal", new_callable=AsyncMock) as mock:
        yield mock


@pytest.fixture
def sync():
    with patch("app.api.cron.sync_drive_folder", new_callable=AsyncMock) as mock:
        yield mock


@pytest.fixture
def enrich():
    with patch("app.api.cron.enrich_pending", new_callable=AsyncMock) as mock:
        yield mock


def _error(code: SyncErrorCode) -> DriveSyncFileResult:
    return DriveSyncFileResult(
        file_name="secreto.pdf", status=SyncFileStatus.ERROR, error_code=code
    )


async def test_sync_signals_success(signal, sync, client: AsyncClient):
    skipped = DriveSyncFileResult(
        file_name="grande.pdf",
        status=SyncFileStatus.SKIPPED,
        error_code=SyncErrorCode.FILE_TOO_LARGE,
    )
    sync.return_value = DriveSyncResponse.from_results(files_found=1, results=[skipped])

    resp = await client.get(SYNC)

    assert resp.status_code == 200
    assert resp.json()["files_found"] == 1
    signal.assert_awaited_once_with(SYNC_URL, ok=True, message="errors=0")


async def test_sync_signals_files_in_error(signal, sync, client: AsyncClient):
    sync.return_value = DriveSyncResponse.from_results(
        files_found=2,
        results=[_error(SyncErrorCode.PARSE_ERROR), _error(SyncErrorCode.INVALID_PDF)],
    )

    resp = await client.get(SYNC)

    assert resp.status_code == 200
    signal.assert_awaited_once_with(
        SYNC_URL, ok=False, message="errors=2 invalid_pdf=1 parse_error=1"
    )


async def test_sync_signals_exception(signal, sync, client: AsyncClient):
    sync.side_effect = RuntimeError("secreto")

    with pytest.raises(RuntimeError):
        await client.get(SYNC)

    signal.assert_awaited_once_with(SYNC_URL, ok=False, message="RuntimeError")


async def test_enrich_processes_ten_and_signals(signal, enrich, client: AsyncClient):
    enrich.return_value = EnrichmentResult(
        processed=10, enriched=8, not_found=1, skipped=0, failed=True
    )

    resp = await client.get(ENRICH)

    assert resp.status_code == 200
    assert resp.json()["processed"] == 10
    assert enrich.await_args.kwargs == {"limit": 10}
    signal.assert_awaited_once()
    assert signal.await_args.args == (ENRICH_URL,)
    assert signal.await_args.kwargs["ok"] is True


async def test_enrich_is_committed_before_the_signal(
    signal, client: AsyncClient, db_session: AsyncSession, engine
):
    db_session.add(Product(name="LECHE ENTERA"))
    await db_session.commit()
    seen = []

    async def read_from_another_session(*_args, **_kwargs):
        async with async_sessionmaker(engine)() as other:
            seen.append(await other.scalar(select(Product.off_synced_at)))

    signal.side_effect = read_from_another_session
    with patch("app.services.enrichment.search_products", new_callable=AsyncMock, return_value=[]):
        await client.get(ENRICH)

    assert len(seen) == 1
    assert seen[0] is not None


async def test_enrich_signals_exception(signal, enrich, client: AsyncClient):
    enrich.side_effect = RuntimeError("secreto")

    with pytest.raises(RuntimeError):
        await client.get(ENRICH)

    signal.assert_awaited_once_with(ENRICH_URL, ok=False, message="RuntimeError")


@pytest.mark.parametrize(
    ("path", "missing"),
    [
        (SYNC, "gemini_api_key"),
        (ENRICH, "gemini_api_key"),
        (SYNC, "google_drive_folder_id"),
    ],
)
async def test_cron_needs_configuration(client: AsyncClient, monkeypatch, path, missing):
    monkeypatch.setattr(settings, missing, "")

    resp = await client.get(path)

    assert resp.status_code == 503


async def test_cron_is_hidden_from_swagger(client: AsyncClient):
    resp = await client.get("/openapi.json")

    assert not [path for path in resp.json()["paths"] if "/cron/" in path]

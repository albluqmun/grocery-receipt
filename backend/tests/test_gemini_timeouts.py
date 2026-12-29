"""A slow or dead Gemini call must fail fast and must not lose already processed files."""

from unittest.mock import AsyncMock, MagicMock, patch

import httpx
import pytest
from httpx import AsyncClient
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.models.ticket import Ticket
from app.schemas.enrichment import OFFCandidate
from app.schemas.google_drive import DriveFile
from app.services import gemini
from tests.conftest import make_extracted_receipt, unique_pdf

_DRIVE = "app.services.google_drive"


@pytest.fixture(autouse=True)
def _fake_settings(monkeypatch):
    monkeypatch.setattr(settings, "gemini_api_key", "fake-key")
    monkeypatch.setattr(settings, "google_drive_credentials_path", "/fake/credentials.json")
    monkeypatch.setattr(settings, "google_drive_folder_id", "fake-folder-id")


@pytest.fixture(autouse=True)
def _no_enrichment():
    with patch("app.services.receipt.enrich_products", new_callable=AsyncMock) as m:
        yield m


def test_client_has_timeout_and_retries(monkeypatch):
    monkeypatch.setattr(gemini, "_client", None)
    monkeypatch.setattr(settings, "gemini_timeout_seconds", 42)

    with patch("app.services.gemini.genai.Client") as client_cls:
        gemini._get_client()

    options = client_cls.call_args.kwargs["http_options"]
    assert options.timeout == 42_000  # milliseconds
    assert options.retry_options.attempts == 2


async def test_match_returns_empty_on_timeout():
    client = MagicMock()
    client.aio.models.generate_content = AsyncMock(side_effect=httpx.ReadTimeout("slow"))
    candidates = {"X": [OFFCandidate(code="1", product_name="x")]}

    with patch("app.services.gemini._get_client", return_value=client):
        assert await gemini.match_products_with_off(candidates) == {}


@patch("app.api.tickets.extract_receipt_from_pdf", new_callable=AsyncMock)
async def test_upload_timeout_returns_502(mock_extract: AsyncMock, client: AsyncClient):
    mock_extract.side_effect = httpx.ReadTimeout("slow")

    resp = await client.post(
        "/api/v1/tickets/upload", files={"file": ("t.pdf", unique_pdf(), "application/pdf")}
    )

    assert resp.status_code == 502


@patch(f"{_DRIVE}.extract_receipt_from_pdf", new_callable=AsyncMock)
@patch(f"{_DRIVE}.download_file", new_callable=AsyncMock)
@patch(f"{_DRIVE}.list_pdf_files", new_callable=AsyncMock)
async def test_sync_commits_each_file_and_reports_timeout(
    mock_list: AsyncMock,
    mock_download: AsyncMock,
    mock_extract: AsyncMock,
    client: AsyncClient,
    engine,
):
    mock_list.return_value = [
        DriveFile(id="drive-2", name="slow.pdf"),
        DriveFile(id="drive-1", name="ok.pdf"),
    ]
    mock_download.side_effect = [unique_pdf(), unique_pdf()]
    committed_before_second_file: list[int] = []

    async def _extract(_pdf: bytes):
        if not committed_before_second_file and mock_extract.await_count == 1:
            return make_extracted_receipt()
        # A separate session only sees committed rows
        async with AsyncSession(engine) as other:
            count = await other.scalar(select(func.count()).select_from(Ticket))
            committed_before_second_file.append(count)
        raise httpx.ReadTimeout("slow")

    mock_extract.side_effect = _extract

    resp = await client.post("/api/v1/tickets/drive/sync")

    assert committed_before_second_file == [1]
    body = resp.json()
    assert body["files_processed"] == 1
    assert body["results"][1]["error_code"] == "gemini_error"

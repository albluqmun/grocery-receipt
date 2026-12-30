import asyncio
import io
import json
import logging

import httpx
from google.genai.errors import APIError as GeminiAPIError
from google.oauth2 import service_account
from googleapiclient.discovery import build
from googleapiclient.http import MediaIoBaseDownload
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.schemas.google_drive import (
    DriveFile,
    DriveSyncFileResult,
    DriveSyncResponse,
    SyncErrorCode,
    SyncFileStatus,
)
from app.schemas.receipt import ReceiptUploadResponse
from app.services.gemini import ReceiptParseError, extract_receipt_from_pdf
from app.services.receipt import (
    compute_pdf_hash,
    find_by_pdf_hash,
    get_existing_drive_file_ids,
    mark_drive_file_processed,
    process_extracted_receipt,
    validate_pdf_bytes,
)

logger = logging.getLogger(__name__)

SCOPES = ["https://www.googleapis.com/auth/drive.readonly"]

_service = None


def _get_service():
    """Lazily initialize the Google Drive API service (singleton)."""
    global _service
    if _service is None:
        if settings.google_drive_credentials_json:
            credentials = service_account.Credentials.from_service_account_info(
                json.loads(settings.google_drive_credentials_json), scopes=SCOPES
            )
        else:
            credentials = service_account.Credentials.from_service_account_file(
                settings.google_drive_credentials_path, scopes=SCOPES
            )
        _service = build("drive", "v3", credentials=credentials)
    return _service


def _list_pdf_files_sync(folder_id: str) -> list[DriveFile]:
    """List PDF files in a Drive folder, ordered by createdTime desc."""
    service = _get_service()
    query = f"'{folder_id}' in parents and mimeType='application/pdf' and trashed=false"
    files: list[DriveFile] = []
    page_token = None

    while True:
        response = (
            service.files()
            .list(
                q=query,
                fields="nextPageToken, files(id, name, size)",
                orderBy="createdTime desc",
                pageSize=100,
                pageToken=page_token,
            )
            .execute()
        )
        for f in response.get("files", []):
            size = int(f["size"]) if "size" in f else None
            files.append(DriveFile(id=f["id"], name=f["name"], size=size))

        page_token = response.get("nextPageToken")
        if not page_token:
            break

    return files


def _download_file_sync(file_id: str) -> bytes:
    """Download a file's content from Google Drive."""
    service = _get_service()
    request = service.files().get_media(fileId=file_id)
    buffer = io.BytesIO()
    downloader = MediaIoBaseDownload(buffer, request)
    done = False
    while not done:
        _, done = downloader.next_chunk()
    return buffer.getvalue()


async def list_pdf_files(folder_id: str) -> list[DriveFile]:
    """List PDF files in a Drive folder (async wrapper)."""
    return await asyncio.to_thread(_list_pdf_files_sync, folder_id)


async def download_file(file_id: str) -> bytes:
    """Download a file from Google Drive (async wrapper)."""
    return await asyncio.to_thread(_download_file_sync, file_id)


def _too_large_result(df: DriveFile, max_bytes: int) -> DriveSyncFileResult:
    return DriveSyncFileResult(
        file_name=df.name,
        status=SyncFileStatus.SKIPPED,
        error_code=SyncErrorCode.FILE_TOO_LARGE,
        error_detail=f"El archivo supera el tamaño máximo de {max_bytes // (1024 * 1024)} MB",
    )


async def _process_single_file(db: AsyncSession, df: DriveFile) -> DriveSyncFileResult:
    """Download, validate, extract, and persist a single Drive PDF."""
    pdf_bytes = await download_file(df.id)
    # Drive may not report the size up front, so check the actual content too
    max_bytes = settings.max_upload_bytes
    if len(pdf_bytes) > max_bytes:
        return _too_large_result(df, max_bytes)

    validation_error = validate_pdf_bytes(pdf_bytes)
    if validation_error:
        await mark_drive_file_processed(db, df.id, SyncErrorCode.INVALID_PDF)
        return DriveSyncFileResult(
            file_name=df.name,
            status=SyncFileStatus.ERROR,
            error_code=SyncErrorCode.INVALID_PDF,
            error_detail=validation_error,
        )

    pdf_hash = compute_pdf_hash(pdf_bytes)

    existing = await find_by_pdf_hash(db, pdf_hash)
    if existing:
        logger.info("Duplicate PDF hash for '%s', ticket=%s", df.name, existing.id)
        await mark_drive_file_processed(db, df.id, SyncFileStatus.DUPLICATE)
        return DriveSyncFileResult(
            file_name=df.name,
            status=SyncFileStatus.DUPLICATE,
            detail=ReceiptUploadResponse.duplicate_from(existing),
        )

    extracted = await extract_receipt_from_pdf(pdf_bytes)
    response = await process_extracted_receipt(db, extracted, pdf_hash, drive_file_id=df.id)

    if response.duplicate:
        await mark_drive_file_processed(db, df.id, SyncFileStatus.DUPLICATE)
    result_status = SyncFileStatus.DUPLICATE if response.duplicate else SyncFileStatus.PROCESSED
    return DriveSyncFileResult(file_name=df.name, status=result_status, detail=response)


async def sync_drive_folder(db: AsyncSession) -> DriveSyncResponse:
    """Sync new PDF tickets from the configured Google Drive folder."""
    drive_files = await list_pdf_files(settings.google_drive_folder_id)
    logger.info("Found %d PDF files in Drive folder", len(drive_files))

    all_drive_ids = [df.id for df in drive_files]
    known_ids = await get_existing_drive_file_ids(db, all_drive_ids)
    pending = [df for df in drive_files if df.id not in known_ids]

    # Process oldest first so invoice_number dedup catches the earliest ticket
    pending.reverse()

    # Set oversized files aside first so they never use up batch slots
    max_bytes = settings.max_upload_bytes
    results: list[DriveSyncFileResult] = []
    processable: list[DriveFile] = []
    for df in pending:
        if df.size is not None and df.size > max_bytes:
            logger.warning("Skipping '%s' (id=%s): %d bytes exceeds limit", df.name, df.id, df.size)
            results.append(_too_large_result(df, max_bytes))
        else:
            processable.append(df)
    pending = processable

    # Apply batch limit (0 = unlimited)
    files_skipped = 0
    if settings.gemini_batch_limit > 0 and len(pending) > settings.gemini_batch_limit:
        files_skipped = len(pending) - settings.gemini_batch_limit
        pending = pending[: settings.gemini_batch_limit]
        logger.info(
            "Batch limit %d applied: processing %d files, skipping %d",
            settings.gemini_batch_limit,
            len(pending),
            files_skipped,
        )

    for df in pending:
        try:
            # Savepoint per file: a failure rolls back only this file's partial writes
            async with db.begin_nested():
                result = await _process_single_file(db, df)
        except (GeminiAPIError, httpx.HTTPError) as exc:
            logger.exception("Gemini API error for '%s' (id=%s)", df.name, df.id)
            error_code = (
                SyncErrorCode.RATE_LIMIT
                if getattr(exc, "code", None) == 429
                else SyncErrorCode.GEMINI_ERROR
            )
            result = DriveSyncFileResult(
                file_name=df.name,
                status=SyncFileStatus.ERROR,
                error_code=error_code,
                error_detail="Error en el servicio de extracción",
            )
        except ReceiptParseError:
            logger.exception("Parse error for '%s' (id=%s)", df.name, df.id)
            result = DriveSyncFileResult(
                file_name=df.name,
                status=SyncFileStatus.ERROR,
                error_code=SyncErrorCode.PARSE_ERROR,
                error_detail="No se pudo extraer datos del ticket",
            )
        except Exception:
            logger.exception("Unexpected error for '%s' (id=%s)", df.name, df.id)
            result = DriveSyncFileResult(
                file_name=df.name,
                status=SyncFileStatus.ERROR,
                error_code=SyncErrorCode.INTERNAL_ERROR,
                error_detail="Error inesperado al procesar el ticket",
            )
        results.append(result)
        # Deliberate exception to "services never commit": a sync takes minutes, and a
        # hang or restart must not roll back the files already processed (and paid for).
        await db.commit()

    return DriveSyncResponse.from_results(
        files_found=len(drive_files), results=results, files_skipped=files_skipped
    )

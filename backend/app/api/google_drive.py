from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.dependencies import require_drive, require_gemini
from app.core.database import get_db
from app.schemas.google_drive import DriveSyncResponse
from app.services.google_drive import sync_drive_folder

router = APIRouter(prefix="/tickets/drive", tags=["google-drive"])


@router.post(
    "/sync",
    response_model=DriveSyncResponse,
    status_code=status.HTTP_200_OK,
    summary="Sincronizar tickets PDF desde Google Drive",
)
async def sync_from_drive(
    db: AsyncSession = Depends(get_db),
    _gemini: None = Depends(require_gemini),
    _drive: None = Depends(require_drive),
):
    return await sync_drive_folder(db)

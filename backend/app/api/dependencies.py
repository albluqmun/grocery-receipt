from fastapi import HTTPException, status

from app.core.config import settings


def require_gemini() -> None:
    """Raise 503 if Gemini API key is not configured."""
    if not settings.gemini_api_key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Servicio de extracción no configurado (falta GEMINI_API_KEY)",
        )


def require_drive() -> None:
    """Raise 503 if Google Drive is not configured."""
    if not settings.drive_configured:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Servicio de Google Drive no configurado "
            "(faltan las credenciales o GOOGLE_DRIVE_FOLDER_ID)",
        )

from fastapi import Request
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware

from app.core.config import settings
from app.core.security import basic_auth_matches, bearer_matches, secret_matches

DOCS_PATHS: frozenset[str] = frozenset({"/swagger", "/openapi.json"})
CRON_PREFIX = "/api/v1/cron/"


class AuthMiddleware(BaseHTTPMiddleware):
    """Close every path behind its own secret.

    Docs take the HTTP Basic login, cron paths the cron secret or the API key, and
    everything else the API key. An empty secret leaves its paths open, which startup
    only allows in debug mode.
    """

    async def dispatch(self, request: Request, call_next):
        if request.method == "OPTIONS":  # CORS preflight carries no credentials
            return await call_next(request)
        path = request.url.path
        authorization = request.headers.get("Authorization")

        if path in DOCS_PATHS:
            if settings.docs_password and not basic_auth_matches(
                authorization, settings.docs_username, settings.docs_password
            ):
                return JSONResponse(
                    status_code=401,
                    content={"detail": "Usuario o contraseña incorrectos"},
                    headers={"WWW-Authenticate": 'Basic realm="Grocery Receipt", charset="UTF-8"'},
                )
            return await call_next(request)

        authorized = (
            not settings.api_key
            or secret_matches(request.headers.get("X-API-Key"), settings.api_key)
            or (
                path.startswith(CRON_PREFIX) and bearer_matches(authorization, settings.cron_secret)
            )
        )
        if not authorized:
            return JSONResponse(
                status_code=401,
                content={"detail": "API key inválida o ausente"},
            )
        return await call_next(request)

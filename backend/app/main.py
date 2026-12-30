import asyncio
import logging
from contextlib import asynccontextmanager
from pathlib import Path

from alembic.config import Config
from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import APIKeyHeader

from alembic import command
from app.api.categories import router as categories_router
from app.api.cron import router as cron_router
from app.api.google_drive import router as google_drive_router
from app.api.health import router as health_router
from app.api.middleware import AuthMiddleware
from app.api.products import router as products_router
from app.api.supermarkets import router as supermarkets_router
from app.api.tickets import router as tickets_router
from app.core.config import settings
from app.core.security import validate_security_settings

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s [%(name)s] %(message)s")
# At INFO it logs every address, and those of Healthchecks.io are secret
logging.getLogger("httpx").setLevel(logging.WARNING)
logger = logging.getLogger(__name__)

BACKEND_DIR = Path(__file__).resolve().parent.parent


def alembic_config() -> Config:
    """Alembic configuration with absolute paths: the host decides the working directory."""
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.set_main_option("script_location", str(BACKEND_DIR / "alembic"))
    return cfg


def _run_migrations() -> None:
    command.upgrade(alembic_config(), "head")


@asynccontextmanager
async def lifespan(_app: FastAPI):
    validate_security_settings(settings)
    await asyncio.to_thread(_run_migrations)
    logger.info("Database migrations applied")
    yield


api_key_header = APIKeyHeader(name="X-API-Key", auto_error=False)

app = FastAPI(
    title="Grocery Receipt API",
    description="API para seguimiento de precios de recibos de supermercado",
    version="0.1.0",
    docs_url="/swagger",
    redoc_url=None,
    lifespan=lifespan,
    dependencies=[Depends(api_key_header)],
)

app.add_middleware(AuthMiddleware)

_cors_origins = [o.strip() for o in settings.cors_origins.split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_origin_regex=r"^http://localhost(:\d+)?$",
    allow_methods=["*"],
    allow_headers=["*"],
    allow_credentials=False,
)

app.include_router(health_router)
app.include_router(supermarkets_router, prefix="/api/v1")
app.include_router(categories_router, prefix="/api/v1")
app.include_router(products_router, prefix="/api/v1")
app.include_router(tickets_router, prefix="/api/v1")
app.include_router(google_drive_router, prefix="/api/v1")
app.include_router(cron_router, prefix="/api/v1")

if not settings.gemini_api_key:
    logger.warning("GEMINI_API_KEY not set — PDF ticket extraction will be unavailable")

if not settings.drive_configured:
    logger.warning("Google Drive not configured — Drive sync will be unavailable")

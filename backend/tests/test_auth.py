import base64

import pytest
from httpx import AsyncClient

from app.core.config import Settings, settings
from app.core.security import InsecureConfigurationError, validate_security_settings


@pytest.fixture
def api_key_enabled(monkeypatch):
    monkeypatch.setattr(settings, "api_key", "secret-test-key")


async def test_missing_key_returns_401(api_key_enabled, client: AsyncClient):
    resp = await client.get("/api/v1/products")
    assert resp.status_code == 401
    assert resp.json()["detail"] == "API key inválida o ausente"


async def test_wrong_key_returns_401(api_key_enabled, client: AsyncClient):
    resp = await client.get("/api/v1/products", headers={"X-API-Key": "wrong"})
    assert resp.status_code == 401


async def test_correct_key_passes(api_key_enabled, client: AsyncClient):
    resp = await client.get("/api/v1/products", headers={"X-API-Key": "secret-test-key"})
    assert resp.status_code == 200


API_KEY_HEADER = {"X-API-Key": "secret-test-key"}
CRON_HEADER = {"Authorization": "Bearer cron-test-secret"}


def _basic(credentials: str | bytes) -> dict[str, str]:
    raw = credentials.encode() if isinstance(credentials, str) else credentials
    return {"Authorization": f"Basic {base64.b64encode(raw).decode()}"}


DOCS_HEADER = _basic("ana:cláve:con:puntos")


@pytest.fixture
def secrets_enabled(monkeypatch):
    monkeypatch.setattr(settings, "api_key", "secret-test-key")
    monkeypatch.setattr(settings, "docs_username", "ana")
    monkeypatch.setattr(settings, "docs_password", "cláve:con:puntos")
    monkeypatch.setattr(settings, "cron_secret", "cron-test-secret")


@pytest.mark.parametrize(
    "path",
    [
        "/health",
        "/swagger",
        "/openapi.json",
        "/redoc",
        "/api/v1/products",
        "/api/v1/cron/sync",
        "/api/v1/cron/enrich",
    ],
)
async def test_nothing_is_public(secrets_enabled, client: AsyncClient, path):
    resp = await client.get(path)
    assert resp.status_code == 401


async def test_docs_ask_for_login(secrets_enabled, client: AsyncClient):
    resp = await client.get("/swagger")
    assert resp.status_code == 401
    assert resp.headers["WWW-Authenticate"].startswith("Basic")
    assert resp.json()["detail"] == "Usuario o contraseña incorrectos"


@pytest.mark.parametrize("path", ["/swagger", "/openapi.json"])
async def test_docs_open_with_login(secrets_enabled, client: AsyncClient, path):
    resp = await client.get(path, headers=DOCS_HEADER)
    assert resp.status_code == 200


@pytest.mark.parametrize(
    "headers",
    [
        pytest.param(_basic("eva:cláve:con:puntos"), id="wrong-user"),
        pytest.param(_basic("ana:otra"), id="wrong-password"),
        pytest.param({"Authorization": "Basic ???"}, id="not-base64"),
        pytest.param({"Authorization": "Basic"}, id="scheme-alone"),
        pytest.param(_basic("ana"), id="no-colon"),
        pytest.param(_basic(b"\xff\xfe:x"), id="not-utf8"),
    ],
)
async def test_docs_reject_bad_login(secrets_enabled, client: AsyncClient, headers):
    resp = await client.get("/swagger", headers=headers)
    assert resp.status_code == 401


async def test_docs_reject_api_key(secrets_enabled, client: AsyncClient):
    resp = await client.get("/swagger", headers=API_KEY_HEADER)
    assert resp.status_code == 401


async def test_docs_login_does_not_open_the_api(secrets_enabled, client: AsyncClient):
    resp = await client.get("/api/v1/products", headers=DOCS_HEADER)
    assert resp.status_code == 401


async def test_health_accepts_api_key(secrets_enabled, client: AsyncClient):
    resp = await client.get("/health", headers=API_KEY_HEADER)
    assert resp.status_code == 200


async def test_cron_secret_only_opens_cron_paths(secrets_enabled, client: AsyncClient):
    for path in ("/api/v1/products", "/health"):
        resp = await client.get(path, headers=CRON_HEADER)
        assert resp.status_code == 401, path
    resp = await client.get("/api/v1/cron/unknown", headers=CRON_HEADER)
    assert resp.status_code == 404


async def test_cron_paths_accept_api_key(secrets_enabled, client: AsyncClient):
    resp = await client.get("/api/v1/cron/unknown", headers=API_KEY_HEADER)
    assert resp.status_code == 404


@pytest.mark.parametrize("header", ["Bearer ", "Bearer x"])
async def test_empty_cron_secret_is_never_accepted(
    secrets_enabled, monkeypatch, client: AsyncClient, header
):
    monkeypatch.setattr(settings, "cron_secret", "")
    resp = await client.get("/api/v1/cron/unknown", headers={"Authorization": header})
    assert resp.status_code == 401


async def test_redoc_is_gone(secrets_enabled, client: AsyncClient):
    resp = await client.get("/redoc", headers=API_KEY_HEADER)
    assert resp.status_code == 404


async def test_disabled_when_key_empty(client: AsyncClient):
    # settings.api_key defaults to "" — middleware must no-op
    resp = await client.get("/api/v1/products")
    assert resp.status_code == 200


async def test_non_ascii_key_returns_401(api_key_enabled, client: AsyncClient):
    resp = await client.get("/api/v1/products", headers={"X-API-Key": "clavé".encode("latin-1")})
    assert resp.status_code == 401


def _settings(**kwargs) -> Settings:
    return Settings(_env_file=None, secret_key="x", **kwargs)


ALL_SECRETS = {
    "api_key": "a",
    "docs_username": "b",
    "docs_password": "c",
    "cron_secret": "d",
}


@pytest.mark.parametrize("name", ALL_SECRETS)
def test_startup_fails_without_each_secret(name):
    cfg = _settings(**{**ALL_SECRETS, name: ""}, debug=False)
    with pytest.raises(InsecureConfigurationError, match=name.upper()):
        validate_security_settings(cfg)


def test_startup_allows_missing_secrets_in_debug(caplog):
    validate_security_settings(_settings(**dict.fromkeys(ALL_SECRETS, ""), debug=True))
    for name in ALL_SECRETS:
        assert name.upper() in caplog.text


def test_startup_ok_with_all_secrets_and_no_debug():
    validate_security_settings(_settings(**ALL_SECRETS, debug=False))


async def test_lifespan_refuses_to_start_without_key(monkeypatch):
    from app.main import app, lifespan

    monkeypatch.setattr(settings, "api_key", "")
    monkeypatch.setattr(settings, "debug", False)
    with pytest.raises(InsecureConfigurationError):
        async with lifespan(app):
            pass

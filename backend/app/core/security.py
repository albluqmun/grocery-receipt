import base64
import logging
import secrets

from app.core.config import Settings

logger = logging.getLogger(__name__)

REQUIRED_SECRETS = ("api_key", "docs_username", "docs_password", "cron_secret")


class InsecureConfigurationError(RuntimeError):
    """Raised at startup when the security configuration is unsafe."""


def secret_matches(provided: str | None, expected: str) -> bool:
    """Constant-time comparison of a provided secret against the expected one."""
    if provided is None:
        return False
    return secrets.compare_digest(provided.encode("utf-8"), expected.encode("utf-8"))


def basic_auth_matches(header: str | None, username: str, password: str) -> bool:
    """Check an HTTP Basic Authorization header. Malformed headers never match."""
    scheme, _, encoded = (header or "").partition(" ")
    if scheme.lower() != "basic":
        return False
    try:
        decoded = base64.b64decode(encoded.strip(), validate=True).decode("utf-8")
    except ValueError:  # covers binascii.Error and UnicodeDecodeError
        return False
    provided_username, separator, provided_password = decoded.partition(":")
    # Compare both parts always, so timing does not reveal which one is wrong
    username_ok = secret_matches(provided_username, username)
    password_ok = secret_matches(provided_password, password)
    return bool(separator) and username_ok and password_ok


def bearer_matches(header: str | None, expected: str) -> bool:
    """Check a Bearer Authorization header. An empty expected secret never matches."""
    scheme, _, token = (header or "").partition(" ")
    return bool(expected) and scheme.lower() == "bearer" and secret_matches(token, expected)


def validate_security_settings(cfg: Settings) -> None:
    """Fail fast when any path would be left open outside debug mode."""
    missing = ", ".join(name.upper() for name in REQUIRED_SECRETS if not getattr(cfg, name))
    if not missing:
        return
    if cfg.debug:
        logger.warning("%s not set — the paths they protect are open (debug mode)", missing)
        return
    raise InsecureConfigurationError(
        f"{missing} empty and DEBUG is false: refusing to start an unauthenticated API. "
        "Set them to secret values (or DEBUG=true for local development only)."
    )

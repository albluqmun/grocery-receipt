import logging

import httpx

logger = logging.getLogger(__name__)

_TIMEOUT = 5.0


async def send_signal(url: str, *, ok: bool, message: str = "") -> None:
    """Tell Healthchecks.io how a job ended. Never raises: an alert must not break the job.

    Does nothing if url is empty. The url is a secret and must not reach the logs, so only
    the type of an error is logged: its text can contain the url.
    """
    if not url:
        return
    target = url if ok else f"{url.rstrip('/')}/fail"
    try:
        async with httpx.AsyncClient(timeout=_TIMEOUT) as client:
            response = await client.post(target, content=message)
            response.raise_for_status()
    except (httpx.HTTPError, httpx.InvalidURL) as exc:
        logger.warning("Healthcheck signal not sent: %s", type(exc).__name__)

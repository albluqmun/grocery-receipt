import logging

import httpx
import pytest

import app.main  # noqa: F401  (sets the logging levels)
from app.services.healthcheck import send_signal

ADDRESS = "https://hc.test/abc"


@pytest.fixture
def requests_sent(monkeypatch):
    """Answer every request made by the service and record it. Tests may replace the answer."""
    sent = _Recorder()
    real_client = httpx.AsyncClient
    monkeypatch.setattr(
        "app.services.healthcheck.httpx.AsyncClient",
        lambda **kwargs: real_client(transport=httpx.MockTransport(sent.handle), **kwargs),
    )
    return sent


class _Recorder(list):
    answer = staticmethod(lambda: httpx.Response(200))

    def handle(self, request: httpx.Request) -> httpx.Response:
        self.append(request)
        return self.answer()


async def test_success_goes_to_the_address(requests_sent):
    await send_signal(ADDRESS, ok=True, message="errors=0")

    [request] = requests_sent
    assert (request.method, str(request.url)) == ("POST", ADDRESS)
    assert request.content == b"errors=0"


@pytest.mark.parametrize("address", [ADDRESS, f"{ADDRESS}/"])
async def test_failure_goes_to_fail(requests_sent, address):
    await send_signal(address, ok=False)

    [request] = requests_sent
    assert (request.method, str(request.url)) == ("POST", f"{ADDRESS}/fail")


async def test_nothing_is_sent_without_address(requests_sent):
    await send_signal("", ok=False)

    assert requests_sent == []


def _refuse() -> httpx.Response:
    raise httpx.ConnectError("https://hc.test/abc refused")


@pytest.mark.parametrize(
    ("address", "answer"),
    [
        pytest.param(ADDRESS, _refuse, id="down"),
        pytest.param(ADDRESS, lambda: httpx.Response(500), id="server-error"),
        pytest.param("https://hc.test:abc", lambda: httpx.Response(200), id="invalid-address"),
    ],
)
async def test_errors_are_swallowed(requests_sent, caplog, address, answer):
    requests_sent.answer = answer

    await send_signal(address, ok=True)

    assert [r.levelname for r in caplog.records] == ["WARNING"]
    assert "abc" not in caplog.text


def test_http_client_does_not_log_addresses():
    assert not logging.getLogger("httpx").isEnabledFor(logging.INFO)

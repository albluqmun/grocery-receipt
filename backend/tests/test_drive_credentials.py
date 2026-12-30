"""Where the service account credentials come from: a variable, a file, or both."""

from unittest.mock import patch

import pytest

from app.core.config import settings
from app.services import google_drive

_CREDENTIALS = "app.services.google_drive.service_account.Credentials"


@pytest.fixture(autouse=True)
def _new_service(monkeypatch):
    monkeypatch.setattr(google_drive, "_service", None)
    with patch("app.services.google_drive.build"):
        yield


@pytest.mark.parametrize("path", ["", "/fake/credentials.json"])
def test_json_is_used_and_wins_over_the_file(monkeypatch, path):
    monkeypatch.setattr(settings, "google_drive_credentials_json", '{"client_email": "x"}')
    monkeypatch.setattr(settings, "google_drive_credentials_path", path)

    with (
        patch(f"{_CREDENTIALS}.from_service_account_info") as from_info,
        patch(f"{_CREDENTIALS}.from_service_account_file") as from_file,
    ):
        google_drive._get_service()

    from_info.assert_called_once_with({"client_email": "x"}, scopes=google_drive.SCOPES)
    from_file.assert_not_called()


def test_file_is_used_without_json(monkeypatch):
    monkeypatch.setattr(settings, "google_drive_credentials_json", "")
    monkeypatch.setattr(settings, "google_drive_credentials_path", "/fake/credentials.json")

    with patch(f"{_CREDENTIALS}.from_service_account_file") as from_file:
        google_drive._get_service()

    from_file.assert_called_once_with("/fake/credentials.json", scopes=google_drive.SCOPES)

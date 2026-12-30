from pydantic import model_validator
from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    database_url: str = "postgresql+asyncpg://grocery:grocery_dev@db:5432/grocery_receipt"
    database_url_test: str = ""

    @model_validator(mode="after")
    def _derive_test_url(self) -> "Settings":
        if not self.database_url_test:
            base = self.database_url.rstrip("/")
            self.database_url_test = base.rsplit("/", 1)[0] + "/grocery_receipt_test"
        return self

    debug: bool = False
    gemini_api_key: str = ""
    gemini_model: str = "gemini-3.1-flash-lite"
    google_drive_credentials_path: str = ""
    google_drive_credentials_json: str = ""
    google_drive_folder_id: str = ""
    gemini_batch_limit: int = 0
    gemini_timeout_seconds: int = 60
    api_key: str = ""
    docs_username: str = ""
    docs_password: str = ""
    cron_secret: str = ""
    healthcheck_sync_url: str = ""
    healthcheck_enrich_url: str = ""
    cors_origins: str = ""
    max_upload_bytes: int = 10 * 1024 * 1024

    # Values pasted into a hosting dashboard often carry a trailing space or newline.
    model_config = {"env_file": ".env", "extra": "ignore", "str_strip_whitespace": True}

    def __repr_args__(self):
        """Show no values: most are secrets and would end up in logs and tracebacks."""
        return []

    @property
    def drive_configured(self) -> bool:
        has_credentials = self.google_drive_credentials_json or self.google_drive_credentials_path
        return bool(has_credentials and self.google_drive_folder_id)


settings = Settings()

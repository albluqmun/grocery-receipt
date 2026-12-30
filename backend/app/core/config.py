from pydantic import Field, model_validator
from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    """Fields with repr=False hold secrets: they must not show up in logs or tracebacks."""

    database_url: str = Field(
        default="postgresql+asyncpg://grocery:grocery_dev@db:5432/grocery_receipt", repr=False
    )
    database_url_test: str = Field(default="", repr=False)

    @model_validator(mode="after")
    def _derive_test_url(self) -> "Settings":
        if not self.database_url_test:
            base = self.database_url.rstrip("/")
            self.database_url_test = base.rsplit("/", 1)[0] + "/grocery_receipt_test"
        return self

    debug: bool = False
    gemini_api_key: str = Field(default="", repr=False)
    gemini_model: str = "gemini-3.1-flash-lite"
    google_drive_credentials_path: str = ""
    google_drive_credentials_json: str = Field(default="", repr=False)
    google_drive_folder_id: str = ""
    gemini_batch_limit: int = 0
    gemini_timeout_seconds: int = 60
    api_key: str = Field(default="", repr=False)
    docs_username: str = ""
    docs_password: str = Field(default="", repr=False)
    cron_secret: str = Field(default="", repr=False)
    healthcheck_sync_url: str = Field(default="", repr=False)
    healthcheck_enrich_url: str = Field(default="", repr=False)
    cors_origins: str = ""
    max_upload_bytes: int = 10 * 1024 * 1024

    # Values pasted into a hosting dashboard often carry a trailing space or newline.
    model_config = {"env_file": ".env", "extra": "ignore", "str_strip_whitespace": True}

    @property
    def drive_configured(self) -> bool:
        has_credentials = self.google_drive_credentials_json or self.google_drive_credentials_path
        return bool(has_credentials and self.google_drive_folder_id)


settings = Settings()

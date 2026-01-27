"""Configuration management using Pydantic Settings."""

from functools import lru_cache
from pathlib import Path
from typing import List

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings loaded from environment variables."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    # OpenAI API Configuration
    openai_api_key: str = Field(..., description="OpenAI API key")
    openai_model: str = Field(default="gpt-4o", description="Vision-capable model")

    # TradingView Credentials
    tradingview_email: str = Field(..., description="TradingView login email")
    tradingview_password: str = Field(..., description="TradingView password")

    # MT5 Configuration
    mt5_account: int = Field(default=0, description="MT5 account number")
    mt5_password: str = Field(default="", description="MT5 password")
    mt5_server: str = Field(default="", description="MT5 server name")

    # Trading Parameters
    default_risk_percent: float = Field(default=1.0, ge=0.1, le=10.0)
    max_wait_iterations: int = Field(default=50, ge=1, le=1000)
    default_wait_minutes: int = Field(default=5, ge=1, le=60)

    # Browser Configuration
    headless: bool = Field(default=False, description="Run browser in headless mode")
    browser_timeout: int = Field(default=30000, description="Browser timeout in ms")
    browser_slow_mo: int = Field(default=0, description="Slow motion delay in ms")

    # Rate Limiting
    llm_requests_per_minute: int = Field(default=10, ge=1, le=60)
    tradingview_delay_ms: int = Field(default=2000, ge=500, le=10000)

    # Logging
    log_level: str = Field(default="INFO")

    # Paths (computed)
    @property
    def base_dir(self) -> Path:
        return Path(__file__).parent.parent

    @property
    def screenshots_dir(self) -> Path:
        return self.base_dir / "screenshots"

    @property
    def logs_dir(self) -> Path:
        return self.base_dir / "logs"

    @property
    def cookies_dir(self) -> Path:
        return self.base_dir / "cookies"

    @property
    def config_dir(self) -> Path:
        return self.base_dir / "config"

    def ensure_dirs(self) -> None:
        """Create necessary directories if they don't exist."""
        self.screenshots_dir.mkdir(parents=True, exist_ok=True)
        self.logs_dir.mkdir(parents=True, exist_ok=True)
        self.cookies_dir.mkdir(parents=True, exist_ok=True)


@lru_cache
def get_settings() -> Settings:
    """Get cached settings instance."""
    settings = Settings()
    settings.ensure_dirs()
    return settings

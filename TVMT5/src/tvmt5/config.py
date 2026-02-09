"""Configuration settings for TVMT5 application.

This module provides centralized configuration management using Pydantic Settings.
Settings are loaded from environment variables with optional .env file support.
"""

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings loaded from environment variables.

    Attributes:
        database_url: PostgreSQL connection string with asyncpg driver.
        openai_api_key: API key for OpenAI GPT-4 Vision.
        ea_api_key: API key for MT5 Expert Advisor authentication.
        default_risk_percent: Default risk percentage per trade.
        max_slippage_pips: Maximum allowed slippage in pips.
        upload_dir: Directory for storing uploaded screenshots.
    """

    model_config = SettingsConfigDict(env_file=".env")

    database_url: str
    openai_api_key: str
    ea_api_key: str
    default_risk_percent: float = 1.0
    max_slippage_pips: int = 3
    upload_dir: str = "uploads"
    telegram_bot_token: str = ""
    telegram_allowed_users: str = ""


@lru_cache()
def get_settings() -> Settings:
    """Get cached application settings instance.

    Returns:
        Settings: Cached Settings instance loaded from environment.
    """
    return Settings()

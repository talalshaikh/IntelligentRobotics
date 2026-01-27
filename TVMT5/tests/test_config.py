"""Tests for configuration settings module."""

import os

import pytest


def test_settings_loads_from_env(monkeypatch):
    """Test that Settings loads configuration from environment variables."""
    monkeypatch.setenv("DATABASE_URL", "postgresql+asyncpg://test:test@localhost/test")
    monkeypatch.setenv("OPENAI_API_KEY", "sk-test")
    monkeypatch.setenv("EA_API_KEY", "ea-test-key")

    # Reimport to pick up env vars
    from tvmt5.config import get_settings

    settings = get_settings()

    assert "test:test@localhost" in settings.database_url
    assert settings.openai_api_key == "sk-test"
    assert settings.ea_api_key == "ea-test-key"
    assert settings.default_risk_percent == 1.0

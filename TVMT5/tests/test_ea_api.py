"""Tests for the EA (Expert Advisor) API endpoints.

This module tests the EA API endpoints for trade execution and monitoring,
including pending trades retrieval, execution reporting, breakeven,
trade closure, and heartbeat functionality.
"""

import os
import uuid
from decimal import Decimal
from unittest.mock import AsyncMock, MagicMock, patch

import pytest
from fastapi.testclient import TestClient


# Set up environment variables before importing the app
@pytest.fixture(autouse=True)
def setup_env(monkeypatch):
    """Set up required environment variables for all tests."""
    monkeypatch.setenv("DATABASE_URL", "postgresql+asyncpg://test:test@localhost/testdb")
    monkeypatch.setenv("OPENAI_API_KEY", "sk-test-key")
    monkeypatch.setenv("EA_API_KEY", "test-ea-key")
    # Clear cached settings
    from tvmt5.config import get_settings
    get_settings.cache_clear()


class TestEAAuthentication:
    """Tests for EA API key authentication."""

    def test_missing_api_key_returns_422(self, setup_env) -> None:
        """Test that missing X-EA-API-Key header returns 422."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()
        mock_scalars = MagicMock()
        mock_scalars.all.return_value = []
        mock_session.scalars.return_value = mock_scalars

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app, raise_server_exceptions=False)
            response = client.get("/api/ea/pending")
            assert response.status_code == 422
        finally:
            app.dependency_overrides.clear()

    def test_invalid_api_key_returns_401(self, setup_env) -> None:
        """Test that invalid X-EA-API-Key returns 401."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()
        mock_scalars = MagicMock()
        mock_scalars.all.return_value = []
        mock_session.scalars.return_value = mock_scalars

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app, raise_server_exceptions=False)
            response = client.get(
                "/api/ea/pending",
                headers={"X-EA-API-Key": "wrong-key"},
            )
            assert response.status_code == 401
            assert response.json()["detail"] == "Invalid EA API key"
        finally:
            app.dependency_overrides.clear()


class TestEAPendingEndpoint:
    """Tests for GET /api/ea/pending endpoint."""

    def test_pending_returns_trades(self, setup_env) -> None:
        """Test that pending endpoint returns trades with correct statuses."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_trade = MagicMock()
        mock_trade.id = uuid.uuid4()
        mock_trade.instrument = "EURUSD"
        mock_trade.direction = "BUY"
        mock_trade.entry_price = Decimal("1.0900")
        mock_trade.stop_loss = Decimal("1.0850")
        mock_trade.take_profit = Decimal("1.0980")
        mock_trade.lot_size = Decimal("0.10")
        mock_trade.execution_mode = "immediate"
        mock_trade.status = "pending_execution"

        mock_session = AsyncMock()
        mock_scalars = MagicMock()
        mock_scalars.all.return_value = [mock_trade]
        mock_session.scalars.return_value = mock_scalars

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.get(
                "/api/ea/pending", headers={"X-EA-API-Key": "test-ea-key"}
            )

            assert response.status_code == 200
            data = response.json()
            assert len(data) == 1
            assert data[0]["instrument"] == "EURUSD"
            assert data[0]["direction"] == "BUY"
            assert data[0]["entry_price"] == 1.09
            assert data[0]["lot_size"] == 0.10
        finally:
            app.dependency_overrides.clear()

    def test_pending_returns_empty_list(self, setup_env) -> None:
        """Test that pending endpoint returns empty list when no trades."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()
        mock_scalars = MagicMock()
        mock_scalars.all.return_value = []
        mock_session.scalars.return_value = mock_scalars

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.get(
                "/api/ea/pending", headers={"X-EA-API-Key": "test-ea-key"}
            )

            assert response.status_code == 200
            assert response.json() == []
        finally:
            app.dependency_overrides.clear()


class TestEAExecutedEndpoint:
    """Tests for POST /api/ea/executed endpoint."""

    def test_executed_updates_trade(self, setup_env) -> None:
        """Test that executed endpoint updates trade status."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        trade_id = uuid.uuid4()
        mock_trade = MagicMock()
        mock_trade.id = trade_id
        mock_trade.status = "pending_execution"

        mock_session = AsyncMock()
        mock_session.get.return_value = mock_trade
        mock_session.commit = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/executed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "trade_id": str(trade_id),
                    "mt5_ticket": 12345678,
                    "executed_price": 1.0901,
                },
            )

            assert response.status_code == 200
            data = response.json()
            assert data["success"] is True
            assert data["message"] == "Trade marked as executed"
            assert mock_trade.status == "active"
            assert mock_trade.mt5_ticket == 12345678
        finally:
            app.dependency_overrides.clear()

    def test_executed_trade_not_found(self, setup_env) -> None:
        """Test that executed endpoint returns 404 for unknown trade."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()
        mock_session.get.return_value = None

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/executed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "trade_id": str(uuid.uuid4()),
                    "mt5_ticket": 12345678,
                    "executed_price": 1.0901,
                },
            )

            assert response.status_code == 404
            assert response.json()["detail"] == "Trade not found"
        finally:
            app.dependency_overrides.clear()

    def test_executed_invalid_uuid_returns_422(self, setup_env) -> None:
        """Test that executed endpoint returns 422 for invalid UUID format."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app, raise_server_exceptions=False)
            response = client.post(
                "/api/ea/executed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "trade_id": "not-a-valid-uuid",
                    "mt5_ticket": 12345678,
                    "executed_price": 1.0901,
                },
            )

            assert response.status_code == 422
            # Verify that validation error mentions the trade_id field
            error_detail = response.json()["detail"]
            assert any("trade_id" in str(err) for err in error_detail)
        finally:
            app.dependency_overrides.clear()


class TestEABreakevenEndpoint:
    """Tests for POST /api/ea/breakeven endpoint."""

    def test_breakeven_updates_trade(self, setup_env) -> None:
        """Test that breakeven endpoint updates trade status."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_trade = MagicMock()
        mock_trade.mt5_ticket = 12345678
        mock_trade.status = "active"

        mock_session = AsyncMock()
        mock_session.scalar.return_value = mock_trade
        mock_session.commit = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/breakeven",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={"mt5_ticket": 12345678},
            )

            assert response.status_code == 200
            data = response.json()
            assert data["success"] is True
            assert data["message"] == "Breakeven recorded"
            assert mock_trade.status == "breakeven"
        finally:
            app.dependency_overrides.clear()

    def test_breakeven_trade_not_found(self, setup_env) -> None:
        """Test that breakeven endpoint returns 404 for unknown ticket."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()
        mock_session.scalar.return_value = None

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/breakeven",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={"mt5_ticket": 99999999},
            )

            assert response.status_code == 404
            assert response.json()["detail"] == "Trade not found"
        finally:
            app.dependency_overrides.clear()


class TestEAClosedEndpoint:
    """Tests for POST /api/ea/closed endpoint."""

    def test_closed_tp_updates_trade(self, setup_env) -> None:
        """Test that closed endpoint with tp reason updates trade."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_trade = MagicMock()
        mock_trade.mt5_ticket = 12345678
        mock_trade.status = "active"

        mock_session = AsyncMock()
        mock_session.scalar.return_value = mock_trade
        mock_session.commit = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/closed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "mt5_ticket": 12345678,
                    "close_price": 1.0980,
                    "profit_loss": 150.50,
                    "close_reason": "tp",
                },
            )

            assert response.status_code == 200
            data = response.json()
            assert data["success"] is True
            assert data["message"] == "Trade closed recorded"
            assert mock_trade.status == "closed_tp"
            assert mock_trade.profit_loss == Decimal("150.50")
        finally:
            app.dependency_overrides.clear()

    def test_closed_sl_updates_trade(self, setup_env) -> None:
        """Test that closed endpoint with sl reason updates trade."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_trade = MagicMock()
        mock_trade.mt5_ticket = 12345678
        mock_trade.status = "active"

        mock_session = AsyncMock()
        mock_session.scalar.return_value = mock_trade
        mock_session.commit = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/closed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "mt5_ticket": 12345678,
                    "close_price": 1.0850,
                    "profit_loss": -50.25,
                    "close_reason": "sl",
                },
            )

            assert response.status_code == 200
            data = response.json()
            assert data["success"] is True
            assert mock_trade.status == "closed_sl"
            assert mock_trade.profit_loss == Decimal("-50.25")
        finally:
            app.dependency_overrides.clear()

    def test_closed_manual_updates_trade(self, setup_env) -> None:
        """Test that closed endpoint with manual reason updates trade."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_trade = MagicMock()
        mock_trade.mt5_ticket = 12345678
        mock_trade.status = "active"

        mock_session = AsyncMock()
        mock_session.scalar.return_value = mock_trade
        mock_session.commit = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/closed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "mt5_ticket": 12345678,
                    "close_price": 1.0920,
                    "profit_loss": 30.00,
                    "close_reason": "manual",
                },
            )

            assert response.status_code == 200
            data = response.json()
            assert data["success"] is True
            # Manual close defaults to closed_tp status
            assert mock_trade.status == "closed_tp"
        finally:
            app.dependency_overrides.clear()

    def test_closed_trade_not_found(self, setup_env) -> None:
        """Test that closed endpoint returns 404 for unknown ticket."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()
        mock_session.scalar.return_value = None

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/closed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "mt5_ticket": 99999999,
                    "close_price": 1.0920,
                    "profit_loss": 30.00,
                    "close_reason": "manual",
                },
            )

            assert response.status_code == 404
            assert response.json()["detail"] == "Trade not found"
        finally:
            app.dependency_overrides.clear()

    def test_closed_invalid_close_reason_returns_422(self, setup_env) -> None:
        """Test that closed endpoint returns 422 for invalid close_reason."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app, raise_server_exceptions=False)
            response = client.post(
                "/api/ea/closed",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "mt5_ticket": 12345678,
                    "close_price": 1.0920,
                    "profit_loss": 30.00,
                    "close_reason": "invalid_reason",
                },
            )

            assert response.status_code == 422
            # Verify that validation error mentions the close_reason field
            error_detail = response.json()["detail"]
            assert any("close_reason" in str(err) for err in error_detail)
        finally:
            app.dependency_overrides.clear()


class TestEAHeartbeatEndpoint:
    """Tests for POST /api/ea/heartbeat endpoint."""

    def test_heartbeat_creates_account_info(self, setup_env) -> None:
        """Test that heartbeat creates account info if not exists."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_session = AsyncMock()
        mock_session.get.return_value = None
        mock_session.add = MagicMock()
        mock_session.commit = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/heartbeat",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "balance": 10000.00,
                    "equity": 10150.50,
                    "margin": 500.00,
                    "free_margin": 9650.50,
                },
            )

            assert response.status_code == 200
            data = response.json()
            assert data["success"] is True
            assert data["message"] == "Heartbeat received"
            mock_session.add.assert_called_once()
        finally:
            app.dependency_overrides.clear()

    def test_heartbeat_updates_existing_account(self, setup_env) -> None:
        """Test that heartbeat updates existing account info."""
        from tvmt5.main import app
        from tvmt5.database import get_db

        mock_account = MagicMock()
        mock_account.id = 1
        mock_account.balance = Decimal("9000.00")

        mock_session = AsyncMock()
        mock_session.get.return_value = mock_account
        mock_session.commit = AsyncMock()

        async def mock_get_db():
            yield mock_session

        app.dependency_overrides[get_db] = mock_get_db

        try:
            client = TestClient(app)
            response = client.post(
                "/api/ea/heartbeat",
                headers={"X-EA-API-Key": "test-ea-key"},
                json={
                    "balance": 10000.00,
                    "equity": 10150.50,
                    "margin": 500.00,
                    "free_margin": 9650.50,
                },
            )

            assert response.status_code == 200
            data = response.json()
            assert data["success"] is True
            assert mock_account.balance == Decimal("10000.00")
            assert mock_account.equity == Decimal("10150.50")
        finally:
            app.dependency_overrides.clear()


class TestEARouterRegistration:
    """Tests for EA router registration."""

    def test_ea_routes_registered(self, setup_env) -> None:
        """Test that EA API routes are registered in the application."""
        from tvmt5.main import app
        routes = [route.path for route in app.routes]
        assert "/api/ea/pending" in routes
        assert "/api/ea/executed" in routes
        assert "/api/ea/breakeven" in routes
        assert "/api/ea/closed" in routes
        assert "/api/ea/heartbeat" in routes

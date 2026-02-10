"""Tests for Pydantic schemas for API request/response validation.

This module contains tests for all Pydantic schemas used in the TVMT5 API,
including trade creation, confirmation, and response models.
"""

import uuid
from datetime import datetime
from decimal import Decimal

import pytest

from tvmt5.schemas import (
    AccountResponse,
    ParsedTradeResponse,
    SettingsRequest,
    SettingsResponse,
    TradeBase,
    TradeConfirm,
    TradeCreate,
    TradeResponse,
    UploadResponse,
)


class TestTradeBase:
    """Tests for TradeBase schema."""

    def test_trade_base_valid_data(self) -> None:
        """Test TradeBase with valid data."""
        trade = TradeBase(
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            lot_size=Decimal("0.10"),
        )
        assert trade.instrument == "EURUSD"
        assert trade.direction == "BUY"
        assert trade.entry_price == Decimal("1.0900")
        assert trade.stop_loss == Decimal("1.0850")
        assert trade.take_profit == Decimal("1.0980")
        assert trade.lot_size == Decimal("0.10")

    def test_trade_base_decimal_precision(self) -> None:
        """Test that Decimal precision is preserved."""
        trade = TradeBase(
            instrument="XAUUSD",
            direction="SELL",
            entry_price=Decimal("2045.12345678"),
            stop_loss=Decimal("2050.50"),
            take_profit=Decimal("2035.25"),
            lot_size=Decimal("0.01"),
        )
        assert trade.entry_price == Decimal("2045.12345678")


class TestTradeCreate:
    """Tests for TradeCreate schema."""

    def test_trade_create_schema(self) -> None:
        """Test TradeCreate with all required fields."""
        trade = TradeCreate(
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            lot_size=Decimal("0.10"),
        )
        assert trade.instrument == "EURUSD"
        assert trade.direction == "BUY"

    def test_trade_create_with_optional_fields(self) -> None:
        """Test TradeCreate with optional fields."""
        trade = TradeCreate(
            instrument="GBPUSD",
            direction="SELL",
            entry_price=Decimal("1.2650"),
            stop_loss=Decimal("1.2700"),
            take_profit=Decimal("1.2550"),
            lot_size=Decimal("0.05"),
            execution_mode="wait_for_price",
            screenshot_url="https://example.com/screenshot.png",
            parsed_data={"confidence": "high", "raw_text": "BUY GBPUSD"},
        )
        assert trade.execution_mode == "wait_for_price"
        assert trade.screenshot_url == "https://example.com/screenshot.png"
        assert trade.parsed_data == {"confidence": "high", "raw_text": "BUY GBPUSD"}

    def test_trade_create_default_execution_mode(self) -> None:
        """Test that default execution mode is 'immediate'."""
        trade = TradeCreate(
            instrument="USDJPY",
            direction="BUY",
            entry_price=Decimal("150.00"),
            stop_loss=Decimal("149.50"),
            take_profit=Decimal("151.00"),
            lot_size=Decimal("0.10"),
        )
        assert trade.execution_mode == "immediate"

    def test_trade_create_optional_fields_none_by_default(self) -> None:
        """Test that optional fields are None by default."""
        trade = TradeCreate(
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            lot_size=Decimal("0.10"),
        )
        assert trade.screenshot_url is None
        assert trade.parsed_data is None


class TestTradeConfirm:
    """Tests for TradeConfirm schema."""

    def test_trade_confirm_schema(self) -> None:
        """Test TradeConfirm with lot_size and execution_mode."""
        confirm = TradeConfirm(
            lot_size=Decimal("0.15"),
            execution_mode="immediate",
        )
        assert confirm.lot_size == Decimal("0.15")
        assert confirm.execution_mode == "immediate"

    def test_trade_confirm_default_values(self) -> None:
        """Test TradeConfirm default values."""
        confirm = TradeConfirm()
        assert confirm.lot_size is None
        assert confirm.execution_mode == "immediate"

    def test_trade_confirm_with_wait_for_price(self) -> None:
        """Test TradeConfirm with wait_for_price execution mode."""
        confirm = TradeConfirm(
            lot_size=Decimal("0.25"),
            execution_mode="wait_for_price",
        )
        assert confirm.execution_mode == "wait_for_price"


class TestTradeResponse:
    """Tests for TradeResponse schema."""

    def test_trade_response_full_data(self) -> None:
        """Test TradeResponse with all fields."""
        trade_id = uuid.uuid4()
        now = datetime.utcnow()
        response = TradeResponse(
            id=trade_id,
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            lot_size=Decimal("0.10"),
            status="active",
            execution_mode="immediate",
            mt5_ticket=12345678,
            created_at=now,
            executed_at=now,
            closed_at=None,
            profit_loss=None,
            screenshot_url="/uploads/abc123.png",
            parsed_data={"confidence": "high", "raw_text": "BUY EURUSD"},
        )
        assert response.id == trade_id
        assert response.status == "active"
        assert response.mt5_ticket == 12345678
        assert response.created_at == now
        assert response.screenshot_url == "/uploads/abc123.png"
        assert response.parsed_data == {"confidence": "high", "raw_text": "BUY EURUSD"}

    def test_trade_response_minimal_data(self) -> None:
        """Test TradeResponse with only required fields."""
        trade_id = uuid.uuid4()
        now = datetime.utcnow()
        response = TradeResponse(
            id=trade_id,
            instrument="GBPUSD",
            direction="SELL",
            entry_price=Decimal("1.2650"),
            stop_loss=Decimal("1.2700"),
            take_profit=Decimal("1.2550"),
            lot_size=Decimal("0.05"),
            status="pending_confirmation",
            execution_mode="immediate",
            created_at=now,
        )
        assert response.mt5_ticket is None
        assert response.executed_at is None
        assert response.closed_at is None
        assert response.profit_loss is None
        assert response.screenshot_url is None
        assert response.parsed_data is None

    def test_trade_response_screenshot_and_parsed_data(self) -> None:
        """Test TradeResponse screenshot_url and parsed_data fields."""
        trade_id = uuid.uuid4()
        now = datetime.utcnow()
        parsed = {"instrument": "XAUUSD", "direction": "SELL", "confidence": "medium"}
        response = TradeResponse(
            id=trade_id,
            instrument="XAUUSD",
            direction="SELL",
            entry_price=Decimal("2045.00"),
            stop_loss=Decimal("2050.00"),
            take_profit=Decimal("2035.00"),
            lot_size=Decimal("0.20"),
            status="active",
            execution_mode="wait_for_price",
            created_at=now,
            screenshot_url="/uploads/screenshot-uuid.png",
            parsed_data=parsed,
        )
        assert response.screenshot_url == "/uploads/screenshot-uuid.png"
        assert response.parsed_data == parsed
        assert response.parsed_data["confidence"] == "medium"

    def test_trade_response_closed_trade(self) -> None:
        """Test TradeResponse for a closed trade with profit/loss."""
        trade_id = uuid.uuid4()
        created = datetime(2024, 1, 1, 10, 0, 0)
        executed = datetime(2024, 1, 1, 10, 5, 0)
        closed = datetime(2024, 1, 1, 14, 30, 0)
        response = TradeResponse(
            id=trade_id,
            instrument="XAUUSD",
            direction="BUY",
            entry_price=Decimal("2045.00"),
            stop_loss=Decimal("2040.00"),
            take_profit=Decimal("2055.00"),
            lot_size=Decimal("0.50"),
            status="closed_tp",
            execution_mode="immediate",
            mt5_ticket=87654321,
            created_at=created,
            executed_at=executed,
            closed_at=closed,
            profit_loss=Decimal("500.00"),
        )
        assert response.status == "closed_tp"
        assert response.profit_loss == Decimal("500.00")
        assert response.closed_at == closed


class TestParsedTradeResponse:
    """Tests for ParsedTradeResponse schema."""

    def test_parsed_trade_response(self) -> None:
        """Test ParsedTradeResponse with all fields."""
        parsed = ParsedTradeResponse(
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            sl_pips=50,
            tp_pips=80,
            risk_reward=1.6,
            suggested_lot_size=Decimal("0.10"),
            confidence="high",
        )
        assert parsed.instrument == "EURUSD"
        assert parsed.sl_pips == 50
        assert parsed.tp_pips == 80
        assert parsed.risk_reward == 1.6
        assert parsed.confidence == "high"

    def test_parsed_trade_response_low_confidence(self) -> None:
        """Test ParsedTradeResponse with low confidence."""
        parsed = ParsedTradeResponse(
            instrument="USDJPY",
            direction="SELL",
            entry_price=Decimal("150.00"),
            stop_loss=Decimal("150.50"),
            take_profit=Decimal("149.00"),
            sl_pips=50,
            tp_pips=100,
            risk_reward=2.0,
            suggested_lot_size=Decimal("0.05"),
            confidence="low",
        )
        assert parsed.confidence == "low"

    def test_parsed_trade_response_with_execution_suggestion(self) -> None:
        """Test ParsedTradeResponse includes execution mode suggestion fields."""
        parsed = ParsedTradeResponse(
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            sl_pips=50,
            tp_pips=80,
            risk_reward=1.6,
            suggested_lot_size=Decimal("0.10"),
            confidence="high",
            suggested_execution_mode="immediate",
            execution_mode_reason="Entry is 2 pips from market",
            current_price=Decimal("1.0902"),
        )
        assert parsed.suggested_execution_mode == "immediate"
        assert parsed.execution_mode_reason == "Entry is 2 pips from market"
        assert parsed.current_price == Decimal("1.0902")

    def test_parsed_trade_response_suggestion_fields_optional(self) -> None:
        """Test that execution suggestion fields default to None."""
        parsed = ParsedTradeResponse(
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            sl_pips=50,
            tp_pips=80,
            risk_reward=1.6,
            suggested_lot_size=Decimal("0.10"),
            confidence="high",
        )
        assert parsed.suggested_execution_mode is None
        assert parsed.execution_mode_reason is None
        assert parsed.current_price is None


class TestUploadResponse:
    """Tests for UploadResponse schema."""

    def test_upload_response(self) -> None:
        """Test UploadResponse with parsed trade data."""
        trade_id = uuid.uuid4()
        parsed = ParsedTradeResponse(
            instrument="EURUSD",
            direction="BUY",
            entry_price=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            take_profit=Decimal("1.0980"),
            sl_pips=50,
            tp_pips=80,
            risk_reward=1.6,
            suggested_lot_size=Decimal("0.10"),
            confidence="high",
        )
        response = UploadResponse(
            trade_id=trade_id,
            parsed=parsed,
            message="Trade parsed successfully",
        )
        assert response.trade_id == trade_id
        assert response.parsed.instrument == "EURUSD"
        assert response.message == "Trade parsed successfully"


class TestAccountResponse:
    """Tests for AccountResponse schema."""

    def test_account_response_online(self) -> None:
        """Test AccountResponse when account is online."""
        now = datetime.utcnow()
        account = AccountResponse(
            balance=Decimal("10000.00"),
            equity=Decimal("10500.00"),
            margin=Decimal("500.00"),
            free_margin=Decimal("10000.00"),
            is_online=True,
            last_heartbeat=now,
        )
        assert account.balance == Decimal("10000.00")
        assert account.equity == Decimal("10500.00")
        assert account.is_online is True
        assert account.last_heartbeat == now

    def test_account_response_offline(self) -> None:
        """Test AccountResponse when account is offline."""
        account = AccountResponse(
            balance=Decimal("5000.00"),
            equity=Decimal("5000.00"),
            margin=Decimal("0.00"),
            free_margin=Decimal("5000.00"),
            is_online=False,
            last_heartbeat=None,
        )
        assert account.is_online is False
        assert account.last_heartbeat is None


class TestSettingsSchemas:
    """Tests for Settings request and response schemas."""

    def test_settings_request_partial_update(self) -> None:
        """Test SettingsRequest with partial data."""
        settings = SettingsRequest(risk_percent=Decimal("2.0"))
        assert settings.risk_percent == Decimal("2.0")
        assert settings.default_lot is None

    def test_settings_request_full_update(self) -> None:
        """Test SettingsRequest with all fields."""
        settings = SettingsRequest(
            risk_percent=Decimal("1.5"),
            default_lot=Decimal("0.10"),
        )
        assert settings.risk_percent == Decimal("1.5")
        assert settings.default_lot == Decimal("0.10")

    def test_settings_response(self) -> None:
        """Test SettingsResponse with all fields."""
        settings = SettingsResponse(
            risk_percent=Decimal("1.0"),
            default_lot=Decimal("0.05"),
            breakeven_enabled=True,
            breakeven_rr=Decimal("1.0"),
            auto_detect_pips=5,
        )
        assert settings.risk_percent == Decimal("1.0")
        assert settings.default_lot == Decimal("0.05")

    def test_settings_response_no_default_lot(self) -> None:
        """Test SettingsResponse without default lot."""
        settings = SettingsResponse(
            risk_percent=Decimal("2.5"),
            breakeven_enabled=True,
            breakeven_rr=Decimal("1.0"),
            auto_detect_pips=5,
        )
        assert settings.risk_percent == Decimal("2.5")
        assert settings.default_lot is None

    def test_settings_request_breakeven_fields(self) -> None:
        """Test SettingsRequest with breakeven fields."""
        settings = SettingsRequest(
            breakeven_enabled=False,
            breakeven_rr=Decimal("1.5"),
            auto_detect_pips=10,
        )
        assert settings.breakeven_enabled is False
        assert settings.breakeven_rr == Decimal("1.5")
        assert settings.auto_detect_pips == 10

    def test_settings_response_all_fields(self) -> None:
        """Test SettingsResponse with all fields including breakeven."""
        settings = SettingsResponse(
            risk_percent=Decimal("1.0"),
            default_lot=Decimal("0.10"),
            breakeven_enabled=True,
            breakeven_rr=Decimal("1.0"),
            auto_detect_pips=5,
        )
        assert settings.breakeven_enabled is True
        assert settings.breakeven_rr == Decimal("1.0")
        assert settings.auto_detect_pips == 5


class TestSchemaFromORM:
    """Tests for from_attributes (ORM mode) compatibility."""

    def test_trade_response_from_dict(self) -> None:
        """Test TradeResponse can be created from dict-like data."""
        trade_id = uuid.uuid4()
        now = datetime.utcnow()
        data = {
            "id": trade_id,
            "instrument": "EURUSD",
            "direction": "BUY",
            "entry_price": Decimal("1.0900"),
            "stop_loss": Decimal("1.0850"),
            "take_profit": Decimal("1.0980"),
            "lot_size": Decimal("0.10"),
            "status": "active",
            "execution_mode": "immediate",
            "mt5_ticket": None,
            "created_at": now,
            "executed_at": None,
            "closed_at": None,
            "profit_loss": None,
            "screenshot_url": "/uploads/test-uuid.png",
            "parsed_data": {"raw": "data"},
        }
        response = TradeResponse(**data)
        assert response.id == trade_id
        assert response.instrument == "EURUSD"
        assert response.screenshot_url == "/uploads/test-uuid.png"
        assert response.parsed_data == {"raw": "data"}

"""Tests for SQLAlchemy database models."""

import pytest


def test_trade_status_enum():
    """Test TradeStatus enum has correct values."""
    from tvmt5.models import TradeStatus

    assert TradeStatus.PENDING_CONFIRMATION.value == "pending_confirmation"
    assert TradeStatus.PENDING_EXECUTION.value == "pending_execution"
    assert TradeStatus.WAITING_PRICE.value == "waiting_price"
    assert TradeStatus.ACTIVE.value == "active"
    assert TradeStatus.BREAKEVEN.value == "breakeven"
    assert TradeStatus.CLOSED_TP.value == "closed_tp"
    assert TradeStatus.CLOSED_SL.value == "closed_sl"
    assert TradeStatus.CANCELLED.value == "cancelled"
    assert TradeStatus.FAILED.value == "failed"


def test_execution_mode_enum():
    """Test ExecutionMode enum has correct values."""
    from tvmt5.models import ExecutionMode

    assert ExecutionMode.IMMEDIATE.value == "immediate"
    assert ExecutionMode.WAIT_FOR_PRICE.value == "wait_for_price"


def test_direction_enum():
    """Test Direction enum has correct values."""
    from tvmt5.models import Direction

    assert Direction.BUY.value == "buy"
    assert Direction.SELL.value == "sell"


def test_trade_model_has_required_fields():
    """Verify the Trade model class has expected columns."""
    from tvmt5.models import Trade

    columns = [c.name for c in Trade.__table__.columns]

    assert "id" in columns
    assert "user_id" in columns
    assert "instrument" in columns
    assert "direction" in columns
    assert "entry_price" in columns
    assert "stop_loss" in columns
    assert "take_profit" in columns
    assert "lot_size" in columns
    assert "execution_mode" in columns
    assert "status" in columns
    assert "mt5_ticket" in columns
    assert "screenshot_url" in columns
    assert "parsed_data" in columns
    assert "created_at" in columns
    assert "executed_at" in columns
    assert "closed_at" in columns
    assert "profit_loss" in columns


def test_user_model_has_required_fields():
    """Verify the User model class has expected columns."""
    from tvmt5.models import User

    columns = [c.name for c in User.__table__.columns]

    assert "id" in columns
    assert "email" in columns
    assert "whatsapp_number" in columns
    assert "mt5_account_id" in columns
    assert "risk_percent" in columns
    assert "default_lot" in columns
    assert "created_at" in columns


def test_notification_model_has_required_fields():
    """Verify the Notification model class has expected columns."""
    from tvmt5.models import Notification

    columns = [c.name for c in Notification.__table__.columns]

    assert "id" in columns
    assert "trade_id" in columns
    assert "channel" in columns
    assert "event" in columns
    assert "message" in columns
    assert "sent_at" in columns


def test_account_info_model_has_required_fields():
    """Verify the AccountInfo model class has expected columns."""
    from tvmt5.models import AccountInfo

    columns = [c.name for c in AccountInfo.__table__.columns]

    assert "id" in columns
    assert "balance" in columns
    assert "equity" in columns
    assert "margin" in columns
    assert "free_margin" in columns
    assert "last_heartbeat" in columns


def test_user_has_trades_relationship():
    """Verify User model has trades relationship."""
    from tvmt5.models import User

    assert hasattr(User, "trades")


def test_trade_has_relationships():
    """Verify Trade model has user and notifications relationships."""
    from tvmt5.models import Trade

    assert hasattr(Trade, "user")
    assert hasattr(Trade, "notifications")


def test_notification_has_trade_relationship():
    """Verify Notification model has trade relationship."""
    from tvmt5.models import Notification

    assert hasattr(Notification, "trade")

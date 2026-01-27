"""SQLAlchemy ORM models for TVMT5 application.

This module defines the database models for users, trades, notifications,
and account information used by the TradingView to MT5 bridge.
"""

import enum
import uuid
from datetime import datetime
from decimal import Decimal
from typing import Optional

from sqlalchemy import BigInteger, ForeignKey, Numeric, String, Text
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from tvmt5.database import Base


class TradeStatus(enum.Enum):
    """Status of a trade throughout its lifecycle.

    Attributes:
        PENDING_CONFIRMATION: Trade parsed, awaiting user confirmation.
        PENDING_EXECUTION: Trade confirmed, waiting to be sent to MT5.
        WAITING_PRICE: Trade waiting for price to reach entry level.
        ACTIVE: Trade is open in MT5.
        BREAKEVEN: Stop loss moved to entry price.
        CLOSED_TP: Trade closed by take profit.
        CLOSED_SL: Trade closed by stop loss.
        CANCELLED: Trade cancelled by user.
        FAILED: Trade execution failed.
    """

    PENDING_CONFIRMATION = "pending_confirmation"
    PENDING_EXECUTION = "pending_execution"
    WAITING_PRICE = "waiting_price"
    ACTIVE = "active"
    BREAKEVEN = "breakeven"
    CLOSED_TP = "closed_tp"
    CLOSED_SL = "closed_sl"
    CANCELLED = "cancelled"
    FAILED = "failed"


class ExecutionMode(enum.Enum):
    """How the trade should be executed.

    Attributes:
        IMMEDIATE: Execute trade immediately at market price.
        WAIT_FOR_PRICE: Wait for price to reach entry level.
    """

    IMMEDIATE = "immediate"
    WAIT_FOR_PRICE = "wait_for_price"


class Direction(enum.Enum):
    """Trade direction.

    Attributes:
        BUY: Long position.
        SELL: Short position.
    """

    BUY = "buy"
    SELL = "sell"


class User(Base):
    """User model representing a trader using the system.

    Attributes:
        id: Unique user identifier (UUID).
        email: Optional email address for notifications.
        whatsapp_number: Optional WhatsApp number for notifications.
        mt5_account_id: Optional MT5 account identifier.
        risk_percent: Risk percentage per trade (default 1.0).
        default_lot: Default lot size if not calculated from risk.
        created_at: Timestamp when user was created.
        trades: Relationship to user's trades.
    """

    __tablename__ = "users"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    email: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    whatsapp_number: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    mt5_account_id: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    risk_percent: Mapped[Decimal] = mapped_column(
        Numeric(5, 2), default=Decimal("1.0")
    )
    default_lot: Mapped[Optional[Decimal]] = mapped_column(
        Numeric(10, 2), nullable=True
    )
    created_at: Mapped[datetime] = mapped_column(default=datetime.utcnow)

    trades: Mapped[list["Trade"]] = relationship("Trade", back_populates="user")


class Trade(Base):
    """Trade model representing a trade parsed from a TradingView screenshot.

    Attributes:
        id: Unique trade identifier (UUID).
        user_id: Foreign key to the user who owns this trade.
        instrument: Trading instrument symbol (e.g., "EURUSD").
        direction: Trade direction (BUY/SELL).
        entry_price: Price at which to enter the trade.
        stop_loss: Stop loss price level.
        take_profit: Take profit price level.
        lot_size: Position size in lots.
        execution_mode: How the trade should be executed.
        status: Current status of the trade.
        mt5_ticket: MT5 order ticket number when executed.
        screenshot_url: URL to the original screenshot.
        parsed_data: Raw parsed data from GPT-4 Vision as JSONB.
        created_at: Timestamp when trade was created.
        executed_at: Timestamp when trade was executed in MT5.
        closed_at: Timestamp when trade was closed.
        profit_loss: Final profit or loss when trade is closed.
        user: Relationship to the owning user.
        notifications: Relationship to trade notifications.
    """

    __tablename__ = "trades"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    user_id: Mapped[Optional[uuid.UUID]] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id"), nullable=True
    )
    instrument: Mapped[str] = mapped_column(String(20), nullable=False)
    direction: Mapped[str] = mapped_column(String(10), nullable=False)
    entry_price: Mapped[Decimal] = mapped_column(Numeric(20, 8), nullable=False)
    stop_loss: Mapped[Decimal] = mapped_column(Numeric(20, 8), nullable=False)
    take_profit: Mapped[Decimal] = mapped_column(Numeric(20, 8), nullable=False)
    lot_size: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    execution_mode: Mapped[str] = mapped_column(
        String(20), default=ExecutionMode.IMMEDIATE.value
    )
    status: Mapped[str] = mapped_column(
        String(30), default=TradeStatus.PENDING_CONFIRMATION.value
    )
    mt5_ticket: Mapped[Optional[int]] = mapped_column(BigInteger, nullable=True)
    screenshot_url: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    parsed_data: Mapped[Optional[dict]] = mapped_column(JSONB, nullable=True)
    created_at: Mapped[datetime] = mapped_column(default=datetime.utcnow)
    executed_at: Mapped[Optional[datetime]] = mapped_column(nullable=True)
    closed_at: Mapped[Optional[datetime]] = mapped_column(nullable=True)
    profit_loss: Mapped[Optional[Decimal]] = mapped_column(
        Numeric(20, 2), nullable=True
    )

    user: Mapped[Optional["User"]] = relationship("User", back_populates="trades")
    notifications: Mapped[list["Notification"]] = relationship(
        "Notification", back_populates="trade"
    )


class Notification(Base):
    """Notification model for trade event notifications.

    Attributes:
        id: Unique notification identifier (UUID).
        trade_id: Foreign key to the related trade.
        channel: Notification channel (e.g., "whatsapp", "web").
        event: Event type (e.g., "executed", "breakeven", "closed").
        message: Optional notification message content.
        sent_at: Timestamp when notification was sent.
        trade: Relationship to the related trade.
    """

    __tablename__ = "notifications"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    trade_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("trades.id"), nullable=False
    )
    channel: Mapped[str] = mapped_column(String(50), nullable=False)
    event: Mapped[str] = mapped_column(String(50), nullable=False)
    message: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    sent_at: Mapped[datetime] = mapped_column(default=datetime.utcnow)

    trade: Mapped["Trade"] = relationship("Trade", back_populates="notifications")


class AccountInfo(Base):
    """Account information model for MT5 account status.

    This is a singleton-style table that stores the current MT5 account
    balance and margin information, updated by heartbeat from the EA.

    Attributes:
        id: Fixed identifier (always 1 for singleton).
        balance: Account balance.
        equity: Account equity.
        margin: Used margin.
        free_margin: Available margin.
        last_heartbeat: Last heartbeat timestamp from EA.
    """

    __tablename__ = "account_info"

    id: Mapped[int] = mapped_column(primary_key=True, default=1)
    balance: Mapped[Decimal] = mapped_column(Numeric(20, 2), nullable=False)
    equity: Mapped[Decimal] = mapped_column(Numeric(20, 2), nullable=False)
    margin: Mapped[Decimal] = mapped_column(Numeric(20, 2), nullable=False)
    free_margin: Mapped[Decimal] = mapped_column(Numeric(20, 2), nullable=False)
    last_heartbeat: Mapped[datetime] = mapped_column(default=datetime.utcnow)

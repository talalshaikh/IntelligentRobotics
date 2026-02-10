"""Pydantic schemas for API request/response validation.

This module defines all Pydantic models used for validating API requests
and responses in the TVMT5 application. These schemas ensure type safety
and data validation for trade operations, account information, and settings.
"""

import uuid
from datetime import datetime
from decimal import Decimal
from typing import Optional

from pydantic import BaseModel, ConfigDict


class TradeBase(BaseModel):
    """Base schema for trade data shared across create and response models.

    Attributes:
        instrument: Trading instrument symbol (e.g., "EURUSD", "XAUUSD").
        direction: Trade direction ("BUY" or "SELL").
        entry_price: Price at which to enter the trade.
        stop_loss: Stop loss price level.
        take_profit: Take profit price level.
        lot_size: Position size in lots.
    """

    instrument: str
    direction: str
    entry_price: Decimal
    stop_loss: Decimal
    take_profit: Decimal
    lot_size: Decimal


class TradeCreate(TradeBase):
    """Schema for creating a new trade from parsed screenshot data.

    Extends TradeBase with additional fields for trade creation,
    including execution mode and optional screenshot/parsing metadata.

    Attributes:
        execution_mode: How to execute the trade ("immediate" or "wait_for_price").
        screenshot_url: URL to the original TradingView screenshot.
        parsed_data: Raw parsed data from GPT-4 Vision as dict.
    """

    execution_mode: str = "immediate"
    screenshot_url: Optional[str] = None
    parsed_data: Optional[dict] = None


class TradeConfirm(BaseModel):
    """Schema for confirming a trade with optional modifications.

    Used when a user confirms a parsed trade, optionally overriding
    the lot size or execution mode.

    Attributes:
        lot_size: Override lot size (None to use parsed/calculated value).
        execution_mode: How to execute the trade ("immediate" or "wait_for_price").
    """

    lot_size: Optional[Decimal] = None
    execution_mode: str = "immediate"


class TradeResponse(TradeBase):
    """Schema for trade data in API responses.

    Includes all trade information including status, timestamps,
    and MT5 execution details. Configured for ORM compatibility.

    Attributes:
        id: Unique trade identifier.
        status: Current trade status (e.g., "active", "closed_tp").
        execution_mode: How the trade was/will be executed.
        mt5_ticket: MT5 order ticket number when executed.
        created_at: Timestamp when trade was created.
        executed_at: Timestamp when trade was executed in MT5.
        closed_at: Timestamp when trade was closed.
        profit_loss: Final profit or loss when trade is closed.
        screenshot_url: URL to the original TradingView screenshot.
        parsed_data: Raw parsed data from GPT-4 Vision as dict.
    """

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    status: str
    execution_mode: str
    mt5_ticket: Optional[int] = None
    created_at: datetime
    executed_at: Optional[datetime] = None
    closed_at: Optional[datetime] = None
    profit_loss: Optional[Decimal] = None
    screenshot_url: Optional[str] = None
    parsed_data: Optional[dict] = None


class ParsedTradeResponse(BaseModel):
    """Schema for parsed trade data from GPT-4 Vision analysis.

    Contains extracted trade parameters plus calculated risk metrics.

    Attributes:
        instrument: Detected trading instrument symbol.
        direction: Detected trade direction ("BUY" or "SELL").
        entry_price: Detected entry price.
        stop_loss: Detected stop loss price.
        take_profit: Detected take profit price.
        sl_pips: Calculated stop loss distance in pips.
        tp_pips: Calculated take profit distance in pips.
        risk_reward: Calculated risk/reward ratio.
        suggested_lot_size: Calculated lot size based on risk settings.
        confidence: Parsing confidence level ("high", "medium", "low").
    """

    instrument: str
    direction: str
    entry_price: Decimal
    stop_loss: Decimal
    take_profit: Decimal
    sl_pips: int
    tp_pips: int
    risk_reward: float
    suggested_lot_size: Decimal
    confidence: str
    suggested_execution_mode: Optional[str] = None
    execution_mode_reason: Optional[str] = None
    current_price: Optional[Decimal] = None


class UploadResponse(BaseModel):
    """Schema for screenshot upload response.

    Returned after successfully uploading and parsing a TradingView screenshot.

    Attributes:
        trade_id: UUID of the created trade in pending_confirmation status.
        parsed: Parsed trade data with calculated metrics.
        message: Human-readable status message.
    """

    trade_id: uuid.UUID
    parsed: ParsedTradeResponse
    message: str


class AccountResponse(BaseModel):
    """Schema for MT5 account information response.

    Contains current account balance, margin, and connection status.

    Attributes:
        balance: Account balance.
        equity: Account equity (balance + unrealized P/L).
        margin: Currently used margin.
        free_margin: Available margin for new trades.
        is_online: Whether the MT5 connection is active.
        last_heartbeat: Last heartbeat timestamp from MT5 EA.
    """

    balance: Decimal
    equity: Decimal
    margin: Decimal
    free_margin: Decimal
    is_online: bool
    last_heartbeat: Optional[datetime] = None


class SettingsRequest(BaseModel):
    """Schema for updating user settings.

    All fields are optional to support partial updates.
    """

    risk_percent: Optional[Decimal] = None
    default_lot: Optional[Decimal] = None
    breakeven_enabled: Optional[bool] = None
    breakeven_rr: Optional[Decimal] = None
    auto_detect_pips: Optional[int] = None


class SettingsResponse(BaseModel):
    """Schema for user settings response."""

    risk_percent: Decimal
    default_lot: Optional[Decimal] = None
    breakeven_enabled: bool
    breakeven_rr: Decimal
    auto_detect_pips: int

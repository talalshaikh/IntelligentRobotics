"""EA (Expert Advisor) API endpoints for MT5 trade execution.

This module provides REST API endpoints that the MT5 Expert Advisor polls
to get pending trades, report execution status, breakeven triggers,
trade closures, and account heartbeat information.
"""

from datetime import datetime
from decimal import Decimal
from typing import List, Literal
from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException
from pydantic import BaseModel
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from tvmt5.config import get_settings
from tvmt5.database import get_db
from tvmt5.models import AccountInfo, Trade, TradeStatus

router = APIRouter(prefix="/api/ea", tags=["ea"])


# Schemas for EA API
class EAPendingTrade(BaseModel):
    """Trade pending execution to be picked up by the EA.

    Attributes:
        id: Unique trade identifier as string.
        instrument: Trading instrument symbol (e.g., "EURUSD").
        direction: Trade direction ("BUY" or "SELL").
        entry_price: Entry price for the trade.
        stop_loss: Stop loss price level.
        take_profit: Take profit price level.
        lot_size: Position size in lots.
        execution_mode: How to execute ("immediate" or "wait_for_price").
    """

    id: str
    instrument: str
    direction: str
    entry_price: float
    stop_loss: float
    take_profit: float
    lot_size: float
    execution_mode: str


class EAExecutedRequest(BaseModel):
    """Request from EA when a trade has been executed.

    Attributes:
        trade_id: UUID of the trade that was executed.
        mt5_ticket: MT5 order ticket number.
        executed_price: Actual price at which the trade was executed.
    """

    trade_id: UUID
    mt5_ticket: int
    executed_price: float


class EABreakevenRequest(BaseModel):
    """Request from EA when breakeven has been triggered.

    Attributes:
        mt5_ticket: MT5 order ticket number for the trade.
    """

    mt5_ticket: int


class EAClosedRequest(BaseModel):
    """Request from EA when a position has been closed.

    Attributes:
        mt5_ticket: MT5 order ticket number for the closed trade.
        close_price: Price at which the position was closed.
        profit_loss: Realized profit or loss in account currency.
        close_reason: Reason for closure ("tp", "sl", or "manual").
    """

    mt5_ticket: int
    close_price: float
    profit_loss: float
    close_reason: Literal["tp", "sl", "manual"]


class EAHeartbeatRequest(BaseModel):
    """Periodic heartbeat from EA with account information.

    Attributes:
        balance: Current account balance.
        equity: Current account equity.
        margin: Used margin.
        free_margin: Available margin.
    """

    balance: float
    equity: float
    margin: float
    free_margin: float


class EAResponse(BaseModel):
    """Standard response for EA API endpoints.

    Attributes:
        success: Whether the operation succeeded.
        message: Human-readable message describing the result.
    """

    success: bool
    message: str


def verify_ea_key(x_ea_api_key: str = Header(...)) -> str:
    """Verify the EA API key from the request header.

    Args:
        x_ea_api_key: API key from X-EA-API-Key header.

    Returns:
        The validated API key.

    Raises:
        HTTPException: If the API key is invalid.
    """
    settings = get_settings()
    if x_ea_api_key != settings.ea_api_key:
        raise HTTPException(status_code=401, detail="Invalid EA API key")
    return x_ea_api_key


@router.get("/pending", response_model=List[EAPendingTrade])
async def get_pending_trades(
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
) -> List[EAPendingTrade]:
    """Get trades pending execution or waiting for price.

    Returns all trades with status 'pending_execution' or 'waiting_price'
    that the EA should attempt to execute.

    Args:
        db: Database session dependency.

    Returns:
        List of pending trades with execution details.
    """
    result = await db.scalars(
        select(Trade).where(
            or_(
                Trade.status == TradeStatus.PENDING_EXECUTION.value,
                Trade.status == TradeStatus.WAITING_PRICE.value,
            )
        )
    )
    trades = result.all()

    return [
        EAPendingTrade(
            id=str(t.id),
            instrument=t.instrument,
            direction=t.direction,
            entry_price=float(t.entry_price),
            stop_loss=float(t.stop_loss),
            take_profit=float(t.take_profit),
            lot_size=float(t.lot_size),
            execution_mode=t.execution_mode,
        )
        for t in trades
    ]


@router.post("/executed", response_model=EAResponse)
async def report_executed(
    request: EAExecutedRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
) -> EAResponse:
    """EA reports that a trade was executed.

    Updates the trade status to 'active' and records the MT5 ticket number
    and execution timestamp.

    Args:
        request: Execution details including trade_id, mt5_ticket, and price.
        db: Database session dependency.

    Returns:
        EAResponse indicating success or failure.

    Raises:
        HTTPException: If the trade is not found.
    """
    trade = await db.get(Trade, request.trade_id)
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    trade.status = TradeStatus.ACTIVE.value
    trade.mt5_ticket = request.mt5_ticket
    trade.executed_at = datetime.utcnow()

    await db.commit()

    # TODO: Send notification

    return EAResponse(success=True, message="Trade marked as executed")


@router.post("/breakeven", response_model=EAResponse)
async def report_breakeven(
    request: EABreakevenRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
) -> EAResponse:
    """EA reports that breakeven was triggered.

    Updates the trade status to 'breakeven' indicating the stop loss
    has been moved to the entry price.

    Args:
        request: Breakeven details including the mt5_ticket.
        db: Database session dependency.

    Returns:
        EAResponse indicating success or failure.

    Raises:
        HTTPException: If the trade is not found.
    """
    trade = await db.scalar(select(Trade).where(Trade.mt5_ticket == request.mt5_ticket))
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    trade.status = TradeStatus.BREAKEVEN.value
    await db.commit()

    # TODO: Send notification

    return EAResponse(success=True, message="Breakeven recorded")


@router.post("/closed", response_model=EAResponse)
async def report_closed(
    request: EAClosedRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
) -> EAResponse:
    """EA reports that a position was closed.

    Updates the trade status based on the close reason (tp, sl, or manual)
    and records the profit/loss and close timestamp.

    Args:
        request: Close details including mt5_ticket, close_price, profit_loss.
        db: Database session dependency.

    Returns:
        EAResponse indicating success or failure.

    Raises:
        HTTPException: If the trade is not found.
    """
    trade = await db.scalar(select(Trade).where(Trade.mt5_ticket == request.mt5_ticket))
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    if request.close_reason == "tp":
        trade.status = TradeStatus.CLOSED_TP.value
    elif request.close_reason == "sl":
        trade.status = TradeStatus.CLOSED_SL.value
    else:
        trade.status = TradeStatus.CLOSED_TP.value  # Manual close defaults to TP status

    trade.closed_at = datetime.utcnow()
    trade.profit_loss = Decimal(str(request.profit_loss))

    await db.commit()

    # TODO: Send notification

    return EAResponse(success=True, message="Trade closed recorded")


@router.post("/heartbeat", response_model=EAResponse)
async def heartbeat(
    request: EAHeartbeatRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
) -> EAResponse:
    """EA sends periodic heartbeat with account info.

    Creates or updates the account information with current balance,
    equity, margin, and free margin values.

    Args:
        request: Account information from the EA.
        db: Database session dependency.

    Returns:
        EAResponse indicating the heartbeat was received.
    """
    account = await db.get(AccountInfo, 1)

    if not account:
        account = AccountInfo(id=1)
        db.add(account)

    account.balance = Decimal(str(request.balance))
    account.equity = Decimal(str(request.equity))
    account.margin = Decimal(str(request.margin))
    account.free_margin = Decimal(str(request.free_margin))
    account.last_heartbeat = datetime.utcnow()

    await db.commit()

    return EAResponse(success=True, message="Heartbeat received")

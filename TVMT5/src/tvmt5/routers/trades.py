"""Trade management and upload API endpoints.

This module provides REST API endpoints for uploading TradingView screenshots,
parsing trade setups, confirming trades, and managing trade lifecycle.
"""

import os
import uuid
from datetime import datetime, timedelta
from decimal import Decimal
from typing import List

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from fastapi.responses import FileResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from tvmt5.config import get_settings
from tvmt5.database import get_db
from tvmt5.models import AccountInfo, ExecutionMode, Trade, TradeStatus, User
from tvmt5.schemas import (
    AccountResponse,
    ParsedTradeResponse,
    TradeConfirm,
    TradeResponse,
    UploadResponse,
)
from tvmt5.services.calculator import TradeCalculator
from tvmt5.services.parser import ImageParser

router = APIRouter(prefix="/api", tags=["trades"])

calculator = TradeCalculator()


@router.post("/upload", response_model=UploadResponse)
async def upload_screenshot(
    file: UploadFile = File(...),
    db: AsyncSession = Depends(get_db),
) -> UploadResponse:
    """Upload and parse a TradingView screenshot.

    Accepts an image file, parses it using GPT-4o Vision to extract trade setup
    details, calculates lot size based on risk settings, and creates a pending
    trade record.

    Args:
        file: Uploaded image file (PNG, JPG, etc.).
        db: Database session dependency.

    Returns:
        UploadResponse containing the trade ID, parsed data, and suggested lot size.

    Raises:
        HTTPException: If image parsing fails or required data is missing.
    """
    settings = get_settings()

    # Read image
    image_bytes = await file.read()

    # Parse with GPT-4o
    parser = ImageParser(api_key=settings.openai_api_key)
    parsed = await parser.parse(image_bytes)

    # Save screenshot
    os.makedirs(settings.upload_dir, exist_ok=True)
    filename = f"{uuid.uuid4()}.png"
    filepath = os.path.join(settings.upload_dir, filename)
    with open(filepath, "wb") as f:
        f.write(image_bytes)

    # Get account info for lot calculation and live prices
    account = await db.scalar(select(AccountInfo).where(AccountInfo.id == 1))
    user = await db.scalar(select(User).limit(1))
    balance = account.balance if account else Decimal("10000")
    live_prices = account.live_prices if account else None
    risk_pct = Decimal(str(user.risk_percent)) if user else Decimal(str(settings.default_risk_percent))
    detect_pips = user.auto_detect_pips if user else 5

    # Calculate lot size
    lot_size = calculator.calculate_lot_size(
        instrument=parsed.instrument,
        entry=Decimal(str(parsed.entry)),
        stop_loss=Decimal(str(parsed.stop_loss)),
        account_balance=balance,
        risk_percent=risk_pct,
    )

    # Calculate pips
    sl_pips = calculator.calculate_pips(
        parsed.instrument,
        Decimal(str(parsed.entry)),
        Decimal(str(parsed.stop_loss)),
    )
    tp_pips = calculator.calculate_pips(
        parsed.instrument,
        Decimal(str(parsed.entry)),
        Decimal(str(parsed.take_profit)),
    )

    # Create trade record
    trade = Trade(
        instrument=parsed.instrument,
        direction=parsed.direction,
        entry_price=Decimal(str(parsed.entry)),
        stop_loss=Decimal(str(parsed.stop_loss)),
        take_profit=Decimal(str(parsed.take_profit)),
        lot_size=lot_size,
        status=TradeStatus.PENDING_CONFIRMATION.value,
        screenshot_url=filepath,
        parsed_data=parsed.raw_response,
    )
    db.add(trade)
    await db.commit()
    await db.refresh(trade)

    # Calculate R:R
    rr = float(tp_pips) / float(sl_pips) if sl_pips > 0 else 0

    # Auto-detect execution mode from live prices
    suggested_mode, mode_reason, current_price = calculator.suggest_execution_mode(
        instrument=parsed.instrument,
        direction=parsed.direction,
        entry_price=Decimal(str(parsed.entry)),
        live_prices=live_prices,
        threshold_pips=detect_pips,
    )

    return UploadResponse(
        trade_id=trade.id,
        parsed=ParsedTradeResponse(
            instrument=parsed.instrument,
            direction=parsed.direction,
            entry_price=Decimal(str(parsed.entry)),
            stop_loss=Decimal(str(parsed.stop_loss)),
            take_profit=Decimal(str(parsed.take_profit)),
            sl_pips=int(sl_pips),
            tp_pips=int(tp_pips),
            risk_reward=round(rr, 2),
            suggested_lot_size=lot_size,
            confidence=parsed.confidence,
            suggested_execution_mode=suggested_mode,
            execution_mode_reason=mode_reason,
            current_price=current_price,
        ),
        message="Trade parsed successfully. Please confirm to execute.",
    )


@router.get("/trades", response_model=List[TradeResponse])
async def list_trades(db: AsyncSession = Depends(get_db)) -> List[Trade]:
    """List all trades ordered by creation date.

    Returns the most recent 100 trades, sorted by creation date descending.

    Args:
        db: Database session dependency.

    Returns:
        List of TradeResponse objects.
    """
    result = await db.scalars(
        select(Trade).order_by(Trade.created_at.desc()).limit(100)
    )
    return list(result.all())


@router.get("/trades/{trade_id}", response_model=TradeResponse)
async def get_trade(
    trade_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
) -> Trade:
    """Get a specific trade by ID.

    Args:
        trade_id: UUID of the trade to retrieve.
        db: Database session dependency.

    Returns:
        TradeResponse for the requested trade.

    Raises:
        HTTPException: If trade is not found.
    """
    trade = await db.get(Trade, trade_id)
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")
    return trade


@router.post("/trades/{trade_id}/confirm", response_model=TradeResponse)
async def confirm_trade(
    trade_id: uuid.UUID,
    confirm: TradeConfirm,
    db: AsyncSession = Depends(get_db),
) -> Trade:
    """Confirm a pending trade for execution.

    Updates the trade with user preferences (lot size, execution mode) and
    transitions it from pending_confirmation to the appropriate next status.

    Args:
        trade_id: UUID of the trade to confirm.
        confirm: Confirmation data with optional lot size and execution mode.
        db: Database session dependency.

    Returns:
        Updated TradeResponse.

    Raises:
        HTTPException: If trade is not found or already confirmed/executed.
    """
    trade = await db.get(Trade, trade_id)
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    if trade.status != TradeStatus.PENDING_CONFIRMATION.value:
        raise HTTPException(
            status_code=400, detail="Trade already confirmed or executed"
        )

    # Update with user preferences
    if confirm.lot_size:
        trade.lot_size = confirm.lot_size
    trade.execution_mode = confirm.execution_mode

    # Set status based on execution mode
    if confirm.execution_mode == ExecutionMode.WAIT_FOR_PRICE.value:
        trade.status = TradeStatus.WAITING_PRICE.value
    else:
        trade.status = TradeStatus.PENDING_EXECUTION.value

    await db.commit()
    await db.refresh(trade)
    return trade


@router.post("/trades/{trade_id}/cancel", response_model=TradeResponse)
async def cancel_trade(
    trade_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
) -> Trade:
    """Cancel a pending trade.

    Transitions the trade to cancelled status. Active trades cannot be cancelled
    through this endpoint.

    Args:
        trade_id: UUID of the trade to cancel.
        db: Database session dependency.

    Returns:
        Updated TradeResponse with cancelled status.

    Raises:
        HTTPException: If trade is not found or is currently active.
    """
    trade = await db.get(Trade, trade_id)
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    if trade.status in [TradeStatus.ACTIVE.value, TradeStatus.BREAKEVEN.value]:
        raise HTTPException(status_code=400, detail="Cannot cancel active trade")

    trade.status = TradeStatus.CANCELLED.value
    await db.commit()
    await db.refresh(trade)
    return trade


@router.get("/account", response_model=AccountResponse)
async def get_account(db: AsyncSession = Depends(get_db)) -> AccountResponse:
    """Get current MT5 account information.

    Returns account balance, margin info, and connection status based on
    the last heartbeat from the MT5 Expert Advisor.

    Args:
        db: Database session dependency.

    Returns:
        AccountResponse with balance, equity, margin, and online status.
    """
    account = await db.scalar(select(AccountInfo).where(AccountInfo.id == 1))

    if not account:
        return AccountResponse(
            balance=Decimal("0"),
            equity=Decimal("0"),
            margin=Decimal("0"),
            free_margin=Decimal("0"),
            is_online=False,
            last_heartbeat=None,
        )

    # Check if EA is online (heartbeat within last 30 seconds)
    is_online = (datetime.utcnow() - account.last_heartbeat) < timedelta(seconds=30)

    return AccountResponse(
        balance=account.balance,
        equity=account.equity,
        margin=account.margin,
        free_margin=account.free_margin,
        is_online=is_online,
        last_heartbeat=account.last_heartbeat,
    )


@router.get("/screenshots/{filename}")
async def get_screenshot(filename: str) -> FileResponse:
    """Serve a trade screenshot by filename.

    Validates the filename to prevent path traversal attacks, then serves
    the image file from the configured upload directory.

    Args:
        filename: The screenshot filename (e.g., 'abc123.png').

    Returns:
        FileResponse with the screenshot image.

    Raises:
        HTTPException: If filename contains path traversal characters or file not found.
    """
    # Reject path traversal attempts
    if "/" in filename or "\\" in filename or ".." in filename:
        raise HTTPException(status_code=400, detail="Invalid filename")

    settings = get_settings()
    filepath = os.path.join(settings.upload_dir, filename)

    if not os.path.isfile(filepath):
        raise HTTPException(status_code=404, detail="Screenshot not found")

    return FileResponse(filepath, media_type="image/png")

"""Telegram bot for TVMT5 trade submission and management.

Allows users to send TradingView screenshots via Telegram, receive parsed
trade details with inline keyboard buttons for confirmation, and get
notifications on trade events. Supports multiple authorized users.
"""

import asyncio
import logging
from io import BytesIO

import httpx
from telegram import InlineKeyboardButton, InlineKeyboardMarkup, Update
from telegram.ext import (
    Application,
    CallbackQueryHandler,
    CommandHandler,
    ContextTypes,
    MessageHandler,
    filters,
)

logger = logging.getLogger(__name__)

# Per-user pending trade state: {user_id: {trade_id, parsed, awaiting_lot}}
pending_trades: dict[int, dict] = {}


def get_allowed_users(allowed_users_str: str) -> set[int]:
    """Parse comma-separated user IDs into a set of integers."""
    if not allowed_users_str.strip():
        return set()
    return {int(uid.strip()) for uid in allowed_users_str.split(",") if uid.strip()}


def is_authorized(user_id: int, allowed_users: set[int]) -> bool:
    """Check if user is in the allowed list. Empty list = allow all."""
    if not allowed_users:
        return True
    return user_id in allowed_users


async def cmd_start(update: Update, context: ContextTypes.DEFAULT_TYPE) -> None:
    """Handle /start command."""
    allowed = context.bot_data.get("allowed_users", set())
    if not is_authorized(update.effective_user.id, allowed):
        return

    await update.message.reply_text(
        "TVMT5 - TradingView to MT5\n\n"
        "Send a TradingView screenshot to parse and execute a trade.\n\n"
        "Commands:\n"
        "/trades - View recent trades\n"
        "/account - Check MT5 account status\n"
        "/help - Show this message"
    )


async def cmd_help(update: Update, context: ContextTypes.DEFAULT_TYPE) -> None:
    """Handle /help command."""
    allowed = context.bot_data.get("allowed_users", set())
    if not is_authorized(update.effective_user.id, allowed):
        return

    await update.message.reply_text(
        "How to use TVMT5:\n\n"
        "1. Take a screenshot in TradingView with Entry, SL, TP visible\n"
        "2. Send the screenshot here\n"
        "3. Review the parsed trade details\n"
        "4. Tap a button to confirm or cancel\n\n"
        "The bot will notify you when the trade is executed, "
        "hits breakeven, or closes."
    )


async def cmd_trades(update: Update, context: ContextTypes.DEFAULT_TYPE) -> None:
    """Handle /trades command - show recent trades."""
    allowed = context.bot_data.get("allowed_users", set())
    if not is_authorized(update.effective_user.id, allowed):
        return

    api_url = context.bot_data["api_url"]
    try:
        async with httpx.AsyncClient() as client:
            resp = await client.get(f"{api_url}/api/trades", timeout=10)
            resp.raise_for_status()
            trades = resp.json()

        if not trades:
            await update.message.reply_text("No trades yet.")
            return

        lines = ["Recent Trades:\n"]
        for t in trades[:10]:
            direction = t["direction"]
            status = t["status"].replace("_", " ").title()
            pl = t.get("profit_loss")
            pl_str = f"  P/L: {pl}" if pl is not None else ""
            lines.append(
                f"{'🟢' if direction == 'BUY' else '🔴'} "
                f"{t['instrument']} {direction} {t['lot_size']} lots\n"
                f"   Entry: {t['entry_price']}  SL: {t['stop_loss']}  TP: {t['take_profit']}\n"
                f"   Status: {status}{pl_str}\n"
            )

        await update.message.reply_text("\n".join(lines))
    except Exception as e:
        logger.error("Failed to fetch trades: %s", e)
        await update.message.reply_text("Failed to fetch trades. Is the server running?")


async def cmd_account(update: Update, context: ContextTypes.DEFAULT_TYPE) -> None:
    """Handle /account command - show MT5 account status."""
    allowed = context.bot_data.get("allowed_users", set())
    if not is_authorized(update.effective_user.id, allowed):
        return

    api_url = context.bot_data["api_url"]
    try:
        async with httpx.AsyncClient() as client:
            resp = await client.get(f"{api_url}/api/account", timeout=10)
            resp.raise_for_status()
            account = resp.json()

        if account["is_online"]:
            await update.message.reply_text(
                f"MT5 Account: 🟢 Online\n\n"
                f"Balance: ${float(account['balance']):,.2f}\n"
                f"Equity: ${float(account['equity']):,.2f}\n"
                f"Free Margin: ${float(account['free_margin']):,.2f}"
            )
        else:
            await update.message.reply_text("MT5 Account: 🔴 Offline")
    except Exception as e:
        logger.error("Failed to fetch account: %s", e)
        await update.message.reply_text("Failed to fetch account info. Is the server running?")


async def handle_photo(update: Update, context: ContextTypes.DEFAULT_TYPE) -> None:
    """Handle incoming photo - parse as TradingView screenshot."""
    user_id = update.effective_user.id
    allowed = context.bot_data.get("allowed_users", set())
    if not is_authorized(user_id, allowed):
        return

    api_url = context.bot_data["api_url"]
    msg = await update.message.reply_text("📊 Analyzing screenshot...")

    try:
        # Download the largest photo
        photo = update.message.photo[-1]
        file = await context.bot.get_file(photo.file_id)
        buf = BytesIO()
        await file.download_to_memory(buf)
        buf.seek(0)

        # Upload to API
        async with httpx.AsyncClient() as client:
            resp = await client.post(
                f"{api_url}/api/upload",
                files={"file": ("screenshot.png", buf, "image/png")},
                timeout=30,
            )
            resp.raise_for_status()
            data = resp.json()

        p = data["parsed"]

        # Store pending trade for this user
        pending_trades[user_id] = {
            "trade_id": data["trade_id"],
            "parsed": p,
            "awaiting_lot": False,
        }

        # Build confirmation message with inline keyboard
        direction_emoji = "🟢 BUY" if p["direction"] == "BUY" else "🔴 SELL"
        text = (
            f"📈 <b>Trade Parsed</b>\n\n"
            f"<b>{p['instrument']}</b> {direction_emoji}\n\n"
            f"Entry: <code>{p['entry_price']}</code>\n"
            f"Stop Loss: <code>{p['stop_loss']}</code> ({p['sl_pips']} pips)\n"
            f"Take Profit: <code>{p['take_profit']}</code> ({p['tp_pips']} pips)\n"
            f"Risk/Reward: 1:{p['risk_reward']}\n"
            f"Lot Size: <b>{p['suggested_lot_size']}</b>\n"
            f"Confidence: {p['confidence']}"
        )

        keyboard = InlineKeyboardMarkup([
            [
                InlineKeyboardButton("Execute Now", callback_data="confirm_immediate"),
                InlineKeyboardButton("Wait for Price", callback_data="confirm_wait"),
            ],
            [
                InlineKeyboardButton("Change Lot Size", callback_data="change_lot"),
                InlineKeyboardButton("Cancel", callback_data="cancel"),
            ],
        ])

        await msg.edit_text(text, reply_markup=keyboard, parse_mode="HTML")

    except Exception as e:
        logger.error("Failed to parse screenshot: %s", e)
        await msg.edit_text(
            "❌ Failed to parse screenshot.\n"
            "Make sure Entry, SL, and TP are clearly visible."
        )


async def handle_callback(update: Update, context: ContextTypes.DEFAULT_TYPE) -> None:
    """Handle inline keyboard button presses."""
    query = update.callback_query
    user_id = query.from_user.id
    await query.answer()

    pending = pending_trades.get(user_id)
    if not pending:
        await query.edit_message_text("No pending trade. Send a new screenshot.")
        return

    api_url = context.bot_data["api_url"]
    action = query.data

    if action == "confirm_immediate":
        await _confirm_trade(query, pending, api_url, "immediate")
    elif action == "confirm_wait":
        await _confirm_trade(query, pending, api_url, "wait_for_price")
    elif action == "change_lot":
        pending["awaiting_lot"] = True
        await query.edit_message_text(
            "📝 Send the new lot size (e.g. 0.15):",
            parse_mode="HTML",
        )
    elif action == "cancel":
        await _cancel_trade(query, pending, api_url)


async def _confirm_trade(query, pending: dict, api_url: str, mode: str) -> None:
    """Confirm and execute a pending trade."""
    user_id = query.from_user.id
    try:
        async with httpx.AsyncClient() as client:
            resp = await client.post(
                f"{api_url}/api/trades/{pending['trade_id']}/confirm",
                json={
                    "lot_size": pending["parsed"]["suggested_lot_size"],
                    "execution_mode": mode,
                },
                timeout=10,
            )
            resp.raise_for_status()

        del pending_trades[user_id]

        mode_text = "executing now" if mode == "immediate" else "waiting for price"
        p = pending["parsed"]
        direction_emoji = "🟢" if p["direction"] == "BUY" else "🔴"
        await query.edit_message_text(
            f"✅ Trade confirmed - {mode_text}!\n\n"
            f"{direction_emoji} {p['instrument']} {p['direction']} "
            f"{p['suggested_lot_size']} lots\n\n"
            f"You'll be notified on execution, breakeven, and close."
        )
    except Exception as e:
        logger.error("Failed to confirm trade: %s", e)
        await query.edit_message_text("❌ Failed to confirm trade. Please try again.")


async def _cancel_trade(query, pending: dict, api_url: str) -> None:
    """Cancel a pending trade."""
    user_id = query.from_user.id
    try:
        async with httpx.AsyncClient() as client:
            await client.post(
                f"{api_url}/api/trades/{pending['trade_id']}/cancel",
                timeout=10,
            )
        del pending_trades[user_id]
        await query.edit_message_text("❌ Trade cancelled.")
    except Exception as e:
        logger.error("Failed to cancel trade: %s", e)
        await query.edit_message_text("Failed to cancel. Please try again.")


async def handle_text(update: Update, context: ContextTypes.DEFAULT_TYPE) -> None:
    """Handle text messages - for lot size changes."""
    user_id = update.effective_user.id
    allowed = context.bot_data.get("allowed_users", set())
    if not is_authorized(user_id, allowed):
        return

    pending = pending_trades.get(user_id)

    if not pending:
        await update.message.reply_text(
            "📷 Send a TradingView screenshot to create a trade."
        )
        return

    if pending.get("awaiting_lot"):
        text = update.message.text.strip()
        try:
            new_lot = float(text)
            if new_lot < 0.01:
                raise ValueError("Too small")
        except ValueError:
            await update.message.reply_text("❌ Invalid lot size. Enter a number >= 0.01")
            return

        pending["parsed"]["suggested_lot_size"] = new_lot
        pending["awaiting_lot"] = False

        keyboard = InlineKeyboardMarkup([
            [
                InlineKeyboardButton("Execute Now", callback_data="confirm_immediate"),
                InlineKeyboardButton("Wait for Price", callback_data="confirm_wait"),
            ],
            [
                InlineKeyboardButton("Cancel", callback_data="cancel"),
            ],
        ])

        await update.message.reply_text(
            f"✅ Lot size updated to <b>{new_lot}</b>\n\n"
            f"Choose execution mode:",
            reply_markup=keyboard,
            parse_mode="HTML",
        )


def create_bot(token: str, api_url: str, allowed_users_str: str) -> Application:
    """Create and configure the Telegram bot application.

    Args:
        token: Telegram bot token from BotFather.
        api_url: Base URL of the TVMT5 API server.
        allowed_users_str: Comma-separated Telegram user IDs.

    Returns:
        Configured telegram Application ready to run.
    """
    app = Application.builder().token(token).build()

    # Store shared data
    app.bot_data["api_url"] = api_url
    app.bot_data["allowed_users"] = get_allowed_users(allowed_users_str)

    # Register handlers
    app.add_handler(CommandHandler("start", cmd_start))
    app.add_handler(CommandHandler("help", cmd_help))
    app.add_handler(CommandHandler("trades", cmd_trades))
    app.add_handler(CommandHandler("account", cmd_account))
    app.add_handler(MessageHandler(filters.PHOTO, handle_photo))
    app.add_handler(CallbackQueryHandler(handle_callback))
    app.add_handler(MessageHandler(filters.TEXT & ~filters.COMMAND, handle_text))

    return app


def run_bot(token: str, api_url: str = "http://localhost:8000", allowed_users: str = "") -> None:
    """Start the Telegram bot (blocking).

    Args:
        token: Telegram bot token from BotFather.
        api_url: Base URL of the TVMT5 API server.
        allowed_users: Comma-separated Telegram user IDs.
    """
    if not token:
        logger.error("TELEGRAM_BOT_TOKEN not set. Bot not started.")
        return

    app = create_bot(token, api_url, allowed_users)

    users = get_allowed_users(allowed_users)
    logger.info("Starting Telegram bot with %d allowed users", len(users))

    app.run_polling(drop_pending_updates=True)

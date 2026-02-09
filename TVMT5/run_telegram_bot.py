"""Standalone runner for the TVMT5 Telegram bot.

Usage:
    python run_telegram_bot.py

Requires TELEGRAM_BOT_TOKEN in .env or environment variables.
"""

import logging

from tvmt5.config import get_settings
from tvmt5.services.telegram_bot import run_bot

logging.basicConfig(
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
    level=logging.INFO,
)

if __name__ == "__main__":
    settings = get_settings()
    run_bot(
        token=settings.telegram_bot_token,
        api_url="http://localhost:8000",
        allowed_users=settings.telegram_allowed_users,
    )

"""FastAPI application entry point for TVMT5.

This module creates the FastAPI application instance with CORS middleware
and includes the trade management API router. It also serves the static
frontend files for the web interface.
"""

import asyncio
import logging

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

from tvmt5.config import get_settings
from tvmt5.routers import ea_router, settings_router, trades_router
from tvmt5.services.telegram_bot import create_bot

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Start Telegram bot on startup, stop on shutdown."""
    settings = get_settings()
    bot_app = None

    if settings.telegram_bot_token:
        try:
            bot_app = create_bot(
                token=settings.telegram_bot_token,
                api_url="http://localhost:8000",
                allowed_users_str=settings.telegram_allowed_users,
            )
            await bot_app.initialize()
            await bot_app.start()
            await bot_app.updater.start_polling(drop_pending_updates=True)
            logger.info("Telegram bot started")
        except Exception as e:
            logger.error("Failed to start Telegram bot: %s", e)
            bot_app = None

    yield

    if bot_app:
        try:
            await bot_app.updater.stop()
            await bot_app.stop()
            await bot_app.shutdown()
            logger.info("Telegram bot stopped")
        except Exception as e:
            logger.error("Error stopping Telegram bot: %s", e)


app = FastAPI(title="TVMT5", version="0.1.0", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(trades_router)
app.include_router(ea_router)
app.include_router(settings_router)

# Serve static files
app.mount("/static", StaticFiles(directory="static"), name="static")


@app.get("/")
async def root() -> FileResponse:
    """Serve the main frontend page."""
    return FileResponse("static/index.html")


@app.get("/settings")
async def settings_page() -> FileResponse:
    """Serve the settings page."""
    return FileResponse("static/settings.html")


@app.get("/journal")
async def journal_page() -> FileResponse:
    """Serve the trade journal page."""
    return FileResponse("static/journal.html")


@app.get("/health")
async def health() -> dict:
    """Health check endpoint.

    Returns:
        Dictionary with status indicating the service is operational.
    """
    return {"status": "ok"}

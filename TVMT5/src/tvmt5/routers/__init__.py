"""TVMT5 API routers module."""

from tvmt5.routers.ea import router as ea_router
from tvmt5.routers.trades import router as trades_router

__all__ = ["ea_router", "trades_router"]

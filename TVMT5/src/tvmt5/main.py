"""FastAPI application entry point for TVMT5.

This module creates the FastAPI application instance with CORS middleware
and includes the trade management API router.
"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from tvmt5.routers import ea_router, trades_router

app = FastAPI(title="TVMT5", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(trades_router)
app.include_router(ea_router)


@app.get("/health")
async def health() -> dict:
    """Health check endpoint.

    Returns:
        Dictionary with status indicating the service is operational.
    """
    return {"status": "ok"}

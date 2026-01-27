"""FastAPI application entry point for TVMT5.

This module creates the FastAPI application instance with CORS middleware
and includes the trade management API router. It also serves the static
frontend files for the web interface.
"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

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

# Serve static files
app.mount("/static", StaticFiles(directory="static"), name="static")


@app.get("/")
async def root() -> FileResponse:
    """Serve the main frontend page.

    Returns:
        The index.html file for the web interface.
    """
    return FileResponse("static/index.html")


@app.get("/health")
async def health() -> dict:
    """Health check endpoint.

    Returns:
        Dictionary with status indicating the service is operational.
    """
    return {"status": "ok"}

"""Tests for the trades API endpoints.

This module tests the trade management API including health check,
trade listing, and trade operations.
"""

import pytest
from fastapi.testclient import TestClient

from tvmt5.main import app


class TestHealthEndpoint:
    """Tests for the health check endpoint."""

    def test_health_endpoint_returns_ok(self) -> None:
        """Test that health endpoint returns status ok."""
        client = TestClient(app)
        response = client.get("/health")
        assert response.status_code == 200
        assert response.json() == {"status": "ok"}


class TestCORSMiddleware:
    """Tests for CORS middleware configuration."""

    def test_cors_headers_present(self) -> None:
        """Test that CORS headers are present in responses."""
        client = TestClient(app)
        response = client.options(
            "/health",
            headers={
                "Origin": "http://localhost:3000",
                "Access-Control-Request-Method": "GET",
            },
        )
        assert "access-control-allow-origin" in response.headers

    def test_cors_allows_all_origins(self) -> None:
        """Test that CORS allows all origins."""
        client = TestClient(app)
        response = client.options(
            "/health",
            headers={
                "Origin": "http://example.com",
                "Access-Control-Request-Method": "GET",
            },
        )
        # CORS middleware reflects the origin when allow_origins=["*"]
        allowed_origin = response.headers.get("access-control-allow-origin")
        assert allowed_origin is not None


class TestRouterRegistration:
    """Tests to verify API routes are properly registered."""

    def test_api_routes_registered(self) -> None:
        """Test that API routes are registered in the application."""
        routes = [route.path for route in app.routes]
        assert "/api/upload" in routes
        assert "/api/trades" in routes
        assert "/api/trades/{trade_id}" in routes
        assert "/api/trades/{trade_id}/confirm" in routes
        assert "/api/trades/{trade_id}/cancel" in routes
        assert "/api/account" in routes

    def test_health_route_registered(self) -> None:
        """Test that health check route is registered."""
        routes = [route.path for route in app.routes]
        assert "/health" in routes


def test_health_endpoint() -> None:
    """Standalone test for health endpoint."""
    client = TestClient(app)
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}

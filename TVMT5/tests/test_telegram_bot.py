"""Tests for Telegram bot service."""

import pytest
from unittest.mock import AsyncMock, MagicMock, patch

from tvmt5.services.telegram_bot import (
    get_allowed_users,
    is_authorized,
    pending_trades,
    create_bot,
)


class TestAllowedUsers:
    """Tests for user authorization logic."""

    def test_parse_allowed_users(self):
        result = get_allowed_users("123,456,789")
        assert result == {123, 456, 789}

    def test_parse_allowed_users_with_spaces(self):
        result = get_allowed_users("123, 456 , 789")
        assert result == {123, 456, 789}

    def test_parse_empty_string(self):
        result = get_allowed_users("")
        assert result == set()

    def test_parse_whitespace_only(self):
        result = get_allowed_users("  ")
        assert result == set()

    def test_is_authorized_with_empty_list(self):
        assert is_authorized(12345, set()) is True

    def test_is_authorized_user_in_list(self):
        allowed = {111, 222, 333}
        assert is_authorized(222, allowed) is True

    def test_is_authorized_user_not_in_list(self):
        allowed = {111, 222, 333}
        assert is_authorized(999, allowed) is False


class TestPendingTrades:
    """Tests for per-user pending trade state management."""

    def setup_method(self):
        pending_trades.clear()

    def test_store_pending_trade(self):
        pending_trades[123] = {"trade_id": "abc", "parsed": {}, "awaiting_lot": False}
        assert 123 in pending_trades
        assert pending_trades[123]["trade_id"] == "abc"

    def test_multiple_users_independent(self):
        pending_trades[111] = {"trade_id": "trade-1", "parsed": {}, "awaiting_lot": False}
        pending_trades[222] = {"trade_id": "trade-2", "parsed": {}, "awaiting_lot": False}
        assert pending_trades[111]["trade_id"] == "trade-1"
        assert pending_trades[222]["trade_id"] == "trade-2"

    def test_delete_pending_trade(self):
        pending_trades[123] = {"trade_id": "abc", "parsed": {}, "awaiting_lot": False}
        del pending_trades[123]
        assert 123 not in pending_trades

    def test_overwrite_pending_trade(self):
        pending_trades[123] = {"trade_id": "old", "parsed": {}, "awaiting_lot": False}
        pending_trades[123] = {"trade_id": "new", "parsed": {}, "awaiting_lot": False}
        assert pending_trades[123]["trade_id"] == "new"

    def teardown_method(self):
        pending_trades.clear()


class TestCreateBot:
    """Tests for bot creation and configuration."""

    @patch("tvmt5.services.telegram_bot.Application")
    def test_create_bot_stores_config(self, mock_app_class):
        mock_app = MagicMock()
        mock_builder = MagicMock()
        mock_builder.token.return_value = mock_builder
        mock_builder.build.return_value = mock_app
        mock_app_class.builder.return_value = mock_builder
        mock_app.bot_data = {}

        app = create_bot("test-token", "http://localhost:8000", "111,222")

        assert app.bot_data["api_url"] == "http://localhost:8000"
        assert app.bot_data["allowed_users"] == {111, 222}

    @patch("tvmt5.services.telegram_bot.Application")
    def test_create_bot_registers_handlers(self, mock_app_class):
        mock_app = MagicMock()
        mock_builder = MagicMock()
        mock_builder.token.return_value = mock_builder
        mock_builder.build.return_value = mock_app
        mock_app_class.builder.return_value = mock_builder
        mock_app.bot_data = {}

        create_bot("test-token", "http://localhost:8000", "")

        # 4 command handlers + photo + callback + text = 7
        assert mock_app.add_handler.call_count == 7

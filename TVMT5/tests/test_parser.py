"""Tests for GPT-4o Vision parser service."""

import pytest
from unittest.mock import AsyncMock, patch
from tvmt5.services.parser import ImageParser, ParsedTrade


@pytest.fixture
def mock_openai_response():
    return {
        "instrument": "EURUSD",
        "direction": "BUY",
        "entry": 1.0900,
        "stop_loss": 1.0850,
        "take_profit": 1.0980,
        "confidence": "high"
    }


@pytest.mark.asyncio
async def test_parser_extracts_trade_data(mock_openai_response):
    """Test that parser correctly extracts trade data from OpenAI response."""
    with patch("tvmt5.services.parser.AsyncOpenAI") as mock_client:
        mock_instance = AsyncMock()
        mock_client.return_value = mock_instance

        mock_instance.chat.completions.create.return_value = AsyncMock(
            choices=[AsyncMock(message=AsyncMock(content='{"instrument": "EURUSD", "direction": "BUY", "entry": 1.0900, "stop_loss": 1.0850, "take_profit": 1.0980, "confidence": "high"}'))]
        )

        parser = ImageParser(api_key="test-key")
        result = await parser.parse(b"fake_image_bytes")

        assert result.instrument == "EURUSD"
        assert result.direction == "BUY"
        assert result.entry == 1.0900
        assert result.stop_loss == 1.0850
        assert result.take_profit == 1.0980


@pytest.mark.asyncio
async def test_parser_handles_json_code_block():
    """Test that parser handles JSON wrapped in markdown code blocks."""
    with patch("tvmt5.services.parser.AsyncOpenAI") as mock_client:
        mock_instance = AsyncMock()
        mock_client.return_value = mock_instance

        mock_instance.chat.completions.create.return_value = AsyncMock(
            choices=[AsyncMock(message=AsyncMock(content='```json\n{"instrument": "GBPUSD", "direction": "SELL", "entry": 1.2500, "stop_loss": 1.2550, "take_profit": 1.2400, "confidence": "medium"}\n```'))]
        )

        parser = ImageParser(api_key="test-key")
        result = await parser.parse(b"fake_image_bytes")

        assert result.instrument == "GBPUSD"
        assert result.direction == "SELL"
        assert result.entry == 1.2500
        assert result.stop_loss == 1.2550
        assert result.take_profit == 1.2400
        assert result.confidence == "medium"


@pytest.mark.asyncio
async def test_parser_normalizes_direction_to_uppercase():
    """Test that parser normalizes direction to uppercase."""
    with patch("tvmt5.services.parser.AsyncOpenAI") as mock_client:
        mock_instance = AsyncMock()
        mock_client.return_value = mock_instance

        mock_instance.chat.completions.create.return_value = AsyncMock(
            choices=[AsyncMock(message=AsyncMock(content='{"instrument": "USDJPY", "direction": "buy", "entry": 150.00, "stop_loss": 149.50, "take_profit": 151.00, "confidence": "high"}'))]
        )

        parser = ImageParser(api_key="test-key")
        result = await parser.parse(b"fake_image_bytes")

        assert result.direction == "BUY"


@pytest.mark.asyncio
async def test_parser_stores_raw_response():
    """Test that parser stores the raw response data."""
    with patch("tvmt5.services.parser.AsyncOpenAI") as mock_client:
        mock_instance = AsyncMock()
        mock_client.return_value = mock_instance

        mock_instance.chat.completions.create.return_value = AsyncMock(
            choices=[AsyncMock(message=AsyncMock(content='{"instrument": "EURUSD", "direction": "BUY", "entry": 1.0900, "stop_loss": 1.0850, "take_profit": 1.0980, "confidence": "high"}'))]
        )

        parser = ImageParser(api_key="test-key")
        result = await parser.parse(b"fake_image_bytes")

        assert result.raw_response is not None
        assert result.raw_response["instrument"] == "EURUSD"


@pytest.mark.asyncio
async def test_parser_defaults_confidence_to_medium():
    """Test that parser defaults confidence to medium if not provided."""
    with patch("tvmt5.services.parser.AsyncOpenAI") as mock_client:
        mock_instance = AsyncMock()
        mock_client.return_value = mock_instance

        mock_instance.chat.completions.create.return_value = AsyncMock(
            choices=[AsyncMock(message=AsyncMock(content='{"instrument": "EURUSD", "direction": "BUY", "entry": 1.0900, "stop_loss": 1.0850, "take_profit": 1.0980}'))]
        )

        parser = ImageParser(api_key="test-key")
        result = await parser.parse(b"fake_image_bytes")

        assert result.confidence == "medium"


@pytest.mark.asyncio
async def test_parser_handles_generic_code_block():
    """Test that parser handles JSON wrapped in generic markdown code blocks."""
    with patch("tvmt5.services.parser.AsyncOpenAI") as mock_client:
        mock_instance = AsyncMock()
        mock_client.return_value = mock_instance

        mock_instance.chat.completions.create.return_value = AsyncMock(
            choices=[AsyncMock(message=AsyncMock(content='```\n{"instrument": "AUDUSD", "direction": "BUY", "entry": 0.6500, "stop_loss": 0.6450, "take_profit": 0.6600, "confidence": "low"}\n```'))]
        )

        parser = ImageParser(api_key="test-key")
        result = await parser.parse(b"fake_image_bytes")

        assert result.instrument == "AUDUSD"
        assert result.direction == "BUY"
        assert result.entry == 0.6500
        assert result.confidence == "low"


def test_parsed_trade_dataclass():
    """Test ParsedTrade dataclass creation."""
    trade = ParsedTrade(
        instrument="EURUSD",
        direction="BUY",
        entry=1.0900,
        stop_loss=1.0850,
        take_profit=1.0980,
        confidence="high",
        raw_response={"test": "data"}
    )

    assert trade.instrument == "EURUSD"
    assert trade.direction == "BUY"
    assert trade.entry == 1.0900
    assert trade.stop_loss == 1.0850
    assert trade.take_profit == 1.0980
    assert trade.confidence == "high"
    assert trade.raw_response == {"test": "data"}

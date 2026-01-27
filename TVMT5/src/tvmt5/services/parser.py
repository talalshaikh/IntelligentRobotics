"""GPT-4o Vision parser for TradingView screenshot analysis."""

import base64
import json
from dataclasses import dataclass
from typing import Optional

from openai import AsyncOpenAI


@dataclass
class ParsedTrade:
    """Represents a parsed trade extracted from a TradingView screenshot.

    Attributes:
        instrument: The trading instrument/symbol (e.g., EURUSD, GBPUSD).
        direction: Trade direction (BUY or SELL).
        entry: Entry price for the trade.
        stop_loss: Stop loss price.
        take_profit: Take profit price.
        confidence: Confidence level of the parse (high, medium, low).
        raw_response: The raw JSON response from the OpenAI API.
    """

    instrument: str
    direction: str
    entry: float
    stop_loss: float
    take_profit: float
    confidence: str
    raw_response: Optional[dict] = None


class ImageParser:
    """Parser service for extracting trade details from TradingView screenshots.

    Uses GPT-4o Vision to analyze chart screenshots and extract trade setup
    information including instrument, direction, entry, stop loss, and take profit.
    """

    PROMPT = """Analyze this TradingView screenshot. Extract the trade setup details.

Look for:
1. The instrument/symbol (e.g., EURUSD, GBPUSD)
2. Trade direction (BUY if entry is below TP or SELL if entry is above TP)
3. Entry price - the middle horizontal line or position tool entry
4. Stop Loss price - typically marked red or below entry for BUY
5. Take Profit price - typically marked green or above entry for BUY

Read exact prices from the right Y-axis.

Return ONLY valid JSON in this exact format:
{
  "instrument": "EURUSD",
  "direction": "BUY",
  "entry": 1.0900,
  "stop_loss": 1.0850,
  "take_profit": 1.0980,
  "confidence": "high"
}

confidence should be "high" if all values are clearly visible, "medium" if some required interpretation, "low" if uncertain."""

    def __init__(self, api_key: str) -> None:
        """Initialize the parser with OpenAI API credentials.

        Args:
            api_key: OpenAI API key for authentication.
        """
        self.client = AsyncOpenAI(api_key=api_key)

    async def parse(self, image_bytes: bytes) -> ParsedTrade:
        """Parse a TradingView screenshot to extract trade details.

        Args:
            image_bytes: Raw bytes of the image to parse.

        Returns:
            ParsedTrade containing the extracted trade details.

        Raises:
            json.JSONDecodeError: If the API response is not valid JSON.
            KeyError: If required fields are missing from the response.
        """
        base64_image = base64.b64encode(image_bytes).decode("utf-8")

        response = await self.client.chat.completions.create(
            model="gpt-4o",
            messages=[
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": self.PROMPT},
                        {
                            "type": "image_url",
                            "image_url": {
                                "url": f"data:image/png;base64,{base64_image}",
                                "detail": "high"
                            }
                        }
                    ]
                }
            ],
            max_tokens=500
        )

        content = response.choices[0].message.content
        # Extract JSON from response (handle markdown code blocks)
        if "```json" in content:
            content = content.split("```json")[1].split("```")[0]
        elif "```" in content:
            content = content.split("```")[1].split("```")[0]

        data = json.loads(content.strip())

        return ParsedTrade(
            instrument=data["instrument"],
            direction=data["direction"].upper(),
            entry=float(data["entry"]),
            stop_loss=float(data["stop_loss"]),
            take_profit=float(data["take_profit"]),
            confidence=data.get("confidence", "medium"),
            raw_response=data
        )

"""Trade calculation service for lot sizing and pip calculations.

This module provides utilities for calculating lot sizes based on risk percentage
and pip calculations for different forex instruments.
"""

from decimal import Decimal, ROUND_DOWN
from typing import Dict


class TradeCalculator:
    """Calculator service for trade-related calculations.

    Provides methods for calculating pip values, pip distances, and lot sizes
    based on account risk parameters for various forex instruments.

    Attributes:
        PIP_VALUES: Dictionary mapping instruments to pip values per standard lot (USD).
        PIP_SIZES: Dictionary mapping instruments to pip decimal sizes.
    """

    # Pip values per standard lot (approximate, USD account)
    PIP_VALUES: Dict[str, Decimal] = {
        "EURUSD": Decimal("10"),
        "GBPUSD": Decimal("10"),
        "AUDUSD": Decimal("10"),
        "NZDUSD": Decimal("10"),
        "USDCHF": Decimal("10"),
        "USDCAD": Decimal("10"),
        "USDJPY": Decimal("6.67"),  # Varies with rate
        "EURJPY": Decimal("6.67"),
        "GBPJPY": Decimal("6.67"),
    }

    # Pip size (decimal places)
    PIP_SIZES: Dict[str, Decimal] = {
        "EURUSD": Decimal("0.0001"),
        "GBPUSD": Decimal("0.0001"),
        "AUDUSD": Decimal("0.0001"),
        "NZDUSD": Decimal("0.0001"),
        "USDCHF": Decimal("0.0001"),
        "USDCAD": Decimal("0.0001"),
        "USDJPY": Decimal("0.01"),
        "EURJPY": Decimal("0.01"),
        "GBPJPY": Decimal("0.01"),
    }

    def get_pip_size(self, instrument: str) -> Decimal:
        """Get the pip size for a given instrument.

        Args:
            instrument: The trading instrument symbol (e.g., EURUSD, USDJPY).

        Returns:
            The pip size as a Decimal. Defaults to 0.0001 for unknown instruments.
        """
        return self.PIP_SIZES.get(instrument.upper(), Decimal("0.0001"))

    def get_pip_value(self, instrument: str) -> Decimal:
        """Get the pip value per standard lot for a given instrument.

        Args:
            instrument: The trading instrument symbol (e.g., EURUSD, USDJPY).

        Returns:
            The pip value in USD per standard lot. Defaults to 10 for unknown instruments.
        """
        return self.PIP_VALUES.get(instrument.upper(), Decimal("10"))

    def calculate_pips(
        self,
        instrument: str,
        price1: Decimal,
        price2: Decimal
    ) -> Decimal:
        """Calculate the pip distance between two prices.

        Args:
            instrument: The trading instrument symbol (e.g., EURUSD, USDJPY).
            price1: First price level.
            price2: Second price level.

        Returns:
            The absolute pip distance, rounded down to whole pips.
        """
        pip_size = self.get_pip_size(instrument)
        diff = abs(price1 - price2)
        pips = diff / pip_size
        return pips.quantize(Decimal("1"), rounding=ROUND_DOWN)

    def calculate_lot_size(
        self,
        instrument: str,
        entry: Decimal,
        stop_loss: Decimal,
        account_balance: Decimal,
        risk_percent: Decimal
    ) -> Decimal:
        """Calculate the appropriate lot size based on risk parameters.

        Calculates lot size that risks a specified percentage of account balance
        based on the stop loss distance and instrument pip value.

        Args:
            instrument: The trading instrument symbol (e.g., EURUSD, USDJPY).
            entry: Entry price for the trade.
            stop_loss: Stop loss price for the trade.
            account_balance: Current account balance in USD.
            risk_percent: Percentage of account to risk (e.g., 1.0 for 1%).

        Returns:
            The calculated lot size, rounded down to 2 decimal places.
            Minimum returned value is 0.01 (micro lot).
        """
        sl_pips = self.calculate_pips(instrument, entry, stop_loss)
        if sl_pips == 0:
            return Decimal("0.01")  # Minimum lot

        pip_value = self.get_pip_value(instrument)
        risk_amount = account_balance * (risk_percent / Decimal("100"))

        lot_size = risk_amount / (sl_pips * pip_value)

        # Round down to 2 decimal places, min 0.01
        lot_size = lot_size.quantize(Decimal("0.01"), rounding=ROUND_DOWN)
        return max(lot_size, Decimal("0.01"))

"""Tests for trade calculation service."""

import pytest
from decimal import Decimal
from tvmt5.services.calculator import TradeCalculator


class TestCalculatePips:
    """Test suite for pip calculation."""

    def test_calculate_pips_eurusd(self):
        """Test pip calculation for EURUSD (4-digit pip)."""
        calc = TradeCalculator()
        pips = calc.calculate_pips("EURUSD", Decimal("1.0900"), Decimal("1.0850"))
        assert pips == Decimal("50")

    def test_calculate_pips_usdjpy(self):
        """Test pip calculation for USDJPY (2-digit pip)."""
        calc = TradeCalculator()
        pips = calc.calculate_pips("USDJPY", Decimal("150.50"), Decimal("150.00"))
        assert pips == Decimal("50")

    def test_calculate_pips_gbpusd(self):
        """Test pip calculation for GBPUSD (4-digit pip)."""
        calc = TradeCalculator()
        pips = calc.calculate_pips("GBPUSD", Decimal("1.2750"), Decimal("1.2700"))
        assert pips == Decimal("50")

    def test_calculate_pips_eurjpy(self):
        """Test pip calculation for EURJPY (2-digit pip)."""
        calc = TradeCalculator()
        pips = calc.calculate_pips("EURJPY", Decimal("162.50"), Decimal("162.00"))
        assert pips == Decimal("50")

    def test_calculate_pips_handles_case_insensitive(self):
        """Test that instrument names are case insensitive."""
        calc = TradeCalculator()
        pips = calc.calculate_pips("eurusd", Decimal("1.0900"), Decimal("1.0850"))
        assert pips == Decimal("50")

    def test_calculate_pips_rounds_down(self):
        """Test that pip calculation rounds down to whole pips."""
        calc = TradeCalculator()
        # 47.5 pips should round down to 47
        pips = calc.calculate_pips("EURUSD", Decimal("1.09475"), Decimal("1.0900"))
        assert pips == Decimal("47")


class TestCalculateLotSize:
    """Test suite for lot size calculation."""

    def test_calculate_lot_size_eurusd_buy(self):
        """Test lot size calculation for EURUSD buy trade."""
        calc = TradeCalculator()

        lot_size = calc.calculate_lot_size(
            instrument="EURUSD",
            entry=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            account_balance=Decimal("10000"),
            risk_percent=Decimal("1.0")
        )

        # Risk = $100, SL = 50 pips, pip value ~$10/lot
        # lot_size = 100 / (50 * 10) = 0.20
        assert lot_size == Decimal("0.20")

    def test_calculate_lot_size_usdjpy(self):
        """Test lot size calculation for USDJPY."""
        calc = TradeCalculator()

        lot_size = calc.calculate_lot_size(
            instrument="USDJPY",
            entry=Decimal("150.50"),
            stop_loss=Decimal("150.00"),
            account_balance=Decimal("10000"),
            risk_percent=Decimal("1.0")
        )

        # Risk = $100, SL = 50 pips, pip value ~$6.67/lot
        # lot_size = 100 / (50 * 6.67) = 0.29985...
        # Rounded down to 0.29
        assert lot_size == Decimal("0.29")

    def test_calculate_lot_size_minimum_lot(self):
        """Test that lot size never goes below minimum of 0.01."""
        calc = TradeCalculator()

        lot_size = calc.calculate_lot_size(
            instrument="EURUSD",
            entry=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            account_balance=Decimal("100"),  # Very small account
            risk_percent=Decimal("0.1")  # Very small risk
        )

        # Should return minimum lot size
        assert lot_size == Decimal("0.01")

    def test_calculate_lot_size_zero_sl_returns_minimum(self):
        """Test that zero stop loss distance returns minimum lot."""
        calc = TradeCalculator()

        lot_size = calc.calculate_lot_size(
            instrument="EURUSD",
            entry=Decimal("1.0900"),
            stop_loss=Decimal("1.0900"),  # Same as entry
            account_balance=Decimal("10000"),
            risk_percent=Decimal("1.0")
        )

        assert lot_size == Decimal("0.01")

    def test_calculate_lot_size_large_account(self):
        """Test lot size calculation for large account."""
        calc = TradeCalculator()

        lot_size = calc.calculate_lot_size(
            instrument="EURUSD",
            entry=Decimal("1.0900"),
            stop_loss=Decimal("1.0850"),
            account_balance=Decimal("100000"),
            risk_percent=Decimal("2.0")
        )

        # Risk = $2000, SL = 50 pips, pip value ~$10/lot
        # lot_size = 2000 / (50 * 10) = 4.00
        assert lot_size == Decimal("4.00")

    def test_calculate_lot_size_rounds_down(self):
        """Test that lot size rounds down to 2 decimal places."""
        calc = TradeCalculator()

        lot_size = calc.calculate_lot_size(
            instrument="EURUSD",
            entry=Decimal("1.0900"),
            stop_loss=Decimal("1.0870"),  # 30 pips
            account_balance=Decimal("10000"),
            risk_percent=Decimal("1.0")
        )

        # Risk = $100, SL = 30 pips, pip value ~$10/lot
        # lot_size = 100 / (30 * 10) = 0.333...
        # Rounded down to 0.33
        assert lot_size == Decimal("0.33")


class TestPipSizeAndValue:
    """Test suite for pip size and value getters."""

    def test_get_pip_size_eurusd(self):
        """Test pip size for EURUSD."""
        calc = TradeCalculator()
        assert calc.get_pip_size("EURUSD") == Decimal("0.0001")

    def test_get_pip_size_usdjpy(self):
        """Test pip size for USDJPY."""
        calc = TradeCalculator()
        assert calc.get_pip_size("USDJPY") == Decimal("0.01")

    def test_get_pip_size_unknown_defaults(self):
        """Test that unknown instruments default to 0.0001 pip size."""
        calc = TradeCalculator()
        assert calc.get_pip_size("UNKNOWN") == Decimal("0.0001")

    def test_get_pip_value_eurusd(self):
        """Test pip value for EURUSD."""
        calc = TradeCalculator()
        assert calc.get_pip_value("EURUSD") == Decimal("10")

    def test_get_pip_value_usdjpy(self):
        """Test pip value for USDJPY."""
        calc = TradeCalculator()
        assert calc.get_pip_value("USDJPY") == Decimal("6.67")

    def test_get_pip_value_unknown_defaults(self):
        """Test that unknown instruments default to $10 pip value."""
        calc = TradeCalculator()
        assert calc.get_pip_value("UNKNOWN") == Decimal("10")

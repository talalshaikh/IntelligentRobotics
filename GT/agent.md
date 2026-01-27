# Guerilla Hybrid Expert Advisor - Implementation Plan

## Executive Summary

A modular MQL5 Expert Advisor combining two entry strategies:
- **Bomb** (Momentum Breakouts) - Primary market execution entries
- **Bullet** (Exhaustion Retests) - Stacking pending limit orders when risk-free

**Core Principle:** Bomb gets priority. Only when ALL positions are risk-free (SL at break-even or better) can Bullet entries stack.

---

## Architecture Decision: Dual-Loop with Signal-Validator-Executor Pipeline

After brainstorming, we're combining two patterns:

### Pattern 1: Dual-Loop Frequency Splitter ("Watcher & Hunter")
- **Watcher** runs every tick: trailing stops, pending order invalidation
- **Hunter** runs on new bar only: signal generation and execution

### Pattern 2: Signal-Validator-Executor Pipeline
- Strategies generate `SignalCandidate` objects
- `RiskGatekeeper` filters based on portfolio risk state
- `Executor` handles order placement via CTrade

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                            OnTick() Flow                                     │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │ 1. SAFETY CHECKS (Every Tick)                                        │   │
│  │    - IsTradingAllowed()                                              │   │
│  │    - Connection status                                               │   │
│  │    - Account validation                                              │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                    ↓                                        │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │ 2. EVERY-TICK MANAGEMENT (Watcher)                                   │   │
│  │    a) ManageOpenPositions() - Trailing stops                         │   │
│  │    b) ManagePendingOrders() - Invalidation check                     │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                    ↓                                        │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │ 3. NEW BAR FILTER                                                    │   │
│  │    - IsNewBar() ? Continue : Return                                  │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                    ↓                                        │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │ 4. SIGNAL LOGIC (Hunter - New Bar Only)                              │   │
│  │    a) Update market structure (swing levels)                         │   │
│  │    b) Check time filter                                              │   │
│  │    c) Check position count < Max_Open_Positions                      │   │
│  │    d) Run strategy scanners based on Mode                            │   │
│  │    e) Validate signals through RiskGatekeeper                        │   │
│  │    f) Execute valid signals                                          │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Input Parameters

```mql5
//+------------------------------------------------------------------+
//| Input Parameters                                                  |
//+------------------------------------------------------------------+

// A. Strategy Modes
enum StrategyMode {
    BOMB_ONLY,              // Only Bomb strategy
    BULLET_ONLY,            // Only Bullet strategy
    HYBRID_RECOMMENDED      // Bomb first, then Bullet stacking
};
input StrategyMode Mode_Selection = HYBRID_RECOMMENDED;

// B. Risk Settings
input double Risk_Percent = 1.0;           // Risk per trade (% of Equity)
input int    Max_Open_Positions = 5;       // Total allowed stacked positions
input double Spread_Buffer_Pips = 2.0;     // Added to Entry/SL calculations
input double Max_Stop_Pips = 25.0;         // Skip trade if SL wider than this
input double Max_Spread_Pips = 3.0;        // Max allowed spread for entry
input double BreakEven_Buffer_Pips = 1.0;  // Buffer for risk-free validation

// C. Bomb (Momentum) Settings
input int    Bomb_Magic = 1111;            // Magic number for Bomb trades
input int    Structure_Lookback = 20;      // Bars to define Swing High/Low
input double Min_Body_Percent = 0.60;      // Body must be >60% of candle

// D. Bullet (Retest) Settings
input int    Bullet_Magic = 2222;          // Magic number for Bullet trades
input double Wick_Ratio = 2.0;             // Wick must be 2x the Body
input int    Nature_Lookback = 5;          // Bars to scan for wick clusters
input int    Nature_Count = 3;             // Min bars with matching wicks
input double Limit_Invalidation_Pips = 12.0; // Distance to delete pending

// E. Time Settings (Server Time)
input string Start_Hour = "08:00";         // Trading start time
input string End_Hour = "20:00";           // Trading end time
input bool   Close_On_Friday = false;      // Close all positions Friday evening
```

---

## Module Structure

```
GT/
├── GuerillaHybrid.mq5              # Main EA entry point
├── Include/
│   └── Guerilla/
│       ├── GuerillaCore.mqh        # Core framework, inputs, globals
│       ├── MarketStructure.mqh     # Swing detection (fractals)
│       ├── RiskManager.mqh         # Risk gatekeeper, lot calculator
│       ├── BombStrategy.mqh        # Momentum breakout logic
│       ├── BulletStrategy.mqh      # Exhaustion retest logic
│       ├── PositionManager.mqh     # Trailing, invalidation, stacking
│       └── Visualizer.mqh          # On-screen display
└── agent.md                        # This planning document
```

---

## Technical Specifications

### 1. Market Structure Detection

**Approach:** Use `iFractals` indicator for efficient swing detection.

```mql5
// Swing detection runs on NEW BAR only
void UpdateMarketStructure() {
    int fractal_handle = iFractals(_Symbol, _Period);
    double upper_buffer[], lower_buffer[];

    // Copy last 3 values (fractal confirms on bar[2])
    CopyBuffer(fractal_handle, 0, 0, 3, upper_buffer);  // Upper fractals
    CopyBuffer(fractal_handle, 1, 0, 3, lower_buffer);  // Lower fractals

    // Check bar[2] for confirmed fractal
    if (upper_buffer[2] != EMPTY_VALUE) {
        m_swing_high = upper_buffer[2];
        m_swing_high_bar = 2;
    }
    if (lower_buffer[2] != EMPTY_VALUE) {
        m_swing_low = lower_buffer[2];
        m_swing_low_bar = 2;
    }
}
```

**Key Functions:**
- `double GetSwingHigh(int lookback)` - Returns highest swing in lookback period
- `double GetSwingLow(int lookback)` - Returns lowest swing in lookback period
- `bool IsNewSwingFormed()` - Checks if new swing confirmed on current bar

---

### 2. Zero-Risk Gatekeeper (CanTrade)

**Logic:** Before any new trade, validate ALL positions are risk-free.

```mql5
bool IsPortfolioRiskFree() {
    if (PositionsTotal() == 0) return true;

    for (int i = PositionsTotal() - 1; i >= 0; i--) {
        if (PositionGetSymbol(i) != _Symbol) continue;

        long magic = PositionGetInteger(POSITION_MAGIC);
        if (magic != Bomb_Magic && magic != Bullet_Magic) continue;

        double sl = PositionGetDouble(POSITION_SL);
        double open = PositionGetDouble(POSITION_PRICE_OPEN);
        double buffer = BreakEven_Buffer_Pips * GetPipSize();

        ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);

        if (type == POSITION_TYPE_BUY) {
            // For BUY: Current_Bid > Entry + Buffer AND SL >= Entry
            double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
            if (bid <= open + buffer || sl < open) return false;
        } else {
            // For SELL: Current_Ask < Entry - Buffer AND SL <= Entry
            double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
            if (ask >= open - buffer || sl > open) return false;
        }
    }
    return true;
}

bool CanTrade() {
    // Count check
    if (CountMyPositions() >= Max_Open_Positions) return false;

    // Time filter
    if (!IsWithinTradingHours()) return false;

    // Spread filter
    if (GetCurrentSpreadPips() > Max_Spread_Pips) return false;

    // Risk-free check (Golden Rule)
    if (!IsPortfolioRiskFree()) {
        Print("Stacking Denied: Risk still active");
        return false;
    }

    return true;
}
```

---

### 3. Bomb Strategy (Momentum Breakout)

**Trigger:** Bar closes beyond Lookback Swing High/Low
**Filter:** Body >= 60% of total candle range
**Entry:** Market execution immediately
**Stop Loss:** Breakout candle extreme +/- buffer

```mql5
struct BombSignal {
    bool valid;
    int direction;      // 1=BUY, -1=SELL
    double entry;
    double sl;
    double lots;
};

BombSignal CheckBombSignal() {
    BombSignal signal = {false, 0, 0, 0, 0};

    MqlRates rates[];
    CopyRates(_Symbol, _Period, 1, 1, rates);  // Get closed bar [1]

    double close = rates[0].close;
    double open = rates[0].open;
    double high = rates[0].high;
    double low = rates[0].low;

    double body = MathAbs(close - open);
    double range = high - low;

    // Body percentage filter
    if (range == 0 || body / range < Min_Body_Percent) return signal;

    double swingHigh = GetSwingHigh(Structure_Lookback);
    double swingLow = GetSwingLow(Structure_Lookback);

    // Buy Breakout: Close > Swing High
    if (close > swingHigh) {
        signal.valid = true;
        signal.direction = 1;
        signal.entry = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
        signal.sl = low - (Spread_Buffer_Pips * GetPipSize());

        // Check Max_Stop_Pips constraint
        double stopPips = (signal.entry - signal.sl) / GetPipSize();
        if (stopPips > Max_Stop_Pips) {
            Print("Bomb Buy skipped: SL ", stopPips, " > Max ", Max_Stop_Pips);
            signal.valid = false;
            return signal;
        }

        signal.lots = CalculateLotSize(stopPips);
        Print("Bomb Triggered: Body ", DoubleToString(body/range*100, 1), "%");
    }
    // Sell Breakout: Close < Swing Low
    else if (close < swingLow) {
        signal.valid = true;
        signal.direction = -1;
        signal.entry = SymbolInfoDouble(_Symbol, SYMBOL_BID);
        signal.sl = high + (Spread_Buffer_Pips * GetPipSize());

        double stopPips = (signal.sl - signal.entry) / GetPipSize();
        if (stopPips > Max_Stop_Pips) {
            Print("Bomb Sell skipped: SL ", stopPips, " > Max ", Max_Stop_Pips);
            signal.valid = false;
            return signal;
        }

        signal.lots = CalculateLotSize(stopPips);
        Print("Bomb Triggered: Body ", DoubleToString(body/range*100, 1), "%");
    }

    return signal;
}
```

---

### 4. Bullet Strategy (Exhaustion Retest)

**CORRECTED Wick Nature Logic:**
- Long UPPER wicks = Bearish exhaustion = Setup for SELLS
- Long LOWER wicks = Bullish exhaustion = Setup for BUYS

**Entry:** Pending Limit at broken structure level
**Stop Loss:** Anchored at recent swing opposite to direction

```mql5
bool CheckWickNature(int direction) {
    // direction: 1=looking for LOWER wicks (buy setup)
    //           -1=looking for UPPER wicks (sell setup)

    MqlRates rates[];
    if (CopyRates(_Symbol, _Period, 1, Nature_Lookback, rates) < Nature_Lookback)
        return false;

    int matchCount = 0;

    for (int i = 0; i < Nature_Lookback; i++) {
        double body = MathAbs(rates[i].close - rates[i].open);
        // Prevent division by zero (doji handling)
        body = MathMax(body, _Point);

        double upperWick = rates[i].high - MathMax(rates[i].open, rates[i].close);
        double lowerWick = MathMin(rates[i].open, rates[i].close) - rates[i].low;

        if (direction == 1) {
            // Looking for bullish exhaustion (lower wicks)
            if (lowerWick / body >= Wick_Ratio) matchCount++;
        } else {
            // Looking for bearish exhaustion (upper wicks)
            if (upperWick / body >= Wick_Ratio) matchCount++;
        }
    }

    bool confirmed = (matchCount >= Nature_Count);
    if (confirmed) {
        Print("Bullet Nature Confirmed: ", matchCount, "/", Nature_Lookback, " Bars");
    }
    return confirmed;
}

struct BulletSignal {
    bool valid;
    int direction;
    double limitPrice;
    double sl;
    double lots;
};

BulletSignal CheckBulletSignal() {
    BulletSignal signal = {false, 0, 0, 0, 0};

    MqlRates rates[];
    CopyRates(_Symbol, _Period, 1, 1, rates);
    double close = rates[0].close;

    double swingHigh = GetSwingHigh(Structure_Lookback);
    double swingLow = GetSwingLow(Structure_Lookback);

    // Bullish breakout + bullish exhaustion = BUY LIMIT at old swing high
    if (close > swingHigh && CheckWickNature(1)) {
        signal.valid = true;
        signal.direction = 1;
        signal.limitPrice = swingHigh;  // Retest level
        signal.sl = GetSwingLow(Structure_Lookback) - (Spread_Buffer_Pips * GetPipSize());

        double stopPips = (signal.limitPrice - signal.sl) / GetPipSize();
        if (stopPips > Max_Stop_Pips) {
            signal.valid = false;
            return signal;
        }
        signal.lots = CalculateLotSize(stopPips);
    }
    // Bearish breakout + bearish exhaustion = SELL LIMIT at old swing low
    else if (close < swingLow && CheckWickNature(-1)) {
        signal.valid = true;
        signal.direction = -1;
        signal.limitPrice = swingLow;  // Retest level
        signal.sl = GetSwingHigh(Structure_Lookback) + (Spread_Buffer_Pips * GetPipSize());

        double stopPips = (signal.sl - signal.limitPrice) / GetPipSize();
        if (stopPips > Max_Stop_Pips) {
            signal.valid = false;
            return signal;
        }
        signal.lots = CalculateLotSize(stopPips);
    }

    return signal;
}
```

---

### 5. Pending Order Invalidation

**Logic:** Delete pending if price moves too far AGAINST the setup direction.

```mql5
void ManagePendingOrders() {
    double invalidationDistance = Limit_Invalidation_Pips * GetPipSize();

    for (int i = OrdersTotal() - 1; i >= 0; i--) {
        if (!OrderSelect(OrderGetTicket(i))) continue;

        long magic = OrderGetInteger(ORDER_MAGIC);
        if (magic != Bomb_Magic && magic != Bullet_Magic) continue;
        if (OrderGetString(ORDER_SYMBOL) != _Symbol) continue;

        ENUM_ORDER_TYPE type = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
        double orderPrice = OrderGetDouble(ORDER_PRICE_OPEN);

        bool shouldDelete = false;

        if (type == ORDER_TYPE_BUY_LIMIT) {
            // Price dropped too far BELOW limit = setup invalid
            double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
            if (orderPrice - bid > invalidationDistance) {
                shouldDelete = true;
                Print("BUY_LIMIT invalidated: price dropped ",
                      DoubleToString((orderPrice - bid) / GetPipSize(), 1), " pips below");
            }
        }
        else if (type == ORDER_TYPE_SELL_LIMIT) {
            // Price rose too far ABOVE limit = setup invalid
            double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
            if (ask - orderPrice > invalidationDistance) {
                shouldDelete = true;
                Print("SELL_LIMIT invalidated: price rose ",
                      DoubleToString((ask - orderPrice) / GetPipSize(), 1), " pips above");
            }
        }

        if (shouldDelete) {
            trade.OrderDelete(OrderGetInteger(ORDER_TICKET));
        }
    }
}
```

---

### 6. Unified Trailing Stop Engine

**Trigger:** New swing level confirmed (fractal on bar[2])
**Action:** Update ALL positions' SL to new swing
**Constraint:** Never move SL backwards (deepening risk)

```mql5
void UnifiedTrailingStop() {
    // Only check for new swings on new bar
    static datetime lastTrailCheck = 0;
    if (iTime(_Symbol, _Period, 0) == lastTrailCheck) return;
    lastTrailCheck = iTime(_Symbol, _Period, 0);

    // Get confirmed swing levels
    int fractal_handle = iFractals(_Symbol, _Period);
    double upper[], lower[];
    CopyBuffer(fractal_handle, 0, 2, 1, upper);  // Swing high
    CopyBuffer(fractal_handle, 1, 2, 1, lower);  // Swing low

    double newBuySL = (lower[0] != EMPTY_VALUE) ? lower[0] : 0;
    double newSellSL = (upper[0] != EMPTY_VALUE) ? upper[0] : 0;

    if (newBuySL == 0 && newSellSL == 0) return;

    // Update all positions
    for (int i = PositionsTotal() - 1; i >= 0; i--) {
        if (PositionGetSymbol(i) != _Symbol) continue;

        long magic = PositionGetInteger(POSITION_MAGIC);
        if (magic != Bomb_Magic && magic != Bullet_Magic) continue;

        ulong ticket = PositionGetInteger(POSITION_TICKET);
        double currentSL = PositionGetDouble(POSITION_SL);
        double tp = PositionGetDouble(POSITION_TP);
        ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);

        if (type == POSITION_TYPE_BUY && newBuySL > 0) {
            // Only trail UP for buys (never backwards)
            if (newBuySL > currentSL) {
                // Avoid immediate stop-out
                double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
                if (newBuySL >= bid - (2 * _Point)) {
                    Print("Trailing BUY #", ticket, " skipped: would stop out");
                    continue;
                }
                trade.PositionModify(ticket, newBuySL, tp);
            }
        }
        else if (type == POSITION_TYPE_SELL && newSellSL > 0) {
            // Only trail DOWN for sells (never backwards)
            if (newSellSL < currentSL || currentSL == 0) {
                double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
                if (newSellSL <= ask + (2 * _Point)) {
                    Print("Trailing SELL #", ticket, " skipped: would stop out");
                    continue;
                }
                trade.PositionModify(ticket, newSellSL, tp);
            }
        }
    }
}
```

---

### 7. Lot Size Calculator

**Formula:** `Lots = (Equity * Risk%) / (SL_Pips * PipValue)`

```mql5
double CalculateLotSize(double slPips) {
    if (slPips <= 0) return SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);

    double equity = AccountInfoDouble(ACCOUNT_EQUITY);
    double riskAmount = equity * (Risk_Percent / 100.0);

    // Get pip value for 1 lot
    double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

    if (tickSize == 0) return SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);

    double pipValuePerLot = (GetPipSize() / tickSize) * tickValue;
    double stopLossValue = slPips * pipValuePerLot;

    if (stopLossValue <= 0) return SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);

    double lots = riskAmount / stopLossValue;

    // Normalize to broker constraints
    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

    lots = MathFloor(lots / lotStep) * lotStep;
    lots = MathMax(minLot, MathMin(maxLot, lots));

    return NormalizeDouble(lots, 2);
}

double GetPipSize() {
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    return (digits == 3 || digits == 5) ? 10 * point : point;
}
```

---

### 8. Helper Functions

```mql5
// New Bar Detection (handles multi-symbol/timeframe)
bool IsNewBar() {
    static datetime lastBarTime = 0;
    datetime currentBarTime = iTime(_Symbol, _Period, 0);

    if (currentBarTime != lastBarTime) {
        lastBarTime = currentBarTime;
        return true;
    }
    return false;
}

// Time Filter (Server Time)
bool IsWithinTradingHours() {
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);

    int currentMinutes = dt.hour * 60 + dt.min;

    // Parse Start_Hour and End_Hour
    int startMinutes = StringToInteger(StringSubstr(Start_Hour, 0, 2)) * 60 +
                       StringToInteger(StringSubstr(Start_Hour, 3, 2));
    int endMinutes = StringToInteger(StringSubstr(End_Hour, 0, 2)) * 60 +
                     StringToInteger(StringSubstr(End_Hour, 3, 2));

    // Friday close logic
    if (Close_On_Friday && dt.day_of_week == 5 && currentMinutes >= endMinutes) {
        return false;
    }

    return (currentMinutes >= startMinutes && currentMinutes < endMinutes);
}

// Position Counter
int CountMyPositions() {
    int count = 0;
    for (int i = PositionsTotal() - 1; i >= 0; i--) {
        if (PositionGetSymbol(i) != _Symbol) continue;
        long magic = PositionGetInteger(POSITION_MAGIC);
        if (magic == Bomb_Magic || magic == Bullet_Magic) count++;
    }
    return count;
}

// Spread in Pips
double GetCurrentSpreadPips() {
    double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    return (ask - bid) / GetPipSize();
}
```

---

### 9. Visualization

```mql5
void UpdateDisplay() {
    string mode = EnumToString(Mode_Selection);
    string riskState = IsPortfolioRiskFree() ? "YES" : "NO";
    int positions = CountMyPositions();
    double spread = GetCurrentSpreadPips();

    string display = StringFormat(
        "=== GUERILLA HYBRID ===\n"
        "Mode: %s\n"
        "Risk Free: %s\n"
        "Positions: %d / %d\n"
        "Spread: %.1f pips\n"
        "Trading: %s",
        mode,
        riskState,
        positions,
        Max_Open_Positions,
        spread,
        IsWithinTradingHours() ? "ACTIVE" : "PAUSED"
    );

    Comment(display);
}
```

---

## State Machine (HYBRID_RECOMMENDED Mode)

```
┌─────────────────────────────────────────────────────────────────┐
│                     STATE MACHINE                                │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────────┐                                           │
│  │ STATE_SEARCHING  │  No positions open                        │
│  │     _BOMB        │  → Scan for Bomb signals only             │
│  └────────┬─────────┘                                           │
│           │ Bomb trade opened                                    │
│           ↓                                                      │
│  ┌──────────────────┐                                           │
│  │  STATE_BOMB      │  Bomb position(s) open                    │
│  │    _OPEN         │  → No new trades allowed                  │
│  └────────┬─────────┘  → Wait for risk-free status              │
│           │ All positions risk-free                              │
│           ↓                                                      │
│  ┌──────────────────┐                                           │
│  │ STATE_BOMB       │  All positions at BE or better            │
│  │  _RISK_FREE      │  → Bullet stacking now allowed            │
│  └────────┬─────────┘  → Continue trailing all positions        │
│           │ All positions closed                                 │
│           ↓                                                      │
│  ┌──────────────────┐                                           │
│  │ STATE_SEARCHING  │  Cycle repeats                            │
│  │     _BOMB        │                                           │
│  └──────────────────┘                                           │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## Implementation Phases

### Phase 1: Foundation (Core Framework)
- [ ] Set up project structure and include files
- [ ] Implement input parameters
- [ ] Create IsNewBar(), time filter, spread filter
- [ ] Initialize CTrade, CPositionInfo, CSymbolInfo

### Phase 2: Market Structure
- [ ] Implement GetSwingHigh/GetSwingLow using iFractals
- [ ] Add swing level caching
- [ ] Test swing detection accuracy

### Phase 3: Risk Management
- [ ] Implement IsPortfolioRiskFree()
- [ ] Build CanTrade() gatekeeper
- [ ] Create CalculateLotSize()
- [ ] Add position counting

### Phase 4: Bomb Strategy
- [ ] Implement CheckBombSignal()
- [ ] Add body percentage filter
- [ ] Build market execution with CTrade
- [ ] Add logging

### Phase 5: Bullet Strategy
- [ ] Implement CheckWickNature() with corrected logic
- [ ] Build CheckBulletSignal()
- [ ] Add pending limit order placement
- [ ] Implement invalidation logic

### Phase 6: Position Management
- [ ] Implement UnifiedTrailingStop()
- [ ] Add ManagePendingOrders() invalidation
- [ ] Test portfolio-wide SL updates
- [ ] Verify SL never moves backwards

### Phase 7: Integration
- [ ] Wire up complete OnTick() flow
- [ ] Implement state machine for HYBRID mode
- [ ] Add visualization with Comment()
- [ ] Comprehensive testing

---

## Edge Cases Handled

| Edge Case | Solution |
|-----------|----------|
| Doji candle (body=0) | Use `MathMax(body, _Point)` |
| SL > Max_Stop_Pips | Skip trade, log reason |
| No swing in lookback | Return 0, skip trade |
| Immediate stop-out on trail | Check bid/ask before modify |
| High spread | Block entry, log reason |
| Weekend gap | Friday close option |
| Position sync on restart | Re-validate in OnInit |

---

## Logging Requirements

```mql5
// Required log messages
Print("Bomb Triggered: Body ", pct, "%");
Print("Bullet Nature Confirmed: ", count, "/", total, " Bars");
Print("Stacking Denied: Risk still active on Ticket #", ticket);
Print("BUY_LIMIT invalidated: price dropped ", pips, " pips below");
Print("Trailing BUY #", ticket, " skipped: would stop out");
```

---

## Testing Checklist

- [ ] Unit test each helper function
- [ ] Backtest BOMB_ONLY mode
- [ ] Backtest BULLET_ONLY mode
- [ ] Backtest HYBRID_RECOMMENDED mode
- [ ] Verify Max_Stop_Pips filter works
- [ ] Verify risk-free gatekeeper blocks correctly
- [ ] Verify trailing updates all stacked positions
- [ ] Verify pending invalidation works both directions
- [ ] Test with high spread conditions
- [ ] Test time filter boundaries
- [ ] Forward test on demo account

---

---

## Codex Review Findings & Improvements

### Issue 1: OnTick Flow - Trailing Stop Placement
**Problem:** Trailing stop logic relies on fractals (bar[2]) but was placed in every-tick Watcher block.
**Solution:** Move `UnifiedTrailingStop()` to Hunter block (after `IsNewBar()` filter).

**Revised OnTick Flow:**
```
1. Safety Checks (Every Tick)
2. Every-Tick Management (Watcher)
   - ManagePendingOrders() only - invalidation check
3. New Bar Filter - IsNewBar() ? Continue : Return
4. Hunter Block (New Bar Only)
   a) ManageOpenPositions() - Trailing stops (MOVED HERE)
   b) Update market structure
   c) Check filters (time, spread, position count)
   d) Run strategy scanners
   e) Execute valid signals
```

### Issue 2: Race Condition in Bullet Stacking
**Problem:** Bullet pending order placed when risk-free, but if position gets stopped out, pending order remains while portfolio is no longer risk-free.
**Solution:** Enhance `ManagePendingOrders()` to delete Bullet orders if `IsPortfolioRiskFree()` becomes false.

```mql5
void ManagePendingOrders() {
    // NEW: Delete Bullet pending orders if portfolio no longer risk-free
    bool portfolioRiskFree = IsPortfolioRiskFree();

    for (int i = OrdersTotal() - 1; i >= 0; i--) {
        // ... existing code ...

        // Additional check for Bullet orders
        if (magic == Bullet_Magic && !portfolioRiskFree) {
            Print("Bullet pending #", ticket, " deleted: portfolio no longer risk-free");
            trade.OrderDelete(ticket);
            continue;
        }

        // ... existing invalidation logic ...
    }
}
```

### Issue 3: Swing Lookup Must Iterate Lookback Period
**Problem:** `GetSwingHigh/Low()` may return only the most recent cached swing, missing the true high/low within lookback.
**Solution:** Iterate through fractal buffer to find actual highest/lowest swing in lookback period.

```mql5
double GetSwingHigh(int lookback) {
    double buffer[];
    ArraySetAsSeries(buffer, true);
    CopyBuffer(g_fractal_handle, 0, 0, lookback, buffer);

    double highestSwing = 0;
    for (int i = 2; i < lookback; i++) {  // Start at 2 (fractals confirm there)
        if (buffer[i] != EMPTY_VALUE && buffer[i] > highestSwing) {
            highestSwing = buffer[i];
        }
    }
    return highestSwing;
}

double GetSwingLow(int lookback) {
    double buffer[];
    ArraySetAsSeries(buffer, true);
    CopyBuffer(g_fractal_handle, 1, 0, lookback, buffer);

    double lowestSwing = DBL_MAX;
    for (int i = 2; i < lookback; i++) {
        if (buffer[i] != EMPTY_VALUE && buffer[i] < lowestSwing) {
            lowestSwing = buffer[i];
        }
    }
    return (lowestSwing == DBL_MAX) ? 0 : lowestSwing;
}
```

### Issue 4: Trade Execution Error Handling
**Problem:** No handling for failed `OrderSend`, `PositionModify`, or `OrderDelete` calls.
**Solution:** Check `trade.ResultRetcode()` after every CTrade operation.

```mql5
bool ExecuteBomb(BombSignal& signal) {
    bool success = false;

    if (signal.direction == 1) {
        success = trade.Buy(signal.lots, _Symbol, signal.entry, signal.sl, 0, "Bomb");
    } else {
        success = trade.Sell(signal.lots, _Symbol, signal.entry, signal.sl, 0, "Bomb");
    }

    if (!success) {
        Print("Bomb execution FAILED: ", trade.ResultRetcode(),
              " - ", trade.ResultRetcodeDescription());
        return false;
    }

    Print("Bomb executed: Ticket #", trade.ResultOrder());
    return true;
}
```

### Issue 5: Indicator Handles in OnInit
**Problem:** Creating `iFractals` handle inside functions is inefficient.
**Solution:** Create handles once in `OnInit()`, release in `OnDeinit()`.

```mql5
// Global handle
int g_fractal_handle = INVALID_HANDLE;

int OnInit() {
    // Create indicator handle once
    g_fractal_handle = iFractals(_Symbol, _Period);
    if (g_fractal_handle == INVALID_HANDLE) {
        Print("Failed to create Fractals indicator handle");
        return INIT_FAILED;
    }

    // Initialize CTrade
    trade.SetExpertMagicNumber(Bomb_Magic);  // Default to Bomb
    trade.SetDeviationInPoints(Slippage_Pips * 10);
    trade.SetMarginMode();

    return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) {
    if (g_fractal_handle != INVALID_HANDLE) {
        IndicatorRelease(g_fractal_handle);
    }
    Comment("");  // Clear display
}
```

### Issue 6: Add Slippage Parameter
**New Input:**
```mql5
input int Slippage_Pips = 2;  // Max allowed slippage for market orders
```

### Issue 7: Simplified Signal Priority Logic
**Problem:** Rigid state machine can be buggy.
**Solution:** Use conditional rules instead of explicit state variable.

```mql5
// In Hunter block (after IsNewBar)
void ProcessSignals() {
    // Get both signals
    BombSignal bomb = CheckBombSignal();
    BulletSignal bullet = {false, 0, 0, 0, 0};

    // Only check Bullet if portfolio is risk-free
    if (IsPortfolioRiskFree()) {
        bullet = CheckBulletSignal();
    }

    // Check global filters
    if (!IsWithinTradingHours()) return;
    if (GetCurrentSpreadPips() > Max_Spread_Pips) return;
    if (CountMyPositions() >= Max_Open_Positions) return;

    // BOMB HAS PRIORITY
    if (bomb.valid) {
        ExecuteBomb(bomb);
        return;  // Don't also execute Bullet on same bar
    }

    // Bullet only if no Bomb AND portfolio still risk-free
    if (bullet.valid && IsPortfolioRiskFree()) {
        ExecuteBullet(bullet);
    }
}
```

---

## Updated Input Parameters

```mql5
// B. Risk Settings (UPDATED)
input double Risk_Percent = 1.0;           // Risk per trade (% of Equity)
input int    Max_Open_Positions = 5;       // Total allowed stacked positions
input double Spread_Buffer_Pips = 2.0;     // Added to Entry/SL calculations
input double Max_Stop_Pips = 25.0;         // Skip trade if SL wider than this
input double Max_Spread_Pips = 3.0;        // Max allowed spread for entry
input double BreakEven_Buffer_Pips = 1.0;  // Buffer for risk-free validation
input int    Slippage_Pips = 2;            // NEW: Max slippage for market orders
```

---

## Updated Edge Cases

| Edge Case | Solution |
|-----------|----------|
| Doji candle (body=0) | Use `MathMax(body, _Point)` |
| SL > Max_Stop_Pips | Skip trade, log reason |
| No swing in lookback | Return 0, skip trade |
| Immediate stop-out on trail | Check bid/ask before modify |
| High spread | Block entry, log reason |
| Weekend gap | Friday close option |
| Position sync on restart | Re-validate in OnInit |
| **Trade execution failure** | Check ResultRetcode, log error |
| **Bullet pending orphaned** | Delete if portfolio not risk-free |
| **Indicator handle leak** | Create in OnInit, release in OnDeinit |
| **Slippage on market orders** | SetDeviationInPoints() |

---

## Final Complete OnTick Pseudocode

```mql5
void OnTick() {
    //=== 1. SAFETY CHECKS (Every Tick) ===
    if (!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) return;
    if (!MQLInfoInteger(MQL_TRADE_ALLOWED)) return;
    if (AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO) {
        // Optional: Log demo mode
    }

    //=== 2. EVERY-TICK MANAGEMENT (Watcher) ===
    ManagePendingOrders();  // Invalidation + orphan cleanup

    //=== 3. NEW BAR FILTER ===
    if (!IsNewBar()) return;

    //=== 4. HUNTER BLOCK (New Bar Only) ===
    // 4a. Trailing stops (moved here - relies on fractals)
    UnifiedTrailingStop();

    // 4b. Update market structure
    UpdateMarketStructure();

    // 4c. Update display
    UpdateDisplay();

    // 4d. Process signals with priority logic
    ProcessSignals();
}

void ProcessSignals() {
    // Get signals
    BombSignal bomb = CheckBombSignal();
    BulletSignal bullet = {false, 0, 0, 0, 0};

    if (IsPortfolioRiskFree()) {
        bullet = CheckBulletSignal();
    }

    // Global filters
    if (!IsWithinTradingHours()) return;
    if (GetCurrentSpreadPips() > Max_Spread_Pips) return;
    if (CountMyPositions() >= Max_Open_Positions) return;

    // Execute with Bomb priority
    if (bomb.valid) {
        ExecuteBomb(bomb);
        return;
    }

    if (bullet.valid && IsPortfolioRiskFree()) {
        ExecuteBullet(bullet);
    }
}
```

---

## Next Steps

1. Begin Phase 1 implementation using Codex
2. Implement each module with error handling
3. Test incrementally at each phase
4. Backtest all three modes
5. Forward test on demo account

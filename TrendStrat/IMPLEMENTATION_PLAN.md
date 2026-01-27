# TrendStratATR_cs.mq5 - Comprehensive Bug Fix Plan

## Analysis Summary

| Source | Issues Found |
|--------|--------------|
| Gemini Brainstorm | 20 issues |
| Code Reviewer Agent | 25 issues |
| Security Auditor Agent | 23 vulnerabilities |
| Codex GPT | 6 critical findings |

**After deduplication: 35+ unique issues identified**

---

## Target Metrics (From PRD Section 1)

| Metric | Target | Description |
|--------|--------|-------------|
| Sharpe Ratio | > 1.5 | Risk-adjusted return measure |
| Max Drawdown | < 10% | Maximum equity decline from peak |
| Win Rate | > 45% | Percentage of winning trades |
| Trades/Day | 1-2 max | 1 normal + 1 recovery if enabled |

---

## Module Structure (From PRD Section 4.2)

Target file organization for modular architecture:

```plaintext
/Include/TrendStratDeadband/
├── Enums.mqh                    // Signal types, market states, reason codes
├── Interfaces.mqh               // ISignalEngine, IMarketState, etc.
│
├── Core/
│   ├── Controller.mqh           // Main orchestrator
│   ├── BarClock.mqh             // New bar detection, prevents duplicate evaluation
│   ├── DataManager.mqh          // Multi-TF OHLCV data (M1/M15/H1)
│   └── Logger.mqh               // CSV audit trail with reason codes
│
├── Engines/
│   ├── SignalEngine.mqh         // TrendStrat Ichimoku + Candle logic
│   ├── SessionManager.mqh       // Session labels, rollover detection, 1-trade/day
│   ├── MarketStateEngine.mqh    // H1 regime detection, VWAP calculation
│   ├── DeadbandEngine.mqh       // M15 deadband filters (GREEN/YELLOW/RED)
│   ├── VolatilityEngine.mqh     // ATR calculations (Phase 1) / GARCH hooks (Phase 2)
│   ├── RiskEngine.mqh           // Position sizing, guards, cooldown state machine
│   ├── ExecutionEngine.mqh      // Order placement with slippage/spread guards
│   └── PositionManager.mqh      // Open position tracking, time stops, break-even
│
└── UI/
    └── Dashboard.mqh            // On-chart status display

/Experts/
└── TrendStratDeadband.mq5       // Main EA file
```

---

## Functional Requirements Summary (From PRD Section 5)

### 5.1 Signal Engine (TrendStrat Core)

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-01 | Ichimoku Cloud Analysis | M1 timeframe (Tenkan=9, Kijun=26, Senkou=52). Bullish: Price above cloud AND Tenkan > Kijun |
| FR-02 | Candle Pattern Recognition | 3-bar sequence analysis with body ratio calculations. Guard all divisions |
| FR-03 | Signal Confidence Score | Output 0.0-1.0 based on cloud thickness, Tenkan/Kijun separation, candle strength. Min threshold: 0.6 |
| FR-04 | ATR Bounds Check | Only generate signals when ATR within configured bounds |

### 5.2 Deadband Engine (Phase 8)

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-05 | VWAP Deadband | RED if within VWAP ± k×ATR, YELLOW if within 1.5× band, else GREEN |
| FR-06 | Mid-Range Deadband | RED if price near H1 range midpoint |
| FR-07 | Equilibrium Detection | RED if compression ratio < threshold AND overlap > threshold |
| FR-08 | Combined Deadband Decision | FinalState = MAX(all states), RED > YELLOW > GREEN |

### 5.3 Volatility Engine

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-09 | ATR Calculation Fix | Cache handle, use CopyBuffer, release in OnDeinit |
| FR-10 | Volatility Scaling Factor | PositionScale = VolTarget / max(VolForecast, VolFloor), clamp to min/max |

### 5.4 Risk Engine

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-11 | Position Sizing | RiskMoney = Equity × RiskPercent, Lots = Risk / (StopPoints × MoneyPerPoint) |
| FR-12 | Cooldown State Machine | States: NORMAL → RECOVERY → COOLDOWN. Replaces Martingale |
| FR-13 | Daily Loss Limit | Block all trades if drawdown > DailyLossLimitPct |
| FR-14 | Trade Frequency Limit | MaxTradesPerDay enforcement (1 = no recovery, 2 = allows recovery) |

### 5.5 Execution Guards

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-15 | Spread Guard | Block if spread > MaxSpreadPoints |
| FR-16 | Rollover Guard | Block during rollover window |
| FR-17 | Volatility Shock Guard | Block if bar range > ShockMult × ATR |
| FR-18 | Session Filter | Block outside allowed sessions (London/NY) |

### 5.6 Order Management

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-19 | Order Placement | Market orders, SL/TP at entry, normalize to symbol digits |
| FR-20 | Position Tracking | Track by MagicNumber, persist via GlobalVariables |
| FR-21 | Exit Management | ATR-based SL (1.5×), R-multiple TP, Time stop after N bars, optional break-even at 1R |

### 5.7 Mini Neck Breaker (Optional)

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-22 | NB Mode Selection | NB_DISABLED (standard sizing) or NB_MINI (2-stage progression) |
| FR-23 | NB State Machine | Stage 1 (0.01) → Win → Stage 2 (0.03) → Win → Cycle complete → Reset |
| FR-24 | NB Lot Calculation | LotSize = NB_Stage1_Lots × pow(Multiplier, Stage-1) |
| FR-25 | NB Trade Result Processing | Win: advance stage or complete cycle. Loss: full reset |
| FR-26 | NB Integration with Cooldown | Cooldown takes precedence, NB does not bypass guards |
| FR-27 | NB State Persistence | GlobalVariables for Stage, ConsecutiveWins, CyclesCompleted |

### 5.8 Walk-Forward Optimization

| FR | Requirement | Description |
|----|-------------|-------------|
| FR-28 | WFO Configuration | IS=4 weeks, OOS=1 week, MinISTrades=20, WFE target 0.7-1.3 |
| FR-29 | Optimizable Parameters | RiskRewardRatio [1.5-2.5], atrSLMultiplier [1.0-2.0], TradeHour [7-22] |
| FR-30 | NB Lot Scaling | When NB+WFO: Stage2Lots = Stage1 × Multiplier × (BaseRR/OptimizedRR) |

---

## Configuration Parameters (From PRD Section 6)

### 6.1 Signal Engine
```mql5
input ENUM_TIMEFRAMES TF_Signal = PERIOD_M1;      // Signal timeframe
input int Ichimoku_Tenkan = 9;                    // Tenkan period
input int Ichimoku_Kijun = 26;                    // Kijun period
input int Ichimoku_Senkou = 52;                   // Senkou period
input double MinSignalConfidence = 0.6;           // Min confidence to trade
input int AnalysisBars = 3;                       // Candles to analyze
```

### 6.2 Deadband Engine
```mql5
input bool EnableVWAPDeadband = true;
input double VWAP_k_ATR = 0.5;                    // VWAP band width
input bool EnableMidDeadband = true;
input double Mid_k_ATR = 0.3;                     // Mid-range band width
input bool EnableEquilibriumFilter = true;
input double Eq_CompressionThreshold = 0.5;
input double Eq_OverlapThreshold = 0.7;
```

### 6.3 Volatility & Sizing
```mql5
input ENUM_TIMEFRAMES TF_ATR = PERIOD_M15;        // ATR timeframe
input int ATR_Period = 14;
input double RiskPercentPerTrade = 1.0;           // % equity risked
input double VolTarget = 0.001;                   // Target volatility
input double ScaleMin = 0.5;                      // Min position scale
input double ScaleMax = 2.0;                      // Max position scale
```

### 6.4 Stops & Exits
```mql5
input double SL_ATR_Mult = 1.5;                   // SL in ATR multiples
input double RiskRewardRatio = 2.0;               // TP = SL * RR [OPTIMIZED WEEKLY]
input double RecoveryRRBoost = 0.15;              // Recovery R:R boost (15%)
input bool TimeStop_Enable = true;
input int TimeStop_Bars = 60;                     // Close after N M1 bars
input bool BreakEven_Enable = true;
input double BreakEven_Trigger_R = 1.0;           // Move SL after 1R profit
```

### 6.5 Risk Guards
```mql5
input double MaxSpreadPoints = 20;
input double ShockMult = 3.0;                     // Block if bar > 3x ATR
input int MaxTradesPerDay = 2;                    // 1 = no recovery, 2 = allows recovery
input double DailyLossLimitPct = 3.0;             // -3% = stop trading
input int LossStreakLimit = 2;                    // Cooldown after 2 losses
input int CooldownBars = 60;                      // 60 M1 bars = 1 hour
```

### 6.6 Sessions
```mql5
input int LondonStart = 8;                        // GMT hour
input int LondonEnd = 16;
input int NYStart = 13;
input int NYEnd = 21;
input int RolloverStart = 21;
input int RolloverEnd = 22;
```

### 6.7 Mini Neck Breaker
```mql5
enum ENUM_NB_MODE {
    NB_DISABLED = 0,      // Standard % Risk Sizing (default)
    NB_MINI = 1           // 2-Stage Mini Neck Breaker
};
input ENUM_NB_MODE NeckBreakerMode = NB_DISABLED;
input double NB_Stage1_Lots = 0.01;
input double NB_Stage2_Multiplier = 3.0;
input int NB_CyclesBeforeTakeProfit = 2;
input bool NB_ResetOnDailyLoss = true;
input bool NB_RespectDeadbandScaling = false;
```

### 6.8 Walk-Forward Optimization
```mql5
input bool EnableWFO = true;
input int WFO_IS_Weeks = 4;
input int WFO_OOS_Weeks = 1;
input int WFO_MinISTrades = 20;
input int TradeHourMin = 7;
input int TradeHourMax = 22;
input bool NB_ScaleToRR = true;
input double NB_BaseRR = 2.0;
```

---

## CSV Log Format (From PRD Section 7.1)

Each decision cycle logs:
```csv
timestamp,symbol,tf,session,spread,atr,vwap,vwap_lower,vwap_upper,
range_high,range_low,range_mid,compression,overlap,is_equilibrium,
deadband_state,signal_direction,signal_confidence,vol_scale,
lots_final,sl_points,tp_points,decision_code,ticket,
nb_mode,nb_stage,nb_consecutive_wins,nb_cycles_completed,nb_event,
wfo_is_weeks,optimized_rr,optimized_atr_mult,optimized_trade_hour,
nb_rr_adjustment,nb_adjusted_stage2_lots
```

---

## Cooldown State Machine (From PRD FR-12)

Replaces dangerous Martingale recovery with controlled cooldown:

```
States: NORMAL, COOLDOWN, RECOVERY

NORMAL:
    Trade normally
    On loss: IF MaxTradesPerDay >= 2, transition to RECOVERY (same day)
             ELSE wait until next day

COOLDOWN:
    Block all trades
    Duration: CooldownBars OR until next session
    Log: "COOLDOWN_BLOCK"
    After duration: transition to RECOVERY

RECOVERY:
    Allow recovery trade SAME DAY with:
      - 50% position size
      - R:R = OptimizedRR × (1 + RecoveryRRBoost)
        e.g., If week's optimized RR=1.8 → Recovery RR=2.07 (1.8 × 1.15)
    On first win: transition to NORMAL
    On loss: transition to COOLDOWN (block rest of day)
```

**Trade Flow with MaxTradesPerDay = 2:**
```
Trade 1 (NORMAL) → WIN  → Done for day (TradesToday = 1)
Trade 1 (NORMAL) → LOSS → Recovery allowed (TradesToday = 1)
Trade 2 (RECOVERY) → WIN/LOSS → Done for day (TradesToday = 2)
```

---

## Decision Flow Pseudocode (From PRD Section 12)

```python
def on_new_bar():
    # 1. Fetch multi-TF data
    data_m1 = DataManager.get_rates(PERIOD_M1, 100)
    data_m15 = DataManager.get_rates(PERIOD_M15, 50)
    data_h1 = DataManager.get_rates(PERIOD_H1, 24)

    # 2. Check H1 Regime (Future: MarketStateEngine)
    regime = MarketStateEngine.get_regime(data_h1)
    if regime == REGIME_RANGING:
        Logger.log(REGIME_BLOCK)
        return

    # 3. Check M15 Deadbands (GREEN/YELLOW/RED)
    deadband_result = DeadbandEngine.check(data_m15)
    if deadband_result.state == RED:
        Logger.log(deadband_result.reason)
        return

    position_modifier = 1.0 if deadband_result.state == GREEN else 0.5

    # 4. Check Cooldown State Machine
    cooldown_state = RiskEngine.get_cooldown_state()
    if cooldown_state == COOLDOWN:
        Logger.log(COOLDOWN_BLOCK)
        return
    if cooldown_state == RECOVERY:
        position_modifier *= 0.5

    # 5. Check All Guards
    guard_result = RiskEngine.check_guards()
    if guard_result.is_blocked:
        Logger.log(guard_result.reason)
        return

    # 6. Get M1 Signal
    signal = SignalEngine.get_signal(data_m1)
    if signal.direction == SIGNAL_NONE:
        Logger.log(SIGNAL_NONE)
        return

    if signal.confidence < MinConfidence:
        Logger.log(SIGNAL_LOW_CONF)
        return

    # 7. Calculate Position Size
    vol_forecast = VolatilityEngine.get_atr(data_m15)
    position_scale = RiskEngine.get_vol_scale(vol_forecast)
    position_scale *= position_modifier  # Apply deadband + cooldown modifiers
    lots = RiskEngine.calculate_lots(signal.stop_distance, position_scale)

    # 8. Execute Trade
    result = ExecutionEngine.open_trade(signal.direction, lots)
    Logger.log(ORDER_SENT if result.success else ORDER_FAILED, result)

    # 9. Update Cooldown State if Loss
    if result.is_closed and result.profit < 0:
        RiskEngine.record_loss(result.profit)
```

---

## Acceptance Criteria (From PRD Section 10)

The EA is accepted when:

| # | Criterion | Verification |
|---|-----------|--------------|
| 1 | **No Future Leak** | Entry decisions use only closed bars (bar index >= 1) |
| 2 | **Deadband Compliance** | Trades blocked inside RED zones, reduced in YELLOW |
| 3 | **Position Sizing** | Lots calculated correctly with inverse vol scaling |
| 4 | **Guard Enforcement** | All guards (spread, shock, rollover, session) active |
| 5 | **Daily Limit** | Trading stops at configured daily loss limit |
| 6 | **No Martingale** | Recovery mode completely removed, replaced with cooldown |
| 7 | **Full Audit Trail** | Every decision logged with reason codes |
| 8 | **Clean Compile** | No errors, minimal warnings |
| 9 | **Tester Compatibility** | Runs in Strategy Tester without external dependencies |

---

## Risk Comparison (From PRD Section 11)

| Risk Factor | Original TrendStrat | TrendStrat Deadband | With NB_MINI |
|-------------|---------------------|---------------------|--------------|
| Choppy Market Trades | HIGH (no filter) | LOW (equilibrium filter) | LOW (unchanged) |
| Oversized Positions | HIGH (fixed %) | LOW (vol-scaled + deadband) | SAFE (max 3x, 2 stages) |
| Loss Spirals | CRITICAL (Martingale) | LOW (cooldown state machine) | LOW (simple reset) |
| Spread Slippage | HIGH (no guard) | LOW (spread guard) | LOW (unchanged) |
| Rollover Gaps | HIGH (no filter) | LOW (rollover block) | LOW (unchanged) |
| News Spikes | HIGH (no detection) | LOW (shock guard) | LOW (unchanged) |
| Position Compounding | N/A | N/A | SAFE (max 3x, 2 stages) |
| Max Single-Cycle Loss | Equity-based | Equity-based | $12 FIXED |
| Recovery Mechanism | Martingale (risky) | Cooldown time-based | Simple reset to Stage 1 |

---

## CRITICAL ISSUES (Fix Immediately) - DEEP ANALYSIS

### 1. iATR() Returns Handle, Not Value (SHOWSTOPPER) 🔴

**Lines:** 764, 990
**Impact:** ALL SL/TP/volume calculations use GARBAGE DATA (handle integers instead of ATR prices)

**Broken Code:**
```mql5
// Line 764 (Recovery Mode - Sell):
double atrValue = iATR(Symbol(), AnalysisPeriod, atrPeriod);  // Returns handle like 123456!

// Line 990 (Normal Trade Mode):
double atrValue = iATR(Symbol(), AnalysisPeriod, atrPeriod);  // Same bug!
```

**What Actually Happens:**
- `iATR()` returns an **indicator handle** (large integer like 123456)
- This handle is stored in a `double` variable
- All subsequent calculations use this garbage value
- A stop loss that should be 15 pips becomes 123,456 pips!

**Correct Pattern EXISTS in Code (but unused!):**
```mql5
// Lines 283-303 - SafeATR() function
double SafeATR(string symbol, ENUM_TIMEFRAMES timeframe, int period, int shift = 0) {
    static int atrHandle = INVALID_HANDLE;
    if(atrHandle == INVALID_HANDLE) {
        atrHandle = iATR(symbol, timeframe, period);  // Get handle once
        if(atrHandle == INVALID_HANDLE) {
            Print("Failed to create ATR handle. Error:", GetLastError());
            return 0.0;
        }
    }

    double atrValues[1];
    if(CopyBuffer(atrHandle, 0, shift, 1, atrValues) < 1) {  // Extract actual value
        Print("Failed to copy ATR data. Error:", GetLastError());
        return 0.0;
    }

    return atrValues[0];  // Return the actual ATR value
}
```

**Fix:** Replace `iATR()` calls with `SafeATR()` or implement proper handle → value extraction.

---

### 2. Division by Zero in Volume Calculations (8 LOCATIONS) 🔴

**Lines:** 822, 832, 917, 927, 1034, 1045, 1123, 1134

**All 8 Vulnerable Locations:**
| Line | Context | Formula |
|------|---------|---------|
| 822 | Recovery Sell (ATR bound=true) | `volume = risk / (atrValue * 10 * atrSLMultiplier * tickval)` |
| 832 | Recovery Sell (ATR bound=false) | Same formula |
| 917 | Recovery Buy (ATR bound=true) | Same formula |
| 927 | Recovery Buy (ATR bound=false) | Same formula |
| 1034 | Normal Sell (ATR bound=true) | Same formula |
| 1045 | Normal Sell (ATR bound=false) | Same formula |
| 1123 | Normal Buy (ATR bound=true) | Same formula |
| 1134 | Normal Buy (ATR bound=false) | Same formula |

**Division by Zero Scenarios:**
| Variable | Can Be Zero? | Cause |
|----------|--------------|-------|
| `atrValue` | YES | Bug #1 aside, ATR can be 0 in flat markets |
| `tickval` | YES | `SymbolInfoDouble()` returns 0 on error |
| `atrSLMultiplier` | Unlikely | Input parameter |
| `risk` | YES | `getRiskAmount()` returns 0 if balance = 0 |

**Current Validation (INSUFFICIENT):**
- Only `atrValue` checked against bounds when `USE_ATR_BOUND=true`
- NO validation when `USE_ATR_BOUND=false`
- NO validation for `tickval` or `risk`

**Fix:**
```mql5
double denominator = atrValue * 10 * atrSLMultiplier * tickval;
if(denominator <= 0 || risk <= 0) {
    Print("Invalid volume params: ATR=", atrValue, " TickVal=", tickval, " Risk=", risk);
    return;
}
volume = risk / denominator;
```

---

### 3. Division by Zero in CandleDoji() 🔴

**Line:** 215
**Impact:** NaN propagation through all candle analysis

**Broken Code (Lines 198-218):**
```mql5
void CandleDoji(DecisionCandle &candle) {
    double bodySize   = MathAbs(candle.open - candle.close);
    double candleSize = MathAbs(candle.high - candle.low);

    if(candleSize == 0) {
        candle.isdoji = true;
    }                              // NO RETURN - Falls through!

    else if(bodySize / candleSize < MinBodySizePercent) {
        candle.isdoji = true;
    }

    else {
        candle.isdoji = false;
    }

    candle.bodyRatio = bodySize / candleSize;  // LINE 215 - CRASH when candleSize=0!
}
```

**Execution Path When candleSize == 0:**
1. Line 203: `if(candleSize == 0)` → TRUE
2. Line 204: `candle.isdoji = true` → Sets flag
3. Lines 205-213: else-if/else skipped
4. **Line 215: EXECUTES ANYWAY** → `0 / 0` = NaN!

**Fix:**
```mql5
void CandleDoji(DecisionCandle &candle) {
    double bodySize   = MathAbs(candle.open - candle.close);
    double candleSize = MathAbs(candle.high - candle.low);

    if(candleSize == 0) {
        candle.isdoji = true;
        candle.bodyRatio = 0.0;
        return;  // EARLY EXIT - prevents division
    }

    candle.bodyRatio = bodySize / candleSize;  // Safe now
    candle.isdoji = (candle.bodyRatio < MinBodySizePercent);
}
```

---

### 4. Dead Code - Expression Has No Effect (Line 814) 🟠

**Line:** 814
**Compiler Warning:** "expression has no effect"

**Broken Code (Lines 810-820):**
```mql5
                    } else {

                        openPrice + (atrValue * 10 * point * atrSLMultiplier);  // LINE 814 - DEAD!

                        tp = openPrice - (atrValue * 10 * atrSLMultiplier * RecoveryRiskRewardRatio * point);

                        sl = openPrice + (atrValue * 10 * point * atrSLMultiplier);  // LINE 818 - Duplicate
```

**What Happened:**
- Line 814 calculates a value but **doesn't assign it to anything**
- The result is computed and immediately discarded
- Line 818 does the same calculation AND assigns to `sl`
- This was likely a copy-paste error or incomplete edit

**Fix:** Delete line 814 entirely (it's redundant with line 818).

---

### 5. Recovery Mode Ticket Mismatch (ORDER vs POSITION) 🔴

**Lines:** 1083, 1172 (set) → 1244 (compare)
**Impact:** Recovery mode never triggers correctly - ticket comparison always fails

**Where normalTradeTicket is SET:**
```mql5
// Line 1083 (SELL trade):
trade.Sell(volume, Symbol(), 0, sl, tp, comment);
normalTradeTicket = trade.ResultOrder();  // Gets ORDER ticket

// Line 1172 (BUY trade):
trade.Buy(volume, Symbol(), 0, sl, tp, comment);
normalTradeTicket = trade.ResultOrder();  // Gets ORDER ticket
```

**Where normalTradeTicket is COMPARED:**
```mql5
// Lines 1239-1244 (OnTradeTransaction):
ulong posID = HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);  // Gets POSITION ID
Print("PosID: ", posID);
Print("Normal trade ticket: ", normalTradeTicket);

if(normalTradeTicket == 0 || posID != normalTradeTicket) {  // MISMATCH!
```

**The MT5 Ticket Architecture:**
| Type | Function | Example Value |
|------|----------|---------------|
| ORDER ticket | `trade.ResultOrder()` | 12345678 |
| POSITION ID | `DEAL_POSITION_ID` | 87654321 |
| POSITION ticket | `PositionGetInteger(POSITION_TICKET)` | May differ |

**Why This Fails:**
- `ResultOrder()` returns the **entry order** ticket
- `DEAL_POSITION_ID` returns the **position identifier**
- These are NOT guaranteed to be the same in MT5
- The comparison `posID != normalTradeTicket` often fails even for the SAME trade

**Fix Options:**

**Option A: Use ResultDeal() after trade:**
```mql5
trade.Sell(volume, Symbol(), 0, sl, tp, comment);
if(trade.ResultRetcode() == TRADE_RETCODE_DONE) {
    normalTradeTicket = trade.ResultDeal();  // Deal ticket matches DEAL_TICKET
}
```

**Option B: Track position after execution:**
```mql5
trade.Sell(volume, Symbol(), 0, sl, tp, comment);
if(PositionSelect(_Symbol)) {
    normalTradeTicket = PositionGetInteger(POSITION_TICKET);
}
```

**Option C: Compare by symbol + magic + time (more robust):**
```mql5
// In OnTradeTransaction:
if(HistoryDealGetString(trans.deal, DEAL_SYMBOL) == _Symbol &&
   HistoryDealGetInteger(trans.deal, DEAL_MAGIC) == MAGIC_NUMBER) {
    // This is our trade
}
```

---

### 6. AnalysisPeriod Used as Minutes (ENUM Misuse) 🔴

**Lines:** 717, 720, 739, 741
**Impact:** Time calculations completely wrong for any timeframe except M1

**The ENUM_TIMEFRAMES Values:**
| Constant | Value | Meaning |
|----------|-------|---------|
| PERIOD_M1 | 1 | 1 minute |
| PERIOD_M5 | 5 | 5 minutes |
| PERIOD_M15 | 15 | 15 minutes |
| PERIOD_H1 | 16385 | 1 hour (NOT 60!) |
| PERIOD_H4 | 16388 | 4 hours |
| PERIOD_D1 | 16408 | 1 day |

**Broken Code:**
```mql5
// Line 717:
datetime analysisEndTime = todayTradeTime + analysisBars * AnalysisPeriod * 60;
// With PERIOD_M1 (1): 10 * 1 * 60 = 600 seconds = 10 minutes ✓
// With PERIOD_H1 (16385): 10 * 16385 * 60 = 9,831,000 seconds = 113 DAYS! ✗

// Line 739:
Print(todayTradeTime + 3 * 60 * AnalysisPeriod);

// Line 741:
if((currentTime >= todayTradeTime + 3 * 60 * AnalysisPeriod) && !signal) {
// With PERIOD_M1: 3 * 60 * 1 = 180 seconds = 3 minutes ✓
// With PERIOD_H1: 3 * 60 * 16385 = 2,949,300 seconds = 34 DAYS! ✗
```

**Why It "Works" Now:**
The default `AnalysisPeriod = PERIOD_M1` has value 1, so the math accidentally works. But change to any other timeframe and it breaks catastrophically.

**Fix:**
```mql5
// Use PeriodSeconds() which returns actual seconds for any timeframe
datetime analysisEndTime = todayTradeTime + analysisBars * PeriodSeconds(AnalysisPeriod);

// PeriodSeconds(PERIOD_M1) = 60
// PeriodSeconds(PERIOD_H1) = 3600
// PeriodSeconds(PERIOD_D1) = 86400
```

---

### 7. ATR × Point Double Conversion (32 LOCATIONS) 🔴

**Lines:** 814-832, 911-927, 1028-1045, 1117-1134
**Impact:** Stop losses/take profits shrunk by ~10,000x - ALL risk calculations broken

**The Fundamental Error:**
ATR returns values **already in price units** (e.g., 0.00145 for EUR/USD).
The code then multiplies by `point` (typically 0.00001), shrinking the value by 10,000x.

**Example:**
```
ATR = 0.00145 (14.5 pips)
Intended SL = 1.5 × ATR = 0.002175 (21.75 pips)

BROKEN: 0.00145 * 10 * 0.00001 * 1.5 = 0.0000002175 (0.02 pips!)
```

**All 32 Affected Calculations:**

| Block | Lines | Calculations Affected |
|-------|-------|----------------------|
| Recovery SELL | 814, 816, 818, 822, 826, 828, 832 | sl, tp, volume (×7) |
| Recovery BUY | 911, 913, 917, 921, 923, 927 | sl, tp, volume (×6) |
| Normal SELL | 1028, 1030, 1034, 1039, 1041, 1045 | sl, tp, volume (×6) |
| Normal BUY | 1117, 1119, 1123, 1128, 1130, 1134 | sl, tp, volume (×6) |

**Broken Pattern:**
```mql5
sl = openPrice + (atrValue * 10 * point * atrSLMultiplier);  // WRONG
tp = openPrice - (atrValue * 10 * atrSLMultiplier * RiskRewardRatio * point);  // WRONG
```

**Why The "* 10" Exists:**
Likely an attempt to convert ATR to "pips" (multiply by 10,000 for 5-digit pairs), but then multiplying by point (0.00001) cancels it out incorrectly.

**Correct Approaches:**

**Option A: ATR already in price units (simplest):**
```mql5
sl = openPrice + (atrValue * atrSLMultiplier);
tp = openPrice - (atrValue * atrSLMultiplier * RiskRewardRatio);
```

**Option B: Convert ATR to pips, then back to price:**
```mql5
double atrPips = atrValue / point;  // Convert to pips
sl = openPrice + (atrPips * point * atrSLMultiplier);  // Convert back
// But this is pointless - just use Option A
```

**Option C: If you MUST have the "* 10" for pip display:**
```mql5
// For 4-digit pairs (USDJPY): point = 0.01
// For 5-digit pairs (EURUSD): point = 0.00001
double pipValue = (Digits() == 3 || Digits() == 5) ? point * 10 : point;
sl = openPrice + (atrValue * atrSLMultiplier);  // Still don't use it in SL calc
Print("SL distance: ", (atrValue * atrSLMultiplier) / pipValue, " pips");  // For display only
```

---

## HIGH SEVERITY ISSUES

### 8. No Magic Number Set
**Location:** CTrade object never assigned magic number

**Fix in OnInit():**
```mql5
trade.SetExpertMagicNumber(123456);  // Use unique magic
```

---

### 9. Recovery BUY Uses Wrong RiskRewardRatio
**Line:** 913

```mql5
// BUG: Should use RecoveryRiskRewardRatio
tp = openPrice + (atrValue * 10 * atrSLMultiplier * RiskRewardRatio * point);
```

**Fix:**
```mql5
tp = openPrice + (atrValue * atrSLMultiplier * RecoveryRiskRewardRatio);
```

---

### 10. Trade Execution Not Verified
**Lines:** 868, 963, 1081, 1170

```mql5
trade.Sell(volume, Symbol(), 0, sl, tp, comment);
// No check if succeeded!
tradeTaken = true;  // Set even if trade failed
```

**Fix:**
```mql5
if(!trade.Sell(volume, Symbol(), 0, sl, tp, comment)) {
    Print("Trade failed: ", trade.ResultRetcodeDescription());
    return;
}
if(trade.ResultRetcode() != TRADE_RETCODE_DONE) {
    Print("Trade rejected: ", trade.ResultRetcode());
    return;
}
tradeTaken = true;
```

---

### 11. SYMBOL_DIGITS Used as Value Instead of Property ID
**Lines:** 401-402, 416-417, 431-432, 758-759, 992-993

```mql5
// BUG: SYMBOL_DIGITS is a property ID, not the digits value
candle1.senkoA = NormalizeDouble(ichi.SenkouSpanA(3), SYMBOL_DIGITS);
```

**Fix:**
```mql5
int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
candle1.senkoA = NormalizeDouble(ichi.SenkouSpanA(3), digits);
```

---

### 12. Static ATR Handle Never Released
**Lines:** 285-302

**Fix:** Create handle in OnInit(), release in OnDeinit():
```mql5
int g_atrHandle = INVALID_HANDLE;

int OnInit() {
    g_atrHandle = iATR(_Symbol, AnalysisPeriod, atrPeriod);
    if(g_atrHandle == INVALID_HANDLE) return INIT_FAILED;
    return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) {
    if(g_atrHandle != INVALID_HANDLE) IndicatorRelease(g_atrHandle);
}
```

---

### 13. RecoveryRiskRewardRatio Not an Input Parameter
**Line:** 40

```mql5
// Missing 'input' keyword
double RecoveryRiskRewardRatio = 2.0;
```

**Fix:**
```mql5
input double RecoveryRiskRewardRatio = 2.0;
```

---

### 14. No Maximum Loss Protection
**Impact:** Recovery mode can trigger indefinitely, unlimited losses possible

**Fix:** Add daily loss limit:
```mql5
input double MaxDailyLossPercent = 5.0;

// In OnTick:
double dailyLoss = AccountInfoDouble(ACCOUNT_BALANCE) - AccountInfoDouble(ACCOUNT_EQUITY);
if(dailyLoss > AccountInfoDouble(ACCOUNT_BALANCE) * MaxDailyLossPercent / 100) {
    Print("Daily loss limit reached - stopping");
    return;
}
```

---

### 15. State Not Persisted (Terminal Restart Issue)
**Impact:** If terminal restarts, EA forgets it traded today or is in recovery mode

**Fix:** Use GlobalVariables or file-based state persistence:
```mql5
GlobalVariableSet("TrendStrat_TradeTaken_" + _Symbol, tradeTaken);
GlobalVariableSet("TrendStrat_Recovery_" + _Symbol, searchRecoveryTrade);
```

---

### 16. Price Normalization Missing
**Lines:** SL/TP calculations

```mql5
// SL and TP not normalized - can cause "Invalid Price" errors
trade.Sell(volume, Symbol(), 0, sl, tp, comment);
```

**Fix:**
```mql5
sl = NormalizeDouble(sl, digits);
tp = NormalizeDouble(tp, digits);
```

---

### 17. Server Time vs Local Time Confusion
**Lines:** GetTodayTradeTime()

**Impact:** TradeHour input may be interpreted as server time, not local time

**Fix:** Document clearly or add GMT offset input parameter.

---

## MEDIUM SEVERITY ISSUES

### 18. Sunday Day Check Wrong
**Line:** 532

```mql5
case 7: return "Sunday";  // Wrong! day_of_week returns 0 for Sunday
```

**Fix:**
```mql5
case 0: return "Sunday";
```

---

### 19. Unused Parameters in AnalyzeCandles
**Line:** 388

```mql5
bool AnalyzeCandles(datetime startTime, datetime endTime, string dayType)
// startTime and endTime never used
```

---

### 20. Object Creation Every Tick
**Lines:** 625-637

**Fix:** Move to OnInit() or check existence first:
```mql5
if(ObjectFind(0, identifier) < 0) {
    ObjectCreate(0, identifier, OBJ_LABEL, 0, 0, 0);
}
```

---

### 21. atrSLMultiplier Not Validated
**Line:** 49

**Fix in OnInit():**
```mql5
if(atrSLMultiplier <= 0) {
    Print("atrSLMultiplier must be > 0");
    return INIT_PARAMETERS_INCORRECT;
}
```

---

### 22. Ichimoku Refresh Not Checked
**Line:** 621

```mql5
ichi.Refresh();  // Return value ignored
```

**Fix:**
```mql5
if(!ichi.Refresh()) {
    Print("Ichimoku refresh failed");
    return;
}
```

---

### 23. No Check for Data Availability
**Lines:** 394-437

**Fix:** Before accessing historical data:
```mql5
if(Bars(_Symbol, AnalysisPeriod) < 10) {
    Print("Insufficient bars");
    return false;
}
```

---

### 24. OrderCalcProfit Return Value Ignored
**Lines:** 856, 858, 951, 953, 1069, 1071, 1158, 1160

---

### 25. Hardcoded String Logic
**Multiple locations:** Using "green", "red", "Buy", "Sell" strings

**Fix:** Use enums for type safety:
```mql5
enum TRADE_DIRECTION { DIR_NONE, DIR_BUY, DIR_SELL };
enum CANDLE_COLOR { COLOR_GREEN, COLOR_RED };
```

---

## LOW SEVERITY ISSUES

### 26. Dead Code - Unused Functions
- `HaveOpenPositionForSymbol()` (lines 223-236)
- `CalculateVolatility()` (lines 241-280)
- `CalculateVolatilityRanges()` (lines 306-384)
- `DealTypeDescription()` (lines 1362-1403)
- Commented `GetRetcodeID()` (lines 1406-1510)

---

### 27. Unused Variable numTradingDays
**Line:** 69

---

### 28. Global Variable signal Declared Mid-File
**Line:** 614

---

### 29. 100+ Lines of Commented Code
**Impact:** Code clutter, maintenance burden

---

### 30. Magic Number "10" Unexplained
**Multiple locations:** `atrValue * 10 * ...`

**Fix:** Define constant:
```mql5
const int ATR_MULTIPLIER = 10;  // Explanation of purpose
```

---

### 31. Inconsistent Symbol() vs _Symbol Usage

---

### 32. ObjectSetString Wrong Parameter Count
**Line:** 631

---

### 33. Step-Function Risk Logic in getRiskAmount()
**Lines:** 582-612

Creates discontinuous risk jumps at balance thresholds.

---

### 34. Slippage/Deviation Set to 0
**Lines:** trade.Buy/Sell calls

**Fix:** Add input parameter for deviation.

---

### 35. ATR Bounds Not Validated
**Lines:** 27-29

```mql5
if(USE_ATR_BOUND && LOWER_ATR_BOUND >= UPPER_ATR_BOUND) {
    Print("Invalid ATR bounds");
    return INIT_PARAMETERS_INCORRECT;
}
```

---

## Files to Modify

| File | Changes Required |
|------|------------------|
| `TrendStratATR_cs.mq5` | ~35 bug fixes |
| `Include/Timer.mqh` | 1 fix (CopyTime error check) |

---

## Implementation Priority

### Phase 1: Critical (Before Any Trading)
1. Fix iATR() handle vs value issue
2. Fix ATR * point calculation error
3. Fix division by zero issues (4 locations)
4. Fix dead code line 814
5. Fix recovery mode ticket mismatch
6. Fix AnalysisPeriod timeframe calculation

### Phase 2: High (Before Production)
7. Add trade execution verification
8. Set magic number
9. Fix SYMBOL_DIGITS usage
10. Release indicator handles
11. Make RecoveryRiskRewardRatio an input
12. Add maximum loss protection
13. Fix recovery BUY RiskRewardRatio
14. Add price normalization

### Phase 3: Medium (Code Quality)
15-25. Validation, error handling, cleanup

### Phase 4: Low (Maintenance)
26-35. Dead code removal, refactoring

---

## Verification Plan

1. **Compile Test:** No errors, minimal warnings
2. **Visual Inspection:** Run on demo, verify SL/TP are reasonable
3. **Unit Tests:** Test each calculation function
4. **Strategy Tester:** Run optimization, verify results make sense
5. **Demo Trading:** Run live on demo for 1 week before real money

---

## Risk Assessment

| Before Fixes | After Fixes |
|--------------|-------------|
| **Financial Risk:** CRITICAL | LOW |
| **Code Quality:** 45/100 | 85/100 |
| **Production Ready:** NO | YES (after Phase 1-2) |

---

## Strategy V3 (Neck Breaker) - Mini Version Only

### Why Mini Neck Breaker?

The original 7-stage Neck Breaker requires 7 consecutive wins (0.78% probability at 50% WR) with high margin requirements at later stages. After analysis, we chose the **2-Stage Mini Neck Breaker** for:

- **25% success probability per cycle** (vs 0.78% for 7-stage)
- **Lower margin exposure** - max 0.03 lots vs 7.29 lots
- **Faster feedback loop** - expected success every ~7 trades vs ~254 trades
- **Practical for daily trading** - achievable targets without extreme drawdowns

See the **Mini Neck Breaker** section below for full implementation details.

### Neck Breaker Toggle System (Enable/Disable)

The Neck Breaker system will be **fully optional** with a master toggle and mode selector:

```mql5
//+------------------------------------------------------------------+
//| NECK BREAKER CONFIGURATION - All Optional via Toggle              |
//+------------------------------------------------------------------+
enum ENUM_NB_MODE {
    NB_DISABLED = 0,      // Disabled - Use standard position sizing
    NB_MINI = 1           // 2-Stage Mini Neck Breaker
};

input ENUM_NB_MODE NeckBreakerMode = NB_DISABLED;  // Neck Breaker Mode

// Mini Neck Breaker settings (only when NeckBreakerMode == NB_MINI)
input double NB_Stage1_Lots = 0.01;              // Stage 1: Initial lot size
input double NB_Stage2_Multiplier = 3.0;         // Stage 2: Lot multiplier (3x)
input int NB_CyclesBeforeTakeProfit = 2;         // Cycles before banking profit
input bool NB_ResetOnDailyLoss = true;           // Reset on daily loss limit
input bool NB_RespectDeadbandScaling = false;    // Apply YELLOW 0.5x to NB lots
```

### How Toggle Works in Trade Logic

```mql5
//+------------------------------------------------------------------+
//| Calculate position size - respects toggle setting                 |
//+------------------------------------------------------------------+
double CalculateVolume() {
    // Check if Neck Breaker is enabled
    switch(NeckBreakerMode) {
        case NB_DISABLED:
            // Use standard ATR-based position sizing
            return CalculateStandardVolume();

        case NB_MINI:
            // Use 2-stage Mini Neck Breaker
            return CalculateMiniNBLot();
    }
    return CalculateStandardVolume();  // Fallback
}

//+------------------------------------------------------------------+
//| Handle trade result - respects toggle setting                     |
//+------------------------------------------------------------------+
void HandleTradeResult(bool isWin) {
    switch(NeckBreakerMode) {
        case NB_DISABLED:
            // Standard behavior - no stage tracking
            break;

        case NB_MINI:
            HandleMiniNBResult(isWin);
            break;
    }
}
```

### UI Display When Enabled

```mql5
//+------------------------------------------------------------------+
//| Show current Neck Breaker status on chart                         |
//+------------------------------------------------------------------+
void DisplayNBStatus() {
    if(NeckBreakerMode == NB_DISABLED) {
        Comment("Position Sizing: Standard ATR-based");
        return;
    }

    string mode = "Mini (2-stage)";
    string status = StringFormat(
        "=== NECK BREAKER: %s ===\n"
        "Current Stage: %d\n"
        "Current Lot: %.2f\n"
        "Consecutive Wins: %d\n"
        "%s",
        mode,
        currentStage,
        CalculateVolume(),
        consecutiveWins,
        (NeckBreakerMode == NB_MINI) ?
            StringFormat("Cycles Completed: %d/%d", cycleCount, NB_CyclesBeforeReset) : ""
    );
    Comment(status);
}
```

### Toggle Behavior Summary

| NeckBreakerMode | Position Sizing | Stage Tracking | Recovery Mode |
|-----------------|-----------------|----------------|---------------|
| `NB_DISABLED` (default) | Standard % risk | No | Uses existing |
| `NB_MINI` | 2-stage compound | Yes (1-2) + cycles | Replaced by NB |

### Important: Mutual Exclusion with Recovery Mode

When Neck Breaker is enabled, it **replaces** the existing recovery mode logic:

```mql5
// In trade decision logic:
if(NeckBreakerMode != NB_DISABLED) {
    // Neck Breaker handles its own loss recovery via stage reset
    // Skip traditional recovery mode
    searchRecoveryTrade = false;
}
```

---

## Mini Neck Breaker (2-Stage Conservative Variant)

### User Requirement
- **Maximum 2 consecutive wins** per cycle (vs original 7)
- **2 cycles of 2 consecutive wins** as target pattern (4 total wins)
- Much more achievable probability profile
- Lower margin requirements, faster feedback

### Lot Progression (2-Stage Maximum)

| Stage | Lot Size | Win Profit* | Cumulative Profit |
|-------|----------|-------------|-------------------|
| 1     | 0.01     | $6          | $6                |
| 2     | 0.03     | $18         | $24               |
| CYCLE COMPLETE | - | -        | Take profit, start next cycle |

*Assuming 60 pip TP, $1 per pip per 0.01 lot

### Probability Comparison

| Scenario | Original (7 wins) | 3-Stage (3 wins) | **2-Stage (2 wins)** |
|----------|-------------------|------------------|----------------------|
| P(success per cycle) at 50% WR | 0.78% | 12.5% | **25%** |
| P(success per cycle) at 40% WR | 0.16% | 6.4% | **16%** |
| Expected trades until success | 254 | 14 | **7** |
| Profit per cycle | $6,558 | $78 | **$24** |
| Max lot exposure | 7.29 lots | 0.09 lots | **0.03 lots** |

### "2 Cycles of 2 Wins" Target Pattern

```
CYCLE 1:
┌─────────┐    ┌─────────┐    ┌───────────────┐
│ Stage 1 │───▶│ Stage 2 │───▶│ CYCLE DONE    │
│ 0.01 lot│ W  │ 0.03 lot│ W  │ +$24 profit   │
└─────────┘    └─────────┘    └───────────────┘
    +$6            +$18

CYCLE 2:
┌─────────┐    ┌─────────┐    ┌───────────────┐
│ Stage 1 │───▶│ Stage 2 │───▶│ TAKE PROFIT   │
│ 0.01 lot│ W  │ 0.03 lot│ W  │ Full reset    │
└─────────┘    └─────────┘    └───────────────┘
    +$6            +$18

═══════════════════════════════════════════════
TOTAL: 4 trades, 4 wins, $48 profit
═══════════════════════════════════════════════
```

### Probability of Complete Success (2 cycles x 2 wins = 4 consecutive)

| Win Rate | P(4 consecutive) | Expected Attempts |
|----------|------------------|-------------------|
| 50% | 6.25% (1 in 16) | ~25 trades |
| 45% | 4.1% (1 in 24) | ~38 trades |
| 40% | 2.56% (1 in 39) | ~62 trades |

### Loss Scenarios at Each Stage

| Loss at Stage | Total Lost | Recovery Trades Needed |
|---------------|------------|------------------------|
| Stage 1 (0.01)| $3         | 1 Stage 1 win          |
| Stage 2 (0.03)| $9 + $3 = $12 | 2 Stage 1 wins      |

### Why 2-Stage is Superior

1. **Lower Risk**: Max exposure 0.03 lots vs 0.09 (3-stage) or 7.29 (original)
2. **Faster Feedback**: Know success/failure in 2 trades, not 3 or 7
3. **Higher Win Probability**: 25% per cycle vs 12.5% (3-stage) or 0.78% (original)
4. **Manageable Recovery**: Max loss $12, recoverable in 2 trades
5. **Lower Margin**: Suitable for smaller accounts

### Implementation (MQL5)

```mql5
//+------------------------------------------------------------------+
//| Mini Neck Breaker Configuration (see PRD Section 6.7)             |
//+------------------------------------------------------------------+
// Uses ENUM_NB_MODE from toggle system above
// NB_Stage1_Lots = 0.01
// NB_Stage2_Multiplier = 3.0
// NB_CyclesBeforeTakeProfit = 2

// State tracking (persisted via GlobalVariables)
int    NB_CurrentStage = 1;        // Current stage (1-2)
int    NB_CyclesCompleted = 0;     // Completed cycles
int    NB_ConsecutiveWins = 0;     // Wins in current attempt

//+------------------------------------------------------------------+
//| Calculate lot size for Mini Neck Breaker                          |
//+------------------------------------------------------------------+
double CalculateMiniNBLot() {
    double baseLots = NB_Stage1_Lots;

    if(NB_CurrentStage == 1) {
        return baseLots;
    }

    // Stage 2 with optional R:R scaling
    double adjustedMultiplier = NB_Stage2_Multiplier;
    if(NB_ScaleToRR && EnableWFO) {
        double rrAdjustment = NB_BaseRR / RiskRewardRatio;
        adjustedMultiplier *= rrAdjustment;
    }

    return baseLots * adjustedMultiplier;
}

//+------------------------------------------------------------------+
//| Handle trade result for Mini Neck Breaker                         |
//+------------------------------------------------------------------+
void HandleMiniNBResult(bool isWin) {
    if(isWin) {
        NB_ConsecutiveWins++;

        if(NB_CurrentStage < 2) {
            // Advance to Stage 2
            NB_CurrentStage++;
            Print("NB_WIN_ADVANCE: Stage ", NB_CurrentStage);
        } else {
            // Cycle complete (2 consecutive wins)
            NB_CyclesCompleted++;
            Print("NB_CYCLE_WIN: Cycle ", NB_CyclesCompleted, " complete!");

            if(NB_CyclesCompleted >= NB_CyclesBeforeTakeProfit) {
                Print("NB_CYCLE_COMPLETE: Taking profit after ", NB_CyclesCompleted, " cycles");
                NB_FullReset();
            } else {
                // Reset for next cycle
                NB_CurrentStage = 1;
                NB_ConsecutiveWins = 0;
            }
        }
    } else {
        // Any loss = full reset
        Print("NB_RESET_LOSS at Stage ", NB_CurrentStage);
        NB_FullReset();
    }

    // Persist state via GlobalVariables
    NB_SaveState();
}

//+------------------------------------------------------------------+
//| Full reset of Mini Neck Breaker state                             |
//+------------------------------------------------------------------+
void NB_FullReset() {
    NB_CurrentStage = 1;
    NB_CyclesCompleted = 0;
    NB_ConsecutiveWins = 0;
}

//+------------------------------------------------------------------+
//| Persist state via GlobalVariables                                 |
//+------------------------------------------------------------------+
void NB_SaveState() {
    GlobalVariableSet("NB_Stage_" + _Symbol, NB_CurrentStage);
    GlobalVariableSet("NB_Cycles_" + _Symbol, NB_CyclesCompleted);
    GlobalVariableSet("NB_Wins_" + _Symbol, NB_ConsecutiveWins);
}

//+------------------------------------------------------------------+
//| Restore state on EA restart                                       |
//+------------------------------------------------------------------+
void NB_LoadState() {
    if(GlobalVariableCheck("NB_Stage_" + _Symbol)) {
        NB_CurrentStage = (int)GlobalVariableGet("NB_Stage_" + _Symbol);
        NB_CyclesCompleted = (int)GlobalVariableGet("NB_Cycles_" + _Symbol);
        NB_ConsecutiveWins = (int)GlobalVariableGet("NB_Wins_" + _Symbol);
    }
}
```

### Key Differences from Original Neck Breaker

| Aspect | Original (7-stage) | **Mini (2-stage)** |
|--------|-------------------|---------------------|
| Max consecutive wins | 7 | **2 per cycle** |
| Profit target per cycle | $6,558 | **$24** |
| P(reaching target) @50% WR | 0.78% | **25%** |
| Risk per failure | Up to $3,279 at Stage 7 | **Max $12 at Stage 2** |
| Recovery from max loss | ~1,093 Stage 1 wins | **2 Stage 1 wins** |
| Margin requirement | Very high (7.29 lots) | **Low (0.03 lots)** |
| Psychological stress | Extreme | **Minimal** |

### Recommendation

The 2-Stage Mini Neck Breaker is **the safest option** because:
1. **25% success rate per cycle** (vs 0.78% original) - highly achievable
2. **$12 max loss** (vs $3,279) - recoverable in 2 trades
3. **Minimal margin** - Stage 2 (0.03 lot) vs Stage 7 (7.29 lots)
4. **Instant feedback** - Know success/failure in 2 trades

**Target scenario with 2 cycles of 2 wins:**
- 4 trades total (2 wins + 2 wins)
- Profit: $48
- P(4 consecutive wins) at 50% WR = 6.25%
- Expected trades until success: ~25 trades

### Mini Neck Breaker Mathematical Analysis (From PRD Section 14)

#### Probability Model
```
P(Complete 1 Cycle) = WinRate × WinRate = WinRate²

At 50% WR: P(cycle) = 0.5 × 0.5 = 25%
At 45% WR: P(cycle) = 0.45 × 0.45 = 20.25%
At 40% WR: P(cycle) = 0.4 × 0.4 = 16%

P(2 Cycles) = WinRate⁴
At 50% WR: P(2 cycles) = 0.5⁴ = 6.25%
```

#### Profit & Loss Scenarios (Assuming 30 pip SL, 60 pip TP, 1:2 R:R)
| Stage | Lot Size | Win Profit | Loss Amount |
|-------|----------|------------|-------------|
| Stage 1 | 0.01 | $6 | -$3 |
| Stage 2 | 0.03 | $18 | -$9 |

**Cycle Outcomes at 50% WR:**
| Outcome | Probability | Net Profit |
|---------|-------------|------------|
| Win-Win (cycle complete) | 25% | +$24 |
| Win-Loss (reset) | 25% | -$3 |
| Loss (Stage 1 reset) | 50% | -$3 |

#### Expected Value Calculation
```
E[Cycle] = P(Win-Win) × $24 + P(Win-Loss) × (-$3) + P(Loss) × (-$3)
         = 0.25 × $24 + 0.25 × (-$3) + 0.50 × (-$3)
         = $6 - $0.75 - $1.50
         = +$3.75 per cycle attempt

At 50% WR with 1:2 R:R, expected value per cycle = +$3.75
```

#### Breakeven Win Rate
```
For the 2-stage Mini NB to be profitable:
WR > √(1/9) ≈ 33.3% (with 1:2 R:R)

For conservative margin, target: WR > 40% minimum
```

#### NB Lot Scaling Formula (When WFO Enabled)
```mql5
double GetAdjustedNBLots(int stage) {
    double baseLots = NB_Stage1_Lots;
    if(stage == 1) return baseLots;  // Stage 1 never scales

    // Stage 2 scales with R:R adjustment
    double rrAdjustment = NB_BaseRR / RiskRewardRatio;
    double adjustedMultiplier = NB_Stage2_Multiplier * rrAdjustment;
    double stage2Lots = baseLots * adjustedMultiplier;

    // Normalize to broker lot step
    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    return MathFloor(stage2Lots / lotStep) * lotStep;
}
```

| Optimized R:R | Adjustment | Stage 2 Lots | Win-Win Profit | Breakeven WR |
|---------------|------------|--------------|----------------|--------------|
| 1.5 | 1.33x | 0.040 | ~$22.50 | 40.0% |
| 2.0 (baseline) | 1.00x | 0.030 | $24.00 | 33.3% |
| 2.5 | 0.80x | 0.024 | ~$25.50 | 28.6% |

---

## Updated Implementation Priority

### Phase 0: Prerequisites (NEW)
- Complete Phase 1 & 2 bug fixes first
- Validate strategy edge in Strategy Tester
- Confirm win rate > 50% before Neck Breaker consideration

### Phase 5: OnTester Optimization (RECOMMENDED)
- Add helper functions (LogisticScore, SmoothPenalty, CalcTradeStdDev, CalcDownsideDeviation)
- Replace fake SQN with real Van Tharp formula
- Add Sortino and Calmar metrics
- Replace hard floors with smooth penalties
- Rebalance weights to reduce metric correlation
- Add max consecutive loss penalty

### Phase 6: Neck Breaker Integration (OPTIONAL)
- Add toggle input parameter (ENUM_NB_MODE)
- Implement 2-stage Mini Neck Breaker
- Add stage persistence via GlobalVariables
- Add margin safety checks
- Test extensively on demo

### Phase 7: Walk-Forward Optimization Integration
- Add `EnableWFO` toggle and WFO configuration parameters
- Implement weekly parameter optimization: RiskRewardRatio, atrSLMultiplier, TradeHour
- Add NB Lot Scaling with Variable R:R (when NB_MINI + WFO enabled)
- Add WFO reason codes (70-75) for logging
- Update Dashboard UI with WFO status panel
- Implement WFE (Walk-Forward Efficiency) tracking
- Add parameter persistence between optimization runs

### Phase 8: Deadband Framework Integration
Implements the multi-timeframe deadband filter system from PRD Section 5.2. TrendStrat acts as M1 signal engine, Deadband provides M15/H1 regime validation.

#### 8.1 Configuration Parameters
```mql5
// Deadband Master Toggle
input bool EnableDeadband = true;              // Enable deadband filtering

// VWAP Deadband (FR-05)
input double VWAP_K_Factor = 0.5;              // VWAP band width (k × ATR)
input double VWAP_Extended_Mult = 1.5;         // Extended band multiplier for YELLOW zone
input int    VWAP_Lookback = 20;               // VWAP calculation period (bars)

// Mid-Range Deadband (FR-06)
input double MidRange_K_Factor = 0.3;          // Mid-range band width (k × ATR)
input int    MidRange_Lookback = 48;           // Range lookback (H1 bars)

// Equilibrium Detection (FR-07)
input double Equilibrium_Compression_Thresh = 0.7;  // Compression ratio threshold
input double Equilibrium_Overlap_Thresh = 0.6;      // Candle overlap threshold
input int    Equilibrium_Lookback = 12;             // Lookback bars for detection

// Session Filters (FR-18)
input bool   AllowAsianSession = false;        // Trade during Asian session
input bool   AllowLondonSession = true;        // Trade during London session
input bool   AllowNYSession = true;            // Trade during NY session

// Rollover Guard (FR-16)
input int    RolloverStartHour = 21;           // Rollover start hour (server time)
input int    RolloverEndHour = 22;             // Rollover end hour (server time)

// Volatility Shock Guard (FR-17)
input double ShockMult = 3.0;                  // Block if bar range > ShockMult × ATR
```

#### 8.2 Deadband State Enum
```mql5
enum ENUM_DEADBAND_STATE {
    DB_GREEN = 0,    // Full position size allowed
    DB_YELLOW = 1,   // Reduced position (50%)
    DB_RED = 2       // Trade blocked
};
```

#### 8.3 Implementation Tasks

**Task 8.3.1: VWAP Calculation Module**
- Implement VWAP proxy using M15 typical price × volume
- Calculate upper/lower bands: VWAP ± (VWAP_K_Factor × ATR_M15)
- Extended bands at 1.5× width for YELLOW zone
- Cache values on each M15 bar close

**Task 8.3.2: Mid-Range Deadband**
- Calculate H1 range: Highest(High, lookback) - Lowest(Low, lookback)
- Compute range midpoint
- Create mid-band: Midpoint ± (MidRange_K_Factor × ATR_M15)
- Return RED if price within mid-band

**Task 8.3.3: Equilibrium Detection**
- Calculate compression ratio: (HighestHigh - LowestLow) / ATR
- Calculate average candle overlap score
- Return RED if both thresholds exceeded (compression zone)

**Task 8.3.4: Session Manager**
- Detect current session (Asian/London/NY/Overlap)
- Check session allowance flags
- Block trades outside allowed sessions (SESSION_BLOCK)

**Task 8.3.5: Rollover Guard**
- Check if current time within rollover window
- Block trades during rollover (ROLLOVER_BLOCK)

**Task 8.3.6: Volatility Shock Guard**
- Compare last bar range to ATR × ShockMult
- Block if shock detected (SHOCK_BLOCK)

**Task 8.3.7: Combined Deadband Decision**
```mql5
ENUM_DEADBAND_STATE GetDeadbandState() {
    // Individual states
    ENUM_DEADBAND_STATE vwapState = GetVWAPDeadbandState();
    ENUM_DEADBAND_STATE midState = GetMidRangeDeadbandState();
    ENUM_DEADBAND_STATE eqState = GetEquilibriumState();
    ENUM_DEADBAND_STATE rollState = IsInRollover() ? DB_RED : DB_GREEN;
    ENUM_DEADBAND_STATE sessionState = IsSessionAllowed() ? DB_GREEN : DB_RED;
    ENUM_DEADBAND_STATE shockState = IsVolatilityShock() ? DB_RED : DB_GREEN;

    // RED > YELLOW > GREEN (take worst state)
    ENUM_DEADBAND_STATE finalState = MathMax(vwapState,
        MathMax(midState, MathMax(eqState,
            MathMax(rollState, MathMax(sessionState, shockState)))));

    return finalState;
}
```

**Task 8.3.8: Position Size Modifier**
```mql5
double GetDeadbandSizeMultiplier() {
    ENUM_DEADBAND_STATE state = GetDeadbandState();
    switch(state) {
        case DB_GREEN:  return 1.0;   // Full size
        case DB_YELLOW: return 0.5;   // Half size
        case DB_RED:    return 0.0;   // Blocked
    }
    return 0.0;
}
```

**Task 8.3.9: Integration with OnTick()**
- Call GetDeadbandState() before signal evaluation
- If RED: Log reason code and skip trade
- If YELLOW: Apply 0.5× position multiplier
- If GREEN: Proceed with full size

#### 8.4 Reason Codes for Deadband
| Code | Reason | Description |
|------|--------|-------------|
| 10 | VWAP_DEADBAND_RED | Price within VWAP ± k×ATR band |
| 11 | VWAP_DEADBAND_YELLOW | Price in extended VWAP band (50% size) |
| 12 | MID_DEADBAND | Price near range midpoint |
| 13 | EQUILIBRIUM_BLOCK | High compression + overlap detected |
| 14 | ROLLOVER_BLOCK | Within rollover window |
| 15 | SESSION_BLOCK | Outside allowed trading sessions |
| 21 | SHOCK_BLOCK | Bar range > ShockMult × ATR |

#### 8.5 Testing Requirements
1. Verify VWAP calculation matches manual calculation
2. Test each deadband component individually (unit tests)
3. Backtest with deadband enabled vs disabled
4. Confirm position sizing respects YELLOW 50% reduction
5. Validate all reason codes log correctly

---

## MVP Implementation Roadmap (From PRD Section 9)

### Phase 1: MVP (4-6 weeks) - Pure MQL5

#### Week 1-2: Critical Bug Fixes
- [ ] Fix iATR handle vs value issue (cache handle, use CopyBuffer)
- [ ] Guard all divisions with non-zero denominator checks
- [ ] Strip dead code paths for deterministic workflow
- [ ] Remove Martingale recovery entirely
- [ ] Release indicator handles in OnDeinit

#### Week 2-4: Core Architecture
- [ ] Scaffold PRD module interfaces (even if some methods stubbed)
- [ ] Refactor TrendStrat into SignalEngine module
- [ ] Implement DataManager with multi-TF support (M1/M15/H1)
- [ ] Build SessionManager with 1-trade/day enforcement
- [ ] Build DeadbandEngine (VWAP + Mid + Equilibrium + GREEN/YELLOW/RED)
- [ ] Build VolatilityEngine (ATR-based, hooks ready for GARCH)
- [ ] Build RiskEngine (sizing + all guards + cooldown state machine)
- [ ] Implement Logger with CSV output and reason codes

#### Week 5-6: Testing
- [ ] Basic Dashboard (text-based)
- [ ] Comprehensive testing in Strategy Tester
- [ ] Validate no future-bar leakage
- [ ] Verify deadband blocking works correctly

#### Mini Neck Breaker Integration (Optional)
- [ ] Add `ENUM_NB_MODE` and NB input parameters to configuration
- [ ] Implement `NBStateMachine` class with stage/cycle tracking
- [ ] Add NB state persistence via GlobalVariables
- [ ] Integrate NB lot calculation into RiskEngine (respect mode toggle)
- [ ] Add NB event logging (reason codes 60-65)
- [ ] Update Dashboard with NB status panel (conditional display)
- [ ] Test NB state recovery after terminal restart
- [ ] Validate NB does not interfere when `NB_DISABLED`

### Phase 2: Enhanced Risk (2-3 weeks)
- [ ] Python bridge for MT5 (stable IPC, non-blocking)
- [ ] GARCH volatility forecasting (replaces simple ATR)
- [ ] Dynamic deadband thresholds based on regime
- [ ] Enhanced Dashboard with visual risk map
- [ ] Walk-forward optimization integration

### Phase 3: Advanced Features (Future)
- [ ] Multi-symbol correlation veto (e.g., DXY check for EURUSD)
- [ ] ML-based regime classification
- [ ] Portfolio-level exposure management
- [ ] News calendar integration
- [ ] TCN model for signal augmentation (from PRD2)

---

## Final Recommendation

**DO NOT integrate Neck Breaker until:**
1. All 7 critical bugs are fixed
2. All 10 high-severity issues resolved
3. Strategy Tester confirms positive edge (win rate > 50%)
4. Demo testing validates fixes work correctly

The current EA has fundamental calculation errors that make any position sizing discussion premature. Fix the foundation first.

---

## Reason Codes (Logging & Audit Trail)

Every trade decision logs a reason code for full audit trail. Aligned with PRD Section 7.

| Code | Reason | Description |
|------|--------|-------------|
| 10 | VWAP_DEADBAND_RED | Price within VWAP ± k*ATR band |
| 11 | VWAP_DEADBAND_YELLOW | Price in extended VWAP band (50% size) |
| 12 | MID_DEADBAND | Price near range midpoint |
| 13 | EQUILIBRIUM_BLOCK | High compression + overlap detected |
| 14 | ROLLOVER_BLOCK | Within rollover window |
| 15 | SESSION_BLOCK | Outside allowed trading sessions |
| 20 | SPREAD_BLOCK | Spread exceeds MaxSpreadPoints |
| 21 | SHOCK_BLOCK | Bar range > ShockMult × ATR |
| 30 | DAILY_LOSS_BLOCK | Daily loss limit hit |
| 31 | TRADE_COUNT_BLOCK | MaxTradesPerDay reached |
| 32 | COOLDOWN_BLOCK | In cooldown state |
| 33 | RECOVERY_MODE | Recovery trade with boosted R:R |
| 40 | SIGNAL_NONE | No signal generated |
| 41 | SIGNAL_LOW_CONF | Signal confidence below threshold |
| 50 | ORDER_SENT | Trade executed successfully |
| 51 | ORDER_FAILED | Trade execution failed |
| 60 | NB_STAGE_1 | Mini NB at Stage 1 |
| 61 | NB_STAGE_2 | Mini NB at Stage 2 |
| 62 | NB_WIN_ADVANCE | Win - advancing stage |
| 63 | NB_RESET_LOSS | Loss - reset to Stage 1 |
| 64 | NB_CYCLE_WIN | Cycle completed with win |
| 65 | NB_CYCLE_COMPLETE | All cycles done - banking profit |
| 70 | WFO_PARAMS_LOADED | Walk-forward params loaded |
| 71 | WFO_OPTIMIZATION_RUN | Weekly optimization executed |
| 72 | WFO_PARAMS_UPDATED | New optimized params applied |
| 73 | WFO_NB_LOTS_SCALED | NB lots scaled for R:R |
| 74 | WFO_LOW_TRADE_COUNT | IS trade count below minimum |
| 75 | WFO_WFE_WARNING | Walk-forward efficiency warning |

---

## Walk-Forward Optimization - EA Configuration

Weekly walk-forward optimization determines optimal parameter values. Aligned with PRD FR-28 to FR-30.

### Configuration Parameters

```mql5
// Walk-Forward Configuration
input bool EnableWFO = true;                     // Enable walk-forward mode
input int WFO_IS_Weeks = 4;                      // In-sample period (weeks)
input int WFO_OOS_Weeks = 1;                     // Out-of-sample period (weeks)
input int WFO_MinISTrades = 20;                  // Minimum trades in IS

// TradeHour Constraints
input int TradeHourMin = 7;                      // Earliest trading hour (GMT)
input int TradeHourMax = 22;                     // Latest trading hour (GMT)

// Optimization Ranges (used by Strategy Tester)
// RiskRewardRatio: Start=1.5, Step=0.3, Stop=2.5 → [1.5, 1.8, 2.1, 2.4]
// atrSLMultiplier: Start=1.0, Step=0.25, Stop=2.0 → [1.0, 1.25, 1.5, 1.75, 2.0]
// TradeHour: Start=7, Step=1, Stop=22 → [7, 8, 9, ..., 22]

// NB Dynamic Scaling (when NB_MINI + WFO enabled)
input bool NB_ScaleToRR = true;                  // Scale NB lots to optimized R:R
input double NB_BaseRR = 2.0;                    // Reference R:R for NB calculations
```

### Optimizable Parameters

| Parameter | Range | Description |
|-----------|-------|-------------|
| RiskRewardRatio | [1.5, 1.7, 2.0, 2.3, 2.5] | TP distance relative to SL |
| atrSLMultiplier | [1.0, 1.25, 1.5, 1.75, 2.0] | SL distance as ATR multiple |
| TradeHour | [7-22] GMT | Trading hour constraint |

### Walk-Forward Efficiency (WFE)

```
WFE = OOS_Performance / IS_Performance

Acceptable Range: 0.7 - 1.3
- WFE < 0.5: Overfitting (IS results don't translate)
- WFE > 1.5: Luck (OOS unexpectedly better than IS)
```

---

## Recovery Mode with Boosted R:R

Recovery trades use a boosted R:R based on the optimized value. This replaces fixed RecoveryRiskRewardRatio.

### Configuration

```mql5
input double RecoveryRRBoost = 0.15;   // Recovery R:R boost (15%)
// Recovery RR = RiskRewardRatio * (1 + RecoveryRRBoost)
```

### How It Works

```
OptimizedRR = 1.8 (from weekly walk-forward)
RecoveryRR = 1.8 × (1 + 0.15) = 2.07

This higher R:R helps offset the previous loss on a day-to-day basis.
```

### Trade Flow with MaxTradesPerDay = 2

```
Trade 1 (NORMAL, RR=1.8) → WIN  → Done for day
Trade 1 (NORMAL, RR=1.8) → LOSS → Recovery allowed
Trade 2 (RECOVERY, RR=2.07, 50% size) → WIN/LOSS → Done for day
```

---

## NB Lot Scaling with Variable R:R

When `NB_ScaleToRR = true` and walk-forward optimization is enabled, NB lot sizes adjust dynamically to preserve expected value.

### The Problem

Mini NB math assumes fixed 1:2 R:R. When R:R is optimized weekly, expected profits change.

### The Solution

```mql5
// Calculate R:R adjustment factor
double rrAdjustment = NB_BaseRR / OptimizedRR;

// Scale Stage 2 multiplier to maintain expected profit
double adjustedMultiplier = NB_Stage2_Multiplier * rrAdjustment;
double stage2Lots = NB_Stage1_Lots * adjustedMultiplier;
```

### Examples

| Optimized R:R | Adjustment | Stage 2 Lots | Win-Win Profit |
|---------------|------------|--------------|----------------|
| 1.5 | 1.33x | 0.040 | ~$22.50 |
| 2.0 (baseline) | 1.00x | 0.030 | $24.00 |
| 2.5 | 0.80x | 0.024 | ~$25.50 |

---

## Dashboard UI Updates

When walk-forward optimization is enabled, the dashboard shows additional panels. Aligned with PRD Section 8.

### WFO Panel (when EnableWFO = true)

```
╠═══════════════════════════════════════════════════════╣
║ WALK-FORWARD: [ACTIVE]                                ║
║   IS Period: 4 weeks (Jan 6 - Feb 2)                  ║
║   Optimized R:R: 1.8                                  ║
║   Optimized ATR Mult: 1.5                             ║
║   Optimized Hour: 14:00 GMT                           ║
║   NB Lot Adjustment: 1.11x (Stage 2 = 0.033)          ║
╠═══════════════════════════════════════════════════════╣
```

### Full Dashboard Example

```
╔═══════════════════════════════════════════════════════╗
║     TRENDSTRAT DEADBAND EA v1.1                       ║
╠═══════════════════════════════════════════════════════╣
║ REGIME:     [TRENDING_UP]                             ║
║ DEADBAND:   [GREEN] ✓                                 ║
║ SIGNAL:     [BUY @ 0.72 conf]                         ║
║ VOLATILITY: [NORMAL] Scale: 1.2x                      ║
╠═══════════════════════════════════════════════════════╣
║ GUARDS:                                               ║
║   Spread: 12 pts [OK]                                 ║
║   Session: LONDON [OK]                                ║
║   Daily P/L: +0.8% [OK]                               ║
║   Trades Today: 0/2 [OK]                              ║
║   Cooldown: [NORMAL]                                  ║
╠═══════════════════════════════════════════════════════╣
║ POSITION SIZING: [NB_MINI]                            ║
║   Stage: 1 of 2                                       ║
║   Consecutive Wins: 1/2                               ║
║   Cycles Completed: 0/2                               ║
║   Next Lot: 0.01 → (0.03 on advance)                  ║
╠═══════════════════════════════════════════════════════╣
║ WALK-FORWARD: [ACTIVE]                                ║
║   Optimized R:R: 1.8 | ATR Mult: 1.5 | Hour: 14       ║
║   NB Adjustment: 1.11x                                ║
╚═══════════════════════════════════════════════════════╝
```

---

## Custom OnTester Optimization Function - Best Practices

### Multi-Agent Research Consensus

| Source | Key Recommendations |
|--------|---------------------|
| **Gemini Brainstorm** | Jackknife Stability, R²-Profit, Ulcer Index, Geometric Log-Utility |
| **Codex GPT** | Fix sigmoid calibration, add Sortino/Calmar, real SQN formula, smooth penalties |
| **Web Research** | Forward testing, limit parameters, look for stability clusters, R² criterion |

### Current Implementation Analysis (Lines 1279-1337)

**Strengths:**
- Uses Sigmoid normalization (prevents extreme outlier bias)
- Combines multiple metrics (Sharpe, Drawdown, Recovery, Profit Factor)
- Has trade count penalty (SQN-inspired multiplier)
- Hard floors for minimum viability

**Critical Flaws Identified:**

| Issue | Problem | Fix |
|-------|---------|-----|
| Sigmoid Calibration | k=2.0, midpoint=1.5 fixed - not calibrated to actual data | Use empirical percentiles per symbol |
| Missing Metrics | No Sortino, Calmar, Ulcer Index, skewness | Add downside-focused metrics |
| Fake SQN | Just a trade count ramp, not real SQN formula | Use `SQN = sqrt(n) * (avgTrade / stdTrade)` |
| Hard Floors | Cliff edges mislead optimizer | Use smooth penalties |
| Correlated Metrics | Sharpe and Recovery overlap | Check correlations, rebalance |
| Profit Factor Clip | Clipped to 0.5 before 10% weight = max 5% contribution | Use log-scaled normalization |

### Best Practice Metrics for Long-Term Robustness

#### Tier 1: Core Metrics (Must Include)
```
| Metric | Formula | Purpose |
|--------|---------|---------|
| Sharpe | (Return - Rf) / StdDev | Risk-adjusted return |
| Sortino | (Return - Rf) / DownsideDev | Penalizes only downside volatility |
| Max Drawdown % | MaxDD / Peak | Capital at risk |
| Recovery Factor | NetProfit / MaxDD | Profit quality |
```

#### Tier 2: Stability Metrics (Prevent Overfitting)
```
| Metric | Formula | Purpose |
|--------|---------|---------|
| R² of Equity | Linear regression fit | Rewards smooth curves |
| Ulcer Index | RMS of drawdown % | Penalizes depth + duration |
| SQN (real) | sqrt(n) * (E[r] / Std[r]) | Statistical significance |
| Calmar Ratio | CAGR / MaxDD | Annualized risk-adjusted |
```

#### Tier 3: Overfitting Prevention
```
| Metric | Formula | Purpose |
|--------|---------|---------|
| Outlier-Truncated PF | PF without top 10% trades | Removes lucky outliers |
| Jackknife Min | Min Sharpe across leave-one-out | Stability check |
| Odd/Even Correlation | Corr(equity_odd, equity_even) | Internal consistency |
| Max Consecutive Losses | From STAT_MAX_CONSECUTIVE_LOSS | Streak risk |
```

### Gemini's Top 5 Ideas (Ranked by Impact)

1. **Jackknife Stability Score (Impact: 5/5)**
   Calculate metric N times, removing 1 trade each time. Use MINIMUM value.
   *Perfect for 10-30 trade scenarios - penalizes strategies reliant on 1-2 lucky trades*

2. **Equity Linearity Index - R²-Profit (Impact: 4/5)**
   `R² * Profit Factor` - forces optimizer to seek steady growth, not jagged curves.

3. **Ulcerous Profit Ratio (Impact: 5/5)**
   `NetProfit / Ulcer Index` - penalizes long painful drawdown PERIODS, not just depth.

4. **Outlier-Truncated Profit Factor (Impact: 5/5)**
   Calculate PF after removing top 10% most profitable trades. Brutal stress test.

5. **Geometric Log-Utility Sum (Impact: 5/5)**
   `Sum(ln(1 + r_t))` - mathematically equivalent to Kelly Criterion, naturally penalizes volatility.

### Codex GPT's Technical Fixes

#### 1. Replace Fake SQN with Real Formula
```mql5
// WRONG (current):
double sqnMultiplier;
if(trades >= 30) sqnMultiplier = 1.0;
else sqnMultiplier = 0.5 + 0.5 * ((trades - 10.0) / 20.0);

// CORRECT (Van Tharp formula):
double avgTrade = netProfit / trades;
double stdTrade = CalcTradeStdDev();  // Welford algorithm
double sqn = (stdTrade > 0) ? MathSqrt(trades) * (avgTrade / stdTrade) : 0.0;
double sqnScore = 1.0 / (1.0 + MathExp(-0.8 * (sqn - 2.5)));  // Sigmoid
```

#### 2. Add Missing Metrics
```mql5
double CalcDownsideDeviation() {
    if(!HistorySelect(0, TimeCurrent())) return 0.0;
    int total = HistoryDealsTotal();
    double sum = 0.0;
    int count = 0;
    for(int i = 0; i < total; i++) {
        ulong ticket = HistoryDealGetTicket(i);
        if(HistoryDealGetInteger(ticket, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;
        double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
        if(profit < 0) { sum += profit * profit; count++; }
    }
    return (count > 0) ? MathSqrt(sum / count) : 0.0;
}

double sortino = (downside > 0) ? avgTrade / downside : 0.0;
double calmar = (maxDD > 0) ? netProfit / maxDD : 0.0;
```

#### 3. Smooth Penalties Instead of Hard Floors
```mql5
// WRONG (current):
if(trades < 5) return -1000.0;
if(netProfit <= 0) return -500.0;

// CORRECT (smooth):
double SmoothPenalty(double v, double minv, double maxv) {
    if(v <= minv) return 0.0;
    if(v >= maxv) return 1.0;
    double t = (v - minv) / (maxv - minv);
    return t * t * (3.0 - 2.0 * t);  // Smoothstep
}

double tradePenalty = SmoothPenalty(trades, 5.0, 200.0);
double profitPenalty = SmoothPenalty(netProfit, 0.0, 1000.0);
```

### Recommended Weight Allocation

Based on correlation analysis and overfitting prevention:

| Metric | Current Weight | **Recommended** | Reason |
|--------|---------------|-----------------|--------|
| Sharpe | 35% | **20%** | Correlates with Recovery |
| Sortino | 0% | **15%** | Downside-focused (NEW) |
| Drawdown | 30% | **15%** | Split with Calmar |
| Calmar | 0% | **15%** | Annualized version (NEW) |
| Recovery | 25% | **10%** | Correlates with Sharpe |
| Profit Factor | 10% | **10%** | Keep as-is |
| R² Equity | 0% | **10%** | Curve smoothness (NEW) |
| SQN (real) | 0% | **5%** | Statistical confidence (NEW) |

### Complete Revised OnTester Implementation

```mql5
//+------------------------------------------------------------------+
//| Helper: Logistic Sigmoid Scoring                                  |
//+------------------------------------------------------------------+
double LogisticScore(double value, double midpoint, double slope) {
    return 1.0 / (1.0 + MathExp(-slope * (value - midpoint)));
}

//+------------------------------------------------------------------+
//| Helper: Smooth Penalty (Hermite Smoothstep)                       |
//+------------------------------------------------------------------+
double SmoothPenalty(double value, double minVal, double maxVal) {
    if(value <= minVal) return 0.0;
    if(value >= maxVal) return 1.0;
    double t = (value - minVal) / (maxVal - minVal);
    return t * t * (3.0 - 2.0 * t);
}

//+------------------------------------------------------------------+
//| Helper: Calculate Trade Standard Deviation (Welford)              |
//+------------------------------------------------------------------+
double CalcTradeStdDev() {
    if(!HistorySelect(0, TimeCurrent())) return 0.0;
    int total = HistoryDealsTotal();
    double mean = 0.0, m2 = 0.0;
    int count = 0;
    for(int i = 0; i < total; i++) {
        ulong ticket = HistoryDealGetTicket(i);
        if(!HistoryDealSelect(ticket)) continue;
        if(HistoryDealGetInteger(ticket, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;
        double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
        double delta = profit - mean;
        mean += delta / ++count;
        m2 += delta * (profit - mean);
    }
    return (count > 1) ? MathSqrt(m2 / (count - 1)) : 0.0;
}

//+------------------------------------------------------------------+
//| Helper: Downside Deviation                                        |
//+------------------------------------------------------------------+
double CalcDownsideDeviation() {
    if(!HistorySelect(0, TimeCurrent())) return 0.0;
    int total = HistoryDealsTotal();
    double sum = 0.0;
    int count = 0;
    for(int i = 0; i < total; i++) {
        ulong ticket = HistoryDealGetTicket(i);
        if(!HistoryDealSelect(ticket)) continue;
        if(HistoryDealGetInteger(ticket, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;
        double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
        if(profit < 0.0) { sum += profit * profit; count++; }
    }
    return (count > 0) ? MathSqrt(sum / count) : 0.0;
}

//+------------------------------------------------------------------+
//| Custom Optimization - Multi-Objective Robust Scoring              |
//+------------------------------------------------------------------+
double OnTester() {
    //--- Base Statistics
    double sharpe       = TesterStatistics(STAT_SHARPE_RATIO);
    double recovery     = TesterStatistics(STAT_RECOVERY_FACTOR);
    double ddPercent    = TesterStatistics(STAT_BALANCE_DDREL_PERCENT);
    double profitFactor = TesterStatistics(STAT_PROFIT_FACTOR);
    double netProfit    = TesterStatistics(STAT_PROFIT);
    double maxDD        = TesterStatistics(STAT_BALANCE_DD);
    double trades       = TesterStatistics(STAT_TRADES);
    double maxConsLoss  = TesterStatistics(STAT_MAX_CONSECUTIVE_LOSS);

    //--- Derived Metrics
    double avgTrade     = (trades > 0) ? netProfit / trades : 0.0;
    double stdTrade     = CalcTradeStdDev();
    double downside     = CalcDownsideDeviation();
    double sortino      = (downside > 0) ? avgTrade / downside : 0.0;
    double calmar       = (maxDD > 0) ? netProfit / maxDD : 0.0;
    double sqn          = (stdTrade > 0) ? MathSqrt(trades) * (avgTrade / stdTrade) : 0.0;

    //--- NaN Protection
    if(!MathIsValidNumber(sharpe))    sharpe = 0;
    if(!MathIsValidNumber(ddPercent)) ddPercent = 100;
    if(!MathIsValidNumber(recovery))  recovery = 0;

    //--- Component Scores (Sigmoid normalized 0-1)
    double sharpeScore   = LogisticScore(sharpe, 1.5, 1.2);      // Mid 1.5, slope 1.2
    double sortinoScore  = LogisticScore(sortino, 2.0, 1.0);     // Mid 2.0
    double calmarScore   = LogisticScore(calmar, 1.5, 0.8);      // Mid 1.5
    double ddScore       = LogisticScore(-ddPercent, -15.0, 0.2);// Inverted, mid 15%
    double recoveryScore = LogisticScore(recovery, 1.5, 1.0);    // Mid 1.5
    double pfScore       = LogisticScore(MathLog(MathMax(profitFactor, 0.5)), MathLog(1.5), 3.0);
    double sqnScore      = LogisticScore(sqn, 2.5, 0.8);         // Mid 2.5 (good SQN)

    //--- Penalty Multipliers (smooth, not cliff edges)
    double tradePenalty  = SmoothPenalty(trades, 10.0, 150.0);   // Min 10, full at 150
    double streakPenalty = LogisticScore(-maxConsLoss, -5.0, 0.3);// Penalize >5 losses

    //--- Weighted Score (NEW: rebalanced, uncorrelated metrics)
    double baseScore = 0.20 * sharpeScore   +
                       0.15 * sortinoScore  +
                       0.15 * calmarScore   +
                       0.15 * ddScore       +
                       0.10 * recoveryScore +
                       0.10 * pfScore       +
                       0.10 * sqnScore      +
                       0.05 * streakPenalty;

    //--- Final Fitness with Statistical Confidence
    double fitness = baseScore * tradePenalty;

    return fitness;
}
```

### Key Improvements Over Current Implementation

| Aspect | Current | Improved |
|--------|---------|----------|
| Metrics | 4 (Sharpe, DD, Recovery, PF) | **8** (+ Sortino, Calmar, SQN, Streak) |
| SQN | Fake (trade count ramp) | **Real Van Tharp formula** |
| Penalties | Hard floors (-1000) | **Smooth Hermite curves** |
| Weights | 35/30/25/10 | **20/15/15/15/10/10/10/5** (balanced) |
| Sigmoid | Fixed k=2, mid=1.5 | **Metric-specific calibration** |
| Downside | Not measured | **Sortino via DownsideDeviation** |
| Correlation | Not checked | **Weights adjusted for orthogonality** |

### Sources

- [Creating Custom Criteria of Optimization - MQL5 Articles](https://www.mql5.com/en/articles/286)
- [Optimization Criteria - MQL5 Book](https://www.mql5.com/en/book/automation/tester/tester_criterion)
- [Over-optimization forum discussion](https://www.mql5.com/en/forum/326752)
- [Optimisation robustness and avoiding overfitting](https://www.mql5.com/en/forum/459197)

---

## Automated Walk-Forward Testing Framework

### Overview

Build an automated testing pipeline that:
1. Runs MT5 Strategy Tester via command-line (existing Python scripts)
2. Implements walk-forward optimization (2-week IS, 1-week OOS)
3. Filters forward trades based on regime matching
4. Generates consolidated performance reports

### Multi-Agent Consensus

| Agent | Key Recommendation |
|-------|-------------------|
| Claude | Use existing mt5_test_v2_forward.py as base, add regime module |
| Gemini | 15 ideas including "Nearest Neighbor" context search, regime stability veto |
| Codex GPT | 2-week IS with 1 trade/day = only ~10 trades - consider extending to 4-6 weeks |

---

### Sample Size Concern (CRITICAL)

| IS Period | Trading Days | Expected Trades | Statistical Reliability |
|-----------|--------------|-----------------|------------------------|
| 2 weeks | 10 | ~10 | LOW - high variance |
| 4 weeks | 20 | ~20 | MODERATE |
| 6 weeks | 30 | ~30 | ADEQUATE |

**Recommendation:** For M1 with 1 trade/day, extend IS to 4-6 weeks OR require consistency across 3+ rolling windows before accepting parameters.

---

### Regime Detection System

#### Existing Implementation (dateExtractor.py)
```python
# Current approach: ATR comparison between timeframes
# 15m_volatile: ATR_15m >= ATR_1H AND ATR_15m >= ATR_4H
# 1h_volatile: ATR_1H >= ATR_15m AND ATR_1H >= ATR_4H
```

#### Enhanced Regime Fingerprinting
```python
def compute_regime_fingerprint(rates_df, lookback_bars=1000):
    """
    Compute multi-dimensional regime fingerprint.
    Returns: dict with regime features and cluster label
    """
    # ATR Ratios (existing logic, extended)
    atr_15 = calculate_atr(rates_df, 15)
    atr_60 = calculate_atr(rates_df, 60)
    atr_240 = calculate_atr(rates_df, 240)

    features = {
        'atr_ratio_15_60': atr_15 / atr_60,
        'atr_ratio_60_240': atr_60 / atr_240,
        'volatility_level': categorize_atr(atr_60),  # low/medium/high
        'ichimoku_bias': calculate_ichimoku_trend(rates_df),  # -1 to +1
        'hurst_exponent': calculate_hurst(rates_df['close'], 100),  # trend vs mean-revert
    }

    # Assign cluster label
    features['regime_label'] = classify_regime(features)
    return features

def classify_regime(features):
    """
    Discrete regime classification based on features.
    """
    if features['volatility_level'] == 'high':
        if features['ichimoku_bias'] > 0.3:
            return 'HIGH_VOL_UPTREND'
        elif features['ichimoku_bias'] < -0.3:
            return 'HIGH_VOL_DOWNTREND'
        else:
            return 'HIGH_VOL_CHOPPY'
    elif features['volatility_level'] == 'low':
        return 'LOW_VOL_RANGE'
    else:
        if features['hurst_exponent'] > 0.55:
            return 'MED_VOL_TRENDING'
        else:
            return 'MED_VOL_MEAN_REVERT'
```

---

### Walk-Forward Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    WALK-FORWARD PIPELINE                         │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐  │
│  │ Window 1 │───▶│ Window 2 │───▶│ Window 3 │───▶│ Window N │  │
│  └──────────┘    └──────────┘    └──────────┘    └──────────┘  │
│       │               │               │               │          │
│       ▼               ▼               ▼               ▼          │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │                  IS OPTIMIZATION                         │    │
│  │  • Run MT5 Strategy Tester via INI                       │    │
│  │  • Extract top N parameter sets                          │    │
│  │  • Compute regime fingerprint                            │    │
│  │  • Store in results database                             │    │
│  └─────────────────────────────────────────────────────────┘    │
│                          │                                       │
│                          ▼                                       │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │                  OOS FORWARD TEST                        │    │
│  │  • Compute current regime fingerprint                    │    │
│  │  • Compare to IS regime (tolerance check)                │    │
│  │  • IF MATCH: Execute trades with optimized params        │    │
│  │  • IF MISMATCH: Skip/paper-trade only                    │    │
│  └─────────────────────────────────────────────────────────┘    │
│                          │                                       │
│                          ▼                                       │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │                  REPORTING                               │    │
│  │  • Track IS vs OOS performance                           │    │
│  │  • Calculate Walk-Forward Efficiency (WFE)               │    │
│  │  • Generate consolidated HTML/CSV reports                │    │
│  └─────────────────────────────────────────────────────────┘    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

### Window Configuration

#### Recommended Schedule (Weekly Rolling)
```
Window 1: IS [Week 1-4] → OOS [Week 5]
Window 2: IS [Week 2-5] → OOS [Week 6]
Window 3: IS [Week 3-6] → OOS [Week 7]
...
```

#### Date Format for mt5_test_v2_forward.py
```
# Format: IS_START - FORWARD_START - END
# Example with 4-week IS, 1-week OOS:
06.01.2025 - 03.02.2025 - 09.02.2025
13.01.2025 - 10.02.2025 - 16.02.2025
```

---

### Regime Matching Logic

```python
def should_trade_forward(is_regime, oos_regime, tolerance=0.2):
    """
    Determines if OOS regime matches IS regime within tolerance.

    Returns:
        bool: True if regimes match, False otherwise
        str: Reason for decision
    """
    # Hard match: same regime label
    if is_regime['regime_label'] == oos_regime['regime_label']:
        return True, "Exact regime match"

    # Soft match: similar features within tolerance
    feature_distance = calculate_regime_distance(
        is_regime, oos_regime,
        weights={'atr_ratio_15_60': 0.3, 'volatility_level': 0.4, 'ichimoku_bias': 0.3}
    )

    if feature_distance < tolerance:
        return True, f"Soft match (distance={feature_distance:.3f})"

    return False, f"Regime mismatch (distance={feature_distance:.3f})"
```

---

### Key Gemini Ideas to Implement

#### 1. Regime Stability Veto ("Bridge Test")
Check last 2 days of IS vs first day of OOS - if ATR shifts >20%, veto trading.

#### 2. Parameter Centroid Confidence
Use top 10% of optimization results, calculate parameter spread. High spread = unstable = skip.

#### 3. Rolling WFE Threshold
Track Walk-Forward Efficiency across last 5 windows. If WFE < 60%, pause live trading.

#### 4. Hour-of-Day Partitioning
Since EA trades at specific hour, partition regime analysis by session (Asian/London/NY).

---

### Implementation Files

| File | Purpose |
|------|---------|
| `walk_forward_runner.py` | Main orchestrator for walk-forward process |
| `regime_detector.py` | Regime fingerprinting and classification |
| `results_database.py` | SQLite storage for optimization results |
| `report_generator.py` | HTML/CSV report generation |
| `mt5_test_v2_forward.py` | MT5 Strategy Tester launcher (existing) |

---

### Report Format

```
┌─────────────────────────────────────────────────────────────────┐
│              WALK-FORWARD OPTIMIZATION REPORT                    │
├─────────────────────────────────────────────────────────────────┤
│ Strategy: TrendStratATR_cs                                       │
│ Symbol: EURUSD | Timeframe: M1                                   │
│ Date Generated: 2025-01-11                                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│ SUMMARY METRICS                                                  │
│ ──────────────                                                   │
│ Total Windows: 12                                                │
│ Aggregate IS Net Profit: $4,521                                  │
│ Aggregate OOS Net Profit: $1,847                                 │
│ Walk-Forward Efficiency: 40.8%                                   │
│ Regime Match Rate: 67%                                           │
│ OOS Trades Executed: 45 / 84 (54%)                              │
│                                                                  │
├─────────────────────────────────────────────────────────────────┤
│ WINDOW DETAILS                                                   │
├──────┬───────────────┬────────┬────────┬─────────┬──────────────┤
│ Win# │ IS Period     │ IS Net │ OOS Net│ WFE     │ Regime Match │
├──────┼───────────────┼────────┼────────┼─────────┼──────────────┤
│ 1    │ 01/06-02/02   │ $412   │ $127   │ 30.8%   │ YES          │
│ 2    │ 01/13-02/09   │ $385   │ $198   │ 51.4%   │ YES          │
│ 3    │ 01/20-02/16   │ $521   │ -$45   │ -8.6%   │ NO (skipped) │
│ ...  │ ...           │ ...    │ ...    │ ...     │ ...          │
└──────┴───────────────┴────────┴────────┴─────────┴──────────────┘
│                                                                  │
│ REGIME DISTRIBUTION                                              │
│ ──────────────────                                               │
│ HIGH_VOL_UPTREND:   3 windows (25%)                             │
│ MED_VOL_TRENDING:   5 windows (42%)                             │
│ LOW_VOL_RANGE:      2 windows (17%)                             │
│ HIGH_VOL_CHOPPY:    2 windows (16%)                             │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

### Implementation Priority for Testing Framework

#### Phase 1: Core Pipeline
1. Create `regime_detector.py` with ATR fingerprinting
2. Create `results_database.py` for SQLite storage
3. Modify `mt5_test_v2_forward.py` to extract regime during optimization

#### Phase 2: Walk-Forward Runner
4. Create `walk_forward_runner.py` orchestrator
5. Implement sliding window date generation
6. Add regime matching logic before OOS execution

#### Phase 3: Reporting
7. Create `report_generator.py` for HTML/CSV output
8. Add WFE calculation and trending analysis
9. Generate equity curves and performance charts

#### Phase 4: Advanced Features
10. Implement "Bridge Test" stability veto
11. Add parameter centroid confidence scoring
12. Implement rolling WFE threshold alerts

---

### Sources

- [Custom Walk Forward optimization in MetaTrader 5](https://www.mql5.com/en/articles/3279)
- [The Future of Backtesting: Walk Forward Analysis](https://www.pyquantnews.com/free-python-resources/the-future-of-backtesting-a-deep-dive-into-walk-forward-analysis)
- [Adaptive Volatility Analysis: Integrated ATR Model](https://www.researchgate.net/publication/389259579_Adaptive_Volatility_Analysis_An_Integrated_ATR_Model_for_Dynamic_Market_Conditions)
- [Volatility Regime Shifting: How to Spot the Shift](https://www.dozendiamonds.com/volatility-regime-shifting/)
- [GitHub: MetaTrader-5-AUTOMATED-TRADING-using-Python](https://github.com/Quantreo/MetaTrader-5-AUTOMATED-TRADING-using-Python)

---

## Van Tharp Methodology - Deep Dive

### Multi-Agent Research Consensus

| Source | Key Insights |
|--------|--------------|
| **Claude** | Mathematical foundation, implementation pitfalls |
| **Gemini Brainstorm** | 15 innovative variations (Log-N dampener, Monte Carlo SQN, Regime-specific SQN) |
| **Gemini Pro** | Complete methodology with MQL5 code examples |
| **Web Research** | Criticisms, biases, 100-trade adjustment |

---

### What is Van Tharp's SQN?

The **System Quality Number (SQN)** is a statistical measure developed by Van K. Tharp (introduced in 2008 in *The Definitive Guide to Position Sizing*) to evaluate trading system quality by measuring the relationship between profitability and consistency.

**Core Philosophy:** It's not just about *how much* you make, but *how consistently* you make it.

---

### The Exact Formula

```
SQN = √N × (Mean of R-Multiples / Standard Deviation of R-Multiples)

Where:
- N = Number of trades
- R-Multiple = Trade Profit / Initial Risk (1R)
- Mean = Average R-Multiple (Expectancy)
- StdDev = Volatility of returns
```

**Alternative expression:**
```
SQN = √N × Expectancy / σ(R)
```

---

### R-Multiples Concept

**R = Initial Risk** (the amount you're willing to lose on a trade)

| Trade Result | R-Multiple | Meaning |
|--------------|------------|---------|
| Win $300, Risk $100 | +3R | Made 3x your risk |
| Lose $100, Risk $100 | -1R | Lost exactly what you planned |
| Lose $50, Risk $100 | -0.5R | Lost half your planned risk |
| Win $150, Risk $100 | +1.5R | Made 1.5x your risk |

**Why R-Multiples matter:** They normalize performance across different trade sizes and instruments, allowing apples-to-apples comparison.

---

### SQN Scoring Brackets (Van Tharp's Scale)

| SQN Score | Grade | Assessment |
|-----------|-------|------------|
| < 1.6 | Poor | Below average, hard to trade |
| 1.6 - 1.9 | Below Average | Tradable but difficult psychologically |
| 2.0 - 2.4 | Average | Good starting point for mechanical systems |
| 2.5 - 2.9 | Good | Can be traded with confidence |
| 3.0 - 5.0 | Excellent | Robust, consistent performance |
| 5.1 - 6.9 | Superb | Rare, highly desirable |
| 7.0+ | Holy Grail | Exceptionally rare |

---

### Expectancy Formula

```
Expectancy = (Avg Win × Win Rate) + (Avg Loss × Loss Rate)

Or simply: Expectancy = Mean of all R-Multiples
```

**Example:**
- 60% win rate, average win = 2R
- 40% loss rate, average loss = -1R
- Expectancy = (2 × 0.6) + (-1 × 0.4) = 1.2 - 0.4 = **+0.8R**

This means for every $1 risked, you expect to make $0.80 on average.

---

### Relationship: Expectancy vs SQN

| Metric | Measures | Example |
|--------|----------|---------|
| **Expectancy** | *How much* you make per R | +0.8R |
| **SQN** | *How consistently* you make it | 3.5 |

**Two systems can have identical expectancy but different SQN:**
- System A: +0.8R expectancy, low variance → SQN 4.0
- System B: +0.8R expectancy, high variance → SQN 1.5

System A is superior because its profits are more predictable.

---

### Critical Limitation: The 100-Trade Cap

Van Tharp identified that SQN **inflates** for large sample sizes because √N grows unbounded.

**Solution:** Cap N at 100 trades:
```mql5
double adjustedN = MathMin(trades, 100);
double sqn = MathSqrt(adjustedN) * (meanR / stdDevR);
```

---

### Known Biases & Criticisms

| Bias | Problem | Affected Strategy Type |
|------|---------|----------------------|
| **Favors narrow distributions** | Low variance = higher score | Mean-reversion scalpers |
| **Penalizes fat tails** | Big wins increase StdDev | Trend-following systems |
| **Trade frequency bias** | More trades = higher √N | High-frequency strategies |
| **Ignores drawdown duration** | 6-month drawdown gets same score | Long-term systems |

---

### Gemini's Top 15 Innovations (Ranked)

#### Tier 1: Critical Improvements

1. **R-Skewness Filter** ⭐⭐⭐⭐⭐
   - Force SQN to zero if skewness is negative (Martingale detection)
   - Prevents toxic strategies from gaming the metric

2. **Monte Carlo SQN Cloud** ⭐⭐⭐⭐⭐
   - Run 1000 permutations, return 5th percentile SQN
   - Gives "worst-case" confidence interval

3. **SQN Degradation Coefficient** ⭐⭐⭐⭐⭐
   - Measure IS vs OOS SQN delta
   - A system with IS=7.0→OOS=2.0 is WORSE than IS=3.0→OOS=2.8

4. **Fat Tail Robust SQN** ⭐⭐⭐⭐
   - Replace StdDev with MAD (Median Absolute Deviation)
   - Stops penalizing trend-following systems for big wins

5. **Sleep Ratio (SQN / Max DD%)** ⭐⭐⭐⭐
   - Simple: SQN 7.0 with 60% DD → crushed score
   - "Quality per unit of terror"

#### Tier 2: Advanced Enhancements

6. **Log-N Dampener**
   - Replace √N with log(N) to level playing field across trade frequencies

7. **Elastic Position Sizer**
   - Use rolling 30-trade SQN to dynamically adjust risk

8. **Ulcer-SQN Hybrid**
   - Replace StdDev with Ulcer Index (drawdown depth + duration)

9. **Regime-Specific SQN Scorecard**
   - Calculate separate SQN per market regime

10. **Time-to-Recovery Weighted SQN**
    - Penalty factor based on max drawdown duration

#### Tier 3: Specialized Applications

11. Liquidity-Constrained SQN (stress-tested slippage)
12. Opportunity Cost SQN (capital efficiency)
13. Portfolio Matrix SQN (multi-instrument)
14. Fractal SQN Convergence (multi-timeframe)
15. SQN-RL Reward Function (reinforcement learning)

---

### Complete MQL5 Implementation

```mql5
//+------------------------------------------------------------------+
//| Van Tharp SQN Calculator with Improvements                        |
//+------------------------------------------------------------------+
#include <Math\Stat\Math.mqh>

// Global arrays for R-multiple tracking
double g_rMultiples[];
int    g_tradeCount = 0;

//+------------------------------------------------------------------+
//| Record trade result as R-Multiple                                 |
//+------------------------------------------------------------------+
void RecordTradeR(double profit, double initialRisk) {
    if(initialRisk <= 0) return;

    ArrayResize(g_rMultiples, g_tradeCount + 1);
    g_rMultiples[g_tradeCount] = profit / initialRisk;
    g_tradeCount++;
}

//+------------------------------------------------------------------+
//| Calculate Mean of R-Multiples (Expectancy)                        |
//+------------------------------------------------------------------+
double CalcExpectancy() {
    if(g_tradeCount == 0) return 0.0;

    double sum = 0.0;
    for(int i = 0; i < g_tradeCount; i++) {
        sum += g_rMultiples[i];
    }
    return sum / g_tradeCount;
}

//+------------------------------------------------------------------+
//| Calculate Standard Deviation of R-Multiples                       |
//+------------------------------------------------------------------+
double CalcRStdDev() {
    if(g_tradeCount < 2) return 0.0;

    double mean = CalcExpectancy();
    double sumSq = 0.0;

    for(int i = 0; i < g_tradeCount; i++) {
        double diff = g_rMultiples[i] - mean;
        sumSq += diff * diff;
    }

    return MathSqrt(sumSq / (g_tradeCount - 1));
}

//+------------------------------------------------------------------+
//| Calculate Median Absolute Deviation (Robust alternative)          |
//+------------------------------------------------------------------+
double CalcMAD() {
    if(g_tradeCount < 2) return 0.0;

    // Get median
    double sorted[];
    ArrayCopy(sorted, g_rMultiples);
    ArraySort(sorted);
    double median = sorted[g_tradeCount / 2];

    // Calculate absolute deviations from median
    double deviations[];
    ArrayResize(deviations, g_tradeCount);
    for(int i = 0; i < g_tradeCount; i++) {
        deviations[i] = MathAbs(g_rMultiples[i] - median);
    }
    ArraySort(deviations);

    return deviations[g_tradeCount / 2] * 1.4826;  // Scale factor for normal dist
}

//+------------------------------------------------------------------+
//| Calculate Skewness (for Martingale detection)                     |
//+------------------------------------------------------------------+
double CalcSkewness() {
    if(g_tradeCount < 3) return 0.0;

    double mean = CalcExpectancy();
    double stdDev = CalcRStdDev();
    if(stdDev == 0) return 0.0;

    double sumCubed = 0.0;
    for(int i = 0; i < g_tradeCount; i++) {
        double z = (g_rMultiples[i] - mean) / stdDev;
        sumCubed += z * z * z;
    }

    return sumCubed / g_tradeCount;
}

//+------------------------------------------------------------------+
//| STANDARD Van Tharp SQN                                            |
//+------------------------------------------------------------------+
double CalcSQN_Standard() {
    if(g_tradeCount < 30) return 0.0;

    double expectancy = CalcExpectancy();
    double stdDev = CalcRStdDev();

    if(stdDev == 0) return 0.0;

    // Apply 100-trade cap (Van Tharp recommendation)
    double adjustedN = MathMin(g_tradeCount, 100);

    return MathSqrt(adjustedN) * (expectancy / stdDev);
}

//+------------------------------------------------------------------+
//| ROBUST SQN (using MAD instead of StdDev)                          |
//+------------------------------------------------------------------+
double CalcSQN_Robust() {
    if(g_tradeCount < 30) return 0.0;

    double expectancy = CalcExpectancy();
    double mad = CalcMAD();

    if(mad == 0) return 0.0;

    double adjustedN = MathMin(g_tradeCount, 100);

    return MathSqrt(adjustedN) * (expectancy / mad);
}

//+------------------------------------------------------------------+
//| SLEEP RATIO: SQN / Max Drawdown %                                 |
//+------------------------------------------------------------------+
double CalcSleepRatio() {
    double sqn = CalcSQN_Standard();
    double ddPercent = TesterStatistics(STAT_BALANCE_DDREL_PERCENT);

    if(ddPercent <= 0) ddPercent = 0.01;  // Avoid division by zero

    return sqn / (ddPercent / 10.0);  // Normalize DD to 0-10 scale
}

//+------------------------------------------------------------------+
//| COMPLETE OnTester with Van Tharp Methodology                      |
//+------------------------------------------------------------------+
double OnTester() {
    //--- Build R-Multiples from history
    if(!HistorySelect(0, TimeCurrent())) return -1000.0;

    int deals = HistoryDealsTotal();
    for(int i = 0; i < deals; i++) {
        ulong ticket = HistoryDealGetTicket(i);
        if(HistoryDealGetInteger(ticket, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;

        double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
        double commission = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
        double swap = HistoryDealGetDouble(ticket, DEAL_SWAP);
        double netProfit = profit + commission + swap;

        // Estimate initial risk (you should track this properly in your EA)
        double sl = HistoryDealGetDouble(ticket, DEAL_SL);
        double openPrice = HistoryDealGetDouble(ticket, DEAL_PRICE);
        double volume = HistoryDealGetDouble(ticket, DEAL_VOLUME);

        // Calculate initial risk in money terms
        double initialRisk = MathAbs(openPrice - sl) * volume *
                            SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE) /
                            SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

        if(initialRisk > 0) {
            RecordTradeR(netProfit, initialRisk);
        }
    }

    //--- Validation: Minimum trades
    if(g_tradeCount < 30) return -500.0;

    //--- Skewness Filter (Martingale detection)
    double skewness = CalcSkewness();
    if(skewness < -0.5) {
        Print("WARNING: Negative skewness detected (", skewness, ") - possible Martingale");
        return -100.0;  // Reject toxic strategies
    }

    //--- Calculate metrics
    double sqnStandard = CalcSQN_Standard();
    double sqnRobust = CalcSQN_Robust();
    double sleepRatio = CalcSleepRatio();
    double expectancy = CalcExpectancy();

    //--- Log results
    PrintFormat("=== Van Tharp Analysis ===");
    PrintFormat("Trades: %d | Expectancy: %.2fR", g_tradeCount, expectancy);
    PrintFormat("SQN (Standard): %.2f | SQN (Robust): %.2f", sqnStandard, sqnRobust);
    PrintFormat("Sleep Ratio: %.2f | Skewness: %.2f", sleepRatio, skewness);

    //--- Grade the system
    string grade = "Poor";
    if(sqnStandard >= 7.0) grade = "Holy Grail";
    else if(sqnStandard >= 5.1) grade = "Superb";
    else if(sqnStandard >= 3.0) grade = "Excellent";
    else if(sqnStandard >= 2.5) grade = "Good";
    else if(sqnStandard >= 2.0) grade = "Average";
    else if(sqnStandard >= 1.6) grade = "Below Average";
    PrintFormat("System Grade: %s", grade);

    //--- Return composite score (weighted blend)
    double fitness = 0.50 * sqnRobust +      // Robust SQN (primary)
                     0.30 * sleepRatio +      // Risk-adjusted quality
                     0.20 * (expectancy * 10);// Expectancy bonus

    return fitness;
}
```

---

### Position Sizing Models (Van Tharp)

#### 1. Percent Risk Model (Most Common)
```mql5
double CalculateLotSize_PercentRisk(double riskPercent, double slPoints) {
    double accountEquity = AccountInfoDouble(ACCOUNT_EQUITY);
    double riskAmount = accountEquity * riskPercent / 100.0;

    double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
    double slMoney = slPoints * tickValue / tickSize;

    return NormalizeDouble(riskAmount / slMoney, 2);
}
```

#### 2. Percent Volatility Model (ATR-based)
```mql5
double CalculateLotSize_PercentVolatility(double riskPercent, double atrValue, double atrMultiplier) {
    double accountEquity = AccountInfoDouble(ACCOUNT_EQUITY);
    double riskAmount = accountEquity * riskPercent / 100.0;

    double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double slMoney = atrValue * atrMultiplier * tickValue;

    return NormalizeDouble(riskAmount / slMoney, 2);
}
```

---

### How This Applies to Our OnTester

| Current Issue | Van Tharp Fix |
|--------------|---------------|
| Fake SQN (trade count ramp) | Real SQN with R-Multiples |
| No R tracking | Track initial risk per trade |
| No skewness check | Add Martingale filter |
| Fixed StdDev | Option for MAD (robust) |
| No 100-trade cap | Cap N at 100 |
| Single score | Composite: SQN + Sleep Ratio + Expectancy |

---

### Sources

- [Van Tharp's SQN - IndexTrader](https://indextrader.com.au/van-tharps-sqn/)
- [System Quality Number - Forex Dominion](https://www.forexdominion.com/sqn-ratio-system-quality-number.html)
- [SQN Indicator - TradingView](https://www.tradingview.com/script/vTaMXYEn-SQN/)
- [SQN as Optimization Metric - WealthLab](https://www.wealth-lab.com/Discussion/Any-experience-with-Van-Tharp-39-s-System-Quality-Number-SQN-as-an-optimization-Metric-6442)
- [System Quality Number Medium Article](https://medium.com/@niclas_hummel/system-quality-number-sqn-cb04cf7e9ecd)

---

### Codex GPT-5 Recommendations (High Reasoning)

#### 1. Critical OnTester Implementation Issues

**Current Problem (Line 1279):**
The existing `OnTester()` blends Sharpe/DD/Recovery into a "SQN-like" multiplier but **never inspects trade-level R-multiples** - so it cannot qualify as Van Tharp SQN.

**MT5 OnTester Constraints:**
- Runs once per optimization pass on Tester agent thread
- Has no trading context
- Must finish fast
- Must call `HistorySelect()` for tested period
- Only work with closed deals (`HistoryDealGet...`)
- Open positions are undefined at that point

**Proper Implementation:**
```mql5
double OnTester() {
   if(!HistorySelect(0, TimeCurrent()))
      return -1e6; // no history -> reject run

   double sumR=0, sumSq=0;
   int trades = CollectRMultiples(sumR, sumSq);

   if(trades < 30) return -1000; // enforce robustness

   double mean = sumR / trades;
   double variance = (sumSq - sumR*mean) / (trades-1);
   if(variance <= 0) return -500;

   int capped = MathMin(trades, 100);  // Van Tharp 100-trade cap
   double sqn = MathSqrt(capped) * mean / MathSqrt(variance);

   return sqn;
}
```

---

#### 2. R-Multiples Pitfalls (CRITICAL)

| Pitfall | Problem | Fix |
|---------|---------|-----|
| **Ignoring costs** | Raw profit without commission/swap inflates R | Always include `DEAL_COMMISSION` + `DEAL_SWAP` |
| **Wrong unit** | Counting pips instead of account currency | Use money, not points |
| **Mixing partials** | Summing each deal doubles trade count | Aggregate by entry ticket |
| **Moving SL** | Using current SL distance, not initial | Capture SL at trade open |
| **Cash flows** | Deposits/balance ops pollute R sequence | Filter by `DEAL_TYPE` |

---

#### 3. Tracking Initial Risk (1R) Properly

**The Key:** Capture stop distance **the moment trade opens**, before any trailing/BE logic.

```mql5
struct TradeRisk { double risk; double volume; };
CMapLongToClass risks;

void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest&,
                        const MqlTradeResult&) {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(HistoryDealGetInteger(trans.deal, DEAL_ENTRY) != DEAL_ENTRY_IN) return;

   ulong ticket = HistoryDealGetInteger(trans.deal, DEAL_TICKET);
   double price = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   double sl    = PositionGetDouble(POSITION_SL);
   double vol   = HistoryDealGetDouble(trans.deal, DEAL_VOLUME);

   double tickVal  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double riskMoney = MathAbs(price - sl) / tickSize * tickVal * vol;

   TradeRisk *info = new TradeRisk;
   info.risk = riskMoney;
   info.volume = vol;
   risks.Insert(ticket, info);
}
```

**For ATR-based stops:** Use the ATR snapshot from entry, not recalculated value seconds later.

---

#### 4. Combining SQN with Other Metrics

**Strategy:**
1. Use SQN as **primary quality gate** - reject any run with `SQN < 2.0`
2. Normalize secondary metrics to 0-1 (sigmoid)
3. Use SQN to **scale** the composite (weak SQN drags everything down)

**Recommended Formula:**
```mql5
// Option A: Weighted blend
fitness = 0.5*sqnNorm + 0.2*sortinoNorm + 0.2*calmarNorm + 0.1*sharpeNorm;

// Option B: SQN as multiplier (preferred)
fitness = sqnNorm * (0.4*sortinoNorm + 0.3*calmarNorm + 0.3*sharpeNorm);
```

**Warning:** MT5 returns NaN for Sortino/Sharpe when fewer than 8 trades.

---

#### 5. 100-Trade Cap Best Practices

```mql5
// Van Tharp cap - ALWAYS use capped for optimization
int capped = MathMin(trades, 100);
double sqnCapped = MathSqrt(capped) * mean / stdDev;

// Optionally store raw for reporting
GlobalVariableSet("sqn_raw", sqnRaw);
GlobalVariableSet("sqn_capped", sqnCapped);

// Use CAPPED for fitness return
return sqnCapped;
```

**Why:** Avoids artificially large scores from very long series.

---

#### 6. Martingale Detection via Skewness

**Pattern:** Martingale shows **strong negative skew** - many small R wins with occasional huge -R losses.

**Formula:**
```mql5
// Sample skewness
skew = (n / ((n-1) * (n-2))) * Σ((Ri - mean)³) / stdDev³
```

**Detection Thresholds:**
| Metric | Reject If |
|--------|-----------|
| Skewness | < -1.0 |
| Kurtosis | > 6.0 (fat tails) |
| 95th percentile loss | > -5R |
| Max consecutive losses | > 7 |

**Implementation:**
```mql5
// After computing mean, accumulate cube sum
for(int i=0; i<trades; i++) {
    sumCube += MathPow(rMultiples[i] - mean, 3);
}
double skewness = (trades / ((trades-1.0) * (trades-2.0))) * sumCube / MathPow(stdDev, 3);

if(skewness < -1.0) {
    Print("WARNING: Martingale pattern detected (skew=", skewness, ")");
    return -2000.0;  // Reject
}
```

---

#### 7. Code Review: What's Usually Wrong

| Common Mistake | In Our Code? | Fix |
|----------------|--------------|-----|
| SQN from balance changes, not R-multiples | **YES (Line 1279)** | Implement proper R tracking |
| Using final stop (after trailing) for risk | Likely | Capture initial SL |
| Each partial close = new trade | Unknown | Group by position ID |
| No 100-trade cap | **YES** | Add `MathMin(trades, 100)` |
| Excluding 0R (BE) trades | Need check | Include them |
| Using `STAT_PROFIT` only, missing dispersion | **YES** | Calculate stdDev manually |
| No `stdDev > 0` validation | **YES** | Add guard |

---

#### 8. Codex's Complete Fitness Function

```mql5
//+------------------------------------------------------------------+
//| Codex-Recommended OnTester with True Van Tharp SQN                |
//+------------------------------------------------------------------+
double OnTester() {
    //--- Select history
    if(!HistorySelect(0, TimeCurrent())) return -1e6;

    //--- Collect R-multiples from closed deals
    double rMultiples[];
    int trades = CollectRMultiplesFromHistory(rMultiples);

    //--- Minimum trade threshold
    if(trades < 30) return -1000.0;

    //--- Calculate mean and variance
    double sumR = 0, sumSq = 0, sumCube = 0;
    for(int i = 0; i < trades; i++) {
        sumR += rMultiples[i];
    }
    double mean = sumR / trades;

    for(int i = 0; i < trades; i++) {
        double diff = rMultiples[i] - mean;
        sumSq += diff * diff;
        sumCube += diff * diff * diff;
    }

    double variance = sumSq / (trades - 1);
    if(variance <= 0) return -500.0;
    double stdDev = MathSqrt(variance);

    //--- Skewness check (Martingale detection)
    double skewness = (trades / ((trades-1.0) * (trades-2.0))) * sumCube / MathPow(stdDev, 3);
    if(skewness < -1.0) return -2000.0;  // Reject Martingale

    //--- Van Tharp SQN with 100-trade cap
    int capped = MathMin(trades, 100);
    double sqn = MathSqrt(capped) * mean / stdDev;

    //--- Gate: Minimum SQN threshold
    if(sqn < 2.0) return sqn * 100;  // Low score but not rejected

    //--- Fetch secondary metrics
    double sharpe = TesterStatistics(STAT_SHARPE_RATIO);
    double recovery = TesterStatistics(STAT_RECOVERY_FACTOR);
    double ddPct = TesterStatistics(STAT_BALANCE_DDREL_PERCENT);

    //--- Normalize to 0-1
    double sqnNorm = 1.0 / (1.0 + MathExp(-0.5 * (sqn - 3.0)));
    double sharpeNorm = 1.0 / (1.0 + MathExp(-1.0 * (sharpe - 1.5)));
    double ddNorm = 1.0 / (1.0 + MathExp(0.1 * (ddPct - 20.0)));

    //--- Composite fitness (SQN as multiplier)
    double fitness = sqnNorm * (0.5 * sharpeNorm + 0.3 * ddNorm + 0.2 * (mean * 10));

    return fitness * 100;  // Scale for optimizer visibility
}
```

# Product Requirements Document

## TrendStrat Deadband EA - Unified Risk Framework

### with Optional Mini Neck Breaker

**Version:** 1.1
**Status:** Draft
**Date:** January 17, 2026
**Authors:** Multi-Agent Synthesis (Claude, Gemini, Codex GPT)

---

## 1. Executive Summary

The **TrendStrat Deadband EA** is an automated trading system that combines:
- **TrendStrat Signal Engine** (Ichimoku + Candle Pattern analysis on M1)
- **Deadband Risk Framework** (VWAP/Mid-Range/Equilibrium filters from higher timeframes)
- **Inverse Volatility Sizing** (Position scaling based on ATR)

**Core Philosophy:** TrendStrat acts as the "Sniper" (precision M1 entry), while the Deadband Framework acts as the "General" (M15/H1 regime validation). Trades only execute when both agree.

### Target Metrics
| Metric | Target |
|--------|--------|
| Sharpe Ratio | > 1.5 |
| Max Drawdown | < 10% |
| Win Rate | > 45% |
| Trades/Day | 1-2 max (1 normal + 1 recovery if enabled) |

---

## 2. Problem Statement

### Current TrendStrat Limitations
1. **Fixed Time Entry:** Trades at a hardcoded hour regardless of market conditions
2. **No Regime Detection:** Enters trades during choppy/ranging markets
3. **Dangerous Recovery Mode:** Martingale-style position doubling after losses
4. **Critical Bugs:** iATR handle/value confusion, division by zero risks
5. **No Volatility Adaptation:** Fixed position sizing regardless of market conditions

### Solution
Wrap the TrendStrat signal in a professional risk management framework that:
- Blocks trades in "Deadband" zones (low-edge, noisy conditions)
- Scales positions inversely to volatility
- Enforces hard daily loss limits
- Replaces Martingale with cooldown-based loss management

---

## 3. Multi-Agent Research Consensus

### Gemini Brainstorm (Top 5 Ideas)
1. **Multi-TF Regime Filter:** H1 determines regime, M15 deadbands, M1 signal
2. **Compression-Based Rejection:** Block signals during high-compression equilibrium
3. **Inverse Volatility Sizing:** Professional risk normalization
4. **VWAP Trend Confluence:** M1 signals must align with session VWAP
5. **Hard-Deck Daily Limits:** Non-negotiable drawdown protection

### Gemini Technical Analysis
- Modular 11-component architecture from PRD1 is the skeleton
- TrendStrat becomes a pluggable SignalEngine
- State hierarchy: H1 (regime) → M15 (deadband) → M1 (signal)
- Phase 1 uses ATR; Phase 2 adds GARCH via Python bridge

### Codex GPT Recommendations
- **Green/Yellow/Red Deadband States:** Green = full size, Yellow = reduced, Red = blocked
- **Cooldown State Machine:** After threshold loss, block trading until time/wins recovery
- **Cache ATR Handles:** Fix iATR misuse by caching handle and using CopyBuffer
- **Strip Dead Code:** Remove conflicting logic paths before integration
- **Reserve Hooks:** Keep interface ready for GARCH/Python in Phase 2

---

## 4. Technical Architecture

### 4.1 Multi-Timeframe Hierarchy

```
┌─────────────────────────────────────────────────────────────────┐
│                    DECISION HIERARCHY                            │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  H1 TIMEFRAME (Regime)                                          │
│  ├── Market State Engine                                        │
│  │   ├── VWAP Proxy Calculation                                │
│  │   ├── Equilibrium Detection (Compression + Overlap)         │
│  │   └── Trend Direction (Ichimoku Cloud H1)                   │
│  │                                                               │
│  └── QUESTION: "Is the market trending or ranging?"             │
│                                                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  M15 TIMEFRAME (Deadbands)                                      │
│  ├── Deadband Engine                                            │
│  │   ├── VWAP Band (Price vs VWAP ± k*ATR)                     │
│  │   ├── Mid-Range Band (Price vs Range Midpoint)              │
│  │   └── Session Filter (Asian/London/NY)                      │
│  │                                                               │
│  └── QUESTION: "Is price in a tradeable zone?"                  │
│      OUTPUT: GREEN (full size) / YELLOW (reduced) / RED (block) │
│                                                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  M1 TIMEFRAME (Signal)                                          │
│  ├── TrendStrat Signal Engine                                   │
│  │   ├── Ichimoku Cloud (Tenkan/Kijun/Senkou)                  │
│  │   ├── Candle Pattern (3-bar sequence, body ratio)           │
│  │   └── ATR Confirmation (volatility bounds)                  │
│  │                                                               │
│  └── QUESTION: "Is there a valid entry signal NOW?"            │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘

TRADE EXECUTION = (H1 Trending) AND (M15 GREEN/YELLOW) AND (M1 Signal Valid)
```

### 4.2 Module Structure (Based on PRD1 Architecture)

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
│   ├── SignalEngine.mqh         // TrendStrat Ichimoku + Candle logic (REFACTORED)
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

## 5. Functional Requirements

### 5.1 Signal Engine (TrendStrat Core)

**FR-01: Ichimoku Cloud Analysis**
- Calculate Ichimoku on M1 timeframe (Tenkan=9, Kijun=26, Senkou=52)
- Bullish bias: Price above cloud AND Tenkan > Kijun
- Bearish bias: Price below cloud AND Tenkan < Kijun

**FR-02: Candle Pattern Recognition**
- Analyze 3-bar sequence at analysis window
- For BUY: Require bullish candle structure (green candles, favorable body ratios)
- For SELL: Require bearish candle structure
- Guard all ratio calculations with non-zero denominator checks

**FR-03: Signal Confidence Score**
- Output confidence 0.0 to 1.0 based on:
  - Cloud thickness (thicker = more confidence)
  - Tenkan/Kijun separation
  - Candle body ratio strength
- Minimum confidence threshold: 0.6 to trigger signal

**FR-04: ATR Bounds Check**
- Only generate signals when ATR is within configured bounds
- Prevents trading during abnormally quiet or volatile periods

### 5.2 Deadband Engine (Trade Filters)

**FR-05: VWAP Deadband**
```
VWAP = Sum(TypicalPrice * Volume) / Sum(Volume)
BandWidth = k_vwap * ATR_M15
VWAP_Upper = VWAP + BandWidth
VWAP_Lower = VWAP - BandWidth

IF Close within [VWAP_Lower, VWAP_Upper]:
    State = RED (block trade)
ELIF Close within extended band (1.5x width):
    State = YELLOW (reduce size by 50%)
ELSE:
    State = GREEN (full size allowed)
```

**FR-06: Mid-Range Deadband**
```
RangeHigh = Highest(H1, lookback_bars)
RangeLow = Lowest(H1, lookback_bars)
RangeMid = (RangeHigh + RangeLow) / 2
MidBand = k_mid * ATR_M15

IF Close within [RangeMid - MidBand, RangeMid + MidBand]:
    State = RED (block trade)
```

**FR-07: Equilibrium Detection (Compression Filter)**
```
CompressionRatio = (HighestHigh(N) - LowestLow(N)) / ATR
OverlapScore = Average candle overlap across N bars

IF CompressionRatio < threshold AND OverlapScore > threshold:
    IsEquilibrium = TRUE
    State = RED (block trade - TrendStrat fails in compression)
```

**FR-08: Combined Deadband Decision**
```
FinalState = MAX(VWAP_State, Mid_State, Equilibrium_State, Rollover_State)
// RED > YELLOW > GREEN

IF FinalState == RED:
    TradeAllowed = FALSE
ELIF FinalState == YELLOW:
    TradeAllowed = TRUE, PositionScale = 0.5
ELSE:
    TradeAllowed = TRUE, PositionScale = 1.0
```

### 5.3 Volatility Engine

**FR-09: ATR Calculation (Fix Critical Bug)**
```mql5
// WRONG (current TrendStrat):
double atrValue = iATR(Symbol(), Period, 14);  // Returns HANDLE, not value!

// CORRECT:
int atrHandle = iATR(Symbol(), PERIOD_M15, 14);
double atrBuffer[];
ArraySetAsSeries(atrBuffer, true);
CopyBuffer(atrHandle, 0, 0, 1, atrBuffer);
double atrValue = atrBuffer[0];
// Release handle in OnDeinit()
```

**FR-10: Volatility Scaling Factor**
```
VolTarget = Configurable target (e.g., 0.001)
VolForecast = Current ATR normalized
PositionScale = VolTarget / max(VolForecast, VolFloor)
PositionScale = Clamp(PositionScale, ScaleMin, ScaleMax)
// Apply deadband modifier (YELLOW = 0.5x)
PositionScale = PositionScale * DeadbandModifier
```

### 5.4 Risk Engine

**FR-11: Position Sizing**
```
RiskMoney = Equity * RiskPercent
StopPoints = ATR * SL_ATR_Mult
MoneyPerPoint = TickValue / TickSize * Point
LotsBase = RiskMoney / (StopPoints * MoneyPerPoint)
LotsFinal = LotsBase * PositionScale
LotsFinal = Round to LotStep, enforce min/max
```

**FR-12: Cooldown State Machine (REPLACES MARTINGALE)**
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
    This higher R:R helps offset the previous loss on a day-to-day basis
    On first win: transition to NORMAL
    On loss: transition to COOLDOWN (block rest of day)
```

**Note:** Recovery trades are only possible when `MaxTradesPerDay >= 2`. If set to 1, no same-day recovery occurs.

**FR-13: Daily Loss Limit**
```
DayStartEquity = Equity at server day boundary
CurrentDrawdown = (DayStartEquity - Equity) / DayStartEquity

IF CurrentDrawdown > DailyLossLimitPct:
    BLOCK ALL TRADES (Reason: DAILY_LOSS_BLOCK)
    Optional: Flatten all positions
    Reset: Next trading day
```

**FR-14: Trade Frequency Limit**
```
MaxTradesPerDay = 1 (default) or 2 (with recovery)

IF TradesToday >= MaxTradesPerDay:
    BLOCK TRADE (Reason: TRADE_COUNT_BLOCK)

Configuration:
- MaxTradesPerDay = 1: Single trade, no same-day recovery
- MaxTradesPerDay = 2: Allows 1 normal + 1 recovery trade per day
```

**Trade Flow with MaxTradesPerDay = 2:**
```
Trade 1 (NORMAL) → WIN  → Done for day (TradesToday = 1)
Trade 1 (NORMAL) → LOSS → Recovery allowed (TradesToday = 1)
Trade 2 (RECOVERY) → WIN/LOSS → Done for day (TradesToday = 2)
```

### 5.5 Execution Guards

**FR-15: Spread Guard**
```
CurrentSpread = (Ask - Bid) / Point
IF CurrentSpread > MaxSpreadPoints:
    BLOCK TRADE (Reason: SPREAD_BLOCK)
```

**FR-16: Rollover Guard**
```
IF CurrentTime within [RolloverStart, RolloverEnd]:
    BLOCK TRADE (Reason: ROLLOVER_BLOCK)
```

**FR-17: Volatility Shock Guard**
```
LastBarRange = (High[1] - Low[1]) / Point
IF LastBarRange > ShockMult * ATR_points:
    BLOCK TRADE (Reason: SHOCK_BLOCK)
    // Prevents chasing news spikes
```

**FR-18: Session Filter**
```
AllowedSessions = [London, NY, LondonNYOverlap]
IF CurrentSession NOT IN AllowedSessions:
    BLOCK TRADE (Reason: SESSION_BLOCK)
```

### 5.6 Order Management

**FR-19: Order Placement**
- Market orders only (Phase 1)
- SL and TP must be set at entry
- Normalize prices to symbol digits
- Verify execution with ResultRetcode check

**FR-20: Position Tracking**
- Track by MagicNumber
- Store position ticket for management
- Persist state via GlobalVariables for terminal restart

**FR-21: Exit Management**
- ATR-based SL (default 1.5x ATR)
- R-multiple TP (default 2:1 RR)
- Time stop: Close if no TP after N bars
- Optional break-even move after 1R profit

### 5.7 Mini Neck Breaker (Optional Position Sizing)

**FR-22: NB Mode Selection**
- `NB_DISABLED`: Use standard % risk position sizing (FR-11)
- `NB_MINI`: Use 2-stage lot progression with consecutive win tracking

**FR-23: Mini Neck Breaker State Machine**
```
States: STAGE_1, STAGE_2

Progression:
- Stage 1: 0.01 lots (base lot)
- Stage 2: 0.03 lots (3x multiplier)

Transitions:
- Win at Stage 1 → Advance to Stage 2 (need 2 consecutive wins)
- Win at Stage 2 → Cycle complete, reset to Stage 1
- Loss at any stage → Full reset to Stage 1
- After N cycles (default 2) → Bank profits, full reset
```

**FR-24: NB Lot Calculation**
```
IF NeckBreakerMode == NB_DISABLED:
    Use standard ATR-based position sizing (FR-11)
ELSE IF NeckBreakerMode == NB_MINI:
    LotSize = NB_Stage1_Lots * pow(NB_Stage2_Multiplier, CurrentStage - 1)
    // Stage 1: 0.01, Stage 2: 0.03

    IF NB_RespectDeadbandScaling AND DeadbandState == YELLOW:
        LotSize *= 0.5
```

**FR-25: NB Trade Result Processing**
```
ON TRADE CLOSE:
    IF NeckBreakerMode == NB_MINI:
        IF profit > 0:
            NB_ConsecutiveWins++
            IF CurrentStage < MaxStage:
                CurrentStage++  // Advance stage
            ELSE:
                NB_CyclesCompleted++
                IF NB_CyclesCompleted >= NB_CyclesBeforeTakeProfit:
                    Log("NB_CYCLE_COMPLETE - Taking profit")
                    NB_FullReset()  // Bank profits
                ELSE:
                    CurrentStage = 1  // Reset for next cycle
                    NB_ConsecutiveWins = 0
        ELSE:  // Loss
            Log("NB_RESET_LOSS at Stage ", CurrentStage)
            NB_FullReset()
```

**FR-26: NB Integration with Cooldown**
- NB and Cooldown operate independently
- Cooldown is equity-based (FR-12, FR-13)
- NB is position-sizing based
- If both active: Cooldown takes precedence (blocks trading entirely)
- NB does NOT replace daily loss limits or other guards

**FR-27: NB State Persistence**
```
State Variables (persisted via GlobalVariables):
- NB_CurrentStage (1 or 2)
- NB_ConsecutiveWins (0, 1, or 2)
- NB_CyclesCompleted (0 to N)

Persistence:
- Save after each trade close
- Load in OnInit() for terminal restart recovery
- Reset on EA parameter change or manual reset
```

### 5.8 Walk-Forward Optimization Requirements

**FR-28: Walk-Forward Configuration**
```
Walk-forward optimization determines optimal parameter values weekly:

Configuration:
- IS Period: 4 weeks rolling window (In-Sample training)
- OOS Period: 1 week (Out-of-Sample forward trading)
- Optimization Frequency: Weekly (every Monday before market open)
- Minimum IS Trades: 20 (marginal but accepted for faster adaptation)

Walk-Forward Efficiency (WFE) Target:
- Acceptable Range: 0.7 - 1.3
- WFE < 0.5 indicates overfitting (IS results don't translate)
- WFE > 1.5 indicates luck (OOS unexpectedly better than IS)

Note: 4-week IS period provides ~20-40 trades with 1-2 trades/day.
This is statistically marginal but user-confirmed for faster adaptation.
```

**FR-29: Optimizable Parameters**
```
Three parameters are optimized weekly via walk-forward:

1. RiskRewardRatio: [1.5, 1.7, 2.0, 2.3, 2.5]
   - Controls TP distance relative to SL
   - INDEPENDENT optimization (not coupled with ATR mult)
   - Applied to normal trades; recovery uses boosted value

2. atrSLMultiplier: [1.0, 1.25, 1.5, 1.75, 2.0]
   - Controls SL distance as ATR multiple
   - INDEPENDENT optimization (not coupled with R:R)
   - Affects both SL distance and position sizing

3. TradeHour: [7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22]
   - Constrained to active trading hours (GMT)
   - Excludes Asian session (0-6) and late NY (23)
   - Exact values to be refined via large backtest

Parameter Interaction Warning:
- R:R and ATR mult affect each other mathematically:
    TP_distance = ATR × atrSLMultiplier × RiskRewardRatio
    SL_distance = ATR × atrSLMultiplier
- User chose INDEPENDENT optimization (more flexible, accepts risk of suboptimal combos)
- Monitor for degenerate solutions (tight SL + high R:R = unreachable TP)
```

**FR-30: NB Lot Scaling with Variable R:R**
```
When NeckBreakerMode == NB_MINI AND RiskRewardRatio is optimized:

The Mini NB math was designed for fixed R:R = 2.0. When R:R varies,
lot sizes must scale to maintain expected profit per cycle.

Formula:
  // Calculate R:R adjustment factor
  double rrAdjustment = NB_BaseRR / OptimizedRR;

  // Scale Stage 2 multiplier to maintain expected profit
  double adjustedMultiplier = NB_Stage2_Multiplier * rrAdjustment;

  // Stage 2 lot size
  double stage2Lots = NB_Stage1_Lots * adjustedMultiplier;

Examples:
  OptimizedRR = 1.5:
    rrAdjustment = 2.0 / 1.5 = 1.33
    Stage 2 = 0.01 * 3.0 * 1.33 = 0.04 lots
    Rationale: Lower R:R means smaller TP, so larger lots compensate

  OptimizedRR = 2.0 (baseline):
    rrAdjustment = 2.0 / 2.0 = 1.0
    Stage 2 = 0.01 * 3.0 * 1.0 = 0.03 lots (standard)

  OptimizedRR = 2.5:
    rrAdjustment = 2.0 / 2.5 = 0.8
    Stage 2 = 0.01 * 3.0 * 0.8 = 0.024 lots
    Rationale: Higher R:R means larger TP, so smaller lots maintain EV

Effect on Expected Profit:
  Win-Win cycle profit ≈ constant regardless of optimized R:R
  This preserves the NB math while allowing R:R optimization
```

---

## 6. Configuration Parameters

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
                                                  // Recovery RR = RiskRewardRatio * (1 + RecoveryRRBoost)
input bool TimeStop_Enable = true;
input int TimeStop_Bars = 60;                     // Close after N M1 bars
input bool BreakEven_Enable = true;
input double BreakEven_Trigger_R = 1.0;           // Move SL after 1R profit
```

**Note on R:R Optimization:**
- `RiskRewardRatio` is NOT a fixed value - it is determined via walk-forward optimization
- Each week, the optimizer selects the best R:R for the upcoming trading period
- `RecoveryRRBoost` (15%) is applied on top of the optimized R:R
- Example: If optimizer selects R:R = 1.8 for the week, recovery trades use 1.8 × 1.15 = 2.07

### 6.5 Risk Guards
```mql5
input double MaxSpreadPoints = 20;
input double ShockMult = 3.0;                     // Block if bar > 3x ATR
input int MaxTradesPerDay = 2;                    // 1 = no recovery, 2 = allows same-day recovery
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

### 6.7 Mini Neck Breaker (Optional Position Sizing)
```mql5
enum ENUM_NB_MODE {
    NB_DISABLED = 0,      // Standard % Risk Sizing (default)
    NB_MINI = 1           // 2-Stage Mini Neck Breaker
};
input ENUM_NB_MODE NeckBreakerMode = NB_DISABLED;

input double NB_Stage1_Lots = 0.01;           // Stage 1: Initial lot size
input double NB_Stage2_Multiplier = 3.0;      // Stage 2: Lot multiplier (3x)
input int NB_CyclesBeforeTakeProfit = 2;      // Cycles before banking profit
input bool NB_ResetOnDailyLoss = true;        // Reset on daily loss limit
input bool NB_RespectDeadbandScaling = false; // Apply YELLOW 0.5x to NB lots
```

### 6.8 Walk-Forward Optimization
```mql5
// Walk-Forward Configuration
input bool EnableWFO = true;                     // Enable walk-forward mode
input int WFO_IS_Weeks = 4;                      // In-sample period (weeks)
input int WFO_OOS_Weeks = 1;                     // Out-of-sample period (weeks)
input int WFO_MinISTrades = 20;                  // Minimum trades in IS

// TradeHour Constraints (refined via backtest)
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

**Walk-Forward Workflow:**
1. Every week (Sunday/Monday), optimizer runs on last 4 weeks of data
2. Top parameter set selected based on custom fitness (Sharpe/DD/Recovery blend)
3. Selected parameters applied for upcoming week's live trading
4. OOS results logged for WFE calculation
5. Process repeats indefinitely

---

## 7. Logging & Audit

### 7.1 CSV Log Format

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

### 7.3 Walk-Forward Optimization Fields

| Field | Description |
|-------|-------------|
| wfo_is_weeks | Current IS period length (e.g., 4) |
| optimized_rr | Optimized RiskRewardRatio for current week |
| optimized_atr_mult | Optimized atrSLMultiplier for current week |
| optimized_trade_hour | Optimized TradeHour for current week |
| nb_rr_adjustment | R:R adjustment factor (NB_BaseRR / OptimizedRR) |
| nb_adjusted_stage2_lots | Adjusted Stage 2 lot size when NB_ScaleToRR enabled |

### 7.2 Reason Codes

| Code | Reason |
|------|--------|
| 10 | VWAP_DEADBAND_RED |
| 11 | VWAP_DEADBAND_YELLOW |
| 12 | MID_DEADBAND |
| 13 | EQUILIBRIUM_BLOCK |
| 14 | ROLLOVER_BLOCK |
| 15 | SESSION_BLOCK |
| 20 | SPREAD_BLOCK |
| 21 | SHOCK_BLOCK |
| 30 | DAILY_LOSS_BLOCK |
| 31 | TRADE_COUNT_BLOCK |
| 32 | COOLDOWN_BLOCK |
| 33 | RECOVERY_MODE |
| 40 | SIGNAL_NONE |
| 41 | SIGNAL_LOW_CONF |
| 50 | ORDER_SENT |
| 51 | ORDER_FAILED |
| 60 | NB_STAGE_1 |
| 61 | NB_STAGE_2 |
| 62 | NB_WIN_ADVANCE |
| 63 | NB_RESET_LOSS |
| 64 | NB_CYCLE_WIN |
| 65 | NB_CYCLE_COMPLETE |
| 70 | WFO_PARAMS_LOADED |
| 71 | WFO_OPTIMIZATION_RUN |
| 72 | WFO_PARAMS_UPDATED |
| 73 | WFO_NB_LOTS_SCALED |
| 74 | WFO_LOW_TRADE_COUNT |
| 75 | WFO_WFE_WARNING |

---

## 8. Dashboard UI

### On-Chart Display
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
║   Trades Today: 0/1 [OK]                              ║
║   Cooldown: [NORMAL]                                  ║
╠═══════════════════════════════════════════════════════╣
║ POSITION SIZING: [NB_MINI]                            ║
║   Stage: 1 of 2                                       ║
║   Consecutive Wins: 1/2                               ║
║   Cycles Completed: 0/2                               ║
║   Next Lot: 0.01 → (0.03 on advance)                  ║
║   Max Loss This Cycle: $12                            ║
╠═══════════════════════════════════════════════════════╣
║ WALK-FORWARD: [ACTIVE]                                ║
║   IS Period: 4 weeks (Jan 6 - Feb 2)                  ║
║   Optimized R:R: 1.8                                  ║
║   Optimized ATR Mult: 1.5                             ║
║   Optimized Hour: 14:00 GMT                           ║
║   NB Lot Adjustment: 1.11x (Stage 2 = 0.033)          ║
╠═══════════════════════════════════════════════════════╣
║ LAST TRADE: BUY 0.05 @ 1.0842                         ║
║   SL: 1.0827 | TP: 1.0872                             ║
╚═══════════════════════════════════════════════════════╝
```

**Notes:**
- The POSITION SIZING panel is only displayed when `NeckBreakerMode != NB_DISABLED`. When disabled, display: `POSITION SIZING: [STANDARD % RISK]`
- The WALK-FORWARD panel is only displayed when `EnableWFO == true`. Shows current optimized parameters and NB lot adjustment if applicable.

---

## 9. Implementation Phases

### Phase 1: MVP (4-6 weeks) - Pure MQL5

**Critical Bug Fixes (Week 1-2):**
- [ ] Fix iATR handle vs value issue (cache handle, use CopyBuffer)
- [ ] Guard all divisions with non-zero denominator checks
- [ ] Strip dead code paths for deterministic workflow
- [ ] Remove Martingale recovery entirely
- [ ] Release indicator handles in OnDeinit

**Core Architecture (Week 2-4):**
- [ ] Scaffold PRD1 module interfaces (even if some methods stubbed)
- [ ] Refactor TrendStrat into SignalEngine module
- [ ] Implement DataManager with multi-TF support (M1/M15/H1)
- [ ] Build SessionManager with 1-trade/day enforcement
- [ ] Build DeadbandEngine (VWAP + Mid + Equilibrium + GREEN/YELLOW/RED)
- [ ] Build VolatilityEngine (ATR-based, hooks ready for GARCH)
- [ ] Build RiskEngine (sizing + all guards + cooldown state machine)
- [ ] Implement Logger with CSV output and reason codes

**Testing (Week 5-6):**
- [ ] Basic Dashboard (text-based)
- [ ] Comprehensive testing in Strategy Tester
- [ ] Validate no future-bar leakage
- [ ] Verify deadband blocking works correctly

**Mini Neck Breaker Integration (Optional):**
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

## 10. Acceptance Criteria

The EA is accepted when:

1. **No Future Leak:** Entry decisions use only closed bars (bar index >= 1)
2. **Deadband Compliance:** Trades blocked inside RED zones, reduced in YELLOW
3. **Position Sizing:** Lots calculated correctly with inverse vol scaling
4. **Guard Enforcement:** All guards (spread, shock, rollover, session) active
5. **Daily Limit:** Trading stops at configured daily loss limit
6. **No Martingale:** Recovery mode completely removed, replaced with cooldown
7. **Full Audit Trail:** Every decision logged with reason codes
8. **Clean Compile:** No errors, minimal warnings
9. **Tester Compatibility:** Runs in Strategy Tester without external dependencies

---

## 11. Risk Comparison

| Risk Factor | Original TrendStrat | TrendStrat Deadband | With NB_MINI |
|-------------|---------------------|---------------------|--------------|
| Choppy Market Trades | HIGH (no filter) | LOW (equilibrium filter) | LOW (unchanged) |
| Oversized Positions | HIGH (fixed %) | LOW (vol-scaled + GREEN/YELLOW/RED) | SAFE (max 3x, 2 stages) |
| Loss Spirals | CRITICAL (Martingale) | LOW (cooldown state machine) | LOW (simple reset to Stage 1) |
| Spread Slippage | HIGH (no guard) | LOW (spread guard) | LOW (unchanged) |
| Rollover Gaps | HIGH (no filter) | LOW (rollover block) | LOW (unchanged) |
| News Spikes | HIGH (no detection) | LOW (shock guard) | LOW (unchanged) |
| Position Compounding | N/A | N/A | SAFE (max 3x, 2 stages) |
| Max Single-Cycle Loss | Equity-based | Equity-based | $12 FIXED |
| Recovery Mechanism | Martingale (risky) | Cooldown time-based | Simple reset to Stage 1 |

---

## 12. Decision Flow Pseudocode

```python
def on_new_bar():
    # 1. Fetch multi-TF data
    data_m1 = DataManager.get_rates(PERIOD_M1, 100)
    data_m15 = DataManager.get_rates(PERIOD_M15, 50)
    data_h1 = DataManager.get_rates(PERIOD_H1, 24)

    # 2. Check H1 Regime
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

## 13. Sources & References

- [MQL5 Custom Optimization Criteria](https://www.mql5.com/en/articles/286)
- [Walk Forward Analysis](https://www.mql5.com/en/articles/3279)
- [Inverse Volatility Position Sizing](https://www.investopedia.com/terms/v/volatility.asp)
- Original PRD1: FX Deadband Volatility EA (697 lines)
- Original PRD2: NeuralNet TCN-Risk EA (102 lines)
- TrendStratATR_cs.mq5 analysis (35+ bugs identified)

---

## 14. Mini Neck Breaker Mathematical Analysis

### 14.1 Probability Model

The Mini Neck Breaker uses a 2-stage consecutive win requirement per cycle.

**Single Cycle Probability:**
```
P(Complete 1 Cycle) = P(Win Stage 1) × P(Win Stage 2)
                    = WinRate × WinRate
                    = WinRate²

At 50% WR: P(cycle) = 0.5 × 0.5 = 25%
At 45% WR: P(cycle) = 0.45 × 0.45 = 20.25%
At 40% WR: P(cycle) = 0.4 × 0.4 = 16%
```

**Two Consecutive Cycles (Full Target):**
```
P(2 Cycles) = P(Cycle 1) × P(Cycle 2)
            = WinRate⁴

At 50% WR: P(2 cycles) = 0.5⁴ = 6.25%
At 45% WR: P(2 cycles) = 0.45⁴ = 4.1%
At 40% WR: P(2 cycles) = 0.4⁴ = 2.56%
```

### 14.2 Profit & Loss Scenarios

| Stage | Lot Size | Win Profit* | Loss Amount* |
|-------|----------|-------------|--------------|
| Stage 1 | 0.01 | $6 (60 pips × $0.10/pip) | -$3 (30 pips SL) |
| Stage 2 | 0.03 | $18 (60 pips × $0.30/pip) | -$9 |

*Assuming 30 pip SL, 60 pip TP (1:2 R:R), $0.10 per pip per 0.01 lot (EURUSD standard)

**Cycle Outcomes:**
| Outcome | Probability (50% WR) | Net Profit |
|---------|---------------------|------------|
| Win-Win (cycle complete) | 25% | +$24 ($6 + $18) |
| Win-Loss (reset) | 25% | -$3 ($6 - $9) |
| Loss (Stage 1 reset) | 50% | -$3 |

### 14.3 Expected Value Calculation

```
E[Cycle] = P(Win-Win) × $24 + P(Win-Loss) × (-$3) + P(Loss) × (-$3)
         = 0.25 × $24 + 0.25 × (-$3) + 0.50 × (-$3)
         = $6 - $0.75 - $1.50
         = $3.75 per cycle attempt

At 50% WR with 1:2 R:R, expected value per cycle = +$3.75
```

### 14.4 Maximum Drawdown Per Cycle

```
Max Loss Per Cycle = Stage 1 Loss + Stage 2 Loss
                   = $3 + $9
                   = $12 (absolute worst case)

Trades to Recover $12 Loss:
- At Stage 1: $12 / $6 = 2 Stage 1 wins
- Via complete cycle: $12 / $24 = 0.5 cycles (rounds to 1)
```

### 14.5 Breakeven Win Rate Analysis

For the 2-stage Mini NB to be profitable, we need:
```
E[Cycle] > 0
WR² × $24 + WR(1-WR) × (-$3) + (1-WR) × (-$3) > 0
24WR² - 3WR(1-WR) - 3(1-WR) > 0
24WR² - 3WR + 3WR² - 3 + 3WR > 0
27WR² - 3 > 0
WR² > 3/27
WR > √(1/9)
WR > 33.3%

Breakeven WR ≈ 33.3% (assuming 1:2 R:R)
```

For conservative margin, target: **WR > 40%** minimum.

### 14.6 Comparison to Original 7-Stage Neck Breaker

| Metric | Original (7-stage) | Mini (2-stage) |
|--------|-------------------|-----------------|
| P(complete cycle) @ 50% WR | 0.78% | **25%** |
| Profit per cycle | $6,558 | $24 |
| Max loss per cycle | $3,279 | **$12** |
| Recovery difficulty | ~1,093 Stage 1 wins | **2 wins** |
| Margin requirement | Very high (7.29 lots) | **Low (0.03 lots)** |
| Psychological stress | Extreme | **Minimal** |
| Suitable for | Large accounts | **All account sizes** |

### 14.7 Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| NB Default State | NB_DISABLED | Conservative - user must opt-in |
| NB vs Cooldown | Independent | Cooldown is equity-based, NB is position-sizing |
| Stage 2 Multiplier | 3x | Balance between compounding and risk |
| Cycles Before Profit | 2 | Reasonable target, 25% probability per cycle |
| Deadband Scaling | Optional (default OFF) | Keep NB lot sizes fixed for simplicity |

### 14.8 NB Lot Scaling with Variable R:R (Walk-Forward Integration)

When `NB_ScaleToRR = true` and walk-forward optimization is enabled, the NB lot sizes adjust dynamically to preserve expected value across different R:R settings.

**The Problem:**
The Mini NB math in sections 14.1-14.5 assumes a fixed 1:2 R:R (60 pip TP, 30 pip SL). When R:R is optimized weekly, these calculations break:

| Optimized R:R | TP Pips (at 30 SL) | Stage 2 Win | Win-Win Cycle Profit |
|---------------|-------------------|-------------|---------------------|
| 1.5 | 45 pips | $13.50 | $18 (25% less) |
| 2.0 (baseline) | 60 pips | $18.00 | $24 |
| 2.5 | 75 pips | $22.50 | $30 (25% more) |

**The Solution - Dynamic Lot Scaling:**
```
Adjustment Factor = NB_BaseRR / OptimizedRR

Adjusted Stage 2 Lots = NB_Stage1_Lots × NB_Stage2_Multiplier × Adjustment Factor
```

**Full Formula for Adjusted Win Profits:**
```
Stage 1 Win Profit = SL_pips × OptimizedRR × (value per pip) × NB_Stage1_Lots
Stage 2 Win Profit = SL_pips × OptimizedRR × (value per pip) × AdjustedStage2Lots

Where:
  AdjustedStage2Lots = NB_Stage1_Lots × NB_Stage2_Multiplier × (NB_BaseRR / OptimizedRR)
```

**Proof of Expected Value Preservation:**
```
At baseline R:R = 2.0:
  Stage 1: 30 × 2.0 × $0.10 × 0.01 = $6.00
  Stage 2: 30 × 2.0 × $0.10 × 0.03 = $18.00
  Win-Win Total: $24.00

At optimized R:R = 1.5 with scaling:
  Adjustment = 2.0 / 1.5 = 1.333
  AdjustedStage2Lots = 0.01 × 3.0 × 1.333 = 0.04
  Stage 1: 30 × 1.5 × $0.10 × 0.01 = $4.50
  Stage 2: 30 × 1.5 × $0.10 × 0.04 = $18.00
  Win-Win Total: $22.50

At optimized R:R = 2.5 with scaling:
  Adjustment = 2.0 / 2.5 = 0.8
  AdjustedStage2Lots = 0.01 × 3.0 × 0.8 = 0.024
  Stage 1: 30 × 2.5 × $0.10 × 0.01 = $7.50
  Stage 2: 30 × 2.5 × $0.10 × 0.024 = $18.00
  Win-Win Total: $25.50
```

**Analysis:**
- Stage 2 profit stays constant at ~$18 regardless of R:R
- Stage 1 profit varies proportionally with R:R
- Total Win-Win profit varies ~10% across R:R range
- This is acceptable variance for weekly optimization flexibility

**Breakeven Win Rate with Variable R:R:**
```
The breakeven formula changes with R:R:

For R:R = 1.5:
  SL = 30, TP = 45
  P(Win) needed > SL/(SL+TP) = 30/75 = 40%

For R:R = 2.0:
  SL = 30, TP = 60
  P(Win) needed > SL/(SL+TP) = 30/90 = 33.3%

For R:R = 2.5:
  SL = 30, TP = 75
  P(Win) needed > SL/(SL+TP) = 30/105 = 28.6%

Higher R:R = lower breakeven WR requirement
Lower R:R = higher WR needed, but compensated by larger lots
```

**Implementation in MQL5:**
```mql5
double GetAdjustedNBLots(int stage) {
    double baseLots = NB_Stage1_Lots;

    if(stage == 1) {
        return baseLots;  // Stage 1 never scales
    }

    // Stage 2 scales with R:R adjustment
    double rrAdjustment = 1.0;
    if(NB_ScaleToRR && EnableWFO) {
        rrAdjustment = NB_BaseRR / RiskRewardRatio;  // RR from optimizer
    }

    double adjustedMultiplier = NB_Stage2_Multiplier * rrAdjustment;
    double stage2Lots = baseLots * adjustedMultiplier;

    // Normalize to broker lot step
    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    stage2Lots = MathFloor(stage2Lots / lotStep) * lotStep;

    // Enforce min/max
    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
    return MathMax(minLot, MathMin(maxLot, stage2Lots));
}
```

**Summary Table - NB + WFO Integration:**

| Optimized R:R | Adjustment | Stage 2 Lots | Win-Win Profit | Breakeven WR |
|---------------|------------|--------------|----------------|--------------|
| 1.5 | 1.33x | 0.040 | ~$22.50 | 40.0% |
| 1.7 | 1.18x | 0.035 | ~$23.25 | 37.0% |
| 2.0 | 1.00x | 0.030 | $24.00 | 33.3% |
| 2.3 | 0.87x | 0.026 | ~$24.75 | 30.3% |
| 2.5 | 0.80x | 0.024 | ~$25.50 | 28.6% |

---

*Document generated through multi-agent collaboration:*
- *Claude Opus 4.5 - Synthesis and architecture*
- *Gemini 2.5 Pro - Brainstorming (15 ideas) and technical analysis*
- *Codex GPT (gpt-5-codex, high reasoning) - Integration points and bug fixes*

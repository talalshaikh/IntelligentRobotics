# Phase 7 & 8 Implementation Notes

## Compilation Status: SUCCESS
- 0 errors, 0 warnings
- Build time: 1003 msec

---

## Phase 7: Walk-Forward Optimization (WFO) Framework

### Parameters Added
```mql5
input bool   EnableWFO = false;             // Enable Walk-Forward Optimization
input int    WFO_OptimizationWeeks = 4;     // Weeks of data for optimization
input int    WFO_TestWeeks = 1;             // Weeks of data for testing
input double WFO_MinWFE = 0.5;              // Minimum Walk-Forward Efficiency
```

### State Variables
```mql5
double WFO_InSampleProfit = 0.0;    // Profit during optimization period
double WFO_OutSampleProfit = 0.0;   // Profit during test period
double WFO_CurrentWFE = 0.0;        // Current Walk-Forward Efficiency
```

### Functions Implemented
| Function | Line | Purpose |
|----------|------|---------|
| `CalculateWFE()` | 2405 | Calculate Walk-Forward Efficiency |
| `ShouldUpdateWFOParameters()` | 2419 | Check if WFO params need update |
| `LogWFOReasonCode()` | 2431 | Log WFO events (codes 70-75) |

### WFO Reason Codes
- 70: Optimization started
- 71: Test period started
- 72: Parameters updated
- 73: Low efficiency warning
- 74: Parameters rejected
- 75: Cycle complete

### WFE Formula
```
WFE = Out-of-Sample Profit / In-Sample Profit
```
WFE > 0.5 suggests robust parameters.

---

## Phase 8: Deadband Framework

### Parameters Added
```mql5
// Master Toggle
input bool EnableDeadband = false;

// VWAP Deadband
input double VWAP_K_Factor = 0.5;           // Band width (k × ATR)
input double VWAP_Extended_Mult = 1.5;      // Extended band multiplier
input int    VWAP_Lookback = 20;            // VWAP period

// Mid-Range Deadband
input double MidRange_K_Factor = 0.3;       // Mid-range band width
input int    MidRange_Lookback = 48;        // H1 bars lookback

// Equilibrium Detection
input double Equilibrium_Compression_Thresh = 0.7;
input double Equilibrium_Overlap_Thresh = 0.6;
input int    Equilibrium_Lookback = 12;

// Session Filters
input bool AllowAsianSession = false;
input bool AllowLondonSession = true;
input bool AllowNYSession = true;

// Rollover Guard
input int RolloverStartHour = 21;
input int RolloverEndHour = 22;

// Volatility Shock Guard
input double ShockMult = 3.0;
```

### Deadband State Enum
```mql5
enum ENUM_DEADBAND_STATE {
    DB_GREEN = 0,    // Full position size
    DB_YELLOW = 1,   // 50% position size
    DB_RED = 2       // Trade blocked
};
```

### Functions Implemented

| Function | Line | Purpose |
|----------|------|---------|
| `InitDeadbandIndicators()` | 2449 | Initialize M15/H1 ATR handles |
| `DeinitDeadbandIndicators()` | 2473 | Release indicator handles |
| `GetATR_M15()` | 2487 | Get M15 ATR value |
| `GetATR_H1()` | 2501 | Get H1 ATR value |
| `CalculateVWAP()` | 2516 | Calculate VWAP using typical price |
| `GetVWAPDeadbandState()` | 2551 | Check VWAP deadband |
| `GetMidRangeDeadbandState()` | 2587 | Check mid-range deadband |
| `GetEquilibriumState()` | 2623 | Detect compression zones |
| `IsInRollover()` | 2670 | Check rollover window |
| `IsSessionAllowed()` | 2689 | Check session filter |
| `IsVolatilityShock()` | 2722 | Detect volatility spikes |
| `GetDeadbandState()` | 2740 | Combined deadband decision |
| `GetDeadbandSizeMultiplier()` | 2778 | Get position size multiplier |
| `IsDeadbandTradeAllowed()` | 2794 | Check if trade is allowed |
| `LogDeadbandBlock()` | 2814 | Log blocked trade reason |

### Deadband Reason Codes
| Code | Name | Description |
|------|------|-------------|
| 10 | VWAP_DEADBAND_RED | Price within VWAP ± k×ATR |
| 11 | VWAP_DEADBAND_YELLOW | Price in extended band |
| 12 | MID_DEADBAND | Price near range midpoint |
| 13 | EQUILIBRIUM_BLOCK | High compression detected |
| 14 | ROLLOVER_BLOCK | Within rollover window |
| 15 | SESSION_BLOCK | Outside allowed sessions |
| 21 | SHOCK_BLOCK | Bar > ShockMult × ATR |

### Integration Points

1. **OnInit()** (line 358): `InitDeadbandIndicators()` call
2. **OnDeinit()** (line 1983): `DeinitDeadbandIndicators()` call
3. **Normal SELL** (line 1834): Deadband check + size multiplier
4. **Normal BUY** (line 1942): Deadband check + size multiplier

### Deadband Logic Flow
```
GetDeadbandState()
├── GetVWAPDeadbandState()      → RED/YELLOW/GREEN
├── GetMidRangeDeadbandState()  → RED/GREEN
├── GetEquilibriumState()       → RED/GREEN
├── IsInRollover()              → RED/GREEN
├── IsSessionAllowed()          → RED/GREEN
└── IsVolatilityShock()         → RED/GREEN
    │
    └── Return: MAX(all states)  // Most restrictive wins
```

---

## Session Hours (Server Time)

- **Asian**: 00:00 - 08:00
- **London**: 08:00 - 16:00
- **NY**: 13:00 - 22:00

Note: Adjust based on broker server time.

---

## Testing Configuration Created

Test files created for deadband testing:
- `MQL5/Profiles/Tester/TrendStratATR_cs_db_test.set`
- `Configs/db_test.ini`

---

## Summary

All Phase 7 and Phase 8 features are implemented and compiled successfully. The code adds:

1. **WFO Framework** - Placeholder for walk-forward optimization with efficiency tracking
2. **Multi-Timeframe Deadband** - 6 different filters that can block or reduce position size
3. **Session Management** - Control which sessions are allowed for trading
4. **Volatility Guards** - Rollover protection and shock detection

Both features are disabled by default (`EnableWFO=false`, `EnableDeadband=false`) so existing behavior is unchanged unless explicitly enabled.

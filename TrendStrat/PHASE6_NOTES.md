# Phase 6 Implementation Notes - Neck Breaker

## Completed Tasks

- [x] Phase 1: Core Bug Fixes (iATR handle, division by zero)
- [x] Phase 2: Framework improvements
- [x] Phase 3: Risk management enhancements
- [x] Phase 4: Additional features
- [x] Phase 5: Van Tharp SQN OnTester implementation
- [x] Phase 6: 2-Stage Mini Neck Breaker implementation

## Pending Tasks

- [ ] Phase 7: Dashboard/Panel enhancements
- [ ] Phase 8: Final testing and optimization
- [ ] Signal Strategy Investigation - Currently 18% win rate, NB requires ~33% for breakeven

---

## Key Learnings from Neck Breaker Implementation

### 1. NB Multiplier Formula (Critical)

From Excel analysis (`NeckBreaker_clean.xlsx`):

```
Multiplier = Risk:Reward Ratio + 1
```

| R:R Ratio | Multiplier | Stage 2 Lots (if Stage1=0.01) |
|-----------|------------|-------------------------------|
| 1.5       | 2.5        | 0.025                         |
| 2.0       | 3.0        | 0.03                          |
| 3.0       | 4.0        | 0.04                          |
| 4.0       | 5.0        | 0.05                          |

**Why it works**: The multiplier ensures that a single Stage 2 win recovers all previous losses plus profit.

### 2. Win Rate Requirements

For NB to be profitable with a given R:R:
- At R:R = 2.0: Need ~33% win rate minimum
- At R:R = 1.5: Need ~40% win rate minimum
- At R:R = 3.0: Need ~25% win rate minimum

**Current Strategy Problem**: Backtest showed 18% win rate - below the threshold for any reasonable R:R.

### 3. Implementation Architecture

```
NB State Machine:
┌─────────────┐     WIN      ┌─────────────┐
│   Stage 1   │ ──────────▶  │   Stage 2   │
│ (Base Lots) │              │ (Mult×Lots) │
└─────────────┘              └─────────────┘
      ▲                            │
      │            LOSS            │
      └────────────────────────────┘
                   │
              WIN at Stage 2
                   │
                   ▼
           Cycle Complete
           (Reset to Stage 1)
```

### 4. GlobalVariables for Persistence

NB state must persist across EA restarts:
- `NB_CurrentStage` - Current stage (1 or 2)
- `NB_CyclesCompleted` - Cycles completed in current set
- `NB_ConsecutiveWins` - Win streak tracking
- `NB_AccumulatedProfit` - Session profit tracking

Use `GlobalVariableSet()` / `GlobalVariableGet()` with symbol-specific prefixes.

### 5. MQL5 Integration Points

Key modifications needed:
1. **OnInit()**: Load NB state, validate parameters
2. **OnTradeTransaction()**: Track trade results even without RecoveryMode
3. **Trade execution**: Use `GetPositionLots()` to override standard sizing when NB active
4. **Trade comments**: Include NB stage info for debugging

---

## Backtest Results (NB Enabled)

**Configuration:**
- Symbol: EURUSD
- Period: M1
- Dates: 2025.10.01 - 2026.01.15
- NeckBreakerMode: NB_MINI (1)
- NB_Stage1_Lots: 0.01
- NB_CyclesBeforeTakeProfit: 2
- NB_UseAutoMultiplier: true
- R:R: 2.0 (Multiplier = 3.0)

**Results:**
- Total Trades: 49
- Net Profit: -$7.13 (loss)
- Win Rate: 18%
- NB System: Working correctly (stages, multipliers, resets verified)

**Conclusion**: NB implementation is correct, but signal strategy needs improvement before NB can be profitable.

---

## Code Reference

Key functions in `TrendStratATR_cs.mq5`:

| Function | Lines | Purpose |
|----------|-------|---------|
| `CalculateMiniNBLot()` | 2138-2176 | Calculate lot size based on NB stage |
| `HandleMiniNBResult()` | 2178-2212 | Process trade result, advance/reset stages |
| `NB_FullReset()` | 2214-2222 | Reset all NB state variables |
| `NB_SaveState()` | 2224-2234 | Persist state to GlobalVariables |
| `NB_LoadState()` | 2236-2248 | Load state from GlobalVariables |
| `GetPositionLots()` | 2250-2260 | Return NB lots or standard lots |

---

## Next Steps

1. **Signal Strategy Investigation**
   - Analyze why win rate is only 18%
   - Review Ichimoku + 3-candle pattern logic
   - Consider additional filters or timeframe analysis

2. **Phase 7: Dashboard Enhancements**
   - Add NB stage display to panel
   - Show accumulated profit/cycles

3. **Phase 8: Final Testing**
   - Forward testing with improved signals
   - Multi-symbol testing
   - Edge case handling

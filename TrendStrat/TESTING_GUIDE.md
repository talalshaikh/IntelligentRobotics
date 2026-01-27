# TrendStrat Deadband EA - Testing Guide

**Version:** 1.0
**Date:** January 17, 2026
**Target:** Phase 1 MVP Testing & Optimization

---

## Table of Contents

1. [Testing Stages Overview](#1-testing-stages-overview)
2. [Pre-Testing Checklist](#2-pre-testing-checklist)
3. [Strategy Tester Configuration](#3-strategy-tester-configuration)
4. [Stage-by-Stage Testing](#4-stage-by-stage-testing)
5. [Optimization Parameters](#5-optimization-parameters)
6. [Optimization Strategy](#6-optimization-strategy)
7. [Walk-Forward Validation](#7-walk-forward-validation)
8. [Automated Testing with Python](#8-automated-testing-with-python)
9. [Results Analysis](#9-results-analysis)
10. [Common Issues & Debugging](#10-common-issues--debugging)

---

## 1. Testing Stages Overview

| Stage | Name | Purpose | When to Run |
|-------|------|---------|-------------|
| 0 | Compile Check | No errors, minimal warnings | After each code change |
| 1 | Visual Validation | Verify chart objects, SL/TP placement | After SignalEngine done |
| 2 | Logic Validation | Single symbol, verify all modules work | After all engines integrated |
| 3 | Multi-Symbol Test | Validate across FX majors | After Stage 2 passes |
| 4 | Parameter Optimization | Find robust parameter sets | After Stage 3 passes |
| 5 | Walk-Forward Test | Out-of-sample validation | After optimization |
| 6 | Demo Trading | Real-time validation | Before live deployment |

---

## 2. Pre-Testing Checklist

### 2.1 Compilation Verification
```
[ ] Compile with 0 errors
[ ] Warnings < 5 (ideally 0)
[ ] No "implicit conversion" warnings
[ ] No "variable not used" warnings for critical vars
```

### 2.2 Code Validation
```
[ ] All indicator handles cached (not created per tick)
[ ] Handles released in OnDeinit()
[ ] All divisions guarded against zero
[ ] No bar[0] used for entry decisions (only bar[1]+)
[ ] GlobalVariables used for state persistence
[ ] Magic number set correctly
```

### 2.3 Input Parameters
```
[ ] All inputs have sensible defaults
[ ] Min/max bounds defined for optimization
[ ] Enums used for mode selections
[ ] Comments describe each parameter
```

---

## 3. Strategy Tester Configuration

### 3.1 Basic Settings

| Setting | Value | Notes |
|---------|-------|-------|
| Symbol | EURUSD | Start with most liquid pair |
| Timeframe | M1 | Matches TrendStrat signal TF |
| Date Range | 2023.01.01 - 2024.12.31 | 2 years for statistical significance |
| Modeling | Every tick based on real ticks | Most accurate, slowest |
| Deposit | 10000 USD | Standard test account |
| Leverage | 1:100 | Typical retail leverage |
| Optimization | Slow complete / Fast genetic | Depends on parameter count |

### 3.2 Modeling Modes

| Mode | Speed | Accuracy | Use Case |
|------|-------|----------|----------|
| Open prices only | Fastest | Low | Quick logic check |
| 1 minute OHLC | Fast | Medium | Initial optimization |
| Every tick | Slow | High | Final validation |
| Every tick based on real ticks | Slowest | Highest | Production validation |

### 3.3 Optimization Criterion

Use **Custom max** to leverage your OnTester() function:

```mql5
// Your OnTester returns a fitness score 0-1
// Higher = better (genetic algo maximizes)
// See IMPLEMENTATION_PLAN.md for full implementation
```

---

## 4. Stage-by-Stage Testing

### Stage 0: Compile Check

**Goal:** Ensure code compiles without errors

```
1. Open MetaEditor
2. Press F7 (Compile)
3. Check Errors tab: Must be 0
4. Check Warnings tab: Should be < 5
```

**Common Errors:**
| Error | Cause | Fix |
|-------|-------|-----|
| `'xxx' - undeclared identifier` | Missing variable/function | Check spelling, add declaration |
| `'xxx' - function not defined` | Missing function body | Implement the function |
| `array out of range` | Index beyond array size | Add bounds checking |

---

### Stage 1: Visual Validation

**Goal:** Verify UI elements and trade visualization

**Settings:**
```
Mode: Visual mode (checkbox ON)
Speed: Slowest (slider left)
Date: 1 week of data
```

**Checklist:**
```
[ ] Dashboard displays on chart
[ ] Dashboard updates each bar
[ ] Regime state shows correctly
[ ] Deadband state (GREEN/YELLOW/RED) displays
[ ] Signal arrows appear at entry points
[ ] SL line is visible and reasonable (not at 0)
[ ] TP line is visible and reasonable
[ ] Trade comment contains useful info
```

**Visual Validation Script:**
```mql5
// Add to OnTick() temporarily for debugging
if(MQLInfoInteger(MQL_VISUAL_MODE)) {
    Comment(
        "=== DEBUG ===\n",
        "ATR: ", DoubleToString(atrValue, 5), "\n",
        "Deadband: ", DeadbandStateToString(deadbandState), "\n",
        "Signal: ", SignalToString(signal), "\n",
        "Lots: ", DoubleToString(lots, 2), "\n",
        "SL: ", DoubleToString(sl, 5), "\n",
        "TP: ", DoubleToString(tp, 5)
    );
}
```

---

### Stage 2: Logic Validation (Single Symbol)

**Goal:** Verify all modules work together correctly

**Settings:**
```
Symbol: EURUSD
Date: 2024.01.01 - 2024.06.30 (6 months)
Mode: Every tick
Visual: OFF (faster)
```

**Validation Checks:**

#### 2.1 Trade Count
```
Expected: ~125 trades (1/day × 250 days × 50% filter rate)
If 0 trades: Signal or deadband too restrictive
If 500+ trades: Filter not working
```

#### 2.2 Deadband Blocking
Check CSV log for reason codes:
```bash
# Count trades blocked by each reason
grep "VWAP_DEADBAND" TrendStratLog.csv | wc -l
grep "MID_DEADBAND" TrendStratLog.csv | wc -l
grep "EQUILIBRIUM" TrendStratLog.csv | wc -l
grep "SPREAD_BLOCK" TrendStratLog.csv | wc -l
```

#### 2.3 Risk Limits
```
[ ] No trade exceeds RiskPercentPerTrade
[ ] Daily loss limit triggers correctly
[ ] Cooldown activates after consecutive losses
[ ] Max 1 trade per day enforced
```

#### 2.4 SL/TP Validation
```
[ ] SL distance = ATR × SL_ATR_Mult (approximately)
[ ] TP distance = SL × RiskRewardRatio
[ ] Prices normalized to symbol digits
[ ] No "invalid stops" errors in journal
```

---

### Stage 3: Multi-Symbol Validation

**Goal:** Confirm EA works across different pairs

**Symbols to Test:**
| Symbol | Characteristics | Expected Behavior |
|--------|-----------------|-------------------|
| EURUSD | Most liquid, tight spreads | Baseline performance |
| GBPUSD | Higher volatility | More trades blocked by shock guard |
| USDJPY | 3-digit pricing | Verify normalization works |
| AUDUSD | Lower volatility | Smaller position sizes |
| EURGBP | Cross pair, wider spreads | More spread blocks |

**Run Settings:**
```
Date: 2024.01.01 - 2024.06.30
Mode: Every tick based on real ticks
Parameters: Same defaults for all
```

**Cross-Symbol Validation:**
```
[ ] All symbols produce trades
[ ] No symbol has 0 trades
[ ] No symbol has error messages
[ ] Position sizing scales with volatility
[ ] Spread guard triggers more on wider-spread pairs
```

---

### Stage 4: Parameter Optimization

**Goal:** Find robust parameter combinations

See [Section 5: Optimization Parameters](#5-optimization-parameters) for detailed parameter ranges.

---

## 5. Optimization Parameters

### 5.1 Parameter Tiers

Optimize in order of importance:

#### Tier 1: Risk Parameters (Optimize First)
```mql5
input double RiskPercentPerTrade = 1.0;
// Start: 0.5 | Step: 0.25 | Stop: 2.0
// Combinations: 7

input double SL_ATR_Mult = 1.5;
// Start: 1.0 | Step: 0.25 | Stop: 3.0
// Combinations: 9

input double RiskRewardRatio = 2.0;
// Start: 1.5 | Step: 0.5 | Stop: 4.0
// Combinations: 6

// Total Tier 1: 7 × 9 × 6 = 378 combinations
```

#### Tier 2: Deadband Parameters (Optimize Second)
```mql5
input double VWAP_k_ATR = 0.5;
// Start: 0.3 | Step: 0.1 | Stop: 1.0
// Combinations: 8

input double Mid_k_ATR = 0.3;
// Start: 0.2 | Step: 0.1 | Stop: 0.8
// Combinations: 7

input double Eq_CompressionThreshold = 0.5;
// Start: 0.3 | Step: 0.1 | Stop: 0.8
// Combinations: 6

input double Eq_OverlapThreshold = 0.6;
// Start: 0.5 | Step: 0.1 | Stop: 0.9
// Combinations: 5

// Total Tier 2: 8 × 7 × 6 × 5 = 1,680 combinations
```

#### Tier 3: Signal Parameters (Optimize Third)
```mql5
input int TradeHour = 15;
// Start: 8 | Step: 1 | Stop: 18
// Combinations: 11

input double MinSignalConfidence = 0.6;
// Start: 0.4 | Step: 0.1 | Stop: 0.8
// Combinations: 5

input int AnalysisBars = 3;
// Start: 2 | Step: 1 | Stop: 5
// Combinations: 4

// Total Tier 3: 11 × 5 × 4 = 220 combinations
```

#### Tier 4: Guard Parameters (Usually Fixed)
```mql5
input double MaxSpreadPoints = 20;
// Start: 10 | Step: 5 | Stop: 30
// Combinations: 5

input double ShockMult = 3.0;
// Start: 2.0 | Step: 0.5 | Stop: 4.0
// Combinations: 5

input int CooldownBars = 60;
// Start: 30 | Step: 15 | Stop: 120
// Combinations: 7

// Total Tier 4: 5 × 5 × 7 = 175 combinations
```

### 5.2 Combination Count Warning

| Tiers | Parameters | Combinations | Time @ 1 pass/sec |
|-------|------------|--------------|-------------------|
| Tier 1 only | 3 | 378 | 6 minutes |
| Tier 1 + 2 | 7 | 635,040 | 7 days |
| Tier 1 + 2 + 3 | 10 | 139 million | Impossible |
| All tiers | 13 | 24 billion | Impossible |

**Solution:** Optimize in stages, use genetic algorithm, or reduce step granularity.

### 5.3 Parameter Sensitivity

| Parameter | Sensitivity | Notes |
|-----------|-------------|-------|
| RiskRewardRatio | HIGH | Directly affects expectancy |
| SL_ATR_Mult | HIGH | Too tight = stopped out, too wide = bad RR |
| VWAP_k_ATR | MEDIUM | Controls trade frequency |
| TradeHour | MEDIUM | Session-dependent edge |
| MaxSpreadPoints | LOW | Safety guard, not strategy |
| CooldownBars | LOW | Loss management, not entry |

---

## 6. Optimization Strategy

### 6.1 Sequential Optimization (Recommended)

```
┌─────────────────────────────────────────────────────────────┐
│                  OPTIMIZATION WORKFLOW                       │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Step 1: Risk Parameters                                    │
│  ───────────────────────                                    │
│  Optimize: RiskPercent, SL_ATR_Mult, RiskRewardRatio        │
│  Fixed: All others at defaults                              │
│  Passes: ~400                                               │
│  Time: ~7 minutes                                           │
│  Output: Best risk parameter set                            │
│                                                              │
│  Step 2: Deadband Parameters                                │
│  ──────────────────────────                                 │
│  Optimize: VWAP_k_ATR, Mid_k_ATR, Eq_Compression            │
│  Fixed: Risk params from Step 1                             │
│  Passes: ~1,700                                             │
│  Time: ~28 minutes                                          │
│  Output: Best deadband parameter set                        │
│                                                              │
│  Step 3: Signal Parameters                                  │
│  ────────────────────────                                   │
│  Optimize: TradeHour, MinSignalConfidence                   │
│  Fixed: Risk + Deadband from Steps 1-2                      │
│  Passes: ~55                                                │
│  Time: ~1 minute                                            │
│  Output: Best signal parameter set                          │
│                                                              │
│  Step 4: Fine-Tuning (Optional)                             │
│  ─────────────────────────────                              │
│  Use genetic algorithm with ALL parameters                  │
│  Start from: Best values from Steps 1-3                     │
│  Population: 128                                            │
│  Generations: 50                                            │
│  Output: Polished final parameter set                       │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### 6.2 Genetic Algorithm Settings

For 7+ parameters, use genetic optimization:

```
Optimization: Fast genetic
Population size: 128 (or 256 for thorough)
Generations: 50-100
Mutation: 10%
Crossover: 80%
```

### 6.3 Optimization Criterion Selection

| Criterion | Use When |
|-----------|----------|
| Custom max | Always (uses your OnTester) |
| Balance max | Quick sanity check |
| Profit Factor max | Conservative, fewer trades |
| Sharpe max | Risk-adjusted returns |
| Recovery Factor max | Drawdown-focused |
| Complex Criterion | MT5's built-in multi-factor |

**Recommended:** Always use **Custom max** with your improved OnTester function.

---

## 7. Walk-Forward Validation

### 7.1 What is Walk-Forward?

```
┌─────────────────────────────────────────────────────────────┐
│              WALK-FORWARD CONCEPT                            │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Window 1:                                                  │
│  [====== IS (Optimize) ======][=== OOS (Test) ===]         │
│  Jan 1 ──────────────── Apr 1 ──────────────── May 1       │
│                                                              │
│  Window 2:                                                  │
│       [====== IS (Optimize) ======][=== OOS (Test) ===]    │
│       Feb 1 ──────────────── May 1 ──────────────── Jun 1  │
│                                                              │
│  Window 3:                                                  │
│            [====== IS (Optimize) ======][=== OOS ===]      │
│            Mar 1 ──────────────── Jun 1 ────────── Jul 1   │
│                                                              │
│  Result: Aggregate OOS performance = realistic expectation  │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### 7.2 Window Configuration

For TrendStrat (1 trade/day on M1):

| Window Type | IS Period | OOS Period | Trades (IS) | Trades (OOS) |
|-------------|-----------|------------|-------------|--------------|
| Conservative | 6 weeks | 2 weeks | ~30 | ~10 |
| Standard | 4 weeks | 1 week | ~20 | ~5 |
| Aggressive | 2 weeks | 1 week | ~10 | ~5 |

**Recommendation:** Use 4-week IS, 1-week OOS for balance between sample size and adaptability.

### 7.3 Walk-Forward with MT5 Built-in

1. Enable "Forward" in Strategy Tester
2. Set forward period (e.g., 1/4 = 25% of range)
3. Run optimization
4. Check "Forward Results" tab

### 7.4 Walk-Forward Efficiency (WFE)

```
WFE = (OOS Performance / IS Performance) × 100%

WFE > 50%: Good robustness
WFE 30-50%: Acceptable
WFE < 30%: Likely overfit
```

---

## 8. Automated Testing with Python

### 8.1 Existing Scripts

Your project has automation scripts in `/other/`:

```
/other/
├── mt5_test.py              # Basic optimizer runner
├── mt5_test_v2_forward.py   # Forward testing support
├── dateExtractor.py         # ATR regime classification
└── dateExtractor_Forward.py # Date range converter
```

### 8.2 Walk-Forward Runner (To Be Created)

```python
# walk_forward_runner.py
import subprocess
from datetime import datetime, timedelta

def generate_windows(start_date, end_date, is_weeks=4, oos_weeks=1):
    """Generate rolling walk-forward windows."""
    windows = []
    current = start_date

    while current + timedelta(weeks=is_weeks+oos_weeks) <= end_date:
        is_start = current
        oos_start = current + timedelta(weeks=is_weeks)
        oos_end = oos_start + timedelta(weeks=oos_weeks)

        windows.append({
            'is_start': is_start.strftime('%d.%m.%Y'),
            'oos_start': oos_start.strftime('%d.%m.%Y'),
            'oos_end': oos_end.strftime('%d.%m.%Y')
        })

        current += timedelta(weeks=1)  # Rolling weekly

    return windows

def run_optimization(window):
    """Run MT5 optimization for a single window."""
    # Format: IS_START - FORWARD_START - END
    date_str = f"{window['is_start']} - {window['oos_start']} - {window['oos_end']}"

    # Call existing mt5_test_v2_forward.py
    subprocess.run([
        'python', 'mt5_test_v2_forward.py',
        '--dates', date_str,
        '--symbol', 'EURUSD',
        '--expert', 'TrendStratDeadband'
    ])

# Example usage
windows = generate_windows(
    datetime(2023, 1, 1),
    datetime(2024, 12, 31),
    is_weeks=4,
    oos_weeks=1
)

for i, w in enumerate(windows):
    print(f"Window {i+1}: IS {w['is_start']}-{w['oos_start']}, OOS {w['oos_start']}-{w['oos_end']}")
    run_optimization(w)
```

### 8.3 Results Aggregation

```python
# aggregate_results.py
import pandas as pd
import glob

def aggregate_walk_forward_results(results_dir):
    """Aggregate all walk-forward window results."""
    all_results = []

    for file in glob.glob(f"{results_dir}/*.csv"):
        df = pd.read_csv(file)
        # Extract IS and OOS metrics
        all_results.append({
            'window': file,
            'is_profit': df['is_profit'].iloc[0],
            'oos_profit': df['oos_profit'].iloc[0],
            'is_sharpe': df['is_sharpe'].iloc[0],
            'oos_sharpe': df['oos_sharpe'].iloc[0],
            'wfe': df['oos_profit'].iloc[0] / df['is_profit'].iloc[0] * 100
        })

    results_df = pd.DataFrame(all_results)

    # Summary
    print(f"Total Windows: {len(results_df)}")
    print(f"Aggregate IS Profit: ${results_df['is_profit'].sum():.2f}")
    print(f"Aggregate OOS Profit: ${results_df['oos_profit'].sum():.2f}")
    print(f"Average WFE: {results_df['wfe'].mean():.1f}%")
    print(f"Win Rate (OOS profitable): {(results_df['oos_profit'] > 0).mean()*100:.1f}%")

    return results_df
```

---

## 9. Results Analysis

### 9.1 Key Metrics to Evaluate

| Metric | Good | Acceptable | Poor |
|--------|------|------------|------|
| Net Profit | > $5,000 | $1,000-5,000 | < $1,000 |
| Profit Factor | > 1.5 | 1.2-1.5 | < 1.2 |
| Sharpe Ratio | > 1.5 | 1.0-1.5 | < 1.0 |
| Max Drawdown | < 10% | 10-20% | > 20% |
| Recovery Factor | > 3.0 | 1.5-3.0 | < 1.5 |
| Win Rate | > 45% | 35-45% | < 35% |
| Trades | > 100 | 50-100 | < 50 |

### 9.2 Overfitting Warning Signs

```
RED FLAGS:
[ ] Very high IS Sharpe (> 3.0) but low OOS Sharpe (< 1.0)
[ ] Perfect equity curve (too smooth)
[ ] Parameter values at extreme bounds
[ ] Tiny parameter changes cause large performance swings
[ ] Only works on one symbol
[ ] Trades cluster around specific dates (data snooping)
```

### 9.3 Robustness Checks

#### Parameter Stability Test
```
For each top-10 optimization result:
  Run with parameters ±10%
  If Sharpe drops > 30%: UNSTABLE
  If Sharpe drops < 10%: ROBUST
```

#### Out-of-Sample Validation
```
Optimize on: 2023.01.01 - 2023.12.31
Test on:     2024.01.01 - 2024.06.30

OOS Sharpe > 50% of IS Sharpe = ACCEPTABLE
OOS Sharpe > 70% of IS Sharpe = GOOD
OOS Sharpe > 90% of IS Sharpe = EXCELLENT (or suspicious)
```

### 9.4 Report Template

```
╔═══════════════════════════════════════════════════════════════╗
║           OPTIMIZATION REPORT - TrendStrat Deadband            ║
╠═══════════════════════════════════════════════════════════════╣
║ Date: 2026-01-17                                               ║
║ Symbol: EURUSD                                                 ║
║ Period: 2023.01.01 - 2024.12.31                               ║
║ Optimization: Sequential (Tier 1 → Tier 2 → Tier 3)           ║
╠═══════════════════════════════════════════════════════════════╣
║                                                                ║
║ BEST PARAMETERS                                                ║
║ ───────────────                                                ║
║ RiskPercentPerTrade: 1.25                                     ║
║ SL_ATR_Mult: 1.75                                             ║
║ RiskRewardRatio: 2.5                                          ║
║ VWAP_k_ATR: 0.6                                               ║
║ Mid_k_ATR: 0.4                                                ║
║ TradeHour: 14                                                 ║
║                                                                ║
║ IN-SAMPLE RESULTS                                              ║
║ ─────────────────                                              ║
║ Net Profit: $8,234                                            ║
║ Profit Factor: 1.72                                           ║
║ Sharpe Ratio: 1.89                                            ║
║ Max Drawdown: 8.3%                                            ║
║ Trades: 287                                                   ║
║ Win Rate: 47.2%                                               ║
║                                                                ║
║ OUT-OF-SAMPLE RESULTS (if walk-forward)                        ║
║ ───────────────────────────────────────                        ║
║ Net Profit: $3,421                                            ║
║ Sharpe Ratio: 1.24                                            ║
║ WFE: 65.6%                                                    ║
║                                                                ║
║ ROBUSTNESS: ██████████░░░░░░ 67% (ACCEPTABLE)                 ║
║                                                                ║
╚═══════════════════════════════════════════════════════════════╝
```

---

## 10. Common Issues & Debugging

### 10.1 Zero Trades

| Possible Cause | Diagnosis | Fix |
|----------------|-----------|-----|
| Deadband too tight | Check CSV log for block reasons | Increase VWAP_k_ATR, Mid_k_ATR |
| Spread too high | Check MaxSpreadPoints vs actual | Increase MaxSpreadPoints |
| Wrong session | TradeHour outside active session | Adjust TradeHour |
| Signal never fires | MinSignalConfidence too high | Lower MinSignalConfidence |
| ATR bounds wrong | ATR outside LOWER/UPPER bounds | Widen ATR bounds |

### 10.2 Too Many Trades

| Possible Cause | Diagnosis | Fix |
|----------------|-----------|-----|
| Deadband too wide | No blocking in logs | Decrease VWAP_k_ATR, Mid_k_ATR |
| 1/day limit broken | Multiple trades same day | Check MaxTradesPerDay logic |
| Signal too sensitive | Low confidence threshold | Increase MinSignalConfidence |

### 10.3 Unrealistic Results

| Symptom | Likely Cause | Fix |
|---------|--------------|-----|
| 10000%+ return | Future leak (bar[0] used) | Audit all CopyRates calls |
| Perfect win rate | Look-ahead bias | Check indicator shifts |
| Trades at exact highs/lows | Data snooping | Use out-of-sample test |
| Only wins on specific dates | Curve fitting | Use walk-forward |

### 10.4 Journal Error Messages

| Error | Cause | Fix |
|-------|-------|-----|
| "Invalid stops" | SL/TP too close to price | Increase SL_ATR_Mult |
| "Not enough money" | Position too large | Decrease RiskPercentPerTrade |
| "Market closed" | Trading outside hours | Check SessionManager |
| "Trade context busy" | Multiple trade attempts | Add retry logic with delay |
| "Array out of range" | Insufficient history | Add Bars() check before CopyRates |

### 10.5 Debug Logging

Add to your EA for troubleshooting:

```mql5
// Enable in OnInit
input bool DebugMode = true;

void DebugLog(string message) {
    if(DebugMode) {
        Print("[DEBUG] ", TimeToString(TimeCurrent()), " | ", message);
    }
}

// Usage
DebugLog(StringFormat("ATR=%.5f, Deadband=%s, Signal=%s",
    atrValue,
    DeadbandStateToString(deadbandState),
    SignalToString(signal)
));
```

---

## Appendix A: Quick Reference Card

### Optimization Command Summary

```
STAGE 1 - RISK PARAMS:
Optimize: RiskPercentPerTrade, SL_ATR_Mult, RiskRewardRatio
Criterion: Custom max
Expected time: 7 minutes

STAGE 2 - DEADBAND PARAMS:
Optimize: VWAP_k_ATR, Mid_k_ATR, Eq_CompressionThreshold
Fixed: Best from Stage 1
Criterion: Custom max
Expected time: 28 minutes

STAGE 3 - SIGNAL PARAMS:
Optimize: TradeHour, MinSignalConfidence
Fixed: Best from Stages 1-2
Criterion: Custom max
Expected time: 1 minute

VALIDATION:
Mode: Every tick based on real ticks
Forward: 25% of range
Symbol: EURUSD, then GBPUSD, USDJPY
```

### Key Files

```
/Experts/TrendStratDeadband.mq5     # Main EA
/Include/TrendStratDeadband/*.mqh   # Modules
/Files/TrendStratLog.csv            # Audit log
/other/mt5_test_v2_forward.py       # Automation
/TESTING_GUIDE.md                   # This document
```

---

*Testing Guide for TrendStrat Deadband EA v1.0*
*Last Updated: January 17, 2026*

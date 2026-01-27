# Mean Reversion EA - Development Plan

## Project Overview

**Goal**: Build an automated MT5 Expert Advisor for Forex trading using Mean Reversion strategy with walk-forward optimization.

**Target Metrics**:
- Risk/Reward Ratio: >= 1.5
- Trade Frequency: 20-40 trades/month
- Max Drawdown: <= 20%
- Pairs: EUR/USD, GBP/USD, USD/JPY, USD/CHF
- Timeframe: H1

---

## Strategy Logic

### Entry Conditions (Mean Reversion)

**Long Entry**:
- Price closes below lower Bollinger Band
- RSI < Oversold level (25-35)
- ADX < Threshold (25-40) - indicates ranging market

**Short Entry**:
- Price closes above upper Bollinger Band
- RSI > Overbought level (60-75)
- ADX < Threshold (25-40)

### Exit Conditions
- Stop Loss: ATR × Multiplier (1.5-2.5)
- Take Profit: SL × RR Ratio (1.5-3.0)
- Friday close: Close all positions before weekend

---

## File Structure

```
MQL5/
├── Experts/
│   └── MeanReversionEA/
│       └── MeanReversionEA.mq5          # Main EA file
├── Include/
│   └── MeanReversionEA/
│       ├── Defines.mqh                   # Constants and enums
│       ├── InputParameters.mqh           # Input parameters
│       ├── Utilities.mqh                 # Helper functions
│       ├── IndicatorManager.mqh          # Indicator handles
│       ├── SignalGenerator.mqh           # Entry signal logic
│       ├── RiskManager.mqh               # Position sizing
│       ├── TradeManager.mqh              # Order execution
│       ├── SessionFilter.mqh             # Trading hours
│       ├── RegimeFilter.mqh              # Market regime detection
│       ├── DriftDetector.mqh             # Performance monitoring
│       ├── ParameterLoader.mqh           # External param loading
│       └── RegimeLogger.mqh              # Walk-forward logging
├── Presets/
│   └── MeanReversionEA/
│       ├── MeanReversionEA_Optimize.set  # Optimization ranges
│       ├── MeanReversionEA_ForwardTest.set
│       └── MeanReversionEA_Cluster.set   # ML-selected params
└── Scripts/
    ├── MLParameterSelector.py            # ML parameter selection
    └── WalkForwardSelector.mq5           # MQL5 param selector
```

---

## Parameters to Optimize

| Parameter | Range | Step | Purpose |
|-----------|-------|------|---------|
| InpBBPeriod | 15-30 | 5 | Bollinger Bands lookback |
| InpBBDeviation | 1.5-2.5 | 0.25 | Band width |
| InpRSIPeriod | 7-21 | 7 | RSI calculation period |
| InpRSIOversold | 25-40 | 5 | Buy threshold |
| InpRSIOverbought | 60-75 | 5 | Sell threshold |
| InpADXPeriod | 10-18 | 4 | ADX calculation period |
| InpADXThreshold | 20-40 | 5 | Max ADX for entry |
| InpATRPeriod | 10-18 | 4 | ATR for SL/TP |
| InpATRMultiplier | 1.5-3.0 | 0.25 | SL = ATR × this |
| InpRiskRewardRatio | 1.5-3.0 | 0.25 | TP = SL × this |

---

## Walk-Forward Optimization Process

### Phase 1: Training (2-3 weeks of data)
1. Run optimization in MT5 Strategy Tester
2. Export results to XML
3. Run ML parameter selector
4. Select parameters using cluster/ensemble method

### Phase 2: Forward Test (1 week)
1. Load selected parameters
2. Run single backtest on unseen data
3. Compare results to training expectations

### Phase 3: Validation
| Metric | Pass If |
|--------|---------|
| Profit Factor | >= 70% of training |
| Max Drawdown | <= 150% of training |
| Win Rate | >= 50% of training |
| Net Profit | > $0 |

### Phase 4: Iterate
- Run 10-15 walk-forward cycles
- Accept strategy if > 60% of cycles pass
- Re-optimize quarterly or after significant drift

---

## ML Parameter Selection

### Methods Implemented

1. **Robustness Score**: Weighted combination of PF, RF, Sharpe, DD, trades
2. **Random Forest Classifier**: Predicts OOS profitability
3. **K-Means Clustering**: Finds stable parameter regions
4. **Ensemble**: Combines all methods

### Feature Importance (from ML analysis)
1. ADX Threshold: 19.2%
2. ADX Period: 14.7%
3. RSI Overbought: 12.8%
4. ATR Multiplier: 9.4%
5. RR Ratio: 8.9%

### Recommended Parameters (Cluster Method)
```
InpBBPeriod=15
InpBBDeviation=1.50
InpRSIPeriod=7
InpRSIOversold=25
InpRSIOverbought=60
InpADXPeriod=10
InpADXThreshold=25
InpRiskRewardRatio=2.25
InpATRPeriod=10
InpATRMultiplier=2.50
```

---

## Test Results Summary

### Training Period: 2024.12.30 - 2025.01.11

| Method | Profit | PF | DD% | Trades |
|--------|--------|-----|-----|--------|
| Top by Profit | $804 | 8.07 | 2.24% | 7 |
| ML Cluster | $544 | 4.96 | 1.60% | 5 |
| ML Pure | $53 | 1.12 | 5.55% | 8 |

### Forward Test: 2025.01.12 - 2025.01.18

| Params | Result | PF | DD% | Trades | Status |
|--------|--------|-----|-----|--------|--------|
| Top by Profit | -$147 | 0.00 | 1.97% | 1 | FAIL |
| ML Cluster | TBD | TBD | TBD | TBD | Pending |

---

## Known Issues

1. **Low Trade Frequency**: Strategy generates 3-10 trades in 2 weeks vs target 10-20
2. **Short Trades Underperform**: Longs ~50% WR, Shorts ~23% WR
3. **Overfitting Risk**: High in-sample performance doesn't generalize
4. **Single Trade Forward Test**: Not statistically significant

---

## Potential Improvements

1. **Long-Only Mode**: Disable short trades (known to underperform)
2. **Multi-Pair Testing**: Run on all 4 pairs simultaneously
3. **Regime Filter**: Enable regime filter with aligned ADX threshold
4. **Longer Backtest**: Use 6-12 months of data for training
5. **Deep Learning**: LSTM/Transformer for market regime prediction
6. **Reinforcement Learning**: Learn optimal entry/exit directly from price action

---

## Commands Reference

### Compile EA (Mac with Wine)
```bash
export WINEPREFIX="/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5"
cd "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5"
"/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64" metaeditor64.exe /compile:"MQL5\Experts\MeanReversionEA\MeanReversionEA.mq5"
```

### Run ML Parameter Selector
```bash
source /Users/talalshaikh/Development/super/MQL5/Scripts/.venv/bin/activate
python /Users/talalshaikh/Development/super/MQL5/Scripts/MLParameterSelector.py
```

### Copy Files to MT5
```bash
cp -r /Users/talalshaikh/Development/super/MQL5/Experts/MeanReversionEA/ "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/MeanReversionEA/"

cp -r /Users/talalshaikh/Development/super/MQL5/Include/MeanReversionEA/ "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Include/MeanReversionEA/"
```

---

## Next Steps

1. [ ] Run forward test with ML Cluster parameters
2. [ ] Test long-only mode
3. [ ] Extend training period to 3 months
4. [ ] Run walk-forward on multiple pairs
5. [ ] Implement LSTM regime predictor
6. [ ] Build automated walk-forward pipeline

---

## References

- MT5 Documentation: https://www.mql5.com/en/docs
- Walk-Forward Analysis: Pardo, R. "The Evaluation and Optimization of Trading Strategies"
- ML for Trading: López de Prado, M. "Advances in Financial Machine Learning"

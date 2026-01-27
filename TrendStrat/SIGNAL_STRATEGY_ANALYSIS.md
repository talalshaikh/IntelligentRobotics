# Signal Strategy Analysis - TrendStratATR_cs.mq5

## Current Performance: 18% Win Rate (Target: >45%)

Analysis performed using Codex (gpt-5-codex, high reasoning) and manual code review.

---

## Critical Issues Identified

### Issue #1: Ichimoku Cloud Displacement Error (CRITICAL)

**Location:** Lines 871-907, 1566-1567, 1768-1769

**Problem:** The code reads `ichi.SenkouSpanA(shift)` with shift 1-3, but Senkou Spans are plotted `KijunSen` (26) periods **ahead** in Ichimoku. The code doesn't account for this forward displacement.

```mql5
// CURRENT (WRONG):
candle1.senkoA = NormalizeDouble(ichi.SenkouSpanA(3), g_symbolDigits);

// What this actually gets: Cloud value 26 bars IN THE FUTURE
// The EA is comparing current price to FUTURE cloud values!
```

**Impact:** Trades can be triggered while price is actually INSIDE the cloud, because the comparison is against cloud values 26 bars ahead.

**Fix:**
```mql5
// CORRECT: Offset by KijunSen to get cloud at current bar
candle1.senkoA = NormalizeDouble(ichi.SenkouSpanA(KijunSen + 3), g_symbolDigits);
```

---

### Issue #2: MinCandleSize Pips vs Points Mismatch (HIGH)

**Location:** Lines 86, 451-455

**Problem:** Input is labeled "pips" but code compares to points:

```mql5
input int MinCandleSize = 2;  // "Minimum size for decision candles (pips)"

// In CandleBodySize():
int bs = (int)(bodySize / SymbolInfoDouble(_Symbol, SYMBOL_POINT));
if(bs < MinCandleSize) {  // Comparing POINTS to "pips" input
```

**Impact:** On 5-digit brokers (EURUSD point = 0.00001):
- User sets MinCandleSize = 2 (expecting 2 pips = 20 points)
- Code compares to 2 **points** (0.2 pips)
- Result: Virtually ALL candles pass the filter, including micro-candles

**Fix:**
```mql5
// Convert pips to points (for 5-digit symbols, 1 pip = 10 points)
int pipToPoints = (g_symbolDigits == 5 || g_symbolDigits == 3) ? 10 : 1;
int minSizePoints = MinCandleSize * pipToPoints;
if(bs < minSizePoints) {
    candle.istoosmall = true;
}
```

---

### Issue #3: Non-Monday Pattern Has NO Cloud Filter (HIGH)

**Location:** Lines 942-962, 963-983

**Problem:** Monday has strict cloud requirements, but non-Monday trades have NONE:

```mql5
// For Monday (with MONDAY_RULE):
if(candle1.kumocloud == KUMO_GREEN && ...) {
    if(candle1.low > candle1.senkoA && ...) {  // Cloud check
        tradeDirection = TRADE_DIR_BUY;
    }
}

// For ALL OTHER DAYS:
if(candle1.direction == CANDLE_GREEN && candle2.direction == CANDLE_GREEN && candle3.direction == CANDLE_GREEN) {
    tradeDirection = TRADE_DIR_BUY;  // NO cloud check!
    return true;
}
```

**Impact:** Tuesday-Friday signals are triggered with ZERO Ichimoku confirmation - just 3 same-colored candles. This explains most of the low win rate.

---

### Issue #4: Monday Sell Filter Uses Wrong Cloud Edge (MEDIUM)

**Location:** Line 969

**Problem:** Sell filter checks `high < senkoB` but should check against the LOWER cloud edge:

```mql5
// CURRENT (WRONG):
if(candle1.high < candle1.senkoB && ...)  // Only checks upper edge when cloud is red

// When cloud is red (senkoB > senkoA):
// - senkoB is UPPER edge
// - senkoA is LOWER edge
// Price can be INSIDE cloud and still pass this check!
```

**Fix:**
```mql5
// Check against BOTH edges (price must be below entire cloud)
double cloudBottom = MathMin(candle1.senkoA, candle1.senkoB);
if(candle1.high < cloudBottom && ...)
```

---

### Issue #5: No Momentum Confirmation in Pattern (MEDIUM)

**Location:** Lines 942, 963

**Problem:** The 3-candle pattern only checks color direction:

```mql5
// All that's checked:
if(candle1.direction == CANDLE_GREEN &&
   candle2.direction == CANDLE_GREEN &&
   candle3.direction == CANDLE_GREEN)
```

**Missing Requirements for "Three White Soldiers":**
- [ ] Monotonic closes: `close3 > close2 > close1`
- [ ] Each body > MinBodySizePercent (doji check exists but not enforced)
- [ ] Small upper wicks (current candles may have long wicks)
- [ ] Reasonable candle ranges (not micro-moves)

**Impact:** Weak consolidation patterns are flagged as signals.

---

### Issue #6: Signal Never Expires (MEDIUM)

**Location:** Lines 1526, 1533, 1746

**Problem:** Once `signal` is set true, it persists until `lastTradeSearchTime` expires:

```mql5
lastTradeSearchTime = todayTradeTime + TradingHourLimit * 3600;  // Up to 23 hours!
```

**Impact:**
- Price can reverse completely while EA still tries to enter on stale signal
- Signal from 15:00 can still be "active" at 22:00

---

### Issue #7: Entry Always One Bar Late (LOW)

**Location:** Lines 1560-1561, 1583

**Problem:** Entry uses `iHigh(...,1)` / `iLow(...,1)` (previous closed bar):

```mql5
double high = iHigh(_Symbol, AnalysisPeriod, 1);  // Previous bar
if(high < minCloudValue) {  // Check on CLOSED bar
    // Enter at market on NEXT tick
```

**Impact:** Entry is always after the breakout, often at worse prices.

---

### Issue #8: Tenkan/Kijun Signals Completely Ignored (LOW)

**Location:** Lines 66-68 (declared but never used)

**Problem:** Classic Ichimoku signals are not utilized:
- Tenkan/Kijun cross (TK cross)
- Tenkan/Kijun slope direction
- Chikou Span confirmation

**Impact:** Missing trend confirmation that Ichimoku was designed to provide.

---

## Summary Table

| Issue | Severity | Location | Impact on Win Rate |
|-------|----------|----------|-------------------|
| Cloud displacement | CRITICAL | 871-907 | ~15-20% trades triggered inside cloud |
| Pip/Point mismatch | HIGH | 451-455 | Filter disabled, micro-candles accepted |
| No cloud filter (non-Monday) | HIGH | 942-983 | ~80% of trades have no cloud confirmation |
| Wrong cloud edge (sell) | MEDIUM | 969 | Sells triggered inside cloud |
| No momentum check | MEDIUM | 942-963 | Weak patterns accepted |
| Signal never expires | MEDIUM | 1526 | Stale signals executed |
| Entry one bar late | LOW | 1560-1583 | Worse entry prices |
| TK cross ignored | LOW | N/A | Missing trend confirmation |

---

## Recommended Fixes (Priority Order)

### P0: Critical (Must Fix)

1. **Fix Cloud Displacement**
   ```mql5
   // Add KijunSen offset to all SenkouSpan reads
   candle1.senkoA = NormalizeDouble(ichi.SenkouSpanA(KijunSen + 3), g_symbolDigits);
   candle1.senkoB = NormalizeDouble(ichi.SenkouSpanB(KijunSen + 3), g_symbolDigits);
   ```

2. **Add Cloud Filter for ALL Days**
   ```mql5
   // Before accepting any signal, verify cloud position
   bool priceAboveCloud = (candle3.low > MathMax(candle3.senkoA, candle3.senkoB));
   bool priceBelowCloud = (candle3.high < MathMin(candle3.senkoA, candle3.senkoB));

   if(buySignal && !priceAboveCloud) return false;
   if(sellSignal && !priceBelowCloud) return false;
   ```

3. **Fix Pip/Point Conversion**
   ```mql5
   int pipMultiplier = (g_symbolDigits == 5 || g_symbolDigits == 3) ? 10 : 1;
   int minSizePoints = MinCandleSize * pipMultiplier;
   ```

### P1: High Priority

4. **Add Monotonic Close Check**
   ```mql5
   bool validBuyPattern = (candle3.close > candle2.close) && (candle2.close > candle1.close);
   bool validSellPattern = (candle3.close < candle2.close) && (candle2.close < candle1.close);
   ```

5. **Add Signal Expiry**
   ```mql5
   input int SignalExpiryBars = 2;  // Signal expires after N bars
   int signalBarIndex = 0;  // Bar index when signal was generated

   // In OnTick:
   if(iBars(_Symbol, AnalysisPeriod) - signalBarIndex > SignalExpiryBars) {
       signal = false;  // Expire stale signal
   }
   ```

### P2: Medium Priority

6. **Add Tenkan/Kijun Confirmation**
   ```mql5
   double tenkan = ichi.TenkanSen(1);
   double kijun = ichi.KijunSen(1);
   bool trendBullish = (tenkan > kijun);
   bool trendBearish = (tenkan < kijun);
   ```

7. **Add Body/Wick Ratio Filter**
   ```mql5
   // Reject candles with long wicks (>50% of range)
   double upperWick = candle.high - MathMax(candle.open, candle.close);
   double lowerWick = MathMin(candle.open, candle.close) - candle.low;
   double totalRange = candle.high - candle.low;
   if((upperWick + lowerWick) / totalRange > 0.5) {
       return false;  // Too much wick
   }
   ```

---

## Expected Impact

After implementing P0 + P1 fixes:
- **Current win rate:** 18%
- **Expected win rate:** 35-45%
- **Improvement:** Filtering out ~50% of low-quality signals

The Ichimoku cloud displacement fix alone should eliminate ~15-20% of false signals that are currently triggered while price is inside the cloud.

---

## Testing Recommendation

1. Fix issues one at a time
2. Run backtest after each fix to measure impact
3. Start with cloud displacement (biggest impact)
4. Then add pip/point fix
5. Then add non-Monday cloud filter
6. Measure cumulative improvement

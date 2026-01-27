//+------------------------------------------------------------------+
//| Extreme Exhaustion Powerful 1H Strategy EA (MT5)                 |
//| Implements the rules from the "Powerful 1hr Strategy" PDF        |
//| using the Extreme Exhaustion concept (red line) and engulfing.   |
//|                                                                  |
//| Notes                                                            |
//| - Entries are evaluated on CLOSED candles only (bar 1).          |
//| - A H1 "setup" is required, then engulfing confirmation.         |
//| - The EA is self contained. It computes the exhaustion value     |
//|   (similar to the Extreme1/Extreme Exhaustion indicator) and     |
//|   uses Alligator for trend and one exit method.                  |
//+------------------------------------------------------------------+
#property copyright ""
#property link      ""
#property version   "1.00"

#include <Trade/Trade.mqh>

CTrade trade;

//---------------------------- Inputs --------------------------------
input bool   AutoTrade               = true;     // If false, EA only logs signals and shows the panel
input ulong  MagicNumber             = 6060110;  // Identify EA trades
input double Lots                    = 0.10;     // Fixed lot size (used when risk sizing disabled)
input int    SlippagePoints          = 20;       // Max deviation in points

// Risk-based position sizing
input bool   UseRiskBasedSizing      = true;     // Enable risk-based position sizing
input double RiskPercent             = 1.0;      // Risk per trade (% of balance)
input double MaxLotSize              = 5.0;      // Maximum lot size cap
input double MinLotSize              = 0.01;     // Minimum lot size floor

// Exhaustion settings (red line)
input int    Control_Period          = 14;       // Same meaning as the original indicator
input double LevelOb                 = 6.0;      // Overbought level
input double LevelOs                 = -6.0;     // Oversold level

// Entry confirmation
input bool   StrictEngulfing         = false;    // If true, requires strict inequality for engulfing
input int    StopLookbackBars        = 20;       // Used to find a recent swing high or low for SL
input double StopBufferPoints        = 10.0;     // Extra buffer added to swing in points

// Setup timing rules (PDF: check 15m then 30m then 1H)
input int    MaxSetupAgeH1Bars       = 4;        // Cancel setup if not triggered within this many H1 bars

// Alligator (trend + one exit method)
input int    JawPeriod               = 13;
input int    JawShift                = 8;
input int    TeethPeriod             = 8;
input int    TeethShift              = 5;
input int    LipsPeriod              = 5;
input int    LipsShift               = 3;
input ENUM_MA_METHOD      AlligatorMethod = MODE_SMMA;
input ENUM_APPLIED_PRICE  AlligatorPrice  = PRICE_MEDIAN;

// Counter trend take profit (Fib 38.2 to 50 zone)
// 0 = 38.2, 1 = 50.0, 2 = midpoint between 38.2 and 50.0
input int    CounterTrendTPMode      = 0;
input int    FractalLookbackBarsH1   = 200;

// Safety
input int    MinBarsRequired         = 200;      // Minimum bars needed on each timeframe before running
input bool   OnePositionPerSymbol    = true;     // Refuse new trades if EA already has a position on this symbol

//------------------------- Internal types ---------------------------
enum TrendRegime
{
   REGIME_RANGE = 0,
   REGIME_UP    = 1,
   REGIME_DOWN  = -1
};

enum SetupKind
{
   SETUP_SAME_DIRECTION = 0,
   SETUP_COUNTER_TREND  = 1,
   SETUP_RANGE          = 2
};

struct SetupState
{
   bool     active;
   datetime signal_close_time;   // time when H1 signal candle closed (open time of current H1 bar)
   datetime signal_bar_time;     // open time of the H1 bar that triggered the signal
   int      direction;           // 1 = buy, -1 = sell (based on exhaustion zone)
   TrendRegime regime;           // up, down, range
   SetupKind kind;               // same direction, counter trend, range
   int      stage;               // 0 = waiting M15 check, 1 = waiting M30 check, 2 = waiting H1 check
   bool     checked_m15;
   bool     checked_m30;
   bool     checked_h1;
};

struct PositionState
{
   bool     active;
   int      direction;           // 1 buy, -1 sell
   bool     counter_trend;
   bool     exit_phase;          // for same direction and range trades
   datetime exit_phase_time;
};

struct RatesCache
{
   MqlRates data[];
   int      bars;
   datetime bar0_time;
   bool     as_series;
};

struct ExtremeCacheEntry
{
   ENUM_TIMEFRAMES tf;
   int             shift;
   datetime        bar_time;
   double          value;
   bool            valid;
};

struct AlligatorCache
{
   double   jaw[2];
   double   teeth[2];
   double   lips[2];
   datetime bar_time;
};

struct FractalsCache
{
   double   up[];
   double   dn[];
   datetime bar_time;
   int      count;
   bool     as_series;
};

//------------------------- Globals ----------------------------------
SetupState    g_setup;
PositionState g_pos;

datetime g_lastBarH1  = 0;
datetime g_lastBarM30 = 0;
datetime g_lastBarM15 = 0;

int g_alligatorH1  = INVALID_HANDLE;
int g_alligatorM15 = INVALID_HANDLE;
int g_fractalsH1   = INVALID_HANDLE;

string g_log_file = "ExtremeExhaustion_Powerful1H_Log.csv";
int    g_log_handle = INVALID_HANDLE;

RatesCache g_ratesCacheM15;
RatesCache g_ratesCacheM30;
RatesCache g_ratesCacheH1;
RatesCache g_ratesCacheOther;

#define EXTREME_CACHE_SLOTS 8
ExtremeCacheEntry g_extremeCache[EXTREME_CACHE_SLOTS];
int g_extremeCacheCursor = 0;

AlligatorCache g_alligatorCacheH1;
AlligatorCache g_alligatorCacheM15;

FractalsCache g_fractalsCacheH1;

//------------------------- Utility ----------------------------------
void EnsureLogFile()
{
   if(g_log_handle != INVALID_HANDLE)
      return;

   g_log_handle = FileOpen(g_log_file, FILE_READ|FILE_WRITE|FILE_CSV|FILE_SHARE_READ|FILE_SHARE_WRITE, ',');
   if(g_log_handle != INVALID_HANDLE && FileSize(g_log_handle) == 0)
      FileWrite(g_log_handle, "timestamp", "symbol", "event", "detail");
}

void CloseLogFile()
{
   if(g_log_handle == INVALID_HANDLE)
      return;

   FileClose(g_log_handle);
   g_log_handle = INVALID_HANDLE;
}

void LogEvent(const string eventType, const string detail)
{
   string ts = TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS);
   string line = ts + "," + _Symbol + "," + eventType + "," + detail;

   Print(line);

   EnsureLogFile();
   if(g_log_handle == INVALID_HANDLE)
      return;

   FileSeek(g_log_handle, 0, SEEK_END);
   FileWrite(g_log_handle, ts, _Symbol, eventType, detail);
}

bool IsNewBar(const ENUM_TIMEFRAMES tf, datetime &lastBarTime)
{
   datetime t0 = iTime(_Symbol, tf, 0);
   if(t0 <= 0) return false;
   if(t0 != lastBarTime)
   {
      lastBarTime = t0;
      return true;
   }
   return false;
}

int PeriodBarsFromTimeframe(const ENUM_TIMEFRAMES tf)
{
   int sec = PeriodSeconds(tf);
   if(sec <= 0) return 1;
   int minutes = (int)MathRound((double)sec / 60.0);
   if(minutes < 1) minutes = 1;
   return minutes;
}

bool EnsureRatesCacheInternal(const ENUM_TIMEFRAMES tf, const int count, RatesCache &cache)
{
   if(count <= 0) return false;

   datetime bar0 = iTime(_Symbol, tf, 0);
   if(bar0 <= 0) return false;

   bool needRefresh = (cache.bar0_time != bar0) || (cache.bars < count);

   if(!cache.as_series)
   {
      ArraySetAsSeries(cache.data, true);
      cache.as_series = true;
   }

   if(needRefresh)
   {
      if(ArraySize(cache.data) < count)
      {
         if(ArrayResize(cache.data, count) < count)
            return false;
      }

      int copied = CopyRates(_Symbol, tf, 0, count, cache.data);
      if(copied != count)
      {
         cache.bars = 0;
         cache.bar0_time = 0;
         return false;
      }

      cache.bars = copied;
      cache.bar0_time = bar0;
   }

   return (cache.bars >= count);
}

bool EnsureRatesCache(const ENUM_TIMEFRAMES tf, const int count)
{
   switch(tf)
   {
      case PERIOD_M15: return EnsureRatesCacheInternal(tf, count, g_ratesCacheM15);
      case PERIOD_M30: return EnsureRatesCacheInternal(tf, count, g_ratesCacheM30);
      case PERIOD_H1:  return EnsureRatesCacheInternal(tf, count, g_ratesCacheH1);
      default:         return EnsureRatesCacheInternal(tf, count, g_ratesCacheOther);
   }
}

int GetCachedRatesCount(const ENUM_TIMEFRAMES tf)
{
   switch(tf)
   {
      case PERIOD_M15: return g_ratesCacheM15.bars;
      case PERIOD_M30: return g_ratesCacheM30.bars;
      case PERIOD_H1:  return g_ratesCacheH1.bars;
      default:         return g_ratesCacheOther.bars;
   }
}

double GetCachedHigh(const ENUM_TIMEFRAMES tf, const int index)
{
   switch(tf)
   {
      case PERIOD_M15: return g_ratesCacheM15.data[index].high;
      case PERIOD_M30: return g_ratesCacheM30.data[index].high;
      case PERIOD_H1:  return g_ratesCacheH1.data[index].high;
      default:         return g_ratesCacheOther.data[index].high;
   }
}

double GetCachedLow(const ENUM_TIMEFRAMES tf, const int index)
{
   switch(tf)
   {
      case PERIOD_M15: return g_ratesCacheM15.data[index].low;
      case PERIOD_M30: return g_ratesCacheM30.data[index].low;
      case PERIOD_H1:  return g_ratesCacheH1.data[index].low;
      default:         return g_ratesCacheOther.data[index].low;
   }
}

double GetCachedClose(const ENUM_TIMEFRAMES tf, const int index)
{
   switch(tf)
   {
      case PERIOD_M15: return g_ratesCacheM15.data[index].close;
      case PERIOD_M30: return g_ratesCacheM30.data[index].close;
      case PERIOD_H1:  return g_ratesCacheH1.data[index].close;
      default:         return g_ratesCacheOther.data[index].close;
   }
}

bool GetExtremeCacheValue(const ENUM_TIMEFRAMES tf, const int shift, const datetime bar_time, double &outValue)
{
   for(int i = 0; i < EXTREME_CACHE_SLOTS; i++)
   {
      if(g_extremeCache[i].valid && g_extremeCache[i].tf == tf && g_extremeCache[i].shift == shift && g_extremeCache[i].bar_time == bar_time)
      {
         outValue = g_extremeCache[i].value;
         return true;
      }
   }
   return false;
}

void StoreExtremeCacheValue(const ENUM_TIMEFRAMES tf, const int shift, const datetime bar_time, const double value)
{
   g_extremeCache[g_extremeCacheCursor].tf = tf;
   g_extremeCache[g_extremeCacheCursor].shift = shift;
   g_extremeCache[g_extremeCacheCursor].bar_time = bar_time;
   g_extremeCache[g_extremeCacheCursor].value = value;
   g_extremeCache[g_extremeCacheCursor].valid = true;

   g_extremeCacheCursor++;
   if(g_extremeCacheCursor >= EXTREME_CACHE_SLOTS)
      g_extremeCacheCursor = 0;
}

void ResetExtremeCache()
{
   for(int i = 0; i < EXTREME_CACHE_SLOTS; i++)
      g_extremeCache[i].valid = false;
   g_extremeCacheCursor = 0;
}

bool EnsureAlligatorCache(const ENUM_TIMEFRAMES tf, const int handle, AlligatorCache &cache)
{
   if(handle == INVALID_HANDLE) return false;

   datetime bar_time = iTime(_Symbol, tf, 1);
   if(bar_time <= 0) return false;

   if(cache.bar_time == bar_time)
      return true;

   if(CopyBuffer(handle, 0, 1, 2, cache.jaw) != 2)   return false;
   if(CopyBuffer(handle, 1, 1, 2, cache.teeth) != 2) return false;
   if(CopyBuffer(handle, 2, 1, 2, cache.lips) != 2)  return false;

   cache.bar_time = bar_time;
   return true;
}

bool EnsureFractalsCache(const ENUM_TIMEFRAMES tf, const int handle, const int count, FractalsCache &cache)
{
   if(handle == INVALID_HANDLE) return false;
   if(count <= 0) return false;

   datetime bar_time = iTime(_Symbol, tf, 0);
   if(bar_time <= 0) return false;

   if(!cache.as_series)
   {
      ArraySetAsSeries(cache.up, true);
      ArraySetAsSeries(cache.dn, true);
      cache.as_series = true;
   }

   if(cache.bar_time == bar_time && cache.count >= count)
      return true;

   if(ArraySize(cache.up) < count)
   {
      if(ArrayResize(cache.up, count) < count)
         return false;
   }
   if(ArraySize(cache.dn) < count)
   {
      if(ArrayResize(cache.dn, count) < count)
         return false;
   }

   if(CopyBuffer(handle, 0, 1, count, cache.up) != count) return false;
   if(CopyBuffer(handle, 1, 1, count, cache.dn) != count) return false;

   cache.bar_time = bar_time;
   cache.count = count;
   return true;
}

// Compute the "red line" exhaustion value for a given timeframe and shift.
// shift 1 is the last closed candle.
bool ExtremeValue(const ENUM_TIMEFRAMES tf, const int shift, double &outValue)
{
   outValue = 0.0;

   datetime bar_time = iTime(_Symbol, tf, shift);
   if(bar_time <= 0) return false;

   if(GetExtremeCacheValue(tf, shift, bar_time, outValue))
      return true;

   int periodBars = PeriodBarsFromTimeframe(tf);

   // Need at least shift + Control_Period + periodBars bars
   int need = shift + Control_Period + periodBars + 5;
   if(need < MinBarsRequired) need = MinBarsRequired;

   if(!EnsureRatesCache(tf, need))
      return false;

   int rates_total = GetCachedRatesCount(tf);
   if(rates_total < need) return false;

   double trigger_high = -1e100;
   double trigger_low  =  1e100;

   double complex_up = 0.0;
   double complex_dn = 0.0;

   for(int counter = 0; counter < Control_Period; counter++)
   {
      double sum_up = 0.0;
      double sum_dn = 0.0;

      int offset = shift + counter;
      if(offset > rates_total - 1)
         break;

      // Non repainting window (shifted into the past)
      int start = offset + periodBars;
      if(start > rates_total - 1) start = rates_total - 1;
      int end = offset;

      for(int j = start; j >= end; j--)
      {
         double ph = GetCachedHigh(tf, j);
         double pl = GetCachedLow(tf, j);
         double pc = GetCachedClose(tf, j);

         if(ph > trigger_high)
         {
            trigger_high = ph;
            sum_up += pc;
         }
         if(pl < trigger_low)
         {
            trigger_low = pl;
            sum_dn += pc;
         }
      }

      complex_up += sum_up;
      complex_dn += sum_dn;
   }

   if(complex_dn != 0.0 && complex_up != 0.0)
      outValue = (complex_dn / complex_up) - (complex_up / complex_dn);
   else
      outValue = 0.0;

   StoreExtremeCacheValue(tf, shift, bar_time, outValue);
   return true;
}

bool IsEngulfing(const ENUM_TIMEFRAMES tf, const int shift, const int direction)
{
   if(direction != 1 && direction != -1) return false;

   double o1 = iOpen(_Symbol, tf, shift);
   double c1 = iClose(_Symbol, tf, shift);
   double o2 = iOpen(_Symbol, tf, shift + 1);
   double c2 = iClose(_Symbol, tf, shift + 1);

   if(o1 == 0.0 || o2 == 0.0) return false;

   bool curDirOk = (direction == 1 ? (c1 > o1) : (c1 < o1));
   bool prevOpposite = (direction == 1 ? (c2 < o2) : (c2 > o2));
   if(!curDirOk || !prevOpposite) return false;

   double curBodyLow  = MathMin(o1, c1);
   double curBodyHigh = MathMax(o1, c1);
   double prevBodyLow  = MathMin(o2, c2);
   double prevBodyHigh = MathMax(o2, c2);

   if(StrictEngulfing)
      return (curBodyLow < prevBodyLow && curBodyHigh > prevBodyHigh);

   return (curBodyLow <= prevBodyLow && curBodyHigh >= prevBodyHigh);
}

TrendRegime DetectTrendRegimeH1()
{
   if(g_alligatorH1 == INVALID_HANDLE) return REGIME_RANGE;

   if(!EnsureAlligatorCache(PERIOD_H1, g_alligatorH1, g_alligatorCacheH1))
      return REGIME_RANGE;

   double close1 = iClose(_Symbol, PERIOD_H1, 1);
   if(close1 == 0.0) return REGIME_RANGE;

   bool up = (g_alligatorCacheH1.lips[0] > g_alligatorCacheH1.teeth[0] &&
              g_alligatorCacheH1.teeth[0] > g_alligatorCacheH1.jaw[0]) &&
             (g_alligatorCacheH1.lips[0] > g_alligatorCacheH1.lips[1] &&
              g_alligatorCacheH1.teeth[0] > g_alligatorCacheH1.teeth[1] &&
              g_alligatorCacheH1.jaw[0] > g_alligatorCacheH1.jaw[1]) &&
             (close1 > g_alligatorCacheH1.lips[0]);

   bool down = (g_alligatorCacheH1.lips[0] < g_alligatorCacheH1.teeth[0] &&
                g_alligatorCacheH1.teeth[0] < g_alligatorCacheH1.jaw[0]) &&
               (g_alligatorCacheH1.lips[0] < g_alligatorCacheH1.lips[1] &&
                g_alligatorCacheH1.teeth[0] < g_alligatorCacheH1.teeth[1] &&
                g_alligatorCacheH1.jaw[0] < g_alligatorCacheH1.jaw[1]) &&
               (close1 < g_alligatorCacheH1.lips[0]);

   if(up) return REGIME_UP;
   if(down) return REGIME_DOWN;
   return REGIME_RANGE;
}

bool HasOpenPositionByThisEA()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;

      string sym = PositionGetString(POSITION_SYMBOL);
      if(sym != _Symbol) continue;

      ulong magic = (ulong)PositionGetInteger(POSITION_MAGIC);
      if(magic != MagicNumber) continue;

      return true;
   }
   return false;
}

bool GetThisEAPosition(ulong &ticket, int &direction, double &volume, double &price_open, double &sl, double &tp)
{
   ticket = 0;
   direction = 0;
   volume = 0.0;
   price_open = 0.0;
   sl = 0.0;
   tp = 0.0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong posTicket = PositionGetTicket(i);
      if(posTicket == 0) continue;

      string sym = PositionGetString(POSITION_SYMBOL);
      if(sym != _Symbol) continue;

      ulong magic = (ulong)PositionGetInteger(POSITION_MAGIC);
      if(magic != MagicNumber) continue;

      ticket = posTicket;
      long type = PositionGetInteger(POSITION_TYPE);
      direction = (type == POSITION_TYPE_BUY ? 1 : -1);

      volume = PositionGetDouble(POSITION_VOLUME);
      price_open = PositionGetDouble(POSITION_PRICE_OPEN);
      sl = PositionGetDouble(POSITION_SL);
      tp = PositionGetDouble(POSITION_TP);
      return true;
   }
   return false;
}

bool CloseThisEAPosition(const string &reason)
{
   ulong ticket;
   int dir;
   double vol, po, sl, tp;
   if(!GetThisEAPosition(ticket, dir, vol, po, sl, tp))
      return false;

   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetDeviationInPoints((uint)SlippagePoints);

   bool ok = false;

   ok = trade.PositionClose(_Symbol);

   if(ok)
      LogEvent("CLOSE", reason);
   else
      LogEvent("CLOSE_FAIL", reason + " err=" + IntegerToString((int)GetLastError()));

   return ok;
}

// Calculate SL from recent swing on the entry timeframe.
double CalcStopLoss(const ENUM_TIMEFRAMES tf, const int direction, const int entryShift)
{
   int count = entryShift + StopLookbackBars + 5;
   if(count < 50) count = 50;

   if(!EnsureRatesCache(tf, count))
      return 0.0;

   double sl = 0.0;
   int available = GetCachedRatesCount(tf);

   if(direction == 1)
   {
      double lo = 1e100;
      for(int i = entryShift; i < entryShift + StopLookbackBars && i < available; i++)
         if(GetCachedLow(tf, i) < lo) lo = GetCachedLow(tf, i);

      if(lo < 1e90)
         sl = lo - StopBufferPoints * _Point;
   }
   else
   {
      double hi = -1e100;
      for(int i = entryShift; i < entryShift + StopLookbackBars && i < available; i++)
         if(GetCachedHigh(tf, i) > hi) hi = GetCachedHigh(tf, i);

      if(hi > -1e90)
         sl = hi + StopBufferPoints * _Point;
   }

   // Respect minimum stop level
   int stopsLevel = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(stopsLevel > 0)
   {
      double price = (direction == 1 ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID));
      if(price > 0.0)
      {
         double minDist = stopsLevel * _Point;
         if(direction == 1)
         {
            if(price - sl < minDist) sl = price - minDist;
         }
         else
         {
            if(sl - price < minDist) sl = price + minDist;
         }
      }
   }

   return sl;
}

// Calculate lot size based on risk percentage and stop loss distance
double CalcLotSize(const double entryPrice, const double stopLoss)
{
   // 1. If risk-based sizing disabled, return fixed lots
   if(!UseRiskBasedSizing)
      return Lots;

   // 2. Validate SL distance
   double slDistance = MathAbs(entryPrice - stopLoss);
   if(slDistance <= 0)
   {
      LogEvent("RISK", "Invalid SL distance, using MinLotSize");
      return MinLotSize;
   }

   // 3. Get account balance with validation
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   if(balance <= 0)
   {
      LogEvent("RISK", "Invalid account balance, using MinLotSize");
      return MinLotSize;
   }
   double riskAmount = balance * (RiskPercent / 100.0);

   // 4. Get symbol specifications with validation
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   int volumeDigits = (lotStep > 0) ? (int)MathMax(0, -MathLog10(lotStep)) : 2;

   if(lotStep <= 0 || minLot <= 0 || maxLot <= 0)
   {
      LogEvent("RISK", "Invalid symbol volume info, using MinLotSize");
      return MinLotSize;
   }

   // 5. Use OrderCalcProfit for accurate P/L calculation (handles cross-currencies)
   double testLot = 1.0;
   double profitPerLot = 0.0;
   ENUM_ORDER_TYPE orderType = (entryPrice > stopLoss) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;

   if(!OrderCalcProfit(orderType, _Symbol, testLot, entryPrice, stopLoss, profitPerLot))
   {
      // Fallback to tick-based calculation if OrderCalcProfit fails
      double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
      double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
      if(tickSize > 0 && tickValue > 0)
      {
         double slTicks = slDistance / tickSize;
         profitPerLot = -slTicks * tickValue;  // Loss is negative
      }
      else
      {
         LogEvent("RISK", "Cannot calculate profit, using MinLotSize");
         return MinLotSize;
      }
   }

   // 6. Calculate lot size from risk amount and loss per lot
   double lossPerLot = MathAbs(profitPerLot);  // Convert to positive
   if(lossPerLot <= 0)
   {
      LogEvent("RISK", "Zero loss per lot, using MinLotSize");
      return MinLotSize;
   }

   double lotSize = riskAmount / lossPerLot;

   // 7. Normalize to lot step using proper precision
   lotSize = MathFloor(lotSize / lotStep) * lotStep;
   lotSize = NormalizeDouble(lotSize, volumeDigits);

   // 8. Apply constraints
   lotSize = MathMax(lotSize, minLot);
   lotSize = MathMax(lotSize, MinLotSize);
   lotSize = MathMin(lotSize, maxLot);
   lotSize = MathMin(lotSize, MaxLotSize);

   // 9. Final check: if lot is below broker minimum, skip trade
   if(lotSize < minLot)
   {
      LogEvent("RISK", "Calculated lot " + DoubleToString(lotSize, volumeDigits) +
               " below broker min " + DoubleToString(minLot, volumeDigits));
      return 0.0;  // Signal to skip trade
   }

   return lotSize;
}

// Use Fractals on H1 to approximate the "latest rally" for fib retracement targets.
// For counter trend sell in uptrend: find last up fractal (high) and prior down fractal (low).
// For counter trend buy in downtrend: find last down fractal (low) and prior up fractal (high).
bool CalcCounterTrendTP(const int direction, double &tp_out)
{
   tp_out = 0.0;
   if(g_fractalsH1 == INVALID_HANDLE) return false;

   if(!EnsureFractalsCache(PERIOD_H1, g_fractalsH1, FractalLookbackBarsH1, g_fractalsCacheH1))
      return false;

   int recentUpShift = -1;
   int recentDnShift = -1;

   // Most recent fractal = smallest shift with non zero value
   for(int i = 0; i < FractalLookbackBarsH1; i++)
   {
      if(recentUpShift < 0 && g_fractalsCacheH1.up[i] != 0.0) recentUpShift = i + 1; // buffer starts at shift 1
      if(recentDnShift < 0 && g_fractalsCacheH1.dn[i] != 0.0) recentDnShift = i + 1;
      if(recentUpShift > 0 && recentDnShift > 0) break;
   }

   if(direction == -1)
   {
      // Need a high (up fractal) that is recent, and a low (down fractal) before it (older, larger shift)
      if(recentUpShift < 0) return false;

      int highShift = recentUpShift;
      double highPrice = g_fractalsCacheH1.up[highShift - 1];

      int lowShift = -1;
      double lowPrice = 0.0;

      for(int s = highShift + 1; s <= FractalLookbackBarsH1; s++)
      {
         double v = g_fractalsCacheH1.dn[s - 1];
         if(v != 0.0)
         {
            lowShift = s;
            lowPrice = v;
            break;
         }
      }
      if(lowShift < 0) return false;

      double range = highPrice - lowPrice;
      if(range <= 0.0) return false;

      double tp382 = highPrice - range * 0.382;
      double tp50  = highPrice - range * 0.500;
      double tpMid = (tp382 + tp50) * 0.5;

      if(CounterTrendTPMode == 1) tp_out = tp50;
      else if(CounterTrendTPMode == 2) tp_out = tpMid;
      else tp_out = tp382;

      return true;
   }
   else
   {
      // direction == 1
      if(recentDnShift < 0) return false;

      int lowShift = recentDnShift;
      double lowPrice = g_fractalsCacheH1.dn[lowShift - 1];

      int highShift = -1;
      double highPrice = 0.0;

      for(int s = lowShift + 1; s <= FractalLookbackBarsH1; s++)
      {
         double v = g_fractalsCacheH1.up[s - 1];
         if(v != 0.0)
         {
            highShift = s;
            highPrice = v;
            break;
         }
      }
      if(highShift < 0) return false;

      double range = highPrice - lowPrice;
      if(range <= 0.0) return false;

      double tp382 = lowPrice + range * 0.382;
      double tp50  = lowPrice + range * 0.500;
      double tpMid = (tp382 + tp50) * 0.5;

      if(CounterTrendTPMode == 1) tp_out = tp50;
      else if(CounterTrendTPMode == 2) tp_out = tpMid;
      else tp_out = tp382;

      return true;
   }
}

// Entry attempt on a given timeframe using engulfing plus exhaustion peak logic.
bool TryEntryOnTimeframe(const ENUM_TIMEFRAMES tf)
{
   if(!g_setup.active) return false;

   // Engulfing must match direction.
   bool engulfOk = IsEngulfing(tf, 1, g_setup.direction);

   if(!engulfOk)
      return false;

   // Exhaustion must be at the peak candle or the next candle (bar 2 or bar 1).
   double v1 = 0.0, v2 = 0.0;
   if(!ExtremeValue(tf, 1, v1)) return false;
   if(!ExtremeValue(tf, 2, v2)) return false;

   bool extremeOk = false;
   if(g_setup.direction == 1)
      extremeOk = (v2 <= LevelOs || v1 <= LevelOs);
   else
      extremeOk = (v2 >= LevelOb || v1 >= LevelOb);

   if(!extremeOk)
      return false;

   if(OnePositionPerSymbol && HasOpenPositionByThisEA())
      return false;

   double sl = CalcStopLoss(tf, g_setup.direction, 1);
   double tp = 0.0;

   // Counter trend gets a TP target (fib zone approximation).
   bool isCounter = (g_setup.kind == SETUP_COUNTER_TREND);
   if(isCounter)
   {
      double tptmp = 0.0;
      if(CalcCounterTrendTP(g_setup.direction, tptmp))
         tp = tptmp;
   }

   // Get entry price and calculate lot size based on risk
   double entryPrice = (g_setup.direction == 1)
      ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
      : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double lotSize = CalcLotSize(entryPrice, sl);

   // Skip trade if lot size is invalid (risk too low for minimum lot)
   if(lotSize <= 0)
   {
      LogEvent("SKIP", "Risk-based sizing returned 0 lots - trade skipped");
      return false;
   }

   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetDeviationInPoints((uint)SlippagePoints);

   bool ok = false;
   string cmt = "EE_Powerful1H";

   if(!AutoTrade)
   {
      LogEvent("ENTRY_SIGNAL", "tf=" + IntegerToString((int)tf) +
               " dir=" + IntegerToString(g_setup.direction) +
               " lots=" + DoubleToString(lotSize, 2));
      return true; // signal detected, but trading disabled
   }

   // Validate trade with OrderCheck before execution
   MqlTradeRequest request;
   MqlTradeCheckResult checkResult;
   ZeroMemory(request);
   ZeroMemory(checkResult);

   request.action = TRADE_ACTION_DEAL;
   request.symbol = _Symbol;
   request.volume = lotSize;
   request.type = (g_setup.direction == 1) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   request.price = entryPrice;
   request.sl = sl;
   request.tp = tp;
   request.deviation = (ulong)SlippagePoints;
   request.magic = MagicNumber;
   request.comment = cmt;
   request.type_filling = ORDER_FILLING_IOC;

   if(!OrderCheck(request, checkResult))
   {
      LogEvent("SKIP", "OrderCheck failed: " + checkResult.comment +
               " retcode=" + IntegerToString((int)checkResult.retcode));
      return false;
   }

   // Execute trade with calculated lot size
   if(g_setup.direction == 1)
      ok = trade.Buy(lotSize, _Symbol, 0.0, sl, tp, cmt);
   else
      ok = trade.Sell(lotSize, _Symbol, 0.0, sl, tp, cmt);

   if(ok)
   {
      g_pos.active = true;
      g_pos.direction = g_setup.direction;
      g_pos.counter_trend = isCounter;
      g_pos.exit_phase = false;
      g_pos.exit_phase_time = 0;

      LogEvent("OPEN", "tf=" + IntegerToString((int)tf) +
                      " dir=" + IntegerToString(g_setup.direction) +
                      " lots=" + DoubleToString(lotSize, 2) +
                      " risk=" + DoubleToString(RiskPercent, 1) + "%" +
                      " sl=" + DoubleToString(sl, _Digits) +
                      " tp=" + DoubleToString(tp, _Digits) +
                      (isCounter ? " counter" : " sameOrRange"));

      g_setup.active = false;
      return true;
   }

   LogEvent("OPEN_FAIL", "err=" + IntegerToString((int)GetLastError()));
   return false;
}

void UpdatePositionStateFromTerminal()
{
   ulong ticket;
   int dir;
   double vol, po, sl, tp;
   if(GetThisEAPosition(ticket, dir, vol, po, sl, tp))
   {
      g_pos.active = true;
      g_pos.direction = dir;
      // g_pos.counter_trend and exit_phase are kept as EA state once opened
   }
   else
   {
      g_pos.active = false;
      g_pos.exit_phase = false;
      g_pos.exit_phase_time = 0;
   }
}

// Exit management on M15
void ManageExitM15()
{
   if(!g_pos.active) return;

   double v = 0.0;
   if(!ExtremeValue(PERIOD_M15, 1, v))
      return;

   // Counter trend rule: if exhaustion triggers on M15, close immediately (PDF rule).
   if(g_pos.counter_trend)
   {
      if((g_pos.direction == 1 && v >= LevelOb) || (g_pos.direction == -1 && v <= LevelOs))
      {
         CloseThisEAPosition("CounterTrend exit on M15 exhaustion");
      }
      return;
   }

   // Same direction or range:
   // Step 4 in PDF: wait until M15 exhaustion reaches the opposite extreme,
   // then close either on an engulfing candle or on a close into the green alligator line.
   if(!g_pos.exit_phase)
   {
      if((g_pos.direction == 1 && v >= LevelOb) || (g_pos.direction == -1 && v <= LevelOs))
      {
         g_pos.exit_phase = true;
         g_pos.exit_phase_time = iTime(_Symbol, PERIOD_M15, 1);
         LogEvent("EXIT_PHASE", "Started, v=" + DoubleToString(v, 3));
      }
      return;
   }

   // Option 1: engulfing in the opposite direction near the exhaustion peak (bar 1)
   bool exitEngulf = false;

   exitEngulf = IsEngulfing(PERIOD_M15, 1, -g_pos.direction);

   if(exitEngulf)
   {
      CloseThisEAPosition("Exit on engulfing after M15 exhaustion");
      return;
   }

   // Option 2: first candle closes into the green alligator line (Lips) on M15
   if(EnsureAlligatorCache(PERIOD_M15, g_alligatorM15, g_alligatorCacheM15))
   {
      double close1 = iClose(_Symbol, PERIOD_M15, 1);
      if(close1 > 0.0)
      {
         double lipsVal = g_alligatorCacheM15.lips[0];
         if(g_pos.direction == 1 && close1 <= lipsVal)
         {
            CloseThisEAPosition("Exit on close into M15 green alligator line");
            return;
         }
         if(g_pos.direction == -1 && close1 >= lipsVal)
         {
            CloseThisEAPosition("Exit on close into M15 green alligator line");
            return;
         }
      }
   }
}

void CancelSetupIfTooOld()
{
   if(!g_setup.active) return;

   datetime nowH1 = iTime(_Symbol, PERIOD_H1, 0); // open time of current H1 bar
   if(nowH1 <= 0) return;

   // If too many H1 bars have passed since signal_close_time, cancel.
   int barsPassed = (int)((nowH1 - g_setup.signal_close_time) / PeriodSeconds(PERIOD_H1));
   if(barsPassed >= MaxSetupAgeH1Bars)
   {
      LogEvent("SETUP_CANCEL", "Expired");
      g_setup.active = false;
   }
}

void UpdatePanel()
{
   string s = "";
   s += "Extreme Exhaustion Powerful 1H EA\n";
   s += "Symbol: " + _Symbol + "\n";

   double h1v = 0.0;
   double m15v = 0.0;
   bool ok1 = ExtremeValue(PERIOD_H1, 1, h1v);
   bool ok2 = ExtremeValue(PERIOD_M15, 1, m15v);

   s += "H1 Extreme (bar1): " + (ok1 ? DoubleToString(h1v, 3) : "n/a") + "\n";
   s += "M15 Extreme (bar1): " + (ok2 ? DoubleToString(m15v, 3) : "n/a") + "\n";

   if(g_setup.active)
   {
      s += "Setup: ACTIVE\n";
      s += "  Dir: " + (g_setup.direction == 1 ? "BUY (oversold)" : "SELL (overbought)") + "\n";
      s += "  Regime: " + (g_setup.regime == REGIME_UP ? "UP" : (g_setup.regime == REGIME_DOWN ? "DOWN" : "RANGE")) + "\n";
      s += "  Kind: " + (g_setup.kind == SETUP_SAME_DIRECTION ? "Same direction" :
                              (g_setup.kind == SETUP_COUNTER_TREND ? "Counter trend" : "Range")) + "\n";
      s += "  Stage: " + IntegerToString(g_setup.stage) + " (0=M15 1=M30 2=H1)\n";
   }
   else
   {
      s += "Setup: none\n";
   }

   if(g_pos.active)
   {
      s += "Position: ACTIVE\n";
      s += "  Dir: " + (g_pos.direction == 1 ? "BUY" : "SELL") + "\n";
      s += "  Mode: " + (g_pos.counter_trend ? "Counter trend" : "Same direction or Range") + "\n";
      s += "  Exit phase: " + (g_pos.exit_phase ? "YES" : "NO") + "\n";
   }
   else
   {
      s += "Position: none\n";
   }

   s += "AutoTrade: " + (AutoTrade ? "ON" : "OFF") + "\n";
   s += "Risk Mode: " + (UseRiskBasedSizing ? DoubleToString(RiskPercent, 1) + "%" : "Fixed " + DoubleToString(Lots, 2)) + "\n";
   s += "Magic: " + IntegerToString((int)MagicNumber) + "\n";

   Comment(s);
}

//---------------------------- Core logic ----------------------------
void ProcessH1Signal()
{
   double v1 = 0.0, v2 = 0.0;
   if(!ExtremeValue(PERIOD_H1, 1, v1)) return;
   if(!ExtremeValue(PERIOD_H1, 2, v2)) return;

   int dir1 = 0;
   int dir2 = 0;

   if(v1 <= LevelOs) dir1 = 1;
   else if(v1 >= LevelOb) dir1 = -1;

   if(v2 <= LevelOs) dir2 = 1;
   else if(v2 >= LevelOb) dir2 = -1;

   // Trigger when we newly enter a zone (from neutral or opposite zone).
   if(dir1 == 0) return;
   if(dir1 == dir2) return;

   TrendRegime regime = DetectTrendRegimeH1();
   SetupKind kind;

   if(regime == REGIME_RANGE)
      kind = SETUP_RANGE;
   else
   {
      bool same = (regime == REGIME_UP && dir1 == 1) || (regime == REGIME_DOWN && dir1 == -1);
      kind = (same ? SETUP_SAME_DIRECTION : SETUP_COUNTER_TREND);
   }

   g_setup.active = true;
   g_setup.signal_close_time = iTime(_Symbol, PERIOD_H1, 0); // close time of bar 1
   g_setup.signal_bar_time   = iTime(_Symbol, PERIOD_H1, 1);
   g_setup.direction = dir1;
   g_setup.regime    = regime;
   g_setup.kind      = kind;

   g_setup.stage = (kind == SETUP_RANGE ? 2 : 0);
   g_setup.checked_m15 = false;
   g_setup.checked_m30 = false;
   g_setup.checked_h1  = false;

   string detail = "dir=" + (dir1 == 1 ? "BUY" : "SELL") +
                   " v=" + DoubleToString(v1, 3) +
                   " regime=" + (regime == REGIME_UP ? "UP" : (regime == REGIME_DOWN ? "DOWN" : "RANGE")) +
                   " kind=" + (kind == SETUP_SAME_DIRECTION ? "SAME" : (kind == SETUP_COUNTER_TREND ? "COUNTER" : "RANGE"));

   LogEvent("H1_SIGNAL", detail);

   // Range rule: must find engulfing on H1 itself.
   // Implementation choice: check the next H1 close once (stage 2), not M15 or M30.
}

void ProcessEntryStages()
{
   if(!g_setup.active) return;

   // Stage 0: check M15 once after the H1 signal close time.
   if(g_setup.stage == 0 && !g_setup.checked_m15)
   {
      datetime m15_open = iTime(_Symbol, PERIOD_M15, 0);
      if(m15_open >= g_setup.signal_close_time)
      {
         bool entered = TryEntryOnTimeframe(PERIOD_M15);
         g_setup.checked_m15 = true;
         g_setup.stage = 1;
         if(!entered)
            LogEvent("CHECK_M15", "No entry");
      }
      return;
   }

   // Stage 1: check M30 once after the H1 signal close time.
   if(g_setup.stage == 1 && !g_setup.checked_m30)
   {
      datetime m30_open = iTime(_Symbol, PERIOD_M30, 0);
      if(m30_open >= g_setup.signal_close_time)
      {
         bool entered = TryEntryOnTimeframe(PERIOD_M30);
         g_setup.checked_m30 = true;
         g_setup.stage = 2;
         if(!entered)
            LogEvent("CHECK_M30", "No entry");
      }
      return;
   }

   // Stage 2: check H1 once on the next H1 close after the signal close time.
   if(g_setup.stage == 2 && !g_setup.checked_h1)
   {
      datetime h1_open = iTime(_Symbol, PERIOD_H1, 0);
      if(h1_open > g_setup.signal_close_time)
      {
         bool entered = TryEntryOnTimeframe(PERIOD_H1);
         g_setup.checked_h1 = true;

         if(!entered)
         {
            LogEvent("CHECK_H1", "No entry, setup ends");
            g_setup.active = false; // no trade after the last check
         }
      }
      return;
   }
}

//---------------------------- MT5 events ----------------------------
int OnInit()
{
   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetDeviationInPoints((uint)SlippagePoints);

   g_alligatorH1  = iAlligator(_Symbol, PERIOD_H1,
                               JawPeriod, JawShift,
                               TeethPeriod, TeethShift,
                               LipsPeriod, LipsShift,
                               AlligatorMethod, AlligatorPrice);

   g_alligatorM15 = iAlligator(_Symbol, PERIOD_M15,
                               JawPeriod, JawShift,
                               TeethPeriod, TeethShift,
                               LipsPeriod, LipsShift,
                               AlligatorMethod, AlligatorPrice);

   g_fractalsH1   = iFractals(_Symbol, PERIOD_H1);

   if(g_alligatorH1 == INVALID_HANDLE || g_alligatorM15 == INVALID_HANDLE || g_fractalsH1 == INVALID_HANDLE)
   {
      Print("Failed to create one or more indicator handles. LastError=", GetLastError());
   }

   // Initialize state
   ZeroMemory(g_setup);
   ZeroMemory(g_pos);
   ZeroMemory(g_ratesCacheM15);
   ZeroMemory(g_ratesCacheM30);
   ZeroMemory(g_ratesCacheH1);
   ZeroMemory(g_ratesCacheOther);
   ZeroMemory(g_alligatorCacheH1);
   ZeroMemory(g_alligatorCacheM15);
   ZeroMemory(g_fractalsCacheH1);
   ResetExtremeCache();

   CloseLogFile();
   EnsureLogFile();

   LogEvent("INIT", "EA started");
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   Comment("");

   if(g_alligatorH1 != INVALID_HANDLE)  IndicatorRelease(g_alligatorH1);
   if(g_alligatorM15 != INVALID_HANDLE) IndicatorRelease(g_alligatorM15);
   if(g_fractalsH1 != INVALID_HANDLE)   IndicatorRelease(g_fractalsH1);

   LogEvent("DEINIT", "EA stopped");
   CloseLogFile();
}

void OnTick()
{
   // Keep position state in sync with terminal
   UpdatePositionStateFromTerminal();

   // New bar events
   bool newH1  = IsNewBar(PERIOD_H1,  g_lastBarH1);
   bool newM30 = IsNewBar(PERIOD_M30, g_lastBarM30);
   bool newM15 = IsNewBar(PERIOD_M15, g_lastBarM15);

   if(newH1)
      ProcessH1Signal();

   // Entry stage progress: run when new bars occur on the relevant timeframe
   if(newM15 || newM30 || newH1)
      ProcessEntryStages();

   // Exit management on M15 candle close
   if(newM15)
      ManageExitM15();

   CancelSetupIfTooOld();
   UpdatePanel();
}
//+------------------------------------------------------------------+

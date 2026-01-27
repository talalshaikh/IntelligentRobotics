//+------------------------------------------------------------------+
//|                                                   TrendStrat.mq5 |
//|                                                                  |
//+------------------------------------------------------------------+
#property copyright "Your Name"
#property link "https://www.fortunasentinel.com"
#property version "1.00"
#property strict

#include <Indicators/Trend.mqh>
#include <Timer.mqh>
#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| PHASE 3: Enums for trade direction and candle color (Issue #25)  |
//+------------------------------------------------------------------+
enum ENUM_TRADE_DIRECTION {
    TRADE_DIR_NONE = 0,    // No direction
    TRADE_DIR_BUY  = 1,    // Buy direction
    TRADE_DIR_SELL = 2     // Sell direction
};

enum ENUM_CANDLE_COLOR {
    CANDLE_GREEN = 0,      // Bullish candle (close > open)
    CANDLE_RED   = 1       // Bearish candle (close < open)
};

enum ENUM_KUMO_COLOR {
    KUMO_GREEN = 0,        // SenkouA > SenkouB (bullish cloud)
    KUMO_RED   = 1         // SenkouA < SenkouB (bearish cloud)
};

//+------------------------------------------------------------------+
//| PHASE 6: Neck Breaker Mode Enum                                   |
//+------------------------------------------------------------------+
enum ENUM_NB_MODE {
    NB_DISABLED = 0,       // Disabled - Standard position sizing
    NB_MINI = 1            // 2-Stage Mini Neck Breaker
};

//+------------------------------------------------------------------+
//| PHASE 8: Deadband State Enum                                       |
//+------------------------------------------------------------------+
enum ENUM_DEADBAND_STATE {
    DB_GREEN = 0,          // Full position size allowed
    DB_YELLOW = 1,         // Reduced position (50%)
    DB_RED = 2             // Trade blocked
};

// Input Parameters - Time Settings

input string EndDate = "";
input string SetName = "";

input int             TradeHour        = 15;          // Trading Hour (0-23)
input int             TradeMinute      = 0;           // Trading Minute (0-59)
input int             RegularDayBars   = 10;          // Bars to analyze on regular days
input int             FridayBars       = 5;           // Bars to analyze on Fridays
input ENUM_TIMEFRAMES AnalysisPeriod   = PERIOD_M1;   // Analysis Period
input int             TradingHourLimit = 23;          // Trading Hour Limit (1-23)
input bool            MONDAY_RULE      = true;        // Monday Rule

input bool   USE_ATR_BOUND   = false;
input double LOWER_ATR_BOUND = 0.0;
input double UPPER_ATR_BOUND = 0.0;

// Input Parameters - Ichimoku Settings
input int TenkanSen   = 9;    // Conversion Line Period
input int KijunSen    = 26;   // Base Line Period
input int SenkouSpanB = 52;   // Leading Span B Period

// Input Parameters - Risk Management
input double RiskPercent             = 0.3;    // Risk Percentage per trade (0-100)
input double RiskRewardRatio         = 2.0;    // Risk to Reward Ratio (1:X)
input bool   RecoveryMode            = true;   // Use Recovery Mode
// PHASE 1 BUG FIX: Made RecoveryRiskRewardRatio an input parameter (Bug #13)
input double RecoveryRiskRewardRatio = 2.0;    // Risk to Reward Ratio (1:X) for Recovery Mode
// PHASE 2: Daily loss protection
input double DailyLossLimitPct       = 3.0;    // Max daily loss % (0=disabled)
input int    MaxTradesPerDay         = 2;      // Max trades per day (1=no recovery, 2=with recovery)

// PHASE 3: Slippage/Deviation (Issue #34)
input ulong  Slippage                = 10;     // Max slippage in points (deviation for market orders)

// Input Parameters - Candlestick Requirements
input int    MinCandleSize      = 2;      // Minimum size for decision candles (pips)
input double MinBodySizePercent = 0.25;   // Minimum body size for normal candles (ratio of body to entire candle)

// SIGNAL FIX #6: Signal Expiry - stale signals cause late entries
input int    SignalExpiryBars   = 3;      // Signal expires after N bars (0=no expiry)

// Input Parameters - ATR Values
input int    atrPeriod       = 14;
input double atrSLMultiplier = 1.0;

//+------------------------------------------------------------------+
//| PHASE 6: Neck Breaker Input Parameters                            |
//| Multiplier Formula: Multiplier = R:R + 1 (from Excel model)       |
//| At R:R=2.0 → Mult=3.0, At R:R=1.5 → Mult=2.5, At R:R=3.0 → Mult=4 |
//+------------------------------------------------------------------+
input ENUM_NB_MODE NeckBreakerMode = NB_DISABLED;        // Neck Breaker Mode
input double NB_Stage1_Lots = 0.01;                      // NB Stage 1: Initial lot size
input int    NB_CyclesBeforeTakeProfit = 2;              // NB Cycles before banking profit
input bool   NB_ResetOnDailyLoss = true;                 // NB Reset on daily loss limit
input bool   NB_UseAutoMultiplier = true;                // NB Auto multiplier = R:R + 1
input double NB_ManualMultiplier = 3.0;                  // NB Manual multiplier (when auto=false)

//+------------------------------------------------------------------+
//| PHASE 7: Walk-Forward Optimization Parameters                     |
//+------------------------------------------------------------------+
input bool   EnableWFO = false;                           // Enable Walk-Forward Optimization
input int    WFO_OptimizationWeeks = 4;                   // Weeks of data for optimization
input int    WFO_TestWeeks = 1;                           // Weeks of data for testing
input double WFO_MinWFE = 0.5;                            // Minimum Walk-Forward Efficiency

//+------------------------------------------------------------------+
//| PHASE 8: Deadband Framework Parameters                            |
//+------------------------------------------------------------------+
input bool   EnableDeadband = false;                      // Enable deadband filtering

// VWAP Deadband (FR-05)
input double VWAP_K_Factor = 0.5;                         // VWAP band width (k × ATR)
input double VWAP_Extended_Mult = 1.5;                    // Extended band multiplier for YELLOW zone
input int    VWAP_Lookback = 20;                          // VWAP calculation period (bars)

// Mid-Range Deadband (FR-06)
input double MidRange_K_Factor = 0.3;                     // Mid-range band width (k × ATR)
input int    MidRange_Lookback = 48;                      // Range lookback (H1 bars)

// Equilibrium Detection (FR-07)
input double Equilibrium_Compression_Thresh = 0.7;        // Compression ratio threshold
input double Equilibrium_Overlap_Thresh = 0.6;            // Candle overlap threshold
input int    Equilibrium_Lookback = 12;                   // Lookback bars for detection

// Session Filters (FR-18)
input bool   AllowAsianSession = false;                   // Trade during Asian session
input bool   AllowLondonSession = true;                   // Trade during London session
input bool   AllowNYSession = true;                       // Trade during NY session

// Rollover Guard (FR-16)
input int    RolloverStartHour = 21;                      // Rollover start hour (server time)
input int    RolloverEndHour = 22;                        // Rollover end hour (server time)

// Volatility Shock Guard (FR-17)
input double ShockMult = 3.0;                             // Block if bar range > ShockMult × ATR

// Global Variables
datetime lastCheckTime       = 0;
datetime lastTradeSearchTime = 0;
bool     tradeTaken          = false;
// PHASE 3: Changed from string to enum (Issue #25)
ENUM_TRADE_DIRECTION tradeDirection = TRADE_DIR_NONE;

ulong normalTradeTicket = 0;
bool  signal            = false;   // PHASE 4: Moved from mid-file (Issue #28)

// SIGNAL FIX #6: Track when signal was generated for expiry check
int   g_signalBarIndex  = 0;       // Bar index when signal was generated

//+------------------------------------------------------------------+
//| PHASE 1 BUG FIX: Global ATR Handle and Position Tracking         |
//+------------------------------------------------------------------+
int    g_atrHandle = INVALID_HANDLE;      // Global ATR indicator handle (Bug #1 fix)
ulong  g_normalTradePositionId = 0;       // Track position ID for recovery (Bug #5 fix)
int    g_magicNumber = 123456;            // Unique EA identifier (Bug #8 fix)

//+------------------------------------------------------------------+
//| PHASE 2: Daily Loss Protection Variables                          |
//+------------------------------------------------------------------+
double g_dayStartEquity = 0.0;            // Equity at start of trading day
int    g_dayStartDate = 0;                // Day number (to detect day change)
int    g_tradesToday = 0;                 // Trade count for today
bool   g_dailyLossLimitHit = false;       // Flag to block trading for the day
int    g_symbolDigits = 0;                // Cached symbol digits (Bug #11 fix)
double g_tickSize = 0.0;                  // Cached tick size (Bug #16 fix)

//+------------------------------------------------------------------+
//| PHASE 6: Neck Breaker State Tracking                              |
//+------------------------------------------------------------------+
int    NB_CurrentStage = 1;               // Current stage (1 or 2)
int    NB_CyclesCompleted = 0;            // Completed cycles in current set
int    NB_ConsecutiveWins = 0;            // Consecutive wins in current stage attempt
double NB_AccumulatedProfit = 0.0;        // Profit accumulated this session

//+------------------------------------------------------------------+
//| PHASE 7: Walk-Forward Optimization State                          |
//+------------------------------------------------------------------+
double WFO_InSampleProfit = 0.0;          // Profit during optimization period
double WFO_OutSampleProfit = 0.0;         // Profit during test period
double WFO_CurrentWFE = 0.0;              // Current Walk-Forward Efficiency

//+------------------------------------------------------------------+
//| PHASE 8: Deadband State Tracking                                   |
//+------------------------------------------------------------------+
ENUM_DEADBAND_STATE g_currentDeadbandState = DB_GREEN;
int    g_deadbandReasonCode = 0;          // Current deadband reason code
double g_cachedVWAP = 0.0;                // Cached VWAP value
double g_cachedATR_M15 = 0.0;             // Cached M15 ATR for deadband
int    g_atrHandle_M15 = INVALID_HANDLE;  // ATR handle for M15 timeframe
int    g_atrHandle_H1 = INVALID_HANDLE;   // ATR handle for H1 timeframe
datetime g_lastDeadbandUpdate = 0;        // Last deadband calculation time

bool searchRecoveryTrade = false;

// PHASE 3: Changed from string to enum (Issue #25)
ENUM_TRADE_DIRECTION recoveryTradeDirection = TRADE_DIR_NONE;

CiIchimoku ichi;

CNewBar NewBar;

CTrade trade;

// PHASE 4: Removed unused numTradingDays variable (Issue #27)

struct DecisionCandle {
    double           open;
    double           high;
    double           low;
    double           close;
    bool             isdoji;
    bool             istoosmall;
    datetime         time;
    ENUM_CANDLE_COLOR direction;   // PHASE 3: Changed from string (Issue #25)
    double           senkoA;
    double           senkoB;
    ENUM_KUMO_COLOR  kumocloud;    // PHASE 3: Changed from string (Issue #25)
    int              size;
    double           bodyRatio;
};

//+------------------------------------------------------------------+
//| Expert initialization function                                     |
//+------------------------------------------------------------------+
int OnInit() {
    // Validate time parameters
    if(TradeHour < 0 || TradeHour > 23) {
        Print("Invalid trade hour. Must be between 0 and 23");
        return INIT_PARAMETERS_INCORRECT;
    }

    if(TradeMinute < 0 || TradeMinute > 59) {
        Print("Invalid trade minute. Must be between 0 and 59");
        return INIT_PARAMETERS_INCORRECT;
    }

    bool resichi = ichi.Create(_Symbol, AnalysisPeriod, TenkanSen, KijunSen, SenkouSpanB);

    if(!resichi) {
        Print("Failed to create Ichimoku indicator");
        return INIT_FAILED;
    }

    // Validate risk parameters
    if(RiskPercent <= 0 || RiskPercent > 100) {
        Print("Invalid risk percentage. Must be between 0 and 100");
        return INIT_PARAMETERS_INCORRECT;
    }

    // if(StopLossPips <= 0) {
    //     Print("Invalid SL. Must be greater than 0");
    //     return INIT_PARAMETERS_INCORRECT;
    // }

    if(RiskRewardRatio <= 0) {
        Print("Invalid Risk Reward Ratio. Must be greater than 0");
        return INIT_PARAMETERS_INCORRECT;
    }

    // PHASE 1 BUG FIX: Validate RecoveryRiskRewardRatio (Bug #13)
    if(RecoveryRiskRewardRatio <= 0) {
        Print("Invalid Recovery Risk Reward Ratio. Must be greater than 0");
        return INIT_PARAMETERS_INCORRECT;
    }

    //+------------------------------------------------------------------+
    //| PHASE 1 BUG FIX: Create ATR handle once at startup (Bug #1)      |
    //+------------------------------------------------------------------+
    g_atrHandle = iATR(_Symbol, AnalysisPeriod, atrPeriod);
    if(g_atrHandle == INVALID_HANDLE) {
        Print("ERROR: Failed to create ATR indicator handle. Error: ", GetLastError());
        return INIT_FAILED;
    }

    // Wait for indicator to calculate (important for first bars)
    int waitCount = 0;
    while(BarsCalculated(g_atrHandle) <= 0 && waitCount < 50) {
        Sleep(10);
        waitCount++;
    }

    if(BarsCalculated(g_atrHandle) <= 0) {
        Print("ERROR: ATR indicator failed to calculate");
        return INIT_FAILED;
    }

    //+------------------------------------------------------------------+
    //| PHASE 1 BUG FIX: Set magic number for trade identification (#8)  |
    //+------------------------------------------------------------------+
    trade.SetExpertMagicNumber(g_magicNumber);

    //+------------------------------------------------------------------+
    //| PHASE 3: Set slippage/deviation for market orders (Issue #34)    |
    //+------------------------------------------------------------------+
    trade.SetDeviationInPoints(Slippage);

    //+------------------------------------------------------------------+
    //| PHASE 1 BUG FIX: Cache symbol properties (Bug #11, #16)          |
    //+------------------------------------------------------------------+
    g_symbolDigits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    g_tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

    if(g_symbolDigits <= 0 || g_tickSize <= 0) {
        Print("ERROR: Failed to get symbol properties. Digits: ", g_symbolDigits, " TickSize: ", g_tickSize);
        return INIT_FAILED;
    }

    //+------------------------------------------------------------------+
    //| PHASE 1 BUG FIX: Validate ATR bounds if enabled                  |
    //+------------------------------------------------------------------+
    if(USE_ATR_BOUND && LOWER_ATR_BOUND >= UPPER_ATR_BOUND) {
        Print("ERROR: Invalid ATR bounds. Lower must be less than Upper");
        return INIT_PARAMETERS_INCORRECT;
    }

    if(atrSLMultiplier <= 0) {
        Print("ERROR: atrSLMultiplier must be greater than 0");
        return INIT_PARAMETERS_INCORRECT;
    }

    //+------------------------------------------------------------------+
    //| PHASE 3: Initialize state persistence (Issue #15)                 |
    //+------------------------------------------------------------------+
    InitializeGlobalVariablePrefix();
    LoadStateFromGlobalVariables();

    //+------------------------------------------------------------------+
    //| PHASE 6: Neck Breaker Initialization                              |
    //+------------------------------------------------------------------+
    if(NeckBreakerMode == NB_MINI) {
        // Validate NB parameters
        if(NB_Stage1_Lots <= 0) {
            Print("ERROR: NB_Stage1_Lots must be greater than 0");
            return INIT_PARAMETERS_INCORRECT;
        }
        if(!NB_UseAutoMultiplier && NB_ManualMultiplier <= 0) {
            Print("ERROR: NB_ManualMultiplier must be greater than 0");
            return INIT_PARAMETERS_INCORRECT;
        }
        if(NB_CyclesBeforeTakeProfit < 1) {
            Print("ERROR: NB_CyclesBeforeTakeProfit must be at least 1");
            return INIT_PARAMETERS_INCORRECT;
        }

        // Load NB state from previous session
        NB_LoadState();

        // Show multiplier (auto = R:R+1, manual = fixed)
        double displayMult = NB_UseAutoMultiplier ? (RiskRewardRatio + 1.0) : NB_ManualMultiplier;
        Print("Neck Breaker Mode: MINI (2-Stage) | Stage1 Lots: ", NB_Stage1_Lots,
              " | Multiplier: ", displayMult, NB_UseAutoMultiplier ? " (auto=R:R+1)" : " (manual)");
    }

    // PHASE 8: Initialize Deadband indicators
    if(!InitDeadbandIndicators()) {
        Print("ERROR: Failed to initialize Deadband indicators");
        return INIT_FAILED;
    }
    if(EnableDeadband) {
        Print("Deadband Mode: ENABLED | VWAP K=", VWAP_K_Factor, " | MidRange K=", MidRange_K_Factor);
    }

    Print("Strategy initialized for trading at ",
          TradeHour, ":",
          (TradeMinute < 10 ? "0" : ""), TradeMinute);
    Print("ATR Handle: ", g_atrHandle, " | Symbol Digits: ", g_symbolDigits, " | Tick Size: ", g_tickSize);

    return (INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Get today's trade time as datetime                                |
//+------------------------------------------------------------------+
//| PHASE 3: Server Time Documentation (Issue #17)                    |
//|                                                                    |
//| IMPORTANT: All times in this EA use SERVER TIME (TimeCurrent())   |
//| - TimeCurrent() returns broker's server time, NOT local PC time   |
//| - TradeHour/TradeMinute inputs should be set in SERVER timezone   |
//| - Common server timezones: UTC, GMT+2/+3 (for European brokers)   |
//|                                                                    |
//| To find your broker's server time:                                 |
//| 1. Check MT5 Market Watch window (shows server time)              |
//| 2. Or use: TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS)    |
//|                                                                    |
//| Example: If server is GMT+2 and you want to trade at 15:00 London |
//|          (GMT+0), set TradeHour=17 (15:00 + 2 hours offset)       |
//+------------------------------------------------------------------+
datetime GetTodayTradeTime() {
    // NOTE: Uses server time (TimeCurrent()), not local time (TimeLocal())
    MqlDateTime now;
    TimeToStruct(TimeCurrent(), now);

    string dateStr = StringFormat("%4d.%02d.%02d %02d:%02d",
                                  now.year, now.mon, now.day, TradeHour, TradeMinute);

    return StringToTime(dateStr);
}

//+------------------------------------------------------------------+
//| Get analysis minutes based on day                                 |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int GetAnalysisBars() {
    MqlDateTime timeStruct;
    TimeToStruct(TimeCurrent(), timeStruct);

    if(timeStruct.day_of_week == 5) {
        // Print("Friday detected - Using " + IntegerToString(FridayBars) + " minutes for analysis");
        return FridayBars;
    }

    // Print("Regular day - Using " + IntegerToString(RegularDayBars) + " minutes for analysis");
    return RegularDayBars;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void PrintCandleDetails(DecisionCandle &candle1, DecisionCandle &candle2, DecisionCandle &candle3) {
    // PHASE 3: Updated to work with enums (Issue #25)
    string dir1, dir2, dir3, kumo1, kumo2, kumo3;

    if(candle1.direction == CANDLE_GREEN) dir1 = "green"; else dir1 = "red";
    if(candle2.direction == CANDLE_GREEN) dir2 = "green"; else dir2 = "red";
    if(candle3.direction == CANDLE_GREEN) dir3 = "green"; else dir3 = "red";
    if(candle1.kumocloud == KUMO_GREEN) kumo1 = "green"; else kumo1 = "red";
    if(candle2.kumocloud == KUMO_GREEN) kumo2 = "green"; else kumo2 = "red";
    if(candle3.kumocloud == KUMO_GREEN) kumo3 = "green"; else kumo3 = "red";

    Print("Candle 1: Time: ", TimeToString(candle1.time, TIME_DATE | TIME_MINUTES | TIME_SECONDS), " Direction: ", dir1, " Kumo Cloud: ", kumo1, " Senko A: ", candle1.senkoA, " Senko B: ", candle1.senkoB, " Size: ", candle1.size, " ", candle1.istoosmall, " Body Ratio: ", candle1.bodyRatio, " ", candle1.isdoji);
    Print("Candle 2: Time: ", TimeToString(candle2.time, TIME_DATE | TIME_MINUTES | TIME_SECONDS), " Direction: ", dir2, " Kumo Cloud: ", kumo2, " Senko A: ", candle2.senkoA, " Senko B: ", candle2.senkoB, " Size: ", candle2.size, " ", candle2.istoosmall, " Body Ratio: ", candle2.bodyRatio, " ", candle2.isdoji);
    Print("Candle 3: Time: ", TimeToString(candle3.time, TIME_DATE | TIME_MINUTES | TIME_SECONDS), " Direction: ", dir3, " Kumo Cloud: ", kumo3, " Senko A: ", candle3.senkoA, " Senko B: ", candle3.senkoB, " Size: ", candle3.size, " ", candle3.istoosmall, " Body Ratio: ", candle3.bodyRatio, " ", candle3.isdoji);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void CandleBodySize(DecisionCandle &candle) {

    double bodySize   = MathAbs(candle.open - candle.close);
    double candleSize = MathAbs(candle.high - candle.low);

    // PHASE 4: Standardized to _Symbol (Issue #31)
    int bs = (int)(bodySize / SymbolInfoDouble(_Symbol, SYMBOL_POINT));

    // SIGNAL FIX #5: Convert MinCandleSize from pips to points
    // For 5-digit symbols (EURUSD, etc.), 1 pip = 10 points
    // For 3-digit symbols (USDJPY, etc.), 1 pip = 10 points
    // For 4-digit or 2-digit symbols, 1 pip = 1 point
    int pipMultiplier = (g_symbolDigits == 5 || g_symbolDigits == 3) ? 10 : 1;
    int minSizePoints = MinCandleSize * pipMultiplier;

    // Print("Body Points: ", bs, " MinCandleSize (pips): ", MinCandleSize, " MinSize (points): ", minSizePoints);

    if(bs < minSizePoints) {
        candle.istoosmall = true;
    } else {
        candle.istoosmall = false;
    }

    candle.size = bs;
}

//+------------------------------------------------------------------+
//| PHASE 1 BUG FIX: CandleDoji() - Division-safe candle analysis    |
//| Bug #3 Fix: Prevents division by zero when candleSize == 0       |
//+------------------------------------------------------------------+
void CandleDoji(DecisionCandle &candle) {

    double bodySize   = MathAbs(candle.open - candle.close);
    double candleSize = MathAbs(candle.high - candle.low);

    // CRITICAL: Handle zero candleSize BEFORE any division
    // This occurs with weekend gaps or identical OHLC values
    if(candleSize <= 0.0 || !MathIsValidNumber(candleSize)) {
        candle.isdoji = true;      // Zero-range candle is effectively a doji
        candle.bodyRatio = 0.0;    // Safe default
        return;                     // EARLY EXIT - prevents 0/0 = NaN
    }

    // Safe to divide now - candleSize is guaranteed > 0
    candle.bodyRatio = bodySize / candleSize;

    // Validate result (defensive programming)
    if(!MathIsValidNumber(candle.bodyRatio)) {
        candle.bodyRatio = 0.0;
        candle.isdoji = true;
        return;
    }

    // Classify as doji if body is small relative to total range
    candle.isdoji = (candle.bodyRatio < MinBodySizePercent);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
// Function to check open position for symbol
bool HaveOpenPositionForSymbol(const string symbol) {
    int totalPositions = PositionsTotal();
    for(int i = 0; i < totalPositions; i++) {
        ulong ticket = PositionGetTicket(i);
        if(ticket != 0) {
            string position_symbol = PositionGetString(POSITION_SYMBOL);
            if(position_symbol == symbol) {
                return true;
            }
        }
    }
    return false;
}

//+------------------------------------------------------------------+
//| CalculateVolatility: returns-based volatility                  |
//+------------------------------------------------------------------+
double CalculateVolatility(const string symbol, ENUM_TIMEFRAMES timeframe, int barsCount) {
    // Retrieve 'barsCount' close prices
    double closeArr[];
    if(CopyClose(symbol, timeframe, 0, barsCount, closeArr) < barsCount) {
        Print("Failed to retrieve enough Close data. Error:", GetLastError());
        return -1.0;
    }
    ArraySetAsSeries(closeArr, true);

    // Calculate returns
    int    returnsCount = barsCount - 1;
    double returns[];
    ArrayResize(returns, returnsCount);

    for(int i = 0; i < returnsCount; i++) {
        // Percentage change from bar i+1 to bar i
        if(closeArr[i + 1] != 0.0)
            returns[i] = (closeArr[i] - closeArr[i + 1]) / closeArr[i + 1];
        else
            returns[i] = 0.0;
    }

    // Mean of returns
    double sumRet = 0.0;
    for(int i = 0; i < returnsCount; i++)
        sumRet += returns[i];
    double meanRet = sumRet / returnsCount;

    // Variance of returns
    double varRet = 0.0;
    for(int i = 0; i < returnsCount; i++)
        varRet += MathPow(returns[i] - meanRet, 2);
    varRet /= returnsCount;

    // Standard deviation of returns
    double stdDevRet = MathSqrt(varRet);

    // Scale volatility by sqrt(#bars) similar to your Python example
    return stdDevRet * MathSqrt(barsCount);
}

//--- Function to safely calculate ATR values
double SafeATR(string symbol, ENUM_TIMEFRAMES timeframe, int period, int shift = 0) {
    // Create ATR handle if needed
    static int atrHandle = INVALID_HANDLE;
    if(atrHandle == INVALID_HANDLE) {
        atrHandle = iATR(symbol, timeframe, period);
        if(atrHandle == INVALID_HANDLE) {
            Print("Failed to create ATR handle. Error:", GetLastError());
            return 0.0;
        }
    }

    // Buffer for ATR values
    double atrValues[1];
    // Copy the ATR value
    if(CopyBuffer(atrHandle, 0, shift, 1, atrValues) < 1) {
        Print("Failed to copy ATR data. Error:", GetLastError());
        return 0.0;
    }

    return atrValues[0];
}

//+------------------------------------------------------------------+
//| PHASE 1 BUG FIX: GetATRValue() - Safe ATR value extraction       |
//| Bug #1 Fix: iATR() returns HANDLE, not value. This extracts      |
//| the actual ATR value from the global handle created in OnInit()  |
//+------------------------------------------------------------------+
double GetATRValue(int shift = 0) {
    if(g_atrHandle == INVALID_HANDLE) {
        Print("ERROR: ATR handle is invalid");
        return 0.0;
    }

    int calculated = BarsCalculated(g_atrHandle);
    if(calculated <= shift) {
        Print("ERROR: Not enough bars. Need: ", shift + 1, ", Have: ", calculated);
        return 0.0;
    }

    double atrBuffer[1];
    ResetLastError();

    // CopyBuffer extracts ACTUAL VALUE from indicator handle
    if(CopyBuffer(g_atrHandle, 0, shift, 1, atrBuffer) != 1) {
        Print("ERROR: CopyBuffer failed. Error: ", GetLastError());
        return 0.0;
    }

    if(!MathIsValidNumber(atrBuffer[0]) || atrBuffer[0] <= 0) {
        Print("WARNING: Invalid ATR value: ", atrBuffer[0]);
        return 0.0;
    }

    return atrBuffer[0];
}

//+------------------------------------------------------------------+
//| PHASE 2: Check and update daily trading limits                     |
//| Returns true if trading is allowed, false if blocked              |
//+------------------------------------------------------------------+
bool CheckDailyLimits() {
    MqlDateTime now;
    TimeToStruct(TimeCurrent(), now);
    int today = now.day_of_year;

    // Detect new trading day - reset counters
    if(today != g_dayStartDate) {
        g_dayStartDate = today;
        g_dayStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
        g_tradesToday = 0;
        g_dailyLossLimitHit = false;
        Print("New trading day. Starting equity: ", g_dayStartEquity);
    }

    // Check if daily loss limit already hit
    if(g_dailyLossLimitHit) {
        Print("BLOCKED: Daily loss limit was hit earlier today");
        return false;
    }

    // Check daily loss limit (if enabled)
    if(DailyLossLimitPct > 0 && g_dayStartEquity > 0) {
        double currentEquity = AccountInfoDouble(ACCOUNT_EQUITY);
        double drawdownPct = (g_dayStartEquity - currentEquity) / g_dayStartEquity * 100;

        if(drawdownPct >= DailyLossLimitPct) {
            g_dailyLossLimitHit = true;
            Print("DAILY_LOSS_BLOCK: Drawdown ", DoubleToString(drawdownPct, 2),
                  "% exceeds limit ", DoubleToString(DailyLossLimitPct, 2), "%");
            return false;
        }
    }

    // Check trade count limit
    if(g_tradesToday >= MaxTradesPerDay) {
        Print("TRADE_COUNT_BLOCK: ", g_tradesToday, " trades today, max is ", MaxTradesPerDay);
        return false;
    }

    return true;
}

//+------------------------------------------------------------------+
//| PHASE 2: Increment daily trade counter                            |
//+------------------------------------------------------------------+
void IncrementTradeCount() {
    g_tradesToday++;
    Print("Trade count for today: ", g_tradesToday, "/", MaxTradesPerDay);
}

//+------------------------------------------------------------------+
//| PHASE 1 BUG FIX: SafeCalculateVolume() - Division-safe volume    |
//| Bug #2 Fix: Prevents division by zero in volume calculations     |
//+------------------------------------------------------------------+
double SafeCalculateVolume(double risk, double atrValue, double slMultiplier) {
    // Get tick value with validation
    double tickval = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double ticksize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

    // Validate all components BEFORE division
    if(atrValue <= 0) {
        Print("ERROR: Invalid ATR value: ", atrValue);
        return 0.0;
    }
    if(tickval <= 0) {
        Print("ERROR: Invalid tick value: ", tickval);
        return 0.0;
    }
    if(ticksize <= 0) {
        Print("ERROR: Invalid tick size: ", ticksize);
        return 0.0;
    }
    if(slMultiplier <= 0) {
        Print("ERROR: Invalid SL multiplier: ", slMultiplier);
        return 0.0;
    }
    if(risk <= 0) {
        Print("ERROR: Invalid risk amount: ", risk);
        return 0.0;
    }

    // Calculate SL distance in price units (ATR is already in price)
    double slDistance = atrValue * slMultiplier;

    // Convert SL distance to money
    double slMoney = (slDistance / ticksize) * tickval;

    if(slMoney <= 0) {
        Print("ERROR: SL money value is zero or negative");
        return 0.0;
    }

    // Calculate volume
    double volume = risk / slMoney;

    // Normalize to broker's lot step
    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

    volume = MathFloor(volume / lotStep) * lotStep;
    volume = MathMax(minLot, MathMin(maxLot, volume));

    return NormalizeDouble(volume, 2);
}

//+------------------------------------------------------------------+
//| PHASE 1 BUG FIX: CalculateSL() - Correct SL price calculation    |
//| Bug #7 Fix: ATR is already in price units, no * 10 * point needed|
//+------------------------------------------------------------------+
double CalculateSL(double openPrice, double atrValue, double multiplier, bool isBuy) {
    // ATR is already in price units - just multiply by SL multiplier
    double slDistance = atrValue * multiplier;

    // For BUY: SL is below entry, For SELL: SL is above entry
    double sl = isBuy ? openPrice - slDistance : openPrice + slDistance;

    // Normalize to symbol's price precision
    return NormalizeDouble(sl, g_symbolDigits);
}

//+------------------------------------------------------------------+
//| PHASE 1 BUG FIX: CalculateTP() - Correct TP price calculation    |
//| Bug #7 Fix: ATR is already in price units, no * 10 * point needed|
//+------------------------------------------------------------------+
double CalculateTP(double openPrice, double atrValue, double slMultiplier,
                   double rrRatio, bool isBuy) {
    // TP distance = SL distance * Risk:Reward ratio
    double tpDistance = atrValue * slMultiplier * rrRatio;

    // For BUY: TP is above entry, For SELL: TP is below entry
    double tp = isBuy ? openPrice + tpDistance : openPrice - tpDistance;

    // Normalize to symbol's price precision
    return NormalizeDouble(tp, g_symbolDigits);
}

//+------------------------------------------------------------------+
//| PHASE 1 BUG FIX: AlignPrice() - Normalize price to tick size     |
//| Bug #16 Fix: Ensures prices are valid for broker                 |
//+------------------------------------------------------------------+
double AlignPrice(double price) {
    if(g_tickSize <= 0) {
        return NormalizeDouble(price, g_symbolDigits);
    }

    // Round to nearest tick
    double steps = MathRound(price / g_tickSize);
    double aligned = steps * g_tickSize;

    return NormalizeDouble(aligned, g_symbolDigits);
}

//--- Updated volatility ranges calculation with safety checks
void CalculateVolatilityRanges(const string symbol, ENUM_TIMEFRAMES timeframe,
                               int atrPeriodv, int barsCount, int numStd) {
    // Safety check for barsCount
    if(barsCount < 10) {
        Print("Not enough bars for volatility calculation, minimum 10 required.");
        return;
    }

    // Get ATR values
    double atrSum = 0.0;
    double atrValues[];
    ArrayResize(atrValues, barsCount);
    int validAtrValues = 0;

    for(int i = 0; i < barsCount; i++) {
        double atr = SafeATR(symbol, timeframe, atrPeriodv, i);
        if(atr > 0) {
            atrValues[validAtrValues]  = atr;
            atrSum                    += atr;
            validAtrValues++;
        }
    }

    // Safety check for valid ATR values
    if(validAtrValues == 0) {
        Print("No valid ATR values found for volatility calculation.");
        return;
    }

    // Calculate average ATR with safety check
    double atrMean = atrSum / validAtrValues;

    // Get close prices
    double closeArr[];
    if(CopyClose(symbol, timeframe, 0, barsCount, closeArr) < barsCount) {
        Print("Failed to retrieve enough Close data. Error:", GetLastError());
        return;
    }
    ArraySetAsSeries(closeArr, true);

    // Calculate mean of close prices
    double sumClose = 0.0;
    for(int i = 0; i < barsCount; i++) {
        sumClose += closeArr[i];
    }
    double closeMean = sumClose / barsCount;

    // Calculate variance with safety checks
    double variance = 0.0;
    for(int i = 0; i < barsCount; i++) {
        double diff  = closeArr[i] - closeMean;
        variance    += diff * diff;
    }
    variance        = variance / barsCount;
    double priceStd = MathSqrt(variance);

    // Safety check for zero standard deviation
    if(priceStd == 0) {
        Print("Warning: Price standard deviation is zero, using small default value");
        priceStd = 0.0001;   // Small default to avoid division by zero
    }

    // Compute ranges with safety checks
    double upperStd = closeMean + numStd * priceStd;
    double lowerStd = closeMean - numStd * priceStd;

    // Handle potential infinite values
    double upperATR = (MathIsValidNumber(closeMean + atrMean)) ? closeMean + atrMean : closeMean + 0.001;
    double lowerATR = (MathIsValidNumber(closeMean - atrMean)) ? closeMean - atrMean : closeMean - 0.001;

    // Output with additional information
    Print("Volatility Ranges for ", symbol, " on timeframe ", timeframe, ":");
    PrintFormat("   Average ATR = %.5f (from %d valid values)", atrMean, validAtrValues);
    PrintFormat("   Price Mean = %.5f, Std Dev = %.5f", closeMean, priceStd);
    PrintFormat("   Upper_Std = %.5f", upperStd);
    PrintFormat("   Lower_Std = %.5f", lowerStd);
    PrintFormat("   Upper_ATR = %.5f", upperATR);
    PrintFormat("   Lower_ATR = %.5f", lowerATR);
}
//+------------------------------------------------------------------+
//| Check for trade setup within analysis window                     |
//| PHASE 3: Removed unused startTime/endTime parameters (Issue #19) |
//+------------------------------------------------------------------+
bool AnalyzeCandles(string dayType) {

    DecisionCandle candle1;
    DecisionCandle candle2;
    DecisionCandle candle3;

    // PHASE 4: Standardized to _Symbol (Issue #31)
    candle1.open      = iOpen(_Symbol, AnalysisPeriod, 3);
    candle1.high      = iHigh(_Symbol, AnalysisPeriod, 3);
    candle1.low       = iLow(_Symbol, AnalysisPeriod, 3);
    candle1.close     = iClose(_Symbol, AnalysisPeriod, 3);
    candle1.time      = iTime(_Symbol, AnalysisPeriod, 3);
    // PHASE 3: Use enums (Issue #25)
    candle1.direction = candle1.close > candle1.open ? CANDLE_GREEN : CANDLE_RED;

    // PHASE 1 BUG FIX: Use g_symbolDigits instead of SYMBOL_DIGITS (Bug #11)
    // SIGNAL FIX #1: Add KijunSen offset - Senkou spans are plotted KijunSen bars ahead
    // Without offset, we compare current price to FUTURE cloud values (wrong!)
    candle1.senkoA = NormalizeDouble(ichi.SenkouSpanA(KijunSen + 3), g_symbolDigits);
    candle1.senkoB = NormalizeDouble(ichi.SenkouSpanB(KijunSen + 3), g_symbolDigits);

    // PHASE 3: Use enums (Issue #25)
    candle1.kumocloud = candle1.senkoA > candle1.senkoB ? KUMO_GREEN : KUMO_RED;

    CandleBodySize(candle1);
    CandleDoji(candle1);

    candle2.open      = iOpen(_Symbol, AnalysisPeriod, 2);
    candle2.high      = iHigh(_Symbol, AnalysisPeriod, 2);
    candle2.low       = iLow(_Symbol, AnalysisPeriod, 2);
    candle2.close     = iClose(_Symbol, AnalysisPeriod, 2);
    candle2.time      = iTime(_Symbol, AnalysisPeriod, 2);
    candle2.direction = candle2.close > candle2.open ? CANDLE_GREEN : CANDLE_RED;

    // PHASE 1 BUG FIX: Use g_symbolDigits instead of SYMBOL_DIGITS (Bug #11)
    // SIGNAL FIX #1: Add KijunSen offset for correct cloud alignment
    candle2.senkoA = NormalizeDouble(ichi.SenkouSpanA(KijunSen + 2), g_symbolDigits);
    candle2.senkoB = NormalizeDouble(ichi.SenkouSpanB(KijunSen + 2), g_symbolDigits);

    candle2.kumocloud = candle2.senkoA > candle2.senkoB ? KUMO_GREEN : KUMO_RED;

    CandleBodySize(candle2);
    CandleDoji(candle2);

    candle3.open      = iOpen(_Symbol, AnalysisPeriod, 1);
    candle3.high      = iHigh(_Symbol, AnalysisPeriod, 1);
    candle3.low       = iLow(_Symbol, AnalysisPeriod, 1);
    candle3.close     = iClose(_Symbol, AnalysisPeriod, 1);
    candle3.time      = iTime(_Symbol, AnalysisPeriod, 1);
    candle3.direction = candle3.close > candle3.open ? CANDLE_GREEN : CANDLE_RED;

    // PHASE 1 BUG FIX: Use g_symbolDigits instead of SYMBOL_DIGITS (Bug #11)
    // SIGNAL FIX #1: Add KijunSen offset for correct cloud alignment
    candle3.senkoA = NormalizeDouble(ichi.SenkouSpanA(KijunSen + 1), g_symbolDigits);
    candle3.senkoB = NormalizeDouble(ichi.SenkouSpanB(KijunSen + 1), g_symbolDigits);

    candle3.kumocloud = candle3.senkoA > candle3.senkoB ? KUMO_GREEN : KUMO_RED;

    CandleBodySize(candle3);
    CandleDoji(candle3);

    if(candle1.istoosmall) {
        tradeDirection = TRADE_DIR_NONE;
        return false;
    }

    if(candle2.istoosmall && candle3.istoosmall) {
        tradeDirection = TRADE_DIR_NONE;
        return false;
    }

    int dojiCount = 0;

    if(candle1.isdoji) {
        dojiCount++;
    }

    if(candle2.isdoji) {
        dojiCount++;
    }

    if(candle3.isdoji) {
        dojiCount++;
    }

    if(dojiCount > 1) {
        tradeDirection = TRADE_DIR_NONE;
        return false;
    }

    // PHASE 3: Use enum comparisons (Issue #25)
    // SIGNAL FIX #2: Add cloud filter for ALL days (not just Monday)
    // SIGNAL FIX #3: Add monotonic close check for stronger pattern confirmation
    // SIGNAL FIX #4: Fix cloud edge comparison (use MathMin/MathMax for correct edge)

    if(candle1.direction == CANDLE_GREEN && candle2.direction == CANDLE_GREEN && candle3.direction == CANDLE_GREEN) {

        // SIGNAL FIX #3: Require monotonic closes (close3 > close2 > close1) for valid bullish pattern
        bool monotonicCloses = (candle3.close > candle2.close) && (candle2.close > candle1.close);
        if(!monotonicCloses) {
            Print("SIGNAL_REJECTED: BUY pattern lacks monotonic closes");
            tradeDirection = TRADE_DIR_NONE;
            return false;
        }

        // SIGNAL FIX #2: Cloud filter for ALL days - price must be ABOVE cloud
        // Calculate cloud top (max of senkoA and senkoB)
        double cloudTop1 = MathMax(candle1.senkoA, candle1.senkoB);
        double cloudTop2 = MathMax(candle2.senkoA, candle2.senkoB);
        double cloudTop3 = MathMax(candle3.senkoA, candle3.senkoB);

        bool priceAboveCloud = (candle1.low > cloudTop1) && (candle2.low > cloudTop2) && (candle3.low > cloudTop3);

        if(!priceAboveCloud) {
            Print("SIGNAL_REJECTED: BUY - Price not above cloud");
            tradeDirection = TRADE_DIR_NONE;
            return false;
        }

        // Monday has additional kumo color requirement
        if(dayType == "Monday" && MONDAY_RULE) {
            if(!(candle1.kumocloud == KUMO_GREEN && candle2.kumocloud == KUMO_GREEN && candle3.kumocloud == KUMO_GREEN)) {
                Print("SIGNAL_REJECTED: Monday BUY requires green cloud");
                tradeDirection = TRADE_DIR_NONE;
                return false;
            }
        }

        PrintCandleDetails(candle1, candle2, candle3);
        Print("SIGNAL_ACCEPTED: BUY - All filters passed");
        tradeDirection = TRADE_DIR_BUY;
        // SIGNAL FIX #6: Record bar index when signal was generated
        g_signalBarIndex = iBars(_Symbol, AnalysisPeriod);
        return true;

    } else if(candle1.direction == CANDLE_RED && candle2.direction == CANDLE_RED && candle3.direction == CANDLE_RED) {

        // SIGNAL FIX #3: Require monotonic closes (close3 < close2 < close1) for valid bearish pattern
        bool monotonicCloses = (candle3.close < candle2.close) && (candle2.close < candle1.close);
        if(!monotonicCloses) {
            Print("SIGNAL_REJECTED: SELL pattern lacks monotonic closes");
            tradeDirection = TRADE_DIR_NONE;
            return false;
        }

        // SIGNAL FIX #2 & #4: Cloud filter for ALL days - price must be BELOW cloud
        // Calculate cloud bottom (min of senkoA and senkoB) - FIXED: was using wrong edge
        double cloudBottom1 = MathMin(candle1.senkoA, candle1.senkoB);
        double cloudBottom2 = MathMin(candle2.senkoA, candle2.senkoB);
        double cloudBottom3 = MathMin(candle3.senkoA, candle3.senkoB);

        bool priceBelowCloud = (candle1.high < cloudBottom1) && (candle2.high < cloudBottom2) && (candle3.high < cloudBottom3);

        if(!priceBelowCloud) {
            Print("SIGNAL_REJECTED: SELL - Price not below cloud");
            tradeDirection = TRADE_DIR_NONE;
            return false;
        }

        // Monday has additional kumo color requirement
        if(dayType == "Monday" && MONDAY_RULE) {
            if(!(candle1.kumocloud == KUMO_RED && candle2.kumocloud == KUMO_RED && candle3.kumocloud == KUMO_RED)) {
                Print("SIGNAL_REJECTED: Monday SELL requires red cloud");
                tradeDirection = TRADE_DIR_NONE;
                return false;
            }
        }

        PrintCandleDetails(candle1, candle2, candle3);
        Print("SIGNAL_ACCEPTED: SELL - All filters passed");
        tradeDirection = TRADE_DIR_SELL;
        // SIGNAL FIX #6: Record bar index when signal was generated
        g_signalBarIndex = iBars(_Symbol, AnalysisPeriod);
        return true;
    }
    tradeDirection = TRADE_DIR_NONE;
    return false;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
string GetDayType(MqlDateTime &timeStruct) {
    // PHASE 1 BUG FIX: day_of_week returns 0 for Sunday, not 7 (Bug #18)
    switch(timeStruct.day_of_week) {
        case 0:
            return "Sunday";   // Fixed: was case 7
        case 1:
            return "Monday";
        case 2:
            return "Tuesday";
        case 3:
            return "Wednesday";
        case 4:
            return "Thursday";
        case 5:
            return "Friday";
        case 6:
            return "Saturday";
        default:
            return "Unknown";
    }
}

//+------------------------------------------------------------------+
//| Return open price by order type                                  |
//+------------------------------------------------------------------+
double PriceOpenByOrderType(const string symbol, const ENUM_ORDER_TYPE order_type) {

    MqlTick tick = {};

    //--- get the last prices by symbol
    if(!SymbolInfoTick(symbol, tick)) {
        Print("SymbolInfoTick() failed. Error ", GetLastError());
        return 0;
    }

    //--- return the price depending on the order type
    switch(order_type) {
        case ORDER_TYPE_BUY:
            return (tick.ask);
        case ORDER_TYPE_SELL:
            return (tick.bid);
        default:
            return (0);
    }
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int TimeDayMQL4(datetime date) {
    MqlDateTime tm;
    TimeToStruct(date, tm);
    return (tm.day);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double mathNearest(double v, double to) {
    return to * MathRound(v / to);
}

//+------------------------------------------------------------------+
//| PHASE 4: Simplified step-function risk logic (Issue #33)          |
//| Calculates risk amount based on account balance tier              |
//| Rounds balance to nearest order of magnitude before applying risk |
//+------------------------------------------------------------------+
double getRiskAmount() {
    double bal = AccountInfoDouble(ACCOUNT_BALANCE);

    if(bal <= 0) {
        return 0;
    }

    // Determine rounding step based on balance magnitude
    // bal < 10: round to 1, bal < 100: round to 10, etc.
    double step;
    if(bal < 10)        step = 1;
    else if(bal < 100)  step = 10;
    else if(bal < 1000) step = 100;
    else                step = 1000;

    // Round balance to step and apply risk percentage
    double roundedBal = mathNearest(bal, step);
    return roundedBal * (RiskPercent / 100);
}

// PHASE 4: Moved signal declaration to globals section (Issue #28)

// PHASE 3: Track if info label has been created (Issue #20)
bool g_infoLabelCreated = false;

//+------------------------------------------------------------------+
//| PHASE 5: Van Tharp SQN - R-Multiple Tracking Globals              |
//+------------------------------------------------------------------+
double g_rMultiples[];           // Array to store R-multiples
int    g_rMultipleCount = 0;     // Number of R-multiples recorded
double g_sumR = 0.0;             // Sum of R-multiples
double g_sumRSq = 0.0;           // Sum of squared R-multiples

//+------------------------------------------------------------------+
//| PHASE 5: Logistic/Sigmoid Score Helper                            |
//| Smooth scoring function: returns 0-1 based on value vs midpoint   |
//+------------------------------------------------------------------+
double LogisticScore(double value, double midpoint, double slope) {
    return 1.0 / (1.0 + MathExp(-slope * (value - midpoint)));
}

//+------------------------------------------------------------------+
//| PHASE 5: Collect R-Multiples from Trade History                   |
//| Returns count of valid trades processed                           |
//| Uses ATR-based fallback when DEAL_SL is not available             |
//+------------------------------------------------------------------+
int CollectRMultiplesFromHistory() {
    // Reset tracking
    ArrayFree(g_rMultiples);
    g_rMultipleCount = 0;
    g_sumR = 0.0;
    g_sumRSq = 0.0;

    if(!HistorySelect(0, TimeCurrent())) {
        Print("ERROR: Failed to select history");
        return 0;
    }

    int deals = HistoryDealsTotal();
    ArrayResize(g_rMultiples, deals);  // Pre-allocate max size

    double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

    if(tickSize <= 0 || tickValue <= 0) {
        Print("ERROR: Invalid tick value/size");
        return 0;
    }

    for(int i = 0; i < deals; i++) {
        ulong ticket = HistoryDealGetTicket(i);
        if(ticket == 0) continue;

        // Only process closing deals (OUT)
        if(HistoryDealGetInteger(ticket, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;

        // Get deal details
        double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
        double commission = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
        double swap = HistoryDealGetDouble(ticket, DEAL_SWAP);
        double netProfit = profit + commission + swap;

        double sl = HistoryDealGetDouble(ticket, DEAL_SL);
        double openPrice = HistoryDealGetDouble(ticket, DEAL_PRICE);
        double volume = HistoryDealGetDouble(ticket, DEAL_VOLUME);

        if(volume <= 0) continue;

        double initialRisk = 0;
        double slDistance = MathAbs(openPrice - sl);

        if(slDistance > 0) {
            // Method 1: Use actual SL distance from deal history
            initialRisk = slDistance * volume * tickValue / tickSize;
        } else {
            // Method 2: FALLBACK - Estimate risk based on RiskPercent setting
            // Since DEAL_SL often returns 0 (SL modified after order), we estimate
            // Initial risk = Balance * RiskPercent / 100
            // This is what the EA actually risked per trade
            double balance = AccountInfoDouble(ACCOUNT_BALANCE);
            if(balance <= 0) balance = 10000.0;  // Default for tester

            initialRisk = balance * (RiskPercent / 100.0);

            // Sanity check: risk should be at least the loss amount
            if(netProfit < 0 && MathAbs(netProfit) > initialRisk) {
                initialRisk = MathAbs(netProfit);
            }
        }

        if(initialRisk <= 0) continue;

        // Calculate R-multiple: profit / risk
        double rMultiple = netProfit / initialRisk;

        // Store R-multiple
        g_rMultiples[g_rMultipleCount] = rMultiple;
        g_sumR += rMultiple;
        g_sumRSq += rMultiple * rMultiple;
        g_rMultipleCount++;
    }

    // Resize to actual count
    ArrayResize(g_rMultiples, g_rMultipleCount);

    return g_rMultipleCount;
}

//+------------------------------------------------------------------+
//| PHASE 5: Calculate Expectancy (Mean R-Multiple)                   |
//+------------------------------------------------------------------+
double CalcExpectancy() {
    if(g_rMultipleCount == 0) return 0.0;
    return g_sumR / g_rMultipleCount;
}

//+------------------------------------------------------------------+
//| PHASE 5: Calculate Standard Deviation of R-Multiples              |
//+------------------------------------------------------------------+
double CalcRStdDev() {
    if(g_rMultipleCount < 2) return 0.0;

    double mean = CalcExpectancy();
    double variance = (g_sumRSq / g_rMultipleCount) - (mean * mean);

    // Use sample variance (n-1 denominator)
    variance = variance * g_rMultipleCount / (g_rMultipleCount - 1);

    if(variance <= 0) return 0.0;
    return MathSqrt(variance);
}

//+------------------------------------------------------------------+
//| PHASE 5: Calculate Median Absolute Deviation (Robust alternative) |
//+------------------------------------------------------------------+
double CalcMAD() {
    if(g_rMultipleCount < 2) return 0.0;

    // Find median
    double sorted[];
    ArrayCopy(sorted, g_rMultiples);
    ArraySort(sorted);

    double median;
    int mid = g_rMultipleCount / 2;
    if(g_rMultipleCount % 2 == 0) {
        median = (sorted[mid - 1] + sorted[mid]) / 2.0;
    } else {
        median = sorted[mid];
    }

    // Calculate absolute deviations from median
    double deviations[];
    ArrayResize(deviations, g_rMultipleCount);
    for(int i = 0; i < g_rMultipleCount; i++) {
        deviations[i] = MathAbs(g_rMultiples[i] - median);
    }

    // Find median of deviations
    ArraySort(deviations);
    double mad;
    if(g_rMultipleCount % 2 == 0) {
        mad = (deviations[mid - 1] + deviations[mid]) / 2.0;
    } else {
        mad = deviations[mid];
    }

    // Scale MAD to be comparable to StdDev (multiply by 1.4826)
    return mad * 1.4826;
}

//+------------------------------------------------------------------+
//| PHASE 5: Calculate Skewness (Martingale Detection)                |
//| Negative skewness indicates fat left tail (Martingale-like)       |
//+------------------------------------------------------------------+
double CalcSkewness() {
    if(g_rMultipleCount < 3) return 0.0;

    double mean = CalcExpectancy();
    double stdDev = CalcRStdDev();

    if(stdDev <= 0) return 0.0;

    double sumCubed = 0.0;
    for(int i = 0; i < g_rMultipleCount; i++) {
        double diff = (g_rMultiples[i] - mean) / stdDev;
        sumCubed += diff * diff * diff;
    }

    // Fisher's skewness with bias correction
    double n = g_rMultipleCount;
    double skewness = (n / ((n - 1.0) * (n - 2.0))) * sumCubed;

    return skewness;
}

//+------------------------------------------------------------------+
//| PHASE 5: Calculate Downside Deviation (for Sortino Ratio)         |
//+------------------------------------------------------------------+
double CalcDownsideDeviation(double targetR = 0.0) {
    if(g_rMultipleCount < 2) return 0.0;

    double sumSqBelow = 0.0;
    int countBelow = 0;

    for(int i = 0; i < g_rMultipleCount; i++) {
        if(g_rMultiples[i] < targetR) {
            double diff = g_rMultiples[i] - targetR;
            sumSqBelow += diff * diff;
            countBelow++;
        }
    }

    if(countBelow == 0) return 0.0;

    return MathSqrt(sumSqBelow / countBelow);
}

//+------------------------------------------------------------------+
//| PHASE 5: Van Tharp SQN - Standard Formula                         |
//| SQN = sqrt(min(N, 100)) * (Expectancy / StdDev)                   |
//+------------------------------------------------------------------+
double CalcSQN_Standard() {
    if(g_rMultipleCount < 10) return 0.0;

    double expectancy = CalcExpectancy();
    double stdDev = CalcRStdDev();

    if(stdDev <= 0) return 0.0;

    // Van Tharp recommends capping N at 100
    int cappedN = MathMin(g_rMultipleCount, 100);

    return MathSqrt(cappedN) * (expectancy / stdDev);
}

//+------------------------------------------------------------------+
//| PHASE 5: Van Tharp SQN - Robust Version (using MAD)               |
//| More resistant to outliers than standard version                  |
//+------------------------------------------------------------------+
double CalcSQN_Robust() {
    if(g_rMultipleCount < 10) return 0.0;

    double expectancy = CalcExpectancy();
    double mad = CalcMAD();

    if(mad <= 0) return 0.0;

    int cappedN = MathMin(g_rMultipleCount, 100);

    return MathSqrt(cappedN) * (expectancy / mad);
}

//+------------------------------------------------------------------+
//| PHASE 5: Sleep Ratio - SQN adjusted for Drawdown                  |
//| High SQN with high DD = poor "sleep at night" factor              |
//+------------------------------------------------------------------+
double CalcSleepRatio() {
    double sqn = CalcSQN_Standard();
    double ddPercent = TesterStatistics(STAT_BALANCE_DDREL_PERCENT);

    if(ddPercent <= 0) ddPercent = 0.01;  // Avoid division by zero

    // Normalize DD to 0-10 scale, then divide SQN by it
    return sqn / (ddPercent / 10.0);
}

//+------------------------------------------------------------------+
//| PHASE 5: Calculate Sortino Ratio                                  |
//| Like Sharpe but only penalizes downside volatility                |
//+------------------------------------------------------------------+
double CalcSortinoRatio() {
    double expectancy = CalcExpectancy();
    double downsideDev = CalcDownsideDeviation(0.0);

    if(downsideDev <= 0) return expectancy > 0 ? 10.0 : 0.0;  // Cap if no downside

    return expectancy / downsideDev;
}

//+------------------------------------------------------------------+
//| PHASE 5: Get SQN Grade (Van Tharp's Scale)                        |
//+------------------------------------------------------------------+
string GetSQNGrade(double sqn) {
    if(sqn >= 7.0) return "Holy Grail";
    if(sqn >= 5.0) return "Superb";
    if(sqn >= 3.0) return "Excellent";
    if(sqn >= 2.0) return "Good";
    if(sqn >= 1.5) return "Average";
    if(sqn >= 1.0) return "Below Average";
    return "Poor";
}

//+------------------------------------------------------------------+
//| PHASE 3: State Persistence via GlobalVariables (Issue #15)        |
//| Saves/restores critical EA state across restarts                  |
//+------------------------------------------------------------------+
string g_gvPrefix = "";  // Prefix for global variables (set in OnInit)

void InitializeGlobalVariablePrefix() {
    // Create unique prefix: EA_Symbol_MagicNumber_
    g_gvPrefix = "TS_" + _Symbol + "_" + IntegerToString(g_magicNumber) + "_";
}

void SaveStateToGlobalVariables() {
    // Save critical state for recovery after restart
    GlobalVariableSet(g_gvPrefix + "tradeTaken", tradeTaken ? 1.0 : 0.0);
    GlobalVariableSet(g_gvPrefix + "tradeDirection", (double)tradeDirection);
    GlobalVariableSet(g_gvPrefix + "searchRecovery", searchRecoveryTrade ? 1.0 : 0.0);
    GlobalVariableSet(g_gvPrefix + "recoveryDir", (double)recoveryTradeDirection);
    GlobalVariableSet(g_gvPrefix + "normalTicket", (double)normalTradeTicket);
    GlobalVariableSet(g_gvPrefix + "positionId", (double)g_normalTradePositionId);
    GlobalVariableSet(g_gvPrefix + "tradesToday", (double)g_tradesToday);
    GlobalVariableSet(g_gvPrefix + "dayStartDate", (double)g_dayStartDate);
    GlobalVariableSet(g_gvPrefix + "dayStartEquity", g_dayStartEquity);
    GlobalVariableSet(g_gvPrefix + "dailyLossHit", g_dailyLossLimitHit ? 1.0 : 0.0);
    GlobalVariableSet(g_gvPrefix + "signal", signal ? 1.0 : 0.0);
    GlobalVariableSet(g_gvPrefix + "lastCheckTime", (double)lastCheckTime);
}

bool LoadStateFromGlobalVariables() {
    // Check if state exists
    if(!GlobalVariableCheck(g_gvPrefix + "tradeTaken")) {
        Print("No saved state found - starting fresh");
        return false;
    }

    // Restore state
    tradeTaken = GlobalVariableGet(g_gvPrefix + "tradeTaken") > 0.5;
    tradeDirection = (ENUM_TRADE_DIRECTION)(int)GlobalVariableGet(g_gvPrefix + "tradeDirection");
    searchRecoveryTrade = GlobalVariableGet(g_gvPrefix + "searchRecovery") > 0.5;
    recoveryTradeDirection = (ENUM_TRADE_DIRECTION)(int)GlobalVariableGet(g_gvPrefix + "recoveryDir");
    normalTradeTicket = (ulong)GlobalVariableGet(g_gvPrefix + "normalTicket");
    g_normalTradePositionId = (ulong)GlobalVariableGet(g_gvPrefix + "positionId");
    g_tradesToday = (int)GlobalVariableGet(g_gvPrefix + "tradesToday");
    g_dayStartDate = (int)GlobalVariableGet(g_gvPrefix + "dayStartDate");
    g_dayStartEquity = GlobalVariableGet(g_gvPrefix + "dayStartEquity");
    g_dailyLossLimitHit = GlobalVariableGet(g_gvPrefix + "dailyLossHit") > 0.5;
    signal = GlobalVariableGet(g_gvPrefix + "signal") > 0.5;
    lastCheckTime = (datetime)(long)GlobalVariableGet(g_gvPrefix + "lastCheckTime");

    Print("State restored from GlobalVariables");
    Print("  tradeTaken=", tradeTaken, " tradeDir=", tradeDirection);
    Print("  searchRecovery=", searchRecoveryTrade, " recoveryDir=", recoveryTradeDirection);
    Print("  tradesToday=", g_tradesToday, " dailyLossHit=", g_dailyLossLimitHit);

    return true;
}

void ClearGlobalVariables() {
    // Clean up all our global variables
    GlobalVariableDel(g_gvPrefix + "tradeTaken");
    GlobalVariableDel(g_gvPrefix + "tradeDirection");
    GlobalVariableDel(g_gvPrefix + "searchRecovery");
    GlobalVariableDel(g_gvPrefix + "recoveryDir");
    GlobalVariableDel(g_gvPrefix + "normalTicket");
    GlobalVariableDel(g_gvPrefix + "positionId");
    GlobalVariableDel(g_gvPrefix + "tradesToday");
    GlobalVariableDel(g_gvPrefix + "dayStartDate");
    GlobalVariableDel(g_gvPrefix + "dayStartEquity");
    GlobalVariableDel(g_gvPrefix + "dailyLossHit");
    GlobalVariableDel(g_gvPrefix + "signal");
    GlobalVariableDel(g_gvPrefix + "lastCheckTime");
}

//+------------------------------------------------------------------+
//| PHASE 3: Check data availability before using indicators (#23)    |
//+------------------------------------------------------------------+
bool CheckDataAvailability() {
    // Check that we have enough bars for analysis
    int barsAvailable = Bars(_Symbol, AnalysisPeriod);
    int requiredBars = MathMax(SenkouSpanB, atrPeriod) + 10;  // Need indicator periods + buffer

    if(barsAvailable < requiredBars) {
        static datetime lastWarning = 0;
        if(TimeCurrent() - lastWarning > 60) {  // Warn once per minute
            Print("WARNING: Insufficient bars. Have: ", barsAvailable, " Need: ", requiredBars);
            lastWarning = TimeCurrent();
        }
        return false;
    }

    // Check ATR indicator has calculated
    if(BarsCalculated(g_atrHandle) < atrPeriod) {
        Print("WARNING: ATR indicator not ready");
        return false;
    }

    return true;
}

//+------------------------------------------------------------------+
//| Expert tick function                                              |
//+------------------------------------------------------------------+
void OnTick() {

    // PHASE 3: Check data availability before processing (Issue #23)
    if(!CheckDataAvailability()) {
        return;
    }

    // PHASE 3: Refresh Ichimoku indicator (Issue #22)
    // Note: CiIchimoku::Refresh() returns void, check data availability instead
    ichi.Refresh();

    // PHASE 3: Create info label only once, not every tick (Issue #20)
    if(!g_infoLabelCreated) {
        string identifier = EndDate + " " + SetName;
        if(ObjectCreate(0, identifier, OBJ_LABEL, 0, 0, 0)) {
            ObjectSetString(0, identifier, OBJPROP_FONT, "Arial");
            ObjectSetInteger(0, identifier, OBJPROP_FONTSIZE, 24);
            ObjectSetString(0, identifier, OBJPROP_TEXT, "END DATE: " + EndDate + " Set: " + SetName);
            ObjectSetInteger(0, identifier, OBJPROP_COLOR, clrDarkCyan);
            ObjectSetInteger(0, identifier, OBJPROP_XDISTANCE, 500);
            ObjectSetInteger(0, identifier, OBJPROP_YDISTANCE, 10);
            g_infoLabelCreated = true;
        }
    }

    // PHASE 4: Removed commented WebRequest and debug code (Issue #29)

    datetime    currentTime = TimeCurrent();
    MqlDateTime timeStruct;
    TimeToStruct(currentTime, timeStruct);

    // Reset trade flag at the start of a new day
    if(TimeDayMQL4(currentTime) != TimeDayMQL4(lastCheckTime)) {

        signal     = false;
        tradeTaken = false;

        // PHASE 4: Removed unused numTradingDays increment (Issue #27)
    }

    // If trade already taken for today, exit
    if(tradeTaken && !searchRecoveryTrade) {
        return;
    }
    // Get today's trade time
    datetime todayTradeTime = GetTodayTradeTime();

    // Get analysis bars based on day of week
    int analysisBars = GetAnalysisBars();

    // PHASE 1 BUG FIX: Use PeriodSeconds() instead of AnalysisPeriod * 60 (Bug #6)
    // AnalysisPeriod is an ENUM, not minutes! PERIOD_H1 = 16385, not 60
    datetime analysisEndTime = todayTradeTime + analysisBars * PeriodSeconds(AnalysisPeriod);

    if(lastTradeSearchTime == 0) {
        lastTradeSearchTime = todayTradeTime + (TradingHourLimit * 60 * 60);
    }

    // PHASE 4: Standardized to _Symbol (Issue #31)
    bool newBar = NewBar.CheckNewBar(_Symbol, AnalysisPeriod);

    if(newBar && !signal && !searchRecoveryTrade) {

        // Check if we're within the analysis window
        if(currentTime >= todayTradeTime && currentTime <= analysisEndTime) {

            Print("Today's Trade Time: ", todayTradeTime);
            Print("Current Time: ", currentTime);
            Print("Analysis End Time: ", analysisEndTime);

            // PHASE 1 BUG FIX: Use PeriodSeconds() (Bug #6)
            Print(todayTradeTime + 3 * PeriodSeconds(AnalysisPeriod));

            // PHASE 1 BUG FIX: Use PeriodSeconds() (Bug #6)
            if((currentTime >= todayTradeTime + 3 * PeriodSeconds(AnalysisPeriod)) && !signal) {

                string todayType = GetDayType(timeStruct);

                // PHASE 3: Removed unused parameters (Issue #19)
                signal = AnalyzeCandles(todayType);
            }
        }
    }

    if(searchRecoveryTrade) {

        // PHASE 4: Standardized to _Symbol (Issue #31)
        double   open  = iOpen(_Symbol, AnalysisPeriod, 1);
        double   high  = iHigh(_Symbol, AnalysisPeriod, 1);
        double   low   = iLow(_Symbol, AnalysisPeriod, 1);
        double   close = iClose(_Symbol, AnalysisPeriod, 1);
        datetime time  = iTime(_Symbol, AnalysisPeriod, 1);

        // PHASE 1 BUG FIX: Use g_symbolDigits instead of SYMBOL_DIGITS (Bug #11)
        // SIGNAL FIX #1: Add KijunSen offset for correct cloud alignment
        double senkoA = NormalizeDouble(ichi.SenkouSpanA(KijunSen + 1), g_symbolDigits);
        double senkoB = NormalizeDouble(ichi.SenkouSpanB(KijunSen + 1), g_symbolDigits);

        double minCloudValue = senkoA < senkoB ? senkoA : senkoB;
        double maxCloudValue = senkoA > senkoB ? senkoA : senkoB;

        // PHASE 1 BUG FIX: Use GetATRValue() instead of iATR() (Bug #1)
        double atrValue = GetATRValue(0);
        if(atrValue <= 0) {
            Print("ERROR: Cannot get ATR value for recovery trade");
            return;
        }

        // PHASE 4: Removed commented debug code (Issue #29)
        // PHASE 3: Use enum comparison (Issue #25)
        if(recoveryTradeDirection == TRADE_DIR_SELL) {

            if(high < minCloudValue) {

                Print("Trade taken - Sell", "Current Time: ", currentTime, " dt: ", TimeCurrent());

                // PHASE 4: Standardized to _Symbol (Issue #31)
                double openPrice = PriceOpenByOrderType(_Symbol, ORDER_TYPE_SELL);

                double volume = 0;
                double sl, tp = 0;

                if(USE_ATR_BOUND) {
                    if(atrValue < LOWER_ATR_BOUND || atrValue > UPPER_ATR_BOUND) {
                        Print("ATR Value out of bounds: ", atrValue);
                        searchRecoveryTrade = false;
                        lastTradeSearchTime = 0;
                        // PHASE 3: Use enum (Issue #25)
                        recoveryTradeDirection = TRADE_DIR_NONE;
                        return;
                    }
                }

                // PHASE 1 BUG FIX: Use helper functions for SL/TP/Volume (Bug #4, #7, #2)
                sl = CalculateSL(openPrice, atrValue, atrSLMultiplier, false);  // false = SELL
                tp = CalculateTP(openPrice, atrValue, atrSLMultiplier, RecoveryRiskRewardRatio, false);

                double risk = getRiskAmount();
                volume = SafeCalculateVolume(risk, atrValue, atrSLMultiplier);
                if(volume <= 0) {
                    Print("ERROR: Failed to calculate valid volume for recovery SELL");
                    return;
                }

                // PHASE 4: Removed commented dead code (Issue #29)

                double slpr = 0;
                double tppr = 0;

                double
                    lotsMinimum  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN),
                    lotsMaximum  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX),
                    lotsStepSize = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

                volume = MathMin(lotsMaximum,
                                 MathMax(lotsMinimum,
                                         MathRound(volume / lotsStepSize) * lotsStepSize));

                // PHASE 3: Check OrderCalcProfit return values (Issue #24)
                if(!OrderCalcProfit(ORDER_TYPE_SELL, _Symbol, volume, openPrice, sl, slpr)) {
                    Print("WARNING: OrderCalcProfit failed for SL calculation");
                }
                if(!OrderCalcProfit(ORDER_TYPE_SELL, _Symbol, volume, openPrice, tp, tppr)) {
                    Print("WARNING: OrderCalcProfit failed for TP calculation");
                }

                Print("Recovery Loss: ", slpr);

                Print("Recovery Profit: ", tppr);

                Print("ATR Value: ", atrValue);

                // PHASE 2: Check daily limits before trading
                if(!CheckDailyLimits()) {
                    searchRecoveryTrade = false;
                    recoveryTradeDirection = TRADE_DIR_NONE;
                    return;
                }

                string comment = "RECOVERY " + SetName;

                // PHASE 4: Standardized to _Symbol (Issue #31)
                trade.Sell(volume, _Symbol, 0, sl, tp, comment);

                // PHASE 2: Increment trade counter
                IncrementTradeCount();

                searchRecoveryTrade = false;
                lastTradeSearchTime = 0;
                recoveryTradeDirection = TRADE_DIR_NONE;
            }
        }

        // PHASE 3: Use enum comparison (Issue #25)
        if(recoveryTradeDirection == TRADE_DIR_BUY) {

            if(low > maxCloudValue) {

                Print("Trade taken - Buy", "Current Time: ", currentTime, " dt: ", TimeCurrent());

                // PHASE 4: Standardized to _Symbol (Issue #31)
                double openPrice = PriceOpenByOrderType(_Symbol, ORDER_TYPE_BUY);

                double volume = 0;
                double sl, tp = 0;

                if(USE_ATR_BOUND) {
                    if(atrValue < LOWER_ATR_BOUND || atrValue > UPPER_ATR_BOUND) {
                        Print("ATR Value out of bounds: ", atrValue);
                        searchRecoveryTrade = false;
                        lastTradeSearchTime = 0;
                        recoveryTradeDirection = TRADE_DIR_NONE;
                        return;
                    }
                }

                // PHASE 1 BUG FIX: Use helper functions for SL/TP/Volume (Bug #7, #9, #2)
                sl = CalculateSL(openPrice, atrValue, atrSLMultiplier, true);  // true = BUY
                tp = CalculateTP(openPrice, atrValue, atrSLMultiplier, RecoveryRiskRewardRatio, true);

                double risk = getRiskAmount();
                volume = SafeCalculateVolume(risk, atrValue, atrSLMultiplier);
                if(volume <= 0) {
                    Print("ERROR: Failed to calculate valid volume for recovery BUY");
                    return;
                }

                double slpr = 0;
                double tppr = 0;

                double
                    lotsMinimum  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN),
                    lotsMaximum  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX),
                    lotsStepSize = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

                volume = MathMin(lotsMaximum,
                                 MathMax(lotsMinimum,
                                         MathRound(volume / lotsStepSize) * lotsStepSize));

                // PHASE 3: Check OrderCalcProfit return values (Issue #24)
                if(!OrderCalcProfit(ORDER_TYPE_BUY, _Symbol, volume, openPrice, sl, slpr)) {
                    Print("WARNING: OrderCalcProfit failed for SL calculation");
                }
                if(!OrderCalcProfit(ORDER_TYPE_BUY, _Symbol, volume, openPrice, tp, tppr)) {
                    Print("WARNING: OrderCalcProfit failed for TP calculation");
                }

                Print("Recovery Loss: ", slpr);

                Print("Recovery Profit: ", tppr);

                Print("ATR Value: ", atrValue);

                // PHASE 2: Check daily limits before trading
                if(!CheckDailyLimits()) {
                    searchRecoveryTrade = false;
                    recoveryTradeDirection = TRADE_DIR_NONE;
                    return;
                }

                string comment = "RECOVERY " + SetName;

                // PHASE 4: Standardized to _Symbol (Issue #31)
                trade.Buy(volume, _Symbol, 0, sl, tp, comment);

                // PHASE 2: Increment trade counter
                IncrementTradeCount();

                searchRecoveryTrade = false;
                lastTradeSearchTime = 0;
                recoveryTradeDirection = TRADE_DIR_NONE;
            }
        }
    }

    if(currentTime >= lastTradeSearchTime) {
        lastTradeSearchTime = 0;
        signal              = false;
        tradeTaken          = false;
        searchRecoveryTrade = false;
        normalTradeTicket   = 0;
    }

    // SIGNAL FIX #6: Check for signal expiry before using it
    if(signal && SignalExpiryBars > 0) {
        int currentBarIndex = iBars(_Symbol, AnalysisPeriod);
        int barsSinceSignal = currentBarIndex - g_signalBarIndex;
        if(barsSinceSignal > SignalExpiryBars) {
            Print("SIGNAL_EXPIRED: Signal was ", barsSinceSignal, " bars old (max: ", SignalExpiryBars, ")");
            signal = false;
            tradeDirection = TRADE_DIR_NONE;
            g_signalBarIndex = 0;
        }
    }

    if(signal && !searchRecoveryTrade) {

        // PHASE 4: Standardized to _Symbol (Issue #31)
        double high = iHigh(_Symbol, AnalysisPeriod, 1);
        double low  = iLow(_Symbol, AnalysisPeriod, 1);

        // PHASE 1 BUG FIX: Use GetATRValue() instead of iATR() (Bug #1)
        double atrValue = GetATRValue(0);
        if(atrValue <= 0) {
            Print("ERROR: Cannot get ATR value for normal trade");
            return;
        }

        // PHASE 1 BUG FIX: Use g_symbolDigits instead of SYMBOL_DIGITS (Bug #11)
        // SIGNAL FIX #1: Add KijunSen offset for correct cloud alignment
        double senkoA = NormalizeDouble(ichi.SenkouSpanA(KijunSen + 1), g_symbolDigits);
        double senkoB = NormalizeDouble(ichi.SenkouSpanB(KijunSen + 1), g_symbolDigits);

        double minCloudValue = senkoA < senkoB ? senkoA : senkoB;
        double maxCloudValue = senkoA > senkoB ? senkoA : senkoB;

        datetime t = iTime(_Symbol, AnalysisPeriod, 0);

        // PHASE 3: Use enum comparison (Issue #25)
        if(tradeDirection == TRADE_DIR_SELL) {

            if(high < minCloudValue) {

                Print("Trade taken - Sell", "Current Time: ", currentTime, " dt: ", t);

                tradeTaken = true;

                // PHASE 4: Standardized to _Symbol (Issue #31)
                double openPrice = PriceOpenByOrderType(_Symbol, ORDER_TYPE_SELL);

                double volume = 0;
                double sl, tp = 0;

                if(USE_ATR_BOUND) {
                    if(atrValue < LOWER_ATR_BOUND || atrValue > UPPER_ATR_BOUND) {
                        Print("ATR Value out of bounds: ", atrValue);
                        tradeTaken = false;
                        return;
                    }
                }

                // PHASE 1 BUG FIX: Use helper functions for SL/TP/Volume (Bug #7, #2)
                sl = CalculateSL(openPrice, atrValue, atrSLMultiplier, false);  // false = SELL
                tp = CalculateTP(openPrice, atrValue, atrSLMultiplier, RiskRewardRatio, false);

                // PHASE 6: NB uses fixed lots, standard mode uses risk-based sizing
                double risk = getRiskAmount();
                double stdVolume = SafeCalculateVolume(risk, atrValue, atrSLMultiplier);
                volume = GetPositionLots(stdVolume);
                if(volume <= 0) {
                    Print("ERROR: Failed to calculate valid volume for normal SELL");
                    tradeTaken = false;
                    return;
                }

                double slpr = 0;
                double tppr = 0;

                // PHASE 3: Check OrderCalcProfit return values (Issue #24)
                if(!OrderCalcProfit(ORDER_TYPE_SELL, _Symbol, volume, openPrice, sl, slpr)) {
                    Print("WARNING: OrderCalcProfit failed for SL calculation");
                }
                if(!OrderCalcProfit(ORDER_TYPE_SELL, _Symbol, volume, openPrice, tp, tppr)) {
                    Print("WARNING: OrderCalcProfit failed for TP calculation");
                }

                Print("Loss: ", slpr);
                Print("Profit: ", tppr);
                Print("ATR Value: ", atrValue);

                // PHASE 2: Check daily limits before trading
                if(!CheckDailyLimits()) {
                    tradeTaken = false;
                    return;
                }

                // PHASE 8: Check deadband filter
                if(!IsDeadbandTradeAllowed()) {
                    Print("Trade blocked by Deadband filter");
                    tradeTaken = false;
                    return;
                }
                // Apply deadband size multiplier (50% for YELLOW, 100% for GREEN)
                volume = volume * GetDeadbandSizeMultiplier();
                if(volume <= 0) {
                    Print("Trade blocked by Deadband - zero volume");
                    tradeTaken = false;
                    return;
                }

                // PHASE 6: Include NB stage in comment when active
                string comment = "NORMAL " + SetName;
                if(NeckBreakerMode == NB_MINI) {
                    comment = StringFormat("NB_S%d " + SetName, NB_CurrentStage);
                }

                // PHASE 1 BUG FIX: Add trade execution verification (Bug #10)
                // PHASE 4: Standardized to _Symbol (Issue #31)
                if(!trade.Sell(volume, _Symbol, 0, sl, tp, comment)) {
                    Print("ERROR: Sell order failed: ", trade.ResultRetcodeDescription());
                    tradeTaken = false;
                    return;
                }

                if(trade.ResultRetcode() != TRADE_RETCODE_DONE && trade.ResultRetcode() != TRADE_RETCODE_PLACED) {
                    Print("ERROR: Sell order rejected: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
                    tradeTaken = false;
                    return;
                }

                // PHASE 2: Increment trade counter
                IncrementTradeCount();

                // PHASE 1 BUG FIX: Store position ID correctly (Bug #5)
                ulong dealTicket = trade.ResultDeal();
                if(dealTicket > 0 && HistoryDealSelect(dealTicket)) {
                    g_normalTradePositionId = HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
                    Print("Trade executed. Position ID: ", g_normalTradePositionId);
                }
                normalTradeTicket = trade.ResultOrder();

                // PHASE 3: Use enum (Issue #25)
                recoveryTradeDirection = TRADE_DIR_SELL;
            }
        }

        // PHASE 3: Use enum comparison (Issue #25)
        if(tradeDirection == TRADE_DIR_BUY) {

            if(low > maxCloudValue) {

                Print("Trade taken - Buy", "Current Time: ", currentTime, " dt: ", t);

                tradeTaken = true;

                // PHASE 4: Standardized to _Symbol (Issue #31)
                double openPrice = PriceOpenByOrderType(_Symbol, ORDER_TYPE_BUY);

                double volume = 0;
                double sl, tp = 0;

                if(USE_ATR_BOUND) {
                    if(atrValue < LOWER_ATR_BOUND || atrValue > UPPER_ATR_BOUND) {
                        Print("ATR Value out of bounds: ", atrValue);
                        tradeTaken = false;
                        return;
                    }
                }

                // PHASE 1 BUG FIX: Use helper functions for SL/TP/Volume (Bug #7, #2)
                sl = CalculateSL(openPrice, atrValue, atrSLMultiplier, true);  // true = BUY
                tp = CalculateTP(openPrice, atrValue, atrSLMultiplier, RiskRewardRatio, true);

                // PHASE 6: NB uses fixed lots, standard mode uses risk-based sizing
                double risk = getRiskAmount();
                double stdVolume = SafeCalculateVolume(risk, atrValue, atrSLMultiplier);
                volume = GetPositionLots(stdVolume);
                if(volume <= 0) {
                    Print("ERROR: Failed to calculate valid volume for normal BUY");
                    tradeTaken = false;
                    return;
                }

                double slpr = 0;
                double tppr = 0;

                // PHASE 3: Check OrderCalcProfit return values (Issue #24)
                if(!OrderCalcProfit(ORDER_TYPE_BUY, _Symbol, volume, openPrice, sl, slpr)) {
                    Print("WARNING: OrderCalcProfit failed for SL calculation");
                }
                if(!OrderCalcProfit(ORDER_TYPE_BUY, _Symbol, volume, openPrice, tp, tppr)) {
                    Print("WARNING: OrderCalcProfit failed for TP calculation");
                }

                Print("Loss: ", slpr);
                Print("Profit: ", tppr);
                Print("ATR Value: ", atrValue);

                // PHASE 2: Check daily limits before trading
                if(!CheckDailyLimits()) {
                    tradeTaken = false;
                    return;
                }

                // PHASE 8: Check deadband filter
                if(!IsDeadbandTradeAllowed()) {
                    Print("Trade blocked by Deadband filter");
                    tradeTaken = false;
                    return;
                }
                // Apply deadband size multiplier (50% for YELLOW, 100% for GREEN)
                volume = volume * GetDeadbandSizeMultiplier();
                if(volume <= 0) {
                    Print("Trade blocked by Deadband - zero volume");
                    tradeTaken = false;
                    return;
                }

                // PHASE 6: Include NB stage in comment when active
                string comment = "NORMAL " + SetName;
                if(NeckBreakerMode == NB_MINI) {
                    comment = StringFormat("NB_S%d " + SetName, NB_CurrentStage);
                }

                // PHASE 1 BUG FIX: Add trade execution verification (Bug #10)
                // PHASE 4: Standardized to _Symbol (Issue #31)
                if(!trade.Buy(volume, _Symbol, 0, sl, tp, comment)) {
                    Print("ERROR: Buy order failed: ", trade.ResultRetcodeDescription());
                    tradeTaken = false;
                    return;
                }

                if(trade.ResultRetcode() != TRADE_RETCODE_DONE && trade.ResultRetcode() != TRADE_RETCODE_PLACED) {
                    Print("ERROR: Buy order rejected: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
                    tradeTaken = false;
                    return;
                }

                // PHASE 2: Increment trade counter
                IncrementTradeCount();

                // PHASE 1 BUG FIX: Store position ID correctly (Bug #5)
                ulong dealTicket = trade.ResultDeal();
                if(dealTicket > 0 && HistoryDealSelect(dealTicket)) {
                    g_normalTradePositionId = HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
                    Print("Trade executed. Position ID: ", g_normalTradePositionId);
                }
                normalTradeTicket = trade.ResultOrder();

                // PHASE 3: Use enum (Issue #25)
                recoveryTradeDirection = TRADE_DIR_BUY;
            }
        }
    }

    lastCheckTime = currentTime;
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
    //+------------------------------------------------------------------+
    //| PHASE 1 BUG FIX: Release ATR indicator handle (Bug #12)          |
    //+------------------------------------------------------------------+
    if(g_atrHandle != INVALID_HANDLE) {
        IndicatorRelease(g_atrHandle);
        g_atrHandle = INVALID_HANDLE;
    }

    //+------------------------------------------------------------------+
    //| PHASE 8: Release Deadband indicator handles                        |
    //+------------------------------------------------------------------+
    DeinitDeadbandIndicators();

    //+------------------------------------------------------------------+
    //| PHASE 3: Save/Clear state based on shutdown reason (Issue #15)    |
    //+------------------------------------------------------------------+
    // Save state for restarts, recompiles, parameter changes
    // Clear state only if EA is explicitly removed from chart
    if(reason == REASON_REMOVE) {
        ClearGlobalVariables();
        Print("EA removed - cleared saved state");
    } else {
        SaveStateToGlobalVariables();
        Print("State saved to GlobalVariables for recovery");
    }

    // Output a more descriptive reason for deinitialization
    string reasonDesc;
    switch(reason) {
        case REASON_PROGRAM:
            reasonDesc = "Program called ExpertRemove()";
            break;
        case REASON_REMOVE:
            reasonDesc = "EA removed from chart";
            break;
        case REASON_RECOMPILE:
            reasonDesc = "EA recompiled";
            break;
        case REASON_CHARTCHANGE:
            reasonDesc = "Symbol or timeframe changed";
            break;
        case REASON_CHARTCLOSE:
            reasonDesc = "Chart closed";
            break;
        case REASON_PARAMETERS:
            reasonDesc = "Parameters changed";
            break;
        case REASON_ACCOUNT:
            reasonDesc = "Another account activated";
            break;
        case REASON_TEMPLATE:
            reasonDesc = "New template applied";
            break;
        case REASON_INITFAILED:
            reasonDesc = "OnInit() handler returned non-zero";
            break;
        case REASON_CLOSE:
            reasonDesc = "Terminal closed";
            break;
        default:
            reasonDesc = "Unknown reason";
            break;
    }
    Print("EA Deinitialized. Reason: ", reason, " (", reasonDesc, ")");
}

//+------------------------------------------------------------------+
//| OnTradeTransaction event handler                                 |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest     &request,
                        const MqlTradeResult      &result) {
    // Process deal additions for Recovery Mode OR Neck Breaker tracking
    // PHASE 6: NB needs to track trades even without RecoveryMode
    if(trans.type == TRADE_TRANSACTION_DEAL_ADD && (RecoveryMode || NeckBreakerMode == NB_MINI)) {
        // Select the deal from history
        if(HistoryDealSelect(trans.deal)) {
            // Check if this deal represents a closing (OUT) transaction
            if(HistoryDealGetInteger(trans.deal, DEAL_ENTRY) == DEAL_ENTRY_OUT) {
                // Get the position identifier of the deal—that remains the same as the entry order ticket.
                ulong posID = HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
                // Compare against our tracked order (position identifier)
                Print("PosID: ", posID);
                Print("Tracked Position ID: ", g_normalTradePositionId);

                // PHASE 1 BUG FIX: Compare Position ID, not Order Ticket (Bug #5)
                // Order tickets and Position IDs are different in MT5
                if(g_normalTradePositionId == 0 || posID != g_normalTradePositionId) {
                    return;   // This closing deal does not belong to our tracked trade.
                }
                // Retrieve the closing time and profit
                datetime closeTime = (datetime)HistoryDealGetInteger(trans.deal, DEAL_TIME);

                double profit = HistoryDealGetDouble(trans.deal, DEAL_PROFIT);

                PrintFormat("Tracked trade (Position ID: %I64u) closed at %s with profit %.2f. Current time: %s",
                            posID, TimeToString(closeTime, TIME_SECONDS), profit, TimeToString(TimeCurrent(), TIME_DATE | TIME_MINUTES | TIME_SECONDS));

                //+------------------------------------------------------------------+
                //| PHASE 6: Neck Breaker handles trade results when enabled          |
                //+------------------------------------------------------------------+
                if(NeckBreakerMode == NB_MINI) {
                    bool isWin = (profit >= 0);
                    HandleMiniNBResult(isWin, profit);

                    // Reset tracking variables
                    normalTradeTicket = 0;
                    g_normalTradePositionId = 0;

                    // NB does NOT trigger standard recovery mode
                    // (NB handles its own progression via stages)
                    return;
                }

                // Standard mode (NB disabled): use regular recovery logic
                if(profit < 0) {
                    Print("Recovery Mode: ", recoveryTradeDirection);

                    // Reset both tracking variables
                    normalTradeTicket = 0;
                    g_normalTradePositionId = 0;

                    searchRecoveryTrade = true;
                    return;
                }

                // Trade was profitable - reset tracking
                normalTradeTicket = 0;
                g_normalTradePositionId = 0;
            }
        } else {

            Print("HistoryDealSelect failed for deal: ", trans.deal, " Error: ", GetLastError());
        }
    }
}

//+------------------------------------------------------------------+
//| PHASE 5: Van Tharp SQN-Based Custom Optimization Criterion        |
//| Uses true R-Multiples, real SQN formula, Sortino, and Skewness   |
//| Detects and rejects Martingale-like strategies                    |
//+------------------------------------------------------------------+
double OnTester() {
    //--- Collect R-Multiples from trade history
    int trades = CollectRMultiplesFromHistory();

    //--- Retrieve MT5 statistics for secondary metrics
    double netProfit    = TesterStatistics(STAT_PROFIT);
    double ddPercent    = TesterStatistics(STAT_BALANCE_DDREL_PERCENT);
    double sharpe       = TesterStatistics(STAT_SHARPE_RATIO);
    double recovery     = TesterStatistics(STAT_RECOVERY_FACTOR);
    double profitFactor = TesterStatistics(STAT_PROFIT_FACTOR);
    double maxConsLoss  = TesterStatistics(STAT_MAX_CONLOSS_TRADES);

    //--- GATE 1: Minimum trade threshold (need statistical significance)
    if(trades < 10) {
        return -1000.0 + trades;  // Differentiate by trade count
    }

    //--- GATE 2: Must be profitable
    if(netProfit <= 0) {
        return -500.0;
    }

    //--- GATE 3: ONE-LEGGED STRESS TEST
    double largest_profit = TesterStatistics(STAT_MAX_PROFITTRADE);
    if(trades > 1 && (netProfit - largest_profit) <= 0) {
        return -200.0;  // Would be unprofitable without best trade
    }

    //--- GATE 4: Martingale Detection via Skewness
    double skewness = CalcSkewness();
    if(skewness < -1.0) {
        Print("REJECTED: Negative skewness (", DoubleToString(skewness, 2), ") - Martingale pattern");
        return -2000.0;
    }

    //--- Calculate Van Tharp metrics
    double expectancy = CalcExpectancy();
    double sqnStandard = CalcSQN_Standard();
    double sqnRobust = CalcSQN_Robust();
    double sortino = CalcSortinoRatio();
    double sleepRatio = CalcSleepRatio();

    //--- Validate metrics
    if(!MathIsValidNumber(sharpe))    sharpe = 0;
    if(!MathIsValidNumber(ddPercent)) ddPercent = 100;
    if(!MathIsValidNumber(recovery))  recovery = 0;
    if(!MathIsValidNumber(sortino))   sortino = 0;

    //--- GATE 5: Minimum SQN threshold (Van Tharp: < 1.6 is "poor")
    if(sqnRobust < 1.0) {
        return sqnRobust * 100;  // Low but not rejected
    }

    //--- Smooth Scoring using Logistic functions (0-1 range)
    // Each component normalized to 0-1 using sigmoid

    // SQN Score: midpoint 3.0 (Excellent), slope 0.8
    double sqnScore = LogisticScore(sqnRobust, 3.0, 0.8);

    // Sharpe Score: midpoint 1.5, slope 1.2
    double sharpeScore = LogisticScore(sharpe, 1.5, 1.2);

    // Sortino Score: midpoint 2.0, slope 1.0
    double sortinoScore = LogisticScore(sortino, 2.0, 1.0);

    // Drawdown Score: INVERTED (lower is better), midpoint 15%
    double ddScore = LogisticScore(-ddPercent, -15.0, 0.15);

    // Recovery Score: midpoint 1.5, slope 1.0
    double recoveryScore = LogisticScore(recovery, 1.5, 1.0);

    // Profit Factor Score: log-transformed, midpoint log(1.5)
    double pfLog = MathLog(MathMax(profitFactor, 0.5));
    double pfScore = LogisticScore(pfLog, MathLog(1.5), 3.0);

    // Expectancy Score: midpoint 0.5R, slope 2.0
    double expectancyScore = LogisticScore(expectancy, 0.5, 2.0);

    // Consecutive Loss Penalty: penalize > 5 consecutive losses
    double streakPenalty = LogisticScore(-maxConsLoss, -5.0, 0.3);

    //--- Weighted Composite Score
    // Weights sum to 1.0, emphasizing risk-adjusted metrics
    double fitness = 0.25 * sqnScore +        // Primary: Van Tharp SQN
                     0.15 * sharpeScore +      // Risk-adjusted return
                     0.15 * sortinoScore +     // Downside-focused
                     0.15 * ddScore +          // Drawdown control
                     0.10 * recoveryScore +    // Recovery ability
                     0.10 * pfScore +          // Profit factor
                     0.05 * expectancyScore +  // Average R
                     0.05 * streakPenalty;     // Loss streak

    //--- Log results for analysis
    string grade = GetSQNGrade(sqnRobust);
    PrintFormat("=== Van Tharp Analysis [%s] ===", grade);
    PrintFormat("Trades: %d | Expectancy: %.2fR | Skewness: %.2f", trades, expectancy, skewness);
    PrintFormat("SQN (Standard): %.2f | SQN (Robust): %.2f", sqnStandard, sqnRobust);
    PrintFormat("Sharpe: %.2f | Sortino: %.2f | Sleep Ratio: %.2f", sharpe, sortino, sleepRatio);
    PrintFormat("DD: %.1f%% | Recovery: %.2f | PF: %.2f", ddPercent, recovery, profitFactor);
    PrintFormat("Fitness Score: %.4f", fitness);

    //--- Scale for optimizer visibility (0-100 range)
    return fitness * 100;
}

// PHASE 4: Removed commented OnTester code (Issue #29)

//+------------------------------------------------------------------+
//| PHASE 6: Calculate lot size for Mini Neck Breaker                 |
//| Formula from Excel: Multiplier = R:R + 1                          |
//| This ensures proper risk/reward balance at each stage             |
//+------------------------------------------------------------------+
double CalculateMiniNBLot() {
    if(NeckBreakerMode != NB_MINI) {
        // Neck Breaker disabled, return 0 (caller should use standard sizing)
        return 0.0;
    }

    double lots = NB_Stage1_Lots;

    if(NB_CurrentStage == 2) {
        double multiplier;

        if(NB_UseAutoMultiplier) {
            // Auto-calculate: Multiplier = R:R + 1 (from Excel NB model)
            // At R:R=2.0 → Mult=3.0, At R:R=1.5 → Mult=2.5, At R:R=3.0 → Mult=4.0
            multiplier = RiskRewardRatio + 1.0;
            PrintFormat("NB_AUTO_MULT: R:R=%.2f → Multiplier=%.2f", RiskRewardRatio, multiplier);
        } else {
            // Use manual fixed multiplier
            multiplier = NB_ManualMultiplier;
        }

        lots = NB_Stage1_Lots * multiplier;
    }

    // Normalize to broker lot step
    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

    lots = MathFloor(lots / lotStep) * lotStep;
    lots = MathMax(minLot, MathMin(maxLot, lots));

    return lots;
}

//+------------------------------------------------------------------+
//| PHASE 6: Handle trade result for Mini Neck Breaker                |
//+------------------------------------------------------------------+
void HandleMiniNBResult(bool isWin, double profit) {
    if(NeckBreakerMode != NB_MINI) return;

    NB_AccumulatedProfit += profit;

    if(isWin) {
        NB_ConsecutiveWins++;

        if(NB_CurrentStage < 2) {
            // Advance to Stage 2
            NB_CurrentStage++;
            PrintFormat("NB_WIN_ADVANCE: Stage %d, Profit: %.2f", NB_CurrentStage, profit);
        } else {
            // Cycle complete (2 consecutive wins)
            NB_CyclesCompleted++;
            PrintFormat("NB_CYCLE_WIN: Cycle %d complete! Total Accumulated: %.2f",
                       NB_CyclesCompleted, NB_AccumulatedProfit);

            if(NB_CyclesCompleted >= NB_CyclesBeforeTakeProfit) {
                PrintFormat("NB_CYCLE_COMPLETE: Taking profit after %d cycles. Total: %.2f",
                           NB_CyclesCompleted, NB_AccumulatedProfit);
                NB_FullReset();
            } else {
                // Reset stage for next cycle but keep cycle count
                NB_CurrentStage = 1;
                NB_ConsecutiveWins = 0;
            }
        }
    } else {
        // Any loss = full reset
        PrintFormat("NB_RESET_LOSS at Stage %d, Loss: %.2f, Accumulated was: %.2f",
                   NB_CurrentStage, profit, NB_AccumulatedProfit);
        NB_FullReset();
    }

    // Persist state via GlobalVariables
    NB_SaveState();
}

//+------------------------------------------------------------------+
//| PHASE 6: Full reset of Mini Neck Breaker state                    |
//+------------------------------------------------------------------+
void NB_FullReset() {
    NB_CurrentStage = 1;
    NB_CyclesCompleted = 0;
    NB_ConsecutiveWins = 0;
    NB_AccumulatedProfit = 0.0;
    PrintFormat("NB_FULL_RESET: All state cleared");
}

//+------------------------------------------------------------------+
//| PHASE 6: Persist NB state via GlobalVariables                     |
//+------------------------------------------------------------------+
void NB_SaveState() {
    string prefix = "NB_" + _Symbol + "_";
    GlobalVariableSet(prefix + "Stage", NB_CurrentStage);
    GlobalVariableSet(prefix + "Cycles", NB_CyclesCompleted);
    GlobalVariableSet(prefix + "Wins", NB_ConsecutiveWins);
    GlobalVariableSet(prefix + "Profit", NB_AccumulatedProfit);
}

//+------------------------------------------------------------------+
//| PHASE 6: Load NB state from GlobalVariables on EA restart         |
//+------------------------------------------------------------------+
void NB_LoadState() {
    if(NeckBreakerMode != NB_MINI) return;

    string prefix = "NB_" + _Symbol + "_";

    if(GlobalVariableCheck(prefix + "Stage")) {
        NB_CurrentStage = (int)GlobalVariableGet(prefix + "Stage");
        NB_CyclesCompleted = (int)GlobalVariableGet(prefix + "Cycles");
        NB_ConsecutiveWins = (int)GlobalVariableGet(prefix + "Wins");
        NB_AccumulatedProfit = GlobalVariableGet(prefix + "Profit");

        PrintFormat("NB_STATE_LOADED: Stage=%d, Cycles=%d, Wins=%d, Profit=%.2f",
                   NB_CurrentStage, NB_CyclesCompleted, NB_ConsecutiveWins, NB_AccumulatedProfit);
    } else {
        // No saved state, start fresh
        NB_FullReset();
        PrintFormat("NB_STATE_INIT: Starting fresh (no saved state)");
    }
}

//+------------------------------------------------------------------+
//| PHASE 6: Get lot size with NB override                            |
//+------------------------------------------------------------------+
double GetPositionLots(double standardLots) {
    if(NeckBreakerMode == NB_MINI) {
        double nbLots = CalculateMiniNBLot();
        if(nbLots > 0) {
            PrintFormat("NB_LOT_SIZE: Using %.2f lots (Stage %d)", nbLots, NB_CurrentStage);
            return nbLots;
        }
    }
    return standardLots;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
string DealTypeDescription(const ENUM_DEAL_TYPE type) {
    switch(type) {
        case DEAL_TYPE_BUY:
            return ("Buy");
        case DEAL_TYPE_SELL:
            return ("Sell");
        case DEAL_TYPE_BALANCE:
            return ("Balance");
        case DEAL_TYPE_CREDIT:
            return ("Credit");
        case DEAL_TYPE_CHARGE:
            return ("Additional charge");
        case DEAL_TYPE_CORRECTION:
            return ("Correction");
        case DEAL_TYPE_BONUS:
            return ("Bonus");
        case DEAL_TYPE_COMMISSION:
            return ("Additional commission");
        case DEAL_TYPE_COMMISSION_DAILY:
            return ("Daily commission");
        case DEAL_TYPE_COMMISSION_MONTHLY:
            return ("Monthly commission");
        case DEAL_TYPE_COMMISSION_AGENT_DAILY:
            return ("Daily agent commission");
        case DEAL_TYPE_COMMISSION_AGENT_MONTHLY:
            return ("Monthly agent commission");
        case DEAL_TYPE_INTEREST:
            return ("Interest rate");
        case DEAL_TYPE_BUY_CANCELED:
            return ("Canceled buy deal");
        case DEAL_TYPE_SELL_CANCELED:
            return ("Canceled sell deal");
        case DEAL_DIVIDEND:
            return ("Dividend operations");
        case DEAL_DIVIDEND_FRANKED:
            return ("Franked (non-taxable) dividend operations");
        case DEAL_TAX:
            return ("Tax charges");
        default:
            return ("Unknown deal type: " + (string)type);
    }
}

// PHASE 4: Removed commented GetRetcodeID code (Issue #29)

//+------------------------------------------------------------------+
//| PHASE 7: Walk-Forward Optimization Functions                       |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Calculate Walk-Forward Efficiency                                  |
//| WFE = OutOfSampleReturn / InSampleReturn                          |
//| A WFE > 0.5 suggests robust parameters                             |
//+------------------------------------------------------------------+
double CalculateWFE() {
    if(!EnableWFO) return 0.0;
    if(WFO_InSampleProfit == 0.0) return 0.0;

    WFO_CurrentWFE = WFO_OutSampleProfit / WFO_InSampleProfit;
    PrintFormat("WFO_EFFICIENCY: In-Sample=%.2f, Out-Sample=%.2f, WFE=%.2f",
                WFO_InSampleProfit, WFO_OutSampleProfit, WFO_CurrentWFE);
    return WFO_CurrentWFE;
}

//+------------------------------------------------------------------+
//| Check if WFO parameters should be updated                          |
//| Called at start of each test week                                  |
//+------------------------------------------------------------------+
bool ShouldUpdateWFOParameters() {
    if(!EnableWFO) return false;

    // In a real implementation, this would check if we've completed
    // an optimization period and need to apply new parameters
    // For now, this is a placeholder for the WFO framework
    return false;
}

//+------------------------------------------------------------------+
//| Log WFO reason code                                                 |
//+------------------------------------------------------------------+
void LogWFOReasonCode(int code, string reason) {
    // WFO Reason Codes: 70-75
    // 70: WFO Optimization started
    // 71: WFO Test period started
    // 72: WFO Parameters updated
    // 73: WFO Low efficiency warning (WFE < MinWFE)
    // 74: WFO Parameters rejected
    // 75: WFO Cycle complete
    PrintFormat("WFO_CODE_%d: %s", code, reason);
}

//+------------------------------------------------------------------+
//| PHASE 8: Deadband Framework Functions                              |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Initialize Deadband indicators (call from OnInit)                  |
//+------------------------------------------------------------------+
bool InitDeadbandIndicators() {
    if(!EnableDeadband) return true;

    // Create M15 ATR handle for deadband calculations
    g_atrHandle_M15 = iATR(_Symbol, PERIOD_M15, 14);
    if(g_atrHandle_M15 == INVALID_HANDLE) {
        Print("ERROR: Failed to create M15 ATR handle for Deadband");
        return false;
    }

    // Create H1 ATR handle for mid-range deadband
    g_atrHandle_H1 = iATR(_Symbol, PERIOD_H1, 14);
    if(g_atrHandle_H1 == INVALID_HANDLE) {
        Print("ERROR: Failed to create H1 ATR handle for Deadband");
        return false;
    }

    Print("DEADBAND: Indicators initialized successfully");
    return true;
}

//+------------------------------------------------------------------+
//| Release Deadband indicators (call from OnDeinit)                   |
//+------------------------------------------------------------------+
void DeinitDeadbandIndicators() {
    if(g_atrHandle_M15 != INVALID_HANDLE) {
        IndicatorRelease(g_atrHandle_M15);
        g_atrHandle_M15 = INVALID_HANDLE;
    }
    if(g_atrHandle_H1 != INVALID_HANDLE) {
        IndicatorRelease(g_atrHandle_H1);
        g_atrHandle_H1 = INVALID_HANDLE;
    }
}

//+------------------------------------------------------------------+
//| Get M15 ATR value for deadband calculations                        |
//+------------------------------------------------------------------+
double GetATR_M15() {
    if(g_atrHandle_M15 == INVALID_HANDLE) return 0.0;

    double atrBuffer[1];
    if(CopyBuffer(g_atrHandle_M15, 0, 0, 1, atrBuffer) <= 0) {
        Print("ERROR: Failed to get M15 ATR for Deadband");
        return 0.0;
    }
    return atrBuffer[0];
}

//+------------------------------------------------------------------+
//| Get H1 ATR value for deadband calculations                         |
//+------------------------------------------------------------------+
double GetATR_H1() {
    if(g_atrHandle_H1 == INVALID_HANDLE) return 0.0;

    double atrBuffer[1];
    if(CopyBuffer(g_atrHandle_H1, 0, 0, 1, atrBuffer) <= 0) {
        Print("ERROR: Failed to get H1 ATR for Deadband");
        return 0.0;
    }
    return atrBuffer[0];
}

//+------------------------------------------------------------------+
//| Calculate VWAP proxy using M15 typical price                       |
//| Returns VWAP value for current session                             |
//+------------------------------------------------------------------+
double CalculateVWAP() {
    if(!EnableDeadband) return 0.0;

    double sumPV = 0.0;
    double sumV = 0.0;

    // Use M15 bars for VWAP calculation
    MqlRates rates[];
    int copied = CopyRates(_Symbol, PERIOD_M15, 0, VWAP_Lookback, rates);
    if(copied <= 0) {
        Print("ERROR: Failed to get M15 rates for VWAP calculation");
        return 0.0;
    }

    for(int i = 0; i < copied; i++) {
        double typicalPrice = (rates[i].high + rates[i].low + rates[i].close) / 3.0;
        double volume = (double)rates[i].tick_volume;
        if(volume <= 0) volume = 1.0;  // Fallback if tick volume not available

        sumPV += typicalPrice * volume;
        sumV += volume;
    }

    if(sumV <= 0) return 0.0;

    g_cachedVWAP = sumPV / sumV;
    return g_cachedVWAP;
}

//+------------------------------------------------------------------+
//| Get VWAP Deadband State                                            |
//| Returns DB_RED if price within VWAP ± k×ATR                        |
//| Returns DB_YELLOW if price in extended band                        |
//| Returns DB_GREEN otherwise                                         |
//+------------------------------------------------------------------+
ENUM_DEADBAND_STATE GetVWAPDeadbandState() {
    if(!EnableDeadband) return DB_GREEN;

    double vwap = CalculateVWAP();
    double atr = GetATR_M15();

    if(vwap <= 0 || atr <= 0) return DB_GREEN;

    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double innerBand = VWAP_K_Factor * atr;
    double outerBand = innerBand * VWAP_Extended_Mult;

    double upperInner = vwap + innerBand;
    double lowerInner = vwap - innerBand;
    double upperOuter = vwap + outerBand;
    double lowerOuter = vwap - outerBand;

    // Check if price is within inner band (RED zone)
    if(currentPrice >= lowerInner && currentPrice <= upperInner) {
        g_deadbandReasonCode = 10;  // VWAP_DEADBAND_RED
        return DB_RED;
    }

    // Check if price is within outer band (YELLOW zone)
    if(currentPrice >= lowerOuter && currentPrice <= upperOuter) {
        g_deadbandReasonCode = 11;  // VWAP_DEADBAND_YELLOW
        return DB_YELLOW;
    }

    return DB_GREEN;
}

//+------------------------------------------------------------------+
//| Get Mid-Range Deadband State                                       |
//| Returns DB_RED if price near range midpoint                        |
//+------------------------------------------------------------------+
ENUM_DEADBAND_STATE GetMidRangeDeadbandState() {
    if(!EnableDeadband) return DB_GREEN;

    // Get H1 high/low range
    double highestHigh = 0.0;
    double lowestLow = DBL_MAX;

    MqlRates rates[];
    int copied = CopyRates(_Symbol, PERIOD_H1, 0, MidRange_Lookback, rates);
    if(copied <= 0) return DB_GREEN;

    for(int i = 0; i < copied; i++) {
        if(rates[i].high > highestHigh) highestHigh = rates[i].high;
        if(rates[i].low < lowestLow) lowestLow = rates[i].low;
    }

    double midpoint = (highestHigh + lowestLow) / 2.0;
    double atr = GetATR_M15();
    if(atr <= 0) return DB_GREEN;

    double bandWidth = MidRange_K_Factor * atr;
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    // Check if price is within mid-range band
    if(currentPrice >= (midpoint - bandWidth) && currentPrice <= (midpoint + bandWidth)) {
        g_deadbandReasonCode = 12;  // MID_DEADBAND
        return DB_RED;
    }

    return DB_GREEN;
}

//+------------------------------------------------------------------+
//| Get Equilibrium Detection State                                    |
//| Returns DB_RED if high compression + overlap detected              |
//+------------------------------------------------------------------+
ENUM_DEADBAND_STATE GetEquilibriumState() {
    if(!EnableDeadband) return DB_GREEN;

    MqlRates rates[];
    int copied = CopyRates(_Symbol, PERIOD_M15, 0, Equilibrium_Lookback, rates);
    if(copied < Equilibrium_Lookback) return DB_GREEN;

    // Calculate compression ratio
    double highestHigh = 0.0;
    double lowestLow = DBL_MAX;
    double totalOverlap = 0.0;

    for(int i = 0; i < copied; i++) {
        if(rates[i].high > highestHigh) highestHigh = rates[i].high;
        if(rates[i].low < lowestLow) lowestLow = rates[i].low;

        // Calculate overlap with previous candle
        if(i > 0) {
            double overlapHigh = MathMin(rates[i].high, rates[i-1].high);
            double overlapLow = MathMax(rates[i].low, rates[i-1].low);
            double overlap = overlapHigh - overlapLow;
            double candleRange = rates[i].high - rates[i].low;
            if(candleRange > 0 && overlap > 0) {
                totalOverlap += overlap / candleRange;
            }
        }
    }

    double range = highestHigh - lowestLow;
    double atr = GetATR_M15();
    if(atr <= 0 || range <= 0) return DB_GREEN;

    double compressionRatio = range / atr;
    double avgOverlap = totalOverlap / (copied - 1);

    // Check if both thresholds are exceeded (compression zone)
    if(compressionRatio <= Equilibrium_Compression_Thresh && avgOverlap >= Equilibrium_Overlap_Thresh) {
        g_deadbandReasonCode = 13;  // EQUILIBRIUM_BLOCK
        return DB_RED;
    }

    return DB_GREEN;
}

//+------------------------------------------------------------------+
//| Check if current time is in rollover window                        |
//+------------------------------------------------------------------+
bool IsInRollover() {
    if(!EnableDeadband) return false;

    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    int currentHour = dt.hour;

    // Handle overnight rollover window
    if(RolloverStartHour <= RolloverEndHour) {
        return (currentHour >= RolloverStartHour && currentHour < RolloverEndHour);
    } else {
        // Window spans midnight
        return (currentHour >= RolloverStartHour || currentHour < RolloverEndHour);
    }
}

//+------------------------------------------------------------------+
//| Check if current session is allowed for trading                    |
//+------------------------------------------------------------------+
bool IsSessionAllowed() {
    if(!EnableDeadband) return true;

    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    int currentHour = dt.hour;

    // Define session hours (server time - adjust based on broker)
    // Asian: 00:00 - 08:00
    // London: 08:00 - 16:00
    // NY: 13:00 - 22:00

    bool inAsian = (currentHour >= 0 && currentHour < 8);
    bool inLondon = (currentHour >= 8 && currentHour < 16);
    bool inNY = (currentHour >= 13 && currentHour < 22);

    if(inAsian && AllowAsianSession) return true;
    if(inLondon && AllowLondonSession) return true;
    if(inNY && AllowNYSession) return true;

    // If outside all sessions
    if(!inAsian && !inLondon && !inNY) {
        // Default to allowing if any session is enabled
        return (AllowAsianSession || AllowLondonSession || AllowNYSession);
    }

    return false;
}

//+------------------------------------------------------------------+
//| Check for volatility shock                                         |
//| Returns true if last bar range > ShockMult × ATR                   |
//+------------------------------------------------------------------+
bool IsVolatilityShock() {
    if(!EnableDeadband) return false;

    MqlRates rates[];
    if(CopyRates(_Symbol, PERIOD_M15, 1, 1, rates) <= 0) return false;

    double barRange = rates[0].high - rates[0].low;
    double atr = GetATR_M15();

    if(atr <= 0) return false;

    return (barRange > ShockMult * atr);
}

//+------------------------------------------------------------------+
//| Get Combined Deadband State                                        |
//| Returns the most restrictive state from all deadband checks        |
//+------------------------------------------------------------------+
ENUM_DEADBAND_STATE GetDeadbandState() {
    if(!EnableDeadband) return DB_GREEN;

    // Individual states
    ENUM_DEADBAND_STATE vwapState = GetVWAPDeadbandState();
    ENUM_DEADBAND_STATE midState = GetMidRangeDeadbandState();
    ENUM_DEADBAND_STATE eqState = GetEquilibriumState();

    ENUM_DEADBAND_STATE rollState = DB_GREEN;
    if(IsInRollover()) {
        rollState = DB_RED;
        g_deadbandReasonCode = 14;  // ROLLOVER_BLOCK
    }

    ENUM_DEADBAND_STATE sessionState = DB_GREEN;
    if(!IsSessionAllowed()) {
        sessionState = DB_RED;
        g_deadbandReasonCode = 15;  // SESSION_BLOCK
    }

    ENUM_DEADBAND_STATE shockState = DB_GREEN;
    if(IsVolatilityShock()) {
        shockState = DB_RED;
        g_deadbandReasonCode = 21;  // SHOCK_BLOCK
    }

    // RED > YELLOW > GREEN (take worst state)
    ENUM_DEADBAND_STATE finalState = (ENUM_DEADBAND_STATE)MathMax((int)vwapState,
        MathMax((int)midState, MathMax((int)eqState,
            MathMax((int)rollState, MathMax((int)sessionState, (int)shockState)))));

    g_currentDeadbandState = finalState;
    return finalState;
}

//+------------------------------------------------------------------+
//| Get position size multiplier based on deadband state               |
//+------------------------------------------------------------------+
double GetDeadbandSizeMultiplier() {
    if(!EnableDeadband) return 1.0;

    ENUM_DEADBAND_STATE state = GetDeadbandState();
    switch(state) {
        case DB_GREEN:  return 1.0;   // Full size
        case DB_YELLOW: return 0.5;   // Half size
        case DB_RED:    return 0.0;   // Blocked
    }
    return 0.0;
}

//+------------------------------------------------------------------+
//| Check if trade is allowed by deadband framework                    |
//| Returns true if GREEN or YELLOW, false if RED                      |
//+------------------------------------------------------------------+
bool IsDeadbandTradeAllowed() {
    if(!EnableDeadband) return true;

    ENUM_DEADBAND_STATE state = GetDeadbandState();

    if(state == DB_RED) {
        LogDeadbandBlock();
        return false;
    }

    if(state == DB_YELLOW) {
        PrintFormat("DEADBAND_YELLOW: Trading with 50%% position size (Code: %d)", g_deadbandReasonCode);
    }

    return true;
}

//+------------------------------------------------------------------+
//| Log deadband block reason                                          |
//+------------------------------------------------------------------+
void LogDeadbandBlock() {
    string reason = "";
    switch(g_deadbandReasonCode) {
        case 10: reason = "VWAP_DEADBAND_RED - Price within VWAP band"; break;
        case 11: reason = "VWAP_DEADBAND_YELLOW - Price in extended band"; break;
        case 12: reason = "MID_DEADBAND - Price near range midpoint"; break;
        case 13: reason = "EQUILIBRIUM_BLOCK - High compression detected"; break;
        case 14: reason = "ROLLOVER_BLOCK - Within rollover window"; break;
        case 15: reason = "SESSION_BLOCK - Outside allowed sessions"; break;
        case 21: reason = "SHOCK_BLOCK - Bar range exceeds shock threshold"; break;
        default: reason = "UNKNOWN"; break;
    }
    PrintFormat("DEADBAND_BLOCKED: Code %d - %s", g_deadbandReasonCode, reason);
}
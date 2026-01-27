//+------------------------------------------------------------------+
//|                                                      Defines.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                              Constants, Enums, and Definitions   |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef DEFINES_MQH
#define DEFINES_MQH

//+------------------------------------------------------------------+
//| Trade Signal Enumeration                                          |
//+------------------------------------------------------------------+
enum ENUM_SIGNAL
{
   SIGNAL_NONE  = 0,    // No signal
   SIGNAL_BUY   = 1,    // Buy signal
   SIGNAL_SELL  = -1    // Sell signal
};

//+------------------------------------------------------------------+
//| Trade Reason Enumeration (for logging)                           |
//+------------------------------------------------------------------+
enum ENUM_TRADE_REASON
{
   REASON_NONE           = 0,   // No reason
   REASON_SIGNAL_LONG    = 1,   // Mean reversion long signal
   REASON_SIGNAL_SHORT   = 2,   // Mean reversion short signal
   REASON_SL_HIT         = 3,   // Stop loss hit
   REASON_TP_HIT         = 4,   // Take profit hit
   REASON_FRIDAY_CLOSE   = 5,   // Friday close
   REASON_DRIFT_STOP     = 6,   // Drift detected - stopped
   REASON_REGIME_FILTER  = 7,   // Regime filter blocked
   REASON_MANUAL_CLOSE   = 8    // Manual close
};

//+------------------------------------------------------------------+
//| Regime State Enumeration                                          |
//+------------------------------------------------------------------+
enum ENUM_REGIME
{
   REGIME_UNKNOWN    = 0,   // Unknown/initializing
   REGIME_RANGING    = 1,   // Ranging market (good for mean reversion)
   REGIME_TRENDING   = 2,   // Trending market (avoid trading)
   REGIME_VOLATILE   = 3,   // High volatility (avoid trading)
   REGIME_QUIET      = 4    // Low volatility (avoid trading)
};

//+------------------------------------------------------------------+
//| Drift Detection State                                             |
//+------------------------------------------------------------------+
enum ENUM_DRIFT_STATE
{
   DRIFT_NONE        = 0,   // No drift detected
   DRIFT_WARNING     = 1,   // Warning level
   DRIFT_CRITICAL    = 2,   // Critical - stop trading
   DRIFT_RECOVERED   = 3    // Recovered from drift
};

//+------------------------------------------------------------------+
//| EA State Enumeration                                              |
//+------------------------------------------------------------------+
enum ENUM_EA_STATE
{
   EA_STATE_INIT         = 0,   // Initializing
   EA_STATE_RUNNING      = 1,   // Running normally
   EA_STATE_PAUSED       = 2,   // Paused (regime filter)
   EA_STATE_DRIFT_STOP   = 3,   // Stopped due to drift
   EA_STATE_ERROR        = 4,   // Error state
   EA_STATE_SHUTDOWN     = 5    // Shutting down
};

//+------------------------------------------------------------------+
//| Constants - Risk Management                                       |
//+------------------------------------------------------------------+
#define MIN_RISK_REWARD_RATIO    1.5      // Minimum RR ratio
#define MAX_RISK_PERCENT         5.0      // Maximum risk per trade
#define MIN_RISK_PERCENT         0.1      // Minimum risk per trade
#define MAX_SPREAD_MULTIPLIER    3.0      // Max spread vs average
#define MIN_STOP_LOSS_POINTS     10       // Minimum SL in points

//+------------------------------------------------------------------+
//| Constants - Drift Detection                                       |
//+------------------------------------------------------------------+
#define DRIFT_DD_MULTIPLIER      1.5      // DD trigger = optDD * this
#define DRIFT_WINRATE_THRESHOLD  0.8      // WR trigger = optWR * this
#define DRIFT_PF_THRESHOLD       1.0      // Rolling PF threshold
#define DRIFT_ROLLING_TRADES     15       // Rolling window size

//+------------------------------------------------------------------+
//| Constants - Regime Filter                                         |
//+------------------------------------------------------------------+
#define REGIME_ADX_THRESHOLD     25       // ADX threshold for trending
#define REGIME_ATR_HIGH_MULT     1.5      // High volatility multiplier
#define REGIME_ATR_LOW_MULT      0.5      // Low volatility multiplier
#define REGIME_ATR_BASELINE_PERIOD 100    // ATR baseline period

//+------------------------------------------------------------------+
//| Constants - Session Times (GMT)                                   |
//+------------------------------------------------------------------+
#define LONDON_START_HOUR        8        // London session start
#define LONDON_END_HOUR          16       // London session end
#define NEWYORK_START_HOUR       13       // New York session start
#define NEWYORK_END_HOUR         21       // New York session end
#define FRIDAY_CLOSE_HOUR        20       // Friday close hour

//+------------------------------------------------------------------+
//| Constants - File Names                                            |
//+------------------------------------------------------------------+
#define PARAMS_FILE_PREFIX       "MeanRevEA_Params_"
#define METRICS_FILE_PREFIX      "MeanRevEA_Metrics_"
#define LOG_FILE_PREFIX          "MeanRevEA_Log_"

//+------------------------------------------------------------------+
//| Magic Number Base (add symbol hash for multi-symbol)              |
//+------------------------------------------------------------------+
#define MAGIC_NUMBER_BASE        123456

//+------------------------------------------------------------------+
//| Helper Macros                                                     |
//+------------------------------------------------------------------+
#define NORMALIZE_PRICE(price, digits) NormalizeDouble(price, digits)
#define NORMALIZE_LOT(lot, step)       MathFloor(lot / step) * step
#define POINTS_TO_PRICE(points, point) (points * point)
#define PRICE_TO_POINTS(price, point)  (price / point)

//+------------------------------------------------------------------+
//| Logging Macros                                                    |
//+------------------------------------------------------------------+
#define LOG_INFO(msg)    PrintFormat("[INFO] %s: %s", __FUNCTION__, msg)
#define LOG_WARN(msg)    PrintFormat("[WARN] %s: %s", __FUNCTION__, msg)
#define LOG_ERROR(msg)   PrintFormat("[ERROR] %s: %s", __FUNCTION__, msg)
#define LOG_DEBUG(msg)   if(InpDebugMode) PrintFormat("[DEBUG] %s: %s", __FUNCTION__, msg)

//+------------------------------------------------------------------+
//| Trade Result Structure                                            |
//+------------------------------------------------------------------+
struct STradeResult
{
   bool     success;        // Trade executed successfully
   ulong    ticket;         // Position ticket
   double   openPrice;      // Entry price
   double   stopLoss;       // Stop loss price
   double   takeProfit;     // Take profit price
   double   lots;           // Volume traded
   int      errorCode;      // Error code if failed
   string   errorDesc;      // Error description

   void Reset()
   {
      success = false;
      ticket = 0;
      openPrice = 0;
      stopLoss = 0;
      takeProfit = 0;
      lots = 0;
      errorCode = 0;
      errorDesc = "";
   }
};

//+------------------------------------------------------------------+
//| Signal Data Structure                                             |
//+------------------------------------------------------------------+
struct SSignalData
{
   ENUM_SIGNAL  signal;        // Signal type
   double       entryPrice;    // Suggested entry price
   double       stopLoss;      // Calculated stop loss
   double       takeProfit;    // Calculated take profit
   double       riskReward;    // Actual RR ratio
   double       bbValue;       // BB value at signal
   double       rsiValue;      // RSI value at signal
   double       adxValue;      // ADX value at signal
   double       atrValue;      // ATR value for sizing
   datetime     signalTime;    // Signal generation time

   void Reset()
   {
      signal = SIGNAL_NONE;
      entryPrice = 0;
      stopLoss = 0;
      takeProfit = 0;
      riskReward = 0;
      bbValue = 0;
      rsiValue = 0;
      adxValue = 0;
      atrValue = 0;
      signalTime = 0;
   }
};

//+------------------------------------------------------------------+
//| Rolling Trade Statistics Structure                                |
//+------------------------------------------------------------------+
struct SRollingStats
{
   int      totalTrades;      // Total trades in window
   int      winningTrades;    // Winning trades
   int      losingTrades;     // Losing trades
   double   grossProfit;      // Total profit from winners
   double   grossLoss;        // Total loss from losers
   double   winRate;          // Win rate percentage
   double   profitFactor;     // Profit factor
   double   avgWin;           // Average win
   double   avgLoss;          // Average loss
   double   expectancy;       // Expected value per trade

   void Reset()
   {
      totalTrades = 0;
      winningTrades = 0;
      losingTrades = 0;
      grossProfit = 0;
      grossLoss = 0;
      winRate = 0;
      profitFactor = 0;
      avgWin = 0;
      avgLoss = 0;
      expectancy = 0;
   }

   void Calculate()
   {
      totalTrades = winningTrades + losingTrades;
      if(totalTrades > 0)
         winRate = (double)winningTrades / totalTrades * 100.0;
      if(grossLoss != 0)
         profitFactor = MathAbs(grossProfit / grossLoss);
      if(winningTrades > 0)
         avgWin = grossProfit / winningTrades;
      if(losingTrades > 0)
         avgLoss = MathAbs(grossLoss / losingTrades);
      if(totalTrades > 0)
         expectancy = (grossProfit + grossLoss) / totalTrades;
   }
};

//+------------------------------------------------------------------+
//| Optimization Baseline Metrics Structure                           |
//+------------------------------------------------------------------+
struct SBaselineMetrics
{
   double   maxDrawdown;      // Maximum drawdown from optimization
   double   winRate;          // Win rate from optimization
   double   profitFactor;     // Profit factor from optimization
   double   avgTradesPerWeek; // Average trades per week
   double   sharpeRatio;      // Sharpe ratio
   datetime optimizationDate; // When optimization was run
   string   paramsHash;       // Hash of optimized parameters

   void Reset()
   {
      maxDrawdown = 0;
      winRate = 0;
      profitFactor = 0;
      avgTradesPerWeek = 0;
      sharpeRatio = 0;
      optimizationDate = 0;
      paramsHash = "";
   }
};

#endif // DEFINES_MQH

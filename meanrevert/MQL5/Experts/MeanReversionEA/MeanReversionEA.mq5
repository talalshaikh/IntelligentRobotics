//+------------------------------------------------------------------+
//|                                              MeanReversionEA.mq5 |
//|                                        Mean Reversion EA v1.0    |
//|           Automated Forex Trading - BB/RSI Mean Reversion        |
//+------------------------------------------------------------------+
#property copyright   "MeanReversionEA"
#property link        ""
#property version     "1.00"
#property description "Mean Reversion Strategy for Forex Majors"
#property description "Timeframe: H1 | Pairs: EUR/USD, GBP/USD, USD/JPY, USD/CHF"
#property description "Features: Regime Filter, Drift Detection, Session Filter"

//+------------------------------------------------------------------+
//| Include Files                                                     |
//+------------------------------------------------------------------+
#include <MeanReversionEA/Defines.mqh>
#include <MeanReversionEA/InputParameters.mqh>
#include <MeanReversionEA/Utilities.mqh>
#include <MeanReversionEA/IndicatorManager.mqh>
#include <MeanReversionEA/SignalGenerator.mqh>
#include <MeanReversionEA/RiskManager.mqh>
#include <MeanReversionEA/TradeManager.mqh>
#include <MeanReversionEA/SessionFilter.mqh>
#include <MeanReversionEA/RegimeFilter.mqh>
#include <MeanReversionEA/DriftDetector.mqh>
#include <MeanReversionEA/ParameterLoader.mqh>
#include <MeanReversionEA/RegimeLogger.mqh>

//+------------------------------------------------------------------+
//| Global Objects                                                    |
//+------------------------------------------------------------------+
CUtilities         g_utils;
CIndicatorManager  g_indicators;
CSignalGenerator   g_signals;
CRiskManager       g_risk;
CTradeManager      g_trade;
CSessionFilter     g_session;
CRegimeFilter      g_regime;
CDriftDetector     g_drift;
CParameterLoader   g_paramLoader;
CRegimeLogger      g_regimeLogger;

//+------------------------------------------------------------------+
//| Global Variables                                                  |
//+------------------------------------------------------------------+
ENUM_EA_STATE      g_eaState = EA_STATE_INIT;
string             g_symbol;
ENUM_TIMEFRAMES    g_timeframe;
int                g_lastPositionCount = 0;

//+------------------------------------------------------------------+
//| Expert Initialization Function                                    |
//+------------------------------------------------------------------+
int OnInit()
{
   // Store symbol and timeframe
   g_symbol = Symbol();
   g_timeframe = Period();

   Print("========================================");
   PrintFormat("Mean Reversion EA v1.00 Starting...");
   PrintFormat("Symbol: %s, Timeframe: %s", g_symbol, EnumToString(g_timeframe));
   Print("========================================");

   //--- Validate input parameters
   if(!ValidateInputParameters())
   {
      Print("[ERROR] Invalid input parameters. EA cannot start.");
      g_eaState = EA_STATE_ERROR;
      return INIT_PARAMETERS_INCORRECT;
   }

   //--- Validate timeframe (H1 recommended)
   if(g_timeframe != PERIOD_H1)
   {
      PrintFormat("[WARN] Recommended timeframe is H1. Current: %s",
                  EnumToString(g_timeframe));
   }

   //--- Initialize Utilities
   if(!g_utils.Initialize(g_symbol, g_timeframe))
   {
      Print("[ERROR] Failed to initialize utilities");
      g_eaState = EA_STATE_ERROR;
      return INIT_FAILED;
   }

   //--- Initialize Indicator Manager
   if(!g_indicators.Initialize(g_symbol, g_timeframe))
   {
      Print("[ERROR] Failed to initialize indicators");
      g_eaState = EA_STATE_ERROR;
      return INIT_FAILED;
   }

   //--- Initialize Signal Generator
   if(!g_signals.Initialize(g_symbol, g_timeframe, GetPointer(g_indicators)))
   {
      Print("[ERROR] Failed to initialize signal generator");
      g_eaState = EA_STATE_ERROR;
      return INIT_FAILED;
   }

   //--- Initialize Risk Manager
   if(!g_risk.Initialize(g_symbol))
   {
      Print("[ERROR] Failed to initialize risk manager");
      g_eaState = EA_STATE_ERROR;
      return INIT_FAILED;
   }

   //--- Initialize Trade Manager
   if(!g_trade.Initialize(g_symbol))
   {
      Print("[ERROR] Failed to initialize trade manager");
      g_eaState = EA_STATE_ERROR;
      return INIT_FAILED;
   }

   //--- Initialize Regime Filter
   if(!g_regime.Initialize(g_symbol, g_timeframe, GetPointer(g_indicators)))
   {
      Print("[ERROR] Failed to initialize regime filter");
      g_eaState = EA_STATE_ERROR;
      return INIT_FAILED;
   }

   //--- Initialize Drift Detector
   if(!g_drift.Initialize())
   {
      Print("[ERROR] Failed to initialize drift detector");
      g_eaState = EA_STATE_ERROR;
      return INIT_FAILED;
   }

   //--- Initialize Parameter Loader
   if(!g_paramLoader.Initialize(g_symbol))
   {
      Print("[WARN] Parameter loader initialization failed (non-critical)");
   }

   //--- Try to load external parameters
   if(g_paramLoader.LoadParameters())
   {
      Print("[INFO] External parameters loaded successfully");
   }
   else
   {
      Print("[INFO] Using input parameters (no external file found)");
   }

   //--- Try to load baseline metrics
   if(g_paramLoader.LoadMetrics())
   {
      SBaselineMetrics metrics = g_paramLoader.GetLoadedMetrics();
      g_drift.SetBaseline(metrics.maxDrawdown, metrics.winRate, metrics.profitFactor);
   }

   //--- Initialize Regime Logger (for walk-forward analysis)
   if(!g_regimeLogger.Initialize(g_symbol, g_timeframe))
   {
      Print("[WARN] Regime logger initialization failed (non-critical)");
   }
   else
   {
      Print("[INFO] Regime logger enabled - data will be saved for walk-forward analysis");
   }

   //--- Print parameters summary
   PrintParameters();

   //--- Set EA state to running
   g_eaState = EA_STATE_RUNNING;

   Print("========================================");
   Print("Mean Reversion EA Initialized Successfully!");
   Print("========================================");

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert Deinitialization Function                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Print("========================================");
   PrintFormat("Mean Reversion EA Stopping...");
   PrintFormat("Reason: %s", g_utils.GetDeinitReasonString(reason));
   Print("========================================");

   //--- Release indicator handles
   g_indicators.Release();

   //--- Print final statistics
   PrintFinalStats();

   g_eaState = EA_STATE_SHUTDOWN;
}

//+------------------------------------------------------------------+
//| Expert Tick Function                                              |
//+------------------------------------------------------------------+
void OnTick()
{
   //--- Check EA state
   if(g_eaState == EA_STATE_ERROR || g_eaState == EA_STATE_SHUTDOWN)
      return;

   //--- Check for drift (circuit breaker)
   if(g_drift.IsDriftDetected())
   {
      if(g_eaState != EA_STATE_DRIFT_STOP)
      {
         g_eaState = EA_STATE_DRIFT_STOP;
         PrintFormat("[ALERT] Trading stopped due to drift: %s",
                     g_drift.GetDriftReason());
      }
      return;
   }

   //--- Check for Friday close
   if(g_session.IsFridayCloseTime())
   {
      HandleFridayClose();
      return;
   }

   //--- Only process on new bar
   if(!g_utils.IsNewBar())
      return;

   //--- Update daily reset (for risk manager)
   g_risk.CheckDayReset();

   //--- Main trading logic
   ProcessTradingLogic();
}

//+------------------------------------------------------------------+
//| Trade Event Handler                                               |
//+------------------------------------------------------------------+
void OnTrade()
{
   //--- Check for closed positions
   int currentPositions = g_risk.CountSymbolPositions();

   if(currentPositions < g_lastPositionCount)
   {
      // A position was closed - record for drift detection
      ProcessClosedTrades();
   }

   g_lastPositionCount = currentPositions;
}

//+------------------------------------------------------------------+
//| Main Trading Logic                                                |
//+------------------------------------------------------------------+
void ProcessTradingLogic()
{
   //--- Update indicators
   if(!g_indicators.UpdateValues())
   {
      Print("[ERROR] Failed to update indicator values");
      return;
   }

   //--- Record regime data for walk-forward analysis
   double adx = g_indicators.ADX(1);
   double atr = g_indicators.ATR(1);
   double atrBaseline = g_indicators.ATRBaseline(1);
   g_regimeLogger.RecordBar(adx, atr, atrBaseline);

   //--- Check if period should end (weekly)
   if(g_regimeLogger.ShouldEndPeriod())
   {
      g_regimeLogger.EndPeriod();
      if(InpDebugMode)
         g_regimeLogger.PrintSummary();
   }

   //--- Check session filter
   if(!g_session.IsWithinTradingHours())
   {
      if(InpDebugMode)
         PrintFormat("[DEBUG] Outside trading hours: %s", g_session.GetSessionName());
      return;
   }

   //--- Check regime filter
   if(!g_regime.IsRegimeSuitable())
   {
      if(InpDebugMode)
         PrintFormat("[DEBUG] Regime not suitable: %s", g_regime.GetBlockReason());
      g_eaState = EA_STATE_PAUSED;
      return;
   }
   else
   {
      if(g_eaState == EA_STATE_PAUSED)
         g_eaState = EA_STATE_RUNNING;
   }

   //--- Check spread filter
   if(!g_utils.IsSpreadAcceptable())
   {
      if(InpDebugMode)
         PrintFormat("[DEBUG] Spread too high: %.0f > %.0f",
                     g_utils.GetSpreadPoints(), InpMaxSpreadPoints);
      return;
   }

   //--- Check if can open new positions
   if(!g_risk.CanOpenPosition())
   {
      if(InpDebugMode)
         Print("[DEBUG] Cannot open position (max reached or daily loss)");
      return;
   }

   //--- Debug: Log indicator values before signal check
   if(InpDebugMode)
   {
      double close = g_indicators.GetClose(1);
      double bbUpper = g_indicators.BBUpper(1);
      double bbLower = g_indicators.BBLower(1);
      double rsi = g_indicators.RSI(1);
      double adx = g_indicators.ADX(1);
      PrintFormat("[DEBUG] Checking signals - Close=%.5f, BBUpper=%.5f, BBLower=%.5f, RSI=%.2f, ADX=%.2f",
                  close, bbUpper, bbLower, rsi, adx);
   }

   //--- Check for entry signal
   ENUM_SIGNAL signal = g_signals.CheckSignal(1);  // Check previous closed bar

   if(signal == SIGNAL_NONE)
   {
      if(InpDebugMode)
         Print("[DEBUG] No signal generated");
      return;
   }

   //--- Get signal data
   SSignalData signalData = g_signals.GetLastSignal();

   //--- Validate risk:reward ratio
   if(!g_signals.ValidateRiskReward())
   {
      g_utils.LogSignalSkipped(signal, "RR ratio below minimum");
      return;
   }

   //--- Check if already have position in this direction
   if(g_risk.HasPositionInDirection(signal))
   {
      g_utils.LogSignalSkipped(signal, "Already have position in this direction");
      return;
   }

   //--- Calculate lot size
   double slDistancePoints = g_signals.GetSLDistancePoints();
   double lots = g_risk.CalculateLotSize(slDistancePoints);

   if(lots <= 0)
   {
      Print("[ERROR] Invalid lot size calculated");
      return;
   }

   //--- Check margin
   if(!g_risk.HasSufficientMargin(lots))
   {
      g_utils.LogSignalSkipped(signal, "Insufficient margin");
      return;
   }

   //--- Execute trade
   bool success = g_trade.OpenPosition(signal, lots,
                                       signalData.stopLoss, signalData.takeProfit);

   if(success)
   {
      STradeResult result = g_trade.GetLastResult();
      g_utils.LogTradeEntry(signal, result.openPrice, result.stopLoss,
                            result.takeProfit, result.lots);

      PrintFormat("[TRADE] %s opened: Ticket=%d, Price=%.5f, SL=%.5f, TP=%.5f, RR=%.2f",
                  (signal == SIGNAL_BUY) ? "BUY" : "SELL",
                  result.ticket, result.openPrice,
                  result.stopLoss, result.takeProfit, signalData.riskReward);
   }
   else
   {
      STradeResult result = g_trade.GetLastResult();
      PrintFormat("[ERROR] Trade failed: %s", result.errorDesc);
   }
}

//+------------------------------------------------------------------+
//| Process Closed Trades for Drift Detection                         |
//+------------------------------------------------------------------+
void ProcessClosedTrades()
{
   //--- Get last deal from history
   HistorySelect(TimeCurrent() - 86400, TimeCurrent());  // Last 24 hours

   int totalDeals = HistoryDealsTotal();
   if(totalDeals == 0) return;

   //--- Find our most recent closed deal
   for(int i = totalDeals - 1; i >= 0; i--)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0) continue;

      // Check if it's our EA's deal
      if(HistoryDealGetInteger(ticket, DEAL_MAGIC) != InpMagicNumber)
         continue;

      // Check if it's an exit deal
      ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(ticket, DEAL_ENTRY);
      if(entry != DEAL_ENTRY_OUT)
         continue;

      // Get profit
      double profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
      profit += HistoryDealGetDouble(ticket, DEAL_SWAP);
      profit += HistoryDealGetDouble(ticket, DEAL_COMMISSION);

      // Record trade for drift detection
      g_drift.RecordTrade(ticket, profit);

      // Log
      g_utils.LogTradeExit(ticket, profit,
                           (profit > 0) ? REASON_TP_HIT : REASON_SL_HIT);

      PrintFormat("[CLOSED] Ticket=%d, Profit=%.2f", ticket, profit);

      break;  // Only process the most recent
   }
}

//+------------------------------------------------------------------+
//| Handle Friday Close                                               |
//+------------------------------------------------------------------+
void HandleFridayClose()
{
   int closedCount = g_trade.CloseAllPositions();

   if(closedCount > 0)
   {
      PrintFormat("[INFO] Friday close: Closed %d positions", closedCount);
   }
}

//+------------------------------------------------------------------+
//| Print Final Statistics                                            |
//+------------------------------------------------------------------+
void PrintFinalStats()
{
   Print("=== Final Statistics ===");

   // Rolling stats
   SRollingStats stats = g_drift.GetRollingStats();
   PrintFormat("Total Trades: %d", stats.totalTrades);
   PrintFormat("Win Rate: %.2f%%", stats.winRate);
   PrintFormat("Profit Factor: %.2f", stats.profitFactor);
   PrintFormat("Max DD This Week: %.2f%%", g_drift.GetMaxDrawdownThisWeek());

   // Risk manager info
   PrintFormat("Daily P&L: %.2f", g_risk.GetDailyPnL());
   PrintFormat("Open Positions: %d", g_risk.CountTotalPositions());

   // Print final regime summary for walk-forward analysis
   Print("");
   g_regimeLogger.PrintSummary();
}

//+------------------------------------------------------------------+
//| Timer Function (Optional - for dashboard updates)                 |
//+------------------------------------------------------------------+
void OnTimer()
{
   // Update dashboard if enabled
   if(InpShowDashboard)
   {
      UpdateDashboard();
   }
}

//+------------------------------------------------------------------+
//| Update On-Chart Dashboard                                         |
//+------------------------------------------------------------------+
void UpdateDashboard()
{
   if(!InpShowDashboard) return;

   string dashboardName = "MeanRevEA_Dashboard";

   // Create/Update comment
   string info = "";

   info += "=== Mean Reversion EA ===\n";
   info += StringFormat("State: %s\n", GetEAStateString());
   info += StringFormat("Session: %s\n", g_session.GetSessionName());
   info += StringFormat("Regime: %s\n", g_regime.GetRegimeName());
   info += StringFormat("Spread: %.0f pts\n", g_utils.GetSpreadPoints());
   info += "\n";

   info += "--- Performance ---\n";
   SRollingStats stats = g_drift.GetRollingStats();
   info += StringFormat("Trades: %d\n", stats.totalTrades);
   info += StringFormat("Win Rate: %.1f%%\n", stats.winRate);
   info += StringFormat("PF: %.2f\n", stats.profitFactor);
   info += StringFormat("Daily P&L: %.2f\n", g_risk.GetDailyPnL());
   info += "\n";

   info += "--- Positions ---\n";
   info += StringFormat("Open: %d / %d\n",
                        g_risk.CountSymbolPositions(), InpMaxPosPerSymbol);
   info += StringFormat("Floating: %.2f\n", g_risk.GetFloatingPnL());
   info += "\n";

   info += "--- Drift Status ---\n";
   info += StringFormat("%s\n", g_drift.GetDriftStatusString());
   info += StringFormat("DD: %.2f%%\n", g_drift.GetCurrentDrawdown());
   info += "\n";

   info += "--- Regime Analysis ---\n";
   SRegimeStats regimeStats = g_regimeLogger.GetPeriodStats();
   info += StringFormat("Score: %.1f/100\n", g_regimeLogger.GetRegimeScore());
   info += StringFormat("Dominant: %s\n", regimeStats.dominantRegime);
   info += StringFormat("Bars: %d\n", regimeStats.totalBars);

   Comment(info);
}

//+------------------------------------------------------------------+
//| Get EA State String                                               |
//+------------------------------------------------------------------+
string GetEAStateString()
{
   switch(g_eaState)
   {
      case EA_STATE_INIT:       return "Initializing";
      case EA_STATE_RUNNING:    return "Running";
      case EA_STATE_PAUSED:     return "Paused (Regime)";
      case EA_STATE_DRIFT_STOP: return "STOPPED (Drift)";
      case EA_STATE_ERROR:      return "ERROR";
      case EA_STATE_SHUTDOWN:   return "Shutdown";
      default:                  return "Unknown";
   }
}

//+------------------------------------------------------------------+
//| ChartEvent Handler (For GUI interaction if needed)                |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam,
                  const double &dparam, const string &sparam)
{
   // Handle chart events if dashboard buttons are added
}

//+------------------------------------------------------------------+
//| Tester Function (For Strategy Tester Optimization)                |
//+------------------------------------------------------------------+
double OnTester()
{
   // Custom optimization criterion
   // Score = NetProfit * R^2 * (1 / MaxDD)

   double profit = TesterStatistics(STAT_PROFIT);
   double maxDD = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   double trades = TesterStatistics(STAT_TRADES);
   double profitFactor = TesterStatistics(STAT_PROFIT_FACTOR);

   // Get R-squared (equity curve linearity)
   // Note: Not directly available, use profit factor as proxy
   double rSquaredProxy = MathMin(profitFactor / 2.0, 1.0);

   // Minimum trade requirement
   if(trades < 20) return 0;

   // Calculate score
   double ddFactor = (maxDD > 0) ? (1.0 / maxDD) : 0;
   double score = profit * rSquaredProxy * ddFactor;

   return score;
}

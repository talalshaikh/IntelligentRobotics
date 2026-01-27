//+------------------------------------------------------------------+
//|                                              InputParameters.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                                    All Configurable Input Params |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef INPUT_PARAMETERS_MQH
#define INPUT_PARAMETERS_MQH

//+------------------------------------------------------------------+
//| Strategy Parameters                                               |
//+------------------------------------------------------------------+
input group "=== Strategy Settings ==="
input int      InpBBPeriod        = 20;           // Bollinger Bands Period
input double   InpBBDeviation     = 2.0;          // Bollinger Bands Deviation (2.0 = extreme entries)
input int      InpRSIPeriod       = 14;           // RSI Period
input int      InpRSIOversold     = 30;           // RSI Oversold Level (Buy)
input int      InpRSIOverbought   = 70;           // RSI Overbought Level (Sell)
input int      InpADXPeriod       = 14;           // ADX Period
input int      InpADXThreshold    = 30;           // ADX Trend Threshold (30 = allow some trend)
input int      InpEMAPeriod       = 200;          // EMA Period (Trend Filter)

//+------------------------------------------------------------------+
//| Risk Management Parameters                                        |
//+------------------------------------------------------------------+
input group "=== Risk Management ==="
input double   InpRiskPercent     = 1.0;          // Risk % per Trade (1-5)
input double   InpRiskRewardRatio = 2.0;          // Risk:Reward Ratio (min 1.5)
input int      InpATRPeriod       = 14;           // ATR Period for SL/TP
input double   InpATRMultiplier   = 2.0;          // ATR Multiplier for Stop Loss (wider stops)
input int      InpMaxPositions    = 4;            // Max Open Positions (All Symbols)
input int      InpMaxPosPerSymbol = 1;            // Max Positions per Symbol
input double   InpMaxDailyLossPct = 3.0;          // Max Daily Loss % (Circuit Breaker)
input double   InpMaxSpreadPoints = 20;           // Max Spread (Points)

//+------------------------------------------------------------------+
//| Session Filter Parameters                                         |
//+------------------------------------------------------------------+
input group "=== Session Filter ==="
input bool     InpUseLondonSession   = true;      // Trade London Session
input bool     InpUseNewYorkSession  = true;      // Trade New York Session
input int      InpLondonStartHour    = 6;         // London Start Hour (GMT) - extended
input int      InpLondonEndHour      = 18;        // London End Hour (GMT) - extended
input int      InpNewYorkStartHour   = 11;        // New York Start Hour (GMT) - extended
input int      InpNewYorkEndHour     = 23;        // New York End Hour (GMT) - extended
input int      InpGMTOffset          = 0;         // Broker GMT Offset

//+------------------------------------------------------------------+
//| Trade Management Parameters                                       |
//+------------------------------------------------------------------+
input group "=== Trade Settings ==="
input ulong    InpMagicNumber     = 123456;       // Magic Number
input int      InpSlippage        = 10;           // Max Slippage (Points)
input string   InpTradeComment    = "MeanRevEA";  // Trade Comment
input bool     InpCloseOnFriday   = true;         // Close Positions on Friday
input int      InpFridayCloseHour = 20;           // Friday Close Hour (GMT)

//+------------------------------------------------------------------+
//| Regime Filter Parameters (Fixed - Do NOT Optimize)                |
//+------------------------------------------------------------------+
input group "=== Regime Filter (Fixed) ==="
input bool     InpUseRegimeFilter    = false;     // Enable Regime Filter (disabled for testing)
input int      InpATRBaselinePeriod  = 100;       // ATR Baseline Period
input double   InpATRHighMultiplier  = 1.5;       // High Volatility Threshold
input double   InpATRLowMultiplier   = 0.5;       // Low Volatility Threshold

//+------------------------------------------------------------------+
//| Drift Detection Parameters                                        |
//+------------------------------------------------------------------+
input group "=== Drift Detection ==="
input bool     InpUseDriftDetection  = false;     // Enable Drift Detection (disabled for testing)
input double   InpDriftDDMultiplier  = 1.5;       // DD Trigger Multiplier
input double   InpDriftWRThreshold   = 0.8;       // Win Rate Drop Threshold
input double   InpDriftPFThreshold   = 1.0;       // Profit Factor Threshold
input int      InpDriftRollingTrades = 15;        // Rolling Window Size

//+------------------------------------------------------------------+
//| Baseline Metrics (From Optimization - Updated Weekly)             |
//+------------------------------------------------------------------+
input group "=== Baseline Metrics (From Optimization) ==="
input double   InpBaselineMaxDD      = 10.0;      // Optimization Max DD %
input double   InpBaselineWinRate    = 45.0;      // Optimization Win Rate %
input double   InpBaselinePF         = 1.5;       // Optimization Profit Factor

//+------------------------------------------------------------------+
//| Debug and Logging                                                 |
//+------------------------------------------------------------------+
input group "=== Debug Settings ==="
input bool     InpDebugMode       = true;         // Enable Debug Mode (for testing)
input bool     InpLogTrades       = true;         // Log Trade Details
input bool     InpShowDashboard   = true;         // Show On-Chart Dashboard

//+------------------------------------------------------------------+
//| Parameter Validation Function                                     |
//+------------------------------------------------------------------+
bool ValidateInputParameters()
{
   bool isValid = true;

   // Validate BB Period
   if(InpBBPeriod < 5 || InpBBPeriod > 100)
   {
      PrintFormat("[ERROR] Invalid BB Period: %d (must be 5-100)", InpBBPeriod);
      isValid = false;
   }

   // Validate BB Deviation
   if(InpBBDeviation < 1.0 || InpBBDeviation > 4.0)
   {
      PrintFormat("[ERROR] Invalid BB Deviation: %.2f (must be 1.0-4.0)", InpBBDeviation);
      isValid = false;
   }

   // Validate RSI Period
   if(InpRSIPeriod < 2 || InpRSIPeriod > 50)
   {
      PrintFormat("[ERROR] Invalid RSI Period: %d (must be 2-50)", InpRSIPeriod);
      isValid = false;
   }

   // Validate RSI Levels
   if(InpRSIOversold < 20 || InpRSIOversold > 45)
   {
      PrintFormat("[ERROR] Invalid RSI Oversold: %d (must be 20-45)", InpRSIOversold);
      isValid = false;
   }

   if(InpRSIOverbought < 55 || InpRSIOverbought > 80)
   {
      PrintFormat("[ERROR] Invalid RSI Overbought: %d (must be 55-80)", InpRSIOverbought);
      isValid = false;
   }

   // Validate Risk Percent
   if(InpRiskPercent < 0.1 || InpRiskPercent > 5.0)
   {
      PrintFormat("[ERROR] Invalid Risk Percent: %.2f (must be 0.1-5.0)", InpRiskPercent);
      isValid = false;
   }

   // Validate Risk:Reward Ratio
   if(InpRiskRewardRatio < 1.5)
   {
      PrintFormat("[ERROR] Invalid RR Ratio: %.2f (must be >= 1.5)", InpRiskRewardRatio);
      isValid = false;
   }

   // Validate ATR Multiplier
   if(InpATRMultiplier < 0.5 || InpATRMultiplier > 5.0)
   {
      PrintFormat("[ERROR] Invalid ATR Multiplier: %.2f (must be 0.5-5.0)", InpATRMultiplier);
      isValid = false;
   }

   // Validate Max Positions
   if(InpMaxPositions < 1 || InpMaxPositions > 10)
   {
      PrintFormat("[ERROR] Invalid Max Positions: %d (must be 1-10)", InpMaxPositions);
      isValid = false;
   }

   // Validate Max Daily Loss
   if(InpMaxDailyLossPct < 1.0 || InpMaxDailyLossPct > 10.0)
   {
      PrintFormat("[ERROR] Invalid Max Daily Loss: %.2f (must be 1.0-10.0)", InpMaxDailyLossPct);
      isValid = false;
   }

   // Validate Session Hours
   if(InpLondonStartHour < 0 || InpLondonStartHour > 23 ||
      InpLondonEndHour < 0 || InpLondonEndHour > 23)
   {
      PrintFormat("[ERROR] Invalid London session hours");
      isValid = false;
   }

   if(InpNewYorkStartHour < 0 || InpNewYorkStartHour > 23 ||
      InpNewYorkEndHour < 0 || InpNewYorkEndHour > 23)
   {
      PrintFormat("[ERROR] Invalid New York session hours");
      isValid = false;
   }

   // Validate GMT Offset
   if(InpGMTOffset < -12 || InpGMTOffset > 12)
   {
      PrintFormat("[ERROR] Invalid GMT Offset: %d (must be -12 to 12)", InpGMTOffset);
      isValid = false;
   }

   // Validate Slippage
   if(InpSlippage < 0 || InpSlippage > 100)
   {
      PrintFormat("[ERROR] Invalid Slippage: %d (must be 0-100)", InpSlippage);
      isValid = false;
   }

   // Validate Drift Detection Parameters
   if(InpUseDriftDetection)
   {
      if(InpDriftDDMultiplier < 1.0 || InpDriftDDMultiplier > 3.0)
      {
         PrintFormat("[ERROR] Invalid Drift DD Multiplier: %.2f (must be 1.0-3.0)", InpDriftDDMultiplier);
         isValid = false;
      }

      if(InpDriftRollingTrades < 5 || InpDriftRollingTrades > 50)
      {
         PrintFormat("[ERROR] Invalid Rolling Trades: %d (must be 5-50)", InpDriftRollingTrades);
         isValid = false;
      }
   }

   return isValid;
}

//+------------------------------------------------------------------+
//| Print Current Parameters (for logging)                            |
//+------------------------------------------------------------------+
void PrintParameters()
{
   Print("========== Mean Reversion EA Parameters ==========");
   Print("--- Strategy ---");
   PrintFormat("BB Period: %d, Deviation: %.2f", InpBBPeriod, InpBBDeviation);
   PrintFormat("RSI Period: %d, Oversold: %d, Overbought: %d", InpRSIPeriod, InpRSIOversold, InpRSIOverbought);
   PrintFormat("ADX Period: %d, Threshold: %d", InpADXPeriod, InpADXThreshold);
   PrintFormat("EMA Period: %d", InpEMAPeriod);

   Print("--- Risk Management ---");
   PrintFormat("Risk %%: %.2f, RR Ratio: %.2f", InpRiskPercent, InpRiskRewardRatio);
   PrintFormat("ATR Period: %d, Multiplier: %.2f", InpATRPeriod, InpATRMultiplier);
   PrintFormat("Max Positions: %d, Per Symbol: %d", InpMaxPositions, InpMaxPosPerSymbol);
   PrintFormat("Max Daily Loss: %.2f%%, Max Spread: %.0f pts", InpMaxDailyLossPct, InpMaxSpreadPoints);

   Print("--- Sessions ---");
   PrintFormat("London: %s (%d:00-%d:00)", InpUseLondonSession ? "ON" : "OFF", InpLondonStartHour, InpLondonEndHour);
   PrintFormat("New York: %s (%d:00-%d:00)", InpUseNewYorkSession ? "ON" : "OFF", InpNewYorkStartHour, InpNewYorkEndHour);
   PrintFormat("GMT Offset: %d, Friday Close: %s at %d:00", InpGMTOffset, InpCloseOnFriday ? "ON" : "OFF", InpFridayCloseHour);

   Print("--- Filters ---");
   PrintFormat("Regime Filter: %s", InpUseRegimeFilter ? "ON" : "OFF");
   PrintFormat("Drift Detection: %s", InpUseDriftDetection ? "ON" : "OFF");

   Print("--- Trade Settings ---");
   PrintFormat("Magic Number: %d, Slippage: %d pts", InpMagicNumber, InpSlippage);

   Print("==================================================");
}

#endif // INPUT_PARAMETERS_MQH

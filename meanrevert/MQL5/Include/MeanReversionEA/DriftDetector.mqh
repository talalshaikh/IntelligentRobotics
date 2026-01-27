//+------------------------------------------------------------------+
//|                                                DriftDetector.mqh |
//|                                        Mean Reversion EA v1.0    |
//|             Parameter Drift Detection and Circuit Breakers       |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef DRIFT_DETECTOR_MQH
#define DRIFT_DETECTOR_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| Trade History Record Structure                                    |
//+------------------------------------------------------------------+
struct STradeRecord
{
   ulong    ticket;
   datetime closeTime;
   double   profit;
   bool     isWin;
};

//+------------------------------------------------------------------+
//| CDriftDetector Class                                              |
//| Monitors strategy performance and triggers circuit breakers      |
//+------------------------------------------------------------------+
class CDriftDetector
{
private:
   // Baseline metrics from optimization
   double         m_baselineMaxDD;
   double         m_baselineWinRate;
   double         m_baselinePF;

   // Current tracking
   double         m_weekStartEquity;
   double         m_maxEquity;
   double         m_currentDD;
   double         m_maxDDThisWeek;

   // Rolling trade statistics
   STradeRecord   m_tradeHistory[];
   int            m_rollingWindowSize;
   SRollingStats  m_rollingStats;

   // State
   ENUM_DRIFT_STATE m_driftState;
   datetime       m_lastDriftCheck;
   datetime       m_driftDetectedTime;
   string         m_driftReason;
   bool           m_isEnabled;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CDriftDetector()
   {
      m_baselineMaxDD = InpBaselineMaxDD;
      m_baselineWinRate = InpBaselineWinRate;
      m_baselinePF = InpBaselinePF;
      m_weekStartEquity = 0;
      m_maxEquity = 0;
      m_currentDD = 0;
      m_maxDDThisWeek = 0;
      m_rollingWindowSize = InpDriftRollingTrades;
      m_driftState = DRIFT_NONE;
      m_lastDriftCheck = 0;
      m_driftDetectedTime = 0;
      m_driftReason = "";
      m_isEnabled = InpUseDriftDetection;
      m_rollingStats.Reset();
   }

   //+------------------------------------------------------------------+
   //| Initialize Drift Detector                                         |
   //+------------------------------------------------------------------+
   bool Initialize()
   {
      // Set initial equity
      m_weekStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
      m_maxEquity = m_weekStartEquity;

      // Resize trade history array
      ArrayResize(m_tradeHistory, 0);
      ArrayResize(m_tradeHistory, m_rollingWindowSize);

      // Load baseline from parameters
      m_baselineMaxDD = InpBaselineMaxDD;
      m_baselineWinRate = InpBaselineWinRate;
      m_baselinePF = InpBaselinePF;

      PrintFormat("[INFO] DriftDetector initialized. Baselines: MaxDD=%.2f%%, WR=%.2f%%, PF=%.2f",
                  m_baselineMaxDD, m_baselineWinRate, m_baselinePF);

      return true;
   }

   //+------------------------------------------------------------------+
   //| Set Baseline Metrics (From Optimization Results)                  |
   //+------------------------------------------------------------------+
   void SetBaseline(double maxDD, double winRate, double profitFactor)
   {
      m_baselineMaxDD = maxDD;
      m_baselineWinRate = winRate;
      m_baselinePF = profitFactor;

      PrintFormat("[INFO] Baselines updated: MaxDD=%.2f%%, WR=%.2f%%, PF=%.2f",
                  m_baselineMaxDD, m_baselineWinRate, m_baselinePF);
   }

   //+------------------------------------------------------------------+
   //| Reset for New Week                                                |
   //+------------------------------------------------------------------+
   void ResetWeekly()
   {
      m_weekStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
      m_maxEquity = m_weekStartEquity;
      m_currentDD = 0;
      m_maxDDThisWeek = 0;
      m_driftState = DRIFT_NONE;
      m_driftReason = "";
      m_driftDetectedTime = 0;

      // Clear trade history
      ArrayResize(m_tradeHistory, 0);
      m_rollingStats.Reset();

      PrintFormat("[INFO] DriftDetector weekly reset. Start equity: %.2f",
                  m_weekStartEquity);
   }

   //+------------------------------------------------------------------+
   //| Record Completed Trade                                            |
   //+------------------------------------------------------------------+
   void RecordTrade(ulong ticket, double profit)
   {
      // Create trade record
      STradeRecord record;
      record.ticket = ticket;
      record.closeTime = TimeCurrent();
      record.profit = profit;
      record.isWin = (profit > 0);

      // Add to history (circular buffer style)
      int size = ArraySize(m_tradeHistory);
      if(size < m_rollingWindowSize)
      {
         ArrayResize(m_tradeHistory, size + 1);
         m_tradeHistory[size] = record;
      }
      else
      {
         // Shift array and add new record at end
         for(int i = 0; i < size - 1; i++)
         {
            m_tradeHistory[i] = m_tradeHistory[i + 1];
         }
         m_tradeHistory[size - 1] = record;
      }

      // Update rolling statistics
      UpdateRollingStats();

      // Check for drift
      CheckDrift();
   }

   //+------------------------------------------------------------------+
   //| Update Rolling Statistics                                         |
   //+------------------------------------------------------------------+
   void UpdateRollingStats()
   {
      m_rollingStats.Reset();

      int count = ArraySize(m_tradeHistory);
      if(count == 0) return;

      for(int i = 0; i < count; i++)
      {
         if(m_tradeHistory[i].isWin)
         {
            m_rollingStats.winningTrades++;
            m_rollingStats.grossProfit += m_tradeHistory[i].profit;
         }
         else
         {
            m_rollingStats.losingTrades++;
            m_rollingStats.grossLoss += m_tradeHistory[i].profit;  // Already negative
         }
      }

      m_rollingStats.Calculate();
   }

   //+------------------------------------------------------------------+
   //| Update Drawdown Tracking                                          |
   //+------------------------------------------------------------------+
   void UpdateDrawdown()
   {
      double currentEquity = AccountInfoDouble(ACCOUNT_EQUITY);

      // Update max equity
      if(currentEquity > m_maxEquity)
         m_maxEquity = currentEquity;

      // Calculate current drawdown
      if(m_maxEquity > 0)
         m_currentDD = ((m_maxEquity - currentEquity) / m_maxEquity) * 100.0;
      else
         m_currentDD = 0;

      // Track max DD this week
      if(m_currentDD > m_maxDDThisWeek)
         m_maxDDThisWeek = m_currentDD;
   }

   //+------------------------------------------------------------------+
   //| Check for Drift (Called After Each Trade)                         |
   //+------------------------------------------------------------------+
   void CheckDrift()
   {
      if(!m_isEnabled) return;

      UpdateDrawdown();

      // Check Trigger 1: Drawdown exceeded
      double ddThreshold = m_baselineMaxDD * InpDriftDDMultiplier;
      if(m_currentDD > ddThreshold)
      {
         TriggerDrift(DRIFT_CRITICAL,
                      StringFormat("DD %.2f%% > %.2f%% (%.2f%% x %.2f)",
                                   m_currentDD, ddThreshold,
                                   m_baselineMaxDD, InpDriftDDMultiplier));
         return;
      }

      // Need minimum trades for other checks
      if(m_rollingStats.totalTrades < m_rollingWindowSize / 2)
         return;

      // Check Trigger 2: Win rate dropped
      double wrThreshold = m_baselineWinRate * InpDriftWRThreshold;
      if(m_rollingStats.winRate < wrThreshold)
      {
         TriggerDrift(DRIFT_CRITICAL,
                      StringFormat("Win Rate %.2f%% < %.2f%% (%.2f%% x %.2f)",
                                   m_rollingStats.winRate, wrThreshold,
                                   m_baselineWinRate, InpDriftWRThreshold));
         return;
      }

      // Check Trigger 3: Profit Factor below threshold
      if(m_rollingStats.totalTrades >= m_rollingWindowSize)
      {
         if(m_rollingStats.profitFactor < InpDriftPFThreshold)
         {
            TriggerDrift(DRIFT_CRITICAL,
                         StringFormat("Rolling PF %.2f < %.2f",
                                      m_rollingStats.profitFactor,
                                      InpDriftPFThreshold));
            return;
         }
      }

      // Check for warning level (approaching thresholds)
      if(m_currentDD > ddThreshold * 0.8 ||
         m_rollingStats.winRate < wrThreshold * 1.1)
      {
         if(m_driftState != DRIFT_CRITICAL)
            m_driftState = DRIFT_WARNING;
      }
      else
      {
         // All clear
         if(m_driftState == DRIFT_WARNING)
            m_driftState = DRIFT_NONE;
      }

      m_lastDriftCheck = TimeCurrent();
   }

   //+------------------------------------------------------------------+
   //| Trigger Drift State                                               |
   //+------------------------------------------------------------------+
   void TriggerDrift(ENUM_DRIFT_STATE state, string reason)
   {
      m_driftState = state;
      m_driftReason = reason;
      m_driftDetectedTime = TimeCurrent();

      PrintFormat("[ALERT] DRIFT DETECTED: %s", reason);
      Alert("MeanRevEA: DRIFT DETECTED - Trading Stopped!\n", reason);

      // Send push notification if available
      if(TerminalInfoInteger(TERMINAL_NOTIFICATIONS_ENABLED))
      {
         SendNotification("MeanRevEA DRIFT: " + reason);
      }
   }

   //+------------------------------------------------------------------+
   //| Check if Drift is Detected (Main Check Function)                  |
   //+------------------------------------------------------------------+
   bool IsDriftDetected()
   {
      if(!m_isEnabled) return false;

      UpdateDrawdown();

      return (m_driftState == DRIFT_CRITICAL);
   }

   //+------------------------------------------------------------------+
   //| Get Current Drift State                                           |
   //+------------------------------------------------------------------+
   ENUM_DRIFT_STATE GetDriftState()
   {
      return m_driftState;
   }

   //+------------------------------------------------------------------+
   //| Get Drift Reason                                                  |
   //+------------------------------------------------------------------+
   string GetDriftReason()
   {
      return m_driftReason;
   }

   //+------------------------------------------------------------------+
   //| Get Rolling Statistics                                            |
   //+------------------------------------------------------------------+
   SRollingStats GetRollingStats()
   {
      return m_rollingStats;
   }

   //+------------------------------------------------------------------+
   //| Get Current Drawdown                                              |
   //+------------------------------------------------------------------+
   double GetCurrentDrawdown()
   {
      return m_currentDD;
   }

   //+------------------------------------------------------------------+
   //| Get Max Drawdown This Week                                        |
   //+------------------------------------------------------------------+
   double GetMaxDrawdownThisWeek()
   {
      return m_maxDDThisWeek;
   }

   //+------------------------------------------------------------------+
   //| Get Drift Status String                                           |
   //+------------------------------------------------------------------+
   string GetDriftStatusString()
   {
      switch(m_driftState)
      {
         case DRIFT_NONE:      return "Normal";
         case DRIFT_WARNING:   return "WARNING";
         case DRIFT_CRITICAL:  return "CRITICAL - STOPPED";
         case DRIFT_RECOVERED: return "Recovered";
         default:              return "Unknown";
      }
   }

   //+------------------------------------------------------------------+
   //| Get Detailed Drift Analysis                                       |
   //+------------------------------------------------------------------+
   string GetDriftAnalysis()
   {
      string analysis = "";

      analysis += "=== Drift Detector Status ===\n";
      analysis += StringFormat("Status: %s\n", GetDriftStatusString());
      analysis += StringFormat("Enabled: %s\n", m_isEnabled ? "Yes" : "No");

      analysis += "\n--- Baselines (From Optimization) ---\n";
      analysis += StringFormat("Max DD: %.2f%%\n", m_baselineMaxDD);
      analysis += StringFormat("Win Rate: %.2f%%\n", m_baselineWinRate);
      analysis += StringFormat("Profit Factor: %.2f\n", m_baselinePF);

      analysis += "\n--- Thresholds ---\n";
      analysis += StringFormat("DD Trigger: %.2f%% (%.2f x %.2f)\n",
                               m_baselineMaxDD * InpDriftDDMultiplier,
                               m_baselineMaxDD, InpDriftDDMultiplier);
      analysis += StringFormat("WR Trigger: %.2f%% (%.2f x %.2f)\n",
                               m_baselineWinRate * InpDriftWRThreshold,
                               m_baselineWinRate, InpDriftWRThreshold);
      analysis += StringFormat("PF Trigger: %.2f\n", InpDriftPFThreshold);

      analysis += "\n--- Current Performance ---\n";
      analysis += StringFormat("Current DD: %.2f%%\n", m_currentDD);
      analysis += StringFormat("Max DD (Week): %.2f%%\n", m_maxDDThisWeek);
      analysis += StringFormat("Rolling Trades: %d / %d\n",
                               m_rollingStats.totalTrades, m_rollingWindowSize);
      analysis += StringFormat("Rolling Win Rate: %.2f%%\n", m_rollingStats.winRate);
      analysis += StringFormat("Rolling PF: %.2f\n", m_rollingStats.profitFactor);

      if(m_driftState == DRIFT_CRITICAL)
      {
         analysis += "\n*** DRIFT REASON ***\n";
         analysis += m_driftReason + "\n";
         analysis += StringFormat("Detected at: %s\n",
                                  TimeToString(m_driftDetectedTime));
      }

      return analysis;
   }

   //+------------------------------------------------------------------+
   //| Enable/Disable Drift Detection                                    |
   //+------------------------------------------------------------------+
   void SetEnabled(bool enabled)
   {
      m_isEnabled = enabled;
   }

   //+------------------------------------------------------------------+
   //| Manual Reset (Clear Drift State)                                  |
   //+------------------------------------------------------------------+
   void ManualReset()
   {
      m_driftState = DRIFT_RECOVERED;
      m_driftReason = "";
      m_maxEquity = AccountInfoDouble(ACCOUNT_EQUITY);

      Print("[INFO] Drift detector manually reset");
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Drift Status                                         |
   //+------------------------------------------------------------------+
   void PrintDriftStatus()
   {
      Print(GetDriftAnalysis());
   }
};

#endif // DRIFT_DETECTOR_MQH

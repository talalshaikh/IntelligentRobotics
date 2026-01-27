//+------------------------------------------------------------------+
//|                                                  RiskManager.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                     Position Sizing and Risk Management Logic    |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef RISK_MANAGER_MQH
#define RISK_MANAGER_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| CRiskManager Class                                                |
//+------------------------------------------------------------------+
class CRiskManager
{
private:
   string   m_symbol;
   double   m_dailyStartBalance;
   double   m_dailyPnL;
   double   m_weeklyStartBalance;
   datetime m_lastDayReset;
   datetime m_lastWeekReset;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CRiskManager()
   {
      m_symbol = "";
      m_dailyStartBalance = 0;
      m_dailyPnL = 0;
      m_weeklyStartBalance = 0;
      m_lastDayReset = 0;
      m_lastWeekReset = 0;
   }

   //+------------------------------------------------------------------+
   //| Initialize                                                        |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol)
   {
      m_symbol = symbol;
      m_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      m_weeklyStartBalance = m_dailyStartBalance;
      m_lastDayReset = TimeCurrent();
      m_lastWeekReset = TimeCurrent();

      PrintFormat("[INFO] RiskManager initialized. Balance: %.2f",
                  m_dailyStartBalance);

      return true;
   }

   //+------------------------------------------------------------------+
   //| Calculate Lot Size Based on Risk Percentage                       |
   //+------------------------------------------------------------------+
   double CalculateLotSize(double slDistancePoints)
   {
      // Get account info
      double accountBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      double accountEquity = AccountInfoDouble(ACCOUNT_EQUITY);

      // Use the lower of balance or equity
      double baseAmount = MathMin(accountBalance, accountEquity);

      // Calculate risk amount
      double riskAmount = baseAmount * (InpRiskPercent / 100.0);

      // Get symbol info
      double tickValue = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_VALUE);
      double tickSize = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_SIZE);
      double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);

      if(tickSize == 0 || point == 0)
      {
         Print("[ERROR] Invalid symbol info for lot calculation");
         return 0;
      }

      // Convert points to price distance
      double slDistancePrice = slDistancePoints * point;

      // Calculate pip value per lot
      double slValuePerLot = (slDistancePrice / tickSize) * tickValue;

      if(slValuePerLot == 0)
      {
         Print("[ERROR] SL value per lot is zero");
         return 0;
      }

      // Calculate lot size
      double lotSize = riskAmount / slValuePerLot;

      // Normalize to symbol requirements
      lotSize = NormalizeLots(lotSize);

      if(InpDebugMode)
      {
         PrintFormat("[DEBUG] Lot Calc: Balance=%.2f, Risk%%=%.2f, RiskAmt=%.2f",
                     baseAmount, InpRiskPercent, riskAmount);
         PrintFormat("[DEBUG] SL Points=%.0f, SL Value/Lot=%.2f, Lots=%.2f",
                     slDistancePoints, slValuePerLot, lotSize);
      }

      return lotSize;
   }

   //+------------------------------------------------------------------+
   //| Normalize Lot Size to Symbol Requirements                         |
   //+------------------------------------------------------------------+
   double NormalizeLots(double lots)
   {
      double minLot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MIN);
      double maxLot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MAX);
      double lotStep = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_STEP);

      if(lotStep == 0) lotStep = 0.01;

      lots = MathFloor(lots / lotStep) * lotStep;
      lots = MathMax(minLot, MathMin(maxLot, lots));

      return NormalizeDouble(lots, 2);
   }

   //+------------------------------------------------------------------+
   //| Check Daily Loss Limit                                            |
   //+------------------------------------------------------------------+
   bool IsDailyLossExceeded()
   {
      CheckDayReset();

      double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      double dailyLoss = m_dailyStartBalance - currentBalance;

      // Include floating P&L
      double floatingPnL = AccountInfoDouble(ACCOUNT_PROFIT);
      double totalExposure = dailyLoss - floatingPnL;

      double maxLoss = m_dailyStartBalance * (InpMaxDailyLossPct / 100.0);

      if(totalExposure >= maxLoss)
      {
         PrintFormat("[WARN] Daily loss limit reached! Loss: %.2f, Max: %.2f",
                     totalExposure, maxLoss);
         return true;
      }

      return false;
   }

   //+------------------------------------------------------------------+
   //| Get Current Daily P&L                                             |
   //+------------------------------------------------------------------+
   double GetDailyPnL()
   {
      CheckDayReset();

      double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      return currentBalance - m_dailyStartBalance;
   }

   //+------------------------------------------------------------------+
   //| Get Current Daily Drawdown Percentage                             |
   //+------------------------------------------------------------------+
   double GetDailyDrawdownPercent()
   {
      CheckDayReset();

      double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      double floatingPnL = AccountInfoDouble(ACCOUNT_PROFIT);
      double equity = currentBalance + floatingPnL;

      double dd = m_dailyStartBalance - equity;

      if(m_dailyStartBalance == 0) return 0;

      return (dd / m_dailyStartBalance) * 100.0;
   }

   //+------------------------------------------------------------------+
   //| Check if New Day and Reset Counters                               |
   //+------------------------------------------------------------------+
   void CheckDayReset()
   {
      MqlDateTime currentDT, lastDT;
      TimeToStruct(TimeCurrent(), currentDT);
      TimeToStruct(m_lastDayReset, lastDT);

      if(currentDT.day != lastDT.day || currentDT.mon != lastDT.mon)
      {
         // New day - reset
         m_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
         m_lastDayReset = TimeCurrent();

         PrintFormat("[INFO] Daily reset. New start balance: %.2f",
                     m_dailyStartBalance);

         // Check for new week (Monday)
         if(currentDT.day_of_week == 1)
         {
            m_weeklyStartBalance = m_dailyStartBalance;
            m_lastWeekReset = TimeCurrent();
            PrintFormat("[INFO] Weekly reset. New start balance: %.2f",
                        m_weeklyStartBalance);
         }
      }
   }

   //+------------------------------------------------------------------+
   //| Count Total Open Positions (All Symbols)                          |
   //+------------------------------------------------------------------+
   int CountTotalPositions()
   {
      int count = 0;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         {
            count++;
         }
      }

      return count;
   }

   //+------------------------------------------------------------------+
   //| Count Positions for Specific Symbol                               |
   //+------------------------------------------------------------------+
   int CountSymbolPositions(string symbol = "")
   {
      if(symbol == "") symbol = m_symbol;

      int count = 0;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
            PositionGetString(POSITION_SYMBOL) == symbol)
         {
            count++;
         }
      }

      return count;
   }

   //+------------------------------------------------------------------+
   //| Check if Can Open New Position (Max Positions Check)              |
   //+------------------------------------------------------------------+
   bool CanOpenPosition()
   {
      // Check total positions limit
      if(CountTotalPositions() >= InpMaxPositions)
      {
         if(InpDebugMode)
            PrintFormat("[DEBUG] Max total positions reached: %d", InpMaxPositions);
         return false;
      }

      // Check per-symbol limit
      if(CountSymbolPositions() >= InpMaxPosPerSymbol)
      {
         if(InpDebugMode)
            PrintFormat("[DEBUG] Max positions per symbol reached: %d", InpMaxPosPerSymbol);
         return false;
      }

      // Check daily loss limit
      if(IsDailyLossExceeded())
      {
         return false;
      }

      return true;
   }

   //+------------------------------------------------------------------+
   //| Check if Have Existing Position in Direction                      |
   //+------------------------------------------------------------------+
   bool HasPositionInDirection(ENUM_SIGNAL direction)
   {
      ENUM_POSITION_TYPE posType = (direction == SIGNAL_BUY) ?
                                    POSITION_TYPE_BUY : POSITION_TYPE_SELL;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
            PositionGetString(POSITION_SYMBOL) == m_symbol &&
            PositionGetInteger(POSITION_TYPE) == posType)
         {
            return true;
         }
      }

      return false;
   }

   //+------------------------------------------------------------------+
   //| Validate Risk:Reward Ratio                                        |
   //+------------------------------------------------------------------+
   bool ValidateRiskReward(double entryPrice, double slPrice, double tpPrice)
   {
      double slDistance = MathAbs(entryPrice - slPrice);
      double tpDistance = MathAbs(tpPrice - entryPrice);

      if(slDistance == 0) return false;

      double rr = tpDistance / slDistance;

      return (rr >= MIN_RISK_REWARD_RATIO);
   }

   //+------------------------------------------------------------------+
   //| Get Maximum Allowed Lot Size                                      |
   //+------------------------------------------------------------------+
   double GetMaxAllowedLots()
   {
      double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      double requiredMargin = 0;

      // Calculate margin required for 1 lot
      if(!OrderCalcMargin(ORDER_TYPE_BUY, m_symbol, 1.0,
                          SymbolInfoDouble(m_symbol, SYMBOL_ASK), requiredMargin))
      {
         Print("[ERROR] Cannot calculate margin");
         return 0;
      }

      if(requiredMargin == 0) return 0;

      // Use only 80% of free margin to leave buffer
      double maxLots = (freeMargin * 0.8) / requiredMargin;

      return NormalizeLots(maxLots);
   }

   //+------------------------------------------------------------------+
   //| Check if Sufficient Margin for Trade                              |
   //+------------------------------------------------------------------+
   bool HasSufficientMargin(double lots)
   {
      double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      double requiredMargin = 0;

      if(!OrderCalcMargin(ORDER_TYPE_BUY, m_symbol, lots,
                          SymbolInfoDouble(m_symbol, SYMBOL_ASK), requiredMargin))
      {
         Print("[ERROR] Cannot calculate margin");
         return false;
      }

      // Need at least 120% of required margin (buffer)
      return (freeMargin >= requiredMargin * 1.2);
   }

   //+------------------------------------------------------------------+
   //| Get Total Floating P&L for EA Positions                           |
   //+------------------------------------------------------------------+
   double GetFloatingPnL()
   {
      double totalPnL = 0;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         {
            totalPnL += PositionGetDouble(POSITION_PROFIT);
         }
      }

      return totalPnL;
   }

   //+------------------------------------------------------------------+
   //| Get Account Risk Info String                                      |
   //+------------------------------------------------------------------+
   string GetRiskInfo()
   {
      string info = "";

      double balance = AccountInfoDouble(ACCOUNT_BALANCE);
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      double dailyDD = GetDailyDrawdownPercent();

      info += StringFormat("Balance: %.2f\n", balance);
      info += StringFormat("Equity: %.2f\n", equity);
      info += StringFormat("Free Margin: %.2f\n", freeMargin);
      info += StringFormat("Daily P&L: %.2f\n", GetDailyPnL());
      info += StringFormat("Daily DD: %.2f%%\n", dailyDD);
      info += StringFormat("Positions: %d/%d (Total), %d/%d (Symbol)\n",
                           CountTotalPositions(), InpMaxPositions,
                           CountSymbolPositions(), InpMaxPosPerSymbol);

      if(IsDailyLossExceeded())
         info += "*** DAILY LOSS LIMIT REACHED ***\n";

      return info;
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Risk Status                                          |
   //+------------------------------------------------------------------+
   void PrintRiskStatus()
   {
      Print("=== Risk Manager Status ===");
      Print(GetRiskInfo());
   }
};

#endif // RISK_MANAGER_MQH

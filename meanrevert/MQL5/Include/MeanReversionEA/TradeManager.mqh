//+------------------------------------------------------------------+
//|                                                 TradeManager.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                              Order Execution and Trade Handling  |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef TRADE_MANAGER_MQH
#define TRADE_MANAGER_MQH

#include <Trade/Trade.mqh>
#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| CTradeManager Class - Wrapper for CTrade                          |
//+------------------------------------------------------------------+
class CTradeManager
{
private:
   CTrade         m_trade;
   string         m_symbol;
   STradeResult   m_lastResult;
   int            m_retryCount;
   int            m_retryDelay;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CTradeManager()
   {
      m_symbol = "";
      m_retryCount = 3;
      m_retryDelay = 500;  // milliseconds
      m_lastResult.Reset();
   }

   //+------------------------------------------------------------------+
   //| Initialize Trade Manager                                          |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol)
   {
      m_symbol = symbol;

      // Configure CTrade object
      m_trade.SetExpertMagicNumber(InpMagicNumber);
      m_trade.SetDeviationInPoints((ulong)InpSlippage);
      m_trade.SetAsyncMode(false);  // Synchronous mode for reliability

      // Set filling mode based on symbol
      ENUM_ORDER_TYPE_FILLING filling = GetFillingMode();
      m_trade.SetTypeFilling(filling);

      PrintFormat("[INFO] TradeManager initialized for %s, Filling: %s",
                  m_symbol, EnumToString(filling));

      return true;
   }

   //+------------------------------------------------------------------+
   //| Get Best Filling Mode for Symbol                                  |
   //+------------------------------------------------------------------+
   ENUM_ORDER_TYPE_FILLING GetFillingMode()
   {
      uint filling = (uint)SymbolInfoInteger(m_symbol, SYMBOL_FILLING_MODE);

      if((filling & SYMBOL_FILLING_FOK) == SYMBOL_FILLING_FOK)
         return ORDER_FILLING_FOK;

      if((filling & SYMBOL_FILLING_IOC) == SYMBOL_FILLING_IOC)
         return ORDER_FILLING_IOC;

      return ORDER_FILLING_RETURN;
   }

   //+------------------------------------------------------------------+
   //| Open Buy Position                                                 |
   //+------------------------------------------------------------------+
   bool OpenBuy(double lots, double sl, double tp, string comment = "")
   {
      if(comment == "") comment = InpTradeComment;

      m_lastResult.Reset();

      for(int i = 0; i < m_retryCount; i++)
      {
         if(m_trade.Buy(lots, m_symbol, 0, sl, tp, comment))
         {
            if(m_trade.ResultRetcode() == TRADE_RETCODE_DONE ||
               m_trade.ResultRetcode() == TRADE_RETCODE_PLACED)
            {
               m_lastResult.success = true;
               m_lastResult.ticket = m_trade.ResultOrder();
               m_lastResult.openPrice = m_trade.ResultPrice();
               m_lastResult.stopLoss = sl;
               m_lastResult.takeProfit = tp;
               m_lastResult.lots = lots;

               PrintFormat("[INFO] BUY opened: Ticket=%d, Price=%.5f, Lots=%.2f",
                           m_lastResult.ticket, m_lastResult.openPrice, lots);

               return true;
            }
         }

         // Log retry
         PrintFormat("[WARN] Buy attempt %d failed: %d - %s",
                     i + 1, m_trade.ResultRetcode(),
                     m_trade.ResultRetcodeDescription());

         if(i < m_retryCount - 1)
            Sleep(m_retryDelay);
      }

      // All retries failed
      m_lastResult.success = false;
      m_lastResult.errorCode = (int)m_trade.ResultRetcode();
      m_lastResult.errorDesc = m_trade.ResultRetcodeDescription();

      PrintFormat("[ERROR] BUY failed after %d attempts: %s",
                  m_retryCount, m_lastResult.errorDesc);

      return false;
   }

   //+------------------------------------------------------------------+
   //| Open Sell Position                                                |
   //+------------------------------------------------------------------+
   bool OpenSell(double lots, double sl, double tp, string comment = "")
   {
      if(comment == "") comment = InpTradeComment;

      m_lastResult.Reset();

      for(int i = 0; i < m_retryCount; i++)
      {
         if(m_trade.Sell(lots, m_symbol, 0, sl, tp, comment))
         {
            if(m_trade.ResultRetcode() == TRADE_RETCODE_DONE ||
               m_trade.ResultRetcode() == TRADE_RETCODE_PLACED)
            {
               m_lastResult.success = true;
               m_lastResult.ticket = m_trade.ResultOrder();
               m_lastResult.openPrice = m_trade.ResultPrice();
               m_lastResult.stopLoss = sl;
               m_lastResult.takeProfit = tp;
               m_lastResult.lots = lots;

               PrintFormat("[INFO] SELL opened: Ticket=%d, Price=%.5f, Lots=%.2f",
                           m_lastResult.ticket, m_lastResult.openPrice, lots);

               return true;
            }
         }

         // Log retry
         PrintFormat("[WARN] Sell attempt %d failed: %d - %s",
                     i + 1, m_trade.ResultRetcode(),
                     m_trade.ResultRetcodeDescription());

         if(i < m_retryCount - 1)
            Sleep(m_retryDelay);
      }

      // All retries failed
      m_lastResult.success = false;
      m_lastResult.errorCode = (int)m_trade.ResultRetcode();
      m_lastResult.errorDesc = m_trade.ResultRetcodeDescription();

      PrintFormat("[ERROR] SELL failed after %d attempts: %s",
                  m_retryCount, m_lastResult.errorDesc);

      return false;
   }

   //+------------------------------------------------------------------+
   //| Open Position Based on Signal                                     |
   //+------------------------------------------------------------------+
   bool OpenPosition(ENUM_SIGNAL signal, double lots, double sl, double tp)
   {
      if(signal == SIGNAL_BUY)
         return OpenBuy(lots, sl, tp);
      else if(signal == SIGNAL_SELL)
         return OpenSell(lots, sl, tp);

      return false;
   }

   //+------------------------------------------------------------------+
   //| Close Position by Ticket                                          |
   //+------------------------------------------------------------------+
   bool ClosePosition(ulong ticket)
   {
      for(int i = 0; i < m_retryCount; i++)
      {
         if(m_trade.PositionClose(ticket))
         {
            if(m_trade.ResultRetcode() == TRADE_RETCODE_DONE)
            {
               PrintFormat("[INFO] Position closed: Ticket=%d", ticket);
               return true;
            }
         }

         PrintFormat("[WARN] Close attempt %d failed: %d - %s",
                     i + 1, m_trade.ResultRetcode(),
                     m_trade.ResultRetcodeDescription());

         if(i < m_retryCount - 1)
            Sleep(m_retryDelay);
      }

      PrintFormat("[ERROR] Failed to close position %d", ticket);
      return false;
   }

   //+------------------------------------------------------------------+
   //| Close All Positions for Symbol                                    |
   //+------------------------------------------------------------------+
   int CloseAllPositions(string symbol = "")
   {
      if(symbol == "") symbol = m_symbol;

      int closedCount = 0;

      // Close from newest to oldest
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
            PositionGetString(POSITION_SYMBOL) == symbol)
         {
            if(ClosePosition(ticket))
               closedCount++;
         }
      }

      if(closedCount > 0)
         PrintFormat("[INFO] Closed %d positions for %s", closedCount, symbol);

      return closedCount;
   }

   //+------------------------------------------------------------------+
   //| Close All EA Positions (All Symbols)                              |
   //+------------------------------------------------------------------+
   int CloseAllEAPositions()
   {
      int closedCount = 0;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         {
            if(ClosePosition(ticket))
               closedCount++;
         }
      }

      if(closedCount > 0)
         PrintFormat("[INFO] Closed all %d EA positions", closedCount);

      return closedCount;
   }

   //+------------------------------------------------------------------+
   //| Modify Position SL/TP                                             |
   //+------------------------------------------------------------------+
   bool ModifyPosition(ulong ticket, double newSL, double newTP)
   {
      for(int i = 0; i < m_retryCount; i++)
      {
         if(m_trade.PositionModify(ticket, newSL, newTP))
         {
            if(m_trade.ResultRetcode() == TRADE_RETCODE_DONE)
            {
               PrintFormat("[INFO] Position modified: Ticket=%d, SL=%.5f, TP=%.5f",
                           ticket, newSL, newTP);
               return true;
            }
         }

         PrintFormat("[WARN] Modify attempt %d failed: %d - %s",
                     i + 1, m_trade.ResultRetcode(),
                     m_trade.ResultRetcodeDescription());

         if(i < m_retryCount - 1)
            Sleep(m_retryDelay);
      }

      PrintFormat("[ERROR] Failed to modify position %d", ticket);
      return false;
   }

   //+------------------------------------------------------------------+
   //| Get Position Ticket by Index                                      |
   //+------------------------------------------------------------------+
   ulong GetPositionTicket(int index)
   {
      int count = 0;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
            PositionGetString(POSITION_SYMBOL) == m_symbol)
         {
            if(count == index)
               return ticket;
            count++;
         }
      }

      return 0;
   }

   //+------------------------------------------------------------------+
   //| Get Position Info                                                 |
   //+------------------------------------------------------------------+
   bool GetPositionInfo(ulong ticket, double& openPrice, double& sl,
                        double& tp, double& profit, double& lots)
   {
      if(!PositionSelectByTicket(ticket))
         return false;

      openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      sl = PositionGetDouble(POSITION_SL);
      tp = PositionGetDouble(POSITION_TP);
      profit = PositionGetDouble(POSITION_PROFIT);
      lots = PositionGetDouble(POSITION_VOLUME);

      return true;
   }

   //+------------------------------------------------------------------+
   //| Get Last Trade Result                                             |
   //+------------------------------------------------------------------+
   STradeResult GetLastResult()
   {
      return m_lastResult;
   }

   //+------------------------------------------------------------------+
   //| Check if Trade Context is Busy                                    |
   //+------------------------------------------------------------------+
   bool IsTradeContextBusy()
   {
      return !MQLInfoInteger(MQL_TRADE_ALLOWED);
   }

   //+------------------------------------------------------------------+
   //| Wait for Trade Context to be Free                                 |
   //+------------------------------------------------------------------+
   bool WaitForTradeContext(int maxWaitMS = 5000)
   {
      int waited = 0;
      int sleepInterval = 100;

      while(IsTradeContextBusy() && waited < maxWaitMS)
      {
         Sleep(sleepInterval);
         waited += sleepInterval;
      }

      return !IsTradeContextBusy();
   }

   //+------------------------------------------------------------------+
   //| Get CTrade Object Reference                                       |
   //+------------------------------------------------------------------+
   CTrade* GetTradeObject()
   {
      return GetPointer(m_trade);
   }

   //+------------------------------------------------------------------+
   //| Set Retry Parameters                                              |
   //+------------------------------------------------------------------+
   void SetRetryParams(int count, int delayMS)
   {
      m_retryCount = count;
      m_retryDelay = delayMS;
   }

   //+------------------------------------------------------------------+
   //| Check if Symbol is Tradeable                                      |
   //+------------------------------------------------------------------+
   bool IsSymbolTradeable()
   {
      // Check if trade is allowed
      if(SymbolInfoInteger(m_symbol, SYMBOL_TRADE_MODE) == SYMBOL_TRADE_MODE_DISABLED)
         return false;

      // Check if market is open
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      datetime from, to;
      if(!SymbolInfoSessionTrade(m_symbol, (ENUM_DAY_OF_WEEK)dt.day_of_week, 0, from, to))
         return false;

      return true;
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Open Positions                                       |
   //+------------------------------------------------------------------+
   void PrintOpenPositions()
   {
      Print("=== Open Positions ===");

      int count = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;

         if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
            PositionGetString(POSITION_SYMBOL) == m_symbol)
         {
            string type = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? "BUY" : "SELL";
            PrintFormat("Ticket: %d, Type: %s, Lots: %.2f, Profit: %.2f",
                        ticket, type,
                        PositionGetDouble(POSITION_VOLUME),
                        PositionGetDouble(POSITION_PROFIT));
            count++;
         }
      }

      if(count == 0)
         Print("No open positions");
   }
};

#endif // TRADE_MANAGER_MQH

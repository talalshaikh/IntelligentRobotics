//+------------------------------------------------------------------+
//|                                                    Utilities.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                               Helper Functions and Utilities     |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef UTILITIES_MQH
#define UTILITIES_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| CUtilities Class - Helper Functions                               |
//+------------------------------------------------------------------+
class CUtilities
{
private:
   string         m_symbol;
   ENUM_TIMEFRAMES m_timeframe;
   datetime       m_lastBarTime;
   int            m_logFileHandle;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CUtilities()
   {
      m_symbol = "";
      m_timeframe = PERIOD_CURRENT;
      m_lastBarTime = 0;
      m_logFileHandle = INVALID_HANDLE;
   }

   //+------------------------------------------------------------------+
   //| Destructor                                                        |
   //+------------------------------------------------------------------+
   ~CUtilities()
   {
      CloseLogFile();
   }

   //+------------------------------------------------------------------+
   //| Initialize with symbol and timeframe                              |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol, ENUM_TIMEFRAMES timeframe)
   {
      m_symbol = symbol;
      m_timeframe = timeframe;
      m_lastBarTime = iTime(m_symbol, m_timeframe, 0);

      if(InpLogTrades)
      {
         if(!OpenLogFile())
         {
            Print("[WARN] Could not open log file");
         }
      }

      return true;
   }

   //+------------------------------------------------------------------+
   //| Check for New Bar                                                 |
   //+------------------------------------------------------------------+
   bool IsNewBar()
   {
      datetime currentBarTime = iTime(m_symbol, m_timeframe, 0);

      if(currentBarTime != m_lastBarTime)
      {
         m_lastBarTime = currentBarTime;
         return true;
      }

      return false;
   }

   //+------------------------------------------------------------------+
   //| Get Current Bar Time                                              |
   //+------------------------------------------------------------------+
   datetime GetCurrentBarTime()
   {
      return iTime(m_symbol, m_timeframe, 0);
   }

   //+------------------------------------------------------------------+
   //| Check if Spread is Acceptable                                     |
   //+------------------------------------------------------------------+
   bool IsSpreadAcceptable()
   {
      double spread = (double)SymbolInfoInteger(m_symbol, SYMBOL_SPREAD);
      return (spread <= InpMaxSpreadPoints);
   }

   //+------------------------------------------------------------------+
   //| Get Current Spread in Points                                      |
   //+------------------------------------------------------------------+
   double GetSpreadPoints()
   {
      return (double)SymbolInfoInteger(m_symbol, SYMBOL_SPREAD);
   }

   //+------------------------------------------------------------------+
   //| Get Pip Value for Position Sizing                                 |
   //+------------------------------------------------------------------+
   double GetPipValue(double lots)
   {
      double tickValue = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_VALUE);
      double tickSize = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_SIZE);
      double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);

      if(tickSize == 0) return 0;

      return (point / tickSize) * tickValue * lots;
   }

   //+------------------------------------------------------------------+
   //| Normalize Lot Size to Symbol Requirements                         |
   //+------------------------------------------------------------------+
   double NormalizeLots(double lots)
   {
      double minLot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MIN);
      double maxLot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MAX);
      double lotStep = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_STEP);

      if(lotStep == 0) return minLot;

      lots = MathFloor(lots / lotStep) * lotStep;
      lots = MathMax(minLot, MathMin(maxLot, lots));

      return NormalizeDouble(lots, 2);
   }

   //+------------------------------------------------------------------+
   //| Normalize Price to Symbol Digits                                  |
   //+------------------------------------------------------------------+
   double NormalizePrice(double price)
   {
      int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
      return NormalizeDouble(price, digits);
   }

   //+------------------------------------------------------------------+
   //| Get Symbol Point Value                                            |
   //+------------------------------------------------------------------+
   double GetPoint()
   {
      return SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   }

   //+------------------------------------------------------------------+
   //| Get Symbol Digits                                                 |
   //+------------------------------------------------------------------+
   int GetDigits()
   {
      return (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
   }

   //+------------------------------------------------------------------+
   //| Get Current Ask Price                                             |
   //+------------------------------------------------------------------+
   double GetAsk()
   {
      return SymbolInfoDouble(m_symbol, SYMBOL_ASK);
   }

   //+------------------------------------------------------------------+
   //| Get Current Bid Price                                             |
   //+------------------------------------------------------------------+
   double GetBid()
   {
      return SymbolInfoDouble(m_symbol, SYMBOL_BID);
   }

   //+------------------------------------------------------------------+
   //| Convert Points to Price                                           |
   //+------------------------------------------------------------------+
   double PointsToPrice(double points)
   {
      return points * GetPoint();
   }

   //+------------------------------------------------------------------+
   //| Convert Price to Points                                           |
   //+------------------------------------------------------------------+
   double PriceToPoints(double price)
   {
      double point = GetPoint();
      if(point == 0) return 0;
      return price / point;
   }

   //+------------------------------------------------------------------+
   //| Get Day of Week (1=Monday, 5=Friday)                              |
   //+------------------------------------------------------------------+
   int GetDayOfWeek()
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      return dt.day_of_week;
   }

   //+------------------------------------------------------------------+
   //| Get Current Hour (Broker Time)                                    |
   //+------------------------------------------------------------------+
   int GetCurrentHour()
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      return dt.hour;
   }

   //+------------------------------------------------------------------+
   //| Get Current Hour in GMT                                           |
   //+------------------------------------------------------------------+
   int GetCurrentHourGMT()
   {
      int brokerHour = GetCurrentHour();
      int gmtHour = brokerHour - InpGMTOffset;

      if(gmtHour < 0) gmtHour += 24;
      if(gmtHour >= 24) gmtHour -= 24;

      return gmtHour;
   }

   //+------------------------------------------------------------------+
   //| Check if Market is Open                                           |
   //+------------------------------------------------------------------+
   bool IsMarketOpen()
   {
      datetime serverTime = TimeCurrent();
      MqlDateTime dt;
      TimeToStruct(serverTime, dt);

      // Weekend check (Saturday=6, Sunday=0)
      if(dt.day_of_week == 0 || dt.day_of_week == 6)
         return false;

      return true;
   }

   //+------------------------------------------------------------------+
   //| Calculate Stop Level in Points                                    |
   //+------------------------------------------------------------------+
   double GetMinStopLevel()
   {
      long stopLevel = SymbolInfoInteger(m_symbol, SYMBOL_TRADE_STOPS_LEVEL);
      return (double)stopLevel;
   }

   //+------------------------------------------------------------------+
   //| Validate Stop Loss Distance                                       |
   //+------------------------------------------------------------------+
   bool ValidateStopLevel(double slDistance)
   {
      double minStop = GetMinStopLevel();
      double spread = GetSpreadPoints();

      // SL must be at least min stop level + spread
      return (slDistance >= (minStop + spread));
   }

   //+------------------------------------------------------------------+
   //| Open Log File                                                     |
   //+------------------------------------------------------------------+
   bool OpenLogFile()
   {
      string filename = LOG_FILE_PREFIX + m_symbol + "_" +
                        TimeToString(TimeCurrent(), TIME_DATE) + ".log";

      m_logFileHandle = FileOpen(filename, FILE_WRITE | FILE_TXT | FILE_SHARE_READ);

      if(m_logFileHandle == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Cannot open log file: %s", filename);
         return false;
      }

      // Write header
      FileWriteString(m_logFileHandle, "=== Mean Reversion EA Log ===\n");
      FileWriteString(m_logFileHandle, "Symbol: " + m_symbol + "\n");
      FileWriteString(m_logFileHandle, "Started: " + TimeToString(TimeCurrent()) + "\n");
      FileWriteString(m_logFileHandle, "================================\n\n");

      return true;
   }

   //+------------------------------------------------------------------+
   //| Close Log File                                                    |
   //+------------------------------------------------------------------+
   void CloseLogFile()
   {
      if(m_logFileHandle != INVALID_HANDLE)
      {
         FileClose(m_logFileHandle);
         m_logFileHandle = INVALID_HANDLE;
      }
   }

   //+------------------------------------------------------------------+
   //| Write to Log File                                                 |
   //+------------------------------------------------------------------+
   void WriteLog(string message)
   {
      if(m_logFileHandle != INVALID_HANDLE)
      {
         string logEntry = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) +
                           " | " + message + "\n";
         FileWriteString(m_logFileHandle, logEntry);
         FileFlush(m_logFileHandle);
      }

      if(InpDebugMode)
      {
         Print(message);
      }
   }

   //+------------------------------------------------------------------+
   //| Log Trade Entry                                                   |
   //+------------------------------------------------------------------+
   void LogTradeEntry(ENUM_SIGNAL signal, double price, double sl, double tp, double lots)
   {
      string direction = (signal == SIGNAL_BUY) ? "BUY" : "SELL";
      string message = StringFormat("%s Entry: Price=%.5f, SL=%.5f, TP=%.5f, Lots=%.2f",
                                    direction, price, sl, tp, lots);
      WriteLog(message);
   }

   //+------------------------------------------------------------------+
   //| Log Trade Exit                                                    |
   //+------------------------------------------------------------------+
   void LogTradeExit(ulong ticket, double profit, ENUM_TRADE_REASON reason)
   {
      string reasonStr = "";
      switch(reason)
      {
         case REASON_SL_HIT:        reasonStr = "Stop Loss"; break;
         case REASON_TP_HIT:        reasonStr = "Take Profit"; break;
         case REASON_FRIDAY_CLOSE:  reasonStr = "Friday Close"; break;
         case REASON_DRIFT_STOP:    reasonStr = "Drift Detected"; break;
         case REASON_MANUAL_CLOSE:  reasonStr = "Manual"; break;
         default:                   reasonStr = "Unknown"; break;
      }

      string message = StringFormat("Exit #%d: Profit=%.2f, Reason=%s",
                                    ticket, profit, reasonStr);
      WriteLog(message);
   }

   //+------------------------------------------------------------------+
   //| Log Signal Skipped                                                |
   //+------------------------------------------------------------------+
   void LogSignalSkipped(ENUM_SIGNAL signal, string reason)
   {
      string direction = (signal == SIGNAL_BUY) ? "BUY" : "SELL";
      string message = StringFormat("%s Signal Skipped: %s", direction, reason);
      WriteLog(message);
   }

   //+------------------------------------------------------------------+
   //| Get Deinitialization Reason String                                |
   //+------------------------------------------------------------------+
   string GetDeinitReasonString(int reason)
   {
      switch(reason)
      {
         case REASON_PROGRAM:     return "Expert removed from chart";
         case REASON_REMOVE:      return "Expert removed";
         case REASON_RECOMPILE:   return "Expert recompiled";
         case REASON_CHARTCHANGE: return "Symbol or timeframe changed";
         case REASON_CHARTCLOSE:  return "Chart closed";
         case REASON_PARAMETERS:  return "Parameters changed";
         case REASON_ACCOUNT:     return "Account changed";
         case REASON_TEMPLATE:    return "Template applied";
         case REASON_INITFAILED:  return "Init failed";
         case REASON_CLOSE:       return "Terminal closed";
         default:                 return "Unknown reason";
      }
   }

   //+------------------------------------------------------------------+
   //| Format Currency Value                                             |
   //+------------------------------------------------------------------+
   string FormatCurrency(double value)
   {
      string currency = AccountInfoString(ACCOUNT_CURRENCY);
      return StringFormat("%.2f %s", value, currency);
   }

   //+------------------------------------------------------------------+
   //| Format Percentage                                                 |
   //+------------------------------------------------------------------+
   string FormatPercent(double value)
   {
      return StringFormat("%.2f%%", value);
   }

   //+------------------------------------------------------------------+
   //| Generate Simple Hash for Parameters (for tracking)                |
   //+------------------------------------------------------------------+
   string GenerateParamsHash()
   {
      string params = StringFormat("%d_%.2f_%d_%d_%d_%.2f_%.2f",
                                   InpBBPeriod, InpBBDeviation,
                                   InpRSIPeriod, InpRSIOversold, InpRSIOverbought,
                                   InpRiskRewardRatio, InpATRMultiplier);

      // Simple hash based on string
      ulong hash = 0;
      for(int i = 0; i < StringLen(params); i++)
      {
         hash = hash * 31 + StringGetCharacter(params, i);
      }

      return IntegerToString(hash);
   }
};

#endif // UTILITIES_MQH

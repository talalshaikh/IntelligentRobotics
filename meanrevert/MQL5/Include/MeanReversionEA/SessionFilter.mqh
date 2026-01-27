//+------------------------------------------------------------------+
//|                                                SessionFilter.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                               Trading Session Time Management    |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef SESSION_FILTER_MQH
#define SESSION_FILTER_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| Session Type Enumeration                                          |
//+------------------------------------------------------------------+
enum ENUM_SESSION
{
   SESSION_NONE     = 0,   // No active session
   SESSION_ASIAN    = 1,   // Asian session (not used currently)
   SESSION_LONDON   = 2,   // London session
   SESSION_NEWYORK  = 3,   // New York session
   SESSION_OVERLAP  = 4    // London/NY overlap
};

//+------------------------------------------------------------------+
//| CSessionFilter Class                                              |
//+------------------------------------------------------------------+
class CSessionFilter
{
private:
   int   m_gmtOffset;        // Broker GMT offset

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CSessionFilter()
   {
      m_gmtOffset = InpGMTOffset;
   }

   //+------------------------------------------------------------------+
   //| Set GMT Offset                                                    |
   //+------------------------------------------------------------------+
   void SetGMTOffset(int offset)
   {
      m_gmtOffset = offset;
   }

   //+------------------------------------------------------------------+
   //| Get Current Hour in GMT                                           |
   //+------------------------------------------------------------------+
   int GetCurrentHourGMT()
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);

      int gmtHour = dt.hour - m_gmtOffset;

      // Handle wrap-around
      if(gmtHour < 0) gmtHour += 24;
      if(gmtHour >= 24) gmtHour -= 24;

      return gmtHour;
   }

   //+------------------------------------------------------------------+
   //| Check if Currently in London Session                              |
   //+------------------------------------------------------------------+
   bool IsLondonSession()
   {
      if(!InpUseLondonSession) return false;

      int gmtHour = GetCurrentHourGMT();

      // Handle sessions that don't wrap around midnight
      if(InpLondonStartHour < InpLondonEndHour)
      {
         return (gmtHour >= InpLondonStartHour && gmtHour < InpLondonEndHour);
      }
      else // Session wraps around midnight
      {
         return (gmtHour >= InpLondonStartHour || gmtHour < InpLondonEndHour);
      }
   }

   //+------------------------------------------------------------------+
   //| Check if Currently in New York Session                            |
   //+------------------------------------------------------------------+
   bool IsNewYorkSession()
   {
      if(!InpUseNewYorkSession) return false;

      int gmtHour = GetCurrentHourGMT();

      // Handle sessions that don't wrap around midnight
      if(InpNewYorkStartHour < InpNewYorkEndHour)
      {
         return (gmtHour >= InpNewYorkStartHour && gmtHour < InpNewYorkEndHour);
      }
      else // Session wraps around midnight
      {
         return (gmtHour >= InpNewYorkStartHour || gmtHour < InpNewYorkEndHour);
      }
   }

   //+------------------------------------------------------------------+
   //| Check if in London/NY Overlap (Most Liquid Period)                |
   //+------------------------------------------------------------------+
   bool IsOverlapSession()
   {
      return (IsLondonSession() && IsNewYorkSession());
   }

   //+------------------------------------------------------------------+
   //| Check if Within Any Allowed Trading Session                       |
   //+------------------------------------------------------------------+
   bool IsWithinTradingHours()
   {
      // At least one session must be enabled
      if(!InpUseLondonSession && !InpUseNewYorkSession)
         return true;  // No filter if both disabled

      return (IsLondonSession() || IsNewYorkSession());
   }

   //+------------------------------------------------------------------+
   //| Get Current Active Session                                        |
   //+------------------------------------------------------------------+
   ENUM_SESSION GetCurrentSession()
   {
      if(IsOverlapSession())
         return SESSION_OVERLAP;
      if(IsLondonSession())
         return SESSION_LONDON;
      if(IsNewYorkSession())
         return SESSION_NEWYORK;

      return SESSION_NONE;
   }

   //+------------------------------------------------------------------+
   //| Get Session Name String                                           |
   //+------------------------------------------------------------------+
   string GetSessionName()
   {
      switch(GetCurrentSession())
      {
         case SESSION_LONDON:   return "London";
         case SESSION_NEWYORK:  return "New York";
         case SESSION_OVERLAP:  return "London/NY Overlap";
         case SESSION_ASIAN:    return "Asian";
         default:               return "None";
      }
   }

   //+------------------------------------------------------------------+
   //| Check if Friday Close Time                                        |
   //+------------------------------------------------------------------+
   bool IsFridayCloseTime()
   {
      if(!InpCloseOnFriday) return false;

      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);

      // Friday = 5
      if(dt.day_of_week != 5) return false;

      int gmtHour = GetCurrentHourGMT();

      return (gmtHour >= InpFridayCloseHour);
   }

   //+------------------------------------------------------------------+
   //| Check if Weekend                                                  |
   //+------------------------------------------------------------------+
   bool IsWeekend()
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);

      // Saturday = 6, Sunday = 0
      return (dt.day_of_week == 0 || dt.day_of_week == 6);
   }

   //+------------------------------------------------------------------+
   //| Check if Monday (Potential Gap Risk)                              |
   //+------------------------------------------------------------------+
   bool IsMonday()
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      return (dt.day_of_week == 1);
   }

   //+------------------------------------------------------------------+
   //| Check if NFP Day (First Friday of Month)                          |
   //+------------------------------------------------------------------+
   bool IsNFPDay()
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);

      // Must be Friday
      if(dt.day_of_week != 5) return false;

      // Must be in first week (day 1-7)
      return (dt.day <= 7);
   }

   //+------------------------------------------------------------------+
   //| Get Hours Until Session Open                                      |
   //+------------------------------------------------------------------+
   int HoursUntilLondonOpen()
   {
      int gmtHour = GetCurrentHourGMT();

      if(gmtHour < InpLondonStartHour)
         return InpLondonStartHour - gmtHour;
      else
         return (24 - gmtHour) + InpLondonStartHour;
   }

   //+------------------------------------------------------------------+
   //| Get Hours Until Session Close                                     |
   //+------------------------------------------------------------------+
   int HoursUntilLondonClose()
   {
      int gmtHour = GetCurrentHourGMT();

      if(!IsLondonSession()) return -1;

      if(gmtHour < InpLondonEndHour)
         return InpLondonEndHour - gmtHour;
      else
         return (24 - gmtHour) + InpLondonEndHour;
   }

   //+------------------------------------------------------------------+
   //| Get Minutes Until Next Session                                    |
   //+------------------------------------------------------------------+
   int MinutesUntilNextSession()
   {
      if(IsWithinTradingHours()) return 0;

      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);

      int gmtHour = GetCurrentHourGMT();
      int minutesFromHour = dt.min;

      // Find next session start
      int hoursToLondon = 0;
      int hoursToNY = 0;

      if(InpUseLondonSession)
      {
         if(gmtHour < InpLondonStartHour)
            hoursToLondon = InpLondonStartHour - gmtHour;
         else
            hoursToLondon = (24 - gmtHour) + InpLondonStartHour;
      }
      else
      {
         hoursToLondon = 999;
      }

      if(InpUseNewYorkSession)
      {
         if(gmtHour < InpNewYorkStartHour)
            hoursToNY = InpNewYorkStartHour - gmtHour;
         else
            hoursToNY = (24 - gmtHour) + InpNewYorkStartHour;
      }
      else
      {
         hoursToNY = 999;
      }

      int hoursToNext = MathMin(hoursToLondon, hoursToNY);

      return (hoursToNext * 60) - minutesFromHour;
   }

   //+------------------------------------------------------------------+
   //| Get Session Info String                                           |
   //+------------------------------------------------------------------+
   string GetSessionInfo()
   {
      string info = "";

      info += StringFormat("Current GMT Hour: %d\n", GetCurrentHourGMT());
      info += StringFormat("Active Session: %s\n", GetSessionName());
      info += StringFormat("Trading Allowed: %s\n", IsWithinTradingHours() ? "Yes" : "No");

      if(InpUseLondonSession)
         info += StringFormat("London (%d:00-%d:00 GMT): %s\n",
                              InpLondonStartHour, InpLondonEndHour,
                              IsLondonSession() ? "ACTIVE" : "Inactive");

      if(InpUseNewYorkSession)
         info += StringFormat("New York (%d:00-%d:00 GMT): %s\n",
                              InpNewYorkStartHour, InpNewYorkEndHour,
                              IsNewYorkSession() ? "ACTIVE" : "Inactive");

      if(IsFridayCloseTime())
         info += "*** FRIDAY CLOSE TIME ***\n";

      return info;
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Session Status                                       |
   //+------------------------------------------------------------------+
   void PrintSessionStatus()
   {
      Print("=== Session Filter Status ===");
      PrintFormat("Broker Time: %s", TimeToString(TimeCurrent()));
      PrintFormat("GMT Hour: %d (Offset: %d)", GetCurrentHourGMT(), m_gmtOffset);
      PrintFormat("Active Session: %s", GetSessionName());
      PrintFormat("London Session: %s", IsLondonSession() ? "Yes" : "No");
      PrintFormat("New York Session: %s", IsNewYorkSession() ? "Yes" : "No");
      PrintFormat("Overlap: %s", IsOverlapSession() ? "Yes" : "No");
      PrintFormat("Trading Allowed: %s", IsWithinTradingHours() ? "Yes" : "No");
      PrintFormat("Friday Close: %s", IsFridayCloseTime() ? "Yes" : "No");
      PrintFormat("Weekend: %s", IsWeekend() ? "Yes" : "No");
   }
};

#endif // SESSION_FILTER_MQH

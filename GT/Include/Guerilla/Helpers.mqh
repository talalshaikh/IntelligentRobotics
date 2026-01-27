#ifndef GUERILLA_INCLUDE_HELPERS_MQH
#define GUERILLA_INCLUDE_HELPERS_MQH

#include <Guerilla\GuerillaCore.mqh>

//--- internal prototypes
bool  ParseTimeString(const string timeText,int &minutes);

//--- timing --------------------------------------------------------
bool  IsNewBar();
bool  IsWithinTradingHours();

//--- price/market utilities ---------------------------------------
double GetPipSize();
double PipsToPrice(const double pips);
double PriceToPips(const double priceDistance);
double GetCurrentSpreadPips();
bool   IsSpreadAcceptable();

//+------------------------------------------------------------------+
//| Implementation                                                   |
//+------------------------------------------------------------------+
bool ParseTimeString(const string timeText,int &minutes)
  {
   minutes=0;
   if(StringLen(timeText)<4)
      return(false);

   string hourStr=StringSubstr(timeText,0,2);
   string minuteStr=StringSubstr(timeText,3,2);

   int hour=(int)StringToInteger(hourStr);
   int minute=(int)StringToInteger(minuteStr);
   if(hour<0 || hour>23 || minute<0 || minute>59)
      return(false);

   minutes=hour*60+minute;
   return(true);
  }

bool IsNewBar()
  {
   static datetime lastBarTime=0;
   datetime currentBarTime=iTime(_Symbol,_Period,0);

   if(currentBarTime!=lastBarTime)
     {
      lastBarTime=currentBarTime;
      return(true);
     }
   return(false);
  }

bool IsWithinTradingHours()
  {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(),dt);

   int startMinutes=0,endMinutes=0;
   bool startOk=ParseTimeString(Start_Hour,startMinutes);
   bool endOk=ParseTimeString(End_Hour,endMinutes);

   int currentMinutes=dt.hour*60+dt.min;

   if(Close_On_Friday && dt.day_of_week==5 && endOk && currentMinutes>=endMinutes)
      return(false);

   if(!startOk || !endOk)
      return(true); // default to active if parsing failed

   if(startMinutes==endMinutes)
      return(true); // full day

   if(startMinutes<endMinutes)
      return(currentMinutes>=startMinutes && currentMinutes<endMinutes);

   // Overnight session (e.g. 22:00 to 06:00)
   return(currentMinutes>=startMinutes || currentMinutes<endMinutes);
  }

double GetPipSize()
  {
   int digits=(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   double point=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
   return((digits==3 || digits==5)?10.0*point:point);
  }

double PipsToPrice(const double pips)
  {
   return(pips*GetPipSize());
  }

double PriceToPips(const double priceDistance)
  {
   double pipSize=GetPipSize();
   if(pipSize<=0.0)
      return(0.0);
   return(priceDistance/pipSize);
  }

double GetCurrentSpreadPips()
  {
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   return(PriceToPips(ask-bid));
  }

bool IsSpreadAcceptable()
  {
   return(GetCurrentSpreadPips()<=Max_Spread_Pips);
  }

#endif // GUERILLA_INCLUDE_HELPERS_MQH

#ifndef GUERILLA_INCLUDE_RISKMANAGER_MQH
#define GUERILLA_INCLUDE_RISKMANAGER_MQH

#include <Guerilla\GuerillaCore.mqh>
#include <Guerilla\Helpers.mqh>

bool   IsPortfolioRiskFree();
bool   CanTrade();
int    CountMyPositions();
double CalculateLotSize(const double slPips);

//+------------------------------------------------------------------+
//| Validate whether every managed position is risk-free             |
//+------------------------------------------------------------------+
bool IsPortfolioRiskFree()
  {
   const int total=PositionsTotal();
   if(total<=0)
      return(true);

   const double breakEvenBuffer=PipsToPrice(BreakEven_Buffer_Pips);

   for(int i=total-1; i>=0; --i)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket<=0)
         continue;

      const string symbol=PositionGetString(POSITION_SYMBOL);
      if(symbol!=_Symbol)
         continue;

      const long magic=PositionGetInteger(POSITION_MAGIC);
      if(magic!=Bomb_Magic && magic!=Bullet_Magic)
         continue;

      const ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      const double entryPrice=PositionGetDouble(POSITION_PRICE_OPEN);
      const double stopLoss=PositionGetDouble(POSITION_SL);

      if(type==POSITION_TYPE_BUY)
        {
         const double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
         if(bid<=entryPrice+breakEvenBuffer || stopLoss<entryPrice)
            return(false);
        }
      else if(type==POSITION_TYPE_SELL)
        {
         const double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
         if(ask>=entryPrice-breakEvenBuffer || stopLoss>entryPrice)
            return(false);
        }
     }

   return(true);
  }

//+------------------------------------------------------------------+
//| Gatekeeper for stacking new trades                               |
//+------------------------------------------------------------------+
bool CanTrade()
  {
   if(CountMyPositions()>=Max_Open_Positions)
      return(false);

   if(!IsWithinTradingHours())
      return(false);

   if(!IsSpreadAcceptable())
      return(false);

   if(!IsPortfolioRiskFree())
     {
      Print("Stacking Denied: Risk still active");
      return(false);
     }

   return(true);
  }

//+------------------------------------------------------------------+
//| Count Bomb/Bullet positions on the current symbol                |
//+------------------------------------------------------------------+
int CountMyPositions()
  {
   int count=0;
   const int total=PositionsTotal();

   for(int i=total-1; i>=0; --i)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket<=0)
         continue;

      const string symbol=PositionGetString(POSITION_SYMBOL);
      if(symbol!=_Symbol)
         continue;

      const long magic=PositionGetInteger(POSITION_MAGIC);
      if(magic==Bomb_Magic || magic==Bullet_Magic)
         count++;
     }

   return(count);
  }

//+------------------------------------------------------------------+
//| Risk-based lot size calculator                                   |
//+------------------------------------------------------------------+
double CalculateLotSize(const double slPips)
  {
   const double minLot=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   const double maxLotRaw=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   const double lotStep=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);

   if(slPips<=0.0)
      return(minLot);

   const double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   const double riskAmount=equity*(Risk_Percent/100.0);

   const double tickValue=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE);
   const double tickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);

   if(tickValue<=0.0 || tickSize<=0.0)
      return(minLot);

   const double pipValuePerLot=(GetPipSize()/tickSize)*tickValue;
   if(pipValuePerLot<=0.0)
      return(minLot);

   const double stopLossValue=slPips*pipValuePerLot;
   if(stopLossValue<=0.0)
      return(minLot);

   double lots=riskAmount/stopLossValue;

   if(lotStep>0.0)
      lots=MathFloor(lots/lotStep)*lotStep;

   double maxLot=maxLotRaw;
   if(maxLot<=0.0 || maxLot<minLot)
      maxLot=minLot;

   lots=MathMax(minLot,MathMin(maxLot,lots));

#ifdef SYMBOL_VOLUME_DIGITS
   int volumeDigits=(int)SymbolInfoInteger(_Symbol,SYMBOL_VOLUME_DIGITS);
#else
   int volumeDigits=2;
#endif
   if(volumeDigits<=0)
      volumeDigits=2;

   return(NormalizeDouble(lots,volumeDigits));
  }

#endif // GUERILLA_INCLUDE_RISKMANAGER_MQH

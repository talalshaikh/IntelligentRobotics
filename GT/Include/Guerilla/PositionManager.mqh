#ifndef GUERILLA_INCLUDE_POSITIONMANAGER_MQH
#define GUERILLA_INCLUDE_POSITIONMANAGER_MQH

#include <Guerilla\GuerillaCore.mqh>
#include <Guerilla\Helpers.mqh>
#include <Guerilla\MarketStructure.mqh>
#include <Guerilla\RiskManager.mqh>

//+------------------------------------------------------------------+
//| Trailing stop engine driven by confirmed swings                  |
//+------------------------------------------------------------------+
void UnifiedTrailingStop()
  {
   static datetime lastTrailBar=0;
   const datetime currentBar=iTime(_Symbol,_Period,0);
   if(currentBar==0 || currentBar==lastTrailBar)
      return;

   lastTrailBar=currentBar;

   if(g_fractalsHandle==INVALID_HANDLE)
      return;

   double upper[3],lower[3];
   ArraySetAsSeries(upper,true);
   ArraySetAsSeries(lower,true);

   if(CopyBuffer(g_fractalsHandle,0,0,3,upper)!=3)
      return;
   if(CopyBuffer(g_fractalsHandle,1,0,3,lower)!=3)
      return;

   const double swingHigh=upper[2];
   const double swingLow=lower[2];
   const bool hasSellTrail=(swingHigh!=EMPTY_VALUE && swingHigh>0.0);
   const bool hasBuyTrail=(swingLow!=EMPTY_VALUE && swingLow>0.0);

   if(!hasSellTrail && !hasBuyTrail)
      return;

   const double safetyBuffer=MathMax(PipsToPrice(Spread_Buffer_Pips),SymbolInfoDouble(_Symbol,SYMBOL_POINT));
   const int total=PositionsTotal();

   for(int i=total-1; i>=0; --i)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0)
         continue;

      const string symbol=PositionGetString(POSITION_SYMBOL);
      if(symbol!=_Symbol)
         continue;

      const long magic=PositionGetInteger(POSITION_MAGIC);
      if(magic!=Bomb_Magic && magic!=Bullet_Magic)
         continue;

      const ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      const double currentSL=PositionGetDouble(POSITION_SL);
      const double tp=PositionGetDouble(POSITION_TP);

      if(type==POSITION_TYPE_BUY && hasBuyTrail)
        {
         const double newSL=swingLow;
         if(newSL<=0.0)
            continue;
         if(currentSL>0.0 && newSL<=currentSL)
            continue;

         const double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
         if(newSL>=bid-safetyBuffer)
           {
            Print("Trailing BUY #",ticket," skipped: SL too close to bid");
            continue;
           }

         if(!trade.PositionModify(ticket,newSL,tp))
           {
            Print("Trailing BUY #",ticket," failed. Retcode:",trade.ResultRetcode(),
                  " ",trade.ResultRetcodeDescription());
            continue;
           }

         Print("Trailing BUY #",ticket," -> SL ",DoubleToString(newSL,_Digits),
               " (swing low)");
        }
      else if(type==POSITION_TYPE_SELL && hasSellTrail)
        {
         const double newSL=swingHigh;
         if(newSL<=0.0)
            continue;
         if(currentSL>0.0 && newSL>=currentSL)
            continue;

         const double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
         if(newSL<=ask+safetyBuffer)
           {
            Print("Trailing SELL #",ticket," skipped: SL too close to ask");
            continue;
           }

         if(!trade.PositionModify(ticket,newSL,tp))
           {
            Print("Trailing SELL #",ticket," failed. Retcode:",trade.ResultRetcode(),
                  " ",trade.ResultRetcodeDescription());
            continue;
           }

         Print("Trailing SELL #",ticket," -> SL ",DoubleToString(newSL,_Digits),
               " (swing high)");
        }
     }
  }

//+------------------------------------------------------------------+
//| Pending order invalidation and orphan cleanup                    |
//+------------------------------------------------------------------+
void ManagePendingOrders()
  {
   const int total=OrdersTotal();
   if(total<=0)
      return;

   const double invalidationDistance=PipsToPrice(Limit_Invalidation_Pips);
   const bool portfolioRiskFree=IsPortfolioRiskFree();

   for(int i=total-1; i>=0; --i)
     {
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)
         continue;

      if(!OrderSelect(ticket))
         continue;

      const string symbol=OrderGetString(ORDER_SYMBOL);
      if(symbol!=_Symbol)
         continue;

      const long magic=OrderGetInteger(ORDER_MAGIC);
      if(magic!=Bomb_Magic && magic!=Bullet_Magic)
         continue;

      const ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(type!=ORDER_TYPE_BUY_LIMIT && type!=ORDER_TYPE_SELL_LIMIT)
         continue;

      const double orderPrice=OrderGetDouble(ORDER_PRICE_OPEN);

      bool shouldDelete=false;
      string reason="";

      if(magic==Bullet_Magic && !portfolioRiskFree)
        {
         shouldDelete=true;
         reason="portfolio no longer risk-free";
        }

      if(!shouldDelete && invalidationDistance>0.0)
        {
         if(type==ORDER_TYPE_BUY_LIMIT)
           {
            const double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
            const double distance=orderPrice-bid;
            if(distance>invalidationDistance)
              {
               shouldDelete=true;
               reason=StringFormat("price dropped %.1f pips below entry",PriceToPips(distance));
              }
           }
         else if(type==ORDER_TYPE_SELL_LIMIT)
           {
            const double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
            const double distance=ask-orderPrice;
            if(distance>invalidationDistance)
              {
               shouldDelete=true;
               reason=StringFormat("price rose %.1f pips above entry",PriceToPips(distance));
              }
           }
        }

      if(!shouldDelete)
         continue;

      if(!trade.OrderDelete(ticket))
        {
         Print("OrderDelete failed for #",ticket," (",reason,") Retcode:",trade.ResultRetcode(),
               " ",trade.ResultRetcodeDescription());
        }
      else
        {
         Print("Pending order #",ticket," deleted: ",reason);
        }
     }
  }

#endif // GUERILLA_INCLUDE_POSITIONMANAGER_MQH

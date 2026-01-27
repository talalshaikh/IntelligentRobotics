#ifndef GUERILLA_INCLUDE_BULLETSTRATEGY_MQH
#define GUERILLA_INCLUDE_BULLETSTRATEGY_MQH

#include <Guerilla\GuerillaCore.mqh>
#include <Guerilla\Helpers.mqh>
#include <Guerilla\MarketStructure.mqh>
#include <Guerilla\RiskManager.mqh>

//+------------------------------------------------------------------+
//| Validate wick exhaustion nature                                  |
//+------------------------------------------------------------------+
bool CheckWickNature(const int direction)
  {
   if(direction!=1 && direction!=-1)
      return(false);

   const int lookback=MathMax(1,Nature_Lookback);
   const int requiredMatches=MathMax(1,Nature_Count);

   MqlRates rates[];
   ArraySetAsSeries(rates,true);
   const int copied=CopyRates(_Symbol,_Period,1,lookback,rates);
   if(copied<lookback)
     {
      Print("Bullet wick scan skipped: insufficient history. Error:",GetLastError());
      return(false);
     }

   int matchCount=0;
   for(int i=0; i<lookback; ++i)
     {
      const double open=rates[i].open;
      const double close=rates[i].close;
      const double high=rates[i].high;
      const double low=rates[i].low;

      double body=MathAbs(close-open);
      body=MathMax(body,_Point); // prevent zero-division on doji candles

      const double upperWick=MathMax(0.0,high-MathMax(open,close));
      const double lowerWick=MathMax(0.0,MathMin(open,close)-low);

      if(direction==1)
        {
         if(lowerWick>=Wick_Ratio*body)
            matchCount++;
        }
      else
        {
         if(upperWick>=Wick_Ratio*body)
            matchCount++;
        }
     }

   if(matchCount>=requiredMatches)
     {
      PrintFormat("Bullet Nature Confirmed: %d/%d bars (%s wicks)",
                  matchCount,lookback,(direction==1)?"lower":"upper");
      return(true);
     }

   return(false);
  }

//+------------------------------------------------------------------+
//| Bullet signal description                                        |
//+------------------------------------------------------------------+
struct BulletSignal
  {
   bool   valid;
   int    direction;    // 1=BUY, -1=SELL
   double limitPrice;
   double sl;
   double lots;
  };

//+------------------------------------------------------------------+
//| Detect breakout + exhaustion for Bullet setup                    |
//+------------------------------------------------------------------+
BulletSignal CheckBulletSignal()
  {
   BulletSignal signal={false,0,0.0,0.0,0.0};

   MqlRates rates[];
   ArraySetAsSeries(rates,true);
   if(CopyRates(_Symbol,_Period,1,1,rates)!=1)
     {
      Print("Bullet Signal skipped: unable to read bar data. Error:",GetLastError());
      return(signal);
     }

   const double close=rates[0].close;
   const double swingHigh=GetSwingHigh(Structure_Lookback);
   const double swingLow=GetSwingLow(Structure_Lookback);
   const double spreadBuffer=PipsToPrice(Spread_Buffer_Pips);
   int digits=(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   if(digits<=0)
      digits=_Digits;

   //--- BUY LIMIT scenario: price closed above swing high and shows lower wicks
   if(swingHigh>0.0 && close>swingHigh && CheckWickNature(1))
     {
      if(swingLow<=0.0)
        {
         Print("Bullet Buy skipped: protective swing low missing");
         return(signal);
        }

      const double limitPrice=NormalizeDouble(swingHigh,digits);
      const double stopLoss=NormalizeDouble(swingLow-spreadBuffer,digits);

      if(stopLoss>=limitPrice)
        {
         Print("Bullet Buy skipped: SL not below limit price");
         return(signal);
        }

      const double stopPips=PriceToPips(limitPrice-stopLoss);
      if(stopPips<=0.0)
        {
         Print("Bullet Buy skipped: invalid stop distance");
         return(signal);
        }
      if(stopPips>Max_Stop_Pips)
        {
         PrintFormat("Bullet Buy skipped: SL %.1f > Max %.1f",stopPips,Max_Stop_Pips);
         return(signal);
        }

      const double lots=CalculateLotSize(stopPips);
      if(lots<=0.0)
        {
         Print("Bullet Buy skipped: lot size invalid");
         return(signal);
        }

      signal.valid=true;
      signal.direction=1;
      signal.limitPrice=limitPrice;
      signal.sl=stopLoss;
      signal.lots=lots;
      PrintFormat("Bullet Buy setup: limit %.5f SL %.5f risk %.1f pips",limitPrice,stopLoss,stopPips);
     }
   //--- SELL LIMIT scenario: price closed below swing low and shows upper wicks
   else if(swingLow>0.0 && close<swingLow && CheckWickNature(-1))
     {
      if(swingHigh<=0.0)
        {
         Print("Bullet Sell skipped: protective swing high missing");
         return(signal);
        }

      const double limitPrice=NormalizeDouble(swingLow,digits);
      const double stopLoss=NormalizeDouble(swingHigh+spreadBuffer,digits);

      if(stopLoss<=limitPrice)
        {
         Print("Bullet Sell skipped: SL not above limit price");
         return(signal);
        }

      const double stopPips=PriceToPips(stopLoss-limitPrice);
      if(stopPips<=0.0)
        {
         Print("Bullet Sell skipped: invalid stop distance");
         return(signal);
        }
      if(stopPips>Max_Stop_Pips)
        {
         PrintFormat("Bullet Sell skipped: SL %.1f > Max %.1f",stopPips,Max_Stop_Pips);
         return(signal);
        }

      const double lots=CalculateLotSize(stopPips);
      if(lots<=0.0)
        {
         Print("Bullet Sell skipped: lot size invalid");
         return(signal);
        }

      signal.valid=true;
      signal.direction=-1;
      signal.limitPrice=limitPrice;
      signal.sl=stopLoss;
      signal.lots=lots;
      PrintFormat("Bullet Sell setup: limit %.5f SL %.5f risk %.1f pips",limitPrice,stopLoss,stopPips);
     }

   return(signal);
  }

//+------------------------------------------------------------------+
//| Execute Bullet pending order                                     |
//+------------------------------------------------------------------+
bool ExecuteBullet(BulletSignal &signal)
  {
   if(!signal.valid || signal.lots<=0.0)
      return(false);

   int digits=(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   if(digits<=0)
      digits=_Digits;

   const double limitPrice=NormalizeDouble(signal.limitPrice,digits);
   const double stopLoss=NormalizeDouble(signal.sl,digits);

   trade.SetExpertMagicNumber(Bullet_Magic);

   bool sent=false;
   if(signal.direction==1)
     {
      sent=trade.BuyLimit(signal.lots,limitPrice,_Symbol,stopLoss,0.0,ORDER_TIME_GTC,0,"Bullet");
     }
   else if(signal.direction==-1)
     {
      sent=trade.SellLimit(signal.lots,limitPrice,_Symbol,stopLoss,0.0,ORDER_TIME_GTC,0,"Bullet");
     }
   else
     {
      trade.SetExpertMagicNumber(Bomb_Magic);
      return(false);
     }

   if(!sent)
     {
      PrintFormat("Bullet execution FAILED: code %d - %s",
                  trade.ResultRetcode(),
                  trade.ResultRetcodeDescription());
      trade.SetExpertMagicNumber(Bomb_Magic);
      return(false);
     }

   PrintFormat("Bullet %sLimit placed: Ticket #%I64u price %.5f SL %.5f Lots %.2f",
               (signal.direction==1)?"Buy":"Sell",
               trade.ResultOrder(),
               limitPrice,
               stopLoss,
               signal.lots);

   trade.SetExpertMagicNumber(Bomb_Magic); // revert default magic for Bomb execution
   return(true);
  }

#endif // GUERILLA_INCLUDE_BULLETSTRATEGY_MQH

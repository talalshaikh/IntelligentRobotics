#ifndef GUERILLA_INCLUDE_BOMBSTRATEGY_MQH
#define GUERILLA_INCLUDE_BOMBSTRATEGY_MQH

#include <Guerilla\GuerillaCore.mqh>
#include <Guerilla\Helpers.mqh>
#include <Guerilla\MarketStructure.mqh>
#include <Guerilla\RiskManager.mqh>

//+------------------------------------------------------------------+
//| Bomb signal description                                          |
//+------------------------------------------------------------------+
struct BombSignal
  {
   bool   valid;
   int    direction;   // 1=BUY, -1=SELL
   double entry;
   double sl;
   double lots;
  };

//+------------------------------------------------------------------+
//| Evaluate last closed candle for breakout conditions              |
//+------------------------------------------------------------------+
BombSignal CheckBombSignal()
  {
   BombSignal signal={false,0,0.0,0.0,0.0};

   MqlRates rates[];
   ArraySetAsSeries(rates,true);
   if(CopyRates(_Symbol,_Period,1,1,rates)!=1)
     {
      Print("Bomb Signal skipped: unable to read bar data. Error:",GetLastError());
      return(signal);
     }

   const double open=rates[0].open;
   const double close=rates[0].close;
   const double high=rates[0].high;
   const double low=rates[0].low;

   const double body=MathAbs(close-open);
   const double range=high-low;

   if(range<=0.0)
      return(signal);

   const double bodyPercent=body/range;
   if(bodyPercent<Min_Body_Percent)
      return(signal);

   const double swingHigh=GetSwingHigh(Structure_Lookback);
   const double swingLow=GetSwingLow(Structure_Lookback);
   if(swingHigh<=0.0 && swingLow<=0.0)
      return(signal);

   const double spreadBuffer=PipsToPrice(Spread_Buffer_Pips);

   //--- BUY breakout
   if(close>swingHigh && swingHigh>0.0)
     {
      signal.valid=true;
      signal.direction=1;
      signal.entry=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
      signal.sl=low-spreadBuffer;

      const double stopPips=PriceToPips(signal.entry-signal.sl);
      if(stopPips<=0.0)
        {
         Print("Bomb Buy skipped: invalid stop distance");
         signal.valid=false;
         return(signal);
        }
      if(stopPips>Max_Stop_Pips)
        {
         PrintFormat("Bomb Buy skipped: SL %.1f > Max %.1f",stopPips,Max_Stop_Pips);
         signal.valid=false;
         return(signal);
        }

      signal.lots=CalculateLotSize(stopPips);
      PrintFormat("Bomb Triggered: Body %.1f%%",bodyPercent*100.0);
     }
   //--- SELL breakout
   else if(close<swingLow && swingLow>0.0)
     {
      signal.valid=true;
      signal.direction=-1;
      signal.entry=SymbolInfoDouble(_Symbol,SYMBOL_BID);
      signal.sl=high+spreadBuffer;

      const double stopPips=PriceToPips(signal.sl-signal.entry);
      if(stopPips<=0.0)
        {
         Print("Bomb Sell skipped: invalid stop distance");
         signal.valid=false;
         return(signal);
        }
      if(stopPips>Max_Stop_Pips)
        {
         PrintFormat("Bomb Sell skipped: SL %.1f > Max %.1f",stopPips,Max_Stop_Pips);
         signal.valid=false;
         return(signal);
        }

      signal.lots=CalculateLotSize(stopPips);
      PrintFormat("Bomb Triggered: Body %.1f%%",bodyPercent*100.0);
     }

   return(signal);
  }

//+------------------------------------------------------------------+
//| Execute Bomb trade via CTrade                                    |
//+------------------------------------------------------------------+
bool ExecuteBomb(BombSignal &signal)
  {
   if(!signal.valid || signal.lots<=0.0)
      return(false);

   bool sent=false;
   if(signal.direction==1)
     {
      sent=trade.Buy(signal.lots,_Symbol,signal.entry,signal.sl,0.0,"Bomb");
     }
   else if(signal.direction==-1)
     {
      sent=trade.Sell(signal.lots,_Symbol,signal.entry,signal.sl,0.0,"Bomb");
     }
   else
      return(false);

   if(!sent)
     {
      PrintFormat("Bomb execution FAILED: code %d - %s",
                  trade.ResultRetcode(),
                  trade.ResultRetcodeDescription());
      return(false);
     }

   Print("Bomb executed: Ticket #",trade.ResultOrder());
   return(true);
  }

#endif // GUERILLA_INCLUDE_BOMBSTRATEGY_MQH

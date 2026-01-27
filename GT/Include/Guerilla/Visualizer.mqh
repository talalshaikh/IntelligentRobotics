#ifndef GUERILLA_INCLUDE_VISUALIZER_MQH
#define GUERILLA_INCLUDE_VISUALIZER_MQH

#include <Guerilla\GuerillaCore.mqh>
#include <Guerilla\Helpers.mqh>
#include <Guerilla\RiskManager.mqh>

//+------------------------------------------------------------------+
//| Count Bomb/Bullet pending orders on current symbol               |
//+------------------------------------------------------------------+
int CountManagedPendingOrders()
  {
   int count=0;
   const int total=OrdersTotal();
   if(total<=0)
      return(count);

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
      switch(type)
        {
         case ORDER_TYPE_BUY_LIMIT:
         case ORDER_TYPE_SELL_LIMIT:
         case ORDER_TYPE_BUY_STOP:
         case ORDER_TYPE_SELL_STOP:
         case ORDER_TYPE_BUY_STOP_LIMIT:
         case ORDER_TYPE_SELL_STOP_LIMIT:
           count++;
           break;
        }
     }

   return(count);
  }

//+------------------------------------------------------------------+
//| Map enum -> label for on-chart display                           |
//+------------------------------------------------------------------+
string DescribeStrategyMode()
  {
   switch(Mode_Selection)
     {
      case BOMB_ONLY:
         return("BOMB_ONLY");
      case BULLET_ONLY:
         return("BULLET_ONLY");
      case HYBRID_RECOMMENDED:
         return("HYBRID_RECOMMENDED");
      default:
         break;
     }
   return("UNKNOWN");
  }

//+------------------------------------------------------------------+
//| Update HUD with current state                                    |
//+------------------------------------------------------------------+
void UpdateDisplay()
  {
   const string modeText=DescribeStrategyMode();
   const bool isRiskFree=IsPortfolioRiskFree();
   const int positionCount=CountMyPositions();
   const int pendingCount=CountManagedPendingOrders();
   const double spreadPips=GetCurrentSpreadPips();
   const bool tradingActive=IsWithinTradingHours();

   string message=StringFormat(
      "=== GUERILLA HYBRID ===\n"
      "Mode: %s\n"
      "Risk Free: %s\n"
      "Positions: %d / %d\n"
      "Pending: %d\n"
      "Spread: %.1f pips\n"
      "Trading: %s",
      modeText,
      isRiskFree ? "YES" : "NO",
      positionCount,
      Max_Open_Positions,
      pendingCount,
      spreadPips,
      tradingActive ? "ACTIVE" : "PAUSED"
   );

   Comment(message);
  }

#endif // GUERILLA_INCLUDE_VISUALIZER_MQH

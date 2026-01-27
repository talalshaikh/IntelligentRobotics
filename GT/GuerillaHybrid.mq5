#property copyright "Codex"
#property version   "1.00"

#include <Guerilla\GuerillaCore.mqh>
#include <Guerilla\Helpers.mqh>
#include <Guerilla\RiskManager.mqh>
#include <Guerilla\MarketStructure.mqh>
#include <Guerilla\BombStrategy.mqh>
#include <Guerilla\BulletStrategy.mqh>
#include <Guerilla\PositionManager.mqh>
#include <Guerilla\Visualizer.mqh>

//=== Forward declarations ================================================
int   ConfigureTradeEnvironment();
bool  IsTradingEnvironmentReady();
int   GetSlippageInPoints();
void  RunWatcherLoop();
void  RunHunterLoop();

//+------------------------------------------------------------------+
//| Expert initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   if(!symbolInfo.Name(_Symbol) || !symbolInfo.RefreshRates())
     {
      Print("Symbol info initialization failed for ",_Symbol);
      return(INIT_FAILED);
     }

   positionInfo.Select(_Symbol);

   if(ConfigureTradeEnvironment()!=INIT_SUCCEEDED)
      return(INIT_FAILED);

   if(!InitMarketStructure())
      return(INIT_FAILED);

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   Comment("");

   DeinitMarketStructure();
  }

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   if(!IsTradingEnvironmentReady())
      return;

   RunWatcherLoop(); // Every tick tasks (pending invalidation, etc.)

   if(!IsNewBar())
      return;

   RunHunterLoop();  // New-bar logic (structure, signals, execution)
  }

//+------------------------------------------------------------------+
//| Configure trade helper                                           |
//+------------------------------------------------------------------+
int ConfigureTradeEnvironment()
  {
   trade.SetExpertMagicNumber(Bomb_Magic); // Bomb executes first by design
   trade.SetDeviationInPoints(GetSlippageInPoints());
   trade.SetTypeFillingBySymbol(_Symbol);

   if(!symbolInfo.RefreshRates())
     {
      Print("Unable to refresh symbol data for ",_Symbol);
      return(INIT_FAILED);
     }

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Safety gate                                                      |
//+------------------------------------------------------------------+
bool IsTradingEnvironmentReady()
  {
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
      return(false);

   if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
      return(false);

   if(!symbolInfo.RefreshRates())
      return(false);

   return(true);
  }

//+------------------------------------------------------------------+
//| Convert slippage input to points                                 |
//+------------------------------------------------------------------+
int GetSlippageInPoints()
  {
   double pipValue=PipsToPrice(Slippage_Pips);
   double point=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
   if(point<=0.0)
      return(10);

   int deviation=(int)MathMax(1.0,MathRound(pipValue/point));
   return(deviation);
  }

//+------------------------------------------------------------------+
//| Watcher loop - every tick tasks                                  |
//+------------------------------------------------------------------+
void RunWatcherLoop()
  {
   ManagePendingOrders(); // Invalidation + orphan cleanup
  }

//+------------------------------------------------------------------+
//| Hunter loop - signal detection and execution                     |
//+------------------------------------------------------------------+
void RunHunterLoop()
  {
   //--- Update on-chart display
   UpdateDisplay();

   //--- Trailing stops (runs once per bar, relies on fractals)
   UnifiedTrailingStop();

   if(!CanTrade())
      return;

   //--- Mode-based signal processing
   bool bombEnabled=(Mode_Selection==BOMB_ONLY || Mode_Selection==HYBRID_RECOMMENDED);
   bool bulletEnabled=(Mode_Selection==BULLET_ONLY || Mode_Selection==HYBRID_RECOMMENDED);

   //--- Check Bomb signal (has priority in HYBRID mode)
   if(bombEnabled)
     {
      BombSignal bomb=CheckBombSignal();
      if(bomb.valid)
        {
         ExecuteBomb(bomb);
         return; // Bomb executed, don't also execute Bullet on same bar
        }
     }

   //--- Check Bullet signal (only if portfolio is risk-free)
   if(bulletEnabled && IsPortfolioRiskFree())
     {
      BulletSignal bullet=CheckBulletSignal();
      if(bullet.valid)
        {
         ExecuteBullet(bullet);
        }
     }
  }

#ifndef GUERILLA_INCLUDE_GUERILLACORE_MQH
#define GUERILLA_INCLUDE_GUERILLACORE_MQH

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>
#include <Trade\SymbolInfo.mqh>

//+------------------------------------------------------------------+
//| Strategy configuration                                           |
//+------------------------------------------------------------------+
enum StrategyMode
  {
   BOMB_ONLY = 0,          // Only Bomb strategy
   BULLET_ONLY,            // Only Bullet strategy
   HYBRID_RECOMMENDED      // Bomb first, Bullet stacks when risk-free
  };

//+------------------------------------------------------------------+
//| Input Parameters                                                 |
//+------------------------------------------------------------------+
input StrategyMode Mode_Selection      = HYBRID_RECOMMENDED;

// Risk Settings
input double       Risk_Percent        = 1.0;    // Risk per trade (% of Equity)
input int          Max_Open_Positions  = 5;      // Total allowed stacked positions
input double       Spread_Buffer_Pips  = 2.0;    // Added to Entry/SL calculations
input double       Max_Stop_Pips       = 25.0;   // Skip trade if SL wider than this
input double       Max_Spread_Pips     = 3.0;    // Max allowed spread for entry
input double       BreakEven_Buffer_Pips = 1.0;  // Buffer for risk-free validation
input int          Slippage_Pips       = 2;      // Max allowed slippage for market orders

// Bomb (Momentum) Settings
input int          Bomb_Magic          = 1111;   // Magic number for Bomb trades
input int          Structure_Lookback  = 20;     // Bars to define Swing High/Low
input double       Min_Body_Percent    = 0.60;   // Body must be >60% of candle

// Bullet (Retest) Settings
input int          Bullet_Magic        = 2222;   // Magic number for Bullet trades
input double       Wick_Ratio          = 2.0;    // Wick must be 2x the Body
input int          Nature_Lookback     = 5;      // Bars to scan for wick clusters
input int          Nature_Count        = 3;      // Min bars with matching wicks
input double       Limit_Invalidation_Pips = 12.0; // Distance to delete pending

// Time Settings
input string       Start_Hour          = "08:00"; // Trading start time (server)
input string       End_Hour            = "20:00"; // Trading end time (server)
input bool         Close_On_Friday     = false;   // Close all positions Friday evening

//+------------------------------------------------------------------+
//| Global Objects / Handles                                         |
//+------------------------------------------------------------------+
CTrade             trade;             // Order execution wrapper
CPositionInfo      positionInfo;      // Position access helper
CSymbolInfo        symbolInfo;        // Symbol metadata helper

int                g_fractalsHandle = INVALID_HANDLE;   // Reserved for Phase 2

#endif // GUERILLA_INCLUDE_GUERILLACORE_MQH

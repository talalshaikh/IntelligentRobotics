//+------------------------------------------------------------------+
//|                                              SignalGenerator.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                            Entry/Exit Signal Generation Logic    |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef SIGNAL_GENERATOR_MQH
#define SIGNAL_GENERATOR_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"
#include "IndicatorManager.mqh"

//+------------------------------------------------------------------+
//| CSignalGenerator Class                                            |
//+------------------------------------------------------------------+
class CSignalGenerator
{
private:
   string               m_symbol;
   ENUM_TIMEFRAMES      m_timeframe;
   CIndicatorManager*   m_indicators;
   SSignalData          m_lastSignal;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CSignalGenerator()
   {
      m_symbol = "";
      m_timeframe = PERIOD_CURRENT;
      m_indicators = NULL;
      m_lastSignal.Reset();
   }

   //+------------------------------------------------------------------+
   //| Initialize with Indicator Manager Reference                       |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol, ENUM_TIMEFRAMES timeframe, CIndicatorManager* indicators)
   {
      m_symbol = symbol;
      m_timeframe = timeframe;
      m_indicators = indicators;

      if(m_indicators == NULL)
      {
         Print("[ERROR] SignalGenerator: Indicator manager is NULL");
         return false;
      }

      return true;
   }

   //+------------------------------------------------------------------+
   //| Set Indicator Manager                                             |
   //+------------------------------------------------------------------+
   void SetIndicatorManager(CIndicatorManager* indicators)
   {
      m_indicators = indicators;
   }

   //+------------------------------------------------------------------+
   //| Check for Entry Signal                                            |
   //+------------------------------------------------------------------+
   ENUM_SIGNAL CheckSignal(int shift = 1)
   {
      if(m_indicators == NULL) return SIGNAL_NONE;

      // Update indicator values
      if(!m_indicators.UpdateValues())
      {
         Print("[ERROR] Failed to update indicator values");
         return SIGNAL_NONE;
      }

      // Get price and indicator values at the specified shift (previous closed bar)
      double close = m_indicators.GetClose(shift);
      double bbUpper = m_indicators.BBUpper(shift);
      double bbLower = m_indicators.BBLower(shift);
      double bbMiddle = m_indicators.BBMiddle(shift);
      double rsi = m_indicators.RSI(shift);
      double adx = m_indicators.ADX(shift);
      double ema = m_indicators.EMA(shift);
      double atr = m_indicators.ATR(shift);

      // Reset last signal
      m_lastSignal.Reset();

      // Check LONG conditions (Mean Reversion from Oversold)
      if(CheckLongConditions(close, bbLower, rsi, adx, ema))
      {
         m_lastSignal.signal = SIGNAL_BUY;
         m_lastSignal.bbValue = bbLower;
         m_lastSignal.rsiValue = rsi;
         m_lastSignal.adxValue = adx;
         m_lastSignal.atrValue = atr;
         m_lastSignal.signalTime = TimeCurrent();

         // Calculate entry, SL, TP
         CalculateSLTP(SIGNAL_BUY, m_lastSignal.entryPrice,
                       m_lastSignal.stopLoss, m_lastSignal.takeProfit);
         m_lastSignal.riskReward = CalculateRiskReward(
            m_lastSignal.entryPrice, m_lastSignal.stopLoss, m_lastSignal.takeProfit);

         return SIGNAL_BUY;
      }

      // Check SHORT conditions (Mean Reversion from Overbought)
      if(CheckShortConditions(close, bbUpper, rsi, adx, ema))
      {
         m_lastSignal.signal = SIGNAL_SELL;
         m_lastSignal.bbValue = bbUpper;
         m_lastSignal.rsiValue = rsi;
         m_lastSignal.adxValue = adx;
         m_lastSignal.atrValue = atr;
         m_lastSignal.signalTime = TimeCurrent();

         // Calculate entry, SL, TP
         CalculateSLTP(SIGNAL_SELL, m_lastSignal.entryPrice,
                       m_lastSignal.stopLoss, m_lastSignal.takeProfit);
         m_lastSignal.riskReward = CalculateRiskReward(
            m_lastSignal.entryPrice, m_lastSignal.stopLoss, m_lastSignal.takeProfit);

         return SIGNAL_SELL;
      }

      return SIGNAL_NONE;
   }

   //+------------------------------------------------------------------+
   //| Check Long Entry Conditions                                       |
   //+------------------------------------------------------------------+
   bool CheckLongConditions(double close, double bbLower, double rsi,
                            double adx, double ema)
   {
      // Condition 1: Price touched or below Lower Bollinger Band
      if(close > bbLower)
         return false;

      // Condition 2: RSI is oversold
      if(rsi > InpRSIOversold)
         return false;

      // Condition 3: No extremely strong trend (ADX filter)
      // For mean reversion, we want ranging or mild trending conditions
      // ADX > threshold means trend is too strong for mean reversion
      if(adx > InpADXThreshold)
         return false;

      // Note: EMA filter removed - it was contradictory for mean reversion
      // When price is at lower BB with oversold RSI, it's often below EMA
      // which would incorrectly block valid mean reversion signals

      // All conditions met
      return true;
   }

   //+------------------------------------------------------------------+
   //| Check Short Entry Conditions                                      |
   //+------------------------------------------------------------------+
   bool CheckShortConditions(double close, double bbUpper, double rsi,
                             double adx, double ema)
   {
      // Condition 1: Price touched or above Upper Bollinger Band
      if(close < bbUpper)
         return false;

      // Condition 2: RSI is overbought
      if(rsi < InpRSIOverbought)
         return false;

      // Condition 3: No extremely strong trend (ADX filter)
      // For mean reversion, we want ranging or mild trending conditions
      // ADX > threshold means trend is too strong for mean reversion
      if(adx > InpADXThreshold)
         return false;

      // Note: EMA filter removed - it was contradictory for mean reversion
      // When price is at upper BB with overbought RSI, it's often above EMA
      // which would incorrectly block valid mean reversion signals

      // All conditions met
      return true;
   }

   //+------------------------------------------------------------------+
   //| Calculate Stop Loss and Take Profit Prices                        |
   //+------------------------------------------------------------------+
   void CalculateSLTP(ENUM_SIGNAL signal, double& entry, double& sl, double& tp)
   {
      double atr = m_indicators.ATR(1);
      double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
      int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);

      // Calculate SL distance based on ATR
      double slDistance = atr * InpATRMultiplier;

      // Ensure minimum stop loss
      double minStopPoints = (double)SymbolInfoInteger(m_symbol, SYMBOL_TRADE_STOPS_LEVEL);
      double minStopPrice = minStopPoints * point;
      if(slDistance < minStopPrice)
         slDistance = minStopPrice;

      // Calculate TP distance based on Risk:Reward ratio
      double tpDistance = slDistance * InpRiskRewardRatio;

      if(signal == SIGNAL_BUY)
      {
         entry = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
         sl = NormalizeDouble(entry - slDistance, digits);
         tp = NormalizeDouble(entry + tpDistance, digits);
      }
      else if(signal == SIGNAL_SELL)
      {
         entry = SymbolInfoDouble(m_symbol, SYMBOL_BID);
         sl = NormalizeDouble(entry + slDistance, digits);
         tp = NormalizeDouble(entry - tpDistance, digits);
      }
   }

   //+------------------------------------------------------------------+
   //| Calculate Actual Risk:Reward Ratio                                |
   //+------------------------------------------------------------------+
   double CalculateRiskReward(double entry, double sl, double tp)
   {
      double slDistance = MathAbs(entry - sl);
      double tpDistance = MathAbs(tp - entry);

      if(slDistance == 0) return 0;

      return tpDistance / slDistance;
   }

   //+------------------------------------------------------------------+
   //| Validate Signal Meets Minimum RR Requirement                      |
   //+------------------------------------------------------------------+
   bool ValidateRiskReward()
   {
      return (m_lastSignal.riskReward >= MIN_RISK_REWARD_RATIO);
   }

   //+------------------------------------------------------------------+
   //| Get Last Signal Data                                              |
   //+------------------------------------------------------------------+
   SSignalData GetLastSignal()
   {
      return m_lastSignal;
   }

   //+------------------------------------------------------------------+
   //| Get Signal Entry Price                                            |
   //+------------------------------------------------------------------+
   double GetEntryPrice()
   {
      return m_lastSignal.entryPrice;
   }

   //+------------------------------------------------------------------+
   //| Get Signal Stop Loss                                              |
   //+------------------------------------------------------------------+
   double GetStopLoss()
   {
      return m_lastSignal.stopLoss;
   }

   //+------------------------------------------------------------------+
   //| Get Signal Take Profit                                            |
   //+------------------------------------------------------------------+
   double GetTakeProfit()
   {
      return m_lastSignal.takeProfit;
   }

   //+------------------------------------------------------------------+
   //| Get Signal ATR Value                                              |
   //+------------------------------------------------------------------+
   double GetATRValue()
   {
      return m_lastSignal.atrValue;
   }

   //+------------------------------------------------------------------+
   //| Get SL Distance in Points                                         |
   //+------------------------------------------------------------------+
   double GetSLDistancePoints()
   {
      double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
      if(point == 0) return 0;

      return MathAbs(m_lastSignal.entryPrice - m_lastSignal.stopLoss) / point;
   }

   //+------------------------------------------------------------------+
   //| Check if Signal is Still Valid (within time limit)                |
   //+------------------------------------------------------------------+
   bool IsSignalValid(int maxBarsOld = 1)
   {
      if(m_lastSignal.signal == SIGNAL_NONE) return false;

      datetime currentBarTime = iTime(m_symbol, m_timeframe, 0);
      datetime signalBarTime = m_lastSignal.signalTime;

      // Calculate bars since signal
      int barsDiff = (int)((currentBarTime - signalBarTime) / PeriodSeconds(m_timeframe));

      return (barsDiff <= maxBarsOld);
   }

   //+------------------------------------------------------------------+
   //| Get Signal String Description                                     |
   //+------------------------------------------------------------------+
   string GetSignalDescription()
   {
      if(m_lastSignal.signal == SIGNAL_NONE)
         return "No Signal";

      string direction = (m_lastSignal.signal == SIGNAL_BUY) ? "BUY" : "SELL";

      return StringFormat("%s Signal: Entry=%.5f, SL=%.5f, TP=%.5f, RR=%.2f",
                          direction,
                          m_lastSignal.entryPrice,
                          m_lastSignal.stopLoss,
                          m_lastSignal.takeProfit,
                          m_lastSignal.riskReward);
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Signal Analysis                                      |
   //+------------------------------------------------------------------+
   void PrintSignalAnalysis(int shift = 1)
   {
      if(m_indicators == NULL) return;

      double close = m_indicators.GetClose(shift);
      double bbUpper = m_indicators.BBUpper(shift);
      double bbLower = m_indicators.BBLower(shift);
      double rsi = m_indicators.RSI(shift);
      double adx = m_indicators.ADX(shift);
      double ema = m_indicators.EMA(shift);

      Print("=== Signal Analysis ===");
      PrintFormat("Close: %.5f", close);
      PrintFormat("BB Upper: %.5f, BB Lower: %.5f", bbUpper, bbLower);
      PrintFormat("RSI: %.2f (OS=%d, OB=%d)", rsi, InpRSIOversold, InpRSIOverbought);
      PrintFormat("ADX: %.2f (Threshold=%d)", adx, InpADXThreshold);
      PrintFormat("EMA: %.5f", ema);

      Print("--- Long Conditions ---");
      PrintFormat("Price <= BB Lower: %s (%.5f <= %.5f)",
                  (close <= bbLower) ? "YES" : "NO", close, bbLower);
      PrintFormat("RSI Oversold: %s (%.2f <= %d)",
                  (rsi <= InpRSIOversold) ? "YES" : "NO", rsi, InpRSIOversold);
      PrintFormat("ADX Not Too Strong (ADX <= %d): %s (ADX=%.2f)",
                  InpADXThreshold, (adx <= InpADXThreshold) ? "YES" : "NO", adx);

      Print("--- Short Conditions ---");
      PrintFormat("Price >= BB Upper: %s (%.5f >= %.5f)",
                  (close >= bbUpper) ? "YES" : "NO", close, bbUpper);
      PrintFormat("RSI Overbought: %s (%.2f >= %d)",
                  (rsi >= InpRSIOverbought) ? "YES" : "NO", rsi, InpRSIOverbought);
      PrintFormat("ADX Not Too Strong (ADX <= %d): %s (ADX=%.2f)",
                  InpADXThreshold, (adx <= InpADXThreshold) ? "YES" : "NO", adx);

      if(m_lastSignal.signal != SIGNAL_NONE)
      {
         Print("--- Generated Signal ---");
         Print(GetSignalDescription());
      }
   }
};

#endif // SIGNAL_GENERATOR_MQH

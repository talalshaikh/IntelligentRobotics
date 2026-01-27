//+------------------------------------------------------------------+
//|                                            IndicatorManager.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                          Indicator Handle and Buffer Management  |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef INDICATOR_MANAGER_MQH
#define INDICATOR_MANAGER_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| CIndicatorManager Class                                           |
//+------------------------------------------------------------------+
class CIndicatorManager
{
private:
   string         m_symbol;
   ENUM_TIMEFRAMES m_timeframe;

   // Indicator Handles
   int            m_handleBB;           // Bollinger Bands
   int            m_handleRSI;          // RSI
   int            m_handleADX;          // ADX
   int            m_handleATR;          // ATR (for SL/TP)
   int            m_handleATRBaseline;  // ATR (for regime baseline)
   int            m_handleEMA;          // EMA (trend filter)

   // Indicator Buffers
   double         m_bbUpper[];
   double         m_bbMiddle[];
   double         m_bbLower[];
   double         m_rsi[];
   double         m_adx[];
   double         m_atr[];
   double         m_atrBaseline[];
   double         m_ema[];

   // Buffer size
   int            m_bufferSize;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CIndicatorManager()
   {
      m_symbol = "";
      m_timeframe = PERIOD_CURRENT;
      m_handleBB = INVALID_HANDLE;
      m_handleRSI = INVALID_HANDLE;
      m_handleADX = INVALID_HANDLE;
      m_handleATR = INVALID_HANDLE;
      m_handleATRBaseline = INVALID_HANDLE;
      m_handleEMA = INVALID_HANDLE;
      m_bufferSize = 10;
   }

   //+------------------------------------------------------------------+
   //| Destructor                                                        |
   //+------------------------------------------------------------------+
   ~CIndicatorManager()
   {
      Release();
   }

   //+------------------------------------------------------------------+
   //| Initialize Indicator Handles                                      |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol, ENUM_TIMEFRAMES timeframe)
   {
      m_symbol = symbol;
      m_timeframe = timeframe;

      // Create Bollinger Bands handle
      m_handleBB = iBands(m_symbol, m_timeframe, InpBBPeriod, 0, InpBBDeviation, PRICE_CLOSE);
      if(m_handleBB == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Failed to create BB handle. Error: %d", GetLastError());
         return false;
      }

      // Create RSI handle
      m_handleRSI = iRSI(m_symbol, m_timeframe, InpRSIPeriod, PRICE_CLOSE);
      if(m_handleRSI == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Failed to create RSI handle. Error: %d", GetLastError());
         return false;
      }

      // Create ADX handle
      m_handleADX = iADX(m_symbol, m_timeframe, InpADXPeriod);
      if(m_handleADX == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Failed to create ADX handle. Error: %d", GetLastError());
         return false;
      }

      // Create ATR handle (for SL/TP calculation)
      m_handleATR = iATR(m_symbol, m_timeframe, InpATRPeriod);
      if(m_handleATR == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Failed to create ATR handle. Error: %d", GetLastError());
         return false;
      }

      // Create ATR baseline handle (for regime filter)
      m_handleATRBaseline = iATR(m_symbol, m_timeframe, InpATRBaselinePeriod);
      if(m_handleATRBaseline == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Failed to create ATR baseline handle. Error: %d", GetLastError());
         return false;
      }

      // Create EMA handle (for trend filter)
      m_handleEMA = iMA(m_symbol, m_timeframe, InpEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
      if(m_handleEMA == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Failed to create EMA handle. Error: %d", GetLastError());
         return false;
      }

      // Set arrays as series (newest data at index 0)
      ArraySetAsSeries(m_bbUpper, true);
      ArraySetAsSeries(m_bbMiddle, true);
      ArraySetAsSeries(m_bbLower, true);
      ArraySetAsSeries(m_rsi, true);
      ArraySetAsSeries(m_adx, true);
      ArraySetAsSeries(m_atr, true);
      ArraySetAsSeries(m_atrBaseline, true);
      ArraySetAsSeries(m_ema, true);

      PrintFormat("[INFO] Indicators initialized for %s %s",
                  m_symbol, EnumToString(m_timeframe));

      return true;
   }

   //+------------------------------------------------------------------+
   //| Release Indicator Handles                                         |
   //+------------------------------------------------------------------+
   void Release()
   {
      if(m_handleBB != INVALID_HANDLE)
      {
         IndicatorRelease(m_handleBB);
         m_handleBB = INVALID_HANDLE;
      }
      if(m_handleRSI != INVALID_HANDLE)
      {
         IndicatorRelease(m_handleRSI);
         m_handleRSI = INVALID_HANDLE;
      }
      if(m_handleADX != INVALID_HANDLE)
      {
         IndicatorRelease(m_handleADX);
         m_handleADX = INVALID_HANDLE;
      }
      if(m_handleATR != INVALID_HANDLE)
      {
         IndicatorRelease(m_handleATR);
         m_handleATR = INVALID_HANDLE;
      }
      if(m_handleATRBaseline != INVALID_HANDLE)
      {
         IndicatorRelease(m_handleATRBaseline);
         m_handleATRBaseline = INVALID_HANDLE;
      }
      if(m_handleEMA != INVALID_HANDLE)
      {
         IndicatorRelease(m_handleEMA);
         m_handleEMA = INVALID_HANDLE;
      }

      Print("[INFO] Indicator handles released");
   }

   //+------------------------------------------------------------------+
   //| Update All Indicator Values                                       |
   //+------------------------------------------------------------------+
   bool UpdateValues(int count = 3)
   {
      if(count > m_bufferSize)
         count = m_bufferSize;

      // Copy Bollinger Bands values
      // Buffer 0 = Middle, Buffer 1 = Upper, Buffer 2 = Lower
      if(CopyBuffer(m_handleBB, 1, 0, count, m_bbUpper) < count)
      {
         PrintFormat("[ERROR] Failed to copy BB Upper buffer. Error: %d", GetLastError());
         return false;
      }
      if(CopyBuffer(m_handleBB, 0, 0, count, m_bbMiddle) < count)
      {
         PrintFormat("[ERROR] Failed to copy BB Middle buffer. Error: %d", GetLastError());
         return false;
      }
      if(CopyBuffer(m_handleBB, 2, 0, count, m_bbLower) < count)
      {
         PrintFormat("[ERROR] Failed to copy BB Lower buffer. Error: %d", GetLastError());
         return false;
      }

      // Copy RSI values
      if(CopyBuffer(m_handleRSI, 0, 0, count, m_rsi) < count)
      {
         PrintFormat("[ERROR] Failed to copy RSI buffer. Error: %d", GetLastError());
         return false;
      }

      // Copy ADX values (Main ADX line is buffer 0)
      if(CopyBuffer(m_handleADX, 0, 0, count, m_adx) < count)
      {
         PrintFormat("[ERROR] Failed to copy ADX buffer. Error: %d", GetLastError());
         return false;
      }

      // Copy ATR values
      if(CopyBuffer(m_handleATR, 0, 0, count, m_atr) < count)
      {
         PrintFormat("[ERROR] Failed to copy ATR buffer. Error: %d", GetLastError());
         return false;
      }

      // Copy ATR baseline values
      if(CopyBuffer(m_handleATRBaseline, 0, 0, count, m_atrBaseline) < count)
      {
         PrintFormat("[ERROR] Failed to copy ATR baseline buffer. Error: %d", GetLastError());
         return false;
      }

      // Copy EMA values
      if(CopyBuffer(m_handleEMA, 0, 0, count, m_ema) < count)
      {
         PrintFormat("[ERROR] Failed to copy EMA buffer. Error: %d", GetLastError());
         return false;
      }

      return true;
   }

   //+------------------------------------------------------------------+
   //| Getter Methods - All use shift (0 = current bar, 1 = previous)   |
   //+------------------------------------------------------------------+

   double BBUpper(int shift = 1)
   {
      if(shift >= ArraySize(m_bbUpper)) return 0;
      return m_bbUpper[shift];
   }

   double BBMiddle(int shift = 1)
   {
      if(shift >= ArraySize(m_bbMiddle)) return 0;
      return m_bbMiddle[shift];
   }

   double BBLower(int shift = 1)
   {
      if(shift >= ArraySize(m_bbLower)) return 0;
      return m_bbLower[shift];
   }

   double RSI(int shift = 1)
   {
      if(shift >= ArraySize(m_rsi)) return 50;
      return m_rsi[shift];
   }

   double ADX(int shift = 1)
   {
      if(shift >= ArraySize(m_adx)) return 0;
      return m_adx[shift];
   }

   double ATR(int shift = 1)
   {
      if(shift >= ArraySize(m_atr)) return 0;
      return m_atr[shift];
   }

   double ATRBaseline(int shift = 1)
   {
      if(shift >= ArraySize(m_atrBaseline)) return 0;
      return m_atrBaseline[shift];
   }

   double EMA(int shift = 1)
   {
      if(shift >= ArraySize(m_ema)) return 0;
      return m_ema[shift];
   }

   //+------------------------------------------------------------------+
   //| Get Close Price at Shift                                          |
   //+------------------------------------------------------------------+
   double GetClose(int shift = 1)
   {
      return iClose(m_symbol, m_timeframe, shift);
   }

   //+------------------------------------------------------------------+
   //| Get Open Price at Shift                                           |
   //+------------------------------------------------------------------+
   double GetOpen(int shift = 1)
   {
      return iOpen(m_symbol, m_timeframe, shift);
   }

   //+------------------------------------------------------------------+
   //| Get High Price at Shift                                           |
   //+------------------------------------------------------------------+
   double GetHigh(int shift = 1)
   {
      return iHigh(m_symbol, m_timeframe, shift);
   }

   //+------------------------------------------------------------------+
   //| Get Low Price at Shift                                            |
   //+------------------------------------------------------------------+
   double GetLow(int shift = 1)
   {
      return iLow(m_symbol, m_timeframe, shift);
   }

   //+------------------------------------------------------------------+
   //| Check if Price Touched Lower BB                                   |
   //+------------------------------------------------------------------+
   bool IsPriceBelowLowerBB(int shift = 1)
   {
      return (GetClose(shift) <= BBLower(shift));
   }

   //+------------------------------------------------------------------+
   //| Check if Price Touched Upper BB                                   |
   //+------------------------------------------------------------------+
   bool IsPriceAboveUpperBB(int shift = 1)
   {
      return (GetClose(shift) >= BBUpper(shift));
   }

   //+------------------------------------------------------------------+
   //| Check if RSI is Oversold                                          |
   //+------------------------------------------------------------------+
   bool IsRSIOversold(int shift = 1)
   {
      return (RSI(shift) <= InpRSIOversold);
   }

   //+------------------------------------------------------------------+
   //| Check if RSI is Overbought                                        |
   //+------------------------------------------------------------------+
   bool IsRSIOverbought(int shift = 1)
   {
      return (RSI(shift) >= InpRSIOverbought);
   }

   //+------------------------------------------------------------------+
   //| Check if Market is Trending (ADX > threshold)                     |
   //+------------------------------------------------------------------+
   bool IsTrending(int shift = 1)
   {
      return (ADX(shift) > InpADXThreshold);
   }

   //+------------------------------------------------------------------+
   //| Check if Market is Ranging (ADX < threshold)                      |
   //+------------------------------------------------------------------+
   bool IsRanging(int shift = 1)
   {
      return (ADX(shift) < InpADXThreshold);
   }

   //+------------------------------------------------------------------+
   //| Check if Price is Above EMA (Bullish Bias)                        |
   //+------------------------------------------------------------------+
   bool IsPriceAboveEMA(int shift = 1)
   {
      return (GetClose(shift) > EMA(shift));
   }

   //+------------------------------------------------------------------+
   //| Check if Price is Below EMA (Bearish Bias)                        |
   //+------------------------------------------------------------------+
   bool IsPriceBelowEMA(int shift = 1)
   {
      return (GetClose(shift) < EMA(shift));
   }

   //+------------------------------------------------------------------+
   //| Get Volatility Ratio (Current ATR / Baseline ATR)                 |
   //+------------------------------------------------------------------+
   double GetVolatilityRatio(int shift = 1)
   {
      double baseline = ATRBaseline(shift);
      if(baseline == 0) return 1.0;
      return ATR(shift) / baseline;
   }

   //+------------------------------------------------------------------+
   //| Check if Volatility is Normal                                     |
   //+------------------------------------------------------------------+
   bool IsVolatilityNormal(int shift = 1)
   {
      double ratio = GetVolatilityRatio(shift);
      return (ratio >= InpATRLowMultiplier && ratio <= InpATRHighMultiplier);
   }

   //+------------------------------------------------------------------+
   //| Check if Volatility is Too High                                   |
   //+------------------------------------------------------------------+
   bool IsVolatilityHigh(int shift = 1)
   {
      return (GetVolatilityRatio(shift) > InpATRHighMultiplier);
   }

   //+------------------------------------------------------------------+
   //| Check if Volatility is Too Low                                    |
   //+------------------------------------------------------------------+
   bool IsVolatilityLow(int shift = 1)
   {
      return (GetVolatilityRatio(shift) < InpATRLowMultiplier);
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Current Indicator Values                             |
   //+------------------------------------------------------------------+
   void PrintValues(int shift = 1)
   {
      PrintFormat("=== Indicator Values (Shift %d) ===", shift);
      PrintFormat("BB: Upper=%.5f, Middle=%.5f, Lower=%.5f",
                  BBUpper(shift), BBMiddle(shift), BBLower(shift));
      PrintFormat("RSI: %.2f (OS=%d, OB=%d)",
                  RSI(shift), InpRSIOversold, InpRSIOverbought);
      PrintFormat("ADX: %.2f (Threshold=%d, Trending=%s)",
                  ADX(shift), InpADXThreshold, IsTrending(shift) ? "Yes" : "No");
      PrintFormat("ATR: %.5f, Baseline: %.5f, Ratio: %.2f",
                  ATR(shift), ATRBaseline(shift), GetVolatilityRatio(shift));
      PrintFormat("EMA: %.5f, Close: %.5f, Above EMA: %s",
                  EMA(shift), GetClose(shift), IsPriceAboveEMA(shift) ? "Yes" : "No");
      PrintFormat("Volatility Normal: %s", IsVolatilityNormal(shift) ? "Yes" : "No");
   }
};

#endif // INDICATOR_MANAGER_MQH

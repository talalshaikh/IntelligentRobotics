//+------------------------------------------------------------------+
//|                                                 RegimeFilter.mqh |
//|                                        Mean Reversion EA v1.0    |
//|               Market Regime Detection (Fixed, Never Optimized)   |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef REGIME_FILTER_MQH
#define REGIME_FILTER_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"
#include "IndicatorManager.mqh"

//+------------------------------------------------------------------+
//| CRegimeFilter Class                                               |
//| NOTE: These filters are FIXED and should NOT be optimized        |
//| They act as guardrails to prevent trading in unsuitable markets  |
//+------------------------------------------------------------------+
class CRegimeFilter
{
private:
   string               m_symbol;
   ENUM_TIMEFRAMES      m_timeframe;
   CIndicatorManager*   m_indicators;
   ENUM_REGIME          m_currentRegime;
   datetime             m_lastRegimeChange;
   int                  m_regimeBarCount;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CRegimeFilter()
   {
      m_symbol = "";
      m_timeframe = PERIOD_CURRENT;
      m_indicators = NULL;
      m_currentRegime = REGIME_UNKNOWN;
      m_lastRegimeChange = 0;
      m_regimeBarCount = 0;
   }

   //+------------------------------------------------------------------+
   //| Initialize with Indicator Manager                                 |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol, ENUM_TIMEFRAMES timeframe, CIndicatorManager* indicators)
   {
      m_symbol = symbol;
      m_timeframe = timeframe;
      m_indicators = indicators;

      if(m_indicators == NULL)
      {
         Print("[ERROR] RegimeFilter: Indicator manager is NULL");
         return false;
      }

      // Determine initial regime
      UpdateRegime();

      PrintFormat("[INFO] RegimeFilter initialized. Current regime: %s",
                  GetRegimeName());

      return true;
   }

   //+------------------------------------------------------------------+
   //| Update Current Market Regime                                      |
   //+------------------------------------------------------------------+
   void UpdateRegime()
   {
      if(m_indicators == NULL) return;

      // Ensure indicators are updated
      m_indicators.UpdateValues();

      ENUM_REGIME newRegime = DetermineRegime();

      if(newRegime != m_currentRegime)
      {
         m_currentRegime = newRegime;
         m_lastRegimeChange = TimeCurrent();
         m_regimeBarCount = 0;

         PrintFormat("[INFO] Regime changed to: %s", GetRegimeName());
      }
      else
      {
         m_regimeBarCount++;
      }
   }

   //+------------------------------------------------------------------+
   //| Determine Market Regime Based on ADX and ATR                      |
   //+------------------------------------------------------------------+
   ENUM_REGIME DetermineRegime()
   {
      double adx = m_indicators.ADX(1);
      double volatilityRatio = m_indicators.GetVolatilityRatio(1);

      // Check for high volatility first (most dangerous)
      if(volatilityRatio > InpATRHighMultiplier)
      {
         return REGIME_VOLATILE;
      }

      // Check for low volatility (not enough movement)
      if(volatilityRatio < InpATRLowMultiplier)
      {
         return REGIME_QUIET;
      }

      // Check for trending market
      if(adx > InpADXThreshold)
      {
         return REGIME_TRENDING;
      }

      // Default: Ranging market (good for mean reversion)
      return REGIME_RANGING;
   }

   //+------------------------------------------------------------------+
   //| Check if Current Regime is Suitable for Mean Reversion            |
   //+------------------------------------------------------------------+
   bool IsRegimeSuitable()
   {
      if(!InpUseRegimeFilter)
         return true;  // Filter disabled

      UpdateRegime();

      // Allow RANGING and TRENDING regimes
      // The SignalGenerator already filters out strong trends via ADX
      // RegimeFilter focuses on volatility extremes (VOLATILE/QUIET)
      // This prevents duplicate ADX filtering
      return (m_currentRegime == REGIME_RANGING || m_currentRegime == REGIME_TRENDING);
   }

   //+------------------------------------------------------------------+
   //| Check if Market is Trending                                       |
   //+------------------------------------------------------------------+
   bool IsTrending()
   {
      return (m_currentRegime == REGIME_TRENDING);
   }

   //+------------------------------------------------------------------+
   //| Check if Volatility is Abnormal (Too High or Too Low)             |
   //+------------------------------------------------------------------+
   bool IsVolatilityAbnormal()
   {
      return (m_currentRegime == REGIME_VOLATILE ||
              m_currentRegime == REGIME_QUIET);
   }

   //+------------------------------------------------------------------+
   //| Get Current Regime                                                |
   //+------------------------------------------------------------------+
   ENUM_REGIME GetCurrentRegime()
   {
      return m_currentRegime;
   }

   //+------------------------------------------------------------------+
   //| Get Regime Name String                                            |
   //+------------------------------------------------------------------+
   string GetRegimeName()
   {
      switch(m_currentRegime)
      {
         case REGIME_RANGING:   return "Ranging (Suitable)";
         case REGIME_TRENDING:  return "Trending (Avoid)";
         case REGIME_VOLATILE:  return "High Volatility (Avoid)";
         case REGIME_QUIET:     return "Low Volatility (Avoid)";
         default:               return "Unknown";
      }
   }

   //+------------------------------------------------------------------+
   //| Get Bars Since Last Regime Change                                 |
   //+------------------------------------------------------------------+
   int GetRegimeBarCount()
   {
      return m_regimeBarCount;
   }

   //+------------------------------------------------------------------+
   //| Get Time Since Last Regime Change                                 |
   //+------------------------------------------------------------------+
   int GetRegimeDurationMinutes()
   {
      if(m_lastRegimeChange == 0) return 0;
      return (int)((TimeCurrent() - m_lastRegimeChange) / 60);
   }

   //+------------------------------------------------------------------+
   //| Check if Regime is Stable (Has Been in Same Regime for N Bars)    |
   //+------------------------------------------------------------------+
   bool IsRegimeStable(int minBars = 3)
   {
      return (m_regimeBarCount >= minBars);
   }

   //+------------------------------------------------------------------+
   //| Get Detailed Regime Analysis                                      |
   //+------------------------------------------------------------------+
   string GetRegimeAnalysis()
   {
      if(m_indicators == NULL)
         return "Indicators not available";

      double adx = m_indicators.ADX(1);
      double atr = m_indicators.ATR(1);
      double atrBaseline = m_indicators.ATRBaseline(1);
      double volatilityRatio = m_indicators.GetVolatilityRatio(1);

      string analysis = "";

      analysis += StringFormat("ADX: %.2f (Threshold: %d)\n", adx, InpADXThreshold);
      analysis += StringFormat("ATR: %.5f\n", atr);
      analysis += StringFormat("ATR Baseline: %.5f\n", atrBaseline);
      analysis += StringFormat("Volatility Ratio: %.2f\n", volatilityRatio);
      analysis += StringFormat("  - Normal Range: %.2f - %.2f\n",
                               InpATRLowMultiplier, InpATRHighMultiplier);
      analysis += StringFormat("Current Regime: %s\n", GetRegimeName());
      analysis += StringFormat("Regime Duration: %d bars (%d min)\n",
                               m_regimeBarCount, GetRegimeDurationMinutes());
      analysis += StringFormat("Trading Allowed: %s\n",
                               IsRegimeSuitable() ? "YES" : "NO");

      return analysis;
   }

   //+------------------------------------------------------------------+
   //| Get Reason Why Trading is Blocked (if applicable)                 |
   //+------------------------------------------------------------------+
   string GetBlockReason()
   {
      if(IsRegimeSuitable())
         return "";  // Not blocked

      switch(m_currentRegime)
      {
         case REGIME_TRENDING:
            return StringFormat("Market is trending (ADX=%.2f > %d)",
                                m_indicators.ADX(1), InpADXThreshold);

         case REGIME_VOLATILE:
            return StringFormat("Volatility too high (Ratio=%.2f > %.2f)",
                                m_indicators.GetVolatilityRatio(1),
                                InpATRHighMultiplier);

         case REGIME_QUIET:
            return StringFormat("Volatility too low (Ratio=%.2f < %.2f)",
                                m_indicators.GetVolatilityRatio(1),
                                InpATRLowMultiplier);

         default:
            return "Unknown regime";
      }
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Regime Status                                        |
   //+------------------------------------------------------------------+
   void PrintRegimeStatus()
   {
      Print("=== Regime Filter Status ===");
      Print(GetRegimeAnalysis());

      if(!IsRegimeSuitable())
      {
         PrintFormat("*** BLOCKED: %s ***", GetBlockReason());
      }
   }
};

#endif // REGIME_FILTER_MQH

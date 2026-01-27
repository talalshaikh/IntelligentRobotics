//+------------------------------------------------------------------+
//|                                                 RegimeLogger.mqh |
//|                                        Mean Reversion EA v1.0    |
//|                    Logs regime data for walk-forward analysis    |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef REGIME_LOGGER_MQH
#define REGIME_LOGGER_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| Regime Statistics Structure                                       |
//+------------------------------------------------------------------+
struct SRegimeStats
{
   datetime    periodStart;
   datetime    periodEnd;
   double      avgADX;
   double      avgATR;
   double      avgATRBaseline;
   double      avgVolatilityRatio;
   int         rangingBars;
   int         trendingBars;
   int         volatileBars;
   int         quietBars;
   int         totalBars;
   string      dominantRegime;

   void Reset()
   {
      periodStart = 0;
      periodEnd = 0;
      avgADX = 0;
      avgATR = 0;
      avgATRBaseline = 0;
      avgVolatilityRatio = 0;
      rangingBars = 0;
      trendingBars = 0;
      volatileBars = 0;
      quietBars = 0;
      totalBars = 0;
      dominantRegime = "";
   }
};

//+------------------------------------------------------------------+
//| CRegimeLogger Class                                               |
//+------------------------------------------------------------------+
class CRegimeLogger
{
private:
   string         m_symbol;
   ENUM_TIMEFRAMES m_timeframe;
   int            m_fileHandle;
   string         m_filename;

   // Running totals for current period
   double         m_sumADX;
   double         m_sumATR;
   double         m_sumATRBaseline;
   double         m_sumVolatilityRatio;
   int            m_rangingCount;
   int            m_trendingCount;
   int            m_volatileCount;
   int            m_quietCount;
   int            m_barCount;
   datetime       m_periodStart;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CRegimeLogger()
   {
      m_symbol = "";
      m_timeframe = PERIOD_CURRENT;
      m_fileHandle = INVALID_HANDLE;
      m_filename = "";
      ResetPeriod();
   }

   //+------------------------------------------------------------------+
   //| Destructor                                                        |
   //+------------------------------------------------------------------+
   ~CRegimeLogger()
   {
      CloseFile();
   }

   //+------------------------------------------------------------------+
   //| Initialize Logger                                                 |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol, ENUM_TIMEFRAMES timeframe)
   {
      m_symbol = symbol;
      m_timeframe = timeframe;
      m_filename = "RegimeLog_" + m_symbol + "_" + EnumToString(m_timeframe) + ".csv";

      // Open file for writing
      m_fileHandle = FileOpen(m_filename, FILE_WRITE | FILE_CSV | FILE_COMMON, ',');

      if(m_fileHandle == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Cannot open regime log file: %s", m_filename);
         return false;
      }

      // Write header
      FileWrite(m_fileHandle,
                "PeriodStart", "PeriodEnd", "Symbol", "Timeframe",
                "AvgADX", "AvgATR", "AvgATRBaseline", "AvgVolatilityRatio",
                "RangingBars", "TrendingBars", "VolatileBars", "QuietBars",
                "TotalBars", "DominantRegime", "RegimeScore");

      m_periodStart = TimeCurrent();

      PrintFormat("[INFO] RegimeLogger initialized: %s", m_filename);
      return true;
   }

   //+------------------------------------------------------------------+
   //| Reset Period Counters                                             |
   //+------------------------------------------------------------------+
   void ResetPeriod()
   {
      m_sumADX = 0;
      m_sumATR = 0;
      m_sumATRBaseline = 0;
      m_sumVolatilityRatio = 0;
      m_rangingCount = 0;
      m_trendingCount = 0;
      m_volatileCount = 0;
      m_quietCount = 0;
      m_barCount = 0;
      m_periodStart = TimeCurrent();
   }

   //+------------------------------------------------------------------+
   //| Record Bar Data                                                   |
   //+------------------------------------------------------------------+
   void RecordBar(double adx, double atr, double atrBaseline)
   {
      m_barCount++;
      m_sumADX += adx;
      m_sumATR += atr;
      m_sumATRBaseline += atrBaseline;

      double volRatio = (atrBaseline > 0) ? atr / atrBaseline : 1.0;
      m_sumVolatilityRatio += volRatio;

      // Classify this bar
      ENUM_REGIME regime = ClassifyBar(adx, volRatio);

      switch(regime)
      {
         case REGIME_RANGING:  m_rangingCount++;  break;
         case REGIME_TRENDING: m_trendingCount++; break;
         case REGIME_VOLATILE: m_volatileCount++; break;
         case REGIME_QUIET:    m_quietCount++;    break;
         default: break;
      }
   }

   //+------------------------------------------------------------------+
   //| Classify Single Bar Regime                                        |
   //+------------------------------------------------------------------+
   ENUM_REGIME ClassifyBar(double adx, double volRatio)
   {
      // High volatility takes precedence
      if(volRatio > InpATRHighMultiplier)
         return REGIME_VOLATILE;

      // Low volatility
      if(volRatio < InpATRLowMultiplier)
         return REGIME_QUIET;

      // Trending vs Ranging
      if(adx > InpADXThreshold)
         return REGIME_TRENDING;

      return REGIME_RANGING;
   }

   //+------------------------------------------------------------------+
   //| Get Current Period Stats                                          |
   //+------------------------------------------------------------------+
   SRegimeStats GetPeriodStats()
   {
      SRegimeStats stats;
      stats.Reset();

      if(m_barCount == 0)
         return stats;

      stats.periodStart = m_periodStart;
      stats.periodEnd = TimeCurrent();
      stats.avgADX = m_sumADX / m_barCount;
      stats.avgATR = m_sumATR / m_barCount;
      stats.avgATRBaseline = m_sumATRBaseline / m_barCount;
      stats.avgVolatilityRatio = m_sumVolatilityRatio / m_barCount;
      stats.rangingBars = m_rangingCount;
      stats.trendingBars = m_trendingCount;
      stats.volatileBars = m_volatileCount;
      stats.quietBars = m_quietCount;
      stats.totalBars = m_barCount;
      stats.dominantRegime = GetDominantRegime();

      return stats;
   }

   //+------------------------------------------------------------------+
   //| Get Dominant Regime for Period                                    |
   //+------------------------------------------------------------------+
   string GetDominantRegime()
   {
      int maxCount = m_rangingCount;
      string dominant = "RANGING";

      if(m_trendingCount > maxCount)
      {
         maxCount = m_trendingCount;
         dominant = "TRENDING";
      }
      if(m_volatileCount > maxCount)
      {
         maxCount = m_volatileCount;
         dominant = "VOLATILE";
      }
      if(m_quietCount > maxCount)
      {
         maxCount = m_quietCount;
         dominant = "QUIET";
      }

      return dominant;
   }

   //+------------------------------------------------------------------+
   //| Calculate Regime Score (higher = more suitable for mean reversion)|
   //+------------------------------------------------------------------+
   double GetRegimeScore()
   {
      if(m_barCount == 0) return 0;

      // Score based on:
      // - High % of ranging bars = good
      // - Low volatility ratio = good
      // - Low ADX = good

      double rangingPct = (double)m_rangingCount / m_barCount * 100;
      double avgVolRatio = m_sumVolatilityRatio / m_barCount;
      double avgADX = m_sumADX / m_barCount;

      // Score formula (0-100, higher = better for mean reversion)
      double score = rangingPct * 0.5;  // 50% weight on ranging bars
      score += MathMax(0, (1.0 - MathAbs(avgVolRatio - 1.0)) * 25);  // 25% weight on normal volatility
      score += MathMax(0, (1.0 - avgADX / 50.0) * 25);  // 25% weight on low ADX

      return MathMin(100, MathMax(0, score));
   }

   //+------------------------------------------------------------------+
   //| Write Period to Log File                                          |
   //+------------------------------------------------------------------+
   void WritePeriod()
   {
      if(m_fileHandle == INVALID_HANDLE || m_barCount == 0)
         return;

      SRegimeStats stats = GetPeriodStats();
      double score = GetRegimeScore();

      FileWrite(m_fileHandle,
                TimeToString(stats.periodStart, TIME_DATE),
                TimeToString(stats.periodEnd, TIME_DATE),
                m_symbol,
                EnumToString(m_timeframe),
                DoubleToString(stats.avgADX, 2),
                DoubleToString(stats.avgATR, 5),
                DoubleToString(stats.avgATRBaseline, 5),
                DoubleToString(stats.avgVolatilityRatio, 2),
                IntegerToString(stats.rangingBars),
                IntegerToString(stats.trendingBars),
                IntegerToString(stats.volatileBars),
                IntegerToString(stats.quietBars),
                IntegerToString(stats.totalBars),
                stats.dominantRegime,
                DoubleToString(score, 1));

      FileFlush(m_fileHandle);
   }

   //+------------------------------------------------------------------+
   //| End Period and Start New One                                      |
   //+------------------------------------------------------------------+
   void EndPeriod()
   {
      WritePeriod();
      ResetPeriod();
   }

   //+------------------------------------------------------------------+
   //| Check if Period Should End (Weekly)                               |
   //+------------------------------------------------------------------+
   bool ShouldEndPeriod()
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);

      // End period on Friday close or after 1 week
      if(dt.day_of_week == 5 && dt.hour >= 20)
         return true;

      // Or after N bars (168 bars = 1 week on H1)
      if(m_barCount >= 168)
         return true;

      return false;
   }

   //+------------------------------------------------------------------+
   //| Close File                                                        |
   //+------------------------------------------------------------------+
   void CloseFile()
   {
      if(m_fileHandle != INVALID_HANDLE)
      {
         // Write final period
         WritePeriod();
         FileClose(m_fileHandle);
         m_fileHandle = INVALID_HANDLE;
         PrintFormat("[INFO] Regime log saved: %s", m_filename);
      }
   }

   //+------------------------------------------------------------------+
   //| Print Current Regime Summary                                      |
   //+------------------------------------------------------------------+
   void PrintSummary()
   {
      if(m_barCount == 0)
      {
         Print("No regime data collected yet");
         return;
      }

      SRegimeStats stats = GetPeriodStats();

      Print("=== Regime Summary ===");
      PrintFormat("Period: %s to %s",
                  TimeToString(stats.periodStart, TIME_DATE),
                  TimeToString(stats.periodEnd, TIME_DATE));
      PrintFormat("Bars: %d", stats.totalBars);
      PrintFormat("Avg ADX: %.2f", stats.avgADX);
      PrintFormat("Avg Volatility Ratio: %.2f", stats.avgVolatilityRatio);
      PrintFormat("Ranging: %d (%.1f%%)", stats.rangingBars,
                  (double)stats.rangingBars / stats.totalBars * 100);
      PrintFormat("Trending: %d (%.1f%%)", stats.trendingBars,
                  (double)stats.trendingBars / stats.totalBars * 100);
      PrintFormat("Volatile: %d (%.1f%%)", stats.volatileBars,
                  (double)stats.volatileBars / stats.totalBars * 100);
      PrintFormat("Quiet: %d (%.1f%%)", stats.quietBars,
                  (double)stats.quietBars / stats.totalBars * 100);
      PrintFormat("Dominant: %s", stats.dominantRegime);
      PrintFormat("Mean Reversion Score: %.1f/100", GetRegimeScore());
   }
};

#endif // REGIME_LOGGER_MQH

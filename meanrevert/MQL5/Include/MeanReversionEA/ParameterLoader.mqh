//+------------------------------------------------------------------+
//|                                              ParameterLoader.mqh |
//|                                        Mean Reversion EA v1.0    |
//|            Load Parameters and Metrics from External Files       |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"

#ifndef PARAMETER_LOADER_MQH
#define PARAMETER_LOADER_MQH

#include "Defines.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| Optimized Parameters Structure                                    |
//+------------------------------------------------------------------+
struct SOptimizedParams
{
   int      bbPeriod;
   double   bbDeviation;
   int      rsiPeriod;
   int      rsiOversold;
   int      rsiOverbought;
   double   atrMultiplier;
   double   riskRewardRatio;
   datetime optimizationDate;
   string   symbol;
   bool     isValid;

   void Reset()
   {
      bbPeriod = 20;
      bbDeviation = 2.0;
      rsiPeriod = 14;
      rsiOversold = 30;
      rsiOverbought = 70;
      atrMultiplier = 1.5;
      riskRewardRatio = 2.0;
      optimizationDate = 0;
      symbol = "";
      isValid = false;
   }
};

//+------------------------------------------------------------------+
//| CParameterLoader Class                                            |
//| Handles loading parameters and metrics from .set and .csv files  |
//+------------------------------------------------------------------+
class CParameterLoader
{
private:
   string            m_symbol;
   string            m_paramsFilePath;
   string            m_metricsFilePath;
   SOptimizedParams  m_loadedParams;
   SBaselineMetrics  m_loadedMetrics;
   bool              m_useExternalParams;

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                       |
   //+------------------------------------------------------------------+
   CParameterLoader()
   {
      m_symbol = "";
      m_paramsFilePath = "";
      m_metricsFilePath = "";
      m_useExternalParams = false;
      m_loadedParams.Reset();
      m_loadedMetrics.Reset();
   }

   //+------------------------------------------------------------------+
   //| Initialize with Symbol                                            |
   //+------------------------------------------------------------------+
   bool Initialize(string symbol)
   {
      m_symbol = symbol;

      // Build file paths
      m_paramsFilePath = PARAMS_FILE_PREFIX + m_symbol + ".csv";
      m_metricsFilePath = METRICS_FILE_PREFIX + m_symbol + ".csv";

      PrintFormat("[INFO] ParameterLoader initialized for %s", m_symbol);
      PrintFormat("[INFO] Params file: %s", m_paramsFilePath);
      PrintFormat("[INFO] Metrics file: %s", m_metricsFilePath);

      return true;
   }

   //+------------------------------------------------------------------+
   //| Load Optimized Parameters from File                               |
   //+------------------------------------------------------------------+
   bool LoadParameters()
   {
      m_loadedParams.Reset();

      int handle = FileOpen(m_paramsFilePath, FILE_READ | FILE_CSV | FILE_SHARE_READ, ',');

      if(handle == INVALID_HANDLE)
      {
         PrintFormat("[WARN] Cannot open params file: %s (Error: %d)",
                     m_paramsFilePath, GetLastError());
         return false;
      }

      // Skip header line
      if(!FileIsEnding(handle))
      {
         string header = FileReadString(handle);
      }

      // Read parameter values
      if(!FileIsEnding(handle))
      {
         m_loadedParams.symbol = FileReadString(handle);
         m_loadedParams.bbPeriod = (int)FileReadNumber(handle);
         m_loadedParams.bbDeviation = FileReadNumber(handle);
         m_loadedParams.rsiPeriod = (int)FileReadNumber(handle);
         m_loadedParams.rsiOversold = (int)FileReadNumber(handle);
         m_loadedParams.rsiOverbought = (int)FileReadNumber(handle);
         m_loadedParams.atrMultiplier = FileReadNumber(handle);
         m_loadedParams.riskRewardRatio = FileReadNumber(handle);
         m_loadedParams.optimizationDate = (datetime)FileReadNumber(handle);
         m_loadedParams.isValid = true;
      }

      FileClose(handle);

      if(m_loadedParams.isValid)
      {
         PrintFormat("[INFO] Parameters loaded from file:");
         PrintFormat("  BB Period: %d, Deviation: %.2f",
                     m_loadedParams.bbPeriod, m_loadedParams.bbDeviation);
         PrintFormat("  RSI: %d (OS=%d, OB=%d)",
                     m_loadedParams.rsiPeriod, m_loadedParams.rsiOversold,
                     m_loadedParams.rsiOverbought);
         PrintFormat("  ATR Mult: %.2f, RR: %.2f",
                     m_loadedParams.atrMultiplier, m_loadedParams.riskRewardRatio);
         PrintFormat("  Optimized: %s",
                     TimeToString(m_loadedParams.optimizationDate));
      }

      return m_loadedParams.isValid;
   }

   //+------------------------------------------------------------------+
   //| Load Baseline Metrics from File                                   |
   //+------------------------------------------------------------------+
   bool LoadMetrics()
   {
      m_loadedMetrics.Reset();

      int handle = FileOpen(m_metricsFilePath, FILE_READ | FILE_CSV | FILE_SHARE_READ, ',');

      if(handle == INVALID_HANDLE)
      {
         PrintFormat("[WARN] Cannot open metrics file: %s (Error: %d)",
                     m_metricsFilePath, GetLastError());
         return false;
      }

      // Skip header line
      if(!FileIsEnding(handle))
      {
         string header = FileReadString(handle);
      }

      // Read metric values
      if(!FileIsEnding(handle))
      {
         string symbol = FileReadString(handle);
         m_loadedMetrics.maxDrawdown = FileReadNumber(handle);
         m_loadedMetrics.winRate = FileReadNumber(handle);
         m_loadedMetrics.profitFactor = FileReadNumber(handle);
         m_loadedMetrics.avgTradesPerWeek = FileReadNumber(handle);
         m_loadedMetrics.sharpeRatio = FileReadNumber(handle);
         m_loadedMetrics.optimizationDate = (datetime)FileReadNumber(handle);
         m_loadedMetrics.paramsHash = FileReadString(handle);
      }

      FileClose(handle);

      PrintFormat("[INFO] Metrics loaded from file:");
      PrintFormat("  Max DD: %.2f%%, Win Rate: %.2f%%, PF: %.2f",
                  m_loadedMetrics.maxDrawdown,
                  m_loadedMetrics.winRate,
                  m_loadedMetrics.profitFactor);

      return true;
   }

   //+------------------------------------------------------------------+
   //| Save Parameters to File                                           |
   //+------------------------------------------------------------------+
   bool SaveParameters(SOptimizedParams& params)
   {
      int handle = FileOpen(m_paramsFilePath, FILE_WRITE | FILE_CSV, ',');

      if(handle == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Cannot create params file: %s", m_paramsFilePath);
         return false;
      }

      // Write header
      FileWrite(handle, "Symbol", "BBPeriod", "BBDeviation", "RSIPeriod",
                "RSIOversold", "RSIOverbought", "ATRMultiplier",
                "RiskRewardRatio", "OptimizationDate");

      // Write values
      FileWrite(handle, params.symbol, params.bbPeriod, params.bbDeviation,
                params.rsiPeriod, params.rsiOversold, params.rsiOverbought,
                params.atrMultiplier, params.riskRewardRatio,
                (long)params.optimizationDate);

      FileClose(handle);

      PrintFormat("[INFO] Parameters saved to: %s", m_paramsFilePath);
      return true;
   }

   //+------------------------------------------------------------------+
   //| Save Baseline Metrics to File                                     |
   //+------------------------------------------------------------------+
   bool SaveMetrics(SBaselineMetrics& metrics)
   {
      int handle = FileOpen(m_metricsFilePath, FILE_WRITE | FILE_CSV, ',');

      if(handle == INVALID_HANDLE)
      {
         PrintFormat("[ERROR] Cannot create metrics file: %s", m_metricsFilePath);
         return false;
      }

      // Write header
      FileWrite(handle, "Symbol", "MaxDrawdown", "WinRate", "ProfitFactor",
                "AvgTradesPerWeek", "SharpeRatio", "OptimizationDate", "ParamsHash");

      // Write values
      FileWrite(handle, m_symbol, metrics.maxDrawdown, metrics.winRate,
                metrics.profitFactor, metrics.avgTradesPerWeek,
                metrics.sharpeRatio, (long)metrics.optimizationDate,
                metrics.paramsHash);

      FileClose(handle);

      PrintFormat("[INFO] Metrics saved to: %s", m_metricsFilePath);
      return true;
   }

   //+------------------------------------------------------------------+
   //| Get Loaded Parameters                                             |
   //+------------------------------------------------------------------+
   SOptimizedParams GetLoadedParams()
   {
      return m_loadedParams;
   }

   //+------------------------------------------------------------------+
   //| Get Loaded Metrics                                                |
   //+------------------------------------------------------------------+
   SBaselineMetrics GetLoadedMetrics()
   {
      return m_loadedMetrics;
   }

   //+------------------------------------------------------------------+
   //| Check if External Parameters are Available                        |
   //+------------------------------------------------------------------+
   bool HasExternalParams()
   {
      return m_loadedParams.isValid;
   }

   //+------------------------------------------------------------------+
   //| Check if Parameters are Recent (Within Last Week)                 |
   //+------------------------------------------------------------------+
   bool AreParamsRecent(int maxDays = 7)
   {
      if(!m_loadedParams.isValid) return false;

      datetime now = TimeCurrent();
      datetime paramDate = m_loadedParams.optimizationDate;

      int daysDiff = (int)((now - paramDate) / 86400);

      return (daysDiff <= maxDays);
   }

   //+------------------------------------------------------------------+
   //| Check if Files Exist                                              |
   //+------------------------------------------------------------------+
   bool DoFilesExist()
   {
      bool paramsExist = FileIsExist(m_paramsFilePath);
      bool metricsExist = FileIsExist(m_metricsFilePath);

      return (paramsExist && metricsExist);
   }

   //+------------------------------------------------------------------+
   //| Create Sample Parameter File (For Testing)                        |
   //+------------------------------------------------------------------+
   bool CreateSampleFiles()
   {
      // Create sample parameters
      SOptimizedParams sampleParams;
      sampleParams.symbol = m_symbol;
      sampleParams.bbPeriod = 20;
      sampleParams.bbDeviation = 2.0;
      sampleParams.rsiPeriod = 14;
      sampleParams.rsiOversold = 30;
      sampleParams.rsiOverbought = 70;
      sampleParams.atrMultiplier = 1.5;
      sampleParams.riskRewardRatio = 2.0;
      sampleParams.optimizationDate = TimeCurrent();
      sampleParams.isValid = true;

      if(!SaveParameters(sampleParams))
         return false;

      // Create sample metrics
      SBaselineMetrics sampleMetrics;
      sampleMetrics.maxDrawdown = 10.0;
      sampleMetrics.winRate = 45.0;
      sampleMetrics.profitFactor = 1.5;
      sampleMetrics.avgTradesPerWeek = 8.0;
      sampleMetrics.sharpeRatio = 1.2;
      sampleMetrics.optimizationDate = TimeCurrent();
      sampleMetrics.paramsHash = "SAMPLE";

      if(!SaveMetrics(sampleMetrics))
         return false;

      Print("[INFO] Sample files created successfully");
      return true;
   }

   //+------------------------------------------------------------------+
   //| Get File Paths Info                                               |
   //+------------------------------------------------------------------+
   string GetFilePathsInfo()
   {
      string info = "";
      info += StringFormat("Params File: %s (%s)\n",
                           m_paramsFilePath,
                           FileIsExist(m_paramsFilePath) ? "EXISTS" : "NOT FOUND");
      info += StringFormat("Metrics File: %s (%s)\n",
                           m_metricsFilePath,
                           FileIsExist(m_metricsFilePath) ? "EXISTS" : "NOT FOUND");
      return info;
   }

   //+------------------------------------------------------------------+
   //| Debug: Print Loaded Data                                          |
   //+------------------------------------------------------------------+
   void PrintLoadedData()
   {
      Print("=== Parameter Loader Status ===");
      Print(GetFilePathsInfo());

      if(m_loadedParams.isValid)
      {
         Print("--- Loaded Parameters ---");
         PrintFormat("BB: %d, %.2f", m_loadedParams.bbPeriod, m_loadedParams.bbDeviation);
         PrintFormat("RSI: %d (%d/%d)", m_loadedParams.rsiPeriod,
                     m_loadedParams.rsiOversold, m_loadedParams.rsiOverbought);
         PrintFormat("ATR Mult: %.2f, RR: %.2f",
                     m_loadedParams.atrMultiplier, m_loadedParams.riskRewardRatio);
      }
      else
      {
         Print("No parameters loaded - using input defaults");
      }

      Print("--- Loaded Metrics ---");
      PrintFormat("Max DD: %.2f%%, WR: %.2f%%, PF: %.2f",
                  m_loadedMetrics.maxDrawdown,
                  m_loadedMetrics.winRate,
                  m_loadedMetrics.profitFactor);
   }
};

#endif // PARAMETER_LOADER_MQH

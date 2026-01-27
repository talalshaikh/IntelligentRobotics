//+------------------------------------------------------------------+
//|                                          WalkForwardSelector.mq5 |
//|                                        Mean Reversion EA v1.0    |
//|              Selects robust parameters from optimization results |
//+------------------------------------------------------------------+
#property copyright "MeanReversionEA"
#property link      ""
#property version   "1.00"
#property script_show_inputs

//+------------------------------------------------------------------+
//| Input Parameters                                                  |
//+------------------------------------------------------------------+
input string   InpOptResultsFile = "OptimizationResults.csv";  // Optimization results CSV file
input string   InpOutputSetFile  = "LiveParams.set";           // Output .set file name
input double   InpMinProfitFactor = 1.3;    // Minimum Profit Factor
input double   InpMaxDrawdown     = 15.0;   // Maximum Drawdown %
input int      InpMinTrades       = 15;     // Minimum Trade Count
input double   InpMinRecoveryFactor = 1.5;  // Minimum Recovery Factor

//+------------------------------------------------------------------+
//| Optimization Result Structure                                     |
//+------------------------------------------------------------------+
struct SOptResult
{
   int      passNumber;
   double   profit;
   double   profitFactor;
   double   maxDrawdown;
   double   recoveryFactor;
   int      trades;
   double   winRate;
   double   sharpeRatio;
   double   score;          // Calculated composite score

   // Parameters (add more as needed)
   int      bbPeriod;
   double   bbDeviation;
   int      rsiPeriod;
   int      rsiOversold;
   int      rsiOverbought;
   int      adxThreshold;
   double   atrMultiplier;
   double   riskPercent;
};

//+------------------------------------------------------------------+
//| Global Variables                                                  |
//+------------------------------------------------------------------+
SOptResult g_results[];
int g_resultCount = 0;

//+------------------------------------------------------------------+
//| Script Entry Point                                                |
//+------------------------------------------------------------------+
void OnStart()
{
   Print("===========================================");
   Print("Walk-Forward Parameter Selector");
   Print("===========================================");

   //--- Load optimization results
   if(!LoadOptimizationResults())
   {
      Print("[ERROR] Failed to load optimization results");
      Print("Please export optimization results from Strategy Tester:");
      Print("1. Run optimization in Strategy Tester");
      Print("2. Right-click on results → Export to XML/CSV");
      Print("3. Save as: ", InpOptResultsFile);
      return;
   }

   PrintFormat("[INFO] Loaded %d optimization results", g_resultCount);

   //--- Filter results by minimum criteria
   int validCount = FilterResults();
   PrintFormat("[INFO] %d results pass minimum criteria", validCount);

   if(validCount == 0)
   {
      Print("[ERROR] No results meet minimum criteria. Consider relaxing thresholds.");
      return;
   }

   //--- Calculate composite scores
   CalculateScores();

   //--- Sort by score (descending)
   SortByScore();

   //--- Display top 10 results
   PrintTopResults(10);

   //--- Select the best robust result
   int bestIndex = SelectBestRobust();

   if(bestIndex < 0)
   {
      Print("[ERROR] Could not select a robust parameter set");
      return;
   }

   //--- Save selected parameters to .set file
   if(SaveParameterSet(bestIndex))
   {
      Print("===========================================");
      PrintFormat("[SUCCESS] Parameters saved to: %s", InpOutputSetFile);
      Print("===========================================");
      PrintSelectedParameters(bestIndex);
   }
}

//+------------------------------------------------------------------+
//| Load Optimization Results from CSV                                |
//+------------------------------------------------------------------+
bool LoadOptimizationResults()
{
   int handle = FileOpen(InpOptResultsFile, FILE_READ | FILE_CSV | FILE_COMMON, ',');

   if(handle == INVALID_HANDLE)
   {
      // Try alternate location
      handle = FileOpen(InpOptResultsFile, FILE_READ | FILE_CSV, ',');
      if(handle == INVALID_HANDLE)
         return false;
   }

   // Skip header row
   string header = FileReadString(handle);

   ArrayResize(g_results, 1000);
   g_resultCount = 0;

   while(!FileIsEnding(handle))
   {
      SOptResult result;

      // Read standard columns (adjust based on your export format)
      result.passNumber = (int)StringToInteger(FileReadString(handle));
      result.profit = StringToDouble(FileReadString(handle));
      result.trades = (int)StringToInteger(FileReadString(handle));
      result.profitFactor = StringToDouble(FileReadString(handle));
      result.maxDrawdown = StringToDouble(FileReadString(handle));
      result.recoveryFactor = StringToDouble(FileReadString(handle));
      result.winRate = StringToDouble(FileReadString(handle));
      result.sharpeRatio = StringToDouble(FileReadString(handle));

      // Read parameters (adjust column order based on your export)
      result.bbPeriod = (int)StringToInteger(FileReadString(handle));
      result.bbDeviation = StringToDouble(FileReadString(handle));
      result.rsiPeriod = (int)StringToInteger(FileReadString(handle));
      result.rsiOversold = (int)StringToInteger(FileReadString(handle));
      result.rsiOverbought = (int)StringToInteger(FileReadString(handle));
      result.adxThreshold = (int)StringToInteger(FileReadString(handle));
      result.atrMultiplier = StringToDouble(FileReadString(handle));
      result.riskPercent = StringToDouble(FileReadString(handle));

      result.score = 0;

      if(result.trades > 0)  // Valid result
      {
         g_results[g_resultCount] = result;
         g_resultCount++;

         if(g_resultCount >= ArraySize(g_results))
            ArrayResize(g_results, g_resultCount + 500);
      }
   }

   FileClose(handle);
   ArrayResize(g_results, g_resultCount);

   return (g_resultCount > 0);
}

//+------------------------------------------------------------------+
//| Filter Results by Minimum Criteria                                |
//+------------------------------------------------------------------+
int FilterResults()
{
   int validCount = 0;

   for(int i = 0; i < g_resultCount; i++)
   {
      bool isValid = true;

      // Apply filters
      if(g_results[i].profitFactor < InpMinProfitFactor) isValid = false;
      if(g_results[i].maxDrawdown > InpMaxDrawdown) isValid = false;
      if(g_results[i].trades < InpMinTrades) isValid = false;
      if(g_results[i].recoveryFactor < InpMinRecoveryFactor) isValid = false;
      if(g_results[i].profit <= 0) isValid = false;

      if(isValid)
      {
         // Mark as valid by keeping positive score potential
         g_results[i].score = 1;
         validCount++;
      }
      else
      {
         // Mark as invalid
         g_results[i].score = -1;
      }
   }

   return validCount;
}

//+------------------------------------------------------------------+
//| Calculate Composite Scores                                        |
//+------------------------------------------------------------------+
void CalculateScores()
{
   // Find normalization ranges from valid results only
   double maxProfit = 0, maxPF = 0, maxRF = 0, maxSharpe = 0;
   double minDD = 100;

   for(int i = 0; i < g_resultCount; i++)
   {
      if(g_results[i].score < 0) continue;  // Skip invalid

      if(g_results[i].profit > maxProfit) maxProfit = g_results[i].profit;
      if(g_results[i].profitFactor > maxPF) maxPF = g_results[i].profitFactor;
      if(g_results[i].recoveryFactor > maxRF) maxRF = g_results[i].recoveryFactor;
      if(g_results[i].sharpeRatio > maxSharpe) maxSharpe = g_results[i].sharpeRatio;
      if(g_results[i].maxDrawdown < minDD) minDD = g_results[i].maxDrawdown;
   }

   // Calculate composite score for each valid result
   // Formula: Score = (PF_norm * 0.3) + (RF_norm * 0.25) + (DD_norm * 0.25) + (Sharpe_norm * 0.2)

   for(int i = 0; i < g_resultCount; i++)
   {
      if(g_results[i].score < 0) continue;  // Skip invalid

      double pfNorm = (maxPF > 0) ? g_results[i].profitFactor / maxPF : 0;
      double rfNorm = (maxRF > 0) ? g_results[i].recoveryFactor / maxRF : 0;
      double ddNorm = (g_results[i].maxDrawdown > 0) ? minDD / g_results[i].maxDrawdown : 0;
      double sharpeNorm = (maxSharpe > 0) ? g_results[i].sharpeRatio / maxSharpe : 0;

      // Weighted composite score (emphasizes stability over raw profit)
      g_results[i].score = (pfNorm * 0.30) +      // Profit Factor: 30%
                           (rfNorm * 0.25) +      // Recovery Factor: 25%
                           (ddNorm * 0.25) +      // Low Drawdown: 25%
                           (sharpeNorm * 0.20);   // Sharpe Ratio: 20%

      // Bonus for higher trade count (more statistically significant)
      if(g_results[i].trades >= 30)
         g_results[i].score *= 1.1;
      else if(g_results[i].trades >= 20)
         g_results[i].score *= 1.05;
   }
}

//+------------------------------------------------------------------+
//| Sort Results by Score (Descending)                                |
//+------------------------------------------------------------------+
void SortByScore()
{
   // Simple bubble sort (adequate for optimization result counts)
   for(int i = 0; i < g_resultCount - 1; i++)
   {
      for(int j = i + 1; j < g_resultCount; j++)
      {
         if(g_results[j].score > g_results[i].score)
         {
            SOptResult temp = g_results[i];
            g_results[i] = g_results[j];
            g_results[j] = temp;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Print Top N Results                                               |
//+------------------------------------------------------------------+
void PrintTopResults(int topN)
{
   Print("");
   Print("=== Top ", topN, " Robust Results ===");
   Print("Rank | Score | Profit | PF | DD% | Trades | RF | Sharpe");
   Print("----------------------------------------------------------");

   int count = 0;
   for(int i = 0; i < g_resultCount && count < topN; i++)
   {
      if(g_results[i].score <= 0) continue;

      count++;
      PrintFormat("#%d | %.3f | $%.0f | %.2f | %.1f%% | %d | %.2f | %.2f",
                  count,
                  g_results[i].score,
                  g_results[i].profit,
                  g_results[i].profitFactor,
                  g_results[i].maxDrawdown,
                  g_results[i].trades,
                  g_results[i].recoveryFactor,
                  g_results[i].sharpeRatio);
   }
   Print("");
}

//+------------------------------------------------------------------+
//| Select Best Robust Parameter Set                                  |
//+------------------------------------------------------------------+
int SelectBestRobust()
{
   // Don't just pick #1 - verify it's not an outlier
   // Check if top result's profit is >2x the median of top 10
   // If so, it might be overfitted - pick #2 or #3 instead

   if(g_resultCount == 0) return -1;

   // Find median profit of top 10 valid results
   double profits[];
   ArrayResize(profits, 10);
   int count = 0;

   for(int i = 0; i < g_resultCount && count < 10; i++)
   {
      if(g_results[i].score > 0)
      {
         profits[count] = g_results[i].profit;
         count++;
      }
   }

   if(count == 0) return -1;

   ArrayResize(profits, count);
   ArraySort(profits);
   double medianProfit = profits[count / 2];

   // Check if #1 is an outlier
   for(int i = 0; i < g_resultCount; i++)
   {
      if(g_results[i].score <= 0) continue;

      // Skip if profit is >2.5x median (potential overfit)
      if(g_results[i].profit > medianProfit * 2.5 && i == 0)
      {
         PrintFormat("[WARN] Top result profit ($%.0f) is >2.5x median ($%.0f) - skipping as potential overfit",
                     g_results[i].profit, medianProfit);
         continue;
      }

      return i;
   }

   return 0;  // Default to first if all checks pass
}

//+------------------------------------------------------------------+
//| Save Parameter Set to .set File                                   |
//+------------------------------------------------------------------+
bool SaveParameterSet(int index)
{
   if(index < 0 || index >= g_resultCount)
      return false;

   SOptResult result = g_results[index];

   int handle = FileOpen(InpOutputSetFile, FILE_WRITE | FILE_TXT | FILE_COMMON);
   if(handle == INVALID_HANDLE)
      return false;

   // Write .set file format
   FileWriteString(handle, "; Mean Reversion EA - Optimized Parameters\n");
   FileWriteString(handle, "; Generated by WalkForwardSelector\n");
   FileWriteString(handle, "; Date: " + TimeToString(TimeCurrent(), TIME_DATE) + "\n");
   FileWriteString(handle, StringFormat("; Score: %.3f | PF: %.2f | DD: %.1f%% | Trades: %d\n",
                   result.score, result.profitFactor, result.maxDrawdown, result.trades));
   FileWriteString(handle, ";\n");

   // Strategy Parameters
   FileWriteString(handle, StringFormat("InpBBPeriod=%d\n", result.bbPeriod));
   FileWriteString(handle, StringFormat("InpBBDeviation=%.1f\n", result.bbDeviation));
   FileWriteString(handle, StringFormat("InpRSIPeriod=%d\n", result.rsiPeriod));
   FileWriteString(handle, StringFormat("InpRSIOversold=%d\n", result.rsiOversold));
   FileWriteString(handle, StringFormat("InpRSIOverbought=%d\n", result.rsiOverbought));
   FileWriteString(handle, StringFormat("InpADXThreshold=%d\n", result.adxThreshold));
   FileWriteString(handle, StringFormat("InpATRMultiplier=%.1f\n", result.atrMultiplier));
   FileWriteString(handle, StringFormat("InpRiskPercent=%.1f\n", result.riskPercent));

   FileClose(handle);
   return true;
}

//+------------------------------------------------------------------+
//| Print Selected Parameters                                         |
//+------------------------------------------------------------------+
void PrintSelectedParameters(int index)
{
   if(index < 0 || index >= g_resultCount)
      return;

   SOptResult result = g_results[index];

   Print("");
   Print("=== Selected Parameters ===");
   PrintFormat("BB Period: %d", result.bbPeriod);
   PrintFormat("BB Deviation: %.1f", result.bbDeviation);
   PrintFormat("RSI Period: %d", result.rsiPeriod);
   PrintFormat("RSI Oversold: %d", result.rsiOversold);
   PrintFormat("RSI Overbought: %d", result.rsiOverbought);
   PrintFormat("ADX Threshold: %d", result.adxThreshold);
   PrintFormat("ATR Multiplier: %.1f", result.atrMultiplier);
   PrintFormat("Risk Percent: %.1f%%", result.riskPercent);
   Print("");
   Print("=== Expected Performance ===");
   PrintFormat("Profit Factor: %.2f", result.profitFactor);
   PrintFormat("Max Drawdown: %.1f%%", result.maxDrawdown);
   PrintFormat("Recovery Factor: %.2f", result.recoveryFactor);
   PrintFormat("Win Rate: %.1f%%", result.winRate);
   PrintFormat("Trade Count: %d", result.trades);
   Print("");
}
//+------------------------------------------------------------------+

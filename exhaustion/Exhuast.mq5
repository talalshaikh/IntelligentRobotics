//+------------------------------------------------------------------+
//| Extreme Exhaustion Levels (MT5)                                  |
//| Ported from Extreme1.mq4                                         |
//|                                                                  |
//| Notes                                                            |
//| - "LegacyRepaintingMode" = true  attempts to mimic the MT4 logic |
//|   (uses future bars when calculating historical values).          |
//| - "LegacyRepaintingMode" = false shifts the scan window into the |
//|   past so each bar uses only its own and older data.              |
//+------------------------------------------------------------------+
#property copyright ""
#property link      ""
#property version   "1.00"

#property indicator_separate_window
#property indicator_buffers 6
#property indicator_plots   4

#property indicator_label1  "Extreme"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrRed
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1

#property indicator_label2  "Signal"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrBlue
#property indicator_style2  STYLE_SOLID
#property indicator_width2  1

#property indicator_label3  "BB Upper"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrGray
#property indicator_style3  STYLE_SOLID
#property indicator_width3  1

#property indicator_label4  "BB Lower"
#property indicator_type4   DRAW_LINE
#property indicator_color4  clrGray
#property indicator_style4  STYLE_SOLID
#property indicator_width4  1

//--- inputs (kept close to the MT4 version)
input int            Processed        = 2000;
input int            Control_Period   = 14;

input int            Signal_Period    = 5;
input ENUM_MA_METHOD Signal_Method    = MODE_SMA;

input int            BB_Up_Period     = 12;
input double         BB_Up_Deviation  = 2.0;

input int            BB_Dn_Period     = 12;
input double         BB_Dn_Deviation  = 2.0;

input double         levelOb          = 6.0;
input double         levelOs          = -6.0;
input double         extremelevelOb   = 10.0;
input double         extremelevelOs   = -10.0;

input bool           alertsOn                 = true;
input bool           alertsOnObOs             = false;
input bool           alertsOnExtremeObOs      = true;
input bool           alertsOnCurrent          = false;
input bool           alertsMessage            = true;
input bool           alertsSound              = true;
input bool           alertsEmail              = false;
input bool           alertsNotify             = false;
input string         soundfile                = "alert2.wav";

input bool           arrowsVisible            = true;
input string         arrowsIdentifier         = "vertex arrows1";
input double         arrowsUpperGap           = 1.0;
input double         arrowsLowerGap           = 1.0;

input bool           arrowsOnObOs             = true;
input color          arrowsObOsUpColor        = (color)C'50,205,50';     // LimeGreen
input color          arrowsObOsDnColor        = clrRed;
input int            arrowsObOsUpCode         = 241;
input int            arrowsObOsDnCode         = 242;
input int            arrowsObOsUpSize         = 1;
input int            arrowsObOsDnSize         = 1;

input bool           arrowsOnExtremeObOs      = true;
input color          arrowsExtremeObOsUpColor = (color)C'0,191,255';     // DeepSkyBlue
input color          arrowsExtremeObOsDnColor = (color)C'219,112,147';   // PaleVioletRed
input int            arrowsExtremeObOsUpCode  = 159;
input int            arrowsExtremeObOsDnCode  = 159;
input int            arrowsExtremeObOsUpSize  = 5;
input int            arrowsExtremeObOsDnSize  = 5;

//--- if true, behaviour is close to MT4 (repaints)
//--- if false, scan window is shifted into the past (non repainting)
input bool           LegacyRepaintingMode     = false;

//--- buffers
double values[];
double signal[];
double band_up[];
double band_dn[];
double trend1[];
double trend2[];

//--- handles
int atrHandle = INVALID_HANDLE;

//+------------------------------------------------------------------+
//| Utility                                                         |
//+------------------------------------------------------------------+
int PeriodBarsFromTimeframe()
{
   int sec = PeriodSeconds(_Period);
   if(sec <= 0) return 1;
   int minutes = (int)MathRound((double)sec / 60.0);
   if(minutes < 1) minutes = 1;
   return minutes;
}

void DeleteArrows()
{
   string prefix = arrowsIdentifier + ":";
   int total = ObjectsTotal(0, -1, -1);
   for(int i = total - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, prefix) == 0)
         ObjectDelete(0, name);
   }
}

void DrawArrow(const string &nameAdd,
               const datetime t,
               const double price,
               const color theColor,
               const int theCode,
               const int theWidth)
{
   string name = arrowsIdentifier + ":" + nameAdd + ":" + IntegerToString((long)t);
   ObjectDelete(0, name);
   if(!ObjectCreate(0, name, OBJ_ARROW, 0, t, price))
      return;

   ObjectSetInteger(0, name, OBJPROP_ARROWCODE, theCode);
   ObjectSetInteger(0, name, OBJPROP_COLOR, theColor);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, theWidth);
}

void DoAlert(datetime &previousTime, string &previousAlert,
             const datetime barTime, const string &doWhat)
{
   if(previousAlert == doWhat && previousTime == barTime)
      return;

   previousAlert = doWhat;
   previousTime  = barTime;

   string message = _Symbol + " at " + TimeToString(TimeLocal(), TIME_SECONDS) + " Vertex " + doWhat;
   if(alertsMessage) Alert(message);
   if(alertsNotify)  SendNotification(message);
   if(alertsEmail)   SendMail(_Symbol + " Vertex ", message);
   if(alertsSound)   PlaySound(soundfile);
}

//--- simple Bollinger on array (SMA + stdev)
bool BollingerOnArray(const double &src[], const int rates_total,
                      const int period, const double deviation,
                      const int shift,
                      double &upper, double &lower)
{
   if(period <= 1)
   {
      upper = src[shift];
      lower = src[shift];
      return true;
   }

   int last = shift + period - 1;
   if(last >= rates_total)
      return false;

   double sum = 0.0;
   for(int i = shift; i <= last; i++)
      sum += src[i];
   double mean = sum / (double)period;

   double var = 0.0;
   for(int i = shift; i <= last; i++)
   {
      double d = src[i] - mean;
      var += d * d;
   }
   double stdev = MathSqrt(var / (double)period);

   upper = mean + deviation * stdev;
   lower = mean - deviation * stdev;
   return true;
}

//--- moving average on array
void MAOnArray(const double &src[], double &dst[], const int rates_total,
               const int period, const ENUM_MA_METHOD method,
               const int maxIndex)
{
   if(period <= 1)
   {
      for(int i = maxIndex; i >= 0; i--)
         dst[i] = src[i];
      return;
   }

   if(method == MODE_EMA)
   {
      double alpha = 2.0 / (period + 1.0);
      dst[maxIndex] = src[maxIndex];
      for(int i = maxIndex - 1; i >= 0; i--)
         dst[i] = alpha * src[i] + (1.0 - alpha) * dst[i + 1];
      return;
   }

   if(method == MODE_SMMA)
   {
      dst[maxIndex] = src[maxIndex];
      for(int i = maxIndex - 1; i >= 0; i--)
         dst[i] = (dst[i + 1] * (period - 1) + src[i]) / (double)period;
      return;
   }

   if(method == MODE_LWMA)
   {
      int wsum = period * (period + 1) / 2;
      for(int shift = maxIndex; shift >= 0; shift--)
      {
         int last = shift + period - 1;
         if(last >= rates_total)
         {
            dst[shift] = EMPTY_VALUE;
            continue;
         }

         double sum = 0.0;
         int w = period;
         for(int i = shift; i <= last; i++)
         {
            sum += src[i] * (double)w;
            w--;
         }
         dst[shift] = sum / (double)wsum;
      }
      return;
   }

   // MODE_SMA (default)
   for(int shift = maxIndex; shift >= 0; shift--)
   {
      int last = shift + period - 1;
      if(last >= rates_total)
      {
         dst[shift] = EMPTY_VALUE;
         continue;
      }

      double sum = 0.0;
      for(int i = shift; i <= last; i++)
         sum += src[i];
      dst[shift] = sum / (double)period;
   }
}

//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
{
   SetIndexBuffer(0, values,  INDICATOR_DATA);
   SetIndexBuffer(1, signal,  INDICATOR_DATA);
   SetIndexBuffer(2, band_up, INDICATOR_DATA);
   SetIndexBuffer(3, band_dn, INDICATOR_DATA);
   SetIndexBuffer(4, trend1,  INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, trend2,  INDICATOR_CALCULATIONS);

   ArraySetAsSeries(values,  true);
   ArraySetAsSeries(signal,  true);
   ArraySetAsSeries(band_up, true);
   ArraySetAsSeries(band_dn, true);
   ArraySetAsSeries(trend1,  true);
   ArraySetAsSeries(trend2,  true);

   IndicatorSetString(INDICATOR_SHORTNAME, "Extreme Exhaustion Levels (MT5)");

   // levels
   IndicatorSetInteger(INDICATOR_LEVELS, 4);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, levelOb);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 1, levelOs);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 2, extremelevelOb);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 3, extremelevelOs);
   IndicatorSetInteger(INDICATOR_LEVELCOLOR, 0, (color)C'186,85,211');   // MediumOrchid-ish
   IndicatorSetInteger(INDICATOR_LEVELCOLOR, 1, (color)C'186,85,211');
   IndicatorSetInteger(INDICATOR_LEVELCOLOR, 2, (color)C'186,85,211');
   IndicatorSetInteger(INDICATOR_LEVELCOLOR, 3, (color)C'186,85,211');

   atrHandle = iATR(_Symbol, _Period, 20);

   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   DeleteArrows();
   if(atrHandle != INVALID_HANDLE)
      IndicatorRelease(atrHandle);
}

//+------------------------------------------------------------------+
//| OnCalculate                                                      |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < 3)
      return 0;

   int periodBars = PeriodBarsFromTimeframe();

   // how many recent bars to process (like MT4)
   int limit = Processed;
   if(limit > rates_total - 2)
      limit = rates_total - 2;
   if(limit < 0)
      return 0;

   // compute extra bars so MA / BB have enough older data
   int maxSmooth = Signal_Period;
   if(BB_Up_Period > maxSmooth) maxSmooth = BB_Up_Period;
   if(BB_Dn_Period > maxSmooth) maxSmooth = BB_Dn_Period;

   int extra = Control_Period + periodBars + maxSmooth + 5;
   int maxIndex = limit + extra;
   if(maxIndex > rates_total - 1)
      maxIndex = rates_total - 1;

   // ATR values for arrow spacing
   static double atr[];
   if(arrowsVisible && atrHandle != INVALID_HANDLE)
   {
      ArraySetAsSeries(atr, true);
      CopyBuffer(atrHandle, 0, 0, limit + 10, atr);
   }

   // 1) main exhaustion values
   for(int idx = maxIndex; idx >= 0; idx--)
   {
      int counter = 0;
      double complex_up = 0.0;
      double complex_dn = 0.0;
      double trigger_high = -1e100;
      double trigger_low  =  1e100;

      while(counter < Control_Period)
      {
         double sum_up = 0.0;
         double sum_dn = 0.0;

         int offset = idx + counter;
         if(offset > rates_total - 1)
            break;

         int start, end;
         if(LegacyRepaintingMode)
         {
            // MT4 behaviour (repaints): window goes from offset to offset - periodBars
            start = offset;
            end   = offset - periodBars;
            if(end < 0) end = 0;
         }
         else
         {
            // non repainting: shift the same window into the past
            // window goes from offset + periodBars down to offset
            start = offset + periodBars;
            if(start > rates_total - 1) start = rates_total - 1;
            end = offset;
         }

         for(int j = start; j >= end; j--)
         {
            double ph = high[j];
            double pl = low[j];
            double pc = close[j];

            if(ph > trigger_high)
            {
               trigger_high = ph;
               sum_up += pc;
            }
            if(pl < trigger_low)
            {
               trigger_low = pl;
               sum_dn += pc;
            }
         }

         complex_up += sum_up;
         complex_dn += sum_dn;
         counter++;
      }

      if(complex_dn != 0.0 && complex_up != 0.0)
         values[idx] = (complex_dn / complex_up) - (complex_up / complex_dn);
      else
         values[idx] = (idx == maxIndex ? 0.0 : values[idx + 1]);
   }

   // 2) signal and bands
   MAOnArray(values, signal, rates_total, Signal_Period, Signal_Method, maxIndex);

   for(int idx = maxIndex; idx >= 0; idx--)
   {
      double up, dn;
      if(BollingerOnArray(values, rates_total, BB_Up_Period, BB_Up_Deviation, idx, up, dn))
         band_up[idx] = up;
      else
         band_up[idx] = EMPTY_VALUE;

      if(BollingerOnArray(values, rates_total, BB_Dn_Period, BB_Dn_Deviation, idx, up, dn))
         band_dn[idx] = dn;
      else
         band_dn[idx] = EMPTY_VALUE;
   }

   // 3) trend states and arrows (only for the processed recent bars)
   for(int idx = maxIndex; idx >= 0; idx--)
   {
      if(idx == maxIndex)
      {
         trend1[idx] = 0.0;
         trend2[idx] = 0.0;
      }
      else
      {
         trend1[idx] = trend1[idx + 1];
         trend2[idx] = trend2[idx + 1];
      }

      if(values[idx] > levelOb)        trend1[idx] = -1.0;
      if(values[idx] < levelOs)        trend1[idx] =  1.0;
      if(values[idx] > extremelevelOb) trend2[idx] = -1.0;
      if(values[idx] < extremelevelOs) trend2[idx] =  1.0;

      if(!arrowsVisible)
         continue;

      if(idx > limit)
         continue;

      // delete and redraw arrows for this bar
      string tkey = IntegerToString((long)time[idx]);
      ObjectDelete(0, arrowsIdentifier + ":1:" + tkey);
      ObjectDelete(0, arrowsIdentifier + ":2:" + tkey);

      double gap = 0.0;
      if(ArraySize(atr) > idx)
         gap = atr[idx];

      if(arrowsOnObOs && trend1[idx] != trend1[idx + 1])
      {
         if(trend1[idx] == 1.0)
         {
            double price = low[idx] - arrowsLowerGap * (gap * 0.5);
            DrawArrow("1", time[idx], price, arrowsObOsUpColor, arrowsObOsUpCode, arrowsObOsUpSize);
         }
         if(trend1[idx] == -1.0)
         {
            double price = high[idx] + arrowsUpperGap * (gap * 0.5);
            DrawArrow("1", time[idx], price, arrowsObOsDnColor, arrowsObOsDnCode, arrowsObOsDnSize);
         }
      }

      if(arrowsOnExtremeObOs && trend2[idx] != trend2[idx + 1])
      {
         if(trend2[idx] == 1.0)
         {
            double price = low[idx] - arrowsLowerGap * (gap * 1.0);
            DrawArrow("2", time[idx], price, arrowsExtremeObOsUpColor, arrowsExtremeObOsUpCode, arrowsExtremeObOsUpSize);
         }
         if(trend2[idx] == -1.0)
         {
            double price = high[idx] + arrowsUpperGap * (gap * 1.0);
            DrawArrow("2", time[idx], price, arrowsExtremeObOsDnColor, arrowsExtremeObOsDnCode, arrowsExtremeObOsDnSize);
         }
      }
   }

   // 4) alerts
   if(alertsOn)
   {
      int whichBar = alertsOnCurrent ? 0 : 1;
      if(whichBar + 1 < rates_total)
      {
         static datetime time1 = 0;
         static string   mess1 = "";
         if(alertsOnObOs && trend1[whichBar] != trend1[whichBar + 1])
         {
            if(trend1[whichBar] == 1.0)  DoAlert(time1, mess1, time[whichBar], "crossing oversold");
            if(trend1[whichBar] == -1.0) DoAlert(time1, mess1, time[whichBar], "crossing overbought");
         }

         static datetime time2 = 0;
         static string   mess2 = "";
         if(alertsOnExtremeObOs && trend2[whichBar] != trend2[whichBar + 1])
         {
            if(trend2[whichBar] == 1.0)  DoAlert(time2, mess2, time[whichBar], "crossing extreme oversold");
            if(trend2[whichBar] == -1.0) DoAlert(time2, mess2, time[whichBar], "crossing extreme overbought");
         }
      }
   }

   return rates_total;
}

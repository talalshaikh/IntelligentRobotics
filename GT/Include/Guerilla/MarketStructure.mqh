#ifndef GUERILLA_INCLUDE_MARKETSTRUCTURE_MQH
#define GUERILLA_INCLUDE_MARKETSTRUCTURE_MQH

#include <Guerilla\GuerillaCore.mqh>

//+------------------------------------------------------------------+
//| Fractal handle lifecycle                                        |
//+------------------------------------------------------------------+
bool InitMarketStructure()
  {
   if(g_fractalsHandle!=INVALID_HANDLE)
      return(true);

   g_fractalsHandle=iFractals(_Symbol,_Period);
   if(g_fractalsHandle==INVALID_HANDLE)
     {
      Print("Failed to create iFractals handle. Error:",GetLastError());
      return(false);
     }

   return(true);
  }

void DeinitMarketStructure()
  {
   if(g_fractalsHandle==INVALID_HANDLE)
      return;

   IndicatorRelease(g_fractalsHandle);
   g_fractalsHandle=INVALID_HANDLE;
  }

//+------------------------------------------------------------------+
//| Swing calculation helpers                                        |
//+------------------------------------------------------------------+
double GetSwingHigh(const int lookback)
  {
   if(g_fractalsHandle==INVALID_HANDLE || lookback<=0)
      return(0.0);

   const int barsToCopy=MathMax(lookback+2,3);
   double upperBuffer[];
   ArraySetAsSeries(upperBuffer,true);

   const int copied=CopyBuffer(g_fractalsHandle,0,0,barsToCopy,upperBuffer);
   if(copied<=2)
      return(0.0);

   double swingValue=0.0;
   bool swingFound=false;
   const int endIndex=MathMin(copied,lookback+2);

   for(int i=2; i<endIndex; i++)
     {
      const double value=upperBuffer[i];
      if(value==EMPTY_VALUE)
         continue;

      if(!swingFound || value>swingValue)
        {
         swingValue=value;
         swingFound=true;
        }
     }

   return(swingFound?swingValue:0.0);
  }

double GetSwingLow(const int lookback)
  {
   if(g_fractalsHandle==INVALID_HANDLE || lookback<=0)
      return(0.0);

   const int barsToCopy=MathMax(lookback+2,3);
   double lowerBuffer[];
   ArraySetAsSeries(lowerBuffer,true);

   const int copied=CopyBuffer(g_fractalsHandle,1,0,barsToCopy,lowerBuffer);
   if(copied<=2)
      return(0.0);

   double swingValue=0.0;
   bool swingFound=false;
   const int endIndex=MathMin(copied,lookback+2);

   for(int i=2; i<endIndex; i++)
     {
      const double value=lowerBuffer[i];
      if(value==EMPTY_VALUE)
         continue;

      if(!swingFound || value<swingValue)
        {
         swingValue=value;
         swingFound=true;
        }
     }

   return(swingFound?swingValue:0.0);
  }

//+------------------------------------------------------------------+
//| Swing confirmation helpers                                       |
//+------------------------------------------------------------------+
bool IsNewSwingHigh()
  {
   if(g_fractalsHandle==INVALID_HANDLE)
      return(false);

   double upper[3];
   ArraySetAsSeries(upper,true);
   if(CopyBuffer(g_fractalsHandle,0,0,3,upper)!=3)
      return(false);

   return(upper[2]!=EMPTY_VALUE);
  }

bool IsNewSwingLow()
  {
   if(g_fractalsHandle==INVALID_HANDLE)
      return(false);

   double lower[3];
   ArraySetAsSeries(lower,true);
   if(CopyBuffer(g_fractalsHandle,1,0,3,lower)!=3)
      return(false);

   return(lower[2]!=EMPTY_VALUE);
  }

#endif // GUERILLA_INCLUDE_MARKETSTRUCTURE_MQH

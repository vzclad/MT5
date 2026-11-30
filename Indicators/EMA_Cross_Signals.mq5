//+------------------------------------------------------------------+
//|                                            EMA_Cross_Signals.mq5 |
//|  Fast/Slow EMA crossover with RSI filter, Buy/Sell arrows+alerts |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 4
#property indicator_plots   4

#property indicator_label1  "Fast EMA"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_width1  2

#property indicator_label2  "Slow EMA"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrOrange
#property indicator_width2  2

#property indicator_label3  "Buy"
#property indicator_type3   DRAW_ARROW
#property indicator_color3  clrLime
#property indicator_width3  2

#property indicator_label4  "Sell"
#property indicator_type4   DRAW_ARROW
#property indicator_color4  clrRed
#property indicator_width4  2

//--- inputs
input int    InpFastPeriod   = 9;     // Fast EMA period
input int    InpSlowPeriod   = 21;    // Slow EMA period
input bool   InpUseRSIFilter = true;  // Use RSI filter
input int    InpRSIPeriod    = 14;    // RSI period
input double InpRSIBuyMin    = 50.0;  // Buy only if RSI above
input double InpRSISellMax   = 50.0;  // Sell only if RSI below
input bool   InpAlerts       = true;  // Popup alerts
input bool   InpPush         = false; // Mobile push notifications

//--- buffers
double FastBuf[], SlowBuf[], BuyBuf[], SellBuf[];
int    hFast = INVALID_HANDLE, hSlow = INVALID_HANDLE, hRSI = INVALID_HANDLE;
datetime lastAlertBar = 0;

//+------------------------------------------------------------------+
int OnInit()
{
   if(InpFastPeriod >= InpSlowPeriod)
   {
      Print("Fast period must be smaller than slow period");
      return(INIT_PARAMETERS_INCORRECT);
   }

   SetIndexBuffer(0, FastBuf, INDICATOR_DATA);
   SetIndexBuffer(1, SlowBuf, INDICATOR_DATA);
   SetIndexBuffer(2, BuyBuf,  INDICATOR_DATA);
   SetIndexBuffer(3, SellBuf, INDICATOR_DATA);

   PlotIndexSetInteger(2, PLOT_ARROW, 233); // up arrow
   PlotIndexSetInteger(3, PLOT_ARROW, 234); // down arrow
   PlotIndexSetDouble(2, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(3, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   hFast = iMA(_Symbol, _Period, InpFastPeriod, 0, MODE_EMA, PRICE_CLOSE);
   hSlow = iMA(_Symbol, _Period, InpSlowPeriod, 0, MODE_EMA, PRICE_CLOSE);
   hRSI  = iRSI(_Symbol, _Period, InpRSIPeriod, PRICE_CLOSE);
   if(hFast == INVALID_HANDLE || hSlow == INVALID_HANDLE || hRSI == INVALID_HANDLE)
   {
      Print("Failed to create indicator handles");
      return(INIT_FAILED);
   }

   IndicatorSetString(INDICATOR_SHORTNAME,
      StringFormat("EMA Cross (%d/%d)", InpFastPeriod, InpSlowPeriod));
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(hFast != INVALID_HANDLE) IndicatorRelease(hFast);
   if(hSlow != INVALID_HANDLE) IndicatorRelease(hSlow);
   if(hRSI  != INVALID_HANDLE) IndicatorRelease(hRSI);
}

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
   if(rates_total < InpSlowPeriod + 2) return(0);

   static double rsi[];
   if(CopyBuffer(hFast, 0, 0, rates_total, FastBuf) <= 0) return(0);
   if(CopyBuffer(hSlow, 0, 0, rates_total, SlowBuf) <= 0) return(0);
   if(CopyBuffer(hRSI,  0, 0, rates_total, rsi)     <= 0) return(0);

   int start = (prev_calculated > 1) ? prev_calculated - 1 : InpSlowPeriod + 1;
   double atrOffset;

   for(int i = start; i < rates_total; i++)
   {
      BuyBuf[i]  = EMPTY_VALUE;
      SellBuf[i] = EMPTY_VALUE;

      // signal is confirmed on closed bar (i-1 vs i-2) and drawn on i-1
      int c = i - 1, p = i - 2;
      if(p < 0) continue;

      bool crossUp   = FastBuf[p] <= SlowBuf[p] && FastBuf[c] > SlowBuf[c];
      bool crossDown = FastBuf[p] >= SlowBuf[p] && FastBuf[c] < SlowBuf[c];

      if(InpUseRSIFilter)
      {
         crossUp   = crossUp   && rsi[c] > InpRSIBuyMin;
         crossDown = crossDown && rsi[c] < InpRSISellMax;
      }

      atrOffset = (high[c] - low[c]) * 0.5;
      if(crossUp)   BuyBuf[c]  = low[c]  - atrOffset;
      if(crossDown) SellBuf[c] = high[c] + atrOffset;

      // alert only once, on the newest closed bar
      if(i == rates_total - 1 && (crossUp || crossDown) && time[c] != lastAlertBar
         && prev_calculated > 0)
      {
         lastAlertBar = time[c];
         string msg = StringFormat("%s %s: %s signal (EMA %d/%d) @ %s",
                        _Symbol, EnumToString(_Period),
                        crossUp ? "BUY" : "SELL",
                        InpFastPeriod, InpSlowPeriod,
                        DoubleToString(close[c], _Digits));
         if(InpAlerts) Alert(msg);
         if(InpPush)   SendNotification(msg);
      }
   }
   return(rates_total);
}
//+------------------------------------------------------------------+

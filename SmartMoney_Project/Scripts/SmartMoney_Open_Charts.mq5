//+------------------------------------------------------------------+
//|                                       SmartMoney_Open_Charts.mq5 |
//|   Puts SmartMoney_Signal on this chart and SmartMoney_Suite on a |
//|   second chart, then saves a picture of both in MQL5\Files.      |
//|   It never trades.                                               |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.00"

bool Put(long id, string name)
{
   ResetLastError();
   int h = iCustom(ChartSymbol(id), ChartPeriod(id), "SmartMoney\\" + name);
   bool ok = (h != INVALID_HANDLE) && ChartIndicatorAdd(id, 0, h);
   Print("SMCHART: ", name, ok ? " added" : " FAILED ", ok ? "" : (string)GetLastError());
   return ok;
}

void OnStart()
{
   long a = ChartID(), b = ChartOpen(_Symbol, _Period);
   Put(a, "SmartMoney_Signal");
   if(b > 0) Put(b, "SmartMoney_Suite");
   Sleep(20000);
   ChartRedraw(a);
   if(b > 0) ChartRedraw(b);
   Sleep(1000);
   Print("SMCHART: signal picture ", ChartScreenShot(a, "SM_signal.png", 1600, 900));
   if(b > 0) Print("SMCHART: suite picture ", ChartScreenShot(b, "SM_suite.png", 1600, 900));
   for(int i = 0; i < ChartIndicatorsTotal(a, 0); i++) Print("SMCHART: chart 1 has ", ChartIndicatorName(a, 0, i));
   if(b > 0) for(int i = 0; i < ChartIndicatorsTotal(b, 0); i++) Print("SMCHART: chart 2 has ", ChartIndicatorName(b, 0, i));
}

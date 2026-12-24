//+------------------------------------------------------------------+
//|                                   SmartMoney_Close_EA_Charts.mq5 |
//|   Closes only the charts that run SmartMoney_Signal_Tester, so   |
//|   the EA can be attached again with new inputs and never runs    |
//|   twice. Other charts and EAs are not touched. Never trades.     |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.00"

void OnStart()
{
   Sleep(5000);
   int n = 0;
   for(long id = ChartFirst(); id >= 0;)
   {
      long nx = ChartNext(id);
      if(id != ChartID() && ChartGetString(id, CHART_EXPERT_NAME) == "SmartMoney_Signal_Tester" && ChartClose(id)) n++;
      id = nx;
   }
   Print("SMCLOSE: EA charts closed ", n);
   ChartClose(0);
}

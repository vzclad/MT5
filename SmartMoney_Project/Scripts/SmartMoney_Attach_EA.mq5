//+------------------------------------------------------------------+
//|                                        SmartMoney_Attach_EA.mq5  |
//|   Puts SmartMoney_Signal_Tester on ONE normal chart from the     |
//|   template SmartMoney_EA.tpl (the EA saves it on a demo account).|
//|   A chart opened by a start-up file is lost at the next restart, |
//|   this one stays. Old charts of the same EA are closed first, so |
//|   it never runs twice. Demo account only.                        |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.00"

void OnStart()
{
   Sleep(5000);
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) { Print("SMATTACH: not a demo account, stopped"); return; }
   int closed = 0;
   for(long id = ChartFirst(); id >= 0;)
   {
      long nx = ChartNext(id);
      if(id != ChartID() && (ChartGetString(id, CHART_EXPERT_NAME) == "SmartMoney_Signal_Tester" || StringFind(ChartSymbol(id), "_SMTEST") > 0) && ChartClose(id)) closed++;
      id = nx;
   }
   Sleep(1000);
   long c = ChartOpen(_Symbol, PERIOD_H1);
   bool ok = (c > 0) && ChartApplyTemplate(c, "SmartMoney_EA.tpl");
   Sleep(6000);
   int n = 0;
   for(long id = ChartFirst(); id >= 0; id = ChartNext(id)) if(ChartGetString(id, CHART_EXPERT_NAME) == "SmartMoney_Signal_Tester") n++;
   Print("SMATTACH: old charts closed ", closed, "  template ", ok ? "applied" : "FAILED " + (string)GetLastError(), "  charts with the EA now ", n);
   if(n == 1) ChartClose(0);
}

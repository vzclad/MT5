//+------------------------------------------------------------------+
//|                                       SmartMoney_Open_Charts.mq5 |
//|   Opens one chart with SmartMoney_Signal and one with            |
//|   SmartMoney_Suite (or finds them if already open), sets a       |
//|   readable zoom and saves pictures in MQL5\Files. Never trades.  |
//|   Each indicator goes through a template: attached from another  |
//|   chart it would draw its panel on the wrong chart.              |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.20"

long Find(string shortName)
{
   for(long id = ChartFirst(); id >= 0; id = ChartNext(id))
   {
      if(id == ChartID() || ChartSymbol(id) != _Symbol) continue;
      for(int i = 0; i < ChartIndicatorsTotal(id, 0); i++) if(ChartIndicatorName(id, 0, i) == shortName) return id;
   }
   return -1;
}

long Get(string file, string shortName)
{
   long id = Find(shortName);
   if(id >= 0) { Print("SMOPEN: ", shortName, " found on an open chart", ChartApplyTemplate(id, file + ".tpl") ? ", template applied again" : ""); return id; }
   int h = iCustom(_Symbol, _Period, "SmartMoney\\" + file);
   if(h == INVALID_HANDLE || !ChartIndicatorAdd(0, 0, h)) { Print("SMOPEN: ", file, " FAILED ", GetLastError()); return -1; }
   Sleep(3000);
   ChartSaveTemplate(0, file);
   ChartIndicatorDelete(0, 0, shortName);
   IndicatorRelease(h);
   Sleep(1000);
   id = ChartOpen(_Symbol, _Period);
   if(id <= 0 || !ChartApplyTemplate(id, file + ".tpl")) { Print("SMOPEN: ", file, " template FAILED ", GetLastError()); return -1; }
   Print("SMOPEN: ", shortName, " opened on a new chart");
   return id;
}

void Style(long id)
{
   if(id < 0) return;
   ChartSetInteger(id, CHART_SHOW_GRID, false);
   ChartSetInteger(id, CHART_SCALE, 2);
   ChartSetInteger(id, CHART_SHIFT, true);
   ChartSetInteger(id, CHART_AUTOSCROLL, true);
   ChartNavigate(id, CHART_END);
   ChartRedraw(id);
}

// picture at the chart's own size: another size cuts the panel
bool Shot(long id, string f)
{
   return ChartScreenShot(id, f, (int)ChartGetInteger(id, CHART_WIDTH_IN_PIXELS), (int)ChartGetInteger(id, CHART_HEIGHT_IN_PIXELS));
}

void OnStart()
{
   for(long id = ChartFirst(); id >= 0;)                    // empty charts left by tests on the test symbol
   {
      long nx = ChartNext(id);
      if(id != ChartID() && StringFind(ChartSymbol(id), "_SMTEST") > 0) ChartClose(id);
      id = nx;
   }
   Sleep(5000);
   long a = Get("SmartMoney_Signal", "SmartMoney Signal");
   long b = Get("SmartMoney_Suite", "SmartMoney Suite");
   Sleep(2000);
   Style(a); Style(b);
   Sleep(20000);
   if(a >= 0) Print("SMOPEN: signal picture ", Shot(a, "SM_signal.png"));
   if(b >= 0) Print("SMOPEN: suite picture ", Shot(b, "SM_suite.png"));
   for(long id = ChartFirst(); id >= 0; id = ChartNext(id))
      Print("SMOPEN: open chart ", ChartSymbol(id), " ", EnumToString(ChartPeriod(id)), " indicators ", ChartIndicatorsTotal(id, 0),
            " EA '", ChartGetString(id, CHART_EXPERT_NAME), "'", id == ChartID() ? "  (this script's chart, closing)" : "");
   Print("SMOPEN: END");
   if(a >= 0 && b >= 0) ChartClose(0);
}

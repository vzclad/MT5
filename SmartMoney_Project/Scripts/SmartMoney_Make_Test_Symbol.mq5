//+------------------------------------------------------------------+
//|                                  SmartMoney_Make_Test_Symbol.mq5 |
//|   Copies the chart symbol to a custom symbol <name>_SMTEST with  |
//|   normal trading hours (open all day, Sunday to Friday).         |
//|   Why: the Strategy Tester applies THIS week's sessions to every |
//|   past week, so a holiday week removes e.g. all Fridays.         |
//|   Only for back tests. It never trades.                          |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.10"
#property script_show_inputs
input datetime InpFrom = D'2018.01.01';   // Copy history from

void OnStart()
{
   string src = _Symbol, dst = src + "_SMTEST";
   bool custom = false;
   if(SymbolExist(dst, custom) && !custom) { Print("SMTEST: ", dst, " is a broker symbol, stopped"); return; }
   if(!custom && !CustomSymbolCreate(dst, "SmartMoney", src)) { Print("SMTEST: create failed ", GetLastError()); return; }
   for(int d = 0; d < 6; d++)                                         // Saturday stays closed
   {
      datetime a = 0, b = 86400;
      for(uint k = 1; k < 10; k++) { CustomSymbolSetSessionQuote(dst, (ENUM_DAY_OF_WEEK)d, k, 0, 0); CustomSymbolSetSessionTrade(dst, (ENUM_DAY_OF_WEEK)d, k, 0, 0); }
      if(!CustomSymbolSetSessionQuote(dst, (ENUM_DAY_OF_WEEK)d, 0, a, b) || !CustomSymbolSetSessionTrade(dst, (ENUM_DAY_OF_WEEK)d, 0, a, b))
         Print("SMTEST: session of day ", d, " failed ", GetLastError());
   }
   // M30 candles, each stored as one M1 bar (open, high, low, close kept): "Max bars in chart" limits M1 to
   // a few months, M30 gives years. Fine for this rule: it decides on H1 closes and its stop is 4 x ATR(H1) away.
   MqlRates r[];
   int n = -1;
   for(int k = 0; k < 60 && n <= 0; k++) { n = CopyRates(src, PERIOD_M30, InpFrom, TimeCurrent(), r); if(n <= 0) Sleep(1000); }
   for(int prev = -1, k = 0; k < 30 && n != prev; k++) { prev = n; Sleep(2000); n = CopyRates(src, PERIOD_M30, InpFrom, TimeCurrent(), r); }
   if(n <= 0) { Print("SMTEST: write failed, no history ", GetLastError()); return; }
   CustomRatesDelete(dst, 0, D'2100.01.01');
   int total = CustomRatesUpdate(dst, r);
   if(total <= 0) { Print("SMTEST: write failed ", GetLastError()); return; }
   datetime first = r[0].time, last = r[n - 1].time;
   SymbolSelect(dst, true);
   PrintFormat("SMTEST: DONE %s  M30 bars %d  %s - %s  max bars %d", dst, total, TimeToString(first), TimeToString(last), (int)TerminalInfoInteger(TERMINAL_MAXBARS));
}

//+------------------------------------------------------------------+
//|                                  SmartMoney_Make_Test_Symbol.mq5 |
//|   Copies the chart symbol to a custom symbol <name>_SMTEST with  |
//|   normal trading hours (open all day, Sunday to Friday).         |
//|   Why: the Strategy Tester applies THIS week's sessions to every |
//|   past week, so a holiday week removes e.g. all Fridays.         |
//|   Only for back tests. It never trades.                          |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.00"
#property script_show_inputs
input datetime InpFrom = D'2021.06.01';   // Copy M1 history from

void OnStart()
{
   string src = _Symbol, dst = src + "_SMTEST";
   bool custom = false;
   if(SymbolExist(dst, custom) && !custom) { Print("SMTEST: ", dst, " is a broker symbol, stopped"); return; }
   if(!custom && !CustomSymbolCreate(dst, "SmartMoney", src)) { Print("SMTEST: create failed ", GetLastError()); return; }
   for(int d = 0; d < 7; d++)
   {
      datetime a = 0, b = (d == 6) ? 0 : 86400;                       // Saturday closed
      for(uint k = 1; k < 10; k++) { CustomSymbolSetSessionQuote(dst, (ENUM_DAY_OF_WEEK)d, k, 0, 0); CustomSymbolSetSessionTrade(dst, (ENUM_DAY_OF_WEEK)d, k, 0, 0); }
      if(!CustomSymbolSetSessionQuote(dst, (ENUM_DAY_OF_WEEK)d, 0, a, b) || !CustomSymbolSetSessionTrade(dst, (ENUM_DAY_OF_WEEK)d, 0, a, b))
         Print("SMTEST: session of day ", d, " failed ", GetLastError());
   }
   long total = 0;
   datetime first = 0, last = 0;
   for(datetime t = InpFrom; t < TimeCurrent() && !IsStopped(); t += 14 * 86400)
   {
      MqlRates r[];
      int n = -1;
      for(int k = 0; k < 20 && n <= 0; k++) { n = CopyRates(src, PERIOD_M1, t, t + 14 * 86400 - 1, r); if(n <= 0) Sleep(150); }
      if(n <= 0) continue;
      if(CustomRatesReplace(dst, r[0].time, r[n - 1].time, r) < 0) { Print("SMTEST: write failed ", GetLastError()); return; }
      if(first == 0) first = r[0].time;
      last = r[n - 1].time;
      total += n;
   }
   SymbolSelect(dst, true);
   PrintFormat("SMTEST: DONE %s  M1 bars %I64d  %s - %s  max bars %d", dst, total, TimeToString(first), TimeToString(last), (int)TerminalInfoInteger(TERMINAL_MAXBARS));
}

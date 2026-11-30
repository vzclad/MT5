//+------------------------------------------------------------------+
//|                                        OANDA_OrderBook_Feeder.mq5 |
//|  Companion EA for OrderFlow_Liquidity_Map.                       |
//|                                                                  |
//|  Downloads OANDA's order book (real % of client buy/sell orders  |
//|  per price) and position book, and writes them to the MT5        |
//|  Common\Files\OFLM\ folder, where the indicator reads them.      |
//|                                                                  |
//|  Why an EA? MT5 does not allow WebRequest inside indicators.     |
//|  No external server is needed.                                   |
//|                                                                  |
//|  SETUP                                                           |
//|  1. Create a free OANDA practice (demo) account and generate a   |
//|     personal API token (My Account -> Manage API Access).        |
//|  2. MT5: Tools -> Options -> Expert Advisors ->                  |
//|     "Allow WebRequest for listed URL" and add                    |
//|        https://api-fxpractice.oanda.com                          |
//|     (or https://api-fxtrade.oanda.com for a live token)          |
//|  3. Attach this EA to any chart, paste the token, keep it running|
//|  Never share .set files that contain your token.                 |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.10"
#property description "Feeds OANDA order book / position book to OrderFlow_Liquidity_Map (Common Files)"

input string InpToken    = "";                                  // OANDA personal access token
input bool   InpPractice = true;                                // Practice (demo) token
input string InpPairs    = "XAU_USD,EUR_USD,GBP_USD,USD_JPY";   // OANDA instruments to download
input int    InpPollSec  = 120;                                 // Poll interval (seconds)
input double InpKeepPct  = 3.0;                                 // Keep buckets within +/- % of price

string Host() { return InpPractice ? "https://api-fxpractice.oanda.com" : "https://api-fxtrade.oanda.com"; }

int OnInit()
{
   if(StringLen(InpToken) < 10)
   {
      Alert("OANDA Feeder: paste your OANDA API token in the inputs.");
      return(INIT_PARAMETERS_INCORRECT);
   }
   EventSetTimer(MathMax(30, InpPollSec));
   FolderCreate("OFLM", FILE_COMMON);
   Poll();
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason) { EventKillTimer(); }
void OnTimer()                  { Poll(); }
void OnTick()                   {}

void Poll()
{
   string pairs[];
   int n = StringSplit(InpPairs, ',', pairs);
   for(int i = 0; i < n; i++)
   {
      string inst = pairs[i];
      StringTrimLeft(inst); StringTrimRight(inst);
      if(StringLen(inst) == 0) continue;
      Fetch(inst, "orderBook",    "_orderbook.csv");
      Fetch(inst, "positionBook", "_positionbook.csv");
   }
}

// value of "key":"value" (string-encoded numbers) starting from position 'from'
string JsonStr(const string &js, string key, int from, int &endPos)
{
   string pat = "\"" + key + "\":";
   int p = StringFind(js, pat, from);
   if(p < 0) { endPos = -1; return ""; }
   p += StringLen(pat);
   while(p < StringLen(js) && (StringGetCharacter(js, p) == ' ' || StringGetCharacter(js, p) == '"')) p++;
   int e = p;
   while(e < StringLen(js))
   {
      ushort ch = StringGetCharacter(js, e);
      if(ch == '"' || ch == ',' || ch == '}' || ch == ']') break;
      e++;
   }
   endPos = e;
   return StringSubstr(js, p, e - p);
}

// OANDA sends either UNIX seconds ("1732950000.000000000") or RFC3339 ("2026-11-30T10:00:00.000000000Z")
datetime ParseTime(string s)
{
   if(StringFind(s, "-") > 0)
   {
      string t = s;
      int dot = StringFind(t, ".");
      if(dot > 0) t = StringSubstr(t, 0, dot);
      StringReplace(t, "Z", "");
      StringReplace(t, "T", " ");
      StringReplace(t, "-", ".");
      return StringToTime(t);
   }
   return (datetime)(long)StringToDouble(s);
}

void Fetch(string inst, string endpoint, string suffix)
{
   string url = Host() + "/v3/instruments/" + inst + "/" + endpoint;
   string hdr = "Authorization: Bearer " + InpToken + "\r\nAccept-Datetime-Format: UNIX\r\n";
   char post[], res[];
   string rh;
   ResetLastError();
   int code = WebRequest("GET", url, hdr, 10000, post, res, rh);
   if(code == -1)
   {
      int err = GetLastError();
      Print("OANDA Feeder: WebRequest failed (", err, "). Add ", Host(), " in Tools > Options > Expert Advisors.");
      return;
   }
   if(code != 200)
   {
      Print("OANDA Feeder: ", inst, " ", endpoint, " HTTP ", code, " ", CharArrayToString(res, 0, WHOLE_ARRAY, CP_UTF8));
      return;
   }
   string js = CharArrayToString(res, 0, WHOLE_ARRAY, CP_UTF8);
   int e;
   string sTime  = JsonStr(js, "time", 0, e);
   string sPrice = JsonStr(js, "price", 0, e);
   string sWidth = JsonStr(js, "bucketWidth", 0, e);
   double price = StringToDouble(sPrice);
   if(price <= 0) { Print("OANDA Feeder: unexpected reply for ", inst); return; }
   long unixT = (long)ParseTime(sTime);

   string tmp = "OFLM\\" + inst + suffix + ".tmp";
   string fin = "OFLM\\" + inst + suffix;
   int h = FileOpen(tmp, FILE_WRITE | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) { Print("OANDA Feeder: cannot write ", tmp); return; }
   FileWrite(h, IntegerToString(unixT), sPrice, sWidth);

   int pos = StringFind(js, "\"buckets\"");
   int rows = 0;
   while(pos >= 0)
   {
      int e1, e2, e3;
      string bp = JsonStr(js, "price", pos, e1);
      if(e1 < 0) break;
      string bl = JsonStr(js, "longCountPercent", e1, e2);
      if(e2 < 0) break;
      string bs = JsonStr(js, "shortCountPercent", e2, e3);
      if(e3 < 0) break;
      pos = e3;
      double p = StringToDouble(bp);
      if(MathAbs(p - price) > price * InpKeepPct / 100.0) continue;
      FileWrite(h, bp, bl, bs);
      rows++;
   }
   FileClose(h);
   FileDelete(fin, FILE_COMMON);
   if(!FileMove(tmp, FILE_COMMON, fin, FILE_COMMON | FILE_REWRITE))
      Print("OANDA Feeder: cannot finalize ", fin);
   GlobalVariableSet("OFLM_" + inst + suffix, (double)unixT);
   Print("OANDA Feeder: ", inst, " ", endpoint, " ", rows, " buckets @ ", sPrice);
}
//+------------------------------------------------------------------+

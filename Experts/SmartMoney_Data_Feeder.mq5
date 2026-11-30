//+------------------------------------------------------------------+
//|                                         SmartMoney_Data_Feeder.mq5 |
//|  Companion EA for SmartMoney_Whale_Detector.                     |
//|                                                                  |
//|  Downloads (no server needed - runs inside MT5):                 |
//|   1. COT report from the CFTC public API (free, no key)          |
//|      -> Common\Files\OFLM\COT_<code>.csv                         |
//|   2. Myfxbook Community Outlook (free account, 100 calls/day)    |
//|      -> Common\Files\OFLM\MYFX_<SYMBOL>.csv                      |
//|                                                                  |
//|  SETUP: see docs/API_SETUP_GUIDE.md                              |
//|   MT5 -> Tools -> Options -> Expert Advisors ->                  |
//|   "Allow WebRequest for listed URL":                             |
//|        https://publicreporting.cftc.gov                          |
//|        https://www.myfxbook.com                                  |
//|  Never share .set files that contain your password.              |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.10"
#property description "Feeds CFTC COT and Myfxbook sentiment to SmartMoney_Whale_Detector"

input group "=== COT (CFTC, free) ==="
input bool   InpCOT         = true;   // Download COT
input string InpCOTCodes    = "088691,084691,099741,096742,097741,232741,090741,092741,112741"; // CFTC codes: Gold,Silver,EUR,GBP,JPY,AUD,CAD,CHF,NZD
input int    InpCOTWeeks    = 156;    // Weeks of history (156 = 3 years, used for COT index)
input int    InpCOTHours    = 6;      // Refresh every N hours (report is weekly)

input group "=== Myfxbook (free account) ==="
input bool   InpMyfx        = false;  // Download Myfxbook sentiment
input string InpMyfxEmail   = "";     // Myfxbook login e-mail
input string InpMyfxPass    = "";     // Myfxbook password
input int    InpMyfxMin     = 20;     // Refresh every N minutes (free limit = 100 calls / day)

datetime g_lastCOT = 0, g_lastMyfx = 0;
string   g_session = "";

int OnInit()
{
   FolderCreate("OFLM", FILE_COMMON);
   if(InpMyfx && (StringLen(InpMyfxEmail) < 3 || StringLen(InpMyfxPass) < 1))
      Alert("SmartMoney Feeder: enter Myfxbook e-mail and password, or set Download Myfxbook = false.");
   if(InpMyfx && InpMyfxMin < 15) Alert("SmartMoney Feeder: Myfxbook free limit is 100 calls/day - use 15+ minutes.");
   EventSetTimer(60);
   OnTimer();
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason) { EventKillTimer(); }
void OnTick() {}

void OnTimer()
{
   datetime now = TimeLocal();
   if(InpCOT && now - g_lastCOT >= InpCOTHours * 3600)        { if(FetchCOT()) g_lastCOT = now; else g_lastCOT = now - InpCOTHours * 3600 + 900; }
   if(InpMyfx && now - g_lastMyfx >= MathMax(15, InpMyfxMin) * 60) { FetchMyfx(); g_lastMyfx = now; }
}

//------------------------------------------------------------------
bool Http(string url, string &body, int &code)
{
   char post[], res[];
   string rh;
   ResetLastError();
   code = WebRequest("GET", url, "Accept: application/json\r\n", 15000, post, res, rh);
   if(code == -1)
   {
      int err = GetLastError();
      string host = url;
      int p = StringFind(host, "/", 8);
      if(p > 0) host = StringSubstr(host, 0, p);
      Print("SmartMoney Feeder: WebRequest error ", err, ". Add ", host, " in Tools > Options > Expert Advisors.");
      return false;
   }
   body = CharArrayToString(res, 0, WHOLE_ARRAY, CP_UTF8);
   return code == 200;
}

// value of "key": "value" or "key": value inside text[from..to)
string JVal(const string &js, string key, int from, int to)
{
   string pat = "\"" + key + "\"";
   int p = StringFind(js, pat, from);
   if(p < 0 || (to > 0 && p >= to)) return "";
   p = StringFind(js, ":", p + StringLen(pat));
   if(p < 0) return "";
   p++;
   while(p < StringLen(js) && (StringGetCharacter(js, p) == ' ' || StringGetCharacter(js, p) == '"')) p++;
   int e = p;
   while(e < StringLen(js))
   {
      ushort ch = StringGetCharacter(js, e);
      if(ch == '"' || ch == ',' || ch == '}' || ch == ']') break;
      e++;
   }
   return StringSubstr(js, p, e - p);
}

string UrlEncode(string s)
{
   string r = "";
   uchar b[];
   int n = StringToCharArray(s, b, 0, WHOLE_ARRAY, CP_UTF8) - 1;
   for(int i = 0; i < n; i++)
   {
      uchar c = b[i];
      if((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~')
         r += CharToString(c);
      else
         r += StringFormat("%%%02X", c);
   }
   return r;
}

//------------------------------------------------------------------
// COT - CFTC "Legacy Futures Only" dataset (6dca-aqww)
//------------------------------------------------------------------
bool FetchCOT()
{
   string codes[];
   int n = StringSplit(InpCOTCodes, ',', codes);
   bool any = false;
   for(int k = 0; k < n; k++)
   {
      string code = codes[k];
      StringTrimLeft(code); StringTrimRight(code);
      if(StringLen(code) == 0) continue;
      string url = "https://publicreporting.cftc.gov/resource/6dca-aqww.json?cftc_contract_market_code=" + code +
                   "&$order=report_date_as_yyyy_mm_dd%20DESC&$limit=" + IntegerToString(InpCOTWeeks);
      string js; int http;
      if(!Http(url, js, http)) { if(http > 0) Print("SmartMoney Feeder: COT ", code, " HTTP ", http); continue; }

      string tmp = "OFLM\\COT_" + code + ".csv.tmp", fin = "OFLM\\COT_" + code + ".csv";
      int h = FileOpen(tmp, FILE_WRITE | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
      if(h == INVALID_HANDLE) continue;
      int rows = 0, pos = 0;
      while(true)
      {
         int ob = StringFind(js, "{", pos);
         if(ob < 0) break;
         int cb = StringFind(js, "}", ob);
         if(cb < 0) break;
         string d   = JVal(js, "report_date_as_yyyy_mm_dd", ob, cb);
         string ncl = JVal(js, "noncomm_positions_long_all", ob, cb);
         string ncs = JVal(js, "noncomm_positions_short_all", ob, cb);
         string cl  = JVal(js, "comm_positions_long_all", ob, cb);
         string cs  = JVal(js, "comm_positions_short_all", ob, cb);
         string oi  = JVal(js, "open_interest_all", ob, cb);
         if(StringLen(d) >= 10 && StringLen(ncl) > 0)
         {
            FileWrite(h, StringSubstr(d, 0, 10), ncl, ncs, cl, cs, oi);
            rows++;
         }
         pos = cb + 1;
      }
      FileClose(h);
      if(rows == 0)
      {
         FileDelete(tmp, FILE_COMMON);
         Print("SmartMoney Feeder: COT ", code, " returned no rows (check the market code).");
         continue;
      }
      FileDelete(fin, FILE_COMMON);
      FileMove(tmp, FILE_COMMON, fin, FILE_COMMON | FILE_REWRITE);
      Print("SmartMoney Feeder: COT ", code, " ", rows, " weeks saved.");
      any = true;
   }
   return any;
}

//------------------------------------------------------------------
// Myfxbook community outlook
//------------------------------------------------------------------
bool MyfxLogin()
{
   string url = "https://www.myfxbook.com/api/login.json?email=" + UrlEncode(InpMyfxEmail) + "&password=" + UrlEncode(InpMyfxPass);
   string js; int http;
   if(!Http(url, js, http)) return false;
   if(JVal(js, "error", 0, 0) == "true") { Print("SmartMoney Feeder: Myfxbook login error: ", JVal(js, "message", 0, 0)); return false; }
   g_session = JVal(js, "session", 0, 0);
   return StringLen(g_session) > 0;
}

void FetchMyfx()
{
   if(StringLen(g_session) == 0 && !MyfxLogin()) return;
   string js; int http;
   string url = "https://www.myfxbook.com/api/get-community-outlook.json?session=" + UrlEncode(g_session);
   if(!Http(url, js, http) || JVal(js, "error", 0, 0) == "true")
   {
      g_session = "";                         // session expired -> login again next time
      if(!MyfxLogin()) return;
      url = "https://www.myfxbook.com/api/get-community-outlook.json?session=" + UrlEncode(g_session);
      if(!Http(url, js, http) || JVal(js, "error", 0, 0) == "true") { Print("SmartMoney Feeder: Myfxbook outlook failed."); return; }
   }
   int sp = StringFind(js, "\"symbols\"");
   if(sp < 0) return;
   int pos = sp, saved = 0;
   long now = (long)TimeGMT();
   while(true)
   {
      int ob = StringFind(js, "{", pos);
      if(ob < 0) break;
      int cb = StringFind(js, "}", ob);
      if(cb < 0) break;
      string name = JVal(js, "name", ob, cb);
      if(StringLen(name) > 0)
      {
         StringToUpper(name);
         string fn = "OFLM\\MYFX_" + name + ".csv";
         int h = FileOpen(fn, FILE_WRITE | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
         if(h != INVALID_HANDLE)
         {
            FileWrite(h, IntegerToString(now),
                      JVal(js, "longPercentage", ob, cb), JVal(js, "shortPercentage", ob, cb),
                      JVal(js, "avgLongPrice", ob, cb),   JVal(js, "avgShortPrice", ob, cb),
                      JVal(js, "longPositions", ob, cb),  JVal(js, "shortPositions", ob, cb),
                      JVal(js, "longVolume", ob, cb),     JVal(js, "shortVolume", ob, cb));
            FileClose(h);
            saved++;
         }
      }
      pos = cb + 1;
   }
   Print("SmartMoney Feeder: Myfxbook sentiment saved for ", saved, " symbols.");
}
//+------------------------------------------------------------------+

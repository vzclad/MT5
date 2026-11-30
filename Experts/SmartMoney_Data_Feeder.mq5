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

bool JWs(const ushort c) { return(c == ' ' || c == '\t' || c == '\r' || c == '\n'); }

// value of "key": "value" or "key": value inside text[from..to)  (to <= 0 = till the end)
// Tolerates whitespace/line breaks (pretty-printed JSON); quoted values are read up to the closing quote.
string JVal(const string &js, string key, int from, int to)
{
   string pat = "\"" + key + "\"";
   int len = StringLen(js);
   int p = StringFind(js, pat, from);
   while(p >= 0 && (to <= 0 || p < to))
   {
      int q = p + StringLen(pat);
      while(q < len && JWs(StringGetCharacter(js, q))) q++;
      if(q < len && StringGetCharacter(js, q) == ':')
      {
         q++;
         while(q < len && JWs(StringGetCharacter(js, q))) q++;
         int st = q;
         if(q < len && StringGetCharacter(js, q) == '"')
         {
            st = ++q;
            while(q < len && StringGetCharacter(js, q) != '"')
               q += (StringGetCharacter(js, q) == '\\') ? 2 : 1;
         }
         else
         {
            while(q < len)
            {
               ushort ch = StringGetCharacter(js, q);
               if(ch == ',' || ch == '}' || ch == ']' || JWs(ch)) break;
               q++;
            }
         }
         if(q > len) q = len;
         return (q > st) ? StringSubstr(js, st, q - st) : "";
      }
      p = StringFind(js, pat, p + 1);     // matched a value, not a key: keep looking (always moves forward)
   }
   return "";
}

// CSV-safe field: no delimiter, quotes or line breaks inside (e.g. "1,234.5" -> "1234.5")
string Fld(const string v)
{
   string r = v;
   StringReplace(r, ",", "");
   StringReplace(r, "\"", "");
   StringReplace(r, "\r", "");
   StringReplace(r, "\n", "");
   StringTrimLeft(r); StringTrimRight(r);
   return r;
}

// Myfxbook may return the session already URL-encoded (e.g. "...%2B..."): never encode it twice
string SessionParam() { return (StringFind(g_session, "%") >= 0) ? g_session : UrlEncode(g_session); }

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
      string url = "https://publicreporting.cftc.gov/resource/6dca-aqww.json?cftc_contract_market_code=" + UrlEncode(code) +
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
            FileWrite(h, StringSubstr(d, 0, 10), Fld(ncl), Fld(ncs), Fld(cl), Fld(cs), Fld(oi));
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
      if(!FileMove(tmp, FILE_COMMON, fin, FILE_COMMON | FILE_REWRITE))
      {
         Print("SmartMoney Feeder: cannot finalize ", fin, " (error ", GetLastError(), ")");
         continue;
      }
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
   string url = "https://www.myfxbook.com/api/get-community-outlook.json?session=" + SessionParam();
   if(!Http(url, js, http) || JVal(js, "error", 0, 0) == "true")
   {
      g_session = "";                         // session expired -> login again next time
      if(!MyfxLogin()) return;
      url = "https://www.myfxbook.com/api/get-community-outlook.json?session=" + SessionParam();
      if(!Http(url, js, http) || JVal(js, "error", 0, 0) == "true") { Print("SmartMoney Feeder: Myfxbook outlook failed."); return; }
   }
   int sp = StringFind(js, "\"symbols\"");
   if(sp < 0) { Print("SmartMoney Feeder: Myfxbook reply has no symbols."); return; }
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
                      Fld(JVal(js, "longPercentage", ob, cb)), Fld(JVal(js, "shortPercentage", ob, cb)),
                      Fld(JVal(js, "avgLongPrice", ob, cb)),   Fld(JVal(js, "avgShortPrice", ob, cb)),
                      Fld(JVal(js, "longPositions", ob, cb)),  Fld(JVal(js, "shortPositions", ob, cb)),
                      Fld(JVal(js, "longVolume", ob, cb)),     Fld(JVal(js, "shortVolume", ob, cb)));
            FileClose(h);
            saved++;
         }
      }
      pos = cb + 1;
   }
   Print("SmartMoney Feeder: Myfxbook sentiment saved for ", saved, " symbols.");
}
//+------------------------------------------------------------------+

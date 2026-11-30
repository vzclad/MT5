//+------------------------------------------------------------------+
//|                                                News_Calendar.mq5 |
//|   "NEWS" - MQL5 built-in Economic Calendar for this symbol       |
//|                                                                  |
//|   UPCOMING    : next events of the symbol's currencies (panel)   |
//|   EVENT LINES : vertical line at each recent / upcoming event,   |
//|                 colour by importance, labelled with the name     |
//|   BLACKOUT    : +/- N minutes around high-impact events          |
//|   SURPRISE    : released events, actual vs forecast, impact sign |
//|   Panel + one NEWS vote (+1 / -1 / 0).                           |
//|   Calendar times are trade-server time. The calendar does not    |
//|   work in the strategy tester.                                   |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "1.00"
#property description "Economic calendar news: upcoming events, event lines, blackout windows around high-impact news, actual vs forecast surprises"
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_label1  "NEWS vote"
#property indicator_type1   DRAW_NONE

//==================================================================
// INPUTS
//==================================================================
enum ENUM_NWIMP
{
   NWI_MODERATE = 1,   // Moderate + high importance
   NWI_HIGH     = 2    // High importance only
};

input group "=== Calendar ==="
input string     InpCurrencies    = "";        // Currencies, comma separated (empty = auto from symbol)
input ENUM_NWIMP InpMinImportance = NWI_HIGH;  // Minimum importance shown
input int        InpHoursAhead    = 24;        // Hours ahead (upcoming events)
input int        InpHoursBack     = 6;         // Hours back (released events in the panel)
input int        InpBlackoutMin   = 15;        // Blackout +/- minutes around high-impact events
input int        InpDays          = 3;         // Days of past event lines / surprises to draw

input group "=== Panel ==="
input int    InpBtnX            = 10;     // Buttons X (left layout)
input int    InpBtnY            = 20;     // Buttons Y (left layout)
input int    InpFontSize        = 8;      // Panel font size
input bool   InpPanelRight      = true;   // Panel on the right side of the chart
input int    InpPanelY          = 20;     // Panel Y (right side)
input int    InpPanelW          = 300;    // Panel + buttons width (right side)
input int    InpBtnCols         = 3;      // Button columns above the panel

input group "=== Colors ==="
input color  InpBullColor       = C'38,166,154';
input color  InpBearColor       = C'239,83,80';
input color  InpHighColor       = clrRed;
input color  InpModColor        = clrOrange;
input color  InpLowColor        = clrGray;
input color  InpBlackoutColor   = C'70,25,30';

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define PFX        "NEWS_"
#define NB         5
#define T_UP       0
#define T_LINES    1
#define T_BLACK    2
#define T_SURP     3
#define T_PANEL    4
#define VOTE_HOURS 4
#define MAX_UP     6
#define MAX_REL    4

string g_btnTxt[NB] = {"UPCOMING","EVENT LINES","BLACKOUT","SURPRISE","PANEL"};
string g_btnTip[NB] = {
 "Upcoming economic calendar events of this symbol's currencies (list in the panel): time, countdown, importance, forecast and previous.",
 "Vertical line at each recent / upcoming event, coloured by importance (red high, orange moderate) and labelled with the event name.",
 "Blackout: shaded window of +/- N minutes around every high-impact event. Spreads widen and price whipsaws - no new trades.",
 "Surprise: released events labelled with actual vs forecast and the calendar impact sign (+ good / - bad for that currency).",
 "Show / hide the NEWS panel."};
bool   g_on[NB];

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }
bool Hub_Visible(int m) { return true; }
#endif

bool On(int t)       { return g_on[t] && (t == T_PANEL || Hub_Visible(9)); }
bool BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 9; }

struct SNewsItem
{
   datetime tm;       // event time (trade server)
   string   cur;      // currency
   string   nm;       // event name
   int      imp;      // 3 high, 2 moderate, 1 low
   bool     exact;    // exact time (not all-day / tentative)
   bool     hasA;     // actual released
   bool     hasF;     // forecast known
   bool     hasP;     // previous known
   double   act;
   double   fc;
   double   prv;
   int      impact;   // +1 positive, -1 negative, 0 n/a (for the event's currency)
   int      dig;      // display digits
   string   unit;     // "K", "M", "%" ...
};

double    g_buf[];
double    g_h[], g_l[], g_c[];
datetime  g_t[];
int       g_total = 0;
datetime  g_lastBar = 0;
int       g_obj = 0, g_prevRows = 0;

string    g_curs[];
int       g_ncur = 0;
string    g_base = "", g_quote = "";
SNewsItem g_ev[];
int       g_nev = 0;
datetime  g_now = 0;
bool      g_tester = false;
bool      g_loadOk = false;
int       g_err = 0;

bool      g_black = false;
string    g_blackTxt = "";
int       g_vote = 0;
string    g_voteWhy = "";

string g_dk[]; string g_dv[]; color g_dc[]; int g_dt[]; int g_dn = 0;
string g_symUp = "", g_symDn = "";

//==================================================================
// HELPERS
//==================================================================
int    IMax(int a, int b) { return a > b ? a : b; }
int    IMin(int a, int b) { return a < b ? a : b; }
long   LAbs(long x)       { return x < 0 ? -x : x; }
int    Cols()             { return IMax(1, InpBtnCols); }
string NewName()          { g_obj++; return PFX + "o" + IntegerToString(g_obj); }
string DirStr(int d)      { return d > 0 ? "BULLISH " + g_symUp : (d < 0 ? "BEARISH " + g_symDn : "NEUTRAL"); }
color  DirClr(int d)      { return d > 0 ? InpBullColor : (d < 0 ? InpBearColor : clrSilver); }
color  ImpClr(int imp)    { return imp >= 3 ? InpHighColor : (imp == 2 ? InpModColor : InpLowColor); }
string ImpStr(int imp)    { return imp >= 3 ? "HIGH" : (imp == 2 ? "MED" : "LOW"); }

string Dur(long s)
{
   if(s < 0) s = -s;
   long m = s / 60;
   if(m >= 1440) return StringFormat("%dd%02dh", (int)(m / 1440), (int)((m % 1440) / 60));
   if(m >= 60)   return StringFormat("%dh%02dm", (int)(m / 60), (int)(m % 60));
   return StringFormat("%dm", (int)m);
}

string ValStr(double v, int dig, string unit)
{
   return DoubleToString(v, dig) + unit;
}

int ImpOf(ENUM_CALENDAR_EVENT_IMPORTANCE i)
{
   if(i == CALENDAR_IMPORTANCE_HIGH)     return 3;
   if(i == CALENDAR_IMPORTANCE_MODERATE) return 2;
   if(i == CALENDAR_IMPORTANCE_LOW)      return 1;
   return 0;
}

string UnitStr(const MqlCalendarEvent &ev)
{
   string m = "";
   if(ev.multiplier == CALENDAR_MULTIPLIER_THOUSANDS)      m = "K";
   else if(ev.multiplier == CALENDAR_MULTIPLIER_MILLIONS)  m = "M";
   else if(ev.multiplier == CALENDAR_MULTIPLIER_BILLIONS)  m = "B";
   else if(ev.multiplier == CALENDAR_MULTIPLIER_TRILLIONS) m = "T";
   if(ev.unit == CALENDAR_UNIT_PERCENT) m += "%";
   return m;
}

// direction for THIS symbol of a currency-relative impact sign: base currency +, quote currency -
int SymDir(string cur, int sign)
{
   if(cur == g_base)  return sign;
   if(cur == g_quote) return -sign;
   return 0;
}

string SignStr(int i)
{
   if(g_ev[i].impact > 0) return "(+)";
   if(g_ev[i].impact < 0) return "(-)";
   if(g_ev[i].hasA && g_ev[i].hasF)
      return g_ev[i].act > g_ev[i].fc ? "(>F)" : (g_ev[i].act < g_ev[i].fc ? "(<F)" : "(=F)");
   return "";
}

string SurpTxt(int i)
{
   string s = g_ev[i].cur + " " + g_ev[i].nm + ": A " + ValStr(g_ev[i].act, g_ev[i].dig, g_ev[i].unit);
   if(g_ev[i].hasF) s += " vs F " + ValStr(g_ev[i].fc, g_ev[i].dig, g_ev[i].unit);
   return s + " " + SignStr(i);
}

void VL(datetime t, color c, ENUM_LINE_STYLE st, string tip)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_VLINE, 0, t, 0)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   ObjectSetString(0, n, OBJPROP_TEXT, tip);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, tip);
}

void Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, p)) return;
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void Shade(datetime t1, double p1, datetime t2, double p2, color c)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, true);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

//==================================================================
// CALENDAR
//==================================================================
bool CurOk(string c)
{
   string all = "USD,EUR,GBP,JPY,CHF,AUD,NZD,CAD,CNY,CNH,HKD,SGD,SEK,NOK,DKK,PLN,HUF,CZK,TRY,ZAR,MXN,BRL,INR,KRW,RUB";
   return StringLen(c) == 3 && StringFind(all, c) >= 0;
}

void ParseCurrencies()
{
   string sym = _Symbol;
   StringToUpper(sym);
   bool gold = (StringFind(sym, "XAU") >= 0 || StringFind(sym, "GOLD") >= 0);
   string a = StringSubstr(sym, 0, 3), b = StringSubstr(sym, 3, 3);
   if(gold)                     { g_base = "XAU"; g_quote = "USD"; }
   else if(CurOk(a) && CurOk(b)) { g_base = a; g_quote = b; }
   else
   {
      g_base  = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_BASE);
      g_quote = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
      StringToUpper(g_base);
      StringToUpper(g_quote);
   }
   string s = InpCurrencies;
   StringToUpper(s);
   StringReplace(s, " ", "");
   StringReplace(s, ";", ",");
   if(s == "")
   {
      if(gold) s = "USD";
      else     s = (g_base == g_quote) ? g_base : g_base + "," + g_quote;
   }
   string parts[];
   int n = StringSplit(s, ',', parts);
   ArrayResize(g_curs, 0);
   g_ncur = 0;
   for(int i = 0; i < n; i++)
   {
      if(StringLen(parts[i]) != 3) continue;
      bool dup = false;
      for(int k = 0; k < g_ncur; k++) if(g_curs[k] == parts[i]) dup = true;
      if(dup) continue;
      ArrayResize(g_curs, g_ncur + 1);
      g_curs[g_ncur] = parts[i];
      g_ncur++;
   }
   if(g_ncur == 0)
   {
      ArrayResize(g_curs, 1);
      g_curs[0] = "USD";
      g_ncur = 1;
   }
}

void LoadNews()
{
   g_nev = 0;
   ArrayResize(g_ev, 0);
   g_now = TimeTradeServer();
   g_loadOk = false;
   if(g_tester) return;
   int backH = IMax(IMax(InpHoursBack, VOTE_HOURS), InpDays * 24);
   datetime from = g_now - (datetime)(backH * 3600);
   datetime to   = g_now + (datetime)(InpHoursAhead * 3600);
   int minImp = (InpMinImportance == NWI_HIGH) ? 3 : 2;
   for(int c = 0; c < g_ncur; c++)
   {
      MqlCalendarValue vals[];
      ResetLastError();
      if(!CalendarValueHistory(vals, from, to, NULL, g_curs[c]))
      {
         g_err = GetLastError();
         continue;
      }
      g_loadOk = true;
      int n = ArraySize(vals);
      for(int i = 0; i < n; i++)
      {
         MqlCalendarEvent ev;
         if(!CalendarEventById(vals[i].event_id, ev)) continue;
         int imp = ImpOf(ev.importance);
         if(imp < minImp) continue;
         int k = g_nev;
         ArrayResize(g_ev, k + 1, 64);
         g_ev[k].tm    = vals[i].time;
         g_ev[k].cur   = g_curs[c];
         g_ev[k].nm    = ev.name;
         g_ev[k].imp   = imp;
         g_ev[k].exact = (ev.time_mode == CALENDAR_TIMEMODE_DATETIME);
         g_ev[k].hasA  = (vals[i].actual_value != LONG_MIN);
         g_ev[k].hasF  = (vals[i].forecast_value != LONG_MIN);
         g_ev[k].hasP  = (vals[i].prev_value != LONG_MIN);
         g_ev[k].act   = g_ev[k].hasA ? vals[i].actual_value / 1000000.0 : 0.0;
         g_ev[k].fc    = g_ev[k].hasF ? vals[i].forecast_value / 1000000.0 : 0.0;
         g_ev[k].prv   = g_ev[k].hasP ? vals[i].prev_value / 1000000.0 : 0.0;
         int ip = 0;
         if(vals[i].impact_type == CALENDAR_IMPACT_POSITIVE) ip = 1;
         if(vals[i].impact_type == CALENDAR_IMPACT_NEGATIVE) ip = -1;
         g_ev[k].impact = ip;
         int dg = (int)ev.digits;
         if(dg > 6) dg = 6;
         if(dg < 0) dg = 0;
         g_ev[k].dig  = dg;
         g_ev[k].unit = UnitStr(ev);
         g_nev++;
      }
   }
   // sort by time (insertion sort, small arrays)
   for(int i = 1; i < g_nev; i++)
   {
      SNewsItem tmp;
      tmp = g_ev[i];
      int j = i - 1;
      while(j >= 0 && g_ev[j].tm > tmp.tm)
      {
         g_ev[j + 1] = g_ev[j];
         j--;
      }
      g_ev[j + 1] = tmp;
   }
}

void ComputeVote()
{
   g_vote = 0;
   g_black = false;
   g_blackTxt = "";
   g_voteWhy = "no recent high-impact news";
   if(g_tester) { g_voteWhy = "calendar not available in the strategy tester"; return; }
   long win = (long)InpBlackoutMin * 60, best = 0;
   int bi = -1;
   for(int i = 0; i < g_nev; i++)
   {
      if(g_ev[i].imp < 3 || !g_ev[i].exact) continue;
      long d = (long)(g_ev[i].tm - g_now);
      if(LAbs(d) > win) continue;
      if(bi < 0 || LAbs(d) < best) { bi = i; best = LAbs(d); }
   }
   if(bi >= 0)
   {
      long dd = (long)(g_ev[bi].tm - g_now);
      g_black = true;
      if(dd >= 0) g_blackTxt = g_ev[bi].cur + " " + g_ev[bi].nm + " in " + IntegerToString(dd / 60) + " min";
      else        g_blackTxt = g_ev[bi].cur + " " + g_ev[bi].nm + " " + IntegerToString((-dd) / 60) + " min ago";
      g_voteWhy = "NEWS BLACKOUT: " + g_blackTxt;
      return;
   }
   datetime lim = g_now - (datetime)(VOTE_HOURS * 3600);
   for(int i = g_nev - 1; i >= 0; i--)
   {
      if(g_ev[i].tm > g_now || g_ev[i].tm < lim) continue;
      if(g_ev[i].imp < 3 || !g_ev[i].hasA || g_ev[i].impact == 0) continue;
      int v = SymDir(g_ev[i].cur, g_ev[i].impact);
      if(v == 0) continue;
      g_vote = v;
      g_voteWhy = g_ev[i].cur + " " + g_ev[i].nm + (g_ev[i].impact > 0 ? " positive" : " negative") + " for " + g_ev[i].cur
                  + " (" + Dur((long)(g_now - g_ev[i].tm)) + " ago)";
      return;
   }
}

void Compute()
{
   LoadNews();
   ComputeVote();
   if(g_total > 0 && ArraySize(g_buf) >= g_total)
   {
      ArrayInitialize(g_buf, EMPTY_VALUE);
      g_buf[g_total - 1] = g_vote;
   }
}

//==================================================================
// DRAWING
//==================================================================
void DrawAll()
{
   ObjectsDeleteAll(0, PFX + "o");
   g_obj = 0;
   if(g_total < 50) return;
   datetime from = g_now - (datetime)(InpDays * 86400);
   datetime to   = g_now + (datetime)(InpHoursAhead * 3600);
   double hi = -DBL_MAX, lo = DBL_MAX;
   for(int i = IMax(0, g_total - 200); i < g_total; i++) { hi = MathMax(hi, g_h[i]); lo = MathMin(lo, g_l[i]); }
   double rng = MathMax(hi - lo, 10 * _Point);
   datetime lastT = 0, lastBlk = 0;
   int stack = 0;
   for(int i = 0; i < g_nev; i++)
   {
      if(g_ev[i].tm < from || g_ev[i].tm > to) continue;
      if(g_ev[i].tm == lastT) stack++;
      else { stack = 0; lastT = g_ev[i].tm; }
      bool fut = (g_ev[i].tm > g_now);
      color c = ImpClr(g_ev[i].imp);
      string nm = g_ev[i].cur + " " + g_ev[i].nm;
      if(On(T_LINES))
      {
         VL(g_ev[i].tm, c, fut ? STYLE_DASH : STYLE_DOT, nm);
         Txt(g_ev[i].tm, hi - stack * rng * 0.035, " " + nm, c, 7, ANCHOR_LEFT_UPPER);
      }
      if(On(T_BLACK) && g_ev[i].imp >= 3 && g_ev[i].exact && g_ev[i].tm != lastBlk)
      {
         lastBlk = g_ev[i].tm;
         datetime b1 = g_ev[i].tm - (datetime)(InpBlackoutMin * 60);
         datetime b2 = g_ev[i].tm + (datetime)(InpBlackoutMin * 60);
         Shade(b1, hi + rng, b2, lo - rng, InpBlackoutColor);
         Txt(b1, lo, "NEWS BLACKOUT", InpHighColor, 6, ANCHOR_LEFT_UPPER);
      }
      if(On(T_SURP) && !fut && g_ev[i].hasA)
      {
         int sh = iBarShift(_Symbol, PERIOD_CURRENT, g_ev[i].tm, false);
         if(sh >= 0)
         {
            double p = iHigh(_Symbol, PERIOD_CURRENT, sh) + rng * 0.02 + stack * rng * 0.035;
            int sd = SymDir(g_ev[i].cur, g_ev[i].impact);
            color sc = (sd != 0) ? DirClr(sd) : (g_ev[i].impact > 0 ? InpBullColor : (g_ev[i].impact < 0 ? InpBearColor : clrSilver));
            Txt(g_ev[i].tm, p, SurpTxt(i), sc, 7, ANCHOR_LOWER);
         }
      }
   }
   ObjectsDeleteAll(0, PFX + "D_");
   g_prevRows = 0;
   ObjectsDeleteAll(0, PFX + "B_");
   DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string GVName(int i) { return PFX + IntegerToString(ChartID()) + "_" + IntegerToString(i); }
void LoadStates() { for(int i = 0; i < NB; i++) { string n = GVName(i); g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : true; } }
void SaveStates() { for(int i = 0; i < NB; i++) GlobalVariableSet(GVName(i), g_on[i] ? 1.0 : 0.0); }
int  PanelX()     { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - InpPanelW - 10; }

void DrawButtons()
{
   int h = 18, gap = 2;
   int cols = InpPanelRight ? Cols() : NB;
   int bw = InpPanelRight ? (InpPanelW - gap * (cols - 1)) / cols : 90;
   int x0 = InpPanelRight ? PanelX() : InpBtnX;
   int y0 = InpPanelRight ? InpPanelY : InpBtnY;
   for(int i = 0; i < NB; i++)
   {
      string n = PFX + "B_" + IntegerToString(i);
      if(!BtnShown(i)) { ObjectDelete(0, n); continue; }
      if(ObjectFind(0, n) < 0)
      {
         ObjectCreate(0, n, OBJ_BUTTON, 0, 0, 0);
         ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
         ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
         ObjectSetString(0, n, OBJPROP_FONT, "Arial");
         ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 7);
         ObjectSetInteger(0, n, OBJPROP_ZORDER, 100);
      }
      ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x0 + (i % cols) * (bw + gap));
      ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y0 + (i / cols) * (h + gap));
      ObjectSetInteger(0, n, OBJPROP_XSIZE, bw);
      ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
      ObjectSetString(0, n, OBJPROP_TEXT, g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, g_btnTip[i]);
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, g_on[i] ? C'25,70,120' : C'45,45,55');
      ObjectSetInteger(0, n, OBJPROP_COLOR, g_on[i] ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void AddRow(string k, string v, color c, int t)
{
   ArrayResize(g_dk, g_dn + 1); ArrayResize(g_dv, g_dn + 1); ArrayResize(g_dc, g_dn + 1); ArrayResize(g_dt, g_dn + 1);
   g_dk[g_dn] = k; g_dv[g_dn] = v; g_dc[g_dn] = c; g_dt[g_dn] = t; g_dn++;
}

void WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[]; int t[];
   int n = 0;
   for(int i = 0; i < g_dn; i++)
   {
      string key = g_dk[i], val = g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (g_dt[i] == 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1); ArrayResize(t, n + 1);
         k[n] = key; v[n] = part; c[n] = g_dc[i]; t[n] = g_dt[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(g_dk, n); ArrayResize(g_dv, n); ArrayResize(g_dc, n); ArrayResize(g_dt, n);
   for(int i = 0; i < n; i++) { g_dk[i] = k[i]; g_dv[i] = v[i]; g_dc[i] = c[i]; g_dt[i] = t[i]; }
   g_dn = n;
}

void Lbl(string n, int x, int y, string txt, color c, int sz)
{
   if(ObjectFind(0, n) < 0)
   {
      ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetString(0, n, OBJPROP_FONT, "Consolas");
   }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetString(0, n, OBJPROP_TEXT, txt == "" ? " " : txt);
}

void DrawPanel(double px)
{
   if(!On(T_PANEL) || g_total < 50 || !BtnShown(0))
   {
      ObjectsDeleteAll(0, PFX + "D_");
      g_prevRows = 0;
      return;
   }
   g_dn = 0;
   color txt = C'200,205,215', acc = clrGold;
   datetime now = TimeTradeServer();
   AddRow("NEWS - ECONOMIC CALENDAR", "", acc, 1);
   AddRow("NEWS VOTE", DirStr(g_vote), DirClr(g_vote), 0);
   AddRow("Why", g_voteWhy, g_black ? InpHighColor : txt, 0);
   if(g_black) AddRow("!! BLACKOUT !!", g_blackTxt + " - no new trades", InpHighColor, 0);
   string cl = "";
   for(int i = 0; i < g_ncur; i++) cl += (i > 0 ? "," : "") + g_curs[i];
   AddRow("Currencies", cl + (InpMinImportance == NWI_HIGH ? "  (high only)" : "  (moderate + high)"), txt, 0);
   AddRow("Server time", TimeToString(now, TIME_DATE | TIME_MINUTES), txt, 0);
   if(g_tester)        AddRow("Calendar", "not available in the strategy tester", clrOrangeRed, 0);
   else if(!g_loadOk)  AddRow("Calendar", "no data yet (error " + IntegerToString(g_err) + "), retry every 60 s", clrOrangeRed, 0);

   if(On(T_UP))
   {
      AddRow("UPCOMING (next " + IntegerToString(InpHoursAhead) + "h)", "", acc, 2);
      int cnt = 0;
      datetime lim = now + (datetime)(InpHoursAhead * 3600);
      for(int i = 0; i < g_nev && cnt < MAX_UP; i++)
      {
         if(g_ev[i].tm < now || g_ev[i].tm > lim) continue;
         cnt++;
         string k = TimeToString(g_ev[i].tm, TIME_MINUTES) + " in " + Dur((long)(g_ev[i].tm - now));
         string v = g_ev[i].cur + " " + ImpStr(g_ev[i].imp) + " " + g_ev[i].nm;
         if(g_ev[i].hasF) v += "  F " + ValStr(g_ev[i].fc, g_ev[i].dig, g_ev[i].unit);
         if(g_ev[i].hasP) v += "  P " + ValStr(g_ev[i].prv, g_ev[i].dig, g_ev[i].unit);
         AddRow(k, v, ImpClr(g_ev[i].imp), 0);
      }
      if(cnt == 0) AddRow("-", "no events", clrDimGray, 0);
   }

   AddRow("RELEASED (last " + IntegerToString(InpHoursBack) + "h)", "", acc, 2);
   int cnt2 = 0;
   datetime lim2 = now - (datetime)(InpHoursBack * 3600);
   for(int i = g_nev - 1; i >= 0 && cnt2 < MAX_REL; i--)
   {
      if(g_ev[i].tm > now || g_ev[i].tm < lim2) continue;
      cnt2++;
      string k = TimeToString(g_ev[i].tm, TIME_MINUTES) + " " + Dur((long)(now - g_ev[i].tm)) + " ago";
      string v = g_ev[i].cur + " " + ImpStr(g_ev[i].imp) + " " + g_ev[i].nm + ": ";
      if(g_ev[i].hasA)
      {
         v += "A " + ValStr(g_ev[i].act, g_ev[i].dig, g_ev[i].unit);
         if(g_ev[i].hasF) v += " vs F " + ValStr(g_ev[i].fc, g_ev[i].dig, g_ev[i].unit);
         v += " " + SignStr(i);
      }
      else v += "actual pending";
      int sd = SymDir(g_ev[i].cur, g_ev[i].impact);
      AddRow(k, v, sd != 0 ? DirClr(sd) : txt, 0);
   }
   if(cnt2 == 0) AddRow("-", "none", clrDimGray, 0);
   AddRow("Vote rule", "high impact within +/-" + IntegerToString(InpBlackoutMin) + " min = blackout (0); else last "
          + IntegerToString(VOTE_HOURS) + "h high-impact result: good for base = up, good for quote = down", clrDimGray, 0);

   int rows = InpPanelRight ? (NB + Cols() - 1) / Cols() : 1;
   int rh = InpFontSize + 7, W = InpPanelRight ? InpPanelW : 380;
   int x = InpPanelRight ? PanelX() : InpBtnX;
   int y = (InpPanelRight ? InpPanelY : InpBtnY) + rows * 20 + 4;
   int vx = 122;
   WrapRows((int)((W - vx - 8) / (InpFontSize * 0.75)));
   string bg = PFX + "D_bg";
   if(ObjectFind(0, bg) < 0)
   {
      ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
   }
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, W);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = PFX + "D_k" + IntegerToString(i), vn = PFX + "D_v" + IntegerToString(i);
      if(g_dt[i] == 1)      { Lbl(kn, x + 10, yy, g_dk[i], g_dc[i], InpFontSize + 1); Lbl(vn, x + 10, yy, " ", txt, InpFontSize); }
      else if(g_dt[i] == 2) { Lbl(kn, x + 8, yy + 2, "-- " + g_dk[i] + " --", g_dc[i], InpFontSize); Lbl(vn, x + 10, yy, " ", txt, InpFontSize); }
      else                  { Lbl(kn, x + 10, yy, g_dk[i], C'140,150,170', InpFontSize); Lbl(vn, x + vx, yy, g_dv[i], g_dc[i], InpFontSize); }
   }
   for(int i = g_dn; i < g_prevRows; i++)
   {
      ObjectDelete(0, PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, PFX + "D_v" + IntegerToString(i));
   }
   g_prevRows = g_dn;
}

//==================================================================
// HANDLERS
//==================================================================
int OnInit()
{
   SetIndexBuffer(BUF0 + 0, g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   g_symUp = ShortToString(0x25B2); g_symDn = ShortToString(0x25BC);
   g_tester = (MQLInfoInteger(MQL_TESTER) != 0);
   ParseCurrencies();
   LoadStates();
   DrawButtons();
   EventSetTimer(60);
   IndicatorSetString(INDICATOR_SHORTNAME, "News Calendar");
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, PFX);
   ChartRedraw();
}

void OnTimer()
{
   if(g_total < 50) return;
   Compute();
   DrawAll();
   DrawPanel(g_c[g_total - 1]);
   ChartRedraw();
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && g_total > 50) { DrawButtons(); DrawPanel(g_c[g_total - 1]); ChartRedraw(); return; }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= NB) return;
   g_on[i] = !g_on[i];
   SaveStates();
   DrawButtons();
   if(g_total > 50) { DrawAll(); DrawPanel(g_c[g_total - 1]); }
   ChartRedraw();
}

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
   if(rates_total < 60) return(0);
   if(time[rates_total - 1] != g_lastBar || prev_calculated == 0)
   {
      g_lastBar = time[rates_total - 1];
      g_total = rates_total;
      ArrayCopy(g_h, high); ArrayCopy(g_l, low);
      ArrayCopy(g_c, close); ArrayCopy(g_t, time);
      Compute();
      DrawAll();
   }
   else if(g_total == rates_total)
   {
      g_c[rates_total - 1] = close[rates_total - 1];
   }
   DrawButtons();
   DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+

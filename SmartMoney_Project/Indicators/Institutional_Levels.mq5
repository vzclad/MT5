//+------------------------------------------------------------------+
//|                                          Institutional_Levels.mq5 |
//|   "BANKS" - the reference prices and flows institutions use      |
//|                                                                  |
//|   INITIAL BALANCE : first hour of the New York session (default) |
//|                     with 1.5x / 2x extensions + break statistics |
//|   ADR             : average daily range, % used today, ADR high/low|
//|   OPENS           : daily, weekly and monthly open               |
//|   PIVOTS          : classic floor pivots P, R1-R3, S1-S3         |
//|   FIX TIMES       : WM/Reuters 4pm London FX fix, LBMA gold      |
//|                     10:30 / 15:00 London, month-end              |
//|                     + measured "fix reversal" statistic          |
//|   ROUND #         : big figures / round numbers (stop clusters)  |
//|   CTA TREND       : time-series momentum, 50/200 regime, Donchian|
//|   INTERMARKET     : dollar index (or any symbol) trend/correlation|
//|   SEASONALITY     : this symbol's average return by hour / day   |
//|   Panel + one BANKS vote (+1 / -1 / 0).                          |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "1.00"
#property description "Institutional reference levels and flows: Initial Balance, ADR, opens, pivots, fixes, round numbers, CTA trend, intermarket, seasonality"
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_label1  "BANKS vote"
#property indicator_type1   DRAW_NONE

//==================================================================
// INPUTS
//==================================================================
enum ENUM_BKTZ
{
   BK_NY7    = 0,   // Broker time = New York + 7 (most GMT+2/+3 brokers)
   BK_MANUAL = 1,   // Manual: server hour minus New York hour
   BK_AUTO   = 2    // Auto: broker GMT offset + US daylight saving
};

input group "=== Time ==="
input ENUM_BKTZ InpTZMode       = BK_NY7; // Broker time zone mode
input int    InpServerMinusNY   = 7;      // Manual mode: server hour - NY hour
input int    InpDays            = 3;      // Days of levels / fix lines to draw

input group "=== Initial Balance ==="
input int    InpIBStartNY       = 8;      // IB start hour (New York time, 8 = 08:00)
input int    InpIBMinutes       = 60;     // IB length (minutes)
input int    InpStatDays        = 60;     // Days used for statistics (IB, fix, ADR)

input group "=== ADR / Trend ==="
input int    InpADRDays         = 14;     // ADR period (days)
input int    InpDonchian        = 55;     // Donchian channel (days)
input int    InpTSMOMDays       = 252;    // Time-series momentum lookback (days)

input group "=== Intermarket ==="
input string InpIMSymbol        = "";     // Intermarket symbol (empty = auto: DXY / USDX / DX ...)
input bool   InpIMInverse       = true;   // Inverse relation (dollar index vs gold / EURUSD)
input int    InpIMBars          = 50;     // Bars for trend / correlation

input group "=== Seasonality ==="
input int    InpSeasDays        = 120;    // Days of H1 history for hour / weekday statistics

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
input color  InpIBColor         = clrDodgerBlue;
input color  InpLevelColor      = clrSilver;
input color  InpFixColor        = clrMediumOrchid;
input color  InpRoundColor      = clrDarkGoldenrod;

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define PFX     "BANKS_"
#define NB      10
#define T_IB    0
#define T_ADR   1
#define T_OPEN  2
#define T_PIV   3
#define T_FIX   4
#define T_RND   5
#define T_CTA   6
#define T_IM    7
#define T_SEAS  8
#define T_PANEL 9

string g_btnTxt[NB] = {"INITIAL BALANCE","ADR","OPENS D/W/M","PIVOTS","FIX TIMES","ROUND #","CTA TREND","INTERMARKET","SEASONALITY","PANEL"};
string g_btnTip[NB] = {
 "Initial Balance: the first hour of the New York session. Breaks of the IB high/low and the 1.5x / 2x extensions are classic institutional targets.",
 "Average Daily Range: how far price normally travels per day. When most of the ADR is used, new extremes become less likely.",
 "Daily, weekly and monthly open: institutional reference prices. Above all three = buyers in control, below = sellers.",
 "Classic floor pivots (P, R1-R3, S1-S3) from the previous day: levels used by bank and floor traders for decades.",
 "Fix times: WM/Reuters 4pm London FX fix and LBMA gold price auctions (10:30 / 15:00 London). Large bank flows trade into them.",
 "Round numbers / big figures: take-profits cluster AT them, stop-losses just BEYOND them (Osler, NY Fed).",
 "CTA trend following: time-series momentum (12-month return sign), 50/200-day regime and Donchian channel position.",
 "Intermarket: the dollar index (or the symbol you set) - its trend and correlation with this chart.",
 "Seasonality: this symbol's own average return by hour of day and weekday, with a significance test.",
 "Show / hide the BANKS panel."};
bool   g_on[NB];

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }
bool Hub_Visible(int m) { return true; }
#endif

bool On(int t)       { return g_on[t] && (t == T_PANEL || Hub_Visible(8)); }
bool BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 8; }

struct SIB { datetime t0; datetime t1; datetime dayEnd; double hi; double lo; int brk; };   // brk: 1 up, -1 down, 2 both

double   BkBuf[];
double   g_o[], g_h[], g_l[], g_c[];
datetime g_t[];
int      g_total = 0;
datetime g_lastBar = 0;
long     g_srvOff = 0;
int      g_obj = 0, g_prevRows = 0;

// readings
double g_adr = 0, g_adrUsed = 0, g_adrHi = 0, g_adrLo = 0, g_adrExceed = 0;
double g_dOpen = 0, g_wOpen = 0, g_mOpen = 0;
double g_P = 0, g_R1 = 0, g_R2 = 0, g_R3 = 0, g_S1 = 0, g_S2 = 0, g_S3 = 0;
SIB    g_ib[];
int    g_ibUp = 0, g_ibDn = 0, g_ibBoth = 0, g_ibNone = 0;
bool   g_ibToday = false;     // last IB belongs to the current New York day
int    g_retry = 0;           // timer retries while M5 / D1 history is still loading
double g_fixRev = 0; int g_fixN = 0;
int    g_tsmom = 0, g_regime = 0, g_donch = 0, g_cta = 0;
string g_imSym = ""; bool g_imOk = false; double g_imCorr = 0; int g_imTrend = 0;
double g_hrMean[24], g_hrT[24]; int g_hrN[24];
double g_dwMean[7]; int g_dwN[7];
int    g_seasVote = 0;
int    g_vote = 0;
string g_voteWhy = "";

string g_dk[]; string g_dv[]; color g_dc[]; int g_dt[]; int g_dn = 0;
string SYM_UP, SYM_DN, SYM_DOT;

//==================================================================
// HELPERS
//==================================================================
int    IMax(int a, int b) { return a > b ? a : b; }
int    IMin(int a, int b) { return a < b ? a : b; }
string Px(double p)       { return DoubleToString(p, _Digits); }
datetime FT(int bars)     { return g_t[g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string NewName()          { g_obj++; return PFX + "o" + IntegerToString(g_obj); }
string DirStr(int d)      { return d > 0 ? "BULLISH " + SYM_UP : (d < 0 ? "BEARISH " + SYM_DN : "NEUTRAL"); }
color  DirClr(int d)      { return d > 0 ? InpBullColor : (d < 0 ? InpBearColor : clrSilver); }

void HL(datetime t1, datetime t2, double p, color c, ENUM_LINE_STYLE st, int w)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void VL(datetime t, color c, ENUM_LINE_STYLE st)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_VLINE, 0, t, 0)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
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

void Box(datetime t1, double p1, datetime t2, double p2, color c)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, false);
   ObjectSetInteger(0, n, OBJPROP_STYLE, STYLE_DOT);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

//==================================================================
// TIME ZONES (server <-> New York <-> UTC <-> London)
//==================================================================
datetime BkMkDate(int y, int mo, int dd)
{
   MqlDateTime s;
   ZeroMemory(s);
   s.year = y; s.mon = mo; s.day = dd;
   return StructToTime(s);
}

// day of month of the nth Sunday (nth >= 1) of y/mo
int BkNthSunday(int y, int mo, int nth)
{
   MqlDateTime s;
   TimeToStruct(BkMkDate(y, mo, 1), s);
   return 1 + (7 - s.day_of_week) % 7 + 7 * (nth - 1);
}

// day of month of the last Sunday of a 31-day month (March, October)
int BkLastSunday31(int y, int mo)
{
   MqlDateTime s;
   TimeToStruct(BkMkDate(y, mo, 31), s);
   return 31 - s.day_of_week;
}

// US daylight saving: 2nd Sunday of March 02:00 EST (07:00 UTC) to 1st Sunday of November 02:00 EDT (06:00 UTC)
bool USDST(datetime utc)
{
   MqlDateTime d;
   TimeToStruct(utc, d);
   if(d.mon < 3 || d.mon > 11) return false;
   if(d.mon > 3 && d.mon < 11) return true;
   if(d.mon == 3) return utc >= BkMkDate(d.year, 3, BkNthSunday(d.year, 3, 2)) + 7 * 3600;
   return utc < BkMkDate(d.year, 11, BkNthSunday(d.year, 11, 1)) + 6 * 3600;
}

// UK summer time: last Sunday of March 01:00 UTC to last Sunday of October 01:00 UTC
bool UKDST(datetime utc)
{
   MqlDateTime d;
   TimeToStruct(utc, d);
   if(d.mon < 3 || d.mon > 10) return false;
   if(d.mon > 3 && d.mon < 10) return true;
   if(d.mon == 3) return utc >= BkMkDate(d.year, 3, BkLastSunday31(d.year, 3)) + 3600;
   return utc < BkMkDate(d.year, 10, BkLastSunday31(d.year, 10)) + 3600;
}

datetime ToNY(datetime srv)
{
   if(InpTZMode == BK_NY7)    return srv - 7 * 3600;
   if(InpTZMode == BK_MANUAL) return srv - (datetime)(InpServerMinusNY * 3600);
   datetime utc = srv - (datetime)g_srvOff;
   return utc - (USDST(utc) ? 4 : 5) * 3600;
}

datetime NYToUTC(datetime ny) { datetime u = ny + 5 * 3600; return USDST(u) ? ny + 4 * 3600 : u; }

datetime UTCToServer(datetime utc)
{
   if(InpTZMode == BK_AUTO) return utc + (datetime)g_srvOff;
   datetime ny = utc - (USDST(utc) ? 4 : 5) * 3600;
   return ny + (InpTZMode == BK_NY7 ? 7 : InpServerMinusNY) * 3600;
}

// server time of HH:MM London on the London calendar date of 'londonDay' (00:00 London, as UTC-based date)
datetime LondonToServer(datetime dayUTC, int hh, int mm)
{
   datetime utc = dayUTC + hh * 3600 + mm * 60;
   if(UKDST(utc)) utc -= 3600;
   return UTCToServer(utc);
}

//==================================================================
// COMPUTE
//==================================================================
// EMA of a[from..to] (oldest first), seeded with the SMA of the first 'len' values
double EMA(const double &a[], int from, int to, int len)
{
   int sz = ArraySize(a);
   if(sz <= 0) return 0.0;
   from = IMax(0, IMin(from, sz - 1));
   to   = IMax(from, IMin(to, sz - 1));
   len  = IMax(1, len);
   int seed = IMin(from + len - 1, to);
   double e = 0.0;
   for(int i = from; i <= seed; i++) e += a[i];
   e /= (seed - from + 1);
   double k = 2.0 / (len + 1.0);
   for(int i = seed + 1; i <= to; i++) e = a[i] * k + e * (1.0 - k);
   return e;
}

void ComputeDaily()
{
   MqlRates d[];
   int adrN = IMax(1, InpADRDays);
   int n = CopyRates(_Symbol, PERIOD_D1, 0, IMax(InpTSMOMDays, 260) + 5, d);
   g_adr = 0;
   if(n < adrN + 2) return;
   double s = 0;
   for(int i = n - 1 - adrN; i < n - 1; i++) s += d[i].high - d[i].low;
   g_adr = s / adrN;
   double th = d[n - 1].high, tl = d[n - 1].low;
   g_adrUsed = (g_adr > 0) ? 100.0 * (th - tl) / g_adr : 0;
   g_adrHi = tl + g_adr;
   g_adrLo = th - g_adr;
   int ex = 0, cnt = 0;
   for(int i = IMax(adrN, n - 1 - InpStatDays); i < n - 1; i++)
   {
      double a = 0;
      for(int k = i - adrN; k < i; k++) a += d[k].high - d[k].low;
      a /= adrN;
      cnt++;
      if(d[i].high - d[i].low > a) ex++;
   }
   g_adrExceed = (cnt > 0) ? 100.0 * ex / cnt : 0;
   // pivots from yesterday
   double H = d[n - 2].high, L = d[n - 2].low, C = d[n - 2].close;
   g_P = (H + L + C) / 3.0;
   g_R1 = 2 * g_P - L; g_S1 = 2 * g_P - H;
   g_R2 = g_P + (H - L); g_S2 = g_P - (H - L);
   g_R3 = H + 2 * (g_P - L); g_S3 = L - 2 * (H - g_P);
   // opens
   g_dOpen = d[n - 1].open;
   g_wOpen = iOpen(_Symbol, PERIOD_W1, 0);
   g_mOpen = iOpen(_Symbol, PERIOD_MN1, 0);
   // CTA trend
   double cl[];
   ArrayResize(cl, n);
   for(int i = 0; i < n; i++) cl[i] = d[i].close;
   int lb = IMax(1, IMin(InpTSMOMDays, n - 2));
   g_tsmom = (cl[n - 1] > cl[n - 1 - lb]) ? 1 : -1;
   if(n >= 210) g_regime = (EMA(cl, 0, n - 1, 50) > EMA(cl, 0, n - 1, 200)) ? 1 : -1; else g_regime = 0;
   double hh = -DBL_MAX, ll = DBL_MAX;
   for(int i = IMax(0, n - 1 - IMax(1, InpDonchian)); i < n - 1; i++) { hh = MathMax(hh, d[i].high); ll = MathMin(ll, d[i].low); }
   g_donch = (cl[n - 1] > (hh + ll) / 2.0) ? 1 : -1;
   int sum = g_tsmom + g_regime + g_donch;
   g_cta = (sum >= 2) ? 1 : (sum <= -2 ? -1 : 0);
}

void ComputeIB()
{
   ArrayResize(g_ib, 0);
   g_ibUp = g_ibDn = g_ibBoth = g_ibNone = 0;
   g_ibToday = false;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_M5, 0, InpStatDays * 288 + 300, r);
   if(n < 300) return;
   int cur = -1;
   long curDay = -1, ibDay = -1;
   int s0 = InpIBStartNY * 60;
   for(int i = 0; i < n; i++)
   {
      datetime ny = ToNY(r[i].time);
      long day = (long)ny / 86400;
      MqlDateTime d;
      TimeToStruct(ny, d);
      if(d.day_of_week == 0 || d.day_of_week == 6) continue;
      int mins = d.hour * 60 + d.min;
      if(day != curDay)                     // new New York day: no IB yet
      {
         curDay = day;
         cur = -1;
      }
      if(mins >= s0 && mins < s0 + InpIBMinutes)
      {
         if(cur < 0)
         {
            cur = ArraySize(g_ib);
            ArrayResize(g_ib, cur + 1, 64);
            g_ib[cur].t0 = r[i].time; g_ib[cur].hi = r[i].high; g_ib[cur].lo = r[i].low; g_ib[cur].brk = 0;
            ibDay = day;
         }
         g_ib[cur].t1 = r[i].time + 300;
         g_ib[cur].hi = MathMax(g_ib[cur].hi, r[i].high);
         g_ib[cur].lo = MathMin(g_ib[cur].lo, r[i].low);
         g_ib[cur].dayEnd = r[i].time + 300;
      }
      else if(cur >= 0 && mins >= s0 + InpIBMinutes && mins < 17 * 60)
      {
         g_ib[cur].dayEnd = r[i].time + 300;
         bool up = r[i].high > g_ib[cur].hi, dn = r[i].low < g_ib[cur].lo;
         int b = g_ib[cur].brk;
         if(up && b != 1 && b != 2) b = (b == -1) ? 2 : 1;
         if(dn && b != -1 && b != 2) b = (b == 1) ? 2 : -1;
         g_ib[cur].brk = b;
      }
   }
   int m = ArraySize(g_ib);
   long today = (long)ToNY(r[n - 1].time) / 86400;
   g_ibToday = (m > 0 && ibDay == today);
   int done = g_ibToday ? m - 1 : m;    // completed days only (today's session is still running)
   for(int i = 0; i < done; i++)
   {
      if(g_ib[i].brk == 1) g_ibUp++;
      else if(g_ib[i].brk == -1) g_ibDn++;
      else if(g_ib[i].brk == 2) g_ibBoth++;
      else g_ibNone++;
   }
}

// price at time t: open of the bar starting at t, else close of the last bar before t
double BkPxAt(const MqlRates &r[], int i, datetime t) { return (r[i].time == t) ? r[i].open : r[i].close; }

// how often the move into the 4pm London fix reverses in the 30 minutes after it
void ComputeFixStats()
{
   g_fixRev = 0; g_fixN = 0;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_M5, 0, InpStatDays * 288 + 300, r);
   if(n < 300) return;
   int rev = 0, cnt = 0;
   datetime firstUTC = (datetime)(((long)r[0].time / 86400 + 1) * 86400);
   for(datetime day = firstUTC; day < r[n - 1].time; day += 86400)
   {
      MqlDateTime d;
      TimeToStruct(day, d);
      if(d.day_of_week == 0 || d.day_of_week == 6) continue;
      datetime tf = LondonToServer(day, 16, 0);
      int i0 = iBarShiftArr(r, n, tf - 1800), i1 = iBarShiftArr(r, n, tf), i2 = iBarShiftArr(r, n, tf + 1800);
      if(i0 < 0 || i1 < 0 || i2 < 0 || i1 <= i0 || i2 <= i1) continue;
      double p0 = BkPxAt(r, i0, tf - 1800), p1 = BkPxAt(r, i1, tf), p2 = BkPxAt(r, i2, tf + 1800);
      double pre = p1 - p0, post = p2 - p1;     // 15:30 -> 16:00 and 16:00 -> 16:30 London
      if(MathAbs(pre) < _Point * 10) continue;
      cnt++;
      if(pre * post < 0 && MathAbs(post) > 0.3 * MathAbs(pre)) rev++;
   }
   g_fixN = cnt;
   g_fixRev = (cnt > 0) ? 100.0 * rev / cnt : 0;
}

// index of the last bar with time <= t (r[] oldest first); -1 outside the data, in the forming bar or in a gap
int iBarShiftArr(const MqlRates &r[], int n, datetime t)
{
   if(n <= 0 || n > ArraySize(r)) return -1;
   if(t < r[0].time || t > r[n - 1].time) return -1;
   int lo = 0, hi = n - 1;
   while(lo < hi)
   {
      int mid = (lo + hi + 1) / 2;
      if(r[mid].time <= t) lo = mid; else hi = mid - 1;
   }
   if(t - r[lo].time > 600) return -1;    // missing data
   return lo;
}

void ComputeIntermarket()
{
   g_imOk = false;
   g_imSym = InpIMSymbol;
   if(g_imSym == "")
   {
      string cands[8] = {"DXY","USDX","DX","DXY.cash","USDIDX","DOLLARINDEX","USDINDEX","DX-Y.NYB"};
      for(int i = 0; i < 8; i++)
      {
         bool custom = false;
         if(SymbolExist(cands[i], custom)) { g_imSym = cands[i]; break; }
      }
   }
   if(g_imSym == "" || g_imSym == _Symbol) return;
   if(!SymbolSelect(g_imSym, true)) return;
   int bars = IMax(InpIMBars, 10);
   MqlRates qa[], qb[];
   int na = CopyRates(g_imSym, (ENUM_TIMEFRAMES)_Period, 0, bars + 1, qa);
   int nb = CopyRates(_Symbol, (ENUM_TIMEFRAMES)_Period, 0, bars + 1, qb);
   if(na < bars || nb < bars) return;
   // align both series on identical bar times (arrays are oldest first)
   double a[], b[];
   ArrayResize(a, IMin(na, nb)); ArrayResize(b, IMin(na, nb));
   int n = 0, ia = 0, jb = 0;
   while(ia < na && jb < nb)
   {
      if(qa[ia].time == qb[jb].time) { a[n] = qa[ia].close; b[n] = qb[jb].close; n++; ia++; jb++; }
      else if(qa[ia].time < qb[jb].time) ia++;
      else jb++;
   }
   if(n < 10) return;
   double ma = 0, mb = 0;
   double ra[], rb[];
   ArrayResize(ra, n - 1); ArrayResize(rb, n - 1);
   for(int i = 1; i < n; i++) { ra[i - 1] = a[i] - a[i - 1]; rb[i - 1] = b[i] - b[i - 1]; ma += ra[i - 1]; mb += rb[i - 1]; }
   ma /= (n - 1); mb /= (n - 1);
   double sab = 0, saa = 0, sbb = 0;
   for(int i = 0; i < n - 1; i++) { sab += (ra[i] - ma) * (rb[i] - mb); saa += (ra[i] - ma) * (ra[i] - ma); sbb += (rb[i] - mb) * (rb[i] - mb); }
   g_imCorr = (saa > 0 && sbb > 0) ? sab / MathSqrt(saa * sbb) : 0;
   double ca[];
   ArrayResize(ca, na);
   for(int i = 0; i < na; i++) ca[i] = qa[i].close;
   double e = EMA(ca, 0, na - 1, 20);
   g_imTrend = (ca[na - 1] > e) ? 1 : -1;
   g_imOk = true;
}

void ComputeSeasonality()
{
   ArrayInitialize(g_hrMean, 0); ArrayInitialize(g_hrT, 0); ArrayInitialize(g_hrN, 0);
   ArrayInitialize(g_dwMean, 0); ArrayInitialize(g_dwN, 0);
   g_seasVote = 0;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_H1, 0, InpSeasDays * 24, r);
   if(n < 200) return;
   double s2[24];
   ArrayInitialize(s2, 0);
   for(int i = 0; i < n - 1; i++)        // closed bars only
   {
      MqlDateTime d;
      TimeToStruct(r[i].time, d);
      if(r[i].open <= 0) continue;
      double ret = (r[i].close - r[i].open) / r[i].open * 10000.0;     // basis points
      g_hrMean[d.hour] += ret; s2[d.hour] += ret * ret; g_hrN[d.hour]++;
      g_dwMean[d.day_of_week] += ret; g_dwN[d.day_of_week]++;
   }
   for(int h = 0; h < 24; h++)
   {
      if(g_hrN[h] <= 0) continue;
      double m = g_hrMean[h] / g_hrN[h];
      g_hrMean[h] = m;                                   // mean for every hour (not a raw sum)
      if(g_hrN[h] < 10) continue;                        // too few samples for a t-test
      double vr = (s2[h] - g_hrN[h] * m * m) / (g_hrN[h] - 1);   // sample variance
      g_hrT[h] = (vr > 0) ? m / MathSqrt(vr / g_hrN[h]) : 0;
   }
   for(int k = 0; k < 7; k++) if(g_dwN[k] > 0) g_dwMean[k] /= g_dwN[k];
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   if(MathAbs(g_hrT[now.hour]) >= 2.0) g_seasVote = (g_hrMean[now.hour] > 0) ? 1 : -1;
}

void ComputeVote()
{
   double px = g_c[g_total - 1];
   int v = 0;
   g_voteWhy = "";
   int op = 0;
   if(g_dOpen > 0 && g_wOpen > 0 && g_mOpen > 0)
   {
      if(px > g_dOpen && px > g_wOpen && px > g_mOpen) op = 1;
      if(px < g_dOpen && px < g_wOpen && px < g_mOpen) op = -1;
   }
   v += op;
   if(op != 0) g_voteWhy += (op > 0 ? "above " : "below ") + "D/W/M open; ";
   v += g_cta;
   if(g_cta != 0) g_voteWhy += "CTA " + (g_cta > 0 ? "up" : "down") + "; ";
   if(g_imOk)
   {
      int im = InpIMInverse ? -g_imTrend : g_imTrend;
      v += im;
      g_voteWhy += g_imSym + (g_imTrend > 0 ? " rising; " : " falling; ");
   }
   int n = ArraySize(g_ib);
   if(n > 0 && g_ibToday && TimeCurrent() >= g_ib[n - 1].t1)     // today's IB, once complete
   {
      if(px > g_ib[n - 1].hi) { v++; g_voteWhy += "above IB high; "; }
      if(px < g_ib[n - 1].lo) { v--; g_voteWhy += "below IB low; "; }
   }
   if(g_adr > 0 && g_adrUsed >= 100)      // range exhausted: fade the extreme
   {
      if(px >= g_adrHi - 0.1 * g_adr) { v--; g_voteWhy += "ADR exhausted at high; "; }
      if(px <= g_adrLo + 0.1 * g_adr) { v++; g_voteWhy += "ADR exhausted at low; "; }
   }
   v += g_seasVote;
   if(g_seasVote != 0) g_voteWhy += "hour seasonality " + (g_seasVote > 0 ? "up" : "down") + "; ";
   g_vote = (v >= 2) ? 1 : (v <= -2 ? -1 : 0);
   if(g_voteWhy == "") g_voteWhy = "no institutional edge";
}

void Compute()
{
   g_srvOff = (long)MathRound((double)((long)TimeTradeServer() - (long)TimeGMT()) / 3600.0) * 3600;
   ComputeDaily();
   ComputeIB();
   ComputeFixStats();
   ComputeIntermarket();
   ComputeSeasonality();
   ComputeVote();
   if(g_total > 0 && g_total <= ArraySize(BkBuf))
   {
      ArrayInitialize(BkBuf, EMPTY_VALUE);
      BkBuf[g_total - 1] = g_vote;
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
   datetime from = g_t[g_total - 1] - (datetime)(InpDays * 86400);
   datetime t1 = g_t[IMax(0, g_total - 60)], t2 = FT(8);
   double px = g_c[g_total - 1];

   if(On(T_IB) && PeriodSeconds() <= 3600)
   {
      int n = ArraySize(g_ib);
      for(int i = IMax(0, n - InpDays); i < n; i++)
      {
         if(g_ib[i].t0 < from) continue;
         double r = g_ib[i].hi - g_ib[i].lo;
         datetime e = (i == n - 1) ? t2 : g_ib[i].dayEnd;
         Box(g_ib[i].t0, g_ib[i].hi, g_ib[i].t1, g_ib[i].lo, InpIBColor);
         HL(g_ib[i].t0, e, g_ib[i].hi, InpIBColor, STYLE_SOLID, 1);
         HL(g_ib[i].t0, e, g_ib[i].lo, InpIBColor, STYLE_SOLID, 1);
         Txt(g_ib[i].t0, g_ib[i].hi, "IB HIGH", InpIBColor, 7, ANCHOR_LEFT_LOWER);
         Txt(g_ib[i].t0, g_ib[i].lo, "IB LOW", InpIBColor, 7, ANCHOR_LEFT_UPPER);
         if(i == n - 1)
         {
            double ext[4] = {0.5, 1.0, -0.5, -1.0};
            string nm[4]  = {"IB +1.5x", "IB +2x", "IB -1.5x", "IB -2x"};
            for(int k = 0; k < 4; k++)
            {
               double p = (ext[k] > 0) ? g_ib[i].hi + ext[k] * r : g_ib[i].lo + ext[k] * r;
               HL(g_ib[i].t1, t2, p, InpIBColor, STYLE_DOT, 1);
               Txt(t2, p, nm[k] + " " + Px(p), InpIBColor, 6, ANCHOR_RIGHT_LOWER);
            }
         }
      }
   }
   if(On(T_ADR) && g_adr > 0)
   {
      HL(t1, t2, g_adrHi, clrOrangeRed, STYLE_DASH, 1);
      HL(t1, t2, g_adrLo, clrOrangeRed, STYLE_DASH, 1);
      Txt(t2, g_adrHi, StringFormat("ADR HIGH %s (%.0f%% used)", Px(g_adrHi), g_adrUsed), clrOrangeRed, 7, ANCHOR_RIGHT_LOWER);
      Txt(t2, g_adrLo, StringFormat("ADR LOW %s", Px(g_adrLo)), clrOrangeRed, 7, ANCHOR_RIGHT_UPPER);
   }
   if(On(T_OPEN))
   {
      double v[3];
      v[0] = g_dOpen; v[1] = g_wOpen; v[2] = g_mOpen;
      string nm[3] = {"DAILY OPEN", "WEEKLY OPEN", "MONTHLY OPEN"};
      ENUM_LINE_STYLE st[3] = {STYLE_DASH, STYLE_DASHDOT, STYLE_SOLID};
      for(int k = 0; k < 3; k++)
      {
         if(v[k] <= 0) continue;
         HL(t1, t2, v[k], InpLevelColor, st[k], k == 2 ? 2 : 1);
         Txt(t1, v[k], nm[k] + " " + Px(v[k]), InpLevelColor, 7, ANCHOR_LEFT_LOWER);
      }
   }
   if(On(T_PIV) && g_P > 0)
   {
      double v[7];
      v[0] = g_S3; v[1] = g_S2; v[2] = g_S1; v[3] = g_P; v[4] = g_R1; v[5] = g_R2; v[6] = g_R3;
      string nm[7] = {"S3","S2","S1","P","R1","R2","R3"};
      for(int k = 0; k < 7; k++)
      {
         color c = (k < 3) ? InpBullColor : (k > 3 ? InpBearColor : clrGold);
         HL(t1, t2, v[k], c, STYLE_DOT, 1);
         Txt(t2, v[k], "PIVOT " + nm[k] + " " + Px(v[k]), c, 6, ANCHOR_RIGHT_LOWER);
      }
   }
   if(On(T_FIX) && PeriodSeconds() <= 3600)
   {
      datetime dayUTC = (datetime)((((long)g_t[g_total - 1] - g_srvOff) / 86400) * 86400);
      for(int k = InpDays; k >= 0; k--)
      {
         datetime d = dayUTC - k * 86400;
         MqlDateTime md;
         TimeToStruct(d, md);
         if(md.day_of_week == 0 || md.day_of_week == 6) continue;
         datetime f4 = LondonToServer(d, 16, 0), am = LondonToServer(d, 10, 30), pm = LondonToServer(d, 15, 0);
         // last weekday of the month = month-end fix (large rebalancing flows)
         MqlDateTime nx;
         datetime nd = d + 86400;
         TimeToStruct(nd, nx);
         while(nx.day_of_week == 0 || nx.day_of_week == 6) { nd += 86400; TimeToStruct(nd, nx); }
         bool monthEnd = (nx.mon != md.mon);
         VL(f4, InpFixColor, monthEnd ? STYLE_SOLID : STYLE_DASH);
         Txt(f4, px, monthEnd ? "MONTH-END 4PM FIX" : "LON 4PM FIX", InpFixColor, 6, ANCHOR_LEFT_UPPER);
         if(StringFind(_Symbol, "XAU") >= 0 || StringFind(_Symbol, "GOLD") >= 0)
         {
            VL(am, clrGoldenrod, STYLE_DOT);
            VL(pm, clrGoldenrod, STYLE_DOT);
         }
      }
   }
   if(On(T_RND))
   {
      double major = (px > 500) ? 100.0 : 1000 * _Point;
      double rng = MathMax(g_adr, 50 * _Point) * 2.0;
      for(int guard = 0; guard < 12 && major > 0 && 4.0 * rng / major > 40.0; guard++) major *= 10.0;   // max ~40 levels
      double minor = major / 2.0;
      if(minor > 0)
      {
         long q0 = (long)MathFloor((px - rng) / minor);
         for(long q = q0; q <= q0 + 60 && q * minor <= px + rng; q++)    // integer steps: no float drift
         {
            double lv = NormalizeDouble(q * minor, _Digits);
            bool maj = (q % 2 == 0);
            HL(t1, t2, lv, InpRoundColor, maj ? STYLE_SOLID : STYLE_DOT, maj ? 2 : 1);
            Txt(t1, lv, (maj ? "BIG FIGURE " : "ROUND ") + Px(lv), InpRoundColor, 6, ANCHOR_LEFT_LOWER);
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
void LoadStates() { for(int i = 0; i < NB; i++) { string n = GVName(i); g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : (i != T_PIV && i != T_RND); } }
void SaveStates() { for(int i = 0; i < NB; i++) GlobalVariableSet(GVName(i), g_on[i] ? 1.0 : 0.0); }
int  PanelX()     { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - InpPanelW - 10; }

void DrawButtons()
{
   int h = 18, gap = 2;
   int cols = InpPanelRight ? IMax(1, InpBtnCols) : NB;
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

string Pct(int a, int tot) { return tot > 0 ? StringFormat("%.0f%%", 100.0 * a / tot) : "-"; }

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
   AddRow("BANKS - INSTITUTIONAL METHODS", "", acc, 1);
   AddRow("BANKS VOTE", DirStr(g_vote), DirClr(g_vote), 0);
   AddRow("Why", g_voteWhy, txt, 0);

   AddRow("DAILY RANGE & OPENS", "", acc, 2);
   if(g_adr > 0)
   {
      AddRow("ADR " + IntegerToString(InpADRDays) + "d", Px(g_adr) + StringFormat("  used %.0f%%", g_adrUsed), g_adrUsed >= 100 ? clrOrangeRed : txt, 0);
      AddRow("ADR high / low", Px(g_adrHi) + " / " + Px(g_adrLo), txt, 0);
      AddRow("Days > ADR", StringFormat("%.0f%% of last %d", g_adrExceed, InpStatDays), txt, 0);
   }
   AddRow("Daily open", Px(g_dOpen) + (px > g_dOpen ? "  above" : "  below"), px > g_dOpen ? InpBullColor : InpBearColor, 0);
   AddRow("Weekly open", Px(g_wOpen) + (px > g_wOpen ? "  above" : "  below"), px > g_wOpen ? InpBullColor : InpBearColor, 0);
   AddRow("Monthly open", Px(g_mOpen) + (px > g_mOpen ? "  above" : "  below"), px > g_mOpen ? InpBullColor : InpBearColor, 0);
   AddRow("Pivot P / R1 / S1", Px(g_P) + " / " + Px(g_R1) + " / " + Px(g_S1), txt, 0);

   AddRow("INITIAL BALANCE", "", acc, 2);
   int n = ArraySize(g_ib);
   if(n > 0)
   {
      string st = "inside";
      if(px > g_ib[n - 1].hi) st = "ABOVE IB high";
      if(px < g_ib[n - 1].lo) st = "BELOW IB low";
      AddRow(g_ibToday ? "Today IB" : "Last IB", Px(g_ib[n - 1].lo) + " - " + Px(g_ib[n - 1].hi) + "  " + st, txt, 0);
      int tot = g_ibUp + g_ibDn + g_ibBoth + g_ibNone;
      AddRow("IB break stats", "up " + Pct(g_ibUp, tot) + " | down " + Pct(g_ibDn, tot) + " | both " + Pct(g_ibBoth, tot) + " | none " + Pct(g_ibNone, tot), txt, 0);
   }
   else AddRow("IB", "loading M5 history...", clrSilver, 0);

   AddRow("FIXES & FLOWS", "", acc, 2);
   AddRow("4pm fix reversal", g_fixN > 0 ? StringFormat("%.0f%% of %d days", g_fixRev, g_fixN) : "loading...", txt, 0);
   AddRow("Fix times", "WM/R 16:00 London; gold LBMA 10:30 + 15:00 London", clrDimGray, 0);

   AddRow("TREND & INTERMARKET", "", acc, 2);
   AddRow("CTA trend", DirStr(g_cta), DirClr(g_cta), 0);
   AddRow("Mom/Regime/Donch", Arrow(g_tsmom) + " / " + Arrow(g_regime) + " / " + Arrow(g_donch), txt, 0);
   if(g_imOk)
      AddRow("Intermkt " + g_imSym, StringFormat("%s  corr %+.2f", g_imTrend > 0 ? "rising" : "falling", g_imCorr),
             DirClr(InpIMInverse ? -g_imTrend : g_imTrend), 0);
   else AddRow("Intermarket", "no dollar index symbol (set one in inputs)", clrDimGray, 0);

   AddRow("SEASONALITY (" + IntegerToString(InpSeasDays) + " days H1)", "", acc, 2);
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   int h = now.hour;
   AddRow("This hour (" + IntegerToString(h) + ":00)", StringFormat("%+.1f bp avg  t=%.1f", g_hrMean[h], g_hrT[h]),
          MathAbs(g_hrT[h]) >= 2 ? DirClr(g_hrMean[h] > 0 ? 1 : -1) : txt, 0);
   int bu = -1, be = -1;
   for(int k = 0; k < 24; k++)
   {
      if(g_hrN[k] < 10) continue;
      if(bu < 0 || g_hrT[k] > g_hrT[bu]) bu = k;
      if(be < 0 || g_hrT[k] < g_hrT[be]) be = k;
   }
   if(bu >= 0) AddRow("Best / worst hour", StringFormat("%02d:00 (t %.1f) / %02d:00 (t %.1f)", bu, g_hrT[bu], be, g_hrT[be]), txt, 0);
   string dn[7] = {"Sun","Mon","Tue","Wed","Thu","Fri","Sat"};
   string dw = "";
   for(int k = 1; k <= 5; k++) dw += dn[k] + StringFormat(" %+.1f ", g_dwMean[k]);
   AddRow("Weekday avg (bp/h)", dw, txt, 0);

   int bc = IMax(1, InpBtnCols);
   int rows = InpPanelRight ? (NB + bc - 1) / bc : 1;
   int rh = InpFontSize + 7, W = InpPanelRight ? InpPanelW : 380;
   int x = InpPanelRight ? PanelX() : InpBtnX;
   int y = (InpPanelRight ? InpPanelY : InpBtnY) + rows * 20 + 4;
   int vx = 122;
   WrapRows((int)((W - vx - 8) / (IMax(6, InpFontSize) * 0.75)));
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

string Arrow(int d) { return d > 0 ? SYM_UP : (d < 0 ? SYM_DN : "-"); }

//==================================================================
// HANDLERS
//==================================================================
int OnInit()
{
   ObjectsDeleteAll(0, PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(BUF0 + 0, BkBuf, INDICATOR_DATA);
   PlotIndexSetDouble(BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   SYM_UP = ShortToString(0x25B2); SYM_DN = ShortToString(0x25BC); SYM_DOT = ShortToString(0x25CF);
   LoadStates();
   DrawButtons();
   EventSetTimer(60);
   IndicatorSetString(INDICATOR_SHORTNAME, "Institutional Levels");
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
   if((ArraySize(g_ib) == 0 || g_adr <= 0) && g_retry < 30)   // M5 / D1 history was still loading: retry
   {
      g_retry++;
      Compute();
      DrawAll();
   }
   else
   {
      ComputeIntermarket();
      ComputeVote();
      if(g_total <= ArraySize(BkBuf)) BkBuf[g_total - 1] = g_vote;
   }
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
      g_retry = 0;
      ArrayCopy(g_o, open); ArrayCopy(g_h, high); ArrayCopy(g_l, low);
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

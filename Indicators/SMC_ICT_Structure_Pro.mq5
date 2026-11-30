//+------------------------------------------------------------------+
//|                                       SMC_ICT_Structure_Pro.mq5  |
//|   Smart Money Concepts / ICT advanced market-structure suite     |
//|                                                                  |
//|   - Swing + internal structure (HH/HL/LH/LL, BOS, CHoCH)         |
//|   - Success / failure evaluation of every pattern               |
//|       Failed BOS/CHoCH (trap), failed OB -> Breaker,             |
//|       failed FVG -> IFVG, failed liquidity sweep                 |
//|   - Order Blocks, Breakers, FVG, IFVG                            |
//|   - Liquidity: EQH/EQL, sweeps (SFP), PDH/PDL, PWH/PWL           |
//|   - Dealing range: Premium/Discount, Fibonacci, OTE, extensions  |
//|   - ICT kill zones (New York time)                               |
//|   - Multi-timeframe bias (3 higher timeframes)                   |
//|   - Confluence-scored Buy/Sell signals (closed bars, no repaint) |
//|   - Full dashboard with live statistics                          |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "1.00"
#property description "SMC / ICT Market Structure Pro - structure, POIs, liquidity, fib, kill zones, MTF, stats & dashboard"
#property indicator_chart_window
#property indicator_buffers 3
#property indicator_plots   3

#property indicator_label1  "SMC Buy"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrLime
#property indicator_width1  3

#property indicator_label2  "SMC Sell"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  3

#property indicator_label3  "Swing Trend"
#property indicator_type3   DRAW_NONE

//==================================================================
// INPUTS
//==================================================================
input group "=== Market Structure ==="
input int    InpSwingLen      = 10;    // Swing structure pivot length
input int    InpInternalLen   = 3;     // Internal structure pivot length
input int    InpLookback      = 800;   // Bars to analyse
input bool   InpShowSwing     = true;  // Show swing BOS/CHoCH
input bool   InpShowInternal  = true;  // Show internal BOS/CHoCH
input bool   InpShowLabels    = true;  // Show HH/HL/LH/LL labels

input group "=== Success / Failure Evaluation ==="
input int    InpFailBars      = 5;     // Close back inside within N bars = FAILED break
input double InpFollowATR     = 1.0;   // Follow-through (x ATR) = SUCCESS
input int    InpEvalBars      = 30;    // Max bars to resolve a pattern

input group "=== Order Blocks / Breakers ==="
input bool   InpShowOB        = true;  // Show order blocks
input bool   InpOBInternal    = true;  // Also create OBs from internal breaks
input bool   InpOBUseBody     = false; // OB uses candle body (false = full wick)
input int    InpMaxOB         = 4;     // Max active OBs per side
input bool   InpShowBreakers  = true;  // Show breaker blocks (failed OBs)

input group "=== Fair Value Gaps ==="
input bool   InpShowFVG       = true;  // Show FVGs
input double InpFVGMinATR     = 0.25;  // Minimum FVG size (x ATR)
input int    InpMaxFVG        = 5;     // Max active FVGs per side
input bool   InpShowIFVG      = true;  // Show inversion FVGs (failed FVGs)

input group "=== Liquidity ==="
input bool   InpShowEQ        = true;  // Equal highs / lows
input double InpEQTolATR      = 0.10;  // EQH/EQL tolerance (x ATR)
input bool   InpShowSweeps    = true;  // Liquidity sweeps (SFP)
input bool   InpShowPDHL      = true;  // Previous day / week high-low

input group "=== Fibonacci / Premium-Discount ==="
input bool   InpShowFib       = true;  // Fibonacci levels of dealing range
input bool   InpShowPD        = true;  // Premium / Discount / Equilibrium
input bool   InpShowOTE       = true;  // OTE zone 0.62 - 0.79
input bool   InpShowExt       = true;  // Extension targets

input group "=== ICT Kill Zones (New York time) ==="
input bool   InpShowKZ        = true;  // Show kill zones (M1-H1 charts)
input int    InpServerMinusNY = 7;     // Server hour minus New York hour (GMT+2/+3 broker = 7)
input int    InpKZDays        = 3;     // Days to draw
input int    InpAsiaStart     = 20;    // Asia KZ start (NY hour)
input int    InpAsiaEnd       = 0;     // Asia KZ end
input int    InpLonStart      = 2;     // London KZ start
input int    InpLonEnd        = 5;     // London KZ end
input int    InpNYStart       = 7;     // New York AM KZ start
input int    InpNYEnd         = 10;    // New York AM KZ end
input int    InpLCStart       = 10;    // London close KZ start
input int    InpLCEnd         = 12;    // London close KZ end

input group "=== Multi-Timeframe Bias ==="
input ENUM_TIMEFRAMES InpHTF1 = PERIOD_H1;  // HTF 1 (used for signal filter)
input ENUM_TIMEFRAMES InpHTF2 = PERIOD_H4;  // HTF 2
input ENUM_TIMEFRAMES InpHTF3 = PERIOD_D1;  // HTF 3
input int    InpHTFLen        = 5;     // HTF pivot length
input int    InpHTFBars       = 1000;  // HTF bars to load

input group "=== Confluence Signals ==="
input bool   InpSignals       = true;  // Show Buy/Sell signals
input int    InpMinScore      = 5;     // Minimum score (out of 9)
input bool   InpRequireHTF    = true;  // Require HTF 1 bias alignment
input bool   InpRequireIntl   = true;  // Require internal structure alignment (CHoCH first)
input double InpRR            = 2.0;   // Reward:Risk for TP
input int    InpSignalGap     = 10;    // Min bars between signals

input group "=== Dashboard ==="
input bool   InpDashboard     = true;  // Show dashboard
input int    InpDashX         = 10;    // X offset
input int    InpDashY         = 25;    // Y offset
input int    InpFontSize      = 8;     // Font size

input group "=== Alerts ==="
input bool   InpAlertPopup    = true;  // Popup alerts
input bool   InpAlertPush     = false; // Push notifications
input bool   InpAlertSignals  = true;  // Alert on signals
input bool   InpAlertStruct   = false; // Alert on swing BOS/CHoCH + failed breaks
input bool   InpAlertSweeps   = false; // Alert on liquidity sweeps

input group "=== Colors ==="
input color  InpBullColor     = C'38,166,154';   // Bullish
input color  InpBearColor     = C'239,83,80';    // Bearish
input color  InpFailColor     = clrDarkGray;     // Failed pattern
input color  InpBreakerColor  = clrMediumOrchid; // Breaker / IFVG
input color  InpFVGBull       = clrDeepSkyBlue;  // Bullish FVG
input color  InpFVGBear       = clrOrange;       // Bearish FVG
input color  InpLiqColor      = clrGold;         // Liquidity
input color  InpFibColor      = clrGoldenrod;    // Fibonacci
input color  InpOTEColor      = clrGold;         // OTE zone
input color  InpKZColor       = clrSlateGray;    // Kill zones

//==================================================================
// DATA TYPES
//==================================================================
#define PFX "SMCPRO_"
#define MAX_SCORE 9

struct SState
{
   int    hBar;  double hPrice; bool hBroken; bool hSwept; bool hasH;
   int    lBar;  double lPrice; bool lBroken; bool lSwept; bool hasL;
   int    trend;
   double trailTop; int trailTopBar;
   double trailBot; int trailBotBar;
};

struct SEvent      // structure break or sweep
{
   int    from;      // swing bar
   int    brk;       // break / sweep bar
   double level;
   double extreme;   // sweep wick extreme
   int    dir;       // expected direction: +1 bull, -1 bear
   int    kind;      // 0 BOS, 1 CHoCH, 2 sweep
   bool   internal;
   int    result;    // 0 pending, 1 success, -1 failed
   int    rbar;
};

struct SZone       // OB / FVG
{
   int    bar;       // origin bar
   int    created;   // bar when known
   double top;
   double bottom;
   int    dir;       // original direction
   int    kind;      // 0 OB, 1 FVG
   bool   internal;
   int    state;     // 0 fresh, 1 mitigated, 2 broken (breaker / IFVG), 3 dead
   bool   touched;
   int    result;    // 0 pending, 1 held, -1 failed
   int    brk;
   int    endb;
};

struct SLiq
{
   int    b1, b2, created;
   double price;
   int    dir;       // +1 equal highs (BSL), -1 equal lows (SSL)
   bool   swept;
   int    sbar;
};

struct SLabel { int bar; double price; bool high; int t; };

struct SSig
{
   int bar; int dir; double entry; double sl; double tp; int score; int result; int rbar;
};

//==================================================================
// GLOBALS
//==================================================================
double   BuyBuf[], SellBuf[], TrendBuf[];

double   g_o[], g_h[], g_l[], g_c[], g_atr[];
datetime g_t[];
int      g_total = 0;

SState   g_sw, g_in;
SEvent   g_ev[];
SZone    g_z[];
SLiq     g_lq[];
SLabel   g_lb[];
SSig     g_sg[];

int      g_lastSweepBull = -100000, g_lastSweepBear = -100000, g_lastSig = -100000;
int      g_obj = 0;
datetime g_lastBarTime = 0;
bool     g_needRebuild = false;
int      g_retries = 0;
int      g_start = 0;

datetime g_ht0[], g_ht1[], g_ht2[];
int      g_hr0[], g_hr1[], g_hr2[];
bool     g_htfValid[3];
bool     g_htfOk[3];

int      g_buyScore = 0, g_sellScore = 0;

// statistics
int st_bosS, st_bosF, st_chS, st_chF, st_swS, st_swF, st_obS, st_obF, st_fvS, st_fvF, st_sgS, st_sgF;

// symbols (built at runtime so the source stays ASCII)
string SYM_UP, SYM_DN, SYM_OK, SYM_X, SYM_SQF, SYM_SQE, SYM_DOT;

// dashboard rows
string g_dk[]; string g_dv[]; color g_dc[]; int g_dt[]; int g_dn = 0;

//==================================================================
// SMALL HELPERS
//==================================================================
int IMax(int a, int b) { return a > b ? a : b; }
int IMin(int a, int b) { return a < b ? a : b; }

string TFName(ENUM_TIMEFRAMES tf)
{
   if(tf == PERIOD_CURRENT) tf = (ENUM_TIMEFRAMES)_Period;
   string s = EnumToString(tf);
   if(StringFind(s, "PERIOD_") == 0) s = StringSubstr(s, 7);
   return s;
}

string Mark(int r) { return r == 1 ? SYM_OK : (r == -1 ? SYM_X : "..."); }

color Blend(color c, double a)
{
   int bg = (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int ci = (int)c;
   int r  = (int)((bg & 0xFF)         + (((ci & 0xFF)         - (bg & 0xFF))         * a));
   int g  = (int)(((bg >> 8) & 0xFF)  + ((((ci >> 8) & 0xFF)  - ((bg >> 8) & 0xFF))  * a));
   int b  = (int)(((bg >> 16) & 0xFF) + ((((ci >> 16) & 0xFF) - ((bg >> 16) & 0xFF)) * a));
   return (color)(r | (g << 8) | (b << 16));
}

datetime FT(int bars) { return g_t[g_total - 1] + (datetime)(PeriodSeconds() * bars); }

string NewName() { g_obj++; return PFX + "o" + IntegerToString(g_obj); }

void TL(datetime t1, double p1, datetime t2, double p2, color c, ENUM_LINE_STYLE st, int w)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_RAY_LEFT, false);
   ObjectSetInteger(0, n, OBJPROP_BACK, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void Box(datetime t1, double p1, datetime t2, double p2, color c, bool fill, ENUM_LINE_STYLE st = STYLE_SOLID)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, fill);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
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
   ObjectSetInteger(0, n, OBJPROP_BACK, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void Notify(string msg)
{
   if(InpAlertPopup) Alert(msg);
   if(InpAlertPush)  SendNotification(msg);
}

//==================================================================
// PIVOTS / ATR
//==================================================================
bool PivHigh(int p, int len)
{
   if(p - len < 0 || p + len >= g_total) return false;
   double v = g_h[p];
   for(int k = 1; k <= len; k++)
   {
      if(g_h[p - k] >= v) return false;
      if(g_h[p + k] >  v) return false;
   }
   return true;
}

bool PivLow(int p, int len)
{
   if(p - len < 0 || p + len >= g_total) return false;
   double v = g_l[p];
   for(int k = 1; k <= len; k++)
   {
      if(g_l[p - k] <= v) return false;
      if(g_l[p + k] <  v) return false;
   }
   return true;
}

void ComputeATR(int from)
{
   ArrayResize(g_atr, g_total);
   int a0 = IMax(1, from - 60);
   double atr = g_h[a0] - g_l[a0];
   for(int i = a0; i < g_total; i++)
   {
      double tr = MathMax(g_h[i] - g_l[i], MathMax(MathAbs(g_h[i] - g_c[i - 1]), MathAbs(g_l[i] - g_c[i - 1])));
      if(i == a0) atr = tr; else atr = (atr * 13.0 + tr) / 14.0;
      g_atr[i] = MathMax(atr, _Point);
   }
   for(int i = 0; i < a0; i++) g_atr[i] = g_atr[a0];
}

//==================================================================
// KILL ZONES
//==================================================================
bool InHours(int h, int s, int e)
{
   if(s == e) return false;
   if(s < e) return (h >= s && h < e);
   return (h >= s || h < e);
}

int KZIndex(datetime serverTime)
{
   if(PeriodSeconds() > 3600) return -1;
   MqlDateTime dt;
   TimeToStruct(serverTime - (datetime)(InpServerMinusNY * 3600), dt);
   int h = dt.hour;
   if(InHours(h, InpLonStart,  InpLonEnd))  return 1;
   if(InHours(h, InpNYStart,   InpNYEnd))   return 2;
   if(InHours(h, InpLCStart,   InpLCEnd))   return 3;
   if(InHours(h, InpAsiaStart, InpAsiaEnd)) return 0;
   return -1;
}

string KZName(int k)
{
   switch(k)
   {
      case 0: return "ASIA";
      case 1: return "LONDON";
      case 2: return "NEW YORK AM";
      case 3: return "LONDON CLOSE";
   }
   return "";
}

//==================================================================
// HIGHER TIMEFRAME STRUCTURE (no look-ahead)
//==================================================================
bool ComputeHTF(ENUM_TIMEFRAMES tf, datetime &tt[], int &tr[])
{
   ArrayResize(tt, 0);
   ArrayResize(tr, 0);
   MqlRates r[];
   int len = InpHTFLen;
   int n = CopyRates(_Symbol, tf, 0, InpHTFBars, r);
   if(n < len * 2 + 5) return false;
   ArrayResize(tt, n);
   ArrayResize(tr, n);
   double hP = 0, lP = 0;
   bool hasH = false, hasL = false, hB = true, lB = true;
   int trend = 0;
   for(int b = 0; b < n; b++)
   {
      tt[b] = r[b].time;
      int p = b - len;
      if(p - len >= 0)
      {
         bool ph = true, pl = true;
         for(int k = 1; k <= len; k++)
         {
            if(r[p - k].high >= r[p].high || r[p + k].high > r[p].high) ph = false;
            if(r[p - k].low  <= r[p].low  || r[p + k].low  < r[p].low)  pl = false;
         }
         if(ph) { hP = r[p].high; hasH = true; hB = false; }
         if(pl) { lP = r[p].low;  hasL = true; lB = false; }
      }
      if(b < n - 1)   // closed HTF bars only
      {
         if(hasH && !hB && r[b].close > hP) { trend = 1;  hB = true; }
         if(hasL && !lB && r[b].close < lP) { trend = -1; lB = true; }
      }
      tr[b] = trend;
   }
   return true;
}

// trend of the last CLOSED HTF bar at time t
int TrendAt(const datetime &tt[], const int &tr[], datetime t)
{
   int n = ArraySize(tt);
   if(n < 2 || t < tt[0]) return 0;
   int lo = 0, hi = n - 1;
   while(lo < hi)
   {
      int mid = (lo + hi + 1) / 2;
      if(tt[mid] <= t) lo = mid; else hi = mid - 1;
   }
   if(lo < 1) return 0;
   return tr[lo - 1];
}

int HTFAt(int k, datetime t)
{
   if(!g_htfValid[k] || !g_htfOk[k]) return 0;
   if(k == 0) return TrendAt(g_ht0, g_hr0, t);
   if(k == 1) return TrendAt(g_ht1, g_hr1, t);
   return TrendAt(g_ht2, g_hr2, t);
}

int HTFNow(int k)
{
   if(!g_htfValid[k] || !g_htfOk[k]) return 0;
   if(k == 0) return g_hr0[ArraySize(g_hr0) - 1];
   if(k == 1) return g_hr1[ArraySize(g_hr1) - 1];
   return g_hr2[ArraySize(g_hr2) - 1];
}

ENUM_TIMEFRAMES HTFtf(int k) { return k == 0 ? InpHTF1 : (k == 1 ? InpHTF2 : InpHTF3); }

//==================================================================
// ADDERS
//==================================================================
void AddEvent(int from, int brk, double level, double extreme, int dir, int kind, bool internal)
{
   int n = ArraySize(g_ev);
   ArrayResize(g_ev, n + 1, 512);
   g_ev[n].from = from;   g_ev[n].brk = brk;     g_ev[n].level = level;
   g_ev[n].extreme = extreme; g_ev[n].dir = dir; g_ev[n].kind = kind;
   g_ev[n].internal = internal; g_ev[n].result = 0; g_ev[n].rbar = -1;
   if(kind == 2)
   {
      if(dir == 1) g_lastSweepBull = brk; else g_lastSweepBear = brk;
   }
}

void AddZone(int bar, int created, double top, double bottom, int dir, int kind, bool internal)
{
   if(top <= bottom) return;
   int n = ArraySize(g_z);
   for(int i = n - 1; i >= 0 && i >= n - 20; i--)            // avoid duplicates
      if(g_z[i].bar == bar && g_z[i].kind == kind && g_z[i].dir == dir) return;
   ArrayResize(g_z, n + 1, 512);
   g_z[n].bar = bar; g_z[n].created = created; g_z[n].top = top; g_z[n].bottom = bottom;
   g_z[n].dir = dir; g_z[n].kind = kind; g_z[n].internal = internal; g_z[n].state = 0;
   g_z[n].touched = false; g_z[n].result = 0; g_z[n].brk = -1; g_z[n].endb = -1;
}

void AddLiq(int b1, int b2, double price, int dir, int created)
{
   int n = ArraySize(g_lq);
   ArrayResize(g_lq, n + 1, 256);
   g_lq[n].b1 = b1; g_lq[n].b2 = b2; g_lq[n].created = created; g_lq[n].price = price;
   g_lq[n].dir = dir; g_lq[n].swept = false; g_lq[n].sbar = -1;
}

void AddLabel(int bar, double price, bool high, int t)
{
   int n = ArraySize(g_lb);
   ArrayResize(g_lb, n + 1, 256);
   g_lb[n].bar = bar; g_lb[n].price = price; g_lb[n].high = high; g_lb[n].t = t;
}

void AddSignal(int bar, int dir, double entry, double sl, double tp, int score)
{
   int n = ArraySize(g_sg);
   ArrayResize(g_sg, n + 1, 128);
   g_sg[n].bar = bar; g_sg[n].dir = dir; g_sg[n].entry = entry; g_sg[n].sl = sl;
   g_sg[n].tp = tp; g_sg[n].score = score; g_sg[n].result = 0; g_sg[n].rbar = -1;
}

//==================================================================
// ORDER BLOCK CREATION
// Bull OB = last bearish candle at the origin (lowest low) of the leg
// that broke structure.  Bear OB = mirror.
//==================================================================
void CreateOB(int dir, int fromBar, int b, bool internal)
{
   int lo = IMax(0, fromBar), hi = b - 1;
   if(hi < lo) hi = lo;
   int ext = lo;
   for(int i = lo; i <= hi; i++)
   {
      if(dir == 1) { if(g_l[i] < g_l[ext]) ext = i; }
      else         { if(g_h[i] > g_h[ext]) ext = i; }
   }
   int ob = -1;
   for(int i = ext; i >= IMax(0, ext - 5); i--)
   {
      bool opp = (dir == 1) ? (g_c[i] < g_o[i]) : (g_c[i] > g_o[i]);
      if(opp) { ob = i; break; }
   }
   if(ob < 0) ob = ext;
   double top = InpOBUseBody ? MathMax(g_o[ob], g_c[ob]) : g_h[ob];
   double bot = InpOBUseBody ? MathMin(g_o[ob], g_c[ob]) : g_l[ob];
   if(dir == 1) bot = MathMin(bot, g_l[ext]);
   else         top = MathMax(top, g_h[ext]);
   AddZone(ob, b, top, bot, dir, 0, internal);
}

//==================================================================
// STRUCTURE ENGINE (one bar)
//==================================================================
void ProcessStructure(SState &s, int b, int len, bool internal)
{
   int p = b - len;
   if(p - len >= 0)
   {
      if(PivHigh(p, len))
      {
         int t = 0;
         if(s.hasH) t = (g_h[p] > s.hPrice) ? 1 : 2;           // 1 HH, 2 LH
         if(!internal && s.hasH && MathAbs(g_h[p] - s.hPrice) <= InpEQTolATR * g_atr[p])
            AddLiq(s.hBar, p, MathMax(g_h[p], s.hPrice), 1, b);
         s.hBar = p; s.hPrice = g_h[p]; s.hBroken = false; s.hSwept = false; s.hasH = true;
         s.trailTop = g_h[p]; s.trailTopBar = p;
         if(!internal) AddLabel(p, g_h[p], true, t);
      }
      if(PivLow(p, len))
      {
         int t = 0;
         if(s.hasL) t = (g_l[p] < s.lPrice) ? 1 : 2;           // 1 LL, 2 HL
         if(!internal && s.hasL && MathAbs(g_l[p] - s.lPrice) <= InpEQTolATR * g_atr[p])
            AddLiq(s.lBar, p, MathMin(g_l[p], s.lPrice), -1, b);
         s.lBar = p; s.lPrice = g_l[p]; s.lBroken = false; s.lSwept = false; s.hasL = true;
         s.trailBot = g_l[p]; s.trailBotBar = p;
         if(!internal) AddLabel(p, g_l[p], false, t);
      }
   }

   if(g_h[b] > s.trailTop) { s.trailTop = g_h[b]; s.trailTopBar = b; }
   if(g_l[b] < s.trailBot) { s.trailBot = g_l[b]; s.trailBotBar = b; }

   // --- bullish break / buy-side sweep
   if(s.hasH && !s.hBroken)
   {
      if(g_c[b] > s.hPrice)                                    // body close = acceptance
      {
         int kind = (s.trend == -1) ? 1 : 0;
         s.hBroken = true; s.trend = 1;
         AddEvent(s.hBar, b, s.hPrice, 0.0, 1, kind, internal);
         if(!internal || InpOBInternal) CreateOB(1, s.hBar, b, internal);
      }
      else if(!internal && !s.hSwept && g_h[b] > s.hPrice)     // wick only = rejection (SFP)
      {
         s.hSwept = true;
         AddEvent(s.hBar, b, s.hPrice, g_h[b], -1, 2, false);
      }
   }
   // --- bearish break / sell-side sweep
   if(s.hasL && !s.lBroken)
   {
      if(g_c[b] < s.lPrice)
      {
         int kind = (s.trend == 1) ? 1 : 0;
         s.lBroken = true; s.trend = -1;
         AddEvent(s.lBar, b, s.lPrice, 0.0, -1, kind, internal);
         if(!internal || InpOBInternal) CreateOB(-1, s.lBar, b, internal);
      }
      else if(!internal && !s.lSwept && g_l[b] < s.lPrice)
      {
         s.lSwept = true;
         AddEvent(s.lBar, b, s.lPrice, g_l[b], 1, 2, false);
      }
   }
}

void DetectFVG(int b)
{
   if(b < 2) return;
   double minG = InpFVGMinATR * g_atr[b];
   if(g_l[b] > g_h[b - 2] && (g_l[b] - g_h[b - 2]) >= minG && g_c[b - 1] > g_o[b - 1])
      AddZone(b - 1, b, g_l[b], g_h[b - 2], 1, 1, false);
   if(g_h[b] < g_l[b - 2] && (g_l[b - 2] - g_h[b]) >= minG && g_c[b - 1] < g_o[b - 1])
      AddZone(b - 1, b, g_l[b - 2], g_h[b], -1, 1, false);
}

//==================================================================
// SUCCESS / FAILURE EVALUATION (one bar)
//==================================================================
void UpdateEvents(int b)
{
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].result != 0 || g_ev[i].brk >= b) continue;
      double a = g_atr[g_ev[i].brk];
      int age = b - g_ev[i].brk;
      int d   = g_ev[i].dir;
      int res = 0;
      if(g_ev[i].kind <= 1)
      {
         // FAILED  : closes back through the broken level within InpFailBars (fakeout / trap)
         //           or no follow-through within InpEvalBars
         // SUCCESS : price extends InpFollowATR x ATR beyond the level first
         double tgt = g_ev[i].level + d * InpFollowATR * a;
         bool back  = (d == 1) ? (g_c[b] < g_ev[i].level) : (g_c[b] > g_ev[i].level);
         bool hit   = (d == 1) ? (g_h[b] >= tgt) : (g_l[b] <= tgt);
         if(back && age <= InpFailBars) res = -1;
         else if(hit)                   res = 1;
         else if(age >= InpEvalBars)    res = -1;
      }
      else
      {
         // SWEEP SUCCESS : reversal displacement of 2 x FollowATR from the swept level
         // SWEEP FAILED  : close beyond the sweep wick (liquidity was fuel for continuation)
         double tgt = g_ev[i].level + d * 2.0 * InpFollowATR * a;
         bool inval = (d == -1) ? (g_c[b] > g_ev[i].extreme) : (g_c[b] < g_ev[i].extreme);
         bool hit   = (d == -1) ? (g_l[b] <= tgt) : (g_h[b] >= tgt);
         if(inval)                    res = -1;
         else if(hit)                 res = 1;
         else if(age >= InpEvalBars)  res = -1;
      }
      if(res != 0) { g_ev[i].result = res; g_ev[i].rbar = b; }
   }
}

void UpdateZones(int b)
{
   int n = ArraySize(g_z);
   for(int i = 0; i < n; i++)
   {
      if(g_z[i].state == 3 || g_z[i].created >= b) continue;
      double a = g_atr[g_z[i].created];
      if(g_z[i].state <= 1)
      {
         if(g_z[i].dir == 1)
         {
            if(g_l[b] <= g_z[i].top && !g_z[i].touched) { g_z[i].touched = true; g_z[i].state = 1; }
            if(g_c[b] < g_z[i].bottom)
            {
               g_z[i].state = 2; g_z[i].brk = b;                 // failed -> breaker / IFVG
               if(g_z[i].result == 0) g_z[i].result = -1;
               continue;
            }
            if(g_z[i].touched && g_z[i].result == 0 && g_h[b] >= g_z[i].top + InpFollowATR * a)
               g_z[i].result = 1;                                 // respected
         }
         else
         {
            if(g_h[b] >= g_z[i].bottom && !g_z[i].touched) { g_z[i].touched = true; g_z[i].state = 1; }
            if(g_c[b] > g_z[i].top)
            {
               g_z[i].state = 2; g_z[i].brk = b;
               if(g_z[i].result == 0) g_z[i].result = -1;
               continue;
            }
            if(g_z[i].touched && g_z[i].result == 0 && g_l[b] <= g_z[i].bottom - InpFollowATR * a)
               g_z[i].result = 1;
         }
      }
      else if(g_z[i].state == 2)
      {
         // flipped zone dies when price closes back through it
         if(g_z[i].dir == 1 && g_c[b] > g_z[i].top)    { g_z[i].state = 3; g_z[i].endb = b; }
         if(g_z[i].dir == -1 && g_c[b] < g_z[i].bottom) { g_z[i].state = 3; g_z[i].endb = b; }
      }
   }
}

void UpdateLiq(int b)
{
   int n = ArraySize(g_lq);
   for(int i = 0; i < n; i++)
   {
      if(g_lq[i].swept || g_lq[i].created >= b) continue;
      if((g_lq[i].dir == 1 && g_h[b] > g_lq[i].price) || (g_lq[i].dir == -1 && g_l[b] < g_lq[i].price))
      { g_lq[i].swept = true; g_lq[i].sbar = b; }
   }
}

void UpdateSignals(int b)
{
   int n = ArraySize(g_sg);
   for(int i = 0; i < n; i++)
   {
      if(g_sg[i].result != 0 || g_sg[i].bar >= b) continue;
      int res = 0;
      if(g_sg[i].dir == 1)
      {
         if(g_l[b] <= g_sg[i].sl)      res = -1;     // conservative: SL first
         else if(g_h[b] >= g_sg[i].tp) res = 1;
      }
      else
      {
         if(g_h[b] >= g_sg[i].sl)      res = -1;
         else if(g_l[b] <= g_sg[i].tp) res = 1;
      }
      if(res != 0) { g_sg[i].result = res; g_sg[i].rbar = b; }
   }
}

//==================================================================
// CONFLUENCE SCORE (max 9)
//   1 swing trend   2 internal trend   3 HTF bias
//   4 discount/premium   5 OTE   6 OB/Breaker POI   7 FVG/IFVG POI
//   8 recent liquidity sweep   9 kill zone
//==================================================================
int Score(int b, int dir, double &poiLvl, bool &poi)
{
   int sc = 0;
   poi = false; poiLvl = 0;
   if(g_sw.trend == dir) sc++;
   if(g_in.trend == dir) sc++;
   if(HTFAt(0, g_t[b]) == dir) sc++;

   double top = g_sw.trailTop, bot = g_sw.trailBot, R = top - bot;
   if(g_sw.hasH && g_sw.hasL && R > 0)
   {
      double eq = (top + bot) / 2.0, c = g_c[b];
      if(dir == 1 && c < eq) sc++;
      if(dir == -1 && c > eq) sc++;
      if(dir == 1 && c <= top - 0.62 * R && c >= top - 0.79 * R) sc++;
      if(dir == -1 && c >= bot + 0.62 * R && c <= bot + 0.79 * R) sc++;
   }

   bool ob = false, fv = false;
   int n = ArraySize(g_z);
   for(int i = 0; i < n; i++)
   {
      if(g_z[i].state == 3 || g_z[i].created >= b) continue;
      if(g_z[i].state == 2 && g_z[i].brk >= b) continue;
      int ed = (g_z[i].state == 2) ? -g_z[i].dir : g_z[i].dir;
      if(ed != dir) continue;
      bool touch = (dir == 1) ? (g_l[b] <= g_z[i].top && g_c[b] >= g_z[i].bottom)
                              : (g_h[b] >= g_z[i].bottom && g_c[b] <= g_z[i].top);
      if(!touch) continue;
      if(g_z[i].kind == 0) ob = true; else fv = true;
      if(dir == 1) poiLvl = poi ? MathMin(poiLvl, g_z[i].bottom) : g_z[i].bottom;
      else         poiLvl = poi ? MathMax(poiLvl, g_z[i].top)    : g_z[i].top;
      poi = true;
   }
   if(ob) sc++;
   if(fv) sc++;

   int ls = (dir == 1) ? g_lastSweepBull : g_lastSweepBear;
   if(b - ls <= 20) sc++;
   if(KZIndex(g_t[b]) >= 0) sc++;
   return sc;
}

void CheckSignals(int b)
{
   if(b - g_lastSig < InpSignalGap) return;
   for(int s = 0; s < 2; s++)
   {
      int dir = (s == 0) ? 1 : -1;
      if(InpRequireHTF && g_htfValid[0] && g_htfOk[0] && HTFAt(0, g_t[b]) != dir) continue;
      if(InpRequireIntl && g_in.trend != dir) continue;
      double lvl; bool poi;
      int sc = Score(b, dir, lvl, poi);
      if(!poi || sc < InpMinScore) continue;
      double mid = (g_h[b] + g_l[b]) / 2.0;
      bool conf = (dir == 1) ? (g_c[b] > g_o[b] && g_c[b] > mid) : (g_c[b] < g_o[b] && g_c[b] < mid);
      if(!conf) continue;
      double a = g_atr[b];
      double entry = g_c[b];
      double sl = (dir == 1) ? MathMin(lvl, g_l[b]) - 0.1 * a : MathMax(lvl, g_h[b]) + 0.1 * a;
      double risk = MathAbs(entry - sl);
      if(risk <= 0) continue;
      double tp = entry + dir * InpRR * risk;
      AddSignal(b, dir, entry, sl, tp, sc);
      g_lastSig = b;
      if(dir == 1) BuyBuf[b] = g_l[b] - 0.3 * a; else SellBuf[b] = g_h[b] + 0.3 * a;
      break;
   }
}

//==================================================================
// STATISTICS
//==================================================================
void ComputeStats()
{
   st_bosS = st_bosF = st_chS = st_chF = st_swS = st_swF = 0;
   st_obS = st_obF = st_fvS = st_fvF = st_sgS = st_sgF = 0;
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      int r = g_ev[i].result;
      if(r == 0) continue;
      if(g_ev[i].kind == 0) { if(r == 1) st_bosS++; else st_bosF++; }
      if(g_ev[i].kind == 1) { if(r == 1) st_chS++;  else st_chF++; }
      if(g_ev[i].kind == 2) { if(r == 1) st_swS++;  else st_swF++; }
   }
   n = ArraySize(g_z);
   for(int i = 0; i < n; i++)
   {
      int r = g_z[i].result;
      if(r == 0) continue;
      if(g_z[i].kind == 0) { if(r == 1) st_obS++; else st_obF++; }
      else                 { if(r == 1) st_fvS++; else st_fvF++; }
   }
   n = ArraySize(g_sg);
   for(int i = 0; i < n; i++)
   {
      if(g_sg[i].result == 1) st_sgS++;
      if(g_sg[i].result == -1) st_sgF++;
   }
}

//==================================================================
// DRAWING
//==================================================================
void DrawStructure(int start)
{
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].brk < start) continue;
      SEvent e = g_ev[i];
      if(e.kind <= 1)
      {
         if(e.internal && !InpShowInternal) continue;
         if(!e.internal && !InpShowSwing) continue;
         color c = (e.dir == 1) ? InpBullColor : InpBearColor;
         if(e.result == -1) c = InpFailColor;
         string nm  = (e.internal ? "i" : "") + (e.kind == 1 ? "CHoCH" : "BOS");
         string txt = (e.result == -1) ? (SYM_X + " Failed " + nm) : (e.result == 1 ? nm + " " + SYM_OK : nm);
         TL(g_t[e.from], e.level, g_t[e.brk], e.level, c, e.internal ? STYLE_DASH : STYLE_SOLID, 1);
         int mid = (e.from + e.brk) / 2;
         Txt(g_t[mid], e.level, txt, c, e.internal ? 6 : 8, e.dir == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
         if(e.result == -1 && !e.internal && e.rbar > 0 && (e.rbar - e.brk) <= InpFailBars)
            Txt(g_t[e.rbar], e.dir == 1 ? g_l[e.rbar] : g_h[e.rbar], "TRAP",
                InpFailColor, 7, e.dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
      }
      else if(InpShowSweeps)
      {
         color c = (e.result == -1) ? InpFailColor : (e.dir == 1 ? InpBullColor : InpBearColor);
         TL(g_t[e.from], e.level, g_t[e.brk], e.level, c, STYLE_DOT, 1);
         string txt = "$ Sweep " + (e.result == 1 ? SYM_OK : (e.result == -1 ? SYM_X : ""));
         Txt(g_t[e.brk], e.extreme, txt, c, 7, e.dir == -1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      }
   }

   if(InpShowLabels)
   {
      n = ArraySize(g_lb);
      for(int i = 0; i < n; i++)
      {
         if(g_lb[i].bar < start || g_lb[i].t == 0) continue;
         if(g_lb[i].high)
            Txt(g_t[g_lb[i].bar], g_lb[i].price, g_lb[i].t == 1 ? "HH" : "LH",
                g_lb[i].t == 1 ? InpBullColor : InpBearColor, 7, ANCHOR_LOWER);
         else
            Txt(g_t[g_lb[i].bar], g_lb[i].price, g_lb[i].t == 1 ? "LL" : "HL",
                g_lb[i].t == 1 ? InpBearColor : InpBullColor, 7, ANCHOR_UPPER);
      }
   }
}

void DrawZones(int start)
{
   int cOB[2] = {0, 0}, cBR[2] = {0, 0}, cFV[2] = {0, 0}, cIF[2] = {0, 0};
   datetime fut = FT(8);
   int n = ArraySize(g_z);
   for(int i = n - 1; i >= 0; i--)
   {
      if(g_z[i].state == 3 || g_z[i].created < start) continue;
      SZone z = g_z[i];
      int ed = (z.state == 2) ? -z.dir : z.dir;
      int k  = (ed == 1) ? 0 : 1;
      string sg = (ed == 1) ? "+" : "-";
      if(z.kind == 0)
      {
         if(z.state <= 1)
         {
            if(!InpShowOB || cOB[k] >= InpMaxOB) continue;
            cOB[k]++;
            color base = (z.dir == 1) ? InpBullColor : InpBearColor;
            Box(g_t[z.bar], z.top, fut, z.bottom, Blend(base, z.state == 1 ? 0.18 : 0.32), true);
            string t = (z.internal ? "iOB " : "OB ") + sg + (z.state == 1 ? " (mitigated)" : "");
            if(z.result == 1) t += " " + SYM_OK;
            Txt(g_t[z.bar], z.top, t, base, 7, ANCHOR_LEFT_LOWER);
         }
         else
         {
            if(!InpShowBreakers || cBR[k] >= InpMaxOB) continue;
            cBR[k]++;
            Box(g_t[z.bar], z.top, fut, z.bottom, Blend(InpBreakerColor, 0.25), true);
            Txt(g_t[z.bar], z.top, "Breaker " + sg + "  (failed OB " + SYM_X + ")", InpBreakerColor, 7, ANCHOR_LEFT_LOWER);
         }
      }
      else
      {
         if(z.state <= 1)
         {
            if(!InpShowFVG || cFV[k] >= InpMaxFVG) continue;
            cFV[k]++;
            color base = (z.dir == 1) ? InpFVGBull : InpFVGBear;
            Box(g_t[z.bar], z.top, fut, z.bottom, Blend(base, z.state == 1 ? 0.14 : 0.26), true);
            string t = "FVG " + sg + (z.result == 1 ? " " + SYM_OK : "");
            Txt(fut, (z.top + z.bottom) / 2.0, t, base, 6, ANCHOR_LEFT);
         }
         else
         {
            if(!InpShowIFVG || cIF[k] >= InpMaxFVG) continue;
            cIF[k]++;
            Box(g_t[z.bar], z.top, fut, z.bottom, Blend(InpBreakerColor, 0.18), true);
            Txt(fut, (z.top + z.bottom) / 2.0, "IFVG " + sg, InpBreakerColor, 6, ANCHOR_LEFT);
         }
      }
   }
}

void DrawLiquidity(int start)
{
   if(!InpShowEQ) return;
   datetime fut = FT(8);
   int cU = 0, cS = 0;
   int n = ArraySize(g_lq);
   for(int i = n - 1; i >= 0; i--)
   {
      if(g_lq[i].created < start) continue;
      string nm = (g_lq[i].dir == 1) ? "EQH  BSL $$$" : "EQL  SSL $$$";
      ENUM_ANCHOR_POINT an = (g_lq[i].dir == 1) ? ANCHOR_LOWER : ANCHOR_UPPER;
      if(!g_lq[i].swept)
      {
         if(cU >= 8) continue;
         cU++;
         TL(g_t[g_lq[i].b1], g_lq[i].price, fut, g_lq[i].price, InpLiqColor, STYLE_DOT, 1);
         Txt(g_t[g_lq[i].b2], g_lq[i].price, nm, InpLiqColor, 7, an);
      }
      else
      {
         if(cS >= 6) continue;
         cS++;
         TL(g_t[g_lq[i].b1], g_lq[i].price, g_t[g_lq[i].sbar], g_lq[i].price, InpFailColor, STYLE_DOT, 1);
         Txt(g_t[g_lq[i].sbar], g_lq[i].price, (g_lq[i].dir == 1 ? "EQH" : "EQL") + string(" taken"), InpFailColor, 6, an);
      }
   }
}

void DrawFib()
{
   if(!(g_sw.hasH && g_sw.hasL)) return;
   double top = g_sw.trailTop, bot = g_sw.trailBot, R = top - bot;
   if(R <= 0) return;
   int dir = (g_sw.trend >= 0) ? 1 : -1;
   int sb  = IMin(g_sw.trailTopBar, g_sw.trailBotBar);
   if(sb < 0) return;
   datetime t1 = g_t[sb], t2 = FT(14), tl = FT(15);
   double eq = (top + bot) / 2.0;

   if(InpShowPD)
   {
      Box(t1, top, t2, eq, Blend(InpBearColor, 0.45), false, STYLE_DOT);
      Box(t1, eq, t2, bot, Blend(InpBullColor, 0.45), false, STYLE_DOT);
      Txt(t1, top, "PREMIUM (sell zone)", InpBearColor, 7, ANCHOR_LEFT_LOWER);
      Txt(t1, bot, "DISCOUNT (buy zone)", InpBullColor, 7, ANCHOR_LEFT_UPPER);
      TL(t1, eq, t2, eq, clrSilver, STYLE_DASH, 1);
      Txt(tl, eq, "EQUILIBRIUM 0.5", clrSilver, 7, ANCHOR_LEFT);
   }
   if(InpShowFib)
   {
      double lv[] = {0.0, 0.236, 0.382, 0.618, 0.705, 0.786, 1.0};
      for(int i = 0; i < ArraySize(lv); i++)
      {
         double pr = (dir == 1) ? top - lv[i] * R : bot + lv[i] * R;
         TL(t1, pr, t2, pr, InpFibColor, STYLE_DOT, 1);
         Txt(tl, pr, DoubleToString(lv[i], 3) + "  " + DoubleToString(pr, _Digits), InpFibColor, 7, ANCHOR_LEFT);
      }
   }
   if(InpShowOTE)
   {
      double p1 = (dir == 1) ? top - 0.62 * R : bot + 0.62 * R;
      double p2 = (dir == 1) ? top - 0.79 * R : bot + 0.79 * R;
      Box(t1, p1, t2, p2, Blend(InpOTEColor, 0.16), true);
      Txt(t2, p1, (dir == 1 ? "BUY OTE 62-79%" : "SELL OTE 62-79%"), InpOTEColor, 7, dir == 1 ? ANCHOR_RIGHT_UPPER : ANCHOR_RIGHT_LOWER);
   }
   if(InpShowExt)
   {
      double ex[] = {0.272, 0.618, 1.0};
      for(int i = 0; i < ArraySize(ex); i++)
      {
         double pr = (dir == 1) ? top + ex[i] * R : bot - ex[i] * R;
         TL(t1, pr, t2, pr, InpFibColor, STYLE_DASHDOT, 1);
         Txt(tl, pr, "-" + DoubleToString(ex[i], 3) + " TARGET  " + DoubleToString(pr, _Digits), InpFibColor, 7, ANCHOR_LEFT);
      }
   }
}

void DrawKillZones(int start)
{
   if(!InpShowKZ || PeriodSeconds() > 3600) return;
   datetime from = g_t[g_total - 1] - (datetime)(InpKZDays * 86400);
   int cur = -1, sb = -1;
   double hi = 0, lo = 0;
   for(int b = IMax(0, start); b < g_total; b++)
   {
      if(g_t[b] < from) continue;
      int k = KZIndex(g_t[b]);
      if(k != cur)
      {
         if(cur >= 0 && sb >= 0)
         {
            Box(g_t[sb], hi, g_t[b - 1], lo, Blend(InpKZColor, 0.9), false, STYLE_DOT);
            Txt(g_t[sb], hi, KZName(cur) + " KZ", InpKZColor, 6, ANCHOR_LEFT_LOWER);
         }
         cur = k; sb = b; hi = g_h[b]; lo = g_l[b];
      }
      else if(cur >= 0)
      {
         hi = MathMax(hi, g_h[b]); lo = MathMin(lo, g_l[b]);
      }
   }
   if(cur >= 0 && sb >= 0)
   {
      Box(g_t[sb], hi, g_t[g_total - 1], lo, Blend(InpKZColor, 0.9), false, STYLE_DOT);
      Txt(g_t[sb], hi, KZName(cur) + " KZ", InpKZColor, 6, ANCHOR_LEFT_LOWER);
   }
}

void DrawHL(ENUM_TIMEFRAMES tf, string hn, string ln, ENUM_LINE_STYLE st)
{
   double h = iHigh(_Symbol, tf, 1), l = iLow(_Symbol, tf, 1);
   datetime t = iTime(_Symbol, tf, 1);
   if(h <= 0 || l <= 0 || t <= 0) return;
   datetime t2 = FT(20);
   TL(t, h, t2, h, InpLiqColor, st, 1);
   TL(t, l, t2, l, InpLiqColor, st, 1);
   Txt(t2, h, hn + " " + DoubleToString(h, _Digits), InpLiqColor, 7, ANCHOR_RIGHT_LOWER);
   Txt(t2, l, ln + " " + DoubleToString(l, _Digits), InpLiqColor, 7, ANCHOR_RIGHT_UPPER);
}

void DrawSignals(int start)
{
   int n = ArraySize(g_sg);
   for(int i = 0; i < n; i++)
   {
      if(g_sg[i].bar < start) continue;
      int b = g_sg[i].bar;
      double a = g_atr[b];
      color c = (g_sg[i].dir == 1) ? clrLime : clrRed;
      string t = (g_sg[i].dir == 1 ? "BUY " : "SELL ") + IntegerToString(g_sg[i].score) + "/" + IntegerToString(MAX_SCORE) + " " + Mark(g_sg[i].result);
      Txt(g_t[b], g_sg[i].dir == 1 ? g_l[b] - 0.9 * a : g_h[b] + 0.9 * a, t, c, 7,
          g_sg[i].dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
   }
   if(n > 0)   // trade levels of the latest signal
   {
      SSig s = g_sg[n - 1];
      datetime t1 = g_t[s.bar];
      datetime t2 = (s.bar + 20 < g_total) ? g_t[s.bar + 20] : FT(s.bar + 20 - (g_total - 1));
      TL(t1, s.entry, t2, s.entry, clrSilver, STYLE_SOLID, 1);
      TL(t1, s.sl,    t2, s.sl,    InpBearColor, STYLE_DASH, 1);
      TL(t1, s.tp,    t2, s.tp,    InpBullColor, STYLE_DASH, 1);
      Txt(t2, s.entry, "Entry " + DoubleToString(s.entry, _Digits), clrSilver, 7, ANCHOR_LEFT);
      Txt(t2, s.sl, "SL " + DoubleToString(s.sl, _Digits), InpBearColor, 7, ANCHOR_LEFT);
      Txt(t2, s.tp, "TP 1:" + DoubleToString(InpRR, 1) + " " + DoubleToString(s.tp, _Digits), InpBullColor, 7, ANCHOR_LEFT);
   }
}

//==================================================================
// DASHBOARD
//==================================================================
void AddRow(string k, string v, color c, int type)
{
   ArrayResize(g_dk, g_dn + 1); ArrayResize(g_dv, g_dn + 1);
   ArrayResize(g_dc, g_dn + 1); ArrayResize(g_dt, g_dn + 1);
   g_dk[g_dn] = k; g_dv[g_dn] = v; g_dc[g_dn] = c; g_dt[g_dn] = type;
   g_dn++;
}

void Lbl(string n, int x, int y, string txt, color c, int sz)
{
   if(ObjectFind(0, n) < 0)
   {
      ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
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

string TrendStr(int t) { return t == 1 ? "BULLISH " + SYM_UP : (t == -1 ? "BEARISH " + SYM_DN : "RANGING -"); }
color  TrendClr(int t) { return t == 1 ? InpBullColor : (t == -1 ? InpBearColor : clrSilver); }

string StatStr(int s, int f, color &c)
{
   int tot = s + f;
   if(tot == 0) { c = clrSilver; return "no data"; }
   double p = 100.0 * s / tot;
   c = (p >= 60) ? InpBullColor : (p < 40 ? InpBearColor : clrKhaki);
   return StringFormat("%3d%s %3d%s  %5.1f%%", s, SYM_OK, f, SYM_X, p);
}

string ScoreBar(int s)
{
   string r = "";
   for(int i = 0; i < MAX_SCORE; i++) r += (i < s) ? SYM_SQF : SYM_SQE;
   return r + "  " + IntegerToString(s) + "/" + IntegerToString(MAX_SCORE);
}

string LastEvent(bool internal, color &c)
{
   for(int i = ArraySize(g_ev) - 1; i >= 0; i--)
   {
      if(g_ev[i].kind > 1 || g_ev[i].internal != internal) continue;
      c = (g_ev[i].result == -1) ? InpFailColor : TrendClr(g_ev[i].dir);
      return (g_ev[i].dir == 1 ? "Bull " : "Bear ") + (g_ev[i].kind == 1 ? "CHoCH" : "BOS") +
             "  " + IntegerToString(g_total - 2 - g_ev[i].brk) + " bars ago  " + Mark(g_ev[i].result);
   }
   c = clrSilver;
   return "none";
}

string NearestPOI(int dir, double px, color &c)
{
   int bi = -1; double bd = DBL_MAX;
   int n = ArraySize(g_z);
   for(int i = 0; i < n; i++)
   {
      if(g_z[i].state == 3) continue;
      int ed = (g_z[i].state == 2) ? -g_z[i].dir : g_z[i].dir;
      if(ed != dir) continue;
      double d;
      if(dir == 1) { if(g_z[i].bottom > px) continue; d = MathMax(0.0, px - g_z[i].top); }
      else         { if(g_z[i].top < px)    continue; d = MathMax(0.0, g_z[i].bottom - px); }
      if(d < bd) { bd = d; bi = i; }
   }
   c = TrendClr(dir);
   if(bi < 0) { c = clrSilver; return "none"; }
   string nm;
   if(g_z[bi].kind == 0) nm = (g_z[bi].state == 2) ? "BRKR" : "OB";
   else                  nm = (g_z[bi].state == 2) ? "IFVG" : "FVG";
   string inside = (bd == 0) ? " INSIDE" : " " + IntegerToString((int)(bd / _Point)) + "p";
   return nm + " " + DoubleToString(g_z[bi].bottom, _Digits) + "-" + DoubleToString(g_z[bi].top, _Digits) + inside;
}

string NearestLiq(int dir, double px)
{
   double best = (dir == 1) ? DBL_MAX : -DBL_MAX;
   string src = "";
   int n = ArraySize(g_lq);
   for(int i = 0; i < n; i++)
   {
      if(g_lq[i].swept || g_lq[i].dir != dir) continue;
      double p = g_lq[i].price;
      if(dir == 1 && p > px && p < best)  { best = p; src = "EQH"; }
      if(dir == -1 && p < px && p > best) { best = p; src = "EQL"; }
   }
   if(dir == 1 && g_sw.hasH && !g_sw.hBroken && g_sw.hPrice > px && g_sw.hPrice < best) { best = g_sw.hPrice; src = "Swing H"; }
   if(dir == -1 && g_sw.hasL && !g_sw.lBroken && g_sw.lPrice < px && g_sw.lPrice > best) { best = g_sw.lPrice; src = "Swing L"; }
   if(dir == 1 && g_in.hasH && !g_in.hBroken && g_in.hPrice > px && g_in.hPrice < best) { best = g_in.hPrice; src = "Int H"; }
   if(dir == -1 && g_in.hasL && !g_in.lBroken && g_in.lPrice < px && g_in.lPrice > best) { best = g_in.lPrice; src = "Int L"; }
   if(src == "") return "none";
   return DoubleToString(best, _Digits) + " (" + src + ")  " + IntegerToString((int)(MathAbs(best - px) / _Point)) + "p";
}

string PrevHL(ENUM_TIMEFRAMES tf)
{
   double h = iHigh(_Symbol, tf, 1), l = iLow(_Symbol, tf, 1);
   double ch = iHigh(_Symbol, tf, 0), cl = iLow(_Symbol, tf, 0);
   if(h <= 0) return "loading...";
   return DoubleToString(h, _Digits) + (ch > h ? "*" : "") + " / " + DoubleToString(l, _Digits) + (cl < l ? "*" : "");
}

void DrawDashboard(double px)
{
   if(!InpDashboard || g_total < 3) return;
   g_dn = 0;
   color accent = clrGold, txt = C'200,205,215', cc;
   string v;

   AddRow("SMC / ICT  STRUCTURE PRO", "", accent, 1);
   AddRow("Symbol", _Symbol + "  " + TFName((ENUM_TIMEFRAMES)_Period) + "  " + DoubleToString(px, _Digits), txt, 0);

   AddRow("MARKET STRUCTURE", "", accent, 2);
   AddRow("Swing Trend",    TrendStr(g_sw.trend), TrendClr(g_sw.trend), 0);
   AddRow("Internal Trend", TrendStr(g_in.trend), TrendClr(g_in.trend), 0);
   v = LastEvent(false, cc); AddRow("Last Swing",    v, cc, 0);
   v = LastEvent(true,  cc); AddRow("Last Internal", v, cc, 0);

   AddRow("MULTI-TIMEFRAME BIAS", "", accent, 2);
   int agree = 0, valid = 0;
   for(int k = 0; k < 3; k++)
   {
      string nm = TFName(HTFtf(k));
      if(!g_htfValid[k])     { AddRow(nm, "n/a (not higher TF)", clrSilver, 0); continue; }
      if(!g_htfOk[k])        { AddRow(nm, "loading...", clrSilver, 0); continue; }
      int t = HTFNow(k); valid++;
      if(t == g_sw.trend && t != 0) agree++;
      AddRow(nm, TrendStr(t), TrendClr(t), 0);
   }
   if(valid > 0 && agree == valid) AddRow("Alignment", "FULLY ALIGNED " + (g_sw.trend == 1 ? SYM_UP : SYM_DN), TrendClr(g_sw.trend), 0);
   else AddRow("Alignment", IntegerToString(agree) + "/" + IntegerToString(valid) + " HTF agree with swing", clrKhaki, 0);

   AddRow("PRICE LOCATION", "", accent, 2);
   double top = g_sw.trailTop, bot = g_sw.trailBot, R = top - bot;
   if(g_sw.hasH && g_sw.hasL && R > 0)
   {
      double pct = 100.0 * (px - bot) / R;
      AddRow("Dealing Range", DoubleToString(bot, _Digits) + " - " + DoubleToString(top, _Digits), txt, 0);
      string z = (pct > 55) ? "PREMIUM" : (pct < 45 ? "DISCOUNT" : "EQUILIBRIUM");
      color zc = (pct > 55) ? InpBearColor : (pct < 45 ? InpBullColor : clrSilver);
      AddRow("Zone", z + "  " + DoubleToString(pct, 1) + "%", zc, 0);
      string o = "outside";
      color oc = clrSilver;
      if(px <= top - 0.62 * R && px >= top - 0.79 * R) { o = "IN BUY OTE (0.62-0.79)"; oc = InpBullColor; }
      if(px >= bot + 0.62 * R && px <= bot + 0.79 * R) { o = "IN SELL OTE (0.62-0.79)"; oc = InpBearColor; }
      AddRow("OTE", o, oc, 0);
   }
   else
   {
      AddRow("Dealing Range", "building...", clrSilver, 0);
      AddRow("Zone", "-", clrSilver, 0);
      AddRow("OTE", "-", clrSilver, 0);
   }
   v = NearestPOI(1, px, cc);  AddRow("Bull POI", v, cc, 0);
   v = NearestPOI(-1, px, cc); AddRow("Bear POI", v, cc, 0);
   AddRow("BSL above", NearestLiq(1, px), InpLiqColor, 0);
   AddRow("SSL below", NearestLiq(-1, px), InpLiqColor, 0);
   AddRow("PDH/PDL *=taken", PrevHL(PERIOD_D1), txt, 0);
   AddRow("PWH/PWL *=taken", PrevHL(PERIOD_W1), txt, 0);
   int kz = KZIndex(TimeCurrent());
   if(PeriodSeconds() > 3600) AddRow("Kill Zone", "use M1-H1 chart", clrSilver, 0);
   else if(kz >= 0) AddRow("Kill Zone", SYM_DOT + " " + KZName(kz) + " ACTIVE", InpBullColor, 0);
   else AddRow("Kill Zone", "out of kill zone", clrSilver, 0);

   AddRow("PATTERN STATS  (success / failed)", "", accent, 2);
   v = StatStr(st_bosS, st_bosF, cc); AddRow("BOS",             v, cc, 0);
   v = StatStr(st_chS,  st_chF,  cc); AddRow("CHoCH",           v, cc, 0);
   v = StatStr(st_swS,  st_swF,  cc); AddRow("Liquidity Sweep", v, cc, 0);
   v = StatStr(st_obS,  st_obF,  cc); AddRow("Order Block",     v, cc, 0);
   v = StatStr(st_fvS,  st_fvF,  cc); AddRow("FVG",             v, cc, 0);
   v = StatStr(st_sgS,  st_sgF,  cc); AddRow("Signals 1:" + DoubleToString(InpRR, 1), v, cc, 0);

   AddRow("CURRENT SETUP", "", accent, 2);
   AddRow("Buy Score",  ScoreBar(g_buyScore),  g_buyScore  >= InpMinScore ? InpBullColor : txt, 0);
   AddRow("Sell Score", ScoreBar(g_sellScore), g_sellScore >= InpMinScore ? InpBearColor : txt, 0);
   int h1 = HTFNow(0);
   string bias; color bc;
   if(g_sw.trend == 1 && (h1 == 1 || !g_htfValid[0]))       { bias = "LOOK FOR BUYS @ discount POI"; bc = InpBullColor; }
   else if(g_sw.trend == -1 && (h1 == -1 || !g_htfValid[0])) { bias = "LOOK FOR SELLS @ premium POI"; bc = InpBearColor; }
   else                                                       { bias = "WAIT - bias conflict"; bc = clrKhaki; }
   AddRow("Bias", bias, bc, 0);
   int ns = ArraySize(g_sg);
   if(ns > 0)
   {
      SSig s = g_sg[ns - 1];
      string st = (s.result == 1) ? "TP HIT " + SYM_OK : (s.result == -1 ? "SL HIT " + SYM_X : "RUNNING");
      AddRow("Last Signal", (s.dir == 1 ? "BUY " : "SELL ") + IntegerToString(s.score) + "/" + IntegerToString(MAX_SCORE) +
             "  " + IntegerToString(g_total - 2 - s.bar) + " bars  " + st, s.dir == 1 ? InpBullColor : InpBearColor, 0);
   }
   else AddRow("Last Signal", "none", clrSilver, 0);

   // --- render
   int rh = InpFontSize + 8, W = 360, x = InpDashX, y = InpDashY;
   string bg = PFX + "D_bg";
   if(ObjectFind(0, bg) < 0)
   {
      ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, bg, OBJPROP_BACK, false);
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
      if(g_dt[i] == 1)      { Lbl(kn, x + 10, yy, g_dk[i], g_dc[i], InpFontSize + 2); Lbl(vn, x + 10, yy, " ", txt, InpFontSize); }
      else if(g_dt[i] == 2) { Lbl(kn, x + 8, yy + 2, "-- " + g_dk[i] + " --", g_dc[i], InpFontSize); Lbl(vn, x + 10, yy, " ", txt, InpFontSize); }
      else                  { Lbl(kn, x + 10, yy, g_dk[i], C'140,150,170', InpFontSize); Lbl(vn, x + 125, yy, g_dv[i], g_dc[i], InpFontSize); }
   }
}

//==================================================================
// REBUILD (on every new bar)
//==================================================================
void ResetState(SState &s)
{
   ZeroMemory(s);
   s.hBar = -1; s.lBar = -1;
   s.trailTop = -DBL_MAX; s.trailBot = DBL_MAX;
   s.trailTopBar = -1; s.trailBotBar = -1;
}

void Rebuild()
{
   ObjectsDeleteAll(0, PFX);
   g_obj = 0;
   int last  = g_total - 2;                       // last CLOSED bar
   int start = IMax(IMax(InpSwingLen, InpInternalLen) * 2 + 3, g_total - InpLookback);
   g_start = start;
   ComputeATR(start);

   // higher timeframes
   bool allOk = true;
   for(int k = 0; k < 3; k++)
   {
      ENUM_TIMEFRAMES tf = HTFtf(k);
      g_htfValid[k] = (PeriodSeconds(tf) > PeriodSeconds());
      g_htfOk[k] = false;
      if(!g_htfValid[k]) continue;
      if(k == 0) g_htfOk[k] = ComputeHTF(tf, g_ht0, g_hr0);
      if(k == 1) g_htfOk[k] = ComputeHTF(tf, g_ht1, g_hr1);
      if(k == 2) g_htfOk[k] = ComputeHTF(tf, g_ht2, g_hr2);
      if(!g_htfOk[k]) allOk = false;
   }
   g_needRebuild = !allOk;

   ArrayResize(g_ev, 0); ArrayResize(g_z, 0); ArrayResize(g_lq, 0);
   ArrayResize(g_lb, 0); ArrayResize(g_sg, 0);
   ResetState(g_sw); ResetState(g_in);
   g_lastSweepBull = -100000; g_lastSweepBear = -100000; g_lastSig = -100000;
   ArrayInitialize(BuyBuf, EMPTY_VALUE);
   ArrayInitialize(SellBuf, EMPTY_VALUE);
   ArrayInitialize(TrendBuf, 0.0);

   for(int b = start; b <= last; b++)
   {
      UpdateEvents(b);
      UpdateZones(b);
      UpdateLiq(b);
      UpdateSignals(b);
      ProcessStructure(g_in, b, InpInternalLen, true);
      ProcessStructure(g_sw, b, InpSwingLen, false);
      DetectFVG(b);
      if(InpSignals) CheckSignals(b);
      TrendBuf[b] = g_sw.trend;
   }

   double lv; bool poi;
   g_buyScore  = Score(last, 1, lv, poi);
   g_sellScore = Score(last, -1, lv, poi);
   ComputeStats();

   DrawKillZones(start);
   DrawFib();
   DrawZones(start);
   DrawLiquidity(start);
   DrawStructure(start);
   if(InpShowPDHL)
   {
      DrawHL(PERIOD_D1, "PDH", "PDL", STYLE_DASH);
      DrawHL(PERIOD_W1, "PWH", "PWL", STYLE_DASHDOTDOT);
   }
   if(InpSignals) DrawSignals(start);
}

void DoAlerts()
{
   int lc = g_total - 2;
   string pre = _Symbol + " " + TFName((ENUM_TIMEFRAMES)_Period) + " SMC: ";
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].internal) continue;
      if(g_ev[i].brk == lc)
      {
         if(g_ev[i].kind <= 1 && InpAlertStruct)
            Notify(pre + (g_ev[i].dir == 1 ? "Bullish " : "Bearish ") + (g_ev[i].kind == 1 ? "CHoCH" : "BOS") + " @ " + DoubleToString(g_ev[i].level, _Digits));
         if(g_ev[i].kind == 2 && InpAlertSweeps)
            Notify(pre + (g_ev[i].dir == 1 ? "Sell-side" : "Buy-side") + " liquidity sweep @ " + DoubleToString(g_ev[i].level, _Digits));
      }
      if(g_ev[i].kind <= 1 && g_ev[i].result == -1 && g_ev[i].rbar == lc && InpAlertStruct)
         Notify(pre + "FAILED " + (g_ev[i].kind == 1 ? "CHoCH" : "BOS") + " (trap) @ " + DoubleToString(g_ev[i].level, _Digits));
   }
   n = ArraySize(g_sg);
   if(n > 0 && g_sg[n - 1].bar == lc && InpAlertSignals)
      Notify(pre + (g_sg[n - 1].dir == 1 ? "BUY" : "SELL") + " signal score " + IntegerToString(g_sg[n - 1].score) + "/" + IntegerToString(MAX_SCORE) +
             "  entry " + DoubleToString(g_sg[n - 1].entry, _Digits) + "  SL " + DoubleToString(g_sg[n - 1].sl, _Digits) +
             "  TP " + DoubleToString(g_sg[n - 1].tp, _Digits));
}

//==================================================================
// STANDARD HANDLERS
//==================================================================
int OnInit()
{
   if(InpSwingLen < 2 || InpInternalLen < 1 || InpInternalLen >= InpSwingLen)
   {
      Print("SMC Pro: internal length must be >= 1 and smaller than swing length");
      return(INIT_PARAMETERS_INCORRECT);
   }
   SetIndexBuffer(0, BuyBuf,   INDICATOR_DATA);
   SetIndexBuffer(1, SellBuf,  INDICATOR_DATA);
   SetIndexBuffer(2, TrendBuf, INDICATOR_DATA);
   PlotIndexSetInteger(0, PLOT_ARROW, 233);
   PlotIndexSetInteger(1, PLOT_ARROW, 234);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   SYM_UP  = ShortToString(0x25B2);
   SYM_DN  = ShortToString(0x25BC);
   SYM_OK  = ShortToString(0x221A);
   SYM_X   = ShortToString(0x00D7);
   SYM_SQF = ShortToString(0x25A0);
   SYM_SQE = ShortToString(0x25A1);
   SYM_DOT = ShortToString(0x25CF);

   IndicatorSetString(INDICATOR_SHORTNAME, "SMC ICT Structure Pro");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   g_lastBarTime = 0;
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   ObjectsDeleteAll(0, PFX);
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
   if(rates_total < InpSwingLen * 2 + 30) return(0);

   bool newBar = (time[rates_total - 1] != g_lastBarTime) || prev_calculated == 0;
   bool retry  = (g_needRebuild && g_retries < 30);

   if(newBar || retry)
   {
      bool first = (g_lastBarTime == 0) || prev_calculated == 0;
      if(retry && !newBar) g_retries++; else g_retries = 0;
      g_lastBarTime = time[rates_total - 1];
      g_total = rates_total;
      ArrayCopy(g_o, open);
      ArrayCopy(g_h, high);
      ArrayCopy(g_l, low);
      ArrayCopy(g_c, close);
      ArrayCopy(g_t, time);
      Rebuild();
      if(!first && newBar) DoAlerts();
   }
   DrawDashboard(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+

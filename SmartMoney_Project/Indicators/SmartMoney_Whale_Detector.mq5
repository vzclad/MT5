//+------------------------------------------------------------------+
//|                                     SmartMoney_Whale_Detector.mq5 |
//|   Find big players (whales / institutions) from price + volume   |
//|   and from external positioning data.                            |
//|                                                                  |
//|   ON THE CHART (works on every broker, no server):               |
//|   - Whale bubbles: bars with climax relative volume              |
//|   - VSA: Selling/Buying Climax, Absorption (stopping volume),     |
//|          No Supply / No Demand                                   |
//|   - Wyckoff: Spring / Upthrust (false break + volume),           |
//|          trading-range box with Accumulation/Distribution guess  |
//|   - Estimated delta + CVD divergence at swing points             |
//|   - Session VWAP with 1 / 2 SD bands                             |
//|   - Anchored VWAP: auto (last swing low / high) + manual         |
//|          (press SET ANCHOR, then click a candle)                 |
//|   - Naked POCs of previous days                                  |
//|   - OBV / A-D / Chaikin Money Flow / Smart Money Index (panel)   |
//|   EXTERNAL (via SmartMoney_Data_Feeder EA, optional):            |
//|   - COT report (non-commercial = large speculators) + COT index  |
//|   - Myfxbook retail sentiment + average retail entry prices      |
//|   - OANDA position book (from OANDA_OrderBook_Feeder)            |
//|   Every pattern is tracked as SUCCESS / FAILED with statistics.  |
//|   Whale Score (-100..+100) combines everything.                  |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "1.00"
#property description "Smart Money / Whale Detector - VSA, Wyckoff, CVD divergence, VWAP/AVWAP, naked POC, COT, retail sentiment"
#property indicator_chart_window
#property indicator_buffers 11
#property indicator_plots   11

#property indicator_label1  "Bullish smart-money signal"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrLime
#property indicator_width1  2
#property indicator_label2  "Bearish smart-money signal"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  2
#property indicator_label3  "Session VWAP"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrGold
#property indicator_width3  2
#property indicator_label4  "VWAP +1SD"
#property indicator_type4   DRAW_LINE
#property indicator_color4  clrDarkGoldenrod
#property indicator_style4  STYLE_DOT
#property indicator_label5  "VWAP -1SD"
#property indicator_type5   DRAW_LINE
#property indicator_color5  clrDarkGoldenrod
#property indicator_style5  STYLE_DOT
#property indicator_label6  "VWAP +2SD"
#property indicator_type6   DRAW_LINE
#property indicator_color6  clrSienna
#property indicator_style6  STYLE_DOT
#property indicator_label7  "VWAP -2SD"
#property indicator_type7   DRAW_LINE
#property indicator_color7  clrSienna
#property indicator_style7  STYLE_DOT
#property indicator_label8  "AVWAP from swing low"
#property indicator_type8   DRAW_LINE
#property indicator_color8  C'38,166,154'
#property indicator_style8  STYLE_DASH
#property indicator_label9  "AVWAP from swing high"
#property indicator_type9   DRAW_LINE
#property indicator_color9  C'239,83,80'
#property indicator_style9  STYLE_DASH
#property indicator_label10 "AVWAP manual"
#property indicator_type10  DRAW_LINE
#property indicator_color10 clrAqua
#property indicator_width10 2
#property indicator_label11 "CVD (estimated)"
#property indicator_type11  DRAW_NONE

//==================================================================
// INPUTS
//==================================================================
input group "=== General ==="
input int    InpBars          = 1500;  // Bars analysed
input int    InpDrawBars      = 300;   // Draw labels / bubbles on last N bars

input group "=== Volume / VSA ==="
input int    InpVolLen        = 20;    // Average volume / range length
input double InpClimaxVol     = 2.5;   // Climax / whale: volume >= x average
input double InpHighVol       = 1.6;   // High volume >= x average
input double InpLowVol        = 0.6;   // Low volume <= x average
input double InpWideSpread    = 1.3;   // Wide range >= x average range
input double InpNarrowSpread  = 0.7;   // Narrow range <= x average range

input group "=== Wyckoff ==="
input int    InpRangeLen      = 30;    // Trading range lookback (bars)
input double InpRangeATR      = 8.0;   // Max range height x ATR to count as a range
input double InpSpringVol     = 1.0;   // Spring / upthrust volume >= x average

input group "=== Success / Failure ==="
input double InpFollowATR     = 1.5;   // Success = move of x ATR in signal direction
input int    InpEvalBars      = 20;    // Bars to resolve (then neutral)

input group "=== CVD Divergence / AVWAP ==="
input int    InpDivPivot      = 5;     // Pivot length for divergence
input int    InpAVWAPPivot    = 20;    // Pivot length for auto anchored VWAP

input group "=== Naked POC / SMI ==="
input int    InpNPOCDays      = 10;    // Days for naked POCs
input int    InpSMIDays       = 60;    // Days for Smart Money Index

input group "=== External data (from feeder EAs) ==="
input string InpCOTCode       = "";    // CFTC market code (empty = auto: gold 088691, EUR 099741 ...)
input string InpMyfxSymbol    = "";    // Myfxbook symbol (empty = auto, e.g. XAUUSD)
input string InpOandaInst     = "";    // OANDA instrument (empty = auto, e.g. XAU_USD)

input group "=== Panel ==="
input int    InpBtnX          = 10;    // Buttons X
input int    InpBtnY          = 20;    // Buttons Y
input int    InpFontSize      = 8;     // Panel font size
input bool   InpPanelRight    = true;  // Panel on the right side of the chart
input int    InpPanelY        = 20;    // Panel Y (when on the right)
input int    InpPanelW        = 300;   // Panel + buttons width (right side)
input int    InpBtnCols       = 3;     // Button columns above the panel (right side)

input group "=== Alerts ==="
input bool   InpAlertPopup    = true;  // Popup
input bool   InpAlertPush     = false; // Push notification
input bool   InpAlertWyckoff  = true;  // Spring / Upthrust
input bool   InpAlertClimax   = true;  // Climax / whale bar
input bool   InpAlertDiv      = false; // CVD divergence

input group "=== Colors ==="
input color  InpBullColor     = C'38,166,154';
input color  InpBearColor     = C'239,83,80';
input color  InpNeutral       = clrSilver;
input color  InpPOCColor      = clrGold;

//==================================================================
// CONSTANTS / TYPES / GLOBALS
//==================================================================
#define PFX     "SMWD_"
#define NB      13
#define T_BUB   0
#define T_VSA   1
#define T_WYK   2
#define T_TR    3
#define T_VWAP  4
#define T_BAND  5
#define T_AVA   6
#define T_AVM   7
#define T_SET   8
#define T_DIV   9
#define T_NPOC  10
#define T_RET   11
#define T_PANEL 12
#define NK      10

string g_btnTxt[NB] = {"WHALE BUBBLES","VSA","WYCKOFF","RANGE BOX","VWAP","VWAP BANDS","AVWAP AUTO",
                       "AVWAP MANUAL","SET ANCHOR","CVD DIV","NAKED POC","RETAIL AVG","PANEL"};
string g_kName[NK]  = {"Spring","Upthrust","Selling Climax","Buying Climax","Absorption+","Absorption-",
                       "No Supply","No Demand","CVD Bull Div","CVD Bear Div"};
string g_kShort[NK] = {"SPRING","UPTHRUST","SC","BC","ABS+","ABS-","NS","ND","DIV+","DIV-"};
double g_kW[NK]     = {3, -3, 2, -2, 1.5, -1.5, 1, -1, 2, -2};
string g_btnTip[NB] = {
 "Whale bubbles: candles with 2.5x+ average volume. Bubble size = volume, green = buyers closed it high, red = sellers.",
 "Volume Spread Analysis: SC/BC climax, ABS absorption (big volume, small range = big passive order), NS/ND no supply / no demand.",
 "Wyckoff spring (false break below a range on volume) and upthrust (false break above).",
 "Current Wyckoff trading range with an accumulation / distribution guess.",
 "Session VWAP: the volume-weighted average price institutions benchmark their fills against.",
 "VWAP +/-1 and 2 standard deviation bands: stretched vs fair price.",
 "Anchored VWAP from the last major swing low and swing high: average entry of everyone since that turn.",
 "Your own anchored VWAP (press SET ANCHOR, then click a candle).",
 "Press, then click a candle to anchor the manual VWAP there.",
 "Estimated delta (CVD) divergence: price makes a new extreme but buying/selling pressure does not.",
 "Naked POCs: previous days' most traded prices that price has not revisited - magnets.",
 "Retail average long / short entry prices from Myfxbook (needs the SmartMoney_Data_Feeder EA).",
 "Show / hide the Whale panel (score, money flow, COT, retail, statistics)."};

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }
bool Hub_Visible(int m) { return true; }
#endif


struct SEv { int kind; int bar; int dir; double level; double entry; double atr; int result; int rbar; int pbar; double pprice; };
struct SBub { int bar; double rv; int sgn; };
struct SNP  { datetime t0; double poc; };

double BufBull[], BufBear[], BufVW[], BufU1[], BufD1[], BufU2[], BufD2[], BufAL[], BufAH[], BufAM[], BufCVD[];

double   g_o[], g_h[], g_l[], g_c[], g_atr[], g_avgV[], g_avgR[], g_cvd[], g_obv[], g_ad[];
long     g_v[];
datetime g_t[];
int      g_total = 0, g_start = 0;
datetime g_lastBar = 0;

SEv      g_ev[];
SBub     g_bub[];
SNP      g_np[];
int      g_divA[], g_divB[], g_divD[];   // divergence line endpoints

bool     g_on[NB];
bool     g_armed = false;
ulong    g_armTick = 0;
datetime g_manAnchor = 0;
int      g_alBar = -1, g_ahBar = -1;
int      g_obj = 0, g_prevRows = 0;

// readings
double   g_cmf = 0, g_score = 0;
int      g_obvDiv = 0, g_adDiv = 0;
double   g_smi = 0, g_smiChg = 0, g_pxChg10 = 0;
bool     g_smiOk = false;
int      g_trHas = 0; double g_trH = 0, g_trL = 0; int g_trB = 0; string g_trPhase = "";
// external
bool     g_cotOk = false; double g_cotNet = 0, g_cotChg = 0, g_cotIdx = 0; string g_cotDate = ""; bool g_cotInv = false; string g_cotCode = "";
bool     g_mfOk = false;  double g_mfLong = 0, g_mfShort = 0, g_mfAvgL = 0, g_mfAvgS = 0; datetime g_mfTime = 0;
double   g_mfPosL = 0, g_mfPosS = 0, g_mfVolL = 0, g_mfVolS = 0;
bool     g_pbOk = false;  double g_pbLong = 0, g_pbShort = 0, g_pbLongAbove = 0, g_pbShortBelow = 0; datetime g_pbTime = 0;

int      st_s[NK], st_f[NK];
string   SYM_OK, SYM_X, SYM_DOT, SYM_UP, SYM_DN;

string g_dk[]; string g_dv[]; color g_dc[]; int g_dt[]; int g_dn = 0;

// suite method 6 = WHALE (the panel button is common)
bool On(int t)        { return g_on[t] && (t == T_PANEL || Hub_Visible(6)); }
bool BtnShown(int i)  { int a = Hub_Active(); return a < 0 || a == 6; }

//==================================================================
// HELPERS
//==================================================================
int    IMax(int a, int b) { return a > b ? a : b; }
int    IMin(int a, int b) { return a < b ? a : b; }
string Px(double p)       { return DoubleToString(p, _Digits); }
datetime FT(int bars)     { return g_t[g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string NewName()          { g_obj++; return PFX + "o" + IntegerToString(g_obj); }

color Blend(color c, double a)
{
   int bg = (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int ci = (int)c;
   int r  = (int)((bg & 0xFF)         + (((ci & 0xFF)         - (bg & 0xFF))         * a));
   int g  = (int)(((bg >> 8) & 0xFF)  + ((((ci >> 8) & 0xFF)  - ((bg >> 8) & 0xFF))  * a));
   int b  = (int)(((bg >> 16) & 0xFF) + ((((ci >> 16) & 0xFF) - ((bg >> 16) & 0xFF)) * a));
   return (color)(r | (g << 8) | (b << 16));
}

void TL(datetime t1, double p1, datetime t2, double p2, color c, ENUM_LINE_STYLE st, int w)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void Box(datetime t1, double p1, datetime t2, double p2, color c, bool fill)
{
   string n = NewName();
   if(!ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, fill);
   ObjectSetInteger(0, n, OBJPROP_STYLE, STYLE_DOT);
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

void Notify(string m)
{
   if(!Hub_Visible(6)) return;   // suite: silent while hidden
   if(InpAlertPopup) Alert(m);
   if(InpAlertPush)  SendNotification(m);
}

string Letters6()
{
   string s = _Symbol;
   StringToUpper(s);
   if(StringFind(s, "GOLD") == 0)   return "XAUUSD";
   if(StringFind(s, "SILVER") == 0) return "XAGUSD";
   string r = "";
   for(int i = 0; i < StringLen(s) && StringLen(r) < 6; i++)
   {
      ushort ch = StringGetCharacter(s, i);
      if(ch >= 'A' && ch <= 'Z') r += ShortToString(ch);
   }
   return r;
}

string MyfxName()  { return StringLen(InpMyfxSymbol) > 0 ? InpMyfxSymbol : Letters6(); }
string OandaInst()
{
   if(StringLen(InpOandaInst) > 0) return InpOandaInst;
   string s = Letters6();
   return (StringLen(s) == 6) ? StringSubstr(s, 0, 3) + "_" + StringSubstr(s, 3, 3) : s;
}

// COT market code for this symbol; inverse = USD is the base currency (USDJPY, USDCAD, USDCHF)
string COTCode(bool &inverse)
{
   inverse = false;
   if(StringLen(InpCOTCode) > 0) return InpCOTCode;
   string s = Letters6();
   string base = StringSubstr(s, 0, 3), quote = StringSubstr(s, 3, 3);
   string cur[9]  = {"XAU","XAG","EUR","GBP","JPY","AUD","CAD","CHF","NZD"};
   string code[9] = {"088691","084691","099741","096742","097741","232741","090741","092741","112741"};
   for(int i = 0; i < 9; i++) if(base == cur[i]) return code[i];
   if(base == "USD") for(int i = 0; i < 9; i++) if(quote == cur[i]) { inverse = true; return code[i]; }
   return "";
}

//==================================================================
// EVENTS (success / failure tracking)
//==================================================================
void AddEv(int kind, int bar, int dir, double level)
{
   int n = ArraySize(g_ev);
   if(n > 0 && g_ev[n - 1].bar == bar && g_ev[n - 1].kind == kind) return;
   ArrayResize(g_ev, n + 1, 512);
   g_ev[n].kind = kind; g_ev[n].bar = bar; g_ev[n].dir = dir; g_ev[n].level = level;
   g_ev[n].entry = g_c[bar]; g_ev[n].atr = g_atr[bar]; g_ev[n].result = 0; g_ev[n].rbar = -1;
   g_ev[n].pbar = -1; g_ev[n].pprice = 0;
   if(dir == 1)  BufBull[bar] = (kind == 0 || kind == 8) ? g_l[bar] - 0.3 * g_atr[bar] : BufBull[bar];
   if(dir == -1) BufBear[bar] = (kind == 1 || kind == 9) ? g_h[bar] + 0.3 * g_atr[bar] : BufBear[bar];
}

void UpdateEvents(int b)
{
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].result != 0 || g_ev[i].bar >= b) continue;
      int d = g_ev[i].dir;
      bool fail = (d == 1) ? (g_c[b] < g_ev[i].level) : (g_c[b] > g_ev[i].level);
      bool win  = (d == 1) ? (g_h[b] >= g_ev[i].entry + InpFollowATR * g_ev[i].atr)
                           : (g_l[b] <= g_ev[i].entry - InpFollowATR * g_ev[i].atr);
      if(fail)                                  { g_ev[i].result = -1; g_ev[i].rbar = b; }
      else if(win)                              { g_ev[i].result = 1;  g_ev[i].rbar = b; }
      else if(b - g_ev[i].bar >= InpEvalBars)   { g_ev[i].result = 2;  g_ev[i].rbar = b; }
   }
}

//==================================================================
// CLASSIFICATION (one closed bar)
//==================================================================
void Classify(int i)
{
   if(g_avgV[i] <= 0 || g_avgR[i] <= 0) return;
   double rv  = (double)g_v[i] / g_avgV[i];
   double rng = g_h[i] - g_l[i];
   double sp  = rng / g_avgR[i];
   double clv = (rng > 0) ? (g_c[i] - g_l[i]) / rng : 0.5;
   double hi10 = -DBL_MAX, lo10 = DBL_MAX;
   for(int k = IMax(0, i - 10); k < i; k++) { hi10 = MathMax(hi10, g_h[k]); lo10 = MathMin(lo10, g_l[k]); }
   bool hiCtx = g_h[i] >= hi10, loCtx = g_l[i] <= lo10;

   // whale bubble
   if(rv >= InpClimaxVol)
   {
      int n = ArraySize(g_bub);
      ArrayResize(g_bub, n + 1, 256);
      g_bub[n].bar = i; g_bub[n].rv = rv; g_bub[n].sgn = (clv >= 0.5) ? 1 : -1;
   }

   // Wyckoff spring / upthrust (false break of a trading range with volume)
   double sup = DBL_MAX, res = -DBL_MAX;
   for(int k = IMax(0, i - InpRangeLen); k < i; k++) { sup = MathMin(sup, g_l[k]); res = MathMax(res, g_h[k]); }
   bool rangeOK = (res - sup) <= InpRangeATR * g_atr[i];
   if(rangeOK && rv >= InpSpringVol)
   {
      if(g_l[i] < sup && g_c[i] > sup) AddEv(0, i, 1, g_l[i]);
      if(g_h[i] > res && g_c[i] < res) AddEv(1, i, -1, g_h[i]);
   }

   // VSA
   if(rv >= InpClimaxVol && sp >= InpWideSpread)
   {
      if(loCtx) AddEv(2, i, 1, g_l[i]);        // selling climax at lows
      else if(hiCtx) AddEv(3, i, -1, g_h[i]);  // buying climax at highs
   }
   else if(rv >= InpHighVol && sp <= InpNarrowSpread)
   {
      int d = 0;
      if(loCtx) d = 1; else if(hiCtx) d = -1;
      else if(clv > 0.65) d = 1; else if(clv < 0.35) d = -1;
      if(d == 1)  AddEv(4, i, 1, g_l[i]);
      if(d == -1) AddEv(5, i, -1, g_h[i]);
   }
   else if(rv <= InpLowVol && sp <= InpNarrowSpread && i >= 21)
   {
      bool trendUp = g_c[i] > g_c[i - 20], trendDn = g_c[i] < g_c[i - 20];
      if(g_c[i] > g_c[i - 1] && trendUp) AddEv(7, i, -1, g_h[i]);  // no demand
      if(g_c[i] < g_c[i - 1] && trendDn) AddEv(6, i, 1, g_l[i]);   // no supply
   }
}

bool PivotAt(int p, int len, bool high)
{
   if(p - len < 0 || p + len >= g_total) return false;
   for(int k = 1; k <= len; k++)
   {
      if(high) { if(g_h[p - k] >= g_h[p] || g_h[p + k] > g_h[p]) return false; }
      else     { if(g_l[p - k] <= g_l[p] || g_l[p + k] < g_l[p]) return false; }
   }
   return true;
}

//==================================================================
// VWAP / AVWAP
//==================================================================
long ResetKey(datetime t)
{
   MqlDateTime d;
   TimeToStruct(t, d);
   if(PeriodSeconds() >= PeriodSeconds(PERIOD_D1)) return (long)d.year * 100 + d.mon;   // monthly VWAP on D1+
   return (long)d.year * 1000 + d.day_of_year;                                          // daily VWAP
}

void ComputeVWAP(int from)
{
   double sv = 0, spv = 0, spv2 = 0;
   long key = -1;
   for(int i = from; i < g_total; i++)
   {
      long k = ResetKey(g_t[i]);
      bool newSess = (k != key);
      if(newSess) { key = k; sv = 0; spv = 0; spv2 = 0; }
      double tp = (g_h[i] + g_l[i] + g_c[i]) / 3.0;
      double w  = MathMax(1.0, (double)g_v[i]);
      sv += w; spv += w * tp; spv2 += w * tp * tp;
      double vw = spv / sv;
      double sd = MathSqrt(MathMax(0.0, spv2 / sv - vw * vw));
      BufVW[i] = vw; BufU1[i] = vw + sd; BufD1[i] = vw - sd; BufU2[i] = vw + 2 * sd; BufD2[i] = vw - 2 * sd;
      if(newSess && i > from)   // gap between sessions instead of a vertical jump
      { BufVW[i] = EMPTY_VALUE; BufU1[i] = EMPTY_VALUE; BufD1[i] = EMPTY_VALUE; BufU2[i] = EMPTY_VALUE; BufD2[i] = EMPTY_VALUE; }
   }
}

void AnchoredVWAP(int anchor, double &buf[])
{
   if(anchor < 0 || anchor >= g_total) return;
   double sv = 0, spv = 0;
   for(int i = anchor; i < g_total; i++)
   {
      double tp = (g_h[i] + g_l[i] + g_c[i]) / 3.0;
      double w  = MathMax(1.0, (double)g_v[i]);
      sv += w; spv += w * tp;
      buf[i] = spv / sv;
   }
}

int BarOfTime(datetime t)
{
   if(t <= 0 || g_total == 0 || t < g_t[0]) return -1;
   int lo = 0, hi = g_total - 1;
   while(lo < hi)
   {
      int mid = (lo + hi) / 2;
      if(g_t[mid] < t) lo = mid + 1; else hi = mid;
   }
   return lo;
}

void ComputeManualAVWAP()
{
   ArrayInitialize(BufAM, EMPTY_VALUE);
   int a = BarOfTime(g_manAnchor);
   if(a >= 0) AnchoredVWAP(a, BufAM);
}

//==================================================================
// NAKED POC (previous days) / SMART MONEY INDEX
//==================================================================
void ComputeNPOC()
{
   ArrayResize(g_np, 0);
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_M5, 0, InpNPOCDays * 288 + 400, r);
   if(n < 300) return;
   long today = (long)r[n - 1].time / 86400;
   int i = 0;
   while(i < n)
   {
      long day = (long)r[i].time / 86400;
      int j = i;
      double hi = -DBL_MAX, lo = DBL_MAX;
      while(j < n && (long)r[j].time / 86400 == day) { hi = MathMax(hi, r[j].high); lo = MathMin(lo, r[j].low); j++; }
      if(day != today && hi > lo && j - i > 20)
      {
         int bins = 80;
         double bw = (hi - lo) / bins;
         double vol[];
         ArrayResize(vol, bins);
         ArrayInitialize(vol, 0);
         for(int k = i; k < j; k++)
         {
            int b1 = (int)((r[k].low - lo) / bw), b2 = (int)((r[k].high - lo) / bw);
            b1 = IMax(0, IMin(bins - 1, b1)); b2 = IMax(0, IMin(bins - 1, b2));
            double per = (double)r[k].tick_volume / (b2 - b1 + 1);
            for(int b = b1; b <= b2; b++) vol[b] += per;
         }
         int pb = ArrayMaximum(vol);
         double poc = lo + (pb + 0.5) * bw;
         bool touched = false;
         for(int k = j; k < n; k++) if(r[k].low <= poc && r[k].high >= poc) { touched = true; break; }
         if(!touched)
         {
            int m = ArraySize(g_np);
            ArrayResize(g_np, m + 1);
            g_np[m].t0 = r[i].time; g_np[m].poc = poc;
         }
      }
      i = j;
   }
}

void ComputeSMI()
{
   g_smiOk = false;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_H1, 0, InpSMIDays * 24 + 48, r);
   if(n < 100) return;
   long today = (long)r[n - 1].time / 86400;
   double smi = 0;
   double hist[]; double cls[];
   int i = 0;
   while(i < n)
   {
      long day = (long)r[i].time / 86400;
      int j = i;
      while(j < n && (long)r[j].time / 86400 == day) j++;
      if(day != today && j - i >= 4)
      {
         double first = r[i].close - r[i].open;
         double last  = r[j - 1].close - r[j - 1].open;
         smi += -first + last;
         int m = ArraySize(hist);
         ArrayResize(hist, m + 1); ArrayResize(cls, m + 1);
         hist[m] = smi; cls[m] = r[j - 1].close;
      }
      i = j;
   }
   int m = ArraySize(hist);
   if(m < 11) return;
   g_smi = hist[m - 1];
   g_smiChg = hist[m - 1] - hist[m - 11];
   g_pxChg10 = cls[m - 1] - cls[m - 11];
   g_smiOk = true;
}

//==================================================================
// EXTERNAL FILES
//==================================================================
void LoadCOT()
{
   g_cotOk = false;
   g_cotCode = COTCode(g_cotInv);
   if(g_cotCode == "") return;
   string fn = "OFLM\\COT_" + g_cotCode + ".csv";
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return;
   double net[];
   string firstDate = "";
   int n = 0;
   while(!FileIsEnding(h) && n < 160)
   {
      string d = FileReadString(h);
      double ncl = FileReadNumber(h), ncs = FileReadNumber(h);
      double cl = FileReadNumber(h), cs = FileReadNumber(h), oi = FileReadNumber(h);
      if(StringLen(d) < 8) continue;
      if(n == 0) firstDate = d;
      ArrayResize(net, n + 1);
      net[n] = ncl - ncs;          // newest first
      n++;
   }
   FileClose(h);
   if(n < 2) return;
   double mn = net[ArrayMinimum(net)], mx = net[ArrayMaximum(net)];
   g_cotNet = net[0];
   g_cotChg = net[0] - net[1];
   g_cotIdx = (mx > mn) ? 100.0 * (net[0] - mn) / (mx - mn) : 50.0;
   g_cotDate = firstDate;
   g_cotOk = true;
}

void LoadMyfx()
{
   g_mfOk = false;
   string fn = "OFLM\\MYFX_" + MyfxName() + ".csv";
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return;
   g_mfTime  = (datetime)(long)FileReadNumber(h);
   g_mfLong  = FileReadNumber(h);
   g_mfShort = FileReadNumber(h);
   g_mfAvgL  = FileReadNumber(h);
   g_mfAvgS  = FileReadNumber(h);
   g_mfPosL  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   g_mfPosS  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   g_mfVolL  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   g_mfVolS  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   FileClose(h);
   g_mfOk = (g_mfLong + g_mfShort > 0);
}

void LoadPositionBook()
{
   g_pbOk = false;
   string fn = "OFLM\\" + OandaInst() + "_positionbook.csv";
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return;
   g_pbTime = (datetime)(long)FileReadNumber(h);
   double ref = FileReadNumber(h);
   FileReadNumber(h);
   g_pbLong = 0; g_pbShort = 0; g_pbLongAbove = 0; g_pbShortBelow = 0;
   while(!FileIsEnding(h))
   {
      double p = FileReadNumber(h), lp = FileReadNumber(h), sp = FileReadNumber(h);
      if(p <= 0) continue;
      g_pbLong += lp; g_pbShort += sp;
      if(p > ref) g_pbLongAbove += lp;      // longs entered above price = underwater (trapped buyers)
      if(p < ref) g_pbShortBelow += sp;     // shorts entered below price = trapped sellers
   }
   FileClose(h);
   g_pbOk = (g_pbLong + g_pbShort > 0);
}

//==================================================================
// COMPUTE
//==================================================================
void Compute()
{
   int last = g_total - 2;
   g_start = IMax(InpVolLen + InpRangeLen + 5, g_total - IMax(InpBars, 50));
   int a0 = IMax(1, g_start - 60);
   ArrayResize(g_atr, g_total); ArrayResize(g_avgV, g_total); ArrayResize(g_avgR, g_total);
   ArrayResize(g_cvd, g_total); ArrayResize(g_obv, g_total); ArrayResize(g_ad, g_total);
   ArrayInitialize(g_avgV, 0); ArrayInitialize(g_avgR, 0);
   double atr = g_h[a0] - g_l[a0];
   for(int i = a0; i < g_total; i++)
   {
      double tr = MathMax(g_h[i] - g_l[i], MathMax(MathAbs(g_h[i] - g_c[i - 1]), MathAbs(g_l[i] - g_c[i - 1])));
      atr = (i == a0) ? tr : (atr * 13.0 + tr) / 14.0;
      g_atr[i] = MathMax(atr, _Point);
      if(i >= InpVolLen)
      {
         double sv = 0, sr = 0;
         for(int k = i - InpVolLen; k < i; k++) { sv += (double)g_v[k]; sr += g_h[k] - g_l[k]; }
         g_avgV[i] = sv / InpVolLen; g_avgR[i] = sr / InpVolLen;
      }
   }
   for(int i = 0; i < a0; i++) g_atr[i] = g_atr[a0];

   ArrayInitialize(BufBull, EMPTY_VALUE); ArrayInitialize(BufBear, EMPTY_VALUE);
   ArrayInitialize(BufVW, EMPTY_VALUE);   ArrayInitialize(BufU1, EMPTY_VALUE); ArrayInitialize(BufD1, EMPTY_VALUE);
   ArrayInitialize(BufU2, EMPTY_VALUE);   ArrayInitialize(BufD2, EMPTY_VALUE);
   ArrayInitialize(BufAL, EMPTY_VALUE);   ArrayInitialize(BufAH, EMPTY_VALUE); ArrayInitialize(BufCVD, EMPTY_VALUE);
   ArrayResize(g_ev, 0); ArrayResize(g_bub, 0);
   ArrayResize(g_divA, 0); ArrayResize(g_divB, 0); ArrayResize(g_divD, 0);

   double cvd = 0, obv = 0, ad = 0;
   int lastPL = -1, lastPH = -1;
   int P = InpDivPivot;
   for(int i = g_start; i <= last; i++)
   {
      UpdateEvents(i);
      double rng = g_h[i] - g_l[i];
      double clv = (rng > 0) ? (g_c[i] - g_l[i]) / rng : 0.5;
      cvd += (double)g_v[i] * (2 * clv - 1);
      obv += (g_c[i] > g_c[i - 1]) ? (double)g_v[i] : (g_c[i] < g_c[i - 1] ? -(double)g_v[i] : 0);
      ad  += (rng > 0) ? (double)g_v[i] * ((g_c[i] - g_l[i]) - (g_h[i] - g_c[i])) / rng : 0;
      g_cvd[i] = cvd; g_obv[i] = obv; g_ad[i] = ad;
      BufCVD[i] = cvd;
      Classify(i);

      // CVD divergence at confirmed pivots
      int p = i - P;
      if(p > g_start + P)
      {
         if(PivotAt(p, P, false))
         {
            if(lastPL >= 0 && g_l[p] < g_l[lastPL] && g_cvd[p] > g_cvd[lastPL])
            {
               AddEv(8, i, 1, g_l[p]);
               int m = ArraySize(g_divA); ArrayResize(g_divA, m + 1); ArrayResize(g_divB, m + 1); ArrayResize(g_divD, m + 1);
               g_divA[m] = lastPL; g_divB[m] = p; g_divD[m] = 1;
            }
            lastPL = p;
         }
         if(PivotAt(p, P, true))
         {
            if(lastPH >= 0 && g_h[p] > g_h[lastPH] && g_cvd[p] < g_cvd[lastPH])
            {
               AddEv(9, i, -1, g_h[p]);
               int m = ArraySize(g_divA); ArrayResize(g_divA, m + 1); ArrayResize(g_divB, m + 1); ArrayResize(g_divD, m + 1);
               g_divA[m] = lastPH; g_divB[m] = p; g_divD[m] = -1;
            }
            lastPH = p;
         }
      }
   }

   // VWAP + anchored VWAPs
   ComputeVWAP(g_start);
   g_alBar = -1; g_ahBar = -1;
   for(int p = last - InpAVWAPPivot; p > g_start + InpAVWAPPivot; p--)
   {
      if(g_alBar < 0 && PivotAt(p, InpAVWAPPivot, false)) g_alBar = p;
      if(g_ahBar < 0 && PivotAt(p, InpAVWAPPivot, true))  g_ahBar = p;
      if(g_alBar >= 0 && g_ahBar >= 0) break;
   }
   AnchoredVWAP(g_alBar, BufAL);
   AnchoredVWAP(g_ahBar, BufAH);
   ComputeManualAVWAP();

   // money flow readings
   double mfv = 0, vs = 0;
   for(int i = IMax(g_start, last - 19); i <= last; i++)
   {
      double rng = g_h[i] - g_l[i];
      if(rng > 0) mfv += (double)g_v[i] * ((g_c[i] - g_l[i]) - (g_h[i] - g_c[i])) / rng;
      vs += (double)g_v[i];
   }
   g_cmf = (vs > 0) ? mfv / vs : 0;
   int b20 = IMax(g_start, last - 20);
   double dp = g_c[last] - g_c[b20];
   g_obvDiv = 0; g_adDiv = 0;
   if(dp > 0 && g_obv[last] < g_obv[b20]) g_obvDiv = -1;
   if(dp < 0 && g_obv[last] > g_obv[b20]) g_obvDiv = 1;
   if(dp > 0 && g_ad[last] < g_ad[b20])   g_adDiv = -1;
   if(dp < 0 && g_ad[last] > g_ad[b20])   g_adDiv = 1;

   // trading range (Wyckoff)
   g_trHas = 0;
   double hi = -DBL_MAX, lo = DBL_MAX;
   for(int i = IMax(g_start, last - InpRangeLen + 1); i <= last; i++) { hi = MathMax(hi, g_h[i]); lo = MathMin(lo, g_l[i]); }
   if(hi - lo <= InpRangeATR * 0.75 * g_atr[last])
   {
      g_trHas = 1; g_trH = hi; g_trL = lo; g_trB = IMax(g_start, last - InpRangeLen + 1);
      int pb = IMax(0, g_trB - 50);
      int spr = 0, upt = 0;
      for(int k = ArraySize(g_ev) - 1; k >= 0 && g_ev[k].bar >= g_trB; k--)
      {
         if(g_ev[k].kind == 0) spr++;
         if(g_ev[k].kind == 1) upt++;
      }
      if(g_c[g_trB] < g_c[pb]) g_trPhase = (spr > 0) ? "ACCUMULATION (spring seen)" : "ACCUMULATION ?";
      else                     g_trPhase = (upt > 0) ? "DISTRIBUTION (upthrust seen)" : "DISTRIBUTION ?";
   }

   ComputeNPOC();
   ComputeSMI();
   LoadCOT(); LoadMyfx(); LoadPositionBook();
   ComputeStatsScore();
}

void ComputeStatsScore()
{
   for(int k = 0; k < NK; k++) { st_s[k] = 0; st_f[k] = 0; }
   int n = ArraySize(g_ev);
   double sum = 0;
   int last = g_total - 2;
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].result == 1)  st_s[g_ev[i].kind]++;
      if(g_ev[i].result == -1) st_f[g_ev[i].kind]++;
      int age = last - g_ev[i].bar;
      if(age <= 30 && g_ev[i].result != -1) sum += g_kW[g_ev[i].kind] * MathExp(-age / 15.0);
   }
   double px = g_c[g_total - 1];
   int lb = g_total - 1;
   if(BufVW[lb] != EMPTY_VALUE) sum += (px > BufVW[lb]) ? 1 : -1;
   if(g_alBar >= 0 && BufAL[lb] != EMPTY_VALUE) sum += (px > BufAL[lb]) ? 1 : -1;
   if(g_ahBar >= 0 && BufAH[lb] != EMPTY_VALUE) sum += (px > BufAH[lb]) ? 1 : -1;
   sum += (g_cmf > 0.05) ? 1 : (g_cmf < -0.05 ? -1 : 0);
   if(g_smiOk) sum += (g_smiChg > 0) ? 1 : -1;
   if(g_cotOk)
   {
      double c = (g_cotIdx >= 60) ? 1 : (g_cotIdx <= 40 ? -1 : 0);
      if(g_cotChg != 0) c += (g_cotChg > 0) ? 0.5 : -0.5;
      sum += g_cotInv ? -c : c;
   }
   if(g_mfOk)
   {
      if(g_mfLong >= 60) sum -= 1.5;      // contrarian: crowd long
      if(g_mfShort >= 60) sum += 1.5;
   }
   if(g_pbOk)
   {
      double tot = g_pbLong + g_pbShort;
      if(g_pbLong / tot >= 0.6) sum -= 1;
      if(g_pbShort / tot >= 0.6) sum += 1;
   }
   g_score = 100.0 * MathTanh(sum / 6.0);
}

//==================================================================
// DRAWING
//==================================================================
void DrawAll()
{
   ObjectsDeleteAll(0, PFX + "o");
   g_obj = 0;
   if(g_total < 50) return;
   int from = IMax(g_start, g_total - InpDrawBars);
   PlotIndexSetInteger(BUF0 + 0, PLOT_DRAW_TYPE, On(T_WYK) || On(T_DIV) ? DRAW_ARROW : DRAW_NONE);
   PlotIndexSetInteger(BUF0 + 1, PLOT_DRAW_TYPE, On(T_WYK) || On(T_DIV) ? DRAW_ARROW : DRAW_NONE);
   PlotIndexSetInteger(BUF0 + 2, PLOT_DRAW_TYPE, On(T_VWAP) ? DRAW_LINE : DRAW_NONE);
   for(int k = 3; k <= 6; k++) PlotIndexSetInteger(BUF0 + k, PLOT_DRAW_TYPE, On(T_BAND) ? DRAW_LINE : DRAW_NONE);
   PlotIndexSetInteger(BUF0 + 7, PLOT_DRAW_TYPE, On(T_AVA) ? DRAW_LINE : DRAW_NONE);
   PlotIndexSetInteger(BUF0 + 8, PLOT_DRAW_TYPE, On(T_AVA) ? DRAW_LINE : DRAW_NONE);
   PlotIndexSetInteger(BUF0 + 9, PLOT_DRAW_TYPE, On(T_AVM) ? DRAW_LINE : DRAW_NONE);

   // whale bubbles
   if(On(T_BUB))
   {
      for(int i = 0; i < ArraySize(g_bub); i++)
      {
         int b = g_bub[i].bar;
         if(b < from) continue;
         int sz = (int)MathMin(26, 8 + (g_bub[i].rv - InpClimaxVol) * 4);
         color c = (g_bub[i].sgn > 0) ? InpBullColor : InpBearColor;
         Txt(g_t[b], (g_h[b] + g_l[b]) / 2.0, SYM_DOT, Blend(c, 0.75), sz, ANCHOR_CENTER);
         Txt(g_t[b], g_bub[i].sgn > 0 ? g_l[b] : g_h[b], DoubleToString(g_bub[i].rv, 1) + "x", c, 6,
             g_bub[i].sgn > 0 ? ANCHOR_UPPER : ANCHOR_LOWER);
      }
   }

   // events
   for(int i = 0; i < ArraySize(g_ev); i++)
   {
      SEv e = g_ev[i];
      if(e.bar < from) continue;
      bool isW = (e.kind <= 1), isV = (e.kind >= 2 && e.kind <= 7), isD = (e.kind >= 8);
      if((isW && !On(T_WYK)) || (isV && !On(T_VSA)) || (isD && !On(T_DIV))) continue;
      color c = (e.result == -1) ? InpNeutral : (e.dir == 1 ? InpBullColor : InpBearColor);
      string mk = (e.result == 1) ? " " + SYM_OK : (e.result == -1 ? " " + SYM_X : "");
      int sz = isW ? 8 : 6;
      double off = 0.5 * g_atr[e.bar];
      Txt(g_t[e.bar], e.dir == 1 ? g_l[e.bar] - off : g_h[e.bar] + off, g_kShort[e.kind] + mk, c, sz,
          e.dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
   }
   if(On(T_DIV))
   {
      for(int i = 0; i < ArraySize(g_divA); i++)
      {
         if(g_divB[i] < from) continue;
         bool bull = (g_divD[i] == 1);
         TL(g_t[g_divA[i]], bull ? g_l[g_divA[i]] : g_h[g_divA[i]], g_t[g_divB[i]], bull ? g_l[g_divB[i]] : g_h[g_divB[i]],
            bull ? InpBullColor : InpBearColor, STYLE_SOLID, 2);
      }
   }

   // trading range box
   if(On(T_TR) && g_trHas)
   {
      color c = (StringFind(g_trPhase, "ACCUM") == 0) ? InpBullColor : InpBearColor;
      Box(g_t[g_trB], g_trH, FT(3), g_trL, Blend(c, 0.6), false);
      Txt(g_t[g_trB], g_trH, "WYCKOFF RANGE: " + g_trPhase, c, 7, ANCHOR_LEFT_LOWER);
   }

   // naked POCs
   if(On(T_NPOC))
   {
      for(int i = 0; i < ArraySize(g_np); i++)
      {
         TL(g_np[i].t0, g_np[i].poc, FT(10), g_np[i].poc, InpPOCColor, STYLE_DASHDOT, 1);
         Txt(FT(10), g_np[i].poc, "nPOC " + TimeToString(g_np[i].t0, TIME_DATE) + "  " + Px(g_np[i].poc), InpPOCColor, 7, ANCHOR_LEFT);
      }
   }

   // retail average entry prices (Myfxbook)
   if(On(T_RET) && g_mfOk)
   {
      datetime t1 = g_t[IMax(g_start, g_total - 80)];
      if(g_mfAvgL > 0)
      {
         TL(t1, g_mfAvgL, FT(10), g_mfAvgL, InpBullColor, STYLE_DASH, 1);
         Txt(FT(10), g_mfAvgL, "Retail avg LONG " + Px(g_mfAvgL) + "  (" + DoubleToString(g_mfLong, 0) + "% long)", InpBullColor, 7, ANCHOR_LEFT);
      }
      if(g_mfAvgS > 0)
      {
         TL(t1, g_mfAvgS, FT(10), g_mfAvgS, InpBearColor, STYLE_DASH, 1);
         Txt(FT(10), g_mfAvgS, "Retail avg SHORT " + Px(g_mfAvgS) + "  (" + DoubleToString(g_mfShort, 0) + "% short)", InpBearColor, 7, ANCHOR_LEFT);
      }
   }

   // anchored VWAP labels
   int lb = g_total - 1;
   if(On(T_AVA))
   {
      if(g_alBar >= 0) Txt(FT(1), BufAL[lb], "AVWAP (swing low)", InpBullColor, 7, ANCHOR_LEFT);
      if(g_ahBar >= 0) Txt(FT(1), BufAH[lb], "AVWAP (swing high)", InpBearColor, 7, ANCHOR_LEFT);
   }
   if(On(T_AVM) && BufAM[lb] != EMPTY_VALUE) Txt(FT(1), BufAM[lb], "AVWAP (manual)", clrAqua, 7, ANCHOR_LEFT);
   if(On(T_VWAP) && BufVW[lb] != EMPTY_VALUE) Txt(FT(1), BufVW[lb], "VWAP", clrGold, 7, ANCHOR_LEFT);
   // keep buttons and panel above the freshly drawn chart objects
   ObjectsDeleteAll(0, PFX + "D_");
   g_prevRows = 0;
   ObjectsDeleteAll(0, PFX + "B_");
   DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string GVName(string k) { return PFX + "v3_" + IntegerToString(ChartID()) + "_" + k; }

void LoadStates()
{
   for(int i = 0; i < NB; i++)
   {
      string n = GVName(IntegerToString(i));
      g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : (i != T_SET && i != T_BAND);
   }
   g_on[T_SET] = false;
   string a = GVName("anchor");
   g_manAnchor = GlobalVariableCheck(a) ? (datetime)(long)GlobalVariableGet(a) : 0;
}

void SaveStates()
{
   for(int i = 0; i < NB; i++) GlobalVariableSet(GVName(IntegerToString(i)), g_on[i] ? 1.0 : 0.0);
   GlobalVariableSet(GVName("anchor"), (double)(long)g_manAnchor);
}


// split long values onto extra lines so the panel can stay narrow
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

int PanelX() { return IMax(0, (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - InpPanelW - 10); }

void DrawButtons()
{
   int h = 18, gap = 2;
   int perRow = InpPanelRight ? IMax(1, InpBtnCols) : 7;
   int w  = InpPanelRight ? (InpPanelW - gap * (perRow - 1)) / perRow : 74;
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
      ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x0 + (i % perRow) * (w + gap));
      ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y0 + (i / perRow) * (h + gap));
      ObjectSetInteger(0, n, OBJPROP_XSIZE, w);
      ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
      string t = g_btnTxt[i];
      if(i == T_SET) t = g_armed ? "CLICK CANDLE..." : "SET ANCHOR";
      ObjectSetString(0, n, OBJPROP_TEXT, t);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, g_btnTip[i]);
      color bg = g_on[i] ? C'70,40,120' : C'45,45,55';
      if(i == T_SET) bg = g_armed ? C'150,90,0' : C'30,60,110';
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
      ObjectSetInteger(0, n, OBJPROP_COLOR, (g_on[i] || i == T_SET) ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void AddRow(string k, string v, color c, int type)
{
   ArrayResize(g_dk, g_dn + 1); ArrayResize(g_dv, g_dn + 1); ArrayResize(g_dc, g_dn + 1); ArrayResize(g_dt, g_dn + 1);
   g_dk[g_dn] = k; g_dv[g_dn] = v; g_dc[g_dn] = c; g_dt[g_dn] = type; g_dn++;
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

string StatStr(int s, int f, color &c)
{
   int t = s + f;
   if(t == 0) { c = InpNeutral; return "no data yet"; }
   double p = 100.0 * s / t;
   c = (p >= 60) ? InpBullColor : (p < 40 ? InpBearColor : clrKhaki);
   return StringFormat("%3d %s %3d %s  %5.1f%%", s, SYM_OK, f, SYM_X, p);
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
   color txt = C'200,205,215', acc = clrGold, cc = clrNONE;
   AddRow("SMART MONEY / WHALE DETECTOR", "", acc, 1);

   string bar = "";
   int filled = (int)MathRound(MathAbs(g_score) / 10.0);
   for(int i = 0; i < 10; i++) bar += (i < filled) ? ShortToString(0x25A0) : ShortToString(0x25A1);
   color sc = (g_score > 15) ? InpBullColor : (g_score < -15 ? InpBearColor : clrKhaki);
   string side = (g_score > 15) ? "WHALES BUYING " + SYM_UP : (g_score < -15 ? "WHALES SELLING " + SYM_DN : "NO CLEAR SIDE");
   AddRow("Whale Score", StringFormat("%+.0f  %s  %s", g_score, bar, side), sc, 0);

   // last whale bar
   int nb = ArraySize(g_bub);
   if(nb > 0)
      AddRow("Last whale bar", DoubleToString(g_bub[nb - 1].rv, 1) + "x vol  " + IntegerToString(g_total - 2 - g_bub[nb - 1].bar) + " bars ago  " +
             (g_bub[nb - 1].sgn > 0 ? "(buyers)" : "(sellers)"), g_bub[nb - 1].sgn > 0 ? InpBullColor : InpBearColor, 0);
   int ne = ArraySize(g_ev);
   if(ne > 0)
   {
      SEv e = g_ev[ne - 1];
      AddRow("Last signal", g_kName[e.kind] + "  " + IntegerToString(g_total - 2 - e.bar) + " bars ago  " +
             (e.result == 1 ? SYM_OK : (e.result == -1 ? SYM_X : "...")), e.dir == 1 ? InpBullColor : InpBearColor, 0);
   }

   AddRow("PRICE vs INSTITUTIONAL AVERAGES", "", acc, 2);
   int lb = g_total - 1;
   if(BufVW[lb] != EMPTY_VALUE)
      AddRow("Session VWAP", Px(BufVW[lb]) + (px > BufVW[lb] ? "  ABOVE" : "  BELOW"), px > BufVW[lb] ? InpBullColor : InpBearColor, 0);
   if(g_alBar >= 0) AddRow("AVWAP swing low", Px(BufAL[lb]) + (px > BufAL[lb] ? "  holding" : "  LOST"), px > BufAL[lb] ? InpBullColor : InpBearColor, 0);
   if(g_ahBar >= 0) AddRow("AVWAP swing high", Px(BufAH[lb]) + (px > BufAH[lb] ? "  RECLAIMED" : "  below"), px > BufAH[lb] ? InpBullColor : InpBearColor, 0);
   if(BufAM[lb] != EMPTY_VALUE) AddRow("AVWAP manual", Px(BufAM[lb]), clrAqua, 0);
   double up = DBL_MAX, dn = -DBL_MAX;
   for(int i = 0; i < ArraySize(g_np); i++)
   {
      if(g_np[i].poc > px && g_np[i].poc < up) up = g_np[i].poc;
      if(g_np[i].poc < px && g_np[i].poc > dn) dn = g_np[i].poc;
   }
   AddRow("Naked POC up/dn", (up < DBL_MAX ? Px(up) : "-") + " / " + (dn > -DBL_MAX ? Px(dn) : "-"), InpPOCColor, 0);

   AddRow("MONEY FLOW", "", acc, 2);
   AddRow("Chaikin MF (20)", StringFormat("%+.3f", g_cmf), g_cmf > 0.05 ? InpBullColor : (g_cmf < -0.05 ? InpBearColor : txt), 0);
   AddRow("OBV vs price", g_obvDiv == 1 ? "BULL divergence (hidden buying)" : (g_obvDiv == -1 ? "BEAR divergence (hidden selling)" : "confirming"),
          g_obvDiv == 1 ? InpBullColor : (g_obvDiv == -1 ? InpBearColor : txt), 0);
   AddRow("A/D vs price", g_adDiv == 1 ? "BULL divergence" : (g_adDiv == -1 ? "BEAR divergence" : "confirming"),
          g_adDiv == 1 ? InpBullColor : (g_adDiv == -1 ? InpBearColor : txt), 0);
   if(g_smiOk)
   {
      string s = (g_smiChg > 0) ? "rising" : "falling";
      if(g_smiChg > 0 && g_pxChg10 < 0) s += " - BULL div (smart money buying dip)";
      if(g_smiChg < 0 && g_pxChg10 > 0) s += " - BEAR div (smart money selling rally)";
      AddRow("Smart Money Index", s, g_smiChg > 0 ? InpBullColor : InpBearColor, 0);
   }
   if(g_trHas) AddRow("Wyckoff range", g_trPhase, StringFind(g_trPhase, "ACCUM") == 0 ? InpBullColor : InpBearColor, 0);

   AddRow("POSITIONING (external data)", "", acc, 2);
   if(g_cotOk)
   {
      string bias = (g_cotIdx >= 80) ? "crowded long" : (g_cotIdx <= 20 ? "crowded short" : "neutral");
      AddRow("COT " + g_cotCode + (g_cotInv ? " (inv)" : ""), StringFormat("net %+.0f  dW %+.0f  idx %.0f %s", g_cotNet, g_cotChg, g_cotIdx, bias), txt, 0);
      AddRow("COT report date", g_cotDate, clrDimGray, 0);
   }
   else AddRow("COT", g_cotCode == "" ? "no COT market for symbol" : "run SmartMoney_Data_Feeder EA", clrDimGray, 0);
   if(g_mfOk)
   {
      string ct = (g_mfLong >= 60) ? "crowd LONG -> contrarian SELL" : (g_mfShort >= 60 ? "crowd SHORT -> contrarian BUY" : "balanced");
      AddRow("Retail (Myfxbook)", StringFormat("%.0f%% long / %.0f%% short  %s", g_mfLong, g_mfShort, ct),
             g_mfLong >= 60 ? InpBearColor : (g_mfShort >= 60 ? InpBullColor : txt), 0);
   }
   else AddRow("Retail (Myfxbook)", "run SmartMoney_Data_Feeder EA", clrDimGray, 0);
   if(g_mfOk && g_mfPosL + g_mfPosS > 0)
      AddRow("Retail traders", StringFormat("%.0f buyers / %.0f sellers  (%.0f / %.0f lots)", g_mfPosL, g_mfPosS, g_mfVolL, g_mfVolS), txt, 0);
   if(g_pbOk)
   {
      double tot = g_pbLong + g_pbShort;
      AddRow("OANDA positions", StringFormat("%.0f%% long / %.0f%% short", 100 * g_pbLong / tot, 100 * g_pbShort / tot), txt, 0);
      AddRow("Trapped traders", StringFormat("longs above %.1f%% | shorts below %.1f%%", g_pbLongAbove, g_pbShortBelow), txt, 0);
   }
   else AddRow("OANDA positions", "run OANDA_OrderBook_Feeder EA", clrDimGray, 0);

   AddRow("SUCCESS / FAILED (history)", "", acc, 2);
   string v;
   v = StatStr(st_s[0] + st_s[1], st_f[0] + st_f[1], cc); AddRow("Spring/Upthrust", v, cc, 0);
   v = StatStr(st_s[2] + st_s[3], st_f[2] + st_f[3], cc); AddRow("Climax SC/BC", v, cc, 0);
   v = StatStr(st_s[4] + st_s[5], st_f[4] + st_f[5], cc); AddRow("Absorption", v, cc, 0);
   v = StatStr(st_s[6] + st_s[7], st_f[6] + st_f[7], cc); AddRow("No Supply/Demand", v, cc, 0);
   v = StatStr(st_s[8] + st_s[9], st_f[8] + st_f[9], cc); AddRow("CVD divergence", v, cc, 0);

   int cols = IMax(1, InpBtnCols);
   int rows = InpPanelRight ? (NB + cols - 1) / cols : 2;
   int rh = InpFontSize + 7, W = InpPanelRight ? InpPanelW : 400;
   int x  = InpPanelRight ? PanelX() : InpBtnX;
   int y  = (InpPanelRight ? InpPanelY : InpBtnY) + rows * 20 + 4;
   int vx = 122;
   WrapRows((int)((W - vx - 8) / (IMax(1, InpFontSize) * 0.75)));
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
   ObjectsDeleteAll(0, PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(BUF0 + 0, BufBull, INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 1, BufBear, INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 2, BufVW,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 3, BufU1,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 4, BufD1,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 5, BufU2,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 6, BufD2,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 7, BufAL,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 8, BufAH,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 9, BufAM,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 10, BufCVD, INDICATOR_DATA);
   for(int i = 0; i < 11; i++) PlotIndexSetDouble(BUF0 + i, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetInteger(BUF0 + 0, PLOT_ARROW, 233);
   PlotIndexSetInteger(BUF0 + 1, PLOT_ARROW, 234);
   SYM_OK = ShortToString(0x221A); SYM_X = ShortToString(0x00D7); SYM_DOT = ShortToString(0x25CF);
   SYM_UP = ShortToString(0x25B2); SYM_DN = ShortToString(0x25BC);
   IndicatorSetString(INDICATOR_SHORTNAME, "SmartMoney Whale Detector");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   LoadStates();
   DrawButtons();
   EventSetTimer(60);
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
   LoadCOT(); LoadMyfx(); LoadPositionBook();
   ComputeStatsScore();
   DrawAll();
   DrawPanel(g_c[g_total - 1]);
   ChartRedraw();
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE) { DrawButtons(); if(g_total > 0) DrawPanel(g_c[g_total - 1]); ChartRedraw(); return; }
   if(id == CHARTEVENT_CLICK && g_armed && GetTickCount64() - g_armTick > 400)
   {
      int sub = 0; datetime t = 0; double p = 0;
      if(ChartXYToTimePrice(0, (int)lparam, (int)dparam, sub, t, p) && sub == 0)
      {
         g_manAnchor = t;
         g_armed = false;
         g_on[T_AVM] = true;
         SaveStates();
         if(g_total > 0) { ComputeManualAVWAP(); DrawAll(); DrawPanel(g_c[g_total - 1]); }
         DrawButtons();
         ChartRedraw();
      }
      return;
   }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= NB) return;
   if(i == T_SET) { g_armed = !g_armed; g_armTick = GetTickCount64(); }
   else g_on[i] = !g_on[i];
   SaveStates();
   DrawButtons();
   if(g_total > 0) { DrawAll(); DrawPanel(g_c[g_total - 1]); }
   ChartRedraw();
}

void DoAlerts()
{
   int lc = g_total - 2;
   string pre = _Symbol + " " + EnumToString((ENUM_TIMEFRAMES)_Period) + " Whale: ";
   for(int i = ArraySize(g_ev) - 1; i >= 0 && g_ev[i].bar >= lc - 1; i--)
   {
      if(g_ev[i].bar != lc) continue;
      int k = g_ev[i].kind;
      if((k <= 1 && InpAlertWyckoff) || ((k == 2 || k == 3) && InpAlertClimax) || (k >= 8 && InpAlertDiv))
         Notify(pre + g_kName[k] + " @ " + Px(g_c[lc]));
   }
   int nb = ArraySize(g_bub);
   if(nb > 0 && g_bub[nb - 1].bar == lc && InpAlertClimax)
      Notify(pre + "WHALE BAR " + DoubleToString(g_bub[nb - 1].rv, 1) + "x volume (" + (g_bub[nb - 1].sgn > 0 ? "buyers" : "sellers") + ")");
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
   if(rates_total < InpVolLen + InpRangeLen + 80) return(0);
   if(time[rates_total - 1] != g_lastBar || prev_calculated == 0)
   {
      bool first = (g_lastBar == 0 || prev_calculated == 0);
      g_lastBar = time[rates_total - 1];
      g_total = rates_total;
      ArrayCopy(g_o, open); ArrayCopy(g_h, high); ArrayCopy(g_l, low);
      ArrayCopy(g_c, close); ArrayCopy(g_t, time); ArrayCopy(g_v, tick_volume);
      Compute();
      DrawAll();
      if(!first) DoAlerts();
   }
   else if(g_total == rates_total)
   {
      g_c[rates_total - 1] = close[rates_total - 1];
      g_h[rates_total - 1] = high[rates_total - 1];
      g_l[rates_total - 1] = low[rates_total - 1];
   }
   DrawButtons();
   DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+

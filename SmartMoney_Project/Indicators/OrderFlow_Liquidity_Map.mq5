//+------------------------------------------------------------------+
//|                                       OrderFlow_Liquidity_Map.mq5 |
//|   Where are buyers and sellers waiting - and how many?           |
//|                                                                  |
//|   3 data sources (best available is used automatically):        |
//|   1. ESTIMATED  - works on every broker, no server needed:       |
//|        - buy stops above swing highs / EQH / PDH / round numbers |
//|        - sell stops below swing lows / EQL / PDL / round numbers |
//|        - buy limits below price, sell limits above price         |
//|          (round numbers, volume-profile HVN, POC, VAL/VAH)       |
//|        - entry-based stop model (where today's traders put SL)   |
//|        - swept levels are consumed (liquidity already taken)     |
//|   2. OANDA ORDER BOOK - real % of client orders per price.       |
//|        Needs the companion EA "OANDA_OrderBook_Feeder"           |
//|        (indicators are not allowed to call WebRequest).          |
//|   3. BROKER DOM - real depth of market, only if your broker      |
//|        streams it for this symbol (most CFD brokers do not).     |
//|                                                                  |
//|   Plus: tick-volume profile (POC / VAH / VAL), estimated delta   |
//|   and cumulative delta, buttons to toggle every module, panel.   |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "1.00"
#property description "Order-flow / liquidity map: estimated resting buyers & sellers, OANDA order book, DOM, volume profile, delta"
#property indicator_chart_window
#property indicator_buffers 4
#property indicator_plots   4
#property indicator_label1  "Nearest buyer wall"
#property indicator_type1   DRAW_NONE
#property indicator_label2  "Nearest seller wall"
#property indicator_type2   DRAW_NONE
#property indicator_label3  "Imbalance (+1 buyers .. -1 sellers)"
#property indicator_type3   DRAW_NONE
#property indicator_label4  "Cumulative delta (est.)"
#property indicator_type4   DRAW_NONE

#include <Canvas\Canvas.mqh>

//==================================================================
// INPUTS
//==================================================================
input group "=== Grid / Window ==="
input int    InpBars          = 1000;  // Bars analysed
input double InpBinATR        = 0.12;  // Price bin size x ATR (0 = use InpBinPoints)
input int    InpBinPoints     = 0;     // Fixed bin size in points (if InpBinATR = 0)
input int    InpMaxBins       = 220;   // Max price rows

input group "=== Volume Profile ==="
input bool   InpUseM1         = true;  // Build profile from M1 bars (more precise)
input int    InpVAPercent     = 70;    // Value area %

input group "=== Liquidity Estimator ==="
input int    InpPivotFast     = 5;     // Fast swing pivot length
input int    InpPivotSlow     = 20;    // Slow swing pivot length
input double InpEqTolATR      = 0.10;  // Equal highs/lows tolerance x ATR
input double InpStopOffATR    = 0.10;  // Stops sit this far beyond a level x ATR
input int    InpDecayBars     = 200;   // Age decay (bars)
input double InpSweepKeep     = 0.10;  // Liquidity kept after a level is swept
input bool   InpEntryModel    = true;  // Entry-based stop / target model
input double InpRoundMinor    = 0;     // Minor round number step (0 = auto)
input double InpRoundMajor    = 0;     // Major round number step (0 = auto)

input group "=== Real Data ==="
input bool   InpUseOanda      = true;  // Read OANDA order book file (from feeder EA)
input string InpOandaInst     = "";    // OANDA instrument (empty = auto, e.g. XAU_USD)
input int    InpStaleMin      = 45;    // Mark OANDA data stale after N minutes
input bool   InpUseDOM        = true;  // Use broker Depth of Market if available
input string InpMyfxSymbol    = "";    // Myfxbook symbol (empty = auto, e.g. XAUUSD)
input int    InpTickHours     = 24;    // Buy/sell flow from real ticks: hours (0 = off)
input string InpOptionLevels  = "";    // FX option expiries today "price:size,..." e.g. 1.0900:1.2B,1.0950:800M

input group "=== Display ==="
input int    InpHistBars      = 14;    // Histogram max length (bars)
input int    InpTopLevels     = 5;     // Hidden orders labelled per side
input double InpMinShow       = 0.06;  // Hide rows weaker than this fraction of max
input int    InpBtnX          = 10;    // Buttons X
input int    InpBtnY          = 20;    // Buttons Y
input int    InpFontSize      = 8;     // Panel font size
input bool   InpPanelRight    = true;  // Panel on the right side of the chart
input int    InpPanelY        = 20;    // Panel Y (when on the right)
input int    InpPanelW        = 300;   // Panel + buttons width (right side)
input int    InpBtnCols       = 3;     // Button columns above the panel (right side)

input group "=== Colors ==="
input color  InpBuyColor      = C'38,166,154';  // Buyers
input color  InpSellColor     = C'239,83,80';   // Sellers
input color  InpProfColor     = C'90,100,120';  // Volume profile
input color  InpPOCColor      = clrGold;        // POC

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define PFX   "OFLOW_"
#define NBTN  8
#define T_PROF 0
#define T_MAP  1
#define T_OANDA 2
#define T_DOM  3
#define T_LVL  4
#define T_HEAT 5
#define T_OPT  6
#define T_DASH 7
string g_btnTxt[NBTN] = {"VOL PROFILE","PENDING EST","PENDING REAL","BROKER DOM","HIDDEN ORDERS","LIQ HEATMAP","OPTION LVLS","OF PANEL"};
int    g_grp[NBTN]    = {4, 5, 5, 5, 5, 5, 4, -1};
string g_btnTip[NBTN] = {
 "Volume profile of the window: POC (most traded price), value area high/low (70% of volume).",
 "Estimated pending orders at every price: SELL (left of the line) and BUY (right). Built from stops beyond swings, round numbers and where traders entered.",
 "REAL pending orders of OANDA clients (% per price). Needs the OANDA_OrderBook_Feeder EA.",
 "Broker Depth of Market, only if your broker streams it for this symbol.",
 "Hidden orders: the biggest resting clusters with price, type, score, x-average, % share, reason and OANDA %.",
 "Liquidity heatmap: where stop pools were resting over time and when they were taken (STOP RUN).",
 "FX option expiries (enter them in the inputs): large strikes act as magnets until 10:00 New York.",
 "Show / hide this method's panel."};     // suite methods: 4 ORDER FLOW, 5 PENDING ORDERS, -1 common

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }
bool Hub_Visible(int m) { return true; }
#endif
bool   g_on[NBTN];

// reason bits
#define R_SWING 1
#define R_EQ    2
#define R_PERIOD 4
#define R_ROUND 8
#define R_STOPS 16
#define R_PROF  32

double BufBuyWall[], BufSellWall[], BufImb[], BufCD[];

double   g_o[], g_h[], g_l[], g_c[];
long     g_v[];
datetime g_t[];
int      g_total = 0, g_start = 0;
datetime g_lastBar = 0;
double   g_atr = 0;

int      g_nb = 0;
double   g_lo = 0, g_bin = 0;
double   g_vol[], g_bv[], g_sv[];          // profile: total, buy, sell
double   g_buy[], g_sell[];                // estimated resting liquidity
int      g_rb[], g_rs[];                   // reason bits
int      g_poc = -1, g_vah = -1, g_val = -1;
double   g_deltaWin = 0, g_buyVolWin = 0, g_sellVolWin = 0;

// OANDA
bool     g_oaOk = false;
datetime g_oaTime = 0;
double   g_oaRef = 0, g_oaWidth = 0, g_oaShift = 0;
double   g_oaP[], g_oaL[], g_oaS[];
// DOM
bool     g_domSub = false, g_domHas = false;
double   g_domP[], g_domV[];
int      g_domT[];
ulong    g_domLastDraw = 0;

// liquidity heatmap (history of resting stop pools)
double   g_lvP[], g_lvW[];
int      g_lvB[], g_lvE[], g_lvSide[], g_lvK[];
bool     g_lvRun[];
// tick flow
double   g_tkBuy = 0, g_tkSell = 0, g_tkBuy1 = 0, g_tkSell1 = 0;
int      g_tkN = 0;
bool     g_tkReal = false;
// Myfxbook (from SmartMoney_Data_Feeder)
bool     g_mfOk = false;
double   g_mfLong = 0, g_mfShort = 0, g_mfAvgL = 0, g_mfAvgS = 0, g_mfPosL = 0, g_mfPosS = 0, g_mfVolL = 0, g_mfVolS = 0;

string   g_dk[]; string g_dv[]; color g_dc[]; int g_dn = 0, g_prevRows = 0;
int      g_obj = 0;

//==================================================================
// HELPERS
//==================================================================
int    IMax(int a, int b) { return a > b ? a : b; }
int    IMin(int a, int b) { return a < b ? a : b; }
string Px(double p)       { return DoubleToString(p, _Digits); }
datetime FT(int bars)     { return g_t[g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string NewName()          { g_obj++; return PFX + "o" + IntegerToString(g_obj); }
double BinPrice(int b)    { return g_lo + (b + 0.5) * g_bin; }
int    BinOf(double p)    { int b = (int)MathFloor((p - g_lo) / g_bin); return (b < 0 || b >= g_nb) ? -1 : b; }

bool On(int t)
{
   if(!g_on[t]) return false;
   return g_grp[t] < 0 || Hub_Visible(g_grp[t]);
}

bool BtnShown(int i)
{
   int a = Hub_Active();
   if(a < 0) return true;
   if(a != 4 && a != 5) return false;
   return g_grp[i] < 0 || g_grp[i] == a;
}

int BtnCount() { int c = 0; for(int i = 0; i < NBTN; i++) if(BtnShown(i)) c++; return c; }

//==================================================================
// CANVAS RENDERER - real alpha transparency for filled zones.
// (MT5 filled rectangles invert colours where they overlap; a
//  transparent bitmap behind the candles avoids that completely.)
//==================================================================
struct SRect { datetime t1; double p1; datetime t2; double p2; color c; uchar a; };
CCanvas  g_cv;
bool     g_cvOk = false;
SRect    g_rl[];
int      g_rn = 0;
ulong    g_lastRender = 0;

void Fill(datetime t1, double p1, datetime t2, double p2, color c, double alpha)
{
   if(g_rn >= ArraySize(g_rl)) ArrayResize(g_rl, g_rn + 256);
   g_rl[g_rn].t1 = t1; g_rl[g_rn].p1 = p1; g_rl[g_rn].t2 = t2; g_rl[g_rn].p2 = p2;
   g_rl[g_rn].c = c;
   g_rl[g_rn].a = (uchar)MathMax(0, MathMin(255, (int)MathRound(alpha * 255.0)));
   g_rn++;
}

int TimeToX(datetime t)
{
   int x = -100000, y = 0;
   if(g_total > 0 && t > g_t[g_total - 1])
   {
      ChartTimePriceToXY(0, 0, g_t[g_total - 1], 0, x, y);
      int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
      return x + (int)((t - g_t[g_total - 1]) / PeriodSeconds()) * bw;
   }
   ChartTimePriceToXY(0, 0, t, 0, x, y);
   return x;
}

int PriceToY(double p)
{
   int x = 0, y = 0;
   ChartTimePriceToXY(0, 0, g_t[g_total - 1], p, x, y);
   return y;
}

void Render()
{
   if(g_total < 2) return;
   int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(w < 10 || h < 10) return;
   string nm = PFX + "CV";
   if(!g_cvOk || g_cv.Width() != w || g_cv.Height() != h || ObjectFind(0, nm) < 0)
   {
      if(g_cvOk) g_cv.Destroy();
      g_cvOk = g_cv.CreateBitmapLabel(0, 0, nm, 0, 0, w, h, COLOR_FORMAT_ARGB_NORMALIZE);
      if(!g_cvOk) return;
      ObjectSetInteger(0, nm, OBJPROP_BACK, true);
      ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, nm, OBJPROP_HIDDEN, true);
   }
   g_cv.Erase(0);
   for(int i = 0; i < g_rn; i++)
   {
      int x1 = TimeToX(g_rl[i].t1), x2 = TimeToX(g_rl[i].t2);
      int y1 = PriceToY(g_rl[i].p1), y2 = PriceToY(g_rl[i].p2);
      if(x1 > x2) { int tmp = x1; x1 = x2; x2 = tmp; }
      if(y1 > y2) { int tmp = y1; y1 = y2; y2 = tmp; }
      if(x2 < 0 || x1 >= w || y2 < 0 || y1 >= h) continue;
      if(x1 < 0) x1 = 0;
      if(y1 < 0) y1 = 0;
      if(x2 >= w) x2 = w - 1;
      if(y2 >= h) y2 = h - 1;
      if(y2 == y1 && y2 < h - 1) y2++;
      g_cv.FillRectangle(x1, y1, x2, y2, ColorToARGB(g_rl[i].c, g_rl[i].a));
   }
   RenderCols(w, h);
   g_cv.Update(true);
   g_lastRender = GetTickCount64();
}

color Blend(color c, double a)
{
   int bg = (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int ci = (int)c;
   int r  = (int)((bg & 0xFF)         + (((ci & 0xFF)         - (bg & 0xFF))         * a));
   int g  = (int)(((bg >> 8) & 0xFF)  + ((((ci >> 8) & 0xFF)  - ((bg >> 8) & 0xFF))  * a));
   int b  = (int)(((bg >> 16) & 0xFF) + ((((ci >> 16) & 0xFF) - ((bg >> 16) & 0xFF)) * a));
   return (color)(r | (g << 8) | (b << 16));
}

void Box(datetime t1, double p1, datetime t2, double p2, color c, double a = 0.8)
{
   Fill(t1, p1, t2, p2, c, a);
}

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

string OandaInst()
{
   if(StringLen(InpOandaInst) > 0) return InpOandaInst;
   string s = _Symbol;
   StringToUpper(s);
   if(StringFind(s, "GOLD") == 0) return "XAU_USD";
   if(StringFind(s, "SILVER") == 0) return "XAG_USD";
   string letters = "";
   for(int i = 0; i < StringLen(s) && StringLen(letters) < 6; i++)
   {
      ushort ch = StringGetCharacter(s, i);
      if(ch >= 'A' && ch <= 'Z') letters += ShortToString(ch);
   }
   if(StringLen(letters) < 6) return letters;
   return StringSubstr(letters, 0, 3) + "_" + StringSubstr(letters, 3, 3);
}

//==================================================================
// ESTIMATION ENGINE
//==================================================================
void AddAt(double &arr[], int &rsn[], double price, double w, int bit)
{
   int b = BinOf(price);
   if(b < 0 || w <= 0) return;
   arr[b] += w * 0.5;
   rsn[b] |= bit;
   if(b > 0)        arr[b - 1] += w * 0.25;
   if(b < g_nb - 1) arr[b + 1] += w * 0.25;
}

bool Pivot(int p, int len, bool high)
{
   if(p - len < 0 || p + len >= g_total - 1) return false;
   for(int k = 1; k <= len; k++)
   {
      if(high) { if(g_h[p - k] >= g_h[p] || g_h[p + k] > g_h[p]) return false; }
      else     { if(g_l[p - k] <= g_l[p] || g_l[p + k] < g_l[p]) return false; }
   }
   return true;
}

void Normalize(double &arr[])
{
   double mx = 0;
   for(int i = 0; i < g_nb; i++) mx = MathMax(mx, arr[i]);
   if(mx <= 0) return;
   for(int i = 0; i < g_nb; i++) arr[i] /= mx;
}

void Compute()
{
   int last = g_total - 1;
   g_start = IMax(InpPivotSlow * 2 + 2, g_total - IMax(1, InpBars));
   double decayN = (double)IMax(1, InpDecayBars);
   // ATR(14) on window
   double atr = 0; int cnt = 0;
   for(int i = IMax(1, last - 100); i <= last; i++)
   {
      double tr = MathMax(g_h[i] - g_l[i], MathMax(MathAbs(g_h[i] - g_c[i - 1]), MathAbs(g_l[i] - g_c[i - 1])));
      atr = (cnt == 0) ? tr : (atr * 13.0 + tr) / 14.0; cnt++;
   }
   g_atr = MathMax(atr, _Point * 10);

   // grid
   double hi = -DBL_MAX, lo = DBL_MAX;
   for(int i = g_start; i <= last; i++) { hi = MathMax(hi, g_h[i]); lo = MathMin(lo, g_l[i]); }
   hi += 2 * g_atr; lo -= 2 * g_atr;
   g_bin = (InpBinATR > 0) ? InpBinATR * g_atr : MathMax(1, InpBinPoints) * _Point;
   int maxBins = IMax(1, InpMaxBins);
   if((hi - lo) / g_bin > maxBins) g_bin = (hi - lo) / maxBins;
   g_lo = lo;
   g_nb = (int)MathCeil((hi - lo) / g_bin);
   ArrayResize(g_vol, g_nb); ArrayResize(g_bv, g_nb); ArrayResize(g_sv, g_nb);
   ArrayResize(g_buy, g_nb); ArrayResize(g_sell, g_nb); ArrayResize(g_rb, g_nb); ArrayResize(g_rs, g_nb);
   ArrayInitialize(g_vol, 0); ArrayInitialize(g_bv, 0); ArrayInitialize(g_sv, 0);
   ArrayInitialize(g_buy, 0); ArrayInitialize(g_sell, 0); ArrayInitialize(g_rb, 0); ArrayInitialize(g_rs, 0);

   // ---------- 1. volume profile (+ estimated buy/sell split) ----------
   bool done = false;
   if(InpUseM1 && PeriodSeconds() > 60)
   {
      MqlRates r[];
      int n = CopyRates(_Symbol, PERIOD_M1, g_t[g_start], g_t[last] + PeriodSeconds(), r);
      if(n > 50 && n < 200000)
      {
         for(int i = 0; i < n; i++) ProfileBar(r[i].high, r[i].low, r[i].open, r[i].close, (double)r[i].tick_volume);
         done = true;
      }
   }
   if(!done) for(int i = g_start; i <= last; i++) ProfileBar(g_h[i], g_l[i], g_o[i], g_c[i], (double)g_v[i]);
   g_buyVolWin = 0; g_sellVolWin = 0;
   for(int i = 0; i < g_nb; i++) { g_buyVolWin += g_bv[i]; g_sellVolWin += g_sv[i]; }
   g_deltaWin = g_buyVolWin - g_sellVolWin;
   ComputeValueArea();

   // ---------- 2. structural liquidity (stops beyond swings) ----------
   ArrayResize(g_lvP, 0); ArrayResize(g_lvW, 0); ArrayResize(g_lvB, 0);
   ArrayResize(g_lvE, 0); ArrayResize(g_lvSide, 0); ArrayResize(g_lvRun, 0); ArrayResize(g_lvK, 0);
   double sufMaxH[], sufMinL[];
   ArrayResize(sufMaxH, g_total + 1); ArrayResize(sufMinL, g_total + 1);
   sufMaxH[g_total] = -DBL_MAX; sufMinL[g_total] = DBL_MAX;
   for(int i = g_total - 1; i >= 0; i--) { sufMaxH[i] = MathMax(sufMaxH[i + 1], g_h[i]); sufMinL[i] = MathMin(sufMinL[i + 1], g_l[i]); }

   double avgV = 0;
   for(int i = g_start; i <= last; i++) avgV += (double)g_v[i];
   avgV = MathMax(1.0, avgV / (last - g_start + 1));

   double stB[], stS[];
   ArrayResize(stB, g_nb); ArrayResize(stS, g_nb);
   ArrayInitialize(stB, 0); ArrayInitialize(stS, 0);
   double off = InpStopOffATR * g_atr;
   for(int pass = 0; pass < 2; pass++)
   {
      int len = IMax(1, (pass == 0) ? InpPivotFast : InpPivotSlow);
      double wp = (pass == 0) ? 1.0 : 2.0;
      for(int p = g_start; p <= last - len; p++)
      {
         double decay = MathExp(-(double)(last - p) / decayN);
         double vf = MathMax(0.5, MathMin(3.0, (double)g_v[p] / avgV));
         if(Pivot(p, len, true))
         {
            double lvl = g_h[p];
            bool swept = sufMaxH[p + 1] > lvl + off;
            int touches = 1;
            for(int q = IMax(g_start, p - 150); q < p; q++) if(MathAbs(g_h[q] - lvl) <= InpEqTolATR * g_atr && Pivot(q, InpPivotFast, true)) touches++;
            double w = wp * MathSqrt(touches) * vf * decay * (swept ? InpSweepKeep : 1.0);
            AddAt(stB, g_rb, lvl + off, w, touches > 1 ? (R_SWING | R_EQ) : R_SWING);   // buy stops above high
            AddAt(stS, g_rs, lvl, 0.4 * w, R_SWING);                                       // sell limits at high
            AddLevel(p, lvl, wp * MathSqrt(touches) * vf, 1, off, len);
         }
         if(Pivot(p, len, false))
         {
            double lvl = g_l[p];
            bool swept = sufMinL[p + 1] < lvl - off;
            int touches = 1;
            for(int q = IMax(g_start, p - 150); q < p; q++) if(MathAbs(g_l[q] - lvl) <= InpEqTolATR * g_atr && Pivot(q, InpPivotFast, false)) touches++;
            double w = wp * MathSqrt(touches) * vf * decay * (swept ? InpSweepKeep : 1.0);
            AddAt(stS, g_rs, lvl - off, w, touches > 1 ? (R_SWING | R_EQ) : R_SWING);  // sell stops below low
            AddAt(stB, g_rb, lvl, 0.4 * w, R_SWING);                                      // buy limits at low
            AddLevel(p, lvl, wp * MathSqrt(touches) * vf, -1, off, len);
         }
      }
   }
   // previous day / week extremes
   ENUM_TIMEFRAMES ptf[2] = {PERIOD_D1, PERIOD_W1};
   double pw[2] = {2.5, 3.0};
   for(int k = 0; k < 2; k++)
   {
      if(PeriodSeconds(ptf[k]) <= PeriodSeconds()) continue;
      double h = iHigh(_Symbol, ptf[k], 1), l = iLow(_Symbol, ptf[k], 1);
      double ch = iHigh(_Symbol, ptf[k], 0), cl = iLow(_Symbol, ptf[k], 0);
      if(h <= 0) continue;
      AddAt(stB, g_rb, h + off, pw[k] * (ch > h + off ? InpSweepKeep : 1.0), R_PERIOD);
      AddAt(stS, g_rs, l - off, pw[k] * (cl < l - off ? InpSweepKeep : 1.0), R_PERIOD);
   }

   // ---------- 3. round numbers (limits at, stops beyond) ----------
   double rnd[], rnS[];
   ArrayResize(rnd, g_nb); ArrayResize(rnS, g_nb);
   ArrayInitialize(rnd, 0); ArrayInitialize(rnS, 0);
   double px = g_c[last];
   double minor = InpRoundMinor, major = InpRoundMajor;
   if(minor <= 0)
   {
      minor = MathPow(10, MathFloor(MathLog10(g_atr * 4)));
      major = minor * 5;
   }
   else if(major <= 0) major = minor * 5;
   double first = MathCeil(g_lo / minor) * minor;
   for(double lv = first; lv < g_lo + g_nb * g_bin; lv += minor)
   {
      bool isMajor = MathAbs(MathMod(lv + major * 0.001, major)) < minor * 0.01;
      double w = isMajor ? 2.0 : 0.8;
      double so = 0.05 * g_atr;
      if(lv > px)
      {
         AddAt(rnS, g_rs, lv, w, R_ROUND);           // sell limits / long TPs at the level
         AddAt(rnd, g_rb, lv + so, 0.7 * w, R_ROUND); // buy stops just above
      }
      else
      {
         AddAt(rnd, g_rb, lv, w, R_ROUND);           // buy limits / short TPs
         AddAt(rnS, g_rs, lv - so, 0.7 * w, R_ROUND);// sell stops just below
      }
   }

   // ---------- 4. entry-based stop / target model ----------
   double enB[], enS[];
   ArrayResize(enB, g_nb); ArrayResize(enS, g_nb);
   ArrayInitialize(enB, 0); ArrayInitialize(enS, 0);
   if(InpEntryModel)
   {
      double kk[4] = {0.5, 1.0, 1.5, 2.0};
      double ss[4] = {0.15, 0.35, 0.30, 0.20};
      for(int i = g_start; i < last; i++)
      {
         double rng = g_h[i] - g_l[i];
         double clv = (rng > 0) ? (g_c[i] - g_l[i]) / rng : 0.5;
         double v = (double)g_v[i] * MathExp(-(double)(last - i) / decayN);
         double bvol = v * clv, svol = v * (1 - clv);
         double p = (g_h[i] + g_l[i] + g_c[i]) / 3.0;
         for(int k = 0; k < 4; k++)
         {
            double ls = p - kk[k] * g_atr;   // long stop = sell order
            double sh = p + kk[k] * g_atr;   // short stop = buy order
            if(sufMinL[i + 1] > ls) AddAt(enS, g_rs, ls, bvol * ss[k], R_STOPS);
            if(sufMaxH[i + 1] < sh) AddAt(enB, g_rb, sh, svol * ss[k], R_STOPS);
            double ltp = p + 2 * kk[k] * g_atr, stp = p - 2 * kk[k] * g_atr;   // 1:2 targets
            if(sufMaxH[i + 1] < ltp) AddAt(enS, g_rs, ltp, 0.5 * bvol * ss[k], R_STOPS);
            if(sufMinL[i + 1] > stp) AddAt(enB, g_rb, stp, 0.5 * svol * ss[k], R_STOPS);
         }
      }
   }

   // ---------- 5. profile-based limit interest ----------
   double pf[];
   ArrayResize(pf, g_nb);
   ArrayCopy(pf, g_vol);
   Normalize(pf);

   // ---------- combine ----------
   Normalize(stB); Normalize(stS); Normalize(rnd); Normalize(rnS); Normalize(enB); Normalize(enS);
   for(int i = 0; i < g_nb; i++)
   {
      double p = BinPrice(i);
      g_buy[i]  = 0.40 * stB[i] + 0.20 * rnd[i] + 0.30 * enB[i];
      g_sell[i] = 0.40 * stS[i] + 0.20 * rnS[i] + 0.30 * enS[i];
      if(p < px) { g_buy[i]  += 0.10 * pf[i]; if(pf[i] > 0.6) g_rb[i] |= R_PROF; }
      else       { g_sell[i] += 0.10 * pf[i]; if(pf[i] > 0.6) g_rs[i] |= R_PROF; }
   }

   ComputeTicks();
   LoadMyfx();

   // ---------- buffers ----------
   ArrayInitialize(BufCD, EMPTY_VALUE);
   double cd = 0;
   for(int i = g_start; i <= last; i++)
   {
      double rng = g_h[i] - g_l[i];
      double clv = (rng > 0) ? (g_c[i] - g_l[i]) / rng : 0.5;
      cd += (double)g_v[i] * (2 * clv - 1);
      BufCD[i] = cd;
   }
   int bw = StrongestNear(true, px), sw = StrongestNear(false, px);
   BufBuyWall[last]  = (bw >= 0) ? BinPrice(bw) : EMPTY_VALUE;
   BufSellWall[last] = (sw >= 0) ? BinPrice(sw) : EMPTY_VALUE;
   BufImb[last] = Imbalance(px, 2.0);
}

// one resting stop pool: from its pivot until the bar that swept it
void AddLevel(int p, double lvl, double w, int side, double off, int len)
{
   int e = -1;
   bool run = false;
   for(int j = p + 1; j < g_total; j++)
   {
      if(side == 1 && g_h[j] > lvl + off)  { e = j; run = (g_c[j] < lvl); break; }
      if(side == -1 && g_l[j] < lvl - off) { e = j; run = (g_c[j] > lvl); break; }
   }
   int n = ArraySize(g_lvP);
   ArrayResize(g_lvP, n + 1); ArrayResize(g_lvW, n + 1); ArrayResize(g_lvB, n + 1);
   ArrayResize(g_lvE, n + 1); ArrayResize(g_lvSide, n + 1); ArrayResize(g_lvRun, n + 1);
   g_lvP[n] = (side == 1) ? lvl + off : lvl - off;
   ArrayResize(g_lvK, n + 1);
   g_lvW[n] = w; g_lvB[n] = p; g_lvE[n] = e; g_lvSide[n] = side; g_lvRun[n] = run;
   g_lvK[n] = p + len;     // the pool is known only once the pivot is confirmed
}

// buy / sell flow from real ticks: exchange trade flags if the broker sends them,
// otherwise the tick rule (mid price up = buyer initiated, down = seller initiated)
void ComputeTicks()
{
   g_tkBuy = 0; g_tkSell = 0; g_tkBuy1 = 0; g_tkSell1 = 0; g_tkN = 0; g_tkReal = false;
   if(InpTickHours <= 0) return;
   MqlTick tk[];
   ulong to   = (ulong)TimeCurrent() * 1000;
   ulong from = to - (ulong)InpTickHours * 3600 * 1000;
   int n = CopyTicksRange(_Symbol, tk, COPY_TICKS_ALL, from, to);
   if(n <= 0) return;
   ulong h1 = to - 3600 * 1000;
   double prevMid = 0;
   for(int i = 0; i < n; i++)
   {
      int side = 0;
      double w = 1;
      bool fb = (tk[i].flags & TICK_FLAG_BUY) != 0, fs = (tk[i].flags & TICK_FLAG_SELL) != 0;
      if(fb != fs)
      {
         side = fb ? 1 : -1;
         g_tkReal = true;
         w = (tk[i].volume_real > 0) ? tk[i].volume_real : (tk[i].volume > 0 ? (double)tk[i].volume : 1.0);
      }
      else
      {
         if(tk[i].bid <= 0 || tk[i].ask <= 0) continue;
         double mid = (tk[i].bid + tk[i].ask) / 2.0;
         if(prevMid > 0) side = (mid > prevMid) ? 1 : (mid < prevMid ? -1 : 0);
         prevMid = mid;
         if(side == 0) continue;
      }
      if(side == 1) g_tkBuy += w; else g_tkSell += w;
      if((ulong)tk[i].time_msc >= h1) { if(side == 1) g_tkBuy1 += w; else g_tkSell1 += w; }
      g_tkN++;
   }
}

string MyfxName()
{
   if(StringLen(InpMyfxSymbol) > 0) return InpMyfxSymbol;
   string s = OandaInst();
   StringReplace(s, "_", "");
   return s;
}

void LoadMyfx()
{
   g_mfOk = false;
   string fn = "OFLM\\MYFX_" + MyfxName() + ".csv";
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return;
   FileReadNumber(h);
   g_mfLong  = FileReadNumber(h);
   g_mfShort = FileReadNumber(h);
   g_mfAvgL  = FileReadNumber(h);
   g_mfAvgS  = FileReadNumber(h);
   g_mfPosL  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   g_mfPosS  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   g_mfVolL  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   g_mfVolS  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   FileClose(h);
   g_mfOk = (g_mfLong + g_mfShort > 0);
}

void ProfileBar(double h, double l, double o, double c, double v)
{
   if(v <= 0) return;
   int b1 = BinOf(l), b2 = BinOf(h);
   if(b1 < 0) b1 = 0;
   if(b2 < 0) b2 = g_nb - 1;
   if(b2 < b1) return;
   double rng = h - l;
   double clv = (rng > 0) ? (c - l) / rng : 0.5;
   double per = v / (b2 - b1 + 1);
   for(int b = b1; b <= b2; b++) { g_vol[b] += per; g_bv[b] += per * clv; g_sv[b] += per * (1 - clv); }
}

void ComputeValueArea()
{
   g_poc = -1;
   double tot = 0, mx = 0;
   for(int i = 0; i < g_nb; i++) { tot += g_vol[i]; if(g_vol[i] > mx) { mx = g_vol[i]; g_poc = i; } }
   if(g_poc < 0) { g_vah = g_val = -1; return; }
   double acc = g_vol[g_poc];
   int up = g_poc, dn = g_poc;
   while(acc < tot * InpVAPercent / 100.0 && (up < g_nb - 1 || dn > 0))
   {
      double vu = (up < g_nb - 1) ? g_vol[up + 1] + (up < g_nb - 2 ? g_vol[up + 2] : 0) : -1;
      double vd = (dn > 0) ? g_vol[dn - 1] + (dn > 1 ? g_vol[dn - 2] : 0) : -1;
      if(vu >= vd) { up = IMin(up + 2, g_nb - 1); acc += vu; }
      else         { dn = IMax(dn - 2, 0);        acc += vd; }
   }
   g_vah = up; g_val = dn;
}

int StrongestNear(bool buyers, double px)
{
   int best = -1; double bv = 0;
   for(int i = 0; i < g_nb; i++)
   {
      double p = BinPrice(i);
      if(MathAbs(p - px) > 5 * g_atr) continue;
      double v = buyers ? g_buy[i] : g_sell[i];
      if(v > bv) { bv = v; best = i; }
   }
   return best;
}

double Imbalance(double px, double rangeATR)
{
   double b = 0, s = 0;
   for(int i = 0; i < g_nb; i++)
   {
      if(MathAbs(BinPrice(i) - px) > rangeATR * g_atr) continue;
      b += g_buy[i]; s += g_sell[i];
   }
   return (b + s > 0) ? (b - s) / (b + s) : 0.0;
}

string Reasons(int bits)
{
   string r = "";
   if((bits & R_EQ) != 0)          r += "EQ ";
   else if((bits & R_SWING) != 0)  r += "Swing ";
   if((bits & R_PERIOD) != 0)      r += "PDH/PDL ";
   if((bits & R_ROUND) != 0)       r += "Round# ";
   if((bits & R_STOPS) != 0)       r += "Stops ";
   if((bits & R_PROF) != 0)        r += "HVN ";
   return r;
}

//==================================================================
// OANDA FILE  (written by OANDA_OrderBook_Feeder EA)
//==================================================================
bool LoadOanda()
{
   g_oaOk = false;
   string fn = "OFLM\\" + OandaInst() + "_orderbook.csv";
   if(!FileIsExist(fn, FILE_COMMON)) return false;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return false;
   g_oaTime  = (datetime)(long)FileReadNumber(h);
   if(g_oaTime < D'2001.01.01')      // old feeder wrote an unreadable time -> use the file time (local -> GMT)
      g_oaTime = (datetime)FileGetInteger(h, FILE_MODIFY_DATE) - (TimeLocal() - TimeGMT());
   g_oaRef   = FileReadNumber(h);
   g_oaWidth = FileReadNumber(h);
   ArrayResize(g_oaP, 0); ArrayResize(g_oaL, 0); ArrayResize(g_oaS, 0);
   int n = 0;
   while(!FileIsEnding(h) && n < 2000)
   {
      double p = FileReadNumber(h), lp = FileReadNumber(h), sp = FileReadNumber(h);
      if(p <= 0) continue;
      ArrayResize(g_oaP, n + 1); ArrayResize(g_oaL, n + 1); ArrayResize(g_oaS, n + 1);
      g_oaP[n] = p; g_oaL[n] = lp; g_oaS[n] = sp; n++;
   }
   FileClose(h);
   if(n == 0 || g_oaRef <= 0) return false;
   // re-anchor OANDA prices to this broker's quote at snapshot time
   int sh = iBarShift(_Symbol, PERIOD_M1, g_oaTime, false);
   double brk = (sh >= 0) ? iClose(_Symbol, PERIOD_M1, sh) : 0;
   g_oaShift = (brk > 0 && MathAbs(brk - g_oaRef) < 0.01 * g_oaRef) ? brk - g_oaRef : 0.0;
   g_oaOk = true;
   return true;
}

//==================================================================
// DRAWING
//==================================================================
//==================================================================
// PENDING-ORDER COLUMNS: drawn in pixels in the free space between the
// last candle and the panel, so they are never hidden by the panel.
// Mirror layout: SELL orders grow to the left of the centre line,
// BUY orders grow to the right.
//==================================================================
struct SColR { int col; double p1; double p2; double f1; double f2; color c; uchar a; };
struct SColT { int col; double f; double p; string s; color c; bool hdr; bool right; };
SColR g_cr[];
SColT g_ct[];
int   g_crn = 0, g_ctn = 0, g_ncols = 0;

void FillCol(int col, double p1, double p2, double f1, double f2, color c, double a)
{
   if(g_crn >= ArraySize(g_cr)) ArrayResize(g_cr, g_crn + 256);
   g_cr[g_crn].col = col; g_cr[g_crn].p1 = p1; g_cr[g_crn].p2 = p2; g_cr[g_crn].f1 = f1; g_cr[g_crn].f2 = f2;
   g_cr[g_crn].c = c; g_cr[g_crn].a = (uchar)MathMax(0, MathMin(255, (int)MathRound(a * 255.0)));
   g_crn++;
}

void TextCol(int col, double f, double p, string txt, color c, bool hdr, bool right)
{
   if(g_ctn >= ArraySize(g_ct)) ArrayResize(g_ct, g_ctn + 64);
   g_ct[g_ctn].col = col; g_ct[g_ctn].f = f; g_ct[g_ctn].p = p; g_ct[g_ctn].s = txt;
   g_ct[g_ctn].c = c; g_ct[g_ctn].hdr = hdr; g_ct[g_ctn].right = right;
   g_ctn++;
}

void RenderCols(int w, int h)
{
   if(g_ncols <= 0) return;
   int left  = TimeToX(g_t[g_total - 1]) + 25;
   int right = (InpPanelRight && On(T_DASH)) ? PanelX() - 12 : w - 12;
   int gap = 14;
   int colW = (right - left - gap * (g_ncols - 1)) / g_ncols;
   if(colW < 60) colW = 60;
   for(int i = 0; i < g_crn; i++)
   {
      int cx = left + g_cr[i].col * (colW + gap);
      int x1 = cx + (int)MathRound(g_cr[i].f1 * colW), x2 = cx + (int)MathRound(g_cr[i].f2 * colW);
      if(x2 <= x1) x2 = x1 + 1;
      int y1 = PriceToY(g_cr[i].p1), y2 = PriceToY(g_cr[i].p2);
      if(y1 > y2) { int tmp = y1; y1 = y2; y2 = tmp; }
      if(x1 >= w || x2 < 0 || y2 < 0 || y1 >= h) continue;
      if(x2 >= w) x2 = w - 1;
      if(y1 < 0) y1 = 0;
      if(x1 < 0) x1 = 0;
      if(y2 >= h) y2 = h - 1;
      if(y2 == y1 && y2 < h - 1) y2++;
      g_cv.FillRectangle(x1, y1, x2, y2, ColorToARGB(g_cr[i].c, g_cr[i].a));
   }
   g_cv.FontSet("Arial", -80);
   for(int i = 0; i < g_ctn; i++)
   {
      int cx = left + g_ct[i].col * (colW + gap);
      int x = cx + (int)MathRound(g_ct[i].f * colW);
      int y = g_ct[i].hdr ? 4 : PriceToY(g_ct[i].p) - 6;
      if(y < 0 || y >= h - 10 || x >= w) continue;
      if(g_ct[i].right) g_cv.TextOut(x - 3, y, g_ct[i].s, ColorToARGB(g_ct[i].c, 255), TA_RIGHT);
      else              g_cv.TextOut(x + 3, y, g_ct[i].s, ColorToARGB(g_ct[i].c, 255), TA_LEFT);
   }
}

void LabelTop(int col, const double &arr[], double tot, bool buyers, double mx)
{
   if(tot <= 0 || mx <= 0) return;
   bool used[];
   ArrayResize(used, g_nb);
   ArrayInitialize(used, false);
   for(int k = 0; k < 3; k++)
   {
      int best = -1; double bv = 0;
      for(int i = 0; i < g_nb; i++) if(!used[i] && arr[i] > bv) { bv = arr[i]; best = i; }
      if(best < 0) break;
      for(int j = IMax(0, best - 4); j <= IMin(g_nb - 1, best + 4); j++) used[j] = true;
      double r = bv / mx;
      string t = DoubleToString(100.0 * bv / tot, 1) + "%";
      if(buyers) TextCol(col, 0.5 + 0.5 * r, BinPrice(best), t, InpBuyColor, false, false);
      else       TextCol(col, 0.5 - 0.5 * r, BinPrice(best), t, InpSellColor, false, true);
   }
}

void DrawPendingEst(double px)
{
   int col = g_ncols++;
   double mx = 0, tb = 0, ts = 0;
   for(int i = 0; i < g_nb; i++) { mx = MathMax(mx, MathMax(g_buy[i], g_sell[i])); tb += g_buy[i]; ts += g_sell[i]; }
   TextCol(col, 0.0, 0, "PENDING ORDERS (EST.)   SELL | BUY", clrSilver, true, false);
   if(mx <= 0) return;
   for(int i = 0; i < g_nb; i++)
   {
      double p = BinPrice(i), rb = g_buy[i] / mx, rs = g_sell[i] / mx;
      if(rb >= InpMinShow) FillCol(col, p - g_bin * 0.45, p + g_bin * 0.45, 0.5, 0.5 + 0.5 * rb, InpBuyColor, 0.30 + 0.60 * rb);
      if(rs >= InpMinShow) FillCol(col, p - g_bin * 0.45, p + g_bin * 0.45, 0.5 - 0.5 * rs, 0.5, InpSellColor, 0.30 + 0.60 * rs);
   }
   FillCol(col, g_lo, g_lo + g_nb * g_bin, 0.5, 0.5, clrGray, 0.6);
   LabelTop(col, g_buy, tb + ts, true, mx);
   LabelTop(col, g_sell, tb + ts, false, mx);
}

// biggest OANDA bucket of one order type; returns % and the price
double OaBiggest(bool longSide, bool below, double px, double &price)
{
   double best = 0; price = 0;
   for(int i = 0; i < ArraySize(g_oaP); i++)
   {
      double p = g_oaP[i] + g_oaShift;
      if(below != (p < px)) continue;
      double v = longSide ? g_oaL[i] : g_oaS[i];
      if(v > best) { best = v; price = p; }
   }
   return best;
}

void DrawPendingReal(double px)
{
   int col = g_ncols++;
   if(!g_oaOk) { TextCol(col, 0.0, 0, "PENDING REAL (OANDA): start OANDA feeder EA", clrDimGray, true, false); return; }
   double mx = 0;
   for(int i = 0; i < ArraySize(g_oaP); i++) mx = MathMax(mx, MathMax(g_oaL[i], g_oaS[i]));
   bool stale = (TimeGMT() - g_oaTime) > InpStaleMin * 60;
   MqlDateTime dt; TimeToStruct(g_oaTime, dt);
   TextCol(col, 0.0, 0, StringFormat("PENDING REAL - OANDA %02d:%02d GMT%s   SELL | BUY", dt.hour, dt.min, stale ? " (old)" : ""), clrSilver, true, false);
   if(mx <= 0) return;
   double hw = MathMax(g_oaWidth, _Point) * 0.45;
   double a = stale ? 0.35 : 0.85;
   double lo = g_lo, hi = g_lo + g_nb * g_bin;
   for(int i = 0; i < ArraySize(g_oaP); i++)
   {
      double p = g_oaP[i] + g_oaShift;
      if(p < lo || p > hi) continue;
      double rl = g_oaL[i] / mx, rs = g_oaS[i] / mx;
      if(rl > 0.02) FillCol(col, p - hw, p + hw, 0.5, 0.5 + 0.5 * rl, InpBuyColor, a);
      if(rs > 0.02) FillCol(col, p - hw, p + hw, 0.5 - 0.5 * rs, 0.5, InpSellColor, a);
   }
   FillCol(col, lo, hi, 0.5, 0.5, clrGray, 0.6);
   double pr = 0, v = 0;
   v = OaBiggest(true, true, px, pr);   if(v > 0) TextCol(col, 0.5 + 0.5 * v / mx, pr, "BUY LMT " + DoubleToString(v, 1) + "%", InpBuyColor, false, false);
   v = OaBiggest(true, false, px, pr);  if(v > 0) TextCol(col, 0.5 + 0.5 * v / mx, pr, "BUY STP " + DoubleToString(v, 1) + "%", InpBuyColor, false, false);
   v = OaBiggest(false, false, px, pr); if(v > 0) TextCol(col, 0.5 - 0.5 * v / mx, pr, "SELL LMT " + DoubleToString(v, 1) + "%", InpSellColor, false, true);
   v = OaBiggest(false, true, px, pr);  if(v > 0) TextCol(col, 0.5 - 0.5 * v / mx, pr, "SELL STP " + DoubleToString(v, 1) + "%", InpSellColor, false, true);
}

void DrawDomCol()
{
   int col = g_ncols++;
   TextCol(col, 0.0, 0, "BROKER DOM (live)   SELL | BUY", clrSilver, true, false);
   double mx = 0;
   for(int i = 0; i < ArraySize(g_domV); i++) mx = MathMax(mx, g_domV[i]);
   if(mx <= 0) return;
   double hw = MathMax(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE), _Point) * 0.5;
   for(int i = 0; i < ArraySize(g_domV); i++)
   {
      double r = g_domV[i] / mx;
      bool sell = (g_domT[i] == BOOK_TYPE_SELL || g_domT[i] == BOOK_TYPE_SELL_MARKET);
      if(sell) FillCol(col, g_domP[i] - hw, g_domP[i] + hw, 0.5 - 0.5 * r, 0.5, InpSellColor, 0.85);
      else     FillCol(col, g_domP[i] - hw, g_domP[i] + hw, 0.5, 0.5 + 0.5 * r, InpBuyColor, 0.85);
   }
}

void DrawHeatmap()
{
   int n = ArraySize(g_lvP);
   double mx = 0;
   for(int i = 0; i < n; i++) mx = MathMax(mx, g_lvW[i]);
   if(mx <= 0) return;
   double hh = g_bin * 0.5;
   for(int i = 0; i < n; i++)
   {
      double r = g_lvW[i] / mx;
      if(r < 0.08) continue;
      datetime t1 = g_t[g_lvB[i]];
      datetime t2 = (g_lvE[i] >= 0) ? g_t[g_lvE[i]] : FT(1);
      color c = (g_lvSide[i] == 1) ? InpBuyColor : InpSellColor;
      Fill(t1, g_lvP[i] - hh, t2, g_lvP[i] + hh, c, (g_lvE[i] >= 0 ? 0.10 : 0.22) + 0.5 * r);
      if(g_lvE[i] >= 0 && g_lvRun[i] && r >= 0.35)
         Txt(g_t[g_lvE[i]], g_lvP[i], "STOP RUN", c, 6, g_lvSide[i] == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
   }
}

void DrawOptions()
{
   if(StringLen(InpOptionLevels) == 0) return;
   string items[];
   int n = StringSplit(InpOptionLevels, ',', items);
   datetime t1 = g_t[IMax(g_start, g_total - 48)];
   for(int i = 0; i < n; i++)
   {
      string it = items[i];
      StringTrimLeft(it); StringTrimRight(it);
      string kv[];
      if(StringSplit(it, ':', kv) < 1) continue;
      double p = StringToDouble(kv[0]);
      if(p <= 0) continue;
      string sz = (ArraySize(kv) > 1) ? kv[1] : "";
      HL(t1, FT(2), p, clrMediumOrchid, STYLE_DASHDOTDOT, 2);
      Txt(t1, p, "OPTION EXPIRY " + Px(p) + "  " + sz + "  (10am NY cut magnet)", clrMediumOrchid, 7, ANCHOR_LEFT_LOWER);
   }
}

void DrawMap()
{
   ObjectsDeleteAll(0, PFX + "o");
   g_obj = 0;
   g_rn = 0;
   if(g_total < 50 || g_nb <= 0) return;
   int last = g_total - 1;
   double px = g_c[last];
   g_crn = 0; g_ctn = 0; g_ncols = 0;
   if(On(T_MAP))              DrawPendingEst(px);
   if(On(T_OANDA))            DrawPendingReal(px);
   if(On(T_DOM) && g_domHas)  DrawDomCol();

   if(On(T_PROF) && g_poc >= 0)
   {
      double mx = g_vol[g_poc];
      datetime t0 = g_t[g_start];
      int span = InpHistBars * 2;
      for(int i = 0; i < g_nb; i++)
      {
         if(g_vol[i] <= 0) continue;
         double r = g_vol[i] / mx;
         int len = IMax(1, (int)MathRound(r * span));
         bool inVA = (i >= g_val && i <= g_vah);
         double p = BinPrice(i);
         Box(t0, p - g_bin * 0.45, g_t[IMin(g_start + len, last)], p + g_bin * 0.45, InpProfColor, inVA ? 0.55 : 0.30);
      }
      HL(t0, FT(1), BinPrice(g_poc), InpPOCColor, STYLE_SOLID, 2);
      HL(t0, FT(1), BinPrice(g_vah), InpProfColor, STYLE_DASH, 1);
      HL(t0, FT(1), BinPrice(g_val), InpProfColor, STYLE_DASH, 1);
      Txt(t0, BinPrice(g_poc), "POC " + Px(BinPrice(g_poc)), InpPOCColor, 7, ANCHOR_RIGHT);
      Txt(t0, BinPrice(g_vah), "VAH " + Px(BinPrice(g_vah)), InpProfColor, 7, ANCHOR_RIGHT);
      Txt(t0, BinPrice(g_val), "VAL " + Px(BinPrice(g_val)), InpProfColor, 7, ANCHOR_RIGHT);
   }

   if(On(T_LVL)) DrawTopLevels(px);
   if(On(T_HEAT)) DrawHeatmap();
   if(On(T_OPT))  DrawOptions();
   Render();
   // keep buttons and panel above the freshly drawn chart objects
   ObjectsDeleteAll(0, PFX + "D_");
   g_prevRows = 0;
   ObjectsDeleteAll(0, PFX + "B_");
   DrawButtons();
}

// real OANDA % at a price (0 if no snapshot / no bucket)
double OandaAt(double p, bool longSide)
{
   if(!g_oaOk) return 0;
   double hw = MathMax(g_oaWidth, _Point) * 0.5;
   for(int i = 0; i < ArraySize(g_oaP); i++)
      if(MathAbs(g_oaP[i] + g_oaShift - p) <= hw) return longSide ? g_oaL[i] : g_oaS[i];
   return 0;
}

// biggest hidden-order clusters of one side: indices sorted by size
int HiddenTop(bool buyers, int &idx[], int maxN)
{
   ArrayResize(idx, 0);
   bool used[];
   ArrayResize(used, g_nb);
   ArrayInitialize(used, false);
   int n = 0;
   for(int k = 0; k < maxN; k++)
   {
      int best = -1; double bv = 0;
      for(int i = 0; i < g_nb; i++)
      {
         if(used[i]) continue;
         double v = buyers ? g_buy[i] : g_sell[i];
         if(v > bv) { bv = v; best = i; }
      }
      if(best < 0 || bv <= 0) break;
      for(int j = IMax(0, best - 3); j <= IMin(g_nb - 1, best + 3); j++) used[j] = true;
      ArrayResize(idx, n + 1);
      idx[n++] = best;
   }
   return n;
}

string HiddenWhat(bool buyers, double p, double px)
{
   return buyers ? (p > px ? "BUY STOPS" : "BUY LIMITS") : (p < px ? "SELL STOPS" : "SELL LIMITS");
}

// HIDDEN ORDERS: every big resting cluster with its values
//   score  = size vs the biggest cluster (0-100)
//   x avg  = size vs the average price row
//   share  = % of all estimated orders of that side
//   why    = what creates it (swing / equal highs-lows / PDH-PDL / round number / stops model / HVN)
//   OANDA  = real % of OANDA client orders at that price (if the feeder runs)
void DrawTopLevels(double px)
{
   double mxAll = 0, sum = 0; int cnt = 0;
   for(int i = 0; i < g_nb; i++)
   {
      mxAll = MathMax(mxAll, MathMax(g_buy[i], g_sell[i]));
      if(g_buy[i] > 0)  { sum += g_buy[i];  cnt++; }
      if(g_sell[i] > 0) { sum += g_sell[i]; cnt++; }
   }
   if(mxAll <= 0 || cnt == 0) return;
   double avg = sum / cnt;
   datetime t1 = g_t[IMax(g_start, g_total - 80)];
   for(int side = 0; side < 2; side++)
   {
      bool buyers = (side == 0);
      double tot = 0;
      for(int i = 0; i < g_nb; i++) tot += buyers ? g_buy[i] : g_sell[i];
      int idx[];
      int n = HiddenTop(buyers, idx, InpTopLevels);
      for(int k = 0; k < n; k++)
      {
         int b = idx[k];
         double v = buyers ? g_buy[b] : g_sell[b];
         double p = BinPrice(b);
         color c = buyers ? InpBuyColor : InpSellColor;
         string lbl = StringFormat("%s %s | score %.0f | %.1fx avg | %.1f%% | %s", HiddenWhat(buyers, p, px), Px(p),
                                   100.0 * v / mxAll, v / avg, 100.0 * v / tot, Reasons(buyers ? g_rb[b] : g_rs[b]));
         double oa = OandaAt(p, buyers);
         if(oa > 0) lbl += StringFormat("| OANDA %.1f%%", oa);
         HL(t1, FT(1), p, c, k == 0 ? STYLE_DASH : STYLE_DOT, k == 0 ? 2 : 1);
         Txt(t1, p, lbl, c, 7, ANCHOR_LEFT_LOWER);
      }
   }
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string GVName(int i) { return PFX + "v3_" + IntegerToString(ChartID()) + "_" + IntegerToString(i); }

void LoadStates()
{
   for(int i = 0; i < NBTN; i++)
   {
      string n = GVName(i);
      g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : true;
   }
}

void SaveStates() { for(int i = 0; i < NBTN; i++) GlobalVariableSet(GVName(i), g_on[i] ? 1.0 : 0.0); }


// split long values onto extra lines so the panel can stay narrow
void WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[];
   int n = 0;
   for(int i = 0; i < g_dn; i++)
   {
      string key = g_dk[i], val = g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (i > 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1);
         k[n] = key; v[n] = part; c[n] = g_dc[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(g_dk, n); ArrayResize(g_dv, n); ArrayResize(g_dc, n);
   for(int i = 0; i < n; i++) { g_dk[i] = k[i]; g_dv[i] = v[i]; g_dc[i] = c[i]; }
   g_dn = n;
}

int PanelX() { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - InpPanelW - 10; }

void DrawButtons()
{
   int cols = InpPanelRight ? IMax(1, InpBtnCols) : NBTN;
   int bw   = InpPanelRight ? (InpPanelW - 2 * (cols - 1)) / cols : 80;
   int x0   = InpPanelRight ? PanelX() : InpBtnX;
   int y0   = InpPanelRight ? InpPanelY : InpBtnY;
   int vi = 0;
   for(int i = 0; i < NBTN; i++)
   {
      string n = PFX + "B_" + IntegerToString(i);
      if(!BtnShown(i)) { ObjectDelete(0, n); continue; }
      int pos = vi++;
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
      ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x0 + (pos % cols) * (bw + 2));
      ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y0 + (pos / cols) * 20);
      ObjectSetInteger(0, n, OBJPROP_XSIZE, bw);
      ObjectSetInteger(0, n, OBJPROP_YSIZE, 18);
      ObjectSetString(0, n, OBJPROP_TEXT, g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, g_btnTip[i]);
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, g_on[i] ? C'110,70,20' : C'45,45,55');
      ObjectSetInteger(0, n, OBJPROP_COLOR, g_on[i] ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void AddRow(string k, string v, color c)
{
   ArrayResize(g_dk, g_dn + 1); ArrayResize(g_dv, g_dn + 1); ArrayResize(g_dc, g_dn + 1);
   g_dk[g_dn] = k; g_dv[g_dn] = v; g_dc[g_dn] = c; g_dn++;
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
   int pg = Hub_Active();
   bool showFlow = (pg < 0 || pg == 4), showPend = (pg < 0 || pg == 5);
   if(!On(T_DASH) || g_nb <= 0 || (!showFlow && !showPend))
   {
      ObjectsDeleteAll(0, PFX + "D_");
      g_prevRows = 0;
      return;
   }
   g_dn = 0;
   color txt = C'200,205,215';
   string src = "ESTIMATED (no server)";
   if(g_domHas) src = "BROKER DOM + estimate";
   else if(g_oaOk) src = "OANDA BOOK + estimate";
   AddRow(pg == 4 ? "ORDER FLOW" : (pg == 5 ? "PENDING / HIDDEN ORDERS" : "ORDER FLOW / LIQUIDITY MAP"), "", clrGold);
   AddRow("Data", src, txt);
   if(showPend)
   {
      // estimated pending orders by type, within 3 ATR of price
      double bl = 0, bs = 0, sl = 0, ss = 0;
      for(int i = 0; i < g_nb; i++)
      {
         double p = BinPrice(i);
         if(MathAbs(p - px) > 3 * g_atr) continue;
         if(p < px) { bl += g_buy[i]; ss += g_sell[i]; } else { bs += g_buy[i]; sl += g_sell[i]; }
      }
      double tot = bl + bs + sl + ss;
      if(tot > 0)
      {
         AddRow("PENDING (EST.)", "within 3 ATR of price", clrGold);
         AddRow(" Buy limits  below", StringFormat("%.0f%%", 100 * bl / tot), InpBuyColor);
         AddRow(" Buy stops   above", StringFormat("%.0f%%", 100 * bs / tot), InpBuyColor);
         AddRow(" Sell limits above", StringFormat("%.0f%%", 100 * sl / tot), InpSellColor);
         AddRow(" Sell stops  below", StringFormat("%.0f%%", 100 * ss / tot), InpSellColor);
         AddRow(" TOTAL buy / sell", StringFormat("%.0f%% / %.0f%%", 100 * (bl + bs) / tot, 100 * (sl + ss) / tot),
                (bl + bs) >= (sl + ss) ? InpBuyColor : InpSellColor);
      }
   }
   if(showPend)
   {
      // hidden orders: biggest clusters above and below price with their values
      double mxAll = 0;
      for(int i = 0; i < g_nb; i++) mxAll = MathMax(mxAll, MathMax(g_buy[i], g_sell[i]));
      if(mxAll > 0)
      {
         AddRow("HIDDEN ORDERS", "price | type | score", clrGold);
         for(int side = 0; side < 2; side++)
         {
            int idx[];
            int n = HiddenTop(side == 0, idx, 3);
            for(int k = 0; k < n; k++)
            {
               double p = BinPrice(idx[k]);
               double v = (side == 0) ? g_buy[idx[k]] : g_sell[idx[k]];
               AddRow(" " + Px(p), HiddenWhat(side == 0, p, px) + StringFormat("  %.0f", 100.0 * v / mxAll),
                      side == 0 ? InpBuyColor : InpSellColor);
            }
         }
      }
   }
   double imb = Imbalance(px, 2.0);
   double bp = 50.0 * (1 + imb);
   if(showPend)
   {
   AddRow("Est. buy/sell", StringFormat("%.0f%% / %.0f%%  (within 2 ATR)", bp, 100 - bp), imb > 0.1 ? InpBuyColor : (imb < -0.1 ? InpSellColor : txt));
   int bw = StrongestNear(true, px), sw = StrongestNear(false, px);
   AddRow("Biggest buyers", bw >= 0 ? Px(BinPrice(bw)) + "  " + (BinPrice(bw) > px ? "(buy stops)" : "(buy limits)") : "-", InpBuyColor);
   AddRow("Biggest sellers", sw >= 0 ? Px(BinPrice(sw)) + "  " + (BinPrice(sw) < px ? "(sell stops)" : "(sell limits)") : "-", InpSellColor);
   }
   double tv = g_buyVolWin + g_sellVolWin;
   if(showFlow)
   {
   AddRow("Delta (window)", tv > 0 ? StringFormat("%+.1f%%  buy %.0f%%", 100.0 * g_deltaWin / tv, 100.0 * g_buyVolWin / tv) : "-", g_deltaWin >= 0 ? InpBuyColor : InpSellColor);
   if(g_tkN > 0)
   {
      double tt = g_tkBuy + g_tkSell, t1 = g_tkBuy1 + g_tkSell1;
      AddRow(g_tkReal ? "Real trade flow" : "Tick flow " + IntegerToString(InpTickHours) + "h",
             StringFormat("buy %.0f%% / sell %.0f%%  (%d ticks)", 100.0 * g_tkBuy / tt, 100.0 * g_tkSell / tt, g_tkN),
             g_tkBuy >= g_tkSell ? InpBuyColor : InpSellColor);
      if(t1 > 0) AddRow("Tick flow 1h", StringFormat("buy %.0f%% / sell %.0f%%", 100.0 * g_tkBuy1 / t1, 100.0 * g_tkSell1 / t1),
                        g_tkBuy1 >= g_tkSell1 ? InpBuyColor : InpSellColor);
   }
   if(g_poc >= 0)
   {
      AddRow("POC", Px(BinPrice(g_poc)), InpPOCColor);
      AddRow("VAH / VAL", Px(BinPrice(g_vah)) + " / " + Px(BinPrice(g_val)), txt);
      string loc = (px > BinPrice(g_vah)) ? "ABOVE value" : (px < BinPrice(g_val) ? "BELOW value" : "INSIDE value");
      AddRow("Price vs value", loc, txt);
   }
   if(StringLen(InpOptionLevels) > 0) AddRow("Option expiries", InpOptionLevels, clrMediumOrchid);
   }
   if(showPend)
   {
   if(g_oaOk)
   {
      double lb = 0, sb = 0, la = 0, sa = 0;
      for(int i = 0; i < ArraySize(g_oaP); i++)
      {
         double p = g_oaP[i] + g_oaShift;
         if(p < px) { lb += g_oaL[i]; sb += g_oaS[i]; } else { la += g_oaL[i]; sa += g_oaS[i]; }
      }
      double pr = 0;
      AddRow("PENDING (OANDA REAL)", "% of client orders, " + TimeToString(g_oaTime, TIME_MINUTES) + " GMT", clrGold);
      OaBiggest(true, true, px, pr);
      AddRow(" Buy limits  below", StringFormat("%.1f%%  max @ %s", lb, Px(pr)), InpBuyColor);
      OaBiggest(true, false, px, pr);
      AddRow(" Buy stops   above", StringFormat("%.1f%%  max @ %s", la, Px(pr)), InpBuyColor);
      OaBiggest(false, false, px, pr);
      AddRow(" Sell limits above", StringFormat("%.1f%%  max @ %s", sa, Px(pr)), InpSellColor);
      OaBiggest(false, true, px, pr);
      AddRow(" Sell stops  below", StringFormat("%.1f%%  max @ %s", sb, Px(pr)), InpSellColor);
      double tb = lb + la, ts = sb + sa;
      if(tb + ts > 0)
         AddRow(" TOTAL buy / sell", StringFormat("%.0f%% / %.0f%%", 100 * tb / (tb + ts), 100 * ts / (tb + ts)), tb >= ts ? InpBuyColor : InpSellColor);
   }
   else AddRow("OANDA", "run OANDA_OrderBook_Feeder EA", clrDimGray);
   if(g_mfOk)
   {
      if(g_mfPosL + g_mfPosS > 0) AddRow("Retail traders", StringFormat("%.0f buyers / %.0f sellers", g_mfPosL, g_mfPosS), txt);
      AddRow("Retail % / lots", StringFormat("%.0f%% / %.0f%%   %.0f / %.0f lots", g_mfLong, g_mfShort, g_mfVolL, g_mfVolS),
             g_mfLong >= 60 ? InpSellColor : (g_mfShort >= 60 ? InpBuyColor : txt));
      if(g_mfAvgL > 0) AddRow("Retail avg entry", "long " + Px(g_mfAvgL) + " / short " + Px(g_mfAvgS), txt);
   }
   else AddRow("Myfxbook", "run SmartMoney_Data_Feeder EA", clrDimGray);
   }
   AddRow("Broker DOM", g_domHas ? "LIVE" : (g_domSub ? "subscribed, empty" : "not provided by broker"), g_domHas ? InpBuyColor : clrDimGray);
   AddRow("Note", "estimates = relative score, not lots", clrDimGray);

   int bcols = IMax(1, InpBtnCols);
   int rows = InpPanelRight ? (BtnCount() + bcols - 1) / bcols : 1;
   int rh = InpFontSize + 7, W = InpPanelRight ? InpPanelW : 380;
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
      if(i == 0) { Lbl(kn, x + 10, yy, g_dk[i], g_dc[i], InpFontSize + 1); Lbl(vn, x + 10, yy, " ", txt, InpFontSize); }
      else       { Lbl(kn, x + 10, yy, g_dk[i], C'140,150,170', InpFontSize); Lbl(vn, x + vx, yy, g_dv[i], g_dc[i], InpFontSize); }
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
   SetIndexBuffer(BUF0 + 0, BufBuyWall,  INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 1, BufSellWall, INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 2, BufImb,      INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 3, BufCD,       INDICATOR_DATA);
   for(int i = 0; i < 4; i++) PlotIndexSetDouble(BUF0 + i, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   IndicatorSetString(INDICATOR_SHORTNAME, "OrderFlow Liquidity Map");
   ChartSetInteger(0, CHART_SHIFT, true);
   ChartSetDouble(0, CHART_SHIFT_SIZE, 45.0);
   LoadStates();
   DrawButtons();
   if(InpUseDOM && SymbolInfoInteger(_Symbol, SYMBOL_TICKS_BOOKDEPTH) > 0) g_domSub = MarketBookAdd(_Symbol);
   EventSetTimer(30);
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   if(g_domSub) MarketBookRelease(_Symbol);
   if(g_cvOk) g_cv.Destroy();
   ObjectsDeleteAll(0, PFX);
   ChartRedraw();
}

void OnTimer()
{
   if(g_total <= 0) return;
   LoadMyfx();
   if(InpUseOanda)
   {
      datetime before = g_oaTime;
      bool wasOk = g_oaOk;
      LoadOanda();
      if(g_oaOk != wasOk || g_oaTime != before) DrawMap();
   }
   DrawPanel(g_c[g_total - 1]);
   ChartRedraw();
}

void OnBookEvent(const string &symbol)
{
   if(symbol != _Symbol || !InpUseDOM) return;
   MqlBookInfo book[];
   if(!MarketBookGet(_Symbol, book)) return;
   int n = ArraySize(book);
   ArrayResize(g_domP, n); ArrayResize(g_domV, n); ArrayResize(g_domT, n);
   for(int i = 0; i < n; i++)
   {
      g_domP[i] = book[i].price;
      g_domV[i] = (book[i].volume_real > 0) ? book[i].volume_real : (double)book[i].volume;
      g_domT[i] = (int)book[i].type;
   }
   g_domHas = (n > 0);
   ulong now = GetTickCount64();
   if(now - g_domLastDraw > 1000 && g_total > 0)
   {
      g_domLastDraw = now;
      DrawMap();
      DrawPanel(g_c[g_total - 1]);
      ChartRedraw();
   }
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && g_total > 0)
   {
      Render();
      DrawButtons();
      DrawPanel(g_c[g_total - 1]);
      ChartRedraw();
      return;
   }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= NBTN) return;
   g_on[i] = !g_on[i];
   SaveStates();
   DrawButtons();
   if(g_total > 0) { DrawMap(); DrawPanel(g_c[g_total - 1]); }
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
   if(rates_total < InpPivotSlow * 2 + 60) return(0);
   if(time[rates_total - 1] != g_lastBar || prev_calculated == 0)
   {
      if(prev_calculated == 0)
      {
         ArrayInitialize(BufBuyWall, EMPTY_VALUE);
         ArrayInitialize(BufSellWall, EMPTY_VALUE);
         ArrayInitialize(BufImb, EMPTY_VALUE);
      }
      g_lastBar = time[rates_total - 1];
      g_total = rates_total;
      ArrayCopy(g_o, open); ArrayCopy(g_h, high); ArrayCopy(g_l, low);
      ArrayCopy(g_c, close); ArrayCopy(g_t, time); ArrayCopy(g_v, tick_volume);
      Compute();
      if(InpUseOanda) LoadOanda();
      DrawMap();
   }
   else if(g_total == rates_total)
   {
      g_c[rates_total - 1] = close[rates_total - 1];
   }
   if(GetTickCount64() - g_lastRender > 300) Render();
   DrawButtons();
   DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+

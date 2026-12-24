//+------------------------------------------------------------------+
//|                                       SMC_ICT_Structure_Pro.mq5  |
//|            Smart Money Concepts / ICT  -  Professional Suite v2  |
//|                                                                  |
//|  Every module has its own ON/OFF button on the chart.            |
//|                                                                  |
//|  STRUCTURE : swing + internal BOS / CHoCH, HH/HL/LH/LL,          |
//|              failed breaks (trap) vs successful breaks           |
//|  POIs      : Bull/Bear OB, Breaker, Mitigation Block, FVG + CE,  |
//|              IFVG, HTF FVG                                       |
//|  LIQUIDITY : BSL/SSL, EQH/EQL, sweeps (SFP), PDH/PDL, PWH/PWL    |
//|  FIBONACCI : dealing range, Premium/Discount, OTE, extensions    |
//|  TIME      : Asia / Frankfurt / London / Lull / NY / Late NY     |
//|  PATTERNS  : Double Top/Bottom, H&S, Inverse H&S, Rising/Falling |
//|              Wedge - confirmation, target, stop, success/fail    |
//|  ICT MODEL : HTF POI + liquidity grab (or failed swing) + BOS    |
//|              with displacement + FVG + RR + session + SMT        |
//|              -> IOFED limit entry, trade box, graded A+/A/B      |
//|  SMT       : divergence vs a correlated symbol                   |
//|  DASHBOARD : 2 pages (market / ICT checklist + statistics)       |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "3.00"
#property description "SMC / ICT Structure Pro v2 - toggle buttons, patterns, ICT Model 1, SMT, sessions, statistics"
#property indicator_chart_window
#property indicator_buffers 3
#property indicator_plots   3

#property indicator_label1  "ICT Model Buy"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrLime
#property indicator_width1  3

#property indicator_label2  "ICT Model Sell"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  3

#property indicator_label3  "Swing Trend"
#property indicator_type3   DRAW_NONE

#include <Canvas\Canvas.mqh>

//==================================================================
// ENUMS / INPUTS
//==================================================================
enum ENUM_TZMODE
{
   TZ_NY7    = 0,   // Broker time = New York + 7 (most GMT+2/+3 brokers)
   TZ_MANUAL = 1,   // Manual: server hour minus New York hour
   TZ_AUTO   = 2    // Auto: broker GMT offset + US daylight saving
};

input group "=== Market Structure ==="
input int    InpSwingLen      = 10;    // Swing structure pivot length
input int    InpInternalLen   = 3;     // Internal structure pivot length
input int    InpLookback      = 1000;  // Bars to analyse

input group "=== Success / Failure Rules ==="
input int    InpFailBars      = 5;     // Close back inside within N bars = FAILED break (trap)
input double InpFollowATR     = 1.0;   // Follow-through x ATR = SUCCESS
input int    InpEvalBars      = 30;    // Bars to resolve a break / sweep

input group "=== Zones (OB / Breaker / MB / FVG) ==="
input bool   InpOBInternal    = true;  // Create OBs from internal breaks too
input bool   InpOBUseBody     = false; // OB = candle body (false = full wick)
input double InpFVGMinATR     = 0.25;  // Minimum FVG size x ATR
input int    InpMaxZones      = 3;     // Max zones per type (nearest to price)
input double InpProxATR       = 10.0;  // Only show zones within N x ATR of price
input bool   InpShowUsed      = true;  // Show recently respected zones (ended boxes with check mark)

input group "=== Liquidity ==="
input double InpEQTolATR      = 0.10;  // EQH / EQL tolerance x ATR
input int    InpMaxLiq        = 3;     // Max BSL / SSL lines per side

input group "=== Sessions (New York time) ==="
input ENUM_TZMODE InpTZMode   = TZ_NY7; // Broker time zone mode
input int    InpServerMinusNY = 7;     // Manual mode: server hour - NY hour
input int    InpSessDays      = 2;     // Days of sessions to draw (M1-H1 charts)
input bool   InpSessFill      = true;  // Fill session boxes
input int    InpAMDDays       = 3;     // AMD / Power of 3: days to draw
input int    InpAsiaS = 18;  input int InpAsiaE = 1;   // Asia range (start / end hour)
input int    InpFraS  = 2;   input int InpFraE  = 3;   // Frankfurt
input int    InpLonS  = 3;   input int InpLonE  = 5;   // London
input int    InpLulS  = 5;   input int InpLulE  = 7;   // London lull
input int    InpNYS   = 7;   input int InpNYE   = 11;  // New York
input int    InpLNYS  = 11;  input int InpLNYE  = 16;  // Late New York

input group "=== Higher Timeframes (auto-raised if not higher than chart) ==="
input ENUM_TIMEFRAMES InpHTF1 = PERIOD_H1;  // HTF 1 (POI, FVG, bias)
input ENUM_TIMEFRAMES InpHTF2 = PERIOD_H4;  // HTF 2
input ENUM_TIMEFRAMES InpHTF3 = PERIOD_D1;  // HTF 3
input int    InpHTFLen        = 5;     // HTF pivot length
input int    InpHTFBars       = 1000;  // HTF bars to load

input group "=== Chart Patterns ==="
input int    InpPatLen        = 5;     // Pattern pivot length (zigzag)
input double InpPatTolATR     = 0.5;   // Equal tops / shoulders tolerance x ATR
input double InpPatMinATR     = 1.5;   // Minimum pattern height x ATR
input int    InpPatExpiry     = 40;    // Bars to wait for neckline break
input int    InpMaxPat        = 4;     // Max patterns drawn

input group "=== ICT Model 1 ==="
input int    InpModelWindow   = 20;    // Sweep / failed swing must be within N bars of the BOS
input double InpDispATR       = 1.0;   // Displacement candle body >= x ATR
input double InpRR            = 2.0;   // Reward : Risk
input double InpSLBufATR      = 0.10;  // Stop buffer beyond sweep x ATR
input int    InpModelMin      = 4;     // Minimum checklist score (of 8)
input int    InpModelExpiry   = 30;    // Pending IOFED order expiry (bars)
input bool   InpModelNeedBias = false; // Require HTF 1 trend agreement
input int    InpMaxTrades     = 3;     // Trade boxes drawn

input group "=== SMT Divergence ==="
input string InpSMTSymbol     = "";    // Correlated symbol (e.g. XAGUSD, EURUSD, DXY) - empty = off
input bool   InpSMTInverse    = false; // Inverse correlation (e.g. DXY vs EURUSD/GOLD)

input group "=== Panel ==="
input int    InpBtnX          = 10;    // Buttons X
input int    InpBtnY          = 20;    // Buttons Y
input int    InpBtnW          = 72;    // Button width
input int    InpBtnPerRow     = 14;    // Buttons per row
input int    InpFontSize      = 8;     // Dashboard font size
input bool   InpPanelRight    = true;  // Dashboard on the right side of the chart
input int    InpPanelY        = 20;    // Dashboard Y (when on the right)
input int    InpPanelW        = 290;   // Panel + buttons width (right side)
input int    InpBtnCols       = 4;     // Button columns above the panel (right side)

input group "=== Alerts ==="
input bool   InpAlertPopup    = true;  // Popup
input bool   InpAlertPush     = false; // Push notification
input bool   InpAlertModel    = true;  // ICT Model setup / fill
input bool   InpAlertPattern  = true;  // Chart pattern confirmed
input bool   InpAlertStruct   = false; // Swing BOS / CHoCH / failed break
input bool   InpAlertSweep    = false; // Liquidity sweep

input group "=== Colors ==="
input color  InpBullColor     = C'38,166,154';   // Bullish
input color  InpBearColor     = C'239,83,80';    // Bearish
input color  InpFailColor     = clrDarkGray;     // Failed
input color  InpBreakerColor  = clrMediumOrchid; // Breaker
input color  InpMBColor       = clrSteelBlue;    // Mitigation block
input color  InpFVGBull       = clrDeepSkyBlue;  // Bull FVG
input color  InpFVGBear       = clrOrange;       // Bear FVG
input color  InpIFVGColor     = clrPlum;         // IFVG
input color  InpLiqColor      = clrGold;         // Liquidity
input color  InpFibColor      = clrGoldenrod;    // Fibonacci / OTE

//==================================================================
// CONSTANTS
//==================================================================
#define PFX       "SMCPRO_"
#define F_SWING    0
#define F_INTERNAL 1
#define F_LABELS   2
#define F_BULLOB   3
#define F_BEAROB   4
#define F_BREAKER  5
#define F_MB       6
#define F_BULLFVG  7
#define F_BEARFVG  8
#define F_IFVG     9
#define F_LIQ      10
#define F_EQ       11
#define F_SWEEP    12
#define F_PD       13
#define F_HTFFVG   14
#define F_PDH      15
#define F_FIB      16
#define F_OTE      17
#define F_SESS     18
#define F_SB       19
#define F_MODEL    20
#define F_SMT      21
#define F_AMD      22
#define F_MOPEN    23
#define F_PAT      24
#define F_FAILED   25
#define F_DASH     26
#define NF         27
#define B_ALLON    27
#define B_ALLOFF   28
#define B_PAGE     29
#define NB         30
#define NCHK       8

// method groups: 0 SMC, 1 ICT, 2 AMD, 3 PATTERNS, -1 common
string g_btnTxt[NB] = {"SWING","INTERNAL","HH/LL","BULL OB","BEAR OB","BREAKER","MITIG BLK",
                       "BULL FVG","BEAR FVG","IFVG","BSL/SSL","EQH/EQL","SWEEPS","PREM/DISC",
                       "HTF FVG","PDH/PWH","FIBO","OTE","SESSIONS","SILVER BULLET","ICT MODEL","SMT",
                       "AMD / PO3","MIDNIGHT OPEN","PATTERNS","FAILED","DASHBOARD","ALL ON","ALL OFF","DASH PAGE"};
bool   g_defOn[NF]   = {true,true,true,true,true,true,true,
                        true,true,true,true,false,true,false,
                        false,true,false,true,true,false,true,true,
                        true,true,true,true,true};
int    g_grp[NB]     = {0,0,0,0,0,0,0,
                        0,0,0,0,0,0,0,
                        1,1,1,1,1,1,1,1,
                        2,2,3,-1,-1,-1,-1,-1};
string g_btnTip[NB]  = {
 "Swing structure (pivot 10). BOS = trend continues, CHoCH = first break against the trend. A candle BODY close is required.",
 "Internal structure (pivot 3): the small BOS/CHoCH inside a swing leg. Earlier, but noisier.",
 "Swing labels: HH + HL = uptrend, LH + LL = downtrend.",
 "Bullish order block: last down candle before the up-move that broke structure. Buyers defend it on the first return.",
 "Bearish order block: last up candle before the down-move that broke structure.",
 "Breaker: an order block that FAILED (body close through it) and now works the other way.",
 "Mitigation block: block formed after a failure swing (HL / LH) - a continuation zone.",
 "Bullish fair value gap: 3-candle imbalance. Price often returns to its middle (CE dotted line) and continues.",
 "Bearish fair value gap.",
 "Inversion FVG: a gap that was closed through - it now acts in the opposite direction.",
 "Buy-side liquidity = stops above swing highs, sell-side liquidity = stops below swing lows. Price is drawn to them.",
 "Equal highs / lows: two stop pools at one price - favourite targets for stop runs.",
 "Liquidity sweep (SFP): wick through a swing and close back inside = stops taken, often a reversal.",
 "Premium (upper half of the range, look to sell) / Discount (lower half, look to buy).",
 "Unfilled fair value gaps of the higher timeframe - strong reaction zones.",
 "Previous day / week high and low - classic liquidity targets.",
 "Fibonacci of the dealing range with -0.272 / -0.618 / -1 extension targets.",
 "Optimal Trade Entry: the 0.62-0.79 retracement (0.705 sweet spot) of the dealing range.",
 "Trading sessions in New York time: Asia, Frankfurt, London, lull, New York, late New York.",
 "ICT Silver Bullet windows 03-04, 10-11, 14-15 NY: look for an FVG entry toward the nearest liquidity.",
 "ICT Model 1: liquidity grab -> BOS with displacement -> FVG -> IOFED limit entry. Graded with an 8-point checklist.",
 "SMT divergence against a correlated symbol (set it in the inputs, e.g. XAGUSD for gold).",
 "Power of 3: A = Accumulation (Asia range), M = Manipulation (Judas swing), D = Distribution (the real move).",
 "New York midnight open: ICT daily reference. Bullish days usually buy below it, bearish days sell above it.",
 "Double top/bottom, head & shoulders, wedges: confirmed on a neckline close, with stop and target.",
 "Also show FAILED setups (traps). Very useful to learn what did not work.",
 "Show / hide this method's dashboard.",
 "Switch every function of this method ON.",
 "Switch every function of this method OFF.",
 "Next dashboard page."};
string g_pageName[4] = {"DASH: SMC","DASH: ICT","DASH: AMD","DASH: PATTERNS"};
string g_sbName[3]   = {"SILVER BULLET 03-04 NY","SILVER BULLET 10-11 NY","SILVER BULLET 14-15 NY"};

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }     // standalone: no suite menu, everything visible
bool Hub_Visible(int m) { return true; }
#endif

string g_chkName[NCHK] = {"HTF POI / HTF FVG","Liquidity grab / failed swing","BOS + displacement",
                          "FVG formed (IOFED)","FVG in discount/premium","RR to liquidity OK",
                          "London / NY session","SMT divergence"};
string g_patName[6] = {"Double Top","Double Bottom","Head & Shoulders","Inv. Head & Shoulders","Rising Wedge","Falling Wedge"};
string g_sessName[6] = {"ASIA RANGE","FRANKFURT","LONDON","LONDON LULL","NEW YORK","LATE NEW YORK"};
color  g_sessClr[6]  = {C'120,110,200',C'220,200,90',C'60,170,150',C'140,190,140',C'220,90,110',C'230,140,170'};
ENUM_TIMEFRAMES g_ladder[9] = {PERIOD_M1,PERIOD_M5,PERIOD_M15,PERIOD_M30,PERIOD_H1,PERIOD_H4,PERIOD_D1,PERIOD_W1,PERIOD_MN1};

//==================================================================
// DATA TYPES
//==================================================================
struct SState
{
   int    hBar;  double hPrice; bool hBroken; bool hSwept; bool hasH; int hType;   // hType 1 HH, 2 LH
   int    lBar;  double lPrice; bool lBroken; bool lSwept; bool hasL; int lType;   // lType 1 LL, 2 HL
   int    trend;
   double trailTop; int trailTopBar;
   double trailBot; int trailBotBar;
};

struct SEvent
{
   int from; int brk; double level; double extreme;
   int dir;        // expected move direction
   int kind;       // 0 BOS, 1 CHoCH, 2 sweep
   bool internal;
   int result;     // 0 pending, 1 success, -1 failed
   int rbar;
};

struct SZone
{
   int bar; int created; double top; double bottom;
   int dir;        // original polarity
   int kind;       // 0 OB, 1 FVG, 2 Mitigation block
   bool internal;
   int state;      // 0 fresh, 1 touched, 2 flipped (breaker / IFVG), 3 dead
   bool touched; int tbar;
   int result;     // 0 pending, 1 respected, -1 failed
   int rbar; int brk; int endb;
};

struct SLiq
{
   int b1; int b2; int created; double price;
   int dir;        // +1 buy-side (highs), -1 sell-side (lows)
   int kind;       // 0 swing, 1 equal highs/lows
   bool swept; int sbar;
};

struct SLabel { int bar; double price; bool high; int t; };
struct SZZ    { int bar; double price; bool high; };

struct SPat
{
   int kind; int dir; int n; int pb[5]; double pp[5];
   int nb1; double np1; int nb2; double np2;      // break line (neckline / wedge side)
   int ob1; double op1; int ob2; double op2;      // other wedge line
   double height; double tgtFixed; double sl;
   int det; int state;   // 0 forming, 1 confirmed, 2 target hit, -1 stop hit, -2 invalidated, -3 expired
   int cbar; double entry; double tp; int rbar;
};

struct SSmt { int a; int b; int dir; double pa; double pb; };

struct SCand
{
   int dir; int brk; int ext; double extP; bool grab; bool fswing; bool disp; int expire; bool active;
};

struct STrade
{
   int dir; int setup; int ext; double extP; double entry; double sl; double tp;
   double fvgTop; double fvgBot; int fvgBar;
   bool grab; bool fswing;
   int fill; int state;  // 0 pending, 1 active, 2 TP, -1 SL, -2 expired, -3 missed
   int rbar; int grade; bool chk[NCHK];
};

struct SHFvg { datetime t0; datetime avail; datetime t1; double top; double bottom; int dir; };

struct SAmd                    // ICT Power of 3 for one New York trading day
{
   long   day;
   int    aS; int aE;          // A: accumulation (Asia range) bars
   double aHi; double aLo;
   int    moBar; double mo;    // midnight open
   int    mBar; double mPx;    // M: manipulation (Judas swing) bar and extreme
   int    mDir;                // +1 Asia low swept -> bullish day expected, -1 Asia high swept
   int    cBar;                // D: distribution confirmed
   int    eBar;                // last bar of the day
   int    state;               // 0 nothing, 3 Judas only, 1 confirmed, 2 success, -1 failed
};

//==================================================================
// GLOBALS
//==================================================================
double   BuyBuf[], SellBuf[], TrendBuf[];
double   g_o[], g_h[], g_l[], g_c[], g_atr[];
datetime g_t[];
int      g_total = 0, g_start = 0;

SState   g_sw, g_in;
SEvent   g_ev[];
SZone    g_z[];
SLiq     g_lq[];
SLabel   g_lb[];
SZZ      g_zz[];
SPat     g_pt[];
SSmt     g_smt[];
SCand    g_cd[];
STrade   g_tr[];
SHFvg    g_hf[];

int      g_lastSweepBull = -100000, g_lastSweepBear = -100000;
int      g_obj = 0;
datetime g_lastBarTime = 0;
bool     g_needRebuild = false;
int      g_retries = 0;
bool     g_on[NF];
int      g_page = 0;
int      g_prevRows = 0;
long     g_srvOff = 0;

ENUM_TIMEFRAMES g_htf[3];
bool     g_htfValid[3], g_htfOk[3];
datetime g_ht0[], g_ht1[], g_ht2[];
int      g_hr0[], g_hr1[], g_hr2[];
double   g_hTop0[], g_hBot0[], g_hTop1[], g_hBot1[], g_hTop2[], g_hBot2[];

bool     g_cmpOn = false, g_cmpOk = false;
double   g_cH[], g_cL[];

int st_bosS, st_bosF, st_chS, st_chF, st_swS, st_swF, st_obS, st_obF, st_fvS, st_fvF;
int st_patS[6], st_patF[6], st_mdS, st_mdF;
int st_amdS = 0, st_amdF = 0;
SAmd     g_amd[];
int      g_amdBias = 0;
bool     g_amdOk = false;
// per-bar history of every method (used by the suite's AI learning)
int      g_inTr[], g_htfB[], g_pdz[], g_amdB[], g_patB[], g_mdlB[];

string SYM_UP, SYM_DN, SYM_OK, SYM_X, SYM_DOT;

string g_dk[]; string g_dv[]; color g_dc[]; int g_dt[]; int g_dn = 0;

//==================================================================
// HELPERS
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

string Mark(int r) { return r == 1 ? SYM_OK : (r == -1 ? SYM_X : ""); }

color Blend(color c, double a)
{
   int bg = (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int ci = (int)c;
   int r  = (int)((bg & 0xFF)         + (((ci & 0xFF)         - (bg & 0xFF))         * a));
   int g  = (int)(((bg >> 8) & 0xFF)  + ((((ci >> 8) & 0xFF)  - ((bg >> 8) & 0xFF))  * a));
   int b  = (int)(((bg >> 16) & 0xFF) + ((((ci >> 16) & 0xFF) - ((bg >> 16) & 0xFF)) * a));
   return (color)(r | (g << 8) | (b << 16));
}

datetime FT(int bars)    { return g_t[g_total - 1] + (datetime)(PeriodSeconds() * bars); }
datetime BT(int b)       { return (b < g_total) ? g_t[b] : FT(b - (g_total - 1)); }
string   NewName()       { g_obj++; return PFX + "o" + IntegerToString(g_obj); }
string   Px(double p)    { return DoubleToString(p, _Digits); }
double   LineAt(int b1, double p1, int b2, double p2, int b) { return (b2 == b1) ? p1 : p1 + (p2 - p1) * (b - b1) / (double)(b2 - b1); }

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
   if(!Hub_Visible(0) && !Hub_Visible(1) && !Hub_Visible(2) && !Hub_Visible(3)) return;   // suite: silent while hidden
   if(InpAlertPopup) Alert(msg);
   if(InpAlertPush)  SendNotification(msg);
}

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
   g_cv.Update(true);
   g_lastRender = GetTickCount64();
}

// feature switched on AND its method visible in the suite (SOLO view shows one method)
bool On(int f)
{
   if(!g_on[f]) return false;
   int g = g_grp[f];
   return (g < 0) || Hub_Visible(g);
}

bool InScope(int f) { int a = Hub_Active(); return a < 0 || g_grp[f] == a; }

//==================================================================
// TIME / SESSIONS
//==================================================================
bool USDST(datetime utc)
{
   MqlDateTime d;
   TimeToStruct(utc, d);
   if(d.mon < 3 || d.mon > 11) return false;
   if(d.mon > 3 && d.mon < 11) return true;
   MqlDateTime f;
   f.year = d.year; f.mon = d.mon; f.day = 1; f.hour = 0; f.min = 0; f.sec = 0;
   datetime fd = StructToTime(f);
   MqlDateTime fs;
   TimeToStruct(fd, fs);
   int firstSun = 1 + (7 - fs.day_of_week) % 7;
   if(d.mon == 3) return d.day >= firstSun + 7;
   return d.day < firstSun;
}

datetime ToNY(datetime srv)
{
   if(InpTZMode == TZ_NY7)    return srv - 7 * 3600;
   if(InpTZMode == TZ_MANUAL) return srv - (datetime)(InpServerMinusNY * 3600);
   datetime utc = srv - (datetime)g_srvOff;
   return utc - (USDST(utc) ? 4 : 5) * 3600;
}

bool InHours(int h, int s, int e)
{
   if(s == e) return false;
   if(s < e) return (h >= s && h < e);
   return (h >= s || h < e);
}

int SessIndex(datetime srv)
{
   MqlDateTime dt;
   TimeToStruct(ToNY(srv), dt);
   int h = dt.hour;
   if(InHours(h, InpFraS,  InpFraE))  return 1;
   if(InHours(h, InpLonS,  InpLonE))  return 2;
   if(InHours(h, InpLulS,  InpLulE))  return 3;
   if(InHours(h, InpNYS,   InpNYE))   return 4;
   if(InHours(h, InpLNYS,  InpLNYE))  return 5;
   if(InHours(h, InpAsiaS, InpAsiaE)) return 0;
   return -1;
}

bool KillSession(datetime srv)
{
   if(PeriodSeconds() > 3600) return false;
   int s = SessIndex(srv);
   return (s == 1 || s == 2 || s == 4);
}

string SessHours(int k)
{
   int s = 0, e = 0;
   switch(k)
   {
      case 0: s = InpAsiaS; e = InpAsiaE; break;
      case 1: s = InpFraS;  e = InpFraE;  break;
      case 2: s = InpLonS;  e = InpLonE;  break;
      case 3: s = InpLulS;  e = InpLulE;  break;
      case 4: s = InpNYS;   e = InpNYE;   break;
      case 5: s = InpLNYS;  e = InpLNYE;  break;
   }
   return StringFormat("%02d:00-%02d:00 NY", s, e);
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
// HIGHER TIMEFRAMES
//==================================================================
ENUM_TIMEFRAMES ResolveHTF(int k)
{
   ENUM_TIMEFRAMES want = (k == 0) ? InpHTF1 : (k == 1 ? InpHTF2 : InpHTF3);
   if(want != PERIOD_CURRENT && PeriodSeconds(want) > PeriodSeconds()) return want;
   int ci = 0;
   for(int i = 0; i < 9; i++) if(PeriodSeconds(g_ladder[i]) <= PeriodSeconds()) ci = i;
   return g_ladder[IMin(ci + 1 + k, 8)];
}

bool ComputeHTF(ENUM_TIMEFRAMES tf, datetime &tt[], int &tr[], double &tTop[], double &tBot[])
{
   ArrayResize(tt, 0); ArrayResize(tr, 0); ArrayResize(tTop, 0); ArrayResize(tBot, 0);
   MqlRates r[];
   int len = InpHTFLen;
   int n = CopyRates(_Symbol, tf, 0, InpHTFBars, r);
   if(n < len * 2 + 5) return false;
   ArrayResize(tt, n); ArrayResize(tr, n); ArrayResize(tTop, n); ArrayResize(tBot, n);
   double hP = 0, lP = 0, top = r[0].high, bot = r[0].low;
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
         if(ph) { hP = r[p].high; hasH = true; hB = false; top = r[p].high; }
         if(pl) { lP = r[p].low;  hasL = true; lB = false; bot = r[p].low; }
      }
      top = MathMax(top, r[b].high);
      bot = MathMin(bot, r[b].low);
      if(b < n - 1)
      {
         if(hasH && !hB && r[b].close > hP) { trend = 1;  hB = true; }
         if(hasL && !lB && r[b].close < lP) { trend = -1; lB = true; }
      }
      tr[b] = trend; tTop[b] = top; tBot[b] = bot;
   }
   return true;
}

bool ComputeHTFFVG(ENUM_TIMEFRAMES tf)
{
   ArrayResize(g_hf, 0);
   MqlRates r[];
   int n = CopyRates(_Symbol, tf, 0, InpHTFBars, r);
   if(n < 10) return false;
   int ps = PeriodSeconds(tf);
   for(int b = 2; b < n - 1; b++)
   {
      int dir = 0; double top = 0, bot = 0;
      if(r[b].low > r[b - 2].high)  { dir = 1;  top = r[b].low;      bot = r[b - 2].high; }
      if(r[b].high < r[b - 2].low)  { dir = -1; top = r[b - 2].low;  bot = r[b].high; }
      if(dir == 0) continue;
      int k = ArraySize(g_hf);
      ArrayResize(g_hf, k + 1, 256);
      g_hf[k].t0 = r[b - 1].time; g_hf[k].avail = r[b].time + ps; g_hf[k].t1 = 0;
      g_hf[k].top = top; g_hf[k].bottom = bot; g_hf[k].dir = dir;
      for(int j = b + 1; j < n; j++)
      {
         if((dir == 1 && r[j].low <= bot) || (dir == -1 && r[j].high >= top)) { g_hf[k].t1 = r[j].time; break; }
      }
   }
   return true;
}

int HTFIdx(const datetime &tt[], datetime t)
{
   int n = ArraySize(tt);
   if(n < 2 || t < tt[0]) return -1;
   int lo = 0, hi = n - 1;
   while(lo < hi)
   {
      int mid = (lo + hi + 1) / 2;
      if(tt[mid] <= t) lo = mid; else hi = mid - 1;
   }
   return lo - 1;   // last CLOSED HTF bar
}

int HTFAt(int k, datetime t)
{
   if(!g_htfValid[k] || !g_htfOk[k]) return 0;
   int i;
   if(k == 0) { i = HTFIdx(g_ht0, t); return i < 0 ? 0 : g_hr0[i]; }
   if(k == 1) { i = HTFIdx(g_ht1, t); return i < 0 ? 0 : g_hr1[i]; }
   i = HTFIdx(g_ht2, t); return i < 0 ? 0 : g_hr2[i];
}

int HTFNow(int k)
{
   if(!g_htfValid[k] || !g_htfOk[k]) return 0;
   if(k == 0) return g_hr0[ArraySize(g_hr0) - 1];
   if(k == 1) return g_hr1[ArraySize(g_hr1) - 1];
   return g_hr2[ArraySize(g_hr2) - 1];
}

// price at an HTF point of interest (HTF FVG or HTF discount/premium) at time t
bool HTFPoi(int dir, datetime t, double price, double tol)
{
   int n = ArraySize(g_hf);
   for(int i = 0; i < n; i++)
   {
      if(g_hf[i].dir != dir || g_hf[i].avail > t) continue;
      if(g_hf[i].t1 != 0 && g_hf[i].t1 <= t) continue;
      if(price <= g_hf[i].top + tol && price >= g_hf[i].bottom - tol) return true;
   }
   if(g_htfValid[0] && g_htfOk[0])
   {
      int i = HTFIdx(g_ht0, t);
      if(i >= 0 && g_hTop0[i] > g_hBot0[i])
      {
         double eq = (g_hTop0[i] + g_hBot0[i]) / 2.0;
         if(dir == 1 && price < eq) return true;
         if(dir == -1 && price > eq) return true;
      }
   }
   return false;
}

//==================================================================
// SMT COMPARISON DATA
//==================================================================
bool LoadCompare(int from)
{
   ArrayResize(g_cH, g_total); ArrayResize(g_cL, g_total);
   ArrayInitialize(g_cH, 0.0); ArrayInitialize(g_cL, 0.0);
   if(!g_cmpOn) return false;
   MqlRates r[];
   int n = CopyRates(InpSMTSymbol, (ENUM_TIMEFRAMES)_Period, g_t[from], g_t[g_total - 1], r);
   if(n < 10) return false;
   int j = 0;
   for(int b = from; b < g_total; b++)
   {
      while(j < n - 1 && r[j + 1].time <= g_t[b]) j++;
      if(r[j].time <= g_t[b]) { g_cH[b] = r[j].high; g_cL[b] = r[j].low; }
   }
   return true;
}

double CmpExt(int bar, bool high)
{
   double v = high ? -DBL_MAX : DBL_MAX;
   bool ok = false;
   for(int i = IMax(0, bar - 2); i <= IMin(g_total - 1, bar + 2); i++)
   {
      if(g_cH[i] <= 0) continue;
      ok = true;
      if(high) v = MathMax(v, g_cH[i]); else v = MathMin(v, g_cL[i]);
   }
   return ok ? v : 0.0;
}

//==================================================================
// ADDERS
//==================================================================
void AddEvent(int from, int brk, double level, double extreme, int dir, int kind, bool internal)
{
   int n = ArraySize(g_ev);
   ArrayResize(g_ev, n + 1, 512);
   g_ev[n].from = from; g_ev[n].brk = brk; g_ev[n].level = level; g_ev[n].extreme = extreme;
   g_ev[n].dir = dir; g_ev[n].kind = kind; g_ev[n].internal = internal; g_ev[n].result = 0; g_ev[n].rbar = -1;
   if(kind == 2) { if(dir == 1) g_lastSweepBull = brk; else g_lastSweepBear = brk; }
}

void AddZone(int bar, int created, double top, double bottom, int dir, int kind, bool internal)
{
   if(top <= bottom) return;
   int n = ArraySize(g_z);
   for(int i = n - 1; i >= 0 && i >= n - 30; i--)
      if(g_z[i].bar == bar && g_z[i].dir == dir && (g_z[i].kind == kind || (kind != 1 && g_z[i].kind != 1))) return;
   ArrayResize(g_z, n + 1, 512);
   g_z[n].bar = bar; g_z[n].created = created; g_z[n].top = top; g_z[n].bottom = bottom;
   g_z[n].dir = dir; g_z[n].kind = kind; g_z[n].internal = internal; g_z[n].state = 0;
   g_z[n].touched = false; g_z[n].tbar = -1; g_z[n].result = 0; g_z[n].rbar = -1; g_z[n].brk = -1; g_z[n].endb = -1;
}

void AddLiq(int b1, int b2, double price, int dir, int kind, int created)
{
   int n = ArraySize(g_lq);
   ArrayResize(g_lq, n + 1, 512);
   g_lq[n].b1 = b1; g_lq[n].b2 = b2; g_lq[n].created = created; g_lq[n].price = price;
   g_lq[n].dir = dir; g_lq[n].kind = kind; g_lq[n].swept = false; g_lq[n].sbar = -1;
}

void AddLabel(int bar, double price, bool high, int t)
{
   int n = ArraySize(g_lb);
   ArrayResize(g_lb, n + 1, 256);
   g_lb[n].bar = bar; g_lb[n].price = price; g_lb[n].high = high; g_lb[n].t = t;
}

// equal highs/lows: compare with ALL unswept swing pivots, not only the previous one
int FindEqual(int dir, double price, double tol)
{
   for(int i = ArraySize(g_lq) - 1; i >= 0; i--)
      if(g_lq[i].kind == 0 && g_lq[i].dir == dir && !g_lq[i].swept && MathAbs(g_lq[i].price - price) <= tol) return i;
   return -1;
}

//==================================================================
// ORDER BLOCK / MITIGATION BLOCK
//==================================================================
void CreateOB(int dir, int fromBar, int b, bool internal, bool asMB)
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
   if(dir == 1) bot = MathMin(bot, g_l[ext]); else top = MathMax(top, g_h[ext]);
   AddZone(ob, b, top, bot, dir, asMB ? 2 : 0, internal);
}

//==================================================================
// ICT MODEL 1 - candidate on every structure break
//==================================================================
void OnBreak(int dir, int b)
{
   int sb = (dir == 1) ? g_lastSweepBull : g_lastSweepBear;
   bool grab = (b - sb <= InpModelWindow);
   bool fsw  = false;
   int from  = grab ? sb : IMax(0, b - InpModelWindow);
   int ext   = from;
   for(int i = from; i <= b; i++)
   {
      if(dir == 1) { if(g_l[i] < g_l[ext]) ext = i; }
      else         { if(g_h[i] > g_h[ext]) ext = i; }
   }
   if(!grab)
   {
      // failed swing: last internal swing failed to make a new extreme (HL for buys / LH for sells)
      if(dir == 1 && g_in.hasL && g_in.lType == 2 && b - g_in.lBar <= InpModelWindow) { fsw = true; ext = g_in.lBar; }
      if(dir == -1 && g_in.hasH && g_in.hType == 2 && b - g_in.hBar <= InpModelWindow) { fsw = true; ext = g_in.hBar; }
   }
   if(!grab && !fsw) return;
   int n = ArraySize(g_cd);
   for(int i = 0; i < n; i++) if(g_cd[i].dir == dir && g_cd[i].ext == ext) return;
   bool disp = false;
   for(int i = ext; i <= b; i++)
   {
      double body = g_c[i] - g_o[i];
      if((dir == 1 && body >= InpDispATR * g_atr[i]) || (dir == -1 && -body >= InpDispATR * g_atr[i])) { disp = true; break; }
   }
   ArrayResize(g_cd, n + 1, 128);
   g_cd[n].dir = dir; g_cd[n].brk = b; g_cd[n].ext = ext; g_cd[n].extP = (dir == 1) ? g_l[ext] : g_h[ext];
   g_cd[n].grab = grab; g_cd[n].fswing = fsw; g_cd[n].disp = disp; g_cd[n].expire = b + 6; g_cd[n].active = true;
}

double NearestLiqBeyond(int dir, double price, int b)
{
   double best = (dir == 1) ? DBL_MAX : -DBL_MAX;
   bool ok = false;
   int n = ArraySize(g_lq);
   for(int i = 0; i < n; i++)
   {
      if(g_lq[i].created > b || (g_lq[i].swept && g_lq[i].sbar <= b) || g_lq[i].dir != dir) continue;
      double p = g_lq[i].price;
      if(dir == 1 && p > price && p < best)  { best = p; ok = true; }
      if(dir == -1 && p < price && p > best) { best = p; ok = true; }
   }
   return ok ? best : 0.0;
}

void CreateTrade(int ci, int zi, int b)
{
   int dir = g_cd[ci].dir;
   double a = g_atr[b];
   double entry = (dir == 1) ? g_z[zi].top : g_z[zi].bottom;
   double sl    = (dir == 1) ? g_cd[ci].extP - InpSLBufATR * a : g_cd[ci].extP + InpSLBufATR * a;
   double risk  = MathAbs(entry - sl);
   if(risk <= _Point) return;
   if(InpModelNeedBias && g_htfValid[0] && g_htfOk[0] && HTFAt(0, g_t[b]) != dir) return;

   bool chk[NCHK];
   chk[0] = HTFPoi(dir, g_t[g_cd[ci].ext], g_cd[ci].extP, 0.2 * a);
   chk[1] = g_cd[ci].grab || g_cd[ci].fswing;
   chk[2] = g_cd[ci].disp;
   chk[3] = true;
   double legHi = g_cd[ci].extP, legLo = g_cd[ci].extP;
   for(int i = g_cd[ci].ext; i <= b; i++) { legHi = MathMax(legHi, g_h[i]); legLo = MathMin(legLo, g_l[i]); }
   double mid = (legHi + legLo) / 2.0, zm = (g_z[zi].top + g_z[zi].bottom) / 2.0;
   chk[4] = (dir == 1) ? (zm <= mid) : (zm >= mid);
   double liq = NearestLiqBeyond(dir, entry, b);
   chk[5] = (liq != 0.0 && MathAbs(liq - entry) >= InpRR * risk);
   chk[6] = KillSession(g_t[g_cd[ci].ext]) || KillSession(g_t[g_cd[ci].brk]);
   chk[7] = false;
   int ns = ArraySize(g_smt);
   for(int i = 0; i < ns; i++)
      if(g_smt[i].dir == dir && MathAbs(g_smt[i].b - g_cd[ci].ext) <= 6) chk[7] = true;
   int grade = 0;
   for(int i = 0; i < NCHK; i++) if(chk[i]) grade++;
   if(grade < InpModelMin) return;

   int n = ArraySize(g_tr);
   for(int i = 0; i < n; i++) if(g_tr[i].dir == dir && g_tr[i].state == 0) { g_tr[i].state = -2; g_tr[i].rbar = b; }
   ArrayResize(g_tr, n + 1, 128);
   g_tr[n].dir = dir; g_tr[n].setup = b; g_tr[n].ext = g_cd[ci].ext; g_tr[n].extP = g_cd[ci].extP;
   g_tr[n].entry = entry; g_tr[n].sl = sl; g_tr[n].tp = entry + dir * InpRR * risk;
   g_tr[n].fvgTop = g_z[zi].top; g_tr[n].fvgBot = g_z[zi].bottom; g_tr[n].fvgBar = g_z[zi].bar;
   g_tr[n].grab = g_cd[ci].grab; g_tr[n].fswing = g_cd[ci].fswing;
   g_tr[n].fill = -1; g_tr[n].state = 0; g_tr[n].rbar = -1; g_tr[n].grade = grade;
   for(int i = 0; i < NCHK; i++) g_tr[n].chk[i] = chk[i];
}

void UpdateCands(int b)
{
   int n = ArraySize(g_cd);
   for(int i = 0; i < n; i++)
   {
      if(!g_cd[i].active) continue;
      if(b > g_cd[i].expire) { g_cd[i].active = false; continue; }
      int best = -1;
      int nz = ArraySize(g_z);
      for(int z = nz - 1; z >= 0 && z >= nz - 40; z--)
      {
         if(g_z[z].kind != 1 || g_z[z].dir != g_cd[i].dir || g_z[z].state != 0) continue;
         if(g_z[z].bar <= g_cd[i].ext || g_z[z].created > b) continue;
         if(g_cd[i].dir == 1 && g_z[z].bottom <= g_cd[i].extP) continue;
         if(g_cd[i].dir == -1 && g_z[z].top >= g_cd[i].extP) continue;
         best = z; break;
      }
      if(best >= 0 && b >= g_cd[i].brk)
      {
         CreateTrade(i, best, b);
         g_cd[i].active = false;
      }
   }
}

void UpdateTrades(int b)
{
   int n = ArraySize(g_tr);
   for(int i = 0; i < n; i++)
   {
      if(g_tr[i].setup >= b) continue;
      int d = g_tr[i].dir;
      if(g_tr[i].state == 0)
      {
         if(b - g_tr[i].setup > InpModelExpiry) { g_tr[i].state = -2; g_tr[i].rbar = b; continue; }
         bool hitTP = (d == 1) ? (g_h[b] >= g_tr[i].tp) : (g_l[b] <= g_tr[i].tp);
         bool fill  = (d == 1) ? (g_l[b] <= g_tr[i].entry) : (g_h[b] >= g_tr[i].entry);
         if(fill)
         {
            g_tr[i].state = 1; g_tr[i].fill = b;
            if(d == 1) BuyBuf[b] = g_l[b] - 0.3 * g_atr[b]; else SellBuf[b] = g_h[b] + 0.3 * g_atr[b];
            bool sl = (d == 1) ? (g_l[b] <= g_tr[i].sl) : (g_h[b] >= g_tr[i].sl);
            if(sl) { g_tr[i].state = -1; g_tr[i].rbar = b; }
         }
         else if(hitTP) { g_tr[i].state = -3; g_tr[i].rbar = b; }
      }
      else if(g_tr[i].state == 1)
      {
         if((d == 1 && g_l[b] <= g_tr[i].sl) || (d == -1 && g_h[b] >= g_tr[i].sl)) { g_tr[i].state = -1; g_tr[i].rbar = b; }
         else if((d == 1 && g_h[b] >= g_tr[i].tp) || (d == -1 && g_l[b] <= g_tr[i].tp)) { g_tr[i].state = 2; g_tr[i].rbar = b; }
      }
   }
}

//==================================================================
// STRUCTURE ENGINE
//==================================================================
void ProcessStructure(SState &s, int b, int len, bool internal)
{
   int p = b - len;
   if(p - len >= 0)
   {
      if(PivHigh(p, len))
      {
         int t = 0;
         if(s.hasH) t = (g_h[p] > s.hPrice) ? 1 : 2;
         if(!internal)
         {
            int eq = FindEqual(1, g_h[p], InpEQTolATR * g_atr[p]);
            if(eq >= 0) AddLiq(g_lq[eq].b1, p, MathMax(g_h[p], g_lq[eq].price), 1, 1, b);
            AddLiq(p, p, g_h[p], 1, 0, b);
            AddLabel(p, g_h[p], true, t);
         }
         s.hBar = p; s.hPrice = g_h[p]; s.hBroken = false; s.hSwept = false; s.hasH = true; s.hType = t;
         s.trailTop = g_h[p]; s.trailTopBar = p;
      }
      if(PivLow(p, len))
      {
         int t = 0;
         if(s.hasL) t = (g_l[p] < s.lPrice) ? 1 : 2;
         if(!internal)
         {
            int eq = FindEqual(-1, g_l[p], InpEQTolATR * g_atr[p]);
            if(eq >= 0) AddLiq(g_lq[eq].b1, p, MathMin(g_l[p], g_lq[eq].price), -1, 1, b);
            AddLiq(p, p, g_l[p], -1, 0, b);
            AddLabel(p, g_l[p], false, t);
         }
         s.lBar = p; s.lPrice = g_l[p]; s.lBroken = false; s.lSwept = false; s.hasL = true; s.lType = t;
         s.trailBot = g_l[p]; s.trailBotBar = p;
      }
   }
   if(g_h[b] > s.trailTop) { s.trailTop = g_h[b]; s.trailTopBar = b; }
   if(g_l[b] < s.trailBot) { s.trailBot = g_l[b]; s.trailBotBar = b; }

   if(s.hasH && !s.hBroken)
   {
      if(g_c[b] > s.hPrice)
      {
         int kind = (s.trend == -1) ? 1 : 0;
         bool mb = (s.lType == 2);          // higher low = failure swing -> mitigation block
         s.hBroken = true; s.trend = 1;
         AddEvent(s.hBar, b, s.hPrice, 0.0, 1, kind, internal);
         if(!internal || InpOBInternal) CreateOB(1, s.hBar, b, internal, mb && kind == 1);
         OnBreak(1, b);
      }
      else if(!s.hSwept && g_h[b] > s.hPrice)
      {
         s.hSwept = true;
         AddEvent(s.hBar, b, s.hPrice, g_h[b], -1, 2, internal);
      }
   }
   if(s.hasL && !s.lBroken)
   {
      if(g_c[b] < s.lPrice)
      {
         int kind = (s.trend == 1) ? 1 : 0;
         bool mb = (s.hType == 2);          // lower high = failure swing -> mitigation block
         s.lBroken = true; s.trend = -1;
         AddEvent(s.lBar, b, s.lPrice, 0.0, -1, kind, internal);
         if(!internal || InpOBInternal) CreateOB(-1, s.lBar, b, internal, mb && kind == 1);
         OnBreak(-1, b);
      }
      else if(!s.lSwept && g_l[b] < s.lPrice)
      {
         s.lSwept = true;
         AddEvent(s.lBar, b, s.lPrice, g_l[b], 1, 2, internal);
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
// ZIGZAG -> CHART PATTERNS + SMT
//==================================================================
int NewPattern(int kind, int dir, int b)
{
   int m = ArraySize(g_zz);
   int lastBar = g_zz[m - 1].bar;
   int n = ArraySize(g_pt);
   for(int i = n - 1; i >= 0 && i >= n - 20; i--)
      if(g_pt[i].kind == kind && g_pt[i].pb[g_pt[i].n - 1] == lastBar) return -1;
   ArrayResize(g_pt, n + 1, 128);
   ZeroMemory(g_pt[n]);
   g_pt[n].kind = kind; g_pt[n].dir = dir; g_pt[n].det = b; g_pt[n].state = 0;
   g_pt[n].cbar = -1; g_pt[n].rbar = -1;
   return n;
}

void SetPoints(int pi, int cnt)
{
   int m = ArraySize(g_zz);
   g_pt[pi].n = cnt;
   for(int k = 0; k < cnt; k++) { g_pt[pi].pb[k] = g_zz[m - cnt + k].bar; g_pt[pi].pp[k] = g_zz[m - cnt + k].price; }
}

void DetectPatterns(int b)
{
   int m = ArraySize(g_zz);
   if(m < 3) return;
   SZZ e = g_zz[m - 1], c = g_zz[m - 2], a = g_zz[m - 3];
   double atr = g_atr[e.bar];
   double tol = InpPatTolATR * atr, minH = InpPatMinATR * atr;

   // --- double top / double bottom
   if(e.high)
   {
      if(MathAbs(a.price - e.price) <= tol && MathMin(a.price, e.price) - c.price >= minH && (m < 4 || g_zz[m - 4].price < c.price))
      {
         int pi = NewPattern(0, -1, b);
         if(pi >= 0)
         {
            SetPoints(pi, 3);
            g_pt[pi].nb1 = c.bar; g_pt[pi].np1 = c.price; g_pt[pi].nb2 = e.bar; g_pt[pi].np2 = c.price;
            g_pt[pi].height = MathMax(a.price, e.price) - c.price;
            g_pt[pi].sl = MathMax(a.price, e.price) + 0.1 * atr;
         }
      }
   }
   else
   {
      if(MathAbs(a.price - e.price) <= tol && c.price - MathMax(a.price, e.price) >= minH && (m < 4 || g_zz[m - 4].price > c.price))
      {
         int pi = NewPattern(1, 1, b);
         if(pi >= 0)
         {
            SetPoints(pi, 3);
            g_pt[pi].nb1 = c.bar; g_pt[pi].np1 = c.price; g_pt[pi].nb2 = e.bar; g_pt[pi].np2 = c.price;
            g_pt[pi].height = c.price - MathMin(a.price, e.price);
            g_pt[pi].sl = MathMin(a.price, e.price) - 0.1 * atr;
         }
      }
   }

   // --- head & shoulders / inverse
   if(m >= 5)
   {
      SZZ p0 = g_zz[m - 5], p1 = g_zz[m - 4], p2 = g_zz[m - 3], p3 = g_zz[m - 2], p4 = g_zz[m - 1];
      if(p4.high && p2.price > p0.price && p2.price > p4.price)
      {
         double neckH = LineAt(p1.bar, p1.price, p3.bar, p3.price, p2.bar);
         double h = p2.price - neckH;
         if(h >= minH && MathAbs(p0.price - p4.price) <= 0.5 * h && MathMin(p0.price, p4.price) > MathMax(p1.price, p3.price))
         {
            int pi = NewPattern(2, -1, b);
            if(pi >= 0)
            {
               SetPoints(pi, 5);
               g_pt[pi].nb1 = p1.bar; g_pt[pi].np1 = p1.price; g_pt[pi].nb2 = p3.bar; g_pt[pi].np2 = p3.price;
               g_pt[pi].height = h; g_pt[pi].sl = p4.price + 0.1 * atr;
            }
         }
      }
      if(!p4.high && p2.price < p0.price && p2.price < p4.price)
      {
         double neckH = LineAt(p1.bar, p1.price, p3.bar, p3.price, p2.bar);
         double h = neckH - p2.price;
         if(h >= minH && MathAbs(p0.price - p4.price) <= 0.5 * h && MathMax(p0.price, p4.price) < MathMin(p1.price, p3.price))
         {
            int pi = NewPattern(3, 1, b);
            if(pi >= 0)
            {
               SetPoints(pi, 5);
               g_pt[pi].nb1 = p1.bar; g_pt[pi].np1 = p1.price; g_pt[pi].nb2 = p3.bar; g_pt[pi].np2 = p3.price;
               g_pt[pi].height = h; g_pt[pi].sl = p4.price - 0.1 * atr;
            }
         }
      }
   }

   // --- wedges (3 highs + 3 lows)
   if(m >= 6)
   {
      int hb[3], lb[3]; double hp[3], lp[3];
      int nh = 0, nl = 0;
      for(int k = m - 6; k < m; k++)
      {
         if(g_zz[k].high) { if(nh < 3) { hb[nh] = g_zz[k].bar; hp[nh] = g_zz[k].price; nh++; } }
         else             { if(nl < 3) { lb[nl] = g_zz[k].bar; lp[nl] = g_zz[k].price; nl++; } }
      }
      if(nh == 3 && nl == 3 && hb[2] != hb[0] && lb[2] != lb[0])
      {
         double sH = (hp[2] - hp[0]) / (hb[2] - hb[0]);
         double sL = (lp[2] - lp[0]) / (lb[2] - lb[0]);
         bool inside = hp[1] <= LineAt(hb[0], hp[0], hb[2], hp[2], hb[1]) + tol &&
                       lp[1] >= LineAt(lb[0], lp[0], lb[2], lp[2], lb[1]) - tol;
         int s0 = IMin(hb[0], lb[0]);
         double width0 = LineAt(hb[0], hp[0], hb[2], hp[2], s0) - LineAt(lb[0], lp[0], lb[2], lp[2], s0);
         if(inside && width0 >= minH)
         {
            if(hp[0] < hp[1] && hp[1] < hp[2] && lp[0] < lp[1] && lp[1] < lp[2] && sL > sH && sH > 0)
            {
               int pi = NewPattern(4, -1, b);
               if(pi >= 0)
               {
                  SetPoints(pi, 5);
                  g_pt[pi].nb1 = lb[0]; g_pt[pi].np1 = lp[0]; g_pt[pi].nb2 = lb[2]; g_pt[pi].np2 = lp[2];
                  g_pt[pi].ob1 = hb[0]; g_pt[pi].op1 = hp[0]; g_pt[pi].ob2 = hb[2]; g_pt[pi].op2 = hp[2];
                  g_pt[pi].tgtFixed = lp[0]; g_pt[pi].height = width0;
                  g_pt[pi].sl = hp[2] + 0.1 * atr;
               }
            }
            if(hp[0] > hp[1] && hp[1] > hp[2] && lp[0] > lp[1] && lp[1] > lp[2] && sH < sL && sL < 0)
            {
               int pi = NewPattern(5, 1, b);
               if(pi >= 0)
               {
                  SetPoints(pi, 5);
                  g_pt[pi].nb1 = hb[0]; g_pt[pi].np1 = hp[0]; g_pt[pi].nb2 = hb[2]; g_pt[pi].np2 = hp[2];
                  g_pt[pi].ob1 = lb[0]; g_pt[pi].op1 = lp[0]; g_pt[pi].ob2 = lb[2]; g_pt[pi].op2 = lp[2];
                  g_pt[pi].tgtFixed = hp[0]; g_pt[pi].height = width0;
                  g_pt[pi].sl = lp[2] - 0.1 * atr;
               }
            }
         }
      }
   }
}

void DetectSMT(int b)
{
   if(!g_cmpOk) return;
   int m = ArraySize(g_zz);
   if(m < 3) return;
   SZZ e = g_zz[m - 1], a = g_zz[m - 3];
   if(e.high != a.high) return;
   int ns = ArraySize(g_smt);
   if(ns > 0 && g_smt[ns - 1].b == e.bar) return;
   int dir = 0;
   if(e.high)
   {
      bool mainHH = e.price > a.price;
      double ca = InpSMTInverse ? CmpExt(a.bar, false) : CmpExt(a.bar, true);
      double cb = InpSMTInverse ? CmpExt(e.bar, false) : CmpExt(e.bar, true);
      if(ca == 0.0 || cb == 0.0) return;
      bool cmpConfirms = InpSMTInverse ? (cb < ca) : (cb > ca);
      if(mainHH != cmpConfirms) dir = -1;
   }
   else
   {
      bool mainLL = e.price < a.price;
      double ca = InpSMTInverse ? CmpExt(a.bar, true) : CmpExt(a.bar, false);
      double cb = InpSMTInverse ? CmpExt(e.bar, true) : CmpExt(e.bar, false);
      if(ca == 0.0 || cb == 0.0) return;
      bool cmpConfirms = InpSMTInverse ? (cb > ca) : (cb < ca);
      if(mainLL != cmpConfirms) dir = 1;
   }
   if(dir == 0) return;
   ArrayResize(g_smt, ns + 1, 64);
   g_smt[ns].a = a.bar; g_smt[ns].b = e.bar; g_smt[ns].dir = dir; g_smt[ns].pa = a.price; g_smt[ns].pb = e.price;
}

void AddZZ(int bar, double price, bool high, int b)
{
   int m = ArraySize(g_zz);
   if(m > 0 && g_zz[m - 1].high == high)
   {
      bool better = high ? (price > g_zz[m - 1].price) : (price < g_zz[m - 1].price);
      if(!better) return;
      int old = g_zz[m - 1].bar;
      int np = ArraySize(g_pt);
      for(int i = np - 1; i >= 0 && i >= np - 10; i--)
         if(g_pt[i].state == 0 && g_pt[i].pb[g_pt[i].n - 1] == old) g_pt[i].state = -3;
      g_zz[m - 1].bar = bar; g_zz[m - 1].price = price;
   }
   else
   {
      ArrayResize(g_zz, m + 1, 512);
      g_zz[m].bar = bar; g_zz[m].price = price; g_zz[m].high = high;
   }
   DetectPatterns(b);
   DetectSMT(b);
}

void UpdateZZ(int b)
{
   int L = InpPatLen;
   int p = b - L;
   if(p - L < 0) return;
   if(PivHigh(p, L)) AddZZ(p, g_h[p], true, b);
   if(PivLow(p, L))  AddZZ(p, g_l[p], false, b);
}

//==================================================================
// UPDATERS (success / failure)
//==================================================================
void UpdateEvents(int b)
{
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].result != 0 || g_ev[i].brk >= b) continue;
      double a = g_atr[g_ev[i].brk];
      int age = b - g_ev[i].brk, d = g_ev[i].dir, res = 0;
      if(g_ev[i].kind <= 1)
      {
         double tgt = g_ev[i].level + d * InpFollowATR * a;
         double buf = 0.05 * a;
         bool back  = (d == 1) ? (g_c[b] < g_ev[i].level - buf) : (g_c[b] > g_ev[i].level + buf);
         bool hit   = (d == 1) ? (g_h[b] >= tgt) : (g_l[b] <= tgt);
         if(back)                       res = -1;   // close back before follow-through = failed (trap if fast)
         else if(hit)                   res = 1;
         else if(age >= InpEvalBars)    res = 2;    // expired: neutral, not counted
      }
      else
      {
         double tgt = g_ev[i].level + d * 2.0 * InpFollowATR * a;
         bool inval = (d == -1) ? (g_c[b] > g_ev[i].extreme) : (g_c[b] < g_ev[i].extreme);
         bool hit   = (d == -1) ? (g_l[b] <= tgt) : (g_h[b] >= tgt);
         if(inval)                   res = -1;
         else if(hit)                res = 1;
         else if(age >= InpEvalBars) res = 2;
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
      int d = g_z[i].dir;
      if(g_z[i].state <= 1)
      {
         bool touch = (d == 1) ? (g_l[b] <= g_z[i].top) : (g_h[b] >= g_z[i].bottom);
         bool thru  = (d == 1) ? (g_c[b] < g_z[i].bottom) : (g_c[b] > g_z[i].top);
         if(touch && !g_z[i].touched) { g_z[i].touched = true; g_z[i].tbar = b; g_z[i].state = 1; }
         if(thru)
         {
            g_z[i].state = 2; g_z[i].brk = b;
            if(g_z[i].result == 0) { g_z[i].result = -1; g_z[i].rbar = b; }
            continue;
         }
         // FVG fully filled by a wick (no close through) -> used up
         if(g_z[i].kind == 1 && ((d == 1 && g_l[b] <= g_z[i].bottom) || (d == -1 && g_h[b] >= g_z[i].top)))
         {
            g_z[i].state = 3; g_z[i].endb = b;
            continue;
         }
         if(g_z[i].touched && g_z[i].result == 0)
         {
            bool away = (d == 1) ? (g_h[b] >= g_z[i].top + InpFollowATR * a) : (g_l[b] <= g_z[i].bottom - InpFollowATR * a);
            if(away) { g_z[i].result = 1; g_z[i].rbar = b; }
         }
      }
      else if(g_z[i].state == 2)
      {
         if(d == 1 && g_c[b] > g_z[i].top)     { g_z[i].state = 3; g_z[i].endb = b; }
         if(d == -1 && g_c[b] < g_z[i].bottom) { g_z[i].state = 3; g_z[i].endb = b; }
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

void UpdatePatterns(int b)
{
   int n = ArraySize(g_pt);
   for(int i = 0; i < n; i++)
   {
      if(g_pt[i].det >= b) continue;
      int st = g_pt[i].state, d = g_pt[i].dir;
      if(st == 0)
      {
         if(b - g_pt[i].pb[g_pt[i].n - 1] > InpPatExpiry) { g_pt[i].state = -3; continue; }
         double nk = LineAt(g_pt[i].nb1, g_pt[i].np1, g_pt[i].nb2, g_pt[i].np2, b);
         if((d == -1 && g_c[b] > g_pt[i].sl) || (d == 1 && g_c[b] < g_pt[i].sl)) { g_pt[i].state = -2; g_pt[i].rbar = b; continue; }
         if((d == -1 && g_c[b] < nk) || (d == 1 && g_c[b] > nk))
         {
            g_pt[i].state = 1; g_pt[i].cbar = b; g_pt[i].entry = g_c[b];
            if(g_pt[i].kind >= 4) g_pt[i].tp = g_pt[i].tgtFixed;
            else                  g_pt[i].tp = nk + d * g_pt[i].height;
            if((d == -1 && g_pt[i].tp >= g_pt[i].entry) || (d == 1 && g_pt[i].tp <= g_pt[i].entry))
               g_pt[i].tp = g_pt[i].entry + d * g_pt[i].height;
         }
      }
      else if(st == 1)
      {
         if((d == -1 && g_h[b] >= g_pt[i].sl) || (d == 1 && g_l[b] <= g_pt[i].sl)) { g_pt[i].state = -1; g_pt[i].rbar = b; }
         else if((d == -1 && g_l[b] <= g_pt[i].tp) || (d == 1 && g_h[b] >= g_pt[i].tp)) { g_pt[i].state = 2; g_pt[i].rbar = b; }
      }
   }
}

//==================================================================
// AMD / POWER OF 3  (ICT)
//   A = Accumulation : Asia range (18:00-01:00 NY)
//   M = Manipulation : Judas swing - first sweep of the Asia high or low
//                      before New York (01:00-07:00 NY)
//   D = Distribution : confirmed when price closes back inside the Asia
//                      range AND beyond the midnight open; success when it
//                      expands through the opposite side of the Asia range
//==================================================================
void AmdClose(int i)
{
   if(g_amd[i].state != 1) return;      // a confirmed day that never expanded is judged by its close
   int e = g_amd[i].eBar;
   double ref = (g_amd[i].mo > 0) ? g_amd[i].mo : g_c[g_amd[i].cBar];
   g_amd[i].state = ((g_amd[i].mDir == 1 && g_c[e] > ref) || (g_amd[i].mDir == -1 && g_c[e] < ref)) ? 2 : -1;
}

void ComputeAMD()
{
   ArrayResize(g_amd, 0);
   g_amdBias = 0; st_amdS = 0; st_amdF = 0;
   g_amdOk = (PeriodSeconds() <= 3600);
   if(!g_amdOk) return;
   int last = g_total - 1, cur = -1;
   for(int b = g_start; b <= last; b++)
   {
      datetime ny = ToNY(g_t[b]);
      long day = (long)((ny + 6 * 3600) / 86400);        // trading day starts 18:00 New York
      MqlDateTime d;
      TimeToStruct(ny, d);
      int h = d.hour;
      if(cur < 0 || g_amd[cur].day != day)
      {
         if(cur >= 0) AmdClose(cur);
         cur = ArraySize(g_amd);
         ArrayResize(g_amd, cur + 1, 64);
         g_amd[cur].day = day; g_amd[cur].aS = -1; g_amd[cur].aE = -1; g_amd[cur].aHi = -DBL_MAX; g_amd[cur].aLo = DBL_MAX;
         g_amd[cur].moBar = -1; g_amd[cur].mo = 0; g_amd[cur].mBar = -1; g_amd[cur].mPx = 0; g_amd[cur].mDir = 0;
         g_amd[cur].cBar = -1; g_amd[cur].eBar = b; g_amd[cur].state = 0;
      }
      g_amd[cur].eBar = b;
      bool inAsia = InHours(h, InpAsiaS, InpAsiaE);
      if(inAsia)
      {
         if(g_amd[cur].aS < 0) g_amd[cur].aS = b;
         g_amd[cur].aE = b;
         g_amd[cur].aHi = MathMax(g_amd[cur].aHi, g_h[b]);
         g_amd[cur].aLo = MathMin(g_amd[cur].aLo, g_l[b]);
      }
      if(h == 0 && g_amd[cur].moBar < 0) { g_amd[cur].moBar = b; g_amd[cur].mo = g_o[b]; }
      if(g_amd[cur].aS < 0 || inAsia || b == last) continue;     // judge closed bars only
      int dir = g_amd[cur].mDir;
      if(dir == 0)
      {
         if(!InHours(h, InpAsiaE, InpNYS)) continue;
         if(g_l[b] < g_amd[cur].aLo)      { g_amd[cur].mDir = 1;  g_amd[cur].mBar = b; g_amd[cur].mPx = g_l[b]; g_amd[cur].state = 3; }
         else if(g_h[b] > g_amd[cur].aHi) { g_amd[cur].mDir = -1; g_amd[cur].mBar = b; g_amd[cur].mPx = g_h[b]; g_amd[cur].state = 3; }
         continue;
      }
      if(g_amd[cur].state == 3)
      {
         if(dir == 1) g_amd[cur].mPx = MathMin(g_amd[cur].mPx, g_l[b]); else g_amd[cur].mPx = MathMax(g_amd[cur].mPx, g_h[b]);
         double mo = (g_amd[cur].mo > 0) ? g_amd[cur].mo : (dir == 1 ? g_amd[cur].aLo : g_amd[cur].aHi);
         bool conf = (dir == 1) ? (g_c[b] > g_amd[cur].aLo && g_c[b] > mo) : (g_c[b] < g_amd[cur].aHi && g_c[b] < mo);
         if(conf) { g_amd[cur].state = 1; g_amd[cur].cBar = b; }
      }
      else if(g_amd[cur].state == 1)
      {
         if((dir == 1 && g_c[b] < g_amd[cur].mPx) || (dir == -1 && g_c[b] > g_amd[cur].mPx)) g_amd[cur].state = -1;
         else if((dir == 1 && g_h[b] > g_amd[cur].aHi) || (dir == -1 && g_l[b] < g_amd[cur].aLo)) g_amd[cur].state = 2;
      }
   }
   if(cur >= 0 && (g_amd[cur].state == 1 || g_amd[cur].state == 2)) g_amdBias = g_amd[cur].mDir;
   int n = ArraySize(g_amd);
   for(int i = 0; i < n; i++)
   {
      if(g_amd[i].state == 2)  st_amdS++;
      if(g_amd[i].state == -1) st_amdF++;
   }
}

int SBIndex(datetime srv)
{
   MqlDateTime dt;
   TimeToStruct(ToNY(srv), dt);
   if(dt.hour == 3)  return 0;
   if(dt.hour == 10) return 1;
   if(dt.hour == 14) return 2;
   return -1;
}

// what each method said on every bar (only information known at that bar)
void RecordSeries()
{
   int last = g_total - 1;
   for(int i = 0; i < ArraySize(g_amd); i++)
      if(g_amd[i].cBar >= 0)
         for(int b = g_amd[i].cBar; b <= g_amd[i].eBar && b <= last; b++) g_amdB[b] = g_amd[i].mDir;
   for(int i = 0; i < ArraySize(g_pt); i++)
   {
      if(g_pt[i].cbar <= 0) continue;
      int e = (g_pt[i].rbar > 0) ? g_pt[i].rbar : last;
      for(int b = g_pt[i].cbar; b <= e && b <= last; b++) g_patB[b] = g_pt[i].dir;
   }
   for(int i = 0; i < ArraySize(g_tr); i++)
   {
      int e = (g_tr[i].rbar > 0) ? g_tr[i].rbar : last;
      for(int b = g_tr[i].setup; b <= e && b <= last; b++) g_mdlB[b] = g_tr[i].dir;
   }
}

//==================================================================
// STATISTICS
//==================================================================
void ComputeStats()
{
   st_bosS = st_bosF = st_chS = st_chF = st_swS = st_swF = st_obS = st_obF = st_fvS = st_fvF = 0;
   st_mdS = st_mdF = 0;
   for(int k = 0; k < 6; k++) { st_patS[k] = 0; st_patF[k] = 0; }
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      int r = g_ev[i].result;
      if(r != 1 && r != -1) continue;
      if(g_ev[i].kind == 0) { if(r == 1) st_bosS++; else st_bosF++; }
      if(g_ev[i].kind == 1) { if(r == 1) st_chS++;  else st_chF++; }
      if(g_ev[i].kind == 2 && !g_ev[i].internal) { if(r == 1) st_swS++; else st_swF++; }
   }
   n = ArraySize(g_z);
   for(int i = 0; i < n; i++)
   {
      int r = g_z[i].result;
      if(r == 0) continue;
      if(g_z[i].kind == 1) { if(r == 1) st_fvS++; else st_fvF++; }
      else                 { if(r == 1) st_obS++; else st_obF++; }
   }
   n = ArraySize(g_pt);
   for(int i = 0; i < n; i++)
   {
      if(g_pt[i].state == 2)  st_patS[g_pt[i].kind]++;
      if(g_pt[i].state == -1) st_patF[g_pt[i].kind]++;
   }
   n = ArraySize(g_tr);
   for(int i = 0; i < n; i++)
   {
      if(g_tr[i].state == 2)  st_mdS++;
      if(g_tr[i].state == -1) st_mdF++;
   }
}

//==================================================================
// DRAWING - STRUCTURE / LIQUIDITY
//==================================================================
void DrawStructure()
{
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].brk < g_start || g_ev[i].kind > 1) continue;
      SEvent e = g_ev[i];
      if(e.internal && !On(F_INTERNAL)) continue;
      if(!e.internal && !On(F_SWING)) continue;
      if(e.result == -1 && !On(F_FAILED)) continue;
      if(e.internal)   // skip internal duplicates of a swing break
      {
         bool dup = false;
         for(int j = IMax(0, i - 6); j < IMin(n, i + 6); j++)
            if(j != i && !g_ev[j].internal && g_ev[j].kind <= 1 && g_ev[j].brk == e.brk && g_ev[j].dir == e.dir) dup = true;
         if(dup) continue;
      }
      color c = (e.dir == 1) ? InpBullColor : InpBearColor;
      if(e.result == -1) c = InpFailColor;
      string nm  = (e.internal ? "i" : "") + (e.kind == 1 ? "CHoCH" : "BOS");
      string txt = (e.result == -1) ? (SYM_X + " " + nm) : (e.result == 1 ? nm + " " + SYM_OK : nm);
      TL(g_t[e.from], e.level, g_t[e.brk], e.level, c, e.internal ? STYLE_DOT : STYLE_SOLID, 1);
      Txt(g_t[(e.from + e.brk) / 2], e.level, txt, c, e.internal ? 6 : 8, e.dir == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      if(e.result == -1 && !e.internal && e.rbar > 0 && (e.rbar - e.brk) <= InpFailBars)
         Txt(g_t[e.rbar], e.dir == 1 ? g_l[e.rbar] : g_h[e.rbar], "TRAP", InpFailColor, 7, e.dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
   }
   if(On(F_LABELS))
   {
      n = ArraySize(g_lb);
      for(int i = 0; i < n; i++)
      {
         if(g_lb[i].bar < g_start || g_lb[i].t == 0) continue;
         if(g_lb[i].high)
            Txt(g_t[g_lb[i].bar], g_lb[i].price, g_lb[i].t == 1 ? "HH" : "LH", g_lb[i].t == 1 ? InpBullColor : InpBearColor, 7, ANCHOR_LOWER);
         else
            Txt(g_t[g_lb[i].bar], g_lb[i].price, g_lb[i].t == 1 ? "LL" : "HL", g_lb[i].t == 1 ? InpBearColor : InpBullColor, 7, ANCHOR_UPPER);
      }
   }
   if(On(F_SWEEP))
   {
      int cnt = 0;
      n = ArraySize(g_ev);
      for(int i = n - 1; i >= 0 && cnt < 8; i--)
      {
         if(g_ev[i].kind != 2 || g_ev[i].internal || g_ev[i].brk < g_start) continue;
         if(g_ev[i].result == -1 && !On(F_FAILED)) continue;
         cnt++;
         color c = (g_ev[i].result == -1) ? InpFailColor : (g_ev[i].dir == 1 ? InpBullColor : InpBearColor);
         TL(g_t[g_ev[i].from], g_ev[i].level, g_t[g_ev[i].brk], g_ev[i].level, c, STYLE_DOT, 1);
         Txt(g_t[g_ev[i].brk], g_ev[i].extreme, (g_ev[i].dir == 1 ? "SSL sweep " : "BSL sweep ") + Mark(g_ev[i].result),
             c, 7, g_ev[i].dir == -1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      }
   }
}

void DrawLiquidity()
{
   double px = g_c[g_total - 1];
   datetime fut = FT(6);
   for(int pass = 0; pass < 2; pass++)
   {
      int kind = pass;   // 0 swing (BSL/SSL), 1 equal highs/lows
      if(kind == 0 && !On(F_LIQ)) continue;
      if(kind == 1 && !On(F_EQ)) continue;
      int cntU[2] = {0, 0}, cntS[2] = {0, 0};
      int n = ArraySize(g_lq);
      for(int i = n - 1; i >= 0; i--)
      {
         if(g_lq[i].kind != kind || g_lq[i].created < g_start) continue;
         int k = (g_lq[i].dir == 1) ? 0 : 1;
         string nm = (kind == 1) ? (g_lq[i].dir == 1 ? "EQH $$$" : "EQL $$$") : (g_lq[i].dir == 1 ? "BSL" : "SSL");
         ENUM_ANCHOR_POINT an = (g_lq[i].dir == 1) ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER;
         if(!g_lq[i].swept)
         {
            if((g_lq[i].dir == 1 && g_lq[i].price < px) || (g_lq[i].dir == -1 && g_lq[i].price > px)) continue;
            if(cntU[k] >= InpMaxLiq) continue;
            cntU[k]++;
            color c = (kind == 1) ? InpLiqColor : (g_lq[i].dir == 1 ? InpBearColor : InpBullColor);
            TL(g_t[g_lq[i].b1], g_lq[i].price, fut, g_lq[i].price, c, kind == 1 ? STYLE_DOT : STYLE_DASH, 1);
            Txt(fut, g_lq[i].price, nm + " " + Px(g_lq[i].price), c, 7, an);
         }
         else if(On(F_FAILED) || kind == 1)
         {
            if(cntS[k] >= 2 || g_lq[i].sbar < 0) continue;
            cntS[k]++;
            TL(g_t[g_lq[i].b1], g_lq[i].price, g_t[g_lq[i].sbar], g_lq[i].price, InpFailColor, STYLE_DOT, 1);
            Txt(g_t[g_lq[i].sbar], g_lq[i].price, "$ " + nm + " taken", InpFailColor, 6,
                g_lq[i].dir == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
         }
      }
   }
   if(On(F_PDH))
   {
      ENUM_TIMEFRAMES tfs[2] = {PERIOD_D1, PERIOD_W1};
      string hn[2] = {"PDH", "PWH"}, ln[2] = {"PDL", "PWL"};
      for(int k = 0; k < 2; k++)
      {
         if(PeriodSeconds(tfs[k]) <= PeriodSeconds()) continue;
         double h = iHigh(_Symbol, tfs[k], 1), l = iLow(_Symbol, tfs[k], 1);
         double ch = iHigh(_Symbol, tfs[k], 0), cl = iLow(_Symbol, tfs[k], 0);
         datetime t = iTime(_Symbol, tfs[k], 1);
         if(h <= 0 || t <= 0) continue;
         datetime t2 = FT(16);
         TL(t, h, t2, h, InpLiqColor, k == 0 ? STYLE_DASH : STYLE_DASHDOTDOT, 1);
         TL(t, l, t2, l, InpLiqColor, k == 0 ? STYLE_DASH : STYLE_DASHDOTDOT, 1);
         Txt(t2, h, hn[k] + " " + Px(h) + (ch > h ? " (taken)" : ""), InpLiqColor, 7, ANCHOR_RIGHT_LOWER);
         Txt(t2, l, ln[k] + " " + Px(l) + (cl < l ? " (taken)" : ""), InpLiqColor, 7, ANCHOR_RIGHT_UPPER);
      }
   }
}

//==================================================================
// DRAWING - ZONES (nearest N to price, inside proximity)
//==================================================================
bool InCat(int i, int cat)
{
   int k = g_z[i].kind, d = g_z[i].dir, s = g_z[i].state;
   bool live = (s <= 1 && g_z[i].result != 1);
   switch(cat)
   {
      case 0: return k == 0 && d == 1 && live;
      case 1: return k == 0 && d == -1 && live;
      case 2: return k != 1 && s == 2;
      case 3: return k == 2 && live;
      case 4: return k == 1 && d == 1 && live;
      case 5: return k == 1 && d == -1 && live;
      case 6: return k == 1 && s == 2;
   }
   return false;
}

bool UsedCat(int i, int cat)
{
   int k = g_z[i].kind, d = g_z[i].dir;
   if(g_z[i].result != 1) return false;
   switch(cat)
   {
      case 0: return k == 0 && d == 1;
      case 1: return k == 0 && d == -1;
      case 3: return k == 2;
      case 4: return k == 1 && d == 1;
      case 5: return k == 1 && d == -1;
   }
   return false;
}

void DrawOneZone(int i, int cat, bool used)
{
   SZone z = g_z[i];
   color base;
   string nm;
   switch(cat)
   {
      case 0:  base = InpBullColor;    nm = z.internal ? "iOB+" : "OB+"; break;
      case 1:  base = InpBearColor;    nm = z.internal ? "iOB-" : "OB-"; break;
      case 2:  base = InpBreakerColor; nm = (z.dir == 1) ? "BRKR- (failed OB+)" : "BRKR+ (failed OB-)"; break;
      case 3:  base = InpMBColor;      nm = (z.dir == 1) ? "MB+" : "MB-"; break;
      case 4:  base = InpFVGBull;      nm = "FVG+"; break;
      case 5:  base = InpFVGBear;      nm = "FVG-"; break;
      default: base = InpIFVGColor;    nm = (z.dir == 1) ? "IFVG-" : "IFVG+"; break;
   }
   datetime t1 = g_t[z.bar];
   datetime t2 = used ? g_t[IMax(z.rbar, z.bar + 1)] : FT(6);
   double alpha = used ? 0.14 : (z.state == 1 ? 0.20 : 0.34);
   Fill(t1, z.top, t2, z.bottom, base, alpha);
   if(!used && (cat == 4 || cat == 5))
   {
      double ce = (z.top + z.bottom) / 2.0;
      TL(t1, ce, t2, ce, Blend(base, 0.7), STYLE_DOT, 1);    // consequent encroachment
   }
   string t = nm + (used ? " " + SYM_OK : (z.state == 1 && cat != 2 && cat != 6 ? " (tapped)" : ""));
   Txt(t2, (z.top + z.bottom) / 2.0, t, base, 6, used ? ANCHOR_RIGHT : ANCHOR_LEFT);
}

void DrawZoneCat(int cat, int feature)
{
   if(!On(feature)) return;
   double px = g_c[g_total - 1];
   double lim = InpProxATR * g_atr[g_total - 2];
   int n = ArraySize(g_z);
   int idx[]; double dist[];
   int m = 0;
   for(int i = 0; i < n; i++)
   {
      if(g_z[i].created < g_start || !InCat(i, cat)) continue;
      double d = (px > g_z[i].top) ? px - g_z[i].top : (px < g_z[i].bottom ? g_z[i].bottom - px : 0.0);
      if(d > lim) continue;
      ArrayResize(idx, m + 1); ArrayResize(dist, m + 1);
      idx[m] = i; dist[m] = d; m++;
   }
   for(int k = 0; k < InpMaxZones && k < m; k++)
   {
      int best = k;
      for(int j = k + 1; j < m; j++) if(dist[j] < dist[best]) best = j;
      int ti = idx[k]; idx[k] = idx[best]; idx[best] = ti;
      double td = dist[k]; dist[k] = dist[best]; dist[best] = td;
      DrawOneZone(idx[k], cat, false);
   }
   if(InpShowUsed && cat != 2 && cat != 6)
   {
      int cnt = 0;
      for(int i = n - 1; i >= 0 && cnt < 2; i--)
      {
         if(g_z[i].created < g_start || !UsedCat(i, cat) || g_z[i].rbar < 0) continue;
         cnt++;
         DrawOneZone(i, cat, true);
      }
   }
}

void DrawHTFFVG()
{
   if(!On(F_HTFFVG)) return;
   double px = g_c[g_total - 1];
   double lim = InpProxATR * 2.0 * g_atr[g_total - 2];
   int cnt = 0;
   for(int i = ArraySize(g_hf) - 1; i >= 0 && cnt < InpMaxZones * 2; i--)
   {
      if(g_hf[i].t1 != 0 || g_hf[i].t0 < g_t[g_start]) continue;
      double d = (px > g_hf[i].top) ? px - g_hf[i].top : (px < g_hf[i].bottom ? g_hf[i].bottom - px : 0.0);
      if(d > lim) continue;
      cnt++;
      color c = (g_hf[i].dir == 1) ? InpFVGBull : InpFVGBear;
      Box(g_hf[i].t0, g_hf[i].top, FT(10), g_hf[i].bottom, c, false, STYLE_DASH);
      Txt(FT(10), g_hf[i].top, TFName(g_htf[0]) + " FVG" + (g_hf[i].dir == 1 ? "+" : "-"), c, 7, ANCHOR_RIGHT_LOWER);
   }
}

//==================================================================
// DRAWING - FIB / SESSIONS / PATTERNS / MODEL / SMT
//==================================================================
void DrawFib()
{
   if(!(g_sw.hasH && g_sw.hasL)) return;
   if(!On(F_FIB) && !On(F_OTE) && !On(F_PD)) return;
   double top = g_sw.trailTop, bot = g_sw.trailBot, R = top - bot;
   if(R <= 0) return;
   int dir = (g_sw.trend >= 0) ? 1 : -1;
   int sb  = IMin(g_sw.trailTopBar, g_sw.trailBotBar);
   if(sb < 0) return;
   datetime t1 = g_t[sb], t2 = FT(14), tl = FT(15);
   double eq = (top + bot) / 2.0;
   if(On(F_PD))
   {
      Box(t1, top, t2, eq, Blend(InpBearColor, 0.5), false, STYLE_DOT);
      Box(t1, eq, t2, bot, Blend(InpBullColor, 0.5), false, STYLE_DOT);
      Txt(t1, top, "PREMIUM", InpBearColor, 7, ANCHOR_LEFT_LOWER);
      Txt(t1, bot, "DISCOUNT", InpBullColor, 7, ANCHOR_LEFT_UPPER);
      TL(t1, eq, t2, eq, clrSilver, STYLE_DASH, 1);
      Txt(tl, eq, "EQ 0.5  " + Px(eq), clrSilver, 7, ANCHOR_LEFT);
   }
   if(On(F_FIB))
   {
      double lv[] = {0.0, 0.236, 0.382, 0.5, 0.618, 0.705, 0.786, 1.0};
      for(int i = 0; i < ArraySize(lv); i++)
      {
         double pr = (dir == 1) ? top - lv[i] * R : bot + lv[i] * R;
         TL(t1, pr, t2, pr, InpFibColor, STYLE_DOT, 1);
         Txt(tl, pr, DoubleToString(lv[i], 3) + "  " + Px(pr), InpFibColor, 7, ANCHOR_LEFT);
      }
      double ex[] = {0.272, 0.618, 1.0};
      for(int i = 0; i < ArraySize(ex); i++)
      {
         double pr = (dir == 1) ? top + ex[i] * R : bot - ex[i] * R;
         TL(t1, pr, t2, pr, InpFibColor, STYLE_DASHDOT, 1);
         Txt(tl, pr, "-" + DoubleToString(ex[i], 3) + " TGT " + Px(pr), InpFibColor, 7, ANCHOR_LEFT);
      }
   }
   if(On(F_OTE))
   {
      double p1 = (dir == 1) ? top - 0.62 * R : bot + 0.62 * R;
      double p2 = (dir == 1) ? top - 0.79 * R : bot + 0.79 * R;
      double p3 = (dir == 1) ? top - 0.705 * R : bot + 0.705 * R;
      Fill(t1, p1, t2, p2, InpFibColor, 0.16);
      TL(t1, p3, t2, p3, InpFibColor, STYLE_DOT, 1);
      Txt(t2, p1, (dir == 1 ? "BUY OTE 0.62-0.79" : "SELL OTE 0.62-0.79"), InpFibColor, 7, dir == 1 ? ANCHOR_RIGHT_LOWER : ANCHOR_RIGHT_UPPER);
   }
}

void DrawSessions()
{
   if(!On(F_SESS) || PeriodSeconds() > 3600) return;
   datetime from = g_t[g_total - 1] - (datetime)(InpSessDays * 86400);
   int cur = -1, sb = -1;
   double hi = 0, lo = 0;
   for(int b = g_start; b <= g_total; b++)
   {
      int k = (b < g_total && g_t[b] >= from) ? SessIndex(g_t[b]) : -1;
      if(k != cur || b == g_total)
      {
         if(cur >= 0 && sb >= 0)
         {
            int eb = b - 1;
            if(InpSessFill) Fill(g_t[sb], hi, g_t[eb] + PeriodSeconds() - 1, lo, g_sessClr[cur], 0.10);
            else            Box(g_t[sb], hi, g_t[eb] + PeriodSeconds() - 1, lo, g_sessClr[cur], false, STYLE_DOT);
            Txt(g_t[sb], hi, g_sessName[cur] + "  " + SessHours(cur), g_sessClr[cur], 6, ANCHOR_LEFT_LOWER);
            if(cur == 0) TL(g_t[sb], (hi + lo) / 2.0, g_t[eb], (hi + lo) / 2.0, g_sessClr[cur], STYLE_DOT, 1);
         }
         if(b == g_total) break;
         cur = k; sb = b; hi = g_h[b]; lo = g_l[b];
      }
      else if(cur >= 0) { hi = MathMax(hi, g_h[b]); lo = MathMin(lo, g_l[b]); }
   }
}

void DrawSilverBullet()
{
   if(!On(F_SB) || PeriodSeconds() > 1800) return;     // 1-hour windows: M30 or lower
   datetime from = g_t[g_total - 1] - (datetime)(InpSessDays * 86400);
   int cur = -1, sb = -1;
   double hi = 0, lo = 0;
   for(int b = g_start; b <= g_total; b++)
   {
      int k = (b < g_total && g_t[b] >= from) ? SBIndex(g_t[b]) : -1;
      if(k != cur || b == g_total)
      {
         if(cur >= 0 && sb >= 0)
         {
            Box(g_t[sb], hi, g_t[b - 1] + PeriodSeconds() - 1, lo, clrGold, false, STYLE_DASH);
            Txt(g_t[sb], hi, g_sbName[cur], clrGoldenrod, 6, ANCHOR_LEFT_LOWER);
         }
         if(b == g_total) break;
         cur = k; sb = b; hi = g_h[b]; lo = g_l[b];
      }
      else if(cur >= 0) { hi = MathMax(hi, g_h[b]); lo = MathMin(lo, g_l[b]); }
   }
}

void DrawAMD()
{
   if(!On(F_AMD) || !g_amdOk) return;
   int n = ArraySize(g_amd);
   for(int i = IMax(0, n - InpAMDDays); i < n; i++)
   {
      SAmd a = g_amd[i];
      if(a.aS < 0 || a.aHi <= a.aLo) continue;
      Fill(g_t[a.aS], a.aHi, g_t[a.aE] + PeriodSeconds() - 1, a.aLo, clrMediumPurple, 0.14);
      Txt(g_t[a.aS], a.aHi, "A  ACCUMULATION", clrMediumPurple, 7, ANCHOR_LEFT_LOWER);
      if(a.mDir == 0 || a.mBar < 0) continue;
      color mc = (a.mDir == 1) ? InpBullColor : InpBearColor;
      double lvl = (a.mDir == 1) ? a.aLo : a.aHi;
      TL(g_t[a.aE], lvl, g_t[a.mBar], lvl, mc, STYLE_DOT, 1);
      Txt(g_t[a.mBar], a.mPx, a.mDir == 1 ? "M  JUDAS " + SYM_DN + " Asia low swept" : "M  JUDAS " + SYM_UP + " Asia high swept",
          mc, 7, a.mDir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
      if(a.cBar >= 0)
      {
         string r = (a.state == 2) ? " " + SYM_OK : (a.state == -1 ? " " + SYM_X : "");
         color dc = (a.state == -1) ? InpFailColor : mc;
         Txt(g_t[a.cBar], a.mDir == 1 ? g_h[a.cBar] : g_l[a.cBar], "D  DISTRIBUTION " + (a.mDir == 1 ? SYM_UP : SYM_DN) + r,
             dc, 7, a.mDir == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      }
   }
}

void DrawMidnight()
{
   if(!On(F_MOPEN) || !g_amdOk) return;
   int n = ArraySize(g_amd);
   for(int i = IMax(0, n - InpAMDDays); i < n; i++)
   {
      if(g_amd[i].moBar < 0) continue;
      datetime t2 = (i == n - 1) ? FT(6) : g_t[g_amd[i].eBar];
      TL(g_t[g_amd[i].moBar], g_amd[i].mo, t2, g_amd[i].mo, clrDodgerBlue, STYLE_DASH, 1);
      Txt(t2, g_amd[i].mo, "MIDNIGHT OPEN " + Px(g_amd[i].mo), clrDodgerBlue, 6, ANCHOR_RIGHT_LOWER);
   }
}

void DrawPatterns()
{
   if(!On(F_PAT)) return;
   int cnt = 0;
   for(int i = ArraySize(g_pt) - 1; i >= 0 && cnt < InpMaxPat; i--)
   {
      SPat p = g_pt[i];
      if(p.pb[0] < g_start) continue;
      if(p.state == -2 || p.state == -3) continue;
      if(p.state == -1 && !On(F_FAILED)) continue;
      cnt++;
      color c = (p.state == -1) ? InpFailColor : (p.dir == 1 ? InpBullColor : InpBearColor);
      for(int k = 0; k < p.n - 1; k++) TL(g_t[p.pb[k]], p.pp[k], g_t[p.pb[k + 1]], p.pp[k + 1], c, STYLE_SOLID, 2);
      int endb = (p.cbar > 0) ? p.cbar : g_total - 1;
      TL(g_t[p.nb1], p.np1, g_t[endb], LineAt(p.nb1, p.np1, p.nb2, p.np2, endb), c, STYLE_DASH, 1);
      if(p.kind >= 4) TL(g_t[p.ob1], p.op1, g_t[endb], LineAt(p.ob1, p.op1, p.ob2, p.op2, endb), c, STYLE_DASH, 1);
      int top = 0;
      for(int k = 1; k < p.n; k++)
         if((p.dir == -1 && p.pp[k] > p.pp[top]) || (p.dir == 1 && p.pp[k] < p.pp[top])) top = k;
      string st = (p.state == 0) ? " (forming)" : (p.state == 1 ? " - ACTIVE" : (p.state == 2 ? " " + SYM_OK + " target hit" : " " + SYM_X + " failed"));
      Txt(g_t[p.pb[top]], p.pp[top], g_patName[p.kind] + st, c, 8, p.dir == -1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      if(p.cbar > 0)
      {
         int e2 = IMin(p.cbar + 12, g_total - 1);
         if(p.rbar > 0) e2 = p.rbar;
         TL(g_t[p.cbar], p.entry, g_t[e2], p.entry, clrSilver, STYLE_SOLID, 1);
         TL(g_t[p.cbar], p.sl, g_t[e2], p.sl, InpBearColor, STYLE_DOT, 1);
         TL(g_t[p.cbar], p.tp, g_t[e2], p.tp, InpBullColor, STYLE_DOT, 1);
         Txt(g_t[p.cbar], p.entry, "Entry", clrSilver, 6, ANCHOR_RIGHT);
         Txt(g_t[p.cbar], p.sl, "Stoploss", InpBearColor, 6, ANCHOR_RIGHT);
         Txt(g_t[p.cbar], p.tp, "Target", InpBullColor, 6, ANCHOR_RIGHT);
      }
   }
}

void DrawSMT()
{
   if(!On(F_SMT)) return;
   int cnt = 0;
   for(int i = ArraySize(g_smt) - 1; i >= 0 && cnt < 6; i--)
   {
      if(g_smt[i].a < g_start) continue;
      cnt++;
      color c = (g_smt[i].dir == 1) ? InpBullColor : InpBearColor;
      TL(g_t[g_smt[i].a], g_smt[i].pa, g_t[g_smt[i].b], g_smt[i].pb, c, STYLE_SOLID, 2);
      Txt(g_t[g_smt[i].b], g_smt[i].pb, g_smt[i].dir == 1 ? "SMT+" : "SMT-", c, 7, g_smt[i].dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
   }
}

string Grade(int g) { return g >= 7 ? "A+" : (g >= 5 ? "A" : "B"); }

void DrawModel()
{
   if(!On(F_MODEL)) return;
   int cnt = 0;
   for(int i = ArraySize(g_tr) - 1; i >= 0 && cnt < InpMaxTrades; i--)
   {
      STrade t = g_tr[i];
      if(t.setup < g_start) continue;
      if(t.state == -2 || t.state == -3) { if(i != ArraySize(g_tr) - 1) continue; }
      if(t.state == -1 && !On(F_FAILED)) continue;
      cnt++;
      bool live = (t.state == 0 || t.state == 1);
      datetime t1 = g_t[t.setup];
      datetime t2 = live ? FT(10) : g_t[IMax(t.rbar, t.setup + 1)];
      color cTP = InpBullColor, cSL = InpBearColor;
      if(t.state != 0) { Fill(t1, t.entry, t2, t.tp, cTP, 0.22); Fill(t1, t.entry, t2, t.sl, cSL, 0.22); }
      else             { Box(t1, t.entry, t2, t.tp, cTP, false, STYLE_DOT); Box(t1, t.entry, t2, t.sl, cSL, false, STYLE_DOT); }
      TL(t1, t.entry, t2, t.entry, clrSilver, STYLE_SOLID, 1);
      string res;
      switch(t.state)
      {
         case 0:  res = "PENDING (IOFED limit)"; break;
         case 1:  res = "ACTIVE"; break;
         case 2:  res = SYM_OK + " TP HIT"; break;
         case -1: res = SYM_X + " SL HIT"; break;
         case -2: res = "expired"; break;
         default: res = "missed (no retrace)"; break;
      }
      color lc = (t.dir == 1) ? InpBullColor : InpBearColor;
      if(t.state == -1) lc = InpFailColor;
      Txt(t1, t.tp, "ICT M1 " + (t.dir == 1 ? "BUY " : "SELL ") + Grade(t.grade) + " (" +
          IntegerToString(t.grade) + "/" + IntegerToString(NCHK) + ")  " + res, lc, 7, t.dir == 1 ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER);
      Txt(t2, t.entry, "Entry " + Px(t.entry), clrSilver, 6, ANCHOR_LEFT);
      Txt(t2, t.sl, "SL " + Px(t.sl), cSL, 6, ANCHOR_LEFT);
      Txt(t2, t.tp, "TP 1:" + DoubleToString(InpRR, 1) + " " + Px(t.tp), cTP, 6, ANCHOR_LEFT);
      Txt(g_t[t.ext], t.extP, t.grab ? "LIQ GRAB" : "FAILED SWING", lc, 6, t.dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
      Fill(g_t[t.fvgBar], t.fvgTop, g_t[t.setup], t.fvgBot, t.dir == 1 ? InpFVGBull : InpFVGBear, 0.35);
   }
}

void DrawAll()
{
   ObjectsDeleteAll(0, PFX + "o");
   g_obj = 0;
   g_rn = 0;
   if(g_total < 10) return;
   DrawSessions();
   DrawSilverBullet();
   DrawAMD();
   DrawMidnight();
   DrawFib();
   DrawHTFFVG();
   DrawZoneCat(0, F_BULLOB);
   DrawZoneCat(1, F_BEAROB);
   DrawZoneCat(2, F_BREAKER);
   DrawZoneCat(3, F_MB);
   DrawZoneCat(4, F_BULLFVG);
   DrawZoneCat(5, F_BEARFVG);
   DrawZoneCat(6, F_IFVG);
   DrawLiquidity();
   DrawStructure();
   DrawPatterns();
   DrawSMT();
   DrawModel();
   Render();
   // keep buttons and panel above the freshly drawn chart objects
   ObjectsDeleteAll(0, PFX + "D_");
   g_prevRows = 0;
   ObjectsDeleteAll(0, PFX + "B_");
   DrawButtons();
}

//==================================================================
// BUTTONS
//==================================================================
string GVName(int i) { return PFX + "v3_" + IntegerToString(ChartID()) + "_" + IntegerToString(i); }

void LoadStates()
{
   for(int i = 0; i < NF; i++)
   {
      string n = GVName(i);
      g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : g_defOn[i];
   }
   string pn = GVName(99);
   g_page = GlobalVariableCheck(pn) ? (int)GlobalVariableGet(pn) : 0;
   if(g_page < 0 || g_page > 3) g_page = 0;
}

void SaveStates()
{
   for(int i = 0; i < NF; i++) GlobalVariableSet(GVName(i), g_on[i] ? 1.0 : 0.0);
   GlobalVariableSet(GVName(99), g_page);
}

// in the suite only the buttons of the selected method are shown
bool BtnShown(int i)
{
   int a = Hub_Active();
   if(a < 0) return true;
   if(a > 3 || i == B_PAGE) return false;
   return g_grp[i] < 0 || g_grp[i] == a;
}

int BtnRows()
{
   int cols = IMax(1, InpPanelRight ? InpBtnCols : InpBtnPerRow), c = 0;
   for(int i = 0; i < NB; i++) if(BtnShown(i)) c++;
   return (c + cols - 1) / cols;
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

int PanelX() { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - InpPanelW - 10; }


void DrawButtons()
{
   int h = 18, gap = 2;
   int cols = IMax(1, InpPanelRight ? InpBtnCols : InpBtnPerRow);
   int bw   = InpPanelRight ? (InpPanelW - gap * (cols - 1)) / cols : InpBtnW;
   int x0   = InpPanelRight ? PanelX() : InpBtnX;
   int y0   = InpPanelRight ? InpPanelY : InpBtnY;
   int vi = 0;
   for(int i = 0; i < NB; i++)
   {
      string n = PFX + "B_" + IntegerToString(i);
      if(!BtnShown(i)) { ObjectDelete(0, n); continue; }
      int row = vi / cols, col = vi % cols;
      vi++;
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
      ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x0 + col * (bw + gap));
      ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y0 + row * (h + gap));
      ObjectSetInteger(0, n, OBJPROP_XSIZE, bw);
      ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
      ObjectSetString(0, n, OBJPROP_TEXT, (i == B_PAGE) ? g_pageName[g_page] : g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, g_btnTip[i]);
      color bg, fg;
      if(i >= NF)     { bg = C'30,60,110'; fg = clrWhite; }
      else if(g_on[i]) { bg = C'0,105,85';  fg = clrWhite; }
      else             { bg = C'45,45,55';  fg = C'140,140,150'; }
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
      ObjectSetInteger(0, n, OBJPROP_COLOR, fg);
      ObjectSetInteger(0, n, OBJPROP_BORDER_COLOR, C'20,20,25');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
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

string TrendStr(int t) { return t == 1 ? "BULLISH " + SYM_UP : (t == -1 ? "BEARISH " + SYM_DN : "RANGING"); }
color  TrendClr(int t) { return t == 1 ? InpBullColor : (t == -1 ? InpBearColor : clrSilver); }

string StatStr(int s, int f, color &c)
{
   int tot = s + f;
   if(tot == 0) { c = clrSilver; return "no data yet"; }
   double p = 100.0 * s / tot;
   c = (p >= 60) ? InpBullColor : (p < 40 ? InpBearColor : clrKhaki);
   return StringFormat("%3d %s %3d %s  %5.1f%%", s, SYM_OK, f, SYM_X, p);
}

string LastEvent(bool internal, color &c)
{
   for(int i = ArraySize(g_ev) - 1; i >= 0; i--)
   {
      if(g_ev[i].kind > 1 || g_ev[i].internal != internal) continue;
      c = (g_ev[i].result == -1) ? InpFailColor : TrendClr(g_ev[i].dir);
      string r = (g_ev[i].result == 1) ? SYM_OK : (g_ev[i].result == -1 ? SYM_X + " FAILED" : "...");
      return (g_ev[i].dir == 1 ? "Bull " : "Bear ") + (g_ev[i].kind == 1 ? "CHoCH" : "BOS") +
             "  " + IntegerToString(g_total - 2 - g_ev[i].brk) + " bars  " + r;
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
   if(g_z[bi].state == 2) nm = (g_z[bi].kind == 1) ? "IFVG" : "BRKR";
   else nm = (g_z[bi].kind == 1) ? "FVG" : (g_z[bi].kind == 2 ? "MB" : "OB");
   string inside = (bd == 0) ? " INSIDE" : " " + IntegerToString((int)(bd / _Point)) + "p";
   return nm + " " + Px(g_z[bi].bottom) + "-" + Px(g_z[bi].top) + inside;
}

string NearestLiq(int dir, double px)
{
   double p = NearestLiqBeyond(dir, px, g_total);
   if(p == 0.0) return "none";
   return Px(p) + "  (" + IntegerToString((int)(MathAbs(p - px) / _Point)) + "p)";
}

void DrawDashboard(double px)
{
   if(!On(F_DASH) || g_total < 10)
   {
      ObjectsDeleteAll(0, PFX + "D_");
      g_prevRows = 0;
      return;
   }
   int pg = Hub_Active();
   if(pg > 3) { ObjectsDeleteAll(0, PFX + "D_"); g_prevRows = 0; return; }
   if(pg < 0) pg = g_page;
   g_dn = 0;
   color accent = clrGold, txt = C'200,205,215', cc = clrSilver;
   string v;
   string ttl[4] = {"SMC - SMART MONEY CONCEPTS", "ICT - INNER CIRCLE TRADER", "AMD - POWER OF 3", "CHART PATTERNS"};
   AddRow(ttl[pg], "", accent, 1);
   AddRow("Symbol", _Symbol + "  " + TFName((ENUM_TIMEFRAMES)_Period) + "  " + Px(px), txt, 0);
   double top = g_sw.trailTop, bot = g_sw.trailBot, R = top - bot;
   bool rangeOk = (g_sw.hasH && g_sw.hasL && R > 0);
   double pct = rangeOk ? 100.0 * (px - bot) / R : 50.0;

   if(pg == 0)          // ---------------- SMC ----------------
   {
      AddRow("MARKET STRUCTURE", "", accent, 2);
      AddRow("Swing Trend",    TrendStr(g_sw.trend), TrendClr(g_sw.trend), 0);
      AddRow("Internal Trend", TrendStr(g_in.trend), TrendClr(g_in.trend), 0);
      v = LastEvent(false, cc); AddRow("Last Swing",    v, cc, 0);
      v = LastEvent(true,  cc); AddRow("Last Internal", v, cc, 0);
      AddRow("PRICE LOCATION", "", accent, 2);
      if(rangeOk)
      {
         string z = (pct > 55) ? "PREMIUM" : (pct < 45 ? "DISCOUNT" : "EQUILIBRIUM");
         AddRow("Dealing Range", Px(bot) + " - " + Px(top), txt, 0);
         AddRow("Zone", z + "  " + DoubleToString(pct, 1) + "%", (pct > 55) ? InpBearColor : (pct < 45 ? InpBullColor : clrSilver), 0);
      }
      v = NearestPOI(1, px, cc);  AddRow("Bull POI", v, cc, 0);
      v = NearestPOI(-1, px, cc); AddRow("Bear POI", v, cc, 0);
      AddRow("BSL above", NearestLiq(1, px), InpLiqColor, 0);
      AddRow("SSL below", NearestLiq(-1, px), InpLiqColor, 0);
      AddRow("SUCCESS / FAILED", "", accent, 2);
      v = StatStr(st_bosS, st_bosF, cc); AddRow("BOS", v, cc, 0);
      v = StatStr(st_chS,  st_chF,  cc); AddRow("CHoCH", v, cc, 0);
      v = StatStr(st_swS,  st_swF,  cc); AddRow("Liq Sweep", v, cc, 0);
      v = StatStr(st_obS,  st_obF,  cc); AddRow("OB / MB", v, cc, 0);
      v = StatStr(st_fvS,  st_fvF,  cc); AddRow("FVG", v, cc, 0);
      string bias; color bc;
      if(g_sw.trend == 1 && g_in.trend != -1)       { bias = "BULLISH - buy discount POIs"; bc = InpBullColor; }
      else if(g_sw.trend == -1 && g_in.trend != 1)  { bias = "BEARISH - sell premium POIs"; bc = InpBearColor; }
      else                                          { bias = "PULLBACK / CONFLICT - wait"; bc = clrKhaki; }
      AddRow("SMC BIAS", bias, bc, 0);
   }
   else if(pg == 1)     // ---------------- ICT ----------------
   {
      AddRow("HTF BIAS", "", accent, 2);
      int agree = 0, valid = 0;
      for(int k = 0; k < 3; k++)
      {
         string nm = TFName(g_htf[k]);
         if(!g_htfValid[k]) { AddRow(nm, "n/a", clrSilver, 0); continue; }
         if(!g_htfOk[k])    { AddRow(nm, "loading...", clrSilver, 0); continue; }
         int t = HTFNow(k); valid++;
         if(t == g_sw.trend && t != 0) agree++;
         AddRow(nm, TrendStr(t), TrendClr(t), 0);
      }
      AddRow("Alignment", IntegerToString(agree) + "/" + IntegerToString(valid) + " agree with chart",
             (valid > 0 && agree == valid) ? TrendClr(g_sw.trend) : clrKhaki, 0);
      AddRow("TIME & PRICE", "", accent, 2);
      if(PeriodSeconds() <= 3600)
      {
         int s = SessIndex(TimeCurrent());
         AddRow("Session", s >= 0 ? SYM_DOT + " " + g_sessName[s] : "between sessions", s >= 0 ? g_sessClr[s] : clrSilver, 0);
         int sbi = (PeriodSeconds() <= 1800) ? SBIndex(TimeCurrent()) : -1;
         AddRow("Silver Bullet", sbi >= 0 ? SYM_DOT + " ACTIVE " + g_sbName[sbi] : "not active", sbi >= 0 ? clrGold : clrSilver, 0);
      }
      else AddRow("Session", "use M1-H1 chart", clrSilver, 0);
      if(rangeOk)
      {
         string o = "outside"; color oc = clrSilver;
         if(px <= top - 0.62 * R && px >= top - 0.79 * R) { o = "IN BUY OTE"; oc = InpBullColor; }
         if(px >= bot + 0.62 * R && px <= bot + 0.79 * R) { o = "IN SELL OTE"; oc = InpBearColor; }
         AddRow("OTE 0.62-0.79", o, oc, 0);
         AddRow("Prem / Disc", DoubleToString(pct, 1) + "% of range", (pct > 55) ? InpBearColor : (pct < 45 ? InpBullColor : clrSilver), 0);
      }
      AddRow("ICT MODEL 1 - LATEST", "", accent, 2);
      int nt = ArraySize(g_tr);
      if(nt > 0)
      {
         STrade t = g_tr[nt - 1];
         string st;
         switch(t.state)
         {
            case 0:  st = "PENDING limit @ " + Px(t.entry); break;
            case 1:  st = "ACTIVE"; break;
            case 2:  st = "TP HIT " + SYM_OK; break;
            case -1: st = "SL HIT " + SYM_X; break;
            case -2: st = "EXPIRED"; break;
            default: st = "MISSED"; break;
         }
         AddRow("Setup", (t.dir == 1 ? "BUY " : "SELL ") + Grade(t.grade) + " " + IntegerToString(t.grade) + "/" + IntegerToString(NCHK) +
                "  " + IntegerToString(g_total - 2 - t.setup) + " bars ago", t.dir == 1 ? InpBullColor : InpBearColor, 0);
         AddRow("Status", st, txt, 0);
         AddRow("Entry/SL/TP", Px(t.entry) + " / " + Px(t.sl) + " / " + Px(t.tp), txt, 0);
         for(int k = 0; k < NCHK; k++)
            AddRow(t.chk[k] ? "  [x]" : "  [ ]", g_chkName[k], t.chk[k] ? InpBullColor : clrDimGray, 0);
      }
      else AddRow("Setup", "none yet in history", clrSilver, 0);
      v = StatStr(st_mdS, st_mdF, cc); AddRow("Model 1 stats", v, cc, 0);
      AddRow("SMT", g_cmpOn ? (g_cmpOk ? IntegerToString(ArraySize(g_smt)) + " divergences" : "loading " + InpSMTSymbol)
                            : "set SMT symbol in inputs", clrSilver, 0);
      int h1 = HTFNow(0);
      string bias; color bc;
      if(g_sw.trend == 1 && h1 == 1)        { bias = "BUYS @ discount / OTE"; bc = InpBullColor; }
      else if(g_sw.trend == -1 && h1 == -1) { bias = "SELLS @ premium / OTE"; bc = InpBearColor; }
      else                                  { bias = "WAIT - HTF / LTF conflict"; bc = clrKhaki; }
      AddRow("ICT BIAS", bias, bc, 0);
   }
   else if(pg == 2)     // ---------------- AMD ----------------
   {
      AddRow("TODAY (NY trading day)", "", accent, 2);
      int n = ArraySize(g_amd);
      if(!g_amdOk) AddRow("AMD", "use an M1-H1 chart", clrSilver, 0);
      else if(n > 0)
      {
         SAmd a = g_amd[n - 1];
         AddRow("Midnight open", a.moBar >= 0 ? Px(a.mo) + (px > a.mo ? "  price ABOVE" : "  price BELOW") : "not yet",
                a.moBar >= 0 ? (px > a.mo ? InpBullColor : InpBearColor) : clrSilver, 0);
         AddRow("A Accumulation", a.aS >= 0 ? Px(a.aLo) + " - " + Px(a.aHi) : "waiting for Asia", clrMediumPurple, 0);
         string m = "no Judas swing yet";
         if(a.mDir == 1)  m = "Asia LOW swept @ " + Px(a.mPx);
         if(a.mDir == -1) m = "Asia HIGH swept @ " + Px(a.mPx);
         AddRow("M Manipulation", m, a.mDir == 1 ? InpBullColor : (a.mDir == -1 ? InpBearColor : clrSilver), 0);
         string d = "-";
         if(a.state == 3)  d = "waiting: close back inside Asia + beyond midnight open";
         if(a.state == 1)  d = "CONFIRMED - target " + Px(a.mDir == 1 ? a.aHi : a.aLo);
         if(a.state == 2)  d = "TARGET HIT " + SYM_OK;
         if(a.state == -1) d = "FAILED " + SYM_X;
         AddRow("D Distribution", d, a.state == 2 || a.state == 1 ? TrendClr(a.mDir) : (a.state == -1 ? InpFailColor : clrSilver), 0);
         AddRow("AMD BIAS", g_amdBias == 1 ? "BULLISH " + SYM_UP + " (after Judas low)" : (g_amdBias == -1 ? "BEARISH " + SYM_DN + " (after Judas high)" : "NONE yet"),
                TrendClr(g_amdBias), 0);
         AddRow("LAST DAYS", "", accent, 2);
         for(int i = n - 2; i >= 0 && i >= n - 6; i--)
         {
            SAmd o = g_amd[i];
            string r = "no setup";
            color rc = clrSilver;
            if(o.mDir != 0)
            {
               r = (o.mDir == 1 ? "Judas low " + SYM_UP : "Judas high " + SYM_DN);
               if(o.state == 2)  { r += "  " + SYM_OK + " success"; rc = TrendClr(o.mDir); }
               if(o.state == -1) { r += "  " + SYM_X + " failed";  rc = InpFailColor; }
               if(o.state == 3)  r += "  not confirmed";
            }
            AddRow(TimeToString(g_t[o.eBar], TIME_DATE), r, rc, 0);
         }
      }
      v = StatStr(st_amdS, st_amdF, cc); AddRow("AMD stats", v, cc, 0);
   }
   else                 // ---------------- PATTERNS ----------------
   {
      AddRow("RECENT PATTERNS", "", accent, 2);
      int cnt = 0, pbias = 0;
      for(int i = ArraySize(g_pt) - 1; i >= 0 && cnt < 6; i--)
      {
         SPat p = g_pt[i];
         if(p.state == -2 || p.state == -3) continue;
         cnt++;
         string st = (p.state == 0) ? "forming" : (p.state == 1 ? "ACTIVE" : (p.state == 2 ? "target " + SYM_OK : "failed " + SYM_X));
         if(p.state == 1 && pbias == 0) pbias = p.dir;
         AddRow(g_patName[p.kind], st + "  " + IntegerToString(g_total - 2 - p.pb[p.n - 1]) + " bars",
                p.state == -1 ? InpFailColor : TrendClr(p.dir), 0);
      }
      if(cnt == 0) AddRow("Patterns", "none in history", clrSilver, 0);
      AddRow("SUCCESS / FAILED", "", accent, 2);
      v = StatStr(st_patS[0] + st_patS[1], st_patF[0] + st_patF[1], cc); AddRow("Double T/B", v, cc, 0);
      v = StatStr(st_patS[2] + st_patS[3], st_patF[2] + st_patF[3], cc); AddRow("H&S / iH&S", v, cc, 0);
      v = StatStr(st_patS[4] + st_patS[5], st_patF[4] + st_patF[5], cc); AddRow("Wedges", v, cc, 0);
      AddRow("PATTERN BIAS", pbias == 1 ? "BULLISH pattern active" : (pbias == -1 ? "BEARISH pattern active" : "no active pattern"), TrendClr(pbias), 0);
   }

   int rh = InpFontSize + 7, W = InpPanelRight ? InpPanelW : 370;
   int x  = InpPanelRight ? PanelX() : InpBtnX;
   int y  = (InpPanelRight ? InpPanelY : InpBtnY) + BtnRows() * 20 + 4;
   int vx = 112;
   WrapRows((int)((W - vx - 8) / (IMax(1, InpFontSize) * 0.75)));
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
// COMPUTE (on every new bar)
//==================================================================
void ResetState(SState &s)
{
   ZeroMemory(s);
   s.hBar = -1; s.lBar = -1;
   s.trailTop = -DBL_MAX; s.trailBot = DBL_MAX;
   s.trailTopBar = -1; s.trailBotBar = -1;
}

void Compute()
{
   int last  = g_total - 2;
   int start = IMax(IMax(InpSwingLen, IMax(InpInternalLen, InpPatLen)) * 2 + 3, g_total - InpLookback);
   g_start = start;
   ComputeATR(start);
   g_srvOff = (long)MathRound((double)(TimeTradeServer() - TimeGMT()) / 3600.0) * 3600;

   bool allOk = true;
   for(int k = 0; k < 3; k++)
   {
      g_htf[k] = ResolveHTF(k);
      g_htfValid[k] = (PeriodSeconds(g_htf[k]) > PeriodSeconds());
      g_htfOk[k] = false;
      if(!g_htfValid[k]) continue;
      if(k == 0) g_htfOk[k] = ComputeHTF(g_htf[k], g_ht0, g_hr0, g_hTop0, g_hBot0);
      if(k == 1) g_htfOk[k] = ComputeHTF(g_htf[k], g_ht1, g_hr1, g_hTop1, g_hBot1);
      if(k == 2) g_htfOk[k] = ComputeHTF(g_htf[k], g_ht2, g_hr2, g_hTop2, g_hBot2);
      if(!g_htfOk[k]) allOk = false;
   }
   if(g_htfValid[0] && !ComputeHTFFVG(g_htf[0])) allOk = false;
   g_cmpOk = LoadCompare(IMax(0, start - 10));
   if(g_cmpOn && !g_cmpOk) allOk = false;
   g_needRebuild = !allOk;

   ArrayResize(g_ev, 0); ArrayResize(g_z, 0);  ArrayResize(g_lq, 0); ArrayResize(g_lb, 0);
   ArrayResize(g_zz, 0); ArrayResize(g_pt, 0); ArrayResize(g_smt, 0);
   ArrayResize(g_cd, 0); ArrayResize(g_tr, 0);
   ResetState(g_sw); ResetState(g_in);
   g_lastSweepBull = -100000; g_lastSweepBear = -100000;
   ArrayInitialize(BuyBuf, EMPTY_VALUE);
   ArrayInitialize(SellBuf, EMPTY_VALUE);
   ArrayInitialize(TrendBuf, 0.0);

   ArrayResize(g_inTr, g_total); ArrayResize(g_htfB, g_total); ArrayResize(g_pdz, g_total);
   ArrayResize(g_amdB, g_total); ArrayResize(g_patB, g_total); ArrayResize(g_mdlB, g_total);
   ArrayInitialize(g_inTr, 0); ArrayInitialize(g_htfB, 0); ArrayInitialize(g_pdz, 0);
   ArrayInitialize(g_amdB, 0); ArrayInitialize(g_patB, 0); ArrayInitialize(g_mdlB, 0);

   for(int b = start; b <= last; b++)
   {
      UpdateEvents(b);
      UpdateZones(b);
      UpdateLiq(b);
      UpdatePatterns(b);
      UpdateTrades(b);
      ProcessStructure(g_in, b, InpInternalLen, true);
      ProcessStructure(g_sw, b, InpSwingLen, false);
      UpdateZZ(b);
      DetectFVG(b);
      UpdateCands(b);
      TrendBuf[b] = g_sw.trend;
      g_inTr[b] = g_in.trend;
      g_htfB[b] = HTFAt(0, g_t[b]);
      double rr = g_sw.trailTop - g_sw.trailBot;
      if(g_sw.hasH && g_sw.hasL && rr > 0)
      {
         double q = (g_c[b] - g_sw.trailBot) / rr;
         g_pdz[b] = (q < 0.45) ? 1 : (q > 0.55 ? -1 : 0);      // discount = bullish bias, premium = bearish
      }
   }
   ComputeAMD();
   RecordSeries();
   ComputeStats();
}

void DoAlerts()
{
   int lc = g_total - 2;
   string pre = _Symbol + " " + TFName((ENUM_TIMEFRAMES)_Period) + " SMC: ";
   int n = ArraySize(g_ev);
   for(int i = 0; i < n; i++)
   {
      if(g_ev[i].internal) continue;
      if(g_ev[i].brk == lc && g_ev[i].kind <= 1 && InpAlertStruct)
         Notify(pre + (g_ev[i].dir == 1 ? "Bullish " : "Bearish ") + (g_ev[i].kind == 1 ? "CHoCH" : "BOS") + " @ " + Px(g_ev[i].level));
      if(g_ev[i].brk == lc && g_ev[i].kind == 2 && InpAlertSweep)
         Notify(pre + (g_ev[i].dir == 1 ? "Sell-side" : "Buy-side") + " liquidity sweep @ " + Px(g_ev[i].level));
      if(g_ev[i].kind <= 1 && g_ev[i].result == -1 && g_ev[i].rbar == lc && InpAlertStruct)
         Notify(pre + "FAILED " + (g_ev[i].kind == 1 ? "CHoCH" : "BOS") + " (trap) @ " + Px(g_ev[i].level));
   }
   n = ArraySize(g_pt);
   for(int i = 0; i < n; i++)
      if(g_pt[i].cbar == lc && InpAlertPattern)
         Notify(pre + g_patName[g_pt[i].kind] + " confirmed. Entry " + Px(g_pt[i].entry) + " SL " + Px(g_pt[i].sl) + " TP " + Px(g_pt[i].tp));
   n = ArraySize(g_tr);
   for(int i = 0; i < n; i++)
   {
      if(!InpAlertModel) break;
      string side = (g_tr[i].dir == 1) ? "BUY " : "SELL ";
      if(g_tr[i].setup == lc)
         Notify(pre + "ICT Model 1 " + side + Grade(g_tr[i].grade) + " setup - limit " + Px(g_tr[i].entry) + " SL " + Px(g_tr[i].sl) + " TP " + Px(g_tr[i].tp));
      if(g_tr[i].fill == lc)
         Notify(pre + "ICT Model 1 " + side + "FILLED @ " + Px(g_tr[i].entry));
   }
}

//==================================================================
// HANDLERS
//==================================================================
int OnInit()
{
   ObjectsDeleteAll(0, PFX);                 // old panel pieces saved inside a template or profile
   if(InpSwingLen < 2 || InpInternalLen < 1 || InpInternalLen >= InpSwingLen)
   {
      Print("SMC Pro: internal length must be >= 1 and smaller than swing length");
      return(INIT_PARAMETERS_INCORRECT);
   }
   SetIndexBuffer(BUF0 + 0, BuyBuf,   INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 1, SellBuf,  INDICATOR_DATA);
   SetIndexBuffer(BUF0 + 2, TrendBuf, INDICATOR_DATA);
   PlotIndexSetInteger(BUF0 + 0, PLOT_ARROW, 233);
   PlotIndexSetInteger(BUF0 + 1, PLOT_ARROW, 234);
   PlotIndexSetDouble(BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(BUF0 + 1, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   SYM_UP  = ShortToString(0x25B2);
   SYM_DN  = ShortToString(0x25BC);
   SYM_OK  = ShortToString(0x221A);
   SYM_X   = ShortToString(0x00D7);
   SYM_DOT = ShortToString(0x25CF);

   g_cmpOn = (StringLen(InpSMTSymbol) > 0);
   if(g_cmpOn) SymbolSelect(InpSMTSymbol, true);

   LoadStates();
   DrawButtons();
   IndicatorSetString(INDICATOR_SHORTNAME, "SMC ICT Structure Pro v3");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   g_lastBarTime = 0;
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   if(g_cvOk) g_cv.Destroy();
   ObjectsDeleteAll(0, PFX);
   ChartRedraw();
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && g_total > 10)
   {
      Render();
      DrawButtons();
      DrawDashboard(g_c[g_total - 1]);
      ChartRedraw();
      return;
   }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i >= 0 && i < NF) g_on[i] = !g_on[i];
   else if(i == B_ALLON)  { for(int k = 0; k < NF; k++) if(InScope(k)) g_on[k] = true; }
   else if(i == B_ALLOFF) { for(int k = 0; k < NF; k++) if(InScope(k) && k != F_DASH) g_on[k] = false; }
   else if(i == B_PAGE)   { g_page = (g_page + 1) % 4; }
   SaveStates();
   DrawButtons();
   if(g_total > 10)
   {
      DrawAll();
      DrawDashboard(g_c[g_total - 1]);
   }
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
   if(rates_total < InpSwingLen * 2 + 40) return(0);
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
      Compute();
      DrawAll();
      if(!first && newBar) DoAlerts();
   }
   else if(g_total == rates_total)
   {
      g_c[rates_total - 1] = close[rates_total - 1];
      g_h[rates_total - 1] = high[rates_total - 1];
      g_l[rates_total - 1] = low[rates_total - 1];
   }
   if(GetTickCount64() - g_lastRender > 300) Render();
   DrawButtons();
   DrawDashboard(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+

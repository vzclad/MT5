//+------------------------------------------------------------------+
//|                                            SmartMoney_Suite.mq5  |
//|   ONE indicator - all methods - one overall signal.              |
//|                                                                  |
//|   GENERATED FILE: edit the engines and run tools/build_suite.py  |
//|                                                                  |
//|   Top row   : OVERALL signal (STRONG BUY ... STRONG SELL) with   |
//|               the number of confirming methods, + VIEW SOLO/ALL  |
//|   2nd row   : method buttons, each showing its own vote:         |
//|               SMC | ICT | AMD | PATTERNS | ORDER FLOW | PENDING  |
//|               | WHALE | SENTIMENT | BANKS | AI LEARN             |
//|   Click a method -> its function buttons + its dashboard appear  |
//|   on the right. SOLO view draws only the selected method.        |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "2.00"
#property description "MAIN SIGNAL: back-tested H1 rule for gold with BUY/SELL arrows, entry, stop, target"
#property description "SmartMoney Suite: SMC, ICT, AMD, Patterns, Order Flow, Pending/Hidden Orders, Whale, Sentiment, Banks, AI learning + overall confluence signal"
#property indicator_chart_window
#property indicator_buffers 24
#property indicator_plots   24

// SMC engine (0-2)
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
// Order-flow engine (3-6)
#property indicator_label4  "Nearest buyer wall"
#property indicator_type4   DRAW_NONE
#property indicator_label5  "Nearest seller wall"
#property indicator_type5   DRAW_NONE
#property indicator_label6  "Imbalance"
#property indicator_type6   DRAW_NONE
#property indicator_label7  "Cumulative delta (est.)"
#property indicator_type7   DRAW_NONE
// Whale engine (7-17)
#property indicator_label8  "Bullish smart-money signal"
#property indicator_type8   DRAW_ARROW
#property indicator_color8  clrLime
#property indicator_width8  2
#property indicator_label9  "Bearish smart-money signal"
#property indicator_type9   DRAW_ARROW
#property indicator_color9  clrRed
#property indicator_width9  2
#property indicator_label10 "Session VWAP"
#property indicator_type10  DRAW_LINE
#property indicator_color10 clrGold
#property indicator_width10 2
#property indicator_label11 "VWAP +1SD"
#property indicator_type11  DRAW_LINE
#property indicator_color11 clrDarkGoldenrod
#property indicator_style11 STYLE_DOT
#property indicator_label12 "VWAP -1SD"
#property indicator_type12  DRAW_LINE
#property indicator_color12 clrDarkGoldenrod
#property indicator_style12 STYLE_DOT
#property indicator_label13 "VWAP +2SD"
#property indicator_type13  DRAW_LINE
#property indicator_color13 clrSienna
#property indicator_style13 STYLE_DOT
#property indicator_label14 "VWAP -2SD"
#property indicator_type14  DRAW_LINE
#property indicator_color14 clrSienna
#property indicator_style14 STYLE_DOT
#property indicator_label15 "AVWAP from swing low"
#property indicator_type15  DRAW_LINE
#property indicator_color15 C'38,166,154'
#property indicator_style15 STYLE_DASH
#property indicator_label16 "AVWAP from swing high"
#property indicator_type16  DRAW_LINE
#property indicator_color16 C'239,83,80'
#property indicator_style16 STYLE_DASH
#property indicator_label17 "AVWAP manual"
#property indicator_type17  DRAW_LINE
#property indicator_color17 clrAqua
#property indicator_width17 2
#property indicator_label18 "CVD (estimated)"
#property indicator_type18  DRAW_NONE
// Hub (18)
#property indicator_label19 "MAIN signal (+2 new buy, +1 buy running, -1 / -2 sell)"
#property indicator_type19  DRAW_NONE
// Banks engine (19)
#property indicator_label20 "BANKS vote"
#property indicator_type20  DRAW_NONE

#property indicator_label21 "NEWS vote"
#property indicator_type21 DRAW_NONE
#property indicator_label22 "RISK"
#property indicator_type22 DRAW_NONE
#property indicator_label23 "PROVEN vote"
#property indicator_type23 DRAW_NONE
#property indicator_label24 "MAIN SIGNAL"
#property indicator_type24 DRAW_NONE

#include <Canvas\Canvas.mqh>

#define SMSUITE
#define SMC_BUF0 0
#define OF_BUF0  3
#define WH_BUF0  7
#define HUB_BUF  18
#define BK_BUF0  19
#define HAS_NW
#define NW_BUF0 20
#define HAS_NW_BLACKOUT
#define HAS_RK
#define RK_BUF0 21
#define HAS_RK_STATUS
#define HAS_PV
#define PV_BUF0 22
#define HAS_SG
#define SG_BUF0 23
#define HAS_AI2

input group "=== SUITE (overall signal) ==="
input bool   InpHubSolo     = true;   // SOLO view: draw only the selected method
input int    InpHubX        = 10;     // Signal bar X
input int    InpHubY        = 18;     // Signal bar Y
input int    InpHubStrong   = 5;      // Methods that must agree for STRONG BUY / SELL
input bool   InpHubAlerts   = true;   // Alert when the overall signal changes
input bool   InpHubWeighted = true;   // Evidence-weighted overall score (false = simple vote count)
input double InpHubMaxCost  = 0.20;   // Cost veto: spread above this share of the stop (AI outcome x ATR) forces WAIT


//==================================================================
// ENGINE SMC  (generated from Indicators/SMC_ICT_Structure_Pro.mq5)
//==================================================================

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





//==================================================================
// ENUMS / INPUTS
//==================================================================
enum SMC_ENUM_TZMODE
{
   SMC_TZ_NY7    = 0,   // Broker time = New York + 7 (most GMT+2/+3 brokers)
   SMC_TZ_MANUAL = 1,   // Manual: server hour minus New York hour
   SMC_TZ_AUTO   = 2    // Auto: broker GMT offset + US daylight saving
};

input group "[SMC] === Market Structure ==="
input int    SMC_InpSwingLen      = 10;    // Swing structure pivot length
input int    SMC_InpInternalLen   = 3;     // Internal structure pivot length
input int    SMC_InpLookback      = 1000;  // Bars to analyse

input group "[SMC] === Success / Failure Rules ==="
input int    SMC_InpFailBars      = 5;     // Close back inside within N bars = FAILED break (trap)
input double SMC_InpFollowATR     = 1.0;   // Follow-through x ATR = SUCCESS
input int    SMC_InpEvalBars      = 30;    // Bars to resolve a break / sweep

input group "[SMC] === Zones (OB / Breaker / MB / FVG) ==="
input bool   SMC_InpOBInternal    = true;  // Create OBs from internal breaks too
input bool   SMC_InpOBUseBody     = false; // OB = candle body (false = full wick)
input double SMC_InpFVGMinATR     = 0.25;  // Minimum FVG size x ATR
input int    SMC_InpMaxZones      = 3;     // Max zones per type (nearest to price)
input double SMC_InpProxATR       = 10.0;  // Only show zones within N x ATR of price
input bool   SMC_InpShowUsed      = true;  // Show recently respected zones (ended boxes with check mark)

input group "[SMC] === Liquidity ==="
input double SMC_InpEQTolATR      = 0.10;  // EQH / EQL tolerance x ATR
input int    SMC_InpMaxLiq        = 3;     // Max BSL / SSL lines per side

input group "[SMC] === Sessions (New York time) ==="
input SMC_ENUM_TZMODE SMC_InpTZMode   = SMC_TZ_NY7; // Broker time zone mode
input int    SMC_InpServerMinusNY = 7;     // Manual mode: server hour - NY hour
input int    SMC_InpSessDays      = 2;     // Days of sessions to draw (M1-H1 charts)
input bool   SMC_InpSessFill      = true;  // Fill session boxes
input int    SMC_InpAMDDays       = 3;     // AMD / Power of 3: days to draw
input int    SMC_InpAsiaS = 18;  input int SMC_InpAsiaE = 1;   // Asia range (start / end hour)
input int    SMC_InpFraS  = 2;   input int SMC_InpFraE  = 3;   // Frankfurt
input int    SMC_InpLonS  = 3;   input int SMC_InpLonE  = 5;   // London
input int    SMC_InpLulS  = 5;   input int SMC_InpLulE  = 7;   // London lull
input int    SMC_InpNYS   = 7;   input int SMC_InpNYE   = 11;  // New York
input int    SMC_InpLNYS  = 11;  input int SMC_InpLNYE  = 16;  // Late New York

input group "[SMC] === Higher Timeframes (auto-raised if not higher than chart) ==="
input ENUM_TIMEFRAMES SMC_InpHTF1 = PERIOD_H1;  // HTF 1 (POI, FVG, bias)
input ENUM_TIMEFRAMES SMC_InpHTF2 = PERIOD_H4;  // HTF 2
input ENUM_TIMEFRAMES SMC_InpHTF3 = PERIOD_D1;  // HTF 3
input int    SMC_InpHTFLen        = 5;     // HTF pivot length
input int    SMC_InpHTFBars       = 1000;  // HTF bars to load

input group "[SMC] === Chart Patterns ==="
input int    SMC_InpPatLen        = 5;     // Pattern pivot length (zigzag)
input double SMC_InpPatTolATR     = 0.5;   // Equal tops / shoulders tolerance x ATR
input double SMC_InpPatMinATR     = 1.5;   // Minimum pattern height x ATR
input int    SMC_InpPatExpiry     = 40;    // Bars to wait for neckline break
input int    SMC_InpMaxPat        = 4;     // Max patterns drawn

input group "[SMC] === ICT Model 1 ==="
input int    SMC_InpModelWindow   = 20;    // Sweep / failed swing must be within N bars of the BOS
input double SMC_InpDispATR       = 1.0;   // Displacement candle body >= x ATR
input double SMC_InpRR            = 2.0;   // Reward : Risk
input double SMC_InpSLBufATR      = 0.10;  // Stop buffer beyond sweep x ATR
input int    SMC_InpModelMin      = 4;     // Minimum checklist score (of 8)
input int    SMC_InpModelExpiry   = 30;    // Pending IOFED order expiry (bars)
input bool   SMC_InpModelNeedBias = false; // Require HTF 1 trend agreement
input int    SMC_InpMaxTrades     = 3;     // Trade boxes drawn

input group "[SMC] === SMT Divergence ==="
input string SMC_InpSMTSymbol     = "";    // Correlated symbol (e.g. XAGUSD, EURUSD, DXY) - empty = off
input bool   SMC_InpSMTInverse    = false; // Inverse correlation (e.g. DXY vs EURUSD/GOLD)

input group "[SMC] === Panel ==="
input int    SMC_InpBtnX          = 10;    // Buttons X
input int    SMC_InpBtnY          = 20;    // Buttons Y
input int    SMC_InpBtnW          = 72;    // Button width
input int    SMC_InpBtnPerRow     = 14;    // Buttons per row
input int    SMC_InpFontSize      = 8;     // Dashboard font size
input bool   SMC_InpPanelRight    = true;  // Dashboard on the right side of the chart
input int    SMC_InpPanelY        = 20;    // Dashboard Y (when on the right)
input int    SMC_InpPanelW        = 290;   // Panel + buttons width (right side)
input int    SMC_InpBtnCols       = 4;     // Button columns above the panel (right side)

input group "[SMC] === Alerts ==="
input bool   SMC_InpAlertPopup    = true;  // Popup
input bool   SMC_InpAlertPush     = false; // Push notification
input bool   SMC_InpAlertModel    = true;  // ICT Model setup / fill
input bool   SMC_InpAlertPattern  = true;  // Chart pattern confirmed
input bool   SMC_InpAlertStruct   = false; // Swing BOS / CHoCH / failed break
input bool   SMC_InpAlertSweep    = false; // Liquidity sweep

input group "[SMC] === Colors ==="
input color  SMC_InpBullColor     = C'38,166,154';   // Bullish
input color  SMC_InpBearColor     = C'239,83,80';    // Bearish
input color  SMC_InpFailColor     = clrDarkGray;     // Failed
input color  SMC_InpBreakerColor  = clrMediumOrchid; // Breaker
input color  SMC_InpMBColor       = clrSteelBlue;    // Mitigation block
input color  SMC_InpFVGBull       = clrDeepSkyBlue;  // Bull FVG
input color  SMC_InpFVGBear       = clrOrange;       // Bear FVG
input color  SMC_InpIFVGColor     = clrPlum;         // IFVG
input color  SMC_InpLiqColor      = clrGold;         // Liquidity
input color  SMC_InpFibColor      = clrGoldenrod;    // Fibonacci / OTE

//==================================================================
// CONSTANTS
//==================================================================
#define SMC_PFX       "SMCPRO_"
#define SMC_F_SWING    0
#define SMC_F_INTERNAL 1
#define SMC_F_LABELS   2
#define SMC_F_BULLOB   3
#define SMC_F_BEAROB   4
#define SMC_F_BREAKER  5
#define SMC_F_MB       6
#define SMC_F_BULLFVG  7
#define SMC_F_BEARFVG  8
#define SMC_F_IFVG     9
#define SMC_F_LIQ      10
#define SMC_F_EQ       11
#define SMC_F_SWEEP    12
#define SMC_F_PD       13
#define SMC_F_HTFFVG   14
#define SMC_F_PDH      15
#define SMC_F_FIB      16
#define SMC_F_OTE      17
#define SMC_F_SESS     18
#define SMC_F_SB       19
#define SMC_F_MODEL    20
#define SMC_F_SMT      21
#define SMC_F_AMD      22
#define SMC_F_MOPEN    23
#define SMC_F_PAT      24
#define SMC_F_FAILED   25
#define SMC_F_DASH     26
#define SMC_NF         27
#define SMC_B_ALLON    27
#define SMC_B_ALLOFF   28
#define SMC_B_PAGE     29
#define SMC_NB         30
#define SMC_NCHK       8

// method groups: 0 SMC, 1 ICT, 2 AMD, 3 PATTERNS, -1 common
string SMC_g_btnTxt[SMC_NB] = {"SWING","INTERNAL","HH/LL","BULL OB","BEAR OB","BREAKER","MITIG BLK",
                       "BULL FVG","BEAR FVG","IFVG","BSL/SSL","EQH/EQL","SWEEPS","PREM/DISC",
                       "HTF FVG","PDH/PWH","FIBO","OTE","SESSIONS","SILVER BULLET","ICT MODEL","SMT",
                       "AMD / PO3","MIDNIGHT OPEN","PATTERNS","FAILED","DASHBOARD","ALL ON","ALL OFF","DASH PAGE"};
bool   SMC_g_defOn[SMC_NF]   = {true,true,true,true,true,true,true,
                        true,true,true,true,false,true,false,
                        false,true,false,true,true,false,true,true,
                        true,true,true,true,true};
int    SMC_g_grp[SMC_NB]     = {0,0,0,0,0,0,0,
                        0,0,0,0,0,0,0,
                        1,1,1,1,1,1,1,1,
                        2,2,3,-1,-1,-1,-1,-1};
string SMC_g_btnTip[SMC_NB]  = {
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
string SMC_g_pageName[4] = {"DASH: SMC","DASH: ICT","DASH: AMD","DASH: PATTERNS"};
string SMC_g_sbName[3]   = {"SILVER BULLET 03-04 NY","SILVER BULLET 10-11 NY","SILVER BULLET 14-15 NY"};


string SMC_g_chkName[SMC_NCHK] = {"HTF POI / HTF FVG","Liquidity grab / failed swing","BOS + displacement",
                          "FVG formed (IOFED)","FVG in discount/premium","RR to liquidity OK",
                          "London / NY session","SMT divergence"};
string SMC_g_patName[6] = {"Double Top","Double Bottom","Head & Shoulders","Inv. Head & Shoulders","Rising Wedge","Falling Wedge"};
string SMC_g_sessName[6] = {"ASIA RANGE","FRANKFURT","LONDON","LONDON LULL","NEW YORK","LATE NEW YORK"};
color  SMC_g_sessClr[6]  = {C'120,110,200',C'220,200,90',C'60,170,150',C'140,190,140',C'220,90,110',C'230,140,170'};
ENUM_TIMEFRAMES SMC_g_ladder[9] = {PERIOD_M1,PERIOD_M5,PERIOD_M15,PERIOD_M30,PERIOD_H1,PERIOD_H4,PERIOD_D1,PERIOD_W1,PERIOD_MN1};

//==================================================================
// DATA TYPES
//==================================================================
struct SMC_SState
{
   int    hBar;  double hPrice; bool hBroken; bool hSwept; bool hasH; int hType;   // hType 1 HH, 2 LH
   int    lBar;  double lPrice; bool lBroken; bool lSwept; bool hasL; int lType;   // lType 1 LL, 2 HL
   int    trend;
   double trailTop; int trailTopBar;
   double trailBot; int trailBotBar;
};

struct SMC_SEvent
{
   int from; int brk; double level; double extreme;
   int dir;        // expected move direction
   int kind;       // 0 BOS, 1 CHoCH, 2 sweep
   bool internal;
   int result;     // 0 pending, 1 success, -1 failed
   int rbar;
};

struct SMC_SZone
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

struct SMC_SLiq
{
   int b1; int b2; int created; double price;
   int dir;        // +1 buy-side (highs), -1 sell-side (lows)
   int kind;       // 0 swing, 1 equal highs/lows
   bool swept; int sbar;
};

struct SMC_SLabel { int bar; double price; bool high; int t; };
struct SMC_SZZ    { int bar; double price; bool high; };

struct SMC_SPat
{
   int kind; int dir; int n; int pb[5]; double pp[5];
   int nb1; double np1; int nb2; double np2;      // break line (neckline / wedge side)
   int ob1; double op1; int ob2; double op2;      // other wedge line
   double height; double tgtFixed; double sl;
   int det; int state;   // 0 forming, 1 confirmed, 2 target hit, -1 stop hit, -2 invalidated, -3 expired
   int cbar; double entry; double tp; int rbar;
};

struct SMC_SSmt { int a; int b; int dir; double pa; double pb; };

struct SMC_SCand
{
   int dir; int brk; int ext; double extP; bool grab; bool fswing; bool disp; int expire; bool active;
};

struct SMC_STrade
{
   int dir; int setup; int ext; double extP; double entry; double sl; double tp;
   double fvgTop; double fvgBot; int fvgBar;
   bool grab; bool fswing;
   int fill; int state;  // 0 pending, 1 active, 2 TP, -1 SL, -2 expired, -3 missed
   int rbar; int grade; bool chk[SMC_NCHK];
};

struct SMC_SHFvg { datetime t0; datetime avail; datetime t1; double top; double bottom; int dir; };

struct SMC_SAmd                    // ICT Power of 3 for one New York trading day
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
double   SMC_BuyBuf[], SMC_SellBuf[], SMC_TrendBuf[];
double   SMC_g_o[], SMC_g_h[], SMC_g_l[], SMC_g_c[], SMC_g_atr[];
datetime SMC_g_t[];
int      SMC_g_total = 0, SMC_g_start = 0;

SMC_SState   SMC_g_sw, SMC_g_in;
SMC_SEvent   SMC_g_ev[];
SMC_SZone    SMC_g_z[];
SMC_SLiq     SMC_g_lq[];
SMC_SLabel   SMC_g_lb[];
SMC_SZZ      SMC_g_zz[];
SMC_SPat     SMC_g_pt[];
SMC_SSmt     SMC_g_smt[];
SMC_SCand    SMC_g_cd[];
SMC_STrade   SMC_g_tr[];
SMC_SHFvg    SMC_g_hf[];

int      SMC_g_lastSweepBull = -100000, SMC_g_lastSweepBear = -100000;
int      SMC_g_obj = 0;
datetime SMC_g_lastBarTime = 0;
bool     SMC_g_needRebuild = false;
int      SMC_g_retries = 0;
bool     SMC_g_on[SMC_NF];
int      SMC_g_page = 0;
int      SMC_g_prevRows = 0;
long     SMC_g_srvOff = 0;

ENUM_TIMEFRAMES SMC_g_htf[3];
bool     SMC_g_htfValid[3], SMC_g_htfOk[3];
datetime SMC_g_ht0[], SMC_g_ht1[], SMC_g_ht2[];
int      SMC_g_hr0[], SMC_g_hr1[], SMC_g_hr2[];
double   SMC_g_hTop0[], SMC_g_hBot0[], SMC_g_hTop1[], SMC_g_hBot1[], SMC_g_hTop2[], SMC_g_hBot2[];

bool     SMC_g_cmpOn = false, SMC_g_cmpOk = false;
double   SMC_g_cH[], SMC_g_cL[];

int SMC_st_bosS, SMC_st_bosF, SMC_st_chS, SMC_st_chF, SMC_st_swS, SMC_st_swF, SMC_st_obS, SMC_st_obF, SMC_st_fvS, SMC_st_fvF;
int SMC_st_patS[6], SMC_st_patF[6], SMC_st_mdS, SMC_st_mdF;
int SMC_st_amdS = 0, SMC_st_amdF = 0;
SMC_SAmd     SMC_g_amd[];
int      SMC_g_amdBias = 0;
bool     SMC_g_amdOk = false;
// per-bar history of every method (used by the suite's AI learning)
int      SMC_g_inTr[], SMC_g_htfB[], SMC_g_pdz[], SMC_g_amdB[], SMC_g_patB[], SMC_g_mdlB[];

string SMC_SYM_UP, SMC_SYM_DN, SMC_SYM_OK, SMC_SYM_X, SMC_SYM_DOT;

string SMC_g_dk[]; string SMC_g_dv[]; color SMC_g_dc[]; int SMC_g_dt[]; int SMC_g_dn = 0;

//==================================================================
// HELPERS
//==================================================================
int SMC_IMax(int a, int b) { return a > b ? a : b; }
int SMC_IMin(int a, int b) { return a < b ? a : b; }

string SMC_TFName(ENUM_TIMEFRAMES tf)
{
   if(tf == PERIOD_CURRENT) tf = (ENUM_TIMEFRAMES)_Period;
   string s = EnumToString(tf);
   if(StringFind(s, "PERIOD_") == 0) s = StringSubstr(s, 7);
   return s;
}

string SMC_Mark(int r) { return r == 1 ? SMC_SYM_OK : (r == -1 ? SMC_SYM_X : ""); }

color SMC_Blend(color c, double a)
{
   int bg = (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int ci = (int)c;
   int r  = (int)((bg & 0xFF)         + (((ci & 0xFF)         - (bg & 0xFF))         * a));
   int g  = (int)(((bg >> 8) & 0xFF)  + ((((ci >> 8) & 0xFF)  - ((bg >> 8) & 0xFF))  * a));
   int b  = (int)(((bg >> 16) & 0xFF) + ((((ci >> 16) & 0xFF) - ((bg >> 16) & 0xFF)) * a));
   return (color)(r | (g << 8) | (b << 16));
}

datetime SMC_FT(int bars)    { return SMC_g_t[SMC_g_total - 1] + (datetime)(PeriodSeconds() * bars); }
datetime SMC_BT(int b)       { return (b < SMC_g_total) ? SMC_g_t[b] : SMC_FT(b - (SMC_g_total - 1)); }
string   SMC_NewName()       { SMC_g_obj++; return SMC_PFX + "o" + IntegerToString(SMC_g_obj); }
string   SMC_Px(double p)    { return DoubleToString(p, _Digits); }
double   SMC_LineAt(int b1, double p1, int b2, double p2, int b) { return (b2 == b1) ? p1 : p1 + (p2 - p1) * (b - b1) / (double)(b2 - b1); }

void SMC_TL(datetime t1, double p1, datetime t2, double p2, color c, ENUM_LINE_STYLE st, int w)
{
   string n = SMC_NewName();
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

void SMC_Box(datetime t1, double p1, datetime t2, double p2, color c, bool fill, ENUM_LINE_STYLE st = STYLE_SOLID)
{
   string n = SMC_NewName();
   if(!ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, fill);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void SMC_Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = SMC_NewName();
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

void SMC_Notify(string msg)
{
   if(!Hub_Visible(0) && !Hub_Visible(1) && !Hub_Visible(2) && !Hub_Visible(3)) return;   // suite: silent while hidden
   if(SMC_InpAlertPopup) Alert(msg);
   if(SMC_InpAlertPush)  SendNotification(msg);
}

//==================================================================
// CANVAS RENDERER - real alpha transparency for filled zones.
// (MT5 filled rectangles invert colours where they overlap; a
//  transparent bitmap behind the candles avoids that completely.)
//==================================================================
struct SMC_SRect { datetime t1; double p1; datetime t2; double p2; color c; uchar a; };
CCanvas  SMC_g_cv;
bool     SMC_g_cvOk = false;
SMC_SRect    SMC_g_rl[];
int      SMC_g_rn = 0;
ulong    SMC_g_lastRender = 0;

void SMC_Fill(datetime t1, double p1, datetime t2, double p2, color c, double alpha)
{
   if(SMC_g_rn >= ArraySize(SMC_g_rl)) ArrayResize(SMC_g_rl, SMC_g_rn + 256);
   SMC_g_rl[SMC_g_rn].t1 = t1; SMC_g_rl[SMC_g_rn].p1 = p1; SMC_g_rl[SMC_g_rn].t2 = t2; SMC_g_rl[SMC_g_rn].p2 = p2;
   SMC_g_rl[SMC_g_rn].c = c;
   SMC_g_rl[SMC_g_rn].a = (uchar)MathMax(0, MathMin(255, (int)MathRound(alpha * 255.0)));
   SMC_g_rn++;
}

int SMC_TimeToX(datetime t)
{
   int x = -100000, y = 0;
   if(SMC_g_total > 0 && t > SMC_g_t[SMC_g_total - 1])
   {
      ChartTimePriceToXY(0, 0, SMC_g_t[SMC_g_total - 1], 0, x, y);
      int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
      return x + (int)((t - SMC_g_t[SMC_g_total - 1]) / PeriodSeconds()) * bw;
   }
   ChartTimePriceToXY(0, 0, t, 0, x, y);
   return x;
}

int SMC_PriceToY(double p)
{
   int x = 0, y = 0;
   ChartTimePriceToXY(0, 0, SMC_g_t[SMC_g_total - 1], p, x, y);
   return y;
}

void SMC_Render()
{
   if(SMC_g_total < 2) return;
   int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(w < 10 || h < 10) return;
   string nm = SMC_PFX + "CV";
   if(!SMC_g_cvOk || SMC_g_cv.Width() != w || SMC_g_cv.Height() != h || ObjectFind(0, nm) < 0)
   {
      if(SMC_g_cvOk) SMC_g_cv.Destroy();
      SMC_g_cvOk = SMC_g_cv.CreateBitmapLabel(0, 0, nm, 0, 0, w, h, COLOR_FORMAT_ARGB_NORMALIZE);
      if(!SMC_g_cvOk) return;
      ObjectSetInteger(0, nm, OBJPROP_BACK, true);
      ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, nm, OBJPROP_HIDDEN, true);
   }
   SMC_g_cv.Erase(0);
   for(int i = 0; i < SMC_g_rn; i++)
   {
      int x1 = SMC_TimeToX(SMC_g_rl[i].t1), x2 = SMC_TimeToX(SMC_g_rl[i].t2);
      int y1 = SMC_PriceToY(SMC_g_rl[i].p1), y2 = SMC_PriceToY(SMC_g_rl[i].p2);
      if(x1 > x2) { int tmp = x1; x1 = x2; x2 = tmp; }
      if(y1 > y2) { int tmp = y1; y1 = y2; y2 = tmp; }
      if(x2 < 0 || x1 >= w || y2 < 0 || y1 >= h) continue;
      if(x1 < 0) x1 = 0;
      if(y1 < 0) y1 = 0;
      if(x2 >= w) x2 = w - 1;
      if(y2 >= h) y2 = h - 1;
      if(y2 == y1 && y2 < h - 1) y2++;
      SMC_g_cv.FillRectangle(x1, y1, x2, y2, ColorToARGB(SMC_g_rl[i].c, SMC_g_rl[i].a));
   }
   SMC_g_cv.Update(true);
   SMC_g_lastRender = GetTickCount64();
}

// feature switched on AND its method visible in the suite (SOLO view shows one method)
bool SMC_On(int f)
{
   if(!SMC_g_on[f]) return false;
   int g = SMC_g_grp[f];
   return (g < 0) || Hub_Visible(g);
}

bool SMC_InScope(int f) { int a = Hub_Active(); return a < 0 || SMC_g_grp[f] == a; }

//==================================================================
// TIME / SESSIONS
//==================================================================
bool SMC_USDST(datetime utc)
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

datetime SMC_ToNY(datetime srv)
{
   if(SMC_InpTZMode == SMC_TZ_NY7)    return srv - 7 * 3600;
   if(SMC_InpTZMode == SMC_TZ_MANUAL) return srv - (datetime)(SMC_InpServerMinusNY * 3600);
   datetime utc = srv - (datetime)SMC_g_srvOff;
   return utc - (SMC_USDST(utc) ? 4 : 5) * 3600;
}

bool SMC_InHours(int h, int s, int e)
{
   if(s == e) return false;
   if(s < e) return (h >= s && h < e);
   return (h >= s || h < e);
}

int SMC_SessIndex(datetime srv)
{
   MqlDateTime dt;
   TimeToStruct(SMC_ToNY(srv), dt);
   int h = dt.hour;
   if(SMC_InHours(h, SMC_InpFraS,  SMC_InpFraE))  return 1;
   if(SMC_InHours(h, SMC_InpLonS,  SMC_InpLonE))  return 2;
   if(SMC_InHours(h, SMC_InpLulS,  SMC_InpLulE))  return 3;
   if(SMC_InHours(h, SMC_InpNYS,   SMC_InpNYE))   return 4;
   if(SMC_InHours(h, SMC_InpLNYS,  SMC_InpLNYE))  return 5;
   if(SMC_InHours(h, SMC_InpAsiaS, SMC_InpAsiaE)) return 0;
   return -1;
}

bool SMC_KillSession(datetime srv)
{
   if(PeriodSeconds() > 3600) return false;
   int s = SMC_SessIndex(srv);
   return (s == 1 || s == 2 || s == 4);
}

string SMC_SessHours(int k)
{
   int s = 0, e = 0;
   switch(k)
   {
      case 0: s = SMC_InpAsiaS; e = SMC_InpAsiaE; break;
      case 1: s = SMC_InpFraS;  e = SMC_InpFraE;  break;
      case 2: s = SMC_InpLonS;  e = SMC_InpLonE;  break;
      case 3: s = SMC_InpLulS;  e = SMC_InpLulE;  break;
      case 4: s = SMC_InpNYS;   e = SMC_InpNYE;   break;
      case 5: s = SMC_InpLNYS;  e = SMC_InpLNYE;  break;
   }
   return StringFormat("%02d:00-%02d:00 NY", s, e);
}

//==================================================================
// PIVOTS / ATR
//==================================================================
bool SMC_PivHigh(int p, int len)
{
   if(p - len < 0 || p + len >= SMC_g_total) return false;
   double v = SMC_g_h[p];
   for(int k = 1; k <= len; k++)
   {
      if(SMC_g_h[p - k] >= v) return false;
      if(SMC_g_h[p + k] >  v) return false;
   }
   return true;
}

bool SMC_PivLow(int p, int len)
{
   if(p - len < 0 || p + len >= SMC_g_total) return false;
   double v = SMC_g_l[p];
   for(int k = 1; k <= len; k++)
   {
      if(SMC_g_l[p - k] <= v) return false;
      if(SMC_g_l[p + k] <  v) return false;
   }
   return true;
}

void SMC_ComputeATR(int from)
{
   ArrayResize(SMC_g_atr, SMC_g_total);
   int a0 = SMC_IMax(1, from - 60);
   double atr = SMC_g_h[a0] - SMC_g_l[a0];
   for(int i = a0; i < SMC_g_total; i++)
   {
      double tr = MathMax(SMC_g_h[i] - SMC_g_l[i], MathMax(MathAbs(SMC_g_h[i] - SMC_g_c[i - 1]), MathAbs(SMC_g_l[i] - SMC_g_c[i - 1])));
      if(i == a0) atr = tr; else atr = (atr * 13.0 + tr) / 14.0;
      SMC_g_atr[i] = MathMax(atr, _Point);
   }
   for(int i = 0; i < a0; i++) SMC_g_atr[i] = SMC_g_atr[a0];
}

//==================================================================
// HIGHER TIMEFRAMES
//==================================================================
ENUM_TIMEFRAMES SMC_ResolveHTF(int k)
{
   ENUM_TIMEFRAMES want = (k == 0) ? SMC_InpHTF1 : (k == 1 ? SMC_InpHTF2 : SMC_InpHTF3);
   if(want != PERIOD_CURRENT && PeriodSeconds(want) > PeriodSeconds()) return want;
   int ci = 0;
   for(int i = 0; i < 9; i++) if(PeriodSeconds(SMC_g_ladder[i]) <= PeriodSeconds()) ci = i;
   return SMC_g_ladder[SMC_IMin(ci + 1 + k, 8)];
}

bool SMC_ComputeHTF(ENUM_TIMEFRAMES tf, datetime &tt[], int &tr[], double &tTop[], double &tBot[])
{
   ArrayResize(tt, 0); ArrayResize(tr, 0); ArrayResize(tTop, 0); ArrayResize(tBot, 0);
   MqlRates r[];
   int len = SMC_InpHTFLen;
   int n = CopyRates(_Symbol, tf, 0, SMC_InpHTFBars, r);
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

bool SMC_ComputeHTFFVG(ENUM_TIMEFRAMES tf)
{
   ArrayResize(SMC_g_hf, 0);
   MqlRates r[];
   int n = CopyRates(_Symbol, tf, 0, SMC_InpHTFBars, r);
   if(n < 10) return false;
   int ps = PeriodSeconds(tf);
   for(int b = 2; b < n - 1; b++)
   {
      int dir = 0; double top = 0, bot = 0;
      if(r[b].low > r[b - 2].high)  { dir = 1;  top = r[b].low;      bot = r[b - 2].high; }
      if(r[b].high < r[b - 2].low)  { dir = -1; top = r[b - 2].low;  bot = r[b].high; }
      if(dir == 0) continue;
      int k = ArraySize(SMC_g_hf);
      ArrayResize(SMC_g_hf, k + 1, 256);
      SMC_g_hf[k].t0 = r[b - 1].time; SMC_g_hf[k].avail = r[b].time + ps; SMC_g_hf[k].t1 = 0;
      SMC_g_hf[k].top = top; SMC_g_hf[k].bottom = bot; SMC_g_hf[k].dir = dir;
      for(int j = b + 1; j < n; j++)
      {
         if((dir == 1 && r[j].low <= bot) || (dir == -1 && r[j].high >= top)) { SMC_g_hf[k].t1 = r[j].time; break; }
      }
   }
   return true;
}

int SMC_HTFIdx(const datetime &tt[], datetime t)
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

int SMC_HTFAt(int k, datetime t)
{
   if(!SMC_g_htfValid[k] || !SMC_g_htfOk[k]) return 0;
   int i;
   if(k == 0) { i = SMC_HTFIdx(SMC_g_ht0, t); return i < 0 ? 0 : SMC_g_hr0[i]; }
   if(k == 1) { i = SMC_HTFIdx(SMC_g_ht1, t); return i < 0 ? 0 : SMC_g_hr1[i]; }
   i = SMC_HTFIdx(SMC_g_ht2, t); return i < 0 ? 0 : SMC_g_hr2[i];
}

int SMC_HTFNow(int k)
{
   if(!SMC_g_htfValid[k] || !SMC_g_htfOk[k]) return 0;
   if(k == 0) return SMC_g_hr0[ArraySize(SMC_g_hr0) - 1];
   if(k == 1) return SMC_g_hr1[ArraySize(SMC_g_hr1) - 1];
   return SMC_g_hr2[ArraySize(SMC_g_hr2) - 1];
}

// price at an HTF point of interest (HTF FVG or HTF discount/premium) at time t
bool SMC_HTFPoi(int dir, datetime t, double price, double tol)
{
   int n = ArraySize(SMC_g_hf);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_hf[i].dir != dir || SMC_g_hf[i].avail > t) continue;
      if(SMC_g_hf[i].t1 != 0 && SMC_g_hf[i].t1 <= t) continue;
      if(price <= SMC_g_hf[i].top + tol && price >= SMC_g_hf[i].bottom - tol) return true;
   }
   if(SMC_g_htfValid[0] && SMC_g_htfOk[0])
   {
      int i = SMC_HTFIdx(SMC_g_ht0, t);
      if(i >= 0 && SMC_g_hTop0[i] > SMC_g_hBot0[i])
      {
         double eq = (SMC_g_hTop0[i] + SMC_g_hBot0[i]) / 2.0;
         if(dir == 1 && price < eq) return true;
         if(dir == -1 && price > eq) return true;
      }
   }
   return false;
}

//==================================================================
// SMT COMPARISON DATA
//==================================================================
bool SMC_LoadCompare(int from)
{
   ArrayResize(SMC_g_cH, SMC_g_total); ArrayResize(SMC_g_cL, SMC_g_total);
   ArrayInitialize(SMC_g_cH, 0.0); ArrayInitialize(SMC_g_cL, 0.0);
   if(!SMC_g_cmpOn) return false;
   MqlRates r[];
   int n = CopyRates(SMC_InpSMTSymbol, (ENUM_TIMEFRAMES)_Period, SMC_g_t[from], SMC_g_t[SMC_g_total - 1], r);
   if(n < 10) return false;
   int j = 0;
   for(int b = from; b < SMC_g_total; b++)
   {
      while(j < n - 1 && r[j + 1].time <= SMC_g_t[b]) j++;
      if(r[j].time <= SMC_g_t[b]) { SMC_g_cH[b] = r[j].high; SMC_g_cL[b] = r[j].low; }
   }
   return true;
}

double SMC_CmpExt(int bar, bool high)
{
   double v = high ? -DBL_MAX : DBL_MAX;
   bool ok = false;
   for(int i = SMC_IMax(0, bar - 2); i <= SMC_IMin(SMC_g_total - 1, bar + 2); i++)
   {
      if(SMC_g_cH[i] <= 0) continue;
      ok = true;
      if(high) v = MathMax(v, SMC_g_cH[i]); else v = MathMin(v, SMC_g_cL[i]);
   }
   return ok ? v : 0.0;
}

//==================================================================
// ADDERS
//==================================================================
void SMC_AddEvent(int from, int brk, double level, double extreme, int dir, int kind, bool internal)
{
   int n = ArraySize(SMC_g_ev);
   ArrayResize(SMC_g_ev, n + 1, 512);
   SMC_g_ev[n].from = from; SMC_g_ev[n].brk = brk; SMC_g_ev[n].level = level; SMC_g_ev[n].extreme = extreme;
   SMC_g_ev[n].dir = dir; SMC_g_ev[n].kind = kind; SMC_g_ev[n].internal = internal; SMC_g_ev[n].result = 0; SMC_g_ev[n].rbar = -1;
   if(kind == 2) { if(dir == 1) SMC_g_lastSweepBull = brk; else SMC_g_lastSweepBear = brk; }
}

void SMC_AddZone(int bar, int created, double top, double bottom, int dir, int kind, bool internal)
{
   if(top <= bottom) return;
   int n = ArraySize(SMC_g_z);
   for(int i = n - 1; i >= 0 && i >= n - 30; i--)
      if(SMC_g_z[i].bar == bar && SMC_g_z[i].dir == dir && (SMC_g_z[i].kind == kind || (kind != 1 && SMC_g_z[i].kind != 1))) return;
   ArrayResize(SMC_g_z, n + 1, 512);
   SMC_g_z[n].bar = bar; SMC_g_z[n].created = created; SMC_g_z[n].top = top; SMC_g_z[n].bottom = bottom;
   SMC_g_z[n].dir = dir; SMC_g_z[n].kind = kind; SMC_g_z[n].internal = internal; SMC_g_z[n].state = 0;
   SMC_g_z[n].touched = false; SMC_g_z[n].tbar = -1; SMC_g_z[n].result = 0; SMC_g_z[n].rbar = -1; SMC_g_z[n].brk = -1; SMC_g_z[n].endb = -1;
}

void SMC_AddLiq(int b1, int b2, double price, int dir, int kind, int created)
{
   int n = ArraySize(SMC_g_lq);
   ArrayResize(SMC_g_lq, n + 1, 512);
   SMC_g_lq[n].b1 = b1; SMC_g_lq[n].b2 = b2; SMC_g_lq[n].created = created; SMC_g_lq[n].price = price;
   SMC_g_lq[n].dir = dir; SMC_g_lq[n].kind = kind; SMC_g_lq[n].swept = false; SMC_g_lq[n].sbar = -1;
}

void SMC_AddLabel(int bar, double price, bool high, int t)
{
   int n = ArraySize(SMC_g_lb);
   ArrayResize(SMC_g_lb, n + 1, 256);
   SMC_g_lb[n].bar = bar; SMC_g_lb[n].price = price; SMC_g_lb[n].high = high; SMC_g_lb[n].t = t;
}

// equal highs/lows: compare with ALL unswept swing pivots, not only the previous one
int SMC_FindEqual(int dir, double price, double tol)
{
   for(int i = ArraySize(SMC_g_lq) - 1; i >= 0; i--)
      if(SMC_g_lq[i].kind == 0 && SMC_g_lq[i].dir == dir && !SMC_g_lq[i].swept && MathAbs(SMC_g_lq[i].price - price) <= tol) return i;
   return -1;
}

//==================================================================
// ORDER BLOCK / MITIGATION BLOCK
//==================================================================
void SMC_CreateOB(int dir, int fromBar, int b, bool internal, bool asMB)
{
   int lo = SMC_IMax(0, fromBar), hi = b - 1;
   if(hi < lo) hi = lo;
   int ext = lo;
   for(int i = lo; i <= hi; i++)
   {
      if(dir == 1) { if(SMC_g_l[i] < SMC_g_l[ext]) ext = i; }
      else         { if(SMC_g_h[i] > SMC_g_h[ext]) ext = i; }
   }
   int ob = -1;
   for(int i = ext; i >= SMC_IMax(0, ext - 5); i--)
   {
      bool opp = (dir == 1) ? (SMC_g_c[i] < SMC_g_o[i]) : (SMC_g_c[i] > SMC_g_o[i]);
      if(opp) { ob = i; break; }
   }
   if(ob < 0) ob = ext;
   double top = SMC_InpOBUseBody ? MathMax(SMC_g_o[ob], SMC_g_c[ob]) : SMC_g_h[ob];
   double bot = SMC_InpOBUseBody ? MathMin(SMC_g_o[ob], SMC_g_c[ob]) : SMC_g_l[ob];
   if(dir == 1) bot = MathMin(bot, SMC_g_l[ext]); else top = MathMax(top, SMC_g_h[ext]);
   SMC_AddZone(ob, b, top, bot, dir, asMB ? 2 : 0, internal);
}

//==================================================================
// ICT MODEL 1 - candidate on every structure break
//==================================================================
void SMC_OnBreak(int dir, int b)
{
   int sb = (dir == 1) ? SMC_g_lastSweepBull : SMC_g_lastSweepBear;
   bool grab = (b - sb <= SMC_InpModelWindow);
   bool fsw  = false;
   int from  = grab ? sb : SMC_IMax(0, b - SMC_InpModelWindow);
   int ext   = from;
   for(int i = from; i <= b; i++)
   {
      if(dir == 1) { if(SMC_g_l[i] < SMC_g_l[ext]) ext = i; }
      else         { if(SMC_g_h[i] > SMC_g_h[ext]) ext = i; }
   }
   if(!grab)
   {
      // failed swing: last internal swing failed to make a new extreme (HL for buys / LH for sells)
      if(dir == 1 && SMC_g_in.hasL && SMC_g_in.lType == 2 && b - SMC_g_in.lBar <= SMC_InpModelWindow) { fsw = true; ext = SMC_g_in.lBar; }
      if(dir == -1 && SMC_g_in.hasH && SMC_g_in.hType == 2 && b - SMC_g_in.hBar <= SMC_InpModelWindow) { fsw = true; ext = SMC_g_in.hBar; }
   }
   if(!grab && !fsw) return;
   int n = ArraySize(SMC_g_cd);
   for(int i = 0; i < n; i++) if(SMC_g_cd[i].dir == dir && SMC_g_cd[i].ext == ext) return;
   bool disp = false;
   for(int i = ext; i <= b; i++)
   {
      double body = SMC_g_c[i] - SMC_g_o[i];
      if((dir == 1 && body >= SMC_InpDispATR * SMC_g_atr[i]) || (dir == -1 && -body >= SMC_InpDispATR * SMC_g_atr[i])) { disp = true; break; }
   }
   ArrayResize(SMC_g_cd, n + 1, 128);
   SMC_g_cd[n].dir = dir; SMC_g_cd[n].brk = b; SMC_g_cd[n].ext = ext; SMC_g_cd[n].extP = (dir == 1) ? SMC_g_l[ext] : SMC_g_h[ext];
   SMC_g_cd[n].grab = grab; SMC_g_cd[n].fswing = fsw; SMC_g_cd[n].disp = disp; SMC_g_cd[n].expire = b + 6; SMC_g_cd[n].active = true;
}

double SMC_NearestLiqBeyond(int dir, double price, int b)
{
   double best = (dir == 1) ? DBL_MAX : -DBL_MAX;
   bool ok = false;
   int n = ArraySize(SMC_g_lq);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_lq[i].created > b || (SMC_g_lq[i].swept && SMC_g_lq[i].sbar <= b) || SMC_g_lq[i].dir != dir) continue;
      double p = SMC_g_lq[i].price;
      if(dir == 1 && p > price && p < best)  { best = p; ok = true; }
      if(dir == -1 && p < price && p > best) { best = p; ok = true; }
   }
   return ok ? best : 0.0;
}

void SMC_CreateTrade(int ci, int zi, int b)
{
   int dir = SMC_g_cd[ci].dir;
   double a = SMC_g_atr[b];
   double entry = (dir == 1) ? SMC_g_z[zi].top : SMC_g_z[zi].bottom;
   double sl    = (dir == 1) ? SMC_g_cd[ci].extP - SMC_InpSLBufATR * a : SMC_g_cd[ci].extP + SMC_InpSLBufATR * a;
   double risk  = MathAbs(entry - sl);
   if(risk <= _Point) return;
   if(SMC_InpModelNeedBias && SMC_g_htfValid[0] && SMC_g_htfOk[0] && SMC_HTFAt(0, SMC_g_t[b]) != dir) return;

   bool chk[SMC_NCHK];
   chk[0] = SMC_HTFPoi(dir, SMC_g_t[SMC_g_cd[ci].ext], SMC_g_cd[ci].extP, 0.2 * a);
   chk[1] = SMC_g_cd[ci].grab || SMC_g_cd[ci].fswing;
   chk[2] = SMC_g_cd[ci].disp;
   chk[3] = true;
   double legHi = SMC_g_cd[ci].extP, legLo = SMC_g_cd[ci].extP;
   for(int i = SMC_g_cd[ci].ext; i <= b; i++) { legHi = MathMax(legHi, SMC_g_h[i]); legLo = MathMin(legLo, SMC_g_l[i]); }
   double mid = (legHi + legLo) / 2.0, zm = (SMC_g_z[zi].top + SMC_g_z[zi].bottom) / 2.0;
   chk[4] = (dir == 1) ? (zm <= mid) : (zm >= mid);
   double liq = SMC_NearestLiqBeyond(dir, entry, b);
   chk[5] = (liq != 0.0 && MathAbs(liq - entry) >= SMC_InpRR * risk);
   chk[6] = SMC_KillSession(SMC_g_t[SMC_g_cd[ci].ext]) || SMC_KillSession(SMC_g_t[SMC_g_cd[ci].brk]);
   chk[7] = false;
   int ns = ArraySize(SMC_g_smt);
   for(int i = 0; i < ns; i++)
      if(SMC_g_smt[i].dir == dir && MathAbs(SMC_g_smt[i].b - SMC_g_cd[ci].ext) <= 6) chk[7] = true;
   int grade = 0;
   for(int i = 0; i < SMC_NCHK; i++) if(chk[i]) grade++;
   if(grade < SMC_InpModelMin) return;

   int n = ArraySize(SMC_g_tr);
   for(int i = 0; i < n; i++) if(SMC_g_tr[i].dir == dir && SMC_g_tr[i].state == 0) { SMC_g_tr[i].state = -2; SMC_g_tr[i].rbar = b; }
   ArrayResize(SMC_g_tr, n + 1, 128);
   SMC_g_tr[n].dir = dir; SMC_g_tr[n].setup = b; SMC_g_tr[n].ext = SMC_g_cd[ci].ext; SMC_g_tr[n].extP = SMC_g_cd[ci].extP;
   SMC_g_tr[n].entry = entry; SMC_g_tr[n].sl = sl; SMC_g_tr[n].tp = entry + dir * SMC_InpRR * risk;
   SMC_g_tr[n].fvgTop = SMC_g_z[zi].top; SMC_g_tr[n].fvgBot = SMC_g_z[zi].bottom; SMC_g_tr[n].fvgBar = SMC_g_z[zi].bar;
   SMC_g_tr[n].grab = SMC_g_cd[ci].grab; SMC_g_tr[n].fswing = SMC_g_cd[ci].fswing;
   SMC_g_tr[n].fill = -1; SMC_g_tr[n].state = 0; SMC_g_tr[n].rbar = -1; SMC_g_tr[n].grade = grade;
   for(int i = 0; i < SMC_NCHK; i++) SMC_g_tr[n].chk[i] = chk[i];
}

void SMC_UpdateCands(int b)
{
   int n = ArraySize(SMC_g_cd);
   for(int i = 0; i < n; i++)
   {
      if(!SMC_g_cd[i].active) continue;
      if(b > SMC_g_cd[i].expire) { SMC_g_cd[i].active = false; continue; }
      int best = -1;
      int nz = ArraySize(SMC_g_z);
      for(int z = nz - 1; z >= 0 && z >= nz - 40; z--)
      {
         if(SMC_g_z[z].kind != 1 || SMC_g_z[z].dir != SMC_g_cd[i].dir || SMC_g_z[z].state != 0) continue;
         if(SMC_g_z[z].bar <= SMC_g_cd[i].ext || SMC_g_z[z].created > b) continue;
         if(SMC_g_cd[i].dir == 1 && SMC_g_z[z].bottom <= SMC_g_cd[i].extP) continue;
         if(SMC_g_cd[i].dir == -1 && SMC_g_z[z].top >= SMC_g_cd[i].extP) continue;
         best = z; break;
      }
      if(best >= 0 && b >= SMC_g_cd[i].brk)
      {
         SMC_CreateTrade(i, best, b);
         SMC_g_cd[i].active = false;
      }
   }
}

void SMC_UpdateTrades(int b)
{
   int n = ArraySize(SMC_g_tr);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_tr[i].setup >= b) continue;
      int d = SMC_g_tr[i].dir;
      if(SMC_g_tr[i].state == 0)
      {
         if(b - SMC_g_tr[i].setup > SMC_InpModelExpiry) { SMC_g_tr[i].state = -2; SMC_g_tr[i].rbar = b; continue; }
         bool hitTP = (d == 1) ? (SMC_g_h[b] >= SMC_g_tr[i].tp) : (SMC_g_l[b] <= SMC_g_tr[i].tp);
         bool fill  = (d == 1) ? (SMC_g_l[b] <= SMC_g_tr[i].entry) : (SMC_g_h[b] >= SMC_g_tr[i].entry);
         if(fill)
         {
            SMC_g_tr[i].state = 1; SMC_g_tr[i].fill = b;
            if(d == 1) SMC_BuyBuf[b] = SMC_g_l[b] - 0.3 * SMC_g_atr[b]; else SMC_SellBuf[b] = SMC_g_h[b] + 0.3 * SMC_g_atr[b];
            bool sl = (d == 1) ? (SMC_g_l[b] <= SMC_g_tr[i].sl) : (SMC_g_h[b] >= SMC_g_tr[i].sl);
            if(sl) { SMC_g_tr[i].state = -1; SMC_g_tr[i].rbar = b; }
         }
         else if(hitTP) { SMC_g_tr[i].state = -3; SMC_g_tr[i].rbar = b; }
      }
      else if(SMC_g_tr[i].state == 1)
      {
         if((d == 1 && SMC_g_l[b] <= SMC_g_tr[i].sl) || (d == -1 && SMC_g_h[b] >= SMC_g_tr[i].sl)) { SMC_g_tr[i].state = -1; SMC_g_tr[i].rbar = b; }
         else if((d == 1 && SMC_g_h[b] >= SMC_g_tr[i].tp) || (d == -1 && SMC_g_l[b] <= SMC_g_tr[i].tp)) { SMC_g_tr[i].state = 2; SMC_g_tr[i].rbar = b; }
      }
   }
}

//==================================================================
// STRUCTURE ENGINE
//==================================================================
void SMC_ProcessStructure(SMC_SState &s, int b, int len, bool internal)
{
   int p = b - len;
   if(p - len >= 0)
   {
      if(SMC_PivHigh(p, len))
      {
         int t = 0;
         if(s.hasH) t = (SMC_g_h[p] > s.hPrice) ? 1 : 2;
         if(!internal)
         {
            int eq = SMC_FindEqual(1, SMC_g_h[p], SMC_InpEQTolATR * SMC_g_atr[p]);
            if(eq >= 0) SMC_AddLiq(SMC_g_lq[eq].b1, p, MathMax(SMC_g_h[p], SMC_g_lq[eq].price), 1, 1, b);
            SMC_AddLiq(p, p, SMC_g_h[p], 1, 0, b);
            SMC_AddLabel(p, SMC_g_h[p], true, t);
         }
         s.hBar = p; s.hPrice = SMC_g_h[p]; s.hBroken = false; s.hSwept = false; s.hasH = true; s.hType = t;
         s.trailTop = SMC_g_h[p]; s.trailTopBar = p;
      }
      if(SMC_PivLow(p, len))
      {
         int t = 0;
         if(s.hasL) t = (SMC_g_l[p] < s.lPrice) ? 1 : 2;
         if(!internal)
         {
            int eq = SMC_FindEqual(-1, SMC_g_l[p], SMC_InpEQTolATR * SMC_g_atr[p]);
            if(eq >= 0) SMC_AddLiq(SMC_g_lq[eq].b1, p, MathMin(SMC_g_l[p], SMC_g_lq[eq].price), -1, 1, b);
            SMC_AddLiq(p, p, SMC_g_l[p], -1, 0, b);
            SMC_AddLabel(p, SMC_g_l[p], false, t);
         }
         s.lBar = p; s.lPrice = SMC_g_l[p]; s.lBroken = false; s.lSwept = false; s.hasL = true; s.lType = t;
         s.trailBot = SMC_g_l[p]; s.trailBotBar = p;
      }
   }
   if(SMC_g_h[b] > s.trailTop) { s.trailTop = SMC_g_h[b]; s.trailTopBar = b; }
   if(SMC_g_l[b] < s.trailBot) { s.trailBot = SMC_g_l[b]; s.trailBotBar = b; }

   if(s.hasH && !s.hBroken)
   {
      if(SMC_g_c[b] > s.hPrice)
      {
         int kind = (s.trend == -1) ? 1 : 0;
         bool mb = (s.lType == 2);          // higher low = failure swing -> mitigation block
         s.hBroken = true; s.trend = 1;
         SMC_AddEvent(s.hBar, b, s.hPrice, 0.0, 1, kind, internal);
         if(!internal || SMC_InpOBInternal) SMC_CreateOB(1, s.hBar, b, internal, mb && kind == 1);
         SMC_OnBreak(1, b);
      }
      else if(!s.hSwept && SMC_g_h[b] > s.hPrice)
      {
         s.hSwept = true;
         SMC_AddEvent(s.hBar, b, s.hPrice, SMC_g_h[b], -1, 2, internal);
      }
   }
   if(s.hasL && !s.lBroken)
   {
      if(SMC_g_c[b] < s.lPrice)
      {
         int kind = (s.trend == 1) ? 1 : 0;
         bool mb = (s.hType == 2);          // lower high = failure swing -> mitigation block
         s.lBroken = true; s.trend = -1;
         SMC_AddEvent(s.lBar, b, s.lPrice, 0.0, -1, kind, internal);
         if(!internal || SMC_InpOBInternal) SMC_CreateOB(-1, s.lBar, b, internal, mb && kind == 1);
         SMC_OnBreak(-1, b);
      }
      else if(!s.lSwept && SMC_g_l[b] < s.lPrice)
      {
         s.lSwept = true;
         SMC_AddEvent(s.lBar, b, s.lPrice, SMC_g_l[b], 1, 2, internal);
      }
   }
}

void SMC_DetectFVG(int b)
{
   if(b < 2) return;
   double minG = SMC_InpFVGMinATR * SMC_g_atr[b];
   if(SMC_g_l[b] > SMC_g_h[b - 2] && (SMC_g_l[b] - SMC_g_h[b - 2]) >= minG && SMC_g_c[b - 1] > SMC_g_o[b - 1])
      SMC_AddZone(b - 1, b, SMC_g_l[b], SMC_g_h[b - 2], 1, 1, false);
   if(SMC_g_h[b] < SMC_g_l[b - 2] && (SMC_g_l[b - 2] - SMC_g_h[b]) >= minG && SMC_g_c[b - 1] < SMC_g_o[b - 1])
      SMC_AddZone(b - 1, b, SMC_g_l[b - 2], SMC_g_h[b], -1, 1, false);
}

//==================================================================
// ZIGZAG -> CHART PATTERNS + SMT
//==================================================================
int SMC_NewPattern(int kind, int dir, int b)
{
   int m = ArraySize(SMC_g_zz);
   int lastBar = SMC_g_zz[m - 1].bar;
   int n = ArraySize(SMC_g_pt);
   for(int i = n - 1; i >= 0 && i >= n - 20; i--)
      if(SMC_g_pt[i].kind == kind && SMC_g_pt[i].pb[SMC_g_pt[i].n - 1] == lastBar) return -1;
   ArrayResize(SMC_g_pt, n + 1, 128);
   ZeroMemory(SMC_g_pt[n]);
   SMC_g_pt[n].kind = kind; SMC_g_pt[n].dir = dir; SMC_g_pt[n].det = b; SMC_g_pt[n].state = 0;
   SMC_g_pt[n].cbar = -1; SMC_g_pt[n].rbar = -1;
   return n;
}

void SMC_SetPoints(int pi, int cnt)
{
   int m = ArraySize(SMC_g_zz);
   SMC_g_pt[pi].n = cnt;
   for(int k = 0; k < cnt; k++) { SMC_g_pt[pi].pb[k] = SMC_g_zz[m - cnt + k].bar; SMC_g_pt[pi].pp[k] = SMC_g_zz[m - cnt + k].price; }
}

void SMC_DetectPatterns(int b)
{
   int m = ArraySize(SMC_g_zz);
   if(m < 3) return;
   SMC_SZZ e = SMC_g_zz[m - 1], c = SMC_g_zz[m - 2], a = SMC_g_zz[m - 3];
   double atr = SMC_g_atr[e.bar];
   double tol = SMC_InpPatTolATR * atr, minH = SMC_InpPatMinATR * atr;

   // --- double top / double bottom
   if(e.high)
   {
      if(MathAbs(a.price - e.price) <= tol && MathMin(a.price, e.price) - c.price >= minH && (m < 4 || SMC_g_zz[m - 4].price < c.price))
      {
         int pi = SMC_NewPattern(0, -1, b);
         if(pi >= 0)
         {
            SMC_SetPoints(pi, 3);
            SMC_g_pt[pi].nb1 = c.bar; SMC_g_pt[pi].np1 = c.price; SMC_g_pt[pi].nb2 = e.bar; SMC_g_pt[pi].np2 = c.price;
            SMC_g_pt[pi].height = MathMax(a.price, e.price) - c.price;
            SMC_g_pt[pi].sl = MathMax(a.price, e.price) + 0.1 * atr;
         }
      }
   }
   else
   {
      if(MathAbs(a.price - e.price) <= tol && c.price - MathMax(a.price, e.price) >= minH && (m < 4 || SMC_g_zz[m - 4].price > c.price))
      {
         int pi = SMC_NewPattern(1, 1, b);
         if(pi >= 0)
         {
            SMC_SetPoints(pi, 3);
            SMC_g_pt[pi].nb1 = c.bar; SMC_g_pt[pi].np1 = c.price; SMC_g_pt[pi].nb2 = e.bar; SMC_g_pt[pi].np2 = c.price;
            SMC_g_pt[pi].height = c.price - MathMin(a.price, e.price);
            SMC_g_pt[pi].sl = MathMin(a.price, e.price) - 0.1 * atr;
         }
      }
   }

   // --- head & shoulders / inverse
   if(m >= 5)
   {
      SMC_SZZ p0 = SMC_g_zz[m - 5], p1 = SMC_g_zz[m - 4], p2 = SMC_g_zz[m - 3], p3 = SMC_g_zz[m - 2], p4 = SMC_g_zz[m - 1];
      if(p4.high && p2.price > p0.price && p2.price > p4.price)
      {
         double neckH = SMC_LineAt(p1.bar, p1.price, p3.bar, p3.price, p2.bar);
         double h = p2.price - neckH;
         if(h >= minH && MathAbs(p0.price - p4.price) <= 0.5 * h && MathMin(p0.price, p4.price) > MathMax(p1.price, p3.price))
         {
            int pi = SMC_NewPattern(2, -1, b);
            if(pi >= 0)
            {
               SMC_SetPoints(pi, 5);
               SMC_g_pt[pi].nb1 = p1.bar; SMC_g_pt[pi].np1 = p1.price; SMC_g_pt[pi].nb2 = p3.bar; SMC_g_pt[pi].np2 = p3.price;
               SMC_g_pt[pi].height = h; SMC_g_pt[pi].sl = p4.price + 0.1 * atr;
            }
         }
      }
      if(!p4.high && p2.price < p0.price && p2.price < p4.price)
      {
         double neckH = SMC_LineAt(p1.bar, p1.price, p3.bar, p3.price, p2.bar);
         double h = neckH - p2.price;
         if(h >= minH && MathAbs(p0.price - p4.price) <= 0.5 * h && MathMax(p0.price, p4.price) < MathMin(p1.price, p3.price))
         {
            int pi = SMC_NewPattern(3, 1, b);
            if(pi >= 0)
            {
               SMC_SetPoints(pi, 5);
               SMC_g_pt[pi].nb1 = p1.bar; SMC_g_pt[pi].np1 = p1.price; SMC_g_pt[pi].nb2 = p3.bar; SMC_g_pt[pi].np2 = p3.price;
               SMC_g_pt[pi].height = h; SMC_g_pt[pi].sl = p4.price - 0.1 * atr;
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
         if(SMC_g_zz[k].high) { if(nh < 3) { hb[nh] = SMC_g_zz[k].bar; hp[nh] = SMC_g_zz[k].price; nh++; } }
         else             { if(nl < 3) { lb[nl] = SMC_g_zz[k].bar; lp[nl] = SMC_g_zz[k].price; nl++; } }
      }
      if(nh == 3 && nl == 3 && hb[2] != hb[0] && lb[2] != lb[0])
      {
         double sH = (hp[2] - hp[0]) / (hb[2] - hb[0]);
         double sL = (lp[2] - lp[0]) / (lb[2] - lb[0]);
         bool inside = hp[1] <= SMC_LineAt(hb[0], hp[0], hb[2], hp[2], hb[1]) + tol &&
                       lp[1] >= SMC_LineAt(lb[0], lp[0], lb[2], lp[2], lb[1]) - tol;
         int s0 = SMC_IMin(hb[0], lb[0]);
         double width0 = SMC_LineAt(hb[0], hp[0], hb[2], hp[2], s0) - SMC_LineAt(lb[0], lp[0], lb[2], lp[2], s0);
         if(inside && width0 >= minH)
         {
            if(hp[0] < hp[1] && hp[1] < hp[2] && lp[0] < lp[1] && lp[1] < lp[2] && sL > sH && sH > 0)
            {
               int pi = SMC_NewPattern(4, -1, b);
               if(pi >= 0)
               {
                  SMC_SetPoints(pi, 5);
                  SMC_g_pt[pi].nb1 = lb[0]; SMC_g_pt[pi].np1 = lp[0]; SMC_g_pt[pi].nb2 = lb[2]; SMC_g_pt[pi].np2 = lp[2];
                  SMC_g_pt[pi].ob1 = hb[0]; SMC_g_pt[pi].op1 = hp[0]; SMC_g_pt[pi].ob2 = hb[2]; SMC_g_pt[pi].op2 = hp[2];
                  SMC_g_pt[pi].tgtFixed = lp[0]; SMC_g_pt[pi].height = width0;
                  SMC_g_pt[pi].sl = hp[2] + 0.1 * atr;
               }
            }
            if(hp[0] > hp[1] && hp[1] > hp[2] && lp[0] > lp[1] && lp[1] > lp[2] && sH < sL && sL < 0)
            {
               int pi = SMC_NewPattern(5, 1, b);
               if(pi >= 0)
               {
                  SMC_SetPoints(pi, 5);
                  SMC_g_pt[pi].nb1 = hb[0]; SMC_g_pt[pi].np1 = hp[0]; SMC_g_pt[pi].nb2 = hb[2]; SMC_g_pt[pi].np2 = hp[2];
                  SMC_g_pt[pi].ob1 = lb[0]; SMC_g_pt[pi].op1 = lp[0]; SMC_g_pt[pi].ob2 = lb[2]; SMC_g_pt[pi].op2 = lp[2];
                  SMC_g_pt[pi].tgtFixed = hp[0]; SMC_g_pt[pi].height = width0;
                  SMC_g_pt[pi].sl = lp[2] - 0.1 * atr;
               }
            }
         }
      }
   }
}

void SMC_DetectSMT(int b)
{
   if(!SMC_g_cmpOk) return;
   int m = ArraySize(SMC_g_zz);
   if(m < 3) return;
   SMC_SZZ e = SMC_g_zz[m - 1], a = SMC_g_zz[m - 3];
   if(e.high != a.high) return;
   int ns = ArraySize(SMC_g_smt);
   if(ns > 0 && SMC_g_smt[ns - 1].b == e.bar) return;
   int dir = 0;
   if(e.high)
   {
      bool mainHH = e.price > a.price;
      double ca = SMC_InpSMTInverse ? SMC_CmpExt(a.bar, false) : SMC_CmpExt(a.bar, true);
      double cb = SMC_InpSMTInverse ? SMC_CmpExt(e.bar, false) : SMC_CmpExt(e.bar, true);
      if(ca == 0.0 || cb == 0.0) return;
      bool cmpConfirms = SMC_InpSMTInverse ? (cb < ca) : (cb > ca);
      if(mainHH != cmpConfirms) dir = -1;
   }
   else
   {
      bool mainLL = e.price < a.price;
      double ca = SMC_InpSMTInverse ? SMC_CmpExt(a.bar, true) : SMC_CmpExt(a.bar, false);
      double cb = SMC_InpSMTInverse ? SMC_CmpExt(e.bar, true) : SMC_CmpExt(e.bar, false);
      if(ca == 0.0 || cb == 0.0) return;
      bool cmpConfirms = SMC_InpSMTInverse ? (cb > ca) : (cb < ca);
      if(mainLL != cmpConfirms) dir = 1;
   }
   if(dir == 0) return;
   ArrayResize(SMC_g_smt, ns + 1, 64);
   SMC_g_smt[ns].a = a.bar; SMC_g_smt[ns].b = e.bar; SMC_g_smt[ns].dir = dir; SMC_g_smt[ns].pa = a.price; SMC_g_smt[ns].pb = e.price;
}

void SMC_AddZZ(int bar, double price, bool high, int b)
{
   int m = ArraySize(SMC_g_zz);
   if(m > 0 && SMC_g_zz[m - 1].high == high)
   {
      bool better = high ? (price > SMC_g_zz[m - 1].price) : (price < SMC_g_zz[m - 1].price);
      if(!better) return;
      int old = SMC_g_zz[m - 1].bar;
      int np = ArraySize(SMC_g_pt);
      for(int i = np - 1; i >= 0 && i >= np - 10; i--)
         if(SMC_g_pt[i].state == 0 && SMC_g_pt[i].pb[SMC_g_pt[i].n - 1] == old) SMC_g_pt[i].state = -3;
      SMC_g_zz[m - 1].bar = bar; SMC_g_zz[m - 1].price = price;
   }
   else
   {
      ArrayResize(SMC_g_zz, m + 1, 512);
      SMC_g_zz[m].bar = bar; SMC_g_zz[m].price = price; SMC_g_zz[m].high = high;
   }
   SMC_DetectPatterns(b);
   SMC_DetectSMT(b);
}

void SMC_UpdateZZ(int b)
{
   int L = SMC_InpPatLen;
   int p = b - L;
   if(p - L < 0) return;
   if(SMC_PivHigh(p, L)) SMC_AddZZ(p, SMC_g_h[p], true, b);
   if(SMC_PivLow(p, L))  SMC_AddZZ(p, SMC_g_l[p], false, b);
}

//==================================================================
// UPDATERS (success / failure)
//==================================================================
void SMC_UpdateEvents(int b)
{
   int n = ArraySize(SMC_g_ev);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_ev[i].result != 0 || SMC_g_ev[i].brk >= b) continue;
      double a = SMC_g_atr[SMC_g_ev[i].brk];
      int age = b - SMC_g_ev[i].brk, d = SMC_g_ev[i].dir, res = 0;
      if(SMC_g_ev[i].kind <= 1)
      {
         double tgt = SMC_g_ev[i].level + d * SMC_InpFollowATR * a;
         double buf = 0.05 * a;
         bool back  = (d == 1) ? (SMC_g_c[b] < SMC_g_ev[i].level - buf) : (SMC_g_c[b] > SMC_g_ev[i].level + buf);
         bool hit   = (d == 1) ? (SMC_g_h[b] >= tgt) : (SMC_g_l[b] <= tgt);
         if(back)                       res = -1;   // close back before follow-through = failed (trap if fast)
         else if(hit)                   res = 1;
         else if(age >= SMC_InpEvalBars)    res = 2;    // expired: neutral, not counted
      }
      else
      {
         double tgt = SMC_g_ev[i].level + d * 2.0 * SMC_InpFollowATR * a;
         bool inval = (d == -1) ? (SMC_g_c[b] > SMC_g_ev[i].extreme) : (SMC_g_c[b] < SMC_g_ev[i].extreme);
         bool hit   = (d == -1) ? (SMC_g_l[b] <= tgt) : (SMC_g_h[b] >= tgt);
         if(inval)                   res = -1;
         else if(hit)                res = 1;
         else if(age >= SMC_InpEvalBars) res = 2;
      }
      if(res != 0) { SMC_g_ev[i].result = res; SMC_g_ev[i].rbar = b; }
   }
}

void SMC_UpdateZones(int b)
{
   int n = ArraySize(SMC_g_z);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_z[i].state == 3 || SMC_g_z[i].created >= b) continue;
      double a = SMC_g_atr[SMC_g_z[i].created];
      int d = SMC_g_z[i].dir;
      if(SMC_g_z[i].state <= 1)
      {
         bool touch = (d == 1) ? (SMC_g_l[b] <= SMC_g_z[i].top) : (SMC_g_h[b] >= SMC_g_z[i].bottom);
         bool thru  = (d == 1) ? (SMC_g_c[b] < SMC_g_z[i].bottom) : (SMC_g_c[b] > SMC_g_z[i].top);
         if(touch && !SMC_g_z[i].touched) { SMC_g_z[i].touched = true; SMC_g_z[i].tbar = b; SMC_g_z[i].state = 1; }
         if(thru)
         {
            SMC_g_z[i].state = 2; SMC_g_z[i].brk = b;
            if(SMC_g_z[i].result == 0) { SMC_g_z[i].result = -1; SMC_g_z[i].rbar = b; }
            continue;
         }
         // FVG fully filled by a wick (no close through) -> used up
         if(SMC_g_z[i].kind == 1 && ((d == 1 && SMC_g_l[b] <= SMC_g_z[i].bottom) || (d == -1 && SMC_g_h[b] >= SMC_g_z[i].top)))
         {
            SMC_g_z[i].state = 3; SMC_g_z[i].endb = b;
            continue;
         }
         if(SMC_g_z[i].touched && SMC_g_z[i].result == 0)
         {
            bool away = (d == 1) ? (SMC_g_h[b] >= SMC_g_z[i].top + SMC_InpFollowATR * a) : (SMC_g_l[b] <= SMC_g_z[i].bottom - SMC_InpFollowATR * a);
            if(away) { SMC_g_z[i].result = 1; SMC_g_z[i].rbar = b; }
         }
      }
      else if(SMC_g_z[i].state == 2)
      {
         if(d == 1 && SMC_g_c[b] > SMC_g_z[i].top)     { SMC_g_z[i].state = 3; SMC_g_z[i].endb = b; }
         if(d == -1 && SMC_g_c[b] < SMC_g_z[i].bottom) { SMC_g_z[i].state = 3; SMC_g_z[i].endb = b; }
      }
   }
}

void SMC_UpdateLiq(int b)
{
   int n = ArraySize(SMC_g_lq);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_lq[i].swept || SMC_g_lq[i].created >= b) continue;
      if((SMC_g_lq[i].dir == 1 && SMC_g_h[b] > SMC_g_lq[i].price) || (SMC_g_lq[i].dir == -1 && SMC_g_l[b] < SMC_g_lq[i].price))
      { SMC_g_lq[i].swept = true; SMC_g_lq[i].sbar = b; }
   }
}

void SMC_UpdatePatterns(int b)
{
   int n = ArraySize(SMC_g_pt);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_pt[i].det >= b) continue;
      int st = SMC_g_pt[i].state, d = SMC_g_pt[i].dir;
      if(st == 0)
      {
         if(b - SMC_g_pt[i].pb[SMC_g_pt[i].n - 1] > SMC_InpPatExpiry) { SMC_g_pt[i].state = -3; continue; }
         double nk = SMC_LineAt(SMC_g_pt[i].nb1, SMC_g_pt[i].np1, SMC_g_pt[i].nb2, SMC_g_pt[i].np2, b);
         if((d == -1 && SMC_g_c[b] > SMC_g_pt[i].sl) || (d == 1 && SMC_g_c[b] < SMC_g_pt[i].sl)) { SMC_g_pt[i].state = -2; SMC_g_pt[i].rbar = b; continue; }
         if((d == -1 && SMC_g_c[b] < nk) || (d == 1 && SMC_g_c[b] > nk))
         {
            SMC_g_pt[i].state = 1; SMC_g_pt[i].cbar = b; SMC_g_pt[i].entry = SMC_g_c[b];
            if(SMC_g_pt[i].kind >= 4) SMC_g_pt[i].tp = SMC_g_pt[i].tgtFixed;
            else                  SMC_g_pt[i].tp = nk + d * SMC_g_pt[i].height;
            if((d == -1 && SMC_g_pt[i].tp >= SMC_g_pt[i].entry) || (d == 1 && SMC_g_pt[i].tp <= SMC_g_pt[i].entry))
               SMC_g_pt[i].tp = SMC_g_pt[i].entry + d * SMC_g_pt[i].height;
         }
      }
      else if(st == 1)
      {
         if((d == -1 && SMC_g_h[b] >= SMC_g_pt[i].sl) || (d == 1 && SMC_g_l[b] <= SMC_g_pt[i].sl)) { SMC_g_pt[i].state = -1; SMC_g_pt[i].rbar = b; }
         else if((d == -1 && SMC_g_l[b] <= SMC_g_pt[i].tp) || (d == 1 && SMC_g_h[b] >= SMC_g_pt[i].tp)) { SMC_g_pt[i].state = 2; SMC_g_pt[i].rbar = b; }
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
void SMC_AmdClose(int i)
{
   if(SMC_g_amd[i].state != 1) return;      // a confirmed day that never expanded is judged by its close
   int e = SMC_g_amd[i].eBar;
   double ref = (SMC_g_amd[i].mo > 0) ? SMC_g_amd[i].mo : SMC_g_c[SMC_g_amd[i].cBar];
   SMC_g_amd[i].state = ((SMC_g_amd[i].mDir == 1 && SMC_g_c[e] > ref) || (SMC_g_amd[i].mDir == -1 && SMC_g_c[e] < ref)) ? 2 : -1;
}

void SMC_ComputeAMD()
{
   ArrayResize(SMC_g_amd, 0);
   SMC_g_amdBias = 0; SMC_st_amdS = 0; SMC_st_amdF = 0;
   SMC_g_amdOk = (PeriodSeconds() <= 3600);
   if(!SMC_g_amdOk) return;
   int last = SMC_g_total - 1, cur = -1;
   for(int b = SMC_g_start; b <= last; b++)
   {
      datetime ny = SMC_ToNY(SMC_g_t[b]);
      long day = (long)((ny + 6 * 3600) / 86400);        // trading day starts 18:00 New York
      MqlDateTime d;
      TimeToStruct(ny, d);
      int h = d.hour;
      if(cur < 0 || SMC_g_amd[cur].day != day)
      {
         if(cur >= 0) SMC_AmdClose(cur);
         cur = ArraySize(SMC_g_amd);
         ArrayResize(SMC_g_amd, cur + 1, 64);
         SMC_g_amd[cur].day = day; SMC_g_amd[cur].aS = -1; SMC_g_amd[cur].aE = -1; SMC_g_amd[cur].aHi = -DBL_MAX; SMC_g_amd[cur].aLo = DBL_MAX;
         SMC_g_amd[cur].moBar = -1; SMC_g_amd[cur].mo = 0; SMC_g_amd[cur].mBar = -1; SMC_g_amd[cur].mPx = 0; SMC_g_amd[cur].mDir = 0;
         SMC_g_amd[cur].cBar = -1; SMC_g_amd[cur].eBar = b; SMC_g_amd[cur].state = 0;
      }
      SMC_g_amd[cur].eBar = b;
      bool inAsia = SMC_InHours(h, SMC_InpAsiaS, SMC_InpAsiaE);
      if(inAsia)
      {
         if(SMC_g_amd[cur].aS < 0) SMC_g_amd[cur].aS = b;
         SMC_g_amd[cur].aE = b;
         SMC_g_amd[cur].aHi = MathMax(SMC_g_amd[cur].aHi, SMC_g_h[b]);
         SMC_g_amd[cur].aLo = MathMin(SMC_g_amd[cur].aLo, SMC_g_l[b]);
      }
      if(h == 0 && SMC_g_amd[cur].moBar < 0) { SMC_g_amd[cur].moBar = b; SMC_g_amd[cur].mo = SMC_g_o[b]; }
      if(SMC_g_amd[cur].aS < 0 || inAsia || b == last) continue;     // judge closed bars only
      int dir = SMC_g_amd[cur].mDir;
      if(dir == 0)
      {
         if(!SMC_InHours(h, SMC_InpAsiaE, SMC_InpNYS)) continue;
         if(SMC_g_l[b] < SMC_g_amd[cur].aLo)      { SMC_g_amd[cur].mDir = 1;  SMC_g_amd[cur].mBar = b; SMC_g_amd[cur].mPx = SMC_g_l[b]; SMC_g_amd[cur].state = 3; }
         else if(SMC_g_h[b] > SMC_g_amd[cur].aHi) { SMC_g_amd[cur].mDir = -1; SMC_g_amd[cur].mBar = b; SMC_g_amd[cur].mPx = SMC_g_h[b]; SMC_g_amd[cur].state = 3; }
         continue;
      }
      if(SMC_g_amd[cur].state == 3)
      {
         if(dir == 1) SMC_g_amd[cur].mPx = MathMin(SMC_g_amd[cur].mPx, SMC_g_l[b]); else SMC_g_amd[cur].mPx = MathMax(SMC_g_amd[cur].mPx, SMC_g_h[b]);
         double mo = (SMC_g_amd[cur].mo > 0) ? SMC_g_amd[cur].mo : (dir == 1 ? SMC_g_amd[cur].aLo : SMC_g_amd[cur].aHi);
         bool conf = (dir == 1) ? (SMC_g_c[b] > SMC_g_amd[cur].aLo && SMC_g_c[b] > mo) : (SMC_g_c[b] < SMC_g_amd[cur].aHi && SMC_g_c[b] < mo);
         if(conf) { SMC_g_amd[cur].state = 1; SMC_g_amd[cur].cBar = b; }
      }
      else if(SMC_g_amd[cur].state == 1)
      {
         if((dir == 1 && SMC_g_c[b] < SMC_g_amd[cur].mPx) || (dir == -1 && SMC_g_c[b] > SMC_g_amd[cur].mPx)) SMC_g_amd[cur].state = -1;
         else if((dir == 1 && SMC_g_h[b] > SMC_g_amd[cur].aHi) || (dir == -1 && SMC_g_l[b] < SMC_g_amd[cur].aLo)) SMC_g_amd[cur].state = 2;
      }
   }
   if(cur >= 0 && (SMC_g_amd[cur].state == 1 || SMC_g_amd[cur].state == 2)) SMC_g_amdBias = SMC_g_amd[cur].mDir;
   int n = ArraySize(SMC_g_amd);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_amd[i].state == 2)  SMC_st_amdS++;
      if(SMC_g_amd[i].state == -1) SMC_st_amdF++;
   }
}

int SMC_SBIndex(datetime srv)
{
   MqlDateTime dt;
   TimeToStruct(SMC_ToNY(srv), dt);
   if(dt.hour == 3)  return 0;
   if(dt.hour == 10) return 1;
   if(dt.hour == 14) return 2;
   return -1;
}

// what each method said on every bar (only information known at that bar)
void SMC_RecordSeries()
{
   int last = SMC_g_total - 1;
   for(int i = 0; i < ArraySize(SMC_g_amd); i++)
      if(SMC_g_amd[i].cBar >= 0)
         for(int b = SMC_g_amd[i].cBar; b <= SMC_g_amd[i].eBar && b <= last; b++) SMC_g_amdB[b] = SMC_g_amd[i].mDir;
   for(int i = 0; i < ArraySize(SMC_g_pt); i++)
   {
      if(SMC_g_pt[i].cbar <= 0) continue;
      int e = (SMC_g_pt[i].rbar > 0) ? SMC_g_pt[i].rbar : last;
      for(int b = SMC_g_pt[i].cbar; b <= e && b <= last; b++) SMC_g_patB[b] = SMC_g_pt[i].dir;
   }
   for(int i = 0; i < ArraySize(SMC_g_tr); i++)
   {
      int e = (SMC_g_tr[i].rbar > 0) ? SMC_g_tr[i].rbar : last;
      for(int b = SMC_g_tr[i].setup; b <= e && b <= last; b++) SMC_g_mdlB[b] = SMC_g_tr[i].dir;
   }
}

//==================================================================
// STATISTICS
//==================================================================
void SMC_ComputeStats()
{
   SMC_st_bosS = SMC_st_bosF = SMC_st_chS = SMC_st_chF = SMC_st_swS = SMC_st_swF = SMC_st_obS = SMC_st_obF = SMC_st_fvS = SMC_st_fvF = 0;
   SMC_st_mdS = SMC_st_mdF = 0;
   for(int k = 0; k < 6; k++) { SMC_st_patS[k] = 0; SMC_st_patF[k] = 0; }
   int n = ArraySize(SMC_g_ev);
   for(int i = 0; i < n; i++)
   {
      int r = SMC_g_ev[i].result;
      if(r != 1 && r != -1) continue;
      if(SMC_g_ev[i].kind == 0) { if(r == 1) SMC_st_bosS++; else SMC_st_bosF++; }
      if(SMC_g_ev[i].kind == 1) { if(r == 1) SMC_st_chS++;  else SMC_st_chF++; }
      if(SMC_g_ev[i].kind == 2 && !SMC_g_ev[i].internal) { if(r == 1) SMC_st_swS++; else SMC_st_swF++; }
   }
   n = ArraySize(SMC_g_z);
   for(int i = 0; i < n; i++)
   {
      int r = SMC_g_z[i].result;
      if(r == 0) continue;
      if(SMC_g_z[i].kind == 1) { if(r == 1) SMC_st_fvS++; else SMC_st_fvF++; }
      else                 { if(r == 1) SMC_st_obS++; else SMC_st_obF++; }
   }
   n = ArraySize(SMC_g_pt);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_pt[i].state == 2)  SMC_st_patS[SMC_g_pt[i].kind]++;
      if(SMC_g_pt[i].state == -1) SMC_st_patF[SMC_g_pt[i].kind]++;
   }
   n = ArraySize(SMC_g_tr);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_tr[i].state == 2)  SMC_st_mdS++;
      if(SMC_g_tr[i].state == -1) SMC_st_mdF++;
   }
}

//==================================================================
// DRAWING - STRUCTURE / LIQUIDITY
//==================================================================
void SMC_DrawStructure()
{
   int n = ArraySize(SMC_g_ev);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_ev[i].brk < SMC_g_start || SMC_g_ev[i].kind > 1) continue;
      SMC_SEvent e = SMC_g_ev[i];
      if(e.internal && !SMC_On(SMC_F_INTERNAL)) continue;
      if(!e.internal && !SMC_On(SMC_F_SWING)) continue;
      if(e.result == -1 && !SMC_On(SMC_F_FAILED)) continue;
      if(e.internal)   // skip internal duplicates of a swing break
      {
         bool dup = false;
         for(int j = SMC_IMax(0, i - 6); j < SMC_IMin(n, i + 6); j++)
            if(j != i && !SMC_g_ev[j].internal && SMC_g_ev[j].kind <= 1 && SMC_g_ev[j].brk == e.brk && SMC_g_ev[j].dir == e.dir) dup = true;
         if(dup) continue;
      }
      color c = (e.dir == 1) ? SMC_InpBullColor : SMC_InpBearColor;
      if(e.result == -1) c = SMC_InpFailColor;
      string nm  = (e.internal ? "i" : "") + (e.kind == 1 ? "CHoCH" : "BOS");
      string txt = (e.result == -1) ? (SMC_SYM_X + " " + nm) : (e.result == 1 ? nm + " " + SMC_SYM_OK : nm);
      SMC_TL(SMC_g_t[e.from], e.level, SMC_g_t[e.brk], e.level, c, e.internal ? STYLE_DOT : STYLE_SOLID, 1);
      SMC_Txt(SMC_g_t[(e.from + e.brk) / 2], e.level, txt, c, e.internal ? 6 : 8, e.dir == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      if(e.result == -1 && !e.internal && e.rbar > 0 && (e.rbar - e.brk) <= SMC_InpFailBars)
         SMC_Txt(SMC_g_t[e.rbar], e.dir == 1 ? SMC_g_l[e.rbar] : SMC_g_h[e.rbar], "TRAP", SMC_InpFailColor, 7, e.dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
   }
   if(SMC_On(SMC_F_LABELS))
   {
      n = ArraySize(SMC_g_lb);
      for(int i = 0; i < n; i++)
      {
         if(SMC_g_lb[i].bar < SMC_g_start || SMC_g_lb[i].t == 0) continue;
         if(SMC_g_lb[i].high)
            SMC_Txt(SMC_g_t[SMC_g_lb[i].bar], SMC_g_lb[i].price, SMC_g_lb[i].t == 1 ? "HH" : "LH", SMC_g_lb[i].t == 1 ? SMC_InpBullColor : SMC_InpBearColor, 7, ANCHOR_LOWER);
         else
            SMC_Txt(SMC_g_t[SMC_g_lb[i].bar], SMC_g_lb[i].price, SMC_g_lb[i].t == 1 ? "LL" : "HL", SMC_g_lb[i].t == 1 ? SMC_InpBearColor : SMC_InpBullColor, 7, ANCHOR_UPPER);
      }
   }
   if(SMC_On(SMC_F_SWEEP))
   {
      int cnt = 0;
      n = ArraySize(SMC_g_ev);
      for(int i = n - 1; i >= 0 && cnt < 8; i--)
      {
         if(SMC_g_ev[i].kind != 2 || SMC_g_ev[i].internal || SMC_g_ev[i].brk < SMC_g_start) continue;
         if(SMC_g_ev[i].result == -1 && !SMC_On(SMC_F_FAILED)) continue;
         cnt++;
         color c = (SMC_g_ev[i].result == -1) ? SMC_InpFailColor : (SMC_g_ev[i].dir == 1 ? SMC_InpBullColor : SMC_InpBearColor);
         SMC_TL(SMC_g_t[SMC_g_ev[i].from], SMC_g_ev[i].level, SMC_g_t[SMC_g_ev[i].brk], SMC_g_ev[i].level, c, STYLE_DOT, 1);
         SMC_Txt(SMC_g_t[SMC_g_ev[i].brk], SMC_g_ev[i].extreme, (SMC_g_ev[i].dir == 1 ? "SSL sweep " : "BSL sweep ") + SMC_Mark(SMC_g_ev[i].result),
             c, 7, SMC_g_ev[i].dir == -1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      }
   }
}

void SMC_DrawLiquidity()
{
   double px = SMC_g_c[SMC_g_total - 1];
   datetime fut = SMC_FT(6);
   for(int pass = 0; pass < 2; pass++)
   {
      int kind = pass;   // 0 swing (BSL/SSL), 1 equal highs/lows
      if(kind == 0 && !SMC_On(SMC_F_LIQ)) continue;
      if(kind == 1 && !SMC_On(SMC_F_EQ)) continue;
      int cntU[2] = {0, 0}, cntS[2] = {0, 0};
      int n = ArraySize(SMC_g_lq);
      for(int i = n - 1; i >= 0; i--)
      {
         if(SMC_g_lq[i].kind != kind || SMC_g_lq[i].created < SMC_g_start) continue;
         int k = (SMC_g_lq[i].dir == 1) ? 0 : 1;
         string nm = (kind == 1) ? (SMC_g_lq[i].dir == 1 ? "EQH $$$" : "EQL $$$") : (SMC_g_lq[i].dir == 1 ? "BSL" : "SSL");
         ENUM_ANCHOR_POINT an = (SMC_g_lq[i].dir == 1) ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER;
         if(!SMC_g_lq[i].swept)
         {
            if((SMC_g_lq[i].dir == 1 && SMC_g_lq[i].price < px) || (SMC_g_lq[i].dir == -1 && SMC_g_lq[i].price > px)) continue;
            if(cntU[k] >= SMC_InpMaxLiq) continue;
            cntU[k]++;
            color c = (kind == 1) ? SMC_InpLiqColor : (SMC_g_lq[i].dir == 1 ? SMC_InpBearColor : SMC_InpBullColor);
            SMC_TL(SMC_g_t[SMC_g_lq[i].b1], SMC_g_lq[i].price, fut, SMC_g_lq[i].price, c, kind == 1 ? STYLE_DOT : STYLE_DASH, 1);
            SMC_Txt(fut, SMC_g_lq[i].price, nm + " " + SMC_Px(SMC_g_lq[i].price), c, 7, an);
         }
         else if(SMC_On(SMC_F_FAILED) || kind == 1)
         {
            if(cntS[k] >= 2 || SMC_g_lq[i].sbar < 0) continue;
            cntS[k]++;
            SMC_TL(SMC_g_t[SMC_g_lq[i].b1], SMC_g_lq[i].price, SMC_g_t[SMC_g_lq[i].sbar], SMC_g_lq[i].price, SMC_InpFailColor, STYLE_DOT, 1);
            SMC_Txt(SMC_g_t[SMC_g_lq[i].sbar], SMC_g_lq[i].price, "$ " + nm + " taken", SMC_InpFailColor, 6,
                SMC_g_lq[i].dir == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
         }
      }
   }
   if(SMC_On(SMC_F_PDH))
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
         datetime t2 = SMC_FT(16);
         SMC_TL(t, h, t2, h, SMC_InpLiqColor, k == 0 ? STYLE_DASH : STYLE_DASHDOTDOT, 1);
         SMC_TL(t, l, t2, l, SMC_InpLiqColor, k == 0 ? STYLE_DASH : STYLE_DASHDOTDOT, 1);
         SMC_Txt(t2, h, hn[k] + " " + SMC_Px(h) + (ch > h ? " (taken)" : ""), SMC_InpLiqColor, 7, ANCHOR_RIGHT_LOWER);
         SMC_Txt(t2, l, ln[k] + " " + SMC_Px(l) + (cl < l ? " (taken)" : ""), SMC_InpLiqColor, 7, ANCHOR_RIGHT_UPPER);
      }
   }
}

//==================================================================
// DRAWING - ZONES (nearest N to price, inside proximity)
//==================================================================
bool SMC_InCat(int i, int cat)
{
   int k = SMC_g_z[i].kind, d = SMC_g_z[i].dir, s = SMC_g_z[i].state;
   bool live = (s <= 1 && SMC_g_z[i].result != 1);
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

bool SMC_UsedCat(int i, int cat)
{
   int k = SMC_g_z[i].kind, d = SMC_g_z[i].dir;
   if(SMC_g_z[i].result != 1) return false;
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

void SMC_DrawOneZone(int i, int cat, bool used)
{
   SMC_SZone z = SMC_g_z[i];
   color base;
   string nm;
   switch(cat)
   {
      case 0:  base = SMC_InpBullColor;    nm = z.internal ? "iOB+" : "OB+"; break;
      case 1:  base = SMC_InpBearColor;    nm = z.internal ? "iOB-" : "OB-"; break;
      case 2:  base = SMC_InpBreakerColor; nm = (z.dir == 1) ? "BRKR- (failed OB+)" : "BRKR+ (failed OB-)"; break;
      case 3:  base = SMC_InpMBColor;      nm = (z.dir == 1) ? "MB+" : "MB-"; break;
      case 4:  base = SMC_InpFVGBull;      nm = "FVG+"; break;
      case 5:  base = SMC_InpFVGBear;      nm = "FVG-"; break;
      default: base = SMC_InpIFVGColor;    nm = (z.dir == 1) ? "IFVG-" : "IFVG+"; break;
   }
   datetime t1 = SMC_g_t[z.bar];
   datetime t2 = used ? SMC_g_t[SMC_IMax(z.rbar, z.bar + 1)] : SMC_FT(6);
   double alpha = used ? 0.14 : (z.state == 1 ? 0.20 : 0.34);
   SMC_Fill(t1, z.top, t2, z.bottom, base, alpha);
   if(!used && (cat == 4 || cat == 5))
   {
      double ce = (z.top + z.bottom) / 2.0;
      SMC_TL(t1, ce, t2, ce, SMC_Blend(base, 0.7), STYLE_DOT, 1);    // consequent encroachment
   }
   string t = nm + (used ? " " + SMC_SYM_OK : (z.state == 1 && cat != 2 && cat != 6 ? " (tapped)" : ""));
   SMC_Txt(t2, (z.top + z.bottom) / 2.0, t, base, 6, used ? ANCHOR_RIGHT : ANCHOR_LEFT);
}

void SMC_DrawZoneCat(int cat, int feature)
{
   if(!SMC_On(feature)) return;
   double px = SMC_g_c[SMC_g_total - 1];
   double lim = SMC_InpProxATR * SMC_g_atr[SMC_g_total - 2];
   int n = ArraySize(SMC_g_z);
   int idx[]; double dist[];
   int m = 0;
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_z[i].created < SMC_g_start || !SMC_InCat(i, cat)) continue;
      double d = (px > SMC_g_z[i].top) ? px - SMC_g_z[i].top : (px < SMC_g_z[i].bottom ? SMC_g_z[i].bottom - px : 0.0);
      if(d > lim) continue;
      ArrayResize(idx, m + 1); ArrayResize(dist, m + 1);
      idx[m] = i; dist[m] = d; m++;
   }
   for(int k = 0; k < SMC_InpMaxZones && k < m; k++)
   {
      int best = k;
      for(int j = k + 1; j < m; j++) if(dist[j] < dist[best]) best = j;
      int ti = idx[k]; idx[k] = idx[best]; idx[best] = ti;
      double td = dist[k]; dist[k] = dist[best]; dist[best] = td;
      SMC_DrawOneZone(idx[k], cat, false);
   }
   if(SMC_InpShowUsed && cat != 2 && cat != 6)
   {
      int cnt = 0;
      for(int i = n - 1; i >= 0 && cnt < 2; i--)
      {
         if(SMC_g_z[i].created < SMC_g_start || !SMC_UsedCat(i, cat) || SMC_g_z[i].rbar < 0) continue;
         cnt++;
         SMC_DrawOneZone(i, cat, true);
      }
   }
}

void SMC_DrawHTFFVG()
{
   if(!SMC_On(SMC_F_HTFFVG)) return;
   double px = SMC_g_c[SMC_g_total - 1];
   double lim = SMC_InpProxATR * 2.0 * SMC_g_atr[SMC_g_total - 2];
   int cnt = 0;
   for(int i = ArraySize(SMC_g_hf) - 1; i >= 0 && cnt < SMC_InpMaxZones * 2; i--)
   {
      if(SMC_g_hf[i].t1 != 0 || SMC_g_hf[i].t0 < SMC_g_t[SMC_g_start]) continue;
      double d = (px > SMC_g_hf[i].top) ? px - SMC_g_hf[i].top : (px < SMC_g_hf[i].bottom ? SMC_g_hf[i].bottom - px : 0.0);
      if(d > lim) continue;
      cnt++;
      color c = (SMC_g_hf[i].dir == 1) ? SMC_InpFVGBull : SMC_InpFVGBear;
      SMC_Box(SMC_g_hf[i].t0, SMC_g_hf[i].top, SMC_FT(10), SMC_g_hf[i].bottom, c, false, STYLE_DASH);
      SMC_Txt(SMC_FT(10), SMC_g_hf[i].top, SMC_TFName(SMC_g_htf[0]) + " FVG" + (SMC_g_hf[i].dir == 1 ? "+" : "-"), c, 7, ANCHOR_RIGHT_LOWER);
   }
}

//==================================================================
// DRAWING - FIB / SESSIONS / PATTERNS / MODEL / SMT
//==================================================================
void SMC_DrawFib()
{
   if(!(SMC_g_sw.hasH && SMC_g_sw.hasL)) return;
   if(!SMC_On(SMC_F_FIB) && !SMC_On(SMC_F_OTE) && !SMC_On(SMC_F_PD)) return;
   double top = SMC_g_sw.trailTop, bot = SMC_g_sw.trailBot, R = top - bot;
   if(R <= 0) return;
   int dir = (SMC_g_sw.trend >= 0) ? 1 : -1;
   int sb  = SMC_IMin(SMC_g_sw.trailTopBar, SMC_g_sw.trailBotBar);
   if(sb < 0) return;
   datetime t1 = SMC_g_t[sb], t2 = SMC_FT(14), tl = SMC_FT(15);
   double eq = (top + bot) / 2.0;
   if(SMC_On(SMC_F_PD))
   {
      SMC_Box(t1, top, t2, eq, SMC_Blend(SMC_InpBearColor, 0.5), false, STYLE_DOT);
      SMC_Box(t1, eq, t2, bot, SMC_Blend(SMC_InpBullColor, 0.5), false, STYLE_DOT);
      SMC_Txt(t1, top, "PREMIUM", SMC_InpBearColor, 7, ANCHOR_LEFT_LOWER);
      SMC_Txt(t1, bot, "DISCOUNT", SMC_InpBullColor, 7, ANCHOR_LEFT_UPPER);
      SMC_TL(t1, eq, t2, eq, clrSilver, STYLE_DASH, 1);
      SMC_Txt(tl, eq, "EQ 0.5  " + SMC_Px(eq), clrSilver, 7, ANCHOR_LEFT);
   }
   if(SMC_On(SMC_F_FIB))
   {
      double lv[] = {0.0, 0.236, 0.382, 0.5, 0.618, 0.705, 0.786, 1.0};
      for(int i = 0; i < ArraySize(lv); i++)
      {
         double pr = (dir == 1) ? top - lv[i] * R : bot + lv[i] * R;
         SMC_TL(t1, pr, t2, pr, SMC_InpFibColor, STYLE_DOT, 1);
         SMC_Txt(tl, pr, DoubleToString(lv[i], 3) + "  " + SMC_Px(pr), SMC_InpFibColor, 7, ANCHOR_LEFT);
      }
      double ex[] = {0.272, 0.618, 1.0};
      for(int i = 0; i < ArraySize(ex); i++)
      {
         double pr = (dir == 1) ? top + ex[i] * R : bot - ex[i] * R;
         SMC_TL(t1, pr, t2, pr, SMC_InpFibColor, STYLE_DASHDOT, 1);
         SMC_Txt(tl, pr, "-" + DoubleToString(ex[i], 3) + " TGT " + SMC_Px(pr), SMC_InpFibColor, 7, ANCHOR_LEFT);
      }
   }
   if(SMC_On(SMC_F_OTE))
   {
      double p1 = (dir == 1) ? top - 0.62 * R : bot + 0.62 * R;
      double p2 = (dir == 1) ? top - 0.79 * R : bot + 0.79 * R;
      double p3 = (dir == 1) ? top - 0.705 * R : bot + 0.705 * R;
      SMC_Fill(t1, p1, t2, p2, SMC_InpFibColor, 0.16);
      SMC_TL(t1, p3, t2, p3, SMC_InpFibColor, STYLE_DOT, 1);
      SMC_Txt(t2, p1, (dir == 1 ? "BUY OTE 0.62-0.79" : "SELL OTE 0.62-0.79"), SMC_InpFibColor, 7, dir == 1 ? ANCHOR_RIGHT_LOWER : ANCHOR_RIGHT_UPPER);
   }
}

void SMC_DrawSessions()
{
   if(!SMC_On(SMC_F_SESS) || PeriodSeconds() > 3600) return;
   datetime from = SMC_g_t[SMC_g_total - 1] - (datetime)(SMC_InpSessDays * 86400);
   int cur = -1, sb = -1;
   double hi = 0, lo = 0;
   for(int b = SMC_g_start; b <= SMC_g_total; b++)
   {
      int k = (b < SMC_g_total && SMC_g_t[b] >= from) ? SMC_SessIndex(SMC_g_t[b]) : -1;
      if(k != cur || b == SMC_g_total)
      {
         if(cur >= 0 && sb >= 0)
         {
            int eb = b - 1;
            if(SMC_InpSessFill) SMC_Fill(SMC_g_t[sb], hi, SMC_g_t[eb] + PeriodSeconds() - 1, lo, SMC_g_sessClr[cur], 0.10);
            else            SMC_Box(SMC_g_t[sb], hi, SMC_g_t[eb] + PeriodSeconds() - 1, lo, SMC_g_sessClr[cur], false, STYLE_DOT);
            SMC_Txt(SMC_g_t[sb], hi, SMC_g_sessName[cur] + "  " + SMC_SessHours(cur), SMC_g_sessClr[cur], 6, ANCHOR_LEFT_LOWER);
            if(cur == 0) SMC_TL(SMC_g_t[sb], (hi + lo) / 2.0, SMC_g_t[eb], (hi + lo) / 2.0, SMC_g_sessClr[cur], STYLE_DOT, 1);
         }
         if(b == SMC_g_total) break;
         cur = k; sb = b; hi = SMC_g_h[b]; lo = SMC_g_l[b];
      }
      else if(cur >= 0) { hi = MathMax(hi, SMC_g_h[b]); lo = MathMin(lo, SMC_g_l[b]); }
   }
}

void SMC_DrawSilverBullet()
{
   if(!SMC_On(SMC_F_SB) || PeriodSeconds() > 1800) return;     // 1-hour windows: M30 or lower
   datetime from = SMC_g_t[SMC_g_total - 1] - (datetime)(SMC_InpSessDays * 86400);
   int cur = -1, sb = -1;
   double hi = 0, lo = 0;
   for(int b = SMC_g_start; b <= SMC_g_total; b++)
   {
      int k = (b < SMC_g_total && SMC_g_t[b] >= from) ? SMC_SBIndex(SMC_g_t[b]) : -1;
      if(k != cur || b == SMC_g_total)
      {
         if(cur >= 0 && sb >= 0)
         {
            SMC_Box(SMC_g_t[sb], hi, SMC_g_t[b - 1] + PeriodSeconds() - 1, lo, clrGold, false, STYLE_DASH);
            SMC_Txt(SMC_g_t[sb], hi, SMC_g_sbName[cur], clrGoldenrod, 6, ANCHOR_LEFT_LOWER);
         }
         if(b == SMC_g_total) break;
         cur = k; sb = b; hi = SMC_g_h[b]; lo = SMC_g_l[b];
      }
      else if(cur >= 0) { hi = MathMax(hi, SMC_g_h[b]); lo = MathMin(lo, SMC_g_l[b]); }
   }
}

void SMC_DrawAMD()
{
   if(!SMC_On(SMC_F_AMD) || !SMC_g_amdOk) return;
   int n = ArraySize(SMC_g_amd);
   for(int i = SMC_IMax(0, n - SMC_InpAMDDays); i < n; i++)
   {
      SMC_SAmd a = SMC_g_amd[i];
      if(a.aS < 0 || a.aHi <= a.aLo) continue;
      SMC_Fill(SMC_g_t[a.aS], a.aHi, SMC_g_t[a.aE] + PeriodSeconds() - 1, a.aLo, clrMediumPurple, 0.14);
      SMC_Txt(SMC_g_t[a.aS], a.aHi, "A  ACCUMULATION", clrMediumPurple, 7, ANCHOR_LEFT_LOWER);
      if(a.mDir == 0 || a.mBar < 0) continue;
      color mc = (a.mDir == 1) ? SMC_InpBullColor : SMC_InpBearColor;
      double lvl = (a.mDir == 1) ? a.aLo : a.aHi;
      SMC_TL(SMC_g_t[a.aE], lvl, SMC_g_t[a.mBar], lvl, mc, STYLE_DOT, 1);
      SMC_Txt(SMC_g_t[a.mBar], a.mPx, a.mDir == 1 ? "M  JUDAS " + SMC_SYM_DN + " Asia low swept" : "M  JUDAS " + SMC_SYM_UP + " Asia high swept",
          mc, 7, a.mDir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
      if(a.cBar >= 0)
      {
         string r = (a.state == 2) ? " " + SMC_SYM_OK : (a.state == -1 ? " " + SMC_SYM_X : "");
         color dc = (a.state == -1) ? SMC_InpFailColor : mc;
         SMC_Txt(SMC_g_t[a.cBar], a.mDir == 1 ? SMC_g_h[a.cBar] : SMC_g_l[a.cBar], "D  DISTRIBUTION " + (a.mDir == 1 ? SMC_SYM_UP : SMC_SYM_DN) + r,
             dc, 7, a.mDir == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      }
   }
}

void SMC_DrawMidnight()
{
   if(!SMC_On(SMC_F_MOPEN) || !SMC_g_amdOk) return;
   int n = ArraySize(SMC_g_amd);
   for(int i = SMC_IMax(0, n - SMC_InpAMDDays); i < n; i++)
   {
      if(SMC_g_amd[i].moBar < 0) continue;
      datetime t2 = (i == n - 1) ? SMC_FT(6) : SMC_g_t[SMC_g_amd[i].eBar];
      SMC_TL(SMC_g_t[SMC_g_amd[i].moBar], SMC_g_amd[i].mo, t2, SMC_g_amd[i].mo, clrDodgerBlue, STYLE_DASH, 1);
      SMC_Txt(t2, SMC_g_amd[i].mo, "MIDNIGHT OPEN " + SMC_Px(SMC_g_amd[i].mo), clrDodgerBlue, 6, ANCHOR_RIGHT_LOWER);
   }
}

void SMC_DrawPatterns()
{
   if(!SMC_On(SMC_F_PAT)) return;
   int cnt = 0;
   for(int i = ArraySize(SMC_g_pt) - 1; i >= 0 && cnt < SMC_InpMaxPat; i--)
   {
      SMC_SPat p = SMC_g_pt[i];
      if(p.pb[0] < SMC_g_start) continue;
      if(p.state == -2 || p.state == -3) continue;
      if(p.state == -1 && !SMC_On(SMC_F_FAILED)) continue;
      cnt++;
      color c = (p.state == -1) ? SMC_InpFailColor : (p.dir == 1 ? SMC_InpBullColor : SMC_InpBearColor);
      for(int k = 0; k < p.n - 1; k++) SMC_TL(SMC_g_t[p.pb[k]], p.pp[k], SMC_g_t[p.pb[k + 1]], p.pp[k + 1], c, STYLE_SOLID, 2);
      int endb = (p.cbar > 0) ? p.cbar : SMC_g_total - 1;
      SMC_TL(SMC_g_t[p.nb1], p.np1, SMC_g_t[endb], SMC_LineAt(p.nb1, p.np1, p.nb2, p.np2, endb), c, STYLE_DASH, 1);
      if(p.kind >= 4) SMC_TL(SMC_g_t[p.ob1], p.op1, SMC_g_t[endb], SMC_LineAt(p.ob1, p.op1, p.ob2, p.op2, endb), c, STYLE_DASH, 1);
      int top = 0;
      for(int k = 1; k < p.n; k++)
         if((p.dir == -1 && p.pp[k] > p.pp[top]) || (p.dir == 1 && p.pp[k] < p.pp[top])) top = k;
      string st = (p.state == 0) ? " (forming)" : (p.state == 1 ? " - ACTIVE" : (p.state == 2 ? " " + SMC_SYM_OK + " target hit" : " " + SMC_SYM_X + " failed"));
      SMC_Txt(SMC_g_t[p.pb[top]], p.pp[top], SMC_g_patName[p.kind] + st, c, 8, p.dir == -1 ? ANCHOR_LOWER : ANCHOR_UPPER);
      if(p.cbar > 0)
      {
         int e2 = SMC_IMin(p.cbar + 12, SMC_g_total - 1);
         if(p.rbar > 0) e2 = p.rbar;
         SMC_TL(SMC_g_t[p.cbar], p.entry, SMC_g_t[e2], p.entry, clrSilver, STYLE_SOLID, 1);
         SMC_TL(SMC_g_t[p.cbar], p.sl, SMC_g_t[e2], p.sl, SMC_InpBearColor, STYLE_DOT, 1);
         SMC_TL(SMC_g_t[p.cbar], p.tp, SMC_g_t[e2], p.tp, SMC_InpBullColor, STYLE_DOT, 1);
         SMC_Txt(SMC_g_t[p.cbar], p.entry, "Entry", clrSilver, 6, ANCHOR_RIGHT);
         SMC_Txt(SMC_g_t[p.cbar], p.sl, "Stoploss", SMC_InpBearColor, 6, ANCHOR_RIGHT);
         SMC_Txt(SMC_g_t[p.cbar], p.tp, "Target", SMC_InpBullColor, 6, ANCHOR_RIGHT);
      }
   }
}

void SMC_DrawSMT()
{
   if(!SMC_On(SMC_F_SMT)) return;
   int cnt = 0;
   for(int i = ArraySize(SMC_g_smt) - 1; i >= 0 && cnt < 6; i--)
   {
      if(SMC_g_smt[i].a < SMC_g_start) continue;
      cnt++;
      color c = (SMC_g_smt[i].dir == 1) ? SMC_InpBullColor : SMC_InpBearColor;
      SMC_TL(SMC_g_t[SMC_g_smt[i].a], SMC_g_smt[i].pa, SMC_g_t[SMC_g_smt[i].b], SMC_g_smt[i].pb, c, STYLE_SOLID, 2);
      SMC_Txt(SMC_g_t[SMC_g_smt[i].b], SMC_g_smt[i].pb, SMC_g_smt[i].dir == 1 ? "SMT+" : "SMT-", c, 7, SMC_g_smt[i].dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
   }
}

string SMC_Grade(int g) { return g >= 7 ? "A+" : (g >= 5 ? "A" : "B"); }

void SMC_DrawModel()
{
   if(!SMC_On(SMC_F_MODEL)) return;
   int cnt = 0;
   for(int i = ArraySize(SMC_g_tr) - 1; i >= 0 && cnt < SMC_InpMaxTrades; i--)
   {
      SMC_STrade t = SMC_g_tr[i];
      if(t.setup < SMC_g_start) continue;
      if(t.state == -2 || t.state == -3) { if(i != ArraySize(SMC_g_tr) - 1) continue; }
      if(t.state == -1 && !SMC_On(SMC_F_FAILED)) continue;
      cnt++;
      bool live = (t.state == 0 || t.state == 1);
      datetime t1 = SMC_g_t[t.setup];
      datetime t2 = live ? SMC_FT(10) : SMC_g_t[SMC_IMax(t.rbar, t.setup + 1)];
      color cTP = SMC_InpBullColor, cSL = SMC_InpBearColor;
      if(t.state != 0) { SMC_Fill(t1, t.entry, t2, t.tp, cTP, 0.22); SMC_Fill(t1, t.entry, t2, t.sl, cSL, 0.22); }
      else             { SMC_Box(t1, t.entry, t2, t.tp, cTP, false, STYLE_DOT); SMC_Box(t1, t.entry, t2, t.sl, cSL, false, STYLE_DOT); }
      SMC_TL(t1, t.entry, t2, t.entry, clrSilver, STYLE_SOLID, 1);
      string res;
      switch(t.state)
      {
         case 0:  res = "PENDING (IOFED limit)"; break;
         case 1:  res = "ACTIVE"; break;
         case 2:  res = SMC_SYM_OK + " TP HIT"; break;
         case -1: res = SMC_SYM_X + " SL HIT"; break;
         case -2: res = "expired"; break;
         default: res = "missed (no retrace)"; break;
      }
      color lc = (t.dir == 1) ? SMC_InpBullColor : SMC_InpBearColor;
      if(t.state == -1) lc = SMC_InpFailColor;
      SMC_Txt(t1, t.tp, "ICT M1 " + (t.dir == 1 ? "BUY " : "SELL ") + SMC_Grade(t.grade) + " (" +
          IntegerToString(t.grade) + "/" + IntegerToString(SMC_NCHK) + ")  " + res, lc, 7, t.dir == 1 ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER);
      SMC_Txt(t2, t.entry, "Entry " + SMC_Px(t.entry), clrSilver, 6, ANCHOR_LEFT);
      SMC_Txt(t2, t.sl, "SL " + SMC_Px(t.sl), cSL, 6, ANCHOR_LEFT);
      SMC_Txt(t2, t.tp, "TP 1:" + DoubleToString(SMC_InpRR, 1) + " " + SMC_Px(t.tp), cTP, 6, ANCHOR_LEFT);
      SMC_Txt(SMC_g_t[t.ext], t.extP, t.grab ? "LIQ GRAB" : "FAILED SWING", lc, 6, t.dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
      SMC_Fill(SMC_g_t[t.fvgBar], t.fvgTop, SMC_g_t[t.setup], t.fvgBot, t.dir == 1 ? SMC_InpFVGBull : SMC_InpFVGBear, 0.35);
   }
}

void SMC_DrawAll()
{
   ObjectsDeleteAll(0, SMC_PFX + "o");
   SMC_g_obj = 0;
   SMC_g_rn = 0;
   if(SMC_g_total < 10) return;
   SMC_DrawSessions();
   SMC_DrawSilverBullet();
   SMC_DrawAMD();
   SMC_DrawMidnight();
   SMC_DrawFib();
   SMC_DrawHTFFVG();
   SMC_DrawZoneCat(0, SMC_F_BULLOB);
   SMC_DrawZoneCat(1, SMC_F_BEAROB);
   SMC_DrawZoneCat(2, SMC_F_BREAKER);
   SMC_DrawZoneCat(3, SMC_F_MB);
   SMC_DrawZoneCat(4, SMC_F_BULLFVG);
   SMC_DrawZoneCat(5, SMC_F_BEARFVG);
   SMC_DrawZoneCat(6, SMC_F_IFVG);
   SMC_DrawLiquidity();
   SMC_DrawStructure();
   SMC_DrawPatterns();
   SMC_DrawSMT();
   SMC_DrawModel();
   SMC_Render();
   // keep buttons and panel above the freshly drawn chart objects
   ObjectsDeleteAll(0, SMC_PFX + "D_");
   SMC_g_prevRows = 0;
   ObjectsDeleteAll(0, SMC_PFX + "B_");
   SMC_DrawButtons();
}

//==================================================================
// BUTTONS
//==================================================================
string SMC_GVName(int i) { return SMC_PFX + "v3_" + IntegerToString(ChartID()) + "_" + IntegerToString(i); }

void SMC_LoadStates()
{
   for(int i = 0; i < SMC_NF; i++)
   {
      string n = SMC_GVName(i);
      SMC_g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : SMC_g_defOn[i];
   }
   string pn = SMC_GVName(99);
   SMC_g_page = GlobalVariableCheck(pn) ? (int)GlobalVariableGet(pn) : 0;
   if(SMC_g_page < 0 || SMC_g_page > 3) SMC_g_page = 0;
}

void SMC_SaveStates()
{
   for(int i = 0; i < SMC_NF; i++) GlobalVariableSet(SMC_GVName(i), SMC_g_on[i] ? 1.0 : 0.0);
   GlobalVariableSet(SMC_GVName(99), SMC_g_page);
}

// in the suite only the buttons of the selected method are shown
bool SMC_BtnShown(int i)
{
   int a = Hub_Active();
   if(a < 0) return true;
   if(a > 3 || i == SMC_B_PAGE) return false;
   return SMC_g_grp[i] < 0 || SMC_g_grp[i] == a;
}

int SMC_BtnRows()
{
   int cols = SMC_IMax(1, SMC_InpPanelRight ? SMC_InpBtnCols : SMC_InpBtnPerRow), c = 0;
   for(int i = 0; i < SMC_NB; i++) if(SMC_BtnShown(i)) c++;
   return (c + cols - 1) / cols;
}

// split long values onto extra lines so the panel can stay narrow
void SMC_WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[]; int t[];
   int n = 0;
   for(int i = 0; i < SMC_g_dn; i++)
   {
      string key = SMC_g_dk[i], val = SMC_g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (SMC_g_dt[i] == 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1); ArrayResize(t, n + 1);
         k[n] = key; v[n] = part; c[n] = SMC_g_dc[i]; t[n] = SMC_g_dt[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(SMC_g_dk, n); ArrayResize(SMC_g_dv, n); ArrayResize(SMC_g_dc, n); ArrayResize(SMC_g_dt, n);
   for(int i = 0; i < n; i++) { SMC_g_dk[i] = k[i]; SMC_g_dv[i] = v[i]; SMC_g_dc[i] = c[i]; SMC_g_dt[i] = t[i]; }
   SMC_g_dn = n;
}

int SMC_PanelX() { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - SMC_InpPanelW - 10; }


void SMC_DrawButtons()
{
   int h = 18, gap = 2;
   int cols = SMC_IMax(1, SMC_InpPanelRight ? SMC_InpBtnCols : SMC_InpBtnPerRow);
   int bw   = SMC_InpPanelRight ? (SMC_InpPanelW - gap * (cols - 1)) / cols : SMC_InpBtnW;
   int x0   = SMC_InpPanelRight ? SMC_PanelX() : SMC_InpBtnX;
   int y0   = SMC_InpPanelRight ? SMC_InpPanelY : SMC_InpBtnY;
   int vi = 0;
   for(int i = 0; i < SMC_NB; i++)
   {
      string n = SMC_PFX + "B_" + IntegerToString(i);
      if(!SMC_BtnShown(i)) { ObjectDelete(0, n); continue; }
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
      ObjectSetString(0, n, OBJPROP_TEXT, (i == SMC_B_PAGE) ? SMC_g_pageName[SMC_g_page] : SMC_g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, SMC_g_btnTip[i]);
      color bg, fg;
      if(i >= SMC_NF)     { bg = C'30,60,110'; fg = clrWhite; }
      else if(SMC_g_on[i]) { bg = C'0,105,85';  fg = clrWhite; }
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
void SMC_AddRow(string k, string v, color c, int type)
{
   ArrayResize(SMC_g_dk, SMC_g_dn + 1); ArrayResize(SMC_g_dv, SMC_g_dn + 1);
   ArrayResize(SMC_g_dc, SMC_g_dn + 1); ArrayResize(SMC_g_dt, SMC_g_dn + 1);
   SMC_g_dk[SMC_g_dn] = k; SMC_g_dv[SMC_g_dn] = v; SMC_g_dc[SMC_g_dn] = c; SMC_g_dt[SMC_g_dn] = type;
   SMC_g_dn++;
}

void SMC_Lbl(string n, int x, int y, string txt, color c, int sz)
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

string SMC_TrendStr(int t) { return t == 1 ? "BULLISH " + SMC_SYM_UP : (t == -1 ? "BEARISH " + SMC_SYM_DN : "RANGING"); }
color  SMC_TrendClr(int t) { return t == 1 ? SMC_InpBullColor : (t == -1 ? SMC_InpBearColor : clrSilver); }

string SMC_StatStr(int s, int f, color &c)
{
   int tot = s + f;
   if(tot == 0) { c = clrSilver; return "no data yet"; }
   double p = 100.0 * s / tot;
   c = (p >= 60) ? SMC_InpBullColor : (p < 40 ? SMC_InpBearColor : clrKhaki);
   return StringFormat("%3d %s %3d %s  %5.1f%%", s, SMC_SYM_OK, f, SMC_SYM_X, p);
}

string SMC_LastEvent(bool internal, color &c)
{
   for(int i = ArraySize(SMC_g_ev) - 1; i >= 0; i--)
   {
      if(SMC_g_ev[i].kind > 1 || SMC_g_ev[i].internal != internal) continue;
      c = (SMC_g_ev[i].result == -1) ? SMC_InpFailColor : SMC_TrendClr(SMC_g_ev[i].dir);
      string r = (SMC_g_ev[i].result == 1) ? SMC_SYM_OK : (SMC_g_ev[i].result == -1 ? SMC_SYM_X + " FAILED" : "...");
      return (SMC_g_ev[i].dir == 1 ? "Bull " : "Bear ") + (SMC_g_ev[i].kind == 1 ? "CHoCH" : "BOS") +
             "  " + IntegerToString(SMC_g_total - 2 - SMC_g_ev[i].brk) + " bars  " + r;
   }
   c = clrSilver;
   return "none";
}

string SMC_NearestPOI(int dir, double px, color &c)
{
   int bi = -1; double bd = DBL_MAX;
   int n = ArraySize(SMC_g_z);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_z[i].state == 3) continue;
      int ed = (SMC_g_z[i].state == 2) ? -SMC_g_z[i].dir : SMC_g_z[i].dir;
      if(ed != dir) continue;
      double d;
      if(dir == 1) { if(SMC_g_z[i].bottom > px) continue; d = MathMax(0.0, px - SMC_g_z[i].top); }
      else         { if(SMC_g_z[i].top < px)    continue; d = MathMax(0.0, SMC_g_z[i].bottom - px); }
      if(d < bd) { bd = d; bi = i; }
   }
   c = SMC_TrendClr(dir);
   if(bi < 0) { c = clrSilver; return "none"; }
   string nm;
   if(SMC_g_z[bi].state == 2) nm = (SMC_g_z[bi].kind == 1) ? "IFVG" : "BRKR";
   else nm = (SMC_g_z[bi].kind == 1) ? "FVG" : (SMC_g_z[bi].kind == 2 ? "MB" : "OB");
   string inside = (bd == 0) ? " INSIDE" : " " + IntegerToString((int)(bd / _Point)) + "p";
   return nm + " " + SMC_Px(SMC_g_z[bi].bottom) + "-" + SMC_Px(SMC_g_z[bi].top) + inside;
}

string SMC_NearestLiq(int dir, double px)
{
   double p = SMC_NearestLiqBeyond(dir, px, SMC_g_total);
   if(p == 0.0) return "none";
   return SMC_Px(p) + "  (" + IntegerToString((int)(MathAbs(p - px) / _Point)) + "p)";
}

void SMC_DrawDashboard(double px)
{
   if(!SMC_On(SMC_F_DASH) || SMC_g_total < 10)
   {
      ObjectsDeleteAll(0, SMC_PFX + "D_");
      SMC_g_prevRows = 0;
      return;
   }
   int pg = Hub_Active();
   if(pg > 3) { ObjectsDeleteAll(0, SMC_PFX + "D_"); SMC_g_prevRows = 0; return; }
   if(pg < 0) pg = SMC_g_page;
   SMC_g_dn = 0;
   color accent = clrGold, txt = C'200,205,215', cc = clrSilver;
   string v;
   string ttl[4] = {"SMC - SMART MONEY CONCEPTS", "ICT - INNER CIRCLE TRADER", "AMD - POWER OF 3", "CHART PATTERNS"};
   SMC_AddRow(ttl[pg], "", accent, 1);
   SMC_AddRow("Symbol", _Symbol + "  " + SMC_TFName((ENUM_TIMEFRAMES)_Period) + "  " + SMC_Px(px), txt, 0);
   double top = SMC_g_sw.trailTop, bot = SMC_g_sw.trailBot, R = top - bot;
   bool rangeOk = (SMC_g_sw.hasH && SMC_g_sw.hasL && R > 0);
   double pct = rangeOk ? 100.0 * (px - bot) / R : 50.0;

   if(pg == 0)          // ---------------- SMC ----------------
   {
      SMC_AddRow("MARKET STRUCTURE", "", accent, 2);
      SMC_AddRow("Swing Trend",    SMC_TrendStr(SMC_g_sw.trend), SMC_TrendClr(SMC_g_sw.trend), 0);
      SMC_AddRow("Internal Trend", SMC_TrendStr(SMC_g_in.trend), SMC_TrendClr(SMC_g_in.trend), 0);
      v = SMC_LastEvent(false, cc); SMC_AddRow("Last Swing",    v, cc, 0);
      v = SMC_LastEvent(true,  cc); SMC_AddRow("Last Internal", v, cc, 0);
      SMC_AddRow("PRICE LOCATION", "", accent, 2);
      if(rangeOk)
      {
         string z = (pct > 55) ? "PREMIUM" : (pct < 45 ? "DISCOUNT" : "EQUILIBRIUM");
         SMC_AddRow("Dealing Range", SMC_Px(bot) + " - " + SMC_Px(top), txt, 0);
         SMC_AddRow("Zone", z + "  " + DoubleToString(pct, 1) + "%", (pct > 55) ? SMC_InpBearColor : (pct < 45 ? SMC_InpBullColor : clrSilver), 0);
      }
      v = SMC_NearestPOI(1, px, cc);  SMC_AddRow("Bull POI", v, cc, 0);
      v = SMC_NearestPOI(-1, px, cc); SMC_AddRow("Bear POI", v, cc, 0);
      SMC_AddRow("BSL above", SMC_NearestLiq(1, px), SMC_InpLiqColor, 0);
      SMC_AddRow("SSL below", SMC_NearestLiq(-1, px), SMC_InpLiqColor, 0);
      SMC_AddRow("SUCCESS / FAILED", "", accent, 2);
      v = SMC_StatStr(SMC_st_bosS, SMC_st_bosF, cc); SMC_AddRow("BOS", v, cc, 0);
      v = SMC_StatStr(SMC_st_chS,  SMC_st_chF,  cc); SMC_AddRow("CHoCH", v, cc, 0);
      v = SMC_StatStr(SMC_st_swS,  SMC_st_swF,  cc); SMC_AddRow("Liq Sweep", v, cc, 0);
      v = SMC_StatStr(SMC_st_obS,  SMC_st_obF,  cc); SMC_AddRow("OB / MB", v, cc, 0);
      v = SMC_StatStr(SMC_st_fvS,  SMC_st_fvF,  cc); SMC_AddRow("FVG", v, cc, 0);
      string bias; color bc;
      if(SMC_g_sw.trend == 1 && SMC_g_in.trend != -1)       { bias = "BULLISH - buy discount POIs"; bc = SMC_InpBullColor; }
      else if(SMC_g_sw.trend == -1 && SMC_g_in.trend != 1)  { bias = "BEARISH - sell premium POIs"; bc = SMC_InpBearColor; }
      else                                          { bias = "PULLBACK / CONFLICT - wait"; bc = clrKhaki; }
      SMC_AddRow("SMC BIAS", bias, bc, 0);
   }
   else if(pg == 1)     // ---------------- ICT ----------------
   {
      SMC_AddRow("HTF BIAS", "", accent, 2);
      int agree = 0, valid = 0;
      for(int k = 0; k < 3; k++)
      {
         string nm = SMC_TFName(SMC_g_htf[k]);
         if(!SMC_g_htfValid[k]) { SMC_AddRow(nm, "n/a", clrSilver, 0); continue; }
         if(!SMC_g_htfOk[k])    { SMC_AddRow(nm, "loading...", clrSilver, 0); continue; }
         int t = SMC_HTFNow(k); valid++;
         if(t == SMC_g_sw.trend && t != 0) agree++;
         SMC_AddRow(nm, SMC_TrendStr(t), SMC_TrendClr(t), 0);
      }
      SMC_AddRow("Alignment", IntegerToString(agree) + "/" + IntegerToString(valid) + " agree with chart",
             (valid > 0 && agree == valid) ? SMC_TrendClr(SMC_g_sw.trend) : clrKhaki, 0);
      SMC_AddRow("TIME & PRICE", "", accent, 2);
      if(PeriodSeconds() <= 3600)
      {
         int s = SMC_SessIndex(TimeCurrent());
         SMC_AddRow("Session", s >= 0 ? SMC_SYM_DOT + " " + SMC_g_sessName[s] : "between sessions", s >= 0 ? SMC_g_sessClr[s] : clrSilver, 0);
         int sbi = (PeriodSeconds() <= 1800) ? SMC_SBIndex(TimeCurrent()) : -1;
         SMC_AddRow("Silver Bullet", sbi >= 0 ? SMC_SYM_DOT + " ACTIVE " + SMC_g_sbName[sbi] : "not active", sbi >= 0 ? clrGold : clrSilver, 0);
      }
      else SMC_AddRow("Session", "use M1-H1 chart", clrSilver, 0);
      if(rangeOk)
      {
         string o = "outside"; color oc = clrSilver;
         if(px <= top - 0.62 * R && px >= top - 0.79 * R) { o = "IN BUY OTE"; oc = SMC_InpBullColor; }
         if(px >= bot + 0.62 * R && px <= bot + 0.79 * R) { o = "IN SELL OTE"; oc = SMC_InpBearColor; }
         SMC_AddRow("OTE 0.62-0.79", o, oc, 0);
         SMC_AddRow("Prem / Disc", DoubleToString(pct, 1) + "% of range", (pct > 55) ? SMC_InpBearColor : (pct < 45 ? SMC_InpBullColor : clrSilver), 0);
      }
      SMC_AddRow("ICT MODEL 1 - LATEST", "", accent, 2);
      int nt = ArraySize(SMC_g_tr);
      if(nt > 0)
      {
         SMC_STrade t = SMC_g_tr[nt - 1];
         string st;
         switch(t.state)
         {
            case 0:  st = "PENDING limit @ " + SMC_Px(t.entry); break;
            case 1:  st = "ACTIVE"; break;
            case 2:  st = "TP HIT " + SMC_SYM_OK; break;
            case -1: st = "SL HIT " + SMC_SYM_X; break;
            case -2: st = "EXPIRED"; break;
            default: st = "MISSED"; break;
         }
         SMC_AddRow("Setup", (t.dir == 1 ? "BUY " : "SELL ") + SMC_Grade(t.grade) + " " + IntegerToString(t.grade) + "/" + IntegerToString(SMC_NCHK) +
                "  " + IntegerToString(SMC_g_total - 2 - t.setup) + " bars ago", t.dir == 1 ? SMC_InpBullColor : SMC_InpBearColor, 0);
         SMC_AddRow("Status", st, txt, 0);
         SMC_AddRow("Entry/SL/TP", SMC_Px(t.entry) + " / " + SMC_Px(t.sl) + " / " + SMC_Px(t.tp), txt, 0);
         for(int k = 0; k < SMC_NCHK; k++)
            SMC_AddRow(t.chk[k] ? "  [x]" : "  [ ]", SMC_g_chkName[k], t.chk[k] ? SMC_InpBullColor : clrDimGray, 0);
      }
      else SMC_AddRow("Setup", "none yet in history", clrSilver, 0);
      v = SMC_StatStr(SMC_st_mdS, SMC_st_mdF, cc); SMC_AddRow("Model 1 stats", v, cc, 0);
      SMC_AddRow("SMT", SMC_g_cmpOn ? (SMC_g_cmpOk ? IntegerToString(ArraySize(SMC_g_smt)) + " divergences" : "loading " + SMC_InpSMTSymbol)
                            : "set SMT symbol in inputs", clrSilver, 0);
      int h1 = SMC_HTFNow(0);
      string bias; color bc;
      if(SMC_g_sw.trend == 1 && h1 == 1)        { bias = "BUYS @ discount / OTE"; bc = SMC_InpBullColor; }
      else if(SMC_g_sw.trend == -1 && h1 == -1) { bias = "SELLS @ premium / OTE"; bc = SMC_InpBearColor; }
      else                                  { bias = "WAIT - HTF / LTF conflict"; bc = clrKhaki; }
      SMC_AddRow("ICT BIAS", bias, bc, 0);
   }
   else if(pg == 2)     // ---------------- AMD ----------------
   {
      SMC_AddRow("TODAY (NY trading day)", "", accent, 2);
      int n = ArraySize(SMC_g_amd);
      if(!SMC_g_amdOk) SMC_AddRow("AMD", "use an M1-H1 chart", clrSilver, 0);
      else if(n > 0)
      {
         SMC_SAmd a = SMC_g_amd[n - 1];
         SMC_AddRow("Midnight open", a.moBar >= 0 ? SMC_Px(a.mo) + (px > a.mo ? "  price ABOVE" : "  price BELOW") : "not yet",
                a.moBar >= 0 ? (px > a.mo ? SMC_InpBullColor : SMC_InpBearColor) : clrSilver, 0);
         SMC_AddRow("A Accumulation", a.aS >= 0 ? SMC_Px(a.aLo) + " - " + SMC_Px(a.aHi) : "waiting for Asia", clrMediumPurple, 0);
         string m = "no Judas swing yet";
         if(a.mDir == 1)  m = "Asia LOW swept @ " + SMC_Px(a.mPx);
         if(a.mDir == -1) m = "Asia HIGH swept @ " + SMC_Px(a.mPx);
         SMC_AddRow("M Manipulation", m, a.mDir == 1 ? SMC_InpBullColor : (a.mDir == -1 ? SMC_InpBearColor : clrSilver), 0);
         string d = "-";
         if(a.state == 3)  d = "waiting: close back inside Asia + beyond midnight open";
         if(a.state == 1)  d = "CONFIRMED - target " + SMC_Px(a.mDir == 1 ? a.aHi : a.aLo);
         if(a.state == 2)  d = "TARGET HIT " + SMC_SYM_OK;
         if(a.state == -1) d = "FAILED " + SMC_SYM_X;
         SMC_AddRow("D Distribution", d, a.state == 2 || a.state == 1 ? SMC_TrendClr(a.mDir) : (a.state == -1 ? SMC_InpFailColor : clrSilver), 0);
         SMC_AddRow("AMD BIAS", SMC_g_amdBias == 1 ? "BULLISH " + SMC_SYM_UP + " (after Judas low)" : (SMC_g_amdBias == -1 ? "BEARISH " + SMC_SYM_DN + " (after Judas high)" : "NONE yet"),
                SMC_TrendClr(SMC_g_amdBias), 0);
         SMC_AddRow("LAST DAYS", "", accent, 2);
         for(int i = n - 2; i >= 0 && i >= n - 6; i--)
         {
            SMC_SAmd o = SMC_g_amd[i];
            string r = "no setup";
            color rc = clrSilver;
            if(o.mDir != 0)
            {
               r = (o.mDir == 1 ? "Judas low " + SMC_SYM_UP : "Judas high " + SMC_SYM_DN);
               if(o.state == 2)  { r += "  " + SMC_SYM_OK + " success"; rc = SMC_TrendClr(o.mDir); }
               if(o.state == -1) { r += "  " + SMC_SYM_X + " failed";  rc = SMC_InpFailColor; }
               if(o.state == 3)  r += "  not confirmed";
            }
            SMC_AddRow(TimeToString(SMC_g_t[o.eBar], TIME_DATE), r, rc, 0);
         }
      }
      v = SMC_StatStr(SMC_st_amdS, SMC_st_amdF, cc); SMC_AddRow("AMD stats", v, cc, 0);
   }
   else                 // ---------------- PATTERNS ----------------
   {
      SMC_AddRow("RECENT PATTERNS", "", accent, 2);
      int cnt = 0, pbias = 0;
      for(int i = ArraySize(SMC_g_pt) - 1; i >= 0 && cnt < 6; i--)
      {
         SMC_SPat p = SMC_g_pt[i];
         if(p.state == -2 || p.state == -3) continue;
         cnt++;
         string st = (p.state == 0) ? "forming" : (p.state == 1 ? "ACTIVE" : (p.state == 2 ? "target " + SMC_SYM_OK : "failed " + SMC_SYM_X));
         if(p.state == 1 && pbias == 0) pbias = p.dir;
         SMC_AddRow(SMC_g_patName[p.kind], st + "  " + IntegerToString(SMC_g_total - 2 - p.pb[p.n - 1]) + " bars",
                p.state == -1 ? SMC_InpFailColor : SMC_TrendClr(p.dir), 0);
      }
      if(cnt == 0) SMC_AddRow("Patterns", "none in history", clrSilver, 0);
      SMC_AddRow("SUCCESS / FAILED", "", accent, 2);
      v = SMC_StatStr(SMC_st_patS[0] + SMC_st_patS[1], SMC_st_patF[0] + SMC_st_patF[1], cc); SMC_AddRow("Double T/B", v, cc, 0);
      v = SMC_StatStr(SMC_st_patS[2] + SMC_st_patS[3], SMC_st_patF[2] + SMC_st_patF[3], cc); SMC_AddRow("H&S / iH&S", v, cc, 0);
      v = SMC_StatStr(SMC_st_patS[4] + SMC_st_patS[5], SMC_st_patF[4] + SMC_st_patF[5], cc); SMC_AddRow("Wedges", v, cc, 0);
      SMC_AddRow("PATTERN BIAS", pbias == 1 ? "BULLISH pattern active" : (pbias == -1 ? "BEARISH pattern active" : "no active pattern"), SMC_TrendClr(pbias), 0);
   }

   int rh = SMC_InpFontSize + 7, W = SMC_InpPanelRight ? SMC_InpPanelW : 370;
   int x  = SMC_InpPanelRight ? SMC_PanelX() : SMC_InpBtnX;
   int y  = (SMC_InpPanelRight ? SMC_InpPanelY : SMC_InpBtnY) + SMC_BtnRows() * 20 + 4;
   int vx = 112;
   SMC_WrapRows((int)((W - vx - 8) / (SMC_IMax(1, SMC_InpFontSize) * 0.75)));
   string bg = SMC_PFX + "D_bg";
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
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, SMC_g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');

   for(int i = 0; i < SMC_g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = SMC_PFX + "D_k" + IntegerToString(i), vn = SMC_PFX + "D_v" + IntegerToString(i);
      if(SMC_g_dt[i] == 1)      { SMC_Lbl(kn, x + 10, yy, SMC_g_dk[i], SMC_g_dc[i], SMC_InpFontSize + 1); SMC_Lbl(vn, x + 10, yy, " ", txt, SMC_InpFontSize); }
      else if(SMC_g_dt[i] == 2) { SMC_Lbl(kn, x + 8, yy + 2, "-- " + SMC_g_dk[i] + " --", SMC_g_dc[i], SMC_InpFontSize); SMC_Lbl(vn, x + 10, yy, " ", txt, SMC_InpFontSize); }
      else                  { SMC_Lbl(kn, x + 10, yy, SMC_g_dk[i], C'140,150,170', SMC_InpFontSize); SMC_Lbl(vn, x + vx, yy, SMC_g_dv[i], SMC_g_dc[i], SMC_InpFontSize); }
   }
   for(int i = SMC_g_dn; i < SMC_g_prevRows; i++)
   {
      ObjectDelete(0, SMC_PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, SMC_PFX + "D_v" + IntegerToString(i));
   }
   SMC_g_prevRows = SMC_g_dn;
}

//==================================================================
// COMPUTE (on every new bar)
//==================================================================
void SMC_ResetState(SMC_SState &s)
{
   ZeroMemory(s);
   s.hBar = -1; s.lBar = -1;
   s.trailTop = -DBL_MAX; s.trailBot = DBL_MAX;
   s.trailTopBar = -1; s.trailBotBar = -1;
}

void SMC_Compute()
{
   int last  = SMC_g_total - 2;
   int start = SMC_IMax(SMC_IMax(SMC_InpSwingLen, SMC_IMax(SMC_InpInternalLen, SMC_InpPatLen)) * 2 + 3, SMC_g_total - SMC_InpLookback);
   SMC_g_start = start;
   SMC_ComputeATR(start);
   SMC_g_srvOff = (long)MathRound((double)(TimeTradeServer() - TimeGMT()) / 3600.0) * 3600;

   bool allOk = true;
   for(int k = 0; k < 3; k++)
   {
      SMC_g_htf[k] = SMC_ResolveHTF(k);
      SMC_g_htfValid[k] = (PeriodSeconds(SMC_g_htf[k]) > PeriodSeconds());
      SMC_g_htfOk[k] = false;
      if(!SMC_g_htfValid[k]) continue;
      if(k == 0) SMC_g_htfOk[k] = SMC_ComputeHTF(SMC_g_htf[k], SMC_g_ht0, SMC_g_hr0, SMC_g_hTop0, SMC_g_hBot0);
      if(k == 1) SMC_g_htfOk[k] = SMC_ComputeHTF(SMC_g_htf[k], SMC_g_ht1, SMC_g_hr1, SMC_g_hTop1, SMC_g_hBot1);
      if(k == 2) SMC_g_htfOk[k] = SMC_ComputeHTF(SMC_g_htf[k], SMC_g_ht2, SMC_g_hr2, SMC_g_hTop2, SMC_g_hBot2);
      if(!SMC_g_htfOk[k]) allOk = false;
   }
   if(SMC_g_htfValid[0] && !SMC_ComputeHTFFVG(SMC_g_htf[0])) allOk = false;
   SMC_g_cmpOk = SMC_LoadCompare(SMC_IMax(0, start - 10));
   if(SMC_g_cmpOn && !SMC_g_cmpOk) allOk = false;
   SMC_g_needRebuild = !allOk;

   ArrayResize(SMC_g_ev, 0); ArrayResize(SMC_g_z, 0);  ArrayResize(SMC_g_lq, 0); ArrayResize(SMC_g_lb, 0);
   ArrayResize(SMC_g_zz, 0); ArrayResize(SMC_g_pt, 0); ArrayResize(SMC_g_smt, 0);
   ArrayResize(SMC_g_cd, 0); ArrayResize(SMC_g_tr, 0);
   SMC_ResetState(SMC_g_sw); SMC_ResetState(SMC_g_in);
   SMC_g_lastSweepBull = -100000; SMC_g_lastSweepBear = -100000;
   ArrayInitialize(SMC_BuyBuf, EMPTY_VALUE);
   ArrayInitialize(SMC_SellBuf, EMPTY_VALUE);
   ArrayInitialize(SMC_TrendBuf, 0.0);

   ArrayResize(SMC_g_inTr, SMC_g_total); ArrayResize(SMC_g_htfB, SMC_g_total); ArrayResize(SMC_g_pdz, SMC_g_total);
   ArrayResize(SMC_g_amdB, SMC_g_total); ArrayResize(SMC_g_patB, SMC_g_total); ArrayResize(SMC_g_mdlB, SMC_g_total);
   ArrayInitialize(SMC_g_inTr, 0); ArrayInitialize(SMC_g_htfB, 0); ArrayInitialize(SMC_g_pdz, 0);
   ArrayInitialize(SMC_g_amdB, 0); ArrayInitialize(SMC_g_patB, 0); ArrayInitialize(SMC_g_mdlB, 0);

   for(int b = start; b <= last; b++)
   {
      SMC_UpdateEvents(b);
      SMC_UpdateZones(b);
      SMC_UpdateLiq(b);
      SMC_UpdatePatterns(b);
      SMC_UpdateTrades(b);
      SMC_ProcessStructure(SMC_g_in, b, SMC_InpInternalLen, true);
      SMC_ProcessStructure(SMC_g_sw, b, SMC_InpSwingLen, false);
      SMC_UpdateZZ(b);
      SMC_DetectFVG(b);
      SMC_UpdateCands(b);
      SMC_TrendBuf[b] = SMC_g_sw.trend;
      SMC_g_inTr[b] = SMC_g_in.trend;
      SMC_g_htfB[b] = SMC_HTFAt(0, SMC_g_t[b]);
      double rr = SMC_g_sw.trailTop - SMC_g_sw.trailBot;
      if(SMC_g_sw.hasH && SMC_g_sw.hasL && rr > 0)
      {
         double q = (SMC_g_c[b] - SMC_g_sw.trailBot) / rr;
         SMC_g_pdz[b] = (q < 0.45) ? 1 : (q > 0.55 ? -1 : 0);      // discount = bullish bias, premium = bearish
      }
   }
   SMC_ComputeAMD();
   SMC_RecordSeries();
   SMC_ComputeStats();
}

void SMC_DoAlerts()
{
   int lc = SMC_g_total - 2;
   string pre = _Symbol + " " + SMC_TFName((ENUM_TIMEFRAMES)_Period) + " SMC: ";
   int n = ArraySize(SMC_g_ev);
   for(int i = 0; i < n; i++)
   {
      if(SMC_g_ev[i].internal) continue;
      if(SMC_g_ev[i].brk == lc && SMC_g_ev[i].kind <= 1 && SMC_InpAlertStruct)
         SMC_Notify(pre + (SMC_g_ev[i].dir == 1 ? "Bullish " : "Bearish ") + (SMC_g_ev[i].kind == 1 ? "CHoCH" : "BOS") + " @ " + SMC_Px(SMC_g_ev[i].level));
      if(SMC_g_ev[i].brk == lc && SMC_g_ev[i].kind == 2 && SMC_InpAlertSweep)
         SMC_Notify(pre + (SMC_g_ev[i].dir == 1 ? "Sell-side" : "Buy-side") + " liquidity sweep @ " + SMC_Px(SMC_g_ev[i].level));
      if(SMC_g_ev[i].kind <= 1 && SMC_g_ev[i].result == -1 && SMC_g_ev[i].rbar == lc && SMC_InpAlertStruct)
         SMC_Notify(pre + "FAILED " + (SMC_g_ev[i].kind == 1 ? "CHoCH" : "BOS") + " (trap) @ " + SMC_Px(SMC_g_ev[i].level));
   }
   n = ArraySize(SMC_g_pt);
   for(int i = 0; i < n; i++)
      if(SMC_g_pt[i].cbar == lc && SMC_InpAlertPattern)
         SMC_Notify(pre + SMC_g_patName[SMC_g_pt[i].kind] + " confirmed. Entry " + SMC_Px(SMC_g_pt[i].entry) + " SL " + SMC_Px(SMC_g_pt[i].sl) + " TP " + SMC_Px(SMC_g_pt[i].tp));
   n = ArraySize(SMC_g_tr);
   for(int i = 0; i < n; i++)
   {
      if(!SMC_InpAlertModel) break;
      string side = (SMC_g_tr[i].dir == 1) ? "BUY " : "SELL ";
      if(SMC_g_tr[i].setup == lc)
         SMC_Notify(pre + "ICT Model 1 " + side + SMC_Grade(SMC_g_tr[i].grade) + " setup - limit " + SMC_Px(SMC_g_tr[i].entry) + " SL " + SMC_Px(SMC_g_tr[i].sl) + " TP " + SMC_Px(SMC_g_tr[i].tp));
      if(SMC_g_tr[i].fill == lc)
         SMC_Notify(pre + "ICT Model 1 " + side + "FILLED @ " + SMC_Px(SMC_g_tr[i].entry));
   }
}

//==================================================================
// HANDLERS
//==================================================================
int SMC_OnInit()
{
   ObjectsDeleteAll(0, SMC_PFX);                 // old panel pieces saved inside a template or profile
   if(SMC_InpSwingLen < 2 || SMC_InpInternalLen < 1 || SMC_InpInternalLen >= SMC_InpSwingLen)
   {
      Print("SMC Pro: internal length must be >= 1 and smaller than swing length");
      return(INIT_PARAMETERS_INCORRECT);
   }
   SetIndexBuffer(SMC_BUF0 + 0, SMC_BuyBuf,   INDICATOR_DATA);
   SetIndexBuffer(SMC_BUF0 + 1, SMC_SellBuf,  INDICATOR_DATA);
   SetIndexBuffer(SMC_BUF0 + 2, SMC_TrendBuf, INDICATOR_DATA);
   PlotIndexSetInteger(SMC_BUF0 + 0, PLOT_ARROW, 233);
   PlotIndexSetInteger(SMC_BUF0 + 1, PLOT_ARROW, 234);
   PlotIndexSetDouble(SMC_BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(SMC_BUF0 + 1, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   SMC_SYM_UP  = ShortToString(0x25B2);
   SMC_SYM_DN  = ShortToString(0x25BC);
   SMC_SYM_OK  = ShortToString(0x221A);
   SMC_SYM_X   = ShortToString(0x00D7);
   SMC_SYM_DOT = ShortToString(0x25CF);

   SMC_g_cmpOn = (StringLen(SMC_InpSMTSymbol) > 0);
   if(SMC_g_cmpOn) SymbolSelect(SMC_InpSMTSymbol, true);

   SMC_LoadStates();
   SMC_DrawButtons();
   IndicatorSetString(INDICATOR_SHORTNAME, "SMC ICT Structure Pro v3");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   SMC_g_lastBarTime = 0;
   return(INIT_SUCCEEDED);
}

void SMC_OnDeinit(const int reason)
{
   if(SMC_g_cvOk) SMC_g_cv.Destroy();
   ObjectsDeleteAll(0, SMC_PFX);
   ChartRedraw();
}

void SMC_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && SMC_g_total > 10)
   {
      SMC_Render();
      SMC_DrawButtons();
      SMC_DrawDashboard(SMC_g_c[SMC_g_total - 1]);
      ChartRedraw();
      return;
   }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = SMC_PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i >= 0 && i < SMC_NF) SMC_g_on[i] = !SMC_g_on[i];
   else if(i == SMC_B_ALLON)  { for(int k = 0; k < SMC_NF; k++) if(SMC_InScope(k)) SMC_g_on[k] = true; }
   else if(i == SMC_B_ALLOFF) { for(int k = 0; k < SMC_NF; k++) if(SMC_InScope(k) && k != SMC_F_DASH) SMC_g_on[k] = false; }
   else if(i == SMC_B_PAGE)   { SMC_g_page = (SMC_g_page + 1) % 4; }
   SMC_SaveStates();
   SMC_DrawButtons();
   if(SMC_g_total > 10)
   {
      SMC_DrawAll();
      SMC_DrawDashboard(SMC_g_c[SMC_g_total - 1]);
   }
   ChartRedraw();
}

int SMC_OnCalculate(const int rates_total,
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
   if(rates_total < SMC_InpSwingLen * 2 + 40) return(0);
   bool newBar = (time[rates_total - 1] != SMC_g_lastBarTime) || prev_calculated == 0;
   bool retry  = (SMC_g_needRebuild && SMC_g_retries < 30);
   if(newBar || retry)
   {
      bool first = (SMC_g_lastBarTime == 0) || prev_calculated == 0;
      if(retry && !newBar) SMC_g_retries++; else SMC_g_retries = 0;
      SMC_g_lastBarTime = time[rates_total - 1];
      SMC_g_total = rates_total;
      ArrayCopy(SMC_g_o, open);
      ArrayCopy(SMC_g_h, high);
      ArrayCopy(SMC_g_l, low);
      ArrayCopy(SMC_g_c, close);
      ArrayCopy(SMC_g_t, time);
      SMC_Compute();
      SMC_DrawAll();
      if(!first && newBar) SMC_DoAlerts();
   }
   else if(SMC_g_total == rates_total)
   {
      SMC_g_c[rates_total - 1] = close[rates_total - 1];
      SMC_g_h[rates_total - 1] = high[rates_total - 1];
      SMC_g_l[rates_total - 1] = low[rates_total - 1];
   }
   if(GetTickCount64() - SMC_g_lastRender > 300) SMC_Render();
   SMC_DrawButtons();
   SMC_DrawDashboard(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// ENGINE OF  (generated from Indicators/OrderFlow_Liquidity_Map.mq5)
//==================================================================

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


//==================================================================
// INPUTS
//==================================================================
input group "[OF] === Grid / Window ==="
input int    OF_InpBars          = 1000;  // Bars analysed
input double OF_InpBinATR        = 0.12;  // Price bin size x ATR (0 = use InpBinPoints)
input int    OF_InpBinPoints     = 0;     // Fixed bin size in points (if InpBinATR = 0)
input int    OF_InpMaxBins       = 220;   // Max price rows

input group "[OF] === Volume Profile ==="
input bool   OF_InpUseM1         = true;  // Build profile from M1 bars (more precise)
input int    OF_InpVAPercent     = 70;    // Value area %

input group "[OF] === Liquidity Estimator ==="
input int    OF_InpPivotFast     = 5;     // Fast swing pivot length
input int    OF_InpPivotSlow     = 20;    // Slow swing pivot length
input double OF_InpEqTolATR      = 0.10;  // Equal highs/lows tolerance x ATR
input double OF_InpStopOffATR    = 0.10;  // Stops sit this far beyond a level x ATR
input int    OF_InpDecayBars     = 200;   // Age decay (bars)
input double OF_InpSweepKeep     = 0.10;  // Liquidity kept after a level is swept
input bool   OF_InpEntryModel    = true;  // Entry-based stop / target model
input double OF_InpRoundMinor    = 0;     // Minor round number step (0 = auto)
input double OF_InpRoundMajor    = 0;     // Major round number step (0 = auto)

input group "[OF] === Real Data ==="
input bool   OF_InpUseOanda      = true;  // Read OANDA order book file (from feeder EA)
input string OF_InpOandaInst     = "";    // OANDA instrument (empty = auto, e.g. XAU_USD)
input int    OF_InpStaleMin      = 45;    // Mark OANDA data stale after N minutes
input bool   OF_InpUseDOM        = true;  // Use broker Depth of Market if available
input string OF_InpMyfxSymbol    = "";    // Myfxbook symbol (empty = auto, e.g. XAUUSD)
input int    OF_InpTickHours     = 24;    // Buy/sell flow from real ticks: hours (0 = off)
input string OF_InpOptionLevels  = "";    // FX option expiries today "price:size,..." e.g. 1.0900:1.2B,1.0950:800M

input group "[OF] === Display ==="
input int    OF_InpHistBars      = 14;    // Histogram max length (bars)
input int    OF_InpTopLevels     = 5;     // Hidden orders labelled per side
input double OF_InpMinShow       = 0.06;  // Hide rows weaker than this fraction of max
input int    OF_InpBtnX          = 10;    // Buttons X
input int    OF_InpBtnY          = 20;    // Buttons Y
input int    OF_InpFontSize      = 8;     // Panel font size
input bool   OF_InpPanelRight    = true;  // Panel on the right side of the chart
input int    OF_InpPanelY        = 20;    // Panel Y (when on the right)
input int    OF_InpPanelW        = 300;   // Panel + buttons width (right side)
input int    OF_InpBtnCols       = 3;     // Button columns above the panel (right side)

input group "[OF] === Colors ==="
input color  OF_InpBuyColor      = C'38,166,154';  // Buyers
input color  OF_InpSellColor     = C'239,83,80';   // Sellers
input color  OF_InpProfColor     = C'90,100,120';  // Volume profile
input color  OF_InpPOCColor      = clrGold;        // POC

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define OF_PFX   "OFLOW_"
#define OF_NBTN  8
#define OF_T_PROF 0
#define OF_T_MAP  1
#define OF_T_OANDA 2
#define OF_T_DOM  3
#define OF_T_LVL  4
#define OF_T_HEAT 5
#define OF_T_OPT  6
#define OF_T_DASH 7
string OF_g_btnTxt[OF_NBTN] = {"VOL PROFILE","PENDING EST","PENDING REAL","BROKER DOM","HIDDEN ORDERS","LIQ HEATMAP","OPTION LVLS","OF PANEL"};
int    OF_g_grp[OF_NBTN]    = {4, 5, 5, 5, 5, 5, 4, -1};
string OF_g_btnTip[OF_NBTN] = {
 "Volume profile of the window: POC (most traded price), value area high/low (70% of volume).",
 "Estimated pending orders at every price: SELL (left of the line) and BUY (right). Built from stops beyond swings, round numbers and where traders entered.",
 "REAL pending orders of OANDA clients (% per price). Needs the OANDA_OrderBook_Feeder EA.",
 "Broker Depth of Market, only if your broker streams it for this symbol.",
 "Hidden orders: the biggest resting clusters with price, type, score, x-average, % share, reason and OANDA %.",
 "Liquidity heatmap: where stop pools were resting over time and when they were taken (STOP RUN).",
 "FX option expiries (enter them in the inputs): large strikes act as magnets until 10:00 New York.",
 "Show / hide this method's panel."};     // suite methods: 4 ORDER FLOW, 5 PENDING ORDERS, -1 common

bool   OF_g_on[OF_NBTN];

// reason bits
#define OF_R_SWING 1
#define OF_R_EQ    2
#define OF_R_PERIOD 4
#define OF_R_ROUND 8
#define OF_R_STOPS 16
#define OF_R_PROF  32

double OF_BufBuyWall[], OF_BufSellWall[], OF_BufImb[], OF_BufCD[];

double   OF_g_o[], OF_g_h[], OF_g_l[], OF_g_c[];
long     OF_g_v[];
datetime OF_g_t[];
int      OF_g_total = 0, OF_g_start = 0;
datetime OF_g_lastBar = 0;
double   OF_g_atr = 0;

int      OF_g_nb = 0;
double   OF_g_lo = 0, OF_g_bin = 0;
double   OF_g_vol[], OF_g_bv[], OF_g_sv[];          // profile: total, buy, sell
double   OF_g_buy[], OF_g_sell[];                // estimated resting liquidity
int      OF_g_rb[], OF_g_rs[];                   // reason bits
int      OF_g_poc = -1, OF_g_vah = -1, OF_g_val = -1;
double   OF_g_deltaWin = 0, OF_g_buyVolWin = 0, OF_g_sellVolWin = 0;

// OANDA
bool     OF_g_oaOk = false;
datetime OF_g_oaTime = 0;
double   OF_g_oaRef = 0, OF_g_oaWidth = 0, OF_g_oaShift = 0;
double   OF_g_oaP[], OF_g_oaL[], OF_g_oaS[];
// DOM
bool     OF_g_domSub = false, OF_g_domHas = false;
double   OF_g_domP[], OF_g_domV[];
int      OF_g_domT[];
ulong    OF_g_domLastDraw = 0;

// liquidity heatmap (history of resting stop pools)
double   OF_g_lvP[], OF_g_lvW[];
int      OF_g_lvB[], OF_g_lvE[], OF_g_lvSide[], OF_g_lvK[];
bool     OF_g_lvRun[];
// tick flow
double   OF_g_tkBuy = 0, OF_g_tkSell = 0, OF_g_tkBuy1 = 0, OF_g_tkSell1 = 0;
int      OF_g_tkN = 0;
bool     OF_g_tkReal = false;
// Myfxbook (from SmartMoney_Data_Feeder)
bool     OF_g_mfOk = false;
double   OF_g_mfLong = 0, OF_g_mfShort = 0, OF_g_mfAvgL = 0, OF_g_mfAvgS = 0, OF_g_mfPosL = 0, OF_g_mfPosS = 0, OF_g_mfVolL = 0, OF_g_mfVolS = 0;

string   OF_g_dk[]; string OF_g_dv[]; color OF_g_dc[]; int OF_g_dn = 0, OF_g_prevRows = 0;
int      OF_g_obj = 0;

//==================================================================
// HELPERS
//==================================================================
int    OF_IMax(int a, int b) { return a > b ? a : b; }
int    OF_IMin(int a, int b) { return a < b ? a : b; }
string OF_Px(double p)       { return DoubleToString(p, _Digits); }
datetime OF_FT(int bars)     { return OF_g_t[OF_g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string OF_NewName()          { OF_g_obj++; return OF_PFX + "o" + IntegerToString(OF_g_obj); }
double OF_BinPrice(int b)    { return OF_g_lo + (b + 0.5) * OF_g_bin; }
int    OF_BinOf(double p)    { int b = (int)MathFloor((p - OF_g_lo) / OF_g_bin); return (b < 0 || b >= OF_g_nb) ? -1 : b; }

bool OF_On(int t)
{
   if(!OF_g_on[t]) return false;
   return OF_g_grp[t] < 0 || Hub_Visible(OF_g_grp[t]);
}

bool OF_BtnShown(int i)
{
   int a = Hub_Active();
   if(a < 0) return true;
   if(a != 4 && a != 5) return false;
   return OF_g_grp[i] < 0 || OF_g_grp[i] == a;
}

int OF_BtnCount() { int c = 0; for(int i = 0; i < OF_NBTN; i++) if(OF_BtnShown(i)) c++; return c; }

//==================================================================
// CANVAS RENDERER - real alpha transparency for filled zones.
// (MT5 filled rectangles invert colours where they overlap; a
//  transparent bitmap behind the candles avoids that completely.)
//==================================================================
struct OF_SRect { datetime t1; double p1; datetime t2; double p2; color c; uchar a; };
CCanvas  OF_g_cv;
bool     OF_g_cvOk = false;
OF_SRect    OF_g_rl[];
int      OF_g_rn = 0;
ulong    OF_g_lastRender = 0;

void OF_Fill(datetime t1, double p1, datetime t2, double p2, color c, double alpha)
{
   if(OF_g_rn >= ArraySize(OF_g_rl)) ArrayResize(OF_g_rl, OF_g_rn + 256);
   OF_g_rl[OF_g_rn].t1 = t1; OF_g_rl[OF_g_rn].p1 = p1; OF_g_rl[OF_g_rn].t2 = t2; OF_g_rl[OF_g_rn].p2 = p2;
   OF_g_rl[OF_g_rn].c = c;
   OF_g_rl[OF_g_rn].a = (uchar)MathMax(0, MathMin(255, (int)MathRound(alpha * 255.0)));
   OF_g_rn++;
}

int OF_TimeToX(datetime t)
{
   int x = -100000, y = 0;
   if(OF_g_total > 0 && t > OF_g_t[OF_g_total - 1])
   {
      ChartTimePriceToXY(0, 0, OF_g_t[OF_g_total - 1], 0, x, y);
      int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
      return x + (int)((t - OF_g_t[OF_g_total - 1]) / PeriodSeconds()) * bw;
   }
   ChartTimePriceToXY(0, 0, t, 0, x, y);
   return x;
}

int OF_PriceToY(double p)
{
   int x = 0, y = 0;
   ChartTimePriceToXY(0, 0, OF_g_t[OF_g_total - 1], p, x, y);
   return y;
}

void OF_Render()
{
   if(OF_g_total < 2) return;
   int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(w < 10 || h < 10) return;
   string nm = OF_PFX + "CV";
   if(!OF_g_cvOk || OF_g_cv.Width() != w || OF_g_cv.Height() != h || ObjectFind(0, nm) < 0)
   {
      if(OF_g_cvOk) OF_g_cv.Destroy();
      OF_g_cvOk = OF_g_cv.CreateBitmapLabel(0, 0, nm, 0, 0, w, h, COLOR_FORMAT_ARGB_NORMALIZE);
      if(!OF_g_cvOk) return;
      ObjectSetInteger(0, nm, OBJPROP_BACK, true);
      ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, nm, OBJPROP_HIDDEN, true);
   }
   OF_g_cv.Erase(0);
   for(int i = 0; i < OF_g_rn; i++)
   {
      int x1 = OF_TimeToX(OF_g_rl[i].t1), x2 = OF_TimeToX(OF_g_rl[i].t2);
      int y1 = OF_PriceToY(OF_g_rl[i].p1), y2 = OF_PriceToY(OF_g_rl[i].p2);
      if(x1 > x2) { int tmp = x1; x1 = x2; x2 = tmp; }
      if(y1 > y2) { int tmp = y1; y1 = y2; y2 = tmp; }
      if(x2 < 0 || x1 >= w || y2 < 0 || y1 >= h) continue;
      if(x1 < 0) x1 = 0;
      if(y1 < 0) y1 = 0;
      if(x2 >= w) x2 = w - 1;
      if(y2 >= h) y2 = h - 1;
      if(y2 == y1 && y2 < h - 1) y2++;
      OF_g_cv.FillRectangle(x1, y1, x2, y2, ColorToARGB(OF_g_rl[i].c, OF_g_rl[i].a));
   }
   OF_RenderCols(w, h);
   OF_g_cv.Update(true);
   OF_g_lastRender = GetTickCount64();
}

color OF_Blend(color c, double a)
{
   int bg = (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int ci = (int)c;
   int r  = (int)((bg & 0xFF)         + (((ci & 0xFF)         - (bg & 0xFF))         * a));
   int g  = (int)(((bg >> 8) & 0xFF)  + ((((ci >> 8) & 0xFF)  - ((bg >> 8) & 0xFF))  * a));
   int b  = (int)(((bg >> 16) & 0xFF) + ((((ci >> 16) & 0xFF) - ((bg >> 16) & 0xFF)) * a));
   return (color)(r | (g << 8) | (b << 16));
}

void OF_Box(datetime t1, double p1, datetime t2, double p2, color c, double a = 0.8)
{
   OF_Fill(t1, p1, t2, p2, c, a);
}

void OF_HL(datetime t1, datetime t2, double p, color c, ENUM_LINE_STYLE st, int w)
{
   string n = OF_NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void OF_Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = OF_NewName();
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, p)) return;
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

string OF_OandaInst()
{
   if(StringLen(OF_InpOandaInst) > 0) return OF_InpOandaInst;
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
void OF_AddAt(double &arr[], int &rsn[], double price, double w, int bit)
{
   int b = OF_BinOf(price);
   if(b < 0 || w <= 0) return;
   arr[b] += w * 0.5;
   rsn[b] |= bit;
   if(b > 0)        arr[b - 1] += w * 0.25;
   if(b < OF_g_nb - 1) arr[b + 1] += w * 0.25;
}

bool OF_Pivot(int p, int len, bool high)
{
   if(p - len < 0 || p + len >= OF_g_total - 1) return false;
   for(int k = 1; k <= len; k++)
   {
      if(high) { if(OF_g_h[p - k] >= OF_g_h[p] || OF_g_h[p + k] > OF_g_h[p]) return false; }
      else     { if(OF_g_l[p - k] <= OF_g_l[p] || OF_g_l[p + k] < OF_g_l[p]) return false; }
   }
   return true;
}

void OF_Normalize(double &arr[])
{
   double mx = 0;
   for(int i = 0; i < OF_g_nb; i++) mx = MathMax(mx, arr[i]);
   if(mx <= 0) return;
   for(int i = 0; i < OF_g_nb; i++) arr[i] /= mx;
}

void OF_Compute()
{
   int last = OF_g_total - 1;
   OF_g_start = OF_IMax(OF_InpPivotSlow * 2 + 2, OF_g_total - OF_IMax(1, OF_InpBars));
   double decayN = (double)OF_IMax(1, OF_InpDecayBars);
   // ATR(14) on window
   double atr = 0; int cnt = 0;
   for(int i = OF_IMax(1, last - 100); i <= last; i++)
   {
      double tr = MathMax(OF_g_h[i] - OF_g_l[i], MathMax(MathAbs(OF_g_h[i] - OF_g_c[i - 1]), MathAbs(OF_g_l[i] - OF_g_c[i - 1])));
      atr = (cnt == 0) ? tr : (atr * 13.0 + tr) / 14.0; cnt++;
   }
   OF_g_atr = MathMax(atr, _Point * 10);

   // grid
   double hi = -DBL_MAX, lo = DBL_MAX;
   for(int i = OF_g_start; i <= last; i++) { hi = MathMax(hi, OF_g_h[i]); lo = MathMin(lo, OF_g_l[i]); }
   hi += 2 * OF_g_atr; lo -= 2 * OF_g_atr;
   OF_g_bin = (OF_InpBinATR > 0) ? OF_InpBinATR * OF_g_atr : MathMax(1, OF_InpBinPoints) * _Point;
   int maxBins = OF_IMax(1, OF_InpMaxBins);
   if((hi - lo) / OF_g_bin > maxBins) OF_g_bin = (hi - lo) / maxBins;
   OF_g_lo = lo;
   OF_g_nb = (int)MathCeil((hi - lo) / OF_g_bin);
   ArrayResize(OF_g_vol, OF_g_nb); ArrayResize(OF_g_bv, OF_g_nb); ArrayResize(OF_g_sv, OF_g_nb);
   ArrayResize(OF_g_buy, OF_g_nb); ArrayResize(OF_g_sell, OF_g_nb); ArrayResize(OF_g_rb, OF_g_nb); ArrayResize(OF_g_rs, OF_g_nb);
   ArrayInitialize(OF_g_vol, 0); ArrayInitialize(OF_g_bv, 0); ArrayInitialize(OF_g_sv, 0);
   ArrayInitialize(OF_g_buy, 0); ArrayInitialize(OF_g_sell, 0); ArrayInitialize(OF_g_rb, 0); ArrayInitialize(OF_g_rs, 0);

   // ---------- 1. volume profile (+ estimated buy/sell split) ----------
   bool done = false;
   if(OF_InpUseM1 && PeriodSeconds() > 60)
   {
      MqlRates r[];
      int n = CopyRates(_Symbol, PERIOD_M1, OF_g_t[OF_g_start], OF_g_t[last] + PeriodSeconds(), r);
      if(n > 50 && n < 200000)
      {
         for(int i = 0; i < n; i++) OF_ProfileBar(r[i].high, r[i].low, r[i].open, r[i].close, (double)r[i].tick_volume);
         done = true;
      }
   }
   if(!done) for(int i = OF_g_start; i <= last; i++) OF_ProfileBar(OF_g_h[i], OF_g_l[i], OF_g_o[i], OF_g_c[i], (double)OF_g_v[i]);
   OF_g_buyVolWin = 0; OF_g_sellVolWin = 0;
   for(int i = 0; i < OF_g_nb; i++) { OF_g_buyVolWin += OF_g_bv[i]; OF_g_sellVolWin += OF_g_sv[i]; }
   OF_g_deltaWin = OF_g_buyVolWin - OF_g_sellVolWin;
   OF_ComputeValueArea();

   // ---------- 2. structural liquidity (stops beyond swings) ----------
   ArrayResize(OF_g_lvP, 0); ArrayResize(OF_g_lvW, 0); ArrayResize(OF_g_lvB, 0);
   ArrayResize(OF_g_lvE, 0); ArrayResize(OF_g_lvSide, 0); ArrayResize(OF_g_lvRun, 0); ArrayResize(OF_g_lvK, 0);
   double sufMaxH[], sufMinL[];
   ArrayResize(sufMaxH, OF_g_total + 1); ArrayResize(sufMinL, OF_g_total + 1);
   sufMaxH[OF_g_total] = -DBL_MAX; sufMinL[OF_g_total] = DBL_MAX;
   for(int i = OF_g_total - 1; i >= 0; i--) { sufMaxH[i] = MathMax(sufMaxH[i + 1], OF_g_h[i]); sufMinL[i] = MathMin(sufMinL[i + 1], OF_g_l[i]); }

   double avgV = 0;
   for(int i = OF_g_start; i <= last; i++) avgV += (double)OF_g_v[i];
   avgV = MathMax(1.0, avgV / (last - OF_g_start + 1));

   double stB[], stS[];
   ArrayResize(stB, OF_g_nb); ArrayResize(stS, OF_g_nb);
   ArrayInitialize(stB, 0); ArrayInitialize(stS, 0);
   double off = OF_InpStopOffATR * OF_g_atr;
   for(int pass = 0; pass < 2; pass++)
   {
      int len = OF_IMax(1, (pass == 0) ? OF_InpPivotFast : OF_InpPivotSlow);
      double wp = (pass == 0) ? 1.0 : 2.0;
      for(int p = OF_g_start; p <= last - len; p++)
      {
         double decay = MathExp(-(double)(last - p) / decayN);
         double vf = MathMax(0.5, MathMin(3.0, (double)OF_g_v[p] / avgV));
         if(OF_Pivot(p, len, true))
         {
            double lvl = OF_g_h[p];
            bool swept = sufMaxH[p + 1] > lvl + off;
            int touches = 1;
            for(int q = OF_IMax(OF_g_start, p - 150); q < p; q++) if(MathAbs(OF_g_h[q] - lvl) <= OF_InpEqTolATR * OF_g_atr && OF_Pivot(q, OF_InpPivotFast, true)) touches++;
            double w = wp * MathSqrt(touches) * vf * decay * (swept ? OF_InpSweepKeep : 1.0);
            OF_AddAt(stB, OF_g_rb, lvl + off, w, touches > 1 ? (OF_R_SWING | OF_R_EQ) : OF_R_SWING);   // buy stops above high
            OF_AddAt(stS, OF_g_rs, lvl, 0.4 * w, OF_R_SWING);                                       // sell limits at high
            OF_AddLevel(p, lvl, wp * MathSqrt(touches) * vf, 1, off, len);
         }
         if(OF_Pivot(p, len, false))
         {
            double lvl = OF_g_l[p];
            bool swept = sufMinL[p + 1] < lvl - off;
            int touches = 1;
            for(int q = OF_IMax(OF_g_start, p - 150); q < p; q++) if(MathAbs(OF_g_l[q] - lvl) <= OF_InpEqTolATR * OF_g_atr && OF_Pivot(q, OF_InpPivotFast, false)) touches++;
            double w = wp * MathSqrt(touches) * vf * decay * (swept ? OF_InpSweepKeep : 1.0);
            OF_AddAt(stS, OF_g_rs, lvl - off, w, touches > 1 ? (OF_R_SWING | OF_R_EQ) : OF_R_SWING);  // sell stops below low
            OF_AddAt(stB, OF_g_rb, lvl, 0.4 * w, OF_R_SWING);                                      // buy limits at low
            OF_AddLevel(p, lvl, wp * MathSqrt(touches) * vf, -1, off, len);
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
      OF_AddAt(stB, OF_g_rb, h + off, pw[k] * (ch > h + off ? OF_InpSweepKeep : 1.0), OF_R_PERIOD);
      OF_AddAt(stS, OF_g_rs, l - off, pw[k] * (cl < l - off ? OF_InpSweepKeep : 1.0), OF_R_PERIOD);
   }

   // ---------- 3. round numbers (limits at, stops beyond) ----------
   double rnd[], rnS[];
   ArrayResize(rnd, OF_g_nb); ArrayResize(rnS, OF_g_nb);
   ArrayInitialize(rnd, 0); ArrayInitialize(rnS, 0);
   double px = OF_g_c[last];
   double minor = OF_InpRoundMinor, major = OF_InpRoundMajor;
   if(minor <= 0)
   {
      minor = MathPow(10, MathFloor(MathLog10(OF_g_atr * 4)));
      major = minor * 5;
   }
   else if(major <= 0) major = minor * 5;
   double first = MathCeil(OF_g_lo / minor) * minor;
   for(double lv = first; lv < OF_g_lo + OF_g_nb * OF_g_bin; lv += minor)
   {
      bool isMajor = MathAbs(MathMod(lv + major * 0.001, major)) < minor * 0.01;
      double w = isMajor ? 2.0 : 0.8;
      double so = 0.05 * OF_g_atr;
      if(lv > px)
      {
         OF_AddAt(rnS, OF_g_rs, lv, w, OF_R_ROUND);           // sell limits / long TPs at the level
         OF_AddAt(rnd, OF_g_rb, lv + so, 0.7 * w, OF_R_ROUND); // buy stops just above
      }
      else
      {
         OF_AddAt(rnd, OF_g_rb, lv, w, OF_R_ROUND);           // buy limits / short TPs
         OF_AddAt(rnS, OF_g_rs, lv - so, 0.7 * w, OF_R_ROUND);// sell stops just below
      }
   }

   // ---------- 4. entry-based stop / target model ----------
   double enB[], enS[];
   ArrayResize(enB, OF_g_nb); ArrayResize(enS, OF_g_nb);
   ArrayInitialize(enB, 0); ArrayInitialize(enS, 0);
   if(OF_InpEntryModel)
   {
      double kk[4] = {0.5, 1.0, 1.5, 2.0};
      double ss[4] = {0.15, 0.35, 0.30, 0.20};
      for(int i = OF_g_start; i < last; i++)
      {
         double rng = OF_g_h[i] - OF_g_l[i];
         double clv = (rng > 0) ? (OF_g_c[i] - OF_g_l[i]) / rng : 0.5;
         double v = (double)OF_g_v[i] * MathExp(-(double)(last - i) / decayN);
         double bvol = v * clv, svol = v * (1 - clv);
         double p = (OF_g_h[i] + OF_g_l[i] + OF_g_c[i]) / 3.0;
         for(int k = 0; k < 4; k++)
         {
            double ls = p - kk[k] * OF_g_atr;   // long stop = sell order
            double sh = p + kk[k] * OF_g_atr;   // short stop = buy order
            if(sufMinL[i + 1] > ls) OF_AddAt(enS, OF_g_rs, ls, bvol * ss[k], OF_R_STOPS);
            if(sufMaxH[i + 1] < sh) OF_AddAt(enB, OF_g_rb, sh, svol * ss[k], OF_R_STOPS);
            double ltp = p + 2 * kk[k] * OF_g_atr, stp = p - 2 * kk[k] * OF_g_atr;   // 1:2 targets
            if(sufMaxH[i + 1] < ltp) OF_AddAt(enS, OF_g_rs, ltp, 0.5 * bvol * ss[k], OF_R_STOPS);
            if(sufMinL[i + 1] > stp) OF_AddAt(enB, OF_g_rb, stp, 0.5 * svol * ss[k], OF_R_STOPS);
         }
      }
   }

   // ---------- 5. profile-based limit interest ----------
   double pf[];
   ArrayResize(pf, OF_g_nb);
   ArrayCopy(pf, OF_g_vol);
   OF_Normalize(pf);

   // ---------- combine ----------
   OF_Normalize(stB); OF_Normalize(stS); OF_Normalize(rnd); OF_Normalize(rnS); OF_Normalize(enB); OF_Normalize(enS);
   for(int i = 0; i < OF_g_nb; i++)
   {
      double p = OF_BinPrice(i);
      OF_g_buy[i]  = 0.40 * stB[i] + 0.20 * rnd[i] + 0.30 * enB[i];
      OF_g_sell[i] = 0.40 * stS[i] + 0.20 * rnS[i] + 0.30 * enS[i];
      if(p < px) { OF_g_buy[i]  += 0.10 * pf[i]; if(pf[i] > 0.6) OF_g_rb[i] |= OF_R_PROF; }
      else       { OF_g_sell[i] += 0.10 * pf[i]; if(pf[i] > 0.6) OF_g_rs[i] |= OF_R_PROF; }
   }

   OF_ComputeTicks();
   OF_LoadMyfx();

   // ---------- buffers ----------
   ArrayInitialize(OF_BufCD, EMPTY_VALUE);
   double cd = 0;
   for(int i = OF_g_start; i <= last; i++)
   {
      double rng = OF_g_h[i] - OF_g_l[i];
      double clv = (rng > 0) ? (OF_g_c[i] - OF_g_l[i]) / rng : 0.5;
      cd += (double)OF_g_v[i] * (2 * clv - 1);
      OF_BufCD[i] = cd;
   }
   int bw = OF_StrongestNear(true, px), sw = OF_StrongestNear(false, px);
   OF_BufBuyWall[last]  = (bw >= 0) ? OF_BinPrice(bw) : EMPTY_VALUE;
   OF_BufSellWall[last] = (sw >= 0) ? OF_BinPrice(sw) : EMPTY_VALUE;
   OF_BufImb[last] = OF_Imbalance(px, 2.0);
}

// one resting stop pool: from its pivot until the bar that swept it
void OF_AddLevel(int p, double lvl, double w, int side, double off, int len)
{
   int e = -1;
   bool run = false;
   for(int j = p + 1; j < OF_g_total; j++)
   {
      if(side == 1 && OF_g_h[j] > lvl + off)  { e = j; run = (OF_g_c[j] < lvl); break; }
      if(side == -1 && OF_g_l[j] < lvl - off) { e = j; run = (OF_g_c[j] > lvl); break; }
   }
   int n = ArraySize(OF_g_lvP);
   ArrayResize(OF_g_lvP, n + 1); ArrayResize(OF_g_lvW, n + 1); ArrayResize(OF_g_lvB, n + 1);
   ArrayResize(OF_g_lvE, n + 1); ArrayResize(OF_g_lvSide, n + 1); ArrayResize(OF_g_lvRun, n + 1);
   OF_g_lvP[n] = (side == 1) ? lvl + off : lvl - off;
   ArrayResize(OF_g_lvK, n + 1);
   OF_g_lvW[n] = w; OF_g_lvB[n] = p; OF_g_lvE[n] = e; OF_g_lvSide[n] = side; OF_g_lvRun[n] = run;
   OF_g_lvK[n] = p + len;     // the pool is known only once the pivot is confirmed
}

// buy / sell flow from real ticks: exchange trade flags if the broker sends them,
// otherwise the tick rule (mid price up = buyer initiated, down = seller initiated)
void OF_ComputeTicks()
{
   OF_g_tkBuy = 0; OF_g_tkSell = 0; OF_g_tkBuy1 = 0; OF_g_tkSell1 = 0; OF_g_tkN = 0; OF_g_tkReal = false;
   if(OF_InpTickHours <= 0) return;
   MqlTick tk[];
   ulong to   = (ulong)TimeCurrent() * 1000;
   ulong from = to - (ulong)OF_InpTickHours * 3600 * 1000;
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
         OF_g_tkReal = true;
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
      if(side == 1) OF_g_tkBuy += w; else OF_g_tkSell += w;
      if((ulong)tk[i].time_msc >= h1) { if(side == 1) OF_g_tkBuy1 += w; else OF_g_tkSell1 += w; }
      OF_g_tkN++;
   }
}

string OF_MyfxName()
{
   if(StringLen(OF_InpMyfxSymbol) > 0) return OF_InpMyfxSymbol;
   string s = OF_OandaInst();
   StringReplace(s, "_", "");
   return s;
}

void OF_LoadMyfx()
{
   OF_g_mfOk = false;
   string fn = "OFLM\\MYFX_" + OF_MyfxName() + ".csv";
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return;
   FileReadNumber(h);
   OF_g_mfLong  = FileReadNumber(h);
   OF_g_mfShort = FileReadNumber(h);
   OF_g_mfAvgL  = FileReadNumber(h);
   OF_g_mfAvgS  = FileReadNumber(h);
   OF_g_mfPosL  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   OF_g_mfPosS  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   OF_g_mfVolL  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   OF_g_mfVolS  = FileIsLineEnding(h) ? 0 : FileReadNumber(h);
   FileClose(h);
   OF_g_mfOk = (OF_g_mfLong + OF_g_mfShort > 0);
}

void OF_ProfileBar(double h, double l, double o, double c, double v)
{
   if(v <= 0) return;
   int b1 = OF_BinOf(l), b2 = OF_BinOf(h);
   if(b1 < 0) b1 = 0;
   if(b2 < 0) b2 = OF_g_nb - 1;
   if(b2 < b1) return;
   double rng = h - l;
   double clv = (rng > 0) ? (c - l) / rng : 0.5;
   double per = v / (b2 - b1 + 1);
   for(int b = b1; b <= b2; b++) { OF_g_vol[b] += per; OF_g_bv[b] += per * clv; OF_g_sv[b] += per * (1 - clv); }
}

void OF_ComputeValueArea()
{
   OF_g_poc = -1;
   double tot = 0, mx = 0;
   for(int i = 0; i < OF_g_nb; i++) { tot += OF_g_vol[i]; if(OF_g_vol[i] > mx) { mx = OF_g_vol[i]; OF_g_poc = i; } }
   if(OF_g_poc < 0) { OF_g_vah = OF_g_val = -1; return; }
   double acc = OF_g_vol[OF_g_poc];
   int up = OF_g_poc, dn = OF_g_poc;
   while(acc < tot * OF_InpVAPercent / 100.0 && (up < OF_g_nb - 1 || dn > 0))
   {
      double vu = (up < OF_g_nb - 1) ? OF_g_vol[up + 1] + (up < OF_g_nb - 2 ? OF_g_vol[up + 2] : 0) : -1;
      double vd = (dn > 0) ? OF_g_vol[dn - 1] + (dn > 1 ? OF_g_vol[dn - 2] : 0) : -1;
      if(vu >= vd) { up = OF_IMin(up + 2, OF_g_nb - 1); acc += vu; }
      else         { dn = OF_IMax(dn - 2, 0);        acc += vd; }
   }
   OF_g_vah = up; OF_g_val = dn;
}

int OF_StrongestNear(bool buyers, double px)
{
   int best = -1; double bv = 0;
   for(int i = 0; i < OF_g_nb; i++)
   {
      double p = OF_BinPrice(i);
      if(MathAbs(p - px) > 5 * OF_g_atr) continue;
      double v = buyers ? OF_g_buy[i] : OF_g_sell[i];
      if(v > bv) { bv = v; best = i; }
   }
   return best;
}

double OF_Imbalance(double px, double rangeATR)
{
   double b = 0, s = 0;
   for(int i = 0; i < OF_g_nb; i++)
   {
      if(MathAbs(OF_BinPrice(i) - px) > rangeATR * OF_g_atr) continue;
      b += OF_g_buy[i]; s += OF_g_sell[i];
   }
   return (b + s > 0) ? (b - s) / (b + s) : 0.0;
}

string OF_Reasons(int bits)
{
   string r = "";
   if((bits & OF_R_EQ) != 0)          r += "EQ ";
   else if((bits & OF_R_SWING) != 0)  r += "Swing ";
   if((bits & OF_R_PERIOD) != 0)      r += "PDH/PDL ";
   if((bits & OF_R_ROUND) != 0)       r += "Round# ";
   if((bits & OF_R_STOPS) != 0)       r += "Stops ";
   if((bits & OF_R_PROF) != 0)        r += "HVN ";
   return r;
}

//==================================================================
// OANDA FILE  (written by OANDA_OrderBook_Feeder EA)
//==================================================================
bool OF_LoadOanda()
{
   OF_g_oaOk = false;
   string fn = "OFLM\\" + OF_OandaInst() + "_orderbook.csv";
   if(!FileIsExist(fn, FILE_COMMON)) return false;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return false;
   OF_g_oaTime  = (datetime)(long)FileReadNumber(h);
   if(OF_g_oaTime < D'2001.01.01')      // old feeder wrote an unreadable time -> use the file time (local -> GMT)
      OF_g_oaTime = (datetime)FileGetInteger(h, FILE_MODIFY_DATE) - (TimeLocal() - TimeGMT());
   OF_g_oaRef   = FileReadNumber(h);
   OF_g_oaWidth = FileReadNumber(h);
   ArrayResize(OF_g_oaP, 0); ArrayResize(OF_g_oaL, 0); ArrayResize(OF_g_oaS, 0);
   int n = 0;
   while(!FileIsEnding(h) && n < 2000)
   {
      double p = FileReadNumber(h), lp = FileReadNumber(h), sp = FileReadNumber(h);
      if(p <= 0) continue;
      ArrayResize(OF_g_oaP, n + 1); ArrayResize(OF_g_oaL, n + 1); ArrayResize(OF_g_oaS, n + 1);
      OF_g_oaP[n] = p; OF_g_oaL[n] = lp; OF_g_oaS[n] = sp; n++;
   }
   FileClose(h);
   if(n == 0 || OF_g_oaRef <= 0) return false;
   // re-anchor OANDA prices to this broker's quote at snapshot time
   int sh = iBarShift(_Symbol, PERIOD_M1, OF_g_oaTime, false);
   double brk = (sh >= 0) ? iClose(_Symbol, PERIOD_M1, sh) : 0;
   OF_g_oaShift = (brk > 0 && MathAbs(brk - OF_g_oaRef) < 0.01 * OF_g_oaRef) ? brk - OF_g_oaRef : 0.0;
   OF_g_oaOk = true;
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
struct OF_SColR { int col; double p1; double p2; double f1; double f2; color c; uchar a; };
struct OF_SColT { int col; double f; double p; string s; color c; bool hdr; bool right; };
OF_SColR OF_g_cr[];
OF_SColT OF_g_ct[];
int   OF_g_crn = 0, OF_g_ctn = 0, OF_g_ncols = 0;

void OF_FillCol(int col, double p1, double p2, double f1, double f2, color c, double a)
{
   if(OF_g_crn >= ArraySize(OF_g_cr)) ArrayResize(OF_g_cr, OF_g_crn + 256);
   OF_g_cr[OF_g_crn].col = col; OF_g_cr[OF_g_crn].p1 = p1; OF_g_cr[OF_g_crn].p2 = p2; OF_g_cr[OF_g_crn].f1 = f1; OF_g_cr[OF_g_crn].f2 = f2;
   OF_g_cr[OF_g_crn].c = c; OF_g_cr[OF_g_crn].a = (uchar)MathMax(0, MathMin(255, (int)MathRound(a * 255.0)));
   OF_g_crn++;
}

void OF_TextCol(int col, double f, double p, string txt, color c, bool hdr, bool right)
{
   if(OF_g_ctn >= ArraySize(OF_g_ct)) ArrayResize(OF_g_ct, OF_g_ctn + 64);
   OF_g_ct[OF_g_ctn].col = col; OF_g_ct[OF_g_ctn].f = f; OF_g_ct[OF_g_ctn].p = p; OF_g_ct[OF_g_ctn].s = txt;
   OF_g_ct[OF_g_ctn].c = c; OF_g_ct[OF_g_ctn].hdr = hdr; OF_g_ct[OF_g_ctn].right = right;
   OF_g_ctn++;
}

void OF_RenderCols(int w, int h)
{
   if(OF_g_ncols <= 0) return;
   int left  = OF_TimeToX(OF_g_t[OF_g_total - 1]) + 25;
   int right = (OF_InpPanelRight && OF_On(OF_T_DASH)) ? OF_PanelX() - 12 : w - 12;
   int gap = 14;
   int colW = (right - left - gap * (OF_g_ncols - 1)) / OF_g_ncols;
   if(colW < 60) colW = 60;
   for(int i = 0; i < OF_g_crn; i++)
   {
      int cx = left + OF_g_cr[i].col * (colW + gap);
      int x1 = cx + (int)MathRound(OF_g_cr[i].f1 * colW), x2 = cx + (int)MathRound(OF_g_cr[i].f2 * colW);
      if(x2 <= x1) x2 = x1 + 1;
      int y1 = OF_PriceToY(OF_g_cr[i].p1), y2 = OF_PriceToY(OF_g_cr[i].p2);
      if(y1 > y2) { int tmp = y1; y1 = y2; y2 = tmp; }
      if(x1 >= w || x2 < 0 || y2 < 0 || y1 >= h) continue;
      if(x2 >= w) x2 = w - 1;
      if(y1 < 0) y1 = 0;
      if(x1 < 0) x1 = 0;
      if(y2 >= h) y2 = h - 1;
      if(y2 == y1 && y2 < h - 1) y2++;
      OF_g_cv.FillRectangle(x1, y1, x2, y2, ColorToARGB(OF_g_cr[i].c, OF_g_cr[i].a));
   }
   OF_g_cv.FontSet("Arial", -80);
   for(int i = 0; i < OF_g_ctn; i++)
   {
      int cx = left + OF_g_ct[i].col * (colW + gap);
      int x = cx + (int)MathRound(OF_g_ct[i].f * colW);
      int y = OF_g_ct[i].hdr ? 4 : OF_PriceToY(OF_g_ct[i].p) - 6;
      if(y < 0 || y >= h - 10 || x >= w) continue;
      if(OF_g_ct[i].right) OF_g_cv.TextOut(x - 3, y, OF_g_ct[i].s, ColorToARGB(OF_g_ct[i].c, 255), TA_RIGHT);
      else              OF_g_cv.TextOut(x + 3, y, OF_g_ct[i].s, ColorToARGB(OF_g_ct[i].c, 255), TA_LEFT);
   }
}

void OF_LabelTop(int col, const double &arr[], double tot, bool buyers, double mx)
{
   if(tot <= 0 || mx <= 0) return;
   bool used[];
   ArrayResize(used, OF_g_nb);
   ArrayInitialize(used, false);
   for(int k = 0; k < 3; k++)
   {
      int best = -1; double bv = 0;
      for(int i = 0; i < OF_g_nb; i++) if(!used[i] && arr[i] > bv) { bv = arr[i]; best = i; }
      if(best < 0) break;
      for(int j = OF_IMax(0, best - 4); j <= OF_IMin(OF_g_nb - 1, best + 4); j++) used[j] = true;
      double r = bv / mx;
      string t = DoubleToString(100.0 * bv / tot, 1) + "%";
      if(buyers) OF_TextCol(col, 0.5 + 0.5 * r, OF_BinPrice(best), t, OF_InpBuyColor, false, false);
      else       OF_TextCol(col, 0.5 - 0.5 * r, OF_BinPrice(best), t, OF_InpSellColor, false, true);
   }
}

void OF_DrawPendingEst(double px)
{
   int col = OF_g_ncols++;
   double mx = 0, tb = 0, ts = 0;
   for(int i = 0; i < OF_g_nb; i++) { mx = MathMax(mx, MathMax(OF_g_buy[i], OF_g_sell[i])); tb += OF_g_buy[i]; ts += OF_g_sell[i]; }
   OF_TextCol(col, 0.0, 0, "PENDING ORDERS (EST.)   SELL | BUY", clrSilver, true, false);
   if(mx <= 0) return;
   for(int i = 0; i < OF_g_nb; i++)
   {
      double p = OF_BinPrice(i), rb = OF_g_buy[i] / mx, rs = OF_g_sell[i] / mx;
      if(rb >= OF_InpMinShow) OF_FillCol(col, p - OF_g_bin * 0.45, p + OF_g_bin * 0.45, 0.5, 0.5 + 0.5 * rb, OF_InpBuyColor, 0.30 + 0.60 * rb);
      if(rs >= OF_InpMinShow) OF_FillCol(col, p - OF_g_bin * 0.45, p + OF_g_bin * 0.45, 0.5 - 0.5 * rs, 0.5, OF_InpSellColor, 0.30 + 0.60 * rs);
   }
   OF_FillCol(col, OF_g_lo, OF_g_lo + OF_g_nb * OF_g_bin, 0.5, 0.5, clrGray, 0.6);
   OF_LabelTop(col, OF_g_buy, tb + ts, true, mx);
   OF_LabelTop(col, OF_g_sell, tb + ts, false, mx);
}

// biggest OANDA bucket of one order type; returns % and the price
double OF_OaBiggest(bool longSide, bool below, double px, double &price)
{
   double best = 0; price = 0;
   for(int i = 0; i < ArraySize(OF_g_oaP); i++)
   {
      double p = OF_g_oaP[i] + OF_g_oaShift;
      if(below != (p < px)) continue;
      double v = longSide ? OF_g_oaL[i] : OF_g_oaS[i];
      if(v > best) { best = v; price = p; }
   }
   return best;
}

void OF_DrawPendingReal(double px)
{
   int col = OF_g_ncols++;
   if(!OF_g_oaOk) { OF_TextCol(col, 0.0, 0, "PENDING REAL (OANDA): start OANDA feeder EA", clrDimGray, true, false); return; }
   double mx = 0;
   for(int i = 0; i < ArraySize(OF_g_oaP); i++) mx = MathMax(mx, MathMax(OF_g_oaL[i], OF_g_oaS[i]));
   bool stale = (TimeGMT() - OF_g_oaTime) > OF_InpStaleMin * 60;
   MqlDateTime dt; TimeToStruct(OF_g_oaTime, dt);
   OF_TextCol(col, 0.0, 0, StringFormat("PENDING REAL - OANDA %02d:%02d GMT%s   SELL | BUY", dt.hour, dt.min, stale ? " (old)" : ""), clrSilver, true, false);
   if(mx <= 0) return;
   double hw = MathMax(OF_g_oaWidth, _Point) * 0.45;
   double a = stale ? 0.35 : 0.85;
   double lo = OF_g_lo, hi = OF_g_lo + OF_g_nb * OF_g_bin;
   for(int i = 0; i < ArraySize(OF_g_oaP); i++)
   {
      double p = OF_g_oaP[i] + OF_g_oaShift;
      if(p < lo || p > hi) continue;
      double rl = OF_g_oaL[i] / mx, rs = OF_g_oaS[i] / mx;
      if(rl > 0.02) OF_FillCol(col, p - hw, p + hw, 0.5, 0.5 + 0.5 * rl, OF_InpBuyColor, a);
      if(rs > 0.02) OF_FillCol(col, p - hw, p + hw, 0.5 - 0.5 * rs, 0.5, OF_InpSellColor, a);
   }
   OF_FillCol(col, lo, hi, 0.5, 0.5, clrGray, 0.6);
   double pr = 0, v = 0;
   v = OF_OaBiggest(true, true, px, pr);   if(v > 0) OF_TextCol(col, 0.5 + 0.5 * v / mx, pr, "BUY LMT " + DoubleToString(v, 1) + "%", OF_InpBuyColor, false, false);
   v = OF_OaBiggest(true, false, px, pr);  if(v > 0) OF_TextCol(col, 0.5 + 0.5 * v / mx, pr, "BUY STP " + DoubleToString(v, 1) + "%", OF_InpBuyColor, false, false);
   v = OF_OaBiggest(false, false, px, pr); if(v > 0) OF_TextCol(col, 0.5 - 0.5 * v / mx, pr, "SELL LMT " + DoubleToString(v, 1) + "%", OF_InpSellColor, false, true);
   v = OF_OaBiggest(false, true, px, pr);  if(v > 0) OF_TextCol(col, 0.5 - 0.5 * v / mx, pr, "SELL STP " + DoubleToString(v, 1) + "%", OF_InpSellColor, false, true);
}

void OF_DrawDomCol()
{
   int col = OF_g_ncols++;
   OF_TextCol(col, 0.0, 0, "BROKER DOM (live)   SELL | BUY", clrSilver, true, false);
   double mx = 0;
   for(int i = 0; i < ArraySize(OF_g_domV); i++) mx = MathMax(mx, OF_g_domV[i]);
   if(mx <= 0) return;
   double hw = MathMax(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE), _Point) * 0.5;
   for(int i = 0; i < ArraySize(OF_g_domV); i++)
   {
      double r = OF_g_domV[i] / mx;
      bool sell = (OF_g_domT[i] == BOOK_TYPE_SELL || OF_g_domT[i] == BOOK_TYPE_SELL_MARKET);
      if(sell) OF_FillCol(col, OF_g_domP[i] - hw, OF_g_domP[i] + hw, 0.5 - 0.5 * r, 0.5, OF_InpSellColor, 0.85);
      else     OF_FillCol(col, OF_g_domP[i] - hw, OF_g_domP[i] + hw, 0.5, 0.5 + 0.5 * r, OF_InpBuyColor, 0.85);
   }
}

void OF_DrawHeatmap()
{
   int n = ArraySize(OF_g_lvP);
   double mx = 0;
   for(int i = 0; i < n; i++) mx = MathMax(mx, OF_g_lvW[i]);
   if(mx <= 0) return;
   double hh = OF_g_bin * 0.5;
   for(int i = 0; i < n; i++)
   {
      double r = OF_g_lvW[i] / mx;
      if(r < 0.08) continue;
      datetime t1 = OF_g_t[OF_g_lvB[i]];
      datetime t2 = (OF_g_lvE[i] >= 0) ? OF_g_t[OF_g_lvE[i]] : OF_FT(1);
      color c = (OF_g_lvSide[i] == 1) ? OF_InpBuyColor : OF_InpSellColor;
      OF_Fill(t1, OF_g_lvP[i] - hh, t2, OF_g_lvP[i] + hh, c, (OF_g_lvE[i] >= 0 ? 0.10 : 0.22) + 0.5 * r);
      if(OF_g_lvE[i] >= 0 && OF_g_lvRun[i] && r >= 0.35)
         OF_Txt(OF_g_t[OF_g_lvE[i]], OF_g_lvP[i], "STOP RUN", c, 6, OF_g_lvSide[i] == 1 ? ANCHOR_LOWER : ANCHOR_UPPER);
   }
}

void OF_DrawOptions()
{
   if(StringLen(OF_InpOptionLevels) == 0) return;
   string items[];
   int n = StringSplit(OF_InpOptionLevels, ',', items);
   datetime t1 = OF_g_t[OF_IMax(OF_g_start, OF_g_total - 48)];
   for(int i = 0; i < n; i++)
   {
      string it = items[i];
      StringTrimLeft(it); StringTrimRight(it);
      string kv[];
      if(StringSplit(it, ':', kv) < 1) continue;
      double p = StringToDouble(kv[0]);
      if(p <= 0) continue;
      string sz = (ArraySize(kv) > 1) ? kv[1] : "";
      OF_HL(t1, OF_FT(2), p, clrMediumOrchid, STYLE_DASHDOTDOT, 2);
      OF_Txt(t1, p, "OPTION EXPIRY " + OF_Px(p) + "  " + sz + "  (10am NY cut magnet)", clrMediumOrchid, 7, ANCHOR_LEFT_LOWER);
   }
}

void OF_DrawMap()
{
   ObjectsDeleteAll(0, OF_PFX + "o");
   OF_g_obj = 0;
   OF_g_rn = 0;
   if(OF_g_total < 50 || OF_g_nb <= 0) return;
   int last = OF_g_total - 1;
   double px = OF_g_c[last];
   OF_g_crn = 0; OF_g_ctn = 0; OF_g_ncols = 0;
   if(OF_On(OF_T_MAP))              OF_DrawPendingEst(px);
   if(OF_On(OF_T_OANDA))            OF_DrawPendingReal(px);
   if(OF_On(OF_T_DOM) && OF_g_domHas)  OF_DrawDomCol();

   if(OF_On(OF_T_PROF) && OF_g_poc >= 0)
   {
      double mx = OF_g_vol[OF_g_poc];
      datetime t0 = OF_g_t[OF_g_start];
      int span = OF_InpHistBars * 2;
      for(int i = 0; i < OF_g_nb; i++)
      {
         if(OF_g_vol[i] <= 0) continue;
         double r = OF_g_vol[i] / mx;
         int len = OF_IMax(1, (int)MathRound(r * span));
         bool inVA = (i >= OF_g_val && i <= OF_g_vah);
         double p = OF_BinPrice(i);
         OF_Box(t0, p - OF_g_bin * 0.45, OF_g_t[OF_IMin(OF_g_start + len, last)], p + OF_g_bin * 0.45, OF_InpProfColor, inVA ? 0.55 : 0.30);
      }
      OF_HL(t0, OF_FT(1), OF_BinPrice(OF_g_poc), OF_InpPOCColor, STYLE_SOLID, 2);
      OF_HL(t0, OF_FT(1), OF_BinPrice(OF_g_vah), OF_InpProfColor, STYLE_DASH, 1);
      OF_HL(t0, OF_FT(1), OF_BinPrice(OF_g_val), OF_InpProfColor, STYLE_DASH, 1);
      OF_Txt(t0, OF_BinPrice(OF_g_poc), "POC " + OF_Px(OF_BinPrice(OF_g_poc)), OF_InpPOCColor, 7, ANCHOR_RIGHT);
      OF_Txt(t0, OF_BinPrice(OF_g_vah), "VAH " + OF_Px(OF_BinPrice(OF_g_vah)), OF_InpProfColor, 7, ANCHOR_RIGHT);
      OF_Txt(t0, OF_BinPrice(OF_g_val), "VAL " + OF_Px(OF_BinPrice(OF_g_val)), OF_InpProfColor, 7, ANCHOR_RIGHT);
   }

   if(OF_On(OF_T_LVL)) OF_DrawTopLevels(px);
   if(OF_On(OF_T_HEAT)) OF_DrawHeatmap();
   if(OF_On(OF_T_OPT))  OF_DrawOptions();
   OF_Render();
   // keep buttons and panel above the freshly drawn chart objects
   ObjectsDeleteAll(0, OF_PFX + "D_");
   OF_g_prevRows = 0;
   ObjectsDeleteAll(0, OF_PFX + "B_");
   OF_DrawButtons();
}

// real OANDA % at a price (0 if no snapshot / no bucket)
double OF_OandaAt(double p, bool longSide)
{
   if(!OF_g_oaOk) return 0;
   double hw = MathMax(OF_g_oaWidth, _Point) * 0.5;
   for(int i = 0; i < ArraySize(OF_g_oaP); i++)
      if(MathAbs(OF_g_oaP[i] + OF_g_oaShift - p) <= hw) return longSide ? OF_g_oaL[i] : OF_g_oaS[i];
   return 0;
}

// biggest hidden-order clusters of one side: indices sorted by size
int OF_HiddenTop(bool buyers, int &idx[], int maxN)
{
   ArrayResize(idx, 0);
   bool used[];
   ArrayResize(used, OF_g_nb);
   ArrayInitialize(used, false);
   int n = 0;
   for(int k = 0; k < maxN; k++)
   {
      int best = -1; double bv = 0;
      for(int i = 0; i < OF_g_nb; i++)
      {
         if(used[i]) continue;
         double v = buyers ? OF_g_buy[i] : OF_g_sell[i];
         if(v > bv) { bv = v; best = i; }
      }
      if(best < 0 || bv <= 0) break;
      for(int j = OF_IMax(0, best - 3); j <= OF_IMin(OF_g_nb - 1, best + 3); j++) used[j] = true;
      ArrayResize(idx, n + 1);
      idx[n++] = best;
   }
   return n;
}

string OF_HiddenWhat(bool buyers, double p, double px)
{
   return buyers ? (p > px ? "BUY STOPS" : "BUY LIMITS") : (p < px ? "SELL STOPS" : "SELL LIMITS");
}

// HIDDEN ORDERS: every big resting cluster with its values
//   score  = size vs the biggest cluster (0-100)
//   x avg  = size vs the average price row
//   share  = % of all estimated orders of that side
//   why    = what creates it (swing / equal highs-lows / PDH-PDL / round number / stops model / HVN)
//   OANDA  = real % of OANDA client orders at that price (if the feeder runs)
void OF_DrawTopLevels(double px)
{
   double mxAll = 0, sum = 0; int cnt = 0;
   for(int i = 0; i < OF_g_nb; i++)
   {
      mxAll = MathMax(mxAll, MathMax(OF_g_buy[i], OF_g_sell[i]));
      if(OF_g_buy[i] > 0)  { sum += OF_g_buy[i];  cnt++; }
      if(OF_g_sell[i] > 0) { sum += OF_g_sell[i]; cnt++; }
   }
   if(mxAll <= 0 || cnt == 0) return;
   double avg = sum / cnt;
   datetime t1 = OF_g_t[OF_IMax(OF_g_start, OF_g_total - 80)];
   for(int side = 0; side < 2; side++)
   {
      bool buyers = (side == 0);
      double tot = 0;
      for(int i = 0; i < OF_g_nb; i++) tot += buyers ? OF_g_buy[i] : OF_g_sell[i];
      int idx[];
      int n = OF_HiddenTop(buyers, idx, OF_InpTopLevels);
      for(int k = 0; k < n; k++)
      {
         int b = idx[k];
         double v = buyers ? OF_g_buy[b] : OF_g_sell[b];
         double p = OF_BinPrice(b);
         color c = buyers ? OF_InpBuyColor : OF_InpSellColor;
         string lbl = StringFormat("%s %s | score %.0f | %.1fx avg | %.1f%% | %s", OF_HiddenWhat(buyers, p, px), OF_Px(p),
                                   100.0 * v / mxAll, v / avg, 100.0 * v / tot, OF_Reasons(buyers ? OF_g_rb[b] : OF_g_rs[b]));
         double oa = OF_OandaAt(p, buyers);
         if(oa > 0) lbl += StringFormat("| OANDA %.1f%%", oa);
         OF_HL(t1, OF_FT(1), p, c, k == 0 ? STYLE_DASH : STYLE_DOT, k == 0 ? 2 : 1);
         OF_Txt(t1, p, lbl, c, 7, ANCHOR_LEFT_LOWER);
      }
   }
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string OF_GVName(int i) { return OF_PFX + "v3_" + IntegerToString(ChartID()) + "_" + IntegerToString(i); }

void OF_LoadStates()
{
   for(int i = 0; i < OF_NBTN; i++)
   {
      string n = OF_GVName(i);
      OF_g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : true;
   }
}

void OF_SaveStates() { for(int i = 0; i < OF_NBTN; i++) GlobalVariableSet(OF_GVName(i), OF_g_on[i] ? 1.0 : 0.0); }


// split long values onto extra lines so the panel can stay narrow
void OF_WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[];
   int n = 0;
   for(int i = 0; i < OF_g_dn; i++)
   {
      string key = OF_g_dk[i], val = OF_g_dv[i];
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
         k[n] = key; v[n] = part; c[n] = OF_g_dc[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(OF_g_dk, n); ArrayResize(OF_g_dv, n); ArrayResize(OF_g_dc, n);
   for(int i = 0; i < n; i++) { OF_g_dk[i] = k[i]; OF_g_dv[i] = v[i]; OF_g_dc[i] = c[i]; }
   OF_g_dn = n;
}

int OF_PanelX() { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - OF_InpPanelW - 10; }

void OF_DrawButtons()
{
   int cols = OF_InpPanelRight ? OF_IMax(1, OF_InpBtnCols) : OF_NBTN;
   int bw   = OF_InpPanelRight ? (OF_InpPanelW - 2 * (cols - 1)) / cols : 80;
   int x0   = OF_InpPanelRight ? OF_PanelX() : OF_InpBtnX;
   int y0   = OF_InpPanelRight ? OF_InpPanelY : OF_InpBtnY;
   int vi = 0;
   for(int i = 0; i < OF_NBTN; i++)
   {
      string n = OF_PFX + "B_" + IntegerToString(i);
      if(!OF_BtnShown(i)) { ObjectDelete(0, n); continue; }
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
      ObjectSetString(0, n, OBJPROP_TEXT, OF_g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, OF_g_btnTip[i]);
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, OF_g_on[i] ? C'110,70,20' : C'45,45,55');
      ObjectSetInteger(0, n, OBJPROP_COLOR, OF_g_on[i] ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void OF_AddRow(string k, string v, color c)
{
   ArrayResize(OF_g_dk, OF_g_dn + 1); ArrayResize(OF_g_dv, OF_g_dn + 1); ArrayResize(OF_g_dc, OF_g_dn + 1);
   OF_g_dk[OF_g_dn] = k; OF_g_dv[OF_g_dn] = v; OF_g_dc[OF_g_dn] = c; OF_g_dn++;
}

void OF_Lbl(string n, int x, int y, string txt, color c, int sz)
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

void OF_DrawPanel(double px)
{
   int pg = Hub_Active();
   bool showFlow = (pg < 0 || pg == 4), showPend = (pg < 0 || pg == 5);
   if(!OF_On(OF_T_DASH) || OF_g_nb <= 0 || (!showFlow && !showPend))
   {
      ObjectsDeleteAll(0, OF_PFX + "D_");
      OF_g_prevRows = 0;
      return;
   }
   OF_g_dn = 0;
   color txt = C'200,205,215';
   string src = "ESTIMATED (no server)";
   if(OF_g_domHas) src = "BROKER DOM + estimate";
   else if(OF_g_oaOk) src = "OANDA BOOK + estimate";
   OF_AddRow(pg == 4 ? "ORDER FLOW" : (pg == 5 ? "PENDING / HIDDEN ORDERS" : "ORDER FLOW / LIQUIDITY MAP"), "", clrGold);
   OF_AddRow("Data", src, txt);
   if(showPend)
   {
      // estimated pending orders by type, within 3 ATR of price
      double bl = 0, bs = 0, sl = 0, ss = 0;
      for(int i = 0; i < OF_g_nb; i++)
      {
         double p = OF_BinPrice(i);
         if(MathAbs(p - px) > 3 * OF_g_atr) continue;
         if(p < px) { bl += OF_g_buy[i]; ss += OF_g_sell[i]; } else { bs += OF_g_buy[i]; sl += OF_g_sell[i]; }
      }
      double tot = bl + bs + sl + ss;
      if(tot > 0)
      {
         OF_AddRow("PENDING (EST.)", "within 3 ATR of price", clrGold);
         OF_AddRow(" Buy limits  below", StringFormat("%.0f%%", 100 * bl / tot), OF_InpBuyColor);
         OF_AddRow(" Buy stops   above", StringFormat("%.0f%%", 100 * bs / tot), OF_InpBuyColor);
         OF_AddRow(" Sell limits above", StringFormat("%.0f%%", 100 * sl / tot), OF_InpSellColor);
         OF_AddRow(" Sell stops  below", StringFormat("%.0f%%", 100 * ss / tot), OF_InpSellColor);
         OF_AddRow(" TOTAL buy / sell", StringFormat("%.0f%% / %.0f%%", 100 * (bl + bs) / tot, 100 * (sl + ss) / tot),
                (bl + bs) >= (sl + ss) ? OF_InpBuyColor : OF_InpSellColor);
      }
   }
   if(showPend)
   {
      // hidden orders: biggest clusters above and below price with their values
      double mxAll = 0;
      for(int i = 0; i < OF_g_nb; i++) mxAll = MathMax(mxAll, MathMax(OF_g_buy[i], OF_g_sell[i]));
      if(mxAll > 0)
      {
         OF_AddRow("HIDDEN ORDERS", "price | type | score", clrGold);
         for(int side = 0; side < 2; side++)
         {
            int idx[];
            int n = OF_HiddenTop(side == 0, idx, 3);
            for(int k = 0; k < n; k++)
            {
               double p = OF_BinPrice(idx[k]);
               double v = (side == 0) ? OF_g_buy[idx[k]] : OF_g_sell[idx[k]];
               OF_AddRow(" " + OF_Px(p), OF_HiddenWhat(side == 0, p, px) + StringFormat("  %.0f", 100.0 * v / mxAll),
                      side == 0 ? OF_InpBuyColor : OF_InpSellColor);
            }
         }
      }
   }
   double imb = OF_Imbalance(px, 2.0);
   double bp = 50.0 * (1 + imb);
   if(showPend)
   {
   OF_AddRow("Est. buy/sell", StringFormat("%.0f%% / %.0f%%  (within 2 ATR)", bp, 100 - bp), imb > 0.1 ? OF_InpBuyColor : (imb < -0.1 ? OF_InpSellColor : txt));
   int bw = OF_StrongestNear(true, px), sw = OF_StrongestNear(false, px);
   OF_AddRow("Biggest buyers", bw >= 0 ? OF_Px(OF_BinPrice(bw)) + "  " + (OF_BinPrice(bw) > px ? "(buy stops)" : "(buy limits)") : "-", OF_InpBuyColor);
   OF_AddRow("Biggest sellers", sw >= 0 ? OF_Px(OF_BinPrice(sw)) + "  " + (OF_BinPrice(sw) < px ? "(sell stops)" : "(sell limits)") : "-", OF_InpSellColor);
   }
   double tv = OF_g_buyVolWin + OF_g_sellVolWin;
   if(showFlow)
   {
   OF_AddRow("Delta (window)", tv > 0 ? StringFormat("%+.1f%%  buy %.0f%%", 100.0 * OF_g_deltaWin / tv, 100.0 * OF_g_buyVolWin / tv) : "-", OF_g_deltaWin >= 0 ? OF_InpBuyColor : OF_InpSellColor);
   if(OF_g_tkN > 0)
   {
      double tt = OF_g_tkBuy + OF_g_tkSell, t1 = OF_g_tkBuy1 + OF_g_tkSell1;
      OF_AddRow(OF_g_tkReal ? "Real trade flow" : "Tick flow " + IntegerToString(OF_InpTickHours) + "h",
             StringFormat("buy %.0f%% / sell %.0f%%  (%d ticks)", 100.0 * OF_g_tkBuy / tt, 100.0 * OF_g_tkSell / tt, OF_g_tkN),
             OF_g_tkBuy >= OF_g_tkSell ? OF_InpBuyColor : OF_InpSellColor);
      if(t1 > 0) OF_AddRow("Tick flow 1h", StringFormat("buy %.0f%% / sell %.0f%%", 100.0 * OF_g_tkBuy1 / t1, 100.0 * OF_g_tkSell1 / t1),
                        OF_g_tkBuy1 >= OF_g_tkSell1 ? OF_InpBuyColor : OF_InpSellColor);
   }
   if(OF_g_poc >= 0)
   {
      OF_AddRow("POC", OF_Px(OF_BinPrice(OF_g_poc)), OF_InpPOCColor);
      OF_AddRow("VAH / VAL", OF_Px(OF_BinPrice(OF_g_vah)) + " / " + OF_Px(OF_BinPrice(OF_g_val)), txt);
      string loc = (px > OF_BinPrice(OF_g_vah)) ? "ABOVE value" : (px < OF_BinPrice(OF_g_val) ? "BELOW value" : "INSIDE value");
      OF_AddRow("Price vs value", loc, txt);
   }
   if(StringLen(OF_InpOptionLevels) > 0) OF_AddRow("Option expiries", OF_InpOptionLevels, clrMediumOrchid);
   }
   if(showPend)
   {
   if(OF_g_oaOk)
   {
      double lb = 0, sb = 0, la = 0, sa = 0;
      for(int i = 0; i < ArraySize(OF_g_oaP); i++)
      {
         double p = OF_g_oaP[i] + OF_g_oaShift;
         if(p < px) { lb += OF_g_oaL[i]; sb += OF_g_oaS[i]; } else { la += OF_g_oaL[i]; sa += OF_g_oaS[i]; }
      }
      double pr = 0;
      OF_AddRow("PENDING (OANDA REAL)", "% of client orders, " + TimeToString(OF_g_oaTime, TIME_MINUTES) + " GMT", clrGold);
      OF_OaBiggest(true, true, px, pr);
      OF_AddRow(" Buy limits  below", StringFormat("%.1f%%  max @ %s", lb, OF_Px(pr)), OF_InpBuyColor);
      OF_OaBiggest(true, false, px, pr);
      OF_AddRow(" Buy stops   above", StringFormat("%.1f%%  max @ %s", la, OF_Px(pr)), OF_InpBuyColor);
      OF_OaBiggest(false, false, px, pr);
      OF_AddRow(" Sell limits above", StringFormat("%.1f%%  max @ %s", sa, OF_Px(pr)), OF_InpSellColor);
      OF_OaBiggest(false, true, px, pr);
      OF_AddRow(" Sell stops  below", StringFormat("%.1f%%  max @ %s", sb, OF_Px(pr)), OF_InpSellColor);
      double tb = lb + la, ts = sb + sa;
      if(tb + ts > 0)
         OF_AddRow(" TOTAL buy / sell", StringFormat("%.0f%% / %.0f%%", 100 * tb / (tb + ts), 100 * ts / (tb + ts)), tb >= ts ? OF_InpBuyColor : OF_InpSellColor);
   }
   else OF_AddRow("OANDA", "run OANDA_OrderBook_Feeder EA", clrDimGray);
   if(OF_g_mfOk)
   {
      if(OF_g_mfPosL + OF_g_mfPosS > 0) OF_AddRow("Retail traders", StringFormat("%.0f buyers / %.0f sellers", OF_g_mfPosL, OF_g_mfPosS), txt);
      OF_AddRow("Retail % / lots", StringFormat("%.0f%% / %.0f%%   %.0f / %.0f lots", OF_g_mfLong, OF_g_mfShort, OF_g_mfVolL, OF_g_mfVolS),
             OF_g_mfLong >= 60 ? OF_InpSellColor : (OF_g_mfShort >= 60 ? OF_InpBuyColor : txt));
      if(OF_g_mfAvgL > 0) OF_AddRow("Retail avg entry", "long " + OF_Px(OF_g_mfAvgL) + " / short " + OF_Px(OF_g_mfAvgS), txt);
   }
   else OF_AddRow("Myfxbook", "run SmartMoney_Data_Feeder EA", clrDimGray);
   }
   OF_AddRow("Broker DOM", OF_g_domHas ? "LIVE" : (OF_g_domSub ? "subscribed, empty" : "not provided by broker"), OF_g_domHas ? OF_InpBuyColor : clrDimGray);
   OF_AddRow("Note", "estimates = relative score, not lots", clrDimGray);

   int bcols = OF_IMax(1, OF_InpBtnCols);
   int rows = OF_InpPanelRight ? (OF_BtnCount() + bcols - 1) / bcols : 1;
   int rh = OF_InpFontSize + 7, W = OF_InpPanelRight ? OF_InpPanelW : 380;
   int x  = OF_InpPanelRight ? OF_PanelX() : OF_InpBtnX;
   int y  = (OF_InpPanelRight ? OF_InpPanelY : OF_InpBtnY) + rows * 20 + 4;
   int vx = 122;
   OF_WrapRows((int)((W - vx - 8) / (OF_IMax(1, OF_InpFontSize) * 0.75)));
   string bg = OF_PFX + "D_bg";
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
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, OF_g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < OF_g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = OF_PFX + "D_k" + IntegerToString(i), vn = OF_PFX + "D_v" + IntegerToString(i);
      if(i == 0) { OF_Lbl(kn, x + 10, yy, OF_g_dk[i], OF_g_dc[i], OF_InpFontSize + 1); OF_Lbl(vn, x + 10, yy, " ", txt, OF_InpFontSize); }
      else       { OF_Lbl(kn, x + 10, yy, OF_g_dk[i], C'140,150,170', OF_InpFontSize); OF_Lbl(vn, x + vx, yy, OF_g_dv[i], OF_g_dc[i], OF_InpFontSize); }
   }
   for(int i = OF_g_dn; i < OF_g_prevRows; i++)
   {
      ObjectDelete(0, OF_PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, OF_PFX + "D_v" + IntegerToString(i));
   }
   OF_g_prevRows = OF_g_dn;
}

//==================================================================
// HANDLERS
//==================================================================
int OF_OnInit()
{
   ObjectsDeleteAll(0, OF_PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(OF_BUF0 + 0, OF_BufBuyWall,  INDICATOR_DATA);
   SetIndexBuffer(OF_BUF0 + 1, OF_BufSellWall, INDICATOR_DATA);
   SetIndexBuffer(OF_BUF0 + 2, OF_BufImb,      INDICATOR_DATA);
   SetIndexBuffer(OF_BUF0 + 3, OF_BufCD,       INDICATOR_DATA);
   for(int i = 0; i < 4; i++) PlotIndexSetDouble(OF_BUF0 + i, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   IndicatorSetString(INDICATOR_SHORTNAME, "OrderFlow Liquidity Map");
   ChartSetInteger(0, CHART_SHIFT, true);
   ChartSetDouble(0, CHART_SHIFT_SIZE, 45.0);
   OF_LoadStates();
   OF_DrawButtons();
   if(OF_InpUseDOM && SymbolInfoInteger(_Symbol, SYMBOL_TICKS_BOOKDEPTH) > 0) OF_g_domSub = MarketBookAdd(_Symbol);
   EventSetTimer(30);
   return(INIT_SUCCEEDED);
}

void OF_OnDeinit(const int reason)
{
   EventKillTimer();
   if(OF_g_domSub) MarketBookRelease(_Symbol);
   if(OF_g_cvOk) OF_g_cv.Destroy();
   ObjectsDeleteAll(0, OF_PFX);
   ChartRedraw();
}

void OF_OnTimer()
{
   if(OF_g_total <= 0) return;
   OF_LoadMyfx();
   if(OF_InpUseOanda)
   {
      datetime before = OF_g_oaTime;
      bool wasOk = OF_g_oaOk;
      OF_LoadOanda();
      if(OF_g_oaOk != wasOk || OF_g_oaTime != before) OF_DrawMap();
   }
   OF_DrawPanel(OF_g_c[OF_g_total - 1]);
   ChartRedraw();
}

void OF_OnBookEvent(const string &symbol)
{
   if(symbol != _Symbol || !OF_InpUseDOM) return;
   MqlBookInfo book[];
   if(!MarketBookGet(_Symbol, book)) return;
   int n = ArraySize(book);
   ArrayResize(OF_g_domP, n); ArrayResize(OF_g_domV, n); ArrayResize(OF_g_domT, n);
   for(int i = 0; i < n; i++)
   {
      OF_g_domP[i] = book[i].price;
      OF_g_domV[i] = (book[i].volume_real > 0) ? book[i].volume_real : (double)book[i].volume;
      OF_g_domT[i] = (int)book[i].type;
   }
   OF_g_domHas = (n > 0);
   ulong now = GetTickCount64();
   if(now - OF_g_domLastDraw > 1000 && OF_g_total > 0)
   {
      OF_g_domLastDraw = now;
      OF_DrawMap();
      OF_DrawPanel(OF_g_c[OF_g_total - 1]);
      ChartRedraw();
   }
}

void OF_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && OF_g_total > 0)
   {
      OF_Render();
      OF_DrawButtons();
      OF_DrawPanel(OF_g_c[OF_g_total - 1]);
      ChartRedraw();
      return;
   }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = OF_PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= OF_NBTN) return;
   OF_g_on[i] = !OF_g_on[i];
   OF_SaveStates();
   OF_DrawButtons();
   if(OF_g_total > 0) { OF_DrawMap(); OF_DrawPanel(OF_g_c[OF_g_total - 1]); }
   ChartRedraw();
}

int OF_OnCalculate(const int rates_total,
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
   if(rates_total < OF_InpPivotSlow * 2 + 60) return(0);
   if(time[rates_total - 1] != OF_g_lastBar || prev_calculated == 0)
   {
      if(prev_calculated == 0)
      {
         ArrayInitialize(OF_BufBuyWall, EMPTY_VALUE);
         ArrayInitialize(OF_BufSellWall, EMPTY_VALUE);
         ArrayInitialize(OF_BufImb, EMPTY_VALUE);
      }
      OF_g_lastBar = time[rates_total - 1];
      OF_g_total = rates_total;
      ArrayCopy(OF_g_o, open); ArrayCopy(OF_g_h, high); ArrayCopy(OF_g_l, low);
      ArrayCopy(OF_g_c, close); ArrayCopy(OF_g_t, time); ArrayCopy(OF_g_v, tick_volume);
      OF_Compute();
      if(OF_InpUseOanda) OF_LoadOanda();
      OF_DrawMap();
   }
   else if(OF_g_total == rates_total)
   {
      OF_g_c[rates_total - 1] = close[rates_total - 1];
   }
   if(GetTickCount64() - OF_g_lastRender > 300) OF_Render();
   OF_DrawButtons();
   OF_DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// ENGINE WH  (generated from Indicators/SmartMoney_Whale_Detector.mq5)
//==================================================================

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


//==================================================================
// INPUTS
//==================================================================
input group "[WH] === General ==="
input int    WH_InpBars          = 1500;  // Bars analysed
input int    WH_InpDrawBars      = 300;   // Draw labels / bubbles on last N bars

input group "[WH] === Volume / VSA ==="
input int    WH_InpVolLen        = 20;    // Average volume / range length
input double WH_InpClimaxVol     = 2.5;   // Climax / whale: volume >= x average
input double WH_InpHighVol       = 1.6;   // High volume >= x average
input double WH_InpLowVol        = 0.6;   // Low volume <= x average
input double WH_InpWideSpread    = 1.3;   // Wide range >= x average range
input double WH_InpNarrowSpread  = 0.7;   // Narrow range <= x average range

input group "[WH] === Wyckoff ==="
input int    WH_InpRangeLen      = 30;    // Trading range lookback (bars)
input double WH_InpRangeATR      = 8.0;   // Max range height x ATR to count as a range
input double WH_InpSpringVol     = 1.0;   // Spring / upthrust volume >= x average

input group "[WH] === Success / Failure ==="
input double WH_InpFollowATR     = 1.5;   // Success = move of x ATR in signal direction
input int    WH_InpEvalBars      = 20;    // Bars to resolve (then neutral)

input group "[WH] === CVD Divergence / AVWAP ==="
input int    WH_InpDivPivot      = 5;     // Pivot length for divergence
input int    WH_InpAVWAPPivot    = 20;    // Pivot length for auto anchored VWAP

input group "[WH] === Naked POC / SMI ==="
input int    WH_InpNPOCDays      = 10;    // Days for naked POCs
input int    WH_InpSMIDays       = 60;    // Days for Smart Money Index

input group "[WH] === External data (from feeder EAs) ==="
input string WH_InpCOTCode       = "";    // CFTC market code (empty = auto: gold 088691, EUR 099741 ...)
input string WH_InpMyfxSymbol    = "";    // Myfxbook symbol (empty = auto, e.g. XAUUSD)
input string WH_InpOandaInst     = "";    // OANDA instrument (empty = auto, e.g. XAU_USD)

input group "[WH] === Panel ==="
input int    WH_InpBtnX          = 10;    // Buttons X
input int    WH_InpBtnY          = 20;    // Buttons Y
input int    WH_InpFontSize      = 8;     // Panel font size
input bool   WH_InpPanelRight    = true;  // Panel on the right side of the chart
input int    WH_InpPanelY        = 20;    // Panel Y (when on the right)
input int    WH_InpPanelW        = 300;   // Panel + buttons width (right side)
input int    WH_InpBtnCols       = 3;     // Button columns above the panel (right side)

input group "[WH] === Alerts ==="
input bool   WH_InpAlertPopup    = true;  // Popup
input bool   WH_InpAlertPush     = false; // Push notification
input bool   WH_InpAlertWyckoff  = true;  // Spring / Upthrust
input bool   WH_InpAlertClimax   = true;  // Climax / whale bar
input bool   WH_InpAlertDiv      = false; // CVD divergence

input group "[WH] === Colors ==="
input color  WH_InpBullColor     = C'38,166,154';
input color  WH_InpBearColor     = C'239,83,80';
input color  WH_InpNeutral       = clrSilver;
input color  WH_InpPOCColor      = clrGold;

//==================================================================
// CONSTANTS / TYPES / GLOBALS
//==================================================================
#define WH_PFX     "SMWD_"
#define WH_NB      13
#define WH_T_BUB   0
#define WH_T_VSA   1
#define WH_T_WYK   2
#define WH_T_TR    3
#define WH_T_VWAP  4
#define WH_T_BAND  5
#define WH_T_AVA   6
#define WH_T_AVM   7
#define WH_T_SET   8
#define WH_T_DIV   9
#define WH_T_NPOC  10
#define WH_T_RET   11
#define WH_T_PANEL 12
#define WH_NK      10

string WH_g_btnTxt[WH_NB] = {"WHALE BUBBLES","VSA","WYCKOFF","RANGE BOX","VWAP","VWAP BANDS","AVWAP AUTO",
                       "AVWAP MANUAL","SET ANCHOR","CVD DIV","NAKED POC","RETAIL AVG","PANEL"};
string WH_g_kName[WH_NK]  = {"Spring","Upthrust","Selling Climax","Buying Climax","Absorption+","Absorption-",
                       "No Supply","No Demand","CVD Bull Div","CVD Bear Div"};
string WH_g_kShort[WH_NK] = {"SPRING","UPTHRUST","SC","BC","ABS+","ABS-","NS","ND","DIV+","DIV-"};
double WH_g_kW[WH_NK]     = {3, -3, 2, -2, 1.5, -1.5, 1, -1, 2, -2};
string WH_g_btnTip[WH_NB] = {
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



struct WH_SEv { int kind; int bar; int dir; double level; double entry; double atr; int result; int rbar; int pbar; double pprice; };
struct WH_SBub { int bar; double rv; int sgn; };
struct WH_SNP  { datetime t0; double poc; };

double WH_BufBull[], WH_BufBear[], WH_BufVW[], WH_BufU1[], WH_BufD1[], WH_BufU2[], WH_BufD2[], WH_BufAL[], WH_BufAH[], WH_BufAM[], WH_BufCVD[];

double   WH_g_o[], WH_g_h[], WH_g_l[], WH_g_c[], WH_g_atr[], WH_g_avgV[], WH_g_avgR[], WH_g_cvd[], WH_g_obv[], WH_g_ad[];
long     WH_g_v[];
datetime WH_g_t[];
int      WH_g_total = 0, WH_g_start = 0;
datetime WH_g_lastBar = 0;

WH_SEv      WH_g_ev[];
WH_SBub     WH_g_bub[];
WH_SNP      WH_g_np[];
int      WH_g_divA[], WH_g_divB[], WH_g_divD[];   // divergence line endpoints

bool     WH_g_on[WH_NB];
bool     WH_g_armed = false;
ulong    WH_g_armTick = 0;
datetime WH_g_manAnchor = 0;
int      WH_g_alBar = -1, WH_g_ahBar = -1;
int      WH_g_obj = 0, WH_g_prevRows = 0;

// readings
double   WH_g_cmf = 0, WH_g_score = 0;
int      WH_g_obvDiv = 0, WH_g_adDiv = 0;
double   WH_g_smi = 0, WH_g_smiChg = 0, WH_g_pxChg10 = 0;
bool     WH_g_smiOk = false;
int      WH_g_trHas = 0; double WH_g_trH = 0, WH_g_trL = 0; int WH_g_trB = 0; string WH_g_trPhase = "";
// external
bool     WH_g_cotOk = false; double WH_g_cotNet = 0, WH_g_cotChg = 0, WH_g_cotIdx = 0; string WH_g_cotDate = ""; bool WH_g_cotInv = false; string WH_g_cotCode = "";
bool     WH_g_mfOk = false;  double WH_g_mfLong = 0, WH_g_mfShort = 0, WH_g_mfAvgL = 0, WH_g_mfAvgS = 0; datetime WH_g_mfTime = 0;
double   WH_g_mfPosL = 0, WH_g_mfPosS = 0, WH_g_mfVolL = 0, WH_g_mfVolS = 0;
bool     WH_g_pbOk = false;  double WH_g_pbLong = 0, WH_g_pbShort = 0, WH_g_pbLongAbove = 0, WH_g_pbShortBelow = 0; datetime WH_g_pbTime = 0;

int      WH_st_s[WH_NK], WH_st_f[WH_NK];
string   WH_SYM_OK, WH_SYM_X, WH_SYM_DOT, WH_SYM_UP, WH_SYM_DN;

string WH_g_dk[]; string WH_g_dv[]; color WH_g_dc[]; int WH_g_dt[]; int WH_g_dn = 0;

// suite method 6 = WHALE (the panel button is common)
bool WH_On(int t)        { return WH_g_on[t] && (t == WH_T_PANEL || Hub_Visible(6)); }
bool WH_BtnShown(int i)  { int a = Hub_Active(); return a < 0 || a == 6; }

//==================================================================
// HELPERS
//==================================================================
int    WH_IMax(int a, int b) { return a > b ? a : b; }
int    WH_IMin(int a, int b) { return a < b ? a : b; }
string WH_Px(double p)       { return DoubleToString(p, _Digits); }
datetime WH_FT(int bars)     { return WH_g_t[WH_g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string WH_NewName()          { WH_g_obj++; return WH_PFX + "o" + IntegerToString(WH_g_obj); }

color WH_Blend(color c, double a)
{
   int bg = (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int ci = (int)c;
   int r  = (int)((bg & 0xFF)         + (((ci & 0xFF)         - (bg & 0xFF))         * a));
   int g  = (int)(((bg >> 8) & 0xFF)  + ((((ci >> 8) & 0xFF)  - ((bg >> 8) & 0xFF))  * a));
   int b  = (int)(((bg >> 16) & 0xFF) + ((((ci >> 16) & 0xFF) - ((bg >> 16) & 0xFF)) * a));
   return (color)(r | (g << 8) | (b << 16));
}

void WH_TL(datetime t1, double p1, datetime t2, double p2, color c, ENUM_LINE_STYLE st, int w)
{
   string n = WH_NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void WH_Box(datetime t1, double p1, datetime t2, double p2, color c, bool fill)
{
   string n = WH_NewName();
   if(!ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, fill);
   ObjectSetInteger(0, n, OBJPROP_STYLE, STYLE_DOT);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void WH_Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = WH_NewName();
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, p)) return;
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void WH_Notify(string m)
{
   if(!Hub_Visible(6)) return;   // suite: silent while hidden
   if(WH_InpAlertPopup) Alert(m);
   if(WH_InpAlertPush)  SendNotification(m);
}

string WH_Letters6()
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

string WH_MyfxName()  { return StringLen(WH_InpMyfxSymbol) > 0 ? WH_InpMyfxSymbol : WH_Letters6(); }
string WH_OandaInst()
{
   if(StringLen(WH_InpOandaInst) > 0) return WH_InpOandaInst;
   string s = WH_Letters6();
   return (StringLen(s) == 6) ? StringSubstr(s, 0, 3) + "_" + StringSubstr(s, 3, 3) : s;
}

// COT market code for this symbol; inverse = USD is the base currency (USDJPY, USDCAD, USDCHF)
string WH_COTCode(bool &inverse)
{
   inverse = false;
   if(StringLen(WH_InpCOTCode) > 0) return WH_InpCOTCode;
   string s = WH_Letters6();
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
void WH_AddEv(int kind, int bar, int dir, double level)
{
   int n = ArraySize(WH_g_ev);
   if(n > 0 && WH_g_ev[n - 1].bar == bar && WH_g_ev[n - 1].kind == kind) return;
   ArrayResize(WH_g_ev, n + 1, 512);
   WH_g_ev[n].kind = kind; WH_g_ev[n].bar = bar; WH_g_ev[n].dir = dir; WH_g_ev[n].level = level;
   WH_g_ev[n].entry = WH_g_c[bar]; WH_g_ev[n].atr = WH_g_atr[bar]; WH_g_ev[n].result = 0; WH_g_ev[n].rbar = -1;
   WH_g_ev[n].pbar = -1; WH_g_ev[n].pprice = 0;
   if(dir == 1)  WH_BufBull[bar] = (kind == 0 || kind == 8) ? WH_g_l[bar] - 0.3 * WH_g_atr[bar] : WH_BufBull[bar];
   if(dir == -1) WH_BufBear[bar] = (kind == 1 || kind == 9) ? WH_g_h[bar] + 0.3 * WH_g_atr[bar] : WH_BufBear[bar];
}

void WH_UpdateEvents(int b)
{
   int n = ArraySize(WH_g_ev);
   for(int i = 0; i < n; i++)
   {
      if(WH_g_ev[i].result != 0 || WH_g_ev[i].bar >= b) continue;
      int d = WH_g_ev[i].dir;
      bool fail = (d == 1) ? (WH_g_c[b] < WH_g_ev[i].level) : (WH_g_c[b] > WH_g_ev[i].level);
      bool win  = (d == 1) ? (WH_g_h[b] >= WH_g_ev[i].entry + WH_InpFollowATR * WH_g_ev[i].atr)
                           : (WH_g_l[b] <= WH_g_ev[i].entry - WH_InpFollowATR * WH_g_ev[i].atr);
      if(fail)                                  { WH_g_ev[i].result = -1; WH_g_ev[i].rbar = b; }
      else if(win)                              { WH_g_ev[i].result = 1;  WH_g_ev[i].rbar = b; }
      else if(b - WH_g_ev[i].bar >= WH_InpEvalBars)   { WH_g_ev[i].result = 2;  WH_g_ev[i].rbar = b; }
   }
}

//==================================================================
// CLASSIFICATION (one closed bar)
//==================================================================
void WH_Classify(int i)
{
   if(WH_g_avgV[i] <= 0 || WH_g_avgR[i] <= 0) return;
   double rv  = (double)WH_g_v[i] / WH_g_avgV[i];
   double rng = WH_g_h[i] - WH_g_l[i];
   double sp  = rng / WH_g_avgR[i];
   double clv = (rng > 0) ? (WH_g_c[i] - WH_g_l[i]) / rng : 0.5;
   double hi10 = -DBL_MAX, lo10 = DBL_MAX;
   for(int k = WH_IMax(0, i - 10); k < i; k++) { hi10 = MathMax(hi10, WH_g_h[k]); lo10 = MathMin(lo10, WH_g_l[k]); }
   bool hiCtx = WH_g_h[i] >= hi10, loCtx = WH_g_l[i] <= lo10;

   // whale bubble
   if(rv >= WH_InpClimaxVol)
   {
      int n = ArraySize(WH_g_bub);
      ArrayResize(WH_g_bub, n + 1, 256);
      WH_g_bub[n].bar = i; WH_g_bub[n].rv = rv; WH_g_bub[n].sgn = (clv >= 0.5) ? 1 : -1;
   }

   // Wyckoff spring / upthrust (false break of a trading range with volume)
   double sup = DBL_MAX, res = -DBL_MAX;
   for(int k = WH_IMax(0, i - WH_InpRangeLen); k < i; k++) { sup = MathMin(sup, WH_g_l[k]); res = MathMax(res, WH_g_h[k]); }
   bool rangeOK = (res - sup) <= WH_InpRangeATR * WH_g_atr[i];
   if(rangeOK && rv >= WH_InpSpringVol)
   {
      if(WH_g_l[i] < sup && WH_g_c[i] > sup) WH_AddEv(0, i, 1, WH_g_l[i]);
      if(WH_g_h[i] > res && WH_g_c[i] < res) WH_AddEv(1, i, -1, WH_g_h[i]);
   }

   // VSA
   if(rv >= WH_InpClimaxVol && sp >= WH_InpWideSpread)
   {
      if(loCtx) WH_AddEv(2, i, 1, WH_g_l[i]);        // selling climax at lows
      else if(hiCtx) WH_AddEv(3, i, -1, WH_g_h[i]);  // buying climax at highs
   }
   else if(rv >= WH_InpHighVol && sp <= WH_InpNarrowSpread)
   {
      int d = 0;
      if(loCtx) d = 1; else if(hiCtx) d = -1;
      else if(clv > 0.65) d = 1; else if(clv < 0.35) d = -1;
      if(d == 1)  WH_AddEv(4, i, 1, WH_g_l[i]);
      if(d == -1) WH_AddEv(5, i, -1, WH_g_h[i]);
   }
   else if(rv <= WH_InpLowVol && sp <= WH_InpNarrowSpread && i >= 21)
   {
      bool trendUp = WH_g_c[i] > WH_g_c[i - 20], trendDn = WH_g_c[i] < WH_g_c[i - 20];
      if(WH_g_c[i] > WH_g_c[i - 1] && trendUp) WH_AddEv(7, i, -1, WH_g_h[i]);  // no demand
      if(WH_g_c[i] < WH_g_c[i - 1] && trendDn) WH_AddEv(6, i, 1, WH_g_l[i]);   // no supply
   }
}

bool WH_PivotAt(int p, int len, bool high)
{
   if(p - len < 0 || p + len >= WH_g_total) return false;
   for(int k = 1; k <= len; k++)
   {
      if(high) { if(WH_g_h[p - k] >= WH_g_h[p] || WH_g_h[p + k] > WH_g_h[p]) return false; }
      else     { if(WH_g_l[p - k] <= WH_g_l[p] || WH_g_l[p + k] < WH_g_l[p]) return false; }
   }
   return true;
}

//==================================================================
// VWAP / AVWAP
//==================================================================
long WH_ResetKey(datetime t)
{
   MqlDateTime d;
   TimeToStruct(t, d);
   if(PeriodSeconds() >= PeriodSeconds(PERIOD_D1)) return (long)d.year * 100 + d.mon;   // monthly VWAP on D1+
   return (long)d.year * 1000 + d.day_of_year;                                          // daily VWAP
}

void WH_ComputeVWAP(int from)
{
   double sv = 0, spv = 0, spv2 = 0;
   long key = -1;
   for(int i = from; i < WH_g_total; i++)
   {
      long k = WH_ResetKey(WH_g_t[i]);
      bool newSess = (k != key);
      if(newSess) { key = k; sv = 0; spv = 0; spv2 = 0; }
      double tp = (WH_g_h[i] + WH_g_l[i] + WH_g_c[i]) / 3.0;
      double w  = MathMax(1.0, (double)WH_g_v[i]);
      sv += w; spv += w * tp; spv2 += w * tp * tp;
      double vw = spv / sv;
      double sd = MathSqrt(MathMax(0.0, spv2 / sv - vw * vw));
      WH_BufVW[i] = vw; WH_BufU1[i] = vw + sd; WH_BufD1[i] = vw - sd; WH_BufU2[i] = vw + 2 * sd; WH_BufD2[i] = vw - 2 * sd;
      if(newSess && i > from)   // gap between sessions instead of a vertical jump
      { WH_BufVW[i] = EMPTY_VALUE; WH_BufU1[i] = EMPTY_VALUE; WH_BufD1[i] = EMPTY_VALUE; WH_BufU2[i] = EMPTY_VALUE; WH_BufD2[i] = EMPTY_VALUE; }
   }
}

void WH_AnchoredVWAP(int anchor, double &buf[])
{
   if(anchor < 0 || anchor >= WH_g_total) return;
   double sv = 0, spv = 0;
   for(int i = anchor; i < WH_g_total; i++)
   {
      double tp = (WH_g_h[i] + WH_g_l[i] + WH_g_c[i]) / 3.0;
      double w  = MathMax(1.0, (double)WH_g_v[i]);
      sv += w; spv += w * tp;
      buf[i] = spv / sv;
   }
}

int WH_BarOfTime(datetime t)
{
   if(t <= 0 || WH_g_total == 0 || t < WH_g_t[0]) return -1;
   int lo = 0, hi = WH_g_total - 1;
   while(lo < hi)
   {
      int mid = (lo + hi) / 2;
      if(WH_g_t[mid] < t) lo = mid + 1; else hi = mid;
   }
   return lo;
}

void WH_ComputeManualAVWAP()
{
   ArrayInitialize(WH_BufAM, EMPTY_VALUE);
   int a = WH_BarOfTime(WH_g_manAnchor);
   if(a >= 0) WH_AnchoredVWAP(a, WH_BufAM);
}

//==================================================================
// NAKED POC (previous days) / SMART MONEY INDEX
//==================================================================
void WH_ComputeNPOC()
{
   ArrayResize(WH_g_np, 0);
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_M5, 0, WH_InpNPOCDays * 288 + 400, r);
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
            b1 = WH_IMax(0, WH_IMin(bins - 1, b1)); b2 = WH_IMax(0, WH_IMin(bins - 1, b2));
            double per = (double)r[k].tick_volume / (b2 - b1 + 1);
            for(int b = b1; b <= b2; b++) vol[b] += per;
         }
         int pb = ArrayMaximum(vol);
         double poc = lo + (pb + 0.5) * bw;
         bool touched = false;
         for(int k = j; k < n; k++) if(r[k].low <= poc && r[k].high >= poc) { touched = true; break; }
         if(!touched)
         {
            int m = ArraySize(WH_g_np);
            ArrayResize(WH_g_np, m + 1);
            WH_g_np[m].t0 = r[i].time; WH_g_np[m].poc = poc;
         }
      }
      i = j;
   }
}

void WH_ComputeSMI()
{
   WH_g_smiOk = false;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_H1, 0, WH_InpSMIDays * 24 + 48, r);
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
   WH_g_smi = hist[m - 1];
   WH_g_smiChg = hist[m - 1] - hist[m - 11];
   WH_g_pxChg10 = cls[m - 1] - cls[m - 11];
   WH_g_smiOk = true;
}

//==================================================================
// EXTERNAL FILES
//==================================================================
void WH_LoadCOT()
{
   WH_g_cotOk = false;
   WH_g_cotCode = WH_COTCode(WH_g_cotInv);
   if(WH_g_cotCode == "") return;
   string fn = "OFLM\\COT_" + WH_g_cotCode + ".csv";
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
   WH_g_cotNet = net[0];
   WH_g_cotChg = net[0] - net[1];
   WH_g_cotIdx = (mx > mn) ? 100.0 * (net[0] - mn) / (mx - mn) : 50.0;
   WH_g_cotDate = firstDate;
   WH_g_cotOk = true;
}

void WH_LoadMyfx()
{
   WH_g_mfOk = false;
   string fn = "OFLM\\MYFX_" + WH_MyfxName() + ".csv";
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return;
   WH_g_mfTime  = (datetime)(long)FileReadNumber(h);
   WH_g_mfLong  = FileReadNumber(h);
   WH_g_mfShort = FileReadNumber(h);
   WH_g_mfAvgL  = FileReadNumber(h);
   WH_g_mfAvgS  = FileReadNumber(h);
   WH_g_mfPosL  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   WH_g_mfPosS  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   WH_g_mfVolL  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   WH_g_mfVolS  = (FileIsLineEnding(h) || FileIsEnding(h)) ? 0.0 : FileReadNumber(h);
   FileClose(h);
   WH_g_mfOk = (WH_g_mfLong + WH_g_mfShort > 0);
}

void WH_LoadPositionBook()
{
   WH_g_pbOk = false;
   string fn = "OFLM\\" + WH_OandaInst() + "_positionbook.csv";
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int h = FileOpen(fn, FILE_READ | FILE_CSV | FILE_COMMON | FILE_ANSI, ',');
   if(h == INVALID_HANDLE) return;
   WH_g_pbTime = (datetime)(long)FileReadNumber(h);
   double ref = FileReadNumber(h);
   FileReadNumber(h);
   WH_g_pbLong = 0; WH_g_pbShort = 0; WH_g_pbLongAbove = 0; WH_g_pbShortBelow = 0;
   while(!FileIsEnding(h))
   {
      double p = FileReadNumber(h), lp = FileReadNumber(h), sp = FileReadNumber(h);
      if(p <= 0) continue;
      WH_g_pbLong += lp; WH_g_pbShort += sp;
      if(p > ref) WH_g_pbLongAbove += lp;      // longs entered above price = underwater (trapped buyers)
      if(p < ref) WH_g_pbShortBelow += sp;     // shorts entered below price = trapped sellers
   }
   FileClose(h);
   WH_g_pbOk = (WH_g_pbLong + WH_g_pbShort > 0);
}

//==================================================================
// COMPUTE
//==================================================================
void WH_Compute()
{
   int last = WH_g_total - 2;
   WH_g_start = WH_IMax(WH_InpVolLen + WH_InpRangeLen + 5, WH_g_total - WH_IMax(WH_InpBars, 50));
   int a0 = WH_IMax(1, WH_g_start - 60);
   ArrayResize(WH_g_atr, WH_g_total); ArrayResize(WH_g_avgV, WH_g_total); ArrayResize(WH_g_avgR, WH_g_total);
   ArrayResize(WH_g_cvd, WH_g_total); ArrayResize(WH_g_obv, WH_g_total); ArrayResize(WH_g_ad, WH_g_total);
   ArrayInitialize(WH_g_avgV, 0); ArrayInitialize(WH_g_avgR, 0);
   double atr = WH_g_h[a0] - WH_g_l[a0];
   for(int i = a0; i < WH_g_total; i++)
   {
      double tr = MathMax(WH_g_h[i] - WH_g_l[i], MathMax(MathAbs(WH_g_h[i] - WH_g_c[i - 1]), MathAbs(WH_g_l[i] - WH_g_c[i - 1])));
      atr = (i == a0) ? tr : (atr * 13.0 + tr) / 14.0;
      WH_g_atr[i] = MathMax(atr, _Point);
      if(i >= WH_InpVolLen)
      {
         double sv = 0, sr = 0;
         for(int k = i - WH_InpVolLen; k < i; k++) { sv += (double)WH_g_v[k]; sr += WH_g_h[k] - WH_g_l[k]; }
         WH_g_avgV[i] = sv / WH_InpVolLen; WH_g_avgR[i] = sr / WH_InpVolLen;
      }
   }
   for(int i = 0; i < a0; i++) WH_g_atr[i] = WH_g_atr[a0];

   ArrayInitialize(WH_BufBull, EMPTY_VALUE); ArrayInitialize(WH_BufBear, EMPTY_VALUE);
   ArrayInitialize(WH_BufVW, EMPTY_VALUE);   ArrayInitialize(WH_BufU1, EMPTY_VALUE); ArrayInitialize(WH_BufD1, EMPTY_VALUE);
   ArrayInitialize(WH_BufU2, EMPTY_VALUE);   ArrayInitialize(WH_BufD2, EMPTY_VALUE);
   ArrayInitialize(WH_BufAL, EMPTY_VALUE);   ArrayInitialize(WH_BufAH, EMPTY_VALUE); ArrayInitialize(WH_BufCVD, EMPTY_VALUE);
   ArrayResize(WH_g_ev, 0); ArrayResize(WH_g_bub, 0);
   ArrayResize(WH_g_divA, 0); ArrayResize(WH_g_divB, 0); ArrayResize(WH_g_divD, 0);

   double cvd = 0, obv = 0, ad = 0;
   int lastPL = -1, lastPH = -1;
   int P = WH_InpDivPivot;
   for(int i = WH_g_start; i <= last; i++)
   {
      WH_UpdateEvents(i);
      double rng = WH_g_h[i] - WH_g_l[i];
      double clv = (rng > 0) ? (WH_g_c[i] - WH_g_l[i]) / rng : 0.5;
      cvd += (double)WH_g_v[i] * (2 * clv - 1);
      obv += (WH_g_c[i] > WH_g_c[i - 1]) ? (double)WH_g_v[i] : (WH_g_c[i] < WH_g_c[i - 1] ? -(double)WH_g_v[i] : 0);
      ad  += (rng > 0) ? (double)WH_g_v[i] * ((WH_g_c[i] - WH_g_l[i]) - (WH_g_h[i] - WH_g_c[i])) / rng : 0;
      WH_g_cvd[i] = cvd; WH_g_obv[i] = obv; WH_g_ad[i] = ad;
      WH_BufCVD[i] = cvd;
      WH_Classify(i);

      // CVD divergence at confirmed pivots
      int p = i - P;
      if(p > WH_g_start + P)
      {
         if(WH_PivotAt(p, P, false))
         {
            if(lastPL >= 0 && WH_g_l[p] < WH_g_l[lastPL] && WH_g_cvd[p] > WH_g_cvd[lastPL])
            {
               WH_AddEv(8, i, 1, WH_g_l[p]);
               int m = ArraySize(WH_g_divA); ArrayResize(WH_g_divA, m + 1); ArrayResize(WH_g_divB, m + 1); ArrayResize(WH_g_divD, m + 1);
               WH_g_divA[m] = lastPL; WH_g_divB[m] = p; WH_g_divD[m] = 1;
            }
            lastPL = p;
         }
         if(WH_PivotAt(p, P, true))
         {
            if(lastPH >= 0 && WH_g_h[p] > WH_g_h[lastPH] && WH_g_cvd[p] < WH_g_cvd[lastPH])
            {
               WH_AddEv(9, i, -1, WH_g_h[p]);
               int m = ArraySize(WH_g_divA); ArrayResize(WH_g_divA, m + 1); ArrayResize(WH_g_divB, m + 1); ArrayResize(WH_g_divD, m + 1);
               WH_g_divA[m] = lastPH; WH_g_divB[m] = p; WH_g_divD[m] = -1;
            }
            lastPH = p;
         }
      }
   }

   // VWAP + anchored VWAPs
   WH_ComputeVWAP(WH_g_start);
   WH_g_alBar = -1; WH_g_ahBar = -1;
   for(int p = last - WH_InpAVWAPPivot; p > WH_g_start + WH_InpAVWAPPivot; p--)
   {
      if(WH_g_alBar < 0 && WH_PivotAt(p, WH_InpAVWAPPivot, false)) WH_g_alBar = p;
      if(WH_g_ahBar < 0 && WH_PivotAt(p, WH_InpAVWAPPivot, true))  WH_g_ahBar = p;
      if(WH_g_alBar >= 0 && WH_g_ahBar >= 0) break;
   }
   WH_AnchoredVWAP(WH_g_alBar, WH_BufAL);
   WH_AnchoredVWAP(WH_g_ahBar, WH_BufAH);
   WH_ComputeManualAVWAP();

   // money flow readings
   double mfv = 0, vs = 0;
   for(int i = WH_IMax(WH_g_start, last - 19); i <= last; i++)
   {
      double rng = WH_g_h[i] - WH_g_l[i];
      if(rng > 0) mfv += (double)WH_g_v[i] * ((WH_g_c[i] - WH_g_l[i]) - (WH_g_h[i] - WH_g_c[i])) / rng;
      vs += (double)WH_g_v[i];
   }
   WH_g_cmf = (vs > 0) ? mfv / vs : 0;
   int b20 = WH_IMax(WH_g_start, last - 20);
   double dp = WH_g_c[last] - WH_g_c[b20];
   WH_g_obvDiv = 0; WH_g_adDiv = 0;
   if(dp > 0 && WH_g_obv[last] < WH_g_obv[b20]) WH_g_obvDiv = -1;
   if(dp < 0 && WH_g_obv[last] > WH_g_obv[b20]) WH_g_obvDiv = 1;
   if(dp > 0 && WH_g_ad[last] < WH_g_ad[b20])   WH_g_adDiv = -1;
   if(dp < 0 && WH_g_ad[last] > WH_g_ad[b20])   WH_g_adDiv = 1;

   // trading range (Wyckoff)
   WH_g_trHas = 0;
   double hi = -DBL_MAX, lo = DBL_MAX;
   for(int i = WH_IMax(WH_g_start, last - WH_InpRangeLen + 1); i <= last; i++) { hi = MathMax(hi, WH_g_h[i]); lo = MathMin(lo, WH_g_l[i]); }
   if(hi - lo <= WH_InpRangeATR * 0.75 * WH_g_atr[last])
   {
      WH_g_trHas = 1; WH_g_trH = hi; WH_g_trL = lo; WH_g_trB = WH_IMax(WH_g_start, last - WH_InpRangeLen + 1);
      int pb = WH_IMax(0, WH_g_trB - 50);
      int spr = 0, upt = 0;
      for(int k = ArraySize(WH_g_ev) - 1; k >= 0 && WH_g_ev[k].bar >= WH_g_trB; k--)
      {
         if(WH_g_ev[k].kind == 0) spr++;
         if(WH_g_ev[k].kind == 1) upt++;
      }
      if(WH_g_c[WH_g_trB] < WH_g_c[pb]) WH_g_trPhase = (spr > 0) ? "ACCUMULATION (spring seen)" : "ACCUMULATION ?";
      else                     WH_g_trPhase = (upt > 0) ? "DISTRIBUTION (upthrust seen)" : "DISTRIBUTION ?";
   }

   WH_ComputeNPOC();
   WH_ComputeSMI();
   WH_LoadCOT(); WH_LoadMyfx(); WH_LoadPositionBook();
   WH_ComputeStatsScore();
}

void WH_ComputeStatsScore()
{
   for(int k = 0; k < WH_NK; k++) { WH_st_s[k] = 0; WH_st_f[k] = 0; }
   int n = ArraySize(WH_g_ev);
   double sum = 0;
   int last = WH_g_total - 2;
   for(int i = 0; i < n; i++)
   {
      if(WH_g_ev[i].result == 1)  WH_st_s[WH_g_ev[i].kind]++;
      if(WH_g_ev[i].result == -1) WH_st_f[WH_g_ev[i].kind]++;
      int age = last - WH_g_ev[i].bar;
      if(age <= 30 && WH_g_ev[i].result != -1) sum += WH_g_kW[WH_g_ev[i].kind] * MathExp(-age / 15.0);
   }
   double px = WH_g_c[WH_g_total - 1];
   int lb = WH_g_total - 1;
   if(WH_BufVW[lb] != EMPTY_VALUE) sum += (px > WH_BufVW[lb]) ? 1 : -1;
   if(WH_g_alBar >= 0 && WH_BufAL[lb] != EMPTY_VALUE) sum += (px > WH_BufAL[lb]) ? 1 : -1;
   if(WH_g_ahBar >= 0 && WH_BufAH[lb] != EMPTY_VALUE) sum += (px > WH_BufAH[lb]) ? 1 : -1;
   sum += (WH_g_cmf > 0.05) ? 1 : (WH_g_cmf < -0.05 ? -1 : 0);
   if(WH_g_smiOk) sum += (WH_g_smiChg > 0) ? 1 : -1;
   if(WH_g_cotOk)
   {
      double c = (WH_g_cotIdx >= 60) ? 1 : (WH_g_cotIdx <= 40 ? -1 : 0);
      if(WH_g_cotChg != 0) c += (WH_g_cotChg > 0) ? 0.5 : -0.5;
      sum += WH_g_cotInv ? -c : c;
   }
   if(WH_g_mfOk)
   {
      if(WH_g_mfLong >= 60) sum -= 1.5;      // contrarian: crowd long
      if(WH_g_mfShort >= 60) sum += 1.5;
   }
   if(WH_g_pbOk)
   {
      double tot = WH_g_pbLong + WH_g_pbShort;
      if(WH_g_pbLong / tot >= 0.6) sum -= 1;
      if(WH_g_pbShort / tot >= 0.6) sum += 1;
   }
   WH_g_score = 100.0 * MathTanh(sum / 6.0);
}

//==================================================================
// DRAWING
//==================================================================
void WH_DrawAll()
{
   ObjectsDeleteAll(0, WH_PFX + "o");
   WH_g_obj = 0;
   if(WH_g_total < 50) return;
   int from = WH_IMax(WH_g_start, WH_g_total - WH_InpDrawBars);
   PlotIndexSetInteger(WH_BUF0 + 0, PLOT_DRAW_TYPE, WH_On(WH_T_WYK) || WH_On(WH_T_DIV) ? DRAW_ARROW : DRAW_NONE);
   PlotIndexSetInteger(WH_BUF0 + 1, PLOT_DRAW_TYPE, WH_On(WH_T_WYK) || WH_On(WH_T_DIV) ? DRAW_ARROW : DRAW_NONE);
   PlotIndexSetInteger(WH_BUF0 + 2, PLOT_DRAW_TYPE, WH_On(WH_T_VWAP) ? DRAW_LINE : DRAW_NONE);
   for(int k = 3; k <= 6; k++) PlotIndexSetInteger(WH_BUF0 + k, PLOT_DRAW_TYPE, WH_On(WH_T_BAND) ? DRAW_LINE : DRAW_NONE);
   PlotIndexSetInteger(WH_BUF0 + 7, PLOT_DRAW_TYPE, WH_On(WH_T_AVA) ? DRAW_LINE : DRAW_NONE);
   PlotIndexSetInteger(WH_BUF0 + 8, PLOT_DRAW_TYPE, WH_On(WH_T_AVA) ? DRAW_LINE : DRAW_NONE);
   PlotIndexSetInteger(WH_BUF0 + 9, PLOT_DRAW_TYPE, WH_On(WH_T_AVM) ? DRAW_LINE : DRAW_NONE);

   // whale bubbles
   if(WH_On(WH_T_BUB))
   {
      for(int i = 0; i < ArraySize(WH_g_bub); i++)
      {
         int b = WH_g_bub[i].bar;
         if(b < from) continue;
         int sz = (int)MathMin(26, 8 + (WH_g_bub[i].rv - WH_InpClimaxVol) * 4);
         color c = (WH_g_bub[i].sgn > 0) ? WH_InpBullColor : WH_InpBearColor;
         WH_Txt(WH_g_t[b], (WH_g_h[b] + WH_g_l[b]) / 2.0, WH_SYM_DOT, WH_Blend(c, 0.75), sz, ANCHOR_CENTER);
         WH_Txt(WH_g_t[b], WH_g_bub[i].sgn > 0 ? WH_g_l[b] : WH_g_h[b], DoubleToString(WH_g_bub[i].rv, 1) + "x", c, 6,
             WH_g_bub[i].sgn > 0 ? ANCHOR_UPPER : ANCHOR_LOWER);
      }
   }

   // events
   for(int i = 0; i < ArraySize(WH_g_ev); i++)
   {
      WH_SEv e = WH_g_ev[i];
      if(e.bar < from) continue;
      bool isW = (e.kind <= 1), isV = (e.kind >= 2 && e.kind <= 7), isD = (e.kind >= 8);
      if((isW && !WH_On(WH_T_WYK)) || (isV && !WH_On(WH_T_VSA)) || (isD && !WH_On(WH_T_DIV))) continue;
      color c = (e.result == -1) ? WH_InpNeutral : (e.dir == 1 ? WH_InpBullColor : WH_InpBearColor);
      string mk = (e.result == 1) ? " " + WH_SYM_OK : (e.result == -1 ? " " + WH_SYM_X : "");
      int sz = isW ? 8 : 6;
      double off = 0.5 * WH_g_atr[e.bar];
      WH_Txt(WH_g_t[e.bar], e.dir == 1 ? WH_g_l[e.bar] - off : WH_g_h[e.bar] + off, WH_g_kShort[e.kind] + mk, c, sz,
          e.dir == 1 ? ANCHOR_UPPER : ANCHOR_LOWER);
   }
   if(WH_On(WH_T_DIV))
   {
      for(int i = 0; i < ArraySize(WH_g_divA); i++)
      {
         if(WH_g_divB[i] < from) continue;
         bool bull = (WH_g_divD[i] == 1);
         WH_TL(WH_g_t[WH_g_divA[i]], bull ? WH_g_l[WH_g_divA[i]] : WH_g_h[WH_g_divA[i]], WH_g_t[WH_g_divB[i]], bull ? WH_g_l[WH_g_divB[i]] : WH_g_h[WH_g_divB[i]],
            bull ? WH_InpBullColor : WH_InpBearColor, STYLE_SOLID, 2);
      }
   }

   // trading range box
   if(WH_On(WH_T_TR) && WH_g_trHas)
   {
      color c = (StringFind(WH_g_trPhase, "ACCUM") == 0) ? WH_InpBullColor : WH_InpBearColor;
      WH_Box(WH_g_t[WH_g_trB], WH_g_trH, WH_FT(3), WH_g_trL, WH_Blend(c, 0.6), false);
      WH_Txt(WH_g_t[WH_g_trB], WH_g_trH, "WYCKOFF RANGE: " + WH_g_trPhase, c, 7, ANCHOR_LEFT_LOWER);
   }

   // naked POCs
   if(WH_On(WH_T_NPOC))
   {
      for(int i = 0; i < ArraySize(WH_g_np); i++)
      {
         WH_TL(WH_g_np[i].t0, WH_g_np[i].poc, WH_FT(10), WH_g_np[i].poc, WH_InpPOCColor, STYLE_DASHDOT, 1);
         WH_Txt(WH_FT(10), WH_g_np[i].poc, "nPOC " + TimeToString(WH_g_np[i].t0, TIME_DATE) + "  " + WH_Px(WH_g_np[i].poc), WH_InpPOCColor, 7, ANCHOR_LEFT);
      }
   }

   // retail average entry prices (Myfxbook)
   if(WH_On(WH_T_RET) && WH_g_mfOk)
   {
      datetime t1 = WH_g_t[WH_IMax(WH_g_start, WH_g_total - 80)];
      if(WH_g_mfAvgL > 0)
      {
         WH_TL(t1, WH_g_mfAvgL, WH_FT(10), WH_g_mfAvgL, WH_InpBullColor, STYLE_DASH, 1);
         WH_Txt(WH_FT(10), WH_g_mfAvgL, "Retail avg LONG " + WH_Px(WH_g_mfAvgL) + "  (" + DoubleToString(WH_g_mfLong, 0) + "% long)", WH_InpBullColor, 7, ANCHOR_LEFT);
      }
      if(WH_g_mfAvgS > 0)
      {
         WH_TL(t1, WH_g_mfAvgS, WH_FT(10), WH_g_mfAvgS, WH_InpBearColor, STYLE_DASH, 1);
         WH_Txt(WH_FT(10), WH_g_mfAvgS, "Retail avg SHORT " + WH_Px(WH_g_mfAvgS) + "  (" + DoubleToString(WH_g_mfShort, 0) + "% short)", WH_InpBearColor, 7, ANCHOR_LEFT);
      }
   }

   // anchored VWAP labels
   int lb = WH_g_total - 1;
   if(WH_On(WH_T_AVA))
   {
      if(WH_g_alBar >= 0) WH_Txt(WH_FT(1), WH_BufAL[lb], "AVWAP (swing low)", WH_InpBullColor, 7, ANCHOR_LEFT);
      if(WH_g_ahBar >= 0) WH_Txt(WH_FT(1), WH_BufAH[lb], "AVWAP (swing high)", WH_InpBearColor, 7, ANCHOR_LEFT);
   }
   if(WH_On(WH_T_AVM) && WH_BufAM[lb] != EMPTY_VALUE) WH_Txt(WH_FT(1), WH_BufAM[lb], "AVWAP (manual)", clrAqua, 7, ANCHOR_LEFT);
   if(WH_On(WH_T_VWAP) && WH_BufVW[lb] != EMPTY_VALUE) WH_Txt(WH_FT(1), WH_BufVW[lb], "VWAP", clrGold, 7, ANCHOR_LEFT);
   // keep buttons and panel above the freshly drawn chart objects
   ObjectsDeleteAll(0, WH_PFX + "D_");
   WH_g_prevRows = 0;
   ObjectsDeleteAll(0, WH_PFX + "B_");
   WH_DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string WH_GVName(string k) { return WH_PFX + "v3_" + IntegerToString(ChartID()) + "_" + k; }

void WH_LoadStates()
{
   for(int i = 0; i < WH_NB; i++)
   {
      string n = WH_GVName(IntegerToString(i));
      WH_g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : (i != WH_T_SET && i != WH_T_BAND);
   }
   WH_g_on[WH_T_SET] = false;
   string a = WH_GVName("anchor");
   WH_g_manAnchor = GlobalVariableCheck(a) ? (datetime)(long)GlobalVariableGet(a) : 0;
}

void WH_SaveStates()
{
   for(int i = 0; i < WH_NB; i++) GlobalVariableSet(WH_GVName(IntegerToString(i)), WH_g_on[i] ? 1.0 : 0.0);
   GlobalVariableSet(WH_GVName("anchor"), (double)(long)WH_g_manAnchor);
}


// split long values onto extra lines so the panel can stay narrow
void WH_WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[]; int t[];
   int n = 0;
   for(int i = 0; i < WH_g_dn; i++)
   {
      string key = WH_g_dk[i], val = WH_g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (WH_g_dt[i] == 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1); ArrayResize(t, n + 1);
         k[n] = key; v[n] = part; c[n] = WH_g_dc[i]; t[n] = WH_g_dt[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(WH_g_dk, n); ArrayResize(WH_g_dv, n); ArrayResize(WH_g_dc, n); ArrayResize(WH_g_dt, n);
   for(int i = 0; i < n; i++) { WH_g_dk[i] = k[i]; WH_g_dv[i] = v[i]; WH_g_dc[i] = c[i]; WH_g_dt[i] = t[i]; }
   WH_g_dn = n;
}

int WH_PanelX() { return WH_IMax(0, (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - WH_InpPanelW - 10); }

void WH_DrawButtons()
{
   int h = 18, gap = 2;
   int perRow = WH_InpPanelRight ? WH_IMax(1, WH_InpBtnCols) : 7;
   int w  = WH_InpPanelRight ? (WH_InpPanelW - gap * (perRow - 1)) / perRow : 74;
   int x0 = WH_InpPanelRight ? WH_PanelX() : WH_InpBtnX;
   int y0 = WH_InpPanelRight ? WH_InpPanelY : WH_InpBtnY;
   for(int i = 0; i < WH_NB; i++)
   {
      string n = WH_PFX + "B_" + IntegerToString(i);
      if(!WH_BtnShown(i)) { ObjectDelete(0, n); continue; }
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
      string t = WH_g_btnTxt[i];
      if(i == WH_T_SET) t = WH_g_armed ? "CLICK CANDLE..." : "SET ANCHOR";
      ObjectSetString(0, n, OBJPROP_TEXT, t);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, WH_g_btnTip[i]);
      color bg = WH_g_on[i] ? C'70,40,120' : C'45,45,55';
      if(i == WH_T_SET) bg = WH_g_armed ? C'150,90,0' : C'30,60,110';
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
      ObjectSetInteger(0, n, OBJPROP_COLOR, (WH_g_on[i] || i == WH_T_SET) ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void WH_AddRow(string k, string v, color c, int type)
{
   ArrayResize(WH_g_dk, WH_g_dn + 1); ArrayResize(WH_g_dv, WH_g_dn + 1); ArrayResize(WH_g_dc, WH_g_dn + 1); ArrayResize(WH_g_dt, WH_g_dn + 1);
   WH_g_dk[WH_g_dn] = k; WH_g_dv[WH_g_dn] = v; WH_g_dc[WH_g_dn] = c; WH_g_dt[WH_g_dn] = type; WH_g_dn++;
}

void WH_Lbl(string n, int x, int y, string txt, color c, int sz)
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

string WH_StatStr(int s, int f, color &c)
{
   int t = s + f;
   if(t == 0) { c = WH_InpNeutral; return "no data yet"; }
   double p = 100.0 * s / t;
   c = (p >= 60) ? WH_InpBullColor : (p < 40 ? WH_InpBearColor : clrKhaki);
   return StringFormat("%3d %s %3d %s  %5.1f%%", s, WH_SYM_OK, f, WH_SYM_X, p);
}

void WH_DrawPanel(double px)
{
   if(!WH_On(WH_T_PANEL) || WH_g_total < 50 || !WH_BtnShown(0))
   {
      ObjectsDeleteAll(0, WH_PFX + "D_");
      WH_g_prevRows = 0;
      return;
   }
   WH_g_dn = 0;
   color txt = C'200,205,215', acc = clrGold, cc = clrNONE;
   WH_AddRow("SMART MONEY / WHALE DETECTOR", "", acc, 1);

   string bar = "";
   int filled = (int)MathRound(MathAbs(WH_g_score) / 10.0);
   for(int i = 0; i < 10; i++) bar += (i < filled) ? ShortToString(0x25A0) : ShortToString(0x25A1);
   color sc = (WH_g_score > 15) ? WH_InpBullColor : (WH_g_score < -15 ? WH_InpBearColor : clrKhaki);
   string side = (WH_g_score > 15) ? "WHALES BUYING " + WH_SYM_UP : (WH_g_score < -15 ? "WHALES SELLING " + WH_SYM_DN : "NO CLEAR SIDE");
   WH_AddRow("Whale Score", StringFormat("%+.0f  %s  %s", WH_g_score, bar, side), sc, 0);

   // last whale bar
   int nb = ArraySize(WH_g_bub);
   if(nb > 0)
      WH_AddRow("Last whale bar", DoubleToString(WH_g_bub[nb - 1].rv, 1) + "x vol  " + IntegerToString(WH_g_total - 2 - WH_g_bub[nb - 1].bar) + " bars ago  " +
             (WH_g_bub[nb - 1].sgn > 0 ? "(buyers)" : "(sellers)"), WH_g_bub[nb - 1].sgn > 0 ? WH_InpBullColor : WH_InpBearColor, 0);
   int ne = ArraySize(WH_g_ev);
   if(ne > 0)
   {
      WH_SEv e = WH_g_ev[ne - 1];
      WH_AddRow("Last signal", WH_g_kName[e.kind] + "  " + IntegerToString(WH_g_total - 2 - e.bar) + " bars ago  " +
             (e.result == 1 ? WH_SYM_OK : (e.result == -1 ? WH_SYM_X : "...")), e.dir == 1 ? WH_InpBullColor : WH_InpBearColor, 0);
   }

   WH_AddRow("PRICE vs INSTITUTIONAL AVERAGES", "", acc, 2);
   int lb = WH_g_total - 1;
   if(WH_BufVW[lb] != EMPTY_VALUE)
      WH_AddRow("Session VWAP", WH_Px(WH_BufVW[lb]) + (px > WH_BufVW[lb] ? "  ABOVE" : "  BELOW"), px > WH_BufVW[lb] ? WH_InpBullColor : WH_InpBearColor, 0);
   if(WH_g_alBar >= 0) WH_AddRow("AVWAP swing low", WH_Px(WH_BufAL[lb]) + (px > WH_BufAL[lb] ? "  holding" : "  LOST"), px > WH_BufAL[lb] ? WH_InpBullColor : WH_InpBearColor, 0);
   if(WH_g_ahBar >= 0) WH_AddRow("AVWAP swing high", WH_Px(WH_BufAH[lb]) + (px > WH_BufAH[lb] ? "  RECLAIMED" : "  below"), px > WH_BufAH[lb] ? WH_InpBullColor : WH_InpBearColor, 0);
   if(WH_BufAM[lb] != EMPTY_VALUE) WH_AddRow("AVWAP manual", WH_Px(WH_BufAM[lb]), clrAqua, 0);
   double up = DBL_MAX, dn = -DBL_MAX;
   for(int i = 0; i < ArraySize(WH_g_np); i++)
   {
      if(WH_g_np[i].poc > px && WH_g_np[i].poc < up) up = WH_g_np[i].poc;
      if(WH_g_np[i].poc < px && WH_g_np[i].poc > dn) dn = WH_g_np[i].poc;
   }
   WH_AddRow("Naked POC up/dn", (up < DBL_MAX ? WH_Px(up) : "-") + " / " + (dn > -DBL_MAX ? WH_Px(dn) : "-"), WH_InpPOCColor, 0);

   WH_AddRow("MONEY FLOW", "", acc, 2);
   WH_AddRow("Chaikin MF (20)", StringFormat("%+.3f", WH_g_cmf), WH_g_cmf > 0.05 ? WH_InpBullColor : (WH_g_cmf < -0.05 ? WH_InpBearColor : txt), 0);
   WH_AddRow("OBV vs price", WH_g_obvDiv == 1 ? "BULL divergence (hidden buying)" : (WH_g_obvDiv == -1 ? "BEAR divergence (hidden selling)" : "confirming"),
          WH_g_obvDiv == 1 ? WH_InpBullColor : (WH_g_obvDiv == -1 ? WH_InpBearColor : txt), 0);
   WH_AddRow("A/D vs price", WH_g_adDiv == 1 ? "BULL divergence" : (WH_g_adDiv == -1 ? "BEAR divergence" : "confirming"),
          WH_g_adDiv == 1 ? WH_InpBullColor : (WH_g_adDiv == -1 ? WH_InpBearColor : txt), 0);
   if(WH_g_smiOk)
   {
      string s = (WH_g_smiChg > 0) ? "rising" : "falling";
      if(WH_g_smiChg > 0 && WH_g_pxChg10 < 0) s += " - BULL div (smart money buying dip)";
      if(WH_g_smiChg < 0 && WH_g_pxChg10 > 0) s += " - BEAR div (smart money selling rally)";
      WH_AddRow("Smart Money Index", s, WH_g_smiChg > 0 ? WH_InpBullColor : WH_InpBearColor, 0);
   }
   if(WH_g_trHas) WH_AddRow("Wyckoff range", WH_g_trPhase, StringFind(WH_g_trPhase, "ACCUM") == 0 ? WH_InpBullColor : WH_InpBearColor, 0);

   WH_AddRow("POSITIONING (external data)", "", acc, 2);
   if(WH_g_cotOk)
   {
      string bias = (WH_g_cotIdx >= 80) ? "crowded long" : (WH_g_cotIdx <= 20 ? "crowded short" : "neutral");
      WH_AddRow("COT " + WH_g_cotCode + (WH_g_cotInv ? " (inv)" : ""), StringFormat("net %+.0f  dW %+.0f  idx %.0f %s", WH_g_cotNet, WH_g_cotChg, WH_g_cotIdx, bias), txt, 0);
      WH_AddRow("COT report date", WH_g_cotDate, clrDimGray, 0);
   }
   else WH_AddRow("COT", WH_g_cotCode == "" ? "no COT market for symbol" : "run SmartMoney_Data_Feeder EA", clrDimGray, 0);
   if(WH_g_mfOk)
   {
      string ct = (WH_g_mfLong >= 60) ? "crowd LONG -> contrarian SELL" : (WH_g_mfShort >= 60 ? "crowd SHORT -> contrarian BUY" : "balanced");
      WH_AddRow("Retail (Myfxbook)", StringFormat("%.0f%% long / %.0f%% short  %s", WH_g_mfLong, WH_g_mfShort, ct),
             WH_g_mfLong >= 60 ? WH_InpBearColor : (WH_g_mfShort >= 60 ? WH_InpBullColor : txt), 0);
   }
   else WH_AddRow("Retail (Myfxbook)", "run SmartMoney_Data_Feeder EA", clrDimGray, 0);
   if(WH_g_mfOk && WH_g_mfPosL + WH_g_mfPosS > 0)
      WH_AddRow("Retail traders", StringFormat("%.0f buyers / %.0f sellers  (%.0f / %.0f lots)", WH_g_mfPosL, WH_g_mfPosS, WH_g_mfVolL, WH_g_mfVolS), txt, 0);
   if(WH_g_pbOk)
   {
      double tot = WH_g_pbLong + WH_g_pbShort;
      WH_AddRow("OANDA positions", StringFormat("%.0f%% long / %.0f%% short", 100 * WH_g_pbLong / tot, 100 * WH_g_pbShort / tot), txt, 0);
      WH_AddRow("Trapped traders", StringFormat("longs above %.1f%% | shorts below %.1f%%", WH_g_pbLongAbove, WH_g_pbShortBelow), txt, 0);
   }
   else WH_AddRow("OANDA positions", "run OANDA_OrderBook_Feeder EA", clrDimGray, 0);

   WH_AddRow("SUCCESS / FAILED (history)", "", acc, 2);
   string v;
   v = WH_StatStr(WH_st_s[0] + WH_st_s[1], WH_st_f[0] + WH_st_f[1], cc); WH_AddRow("Spring/Upthrust", v, cc, 0);
   v = WH_StatStr(WH_st_s[2] + WH_st_s[3], WH_st_f[2] + WH_st_f[3], cc); WH_AddRow("Climax SC/BC", v, cc, 0);
   v = WH_StatStr(WH_st_s[4] + WH_st_s[5], WH_st_f[4] + WH_st_f[5], cc); WH_AddRow("Absorption", v, cc, 0);
   v = WH_StatStr(WH_st_s[6] + WH_st_s[7], WH_st_f[6] + WH_st_f[7], cc); WH_AddRow("No Supply/Demand", v, cc, 0);
   v = WH_StatStr(WH_st_s[8] + WH_st_s[9], WH_st_f[8] + WH_st_f[9], cc); WH_AddRow("CVD divergence", v, cc, 0);

   int cols = WH_IMax(1, WH_InpBtnCols);
   int rows = WH_InpPanelRight ? (WH_NB + cols - 1) / cols : 2;
   int rh = WH_InpFontSize + 7, W = WH_InpPanelRight ? WH_InpPanelW : 400;
   int x  = WH_InpPanelRight ? WH_PanelX() : WH_InpBtnX;
   int y  = (WH_InpPanelRight ? WH_InpPanelY : WH_InpBtnY) + rows * 20 + 4;
   int vx = 122;
   WH_WrapRows((int)((W - vx - 8) / (WH_IMax(1, WH_InpFontSize) * 0.75)));
   string bg = WH_PFX + "D_bg";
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
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, WH_g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < WH_g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = WH_PFX + "D_k" + IntegerToString(i), vn = WH_PFX + "D_v" + IntegerToString(i);
      if(WH_g_dt[i] == 1)      { WH_Lbl(kn, x + 10, yy, WH_g_dk[i], WH_g_dc[i], WH_InpFontSize + 1); WH_Lbl(vn, x + 10, yy, " ", txt, WH_InpFontSize); }
      else if(WH_g_dt[i] == 2) { WH_Lbl(kn, x + 8, yy + 2, "-- " + WH_g_dk[i] + " --", WH_g_dc[i], WH_InpFontSize); WH_Lbl(vn, x + 10, yy, " ", txt, WH_InpFontSize); }
      else                  { WH_Lbl(kn, x + 10, yy, WH_g_dk[i], C'140,150,170', WH_InpFontSize); WH_Lbl(vn, x + vx, yy, WH_g_dv[i], WH_g_dc[i], WH_InpFontSize); }
   }
   for(int i = WH_g_dn; i < WH_g_prevRows; i++)
   {
      ObjectDelete(0, WH_PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, WH_PFX + "D_v" + IntegerToString(i));
   }
   WH_g_prevRows = WH_g_dn;
}

//==================================================================
// HANDLERS
//==================================================================
int WH_OnInit()
{
   ObjectsDeleteAll(0, WH_PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(WH_BUF0 + 0, WH_BufBull, INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 1, WH_BufBear, INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 2, WH_BufVW,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 3, WH_BufU1,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 4, WH_BufD1,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 5, WH_BufU2,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 6, WH_BufD2,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 7, WH_BufAL,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 8, WH_BufAH,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 9, WH_BufAM,   INDICATOR_DATA);
   SetIndexBuffer(WH_BUF0 + 10, WH_BufCVD, INDICATOR_DATA);
   for(int i = 0; i < 11; i++) PlotIndexSetDouble(WH_BUF0 + i, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetInteger(WH_BUF0 + 0, PLOT_ARROW, 233);
   PlotIndexSetInteger(WH_BUF0 + 1, PLOT_ARROW, 234);
   WH_SYM_OK = ShortToString(0x221A); WH_SYM_X = ShortToString(0x00D7); WH_SYM_DOT = ShortToString(0x25CF);
   WH_SYM_UP = ShortToString(0x25B2); WH_SYM_DN = ShortToString(0x25BC);
   IndicatorSetString(INDICATOR_SHORTNAME, "SmartMoney Whale Detector");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   WH_LoadStates();
   WH_DrawButtons();
   EventSetTimer(60);
   return(INIT_SUCCEEDED);
}

void WH_OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, WH_PFX);
   ChartRedraw();
}

void WH_OnTimer()
{
   if(WH_g_total < 50) return;
   WH_LoadCOT(); WH_LoadMyfx(); WH_LoadPositionBook();
   WH_ComputeStatsScore();
   WH_DrawAll();
   WH_DrawPanel(WH_g_c[WH_g_total - 1]);
   ChartRedraw();
}

void WH_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE) { WH_DrawButtons(); if(WH_g_total > 0) WH_DrawPanel(WH_g_c[WH_g_total - 1]); ChartRedraw(); return; }
   if(id == CHARTEVENT_CLICK && WH_g_armed && GetTickCount64() - WH_g_armTick > 400)
   {
      int sub = 0; datetime t = 0; double p = 0;
      if(ChartXYToTimePrice(0, (int)lparam, (int)dparam, sub, t, p) && sub == 0)
      {
         WH_g_manAnchor = t;
         WH_g_armed = false;
         WH_g_on[WH_T_AVM] = true;
         WH_SaveStates();
         if(WH_g_total > 0) { WH_ComputeManualAVWAP(); WH_DrawAll(); WH_DrawPanel(WH_g_c[WH_g_total - 1]); }
         WH_DrawButtons();
         ChartRedraw();
      }
      return;
   }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = WH_PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= WH_NB) return;
   if(i == WH_T_SET) { WH_g_armed = !WH_g_armed; WH_g_armTick = GetTickCount64(); }
   else WH_g_on[i] = !WH_g_on[i];
   WH_SaveStates();
   WH_DrawButtons();
   if(WH_g_total > 0) { WH_DrawAll(); WH_DrawPanel(WH_g_c[WH_g_total - 1]); }
   ChartRedraw();
}

void WH_DoAlerts()
{
   int lc = WH_g_total - 2;
   string pre = _Symbol + " " + EnumToString((ENUM_TIMEFRAMES)_Period) + " Whale: ";
   for(int i = ArraySize(WH_g_ev) - 1; i >= 0 && WH_g_ev[i].bar >= lc - 1; i--)
   {
      if(WH_g_ev[i].bar != lc) continue;
      int k = WH_g_ev[i].kind;
      if((k <= 1 && WH_InpAlertWyckoff) || ((k == 2 || k == 3) && WH_InpAlertClimax) || (k >= 8 && WH_InpAlertDiv))
         WH_Notify(pre + WH_g_kName[k] + " @ " + WH_Px(WH_g_c[lc]));
   }
   int nb = ArraySize(WH_g_bub);
   if(nb > 0 && WH_g_bub[nb - 1].bar == lc && WH_InpAlertClimax)
      WH_Notify(pre + "WHALE BAR " + DoubleToString(WH_g_bub[nb - 1].rv, 1) + "x volume (" + (WH_g_bub[nb - 1].sgn > 0 ? "buyers" : "sellers") + ")");
}

int WH_OnCalculate(const int rates_total,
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
   if(rates_total < WH_InpVolLen + WH_InpRangeLen + 80) return(0);
   if(time[rates_total - 1] != WH_g_lastBar || prev_calculated == 0)
   {
      bool first = (WH_g_lastBar == 0 || prev_calculated == 0);
      WH_g_lastBar = time[rates_total - 1];
      WH_g_total = rates_total;
      ArrayCopy(WH_g_o, open); ArrayCopy(WH_g_h, high); ArrayCopy(WH_g_l, low);
      ArrayCopy(WH_g_c, close); ArrayCopy(WH_g_t, time); ArrayCopy(WH_g_v, tick_volume);
      WH_Compute();
      WH_DrawAll();
      if(!first) WH_DoAlerts();
   }
   else if(WH_g_total == rates_total)
   {
      WH_g_c[rates_total - 1] = close[rates_total - 1];
      WH_g_h[rates_total - 1] = high[rates_total - 1];
      WH_g_l[rates_total - 1] = low[rates_total - 1];
   }
   WH_DrawButtons();
   WH_DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// ENGINE BK  (generated from Indicators/Institutional_Levels.mq5)
//==================================================================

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

//==================================================================
// INPUTS
//==================================================================
enum BK_ENUM_BKTZ
{
   BK_BK_NY7    = 0,   // Broker time = New York + 7 (most GMT+2/+3 brokers)
   BK_BK_MANUAL = 1,   // Manual: server hour minus New York hour
   BK_BK_AUTO   = 2    // Auto: broker GMT offset + US daylight saving
};

input group "[BK] === Time ==="
input BK_ENUM_BKTZ BK_InpTZMode       = BK_BK_NY7; // Broker time zone mode
input int    BK_InpServerMinusNY   = 7;      // Manual mode: server hour - NY hour
input int    BK_InpDays            = 3;      // Days of levels / fix lines to draw

input group "[BK] === Initial Balance ==="
input int    BK_InpIBStartNY       = 8;      // IB start hour (New York time, 8 = 08:00)
input int    BK_InpIBMinutes       = 60;     // IB length (minutes)
input int    BK_InpStatDays        = 60;     // Days used for statistics (IB, fix, ADR)

input group "[BK] === ADR / Trend ==="
input int    BK_InpADRDays         = 14;     // ADR period (days)
input int    BK_InpDonchian        = 55;     // Donchian channel (days)
input int    BK_InpTSMOMDays       = 252;    // Time-series momentum lookback (days)

input group "[BK] === Intermarket ==="
input string BK_InpIMSymbol        = "";     // Intermarket symbol (empty = auto: DXY / USDX / DX ...)
input bool   BK_InpIMInverse       = true;   // Inverse relation (dollar index vs gold / EURUSD)
input int    BK_InpIMBars          = 50;     // Bars for trend / correlation

input group "[BK] === Seasonality ==="
input int    BK_InpSeasDays        = 120;    // Days of H1 history for hour / weekday statistics

input group "[BK] === Panel ==="
input int    BK_InpBtnX            = 10;     // Buttons X (left layout)
input int    BK_InpBtnY            = 20;     // Buttons Y (left layout)
input int    BK_InpFontSize        = 8;      // Panel font size
input bool   BK_InpPanelRight      = true;   // Panel on the right side of the chart
input int    BK_InpPanelY          = 20;     // Panel Y (right side)
input int    BK_InpPanelW          = 300;    // Panel + buttons width (right side)
input int    BK_InpBtnCols         = 3;      // Button columns above the panel

input group "[BK] === Colors ==="
input color  BK_InpBullColor       = C'38,166,154';
input color  BK_InpBearColor       = C'239,83,80';
input color  BK_InpIBColor         = clrDodgerBlue;
input color  BK_InpLevelColor      = clrSilver;
input color  BK_InpFixColor        = clrMediumOrchid;
input color  BK_InpRoundColor      = clrDarkGoldenrod;

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define BK_PFX     "BANKS_"
#define BK_NB      10
#define BK_T_IB    0
#define BK_T_ADR   1
#define BK_T_OPEN  2
#define BK_T_PIV   3
#define BK_T_FIX   4
#define BK_T_RND   5
#define BK_T_CTA   6
#define BK_T_IM    7
#define BK_T_SEAS  8
#define BK_T_PANEL 9

string BK_g_btnTxt[BK_NB] = {"INITIAL BALANCE","ADR","OPENS D/W/M","PIVOTS","FIX TIMES","ROUND #","CTA TREND","INTERMARKET","SEASONALITY","PANEL"};
string BK_g_btnTip[BK_NB] = {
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
bool   BK_g_on[BK_NB];


bool BK_On(int t)       { return BK_g_on[t] && (t == BK_T_PANEL || Hub_Visible(8)); }
bool BK_BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 8; }

struct BK_SIB { datetime t0; datetime t1; datetime dayEnd; double hi; double lo; int brk; };   // brk: 1 up, -1 down, 2 both

double   BK_BkBuf[];
double   BK_g_o[], BK_g_h[], BK_g_l[], BK_g_c[];
datetime BK_g_t[];
int      BK_g_total = 0;
datetime BK_g_lastBar = 0;
long     BK_g_srvOff = 0;
int      BK_g_obj = 0, BK_g_prevRows = 0;

// readings
double BK_g_adr = 0, BK_g_adrUsed = 0, BK_g_adrHi = 0, BK_g_adrLo = 0, BK_g_adrExceed = 0;
double BK_g_dOpen = 0, BK_g_wOpen = 0, BK_g_mOpen = 0;
double BK_g_P = 0, BK_g_R1 = 0, BK_g_R2 = 0, BK_g_R3 = 0, BK_g_S1 = 0, BK_g_S2 = 0, BK_g_S3 = 0;
BK_SIB    BK_g_ib[];
int    BK_g_ibUp = 0, BK_g_ibDn = 0, BK_g_ibBoth = 0, BK_g_ibNone = 0;
bool   BK_g_ibToday = false;     // last IB belongs to the current New York day
int    BK_g_retry = 0;           // timer retries while M5 / D1 history is still loading
double BK_g_fixRev = 0; int BK_g_fixN = 0;
int    BK_g_tsmom = 0, BK_g_regime = 0, BK_g_donch = 0, BK_g_cta = 0;
string BK_g_imSym = ""; bool BK_g_imOk = false; double BK_g_imCorr = 0; int BK_g_imTrend = 0;
double BK_g_hrMean[24], BK_g_hrT[24]; int BK_g_hrN[24];
double BK_g_dwMean[7]; int BK_g_dwN[7];
int    BK_g_seasVote = 0;
int    BK_g_vote = 0;
string BK_g_voteWhy = "";

string BK_g_dk[]; string BK_g_dv[]; color BK_g_dc[]; int BK_g_dt[]; int BK_g_dn = 0;
string BK_SYM_UP, BK_SYM_DN, BK_SYM_DOT;

//==================================================================
// HELPERS
//==================================================================
int    BK_IMax(int a, int b) { return a > b ? a : b; }
int    BK_IMin(int a, int b) { return a < b ? a : b; }
string BK_Px(double p)       { return DoubleToString(p, _Digits); }
datetime BK_FT(int bars)     { return BK_g_t[BK_g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string BK_NewName()          { BK_g_obj++; return BK_PFX + "o" + IntegerToString(BK_g_obj); }
string BK_DirStr(int d)      { return d > 0 ? "BULLISH " + BK_SYM_UP : (d < 0 ? "BEARISH " + BK_SYM_DN : "NEUTRAL"); }
color  BK_DirClr(int d)      { return d > 0 ? BK_InpBullColor : (d < 0 ? BK_InpBearColor : clrSilver); }

void BK_HL(datetime t1, datetime t2, double p, color c, ENUM_LINE_STYLE st, int w)
{
   string n = BK_NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void BK_VL(datetime t, color c, ENUM_LINE_STYLE st)
{
   string n = BK_NewName();
   if(!ObjectCreate(0, n, OBJ_VLINE, 0, t, 0)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void BK_Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = BK_NewName();
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, p)) return;
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void BK_Box(datetime t1, double p1, datetime t2, double p2, color c)
{
   string n = BK_NewName();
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
datetime BK_BkMkDate(int y, int mo, int dd)
{
   MqlDateTime s;
   ZeroMemory(s);
   s.year = y; s.mon = mo; s.day = dd;
   return StructToTime(s);
}

// day of month of the nth Sunday (nth >= 1) of y/mo
int BK_BkNthSunday(int y, int mo, int nth)
{
   MqlDateTime s;
   TimeToStruct(BK_BkMkDate(y, mo, 1), s);
   return 1 + (7 - s.day_of_week) % 7 + 7 * (nth - 1);
}

// day of month of the last Sunday of a 31-day month (March, October)
int BK_BkLastSunday31(int y, int mo)
{
   MqlDateTime s;
   TimeToStruct(BK_BkMkDate(y, mo, 31), s);
   return 31 - s.day_of_week;
}

// US daylight saving: 2nd Sunday of March 02:00 EST (07:00 UTC) to 1st Sunday of November 02:00 EDT (06:00 UTC)
bool BK_USDST(datetime utc)
{
   MqlDateTime d;
   TimeToStruct(utc, d);
   if(d.mon < 3 || d.mon > 11) return false;
   if(d.mon > 3 && d.mon < 11) return true;
   if(d.mon == 3) return utc >= BK_BkMkDate(d.year, 3, BK_BkNthSunday(d.year, 3, 2)) + 7 * 3600;
   return utc < BK_BkMkDate(d.year, 11, BK_BkNthSunday(d.year, 11, 1)) + 6 * 3600;
}

// UK summer time: last Sunday of March 01:00 UTC to last Sunday of October 01:00 UTC
bool BK_UKDST(datetime utc)
{
   MqlDateTime d;
   TimeToStruct(utc, d);
   if(d.mon < 3 || d.mon > 10) return false;
   if(d.mon > 3 && d.mon < 10) return true;
   if(d.mon == 3) return utc >= BK_BkMkDate(d.year, 3, BK_BkLastSunday31(d.year, 3)) + 3600;
   return utc < BK_BkMkDate(d.year, 10, BK_BkLastSunday31(d.year, 10)) + 3600;
}

datetime BK_ToNY(datetime srv)
{
   if(BK_InpTZMode == BK_BK_NY7)    return srv - 7 * 3600;
   if(BK_InpTZMode == BK_BK_MANUAL) return srv - (datetime)(BK_InpServerMinusNY * 3600);
   datetime utc = srv - (datetime)BK_g_srvOff;
   return utc - (BK_USDST(utc) ? 4 : 5) * 3600;
}

datetime BK_NYToUTC(datetime ny) { datetime u = ny + 5 * 3600; return BK_USDST(u) ? ny + 4 * 3600 : u; }

datetime BK_UTCToServer(datetime utc)
{
   if(BK_InpTZMode == BK_BK_AUTO) return utc + (datetime)BK_g_srvOff;
   datetime ny = utc - (BK_USDST(utc) ? 4 : 5) * 3600;
   return ny + (BK_InpTZMode == BK_BK_NY7 ? 7 : BK_InpServerMinusNY) * 3600;
}

// server time of HH:MM London on the London calendar date of 'londonDay' (00:00 London, as UTC-based date)
datetime BK_LondonToServer(datetime dayUTC, int hh, int mm)
{
   datetime utc = dayUTC + hh * 3600 + mm * 60;
   if(BK_UKDST(utc)) utc -= 3600;
   return BK_UTCToServer(utc);
}

//==================================================================
// COMPUTE
//==================================================================
// EMA of a[from..to] (oldest first), seeded with the SMA of the first 'len' values
double BK_EMA(const double &a[], int from, int to, int len)
{
   int sz = ArraySize(a);
   if(sz <= 0) return 0.0;
   from = BK_IMax(0, BK_IMin(from, sz - 1));
   to   = BK_IMax(from, BK_IMin(to, sz - 1));
   len  = BK_IMax(1, len);
   int seed = BK_IMin(from + len - 1, to);
   double e = 0.0;
   for(int i = from; i <= seed; i++) e += a[i];
   e /= (seed - from + 1);
   double k = 2.0 / (len + 1.0);
   for(int i = seed + 1; i <= to; i++) e = a[i] * k + e * (1.0 - k);
   return e;
}

void BK_ComputeDaily()
{
   MqlRates d[];
   int adrN = BK_IMax(1, BK_InpADRDays);
   int n = CopyRates(_Symbol, PERIOD_D1, 0, BK_IMax(BK_InpTSMOMDays, 260) + 5, d);
   BK_g_adr = 0;
   if(n < adrN + 2) return;
   double s = 0;
   for(int i = n - 1 - adrN; i < n - 1; i++) s += d[i].high - d[i].low;
   BK_g_adr = s / adrN;
   double th = d[n - 1].high, tl = d[n - 1].low;
   BK_g_adrUsed = (BK_g_adr > 0) ? 100.0 * (th - tl) / BK_g_adr : 0;
   BK_g_adrHi = tl + BK_g_adr;
   BK_g_adrLo = th - BK_g_adr;
   int ex = 0, cnt = 0;
   for(int i = BK_IMax(adrN, n - 1 - BK_InpStatDays); i < n - 1; i++)
   {
      double a = 0;
      for(int k = i - adrN; k < i; k++) a += d[k].high - d[k].low;
      a /= adrN;
      cnt++;
      if(d[i].high - d[i].low > a) ex++;
   }
   BK_g_adrExceed = (cnt > 0) ? 100.0 * ex / cnt : 0;
   // pivots from yesterday
   double H = d[n - 2].high, L = d[n - 2].low, C = d[n - 2].close;
   BK_g_P = (H + L + C) / 3.0;
   BK_g_R1 = 2 * BK_g_P - L; BK_g_S1 = 2 * BK_g_P - H;
   BK_g_R2 = BK_g_P + (H - L); BK_g_S2 = BK_g_P - (H - L);
   BK_g_R3 = H + 2 * (BK_g_P - L); BK_g_S3 = L - 2 * (H - BK_g_P);
   // opens
   BK_g_dOpen = d[n - 1].open;
   BK_g_wOpen = iOpen(_Symbol, PERIOD_W1, 0);
   BK_g_mOpen = iOpen(_Symbol, PERIOD_MN1, 0);
   // CTA trend
   double cl[];
   ArrayResize(cl, n);
   for(int i = 0; i < n; i++) cl[i] = d[i].close;
   int lb = BK_IMax(1, BK_IMin(BK_InpTSMOMDays, n - 2));
   BK_g_tsmom = (cl[n - 1] > cl[n - 1 - lb]) ? 1 : -1;
   if(n >= 210) BK_g_regime = (BK_EMA(cl, 0, n - 1, 50) > BK_EMA(cl, 0, n - 1, 200)) ? 1 : -1; else BK_g_regime = 0;
   double hh = -DBL_MAX, ll = DBL_MAX;
   for(int i = BK_IMax(0, n - 1 - BK_IMax(1, BK_InpDonchian)); i < n - 1; i++) { hh = MathMax(hh, d[i].high); ll = MathMin(ll, d[i].low); }
   BK_g_donch = (cl[n - 1] > (hh + ll) / 2.0) ? 1 : -1;
   int sum = BK_g_tsmom + BK_g_regime + BK_g_donch;
   BK_g_cta = (sum >= 2) ? 1 : (sum <= -2 ? -1 : 0);
}

void BK_ComputeIB()
{
   ArrayResize(BK_g_ib, 0);
   BK_g_ibUp = BK_g_ibDn = BK_g_ibBoth = BK_g_ibNone = 0;
   BK_g_ibToday = false;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_M5, 0, BK_InpStatDays * 288 + 300, r);
   if(n < 300) return;
   int cur = -1;
   long curDay = -1, ibDay = -1;
   int s0 = BK_InpIBStartNY * 60;
   for(int i = 0; i < n; i++)
   {
      datetime ny = BK_ToNY(r[i].time);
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
      if(mins >= s0 && mins < s0 + BK_InpIBMinutes)
      {
         if(cur < 0)
         {
            cur = ArraySize(BK_g_ib);
            ArrayResize(BK_g_ib, cur + 1, 64);
            BK_g_ib[cur].t0 = r[i].time; BK_g_ib[cur].hi = r[i].high; BK_g_ib[cur].lo = r[i].low; BK_g_ib[cur].brk = 0;
            ibDay = day;
         }
         BK_g_ib[cur].t1 = r[i].time + 300;
         BK_g_ib[cur].hi = MathMax(BK_g_ib[cur].hi, r[i].high);
         BK_g_ib[cur].lo = MathMin(BK_g_ib[cur].lo, r[i].low);
         BK_g_ib[cur].dayEnd = r[i].time + 300;
      }
      else if(cur >= 0 && mins >= s0 + BK_InpIBMinutes && mins < 17 * 60)
      {
         BK_g_ib[cur].dayEnd = r[i].time + 300;
         bool up = r[i].high > BK_g_ib[cur].hi, dn = r[i].low < BK_g_ib[cur].lo;
         int b = BK_g_ib[cur].brk;
         if(up && b != 1 && b != 2) b = (b == -1) ? 2 : 1;
         if(dn && b != -1 && b != 2) b = (b == 1) ? 2 : -1;
         BK_g_ib[cur].brk = b;
      }
   }
   int m = ArraySize(BK_g_ib);
   long today = (long)BK_ToNY(r[n - 1].time) / 86400;
   BK_g_ibToday = (m > 0 && ibDay == today);
   int done = BK_g_ibToday ? m - 1 : m;    // completed days only (today's session is still running)
   for(int i = 0; i < done; i++)
   {
      if(BK_g_ib[i].brk == 1) BK_g_ibUp++;
      else if(BK_g_ib[i].brk == -1) BK_g_ibDn++;
      else if(BK_g_ib[i].brk == 2) BK_g_ibBoth++;
      else BK_g_ibNone++;
   }
}

// price at time t: open of the bar starting at t, else close of the last bar before t
double BK_BkPxAt(const MqlRates &r[], int i, datetime t) { return (r[i].time == t) ? r[i].open : r[i].close; }

// how often the move into the 4pm London fix reverses in the 30 minutes after it
void BK_ComputeFixStats()
{
   BK_g_fixRev = 0; BK_g_fixN = 0;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_M5, 0, BK_InpStatDays * 288 + 300, r);
   if(n < 300) return;
   int rev = 0, cnt = 0;
   datetime firstUTC = (datetime)(((long)r[0].time / 86400 + 1) * 86400);
   for(datetime day = firstUTC; day < r[n - 1].time; day += 86400)
   {
      MqlDateTime d;
      TimeToStruct(day, d);
      if(d.day_of_week == 0 || d.day_of_week == 6) continue;
      datetime tf = BK_LondonToServer(day, 16, 0);
      int i0 = BK_iBarShiftArr(r, n, tf - 1800), i1 = BK_iBarShiftArr(r, n, tf), i2 = BK_iBarShiftArr(r, n, tf + 1800);
      if(i0 < 0 || i1 < 0 || i2 < 0 || i1 <= i0 || i2 <= i1) continue;
      double p0 = BK_BkPxAt(r, i0, tf - 1800), p1 = BK_BkPxAt(r, i1, tf), p2 = BK_BkPxAt(r, i2, tf + 1800);
      double pre = p1 - p0, post = p2 - p1;     // 15:30 -> 16:00 and 16:00 -> 16:30 London
      if(MathAbs(pre) < _Point * 10) continue;
      cnt++;
      if(pre * post < 0 && MathAbs(post) > 0.3 * MathAbs(pre)) rev++;
   }
   BK_g_fixN = cnt;
   BK_g_fixRev = (cnt > 0) ? 100.0 * rev / cnt : 0;
}

// index of the last bar with time <= t (r[] oldest first); -1 outside the data, in the forming bar or in a gap
int BK_iBarShiftArr(const MqlRates &r[], int n, datetime t)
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

void BK_ComputeIntermarket()
{
   BK_g_imOk = false;
   BK_g_imSym = BK_InpIMSymbol;
   if(BK_g_imSym == "")
   {
      string cands[8] = {"DXY","USDX","DX","DXY.cash","USDIDX","DOLLARINDEX","USDINDEX","DX-Y.NYB"};
      for(int i = 0; i < 8; i++)
      {
         bool custom = false;
         if(SymbolExist(cands[i], custom)) { BK_g_imSym = cands[i]; break; }
      }
   }
   if(BK_g_imSym == "" || BK_g_imSym == _Symbol) return;
   if(!SymbolSelect(BK_g_imSym, true)) return;
   int bars = BK_IMax(BK_InpIMBars, 10);
   MqlRates qa[], qb[];
   int na = CopyRates(BK_g_imSym, (ENUM_TIMEFRAMES)_Period, 0, bars + 1, qa);
   int nb = CopyRates(_Symbol, (ENUM_TIMEFRAMES)_Period, 0, bars + 1, qb);
   if(na < bars || nb < bars) return;
   // align both series on identical bar times (arrays are oldest first)
   double a[], b[];
   ArrayResize(a, BK_IMin(na, nb)); ArrayResize(b, BK_IMin(na, nb));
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
   BK_g_imCorr = (saa > 0 && sbb > 0) ? sab / MathSqrt(saa * sbb) : 0;
   double ca[];
   ArrayResize(ca, na);
   for(int i = 0; i < na; i++) ca[i] = qa[i].close;
   double e = BK_EMA(ca, 0, na - 1, 20);
   BK_g_imTrend = (ca[na - 1] > e) ? 1 : -1;
   BK_g_imOk = true;
}

void BK_ComputeSeasonality()
{
   ArrayInitialize(BK_g_hrMean, 0); ArrayInitialize(BK_g_hrT, 0); ArrayInitialize(BK_g_hrN, 0);
   ArrayInitialize(BK_g_dwMean, 0); ArrayInitialize(BK_g_dwN, 0);
   BK_g_seasVote = 0;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_H1, 0, BK_InpSeasDays * 24, r);
   if(n < 200) return;
   double s2[24];
   ArrayInitialize(s2, 0);
   for(int i = 0; i < n - 1; i++)        // closed bars only
   {
      MqlDateTime d;
      TimeToStruct(r[i].time, d);
      if(r[i].open <= 0) continue;
      double ret = (r[i].close - r[i].open) / r[i].open * 10000.0;     // basis points
      BK_g_hrMean[d.hour] += ret; s2[d.hour] += ret * ret; BK_g_hrN[d.hour]++;
      BK_g_dwMean[d.day_of_week] += ret; BK_g_dwN[d.day_of_week]++;
   }
   for(int h = 0; h < 24; h++)
   {
      if(BK_g_hrN[h] <= 0) continue;
      double m = BK_g_hrMean[h] / BK_g_hrN[h];
      BK_g_hrMean[h] = m;                                   // mean for every hour (not a raw sum)
      if(BK_g_hrN[h] < 10) continue;                        // too few samples for a t-test
      double vr = (s2[h] - BK_g_hrN[h] * m * m) / (BK_g_hrN[h] - 1);   // sample variance
      BK_g_hrT[h] = (vr > 0) ? m / MathSqrt(vr / BK_g_hrN[h]) : 0;
   }
   for(int k = 0; k < 7; k++) if(BK_g_dwN[k] > 0) BK_g_dwMean[k] /= BK_g_dwN[k];
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   if(MathAbs(BK_g_hrT[now.hour]) >= 2.0) BK_g_seasVote = (BK_g_hrMean[now.hour] > 0) ? 1 : -1;
}

void BK_ComputeVote()
{
   double px = BK_g_c[BK_g_total - 1];
   int v = 0;
   BK_g_voteWhy = "";
   int op = 0;
   if(BK_g_dOpen > 0 && BK_g_wOpen > 0 && BK_g_mOpen > 0)
   {
      if(px > BK_g_dOpen && px > BK_g_wOpen && px > BK_g_mOpen) op = 1;
      if(px < BK_g_dOpen && px < BK_g_wOpen && px < BK_g_mOpen) op = -1;
   }
   v += op;
   if(op != 0) BK_g_voteWhy += (op > 0 ? "above " : "below ") + "D/W/M open; ";
   v += BK_g_cta;
   if(BK_g_cta != 0) BK_g_voteWhy += "CTA " + (BK_g_cta > 0 ? "up" : "down") + "; ";
   if(BK_g_imOk)
   {
      int im = BK_InpIMInverse ? -BK_g_imTrend : BK_g_imTrend;
      v += im;
      BK_g_voteWhy += BK_g_imSym + (BK_g_imTrend > 0 ? " rising; " : " falling; ");
   }
   int n = ArraySize(BK_g_ib);
   if(n > 0 && BK_g_ibToday && TimeCurrent() >= BK_g_ib[n - 1].t1)     // today's IB, once complete
   {
      if(px > BK_g_ib[n - 1].hi) { v++; BK_g_voteWhy += "above IB high; "; }
      if(px < BK_g_ib[n - 1].lo) { v--; BK_g_voteWhy += "below IB low; "; }
   }
   if(BK_g_adr > 0 && BK_g_adrUsed >= 100)      // range exhausted: fade the extreme
   {
      if(px >= BK_g_adrHi - 0.1 * BK_g_adr) { v--; BK_g_voteWhy += "ADR exhausted at high; "; }
      if(px <= BK_g_adrLo + 0.1 * BK_g_adr) { v++; BK_g_voteWhy += "ADR exhausted at low; "; }
   }
   v += BK_g_seasVote;
   if(BK_g_seasVote != 0) BK_g_voteWhy += "hour seasonality " + (BK_g_seasVote > 0 ? "up" : "down") + "; ";
   BK_g_vote = (v >= 2) ? 1 : (v <= -2 ? -1 : 0);
   if(BK_g_voteWhy == "") BK_g_voteWhy = "no institutional edge";
}

void BK_Compute()
{
   BK_g_srvOff = (long)MathRound((double)((long)TimeTradeServer() - (long)TimeGMT()) / 3600.0) * 3600;
   BK_ComputeDaily();
   BK_ComputeIB();
   BK_ComputeFixStats();
   BK_ComputeIntermarket();
   BK_ComputeSeasonality();
   BK_ComputeVote();
   if(BK_g_total > 0 && BK_g_total <= ArraySize(BK_BkBuf))
   {
      ArrayInitialize(BK_BkBuf, EMPTY_VALUE);
      BK_BkBuf[BK_g_total - 1] = BK_g_vote;
   }
}

//==================================================================
// DRAWING
//==================================================================
void BK_DrawAll()
{
   ObjectsDeleteAll(0, BK_PFX + "o");
   BK_g_obj = 0;
   if(BK_g_total < 50) return;
   datetime from = BK_g_t[BK_g_total - 1] - (datetime)(BK_InpDays * 86400);
   datetime t1 = BK_g_t[BK_IMax(0, BK_g_total - 60)], t2 = BK_FT(8);
   double px = BK_g_c[BK_g_total - 1];

   if(BK_On(BK_T_IB) && PeriodSeconds() <= 3600)
   {
      int n = ArraySize(BK_g_ib);
      for(int i = BK_IMax(0, n - BK_InpDays); i < n; i++)
      {
         if(BK_g_ib[i].t0 < from) continue;
         double r = BK_g_ib[i].hi - BK_g_ib[i].lo;
         datetime e = (i == n - 1) ? t2 : BK_g_ib[i].dayEnd;
         BK_Box(BK_g_ib[i].t0, BK_g_ib[i].hi, BK_g_ib[i].t1, BK_g_ib[i].lo, BK_InpIBColor);
         BK_HL(BK_g_ib[i].t0, e, BK_g_ib[i].hi, BK_InpIBColor, STYLE_SOLID, 1);
         BK_HL(BK_g_ib[i].t0, e, BK_g_ib[i].lo, BK_InpIBColor, STYLE_SOLID, 1);
         BK_Txt(BK_g_ib[i].t0, BK_g_ib[i].hi, "IB HIGH", BK_InpIBColor, 7, ANCHOR_LEFT_LOWER);
         BK_Txt(BK_g_ib[i].t0, BK_g_ib[i].lo, "IB LOW", BK_InpIBColor, 7, ANCHOR_LEFT_UPPER);
         if(i == n - 1)
         {
            double ext[4] = {0.5, 1.0, -0.5, -1.0};
            string nm[4]  = {"IB +1.5x", "IB +2x", "IB -1.5x", "IB -2x"};
            for(int k = 0; k < 4; k++)
            {
               double p = (ext[k] > 0) ? BK_g_ib[i].hi + ext[k] * r : BK_g_ib[i].lo + ext[k] * r;
               BK_HL(BK_g_ib[i].t1, t2, p, BK_InpIBColor, STYLE_DOT, 1);
               BK_Txt(t2, p, nm[k] + " " + BK_Px(p), BK_InpIBColor, 6, ANCHOR_RIGHT_LOWER);
            }
         }
      }
   }
   if(BK_On(BK_T_ADR) && BK_g_adr > 0)
   {
      BK_HL(t1, t2, BK_g_adrHi, clrOrangeRed, STYLE_DASH, 1);
      BK_HL(t1, t2, BK_g_adrLo, clrOrangeRed, STYLE_DASH, 1);
      BK_Txt(t2, BK_g_adrHi, StringFormat("ADR HIGH %s (%.0f%% used)", BK_Px(BK_g_adrHi), BK_g_adrUsed), clrOrangeRed, 7, ANCHOR_RIGHT_LOWER);
      BK_Txt(t2, BK_g_adrLo, StringFormat("ADR LOW %s", BK_Px(BK_g_adrLo)), clrOrangeRed, 7, ANCHOR_RIGHT_UPPER);
   }
   if(BK_On(BK_T_OPEN))
   {
      double v[3];
      v[0] = BK_g_dOpen; v[1] = BK_g_wOpen; v[2] = BK_g_mOpen;
      string nm[3] = {"DAILY OPEN", "WEEKLY OPEN", "MONTHLY OPEN"};
      ENUM_LINE_STYLE st[3] = {STYLE_DASH, STYLE_DASHDOT, STYLE_SOLID};
      for(int k = 0; k < 3; k++)
      {
         if(v[k] <= 0) continue;
         BK_HL(t1, t2, v[k], BK_InpLevelColor, st[k], k == 2 ? 2 : 1);
         BK_Txt(t1, v[k], nm[k] + " " + BK_Px(v[k]), BK_InpLevelColor, 7, ANCHOR_LEFT_LOWER);
      }
   }
   if(BK_On(BK_T_PIV) && BK_g_P > 0)
   {
      double v[7];
      v[0] = BK_g_S3; v[1] = BK_g_S2; v[2] = BK_g_S1; v[3] = BK_g_P; v[4] = BK_g_R1; v[5] = BK_g_R2; v[6] = BK_g_R3;
      string nm[7] = {"S3","S2","S1","P","R1","R2","R3"};
      for(int k = 0; k < 7; k++)
      {
         color c = (k < 3) ? BK_InpBullColor : (k > 3 ? BK_InpBearColor : clrGold);
         BK_HL(t1, t2, v[k], c, STYLE_DOT, 1);
         BK_Txt(t2, v[k], "PIVOT " + nm[k] + " " + BK_Px(v[k]), c, 6, ANCHOR_RIGHT_LOWER);
      }
   }
   if(BK_On(BK_T_FIX) && PeriodSeconds() <= 3600)
   {
      datetime dayUTC = (datetime)((((long)BK_g_t[BK_g_total - 1] - BK_g_srvOff) / 86400) * 86400);
      for(int k = BK_InpDays; k >= 0; k--)
      {
         datetime d = dayUTC - k * 86400;
         MqlDateTime md;
         TimeToStruct(d, md);
         if(md.day_of_week == 0 || md.day_of_week == 6) continue;
         datetime f4 = BK_LondonToServer(d, 16, 0), am = BK_LondonToServer(d, 10, 30), pm = BK_LondonToServer(d, 15, 0);
         // last weekday of the month = month-end fix (large rebalancing flows)
         MqlDateTime nx;
         datetime nd = d + 86400;
         TimeToStruct(nd, nx);
         while(nx.day_of_week == 0 || nx.day_of_week == 6) { nd += 86400; TimeToStruct(nd, nx); }
         bool monthEnd = (nx.mon != md.mon);
         BK_VL(f4, BK_InpFixColor, monthEnd ? STYLE_SOLID : STYLE_DASH);
         BK_Txt(f4, px, monthEnd ? "MONTH-END 4PM FIX" : "LON 4PM FIX", BK_InpFixColor, 6, ANCHOR_LEFT_UPPER);
         if(StringFind(_Symbol, "XAU") >= 0 || StringFind(_Symbol, "GOLD") >= 0)
         {
            BK_VL(am, clrGoldenrod, STYLE_DOT);
            BK_VL(pm, clrGoldenrod, STYLE_DOT);
         }
      }
   }
   if(BK_On(BK_T_RND))
   {
      double major = (px > 500) ? 100.0 : 1000 * _Point;
      double rng = MathMax(BK_g_adr, 50 * _Point) * 2.0;
      for(int guard = 0; guard < 12 && major > 0 && 4.0 * rng / major > 40.0; guard++) major *= 10.0;   // max ~40 levels
      double minor = major / 2.0;
      if(minor > 0)
      {
         long q0 = (long)MathFloor((px - rng) / minor);
         for(long q = q0; q <= q0 + 60 && q * minor <= px + rng; q++)    // integer steps: no float drift
         {
            double lv = NormalizeDouble(q * minor, _Digits);
            bool maj = (q % 2 == 0);
            BK_HL(t1, t2, lv, BK_InpRoundColor, maj ? STYLE_SOLID : STYLE_DOT, maj ? 2 : 1);
            BK_Txt(t1, lv, (maj ? "BIG FIGURE " : "ROUND ") + BK_Px(lv), BK_InpRoundColor, 6, ANCHOR_LEFT_LOWER);
         }
      }
   }
   ObjectsDeleteAll(0, BK_PFX + "D_");
   BK_g_prevRows = 0;
   ObjectsDeleteAll(0, BK_PFX + "B_");
   BK_DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string BK_GVName(int i) { return BK_PFX + IntegerToString(ChartID()) + "_" + IntegerToString(i); }
void BK_LoadStates() { for(int i = 0; i < BK_NB; i++) { string n = BK_GVName(i); BK_g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : (i != BK_T_PIV && i != BK_T_RND); } }
void BK_SaveStates() { for(int i = 0; i < BK_NB; i++) GlobalVariableSet(BK_GVName(i), BK_g_on[i] ? 1.0 : 0.0); }
int  BK_PanelX()     { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - BK_InpPanelW - 10; }

void BK_DrawButtons()
{
   int h = 18, gap = 2;
   int cols = BK_InpPanelRight ? BK_IMax(1, BK_InpBtnCols) : BK_NB;
   int bw = BK_InpPanelRight ? (BK_InpPanelW - gap * (cols - 1)) / cols : 90;
   int x0 = BK_InpPanelRight ? BK_PanelX() : BK_InpBtnX;
   int y0 = BK_InpPanelRight ? BK_InpPanelY : BK_InpBtnY;
   for(int i = 0; i < BK_NB; i++)
   {
      string n = BK_PFX + "B_" + IntegerToString(i);
      if(!BK_BtnShown(i)) { ObjectDelete(0, n); continue; }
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
      ObjectSetString(0, n, OBJPROP_TEXT, BK_g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, BK_g_btnTip[i]);
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, BK_g_on[i] ? C'25,70,120' : C'45,45,55');
      ObjectSetInteger(0, n, OBJPROP_COLOR, BK_g_on[i] ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void BK_AddRow(string k, string v, color c, int t)
{
   ArrayResize(BK_g_dk, BK_g_dn + 1); ArrayResize(BK_g_dv, BK_g_dn + 1); ArrayResize(BK_g_dc, BK_g_dn + 1); ArrayResize(BK_g_dt, BK_g_dn + 1);
   BK_g_dk[BK_g_dn] = k; BK_g_dv[BK_g_dn] = v; BK_g_dc[BK_g_dn] = c; BK_g_dt[BK_g_dn] = t; BK_g_dn++;
}

void BK_WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[]; int t[];
   int n = 0;
   for(int i = 0; i < BK_g_dn; i++)
   {
      string key = BK_g_dk[i], val = BK_g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (BK_g_dt[i] == 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1); ArrayResize(t, n + 1);
         k[n] = key; v[n] = part; c[n] = BK_g_dc[i]; t[n] = BK_g_dt[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(BK_g_dk, n); ArrayResize(BK_g_dv, n); ArrayResize(BK_g_dc, n); ArrayResize(BK_g_dt, n);
   for(int i = 0; i < n; i++) { BK_g_dk[i] = k[i]; BK_g_dv[i] = v[i]; BK_g_dc[i] = c[i]; BK_g_dt[i] = t[i]; }
   BK_g_dn = n;
}

void BK_Lbl(string n, int x, int y, string txt, color c, int sz)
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

string BK_Pct(int a, int tot) { return tot > 0 ? StringFormat("%.0f%%", 100.0 * a / tot) : "-"; }

void BK_DrawPanel(double px)
{
   if(!BK_On(BK_T_PANEL) || BK_g_total < 50 || !BK_BtnShown(0))
   {
      ObjectsDeleteAll(0, BK_PFX + "D_");
      BK_g_prevRows = 0;
      return;
   }
   BK_g_dn = 0;
   color txt = C'200,205,215', acc = clrGold;
   BK_AddRow("BANKS - INSTITUTIONAL METHODS", "", acc, 1);
   BK_AddRow("BANKS VOTE", BK_DirStr(BK_g_vote), BK_DirClr(BK_g_vote), 0);
   BK_AddRow("Why", BK_g_voteWhy, txt, 0);

   BK_AddRow("DAILY RANGE & OPENS", "", acc, 2);
   if(BK_g_adr > 0)
   {
      BK_AddRow("ADR " + IntegerToString(BK_InpADRDays) + "d", BK_Px(BK_g_adr) + StringFormat("  used %.0f%%", BK_g_adrUsed), BK_g_adrUsed >= 100 ? clrOrangeRed : txt, 0);
      BK_AddRow("ADR high / low", BK_Px(BK_g_adrHi) + " / " + BK_Px(BK_g_adrLo), txt, 0);
      BK_AddRow("Days > ADR", StringFormat("%.0f%% of last %d", BK_g_adrExceed, BK_InpStatDays), txt, 0);
   }
   BK_AddRow("Daily open", BK_Px(BK_g_dOpen) + (px > BK_g_dOpen ? "  above" : "  below"), px > BK_g_dOpen ? BK_InpBullColor : BK_InpBearColor, 0);
   BK_AddRow("Weekly open", BK_Px(BK_g_wOpen) + (px > BK_g_wOpen ? "  above" : "  below"), px > BK_g_wOpen ? BK_InpBullColor : BK_InpBearColor, 0);
   BK_AddRow("Monthly open", BK_Px(BK_g_mOpen) + (px > BK_g_mOpen ? "  above" : "  below"), px > BK_g_mOpen ? BK_InpBullColor : BK_InpBearColor, 0);
   BK_AddRow("Pivot P / R1 / S1", BK_Px(BK_g_P) + " / " + BK_Px(BK_g_R1) + " / " + BK_Px(BK_g_S1), txt, 0);

   BK_AddRow("INITIAL BALANCE", "", acc, 2);
   int n = ArraySize(BK_g_ib);
   if(n > 0)
   {
      string st = "inside";
      if(px > BK_g_ib[n - 1].hi) st = "ABOVE IB high";
      if(px < BK_g_ib[n - 1].lo) st = "BELOW IB low";
      BK_AddRow(BK_g_ibToday ? "Today IB" : "Last IB", BK_Px(BK_g_ib[n - 1].lo) + " - " + BK_Px(BK_g_ib[n - 1].hi) + "  " + st, txt, 0);
      int tot = BK_g_ibUp + BK_g_ibDn + BK_g_ibBoth + BK_g_ibNone;
      BK_AddRow("IB break stats", "up " + BK_Pct(BK_g_ibUp, tot) + " | down " + BK_Pct(BK_g_ibDn, tot) + " | both " + BK_Pct(BK_g_ibBoth, tot) + " | none " + BK_Pct(BK_g_ibNone, tot), txt, 0);
   }
   else BK_AddRow("IB", "loading M5 history...", clrSilver, 0);

   BK_AddRow("FIXES & FLOWS", "", acc, 2);
   BK_AddRow("4pm fix reversal", BK_g_fixN > 0 ? StringFormat("%.0f%% of %d days", BK_g_fixRev, BK_g_fixN) : "loading...", txt, 0);
   BK_AddRow("Fix times", "WM/R 16:00 London; gold LBMA 10:30 + 15:00 London", clrDimGray, 0);

   BK_AddRow("TREND & INTERMARKET", "", acc, 2);
   BK_AddRow("CTA trend", BK_DirStr(BK_g_cta), BK_DirClr(BK_g_cta), 0);
   BK_AddRow("Mom/Regime/Donch", BK_Arrow(BK_g_tsmom) + " / " + BK_Arrow(BK_g_regime) + " / " + BK_Arrow(BK_g_donch), txt, 0);
   if(BK_g_imOk)
      BK_AddRow("Intermkt " + BK_g_imSym, StringFormat("%s  corr %+.2f", BK_g_imTrend > 0 ? "rising" : "falling", BK_g_imCorr),
             BK_DirClr(BK_InpIMInverse ? -BK_g_imTrend : BK_g_imTrend), 0);
   else BK_AddRow("Intermarket", "no dollar index symbol (set one in inputs)", clrDimGray, 0);

   BK_AddRow("SEASONALITY (" + IntegerToString(BK_InpSeasDays) + " days H1)", "", acc, 2);
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   int h = now.hour;
   BK_AddRow("This hour (" + IntegerToString(h) + ":00)", StringFormat("%+.1f bp avg  t=%.1f", BK_g_hrMean[h], BK_g_hrT[h]),
          MathAbs(BK_g_hrT[h]) >= 2 ? BK_DirClr(BK_g_hrMean[h] > 0 ? 1 : -1) : txt, 0);
   int bu = -1, be = -1;
   for(int k = 0; k < 24; k++)
   {
      if(BK_g_hrN[k] < 10) continue;
      if(bu < 0 || BK_g_hrT[k] > BK_g_hrT[bu]) bu = k;
      if(be < 0 || BK_g_hrT[k] < BK_g_hrT[be]) be = k;
   }
   if(bu >= 0) BK_AddRow("Best / worst hour", StringFormat("%02d:00 (t %.1f) / %02d:00 (t %.1f)", bu, BK_g_hrT[bu], be, BK_g_hrT[be]), txt, 0);
   string dn[7] = {"Sun","Mon","Tue","Wed","Thu","Fri","Sat"};
   string dw = "";
   for(int k = 1; k <= 5; k++) dw += dn[k] + StringFormat(" %+.1f ", BK_g_dwMean[k]);
   BK_AddRow("Weekday avg (bp/h)", dw, txt, 0);

   int bc = BK_IMax(1, BK_InpBtnCols);
   int rows = BK_InpPanelRight ? (BK_NB + bc - 1) / bc : 1;
   int rh = BK_InpFontSize + 7, W = BK_InpPanelRight ? BK_InpPanelW : 380;
   int x = BK_InpPanelRight ? BK_PanelX() : BK_InpBtnX;
   int y = (BK_InpPanelRight ? BK_InpPanelY : BK_InpBtnY) + rows * 20 + 4;
   int vx = 122;
   BK_WrapRows((int)((W - vx - 8) / (BK_IMax(6, BK_InpFontSize) * 0.75)));
   string bg = BK_PFX + "D_bg";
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
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, BK_g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < BK_g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = BK_PFX + "D_k" + IntegerToString(i), vn = BK_PFX + "D_v" + IntegerToString(i);
      if(BK_g_dt[i] == 1)      { BK_Lbl(kn, x + 10, yy, BK_g_dk[i], BK_g_dc[i], BK_InpFontSize + 1); BK_Lbl(vn, x + 10, yy, " ", txt, BK_InpFontSize); }
      else if(BK_g_dt[i] == 2) { BK_Lbl(kn, x + 8, yy + 2, "-- " + BK_g_dk[i] + " --", BK_g_dc[i], BK_InpFontSize); BK_Lbl(vn, x + 10, yy, " ", txt, BK_InpFontSize); }
      else                  { BK_Lbl(kn, x + 10, yy, BK_g_dk[i], C'140,150,170', BK_InpFontSize); BK_Lbl(vn, x + vx, yy, BK_g_dv[i], BK_g_dc[i], BK_InpFontSize); }
   }
   for(int i = BK_g_dn; i < BK_g_prevRows; i++)
   {
      ObjectDelete(0, BK_PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, BK_PFX + "D_v" + IntegerToString(i));
   }
   BK_g_prevRows = BK_g_dn;
}

string BK_Arrow(int d) { return d > 0 ? BK_SYM_UP : (d < 0 ? BK_SYM_DN : "-"); }

//==================================================================
// HANDLERS
//==================================================================
int BK_OnInit()
{
   ObjectsDeleteAll(0, BK_PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(BK_BUF0 + 0, BK_BkBuf, INDICATOR_DATA);
   PlotIndexSetDouble(BK_BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   BK_SYM_UP = ShortToString(0x25B2); BK_SYM_DN = ShortToString(0x25BC); BK_SYM_DOT = ShortToString(0x25CF);
   BK_LoadStates();
   BK_DrawButtons();
   EventSetTimer(60);
   IndicatorSetString(INDICATOR_SHORTNAME, "Institutional Levels");
   return(INIT_SUCCEEDED);
}

void BK_OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, BK_PFX);
   ChartRedraw();
}

void BK_OnTimer()
{
   if(BK_g_total < 50) return;
   if((ArraySize(BK_g_ib) == 0 || BK_g_adr <= 0) && BK_g_retry < 30)   // M5 / D1 history was still loading: retry
   {
      BK_g_retry++;
      BK_Compute();
      BK_DrawAll();
   }
   else
   {
      BK_ComputeIntermarket();
      BK_ComputeVote();
      if(BK_g_total <= ArraySize(BK_BkBuf)) BK_BkBuf[BK_g_total - 1] = BK_g_vote;
   }
   BK_DrawPanel(BK_g_c[BK_g_total - 1]);
   ChartRedraw();
}

void BK_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && BK_g_total > 50) { BK_DrawButtons(); BK_DrawPanel(BK_g_c[BK_g_total - 1]); ChartRedraw(); return; }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = BK_PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= BK_NB) return;
   BK_g_on[i] = !BK_g_on[i];
   BK_SaveStates();
   BK_DrawButtons();
   if(BK_g_total > 50) { BK_DrawAll(); BK_DrawPanel(BK_g_c[BK_g_total - 1]); }
   ChartRedraw();
}

int BK_OnCalculate(const int rates_total,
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
   if(time[rates_total - 1] != BK_g_lastBar || prev_calculated == 0)
   {
      BK_g_lastBar = time[rates_total - 1];
      BK_g_total = rates_total;
      BK_g_retry = 0;
      ArrayCopy(BK_g_o, open); ArrayCopy(BK_g_h, high); ArrayCopy(BK_g_l, low);
      ArrayCopy(BK_g_c, close); ArrayCopy(BK_g_t, time);
      BK_Compute();
      BK_DrawAll();
   }
   else if(BK_g_total == rates_total)
   {
      BK_g_c[rates_total - 1] = close[rates_total - 1];
   }
   BK_DrawButtons();
   BK_DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// ENGINE NW  (generated from Indicators/News_Calendar.mq5)
//==================================================================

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

//==================================================================
// INPUTS
//==================================================================
enum NW_ENUM_NWIMP
{
   NW_NWI_MODERATE = 1,   // Moderate + high importance
   NW_NWI_HIGH     = 2    // High importance only
};

input group "[NW] === Calendar ==="
input string     NW_InpCurrencies    = "";        // Currencies, comma separated (empty = auto from symbol)
input NW_ENUM_NWIMP NW_InpMinImportance = NW_NWI_HIGH;  // Minimum importance shown
input int        NW_InpHoursAhead    = 24;        // Hours ahead (upcoming events)
input int        NW_InpHoursBack     = 6;         // Hours back (released events in the panel)
input int        NW_InpBlackoutPre   = 30;        // Blackout starts N minutes BEFORE a high-impact event
input int        NW_InpBlackoutMin   = 15;        // Blackout lasts N minutes AFTER a high-impact event
input int        NW_InpBlackoutCB    = 90;        // ... after FOMC / rate decisions (minutes)
input int        NW_InpDays          = 3;         // Days of past event lines / surprises to draw

input group "[NW] === Panel ==="
input int    NW_InpBtnX            = 10;     // Buttons X (left layout)
input int    NW_InpBtnY            = 20;     // Buttons Y (left layout)
input int    NW_InpFontSize        = 8;      // Panel font size
input bool   NW_InpPanelRight      = true;   // Panel on the right side of the chart
input int    NW_InpPanelY          = 20;     // Panel Y (right side)
input int    NW_InpPanelW          = 300;    // Panel + buttons width (right side)
input int    NW_InpBtnCols         = 3;      // Button columns above the panel

input group "[NW] === Colors ==="
input color  NW_InpBullColor       = C'38,166,154';
input color  NW_InpBearColor       = C'239,83,80';
input color  NW_InpHighColor       = clrRed;
input color  NW_InpModColor        = clrOrange;
input color  NW_InpLowColor        = clrGray;
input color  NW_InpBlackoutColor   = C'70,25,30';

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define NW_PFX        "NEWS_"
#define NW_NB         5
#define NW_T_UP       0
#define NW_T_LINES    1
#define NW_T_BLACK    2
#define NW_T_SURP     3
#define NW_T_PANEL    4
#define NW_VOTE_HOURS 4
#define NW_MAX_UP     6
#define NW_MAX_REL    4
#define NW_ST_CLEAR   0
#define NW_ST_PRE     1
#define NW_ST_LIVE    2
#define NW_ST_POST    3

string NW_g_btnTxt[NW_NB] = {"UPCOMING","EVENT LINES","BLACKOUT","SURPRISE","PANEL"};
string NW_g_btnTip[NW_NB] = {
 "Upcoming economic calendar events of this symbol's currencies (list in the panel): time, countdown, importance, forecast and previous.",
 "Vertical line at each recent / upcoming event, coloured by importance (red high, orange moderate) and labelled with the event name.",
 "Blackout: shaded window of +/- N minutes around every high-impact event. Spreads widen and price whipsaws - no new trades.",
 "Surprise: released events labelled with actual vs forecast and the calendar impact sign (+ good / - bad for that currency).",
 "Show / hide the NEWS panel."};
bool   NW_g_on[NW_NB];


bool NW_On(int t)       { return NW_g_on[t] && (t == NW_T_PANEL || Hub_Visible(9)); }
bool NW_BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 9; }

struct NW_SNewsItem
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
   ulong    eid;      // calendar event id
   bool     cb;       // FOMC / rate decision: long post-event blackout
   bool     nodir;    // FOMC / rate decision / speech: blackout only, never a directional vote
   double   zs;       // surprise z = (A - F) / stdev of the last 12 (A - F)
   bool     zok;      // zs computed
};

double    NW_g_buf[];
double    NW_g_h[], NW_g_l[], NW_g_c[];
datetime  NW_g_t[];
int       NW_g_total = 0;
datetime  NW_g_lastBar = 0;
int       NW_g_obj = 0, NW_g_prevRows = 0;

string    NW_g_curs[];
int       NW_g_ncur = 0;
string    NW_g_base = "", NW_g_quote = "";
NW_SNewsItem NW_g_ev[];
int       NW_g_nev = 0;
datetime  NW_g_now = 0;
bool      NW_g_tester = false;
bool      NW_g_loadOk = false;
int       NW_g_err = 0;

bool      NW_g_blackout = false;   // true while inside a blackout window (PRE or LIVE)
int       NW_g_state = NW_ST_CLEAR;
double    NW_g_score = 0;
string    NW_g_blackTxt = "";
int       NW_g_vote = 0;
string    NW_g_voteWhy = "";

string NW_g_dk[]; string NW_g_dv[]; color NW_g_dc[]; int NW_g_dt[]; int NW_g_dn = 0;
string NW_g_symUp = "", NW_g_symDn = "";

//==================================================================
// HELPERS
//==================================================================
int    NW_IMax(int a, int b) { return a > b ? a : b; }
int    NW_IMin(int a, int b) { return a < b ? a : b; }
long   NW_LAbs(long x)       { return x < 0 ? -x : x; }
int    NW_Cols()             { return NW_IMax(1, NW_InpBtnCols); }
string NW_NewName()          { NW_g_obj++; return NW_PFX + "o" + IntegerToString(NW_g_obj); }
string NW_DirStr(int d)      { return d > 0 ? "BULLISH " + NW_g_symUp : (d < 0 ? "BEARISH " + NW_g_symDn : "NEUTRAL"); }
color  NW_DirClr(int d)      { return d > 0 ? NW_InpBullColor : (d < 0 ? NW_InpBearColor : clrSilver); }
color  NW_ImpClr(int imp)    { return imp >= 3 ? NW_InpHighColor : (imp == 2 ? NW_InpModColor : NW_InpLowColor); }
string NW_ImpStr(int imp)    { return imp >= 3 ? "HIGH" : (imp == 2 ? "MED" : "LOW"); }
string NW_StateStr(int st)   { return st == NW_ST_PRE ? "PRE - blackout" : (st == NW_ST_LIVE ? "LIVE - blackout" : (st == NW_ST_POST ? "POST - surprise vote" : "CLEAR")); }
int    NW_AfterMin(int i)    { return NW_g_ev[i].cb ? NW_InpBlackoutCB : NW_InpBlackoutMin; }

string NW_Dur(long s)
{
   if(s < 0) s = -s;
   long m = s / 60;
   if(m >= 1440) return StringFormat("%dd%02dh", (int)(m / 1440), (int)((m % 1440) / 60));
   if(m >= 60)   return StringFormat("%dh%02dm", (int)(m / 60), (int)(m % 60));
   return StringFormat("%dm", (int)m);
}

string NW_ValStr(double v, int dig, string unit)
{
   return DoubleToString(v, dig) + unit;
}

int NW_ImpOf(ENUM_CALENDAR_EVENT_IMPORTANCE i)
{
   if(i == CALENDAR_IMPORTANCE_HIGH)     return 3;
   if(i == CALENDAR_IMPORTANCE_MODERATE) return 2;
   if(i == CALENDAR_IMPORTANCE_LOW)      return 1;
   return 0;
}

string NW_UnitStr(const MqlCalendarEvent &ev)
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
int NW_SymDir(string cur, int sign)
{
   if(cur == NW_g_base)  return sign;
   if(cur == NW_g_quote) return -sign;
   return 0;
}

string NW_SignStr(int i)
{
   if(NW_g_ev[i].impact > 0) return "(+)";
   if(NW_g_ev[i].impact < 0) return "(-)";
   if(NW_g_ev[i].hasA && NW_g_ev[i].hasF)
      return NW_g_ev[i].act > NW_g_ev[i].fc ? "(>F)" : (NW_g_ev[i].act < NW_g_ev[i].fc ? "(<F)" : "(=F)");
   return "";
}

string NW_SurpTxt(int i)
{
   string s = NW_g_ev[i].cur + " " + NW_g_ev[i].nm + ": A " + NW_ValStr(NW_g_ev[i].act, NW_g_ev[i].dig, NW_g_ev[i].unit);
   if(NW_g_ev[i].hasF) s += " vs F " + NW_ValStr(NW_g_ev[i].fc, NW_g_ev[i].dig, NW_g_ev[i].unit);
   return s + " " + NW_SignStr(i);
}

void NW_VL(datetime t, color c, ENUM_LINE_STYLE st, string tip)
{
   string n = NW_NewName();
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

void NW_Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = NW_NewName();
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, p)) return;
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void NW_Shade(datetime t1, double p1, datetime t2, double p2, color c)
{
   string n = NW_NewName();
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
bool NW_CurOk(string c)
{
   string all = "USD,EUR,GBP,JPY,CHF,AUD,NZD,CAD,CNY,CNH,HKD,SGD,SEK,NOK,DKK,PLN,HUF,CZK,TRY,ZAR,MXN,BRL,INR,KRW,RUB";
   return StringLen(c) == 3 && StringFind(all, c) >= 0;
}

void NW_ParseCurrencies()
{
   string sym = _Symbol;
   StringToUpper(sym);
   bool gold = (StringFind(sym, "XAU") >= 0 || StringFind(sym, "GOLD") >= 0);
   string a = StringSubstr(sym, 0, 3), b = StringSubstr(sym, 3, 3);
   if(gold)                     { NW_g_base = "XAU"; NW_g_quote = "USD"; }
   else if(NW_CurOk(a) && NW_CurOk(b)) { NW_g_base = a; NW_g_quote = b; }
   else
   {
      NW_g_base  = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_BASE);
      NW_g_quote = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
      StringToUpper(NW_g_base);
      StringToUpper(NW_g_quote);
   }
   string s = NW_InpCurrencies;
   StringToUpper(s);
   StringReplace(s, " ", "");
   StringReplace(s, ";", ",");
   if(s == "")
   {
      if(gold) s = "USD";
      else     s = (NW_g_base == NW_g_quote) ? NW_g_base : NW_g_base + "," + NW_g_quote;
   }
   string parts[];
   int n = StringSplit(s, ',', parts);
   ArrayResize(NW_g_curs, 0);
   NW_g_ncur = 0;
   for(int i = 0; i < n; i++)
   {
      if(StringLen(parts[i]) != 3) continue;
      bool dup = false;
      for(int k = 0; k < NW_g_ncur; k++) if(NW_g_curs[k] == parts[i]) dup = true;
      if(dup) continue;
      ArrayResize(NW_g_curs, NW_g_ncur + 1);
      NW_g_curs[NW_g_ncur] = parts[i];
      NW_g_ncur++;
   }
   if(NW_g_ncur == 0)
   {
      ArrayResize(NW_g_curs, 1);
      NW_g_curs[0] = "USD";
      NW_g_ncur = 1;
   }
}

// surprise z = (A - F) / stdev of this event's last 12 (A - F); too little history: any non-zero surprise = 1
double NW_SurpriseZ(ulong eid, datetime tm, double s)
{
   if(s == 0) return 0;
   MqlCalendarValue h[];
   double d[];
   int m = 0;
   if(CalendarValueHistoryByEvent(eid, h, tm - (datetime)(5 * 365 * 86400), tm - 60))
   {
      int n = ArraySize(h);
      for(int i = n - 1; i >= 0 && m < 12; i--)
      {
         if(h[i].actual_value == LONG_MIN || h[i].forecast_value == LONG_MIN) continue;
         ArrayResize(d, m + 1);
         d[m] = (double)(h[i].actual_value - h[i].forecast_value) / 1000000.0;
         m++;
      }
   }
   if(m < 4) return s > 0 ? 1.0 : -1.0;
   double mean = 0, var = 0;
   for(int i = 0; i < m; i++) mean += d[i];
   mean /= m;
   for(int i = 0; i < m; i++) var += (d[i] - mean) * (d[i] - mean);
   double sd = MathSqrt(var / (m - 1));
   if(sd <= 0) return s > 0 ? 1.0 : -1.0;
   return s / sd;
}

void NW_LoadNews()
{
   NW_g_nev = 0;
   ArrayResize(NW_g_ev, 0);
   NW_g_now = TimeTradeServer();
   NW_g_loadOk = false;
   if(NW_g_tester) return;
   int backH = NW_IMax(NW_IMax(NW_InpHoursBack, NW_VOTE_HOURS), NW_InpDays * 24);
   datetime from = NW_g_now - (datetime)(backH * 3600);
   datetime to   = NW_g_now + (datetime)(NW_InpHoursAhead * 3600);
   int minImp = (NW_InpMinImportance == NW_NWI_HIGH) ? 3 : 2;
   for(int c = 0; c < NW_g_ncur; c++)
   {
      MqlCalendarValue vals[];
      ResetLastError();
      if(!CalendarValueHistory(vals, from, to, NULL, NW_g_curs[c]))
      {
         NW_g_err = GetLastError();
         continue;
      }
      NW_g_loadOk = true;
      int n = ArraySize(vals);
      for(int i = 0; i < n; i++)
      {
         MqlCalendarEvent ev;
         if(!CalendarEventById(vals[i].event_id, ev)) continue;
         int imp = NW_ImpOf(ev.importance);
         if(imp < minImp) continue;
         int k = NW_g_nev;
         ArrayResize(NW_g_ev, k + 1, 64);
         NW_g_ev[k].tm    = vals[i].time;
         NW_g_ev[k].cur   = NW_g_curs[c];
         NW_g_ev[k].nm    = ev.name;
         NW_g_ev[k].imp   = imp;
         NW_g_ev[k].exact = (ev.time_mode == CALENDAR_TIMEMODE_DATETIME);
         NW_g_ev[k].hasA  = (vals[i].actual_value != LONG_MIN);
         NW_g_ev[k].hasF  = (vals[i].forecast_value != LONG_MIN);
         NW_g_ev[k].hasP  = (vals[i].prev_value != LONG_MIN);
         NW_g_ev[k].act   = NW_g_ev[k].hasA ? vals[i].actual_value / 1000000.0 : 0.0;
         NW_g_ev[k].fc    = NW_g_ev[k].hasF ? vals[i].forecast_value / 1000000.0 : 0.0;
         NW_g_ev[k].prv   = NW_g_ev[k].hasP ? vals[i].prev_value / 1000000.0 : 0.0;
         int ip = 0;
         if(vals[i].impact_type == CALENDAR_IMPACT_POSITIVE) ip = 1;
         if(vals[i].impact_type == CALENDAR_IMPACT_NEGATIVE) ip = -1;
         NW_g_ev[k].impact = ip;
         int dg = (int)ev.digits;
         if(dg > 6) dg = 6;
         if(dg < 0) dg = 0;
         NW_g_ev[k].dig  = dg;
         NW_g_ev[k].unit = NW_UnitStr(ev);
         NW_g_ev[k].eid  = vals[i].event_id;
         string up = ev.name;
         StringToUpper(up);
         bool rate = (StringFind(up, "FOMC") >= 0 || StringFind(up, "INTEREST RATE") >= 0 || StringFind(up, "RATE DECISION") >= 0
                      || StringFind(up, "MONETARY POLICY") >= 0 || StringFind(up, "CASH RATE") >= 0);
         bool talk = (StringFind(up, "SPEECH") >= 0 || StringFind(up, "SPEAKS") >= 0 || StringFind(up, "TESTIMONY") >= 0
                      || StringFind(up, "PRESS CONFERENCE") >= 0 || StringFind(up, "MINUTES") >= 0);
         NW_g_ev[k].cb    = rate;
         NW_g_ev[k].nodir = rate || talk;
         NW_g_ev[k].zs    = 0;
         NW_g_ev[k].zok   = false;
         NW_g_nev++;
      }
   }
   // sort by time (insertion sort, small arrays)
   for(int i = 1; i < NW_g_nev; i++)
   {
      NW_SNewsItem tmp;
      tmp = NW_g_ev[i];
      int j = i - 1;
      while(j >= 0 && NW_g_ev[j].tm > tmp.tm)
      {
         NW_g_ev[j + 1] = NW_g_ev[j];
         j--;
      }
      NW_g_ev[j + 1] = tmp;
   }
   // surprise z only for released high-impact events inside the vote window
   datetime zlim = NW_g_now - (datetime)(NW_VOTE_HOURS * 3600);
   for(int i = 0; i < NW_g_nev; i++)
   {
      if(NW_g_ev[i].imp < 3 || !NW_g_ev[i].hasA || !NW_g_ev[i].hasF || NW_g_ev[i].tm > NW_g_now || NW_g_ev[i].tm < zlim) continue;
      NW_g_ev[i].zs  = NW_SurpriseZ(NW_g_ev[i].eid, NW_g_ev[i].tm, NW_g_ev[i].act - NW_g_ev[i].fc);
      NW_g_ev[i].zok = true;
   }
}

void NW_ComputeVote()
{
   NW_g_vote = 0;
   NW_g_blackout = false;
   NW_g_blackTxt = "";
   NW_g_state = NW_ST_CLEAR;
   NW_g_score = 0;
   NW_g_voteWhy = "no recent high-impact surprise";
   if(NW_g_tester) { NW_g_voteWhy = "calendar not available in the strategy tester"; return; }
   // state: PRE (T-pre .. T), LIVE (T .. T+after), POST (1 h after the window), else CLEAR
   int bi = -1, bpr = 0;
   long best = 0;
   for(int i = 0; i < NW_g_nev; i++)
   {
      if(NW_g_ev[i].imp < 3 || !NW_g_ev[i].exact) continue;
      long d = (long)(NW_g_now - NW_g_ev[i].tm);
      long after = (long)NW_AfterMin(i) * 60;
      int st = NW_ST_CLEAR;
      if(d < 0 && -d <= (long)NW_InpBlackoutPre * 60) st = NW_ST_PRE;
      else if(d >= 0 && d <= after)                st = NW_ST_LIVE;
      else if(d > after && d <= after + 3600)      st = NW_ST_POST;
      if(st == NW_ST_CLEAR) continue;
      int pr = (st == NW_ST_LIVE) ? 3 : (st == NW_ST_PRE ? 2 : 1);
      if(bi < 0 || pr > bpr || (pr == bpr && NW_LAbs(d) < best)) { bi = i; bpr = pr; best = NW_LAbs(d); NW_g_state = st; }
   }
   if(NW_g_state == NW_ST_PRE || NW_g_state == NW_ST_LIVE)
   {
      long dd = (long)(NW_g_ev[bi].tm - NW_g_now);
      NW_g_blackout = true;
      if(dd >= 0) NW_g_blackTxt = NW_g_ev[bi].cur + " " + NW_g_ev[bi].nm + " in " + IntegerToString(dd / 60) + " min";
      else        NW_g_blackTxt = NW_g_ev[bi].cur + " " + NW_g_ev[bi].nm + " released " + IntegerToString((-dd) / 60) + " min ago";
      NW_g_voteWhy = "NEWS BLACKOUT: " + NW_g_blackTxt;
      return;
   }
   // directional vote only from meaningful surprises (|z| >= 1), sign from impact_type, 60-min half-life, max 4 h
   datetime lim = NW_g_now - (datetime)(NW_VOTE_HOURS * 3600);
   double sc = 0;
   string why = "";
   for(int i = NW_g_nev - 1; i >= 0; i--)
   {
      if(NW_g_ev[i].tm > NW_g_now || NW_g_ev[i].tm < lim) continue;
      if(NW_g_ev[i].imp < 3 || !NW_g_ev[i].hasA || NW_g_ev[i].impact == 0 || NW_g_ev[i].nodir || !NW_g_ev[i].zok) continue;
      if(MathAbs(NW_g_ev[i].zs) < 1.0) continue;
      int v = NW_SymDir(NW_g_ev[i].cur, NW_g_ev[i].impact);
      if(v == 0) continue;
      double ageMin = (double)(NW_g_now - NW_g_ev[i].tm) / 60.0;
      sc += v * MathPow(0.5, ageMin / 60.0) * MathMin(MathAbs(NW_g_ev[i].zs), 3.0);
      if(why == "")
         why = NW_g_ev[i].cur + " " + NW_g_ev[i].nm + (NW_g_ev[i].impact > 0 ? " positive" : " negative") + " for " + NW_g_ev[i].cur
               + StringFormat(" (z %+.1f, ", NW_g_ev[i].zs) + NW_Dur((long)(NW_g_now - NW_g_ev[i].tm)) + " ago)";
   }
   NW_g_score = sc;
   if(sc >= 0.5)       NW_g_vote = 1;
   else if(sc <= -0.5) NW_g_vote = -1;
   if(why != "") NW_g_voteWhy = why + StringFormat(" score %+.2f", sc) + (NW_g_vote == 0 ? " - decayed" : "");
}

void NW_Compute()
{
   NW_LoadNews();
   NW_ComputeVote();
   if(NW_g_total > 0 && ArraySize(NW_g_buf) >= NW_g_total)
   {
      ArrayInitialize(NW_g_buf, EMPTY_VALUE);
      NW_g_buf[NW_g_total - 1] = NW_g_vote;
   }
}

//==================================================================
// DRAWING
//==================================================================
void NW_DrawAll()
{
   ObjectsDeleteAll(0, NW_PFX + "o");
   NW_g_obj = 0;
   if(NW_g_total < 50) return;
   datetime from = NW_g_now - (datetime)(NW_InpDays * 86400);
   datetime to   = NW_g_now + (datetime)(NW_InpHoursAhead * 3600);
   double hi = -DBL_MAX, lo = DBL_MAX;
   for(int i = NW_IMax(0, NW_g_total - 200); i < NW_g_total; i++) { hi = MathMax(hi, NW_g_h[i]); lo = MathMin(lo, NW_g_l[i]); }
   double rng = MathMax(hi - lo, 10 * _Point);
   datetime lastT = 0, lastBlk = 0;
   int stack = 0;
   for(int i = 0; i < NW_g_nev; i++)
   {
      if(NW_g_ev[i].tm < from || NW_g_ev[i].tm > to) continue;
      if(NW_g_ev[i].tm == lastT) stack++;
      else { stack = 0; lastT = NW_g_ev[i].tm; }
      bool fut = (NW_g_ev[i].tm > NW_g_now);
      color c = NW_ImpClr(NW_g_ev[i].imp);
      string nm = NW_g_ev[i].cur + " " + NW_g_ev[i].nm;
      if(NW_On(NW_T_LINES))
      {
         NW_VL(NW_g_ev[i].tm, c, fut ? STYLE_DASH : STYLE_DOT, nm);
         NW_Txt(NW_g_ev[i].tm, hi - stack * rng * 0.035, " " + nm, c, 7, ANCHOR_LEFT_UPPER);
      }
      if(NW_On(NW_T_BLACK) && NW_g_ev[i].imp >= 3 && NW_g_ev[i].exact && NW_g_ev[i].tm != lastBlk)
      {
         lastBlk = NW_g_ev[i].tm;
         datetime b1 = NW_g_ev[i].tm - (datetime)(NW_InpBlackoutPre * 60);
         datetime b2 = NW_g_ev[i].tm + (datetime)(NW_AfterMin(i) * 60);
         NW_Shade(b1, hi + rng, b2, lo - rng, NW_InpBlackoutColor);
         NW_Txt(b1, lo, "NEWS BLACKOUT", NW_InpHighColor, 6, ANCHOR_LEFT_UPPER);
      }
      if(NW_On(NW_T_SURP) && !fut && NW_g_ev[i].hasA)
      {
         int sh = iBarShift(_Symbol, PERIOD_CURRENT, NW_g_ev[i].tm, false);
         if(sh >= 0)
         {
            double p = iHigh(_Symbol, PERIOD_CURRENT, sh) + rng * 0.02 + stack * rng * 0.035;
            int sd = NW_SymDir(NW_g_ev[i].cur, NW_g_ev[i].impact);
            color sc = (sd != 0) ? NW_DirClr(sd) : (NW_g_ev[i].impact > 0 ? NW_InpBullColor : (NW_g_ev[i].impact < 0 ? NW_InpBearColor : clrSilver));
            NW_Txt(NW_g_ev[i].tm, p, NW_SurpTxt(i), sc, 7, ANCHOR_LOWER);
         }
      }
   }
   ObjectsDeleteAll(0, NW_PFX + "D_");
   NW_g_prevRows = 0;
   ObjectsDeleteAll(0, NW_PFX + "B_");
   NW_DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string NW_GVName(int i) { return NW_PFX + IntegerToString(ChartID()) + "_" + IntegerToString(i); }
void NW_LoadStates() { for(int i = 0; i < NW_NB; i++) { string n = NW_GVName(i); NW_g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : true; } }
void NW_SaveStates() { for(int i = 0; i < NW_NB; i++) GlobalVariableSet(NW_GVName(i), NW_g_on[i] ? 1.0 : 0.0); }
int  NW_PanelX()     { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - NW_InpPanelW - 10; }

void NW_DrawButtons()
{
   int h = 18, gap = 2;
   int cols = NW_InpPanelRight ? NW_Cols() : NW_NB;
   int bw = NW_InpPanelRight ? (NW_InpPanelW - gap * (cols - 1)) / cols : 90;
   int x0 = NW_InpPanelRight ? NW_PanelX() : NW_InpBtnX;
   int y0 = NW_InpPanelRight ? NW_InpPanelY : NW_InpBtnY;
   for(int i = 0; i < NW_NB; i++)
   {
      string n = NW_PFX + "B_" + IntegerToString(i);
      if(!NW_BtnShown(i)) { ObjectDelete(0, n); continue; }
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
      ObjectSetString(0, n, OBJPROP_TEXT, NW_g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, NW_g_btnTip[i]);
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, NW_g_on[i] ? C'25,70,120' : C'45,45,55');
      ObjectSetInteger(0, n, OBJPROP_COLOR, NW_g_on[i] ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void NW_AddRow(string k, string v, color c, int t)
{
   ArrayResize(NW_g_dk, NW_g_dn + 1); ArrayResize(NW_g_dv, NW_g_dn + 1); ArrayResize(NW_g_dc, NW_g_dn + 1); ArrayResize(NW_g_dt, NW_g_dn + 1);
   NW_g_dk[NW_g_dn] = k; NW_g_dv[NW_g_dn] = v; NW_g_dc[NW_g_dn] = c; NW_g_dt[NW_g_dn] = t; NW_g_dn++;
}

void NW_WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[]; int t[];
   int n = 0;
   for(int i = 0; i < NW_g_dn; i++)
   {
      string key = NW_g_dk[i], val = NW_g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (NW_g_dt[i] == 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1); ArrayResize(t, n + 1);
         k[n] = key; v[n] = part; c[n] = NW_g_dc[i]; t[n] = NW_g_dt[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(NW_g_dk, n); ArrayResize(NW_g_dv, n); ArrayResize(NW_g_dc, n); ArrayResize(NW_g_dt, n);
   for(int i = 0; i < n; i++) { NW_g_dk[i] = k[i]; NW_g_dv[i] = v[i]; NW_g_dc[i] = c[i]; NW_g_dt[i] = t[i]; }
   NW_g_dn = n;
}

void NW_Lbl(string n, int x, int y, string txt, color c, int sz)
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

void NW_DrawPanel(double px)
{
   if(!NW_On(NW_T_PANEL) || NW_g_total < 50 || !NW_BtnShown(0))
   {
      ObjectsDeleteAll(0, NW_PFX + "D_");
      NW_g_prevRows = 0;
      return;
   }
   NW_g_dn = 0;
   color txt = C'200,205,215', acc = clrGold;
   datetime now = TimeTradeServer();
   NW_AddRow("NEWS - ECONOMIC CALENDAR", "", acc, 1);
   NW_AddRow("NEWS VOTE", NW_DirStr(NW_g_vote), NW_DirClr(NW_g_vote), 0);
   NW_AddRow("Why", NW_g_voteWhy, NW_g_blackout ? NW_InpHighColor : txt, 0);
   if(NW_g_blackout) NW_AddRow("!! BLACKOUT !!", NW_g_blackTxt + " - no new trades", NW_InpHighColor, 0);
   NW_AddRow("News state", NW_StateStr(NW_g_state), NW_g_blackout ? NW_InpHighColor : txt, 0);
   string cl = "";
   for(int i = 0; i < NW_g_ncur; i++) cl += (i > 0 ? "," : "") + NW_g_curs[i];
   NW_AddRow("Currencies", cl + (NW_InpMinImportance == NW_NWI_HIGH ? "  (high only)" : "  (moderate + high)"), txt, 0);
   NW_AddRow("Server time", TimeToString(now, TIME_DATE | TIME_MINUTES), txt, 0);
   if(NW_g_tester)        NW_AddRow("Calendar", "not available in the strategy tester", clrOrangeRed, 0);
   else if(!NW_g_loadOk)  NW_AddRow("Calendar", "no data yet (error " + IntegerToString(NW_g_err) + "), retry every 60 s", clrOrangeRed, 0);

   if(NW_On(NW_T_UP))
   {
      NW_AddRow("UPCOMING (next " + IntegerToString(NW_InpHoursAhead) + "h)", "", acc, 2);
      int cnt = 0;
      datetime lim = now + (datetime)(NW_InpHoursAhead * 3600);
      for(int i = 0; i < NW_g_nev && cnt < NW_MAX_UP; i++)
      {
         if(NW_g_ev[i].tm < now || NW_g_ev[i].tm > lim) continue;
         cnt++;
         string k = TimeToString(NW_g_ev[i].tm, TIME_MINUTES) + " in " + NW_Dur((long)(NW_g_ev[i].tm - now));
         string v = NW_g_ev[i].cur + " " + NW_ImpStr(NW_g_ev[i].imp) + " " + NW_g_ev[i].nm;
         if(NW_g_ev[i].hasF) v += "  F " + NW_ValStr(NW_g_ev[i].fc, NW_g_ev[i].dig, NW_g_ev[i].unit);
         if(NW_g_ev[i].hasP) v += "  P " + NW_ValStr(NW_g_ev[i].prv, NW_g_ev[i].dig, NW_g_ev[i].unit);
         NW_AddRow(k, v, NW_ImpClr(NW_g_ev[i].imp), 0);
      }
      if(cnt == 0) NW_AddRow("-", "no events", clrDimGray, 0);
   }

   NW_AddRow("RELEASED (last " + IntegerToString(NW_InpHoursBack) + "h)", "", acc, 2);
   int cnt2 = 0;
   datetime lim2 = now - (datetime)(NW_InpHoursBack * 3600);
   for(int i = NW_g_nev - 1; i >= 0 && cnt2 < NW_MAX_REL; i--)
   {
      if(NW_g_ev[i].tm > now || NW_g_ev[i].tm < lim2) continue;
      cnt2++;
      string k = TimeToString(NW_g_ev[i].tm, TIME_MINUTES) + " " + NW_Dur((long)(now - NW_g_ev[i].tm)) + " ago";
      string v = NW_g_ev[i].cur + " " + NW_ImpStr(NW_g_ev[i].imp) + " " + NW_g_ev[i].nm + ": ";
      if(NW_g_ev[i].hasA)
      {
         v += "A " + NW_ValStr(NW_g_ev[i].act, NW_g_ev[i].dig, NW_g_ev[i].unit);
         if(NW_g_ev[i].hasF) v += " vs F " + NW_ValStr(NW_g_ev[i].fc, NW_g_ev[i].dig, NW_g_ev[i].unit);
         v += " " + NW_SignStr(i);
         if(NW_g_ev[i].zok) v += StringFormat(" z %+.1f", NW_g_ev[i].zs);
         if(NW_g_ev[i].nodir) v += " (no vote)";
      }
      else v += "actual pending";
      int sd = NW_SymDir(NW_g_ev[i].cur, NW_g_ev[i].impact);
      NW_AddRow(k, v, sd != 0 ? NW_DirClr(sd) : txt, 0);
   }
   if(cnt2 == 0) NW_AddRow("-", "none", clrDimGray, 0);
   NW_AddRow("Vote rule", "blackout " + IntegerToString(NW_InpBlackoutPre) + " min before to " + IntegerToString(NW_InpBlackoutMin) + " min after high impact ("
          + IntegerToString(NW_InpBlackoutCB) + " for FOMC / rates) = 0; else surprises |z| >= 1 in the last " + IntegerToString(NW_VOTE_HOURS)
          + "h, 60 min half-life: good for base = up, good for quote = down (gold: USD reversed); FOMC / speeches never vote", clrDimGray, 0);
   NW_AddRow("Note", "the economic calendar works live only - not in the Strategy Tester", clrDimGray, 0);

   int rows = NW_InpPanelRight ? (NW_NB + NW_Cols() - 1) / NW_Cols() : 1;
   int rh = NW_InpFontSize + 7, W = NW_InpPanelRight ? NW_InpPanelW : 380;
   int x = NW_InpPanelRight ? NW_PanelX() : NW_InpBtnX;
   int y = (NW_InpPanelRight ? NW_InpPanelY : NW_InpBtnY) + rows * 20 + 4;
   int vx = 122;
   NW_WrapRows((int)((W - vx - 8) / (NW_InpFontSize * 0.75)));
   string bg = NW_PFX + "D_bg";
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
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, NW_g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < NW_g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = NW_PFX + "D_k" + IntegerToString(i), vn = NW_PFX + "D_v" + IntegerToString(i);
      if(NW_g_dt[i] == 1)      { NW_Lbl(kn, x + 10, yy, NW_g_dk[i], NW_g_dc[i], NW_InpFontSize + 1); NW_Lbl(vn, x + 10, yy, " ", txt, NW_InpFontSize); }
      else if(NW_g_dt[i] == 2) { NW_Lbl(kn, x + 8, yy + 2, "-- " + NW_g_dk[i] + " --", NW_g_dc[i], NW_InpFontSize); NW_Lbl(vn, x + 10, yy, " ", txt, NW_InpFontSize); }
      else                  { NW_Lbl(kn, x + 10, yy, NW_g_dk[i], C'140,150,170', NW_InpFontSize); NW_Lbl(vn, x + vx, yy, NW_g_dv[i], NW_g_dc[i], NW_InpFontSize); }
   }
   for(int i = NW_g_dn; i < NW_g_prevRows; i++)
   {
      ObjectDelete(0, NW_PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, NW_PFX + "D_v" + IntegerToString(i));
   }
   NW_g_prevRows = NW_g_dn;
}

//==================================================================
// HANDLERS
//==================================================================
int NW_OnInit()
{
   ObjectsDeleteAll(0, NW_PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(NW_BUF0 + 0, NW_g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(NW_BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   NW_g_symUp = ShortToString(0x25B2); NW_g_symDn = ShortToString(0x25BC);
   NW_g_tester = (MQLInfoInteger(MQL_TESTER) != 0);
   NW_ParseCurrencies();
   NW_LoadStates();
   NW_DrawButtons();
   EventSetTimer(60);
   IndicatorSetString(INDICATOR_SHORTNAME, "News Calendar");
   return(INIT_SUCCEEDED);
}

void NW_OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, NW_PFX);
   ChartRedraw();
}

void NW_OnTimer()
{
   if(NW_g_total < 50) return;
   NW_Compute();
   NW_DrawAll();
   NW_DrawPanel(NW_g_c[NW_g_total - 1]);
   ChartRedraw();
}

void NW_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && NW_g_total > 50) { NW_DrawButtons(); NW_DrawPanel(NW_g_c[NW_g_total - 1]); ChartRedraw(); return; }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = NW_PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= NW_NB) return;
   NW_g_on[i] = !NW_g_on[i];
   NW_SaveStates();
   NW_DrawButtons();
   if(NW_g_total > 50) { NW_DrawAll(); NW_DrawPanel(NW_g_c[NW_g_total - 1]); }
   ChartRedraw();
}

int NW_OnCalculate(const int rates_total,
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
   if(time[rates_total - 1] != NW_g_lastBar || prev_calculated == 0)
   {
      NW_g_lastBar = time[rates_total - 1];
      NW_g_total = rates_total;
      ArrayCopy(NW_g_h, high); ArrayCopy(NW_g_l, low);
      ArrayCopy(NW_g_c, close); ArrayCopy(NW_g_t, time);
      NW_Compute();
      NW_DrawAll();
   }
   else if(NW_g_total == rates_total)
   {
      NW_g_c[rates_total - 1] = close[rates_total - 1];
   }
   NW_DrawButtons();
   NW_DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// ENGINE RK  (generated from Indicators/Risk_Manager.mq5)
//==================================================================

//+------------------------------------------------------------------+
//|                                                 Risk_Manager.mq5 |
//|   "RISK" - professional desk / prop-firm risk rules              |
//|                                                                  |
//|   LOT CALC    : lot size from % of equity and an ATR (or fixed)  |
//|                 stop, rounded DOWN to the volume step            |
//|   BUY / SELL  : trade plan from the current price: entry, SL,    |
//|   PLAN          TP (reward:risk) with money at risk / to gain    |
//|   EDGE        : spread cost vs stop, expectancy (R), Kelly,      |
//|                 suggested risk, risk-of-ruin hint                |
//|   DAILY GUARD : daily loss limit + max drawdown from peak equity |
//|                 OK / CAUTION / STOP TRADING banner               |
//|   Tool only: the vote is always 0 (no buy / sell signal).        |
//|   Buffer "RISK" = suggested lot size on the last bar.            |
//+------------------------------------------------------------------+

//==================================================================
// INPUTS
//==================================================================
input group "[RK] === Risk per trade ==="
input double RK_InpRiskPct        = 1.0;    // Risk per trade (% of equity)
input double RK_InpSLATR          = 1.5;    // Stop distance = x ATR
input int    RK_InpSLPoints       = 0;      // Fixed stop in points (> 0 overrides the ATR stop)
input double RK_InpRR             = 2.0;    // Reward : risk (TP = RR x stop)
input double RK_InpWinRate        = 50.0;   // Win rate % (expectancy / Kelly; paste the suite's measured rate)
input int    RK_InpTrades         = 50;     // Trades behind that win rate (Wilson lower bound)
input double RK_InpCommission     = 0.0;    // Commission per lot, round turn (account currency)
input int    RK_InpATRPeriod      = 14;     // ATR period (chart timeframe)

input group "[RK] === Prop-firm guard ==="
input double RK_InpInitBalance    = 0.0;    // Initial account balance (0 = use start-of-day equity)
input double RK_InpDailyLossPct   = 4.0;    // Daily loss limit (% of initial balance, on equity)
input double RK_InpMaxDrawdownPct = 8.0;    // Max drawdown (% from peak equity)

input group "[RK] === Plan / Panel ==="
input int    RK_InpPlanBars       = 20;     // BUY / SELL plan length (bars into the future)
input int    RK_InpBtnX           = 10;     // Buttons X (left layout)
input int    RK_InpBtnY           = 20;     // Buttons Y (left layout)
input int    RK_InpFontSize       = 8;      // Panel font size
input bool   RK_InpPanelRight     = true;   // Panel on the right side of the chart
input int    RK_InpPanelY         = 20;     // Panel Y (right side)
input int    RK_InpPanelW         = 300;    // Panel + buttons width (right side)
input int    RK_InpBtnCols        = 3;      // Button columns above the panel

input group "[RK] === Colors ==="
input color  RK_InpBullColor      = C'38,166,154';
input color  RK_InpBearColor      = C'239,83,80';
input color  RK_InpEntryColor     = clrSilver;
input color  RK_InpLotColor       = clrGold;

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define RK_PFX      "RISK_"
#define RK_NB       5
#define RK_T_BUY    0
#define RK_T_SELL   1
#define RK_T_LOT    2
#define RK_T_GUARD  3
#define RK_T_PANEL  4

string RK_g_btnTxt[RK_NB] = {"BUY PLAN","SELL PLAN","LOT CALC","DAILY GUARD","PANEL"};
string RK_g_btnTip[RK_NB] = {
 "Buy plan from the current ask: entry, stop-loss and take-profit (reward:risk) with lots and money at risk.",
 "Sell plan from the current bid: entry, stop-loss and take-profit (reward:risk) with lots and money at risk.",
 "Lot calculator: lot size for the % of equity you risk and the ATR (or fixed) stop, shown at the price.",
 "Daily guard (prop-firm rules): daily loss limit and max drawdown from peak equity. OK / CAUTION / STOP TRADING.",
 "Show / hide the RISK panel."};
bool   RK_g_on[RK_NB];


bool RK_On(int t)       { return RK_g_on[t] && (t == RK_T_PANEL || Hub_Visible(10)); }
bool RK_BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 10; }

double   RK_g_buf[];
double   RK_g_h[], RK_g_l[], RK_g_c[];
datetime RK_g_t[];
int      RK_g_total = 0;
datetime RK_g_lastBar = 0;
int      RK_g_obj = 0, RK_g_prevRows = 0;
double   RK_g_planPx = 0;

// account / position size
double RK_g_bal = 0, RK_g_eq = 0, RK_g_riskMoney = 0;
string RK_g_cur = "", RK_g_curSym = "$";
double RK_g_atr = 0, RK_g_slDist = 0, RK_g_perLot = 0, RK_g_rawLots = 0, RK_g_lots = 0, RK_g_riskLots = 0, RK_g_rewardLots = 0;
int    RK_g_volDig = 2;
bool   RK_g_minOver = false;
double RK_g_spreadPts = 0, RK_g_spreadPct = 0;
// edge
double RK_g_exp = 0, RK_g_kelly = 0, RK_g_qKelly = 0, RK_g_sugRisk = 0, RK_g_ror = 0, RK_g_beWin = 0, RK_g_pL = 0, RK_g_cost = 0;
double RK_g_floor = 0;
// daily guard
double RK_g_dayEq = 0, RK_g_peakEq = 0, RK_g_dayPL = 0, RK_g_dayPct = 0, RK_g_ddPct = 0, RK_g_dayUsed = 0, RK_g_ddUsed = 0, RK_g_room = 0;
int    RK_g_riskStatus = 0;
string RK_g_statusWhy = "";
// suite interface (tool, not a signal)
int    RK_g_vote = 0;
string RK_g_voteWhy = "risk tool";

string RK_g_dk[]; string RK_g_dv[]; color RK_g_dc[]; int RK_g_dt[]; int RK_g_dn = 0;

//==================================================================
// HELPERS
//==================================================================
int    RK_IMax(int a, int b) { return a > b ? a : b; }
int    RK_IMin(int a, int b) { return a < b ? a : b; }
string RK_Px(double p)       { return DoubleToString(p, _Digits); }
datetime RK_FT(int bars)     { return RK_g_t[RK_g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string RK_NewName()          { RK_g_obj++; return RK_PFX + "o" + IntegerToString(RK_g_obj); }
string RK_LotStr(double v)   { return DoubleToString(v, RK_g_volDig); }
string RK_Money(double v)    { return (v < 0 ? "-" : "") + RK_g_curSym + DoubleToString(MathAbs(v), 2); }
string RK_SMoney(double v)   { return (v < 0 ? "-" : "+") + RK_g_curSym + DoubleToString(MathAbs(v), 2); }
color  RK_UseClr(double u)   { return u >= 100.0 ? RK_InpBearColor : (u > 50.0 ? clrOrange : RK_InpBullColor); }

string RK_StatusTxt(int s)
{
   if(s >= 2) return "STOP TRADING";
   if(s == 1) return "CAUTION";
   return "OK";
}

color RK_StatusClr(int s)
{
   if(s >= 2) return C'170,30,30';
   if(s == 1) return C'175,110,0';
   return C'20,110,60';
}

int RK_VolDigits(double step)
{
   int d = 0;
   double s = step;
   while(d < 8 && s > 0 && MathAbs(s - MathRound(s)) > 1e-8) { s *= 10.0; d++; }
   return d;
}

void RK_HL(datetime t1, datetime t2, double p, color c, ENUM_LINE_STYLE st, int w)
{
   string n = RK_NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void RK_Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = RK_NewName();
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, p)) return;
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void RK_Zone(datetime t1, double p1, datetime t2, double p2, color c)
{
   string n = RK_NewName();
   if(!ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, true);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

//==================================================================
// COMPUTE
//==================================================================
// ATR = simple average of the true range of the last closed bars (as the MT5 ATR)
void RK_ComputeATR()
{
   RK_g_atr = 0;
   int n = RK_InpATRPeriod;
   if(n < 1 || RK_g_total < n + 2) return;
   double s = 0;
   for(int i = RK_g_total - 1 - n; i < RK_g_total - 1; i++)
      s += MathMax(RK_g_h[i], RK_g_c[i - 1]) - MathMin(RK_g_l[i], RK_g_c[i - 1]);
   RK_g_atr = s / n;
}

// daily loss limit + drawdown from peak equity (GlobalVariables survive restarts)
void RK_ComputeGuard()
{
   RK_g_bal = AccountInfoDouble(ACCOUNT_BALANCE);
   RK_g_eq  = AccountInfoDouble(ACCOUNT_EQUITY);
   RK_g_riskStatus = 0;
   RK_g_statusWhy = "no account data";
   if(RK_g_eq <= 0) return;
   MqlDateTime d;
   TimeToStruct(TimeTradeServer(), d);
   string acc = "_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN));
   string key = RK_PFX + "dayEq_" + StringFormat("%04d%02d%02d", d.year, d.mon, d.day) + acc;
   if(!GlobalVariableCheck(key)) GlobalVariableSet(key, RK_g_eq);
   RK_g_dayEq = GlobalVariableGet(key);
   if(RK_g_dayEq <= 0) RK_g_dayEq = RK_g_eq;
   string pk = RK_PFX + "peakEq" + acc;
   RK_g_peakEq = GlobalVariableCheck(pk) ? GlobalVariableGet(pk) : 0.0;
   if(RK_g_eq > RK_g_peakEq) { RK_g_peakEq = RK_g_eq; GlobalVariableSet(pk, RK_g_peakEq); }
   RK_g_dayPL  = RK_g_eq - RK_g_dayEq;
   RK_g_dayPct = 100.0 * RK_g_dayPL / RK_g_dayEq;
   RK_g_ddPct  = (RK_g_peakEq > 0) ? 100.0 * (RK_g_peakEq - RK_g_eq) / RK_g_peakEq : 0.0;
   // prop-firm daily floor on EQUITY (floating P/L included): start-of-day equity - DailyLoss% of the initial balance
   double base   = (RK_InpInitBalance > 0) ? RK_InpInitBalance : RK_g_dayEq;
   double dayLim = base * RK_InpDailyLossPct / 100.0;
   RK_g_floor = RK_g_dayEq - dayLim;
   RK_g_dayUsed = (dayLim > 0) ? 100.0 * MathMax(0.0, -RK_g_dayPL) / dayLim : 0.0;
   RK_g_ddUsed  = (RK_InpMaxDrawdownPct > 0) ? 100.0 * RK_g_ddPct / RK_InpMaxDrawdownPct : 0.0;
   double u = MathMax(RK_g_dayUsed, RK_g_ddUsed);
   RK_g_riskStatus = (u >= 100.0) ? 2 : (u > 50.0 ? 1 : 0);
   RK_g_statusWhy = StringFormat("daily %.0f%% / DD %.0f%% of limit used", RK_g_dayUsed, RK_g_ddUsed);
   // buffer = money that can still be lost before the first limit is hit
   double dayRoom = RK_g_eq - RK_g_floor;
   double ddRoom  = RK_g_peakEq * RK_InpMaxDrawdownPct / 100.0 - (RK_g_peakEq - RK_g_eq);
   RK_g_room = MathMax(0.0, MathMin(dayRoom, ddRoom));
}

// Wilson LOWER bound (95%) of the win rate, costs in R, expectancy, Kelly ceiling, risk-of-ruin hint
void RK_ComputeEdge()
{
   double p  = MathMax(0.0, MathMin(1.0, RK_InpWinRate / 100.0));
   double rr = MathMax(0.01, RK_InpRR);
   double n  = (double)RK_IMax(1, RK_InpTrades), z = 1.96;
   RK_g_pL = (p + z * z / (2.0 * n) - z * MathSqrt(p * (1.0 - p) / n + z * z / (4.0 * n * n))) / (1.0 + z * z / n);
   RK_g_pL = MathMax(0.0, MathMin(1.0, RK_g_pL));
   RK_g_exp    = RK_g_pL * rr - (1.0 - RK_g_pL) - RK_g_cost;
   RK_g_kelly  = RK_g_pL - (1.0 - RK_g_pL) / rr;
   RK_g_qKelly = (RK_g_kelly > 0) ? 100.0 * RK_g_kelly / 4.0 : 0.0;
   RK_g_sugRisk = (RK_g_exp > 0) ? MathMin(RK_g_qKelly, RK_InpRiskPct) : 0.0;
   RK_g_beWin  = 100.0 * (1.0 + RK_g_cost) / (rr + 1.0);
   // diffusion approximation: P(ever losing C risk units) = exp(-2 * mu * C / var)
   double units = (RK_InpRiskPct > 0) ? RK_InpMaxDrawdownPct / RK_InpRiskPct : 0.0;
   double mg    = RK_g_exp + RK_g_cost;
   double var   = RK_g_pL * rr * rr + (1.0 - RK_g_pL) - mg * mg;
   if(RK_g_exp <= 0)    RK_g_ror = 100.0;
   else if(var <= 0) RK_g_ror = 0.0;
   else              RK_g_ror = 100.0 * MathExp(-2.0 * RK_g_exp * units / var);
}

void RK_ComputeRisk()
{
   RK_ComputeGuard();
   RK_g_cur = AccountInfoString(ACCOUNT_CURRENCY);
   RK_g_curSym = (RK_g_cur == "USD" || RK_g_cur == "") ? "$" : RK_g_cur + " ";
   RK_g_riskMoney = RK_g_eq * RK_InpRiskPct / 100.0;
   RK_g_slDist = (RK_InpSLPoints > 0) ? RK_InpSLPoints * _Point : RK_InpSLATR * RK_g_atr;
   if(RK_g_slDist < 0) RK_g_slDist = 0;
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   // loss of 1 lot over the stop: terminal profit calculator, fallback distance / tick size * tick value
   RK_g_perLot = 0.0;
   double pl = 0.0;
   if(RK_g_slDist > 0 && bid - RK_g_slDist > 0 && OrderCalcProfit(ORDER_TYPE_BUY, _Symbol, 1.0, bid, bid - RK_g_slDist, pl) && pl < 0)
      RK_g_perLot = -pl;
   else if(ts > 0 && RK_g_slDist > 0)
      RK_g_perLot = RK_g_slDist / ts * tv;
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   RK_g_volDig  = RK_VolDigits(step);
   RK_g_rawLots = (RK_g_perLot > 0) ? RK_g_riskMoney / RK_g_perLot : 0.0;
   double lots = (step > 0) ? MathFloor(RK_g_rawLots / step + 1e-7) * step : RK_g_rawLots;
   RK_g_minOver = (RK_g_perLot > 0 && lots < vmin);
   if(RK_g_minOver) lots = vmin;                       // smallest tradable size risks MORE than allowed
   if(vmax > 0 && lots > vmax) lots = vmax;
   RK_g_lots = NormalizeDouble(lots, RK_g_volDig);
   RK_g_riskLots   = RK_g_lots * RK_g_perLot;
   RK_g_rewardLots = RK_g_riskLots * RK_InpRR;
   double sp = (double)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * _Point;
   if(sp <= 0 && ask > bid && bid > 0) sp = ask - bid;
   RK_g_spreadPts = (_Point > 0) ? sp / _Point : 0.0;
   RK_g_spreadPct = (RK_g_slDist > 0) ? 100.0 * sp / RK_g_slDist : 0.0;
   // round-trip cost in R: (spread + commission per lot) / stop distance
   RK_g_cost = (RK_g_perLot > 0) ? RK_g_spreadPct / 100.0 + MathMax(0.0, RK_InpCommission) / RK_g_perLot : 0.0;
   RK_ComputeEdge();
   RK_g_vote = 0;
   RK_g_voteWhy = "risk tool";
}

void RK_Compute()
{
   RK_ComputeATR();
   RK_ComputeRisk();
}

//==================================================================
// DRAWING
//==================================================================
void RK_DrawPlans()
{
   ObjectsDeleteAll(0, RK_PFX + "o");
   RK_g_obj = 0;
   if(RK_g_total < 50) return;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0) bid = RK_g_c[RK_g_total - 1];
   if(ask <= 0) ask = bid;
   RK_g_planPx = bid;
   if(RK_g_slDist <= 0) return;
   datetime t0 = RK_g_t[RK_g_total - 1], t1 = RK_FT(RK_IMax(1, RK_InpPlanBars));
   double slPts = (_Point > 0) ? RK_g_slDist / _Point : 0.0;
   for(int k = 0; k < 2; k++)
   {
      int t = (k == 0) ? RK_T_BUY : RK_T_SELL;
      if(!RK_On(t)) continue;
      int dir = (k == 0) ? 1 : -1;
      double e  = (dir > 0) ? ask : bid;
      double sl = e - dir * RK_g_slDist, tp = e + dir * RK_g_slDist * RK_InpRR;
      RK_Zone(t0, e, t1, sl, C'70,28,32');
      RK_Zone(t0, e, t1, tp, C'18,62,55');
      RK_HL(t0, t1, e, RK_InpEntryColor, STYLE_DASH, 1);
      RK_HL(t0, t1, sl, RK_InpBearColor, STYLE_SOLID, 2);
      RK_HL(t0, t1, tp, RK_InpBullColor, STYLE_SOLID, 2);
      RK_Txt(t1, e, (dir > 0 ? "BUY " : "SELL ") + RK_Px(e) + StringFormat("  RR 1:%.1f", RK_InpRR), RK_InpEntryColor, 8, dir > 0 ? ANCHOR_RIGHT_UPPER : ANCHOR_RIGHT_LOWER);
      RK_Txt(t1, sl, "SL " + RK_Px(sl) + StringFormat(" (%.0f pts)", slPts) + " | lots " + RK_LotStr(RK_g_lots) + " | -" + RK_Money(RK_g_riskLots),
          RK_InpBearColor, 8, dir > 0 ? ANCHOR_RIGHT_UPPER : ANCHOR_RIGHT_LOWER);
      RK_Txt(t1, tp, "TP " + RK_Px(tp) + " | +" + RK_Money(RK_g_rewardLots), RK_InpBullColor, 8, dir > 0 ? ANCHOR_RIGHT_LOWER : ANCHOR_RIGHT_UPPER);
   }
   if(RK_On(RK_T_LOT) && RK_g_lots > 0)
   {
      double rp = (RK_g_eq > 0) ? 100.0 * RK_g_riskLots / RK_g_eq : 0.0;
      string s = "  LOT " + RK_LotStr(RK_g_lots) + " | risk " + RK_Money(RK_g_riskLots) + StringFormat(" (%.2f%%) | SL %.0f pts", rp, slPts);
      if(RK_g_minOver) s += " | MIN LOT > RISK";
      RK_Txt(t1, bid, s, RK_g_minOver ? RK_InpBearColor : RK_InpLotColor, 8, ANCHOR_LEFT);
   }
}

// coloured status banner at the bottom centre of the chart
void RK_DrawGuard()
{
   string bg = RK_PFX + "G_bg", tx = RK_PFX + "G_tx";
   if(!RK_On(RK_T_GUARD) || RK_g_total < 50)
   {
      ObjectDelete(0, bg);
      ObjectDelete(0, tx);
      return;
   }
   int W = 440, H = 22;
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   int x = RK_IMax(0, (cw - W) / 2), y = RK_IMax(0, ch - H - 10);
   if(ObjectFind(0, bg) < 0)
   {
      ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, bg, OBJPROP_ZORDER, 90);
   }
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, W);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, H);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, RK_StatusClr(RK_g_riskStatus));
   ObjectSetInteger(0, bg, OBJPROP_COLOR, clrWhite);
   if(ObjectFind(0, tx) < 0)
   {
      ObjectCreate(0, tx, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, tx, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, tx, OBJPROP_ANCHOR, ANCHOR_CENTER);
      ObjectSetInteger(0, tx, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, tx, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, tx, OBJPROP_ZORDER, 91);
      ObjectSetString(0, tx, OBJPROP_FONT, "Arial Bold");
   }
   string s = "DAILY GUARD: " + RK_StatusTxt(RK_g_riskStatus) +
              StringFormat("  |  today %+.2f%% (limit -%.1f%%)  |  DD %.2f%% (max %.1f%%)", RK_g_dayPct, RK_InpDailyLossPct, RK_g_ddPct, RK_InpMaxDrawdownPct);
   ObjectSetInteger(0, tx, OBJPROP_XDISTANCE, x + W / 2);
   ObjectSetInteger(0, tx, OBJPROP_YDISTANCE, y + H / 2);
   ObjectSetInteger(0, tx, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, tx, OBJPROP_COLOR, clrWhite);
   ObjectSetString(0, tx, OBJPROP_TEXT, s);
}

void RK_DrawAll()
{
   RK_DrawPlans();
   RK_DrawGuard();
   ObjectsDeleteAll(0, RK_PFX + "D_");
   RK_g_prevRows = 0;
   ObjectsDeleteAll(0, RK_PFX + "B_");
   RK_DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string RK_GVName(int i) { return RK_PFX + IntegerToString(ChartID()) + "_" + IntegerToString(i); }
void RK_LoadStates() { for(int i = 0; i < RK_NB; i++) { string n = RK_GVName(i); RK_g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : (i != RK_T_BUY && i != RK_T_SELL); } }
void RK_SaveStates() { for(int i = 0; i < RK_NB; i++) GlobalVariableSet(RK_GVName(i), RK_g_on[i] ? 1.0 : 0.0); }
int  RK_PanelX()     { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0) - RK_InpPanelW - 10; }

void RK_DrawButtons()
{
   int h = 18, gap = 2;
   int cols = RK_InpPanelRight ? RK_IMax(1, RK_InpBtnCols) : RK_NB;
   int bw = RK_InpPanelRight ? (RK_InpPanelW - gap * (cols - 1)) / cols : 90;
   int x0 = RK_InpPanelRight ? RK_PanelX() : RK_InpBtnX;
   int y0 = RK_InpPanelRight ? RK_InpPanelY : RK_InpBtnY;
   for(int i = 0; i < RK_NB; i++)
   {
      string n = RK_PFX + "B_" + IntegerToString(i);
      if(!RK_BtnShown(i)) { ObjectDelete(0, n); continue; }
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
      ObjectSetString(0, n, OBJPROP_TEXT, RK_g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, RK_g_btnTip[i]);
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, RK_g_on[i] ? C'25,70,120' : C'45,45,55');
      ObjectSetInteger(0, n, OBJPROP_COLOR, RK_g_on[i] ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void RK_AddRow(string k, string v, color c, int t)
{
   ArrayResize(RK_g_dk, RK_g_dn + 1); ArrayResize(RK_g_dv, RK_g_dn + 1); ArrayResize(RK_g_dc, RK_g_dn + 1); ArrayResize(RK_g_dt, RK_g_dn + 1);
   RK_g_dk[RK_g_dn] = k; RK_g_dv[RK_g_dn] = v; RK_g_dc[RK_g_dn] = c; RK_g_dt[RK_g_dn] = t; RK_g_dn++;
}

void RK_WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[]; int t[];
   int n = 0;
   for(int i = 0; i < RK_g_dn; i++)
   {
      string key = RK_g_dk[i], val = RK_g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (RK_g_dt[i] == 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1); ArrayResize(t, n + 1);
         k[n] = key; v[n] = part; c[n] = RK_g_dc[i]; t[n] = RK_g_dt[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(RK_g_dk, n); ArrayResize(RK_g_dv, n); ArrayResize(RK_g_dc, n); ArrayResize(RK_g_dt, n);
   for(int i = 0; i < n; i++) { RK_g_dk[i] = k[i]; RK_g_dv[i] = v[i]; RK_g_dc[i] = c[i]; RK_g_dt[i] = t[i]; }
   RK_g_dn = n;
}

void RK_Lbl(string n, int x, int y, string txt, color c, int sz)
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

void RK_DrawPanel(double px)
{
   if(!RK_On(RK_T_PANEL) || RK_g_total < 50 || !RK_BtnShown(0))
   {
      ObjectsDeleteAll(0, RK_PFX + "D_");
      RK_g_prevRows = 0;
      return;
   }
   RK_g_dn = 0;
   color txt = C'200,205,215', acc = clrGold;
   RK_AddRow("RISK MANAGER - PROP DESK RULES", "", acc, 1);
   RK_AddRow("STATUS", RK_StatusTxt(RK_g_riskStatus), RK_g_riskStatus == 0 ? RK_InpBullColor : (RK_g_riskStatus == 1 ? clrOrange : RK_InpBearColor), 0);
   RK_AddRow("Why", RK_g_statusWhy, txt, 0);

   RK_AddRow("ACCOUNT", "", acc, 2);
   RK_AddRow("Balance", RK_Money(RK_g_bal), txt, 0);
   RK_AddRow("Equity", RK_Money(RK_g_eq) + "  open " + RK_SMoney(RK_g_eq - RK_g_bal), RK_g_eq >= RK_g_bal ? txt : RK_InpBearColor, 0);

   RK_AddRow("POSITION SIZE", "", acc, 2);
   double slPts = (_Point > 0) ? RK_g_slDist / _Point : 0.0;
   double slAtr = (RK_g_atr > 0) ? RK_g_slDist / RK_g_atr : 0.0;
   double rp = (RK_g_eq > 0) ? 100.0 * RK_g_riskLots / RK_g_eq : 0.0;
   RK_AddRow("Risk / trade", StringFormat("%.2f%% = ", RK_InpRiskPct) + RK_Money(RK_g_riskMoney), txt, 0);
   RK_AddRow("ATR(" + IntegerToString(RK_InpATRPeriod) + ")", RK_Px(RK_g_atr) + StringFormat(" = %.0f pts", (_Point > 0) ? RK_g_atr / _Point : 0.0), txt, 0);
   if(RK_g_slDist > 0)
   {
      RK_AddRow("Stop loss", StringFormat("%.0f pts = %.2f ATR", slPts, slAtr) + (RK_InpSLPoints > 0 ? " (fixed)" : ""), txt, 0);
      RK_AddRow("Lot size", RK_LotStr(RK_g_lots) + " lots" + (RK_g_minOver ? "  MIN LOT > RISK" : StringFormat("  (exact %.3f)", RK_g_rawLots)),
             RK_g_minOver ? RK_InpBearColor : acc, 0);
      RK_AddRow("Real risk", RK_Money(RK_g_riskLots) + StringFormat(" = %.2f%% of equity", rp), rp > RK_InpRiskPct * 1.01 ? RK_InpBearColor : txt, 0);
      RK_AddRow("Take profit", StringFormat("%.0f pts = %.1fR  +", slPts * RK_InpRR, RK_InpRR) + RK_Money(RK_g_rewardLots), RK_InpBullColor, 0);
      RK_AddRow("Stop buy / sell", RK_Px(px - RK_g_slDist) + " / " + RK_Px(px + RK_g_slDist), txt, 0);
      RK_AddRow("Spread", StringFormat("%.0f pts = %.1f%% of stop", RK_g_spreadPts, RK_g_spreadPct) + (RK_g_spreadPct > 10.0 ? "  HIGH" : ""),
             RK_g_spreadPct > 10.0 ? clrOrange : txt, 0);
   }
   else RK_AddRow("Stop loss", "waiting for ATR / tick data...", clrSilver, 0);

   RK_AddRow(StringFormat("EDGE (win %.0f%% of %d, RR %.1f)", RK_InpWinRate, RK_InpTrades, RK_InpRR), "", acc, 2);
   RK_AddRow("Win rate low", StringFormat("%.1f%% (Wilson 95%% bound)", 100.0 * RK_g_pL), txt, 0);
   RK_AddRow("Costs", StringFormat("%.3f R (spread + commission)", RK_g_cost), RK_g_cost > 0.10 ? clrOrange : txt, 0);
   RK_AddRow("Expectancy", StringFormat("%+.2f R per trade", RK_g_exp), RK_g_exp > 0 ? RK_InpBullColor : RK_InpBearColor, 0);
   RK_AddRow("Breakeven win%", StringFormat("%.1f%% = (1+c)/(RR+1)", RK_g_beWin), 100.0 * RK_g_pL > RK_g_beWin ? txt : RK_InpBearColor, 0);
   if(RK_g_kelly > 0 && RK_g_exp > 0)
   {
      RK_AddRow("Kelly ceiling", StringFormat("%.1f%%  1/4 Kelly %.2f%%", 100.0 * RK_g_kelly, RK_g_qKelly), txt, 0);
      RK_AddRow("Suggested risk", StringFormat("%.2f%% per trade", RK_g_sugRisk) + (RK_g_qKelly > RK_InpRiskPct ? " (capped)" : ""), RK_InpBullColor, 0);
   }
   else
   {
      RK_AddRow("Kelly ceiling", StringFormat("%.1f%% - no edge", 100.0 * RK_g_kelly), RK_InpBearColor, 0);
      RK_AddRow("Suggested risk", "0% - do not trade this edge", RK_InpBearColor, 0);
   }
   RK_AddRow("Rule", "Risk 0.25-1% per trade; size from SL distance; never above 1/4 Kelly", clrDimGray, 0);
   RK_AddRow("Risk of ruin", StringFormat("~%.1f%% to lose %.0f%% (approx)", RK_g_ror, RK_InpMaxDrawdownPct),
          RK_g_ror >= 10.0 ? RK_InpBearColor : (RK_g_ror >= 1.0 ? clrOrange : txt), 0);

   RK_AddRow("DAILY GUARD", "", acc, 2);
   int losses = (RK_g_riskMoney > 0) ? (int)MathFloor(RK_g_room / RK_g_riskMoney) : 0;
   RK_AddRow("Day start equity", RK_Money(RK_g_dayEq), txt, 0);
   RK_AddRow("Today P/L", StringFormat("%+.2f%%  ", RK_g_dayPct) + RK_SMoney(RK_g_dayPL), RK_g_dayPL >= 0 ? RK_InpBullColor : RK_InpBearColor, 0);
   RK_AddRow("Daily limit", StringFormat("-%.1f%% of ", RK_InpDailyLossPct) + (RK_InpInitBalance > 0 ? "initial balance" : "day start equity"), txt, 0);
   RK_AddRow("Equity floor", RK_Money(RK_g_floor) + StringFormat("  used %.0f%%", RK_g_dayUsed), RK_UseClr(RK_g_dayUsed), 0);
   RK_AddRow("Drawdown", StringFormat("%.2f%% (max %.1f%%) used %.0f%%", RK_g_ddPct, RK_InpMaxDrawdownPct, RK_g_ddUsed), RK_UseClr(RK_g_ddUsed), 0);
   RK_AddRow("Peak equity", RK_Money(RK_g_peakEq), txt, 0);
   RK_AddRow("Buffer", RK_Money(RK_g_room) + StringFormat(" = %d losses left", losses), losses >= 2 ? txt : (losses == 1 ? clrOrange : RK_InpBearColor), 0);

   int cols = RK_IMax(1, RK_InpBtnCols);
   int rows = RK_InpPanelRight ? (RK_NB + cols - 1) / cols : 1;
   int rh = RK_InpFontSize + 7, W = RK_InpPanelRight ? RK_InpPanelW : 380;
   int x = RK_InpPanelRight ? RK_PanelX() : RK_InpBtnX;
   int y = (RK_InpPanelRight ? RK_InpPanelY : RK_InpBtnY) + rows * 20 + 4;
   int vx = 122;
   RK_WrapRows((int)((W - vx - 8) / (RK_InpFontSize * 0.75)));
   string bg = RK_PFX + "D_bg";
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
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, RK_g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < RK_g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = RK_PFX + "D_k" + IntegerToString(i), vn = RK_PFX + "D_v" + IntegerToString(i);
      if(RK_g_dt[i] == 1)      { RK_Lbl(kn, x + 10, yy, RK_g_dk[i], RK_g_dc[i], RK_InpFontSize + 1); RK_Lbl(vn, x + 10, yy, " ", txt, RK_InpFontSize); }
      else if(RK_g_dt[i] == 2) { RK_Lbl(kn, x + 8, yy + 2, "-- " + RK_g_dk[i] + " --", RK_g_dc[i], RK_InpFontSize); RK_Lbl(vn, x + 10, yy, " ", txt, RK_InpFontSize); }
      else                  { RK_Lbl(kn, x + 10, yy, RK_g_dk[i], C'140,150,170', RK_InpFontSize); RK_Lbl(vn, x + vx, yy, RK_g_dv[i], RK_g_dc[i], RK_InpFontSize); }
   }
   for(int i = RK_g_dn; i < RK_g_prevRows; i++)
   {
      ObjectDelete(0, RK_PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, RK_PFX + "D_v" + IntegerToString(i));
   }
   RK_g_prevRows = RK_g_dn;
}

//==================================================================
// HANDLERS
//==================================================================
int RK_OnInit()
{
   ObjectsDeleteAll(0, RK_PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(RK_BUF0 + 0, RK_g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(RK_BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   RK_LoadStates();
   RK_DrawButtons();
   EventSetTimer(5);
   IndicatorSetString(INDICATOR_SHORTNAME, "Risk Manager");
   IndicatorSetInteger(INDICATOR_DIGITS, 2);
   return(INIT_SUCCEEDED);
}

void RK_OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, RK_PFX);
   ChartRedraw();
}

void RK_OnTimer()
{
   if(RK_g_total < 50) return;
   RK_ComputeRisk();
   RK_DrawPlans();
   RK_DrawGuard();
   RK_DrawPanel(RK_g_c[RK_g_total - 1]);
   ChartRedraw();
}

void RK_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && RK_g_total > 50) { RK_DrawButtons(); RK_DrawGuard(); RK_DrawPanel(RK_g_c[RK_g_total - 1]); ChartRedraw(); return; }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = RK_PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= RK_NB) return;
   RK_g_on[i] = !RK_g_on[i];
   if(i == RK_T_BUY && RK_g_on[i])  RK_g_on[RK_T_SELL] = false;     // one plan at a time
   if(i == RK_T_SELL && RK_g_on[i]) RK_g_on[RK_T_BUY] = false;
   RK_SaveStates();
   RK_DrawButtons();
   if(RK_g_total > 50) { RK_ComputeRisk(); RK_DrawAll(); RK_DrawPanel(RK_g_c[RK_g_total - 1]); }
   ChartRedraw();
}

int RK_OnCalculate(const int rates_total,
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
   if(prev_calculated <= 0) ArrayInitialize(RK_g_buf, EMPTY_VALUE);
   else for(int i = RK_IMax(0, prev_calculated - 1); i < rates_total - 1; i++) RK_g_buf[i] = EMPTY_VALUE;
   if(time[rates_total - 1] != RK_g_lastBar || prev_calculated == 0 || RK_g_total != rates_total)
   {
      RK_g_lastBar = time[rates_total - 1];
      RK_g_total = rates_total;
      ArrayCopy(RK_g_h, high); ArrayCopy(RK_g_l, low);
      ArrayCopy(RK_g_c, close); ArrayCopy(RK_g_t, time);
      RK_Compute();
      RK_DrawAll();
   }
   else
   {
      RK_g_c[rates_total - 1] = close[rates_total - 1];
      RK_ComputeRisk();
      // keep the BUY / SELL plan and the lot label at the live price
      if((RK_On(RK_T_BUY) || RK_On(RK_T_SELL) || RK_On(RK_T_LOT)) && RK_g_slDist > 0 && MathAbs(close[rates_total - 1] - RK_g_planPx) >= 0.05 * RK_g_slDist)
         RK_DrawPlans();
      RK_DrawGuard();
   }
   RK_g_buf[rates_total - 1] = (RK_g_lots > 0) ? RK_g_lots : EMPTY_VALUE;
   RK_DrawButtons();
   RK_DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// ENGINE PV  (generated from Indicators/Proven_Edges.mq5)
//==================================================================

//+------------------------------------------------------------------+
//|                                                 Proven_Edges.mq5 |
//|   "PROVEN" - only methods with PEER-REVIEWED evidence for        |
//|   futures, FX and commodities (evidence grade on every row)      |
//|                                                                  |
//|   TSMOM      : time-series momentum 1/3/6/12 months, sign vote + |
//|                volatility-scaled signal (Moskowitz, Ooi &        |
//|                Pedersen 2012, Journal of Financial Economics)    |
//|   SMA200     : price vs 200-day average + 50/200 regime (Faber   |
//|                2007; Hurst, Ooi & Pedersen 2017)                 |
//|   DONCHIAN   : 20 / 55-day channels + Turtle 55/20 state         |
//|                (Szakmary, Shen & Sharma 2010)                    |
//|   CARRY      : broker swap long vs short = interest differential |
//|                (Menkhoff et al. 2012; Lustig & Verdelhan 2007)   |
//|   VOL REGIME : ATR20 / ATR252 + percentile -> size scaling       |
//|                (Moreira & Muir 2017, Journal of Finance)         |
//|   WEAK (info only): short-term reversal, 52-week-high proximity  |
//|   Panel + one PROVEN vote (+1 / -1 / 0).                         |
//+------------------------------------------------------------------+

//==================================================================
// INPUTS
//==================================================================
input group "[PV] === Trend ==="
input int    PV_InpSMASlow       = 200;    // Slow moving average (days)
input int    PV_InpSMAFast       = 50;     // Fast moving average (days)
input int    PV_InpDonchFast     = 20;     // Donchian fast channel / Turtle exit (days)
input int    PV_InpDonchSlow     = 55;     // Donchian slow channel / Turtle entry (days)
input int    PV_InpVolDays       = 60;     // Daily volatility window for TSMOM scaling (days)

input group "[PV] === Volatility regime ==="
input int    PV_InpATRFast       = 20;     // ATR short (days)
input int    PV_InpATRSlow       = 252;    // ATR long + percentile window (days)
input double PV_InpHighVolPct    = 80.0;   // Percentile at / above which volatility is HIGH

input group "[PV] === Panel ==="
input int    PV_InpBtnX          = 10;     // Buttons X (left layout)
input int    PV_InpBtnY          = 20;     // Buttons Y (left layout)
input int    PV_InpFontSize      = 8;      // Panel font size
input bool   PV_InpPanelRight    = true;   // Panel on the right side of the chart
input int    PV_InpPanelY        = 20;     // Panel Y (right side)
input int    PV_InpPanelW        = 340;    // Panel + buttons width (right side)
input int    PV_InpBtnCols       = 3;      // Button columns above the panel

input group "[PV] === Colors ==="
input color  PV_InpBullColor     = C'38,166,154';
input color  PV_InpBearColor     = C'239,83,80';
input color  PV_InpSMAColor      = clrDodgerBlue;
input color  PV_InpDonchColor    = clrDarkOrange;

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define PV_PFX     "PROVEN_"
#define PV_NB      6
#define PV_NH      4
#define PV_T_TSM   0
#define PV_T_SMA   1
#define PV_T_DON   2
#define PV_T_CARRY 3
#define PV_T_VOL   4
#define PV_T_PANEL 5

string PV_g_btnTxt[PV_NB] = {"TSMOM","SMA200 / 50-200","DONCHIAN 20/55","CARRY","VOL REGIME","PANEL"};
string PV_g_btnTip[PV_NB] = {
 "Time-series momentum (Moskowitz, Ooi & Pedersen 2012, Journal of Financial Economics): sign of the 1, 3, 6 and 12-month return, each horizon votes; plus the volatility-scaled signal.",
 "200-day moving average trend filter (Faber 2007) and 50/200-day regime; a century of trend-following evidence (Hurst, Ooi & Pedersen 2017). Draws the D1 SMA200 / SMA50.",
 "Donchian / Turtle breakout: 20 and 55-day high / low channels (Szakmary, Shen & Sharma 2010: channel rules profitable in commodity futures). Draws the D1 channels.",
 "Carry (Menkhoff, Sarno, Schmeling & Schrimpf 2012; Lustig & Verdelhan 2007; Koijen et al. 2018): the side with the higher swap earns the interest differential. Votes only when one side is positive.",
 "Volatility regime (Moreira & Muir 2017, volatility-managed portfolios): ATR20 vs ATR252 and its percentile. High volatility = reduce size; scales the confidence.",
 "Show / hide the PROVEN panel."};
bool   PV_g_on[PV_NB];


bool PV_On(int t)       { return PV_g_on[t] && (t == PV_T_PANEL || Hub_Visible(11)); }
bool PV_BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 11; }

double   PV_g_buf[];
double   PV_g_c[];
datetime PV_g_t[];
int      PV_g_total = 0;
datetime PV_g_lastBar = 0;
datetime PV_g_lastTry = 0;
int      PV_g_obj = 0, PV_g_prevRows = 0;

// D1 readings
bool     PV_g_dOk = false;
int      PV_g_dBars = 0;
double   PV_g_px = 0;
// 1. time-series momentum
int      PV_g_tsH[PV_NH] = {21, 63, 126, 252};
double   PV_g_tsRet[PV_NH];
double   PV_g_tsVS[PV_NH];
int      PV_g_tsSgn[PV_NH];
bool     PV_g_tsOk[PV_NH];
double   PV_g_tsScore = 0, PV_g_tsVSAvg = 0, PV_g_dStd = 0;
int      PV_g_tsmom = 0, PV_g_tsUp = 0, PV_g_tsN = 0;
// 2. 200-day filter
double   PV_g_sma200 = 0, PV_g_sma50 = 0;
int      PV_g_smaSig = 0, PV_g_regime = 0;
// 3. Donchian / Turtle
double   PV_g_d20H = 0, PV_g_d20L = 0, PV_g_d55H = 0, PV_g_d55L = 0, PV_g_pos20 = 0, PV_g_pos55 = 0;
int      PV_g_don20 = 0, PV_g_don55 = 0, PV_g_turtle = 0;
datetime PV_g_turtleT = 0;
// 4. carry
double   PV_g_swL = 0, PV_g_swS = 0;
int      PV_g_carrySide = 0, PV_g_carry = 0;
string   PV_g_swMode = "";
// 5. volatility regime
double   PV_g_atrF = 0, PV_g_atrS = 0, PV_g_atrRatio = 0, PV_g_volPct = 0, PV_g_sizeMult = 1.0, PV_g_volFactor = 1.0;
int      PV_g_volDays = 0;
bool     PV_g_volOk = false, PV_g_highVol = false;
// 6. weak evidence (info only)
double   PV_g_hi52 = 0, PV_g_ret5 = 0;
// vote
int      PV_g_vote = 0, PV_g_net = 0, PV_g_comp = 0;
double   PV_g_conf = 0;
string   PV_g_voteWhy = "";

string PV_g_dk[]; string PV_g_dv[]; color PV_g_dc[]; int PV_g_dt[]; int PV_g_dn = 0;
string PV_g_arUp = "", PV_g_arDn = "";

//==================================================================
// HELPERS
//==================================================================
int    PV_IMax(int a, int b) { return a > b ? a : b; }
int    PV_IMin(int a, int b) { return a < b ? a : b; }
int    PV_Sgn(double x)      { return x > 0 ? 1 : (x < 0 ? -1 : 0); }
double PV_ClampD(double x, double lo, double hi) { return x < lo ? lo : (x > hi ? hi : x); }
string PV_Px(double p)       { return DoubleToString(p, _Digits); }
datetime PV_FT(int bars)     { return PV_g_t[PV_g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string PV_NewName()          { PV_g_obj++; return PV_PFX + "o" + IntegerToString(PV_g_obj); }
string PV_Arrow(int d)       { return d > 0 ? PV_g_arUp : (d < 0 ? PV_g_arDn : "-"); }
string PV_DirStr(int d)      { return d > 0 ? "BULLISH " + PV_g_arUp : (d < 0 ? "BEARISH " + PV_g_arDn : "NEUTRAL"); }
string PV_DirShort(int d)    { return d > 0 ? "UP " + PV_g_arUp : (d < 0 ? "DOWN " + PV_g_arDn : "FLAT"); }
color  PV_DirClr(int d)      { return d > 0 ? PV_InpBullColor : (d < 0 ? PV_InpBearColor : clrSilver); }
color  PV_GradeClr(string g) { return g == "STRONG" ? clrMediumSeaGreen : (g == "MODERATE" ? clrGoldenrod : clrGray); }
string PV_SgnStr(int v)      { return v > 0 ? "+" + IntegerToString(v) : IntegerToString(v); }

void PV_HL(datetime t1, datetime t2, double p, color c, ENUM_LINE_STYLE st, int w)
{
   string n = PV_NewName();
   if(!ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p)) return;
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void PV_Txt(datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   string n = PV_NewName();
   if(!ObjectCreate(0, n, OBJ_TEXT, 0, t, p)) return;
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

//==================================================================
// COMPUTE (all on D1 data, whatever the chart timeframe)
//==================================================================
double PV_EMA(const double &a[], int from, int to, int len)
{
   double k = 2.0 / (len + 1), e = a[from];
   for(int i = from + 1; i <= to; i++) e = a[i] * k + e * (1 - k);
   return e;
}

// mean of a[to-len+1 .. to]
double PV_AvgTo(const double &a[], int to, int len)
{
   if(len <= 0 || to - len + 1 < 0) return 0.0;
   double s = 0;
   for(int i = to - len + 1; i <= to; i++) s += a[i];
   return s / len;
}

// mean close of d[to-len+1 .. to]
double PV_AvgClose(const MqlRates &d[], int to, int len)
{
   if(len <= 0 || to - len + 1 < 0) return 0.0;
   double s = 0;
   for(int i = to - len + 1; i <= to; i++) s += d[i].close;
   return s / len;
}

// high / low of the 'len' completed days before the current D1 bar
void PV_ChannelHL(const MqlRates &d[], int n, int len, double &hi, double &lo)
{
   hi = 0; lo = 0;
   if(len < 1 || n - 1 - len < 0) return;
   hi = -DBL_MAX; lo = DBL_MAX;
   for(int i = n - 1 - len; i < n - 1; i++) { hi = MathMax(hi, d[i].high); lo = MathMin(lo, d[i].low); }
}

// Turtle system 2: long on a close above the slow-channel high, exit on a close below the fast-channel low (mirror for short)
int PV_TurtleState(const MqlRates &d[], int n, datetime &since)
{
   int st = 0;
   since = 0;
   int slow = PV_IMax(2, PV_InpDonchSlow), fast = PV_IMax(2, PV_InpDonchFast);
   for(int i = slow; i < n; i++)
   {
      double hS = -DBL_MAX, lS = DBL_MAX, hF = -DBL_MAX, lF = DBL_MAX;
      for(int k = i - slow; k < i; k++) { hS = MathMax(hS, d[k].high); lS = MathMin(lS, d[k].low); }
      for(int k = PV_IMax(0, i - fast); k < i; k++) { hF = MathMax(hF, d[k].high); lF = MathMin(lF, d[k].low); }
      double c = d[i].close;
      if(st != 1 && c > hS)       { st = 1;  since = d[i].time; }
      else if(st != -1 && c < lS) { st = -1; since = d[i].time; }
      else if(st == 1 && c < lF)  { st = 0;  since = d[i].time; }
      else if(st == -1 && c > hF) { st = 0;  since = d[i].time; }
   }
   return st;
}

void PV_ComputeDaily()
{
   PV_g_dOk = false;
   MqlRates d[];
   int need = PV_IMax(520, PV_InpATRSlow + PV_InpATRFast + 60);
   need = PV_IMax(need, PV_InpSMASlow + 60);
   int n = CopyRates(_Symbol, PERIOD_D1, 0, need, d);
   PV_g_dBars = n;
   if(n < 60) return;
   int last = n - 2;                       // last completed day
   PV_g_px = d[n - 1].close;

   // daily volatility of returns (completed days) for the volatility-scaled signal
   int vd = PV_IMin(PV_IMax(10, PV_InpVolDays), last);
   double s = 0, s2 = 0;
   int cnt = 0;
   for(int i = last - vd + 1; i <= last; i++)
   {
      if(i < 1) continue;
      if(d[i - 1].close <= 0) continue;
      double r = d[i].close / d[i - 1].close - 1.0;
      s += r; s2 += r * r; cnt++;
   }
   PV_g_dStd = 0;
   if(cnt > 2)
   {
      double m = s / cnt;
      double var = (s2 - cnt * m * m) / (cnt - 1);
      PV_g_dStd = (var > 0) ? MathSqrt(var) : 0.0;
   }

   // 1. time-series momentum: each horizon votes sign(return)
   int sum = 0;
   double vsum = 0;
   PV_g_tsN = 0; PV_g_tsUp = 0;
   for(int k = 0; k < PV_NH; k++)
   {
      int h = PV_g_tsH[k];
      PV_g_tsOk[k] = false; PV_g_tsRet[k] = 0; PV_g_tsVS[k] = 0; PV_g_tsSgn[k] = 0;
      if(n - 1 - h < 0) continue;
      if(d[n - 1 - h].close <= 0) continue;
      PV_g_tsOk[k]  = true;
      PV_g_tsRet[k] = PV_g_px / d[n - 1 - h].close - 1.0;
      PV_g_tsSgn[k] = PV_Sgn(PV_g_tsRet[k]);
      PV_g_tsVS[k]  = (PV_g_dStd > 0) ? PV_g_tsRet[k] / (PV_g_dStd * MathSqrt((double)h)) : 0.0;
      sum += PV_g_tsSgn[k]; vsum += PV_g_tsVS[k]; PV_g_tsN++;
      if(PV_g_tsSgn[k] > 0) PV_g_tsUp++;
   }
   PV_g_tsScore = (PV_g_tsN > 0) ? (double)sum / PV_g_tsN : 0.0;
   PV_g_tsVSAvg = (PV_g_tsN > 0) ? vsum / PV_g_tsN : 0.0;
   PV_g_tsmom   = PV_Sgn(PV_g_tsScore);

   // 2. 200-day trend filter + 50/200 regime
   PV_g_sma200 = (n >= PV_InpSMASlow) ? PV_AvgClose(d, n - 1, PV_InpSMASlow) : 0.0;
   PV_g_sma50  = (n >= PV_InpSMAFast) ? PV_AvgClose(d, n - 1, PV_InpSMAFast) : 0.0;
   PV_g_smaSig = 0; PV_g_regime = 0;
   if(PV_g_sma200 > 0) PV_g_smaSig = (PV_g_px > PV_g_sma200) ? 1 : -1;
   if(PV_g_sma200 > 0 && PV_g_sma50 > 0) PV_g_regime = (PV_g_sma50 > PV_g_sma200) ? 1 : -1;

   // 3. Donchian channels (previous completed days) + Turtle 55/20 state
   PV_ChannelHL(d, n, PV_InpDonchFast, PV_g_d20H, PV_g_d20L);
   PV_ChannelHL(d, n, PV_InpDonchSlow, PV_g_d55H, PV_g_d55L);
   PV_g_don20 = 0; PV_g_don55 = 0; PV_g_pos20 = 50; PV_g_pos55 = 50;
   if(PV_g_d20H > 0)
   {
      PV_g_don20 = (PV_g_px > PV_g_d20H) ? 1 : (PV_g_px < PV_g_d20L ? -1 : 0);
      if(PV_g_d20H > PV_g_d20L) PV_g_pos20 = 100.0 * (PV_g_px - PV_g_d20L) / (PV_g_d20H - PV_g_d20L);
   }
   if(PV_g_d55H > 0)
   {
      PV_g_don55 = (PV_g_px > PV_g_d55H) ? 1 : (PV_g_px < PV_g_d55L ? -1 : 0);
      if(PV_g_d55H > PV_g_d55L) PV_g_pos55 = 100.0 * (PV_g_px - PV_g_d55L) / (PV_g_d55H - PV_g_d55L);
   }
   PV_g_turtle = PV_TurtleState(d, n, PV_g_turtleT);

   // 5. volatility regime: ATR(fast) vs ATR(slow) of completed days + percentile of ATR(fast)
   double tr[];
   ArrayResize(tr, n);
   tr[0] = d[0].high - d[0].low;
   for(int i = 1; i < n; i++) tr[i] = MathMax(d[i].high, d[i - 1].close) - MathMin(d[i].low, d[i - 1].close);
   int fa = PV_IMax(2, PV_InpATRFast);
   int sl = PV_IMin(PV_IMax(fa + 1, PV_InpATRSlow), last);
   PV_g_atrF = 0; PV_g_atrS = 0; PV_g_atrRatio = 0; PV_g_volPct = 0; PV_g_volDays = 0;
   PV_g_highVol = false; PV_g_sizeMult = 1.0; PV_g_volFactor = 1.0;
   PV_g_volOk = (last - fa + 1 >= 1 && sl > fa);
   if(PV_g_volOk)
   {
      PV_g_atrF = PV_AvgTo(tr, last, fa);
      PV_g_atrS = PV_AvgTo(tr, last, sl);
      PV_g_atrRatio = (PV_g_atrS > 0) ? PV_g_atrF / PV_g_atrS : 0.0;
      int below = 0, tot = 0;
      for(int j = last - sl + 1; j <= last; j++)
      {
         if(j - fa + 1 < 1) continue;
         tot++;
         if(PV_AvgTo(tr, j, fa) <= PV_g_atrF) below++;
      }
      PV_g_volDays = tot;
      PV_g_volPct  = (tot > 0) ? 100.0 * below / tot : 0.0;
      PV_g_highVol = (PV_g_volPct >= PV_InpHighVolPct);
      // volatility-managed weight ~ 1 / variance, relative to the long-run level
      PV_g_sizeMult  = (PV_g_atrF > 0) ? PV_ClampD(MathPow(PV_g_atrS / PV_g_atrF, 2.0), 0.25, 2.0) : 1.0;
      PV_g_volFactor = PV_ClampD(PV_g_sizeMult, 0.25, 1.0);
   }

   // 6. weak evidence (info only): 52-week-high proximity, 5-day reversal
   PV_g_hi52 = 0;
   for(int i = PV_IMax(0, n - 252); i < n; i++) PV_g_hi52 = MathMax(PV_g_hi52, d[i].high);
   PV_g_ret5 = 0;
   if(d[n - 6].close > 0) PV_g_ret5 = PV_g_px / d[n - 6].close - 1.0;
   PV_g_dOk = true;
}

// 4. carry: the side with the higher swap is the carry side; it votes only when that swap is positive
void PV_ComputeCarry()
{
   PV_g_swL = SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG);
   PV_g_swS = SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT);
   ENUM_SYMBOL_SWAP_MODE m = (ENUM_SYMBOL_SWAP_MODE)SymbolInfoInteger(_Symbol, SYMBOL_SWAP_MODE);
   PV_g_swMode = EnumToString(m);
   StringReplace(PV_g_swMode, "SYMBOL_SWAP_MODE_", "");
   StringToLower(PV_g_swMode);
   PV_g_carrySide = 0; PV_g_carry = 0;
   if(m == SYMBOL_SWAP_MODE_DISABLED) return;
   if(PV_g_swL > PV_g_swS) PV_g_carrySide = 1;
   if(PV_g_swS > PV_g_swL) PV_g_carrySide = -1;
   if(PV_g_carrySide > 0 && PV_g_swL > 0) PV_g_carry = 1;
   if(PV_g_carrySide < 0 && PV_g_swS > 0) PV_g_carry = -1;
}

void PV_ComputeVote()
{
   PV_g_net = 0; PV_g_comp = 0; PV_g_conf = 0;
   PV_g_voteWhy = "";
   if(!PV_g_dOk) { PV_g_vote = 0; PV_g_voteWhy = "loading D1 history"; return; }
   PV_g_net += PV_g_tsmom; PV_g_comp++;
   PV_g_voteWhy += "TSMOM " + PV_SgnStr(PV_g_tsmom) + " (" + IntegerToString(PV_g_tsUp) + "/" + IntegerToString(PV_g_tsN) + " up); ";
   if(PV_g_sma200 > 0)
   {
      PV_g_net += PV_g_smaSig; PV_g_comp++;
      PV_g_voteWhy += "SMA" + IntegerToString(PV_InpSMASlow) + " " + PV_SgnStr(PV_g_smaSig) + "; ";
   }
   PV_g_net += PV_g_turtle; PV_g_comp++;
   PV_g_voteWhy += "Donchian" + IntegerToString(PV_InpDonchSlow) + " " + PV_SgnStr(PV_g_turtle) + "; ";
   if(PV_g_carry != 0)
   {
      PV_g_net += PV_g_carry; PV_g_comp++;
      PV_g_voteWhy += "carry " + PV_SgnStr(PV_g_carry) + "; ";
   }
   else PV_g_voteWhy += "carry n/a; ";
   PV_g_vote = (PV_g_net >= 2) ? 1 : (PV_g_net <= -2 ? -1 : 0);
   double agree = (PV_g_comp > 0) ? MathAbs((double)PV_g_net) / PV_g_comp : 0.0;
   PV_g_conf = 100.0 * agree * PV_g_volFactor;
   PV_g_voteWhy += "net " + PV_SgnStr(PV_g_net) + "/" + IntegerToString(PV_g_comp);
   if(PV_g_highVol) PV_g_voteWhy += "; HIGH VOLATILITY - reduce size";
}

void PV_Compute()
{
   PV_ComputeDaily();
   PV_ComputeCarry();
   PV_ComputeVote();
   if(PV_g_total > 0 && ArraySize(PV_g_buf) >= PV_g_total)
   {
      ArrayInitialize(PV_g_buf, EMPTY_VALUE);
      PV_g_buf[PV_g_total - 1] = (double)PV_g_vote;
   }
}

//==================================================================
// DRAWING (D1 levels as horizontal lines on any timeframe)
//==================================================================
void PV_DrawAll()
{
   ObjectsDeleteAll(0, PV_PFX + "o");
   PV_g_obj = 0;
   if(PV_g_total >= 50 && PV_g_dOk)
   {
      datetime t1 = PV_g_t[PV_IMax(0, PV_g_total - 60)], t2 = PV_FT(8);
      if(PV_On(PV_T_SMA))
      {
         if(PV_g_sma200 > 0)
         {
            PV_HL(t1, t2, PV_g_sma200, PV_InpSMAColor, STYLE_SOLID, 2);
            PV_Txt(t2, PV_g_sma200, "D1 SMA" + IntegerToString(PV_InpSMASlow) + " " + PV_Px(PV_g_sma200), PV_InpSMAColor, 7, ANCHOR_RIGHT_LOWER);
         }
         if(PV_g_sma50 > 0)
         {
            PV_HL(t1, t2, PV_g_sma50, PV_InpSMAColor, STYLE_DASH, 1);
            PV_Txt(t2, PV_g_sma50, "D1 SMA" + IntegerToString(PV_InpSMAFast) + " " + PV_Px(PV_g_sma50), PV_InpSMAColor, 7, ANCHOR_RIGHT_UPPER);
         }
      }
      if(PV_On(PV_T_DON))
      {
         if(PV_g_d55H > 0)
         {
            PV_HL(t1, t2, PV_g_d55H, PV_InpDonchColor, STYLE_DASH, 2);
            PV_HL(t1, t2, PV_g_d55L, PV_InpDonchColor, STYLE_DASH, 2);
            PV_Txt(t2, PV_g_d55H, "DONCHIAN " + IntegerToString(PV_InpDonchSlow) + "D HIGH " + PV_Px(PV_g_d55H), PV_InpDonchColor, 7, ANCHOR_RIGHT_LOWER);
            PV_Txt(t2, PV_g_d55L, "DONCHIAN " + IntegerToString(PV_InpDonchSlow) + "D LOW " + PV_Px(PV_g_d55L), PV_InpDonchColor, 7, ANCHOR_RIGHT_UPPER);
         }
         if(PV_g_d20H > 0)
         {
            PV_HL(t1, t2, PV_g_d20H, PV_InpDonchColor, STYLE_DOT, 1);
            PV_HL(t1, t2, PV_g_d20L, PV_InpDonchColor, STYLE_DOT, 1);
            PV_Txt(t1, PV_g_d20H, "DONCHIAN " + IntegerToString(PV_InpDonchFast) + "D HIGH " + PV_Px(PV_g_d20H), PV_InpDonchColor, 7, ANCHOR_LEFT_LOWER);
            PV_Txt(t1, PV_g_d20L, "DONCHIAN " + IntegerToString(PV_InpDonchFast) + "D LOW " + PV_Px(PV_g_d20L), PV_InpDonchColor, 7, ANCHOR_LEFT_UPPER);
         }
      }
   }
   ObjectsDeleteAll(0, PV_PFX + "D_");
   PV_g_prevRows = 0;
   ObjectsDeleteAll(0, PV_PFX + "B_");
   PV_DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string PV_GVName(int i) { return PV_PFX + IntegerToString(ChartID()) + "_" + IntegerToString(i); }
void PV_LoadStates() { for(int i = 0; i < PV_NB; i++) { string n = PV_GVName(i); PV_g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : true; } }
void PV_SaveStates() { for(int i = 0; i < PV_NB; i++) GlobalVariableSet(PV_GVName(i), PV_g_on[i] ? 1.0 : 0.0); }
int  PV_PanelX()     { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - PV_InpPanelW - 10; }

void PV_DrawButtons()
{
   int h = 18, gap = 2;
   int cols = PV_InpPanelRight ? PV_IMax(1, PV_InpBtnCols) : PV_NB;
   int bw = PV_InpPanelRight ? (PV_InpPanelW - gap * (cols - 1)) / cols : 90;
   int x0 = PV_InpPanelRight ? PV_PanelX() : PV_InpBtnX;
   int y0 = PV_InpPanelRight ? PV_InpPanelY : PV_InpBtnY;
   for(int i = 0; i < PV_NB; i++)
   {
      string n = PV_PFX + "B_" + IntegerToString(i);
      if(!PV_BtnShown(i)) { ObjectDelete(0, n); continue; }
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
      ObjectSetString(0, n, OBJPROP_TEXT, PV_g_btnTxt[i]);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, PV_g_btnTip[i]);
      ObjectSetInteger(0, n, OBJPROP_BGCOLOR, PV_g_on[i] ? C'25,70,120' : C'45,45,55');
      ObjectSetInteger(0, n, OBJPROP_COLOR, PV_g_on[i] ? clrWhite : C'140,140,150');
      ObjectSetInteger(0, n, OBJPROP_STATE, false);
   }
}

void PV_AddRow(string k, string v, color c, int t)
{
   ArrayResize(PV_g_dk, PV_g_dn + 1); ArrayResize(PV_g_dv, PV_g_dn + 1); ArrayResize(PV_g_dc, PV_g_dn + 1); ArrayResize(PV_g_dt, PV_g_dn + 1);
   PV_g_dk[PV_g_dn] = k; PV_g_dv[PV_g_dn] = v; PV_g_dc[PV_g_dn] = c; PV_g_dt[PV_g_dn] = t; PV_g_dn++;
}

void PV_WrapRows(int maxc)
{
   if(maxc < 10) maxc = 10;
   string k[]; string v[]; color c[]; int t[];
   int n = 0;
   for(int i = 0; i < PV_g_dn; i++)
   {
      string key = PV_g_dk[i], val = PV_g_dv[i];
      while(true)
      {
         string part = val;
         bool more = (PV_g_dt[i] == 0 && StringLen(val) > maxc);
         if(more)
         {
            int cut = maxc;
            for(int j = maxc; j > maxc / 2; j--) if(StringGetCharacter(val, j) == ' ') { cut = j; break; }
            part = StringSubstr(val, 0, cut);
            val  = StringSubstr(val, cut);
            StringTrimLeft(val);
         }
         ArrayResize(k, n + 1); ArrayResize(v, n + 1); ArrayResize(c, n + 1); ArrayResize(t, n + 1);
         k[n] = key; v[n] = part; c[n] = PV_g_dc[i]; t[n] = PV_g_dt[i]; n++;
         key = "";
         if(!more || StringLen(val) == 0) break;
      }
   }
   ArrayResize(PV_g_dk, n); ArrayResize(PV_g_dv, n); ArrayResize(PV_g_dc, n); ArrayResize(PV_g_dt, n);
   for(int i = 0; i < n; i++) { PV_g_dk[i] = k[i]; PV_g_dv[i] = v[i]; PV_g_dc[i] = c[i]; PV_g_dt[i] = t[i]; }
   PV_g_dn = n;
}

void PV_Lbl(string n, int x, int y, string txt, color c, int sz)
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

string PV_ChanStr(int st, double pos)
{
   if(st > 0) return "BROKE UP " + PV_g_arUp;
   if(st < 0) return "BROKE DOWN " + PV_g_arDn;
   return StringFormat("inside, %.0f%% of range", pos);
}

string PV_TurtleStr()
{
   string s = PV_DirShort(PV_g_turtle);
   if(PV_g_turtle > 0) s = "LONG " + PV_g_arUp;
   if(PV_g_turtle < 0) s = "SHORT " + PV_g_arDn;
   if(PV_g_turtleT > 0) s += " since " + TimeToString(PV_g_turtleT, TIME_DATE);
   return s;
}

void PV_DrawPanel(double px)
{
   if(!PV_On(PV_T_PANEL) || PV_g_total < 50 || !PV_BtnShown(0))
   {
      ObjectsDeleteAll(0, PV_PFX + "D_");
      PV_g_prevRows = 0;
      return;
   }
   PV_g_dn = 0;
   color txt = C'200,205,215', acc = clrGold, dim = C'120,125,140';
   PV_AddRow("PROVEN EDGES - PEER-REVIEWED ONLY", "", acc, 1);
   if(!PV_g_dOk)
   {
      PV_AddRow("D1 data", "loading D1 history...", clrSilver, 0);
   }
   else
   {
      PV_AddRow("PROVEN VOTE", PV_DirStr(PV_g_vote), PV_DirClr(PV_g_vote), 0);
      PV_AddRow("Why", PV_g_voteWhy, txt, 0);
      PV_AddRow("Confidence", StringFormat("%.0f%%  (agreement x vol %.2f)", PV_g_conf, PV_g_volFactor), txt, 0);

      // one row per method: state | evidence grade | short source
      PV_AddRow("METHOD   STATE | GRADE | SOURCE", "", acc, 2);
      string cst = (PV_g_carry != 0) ? PV_DirShort(PV_g_carry) : "no vote";
      string vst = PV_g_highVol ? "HIGH vol" : "normal";
      PV_AddRow("TSMOM 1-12m", PV_DirShort(PV_g_tsmom) + " | STRONG | MOP 2012 JFE", PV_DirClr(PV_g_tsmom), 0);
      PV_AddRow("SMA200 filter", PV_DirShort(PV_g_smaSig) + " | MODERATE | Faber 2007", PV_DirClr(PV_g_smaSig), 0);
      PV_AddRow("Donchian 55/20", PV_DirShort(PV_g_turtle) + " | MODERATE | Szakmary 2010", PV_DirClr(PV_g_turtle), 0);
      PV_AddRow("Carry (swap)", cst + " | STRONG | Menkhoff 2012", PV_DirClr(PV_g_carry), 0);
      PV_AddRow("Vol regime", vst + " | MODERATE | Moreira 2017", PV_g_highVol ? clrOrangeRed : txt, 0);
      PV_AddRow("Reversal / 52w", "info only | WEAK | stocks", dim, 0);

      if(PV_g_on[PV_T_TSM])
      {
         PV_AddRow("TSMOM [STRONG] Moskowitz/Ooi/Pedersen 2012 JFE", "", PV_GradeClr("STRONG"), 2);
         string rs = "", vs = "";
         for(int k = 0; k < PV_NH; k++)
         {
            rs += PV_g_tsOk[k] ? StringFormat("%+.1f%% ", 100.0 * PV_g_tsRet[k]) : "n/a ";
            vs += PV_g_tsOk[k] ? StringFormat("%+.2f ", PV_g_tsVS[k]) : "n/a ";
         }
         PV_AddRow("Ret 21/63/126/252", rs, PV_DirClr(PV_g_tsmom), 0);
         PV_AddRow("Vol-scaled", vs + StringFormat("avg %+.2f", PV_g_tsVSAvg), PV_DirClr(PV_Sgn(PV_g_tsVSAvg)), 0);
         PV_AddRow("TSMOM score", StringFormat("%+.2f (%d/%d up)  sd %.2f%%/day", PV_g_tsScore, PV_g_tsUp, PV_g_tsN, 100.0 * PV_g_dStd), PV_DirClr(PV_g_tsmom), 0);
      }
      if(PV_g_on[PV_T_SMA])
      {
         PV_AddRow("SMA200 [MODERATE] Faber 2007; Hurst+ 2017 JPM", "", PV_GradeClr("MODERATE"), 2);
         if(PV_g_sma200 > 0)
         {
            string pos = (px > PV_g_sma200) ? "  ABOVE" : "  BELOW";
            PV_AddRow("Price vs SMA" + IntegerToString(PV_InpSMASlow), PV_Px(PV_g_sma200) + StringFormat("  %+.2f%%", 100.0 * (px / PV_g_sma200 - 1.0)) + pos, PV_DirClr(px > PV_g_sma200 ? 1 : -1), 0);
            string reg = (PV_g_regime > 0) ? "  golden (bull)" : "  death (bear)";
            PV_AddRow("SMA" + IntegerToString(PV_InpSMAFast) + " / SMA" + IntegerToString(PV_InpSMASlow), PV_Px(PV_g_sma50) + " / " + PV_Px(PV_g_sma200) + reg, PV_DirClr(PV_g_regime), 0);
         }
         else PV_AddRow("SMA" + IntegerToString(PV_InpSMASlow), "needs " + IntegerToString(PV_InpSMASlow) + " D1 bars", dim, 0);
      }
      if(PV_g_on[PV_T_DON])
      {
         PV_AddRow("DONCHIAN [MODERATE] Szakmary+ 2010 JBF", "", PV_GradeClr("MODERATE"), 2);
         PV_AddRow(IntegerToString(PV_InpDonchSlow) + "d channel", PV_Px(PV_g_d55L) + " - " + PV_Px(PV_g_d55H) + "  " + PV_ChanStr(PV_g_don55, PV_g_pos55), PV_DirClr(PV_g_don55), 0);
         PV_AddRow(IntegerToString(PV_InpDonchFast) + "d channel", PV_Px(PV_g_d20L) + " - " + PV_Px(PV_g_d20H) + "  " + PV_ChanStr(PV_g_don20, PV_g_pos20), PV_DirClr(PV_g_don20), 0);
         PV_AddRow("Turtle " + IntegerToString(PV_InpDonchSlow) + "/" + IntegerToString(PV_InpDonchFast), PV_TurtleStr(), PV_DirClr(PV_g_turtle), 0);
      }
      if(PV_g_on[PV_T_CARRY])
      {
         PV_AddRow("CARRY [STRONG] Menkhoff+ 2012 JF; L&V 2007", "", PV_GradeClr("STRONG"), 2);
         PV_AddRow("Swap long / short", StringFormat("%+.2f / %+.2f  (%s)", PV_g_swL, PV_g_swS, PV_g_swMode), txt, 0);
         string cs = "no carry side (swaps equal / disabled)";
         if(PV_g_carrySide > 0) cs = (PV_g_carry > 0) ? "LONG earns carry" : "LONG less negative - no vote";
         if(PV_g_carrySide < 0) cs = (PV_g_carry < 0) ? "SHORT earns carry" : "SHORT less negative - no vote";
         PV_AddRow("Carry side", cs, PV_DirClr(PV_g_carry), 0);
      }
      if(PV_g_on[PV_T_VOL])
      {
         PV_AddRow("VOL REGIME [MODERATE] Moreira & Muir 2017 JF", "", PV_GradeClr("MODERATE"), 2);
         if(PV_g_volOk)
         {
            PV_AddRow("ATR" + IntegerToString(PV_InpATRFast) + " / ATR" + IntegerToString(PV_InpATRSlow), PV_Px(PV_g_atrF) + " / " + PV_Px(PV_g_atrS) + StringFormat("  = %.2f", PV_g_atrRatio), txt, 0);
            PV_AddRow("Percentile", StringFormat("%.0f%% of last %d days", PV_g_volPct, PV_g_volDays), PV_g_highVol ? clrOrangeRed : txt, 0);
            PV_AddRow("Size multiplier", StringFormat("x%.2f  (1/variance, 0.25-2)", PV_g_sizeMult), txt, 0);
            if(PV_g_highVol) PV_AddRow("Note", "HIGH VOLATILITY: reduce size", clrOrangeRed, 0);
         }
         else PV_AddRow("ATR", "not enough D1 history", dim, 0);
      }
      PV_AddRow("WEAK - info only, not in the vote", "", PV_GradeClr("WEAK"), 2);
      if(PV_g_hi52 > 0) PV_AddRow("52-week high", StringFormat("%.1f%% below  (George-Hwang 2004, stocks)", 100.0 * (1.0 - px / PV_g_hi52)), dim, 0);
      PV_AddRow("5-day reversal", StringFormat("%+.2f%% 5d  (Jegadeesh 1990, stocks; weak FX/gold)", 100.0 * PV_g_ret5), dim, 0);
   }

   int rows = PV_InpPanelRight ? (PV_NB + PV_IMax(1, PV_InpBtnCols) - 1) / PV_IMax(1, PV_InpBtnCols) : 1;
   int rh = PV_InpFontSize + 7, W = PV_InpPanelRight ? PV_InpPanelW : 400;
   int x = PV_InpPanelRight ? PV_PanelX() : PV_InpBtnX;
   int y = (PV_InpPanelRight ? PV_InpPanelY : PV_InpBtnY) + rows * 20 + 4;
   int vx = 122;
   PV_WrapRows((int)((W - vx - 8) / (PV_InpFontSize * 0.75)));
   string bg = PV_PFX + "D_bg";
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
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, PV_g_dn * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < PV_g_dn; i++)
   {
      int yy = y + 6 + i * rh;
      string kn = PV_PFX + "D_k" + IntegerToString(i), vn = PV_PFX + "D_v" + IntegerToString(i);
      if(PV_g_dt[i] == 1)      { PV_Lbl(kn, x + 10, yy, PV_g_dk[i], PV_g_dc[i], PV_InpFontSize + 1); PV_Lbl(vn, x + 10, yy, " ", txt, PV_InpFontSize); }
      else if(PV_g_dt[i] == 2) { PV_Lbl(kn, x + 8, yy + 2, "-- " + PV_g_dk[i] + " --", PV_g_dc[i], PV_InpFontSize); PV_Lbl(vn, x + 10, yy, " ", txt, PV_InpFontSize); }
      else                  { PV_Lbl(kn, x + 10, yy, PV_g_dk[i], C'140,150,170', PV_InpFontSize); PV_Lbl(vn, x + vx, yy, PV_g_dv[i], PV_g_dc[i], PV_InpFontSize); }
   }
   for(int i = PV_g_dn; i < PV_g_prevRows; i++)
   {
      ObjectDelete(0, PV_PFX + "D_k" + IntegerToString(i));
      ObjectDelete(0, PV_PFX + "D_v" + IntegerToString(i));
   }
   PV_g_prevRows = PV_g_dn;
}

//==================================================================
// HANDLERS
//==================================================================
int PV_OnInit()
{
   ObjectsDeleteAll(0, PV_PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(PV_BUF0 + 0, PV_g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(PV_BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PV_g_arUp = ShortToString(0x25B2); PV_g_arDn = ShortToString(0x25BC);
   PV_LoadStates();
   PV_DrawButtons();
   EventSetTimer(60);
   IndicatorSetString(INDICATOR_SHORTNAME, "Proven Edges");
   return(INIT_SUCCEEDED);
}

void PV_OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, PV_PFX);
   ChartRedraw();
}

void PV_OnTimer()
{
   if(PV_g_total < 50) return;
   PV_Compute();
   PV_DrawAll();
   PV_DrawPanel(PV_g_c[PV_g_total - 1]);
   ChartRedraw();
}

void PV_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && PV_g_total > 50) { PV_DrawButtons(); PV_DrawPanel(PV_g_c[PV_g_total - 1]); ChartRedraw(); return; }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = PV_PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= PV_NB) return;
   PV_g_on[i] = !PV_g_on[i];
   PV_SaveStates();
   PV_DrawButtons();
   if(PV_g_total > 50) { PV_DrawAll(); PV_DrawPanel(PV_g_c[PV_g_total - 1]); }
   ChartRedraw();
}

int PV_OnCalculate(const int rates_total,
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
   bool retry = (!PV_g_dOk && TimeLocal() - PV_g_lastTry >= 2);
   if(time[rates_total - 1] != PV_g_lastBar || prev_calculated == 0 || retry)
   {
      PV_g_lastTry = TimeLocal();
      PV_g_lastBar = time[rates_total - 1];
      PV_g_total = rates_total;
      ArrayCopy(PV_g_c, close); ArrayCopy(PV_g_t, time);
      PV_Compute();
      PV_DrawAll();
   }
   else if(PV_g_total == rates_total)
   {
      PV_g_c[rates_total - 1] = close[rates_total - 1];
   }
   PV_DrawButtons();
   PV_DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// ENGINE SG  (generated from Indicators/SmartMoney_Signal.mq5)
//==================================================================

//+------------------------------------------------------------------+
//|                                           SmartMoney_Signal.mq5  |
//|   ONE tested signal, easy to read:                               |
//|     BUY / SELL arrow on the entry candle, ENTRY + STOP + TARGET  |
//|     lines, result of every past signal, and a small panel.       |
//|   Works on any chart up to H1; the signal is always H1.          |
//|   Closed candles only: arrows never move or disappear.           |
//|   Evidence: docs/guides/SmartMoney_Signal_Guide.pdf          |
//+------------------------------------------------------------------+

input group "[SG] === MAIN SIGNAL ==="
input double SG_InpStopATR     = 4.0;    // Stop and trailing distance (x ATR H1) - tested: 3 to 6
input bool   SG_InpHalfTP1     = false;  // Close half at Target 1 (more wins, about half the profit)
input int    SG_InpHistBars    = 15000;  // H1 candles of history to show and measure
input int    SG_InpShowTrades  = 40;     // Past signals drawn on the chart
input bool   SG_InpSigAlert    = true;   // Popup on a new signal / closed trade
input bool   SG_InpSigPush     = false;  // Push notification to the phone
input color  SG_InpBuyClr      = C'0,170,120';  // Buy colour
input color  SG_InpSellClr     = C'225,60,60';  // Sell colour
input int    SG_InpSigPanelW   = 330;    // Panel width
input int    SG_InpSigPanelY   = 20;     // Panel Y
input int    SG_InpSigFont     = 9;      // Panel font size

//@SIGNAL_CORE BEGIN (edit tools/signal_core.mqh)
//==================================================================
// SIGNAL CORE  (single source: tools/signal_core.mqh, injected by tools/build_suite.py)
//   BUY : D1 trend is up   and an H1 candle CLOSES above the high of the 55 candles before it
//   SELL: D1 trend is down and an H1 candle CLOSES below the low  of the 55 candles before it
//   Entry = open of the next H1 candle, stop = 4 x ATR(14), then the stop trails 4 x ATR behind
//   the best price. Closed candles only: a signal never moves or disappears (no repaint).
//   D1 trend = sign of the 1/3/6/12-month returns + SMA200 + Turtle 55/20, at least 2 net votes.
//   Same rules as tools/backtest/holdout.py (verified trade by trade, tools/backtest/parity.py).
//==================================================================
#define SG_SIG_N 55
struct SG_SSigTrade
{
   int      eBar, xBar, side;             // H1 bar index of entry / exit, +1 buy, -1 sell
   datetime tIn, tOut;
   double   pIn, pOut, atrIn, stop0, stop, tp1, resR;
   bool     isOpen, hitTP1;
};

int SG_SigSgn(double v) { return v > 0 ? 1 : (v < 0 ? -1 : 0); }

// trend after each completed D1 candle
void SG_SigDaily(const MqlRates &d[], int nd, int &tr[])
{
   ArrayResize(tr, nd);
   int turtle = 0;
   double sum = 0;
   for(int i = 0; i < nd; i++)
   {
      tr[i] = 0;
      sum += d[i].close;
      if(i >= 200) sum -= d[i - 200].close;
      if(i >= 55)
      {
         double hS = -1e300, lS = 1e300, hF = -1e300, lF = 1e300;
         for(int k = i - 55; k < i; k++)
         {
            hS = MathMax(hS, d[k].high); lS = MathMin(lS, d[k].low);
            if(k >= i - 20) { hF = MathMax(hF, d[k].high); lF = MathMin(lF, d[k].low); }
         }
         double c = d[i].close;
         if(turtle != 1 && c > hS)       turtle = 1;
         else if(turtle != -1 && c < lS) turtle = -1;
         else if(turtle == 1 && c < lF)  turtle = 0;
         else if(turtle == -1 && c > hF) turtle = 0;
      }
      if(i < 252) continue;
      double c0 = d[i].close;
      int ts = SG_SigSgn(c0 - d[i - 21].close) + SG_SigSgn(c0 - d[i - 63].close) + SG_SigSgn(c0 - d[i - 126].close) + SG_SigSgn(c0 - d[i - 252].close);
      int net = SG_SigSgn((double)ts) + SG_SigSgn(c0 - sum / 200.0) + turtle;
      tr[i] = (net >= 2) ? 1 : (net <= -2 ? -1 : 0);
   }
}

// per H1 bar: D1 trend known at that time, ATR, channel and signal. The last bar of h[] is the forming one.
void SG_SigSeries(const MqlRates &h[], int n, const MqlRates &d[], int nd, int &trend[], double &atr[], int &sig[])
{
   int dt[];
   SG_SigDaily(d, nd, dt);
   ArrayResize(trend, n); ArrayResize(atr, n); ArrayResize(sig, n);
   int k = -1;
   for(int i = 0; i < n; i++)
   {
      while(k + 1 < nd && d[k + 1].time <= h[i].time) k++;
      trend[i] = (k >= 1) ? dt[k - 1] : 0;                       // last COMPLETED day
      double tr = h[i].high - h[i].low;
      if(i > 0) tr = MathMax(tr, MathMax(MathAbs(h[i].high - h[i - 1].close), MathAbs(h[i].low - h[i - 1].close)));
      atr[i] = (i == 0) ? tr : (atr[i - 1] * 13.0 + tr) / 14.0;
      sig[i] = 0;
      if(i < SG_SIG_N + 1 || i >= n - 1 || trend[i] == 0) continue;  // closed bars only
      double hh = -1e300, ll = 1e300, hp = -1e300, lp = 1e300;
      for(int j = i - SG_SIG_N; j < i; j++)         { hh = MathMax(hh, h[j].high); ll = MathMin(ll, h[j].low); }
      for(int j = i - 1 - SG_SIG_N; j < i - 1; j++) { hp = MathMax(hp, h[j].high); lp = MathMin(lp, h[j].low); }
      if(trend[i] == 1  && h[i].close > hh && h[i - 1].close <= hp) sig[i] = 1;
      if(trend[i] == -1 && h[i].close < ll && h[i - 1].close >= lp) sig[i] = -1;
   }
}

// one trade at a time; if stop and target fall in one candle the stop counts. Returns the number of trades.
int SG_SigSimulate(const MqlRates &h[], int n, const double &atr[], const int &sig[], double kAtr, double part, double pnt, SG_SSigTrade &t[])
{
   int cnt = 0, i = 0;
   ArrayResize(t, 0);
   while(i < n - 1)
   {
      if(sig[i] == 0 || atr[i] <= 0) { i++; continue; }
      int s = sig[i], e = i + 1;
      double r = kAtr * atr[i], px = h[e].open, best = px, stop = px - s * r, bank = 0, w = 1, out = 0;
      bool closed = false, tp = false;
      int x = e;
      for(int j = e; j < n; j++)
      {
         x = j;
         if(s > 0 && h[j].low <= stop)  { out = MathMin(stop, h[j].open); closed = true; break; }
         if(s < 0 && h[j].high >= stop) { out = MathMax(stop, h[j].open); closed = true; break; }
         if(!tp && ((s > 0 && h[j].high >= px + 0.5 * r) || (s < 0 && h[j].low <= px - 0.5 * r)))
         {
            tp = true;
            if(part > 0) { bank = part * 0.5; w = 1.0 - part; }
         }
         if(j == n - 1) break;                                    // forming candle: do not trail yet
         if(s > 0) { best = MathMax(best, h[j].high); stop = MathMax(stop, best - r); }
         else      { best = MathMin(best, h[j].low);  stop = MathMin(stop, best + r); }
      }
      if(!closed) out = h[n - 1].close;
      ArrayResize(t, cnt + 1, 256);
      t[cnt].eBar = e; t[cnt].xBar = x; t[cnt].side = s;
      t[cnt].tIn = h[e].time; t[cnt].tOut = h[x].time;
      t[cnt].pIn = px; t[cnt].pOut = out; t[cnt].atrIn = atr[i];
      t[cnt].stop0 = px - s * r; t[cnt].stop = stop; t[cnt].tp1 = px + s * 0.5 * r;
      t[cnt].resR = bank + w * s * (out - px) / r - (double)h[e].spread * pnt / r;
      t[cnt].isOpen = !closed; t[cnt].hitTP1 = tp;
      cnt++;
      if(!closed) break;
      i = x;
   }
   return cnt;
}
//@SIGNAL_CORE END

#define SG_PFX  "SMSIG_"


double    SG_g_buf[];
int       SG_g_total = 0;
bool      SG_g_ok = false;
string    SG_g_msg = "loading H1 / D1 history...";
MqlRates  SG_g_h[], SG_g_d[];
int       SG_g_trend[], SG_g_sig[];
double    SG_g_atr[];
SG_SSigTrade SG_g_tr[];
int       SG_g_nt = 0, SG_g_nh = 0;
int       SG_g_state = 0;                  // +2 new buy, +1 buy running, 0 wait, -1 sell running, -2 new sell
int       SG_g_dTrend = 0;
double    SG_g_trigger = 0;                // H1 close beyond this price gives the next signal
datetime  SG_g_lastH1 = 0, SG_g_lastTry = 0, SG_g_alertIn = 0;
bool      SG_g_alertInit = false, SG_g_alertOpen = false;
int       SG_g_rows = 0;
string    SG_g_up = "", SG_g_dn = "";
// measured on this broker's own history
int       SG_g_sN = 0, SG_g_sWin = 0, SG_g_s2Win = 0, SG_g_yN = 0, SG_g_yWin = 0;
double    SG_g_sPF = 0, SG_g_sAvg = 0, SG_g_s2PF = 0, SG_g_s2Avg = 0, SG_g_ySum = 0;

bool SG_IsGold()
{
   string s = _Symbol;
   StringToUpper(s);
   return StringFind(s, "XAU") >= 0 || StringFind(s, "GOLD") >= 0;
}

string SG_Px(double p) { return DoubleToString(p, _Digits); }

bool SG_LoadBars()
{
   int want = MathMax(1500, SG_InpHistBars);
   int nh = CopyRates(_Symbol, PERIOD_H1, 0, want, SG_g_h);
   if(nh < 400) { SG_g_msg = "loading H1 history..."; return false; }
   MqlRates all[];
   int na = CopyRates(_Symbol, PERIOD_D1, 0, want / 23 + 420, all);
   if(na < 270) { SG_g_msg = "loading D1 history..."; return false; }
   ArrayResize(SG_g_d, na);
   int nd = 0;
   for(int i = 0; i < na; i++)                       // brokers with a small Sunday candle: leave it out
   {
      MqlDateTime q;
      TimeToStruct(all[i].time, q);
      if(q.day_of_week == 0) continue;
      SG_g_d[nd] = all[i];
      nd++;
   }
   ArrayResize(SG_g_d, nd);
   SG_g_nh = nh;
   SG_SigSeries(SG_g_h, nh, SG_g_d, nd, SG_g_trend, SG_g_atr, SG_g_sig);
   return true;
}

void SG_Measure()
{
   SG_SSigTrade f[];
   int n = SG_SigSimulate(SG_g_h, SG_g_nh, SG_g_atr, SG_g_sig, SG_InpStopATR, 0.0, _Point, f);
   double w = 0, l = 0, sum = 0;
   SG_g_sN = 0; SG_g_sWin = 0; SG_g_yN = 0; SG_g_yWin = 0; SG_g_ySum = 0;
   datetime yr = SG_g_h[SG_g_nh - 1].time - 365 * 86400;
   for(int i = 0; i < n; i++)
   {
      if(f[i].isOpen) continue;
      double r = f[i].resR;
      SG_g_sN++; sum += r;
      if(r > 0) { SG_g_sWin++; w += r; } else l -= r;
      if(f[i].tIn >= yr) { SG_g_yN++; SG_g_ySum += r; if(r > 0) SG_g_yWin++; }
   }
   SG_g_sPF = (l > 0) ? w / l : 0; SG_g_sAvg = (SG_g_sN > 0) ? sum / SG_g_sN : 0;
   n = SG_SigSimulate(SG_g_h, SG_g_nh, SG_g_atr, SG_g_sig, SG_InpStopATR, 0.5, _Point, f);
   w = 0; l = 0; sum = 0; SG_g_s2Win = 0;
   for(int i = 0; i < n; i++)
   {
      if(f[i].isOpen) continue;
      double r = f[i].resR;
      sum += r;
      if(r > 0) { SG_g_s2Win++; w += r; } else l -= r;
   }
   SG_g_s2PF = (l > 0) ? w / l : 0; SG_g_s2Avg = (SG_g_sN > 0) ? sum / SG_g_sN : 0;
}

void SG_Tell(string m)
{
   if(SG_InpSigAlert) Alert(m);
   if(SG_InpSigPush)  SendNotification(m);
}

void SG_Compute()
{
   SG_g_ok = SG_LoadBars();
   if(!SG_g_ok) return;
   SG_g_nt = SG_SigSimulate(SG_g_h, SG_g_nh, SG_g_atr, SG_g_sig, SG_InpStopATR, SG_InpHalfTP1 ? 0.5 : 0.0, _Point, SG_g_tr);
   SG_g_dTrend = SG_g_trend[SG_g_nh - 1];
   SG_g_state = 0;
   if(SG_g_nt > 0 && SG_g_tr[SG_g_nt - 1].isOpen)
      SG_g_state = SG_g_tr[SG_g_nt - 1].side * (SG_g_tr[SG_g_nt - 1].eBar == SG_g_nh - 1 ? 2 : 1);
   double hh = -DBL_MAX, ll = DBL_MAX;
   for(int j = SG_g_nh - 1 - SG_SIG_N; j < SG_g_nh - 1; j++) { hh = MathMax(hh, SG_g_h[j].high); ll = MathMin(ll, SG_g_h[j].low); }
   SG_g_trigger = (SG_g_dTrend > 0) ? hh : (SG_g_dTrend < 0 ? ll : 0);
   if(SG_g_lastH1 != SG_g_h[SG_g_nh - 1].time) { SG_g_lastH1 = SG_g_h[SG_g_nh - 1].time; SG_Measure(); }
   // alerts: only for what happens after the indicator was attached
   if(SG_g_nt > 0)
   {
      int k = SG_g_nt - 1;
      if(SG_g_alertInit && SG_g_alertOpen)
         for(int i = k; i >= 0 && SG_g_tr[i].tIn >= SG_g_alertIn; i--)
            if(SG_g_tr[i].tIn == SG_g_alertIn && !SG_g_tr[i].isOpen)
               SG_Tell(_Symbol + ": " + (SG_g_tr[i].side > 0 ? "BUY" : "SELL") + " CLOSED at " + SG_Px(SG_g_tr[i].pOut) + StringFormat("  result %+.1fR", SG_g_tr[i].resR));
      if(SG_g_alertInit && SG_g_tr[k].tIn > SG_g_alertIn && SG_g_tr[k].isOpen)
         SG_Tell(_Symbol + ": NEW " + (SG_g_tr[k].side > 0 ? "BUY" : "SELL") + "  entry " + SG_Px(SG_g_tr[k].pIn) + "  stop loss " + SG_Px(SG_g_tr[k].stop0) + "  target 1 " + SG_Px(SG_g_tr[k].tp1));
      SG_g_alertIn = SG_g_tr[k].tIn;
      SG_g_alertOpen = SG_g_tr[k].isOpen;
   }
   SG_g_alertInit = true;
}

//------------------------------------------------------------------
// drawing
//------------------------------------------------------------------
void SG_Seg(string n, datetime t1, double p1, datetime t2, double p2, color c, ENUM_LINE_STYLE st, int w)
{
   ObjectCreate(0, n, OBJ_TREND, 0, t1, p1, t2, p2);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void SG_Txt(string n, datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
{
   ObjectCreate(0, n, OBJ_TEXT, 0, t, p);
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Arial Black");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void SG_DrawTrades()
{
   ObjectsDeleteAll(0, SG_PFX + "o");
   if(!SG_g_ok) return;
   int from = MathMax(0, SG_g_nt - MathMax(1, SG_InpShowTrades));
   for(int i = from; i < SG_g_nt; i++)
   {
      string id = SG_PFX + "o" + IntegerToString(i);
      int s = SG_g_tr[i].side, e = SG_g_tr[i].eBar;
      color c = (s > 0) ? SG_InpBuyClr : SG_InpSellClr;
      double off = 0.4 * SG_g_tr[i].atrIn;
      // arrow + word on the entry candle
      SG_Txt(id + "a", SG_g_tr[i].tIn, s > 0 ? SG_g_h[e].low - off : SG_g_h[e].high + off, s > 0 ? SG_g_up + " BUY" : SG_g_dn + " SELL", c, 11,
          s > 0 ? ANCHOR_UPPER : ANCHOR_LOWER);
      if(!SG_g_tr[i].isOpen)
      {
         bool win = (SG_g_tr[i].resR > 0);
         color rc = win ? SG_InpBuyClr : clrGray;
         SG_Seg(id + "l", SG_g_tr[i].tIn, SG_g_tr[i].pIn, SG_g_tr[i].tOut, SG_g_tr[i].pOut, rc, STYLE_DOT, 1);
         SG_Txt(id + "r", SG_g_tr[i].tOut, SG_g_tr[i].pOut, StringFormat(" EXIT %+.1fR", SG_g_tr[i].resR), rc, 8, ANCHOR_LEFT);
         continue;
      }
      datetime t1 = SG_g_tr[i].tIn, t2 = SG_g_h[SG_g_nh - 1].time + 6 * 3600;
      SG_Seg(id + "e", t1, SG_g_tr[i].pIn, t2, SG_g_tr[i].pIn, clrDodgerBlue, STYLE_SOLID, 2);
      SG_Seg(id + "s", t1, SG_g_tr[i].stop, t2, SG_g_tr[i].stop, SG_InpSellClr, STYLE_SOLID, 2);
      SG_Seg(id + "t", t1, SG_g_tr[i].tp1, t2, SG_g_tr[i].tp1, SG_InpBuyClr, STYLE_DASH, 1);
      SG_Txt(id + "et", t2, SG_g_tr[i].pIn, " ENTRY " + SG_Px(SG_g_tr[i].pIn), clrDodgerBlue, 9, ANCHOR_LEFT);
      SG_Txt(id + "st", t2, SG_g_tr[i].stop, " STOP LOSS " + SG_Px(SG_g_tr[i].stop), SG_InpSellClr, 9, ANCHOR_LEFT);
      SG_Txt(id + "tt", t2, SG_g_tr[i].tp1, " TARGET 1 " + SG_Px(SG_g_tr[i].tp1) + (SG_g_tr[i].hitTP1 ? " (hit)" : ""), SG_InpBuyClr, 9, ANCHOR_LEFT);
   }
   // where the next signal would start
   if(SG_g_state == 0 && SG_g_trigger > 0)
   {
      datetime a = SG_g_h[SG_g_nh - 1].time - 12 * 3600, b = SG_g_h[SG_g_nh - 1].time + 6 * 3600;
      color c = (SG_g_dTrend > 0) ? SG_InpBuyClr : SG_InpSellClr;
      SG_Seg(SG_PFX + "oN", a, SG_g_trigger, b, SG_g_trigger, c, STYLE_DASHDOT, 1);
      SG_Txt(SG_PFX + "oNt", b, SG_g_trigger, (SG_g_dTrend > 0 ? " BUY if H1 closes above " : " SELL if H1 closes below ") + SG_Px(SG_g_trigger), c, 9, ANCHOR_LEFT);
   }
}

void SG_Lbl(string n, int x, int y, string s, color c, int sz, string font)
{
   if(ObjectFind(0, n) < 0)
   {
      ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetString(0, n, OBJPROP_FONT, font);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, sz);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetString(0, n, OBJPROP_TEXT, s == "" ? " " : s);
}

void SG_Rect(string n, int x, int y, int w, int h, color bg, color brd)
{
   if(ObjectFind(0, n) < 0)
   {
      ObjectCreate(0, n, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, n, OBJPROP_COLOR, brd);
}

string SG_StateText()
{
   if(!SG_g_ok) return SG_g_msg;
   if(SG_g_state == 2)  return "BUY NOW " + SG_g_up;
   if(SG_g_state == -2) return "SELL NOW " + SG_g_dn;
   if(SG_g_state == 1)  return "BUY RUNNING " + SG_g_up;
   if(SG_g_state == -1) return "SELL RUNNING " + SG_g_dn;
   return "WAIT";
}

color SG_StateColor()
{
   if(SG_g_state > 0) return SG_g_state == 2 ? C'0,140,90' : C'0,95,72';
   if(SG_g_state < 0) return SG_g_state == -2 ? C'200,30,30' : C'130,45,45';
   return C'85,85,95';
}

// one line for the suite's top bar
string SG_ShortText()
{
   if(!SG_g_ok) return "SIGNAL: " + SG_g_msg;
   if(SG_g_state != 0)
   {
      int k = SG_g_nt - 1;
      return SG_StateText() + "   entry " + SG_Px(SG_g_tr[k].pIn) + "   stop loss " + SG_Px(SG_g_tr[k].stop) + StringFormat("   now %+.1fR", SG_g_tr[k].resR);
   }
   if(SG_g_dTrend == 0) return "WAIT   no clear D1 trend";
   return "WAIT   " + (SG_g_dTrend > 0 ? "BUY if H1 closes above " : "SELL if H1 closes below ") + SG_Px(SG_g_trigger);
}

void SG_DrawPanel()
{
   int a = Hub_Active();
   if(a >= 0 && a != 99) { ObjectsDeleteAll(0, SG_PFX + "P"); SG_g_rows = 0; return; }
   string k[16], v[16];
   color  c[16];
   int n = 0;
   color txt = C'215,220,230', dim = C'140,150,170';
   if(!SG_g_ok) { k[n] = "Status"; v[n] = SG_g_msg; c[n] = dim; n++; }
   else
   {
      if(SG_g_state != 0)
      {
         int q = SG_g_nt - 1;
         k[n] = "What to do"; v[n] = MathAbs(SG_g_state) == 2 ? "new signal: enter in this H1 candle" : "already running: do not enter late"; c[n] = clrGold; n++;
         k[n] = "Entry";      v[n] = SG_Px(SG_g_tr[q].pIn) + "  (" + TimeToString(SG_g_tr[q].tIn, TIME_DATE | TIME_MINUTES) + ")"; c[n] = clrDodgerBlue; n++;
         k[n] = "Stop loss";  v[n] = SG_Px(SG_g_tr[q].stop) + "  (moves with price)"; c[n] = SG_InpSellClr; n++;
         k[n] = "Target 1";   v[n] = SG_Px(SG_g_tr[q].tp1) + (SG_g_tr[q].hitTP1 ? "  hit" : ""); c[n] = SG_InpBuyClr; n++;
         k[n] = "Result now"; v[n] = StringFormat("%+.2f R", SG_g_tr[q].resR); c[n] = SG_g_tr[q].resR >= 0 ? SG_InpBuyClr : SG_InpSellClr; n++;
      }
      else
      {
         k[n] = "What to do"; v[n] = "no trade now"; c[n] = clrGold; n++;
         k[n] = "Next signal"; v[n] = (SG_g_dTrend == 0) ? "D1 trend is not clear" : (SG_g_dTrend > 0 ? "BUY if H1 closes above " : "SELL if H1 closes below ") + SG_Px(SG_g_trigger); c[n] = txt; n++;
      }
      k[n] = "D1 trend"; v[n] = SG_g_dTrend > 0 ? "UP: only BUY signals" : (SG_g_dTrend < 0 ? "DOWN: only SELL signals" : "FLAT: no signals"); c[n] = SG_g_dTrend > 0 ? SG_InpBuyClr : (SG_g_dTrend < 0 ? SG_InpSellClr : dim); n++;
      if(SG_g_sN > 0)
      {
         k[n] = "Tested here"; v[n] = StringFormat("%d trades since %s", SG_g_sN, TimeToString(SG_g_h[0].time, TIME_DATE)); c[n] = txt; n++;
         k[n] = " full trail"; v[n] = StringFormat("win %.0f%%  PF %.2f  avg %+.2fR", 100.0 * SG_g_sWin / SG_g_sN, SG_g_sPF, SG_g_sAvg); c[n] = SG_g_sPF > 1.1 ? SG_InpBuyClr : SG_InpSellClr; n++;
         k[n] = " half at T1"; v[n] = StringFormat("win %.0f%%  PF %.2f  avg %+.2fR", 100.0 * SG_g_s2Win / SG_g_sN, SG_g_s2PF, SG_g_s2Avg); c[n] = SG_g_s2PF > 1.1 ? SG_InpBuyClr : SG_InpSellClr; n++;
         k[n] = " last 12 months"; v[n] = StringFormat("%d trades  win %.0f%%  %+.1fR", SG_g_yN, SG_g_yN > 0 ? 100.0 * SG_g_yWin / SG_g_yN : 0.0, SG_g_ySum); c[n] = txt; n++;
      }
      if(!SG_IsGold()) { k[n] = "WARNING"; v[n] = "no edge found here, tested on GOLD only"; c[n] = clrOrange; n++; }
   }
   int rh = SG_InpSigFont + 9, W = SG_InpSigPanelW, hd = 34;
   int x = MathMax(0, (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - W - 72), y = SG_InpSigPanelY;
   if(SG_g_rows == 0) ObjectsDeleteAll(0, SG_PFX + "P");      // first draw: boxes must be created before the text
   SG_Rect(SG_PFX + "P0", x, y, W, hd, SG_StateColor(), clrBlack);
   SG_Rect(SG_PFX + "P1", x, y + hd, W, n * rh + 10, C'16,20,28', C'70,80,100');
   SG_Lbl(SG_PFX + "PT", x + 10, y + 7, SG_StateText(), clrWhite, SG_g_ok ? 13 : 10, "Arial Black");
   for(int i = 0; i < n; i++)
   {
      SG_Lbl(SG_PFX + "Pk" + IntegerToString(i), x + 8, y + hd + 5 + i * rh, k[i], dim, SG_InpSigFont, "Arial");
      SG_Lbl(SG_PFX + "Pv" + IntegerToString(i), x + 100, y + hd + 5 + i * rh, v[i], c[i], SG_InpSigFont, "Arial Bold");
   }
   for(int i = n; i < SG_g_rows; i++) { ObjectDelete(0, SG_PFX + "Pk" + IntegerToString(i)); ObjectDelete(0, SG_PFX + "Pv" + IntegerToString(i)); }
   SG_g_rows = n;
}

void SG_Refresh()
{
   SG_Compute();
   SG_DrawTrades();
   SG_DrawPanel();
   if(SG_g_total > 0 && SG_g_total <= ArraySize(SG_g_buf)) SG_g_buf[SG_g_total - 1] = SG_g_state;
}

// cheap live update between H1 candles; true = the stop or target was touched, recompute
bool SG_Live(double px)
{
   if(!SG_g_ok || SG_g_nh < 2 || SG_g_nt < 1 || !SG_g_tr[SG_g_nt - 1].isOpen) return false;
   int k = SG_g_nt - 1, s = SG_g_tr[k].side;
   double r = SG_InpStopATR * SG_g_tr[k].atrIn;
   if(r > 0)
   {
      double cst = (double)SG_g_h[SG_g_tr[k].eBar].spread * _Point / r;
      double w = (SG_InpHalfTP1 && SG_g_tr[k].hitTP1) ? 0.5 : 1.0;
      SG_g_tr[k].resR = (1.0 - w) * 0.5 + w * s * (px - SG_g_tr[k].pIn) / r - cst;
   }
   if((s > 0 && px <= SG_g_tr[k].stop) || (s < 0 && px >= SG_g_tr[k].stop)) return true;
   return !SG_g_tr[k].hitTP1 && ((s > 0 && px >= SG_g_tr[k].tp1) || (s < 0 && px <= SG_g_tr[k].tp1));
}

//==================================================================
// HANDLERS
//==================================================================
int SG_OnInit()
{
   ObjectsDeleteAll(0, SG_PFX);                 // old panel pieces saved inside a template or profile
   if(SG_InpStopATR <= 0) { Print("Stop distance must be above 0"); return(INIT_PARAMETERS_INCORRECT); }
   SetIndexBuffer(SG_BUF0 + 0, SG_g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(SG_BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   SG_g_up = ShortToString(0x25B2); SG_g_dn = ShortToString(0x25BC);
   SG_g_lastH1 = 0; SG_g_alertInit = false; SG_g_ok = false;
   IndicatorSetString(INDICATOR_SHORTNAME, "SmartMoney Signal");
   EventSetTimer(30);
   return(INIT_SUCCEEDED);
}

void SG_OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, SG_PFX);
   ChartRedraw();
}

void SG_OnTimer()
{
   if(SG_g_total < 2) return;
   SG_Refresh();
   ChartRedraw();
}

void SG_OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && SG_g_total > 1) { SG_DrawPanel(); ChartRedraw(); }
}

int SG_OnCalculate(const int rates_total,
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
   if(rates_total < 2) return(0);
   SG_g_total = rates_total;
   if(prev_calculated <= 0) ArrayInitialize(SG_g_buf, EMPTY_VALUE);
   else for(int i = prev_calculated; i < rates_total - 1; i++) SG_g_buf[i] = EMPTY_VALUE;
   datetime h1 = iTime(_Symbol, PERIOD_H1, 0);
   bool retry = (!SG_g_ok && TimeLocal() - SG_g_lastTry >= 2);
   if(prev_calculated == 0 || retry || (SG_g_ok && h1 != SG_g_lastH1) || SG_Live(close[rates_total - 1]))
   {
      SG_g_lastTry = TimeLocal();
      SG_Refresh();
   }
   else SG_DrawPanel();
   SG_g_buf[rates_total - 1] = SG_g_state;
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+


//==================================================================
// SUITE HUB
//   * method menu (one button per method, shows that method's vote)
//   * OVERALL signal = confluence of all methods
//   * SOLO / ALL view
//==================================================================
#define HUB_PFX "SMHUB_"
#define HUB_NM  12
#define HUB_NA  (-9)

string   g_hubName[HUB_NM] = {"SMC","ICT","AMD","PATTERNS","ORDER FLOW","PENDING","WHALE","SENTIMENT","BANKS","NEWS","RISK","PROVEN"};
// evidence weights from the research panel (docs/research_world): A = peer-reviewed 2.0 ... folklore 0.5, tools 0
// panel consensus (discussion_1_quant, discussion_2_gold): cap the trend family, folklore = display only (0)
double   g_hubW[HUB_NM]    = {0.5, 0.5, 0.0, 0.0, 0.5, 0.0, 0.25, 0.5, 1.0, 0.75, 0.0, 2.0};
string   g_hubGrade[HUB_NM] = {"C (structure trend)","C/D (HTF trend part B)","D - display only","C/weak - display only",
                               "C (tick proxy)","D (estimated) - display only","C/D","C (extremes only)",
                               "A/B (CTA, fixes, IB)","B (surprise) + veto","tool (veto only)","A (peer-reviewed)"};
string   g_hubLearn[HUB_NM] =
{
   "SMC: market structure (BOS/CHoCH), order blocks, FVG, liquidity. Vote = swing trend when internal structure agrees.",
   "ICT: HTF bias, sessions, Silver Bullet, OTE, ICT Model 1 (sweep > BOS > FVG > IOFED). Vote = live Model 1 setup, else HTF trend.",
   "AMD / Power of 3: Asia accumulation, Judas swing manipulation, distribution. Vote = today's confirmed AMD direction.",
   "Chart patterns: double top/bottom, head & shoulders, wedges. Vote = direction of an ACTIVE (neckline broken) pattern.",
   "Order flow: who is hitting the market now (tick-rule buy vs sell flow, estimated delta). Vote = 1h flow > 55% one side.",
   "Pending / hidden orders and liquidity: price is drawn to the bigger untouched stop pool (draw on liquidity) within 3 ATR.",
   "Whale: VSA climax/absorption, Wyckoff spring/upthrust, CVD divergence, VWAP. Vote = Whale Score beyond +/-15.",
   "Sentiment: retail positioning (contrarian), OANDA positions, COT large speculators. Needs the feeder EAs.",
   "Banks / institutions: daily-weekly-monthly opens, Initial Balance, ADR exhaustion, CTA trend (time-series momentum), dollar index, hour-of-day seasonality.",
   "News: MT5 economic calendar. Blackout 30 min before to 15 min after high-impact events (vetoes the overall signal); after a release, the surprise direction votes for up to 4 hours.",
   "Risk: lot size from your stop, costs, Kelly ceiling and a prop-style daily equity guard. A tool, it does not vote, but STOP TRADING vetoes the overall signal.",
   "Proven edges (peer-reviewed): time-series momentum, 200-day trend, Donchian breakout, carry, volatility regime. Highest weight in the overall signal."
};
int      g_hubVote[HUB_NM];
string   g_hubWhy[HUB_NM];
int      g_hubActive = 0;
bool     g_hubSolo = true;
int      g_hubOverall = 0, g_hubPrev = 99, g_hubBuy = 0, g_hubSell = 0, g_hubN = 0;
datetime g_hubLastBar = 0;
string   g_hubUp = "", g_hubDn = "";
double   HubBuf[];

bool     g_hubSig = true;        // SIGNAL view: clean chart, only the main signal
// 99 = SIGNAL view; SENTIMENT lives in the WHALE panel, 8 = BANKS, 9 = NEWS ... HUB_NM = AI LEARN
int  Hub_Active()       { return g_hubSig ? 99 : (g_hubActive == 7 ? 6 : g_hubActive); }
bool Hub_Visible(int m) { return !g_hubSig && (!g_hubSolo || m == Hub_Active()); }

string Hub_Dir(int d) { return d > 0 ? "BULL" : (d < 0 ? "BEAR" : "FLAT"); }

//------------------------------------------------------------------
// votes (+1 buy, -1 sell, 0 neutral, HUB_NA no data)
//------------------------------------------------------------------
int Vote_SMC(string &why)
{
   if(SMC_g_total < 10) { why = "loading"; return HUB_NA; }
   int s = SMC_g_sw.trend, i = SMC_g_in.trend;
   why = "swing " + Hub_Dir(s) + ", internal " + Hub_Dir(i);
   if(s != 0 && (i == s || i == 0)) return s;
   return 0;
}

int Vote_ICT(string &why)
{
   if(SMC_g_total < 10) { why = "loading"; return HUB_NA; }
   int n = ArraySize(SMC_g_tr);
   if(n > 0)
   {
      int st = SMC_g_tr[n - 1].state;
      if((st == 0 || st == 1) && SMC_g_total - 2 - SMC_g_tr[n - 1].setup <= 40)
      {
         why = "ICT Model 1 " + (st == 0 ? "pending " : "active ") + Hub_Dir(SMC_g_tr[n - 1].dir);
         return SMC_g_tr[n - 1].dir;
      }
   }
   int h = SMC_HTFNow(0);
   why = "HTF " + SMC_TFName(SMC_g_htf[0]) + " " + Hub_Dir(h);
   return h;
}

int Vote_AMD(string &why)
{
   if(!SMC_g_amdOk) { why = "needs an M1-H1 chart"; return HUB_NA; }
   int n = ArraySize(SMC_g_amd);
   if(n == 0) { why = "no data"; return HUB_NA; }
   int st = SMC_g_amd[n - 1].state;
   if(st == 0)      why = "no Judas swing yet today";
   else if(st == 3) why = "Judas swing seen, not confirmed";
   else             why = "today " + Hub_Dir(SMC_g_amd[n - 1].mDir) + (st == 2 ? " (target hit)" : (st == -1 ? " (failed)" : ""));
   return SMC_g_amdBias;
}

int Vote_PAT(string &why)
{
   int n = ArraySize(SMC_g_pt);
   for(int i = n - 1; i >= 0 && i >= n - 12; i--)
      if(SMC_g_pt[i].state == 1) { why = SMC_g_patName[SMC_g_pt[i].kind] + " active"; return SMC_g_pt[i].dir; }
   why = "no active pattern";
   return 0;
}

int Vote_FLOW(string &why)
{
   if(OF_g_tkN > 0)
   {
      double b = OF_g_tkBuy1, s = OF_g_tkSell1;
      if(b + s <= 0) { b = OF_g_tkBuy; s = OF_g_tkSell; }
      if(b + s > 0)
      {
         double sh = 100.0 * b / (b + s);
         why = StringFormat("tick flow: buyers %.0f%%", sh);
         return sh >= 55 ? 1 : (sh <= 45 ? -1 : 0);
      }
   }
   double t = OF_g_buyVolWin + OF_g_sellVolWin;
   if(t <= 0) { why = "no data"; return HUB_NA; }
   double d = OF_g_deltaWin / t;
   why = StringFormat("estimated delta %+.0f%%", 100.0 * d);
   return d > 0.05 ? 1 : (d < -0.05 ? -1 : 0);
}

int Vote_PEND(string &why)
{
   if(OF_g_nb <= 0 || OF_g_total < 2) { why = "loading"; return HUB_NA; }
   double px = OF_g_c[OF_g_total - 1], up = 0, dn = 0, pu = 0, pd = 0;
   for(int i = 0; i < OF_g_nb; i++)
   {
      double p = OF_BinPrice(i);
      if(MathAbs(p - px) > 3 * OF_g_atr) continue;
      if(p > px && OF_g_buy[i] > up)  { up = OF_g_buy[i];  pu = p; }
      if(p < px && OF_g_sell[i] > dn) { dn = OF_g_sell[i]; pd = p; }
   }
   if(up > dn * 1.2) { why = "draw on liquidity: buy stops above " + OF_Px(pu); return 1; }
   if(dn > up * 1.2) { why = "draw on liquidity: sell stops below " + OF_Px(pd); return -1; }
   why = "liquidity balanced above / below";
   return 0;
}

int Vote_WHALE(string &why)
{
   if(WH_g_total < 50) { why = "loading"; return HUB_NA; }
   why = StringFormat("whale score %+.0f", WH_g_score);
   return WH_g_score > 15 ? 1 : (WH_g_score < -15 ? -1 : 0);
}

int Vote_SENT(string &why)
{
   int v = 0;
   bool any = false;
   why = "";
   if(WH_g_mfOk)
   {
      any = true;
      why += StringFormat("retail %.0f%% long  ", WH_g_mfLong);
      if(WH_g_mfLong >= 60)  v--;
      if(WH_g_mfShort >= 60) v++;
   }
   if(WH_g_pbOk)
   {
      double t = WH_g_pbLong + WH_g_pbShort;
      if(t > 0)
      {
         any = true;
         if(WH_g_pbLong / t >= 0.6)  v--;
         if(WH_g_pbShort / t >= 0.6) v++;
      }
   }
   if(WH_g_cotOk)
   {
      any = true;
      int c = (WH_g_cotChg > 0) ? 1 : (WH_g_cotChg < 0 ? -1 : 0);
      if(WH_g_cotInv) c = -c;
      v += c;
      why += StringFormat("COT index %.0f", WH_g_cotIdx);
   }
   if(!any) { why = "start SmartMoney_Data_Feeder / OANDA feeder EA"; return HUB_NA; }
   return v > 0 ? 1 : (v < 0 ? -1 : 0);
}

int Vote_BANKS(string &why)
{
   if(BK_g_total < 50) { why = "loading"; return HUB_NA; }
   why = BK_g_voteWhy;
   return BK_g_vote;
}

int Vote_NEWS(string &why)
{
#ifdef HAS_NW
   if(NW_g_total < 2) { why = "loading"; return HUB_NA; }
   why = NW_g_voteWhy;
   return NW_g_vote;
#else
   why = "news engine not included";
   return HUB_NA;
#endif
}

int Vote_RISK(string &why)
{
#ifdef HAS_RK
   why = "tool - see panel";
#else
   why = "risk engine not included";
#endif
   return HUB_NA;      // a tool, never a vote
}

int Vote_PROVEN(string &why)
{
#ifdef HAS_PV
   if(PV_g_total < 2) { why = "loading"; return HUB_NA; }
   why = PV_g_voteWhy;
   return PV_g_vote;
#else
   why = "proven engine not included";
   return HUB_NA;
#endif
}

bool   g_hubVeto = false;
string g_hubVetoWhy = "";
double g_hubScore = 0;
string g_hubGradeNow = "C";

bool Hub_NewsBlackout(string &why)
{
#ifdef HAS_NW_BLACKOUT
   if(NW_g_blackout) { why = "NEWS BLACKOUT"; return true; }
#endif
#ifdef HAS_NW
   if(StringFind(NW_g_voteWhy, "BLACKOUT") >= 0) { why = NW_g_voteWhy; return true; }
#endif
   return false;
}

// research (03 liquidity, discussion 4/5): when the spread is a big part of the stop, the
// break-even win rate becomes unrealistic, so no signal is shown
bool Hub_CostVeto(string &why)
{
   if(InpHubMaxCost <= 0 || SMC_g_total < 3 || ArraySize(SMC_g_atr) < SMC_g_total) return false;
   double atrv = SMC_g_atr[SMC_g_total - 2] * InpAIATR;
   if(atrv <= 0) return false;
   double spr = (double)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * _Point;
   double r = spr / atrv;
   if(r > InpHubMaxCost)
   {
      why = StringFormat("COST: spread is %.0f%% of the stop", 100.0 * r);
      return true;
   }
   return false;
}

bool Hub_RiskStop(string &why)
{
#ifdef HAS_RK_STATUS
   if(RK_g_riskStatus >= 2) { why = "RISK: daily / drawdown limit hit - STOP TRADING"; return true; }
#endif
   return false;
}

void Hub_Compute()
{
   string w;
   g_hubVote[0] = Vote_SMC(w);   g_hubWhy[0] = w;
   g_hubVote[1] = Vote_ICT(w);   g_hubWhy[1] = w;
   g_hubVote[2] = Vote_AMD(w);   g_hubWhy[2] = w;
   g_hubVote[3] = Vote_PAT(w);   g_hubWhy[3] = w;
   g_hubVote[4] = Vote_FLOW(w);  g_hubWhy[4] = w;
   g_hubVote[5] = Vote_PEND(w);  g_hubWhy[5] = w;
   g_hubVote[6] = Vote_WHALE(w); g_hubWhy[6] = w;
   g_hubVote[7] = Vote_SENT(w);  g_hubWhy[7] = w;
   g_hubVote[8] = Vote_BANKS(w); g_hubWhy[8] = w;
   g_hubVote[9] = Vote_NEWS(w);  g_hubWhy[9] = w;
   g_hubVote[10] = Vote_RISK(w); g_hubWhy[10] = w;
   g_hubVote[11] = Vote_PROVEN(w); g_hubWhy[11] = w;
   g_hubBuy = 0; g_hubSell = 0; g_hubN = 0;
   for(int k = 0; k < HUB_NM; k++)
   {
      if(g_hubVote[k] == HUB_NA) continue;
      g_hubN++;
      if(g_hubVote[k] > 0) g_hubBuy++;
      if(g_hubVote[k] < 0) g_hubSell++;
   }
   int o = 0;
   // evidence-weighted score in [-1, +1]
   double sw = 0, sv = 0;
   for(int k = 0; k < HUB_NM; k++)
   {
      if(g_hubVote[k] == HUB_NA || g_hubW[k] <= 0) continue;
      sw += g_hubW[k];
      sv += g_hubW[k] * g_hubVote[k];
   }
   g_hubScore = (sw > 0) ? sv / sw : 0;
   if(InpHubWeighted)
   {
      if(g_hubScore >= 0.5)        o = 2;
      else if(g_hubScore >= 0.25)  o = 1;
      else if(g_hubScore <= -0.5)  o = -2;
      else if(g_hubScore <= -0.25) o = -1;
   }
   else
   {
      if(g_hubBuy >= InpHubStrong && g_hubSell <= 1)       o = 2;
      else if(g_hubSell >= InpHubStrong && g_hubBuy <= 1)  o = -2;
      else if(g_hubBuy - g_hubSell >= 2)                   o = 1;
      else if(g_hubSell - g_hubBuy >= 2)                   o = -1;
   }
   // hard vetoes: news blackout and the risk guard always win
   string vw = "";
   g_hubVeto = Hub_NewsBlackout(vw) || Hub_RiskStop(vw) || Hub_CostVeto(vw);
   g_hubVetoWhy = vw;
   if(g_hubVeto) o = 0;
   // grade: A+ needs the proven-edge layer and the AI to agree
   int pv = g_hubVote[11];
   bool aiAgree = g_aiOk && g_aiAcc > g_aiBase + 2 && g_aiVote != HUB_NA && g_aiVote * o > 0;
   double a = MathAbs(g_hubScore);
   if(o != 0 && a >= 0.5 && pv != HUB_NA && pv * o > 0 && aiAgree) g_hubGradeNow = "A+";
   else if(o != 0 && a >= 0.5) g_hubGradeNow = "A";
   else if(o != 0)             g_hubGradeNow = "B";
   else                        g_hubGradeNow = "C";
#ifdef HAS_SG
   o = SG_g_ok ? SG_g_state : 0;      // the shown signal is the back-tested rule; the votes above are information
#endif
   g_hubOverall = o;
}


//==================================================================
// AI LEARNING
//   For every past bar the suite records what each method said, then
//   checks what price did next: +x ATR first (UP) or -x ATR first
//   (DOWN) within N bars. A logistic regression learns how much each
//   method is worth on THIS symbol and timeframe.
//   Honest test: train on the oldest 70 %, measure accuracy on the
//   newest 30 % it has never seen, then retrain on everything.
//==================================================================
input group "=== AI LEARNING ==="
input bool   InpAI          = true;   // Learn from chart history which methods work
input int    InpAIHorizon   = 12;     // Outcome window (bars ahead)
input double InpAIATR       = 1.0;    // Outcome size (x ATR): up first = UP, down first = DOWN
input double InpAIMinEdge   = 0.06;   // AI votes only when |P(up) - 50%| is above this

#define AI_NF 9
string g_aiName[AI_NF] = {"SMC","ICT","AMD","PATTERNS","FLOW","LIQUIDITY","WHALE","PREM/DISC","VWAP"};
double g_aiW[];                 // learned weights, last element = bias
double g_aiP = 0.5;             // P(up) now
double g_aiAcc = 0, g_aiBase = 0;
int    g_aiTestN = 0, g_aiTrainN = 0;
double g_aiHit[AI_NF];
int    g_aiHitN[AI_NF];
bool   g_aiOk = false;
int    g_aiVote = HUB_NA;
string g_aiMsg = "learning...";
int    g_aiRows = 0;

int AI_DOL(int b)
{
   double atr = SMC_g_atr[b], px = SMC_g_c[b], up = 0, dn = 0;
   int n = ArraySize(OF_g_lvP);
   for(int i = 0; i < n; i++)
   {
      if(OF_g_lvK[i] > b) continue;                          // not known yet at bar b
      if(OF_g_lvE[i] >= 0 && OF_g_lvE[i] <= b) continue;     // already swept
      double d = OF_g_lvP[i] - px;
      if(MathAbs(d) > 3 * atr) continue;
      if(OF_g_lvSide[i] == 1 && d > 0)  up = MathMax(up, OF_g_lvW[i]);
      if(OF_g_lvSide[i] == -1 && d < 0) dn = MathMax(dn, OF_g_lvW[i]);
   }
   if(up > dn * 1.2) return 1;
   if(dn > up * 1.2) return -1;
   return 0;
}

void AI_Features(int b, double &x[])
{
   int s = (int)SMC_TrendBuf[b], i = SMC_g_inTr[b];
   x[0] = (s != 0 && (i == s || i == 0)) ? s : 0;
   x[1] = (SMC_g_mdlB[b] != 0) ? SMC_g_mdlB[b] : SMC_g_htfB[b];
   x[2] = SMC_g_amdB[b];
   x[3] = SMC_g_patB[b];
   x[4] = 0;
   if(b - 10 >= WH_g_start && b < ArraySize(WH_g_cvd))
   {
      double dv = WH_g_cvd[b] - WH_g_cvd[b - 10], vs = 0;
      for(int j = b - 9; j <= b; j++) vs += (double)WH_g_v[j];
      if(vs > 0) x[4] = (dv / vs > 0.1) ? 1 : (dv / vs < -0.1 ? -1 : 0);
   }
   x[5] = AI_DOL(b);
   double ws = 0;
   for(int k = ArraySize(WH_g_ev) - 1; k >= 0; k--)
   {
      int eb = WH_g_ev[k].bar;
      if(eb > b) continue;
      if(eb < b - 30) break;
      ws += WH_g_kW[WH_g_ev[k].kind] * MathExp(-(b - eb) / 15.0);
   }
   x[6] = (ws > 1.5) ? 1 : (ws < -1.5 ? -1 : 0);
   x[7] = SMC_g_pdz[b];
   x[8] = (b < ArraySize(WH_BufVW) && WH_BufVW[b] != EMPTY_VALUE && WH_BufVW[b] > 0) ? (SMC_g_c[b] > WH_BufVW[b] ? 1 : -1) : 0;
}

int AI_Label(int b)
{
   double a = SMC_g_atr[b] * InpAIATR, c = SMC_g_c[b];
   for(int j = b + 1; j <= b + InpAIHorizon && j < SMC_g_total - 1; j++)
   {
      bool up = (SMC_g_h[j] >= c + a), dn = (SMC_g_l[j] <= c - a);
      if(up && dn) return 0;
      if(up) return 1;
      if(dn) return -1;
   }
   return 0;
}

double AI_Prob(const double &w[], const double &X[], int row)
{
   double z = w[AI_NF];
   for(int f = 0; f < AI_NF; f++) z += w[f] * X[row * AI_NF + f];
   return 1.0 / (1.0 + MathExp(-z));
}

// logistic regression, batch gradient descent with a small L2 penalty
void AI_Train(const double &X[], const int &Y[], int n, double &w[])
{
   ArrayResize(w, AI_NF + 1);
   ArrayInitialize(w, 0.0);
   if(n <= 0) return;
   double g[];
   ArrayResize(g, AI_NF + 1);
   for(int it = 0; it < 300; it++)
   {
      ArrayInitialize(g, 0.0);
      for(int i = 0; i < n; i++)
      {
         double e = AI_Prob(w, X, i) - Y[i];
         for(int f = 0; f < AI_NF; f++) g[f] += e * X[i * AI_NF + f];
         g[AI_NF] += e;
      }
      for(int f = 0; f < AI_NF; f++) w[f] -= 0.5 * (g[f] / n + 0.01 * w[f]);
      w[AI_NF] -= 0.5 * g[AI_NF] / n;
   }
}

void AI_Run()
{
   g_aiOk = false;
   g_aiVote = HUB_NA;
   if(!InpAI) { g_aiMsg = "AI learning is off (inputs)"; return; }
   if(SMC_g_total < 300 || OF_g_total != SMC_g_total || WH_g_total != SMC_g_total ||
      ArraySize(SMC_g_inTr) < SMC_g_total || ArraySize(SMC_g_atr) < SMC_g_total ||
      ArraySize(WH_g_cvd) < WH_g_total || ArraySize(WH_g_v) < WH_g_total || ArraySize(OF_g_lvK) != ArraySize(OF_g_lvP))
   { g_aiMsg = "waiting for data"; return; }
   int last = SMC_g_total - 2;
   int from = MathMax(MathMax(SMC_g_start, OF_g_start), WH_g_start) + 30;
   int to   = last - InpAIHorizon;
   if(to - from < 150) { g_aiMsg = "not enough history (scroll back / more bars)"; return; }
   double X[];
   int Y[], B[];
   ArrayResize(X, (to - from + 1) * AI_NF);
   ArrayResize(Y, to - from + 1);
   ArrayResize(B, to - from + 1);
   double x[];
   ArrayResize(x, AI_NF);
   int hitS[], hitN[];
   ArrayResize(hitS, AI_NF); ArrayResize(hitN, AI_NF);
   ArrayInitialize(hitS, 0); ArrayInitialize(hitN, 0);
   int n = 0;
   for(int b = from; b <= to; b++)
   {
      int y = AI_Label(b);
      if(y == 0) continue;
      AI_Features(b, x);
      for(int f = 0; f < AI_NF; f++)
      {
         X[n * AI_NF + f] = x[f];
         if(x[f] != 0) { hitN[f]++; if((int)x[f] == y) hitS[f]++; }
      }
      Y[n] = (y == 1) ? 1 : 0;
      B[n] = b;
      n++;
   }
   if(n < 100) { g_aiMsg = "too few clear moves to learn from"; return; }
   // walk-forward test; the first InpAIHorizon bars after the training block are skipped
   // because their outcome window overlaps the training labels (no leakage)
   int ntr = (int)(n * 0.7);
   int embargo = B[ntr - 1] + InpAIHorizon;
   double w[];
   AI_Train(X, Y, ntr, w);
   int ok = 0, cnt = 0, ones = 0, nt = 0;
   for(int i = ntr; i < n; i++)
   {
      if(B[i] <= embargo) continue;
      nt++;
      ones += Y[i];
      double p = AI_Prob(w, X, i);
      if(MathAbs(p - 0.5) < InpAIMinEdge) continue;
      cnt++;
      if((p > 0.5 ? 1 : 0) == Y[i]) ok++;
   }
   g_aiTestN = cnt;
   g_aiAcc   = (cnt > 0) ? 100.0 * ok / cnt : 0;
   g_aiBase  = (nt > 0) ? 100.0 * MathMax(ones, nt - ones) / nt : 50;
   // final model on all history, then predict the last closed bar
   AI_Train(X, Y, n, g_aiW);
   g_aiTrainN = n;
   for(int f = 0; f < AI_NF; f++) { g_aiHitN[f] = hitN[f]; g_aiHit[f] = (hitN[f] > 0) ? 100.0 * hitS[f] / hitN[f] : 0; }
   AI_Features(last, x);
   double z = g_aiW[AI_NF];
   for(int f = 0; f < AI_NF; f++) z += g_aiW[f] * x[f];
   g_aiP = 1.0 / (1.0 + MathExp(-z));
   g_aiOk = true;
   g_aiVote = (g_aiP >= 0.5 + InpAIMinEdge) ? 1 : (g_aiP <= 0.5 - InpAIMinEdge ? -1 : 0);
   g_aiMsg = "ok";
}

// AI panel (right side) when the AI LEARN button is selected
void Hub_AIPanel()
{
   string pf = HUB_PFX + "ai_";
   if(g_hubSig || g_hubActive != HUB_NM)
   {
      if(ObjectFind(0, pf + "bg") >= 0) ObjectsDeleteAll(0, pf);
      g_aiRows = 0;
      return;
   }
   string k[]; string v[]; color c[];
   int n = 0;
   color txt = C'200,205,215', acc = clrGold;
   ArrayResize(k, 40); ArrayResize(v, 40); ArrayResize(c, 40);
   k[n] = "AI LEARNING  (logistic regression)"; v[n] = ""; c[n] = acc; n++;
   if(!g_aiOk) { k[n] = "Status"; v[n] = g_aiMsg; c[n] = clrSilver; n++; }
   else
   {
      k[n] = "Now: P(up)"; v[n] = StringFormat("%.0f%%  -> %s", 100 * g_aiP, g_aiVote > 0 ? "BUY " + g_hubUp : (g_aiVote < 0 ? "SELL " + g_hubDn : "no edge"));
      c[n] = g_aiVote > 0 ? C'38,166,154' : (g_aiVote < 0 ? C'239,83,80' : clrSilver); n++;
      k[n] = "Learned from"; v[n] = IntegerToString(g_aiTrainN) + " clear moves"; c[n] = txt; n++;
      k[n] = "Outcome"; v[n] = StringFormat("+/-%.1f ATR within %d bars", InpAIATR, InpAIHorizon); c[n] = txt; n++;
      k[n] = "Unseen-data test"; v[n] = StringFormat("%.1f%% right on %d calls", g_aiAcc, g_aiTestN); c[n] = g_aiAcc > g_aiBase + 2 ? C'38,166,154' : clrKhaki; n++;
      k[n] = "Coin-flip baseline"; v[n] = StringFormat("%.1f%%  (edge %+.1f%%)", g_aiBase, g_aiAcc - g_aiBase); c[n] = txt; n++;
      k[n] = "LEARNED WEIGHT / HIT-RATE"; v[n] = ""; c[n] = acc; n++;
      for(int f = 0; f < AI_NF; f++)
      {
         k[n] = " " + g_aiName[f];
         v[n] = StringFormat("w %+.2f   hit %.0f%% (n=%d)", g_aiW[f], g_aiHit[f], g_aiHitN[f]);
         c[n] = (g_aiHitN[f] < 30) ? clrDimGray : (g_aiHit[f] >= 55 ? C'38,166,154' : (g_aiHit[f] < 48 ? C'239,83,80' : txt));
         n++;
      }
      k[n] = "Note"; v[n] = "past accuracy is no guarantee"; c[n] = clrDimGray; n++;
   }
#ifdef HAS_AI2
   if(g_aiOk) n = AI2_Rows(k, v, c, n);       // k-NN Lorentzian + ensemble rows
#endif
   int W = 310, rh = 15, x = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - W - 10, y = 20;
   string bg = pf + "bg";
   if(ObjectFind(0, bg) < 0) ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, bg, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, bg, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE, W);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE, n * rh + 12);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, C'16,20,28');
   ObjectSetInteger(0, bg, OBJPROP_COLOR, C'70,80,100');
   for(int i = 0; i < n; i++)
   {
      string kn = pf + "k" + IntegerToString(i), vn = pf + "v" + IntegerToString(i);
      if(ObjectFind(0, kn) < 0) ObjectCreate(0, kn, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, kn, OBJPROP_XDISTANCE, x + 10);
      ObjectSetInteger(0, kn, OBJPROP_YDISTANCE, y + 6 + i * rh);
      ObjectSetString(0, kn, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(0, kn, OBJPROP_FONTSIZE, 8);
      ObjectSetString(0, kn, OBJPROP_TEXT, k[i] == "" ? " " : k[i]);
      ObjectSetInteger(0, kn, OBJPROP_COLOR, (v[i] == "") ? c[i] : C'140,150,170');
      ObjectSetInteger(0, kn, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, kn, OBJPROP_HIDDEN, true);
      if(v[i] == "") { ObjectDelete(0, vn); continue; }
      if(ObjectFind(0, vn) < 0) ObjectCreate(0, vn, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, vn, OBJPROP_XDISTANCE, x + 125);
      ObjectSetInteger(0, vn, OBJPROP_YDISTANCE, y + 6 + i * rh);
      ObjectSetString(0, vn, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(0, vn, OBJPROP_FONTSIZE, 8);
      ObjectSetString(0, vn, OBJPROP_TEXT, v[i]);
      ObjectSetInteger(0, vn, OBJPROP_COLOR, c[i]);
      ObjectSetInteger(0, vn, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, vn, OBJPROP_HIDDEN, true);
   }
   for(int i = n; i < g_aiRows; i++)
   {
      ObjectDelete(0, pf + "k" + IntegerToString(i));
      ObjectDelete(0, pf + "v" + IntegerToString(i));
   }
   g_aiRows = n;
}

//------------------------------------------------------------------
// drawing
//------------------------------------------------------------------
void Hub_Btn(string name, int x, int y, int w, int h, string txt, color bg, color fg, color border, int fs, string tip)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetString(0, name, OBJPROP_FONT, "Arial Bold");
      ObjectSetInteger(0, name, OBJPROP_ZORDER, 200);
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fs);
   ObjectSetString(0, name, OBJPROP_TEXT, txt);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR, fg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, border);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
}

void Hub_Draw()
{
   int x = InpHubX, y = InpHubY;
   string ot; color oc;
   switch(g_hubOverall)
   {
      case 2:  ot = "STRONG BUY "  + g_hubUp; oc = C'0,140,90';   break;
      case 1:  ot = "BUY "         + g_hubUp; oc = C'0,105,80';   break;
      case -1: ot = "SELL "        + g_hubDn; oc = C'165,50,50';  break;
      case -2: ot = "STRONG SELL " + g_hubDn; oc = C'200,30,30';  break;
      default: ot = "WAIT / NEUTRAL";         oc = C'85,85,95';   break;
   }
   string txt = StringFormat("OVERALL:  %s  grade %s  score %+.2f   buy %d | sell %d | %d methods", ot, g_hubGradeNow, g_hubScore, g_hubBuy, g_hubSell, g_hubN);
   string tip = "";
#ifdef HAS_SG
   txt = SG_ShortText();
   if(MathAbs(g_hubOverall) == 1) oc = SG_StateColor();
   if(g_hubVeto && MathAbs(g_hubOverall) != 1) { txt = "CAREFUL: " + g_hubVetoWhy + "   |   " + txt; oc = C'150,110,0'; }
   tip = StringFormat("Back-tested H1 rule (gold). Other methods, information only: buy %d, sell %d of %d.", g_hubBuy, g_hubSell, g_hubN);
#else
   if(g_hubVeto) { txt = "WAIT - " + g_hubVetoWhy; oc = C'150,110,0'; }
   tip = "Evidence-weighted vote of all methods. News blackout / risk stop force WAIT.";
#endif
   Hub_Btn(HUB_PFX + "overall", x, y, 560, 24, txt, oc, clrWhite, clrBlack, 9,
           tip);
   Hub_Btn(HUB_PFX + "sig", x + 566, y, 90, 24, "SIGNAL", g_hubSig ? C'0,110,85' : C'30,60,110', clrWhite, g_hubSig ? clrGold : clrBlack, 8,
           "Clean chart: only BUY / SELL arrows, entry, stop loss, target. Click a method below to look at its drawings.");
   Hub_Btn(HUB_PFX + "view", x + 660, y, 90, 24, g_hubSolo ? "VIEW: SOLO" : "VIEW: ALL", C'30,60,110', clrWhite, clrBlack, 8,
           "SOLO = only the selected method is drawn. ALL = every method's drawings together.");
   int cw = 72;
   for(int k = 0; k < HUB_NM; k++)
   {
      int v = g_hubVote[k];
      string sym = (v == HUB_NA) ? "n/a" : (v > 0 ? g_hubUp : (v < 0 ? g_hubDn : "-"));
      color bg = (v == HUB_NA) ? C'40,40,48' : (v > 0 ? C'0,105,85' : (v < 0 ? C'150,45,45' : C'70,70,80'));
      bool act = (!g_hubSig && k == g_hubActive);
      string t = (act ? "[ " : "") + g_hubName[k] + " " + sym + (act ? " ]" : "");
      Hub_Btn(HUB_PFX + "m" + IntegerToString(k), x + k * (cw + 2), y + 28, cw, 22, t, bg, clrWhite, act ? clrGold : C'20,20,25', 7,
              g_hubLearn[k] + "  EVIDENCE: " + g_hubGrade[k] + StringFormat(" (weight %.2g)", g_hubW[k]) + "  NOW: " + g_hubWhy[k]);
   }
   // AI LEARN button (not counted in the confluence; it learns from the others)
   {
      int v = g_aiVote;
      string sym = (v == HUB_NA) ? "..." : StringFormat("%.0f%%", 100 * g_aiP);
      color bg = (v == HUB_NA) ? C'40,40,48' : (v > 0 ? C'0,105,85' : (v < 0 ? C'150,45,45' : C'70,70,80'));
      bool act = (!g_hubSig && g_hubActive == HUB_NM);
      Hub_Btn(HUB_PFX + "m" + IntegerToString(HUB_NM), x + HUB_NM * (cw + 2), y + 28, cw + 10, 22, (act ? "[ AI " : "AI ") + sym + (act ? " ]" : ""), bg, clrWhite,
              act ? clrGold : C'20,20,25', 7,
              "AI LEARNING: learns from this chart's history which methods actually worked (logistic regression, tested on unseen bars). Click for details.");
   }
   Hub_AIPanel();
}

void Hub_Save()
{
   string p = HUB_PFX + IntegerToString(ChartID()) + "_";
   GlobalVariableSet(p + "act", g_hubActive);
   GlobalVariableSet(p + "solo", g_hubSolo ? 1.0 : 0.0);
   GlobalVariableSet(p + "sig", g_hubSig ? 1.0 : 0.0);
}

void Hub_Load()
{
   string p = HUB_PFX + IntegerToString(ChartID()) + "_";
   g_hubActive = GlobalVariableCheck(p + "act") ? (int)GlobalVariableGet(p + "act") : 0;
   if(g_hubActive < 0 || g_hubActive > HUB_NM) g_hubActive = 0;
   g_hubSig = GlobalVariableCheck(p + "sig") ? (GlobalVariableGet(p + "sig") > 0.5) : true;
   g_hubSolo = GlobalVariableCheck(p + "solo") ? (GlobalVariableGet(p + "solo") > 0.5) : InpHubSolo;
}

// redraw every engine after the selected method or the view changed
void Hub_RedrawEngines()
{
   // ICT model arrows only in the ICT view, so they are not mistaken for the main signal
   for(int q = 0; q < 2; q++) PlotIndexSetInteger(SMC_BUF0 + q, PLOT_DRAW_TYPE, Hub_Visible(1) ? DRAW_ARROW : DRAW_NONE);
   if(SMC_g_total > 10)
   {
      SMC_DrawAll();
      SMC_DrawButtons();
      SMC_DrawDashboard(SMC_g_c[SMC_g_total - 1]);
   }
   if(OF_g_total > 50)
   {
      OF_DrawMap();
      OF_DrawButtons();
      OF_DrawPanel(OF_g_c[OF_g_total - 1]);
   }
   if(WH_g_total > 50)
   {
      WH_DrawAll();
      WH_DrawButtons();
      WH_DrawPanel(WH_g_c[WH_g_total - 1]);
   }
   if(BK_g_total > 50)
   {
      BK_DrawAll();
      BK_DrawButtons();
      BK_DrawPanel(BK_g_c[BK_g_total - 1]);
   }
#ifdef HAS_NW
   if(NW_g_total > 2) { NW_DrawAll(); NW_DrawButtons(); NW_DrawPanel(NW_g_c[NW_g_total - 1]); }
#endif
#ifdef HAS_RK
   if(RK_g_total > 2) { RK_DrawAll(); RK_DrawButtons(); RK_DrawPanel(RK_g_c[RK_g_total - 1]); }
#endif
#ifdef HAS_PV
   if(PV_g_total > 2) { PV_DrawAll(); PV_DrawButtons(); PV_DrawPanel(PV_g_c[PV_g_total - 1]); }
#endif
#ifdef HAS_SG
   if(SG_g_total > 1) { SG_DrawTrades(); SG_DrawPanel(); }
#endif
}

void Hub_Click(string name)
{
   if(name == HUB_PFX + "sig") g_hubSig = !g_hubSig;
   else if(name == HUB_PFX + "view") { g_hubSolo = !g_hubSolo; g_hubSig = false; }
   else if(StringFind(name, HUB_PFX + "m") == 0)
   {
      int k = (int)StringToInteger(StringSubstr(name, StringLen(HUB_PFX) + 1));
      if(k >= 0 && k <= HUB_NM) { g_hubActive = k; g_hubSig = false; }      // HUB_NM = AI LEARN
   }
   Hub_Save();
   Hub_RedrawEngines();
   Hub_Draw();
   ChartRedraw();
}

//==================================================================
// STANDARD HANDLERS (call every engine)
//==================================================================
int OnInit()
{
   ObjectsDeleteAll(0, HUB_PFX);             // old buttons saved inside a template or profile
   g_hubUp = ShortToString(0x25B2);
   g_hubDn = ShortToString(0x25BC);
   for(int k = 0; k < HUB_NM; k++) { g_hubVote[k] = HUB_NA; g_hubWhy[k] = "loading"; }
   Hub_Load();
   int r = SMC_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
   r = OF_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
   r = WH_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
   r = BK_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
#ifdef HAS_NW
   r = NW_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
#endif
#ifdef HAS_RK
   r = RK_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
#endif
#ifdef HAS_PV
   r = PV_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
#endif
#ifdef HAS_SG
   r = SG_OnInit();
   if(r != INIT_SUCCEEDED) return(r);
#endif
   for(int q = 0; q < 2; q++) PlotIndexSetInteger(SMC_BUF0 + q, PLOT_DRAW_TYPE, Hub_Visible(1) ? DRAW_ARROW : DRAW_NONE);
   SetIndexBuffer(HUB_BUF, HubBuf, INDICATOR_DATA);
   PlotIndexSetDouble(HUB_BUF, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   IndicatorSetString(INDICATOR_SHORTNAME, "SmartMoney Suite");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   EventSetTimer(30);
   Hub_Draw();
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   SMC_OnDeinit(reason);
   OF_OnDeinit(reason);
   WH_OnDeinit(reason);
   BK_OnDeinit(reason);
#ifdef HAS_NW
   NW_OnDeinit(reason);
#endif
#ifdef HAS_RK
   RK_OnDeinit(reason);
#endif
#ifdef HAS_PV
   PV_OnDeinit(reason);
#endif
#ifdef HAS_SG
   SG_OnDeinit(reason);
#endif
   EventKillTimer();
   ObjectsDeleteAll(0, HUB_PFX);
   ChartRedraw();
}

void OnTimer()
{
   OF_OnTimer();
   WH_OnTimer();
   BK_OnTimer();
#ifdef HAS_NW
   NW_OnTimer();
#endif
#ifdef HAS_RK
   RK_OnTimer();
#endif
#ifdef HAS_PV
   PV_OnTimer();
#endif
#ifdef HAS_SG
   SG_OnTimer();
#endif
   Hub_Compute();
   Hub_Draw();
   ChartRedraw();
}

void OnBookEvent(const string &symbol)
{
   OF_OnBookEvent(symbol);
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_CLICK && StringFind(sparam, HUB_PFX) == 0)
   {
      Hub_Click(sparam);
      return;
   }
   SMC_OnChartEvent(id, lparam, dparam, sparam);
   OF_OnChartEvent(id, lparam, dparam, sparam);
   WH_OnChartEvent(id, lparam, dparam, sparam);
   BK_OnChartEvent(id, lparam, dparam, sparam);
#ifdef HAS_NW
   NW_OnChartEvent(id, lparam, dparam, sparam);
#endif
#ifdef HAS_RK
   RK_OnChartEvent(id, lparam, dparam, sparam);
#endif
#ifdef HAS_PV
   PV_OnChartEvent(id, lparam, dparam, sparam);
#endif
#ifdef HAS_SG
   SG_OnChartEvent(id, lparam, dparam, sparam);
#endif
   if(id == CHARTEVENT_CHART_CHANGE || id == CHARTEVENT_OBJECT_CLICK) Hub_Draw();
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
   SMC_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
   OF_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
   WH_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
   BK_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
#ifdef HAS_NW
   NW_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
#endif
#ifdef HAS_RK
   RK_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
#endif
#ifdef HAS_PV
   PV_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
#endif
#ifdef HAS_SG
   SG_OnCalculate(rates_total, prev_calculated, time, open, high, low, close, tick_volume, volume, spread);
#endif
   if(prev_calculated <= 0) ArrayInitialize(HubBuf, EMPTY_VALUE);
   else for(int i = prev_calculated; i < rates_total - 1; i++) HubBuf[i] = EMPTY_VALUE;   // new bars start empty
   Hub_Compute();
   if(time[rates_total - 1] != g_hubLastBar)
   {
#ifndef HAS_SG
      bool first = (g_hubLastBar == 0);
#endif
      g_hubLastBar = time[rates_total - 1];
      AI_Run();
#ifdef HAS_AI2
      AI2_Run();
#endif
#ifndef HAS_SG
      if(!first && InpHubAlerts && g_hubPrev != 99 && g_hubOverall != g_hubPrev && g_hubOverall != 0)
      {
         string s = (g_hubOverall == 2) ? "STRONG BUY" : (g_hubOverall == 1 ? "BUY" : (g_hubOverall == -1 ? "SELL" : "STRONG SELL"));
         Alert(_Symbol + " " + SMC_TFName((ENUM_TIMEFRAMES)_Period) + " SmartMoney Suite: OVERALL " + s +
               StringFormat("  (buy %d / sell %d of %d methods)", g_hubBuy, g_hubSell, g_hubN));
      }
#endif
      g_hubPrev = g_hubOverall;
   }
   HubBuf[rates_total - 1] = g_hubOverall;
   Hub_Draw();
   return(rates_total);
}



//==================================================================
// AI LEARNING 2  -  k-NN with Lorentzian distance + triple-barrier labels
//   Labels (Lopez de Prado triple barrier): from the close of bar b,
//   upper = close + k*ATR, lower = close - k*ATR (k = InpAIATR), time
//   barrier = InpAIHorizon bars. The first barrier touched gives UP / DOWN;
//   at the time barrier the sign of the return counts only if the move is
//   larger than 0.25 ATR, otherwise the bar is left out.
//   Model: k nearest neighbours by Lorentzian distance
//   sum log(1 + |xi - yi|) over the AI_NF method votes of AI_Features.
//   Neighbours only from bars whose outcome window ended before the query
//   bar (no look-ahead), every 4th candidate (chronological spacing).
//   Test: purged walk-forward over 5 chronological folds (fold f is tested
//   with neighbours from before the fold minus a gap of InpAIHorizon bars).
//   Ensemble with the logistic regression of AI LEARNING, each model
//   weighted by its edge over the majority-class baseline.
//   Call AI2_Run() once per new bar, right after AI_Run().
//==================================================================
input group "=== AI LEARNING 2 (k-NN, Lorentzian) ==="
input int    InpAI2K        = 8;      // k-NN: neighbours that vote (Lorentzian distance)

#define AI2_MAXLAB   1200     // newest labelled bars used
#define AI2_MAXSCAN  4800     // bars scanned at most to find them
#define AI2_MAXPOOL  600      // neighbour candidates per query
#define AI2_STEP     4        // chronological spacing of candidates
#define AI2_FOLDS    5        // walk-forward folds

bool   g_ai2Ok       = false;    // k-NN result valid
double g_ai2P        = 0.5;      // k-NN P(up) for the last closed bar
double g_ai2Acc      = 0;        // walk-forward accuracy (%) on calls (|P-0.5| >= InpAIMinEdge)
double g_ai2Base     = 0;        // majority-class baseline (%) on the same test folds
double g_ai2Ens      = 0.5;      // ensemble P(up) = w1 * g_aiP + w2 * g_ai2P
double g_ai2W1       = 0;        // ensemble weight of the logistic regression
double g_ai2W2       = 0;        // ensemble weight of the k-NN
int    g_ai2Calls    = 0;        // walk-forward calls
int    g_ai2Tested   = 0;        // walk-forward test bars
int    g_ai2N        = 0;        // labelled bars used
int    g_ai2NbUp     = 0;        // neighbours labelled UP (last bar)
int    g_ai2NbN      = 0;        // neighbours found (last bar)
int    g_ai2KVote    = HUB_NA;   // k-NN vote alone (+1 / -1 / 0, HUB_NA = no data)
int    g_ai2Vote     = HUB_NA;   // ensemble vote  (+1 / -1 / 0, HUB_NA = no data)
string g_ai2Msg      = "learning...";
int    g_ai2KeyTotal = -1;
int    g_ai2KeyFrom  = -1;
double g_ai2KeyC     = 0;

// one Lorentzian term log(1 + |d|); votes differ by 0, 1 or 2
double AI2_LTerm(double d)
{
   if(d < 0) d = -d;
   if(d < 1e-9) return 0.0;
   if(MathAbs(d - 1.0) < 1e-9) return 0.69314718055994531;
   if(MathAbs(d - 2.0) < 1e-9) return 1.09861228866810969;
   return MathLog(1.0 + d);
}

// triple-barrier label of bar b: +1 / -1, 0 = left out; needs b + H <= last
int AI2_Label(int b, int H, int last)
{
   int end = b + H;
   if(b < 0 || end > last) return 0;
   double atr = SMC_g_atr[b], c0 = SMC_g_c[b];
   if(!MathIsValidNumber(atr) || !MathIsValidNumber(c0) || atr <= 0) return 0;
   double kk = (InpAIATR > 0) ? InpAIATR : 1.0;
   double upB = c0 + kk * atr, dnB = c0 - kk * atr;
   for(int j = b + 1; j <= end; j++)
   {
      bool hu = (SMC_g_h[j] >= upB), hd = (SMC_g_l[j] <= dnB);
      if(hu && hd) return 0;            // both barriers inside one bar: order unknown
      if(hu) return 1;
      if(hd) return -1;
   }
   double r = SMC_g_c[end] - c0;
   if(MathAbs(r) > 0.25 * atr) return (r > 0) ? 1 : -1;
   return 0;
}

// k nearest neighbours (Lorentzian) of query Q[] among samples 0..poolEnd,
// newest first, every AI2_STEP-th, at most AI2_MAXPOOL candidates.
// bd[] / by[] are work arrays of at least K elements. P(up) with +1 smoothing.
double AI2_Knn(const double &F[], const int &Y[], const double &Q[], int poolEnd, int K,
               double &bd[], int &by[], int &nUp, int &nFound)
{
   nUp = 0;
   nFound = 0;
   int cand = 0;
   for(int j = poolEnd; j >= 0 && cand < AI2_MAXPOOL; j -= AI2_STEP)
   {
      cand++;
      int o = j * AI_NF;
      double d = 0;
      for(int f = 0; f < AI_NF; f++) d += AI2_LTerm(F[o + f] - Q[f]);
      int p = -1;
      if(nFound < K) { p = nFound; nFound++; }
      else if(d < bd[K - 1]) p = K - 1;
      if(p < 0) continue;
      // sorted insert (ascending distance); ties keep the newer neighbour first
      while(p > 0 && bd[p - 1] > d) { bd[p] = bd[p - 1]; by[p] = by[p - 1]; p--; }
      bd[p] = d;
      by[p] = Y[j];
   }
   for(int m = 0; m < nFound; m++) if(by[m] > 0) nUp++;
   return (nUp + 1.0) / (nFound + 2.0);
}

bool AI2_DataReady()
{
   int t = SMC_g_total;
   if(t < 300 || OF_g_total != t || WH_g_total != t) return false;
   if(ArraySize(SMC_g_c) < t || ArraySize(SMC_g_h) < t || ArraySize(SMC_g_l) < t || ArraySize(SMC_g_atr) < t) return false;
   if(ArraySize(SMC_g_inTr) < t || ArraySize(SMC_g_mdlB) < t || ArraySize(SMC_g_htfB) < t ||
      ArraySize(SMC_g_amdB) < t || ArraySize(SMC_g_patB) < t || ArraySize(SMC_g_pdz) < t) return false;
   if(ArraySize(WH_g_cvd) < t || ArraySize(WH_g_v) < t) return false;
   int nl = ArraySize(OF_g_lvP);
   if(ArraySize(OF_g_lvK) != nl || ArraySize(OF_g_lvE) < nl || ArraySize(OF_g_lvSide) < nl || ArraySize(OF_g_lvW) < nl) return false;
   return true;
}

// ensemble of the logistic regression (hub) and the k-NN
void AI2_Ensemble()
{
   bool lr = g_aiOk, kn = g_ai2Ok;
   if(!lr && !kn) { g_ai2W1 = 0; g_ai2W2 = 0; g_ai2Ens = 0.5; g_ai2Vote = HUB_NA; return; }
   if(lr && !kn)      { g_ai2W1 = 1; g_ai2W2 = 0; }
   else if(!lr && kn) { g_ai2W1 = 0; g_ai2W2 = 1; }
   else if(g_aiTestN > 0)
   {
      double e1 = MathMax(0.01, g_aiAcc - g_aiBase), e2 = MathMax(0.01, g_ai2Acc - g_ai2Base);
      g_ai2W1 = e1 / (e1 + e2);
      g_ai2W2 = e2 / (e1 + e2);
   }
   else { g_ai2W1 = 0.5; g_ai2W2 = 0.5; }
   g_ai2Ens = g_ai2W1 * g_aiP + g_ai2W2 * g_ai2P;
   g_ai2Vote = (g_ai2Ens >= 0.5 + InpAIMinEdge) ? 1 : (g_ai2Ens <= 0.5 - InpAIMinEdge ? -1 : 0);
}

void AI2_Fail(string why)
{
   g_ai2Ok = false;
   g_ai2Msg = why;
   g_ai2KVote = HUB_NA;
   g_ai2KeyTotal = -1;
   AI2_Ensemble();
}

void AI2_Run()
{
   if(!InpAI) { AI2_Fail("AI learning is off (inputs)"); return; }
   if(!AI2_DataReady()) { AI2_Fail("waiting for data"); return; }
   int H = MathMax(1, InpAIHorizon);
   int K = MathMax(1, InpAI2K);
   int last = SMC_g_total - 2;
   int from = MathMax(MathMax(SMC_g_start, OF_g_start), WH_g_start) + 30;
   int to   = last - H;
   if(to - from < 200) { AI2_Fail("not enough history (scroll back / more bars)"); return; }
   // once per closed bar: reuse the k-NN result, refresh only the ensemble
   if(SMC_g_total == g_ai2KeyTotal && from == g_ai2KeyFrom && SMC_g_c[last] == g_ai2KeyC) { AI2_Ensemble(); return; }
   g_ai2KeyTotal = SMC_g_total;
   g_ai2KeyFrom  = from;
   g_ai2KeyC     = SMC_g_c[last];
   g_ai2Ok = false;
   g_ai2KVote = HUB_NA;

   // 1. newest labelled bars (triple barrier), collected newest -> oldest
   int tmpB[], tmpY[];
   ArrayResize(tmpB, AI2_MAXLAB);
   ArrayResize(tmpY, AI2_MAXLAB);
   int n = 0;
   int stopB = MathMax(from, to - AI2_MAXSCAN + 1);
   for(int b = to; b >= stopB && n < AI2_MAXLAB; b--)
   {
      int y = AI2_Label(b, H, last);
      if(y == 0) continue;
      tmpB[n] = b;
      tmpY[n] = y;
      n++;
   }
   if(n < 200) { g_ai2Msg = "too few clear moves to learn from"; AI2_Ensemble(); return; }

   // chronological order + the votes known at each bar
   int B[], Y[];
   double F[], x[], q[];
   ArrayResize(B, n);
   ArrayResize(Y, n);
   ArrayResize(F, n * AI_NF);
   ArrayResize(x, AI_NF);
   ArrayResize(q, AI_NF);
   for(int i = 0; i < n; i++)
   {
      int s = n - 1 - i;
      B[i] = tmpB[s];
      Y[i] = tmpY[s];
      ArrayInitialize(x, 0.0);
      AI_Features(B[i], x);
      for(int f = 0; f < AI_NF; f++) F[i * AI_NF + f] = x[f];
   }
   double bd[];
   int by[];
   ArrayResize(bd, K);
   ArrayResize(by, K);
   int nUp = 0, nFound = 0;

   // 2. purged walk-forward (fold 0 only trains)
   int calls = 0, hits = 0, tested = 0, baseHits = 0;
   for(int fo = 1; fo < AI2_FOLDS; fo++)
   {
      int s0 = fo * n / AI2_FOLDS, e0 = (fo + 1) * n / AI2_FOLDS;
      if(e0 > n) e0 = n;
      if(e0 <= s0) continue;
      int cut = B[s0] - H;                 // neighbours need B[j] + H < B[s0]
      int pe = s0 - 1;
      while(pe >= 0 && B[pe] >= cut) pe--;
      if(pe + 1 < K * AI2_STEP) continue;  // pool too small
      int ups = 0, cnt = 0;
      for(int i = s0; i < e0; i++)
      {
         cnt++;
         if(Y[i] > 0) ups++;
         for(int f = 0; f < AI_NF; f++) q[f] = F[i * AI_NF + f];
         double p = AI2_Knn(F, Y, q, pe, K, bd, by, nUp, nFound);
         if(MathAbs(p - 0.5) < InpAIMinEdge) continue;
         calls++;
         if((p > 0.5 ? 1 : -1) == Y[i]) hits++;
      }
      tested += cnt;
      baseHits += (ups > cnt - ups) ? ups : (cnt - ups);
   }
   g_ai2Calls  = calls;
   g_ai2Tested = tested;
   g_ai2Acc    = (calls > 0) ? 100.0 * hits / calls : 0;
   g_ai2Base   = (tested > 0) ? 100.0 * baseHits / tested : 50;
   g_ai2N      = n;

   // 3. now: query = last closed bar; neighbours = labelled bars whose window ended before it
   int pn = n - 1;
   while(pn >= 0 && B[pn] + H >= last) pn--;
   if(pn + 1 < K) { g_ai2Msg = "too few neighbours"; AI2_Ensemble(); return; }
   ArrayInitialize(x, 0.0);
   AI_Features(last, x);
   g_ai2P = AI2_Knn(F, Y, x, pn, K, bd, by, nUp, nFound);
   g_ai2NbUp = nUp;
   g_ai2NbN  = nFound;
   g_ai2KVote = (g_ai2P >= 0.5 + InpAIMinEdge) ? 1 : (g_ai2P <= 0.5 - InpAIMinEdge ? -1 : 0);
   g_ai2Ok  = true;
   g_ai2Msg = "ok";
   AI2_Ensemble();
}

// rows for the hub's AI panel (same arrays as Hub_AIPanel); returns the new row count
int AI2_Rows(string &k[], string &v[], color &c[], int n)
{
   if(ArraySize(k) < n + 12 || ArraySize(v) < n + 12 || ArraySize(c) < n + 12)
   {
      ArrayResize(k, n + 12);
      ArrayResize(v, n + 12);
      ArrayResize(c, n + 12);
   }
   color txt = C'200,205,215', gr = C'38,166,154', rd = C'239,83,80';
   k[n] = "AI 2  (k-NN, Lorentzian distance)"; v[n] = ""; c[n] = clrGold; n++;
   if(!g_ai2Ok) { k[n] = "Status"; v[n] = g_ai2Msg; c[n] = clrSilver; n++; }
   else
   {
      k[n] = "k-NN: P(up)";
      v[n] = StringFormat("%.0f%%  (%d of %d neighbours up)", 100 * g_ai2P, g_ai2NbUp, g_ai2NbN);
      c[n] = (g_ai2KVote > 0) ? gr : (g_ai2KVote < 0 ? rd : clrSilver); n++;
      k[n] = "Labels"; v[n] = StringFormat("triple barrier +/-%.1f ATR, %d bars", InpAIATR, InpAIHorizon); c[n] = txt; n++;
      k[n] = "Walk-forward test"; v[n] = StringFormat("%.1f%% right on %d calls", g_ai2Acc, g_ai2Calls);
      c[n] = (g_ai2Acc > g_ai2Base + 2) ? gr : clrKhaki; n++;
      k[n] = "Majority baseline"; v[n] = StringFormat("%.1f%%  (edge %+.1f%%)", g_ai2Base, g_ai2Acc - g_ai2Base); c[n] = txt; n++;
   }
   if(g_ai2Vote != HUB_NA)
   {
      k[n] = "ENSEMBLE P(up)";
      v[n] = StringFormat("%.0f%%  (LR w %.0f%% / kNN w %.0f%%)", 100 * g_ai2Ens, 100 * g_ai2W1, 100 * g_ai2W2);
      c[n] = (g_ai2Vote > 0) ? gr : (g_ai2Vote < 0 ? rd : clrSilver); n++;
   }
   return n;
}

// short text for the hub's info line ("" when not ready)
string AI2_Text()
{
   if(!g_ai2Ok) return "";
   return StringFormat("  kNN: %.0f%% up  ens: %.0f%%", 100 * g_ai2P, 100 * g_ai2Ens);
}

// accessor for code placed before this file (globals must be declared before use)
void AI2_Get(bool &ok, double &pKnn, double &pEns, double &acc, double &bas, int &calls, int &nLab, int &vote, string &msg)
{
   ok = g_ai2Ok; pKnn = g_ai2P; pEns = g_ai2Ens; acc = g_ai2Acc; bas = g_ai2Base;
   calls = g_ai2Calls; nLab = g_ai2N; vote = g_ai2Vote; msg = g_ai2Msg;
}

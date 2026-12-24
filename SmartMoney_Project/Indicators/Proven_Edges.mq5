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
#property copyright   "vzclad"
#property version     "1.00"
#property description "Peer-reviewed edges only: time-series momentum, 200-day trend filter, Donchian breakout, carry, volatility regime"
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_label1  "PROVEN vote"
#property indicator_type1   DRAW_NONE

//==================================================================
// INPUTS
//==================================================================
input group "=== Trend ==="
input int    InpSMASlow       = 200;    // Slow moving average (days)
input int    InpSMAFast       = 50;     // Fast moving average (days)
input int    InpDonchFast     = 20;     // Donchian fast channel / Turtle exit (days)
input int    InpDonchSlow     = 55;     // Donchian slow channel / Turtle entry (days)
input int    InpVolDays       = 60;     // Daily volatility window for TSMOM scaling (days)

input group "=== Volatility regime ==="
input int    InpATRFast       = 20;     // ATR short (days)
input int    InpATRSlow       = 252;    // ATR long + percentile window (days)
input double InpHighVolPct    = 80.0;   // Percentile at / above which volatility is HIGH

input group "=== Panel ==="
input int    InpBtnX          = 10;     // Buttons X (left layout)
input int    InpBtnY          = 20;     // Buttons Y (left layout)
input int    InpFontSize      = 8;      // Panel font size
input bool   InpPanelRight    = true;   // Panel on the right side of the chart
input int    InpPanelY        = 20;     // Panel Y (right side)
input int    InpPanelW        = 340;    // Panel + buttons width (right side)
input int    InpBtnCols       = 3;      // Button columns above the panel

input group "=== Colors ==="
input color  InpBullColor     = C'38,166,154';
input color  InpBearColor     = C'239,83,80';
input color  InpSMAColor      = clrDodgerBlue;
input color  InpDonchColor    = clrDarkOrange;

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define PFX     "PROVEN_"
#define NB      6
#define NH      4
#define T_TSM   0
#define T_SMA   1
#define T_DON   2
#define T_CARRY 3
#define T_VOL   4
#define T_PANEL 5

string g_btnTxt[NB] = {"TSMOM","SMA200 / 50-200","DONCHIAN 20/55","CARRY","VOL REGIME","PANEL"};
string g_btnTip[NB] = {
 "Time-series momentum (Moskowitz, Ooi & Pedersen 2012, Journal of Financial Economics): sign of the 1, 3, 6 and 12-month return, each horizon votes; plus the volatility-scaled signal.",
 "200-day moving average trend filter (Faber 2007) and 50/200-day regime; a century of trend-following evidence (Hurst, Ooi & Pedersen 2017). Draws the D1 SMA200 / SMA50.",
 "Donchian / Turtle breakout: 20 and 55-day high / low channels (Szakmary, Shen & Sharma 2010: channel rules profitable in commodity futures). Draws the D1 channels.",
 "Carry (Menkhoff, Sarno, Schmeling & Schrimpf 2012; Lustig & Verdelhan 2007; Koijen et al. 2018): the side with the higher swap earns the interest differential. Votes only when one side is positive.",
 "Volatility regime (Moreira & Muir 2017, volatility-managed portfolios): ATR20 vs ATR252 and its percentile. High volatility = reduce size; scales the confidence.",
 "Show / hide the PROVEN panel."};
bool   g_on[NB];

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }
bool Hub_Visible(int m) { return true; }
#endif

bool On(int t)       { return g_on[t] && (t == T_PANEL || Hub_Visible(11)); }
bool BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 11; }

double   g_buf[];
double   g_c[];
datetime g_t[];
int      g_total = 0;
datetime g_lastBar = 0;
datetime g_lastTry = 0;
int      g_obj = 0, g_prevRows = 0;

// D1 readings
bool     g_dOk = false;
int      g_dBars = 0;
double   g_px = 0;
// 1. time-series momentum
int      g_tsH[NH] = {21, 63, 126, 252};
double   g_tsRet[NH];
double   g_tsVS[NH];
int      g_tsSgn[NH];
bool     g_tsOk[NH];
double   g_tsScore = 0, g_tsVSAvg = 0, g_dStd = 0;
int      g_tsmom = 0, g_tsUp = 0, g_tsN = 0;
// 2. 200-day filter
double   g_sma200 = 0, g_sma50 = 0;
int      g_smaSig = 0, g_regime = 0;
// 3. Donchian / Turtle
double   g_d20H = 0, g_d20L = 0, g_d55H = 0, g_d55L = 0, g_pos20 = 0, g_pos55 = 0;
int      g_don20 = 0, g_don55 = 0, g_turtle = 0;
datetime g_turtleT = 0;
// 4. carry
double   g_swL = 0, g_swS = 0;
int      g_carrySide = 0, g_carry = 0;
string   g_swMode = "";
// 5. volatility regime
double   g_atrF = 0, g_atrS = 0, g_atrRatio = 0, g_volPct = 0, g_sizeMult = 1.0, g_volFactor = 1.0;
int      g_volDays = 0;
bool     g_volOk = false, g_highVol = false;
// 6. weak evidence (info only)
double   g_hi52 = 0, g_ret5 = 0;
// vote
int      g_vote = 0, g_net = 0, g_comp = 0;
double   g_conf = 0;
string   g_voteWhy = "";

string g_dk[]; string g_dv[]; color g_dc[]; int g_dt[]; int g_dn = 0;
string g_arUp = "", g_arDn = "";

//==================================================================
// HELPERS
//==================================================================
int    IMax(int a, int b) { return a > b ? a : b; }
int    IMin(int a, int b) { return a < b ? a : b; }
int    Sgn(double x)      { return x > 0 ? 1 : (x < 0 ? -1 : 0); }
double ClampD(double x, double lo, double hi) { return x < lo ? lo : (x > hi ? hi : x); }
string Px(double p)       { return DoubleToString(p, _Digits); }
datetime FT(int bars)     { return g_t[g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string NewName()          { g_obj++; return PFX + "o" + IntegerToString(g_obj); }
string Arrow(int d)       { return d > 0 ? g_arUp : (d < 0 ? g_arDn : "-"); }
string DirStr(int d)      { return d > 0 ? "BULLISH " + g_arUp : (d < 0 ? "BEARISH " + g_arDn : "NEUTRAL"); }
string DirShort(int d)    { return d > 0 ? "UP " + g_arUp : (d < 0 ? "DOWN " + g_arDn : "FLAT"); }
color  DirClr(int d)      { return d > 0 ? InpBullColor : (d < 0 ? InpBearColor : clrSilver); }
color  GradeClr(string g) { return g == "STRONG" ? clrMediumSeaGreen : (g == "MODERATE" ? clrGoldenrod : clrGray); }
string SgnStr(int v)      { return v > 0 ? "+" + IntegerToString(v) : IntegerToString(v); }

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

//==================================================================
// COMPUTE (all on D1 data, whatever the chart timeframe)
//==================================================================
double EMA(const double &a[], int from, int to, int len)
{
   double k = 2.0 / (len + 1), e = a[from];
   for(int i = from + 1; i <= to; i++) e = a[i] * k + e * (1 - k);
   return e;
}

// mean of a[to-len+1 .. to]
double AvgTo(const double &a[], int to, int len)
{
   if(len <= 0 || to - len + 1 < 0) return 0.0;
   double s = 0;
   for(int i = to - len + 1; i <= to; i++) s += a[i];
   return s / len;
}

// mean close of d[to-len+1 .. to]
double AvgClose(const MqlRates &d[], int to, int len)
{
   if(len <= 0 || to - len + 1 < 0) return 0.0;
   double s = 0;
   for(int i = to - len + 1; i <= to; i++) s += d[i].close;
   return s / len;
}

// high / low of the 'len' completed days before the current D1 bar
void ChannelHL(const MqlRates &d[], int n, int len, double &hi, double &lo)
{
   hi = 0; lo = 0;
   if(len < 1 || n - 1 - len < 0) return;
   hi = -DBL_MAX; lo = DBL_MAX;
   for(int i = n - 1 - len; i < n - 1; i++) { hi = MathMax(hi, d[i].high); lo = MathMin(lo, d[i].low); }
}

// Turtle system 2: long on a close above the slow-channel high, exit on a close below the fast-channel low (mirror for short)
int TurtleState(const MqlRates &d[], int n, datetime &since)
{
   int st = 0;
   since = 0;
   int slow = IMax(2, InpDonchSlow), fast = IMax(2, InpDonchFast);
   for(int i = slow; i < n; i++)
   {
      double hS = -DBL_MAX, lS = DBL_MAX, hF = -DBL_MAX, lF = DBL_MAX;
      for(int k = i - slow; k < i; k++) { hS = MathMax(hS, d[k].high); lS = MathMin(lS, d[k].low); }
      for(int k = IMax(0, i - fast); k < i; k++) { hF = MathMax(hF, d[k].high); lF = MathMin(lF, d[k].low); }
      double c = d[i].close;
      if(st != 1 && c > hS)       { st = 1;  since = d[i].time; }
      else if(st != -1 && c < lS) { st = -1; since = d[i].time; }
      else if(st == 1 && c < lF)  { st = 0;  since = d[i].time; }
      else if(st == -1 && c > hF) { st = 0;  since = d[i].time; }
   }
   return st;
}

void ComputeDaily()
{
   g_dOk = false;
   MqlRates d[];
   int need = IMax(520, InpATRSlow + InpATRFast + 60);
   need = IMax(need, InpSMASlow + 60);
   int n = CopyRates(_Symbol, PERIOD_D1, 0, need, d);
   g_dBars = n;
   if(n < 60) return;
   int last = n - 2;                       // last completed day
   g_px = d[n - 1].close;

   // daily volatility of returns (completed days) for the volatility-scaled signal
   int vd = IMin(IMax(10, InpVolDays), last);
   double s = 0, s2 = 0;
   int cnt = 0;
   for(int i = last - vd + 1; i <= last; i++)
   {
      if(i < 1) continue;
      if(d[i - 1].close <= 0) continue;
      double r = d[i].close / d[i - 1].close - 1.0;
      s += r; s2 += r * r; cnt++;
   }
   g_dStd = 0;
   if(cnt > 2)
   {
      double m = s / cnt;
      double var = (s2 - cnt * m * m) / (cnt - 1);
      g_dStd = (var > 0) ? MathSqrt(var) : 0.0;
   }

   // 1. time-series momentum: each horizon votes sign(return)
   int sum = 0;
   double vsum = 0;
   g_tsN = 0; g_tsUp = 0;
   for(int k = 0; k < NH; k++)
   {
      int h = g_tsH[k];
      g_tsOk[k] = false; g_tsRet[k] = 0; g_tsVS[k] = 0; g_tsSgn[k] = 0;
      if(n - 1 - h < 0) continue;
      if(d[n - 1 - h].close <= 0) continue;
      g_tsOk[k]  = true;
      g_tsRet[k] = g_px / d[n - 1 - h].close - 1.0;
      g_tsSgn[k] = Sgn(g_tsRet[k]);
      g_tsVS[k]  = (g_dStd > 0) ? g_tsRet[k] / (g_dStd * MathSqrt((double)h)) : 0.0;
      sum += g_tsSgn[k]; vsum += g_tsVS[k]; g_tsN++;
      if(g_tsSgn[k] > 0) g_tsUp++;
   }
   g_tsScore = (g_tsN > 0) ? (double)sum / g_tsN : 0.0;
   g_tsVSAvg = (g_tsN > 0) ? vsum / g_tsN : 0.0;
   g_tsmom   = Sgn(g_tsScore);

   // 2. 200-day trend filter + 50/200 regime
   g_sma200 = (n >= InpSMASlow) ? AvgClose(d, n - 1, InpSMASlow) : 0.0;
   g_sma50  = (n >= InpSMAFast) ? AvgClose(d, n - 1, InpSMAFast) : 0.0;
   g_smaSig = 0; g_regime = 0;
   if(g_sma200 > 0) g_smaSig = (g_px > g_sma200) ? 1 : -1;
   if(g_sma200 > 0 && g_sma50 > 0) g_regime = (g_sma50 > g_sma200) ? 1 : -1;

   // 3. Donchian channels (previous completed days) + Turtle 55/20 state
   ChannelHL(d, n, InpDonchFast, g_d20H, g_d20L);
   ChannelHL(d, n, InpDonchSlow, g_d55H, g_d55L);
   g_don20 = 0; g_don55 = 0; g_pos20 = 50; g_pos55 = 50;
   if(g_d20H > 0)
   {
      g_don20 = (g_px > g_d20H) ? 1 : (g_px < g_d20L ? -1 : 0);
      if(g_d20H > g_d20L) g_pos20 = 100.0 * (g_px - g_d20L) / (g_d20H - g_d20L);
   }
   if(g_d55H > 0)
   {
      g_don55 = (g_px > g_d55H) ? 1 : (g_px < g_d55L ? -1 : 0);
      if(g_d55H > g_d55L) g_pos55 = 100.0 * (g_px - g_d55L) / (g_d55H - g_d55L);
   }
   g_turtle = TurtleState(d, n, g_turtleT);

   // 5. volatility regime: ATR(fast) vs ATR(slow) of completed days + percentile of ATR(fast)
   double tr[];
   ArrayResize(tr, n);
   tr[0] = d[0].high - d[0].low;
   for(int i = 1; i < n; i++) tr[i] = MathMax(d[i].high, d[i - 1].close) - MathMin(d[i].low, d[i - 1].close);
   int fa = IMax(2, InpATRFast);
   int sl = IMin(IMax(fa + 1, InpATRSlow), last);
   g_atrF = 0; g_atrS = 0; g_atrRatio = 0; g_volPct = 0; g_volDays = 0;
   g_highVol = false; g_sizeMult = 1.0; g_volFactor = 1.0;
   g_volOk = (last - fa + 1 >= 1 && sl > fa);
   if(g_volOk)
   {
      g_atrF = AvgTo(tr, last, fa);
      g_atrS = AvgTo(tr, last, sl);
      g_atrRatio = (g_atrS > 0) ? g_atrF / g_atrS : 0.0;
      int below = 0, tot = 0;
      for(int j = last - sl + 1; j <= last; j++)
      {
         if(j - fa + 1 < 1) continue;
         tot++;
         if(AvgTo(tr, j, fa) <= g_atrF) below++;
      }
      g_volDays = tot;
      g_volPct  = (tot > 0) ? 100.0 * below / tot : 0.0;
      g_highVol = (g_volPct >= InpHighVolPct);
      // volatility-managed weight ~ 1 / variance, relative to the long-run level
      g_sizeMult  = (g_atrF > 0) ? ClampD(MathPow(g_atrS / g_atrF, 2.0), 0.25, 2.0) : 1.0;
      g_volFactor = ClampD(g_sizeMult, 0.25, 1.0);
   }

   // 6. weak evidence (info only): 52-week-high proximity, 5-day reversal
   g_hi52 = 0;
   for(int i = IMax(0, n - 252); i < n; i++) g_hi52 = MathMax(g_hi52, d[i].high);
   g_ret5 = 0;
   if(d[n - 6].close > 0) g_ret5 = g_px / d[n - 6].close - 1.0;
   g_dOk = true;
}

// 4. carry: the side with the higher swap is the carry side; it votes only when that swap is positive
void ComputeCarry()
{
   g_swL = SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG);
   g_swS = SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT);
   ENUM_SYMBOL_SWAP_MODE m = (ENUM_SYMBOL_SWAP_MODE)SymbolInfoInteger(_Symbol, SYMBOL_SWAP_MODE);
   g_swMode = EnumToString(m);
   StringReplace(g_swMode, "SYMBOL_SWAP_MODE_", "");
   StringToLower(g_swMode);
   g_carrySide = 0; g_carry = 0;
   if(m == SYMBOL_SWAP_MODE_DISABLED) return;
   if(g_swL > g_swS) g_carrySide = 1;
   if(g_swS > g_swL) g_carrySide = -1;
   if(g_carrySide > 0 && g_swL > 0) g_carry = 1;
   if(g_carrySide < 0 && g_swS > 0) g_carry = -1;
}

void ComputeVote()
{
   g_net = 0; g_comp = 0; g_conf = 0;
   g_voteWhy = "";
   if(!g_dOk) { g_vote = 0; g_voteWhy = "loading D1 history"; return; }
   g_net += g_tsmom; g_comp++;
   g_voteWhy += "TSMOM " + SgnStr(g_tsmom) + " (" + IntegerToString(g_tsUp) + "/" + IntegerToString(g_tsN) + " up); ";
   if(g_sma200 > 0)
   {
      g_net += g_smaSig; g_comp++;
      g_voteWhy += "SMA" + IntegerToString(InpSMASlow) + " " + SgnStr(g_smaSig) + "; ";
   }
   g_net += g_turtle; g_comp++;
   g_voteWhy += "Donchian" + IntegerToString(InpDonchSlow) + " " + SgnStr(g_turtle) + "; ";
   if(g_carry != 0)
   {
      g_net += g_carry; g_comp++;
      g_voteWhy += "carry " + SgnStr(g_carry) + "; ";
   }
   else g_voteWhy += "carry n/a; ";
   g_vote = (g_net >= 2) ? 1 : (g_net <= -2 ? -1 : 0);
   double agree = (g_comp > 0) ? MathAbs((double)g_net) / g_comp : 0.0;
   g_conf = 100.0 * agree * g_volFactor;
   g_voteWhy += "net " + SgnStr(g_net) + "/" + IntegerToString(g_comp);
   if(g_highVol) g_voteWhy += "; HIGH VOLATILITY - reduce size";
}

void Compute()
{
   ComputeDaily();
   ComputeCarry();
   ComputeVote();
   if(g_total > 0 && ArraySize(g_buf) >= g_total)
   {
      ArrayInitialize(g_buf, EMPTY_VALUE);
      g_buf[g_total - 1] = (double)g_vote;
   }
}

//==================================================================
// DRAWING (D1 levels as horizontal lines on any timeframe)
//==================================================================
void DrawAll()
{
   ObjectsDeleteAll(0, PFX + "o");
   g_obj = 0;
   if(g_total >= 50 && g_dOk)
   {
      datetime t1 = g_t[IMax(0, g_total - 60)], t2 = FT(8);
      if(On(T_SMA))
      {
         if(g_sma200 > 0)
         {
            HL(t1, t2, g_sma200, InpSMAColor, STYLE_SOLID, 2);
            Txt(t2, g_sma200, "D1 SMA" + IntegerToString(InpSMASlow) + " " + Px(g_sma200), InpSMAColor, 7, ANCHOR_RIGHT_LOWER);
         }
         if(g_sma50 > 0)
         {
            HL(t1, t2, g_sma50, InpSMAColor, STYLE_DASH, 1);
            Txt(t2, g_sma50, "D1 SMA" + IntegerToString(InpSMAFast) + " " + Px(g_sma50), InpSMAColor, 7, ANCHOR_RIGHT_UPPER);
         }
      }
      if(On(T_DON))
      {
         if(g_d55H > 0)
         {
            HL(t1, t2, g_d55H, InpDonchColor, STYLE_DASH, 2);
            HL(t1, t2, g_d55L, InpDonchColor, STYLE_DASH, 2);
            Txt(t2, g_d55H, "DONCHIAN " + IntegerToString(InpDonchSlow) + "D HIGH " + Px(g_d55H), InpDonchColor, 7, ANCHOR_RIGHT_LOWER);
            Txt(t2, g_d55L, "DONCHIAN " + IntegerToString(InpDonchSlow) + "D LOW " + Px(g_d55L), InpDonchColor, 7, ANCHOR_RIGHT_UPPER);
         }
         if(g_d20H > 0)
         {
            HL(t1, t2, g_d20H, InpDonchColor, STYLE_DOT, 1);
            HL(t1, t2, g_d20L, InpDonchColor, STYLE_DOT, 1);
            Txt(t1, g_d20H, "DONCHIAN " + IntegerToString(InpDonchFast) + "D HIGH " + Px(g_d20H), InpDonchColor, 7, ANCHOR_LEFT_LOWER);
            Txt(t1, g_d20L, "DONCHIAN " + IntegerToString(InpDonchFast) + "D LOW " + Px(g_d20L), InpDonchColor, 7, ANCHOR_LEFT_UPPER);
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

string ChanStr(int st, double pos)
{
   if(st > 0) return "BROKE UP " + g_arUp;
   if(st < 0) return "BROKE DOWN " + g_arDn;
   return StringFormat("inside, %.0f%% of range", pos);
}

string TurtleStr()
{
   string s = DirShort(g_turtle);
   if(g_turtle > 0) s = "LONG " + g_arUp;
   if(g_turtle < 0) s = "SHORT " + g_arDn;
   if(g_turtleT > 0) s += " since " + TimeToString(g_turtleT, TIME_DATE);
   return s;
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
   color txt = C'200,205,215', acc = clrGold, dim = C'120,125,140';
   AddRow("PROVEN EDGES - PEER-REVIEWED ONLY", "", acc, 1);
   if(!g_dOk)
   {
      AddRow("D1 data", "loading D1 history...", clrSilver, 0);
   }
   else
   {
      AddRow("PROVEN VOTE", DirStr(g_vote), DirClr(g_vote), 0);
      AddRow("Why", g_voteWhy, txt, 0);
      AddRow("Confidence", StringFormat("%.0f%%  (agreement x vol %.2f)", g_conf, g_volFactor), txt, 0);

      // one row per method: state | evidence grade | short source
      AddRow("METHOD   STATE | GRADE | SOURCE", "", acc, 2);
      string cst = (g_carry != 0) ? DirShort(g_carry) : "no vote";
      string vst = g_highVol ? "HIGH vol" : "normal";
      AddRow("TSMOM 1-12m", DirShort(g_tsmom) + " | STRONG | MOP 2012 JFE", DirClr(g_tsmom), 0);
      AddRow("SMA200 filter", DirShort(g_smaSig) + " | MODERATE | Faber 2007", DirClr(g_smaSig), 0);
      AddRow("Donchian 55/20", DirShort(g_turtle) + " | MODERATE | Szakmary 2010", DirClr(g_turtle), 0);
      AddRow("Carry (swap)", cst + " | STRONG | Menkhoff 2012", DirClr(g_carry), 0);
      AddRow("Vol regime", vst + " | MODERATE | Moreira 2017", g_highVol ? clrOrangeRed : txt, 0);
      AddRow("Reversal / 52w", "info only | WEAK | stocks", dim, 0);

      if(g_on[T_TSM])
      {
         AddRow("TSMOM [STRONG] Moskowitz/Ooi/Pedersen 2012 JFE", "", GradeClr("STRONG"), 2);
         string rs = "", vs = "";
         for(int k = 0; k < NH; k++)
         {
            rs += g_tsOk[k] ? StringFormat("%+.1f%% ", 100.0 * g_tsRet[k]) : "n/a ";
            vs += g_tsOk[k] ? StringFormat("%+.2f ", g_tsVS[k]) : "n/a ";
         }
         AddRow("Ret 21/63/126/252", rs, DirClr(g_tsmom), 0);
         AddRow("Vol-scaled", vs + StringFormat("avg %+.2f", g_tsVSAvg), DirClr(Sgn(g_tsVSAvg)), 0);
         AddRow("TSMOM score", StringFormat("%+.2f (%d/%d up)  sd %.2f%%/day", g_tsScore, g_tsUp, g_tsN, 100.0 * g_dStd), DirClr(g_tsmom), 0);
      }
      if(g_on[T_SMA])
      {
         AddRow("SMA200 [MODERATE] Faber 2007; Hurst+ 2017 JPM", "", GradeClr("MODERATE"), 2);
         if(g_sma200 > 0)
         {
            string pos = (px > g_sma200) ? "  ABOVE" : "  BELOW";
            AddRow("Price vs SMA" + IntegerToString(InpSMASlow), Px(g_sma200) + StringFormat("  %+.2f%%", 100.0 * (px / g_sma200 - 1.0)) + pos, DirClr(px > g_sma200 ? 1 : -1), 0);
            string reg = (g_regime > 0) ? "  golden (bull)" : "  death (bear)";
            AddRow("SMA" + IntegerToString(InpSMAFast) + " / SMA" + IntegerToString(InpSMASlow), Px(g_sma50) + " / " + Px(g_sma200) + reg, DirClr(g_regime), 0);
         }
         else AddRow("SMA" + IntegerToString(InpSMASlow), "needs " + IntegerToString(InpSMASlow) + " D1 bars", dim, 0);
      }
      if(g_on[T_DON])
      {
         AddRow("DONCHIAN [MODERATE] Szakmary+ 2010 JBF", "", GradeClr("MODERATE"), 2);
         AddRow(IntegerToString(InpDonchSlow) + "d channel", Px(g_d55L) + " - " + Px(g_d55H) + "  " + ChanStr(g_don55, g_pos55), DirClr(g_don55), 0);
         AddRow(IntegerToString(InpDonchFast) + "d channel", Px(g_d20L) + " - " + Px(g_d20H) + "  " + ChanStr(g_don20, g_pos20), DirClr(g_don20), 0);
         AddRow("Turtle " + IntegerToString(InpDonchSlow) + "/" + IntegerToString(InpDonchFast), TurtleStr(), DirClr(g_turtle), 0);
      }
      if(g_on[T_CARRY])
      {
         AddRow("CARRY [STRONG] Menkhoff+ 2012 JF; L&V 2007", "", GradeClr("STRONG"), 2);
         AddRow("Swap long / short", StringFormat("%+.2f / %+.2f  (%s)", g_swL, g_swS, g_swMode), txt, 0);
         string cs = "no carry side (swaps equal / disabled)";
         if(g_carrySide > 0) cs = (g_carry > 0) ? "LONG earns carry" : "LONG less negative - no vote";
         if(g_carrySide < 0) cs = (g_carry < 0) ? "SHORT earns carry" : "SHORT less negative - no vote";
         AddRow("Carry side", cs, DirClr(g_carry), 0);
      }
      if(g_on[T_VOL])
      {
         AddRow("VOL REGIME [MODERATE] Moreira & Muir 2017 JF", "", GradeClr("MODERATE"), 2);
         if(g_volOk)
         {
            AddRow("ATR" + IntegerToString(InpATRFast) + " / ATR" + IntegerToString(InpATRSlow), Px(g_atrF) + " / " + Px(g_atrS) + StringFormat("  = %.2f", g_atrRatio), txt, 0);
            AddRow("Percentile", StringFormat("%.0f%% of last %d days", g_volPct, g_volDays), g_highVol ? clrOrangeRed : txt, 0);
            AddRow("Size multiplier", StringFormat("x%.2f  (1/variance, 0.25-2)", g_sizeMult), txt, 0);
            if(g_highVol) AddRow("Note", "HIGH VOLATILITY: reduce size", clrOrangeRed, 0);
         }
         else AddRow("ATR", "not enough D1 history", dim, 0);
      }
      AddRow("WEAK - info only, not in the vote", "", GradeClr("WEAK"), 2);
      if(g_hi52 > 0) AddRow("52-week high", StringFormat("%.1f%% below  (George-Hwang 2004, stocks)", 100.0 * (1.0 - px / g_hi52)), dim, 0);
      AddRow("5-day reversal", StringFormat("%+.2f%% 5d  (Jegadeesh 1990, stocks; weak FX/gold)", 100.0 * g_ret5), dim, 0);
   }

   int rows = InpPanelRight ? (NB + IMax(1, InpBtnCols) - 1) / IMax(1, InpBtnCols) : 1;
   int rh = InpFontSize + 7, W = InpPanelRight ? InpPanelW : 400;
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
   ObjectsDeleteAll(0, PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(BUF0 + 0, g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   g_arUp = ShortToString(0x25B2); g_arDn = ShortToString(0x25BC);
   LoadStates();
   DrawButtons();
   EventSetTimer(60);
   IndicatorSetString(INDICATOR_SHORTNAME, "Proven Edges");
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
   bool retry = (!g_dOk && TimeLocal() - g_lastTry >= 2);
   if(time[rates_total - 1] != g_lastBar || prev_calculated == 0 || retry)
   {
      g_lastTry = TimeLocal();
      g_lastBar = time[rates_total - 1];
      g_total = rates_total;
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

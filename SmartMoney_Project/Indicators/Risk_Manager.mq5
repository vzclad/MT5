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
#property copyright   "vzclad"
#property version     "1.00"
#property description "Risk manager: position size from equity risk and ATR stop, trade plan, spread cost, expectancy, Kelly, daily loss and drawdown guard"
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_label1  "RISK"
#property indicator_type1   DRAW_NONE

//==================================================================
// INPUTS
//==================================================================
input group "=== Risk per trade ==="
input double InpRiskPct        = 1.0;    // Risk per trade (% of equity)
input double InpSLATR          = 1.5;    // Stop distance = x ATR
input int    InpSLPoints       = 0;      // Fixed stop in points (> 0 overrides the ATR stop)
input double InpRR             = 2.0;    // Reward : risk (TP = RR x stop)
input double InpWinRate        = 50.0;   // Win rate % (expectancy / Kelly; paste the suite's measured rate)
input int    InpTrades         = 50;     // Trades behind that win rate (Wilson lower bound)
input double InpCommission     = 0.0;    // Commission per lot, round turn (account currency)
input int    InpATRPeriod      = 14;     // ATR period (chart timeframe)

input group "=== Prop-firm guard ==="
input double InpInitBalance    = 0.0;    // Initial account balance (0 = use start-of-day equity)
input double InpDailyLossPct   = 4.0;    // Daily loss limit (% of initial balance, on equity)
input double InpMaxDrawdownPct = 8.0;    // Max drawdown (% from peak equity)

input group "=== Plan / Panel ==="
input int    InpPlanBars       = 20;     // BUY / SELL plan length (bars into the future)
input int    InpBtnX           = 10;     // Buttons X (left layout)
input int    InpBtnY           = 20;     // Buttons Y (left layout)
input int    InpFontSize       = 8;      // Panel font size
input bool   InpPanelRight     = true;   // Panel on the right side of the chart
input int    InpPanelY         = 20;     // Panel Y (right side)
input int    InpPanelW         = 300;    // Panel + buttons width (right side)
input int    InpBtnCols        = 3;      // Button columns above the panel

input group "=== Colors ==="
input color  InpBullColor      = C'38,166,154';
input color  InpBearColor      = C'239,83,80';
input color  InpEntryColor     = clrSilver;
input color  InpLotColor       = clrGold;

//==================================================================
// CONSTANTS / GLOBALS
//==================================================================
#define PFX      "RISK_"
#define NB       5
#define T_BUY    0
#define T_SELL   1
#define T_LOT    2
#define T_GUARD  3
#define T_PANEL  4

string g_btnTxt[NB] = {"BUY PLAN","SELL PLAN","LOT CALC","DAILY GUARD","PANEL"};
string g_btnTip[NB] = {
 "Buy plan from the current ask: entry, stop-loss and take-profit (reward:risk) with lots and money at risk.",
 "Sell plan from the current bid: entry, stop-loss and take-profit (reward:risk) with lots and money at risk.",
 "Lot calculator: lot size for the % of equity you risk and the ATR (or fixed) stop, shown at the price.",
 "Daily guard (prop-firm rules): daily loss limit and max drawdown from peak equity. OK / CAUTION / STOP TRADING.",
 "Show / hide the RISK panel."};
bool   g_on[NB];

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }
bool Hub_Visible(int m) { return true; }
#endif

bool On(int t)       { return g_on[t] && (t == T_PANEL || Hub_Visible(10)); }
bool BtnShown(int i) { int a = Hub_Active(); return a < 0 || a == 10; }

double   g_buf[];
double   g_h[], g_l[], g_c[];
datetime g_t[];
int      g_total = 0;
datetime g_lastBar = 0;
int      g_obj = 0, g_prevRows = 0;
double   g_planPx = 0;

// account / position size
double g_bal = 0, g_eq = 0, g_riskMoney = 0;
string g_cur = "", g_curSym = "$";
double g_atr = 0, g_slDist = 0, g_perLot = 0, g_rawLots = 0, g_lots = 0, g_riskLots = 0, g_rewardLots = 0;
int    g_volDig = 2;
bool   g_minOver = false;
double g_spreadPts = 0, g_spreadPct = 0;
// edge
double g_exp = 0, g_kelly = 0, g_qKelly = 0, g_sugRisk = 0, g_ror = 0, g_beWin = 0, g_pL = 0, g_cost = 0;
double g_floor = 0;
// daily guard
double g_dayEq = 0, g_peakEq = 0, g_dayPL = 0, g_dayPct = 0, g_ddPct = 0, g_dayUsed = 0, g_ddUsed = 0, g_room = 0;
int    g_riskStatus = 0;
string g_statusWhy = "";
// suite interface (tool, not a signal)
int    g_vote = 0;
string g_voteWhy = "risk tool";

string g_dk[]; string g_dv[]; color g_dc[]; int g_dt[]; int g_dn = 0;

//==================================================================
// HELPERS
//==================================================================
int    IMax(int a, int b) { return a > b ? a : b; }
int    IMin(int a, int b) { return a < b ? a : b; }
string Px(double p)       { return DoubleToString(p, _Digits); }
datetime FT(int bars)     { return g_t[g_total - 1] + (datetime)(PeriodSeconds() * bars); }
string NewName()          { g_obj++; return PFX + "o" + IntegerToString(g_obj); }
string LotStr(double v)   { return DoubleToString(v, g_volDig); }
string Money(double v)    { return (v < 0 ? "-" : "") + g_curSym + DoubleToString(MathAbs(v), 2); }
string SMoney(double v)   { return (v < 0 ? "-" : "+") + g_curSym + DoubleToString(MathAbs(v), 2); }
color  UseClr(double u)   { return u >= 100.0 ? InpBearColor : (u > 50.0 ? clrOrange : InpBullColor); }

string StatusTxt(int s)
{
   if(s >= 2) return "STOP TRADING";
   if(s == 1) return "CAUTION";
   return "OK";
}

color StatusClr(int s)
{
   if(s >= 2) return C'170,30,30';
   if(s == 1) return C'175,110,0';
   return C'20,110,60';
}

int VolDigits(double step)
{
   int d = 0;
   double s = step;
   while(d < 8 && s > 0 && MathAbs(s - MathRound(s)) > 1e-8) { s *= 10.0; d++; }
   return d;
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

void Zone(datetime t1, double p1, datetime t2, double p2, color c)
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
// COMPUTE
//==================================================================
// ATR = simple average of the true range of the last closed bars (as the MT5 ATR)
void ComputeATR()
{
   g_atr = 0;
   int n = InpATRPeriod;
   if(n < 1 || g_total < n + 2) return;
   double s = 0;
   for(int i = g_total - 1 - n; i < g_total - 1; i++)
      s += MathMax(g_h[i], g_c[i - 1]) - MathMin(g_l[i], g_c[i - 1]);
   g_atr = s / n;
}

// daily loss limit + drawdown from peak equity (GlobalVariables survive restarts)
void ComputeGuard()
{
   g_bal = AccountInfoDouble(ACCOUNT_BALANCE);
   g_eq  = AccountInfoDouble(ACCOUNT_EQUITY);
   g_riskStatus = 0;
   g_statusWhy = "no account data";
   if(g_eq <= 0) return;
   MqlDateTime d;
   TimeToStruct(TimeTradeServer(), d);
   string acc = "_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN));
   string key = PFX + "dayEq_" + StringFormat("%04d%02d%02d", d.year, d.mon, d.day) + acc;
   if(!GlobalVariableCheck(key)) GlobalVariableSet(key, g_eq);
   g_dayEq = GlobalVariableGet(key);
   if(g_dayEq <= 0) g_dayEq = g_eq;
   string pk = PFX + "peakEq" + acc;
   g_peakEq = GlobalVariableCheck(pk) ? GlobalVariableGet(pk) : 0.0;
   if(g_eq > g_peakEq) { g_peakEq = g_eq; GlobalVariableSet(pk, g_peakEq); }
   g_dayPL  = g_eq - g_dayEq;
   g_dayPct = 100.0 * g_dayPL / g_dayEq;
   g_ddPct  = (g_peakEq > 0) ? 100.0 * (g_peakEq - g_eq) / g_peakEq : 0.0;
   // prop-firm daily floor on EQUITY (floating P/L included): start-of-day equity - DailyLoss% of the initial balance
   double base   = (InpInitBalance > 0) ? InpInitBalance : g_dayEq;
   double dayLim = base * InpDailyLossPct / 100.0;
   g_floor = g_dayEq - dayLim;
   g_dayUsed = (dayLim > 0) ? 100.0 * MathMax(0.0, -g_dayPL) / dayLim : 0.0;
   g_ddUsed  = (InpMaxDrawdownPct > 0) ? 100.0 * g_ddPct / InpMaxDrawdownPct : 0.0;
   double u = MathMax(g_dayUsed, g_ddUsed);
   g_riskStatus = (u >= 100.0) ? 2 : (u > 50.0 ? 1 : 0);
   g_statusWhy = StringFormat("daily %.0f%% / DD %.0f%% of limit used", g_dayUsed, g_ddUsed);
   // buffer = money that can still be lost before the first limit is hit
   double dayRoom = g_eq - g_floor;
   double ddRoom  = g_peakEq * InpMaxDrawdownPct / 100.0 - (g_peakEq - g_eq);
   g_room = MathMax(0.0, MathMin(dayRoom, ddRoom));
}

// Wilson LOWER bound (95%) of the win rate, costs in R, expectancy, Kelly ceiling, risk-of-ruin hint
void ComputeEdge()
{
   double p  = MathMax(0.0, MathMin(1.0, InpWinRate / 100.0));
   double rr = MathMax(0.01, InpRR);
   double n  = (double)IMax(1, InpTrades), z = 1.96;
   g_pL = (p + z * z / (2.0 * n) - z * MathSqrt(p * (1.0 - p) / n + z * z / (4.0 * n * n))) / (1.0 + z * z / n);
   g_pL = MathMax(0.0, MathMin(1.0, g_pL));
   g_exp    = g_pL * rr - (1.0 - g_pL) - g_cost;
   g_kelly  = g_pL - (1.0 - g_pL) / rr;
   g_qKelly = (g_kelly > 0) ? 100.0 * g_kelly / 4.0 : 0.0;
   g_sugRisk = (g_exp > 0) ? MathMin(g_qKelly, InpRiskPct) : 0.0;
   g_beWin  = 100.0 * (1.0 + g_cost) / (rr + 1.0);
   // diffusion approximation: P(ever losing C risk units) = exp(-2 * mu * C / var)
   double units = (InpRiskPct > 0) ? InpMaxDrawdownPct / InpRiskPct : 0.0;
   double mg    = g_exp + g_cost;
   double var   = g_pL * rr * rr + (1.0 - g_pL) - mg * mg;
   if(g_exp <= 0)    g_ror = 100.0;
   else if(var <= 0) g_ror = 0.0;
   else              g_ror = 100.0 * MathExp(-2.0 * g_exp * units / var);
}

void ComputeRisk()
{
   ComputeGuard();
   g_cur = AccountInfoString(ACCOUNT_CURRENCY);
   g_curSym = (g_cur == "USD" || g_cur == "") ? "$" : g_cur + " ";
   g_riskMoney = g_eq * InpRiskPct / 100.0;
   g_slDist = (InpSLPoints > 0) ? InpSLPoints * _Point : InpSLATR * g_atr;
   if(g_slDist < 0) g_slDist = 0;
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   // loss of 1 lot over the stop: terminal profit calculator, fallback distance / tick size * tick value
   g_perLot = 0.0;
   double pl = 0.0;
   if(g_slDist > 0 && bid - g_slDist > 0 && OrderCalcProfit(ORDER_TYPE_BUY, _Symbol, 1.0, bid, bid - g_slDist, pl) && pl < 0)
      g_perLot = -pl;
   else if(ts > 0 && g_slDist > 0)
      g_perLot = g_slDist / ts * tv;
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   g_volDig  = VolDigits(step);
   g_rawLots = (g_perLot > 0) ? g_riskMoney / g_perLot : 0.0;
   double lots = (step > 0) ? MathFloor(g_rawLots / step + 1e-7) * step : g_rawLots;
   g_minOver = (g_perLot > 0 && lots < vmin);
   if(g_minOver) lots = vmin;                       // smallest tradable size risks MORE than allowed
   if(vmax > 0 && lots > vmax) lots = vmax;
   g_lots = NormalizeDouble(lots, g_volDig);
   g_riskLots   = g_lots * g_perLot;
   g_rewardLots = g_riskLots * InpRR;
   double sp = (double)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * _Point;
   if(sp <= 0 && ask > bid && bid > 0) sp = ask - bid;
   g_spreadPts = (_Point > 0) ? sp / _Point : 0.0;
   g_spreadPct = (g_slDist > 0) ? 100.0 * sp / g_slDist : 0.0;
   // round-trip cost in R: (spread + commission per lot) / stop distance
   g_cost = (g_perLot > 0) ? g_spreadPct / 100.0 + MathMax(0.0, InpCommission) / g_perLot : 0.0;
   ComputeEdge();
   g_vote = 0;
   g_voteWhy = "risk tool";
}

void Compute()
{
   ComputeATR();
   ComputeRisk();
}

//==================================================================
// DRAWING
//==================================================================
void DrawPlans()
{
   ObjectsDeleteAll(0, PFX + "o");
   g_obj = 0;
   if(g_total < 50) return;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0) bid = g_c[g_total - 1];
   if(ask <= 0) ask = bid;
   g_planPx = bid;
   if(g_slDist <= 0) return;
   datetime t0 = g_t[g_total - 1], t1 = FT(IMax(1, InpPlanBars));
   double slPts = (_Point > 0) ? g_slDist / _Point : 0.0;
   for(int k = 0; k < 2; k++)
   {
      int t = (k == 0) ? T_BUY : T_SELL;
      if(!On(t)) continue;
      int dir = (k == 0) ? 1 : -1;
      double e  = (dir > 0) ? ask : bid;
      double sl = e - dir * g_slDist, tp = e + dir * g_slDist * InpRR;
      Zone(t0, e, t1, sl, C'70,28,32');
      Zone(t0, e, t1, tp, C'18,62,55');
      HL(t0, t1, e, InpEntryColor, STYLE_DASH, 1);
      HL(t0, t1, sl, InpBearColor, STYLE_SOLID, 2);
      HL(t0, t1, tp, InpBullColor, STYLE_SOLID, 2);
      Txt(t1, e, (dir > 0 ? "BUY " : "SELL ") + Px(e) + StringFormat("  RR 1:%.1f", InpRR), InpEntryColor, 8, dir > 0 ? ANCHOR_RIGHT_UPPER : ANCHOR_RIGHT_LOWER);
      Txt(t1, sl, "SL " + Px(sl) + StringFormat(" (%.0f pts)", slPts) + " | lots " + LotStr(g_lots) + " | -" + Money(g_riskLots),
          InpBearColor, 8, dir > 0 ? ANCHOR_RIGHT_UPPER : ANCHOR_RIGHT_LOWER);
      Txt(t1, tp, "TP " + Px(tp) + " | +" + Money(g_rewardLots), InpBullColor, 8, dir > 0 ? ANCHOR_RIGHT_LOWER : ANCHOR_RIGHT_UPPER);
   }
   if(On(T_LOT) && g_lots > 0)
   {
      double rp = (g_eq > 0) ? 100.0 * g_riskLots / g_eq : 0.0;
      string s = "  LOT " + LotStr(g_lots) + " | risk " + Money(g_riskLots) + StringFormat(" (%.2f%%) | SL %.0f pts", rp, slPts);
      if(g_minOver) s += " | MIN LOT > RISK";
      Txt(t1, bid, s, g_minOver ? InpBearColor : InpLotColor, 8, ANCHOR_LEFT);
   }
}

// coloured status banner at the bottom centre of the chart
void DrawGuard()
{
   string bg = PFX + "G_bg", tx = PFX + "G_tx";
   if(!On(T_GUARD) || g_total < 50)
   {
      ObjectDelete(0, bg);
      ObjectDelete(0, tx);
      return;
   }
   int W = 440, H = 22;
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   int x = IMax(0, (cw - W) / 2), y = IMax(0, ch - H - 10);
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
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, StatusClr(g_riskStatus));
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
   string s = "DAILY GUARD: " + StatusTxt(g_riskStatus) +
              StringFormat("  |  today %+.2f%% (limit -%.1f%%)  |  DD %.2f%% (max %.1f%%)", g_dayPct, InpDailyLossPct, g_ddPct, InpMaxDrawdownPct);
   ObjectSetInteger(0, tx, OBJPROP_XDISTANCE, x + W / 2);
   ObjectSetInteger(0, tx, OBJPROP_YDISTANCE, y + H / 2);
   ObjectSetInteger(0, tx, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, tx, OBJPROP_COLOR, clrWhite);
   ObjectSetString(0, tx, OBJPROP_TEXT, s);
}

void DrawAll()
{
   DrawPlans();
   DrawGuard();
   ObjectsDeleteAll(0, PFX + "D_");
   g_prevRows = 0;
   ObjectsDeleteAll(0, PFX + "B_");
   DrawButtons();
}

//==================================================================
// BUTTONS / PANEL
//==================================================================
string GVName(int i) { return PFX + IntegerToString(ChartID()) + "_" + IntegerToString(i); }
void LoadStates() { for(int i = 0; i < NB; i++) { string n = GVName(i); g_on[i] = GlobalVariableCheck(n) ? (GlobalVariableGet(n) > 0.5) : (i != T_BUY && i != T_SELL); } }
void SaveStates() { for(int i = 0; i < NB; i++) GlobalVariableSet(GVName(i), g_on[i] ? 1.0 : 0.0); }
int  PanelX()     { return (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0) - InpPanelW - 10; }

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
   AddRow("RISK MANAGER - PROP DESK RULES", "", acc, 1);
   AddRow("STATUS", StatusTxt(g_riskStatus), g_riskStatus == 0 ? InpBullColor : (g_riskStatus == 1 ? clrOrange : InpBearColor), 0);
   AddRow("Why", g_statusWhy, txt, 0);

   AddRow("ACCOUNT", "", acc, 2);
   AddRow("Balance", Money(g_bal), txt, 0);
   AddRow("Equity", Money(g_eq) + "  open " + SMoney(g_eq - g_bal), g_eq >= g_bal ? txt : InpBearColor, 0);

   AddRow("POSITION SIZE", "", acc, 2);
   double slPts = (_Point > 0) ? g_slDist / _Point : 0.0;
   double slAtr = (g_atr > 0) ? g_slDist / g_atr : 0.0;
   double rp = (g_eq > 0) ? 100.0 * g_riskLots / g_eq : 0.0;
   AddRow("Risk / trade", StringFormat("%.2f%% = ", InpRiskPct) + Money(g_riskMoney), txt, 0);
   AddRow("ATR(" + IntegerToString(InpATRPeriod) + ")", Px(g_atr) + StringFormat(" = %.0f pts", (_Point > 0) ? g_atr / _Point : 0.0), txt, 0);
   if(g_slDist > 0)
   {
      AddRow("Stop loss", StringFormat("%.0f pts = %.2f ATR", slPts, slAtr) + (InpSLPoints > 0 ? " (fixed)" : ""), txt, 0);
      AddRow("Lot size", LotStr(g_lots) + " lots" + (g_minOver ? "  MIN LOT > RISK" : StringFormat("  (exact %.3f)", g_rawLots)),
             g_minOver ? InpBearColor : acc, 0);
      AddRow("Real risk", Money(g_riskLots) + StringFormat(" = %.2f%% of equity", rp), rp > InpRiskPct * 1.01 ? InpBearColor : txt, 0);
      AddRow("Take profit", StringFormat("%.0f pts = %.1fR  +", slPts * InpRR, InpRR) + Money(g_rewardLots), InpBullColor, 0);
      AddRow("Stop buy / sell", Px(px - g_slDist) + " / " + Px(px + g_slDist), txt, 0);
      AddRow("Spread", StringFormat("%.0f pts = %.1f%% of stop", g_spreadPts, g_spreadPct) + (g_spreadPct > 10.0 ? "  HIGH" : ""),
             g_spreadPct > 10.0 ? clrOrange : txt, 0);
   }
   else AddRow("Stop loss", "waiting for ATR / tick data...", clrSilver, 0);

   AddRow(StringFormat("EDGE (win %.0f%% of %d, RR %.1f)", InpWinRate, InpTrades, InpRR), "", acc, 2);
   AddRow("Win rate low", StringFormat("%.1f%% (Wilson 95%% bound)", 100.0 * g_pL), txt, 0);
   AddRow("Costs", StringFormat("%.3f R (spread + commission)", g_cost), g_cost > 0.10 ? clrOrange : txt, 0);
   AddRow("Expectancy", StringFormat("%+.2f R per trade", g_exp), g_exp > 0 ? InpBullColor : InpBearColor, 0);
   AddRow("Breakeven win%", StringFormat("%.1f%% = (1+c)/(RR+1)", g_beWin), 100.0 * g_pL > g_beWin ? txt : InpBearColor, 0);
   if(g_kelly > 0 && g_exp > 0)
   {
      AddRow("Kelly ceiling", StringFormat("%.1f%%  1/4 Kelly %.2f%%", 100.0 * g_kelly, g_qKelly), txt, 0);
      AddRow("Suggested risk", StringFormat("%.2f%% per trade", g_sugRisk) + (g_qKelly > InpRiskPct ? " (capped)" : ""), InpBullColor, 0);
   }
   else
   {
      AddRow("Kelly ceiling", StringFormat("%.1f%% - no edge", 100.0 * g_kelly), InpBearColor, 0);
      AddRow("Suggested risk", "0% - do not trade this edge", InpBearColor, 0);
   }
   AddRow("Rule", "Risk 0.25-1% per trade; size from SL distance; never above 1/4 Kelly", clrDimGray, 0);
   AddRow("Risk of ruin", StringFormat("~%.1f%% to lose %.0f%% (approx)", g_ror, InpMaxDrawdownPct),
          g_ror >= 10.0 ? InpBearColor : (g_ror >= 1.0 ? clrOrange : txt), 0);

   AddRow("DAILY GUARD", "", acc, 2);
   int losses = (g_riskMoney > 0) ? (int)MathFloor(g_room / g_riskMoney) : 0;
   AddRow("Day start equity", Money(g_dayEq), txt, 0);
   AddRow("Today P/L", StringFormat("%+.2f%%  ", g_dayPct) + SMoney(g_dayPL), g_dayPL >= 0 ? InpBullColor : InpBearColor, 0);
   AddRow("Daily limit", StringFormat("-%.1f%% of ", InpDailyLossPct) + (InpInitBalance > 0 ? "initial balance" : "day start equity"), txt, 0);
   AddRow("Equity floor", Money(g_floor) + StringFormat("  used %.0f%%", g_dayUsed), UseClr(g_dayUsed), 0);
   AddRow("Drawdown", StringFormat("%.2f%% (max %.1f%%) used %.0f%%", g_ddPct, InpMaxDrawdownPct, g_ddUsed), UseClr(g_ddUsed), 0);
   AddRow("Peak equity", Money(g_peakEq), txt, 0);
   AddRow("Buffer", Money(g_room) + StringFormat(" = %d losses left", losses), losses >= 2 ? txt : (losses == 1 ? clrOrange : InpBearColor), 0);

   int cols = IMax(1, InpBtnCols);
   int rows = InpPanelRight ? (NB + cols - 1) / cols : 1;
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
   ObjectsDeleteAll(0, PFX);                 // old panel pieces saved inside a template or profile
   SetIndexBuffer(BUF0 + 0, g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   LoadStates();
   DrawButtons();
   EventSetTimer(5);
   IndicatorSetString(INDICATOR_SHORTNAME, "Risk Manager");
   IndicatorSetInteger(INDICATOR_DIGITS, 2);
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
   ComputeRisk();
   DrawPlans();
   DrawGuard();
   DrawPanel(g_c[g_total - 1]);
   ChartRedraw();
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && g_total > 50) { DrawButtons(); DrawGuard(); DrawPanel(g_c[g_total - 1]); ChartRedraw(); return; }
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   string bp = PFX + "B_";
   if(StringFind(sparam, bp) != 0) return;
   int i = (int)StringToInteger(StringSubstr(sparam, StringLen(bp)));
   if(i < 0 || i >= NB) return;
   g_on[i] = !g_on[i];
   if(i == T_BUY && g_on[i])  g_on[T_SELL] = false;     // one plan at a time
   if(i == T_SELL && g_on[i]) g_on[T_BUY] = false;
   SaveStates();
   DrawButtons();
   if(g_total > 50) { ComputeRisk(); DrawAll(); DrawPanel(g_c[g_total - 1]); }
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
   if(prev_calculated <= 0) ArrayInitialize(g_buf, EMPTY_VALUE);
   else for(int i = IMax(0, prev_calculated - 1); i < rates_total - 1; i++) g_buf[i] = EMPTY_VALUE;
   if(time[rates_total - 1] != g_lastBar || prev_calculated == 0 || g_total != rates_total)
   {
      g_lastBar = time[rates_total - 1];
      g_total = rates_total;
      ArrayCopy(g_h, high); ArrayCopy(g_l, low);
      ArrayCopy(g_c, close); ArrayCopy(g_t, time);
      Compute();
      DrawAll();
   }
   else
   {
      g_c[rates_total - 1] = close[rates_total - 1];
      ComputeRisk();
      // keep the BUY / SELL plan and the lot label at the live price
      if((On(T_BUY) || On(T_SELL) || On(T_LOT)) && g_slDist > 0 && MathAbs(close[rates_total - 1] - g_planPx) >= 0.05 * g_slDist)
         DrawPlans();
      DrawGuard();
   }
   g_buf[rates_total - 1] = (g_lots > 0) ? g_lots : EMPTY_VALUE;
   DrawButtons();
   DrawPanel(close[rates_total - 1]);
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+

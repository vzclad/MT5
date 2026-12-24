//+------------------------------------------------------------------+
//|                                           SmartMoney_Signal.mq5  |
//|   ONE tested signal, easy to read:                               |
//|     BUY / SELL arrow on the entry candle, ENTRY + STOP + TARGET  |
//|     lines, result of every past signal, and a small panel.       |
//|   Works on any chart up to H1; the signal is always H1.          |
//|   Closed candles only: arrows never move or disappear.           |
//|   Evidence: docs/guides/SmartMoney_Signal_Guide.pdf          |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "1.00"
#property description "Tested trend-breakout signal for gold (H1): BUY / SELL arrows, entry, stop loss, target, results"
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_label1  "Signal state (+2 new buy, +1 buy running, -1 / -2 sell)"
#property indicator_type1   DRAW_NONE

input group "=== MAIN SIGNAL ==="
input double InpStopATR     = 4.0;    // Stop and trailing distance (x ATR H1) - tested: 3 to 6
input bool   InpHalfTP1     = false;  // Close half at Target 1 (more wins, about half the profit)
input int    InpHistBars    = 15000;  // H1 candles of history to show and measure
input int    InpShowTrades  = 40;     // Past signals drawn on the chart
input bool   InpSigAlert    = true;   // Popup on a new signal / closed trade
input bool   InpSigPush     = false;  // Push notification to the phone
input color  InpBuyClr      = C'0,170,120';  // Buy colour
input color  InpSellClr     = C'225,60,60';  // Sell colour
input int    InpSigPanelW   = 330;    // Panel width
input int    InpSigPanelY   = 20;     // Panel Y
input int    InpSigFont     = 9;      // Panel font size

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
#define SIG_N 55
struct SSigTrade
{
   int      eBar, xBar, side;             // H1 bar index of entry / exit, +1 buy, -1 sell
   datetime tIn, tOut;
   double   pIn, pOut, atrIn, stop0, stop, tp1, resR;
   bool     isOpen, hitTP1;
};

int SigSgn(double v) { return v > 0 ? 1 : (v < 0 ? -1 : 0); }

// trend after each completed D1 candle
void SigDaily(const MqlRates &d[], int nd, int &tr[])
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
      int ts = SigSgn(c0 - d[i - 21].close) + SigSgn(c0 - d[i - 63].close) + SigSgn(c0 - d[i - 126].close) + SigSgn(c0 - d[i - 252].close);
      int net = SigSgn((double)ts) + SigSgn(c0 - sum / 200.0) + turtle;
      tr[i] = (net >= 2) ? 1 : (net <= -2 ? -1 : 0);
   }
}

// per H1 bar: D1 trend known at that time, ATR, channel and signal. The last bar of h[] is the forming one.
void SigSeries(const MqlRates &h[], int n, const MqlRates &d[], int nd, int &trend[], double &atr[], int &sig[])
{
   int dt[];
   SigDaily(d, nd, dt);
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
      if(i < SIG_N + 1 || i >= n - 1 || trend[i] == 0) continue;  // closed bars only
      double hh = -1e300, ll = 1e300, hp = -1e300, lp = 1e300;
      for(int j = i - SIG_N; j < i; j++)         { hh = MathMax(hh, h[j].high); ll = MathMin(ll, h[j].low); }
      for(int j = i - 1 - SIG_N; j < i - 1; j++) { hp = MathMax(hp, h[j].high); lp = MathMin(lp, h[j].low); }
      if(trend[i] == 1  && h[i].close > hh && h[i - 1].close <= hp) sig[i] = 1;
      if(trend[i] == -1 && h[i].close < ll && h[i - 1].close >= lp) sig[i] = -1;
   }
}

// one trade at a time; if stop and target fall in one candle the stop counts. Returns the number of trades.
int SigSimulate(const MqlRates &h[], int n, const double &atr[], const int &sig[], double kAtr, double part, double pnt, SSigTrade &t[])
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

#define PFX  "SMSIG_"

#ifndef SMSUITE
#define BUF0 0
int  Hub_Active()       { return -1; }
bool Hub_Visible(int m) { return true; }
#endif

double    g_buf[];
int       g_total = 0;
bool      g_ok = false;
string    g_msg = "loading H1 / D1 history...";
MqlRates  g_h[], g_d[];
int       g_trend[], g_sig[];
double    g_atr[];
SSigTrade g_tr[];
int       g_nt = 0, g_nh = 0;
int       g_state = 0;                  // +2 new buy, +1 buy running, 0 wait, -1 sell running, -2 new sell
int       g_dTrend = 0;
double    g_trigger = 0;                // H1 close beyond this price gives the next signal
datetime  g_lastH1 = 0, g_lastTry = 0, g_alertIn = 0;
bool      g_alertInit = false, g_alertOpen = false;
int       g_rows = 0;
string    g_up = "", g_dn = "";
// measured on this broker's own history
int       g_sN = 0, g_sWin = 0, g_s2Win = 0, g_yN = 0, g_yWin = 0;
double    g_sPF = 0, g_sAvg = 0, g_s2PF = 0, g_s2Avg = 0, g_ySum = 0;

bool IsGold()
{
   string s = _Symbol;
   StringToUpper(s);
   return StringFind(s, "XAU") >= 0 || StringFind(s, "GOLD") >= 0;
}

string Px(double p) { return DoubleToString(p, _Digits); }

bool LoadBars()
{
   int want = MathMax(1500, InpHistBars);
   int nh = CopyRates(_Symbol, PERIOD_H1, 0, want, g_h);
   if(nh < 400) { g_msg = "loading H1 history..."; return false; }
   MqlRates all[];
   int na = CopyRates(_Symbol, PERIOD_D1, 0, want / 23 + 420, all);
   if(na < 270) { g_msg = "loading D1 history..."; return false; }
   ArrayResize(g_d, na);
   int nd = 0;
   for(int i = 0; i < na; i++)                       // brokers with a small Sunday candle: leave it out
   {
      MqlDateTime q;
      TimeToStruct(all[i].time, q);
      if(q.day_of_week == 0) continue;
      g_d[nd] = all[i];
      nd++;
   }
   ArrayResize(g_d, nd);
   g_nh = nh;
   SigSeries(g_h, nh, g_d, nd, g_trend, g_atr, g_sig);
   return true;
}

void Measure()
{
   SSigTrade f[];
   int n = SigSimulate(g_h, g_nh, g_atr, g_sig, InpStopATR, 0.0, _Point, f);
   double w = 0, l = 0, sum = 0;
   g_sN = 0; g_sWin = 0; g_yN = 0; g_yWin = 0; g_ySum = 0;
   datetime yr = g_h[g_nh - 1].time - 365 * 86400;
   for(int i = 0; i < n; i++)
   {
      if(f[i].isOpen) continue;
      double r = f[i].resR;
      g_sN++; sum += r;
      if(r > 0) { g_sWin++; w += r; } else l -= r;
      if(f[i].tIn >= yr) { g_yN++; g_ySum += r; if(r > 0) g_yWin++; }
   }
   g_sPF = (l > 0) ? w / l : 0; g_sAvg = (g_sN > 0) ? sum / g_sN : 0;
   n = SigSimulate(g_h, g_nh, g_atr, g_sig, InpStopATR, 0.5, _Point, f);
   w = 0; l = 0; sum = 0; g_s2Win = 0;
   for(int i = 0; i < n; i++)
   {
      if(f[i].isOpen) continue;
      double r = f[i].resR;
      sum += r;
      if(r > 0) { g_s2Win++; w += r; } else l -= r;
   }
   g_s2PF = (l > 0) ? w / l : 0; g_s2Avg = (g_sN > 0) ? sum / g_sN : 0;
}

void Tell(string m)
{
   if(InpSigAlert) Alert(m);
   if(InpSigPush)  SendNotification(m);
}

void Compute()
{
   g_ok = LoadBars();
   if(!g_ok) return;
   g_nt = SigSimulate(g_h, g_nh, g_atr, g_sig, InpStopATR, InpHalfTP1 ? 0.5 : 0.0, _Point, g_tr);
   g_dTrend = g_trend[g_nh - 1];
   g_state = 0;
   if(g_nt > 0 && g_tr[g_nt - 1].isOpen)
      g_state = g_tr[g_nt - 1].side * (g_tr[g_nt - 1].eBar == g_nh - 1 ? 2 : 1);
   double hh = -DBL_MAX, ll = DBL_MAX;
   for(int j = g_nh - 1 - SIG_N; j < g_nh - 1; j++) { hh = MathMax(hh, g_h[j].high); ll = MathMin(ll, g_h[j].low); }
   g_trigger = (g_dTrend > 0) ? hh : (g_dTrend < 0 ? ll : 0);
   if(g_lastH1 != g_h[g_nh - 1].time) { g_lastH1 = g_h[g_nh - 1].time; Measure(); }
   // alerts: only for what happens after the indicator was attached
   if(g_nt > 0)
   {
      int k = g_nt - 1;
      if(g_alertInit && g_alertOpen)
         for(int i = k; i >= 0 && g_tr[i].tIn >= g_alertIn; i--)
            if(g_tr[i].tIn == g_alertIn && !g_tr[i].isOpen)
               Tell(_Symbol + ": " + (g_tr[i].side > 0 ? "BUY" : "SELL") + " CLOSED at " + Px(g_tr[i].pOut) + StringFormat("  result %+.1fR", g_tr[i].resR));
      if(g_alertInit && g_tr[k].tIn > g_alertIn && g_tr[k].isOpen)
         Tell(_Symbol + ": NEW " + (g_tr[k].side > 0 ? "BUY" : "SELL") + "  entry " + Px(g_tr[k].pIn) + "  stop loss " + Px(g_tr[k].stop0) + "  target 1 " + Px(g_tr[k].tp1));
      g_alertIn = g_tr[k].tIn;
      g_alertOpen = g_tr[k].isOpen;
   }
   g_alertInit = true;
}

//------------------------------------------------------------------
// drawing
//------------------------------------------------------------------
void Seg(string n, datetime t1, double p1, datetime t2, double p2, color c, ENUM_LINE_STYLE st, int w)
{
   ObjectCreate(0, n, OBJ_TREND, 0, t1, p1, t2, p2);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
}

void Txt(string n, datetime t, double p, string s, color c, int sz, ENUM_ANCHOR_POINT a)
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

void DrawTrades()
{
   ObjectsDeleteAll(0, PFX + "o");
   if(!g_ok) return;
   int from = MathMax(0, g_nt - MathMax(1, InpShowTrades));
   for(int i = from; i < g_nt; i++)
   {
      string id = PFX + "o" + IntegerToString(i);
      int s = g_tr[i].side, e = g_tr[i].eBar;
      color c = (s > 0) ? InpBuyClr : InpSellClr;
      double off = 0.4 * g_tr[i].atrIn;
      // arrow + word on the entry candle
      Txt(id + "a", g_tr[i].tIn, s > 0 ? g_h[e].low - off : g_h[e].high + off, s > 0 ? g_up + " BUY" : g_dn + " SELL", c, 11,
          s > 0 ? ANCHOR_UPPER : ANCHOR_LOWER);
      if(!g_tr[i].isOpen)
      {
         bool win = (g_tr[i].resR > 0);
         color rc = win ? InpBuyClr : clrGray;
         Seg(id + "l", g_tr[i].tIn, g_tr[i].pIn, g_tr[i].tOut, g_tr[i].pOut, rc, STYLE_DOT, 1);
         Txt(id + "r", g_tr[i].tOut, g_tr[i].pOut, StringFormat(" EXIT %+.1fR", g_tr[i].resR), rc, 8, ANCHOR_LEFT);
         continue;
      }
      datetime t1 = g_tr[i].tIn, t2 = g_h[g_nh - 1].time + 6 * 3600;
      Seg(id + "e", t1, g_tr[i].pIn, t2, g_tr[i].pIn, clrDodgerBlue, STYLE_SOLID, 2);
      Seg(id + "s", t1, g_tr[i].stop, t2, g_tr[i].stop, InpSellClr, STYLE_SOLID, 2);
      Seg(id + "t", t1, g_tr[i].tp1, t2, g_tr[i].tp1, InpBuyClr, STYLE_DASH, 1);
      Txt(id + "et", t2, g_tr[i].pIn, " ENTRY " + Px(g_tr[i].pIn), clrDodgerBlue, 9, ANCHOR_LEFT);
      Txt(id + "st", t2, g_tr[i].stop, " STOP LOSS " + Px(g_tr[i].stop), InpSellClr, 9, ANCHOR_LEFT);
      Txt(id + "tt", t2, g_tr[i].tp1, " TARGET 1 " + Px(g_tr[i].tp1) + (g_tr[i].hitTP1 ? " (hit)" : ""), InpBuyClr, 9, ANCHOR_LEFT);
   }
   // where the next signal would start
   if(g_state == 0 && g_trigger > 0)
   {
      datetime a = g_h[g_nh - 1].time - 12 * 3600, b = g_h[g_nh - 1].time + 6 * 3600;
      color c = (g_dTrend > 0) ? InpBuyClr : InpSellClr;
      Seg(PFX + "oN", a, g_trigger, b, g_trigger, c, STYLE_DASHDOT, 1);
      Txt(PFX + "oNt", b, g_trigger, (g_dTrend > 0 ? " BUY if H1 closes above " : " SELL if H1 closes below ") + Px(g_trigger), c, 9, ANCHOR_LEFT);
   }
}

void Lbl(string n, int x, int y, string s, color c, int sz, string font)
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

void Rect(string n, int x, int y, int w, int h, color bg, color brd)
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

string StateText()
{
   if(!g_ok) return g_msg;
   if(g_state == 2)  return "BUY NOW " + g_up;
   if(g_state == -2) return "SELL NOW " + g_dn;
   if(g_state == 1)  return "BUY RUNNING " + g_up;
   if(g_state == -1) return "SELL RUNNING " + g_dn;
   return "WAIT";
}

color StateColor()
{
   if(g_state > 0) return g_state == 2 ? C'0,140,90' : C'0,95,72';
   if(g_state < 0) return g_state == -2 ? C'200,30,30' : C'130,45,45';
   return C'85,85,95';
}

// one line for the suite's top bar
string ShortText()
{
   if(!g_ok) return "SIGNAL: " + g_msg;
   if(g_state != 0)
   {
      int k = g_nt - 1;
      return StateText() + "   entry " + Px(g_tr[k].pIn) + "   stop loss " + Px(g_tr[k].stop) + StringFormat("   now %+.1fR", g_tr[k].resR);
   }
   if(g_dTrend == 0) return "WAIT   no clear D1 trend";
   return "WAIT   " + (g_dTrend > 0 ? "BUY if H1 closes above " : "SELL if H1 closes below ") + Px(g_trigger);
}

void DrawPanel()
{
   int a = Hub_Active();
   if(a >= 0 && a != 99) { ObjectsDeleteAll(0, PFX + "P"); g_rows = 0; return; }
   string k[16], v[16];
   color  c[16];
   int n = 0;
   color txt = C'215,220,230', dim = C'140,150,170';
   if(!g_ok) { k[n] = "Status"; v[n] = g_msg; c[n] = dim; n++; }
   else
   {
      if(g_state != 0)
      {
         int q = g_nt - 1;
         k[n] = "What to do"; v[n] = MathAbs(g_state) == 2 ? "new signal: enter in this H1 candle" : "already running: do not enter late"; c[n] = clrGold; n++;
         k[n] = "Entry";      v[n] = Px(g_tr[q].pIn) + "  (" + TimeToString(g_tr[q].tIn, TIME_DATE | TIME_MINUTES) + ")"; c[n] = clrDodgerBlue; n++;
         k[n] = "Stop loss";  v[n] = Px(g_tr[q].stop) + "  (moves with price)"; c[n] = InpSellClr; n++;
         k[n] = "Target 1";   v[n] = Px(g_tr[q].tp1) + (g_tr[q].hitTP1 ? "  hit" : ""); c[n] = InpBuyClr; n++;
         k[n] = "Result now"; v[n] = StringFormat("%+.2f R", g_tr[q].resR); c[n] = g_tr[q].resR >= 0 ? InpBuyClr : InpSellClr; n++;
      }
      else
      {
         k[n] = "What to do"; v[n] = "no trade now"; c[n] = clrGold; n++;
         k[n] = "Next signal"; v[n] = (g_dTrend == 0) ? "D1 trend is not clear" : (g_dTrend > 0 ? "BUY if H1 closes above " : "SELL if H1 closes below ") + Px(g_trigger); c[n] = txt; n++;
      }
      k[n] = "D1 trend"; v[n] = g_dTrend > 0 ? "UP: only BUY signals" : (g_dTrend < 0 ? "DOWN: only SELL signals" : "FLAT: no signals"); c[n] = g_dTrend > 0 ? InpBuyClr : (g_dTrend < 0 ? InpSellClr : dim); n++;
      if(g_sN > 0)
      {
         k[n] = "Tested here"; v[n] = StringFormat("%d trades since %s", g_sN, TimeToString(g_h[0].time, TIME_DATE)); c[n] = txt; n++;
         k[n] = " full trail"; v[n] = StringFormat("win %.0f%%  PF %.2f  avg %+.2fR", 100.0 * g_sWin / g_sN, g_sPF, g_sAvg); c[n] = g_sPF > 1.1 ? InpBuyClr : InpSellClr; n++;
         k[n] = " half at T1"; v[n] = StringFormat("win %.0f%%  PF %.2f  avg %+.2fR", 100.0 * g_s2Win / g_sN, g_s2PF, g_s2Avg); c[n] = g_s2PF > 1.1 ? InpBuyClr : InpSellClr; n++;
         k[n] = " last 12 months"; v[n] = StringFormat("%d trades  win %.0f%%  %+.1fR", g_yN, g_yN > 0 ? 100.0 * g_yWin / g_yN : 0.0, g_ySum); c[n] = txt; n++;
      }
      if(!IsGold()) { k[n] = "WARNING"; v[n] = "no edge found here, tested on GOLD only"; c[n] = clrOrange; n++; }
   }
   int rh = InpSigFont + 9, W = InpSigPanelW, hd = 34;
   int x = MathMax(0, (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - W - 10), y = InpSigPanelY;
   if(g_rows == 0) ObjectsDeleteAll(0, PFX + "P");      // first draw: boxes must be created before the text
   Rect(PFX + "P0", x, y, W, hd, StateColor(), clrBlack);
   Rect(PFX + "P1", x, y + hd, W, n * rh + 10, C'16,20,28', C'70,80,100');
   Lbl(PFX + "PT", x + 10, y + 7, StateText(), clrWhite, g_ok ? 13 : 10, "Arial Black");
   for(int i = 0; i < n; i++)
   {
      Lbl(PFX + "Pk" + IntegerToString(i), x + 8, y + hd + 5 + i * rh, k[i], dim, InpSigFont, "Arial");
      Lbl(PFX + "Pv" + IntegerToString(i), x + 100, y + hd + 5 + i * rh, v[i], c[i], InpSigFont, "Arial Bold");
   }
   for(int i = n; i < g_rows; i++) { ObjectDelete(0, PFX + "Pk" + IntegerToString(i)); ObjectDelete(0, PFX + "Pv" + IntegerToString(i)); }
   g_rows = n;
}

void Refresh()
{
   Compute();
   DrawTrades();
   DrawPanel();
   if(g_total > 0 && g_total <= ArraySize(g_buf)) g_buf[g_total - 1] = g_state;
}

// cheap live update between H1 candles; true = the stop or target was touched, recompute
bool Live(double px)
{
   if(!g_ok || g_nh < 2 || g_nt < 1 || !g_tr[g_nt - 1].isOpen) return false;
   int k = g_nt - 1, s = g_tr[k].side;
   double r = InpStopATR * g_tr[k].atrIn;
   if(r > 0)
   {
      double cst = (double)g_h[g_tr[k].eBar].spread * _Point / r;
      double w = (InpHalfTP1 && g_tr[k].hitTP1) ? 0.5 : 1.0;
      g_tr[k].resR = (1.0 - w) * 0.5 + w * s * (px - g_tr[k].pIn) / r - cst;
   }
   if((s > 0 && px <= g_tr[k].stop) || (s < 0 && px >= g_tr[k].stop)) return true;
   return !g_tr[k].hitTP1 && ((s > 0 && px >= g_tr[k].tp1) || (s < 0 && px <= g_tr[k].tp1));
}

//==================================================================
// HANDLERS
//==================================================================
int OnInit()
{
   ObjectsDeleteAll(0, PFX);                 // old panel pieces saved inside a template or profile
   if(InpStopATR <= 0) { Print("Stop distance must be above 0"); return(INIT_PARAMETERS_INCORRECT); }
   SetIndexBuffer(BUF0 + 0, g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(BUF0 + 0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   g_up = ShortToString(0x25B2); g_dn = ShortToString(0x25BC);
   g_lastH1 = 0; g_alertInit = false; g_ok = false;
   IndicatorSetString(INDICATOR_SHORTNAME, "SmartMoney Signal");
   EventSetTimer(30);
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
   if(g_total < 2) return;
   Refresh();
   ChartRedraw();
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && g_total > 1) { DrawPanel(); ChartRedraw(); }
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
   if(rates_total < 2) return(0);
   g_total = rates_total;
   if(prev_calculated <= 0) ArrayInitialize(g_buf, EMPTY_VALUE);
   else for(int i = prev_calculated; i < rates_total - 1; i++) g_buf[i] = EMPTY_VALUE;
   datetime h1 = iTime(_Symbol, PERIOD_H1, 0);
   bool retry = (!g_ok && TimeLocal() - g_lastTry >= 2);
   if(prev_calculated == 0 || retry || (g_ok && h1 != g_lastH1) || Live(close[rates_total - 1]))
   {
      g_lastTry = TimeLocal();
      Refresh();
   }
   else DrawPanel();
   g_buf[rates_total - 1] = g_state;
   ChartRedraw();
   return(rates_total);
}
//+------------------------------------------------------------------+

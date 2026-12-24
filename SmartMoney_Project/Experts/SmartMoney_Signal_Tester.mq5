//+------------------------------------------------------------------+
//|                                     SmartMoney_Signal_Tester.mq5 |
//|   Trades the SmartMoney_Signal rule in the MT5 Strategy Tester   |
//|   (back test + forward test) or on a DEMO account.               |
//|   It refuses to run on a real-money account.                     |
//+------------------------------------------------------------------+
#property copyright "vzclad"
#property version   "1.20"
#property description "Back / forward test of the SmartMoney signal. Strategy Tester or DEMO account only."
#include <Trade\Trade.mqh>

input double InpStopATR  = 4.0;      // Stop and trailing distance (x ATR H1)
input bool   InpHalfTP1  = false;    // Close half at Target 1
input double InpRiskPct  = 0.5;      // Risk per trade (% of equity)
input long   InpMagic    = 551155;   // Magic number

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

CTrade   g_trade;
datetime g_last = 0;
double   g_dist = 0, g_best = 0, g_tp1 = 0;
bool     g_half = false;
ulong    g_ticket = 0;

int OnInit()
{
   if(!MQLInfoInteger(MQL_TESTER) && AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO)
   {
      Alert("SmartMoney_Signal_Tester works only in the Strategy Tester or on a DEMO account.");
      return(INIT_FAILED);
   }
   if(InpStopATR <= 0 || InpRiskPct <= 0 || InpRiskPct > 30) { Print("Check inputs: stop > 0, risk 0-30 %"); return(INIT_PARAMETERS_INCORRECT); }
   g_trade.SetExpertMagicNumber(InpMagic);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   if(!MQLInfoInteger(MQL_TESTER))
   {
      bool can = TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED) && AccountInfoInteger(ACCOUNT_TRADE_EXPERT);
      string m = StringFormat("SmartMoney EA  DEMO  %s  risk %.2f%%  equity %.2f  trading %s  (terminal %d, EA %d, account %d)", _Symbol, InpRiskPct,
                              AccountInfoDouble(ACCOUNT_EQUITY), can ? "ALLOWED" : "BLOCKED: press Algo Trading", (int)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED),
                              (int)MQLInfoInteger(MQL_TRADE_ALLOWED), (int)AccountInfoInteger(ACCOUNT_TRADE_EXPERT));
      Print("SMEA: ", m);
      Comment(m);
      double at = 0;
      MqlRates r[];
      int c = CopyRates(_Symbol, PERIOD_H1, 0, 600, r);
      for(int i = 1; i < c; i++)
      {
         double t = MathMax(r[i].high - r[i].low, MathMax(MathAbs(r[i].high - r[i - 1].close), MathAbs(r[i].low - r[i - 1].close)));
         at = (i == 1) ? t : (at * 13.0 + t) / 14.0;
      }
      PrintFormat("SMEA: H1 bars %d  stop distance now %.2f  lots now %.2f (0 = account too small for this risk)  own position %d", c, InpStopATR * at, Lots(InpStopATR * at), (int)MyPosition());
      EventSetTimer(5);
   }
   return(INIT_SUCCEEDED);
}

void OnTimer()                                           // once: template for Scripts/SmartMoney_Attach_EA
{
   EventKillTimer();
   Print("SMEA: template saved ", ChartSaveTemplate(0, "SmartMoney_EA"));
}

void OnDeinit(const int reason) { EventKillTimer(); }

bool MyPosition()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong t = PositionGetTicket(i);
      if(t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      if(t != g_ticket)                                  // found again after a restart: distance is in the comment
      {
         g_ticket = t;
         g_dist = StringToDouble(PositionGetString(POSITION_COMMENT));
         int s = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
         double sl = PositionGetDouble(POSITION_SL), pIn = PositionGetDouble(POSITION_PRICE_OPEN);
         if(g_dist <= 0) g_dist = MathAbs(pIn - sl);
         g_best = (sl > 0) ? sl + s * g_dist : pIn;
         g_tp1  = pIn + s * 0.5 * g_dist;
         g_half = (s * (g_best - g_tp1) >= 0);
      }
      return true;
   }
   g_ticket = 0;
   return false;
}

double Lots(double dist)
{
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS), ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double st = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), mn = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), mx = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(tv <= 0 || ts <= 0 || st <= 0 || dist <= 0) return 0;
   double l = AccountInfoDouble(ACCOUNT_EQUITY) * InpRiskPct / 100.0 / (dist / ts * tv);
   l = MathFloor(l / st + 1e-9) * st;
   if(l < mn) return 0;                                  // too small for the risk: skip, never oversize
   return MathMin(l, mx);
}

void Manage()                                            // once per new H1 candle
{
   int s = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
   double sl = PositionGetDouble(POSITION_SL);
   if(iTime(_Symbol, PERIOD_H1, 1) < (datetime)PositionGetInteger(POSITION_TIME) - 3600) return;
   g_best = (s > 0) ? MathMax(g_best, iHigh(_Symbol, PERIOD_H1, 1)) : MathMin(g_best, iLow(_Symbol, PERIOD_H1, 1));
   double ns = NormalizeDouble(g_best - s * g_dist, _Digits);
   if((s > 0 && ns > sl + _Point) || (s < 0 && (sl == 0 || ns < sl - _Point)))
   {
      double px = SymbolInfoDouble(_Symbol, s > 0 ? SYMBOL_BID : SYMBOL_ASK);
      double gap = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;
      if(s * (px - ns) <= gap) g_trade.PositionClose(g_ticket);
      else                     g_trade.PositionModify(g_ticket, ns, 0);
   }
}

void Half()
{
   if(!InpHalfTP1 || g_half) return;
   int s = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
   double px = SymbolInfoDouble(_Symbol, s > 0 ? SYMBOL_BID : SYMBOL_ASK);
   if(s * (px - g_tp1) < 0) return;
   double st = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), v = PositionGetDouble(POSITION_VOLUME);
   double q = MathFloor(v * 0.5 / st + 1e-9) * st;
   g_half = true;
   if(q >= SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN)) g_trade.PositionClosePartial(g_ticket, q);
}

void OnTick()
{
   bool pos = MyPosition();
   if(pos) Half();
   datetime h1 = iTime(_Symbol, PERIOD_H1, 0);
   if(h1 == 0 || h1 == g_last) return;
   MqlRates h[], all[], d[];
   int n = CopyRates(_Symbol, PERIOD_H1, 0, 600, h), na = CopyRates(_Symbol, PERIOD_D1, 0, 700, all);
   if(n < 400 || na < 270) return;                       // history still loading
   g_last = h1;
   if(pos && PositionSelectByTicket(g_ticket)) { Manage(); return; }
   ArrayResize(d, na);
   int nd = 0;
   for(int i = 0; i < na; i++)
   {
      MqlDateTime q;
      TimeToStruct(all[i].time, q);
      if(q.day_of_week != 0) { d[nd] = all[i]; nd++; }
   }
   int tr[], sg[];
   double at[];
   SigSeries(h, n, d, nd, tr, at, sg);
   int s = sg[n - 2];
   if(s == 0) return;
   if(!MQLInfoInteger(MQL_TESTER) && TimeCurrent() - h1 > 300) { Print("SMEA: signal is older than 5 minutes, no late entry"); return; }
   double dist = InpStopATR * at[n - 2], lots = Lots(dist);
   if(lots <= 0) { Print("Signal skipped: the minimum lot is too big for ", InpRiskPct, " % risk"); return; }
   double px = SymbolInfoDouble(_Symbol, s > 0 ? SYMBOL_ASK : SYMBOL_BID);
   double sl = NormalizeDouble(px - s * dist, _Digits);
   string cm = DoubleToString(dist, _Digits);
   bool ok = (s > 0) ? g_trade.Buy(lots, _Symbol, 0, sl, 0, cm) : g_trade.Sell(lots, _Symbol, 0, sl, 0, cm);
   if(!ok) Print("Order failed: ", g_trade.ResultRetcodeDescription());
}
//+------------------------------------------------------------------+

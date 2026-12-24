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

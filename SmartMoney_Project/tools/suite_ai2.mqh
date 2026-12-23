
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

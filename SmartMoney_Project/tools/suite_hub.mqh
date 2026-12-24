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

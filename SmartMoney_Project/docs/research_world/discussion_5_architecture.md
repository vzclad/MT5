# Discussion 5: final overall-signal architecture (system architect / ML engineer)

Date: 2026-11-30. Inputs: research_world 02-08 (01_academic_evidence.md, FINAL_proven_methods.md and discussions 1-3 appeared while this was being finalised and are NOT reflected here; cross-check the weights against them), research_orderflow / research_pending_orders / research_smc_ict, tools/suite_hub.mqh.
This replaces the equal-weight vote count (STRONG = >=5 buy and <=1 sell) with a **3-layer weighted score, hard vetoes, an AI gate and A+/A/B/C grades**. The code below fits the current hub (`g_hubVote[k]` in {-1,0,+1,HUB_NA}).

## 1. Design principles (taken from the evidence)
1. **Bias carries the most weight.** Time-series momentum / trend is the only grade-A directional edge (Hurst-Ooi-Pedersen 2017, Moskowitz-Ooi-Pedersen 2012; 04 §USA). ICT/SMC/patterns are C/D (04, 03 §sweep = D). Retail order-flow proxies explain same-bar moves but predict little (03 §0, grade C predictive).
2. **No setup is graded A or A+ against the bias.** An all-in counter-trend setup should come out as WAIT or C.
3. **Vetoes are hard gates, not votes.** News jump and spread risk are grade A as *risk filters* (03, 08). They block the signal. They never flip its direction.
4. **The AI may only re-weight methods inside a layer, and only after it proves an out-of-sample edge.** Honest intraday hit rates are 50-55%, with cost break-even p* ~ 55% (05 TL;DR). Until the AI beats the baseline significantly, it has zero influence.
5. **Normalise by available weight.** "No data" (HUB_NA) never counts as neutral. An explicit 0 ("looked, nothing there") does dilute.

## 2. Layers and weights
Layer budget (fixed and evidence-based; the AI cannot change it): **BIAS 0.45, SETUP 0.35, TRIGGER 0.20**.

| Method (vote) | Layer | Prior w0 | Evidence grade (source) | Effective share* |
|---|---|---|---|---|
| PROVEN EDGES (TSMOM/Donchian, trend, carry) | BIAS | **3.00** | A (04: TSMOM, 110 y, 67 mkts) | 27.0% |
| BANKS (CTA trend + DXY + opens/IB/ADR) | BIAS | **1.50** | A/B (TSMOM part; DXY corr -0.43 in 2026, 02) | 13.5% |
| SENTIMENT (retail contrarian, COT) | BIAS | **0.50** | C (slow positioning; feeder needed) | 4.5% |
| PENDING (stop pools / draw on liquidity) | SETUP | **1.25** | B (Osler stop clusters, 03 §5) | 9.7% |
| SMC (structure BOS/CHoCH) | SETUP | **1.00** | C/D (overlaps trend) | 7.8% |
| ICT (Model 1, killzones) | SETUP | **1.00** | D, killzones ~ B intraday momentum | 7.8% |
| AMD (Asia range / Judas / distribution) | SETUP | **0.75** | D (ORB-like part B) | 5.8% |
| PATTERNS (active, neckline broken) | SETUP | **0.50** | D / B-negative (Lo-Mamaysky-Wang: info, not profit) | 3.9% |
| NEWS surprise (+15 min .. +4 h after tier-1, \|z\|>=1) | TRIGGER | **1.50** | A/B (ABDV 2003 surprise continuation, 08 §2) | 8.6% |
| ORDER FLOW (tick-rule delta) | TRIGGER | **1.00** | A explanatory / C predictive on quote proxy (03) | 5.7% |
| WHALE (CVD div, VSA, VWAP) | TRIGGER | **1.00** | C (CVD proxy) / D (VSA) | 5.7% |
| RISK | veto only | - | A as a filter (06) | - |
| AI-2 (k-NN Lorentzian + triple barrier + purged CV) | meta | - | gate, see section 4 | - |

*Effective share = layer budget x w0 / (layer sum of w0) when every vote is available. Layer sums: BIAS 5.0, SETUP 4.5, TRIGGER 3.5.
**NEWS contract:** outside its post-release window the NEWS vote is **HUB_NA**, not 0, so it does not dilute the trigger layer. Inside the blackout window it raises the veto (section 3).

## 3. Hard vetoes (checked after scoring; any veto sets grade = VETO and shows no arrow)
| # | Veto | Rule | Source |
|---|---|---|---|
| V1 | NEWS BLACKOUT | tier-1 USD event (CPI, NFP, FOMC, PCE, GDP adv., Fed Chair) in **[-30 min, +15 min]**, tier-2 **[-10, +5]** | 08 §2.3 / §3 |
| V2 | RISK STOP | RISK engine `RISK_g_block`: daily loss >= personal stop (2%, below the prop limit), buffer to max-loss floor < 2R, open heat >= max, or N consecutive losses (cool-down) | 06 |
| V3 | COST | `spread / (InpAIATR*ATR) > 0.20` means p* = 0.5 + s/(2*barrier) > 0.60, which is unreachable. Also covers rollover and spread blowouts. | 05 §1, 03 §spread (A) |
| V4 | DATA | BIAS layer has no data (PROVEN and BANKS both HUB_NA): grade capped at B, not a full veto | - |

## 4. AI layer: when and how it may adjust weights
- **Validation:** AI-2 (and the current LR) is scored **only on purged walk-forward test folds** (>= 6 folds, embargo = horizon H). Labels are triple-barrier with TP = ATR + spread and the same-bar double touch counted as a loss.
- **Test calls are thinned** to at most 1 per H bars (overlap gives N_eff ~ N/H, 05 §2). Use k = hits, n = calls.
- **Baseline** `p0 = max(0.5, majority base rate, hub-score hit rate on the same test bars (|S|>=0.30), p*)`. The AI has to beat the hand-weighted hub and costs, not only a coin flip.
- **Gate (one-sided binomial, normal approximation):** `z = (k - n*p0) / sqrt(n*p0*(1-p0))`. **Proven if z >= 1.645 (p < 0.05) AND n >= 30 AND hit > p0 in >= 2/3 of folds.** Display p = 1 - Phi(z). For "A+ upgrades" a stricter z >= 2.33 is advisable (multiple configs tried, Harvey-Liu-Zhu hurdle).
- **If proven:**
  1. Per-method multipliers from OOS test data only, with shrinkage: `m_k = clamp(1 + 10*(hits_k - 0.5*n_k)/(n_k + 50), 0.5, 1.5)` and `w_k = w0_k * m_k`. Example: 55% on 200 gives m = 1.40; 45% on 200 gives m = 0.60.
  2. The AI vote (|P-0.5| >= InpAIMinEdge and P > p*) can upgrade B to A when the bias is not against it, and caps the grade at B when it disagrees.
- **If not proven:** `w_k = w0_k`. The AI is shown only as information ("AI 53% - no proven edge, p=0.31"). Recompute on retrain only (new day or every 500 bars), never per tick.
- The AI can never change the layer budget, never override a veto, and never create a signal against the bias.

## 5. Grades and top bar
Let `d = sign(S)`, `a = |S|`, `b = d*L_bias`, `s = d*L_setup`, `t = d*L_trig`, and `cov` = available weight / total weight.

| Grade | Rule (all must hold) | Old overall code | Suggested size |
|---|---|---|---|
| **A+** | a >= 0.60, b >= 0.50, s > 0, t > 0, cov >= 0.70, (AI proven and agrees) or a >= 0.70; never if a proven AI disagrees | +-2 STRONG | 1.0R |
| **A** | a >= 0.45, b >= 0.34, s >= 0, cov >= 0.60 (or B upgraded by a proven, agreeing AI) | +-2 STRONG | 0.75R |
| **B** | a >= 0.30, b >= 0 | +-1 | 0.5R |
| **C** | a >= 0.15 (includes counter-bias) | 0, "watch" | 0 |
| WAIT | a < 0.15 | 0 | 0 |
| VETO | V1-V3 | 0 | 0 |

R = base risk (0.5% equity by default), then scaled by the RISK engine's drawdown cushion (Grossman-Zhou, 06).
**Hysteresis:** the grade is evaluated on closed bars only. A grade is kept until a falls 0.05 below its entry threshold, which stops flicker.
**Top bar** (one line):
`A+ BUY ▲ +0.72 | BIAS ▲+1.00  SETUP ▲+0.55  TRIG ▲+0.50 | AI 57% ✓ p=0.01 | 1.0R | NFP in 2h10m`
Under a veto: `NEWS BLACKOUT - NFP 08:30 (resume 08:45)` (amber), `RISK STOP - day -2.1% / -2.0%` (red), `COST - spread 24% of barrier` (grey).
Colours: A+ C'0,160,90' / C'210,30,30'; A C'0,120,80' / C'170,45,45'; B C'0,90,75' / C'130,55,55'; C and WAIT C'85,85,95'; VETO C'190,130,0'.
The tooltip keeps the old count ("buy 6 | sell 1 | 9 methods") for comparison.
**Self-check:** log grade, S and the 3 layer scores per bar with the triple-barrier outcome. The AI panel shows OOS hit rate per grade. If A+ <= A <= B is not monotonic, show "grades not validated".

## 6. MQL5 (drop into suite_hub.mqh; ~60 lines)
Indices: put NEWS and PROVEN at 9 and 10 (HUB_NM = 11). **Caution:** today `g_hubActive == 9` means the AI LEARN tab (see Hub_Active / Hub_Click), so move AI LEARN to `HUB_NM`.
Required engine globals: `bool NEWS_g_blackout; string NEWS_g_why; bool RISK_g_block; string RISK_g_why;` plus the AI-2 globals `bool g_ai2Proven; int g_ai2Vote; double g_ai2Pv, g_ai2M[HUB_NM];`.
```mql5
#define LB 0   // BIAS
#define LS 1   // SETUP
#define LT 2   // TRIGGER
input double InpHubMaxSprATR = 0.20;   // COST veto: spread / outcome barrier
//                        SMC ICT AMD PAT FLOW PEND WHALE SENT BANKS NEWS PROVEN
int    g_hubLayer[HUB_NM] = {LS, LS, LS, LS, LT,  LS,  LT,   LB,  LB,   LT,  LB};
double g_hubW0[HUB_NM]    = {1.0,1.0,0.75,0.5,1.0,1.25,1.0, 0.5, 1.5,  1.5, 3.0};
double g_hubW[HUB_NM], g_hubL[3], g_hubS = 0, g_hubCov = 0;
double g_layerW[3] = {0.45, 0.35, 0.20};
int    g_hubGrade = 0, g_hubDir = 0, g_hubVeto = 0;   // grade: 4 A+,3 A,2 B,1 C,0 WAIT,-1 VETO
string g_hubVetoWhy = "";

double Hub_Phi(double z) { double t = 1.0 / (1.0 + 0.2316419 * MathAbs(z)), d = 0.3989423 * MathExp(-z * z / 2);
   double p = d * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))));
   return z > 0 ? 1 - p : p; }
bool Hub_AIProven(int k, int n, double p0, int foldsWon, int folds, double &pv)
{  if(n < 30 || folds < 4) { pv = 1; return false; }
   double z = (k - n * p0) / MathSqrt(n * p0 * (1 - p0)); pv = 1 - Hub_Phi(z);
   return z >= 1.645 && 3 * foldsWon >= 2 * folds; }
double Hub_Mult(int hits, int n) { return MathMax(0.5, MathMin(1.5, 1 + 10.0 * (hits - 0.5 * n) / (n + 50.0))); }

void Hub_Score()
{
   double num[3] = {0,0,0}, den[3] = {0,0,0}, wAll = 0, wAv = 0;
   for(int k = 0; k < HUB_NM; k++)
   {
      g_hubW[k] = g_hubW0[k] * (g_ai2Proven ? g_ai2M[k] : 1.0);
      wAll += g_hubW[k];
      if(g_hubVote[k] == HUB_NA) continue;
      int j = g_hubLayer[k];
      num[j] += g_hubW[k] * g_hubVote[k]; den[j] += g_hubW[k]; wAv += g_hubW[k];
   }
   double s = 0, lw = 0;
   for(int j = 0; j < 3; j++)
   {  g_hubL[j] = den[j] > 0 ? num[j] / den[j] : 0.0;
      if(den[j] > 0) { s += g_layerW[j] * g_hubL[j]; lw += g_layerW[j]; } }
   g_hubS   = lw > 0 ? s / lw : 0.0;          // S in [-1,+1]
   g_hubCov = wAll > 0 ? wAv / wAll : 0.0;
}

int Hub_Veto(string &why)
{
   if(NEWS_g_blackout) { why = "NEWS BLACKOUT " + NEWS_g_why; return 1; }
   if(RISK_g_block)    { why = "RISK STOP " + RISK_g_why;     return 2; }
   double atr = SMC_g_atr[SMC_g_total - 2] * InpAIATR;
   double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(atr > 0 && spr / atr > InpHubMaxSprATR) { why = StringFormat("COST spread %.0f%% of barrier", 100 * spr / atr); return 3; }
   return 0;
}

void Hub_Grade()
{
   Hub_Score();
   int d = g_hubS > 0 ? 1 : (g_hubS < 0 ? -1 : 0);
   double a = MathAbs(g_hubS), b = d * g_hubL[LB], st = d * g_hubL[LS], tr = d * g_hubL[LT];
   int g = 0;
   if(d != 0)
   {
      if(a >= 0.15) g = 1;
      if(a >= 0.30 && b >= 0) g = 2;
      if(a >= 0.45 && b >= 0.34 && st >= 0 && g_hubCov >= 0.60) g = 3;
      if(a >= 0.60 && b >= 0.50 && st > 0 && tr > 0 && g_hubCov >= 0.70) g = 4;
   }
   bool aiOn = g_ai2Proven && g_ai2Vote != HUB_NA && d != 0;
   if(aiOn && g_ai2Vote == -d)                   g = MathMin(g, 2);   // proven AI disagrees
   else if(aiOn && g_ai2Vote == d && g == 2 && b > 0) g = 3;          // proven AI agrees: B -> A
   if(g == 4 && !(aiOn && g_ai2Vote == d) && a < 0.70) g = 3;         // A+ without AI needs a >= 0.70
   if(g_hubVote[8] == HUB_NA && g_hubVote[10] == HUB_NA) g = MathMin(g, 2); // V4 no bias data
   g_hubVeto = Hub_Veto(g_hubVetoWhy);
   if(g_hubVeto != 0) g = -1;
   g_hubGrade = g; g_hubDir = d;
   g_hubOverall = (g >= 3) ? 2 * d : (g == 2 ? d : 0);               // old STRONG/BUY/SELL text keeps working
}
```
Call `Hub_Grade()` at the end of `Hub_Compute()`, after the buy/sell counts, which are kept for the tooltip. Hysteresis: store the previous grade, and when `a` is within 0.05 below the previous grade's threshold, keep the previous grade.

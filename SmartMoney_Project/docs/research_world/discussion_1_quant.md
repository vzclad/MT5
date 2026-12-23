# Discussion 1 - Strict quant / skeptic view: what should vote, and how much

Panel member 1 of 5. Basis: research files 01-08 in this folder plus `research_smc_ict.md`, `research_orderflow.md`, `research_pending_orders.md`. Evidence ladder: peer-reviewed (multi-market, out-of-sample, after costs) > official data > reproducible practitioner backtests > folklore. A method's weight is set by its evidence **at the horizon and on the instrument it is used for** (single XAUUSD/FX pair, intraday-to-daily bars, retail CFD costs), not by its popularity.

Grades: **A** = several peer-reviewed studies, multi-market, survives costs and out-of-sample. **B** = peer-reviewed but narrow (one market, pre-cost, or supports the mechanism, not the retail rule). **C** = practitioner backtests with reproducible rules, or academic evidence only for a close cousin. **D** = folklore, non-falsifiable, or negative tests.

Weight = multiplier on that method's vote (-1/0/+1) in the overall score. **0 = display only.** "Gate" = may block or scale trades but never adds direction.

---

## (a) Method table: grade and recommended weight

### Trend / proven edges (one factor family: cap the family at 2.0 in total)

| Method | Grade | Weight | Reason |
|---|---|---|---|
| Time-series momentum (sign of 3-12 month vol-scaled return) | A (diversified portfolios); B on gold alone | **1.0** | Moskowitz-Ooi-Pedersen 2012, Hurst-Ooi-Pedersen 2017. The evidence is monthly and portfolio-level. On a single instrument at M5-H1 it is a slow bias, not an entry trigger. |
| Donchian 55/20 breakout | A for the TSMOM family; the rule itself is B/C | **0.5** | Same factor as TSMOM (correlation of signs is high). Only the share left inside the family cap. |
| SMA200 filter | B; decayed in FX majors (Neely-Weller-Ulrich 2009; Menkhoff-Taylor 2007) | **0.5** | Same factor again. Useful as a regime flag, weak as an independent vote. |
| CTA trend proxy (BANKS) | C (it is a model of others' TSMOM) | **0** | Duplicate of TSMOM. Display the estimated CTA positioning, do not vote it again. |
| SMC market structure (BOS/CHoCH on confirmed swings) | C as short-term momentum, D as "SMC" | **0.5** | Mechanical swing-trend only, closed bar, swings confirmed with their right-hand lag (no repaint). Forward-return log required. |
| Carry (swap/rate differential) | A for diversified FX portfolios (with crash risk); C for one pair | **0.5 FX on D1+ / 0 gold and intraday** | Near-constant sign on one chart, so on intraday bars it acts as a permanent bias that inflates the count. Gold carry is a financing cost, not a premium signal. |
| Volatility regime (ATR / realized-vol percentile) | A as a risk tool (vol clustering; Moreira-Muir 2017 vol-managed portfolios) | **0 (gate / size scaler)** | Predicts the size of moves, not their sign. |

### Session / time / news

| Method | Grade | Weight | Reason |
|---|---|---|---|
| ICT sessions / killzones | B for volatility timing, D for direction | **0 (gate)** | The U/W intraday volatility pattern is robust. "Judas swing" direction is not. |
| Initial Balance / opening-range breakout | B (intraday momentum, Gao-Han-Li-Zhou 2018 on equities; Crabel) | **0.5** | Only as a mechanical ORB rule with costs. Otherwise IB is a level (0). |
| Fixes (WM/R 4pm, LBMA 10:30/15:00), month-end | B (Krohn-Mueller-Whelan: USD up into fixes, down after; Melvin-Prins month-end) | **0 (flag), 0.5 for USD pairs inside the fix window only** | Small edge that costs eat. Gold fix-era abnormal moves (Caminschi-Heaney 2014) are pre-2015 reform. |
| News blackout (T-30 to T+15, FOMC T+90) | A as a risk gate (ABDV 2003; Chaboud et al.; Kurov et al. 2019) | **Gate / veto, never a vote** | Spreads and slippage peak at release; zero-surprise releases still whipsaw. |
| News surprise (standardized actual - forecast) | B (ABDV 2003; Christie-David 2000 for gold) | **0.5, decaying to 0 by 4 h** | The jump is priced in seconds, before a bar closes. What remains for a retail bar is a small, decaying continuation (Evans-Lyons 2008). |
| Monthly seasonality | D / W (unstable across samples) | **0** | Heatmap with t-stats only. |
| Intraday gold seasonality (overnight up, day down; Blose et al. 2018) | B (one asset) | **0** | Info line; test before promoting. |
| ADR (range used vs average) | C | **0 (gate)** | A volatility-exhaustion filter and TP sizing aid, not a direction. |

### Levels / liquidity

| Method | Grade | Weight | Reason |
|---|---|---|---|
| Round numbers (00/50 FX; $10/$50/$100 gold) | B (Osler 2000/2003/2005, NY Fed SR125/SR150) | **0.5** | Conditional rule only: stall *before* the level, acceleration after a close *beyond* it. Must beat placebo levels. |
| Liquidity sweep of prior-day/week H/L (SMC) | B for the mechanism (same Osler stop clusters), C- as a reversal signal | **shares the 0.5 above (do not vote twice)** | Merge with round numbers into one "stop-cluster" vote. Swing-high sweeps away from round numbers are D. |
| Pivots (floor), daily/weekly/monthly opens | C/D (Osler 2000: published S/R beats random levels, but the effect is small) | **0** | Levels for the chart, not votes. |
| Pending/hidden orders, liquidity heatmap (estimated, no DOM) | D (a model of where stops *might* sit) | **0** | Without a real order book this is a drawing of assumptions, and it is partly built from the same wicks the sweep vote uses. |
| Order blocks | D | **0** | No independent test. Broker blog: 43% bounce rate, no costs disclosed. |
| Fair value gaps | D | **0** | A "mitigation rate" (65%) is not an edge; random zones also get revisited. Placebo test first. |
| OTE (62-79% retracement) | D | **0** | Fibonacci zones have no peer-reviewed support. |
| ICT Model 1 / Silver Bullet | D | **0** | Discretionary narrative; no independent out-of-sample test. |
| SMT divergence | D (lead-lag/cointegration is a distant C cousin) | **0** | Display only. |
| AMD / Power of 3 | D (non-falsifiable as usually stated) | **0** | Context text only. |
| Chart patterns (H&S, triangles, double tops) | C/D (Lo-Mamaysky-Wang 2000: information, not profit; Osler-Chang 1995: H&S profitable for 2 of 6 USD pairs and dominated by simple rules) | **0** | Tag and log forward returns. |
| Candlestick patterns | B-negative (no value after bootstrap and costs) | **0** | Tag only, at a level. |

### Flow / volume / positioning

| Method | Grade | Weight | Reason |
|---|---|---|---|
| Order flow: tick-rule delta on quote changes | B for the mechanism (Evans-Lyons 2002; Cont-Kukanov-Stoikov 2014, same-bar), C- as a forecast on CFD quotes | **0.5** | MT5 CFD has no aggressor side; the tick rule on mid-quotes classifies quote moves with unknown accuracy. One vote for the whole flow family. |
| CVD (cumulative delta) | Same as above | **0** | Same input as the tick-rule delta; voting both is double counting. |
| Whale: VSA / Wyckoff | D | **0** | Tick volume only; no peer-reviewed test. |
| Whale: VWAP | C (an execution benchmark, not a forecast) | **0** | Level only; price-vs-VWAP is another short-term trend vote already counted. |
| Whale: OBV / A-D / Chaikin / absorption | D/C on tick volume | **0** | Derived from the same tick volume and tick rule. |
| Retail sentiment, contrarian | C (practitioner evidence; single-broker samples) | **0.5 with real data (Myfxbook/OANDA) at extremes beyond 70/30; 0 if estimated** | Measures one broker's clients only. |
| COT (managed-money index, 3-year percentile) | B/C (positioning extremes, M in file 02) | **0.5 on D1+ at extremes (>90 or <10 percentile); 0 intraday** | Weekly data with a 3-day lag; meaningless on M5-H1 bars. |
| DXY | B as contemporaneous co-movement (daily corr. -0.31 since 1990, -0.43 in 2026) | **0** | Same-bar co-movement is not a forecast; voting it means voting a mirror of the gold candle. Use as a regime/divergence display. |

### Meta layers

| Method | Grade | Weight | Reason |
|---|---|---|---|
| AI: logistic regression + k-NN on the votes | C until it passes the checklist in file 05 | **0 inside the vote** | It is a function of the votes, so putting it in the vote counts every input twice. It may *replace* the vote only if purged walk-forward shows it beats the equal-weight and best-single-method baselines after costs (see risk 2). |
| RISK (sizing, Kelly ceiling, risk of ruin) | A as math (fixed-fractional; MacLean-Thorp-Ziemba 2010) | **0 (not a signal)** | Controls size, never direction. |

**Resulting effective vote:** trend family 2.0 (TSMOM 1.0 + Donchian 0.5 + SMA200 0.5) + SMC structure 0.5 + ORB/IB 0.5 + stop-cluster 0.5 + order flow 0.5 + news surprise 0.5 (windowed) + COT 0.5 (D1+) + retail sentiment 0.5 (real data) + carry 0.5 (FX D1+) + fix 0.5 (USD pairs, window). At most about 6 points of weight, of which a third is the one A-grade factor. Everything else is display, gate, or size.

---

## (b) Methods that must NOT vote (display only or gate)

- **Display only (D grade or duplicate):** order blocks, FVG, OTE, ICT Model 1, Silver Bullet, SMT, AMD/Power of 3, chart patterns, candlesticks, VSA/Wyckoff, OBV/A-D/Chaikin, VWAP, CVD (duplicate of delta), estimated pending/hidden orders and the liquidity heatmap, pivots, opens, monthly seasonality, CTA proxy (duplicate of TSMOM), DXY (contemporaneous).
- **Gate / scaler only (they predict size, not sign):** news blackout, sessions/killzones, ADR, volatility regime, spread-stress filter, RISK module.
- **Meta layer, never a peer of its own inputs:** the AI score.

---

## (c) Required honesty labels (shown in the panel, not hidden in a manual)

1. **Grade tag on every method row:** `[A]`, `[B]`, `[C]`, `[D - unverified folklore, no independent out-of-sample test]`.
2. **Order flow, CVD, Whale:** "Tick volume and tick-rule delta are quote-activity proxies on a CFD feed, not real buy/sell volume."
3. **Heatmap / pending / hidden orders:** "ESTIMATED from price and wicks. No real order book is available on this account."
4. **Score:** "The score is a weighted count of agreeing methods, not a probability. 7/10 agree does NOT mean a 70% win chance." Show a calibrated probability only once out-of-fold calibration exists.
5. **AI panel:** "Walk-forward out-of-sample accuracy, after costs, mean ± sd over K purged folds (n = ...). Break-even for this symbol/timeframe = p* = 0.5 + cost/(2·ATR) (about 55% on gold M5). Above 60% is most likely a bug or leakage."
6. **Any win rate or expectancy:** show n and a 95% confidence interval (Wilson); hide below n = 100 resolved trades, or label "too few trades".
7. **Proven edges:** "Evidence is for diversified portfolios at monthly horizons. On one symbol at intraday horizons the effect is much smaller and can be negative after costs."
8. **COT:** "Weekly; positions as of Tuesday, released Friday." **Retail sentiment:** "One broker's clients only."
9. **News:** "Spreads widen and fills slip around releases; surprise direction is not a guaranteed continuation."
10. **RISK / Kelly:** "Kelly is a ceiling computed from an estimated edge; estimation error makes full Kelly dangerous."
11. **Global:** "Backtest ≠ live. Not financial advice."

---

## (d) The 5 biggest statistical risks in the current design, and fixes

### 1. Double counting in an equal-weight vote (effective N far below the count)
Trend appears 5-6 times (SMC structure, CTA trend, TSMOM, SMA200, Donchian, VWAP side). Flow appears 4-5 times (tick-rule delta, CVD, OBV/A-D, VSA, absorption). Stop clusters appear 3-4 times (sweeps, heatmap, round numbers, stop runs). An equal-weight count of ~30 correlated votes behaves like about 4-6 independent bets, so "high agreement" mostly means "trend is up", stated five times.
**Fix:** group methods into factor families with a weight cap (table above). Log the vote matrix and show the effective number of independent votes, `N_eff = (Σλ)² / Σλ²` from the eigenvalues of the vote correlation matrix. Weight by evidence grade first and by rolling out-of-sample information coefficient second; never by in-sample fit.

### 2. Leakage and repainting (backtest looks better than live)
Sources: fractal/ZigZag swings that need right-hand bars; FVG/OB defined after the fact; pivots or opens computed with the current, unfinished period; heatmap built from wicks that include the current bar; DXY same-bar co-movement; ML labels that look 12 bars ahead under a single 70/30 split without purge; k-NN neighbours whose labels were not yet resolved; the AI layer voting alongside its own inputs.
**Fix:** closed-bar only. A bar-by-bar replay test that recomputes every vote from `rates[0..t]` and asserts equality with the stored vote. Triple-barrier labels carrying t1, purge plus an embargo of at least 12 bars, 6-10 walk-forward folds. The AI may replace the vote only if it beats the equal-weight vote and the best single method on purged out-of-sample log-loss and on EV after costs, plus a block-permutation test (blocks of 12, 200 repeats).

### 3. Multiple testing and data snooping
About 35 methods × parameters × timeframes × symbols, all inspected on the same history. The best combination's backtest is biased upward (Sullivan-Timmermann-White 1999 killed most classic rule results after the correction; Park-Irwin 2007).
**Fix:** use literature defaults (55/20 Donchian, 12-month TSMOM, 00/50 levels) instead of tuning. Keep a trial log; report the Deflated Sharpe ratio and PBO (CSCV) for the finalist; use White's Reality Check or Hansen's SPA when sweeping parameters. Keep an untouched final hold-out (for example the last 12 months) that is evaluated once. Every module must beat a random-entry baseline with identical exits, and level-based modules must beat placebo levels.

### 4. Costs and horizon mismatch
The strongest evidence (TSMOM, carry, COT) is monthly or weekly and portfolio-level; the suite trades a single symbol on M5-H1. With gold spread plus slippage at about 10% of an M5 ATR, break-even accuracy is about 55%. An equal-weight vote ignores both facts, so a "52% correct" consensus is a losing signal.
**Fix:** tag each method with its evidence horizon and let it vote only on timeframes at or near that horizon (TSMOM, COT and carry as a D1+ bias; flow and ORB intraday). Use cost-aware labels (TP = ATR + spread). Act only when the calibrated probability exceeds p*. Report expectancy after spread, commission and swap, never raw accuracy.

### 5. Non-stationarity, regime breaks and small effective samples
Documented decay: FX moving-average rules (profitable in the 1970s-80s, gone for majors by the early 1990s), the gold-real-yield relationship (correlation 84% for 2005-21, about 3-7% since 2022), the pre-FOMC drift, unstable monthly seasonality. With 12-bar overlapping labels N_eff is about N/12, so a two-year M5 test carries far less information than its bar count suggests.
**Fix:** rolling walk-forward with mean ± sd across folds and results split by regime (trend/range, high/low vol, pre/post 2022). A live decay monitor (CUSUM or SPRT on the rolling hit rate against p*) that automatically demotes a method to weight 0 when its rolling out-of-sample IC is ≤ 0 for a set window. Confidence intervals on every displayed statistic.

---

## Bottom line
One A-grade directional factor (trend/TSMOM, as a slow bias), a handful of B mechanisms (stop clusters at round numbers, ORB, news surprise, fix flow, positioning extremes) at half weight, and a large body of D-grade narrative (SMC/ICT entry models, VSA, heatmaps, patterns) that should be drawn on the chart but kept out of the score. The biggest improvement is not a new method: it is family caps against double counting, leak-proof validation, and cost-aware thresholds.

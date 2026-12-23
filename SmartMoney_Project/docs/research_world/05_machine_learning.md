# 05 — Machine learning for short-term FX / gold direction: what honestly works (2018–2026)

Scope: intraday (M1–H1) direction prediction on FX majors and XAUUSD, and how it applies to our MT5 learning engine. That engine is a logistic regression (LR) over per-bar votes of 9 methods (SMC, ICT, AMD, patterns, flow, liquidity, whale, premium/discount, VWAP). A label is +1 if price moves +1 ATR before −1 ATR within 12 bars, and the model is checked with one 70/30 walk-forward split. Everything recommended here can run in plain MQL5, with no Python at runtime.

Research note: TradingView and c.mql5.com could not be reached from this research session. The Lorentzian Classification details in section 5 come from the published open-source Pine v5 script as I remember it, and from its ports. Check the flagged lines against the MPL-2.0 source before porting.

---

## TL;DR

1. **Honest out-of-sample (OOS) hit rates for intraday direction are about 50–55%.** Properly validated studies often land at chance level. A 2026 walk-forward study on 5-minute Nasdaq micro futures got 50.0–50.9% accuracy against a 51.8% base rate, and permutation tests found nothing significant ([arXiv 2605.17724](https://arxiv.org/pdf/2605.17724)). Papers that claim 60–85% intraday accuracy almost always have leakage, no costs, or a single lucky split.
2. **Costs set the bar, not 50%.** With symmetric ±1 ATR barriers and a round-trip cost *s*, break-even accuracy is **p\* = 0.5 + s / (2·ATR)**. For gold on M5 with spread plus slippage of about 10% of ATR, p\* is about **55%**. A 53% model is a losing model.
3. **The biggest gains come from validation hygiene, not a fancier model.** That means purging and an embargo for the 12-bar overlapping labels, uniqueness weights, multiple walk-forward folds, calibration, and cost-aware thresholds.
4. **Meta-labelling fits our design.** The 9 methods already decide the side. The ML layer should answer "take this trade or not, and how big", not "up or down".
5. **On small, noisy tabular data, regularised linear models and shallow tree ensembles beat LSTMs and Transformers.** Our vote features are tabular. Keep LR, add ridge regularisation, and at most add a small boosted-stumps model or a k-NN as a second, decorrelated opinion.
6. **No one has independently and rigorously evaluated Lorentzian Classification.** Its on-chart "trade stats" are in-sample and ignore costs. Some derivative versions are documented to repaint. Its neighbour search and 4-bar label have quirks (section 5). Treat it as an idea source: Lorentzian distance plus spaced k-NN. Do not treat it as evidence.

---

## 1. Realistic out-of-sample accuracy

| Study / setting | Horizon | Validation | Reported OOS result | Comment |
|---|---|---|---|---|
| Mesfin 2026, MNQ futures, 5-min OHLCV, GBDT vs LSTM ([arXiv 2605.17724](https://arxiv.org/pdf/2605.17724), [IDEAS](https://ideas.repec.org/p/arx/papers/2605.17724.html)) | intraday session | expanding walk-forward, 3 OOS periods, permutation tests | GBDT 50.0–50.9%, LSTM 50.6%; base rate 51.8%; permutation p = 0.135 / 0.515 | Feature importance unstable across folds, which points to fitting noise. The best-documented "honest" result. |
| Fischer & Krauss 2018, LSTM on S&P 500 constituents ([EJOR](https://doi.org/10.1016/j.ejor.2017.11.054)) | daily, cross-sectional | rolling study periods | directional accuracy about 54% at best; edge shrank sharply after about 2010 | Large universe. The edge decayed as it was arbitraged away. |
| Gu, Kelly & Xiu 2020, trees and NNs ([RFS](https://doi.org/10.1093/rfs/hhaa009)) | monthly equities | recursive OOS | OOS R² about 0.3–0.4% for the best models | Even the "successes" have tiny R². |
| Exchange-rate predictability meta-study, 8,413 forecast errors ([JIMF 2024](https://westminsterresearch.westminster.ac.uk/download/9f7777bf298255febfadff06edf7be87af8f9b316842c4b659f263c538816396/699895/1-s2.0-S0261560624000135-main.pdf)); Rossi 2013 survey ([JEL](https://econpapers.repec.org/RePEc:aea:jeclit:v:51:y:2013:i:4:p:1063-1119)) | macro horizons | various | random walk hard to beat; "we should not expect much power" | The Meese–Rogoff puzzle still largely stands. |
| Filippou, Rapach, Taylor & Zhou, ML with 70 predictors ([WP](https://www.wu.ac.at/fileadmin/wu/d/ri/isk/VSFX_2021/Papers/Rapach_SmartCarry_07-02-2021.pdf)) | monthly FX | OOS | some predictability, mainly useful for carry timing | Working paper, monthly horizon. |
| Intraday FX LSTM / RF papers claiming 60–63% ([SciTePress 2024](https://scitepress.org/publishedPapers/2024/123867/pdf/index.html)) | intraday | unclear | 60–63% | Typical inflated result: protocol, costs and leakage controls unclear. |
| XAUUSD direction papers and theses ([Sakarya 2026, walk-forward](https://dergipark.org.tr/en/doi/10.35377/saucis...1834952), [NCI thesis 2024](https://norma.ncirl.ie/8689/1/manojcrasta.pdf), [arXiv 2410.21291](https://arxiv.org/abs/2410.21291)) | daily or intraday | mixed | mostly no robust intraday numbers | Gold papers rarely give honest walk-forward intraday accuracy. Vendor EAs claim much more (unverified). |
| DeepLOB-type limit-order-book models ([DeepLOB](https://arxiv.org/pdf/1808.03668), [Briola et al.](https://arxiv.org/html/2403.09267v4)) | ticks to seconds | OOS | well above 50% on mid-price moves | Equities with a full order book. Does not carry over to retail OTC FX or CFD gold bars. The microstructure decides whether it works at all. |

**Working assumption for our suite:** a calibrated OOS hit rate of 52–56% on the bars we choose to trade is a good result. Anything above about 60% in a backtest should be treated as a bug, most likely leakage, until shown otherwise.

---

## 2. Overfitting, leakage and data snooping (why backtests lie)

- **López de Prado's failure list** ([10 reasons ML funds fail](https://www.garp.org/hubfs/Whitepapers/a1Z1W0000054x6lUAA.pdf), [Quantpedia summary](https://quantpedia.com/why-machine-learning-funds-fail/)): wrong labelling (fixed-horizon labels), non-IID samples from overlapping labels, cross-validation leakage, backtest overfitting, and inefficient sampling. In his words: "it does not matter if the backtest is a walk-forward out-of-sample" if you keep iterating until it looks good ([Oxford blog](https://blogs.law.ox.ac.uk/business-law-blog/blog/2018/03/machine-learning-funds-and-investment-malpractice)). "ML algorithms will always identify a pattern, even if there is none" ([Bloomberg](https://www.bloomberg.com/news/articles/2018-10-09/the-big-problem-with-machine-learning-algorithms)).
- **Selection bias across many trials:** the best Sharpe among N tries is biased upward. Use the **Deflated Sharpe Ratio** ([SSRN 2460551](https://papers.ssrn.com/abstract=2460551)) and the **Probability of Backtest Overfitting** via combinatorially symmetric cross-validation (CSCV) ([SSRN 2326253](https://papers.ssrn.com/abstract=2326253), [R pbo vignette](https://ftp.fau.de/cran/web/packages/pbo/vignettes/pbo.html)). Classic technical-rule evidence: after a data-snooping correction, the best rules' edge mostly disappears ([Sullivan, Timmermann & White 1999](https://doi.org/10.1111/0022-1082.00163)). For multiple testing, Harvey, Liu & Zhu suggest a t-stat hurdle of about 3 ([RFS 2016](https://doi.org/10.1093/rfs/hhv059)).
- **Leakage specific to our engine:**
  - Labels look up to 12 bars ahead. The last 12 training bars of the 70% block have labels that resolve inside the 30% test block, so information leaks across the split.
  - Features built from swing structure (SMC/ICT pivots, fractals, zigzag) are often **confirmed only N bars later**. If a vote at bar t uses a pivot that was confirmed at t+k, it is look-ahead.
  - On OHLC bars, the +1 ATR and −1 ATR barriers can both be touched **inside the same bar**, so the order of touches is unknown. Resolving this optimistically inflates accuracy. This matters a lot on gold.
  - A **single 70/30 split** is one draw. Its accuracy has a standard error of roughly √(p(1−p)/N_eff), and with 12-bar overlapping labels N_eff is about N/12, not N.
- **Costs:** win = +ATR − s, loss = −ATR − s, so EV = 2pATR − ATR − s. EV is positive only if **p > 0.5 + s/(2·ATR)**. Spread and commission dominate on M1–M5.

---

## 3. The López de Prado toolkit (Advances in Financial ML, 2018)

Book: [Wiley](https://www.wiley.com/en-us/Advances+in+Financial+Machine+Learning-p-9781119482086). Secondary implementations and explanations: [purging/embargo](https://5x5x5x5.github.io/quant-lessons/backtest/purging-embargo/), [Wikipedia: purged CV](https://en.wikipedia.org/wiki/Purged_cross-validation), [LuxAlgo](https://www.luxalgo.com/library/concept/purged-cross-validation.md), [fynance labels](https://fynance.readthedocs.io/en/latest/features.labels.html), MQL5 series ([labelling](https://www.mql5.com/en/articles/18864), [label concurrency](https://www.mql5.com/en/articles/19850), [meta-labelling RSI trades](https://www.mql5.com/en/articles/22274)).

| Method | What it is | Status in our engine | MQL5 implementability |
|---|---|---|---|
| **Triple-barrier labelling** | Upper (profit-take), lower (stop) and vertical (time) barriers, scaled by volatility. Record **t1 = first-touch time**. Label = sign of the barrier hit; if the vertical barrier is hit, use the sign of the return or a 0 / "no-trade" class. | We already have ±1 ATR / 12 bars. **t1 is not recorded, the timeout case and the same-bar double touch are not handled explicitly, and barriers are symmetric with no costs.** | Easy: one forward scan per bar in the tester. Use M1 bars (CopyRates on M1) to settle same-bar double touches, or count them as losses. |
| **Meta-labelling** ([Joubert 2022, JFDS](https://wikiless.lunar.icu/wiki/Draft:Meta-Labeling?lang=en), [Wikipedia](https://en.wikipedia.org/wiki/Meta-Labeling), [Hudson & Thames](https://hudsonthames.org/?p=3454)) | A primary model sets the **side**. A secondary binary model predicts **P(primary trade wins)** and is used to filter and size. Improves precision and F1 at some cost in recall. | Not used. The LR currently predicts direction directly from the votes. | Natural fit. The primary is the confluence of the 9 votes. The secondary is LR on context features, trained only on bars where the primary fires. |
| **Sample uniqueness weights** | Concurrency c_t = number of open labels spanning bar t. Average uniqueness of label i = mean over its lifetime of 1/c_t. Use it as the sample weight. Optional time-decay weights. | Not used. Every bar has equal weight, which overweights clustered, near-duplicate samples. | Easy: an array of counts, then weights fed into the weighted LR gradient. |
| **Purged k-fold CV + embargo** | Drop training samples whose [t0, t1] overlaps the test fold (purge). Also drop a buffer after each test fold (embargo, usually 1–2% of samples, at least one label horizon). | Single 70/30 split, no purge. | Easy: index arithmetic. Purge 12 bars before the test block, and embargo at least 12 bars after each test fold. |
| **CPCV / PBO** | Combinatorial purged CV gives many OOS paths. With CSCV you get PBO = how often the in-sample winner falls below the median OOS. | None. | Medium: an offline MQL5 script over a matrix of per-fold P&L for each config. |
| **Feature importance (MDI / MDA / SFI / clustered)** | Use OOS permutation (MDA) and single-feature importance (SFI) to avoid substitution effects. Cluster correlated features. | None. | Easy for MDA: shuffle one vote column in the test fold and measure the drop in log-loss. |
| **Bet sizing from probabilities** | z = (p − 0.5)/√(p(1−p)); size = 2Φ(z) − 1, discretised; or ECDF / sigmoid-optimised sizing ([Meyer, Barziy & Joubert 2023](https://wikiless.lunar.icu/wiki/Draft:Meta-Labeling?lang=en)). | Fixed size. | Easy: `MathCdfNormal` from `<Math\Stat\Normal.mqh>`. |
| **Fractional differentiation** | Stationary features that keep memory. | Not relevant to vote features. It would matter for raw-price features. | Medium; low priority. |

---

## 4. Which model on small data?

- **Tabular data, few thousand to tens of thousands of effective samples, low signal-to-noise:** tree ensembles and regularised linear models generally match or beat deep nets ([Grinsztajn et al. 2022](https://arxiv.org/abs/2207.08815), [Shwartz-Ziv & Armon 2022](https://arxiv.org/abs/2106.03253)). LightGBM-style GBDT dominated the M5 forecasting competition ([Makridakis et al. 2022](https://doi.org/10.1016/j.ijforecast.2021.11.013)). In the MNQ study, neither GBDT nor LSTM beat chance ([arXiv 2605.17724](https://arxiv.org/pdf/2605.17724)). Practitioner reports agree that LSTMs and Transformers overfit at about 2k samples ([dev.to](https://dev.to/nydartrading/why-we-chose-xgboost-over-lstm-for-crypto-prediction-487j)).
- **Transformers for time series:** a one-layer linear model (DLinear) beat several Transformer forecasters ([Zeng et al., AAAI 2023](https://arxiv.org/abs/2205.13504)). Transformers vs LSTMs on limit-order-book data is still an open question ([arXiv 2309.11400](https://arxiv.org/pdf/2309.11400)).
- **For us:** our 9 inputs are discrete votes in {−1, 0, +1}, so the signal is mostly **additive, plus a few interactions with regime**.
  - Regularised LR handles the additive part well.
  - Interactions can be captured with explicit vote×regime terms or with **boosted depth-1/2 stumps**. With 9 ternary features there are only 18 candidate splits per node, which is trivial to write in MQL5.
  - LSTM or Transformer: **not recommended**. The data is too small, runtime would need ONNX/Python training, and there is no evidence of an edge.
- **Calibration:** LR is close to calibrated in-sample, but it drifts out-of-sample. k-NN vote fractions and boosted scores are **not** probabilities. Use out-of-fold **Platt scaling** (a 1-D LR on the score) or **isotonic regression** (pool-adjacent-violators) ([Niculescu-Mizil & Caruana 2005](https://doi.org/10.1145/1102351.1102430)). Measure with the Brier score, log-loss and a reliability table. Calibration is what makes "trade only if p > p\*" meaningful.

---

## 5. TradingView "Machine Learning: Lorentzian Classification" (jdehorty, 2023)

Sources: original script ([TradingView WhBzgfDu](https://www.tradingview.com/script/WhBzgfDu-Machine-Learning-Lorentzian-Classification/)), derivative copies ([m97duZjW](https://in.tradingview.com/script/m97duZjW), [bnhxKtSl](https://br.tradingview.com/script/bnhxKtSl-Machine-Learning-Lorentzian-Classification/)), the Python port [advanced-ta](https://pypi.org/project/advanced-ta/0.1.4), and the MT5 open-source port ([MQL5 Market 185048](https://www.mql5.com/en/market/product/185048)). Licence: MPL-2.0. The settings below are the v5 defaults as I remember them; items marked **(verify)** should be checked against the source.

**Features** (feature count 2–5, default 5), each normalised to [0, 1]:

| # | Indicator | paramA | paramB | Normalisation |
|---|---|---|---|---|
| f1 | RSI | 14 | 1 (EMA smoothing) | rescale(EMA(RSI), 0..100 → 0..1) |
| f2 | WaveTrend | 10 (channel) | 11 (average) | hlc3 → CI → wt1 = EMA(CI, 11), wt2 = SMA(wt1, 4); normalise(wt1 − wt2) using **running historical min/max** |
| f3 | CCI | 20 | 1 | normalise(EMA(CCI)) using running historical min/max |
| f4 | ADX | 20 | 2 (unused) | rescale(ADX, 0..100 → 0..1) |
| f5 | RSI | 9 | 1 | as f1 |

**Lorentzian distance:** D(x, y) = Σ_i ln(1 + |x_i − y_i|). This is a log-damped L1 distance, so outliers and "market shocks" have less influence than under Euclidean distance.

**Training label:** each bar is labelled from the 4-bar close change: `y = src[4] < src[0] ? short : src[4] > src[0] ? long : neutral` **(verify sign and alignment)**.
- The label is computed at bar t and stored at the same array index as bar t's features. That means it describes the **trailing** 4-bar move relative to those features, not a cleanly forward return.
- There is no volatility scaling, no costs, and no barrier.
- If you port it, use our forward triple-barrier label instead.

**Neighbour search ("approximate NN with chronological spacing"):**
- Settings: k = **8** neighbours; maximum bars back = **2000**.
- Loop over the history arrays: `for i = 0 to min(maxBarsBack−1, size)` computes d = D(current, hist_i).
- A candidate is accepted only if `d >= lastDistance and i % 4` (Pine treats a non-zero remainder as true, so 3 out of every 4 bars are candidates). The accepted point's label goes into a FIFO list.
- When the list has more than k entries, `lastDistance` is reset to the distance at index round(k·3/4) and the oldest entry is shifted out.
- **Prediction = sum of the k labels** (range −8 to +8). The signal is long if the sum is > 0 and the filters pass, short if < 0, and otherwise the previous signal is held.
- **Caveats (verify):** the acceptance test keeps points that are *at least as far* as a running threshold and evicts first-in, first-out. Combined with the loop running from the start of the array, the selected set is not the k nearest neighbours in the usual sense. The 4-bar spacing is a heuristic to de-correlate overlapping labels, not a purge.

**Filters (defaults):**
- Volatility filter on: ATR(1) > ATR(10).
- Regime filter on, threshold −0.1: a slope or "trendiness" measure of ohlc4.
- ADX filter off (20), EMA(200) filter off, SMA(200) filter off.
- Nadaraya–Watson kernel filter on: rational-quadratic kernel with lookback h = 8, relative weight r = 8, regression start x = 25, Gaussian lag 2 for "smoothing" crossovers. Entries require the kernel slope to agree.

**Exits:** fixed exit after **4 bars**, or optional "dynamic" exits on kernel-slope changes or an early signal flip.

**Evaluation:**
- I found **no independent out-of-sample study**.
- The built-in "Trade Stats" table is computed on the chart's own history, so it is in-sample with respect to the settings someone tuned, and it has no spread or slippage.
- A derivative's author admits an earlier version repainted and inflated its backtest ([Lorentzian KNN update](https://cn.tradingview.com/script/6zaUr2Cy-Machine-Learning-Lorentzian-KNN-Classifier-Update)).
- Users report gaps between the indicator's signals and its backtest ([TV education post](https://www.tradingview.com/chart/BTCUSDT/6hBZwSGW-Education-Why-is-backtesting-necessary-for-trading-indicators)).
- Commercial "comparison" tools are vendor pages ([TT Backtest Compare](https://www.tradingview.com/script/X1SqFgD6-TT-Backtest-Compare/)).

**What to borrow:**
- The log-L1 (Lorentzian) distance: robust, cheap, and a good fit for bounded, normalised features.
- k-NN as a **second, structurally different model** next to LR. A memory-based model decorrelates the errors of a linear model.
- Chronological spacing or subsampling of neighbour candidates.

**What to drop:** the 4-bar trailing label, the non-standard neighbour acceptance, running min/max normalisation (its scale drifts over time; use rolling z-scores or percentile ranks), and in-sample stats.

---

## 6. Online / adaptive learning

- FX is non-stationary, and technical-rule profitability in FX has decayed over time and comes and goes (the adaptive markets view). Models need re-fitting or online updates.
- Useful designs:
  - Online SGD with an adaptive sliding window that is reset when a change test fires ([Bousbaa et al. 2023, EUR/USD](https://accedacris.ulpgc.es/bitstream/10553/123119/1/Financial%20Time%20Series%20Forecasting%3a%20A%20Data%20Stream%20Mining-Based%20System%20electronics-12-02039-v2.pdf)).
  - Detect-then-adapt: monitor the error rate and adapt on drift ([D³A, arXiv 2403.14949](https://arxiv.org/pdf/2403.14949)).
  - Pools of models for recurring regimes ([arXiv 2506.14790](https://arxiv.org/pdf/2506.14790)).
- **Delayed labels** ([arXiv 2412.08435](https://arxiv.org/pdf/2412.08435)): our label for bar t is only known at t1, up to 12 bars later. Online updates must use **only resolved labels**. Updating on bar t at bar t+1 would leak the future in the backtest.
- **Practical MQL5 pattern:**
  - Keep a ring buffer of pending samples (features, t0, t1_max).
  - On each new bar, resolve every sample whose barrier was hit or whose vertical barrier expired, and apply one weighted SGD step: w ← w − η·[(σ(wᵀx) − y)·x·u_i + λw], where u_i is the uniqueness weight.
  - Use a small η (or an exponential forgetting factor) so the half-life is a few weeks of bars.
  - Run a **Page–Hinkley / CUSUM** test on rolling log-loss against the base-rate log-loss. If it trips, cut position size or stand aside until a re-fit.

---

## 7. Regime detection

- **HMM / Markov switching:** use a 2–3 state Gaussian HMM on (returns, log ATR), or MS-GARCH volatility states (calm / turbulent / crisis), as a **gate** or a **feature** ([EUR/USD MS-GARCH with entropy gate, arXiv 2606.06190](https://arxiv.org/pdf/2606.06190), [MQL5 HMM volatility article](https://www.mql5.com/en/articles/16830), [Medium HMM regime series](https://medium.com/@pta.forwork/market-regime-detection-using-hidden-markov-models-in-quantitative-trading-part-1-214e6c77bc2e)).
- **Key pitfall:** use **filtered** (forward-only) state probabilities. Smoothed probabilities from forward–backward use the future and repaint ([TV HMM note](https://www.tradingview.com/script/oQYe77op-PSRC-Markov-Regime-1D-Chart/)).
- **Honest benchmark:** a plain trailing-volatility measure often matches or beats a 2-state HMM in practice ([practitioner note](https://pt.linkedin.com/in/thelucky16), [hybrid HMM/k-means](https://dev.to/ayratmurtazin/hybrid-ml-for-market-regime-detection-hmm-k-means-pca-in-python-4kec)). Start with:
  - the ATR percentile rank over the last N bars (e.g. ATR14 rank in a 500-bar window → low / normal / high tercile);
  - a trend-efficiency measure (Kaufman efficiency ratio or ADX);
  - session (Asia / London / NY / overlap). Gold and FX behaviour differs strongly by session.
- **How to use it:** as features, as interaction terms with the 9 votes (vote_k × high-vol flag), or with one model per regime when there is enough data. A graded size multiplier is usually better than a hard on/off switch.

---

## 8. Feature importance and robustness

- Use **OOS permutation importance (MDA):** for each fold, shuffle one vote column in the test set and record the increase in log-loss. Report mean ± standard deviation across folds.
- Our 9 methods are **heavily overlapping** (SMC, ICT, liquidity and premium/discount all use the same swing structure). Correlated features share or swap importance (substitution effects). Remedies:
  - SFI (single-feature importance), or
  - **clustered** importance: group SMC/ICT/liquidity/premium-discount as one cluster and permute the cluster together.
- **Stability test:** a feature whose LR coefficient changes **sign** between folds is noise. In the MNQ paper, unstable importances were the tell for noise fitting ([arXiv 2605.17724](https://arxiv.org/pdf/2605.17724)).
- Track the **number of configurations tried** and report a Deflated Sharpe ratio and PBO for the finalist.

---

## 9. Audit of our current engine (LR on 9 votes, ±1 ATR / 12 bars, 70/30)

| Issue | Risk | Fix |
|---|---|---|
| Overlapping 12-bar labels, no purge or embargo at the 70/30 boundary | Optimistic OOS | Purge the last 12 training bars and add an embargo of at least 12 bars |
| Single split | High variance; luck | Rolling or anchored walk-forward with 5–10 purged folds; report mean ± sd |
| Equal sample weights on overlapping labels | Overweights clustered regimes; N_eff overstated | Average-uniqueness weights |
| Timeout (no barrier hit in 12 bars) handling unclear | Biased classes | Explicit 3-way label (+1 / −1 / 0), or drop timeouts / label by sign at the vertical barrier, and record t1 |
| Same-bar double touch | Optimistic labels on gold | Resolve with M1 data, or count as the stop |
| Symmetric barriers, no costs | "52%" looks like an edge but is negative after costs | Put the spread into the barriers (TP = ATR + s), and trade only if p > p\* |
| Collinear votes, plain LR | Unstable coefficients | Standardise; L2 penalty (λ tuned on purged CV); check sign stability |
| Direction model rather than trade-quality model | Wasted capacity | Meta-labelling on primary-signal bars |
| No calibration or threshold | Can't size or abstain | Platt or isotonic fitted out-of-fold; probability thresholds; bet sizing |
| Possible pivot / structure confirmation look-ahead in the votes | Leakage, likely the biggest | Audit each method so the vote at bar t uses only data ≤ t (confirmed pivots at confirm time) |
| Static model | Decay | Periodic re-fit plus online SGD on resolved labels; drift monitor |

---

## 10. Recommended improvements (priority order, plain MQL5)

1. **Leak-proof labels and splits (triple-barrier with t1, purge and embargo, multi-fold walk-forward).**
   - For each bar store `t0, t1, label ∈ {+1, −1, 0}, ret_at_t1`. Resolve same-bar double touches with M1 `CopyRates`, or count them as losses.
   - Build K = 6–10 chronological folds. For each test fold [a, b], drop training samples with `t1 >= a && t0 <= b` and also those with `t0 ∈ (b, b+embargo]`, where embargo = max(12, 1% of N).
   - *Benefit:* removes the main source of optimistic accuracy and gives a mean ± sd estimate you can trust.
2. **Audit votes for look-ahead (pivots, fractals, zigzag, FVG confirmation).**
   - Recompute every vote in a bar-by-bar "replay" mode (each indicator only sees `rates[0..t]`) and assert it matches the stored vote; any mismatch is leakage.
   - *Benefit:* likely the largest single correction to the reported accuracy.
3. **Cost-aware target plus calibrated threshold.**
   - TP = k·ATR + spread and SL = k·ATR − spread (or keep the barriers and subtract costs in the EV).
   - Fit Platt scaling (a 1-D LR on out-of-fold logits) or isotonic (pool-adjacent-violators over sorted scores, about 30 lines).
   - Trade only if `p_cal > 0.5 + s/(2·ATR) + margin`.
   - *Benefit:* converts "accuracy" into positive expectancy. Fewer trades, higher precision.
4. **Meta-labelling.**
   - Primary = the existing confluence rule (side = sign(Σ votes) when |Σ| ≥ m).
   - Secondary = ridge LR on [9 votes × side, ATR-rank, efficiency ratio, session one-hot, spread/ATR, distance to VWAP / premium-discount], trained only on primary-signal bars, with uniqueness weights.
   - Size with `2*MathCdfNormal(z) - 1`, where z = (p − 0.5)/√(p(1−p)).
   - *Benefit:* improves precision and F1 where it matters, and gives position sizing.
5. **Uniqueness weights plus L2-regularised LR.**
   - Compute `c[t]` = number of labels spanning t and `u_i = mean(1/c[t0..t1])`.
   - Gradient step: `g = Σ u_i·(σ(w·x_i) − y_i)·x_i + λ·w`, with λ chosen by purged CV.
   - *Benefit:* stable coefficients and honest effective sample size.
6. **Regime layer (ATR-percentile, efficiency ratio, session; optional 2-state HMM with forward filtering).**
   - Regime = tercile of ATR14 rank in 500 bars × trend/range flag. Add vote×regime interaction terms, or keep separate weight vectors per regime.
   - An HMM is optional: Baum–Welch offline in an MQL5 script, then the forward recursion only at runtime.
   - *Benefit:* captures "method works only in regime X" and lets the model stand aside in hostile regimes.
7. **Second model: true k-NN with Lorentzian distance, then ensemble.**
   - Features = normalised RSI/WT/CCI/ADX (rolling-rank normalisation) plus the 9 votes.
   - Distance `Σ log(1+|Δ|)`. Exact top-k (k = 16–32) over **resolved, purged** history, using only every 4th bar as candidates; label = our triple-barrier label.
   - p_kNN = distance-weighted vote fraction, then calibrate.
   - Ensemble = average of the calibrated probabilities, or a stacked LR on [p_LR, p_kNN] fitted out-of-fold.
   - *Benefit:* a decorrelated error source. Typically small but robust ensemble gains. Keep it only if purged-CV log-loss improves.
8. **Online update plus drift kill-switch.**
   - On each bar, apply SGD steps for samples whose label just resolved (never earlier).
   - Run Page–Hinkley on rolling log-loss against the base-rate log-loss. If it trips, cut size to zero until the weekly re-fit.
   - Report Deflated Sharpe and PBO for every configuration family tried.
   - *Benefit:* adapts to non-stationarity and limits damage when the edge decays.

Not recommended: LSTM or Transformer models (too little data, ONNX dependency, no evidence of an edge), and porting Lorentzian Classification as-is (label and neighbour quirks, in-sample stats).

---

## 11. Validation checklist before trusting any number

- [ ] Each vote at bar t is reproducible from data ≤ t (replay test).
- [ ] Labels carry t1, and both purge and an embargo of at least 12 bars are applied.
- [ ] At least 6 walk-forward folds. Report accuracy, AUC, Brier score, log-loss and EV after costs, each as mean ± sd.
- [ ] Compare against the base rate, a coin flip, "best single method" and "vote majority" baselines, plus a **label-permutation test** (shuffle labels in blocks of 12 bars, 200 repeats).
- [ ] Reliability table (10 bins) for the calibrated probabilities.
- [ ] Coefficient and importance sign stability across folds.
- [ ] Number of trials logged; Deflated Sharpe and PBO for the selected config.
- [ ] Forward test on demo for at least 1–2 months before going live, with realistic spread and slippage. Gold spreads widen sharply around news and rollover.

---

## Sources

- Mesfin (2026) LSTM vs GBDT on MNQ — https://arxiv.org/pdf/2605.17724 ; https://ideas.repec.org/p/arx/papers/2605.17724.html
- Fischer & Krauss (2018) LSTM, EJOR — https://doi.org/10.1016/j.ejor.2017.11.054
- Gu, Kelly & Xiu (2020) Empirical Asset Pricing via ML, RFS — https://doi.org/10.1093/rfs/hhaa009
- Rossi (2013) Exchange Rate Predictability, JEL — https://econpapers.repec.org/RePEc:aea:jeclit:v:51:y:2013:i:4:p:1063-1119
- Exchange rate predictability: fact or fiction? (JIMF 2024) — https://westminsterresearch.westminster.ac.uk/download/9f7777bf298255febfadff06edf7be87af8f9b316842c4b659f263c538816396/699895/1-s2.0-S0261560624000135-main.pdf
- Filippou, Rapach, Taylor & Zhou, ML FX/carry — https://www.wu.ac.at/fileadmin/wu/d/ri/isk/VSFX_2021/Papers/Rapach_SmartCarry_07-02-2021.pdf
- Intraday ML/NN (SciTePress 2024) — https://scitepress.org/publishedPapers/2024/123867/pdf/index.html
- Gold direction, walk-forward (Sakarya 2026) — https://dergipark.org.tr/en/doi/10.35377/saucis...1834952 ; XAU/USD ML comparison thesis — https://norma.ncirl.ie/8689/1/manojcrasta.pdf ; Achilles gold NN — https://arxiv.org/abs/2410.21291 ; MQL5 gold overfitting blog — https://www.mql5.com/en/blogs/post/767489
- DeepLOB — https://arxiv.org/pdf/1808.03668 ; Briola, Bartolucci & Aste, Deep LOB forecasting — https://arxiv.org/html/2403.09267v4
- López de Prado, Advances in Financial ML (2018) — https://www.wiley.com/en-us/Advances+in+Financial+Machine+Learning-p-9781119482086
- López de Prado, 10 reasons ML funds fail — https://www.garp.org/hubfs/Whitepapers/a1Z1W0000054x6lUAA.pdf ; https://quantpedia.com/why-machine-learning-funds-fail/ ; https://blogs.law.ox.ac.uk/business-law-blog/blog/2018/03/machine-learning-funds-and-investment-malpractice ; https://www.bloomberg.com/news/articles/2018-10-09/the-big-problem-with-machine-learning-algorithms
- Deflated Sharpe Ratio — https://papers.ssrn.com/abstract=2460551 ; Probability of Backtest Overfitting — https://papers.ssrn.com/abstract=2326253 ; pbo R package — https://ftp.fau.de/cran/web/packages/pbo/vignettes/pbo.html
- Sullivan, Timmermann & White (1999) data snooping — https://doi.org/10.1111/0022-1082.00163 ; Harvey, Liu & Zhu (2016) — https://doi.org/10.1093/rfs/hhv059
- Purged CV / embargo — https://en.wikipedia.org/wiki/Purged_cross-validation ; https://5x5x5x5.github.io/quant-lessons/backtest/purging-embargo/ ; https://www.luxalgo.com/library/concept/purged-cross-validation.md
- Triple barrier / labels — https://www.quantt.co.uk/resources/triple-barrier-method ; https://fynance.readthedocs.io/en/latest/features.labels.html ; https://www.mql5.com/en/articles/18864 ; label concurrency — https://www.mql5.com/en/articles/19850
- Meta-labelling — https://en.wikipedia.org/wiki/Meta-Labeling ; https://wikiless.lunar.icu/wiki/Draft:Meta-Labeling?lang=en ; https://hudsonthames.org/?p=3454 ; https://www.mql5.com/en/articles/22274 ; https://5x5x5x5.github.io/quant-lessons/ml/meta-labeling/
- Tabular DL vs trees — https://arxiv.org/abs/2207.08815 ; https://arxiv.org/abs/2106.03253 ; M5 results — https://doi.org/10.1016/j.ijforecast.2021.11.013 ; Transformers effective? — https://arxiv.org/abs/2205.13504 ; Transformers vs LSTMs LOB — https://arxiv.org/pdf/2309.11400 ; XGBoost vs LSTM anecdote — https://dev.to/nydartrading/why-we-chose-xgboost-over-lstm-for-crypto-prediction-487j
- Calibration — Niculescu-Mizil & Caruana (2005) — https://doi.org/10.1145/1102351.1102430
- Lorentzian Classification — https://www.tradingview.com/script/WhBzgfDu-Machine-Learning-Lorentzian-Classification/ ; https://in.tradingview.com/script/m97duZjW ; https://br.tradingview.com/script/bnhxKtSl-Machine-Learning-Lorentzian-Classification/ ; https://pypi.org/project/advanced-ta/0.1.4 ; https://www.mql5.com/en/market/product/185048 ; repaint admission — https://cn.tradingview.com/script/6zaUr2Cy-Machine-Learning-Lorentzian-KNN-Classifier-Update ; https://www.tradingview.com/chart/BTCUSDT/6hBZwSGW-Education-Why-is-backtesting-necessary-for-trading-indicators ; https://www.tradingview.com/script/X1SqFgD6-TT-Backtest-Compare/
- Online learning / drift — https://accedacris.ulpgc.es/bitstream/10553/123119/1/Financial%20Time%20Series%20Forecasting%3a%20A%20Data%20Stream%20Mining-Based%20System%20electronics-12-02039-v2.pdf ; https://arxiv.org/pdf/2403.14949 ; https://arxiv.org/pdf/2412.08435 ; https://arxiv.org/pdf/2506.14790
- Regimes — https://arxiv.org/pdf/2606.06190 ; https://www.mql5.com/en/articles/16830 ; https://medium.com/@pta.forwork/market-regime-detection-using-hidden-markov-models-in-quantitative-trading-part-1-214e6c77bc2e ; https://www.tradingview.com/script/oQYe77op-PSRC-Markov-Regime-1D-Chart/ ; https://dev.to/ayratmurtazin/hybrid-ml-for-market-regime-detection-hmm-k-means-pca-in-python-4kec

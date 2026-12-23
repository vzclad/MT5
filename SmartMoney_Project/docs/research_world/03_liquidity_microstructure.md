# 03 - Liquidity and market microstructure signals for an MT5 CFD feed

Research date: 2026-11-30. Scope: which liquidity and microstructure measures have evidence that they *predict* (not just explain) short-horizon price moves, and how to approximate each one on a retail MT5 CFD feed. That feed has bid/ask quotes, tick volume (a count of quote updates), and a spread field per bar. It has no traded volume, no trade sign and no order-book depth.

## 0. Read this first: three caveats

1. **Most microstructure results explain moves in the same interval; they do not forecast them.** Evans-Lyons and Cont-Kukanov-Stoikov fit price change and order flow *in the same interval*. The forecasting power of lagged flow is much smaller and fades within minutes (equities) or days (FX customer flow). An indicator that "confirms" a move measured over the same bar adds no edge.
2. **The MT5 feed has no order flow.** `tick_volume` counts quote updates after the broker's own filtering. `real_volume` is usually 0 for FX/CFD. `MqlTick.flags` only carries `TICK_FLAG_BID`/`TICK_FLAG_ASK`, never `TICK_FLAG_BUY`/`SELL`, because there are no trade prints. Every "order-flow" measure below is a proxy built from quote revisions and should be graded down for that.
3. **Normalize per broker, per symbol and per time-of-day slot.** Tick counts and spreads differ a lot between brokers and have strong intraday seasonality (rollover, Asia/London/NY sessions). Raw levels are not comparable.

**Evidence grades used below:**
- **A**: replicated, peer-reviewed, shown in FX or directly applicable.
- **B**: strong peer-reviewed evidence, but it either explains same-interval moves or needs data we only proxy.
- **C**: mixed or contested evidence, or only cross-sectional.
- **D**: practitioner lore with no independent quantitative support.

---

## 1. FX order flow explains exchange rates (Evans & Lyons 2002)

- **Finding.** Daily interdealer order flow (Reuters D2000-1, May-Aug 1996) explains **R² > 60%** of daily DM/$ changes (about 40-45% for ¥/$). Price impact is about **0.5% (≈1 pfennig) per $1bn** of net dollar purchases. The model is contemporaneous. ([JPE 110(1):170-180 / NBER w7317](https://nber.org/papers/w7317), [WP pdf](https://faculty.georgetown.edu/evansm1/wpapers_files/orderflow.pdf))
- **Forecasting follow-ups.** Customer flow forecasts at 1-day to 1-month horizons (Evans & Lyons 2005, "Meese-Rogoff Redux", AER P&P). Rime, Sarno & Sojli (2010, JIE) report out-of-sample value. Menkhoff, Sarno, Schmeling & Schrimpf (2016, JF) find that flows from some customer types (asset managers) predict. Sager & Taylor (2008, JMCB, "Caveat emptor") find that commercially available flow data forecasts poorly.
- **Grade.** **A** as an explanation of FX moves. **B/C** as a predictor, and only with real dealer or customer flow, which a retail feed does not have.
- **Data needed.** Signed interdealer or customer flow (EBS/Refinitiv/bank flow). Not available in MT5.
- **MQL5 approximation.** Only the *quote-revision* proxies in §2 and §3. Do not market any MT5 indicator as "order flow". The realistic use is a cumulative signed-quote-flow line used as **regime/confirmation**, not as a forecaster.

## 2. Order Flow Imbalance (Cont, Kukanov & Stoikov 2014)

- **Finding.** Over short intervals (10 s in the paper), mid-price changes are linear in OFI, the net change in best-bid and best-ask queues. The slope is **inversely proportional to depth**. The fit is strong and stable across 50 NYSE stocks; the average R² reported is around 65%, contemporaneous. Linear OFI impact plus scaling reproduces the square-root volume impact law. ([arXiv 1011.6402](https://arxiv.org/abs/1011.6402), [J. Fin. Econometrics 12(1):47-88](https://ideas.repec.org/a/oup/jfinec/v12y2014i1p47-88..html); extension: [generalized OFI, arXiv 2112.02947](https://arxiv.org/pdf/2112.02947))
- **Predictive content.** Lagged OFI and queue imbalance carry a small but real one-step-ahead signal in limit-order-book markets. Gould & Bonart (2016) show queue imbalance predicts the next mid move for large-tick stocks. Cont, Cucuringu & Zhang (2023) find only small out-of-sample gains from lagged and cross-asset OFI. Both need depth (queue sizes).
- **Grade.** **B** for same-interval moves. **C** for prediction on our data, since there is no depth and the signal decays within seconds to minutes.
- **Data needed.** Best bid/ask prices and sizes for every book event. On MT5 CFD there are prices only. `MarketBookGet` depth is usually empty or synthetic for FX CFDs.
- **MQL5 approximation: depth-less OFI.** Set all queue sizes q=1 in the CKS formula. The per-tick event contribution becomes
  `e_n = sign(bid_n - bid_{n-1}) + sign(ask_n - ask_{n-1})`
  - Bid up or ask up (supply lifted) counts as buying pressure.
  - Bid down or ask down counts as selling pressure.
  - Sum this over a bar (or over a rolling window of ticks) and normalize by the tick count.
  ```cpp
  // Depth-less OFI for the bar starting at t0 (seconds), length sec. Defaults: M1 bars, window 20 bars.
  double DepthlessOFI(string sym, datetime t0, int sec, int &nTicks)
  {
     MqlTick tk[];
     nTicks = CopyTicksRange(sym, tk, COPY_TICKS_INFO, (ulong)t0*1000, (ulong)(t0+sec)*1000-1);
     if(nTicks < 2) return 0.0;
     double ofi = 0;
     for(int i=1;i<nTicks;i++)
        ofi += MathSign(tk[i].bid - tk[i-1].bid) + MathSign(tk[i].ask - tk[i-1].ask);
     return ofi / (2.0*(nTicks-1));          // in [-1,1]
  }
  double MathSign(double x){ return (x>0)?1.0:((x<0)?-1.0:0.0); }
  ```
  - **Defaults.** M1 aggregation. Signal = 20-bar sum of OFI, z-scored over 1,000 bars.
  - **Use as a filter.** Allow longs only if OFI_z > +1, shorts only if OFI_z < -1.
  - **Estimate the "depth" slope adaptively.** Use a rolling OLS of Δmid on OFI over 200 bars (see the λ section).

## 3. Trade classification: tick rule / Lee-Ready accuracy, and Bulk Volume Classification

- **Accuracy on real trades.**
  - Lee & Ready (1991, JF) introduced the rule.
  - Ellis, Michaely & O'Hara (2000, JFQA, Nasdaq): tick rule ≈ 77.7%, Lee-Ready ≈ 81%.
  - Carrion & Lay (Nasdaq): Lee-Ready 86.9% vs tick rule 78.6%, rising to 93.6% with millisecond timestamps. ([Financial Review summary](https://law-journals-books.vlex.com/vid/trade-signing-in-fast-855674305))
  - Easley, López de Prado & O'Hara propose **Bulk Volume Classification (BVC)**. It reports up to ~91% accuracy for informative imbalance in futures. ([Bulk classification](https://www.academia.edu/20057247/Bulk_Classification_of_Trading_Activity))
  - Chakrabarty, Pascual & Shkilko (2015, JFM) find BVC *less* accurate than the tick rule and Lee-Ready on individual equity trades. ([SSRN 2182819](https://papers.ssrn.com/abstract=2182819))
- **Why this matters on MT5.** There are no trades to classify. The tick rule applied to **mid-quote revisions** classifies quote moves, not aggressor side. Its accuracy as a buy/sell proxy is **unknown** and is likely below the 78-87% figures above. BVC on bars is the cleanest proxy available: it only needs a price change and a volume count.
- **Grade.** **B** for the method. **C** for our quote-based adaptation.
- **MQL5 approximation: BVC on tick volume.**
  ```cpp
  // BVC buy-fraction per bar: Phi(dP / sigma_dP); logistic approx of Phi (max err ~0.01)
  double Phi(double z){ return 1.0/(1.0+MathExp(-1.702*z)); }
  // rates[] series-ordered (index 0 = current). Defaults: sigmaLen=50, flowLen=20
  double BVC_Imbalance(const MqlRates &r[], int shift, int sigmaLen=50, int flowLen=20)
  {
     double s=0, s2=0;
     for(int k=shift;k<shift+sigmaLen;k++){ double d=r[k].close-r[k+1].close; s+=d; s2+=d*d; }
     double sd = MathSqrt(MathMax(s2/sigmaLen-(s/sigmaLen)*(s/sigmaLen),1e-12));
     double net=0, tot=0;
     for(int k=shift;k<shift+flowLen;k++){
        double v=(double)r[k].tick_volume, b=Phi((r[k].close-r[k+1].close)/sd);
        net += v*(2*b-1); tot += v;
     }
     return (tot>0)? net/tot : 0.0;          // signed imbalance in [-1,1]
  }
  ```
  - **Defaults.** M1-M5 bars, σ window 50 bars, flow window 20 bars.
  - **Treat the output as an activity-weighted momentum measure.** It is mechanically related to returns, so never test it as "predictive" on the same bars it was computed on.

## 4. Kyle's λ and Amihud illiquidity

- **Theory and evidence.** Kyle (1985): λ = price impact per unit of signed flow. Amihud (2002, JFM 5:31-56): ILLIQ = mean(|r| / volume). Expected illiquidity predicts higher expected equity returns, which is a cross-sectional, monthly result. In FX, price-impact measures share strong commonality and carry a liquidity-risk premium (carry trades load on it). See Mancini, Ranaldo & Wrampelmeyer (2013, JF 68(5)) and Karnaukh, Ranaldo & Söderlind (2015, RFS 28(11)). In the latter, FX liquidity worsens with funding constraints and global risk, and commonality rises in volatile markets. ([SSRN](https://papers.ssrn.com/abstract=2329738), [VoxEU summary](https://www.cepr.org/voxeu/columns/dark-side-foreign-exchange-liquidity))
- **Short-horizon link.** Short-term reversals are largely compensation for supplying liquidity, and they are larger when liquidity "evaporates" (Nagel 2012, RFS, "Evaporating Liquidity"). High λ/ILLIQ therefore points to **larger, more mean-reverting moves**. It does not give direction.
- **Grade.** **B** as a liquidity-state and regime variable. **C** as a directional short-term predictor.
- **Data needed.** Signed volume (λ) or volume (Amihud). Proxy both with tick volume and BVC/OFI flow.
- **MQL5 approximation.**
  - **Tick-Amihud.** `ILLIQ_t = |ln(C_t/C_{t-1})| / max(tick_volume_t,1) * 1e6`. Smooth with an EMA(20) and z-score against the same intraday slot over the last 20 days.
  - **Rolling λ.** Run OLS over 200 M1 bars: `Δmid_t = a + λ·Flow_t + ε`, where Flow is BVC-signed tick volume or depth-less OFI × ticks.
  - **Defaults.** Flag "thin" when ILLIQ_z > 2 or λ_z > 2. In that state, widen stops/targets and favor fading over breakouts (per Nagel). A falling λ t-stat means flow no longer moves price, which suggests absorption.

## 5. VPIN (Easley, López de Prado & O'Hara 2012) and its critics

- **Claim.** VPIN measures "flow toxicity": volume-bucketed |V_buy − V_sell|/V with BVC signing. It was reported to rise ahead of the 6 May 2010 flash crash. (RFS 25(5):1457-1493)
- **Critique.** Andersen & Bondarenko (2014, JFM 17:1-46; follow-up in Review of Finance) make three points:
  - VPIN reached its **all-time high only after** the crash.
  - It is a poor volatility predictor once you control for volume and volatility.
  - Its apparent predictive content comes from a **mechanical relation with trading intensity**, and results depend on implementation choices such as the classification method and bucket size.

  The original authors replied (JFM 17:47-52), and Andersen grants that a careful implementation lines up better. Pöppe et al. (2016, JBF) show VPIN is sensitive to the choice of classification algorithm. ([Kellogg summary](https://insight.kellogg.northwestern.edu/article/the_trouble_with_vpin), [IDEAS](https://ideas.repec.org/a/eee/finmar/v17y2014icp1-46.html), [EHO comment](https://papers.ssrn.com/abstract=2062450), [CREATES WP](https://repec.econ.au.dk/repec/creates/rp/13/rp13_42.pdf))
- **Grade.** **C-** (contested). On a tick-volume proxy it collapses toward "recent volume × |return| intensity".
- **MQL5 approximation (research only).**
  - Bucket size = average daily tick volume / 50.
  - Fill buckets sequentially from M1 bars and split each with the BVC buy-fraction.
  - VPIN = mean over the last **n = 50** buckets of |Vb − Vs|/V_bucket.
  - Flag when VPIN's empirical CDF (rolling 250 days) is above **0.9**.
- **Gate before adopting.** It must beat a simple realized-volatility + tick-volume-z benchmark out of sample. Otherwise do not add it.

## 6. Stop-loss cascades, round numbers, support/resistance (Osler 2000, 2003, 2005)

- **Findings.**
  - The data are about 9,700 actual stop-loss and take-profit orders at a large dealing bank (1999-2000).
  - **Take-profit orders cluster at round numbers (…00, then …50).** Rates **reverse more often** on reaching them.
  - **Stop-loss buys cluster just above** round numbers and **stop-loss sells just below**. Trends **accelerate** after the rate crosses these levels.
  - The price response to stop-loss clusters is larger than to take-profit clusters, and stops are triggered in **waves (cascades)**.
  - Osler & Savaser estimate that price-contingent trading can explain **over half of the excess kurtosis** of FX returns.
  - Earlier: published support/resistance levels predicted intraday trend interruptions better than arbitrary levels (Osler 2000, FRBNY EPR).
- **Sources.** [JF 58(5):1791-1819 / SR125](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr125.pdf), [JIMF 2005 / SR150](https://www.newyorkfed.org/research/staff_reports/sr150.html), [Osler-Savaser WP](https://www.brandeis.edu/economics/RePEc/brd/doc/Brandeis_WP04.pdf)
- **Grade.** **B**: peer-reviewed and FX-specific, but one bank's order book and an old sample. The effect is on *frequency and speed*, not a large return edge. It is the best-founded piece of the "liquidity pool" idea.
- **Data needed.** Price only. This is fully implementable on MT5.
- **MQL5 approximation.**
  - Level grid: `L = MathRound(price/step)*step` with **step = 100 pips (big figure)**, plus a second-tier grid at **50 pips**. For JPY pairs step = 1.00; for XAUUSD use 10.0 / 5.0.
  - **Reversal-zone feature.** The price is approaching L in the direction of the prevailing 60-min trend and is within **3 pips** of L. This raises the probability of a stall or reversal (take-profit cluster).
  - **Cascade feature.** The price closes **≥ 5 pips beyond** L. Expect acceleration over the next **15-30 min**. Confirm with tick-volume z > 1.5 and spread ratio < 2 (a real breakout, not thin-market noise).
  - **Mandatory test.** Compare conditional returns at round levels against **placebo levels** offset by ±23 or ±37 pips.

## 7. "Draw on liquidity", stop runs, sweeps, liquidity voids / FVGs

- **Evidence.**
  - No peer-reviewed study tests ICT-style "draw on liquidity", "liquidity sweep" or "fair value gap" rules.
  - The closest academic support:
    - Osler: stops do cluster beyond obvious levels, and crossing them accelerates price.
    - Brunnermeier & Pedersen (2005, JF, "Predatory Trading"): overshooting followed by reversal when liquidity is forced.
    - Nagel (2012): reversal premia are larger when liquidity is scarce.
  - Vendor backtests claim edges (e.g. PF 1.68 / 53% win on 1,247 sweep trades) but are not independent. ([example](https://backtrex.com/en/blog/liquidity-sweep-strategy-backtest-results))
  - The one placebo-controlled community test found **no detectable FVG advantage** over size-matched random zones: the gap was under 1 pp of hit rate and not significant in any of 14 measurements. ([TradingView placebo study](https://de.tradingview.com/script/Kbq3WncE-Fair-Value-Gap-FVG-Statistics-with-Placebo-Control/))
  - True "liquidity voids" in the academic sense are **jumps**. They cluster at scheduled macro releases and in thin hours. See Andersen, Bollerslev, Diebold & Vega (2003, AER) and Lahaye, Laurent & Neely (2011, JAE). Flash events (GBP Oct-2016, JPY Jan-2019) happened in the illiquid post-NY/early-Asia window.
- **Grade.** Sweep-reversal: **D** (C- only for the Osler-consistent version at round numbers). FVG fill: **D**. Jump/void risk at news and rollover: **A** as a risk filter.
- **MQL5 approximation (only as a hypothesis to test against placebos).**
  - **Sweep.** On M5, `high[1] > max(high[2..21])` by ≥ 1 pip, and `close[1] < max(high[2..21])` (rejection back inside). Add tick-volume z > 1.5. Then short with the target at the mid of the 20-bar range. Mirror for lows. **Placebo:** the same rule on random "levels" at the same distance from price.
  - **FVG (3-bar gap).** Bullish if `low[1] > high[3]` and the gap is ≥ 0.5×ATR(14). Measure fill probability within 50 bars against random zones of the same size.

## 8. Liquidity around the WM/R 4pm London fix and month-end

- **Findings.**
  - **Evans (2018).** Tick data on 21 currencies over about a decade show extreme volatility and **strong negative serial correlation** between pre-fix and post-fix changes (a spike then a reversal), strongest on the **last trading day of the month**. ([JBF 87:233-247 / MPRA](https://mpra.ub.uni-muenchen.de/81583/1/MPRA_paper_81583.pdf))
  - **Marsh, Panagiotou & Payne.** A small reversal one minute after the fix, in both spot and futures. ([paper](https://www.norges-bank.no/contentassets/619c8b75e1ed4ba691e8ad6a006855e6/39-panagiotou---the-wmr-fix-and-its-impact-on-currency-markets-.pdf))
  - **Melvin & Prins (2015, JFM 22:50-72).** **Month-to-date equity outperformance predicts currency depreciation into the month-end fix**, because foreign holders re-hedge equity exposure. ([IDEAS](https://ideas.repec.org/a/eee/finmar/v22y2015icp50-72.html))
  - **Krohn, Mueller & Whelan (2024, JF 79(1):541-578).** The **USD appreciates before fixes (Tokyo, London) and depreciates after**, a W-shaped daily pattern. It comes from dealers pre-hedging their inventory. Going long USD pre-fix and short post-fix earns large returns before costs. ([BoC WP 2021-48](https://www.bankofcanada.ca/wp-content/uploads/2021/10/swp2021-48.pdf))
  - The Tokyo 9:55 JST fix shows similar order imbalance and reversal (Ito & Yamada 2017, JIMF).
  - Since Feb 2015 the WMR window is 5 minutes (15:57:30-16:02:30 London), and post-2014 conduct reforms probably shrank the spikes. **Re-measure on your own feed.**
- **Grade.** **A**: multiple peer-reviewed FX studies. The calendar effect is directly usable. Net-of-spread profitability for retail is unproven.
- **MQL5 approximation.**
  - Inputs: `InpServerUTCOffsetWinter = 2`, `InpServerUTCOffsetSummer = 3` (typical EET brokers). Handle UK DST (last Sunday Mar/Oct) and US DST separately.
  - Flags:
    - `InFixWindow`: London 15:45-16:15.
    - `PreFix`: 15:00-15:57.
    - `PostFix`: 16:03-17:00.
    - `IsMonthEnd`: the next weekday falls in a new month.
    - `TokyoFix`: 00:55 UTC (9:55 JST).
  - **Month-end hedge sign.** Compute MTD(US500) minus MTD(EU50 or GER40) from the broker's index CFDs. If US equities outperformed by more than 2%, expect USD selling into the month-end fix (Melvin-Prins), and the reverse when they underperformed.
  - **Usage.**
    - Avoid opening mean-reversion or breakout trades across 15:55-16:05 London.
    - Test KMW: long USD from 15:00 to 16:00 London, short USD from 16:00 to 17:00. Report net of the actual spread.

## 9. Spread widening and volatility-of-volume as stress signals

- **Spread.**
  - FX liquidity (spreads, price impact) deteriorates with volatility, funding stress and global risk, and does so jointly across pairs (Mancini et al. 2013; Karnaukh et al. 2015).
  - Spreads widen and activity spikes around scheduled releases (Chaboud, Chernenko & Wright 2008, JEEA, on EBS).
  - On retail CFDs spreads also widen at **daily rollover** (around 17:00 NY = 21:00/22:00 UTC) and in early Asia, which is when flash events occurred.
  - Spread is a **cost/risk-state** variable. Its directional predictive value is not established.
  - The Corwin-Schultz high-low estimator is the best low-frequency FX liquidity proxy (Karnaukh et al.). On MT5 it is redundant with the quoted spread, but useful to detect **effective-cost** gaps (slippage vs quoted spread).
- **Volatility of volume.** In equities, high volatility of volume or of liquidity is priced cross-sectionally:
  - Chordia, Subrahmanyam & Anshuman (2001, JFE)
  - Pereira & Zhang (2010, JFQA)
  - Akbas, Armstrong & Petkova

  As a short-term timing signal it is only weakly documented. Activity counts are a better *clock*: returns sampled in transaction time are close to Gaussian (Ané & Geman 2000, JF). Tick count tracks traded FX volume closely: Lyons reports a 0.98 correlation, and the Marney practitioner study finds about 0.9 at hourly frequency, with broker-dependent caveats. ([Marney study](https://c.mql5.com/forextsd/forum/145/fxvolume_tick_volume_vs_real_volume_study_1.pdf))
- **MT5 spread-field caveat.** `MqlRates.spread` is integer points and, per the MQL5 Book and community tests, is most likely the **minimum** spread in the bar (some builds/brokers differ). It understates stress. Prefer recording max/avg spread from `CopyTicksRange`. ([MQL5 forum](https://mql5.com/en/forum/266519), [MQL5 Book](https://mql5.com/fr/book/applications/timeseries/timeseries_single_value))
- **Grade.** Spread state as a regime/risk filter: **A**. Tick-volume activity z: **B**. Volatility-of-volume as a predictor: **C**.
- **MQL5 approximation.**
  - **SpreadRatio.** `SpreadRatio_t = spread_t / median(spread at same 15-min slot, last 20 trading days)`. Use the bar spread only if tick-based max spread is unavailable.
    - Defaults: **block entries when SpreadRatio > 2.0**; "stress" when > 3.0 or when SpreadRatio is high on ≥ 3 majors at the same time (commonality).
  - **TickVolZ.** `TickVolZ_t = (ln tv_t − mean_slot)/sd_slot`, using 20-day slot statistics.
    - Defaults: activity burst when > 2.0; dead market when < −1.5 (avoid breakouts).
  - **VolOfVol.** `VolOfVol = stdev(ln tv, 60 bars) / mean(ln tv, 60 bars)`. High VolOfVol means unstable liquidity, so reduce size.
  - **Volume clock.** Build "tick-volume bars" every N ticks (N = average ticks per 5 min) for any OFI/λ estimation. This removes most intraday seasonality.

---

## 10. Ranked shortlist for implementation

| Rank | Measure | Grade | Role | Default MQL5 approximation |
|---|---|---|---|---|
| 1 | Spread-ratio stress filter | A (risk) | Gate / regime | Spread from ticks ÷ 20-day same-slot median; block > 2.0, stress > 3.0 or on ≥ 3 majors |
| 2 | Fix / month-end calendar flags | A | Timing / avoid / test KMW W-pattern | London 15:45-16:15 window; month-end flag; MTD US500−EU equity sign for USD direction |
| 3 | Tick-volume slot z-score + tick clock | B | Activity regime, breakout confirmation | ln(tick_vol) z vs 20-day slot; burst > 2, dead < −1.5; N-tick bars |
| 4 | Round-number (00/50) stall / cascade features | B | Directional, conditional | Within 3 pips of 00 level, so expect stall; close ≥ 5 pips beyond, so expect 15-30 min acceleration; placebo levels for testing |
| 5 | Depth-less quote OFI / BVC imbalance | B (same-bar) / C (pred.) | Confirmation filter | Σ[sign Δbid + sign Δask] per M1, 20-bar sum z-scored; or BVC with σ = 50 bars, flow = 20 bars |
| 6 | Tick-Amihud and rolling λ | B (state) / C (pred.) | Thin-market flag, favor fades | \|r\|/tickvol EMA(20) slot-z > 2; λ from 200-bar OLS of Δmid on signed flow |
| 7 | Volatility-of-volume | C | Position-size dampener | CV of ln(tick_vol) over 60 bars |
| 8 | VPIN on tick buckets | C- | Research only; must beat a vol + volume benchmark | Bucket = daily ticks/50, n = 50, CDF > 0.9 |
| 9 | Swing-high/low sweep reversal | D (C- at round numbers) | Hypothesis | 20-bar swing pierce ≥ 1 pip + close back inside + tick-z > 1.5; placebo test required |
| 10 | FVG / "liquidity void" fill | D | Do not add without a placebo-beating test | 3-bar gap ≥ 0.5 ATR; fill rate vs random zones |

## Sources (additional, not linked inline)

- Amihud (2002) [J. Financial Markets 5(1):31-56](https://doi.org/10.1016/S1386-4181(01)00024-6)
- Easley, López de Prado & O'Hara (2012) [Flow Toxicity and Liquidity in a High-Frequency World, RFS](https://doi.org/10.1093/rfs/hhs053)
- Mancini, Ranaldo & Wrampelmeyer (2013) [Liquidity in the FX market, JF](https://doi.org/10.1111/jofi.12053)
- Nagel (2012) [Evaporating Liquidity, RFS](https://doi.org/10.1093/rfs/hhs066)
- Gould & Bonart (2016) [Queue imbalance as a one-tick-ahead price predictor, arXiv 1512.03492](https://arxiv.org/abs/1512.03492)
- Cont, Cucuringu & Zhang (2023) [Cross-impact of order flow imbalance, arXiv 2112.13213](https://arxiv.org/abs/2112.13213)
- Krohn, Mueller & Whelan (2024) [JF record](https://econpapers.repec.org/RePEc:bla:jfinan:v:79:y:2024:i:1:p:541-578)
- Evans (2018) [JBF record](https://econpapers.repec.org/RePEc:eee:jbfina:v:87:y:2018:i:c:p:233-247)
- Chakrabarty, Pascual & Shkilko (2015) [JFM record](https://ideas.repec.org/a/eee/finmar/v25y2015icp52-79.html)
- Tick-rule speed issues: [Bank of England WP "Inferring trade directions in fast markets"](https://www.bankofengland.co.uk/-/media/boe/files/working-paper/2020/inferring-trade-directions-in-fast-markets.pdf)

*Figures for the Gould-Bonart, Cont-Cucuringu-Zhang, Chordia et al., Ellis-Michaely-O'Hara and Ito-Yamada papers are quoted from memory of their abstracts and should be spot-checked before they are cited externally.*

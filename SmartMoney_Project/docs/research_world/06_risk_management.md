# 06 - Risk and trade management (desks, CTAs, prop firms), with evidence

Scope: position sizing, stops, exits, expectancy, prop-firm limits, exposure limits, news blackouts, risk of ruin, trading costs (gold), what a professional trade panel shows. It ends with a spec for a **RISK module**: a calculator and overlay for the MT5 indicator suite. The module does not place trades.
Research date: 2026-11-30. Prop-firm rules change often. Check each firm's current terms before relying on the numbers here. Several figures come from secondary sources and are marked as such.

---

## 1. Position sizing

| Method | Formula | Evidence / notes |
|---|---|---|
| **Fixed fractional (% risk)** | `lots = (r% x Equity) / (money lost per lot if the SL is hit)` | This is the standard retail and prop method. The size of r has a strongly nonlinear effect on risk of ruin (see section 5). Position size is the strongest single lever ([FXStreet RoR tables](https://www.fxstreet.com/education/the-risk-of-ruin-tables-you-should-know-201911041256), [TrendSpider RoR](https://trendspider.com/calculators/risk-management/risk-of-ruin/)). |
| **ATR / "N" sizing (Turtles)** | `Unit = (1% x Equity) / (N x $ per point)`, where N = ATR(20). Initial stop at 2N, so a full stop loses about 2% | Every size, stop and pyramid step is expressed in N, so exposure stays equal across markets. The Turtles added units every 0.5N, up to 4 units per market, and cut size by 20% after a 10% drawdown ([MQL5: Original Turtle rules](https://www.mql5.com/en/articles/23448), [TakeProfit summary](https://takeprofitapp.com/en/learn/turtle-trading-system)). |
| **Volatility targeting (CTA standard)** | `exposure_t = sigma_target / sigma_hat_t` (sigma_hat from EWMA or realised vol) | Harvey et al. (2018) studied more than 60 assets from 1926 on. Vol targeting **reliably cuts tail events and max drawdowns**. It **raises Sharpe only for risk assets** (equities, credit); for bonds, FX and commodities the Sharpe effect is negligible ([paper PDF](https://people.duke.edu/~charvey/Research/Published_Papers/P135_The_impact_of.pdf), [Man Institute](https://www.man.com/maninstitute/the-impact-of-volatility-targeting)). Moreira and Muir (2017) report alpha of about 4.9% and a Sharpe ratio about 25% higher for the market ([NBER](https://www.nber.org/papers/w22208)). Cederburg et al. (2020) tested 103 strategies **out of sample**: volatility-managed portfolios **do not systematically beat** unmanaged ones ([JFE / working paper](https://www.lehigh.edu/~xuy219/research/COWY.pdf)). **Conclusion: use it to control risk, not as a source of alpha.** |
| **Kelly** | Binary bets: `f* = p - q/b` (b = average win / average loss in R). Continuous: `f* = mu / sigma^2` | Kelly maximises long-run growth, but its short-horizon risk is large ([MacLean, Thorp, Ziemba 2010](https://www.stat.berkeley.edu/~aldous/157/Papers/Good_Bad_Kelly.pdf)). **Half Kelly keeps about 75% of the growth.** Betting **2x Kelly drives growth to about 0** ([Kelly criterion overview](https://www.wikipedia.org/wiki/Kelly_criterion), [MTZ eScholarship](https://escholarship.org/content/qt5mr5k8qj/qt5mr5k8qj.pdf)). Plugging in an *estimated* p makes the bettor **systematically overbet**. Baker and McHale (2013) show the optimal bet must be **shrunk** when the parameters are uncertain ([Decision Analysis](https://ideas.repec.org/a/inm/ordeca/v10y2013i3p189-199.html)). One simulation of 500 trades put the median max drawdown at about 61% for half Kelly and 89% for full Kelly ([Downey simulation](https://matthewdowney.github.io/uncertainty-kelly-criterion-optimal-bet-size)). |
| **Drawdown-constrained (Grossman-Zhou)** | `risk proportional to (Equity - Floor)`, where Floor = (1 - D) x peak equity or a static prop floor | This is the optimal policy when losses must stay within a fraction of peak wealth: risky exposure is proportional to the **cushion** above the floor, CPPI-style ([Grossman & Zhou 1993](https://ideas.repec.org/a/bla/mathfi/v3y1993i3p241-276.html)). It fits prop accounts with hard max-loss floors directly. |

**Why Kelly does not apply to prop accounts.** Take a strategy with p = 0.50 and b = 1.5. Kelly is f* = 0.5 - 0.5/1.5 = **16.7% per trade**, and quarter Kelly is still about 4.2%. Either is far above what a 5%-daily / 10%-total account can survive. The **drawdown constraint sets the size**, not Kelly. Treat Kelly, computed from a *lower-bound* win rate, as a hard ceiling only.

## 2. Stop placement

- **ATR-multiple stops.** `SL = entry -/+ k x ATR(n)`. Common values are k = 2 (Turtle 2N) and k = 3 x ATR(22) for the Chandelier exit, which trails from the highest high since entry ([StockCharts ChartSchool](https://chartschool.stockcharts.com/table-of-contents/technical-indicators-and-overlays/technical-overlays/chandelier-exit), [LeBeau notes](https://community.tradestation.com/discussions/data/20050225165005lebeau.pdf)). The stop scales with volatility, and **risk money stays constant because the lot size shrinks as ATR grows**.
- **Structure-based stops.** Place the stop beyond the swing high or low that invalidates the setup, plus a buffer of about 0.25-0.5 ATR plus the spread. For a short, the stop triggers on the Ask, so add the spread. Afterwards, check how many ATR multiples the stop sits from entry: under about 1 ATR is noise-prone, and very wide stops force tiny size.
- **Evidence on stops in general.** Under a random walk, stop-loss rules **always lower expected return**. They add value only when returns show momentum or serial correlation. Kaminski and Lo (2014) found +50 to 100 bp per month during stop-out periods in US equities from 1950 to 2004 ([MIT DSpace](https://dspace.mit.edu/handle/1721.1/114876)). A 15% stop on momentum stocks raised monthly return from 1.01% to 1.73% and limited crashes, gross of costs ([Han, Zhou, Zhu](https://www.cxoadvisory.com/technical-trading/stop-losses-to-avoid-stock-momentum-crashes/)). On the S&P 500, Clare et al. (2013) found that **popular stop-loss rules did not add value and that more frequent trading performed worse** ([City Univ. PDF](https://openaccess.city.ac.uk/17842/8/BLACKBOX%20%20%20SSRN-id2126476.pdf)). Takeaway: wide trailing stops suit **trend and momentum** signals. On **mean-reversion** signals, tight stops tend to cut the edge, so use wider catastrophe stops plus time stops.
- **Time stops.** Exit if the trade has not reached +x R within N bars. For example, set N at about 1.5-2 times the suite's measured median bars-to-target. This is common practitioner usage, but there is no strong academic test of it. It is justified by the Kaminski-Lo logic: if the expected move has not come, the conditional edge is gone. Measure it per signal before relying on it.

## 3. Take-profit methods (R-multiples, partials, trailing)

- **R-multiples.** Express each outcome as `R = P&L / initial risk` ([Tharp R-multiples / SQN](https://www.tradesviz.com/glossary/system-quality-number/)). Targets of 1R, 1.5R, 2R and so on make strategies comparable.
- **Fixed target vs trailing stop.** The evidence is mostly practitioner backtests, not peer-reviewed. A StockCharts MA-crossover test found a **profit target gives a higher win rate, a trailing stop gives a better average win/loss ratio, and combining both did worst** ([Art's Charts](https://articles.stockcharts.com/article/articles-arthurhill-2017-05-systemtrader---trailing-stops-versus-profit-targets-for-a-moving-average-crossover-system/)). The highest-win-rate trailing variant often earns the least ([SetupAlpha](https://setup4alpha.substack.com/p/trailing-stop-vs-fixed-stop-tested)). In one gold EA, about 5% of trades produced all of the profit, so a take-profit cap hurt ([MQL5 blog](https://www.mql5.com/en/blogs/post/774899)); this is anecdotal.
- **Partials and scaling out.** There is **no peer-reviewed evidence** that partial exits raise expectancy. Mathematically, a partial exit is a weighted blend of two exit rules. It lowers variance, and it lowers expectancy whenever the runner's exit has the higher expectancy ([IBKR on exits](https://www.interactivebrokers.com/campus/ibkr-quant-news/exiting-your-trades-what-works-best/)). Its legitimate use is psychological or for variance in drawdown-capped accounts.
- **Behavioural evidence.** Investors sell winners too early and hold losers. The winners they sell go on to outperform the losers they keep, which is the disposition effect ([Odean 1998](https://faculty.haas.berkeley.edu/odean/papers/disposition/disposition.html)). Among professional futures floor traders, **measured discipline predicts later success** ([Locke & Mann 2005, JFE](https://ideas.repec.org/a/eee/jfinec/v76y2005i2p401-444.html)).
- **Recommendation.** Choose the exit per signal type from the suite's own **MFE/MAE distributions** (maximum favourable and adverse excursion, in R). Trend signals get an ATR trail or Chandelier with no hard cap. Mean-reversion signals get a fixed target near the median MFE plus a time stop.

## 4. Expectancy and win-rate math

- Gross expectancy per trade, in R: `E = p x W - (1 - p) x L`, with W and L the average win and loss in R (L is about 1 if stops are respected).
- **Expectancy net of cost** (c = round-trip cost / SL distance): `E_net = p x RR - (1 - p) - c`
- **Breakeven win rate net of cost:** `p* = (1 + c) / (RR + 1)`. Without costs this is 50% at 1:1 and 33.3% at 1:2.
- **Sampling error.** With n = 100 trades and p_hat = 55%, the 95% confidence interval is about +/-10 percentage points. Use the **Wilson lower bound** for every sizing decision:
  `p_L = (p_hat + z^2/(2n) - z x sqrt(p_hat(1 - p_hat)/n + z^2/(4n^2))) / (1 + z^2/n)`, with z = 1.645.
- **SQN** `= sqrt(min(n, 100)) x mean(R) / sd(R)` ([SQN refs](https://www.luxalgo.com/library/concept/sqn/)). Roughly: below 1.6 is poor, 2-3 good, 3-5 excellent, and above 7 suggests curve-fitting; the cutoffs vary by source.
- **Expected longest losing streak** in n trades is about `ln(n) / ln(1/q)`. With q = 0.5 and n = 200 that is about 8 consecutive losses. Size so that **2x that streak** still stays inside the daily and max-loss buffers.

## 5. Risk of ruin and prop-challenge breach probability

- Classic formula for fixed units at 1:1: `RoR = ((1 - A) / (1 + A))^U`, where A = p - q and U = capital / risk per trade. A generalised approximation uses edge E = p x RR - q in place of A ([FXStreet](https://www.fxstreet.com/education/the-risk-of-ruin-tables-you-should-know-201911041256), [TrendSpider](https://trendspider.com/calculators/risk-management/risk-of-ruin/)). Both are rough.
- **Better for prop accounts: hitting the loss floor before the profit target**, using a Brownian approximation. Per trade, mu = E_R x r and sigma = sd_R x r (r = risk fraction). With k = 2mu / sigma^2, a = target distance and b = loss-floor distance:
  `P(target first) = (1 - e^(k x b)) / (e^(-k x a) - e^(k x b))`, and when mu = 0 it is b / (a + b).
  Worked example: p = 0.50, RR = 1.5, so E = 0.25R and sd = 1.25R; a = b = 10%.

  | Risk per trade | P(breach before +10%) | About how many trades to target |
  |---|---|---|
  | 0.5% | 0.2% | 80 |
  | 1.0% | 3.9% | 40 |
  | 2.0% | 16.8% | 20 |
  | 1.0%, but true p = 0.42 (edge overestimated) | **about 34%** | - |

  The last row shows why sizing must use p_L rather than the measured p_hat.

## 6. Prop-firm rules (FTMO-style)

| Firm / product | Daily loss | Max loss | Other |
|---|---|---|---|
| FTMO 2-Step | 5% of **initial** balance, measured on **equity** (floating P/L, swaps and commissions included). Floor = balance at the daily reset (midnight CE(S)T) minus 5% x initial | 10% of initial, **static** | Targets of 10% then 5% ([FTMO objectives](https://ftmo.com/en/trading-objectives), [FTMO review 2026](https://fortraders.com/blog/ftmo-review-2026)) |
| FTMO 1-Step (Feb 2026) | about 3% | Trailing, from the highest EOD balance | Secondary sources only ([fortraders](https://fortraders.com/blog/ftmo-review-2026)) |
| The5ers | Measured from the **higher of balance or equity** at server midnight | Varies by program | Secondary sources ([The5ers blog](https://the5ers.com/prop-firm-drawdown-rules-explained-daily-max-and-trailing-limits-in-2026/)) |
| FundedNext | Varies by plan: balance-based, or the higher of EOD balance and equity | Varies | ([FundedNext rules](https://fortraders.com/blog/fundednext-rules)) |
| Topstep (futures) | DLL: positions are flattened and trading pauses until the next session | Trailing EOD MLL (for example $2k on a $50k account) that stops trailing at the start balance | 50% consistency rule ([Topstep DLL](https://help.topstep.com/en/articles/10490293), [LFA rules](https://topstep.com/live-funded-account-rules)) |

- **News blackout.** FTMO funded Standard accounts may **not open or close trades in affected instruments from 2 minutes before to 2 minutes after** listed high-impact releases. Positions opened earlier may be held through. Challenges and Swing accounts have no restriction ([MQL5 summary](https://www.mql5.com/en/blogs/post/779559), [Propvator](https://propvator.com/blog/is-news-trading-allowed-in-ftmo/)). Many other firms use **5-minute** windows ([FX News Group](https://fxnewsgroup.com/forex-news/retail-forex/exclusive-prop-firms-increasingly-restricting-news-trading/)). Spreads on gold also widen around news.
- **Why a daily loss stop is evidence-based, not just a firm rule.** In data on 1,082 CBOT T-bond traders, those with morning losses were about 16% more likely to take above-average risk in the afternoon to recover ([Coval & Shumway 2005](https://ideas.repec.org/a/bla/jfinan/v60y2005i1p1-34.html)). A hard daily stop interrupts this loss-chasing.

## 7. Correlation and exposure limits

- Bank and desk practice uses layered limits: VaR (soft and hard), stress, net and gross position, concentration, and **stop-loss (maximum allowable loss)** limits. Some limits differ for intraday and overnight positions ([Basel MAR framework](https://www.bis.org/committees/bcbs/basel-framework/81319/chapter.pdf), [OCC 1999-2](https://occ.treas.gov/news-issuances/bulletins/1999/bulletin-1999-2.html)).
- The original Turtle rules capped unit counts per market, per group of closely correlated markets, per group of loosely correlated markets, and per direction. The commonly cited figures are 4, 6, 10 and 12; verify them against Faith's *Way of the Turtle*.
- **Open heat** is the sum of money lost if every SL is hit: `Heat = sum(risk_i)`. Correlation-aware version: `Heat_corr = sqrt(sum_i sum_j risk_i x risk_j x rho_ij)`. A conservative indicator rule is to treat same-currency, same-direction exposure as rho = 1. For example, long XAUUSD plus long EURUSD counts as 2x short USD.

## 8. Costs on short-term strategies (gold)

- Raw/ECN gold: spreads from about $0.08-0.10 per oz plus about **$7 per lot round trip** ($0.07 per oz). Standard accounts are often $0.20-0.60, and wider around news ([Pepperstone Razor](https://pepperstone.com/en/go/trade-gold-on-razor), [FXEmpire comparison](https://www.fxempire.com/news/article/which-gold-xau-usd-trading-platforms-offer-low-spreads-and-low-trading-costs-top-5-brokers-compared-2026-1622410)).
- Gold volatility in 2026: median daily range about $100 (2.2%); median H1 range about $12.5, versus $4 in 2020-24 ([MQL5 ADR 2026](https://www.mql5.com/en/blogs/post/778649)); secondary sources.
- Cost as a share of R, assuming all-in C = $0.35 per oz (spread + commission + slippage):

  | SL distance | c = C / SL | Breakeven p at 1R | Breakeven p at 2R |
  |---|---|---|---|
  | $2 (M1 scalp) | 17.5% | 58.8% | 39.2% |
  | $5 (M5) | 7.0% | 53.5% | 35.7% |
  | $15 (H1) | 2.3% | 51.2% | 34.1% |
  | $40 (H4/D1) | 0.9% | 50.4% | 33.6% |

- Evidence: in Taiwan, heavy day traders earned gross profits that did not cover costs. Only about 1% reliably earned positive returns net of costs ([Barber, Lee, Liu, Odean](https://faculty.haas.berkeley.edu/odean/papers/day%20traders/Day%20Trading%20Skill%20110523.pdf), [RAPS 2020](https://ideas.repec.org/a/oup/rasset/v10y2020i1p61-93..html)). Clare et al. (2013) found that higher trading frequency performs worse.

## 9. What a professional trade panel shows

Based on the EarnForex Position Sizer ([product page](https://www.earnforex.com/metatrader-expert-advisors/Position-Sizer/)) and desk practice:
- **Size:** lots, money at risk, % of equity, commission included, and margin.
- **Levels:** entry, SL and TP lines; SL distance in points **and in ATR multiples**.
- **Reward/risk and costs:** R:R gross and net, cost as % of R, breakeven win rate.
- **Account state:** portfolio heat (open risk), daily P&L against the daily limit, and buffer to the max-loss floor.
- **Context:** spread now versus typical, the session, and a countdown to the next high-impact news item.

---

## 10. RISK module spec (MT5 indicator overlay; calculator only)

**Inputs**
- Risk sizing: `RiskMode` {%Balance, %Equity, FixedMoney}, `RiskPct` = 0.5, `MaxRiskPct` = 1.0, `KellyFraction` = 0.25.
- Prop preset: `PropPreset` {None, FTMO2Step, FTMO1Step, The5ers, Custom}, `InitialBalance`, `DailyLossPct` = 5, `MaxLossPct` = 10, `MaxLossType` {Static, TrailingEOD}, `DailyBase` {SOD_Balance, max(SOD_Bal, SOD_Eq)}, `ResetHourServer`, `PersonalDailyStopPct` = 2 (should sit below the firm limit).
- Stop: `SLMode` {Line, ATR, Structure, Points}, `ATRPeriod` = 14, `ATR_K` = 2.0, `SwingLookback`, `StructBufferATR` = 0.3.
- Target: `TPMode` {R-multiple, Line}, `TP_R` = 2.0.
- Costs and stats: `CommissionRT_perLot`, `SlippagePts`, `UseSuiteStats` = true (reads p_hat, n, avgWinR, avgLossR, sdR, medianBarsToTP for each signal, symbol and timeframe).
- Limits: `MaxHeatPct` = 3, `CurrencyGroups` (on/off), `NewsBlackoutMin` = 2 (5 for strict firms), `MaxTradesDay`, `MaxConsecLosses` = 3.

**Formulas**
1. `lossPerLot = |OrderCalcProfit(type, sym, 1.0, entry, SL)|`. As a fallback, use `|entry - SL| / TICK_SIZE x TICK_VALUE_LOSS`. For a short where the SL is drawn on the Bid, add the spread.
2. `RiskMoney = min(RiskPct x Base, MaxRiskPct x Base, Cushion / N_surv, DailyBuffer x 0.5)`. Here `Cushion = Equity - MaxLossFloor` and `N_surv = 2 x ln(200) / ln(1/q_L)`, which is the Grossman-Zhou idea plus the losing-streak rule.
3. `lots = floor( (RiskMoney / (lossPerLot + CommissionRT)) / VOLUME_STEP ) x VOLUME_STEP`, clamped to the min/max volume. If the result is below the minimum lot, show **"risk too small for this SL"**. Check margin with `OrderCalcMargin`.
4. `c = (spread + slippage + CommissionRT / valuePerPricePerLot) / |entry - SL|`, `RR = |TP - entry| / |entry - SL|`, `p* = (1 + c) / (RR + 1)`.
5. `p_L` = Wilson lower bound(p_hat, n). `E_R = p_L x avgWinR - (1 - p_L) x avgLossR - c`, `E_money = E_R x RiskMoney`. Show both the p_hat and p_L versions, and **flag in red if E_R(p_L) <= 0**.
6. `Kelly = p_L - (1 - p_L) / b`, with `b = avgWinR / avgLossR`. `SuggestedRisk% = min(RiskPct, KellyFraction x Kelly)`. Display it as a ceiling.
7. Daily tracker: `SOD` is snapshot at the server reset. `DailyFloor = SOD_base - DailyLossPct x InitialBalance`, `Buffer = Equity - DailyFloor`, `LossesLeft = floor(Buffer / RiskMoney)`. Status bands: green below 50% of the buffer used, amber at 50-80%, red above 80% or when the personal stop is hit.
8. Max loss: static floor `MaxLossFloor = InitialBalance x (1 - MaxLossPct)`, or trailing floor `HWM_EOD - MaxLossPct x InitialBalance`.
9. Breach probability before target uses the formula in section 5, with mu and sd taken from the suite's R stats at the current r.
10. Heat: `Heat = sum(risk_i)` over open positions (positions with no SL count as unbounded and show in red). Add per-currency net risk.
11. Time stop: `bars_in_trade > 2 x medianBarsToTP` and `MFE < 0.5R` turns the label to "stale".
12. News: the `CalendarValueHistory` countdown for the symbol's currencies; `BLACKOUT` when the event is within +/-NewsBlackoutMin minutes. This API is unavailable in the Strategy Tester.

**Outputs (panel and lines)**
- Size line: lots, $ risk, % risk, $ commission.
- Levels: SL and TP lines labelled with their R values, SL in points and in ATR multiples.
- Reward/risk: RR gross and net, cost % of R, p*.
- Win rate and edge: p_hat (n), p_L, E_R and E_$ per trade, SQN, the Kelly ceiling.
- Daily: day P&L (realised + floating), buffer $ and the number of losses left, the max-loss cushion, breach probability.
- Exposure: heat %, per-currency exposure.
- Market context: the news countdown or BLACKOUT, spread now versus the 20-day median.

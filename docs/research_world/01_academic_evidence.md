# 01 — Academic evidence: which technical / price-action methods work in FX and gold

Compiled 2026-11-30 from a time-boxed literature scan. Numbers come from the abstracts and working-paper versions of the cited papers. Anything marked *(unverified)* was not checked against the full text, so confirm it before quoting it as exact.

**Grading key**
- **Strong**: peer-reviewed, replicated across samples and authors, holds out of sample and after costs and data-snooping corrections.
- **Moderate**: peer-reviewed and real in some samples or periods, but it decays, is cost-sensitive or rests on few datasets.
- **Weak**: mixed results, mostly in-sample, or effects too small to survive retail costs.
- **None**: no peer-reviewed support, or tested and failed.

**Bottom line.** Trend-following and time-series momentum on daily-or-slower data, sized by volatility, and the carry premium have the strongest peer-reviewed support. Microstructure effects also hold up: round numbers, stop-loss clustering, time-of-day and fix flows, and intraday volatility seasonality. Classic FX trading rules (moving-average and filter rules) did make real money in the 1970s–80s, but in the major pairs those profits had largely disappeared by the early 1990s. Candlesticks and chart patterns have weak or no support. SMC/ICT concepts have **no** peer-reviewed tests at all.

---

## Summary table

| # | Method | Grade | Key numbers | Add to MT5 suite? |
|---|---|---|---|---|
| 1 | Time-series momentum / trend following (vol-scaled, D1+) | **Strong** (diversified), Moderate (single pair or gold alone) | Positive for all 58 instruments in MOP (2012); 1880–2016 net Sharpe ≈0.76 (Hurst et al.) | **Yes**: core trend filter |
| 2 | Intraday volatility seasonality (sessions, announcements) | **Strong** (for volatility, not direction) | Large, stable U/W-shaped intraday volatility and announcement spikes | **Yes**: normalisation and filter |
| 3 | Carry (interest differential / swap) | **Strong** as a risk premium, with crash risk | Global FX vol explains >90% of the cross-section of carry portfolio returns | **Yes**: swap/carry filter plus vol-spike kill switch |
| 4 | Round-number levels (00/50; gold $10/$50/$100) | **Moderate** | Take-profit orders cluster at round numbers and stop-losses just beyond them; barriers confirmed in gold | **Yes**: level map with "stall-before / accelerate-after" logic |
| 5 | Time-of-day / fix-flow directional effects | **Moderate** | USD rises into fixes and falls after (9 currencies, 21 yrs); currencies weaken in local hours | **Yes, as a bias flag** (small edge, cost-sensitive) |
| 6 | Cross-sectional currency momentum (strength ranking) | **Moderate** | Up to 10% p.a. winner–loser spread, partly eaten by costs and concentrated in minor currencies | Optional: currency-strength ranking |
| 7 | Classic MA / filter / channel-breakout rules in FX | Moderate (pre-1990s) → **Weak** (majors today) | Profits genuine in 1970s–80s and gone by early 1990s for MA and filter rules | Only as a regime filter, not standalone |
| 8 | Published / obvious support and resistance | **Weak–Moderate** | Published levels predict intraday "bounces" better than random levels; effect small | Optional, combined with #4 |
| 9 | Chart patterns (H&S etc.) | **Weak** | H&S profitable for 2 of 6 USD pairs and dominated by simple rules | No (or research only) |
| 10 | Candlestick patterns | **None / Weak** | No value in US or Japanese equities after bootstrap and costs; no solid FX evidence | No (visual only) |
| 11 | SMC / ICT (order blocks, FVG, BOS/CHoCH, killzones) | **None** | No peer-reviewed study exists | Only with a built-in placebo test |
| 12 | Intraday TA rules (GP / optimised, 30-min FX) | **None** after costs | No excess returns after realistic costs and trading hours | No |

---

## 1. Surveys and meta-evidence

### Menkhoff & Taylor (2007), "The Obstinate Passion of Foreign Exchange Professionals: Technical Analysis"
- *Journal of Economic Literature* 45(4): 936–972. [EconPapers](https://econpapers.repec.org/RePEc:aea:jeclit:v:45:y:2007:i:4:p:936-972) · [free WP](https://ideas.repec.org/p/wrk/warwec/769.html)
- **Stylised facts:**
  - Nearly all FX professionals use technical analysis (TA).
  - TA dominates at short horizons (intraday to about a week), and fundamentals gain weight at longer horizons. The underlying survey is [Taylor & Allen 1992](https://scholar.google.com/scholar?q=%22The+use+of+technical+analysis+in+the+foreign+exchange+market%22+Taylor+Allen): about 90% of London dealers put some weight on TA at short horizons.
  - TA *may* be profitable, but the profits are not robust and have declined.
- **Why TA persists:** neither irrationality nor central-bank intervention alone is enough to explain it. The authors' reading is that TA works as a way of processing order-flow information, which fits the microstructure evidence in section 6.
- **Grade:** none assigned. This is a survey: it shows that TA is widely *used*, not that it is profitable.

### Park & Irwin (2007), "What Do We Know About the Profitability of Technical Analysis?"
- *Journal of Economic Surveys* 21(4): 786–826. [IDEAS](https://ideas.repec.org/a/bla/jecsur/v21y2007i4p786-826.html) · [WP PDF](https://ageconsearch.umn.edu/record/37487/files/AgMAS04_04.pdf)
- **Results:** of 95 "modern" studies, **56 positive, 20 negative and 19 mixed**. Profits showed up in FX and futures markets until about the early 1990s, and declined in stocks.
- **Caveats the authors stress:**
  - data snooping
  - ex-post selection of trading rules
  - difficulty estimating risk and transaction costs

  These caveats are why a raw "56/95 positive" count overstates the evidence.

---

## 2. Classic FX trading rules (MA crossover, filter, channel breakout) and their decay

### The 1970s–80s: profits were real
- **[Levich & Thomas (1993)](https://scholar.google.com/scholar?q=Levich+Thomas+1993+significance+of+technical+trading-rule+profits+foreign+exchange+bootstrap)**, *JIMF*: moving-average and filter-rule profits on major USD rates over 1976–1990 were significant against a bootstrap benchmark.
- **[Neely, Weller & Dittmar (1997)](https://scholar.google.com/scholar?q=%22Is+technical+analysis+in+the+foreign+exchange+market+profitable%22+genetic+programming)**, *JFQA*: genetic-programming rules earned out-of-sample excess returns over 1981–1995.
- **Neely, Weller & Ulrich (2009)**, "The Adaptive Markets Hypothesis: Evidence from the FX Market", *JFQA* 44(2): 467–488. [EconPapers](https://econpapers.repec.org/RePEc:cup:jfinqa:v:44:y:2009:i:02:p:467-488_09) · [WP](https://files.stlouisfed.org/files/htdocs/wp/2006/2006-046.pdf)
  - The excess returns of the 1970s–80s were **genuine, not data-mined**.
  - Those profits **had disappeared by the early 1990s for filter and MA rules**.
  - Less-studied rules also declined, but "probably have not completely disappeared".
  - The pattern fits the adaptive-markets view.
- **[Neely & Weller (2011) review](https://fraser.stlouisfed.org/docs/publications/frbsl_wp/2011-001.pdf):** simple rules on USD rates gave about **15 years of positive risk-adjusted returns** before those returns were extinguished.
- **[Olson (2004)](https://scholar.google.com/scholar?q=%22Have+trading+rule+profits+in+the+currency+markets+declined+over+time%22)**, *JBF* 28: risk-adjusted MA-rule profits across 18 currencies declined to roughly zero by the 1990s *(magnitude unverified)*.

### Data-snooping-corrected FX studies
- **Qi & Wu (2006)**, *JMCB* 38(8): 2135–2158. [Project MUSE](https://muse.jhu.edu/article/209043/summary)
  - About 2,127 rules on major USD rates (1973–1998), tested with White's Reality Check.
  - MA and channel-breakout rules stayed significant after data snooping and costs over the full sample.
  - Profitability was **"much weaker in the more recent period"**.
- **Hsu, Taylor & Wang (2016)**, "Technical trading: Is it still beating the FX market?", *JIE* 102: 188–208. [IDEAS](https://ideas.repec.org/a/eee/inecon/v102y2016icp188-208.html) · [open PDF](https://hub.hku.hk/bitstream/10722/229640/1/Content.pdf?accept=1)
  - 30 developed and emerging currencies, 45 years of daily data, tens of thousands of rules, stepwise SPA test.
  - Predictability is **time-varying**, larger in less mature or emerging markets, and attributed to temporary departures from rationality and market immaturity.
- **Coakley, Marzano & Nankervis (2016)**, *IRFA* 45: 273–282. [EconPapers](https://econpapers.repec.org/RePEc:eee:finana:v:45:y:2016:i:c:p:273-282)
  - 113,148 rules on 22 currencies, 1996–2015.
  - Found pockets of profitability that were highly time-varying *(details unverified)*.
- **Zarrabi, Snaith & Coakley (2017)**, "FX technical trading rules can be profitable *sometimes*!", *IRFA* 49: 113–127. [Essex repository](https://repository.essex.ac.uk/18805/)
  - 7,650 rules on 6 USD pairs, 1994–2014, with a false-discovery-rate control.
  - Many rules outperform **only over short windows**. No rule was persistently profitable.
  - The author's related PhD thesis concludes that the profits are "purely due to luck".

### Intraday rules
- **Neely & Weller (2003)**, *JIMF* 22(2): 223–237. [GP bib entry](https://gpbib.cs.ucl.ac.uk/gp-html/neely_2003_JIMF.html)
  - Genetic-programming and optimised linear rules on 30-minute FX data.
  - **No excess returns after realistic transaction costs and trading hours**, although the rules did find stable patterns.
- **Curcio, Goodhart, Guillaume & Payne (1997)**, *IJFE*: intraday rules built on published support/resistance levels made money only in trending periods and nothing on average after costs *(unverified)*.

### Grade and MT5 use
- **Grade:** Moderate historically, **Weak for major pairs today**. In emerging and less liquid pairs the evidence is better, but so are the costs.
- **MQL5 rule:** use it as a *regime filter* only. `trendUp = SMA(Close,50,D1) > SMA(Close,200,D1)`, or flag a breakout when `Close[1] > Highest(High,55,D1)`; exit on a 20-day channel or a 3×ATR(20) stop. Do not optimise the periods.

---

## 3. Data-snooping corrections: how much of the published evidence survives

- **Sullivan, Timmermann & White (1999)**, *JF* 54(5): 1647–1691. [DOI](https://doi.org/10.1111/0022-1082.00163)
  - 7,846 rules on the DJIA, 1897–1996, tested with White's Reality Check.
  - The best rule is significant **in sample**, but there is **no out-of-sample superiority in 1987–1996**.
  - This is the classic demonstration that the [Brock, Lakonishok & LeBaron (1992)](https://scholar.google.com/scholar?q=Brock+Lakonishok+LeBaron+1992+simple+technical+trading+rules) results decayed.
- **[White (2000) Reality Check](https://doi.org/10.1111/1468-0262.00152)**, *Econometrica*: the bootstrap test for the best of many rules.
- **Hsu, Hsu & Kuan (2010)**, *J. Empirical Finance* 17(3): 471–484. [IDEAS](https://ideas.repec.org/a/eee/empfin/v17y2010i3p471-484.html)
  - Stepwise SPA test that identifies *all* significant rules rather than only the best one.
  - Found significant predictive ability mainly in emerging-market and growth indices, and it weakened after ETFs were introduced *(detail unverified)*.
- **Commodities and gold:**
  - **Marshall, Cahan & Cahan (2008)**, *JBF* 32(9): 1810–1819. [IDEAS](https://ideas.repec.org/a/eee/jbfina/v32y2008i9p1810-1819.html) 7,846 rules (filter, MA, support/resistance, channel, OBV) on **15 commodity futures including gold**, 1984–2005. **Not profitable as standalone strategies** after data-snooping-adjusted tests.
  - **[Park & Irwin (2010)](https://scholar.google.com/scholar?q=Park+Irwin+2010+%22reality+check+on+technical+trading+rule+profits+in+the+U.S.+futures+markets%22)**, *J. Futures Markets*: little evidence of rule profits in US futures after Reality Check and SPA corrections.
- **Decay benchmarks:**
  - [McLean & Pontiff (2016)](https://doi.org/10.1111/jofi.12365), *JF*: anomaly returns are about 26% lower out of sample and **about 58% lower after publication** (equities, but a useful prior for any published edge).
  - [Harvey, Liu & Zhu (2016)](https://doi.org/10.1093/rfs/hhv059): require t > 3 for new factors.
  - [Bailey, Borwein, López de Prado & Zhu (2014)](https://www.ams.org/notices/201405/rnoti-p458.pdf): backtest overfitting.
- **Implication for MT5:** every Strategy Tester optimisation pass is data snooping.
  - Record how many variants were tried, then use walk-forward analysis and a deflated Sharpe ratio or Reality-Check-style bootstrap.
  - Hold out post-2015 data.
  - Include real spread, commission and swap.

---

## 4. Time-series momentum / trend following

- **Moskowitz, Ooi & Pedersen (2012)**, "Time series momentum", *JFE* 104(2): 228–250. [DOI](https://doi.org/10.1016/j.jfineco.2011.11.003)
  - 58 liquid futures and forwards (equity indices, **currencies**, commodities **including gold**, bonds), 1965–2009.
  - The signal is the sign of the past 12-month excess return; positions are held for 1 month and scaled to a constant ex-ante volatility.
  - TSMOM is significant **for each of the 58 instruments**. Returns persist for 1–12 months and then partly reverse.
  - The diversified portfolio earns large abnormal returns (gross Sharpe above 1), has little exposure to standard factors, and does **best in extreme markets**.
- **Hurst, Ooi & Pedersen (2017)**, "A Century of Evidence on Trend-Following Investing", *J. Portfolio Management*. [PDF](https://fairmodel.econ.yale.edu/ec439/hurst.pdf)
  - Covers 1880–2016 and 67 markets, using an equal blend of 1-, 3- and 12-month signals.
  - Reported gross return about 18% p.a.; **net of 2/20 fees and costs about 11% p.a., vol 9.7%, Sharpe about 0.76**. Positive in every decade ([summary](https://alphaarchitect.com/time-series-momentum-aka-trend-following-the-historical-evidence/)).
- **Szakmary, Shen & Sharma (2010)**, *JBF* 34(2): 409–426. [IDEAS](https://ideas.repec.org/a/eee/jbfina/v34y2010i2p409-426.html) Dual-MA and channel rules across 28 commodity futures and 48 years show positive excess returns **after costs** for the vast majority of markets, using standard (non-mined) rules.
- **Critiques:**
  - **Huang, Li, Wang & Zhou (2020)**, "Time series momentum: Is it there?", *JFE* 135(3): 774–794. [EconPapers](https://econpapers.repec.org/RePEc:eee:jfinec:v:135:y:2020:i:3:p:774-794)
    - Asset-by-asset regressions show **little TSM predictability**, and the pooled t-statistic fails bootstrap critical values.
    - The TSMOM strategy is profitable, but performs about the same as a strategy based on each asset's historical mean, which needs no predictability.
  - **[Kim, Tse & Wald (2016)](https://scholar.google.com/scholar?q=Kim+Tse+Wald+2016+%22Time+series+momentum+and+volatility+scaling%22)**, *J. Financial Markets*: much of the TSMOM alpha comes from **volatility scaling**.
- **Decay after publication:** the CTA/trend industry had a weak 2012–2019 and strong years in 2014 and 2022. That is consistent with a lower but positive post-publication premium.
- **Grade:**
  - **Strong** for diversified, volatility-scaled trend following at daily to monthly horizons.
  - **Moderate** for one instrument alone: single-asset Sharpe ratios are a fraction of the portfolio figure.
- **MQL5 rule:** on D1, compute `sig = sign(Close[0]/Close[252]-1) + sign(Close[0]/Close[63]-1) + sign(Close[0]/Close[21]-1)`. Size each position as `lots ∝ targetVol / (StdDev(daily returns, 60)·√252)` and rebalance weekly. For gold, use the same rule.

---

## 5. Carry

- **Lustig & Verdelhan (2007)**, *AER* 97(1): 89–117. [DOI](https://doi.org/10.1257/aer.97.1.89)
- **Lustig, Roussanov & Verdelhan (2011)**, "Common risk factors in currency markets", *RFS* 24(11). [DOI](https://doi.org/10.1093/rfs/hhr068)
  - Currency portfolios sorted by interest differential show a large high-minus-low spread (HML_FX) that compensates for global risk.
- **Menkhoff, Sarno, Schmeling & Schrimpf (2012a)**, "Carry trades and global FX volatility", *JF* 67(2): 681–718. [DOI](https://doi.org/10.1111/j.1540-6261.2012.01728.x)
  - Innovations in global FX volatility explain **more than 90% of the cross-section of carry portfolio returns**: high-yielders lose when FX volatility spikes.
- **[Brunnermeier, Nagel & Pedersen (2008)](https://www.nber.org/papers/w14473)**: carry has **negative skew and crash risk** ("going up the stairs, down the elevator"), tied to funding liquidity.
- **Post-publication:** carry suffered a large drawdown in 2008 and weak G10 returns through much of the 2010s. The premium is real but **cyclical and crash-prone**.
- **Gold:** gold pays no coupon, so a long position carries a negative swap in most brokers (negative carry). Carry logic therefore argues *against* holding gold longs for a long time without a trend signal.
- **Grade:** **Strong** as a cross-sectional risk premium, **Moderate** as a single-pair directional filter.
- **MQL5 rule:** `carry = SymbolInfoDouble(sym,SYMBOL_SWAP_LONG) - SymbolInfoDouble(sym,SYMBOL_SWAP_SHORT)`. Favour the positive-swap side when trend agrees, and stand aside when `ATR(14,D1)/ATR(250,D1) > 1.5` (vol-spike crash guard).

---

## 6. Cross-sectional currency momentum and value

- **Menkhoff, Sarno, Schmeling & Schrimpf (2012b)**, "Currency momentum strategies", *JFE* 106(3): 660–684. [EconPapers](https://econpapers.repec.org/RePEc:eee:jfinec:v:106:y:2012:i:3:p:660-684) · [BIS WP](https://www.bis.org/publ/work366.pdf)
  - The spread between past winner and loser currencies reaches **up to 10% p.a.**
  - It is partly explained by **transaction costs**, concentrated in less liquid currencies, and strongly time-varying. The authors point to effective **limits to arbitrage**.
- **[Asness, Moskowitz & Pedersen (2013)](https://doi.org/10.1111/jofi.12021)**, "Value and momentum everywhere": momentum and value both appear in currencies and are negatively correlated.
- **Grade:** **Moderate**. For G10 currencies after retail costs the edge is thin. It needs a basket of pairs, not a single chart.
- **MQL5 rule:** a currency-strength panel that ranks the 8 majors by their average 1–3 month return against the other majors, then pairs the strongest with the weakest only if the TSMOM sign agrees.

---

## 7. Support/resistance, round numbers and stop-loss clustering (the microstructure basis)

- **Osler (2000)**, "Support for Resistance: Technical Analysis and Intraday Exchange Rates", *FRBNY Economic Policy Review* 6(2): 53–68. [FRBNY](https://www.newyorkfed.org/research/epr/00v06n2/0007osle.html)
  - Tested S/R levels that six firms published for USD/DEM, USD/JPY and GBP/USD (1996–98) against 1-minute quotes, compared with 10,000 sets of arbitrary levels.
  - Published levels **predict intraday trend interruptions (bounces)** significantly better than random levels. The predictive power varied by firm and currency and lasted **at least 5 business days**.
  - The economic size is modest: bounce rates were only a few percentage points above those at arbitrary levels *(exact figures unverified)*.
- **Osler (2003)**, "Currency Orders and Exchange Rate Dynamics", *JF* 58(5): 1791–1819. [IDEAS](https://ideas.repec.org/a/bla/jfinan/v58y2003i5p1791-1819.html) · [SR125 PDF](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr125.pdf)
  - Data: about 9,700 stop-loss and take-profit orders at a large dealing bank (Sep 1999–Apr 2000; EUR/USD, USD/JPY, GBP/USD).
  - **Take-profit orders cluster at round numbers** (strongest at xx00, then xx50), so trends tend to **reverse at round numbers**.
  - **Stop-loss orders cluster just beyond round numbers**: stop-buys just above, stop-sells just below. Trends therefore **accelerate after a round number is crossed**.
- **Osler (2005)**, "Stop-loss orders and price cascades in currency markets", *JIMF* 24(2). [FRBNY SR150](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr150.html) Triggered stop clusters produce **price cascades**: rapid, self-reinforcing moves.
- **Kavajecz & Odders-White (2004)**, "Technical analysis and liquidity provision", *RFS* 17(4): 1043–1071. [IDEAS](https://ideas.repec.org/a/oup/rfinst/v17y2004i4p1043-1071.html)
  - In NYSE stocks, S/R levels **coincide with depth already sitting in the limit order book**: TA effectively "locates liquidity".
- **Gold:**
  - **Aggarwal & Lucey (2007)**, "Psychological barriers in gold prices?", *Rev. Financial Economics* 16(2): 217–230. [IDEAS](https://ideas.repec.org/a/eee/revfin/v16y2007i2p217-230.html) · [WP](https://www.tcd.ie/triss/assets/PDFs/iiis/iiisdp53.pdf) Round-number gold prices act as **barriers with effects on the conditional mean and variance** of returns.
  - **[Lucey & O'Connor (2016)](https://scholar.google.com/scholar?q=Lucey+O%27Connor+2016+%22Mind+the+gap%22+psychological+barriers+gold+silver)**, "Mind the gap", *Finance Research Letters*: barriers at prices ending in **0 and 00 for gold**, but not for silver.
- **Grade:** **Moderate** for round numbers and stop clustering; the mechanism is documented and replicated in FX and gold. **Weak–Moderate** for generic or self-drawn S/R. The core order data is from 1999–2000, and algorithmic trading may have changed the clustering since.
- **MQL5 rule:**
  - Draw levels at FX `xx.x000/xx.x050` (JPY pairs `xx.00/xx.50`) and gold `$100/$50/$10`.
  - **Approaching** a level within 0.25·ATR(14): flag a "stall/reversal zone", tighten targets and do not chase.
  - **Close beyond** the level plus a 0.1–0.2·ATR buffer: flag a "stop-cascade continuation", in the breakout direction only.

---

## 8. Intraday and time-of-day patterns

- **Volatility seasonality:** [Andersen & Bollerslev (1998)](https://scholar.google.com/scholar?q=Andersen+Bollerslev+1998+%22Deutsche+mark-dollar+volatility%22+intraday+activity+patterns), *JF* 53(1).
  - Strong, stable intraday volatility patterns (Asia low, London open and London/NY overlap high) plus macro-announcement spikes.
  - This is among the most robust facts in FX microstructure, but it predicts **volatility, not direction**.
- **Breedon & Ranaldo (2013)**, "Intraday patterns in FX returns and order flow", *JMCB* 45(5): 953–965. [EconPapers](https://econpapers.repec.org/RePEc:wly:jmoncb:v:45:y:2013:i:5:p:953-965) · [SNB WP](https://www.snb.ch/en/mmr/papers/id/working_paper_2011_04)
  - Currencies tend to **depreciate during their own local trading hours** because local participants are net buyers of foreign currency, and order flow shows the same pattern.
  - The working paper reported a simple profitable EUR/USD time-of-day strategy (before retail costs).
- **Krohn, Mueller & Whelan (2024)**, "Foreign Exchange Fixings and Returns Around the Clock", *JF* 79(1): 541–578. [EconPapers](https://econpapers.repec.org/RePEc:bla:jfinan:v:79:y:2024:i:1:p:541-578) · [BoC WP](https://www.bankofcanada.ca/2021/10/staff-working-paper-2021-48/)
  - The **USD appreciates in the hours before the major fixes** (Tokyo and the WM/R London 4 pm) and **depreciates afterwards**, tracing a W-shaped pattern.
  - Covers 9 major currencies over 21 years and is highly significant. The cause is dealers hedging the fix demand ahead of time.
- **Gold:** **Caminschi & Heaney (2014)**, "Fixing a leaky fixing", *J. Futures Markets* 34(11): 1003–1039. [IDEAS](https://ideas.repec.org/a/wly/jfutmk/v34y2014i11p1003-1039.html)
  - Volume and volatility in gold futures and GLD jumped right after the London PM fix *started*, before its result was published (information leakage).
  - The fix was replaced by the ICE-run LBMA Gold Price in March 2015, so this pattern may not carry over.
- **Grade:** **Strong** for volatility seasonality. **Moderate** for directional fix and time-of-day effects: they are statistically robust, but the per-trade edge is a few basis points or less, which is fragile against retail spreads.
- **MQL5 rule:**
  - **Volatility filter:** `relVol = ATR(M15 now) / mean ATR(M15) for the same time slot over the last 60 days`. Block breakout entries when `relVol < 0.7` and widen stops when it exceeds 1.5.
  - **Fix-bias flag:** USD-long bias from 14:00 to 15:59 London time, then a reversal-watch flag from 16:00 to 17:00. Treat it as a context flag, not a trigger.

---

## 9. Candlestick patterns

- **Marshall, Young & Rose (2006)**, "Candlestick technical trading strategies: Can they create value for investors?", *JBF* 30(8): 2303–2323. [IDEAS](https://ideas.repec.org/a/eee/jbfina/v30y2006i8p2303-2323.html)
  - Single- and multi-candle bullish and bearish patterns on DJIA stocks (1992–2002), tested with a bootstrap on randomly generated OHLC.
  - **No value.**
- **[Marshall, Young & Cahan (2008)](https://scholar.google.com/scholar?q=Marshall+Young+Cahan+2008+%22candlestick+technical+trading+strategies+profitable+in+the+Japanese+equity+market%22)**, *RQFA*: **no value even in Japan**, where candlesticks originated.
- **[Duvinage, Mazza & Petitjean (2013)](https://scholar.google.com/scholar?q=Duvinage+Mazza+Petitjean+2013+intra-day+performance+market+timing+Japanese+candlesticks)**, *Quantitative Finance*: intraday candlestick systems on DJIA stocks show **no value after costs**.
- **Minor positives:** Caginalp & Laurent (1998), in-sample on S&P 500 stocks, and some Taiwan studies with a few 2-day patterns. There is essentially **no robust peer-reviewed FX or gold evidence**.
- **Grade:** **None/Weak**. Do not use as a signal; at most a visual annotation.

---

## 10. Chart patterns (head-and-shoulders, double tops, triangles…)

- **Lo, Mamaysky & Wang (2000)**, "Foundations of Technical Analysis", *JF* 55(4): 1705–1765. [NBER WP 7613](https://www.nber.org/papers/w7613)
  - Kernel-regression detection of 10 patterns on US stocks, 1962–1996.
  - Returns after a pattern are distributed differently from unconditional returns (especially on NASDAQ), so the patterns carry *some incremental information*.
  - **Trading profits after costs were not tested.**
- **Chang & Osler (1999)**, "Methodical Madness", *Economic Journal* 109: 636–661. [IDEAS](https://ideas.repec.org/a/ecj/econjl/v109y1999i458p636-61.html) · [FRBNY SR](https://www.newyorkfed.org/research/staff_reports/sr4.html)
  - An objective head-and-shoulders algorithm on daily USD rates, 1973–1994.
  - **Profitable for DEM and JPY, not for 4 other currencies**, and dominated by simple MA and momentum rules. Using it is "irrational" in the efficiency sense.
- **[Savin, Weller & Zvingelis (2007)](https://www.biz.uiowa.edu/faculty/gsavin/papers/HSrevision_paw_10%2019%2006.pdf)**, *J. Financial Econometrics*: head-and-shoulders tops have some predictive power for risk-adjusted US stock returns as an overlay *(detail unverified)*.
- **Bulkowski** ([Encyclopedia of Chart Patterns / thepatternsite.com](https://thepatternsite.com/)): a practitioner compilation of stock-chart statistics.
  - **Not peer-reviewed.** Patterns are identified manually or semi-subjectively, with no out-of-sample or data-snooping control and survivorship issues.
  - The stock statistics do not transfer to FX or gold.
- **Grade:** **Weak**.
- **MQL5 rule:** not recommended as a signal. If included, use objective detection (kernel smoothing in the Lo-Mamaysky-Wang style) and report the conditional forward-return distribution against random-date placebos.

---

## 11. SMC / ICT concepts (order blocks, fair-value gaps, BOS/CHoCH, liquidity sweeps, OTE, killzones)

- **Peer-reviewed evidence: none found.** No journal article tests ICT order blocks, fair-value gaps, BOS/CHoCH, "optimal trade entry" Fibonacci zones or killzones as defined by ICT/SMC educators.
  - What exists is practitioner material.
  - One open-source TradingView study with a **placebo control** found fair-value gaps **no better than size-matched zones at random bars** across 3 asset classes, 3 timeframes and 2 periods ([script](https://de.tradingview.com/script/Kbq3WncE-Fair-Value-Gap-FVG-Statistics-with-Placebo-Control/)). It is not peer-reviewed.
  - A critical review likewise found no verified backtest of order blocks ([review](https://www.alphaexcapital.com/smart-money-concepts/order-blocks-explained)).
- **Partial academic analogues, which do not validate SMC:**
  - **"Liquidity pools / stop hunts"** correspond to Osler (2003, 2005): stops do cluster just beyond round numbers and obvious levels. But the documented consequence is **continuation (cascades) after the breach**, not a reliable "sweep then reverse". The reversal effect is documented **before** the level, from take-profit clustering.
  - **"Institutional order flow at set times"** corresponds to the fix-flow and time-of-day effects (Krohn et al. 2024; Breedon & Ranaldo 2013) and session volatility (Andersen & Bollerslev). Killzones loosely coincide with documented high-volatility windows, but nothing shows a directional edge from them.
  - **Gaps:** in a random walk, three-candle "gaps" appear on a large share of bars and many get "filled" by chance. Fill rates mean nothing without a baseline.
- **Grade:** **None**.
- **Rule for the suite:** if SMC tools are kept for users, ship each with a **placebo benchmark**. Compare forward N-bar returns and hit rates after each detected event with the same statistics for randomly placed zones of identical size and timing, and display both.

---

## 12. Retail reality check (costs)

- **Retail losses:** [ESMA (2018)](https://www.esma.europa.eu/press-news/esma-news/esma-agrees-prohibit-binary-options-and-restrict-cfds-protect-retail-investors) found that **74–89% of retail CFD/FX accounts typically lose money**.
- **Day traders:** [Chague, De-Losso & Giovannetti, "Day Trading for a Living?"](https://papers.ssrn.com/sol3/papers.cfm?abstract_id=3423101) studied Brazilian index-futures day traders. Of those who persisted for more than 300 days, **97% lost money** and only about 1% earned more than the minimum wage.
- **Spreads against edges:** spread plus commission per round trip (EUR/USD about 0.1–1 pip; XAUUSD about $0.10–0.40) is the same order of magnitude as the documented intraday edges (fix and time-of-day effects, candlestick patterns, intraday TA). That is why every intraday result above dies after costs, while daily or slower trend and carry survive.

---

## Practical validation protocol for anything added to the MT5 suite

1. Pre-register the rule and its parameters from the literature. Do not optimise.
2. Count every variant tried. Apply a deflated Sharpe ratio, or a Reality-Check/SPA bootstrap across the variants.
3. Run walk-forward or out-of-sample tests with **post-2015 data held out**. Use real tick spreads, commission and swap.
4. Benchmark against a placebo: random entries with the same holding time and stop/target rules, and random levels for S/R or zone tools.
5. Expect decay of 25–60% from backtest to live (McLean & Pontiff), and size positions accordingly.

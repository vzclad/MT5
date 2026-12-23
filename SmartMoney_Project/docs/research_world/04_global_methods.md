# 04 - Global trading methods and their evidence (for an MT5 gold/FX indicator suite)

Research date: 2026-11-30. Scope: methods from Japan, India, USA, Europe, Russia/CIS, Middle East, China, plus ICT/SMC.
Time-boxed desk research (web search, about 8 minutes). Figures quoted come from the linked sources or from abstracts. Items marked *(memory)* are well-known citations I could not link-verify in this pass. Check them before quoting them externally.

## Evidence grades used

| Grade | Meaning |
|---|---|
| **A** | Several peer-reviewed studies, multi-market, long samples, survives costs/out-of-sample |
| **B** | Peer-reviewed but narrow (one market, pre-cost, or supports the *mechanism* rather than the retail rule) |
| **C** | Practitioner/vendor backtests with reproducible rules, or academic evidence only for a close cousin |
| **D** | Folklore: anecdotes, non-falsifiable, discretionary, or negative tests |

General background for all of these:
- Park & Irwin (2007, *J. Economic Surveys*): of 95 modern studies, 56 positive, 20 negative and 19 mixed for technical analysis. Most suffer from data snooping, ex-post rule selection and weak cost/risk handling *(memory)*.
- Sullivan, Timmermann & White (1999, *J. Finance*) introduced the bootstrap "Reality Check" for data snooping. Many rule "edges" disappear under it *(memory)*.
- Neely, Weller & Ulrich (2009, *JFQA*) found that FX technical-rule excess returns decayed over time, consistent with "adaptive markets" *(memory)*.
- Lo, Mamaysky & Wang (2000, *J. Finance*): kernel-smoothed chart patterns carry some *incremental information* about return distributions. That is not the same as profitability *(memory)*.

Implication: any method below that is kept should be shipped as a **testable, mechanical rule with logging**. It should not be shipped as a discretionary overlay.

---

## Summary table

| # | Method (origin) | Evidence | Add to MT5 gold/FX suite? | One-line implementation rule |
|---|---|---|---|---|
| 1 | Turtle/Donchian breakout = time-series momentum (USA, Dennis/Eckhardt 1983; Donchian 1960s) | **A** (for TSMOM family) | **Yes**, as regime/trend module | Long on close > 55-bar high (exit < 20-bar low), short mirror; 2×ATR(20) stop; or sign of 12-month return as bias filter |
| 2 | Opening Range Breakout / intraday momentum (USA, Crabel 1990; academic 2013-2024) | **B** | **Yes**, session module | First 30 min after London 08:00 UK or COMEX 08:20 ET open = range; stop-entry at range ±0.1×ATR(14); flat at session end |
| 3 | Round-number / prior-H/L stop clusters (Osler, NY Fed; the defensible core of ICT "liquidity") | **B** (mechanism) | **Yes**, levels + sweep detector | Plot 00/50 FX levels and $10/$50 gold levels plus prior-day H/L; flag "sweep" when a bar pierces and closes back inside, "cascade" when it closes beyond |
| 4 | Volatility breakout: Larry Williams / Dual Thrust / Crabel NR4-NR7 (USA; China CTA adoption) | **C** | **Yes**, optional | Range = max(HH−LC, HC−LL) over 4 days; buy stop at open + 0.5×range, sell stop at open − 0.5×range; prioritise after NR7 days |
| 5 | Option OI / strike pinning / max pain (India retail practice; US academic pinning evidence) | **B** for stocks/S&P; **D** for max-pain forecasts; **C/D** for FX/gold | **Maybe**, as manual-input level overlay | Import large strikes (CSV); "magnet" flag when spot is within 0.3×ATR(H1) of a ≥$1bn FX strike in the 2 h before the 10:00 ET cut, or near the top CME gold OI strike (basis-adjusted) on expiry day |
| 6 | Market Profile / TPO / volume profile (USA, Steidlmayer, CBOT 1980s) | **C/D** (no peer-reviewed test found) | **Maybe**, as objective level map | Per session, build a tick-volume histogram; POC = max bin; value area = 70% around POC; tag days opening outside the prior value area |
| 7 | Ichimoku Kinko Hyo (Japan, Hosoda, published 1969) | **B-negative for FX** (no profitable FX rule found) | **Low priority**, filter only | Allow longs only if close > both Senkou spans (26-shifted); it is essentially a Donchian-midline trend filter, so it overlaps #1 |
| 8 | Candlestick patterns (Japan, Homma/Dojima lore; Nison 1991) | **B-negative** (mostly no value after costs) | **Tag only**, never standalone | Label engulfing/pin/inside bars only when they print at a level from #3/#5/#6; log their forward returns |
| 9 | Wyckoff / VSA (USA 1930s; Tom Williams, UK 1990s; popular in CIS forex) | **D** | No (MT5 FX/gold has tick volume only) | — |
| 10 | Elliott Wave (USA 1938; very popular in Europe) | **D** | No | — |
| 11 | Harmonic patterns / Gartley (Gartley 1935; Carney/Pesavento 1990s-2000s) | **D** | No | — |
| 12 | Wolfe Waves (Bill Wolfe, USA; popular in CIS MT4 community) | **D** (Bulkowski: near-bottom rank) | No | — |
| 13 | ICT / SMC narrative (order blocks, FVG, killzones) | **D** (no independent tests) | Only the mechanical pieces in #3 and #2 | — |
| 14 | Put-call ratio as a sentiment timer (India/US) | **B** for signed single-stock volume; weak for index; n/a for spot FX | No (data unavailable or weak for gold/FX spot) | — |
| 15 | Swap-free / Islamic accounts (Middle East) | n/a (account terms, not a signal) | **Cost-model note only** | Read `SYMBOL_SWAP_MODE`, `SYMBOL_SWAP_LONG/SHORT`; let the user enter the admin fee for swap-free accounts in multi-day backtests |

---

## Japan

### Candlesticks
- **Origin:** Lore credited to Munehisa Homma (18th-century Dojima rice exchange, "Sakata rules"). Popularised in the West by Steve Nison (1991).
- **Core rule:** Reversal or continuation signals from one- to three-bar body/wick shapes (engulfing, hammer, doji, morning star, three outside up, and so on).
- **Evidence:**
  - Marshall, Young & Rose (2006, *J. Banking & Finance* 30(8):2303-2323) tested 28 signals on DJIA stocks over 1992-2002. Bootstrap tests found **no evidence that any candlestick signal predicts returns**, and results were robust to next-open entry ([RePEc](https://econpapers.repec.org/RePEc:eee:jbfina:v:30:y:2006:i:8:p:2303-2323); [Massey thesis](https://mro.massey.ac.nz/bitstreams/7afc8049-23a1-4fe9-ac3a-792d6403ef1c/download); [CXO summary](https://www.cxoadvisory.com/technical-trading/candlesticks-fiddlesticks/)).
  - Caginalp & Laurent (1998, *Applied Math. Finance* 5:181-205) found 8 three-day reversal patterns on S&P 500 stocks over 1992-1996 "significant" with about **1% profit per 2-day hold**. This was pre-cost, and later small-cap tests failed to replicate it for three-outside-up/down ([RePEc](https://econpapers.repec.org/RePEc:taf:apmtfi:v:5:y:1998:i:3-4:p:181-205); [PDF](https://c.mql5.com/forextsd/forum/210/The%20Predictive%20Power%20of%20Price%20Patterns.pdf)).
  - Duvinage et al. (UCLouvain) asked "is it worth it?" and found few patterns survive costs ([PDF](https://dial.uclouvain.be/pr/boreal/en/object/boreal%3A136070/datastream/PDF_02/view)).
  - Lu & Shiu (2011, 2012) reported some value in Taiwan. A Japanese-market follow-up exists (Marshall, Young & Cahan 2008) *(memory, results not verified)*.
- **Grade:** B, mostly negative.
- **Add?** Only as **context tags at independently defined levels**. Never as standalone entries.

### Ichimoku Kinko Hyo
- **Origin:** Goichi Hosoda ("Ichimoku Sanjin"), developed from the 1930s and published in 1969.
- **Core rule:**
  - Tenkan = 9-bar (high+low)/2 and Kijun = 26-bar (high+low)/2. These are Donchian midlines.
  - Senkou A/B are shifted 26 bars forward and form the "cloud".
  - Trade TK crosses or cloud breaks in the direction of the cloud.
- **Evidence:**
  - Deng et al. (2021, *Int. J. Finance & Economics* 26(4):5321-5336) tested four stock indices (1995-2018) and four FX pairs (2003-2018) with parameter sweeps and out-of-sample tests. Several rules were **profitable on stock indices, and none were profitable for currency trading**. The default (9, 26, 52) setting worked only in one subperiod ([IDEAS](https://ideas.repec.org/a/wly/ijfiec/v26y2021i4p5321-5336.html)).
  - Che-Ngoc et al. (2023, *Computational Economics*) on Vietnam found profitability "heavily influenced by the market environment" ([Springer](https://link.springer.com/article/10.1007/s10614-022-10319-6)).
- **Grade:** B (negative for FX).
- **Add?** Low priority. Use it as a trend filter only; it overlaps the Donchian/TSMOM module.

### Renko, Kagi, Three-Line-Break (Japanese price-only charts)
These are noise filters, not signals. No predictive evidence was found. **Grade:** D. Not needed.

---

## India: option-chain OI, PCR, max pain (Nifty / Bank Nifty)

- **Origin:** Retail practice built on NSE's free real-time option chain. It is extremely popular because of weekly index expiries.
- **Core rules:**
  - The highest call-OI strike is treated as "resistance" and the highest put-OI strike as "support".
  - PCR (OI) above about 1.2-1.3 is read as "bullish/oversold" and below about 0.7 as "bearish" (contrarian).
  - Max pain is the strike that minimises total option-holder payoff, Σ callOI·max(0,S−K) + putOI·max(0,K−S). It is treated as an expiry "magnet".
- **Evidence:**
  - **Pinning is real but conditional.**
    - Ni, Pearson & Poteshman (2005, *JFE* 78(1):49-87) give "striking evidence" that optionable US stocks cluster at strikes on expiry dates. They attribute it to delta-hedge rebalancing by market makers who are net long options, plus some manipulation ([RePEc](https://econpapers.repec.org/RePEc:eee:jfinec:v:78:y:2005:i:1:p:49-87); [mechanism, Pearson-Poteshman-White](https://ou.edu/dam/price/Finance/CFS/paper/pdf/pearsonPoteshmanWhite.pdf); [Avellaneda-Lipkin model](https://math.nyu.edu/~avellane/PowerLaw.pdf)).
    - Golez & Jackwerth (2012, *JFE*) document pinning in **S&P 500 futures** at quarterly expiries *(memory)*.
    - Pinning happens mostly when price is *already near* a strike the day before. That is the opposite of what a max-pain-manipulation story predicts ([FXStreet commentary](https://www.fxstreet.com/education/lessons-from-the-pros-options-201501200000)).
  - **Max pain as a forecast:** no peer-reviewed support found. **Grade D.**
  - **PCR:**
    - Pan & Poteshman (2006, *RFS*): low *signed open-buy* put-call ratio stocks beat high-PCR stocks by more than 40 bp the next day and more than 1% over a week. That signal used non-public order-type data *(memory)*.
    - The public index PCR is much weaker. Jena, Tiwari & Mitra (2019, *Economies*) tested Nifty PCR (OI vs volume) with rolling causality over 2001-2013 ([MDPI](https://mdpi.com/2227-7099/7/1/24)).
    - A Bank Nifty review finds PCR "less reliable than often suggested" and weaker for index than for stock options ([Substack](https://harbourfrontquant.substack.com/p/is-the-put-call-ratio-a-reliable)).
    - A claimed "99.2% correlation" between the max-OI strike and the next-day Nifty close is unrefereed. It is also a levels correlation, which is trivially high and not a returns forecast ([Scribd](https://www.scribd.com/document/686192532/PCR)).
  - **Context:**
    - SEBI's 2024 study found about 93% of individual F&O traders lost money over FY22-FY24 *(memory)*.
    - SEBI's July 2025 interim order against Jane Street alleged expiry-day index manipulation in Bank Nifty *(memory)*. Expiry levels *can* be pushed, but by large players, which is not a retail edge.
    - Bank Nifty weeklies were discontinued in Nov 2024 under SEBI's one-weekly-benchmark rule *(memory)*.
- **Transfer to gold and FX:**
  - **Gold:**
    - COMEX gold options (OG) OI by strike is published daily by CME (Daily Bulletin / QuikStrike). Monthly OG expires about 4 business days before the futures delivery month, and weeklies also exist.
    - Caveats: (a) the OTC/LBMA gold options market is larger and invisible; (b) strikes are in *futures* prices, so convert to spot by subtracting the GC-spot basis before drawing on XAUUSD; (c) gold's depth makes hedge-flow pinning weaker than in single stocks.
  - **FX:**
    - CME FX options are small next to OTC. The practical input is the daily "notable expiries for 10:00 NY cut" lists drawn from DTCC trade-repository data ([Newsquawk example](https://www.newsquawk.com/headlines/notable-fx-option-expiries-for-todays-ny-cut-17th-november-2026); [investingLive example](https://investinglive.com/orders/fx-option-expiries-for-30-september-10am-new-york-cut/)).
    - The claimed behaviour is a drift toward large strikes into the cut, strongest when spot is close, liquidity is thin and there is no data release, followed by release after the cut. **No academic test of FX-cut pinning was found. Grade C/D.**
- **Add?** As an optional **manual/CSV level overlay with a time window**, not as a signal generator:
  - Show a "magnet zone" when spot is within 0.3×ATR(H1) of a large strike during the 2 h before the cut.
  - Suppress breakout entries from module #2/#4 inside that window.

---

## USA

### Market Profile / TPO (J. Peter Steidlmayer, CBOT, 1980s)
- **Core rule:**
  - Build a price-by-time (TPO) or price-by-volume histogram for each session.
  - POC is the most active price, and the value area is the central 70% around it.
  - Rotation inside value is treated as balance, acceptance outside value as trend. The folklore "80% rule" says that re-entry into the prior value area traverses it.
- **Evidence:** The 70% comes from a normal-distribution *analogy*, not an empirical result. No peer-reviewed backtest of POC/VA levels was found ([Wikipedia](https://en.wikipedia.org/wiki/Market_profile); [CQG MPVA docs](https://help.cqg.com/cqgic/24/Documents/marketprofilevalueareasmpva.htm)).
- **Grade:** C/D.
- **Add?** Maybe, as an *objective* level generator from tick volume. It is cheap, deterministic and testable. Log the forward return on VA re-entries before trusting the "80% rule".

### Wyckoff (Richard Wyckoff, 1910s-1930s) and VSA
- **Core rule:** Accumulation/distribution phases, with springs and upthrusts confirmed by volume versus spread.
- **Evidence:**
  - Peer-reviewed literature is "remarkably sparse". One minor journal paper exists ([critical review](https://evidencefinance.neocities.org/wyckoff)).
  - No disclosed quantitative backtest was found ([StockCharts tutorial](https://chartschool.stockcharts.com/table-of-contents/market-analysis/wyckoff-analysis-articles/the-wyckoff-method-a-tutorial)).
- **Grade:** D.
- **Add?** No. A "spring" collapses into the sweep detector in #3, which has better grounding.

### Larry Williams volatility breakout and Toby Crabel ORB / NR7
- **Core rules:**
  - Williams: buy at open + k×(previous range), with k about 0.5-0.6.
  - Crabel (1990): trade the break of the opening range, preferably after contraction days (NR4/NR7, inside days).
- **Evidence:**
  - Holmberg, Lönnbark & Lundström (2013, *Finance Research Letters* 10(1):27-33) found an ORB on **crude oil futures** produced returns significantly above zero with a better-than-fair hit rate. The profit was concentrated in the last decade of the sample ([RePEc](https://econpapers.repec.org/RePEc:eee:finlet:v:10:y:2013:i:1:p:27-33); [WP](https://ideas.repec.org/p/hhs/umnees/0845.html)).
  - Zarattini & Aziz (2023) studied a 5-min ORB on QQQ over 2016-2023 that beats buy-and-hold with leverage ([SSRN 4416622](https://papers.ssrn.com/abstract=4416622)).
  - Zarattini, Barbon & Aziz (2024) studied 5-min ORB on 7,000+ US stocks over 2016-2023. Restricting to "Stocks in Play" (top 20) gave **>1,600% net, Sharpe 2.81** after costs ([IDEAS](https://ideas.repec.org/p/chf/rpseri/rp2498.html)).
  - Gao, Han, Li & Zhou (2018, *JFE*): the SPY first-half-hour return predicts the last half-hour, with **R² ≈ 1.6%**, stronger on high-volatility days ([PDF](https://www3.nd.edu/~zda/intramom.pdf)).
  - For **gold**: in Chinese metal futures the predictive window *moved to the first half-hour of the night session* after night trading launched. For gold/silver ETFs the predictive half-hour is not necessarily the first one ([AUT paper](https://acfr.aut.ac.nz/__data/assets/pdf_file/0008/686816/4a-Z-Ivy-Zhou.pdf); [Finance Research Letters 2023](https://ideas.repec.org/a/eee/finlet/v58y2023ipas154461232300394x.html)).
  - Oxford Capital Strategies ran simulated 36-year, 42-futures tests in which narrow-range N-day patterns beat wide-range ones ([NR](https://oxfordstrat.com/trading-strategies/narrow-range/); [WR](https://oxfordstrat.com/trading-strategies/wide-range-pattern/)).
- **Grade:** ORB/intraday momentum **B**; Williams/NR7 specifics **C**.
- **Add?** **Yes.**
  - For 24h gold/FX, the "open" must be defined explicitly. Test London 08:00 UK, the COMEX 08:20 ET pit-time open and the Asia/server open as parameters rather than assuming one.
  - Use NR7 as an optional filter.

### Turtle trading (Richard Dennis and William Eckhardt, 1983-84)
- **Core rule:**
  - System 1 enters on a 20-day breakout, System 2 on a 55-day breakout. Exits are 10-day/20-day opposite breakouts.
  - Stop at 2N (N = 20-day ATR). Size with 1 unit = 1% equity / N, pyramiding every 0.5N.
- **Evidence:**
  - **The family has A-grade evidence.**
    - Hurst, Ooi & Pedersen (2017, *J. Portfolio Mgmt*) studied time-series momentum on 67 markets since 1880. It was profitable over 110+ years, positive in 8 of the 10 largest 60/40 crises, with average per-market Sharpe about 0.4. Drawdowns reached about 25% ([AQR](https://www.aqr.com/insights/research/journal-article/a-century-of-evidence-on-trend-following-investing); [PDF](https://fairmodel.econ.yale.edu/ec439/hurst.pdf)).
    - Moskowitz, Ooi & Pedersen (2012, *JFE*), "Time series momentum", covers 58 instruments *(memory)*.
  - **The literal 20-day rules have been weak lately.** One blog backtest of the original rules over 2000-2019 shows −0.38% per year with a −95% max DD, while a 189-day variant does far better ([Quantified Strategies](https://www.quantifiedstrategies.com/?p=123140)).
  - Edge per single instrument is small (Sharpe about 0.3-0.4). The diversification across markets is what makes trend following work.
- **Grade:** A (family), C (exact parameters).
- **Add?** **Yes**, as a regime/bias module. Use 55/20 Donchian with an ATR stop, or the 12-month return sign. Expect long flat or losing stretches on a single pair or on gold.

---

## Europe

### Elliott Wave (R. N. Elliott, USA 1938; strongest following in European/UK retail and sell-side TA)
- **Core rule:** Markets move in 5-wave impulse plus 3-wave correction fractals with Fibonacci proportions.
- **Evidence:**
  - Gehm (1983, *FAJ*) argued its assumptions make it "of little or no practical value" ([CFA](https://rpc.cfainstitute.org/research/financial-analysts-journal/1983/who-is-rn-elliott-and-why-is-he-making-waves)).
  - D'Angelo & Grimaldi (2017, *Int. Business Research*) gave weak positive FX evidence in a minor journal ([IDEAS](https://ideas.repec.org/a/ibn/ibrjnl/v10y2017i6p1-18.html)).
  - A Nazarbayev Univ. capstone found no significant predictive power on daily FX ([NU](https://nur.nu.edu.kz/handle/123456789/7226)).
  - The wave count is discretionary and therefore hard to falsify ([Wikipedia](https://en.wikipedia.org/wiki/Elliott_wave_principle)).
- **Grade:** D.
- **Add?** No.

### Harmonic patterns (Gartley 1935, *Profits in the Stock Market*; Fibonacci ratios added by Carney/Pesavento)
- **Core rule:** XABCD swings with fixed Fibonacci retracement/extension ratios define a "potential reversal zone".
- **Evidence:**
  - An HKUST student thesis tested Gartley/butterfly/bat/crab on stocks, FX and crypto. The patterns occur rarely, giving low profitability; only bullish bat/crab looked accurate in uptrends ([PDF](https://cse.hkust.edu.hk/~rossiter/independent_studies_projects/trading_harmonic_patterns/trading_harmonic_patterns.pdf)).
  - Vendor claims of 80-90% hit rates come with no methodology ([TradingView post](https://www.tradingview.com/chart/USDCAD/idk0toyh-Education-post/?amp)).
- **Grade:** D.
- **Add?** No. If anything, keep a generic ZigZag swing engine that other modules can reuse.

---

## Russia / CIS / Eastern Europe (where these methods are culturally popular; origins are US/UK)

### Wolfe Waves (Bill Wolfe and Brian Wolfe, USA)
- **Core rule:** A 5-point wedge; enter at point 5 and target the 1-4 line (the "EPA").
- **Evidence:**
  - Bulkowski ranks the bull Wolfe wave **34th** and the bear version **35th** in his performance table. Only **41%** of bullish waves reached the EPA target, and the patterns were not filtered ([Bulkowski bull](https://www.thepatternsite.com/WolfeWaveBull.html)).
  - Identification is discretionary ([LuxAlgo](https://www.luxalgo.com/library/concept/wolfe-waves.md)).
- **Grade:** D.
- **Add?** No.

### VSA (Tom Williams, UK, 1990s, derived from Wyckoff)
- **Core rule:** Wide spread on ultra-high volume with a close off the high is read as "no demand" or "stopping volume".
- **Evidence:** None peer-reviewed found (see Wyckoff above). On spot FX and gold, MT5 only has tick volume, which adds a proxy-measurement problem.
- **Grade:** D.
- **Add?** No.

### Bill Williams "Trading Chaos" and Murrey Math (bundled in MT4/MT5 and huge in CIS forums)
No credible tests found. **Grade:** D. These are already built into MT5, so there is no need to reimplement them.

---

## Middle East / Islamic finance (note only)
- Swap-free ("Islamic") accounts remove overnight interest (riba). Many brokers substitute a fixed admin fee, for example FXTM charges $1.50-$20 per lot per day after 7 days ([Benzinga](https://benzinga.com/money/what-is-an-islamic-forex-account); [Tickmill](https://www.tickmill.com/trading/islamic-account); [Admirals](https://admiralmarkets.com/start-trading/islamic-account)).
- AAOIFI Shariah Standard No. 1 (Trading in Currencies) requires spot exchange with actual or constructive possession. Leveraged retail FX legitimacy is disputed among scholars ([overview](https://www.tic.co.tz/halal-forex-trading/)).
- **Suite impact:**
  - Signals are unchanged. The **cost model** must not assume swap = 0 just because `SYMBOL_SWAP_LONG/SHORT` read 0; let users enter the admin fee.
  - Multi-day strategies (Turtle) are the most affected.
  - Some brokers restrict swap-free accounts from carry-style holding.

---

## China (Shanghai SHFE/INE, Dalian DCE, Zhengzhou ZCE futures)
- **Methods used by domestic CTAs and retail quants:**
  - **Dual Thrust** (Michael Chalek; popularised in China around 2012). Range = max(HH−LC, HC−LL) over N days; long above open + k1·range, short below open − k2·range; always in the market.
  - **R-Breaker.** Six pivot-derived levels: breakout above/below the outer levels, reversal at the inner "observe/reverse" levels.
  - **Opening-range intraday systems** such as Hans123, a first-30-min breakout *(memory)*.
  - Plain trend following and time-series momentum.
- **Evidence:**
  - QuantConnect's SPY test of Dual Thrust over 2004-2017 with fixed parameters gave **Sharpe −0.17 and −41% DD** ([QuantConnect](https://www.quantconnect.com/tutorials/dual-thrust-trading-algorithm)).
  - A 2023 study of volatility-based range breakout on the 27 most liquid SHFE/ZCE futures (2012-2022) reports it is "highly effective" ([AEMPS](https://doi.org/10.54254/2754-1169/18/20230053)).
  - The first half-hour predicts the last half-hour in Chinese copper, rebar, soybean and soymeal futures ([Hull repository](https://hull-repository.worktribe.com/OutputFile/3303156)).
  - For Chinese gold futures, the predictive window moved to the **night-session** first half-hour after night trading began (see the US ORB section).
  - CTA returns in China come mainly from time-series momentum ([Reading](https://centaur.reading.ac.uk/111035/1/Anonymized%20manuscript-R1.pdf)).
- **Grade:** C (Dual Thrust / R-Breaker specifics); B (intraday momentum in Chinese futures).
- **Add?**
  - Dual Thrust is worth including as a variant of module #4. It is cheap, and the parameters (N, k1, k2) are explicit.
  - R-Breaker is optional.
  - Lesson for gold: the session that carries information changes with market structure, so the "open" in ORB must be a tested parameter.

---

## ICT / Smart Money Concepts (social-media movement, about 2016 onward)
- **Origin:** Michael Huddleston ("Inner Circle Trader"), spread via YouTube, TikTok and Discord. SMC is the rebranded and simplified version.
- **Core rules:**
  - Liquidity above highs or below lows gets "swept" before reversals.
  - Order blocks are the last opposite candle before a displacement.
  - Fair value gaps are 3-bar gaps between the wick of bar 1 and the wick of bar 3.
  - Killzones are London and NY open windows, with "Judas swings" and "OTE" at 62-79% retracements.
- **Evidence:**
  - **No peer-reviewed or independent out-of-sample test** of ICT/SMC as a system was found.
  - A broker blog's 1,000-trade test on EURUSD/GBPUSD/USDJPY reports FVG "mitigation" (price returning into the gap) at 64.8% and standalone order-block bounce at 43.1%. Methodology and costs are undisclosed, and the "mitigation rate" is not an edge by itself ([FXNX](https://fxnx.com/en/blog/smart-money-concepts-work-backtest-evidence)).
  - A self-reported Pine strategy shows PF 1.18 on EURUSD 1H after 50 tuning iterations, with forward tests trailing by 15-25% ([dev.to](https://dev.to/isabelle_dubuis_d858453d7/ict-order-block-fvg-strategy-in-pine-script-v5-backtest-results-full-code-l5c)).
  - **The defensible parts are old, peer-reviewed microstructure.**
    - Osler (NY Fed SR125 / *J. Finance* 2003) studied about 9,700 FX stop and take-profit orders (Sep 1999-Apr 2000). Take-profits cluster *at* round numbers, which favours reversals. Stop-losses cluster *just beyond* them, which favours accelerations ([NY Fed SR125](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr125.pdf); [JF RePEc](https://econpapers.repec.org/RePEc:bla:jfinan:v:58:y:2003:i:5:p:1791-1819)).
    - Osler's stop-loss "price cascades" paper is NY Fed SR150 ([SR150](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr150.pdf)).
    - Killzones map onto documented intraday momentum and open effects (see ORB).
- **Grade:** D (as a system); B (the round-number / stop-cluster mechanism).
- **Add?** Only the **mechanical sub-components**, each with its own forward-return log:
  - (a) Round-number and prior-day/week H/L **sweep-and-reclaim vs. break-and-hold** classifier.
  - (b) FVG detector (3-bar gap ≥ 0.25×ATR) that records fill rate and post-fill drift.
  - (c) Session windows shared with the ORB module.
  - Do not ship order-block or OTE logic without a passing walk-forward test.

---

## Recommended build order for the MT5 suite
1. **Trend regime (Donchian 55/20 + ATR, or 12-month return sign)** - A. Use it as the bias filter for everything else.
2. **Session ORB / intraday momentum (London and COMEX opens as parameters)** - B.
3. **Round-number + prior H/L stop-cluster levels with sweep/cascade classification** - B (Osler mechanism).
4. **Volatility breakout (Williams / Dual Thrust) with NR7 filter** - C.
5. **Option-expiry magnet overlay (manual CSV: FX 10:00 NY-cut strikes, CME OG OI with spot-basis adjustment)** - B for the mechanism, C/D for FX/gold.
6. **Session volume-profile levels (tick-volume POC/VA)** - C/D. Use them as levels only.
7. **Ichimoku cloud filter / candlestick tags** - B-negative. Keep them for context and logging, never for entries.

Skip: Elliott Wave, harmonics, Wolfe waves, Wyckoff/VSA, the full ICT narrative, max-pain forecasting and index PCR timing.

**Validation rule for every module:** walk-forward with spread and commission (plus swap or swap-free admin fee), compared against a random-entry baseline with the same exits. Prefer White's Reality Check / SPA-style bootstrap when sweeping parameters.

# What drives gold (XAUUSD), and what institutions watch (2024-2026)

Research date: 2026-11-30. Scope: macro, flow, positioning, physical-market and microstructure drivers of XAUUSD, rated for evidence strength and for whether an MT5 indicator can use them.

> Caveats. This was a time-boxed web review (about 8 minutes). Most 2026 figures come from World Gold Council (WGC) pages and secondary press coverage of them. Several primary pages could not be opened from this sandbox (kitco.com and bis.org were blocked), so some numbers come from search summaries and are marked "secondary". Items marked "from prior knowledge" were not re-checked in this session. Check anything load-bearing against the primary source before trading on it.

---

## 0. Regime context: the 2024-2026 cycle in one paragraph

- **2024 to early 2026: the run-up.** Gold rose more than 130% between January 2024 and the 2026 peak ([BIS WP 1380, Guerra & Zelpo, Oct 2026](https://www.bis.org/publications/working-paper-1380-chasing-el-dorado-gold-under-shifting-geopolitical-and-financial-condition); secondary). Real yields were high throughout, and the price was carried by central-bank buying, geopolitical risk, ETF/options demand and momentum.
- **The peak.** Most sources put the all-time high at **about $5,589-5,600 on 28 Jan 2026** ([Nasdaq](https://www.nasdaq.com/articles/what-was-highest-price-gold), [CBS](https://www.cbsnews.com/news/highest-gold-price-in-history-how-its-changed-from-2025-to-2026)). The BIS paper and one other source give April or May 2026 instead, so the exact date is unresolved.
- **Feb-Mar 2026: the crash.** On 2 Feb 2026 gold had its sharpest one-day drop since 1983, after Kevin Warsh was nominated as Fed chair. CME then raised gold futures margins from 6% to 8% ([Irish Times](https://www.irishtimes.com/business/2026/02/02/gold-and-silver-extend-free-fall/), [The Star](https://www.thestar.com.my/business/business-news/2026/02/02/gold-silver-extend-free-fall-as-cme-margin-hike-fuels-selling-pressure)). The week of 16-20 Mar 2026 was the worst week since 1983, at about -10.5% to -11%, as markets priced out every 2026 cut and began pricing hikes ([Cointelegraph](https://cointelegraph.com/news/gold-sees-biggest-weekly-fall-in-43-years), [Rio Times](https://www.riotimesonline.com/gold-crashes-to-4100-in-worst-rout-since-1983)). The WGC says *momentum* dominated the March drawdown, and gold ended the month about 12% lower ([WGC March 2026 commentary](https://www.gold.org/goldhub/research/gold-market-commentary-march-2026)).
- **Nov 2026: the trough so far.** Gold traded around $3,720-3,730 on 18 Nov 2026, a 14-month low and about 33.5% below the peak ([Nation Thailand](https://www.nationthailand.com/business/trading-investment/40073658), [Kitco/Heraeus](https://www.kitco.com/news/article/2026-11-18/gold-price-follows-dollar-short-term-real-yields-over-long-haul-heraeus)). The drivers cited are a hawkish Fed (hike pricing), oil-driven inflation fears, real yields at multi-year highs, and a firm USD ([FXStreet](https://www.fxstreet.com/analysis/gold-keeps-falling-until-the-fed-stops-raising-rate-forecasts-202609251708)).
- **What this means for indicator design.** Driver weights are **regime-dependent**. Over 2022-2025, flows (central banks, ETFs, options, momentum) dominated and rates barely mattered. In the 2026 drawdown, rates and the USD came back. An indicator suite should therefore *measure the rolling sensitivity* to each driver, not hard-code its sign or size.

The WGC's own attribution model ([GRAM](https://www.gold.org/goldhub/tools/gold-return-attribution-model)) is a monthly multiple regression with four driver groups: economic expansion, risk and uncertainty, opportunity cost (rates and FX), and momentum. Its H1-2026 shares of price variability (data to 26 Jun 2026) are below ([WGC Mid-Year Outlook 2026](https://www.gold.org/goldhub/research/gold-mid-year-outlook-2026)):

| GRAM driver group | Share of H1-2026 price variability |
|---|---|
| Momentum | 24% |
| Risk & uncertainty | 17% |
| FX | 14% |
| Economic expansion | 12% |
| Rates | 3% |
| Other (unexplained) | 30% |

The model's variables explained about 60% of gold's 2025 return. The largest contributors were geopolitical risk and **options-market activity**, especially from August to October 2025 ([WGC Outlook 2026](https://www.gold.org/goldhub/research/gold-outlook-2026)). The WGC also publishes a weekly note, the Weekly Markets Monitor (WMM), that uses GRAM to explain the week's move ([example: WMM 16 Nov 2026](https://www.gold.org/download/file/21386/WMM_16_Nov_2026_Waller_the_Dollar.pdf)).

---

## 1. Summary table

Evidence key: **S** = strong, **M** = medium, **W** = weak.

| # | Driver | Evidence (2024-26) | Best free source | Frequency / lag | MT5 route |
|---|---|---|---|---|---|
| 1 | US real yields (10y TIPS) | S long-run; broke down 2022-25; partly restored in 2026 | FRED `DFII10`, `DFII5`, `T10YIE` (CSV, no key via fredgraph) | Daily, T+1 | Service writes a CSV to Common\Files. Indicator shows rolling beta/correlation plus a "fair value" residual |
| 2 | USD (DXY) | M-S at short horizons (daily-change correlation -0.31 since 1990, -0.43 in 2026) | Broker `DXY`/`USDX` symbol, or a synthetic DXY built from 6 FX pairs | Tick | Native. Rolling correlation, beta, and divergence alerts |
| 3 | Rate expectations / Fed | S in 2026 (hike pricing drove the crash) | FRED `DGS2`; MT5 calendar (FOMC); broker `US2Y` symbol if offered | Daily / event | Plot 2y-yield change against gold; FOMC event markers |
| 4 | Central-bank buying | S for the structural *level*, W for timing | WGC Goldhub central-bank stats (free with registration, xlsx); PBoC monthly reserves | Monthly with about 2 months lag; quarterly | Manual CSV used as a regime or background filter only |
| 5 | Gold ETF flows | M-S contemporaneous, W predictive | WGC monthly (xlsx); GLD daily holdings CSV from SPDR; IAU from iShares | Daily (GLD) / monthly (WGC) | Service downloads the GLD CSV. Indicator shows the 5- and 20-day tonnage-flow z-score |
| 6 | COMEX COT (managed money) | M as a positioning-extreme gauge | CFTC Socrata API (free, no key) | Weekly: Tuesday data, released Friday 15:30 ET | Service pulls the API. Indicator shows a COT index (3-year percentile) histogram |
| 7 | Options: open interest by strike, gamma, max pain | W-M (vendor claims; WGC cites options activity in 2025) | CME daily bulletin / QuikStrike (free login, no API); vendors (paid) | Daily | Manual CSV of key strikes, converted to spot by subtracting the GC-XAU basis |
| 8 | SGE premium / China demand | M (confounded by import quotas, VAT and FX) | SGE benchmark (free, no API); WGC China monthly update | Daily / monthly | CSV of SGE price. Indicator computes the premium in $/oz from XAUUSD and USDCNH |
| 9 | India demand seasonality | W for price direction (India is price-elastic); useful context | WGC India updates; festival calendar | Event / monthly | Hard-coded festival and duty-change date markers |
| 10 | Geopolitical risk (GPR index) | M (BIS 2026: GPR raises gold returns, more so when financial conditions are loose) | Caldara-Iacoviello daily GPR (xls, updated Mondays); AI-GPR daily CSV | Daily data, updated weekly | Weekly CSV import. Indicator shows the GPR z-score subwindow |
| 11 | LBMA auctions (10:30 / 15:00 London) | M for intraday microstructure | LBMA / IBA (delayed prices free) | Twice daily | Native: time markers, plus a pre/post auction return study |
| 12 | Session behaviour (Asia / London / NY) | M, regime-dependent | Own tick and bar data | Intraday | Native: session-return decomposition indicator |
| 13 | US data releases | S for volatility (CPI largest); direction depends on surprise and regime | MT5 built-in economic calendar | Event | Native `Calendar*` API: surprise z-score and event-study panel |
| 14 | Monthly seasonality | W (inconsistent across samples) | Own monthly history | Monthly | Native: month, weekday and hour heatmap with t-stats |

---

## 2. Driver-by-driver detail

### 2.1 US real yields (TIPS) and the 2022 breakdown

**Evidence**
- RBC Wealth Management (June 2025) measured the gold-versus-real-yield correlation at **84% for 2005-2021**, **about 3% for 2022-2023** and **about 7% since 2024** ([RBC: "Gold's regime change?"](https://www.rbcwealthmanagement.com/en-us/insights/golds-regime-change)). Real yields rose sharply in 2022-23 and gold held up anyway. RBC attributes this to central-bank buying after Russia's reserves were frozen in 2022: net purchases exceeded 1,000 t a year for three years, about double the 2010-2021 average.
- An independent model makes a different point: the 2022 break was a *shift in the intercept* (a new buyer who does not respond to yields), not a change in slope ([HackerNoon](https://hackernoon.com/why-gold-broke-its-16-year-relationship-with-real-interest-rates); a blog, not peer-reviewed). This matters for implementation. A rolling regression with a time-varying intercept, or a residual measured against a recent window, is better than a fixed 2005-2021 model.
- **2026.** Heraeus (Nov 2026) says the correction has *restored* gold's inverse correlation with real yields. Their summary: gold follows the dollar in the short term and real yields over the long haul ([Kitco/Heraeus](https://www.kitco.com/news/article/2026-11-18/gold-price-follows-dollar-short-term-real-yields-over-long-haul-heraeus); secondary). Kitco (May 2026) reported that "rising real yields crush precious metals momentum" ([Kitco](https://www.kitco.com/news/article/2026-05-15/rising-real-yields-crush-precious-metals-momentum)). In the GRAM attribution, "rates" explained only 3% of H1-2026 variability, so most of the sensitivity reappeared in H2.

**Evidence rating.** S over the long run. Regime-dependent since 2022, and currently re-strengthening.

**Data**
- Free FRED series:
  - `DFII10`: 10-year TIPS real yield, daily, published the next business day.
  - `DFII5`: 5-year TIPS real yield.
  - `T10YIE`: 10-year breakeven inflation.
  - `DGS10` and `DGS2`: nominal 10-year and 2-year yields.
- Keyless CSV: `https://fred.stlouisfed.org/graph/fredgraph.csv?id=DFII10`. The FRED API (`api.stlouisfed.org`) needs a free key.
- Intraday proxy: a broker `US10Y`/`UST10Y`/`TNOTE` CFD gives nominal yields. Real yield ≈ nominal yield − breakeven, and breakeven moves slowly, so intraday changes in the nominal 10y work as a proxy. Few retail brokers list a TIPS instrument.

**MT5 implementation**
1. `WebRequest()` **cannot be called from indicators**; it works only in EAs, scripts and **Services**. Recommended pattern: an MQL5 *Service* downloads the FRED CSVs daily into `Terminal\Common\Files`, and indicators read them with `FileOpen(...|FILE_COMMON|FILE_CSV)`. The URL must be added under Tools > Options > Expert Advisors > allowed URLs. (MQL5 platform behaviour, from prior knowledge.)
2. Indicator "RealYieldBeta":
   - Rolling 60/120-day regression of Δln(XAU) on ΔDFII10. Plot the beta, R² and correlation.
   - Shade the background when |corr| exceeds 0.4, meaning rates are currently driving gold.
3. "Fair-value residual": regress ln(XAU) on DFII10 and DXY over a rolling 1-2 year window. Plot the residual z-score. Persistent residuals since 2022 are the "intercept shift" (central-bank bid).

### 2.2 US dollar (DXY)

**Evidence**
- Heraeus: daily-change correlation of gold versus DXY is **-0.31 since 1990** and **-0.43 in 2026** ([Kitco/Heraeus](https://www.kitco.com/news/article/2026-11-18/gold-price-follows-dollar-short-term-real-yields-over-long-haul-heraeus)). Short windows swing widely; Forex.com cited a 10-day correlation near -0.88 ([Forex.com](https://www.forex.com/en-ca/news-and-analysis/gold-silver-track-dollar-moves-at-historical-extremes/)).
- Gold and the USD sometimes rise together, during stress or debasement scares and the "dollar smile" episodes of 2026 ([CME OpenMarkets](https://www.cmegroup.com/openmarkets/metals/2025/Gold-and-the-US-Dollar-An-Evolving-Relationship.html)).
- FX carried a 14% share in GRAM for H1-2026. The WGC's 16 Nov 2026 weekly monitor is titled "Waller the Dollar" ([WMM](https://www.gold.org/download/file/21386/WMM_16_Nov_2026_Waller_the_Dollar.pdf)).

**Evidence rating.** M-S at daily-to-weekly horizons.

**Data and MT5**
- Use the broker's `DXY`/`USDX` symbol if it exists. Otherwise build a synthetic ICE DXY from the six pairs (from prior knowledge):
  `DXY = 50.14348112 · EURUSD^-0.576 · USDJPY^0.136 · GBPUSD^-0.119 · USDCAD^0.091 · USDSEK^0.042 · USDCHF^0.036`
- Indicator:
  - Rolling correlation and beta of XAUUSD against DXY (M15 to D1).
  - "Divergence" flag when gold and DXY both rise for N bars. This is the stress/haven regime, where gold strength is more news-driven.
  - Gold priced in EUR or a basket (XAUEUR) to strip out the USD component.

### 2.3 Fed / rate expectations (added because it dominated 2026)

- The March 2026 crash coincided with markets pricing out all 2026 cuts and pricing hikes; the US 10y reached about 4.39% and DXY about 99.5 ([Rio Times](https://www.riotimesonline.com/gold-crashes-to-4100-in-worst-rout-since-1983), [Pakistan Today](https://profit.pakistantoday.com.pk/2026/03/23/gold-at-its-weakest-level-this-year-drops-5-on-rate-hike-bets)). In September 2026, "gold keeps falling until the Fed stops raising rate forecasts" ([FXStreet](https://www.fxstreet.com/analysis/gold-keeps-falling-until-the-fed-stops-raising-rate-forecasts-202609251708)). A CME note recorded "gold futures rallied as markets priced zero cuts" ([CME video, 27 Mar 2026](https://www.cmegroup.com/videos/2026/03/27/gold-futures-rallied-as-markets-priced-zero-cuts-in-2026-3-27-2.html)), which shows how fast the reaction can flip.
- **Data.** CME FedWatch has no free API. Free proxies: FRED `DGS2` (daily) and a broker `US2Y` symbol where available. FOMC dates and dot-plot events are in the MT5 calendar.
- **MT5.** A subwindow with daily Δ2y yield against gold returns, plus FOMC/minutes/Fed-speaker markers from `CalendarValueHistory`.

### 2.4 Central-bank buying (WGC)

**Evidence**
- Net purchases exceeded **1,000 t a year in 2022-2024**, about twice the 2010-21 average ([RBC](https://www.rbcwealthmanagement.com/en-us/insights/golds-regime-change)). 2025 was roughly 850 t (secondary).
- **Q3 2026: 321 t**, up 42% y/y and the largest quarter since Q4 2024. Only **120 t was reported**; **201 t is a WGC estimate of unreported buying**. Year-to-date to September: 675 t (+6% y/y). Reported Q3 buyers included the PBoC (63 t) and Poland's NBP (40 t). The WGC expects 2026 to at least match 2025 ([WGC GDT Q3 2026: Central banks](https://www.gold.org/goldhub/research/gold-demand-trends/gold-demand-trends-q3-2026/central-banks), [investingLive](https://investinglive.com/commodities/central-bank-gold-buying-jumps-42-in-q3-as-high-prices-hit-jewellery-demand-wgc-says/)).
- Central banks are a price-insensitive structural bid. They explain the post-2022 "intercept shift" against real yields, and the WGC lists them in GRAM's "other" bucket because timely data does not exist.

**Evidence rating.** S for the multi-year level and the floor; W for timing. Data is quarterly or monthly, about 60% is unreported, and the lag is about 2 months.

**Data**
- WGC Goldhub monthly central-bank statistics, based on IMF IFS: free with registration, xlsx, no API.
- Quarterly *Gold Demand Trends*.
- PBoC reserve data is published around the 7th of each month. The MT5 calendar may carry China FX reserves but not necessarily the gold line.

**MT5.** A manually updated CSV (`cb_buying.csv`: month, tonnes) used as a slow regime filter, for example "structural bid ON" when the trailing 4-quarter total exceeds 800 t. Do not use it as a timing signal.

### 2.5 Gold ETF flows (GLD/IAU, WGC monthly)

**Evidence**
- **Q3 2026 inflows were a record US$31 bn**, about $10 bn of it in September, "despite rising bond yields" ([WGC Sep 2026 flows](https://www.gold.org/goldhub/research/gold-etfs-holdings-and-flows/2026/10)).
- **Oct 2026: +US$2.7 bn.** Europe contributed 44% (about 13.1 t, UK-led), Asia 45% (about 9.8 t, China-led), and North America had outflows. Global holdings reached a record **about 4,275 t** ([WGC Oct 2026 flows](https://www.gold.org/goldhub/research/gold-etfs-holdings-and-flows/2026/11), [FXStreet](https://www.fxstreet.com/analysis/etf-gold-flows-slow-in-october-but-remain-positive-202611082140)).
- ETF inflows (211 t) offset weak jewellery and bar demand in Q3 2026 ([WGC GDT Q3 2026: Investment](https://www.gold.org/goldhub/research/gold-demand-trends/gold-demand-trends-q3-2026/investment)).
- Western ETF flows are the classic rate-sensitive marginal buyer. In 2026, Europe and Asia kept buying while North America sold, so it pays to split flows by region.

**Evidence rating.** M-S contemporaneous co-movement with price; W as a leading signal, since flows tend to follow price.

**Data**
- WGC monthly regional flows: free with registration, xlsx, around the 5th-8th of each month.
- SPDR GLD daily holdings archive CSV (`spdrgoldshares.com/assets/dynamic/GLD/GLD_US_archive_EN.csv`; URL from prior knowledge, verify).
- iShares IAU daily holdings.
- Chinese ETF holdings are reported in the WGC China update.

**MT5.** A Service downloads the GLD CSV daily. The indicator plots daily tonnage change, a 5/20-day cumulative flow z-score, and a flow-versus-price divergence, e.g. price up while 20-day flows are negative is fragile.

### 2.6 COMEX futures positioning (CFTC COT, managed money)

**Evidence**
- Managed-money net long readings in 2026:
  - Early March: about 160k contracts ([StoneX](https://www.stonex.com/en/insights/commodity-futures-positioning-gold-silver-crude-oil-cot-report-3-march-2026/)).
  - Mid-May: "plateaued at relatively low levels" ([StoneX](https://www.stonex.com/en/insights/precious-metals-and-crude-oil-positioning-cot-report-2026-05-11/)).
  - 7 Jul: 116k ([metalcharts](https://metalcharts.org/cot/gold)).
  - 18 Aug: 142k, about 35% of open interest and mid-range over 3 years ([thetrading.tools](https://www.thetrading.tools/gc-cot)).
- One source puts the record at about 290k (Sep 2011; [Convextrade](https://convextrade.com/compare/cftc-gold-positioning-vs-gold), unverified).
- Positioning extremes have contrarian value. One back-study looks at what followed the most bullish and bearish readings ([Bullion Trading LLC](https://bulliontradingllc.com/blog/gold-cot-report-hedge-fund-positioning/); vendor blog). The 2026 crash fits the pattern of crowded longs, a margin hike, and forced liquidation. The WGC also publishes a COMEX net-long chart ([Goldhub](https://www.gold.org/goldhub/data/comex-net-long-positioning)).

**Evidence rating.** M, best used at extremes and for confirming liquidation.

**Data**
- CFTC Commitments of Traders. Positions are as of Tuesday and released **Friday 15:30 ET**.
- Free Socrata API at `publicreporting.cftc.gov`, no key ([API overview](https://apis.apievangelist.com/store/cftc-cot-api), [CFTC historical files](https://cftc.gov/MarketReports/CommitmentsofTraders/HistoricalCompressed/index.htm)).
- COMEX gold contract code `088691` (prior knowledge). The disaggregated dataset id `72hh-3qpy` is reported by a third party; verify it.
- Example: `https://publicreporting.cftc.gov/resource/72hh-3qpy.csv?cftc_contract_market_code=088691&$order=report_date_as_yyyy_mm_dd%20DESC&$limit=300`

**MT5.** A Service pulls the API weekly into a CSV. The indicator shows:
- managed-money net long, and net as a share of open interest;
- a **COT Index**: 156-week percentile, with alerts above 90 or below 10;
- weekly change, highlighting large drops as liquidation;
- swap-dealer net short as a mirror.

Plot the value at the release time, Friday 15:30 ET, not at the as-of date, to avoid look-ahead bias.

### 2.7 Options: gamma, max pain, open interest by strike

**Evidence**
- The WGC's GRAM attributes part of the 2025 rally (Aug-Oct) to **options-market activity**, meaning call buying and the dealer hedging it forces ([WGC Outlook 2026](https://www.gold.org/goldhub/research/gold-outlook-2026)).
- Vendor explainers on gold GEX and pinning ([FlashAlpha](https://flashalpha.com/articles/gold-options-gamma-exposure-why-gold-reacts-futures-hedging), [MenthorQ](https://menthorq.com/guide/gold-futures-and-gamma-levels-explained/)) say that positive dealer gamma dampens moves, negative gamma amplifies them, and pinning near max pain is probabilistic. These are not peer-reviewed.
- Max pain uses only open interest and says nothing about direction.

**Evidence rating.** W-M. The mechanism is plausible, and the 2025 WGC attribution supports it. Per-strike data is mostly behind paywalls, and dealer-side signing is an assumption.

**Data**
- CME Daily Bulletin, Metals section (free PDF, end-of-day open interest by strike).
- CME QuikStrike open-interest heatmaps (free with CME login, no API).
- Paid: FlashAlpha, MenthorQ, Options Analysis Suite, and others ([GC GEX](https://flashalpha.com/futures/gc/gamma), [GC max pain](https://flashalpha.com/futures/gc/max-pain)).
- GLD options: OCC open interest once a day. GLD strikes have to be scaled to gold using GLD's ounces-per-share (about 0.09-0.1 oz).

**MT5**
- Manual or semi-automatic CSV (`gc_oi_strikes.csv`: expiry, strike, call OI, put OI).
- The indicator computes max pain and the top call and put OI walls and draws them as horizontal lines.
- **Convert GC futures strikes to spot** by subtracting the live basis: basis = GC front-month price − XAUUSD, typically +$10 to $40, and larger when rates are high.
- Highlight expiry week. OG (COMEX gold options) expire late in the month before the contract month; check CME's calendar.

### 2.8 Shanghai Gold Exchange premium / Chinese demand

**Evidence**
- The SGE premium, i.e. the onshore price against London converted to the same units, tracks Chinese physical pull. The WGC monthly China update reports it with SGE withdrawals ([WGC China Oct 2026 update](https://www.gold.org/goldhub/gold-focus/2026/11/china-gold-market-update-robust-demand-october)).
- 2026 data points:
  - Premium of about +0.7% over London PM on 24 Jul 2026 ([The Vault Report](https://thevaultreport.com/tools/shanghai-premium)).
  - SGE withdrawals of 62 t in Aug 2026, -22% m/m and -27% y/y ([WGC Aug 2026](https://www.gold.org/goldhub/gold-focus/2026/09/china-gold-market-update-official-buying-accelerated-august)).
  - A July 2026 note: gold "up on the year in Asian markets, down big in the West" ([FXStreet](https://www.fxstreet.com/analysis/a-strange-dichotomy-gold-up-on-the-year-in-asian-markets-down-big-in-the-west-202607131959)).
- The premium is **not a pure demand gauge**. It is also driven by PBoC import quotas, the November 2025 VAT reform ([WGC](https://www.gold.org/goldhub/gold-focus/2025/12/china-gold-market-update-november-demand-feels-vat-reform)) and CNY conditions ([Mining.com](https://www.mining.com/web/chinas-gold-prices-rising-higher-than-rest-of-world-due-to-import-curbs/), [LBMA Alchemist](https://www.lbma.org.uk/alchemist/alchemist-111/facing-facts-higher-sge-gold-withdrawals-in-august-have-triggered-demand-optimism-in-china-but-elevated-premium-remains-a-drag)).

**Evidence rating.** M. Premium spikes coincided with strong Asian-session bids in 2024-26.

**Data**
- SGE Shanghai Gold Benchmark Price (CNY/g; twice-daily auctions, about 10:15 and 14:15 Beijing time from prior knowledge) and Au99.99 closes on `sge.com.cn`: free, no API.
- SHFE gold futures, if a broker offers them.
- WGC monthly China update.

**MT5**
- Premium ($/oz) = SGE_CNYg × 31.1035 / USDCNH − XAUUSD, sampled at the SGE fix time. USDCNH is native at most brokers. SGE prices come from a CSV, filled manually or by a Service scrape.
- Plot the premium and its z-score. Flag above +$20/oz or above +1% as strong onshore demand, and a discount as weak demand or a de-stocking risk.

### 2.9 Indian demand seasonality

**Evidence**
- India is a **price-elastic** buyer: demand falls on rallies and rises on dips, so it acts as a soft floor rather than a trend driver.
- 2026 developments:
  - The import duty was raised from **6% to 15% on 13 May 2026**; the WGC forecast a 50-60 t hit to demand ([WGC India May 2026](https://www.gold.org/goldhub/gold-focus/2026/05/india-gold-market-update-import-tightening)).
  - Q2/Q3 demand was about -20% y/y, and 2026 demand is expected at a six-year low ([WGC India Q3 2026](https://www.gold.org/goldhub/research/gold-demand-trends/gold-demand-trends-india-focus-q3-2026), [Kitco/Reuters](https://www.kitco.com/news/off-the-wire/2026-11-03/indias-2026-gold-demand-seen-falling-six-year-low-price-rise)).
  - The festive boost came in October and November ([WGC Nov 2026](https://www.gold.org/goldhub/gold-focus/2026/11/india-gold-market-update-gold-demand-gets-festive-boost)).
- Seasonal calendar:
  - Akshaya Tritiya (Apr/May; 19-20 Apr in 2026). One report puts it at 15-20% of annual jewellery sales for many retailers ([Khaleej Times](https://www.khaleejtimes.com/world/asia/demand-for-gold-in-india-picks-up-ahead-of-akshaya-tritiya-festival)).
  - The South-India festivals in August.
  - Dhanteras and Diwali (Oct/Nov).
  - The wedding seasons (about Oct-Dec and Jan-May).
  - An inauspicious window from mid-May to mid-June, plus *Pitru Paksha* (Sep) and *Kharmas* (mid-Dec to mid-Jan).
- The Indian local premium or discount (reported weekly by Reuters) is the real-time demand tell.

**Evidence rating.** W as a price driver; useful as context for dip-buying support.

**MT5.** A hard-coded event table (festival dates by year, duty changes) drawn as vertical markers. An optional CSV of the Indian premium or discount.

### 2.10 Geopolitical risk (GPR index)

**Evidence**
- Caldara and Iacoviello's GPR index is a newspaper-text measure published in the *American Economic Review* in 2022 ([AER](https://www.aeaweb.org/doi/10.1257/aer.20191823), [data page](https://www.matteoiacoviello.com/gpr.htm)).
- **BIS WP 1380 (Oct 2026):** higher geopolitical risk, from both *threats* and *acts*, raises gold returns, and the effect is larger when financial conditions are loose. The usual co-movement of GPR with tighter financial conditions weakened in 2024-26 ([BIS](https://www.bis.org/publications/working-paper-1380-chasing-el-dorado-gold-under-shifting-geopolitical-and-financial-condition)).
- GRAM attributes much of the 2025 rally to geopolitical risk, and risk and uncertainty made up 17% of H1-2026 variability.
- The WGC finds geopolitical spikes often give short-lived bumps unless they change monetary or economic conditions ([WGC "impact of geopolitics"](https://www.gold.org/goldhub/gold-focus/2023/10/you-asked-we-answered-whats-impact-of-geopolitics-on-gold)).
- In Feb 2026, gold "retreated as geopolitical tensions eased" ([CME](https://www.cmegroup.com/videos/2026/02/12/gold-futures-retreated-as-geopolitical-tensions-eased-2-12-26.html)).

**Evidence rating.** M, with mostly transient effects. Conditioning on financial conditions improves it.

**Data**
- Daily GPR (xls) is updated every Monday. AI-GPR is a daily CSV covering 1960 to the present ([AI-GPR](https://www.matteoiacoviello.com/ai_gpr.html)).
- Country GPR files ([gpr_country](https://www.matteoiacoviello.com/gpr_country.htm)).
- All free, no API; a direct file download works.

**MT5.** A weekly Service download, then a GPR subwindow showing the 7-day mean and a 1-year z-score. Optionally shade bars where GPR z > 2 and DXY is falling, a "haven bid with no USD headwind" condition.

### 2.11 LBMA Gold Price auctions

**Facts**
- IBA runs two electronic auctions a day, at **10:30 (AM) and 15:00 (PM) London time** ([LBMA](https://www.lbma.org.uk/prices-and-data/lbma-gold-price/lbma-gold-price), [ICE/IBA methodology](https://www.ice.com/publicdocs/LBMA_Gold_Price_and_LBMA_Silver_Price_Calculation_Methodology.pdf)).
- Prices are published free on a delay: intraday data 4 hours after publication, and the full set at midnight London. Historical data and auction transparency reports are free on theice.com ([IBA factsheet](https://uat2.ice.com/publicdocs/IBA_Gold_Silver_Auction_Factsheet.pdf)).
- The PM auction is the main valuation price for ETFs, central banks, and jewellery contracts. Rebalancing flows cluster around it.

**Evidence**
- In the pre-2015 "fix" era, there were documented abnormal moves and information leakage around the PM fix: Caminschi & Heaney (2014, *J. Futures Markets*) and Abrantes-Metz & Metz (2014). Both are from prior knowledge and were not re-checked here.
- A CBS thesis finds gold dropping around London fixing times in the years of alleged manipulation ([CBS thesis](https://research.cbs.dk/en/studentProjects/gold-price-dynamics-around-the-clock/)).
- Post-2015 evidence of a persistent edge is thin. The 15:00 London PM auction falls at 10:00 New York time, together with US 10:00 ET data (ISM, consumer confidence, JOLTS), so volatility there mixes the auction with macro news.

**Evidence rating.** M for intraday volatility and liquidity structure; W for a persistent directional edge.

**MT5.** Native, with no external data needed.
- Convert London times with `TimeGMT()` plus UK DST rules; do not assume the broker's server time.
- Draw vertical markers at 10:30 and 15:00 London. Also mark the **COMEX settlement window (13:29-13:30 ET)**, the London close, and the Shanghai fixes.
- The indicator runs an event study: mean and median returns and range from −30 to +30 minutes around each auction over the last N days.

### 2.12 Intraday behaviour by session

**Evidence**
- Blose, Gondhalekar & Kort (2018) find **overnight returns significantly positive and day returns significantly negative** across COMEX GC, the London fix, miners, and gold funds ([Springer, J. Econ. & Finance](https://link.springer.com/10.1007/s12197-017-9403-0)).
- A CBS thesis finds a "hat-shaped" seasonality, with gold appreciating in Eastern hours and depreciating for the rest of the day ([PDF](https://research-api.cbs.dk/ws/portalfiles/portal/59803241/651553_Thesis_Contract_13383.pdf)).
- Hauptfleisch, Putniņš & Lucey (2016) find **New York futures lead price discovery** on average ([J. Futures Markets](https://opus.lib.uts.edu.au/bitstream/10453/41414/4/GoldILS%20JFutMkt%20Forthcoming.pdf)).
- The July 2026 FXStreet piece observed that gold was up year-to-date in Asian hours and down in Western hours ([FXStreet](https://www.fxstreet.com/analysis/a-strange-dichotomy-gold-up-on-the-year-in-asian-markets-down-big-in-the-west-202607131959)).
- Session-specific overview ([AZ Big Media](https://azbigmedia.com/business/when-do-global-sessions-move-gold-prices-most/); low-quality source).

**Evidence rating.** M. The Asia-bid / West-offer split recurs but flips sign by regime.

**MT5.** Native. "Session Return Decomposition":
- Split each day into Asia (about 23:00-07:00 London), London (07:00-12:00/13:30) and NY (13:30-21:00).
- Plot cumulative returns per session over a rolling 20/60/250 days.
- Report which session "owns" the trend, plus each session's average true range share.

### 2.13 US data releases (calendar)

**Evidence**
- 5-minute spot-gold event studies show **CPI most strongly linked** to short-run gold volatility, with payrolls and unemployment in the middle ([Atlantis Press](https://www.atlantis-press.com/article/126008582.pdf)).
- FXStreet's NFP studies at 15-minute, 1-hour and 4-hour windows find larger reactions to *weaker-than-expected* prints and a weakening link by hour 4 ([FXStreet NFP study](https://www.fxstreet.com/analysis/us-april-nonfarm-payrolls-preview-analyzing-gold-price-reaction-to-nfp-surprises-202405021000)).
- The sign depends on the Fed regime. In 2022 and 2026, hot inflation meant higher yields and lower gold. A "hot CPI → gold up" (inflation-hedge) reaction is rare in hiking regimes ([BullionVault](https://www.bullionvault.com/gold-news/opinion-analysis/trading-gold-runaround-now-01312023)).
- Rough ranking for gold: CPI and core PCE, NFP and unemployment, FOMC decision and press conference (plus SEP dots), retail sales, ISM, jobless claims, and Fed-chair speeches.

**Evidence rating.** S for volatility; M for direction, conditional on surprise sign and regime.

**MT5.** Native **built-in economic calendar** (`CalendarCountryById`, `CalendarEventByCountry("US")`, `CalendarValueHistory`, `CalendarValueLast`; `MqlCalendarValue` has `actual_value`, `forecast_value`, `prev_value` and `impact_type`). These work in indicators. However, the calendar is **not available in the Strategy Tester** (prior knowledge), so backtests need the history exported to CSV first. The indicator shows:
- event markers;
- a standardized surprise (actual − forecast)/σ;
- an event-study panel of the gold move at +5, +15 and +60 minutes, split by surprise sign;
- a "do not trade" shading of ±N minutes around high-impact events.

### 2.14 Monthly seasonality

**Evidence**
- **January** is the most consistently cited strong month ([BullionVault](https://www.bullionvault.com/gold-news/infographics/annual-gold-price-pattern-year), [Perth Mint](https://www.perthmint.com/news/investor/investor-knowledge/does-gold-perform-stronger-at-certain-times-of-the-year/), [WGC "January effect"](https://gold.org/goldhub/gold-focus/2023/12/you-asked-we-answered-is-there-a-january-effect-for-gold)).
- **March** is most often the weakest, with April second (LBMA-based since 1975). 2026 fits: March was -12%.
- August is the best Q3 month since 2000 ([StoneX](https://www.stonex.com/en/insights/gold-s-august-advantage-rests-on-a-quarter-century-of-seasonal-data/)).
- Strength runs roughly from Sep or mid-Dec through Feb ([Mining.com](https://www.mining.com/web/gold-seasonality-chart-points-to-strong-gains-sept-through-february/), [Capital.com](https://capital.com/gold-vs-us-dollar-seasonality-trends-what-are-the-best-and-worst-months-for-investing)). May-Jul is weak.
- Sources contradict each other on September.
- Monthly means are small relative to monthly volatility; January's range includes a -13.6% month.

**Evidence rating.** W. Use it only as a tie-breaker or bias label.

**MT5.** Native. Compute from `CopyRates(PERIOD_MN1/D1)`:
- a month × year heatmap, with mean, median, hit-rate and t-stat per month;
- the same by weekday and by hour (broker time converted to GMT);
- a display of the current month's historical stats in the corner.

---

## 3. Recommended architecture for the MT5 suite

1. **Data Service (`GoldDataService.mq5`, Service type).** On a schedule, call `WebRequest` and write `Common\Files\gold\*.csv`. Sources and cadence:
   - FRED: `DFII10`, `DFII5`, `T10YIE`, `DGS2`, `DGS10` (daily).
   - CFTC COT gold (weekly, Saturday).
   - SPDR GLD holdings (daily).
   - GPR daily (weekly, Monday).
   - Manual-drop CSVs: WGC central banks, WGC ETF regional flows, SGE benchmark, GC options open interest, festival dates.

   All URLs must be whitelisted in the terminal options.
2. **Native indicators, no external data.** DXY or synthetic DXY correlation and beta; session decomposition; LBMA, COMEX-settlement and SGE time markers; calendar event study and surprise; seasonality heatmap.
3. **CSV-driven indicators.** Real-yield beta and fair-value residual; COT index; ETF flow z-score; SGE premium; GPR z-score; options strike lines (after basis adjustment); a central-bank regime flag.
4. **Composite "Driver Dashboard".** A table panel with each driver's current z-score, rolling 60-day correlation with gold, and a GRAM-style contribution estimate (beta × Δdriver). The point is to show which drivers are currently in control, which in this cycle switched from flows and momentum (2024-25) to rates and the USD (2026).
5. **Anti-look-ahead rules.** Stamp every external series at its *publication time*, not its as-of date:
   - COT: Friday 15:30 ET.
   - FRED TIPS: next business day.
   - WGC monthly: about 5 business days into the month.
   - GPR: Monday.

---

## 4. Source list (primary first)

- WGC: [GDT Q3 2026 central banks](https://www.gold.org/goldhub/research/gold-demand-trends/gold-demand-trends-q3-2026/central-banks), [GDT Q3 2026 investment](https://www.gold.org/goldhub/research/gold-demand-trends/gold-demand-trends-q3-2026/investment), [ETF flows Oct 2026](https://www.gold.org/goldhub/research/gold-etfs-holdings-and-flows/2026/11), [ETF flows Sep 2026](https://www.gold.org/goldhub/research/gold-etfs-holdings-and-flows/2026/10), [ETF holdings data](https://www.gold.org/goldhub/data/global-gold-backed-etf-holdings-and-flows), [GRAM](https://www.gold.org/goldhub/tools/gold-return-attribution-model), [Outlook 2026](https://www.gold.org/goldhub/research/gold-outlook-2026), [Mid-Year Outlook 2026](https://www.gold.org/goldhub/research/gold-mid-year-outlook-2026), [COMEX net long](https://www.gold.org/goldhub/data/comex-net-long-positioning), [China Oct 2026](https://www.gold.org/goldhub/gold-focus/2026/11/china-gold-market-update-robust-demand-october), [India Q3 2026](https://www.gold.org/goldhub/research/gold-demand-trends/gold-demand-trends-india-focus-q3-2026), [India May 2026 duty](https://www.gold.org/goldhub/gold-focus/2026/05/india-gold-market-update-import-tightening), [March 2026 commentary](https://www.gold.org/goldhub/research/gold-market-commentary-march-2026)
- Official and benchmark: [LBMA Gold Price](https://www.lbma.org.uk/prices-and-data/lbma-gold-price/lbma-gold-price), [IBA methodology](https://www.ice.com/publicdocs/LBMA_Gold_Price_and_LBMA_Silver_Price_Calculation_Methodology.pdf), [CFTC COT historical](https://cftc.gov/MarketReports/CommitmentsofTraders/HistoricalCompressed/index.htm), [GPR data](https://www.matteoiacoviello.com/gpr.htm), [AI-GPR](https://www.matteoiacoviello.com/ai_gpr.html)
- Research: [BIS WP 1380](https://www.bis.org/publications/working-paper-1380-chasing-el-dorado-gold-under-shifting-geopolitical-and-financial-condition), [BIS QR Mar 2026 on leveraged retail in the gold and silver boom/bust](https://www.bis.org/publications/qr-202603/boom-and-bust-recent-silver-and-gold-rush-role-leveraged-retail-investors) (not read; blocked), [Caldara & Iacoviello AER](https://www.aeaweb.org/doi/10.1257/aer.20191823), [Blose et al. 2018](https://link.springer.com/10.1007/s12197-017-9403-0), [Hauptfleisch, Putniņš & Lucey 2016](https://opus.lib.uts.edu.au/bitstream/10453/41414/4/GoldILS%20JFutMkt%20Forthcoming.pdf), [CBS thesis](https://research.cbs.dk/en/studentProjects/gold-price-dynamics-around-the-clock/), [Atlantis Press macro-news study](https://www.atlantis-press.com/article/126008582.pdf)
- Sell-side and press: [RBC regime change](https://www.rbcwealthmanagement.com/en-us/insights/golds-regime-change), [Heraeus via Kitco](https://www.kitco.com/news/article/2026-11-18/gold-price-follows-dollar-short-term-real-yields-over-long-haul-heraeus), [CME OpenMarkets on gold vs USD](https://www.cmegroup.com/openmarkets/metals/2025/Gold-and-the-US-Dollar-An-Evolving-Relationship.html), [StoneX COT](https://www.stonex.com/en/insights/commodity-futures-positioning-gold-silver-crude-oil-cot-report-3-march-2026/), [StoneX August seasonality](https://www.stonex.com/en/insights/gold-s-august-advantage-rests-on-a-quarter-century-of-seasonal-data/), [FXStreet Asia/West dichotomy](https://www.fxstreet.com/analysis/a-strange-dichotomy-gold-up-on-the-year-in-asian-markets-down-big-in-the-west-202607131959), [Cointelegraph worst week since 1983](https://cointelegraph.com/news/gold-sees-biggest-weekly-fall-in-43-years)

# Research: "Where buyers and sellers are sitting, and how many" — Order Book / Liquidity Map for MT5

Scope: what the user most likely means, what MT5 can do on its own for XAUUSD and forex on a retail broker, which outside data exists, whether a server is needed, and a concrete design for a second indicator next to `Indicators/SMC_ICT_Structure_Pro.mq5`.

> Research note: `www.mql5.com` and `developer.oanda.com` could not be fetched directly from the research sandbox (network allow-list). Their content was taken from web-search results, which quote those pages. Items marked **(verify)** could not be confirmed from a primary source. Test them on the user's own account before building on them.

---

## 1. What the user most likely means

The user wants to see **"future orders" (pending orders that have not filled yet), split into buyers and sellers, at each price level, with a size or count**. In order of fit, that is:

| Concept | Shows pending orders by price? | Buyer/seller split? | "How many"? | Available for spot XAUUSD on a retail MT5 broker? | Fit |
|---|---|---|---|---|---|
| **Retail Order Book** (OANDA Order Book, FXSSI Order Book) | **Yes**: pending limit/stop orders per price bucket | **Yes**: long vs short orders, above and below price | **Yes**: % of orders per bucket (FXSSI also shows SL/TP clusters) | Yes, as outside data (updates every 5–20 min) | **Best match** |
| **Depth of Market / Level 2** (MT5 DOM, `MarketBookGet`) | Yes: live bid/ask ladder | Yes | Yes: volume per level | **Usually not**: OTC CFD brokers send no real depth, or only their own quotes | Exact concept, rarely available |
| **Liquidity heatmap** (Bookmap-style, DOM over time) | Yes, over time | Yes | Brightness = size | Only if DOM exists (futures, e.g. COMEX GC) | Same data as DOM, drawn as a heatmap |
| **Position Book** (OANDA) / sentiment (Myfxbook, Dukascopy SWFX) | No: open positions, not pending orders | Yes: % long / short | Yes: %, lots, counts (Myfxbook) | Yes (outside data) | Partial: "who is in", not "who is waiting" |
| **Liquidation heatmap** (Coinglass, crypto) | Estimated levels where forced exits sit | Long vs short liquidations | Modelled size | Crypto only; the *method* (model stops from entries and leverage) can be copied | Same idea, estimated |
| **Stop-loss cluster / liquidity pool estimation** (ICT BSL/SSL, equal highs/lows, round numbers) | Estimated | Yes (buy stops above highs, sell stops below lows) | Relative score only | **Yes, client-side** | Best possible without outside data |
| **Volume Profile / Market Profile** (POC, VAH, VAL, HVN/LVN) | No: *past* traded volume by price | Only with delta | Tick-volume amount | Yes, client-side | Where trading *happened*, not where orders *wait* |
| **Footprint / cluster chart, delta, cumulative delta** | No: past aggressive buys/sells per price | Yes (aggressor side) | Yes | Estimated only (forex/CFD ticks have no trade side) | Past flow |
| **VWAP bands** | No | No | No | Yes | Reference levels only |

**Conclusion:** the name the user is probably trying to remember is the **"Order Book" indicator**: the **FXSSI Order Book** or **OANDA Order Book (and Position Book)**. These are the well-known retail forex/gold tools that show pending orders and open positions by price, split into buy and sell, as percentages. The other names are **"Depth of Market (DOM)"** and its time-lapse view, the **"liquidity heatmap" (Bookmap)**. On a typical MT5 CFD broker, those are not available for XAUUSD.

Sources: [FXSSI Order Book tool](https://fxssi.com/tools/order-book), [FXSSI MT4/MT5 Order Book indicator](https://fxssi.com/fxssi-order-book-mt4), [FXSSI: is there an order book in forex?](https://fxssi.com/stock-exchange-order-book-exist-forex-market), [OANDA Order Book & Position Book tool](https://www.oanda.com/bvi-en/oanda-labs/order-book-position-book-tool/), [OANDA order book explained](https://www.oanda.com/us-en/trade-tap-blog/analysis/technical/oanda-order-book-explained-how-to-track-client-orders-and-positions-live), [Bookmap heatmap overview](https://bookmap.com/learning-center/getting-started/liquidity-heatmap/heatmap-overview), [LuxAlgo: resting liquidity heatmap](https://www.luxalgo.com/library/concept/resting-liquidity-liquidity-heatmap.md).

---

## 2. MT5 feasibility, item by item

### 2.1 Depth of Market (`MarketBookAdd` / `MarketBookGet` / `OnBookEvent`)
- The API exists and works in **indicators** (subscribe with `MarketBookAdd`, receive `OnBookEvent`, read `MarketBookGet`). It gives the **current** ladder only, with no history. History can only be recorded from the moment the program starts. ([MQL5 book: Depth of Market](https://www.mql5.com/en/book/automation/marketbook), [MarketBookAdd docs](https://mql5.com/en/docs/marketinformation/marketbookadd), [MQL5 Cookbook: own DOM](https://Mql5.com/en/articles/1793))
- **Retail forex/CFD XAUUSD:** usually empty or synthetic. A recent report from an IC Markets MT5 account: `MarketBookAdd("XAUUSD")` returns false with error **4901 `ERR_BOOKS_CANNOT_ADD`**, and `SYMBOL_TICKS_BOOKDEPTH = 0`, even though the manual DOM window opens. On OTC symbols, the DOM window is mainly a one-click trading panel built from the broker's own quotes. ([forum 510727](https://www.mql5.com/en/forum/510727), [forum 35375](https://www.mql5.com/en/forum/35375/1024549))
- **Real depth for gold** exists only on exchange-connected MT5 (for example futures brokers routing **COMEX GC/MGC**, such as AMP Futures via CQG), and it needs paid CME market-data subscriptions. ([MT5 for AMP Futures](https://www.mql5.com/en/forum/191611), [MT5 brokers with CME/COMEX](https://mql5.com/en/forum/97759), [Sierra Chart: CME depth fees via AMP](https://www.sierrachart.com/SupportBoard.php?ThreadID=59371))
- **Design implication:** the indicator should *probe* `SymbolInfoInteger(_Symbol, SYMBOL_TICKS_BOOKDEPTH) > 0 && MarketBookAdd(_Symbol)`. When the probe succeeds, it records a real DOM heatmap. Otherwise it falls back to estimation.

### 2.2 Tick volume vs real volume
- On forex/CFDs, `tick_volume` counts **price updates**, not contracts. `real_volume` / `SYMBOL_VOLUME_REAL` is 0, or holds the broker's own internal flow, which is not market-wide. ([MQL5 blog: what tick volume is](https://www.mql5.com/en/blogs/post/774938), [MQL5 blog: when to trust tick volume](https://www.mql5.com/en/blogs/post/779009), [forum: real volume of a symbol](https://www.mql5.com/en/forum/165251), [fxnx: XAUUSD tick volume](https://fxnx.com/en/blog/xauusd-tick-volume-mt5-what-bars-actually-count))
- Evidence that tick volume tracks real volume is mixed. Vendor studies report correlations of about 0.8–0.9 ([FXVolume study PDF](https://c.mql5.com/forextsd/forum/145/fxvolume_tick_volume_vs_real_volume_study_1.pdf)). EarnForex found tick volume largely uncorrelated with CME 6E volume and inconsistent between brokers ([EarnForex](https://www.earnforex.com/blog/do-you-believe-in-forex-tick-volume/)). **Use tick volume as an activity proxy (relative), never as "number of orders".**

### 2.3 `CopyTicks` and tick flags
- `MqlTick` has `bid, ask, last, volume, volume_real, time_msc, flags`. `TICK_FLAG_BUY` (32) and `TICK_FLAG_SELL` (64) mark **exchange trades**. Forex/CFD feeds either never set them, or set **both at once** (flags = 96), so they carry no aggressor information. ([MQL5 book: MqlTick](https://mql5.com/en/book/applications/timeseries/timeseries_ticks_mqltick), [forum: decompose tick volume into buy/sell](https://www.mql5.com/en/forum/293921), [CopyTicks testing thread](https://www.mql5.com/en/forum/396877/page7), [MQL5 blog: footprint from raw ticks](https://www.mql5.com/en/blogs/post/774467))
- Therefore, on XAUUSD CFD the buy/sell split must be **estimated** with the tick rule (mid-price up = buy, down = sell). That is a quote-direction proxy, not true aggressor volume.
- `CopyTicks`/`CopyTicksRange` with `COPY_TICKS_INFO` (bid/ask changes) works in indicators. Request bounded ranges (for example, the last N hours), because the history download is synchronous on first call.

### 2.4 What can be computed purely client-side
| Feature | Client-side? | Quality on XAUUSD CFD |
|---|---|---|
| Volume profile (tick count per price bin), POC/VAH/VAL, HVN/LVN | Yes | Good (relative activity) |
| Buy/sell split, delta, cumulative delta, footprint | Yes (tick rule) | Estimated (quote direction) |
| VWAP (tick-volume weighted) + σ bands | Yes | Good as a reference |
| Estimated stop clusters / liquidity pools (swings, equal highs/lows, PDH/PDL, round numbers) | Yes | Heuristic, but grounded (see Osler, §4.3) |
| Modelled "liquidation/stop map" from entries (Coinglass-style) | Yes | Heuristic |
| Real pending orders / real counts | **No**: needs outside data (§3) or real DOM | — |

---

## 3. External data sources

### 3.1 OANDA v20 REST: `orderBook` and `positionBook` (best structured source)
- **Endpoints:** `GET /v3/instruments/{instrument}/orderBook` and `GET /v3/instruments/{instrument}/positionBook`, with optional `time=` for historical snapshots. Hosts: `https://api-fxpractice.oanda.com` (practice) and `https://api-fxtrade.oanda.com` (live). ([oandapyV20: orderBook](https://oanda-api-v20.readthedocs.io/en/latest/endpoints/instruments/instrumentorderbook.html), [oandapyV20: positionBook](https://oanda-api-v20.readthedocs.io/en/latest/endpoints/instruments/instrumentpositionbook.html), [tessl v20 instruments](https://tessl.io/registry/tessl/maven-oanda--v20/files/docs/instruments.md))
- **Response:** `{ orderBook: { instrument, time, unixTime, price, bucketWidth, buckets: [ { price, longCountPercent, shortCountPercent } ] } }`. All numbers are strings. The *position* book has the same shape. Values are **percent of OANDA clients' orders (or positions) per bucket**, not lots.
  - Order book reading: long orders **below** price = buy limits ("buyers waiting"). Long orders **above** price = buy stops (breakout entries and short stop-losses). Short orders **above** price = sell limits. Short orders **below** price = sell stops (long stop-losses).
- **Auth:** Bearer personal access token, created under My Account → Manage API Access. A practice (demo) account is free and reported to have full API access. The v20 API is not offered to some divisions (e.g. *OANDA Global Markets*, per a wrapper's README). **(verify for the user's region)** ([OANDA: generate API token](https://help.oanda.com/us/en/faqs/rest-v20-api-troubleshooting-guide.htm), [OANDA dev: authentication](https://developer.oanda.com/rest-live-v20/authentication), [ichimoku vignette: practice gives full API access](https://cran.r-project.org/web/packages/ichimoku/vignettes/xoanda.html), [Oanda-Go README](https://github.com/davidhintelmann/Oanda-Go))
- **Instruments:** order book data exists only for a subset ("certain major pairs", per [ichimoku docs](https://shikokuchuo.net/ichimoku/reference/oanda_orders.html)). OANDA's MT5 order-book indicator lists **XAU/USD and XAG/USD among the 16 instruments open to non-premium clients**, so XAU_USD is very likely covered. **(verify with one API call)** ([OANDA MT5 Order Book PDF](https://help.oanda.com/bvi/en/Resources/PDF/MR-4478%20Order%20Book_MT4%20removed_v3.pdf))
- **Update frequency:** snapshot-based. Sources disagree: 20-minute cycles ([oanda.jp](https://www.oanda.jp/lab-education/info/web_orderbook/)), 5 min for premium / 15 min for non-premium in the MT5 indicator ([OANDA PDF](https://help.oanda.com/bvi/en/Resources/PDF/MR-4478%20Order%20Book_MT4%20removed_v3.pdf)), and 30 min on the web tool ([OANDA CFD tools](https://www.oanda.com/bvi-en/cfds/tools/orderbook)). **Plan for 5–20-minute snapshots.** Polling every 1–5 min is enough. The response's `time` field shows when the snapshot is new.
- **Cost:** API access is free with an OANDA account (practice is enough for reading books, **verify**). No data fee.
- **Shortcut:** if the user's MT5 broker *is* OANDA, OANDA's own **"Order Book" MT5 premium indicator** (`OANDA_Order_Book_EN.ex5`, needs "Allow DLL imports") does exactly this for free on live and demo accounts. ([OANDA MT5 premium indicators](https://oanda.com/bvi-en/cfds/platforms/mt5-premium-indicators))
- **Caveat:** the data is **OANDA clients only**, and OANDA's XAU_USD price differs slightly from the user's broker. Re-anchor the buckets (see §4.5).

### 3.2 FXSSI Order Book
- Aggregates pending orders (including SL/TP) and open positions **from several retail brokers**, plus "Stop Loss Clusters", "Profit Ratio" and similar tools. Data refreshes **every 20 minutes**, 1–3 min after :00/:20/:40. The MT4/MT5 indicators need a **Pro or Pro+ subscription** (paid; check fxssi.com for current prices; there is a free trial). ([FXSSI FAQ](https://fxssi.com/faq), [FXSSI Pro Pack](https://fxssi.com/fxssi-sentiment-pro-pack), [Patch notes](https://fxssi.com/patch-notes-fxssi-pro), [Order Book indicator](https://fxssi.com/fxssi-order-book-mt4))
- **No public developer API was found.** The data reaches MT5 only through FXSSI's own compiled indicators. Scraping the website would likely breach its terms, so it is not recommended. **Practical option:** if the user wants FXSSI's data, they subscribe and use FXSSI's indicator *alongside* ours.

### 3.3 Myfxbook Community Outlook
- API flow: `login.json` → `session` → `get-community-outlook.json?session=…`. It returns all symbols in one call (no per-symbol filter), with % long/short, long/short lots, position counts, and **`avgLongPrice` / `avgShortPrice`**. **Free: 100 requests / 24 h** (one poll every 15 min = 96/day). Paid: about 2,880 / 24 h. Sessions are IP-bound. ([Myfxbook API](https://MyFXBook.com/api), [forum: outlook scraping/login](https://www.myfxbook.com/community/programming/community-outlook-data-scraping/2555208,1), [forum: per-symbol filtering](https://www.myfxbook.com/de/community/programming/get-only-certain-symbols-data/2598397,1), [Outlook page](https://myfxbook.com/community/outlook))
- **Has no per-price distribution**, so it does not show "where" orders sit. It is still useful as two lines (average long entry, average short entry) and a % long/short gauge. XAUUSD is included.

### 3.4 Dukascopy SWFX Sentiment Index
- Long/short share of liquidity *consumers* vs *providers* on Dukascopy's ECN. It updates about every 30 min, is web/widget only, and **no public API was found**. Gold coverage was not confirmed. Low priority. ([SWFX Sentiment](https://www.dukascopy.com/swiss/english/marketwatch/sentiment/))

### 3.5 Crypto liquidation heatmaps (Coinglass)
- Not available for gold or forex. The **method** is the useful part: estimated entries × leverage tiers → projected liquidation prices, stacked into bright bands, with a band removed once price sweeps it. That carries over directly to a "stop map" built from estimated entries (§4.4). ([Coinglass liquidation heatmap API](https://docs.coinglass.com/v3.0/reference/liquidation-heatmap), [Dextools guide](https://www.dextools.io/tutorials/how-to-read-liquidation-maps-in-crypto-guide-2026), [Coinglass: using liqmap](https://coinglass.com/learn/how-to-use-liqmap-to-assist-trading-en))

### 3.6 Can MT5 call these APIs directly? `WebRequest` rules
- **`WebRequest` is NOT allowed in indicators.** It returns **error 4014 ("function is not allowed for call")**. The reason: the call is synchronous, and all indicators on a symbol share one thread, so a slow request would freeze them. It works in **Expert Advisors and scripts**. It is **disabled in the Strategy Tester**. **Services** run in their own thread, and community sources use `WebRequest` in them (**verify** on the user's build). ([MQL5 docs: WebRequest](https://www.mql5.com/en/docs/network/webrequest), [French docs, error 4014](https://www.mql5.com/fr/docs/network/webrequest), [forum: HTTP from an indicator](https://www.mql5.com/en/forum/432897), [forum: error 4014 alternatives](https://www.mql5.com/en/forum/472982), [MQL5 book: HTTP](https://www.mql5.com/en/book/advanced/network/network_http), [MQL5 Cookbook: Services](https://Www.Mql5.com/en/articles/11826), [MQL4 docs: not in tester](https://docs.mql4.com/common/WebRequest))
- **Whitelist:** Tools → Options → Expert Advisors → "Allow WebRequest for listed URL" → add `https://api-fxpractice.oanda.com` (or `https://api-fxtrade.oanda.com`) and `https://www.myfxbook.com`. Only standard ports (80/443) are usable without extra setup.
- The alternative is a DLL (WinInet) inside the indicator. It needs "Allow DLL imports", cannot be sold on the Market, and also blocks the thread. **Not recommended.**

### 3.7 Is a server needed?
**No, not for OANDA or Myfxbook.** Both are plain HTTPS + JSON, and an MT5 **EA or Service** can call them directly. Because the *indicator* cannot call `WebRequest`, the minimum is a **two-program combo**: a feeder (EA or Service) plus the indicator.

A small relay server is needed **only** if one of these applies:
1. The token must not live on the trading PC, or many terminals/users share one feed. (A personal token in EA inputs is stored in plain text in `.set`/profile files.)
2. The user wants **history** of order-book snapshots kept 24/7, including while MT5 is closed, for backtests. (`WebRequest` cannot run in the Strategy Tester. A server or recorder can write files that the tester reads.)
3. A source needs logins, cookies, or HTML parsing (e.g. a web-only source), or rate limits must be shared (Myfxbook free tier: 100 calls/day per account).
4. The user runs MT5 on Mac/Wine, where `WebRequest` sometimes misbehaves ([forum 482661](https://www.mql5.com/en/forum/482661)).

---

## 4. Recommended design: `OrderFlow_Liquidity_Map.mq5`

### 4.0 Architecture
```
            +----------------------- MODE A: no server (default) -------------------------+
 MT5 ticks  |  OrderFlow_Liquidity_Map.mq5 (indicator)                                    |
 CopyTicks->|   1. tick volume profile + POC/VAH/VAL + HVN/LVN                            |
 CopyRates  |   2. buy/sell split (tick rule) -> per-bin delta, bar delta, cum. delta     |
            |   3. resting-liquidity / stop-cluster estimator -> "buyers" / "sellers" map |
 DOM (if)-->|   4. optional real DOM recorder (only if SYMBOL_TICKS_BOOKDEPTH > 0)        |
            |   5. renderer: right-edge two-sided histogram + optional heatmap (CCanvas) |
            +-----------------------------------^---------------------------------------+
                                                | reads every 30 s (OnTimer)
            +--------------- MODE B: optional real retail order book -------------------+
            |  OF_BookFeeder.mq5 (EA on any one chart, or a Service)                     |
            |   OnTimer 60-300 s -> WebRequest OANDA orderBook + positionBook           |
            |   (+ Myfxbook outlook every 15 min) -> parse JSON                         |
            |   -> write  MQL5\Files\Common\OFLM\<SYMBOL>_orderbook.csv (FILE_COMMON)   |
            |   -> GlobalVariableSet("OFLM_<SYM>_stamp", unixTime) as change flag       |
            +---------------------------------------------------------------------------+
            (Mode B+, optional) tiny Python relay on a VPS polls the APIs, keeps history,
            serves /book/XAUUSD.csv -> feeder downloads 1 URL instead of holding tokens.
```
- **Mode A**: zero setup. It works on any broker and is labelled "ESTIMATED".
- **Mode B**: the user creates a free OANDA practice account and API token, whitelists one URL, and attaches the feeder EA once. The indicator then switches the "buyers/sellers" histogram to **real OANDA client order percentages** and labels it "OANDA 14:20 UTC".
- **Mode B+ (relay)**: only for the reasons in §3.7. A $4–6/month VPS (or free tier), a ~60-line Python script (FastAPI/Flask + `requests`), polling every 5 min, keeping snapshots in SQLite.
- File transfer through `FILE_COMMON` is better than global variables, because GVs hold only doubles. A GV is used only as the "new data" stamp. Either can be read inside an indicator. ([forum: EA↔indicator data](https://mql5.com/en/forum/305876), [MQL5 book: terminal global variables](https://mql5.com/ja/book/common/globals))

### 4.1 Price grid (shared by all modules)
- `binSize`: input `InpBinPoints` (0 = auto). Auto = `max(SYMBOL_TRADE_TICK_SIZE, round_to_nice(ATR(14, current TF) × 0.10))`.
  - XAUUSD M15 ATR ≈ $6–10 → bin ≈ $0.50–1.00. EURUSD M15 ATR ≈ 8–12 pips → bin ≈ 1 pip. "Nice" steps: 1, 2, 2.5, 5 × 10^k.
- Range: from the lowest low to the highest high of the lookback, plus 1 ATR above and below. Cap at 400 rows. If there would be more, widen the bin.
- `bin(p) = floor((p - gridLow) / binSize)`.

### 4.2 Module 1: tick volume profile, POC / Value Area / HVN / LVN
- **Data:** `CopyTicksRange(_Symbol, ticks, COPY_TICKS_INFO, from_msc, to_msc)` for the profile window. Window input `InpProfileMode`: `SESSION` (default: from the broker-day start; for gold use the 23:00/00:00 server open), `VISIBLE_RANGE`, `LAST_N_BARS` (N = 300), or `WEEK`.
- **Weight per tick:** `w = (tick.volume_real > 0 ? tick.volume_real : 1)`. Add it to the bin of `mid = (bid + ask) / 2`.
- **Fallback** when tick history is missing: use M1 bars and spread `tick_volume` over the bins from low to high. Use a triangular weight peaking at the close (or uniform; input).
- **POC** = the bin with the highest volume (ties go to the bin nearest the profile's mid).
- **Value Area 70%** (`InpVAPercent = 70`), CBOT two-row method: start at the POC. Compare the sum of the next 2 bins above with the next 2 below, and add the larger pair. Repeat until the cumulated volume ≥ 70% of the total. VAH and VAL are the top and bottom bins. ([TradingView: Volume Profile concepts](https://www.tradingview.com/wiki/Volume_Profile))
- **HVN/LVN:** smooth the profile with a 5-bin Gaussian (σ = 1 bin). HVN = a local maximum with `v ≥ InpHVN = 1.5 ×` the mean. LVN = a local minimum with `v ≤ InpLVN = 0.4 ×` the mean, lying between two HVNs. HVNs act as magnets/support-resistance. LVNs are fast-move zones.
- **Naked POC:** store each previous session's POC and keep drawing it until price trades through it.

### 4.3 Module 2: buy/sell split, delta, footprint
- **Tick rule** (Lee–Ready style, applied to the mid-price):
  ```
  dm = mid[i] - mid[i-1]
  side = dm > 0 ? +1 : dm < 0 ? -1 : side_prev      // zero tick: carry sign
  if (InpWeightByMove) w *= MathMin(|dm| / tickSize, 5)  // optional
  if flags has exactly one of TICK_FLAG_BUY / TICK_FLAG_SELL -> use it instead
  if last > 0: last >= ask -> +1 ; last <= bid -> -1     (exchange feeds only)
  ```
- Per bin: `buyVol[b] += w` when side = +1, otherwise `sellVol[b] += w`. **Bin delta** = buy − sell. **Imbalance** is flagged when `buyVol[b] ≥ InpImb (3.0) × sellVol[b-1]` (diagonal, footprint convention), or the opposite way for sells.
- Per bar: bar delta = Σ side·w. **Cumulative delta** resets each session (input). Draw it in a sub-window, or show it only as a dashboard number to keep the indicator in the chart window. (A separate small `#property indicator_separate_window` companion is also possible.)
- **Bar-only fallback (no ticks):** Bulk Volume Classification: `buyFrac = Φ((close - open) / σ_Δ)`, where `σ_Δ` is the standard deviation of `(close - open)` over 100 bars. `buy = tick_volume × buyFrac`.
- **Absorption flag:** a bin with top-10% volume, |delta| ≥ 30% of its volume, and price that *fails* to move in the delta direction for 3 bars. This is a hint of large passive limit orders, i.e. "someone sitting there".
- **VWAP** (tick-volume weighted, session anchored) with ±1σ/±2σ bands. Optional. Uses the same tick loop.

### 4.4 Module 3: resting-liquidity / stop-cluster estimator (the "where they sit" map)
This module produces two price-indexed arrays: `buyers[b]` (buy orders waiting) and `sellers[b]` (sell orders waiting). Each bin contains:

| Order type | Where it sits | Counts as |
|---|---|---|
| Buy **limit** (dip buyers) | below price, at support / HVN / VAL / POC / bull OB | `buyers` below price |
| Buy **stop** (short SLs + breakout buys) | above swing highs, equal highs, PDH, round numbers | `buyers` above price (= ICT "buy-side liquidity") |
| Sell **limit** | above price, at resistance / HVN / VAH | `sellers` above price |
| Sell **stop** (long SLs + breakdown sells) | below swing lows, equal lows, PDL, round numbers | `sellers` below price (= ICT "sell-side liquidity") |

Score contributions (all relative; final display is normalised to 0–100 or to "× average"):

1. **Swing pivots** (two lengths, `InpPivotFast = 5`, `InpPivotSlow = 20`). For each *unswept* swing high H:
   `buyers[bin(H + off)] += Wpivot × touches^0.5 × volFactor × decay`.
   - `off = InpStopOffATR (0.10) × ATR` for stops placed beyond the level. Smear over ±1 bin with weights 0.25/0.5/0.25.
   - `Wpivot`: 1.0 (fast), 2.0 (slow).
   - `touches`: the number of highs within `InpEqTolATR (0.10) × ATR` (equal highs). 2+ touches = "EQH".
   - `volFactor = clamp(tickVol(pivot bar) / SMA20(tickVol), 0.5, 3)`.
   - `decay = exp(-ageBars / InpDecayBars (200))`.
   - Swing lows are mirrored into `sellers`.
2. **Session/period extremes:** PDH/PDL weight 2.5, PWH/PWL 3.0, Asia high/low 1.5, current session high/low 1.0. Same offset rule: stops go beyond the extreme.
3. **Round numbers** (Osler 2003: take-profits cluster *at* round numbers, stop-losses *just beyond* them). ([Osler, J. Finance 2003](https://ideas.repec.org/a/bla/jfinan/v58y2003i5p1791-1819.html), [NY Fed SR125](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr125.pdf), [Osler: stop-loss cascades SR150](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr150.pdf))
   - XAUUSD levels: `$100` (w 3.0), `$50` (2.0), `$10` (1.0), `$5` (0.5). Forex: `100 pips` (3.0), `50` (2.0), `20/25` (1.0), `10` (0.5).
   - At the level: limits/TPs. Below price this adds to `buyers` (buy limits/TP of shorts). Above price it adds to `sellers`.
   - Just beyond the level (`± InpRoundStopOff = 0.05 × ATR`, i.e. about $0.3–0.5 on gold): stops. Above the level this adds to `buyers` (buy stops). Below it adds to `sellers`.
4. **Profile-based limits:** `buyers[b] += Wprof × norm(profile[b])` for HVN/POC/VAL bins below price. `sellers[b]` gets the same for bins above price. `Wprof = 1.0`. Absorption bins (§4.3) get ×1.5.
5. **Entry-based stop model** (Coinglass-style; input `InpEntryModel = true`). Walk the last `InpEntryBars = 500` bars. Each bar's estimated buy volume opens longs at the bar's VWAP-ish price `p = (H+L+C)/3`, and its sell volume opens shorts.
   - Long stops: `sellers[bin(p - k_i × ATR)] += buyVol × s_i`.
   - Long take-profits: `sellers[bin(p + R_j × k_i × ATR)] += buyVol × t_j` (sell limits).
   - Shorts are mirrored into `buyers`.
   - Defaults: `k = {0.5, 1.0, 1.5, 2.0}`, `s = {0.15, 0.35, 0.30, 0.20}`, `R = {1, 2}`, `t = {0.6, 0.4}`. TP weight overall is 0.5× the SL weight.
6. **Consumption (sweeps):** whenever price trades through a bin (high ≥ bin for `buyers` above, low ≤ bin for `sellers` below), multiply that bin's estimated stop mass by `InpSweepKeep = 0.1`. The order was triggered, so the liquidity is gone. Mark the level "swept" (grey). This is what makes the map useful: **unswept bright bands = targets**.
7. **Final:** `score[b] = 100 × v[b] / max(v)`, separately for each side. The label also shows `"× avg"`: `v[b] / mean(v over non-zero bins)`.

> Honesty rule shown on the chart: in Mode A the numbers are **relative estimates ("liquidity score")**, not order counts. The legend says `ESTIMATED`.

### 4.5 Module 4: real data modes
- **Broker DOM** (if available): in `OnBookEvent`, take a `MarketBookGet` snapshot every `InpDomSnapMs = 1000` ms. Store `volume_real` per price in a ring buffer of `InpDomCols = 600` columns, which gives a Bookmap-style heatmap. When this mode is active, it replaces the estimated map (or blends with weight `InpDomBlend`).
- **OANDA order book** (Mode B). The indicator reads `<SYM>_orderbook.csv`: `snapshotUnix,refPrice,bucketWidth` followed by `price,longPct,shortPct` rows.
  - **Re-anchor:** `shift = brokerMidAt(snapshotUnix) - refPrice`. Get the broker mid from `CopyTicks` near that time, then add `shift` to each bucket price. This corrects the OANDA-vs-broker gold price difference (often $0.1–1).
  - **Mapping:** below current price, `longPct` → `buyers` (buy limits) and `shortPct` → `sellers` (sell stops = long SLs). Above price, `shortPct` → `sellers` (sell limits) and `longPct` → `buyers` (buy stops).
  - **Position book:** shown as a thin second histogram, with "trapped" positions highlighted (longs above price = underwater longs, whose stops are below).
  - **Staleness:** grey the data if the snapshot is older than `InpStaleMin = 45` min.
- **Myfxbook:** two horizontal lines (`avgLongPrice` green dashed, `avgShortPrice` red dashed) and a "% long / % short" bar in the dashboard. This is a contrarian sentiment cue.

### 4.6 Rendering
- **Right-edge two-sided histogram** (default): drawn from `OBJ_RECTANGLE` objects anchored to the future time area (`chart shift` on). Up to 120 rows are visible, merged if needed.
  - Bars run left of a vertical axis for `sellers` (red) and right of it for `buyers` (green). Length ∝ score.
  - The top 3 levels per side get a label: `"Buyers 87 (2.9× avg) — EQL+PDL stops"`, with the reason built from the contributing components.
  - The volume profile is drawn as a separate translucent histogram (grey) with POC (yellow), VAH/VAL (dashed), and HVN/LVN ticks.
- **Optional heatmap** (`InpHeatmap = true`): `CCanvas` (`#include <Canvas\Canvas.mqh>`) as an `OBJ_BITMAP_LABEL` covering the chart.
  - Each visible bar column × price bin pixel gets color `= palette(log1p(v) / log1p(vmax))`, with a blue → yellow → white gradient and alpha 0.35–0.8.
  - The history of the estimated map is stored per bar (ring buffer `bars × bins` as `float`, about 500 × 200 = 100 k floats).
  - Redraw on `CHARTEVENT_CHART_CHANGE` and on a new bar. Throttle to at most once every 500 ms.
- **Dashboard** (same style as `SMC_ICT_Structure_Pro`):
  - Mode (`ESTIMATED` / `BROKER DOM` / `OANDA hh:mm` + age).
  - Nearest buyer wall and seller wall (price, distance in ATR, score).
  - Buy/sell imbalance in ±2 ATR (`Σbuyers / (Σbuyers + Σsellers)`).
  - Session delta and cumulative delta trend.
  - POC/VAH/VAL. Myfxbook % long.
- **Performance:** full rebuild on a new bar. On each tick, update only the current bar's delta and profile bin. `CopyTicksRange` only from `lastTickMsc + 1`. Keep the object count under about 400.

### 4.7 Inputs (summary)
| Group | Input | Default |
|---|---|---|
| Grid | `InpBinPoints` (0 = auto ATR×0.10), `InpMaxRows` | 0, 400 |
| Profile | `InpProfileMode`, `InpProfileBars`, `InpVAPercent`, `InpHVN`, `InpLVN` | SESSION, 300, 70, 1.5, 0.4 |
| Delta | `InpWeightByMove`, `InpImb`, `InpCumDeltaReset` | false, 3.0, SESSION |
| Liquidity | `InpPivotFast/Slow`, `InpEqTolATR`, `InpStopOffATR`, `InpDecayBars`, `InpSweepKeep` | 5/20, 0.10, 0.10, 200, 0.1 |
| Round numbers | `InpRoundMajor/Minor` (auto: gold 100/50/10/5 $, FX 100/50/20/10 pips), `InpRoundStopOff` | auto, 0.05 ATR |
| Entry model | `InpEntryModel`, `InpEntryBars`, `k`, `s`, `R`, `t` | true, 500, see §4.4 |
| Real data | `InpUseDOM`, `InpUseOandaFile`, `InpFileName`, `InpStaleMin`, `InpUseMyfxbook` | auto, true, `OFLM\%SYM%_orderbook.csv`, 45, true |
| Display | `InpHeatmap`, `InpHistWidthPx`, `InpTopLabels`, colors | false, 160, 3 |
| Buffers for EA | 0: nearest buyer-wall price, 1: nearest seller-wall price, 2: imbalance (−1…+1), 3: bar delta | — |

### 4.8 Feeder EA sketch (Mode B)
```
input string InpToken   = "";                       // OANDA personal access token
input bool   InpPractice = true;
input string InpSymbols = "XAUUSD=XAU_USD,EURUSD=EUR_USD,GBPUSD=GBP_USD";
input int    InpPollSec = 120;
OnInit:  EventSetTimer(InpPollSec);
OnTimer: for each pair:
   url  = host + "/v3/instruments/" + oanda + "/orderBook";
   hdr  = "Authorization: Bearer " + InpToken + "\r\nAccept-Datetime-Format: UNIX\r\n";
   code = WebRequest("GET", url, hdr, 10000, empty, result, rhdr);   // -1 & err 4014/4060 -> URL not whitelisted
   if code == 200: parse "time","price","bucketWidth", buckets[] (simple string scan or JAson.mqh)
      keep only buckets within ±3% of price; write FILE_COMMON CSV atomically (write .tmp, then FileMove)
      GlobalVariableSet("OFLM_"+sym+"_stamp", unixTime)
   same for /positionBook -> <SYM>_positionbook.csv
   every 15 min (≤100/day): Myfxbook get-community-outlook.json -> <SYM>_myfxbook.csv
```
Symbol mapping must strip broker suffixes (`XAUUSD.m`, `GOLD`, `XAUUSD+`), so a user-editable map is needed. The user must whitelist the host and must not share `.set` files containing the token.

### 4.9 What the user must sign up for (Mode B only)
| Item | Needed for | Cost |
|---|---|---|
| OANDA practice (demo) account + personal API token | Real retail order/position book (XAU_USD + majors) | Free (region permitting, **verify**) |
| Myfxbook account (+ API session) | % long/short + average entry prices | Free (100 calls/day) |
| FXSSI Pro / Pro+ | Multi-broker order book + SL clusters, via FXSSI's own MT5 indicator (no API) | Paid subscription |
| VPS for relay (optional) | 24/7 history, shared token | ~$4–6 / month |
| CME futures broker on MT5 + market-data (optional) | **Real** gold DOM (COMEX GC/MGC) | Exchange data fees (monthly) |

---

## 5. Bottom line
- **What the user means:** a retail **"Order Book" indicator** (FXSSI / OANDA style): pending orders and positions per price, buyers vs sellers, in %. A close cousin is **Depth of Market / liquidity heatmap (Bookmap)**.
- **MT5 alone:** no real order data on a retail XAUUSD CFD (DOM is empty, real volume is 0, tick flags are useless). MT5 *can* compute tick volume profile, estimated delta, and a heuristic **liquidity / stop-cluster map** grounded in swing structure, equal highs/lows, PDH/PDL, round-number clustering (Osler), and an entry→stop model.
- **Server:** **not required.** OANDA and Myfxbook are plain HTTPS APIs that an **EA or Service** can call with `WebRequest`. Indicators cannot (error 4014), so use **EA/Service feeder → Common-folder file → indicator**. Add a relay only for token isolation, 24/7 history/backtesting, or multi-terminal sharing.
- **Build order:** (1) Mode A indicator (profile + delta + liquidity map + histogram/dashboard). (2) Feeder EA for OANDA orderBook/positionBook. (3) Myfxbook lines. (4) DOM/heatmap auto-mode. (5) Optional relay.

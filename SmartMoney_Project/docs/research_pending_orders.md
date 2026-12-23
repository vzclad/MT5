# Research: how to find pending orders, buyers, sellers and whales

**The goal:** where are buy and sell orders waiting, how many are there, and where are big players active?

**Key fact:** spot gold and forex have **no central exchange**. No single source can show *every* pending order in the market. Each method below sees one *slice* of the market, either a real slice (one broker's clients, or futures) or an estimate. Professionals combine several slices.

Status key: ✅ built · 🔶 needs a free external feed (EA) · 📝 manual input · ❌ not possible on a retail MT5 CFD account

---

## A. Real pending-order data (actual orders)

| # | Method | What it shows | Source / access | Status |
|---|---|---|---|---|
| 1 | **Depth of Market (DOM, Level 2)** | Live bid/ask volume at each price | Broker (`MarketBookGet`). Most gold/FX CFD brokers send nothing; real gold DOM needs a COMEX futures feed | ✅ auto-used when available (OrderFlow → BROKER DOM) |
| 2 | **Liquidity heatmap (Bookmap style)** | DOM recorded over time, so you can see walls appear and get pulled | Needs a real DOM | ✅ estimated version built (OrderFlow → LIQ HEATMAP) |
| 3 | **OANDA Order Book** | % of OANDA clients' **pending** buy/sell orders per price: buy limits below, buy stops above, sell limits above, sell stops below | OANDA v20 API, free demo token, refreshed every 5–20 min | 🔶 OANDA_OrderBook_Feeder → OrderFlow → OANDA BOOK |
| 4 | **OANDA Position Book** | Where OANDA clients' **open** positions were entered, including trapped longs and shorts | Same API | 🔶 → Whale panel ("trapped traders") |
| 5 | **FXSSI Order Book / SL-TP clusters / Profit ratio** | Pending orders, stop-loss and take-profit clusters from several brokers; % of traders in profit | FXSSI Pro (paid), own MT4/MT5 indicator, **no public API** | Use FXSSI's own indicator alongside ours |

## B. How many buyers and sellers (positioning and sentiment)

| # | Method | What it shows | Source | Status |
|---|---|---|---|---|
| 6 | **Myfxbook Community Outlook** | % long/short, **number of long and short positions**, **lots** on each side, **average entry price** of buyers and sellers | Free account, 100 calls/day | 🔶 SmartMoney_Data_Feeder → Whale + OrderFlow panels |
| 7 | **IG Client Sentiment** | % of IG clients long/short (counts clients, not size) | IG REST API (API key and IG account) | Not built: needs a key; possible later |
| 8 | **Dukascopy SWFX, Saxo, FXCM SSI** | Retail/ECN sentiment | Web pages only, or paid | Not built (no free API) |
| 9 | **COT report (CFTC)** | Weekly futures positions: large speculators (hedge funds), commercials, open interest | publicreporting.cftc.gov, free, no key | 🔶 → Whale panel (COT index) |
| 10 | **Contrarian rule** | When 60–80% of retail traders are on one side, big players are usually on the other | From #4, #6, #7 | ✅ in Whale Score |

## C. Options and futures positioning (institutional magnets)

| # | Method | What it shows | Source | Status |
|---|---|---|---|---|
| 11 | **FX option expiries (10am NY cut)** | Large strikes that act as **magnets** until expiry | DTCC data, published daily by investingLive / Newsquawk / FXStreet (no free API) | 📝 OrderFlow input `FX option expiries`, e.g. `1.0900:1.2B,1.0950:800M`, then the OPTION LVLS button |
| 12 | **Gold options: max pain, gamma exposure, call/put walls** | Modelled dealer-hedging levels | Vendors (FlashAlpha etc.), mostly paid | 📝 enter manually as levels (same input) |
| 13 | **Futures open interest + price matrix** | New longs, short covering, new shorts or long liquidation | CME (delayed / paid) | Not built |

## D. Estimating hidden orders from price and volume (works everywhere)

| # | Method | Logic | Status |
|---|---|---|---|
| 14 | **Stop-loss clusters** | Buy stops above swing highs and equal highs, sell stops below lows; more touches = more stops | ✅ OrderFlow map + SMC BSL/SSL |
| 15 | **Round numbers** (Osler 2003, NY Fed) | Take-profits cluster **at** round numbers; stops sit **just beyond** them | ✅ OrderFlow |
| 16 | **Entry-based stop model** (crypto liquidation-map method) | Each bar's volume opens trades; stops are placed at 0.5–2 ATR and targets at 1:2 | ✅ OrderFlow |
| 17 | **Stop run detection** | A wick through a pool and a close back inside = stops taken | ✅ OrderFlow heatmap "STOP RUN", SMC sweeps |
| 18 | **Volume profile** (POC, VAH, VAL, HVN) | Where most trading happened; limit orders often rest there | ✅ OrderFlow; naked POC in Whale |
| 19 | **Tick-rule buy/sell flow** | Mid price up tick = buyer initiated, down = seller initiated. If the broker sends real trade flags, those are used instead | ✅ OrderFlow "Tick flow 24h / 1h" |
| 20 | **Delta / CVD divergence** | Price makes a new extreme but buy/sell flow doesn't confirm it | ✅ Whale (CVD DIV) |
| 21 | **Absorption / iceberg clue** | Huge volume while price barely moves = a big passive order | ✅ Whale (ABS±); true icebergs need exchange data |
| 22 | **VSA / Wyckoff** | Climax, stopping volume, no supply/demand, spring/upthrust | ✅ Whale |
| 23 | **VWAP / Anchored VWAP** | Average institutional entry price since a session or swing | ✅ Whale |
| 24 | **OBV, A/D, Chaikin MF, Smart Money Index** | Hidden accumulation and distribution | ✅ Whale panel |

---

## How to read "how many buyers and sellers right now"
On the **OrderFlow panel**, read four independent answers together:

1. **Est. buyers/sellers (within 2 ATR):** the estimated resting liquidity balance near price.
2. **Tick flow 24h / 1h:** who is hitting the market now (aggressive buyers vs sellers).
3. **OANDA below/above price:** real pending buy limits and sell stops below price, and buy stops and sell limits above it (% of OANDA client orders).
4. **Retail traders (Myfxbook):** the real **count** of long vs short positions and lots, plus their average entry price.

When the **estimates and the real data agree**, the read is strong. When retail traders are heavily on one side, expect big players to push price toward that crowd's stops (shown in the liquidity heatmap).

## Honest limits
- No retail tool shows the **whole** market's orders. OANDA, Myfxbook and IG each show only their own clients.
- Tick volume and the tick rule are **proxies**. Real aggressor data exists only on exchange-traded futures.
- Option-expiry "magnets" and max pain are trader folklore with no published proof. Use them as context, not as signals.

## Sources
- LuxAlgo, resting liquidity / heatmaps: https://www.luxalgo.com/library/concept/resting-liquidity-liquidity-heatmap/
- TradingView, Liquidity Heatmap & Sweep Radar: https://tw.tradingview.com/script/Bhfc7tZ9-Liquidity-Heatmap-Sweep-Radar/
- Tick data needed for exact delta: https://in.tradingview.com/script/T2sdSlZh-Liquidity-Radar-Engine-MarkitTick/
- MQL5 volume heatmap article: https://www.mql5.com/en/articles/23550
- IG client sentiment API: https://net-labs.ig.com/reference/client-sentiment-related-market-id.html
- IG sentiment explained: https://www.ig.com/en/trading-strategies/_how-to-trade-using-ig-client-sentiment-240912
- FX option expiries (daily): https://investinglive.com/Orders/fx-option-expiries-for-19-june-10am-new-york-cut-20260619/
- Newsquawk expiries: https://www.newsquawk.com/headlines/notable-fx-option-expiries-for-todays-ny-cut-17th-november-2026
- FXSSI Order Book: https://fxssi.com/tools/order-book
- OANDA Order Book tool: https://www.oanda.com/bvi-en/oanda-labs/order-book-position-book-tool/
- Myfxbook API: https://MyFXBook.com/api
- CFTC public reporting: https://publicreporting.cftc.gov/stories/s/r4w3-av2u
- Osler, round-number clustering of stops and targets: https://ideas.repec.org/a/bla/jfinan/v58y2003i5p1791-1819.html
- Order flow overview: https://en.wikipedia.org/wiki/Order_flow_trading
- FlashAlpha gold gamma: https://flashalpha.com/articles/gold-options-gamma-exposure-why-gold-reacts-futures-hedging

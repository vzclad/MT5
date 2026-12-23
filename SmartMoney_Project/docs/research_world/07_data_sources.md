# 07 - Free / cheap positioning, sentiment and order data for Gold & FX (MT5 WebRequest -> CSV)

Research date: 2026-11-30. Already in use (not re-covered): OANDA v20 orderBook/positionBook, Myfxbook community outlook, CFTC COT (Socrata).

Legend: **ADD** = worth wiring into the EA/CSV pipeline now; **OPT** = optional / context feature; **SKIP** = no usable free programmatic access or low value.
"(verify)" = endpoint/field taken from third-party docs or prior knowledge; confirm with one live call before coding.

## MT5 constraints that drive the choices

- `WebRequest()` only works for URLs whitelisted in *Tools > Options > Expert Advisors*, does **not** run in the Strategy Tester, and is synchronous (call from `OnTimer`, not `OnTick`). It can send custom headers and POST bodies, so header-key auth (IG, Bearer tokens) and JSON POST (Hyperliquid) work.
- MQL5 cannot natively unzip or parse XLSX/PDF. Sources delivered as ZIP/XLSX/PDF (DTCC slices, CME bulletins, SPDR archive, WGC) need a small Python side-job that writes CSV into `MQL5/Files/Common`; JSON/CSV sources can be fetched directly by the EA.
- Some hosts geo-block (Binance futures returns HTTP 451 to US IPs) or bot-block (cmegroup.com behind Akamai). Test from the VPS that runs MT5.

## Summary table

| # | Source | Measures | Auth / cost | Free limit | Freshness | Rec |
|---|---|---|---|---|---|---|
| 1 | IG client sentiment | % of IG clients long/short per market (incl. spot gold, majors) | Free IG demo account + API key | ~30 non-trading req/min per account (verify) | Intraday, near real time | **ADD** |
| 2 | Binance USDT-M futures XAUUSDT / PAXGUSDT / XAUTUSDT | Funding, open interest, long/short account ratio, top-trader ratio, taker buy/sell | None (public) | 2400 weight/min per IP | 5 min (ratios), live (funding/OI) | **ADD** |
| 3 | Hyperliquid info API (PAXG, HIP-3 gold perps) | Funding, OI, premium vs oracle | None | ~1200 weight/min per IP | Live | OPT |
| 4 | CBOE delayed option quotes (GLD, SLV, FXE, UUP) | Full option chain: OI, volume, IV, greeks per strike -> put/call OI, gamma walls | None | Undocumented, be polite (1 call / 15 min) | 15-min delayed | **ADD** |
| 5 | FRED API | Real yields (DFII10), breakevens, broad USD index, GVZ (gold vol), VIX | Free API key | 120 req/min | Daily (1-day lag) | **ADD** |
| 6 | GDELT DOC 2.0 | News volume + average tone for any query (e.g. gold, Fed) | None | Undocumented; ~1 req / 5 s | 15 min | **ADD** (cheap feature) |
| 7 | SPDR GLD daily holdings | Tonnes held by largest gold ETF (institutional flow proxy) | None | n/a | Daily (06:00-06:30 NY next day) | **ADD** via Python |
| 8 | CME Daily Bulletin + Gold_Stocks.xls | Gold futures/options volume & OI by strike; COMEX registered/eligible stocks | None | n/a | Daily (prelim evening, final next day) | OPT via Python |
| 9 | DTCC PPD (SDR) slice files | Reported OTC FX option trades (strike, expiry, notional) -> expiry clusters | None | n/a | Intraday slices + daily cumulative | OPT via Python |
| 10 | Kalshi / Polymarket / Atlanta Fed MPT | Fed-path probabilities (FedWatch substitute) | None for public market data | Generous | Live (Kalshi/Poly), daily (Atlanta Fed) | OPT |
| 11 | Alpha Vantage NEWS_SENTIMENT | Scored news sentiment per ticker/topic (FOREX:USD etc.) | Free key | 25 req/day, 5/min | ~Hourly usable | OPT |
| 12 | Marketaux | Entity-level news sentiment (-1..1) | Free key | 100 req/day, 3 articles/req | Minutes | OPT |
| 13 | Finnhub | Forex news headlines, FX rates; sentiment endpoints are premium | Free key | 60 req/min | Live | OPT |
| 14 | Twelve Data | Prices incl. XAU/USD (redundant with broker feed) | Free key | 8 credits/min, 800/day | Live | SKIP |
| 15 | WGC Goldhub | ETF flows (weekly/monthly), central-bank holdings (monthly) | Free registration, XLSX | n/a | Weekly/monthly | OPT (regime only) |
| 16 | SGE / SHFE | Shanghai benchmark & premium; SHFE top-20 member long/short | None (scrape) | n/a | Daily | OPT via Python |
| 17 | Dukascopy SWFX sentiment | Dukascopy client long/short | Website/widget only | No API | 30 min | SKIP (OPT if scraped) |
| 18 | FXSSI | Aggregated multi-broker retail ratio, order book, SL clusters | Website free; MT4/MT5 Pro pack paid | No public API | ~minutes | SKIP (or buy indicator) |
| 19 | FXCM SSI / REST | Retail sentiment index | Premium data by email; public API deprecated | n/a | n/a | SKIP |
| 20 | Saxo OpenAPI | Own-account trading/market data only; no crowd sentiment endpoint | Free SIM | n/a | n/a | SKIP |
| 21 | CME FedWatch API / QuikStrike / DataMine | Fed probabilities; options analytics; EOD settlements | FedWatch EOD from ~$25/month; QuikStrike web-only; DataMine paid | n/a | EOD / intraday | SKIP (use #10 free) |
| 22 | Google Trends | Search interest (gold, recession...) | Official API is alpha, application-gated; pytrends unofficial | Heavy 429 throttling | Daily/weekly | SKIP |
| 23 | Gold "Fear & Greed" | JM Bullion proprietary composite | Web only | No API | Daily | SKIP (build own) |

---

## 1. IG client sentiment - ADD

- **What:** share of IG retail clients long vs short per underlying market (contrarian retail-crowd signal, same family as OANDA/Myfxbook but a different, large UK/EU/AU client base). Covers majors, crosses, spot gold, silver, indices.
- **Base URL:** live `https://api.ig.com/gateway/deal`, demo `https://demo-api.ig.com/gateway/deal` (a free demo account is enough for sentiment).
- **Auth:** header `X-IG-API-KEY: <key>` (create key in My IG > Settings > API keys). `POST /session` (Version: 2) with `{"identifier","password"}` returns headers `CST` and `X-SECURITY-TOKEN`; send both on every call (tokens expire after ~6 h idle, refresh by re-login). Also send `Accept: application/json; charset=UTF-8`, `Version: 1`.
- **Endpoints:**
  - `GET /clientsentiment/{marketId}` -> `{"marketId":"...","longPositionPercentage":61.0,"shortPositionPercentage":39.0}`
  - `GET /clientsentiment?marketIds=ID1,ID2,...` (batch; returns `clientSentiments[]`) (verify)
  - `GET /clientsentiment/related/{marketId}` (sentiment of related markets)
  - `marketId` is NOT the epic: read it from `GET /markets/{epic}` -> `instrument.marketId` (e.g. `EURUSD`; gold's id must be looked up). The reference page shows a hyphenated path `/client-sentiment/...`; most client libraries use `/clientsentiment/...` - test both once.
- **Limits:** non-trading request allowance per account and per app key (order of 30/min per account, 60/min per app - verify in the IG Labs FAQ). Polling 10-20 markets every 5-15 min is well inside.
- **Freshness:** intraday; IG shows the same numbers on its website/platform.
- **Reliability:** official, documented, stable for years. Main risk is session token handling in MQL5 (store CST/XST, re-login on 401).
- **CSV columns:** `ts_utc,source=IG,symbol,long_pct,short_pct`.

## 2. Binance USDT-M futures gold perps (XAUUSDT, also XAUTUSDT / PAXGUSDT) - ADD

The closest free analogue to broker positioning data for gold, with real-time leverage/crowding metrics at 5-minute resolution.
- **Base:** `https://fapi.binance.com` - public, no key. Weight limit 2400/min per IP. Returns **HTTP 451 for US IPs** (run from a non-US VPS or skip).
- **Endpoints (symbol=XAUUSDT):**
  - `GET /fapi/v1/premiumIndex?symbol=XAUUSDT` -> `markPrice, indexPrice, lastFundingRate, nextFundingTime, interestRate, time`
  - `GET /fapi/v1/fundingRate?symbol=XAUUSDT&limit=100` -> history `fundingRate, fundingTime, markPrice`
  - `GET /fapi/v1/openInterest?symbol=XAUUSDT` -> `openInterest` (contracts), `time`
  - `GET /futures/data/openInterestHist?symbol=XAUUSDT&period=5m&limit=500` -> `sumOpenInterest, sumOpenInterestValue, timestamp`
  - `GET /futures/data/globalLongShortAccountRatio?symbol=XAUUSDT&period=5m` -> `longShortRatio, longAccount, shortAccount, timestamp` (retail crowd)
  - `GET /futures/data/topLongShortPositionRatio?symbol=XAUUSDT&period=5m` and `/topLongShortAccountRatio` (top 20% by margin = "smart-ish" money)
  - `GET /futures/data/takerlongshortRatio?symbol=XAUUSDT&period=5m` -> `buySellRatio, buyVol, sellVol` (aggressor flow)
  - `period` in {5m,15m,30m,1h,2h,4h,6h,12h,1d}; `limit` default 30, max 500; only the last 30 days are served (store your own history). A `contractType` param was added to some of these in 2026 (see changelog).
- **Gold specifics:** XAUUSDT funding moved from 4h to 8h settlement on 2026-01-30 and the funding cap was cut from +/-0.375% to +/-0.05% - break in history. Third-party trackers showed roughly $230-250M OI on Binance XAUUSDT in mid-2026, the largest crypto-venue gold perp.
- **Caveat:** crowd is crypto-native, 24/7 (also trades weekends -> weekend gap hint). Treat as an extra retail-positioning series, not a substitute for COT.
- **Alternatives / cross-checks:** Bybit v5 `GET https://api.bybit.com/v5/market/account-ratio?category=linear&symbol=XAUTUSDT&period=5min` -> `buyRatio, sellRatio` and `/v5/market/open-interest` (verify symbol listing); aggregated views at Coinalyze / CoinGlass (paid APIs).

## 3. Hyperliquid info API - OPT

- `POST https://api.hyperliquid.xyz/info` body `{"type":"metaAndAssetCtxs"}` (add `"dex":"xyz"` or other HIP-3 builder dex for tokenised GOLD/commodity perps). Response = `[meta.universe[], assetCtxs[]]`, index-aligned; ctx fields `funding, openInterest, premium, markPx, oraclePx, dayNtlVlm`.
- `{"type":"fundingHistory","coin":"PAXG","startTime":<ms>}` for history.
- No auth; IP weight limit ~1200/min (info calls weight ~20). MQL5 `WebRequest` POST with `Content-Type: application/json` works.
- Smaller OI than Binance; useful only as a second funding print. Confirm the gold coin name from `universe[].name` first.

## 4. CBOE delayed option chains for GLD (and SLV, FXE, FXY, UUP) - ADD

Free substitute for CME gold options OI-by-strike / QuikStrike.
- `GET https://cdn.cboe.com/api/global/delayed_quotes/options/GLD.json` (verify) - no key, 15-min delayed. Fields: `data.current_price`, `data.options[]` with `option` (OCC symbol: root+YYMMDD+C/P+strike*1000), `bid, ask, iv, open_interest, volume, delta, gamma, theta, vega, last_trade_price`.
- Derive: put/call OI and volume ratios, OI-weighted strike clusters ("magnet"/"wall" levels), dealer gamma exposure (GEX = sum gamma*OI*100*S^2*0.01 with sign convention), 25-delta skew. Map GLD strikes to XAUUSD with the live ratio `XAUUSD / GLD_price` (~10.9x, drifts slowly with the expense ratio).
- OI is updated once a day (OCC overnight); volume/greeks intraday. Pull once per 15-30 min.
- Same pattern for `FXE` (EUR), `FXY` (JPY), `FXB` (GBP), `UUP` (USD) if FX option positioning is wanted, though those chains are thin.
- Unofficial CDN path (used by many open-source GEX tools) - no SLA; also fetch CBOE index history CSVs e.g. `https://cdn.cboe.com/api/global/us_indices/daily_prices/GVZ_History.csv` (verify).

## 5. FRED API - ADD (daily regime features)

- `GET https://api.stlouisfed.org/fred/series/observations?series_id=DFII10&api_key=KEY&file_type=json&sort_order=desc&limit=10` -> `observations[] {date, value}` (`"."` = missing). Free key at fred.stlouisfed.org; 120 requests/min per key, HTTP 429 above.
- Useful series: `DFII10` (10y TIPS real yield - gold's main macro driver), `DFII5`, `T10YIE` / `T5YIFR` (breakevens), `DGS2`, `DGS10`, `DTWEXBGS` (broad trade-weighted USD; FRED does **not** carry ICE DXY - compute DXY from broker FX quotes in MT5 with the ICE formula), `GVZCLS` (CBOE gold ETF volatility index), `VIXCLS`, `BAMLH0A0HYM2` (HY spread), `SOFR`, `EFFR`.
- Daily, published with ~1 business-day lag; use as regime/bias filters, not entry triggers.

## 6. GDELT DOC 2.0 - ADD (cheap news-tone feature)

- `GET https://api.gdeltproject.org/api/v2/doc/doc?query=gold%20(price%20OR%20bullion)&mode=timelinetone&timespan=7d&format=csv`
- Modes: `timelinetone` (average tone), `timelinevol`/`timelinevolraw` (article volume), `artlist` (headlines). `format=csv` returns CSV directly -> trivial for MQL5. Supports `sourcelang:english`, `theme:`, `domain:` filters; 65 machine-translated languages.
- No key, free; unofficial guidance is to keep to roughly one request every few seconds. Updates every 15 min.
- Signals: spikes in volume for "Fed", "tariff", "war", "central bank gold buying"; tone shifts. Noisy - use as a risk-on/off or event flag.

## 7. SPDR GLD daily holdings - ADD (via Python)

- Page: `https://www.spdrgoldshares.com/usa/historical-data` -> "Historical Archive (XLSX)", updated 06:00-06:30 New York the next day; contains daily tonnes / ounces in trust (verify column). A CSV variant has been published at `https://www.spdrgoldshares.com/assets/dynamic/GLD/GLD_US_archive_EN.csv` (verify).
- Daily change in tonnes = Western institutional flow proxy. Pair with iShares IAU holdings CSV (`ishares.com` product page "Download holdings", verify) for a combined ETF flow series.
- Free, reliable, but needs a Python XLSX->CSV step.

## 8. CME public files (Daily Bulletin, COMEX stocks) - OPT via Python

- Daily Bulletin PDFs (free, prelim same evening, final next day): `https://www.cmegroup.com/daily_bulletin/current/Section02B_Summary_Volume_And_Open_Interest_Metals_Futures_And_Options.pdf`; metal options by strike are in section 64 (`Section64_Metals_Option_Products.pdf`, verify exact name via `Section00_Daily_Bulletin_Product_Index_Futures_And_Options.pdf`); FX in `Section01B_..._FX_Futures_And_Options.pdf`.
- COMEX warehouse stocks: `https://www.cmegroup.com/delivery_reports/Gold_Stocks.xls` (registered vs eligible per depository, daily); delivery notices `https://www.cmegroup.com/delivery_reports/MetalsIssuesAndStopsReport.pdf` (verify).
- Undocumented JSON used by cmegroup.com pages (volume/OI, settlements per product id: GC futures 437, OG options 192) exists but is bot-protected and changes - avoid from MT5.
- QuikStrike (OI heatmaps, vol tools) is free on the website after CME login but has **no API**. DataMine EOD is paid, contact sales.
- Value: gold options OI by strike from the bulletin is the authoritative version of #4; registered-stock drawdowns matter mainly in squeeze regimes.

## 9. DTCC PPD / SDR FX option trade reports - OPT via Python

- Dashboard: `https://pddata.dtcc.com/ppd/cftcdashboard` -> asset class FOREX (and COMMODITIES for OTC gold options), CSV inside ZIP. Daily cumulative files follow a pattern like `CFTC_CUMULATIVE_FOREX_YYYY_MM_DD.zip` and intraday `CFTC_SLICE_FOREX_YYYY_MM_DD_n.zip` (verify current download URL in the dashboard network tab).
- Fields include product (vanilla option), notional/currency, strike, expiration date, option type, execution timestamp - aggregating notional by strike and expiry reproduces the "large FX option expiries" lists that newsletters sell.
- Covers only trades with a US reporting obligation (a large but partial slice of the market); caps on large notionals. Free, no auth. Programmatic feed (OTC Direct Connect via AWS Data Exchange) is paid.

## 10. Fed-path probabilities (free FedWatch substitutes) - OPT

- **Kalshi:** `GET https://api.elections.kalshi.com/trade-api/v2/markets?series_ticker=KXFED` (public read, no key; verify series ticker) -> per-outcome `yes_bid, yes_ask, last_price` = implied probability of each target range.
- **Polymarket:** `GET https://gamma-api.polymarket.com/markets?...` (search "Fed decision") -> `outcomePrices`.
- **Atlanta Fed Market Probability Tracker** (from SOFR options, daily, downloadable): `https://www.atlantafed.org/cenfis/market-probability-tracker` (verify).
- CME FedWatch API itself starts at ~$25/month (EOD tier) with OAuth API ID; not worth it given the above.

## 11-13. News-sentiment APIs - OPT

- **Alpha Vantage** `GET https://www.alphavantage.co/query?function=NEWS_SENTIMENT&tickers=FOREX:USD&topics=economy_monetary&apikey=KEY` -> `feed[] {time_published, overall_sentiment_score, overall_sentiment_label, ticker_sentiment[] {ticker, relevance_score, ticker_sentiment_score}}`. Free = 25 requests/day (5/min) - roughly one call per hour. Multiple `tickers` are AND-combined.
- **Marketaux** `GET https://api.marketaux.com/v1/news/all?search=gold&language=en&api_token=KEY` -> `data[].entities[].sentiment_score` (-1..1). Free = 100 requests/day, 3 articles per request.
- **Finnhub** `GET https://finnhub.io/api/v1/news?category=forex&token=KEY` (headlines, free, 60/min); `/forex/rates`; news-sentiment and social-sentiment endpoints are premium.
- Verdict: GDELT (#6) gives more history for free; use one of these only if you want ticker-scored sentiment.

## 14. Twelve Data / Alpha Vantage prices - SKIP

Twelve Data Basic: 8 credits/min, 800/day, XAU/USD available; Alpha Vantage 25/day. Both duplicate the broker price feed already in MT5. Only useful for a DXY/index cross-check if the broker lacks it.

## 15. World Gold Council Goldhub - OPT (regime only)

- ETF holdings & flows (100+ physically backed funds, tonnes and USD): `https://www.gold.org/goldhub/data/gold-etfs-holdings-and-flows` - XLSX download after free registration, updated weekly and monthly (Indian ETF data has been revised; re-download history).
- Central bank holdings (IMF IFS-based, monthly) and Gold Demand Trends (quarterly) on Goldhub.
- No API; terms restrict redistribution. Slow - monthly regime feature only. GLD daily (#7) is the faster proxy.

## 16. Shanghai Gold Exchange / Shanghai Futures Exchange - OPT via Python

- SGE benchmark price (auctions 10:15 and 14:15 Beijing, CNY/g) and daily reports: `https://en.sge.com.cn/data_DailyReport/...` (HTML). Compute **Shanghai premium** = SGE Au99.99 (CNY/g) * 31.1035 / USDCNY - XAUUSD: positive/expanding premium = strong Chinese physical demand. Unofficial JSON endpoints used by AKShare exist on `www.sge.com.cn` (verify).
- SHFE publishes daily top-20 member volume / long / short rankings per contract (gold `au`) - Chinese "COT", daily, free (file path changed with the 2024 site redesign; AKShare `get_shfe_rank_table` tracks it - verify). Third-party reporting uses the top-20 net long (e.g. +24t to 117t in July 2026).
- Valuable for Asia-session gold drivers but scraping a Chinese site from MT5 is fragile: run in Python.

## 17-20. Broker sentiment feeds without a usable API - SKIP

- **Dukascopy SWFX Sentiment Index** (`https://www.dukascopy.com/swiss/english/marketwatch/sentiment/`): free on the website and via a widget, updated every 30 min, reflects only Dukascopy's own liquidity pool. Staff stated (forum) that no API/download exists; the widget backend is undocumented - scrape only if you accept breakage.
- **FXSSI**: free "Current Ratio" page aggregating several brokers; programmatic use only through their paid MT4/MT5 "Pro pack" indicators (SSI, order book, stop-loss clusters). No public API. Option: buy the indicator and read its buffers via `iCustom` (cheap, but licence-bound).
- **FXCM SSI**: historic data back to 2009, offered as premium data (premiumdata@fxcm.com); FXCM's public REST/socket trading API has been deprecated (third-party libraries removed their clients in 2026). Skip.
- **Saxo OpenAPI**: free SIM environment, but positions endpoints are your own account only; no crowd-sentiment endpoint. Skip.

## 21-23. Others - SKIP

- **CME FedWatch API** (~$25/mo EOD), **QuikStrike** (web-only), **DataMine** (paid): see #8/#10 for free routes.
- **Google Trends**: official API is alpha, application-gated (announced July 2025, rolling access, 5-year window, no pricing announced); `pytrends` scraping is throttled (429). Daily/weekly granularity, weak for intraday trading.
- **Gold Fear & Greed**: JM Bullion's index (premiums, volatility, social sentiment, retail activity, Google Trends) and similar Barchart-based pages are web-only. Build an in-house composite instead from GVZ (#5), retail ratios (IG/OANDA/Myfxbook/Binance), GLD flows (#7), COT, and price momentum.

---

## Suggested integration order

1. IG sentiment + Binance XAUUSDT (funding, OI, long/short, taker ratio) -> EA `OnTimer` every 5 min -> `MQL5/Files/Common/sentiment_*.csv`.
2. FRED daily (DFII10, T10YIE, DTWEXBGS, GVZCLS) + GDELT tone (15 min) -> EA, CSV.
3. CBOE GLD chain (30 min) -> EA or Python (GEX math is easier in Python).
4. Python nightly job: GLD holdings XLSX, CME bulletin/Gold_Stocks, DTCC FX option expiries, SHFE ranks -> CSV.
5. Normalise every series to `ts_utc,source,symbol,metric,value` so the EA reads one schema.

## Sources

- IG REST API reference (client sentiment): https://net-labs.ig.com/rest-trading-api-reference.html , https://net-labs.ig.com/reference/client-sentiment-related-market-id.html , https://net-labs.ig.com/rest-trading-api-guide.html , https://labs.ig.com/trading-basics
- IG client libraries (path usage): https://github.com/sklinkert/igmarkets , https://docs.rs/crate/trading-ig/0.1.1/source/src/client_sentiment/api.rs
- Dukascopy SWFX: https://www.dukascopy.com/swiss/english/marketwatch/sentiment/ , https://www.dukascopy.com/swiss/english/forex/jforex/forum/viewtopic.php?p=46074
- FXSSI: https://nexusfi.com/d/indicators/fxssi/
- FXCM SSI / API status: https://www.fxcm.com/pro/market-data/sentiment/ , https://www.fxcm.com/pro/market-data/ , https://www.esegece.com/community/blog/fxcm-api-removed-from-sgcwebsockets/ , https://fxcm-api.readthedocs.io/en/latest/restapi.html
- Saxo OpenAPI: https://www.developer.saxo/openapi , https://www.home.saxo/en/platforms/api
- Binance derivatives docs: https://developers.binance.com/docs/derivatives/usds-margined-futures/market-data/rest-api/Long-Short-Ratio , https://developers.binance.com/docs/derivatives/usds-margined-futures/market-data/rest-api/Top-Trader-Long-Short-Ratio , https://developers.binance.com/docs/derivatives/usds-margined-futures/market-data/rest-api/Open-Interest-Statistics , https://developers.binance.com/docs/derivatives/change-log
- Gold perp funding/OI trackers & XAUUSDT funding change: https://www.mexc.com/news/593884 , https://loris.tools/markets/perps/xau , https://coinalyze.net/gold-derivatives/funding-rate/ , https://www.coinglass.com/FundingRate/XAU
- Hyperliquid info endpoint: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/info-endpoint/perpetuals , https://www.quicknode.com/docs/hyperliquid/info-endpoints/metaAndAssetCtxs
- CME: https://www.cmegroup.com/daily_bulletin/current/Section02B_Summary_Volume_And_Open_Interest_Metals_Futures_And_Options.pdf , https://www.cmegroup.com/daily_bulletin/current/Section00_Daily_Bulletin_Product_Index_Futures_And_Options.pdf , https://www.cmegroup.com/market-data/volume-open-interest/metals-volume.html , https://cmegroup.com/market-data/datamine-faq.html , https://www.cmegroup.com/market-data/browse-data/third-party-data-quikstrike-via-bantix-technologies.html
- CME FedWatch API pricing: https://www.cmegroup.com/market-data/market-data-api/fedwatch-api.html , https://www.cmegroup.com/market-data/browse-data/catalog/fedwatch-data.html
- COMEX inventories: https://cmegroup.com/tools-information/lookups/advisories/market-regulation/SER-5701.html , https://metalcharts.org/comex-inventory-api , https://metalcharts.org/comex/gold
- DTCC PPD: https://dtcclearning.com/helpfiles_secure/rds/noa_lp/Content/Topics/service_helps/noa/coveo_exclude/ppd_dashboard.htm , https://www.dtcc.com/data-services/market-aggregates-and-analytics/otc-direct-connect , https://community.developers.lseg.com/discussion/133924/is-the-sdr-fx-options-from-sdr-view-page-available-in-api
- Google Trends API alpha: https://developers.google.com/search/blog/2025/07/trends-api , https://developers.google.com/search/apis/trends
- GDELT DOC 2.0: https://blog.gdeltproject.org/gdelt-doc-2-0-api-debuts/ , https://libraries.io/pypi/gdeltdoc/1.8.0
- Alpha Vantage: https://www.alphavantage.co/support/ , https://www.alphavantage.co/documentation/ , https://www.macroption.com/alpha-vantage-api-limits/
- Twelve Data: https://twelvedata.com/pricing
- Finnhub: https://finnhub.io/pricing
- Marketaux: https://marketaux.com/pricing
- FRED rate limits: https://apis.io/rate-limits/fred/fred-rate-limits/ , https://community.alteryx.com/t5/Alteryx-Designer-Discussions/Problem-with-Alteryx-and-FRED-API/m-p/586941
- World Gold Council ETF data: https://gold.org/goldhub/data/gold-etfs-holdings-and-flows , https://www.gold.org/goldhub/research/gold-etfs-holdings-and-flows/2026/11
- SPDR GLD: https://spdrgoldshares.com/usa/historical-data , https://www.spdrgoldshares.com/usa/gld/
- SGE / SHFE: https://www.kitco.com/price/fixes/shanghai-benchmark , https://en.sge.com.cn/data_DailyReport/10001799 , https://news.metal.com/newscontent/104070408-chinese-etfs-rebound-in-july-as-net-longs-rise-but-wholesale-and-jewelry-demand-continue-to-lag-–-wgcs-jia , https://www.itiger.com/news/1167732651
- Gold fear & greed: https://www.jmbullion.com/fear-greed-index/ , https://fear-and-greed-alert.pages.dev/blog/what-is-gold-index/

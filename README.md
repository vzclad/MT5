# MT5 — SMC / ICT & Order-Flow tools

| File | What it is |
|---|---|
| `Indicators/SMC_ICT_Structure_Pro.mq5` | **v2**: advanced SMC / ICT suite with an ON/OFF button for every module |
| `Indicators/OrderFlow_Liquidity_Map.mq5` | Where buyers and sellers are waiting, and how many (estimated, OANDA order book, or broker DOM) |
| `Experts/OANDA_OrderBook_Feeder.mq5` | Optional EA that downloads OANDA's real order book for the indicator |
| `Indicators/SmartMoney_Whale_Detector.mq5` | Finds big players: whale bubbles, VSA, Wyckoff spring/upthrust, CVD divergence, VWAP/AVWAP, naked POC, OBV/A-D/CMF/SMI, COT, retail sentiment, Whale Score |
| `Experts/SmartMoney_Data_Feeder.mq5` | Optional EA: CFTC COT report (free) + Myfxbook retail sentiment (free account) |
| `docs/research_pending_orders.md` | All methods to find pending orders, buyer/seller counts and whales, and which tool implements each |
| `docs/API_SETUP_GUIDE.md` | **Start here for live data:** which API, where to get it, what to whitelist, what to attach |
| `docs/research_smc_ict.md` | Research rulebook: structure, POIs, liquidity, time, ICT models, chart patterns, sources |
| `docs/research_orderflow.md` | Research: order book, DOM, volume profile, which data exists for MT5, server question |

**Install:**
1. In MT5, open File → Open Data Folder.
2. Copy the indicator files into `MQL5/Indicators/` and the EA into `MQL5/Experts/`.
3. Open each file in MetaEditor and press **F7** to compile.
4. Drag the indicator onto a chart.

---

## 1. SMC ICT Structure Pro v2

### Buttons (top-left, click to show / hide)
The buttons cover every module:

- **Structure:** `SWING` · `INTERNAL` · `HH/LL`
- **Order blocks:** `BULL OB` · `BEAR OB` · `BREAKER` · `MITIG BLK`
- **Fair value gaps:** `BULL FVG` · `BEAR FVG` · `IFVG` · `HTF FVG`
- **Liquidity:** `BSL/SSL` · `EQH/EQL` · `SWEEPS` · `PDH/PWH`
- **Fibonacci:** `FIBO` · `OTE` · `PREM/DISC`
- **Time and setups:** `SESSIONS` · `PATTERNS` · `ICT MODEL` · `SMT`
- **Display:** `FAILED` · `DASHBOARD`
- **Controls:** `ALL ON` · `ALL OFF` · `DASH PAGE`

Each button's state is saved per chart, so it survives a timeframe change.

### What changed from v1
- **No more clutter.** For each zone type, only the nearest `3` zones within `10 × ATR` of price are drawn. Used zones end where they were used, and fully filled FVGs disappear.
- **HTF bias auto-raise.** On an H4 chart, the bias uses D1, W1 and MN instead of showing "n/a".
- **Breaker vs Mitigation Block.**
  - Breaker: a failed order block whose leg first swept liquidity.
  - Mitigation block: an order block that formed after a failure swing (an HL or LH that did not take the extreme).
- **Sessions** follow the New York clock:

  | Session | NY time |
  |---|---|
  | Asia range | 18:00–01:00, with a midline |
  | Frankfurt | 02–03 |
  | London | 03–05 |
  | London lull | 05–07 |
  | New York | 07–11 |
  | Late New York | 11–16 |

  There are three broker time-zone modes. `NY+7` suits most GMT+2/+3 brokers. `Manual` takes your own offset. `Auto` uses the broker's GMT offset plus US daylight saving.
- **Chart patterns** are detected from a zigzag:
  - Double Top / Double Bottom
  - Head & Shoulders / Inverse
  - Rising / Falling Wedge

  Each pattern is shown as forming, then ACTIVE after a neckline close, with Entry, Stoploss and Target. When it resolves it shows √ target hit or × failed.
- **ICT Model 1** state machine:
  1. A liquidity grab, or a failed swing.
  2. A BOS/CHoCH.
  3. Displacement.
  4. An FVG forms.
  5. An IOFED limit order goes at the FVG edge. SL goes beyond the sweep; TP is placed at the chosen R multiple.

  The 8-point checklist:

  | # | Item |
  |---|---|
  | 1 | HTF POI or HTF FVG |
  | 2 | Liquidity grab or failed swing |
  | 3 | BOS with displacement |
  | 4 | FVG |
  | 5 | FVG in discount (buys) or premium (sells) |
  | 6 | Risk:reward to the next liquidity |
  | 7 | London or NY session |
  | 8 | SMT divergence |

  Setups are graded A+ / A / B. The trade box shows PENDING, ACTIVE, TP √, SL ×, expired or missed.
- **SMT divergence** against any symbol you choose, such as `XAGUSD` for gold, `GBPUSD` for EURUSD, or `DXY` with the *inverse* option.
- **Dashboard, two pages:**
  - MARKET: structure, MTF bias, dealing range, OTE, nearest POIs, liquidity, session, bias.
  - ICT/STATS: the checklist of the latest setup, plus success/failed statistics for BOS, CHoCH, sweeps, OB/MB, FVG, double tops/bottoms, head-and-shoulders, wedges and ICT Model 1.

### Success / failure rules
| Pattern | Success | Failed | Neutral |
|---|---|---|---|
| BOS / CHoCH | 1 ATR follow-through first | body close back through the level (TRAP if within 5 bars) | no result within 30 bars |
| Sweep (SFP) | 2 ATR reversal | close beyond the sweep wick (a liquidity run) | timeout |
| OB / MB / FVG | tapped, then 1 ATR away | body close through: becomes Breaker / IFVG | untouched |
| Chart pattern | target hit | stop hit after confirmation | never confirmed (not counted) |
| ICT Model 1 | TP before SL | SL first (same bar = SL) | expired or missed |

The statistics only describe how these patterns behaved on the loaded history. They describe the past and do not predict future results. Forward-test on a demo account first.

### Buffers for EAs (`iCustom`)
| Buffer | Content |
|---|---|
| 0 | ICT Model buy fill |
| 1 | ICT Model sell fill |
| 2 | Swing trend (+1 / −1) |

---

## 2. OrderFlow Liquidity Map

It answers "where are buyers and sellers sitting, and how much?". The answer comes from one of three sources:

| Mode | Needs | What you get |
|---|---|---|
| **Estimated** (always on) | nothing | Relative liquidity score per price. Buy stops above highs / EQH / PDH / round numbers. Sell stops below lows. Buy limits below price and sell limits above price at round numbers and HVNs. Stop/target clusters from where traders entered. Swept levels drop to 10%. |
| **OANDA order book** | free OANDA demo account + API token + the feeder EA | Real % of OANDA client buy and sell orders per price, re-anchored to your broker's price. Updates every 5–20 min. |
| **Broker DOM** | a broker that streams depth for the symbol (most CFD brokers do not) | Live bid/ask volume per level |

The chart also shows:
- Tick-volume profile with POC, VAH and VAL.
- Estimated delta and cumulative delta.
- The top 3 buyer and seller levels, labelled with % share and the reason.
- A panel and buttons.

The chart shift is enabled automatically, because the histograms are drawn in the space to the right of the last candle.

### Is a server needed?
**No.** MT5 blocks web requests from indicators, so a small EA does the download instead:
1. Attach `OANDA_OrderBook_Feeder` to any chart and paste your OANDA token.
2. Whitelist `https://api-fxpractice.oanda.com` under Tools → Options → Expert Advisors.

The EA writes `Common/Files/OFLM/<INSTRUMENT>_orderbook.csv`, and the indicator reads it every 30 s.

A VPS or relay server is only useful in three cases:
- you want the data recorded 24/7 even when your PC is off;
- you want to share one token across several terminals;
- you run MT5 on Mac/Wine, where WebRequest can be unreliable.

Never share `.set` files that contain your token.

---

## 3. SmartMoney Whale Detector

Buttons:

- **On the chart:** `WHALE BUBBLES` · `VSA` · `WYCKOFF` · `RANGE BOX` · `NAKED POC`
- **VWAP:** `VWAP` · `VWAP BANDS` · `AVWAP AUTO` · `AVWAP MANUAL` · `SET ANCHOR` (press it, then click a candle)
- **Signals and panel:** `CVD DIV` · `RETAIL AVG` · `PANEL`

| Signal | Meaning | Success | Failed |
|---|---|---|---|
| Whale bubble | Bar volume ≥ 2.5× average (bubble size = volume) | - | - |
| Spring / Upthrust | False break of a trading range on volume (Wyckoff) | 1.5 ATR move | close beyond the wick |
| SC / BC | Selling / buying climax at new lows / highs | 1.5 ATR reversal | close beyond the extreme |
| ABS+ / ABS- | High volume, narrow range = absorption / stopping volume | 1.5 ATR move | close beyond the bar |
| NS / ND | No supply / no demand: weak low-volume pullback | 1.5 ATR move | close beyond the bar |
| DIV+ / DIV- | Price makes LL/HH but estimated CVD does not | 1.5 ATR move | close beyond the pivot |

The panel shows:
- **Whale Score** (−100…+100);
- VWAP and AVWAP status, and naked POCs;
- Chaikin Money Flow, OBV and A/D divergence, Smart Money Index, Wyckoff range phase;
- COT index, retail sentiment (contrarian), OANDA positions and trapped traders;
- success / failed statistics per signal.

Volume on forex/CFD is **tick volume**, an activity proxy. Delta is estimated from the candle's close location. These signals are clues, not certainties.

See `docs/API_SETUP_GUIDE.md` for connecting COT, Myfxbook and OANDA.

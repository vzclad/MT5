# SmartMoney Suite: user guide

`Indicators/SmartMoney_Suite.mq5` is **one indicator** that contains every method. Put only this file on your chart. You don't need the separate indicators unless you want one method on its own chart.

> The suite file is **generated**. To change a method, edit its engine file and run `python3 tools/build_suite.py`:
>
> | Method | Engine file |
> |---|---|
> | SMC, ICT, AMD, Patterns | `SMC_ICT_Structure_Pro.mq5` |
> | Order Flow, Pending | `OrderFlow_Liquidity_Map.mq5` |
> | Whale, Sentiment | `SmartMoney_Whale_Detector.mq5` |
> | Banks | `Institutional_Levels.mq5` |

> **Version 2.0:** the top bar now shows the back-tested MAIN SIGNAL (see `guides/SmartMoney_Signal_Guide.pdf`). The method votes and
> the evidence-weighted score described below are information only: tested on gold H1 2010-2026, the old OVERALL score lost money (PF 0.85).

## Screen layout

```
+------------------------------------------------------------------------------------+
| OVERALL:  STRONG BUY ▲   buy 6 | sell 1 | 9 methods   AI: 64% up      [VIEW: SOLO] |
| [SMC ▲] [ICT ▲] [AMD -] [PATTERNS -] [ORDER FLOW ▲] [PENDING ▲] [WHALE ▲] [SENTIMENT ▼] [BANKS ▲] [AI 64%] |
|                                                                 +----------------+ |
|                 chart drawings of the selected method           | method buttons | |
|                                                                 | (its functions)| |
|                                                                 +----------------+ |
|                                                                 |  its dashboard | |
+------------------------------------------------------------------------------------+
```

- **Row 1, OVERALL signal:** the result of all methods voting together.
  - **STRONG BUY / STRONG SELL:** at least 5 methods agree (input `Methods that must agree`) and at most 1 disagrees.
  - **BUY / SELL:** at least 2 more methods on one side than on the other.
  - **WAIT / NEUTRAL:** anything else.
  - An alert fires when the overall signal changes.
- **Row 2, method buttons:** each shows its own vote: ▲ buy, ▼ sell, – neutral, n/a no data. Hover a button for an explanation of the method and the reason for its current vote.
  - Click a method and its **function buttons** and **dashboard** appear on the right.
- **VIEW: SOLO / ALL:**
  - SOLO draws only the selected method, so drawings don't mix.
  - ALL draws everything that is switched on.

## The methods

| Method | What it contains | How it votes |
|---|---|---|
| **SMC** | Swing/internal BOS & CHoCH, HH/HL/LH/LL, order blocks, breakers, mitigation blocks, FVG/IFVG, BSL/SSL, EQH/EQL, sweeps, premium/discount | Swing trend when internal structure agrees |
| **ICT** | HTF FVG, PDH/PWH, Fibonacci, OTE, sessions, Silver Bullet (03-04, 10-11, 14-15 NY), ICT Model 1 with an 8-point checklist and trade boxes, SMT | Live Model 1 setup, else HTF trend |
| **AMD** | Power of 3: A = Asia accumulation range, M = Judas swing (Asia high/low swept before New York), D = distribution, confirmed by a close back inside the range and beyond the midnight open. Midnight open line. Success/fail history per day. | Today's confirmed AMD direction |
| **PATTERNS** | Double top/bottom, head & shoulders, inverse H&S, rising/falling wedge with entry/stop/target | Active pattern direction |
| **ORDER FLOW** | Volume profile (POC/VAH/VAL), tick-rule buy vs sell flow (24h, 1h), estimated delta, FX option expiry levels | 1-hour flow above 55% on one side |
| **PENDING** | Estimated pending orders (sell left / buy right), real OANDA pending orders, broker DOM, **HIDDEN ORDERS** (price, type, score, x-average, %, reason, OANDA %), liquidity heatmap with stop runs | Draw on liquidity: the bigger untouched stop pool within 3 ATR |
| **WHALE** | Whale bubbles, VSA, Wyckoff spring/upthrust, CVD divergence, session VWAP + bands, anchored VWAPs, naked POCs, OBV / A-D / CMF / Smart Money Index | Whale Score beyond ±15 |
| **SENTIMENT** | Retail (Myfxbook), OANDA positions, COT (shown in the WHALE panel) | Contrarian retail + COT change |
| **BANKS** | Initial Balance + 1.5x/2x extensions + break statistics, ADR (% used, ADR high/low), daily/weekly/monthly opens, floor pivots, WM/R 4pm fix and LBMA gold fix times + measured "fix reversal" %, month-end fix, round numbers, CTA trend (12-month momentum, 50/200, Donchian), dollar index, hour/weekday seasonality with a t-test | Majority of opens, CTA trend, dollar index, IB break, ADR exhaustion, seasonality |
| **AI LEARN** | See below | Not counted in OVERALL (it learns *from* the other methods) |

## AI LEARN: how the suite learns

1. For every bar in history, the suite records what each method said, using only what was known **at that bar**:

   | | | | |
   |---|---|---|---|
   | SMC | ICT | AMD | PATTERNS |
   | FLOW | LIQUIDITY | WHALE | PREM/DISC |
   | VWAP | | | |

2. It then checks what price did next. If it moved **+1 ATR first** within 12 bars, the bar is labelled UP. If it moved **−1 ATR first**, DOWN. Both outcome settings are inputs.
3. A **logistic regression** learns a weight for each method. Methods that worked on this symbol and timeframe get a large weight; methods that did not get a small or negative one.
4. **Honest test:** the model is trained on the oldest 70% of the history and then tested on the newest 30%, which it has never seen. The panel shows that accuracy next to the coin-flip baseline. After the test, the model is retrained on everything.
5. The current bar gets a **P(up)**. The AI button shows it, and it votes only when the edge exceeds the `InpAIMinEdge` input.

The AI panel also shows each method's **hit-rate**: when that method said BUY or SELL in the past, how often price went that way. This shows which methods work on your chart.

> Past accuracy is no guarantee. A good unseen-data score on one symbol/timeframe does not carry over to another. Always compare with the baseline.

## Install
1. Copy `SmartMoney_Suite.mq5` to `MQL5/Indicators/` and compile it (F7).
2. Optional data feeders:
   - `Experts/OANDA_OrderBook_Feeder.mq5`: real pending orders and positions.
   - `Experts/SmartMoney_Data_Feeder.mq5`: COT and Myfxbook.
   - See `docs/API_SETUP_GUIDE.md`.
3. Use an **M5–H1 chart** for everything time-based (sessions, AMD, Silver Bullet, IB, fixes). H4/D1 still works for structure, patterns and banks levels.


## Update: the PROVEN SYSTEM (branch `claude/proven-system`)

### New methods
Three methods were added. They are built from the worldwide research in `docs/research_world/` (summary: `FINAL_proven_methods.md`).

| Method | Engine file | What it does |
|---|---|---|
| **NEWS** | `News_Calendar.mq5` | MT5 economic calendar. **Blackout** from 30 min before to 15 min after high-impact events (90 min after FOMC / rate decisions). After a release, the surprise (actual − forecast, z ≥ 1) votes. The vote halves every hour and ends after 4 h. |
| **RISK** | `Risk_Manager.mq5` | Lot size from the stop. Cost in R and the break-even win rate. Wilson lower bound of the win rate, ¼ Kelly ceiling. Prop-style daily equity guard: OK / CAUTION / STOP. A tool only, it never votes. |
| **PROVEN** | `Proven_Edges.mq5` | Time-series momentum (21/63/126/252 days), SMA200 and the 50/200 regime, Donchian/Turtle 55/20, carry (swap), volatility regime. Peer-reviewed methods only. |
| **AI-2** | `tools/suite_ai2.mqh` | k-NN with Lorentzian distance, triple-barrier labels, purged walk-forward test, ensemble with the logistic regression. |

### Overall signal: evidence-weighted

`score = Σ (weight × vote) / Σ weight`. The result is between −1 and +1.

| Method | Weight | Evidence |
|---|---|---|
| PROVEN | 2.0 | A (peer-reviewed) |
| BANKS | 1.0 | A/B (CTA trend, fixes, IB) |
| NEWS | 0.75 | B (surprise) + veto |
| SMC, ICT, ORDER FLOW, SENTIMENT | 0.5 | C |
| WHALE | 0.25 | C/D |
| AMD, PATTERNS, PENDING | 0 | D: display / timing only |
| RISK | 0 | tool: veto only |

| Score | Signal |
|---|---|
| ≥ 0.50 | STRONG BUY |
| ≥ 0.25 | BUY |
| ≤ −0.25 | SELL |
| ≤ −0.50 | STRONG SELL |
| anything else | WAIT |

**Vetoes:** a news blackout or RISK = STOP forces **WAIT** and shows the reason.

| Grade | Condition |
|---|---|
| A+ | Strong + PROVEN agrees + the AI agrees and beats its baseline on unseen data |
| A | Strong |
| B | Normal |
| C | No trade |

Hover any method button to see its evidence grade and weight.
Input `Evidence-weighted overall score = false` switches back to the simple vote count.

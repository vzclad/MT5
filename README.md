# MT5

MetaTrader 5 indicators.

| File | What it is |
|---|---|
| `Indicators/SMC_ICT_Structure_Pro.mq5` | Advanced SMC / ICT market-structure suite with success/failure pattern tracking and a full dashboard |
| `Indicators/EMA_Cross_Signals.mq5` | Simple EMA crossover with RSI filter |

**Install:** MT5 → File → Open Data Folder → copy the `.mq5` file into `MQL5/Indicators/` → open it in MetaEditor and press **F7** (compile) → drag it onto a chart.

---

## SMC ICT Structure Pro

### What it draws

| Feature | On chart |
|---|---|
| Swing structure (pivot 10) | `HH / HL / LH / LL`, solid `BOS` / `CHoCH` lines |
| Internal structure (pivot 3) | dashed `iBOS` / `iCHoCH` lines |
| Failed break | grey `× Failed BOS` / `× Failed CHoCH` + `TRAP` marker |
| Liquidity sweep / SFP | dotted line + `$ Sweep √/×` |
| Equal highs / lows | dotted `EQH BSL $$$` / `EQL SSL $$$`, greyed `taken` once swept |
| Order Blocks | green / red boxes, `(mitigated)` after first touch, `√` once respected |
| Breaker Blocks | purple `Breaker (failed OB ×)` — the OB flipped polarity |
| Fair Value Gaps | blue / orange boxes |
| Inversion FVG | purple `IFVG` — the FVG failed and flipped polarity |
| Dealing range | Premium / Discount boxes, Equilibrium 0.5 |
| Fibonacci | 0, 0.236, 0.382, 0.618, 0.705, 0.786, 1 + extension targets −0.272 / −0.618 / −1 |
| OTE | gold box 0.62 – 0.79 |
| PDH/PDL, PWH/PWL | previous day / week liquidity |
| ICT kill zones | Asia, London, New York AM, London Close boxes (M1–H1) |
| Signals | arrows `BUY 6/9` / `SELL 7/9`, with Entry / SL / TP for the latest |

### Dashboard

- Structure: swing and internal trend, and the last event with its result (`√` success, `×` failed, `...` pending).
- MTF bias: H1, H4 and D1 by default, plus how many agree with the swing trend.
- Price location: dealing range, Premium / Discount %, OTE status, nearest bull and bear POI, nearest BSL / SSL, PDH/PDL and PWH/PWL (`*` = already taken), and the active kill zone.
- Pattern statistics: for BOS, CHoCH, sweeps, OBs, FVGs and signals, the number that succeeded and failed, plus the success %. All of these are measured on the visible history.
- Current setup: buy and sell confluence score bars, a trading bias and the last signal's outcome.

### Rules used (research summary)

**BOS vs CHoCH**
- A break needs a candle body close beyond the swing. A wick alone does not count; that is a sweep.
- BOS continues the current trend. CHoCH is the first close against it: the first close below the last HL in an uptrend, or above the last LH in a downtrend.
- Everything is calculated on closed candles only, so signals do not repaint. Swing points are confirmed `pivot length` bars later, as with every pivot method.

**Successful vs failed structure**
| Pattern | Success | Failure |
|---|---|---|
| BOS / CHoCH | price extends `1×ATR` beyond the broken level | closes back through the level within `5` bars (fakeout / trap), or no follow-through within `30` bars |
| Liquidity sweep (SFP) | a wick beyond the swing and a close back inside, then a reversal of `2×ATR` | a close beyond the sweep wick (the liquidity fuelled a continuation) |
| Order Block | touched, then price moves `1×ATR` away | a body close through the OB, which then becomes a Breaker |
| FVG | touched, then price moves `1×ATR` away | a body close through the FVG, which then becomes an IFVG |
| Signal | TP (1:2) hit first | SL hit first |

**POIs**
- Order Block: the last opposite-colour candle at the origin of the leg that broke structure.
- Breaker: a failed OB whose polarity flips (a bull OB becomes resistance). It is removed when price closes back through it.
- FVG: a 3-candle imbalance at least `0.25×ATR` wide. IFVG: an FVG that price closed through. It flips polarity and is removed when price closes back through it.

**Fibonacci / Premium-Discount**
- The dealing range runs from the current swing low to the swing high. 0.5 is Equilibrium: above it is Premium (look for sells), below it is Discount (look for buys).
- OTE is the 0.62–0.79 retracement, with 0.705 as the sweet spot. The extensions −0.272, −0.618 and −1 are targets.

**Kill zones (New York time)**
- Asia 20:00–00:00, London 02:00–05:00, NY AM 07:00–10:00, London Close 10:00–12:00.
- Set `Server hour minus New York hour` for your broker. The default of 7 is right for most GMT+2/+3 brokers.

**Signal model (ICT entry sequence)**
The model follows the sweep → CHoCH → retrace-into-POI sequence. A signal fires on a closed candle only when all of these are true:
1. Price is inside a POI that matches the direction (OB / Breaker / FVG / IFVG).
2. Internal structure has already shifted that way (optional filter).
3. The HTF 1 bias agrees (optional filter).
4. The candle closes in the signal direction, beyond its midpoint.
5. The confluence score is at least `Minimum score`.

The score has 9 points:

| # | Point |
|---|---|
| 1 | Swing trend |
| 2 | Internal trend |
| 3 | HTF bias |
| 4 | Premium / Discount |
| 5 | OTE |
| 6 | OB / Breaker |
| 7 | FVG / IFVG |
| 8 | Liquidity sweep in the last 20 bars |
| 9 | Kill zone |

SL goes beyond the POI or the candle, plus `0.1×ATR`. TP is `Reward:Risk × risk`.

### EA access
The indicator exposes three buffers for `iCustom`:

| Buffer | Content |
|---|---|
| 0 | Buy arrow price |
| 1 | Sell arrow price |
| 2 | Swing trend (+1 / −1 / 0) |

An empty buffer value is `EMPTY_VALUE`.

### Notes
- SMC/ICT rules are conventions, and educators differ on the details. Common variations are a 2-candle close confirmation, whether a breaker needs a prior sweep, and the exact kill-zone times. The thresholds above are inputs, so you can tune them.
- The statistics measure how these patterns behaved on the bars loaded on your chart. They describe the past and do not predict future results. Forward-test on a demo account before trading live.

### Sources consulted
- BOS / CHoCH close rules: [backtrex](https://backtrex.com/en/blog/bos-choch-ict-difference), [fxnx 1-bar rule](https://fxnx.com/en/blog/bos-vs-choch-1-bar-rule-stop-fake-flips), [quantum-algo](https://www.quantum-algo.com/blog/guides/bos-choch-complete-trading-guide/)
- Breaker / mitigation blocks: [LuxAlgo breaker](https://www.luxalgo.com/library/concept/breaker-block/), [mql5 blog](https://www.mql5.com/en/blogs/post/773691), [fxnx](https://fxnx.com/en/blog/ict-mitigation-vs-breaker-block-entry-rules)
- IFVG: [LuxAlgo](https://www.luxalgo.com/library/concept/inversion-fvg/), [ChartPrime script](https://in.tradingview.com/script/kJ0nOczA-Inversion-Fair-Value-Gaps-IFVG-ChartPrime)
- OTE / Premium-Discount: [LuxAlgo OTE](https://www.luxalgo.com/library/concept/optimal-trade-entry/), [innercircletrader.net](https://innercircletrader.net/tutorials/ict-optimal-trade-entry-ote-pattern/)
- Kill zones: [LuxAlgo](https://www.luxalgo.com/library/concept/killzones/), [LiteFinance](https://www.litefinance.org/blog/for-beginners/trading-strategies/ict-killzones/)
- Sweeps / SFP / inducement: [LuxAlgo](https://www.luxalgo.com/library/concept/liquidity-sweep/), [chartinglens](https://chartinglens.com/blog/liquidity-sweeps-trading-guide), [Equiti](https://www.equiti.com/sc-en/news/trading-ideas/inducement-liquidity-sweeps-and-power-of-3-explained-how-retail-traders-get-trapped/)

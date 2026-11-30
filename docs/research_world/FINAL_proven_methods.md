# FINAL: proven methods and how the suite uses them

This is the summary of 8 worldwide research reports in this folder (01–08). The full sources are inside each report.

## Evidence grades

- **A:** several peer-reviewed studies, holding up after costs.
- **B:** peer-reviewed, but narrow or mechanism-only.
- **C:** practitioner backtests.
- **D:** folklore, no published test.

## 1. Methods with real evidence: they carry the most weight

| Method | Grade | Key evidence | In the suite |
|---|---|---|---|
| Time-series momentum (21/63/126/252-day return sign) | **A** | Moskowitz-Ooi-Pedersen 2012: positive in all 58 futures. Hurst-Ooi-Pedersen: 1880–2016, Sharpe ~0.76 after fees | PROVEN (weight 2.0), BANKS CTA trend |
| Trend filter: 200-day / Donchian 55 (as a regime filter) | **A** (family) / weak for single FX pairs since the 1990s | Hurst et al.; Neely et al. 2009 found the edge decayed | PROVEN, BANKS |
| Carry (swap side) + volatility stand-aside | **A** (risk premium, crash-prone) | Menkhoff et al. 2012 | PROVEN |
| Intraday volatility seasonality (same-slot ATR) | **A** for volatility, **not direction** | Andersen-Bollerslev | BANKS seasonality |
| Round numbers: stops just beyond, take-profits at the level | **B** | Osler 2003/2005; gold barriers in Aggarwal-Lucey 2007 | BANKS ROUND #, PENDING |
| WM/R 4pm fix, month-end: USD up into fixes, reversal after | **B** (small, cost-sensitive) | Evans 2018; Krohn-Mueller-Whelan 2024 JF; Melvin-Prins 2015 | BANKS FIX TIMES + measured fix reversal % |
| Macro news surprise (actual − forecast), short-horizon continuation; pre-release drift | **B** | Andersen-Bollerslev-Diebold-Vega 2003; Kurov et al. 2019 | NEWS (weight 1.0) + blackout veto |
| Opening-range / intraday momentum | **B** | ORB studies; SPY first-half-hour effect | BANKS Initial Balance |
| Spread / liquidity stress filter | **A** (as a risk gate) | Microstructure literature (report 03) | RISK / planned spread gate |
| Fixed-fractional risk 0.25–1%, ¼ Kelly ceiling, daily equity stop | **A** (risk) | Baker-McHale 2013; Coval-Shumway 2005; Locke-Mann 2005 | RISK |

## 2. Partly supported: lower weight, or display only

| Method | Grade | Use |
|---|---|---|
| Real yields, DXY, ETF flows, COT for gold | B, but the relation changes by regime (real-yield correlation fell from 84% to ~5% after 2022) | Use rolling correlation, never a fixed rule (report 02) |
| Order-flow / tick-rule delta | B for the same bar, C as a forecast | ORDER FLOW, weight 0.5 |
| Retail sentiment (contrarian), COT extremes | C | SENTIMENT, weight 0.5 |
| Volume profile / POC, Market Profile | C | Levels only |
| Chart patterns (H&S, double top, wedges) | C/weak | PATTERNS, weight 0.5 |

## 3. No published evidence: kept for timing and display, lowest weight

| Method | Grade | Why it is kept |
|---|---|---|
| SMC / ICT: order blocks, FVG, BOS/CHoCH, kill zones, Model 1 | **D** | Useful *entry timing* inside an evidence-backed bias. The only evidence-backed part is the stop clusters behind swings and round numbers (Osler). Osler predicts **continuation** after a break, not "sweep then reverse". |
| AMD / Power of 3, Silver Bullet | D | Timing only |
| Wyckoff / VSA on CFD tick volume | D | Display |
| Elliott, harmonics, Wolfe waves, candlesticks, max-pain forecasting | D / none | Not added as signals |

## 4. How the final system combines them

**Overall score:**

`score = Σ (weight × vote) / Σ weight`

- Votes are +1 / −1 / 0. Methods with no data are skipped.
- Weights:

  | Method | Weight |
  |---|---|
  | PROVEN | 2.0 |
  | BANKS | 1.5 |
  | ICT (HTF trend / Model 1) | 1.0 |
  | NEWS | 1.0 |
  | SMC, AMD, PATTERNS, ORDER FLOW, PENDING, WHALE, SENTIMENT | 0.5 each |
  | RISK | 0 (tool) |

- Signal levels:

  | Score | Signal |
  |---|---|
  | ≥ 0.50 | STRONG BUY |
  | ≥ 0.25 | BUY |
  | between | WAIT |
  | ≤ −0.25 | SELL |
  | ≤ −0.50 | STRONG SELL |

**Vetoes** (always force WAIT):
- News blackout, from 30 min before to 15 min after a high-impact event.
- Risk guard at STOP (daily or drawdown limit hit).

**Grade:**

| Grade | Condition |
|---|---|
| A+ | Strong + PROVEN agrees + AI agrees and beats its coin-flip baseline on unseen data |
| A | Strong |
| B | Normal signal |
| C | No trade |

**AI LEARN:**
- A logistic regression learns the weights on this chart.
- It uses a walk-forward test that does not leak future data.
- Honest numbers: intraday direction models reach about **50–55%**. After the ±1 ATR barrier and costs, gold M5 needs about **55% to break even**.

## 5. Honest warnings (all reports agree)
- Expect every edge to lose **25–60% after publication or going live** (McLean-Pontiff 2016).
- Test each method on your own broker feed against random entries before trusting it.
- Spreads and costs decide short-term profitability. Check them in the RISK panel.
- Demo first. Size 0.25–1% per trade.

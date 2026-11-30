# Discussion 2: a gold desk's view (XAUUSD)

Panel member 2 of 5: bullion desk strategist. Sources: `02_gold_drivers.md`, `03_liquidity_microstructure.md`, `04_global_methods.md`, `05_machine_learning.md`, `06_risk_management.md`, `07_data_sources.md`, `08_news_calendar.md`, `../research_smc_ict.md`, `../research_orderflow.md`, `../research_pending_orders.md`, `../SUITE_GUIDE.md`.

## 0. Desk summary

- **Gold trades USD real rates first and chart patterns second.** In the 2026 drawdown (about $3,720 on 18 Nov, 33% off the peak) the drivers have been Fed hike pricing, real yields at multi-year highs and a firm USD. Daily gold vs DXY correlation is -0.43 in 2026 (02 §2.2). The suite has no macro vote at all; DXY sits inside BANKS as display only. That is the biggest gap.
- **An equal-weight vote double counts.** SMC, ICT, AMD and PATTERNS are four reads of the same swing structure. TSMOM, SMA200, Donchian and CTA trend are one trend factor. When those agree, 8 "votes" carry about 2 independent opinions. Votes should be grouped into factor buckets with caps (§2.3).
- **Costs set the bar.** In 2026 the gold H1 range is about $12.5 and the daily range about $100 (06 §8). ECN costs are about $0.17/oz round trip; standard accounts pay $0.20-0.60 plus slippage. On M5, break-even accuracy is about 55% (05). M1 structure signals are mostly noise after costs.
- **Time and level matter more than pattern.** The well-evidenced intraday effects in gold are: scheduled US data (S for volatility), session/opening-range behaviour (B), stop clusters at round numbers and prior highs/lows (B), fix windows (A for FX, M for gold), and the spread/liquidity state (A, as a risk gate). The suite should be organised around these.

## (a) Keep / demote / drop

| Method | Verdict | Why (gold desk view) |
|---|---|---|
| **NEWS (calendar)** | **KEEP, core** | CPI, NFP and FOMC are the largest intraday moves in gold. The CPI hour median is $66.75, 3.2x a normal hour (08 §1). Use it as a veto plus a small decaying surprise vote: the gold reaction peaks about 15 min after the release and is gone by about 4 h. |
| **DXY** (now display only inside BANKS) | **KEEP, promote to its own MACRO vote** | Strongest short-horizon driver. Use a rolling correlation and beta to set the vote's weight, because the sign flips in haven regimes where gold and USD rise together. |
| **Real yields / US10Y** (missing) | **ADD to MACRO** | It drives gold over the long run and regained power in H2-2026. Intraday proxy: broker US10Y CFD (nominal; breakevens move slowly). Daily: FRED `DFII10`. |
| **PROVEN: TSMOM / Donchian / SMA200** | **KEEP for swing bias**, merge into one TREND bucket | A-grade family evidence. Use as D1 bias, not as an intraday trigger. Expect long flat stretches on one asset. |
| **BANKS: CTA trend** | **MERGE** into TREND | Duplicates TSMOM/Donchian. Counting it separately double counts. |
| **BANKS: Initial Balance / ORB** | **KEEP** | B-grade. Use the London 08:00 UK range and the COMEX 08:20 ET range, not one generic "open". |
| **BANKS: ADR** | **KEEP as filter** | Price is a gate, not a direction: when the day has used >100% of ADR, do not chase continuation. |
| **BANKS: round numbers** | **KEEP, change grid** | Osler stop/take-profit clusters (B) are the defensible core of "liquidity". Gold needs a $10 / $50 / $100 grid, not the FX 00/50. |
| **BANKS: daily/weekly/monthly opens, PDH/PDL** | **KEEP as levels** | Prior highs and lows are where stops sit (Osler). Use them as location context. |
| **BANKS: LBMA 10:30 / 15:00 London, WM/R 16:00** | **KEEP as timing only** | The PM auction is the ETF/central-bank valuation print and flows cluster there. Pre-2015 abnormal moves were documented; re-measure on your own feed. Mark the times; vote only if the measured reversal pays net of spread. |
| **BANKS: floor pivots** | **DEMOTE to display** | No gold-specific evidence beyond being "watched levels". |
| **BANKS: seasonality** | **DEMOTE to label** | W-grade: January strong, March/April weak, monthly means far below monthly volatility. Use only as a tie-break text. |
| **ICT sessions / killzones** | **KEEP as time gate**, no vote | Timing is real (London open, NY 08:20-11:00 ET), but it says nothing about direction. |
| **ICT Model 1 / OTE / Silver Bullet** | **DEMOTE to trigger** | D-grade with no independent tests. The Silver Bullet windows overlap the NY data and COMEX open windows that do have evidence. Use only as entry timing inside a bias. |
| **ICT SMT** | **DEMOTE**, re-point it | For gold, SMT should compare XAUUSD vs XAGUSD and gold vs inverted DXY at a sweep, not FX pairs. Confirmation only. |
| **SMC (BOS/CHoCH, OB, FVG)** | **DEMOTE** | D-grade. H4/D1 structure is a useful map; M1-M5 OB/FVG counts are noise net of gold spreads. FVG fill must beat a placebo before it votes (03 §10). |
| **AMD / Power of 3** | **DEMOTE, keep the mechanical core** | An Asia-range stop run at London or NY and a reclaim is a real, recurring gold behaviour: stop clusters sit at session highs and lows. The "accumulation/distribution" story adds nothing. Vote only the sweep-and-reclaim event. |
| **PATTERNS (H&S, double top, wedges)** | **DEMOTE** | B-negative/D. Vote only when the pattern completes at an HTF level or round number; otherwise tag it. |
| **ORDER FLOW: tick rule, delta, volume profile** | **DEMOTE to confirmation** | A CFD feed has tick counts, not COMEX volume. Same-bar value is B, predictive value C. Volume profile POC/VA is a reasonable level map. |
| **ORDER FLOW: FX option expiry levels** | **REPLACE for gold** | Use CME OG open interest by strike (basis-adjusted to spot) in expiry week. Otherwise 0. |
| **PENDING / hidden orders / heatmap** | **DROP from vote**, keep the picture | "Estimated" orders cannot be verified. The OANDA book is one broker's clients. Show it as a map, never as a vote. |
| **WHALE: VSA / Wyckoff / CVD / OBV / CMF / SMI** | **DROP from vote** | D-grade, and built on tick volume. The gold "whales" trade on COMEX and in London OTC, which a CFD feed cannot see. |
| **WHALE: session VWAP, anchored VWAP** | **KEEP as levels** | Desks execute against VWAP and TWAP. Above or below the session VWAP is a fair intraday location filter. |
| **SENTIMENT: retail contrarian** | **DEMOTE** | Retail gold books are structurally long; they buy dips. A raw ">50% long, so sell" rule is a near-permanent short. Use a z-score vs the instrument's own 1-year history, extremes only. |
| **SENTIMENT: COT managed money** | **KEEP for swing only** | M-grade as a crowding gauge. The 2026 crash followed crowded longs, a margin hike and forced liquidation. Weekly data, released Friday 15:30 ET, so it has no intraday value. Plot it at release time to avoid look-ahead. |
| **PROVEN: carry** | **DROP as a vote** | Gold has negative carry (swap) and no yield. It belongs in the RISK cost model, not the direction vote. |
| **PROVEN: volatility regime** | **KEEP as gate and sizing** | A size multiplier and breakout/fade switch, never a direction vote. |
| **RISK** | **KEEP, not a vote** | Sizing, stop, R:R and heat. It gates and sizes; it does not vote. |
| **AI LEARN** | **KEEP as meta-layer only** | Must be walk-forward and cost-aware (beat p* of about 55% out of sample on M5). Show it only when its rolling out-of-sample hit rate clears the bar; otherwise grey it out. |

## (b) Recommended weights for GOLD

Scale: 0 / 0.5 / 1 / 1.5 / 2. "Intraday" means M5-H1 decisions; "Swing" means H4-D1. 0 = display or gate only, no vote.

| Method (vote) | Intraday | Swing | Note |
|---|---|---|---|
| MACRO: DXY trend (inverse) | **1.5** | **2** | Multiply by \|rolling 60-bar corr\|/0.4, capped at 1. Turn the vote off when corr > 0 (haven regime). |
| MACRO: US10Y / real yield trend (inverse) | **1** | **2** | Intraday from the US10Y CFD; swing from `DFII10`. |
| NEWS surprise vote (decaying) | **1** | 0.5 | Only for 15 min to 4 h after a release, half-life 60 min, \|z\| >= 1. The veto applies regardless (§c). |
| TREND bucket: TSMOM (3/12 m sign) | 0.5 | **2** | Bias; one bucket with the next three rows |
| TREND bucket: Donchian 55/20 | 0.5 | 1.5 | |
| TREND bucket: SMA200 (D1) | 0.5 | 1 | |
| TREND bucket: CTA trend (BANKS) | 0 | 0 | Merged; it duplicates TSMOM |
| Initial Balance / opening-range break (London 08:00, COMEX 08:20 ET) | **1** | 0 | Needs tick-volume z > 1.5 and spread ratio < 2 |
| Round-number stall/cascade ($10 / $50 / $100) | **1** | 0.5 | Cascade = close beyond the level; stall = first touch with the trend |
| Asia-range / PDH-PDL sweep and reclaim (AMD core) | **1** | 0 | Only the mechanical event votes |
| Session VWAP side | 0.5 | 0 | |
| SMC structure (BOS/CHoCH) | 0.5 | 1 | H4 structure for swing; M15 for intraday; no M1 |
| ICT Model 1 / OTE / Silver Bullet | 0.5 | 0 | Trigger only, inside an existing bias |
| SMT (XAU vs XAG / DXY) at a sweep | 0.5 | 0 | |
| PATTERNS (only at a level) | 0.5 | 0.5 | 0 when not at a level |
| ORDER FLOW tick rule / delta | 0.5 | 0 | Confirmation |
| COT managed-money index (extremes, contrarian) | 0 | **1** | Votes only when the 3-year index is >90 or <10 |
| Retail sentiment (z-score extremes, contrarian) | 0.5 | 0.5 | Votes only when \|z\| > 2 vs its own history |
| ADR, LBMA/WM/R fixes, pivots, opens, seasonality, sessions | 0 | 0 | Levels, timing and gates (seasonality is a tie-break label) |
| PENDING / hidden orders / heatmap | 0 | 0 | Display |
| WHALE VSA / Wyckoff / CVD / OBV | 0 | 0 | Display |
| Carry | 0 | 0 | Cost model |
| Volatility regime | 0 | 0 | Size multiplier and breakout/fade switch |
| AI LEARN | 0 | 0 | Meta-layer; never double-counts the votes it learns from |

### 2.3 Aggregation (replaces the raw vote count)

1. **Bucket score** = weighted mean of the votes inside a bucket, in [-1, +1]:
   - MACRO = DXY, US10Y
   - TREND = TSMOM, Donchian, SMA200
   - LEVEL/TIME = IB, round numbers, sweep, VWAP
   - STRUCTURE = SMC, ICT, SMT, PATTERNS
   - FLOW = tick rule
   - POSITIONING = COT, retail
   - NEWS
2. **Overall** = weighted mean of the bucket scores. Suggested bucket weights:
   - Intraday: MACRO 2, LEVEL/TIME 1.5, NEWS 1 (when live), TREND 1, STRUCTURE 1, FLOW 0.5, POSITIONING 0.5.
   - Swing: MACRO 2, TREND 2, POSITIONING 1, STRUCTURE 1.
3. **Labels:** |score| >= 0.35 gives BUY/SELL; |score| >= 0.6 with MACRO and TREND on the same side gives STRONG.
4. **Vetoes** (§c) override everything and show **NO TRADE: reason**.
5. **Regime-adaptive weights.** If \|corr(XAU, DXY)\| over 60 days is < 0.2, halve the DXY weight. If the real-yield beta has the wrong sign over 1 year, halve the US10Y weight. Driver weights are regime-dependent (02 §0), so measure them rather than hard-coding them.

## (c) Gold-specific vetoes

Times are New York (ET) unless stated. Brokers run on server time (often UTC+2/+3), so convert and handle UK and US daylight-saving dates separately.

| # | Veto | Rule | Evidence or reason |
|---|---|---|---|
| 1 | **Tier-1 news blackout** | CPI, core PCE, NFP, GDP advance, retail sales, ISM: no new entries from -30 to +15 min. **FOMC:** -60 min to +90 min (covers the 14:30 presser). Fed-chair speech: -15/+30. Jobless claims (Thu 08:30): -5/+5. | 08 §4.1. Gold spreads widen several-fold and stops slip. Prop firms ban ±2-5 min. |
| 2 | **Spread spike** | SpreadRatio (tick max spread ÷ 20-day same 15-min-slot median) > 2.0 blocks entries; > 3.0 is "stress": close/reduce only. Also block when spread > 10% of ATR(M5). | A-grade risk filter (03 §9). `MqlRates.spread` is the bar minimum and understates stress; use `CopyTicksRange`. |
| 3 | **Rollover / daily break** | No entries 16:45-19:00 ET (CME maintenance break 17:00-18:00, then the thin first hour of Asia). | Retail CFD spreads widen at rollover and in early Asia; flash events cluster there. |
| 4 | **Low-liquidity hours** | After the COMEX close (13:30 ET) until 16:45 ET, and Asia lull (about 23:00-02:00 ET away from the SGE fixes): no breakout entries; fades at levels only, at half size. Tick-volume slot z < -1.5 = "dead market" also blocks breakouts. | 03 §9; NY futures lead price discovery, so the post-settlement drift is thin. |
| 5 | **Friday / weekend** | No new intraday entries after **Fri 12:00 ET**; flatten intraday by **Fri 15:00 ET**. Swing positions held over the weekend use half size or a stop beyond the expected gap. **Sunday open:** no entries for the first 60 min. | Weekend gap risk; post-COMEX-close liquidity on Friday is the worst of the week. |
| 6 | **Fix and settlement windows** | No new entries ±5 min around LBMA 10:30 and 15:00 London, WM/R 15:55-16:05 London, and COMEX settlement 13:28-13:31 ET. | Spike-then-reverse around fixes (Evans 2018; KMW 2024). Stronger on month-end. |
| 7 | **ADR exhausted** | Day range >= 100% of ADR(20): no continuation entries. >= 130%: reversal setups only, and only with a sweep-and-reclaim. | Range-expansion days mean-revert intraday more often than they extend further. |
| 8 | **Holidays and thin calendars** | US holidays and half-days (the Thanksgiving week, which includes today, 30 Nov 2026), UK bank holidays (no LBMA auctions), China Golden Week and Lunar New Year (no SGE), 20 Dec-2 Jan: half size, no breakouts. | Missing physical and futures liquidity. |
| 9 | **Volatility extremes** | ATR(D1) or GVZ above its 95th percentile (1 year): half size and wider stops. Below the 10th percentile: block breakouts. | Vol regime as gate (05; a plain trailing-vol gate matches an HMM). |
| 10 | **Event flags (manual)** | CME margin change announcements, Fed blackout end, emergency Fed speakers, sudden geopolitical headlines (GPR z > 2): require MACRO confirmation. | The March 2026 rout was a margin-hike and forced-liquidation event. |

## (d) Gold playbook the suite should display

### Panel: "GOLD DESK" (one box, top right)

```
GOLD DESK   bias D1: SELL (TREND -0.8 | MACRO -0.7: DXY up, US10Y up, corr -0.45)
Session: NY AM (COMEX open 08:20)  next: LBMA PM 15:00 LDN in 0:42
Veto: none | Spread x1.1 | ADR used 64% ($64/$100) | GVZ pct 71
Levels: 3800 R ($100) | PDH 3768 | Asia H 3752 | VWAP 3741 | 3750 ($50) | PDL 3712 | 3700 S ($100)
Next event: Core PCE Fri 08:30 (blackout 08:00-08:45)
Setup: London Asia-range sweep -> SHORT on reclaim < 3752, stop 3759, T1 3741, T2 3712 (R 1.6 / 5.7)
Checklist: [x] bias [x] level [x] time [x] trigger [ ] DXY confirm [x] no veto
```

### Sessions (what to do and when)

| Session (ET, winter) | Gold behaviour | Suite action |
|---|---|---|
| **Asia** 18:00-02:00, incl. Shanghai open (09:00 Beijing = 20:00 ET; 21:00 ET in US summer) and SGE fixes 10:15 and 14:15 Beijing; Tokyo fix 9:55 JST | Physical China/India demand. The Asia-bid / West-offer split recurs but flips by regime (02 §2.12). | Build the **Asia range**. Show the SGE premium if the CSV exists. No breakouts in the lull. |
| **London** 03:00-07:00 (08:00-12:00 London); LBMA AM auction 10:30 London | First real liquidity; Asia high/low stop runs | **Setup A:** Asia-range sweep and reclaim, and the London 08:00 IB break. |
| **NY AM / COMEX** 08:20-11:00: COMEX open 08:20, data 08:30, equities 09:30, data 10:00; LBMA PM 15:00 London = 10:00 ET | Prime window. NY futures lead price discovery; the largest data moves. | **Setups B and C:** post-news momentum; COMEX 08:20-09:20 opening-range break. |
| **NY PM** 11:00-13:30 to COMEX settlement | Trend continuation or the fix unwind | Trail positions; no new breakouts after 12:30 |
| **Late NY** 13:30-17:00 | Thin after settlement | Veto #4; fades at levels only |

### Levels, in priority order

1. **PDH/PDL, PWH/PWL, Asia high/low, London high/low** (stop clusters).
2. **Round numbers:**
   - $100 is major; $50 is swing.
   - $10 is intraday. In 2026, $10 is about 1 H1 range.
   - Scale the stall and cascade bands with ATR rather than fixing them in pips: stall within 0.05×ATR(H1); cascade on a close >= 0.15×ATR(H1) beyond the level.
3. **Session VWAP** and the anchored VWAP from the last D1 swing.
4. **Daily open** (18:00 ET), weekly and monthly opens; IB high/low with 1.5x and 2x extensions.
5. **ADR high/low** projected from the session extreme.
6. **LBMA AM/PM prices** of the day, and the prior day's PM fix.
7. **CME OG large-OI strikes**, basis-adjusted, in expiry week only.
8. **HTF zones:** D1/H4 order blocks and FVGs, only where they coincide with items 1-2.

### Entry checklist (all must tick; the suite shows it)

1. **Bias (D1/H4).** The TREND bucket and the MACRO bucket agree. If they disagree, trade intraday only, at half size.
2. **Location.** Price is at a level from the list, ideally a confluence: a round number plus PDH/PDL or Asia high/low.
3. **Time.** Inside London 08:00-10:00 London or NY 08:20-11:00 ET, with no veto active.
4. **Trigger (M5/M15).** Either:
   - a sweep and reclaim (wick through, close back inside), then an M5 CHoCH in the bias direction; or
   - an IB/ORB break with tick-volume z > 1.5 and spread ratio < 2.
5. **Confirmation.** DXY moves the other way (or US10Y falls, for longs). Optionally, silver SMT or tick-rule flow above 55%.
6. **Risk.**
   - Stop beyond the sweep extreme plus 2× the current spread.
   - T1 at the next level, T2 at the ADR boundary or the opposite session extreme. R >= 1.5 to T1.
   - Risk 0.25-0.5% per trade; halve it in the high-volatility regime.

### Named setups

- **A. London Asia-range sweep:** 03:00-05:00 ET. Asia high or low swept, then a reclaim; target the opposite Asia extreme, then PDH/PDL.
- **B. NY post-data momentum:**
  - Wait 15 min after the tier-1 release and let the 15-min range form.
  - Trade the break of that range in the surprise direction when |z| >= 1 and DXY confirms.
  - Time-stop at 4 h; the NFP effect is gone by then (08 §2.1).
- **C. COMEX opening-range break:** 08:20-09:20 ET range, broken with volume, in the D1 bias direction only.
- **D. Round-number stall or cascade:**
  - First touch of $50/$100 against the H1 trend: fade, with a tight stop.
  - Close beyond the level: continuation for 15-30 min.
- **E. Fix reversal (research mode).** Show the measured pre/post reversal statistics around the 15:00 London PM auction and the 16:00 WM/R. Promote it to a vote only if the reversal pays net of spread on this broker's feed, which it must do before it gets any vote.
- **F. Swing trend:**
  - D1 Donchian 55/20 or the 12-month TSMOM sign sets the direction.
  - Enter on an H4 pullback to the OTE/50% zone or the 20-EMA during London or NY.
  - Filter: real-yield trend confirms and the COT index is not crowded the same way.
  - Stop 2×ATR(20, D1).

### Timeframe usage

- Bias: D1, plus H4 for structure.
- Setup: H1 and M15 (levels, sessions, IB, Asia range).
- Trigger: M5.
- Do not let M1 SMC, FVG, pattern or flow signals vote. Gold's cost-to-ATR ratio makes them noise.

## Missing for gold (ranked)

1. **MACRO module: DXY (broker or synthetic from 6 pairs) and US10Y / real yields (`DFII10`)**, with rolling correlation and beta and a fair-value residual. It is the main driver in 2026 and the suite has no vote for it.
2. **Gold volatility: GVZ (FRED `GVZCLS` / CBOE) and an ATR percentile regime**, used for sizing, the breakout/fade switch and veto #9.
3. **Gold market clock and price grid:**
   - COMEX 08:20 open and 13:30 settlement;
   - CME 17:00-18:00 break;
   - LBMA 10:30/15:00 auctions;
   - SGE open and fixes, and the Tokyo fix;
   - a $10/$50/$100 round-number grid in place of the FX 00/50 grid.
4. A Fed-path proxy: US02Y CFD or 2-year yield change. Hike or cut repricing drove the 2026 crash.
5. A silver cross-check: XAGUSD for SMT and the gold/silver ratio.
6. Flow and positioning CSVs: gold ETF flows (WGC/GLD holdings), the SGE premium, CME margin changes, and OG open interest by strike.
7. A holiday calendar for the US, UK and China (Golden Week, Lunar New Year), feeding veto #8.

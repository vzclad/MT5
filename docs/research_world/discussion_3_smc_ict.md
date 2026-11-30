# Discussion 3 - SMC / ICT reconciled with the evidence (panel member 3: discretionary SMC/ICT trader)

Inputs read: `research_smc_ict.md`, `research_world/03_liquidity_microstructure.md` (sections 6-10), `research_world/04_global_methods.md` (ORB, ICT, build order), `02_gold_drivers.md` (session/momentum notes), and the current Model 1 code in `Indicators/SmartMoney_Suite.mq5` (8-item `chk[]`, min score 4, vote = "live Model 1 setup, else HTF trend").

Grades follow the research files: **A** replicated / survives costs, **B** peer-reviewed mechanism or narrow sample, **C** contested or vendor-only, **D** lore / no independent test.

My position in one line: **SMC/ICT is a good vocabulary for *where and when* to enter, and a poor source of *direction*.** The parts that work are old microstructure (stop clusters, open/session effects, intraday momentum, volatility bursts) under new names. Direction should come from the evidence-backed edges (trend/TSMOM, carry, momentum). SMC/ICT should time the entry, place the stop and pick the target inside that direction.

---

## (a) Element -> evidence -> role

Roles:
- **VOTE**: may add a directional vote to the overall signal.
- **TIMING**: may only trigger, place or cancel an entry when the trend/edge filter already agrees. Never votes.
- **GATE**: a pass/fail filter for entries (risk/liquidity state). Never votes.
- **DISPLAY**: chart context and logging only. No vote, no score.

| SMC/ICT element | Evidence mapping | Grade | Role |
|---|---|---|---|
| HTF structure (D1/H4 BOS direction, swing HH/HL) | Close cousin of Donchian breakout / time-series momentum. Same information as the PROVEN EDGES trend module. | A (as TSMOM proxy) | **VOTE, but only one trend vote in total.** Either PROVEN EDGES trend or SMC HTF structure, not both. |
| Liquidity pools at round numbers (FX 00/50; XAU $10/$5, $50/$100) | Osler 2000/2003/2005: take-profits cluster *at* round numbers (stall/reversal), stops cluster *just beyond* (acceleration, cascades). One bank, 1999-2000, FX only. | B (mechanism) | **TIMING** (stall zone = no new entries into the level; target just before it). |
| PDH/PDL, PWH/PWL, session H/L, equal highs/lows (EQH/EQL) | Same Osler mechanism: stops sit beyond obvious levels. Osler 2000: published S/R predicts intraday trend interruptions better than arbitrary levels. | B (mechanism) | **TIMING** (sweep reference levels, stop placement, targets). |
| Break-and-hold beyond a stop cluster ("run" / cascade, body acceptance) | Osler cascades: crossing a stop cluster accelerates price for 15-30 min. Price-contingent orders explain over half of FX excess kurtosis. | B | **VOTE, conditional and short-lived**: one vote in the break direction for up to 30 min, only with the trend filter. |
| Sweep-and-reclaim (SFP, stop hunt, turtle soup) | Partly supported: overshoot-then-reversal under forced liquidity (Brunnermeier & Pedersen 2005; Nagel 2012). No test of the retail rule. Vendor backtests are not independent. | D (C- at round numbers / prior H/L) | **TIMING only**, in the trend direction (a pullback that sweeps counter-trend stops). Placebo test required. |
| Kill zones (London open, NY open) | Open/session effects and intraday momentum: ORB (Holmberg et al. 2013; Zarattini et al. 2023-24); first half-hour predicts last half-hour (Gao et al. 2018, R^2 about 1.6%). Liquidity and spread seasonality. | B (open effect); A (liquidity/spread state) | **GATE** (trade only when liquid) plus an opening-range **TIMING** input. Not a vote. |
| Silver Bullet exact hours (03-04, 10-11, 14-15 NY) | No test. Partly overlaps the open windows above. | D | **DISPLAY** (keep only as a sub-window of the session gate). |
| Asia range / Judas swing | The Asia range is an opening range. "Judas" = failed break of that range against the trend, i.e. an ORB failure. Testable as such. | C (as ORB-failure); D (narrative) | **TIMING** (only as "sweep of Asia H/L in the trend direction's pullback"). |
| Midnight open, NY 08:30 open, true day open | Open-anchored levels. No study of the ICT midnight-open specifically. | D | **DISPLAY**. |
| AMD / Power of 3 | Descriptive story of the daily range (open -> manipulation leg -> expansion). Not falsifiable as stated. | D | **DISPLAY**. Measurable part (where the day's high/low forms relative to the open, by session) belongs in a logged statistic, not a vote. |
| Displacement (large-body, range > 1.2 ATR) | Volatility burst / order-flow imbalance (Evans & Lyons 2002; Cont, Kukanov & Stoikov 2014). Mostly explains the same bar; weak forward power. Tick-volume z adds activity confirmation (B). | B (same-bar); C (predictive) | **TIMING** (quality filter for the structure shift). Not a vote by itself. |
| MSS / CHoCH on LTF (M1-M15) | Mechanical trigger. No independent evidence of a directional edge. | D | **TIMING** (the trigger event inside the trend). |
| FVG (3-bar gap) | The only placebo-controlled test found no advantage over size-matched random zones (under 1 pp hit-rate difference, 14/14 not significant). "Mitigation rate" (about 65%) is not an edge. | D | **DISPLAY**. Inside a valid setup it may be used as the *limit-price location* (CE), but it adds no points. |
| IFVG, BPR, vacuum/propulsion/rejection blocks, unicorn | No test. | D | **DISPLAY**. |
| Order block | Standalone bounce about 43% in an undisclosed-method broker test. No independent test. | D | **DISPLAY** (optional stop/limit reference). |
| Breaker / mitigation block | A breaker is a failed level that flips role. Polarity flip of S/R has only weak support (Osler 2000 on S/R generally). | D | **DISPLAY**. |
| Premium/discount (50% of dealing range) | No test. Acts as a pullback-depth filter. | D | **DISPLAY**. |
| OTE 62-79% (Fibonacci) | No evidence for Fibonacci ratios. A generic "enter on a pullback in a trend" has indirect support (trend plus short-term reversal). | D | **DISPLAY**; replace with a generic pullback rule (see checklist item 6). |
| SMT divergence (EURUSD/GBPUSD, XAU vs DXY/XAG) | Cross-asset lead-lag is C at best. Pivot-matching is fragile and the signal is rare. | D | **DISPLAY** (log it; promote only if logs show lift). |
| Inducement (IDM) | Not falsifiable as a forecast. | D | **DISPLAY**. |
| Draw on liquidity = target at the opposing pool | Consistent with Osler: take-profit clusters before round numbers; stops beyond swings as fuel. | B (mechanism) | **TIMING** (target selection and RR gate). |
| WM/R 4pm fix, month-end, Tokyo fix (not ICT, but inside the NY/London kill zones) | Evans 2018; Krohn, Mueller & Whelan 2024; Melvin & Prins 2015. | A | **GATE** (no entries 15:55-16:05 London; month-end flag). |
| News releases (inside kill zones) | Jumps cluster at scheduled macro releases (Andersen et al. 2003). | A (risk) | **GATE** (handled by the NEWS module). |
| Spread state | FX liquidity deteriorates jointly in stress; rollover/early-Asia gaps. | A (risk) | **GATE** (SpreadRatio <= 2.0). |

**Consequence for the overall vote.** Today the ICT module votes "live Model 1 setup, else HTF trend", and SMC structure, AMD, patterns, OB/FVG states also feed the equal-weight count. That counts the same trend information several times and gives counter-trend Model 1 setups a full vote. Proposed:
- SMC/ICT contribute **at most one directional vote** in total (HTF structure as trend proxy), and **zero** if PROVEN EDGES trend already votes.
- The **cascade** feature may add one short-lived vote (up to 30 min), only in the trend direction.
- Model 1 / Silver Bullet / OTE become an **entry trigger** that fires only when the evidence-weighted direction agrees. Their outcome stats feed the AI learning module, not the vote.
- OB, breaker, MB, FVG, IFVG, AMD, IDM, premium/discount, SMT: **display and log only**.

---

## (b) Improved ICT Model checklist (evidence-backed only)

### Required filters (hard gates; any fail = no setup)

| # | Gate | Basis | Default |
|---|---|---|---|
| G1 | **Trend/edge filter agrees** with the trade direction | TSMOM / trend (A) | PROVEN EDGES trend sign (e.g. Donchian 55/20, or 3- and 12-month return sign) == setup direction. Counter-trend setups are off by default. |
| G2 | **Liquid session** | Open effects (B); liquidity state (A) | London 07:00-11:00 UK or NY 08:00-11:30 ET (parameters, DST-aware); tick-volume slot z > -1.5 (not a dead market). |
| G3 | **Risk state clear** | Jumps at news (A); fix effects (A); spread stress (A) | No high-impact release within -30/+15 min; not 15:55-16:05 London; not rollover 16:55-18:05 NY; SpreadRatio <= 2.0. |
| G4 | **Net RR >= 2.0** to the opposing liquidity target | Cost discipline | Target = nearest opposing pool (prior swing, PDH/PDL, session extreme), placed just *before* any round number in the path; RR computed after spread. |
| G5 | **Stop beyond the cluster, not inside it** | Osler: stops cluster just beyond obvious levels | SL = sweep extreme - max(0.1 ATR, spread x 2), and also beyond the nearest round number if that is within 0.3 ATR. |

### Scored items (each logged with its own forward R-multiple)

| # | Item | Basis | Rule |
|---|---|---|---|
| 1 | **Liquidity event at an objective level, in the trend's pullback** | Osler (B mechanism); sweep rule itself C-/D | Wick through PDH/PDL, session H/L, EQH/EQL or a 00/50 (XAU $10/$5) level by >= 0.1 ATR, close back inside. Level must be one of these named levels, not an arbitrary internal pivot. |
| 2 | **Displacement with activity** | Volatility/OFI burst (B same-bar) | Body >= 0.60 x range and range >= 1.2 x ATR(14), plus tick-volume slot z >= 1.5 on the displacement bar or leg. |
| 3 | **LTF structure shift in the trend direction** within 20 bars of item 1 | Mechanical trigger | Close beyond the last internal pivot (MSS). |
| 4 | **Opening-range / intraday-momentum agreement** | ORB and intraday momentum (B) | Price on the trend side of the session opening range (first 30 min after London 08:00 UK or COMEX 08:20 ET), or the session's first-half-hour return has the trade's sign. |
| 5 | **Round-number path is clear or favourable** | Osler (B) | No 00/50 level (take-profit cluster) between entry and 1R; bonus if the target sits just beyond a stop cluster the trade direction will cross (cascade fuel). |
| 6 | **Pullback entry fills in time** | Generic trend pullback (indirect support) | Limit inside the displacement leg (FVG CE, or 50% of the leg if no FVG). Fill within 20 bars, else EXPIRED. No Fibonacci/OTE points. |

**Setup valid** = G1-G5 all pass **and** items 1-3 (the core sequence) **and** at least one of 4/5. Item 6 is execution.
Grade: A = 1-5 all true; B = 1-3 plus one of 4/5. Stats are kept separately per grade, per session and per symbol.

**Removed from the current 8-item list** (and why):
- `chk[0]` HTF POI (OB/FVG zone): D. Display only.
- `chk[3]` FVG present: always `true` in the code, so it inflates every score by 1. Remove.
- `chk[4]` discount/premium of the leg: D. Replaced by item 6's generic pullback.
- `chk[6]` kill zone as a point: moved to gate G2 (being outside liquid hours is a cost problem, not a point deduction).
- `chk[7]` SMT: D and rare. Display and log only.
- Failure-swing (`fsw`) as a substitute for a sweep: no Osler-type stop cluster is consumed, so it is graded below item 1 and logged separately.
- The minimum score of 4/8 (with one free point) admits setups with no trend agreement and no liquidity event. Replace with the gate-plus-core rule above.

**Validation required before any of this is trusted** (per `04_global_methods.md`): walk-forward with real spread and commission; compare against (i) the same entries at **placebo levels** offset by about 23/37 pips (FX) or a matched dollar offset (XAU), and (ii) random entries in the trend direction with the same stop/target logic. Use White's Reality Check / SPA when sweeping parameters. Expect few A-grade setups per symbol per month, so pool across symbols and judge on R-multiples, not hit rate.

---

## (c) Where I disagree with a pure quant view

1. **"D-grade, delete it" is too fast for sweeps.** There is no test of the retail sweep rule, but the mechanism (stops cluster beyond obvious levels; forced liquidity overshoots then reverts) is peer-reviewed. The right response is to keep the detector, classify **sweep-and-reclaim vs break-and-hold** in real time and log both against placebo levels. The cascade side already has better support than the reversal side, which most SMC traders get backwards.
2. **Unconditional placebo tests do not refute conditional use.** The FVG placebo null is about any FVG anywhere. Discretionary traders use the gap only after a sweep, with displacement, in session, with the trend. That conditional stack is untested, not refuted. The burden of proof is still on us, so it gets tested as a stack (with multiple-testing control), not credited by default.
3. **Stop placement and invalidation have value even without a directional edge.** Structure gives a defined invalidation point (beyond the sweep extreme) instead of a fixed ATR stop, and it keeps the stop outside the obvious stop cluster. This can change the R-multiple distribution. Honest caveat: a tighter stop only helps if the hit rate does not fall proportionally, so it must be measured on expectancy in R, not on RR.
4. **Crowding creates new stop clusters.** Since about 2020, many retail SMC traders put stops just beyond the same OB/FVG/swing edges. That plausibly makes "SMC-obvious" levels new Osler-type pockets. This is a hypothesis: test stop-run frequency at SMC-obvious levels against placebo levels. A pure quant model with no level map cannot see it.
5. **Session is a gate, not a coefficient.** A linear model treats time of day as one more feature. In practice, outside the liquid windows spreads, gaps and flash events dominate, and most setups should not be taken at all. I would hard-gate rather than down-weight.
6. **Where I concede to the quant view.** OB, breaker/mitigation, IFVG, OTE/Fibonacci, premium/discount, AMD/Power of 3, inducement, midnight open and the exact Silver Bullet hours are narrative. They should not vote or score. Osler's data is FX from 1999-2000 at one bank, so gold round-number effects ($10/$50) must be re-measured on our own feed (COMEX option strikes may matter more for gold). And with roughly 50 A/B setups a year per symbol, an 8-factor graded model is overfit by construction. Fewer factors, pooled across symbols, is the only way to learn anything.
7. **Keep a discretionary-override log.** A pure quant view would remove discretion entirely. I would keep it but measure it: when the trader takes or skips a setup against the checklist, log the reason and the outcome. If overrides do not add expectancy after 100+ cases, drop them.

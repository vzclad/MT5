# SMC / ICT Market-Structure Rulebook (implementation spec)

Target: `Indicators/SMC_ICT_Structure_Pro.mq5` (MT5).  Research date: 2026-11-30.
Scope: codeable rules with numeric defaults, explicit SUCCESS / FAILED outcome rules,
and an audit of the current implementation (section 8).

> **Source caveat.** ICT (Michael Huddleston) never published a formal, numeric rulebook.
> Every threshold below is either (a) taken from open-source indicator code (LuxAlgo SMC,
> TradingFinder, etc.), (b) a community convention, or (c) a design choice made here and
> marked **[design]**. Bulkowski statistics are from US equities, daily bars, and are
> *not* directly transferable to FX intraday; use them as priors, and let the indicator's
> own statistics panel measure the real rates on the live symbol.
> Direct page fetches (luxalgo.com, tradingview.com, thepatternsite.com) were blocked from
> the research sandbox, so figures were taken from search excerpts of those pages; items
> that rest on a single secondary source are flagged *(secondary)*.

---

## 0. Conventions

| Symbol | Meaning |
|---|---|
| `b` | bar index, oldest = 0 (same as the indicator's `g_*` arrays) |
| `O,H,L,C` | bar open/high/low/close |
| `ATR` | ATR(14) of the bar where an object is **created** (frozen) |
| `ATRL` | ATR(200) (long volatility measure, LuxAlgo uses `ta.atr(200)`) |
| `body(b)` | `|C-O|`, `range(b)` = `H-L` |
| `dir` | +1 bullish, -1 bearish |
| "close beyond X" | `C > X` (bull) / `C < X` (bear). Optional buffer `buf = 0.05*ATR` **[design]** |

All detection is evaluated on **closed bars only** (no repaint). Pivots are confirmed `len`
bars late; objects are created at the confirmation bar, drawn from the pivot bar.

---

## 1. Market structure

### 1.1 Pivots (swing points)

```
PivotHigh(p,len): H[p] > H[p-k] for k=1..len  (strict on the left)
                  H[p] >= H[p+k] for k=1..len (non-strict right, first of equal highs wins)
Confirmed at bar p+len.
```
Three structural layers are standard in pro tools:

| Layer | Purpose | Recommended len | Reference |
|---|---|---|---|
| Internal | micro BOS/CHoCH, IDM, LTF entries | 3–5 (LuxAlgo fixed 5) | LuxAlgo SMC |
| Swing | trend, strong/weak H/L, dealing range | 10–20 on M5-H1; LuxAlgo default **50** | LuxAlgo SMC |
| External | HTF bias / draw on liquidity | HTF swing (len 3–5 on H4/D1) | — |

Defaults kept: internal 3, swing 10 (OK for MT5 — LuxAlgo's 50 is very slow on M1–M15).
Offer an input preset "LuxAlgo-like" = 5/50.

### 1.2 Internal vs swing structure — de-duplication & confluence filter

From the LuxAlgo SMC open-source logic:
1. **An internal break is ignored if the internal level equals the current swing level**
   (`internalHigh.level != swingHigh.level`) — otherwise the same break is printed twice.
2. **Confluence filter** (optional, "filter non-significant internal structure breakouts"):
   a bullish internal break is only accepted if the breaking bar's wick bias agrees
   (upper wick vs lower wick comparison of the break bar). [Implementation hint: accept
   bull break only if `(min(O,C)-L) >= (H-max(O,C))`, i.e. the bar is not rejecting the
   level with a long upper wick; mirror for bear.]
3. Internal labels are BOS/CHoCH relative to the **internal** trend; swing labels relative
   to the **swing** trend. They are independent state machines.

### 1.3 BOS / CHoCH (trend state machine)

```
state trend ∈ {-1,0,+1}; lastPH, lastPL (unbroken, latest confirmed pivots)
on bar b:
  if lastPH exists && !lastPH.crossed && C[b] > lastPH.price (+buf):
       kind = (trend == -1) ? CHoCH : BOS ; trend = +1 ; lastPH.crossed = true
  if lastPL exists && !lastPL.crossed && C[b] < lastPL.price (-buf):
       kind = (trend == +1) ? CHoCH : BOS ; trend = -1 ; lastPL.crossed = true
```
* Break trigger = **body close** (LuxAlgo uses `crossover(close, level)`); a wick-only
  violation is a **sweep** (section 3), never a BOS.
* The first break when `trend == 0` is labelled BOS (or "initial") — not CHoCH.
* **Which high must be broken for a CHoCH?** Strictly, the swing high that produced the
  most recent lower low (the *strong/protected high*, 1.6). Using "latest pivot high" is an
  acceptable approximation only for swing len ≥ 10. **[design]** Add input
  `CHoCHUsesProtected=true`.

### 1.4 CHoCH+ (supported CHoCH)

LuxAlgo Price Action Concepts distinguishes **CHoCH** (first counter-trend break) from
**CHoCH+**, which requires a prior *failure to extend*: in an uptrend a lower high (failed
HH) printed **before** the bearish CHoCH; mirror for bullish.
```
bearish CHoCH+ := bearish CHoCH && lastPH.price < prevPH.price   (LH formed first)
bullish CHoCH+ := bullish CHoCH && lastPL.price > prevPL.price   (HL formed first)
```
A plain CHoCH is a warning; CHoCH+ / MSS are tradeable reversal confirmations.

### 1.5 Displacement (needed by MSS, OB validity, entry models)

No official number exists; consensus conventions:

| Test | Default | Source |
|---|---|---|
| body ratio `body/range` | **≥ 0.60** (some use 0.65–0.70) | Backtrex guides |
| body vs average body | `body ≥ 1.5–2.0 × SMA(body,20)` | AlphaEx (≈2× rule of thumb) |
| range vs ATR | `range ≥ 1.2 × ATR` | **[design]** |
| leaves an FVG | required for "qualified" displacement | LuxAlgo, ICT 2022 scripts |
| breaks structure | closes beyond a recent pivot | CT Displacement toolkit |

```
IsDisplacement(b,dir):
   dirOK  = sign(C-O)==dir
   strong = body(b) >= 0.60*range(b) && (body(b) >= 1.5*avgBody20 || range(b) >= 1.2*ATR)
   return dirOK && strong
DisplacementLeg(i..j,dir): ≥1 bar IsDisplacement in i..j AND ≥1 FVG of dir created in i..j+1
```

### 1.6 MSS (market structure shift)

ICT's "MSS" ≈ others' CHoCH, but **with displacement** and usually **after a liquidity raid**.
```
MSS(dir) at bar b :=
   CHoCH(dir) on the chosen layer (internal for LTF entries, swing for bias)
   AND DisplacementLeg(legStart..b, dir)           // legStart = extreme that started the move
   AND (optional) a sweep of opposing liquidity within N_sweep=20 bars before legStart
```
Labels: CHoCH (no displacement) < CHoCH+ < MSS (displacement) < MSS+sweep (highest).

### 1.7 Strong / weak highs & lows, dealing range, premium/discount

* **Strong (protected) low** = the swing low that produced the bullish BOS (the low the
  up-leg started from). **Weak high** = the current trailing top in a bull trend (expected
  to be taken). Mirror in a bear trend.
* Trailing extremes: `top = max(H)` since the last swing-high pivot reset; `bottom` likewise.
* **Dealing range** = [strong extreme, weak extreme] of the current swing leg.
* Zones (LuxAlgo SMC code): Premium = top … `0.95*top+0.05*bot`; Equilibrium band =
  `0.475…0.525` of range; Discount = `0.05*top+0.95*bot` … bot. Simple 50 % rule for
  filters: long only below EQ, short only above EQ.

### 1.8 Inducement (IDM)

```
After a bullish BOS at bar b (leg = strong low .. new high):
   IDM = the FIRST valid internal pivot low inside that leg (pullback before the break)
   status = "pending" until price trades below IDM.price
   IDM swept  (wick below, close above)    -> POIs below IDM become "armed"
Rules:
   * OB/FVG between IDM and the strong low are the high-probability POIs ("extreme POI").
   * A POI ABOVE an unswept IDM is lower quality (price is expected to take IDM first).
   * If price breaks the strong low before sweeping IDM -> structure failed (see 1.9).
```
TradingFinder: "only the FIRST valid pullback inside the leg that produced the BOS/CHoCH".
algotim scripts: external liquidity → IDM in front of it → IDM sweep → MSS.

### 1.9 Break outcome: SUCCESS / FAILED / TRAP / EXPIRED

| Outcome | Rule (bull break of level `X`, mirror for bear) | Default |
|---|---|---|
| **SUCCESS** | `H ≥ X + k_s*ATR` **before** any failure condition | `k_s = 1.0` |
| **SUCCESS (structural)** | alternative: a new swing pivot high forms above X and a HL holds above the strong low | — |
| **FAILED (fakeout)** | `C < X - buf` **before** SUCCESS, within `N_fail` bars | `buf=0.05 ATR`, `N_fail=5` (M1-M15) / 3 (H1+) |
| **TRAP / SFP-after-BOS** | FAILED **and** price then closes below the leg origin (strong low) → opposite CHoCH; record as "BOS trap" | — |
| **EXPIRED** | neither within `N_eval` bars → **neutral**, not a failure | `N_eval = 30` |
| **Late failure** | `C < X` after `N_fail` but before SUCCESS → FAILED (not "still pending") | — |

Quality grade on the break bar (for stats breakdown): body-close distance beyond X
`≥ 0.25 ATR` + displacement → "strong break"; close just beyond X with wick > body →
"weak break" (historically fails more often — measure it).

---

## 2. Points of interest (PD arrays)

### 2.0 Generic zone lifecycle (all POIs)

```
FRESH ──first touch──> TESTED ──(react k_r*ATR away)──> HELD (SUCCESS)
  │                     │
  └─close beyond far edge (or CE for FVG "strict" mode)──> FAILED ──> flipped role
                                                     (Breaker / Mitigation / IFVG)
FLIPPED ──close back through it──> DEAD
any state ──age > maxAge or > maxCount per side──> EXPIRED (not counted as failure)
```
Defaults: `k_r = 1.0 ATR`, touch = wick enters zone, failure = **body close** beyond far
edge (user toggle Close / Wick like LuxAlgo & Flux "Zone Invalidation"), `maxAge = 500` bars.
Count each zone's **first touch only** for statistics (later touches are weaker).

### 2.1 Order block (OB)

Definition: last opposite-coloured candle (or cluster) before a displacement leg that
breaks structure. Bullish OB = last down-close candle before the up-displacement.

Detection (on a bullish BOS/MSS at bar b):
```
ext = argmin L[i] for i in [pivotBar .. b-1]          // origin of the leg
ob  = last bar i ≤ ext+2 with C[i] < O[i] searching back ≤ 5 bars from ext
      (if none: ob = ext)
LuxAlgo variant: OB = the extreme bar itself; bars with range ≥ 2*ATRL are
                 "high-volatility" and their H/L are swapped (so they cannot be chosen).
Zone = [L[ob], H[ob]] (wick)  or  [L[ob], max(O,C)[ob]] (body / "defensive")
Mean threshold MT = (O[ob]+C[ob])/2  (50% of body)  — ICT entry/failure line.
```
**Validity checklist (score 0–5; require ≥ 3 for "valid", 5 = A+)**:
1. Leg out of the OB contains displacement (1.5).
2. Leg contains an **unfilled FVG** created within 3 bars of the OB.
3. Leg **broke structure** (BOS/MSS) — an OB without a break is just a candle.
4. OB (or the bar before it) **swept liquidity** (took a prior swing low / EQL / session low).
5. OB is **unmitigated** (no touch since creation) and sits in **discount** (bull) / premium (bear) of the dealing range, ideally below the IDM.

Outcome rules: SUCCESS = first touch then `H ≥ zoneTop + 1.0 ATR` before failure.
FAILED = body close below zone bottom (wick mode: low below bottom). "Strict ICT" option:
failed when body closes below **MT** after touch.

### 2.2 Breaker block vs mitigation block (exact difference)

Both are **failed OBs** that flip polarity. The difference is **whether the failed OB's leg
took liquidity (made a new extreme) before failing**:

| | Breaker (BB) | Mitigation block (MB) |
|---|---|---|
| Sequence (bearish case) | low → **higher high (sweeps prior high)** → displacement down breaks the low that preceded the HH | high → **lower high (failure swing, no sweep)** → displacement down breaks the prior low |
| Zone | the last **up-close** candle(s) before the HH (the bullish OB that failed) | the last up-close candle(s) before the LH |
| Probability | higher (stop-run + structure break) | lower |

```
On a bearish MSS/BOS at bar b breaking low Lp:
   hh = highest high between Lp's bar and b
   prevH = swing high before Lp
   bullOB = last up-close candle before hh (within 5 bars)
   if hh > prevH  -> BEARISH BREAKER    at bullOB zone
   else           -> BEARISH MITIGATION at bullOB zone
Retest: price returns into zone from below -> short.
SUCCESS: after touch, L ≤ zoneBottom - 1.0 ATR before failure
FAILED : body close above zone top (or above the hh for "structural" fail)
```
Current code flips **every** failed OB into a "breaker" (see §8).

### 2.3 Fair Value Gap (FVG)

```
bullFVG at b (3-bar pattern b-2,b-1,b):  L[b] > H[b-2]   zone=[H[b-2], L[b]]
bearFVG at b:                             H[b] < L[b-2]   zone=[H[b], L[b-2]]
Filters:
   size ≥ minFVG*ATR                       (default 0.25 ATR — keep)
   middle candle direction == dir and body(b-1) ≥ 0.5*range(b-1)  [design]
   LuxAlgo auto-threshold: |ΔC%| of the middle bar > 2 × cumulative mean |ΔC%|
   LuxAlgo also requires C[b-1] > H[b-2] (bull) / C[b-1] < L[b-2] (bear)
CE (consequent encroachment) = (top+bottom)/2
```
Fill states: `untouched` → `partially filled` (wick enters) → `CE reached` → `fully filled`
(far edge traded) → `inverted` (body close beyond far edge).
SUCCESS = touched and price moves `1.0 ATR` away in dir without body close beyond the far
edge. FAILED = body close beyond far edge → becomes IFVG. "Strict" mode: body close beyond
CE = failed (many ICT traders treat a close through CE as the gap not holding).
Note (LuxAlgo FAQ): price does **not** have to reach CE; grade by reaction.

Related imbalances (optional): **Volume imbalance** = two adjacent bodies that don't overlap
while wicks do (`min(O,C)[b] > max(O,C)[b-1]` with `L[b] ≤ H[b-1]`); **Liquidity void** =
run of ≥3 consecutive displacement bars with stacked FVGs.

### 2.4 Inversion FVG (IFVG)

FVG of dir d that received a body close beyond its far edge → zone now acts in direction
`-d`. SUCCESS = retest from the other side and move `1.0 ATR` away. FAILED/DEAD = body close
back through the zone. Optional quality: inversion bar is a displacement bar.

### 2.5 Balanced Price Range (BPR)

Overlap of a bullish FVG and a bearish FVG (opposing displacements).
```
for each new FVG f, for each live opposite FVG g created within N_bpr=20 bars:
    lo = max(f.bottom, g.bottom); hi = min(f.top, g.top)
    if hi - lo ≥ 0.1*ATR -> BPR zone [lo,hi], dir = direction of the NEWER FVG
```
Mid = (lo+hi)/2. Invalidation = body close beyond the far side (for the newer dir).
(TradingFinder variant uses overlapping IFVGs — expose as option.)

### 2.6 Rejection block

Long wick that swept a swing extreme and closed back inside. Zone = from wick extreme to the
**body** edge (bearish: `[max(O,C), H]`). Rule: wick ≥ 60 % of range (ICT Block by VIBE
default) and the wick took a pivot high/low. Entry/failure: body close above the wick high
= failed.

### 2.7 Propulsion block

Candle that trades into an earlier OB, respects it (closes back beyond the OB's MT) and
then launches the move. Detection: inside a live OB, a same-direction candle whose low
(bull) is ≥ OB.MT and next leg is displacement → zone = that candle's range. Failure =
body close below its MT. (Definitions disagree; mark as "experimental".)

### 2.8 Vacuum block

Price gap between consecutive bars (`O[b]` vs `C[b-1]`) larger than `k*ATR(14)`
(default k = 1.0) — session opens, news, weekend. Expectation: partial or full fill.
On FX MT5 data this mostly happens on Sunday open → same logic as NWOG.

### 2.9 Unicorn (Breaker + FVG overlap)

Breaker (2.2, must have the sweep) and a **same-direction** FVG whose range intersects the
breaker zone; FVG created by the same displacement that formed the breaker or later.
Entry at the overlap; stop beyond the breaker extreme; target opposing liquidity.

---

## 3. Liquidity

### 3.1 Pools

| Pool | Definition | Notes |
|---|---|---|
| BSL / SSL | every unbroken swing high / low (swing layer), plus internal ones with lower weight | resting stops |
| EQH / EQL | two or more pivot highs/lows within tolerance | LuxAlgo: pivot len **3**, threshold **0.1 × ATR(200)** |
| PDH/PDL, PWH/PWL, PMH/PML | previous day/week/month extremes (day = NY 17:00 → 17:00) | |
| Session H/L | Asia range (20:00–00:00 NY), London H/L, NY AM H/L | Judas/AMD targets |
| Opening prices | NY midnight open (00:00), 08:30 open, 09:30 equity open, weekly open (Sun 18:00) | PO3 references |
| NWOG | Friday 17:00 NY close ↔ Sunday 18:00 NY first open | keep last 5 |
| NDOG | daily 17:00 close ↔ 18:00 reopen (futures); FX: previous day close vs new day open | keep last 5 |

**EQH/EQL algorithm (improvement over consecutive-pivot only):**
```
for each new pivot high p: for each live (unswept) pivot high q within lookback 100 bars:
     if |H[p]-H[q]| ≤ tol * ATRL  (tol=0.10)   -> EQH cluster(q,p), level = max
strength = number of touches in the cluster (2 = EQH, 3+ = "triple")
```

### 3.2 Sweep vs run (the key SUCCESS/FAILED distinction for liquidity)

| | Sweep / raid (stop hunt, SFP) | Run (breakout / continuation) |
|---|---|---|
| Bar condition | `H[b] > level` and `C[b] ≤ level` (bull-side) — wick through, **body back inside** | `C[b] > level` (body acceptance) |
| Meaning | liquidity used to fill opposite orders → reversal expected | liquidity is fuel, trend continues → treat as BOS |
| SUCCESS | reversal of `2.0 ATR` from the level (or opposite MSS) before invalidation | follow-through `1.0 ATR` (see 1.9) |
| FAILED | a later **body close above the sweep wick high** → sweep becomes a run | close back below level (fakeout) |

SFP filters (LuxAlgo SFP / community): open **and** close strictly inside the level; wick
beyond level ≥ `0.1 ATR` (min breach); optional wick ≥ 50 % of bar range; optional volume
(tick volume) > SMA(20). 2-bar variant: bar b closes beyond, bar b+1 closes back inside
(lower grade).

### 3.3 Judas swing

Session-context sweep: within the first part of London (02:00–05:00 NY) or NY AM (07:00–
10:00), price moves **against the daily bias**, sweeps the Asia range extreme (or the
midnight open + a liquidity pool), then an MSS in the bias direction.
```
bias = HTF draw (D1/H4 structure)
if bias = +1 and during London KZ: L < AsiaLow and later bullish MSS (internal) -> JUDAS_BULL
SUCCESS: price trades above midnight open and reaches 2 ATR / Asia high
FAILED : body close below the Judas low after the MSS
```

### 3.4 Turtle soup (Connors/ICT)

Fade of a breakout of a **prior** extreme (20-bar high/low, PDH/PDL, session H/L, EQH):
sweep → close back inside (same or next bar). Stop: beyond the sweep wick; entry: close
back inside or LTF MSS. Equivalent to 3.2 sweep with level = named reference level.

---

## 4. Time

### 4.1 Session table (all New York local time, DST-aware)

| Window | NY time | Type |
|---|---|---|
| Asia session | 18:00 – 01:00 (KZ 20:00 – 00:00) | range building / accumulation |
| NY midnight open | 00:00 | daily PO3 reference |
| Frankfurt open | 02:00 – 03:00 | early London manipulation |
| London KZ | 02:00 – 05:00 (open 03:00) | Judas swing |
| London lull | 05:00 – 07:00 | low probability |
| NY AM KZ | 07:00 – 10:00 (some use 08:00–11:00 for indices) | 08:30 news, 09:30 equity open |
| London close KZ | 10:00 – 12:00 | reversals / retracements |
| NY lunch | 12:00 – 13:30 | avoid |
| NY PM | 13:30 – 16:00 | continuation / PM reversal |
| Daily close / rollover | 17:00 (new FX day) | spreads widen — ignore signals 16:45–18:15 |

**Silver Bullet windows** (1 h each): **03:00–04:00**, **10:00–11:00**, **14:00–15:00** NY.
**ICT macros** (optional, community lists, 20–30 min): 02:33–03:00, 04:03–04:30, 08:50–09:10,
09:50–10:10, 10:50–11:10, 11:50–12:10, 13:10–13:40, 15:15–15:45.

### 4.2 Power of 3 / AMD

Daily candle: **A**ccumulation (Asia, around the midnight/daily open) → **M**anipulation
(move against the true direction, usually 00:00–08:30 / London) → **D**istribution
(expansion 08:30–16:00). Codeable:
```
open0 = price at NY 00:00
bullish PO3 day expected if HTF bias = +1:
   manipulation = low below open0 (ideally sweeping Asia low) before 08:30/10:00
   confirmation = bullish MSS on LTF after the low
   SUCCESS: daily close > open0 and day high > Asia high
   FAILED : day closes below open0 (or price closes below the manipulation low)
```
Variants: TradingFinder AMD = 19:00–01:00 / 01:00–07:00 / 07:00–13:00 NY; PO3 Matrix =
00:00–08:30 / 08:30–16:00. Expose session boundaries as inputs.

### 4.3 DST-correct server → New York conversion (current code uses a fixed offset)

Facts: US DST = 2nd Sunday of March 02:00 → 1st Sunday of November 02:00 (UTC-4, else UTC-5).
EU DST = last Sunday of March 01:00 UTC → last Sunday of October 01:00 UTC. The rules
diverge **2–3 weeks in March and 1 week in Oct/Nov**; a fixed "server − 7" is wrong by one
hour in those weeks on EU-DST GMT+2/+3 servers. Many brokers instead track **US** DST
(server = NY+7 all year so there are 5 daily candles); for those, a fixed 7 is right.

```
enum BrokerDST { BROKER_US_ALIGNED /*NY+7 always*/, BROKER_EU_DST /*GMT+2 winter, +3 summer*/,
                 BROKER_FIXED /*GMT+X no DST*/, BROKER_AUTO };
UTC(serverTime):
   US_ALIGNED: utc = server - (isUSDST(server-7h) ? 3h : 2h)
   EU_DST    : utc = server - (isEUDST(server) ? 3h : 2h)
   FIXED     : utc = server - X h
   AUTO      : live offset = TimeTradeServer() - TimeGMT() (rounded to 30 min); infer rule
               by checking the hour of the weekly Sunday open in history (17:00 NY = 00:00
               server for US-aligned). Not usable in the tester (TimeGMT = server time).
NY(utc) = utc - (isUSDST_utc(utc) ? 4h : 5h)
isUSDST_utc(t): between 2nd Sun Mar 07:00 UTC and 1st Sun Nov 06:00 UTC
isEUDST(t):     between last Sun Mar 01:00 UTC and last Sun Oct 01:00 UTC
```
Default input: `BROKER_US_ALIGNED` (most common for GMT+2/+3 MT5 brokers), with the others
selectable. Draw kill zones on M1–H1 only (as now).

---

## 5. Entry models (state machines)

Common objects: `HTF_POI` (OB/FVG/BB on H1–D1 in the bias direction), `LTF` = chart TF
(M1–M15). Every state has a timeout; any timeout → `EXPIRED` (not counted as a loss).

### 5.1 ICT Model 1 (HTF POI + LTF raid + MSS + FVG)

```
S0 IDLE
  -> S1 when price enters an HTF_POI of dir d (bias from D1/H4 structure == d)
S1 IN_POI   (timeout 48 LTF bars; abort if body close beyond HTF_POI far edge)
  -> S2 when an LTF sweep of opposite liquidity occurs (internal pivot low / EQL / session low for d=+1)
S2 SWEPT    (timeout 20 bars; abort if body close beyond sweep extreme)
  -> S3 when LTF MSS(d) with displacement (1.6) forms
S3 MSS      record leg [sweepExtreme .. MSS high]; find FVGs (and OB) in the leg
            require entry FVG in DISCOUNT of the leg (below 50 %) for d=+1
  -> S4 ARMED limit at FVG top (aggressive) or CE (default) or OTE 0.705
S4 ARMED    (timeout 30 bars; cancel if price reaches target before fill;
             cancel if body close below FVG bottom before fill)
  -> S5 FILLED
S5 TRADE    SL = sweepExtreme - 0.1*ATR (or below OB); TP1 = leg high (internal), TP2 = opposing
            swing liquidity; require RR(TP2) ≥ 2.0 else reject at S4
  SUCCESS = TP hit before SL; FAILED = SL hit first (same-bar both -> FAILED, conservative)
```
**Failure-swing variation**: S2 accepts a *failure swing* instead of a sweep — a higher low
(d=+1) that fails to take the prior low, followed by MSS above the intermediate high. Lower
grade (score −1). Stop below the higher low.

**SMT variation**: S2 accepts an SMT divergence (5.4) at the swing instead of / in addition
to the sweep (score +1).

### 5.2 ICT 2022 Mentorship model

```
1 Raid: sweep of PDH/PDL, Asia H/L, London H/L, or an internal swing (in KZ preferred)
2 MSS : LTF CHoCH within 20 bars of the raid, with qualified displacement
        (displacement bar body ≥ 1.5× avg body AND the leg leaves an FVG)
3 FVG : first FVG in the displacement leg (default: the one closest to the MSS level)
4 Entry: limit at FVG near edge / CE (default CE)
5 Stop : beyond the raid extreme (aggressive: beyond the FVG's first candle)
6 Target: opposing liquidity (nearest swing high/low beyond 1R); require ≥ 2R
Invalidation: price exceeds the raid extreme before entry; MSS->entry timeout 20 bars
```

### 5.3 OTE / IOFED

* **OTE**: Fibonacci of the displacement leg that created the MSS/BOS (anchor 0 = leg end,
  1 = leg origin — anchored to the **leg**, not the trailing dealing range). Zone 0.62–0.79,
  sweet spot 0.705; EQ 0.5. Wick-to-wick default, body option. Valid only if price first
  retraces past 0.5. Targets: −0.27, −0.62 (ICT extensions), −1.0, −2.0 (classic −0.272,
  −0.618).
* **IOFED** (Institutional Order Flow Entry Drill): limit order at the **near edge** of the
  FVG (first tap), no need to reach CE. Earliest/lowest-risk fill but highest miss rate;
  stop beyond the FVG's origin candle or the leg origin.

```
OTE state: after MSS(d) leg [A(origin), B(end)], R=|B-A|
   ARMED while price retraces; fill when price in [B - 0.79R, B - 0.62R] (d=+1)
   FAILED if price closes beyond A (leg origin) before TP
   SUCCESS if TP (= B or −0.27 ext) hit first
```

### 5.4 SMT divergence

Compare swing pivots of two correlated symbols over the same window (same TF, aligned by
time, pivot len 3–5, tolerance: pivots within ±2 bars count as the same swing).
```
Positive correlation (EURUSD/GBPUSD, ES/NQ):
   bearish SMT: A makes HH (H_A > prevH_A) while B makes LH/EQH (H_B ≤ prevH_B)
   bullish SMT: A makes LL while B makes HL
Inverse correlation (EURUSD vs DXY):
   bearish EURUSD SMT: EURUSD makes HH while DXY does NOT make an LL (DXY low ≥ prev low)
   bullish EURUSD SMT: EURUSD makes LL while DXY does NOT make an HH
   i.e. mirror the second series (use -price or swap highs/lows) then apply the positive rule.
SMT is a CONFIRMATION, not an entry: valid only if it occurs at an HTF POI or a liquidity
sweep, and only after MSS. Invalidated if the lagging symbol subsequently makes the new
extreme too (divergence closed).
```
MT5: load the second symbol via `CopyRates(symbol2, ...)`, align by `iBarShift`.

### 5.5 Silver Bullet

```
Window W ∈ {03-04, 10-11, 14-15 NY}
1 During W (or ≤ 30 min before), a sweep of a nearby liquidity pool (session H/L, internal pivot)
2 Displacement away -> first FVG created INSIDE W in the opposite direction of the sweep
3 Entry: limit at FVG (edge or CE) — must fill inside W
4 Stop beyond the sweep extreme; target the nearest opposing liquidity; require ≥ 2R
   (some versions: minimum target distance; for indices ICT cited ~10–15 handles; FX: ≥ 1.5 ATR(M5))
FAILED: SL first, or no fill before W ends (EXPIRED)
"No sweep -> just an FVG, not a Silver Bullet."
```

### 5.6 Signal scoring (replace simple sum with weighted model)

| Factor | Weight |
|---|---|
| HTF bias aligned (D1/H4) | 2 |
| Liquidity sweep / SMT before the setup | 2 |
| MSS with displacement (vs plain CHoCH 1) | 2 |
| POI quality (OB validity score ≥3, breaker with sweep, unicorn) | 1–2 |
| Entry in discount/premium of the leg; OTE | 1 |
| Kill zone / Silver Bullet window | 1 |
| Unmitigated / first touch | 1 |
| IDM swept before POI | 1 |
| RR to opposing liquidity ≥ 2 | gate (reject if not) |
Grade: A+ ≥ 10, A 8–9, B 6–7; show grade on the signal label and in stats.

---

## 6. Classical chart patterns (from zigzag pivots)

### 6.1 Pivot source

Use the swing pivot sequence (alternating H/L; when two same-type pivots occur consecutively
keep the more extreme). Use a separate pattern pivot length (default 5) or an ATR zigzag
(reversal ≥ 2 × ATR). Each pattern uses the last 4–7 alternating pivots P1..Pn.

Tolerances (Lo, Mamaysky & Wang 2000 used ±1.5 % of the average for "equal" extrema on daily
stocks, ±0.75 % for rectangles); for FX intraday use **ATR-relative**: `eqTol = 0.25 × ATR`
(peaks) and `0.5 × ATR` (troughs) **[design]**, or `≤ 10 % of pattern height`.

### 6.2 Definitions

| Pattern | Pivot rules | Confirmation | Target (measure rule) | Stop |
|---|---|---|---|---|
| **Double top** | P1=H, P2=L(valley), P3=H; `|P3−P1| ≤ eqTol`; height `h=P1−P2 ≥ 2 ATR`; bars P1→P3 ≥ 10 (LMW: ≥ 22 days) | **close below valley P2** | `P2 − h` (Bulkowski: only ~43 % reach full target for Eve&Eve; use 0.5–0.75h as TP1) | above max(P1,P3) |
| **Double bottom** | mirror | close above the peak | `P2 + h` | below min |
| **H&S top** | P1=LS(H), P2=L, P3=Head(H), P4=L, P5=RS(H): `P3 > P1 + 0.5ATR`, `P3 > P5 + 0.5ATR`; `|P1−P5| ≤ 0.5·(P3−neck)` (LMW: shoulders within 1.5 % of avg); `|P2−P4|` → neckline slope `≤ 0.3·h` per pattern width; time symmetry `(t3−t1)/(t5−t3) ∈ [0.5,2]`; prior up-leg required | **close below neckline** (line P2–P4 extrapolated) | neckline − h, h = head − neckline at head time | above RS (conservative: above head) |
| **Inverse H&S** | mirror | close above neckline | neckline + h | below RS |
| **Rising wedge** | ≥ 5 pivots; both trendlines (through highs, through lows) slope up, lower line steeper (converging); ≥ 2 touches each within 0.25 ATR | close below lower line | wedge start (base) / height at breakout | above last high |
| **Falling wedge** | mirror (both down, converging) | close above upper line | wedge base | below last low |
| **Symmetrical triangle** | highs descending, lows ascending, ≥ 2 touches each | close outside; valid breakout zone 60–80 % of the way to apex (Bulkowski: ~74 %) | height at widest × 0.66 (up) / 0.48 (down) (Bulkowski via secondary) or full height | opposite line |
| **Ascending / descending triangle** | flat side: highs within eqTol; other side rising/falling | close beyond flat side | height | last pivot opposite side |
| **Flag / pennant** | pole = displacement leg ≥ 3 ATR in ≤ 10 bars; flag = 5–20 bars counter-slope channel retracing ≤ 50 % of pole | close beyond flag channel | pole length (Bulkowski: half-staff, flag at midpoint) | opposite side of flag |
| **Rectangle** | tops within 0.75 % (LMW) / eqTol, bottoms likewise, ≥ 2 each | close outside | height | opposite side |

### 6.3 Pattern outcome rules

```
CONFIRMED  : neckline/boundary close (pattern not counted before this)
SUCCESS    : reaches TP1 = 0.5 × measured move (and record whether full target reached)
FAILED     : close back inside beyond the neckline by > 0.25 ATR, or stop hit first
BUSTED     : (Bulkowski) breaks out, moves < 10 % (equities) — use < 0.5h or < 1 ATR(D1) for FX —
             then reverses and closes beyond the OPPOSITE side of the pattern
             -> generate a signal in the busted direction (busted patterns often outperform)
UNCONFIRMED: price never closes beyond neckline within 2× pattern width -> discard (not failure)
PULLBACK/THROWBACK: retest of neckline after breakout (Bulkowski: 60–72 % of patterns) ->
             offer retest-entry mode
```
SMC mapping: a confirmed double top = EQH swept/failure-swing + bearish CHoCH; H&S right
shoulder = LH (CHoCH+). Show patterns as confluence factors, not standalone signals.

### 6.4 Published statistics (Bulkowski, US stocks, daily, bull market unless noted)

"Break-even failure" = price moves < 5 % beyond the breakout before reversing.

| Pattern | Perf. rank | BE failure | Avg move | Pullback | Meets target |
|---|---|---|---|---|---|
| H&S top | 9 / 36 | 19 % | −16 % | 68 % | 51 % |
| Inverse H&S (bottom) | top tier | ~11–17 % *(secondary)* | +38–45 % | ~65 % | ~66–74 % *(secondary)* |
| Double top Eve&Eve | 12 / 36 | 20 % | — | 65 % | 43 % |
| Double top Adam&Adam | 19 / 36 | 25 % *(secondary)* | — | — | — |
| Double bottom | — | ~11–12 % *(secondary)* | +40–50 % | — | — |
| Rising wedge (down / up breakout) | 36/36 · 32/39 | 51 % / 19 % | −9 % / +38 % | 72 % | 32 % / 63 % |
| Falling wedge (up) | weak | ~26 % *(secondary)* | — | — | breaks 61–62 % to apex |
| Symmetrical triangle (up/down) | "awful" | 25 % / 37 % | +34 % / −12 % | 62 % / 65 % | breakout 60 % up, at 74 % to apex |
| Ascending triangle (up/down) | — | 17 % / 38 % *(secondary)* | — | — | 63 % break up |
| Descending triangle | — | 22 % / 23 % *(secondary)* | — | — | — |
| Flag (up/down) | — | 44 % / 45 % | +9 % | — | 46 % / 46 % |
| High & tight flag | 30 / 39 | 15 % *(secondary)* | +39 % | — | 82 % (half-height) |
| Busted H&S top | — | — | +35 % avg | — | — |

Takeaways for the indicator: (1) **require confirmation** — Bulkowski's confirmation study
shows unconfirmed twin peaks/troughs fail far more often than confirmed ones; (2) use
**partial targets** (full measure rule is met only 32–63 % of the time); (3) rising-wedge
downside breaks and flags are poor; H&S, inverse H&S, double bottoms are the strongest;
(4) **busted** patterns are a valid reverse signal.

---

## 7. What makes commercial / open-source SMC tools "advanced"

| Feature | LuxAlgo SMC (free) | LuxAlgo ICT Concepts / PAC | Flux Charts | TradingFinder | Ours |
|---|---|---|---|---|---|
| Internal + swing BOS/CHoCH, color candles, historical/present mode | ✔ | ✔ (+CHoCH+) | ✔ | ✔ | ✔ (no CHoCH+, no mode) |
| Internal confluence filter / de-dup | ✔ | | | | ✘ |
| Strong/weak high-low, trailing extremes | ✔ | ✔ | | | partial (no labels) |
| OB with volatility filter (ATR / cum. mean range), mitigation close/wick | ✔ | ✔ | ✔ volumized | ✔ refine aggressive/defensive | partial |
| Breaker vs mitigation split | | ✔ | ✔ breakers | | ✘ (all failed OBs = breaker) |
| FVG auto-threshold, MTF FVG, extend N bars | ✔ | ✔ + IFVG, BPR, volume imbalance | ✔ volumized | ✔ | partial (no BPR, no MTF) |
| Displacement highlighting | | ✔ | ✔ | | ✘ |
| Liquidity: EQH/EQL, BSL/SSL zones, sweeps, static vs dynamic (trendline) | ✔ EQ | ✔ | ✔ grabs | ✔ static/dynamic | partial (no trendline liquidity) |
| NWOG / NDOG | | ✔ (up to 50) | | ✔ | ✘ |
| Kill zones, Silver Bullet, macros, session ranges | | ✔ | ✔ SB | ✔ | partial (no SB/macros/Asia range) |
| PDH/PDL/PWH/PWL/PMH/PML, MTF levels | ✔ (D/W/M) | ✔ | ✔ | ✔ | D/W only |
| Premium / discount / EQ zones | ✔ | ✔ | | | ✔ |
| OTE / fib of displacement leg | | ✔ | | | anchored to trailing range |
| Entry models (2022, Unicorn, SB, CRT) with SL/TP | | | ✔ | ✔ (many "Setup" scripts) | generic score signal |
| Backtest / performance dashboard per setup | | | ✔ (win rate, adjust settings) | | ✔ basic counts |
| Multi-symbol screener / SMT | | | ✔ screeners | ✔ SMT | ✘ |
| Alerts for every object (any-alert-function) | ✔ | ✔ | ✔ | ✔ | partial |

Missing "advanced" items to add (priority order):
1. Breaker vs mitigation split; Unicorn; BPR; NWOG/NDOG; Silver Bullet; Asia range & midnight open.
2. MSS-with-displacement & CHoCH+ labels; IDM; strong/weak labels.
3. DST-correct NY time engine (4.3).
4. Entry-model state machines (5.1–5.5) with per-model statistics: win rate, avg R,
   expectancy, profit factor, MFE/MAE in ATR, breakdown by kill zone and by grade.
5. SMT with a user-chosen correlated symbol (positive / inverse toggle).
6. Classical patterns as confluence (section 6) with busted-pattern logic.
7. Present-only vs historical mode, MTF OB/FVG (project H1/H4 zones on the LTF), object
   count limits, "show only unmitigated".

---

## 8. Audit of the current implementation (`SMC_ICT_Structure_Pro.mq5`)

**Gets wrong**
1. **Breaker logic** (`UpdateZones`, state 2): every OB that receives a close beyond its far
   edge becomes a "breaker". Per ICT, a breaker requires the OB's leg to have **swept a prior
   extreme**; otherwise it is a **mitigation block**. Store `sweptBefore` on OB creation
   (2.2) and label accordingly.
2. **Kill zones / DST** (`KZIndex`): `InpServerMinusNY = 7` is fixed. Correct only for
   US-aligned brokers; wrong by 1 h for ~3–4 weeks/year on EU-DST brokers and wrong all
   summer/winter on fixed-offset brokers. Implement 4.3.
3. **Timeout counted as failure** (`UpdateEvents`: `age >= InpEvalBars → res = -1`;
   same for sweeps): inflates failure stats. Use a separate EXPIRED state.
4. **Late close-back ignored**: a BOS that closes back below the level after `InpFailBars`
   bars stays pending and can later be scored SUCCESS. Rule should be "FAILED if close back
   beyond the level before the success target, any time" (with `InpFailBars` only used to
   flag a *fast* fakeout/trap).
5. **OTE / premium-discount in `Score`** is computed on the trailing top/bottom (which reset
   at every new pivot) instead of the **displacement leg that produced the MSS/BOS**.
6. **No displacement check on BOS/CHoCH or OB creation**: any close beyond a pivot creates
   an OB, so many OBs are low-quality; add the 0–5 validity score (2.1).
7. **Internal/swing duplication**: internal breaks at the same level as a swing break are
   not filtered (1.2).
8. **EQH/EQL** compares only the two most recent consecutive pivots; a cluster search over
   all live pivots (3.1) finds far more real pools. Tolerance should use a long ATR
   (`ATR(200)`, LuxAlgo) so it doesn't shrink in quiet sessions.
9. **Score redundancy**: swing trend + internal trend + HTF bias are 3 of 9 points and are
   highly correlated; a sweep is only "within 20 bars" with no check it is the sweep that
   started the leg. Use the weighted model (5.6).

**Missing**: CHoCH+ / MSS labels, IDM, strong/weak H/L labels, mitigation blocks, BPR,
CE/MT lines, volume imbalance, rejection/propulsion/vacuum blocks, Unicorn, NWOG/NDOG,
midnight/08:30 opens, Asia range, Silver Bullet windows, macros, PO3/AMD daily model,
Judas swing, turtle soup on named levels, SMT, all entry-model state machines, classical
chart patterns, per-model/per-session statistics (R-multiples, expectancy), MTF POIs,
monthly levels, present-only mode, wick/close invalidation toggle.

**Fine as is**: pivot strictness (left strict, right non-strict), body-close BOS trigger,
wick-only = sweep, closed-bar evaluation, HTF trend uses last *closed* HTF bar (no lookahead),
FVG min size 0.25 ATR, EQ tolerance 0.10 ATR, kill-zone hours (Asia 20–00, London 02–05,
NY 07–10, LC 10–12), conservative SL-first resolution of same-bar SL/TP hits.

---

## Appendix A — recommended inputs (defaults)

| Input | Default |
|---|---|
| Internal / swing pivot len | 3 / 10 (preset LuxAlgo 5 / 50) |
| Break trigger | Close (option Wick) ; buffer 0.05 ATR |
| Displacement: body/range, body/avgBody(20), range/ATR | 0.60, 1.5, 1.2 |
| Break success / fakeout window / eval window | 1.0 ATR / 5 bars / 30 bars (timeout = EXPIRED) |
| Sweep min breach / success | 0.1 ATR / 2.0 ATR reversal |
| OB search back from extreme / validity min score | 5 bars / 3 of 5 |
| High-volatility bar (OB exclusion) | range ≥ 2 × ATR(200) |
| Zone invalidation | Close (option Wick); FVG strict-CE option off |
| FVG min size | 0.25 ATR; middle-bar body ≥ 0.5 range |
| BPR min overlap / max age between FVGs | 0.1 ATR / 20 bars |
| EQH/EQL tolerance / lookback | 0.10 × ATR(200) / 100 bars |
| Rejection block wick share | ≥ 60 % |
| Vacuum gap | ≥ 1.0 × ATR(14) |
| NWOG/NDOG to keep | 5 / 5 |
| Broker DST mode | US-aligned (NY+7) |
| Model timeouts (POI→sweep / sweep→MSS / MSS→fill) | 48 / 20 / 30 bars |
| Min RR to opposing liquidity | 2.0 |
| OTE | 0.62 / 0.705 / 0.79, valid after > 0.5 retrace |
| SMT pivot len / time alignment tolerance | 3 / ±2 bars |
| Pattern pivot len / equal tolerance / min height | 5 / 0.25 ATR / 2 ATR |

---

## Sources

**Structure / SMC indicators**
- [Smart Money Concepts (SMC) — LuxAlgo, TradingView](https://www.tradingview.com/script/CnB3fSph-Smart-Money-Concepts-SMC-LuxAlgo/) · [LuxAlgo library page](https://www.luxalgo.com/library/indicator/smart-money-concepts-smc/)
- [LuxAlgo SMC settings read from the code (proea)](https://proea.app/en/blog/luxalgo-smart-money-concepts-settings) · [ProRealCode port (len 50, ATR 200)](https://www.prorealcode.com/topic/smart-money-concepts-luxalgo/) · [Python port / CC BY-NC-SA licence note](https://github.com/makeitcount89/Trading-Smart-Money)
- [ICT Concepts — LuxAlgo](https://in.tradingview.com/script/ib4uqBJx-ICT-Concepts-LuxAlgo/) · [LuxAlgo ICT Concepts library](https://luxalgo.com/library/indicator/ict-concepts)
- [Change of Character / CHoCH+ — LuxAlgo](https://www.luxalgo.com/library/concept/change-of-character/) · [LuxAlgo Price Action Concepts](https://www.luxalgo.com/library/indicator/luxalgo-price-action-concepts.md)
- [Displacement — LuxAlgo](https://www.luxalgo.com/library/concept/displacement.md) · [AlphaEx: displacement](https://www.alphaexcapital.com/smart-money-concepts/displacement-in-ict-trading) · [Backtrex body-ratio guide](https://backtrex.com/en/blog/ict-displacement-candle-body-ratio-threshold-guide) · [CT Displacement FVG Toolkit](https://kr.tradingview.com/script/9XR0LViS-CT-Displacement-FVG-Toolkit/)
- [Inducement after BOS — TradingFinder](https://tradingfinder.com/education/forex/inducement-after-bos) · [ICT inducement tutorial](https://innercircletrader.net/tutorials/what-is-inducement-in-forex/) · [Institutional Inducement Engine (algotim)](https://www.tradingview.com/script/PmB3ihNU-Institutional-Inducement-Engine-algotim/) · [Inducement Sweep Strategy (algotim)](https://cn.tradingview.com/script/BfwdOETc-Inducement-Sweep-Strategy-algotim/)
- [Complete SMC guide (strong/weak highs) — MQL5 blog](https://www.mql5.com/en/blogs/post/772364)

**POIs**
- [ICT Order Block — TradingView education](https://www.tradingview.com/education/ictorderblock) · [Order block anatomy & refinement — LuxAlgo](https://www.luxalgo.com/library/concept/order-block-anatomy-and-refinement.md) · [ATAS: OB & breakers](https://atas.net/blog/what-are-ict-order-blocks-and-breaker-blocks-in-trading/)
- [ICT Breaker & Mitigation Blocks explained](https://cn.tradingview.com/chart/GBPCAD/3M3OxgVu-ICT-Breaker-Mitigation-Blocks-EXPLAINED) · [Breaker vs mitigation deep dive](https://tradingstrategyguides.com/day-12-breaker-blocks-mitigation-blocks-explained-ict-smc-deep-dive/) · [IQ Option: breaker blocks & failed setups](https://blog.iqoption.com/en/breaker-blocks-explained-bullish-bearish-and-failed-setups/)
- [Consequent Encroachment — LuxAlgo](https://www.luxalgo.com/library/concept/consequent-encroachment/) · [Equiti: ICT 50 % rule (CE vs MT)](https://www.equiti.com/sc-en/news/trading-ideas/ict-50-percent-rule-premium-discount-fvg/) · [Balanced Price Range — LuxAlgo](https://www.luxalgo.com/library/concept/balanced-price-range.md) · [HTF BPR script](https://www.tradingview.com/script/9Ylk05RI-HTF-BPR-Balanced-Price-Range/)
- [Rejection block](https://therighttrader.com/learn/smart-money-concepts/rejection-block) · [Propulsion block](https://therighttrader.com/learn/smart-money-concepts/propulsion-block) · [ICT Block by VIBE (rejection 60 %, vacuum ATR)](https://www.tradingview.com/script/HBQwO2OD-ICT-Block-By-VIBE/)
- [ICT Unicorn Model (Kodexius)](https://cn.tradingview.com/script/LSZLk5vJ-ICT-Unicorn-Model-Kodexius) · [Unicorn ICT Signals (TradingFinder)](https://www.tradingview.com/script/9uGRHvXH-Unicorn-ICT-Signals-TradingFinder-Breaker-Block-FVG-Zones/)

**Liquidity**
- [Swing Failure Pattern — LuxAlgo](https://www.luxalgo.com/library/concept/swing-failure-pattern.md) · [SFP script — LuxAlgo](https://in.tradingview.com/script/YmWELClV-Swing-Failure-Pattern-SFP-LuxAlgo)
- [Judas Swing — LuxAlgo](https://www.luxalgo.com/library/concept/judas-swing.md) · [Equiti: Judas swing](https://www.equiti.com/sc-en/news/trading-ideas/judas-swing-ict-false-breakout-liquidity-sweep/) · [ICT Turtle Soup script](https://www.tradingview.com/script/n7MU1chB-ICT-Turtle-Soup-Liquidity-Reversal) · [Turtle soup vs Judas](https://fxnx.com/en/blog/turtle-soup-vs-judas-swing-smart-money-traps-revealed)
- [OpenGaps library (NWOG/NDOG times)](https://in.tradingview.com/script/ETDTQW1i-OpenGaps/) · [ICT NWOG/NDOG — TradingFinder](https://in.tradingview.com/script/EEnbbfQH-ICT-NWOG-NDOG-Gaps-TradingFinder-New-Opening-Gaps)
- [TradingFinder SMC (static/dynamic liquidity, refine modes)](https://de.tradingview.com/script/7Q5CbHhr-Smart-Money-Concept-TradingFinder-Major-OB-FVG-Liquidity) · [Order Blocks Finder — TradingFinder](https://www.tradingview.com/script/MRx6ze6n-Order-Blocks-Finder-TradingFinder-Major-OB-Supply-and-Demand/)

**Time**
- [Killzones — LuxAlgo](https://www.luxalgo.com/library/concept/killzones.md) · [Kill zones ideas — TradingView](https://www.tradingview.com/ideas/killzones)
- [Silver Bullet — LuxAlgo](https://www.luxalgo.com/library/concept/silver-bullet.md) · [Silver Bullet strategy guide](https://chartinglens.com/blog/ict-silver-bullet-strategy) · [Silver Bullet First/Last FVG](https://www.tradingview.com/script/vuaOLrLz-Silver-Bullet-First-Last-FVG/)
- [PO3 / AMD Matrix](https://www.tradingview.com/script/U2dRoPqn-PO3-AMD-Matrix/) · [Power of 3 — TradingFinder](https://tradingview.com/script/5thZ7SVC-Power-Of-3-ICT-01-TradingFinder-AMD-ICT-SMC-Accumulations) · [AMD — LuxAlgo](https://www.luxalgo.com/library/concept/accumulation-manipulation-distribution.md)
- [DST-safe sessions in MQL5](https://www.mql5.com/en/blogs/post/781133) · [DST gap on GMT+2/+3 servers](https://www.mql5.com/en/forum/517402) · [Detect broker timezone & DST (MQL5 article)](https://www.mql5.com/en/articles/16171) · [News filter an hour off](https://www.mql5.com/en/blogs/post/779751)

**Entry models**
- [ICT 2022 Mentorship Model (TFO)](https://www.tradingview.com/script/uMi5os2q-ICT-2022-Mentorship-Model-TFO) · [ICT 2022 Model script](https://vn.tradingview.com/script/YejmvDrr/)
- [Market Maker Model — Equiti](https://www.equiti.com/uae-en/news/trading-ideas/market-maker-model-ict-buy-sell-models/)
- [OTE — LuxAlgo](https://www.luxalgo.com/library/concept/optimal-trade-entry/) · [OTE explained](https://tradingstrategyguides.com/understanding-ict-optimal-trade-entry-ote/)
- [IOFED playbook](https://fxnx.com/en/blog/ict-iofed-your-precision-entry-playbook) · [ICT IOFED tutorial](https://innercircletrader.net/id/tutorial/latihan-entri-aliran-pesanan-institusional-ict/)
- [SMT divergence — TradingFinder](https://tradingfinder.com/education/forex/ict-smt-divergence) · [SMT method (MQL5 blog)](https://www.mql5.com/en/blogs/post/773694) · [Triple SMT](https://fxnx.com/en/blog/ict-triple-smt-divergence-spot-smart-money)

**Chart patterns**
- Bulkowski: [H&S top](https://www.thepatternsite.com/hst.html) · [H&S bottom](https://ThePatternSite.com/hsb.html) · [Eve&Eve double top](https://thepatternsite.com/ppEEDT.html) · [Double top setup](https://thepatternsite.com/dtsetup.html) · [Rising wedge](https://www.thepatternsite.com/risewedge.html) · [Symmetrical triangle](https://thepatternsite.com/st.html) · [Flags](https://thepatternsite.com/flags.html) · [High tight flag](https://www.thepatternsite.com/HTFStudy.html) · [Busted patterns](https://thepatternsite.com/BustedPatterns.html) · [Confirmation study](https://www.thepatternsite.com/Confirmation.html)
- Secondary summaries: [reversal-pattern math](https://learning-ta.pages.dev/learn/reversal-patterns) · [Wedges (Tradeify)](https://tradeify.co/education/wedges-rising-and-falling) · [Triangles (Tradeify)](https://tradeify.co/education/triangles-ascending-descending-and-symmetrical)
- [Lo, Mamaysky & Wang (2000), Foundations of Technical Analysis — NBER w7613](https://www.nber.org/papers/w7613) · [MIT page](https://web.mit.edu/Alo/www/Papers/techanal.html)
- [Structured H&S detector (ATR tolerances, time symmetry)](https://vn.tradingview.com/script/xEMi8od2-Structured-Head-and-Shoulder-Pattern-MastersinMarkets/)

**Feature benchmarks**
- [Price Action Toolkit — Flux Charts](https://www.tradingview.com/script/jdpqyYIr-Price-Action-Toolkit-Flux-Charts) · [Flux Charts ICT Unicorn (backtest dashboard)](https://it.tradingview.com/scripts/ictunicorn)

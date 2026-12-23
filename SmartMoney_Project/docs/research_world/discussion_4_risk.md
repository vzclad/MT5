# Discussion 4 - Risk gates, signal grading and presentation (panel member 4: head of risk, prop desk)

Inputs read: `06_risk_management.md`, `08_news_calendar.md`, `03_liquidity_microstructure.md` (section 9 spread stress), `05_machine_learning.md` (honest OOS accuracy, cost breakeven), `FINAL_proven_methods.md` (weighted score, current vetoes and grades), `discussion_3_smc_ict.md` (one trend vote only), `SUITE_GUIDE.md` (current OVERALL row).

My position in one line: **a signal is not tradeable because many methods agree. It is tradeable only when every risk gate is green AND its measured out-of-sample edge survives today's costs.** Most of the time the correct output is "WAIT" or "NO TRADE", and the screen must make that the normal, calm state.

Why this matters for retail: heavy day traders' gross profits did not cover costs, and only about 1% earned reliably net of costs (Barber, Lee, Liu, Odean). More frequent trading performed worse (Clare et al. 2013). Traders with morning losses took more risk in the afternoon (Coval & Shumway 2005). Measured discipline predicts later success (Locke & Mann 2005). All cited in `06`.

---

## (a) Hard vetoes (any one forces NO TRADE, whatever the vote)

Evaluation order: data health, then account state, then market state, then signal. The first failing gate is shown as the reason.

| # | Gate | Default (input) | Veto rule | Amber (downgrade one letter) | Evidence |
|---|---|---|---|---|---|
| V1 | **News blackout** | `NewsPreMin=30`, `NewsPostMin=15`, `NewsPostFOMCMin=90`, `PropNewsMin=2` (FTMO funded) or 5 (strict firms) | No new entry from **T-30 to T+15 min** of any HIGH-importance event in the symbol's currencies (gold = USD; EURUSD = USD+EUR). FOMC: T-30 to **T+90** (covers 14:30 presser). Prop window applies on top if wider. | MODERATE events and Fed-chair speeches: T-10 to T+15. FOMC day and NFP/CPI day as a whole: size capped at B. | Pre-release drift starts about 30 min before 9 of 20 key releases (Kurov et al. 2019); price jumps at once but volatility persists (ABDV 2003); volume surges ~15 s after even zero-surprise prints (Chaboud et al.); gold's CPI/NFP hour median $62-67 = about 3.2x a normal hour (FXStreet 2026); FTMO funded bans open/close within +/-2 min. (`08` s.2, `06` s.6) |
| V2 | **Daily loss limit** | `PersonalDailyStopPct=2.0` of start-of-day equity, realised + floating; prop preset adds firm floor | Day P&L <= **-2.0%**, OR firm daily buffer used **>= 80%**, OR remaining buffer < 2 x planned risk. Locked until the server day reset (`ResetHourServer`). | Day P&L <= -1.0% or firm buffer used 50-80%: grade capped at B (half risk). | Coval & Shumway 2005 (loss-chasing after morning losses); FTMO 5%-of-initial on equity; status bands green <50% / amber 50-80% / red >80% (`06` s.6, s.10.7). |
| V3 | **Cost too high vs stop** | `MaxCostPctSL=10`, `AmberCostPctSL=5`; `MaxSpreadRatio=2.0`, `StressSpreadRatio=3.0` | All-in cost **c = (live spread + commission + slippage) / SL distance > 10%**, OR live spread > **2.0x** the 20-day median for the same 15-min slot. | c = 5-10%. SpreadRatio > 3.0 on >= 3 majors at once: show MARKET STRESS banner. | At c = 10% and 1R the breakeven win rate is (1+c)/2 = **55%**, the top of the honest OOS band of 52-56% (`05` s.1); at c = 5% it is 52.5%. Gold table in `06` s.8: $2 SL = 17.5% (veto), $5 SL = 7% (amber), $15 SL = 2.3% (green). Spread-ratio block > 2.0 is the grade-A risk gate in `03` s.9. Use tick max spread, not `MqlRates.spread` (bar minimum). |
| V4 | **Low-liquidity hours** | `RolloverBlockNY=16:45-18:30` (= 23:45-01:30 on NY-close GMT+2/+3 servers), `SundayOpenBlockMin=60`, `FridayCutoffNY=15:00` | No entries in the rollover window, the first 60 min after the weekly open, or after 15:00 NY Friday for signals on M1-H1. | Early Asia to Tokyo open (01:30-03:00 server); US/UK bank holidays (`CALENDAR_TYPE_HOLIDAY`); thin flag ILLIQ_z > 2 or lambda_z > 2. | Retail spreads widen at rollover and early Asia, where flash events (GBP Oct-2016, JPY Jan-2019) occurred; jumps cluster in thin hours (Lahaye, Laurent & Neely 2011). (`03` s.6, s.9). The Friday cutoff is practitioner convention (weekend gaps fill through stops), not a tested result. |
| V5 | **Max trades per day** | `MaxTradesDay=4` (account), `MaxTradesSymbolDay=2`, `LossCooldownMin=30` | 4 entries today across the account, or 2 on this symbol: NO TRADE until reset. After any stop-out: no new signal on that symbol for 30 min or 2 bars of the signal timeframe, whichever is longer. | 3rd trade of the day: only grade A is shown as tradeable. | 4 x 0.5% risk = the 2% daily stop, so the cap and the stop agree. Trading frequency hurts net returns (Barber et al.; Clare et al. 2013); cooldown targets loss-chasing (Coval & Shumway). |
| V6 | **Consecutive losses** | `MaxConsecLosses=3` | 3 losses in a row (account-wide, counted from deal history): NO TRADE until next server day; the first trade after the pause is capped at B until a win. | 2 in a row: capped at B (half risk). | `06` s.10 default. Note: a streak of ~8 losses in 200 trades is normal at q=0.5 (`06` s.4), so the pause is behavioural (stop tilt), not proof that the edge broke. The edge check is in grading (G-drift below). |

Structural vetoes (the RISK module already computes them):

| # | Gate | Rule |
|---|---|---|
| V7 | No edge after costs | E_R at the Wilson lower bound p_L <= 0 **and** E_R at p_hat < +0.05R: shown as "NEGATIVE EV", never tradeable (`06` s.10.5). |
| V8 | Size impossible | Lots below the minimum lot at the allowed risk ("risk too small for this SL"), or `OrderCalcMargin` fails (`06` s.10.3). |
| V9 | Stop inside noise | SL < 0.5 x ATR(14) of the signal timeframe (amber 0.5-1.0 ATR) (`06` s.2). |
| V10 | Portfolio heat | Open heat + this trade > `MaxHeatPct=3`, same-currency same-direction counted at rho = 1 (long XAU + long EURUSD = 2x short USD); any open position without SL = unbounded, NO TRADE (`06` s.7, s.10.10). |
| V11 | Max-loss cushion | Equity - MaxLossFloor < 16 x the minimum-lot risk (N_surv = 2 x ln(200)/ln(1/q) at q = 0.5, Grossman-Zhou). |
| V12 | Data health | Calendar not synced (`ERR_CALENDAR_TIMEOUT`) or Strategy Tester without the exported CSV: cap at B and show "NEWS ?" (fail-safe, not fail-open). No tick for > 60 s in an active session: NO TRADE. |

Signals are evaluated on **closed bars only**. A forming bar shows "forming" and never fires an alert.

---

## (b) Signal grading: the weakest of three legs

`Grade = min(Leg1 Confluence, Leg2 Measured OOS, Leg3 EV after costs)`, then one letter down per amber gate, then NO TRADE if any veto. Grades are computed per **symbol x timeframe x direction x confluence bucket**, because accuracy differs by all four.

| | Leg 1: Confluence (independent families) | Leg 2: Measured out-of-sample accuracy | Leg 3: Expected value after today's costs |
|---|---|---|---|
| **A** | Weighted score (FINAL s.4) >= 0.50 **and** >= 3 independent families agree **and** none of the A/B-evidence methods (PROVEN trend, NEWS) opposes | n_OOS >= **100** resolved trades; Wilson p_L (z = 1.645) >= p*; >= 4 of 6 purged folds above p*; not "too good" | E_R(p_L) > 0 **and** E_R(p_hat) >= **+0.10R** |
| **B** | Score >= 0.25 and >= 2 families agree | n_OOS >= **30**; p_hat >= p* + 0.02 | E_R(p_hat) >= **+0.05R** |
| **C** | Anything weaker | n_OOS < 30 ("UNPROVEN"), or p_hat < p* + 0.02 | E_R(p_hat) < +0.05R |

Definitions:
- **Families** (votes inside a family are correlated, so a family counts once): (1) Trend: PROVEN TSMOM / BANKS CTA trend / ICT HTF trend / SMC HTF structure, one vote in total (agrees with discussion 3); (2) Levels and fixes: BANKS round numbers, fix flows, IB; (3) News surprise vote (only in NEWS_POST with |z| >= 1); (4) Flow: ORDER FLOW, PENDING, WHALE; (5) Positioning: SENTIMENT, COT; (6) Structure timing: SMC, ICT Model 1, AMD, PATTERNS. Six structure methods agreeing is one opinion, not six.
- **p*** = (1 + c) / (RR + 1), with c at the live spread and the planned RR (`06` s.4). E_R = p x avgWinR - (1 - p) x avgLossR - c.
- **OOS** = the AI LEARN purged walk-forward: >= 6 chronological folds, purge + embargo >= label horizon (12 bars), costs in the barriers, same-bar double touches counted as losses (`05` s.2, s.6). In-sample stats never count.
- **"Too good to be true"**: p_hat > 0.60 on a 1R label (or more than 10 points above the gross breakeven at other RR), or SQN > 7, caps the grade at C with "AUDIT: likely leakage" (`05` s.1, `06` s.4).
- **G-drift (live check)**: after 30 live graded trades, if live mean R < OOS mean R - 2 SE, demote that bucket one letter and show "Live below backtest". Edges lose 25-60% after going live (McLean-Pontiff, FINAL s.5).

Meaning for the user:

| Grade | Shown as | Risk the RISK module offers | Alert |
|---|---|---|---|
| A | TRADEABLE (green) | `RiskPct` = 0.5%, never above min(1.0%, 1/4-Kelly at p_L) | Yes, once per bar close, max 1 per symbol per 30 min |
| B | TRADEABLE - HALF SIZE (amber) | 0.25% | Yes, same throttle |
| C | WATCH ONLY (grey) | 0 (calculator still works, labelled "not recommended") | No |
| any veto | NO TRADE + reason (red) | 0 | No; one alert when the veto starts and ends |

Replace the word "STRONG" in the OVERALL row. Vote agreement is not strength; only Leg 2 and Leg 3 measure strength. FINAL's "A = Strong" grade should become this three-leg rule.

Worked example (why A is rare): 1R label, n = 100, p_hat = 55%, H1 gold c = 2.3%: p* = 51.2%, p_L = 46.8%, so Leg 2 = B, E_R(p_hat) = +0.077R, so Leg 3 = B. The grade is B even with 5 families agreeing. It takes about n = 1,000 at 55% for p_L (52.4%) to clear p*. That is intended: A must be earned with data.

---

## (c) The top OVERALL bar

Left to right, in priority order (the risk state comes first because it overrides everything):

```
[TRADEABLE] XAUUSD M15  BUY ▲  GRADE B (half size)  | 3/6 families | OOS 55% (low 47%, n=212) vs need 51% | EV +0.08R net
            RISK: GREEN  day -0.4% / stop -2.0%  trades 1/4  losses 0/3  heat 0.5%/3%  spread 1.1x  | 0.25% = 0.06 lot
            NEXT NEWS: US CPI 15:30 in 02:14:30  | session: London-NY overlap
```
Vetoed state (raw vote kept visible but small, so the user learns why):
```
[NO TRADE: NEWS BLACKOUT]  US CPI 15:30 - entries reopen 15:45 (12:04 left)    raw vote: BUY, would be B
```

Mandatory fields:
1. **Status chip**: TRADEABLE / HALF SIZE / WATCH ONLY / NO TRADE + reason code (NEWS, DAILY STOP, COST, THIN HOURS, TRADE LIMIT, LOSS STREAK, HEAT, NO EDGE, DATA).
2. **Signal**: BUY / SELL / WAIT with the signal timeframe; closed-bar value only.
3. **Grade** A/B/C and the risk it allows.
4. **Evidence**: families agreeing x/6; OOS p_hat, its lower bound and n; p* needed; EV in R after costs. Tooltip shows the three legs and which one set the grade.
5. **Risk status**: colour band, day P&L vs daily stop, trades today x/4, consecutive losses x/3, heat x%/3%, spread ratio, lots and $ at risk for the planned SL.
6. **Next news**: name, server time, countdown; turns red inside the blackout; "NEWS ?" when the calendar is unavailable.
7. **Session / liquidity**: Asia, London, NY, overlap, ROLLOVER (thin), HOLIDAY.

---

## (d) User-facing warnings (exact wording, one per state)

| Trigger | Message |
|---|---|
| V1 | "News blackout: {event} at {time} (in {mm} min). No new entries until {time+15}. Spreads can widen several times and stops can slip." |
| V1 prop | "Your prop preset bans opening or closing trades within +/-{n} min of this release. Check your firm's current rules." |
| V2 | "Daily stop reached ({pnl}%). Trading is paused until {reset}. Traders who keep going after a losing morning tend to take bigger risks." |
| V2 amber | "Half of today's loss allowance is used. Size is halved." |
| V3 | "Costs are {c}% of your stop. At 1R you need a {p*}% win rate just to break even. Widen the stop on a higher timeframe or skip." |
| V4 | "Thin market ({window}). Spreads are wider and price gaps are more likely." / "Weekend in {h}h: positions held over the weekend can gap through stops." |
| V5 | "Trade limit reached ({n}/{max} today). Overtrading is the most common reason retail accounts lose." |
| V5 cooldown | "Stopped out {m} min ago. Next signal on this symbol in {k} min." |
| V6 | "{n} losses in a row. Paused until {reset}. Streaks like this are normal for any system; the pause protects your decisions, not your strategy." |
| V7 | "Negative expectancy after costs on this setup. Not tradeable." |
| C / unproven | "Unproven: fewer than 30 out-of-sample trades for this setup on {symbol} {tf}. Watch only." |
| Too good | "Backtest hit rate {p}% is unrealistically high. This usually means future data leaked into the test. Treated as unproven." |
| G-drift | "Live results are below the backtest for this setup. Grade lowered." |
| V10 | "You already risk {heat}% on USD-linked positions (long XAUUSD + long EURUSD = 2x short USD). Limit {max}%." / "Open position without stop loss: risk is unlimited." |
| V12 | "News calendar not loaded. Check the calendar yourself before trading." |
| Always (footer) | "This indicator does not place trades. Even grade A loses often: at 55% you lose 45 of 100 trades. Out-of-sample results are estimates, not guarantees. Demo first; risk 0.25-1% per trade." |

Alert hygiene: alerts fire only on a closed-bar change into A or B, at most once per symbol per 30 min, never during a veto. An alert on every vote flip trains the user to overtrade.

---

## Differences from `FINAL_proven_methods.md` that the panel should settle

1. FINAL grades by vote strength only ("A = Strong"). I propose the three-leg minimum, so no signal is graded A without measured OOS edge after costs.
2. FINAL has two vetoes (news, risk guard STOP). I propose V1-V12; V3 (cost vs stop) and V4 (thin hours) rest on the grade-A risk-gate evidence in `03`.
3. Trend information must count once in confluence (PROVEN, BANKS CTA, ICT HTF, SMC HTF are the same signal), as discussion 3 also argues.
4. Calendar or data unavailable must cap the grade (fail-safe), not silently pass.

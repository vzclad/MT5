# 08 — News / Economic-Event Trading for Gold & FX, and the MT5 Calendar API

Scope: which scheduled events move XAUUSD and USD pairs, what the evidence says about drift before, at and after a release, how dealers handle news, and how to build a NEWS module from the MQL5 built-in Economic Calendar.

> Research note (2026-11-30): mql5.com could not be fetched from this session (DNS blocked). The MQL5 signatures below come from search-result extracts of the official docs and the MQL5 book, plus long-standing API knowledge. Items marked **[verify]** should be checked in MetaEditor (F1) before coding.

---

## 1. Which events move gold and USD most

Gold is priced in USD and pays no yield, so it trades mainly through **US real yields and the dollar**. A hawkish or strong-data surprise lifts yields and the USD, and gold falls. A dovish or weak-data surprise does the opposite ([FXStreet NFP/gold](https://www.fxstreet.com/analysis/us-august-nonfarm-payrolls-preview-analyzing-gold-price-reaction-to-nfp-surprises-202409051000), [CME gold commentary](https://www.cmegroup.com/videos/2026/06/05/gold-futures-decline-as-strong-payrolls-boosted-yields-6-5-26.html)). The calendar has no "XAU" currency, so **gold uses USD events**.

| Tier | Event (US, ET release time) | Why it matters | Typical size (evidence) |
|---|---|---|---|
| 1 | **FOMC decision** (14:00 statement, 14:30 press conference; SEP/dots 4×/yr) | Resets the policy-rate path | Gold swung **≥2% in a 48h window around all 7 Fed meetings** in one year, against a ~1.5% normal 48h range ([BullionVault](https://www.bullionvault.com/gold-news/opinion-analysis/trading-gold-runaround-now-01312023)) |
| 1 | **CPI** (08:30, mid-month) | Main inflation surprise in the current regime | Gold's 08:30–09:30 NY range: **median $66.75** over the last 6 CPIs, **3.2×** a normal weekday hour ($21.11) ([FXStreet, Nov-2026](https://www.fxstreet.com/analysis/cpi-stress-test-the-inflation-hour-has-been-as-wide-as-payrolls-202611090857)) |
| 1 | **NFP** + unemployment + avg. hourly earnings (08:30, 1st Friday) | First complete labour data of the month. ABDV-2003 and later studies rank it the top FX mover | Same gold hour: **median $61.94** over the last 7 NFPs ([FXStreet](https://www.fxstreet.com/analysis/cpi-stress-test-the-inflation-hour-has-been-as-wide-as-payrolls-202611090857)). 15 min after release, gold averaged **+$4.95 on misses and −$4.78 on beats** ([FXStreet](https://www.fxstreet.com/analysis/us-august-nonfarm-payrolls-preview-analyzing-gold-price-reaction-to-nfp-surprises-202409051000)) |
| 2 | **Core PCE** (08:30, end of month) | The Fed's preferred gauge, but largely nowcast from CPI/PPI | Usually smaller than CPI because the surprise is small |
| 2 | **GDP advance** (08:30, quarterly) | Growth surprise | Significant for gold in intraday futures data ([Christie-David, Chaudhry & Koch 2000](https://scholarscommons.fgcu.edu/esploro/outputs/journalArticle/Do-macroeconomics-news-releases-affect-gold/99384088373606570)) |
| 2 | **ISM Manufacturing / Services** (10:00, 1st / 3rd business day) | First survey data of the month; *prices paid* feeds inflation expectations | Moderate |
| 2 | Retail sales, PPI, JOLTS (08:30 / 10:00) | Growth and inflation | Moderate. Gold reacts strongly to CPI and capacity utilisation, with PPI and GDP also significant ([Christie-David et al.](https://scholarscommons.fgcu.edu/esploro/outputs/journalArticle/Do-macroeconomics-news-releases-affect-gold/99384088373606570)) |
| 3 | Initial jobless claims (08:30 Thursday) | Weekly, usually noise | Small, but large in labour-stress regimes |
| var | **Fed Chair / FOMC speeches**, Jackson Hole, testimony | Policy-path signalling; no forecast, so no "surprise" value | Can equal tier-1 events. The Fed's communication blackout runs from the 2nd Saturday before a meeting to midnight the day after, so no Fed speeches fall in that window **[verify date rule]** |

For EURUSD, GBPUSD and similar pairs, add the other currency's tier-1 events (ECB/BoE decisions, euro-area flash HICP, UK CPI). With a server on GMT+2/+3 (NY-close aligned), 08:30 ET maps to **15:30 server** and 14:00 ET to **21:00 server**.

---

## 2. Evidence: before, at and after the release

### 2.1 The surprise (actual − forecast) is what moves prices
- **Andersen, Bollerslev, Diebold & Vega (2003, AER 93(1):38–62)**, "[Micro Effects of Macro Announcements: Real-Time Price Discovery in Foreign Exchange](https://www.nber.org/papers/w8959)". Five-minute USD/DEM, GBP, JPY, CHF and EUR data over six years:
  - Announcement **surprises produce conditional-mean jumps**. The price adjusts almost at once, while volatility stays elevated for longer.
  - **Sign asymmetry:** bad news moves the USD more than good news ([Kellogg summary](https://insight.kellogg.northwestern.edu/article/currency_exchange_rates)).
  - Timing matters: earlier releases in the month (NFP, ISM) carry more weight. The paper uses **standardized surprises**, S = (A − F)/σ(A − F).
- **Chaboud, Chernenko & Wright**, EBS one-minute and one-second EUR/USD and USD/JPY data ([Fed IFDP 903](https://www.federalreserve.gov/econres/ifdp/trading-activity-and-exchange-rates-in-high-frequency-ebs-data.htm), [IFDP 823](https://www.federalreserve.gov/pubs/ifdp/2004/823/default.htm)):
  - The price moves almost immediately, and volume and volatility surge about 15 s later.
  - **Volume spikes even when the release matches expectations.** It is higher when forecasters disagree more.
  - Practical consequence: zero-surprise releases still bring noise and whipsaw.
- **Gold specifically:**
  - Intraday futures studies find strong responses to CPI and capacity utilisation, with GDP and PPI also significant ([Christie-David et al. 2000](https://scholarscommons.fgcu.edu/esploro/outputs/journalArticle/Do-macroeconomics-news-releases-affect-gold/99384088373606570)). Smales studies COMEX gold with VAR-GARCH ([Curtin](https://espace.curtin.edu.au/bitstream/handle/20.500.11937/28039/227202_227202.pdf?sequence=2)).
  - FXStreet's NFP samples: gold's reaction is **strongest about 15 min after release and unrelated to the NFP deviation 4 h later** ([FXStreet 2022](https://www.fxstreet.com/analysis/us-july-nonfarm-payrolls-preview-analyzing-golds-reaction-to-nfp-surprises-202208041322)). They suggest profit-taking into the London fix as one reason for the fade.

### 2.2 Pre-announcement drift
- **Lucca & Moench (2015, JF)**, "[The Pre-FOMC Announcement Drift](https://www.newyorkfed.org/medialibrary/media/research/staff_reports/sr512.html)" ([Liberty Street summary](https://libertystreeteconomics.newyorkfed.org/2012/07/the-puzzling-pre-fomc-announcement-drift)):
  - The S&P 500 earned about **49 bp in the 24 h before scheduled FOMC announcements** over 1994–2011, about 80% of the equity premium. The FOMC-day excess return was about 33 bp, against about 1 bp on other days.
  - There is **no drift in Treasuries, money-market futures, or before other macro announcements**.
  - The drift is larger when the yield curve is flat and implied volatility is high.
  - Later work reports the drift weakened after the sample (Kurov, Wolfe & Gilbert 2021, "The disappearing pre-FOMC announcement drift", *Finance Research Letters* **[verify]**). Treat it as a regime-dependent bias, not a rule.
- **FX on FOMC days**: Mueller, Tahbaz-Salehi & Vedolin (2017, JF), "[Exchange Rates and Monetary Policy Uncertainty](https://eprints.lse.ac.uk/77256/)":
  - A **short-USD, long-other-currencies portfolio earns significantly larger excess returns on FOMC days**.
  - The effect is larger for high interest-rate differentials, rises with policy uncertainty, and grows further during easing cycles.
  - Inference, not tested for gold: on FOMC days there is a mild USD-weak, gold-supportive prior.
- **Before other releases**: Kurov, Sancetta, Strasser & Wolfe (2019, JFQA), "[Price Drift Before U.S. Macroeconomic News](https://www.skidmore.edu/economics/documents/KSSW2017-PriceDriftBeforeUSMacroeconomicNews.pdf)" ([ECB WP 1901](https://ecb.europa.eu/pub/pdf/scpwps/ecbwp1901.lv.pdf)):
  - In E-mini and 10-year note futures, **9 of the 20 most important releases drift in the "correct" direction starting about 30 min before release**. The drift averages about 40% of the total move.
  - The authors attribute it to leakage plus superior forecasting.
  - Practical consequence: blackout should start about 30 min before tier-1 events, and trading the pre-release drift is not a retail edge.

### 2.3 After the release: momentum or reversal?
- **Evans & Lyons (2008, JFE)**, "[How is macro news transmitted to exchange rates?](https://www.nber.org/papers/w9433.pdf)":
  - **About two-thirds (at least half in some versions) of the news effect reaches FX prices through order flow** rather than through the instant jump.
  - News raises order-flow volatility, so part of the adjustment continues after the first print. This supports **short-horizon continuation** in the direction of the surprise.
  - The degree of permanence is disputed (Breedon & Vitale; Froot & Ramadorai), per a [Fed note](https://www.federalreserve.gov/pubs/IFDP/2005/830/revision/ifdp830.htm).
- ABDV 2003: the mean jump is fast. The persistent part is **volatility**, not direction.
- Gold-NFP evidence (above): the directional link fades within hours.
- **Synthesis for an indicator:**
  - The first seconds to minutes are untradeable for retail (spread and slippage).
  - From about 5–15 min to about 1–4 h, the surprise sign is a weak continuation vote. It is stronger when |z| is large and the surprise is "bad news".
  - Beyond about 4 h, give it no weight.
  - Small or zero surprises produce whipsaw, not trends.

### 2.4 How institutions and liquidity behave
- **Volume surges after the release, including on zero-surprise prints**, and the price gaps before volume arrives ([Chaboud et al.](https://www.federalreserve.gov/econres/ifdp/trading-activity-and-exchange-rates-in-high-frequency-ebs-data.htm)).
- In the US Treasury market, spreads widen and depth thins just before and at the release, then volume spikes (Fleming & Remolona 1999, *JF*, "Price formation and liquidity in the U.S. Treasury market" **[verify]**).
- **Primary interdealer FX (EBS) can stay tight.** CME claims EUR/USD median spreads were 17% *lower* over a US CPI release ([CME](https://www.cmegroup.com/articles/2025/fx-traders-lovers-of-the-light.html)). This is a vendor claim.
- Retail and CFD feeds aggregate LPs who pull quotes or apply last-look. Their **spreads typically widen several-fold for seconds to minutes**, and stops slip. Measure this on your own broker's ticks.
- **Stress events are different from scheduled releases.**
  - In the April-2025 tariff shock, EUR/USD intraday volatility rose about 5× and on-book spreads doubled while sweepable depth collapsed ([Risk.net](https://www.risk.net/ja/markets/7961368/eurusd-liquidity-worse-than-covid-on-april-9-dealers-say)).
  - In a CME data-centre outage, EUR/USD spreads widened about 8× ([Risk.net/SNB](https://www.risk.net/node/7963144)).
- **Common desk and prop practice:**
  - Flatten or tighten risk before tier-1 releases.
  - Cancel resting stops and limits that sit near the price.
  - Many prop-firm and funded-account rules ban opening or closing trades **about ±2 min around high-impact news** **[verify per firm]**.
  - Algos switch off quoting or widen. Execution desks avoid the release minute and the first post-release minutes.

---

## 3. The MQL5 Economic Calendar API

Sources: [Calendar functions](https://www.mql5.com/en/docs/calendar), [structures](https://Mql5.com/en/docs/constants/structures/mqlcalendar), [CalendarValueHistory](https://Mql5.com/en/docs/calendar/calendarvaluehistory), [CalendarValueLast](https://mql5.com/en/docs/calendar/calendarvaluelast), [MQL5 book: calendar](https://Mql5.com/en/book/advanced/calendar/calendar_overview), [change tracking](https://mql5.com/en/book/advanced/calendar/calendar_change_last), [build 2005 release notes](https://www.metatrader5.com/en/releasenotes/terminal/1920).

### 3.1 Functions
```cpp
int  CalendarCountries(MqlCalendarCountry &countries[]);
bool CalendarCountryById(const long country_id, MqlCalendarCountry &country);
int  CalendarEventByCountry(string country_code, MqlCalendarEvent &events[]);     // "US"
int  CalendarEventByCurrency(const string currency, MqlCalendarEvent &events[]);  // "USD"
bool CalendarEventById(ulong event_id, MqlCalendarEvent &event);
bool CalendarValueById(ulong value_id, MqlCalendarValue &value);
bool CalendarValueHistory(MqlCalendarValue &values[], datetime from, datetime to=0,
                          const string country_code=NULL, const string currency=NULL);
bool CalendarValueHistoryByEvent(ulong event_id, MqlCalendarValue &values[],
                                 datetime from, datetime to=0);
int  CalendarValueLast(ulong &change_id, MqlCalendarValue &values[],
                       const string country_code=NULL, const string currency=NULL);
int  CalendarValueLastByEvent(ulong event_id, ulong &change_id, MqlCalendarValue &values[]);
```
- `CalendarValueLast` with `change_id = 0` returns 0 records and writes the current database change ID into `change_id`. Later calls return only the records changed since that ID, such as new actuals, revised forecasts or rescheduled times. This is the cheap polling primitive.
- The country and currency filters are combined with AND.
- Error codes:
  - `ERR_CALENDAR_MORE_DATA` (5400)
  - `ERR_CALENDAR_TIMEOUT` (5401): the database is not synced yet, so retry on the next timer tick
  - `ERR_CALENDAR_NO_DATA` (5402)
  
  **[verify numbers]**

### 3.2 Structures and enums
- **MqlCalendarCountry**: `id, name, code ("US"), currency ("USD"), currency_symbol, url_name`.
- **MqlCalendarEvent**: `id, type (CALENDAR_TYPE_EVENT | _INDICATOR | _HOLIDAY), sector, frequency, time_mode, country_id, unit, importance, multiplier, digits, source_url, event_code, name`.
  - `importance`: `CALENDAR_IMPORTANCE_NONE < _LOW < _MODERATE < _HIGH`.
  - `time_mode`: `CALENDAR_TIMEMODE_DATETIME | _DATE | _NOTIME | _TENTATIVE`. Only `DATETIME` has an exact minute, so use it for countdowns.
- **MqlCalendarValue**: `id, event_id, time, period, revision, actual_value, prev_value, revised_prev_value, forecast_value, impact_type`.
  - The value fields are `long` **scaled ×1,000,000**, and **`LONG_MIN` means the value is missing**.
  - Use the methods instead of raw fields: `HasActualValue() / HasForecastValue() / HasPreviousValue() / HasRevisedValue()` and `GetActualValue() / GetForecastValue() / GetPreviousValue() / GetRevisedValue()`. The getters return a double, or NaN when the value is unset.
  - `impact_type` (`CALENDAR_IMPACT_NA | _POSITIVE | _NEGATIVE`) is the calendar's own judgement of the actual's effect **on that country's currency**. It already handles "lower is better" series such as unemployment and jobless claims, so use it as the direction of the surprise.
- **Time zone:** every calendar time is **trade-server time**. Compare against `TimeTradeServer()`, not `TimeLocal()` or `TimeGMT()`. Historical times may have been converted with the server's *current* UTC offset, so values across a DST change can be 1 h off **[verify on your server]**.
- **Forecast caveat:** `forecast_value` is the calendar provider's forecast, which may differ from the Bloomberg or Reuters consensus. Treat the surprise as noisy and standardize it.

### 3.3 Availability
- **Live chart:** works in EAs, scripts, services and **indicators**.
  - In an indicator, the calls are synchronous on the symbol's shared indicator thread.
  - Call them from `OnTimer` (`EventSetTimer(30..60)`) with cached results, **never from `OnCalculate` on every tick**.
- **Strategy Tester:** **not available**. The calls return nothing or error 4014 (`ERR_FUNCTION_NOT_ALLOWED`) ([forum 326554](https://www.mql5.com/en/forum/326554), [forum 449652](https://www.mql5.com/en/forum/449652), [forum 312462](https://mql5.com/en/forum/312462)).
  - The standard workaround is to export the calendar while live to a CSV or binary file in `FILE_COMMON`.
  - Then load it when `MQLInfoInteger(MQL_TESTER)` is true, shipping the file with `#property tester_file "news_usd.csv"`.
  - See [MQL5 article 22231](https://www.mql5.com/en/articles/22231), [article 22196](https://www.mql5.com/en/articles/22196), and the MQL5 book's "[Transferring calendar database to tester](https://www.mql5.com/ja/book/advanced/calendar/calendar_cache_tester)".

### 3.4 Reference code

```cpp
// ---- cache USD event metadata once (importance, name, code) ----
MqlCalendarEvent g_ev[];
int LoadEvents(const string ccy)                 // "USD" for XAUUSD; also "EUR" for EURUSD
{
   int n = CalendarEventByCurrency(ccy, g_ev);   // -1 / 0 -> retry later (ERR_CALENDAR_TIMEOUT)
   return n;
}
int FindEvent(ulong id){ for(int i=ArraySize(g_ev)-1;i>=0;i--) if(g_ev[i].id==id) return i; return -1; }

// ---- upcoming / recent high-impact values ----
struct NewsItem { datetime t; ulong vid, eid; string name; int imp; double act, fc, prev; int impact; };
NewsItem g_news[];

void RefreshNews(const string ccy, int hoursBack, int hoursAhead)
{
   MqlCalendarValue v[];
   datetime now = TimeTradeServer();
   if(!CalendarValueHistory(v, now - hoursBack*3600, now + hoursAhead*3600, NULL, ccy)) return;
   ArrayResize(g_news, 0);
   for(int i=0;i<ArraySize(v);i++)
   {
      int k = FindEvent(v[i].event_id);
      if(k<0 || g_ev[k].importance < CALENDAR_IMPORTANCE_HIGH) continue;
      if(g_ev[k].time_mode != CALENDAR_TIMEMODE_DATETIME) continue;
      NewsItem it; it.t=v[i].time; it.vid=v[i].id; it.eid=v[i].event_id;
      it.name=g_ev[k].name; it.imp=(int)g_ev[k].importance;
      it.act  = v[i].HasActualValue()   ? v[i].GetActualValue()   : EMPTY_VALUE;
      it.fc   = v[i].HasForecastValue() ? v[i].GetForecastValue() : EMPTY_VALUE;
      it.prev = v[i].HasPreviousValue() ? v[i].GetPreviousValue() : EMPTY_VALUE;
      it.impact = (int)v[i].impact_type;
      int n=ArraySize(g_news); ArrayResize(g_news,n+1); g_news[n]=it;
   }
   // CalendarValueHistory returns time-ordered values; sort if you merge currencies
}

// ---- standardized surprise z = (A-F)/sigma over last N releases of the same event ----
double SurpriseZ(ulong eid, double act, double fc, int N=12)
{
   if(act==EMPTY_VALUE || fc==EMPTY_VALUE) return 0.0;
   MqlCalendarValue h[];
   datetime now=TimeTradeServer();
   if(!CalendarValueHistoryByEvent(eid, h, now-5*365*86400, now)) return 0.0;
   double s=0, s2=0; int c=0;
   for(int i=ArraySize(h)-1; i>=0 && c<N; i--)
      if(h[i].HasActualValue() && h[i].HasForecastValue())
      { double d=h[i].GetActualValue()-h[i].GetForecastValue(); s+=d; s2+=d*d; c++; }
   if(c<4) return 0.0;
   double sd = MathSqrt(MathMax(s2/c-(s/c)*(s/c),1e-12));
   return (act-fc)/sd;
}

// ---- change polling (new actuals arrive here first) ----
ulong g_chg=0;
void InitChange(const string ccy){ MqlCalendarValue t[]; CalendarValueLast(g_chg, t, NULL, ccy); }
bool HasNewValues(const string ccy){ MqlCalendarValue t[]; return CalendarValueLast(g_chg, t, NULL, ccy) > 0; }

// ---- vertical lines + countdown ----
void DrawNews(const string pfx)
{
   ChartSetInteger(0, CHART_SHIFT, true);                       // future lines visible
   ObjectsDeleteAll(0, pfx);
   datetime now=TimeTradeServer(); string panel="";
   for(int i=0;i<ArraySize(g_news);i++)
   {
      string nm=pfx+"V"+(string)g_news[i].vid;
      ObjectCreate(0, nm, OBJ_VLINE, 0, g_news[i].t, 0);
      ObjectSetInteger(0, nm, OBJPROP_COLOR, g_news[i].t>now ? clrOrangeRed : clrDimGray);
      ObjectSetInteger(0, nm, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, nm, OBJPROP_BACK, true);
      ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
      ObjectSetString (0, nm, OBJPROP_TOOLTIP, g_news[i].name);
      if(g_news[i].t>now)
      {
         long s=(long)(g_news[i].t-now);
         panel += StringFormat("%s  in %02d:%02d:%02d\n", g_news[i].name,
                               (int)(s/3600), (int)(s%3600/60), (int)(s%60));
      }
   }
   Comment(panel);    // or one OBJ_LABEL per line for a styled panel
}
```

---

## 4. Recommended NEWS module for the suite

**Purpose:** (a) show what is coming, (b) **veto** other modules' signals inside blackout windows, and (c) add one small, decaying **surprise vote**. It must never generate trades on its own.

### 4.1 Inputs
| Input | Default | Evidence |
|---|---|---|
| `InpCcys` | `"USD"` (XAUUSD); `"USD,EUR"` (EURUSD) | No XAU calendar currency, so gold uses USD |
| `InpMinImp` | `CALENDAR_IMPORTANCE_HIGH` (option: MODERATE for speeches) | — |
| `InpLookAheadH` | 48 | — |
| `InpPreMin` | 30 | Pre-release drift starts about 30 min before (Kurov et al.); liquidity thins |
| `InpPostMin` | 15 (data); **90 after the FOMC statement** (covers the 14:30 press conference) | Volatility persists after the jump (ABDV); volume surge (Chaboud) |
| `InpVoteMaxH` | 4 | Gold-NFP link gone at 4 h; strongest at about 15 min |
| `InpVoteHalfLifeMin` | 60 | Continuation via order flow (Evans–Lyons), decaying |
| `InpZmin` | 1.0 | Ignore small or zero surprises (whipsaw) |
| `InpSigmaN` | 12 releases | Standardized surprise as in ABDV |

### 4.2 Lifecycle (exact calls)
1. **OnInit**
   - Call `EventSetTimer(30)`.
   - If `MQLInfoInteger(MQL_TESTER)`, load `news_<ccy>.csv` (FILE_COMMON / `#property tester_file`) and skip steps 2–3.
   - Otherwise call `CalendarEventByCurrency(ccy, g_ev)` per currency to build the importance cache, then `CalendarValueLast(g_chg, tmp, NULL, ccy)` (returns 0 and seeds `g_chg`).
2. **OnTimer**
   - Run `CalendarValueHistory(v, now-6h, now+48h, NULL, ccy)`, filter on `importance >= InpMinImp` and `time_mode == CALENDAR_TIMEMODE_DATETIME`, then rebuild the list. A full rebuild is cheap every 5 min.
   - Each tick of the timer, check `CalendarValueLast(g_chg, tmp, NULL, ccy) > 0`. A positive count means new actuals or revisions, so recompute the surprise immediately.
   - On `ERR_CALENDAR_TIMEOUT`, keep the old cache and retry.
3. **Export (live only)**
   - Once a day, write the last 3 years of `CalendarValueHistory(...)` for the currency to `FILE_COMMON` CSV: `time, event_id, event_code, name, importance, actual, forecast, prev, revised_prev, impact_type`.
   - This makes backtests reproducible.
4. **Display**
   - `OBJ_VLINE` for each event, red if upcoming and grey if past, with the tooltip showing name, forecast and previous.
   - A corner panel (`OBJ_LABEL` or `Comment`) lists the next 5 events with an `hh:mm:ss` countdown.
   - The panel shows the last release as `"NFP  A 254k / F 140k  z=+2.1  USD+ → XAU−"`.
   - Use a 1-second timer when the next event is less than 1 h away (`EventSetMillisecondTimer(1000)`).
5. **States exported to the suite**

   | State | Window |
   |---|---|
   | `NEWS_CLEAR` | No event in the windows below |
   | `NEWS_PRE` | T−PreMin to T |
   | `NEWS_LIVE` | T to T+PostMin |
   | `NEWS_POST` | T+PostMin to T+VoteMaxH, with the vote active |

   `NEWS_PRE` and `NEWS_LIVE` set **`blackout=true`**: other modules' entries are vetoed, and the module warns to tighten or close risk.
6. **Surprise vote** (in `[-1, +1]`, for the chart symbol)
   - `dirCcy = (impact_type==CALENDAR_IMPACT_POSITIVE) ? +1 : (impact_type==CALENDAR_IMPACT_NEGATIVE) ? -1 : sign(z)·polarity(event)`, where polarity is −1 for unemployment and jobless claims.
   - `z = SurpriseZ(event_id, act, fc, InpSigmaN)` via `CalendarValueHistoryByEvent`.
   - For NFP, optionally add the revision term `(GetRevisedValue() − GetPreviousValue())`.
   - Symbol mapping:
     - **XAUUSD:** `vote = −dirUSD`
     - **EURUSD:** `−dirUSD` (USD events) or `+dirEUR` (EUR events)
     - **USDJPY:** `+dirUSD`
   - Weight: `w = clamp(|z|/2, 0, 1) · exp(−ln2 · minutesSince / InpVoteHalfLifeMin)`. Set `w = 0` if `|z| < InpZmin` or more than 4 h have passed.
   - Optionally multiply by 1.25 when the surprise is USD-negative (ABDV bad-news asymmetry).
   - FOMC and speeches have no numeric forecast, so they get **no vote**: blackout only.
7. **Optional self-calibration (live only):** for each `event_id`, take the past release times from `CalendarValueHistoryByEvent`. Measure the symbol's 15-min and 60-min move with `CopyRates` around each one, regress it on z, and show the hit-rate and average $ or pips next to the countdown.

### 4.3 Key evidence-based rules
1. Trade the **surprise, not the release**. Zero-surprise prints still create volume and whipsaw (Chaboud). Require |z| ≥ 1 (ABDV standardized surprise).
2. **No entries from T−30 min to T+15 min** (T+90 for FOMC). Pre-release drift and informed flow start about 30 min out (Kurov et al.), and retail spreads and slippage peak at T.
3. The post-release direction is a **short-lived continuation vote** (Evans–Lyons order flow). It is strongest at 15–60 min and gone by about 4 h for gold (FXStreet NFP study).
4. **Bad USD news moves more than good** (ABDV): weight USD-negative surprises a bit more, which is gold-bullish.
5. **FOMC days lean USD-weak** (Mueller et al.). The pre-FOMC equity drift has faded since its sample, so use FOMC as a blackout and volatility regime flag, not a directional bet.
6. Expect a gold release hour of about 3× normal range (CPI and NFP medians of about $62–67 recently). **Scale stops and size by this before the release, or stand aside.**

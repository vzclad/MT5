# API Setup Guide

This guide explains how to connect live data to the indicators: where each API comes from, what to enable in MT5, and what to attach to which chart.

> **Short answer:** you do **not** need a server, a VPS or a paid API.
> The indicators already work without any API (estimated mode).
> The APIs only add *real* positioning data on top.

---

## 0. Which file goes where

| File | MT5 folder | Attach to |
|---|---|---|
| `Indicators/SMC_ICT_Structure_Pro.mq5` | `MQL5/Indicators/` | Your trading chart |
| `Indicators/OrderFlow_Liquidity_Map.mq5` | `MQL5/Indicators/` | Your trading chart |
| `Indicators/SmartMoney_Whale_Detector.mq5` | `MQL5/Indicators/` | Your trading chart |
| `Experts/OANDA_OrderBook_Feeder.mq5` | `MQL5/Experts/` | **Any one** chart (e.g. a separate EURUSD H1 chart) |
| `Experts/SmartMoney_Data_Feeder.mq5` | `MQL5/Experts/` | **Any one other** chart (only one EA can run per chart) |

**Steps for every file:**
1. In MT5, open **File → Open Data Folder**.
2. Copy the file into the folder shown in the table above.
3. Open the file in **MetaEditor** and press **F7** (compile). You should see `0 errors`.
4. Back in MT5, right-click **Navigator → Refresh**.
5. Drag the file onto the chart.
6. **EAs only:** turn on the **Algo Trading** button in the toolbar (it must be green).

The EAs only download data. **They never open or close trades.**

---

## 1. Enable WebRequest (one time)

MT5 blocks internet access for programs until you allow each website.

1. Open **Tools → Options → Expert Advisors**.
2. Tick **"Allow WebRequest for listed URL"**.
3. Add these URLs (one per line). Add only the ones you will use.

| URL | Used by | For |
|---|---|---|
| `https://api-fxpractice.oanda.com` | OANDA_OrderBook_Feeder | OANDA order book / position book (demo token) |
| `https://api-fxtrade.oanda.com` | OANDA_OrderBook_Feeder | Same, with a **live** OANDA token |
| `https://publicreporting.cftc.gov` | SmartMoney_Data_Feeder | COT report (free, no account) |
| `https://www.myfxbook.com` | SmartMoney_Data_Feeder | Retail sentiment (free account) |

4. Press **OK**.

---

## 2. OANDA order book and position book (free)

**What you get:** the real % of OANDA clients' **pending buy/sell orders** and **open positions** at every price. This data feeds two places:
- the `OrderFlow_Liquidity_Map` (OANDA column);
- the `SmartMoney_Whale_Detector` (positions and trapped traders).

### Get the token

1. Go to **oanda.com** and open a **free practice (demo) account**. You do not need to deposit money.
2. Log in and open **My Account → Manage API Access** (sometimes under *Tools → API*).
3. Click **Generate** and copy the long token.
   - Treat the token like a password.
   - Never post it, screenshot it, or share a `.set` file that contains it.

Notes:
- OANDA's API is not offered in every country or division. If you can't generate a token, use the other sources below.
- If your MT5 broker *is* OANDA, OANDA's own premium MT5 "Order Book" indicator gives the same data.

### Attach

1. Open any chart.
2. Drag **OANDA_OrderBook_Feeder** onto it.
3. In the **Inputs** tab:
   - `OANDA personal access token` = paste your token.
   - `Practice (demo) token` = `true` for a demo token, `false` for a live token.
   - `OANDA instruments` = `XAU_USD,EUR_USD,GBP_USD,USD_JPY` (edit as needed).
   - `Poll interval` = `120` seconds.
4. Press **OK**. The **Experts** tab at the bottom should show:
   `OANDA Feeder: XAU_USD orderBook 85 buckets @ 2650.12`

### Check

- In MT5 Data Folder, go up one level to **Common/Files/OFLM/**. You should see `XAU_USD_orderbook.csv` and `XAU_USD_positionbook.csv`.
- On the `OrderFlow_Liquidity_Map` panel, `Data` shows **OANDA BOOK + estimate**. The `OANDA BOOK` button shows the green/red OANDA bars.
- OANDA updates its snapshot every **5–20 minutes**. It is not tick-by-tick.

---

## 3. COT report: CFTC (free, no account, no key)

**What you get:** the weekly positions of large speculators (non-commercial: hedge funds, CTAs) in gold, silver and currency futures. The Whale Detector turns this into a **COT Index (0–100)**. Above 80 means crowded long; below 20 means crowded short.

### Attach

1. Drag **SmartMoney_Data_Feeder** onto a chart other than the OANDA one.
2. In the Inputs:
   - `Download COT` = `true`.
   - `CFTC codes` = leave the default.

     | Code | Market |
     |---|---|
     | 088691 | Gold |
     | 084691 | Silver |
     | 099741 | EUR |
     | 096742 | GBP |
     | 097741 | JPY |
     | 232741 | AUD |
     | 090741 | CAD |
     | 092741 | CHF |
     | 112741 | NZD |

3. The Experts tab should show: `SmartMoney Feeder: COT 088691 156 weeks saved.`

### Notes

- COT is published by the CFTC every **Friday**, with positions as of **Tuesday**, so it is about 3 days old. Use it for the weekly/swing bias, not for scalping entries.
- **USDJPY, USDCAD and USDCHF** are handled automatically as *inverse*. Large specs long JPY futures is bearish for USDJPY.
- If a code returns "no rows", check it on the CFTC site: publicreporting.cftc.gov → Commitments of Traders → Legacy Futures Only. Then change the code in the Inputs.

---

## 4. Myfxbook retail sentiment (free account)

**What you get:** the % of retail traders who are long or short on each pair, and their **average entry price**. The Whale Detector:
- draws the retail average prices as lines (**RETAIL AVG** button);
- uses the data as a **contrarian** signal. When 60%+ of retail traders are long, big players are often on the other side.

### Set up

1. Create a free account at **myfxbook.com**. You need an e-mail and password. You don't need to connect a trading account.
2. In **SmartMoney_Data_Feeder** Inputs:
   - `Download Myfxbook sentiment` = `true`.
   - `Myfxbook login e-mail` and `Myfxbook password` = your Myfxbook login.
   - `Refresh every N minutes` = `20` or more. The free limit is **100 calls per day**; 20 minutes uses about 72.
3. The Experts tab should show: `SmartMoney Feeder: Myfxbook sentiment saved for 60 symbols.`

### Security

- Your Myfxbook password is stored only in this EA's inputs on your PC. **Never share the `.set` file.**
- Myfxbook sessions are tied to your IP. If your internet IP changes, the EA logs in again automatically.

---

## 5. Broker Depth of Market (no setup)

The `OrderFlow_Liquidity_Map` tries to use your broker's DOM automatically.
- Most gold/forex CFD brokers **don't** provide it, and the panel then shows "not provided by broker". This is normal.
- Real DOM for gold needs a futures broker (COMEX GC through an MT5 futures broker) plus a paid CME data subscription.

---

## 6. When you go live (checklist)

1. ☐ Use a **demo account first** for at least 2–4 weeks.
   - Compare the dashboard **success / failed** statistics with what really happens.
2. ☐ Compile every file with **0 errors**. Send any errors or warnings to Claude to fix.
3. ☐ Whitelist the URLs (section 1).
4. ☐ OANDA token (section 2). Use a **practice** token even if you trade live elsewhere; the data is the same.
5. ☐ SmartMoney_Data_Feeder running, with COT on and Myfxbook optional.
6. ☐ Keep MT5 running.
   - The EAs only download while the terminal is open.
   - For data 24/7, run MT5 on a Windows **VPS** (optional; about $5–15/month from any MT5 VPS provider or MetaQuotes' built-in VPS).
7. ☐ Indicator inputs to review:
   - **SMC_ICT_Structure_Pro:** `Broker time zone mode` (most brokers are `NY+7`), and `SMT symbol` (e.g. `XAGUSD` for gold).
   - **SmartMoney_Whale_Detector:** `COT code` is auto; set it manually only if your gold symbol has an unusual name.
   - **OrderFlow_Liquidity_Map:** `OANDA instrument` is auto (`XAU_USD`); set it if your symbol is unusual (e.g. `GOLD.m`).
8. ☐ Button and panel positions: if panels overlap on a small screen, change `Buttons X / Y` in each indicator's Inputs.

### FX option expiries (manual, optional)
Every morning, check the "FX option expiries for today 10am New York cut" post on investingLive or Newsquawk. Copy the big strikes for your pair into OrderFlow → Inputs → `FX option expiries`, for example:
`1.0900:1.2B,1.0950:800M`. Then turn on the **OPTION LVLS** button. These levels act as price magnets until 10:00 New York time.

### Default panel positions

All three indicators now place their panel on the **right side** of the chart (input `Panel on the right side` = true). Their buttons stay at the top-left. This layout is designed for **one indicator per chart**.

---

## 7. Troubleshooting

| Message / problem | Fix |
|---|---|
| `WebRequest error 4014` or `4060` | URL not added in Tools → Options → Expert Advisors (section 1) |
| `HTTP 401` (OANDA) | Wrong or expired token, or demo/live mismatch (`Practice` input) |
| `HTTP 403` / `404` (OANDA) | Instrument has no order book, or your OANDA division has no API access |
| COT "no rows" | Wrong CFTC code (section 3) |
| Myfxbook login error | Wrong e-mail or password, or too many calls (wait 24 h) |
| Panel says "run ... Feeder EA" | EA not running, Algo Trading off, or file not written yet (wait 1–2 min) |
| Indicator shows nothing | Chart has too little history: scroll back or press Home to load more bars |
| Objects overlap | Turn modules off with the buttons, or change the button X / Y inputs |

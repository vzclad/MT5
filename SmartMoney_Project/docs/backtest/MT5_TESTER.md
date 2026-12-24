# MT5 Strategy Tester results (25 Dec 2026)

EA `Experts/SmartMoney_Signal_Tester.mq5`, Exness demo server, gold H1, deposit 100 000 USD, risk 0.5 % per trade, stop 4 ATR.
Real broker spread from the candles; this account shows no swap and no commission. Symbol `XAUUSD_SMTEST` (M30 candles, normal hours).

| Period | Exits | Win | PF | Net | Max equity DD |
|---|---|---|---|---|---|
| 2020-2022 (back) | 116 | 44 % | 1.36 | +7.3 % | 6.0 % |
| 2023-2026 (forward) | 167 | 45 % | 1.81 | +23.0 % | 4.2 % |
| 2023-2026, half at Target 1 | 273 (167 trades) | 66 % | 1.65 | +16.6 % | 3.2 % |

Per year, full trail (by exit date):

| Year | Trades | Win | PF | Net USD |
|---|---|---|---|---|
| 2020 | 41 | 51 % | 2.43 | +8 463 |
| 2021 | 29 | 34 % | 1.01 | +75 |
| 2022 | 46 | 43 % | 0.85 | -1 203 |
| 2023 | 38 | 26 % | 0.94 | -482 |
| 2024 | 47 | 43 % | 1.55 | +4 326 |
| 2025 | 49 | 61 % | 2.92 | +13 050 |
| 2026 | 33 | 45 % | 2.09 | +6 112 |

From 1 Feb 2026: 28 trades, win 36 %, PF 1.55, +3 070 USD. One trade (closed 20 Nov 2026) made 3 023 of that.

## Notes
- "Forward" here is the 2023-2026 period that was held out when the rule was chosen. It has now been used once.
  A real forward test is only what happens from here on, on a demo account.
- The first run on plain `XAUUSD` was wrong (139 trades, PF 2.12, +27.3 %): the tester applies the current week's trading hours to all
  past weeks, and the Christmas week has no Friday. There was not one Friday trade in 4 years and Friday stops filled on Sunday.
  Do not use that result. `Scripts/SmartMoney_Make_Test_Symbol.mq5` makes a copy of the symbol with normal hours.
- History quality shows 15 % because the test symbol holds M30 candles instead of M1. The order of prices inside
  one M30 candle is therefore assumed, not real. The stop is 4 ATR of H1 away, so the effect should be small.
- Most of the profit came in 2024-2026, when gold trended strongly.

# New session prompt (copy everything inside the box)

```
Repo: vzclad/MT5, branch: claude/proven-system. Saara kaam folder SmartMoney_Project/ mein hai. Isi branch par kaam jaari rakho (pehle git fetch + checkout claude/proven-system), main par push mat karo.

PROJECT: MT5 ka advanced SmartMoney system (MQL5). Mujh se Roman Urdu mein baat karo.

STRUCTURE (SmartMoney_Project/):
- Indicators/SmartMoney_Suite.mq5 = ASAL indicator (~10k lines). GENERATED hai: is ko seedha edit na karo.
  Engine files edit karo phir chalao: python3 tools/build_suite.py
  Engines: SMC_ICT_Structure_Pro (SMC/ICT/AMD/PATTERNS), OrderFlow_Liquidity_Map (ORDER FLOW/PENDING),
  SmartMoney_Whale_Detector (WHALE/SENTIMENT), Institutional_Levels (BANKS), News_Calendar (NEWS),
  Risk_Manager (RISK), Proven_Edges (PROVEN). Hub: tools/suite_hub.mqh, header: tools/suite_header.mqh,
  AI-2: tools/suite_ai2.mqh. Build prefixes SMC_/OF_/WH_/BK_/NW_/RK_/PV_, '#ifndef SMSUITE' blocks strip hote hain.
- Experts/: OANDA_OrderBook_Feeder, SmartMoney_Data_Feeder (sirf data, WebRequest -> Common\Files\OFLM CSV, trade nahi karte).
- docs/: SUITE_GUIDE.md, API_SETUP_GUIDE.md, research_world/ (8 reports + FINAL_proven_methods.md),
  guides/ (har file ki Roman Urdu PDF), SmartMoney_Suite_Guide_RomanUrdu.pdf.

MAIN SIGNAL (naya, backtested): Indicators/SmartMoney_Signal.mq5, suite mein prefix SG_. Rule: D1 trend + H1 close 55-bar
breakout, stop/trail 4 ATR. Core sirf tools/signal_core.mqh mein edit karo (build_suite.py isay indicator, suite aur
Experts/SmartMoney_Signal_Tester.mq5 mein daalta hai). Baqi 12 methods + AI sirf maloomat hain, signal ka hissa nahi.
UI: SIGNAL button = saaf chart (arrows, entry, SL, target); method button = us ki drawings.

BACKTEST: tools/backtest/ (fetch.py HistData se data, smoke.py, search.py, robust.py, holdout.py, parity.py; DATA_DIR env).
Gold H1: 2010-18 PF 1.25, 2019-22 PF 1.41, forward 2023-26 PF 1.71 (win 45%, +0.24R, 162 trades). Forex/silver par edge nahi.
Purana OVERALL signal PF 0.85 tha. 2023-26 holdout istemal ho chuka: naye rule ka asli test sirf aage ka data hai.

STATUS: Push ho chuka. MetaEditor mein ABHI COMPILE NAHI HUA; MT5 Strategy Tester / demo test bhi baqi.

RULES: OANDA token / Myfxbook password kabhi file/commit mein nahi. Har change ke baad build_suite.py chala kar
suite regenerate karo aur commit + push karo. Koi munafe ki guarantee ka daawa nahi.

AGLA KAAM: Main compile errors / screenshots bhejunga, unhe theek karo. Uske baad: [yahan apna naya kaam likhein]
```

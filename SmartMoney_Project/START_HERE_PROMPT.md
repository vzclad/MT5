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

SYSTEM: 12 methods + AI LEARN (logistic, walk-forward 70/30) + AI-2 (k-NN Lorentzian, triple barrier, purged CV).
Overall score evidence-weighted: weights SMC .5, ICT .5, AMD 0, PATTERNS 0, OF .5, PENDING 0, WHALE .25,
SENTIMENT .5, BANKS 1.0, NEWS .75, RISK 0, PROVEN 2.0. Vetoes: news blackout, risk STOP, spread > 20% of stop.
Grades A+/A/B/C. UI: top row OVERALL signal, 2nd row method buttons, click -> function buttons + dashboard
right side (canvas rendering, buttons upar same width).

STATUS: Code complete aur push ho chuka. Naya version ABHI COMPILE NAHI HUA (yahan MetaEditor nahi);
purane versions 0 errors the. Koi backtest/live result nahi.

RULES: OANDA token / Myfxbook password kabhi file/commit mein nahi. Har change ke baad build_suite.py chala kar
suite regenerate karo aur commit + push karo. Koi munafe ki guarantee ka daawa nahi.

AGLA KAAM: Main compile errors / screenshots bhejunga, unhe theek karo. Uske baad: [yahan apna naya kaam likhein]
```

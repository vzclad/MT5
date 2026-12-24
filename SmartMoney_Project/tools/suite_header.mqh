//+------------------------------------------------------------------+
//|                                            SmartMoney_Suite.mq5  |
//|   ONE indicator - all methods - one overall signal.              |
//|                                                                  |
//|   GENERATED FILE: edit the engines and run tools/build_suite.py  |
//|                                                                  |
//|   Top row   : OVERALL signal (STRONG BUY ... STRONG SELL) with   |
//|               the number of confirming methods, + VIEW SOLO/ALL  |
//|   2nd row   : method buttons, each showing its own vote:         |
//|               SMC | ICT | AMD | PATTERNS | ORDER FLOW | PENDING  |
//|               | WHALE | SENTIMENT | BANKS | AI LEARN             |
//|   Click a method -> its function buttons + its dashboard appear  |
//|   on the right. SOLO view draws only the selected method.        |
//+------------------------------------------------------------------+
#property copyright   "vzclad"
#property version     "2.00"
#property description "MAIN SIGNAL: back-tested H1 rule for gold with BUY/SELL arrows, entry, stop, target"
#property description "SmartMoney Suite: SMC, ICT, AMD, Patterns, Order Flow, Pending/Hidden Orders, Whale, Sentiment, Banks, AI learning + overall confluence signal"
#property indicator_chart_window
#property indicator_buffers 20
#property indicator_plots   20

// SMC engine (0-2)
#property indicator_label1  "ICT Model Buy"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrLime
#property indicator_width1  3
#property indicator_label2  "ICT Model Sell"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  3
#property indicator_label3  "Swing Trend"
#property indicator_type3   DRAW_NONE
// Order-flow engine (3-6)
#property indicator_label4  "Nearest buyer wall"
#property indicator_type4   DRAW_NONE
#property indicator_label5  "Nearest seller wall"
#property indicator_type5   DRAW_NONE
#property indicator_label6  "Imbalance"
#property indicator_type6   DRAW_NONE
#property indicator_label7  "Cumulative delta (est.)"
#property indicator_type7   DRAW_NONE
// Whale engine (7-17)
#property indicator_label8  "Bullish smart-money signal"
#property indicator_type8   DRAW_ARROW
#property indicator_color8  clrLime
#property indicator_width8  2
#property indicator_label9  "Bearish smart-money signal"
#property indicator_type9   DRAW_ARROW
#property indicator_color9  clrRed
#property indicator_width9  2
#property indicator_label10 "Session VWAP"
#property indicator_type10  DRAW_LINE
#property indicator_color10 clrGold
#property indicator_width10 2
#property indicator_label11 "VWAP +1SD"
#property indicator_type11  DRAW_LINE
#property indicator_color11 clrDarkGoldenrod
#property indicator_style11 STYLE_DOT
#property indicator_label12 "VWAP -1SD"
#property indicator_type12  DRAW_LINE
#property indicator_color12 clrDarkGoldenrod
#property indicator_style12 STYLE_DOT
#property indicator_label13 "VWAP +2SD"
#property indicator_type13  DRAW_LINE
#property indicator_color13 clrSienna
#property indicator_style13 STYLE_DOT
#property indicator_label14 "VWAP -2SD"
#property indicator_type14  DRAW_LINE
#property indicator_color14 clrSienna
#property indicator_style14 STYLE_DOT
#property indicator_label15 "AVWAP from swing low"
#property indicator_type15  DRAW_LINE
#property indicator_color15 C'38,166,154'
#property indicator_style15 STYLE_DASH
#property indicator_label16 "AVWAP from swing high"
#property indicator_type16  DRAW_LINE
#property indicator_color16 C'239,83,80'
#property indicator_style16 STYLE_DASH
#property indicator_label17 "AVWAP manual"
#property indicator_type17  DRAW_LINE
#property indicator_color17 clrAqua
#property indicator_width17 2
#property indicator_label18 "CVD (estimated)"
#property indicator_type18  DRAW_NONE
// Hub (18)
#property indicator_label19 "MAIN signal (+2 new buy, +1 buy running, -1 / -2 sell)"
#property indicator_type19  DRAW_NONE
// Banks engine (19)
#property indicator_label20 "BANKS vote"
#property indicator_type20  DRAW_NONE

#include <Canvas\Canvas.mqh>

#define SMSUITE
#define SMC_BUF0 0
#define OF_BUF0  3
#define WH_BUF0  7
#define HUB_BUF  18
#define BK_BUF0  19

input group "=== SUITE (overall signal) ==="
input bool   InpHubSolo     = true;   // SOLO view: draw only the selected method
input int    InpHubX        = 10;     // Signal bar X
input int    InpHubY        = 18;     // Signal bar Y
input int    InpHubStrong   = 5;      // Methods that must agree for STRONG BUY / SELL
input bool   InpHubAlerts   = true;   // Alert when the overall signal changes
input bool   InpHubWeighted = true;   // Evidence-weighted overall score (false = simple vote count)
input double InpHubMaxCost  = 0.20;   // Cost veto: spread above this share of the stop (AI outcome x ATR) forces WAIT

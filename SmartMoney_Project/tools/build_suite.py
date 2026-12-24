#!/usr/bin/env python3
"""
Build Indicators/SmartMoney_Suite.mq5 from the three standalone engines.

Each engine keeps working as its own indicator. For the suite, every global
identifier of an engine (functions, globals, macros, inputs, structs, enums)
gets a prefix (SMC_, OF_, WH_) so the three engines can live in one file.
String literals and comments are left untouched. Identifiers starting with
Hub_ belong to the suite hub and are never renamed.

Usage:  python3 tools/build_suite.py
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODULES = [
    ("SMC", "Indicators/SMC_ICT_Structure_Pro.mq5", 0),
    ("OF",  "Indicators/OrderFlow_Liquidity_Map.mq5", 3),
    ("WH",  "Indicators/SmartMoney_Whale_Detector.mq5", 7),
    ("BK",  "Indicators/Institutional_Levels.mq5", 19),
]
# optional engines: included automatically when their file exists (buffers 20, 21, ...)
OPTIONAL = [
    ("NW", "Indicators/News_Calendar.mq5", "NEWS vote"),
    ("RK", "Indicators/Risk_Manager.mq5", "RISK"),
    ("PV", "Indicators/Proven_Edges.mq5", "PROVEN vote"),
    ("SG", "Indicators/SmartMoney_Signal.mq5", "MAIN SIGNAL"),
]
AI2 = "tools/suite_ai2.mqh"
HUB = "tools/suite_hub.mqh"
OUT = "Indicators/SmartMoney_Suite.mq5"

VAR_PATTERN = re.compile(r"^(g_\w+|st_\w+|SYM_\w+|Buf[A-Z]\w*|[A-Z]\w*Buf)$")
# MQL5 built-ins an engine must never (re)define: renaming them would break every call
BUILTINS = {"OnStart", "OnTick", "OnTrade", "Print", "Alert", "Comment", "ArraySize", "ArrayResize",
            "ArrayCopy", "ArrayInitialize", "MathMax", "MathMin", "MathAbs", "MathRound", "ObjectCreate",
            "ObjectDelete", "ObjectFind", "ObjectSetInteger", "ObjectSetDouble", "ObjectSetString",
            "ChartRedraw", "SetIndexBuffer", "PlotIndexSetInteger", "PlotIndexSetDouble", "StringFormat",
            "TimeCurrent", "iTime", "iOpen", "iHigh", "iLow", "iClose", "iBarShift", "CopyRates",
            "CopyTicks", "EMPTY_VALUE", "Symbol", "Period", "Point", "Digits", "Bars"}
TYPE_WORDS = r"(?:void|int|uint|bool|double|string|color|datetime|long|ulong|uchar|short|ENUM_\w+|S[A-Z]\w*)"
FUNC_DEF = re.compile(r"^" + TYPE_WORDS + r"\s+&?\s*([A-Za-z_]\w*)\s*\(")


def split_code(src):
    """Yield (is_code, text) segments; strings, chars and comments are not code."""
    i, n, start = 0, len(src), 0
    while i < n:
        c = src[i]
        two = src[i:i + 2]
        if two == "//":
            j = src.find("\n", i)
            j = n if j < 0 else j
        elif two == "/*":
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
        elif c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            j += 1
        else:
            i += 1
            continue
        if i > start:
            yield True, src[start:i]
        yield False, src[i:j]
        i = start = j
    if start < n:
        yield True, src[start:]


def collect_names(src):
    names = set()
    code = "".join(t for is_code, t in split_code(src) if is_code)
    names.update(re.findall(r"^\s*#define\s+(\w+)", src, re.M))
    names.update(re.findall(r"\bs?input\s+(?!group\b)\w+\s+(\w+)\s*=", code))
    names.update(re.findall(r"\bstruct\s+(\w+)", code))
    for m in re.finditer(r"\benum\s+(\w+)\s*\{(.*?)\}", src, re.S):
        names.add(m.group(1))
        body = re.sub(r"//[^\n]*", "", m.group(2))
        names.update(re.findall(r"^\s*([A-Za-z_]\w*)\s*(?:=|,|$)", body, re.M))
    for line in code.split("\n"):
        m = FUNC_DEF.match(line)
        if m:
            names.add(m.group(1))
    for tok in set(re.findall(r"\b[A-Za-z_]\w*\b", code)):
        if VAR_PATTERN.match(tok):
            names.add(tok)
    return {x for x in names if not x.startswith("Hub_") and x != "SMSUITE"}


def struct_members(src):
    """Member names declared inside the engine's struct bodies."""
    code = "".join(t for is_code, t in split_code(src) if is_code)
    members = set()
    for m in re.finditer(r"\bstruct\s+\w+\s*\{(.*?)\}\s*;", code, re.S):
        body = re.sub(r"\[[^\]]*\]", "", m.group(1))
        members.update(re.findall(r"([A-Za-z_]\w*)\s*(?=[;,])", body))
    return members


def rename(src, prefix, names):
    out = []
    # never rename a member access (x.name): members of structs, MqlTick, CCanvas ... keep their names
    word = re.compile(r"(?<![\w.])[A-Za-z_]\w*\b")
    for is_code, text in split_code(src):
        if is_code:
            text = word.sub(lambda m: prefix + "_" + m.group(0) if m.group(0) in names else m.group(0), text)
        out.append(text)
    return "".join(out)


def strip_standalone(src, path):
    """Drop every '#ifndef SMSUITE ... #endif' block (nesting-aware); refuse '#else' in it."""
    out, depth, blocks = [], 0, 0
    for line in src.split("\n"):
        s = line.strip()
        if depth == 0:
            if re.match(r"#ifndef\s+SMSUITE\b", s):
                depth, blocks = 1, blocks + 1
                continue
            if re.match(r"#(ifdef\s+SMSUITE|if\b.*\bSMSUITE\b)", s):
                sys.exit("ERROR %s: only '#ifndef SMSUITE' blocks are supported: %s" % (path, s))
            out.append(line)
            continue
        if re.match(r"#if(n?def)?\b", s):
            depth += 1
        elif re.match(r"#(else|elif)\b", s) and depth == 1:
            sys.exit("ERROR %s: '#else' inside '#ifndef SMSUITE' is not supported" % path)
        elif re.match(r"#endif\b", s):
            depth -= 1
    if depth:
        sys.exit("ERROR %s: unterminated '#ifndef SMSUITE' block" % path)
    return "\n".join(out), blocks


def module_body(prefix, path):
    src = open(os.path.join(ROOT, path), encoding="utf-8").read().replace("\r\n", "\n")
    lines = []
    for line in src.split("\n"):
        s = line.strip()
        if s.startswith("#property") or s.startswith("#include"):
            continue
        line = line.replace('input group "', 'input group "[' + prefix + '] ')
        lines.append(line)
    src = "\n".join(lines)
    names = collect_names(src)          # collect first: BUF0 is defined only in the standalone block
    # standalone-only blocks (stubs, buffer base) are dropped: the suite provides them
    src, blocks = strip_standalone(src, path)
    if blocks == 0:
        sys.exit("ERROR %s: no '#ifndef SMSUITE' block (standalone BUF0 / Hub_ stubs)" % path)
    bad = sorted(names & BUILTINS)
    if bad:
        sys.exit("ERROR %s: engine defines MQL5 built-in name(s) %s" % (path, bad))
    clash = sorted(names & struct_members(src))
    if clash:
        sys.exit("ERROR %s: struct member(s) %s share a name with a global; rename one of them" % (path, clash))
    return rename(src, prefix, names), names


def inject_core():
    """Copy tools/signal_core.mqh between the markers of the signal indicator and the tester EA."""
    core = open(os.path.join(ROOT, "tools/signal_core.mqh"), encoding="utf-8").read().rstrip()
    block = "//@SIGNAL_CORE BEGIN (edit tools/signal_core.mqh)\n" + core + "\n//@SIGNAL_CORE END"
    for path in ("Indicators/SmartMoney_Signal.mq5", "Experts/SmartMoney_Signal_Tester.mq5"):
        full = os.path.join(ROOT, path)
        src = open(full, encoding="utf-8").read()
        new, n = re.subn(r"//@SIGNAL_CORE BEGIN.*?//@SIGNAL_CORE END|//@SIGNAL_CORE$", lambda m: block, src, flags=re.S | re.M)
        if n != 1:
            sys.exit("ERROR %s: signal core marker missing" % path)
        open(full, "w", encoding="utf-8").write(new)


def main():
    inject_core()
    header = open(os.path.join(ROOT, "tools/suite_header.mqh"), encoding="utf-8").read()
    hub = open(os.path.join(ROOT, HUB), encoding="utf-8").read()
    mods = list(MODULES)
    nbuf, defs_extra, plots = 20, [], []
    skip = set(x.strip() for x in os.environ.get("SUITE_EXCLUDE", "").split(",") if x.strip())
    for p, path, label in OPTIONAL:
        full = os.path.join(ROOT, path)
        if not os.path.exists(full) or p in skip:
            continue
        src = open(full, encoding="utf-8").read()
        mods.append((p, path, nbuf))
        defs_extra.append("#define HAS_%s\n#define %s_BUF0 %d" % (p, p, nbuf))
        if p == "NW" and "g_blackout" in src:
            defs_extra.append("#define HAS_NW_BLACKOUT")
        if p == "RK" and "g_riskStatus" in src:
            defs_extra.append("#define HAS_RK_STATUS")
        plots.append('#property indicator_label%d "%s"\n#property indicator_type%d DRAW_NONE' % (nbuf + 1, label, nbuf + 1))
        nbuf += 1
    ai2 = ""
    if os.path.exists(os.path.join(ROOT, AI2)):
        ai2 = open(os.path.join(ROOT, AI2), encoding="utf-8").read()
        defs_extra.append("#define HAS_AI2")
    header = header.replace("#property indicator_buffers 20", "#property indicator_buffers %d" % nbuf)
    header = header.replace("#property indicator_plots   20", "#property indicator_plots   %d" % nbuf)
    header = header.replace("#include <Canvas\\Canvas.mqh>", "\n".join(plots) + "\n\n#include <Canvas\\Canvas.mqh>")
    header = header.replace("#define BK_BUF0  19", "#define BK_BUF0  19\n" + "\n".join(defs_extra))
    parts = [header]
    all_names = {}
    for prefix, path, base in mods:
        body, names = module_body(prefix, path)
        all_names[prefix] = names
        parts.append("\n//" + "=" * 66 + "\n// ENGINE " + prefix + "  (generated from " + path + ")\n//" + "=" * 66 + "\n")
        parts.append(body)
    parts.append("\n" + hub)
    if ai2:
        parts.append("\n" + ai2)
    out = "\n".join(parts)

    # sanity checks: no duplicate top-level functions or macros
    defs = re.findall(r"^\s*#define\s+(\w+)", out, re.M)
    funcs = []
    for is_code, text in split_code(out):
        if is_code:
            for line in text.split("\n"):
                m = FUNC_DEF.match(line)
                if m:
                    funcs.append(m.group(1))
    dup_d = sorted({d for d in defs if defs.count(d) > 1})
    dup_f = sorted({f for f in funcs if funcs.count(f) > 1})
    # macros legitimately repeated inside #ifndef blocks of the engines are allowed
    # global variables declared at column 0 (initializers {...} removed first)
    gvars = []
    gdecl = re.compile(r"^(?:static\s+|const\s+)*" + TYPE_WORDS + r"\s+(?![A-Za-z_]\w*\s*\()(.*);")
    code_only = "".join(t if is_code else ('""' if t[:1] in "\"'" else " ") for is_code, t in split_code(out))
    for line in code_only.split("\n"):
        m = gdecl.match(line)
        if m:
            decl = re.sub(r"\{[^{}]*\}", "{}", m.group(1))
            decl = re.sub(r"\[[^\]]*\]", "", decl)
            gvars += re.findall(r"(?:^|,)\s*([A-Za-z_]\w*)\s*(?==|,|$)", decl.strip())
    dup_v = sorted({v for v in gvars if gvars.count(v) > 1})
    if dup_d or dup_f or dup_v:
        print("DUPLICATES  macros:", dup_d, " functions:", dup_f, " globals:", dup_v)
        sys.exit(1)
    # every engine identifier the hub uses must exist after renaming
    known = set(re.findall(r"^\s*#define\s+(\w+)", header, re.M))
    for p, n in all_names.items():
        known.update(p + "_" + x for x in n)
    hub_code = "".join(t for is_code, t in split_code(hub) if is_code)
    missing = sorted({t for t in re.findall(r"(?<![\w.])((?:SMC|OF|WH|BK|SG)_\w+)", hub_code)} - known)
    if missing:
        print("HUB references unknown engine identifiers:", missing)
        sys.exit(1)
    open(os.path.join(ROOT, OUT), "w", encoding="utf-8").write(out)
    print("written", OUT, len(out.split("\n")), "lines;",
          ", ".join(p + ":" + str(len(n)) for p, n in all_names.items()), "identifiers renamed")


if __name__ == "__main__":
    main()

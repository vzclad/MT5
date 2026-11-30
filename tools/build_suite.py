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
HUB = "tools/suite_hub.mqh"
OUT = "Indicators/SmartMoney_Suite.mq5"

VAR_PATTERN = re.compile(r"^(g_\w+|st_\w+|SYM_\w+|Buf[A-Z]\w*|BuyBuf|SellBuf|TrendBuf)$")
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
    names.update(re.findall(r"\binput\s+(?!group\b)\w+\s+(\w+)\s*=", code))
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


def rename(src, prefix, names):
    out = []
    word = re.compile(r"\b[A-Za-z_]\w*\b")
    for is_code, text in split_code(src):
        if is_code:
            text = word.sub(lambda m: prefix + "_" + m.group(0) if m.group(0) in names else m.group(0), text)
        out.append(text)
    return "".join(out)


def module_body(prefix, path):
    src = open(os.path.join(ROOT, path), encoding="utf-8").read()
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
    src = re.sub(r"#ifndef SMSUITE\n.*?#endif\n", "", src, flags=re.S)
    return rename(src, prefix, names), names


def main():
    header = open(os.path.join(ROOT, "tools/suite_header.mqh"), encoding="utf-8").read()
    hub = open(os.path.join(ROOT, HUB), encoding="utf-8").read()
    parts = [header]
    all_names = {}
    for prefix, path, base in MODULES:
        body, names = module_body(prefix, path)
        all_names[prefix] = names
        parts.append("\n//" + "=" * 66 + "\n// ENGINE " + prefix + "  (generated from " + path + ")\n//" + "=" * 66 + "\n")
        parts.append(body)
    parts.append("\n" + hub)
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
    if dup_d or dup_f:
        print("DUPLICATES  macros:", dup_d, " functions:", dup_f)
        sys.exit(1)
    open(os.path.join(ROOT, OUT), "w", encoding="utf-8").write(out)
    print("written", OUT, len(out.split("\n")), "lines;",
          ", ".join(p + ":" + str(len(n)) for p, n in all_names.items()), "identifiers renamed")


if __name__ == "__main__":
    main()

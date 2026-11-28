#!/usr/bin/env python3
"""Every English menu, settings and message text OpenXP shows (the keys of a
language folder's UI.lua, read through OXP.L).

    python3 tools/locale/ui_keys.py [out.json]

Collected from the addon's code:
  - the first argument of L("..."), OXP.L("...") and OXP.Relabel("...")
  - the help text of OXP.AddCommand("cmd", "help", ...)
  - the tables whose entries are passed to L() where they are shown
    (TABLES below: step kinds, pin labels, skin and arrow names, ...)
Guide texts and names are not here: build_languages.py does those.
Developer tools (wall recorder, perf, walk paths) stay English.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ADDON = os.path.join(ROOT, "OpenXP")
SKIP_DIRS = ("Guides", "Data")
DEV_FILES = ("Terrain.lua", "Perf.lua", "WalkPaths.lua")

STR = r'"((?:[^"\\]|\\.)*)"'
# table name -> which string values count: "values" (every = "..." and {"k", "Label"}) or a field list
TABLES = {
    "RACE_NAMES": "values", "KIND_NAMES": "values", "TAGS": "values", "WHAT": "values",
    "ROLE": "values", "TABS": "pairs",
    "View.STYLES": ("name",), "Style.SKINS": ("name",), "Style.STATUS": ("text", "tip"),
    "SECTIONS": ("title", "text"),
}
EXTRA = ["boat", "zeppelin", "tram"]   # Travel: L(leg.kind)


def unescape(s):
    return s.encode("utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8")


def block(src, start):
    """The text from the { at `start` to its matching }."""
    depth, i, n = 0, start, len(src)
    while i < n:
        c = src[i]
        if c == '"':
            i += 1
            while i < n and src[i] != '"':
                i += 2 if src[i] == "\\" else 1
        elif c == "-" and src.startswith("--", i):
            i = src.find("\n", i)
            if i < 0:
                break
        elif c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return src[start:i + 1]
        i += 1
    return src[start:]


def lua_files():
    for base, dirs, names in os.walk(ADDON):
        rel = os.path.relpath(base, ADDON).split(os.sep)
        if rel[0] in SKIP_DIRS:
            continue
        for n in sorted(names):
            if n.endswith(".lua") and n not in DEV_FILES:
                yield os.path.join(base, n)


def keys():
    out = {}

    def add(s, where):
        if s and re.search(r"[A-Za-z]", s):
            out.setdefault(unescape(s), where)

    for path in lua_files():
        src = open(path, encoding="utf-8").read()
        rel = os.path.relpath(path, ROOT)
        for m in re.finditer(r'(?<![\w.:])(?:OXP\.)?(?:L|Relabel)\(\s*' + STR, src):
            add(m.group(1), rel)
        for m in re.finditer(r'AddCommand\(\s*' + STR + r'\s*,\s*' + STR, src):
            add(m.group(2), rel)
        for name, how in TABLES.items():
            for m in re.finditer(r'(?<![\w.])' + re.escape(name) + r'\s*=\s*\{', src):
                body = block(src, m.end() - 1)
                if how == "values":
                    for v in re.finditer(r'=\s*' + STR, body):
                        add(v.group(1), rel)
                elif how == "pairs":
                    for v in re.finditer(r'\{\s*' + STR + r'\s*,\s*' + STR, body):
                        add(v.group(2), rel)
                else:
                    for v in re.finditer(r'\b(?:' + "|".join(how) + r')\s*=\s*' + STR, body):
                        add(v.group(1), rel)
    for e in EXTRA:
        out.setdefault(e, "OpenXP/Nav/Travel.lua")
    return out


def main(argv):
    k = keys()
    if argv:
        json.dump(k, open(argv[0], "w", encoding="utf-8"), ensure_ascii=False, indent=1, sort_keys=True)
    print("%d UI texts" % len(k))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

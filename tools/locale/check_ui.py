#!/usr/bin/env python3
"""Check a menus-and-messages translation: tools/locale/lang/ui/<locale>.json.

    python3 tools/locale/check_ui.py <locale>

Every text the addon shows (ui_keys.py) should be there; each translation must
keep the English's %s/%d in the same order, its |c...|r colour codes, its
line breaks and any /oxp command words.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ui_keys  # noqa: E402

FMT = re.compile(r"%[-+#0]*\d*(?:\.\d+)?[sdifgxXc%]")
COLOR = re.compile(r"\|c[0-9A-Fa-f]{8}|\|r|\|T[^|]*\|t|\|n")
# /oxp and its sub-commands (the words OXP.AddCommand registers) stay as they are
ADDON = os.path.join(os.path.dirname(os.path.dirname(HERE)), "OpenXP")
SUBS = sorted({m for b, _, fs in os.walk(ADDON) for f in fs if f.endswith(".lua")
               for m in re.findall(r'AddCommand\("([a-z]+)"', open(os.path.join(b, f), encoding="utf-8").read())},
              key=len, reverse=True)
CMD = re.compile(r"/oxp(?: (?:%s)\b)?|/reload" % "|".join(SUBS))


def main(argv):
    loc = argv[0]
    path = os.path.join(HERE, "lang", "ui", loc + ".json")
    tr = json.load(open(path, encoding="utf-8"))
    keys = ui_keys.keys()
    bad, missing = [], [k for k in keys if k not in tr]
    for k, v in tr.items():
        if k not in keys:
            bad.append((k, "not an OpenXP text (typo in the English?)"))
            continue
        if not isinstance(v, str) or not v.strip():
            bad.append((k, "empty"))
            continue
        if FMT.findall(k) != FMT.findall(v):
            bad.append((k, "%%s/%%d differ: %s" % v))
        if sorted(COLOR.findall(k)) != sorted(COLOR.findall(v)):
            bad.append((k, "colour/texture codes differ: %s" % v))
        if k.count("\n") != v.count("\n"):
            bad.append((k, "line breaks differ"))
        if sorted(CMD.findall(k)) != sorted(CMD.findall(v)):
            bad.append((k, "slash commands changed: %s" % v))
    for k, why in bad:
        print("BAD %r: %s" % (k, why))
    print("%s: %d of %d texts, %d missing, %d problems" % (loc, len(tr) - len([b for b in bad if b[1].startswith("not")]),
                                                         len(keys), len(missing), len(bad)))
    if missing and "-v" in argv:
        for k in missing:
            print("MISSING %r" % k)
    return 1 if bad or missing else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

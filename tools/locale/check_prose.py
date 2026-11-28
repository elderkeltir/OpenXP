"""Check translations in tools/locale/lang/prose/<locale>.json against the English.

    python3 tools/locale/check_prose.py deDE [more locales]

Every {kind:id} token, {A} slot, |c...|r colour code, |T...|t icon and %s/%d
must appear in the translation exactly as often as in the English; the
translation must not be empty or the English itself (unless it has no words).
Prints each problem; exits 1 if there are any.
"""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
PARTS = re.compile(r"\{[a-z]+:[^}]+\}|\{[A-Z]\}|\|c[A-Za-z0-9_]+|\|r|\|T[^|]*\|t|%[-0-9.]*[sdf]|\\n")


def parts(s):
    return sorted(PARTS.findall(s))


def check(loc):
    p = os.path.join(HERE, "lang", "prose", loc + ".json")
    if not os.path.exists(p):
        print(loc, "no file yet")
        return 0
    data = json.load(open(p, encoding="utf-8"))
    todo_p = os.path.join(HERE, "lang", "todo", loc + ".json")
    todo = {i["en"] for i in json.load(open(todo_p, encoding="utf-8"))} if os.path.exists(todo_p) else set()
    bad = 0
    for en, tr in data.items():
        why = None
        if not isinstance(tr, str) or not tr.strip():
            why = "empty"
        elif parts(en) != parts(tr):
            why = "tokens differ: %s vs %s" % (parts(en), parts(tr))
        elif tr == en and re.search(r"[A-Za-z]{3}", re.sub(r"\{[^}]+\}", "", en)) and loc not in ("enUS",):
            why = "left in English"
        if why:
            bad += 1
            print("%s: %s\n   EN: %s\n   TR: %s" % (loc, why, en[:200], str(tr)[:200]))
    missing = len(todo - set(data)) if todo else 0
    print("%s: %d translated, %d problems, %d still to do" % (loc, len(data), bad, missing))
    return bad


if __name__ == "__main__":
    sys.exit(1 if sum(check(l) for l in sys.argv[1:]) else 0)

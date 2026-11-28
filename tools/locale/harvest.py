"""Harvest every guide text the PoleStar importers write, with its source.

Runs tools/import_polestar_route.py's build (output discarded) with the
Converter instrumented, so each English text in OpenXP/Guides/Leveling gets
a tokenized twin: the same text with names left as PoleStar's {kind:id}
tokens. tools/locale/build_languages.py translates the twins.

    harvest(src) -> {english text: {"tok": tokenized text, "raw": [[raw PoleStar string, its tokenized form], ...]}}
"""
import copy
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import import_polestar as ip  # noqa: E402
import import_polestar_route as ipr  # noqa: E402

TOKEN = re.compile(r"\{(\w+):([^}]+)\}")


def _tok_resolve(names_obj, text, names, used):
    """Names.resolve, but names stay tokens (with colour tags) and area/zone/spell keep their English name."""
    if not text:
        return text
    def sub(m):
        kind, ident = m.group(1), m.group(2)
        num = int(ident) if ident.isdigit() else None
        eng = names.get("%s:%s" % (kind, ident)) if names else None
        if kind == "npc":
            tag = "ENEMY" if num in names_obj.enemy else "FRIENDLY"
            return "|cOXP_%s_{npc:%s}|r" % (tag, ident)
        if kind == "item":
            return "|cOXP_LOOT_{item:%s}|r" % ident
        if kind == "object":
            return "|cOXP_PICK_{object:%s}|r" % ident
        if kind == "quest":
            return "{quest:%s}" % ident
        return "{%s:%s|%s}" % (kind, ident, eng or kind)
    out = TOKEN.sub(sub, text)
    used.append([text, out])
    return out


def _tok_goal(goal):
    g = copy.deepcopy(goal)
    if g.get("quest") and g.get("title"):
        g["title"] = "{quest:%s}" % g["quest"]
    if g.get("npc") and g.get("npcName"):
        g["npcName"] = "{npc:%s}" % g["npc"]
    if g.get("npc") and g.get("target"):
        g["target"] = "|cOXP_ENEMY_{npc:%s}|r" % g["npc"] if "|c" in str(goal.get("target")) else "{npc:%s}" % g["npc"]
    if g.get("item") and g.get("itemName"):
        g["itemName"] = "{item:%s}" % g["item"]
    if g.get("object") and g.get("objName"):
        g["objName"] = "{object:%s}" % g["object"]
    if g.get("location"):
        if g.get("node") and g.get("t") in ("fly", "getfp"):
            g["location"] = "{taxi:%s|%s}" % (g["node"], goal["location"])
        elif g.get("area"):
            g["location"] = "{area:%s|%s}" % (g["area"], goal["location"])
    for f in ip.lst(g.get("fromNpcs")):
        if isinstance(f, dict) and f.get("npc") and f.get("npcName"):
            f["npcName"] = "{npc:%s}" % f["npc"]
    for c in ip.lst(g.get("candidates")):
        if isinstance(c, dict) and c.get("npc") and c.get("npcName"):
            c["npcName"] = "{npc:%s}" % c["npc"]
    return g


def english_names(guides):
    """{kind: {id: English name}} from the goals of PoleStar's guides."""
    out = {"quest": {}, "npc": {}, "item": {}, "object": {}, "taxi": {}, "area": {}}

    def put(kind, ident, name):
        if ident and isinstance(name, str) and name and "{" not in name:
            out[kind].setdefault(str(ident), name)
    for g in guides.values():
        for st in ip.lst(g.get("steps")):
            for goal in ip.lst(st.get("goals")):
                put("quest", goal.get("quest"), goal.get("title"))
                put("npc", goal.get("npc"), goal.get("npcName"))
                put("npc", goal.get("npc"), goal.get("target"))
                put("item", goal.get("item"), goal.get("itemName"))
                put("object", goal.get("object"), goal.get("objName"))
                if goal.get("t") in ("fly", "getfp"):
                    put("taxi", goal.get("node"), goal.get("location"))
                if goal.get("location") and isinstance(goal.get("area"), (int, float)):
                    out["area"].setdefault(goal["location"], goal["area"])  # English place -> AreaTable id
                for f in ip.lst(goal.get("fromNpcs")) + ip.lst(goal.get("candidates")):
                    if isinstance(f, dict):
                        put("npc", f.get("npc"), f.get("npcName"))
                for k, v in (g.get("names") or {}).items():
                    kind, _, ident = k.partition(":")
                    if kind in out and kind != "area":
                        put(kind, ident, v)
    return out


def harvest(src):
    pairs = {}
    conflicts = []
    orig_goal = ip.Converter.convert_goal
    orig_step = ip.Converter.convert_step

    def record(eng, tok, raw):
        if not isinstance(eng, str) or not eng:
            return
        if eng in pairs and pairs[eng]["tok"] != tok:
            conflicts.append((eng, pairs[eng]["tok"], tok))
            return
        pairs.setdefault(eng, {"tok": tok, "raw": raw})

    def walk(a, b, raw):
        if isinstance(a, dict) and isinstance(b, dict):
            for k in a:
                if k in ("text", "name") and isinstance(a[k], str) and k in b:
                    if a.get(1) in ("target", "mob") and k == "name":
                        continue  # names: handled by the name tables
                    record(a[k], b[k], raw)
                else:
                    walk(a[k], b.get(k), raw)
        elif isinstance(a, list) and isinstance(b, list) and len(a) == len(b):
            for x, y in zip(a, b):
                walk(x, y, raw)

    def tokenized(self, fn, *args):
        used = []
        saved = self.names.resolve
        self.names.resolve = lambda text, names: _tok_resolve(saved.__self__, text, names, used)
        try:
            return fn(self, *args), used
        finally:
            self.names.resolve = saved

    def convert_goal(self, goal, names):
        eng = orig_goal(self, goal, names)
        tok, used = tokenized(self, orig_goal, _tok_goal(goal), names)
        if len(tok) == len(eng):
            walk(eng, tok, used)
        return eng

    def convert_step(self, st, names, gid, class_word=None):
        eng = orig_step(self, st, names, gid, class_word)
        if eng:
            used = []
            for key in ("title", "note"):
                if st.get(key):
                    e = self.names.resolve(st[key], names)
                    t = _tok_resolve(self.names, st[key], names, used)
                    record(e, t, used[-1:])
        return eng

    ip.Converter.convert_goal = convert_goal
    ip.Converter.convert_step = convert_step
    try:
        guides = ip.read_guides(src)
        conv = ip.Converter(guides, ip.read_flights())
        devnull = open(os.devnull, "w")
        old = sys.stdout
        sys.stdout = devnull
        try:
            for faction in ("Alliance", "Horde"):
                ipr.build(conv, guides, faction)
        finally:
            sys.stdout = old
    finally:
        ip.Converter.convert_goal = orig_goal
        ip.Converter.convert_step = orig_step
    return pairs, conflicts, english_names(guides)


if __name__ == "__main__":
    import json
    p, c, names = harvest(sys.argv[1])
    print(len(p), "texts,", len(c), "conflicts")
    json.dump({"texts": p, "names": names}, open(sys.argv[2], "w", encoding="utf-8"), ensure_ascii=False, indent=0)

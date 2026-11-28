"""Write tools/locale/lang/todo/<locale>.json: guide sentences PoleStar has no translation for
(and the step templates templates.json lacks), for translators. Each item:
{"en": English with {kind:id} tokens kept, "where": "prose" | "template"}.
Translations go to tools/locale/lang/prose/<locale>.json as {English: translation}.

    python3 tools/locale/make_todo.py --polestar <PoleStar HEAD> --pin <PoleStar pin>
"""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import harvest as hv, polestar_packs as pp, skeleton2 as sk, build_languages as bl  # noqa: E402


def main(argv):
    args = dict(zip(argv[::2], argv[1::2]))
    texts, _, _ = hv.harvest(args["--pin"])
    tpl_all = json.load(open(os.path.join(HERE, "lang", "templates.json"), encoding="utf-8"))
    tpl_all.setdefault("esMX", tpl_all["esES"])
    raws = {}
    tpls = {}
    for entry in texts.values():
        for r, rt in entry["raw"]:
            if r and re.search(r"[A-Za-z]{2}", TOKEN_FREE(r)):
                raws[r] = raws.get(r, 0) + 1
        t, _ = sk.skeleton(entry["tok"], [x[1] for x in entry["raw"]])
        tpls[t] = tpls.get(t, 0) + 1
    os.makedirs(os.path.join(HERE, "lang", "todo"), exist_ok=True)
    for loc, info in bl.LANGS.items():
        have = pp.read_texts(args["--polestar"], info[0]) if info[0] else {}
        done_p = os.path.join(HERE, "lang", "prose", loc + ".json")
        done = json.load(open(done_p, encoding="utf-8")) if os.path.exists(done_p) else {}
        lang = bl.Lang(loc, {}, {}, tpl_all.get(loc, {}), {})
        items = []
        for r in sorted(raws, key=lambda x: (-raws[x], x)):
            if r not in have and r not in done:
                items.append({"en": r, "where": "prose"})
        for t in sorted(tpls, key=lambda x: (-tpls[x], x)):
            _, ok = lang.translate_template(t)
            if not ok and t not in done and re.search(r"[A-Za-z]{2}", re.sub(r"\{[A-Z]\}", "", t)):
                items.append({"en": t, "where": "template"})
        json.dump(items, open(os.path.join(HERE, "lang", "todo", loc + ".json"), "w", encoding="utf-8"),
                  ensure_ascii=False, indent=0)
        print(loc, len(items), "to translate,", sum(len(i["en"].split()) for i in items), "words")


def TOKEN_FREE(s):
    return re.sub(r"\{[^}]+\}", "", s)


if __name__ == "__main__":
    main(sys.argv[1:])

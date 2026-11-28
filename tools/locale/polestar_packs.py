"""Read PoleStar's language packs (addon/Polestar_<locale>/): names and guide texts."""
import os
import re

LOCALES = ["deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"]

CHUNK = re.compile(r'R\("(\w+)", (\d+), (\d+), \[(=*)\[\n?(.*?)\]\4\]\)', re.S)


def _unpct(s):
    return re.sub(r"%([0-9A-F]{2})", lambda m: chr(int(m.group(1), 16)), s)


def read_names(src, locale):
    """{kind: {id: name}} from Names.lua (and Subzones.lua)."""
    out = {}
    for fn in ("Names.lua", "Subzones.lua"):
        p = os.path.join(src, "addon", "Polestar_" + locale, fn)
        if not os.path.exists(p):
            continue
        text = open(p, encoding="utf-8").read()
        for m in CHUNK.finditer(text):
            kind, body = m.group(1), m.group(5)
            d = out.setdefault(kind, {})
            for line in body.split("\n"):
                if "\t" in line:
                    ident, name = line.split("\t", 1)
                    d[ident] = _unpct(name)
    return out


def _lua_unescape(s):
    def rep(m):
        c = m.group(1)
        if c.isdigit():
            return chr(int(c))
        return {"n": "\n", "t": "\t", "r": "\r", "a": "\a", "b": "\b"}.get(c, c)
    return re.sub(r"\\(\d{1,3}|.)", rep, s)


PAIR = re.compile(r'\["((?:[^"\\]|\\.)*)"\]\s*=\s*"((?:[^"\\]|\\.)*)"')


def read_texts(src, locale):
    """{English text with tokens: translation} from Texts.lua (all guides and the pack strings)."""
    p = os.path.join(src, "addon", "Polestar_" + locale, "Texts.lua")
    out = {}
    if not os.path.exists(p):
        return out
    for m in PAIR.finditer(open(p, encoding="utf-8").read()):
        out.setdefault(_lua_unescape(m.group(1)), _lua_unescape(m.group(2)))
    return out


def read_interface(src, locale):
    p = os.path.join(src, "addon", "Polestar_" + locale, "Interface.lua")
    out = {}
    if os.path.exists(p):
        for m in PAIR.finditer(open(p, encoding="utf-8").read()):
            out.setdefault(_lua_unescape(m.group(1)), _lua_unescape(m.group(2)))
    return out

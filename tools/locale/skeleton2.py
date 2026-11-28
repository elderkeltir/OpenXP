"""Turn a tokenized guide text into a template: raw PoleStar strings, names and numbers become {A}, {B}, ..."""
import re

DECOR = re.compile(r"\|cOXP_\w+?_\{[^}]+\}\|r|\{\w+:[^}]+\}")
NUM = re.compile(r"\d+(?:\.\d+)?")


def decorate_raw(resolve_tok, raw):
    return resolve_tok(raw)


def skeleton(tok, raw_tok):
    """tok: tokenized text; raw_tok: tokenized forms of the raw strings it contains (longest first).
    Returns (template, slots) where slots are ("raw", i) / ("lit", text)."""
    slots = []
    s = tok
    marks = {}

    def slot(val):
        slots.append(val)
        k = "\x00" + chr(0xE000 + len(slots) - 1) + "\x00"
        return k

    for i, r in sorted(enumerate(raw_tok), key=lambda x: -len(x[1])):
        if r and r in s:
            s = s.replace(r, slot(("raw", i)), 1)
    s = DECOR.sub(lambda m: slot(("lit", m.group(0))), s)
    s = NUM.sub(lambda m: slot(("lit", m.group(0))), s)
    # renumber in order of appearance -> {A}, {B}
    order = [ord(x) - 0xE000 for x in re.findall("\x00(.)\x00", s)]
    out_slots = []
    for n, idx in enumerate(order):
        out_slots.append(slots[idx])
    k = [0]

    def letter(m):
        c = chr(65 + k[0])
        k[0] += 1
        return "{" + c + "}"
    tpl = re.sub("\x00.\x00", letter, s)
    return tpl, out_slots

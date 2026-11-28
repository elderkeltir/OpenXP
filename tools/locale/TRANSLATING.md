# Translating OpenXP's guide sentences

Files (repo root /home/user/openxp):
- Input: `tools/locale/lang/todo/<locale>.json`: a list of `{"en": ..., "where": "prose" | "template"}`.
- Output: `tools/locale/lang/prose/<locale>.json`: one JSON object `{English: translation}`, UTF-8, `ensure_ascii=False`.
- Check: `python3 tools/locale/check_prose.py <locale>` (must print 0 problems and 0 still to do).
- Style reference: PoleStar's own translations of similar guide text in
  `/tmp/claude-0/-home-user/703e5bf3-b690-54cf-b8e9-46acb5439d09/scratchpad/ps/addon/Polestar_<locale>/Texts.lua`
  (not there for itIT and huHU). Match its register (du/Sie, tú/usted...) and its words for
  quest, turn in, pick up, hearthstone, flight master, elite, group and so on.

What the text is: step text on a World of Warcraft (Classic) leveling guide card, read
while playing. Short, plain, imperative, like a friend giving directions. Not literary.

## Placeholders: never change them
- `{npc:123}`, `{quest:45}`, `{item:6}`, `{object:7}`, `{area:8}`, `{zone:1440}`, `{spell:9}`, `{skill:185}`
  become the game's own names in the player's language when shown. Keep every one exactly
  (same text, same count). You may move them to where the grammar needs them.
- In `template` items `{A}`, `{B}` ... are slots (a quest title, a name, a number, or a whole
  sentence). Keep every one exactly once.
- Keep `|cOXP_..._...|r` colour codes, `|T...|t` icons, `%s`, `%d` and `\n` exactly.
- The names are inserted as-is, without articles or case endings. Phrase the sentence so a
  bare name reads naturally (German: "bei {npc:1}", "zu {npc:1}"; Russian: prefer constructions
  that keep the name in the nominative, e.g. "NPC {npc:1}" or a colon; Hungarian: avoid suffixes
  on a placeholder, e.g. "Beszélj vele: {npc:1}"). Don't add an article that would clash.

## Other names
- English proper names written in plain text (not placeholders), like "Zamek", "Brakk's
  campfire", "Lok'delar": keep them exactly as written, unless you are certain of the official
  name in that language's WoW client. Never invent a translated name.
- Game terms with an official translation (Hearthstone, flight master, Elite, Rested) use the
  client's official word for that language.

## How to work
- Work in batches of about 100 items. After each batch, merge it into the output file
  (read the file, update, write) so no work is lost. Continue until the todo list is done.
- Translate every item, including short ones. Numbers, level ranges and coordinates stay as they are.
- At the end run the check and fix every problem it prints.
- Do not edit any other file and do not run git.

# Translating OpenXP's menus, settings and messages

- Input: `tools/locale/lang/todo/ui_<locale>.json`: `{English: {"file": where it is shown, "polestar": PoleStar's translation or null}}`.
- Output: `tools/locale/lang/ui/<locale>.json`: one JSON object `{English: translation}` with every key, UTF-8, `ensure_ascii=False`.
- Check: `python3 tools/locale/check_ui.py <locale>` (must end with 0 missing, 0 problems).

What the text is: OpenXP's own interface: Settings labels and their one-line explanations,
button names and tooltips, the step card, the Guides picker, the Targets list, and chat
messages that start with "OpenXP:". Short and plain, the way the game's own interface talks.

- Where `polestar` is given, use it unless it is clearly wrong for this text: players who used
  PoleStar know those words. Use the same words for the same things everywhere (arrow, step,
  guide, card, skin, waypoint, flight path, hearthstone, quest log, junk...).
- Labels (Settings names, buttons, tabs) stay short: about as long as the English, a button
  label at most a few characters longer. Capitalise like the game client does in that language.
- Keep `%s`, `%d`, `%.1f` and the like exactly, in the same order (the code fills them in
  order). Keep `|c........|r` colours, `|T...|t` icons and `\n` line breaks.
- Never translate: OpenXP, Questie, PoleStar, SoupNav, CurseForge, GitHub, Patreon, KuiNameplates,
  slash commands (`/oxp ...`, `/reload`) and key names. "yd" and "m" are distance units: use the
  client's short unit word if it has one.
- One-word keys like "boat", "zeppelin", "tram" fill "Go to the %s at %s" / "Take the %s to %s":
  pick the form that fits those sentences.
- Do it in one or two passes, merging into the output file, then run the check and fix
  everything it prints. Do not edit any other file and do not run git.

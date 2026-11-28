-- Languages (Core/Locale.lua and the OpenXP_<locale> folders): only the
-- language in use loads; guide texts, quest titles and the names the target
-- buttons look for come out in that language; Hungarian can be picked on an
-- English client; English stays as it was.
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("locale")

local function newGame(opts, saved)
    local game = FakeWoW.New(ROOT, opts, saved)
    local OXP = game:LoadAddon()
    game:Login()
    return game, OXP
end

-- the first goal anywhere in the guides whose English text or name is `en`
local function findGoal(OXP, field, en)
    for _, g in ipairs(OXP.Registry.All()) do
        for _, step in ipairs(g.steps or {}) do
            for _, goal in ipairs(step.goals or step) do -- guide data: a step is its list of goals
                if (goal[field .. "En"] or goal[field]) == en then return goal end
            end
        end
    end
end

-- German client: German loads, nothing else does
do
    local game, OXP = newGame({ locale = "deDE", race = "Human" })
    t.eq(OXP.Locale.code, "deDE", "German client: German is in use")
    t.ok(game.loadedAddons and game.loadedAddons.OpenXP_deDE, "German folder loaded")
    local others = 0
    for name, ok in pairs(game.loadedAddons or {}) do
        if ok and name:match("^OpenXP_%l%l%u%u$") and name ~= "OpenXP_deDE" then others = others + 1 end
    end
    t.eq(others, 0, "no other language loaded")

    local g = findGoal(OXP, "text", "Accept A Threat Within")
    t.ok(g, "found the Accept A Threat Within step")
    if g then
        t.ok(g.text ~= g.textEn and g.text:find("Die Bedrohung von innen", 1, true),
            "accept line uses the German quest title: " .. tostring(g.text))
        t.eq(g.textEn, "Accept A Threat Within", "the English is kept for the step logic")
    end
    t.eq(OXP.QuestDB.QuestName(783), "Die Bedrohung von innen", "quest titles come out in German")

    -- a target button name in German, the English kept
    local tg = findGoal(OXP, "name", "Brother Paxton")
    t.eq(tg and tg.name, "Bruder Paxton", "target name in German")
    t.eq(tg and tg.nameEn, "Brother Paxton", "English name kept")
    t.eq(OXP.Locale.Name("Innkeeper Farley"), "Gastwirt Farley", "Locale.Name: the game's German name")
    t.eq(OXP.Locale.Name("Deputy Willem"), "Deputy Willem", "same name in German: unchanged")
    t.eq(OXP.L("Settings"), OXP.locale and OXP.locale["Settings"] or "Settings", "OXP.L reads the German menu texts")
end

-- Hungarian picked on an English client: Hungarian templates, English names
do
    local game, OXP = newGame({ locale = "enUS" }, { OpenXPDB = { settings = { language = "huHU" } } })
    t.eq(OXP.Locale.code, "huHU", "Hungarian picked: Hungarian is in use")
    local g = findGoal(OXP, "text", "Accept A Threat Within")
    t.eq(g and g.text, "Vedd fel: A Threat Within", "Hungarian template, the client's English quest title")
    t.eq(OXP.Locale.Name("Brother Paxton"), "Brother Paxton", "no Hungarian client: names stay as the game shows them")
end

-- English: nothing loads, texts as they were, {kind:id|name} filled in
do
    local game, OXP = newGame({ locale = "enUS" })
    t.eq(OXP.Locale.code, "enUS", "English client: English")
    t.ok(not (game.loadedAddons and next(game.loadedAddons)), "no language folder loaded")
    local g = findGoal(OXP, "text", "Accept A Threat Within")
    t.ok(g and not g.textEn, "English texts untouched")
    t.eq(OXP.Text.Strip("Into {area:9|Northshire Valley}"), "Into Northshire Valley", "a name the game can't give falls back to the English")
end

-- every language: its folder loads on its own client (Hungarian and Italian
-- when picked on an English one), every guide text shows without a leftover
-- {kind:id} and without errors, and the menus still format
for _, l in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "itIT", "huHU" }) do
    local own = l ~= "itIT" and l ~= "huHU"
    local game, OXP = newGame({ locale = own and l or "enUS", race = "Human" },
        not own and { OpenXPDB = { settings = { language = l } } } or nil)
    t.eq(OXP.Locale.code, l, l .. ": in use")
    t.ok(OXP.Locale.Active(), l .. ": language folder loaded")
    local n, left, errs = 0, 0, 0
    for _, g in ipairs(OXP.Registry.All()) do
        for _, step in ipairs(g.steps or {}) do
            for _, goal in ipairs(step.goals or step) do
                if goal.text then
                    n = n + 1
                    local ok, out = pcall(OXP.Text.Format, goal.text)
                    if not ok then errs = errs + 1
                    elseif type(out) == "string" and out:find("{%a+:%d+")
                        and not (goal.textEn or goal.text):find("{%a+:%d+}") then -- (a few English texts name items the game fills in)
                        left = left + 1
                    end
                end
            end
        end
    end
    t.ok(n > 1000, l .. ": guide texts checked: " .. n)
    t.eq(errs, 0, l .. ": no errors showing guide texts")
    t.eq(left, 0, l .. ": no {kind:id} left in shown texts")
    local ok = pcall(function() return OXP.L("%d yd"):format(12), OXP.L("Continue at step %d"):format(3) end)
    t.ok(ok, l .. ": translated format strings still format")
end

return t.fails

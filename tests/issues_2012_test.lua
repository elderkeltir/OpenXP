-- GitHub issues fixed for 2.0.12: a step's map marker sits where its next
-- open goal is, not at its first spot (#182); the James Hyal quest steps
-- name the person you talk to (#183); the Barrens raptor horns in the north
-- are picked up as you go, not a stop that holds the guide (#184).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues2012")

local function newGame(opts)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    return game, OXP
end

local function guide(OXP, name, only)
    for _, g in ipairs(OXP.Registry.All()) do
        if g.name == name and (not only or g.only == only) then return g end
    end
end

-- the built step (Engine.GetSteps) holding a goal of `kind` for `quest`
local function stepWith(OXP, kind, quest)
    for p, st in ipairs(OXP.Engine.GetSteps()) do
        for _, x in ipairs(st.goals) do
            if x[1] == kind and x.quest == quest then return st, p, x end
        end
    end
end

-- where the current step's map marker is: map, x, y
local function stepPin(OXP)
    OXP.Pins.Refresh()
    for _, p in ipairs(OXP.Pins.Used()) do
        if p.kind == "step" and p.glow and p.at then return p.at[1], p.at[2], p.at[3] end
    end
end

local function near(x, y, ex, ey) return x and math.abs(x - ex) < 0.2 and math.abs(y - ey) < 0.2 end

------------------------------------------------------------------------
print("-- #182: Theramore's Black Shield marker moves with the hand-ins, not stuck at Fiora's inn")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "PALADIN", level = 35, map = 1445, x = 67, y = 49 })
    local g = guide(OXP, "32-33 Wetlands, Dustwallow Marsh & Thousand Needles", "Alliance")
    t.ok(g ~= nil, "the Alliance 32-33 guide")
    OXP.Engine.Load(g.key)
    local _, pos = stepWith(OXP, "turnin", 1320)
    t.ok(pos ~= nil, "the Theramore Black Shield step")
    for _, q in ipairs({ 1135, 1284, 1253 }) do
        game:Accept(q, 1)
        game:FinishObjective(q, 1)
    end
    OXP.Engine.GoTo(pos, true)
    local map, x, y = stepPin(OXP)
    t.ok(map == 1445 and near(x, y, 66.46, 45.15), "first: Fiora Longears at the inn (" .. tostring(x) .. "," .. tostring(y) .. ")")
    for _, q in ipairs({ 1135, 1284, 1253 }) do game:TurnIn(q) end
    map, x, y = stepPin(OXP)
    t.ok(near(x, y, 68.21, 48.62), "then Captain Vimes in the citadel (" .. tostring(x) .. "," .. tostring(y) .. ")")
    game:Accept(1319, 1)
    game:FinishObjective(1319, 1)
    map, x, y = stepPin(OXP)
    t.ok(near(x, y, 64.75, 50.43), "part 2: Caz Twosprocket across town (" .. tostring(x) .. "," .. tostring(y) .. ")")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #183: the James Hyal steps name who you talk to, in every language")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "PALADIN", level = 33 })
    OXP.Engine.Load(guide(OXP, "32-33 Wetlands, Dustwallow Marsh & Thousand Needles", "Alliance").key)
    local _, _, acc = stepWith(OXP, "accept", 1302)
    t.ok(acc and acc.text:find("Vincent Hyal", 1, true) ~= nil, "Accept James Hyal names Vincent Hyal: " .. tostring(acc and acc.text))
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
    local keys = {
        "Accept James Hyal (|cOXP_FRIENDLY_Connor Rivers|r)",
        "Accept James Hyal (|cOXP_FRIENDLY_Vincent Hyal|r)",
        "Turn in James Hyal (|cOXP_FRIENDLY_Vincent Hyal|r)",
    }
    for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "huHU", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
        local f = assert(io.open(ROOT .. "/OpenXP_" .. loc .. "/Texts.lua", "rb"))
        local src = f:read("*a")
        f:close()
        local missing = {}
        for _, k in ipairs(keys) do
            if not src:find('["' .. k .. '"]', 1, true) then missing[#missing + 1] = k end
        end
        t.eq(#missing, 0, loc .. " translates them: " .. table.concat(missing, " | "))
    end
end

------------------------------------------------------------------------
print("-- #184: the northern Raptor Horns stop doesn't hold the Barrens guide")
do
    local game, OXP = newGame({ faction = "Horde", race = "Orc", class = "WARRIOR", level = 17 })
    local g = guide(OXP, "14-21 The Barrens", "Horde")
    t.ok(g ~= nil, "the Horde 14-21 Barrens guide")
    OXP.Engine.Load(g.key)
    local north
    for _, st in ipairs(OXP.Engine.GetSteps()) do
        for _, x in ipairs(st.goals) do
            if x[1] == "complete" and x.quest == 865 and not north then north = st end
        end
    end
    t.ok(north ~= nil and north.along == true, "the first horns step is as-you-go")
    local untilStep = north and g.steps[north.untilIndex]
    local hands = false
    for _, x in ipairs(untilStep or {}) do
        if x[1] == "turnin" and x.quest == 865 then hands = true end
    end
    t.ok(hands, "and stays shown until the Ratchet hand-in when they're done")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails

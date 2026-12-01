-- GitHub issues fixed for 2.0.11: dungeon guides leave out quests your race
-- can't get (#180) and pickups whose earlier parts you haven't done (#179,
-- #177); a mage's teleports in the travel plan and Hearthstone steps (#181).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues2011")

local RACE_IDS = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Tauren = 6, Gnome = 7, Troll = 8 }

local function newGame(opts)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    -- the real client gives the race id third
    _G.UnitRace = function() return game.player.race, game.player.race, RACE_IDS[game.player.race] end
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

------------------------------------------------------------------------
print("-- #180: Compendium of the Fallen is left out for Undead")
do
    local game, OXP = newGame({ faction = "Horde", race = "Scourge", class = "PALADIN", level = 34 })
    local g = guide(OXP, "30-45 Scarlet Monastery", "Horde")
    t.ok(g ~= nil, "the Horde Scarlet Monastery guide")
    OXP.Engine.Load(g.key)
    t.ok(stepWith(OXP, "accept", 1049) == nil, "no Compendium pickup for an Undead")
    t.ok(stepWith(OXP, "turnin", 1049) == nil, "nor its hand-in")
    t.ok(stepWith(OXP, "accept", 1113) ~= nil, "Hearts of Zeal is still there")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end
do
    local game, OXP = newGame({ faction = "Horde", race = "Tauren", class = "WARRIOR", level = 34 })
    OXP.Engine.Load(guide(OXP, "30-45 Scarlet Monastery", "Horde").key)
    t.ok(stepWith(OXP, "accept", 1049) ~= nil, "a Tauren still gets it")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #179/#177: a dungeon pickup waits for the earlier part of its chain")
do
    local game, OXP = newGame({ faction = "Horde", race = "Tauren", class = "WARRIOR", level = 34 })
    OXP.Engine.Load(guide(OXP, "30-45 Scarlet Monastery", "Horde").key)
    local st, pos, lore = stepWith(OXP, "accept", 1160)
    t.eq(OXP.Engine.GoalState(pos, lore), "skip", "Test of Lore without part 4: skipped")
    t.eq(OXP.Engine.StepState(pos) == "done" or OXP.Engine.StepState(pos) == "current", true, "its step doesn't hold the guide up")
    game:Accept(1159); game:TurnIn(1159)
    t.eq(OXP.Engine.GoalState(pos, lore), "todo", "part 4 done: pick it up")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end
do
    local game, OXP = newGame({ faction = "Horde", race = "Scourge", class = "MAGE", level = 52 })
    OXP.Engine.Load(guide(OXP, "51-60 Blackrock Depths", "Horde").key)
    local _, pos, last = stepWith(OXP, "accept", 7201)
    t.eq(OXP.Engine.GoalState(pos, last), "skip", "The Last Element before Disharmony of Flame: skipped")
    game:Accept(3906); game:TurnIn(3906)
    t.eq(OXP.Engine.GoalState(pos, last), "todo", "after it: pick it up")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end
do
    -- leveling guides are unchanged: only what the game shows counts there
    local game, OXP = newGame({ faction = "Horde", race = "Tauren", class = "WARRIOR", level = 34 })
    t.eq(OXP.Goals.State({ "accept", quest = 1160 }), "todo", "a leveling guide's accept still waits")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #181: a mage's teleports")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "MAGE", level = 30, map = 1431, x = 75, y = 45 })
    local known = {}
    _G.IsSpellKnown = function(id) return known[id] == true end
    local home = { "home", name = "Stormwind City", text = "Set your Hearthstone to Stormwind City" }
    t.eq(OXP.Goals.State(home, {}), "todo", "without Teleport: Stormwind: set the Hearthstone there")
    known[3561] = true
    t.eq(OXP.Goals.State(home, {}), "skip", "with it: not needed")
    t.eq(OXP.Goals.State({ "home", name = "Darkshire" }, {}), "todo", "other towns: still set it")
    t.eq(#OXP.Travel.TeleportsReady(), 0, "no Rune of Teleportation: no teleport in the plan")
    game.items[17031] = 5
    t.eq(#OXP.Travel.TeleportsReady(), 1, "with runes: Teleport: Stormwind")
    -- from Duskwood to Stormwind's Mage Quarter: the teleport beats walking
    OXP.Travel.Reset()
    local plan = OXP.Travel.PlanFor({ wx = select(1, OXP.Places.ToWorld(1453, 49, 85)), wy = select(2, OXP.Places.ToWorld(1453, 49, 85)),
                                      instance = select(3, OXP.Places.ToWorld(1453, 49, 85)), map = 1453, title = "Andromath" })
    local first = plan and plan.legs and plan.legs[1]
    t.ok(first and first.kind == "teleport", "the plan starts with the teleport (" .. tostring(first and first.kind) .. ")")
    t.ok(first and first.text and first.text:find("Teleport: Stormwind", 1, true), "and says which: " .. tostring(first and first.text))
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "PRIEST", level = 30 })
    _G.IsSpellKnown = function() return true end
    game.items[17031] = 5
    t.eq(OXP.Goals.State({ "home", name = "Stormwind City" }, {}), "todo", "not a mage: set the Hearthstone")
    t.eq(#OXP.Travel.TeleportsReady(), 0, "and no teleports")
    _G.IsSpellKnown = nil
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails

-- GitHub issues fixed for 2.0.13: Skyborne dungeon guides (#190), "Kill
-- Credit" over the arrow (#189), the Silithus scouts Forever doesn't have
-- (#186), Lord Aliden Perenolde optional (#188), Baron Vardus only after
-- Syndicate Personnel (#193), Feralas Gordunni Brutes (#187), the targets
-- list beside the card (#192).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues2013")

local function newGame(opts, raceId)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    if raceId then
        _G.UnitRace = function() return game.player.race, game.player.race, raceId end
    end
    return game, OXP
end

local function guide(OXP, name, only)
    for _, g in ipairs(OXP.Registry.All()) do
        if g.name == name and (not only or g.only == only) then return g end
    end
end

local function stepWith(OXP, kind, quest)
    for p, st in ipairs(OXP.Engine.GetSteps()) do
        for _, x in ipairs(st.goals) do
            if x[1] == kind and x.quest == quest then return st, p, x end
        end
    end
end

------------------------------------------------------------------------
print("-- #190: a Skyborne's Scarlet Monastery guide isn't all done")
for _, side in ipairs({ { "Horde", 1048 }, { "Alliance", 1050 } }) do
    -- the client's own id for Skyborne isn't the 33/34 of our data
    local game, OXP = newGame({ faction = side[1], race = "Skyborne", class = "DRUID", level = 36 }, 40)
    OXP.Engine.Load(guide(OXP, "30-45 Scarlet Monastery", side[1]).key)
    local _, pos = stepWith(OXP, "accept", side[2])
    t.ok(pos ~= nil, side[1] .. " Skyborne: the guide's first quest is there")
    local state = pos and OXP.Engine.StepState(pos)
    t.ok(state == "current" or state == "todo", "and it's still to do: " .. tostring(state))
    t.eq(OXP.QuestDB.PlayerRaceId(), side[1] == "Horde" and 34 or 33, "Skyborne counts as our data's id")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #189: no \"Kill Credit\" as Darnassus's title")
do
    local game, OXP = newGame({ faction = "Alliance", race = "NightElf", class = "HUNTER", level = 8 })
    OXP.Engine.Load(guide(OXP, "1-12 Teldrassil").key)
    local st = stepWith(OXP, "complete", 98067)
    local title = OXP.Target.StepTitle(st)
    t.ok(title and not title:find("Credit"), "before the pickup: " .. tostring(title))
    game:Accept(98067, 4)
    title = OXP.Target.StepTitle(st)
    t.ok(title and not title:find("Credit"), "on the quest: " .. tostring(title))
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #186: the Silithus scouts' quests are left out (not on Forever)")
do
    local _, OXP = newGame({ level = 58 })
    local found = {}
    for _, g in ipairs(OXP.Registry.All()) do
        for _, st in ipairs(g.steps) do
            for _, x in ipairs(st) do
                if x.quest == 9415 or x.quest == 9416 or x.quest == 9419 or x.quest == 9422 then found[#found + 1] = g.name end
            end
        end
    end
    t.eq(#found, 0, "no step for them: " .. table.concat(found, ", "))
end
do
    -- their old steps stay (saved step numbers don't move) but are passed
    local game, OXP = newGame({ faction = "Horde", race = "Orc", class = "WARRIOR", level = 57 })
    local g = guide(OXP, "57-59 Silithus, Western Plaguelands & Eastern Plaguelands", "Horde")
    OXP.Engine.Load(g.key)
    local gone = {}
    for i, st in ipairs(g.steps) do
        if st.when and st.when[1][1] == "removed" then gone[#gone + 1] = i end
    end
    t.eq(#gone, 2, "General Kirika's two steps are kept as removed")
    OXP.Engine.GoTo(gone[1], true)
    t.ok(OXP.Engine.StepState(gone[1]) == "done" and OXP.Engine.StepState(gone[2]) == "done", "and going there moves on past them")
    t.eq(#OXP.Registry.Problems(), 0, "no guide data problems")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #188 #193: Alterac 38-39")
do
    local game, OXP = newGame({ faction = "Horde", race = "Orc", class = "WARRIOR", level = 38 })
    OXP.Engine.Load(guide(OXP, "38-39 Alterac Mountains & Arathi Highlands", "Horde").key)
    local _, _, vardus = stepWith(OXP, "accept", 566)
    local _, pos566 = stepWith(OXP, "accept", 566)
    t.eq(OXP.Engine.GoalState(pos566, vardus), "skip", "#193: no Baron Vardus without Syndicate Personnel")
    local _, killPos = stepWith(OXP, "complete", 566)
    t.ok(OXP.Engine.StepState(killPos) ~= "todo" and OXP.Engine.StepState(killPos) ~= "current", "and his step doesn't wait")
    game:Accept(549, 2) game:TurnIn(549)
    t.eq(OXP.Engine.GoalState(pos566, vardus), "todo", "with it done, the poster is back")
    local _, _, aliden = stepWith(OXP, "accept", 507)
    t.ok(aliden.optional == true, "#188: Lord Aliden Perenolde is optional")
    local killStep, kill507 = stepWith(OXP, "complete", 507)
    t.ok(kill507 ~= nil and not OXP.Goals.WhenHolds(killStep.when), "his manor step is passed without the quest")
    game:Accept(507, 1)
    t.ok(OXP.Goals.WhenHolds(killStep.when), "and back when you take it")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #187: the Gordunni Brutes are north of the camp")
do
    local game, OXP = newGame({ faction = "Alliance", race = "NightElf", class = "HUNTER", level = 44 })
    OXP.Engine.Load(guide(OXP, "43-45 Feralas", "Alliance").key)
    local st = stepWith(OXP, "complete", 2982)
    local brute
    for i, x in ipairs(st.goals) do
        if x[1] == "complete" and x.obj == 3 then brute = st.goals[i - 1] end
    end
    t.ok(brute and brute.y < 60, "their spot: " .. tostring(brute and brute.x) .. "," .. tostring(brute and brute.y))
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #192: the targets list goes right of a card at the screen's left edge")
do
    local game, OXP = newGame({ level = 10 })
    local card = OXP.Card.frame
    card.GetLeft = function() return 20 end
    card.GetRight = function() return 340 end
    card.GetTop = function() return 600 end
    OXP.ActionButtons.Place()
    local p = OXP.ActionButtons.box.points[1]
    t.ok(p and p[1] == "TOPLEFT" and p[4] >= 340, "beside it, not on it: " .. tostring(p and p[1]) .. " " .. tostring(p and p[4]))
    card.GetLeft = function() return 600 end
    card.GetRight = function() return 920 end
    OXP.ActionButtons.Place()
    p = OXP.ActionButtons.box.points[1]
    t.ok(p and p[1] == "TOPRIGHT" and p[4] <= 600, "room on the left: on the left as before")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

------------------------------------------------------------------------
print("-- #191: the walk west from Splintertree warns about the level 26-28 mobs by the road")
do
    local game, OXP = newGame({ faction = "Horde", race = "Scourge", class = "WARLOCK", level = 22 })
    local g = guide(OXP, "21-23 Ashenvale & Silverpine Forest", "Horde")
    local warned = false
    for _, st in ipairs(g.steps) do
        for _, x in ipairs(st) do
            if x[1] == "text" and x.text:find("Right outside Splintertree", 1, true) then warned = true end
        end
    end
    t.ok(warned, "the Va'xug step has the warning")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails

-- Languages: OpenXP's own text in the player's language.
--
-- Each language is its own small addon folder next to OpenXP (OpenXP_deDE,
-- OpenXP_ruRU, ...), set to load on demand: only the language in use is
-- loaded, so the others take no memory. Settings > Language picks one;
-- "Automatic" follows the game client's language. Hungarian and Italian have
-- no game client, so they are only used when picked; names stay as the
-- (English) client shows them.
--
-- A language folder fills OpenXP_Lang_<locale> (see tools/locale/build_languages.py):
--   ui[english]    menus, settings and messages (OXP.L)
--   texts[english] guide texts, with the game's names already in them
--   names.npc[english name]  the game's name, for target buttons, macros and tooltips
--   names.quest[id]          the game's quest title
-- Guide texts can also hold {area:id|English}, {zone:id|English} and
-- {spell:id|English}: the game fills those in (Locale.Resolve).
local ADDON, OXP = ...

local Locale = {}
OXP.Locale = Locale

-- every language OpenXP has a folder for, in the order the menu lists them
Locale.LANGUAGES = {
    { code = "enUS", name = "English" },
    { code = "deDE", name = "Deutsch" },
    { code = "frFR", name = "Français" },
    { code = "esES", name = "Español (España)" },
    { code = "esMX", name = "Español (Latinoamérica)" },
    { code = "ptBR", name = "Português (Brasil)" },
    { code = "itIT", name = "Italiano" },
    { code = "ruRU", name = "Русский" },
    { code = "koKR", name = "한국어" },
    { code = "zhCN", name = "简体中文" },
    { code = "zhTW", name = "繁體中文" },
    { code = "huHU", name = "Magyar" },
}

local pack           -- the loaded language's OpenXP_Lang_<locale> table, or nil (English)
Locale.code = "enUS"

local function clientLocale()
    local l = GetLocale and GetLocale() or "enUS"
    if l == "enGB" then l = "enUS" end
    return l
end
Locale.ClientLocale = clientLocale

-- Korean and Chinese need the client's own fonts: only on that client.
local OWN_FONT = { koKR = true, zhCN = true, zhTW = true }

--- Can `code` be shown on this client?
function Locale.CanUse(code)
    return not OWN_FONT[code] or code == clientLocale()
end

--- The language the setting asks for ("auto" follows the client).
function Locale.Wanted()
    local s = OXP.settings and OXP.settings.language
    if not s or s == "auto" or not Locale.CanUse(s) then return clientLocale() end
    return s
end

--- { {value, label}, ... } for Settings > Language.
function Locale.Choices()
    local out = { { "auto", OXP.L("Automatic (the game's language)") } }
    for _, l in ipairs(Locale.LANGUAGES) do
        if Locale.CanUse(l.code) then out[#out + 1] = { l.code, l.name } end
    end
    return out
end

--- After Settings > Language changes: the guides take the new language on a reload.
function Locale.Changed()
    if Locale.Wanted() == Locale.code then return end
    if StaticPopupDialogs and StaticPopup_Show and ReloadUI then
        StaticPopupDialogs.OPENXP_RELOAD_LANGUAGE = StaticPopupDialogs.OPENXP_RELOAD_LANGUAGE or {
            text = OXP.L("OpenXP's language changes after a reload. Reload now?"),
            button1 = OXP.L("Reload"), button2 = OXP.L("Later"),
            OnAccept = function() ReloadUI() end,
            timeout = 0, whileDead = true, hideOnEscape = true,
        }
        StaticPopup_Show("OPENXP_RELOAD_LANGUAGE")
    else
        OXP.Print(OXP.L("OpenXP's language changes after a reload: type /reload"))
    end
end

--- Is the language in use the game client's own? (Then the game's names match ours.)
function Locale.MatchesClient()
    return Locale.code == clientLocale()
end

local loadAddOn = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn

--- Load the language folder for `code` (nil: the setting). Returns true when
--- a language other than English is in use afterwards.
function Locale.Load(code)
    code = code or Locale.Wanted()
    if code == "enUS" or code == "enGB" then return false end
    local name = "OpenXP_" .. code
    local t = _G["OpenXP_Lang_" .. code]
    if not t and loadAddOn then
        local ok = pcall(loadAddOn, name)
        t = ok and _G["OpenXP_Lang_" .. code]
    end
    if type(t) ~= "table" then return false end
    pack = t
    Locale.code = code
    OXP.locale = t.ui      -- OXP.L reads it
    return true
end

function Locale.Active() return pack ~= nil end

------------------------------------------------------------------------
-- Names
------------------------------------------------------------------------

--- An NPC's name as the game shows it in this language (English in, English
--- out when there's no translation).
function Locale.Name(english)
    if not english or not pack then return english end
    local n = pack.names and pack.names.npc and pack.names.npc[english]
    return n or english
end

--- A quest's title in this language, or nil.
function Locale.Quest(id)
    if not id or not pack then return nil end
    local q = pack.names and pack.names.quest
    return q and q[id]
end

local function areaName(id)
    if C_Map and C_Map.GetAreaInfo then
        local ok, n = pcall(C_Map.GetAreaInfo, id)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
end

local function zoneName(id)
    if C_Map and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, id)
        if ok and type(info) == "table" and info.name and info.name ~= "" then return info.name end
    end
end

local gameNames = {}

--- Every name the game may show for a place a guide names in English (the
--- English, and on a non-English client its own: the flight master's,
--- the zone's and the area's). For comparing with GetZoneText,
--- GetBindLocation, TaxiNodeName and the like.
function Locale.GameNames(english)
    if not english then return {} end
    local c = gameNames[english]
    if c then return c end
    local list, seen = {}, {}
    local function add(n)
        if type(n) == "string" and n ~= "" and not seen[n] then seen[n] = true list[#list + 1] = n end
    end
    add(english)
    local names = pack and Locale.MatchesClient() and pack.names
    if names then
        add(names.place and names.place[english])
        local flights = OXP.flightData and OXP.flightData.nodes
        if flights and names.taxi then
            for id, node in pairs(flights) do
                if node.name == english or (node.name and node.name:match("^([^,]+),") == english) then
                    add(names.taxi[id])
                end
            end
        end
    end
    local complete = true
    local map = OXP.Places and OXP.Places.MAP_IDS and OXP.Places.MAP_IDS[english]
    if map then
        local n = zoneName(map)
        if n then add(n) else complete = false end
    end
    local area = OXP.placeAreas and OXP.placeAreas[english]
    if area then
        local n = areaName(area)
        if n then add(n) else complete = false end
    end
    if complete then gameNames[english] = list end
    return list
end

------------------------------------------------------------------------
-- Guide text
------------------------------------------------------------------------

local function spellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, id)
        if ok and n then return n end
    end
    if GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, id)
        if ok and n then return n end
    end
end

local function itemName(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if get then
        local ok, n = pcall(get, id)
        if ok and n then return n end
    end
end

-- the game knows these in every language: use its name, so it matches what
-- you see (an English client gets the English name back)
local RESOLVERS = {
    area = areaName, zone = zoneName, map = zoneName, spell = spellName,
    quest = function(id) return OXP.QuestDB and OXP.QuestDB.QuestName and OXP.QuestDB.QuestName(id) end,
    item = itemName,
}

--- Fill in the {kind:id|English} (and bare {kind:id}) names in a text.
function Locale.Resolve(s)
    if type(s) ~= "string" or not s:find("{", 1, true) then return s end
    return (s:gsub("{(%a+):(%d+)|?([^}]*)}", function(kind, id, english)
        local f = RESOLVERS[kind]
        local n = f and f(tonumber(id))
        if n and n:sub(1, 1) ~= "#" then return n end
        if english ~= "" then return english end
    end))
end

--- A guide text in the language in use (the {kind:id} names are filled in
--- when it is shown: Locale.Show).
function Locale.Text(s)
    if type(s) ~= "string" or s == "" or not pack then return s end
    return (pack.texts and pack.texts[s]) or s
end

local shown = {}

--- A text ready to show: in the language in use, names filled in. Kept once
--- every name is in (the game can know an item's name only a moment later).
function Locale.Show(s)
    if type(s) ~= "string" or s == "" then return s end
    local c = shown[s]
    if c then return c end
    local out = Locale.Resolve(Locale.Text(s))
    if not out:find("{%a+:%d+") then shown[s] = out end
    return out
end

--- Put the language into every loaded guide: texts, and the names the target
--- buttons, macros and tooltips look for. The English stays in textEn / nameEn.
function Locale.ApplyToGuides()
    if not (OXP.Registry and OXP.Registry.All) then return end
    for _, g in ipairs(OXP.Registry.All()) do
        for _, step in ipairs(g.steps or {}) do
            for _, goal in ipairs(step.goals or step) do -- guide data: a step is its list of goals
                if goal.text then
                    local t = Locale.Text(goal.text)
                    if t ~= goal.text then goal.textEn, goal.text = goal.text, t end
                end
                if goal.name and (goal[1] == "target" or goal[1] == "mob") then
                    local n = Locale.Name(goal.name)
                    if n ~= goal.name then goal.nameEn, goal.name = goal.name, n end
                end
            end
        end
    end
end

-- The client's language loads at once, so the card and windows OpenXP builds
-- while it loads are in it. Settings > Language is only known once the saved
-- variables are in (ADDON_LOADED): a different pick loads then, and
-- LANGUAGE_CHANGED tells the windows to relabel (OXP.Relabel).
Locale.Load(clientLocale())

OXP.OnLoaded(function()
    local want = Locale.Wanted()
    if want ~= Locale.code then
        if want == "enUS" then
            pack, OXP.locale, Locale.code = nil, nil, "enUS"
        else
            Locale.Load(want)
        end
        OXP.Send("LANGUAGE_CHANGED", Locale.code)
    end
    if pack then Locale.ApplyToGuides() end
end)

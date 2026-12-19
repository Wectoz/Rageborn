local ADDON, ns = ...

-- Rageborn: which action buttons cast which spell. Buttons are found by name (one pattern
-- per bar addon) and read when the bars change, never per frame. The controller buttons are
-- also looked at a few times a second (Bars.WATCH): they change with no event of the game's.
local U = ns.U

local Bars = {}
ns.Bars = Bars

-- { addon, button name, buttons [, bars] }. A bar addon that isn't installed has no such
-- globals and costs a few failed lookups; a new bar addon is one new line.
Bars.PATTERNS = {
    { "Blizzard", "ActionButton%d", 12 },
    { "Blizzard", "MultiBarBottomLeftButton%d", 12 },
    { "Blizzard", "MultiBarBottomRightButton%d", 12 },
    { "Blizzard", "MultiBarRightButton%d", 12 },
    { "Blizzard", "MultiBarLeftButton%d", 12 },
    { "Blizzard", "MultiBar5Button%d", 12 },
    { "Blizzard", "MultiBar6Button%d", 12 },
    { "Blizzard", "MultiBar7Button%d", 12 },
    { "EllesmereUIActionBars", "EABButton%d", 180 },     -- named after the action slot
    { "Dominos", "DominosActionButton%d", 180 },
    { "Bartender4", "BT4Button%d", 180 },
    { "ElvUI", "ElvUI_Bar%dButton%d", 12, 15 },
}
-- The game's own controller bars (its Gamepad UI, Blizzard_GamepadActionBars): four bars of eight,
-- one per trigger, in .action like the other bars of the game.
Bars.PAD = "GamepadMainActionBarFramePageUnit"
Bars.PAD_BARS = { "TopCenteredAnchorTopBar", "LeftCenteredAnchorLeftBar", "RightCenteredAnchorRightBar",
                  "BottomCenteredAnchorBottomBar" }
for _, bar in ipairs(Bars.PAD_BARS) do
    table.insert(Bars.PATTERNS, { "Blizzard", Bars.PAD .. bar .. "ActionButton%d", 8 })
end
-- The stance bar of the game and of the bar addons that make their own. Its buttons hold no
-- action slot: the game names the stance of each by its place on the bar.
Bars.STANCE_PATTERNS = { "StanceButton%d", "BT4StanceButton%d", "ElvUI_StanceBarButton%d" }
-- Bars whose buttons have no fixed names (ConsolePort's controller bar names them after the
-- binding) are found through LibActionButton, which keeps a list of every button it made.
-- That also covers Bartender4 and ElvUI (its own copy), and any other bar built on it.
Bars.LIBRARIES = { "LibActionButton-1.0", "LibActionButton-1.0-ElvUI" }

local found = {}            -- { button, spell = name shown, macro = { [name] = true } }
local allButtons = {}       -- every bar button there is, whatever it holds
local standing = {}         -- found's entries for Controller Forever's own buttons (below)
local standingSign = ""
local listeners = {}
local pending, queued = false, false

-- The commands that cast: true, or "list" where spells come separated by commas. The English
-- ones always work; the client's own words for them (/wirken, /lancer ...) are read from the game.
local CASTS = { ["/cast"] = true, ["/use"] = true, ["/castsequence"] = "list", ["/castrandom"] = "list", ["/userandom"] = "list" }
local OWN_WORDS = { CAST = true, USE = true, CASTSEQUENCE = "list", CASTRANDOM = "list", USERANDOM = "list" }
local translated = false

-- ASCII letters to lower case; other bytes (accented letters) are left as they are.
local function lower(s) return (s:gsub("%u", string.lower)) end

-- The spell names a macro can cast, lower-cased, in order, each once.
-- Handles [conditions], alternatives split by ";", "(Rank N)", the "!" prefix and
-- /castsequence lists with their reset= part. Slot numbers ("/use 13") are not spells.
function Bars.MacroSpells(body)
    local names, seen = {}, {}
    if type(body) ~= "string" then return names end
    local function add(name)
        name = name:gsub("%b[]", "")            -- any conditions
        name = name:gsub("%(.-%)%s*$", "")      -- (Rank 3)
        name = name:match("^%s*!?%s*(.-)%s*$")  -- "!" toggle prefix, outer spaces
        if name == "" or name:match("^%d+$") or lower(name) == "null" then return end
        name = lower(name)
        if not seen[name] then seen[name] = true; names[#names + 1] = name end
    end
    if not translated and SLASH_CAST1 then
        translated = true
        for word, kind in pairs(OWN_WORDS) do
            local i = 1
            while type(_G["SLASH_" .. word .. i]) == "string" do
                CASTS[lower(_G["SLASH_" .. word .. i])] = kind
                i = i + 1
            end
        end
    end
    for line in body:gmatch("[^\r\n]+") do
        local cmd, rest = line:match("^%s*(/[^%s%[]+)%s*(.*)$")      -- "/cast[stance:1] X" too
        cmd = cmd and lower(cmd)
        if CASTS[cmd] then
            for part in rest:gmatch("[^;]+") do
                if CASTS[cmd] == "list" then
                    part = part:gsub("%b[]", ""):gsub("reset=%S+", "")
                    for name in part:gmatch("[^,]+") do add(name) end
                else
                    add(part)
                end
            end
        end
    end
    return names
end

----------------------------------------------------------------------
-- Reading the bars
----------------------------------------------------------------------
local function spellName(id)
    local name = U.SpellName(id)
    return type(name) == "string" and lower(name) or nil
end

-- The action slot a button shows now: Blizzard's template (EllesmereUI and Dominos use it)
-- keeps it in .action, LibActionButton (Bartender4, ElvUI, ConsolePort) in ._state_action.
-- A LibActionButton button can hold a spell of its own instead of a slot (_state_type "spell").
local function slotOf(button)
    local slot = U.Clean(button.action)
    local kind = U.Clean(button._state_type)
    if type(kind) ~= "string" then kind = nil end
    if type(slot) ~= "number" and (kind == nil or kind == "action") then slot = U.Clean(button._state_action) end
    if type(slot) ~= "number" then slot = tonumber((U.Call(button.GetAttribute, button, "action"))) end
    return slot
end

-- The spell a slot shows, and for a macro the set of spells its text names.
local function read(slot)
    local kind, id, subType = U.Call(GetActionInfo, slot)
    if kind == "spell" then return spellName(id) end
    if kind ~= "macro" then return nil end
    -- A macro that shows a spell is reported as that spell, not as the macro: the macro is
    -- then found by the name on the button.
    local macro, shown = id
    if subType == "spell" then
        macro, shown = U.Call(GetActionText, slot), id
    else
        shown = U.Call(GetMacroSpell, id)
    end
    local names = {}
    for _, name in ipairs(Bars.MacroSpells((U.Call(GetMacroBody, macro)))) do names[name] = true end
    return spellName(shown), names
end

local function scan()
    found, allButtons = {}, {}
    local seen = {}
    local function add(button)
        if type(button) ~= "table" or seen[button] then return end
        seen[button] = true
        allButtons[#allButtons + 1] = button
        local slot = slotOf(button)
        local spell, macro
        if slot then spell, macro = read(slot)
        elseif U.Clean(button._state_type) == "spell" then spell = spellName(U.Clean(button._state_action)) end
        if spell or macro then found[#found + 1] = { button = button, spell = spell, macro = macro } end
    end
    for _, p in ipairs(Bars.PATTERNS) do
        for bar = 1, p[4] or 1 do
            for i = 1, p[3] do add(_G[p[4] and p[2]:format(bar, i) or p[2]:format(i)]) end
        end
    end
    for _, pattern in ipairs(Bars.STANCE_PATTERNS) do
        for i = 1, 10 do
            local button = _G[pattern:format(i)]
            if type(button) == "table" and not seen[button] then
                seen[button] = true
                allButtons[#allButtons + 1] = button
                local spell = spellName(select(4, U.Call(GetShapeshiftFormInfo, i)))
                if spell then found[#found + 1] = { button = button, spell = spell } end
            end
        end
    end
    for _, name in ipairs(Bars.LIBRARIES) do
        local lib = type(LibStub) == "table" and U.Call(LibStub.GetLibrary, LibStub, name, true)
        local all = type(lib) == "table" and U.Call(lib.GetAllButtons, lib)
        if type(all) == "table" then
            -- in a fixed order, so the same bars light the same way every time
            local list = {}
            for button in pairs(all) do if type(button) == "table" and not seen[button] then list[#list + 1] = button end end
            table.sort(list, function(a, b) return tostring((U.Call(a.GetName, a))) < tostring((U.Call(b.GetName, b))) end)
            for _, button in ipairs(list) do add(button) end
        end
    end
end

----------------------------------------------------------------------
-- Controller Forever
----------------------------------------------------------------------
-- Controller Forever draws buttons of its own over the game's controller bars and leaves the
-- game's there but invisible, so a glow on those shows nothing. PadDisplay.frameFor(gameButton)
-- names its button standing in for one of the game's (nil while the game's own are on screen).
-- In its compact layout one button shows whichever trigger's set is held, so its buttons are read
-- by what they show (its .action: { actionType = "spell", spellID } or { actionType = "macro",
-- macroName, macroText }), not by the game's button under them, and read again a few times a
-- second: holding a trigger changes them with no event of the game's.
local function padDisplay()
    local cf = type(ControllerForever) == "table" and ControllerForever or nil
    local pd = cf and cf.PadDisplay
    if type(pd) == "table" and type(pd.frameFor) == "function" then return pd end
end

-- What one of its buttons shows now: the spell's name, and a macro's spells; nil for nothing.
local function shows(own)
    if not U.Call(own.IsVisible, own) then return nil end
    local action = own.action
    if type(action) ~= "table" then return nil end
    local id, text = U.Clean(action.spellID), U.Clean(action.macroText)
    if action.actionType == "spell" and id then return spellName(id) end
    if action.actionType ~= "macro" or type(text) ~= "string" then return nil end
    local names = {}
    for _, name in ipairs(Bars.MacroSpells(text)) do names[name] = true end
    local shown = U.Clean(action.macroName)
    shown = type(shown) == "string" and U.Call(GetMacroSpell, shown)
    return shown and spellName(shown), names
end

-- Reads Controller Forever's buttons; true when what they show has changed since the last read.
local function readStanding()
    local list, parts, seen = {}, {}, {}
    local pd = padDisplay()
    if pd then
        for _, bar in ipairs(Bars.PAD_BARS) do
            for i = 1, 8 do
                local native = _G[Bars.PAD .. bar .. "ActionButton" .. i]
                local ok, own = false, nil
                if native then ok, own = pcall(pd.frameFor, native) end
                if ok and type(own) == "table" and not seen[own] then
                    seen[own] = true
                    local spell, macro = shows(own)
                    list[#list + 1] = { button = own, spell = spell, macro = macro }
                    local names = {}
                    for name in pairs(macro or {}) do names[#names + 1] = name end
                    table.sort(names)
                    parts[#parts + 1] = tostring(own) .. "=" .. tostring(spell) .. ":" .. table.concat(names, ",")
                end
            end
        end
    end
    standing = list
    local sign = table.concat(parts, ";")
    local changed = sign ~= standingSign
    standingSign = sign
    return changed
end

-- The buttons that cast the spell: matched by name, so any rank on the bar counts.
function Bars:ButtonsFor(spellID)
    local list, name = {}, spellName(spellID)
    if not name then return list end
    local every = ns.DB:Profile().glowEveryMacroSpell
    for _, entries in ipairs({ found, standing }) do
        for _, e in ipairs(entries) do
            if e.spell == name or (every and e.macro and e.macro[name]) then list[#list + 1] = e.button end
        end
    end
    return list
end

-- Every bar button, with a spell on it or not: a stance swap in a fight can put one there.
-- Controller Forever's own buttons are listed too, so their glows are made ahead.
function Bars:Buttons()
    if #standing == 0 then return allButtons end
    local list = {}
    for _, b in ipairs(allButtons) do list[#list + 1] = b end
    for _, e in ipairs(standing) do list[#list + 1] = e.button end
    return list
end

function Bars:OnRescan(fn) listeners[#listeners + 1] = fn end

-- How often the controller buttons are read again (seconds).
Bars.WATCH = 0.1

-- The slots the game's controller bars show: their pages turn with no event we hear.
local padSign = ""
local function padChanged()
    local parts = {}
    for _, bar in ipairs(Bars.PAD_BARS) do
        for i = 1, 8 do
            local native = _G[Bars.PAD .. bar .. "ActionButton" .. i]
            if native then parts[#parts + 1] = tostring(slotOf(native)) end
        end
    end
    local sign = table.concat(parts, ",")
    local changed = sign ~= padSign
    padSign = sign
    return changed and sign ~= ""
end

-- In a fight too (a stance swap turns the bar's page), and once more after it. Should the game
-- refuse the reads there, the scan comes back empty and the map from before the fight stands.
function Bars:Rescan()
    local was, wasAll = found, allButtons
    pending = InCombatLockdown() and true or false
    scan()
    readStanding()
    padChanged()
    if pending and #found == 0 and #standing == 0 then found, allButtons = was, wasAll return end
    for _, fn in ipairs(listeners) do fn() end
end

function Bars:Start()
    local frame = CreateFrame("Frame")
    for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "UPDATE_MACROS",
                             "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "SPELLS_CHANGED" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    frame:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if pending then Bars:Rescan() end
        elseif not queued then          -- these come in bursts: one scan for all of them
            queued = true
            C_Timer.After(0.2, function() queued = false; Bars:Rescan() end)
        end
    end)
    -- The controller buttons, a few reads a second: a page turned on the game's controller bars
    -- is a rescan; a change on Controller Forever's tells the listeners as a rescan does. In a
    -- fight too: nothing of the game's is changed for it, only read.
    local since = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        since = since + (elapsed or 0)
        if since < Bars.WATCH then return end
        since = 0
        if padChanged() then
            Bars:Rescan()
        elseif (padDisplay() or #standing > 0) and readStanding() then
            for _, fn in ipairs(listeners) do fn() end
        end
    end)
    Bars:Rescan()
end

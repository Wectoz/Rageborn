-- lua5.1 tools/move_mock.lua : where move mode puts its labels for the standard preset, one
-- line per label, for tools/move_mock.py. Runs the addon's own code on the tests' fake client.
dofile("tests/stub.lua")
local Layout = dofile("tests/layout.lua")
local made = {}
CreateFrame = function(kind, name, parent) local w = Layout.widget(kind, parent); made[#made + 1] = w; return w end
InCombatLockdown = function() return false end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
local SW, SH = 1371, 771        -- a 1080p screen in the game's units: 1.4 pixels each
Layout.screen(SW, SH)
UIParent.GetCenter = function() return SW / 2, SH / 2 end
UIParent.GetEffectiveScale = function() return 1 end
UIParent.GetWidth = function() return SW end
UIParent.GetHeight = function() return SH end
StaticPopupDialogs = {}
local NAMES = { overpower = "Overpower", revenge = "Revenge", execute = "Execute", victoryRush = "Victory Rush",
                battleShout = "Battle Shout", shieldWall = "Shield Wall", lastStand = "Last Stand", fearBreak = "Berserker Rage",
                recklessness = "Recklessness", deathWish = "Death Wish" }
local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Options.lua"}) do Stub.load(f, ns) end
ns.Say = function() end
ns.Detect = setmetatable({ IsKnown = function() return true end, InCombat = function() return false end },
    { __index = function() return function() end end })
local name = ns.Alerts.Name
ns.Alerts.Name = function(self, key) return NAMES[key] or name(self, key) end
ns.Alerts:Start()
RagebornDB = nil; ns.DB:Init("Bob-Realm"); ns.DB:ApplyPreset("standard"); ns.Engine:Reset()
-- a label is as wide as its name: about 6.4 a letter in the window's 12 px text
local frame = CreateFrame
CreateFrame = function(kind, n, parent)
    local w = frame(kind, n, parent)
    local plain = w.CreateFontString
    function w.CreateFontString(self, ...)
        local fs = plain(self, ...)
        fs.GetUnboundedStringWidth = function() local t = fs.calls.SetText; return t and #tostring(t[1]) * 6.4 or 0 end
        return fs
    end
    return w
end
ns.Mover:Toggle(true)
for _, w in ipairs(made) do
    if type(rawget(w, "key")) == "string" and type(rawget(w, "dy")) == "number" and w.shown then
        local x, y = w:GetCenter()
        local o = ns.DB:Alert(w.key)
        local ax, ay = ns.Alerts:At(w.key)
        print(table.concat({ w.key, w.gems and "gems" or "alert", w.name, x - SW / 2, y - SH / 2, w.w, w.dy, ax, ay,
                             ns.Styles.Resolve(o.style), o.size, o.side or "both" }, "\t"))
    end
end

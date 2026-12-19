local ADDON, ns = ...

-- Rageborn: start-up. Modules are optional here so the addon loads while it is being built.
local L = ns.L
local isWarrior = select(2, UnitClass("player")) == "WARRIOR"

local function say(text) print("|cffc69b6dRageborn|r: " .. text) end
ns.Say = say

local COMMANDS = {
    test = function()
        if not ns.Engine then return end
        if ns.Mover and ns.Mover:IsOn() then say(L.MOVE_BUSY) return end       -- move mode shows the alerts itself
        ns.Engine:Test(not ns.Engine:IsTesting())
    end,
    move = function()
        if not ns.Mover then return end
        if InCombatLockdown() and not ns.Mover:IsOn() then say(L.ERR_IN_COMBAT) return end     -- as the settings window has it
        local why = ns.Mover:Toggle(not ns.Mover:IsOn())
        if why then say(why) end
    end,
    reset = function()
        if InCombatLockdown() then say(L.ERR_IN_COMBAT) return end      -- as the settings window has it
        if not ns.DB then return end
        -- asked first, as the settings window does: the profile may be shared by several characters
        if not (StaticPopupDialogs and StaticPopup_Show) then ns.DB:Reset() return end
        StaticPopupDialogs.RAGEBORN_RESET = StaticPopupDialogs.RAGEBORN_RESET or {
            text = "%s", button1 = L.OPT_RESET, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
            -- asked: the profile the question named. Another one is in use by now (the settings
            -- window, a talent change): nothing is reset.
            OnAccept = function(_, asked)
                if InCombatLockdown() then say(L.ERR_IN_COMBAT) return end
                if asked ~= ns.DB:Current() then say(L.RESET_OTHER_PROFILE) return end
                ns.DB:Reset()
            end,
        }
        local name = ns.DB:Current()
        StaticPopup_Show("RAGEBORN_RESET", L.OPT_RESET_ASK:format(name), nil, name)
    end,
    -- /rb status : what the game lets the addon read right now, and what failed
    status = function()
        say(L.STATUS_HEAD)
        for _, row in ipairs(ns.Detect.Status()) do
            print("  " .. (L["STATUS_" .. row[1]]) .. ": " .. L["STATUS_IS_" .. row[2]])
        end
        local n = 0
        for err in pairs(ns.Engine.errors) do n = n + 1; print("  " .. L.STATUS_ERROR .. " " .. err) end
        if n == 0 then print("  " .. L.STATUS_NO_ERRORS) end
    end,
    -- /rb ready : the raid-ready check now, whatever its settings: flask, elixirs, food, weapon stones
    ready = function() if ns.Ready then ns.Ready:Run(true) end end,
    -- /rb sounds : all sounds on or off
    sounds = function()
        local p = ns.DB:Profile()
        p.sounds = not p.sounds
        say(p.sounds and L.SOUNDS_ON or L.SOUNDS_OFF)
    end,
    -- /rb crit <sound> : the sound of a critical hit; without a sound, lists them
    crit = function(arg)
        local s = ns.Sounds.Find(arg)
        if not s then
            local keys = {}
            for _, o in ipairs(ns.Sounds.LIST) do if not o.class then keys[#keys + 1] = o.key end end   -- combat and class sounds: by name, or in the settings
            say(L.CRIT_USAGE .. " " .. table.concat(keys, ", "))
            return
        end
        ns.DB:Profile().critSound = s.key
        ns.Sounds.Try(s.key, ns.DB:Profile().critChannel)      -- on its own channel, as a crit plays it
        say(L.CRIT_SET .. " " .. s.label)
    end,
    -- /rb dummy [stop | next | <alert>] : a staged fight, one alert at a time (Dummy.lua)
    dummy = function(arg) if ns.Dummy then ns.Dummy:Command(arg) end end,
}

SLASH_RAGEBORN1, SLASH_RAGEBORN2 = "/rb", "/rageborn"
SlashCmdList.RAGEBORN = function(msg)
    if not isWarrior then say(L.NOT_A_WARRIOR) return end
    local name, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    local cmd = COMMANDS[name:lower()]
    if cmd then cmd(arg) elseif ns.Options then ns.Options:Toggle() end
end

function Rageborn_OnCompartmentClick()
    SlashCmdList.RAGEBORN("")
end

if not isWarrior then return end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        if ns.DB then ns.DB:Init(UnitName("player") .. "-" .. GetRealmName()) end
    else
        if ns.BETA then say(L.BETA_LOGIN:format(ns.VERSION))
        elseif ns.DB and ns.DB.fresh then say(L.FIRST_LOGIN) end
        for _, key in ipairs({ "Engine", "Alerts", "Sounds", "Bars", "Glow", "Options", "Minimap", "Ready" }) do
            if ns[key] and ns[key].Start then ns[key]:Start() end
        end
    end
end)

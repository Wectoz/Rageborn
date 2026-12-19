local ADDON, ns = ...

-- Rageborn: helpers for values the client may hide ("secret") and for plain tables.
local U = {}
ns.U = U

function U.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end

-- v, or nil when the client hides it. Everything read from the game passes through here
-- before it is compared or used in arithmetic.
function U.Clean(v)
    if U.IsSecret(v) then return nil end
    return v
end

-- No table is made: this runs for every read of the game, many times a second.
local function clean(n, v, ...)
    if n == 0 then return end
    if U.IsSecret(v) then v = nil end
    if n == 1 then return v end
    return v, clean(n - 1, ...)
end
local function cleanAll(ok, ...)
    if not ok then return end
    return clean(select("#", ...), ...)
end

-- Calls fn safely: nothing on error, secret results turned into nil.
function U.Call(fn, ...)
    if type(fn) ~= "function" then return end
    return cleanAll(pcall(fn, ...))
end

-- The version from the TOC. A version with "beta" in it is a test version: the addon then says
-- so in its window and once at login, and stops by itself when the version no longer does.
ns.VERSION = U.Call(C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata, ADDON, "Version") or ""
ns.BETA = ns.VERSION:lower():find("beta", 1, true) ~= nil

-- Registers an event on a frame; unit: only for that unit, where the client can. Not every
-- client has every event, and a refusal comes as an error or as a plain false.
function U.Listen(frame, event, unit)
    if unit then
        local ok, did = pcall(frame.RegisterUnitEvent, frame, event, unit)
        if ok and did ~= false then return end
    end
    pcall(frame.RegisterEvent, frame, event)
end

-- A frame of ours inside one of the game's (an action button, the minimap): made with no
-- parent, then put in it. The game's controller interface hooks CreateFrame and, for a frame
-- made inside one of its open panels, reads that panel's buttons again there and then, as
-- us (Blizzard_GamepadSmartNavigation, SetupFrameHooks). Earlier builds kept what they noted
-- then as ours and blocked their own next step; build 1.60.1.71542 refuses the read in a
-- fight instead ("Interface action failed because of an AddOn"). A frame made with no parent
-- is none of that hook's business. SetParent gives it what CreateFrame gives a child: the
-- parent's layer, a level over it, shown and hidden with it.
function U.MakeIn(parent, kind)
    local f = CreateFrame(kind or "Frame")
    f:SetParent(parent)
    return f
end

-- A spell's name and icon, with the calls each client has.
function U.SpellName(id)
    if not id then return nil end
    return U.Call(C_Spell and C_Spell.GetSpellName, id) or (U.Call(GetSpellInfo, id))
end
function U.SpellTexture(id)
    if not id then return nil end
    return U.Call(C_Spell and C_Spell.GetSpellTexture, id) or U.Call(GetSpellTexture, id)
end

function U.DeepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = U.DeepCopy(v) end
    return c
end

-- Fills what dst lacks from defaults; never overwrites a value the player already has, unless
-- it is of another type than its default: such a value can only break what reads it.
function U.DeepMerge(dst, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            U.DeepMerge(dst[k], v)
        elseif dst[k] == nil or type(dst[k]) ~= type(v) then     -- missing, or damaged (a text where a number belongs)
            dst[k] = v
        end
    end
    return dst
end

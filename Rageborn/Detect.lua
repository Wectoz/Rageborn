local ADDON, ns = ...

-- Rageborn: everything read from the game. Each function returns plain values or nil:
-- never a secret value, never an error. In combat the client hides some answers; nil means
-- "can't tell right now", and the engine keeps its last answer.
-- Written against the calls other Forever addons use; docs/probe-results.md confirms them.
local U = ns.U
local Call, Clean = U.Call, U.Clean

local Detect = {}
ns.Detect = Detect

local GCD = 1.5

function Detect.IsKnown(spellID)
    return Call(IsPlayerSpell, spellID) == true or Call(IsSpellKnown, spellID) == true
end

-- usable, lacksRage. usable nil = unreadable.
function Detect.Usable(spellID)
    local usable, noPower = Call(C_Spell and C_Spell.IsSpellUsable, spellID)
    if type(usable) ~= "boolean" then return nil, nil end
    return usable, noPower == true
end

-- When you last cast each spell: in a fight the client hides cooldowns from addons
-- (docs/probe-results.md), so there the time left is reckoned from the cast.
local castAt = {}
function Detect.NoteCast(spellID, now) castAt[spellID] = now end

-- Seconds until the spell is off cooldown; 0 when ready (the global cooldown counts as ready).
function Detect.CooldownLeft(spellID)
    local info = Call(C_Spell and C_Spell.GetSpellCooldown, spellID)
    local start, duration = type(info) == "table" and Clean(info.startTime), type(info) == "table" and Clean(info.duration)
    if type(start) ~= "number" or type(duration) ~= "number" then
        -- shortcut: hidden, so cast time + the spell's base cooldown; a cast before this login, or a
        -- cooldown the client won't name, counts as ready. Upgrade if a readable cooldown call turns up.
        local base, at = Call(GetSpellBaseCooldown, spellID), castAt[spellID]
        if type(base) ~= "number" or not at then return 0 end
        return math.max(0, at + base / 1000 - GetTime())
    end
    if duration <= GCD then return 0 end
    return math.max(0, start + duration - GetTime())
end

-- Health in percent. Raw health is hidden in combat; the percent on a 0-100 scale is not.
function Detect.HealthPct(unit)
    if Call(UnitExists, unit) ~= true then return nil end
    local hp, max = Call(UnitHealth, unit), Call(UnitHealthMax, unit)
    if type(hp) == "number" and type(max) == "number" and max > 0 then return hp / max * 100 end
    local scale = CurveConstants and CurveConstants.ScaleTo100
    if UnitHealthPercent and scale then
        local pct = Call(UnitHealthPercent, unit, false, scale)
        if type(pct) == "number" then return pct end
    end
    return nil
end

-- An opacity for a frame: 1 while the unit's health is under `threshold` percent, 0 above it.
-- In a fight health is hidden from addon code, but the client will work a curve out itself and
-- hand over the answer; that answer is hidden too and is good only for SetAlpha. nil when the
-- client has no such call.
local healthCurves = {}
function Detect.HealthAlpha(unit, threshold)
    local curve = healthCurves[threshold]
    if not curve then
        local ok
        ok, curve = pcall(function()
            local c = C_CurveUtil.CreateCurve()
            c:SetType(Enum.LuaCurveType.Step)
            c:AddPoint(0, 1)
            c:AddPoint(threshold / 100, 0)
            return c
        end)
        if not ok then return nil end
        healthCurves[threshold] = curve
    end
    local ok, alpha = pcall(UnitHealthPercent, unit, true, curve)
    if ok then return alpha end
    return nil
end

-- expirationTime, duration, stacks (nil when hidden or none) of the first of these buffs on the player.
-- names (lower case, optional) find it by name when its ID isn't one of these.
-- nil = you don't have it; false = the client hid the answer (can't tell).
function Detect.PlayerBuff(spellIDs, names)
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    local hidden = false
    local function times(aura)
        local expires, duration = Clean(aura.expirationTime), Clean(aura.duration)
        local stacks = Clean(aura.applications)
        if type(expires) == "number" then return expires, duration, type(stacks) == "number" and stacks or nil end
        hidden = true
    end
    for _, id in ipairs(spellIDs) do
        local ok, aura = pcall(get, id)         -- not Call: a refusal is "can't tell", not "not there"
        if not ok or U.IsSecret(aura) then hidden = true
        elseif type(aura) == "table" and times(aura) then return times(aura) end
    end
    for i = 1, names and 40 or 0 do
        local aura = Call(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if type(aura) ~= "table" then break end
        local name = Clean(aura.name)
        if type(name) == "string" then
            for _, want in ipairs(names) do
                if name:lower() == want and times(aura) then return times(aura) end
            end
        else
            hidden = true
        end
    end
    if hidden then return false end
    return nil
end

-- stacks, expirationTime of the first of these debuffs on the target.
-- false = the target's debuffs were all read and none of these is there; nil = can't tell
-- (no target, the call failed, or a debuff whose spell is hidden could be the one).
function Detect.TargetDebuff(spellIDs)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if Call(UnitExists, "target") ~= true then return nil end
    local want = {}
    for _, id in ipairs(spellIDs) do want[id] = true end
    local hidden = false
    for i = 1, 40 do
        local ok, aura = pcall(get, "target", i, "HARMFUL")    -- not Call: a failure is not the list's end
        if not ok or U.IsSecret(aura) then return nil end
        if type(aura) ~= "table" then
            if hidden then return nil end
            return false
        end
        local id = Clean(aura.spellId)
        if type(id) ~= "number" then
            hidden = true
        elseif want[id] then
            local stacks, expires = Clean(aura.applications), Clean(aura.expirationTime)
            return type(stacks) == "number" and stacks or 0, type(expires) == "number" and expires or nil
        end
    end
    if hidden then return nil end
    return false
end

-- Your target is something alive you can attack.
function Detect.TargetEnemy()
    return Call(UnitCanAttack, "player", "target") == true and Call(UnitIsDead, "target") == false
end

-- true when your target is an enemy in combat that is on another friendly player: you lost
-- it. false when it is on you, on nobody or on a pet; nil when that can't be read.
function Detect.TargetLost()
    if Call(UnitCanAttack, "player", "target") ~= true or Call(UnitAffectingCombat, "target") ~= true then return false end
    local on = "targettarget"
    local exists, me = Call(UnitExists, on), Call(UnitIsUnit, on, "player")
    if type(exists) ~= "boolean" or (exists and type(me) ~= "boolean") then return nil end
    if not exists or me then return false end
    local player, friend = Call(UnitIsPlayer, on), Call(UnitIsFriend, "player", on)
    if type(player) ~= "boolean" or type(friend) ~= "boolean" then return nil end
    return player and friend
end

-- Rage, 0-100; nil when it can't be read.
function Detect.Rage()
    local RAGE = 1
    local rage = Call(UnitPower, "player", RAGE)
    if type(rage) == "number" then return rage end
    local scale = CurveConstants and CurveConstants.ScaleTo100
    if UnitPowerPercent and scale then
        local pct = Call(UnitPowerPercent, "player", RAGE, false, scale)
        if type(pct) == "number" then return pct end
    end
    return nil
end

function Detect.Stance()
    local form = Call(GetShapeshiftForm)
    if form == 1 or form == 2 or form == 3 then return form end
    return nil
end

function Detect.TargetCasting()
    return Call(UnitCastingInfo, "target") ~= nil or Call(UnitChannelInfo, "target") ~= nil
end

function Detect.HasShield()
    local item = Call(GetInventoryItemID, "player", 17)
    if not item then return false end
    local _, _, _, equipLoc = Call(C_Item and C_Item.GetItemInfoInstant, item)
    return equipLoc == "INVTYPE_SHIELD"
end

-- What is wrong with the player now, as a set: the game's loss-of-control kinds (STUN, ROOT,
-- FEAR, SAP, INCAPACITATE, CHARM, SILENCE ...), SNARE when you run slower than normal, POISON and DISEASE from
-- your debuffs. Whatever can't be read is simply absent.
function Detect.Afflictions()
    local set = {}
    local LoC = C_LossOfControl
    for i = 1, Call(LoC and LoC.GetActiveLossOfControlDataCount) or 0 do
        local data = Call(LoC.GetActiveLossOfControlData, i)
        local kind = type(data) == "table" and Clean(data.locType)
        if type(kind) == "string" then set[kind:match("^(.+)_MECHANIC$") or kind] = true end
    end
    local _, run = Call(GetUnitSpeed, "player")
    if type(run) == "number" and run > 0 and run < (BASE_MOVEMENT_SPEED or 7) then set.SNARE = true end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    for i = 1, 40 do
        local aura = Call(get, "player", i, "HARMFUL")
        if type(aura) ~= "table" then break end
        local kind = Clean(aura.dispelName)
        if kind == "Poison" or kind == "Disease" or kind == "Curse" then set[kind:upper()] = true end
    end
    return set
end

-- Enemies in combat near you, counted from their nameplates; nil when that can't be read.
-- Counts only what has a nameplate on screen, whoever it is fighting.
function Detect.Enemies()
    local plates = Call(C_NamePlate and C_NamePlate.GetNamePlates)
    if type(plates) ~= "table" then return nil end
    local n = 0
    for _, plate in ipairs(plates) do
        local unit = Call(function() return plate.namePlateUnitToken end)     -- a restricted plate may refuse the read
        if unit and Call(UnitCanAttack, "player", unit) == true and Call(UnitAffectingCombat, unit) ~= false    -- hidden counts: a fight is on
            and Call(UnitIsDead, unit) ~= true then
            n = n + 1
        end
    end
    return n
end

function Detect.IsQueued(spellID)
    return Call(C_Spell and C_Spell.IsCurrentSpell, spellID) == true
end

function Detect.InCombat()
    return Call(InCombatLockdown) == true or Call(UnitAffectingCombat, "player") == true
end

-- Resting, mounted or dead: no reminders
function Detect.Quiet()
    return Call(IsResting) == true or Call(IsMounted) == true or Call(UnitIsDeadOrGhost, "player") == true
end

-- The talent tree with the most points: "arms" | "fury" | "prot"; nil when it can't be read
-- or two trees lead together. GetTalentTabInfo has two shapes: name first with the points
-- third, or an id first with the points fifth. Failing both, the ranks of the tree's talents.
local SPECS = { "arms", "fury", "prot" }
local function specFromTabs()
    local best, most = nil, 0
    for tab = 1, 3 do
        local first, _, third, _, fifth = Call(GetTalentTabInfo, tab)
        local points
        if type(first) == "number" then points = fifth else points = third end
        if type(points) ~= "number" then
            local count = Call(GetNumTalents, tab)
            if type(count) ~= "number" or count < 1 then return nil end
            points = 0
            for i = 1, count do
                local _, _, _, _, rank = Call(GetTalentInfo, tab, i)
                if type(rank) ~= "number" then return nil end
                points = points + rank
            end
        end
        if points > most then best, most = SPECS[tab], points elseif points == most then best = nil end
    end
    return best
end

-- Forever has no talent tabs: there the spec is the tree with the most of its key talents and
-- abilities known (Mortal Strike, Sweeping Strikes, Bloodthrill ... / Bloodthirst, Death Wish,
-- Gore Drinker, Reckless Swings ... / Shield Slam, Last Stand, Vanguard ...).
local SPEC_KEYS = {
    arms = { 12294, 12292, 1310222, 1289682, 1290261, 12862, 12163, 16493 },
    fury = { 23881, 12328, 12319, 23584, 1310315, 12317, 1323967, 20500, 1329555 },
    prot = { 23922, 12809, 12975, 16538, 1310317, 1310316, 12792, 29787 },
}
function Detect.Spec()
    local spec = specFromTabs()
    if spec then return spec end
    local best, most = nil, 0
    for _, name in ipairs(SPECS) do
        local n = 0
        for _, id in ipairs(SPEC_KEYS[name]) do if Detect.IsKnown(id) then n = n + 1 end end
        if n > most then best, most = name, n elseif n == most then best = nil end
    end
    return best
end

-- An item for a list: name (nil until the game has it), icon, how many you carry.
function Detect.Item(id)
    local name = Call(C_Item and C_Item.GetItemNameByID, id) or (Call(GetItemInfo, id))
    local icon = Call(C_Item and C_Item.GetItemIconByID, id) or Call(GetItemIcon, id)
    local count = Call(C_Item and C_Item.GetItemCount or GetItemCount, id)
    return type(name) == "string" and name or nil, icon, type(count) == "number" and count or 0
end

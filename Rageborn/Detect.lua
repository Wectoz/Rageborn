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

-- The engine asks the same things for several alerts in one tick: between Begin and End the
-- answers that cost most (the enemy count, what is wrong with you, the target's debuffs, whether
-- you are in a fight) are worked out once and kept. Outside a tick nothing is kept.
local pass
local NONE = {}     -- a kept nil
function Detect.Begin() pass = {} end
function Detect.End() pass = nil end
local function kept(name, fn)
    return function()
        if not pass then return fn() end
        local v = pass[name]
        if v == nil then
            v = fn()
            if v == nil then v = NONE end
            pass[name] = v
        end
        if v == NONE then return nil end
        return v
    end
end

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
-- Kept by the spell's name, so every rank of an ability shares one cast: the ranks share the
-- cooldown, and the rank asked about is seldom the one that was pressed.
local castAt = {}
local function castKey(spellID) return U.SpellName(spellID) or spellID end
-- The newest cast stands: after a reload the saved casts come back rank by rank, in no order.
-- Noted under the ID as well: a name the client can't give yet (just after login) must not
-- lose the cast once it can.
local function lastCast(spellID)
    local byName, byID = castAt[castKey(spellID)], castAt[spellID]
    return byName and byID and math.max(byName, byID) or byName or byID
end
function Detect.NoteCast(spellID, now)
    local key = castKey(spellID)
    castAt[key] = math.max(castAt[key] or now, now)
    castAt[spellID] = math.max(castAt[spellID] or now, now)
end

-- Seconds until the spell is off cooldown; 0 when ready (the global cooldown counts as ready).
function Detect.CooldownLeft(spellID)
    local info = Call(C_Spell and C_Spell.GetSpellCooldown, spellID)
    local start, duration = type(info) == "table" and Clean(info.startTime), type(info) == "table" and Clean(info.duration)
    if type(start) ~= "number" or type(duration) ~= "number" then
        -- The client says outright when no cooldown is running (isActive is never hidden): then
        -- it is ready, whatever was reckoned (a cooldown reset, or one a talent shortened).
        if type(info) == "table" and Clean(info.isActive) == false then return 0 end
        -- shortcut: hidden, so cast time + the spell's base cooldown; a cast before this login, or a
        -- cooldown the client won't name, counts as ready. Upgrade once isActive / isOnGCD are probed
        -- in a fight (docs/probe-results.md): they could tell a shared cooldown from the global one.
        local base, at = Call(GetSpellBaseCooldown, spellID), lastCast(spellID)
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
-- client has no such call. Returns true and the answer, or false: the answer may be hidden, and a
-- hidden value must not be compared with anything, nil included.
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
        if not ok then return false end
        healthCurves[threshold] = curve
    end
    if type(UnitHealthPercent) ~= "function" then return false end
    return pcall(UnitHealthPercent, unit, true, curve)
end

-- expirationTime, duration, stacks (nil when hidden or none) of the first of these buffs on the player.
-- names (lower case, optional) find it by name when its ID isn't one of these.
-- nil = you don't have it; false = the client hid the answer (can't tell).
local function playerBuff(spellIDs, names)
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
-- a field the client refuses outright (an error, not a hidden value) is "can't tell" too: the
-- alert then keeps what it knew and runs out on its own time, instead of standing still
function Detect.PlayerBuff(spellIDs, names)
    local ok, expires, duration, stacks = pcall(playerBuff, spellIDs, names)
    if not ok then return false end
    return expires, duration, stacks
end

-- stacks, expirationTime of the first of these debuffs on the target.
-- false = the target's debuffs were all read and none of these is there; nil = can't tell
-- (no target, the call failed, or a debuff whose spell is hidden could be the one).
-- The target's debuffs as far as they can be read: a list of { id, stacks, expires } (id false
-- for one whose spell is hidden), and failed = the list could not be read to its end.
local function scanTarget()
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    local scan = {}
    if Call(UnitExists, "target") ~= true then scan.none = true return scan end
    for i = 1, 40 do
        local ok, aura = pcall(get, "target", i, "HARMFUL")    -- not Call: a failure is not the list's end
        if not ok or U.IsSecret(aura) then scan.failed = true return scan end
        if type(aura) ~= "table" then return scan end
        local id = Clean(aura.spellId)
        if type(id) ~= "number" then
            scan[i] = { false }
        else
            local stacks, expires = Clean(aura.applications), Clean(aura.expirationTime)
            scan[i] = { id, type(stacks) == "number" and stacks or 0, type(expires) == "number" and expires or nil }
        end
    end
    return scan
end
-- a field the client refuses outright (an error, not a hidden value) counts as an unreadable list
local targetScan = kept("debuffs", function()
    local ok, scan = pcall(scanTarget)
    return ok and scan or { failed = true }
end)

function Detect.TargetDebuff(spellIDs)
    local scan = targetScan()
    if scan.none then return nil end
    local hidden = false
    for _, aura in ipairs(scan) do
        local id = aura[1]
        if not id then
            hidden = true
        else
            for _, want in ipairs(spellIDs) do
                if want == id then return aura[2], aura[3] end
            end
        end
    end
    if scan.failed or hidden then return nil end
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

-- Whether the target is casting something worth interrupting. A hidden name still says there is
-- a cast; one the game plainly marks as not interruptible is left alone. at: where that mark is
-- among what the call returns.
local function casting(fn, at)
    if type(fn) ~= "function" then return false end
    local function read(ok, name, ...)
        if not ok then return false end
        if not U.IsSecret(name) and name == nil then return false end
        local shielded = select(at - 1, ...)
        if not U.IsSecret(shielded) and shielded == true then return false end
        return true
    end
    return read(pcall(fn, "target"))
end
function Detect.TargetCasting()
    return casting(UnitCastingInfo, 8) or casting(UnitChannelInfo, 7)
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
local function afflictions()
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

Detect.Afflictions = kept("wrong", afflictions)

-- Enemies in combat near you, counted from their nameplates; nil when that can't be read.
-- Counts only what has a nameplate on screen, whoever it is fighting.
local function plateUnit(plate) return plate.namePlateUnitToken end
local function enemies()
    local plates = Call(C_NamePlate and C_NamePlate.GetNamePlates)
    if type(plates) ~= "table" then return nil end
    local n = 0
    for _, plate in ipairs(plates) do
        local unit = Call(plateUnit, plate)     -- a restricted plate may refuse the read
        if unit and Call(UnitCanAttack, "player", unit) == true and Call(UnitAffectingCombat, unit) ~= false    -- hidden counts: a fight is on
            and Call(UnitIsDead, unit) ~= true then
            n = n + 1
        end
    end
    return n
end

Detect.Enemies = kept("enemies", enemies)

function Detect.IsQueued(spellID)
    return Call(C_Spell and C_Spell.IsCurrentSpell, spellID) == true
end

Detect.InCombat = kept("combat", function()
    return Call(InCombatLockdown) == true or Call(UnitAffectingCombat, "player") == true
end)

function Detect.Dead()
    return Call(UnitIsDeadOrGhost, "player") == true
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
    -- fourth: was the count read at all (0 with false is "not counted", not "none")
    return type(name) == "string" and name or nil, icon, type(count) == "number" and count or 0, type(count) == "number"
end

-- The raid-ready check's reads (Ready.lua): long buffs, what the hands hold and what is on the
-- weapons, the group. Asked before a pull, out of a fight; where the client hides an answer
-- they say "can't tell", never "not there".

-- The client hides buffs right now. It can do so out of a fight too, and going through the
-- buffs one by one then fails outright.
function Detect.AurasHidden()
    return Call(C_Secrets and C_Secrets.ShouldAurasBeSecret) == true
end

-- Seconds left of each of these buffs on the player: { [spellID] = seconds } (math.huge for one
-- that does not run out), and hidden: an answer was hidden or refused, so a buff that is not in
-- the list may still be there. name: a buff called this counts too, whatever its spell; it is
-- listed under the name (and where the client can't go through the buffs, that is "hidden").
function Detect.BuffsLeft(spellIDs, name)
    local left, hidden = {}, false
    if Detect.AurasHidden() then return left, true end
    local now = GetTime()
    local function note(aura, key)
        local expires = Clean(aura.expirationTime)
        if type(expires) ~= "number" then hidden = true return end
        local seconds = expires == 0 and math.huge or expires - now
        if seconds > 0 then left[key] = math.max(left[key] or 0, seconds) end
    end
    local byID = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    for _, id in ipairs(spellIDs) do
        local ok, aura = pcall(byID, id)        -- not Call: a refusal is "can't tell", not "not there"
        if not ok or U.IsSecret(aura) then hidden = true
        elseif type(aura) == "table" and not pcall(note, aura, id) then hidden = true end
    end
    local byIndex = type(name) == "string" and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if type(name) == "string" and type(byIndex) ~= "function" then hidden, byIndex = true, nil end
    for i = 1, byIndex and 255 or 0 do
        local ok, aura = pcall(byIndex, "player", i, "HELPFUL")
        if not ok or U.IsSecret(aura) then hidden = true break end      -- not the list's end
        if type(aura) ~= "table" then break end
        local read = pcall(function()
            local called = Clean(aura.name)
            if type(called) ~= "string" then hidden = true elseif called == name then note(aura, name) end
        end)
        if not read then hidden = true end
    end
    return left, hidden
end

-- What a hand holds (16 main, 17 off): "weapon" and the game's weapon subclass (4 a mace, 7 a
-- sword ...) for a weapon a stone goes on, "none" for an empty hand, a shield or something
-- held; nil when it can't be read.
local STONED = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }
local NO_STONE = { [14] = true, [20] = true }       -- miscellaneous, fishing poles
function Detect.Hand(slot)
    local ok, item = pcall(GetInventoryItemID, "player", slot)
    if not ok or U.IsSecret(item) then return nil end
    if item == nil then return "none" end
    local _, _, _, equipLoc, _, _, subclass = Call(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant, item)
    if type(equipLoc) ~= "string" then return nil end
    if not STONED[equipLoc] or NO_STONE[subclass] then return "none" end
    return "weapon", type(subclass) == "number" and subclass or nil
end

-- Seconds left of what is on the weapon in a hand for a time (a stone, an oil, a shaman's
-- totem); math.huge when the client says it has no end; true when it is there but its time is
-- hidden; false when nothing is; nil = can't tell. Second: which enchantment it is, when that
-- can be read.
function Detect.WeaponBuff(slot)
    local function seconds(ms, id) return type(ms) == "number" and ms / 1000 or true, type(id) == "number" and id or nil end
    local info = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
    if type(info) == "function" then
        local ok, enchant = pcall(info, slot)
        if not ok or U.IsSecret(enchant) then return nil end
        if type(enchant) ~= "table" then return false end
        local read, ms, id, ends = pcall(function()
            return Clean(enchant.remainingTimeMs), Clean(enchant.enchantID), Clean(enchant.hasExpirationTime)
        end)
        if not read then return nil end
        if type(ms) == "number" and ms <= 0 and (id == nil or id == 0) then return false end       -- an empty answer
        if ends == false and type(id) == "number" and id > 0 then return math.huge, id end         -- there for good
        return seconds(ms, id)
    end
    -- the older call: has, milliseconds, charges, enchantment for the main hand, then for the off hand
    local answer = { pcall(GetWeaponEnchantInfo) }
    if not answer[1] then return nil end
    local at = slot == 17 and 6 or 2
    local has, ms, id = answer[at], answer[at + 1], answer[at + 3]
    if U.IsSecret(has) then return nil end
    if has ~= true and has ~= 1 then return false end
    return seconds(Clean(ms), Clean(id))
end

-- "raid", "party" or "solo".
function Detect.Group()
    if Call(IsInRaid) == true then return "raid" end
    if Call(IsInGroup) == true then return "party" end
    return "solo"
end

-- For /rb status: what the game lets an addon read right now. Rows of { what, state }, state
-- "plain" | "hidden" | "none" (nothing there: no target, no buff) | "refused" | "missing" (this
-- client has no such call).
function Detect.Status()
    local rows = {}
    local function add(what, fn, ...)
        local state = "missing"
        if type(fn) == "function" then
            local ok, v = pcall(fn, ...)
            state = not ok and "refused" or U.IsSecret(v) and "hidden" or v == nil and "none" or "plain"
        end
        rows[#rows + 1] = { what, state }
    end
    local spell, auras, control = C_Spell, C_UnitAuras, C_LossOfControl
    local HEROIC_STRIKE = 78
    add("health", UnitHealth, "player")
    add("targetHealth", UnitHealth, "target")
    add("rage", UnitPower, "player", 1)
    add("usable", spell and spell.IsSpellUsable, HEROIC_STRIKE)
    local function cooldown(field)
        local info = spell.GetSpellCooldown(HEROIC_STRIKE)
        if type(info) ~= "table" then return info end       -- hidden as a whole, or nothing
        return info[field]
    end
    add("cooldown", spell and spell.GetSpellCooldown and cooldown, "startTime")
    add("cooldownFlag", spell and spell.GetSpellCooldown and cooldown, "isActive")
    add("buffs", auras and auras.GetAuraDataByIndex and function()
        local aura = auras.GetAuraDataByIndex("player", 1, "HELPFUL")
        if U.IsSecret(aura) then return aura end
        return aura and aura.expirationTime
    end)
    add("debuffs", auras and auras.GetAuraDataByIndex and function()
        local aura = auras.GetAuraDataByIndex("target", 1, "HARMFUL")
        if U.IsSecret(aura) then return aura end
        return aura and aura.spellId
    end)
    add("cast", UnitCastingInfo and function()
        local name = UnitCastingInfo("target")
        if name == nil and UnitChannelInfo then return (UnitChannelInfo("target")) end
        return name
    end)
    add("control", control and control.GetActiveLossOfControlDataCount)
    add("targetOf", UnitExists, "targettarget")
    add("guid", UnitGUID, "target")
    return rows
end

local ADDON, ns = ...

-- Rageborn: the alerts it knows, as data. The engine reads these fields, so a new alert is
-- a new entry here plus its texts in Locale.lua.
--
--   key      unique id, also the settings key
--   kind     "usable"    the ability can be pressed
--            "reminder"  a buff is missing or about to end
--            "active"    the player pressed it; shown until its duration ends
--            "lowHealth" health under the threshold with a defensive ready
--            "debuff"    an effect on the target (only where the client lets us read it)
--            "buff"      an effect that triggered on you: shown while it lasts, nothing to
--                        press (spells = the talent, buffs / buffNames = the effect)
--   group    where it is listed in the settings
--   spells   every rank, lowest first (the highest one the character knows is used)
--   proc     what opens it besides "usable": "targetDodge" | "avoided" (you dodged, parried
--            or blocked) | "kill" | "targetCasting" | "queued" (on next swing)
--   window   seconds a proc stays open
--   stances  where it can be pressed (1 battle, 2 defensive, 3 berserker); nil = any
--   anyStance  its proc is shown in a stance that can't press it, stance hint on or off
--   duration seconds an "active" lasts / Battle Shout lasts (estimate until read from the buff)
--   buffs    an "active" whose effect has another ID than its spell (default: spells)
--   ready    shown only while it is off cooldown
--   needs    spell -> what must be wrong with you for it to be worth pressing
--            (Detect.Afflictions: STUN, ROOT, SNARE, FEAR, CHARM, POISON, DISEASE ...)
--   enemies  shown only in a fight with at least `threshold` enemies (counted from nameplates)
--   rage     shown in combat with at least `threshold` rage and no swing ability queued;
--            with two enemies or more it names a spell of `aoe` instead (Cleave)
--   lost     shown when your target is on another player (Detect.TargetLost)
--   missing  a "debuff" shown while it is NOT on your target. In a fight, where the target's
--            debuffs are hidden, it counts as there from your own cast until its time is up
--   durations  seconds a "missing" debuff lasts, by the rank cast
--   shared   one debuff whoever casts it: party and raid members' casts count too
--   area     it lands on every enemy near you, so one cast counts for whatever you target next
--   recast   seconds it stays hidden after you cast it (its effect is then on the enemies)
--   defaultOpacity  0 = nothing on screen, button glow only
--
-- IDs, durations and stances are checked against the Forever client's own tables
-- (build 1.60.1.71091, see docs/probe-results.md); behaviour in a fight is still unconfirmed.
local Data = {}
ns.Data = Data

Data.STANCE = { battle = 1, defensive = 2, berserker = 3 }
Data.STANCE_SPELLS = { 2457, 71, 2458 }     -- Battle, Defensive, Berserker Stance
-- Your attacks on the target that it can dodge, by their first rank (every rank counts, by name):
-- Heroic Strike, Cleave, Mortal Strike, Bloodthirst, Whirlwind, Sunder Armor, Rend, Hamstring,
-- Execute, Revenge, Shield Slam, Slam, Overpower, Pummel, Shield Bash, Disarm, Mocking Blow.
-- A dodge in the same moment as one of them was of your attack (Engine:OnMiss).
Data.ATTACKS = { 78, 845, 12294, 23881, 1680, 7386, 772, 1715, 5308, 6572, 23922, 1464, 7384, 6552, 72, 676, 694 }
Data.GROUPS = { "procs", "reminders", "defensives", "offensives", "lowHealth", "target" }

local DEFAULT_STYLE = {
    procs = "gameArt", reminders = "square", defensives = "square", offensives = "square",
    lowHealth = "vignette", target = "bar",
}

local HEROIC_STRIKE = { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 }
local CLEAVE = { 845, 7369, 11608, 11609, 20569 }
local function join(a, b)
    local t = {}
    for _, v in ipairs(a) do t[#t + 1] = v end
    for _, v in ipairs(b) do t[#t + 1] = v end
    return t
end

Data.ALERTS = {
    -- Procs
    { key = "overpower", kind = "usable", group = "procs", defaultOn = true,
      spells = { 7384, 7887, 11584, 11585 }, proc = "targetDodge", window = 5, stances = { 1 }, anyStance = true,
      procBuff = { 1289681, 1282733 } },  -- Bloodthrill (Forever talent 1289682): its 5 s buff opens Overpower
    { key = "revenge", kind = "usable", group = "procs", defaultOn = true,
      spells = { 6572, 6574, 7379, 11600, 11601, 25288 }, proc = "avoided", window = 5, stances = { 2 } },
    { key = "execute", kind = "usable", group = "procs", defaultOn = true,
      spells = { 5308, 20658, 20660, 20661, 20662 }, stances = { 1, 3 } },
    { key = "victoryRush", kind = "usable", group = "procs", defaultOn = true,
      spells = { 402927 }, proc = "kill", window = 20 },
    { key = "interrupt", kind = "usable", group = "procs", defaultOn = true, defaultStyle = "arcs",
      spells = { 6552, 6554, 72, 1671, 1672 }, proc = "targetCasting" },  -- Pummel, Shield Bash

    -- Procs that are effects on you: shown while they last
    { key = "goreDrinker", kind = "buff", group = "procs", defaultOn = true,
      spells = { 1323967 }, buffs = { 1323969 }, buffNames = { "gore drinker", "goredrinker" },
      maxStacks = 3, stackColor = { 0.68, 0.04, 0.06 } },      -- three charges, one used by each attack; gems in dark blood red   -- Forever talent
    { key = "enrage", kind = "buff", group = "procs", defaultOn = true,
      spells = { 12317 }, buffs = { 12880 } },      -- Forever: one talent, one buff (Classic's other four ranks are not in the client)

    -- Reminders
    { key = "shieldBlock", kind = "usable", group = "reminders", defaultOn = false,
      spells = { 2565 }, stances = { 2 }, needsShield = true, combatOnly = true },
    { key = "battleShout", kind = "reminder", group = "reminders", defaultOn = true,
      spells = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 }, duration = 180, defaultThreshold = 3, combatOnly = true },
    { key = "queued", kind = "active", group = "reminders", defaultOn = false,
      spells = join(HEROIC_STRIKE, CLEAVE), proc = "queued" },
    -- Demoralizing Shout when several enemies are in the fight
    { key = "demoPull", kind = "usable", group = "reminders", defaultOn = true,
      spells = { 1160, 6190, 11554, 11555, 11556 }, enemies = true, ready = true, recast = 45, defaultThreshold = 2 },
    -- Thunder Clap, the same way. recast: a guess at how long it lasts on them, unchecked for Forever
    { key = "clapPull", kind = "usable", group = "reminders", defaultOn = true,
      spells = { 6343, 8198, 8204, 8205, 11580, 11581 }, enemies = true, ready = true, recast = 20, defaultThreshold = 2,
      durations = { [6343] = 10, [8198] = 14, [8204] = 18, [8205] = 22, [11580] = 26, [11581] = 30 } },

    -- Defensives
    { key = "shieldWall", kind = "active", group = "defensives", defaultOn = true, spells = { 871 }, duration = 12 },
    { key = "lastStand", kind = "active", group = "defensives", defaultOn = true, spells = { 12975 }, buffs = { 12976 }, duration = 20 },
    { key = "shieldBlockUp", kind = "active", group = "defensives", defaultOn = false, spells = { 2565 }, duration = 7 },
    -- Berserker Rage while it would free you: feared, sapped or incapacitated
    { key = "fearBreak", kind = "usable", group = "defensives", defaultOn = true, ready = true,
      spells = { 18499 }, stances = { 3 }, needs = { [18499] = { "FEAR", "SAP", "INCAPACITATE" } } },
    { key = "taunt", kind = "usable", group = "defensives", defaultOn = false, ready = true,
      spells = { 355 }, stances = { 2 }, lost = true },
    { key = "retaliation", kind = "active", group = "defensives", defaultOn = false, spells = { 20230 }, duration = 15 },

    -- Offensives
    { key = "recklessness", kind = "active", group = "offensives", defaultOn = true, spells = { 1719 }, duration = 15 },
    { key = "deathWish", kind = "active", group = "offensives", defaultOn = true, spells = { 12328 }, duration = 30 },
    { key = "sweepingStrikes", kind = "active", group = "offensives", defaultOn = false, spells = { 12292 }, duration = 20 },
    { key = "berserkerRage", kind = "active", group = "offensives", defaultOn = false, spells = { 18499 }, duration = 10 },
    { key = "bloodrage", kind = "active", group = "offensives", defaultOn = false, spells = { 2687 }, buffs = { 29131 }, duration = 10 },
    { key = "recklessSwings", kind = "active", group = "offensives", defaultOn = false, spells = { 1329555 }, duration = 8 },  -- Forever talent
    -- Rage about to overflow: Heroic Strike, or Cleave when there are two enemies or more
    { key = "rageDump", kind = "usable", group = "offensives", defaultOn = false,
      spells = join(HEROIC_STRIKE, CLEAVE), aoe = CLEAVE, rage = true, defaultThreshold = 80 },
    -- The race's escape, when it would help: human (Will to Survive: stunned), gnome (rooted or
    -- slowed), undead (feared or charmed), dwarf (poisoned or diseased), orc (Shatter Curse:
    -- cursed). Button glow only.
    { key = "racial", kind = "usable", group = "defensives", defaultOn = true, ready = true,
      spells = { 1259718, 20589, 7744, 20594, 1299026 }, defaultOpacity = 0,
      needs = { [1259718] = { "STUN" }, [1299026] = { "CURSE" }, [20589] = { "ROOT", "SNARE" }, [7744] = { "FEAR", "CHARM" },
                [20594] = { "POISON", "DISEASE" } } },

    -- Low health: warns while one of these defensives is ready
    { key = "lowHealth", kind = "lowHealth", group = "lowHealth", defaultOn = true,
      defaultThreshold = 35, defensives = { "shieldWall", "lastStand" } },

    -- On the target
    -- Sunder Armor: its stacks, urgent in the last `threshold` seconds
    { key = "sunder", kind = "debuff", group = "target", defaultOn = false,
      spells = { 7386, 7405, 8380, 11596, 11597 }, defaultThreshold = 5,
      duration = 30, cap = 5, shared = true },   -- counted from your own casts while the target's debuffs can't be read (in a fight)
    { key = "rend", kind = "debuff", group = "target", defaultOn = false,
      spells = { 772, 6546, 6547, 6548, 11572, 11573, 11574 }, missing = true,
      durations = { [772] = 9, [6546] = 12, [6547] = 15, [6548] = 18, [11572] = 21, [11573] = 21, [11574] = 21 } },
    { key = "demoShout", kind = "debuff", group = "target", defaultOn = false,
      spells = { 1160, 6190, 11554, 11555, 11556 }, missing = true, area = true, shared = true, duration = 45 },
    { key = "thunderClap", kind = "debuff", group = "target", defaultOn = false,
      spells = { 6343, 8198, 8204, 8205, 11580, 11581 }, missing = true, area = true, shared = true,
      durations = { [6343] = 10, [8198] = 14, [8204] = 18, [8205] = 22, [11580] = 26, [11581] = 30 } },
}

Data.BY_KEY = {}
for _, def in ipairs(Data.ALERTS) do
    def.defaultStyle = def.defaultStyle or DEFAULT_STYLE[def.group]
    Data.BY_KEY[def.key] = def
end

-- For /rb test and the settings preview, over a 10 s loop with `left` seconds to go: an effect
-- with charges (Gore Drinker) starts full and spends them; one that builds up (Sunder Armor) climbs
-- to its cap and holds there. nil for an alert without stacks.
function Data.DemoStacks(def, left)
    local most = def.maxStacks or def.cap
    if not most then return nil end
    local gone = math.floor((10 - left) / 2)            -- one step every two seconds
    if def.maxStacks then return math.max(1, most - gone) end
    return math.min(most, gone + 1)
end

-- Whether the alert ever has time to count down: a proc's window, an effect that lasts, a debuff
-- that runs out. The others (Execute, an interrupt, low health, a missing debuff) are simply up
-- until they aren't, so they show no timer: in a fight, in test mode or in a preview.
function Data.Timed(def)
    if def.kind == "usable" then return def.window ~= nil or def.procBuff ~= nil end
    if def.kind == "active" then return def.proc ~= "queued" end
    if def.kind == "debuff" then return not def.missing end
    return def.kind == "buff" or def.kind == "reminder"
end

-- The highest rank of the alert's spell the character knows, or nil.
function Data.Known(def, isKnown)
    local spells = def.spells
    if not spells then return nil end
    for i = #spells, 1, -1 do
        if ns.U.Clean(isKnown(spells[i])) == true then return spells[i] end
    end
    return nil
end

-- Whether the alert is listed in the settings, shown by test mode and movable: every alert, or
-- with knownOnly ("Only spells I know") just those whose spell the character has. Low health
-- has no spell of its own. In a fight an alert for a spell the character lacks never shows.
function Data.Listed(def, isKnown, knownOnly)
    return not knownOnly or def.kind == "lowHealth" or Data.Known(def, isKnown) ~= nil
end

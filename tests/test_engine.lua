local ns = Stub.load("Util.lua", {})
Stub.load("Locale.lua", ns); Stub.load("Data.lua", ns); Stub.load("Database.lua", ns)
Stub.load("Engine.lua", ns)
local E, DB = ns.Engine, ns.DB

local fake
local function reset()
  RagebornDB = nil; DB:Init("Bob-Realm")
  for _, d in ipairs(ns.Data.ALERTS) do DB:Alert(d.key).enabled = true; DB:Alert(d.key).combatOnly = false end
  fake = { known = true, usable = false, lacksRage = false, cd = 0, hp = {player = 100, target = 100},
           buff = nil, debuff = nil, stance = 1, casting = false, shield = true, queued = false,
           combat = true, quiet = false, enemies = 0, wrong = {}, rage = 0, enemy = true, lost = false }
  ns.Detect = {
    IsKnown = function(id) if type(fake.known) == "table" then return fake.known[id] == true end return fake.known end,
    Usable = function() return fake.usable, fake.lacksRage end,
    CooldownLeft = function(id) if type(fake.cd) == "table" then return fake.cd[id] end return fake.cd end,
    HealthPct = function(unit) return fake.hp[unit] end,
    PlayerBuff = function() if fake.buff then return fake.buff.expires, fake.buff.duration, fake.buff.stacks end end,
    -- fake.debuff: nil = can't be read, false = read and not there
    TargetDebuff = function() if fake.debuff then return fake.debuff.stacks, fake.debuff.expires end return fake.debuff end,
    TargetEnemy = function() return fake.enemy end, TargetLost = function() return fake.lost end,
    Rage = function() return fake.rage end,
    Stance = function() return fake.stance end, TargetCasting = function() return fake.casting end,
    HasShield = function() return fake.shield end,
    IsQueued = function(id) if type(fake.queued) == "table" then return fake.queued[id] == true end return fake.queued end,
    InCombat = function() return fake.combat end, Enemies = function() return fake.enemies end, Afflictions = function() return fake.wrong end, Quiet = function() return fake.quiet end,
  }
  E:Reset()
end
local function T(name, fn) return {name, function() reset(); fn() end} end

-- The real Detect over a fake client, for the reads these alerts depend on.
local GLOBALS = { "C_UnitAuras", "UnitExists", "UnitCanAttack", "UnitAffectingCombat", "UnitIsUnit", "UnitIsPlayer",
                  "UnitIsFriend", "UnitIsDead", "UnitPower", "UnitPowerPercent", "CurveConstants" }
local function D(name, fn)
  return {name, function()
    for _, g in ipairs(GLOBALS) do _G[g] = nil end
    local ok, err = pcall(fn, Stub.load("Detect.lua", { U = ns.U }).Detect)
    for _, g in ipairs(GLOBALS) do _G[g] = nil end
    assert(ok, err)
  end}
end
local function auras(list) C_UnitAuras = { GetAuraDataByIndex = function(_, i) return list[i] end } end

return {
T("sunder: with the target's debuffs hidden, its stacks are counted from your casts, up to five, until it runs out or the target changes", function()
  DB:Alert("sunder").threshold = 5
  assert(E:Evaluate("sunder", 1) == false)
  E:OnCast(11597, 10); local s, i = E:Evaluate("sunder", 11); assert(s == true and i.stacks == 1 and i.expires == 40 and not i.urgent)
  for t = 12, 17 do E:OnCast(11597, t) end
  s, i = E:Evaluate("sunder", 43); assert(s == true and i.stacks == 5 and i.urgent == true)      -- 4 s left of 30
  assert(E:Evaluate("sunder", 47.1) == false)
  E:OnCast(11597, 50); s, i = E:Evaluate("sunder", 51); assert(i.stacks == 1)                    -- ran out: from one again
  E:OnTarget(); assert(E:Evaluate("sunder", 52) == false)
  E:OnCast(11597, 60); fake.debuff = { stacks = 3, expires = 80 }                                -- readable: the game's own count
  s, i = E:Evaluate("sunder", 61); assert(i.stacks == 3 and not i.estimated) end),
D("a cooldown hidden in a fight is reckoned from the cast; never cast, or no base cooldown, counts as ready", function(Detect)
  local now, clock = 100, GetTime
  GetTime = function() return now end
  C_Spell = { GetSpellCooldown = function() return { startTime = Stub.secret(), duration = Stub.secret() } end }
  GetSpellBaseCooldown = function(id) return id == 871 and 60000 or nil end
  assert(Detect.CooldownLeft(871) == 0)
  Detect.NoteCast(871, 90); Detect.NoteCast(1160, 99)
  assert(Detect.CooldownLeft(871) == 50 and Detect.CooldownLeft(1160) == 0)
  now = 151; assert(Detect.CooldownLeft(871) == 0)
  C_Spell, GetSpellBaseCooldown, GetTime = nil, nil, clock end),
T("a pressed cooldown follows its buff while the game shows it, and falls back to the press when it doesn't", function()
  E:OnCast(871, 100); local s, i = E:Evaluate("shieldWall", 101); assert(s and i.estimated and i.expires == 112)   -- not seen yet
  fake.buff = { expires = 111.5, duration = 12 }; s, i = E:Evaluate("shieldWall", 102); assert(s and i.expires == 111.5 and not i.estimated)
  fake.buff = nil; assert(E:Evaluate("shieldWall", 103) == false)                    -- seen, then gone: it ended early
  E:OnCast(1719, 200); assert(E:Evaluate("recklessness", 205) == true)              -- never seen: the estimate holds
  fake.buff = { expires = 300, duration = 20 }; assert(E:Evaluate("lastStand", 290) == true) end),   -- up without a press seen (after /reload)
T("alert casts are saved in server time and given back to the cooldown reckoning after a reload; old ones are dropped", function()
  GetServerTime = function() return 5000 end
  E:OnCast(871, 100); E:OnCast(133, 100)                                             -- Shield Wall; not an alert's spell
  local casts = DB:Casts(); assert(casts[871] == 5000 and casts[133] == nil)
  casts[1719] = 5000 - 4000; casts[12975] = 6000                                     -- over an hour ago; a clock that went back
  local noted = {}; ns.Detect.NoteCast = function(id, at) noted[id] = at end
  E:Restore(5030, 7)
  assert(noted[871] == 7 - 30 and noted[1719] == nil and casts[1719] == nil and casts[12975] == nil)
  GetServerTime = nil end),
T("which ranks are known is asked once and again when the spellbook changes", function()
  local asked = 0; local isKnown = ns.Detect.IsKnown
  ns.Detect.IsKnown = function(id) asked = asked + 1; return isKnown(id) end
  fake.usable = true; E:Evaluate("execute", 1); local first = asked; E:Evaluate("execute", 2); assert(first > 0 and asked == first)
  fake.known = false; assert(E:Evaluate("execute", 3) == true)
  E:OnSpells(); assert(E:Evaluate("execute", 4) == false) end),
T("low health hidden in a fight: up but veiled while a defensive is ready; out of a fight it stays down", function()
  fake.hp.player = nil; local s, i = E:Evaluate("lowHealth", 1); assert(s == true and i.veiled == true and i.threshold == 35)
  fake.cd = 30; assert(E:Evaluate("lowHealth", 2) == false)
  fake.cd = 0; fake.combat = false; assert(E:Evaluate("lowHealth", 3) == false)
  fake.hp.player = 20; s, i = E:Evaluate("lowHealth", 4); assert(s == true and not i.veiled) end),
D("HealthAlpha hands back the client's own answer for a step curve at the threshold, or false without the call", function(Detect)
  assert(Detect.HealthAlpha("player", 35) == false)
  local points, made = {}, 0
  C_CurveUtil = { CreateCurve = function() made = made + 1
    return { SetType = function(_, t) points.type = t end, AddPoint = function(_, x, y) points[#points + 1] = { x, y } end } end }
  Enum = { LuaCurveType = { Step = "step" } }
  UnitHealthPercent = function(unit, predicted, curve) return unit == "player" and predicted == true and curve and Stub.secret() end
  local ok, alpha = Detect.HealthAlpha("player", 35); assert(ok == true and alpha == Stub.secret())
  ok, alpha = Detect.HealthAlpha("player", 35); assert(ok == true and alpha == Stub.secret() and made == 1)
  assert(points.type == "step" and points[1][1] == 0 and points[1][2] == 1 and points[2][1] == 0.35 and points[2][2] == 0)
  C_CurveUtil, Enum, UnitHealthPercent = nil, nil, nil end),
T("usable alert shows when usable", function() fake.usable = true; assert(E:Evaluate("execute", 1) == true) end),
T("usable alert is hidden when not usable", function() assert(E:Evaluate("execute", 1) == false) end),
T("execute: lacking rage stays hidden, whatever the target's health (it is hidden in a fight)", function()
  fake.lacksRage = true; fake.hp.target = 15; assert(E:Evaluate("execute", 1) == false) end),
T("overpower: lacking only rage shows while the dodge window is open", function()
  fake.lacksRage = true; assert(E:Evaluate("overpower", 1) == false)
  E:OnMiss("target", "DODGE", 10); assert(E:Evaluate("overpower", 11) == true) end),
T("Demo Shout on a pull: enough enemies, in combat, ready, and not just cast", function()
  fake.usable = true; assert(E:Evaluate("demoPull", 1) == false)                 -- one enemy
  fake.enemies = 3; assert(E:Evaluate("demoPull", 1) == true)
  fake.combat = false; assert(E:Evaluate("demoPull", 1) == false); fake.combat = true
  fake.enemies = nil; assert(E:Evaluate("demoPull", 1) == false); fake.enemies = 3    -- unreadable
  DB:Alert("demoPull").threshold = 4; assert(E:Evaluate("demoPull", 1) == false); DB:Alert("demoPull").threshold = 2
  fake.cd = 5; assert(E:Evaluate("demoPull", 1) == false); fake.cd = 0
  fake.debuff = { stacks = 0, expires = 20 }; assert(E:Evaluate("demoPull", 1) == false); fake.debuff = nil
  E:OnCast(11556, 10); assert(E:Evaluate("demoPull", 41) == false); assert(E:Evaluate("demoPull", 56) == true) end),
T("the racial shows when it would help and is ready, and is glow-only by default", function()
  fake.usable = true; fake.known = {[20589] = true}                -- a gnome
  assert(E:Evaluate("racial", 1) == false)                          -- nothing wrong
  fake.wrong = {STUN = true}; assert(E:Evaluate("racial", 1) == false)   -- Escape Artist doesn't break a stun
  fake.wrong = {SNARE = true}
  local s, i = E:Evaluate("racial", 1); assert(s == true and i.spellID == 20589)
  fake.cd = 90; assert(E:Evaluate("racial", 2) == false); fake.cd = 0
  fake.known = {[1259718] = true}; E:OnSpells(); assert(E:Evaluate("racial", 3) == false)      -- a human, slowed
  fake.wrong = {STUN = true}; assert(E:Evaluate("racial", 3) == true)
  fake.wrong = nil; assert(E:Evaluate("racial", 4) == false)                   -- unreadable
  assert(DB:Alert("racial").onScreen == false and DB:Alert("racial").glow == true and DB:Alert("overpower").opacity == 0.68) end),
T("an effect on you (Gore Drinker, Enrage) shows while it lasts, with its own time left", function()
  assert(E:Evaluate("goreDrinker", 10) == false)
  fake.buff = { expires = 16, duration = 8 }
  local s, i = E:Evaluate("goreDrinker", 10); assert(s == true and i.remaining == 6 and i.duration == 8 and i.stacks == nil)
  fake.buff.stacks = 3; s, i = E:Evaluate("goreDrinker", 10); assert(i.stacks == 3); fake.buff.stacks = nil
  s, i = E:Evaluate("goreDrinker", 11); assert(i.stacks == 3)                  -- count hidden: the last one read stays
  fake.buff = { expires = 30, duration = 8 }; s, i = E:Evaluate("goreDrinker", 23); assert(i.stacks == nil)   -- a new application
  fake.buff = { expires = 16, duration = 8 }
  assert(E:Evaluate("enrage", 10) == true)
  fake.known = false; E:OnSpells(); assert(E:Evaluate("goreDrinker", 10) == false) end),      -- talent not taken
T("overpower: the Bloodthrill buff opens it like a dodge does, for as long as the buff lasts", function()
  fake.lacksRage = true; assert(E:Evaluate("overpower", 10) == false)
  fake.buff = { expires = 14, duration = 5 }
  local s, i = E:Evaluate("overpower", 10); assert(s == true and i.remaining == 4)
  assert(E:Evaluate("overpower", 15) == false) end),
T("a hidden buff or debuff keeps what was showing, until its time is up or the target is gone", function()
  fake.buff = { expires = 16, duration = 8 }; assert(E:Evaluate("enrage", 10) == true)
  ns.Detect.PlayerBuff = function() return false end                       -- hidden by the client
  local s, i = E:Evaluate("enrage", 12); assert(s == true and i.expires == 16)
  assert(E:Evaluate("enrage", 17) == false)
  assert(E:Evaluate("goreDrinker", 12) == false) end),                     -- never seen: stays hidden
T("with Only spells I know, test mode shows only alerts this character has (no talent it lacks)", function()
  fake.known = {[7384] = true, [6673] = true}; E:Test(true); DB:Profile().knownOnly = true
  assert(E:Evaluate("overpower", 1) == true and E:Evaluate("lowHealth", 1) == true)
  for _, key in ipairs({"victoryRush", "goreDrinker", "recklessSwings", "racial"}) do assert(E:Evaluate(key, 1) == false, key) end end),
T("test mode shows the alerts for spells not learned too, with the spell's last rank; a fight never does", function()
  fake.known = {[7384] = true, [6673] = true}; fake.usable = true
  assert(DB:Profile().knownOnly == false)                                  -- every alert is listed unless asked otherwise
  assert(E:Evaluate("execute", 1) == false)                                -- not in test mode: the spell isn't known
  E:Test(true)
  for _, d in ipairs(ns.Data.ALERTS) do
    local shown, info = E:Evaluate(d.key, 1)
    assert(shown == true and info.test == true, d.key)
    assert(d.kind == "lowHealth" or info.spellID ~= nil, d.key)
  end
  local _, i = E:Evaluate("execute", 1); assert(i.spellID == 20662, i.spellID)
  _, i = E:Evaluate("overpower", 1); assert(i.spellID == 7384, i.spellID)   -- a known rank still wins
  DB:Alert("execute").enabled = false; assert(E:Evaluate("execute", 1) == false)
  E:Test(false); DB:Alert("execute").enabled = true; assert(E:Evaluate("execute", 1) == false) end),
T("unknown spell never shows", function()
  fake.known = false; fake.usable = true; local s, i = E:Evaluate("execute", 1); assert(s == false and i == nil) end),
T("the highest known rank is reported", function()
  fake.known = {[5308] = true, [20658] = true}; fake.usable = true
  local _, i = E:Evaluate("execute", 1); assert(i.spellID == 20658) end),
T("disabled alert never shows", function()
  fake.usable = true; DB:Alert("execute").enabled = false; assert(E:Evaluate("execute", 1) == false) end),
T("master switch off hides everything", function()
  fake.usable = true; DB:Profile().enabled = false; assert(E:Evaluate("execute", 1) == false) end),
T("an alert this version doesn't have is hidden, no error", function() assert(E:Evaluate("nope", 1) == false) end),
T("Usable returning nil keeps the last answer", function()
  fake.usable = true;  assert(E:Evaluate("execute", 1) == true)
  fake.usable = nil;   assert(E:Evaluate("execute", 2) == true)
  fake.usable = false; assert(E:Evaluate("execute", 3) == false)
  fake.usable = nil;   assert(E:Evaluate("execute", 4) == false) end),
T("overpower: target dodge in the wrong stance shows a hint for 5 s", function()
  fake.stance = 2; E:OnMiss("target", "DODGE", 10)
  local s, i = E:Evaluate("overpower", 11); assert(s == true and i.hintStance == 1)
  assert(E:Evaluate("overpower", 15.1) == false) end),
T("overpower: no hint in the right stance (the game's answer rules)", function()
  fake.stance = 1; E:OnMiss("target", "DODGE", 10); assert(E:Evaluate("overpower", 11) == false) end),
T("overpower shows in every stance: stanceHint off takes away only the stance icon", function()
  fake.stance = 3; DB:Alert("overpower").stanceHint = false; E:OnMiss("target", "DODGE", 10)
  local s, i = E:Evaluate("overpower", 11); assert(s == true and i.hintStance == nil and i.switchTo == 1)
  DB:Alert("overpower").stanceHint = true; s, i = E:Evaluate("overpower", 11); assert(i.hintStance == 1 and i.switchTo == 1)
  assert(E:Evaluate("overpower", 15.1) == false) end),
T("revenge in the wrong stance still needs its stance hint", function()
  fake.stance = 3; DB:Alert("revenge").stanceHint = false; E:OnMiss("player", "PARRY", 10)
  assert(E:Evaluate("revenge", 11) == false)
  DB:Alert("revenge").stanceHint = true; local s, i = E:Evaluate("revenge", 11); assert(s == true and i.switchTo == 2) end),
T("overpower in a group: a dodge counts in the same moment as your attack, in either order; a plain dodge doesn't", function()
  IsInGroup = function() return true end; fake.usable = false; fake.stance = 3
  C_Spell = { GetSpellName = function(id) return ({ [78] = "Heroic Strike", [11567] = "Heroic Strike", [2457] = "Battle Stance" })[id] end }
  local ok, err = pcall(function()
    E:OnMiss("target", "DODGE", 10); assert(E:Evaluate("overpower", 10.5) == false)        -- an auto-attack's, or the tank's
    E:OnCast(1680, 12); E:OnMiss("target", "DODGE", 12.05)                                   -- your Whirlwind, then the dodge
    local s, i = E:Evaluate("overpower", 12.5); assert(s == true and i.switchTo == 1 and i.expires == 17.05)
    E:Reset(); E:OnMiss("target", "DODGE", 20); E:OnCast(11567, 20.1)                         -- the dodge, then Heroic Strike's cast
    s, i = E:Evaluate("overpower", 20.5); assert(s == true and i.expires == 25)
    E:Reset(); E:OnCast(1680, 30); E:OnMiss("target", "DODGE", 30.5)                         -- too late: someone else's
    assert(E:Evaluate("overpower", 31) == false)
    E:Reset(); E:OnMiss("target", "DODGE", 40); E:OnCast(2457, 40.05)                        -- a stance isn't an attack
    assert(E:Evaluate("overpower", 41) == false)
    E:Reset(); E:OnMiss("target", "DODGE", 50); E:OnTarget("other", 50.05); E:OnCast(1680, 50.1)   -- another target's dodge
    assert(E:Evaluate("overpower", 51) == false)
    IsInRaid = function() return true end
    E:Reset(); E:OnCast(12294, 60); E:OnMiss("target", "DODGE", 60); assert(E:Evaluate("overpower", 61) == true)   -- raids too
    E:Reset(); fake.stance, fake.lacksRage = 1, true; E:OnCast(12294, 70); E:OnMiss("target", "DODGE", 70)
    assert(E:Evaluate("overpower", 70.5) == false)             -- in Battle Stance the game says whether it was yours
    fake.lacksRage, fake.usable = false, true; assert(E:Evaluate("overpower", 70.6) == true)
  end)
  IsInGroup, IsInRaid, C_Spell = nil, nil, nil
  assert(ok, err)
  E:Reset(); fake.usable, fake.lacksRage, fake.stance = false, true, 1; E:OnMiss("target", "DODGE", 80)
  assert(E:Evaluate("overpower", 81) == true) end),                       -- alone the dodge is yours: lacking rage shows it
T("the engine is told when the stance to switch to comes or goes, stance icon or not", function()
  DB:Alert("overpower").stanceHint = false; fake.stance = 3; fake.usable = false
  local seen = {}; E:Subscribe(function(key, shown, info) if key == "overpower" then seen[#seen + 1] = shown and (info.switchTo or 0) or false end end)
  E:OnMiss("target", "DODGE", 10); E:Tick(10.1)
  fake.stance, fake.usable = 1, true; E:Tick(10.2)
  assert(seen[#seen - 1] == 1 and seen[#seen] == 0, table.concat(seen, ",")) end),
T("the window gives the alert a timer", function()
  fake.usable = true; E:OnMiss("target", "DODGE", 10)
  local _, i = E:Evaluate("overpower", 12); assert(i.remaining == 3 and i.duration == 5 and i.expires == 15) end),
T("revenge window opens on player dodge, parry and block, not on target dodge", function()
  fake.stance = 1
  for n, kind in ipairs({"DODGE", "PARRY", "BLOCK"}) do
    E:Reset(); E:OnMiss("player", kind, n * 100); assert(E:Evaluate("revenge", n * 100 + 1) == true, kind) end
  E:Reset(); E:OnMiss("target", "DODGE", 10); assert(E:Evaluate("revenge", 11) == false)
  E:Reset(); E:OnMiss("player", "MISS", 10); assert(E:Evaluate("revenge", 11) == false) end),
T("casting the spell closes its window", function()
  fake.stance = 2; E:OnMiss("target", "DODGE", 10); assert(E:Evaluate("overpower", 11) == true)
  E:OnCast(7384, 12); assert(E:Evaluate("overpower", 12.5) == false) end),
T("victory rush opens for 20 s on a kill", function()
  fake.lacksRage = true; E:OnKill(100); assert(E:Evaluate("victoryRush", 119) == true)
  assert(E:Evaluate("victoryRush", 120.5) == false) end),
T("active: cast starts a timer of the data duration, estimated", function()
  E:OnCast(871, 100); local s, i = E:Evaluate("shieldWall", 104)
  assert(s == true and i.remaining == 8 and i.duration == 12 and i.estimated == true and i.expires == 112) end),
T("active: hidden before any cast and after the duration", function()
  assert(E:Evaluate("shieldWall", 50) == false); E:OnCast(871, 100); assert(E:Evaluate("shieldWall", 112.1) == false) end),
T("active: a lower rank ID of the same spell also starts it", function()
  E:OnCast(6673, 100); fake.buff = nil; fake.combat = true
  E:OnCast(78, 100)   -- a low rank of Heroic Strike is not an "active" timer
  E:OnCast(2565, 100); assert(E:Evaluate("shieldBlockUp", 103) == true) end),
T("a cast with an unreadable spell ID is ignored", function() E:OnCast(nil, 100); assert(E:Evaluate("shieldWall", 101) == false) end),
T("queued: shows while Heroic Strike or Cleave is queued", function()
  assert(E:Evaluate("queued", 1) == false); fake.queued = true; assert(E:Evaluate("queued", 2) == true) end),
T("battle shout: missing out of combat shows dim", function()
  fake.combat = false; local s, i = E:Evaluate("battleShout", 10); assert(s == true and i.dim == true) end),
T("battle shout: hidden while Quiet", function()
  fake.combat = false; fake.quiet = true; assert(E:Evaluate("battleShout", 10) == false) end),
T("battle shout: shows 3 s before expiry", function()
  fake.combat = false; fake.buff = {expires = 50, duration = 120}
  assert(E:Evaluate("battleShout", 46.9) == false); assert(E:Evaluate("battleShout", 47.1) == true) end),
T("battle shout: the warning time follows the setting", function()
  fake.combat = false; fake.buff = {expires = 50, duration = 120}; DB:Alert("battleShout").threshold = 10
  assert(E:Evaluate("battleShout", 41) == true) end),
T("battle shout in combat with the buff unreadable runs on the last known expiry", function()
  fake.combat = false; fake.buff = {expires = 200, duration = 120}; E:Evaluate("battleShout", 100)
  fake.buff = nil; fake.combat = true
  assert(E:Evaluate("battleShout", 190) == false); assert(E:Evaluate("battleShout", 198) == true) end),
T("battle shout: missing when combat starts stays shown in combat, not dim", function()
  fake.combat = false; E:Evaluate("battleShout", 10); fake.combat = true
  local s, i = E:Evaluate("battleShout", 12); assert(s == true and not i.dim) end),
T("battle shout: own cast in combat restarts the estimate at 180 s", function()
  fake.combat = true; E:OnCast(11551, 300)
  assert(E:Evaluate("battleShout", 460) == false); assert(E:Evaluate("battleShout", 478) == true) end),
T("battle shout: gone when read out of combat clears the estimate", function()
  E:OnCast(6673, 300); fake.combat = false; fake.buff = nil; assert(E:Evaluate("battleShout", 310) == true) end),
T("low health: shows below threshold when a checked defensive is ready", function()
  fake.hp.player = 30; assert(E:Evaluate("lowHealth", 1) == true)
  fake.hp.player = 36; assert(E:Evaluate("lowHealth", 2) == false) end),
T("low health: hidden when every checked defensive is on cooldown", function()
  fake.hp.player = 20; fake.cd = 40; assert(E:Evaluate("lowHealth", 1) == false) end),
T("low health: one defensive ready is enough", function()
  fake.hp.player = 20; fake.cd = {[871] = 300, [12975] = 0}; assert(E:Evaluate("lowHealth", 1) == true) end),
T("low health: hidden when no checked defensive is known", function()
  fake.hp.player = 20; fake.known = false; assert(E:Evaluate("lowHealth", 1) == false) end),
T("low health: unreadable cooldown counts as not ready", function()
  fake.hp.player = 20; fake.cd = {}; assert(E:Evaluate("lowHealth", 1) == false) end),
T("low health: HealthPct nil out of a fight keeps hidden, no error", function()
  fake.hp.player = nil; fake.combat = false; assert(E:Evaluate("lowHealth", 1) == false) end),
T("interrupt: target casting and the spell usable", function()
  fake.usable = true; assert(E:Evaluate("interrupt", 1) == false)
  fake.casting = true; assert(E:Evaluate("interrupt", 2) == true)
  fake.usable = false; assert(E:Evaluate("interrupt", 3) == false) end),
T("interrupt: on cooldown is hidden", function()
  fake.usable = true; fake.casting = true; fake.cd = 8; assert(E:Evaluate("interrupt", 1) == false) end),
T("shield block: needs a shield, combat, off cooldown", function()
  fake.usable = true; fake.stance = 2; assert(E:Evaluate("shieldBlock", 1) == true)
  fake.shield = false; assert(E:Evaluate("shieldBlock", 2) == false); fake.shield = true
  fake.combat = false; assert(E:Evaluate("shieldBlock", 3) == false); fake.combat = true
  fake.cd = 3; assert(E:Evaluate("shieldBlock", 4) == false) end),
T("debuff: shows stacks and time left on the target", function()
  assert(E:Evaluate("sunder", 1) == false); fake.debuff = {stacks = 3, expires = 40}
  local s, i = E:Evaluate("sunder", 10); assert(s == true and i.stacks == 3 and i.remaining == 30) end),
T("sunder: stacks read without an end are not counted on once their time is over, nor after it was read as gone", function()
  fake.debuff = {stacks = 4, expires = nil}; assert(E:Evaluate("sunder", 10) == true)
  fake.debuff = nil; E:Evaluate("sunder", 11)
  E:OnCast(11597, 45); local _, i = E:Evaluate("sunder", 46); assert(i.stacks == 1)       -- 35 s later: from one
  fake.debuff = {stacks = 4, expires = nil}; E:Evaluate("sunder", 50)
  fake.debuff = false; assert(E:Evaluate("sunder", 51) == false)                          -- read: gone
  fake.debuff = nil; E:OnCast(11597, 52); _, i = E:Evaluate("sunder", 53); assert(i.stacks == 1) end),
T("battle shout: a hidden read out of a fight does not erase the shout you cast", function()
  E:OnCast(6673, 100); fake.combat = false
  ns.Detect.PlayerBuff = function() return false end                                      -- hidden, not "not there"
  DB:Alert("battleShout").combatOnly = true; E:Evaluate("battleShout", 101)
  fake.combat = true; assert(E:Evaluate("battleShout", 110) == false)
  fake.combat = false; ns.Detect.PlayerBuff = function() return nil end; E:Evaluate("battleShout", 111)
  fake.combat = true; assert(E:Evaluate("battleShout", 112) == true) end),                -- read and not there: ask
T("an alert whose evaluation fails is reported once and the others are still worked out", function()
  local ended, seen = 0, {}
  ns.Detect.End = function() ended = ended + 1 end
  ns.Detect.TargetCasting = function() error("refused field") end
  fake.usable = true; E:Subscribe(function(key, shown) seen[key] = shown end)
  E:Tick(5); E:Tick(6)
  local n = 0; for err in pairs(E.errors) do if err:find("refused field") then n = n + 1 end end
  assert(n == 1 and ended == 2 and seen.interrupt ~= true and seen.overpower == true) end),
T("sunder: urgent in the last seconds, by the setting; never without a readable end", function()
  assert(DB:Alert("sunder").threshold == 5)
  fake.debuff = {stacks = 5, expires = 40}
  local _, i = E:Evaluate("sunder", 34); assert(i.urgent == nil)
  _, i = E:Evaluate("sunder", 35); assert(i.urgent == true and i.stacks == 5)
  DB:Alert("sunder").threshold = 10; _, i = E:Evaluate("sunder", 31); assert(i.urgent == true)
  fake.debuff = {stacks = 5, expires = nil}; local s; s, i = E:Evaluate("sunder", 39); assert(s == true and i.urgent == nil)
  fake.debuff = false; assert(E:Evaluate("sunder", 39) == false) end),
T("sunder: subscribers hear when it turns urgent", function()
  local got = {}; E:Subscribe(function(key, _, info) if key == "sunder" then got[#got + 1] = info.urgent or false end end)
  fake.debuff = {stacks = 5, expires = 40}; E:Tick(30); E:Tick(34); E:Tick(36); E:Tick(37)
  assert(#got == 2 and got[1] == false and got[2] == true, #got) end),
T("rend and thunder clap: a reminder while missing from a live enemy target in combat", function()
  for _, key in ipairs({"rend", "thunderClap"}) do
    fake.debuff = false
    local s, i = E:Evaluate(key, 1); assert(s == true and i.missing == true and i.stacks == nil, key)
    assert(i.spellID == ns.Data.BY_KEY[key].spells[#ns.Data.BY_KEY[key].spells], key)
    fake.debuff = {stacks = 0, expires = 20}; assert(E:Evaluate(key, 1) == false, key); fake.debuff = false
    fake.combat = false; assert(E:Evaluate(key, 1) == false, key); fake.combat = true
    fake.enemy = false; assert(E:Evaluate(key, 1) == false, key)          -- no target, friendly or dead
    fake.enemy = nil; assert(E:Evaluate(key, 1) == false, key); fake.enemy = true
  end end),
T("rend missing with the debuffs hidden: there from your cast for its rank's time, on the enemy it was cast on", function()
  assert(E:Evaluate("rend", 1) == true)                                      -- hidden and never cast
  E:OnTarget("mobA", 5); E:OnCast(6546, 10)                                  -- rank 2: 12 s
  assert(E:Evaluate("rend", 21) == false and E:Evaluate("rend", 22.1) == true)
  E:OnCast(11574, 30); E:OnTarget("mobB", 31); assert(E:Evaluate("rend", 32) == true)
  E:OnTarget("mobA", 33); assert(E:Evaluate("rend", 34) == false)             -- back on the first: still running
  E:OnTarget("mobB", 60); E:OnTarget("mobA", 61); assert(E:Evaluate("rend", 62) == true)   -- run out and forgotten
  E:OnTarget(nil, 70); E:OnCast(11574, 71); assert(E:Evaluate("rend", 72) == false)        -- no GUID: this target only
  E:OnTarget(nil, 73); assert(E:Evaluate("rend", 74) == true) end),
T("a debuff cast the target dodged, parried or was missed by doesn't count, whichever is heard first", function()
  E:OnTarget("mobA", 1)
  E:OnCast(11574, 10); E:OnMiss("target", "PARRY", 10.05); assert(E:Evaluate("rend", 11) == true)      -- cast, then the parry
  E:OnMiss("target", "DODGE", 20); E:OnCast(11574, 20.05); assert(E:Evaluate("rend", 21) == true)      -- the dodge, then the cast
  E:OnCast(11574, 30); E:OnMiss("target", "MISS", 31); assert(E:Evaluate("rend", 32) == false)         -- a later miss: something else
  E:OnMiss("target", "BLOCK", 40); E:OnCast(11597, 40); local _, i = E:Evaluate("sunder", 41); assert(i.stacks == 1)   -- a block still lands
  E:OnCast(11597, 42); E:OnCast(11597, 44); E:OnMiss("target", "DODGE", 44.1)
  _, i = E:Evaluate("sunder", 45); assert(i.stacks == 2 and i.expires == 72)                           -- back to what it was
  E:OnCast(8198, 50); E:OnMiss("target", "MISS", 50); assert(E:Evaluate("thunderClap", 51) == false) end),   -- an area spell: the others were hit
T("another warrior's Sunder adds a stack on the enemy they target, their Thunder Clap counts for all; their Rend is their own", function()
  E:OnTarget("mobA", 1); E:OnCast(11597, 10)
  E:OnGroupCast(11597, 12, "mobA"); local _, i = E:Evaluate("sunder", 13); assert(i.stacks == 2 and i.expires == 42)
  E:OnGroupCast(11597, 14, "mobB"); E:OnGroupCast(11597, 15, nil, false); _, i = E:Evaluate("sunder", 16); assert(i.stacks == 2)
  E:OnGroupCast(11597, 17, nil, true); _, i = E:Evaluate("sunder", 18); assert(i.stacks == 3)      -- GUID hidden, but it is your target
  E:OnTarget("mobB", 19); _, i = E:Evaluate("sunder", 20); assert(i.stacks == 1)
  assert(E:Evaluate("thunderClap", 20) == true); E:OnGroupCast(11581, 21); assert(E:Evaluate("thunderClap", 22) == true)   -- at nobody known
  E:OnGroupCast(11581, 21, "mobA"); assert(E:Evaluate("thunderClap", 22) == true)                -- at an enemy that isn't yours
  E:OnGroupCast(11581, 21, "mobB"); assert(E:Evaluate("thunderClap", 22) == false)
  E:OnGroupCast(11574, 23, "mobB"); assert(E:Evaluate("rend", 24) == true)
  assert(E:Evaluate("demoShout", 25) == true); E:OnCast(11556, 30)                 -- yours: 45 s on every enemy
  assert(E:Evaluate("demoShout", 74) == false and E:Evaluate("demoShout", 75.1) == true)
  E:OnGroupCast(1160, 80, nil, true); assert(E:Evaluate("demoShout", 81) == false) end),
T("a count read from the game is built on, and dropped with the target; in a raid a miss on the target undoes nothing; the pull alert follows the rank", function()
  E:OnTarget("mobA", 1); fake.debuff = { stacks = 3, expires = 60 }
  local s, i = E:Evaluate("sunder", 10); assert(s == true and i.stacks == 3)
  fake.debuff = nil; E:OnCast(11597, 11); s, i = E:Evaluate("sunder", 12); assert(s == true and i.stacks == 4)
  E:OnTarget("mobB", 13); assert(E:Evaluate("sunder", 14) == false)                              -- mobA's count isn't mobB's
  IsInRaid = function() return true end
  E:OnCast(11597, 20); E:OnMiss("target", "DODGE", 20.05); s, i = E:Evaluate("sunder", 21); assert(s == true and i.stacks == 1)
  IsInRaid = nil
  IsInGroup = function() return true end; IsInRaid = function() return true end
  E:OnMiss("target", "DODGE", 25); fake.usable = false; fake.stance = 2
  assert(E:Evaluate("overpower", 26) == false)                                                   -- in a raid: whose attack was dodged?
  IsInGroup, IsInRaid = nil, nil; E:OnMiss("target", "DODGE", 25); assert(E:Evaluate("overpower", 26) == true)
  fake.usable, fake.enemies, fake.cd = true, 3, 0
  E:OnCast(6343, 30); assert(E:Evaluate("clapPull", 39) == false); assert(E:Evaluate("clapPull", 41) == true) end),    -- rank 1: 10 s
T("what one enemy avoided doesn't undo a cast on the next, and a buff seen out of a fight isn't believed gone inside one", function()
  E:OnTarget("mobA", 1); E:OnMiss("target", "DODGE", 10); E:OnTarget("mobB", 10.05); E:OnCast(11574, 10.1)
  assert(E:Evaluate("rend", 11) == false)
  fake.combat = false; E:OnCast(2687, 20); fake.buff = { expires = 30, duration = 10 }; assert(E:Evaluate("bloodrage", 21) == true)
  fake.combat = true; fake.buff = nil; assert(E:Evaluate("bloodrage", 22) == true)               -- hidden now, perhaps: the press's time holds
  fake.combat = false; assert(E:Evaluate("bloodrage", 23) == false) end),                        -- readable again and not there
T("thunder clap missing with the debuffs hidden: one cast counts for every enemy, by rank", function()
  E:OnTarget("mobA", 5); E:OnCast(8198, 10)                                  -- rank 2: 14 s
  E:OnTarget("mobB", 11); assert(E:Evaluate("thunderClap", 12) == false and E:Evaluate("thunderClap", 24.1) == true)
  fake.debuff = { stacks = 0, expires = 99 }; assert(E:Evaluate("thunderClap", 25) == false) end),   -- readable: the game's answer
T("fear break: Berserker Rage ready while feared, sapped or incapacitated", function()
  fake.usable = true; assert(E:Evaluate("fearBreak", 1) == false)
  for _, kind in ipairs({"FEAR", "SAP", "INCAPACITATE"}) do
    fake.wrong = {[kind] = true}; local s, i = E:Evaluate("fearBreak", 1); assert(s == true and i.spellID == 18499, kind)
  end
  fake.wrong = {STUN = true, ROOT = true}; assert(E:Evaluate("fearBreak", 1) == false)
  fake.wrong = {FEAR = true}; fake.cd = 20; assert(E:Evaluate("fearBreak", 1) == false); fake.cd = 0
  fake.cd = {}; assert(E:Evaluate("fearBreak", 1) == false); fake.cd = 0          -- cooldown unreadable
  fake.usable = false; assert(E:Evaluate("fearBreak", 1) == false); fake.usable = true
  fake.wrong = nil; assert(E:Evaluate("fearBreak", 1) == false)                    -- unreadable
  assert(DB:Alert("fearBreak").opacity == 1) end),
T("rage dump: enough rage in combat with nothing queued names Heroic Strike", function()
  assert(DB:Alert("rageDump").threshold == 80)
  fake.rage = 79; assert(E:Evaluate("rageDump", 1) == false)
  fake.rage = 80; local s, i = E:Evaluate("rageDump", 1); assert(s == true and i.spellID == 25286)
  DB:Alert("rageDump").threshold = 95; assert(E:Evaluate("rageDump", 1) == false); DB:Alert("rageDump").threshold = 80
  fake.combat = false; assert(E:Evaluate("rageDump", 1) == false); fake.combat = true
  fake.queued = {[25286] = true}; assert(E:Evaluate("rageDump", 1) == false)
  fake.queued = {[845] = true}; assert(E:Evaluate("rageDump", 1) == false); fake.queued = false
  fake.rage = nil; assert(E:Evaluate("rageDump", 1) == false) end),                  -- unreadable, even if it was up
T("rage dump: Cleave with two enemies or more, in the highest rank known", function()
  fake.rage = 100; fake.enemies = 2
  local _, i = E:Evaluate("rageDump", 1); assert(i.spellID == 20569)
  fake.known = {[78] = true, [284] = true, [845] = true, [7369] = true}; E:OnSpells()
  _, i = E:Evaluate("rageDump", 1); assert(i.spellID == 7369)
  fake.enemies = 1; _, i = E:Evaluate("rageDump", 1); assert(i.spellID == 284)
  fake.enemies = nil; _, i = E:Evaluate("rageDump", 1); assert(i.spellID == 284)     -- count unreadable
  fake.enemies = 3; fake.known = {[78] = true}; E:OnSpells(); _, i = E:Evaluate("rageDump", 1); assert(i.spellID == 78)   -- no Cleave yet
  fake.known = {[845] = true}; E:OnSpells(); assert(E:Evaluate("rageDump", 1) == true)
  fake.enemies = 1; assert(E:Evaluate("rageDump", 1) == false) end),                  -- Cleave alone, one enemy
T("rage dump: subscribers hear when the spell to press changes", function()
  local got = {}; E:Subscribe(function(key, _, info) if key == "rageDump" then got[#got + 1] = info.spellID end end)
  fake.rage = 90; E:Tick(1); E:Tick(2); fake.enemies = 3; E:Tick(3)
  assert(#got == 2 and got[1] == 25286 and got[2] == 20569, #got) end),
T("taunt: ready, in combat, and the target is on another player", function()
  fake.usable = true; assert(E:Evaluate("taunt", 1) == false)
  fake.lost = true; local s, i = E:Evaluate("taunt", 1); assert(s == true and i.spellID == 355)
  fake.cd = 6; assert(E:Evaluate("taunt", 1) == false); fake.cd = 0
  fake.combat = false; assert(E:Evaluate("taunt", 1) == false); fake.combat = true
  fake.usable = false; assert(E:Evaluate("taunt", 1) == false); fake.usable = true
  assert(E:Evaluate("taunt", 1) == true)
  fake.lost = nil; assert(E:Evaluate("taunt", 2) == false) end),                      -- unreadable, even if it was up
T("combatOnly setting hides an alert out of combat", function()
  fake.usable = true; fake.combat = false; DB:Alert("execute").combatOnly = true
  assert(E:Evaluate("execute", 1) == false); fake.combat = true; assert(E:Evaluate("execute", 2) == true) end),
T("Test mode shows every enabled alert the character has, and nothing disabled", function()
  DB:Alert("rend").enabled = false; E:Test(true)
  for _, d in ipairs(ns.Data.ALERTS) do
    local s, i = E:Evaluate(d.key, 3); assert(s == (d.key ~= "rend"), d.key)
    if s and ns.Data.Timed(d) then assert(i.duration == 10 and i.remaining > 0 and i.remaining <= 10, d.key) end
  end
  E:Test(false); assert(E:Evaluate("execute", 3) == false) end),
T("the Overpower window opened by a dodge closes when the target changes", function()
  fake.stance = 2; IsInGroup = nil
  E:OnMiss("target", "DODGE", 10); local s, i = E:Evaluate("overpower", 11); assert(s == true and i.hintStance == 1)
  E:OnTarget("other", 11.5); assert(E:Evaluate("overpower", 12) == false) end),
T("a group member's Sunder on another enemy starts from one, not from the stacks read on your target", function()
  E:OnTarget("A", 1); fake.debuff = { stacks = 4, expires = 30 }; local s, i = E:Evaluate("sunder", 2); assert(i.stacks == 4)
  E:OnGroupCast(11597, 3, "B", false)
  fake.debuff = nil; E:OnTarget("B", 4); s, i = E:Evaluate("sunder", 5); assert(s == true and i.stacks == 1, i and i.stacks)
  E:OnTarget("A", 6); E:OnGroupCast(11597, 7, "A", true)                         -- on your own target the read count is the start
  fake.debuff = { stacks = 4, expires = 30 }; E:Evaluate("sunder", 8); fake.debuff = nil
  E:OnGroupCast(11597, 9, "A", true); s, i = E:Evaluate("sunder", 10); assert(i.stacks == 5, i.stacks) end),
T("a debuff read without its end is kept for one duration, no longer; one with an end keeps its urgency true", function()
  DB:Alert("sunder").threshold = 5
  fake.debuff = { stacks = 0 }; local s, i = E:Evaluate("sunder", 10); assert(s == true and i.duration == 30)
  fake.debuff = nil; assert(E:Evaluate("sunder", 30) == true); assert(E:Evaluate("sunder", 41) == false)
  E:OnTarget("x", 50); fake.debuff = { stacks = 3, expires = 80 }; s, i = E:Evaluate("sunder", 51); assert(not i.urgent)
  fake.debuff = nil; s, i = E:Evaluate("sunder", 60); assert(s == true and not i.urgent)
  s, i = E:Evaluate("sunder", 76); assert(s == true and i.urgent == true and math.abs(i.remaining - 4) < 0.01) end),
T("a shout given before the pull is known in the fight, though the reminder shows in fights only; death clears it", function()
  DB:Alert("battleShout").combatOnly = true; DB:Alert("battleShout").threshold = 3
  fake.combat = false; fake.buff = { expires = 150, duration = 180 }
  assert(E:Evaluate("battleShout", 10) == false)                                 -- out of a fight: not shown, but read
  fake.combat = true; fake.buff = nil; ns.Detect.PlayerBuff = function() return false end      -- the fight hides it
  assert(E:Evaluate("battleShout", 20) == false)                                 -- still 130 s left
  assert(E:Evaluate("battleShout", 148) == true)
  ns.Detect.Dead = function() return true end; fake.quiet = true; E:Evaluate("battleShout", 21)
  ns.Detect.Dead = function() return false end; fake.quiet = false
  assert(E:Evaluate("battleShout", 22) == true) end),                            -- raised in the fight: it is gone
T("a subscriber that fails is reported once and the others are still told", function()
  local seen, told = {}, 0
  geterrorhandler = function() return function(err) seen[#seen + 1] = err end end
  E:Subscribe(function(key) if key == "execute" then error("boom") end end)
  E:Subscribe(function(key) if key == "execute" then told = told + 1 end end)
  fake.usable = true; E:Tick(1); fake.usable = false; E:Tick(2)
  geterrorhandler = nil
  local booms = 0
  for _, err in ipairs(seen) do if err:find("boom") then booms = booms + 1; assert(err:find("^Rageborn: ")) end end
  assert(booms == 1 and told == 2, booms .. " " .. told) end),
T("a tick opens and closes the shared reads", function()
  local opened, closed = 0, 0
  ns.Detect.Begin = function() opened = opened + 1 end; ns.Detect.End = function() closed = closed + 1 end
  E:Tick(1); assert(opened == 1 and closed == 1) end),
T("subscribers are told only on change", function()
  local calls = {}; E:Subscribe(function(key, shown) if key == "execute" then calls[#calls + 1] = shown end end)
  fake.usable = true; E:Tick(1); E:Tick(2); fake.usable = false; E:Tick(3); E:Tick(4)
  assert(#calls == 2 and calls[1] == true and calls[2] == false, #calls) end),
T("subscribers hear about a stack change while shown", function()
  local n = 0; E:Subscribe(function(key) if key == "sunder" then n = n + 1 end end)
  fake.debuff = {stacks = 1, expires = 40}; E:Tick(1); fake.debuff = {stacks = 2, expires = 45}; E:Tick(2); E:Tick(3)
  assert(n == 2, n) end),
T("a failing subscriber does not stop the others", function()
  local got; E:Subscribe(function() error("boom") end); E:Subscribe(function(key) if key == "execute" then got = true end end)
  fake.usable = true; E:Tick(1); assert(got) end),
D("TargetDebuff: found, read and absent (false), or unreadable (nil)", function(Detect)
  local secret = Stub.secret()
  UnitExists = function() return true end
  auras({ {spellId = 5}, {spellId = 772, applications = 0, expirationTime = 30} })
  local stacks, expires = Detect.TargetDebuff({772}); assert(stacks == 0 and expires == 30)
  auras({ {spellId = 5}, {spellId = 6} }); assert(Detect.TargetDebuff({772}) == false)
  auras({}); assert(Detect.TargetDebuff({772}) == false)                           -- no debuffs at all
  auras({ {spellId = 5}, {spellId = secret} }); assert(Detect.TargetDebuff({772}) == nil)
  auras({ {spellId = secret}, {spellId = 772, applications = secret, expirationTime = secret} })
  stacks, expires = Detect.TargetDebuff({772}); assert(stacks == 0 and expires == nil)
  auras({ {spellId = 5}, secret }); assert(Detect.TargetDebuff({772}) == nil)        -- the entry itself is hidden
  C_UnitAuras = { GetAuraDataByIndex = function() error("blocked") end }; assert(Detect.TargetDebuff({772}) == nil)
  C_UnitAuras = nil; assert(Detect.TargetDebuff({772}) == nil)
  auras({}); UnitExists = function() return false end; assert(Detect.TargetDebuff({772}) == nil)
  UnitExists = function() return secret end; assert(Detect.TargetDebuff({772}) == nil) end),
D("TargetEnemy: attackable and known to be alive", function(Detect)
  assert(Detect.TargetEnemy() == false)
  UnitCanAttack = function() return true end; assert(Detect.TargetEnemy() == false)      -- dead or not: unknown
  UnitIsDead = function() return Stub.secret() end; assert(Detect.TargetEnemy() == false)
  UnitIsDead = function() return false end; assert(Detect.TargetEnemy() == true)
  UnitIsDead = function() return true end; assert(Detect.TargetEnemy() == false) end),
D("TargetLost: only when the enemy is known to be on another friendly player", function(Detect)
  local f = { attack = true, combat = true, exists = true, me = false, player = true, friend = true }
  UnitCanAttack = function() return f.attack end; UnitAffectingCombat = function() return f.combat end
  UnitExists = function() return f.exists end; UnitIsUnit = function() return f.me end
  UnitIsPlayer = function() return f.player end; UnitIsFriend = function() return f.friend end
  assert(Detect.TargetLost() == true)
  for _, k in ipairs({"attack", "combat", "exists", "player", "friend"}) do
    f[k] = false; assert(Detect.TargetLost() == false, k); f[k] = true
  end
  f.me = true; assert(Detect.TargetLost() == false); f.me = false                     -- it is on you
  for _, k in ipairs({"exists", "me", "player", "friend"}) do
    f[k] = Stub.secret(); assert(Detect.TargetLost() == nil, k)
    f[k] = nil; assert(Detect.TargetLost() == nil, k); f[k] = (k ~= "me")
  end
  UnitIsUnit = nil; assert(Detect.TargetLost() == nil) end),
D("Rage: the plain number, else the percent, else nil", function(Detect)
  assert(Detect.Rage() == nil)
  UnitPower = function(unit, kind) assert(unit == "player" and kind == 1); return 42 end; assert(Detect.Rage() == 42)
  UnitPower = function() return Stub.secret() end; assert(Detect.Rage() == nil)
  CurveConstants = { ScaleTo100 = {} }; UnitPowerPercent = function() return 85 end; assert(Detect.Rage() == 85)
  UnitPowerPercent = function() return Stub.secret() end; assert(Detect.Rage() == nil) end),
D("Afflictions: a ..._MECHANIC kind counts as the kind itself", function(Detect)
  local kinds = { "FEAR_MECHANIC", "STUN_MECHANIC", "SAP", Stub.secret() }
  C_LossOfControl = { GetActiveLossOfControlDataCount = function() return #kinds end,
                      GetActiveLossOfControlData = function(i) return { locType = kinds[i] } end }
  local set = Detect.Afflictions(); C_LossOfControl = nil
  assert(set.FEAR and set.STUN and set.SAP and not set.FEAR_MECHANIC) end),
T("test mode counts down only where the alert has time to count in a fight", function()
  E:Test(true)
  local s, i = E:Evaluate("overpower", 3); assert(s and i.expires == 10 and i.duration == 10 and i.remaining == 7)
  s, i = E:Evaluate("execute", 3); assert(s and i.test and i.expires == nil and i.duration == nil)
  s, i = E:Evaluate("lowHealth", 3); assert(s and i.expires == nil)
  s, i = E:Evaluate("sunder", 3); assert(s and i.expires == 10 and i.stacks == 2) end),
T("an alert kept through a moment the game can't be read keeps the spell it showed", function()
  fake.known = { [6552] = true, [72] = true }; fake.casting = true
  ns.Detect.Usable = function(id) return id == 6552 end                          -- Pummel can be pressed, Shield Bash can't
  local s, i = E:Evaluate("interrupt", 1); assert(s and i.spellID == 6552)
  ns.Detect.Usable = function() return nil end                                   -- hidden for a moment
  s, i = E:Evaluate("interrupt", 2); assert(s and i.spellID == 6552) end),       -- not Shield Bash, the first in the list
D("a buff whose fields the client refuses to hand over is 'can't tell', not an error", function(Detect)
  C_UnitAuras = { GetPlayerAuraBySpellID = function() return setmetatable({}, { __index = function() error("refused") end }) end }
  assert(Detect.PlayerBuff({ 12880 }) == false) end),
}

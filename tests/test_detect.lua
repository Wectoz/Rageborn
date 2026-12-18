-- The real Detect over a fake client: what it answers when the game hides a value, refuses a
-- call or lacks one. Every global a test sets is cleared before the next.
local base = Stub.load("Util.lua", {})
local SET = { "C_Spell", "C_UnitAuras", "C_NamePlate", "C_LossOfControl", "UnitCastingInfo", "UnitChannelInfo", "UnitPower",
              "UnitPowerPercent", "CurveConstants", "GetSpellBaseCooldown", "UnitExists", "UnitCanAttack", "UnitHealth",
              "UnitAffectingCombat", "UnitIsDead", "UnitIsDeadOrGhost", "InCombatLockdown", "GetUnitSpeed", "UnitGUID" }
local secret = Stub.secret()
local function D(name, fn)
  return {name, function()
    for _, g in ipairs(SET) do _G[g] = nil end
    local clock = GetTime
    local ok, err = pcall(fn, Stub.load("Detect.lua", { U = base.U }).Detect)
    for _, g in ipairs(SET) do _G[g] = nil end
    GetTime = clock
    assert(ok, err)
  end}
end

return {
D("a target's cast with a hidden name still counts as a cast; no cast, a failed call or no such call does not", function(Detect)
  assert(Detect.TargetCasting() == false)                                     -- this client has neither call
  UnitCastingInfo = function() return nil end; UnitChannelInfo = function() return nil end
  assert(Detect.TargetCasting() == false)
  UnitCastingInfo = function() return "Fireball" end; assert(Detect.TargetCasting() == true)
  UnitCastingInfo = function() return secret, secret, secret, secret, secret, secret, secret, secret end
  assert(Detect.TargetCasting() == true)
  UnitCastingInfo = function() error("refused") end; assert(Detect.TargetCasting() == false)
  UnitChannelInfo = function() return secret end; assert(Detect.TargetCasting() == true) end),
D("a cast the game plainly marks as not interruptible is left alone, a cast and a channel each at their own place", function(Detect)
  UnitChannelInfo = function() return nil end
  UnitCastingInfo = function() return "Fireball", "", 1, 0, 1, false, "id", true end; assert(Detect.TargetCasting() == false)
  UnitCastingInfo = function() return "Fireball", "", 1, 0, 1, false, "id", false end; assert(Detect.TargetCasting() == true)
  UnitCastingInfo = function() return secret, "", 1, 0, 1, false, "id", true end; assert(Detect.TargetCasting() == false)
  UnitCastingInfo = function() return nil end
  UnitChannelInfo = function() return "Drain", "", 1, 0, 1, false, true end; assert(Detect.TargetCasting() == false)
  UnitChannelInfo = function() return "Drain", "", 1, 0, 1, false, false end; assert(Detect.TargetCasting() == true) end),
D("a hidden cooldown is reckoned for every rank of the ability from the one rank that was cast", function(Detect)
  local now = 100
  GetTime = function() return now end
  local NAMES = { [6552] = "Pummel", [6554] = "Pummel", [72] = "Shield Bash" }
  C_Spell = { GetSpellCooldown = function() return { startTime = secret, duration = secret } end,
              GetSpellName = function(id) return NAMES[id] end }
  GetSpellBaseCooldown = function() return 10000 end
  Detect.NoteCast(6554, 99)
  assert(Detect.CooldownLeft(6554) == 9 and Detect.CooldownLeft(6552) == 9)   -- the lower rank is not "ready"
  assert(Detect.CooldownLeft(72) == 0)                                        -- another ability
  now = 110; assert(Detect.CooldownLeft(6552) == 0)
  Detect.NoteCast(6552, 108); Detect.NoteCast(6554, 90)                       -- after a reload: the older rank given back last
  assert(Detect.CooldownLeft(6554) == 8) end),                                -- the newest cast stands
D("a cast noted before the client can name the spell is still found once it can", function(Detect)
  GetTime = function() return 100 end
  local name
  C_Spell = { GetSpellCooldown = function() return { startTime = secret, duration = secret } end,
              GetSpellName = function() return name end }
  GetSpellBaseCooldown = function() return 10000 end
  Detect.NoteCast(6552, 98); name = "Pummel"
  assert(Detect.CooldownLeft(6552) == 8) end),
D("a debuff whose field the client refuses with an error makes the list unreadable, not the tick fail", function(Detect)
  UnitExists = function() return true end
  C_UnitAuras = { GetAuraDataByIndex = function() return setmetatable({}, { __index = function() error("no") end }) end }
  Detect.Begin(); assert(Detect.TargetDebuff({ 7386 }) == nil); Detect.End() end),
D("when the game says no cooldown is running, the spell is ready, whatever was reckoned from the cast", function(Detect)
  GetTime = function() return 100 end
  local active = true
  C_Spell = { GetSpellCooldown = function() return { startTime = secret, duration = secret, isActive = active } end }
  GetSpellBaseCooldown = function() return 60000 end
  Detect.NoteCast(871, 90); assert(Detect.CooldownLeft(871) == 50)
  active = false; assert(Detect.CooldownLeft(871) == 0)                       -- reset, or shortened by a talent
  active = secret; assert(Detect.CooldownLeft(871) == 50) end),               -- a hidden flag says nothing
D("a readable cooldown is taken as it is, the global cooldown as ready", function(Detect)
  GetTime = function() return 100 end
  C_Spell = { GetSpellCooldown = function(id) return id == 1 and { startTime = 99.5, duration = 1.5 } or { startTime = 80, duration = 30 } end }
  assert(Detect.CooldownLeft(1) == 0 and Detect.CooldownLeft(2) == 10) end),
D("rage that is hidden is 'can't tell', not zero; the percent is used where the client gives it plainly", function(Detect)
  UnitPower = function() return secret end; assert(Detect.Rage() == nil)
  CurveConstants = { ScaleTo100 = 1 }; UnitPowerPercent = function() return 64 end; assert(Detect.Rage() == 64)
  UnitPower = function() return 30 end; assert(Detect.Rage() == 30) end),
D("within a tick the costly reads are made once; outside one, every time", function(Detect)
  local plates, auras, fights = 0, 0, 0
  C_NamePlate = { GetNamePlates = function() plates = plates + 1; return { { namePlateUnitToken = "nameplate1" } } end }
  UnitCanAttack = function() return true end; UnitAffectingCombat = function() return true end; UnitIsDead = function() return false end
  UnitExists = function() return true end
  C_UnitAuras = { GetAuraDataByIndex = function(unit, i)
    if unit == "target" and i == 1 then auras = auras + 1; return { spellId = 7386, applications = 3, expirationTime = 50 } end end }
  InCombatLockdown = function() fights = fights + 1; return true end
  Detect.Begin()
  for _ = 1, 3 do
    assert(Detect.Enemies() == 1 and Detect.InCombat() == true)
    assert(Detect.TargetDebuff({ 7386 }) == 3 and Detect.TargetDebuff({ 772 }) == false)
  end
  assert(plates == 1 and auras == 1 and fights == 1)
  Detect.End()
  Detect.Enemies(); Detect.Enemies(); assert(plates == 3)
  Detect.Begin(); Detect.Enemies(); Detect.End(); assert(plates == 4) end),         -- a new tick asks afresh
D("the target's debuffs: found, read and absent, or can't tell when one is hidden or the list breaks off", function(Detect)
  UnitExists = function() return true end
  local list
  C_UnitAuras = { GetAuraDataByIndex = function(_, i) local a = list[i]; if a == "refuse" then error("no") end return a end }
  list = { { spellId = 1 }, { spellId = 7386, applications = 2, expirationTime = 40 } }
  local stacks, expires = Detect.TargetDebuff({ 7386 }); assert(stacks == 2 and expires == 40)
  assert(Detect.TargetDebuff({ 772 }) == false)
  list = { { spellId = secret } }; assert(Detect.TargetDebuff({ 772 }) == nil)
  list = { { spellId = 1 }, "refuse" }; assert(Detect.TargetDebuff({ 772 }) == nil and Detect.TargetDebuff({ 1 }) == 0)
  UnitExists = function() return false end; assert(Detect.TargetDebuff({ 1 }) == nil) end),
D("a nameplate that refuses its unit is skipped; an enemy whose fight is hidden counts", function(Detect)
  local refusing = setmetatable({}, { __index = function() error("restricted") end })
  C_NamePlate = { GetNamePlates = function() return { { namePlateUnitToken = "a" }, refusing, { namePlateUnitToken = "b" } } end }
  UnitCanAttack = function() return true end; UnitIsDead = function() return false end
  UnitAffectingCombat = function(unit) if unit == "a" then return secret end return true end
  assert(Detect.Enemies() == 2) end),
D("status names each read as readable, hidden, nothing there, refused or missing", function(Detect)
  UnitHealth = function(unit) if unit == "player" then return secret end return nil end
  UnitPower = function() return 40 end
  UnitCastingInfo = function() error("no") end
  local by = {}
  for _, row in ipairs(Detect.Status()) do by[row[1]] = row[2] end
  assert(by.health == "hidden" and by.targetHealth == "none" and by.rage == "plain" and by.cast == "refused" and by.guid == "missing")
  local L = Stub.load("Locale.lua", {}).L
  for what, state in pairs(by) do assert(rawget(L, "STATUS_" .. what) and rawget(L, "STATUS_IS_" .. state), what) end end),
D("Dead is true for a dead or ghost player only", function(Detect)
  assert(Detect.Dead() == false)
  UnitIsDeadOrGhost = function() return true end; assert(Detect.Dead() == true) end),
}

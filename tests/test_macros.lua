-- The macro library: its data, and Create against a fake of the game's macro list.
local inCombat, unknown, mine, made, offHand, bags, mainHand = false, nil, {}, nil, nil, {}, nil
local ITEMS = { [10] = { "Worn Buckler", "INVTYPE_SHIELD" }, [11] = { "Rusty Sword", "INVTYPE_WEAPON" }, [12] = { "Big Axe", "INVTYPE_2HWEAPON" } }
InCombatLockdown = function() return inCombat end
IsPlayerSpell = function(id) return id ~= unknown end
local acct, refuse = {}, false            -- the General list; refuse: the game turns CreateMacro down
GetNumMacros = function() return #acct, #mine end
GetMacroInfo = function(i) if i <= 120 then return acct[i] end return mine[i - 120] end
CreateMacro = function(...) if refuse then error("too many macros") end made = { ... }; return 121 end
GetInventoryItemID = function(_, slot) if slot == 17 then return offHand end return mainHand end
C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, ITEMS[id][2] end,
           GetItemNameByID = function(id) return ITEMS[id][1] end }
C_Container = { GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
                GetContainerItemID = function(bag, slot) return bags[bag][slot] or nil end }

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Detect.lua", "Bars.lua", "Macros.lua"}) do Stub.load(f, ns) end
local Macros, Bars, L = ns.Macros, ns.Bars, ns.L
local function fresh()
  inCombat, unknown, mine, made, offHand, bags, mainHand = false, nil, {}, nil, nil, {}, nil
  acct, refuse, Constants, MAX_CHARACTER_MACROS, MAX_ACCOUNT_MACROS = { "a", "b", "c" }, false, nil, nil, nil
end
local function offered() local n = 0; for _, m in ipairs(Macros.LIST) do if not m.without then n = n + 1 end end return n end
local function refused(key, err, scope)
  local ok, got, have, max = Macros.Create(key, scope)
  assert(ok == false and got == err, tostring(got)); assert(made == nil, "a macro was created")
  return have, max
end
local function fill(list, n) for i = 1, n do list[i] = "m" .. i end end

return {
{"every body is at most 255 characters and every name fits the game's 16", function()
  for _, m in ipairs(Macros.LIST) do
    assert(#m.body + 40 <= 255, m.key)            -- 40: room for long item names; Body checks the real text
    assert(#("RB " .. m.name) <= 16, m.key)
  end end},
{"on another language's client the bodies use its spell names; a name the client lacks stays English", function()
  fresh()
  local german = { [7384] = "Überwältigen", [2457] = "Kampfhaltung", [2565] = "Schildblock", [72] = "Schildhieb" }
  C_Spell = { GetSpellName = function(id) return german[id] end }
  assert(Macros.Body(Macros.BY_KEY.overpowerAny) == "#showtooltip Überwältigen\n/startattack\n/cast [nostance:1] Kampfhaltung; Überwältigen")
  local body = Macros.Body(Macros.BY_KEY.shieldBash)
  assert(body:find("/cast [stance:1/2] Schildhieb; Defensive Stance", 1, true) and body:find("[noworn:Shields]", 1, true), body)
  GetItemSubClassInfo = function(class, sub) return class == 4 and sub == 6 and "Schilde" or nil end
  assert(Macros.Body(Macros.BY_KEY.shieldBash):find("[noworn:Schilde]", 1, true)); GetItemSubClassInfo = nil
  C_Spell = { GetSpellName = function(id) return "zz" .. id end }
  for _, m in ipairs(Macros.LIST) do      -- every spell a body names is translated: no capitalised word is left
    local left = Macros.Body(m):gsub("%b[]", ""):match("%u%l+")
    assert(not left, m.key .. ": " .. tostring(left))
  end
  C_Spell = nil
  assert(Macros.Body(Macros.BY_KEY.overpowerAny):find("Battle Stance; Overpower", 1, true)) end},
{"every body parses to at least one spell", function()
  for _, m in ipairs(Macros.LIST) do assert(m.gear or #Bars.MacroSpells(m.body) > 0, m.key) end end},
{"every macro has a description, every required spell a list, every refusal a text", function()
  for _, m in ipairs(Macros.LIST) do
    assert(rawget(L, "MACRO_" .. m.key), m.key)
    for _, s in ipairs(m.requires) do assert(Macros.SPELLS[s], m.key .. " " .. s) end
  end
  for _, k in ipairs({"ERR_IN_COMBAT", "ERR_MACROS_FULL", "ERR_ACCOUNT_MACROS_FULL", "MACRO_ADDED_account", "MACRO_ADDED_character",
                     "MACRO_EXISTS_account", "MACRO_EXISTS_character", "MACRO_SCOPE_account", "MACRO_SCOPE_character", "ERR_MACRO_EXISTS", "ERR_NO_MACRO", "MACRO_NEEDS_SHIELD"}) do
    assert(rawget(L, k), k)
  end end},
{"Available hides macros with an unknown spell", function()
  fresh(); assert(#Macros.Available(ns.Detect.IsKnown) == offered())
  unknown = 355                                   -- Taunt
  local list = Macros.Available(ns.Detect.IsKnown)
  assert(#list == offered() - 2)
  for _, m in ipairs(list) do assert(m.key ~= "tauntMouseover" and m.key ~= "tauntAll") end
  unknown = 20252; local low = {}                 -- Intercept not learned yet: the plain Charge is offered instead
  for _, m in ipairs(Macros.Available(function(id) return id ~= 20252 and id ~= 20616 and id ~= 20617 end)) do low[m.key] = true end
  assert(low.chargeOnly and not low.chargeIntercept and not low.interceptAny) end},
{"with unlearned, Available lists the macros for spells not learned too, and Missing names those spells", function()
  fresh(); unknown = 355                          -- Taunt
  local seen = {}
  for _, m in ipairs(Macros.Available(ns.Detect.IsKnown, nil, true)) do seen[m.key] = true end
  assert(seen.tauntMouseover and seen.tauntAll and not seen.chargeOnly)
  local missing = Macros.Missing(Macros.BY_KEY.tauntAll, ns.Detect.IsKnown)
  assert(#missing == 1 and missing[1] == "taunt" and Macros.SpellName("taunt") == "Taunt")
  assert(#Macros.Missing(Macros.BY_KEY.chargeIntercept, ns.Detect.IsKnown) == 0)
  -- nothing learned: every macro, each naming its spells in its own order
  local none = function() return false end
  assert(#Macros.Available(none, nil, true) == #Macros.LIST and #Macros.Available(none) == 0)
  missing = Macros.Missing(Macros.BY_KEY.rageShout, none)
  assert(missing[1] == "bloodrage" and missing[2] == "battleShout" and #missing == 2)
  -- the macro for before Intercept goes once Intercept is known, here too
  local low = {}
  for _, m in ipairs(Macros.Available(function(id) return id == 20252 end, nil, true)) do low[m.key] = true end
  assert(not low.chargeOnly and low.chargeIntercept and low.shieldSlam)
  -- a spec tab still narrows the list
  assert(#Macros.Available(none, "prot", true) < #Macros.LIST)
  C_Spell = { GetSpellName = function(id) return id == 355 and "Spott" or nil end }
  assert(Macros.SpellName("taunt") == "Spott" and Macros.SpellName("charge") == "Charge"); C_Spell = nil end},
{"a spec tab lists that spec's macros and the ones for every spec", function()
  fresh(); local all, prot = Macros.Available(ns.Detect.IsKnown), Macros.Available(ns.Detect.IsKnown, "prot")
  local seen = {}; for _, m in ipairs(prot) do seen[m.key] = true end
  assert(#prot < #all and seen.revengeAny and seen.chargeIntercept and not seen.whirlwindAny)
  for _, m in ipairs(Macros.LIST) do
    for _, s in ipairs(m.spec or {}) do assert(s == "arms" or s == "fury" or s == "prot", m.key) end
  end end},
{"Charge macros allow Defensive Stance only with the Vanguard talent", function()
  fresh(); assert(Macros.Body(Macros.BY_KEY.chargeIntercept):find("[nocombat,stance:1/2] Charge", 1, true))
  unknown = 1310317
  local body = Macros.Body(Macros.BY_KEY.chargeMouseover)
  assert(body:find("[nocombat,nostance:1] Battle Stance", 1, true) and not body:find("<", 1, true) and not body:find("1/2", 1, true))
  assert(body:find("[combat,nostance:3] Berserker Stance", 1, true) and not body:find("/startattack", 1, true)) end},     -- it switches, and leaves your target alone
{"a macro's icon is its main spell, at the rank the character knows", function()
  fresh(); assert(Macros.IconSpell(Macros.BY_KEY.overpowerAny, ns.Detect.IsKnown) == 11585)
  assert(Macros.IconSpell(Macros.BY_KEY.burst, ns.Detect.IsKnown) == 12328 and Macros.IconSpell(Macros.BY_KEY.rageShout, ns.Detect.IsKnown) == 25289)
  assert(Macros.IconSpell(Macros.BY_KEY.overpowerAny, function(id) return id == 7384 end) == 7384) end},
{"a lower rank is enough", function()
  fresh(); assert(#Macros.Available(function(id) return id == 6673 or id == 2687 end) == 1) end},
{"Create refuses in combat", function() fresh(); inCombat = true; refused("rageShout", "ERR_IN_COMBAT") end},
{"Create refuses when the character list is full, at the size the client gives, and says the count", function()
  fresh(); Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30 } }
  fill(mine, 30); local have, max = refused("rageShout", "ERR_MACROS_FULL"); assert(have == 30 and max == 30)
  fresh(); MAX_CHARACTER_MACROS = 18; fill(mine, 18); refused("rageShout", "ERR_MACROS_FULL") end},
{"18 character macros is not full on a client that allows 30 (the bug: an old guess of 18)", function()
  fresh(); Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30 } }
  fill(mine, 18); assert(Macros.Create("rageShout") == true and made[4] == true)
  -- a client that names no size: Create asks the game instead of guessing
  fresh(); fill(mine, 25); assert(Macros.Create("rageShout") == true)
  fresh(); fill(mine, 25); refuse = true; local have, max = refused("rageShout", "ERR_MACROS_FULL"); assert(have == 25 and max == nil)
  fresh(); fill(mine, 3); refuse = true; refused("rageShout", "ERR_NO_MACRO") end},
{"Create puts the macro in General when asked, or when the profile says so", function()
  fresh(); assert(Macros.Create("rageShout", "account") == true and made[1] == "RB Rage Shout" and made[4] == false)
  local keep = ns.DB; ns.DB = { Profile = function() return { macroScope = "account" } end }
  fresh(); assert(Macros.Scope() == "account" and Macros.Create("rageShout") == true and made[4] == false)
  ns.DB = { Profile = function() return { macroScope = "bogus" } end }
  fresh(); assert(Macros.Scope() == "character" and Macros.Create("rageShout") == true and made[4] == true)
  ns.DB = keep
  fresh(); Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30 } }
  fill(acct, 120); local have, max = refused("rageShout", "ERR_ACCOUNT_MACROS_FULL", "account"); assert(have == 120 and max == 120)
  assert(Macros.Create("rageShout", "character") == true) end},
{"Create refuses a duplicate name in either list, and Exists says which", function()
  fresh(); mine = { "x", "RB Rage Shout" }; refused("rageShout", "ERR_MACRO_EXISTS"); refused("rageShout", "ERR_MACRO_EXISTS", "account")
  assert(Macros.Exists(Macros.BY_KEY.rageShout) == "character")
  fresh(); acct[2] = "RB Rage Shout"; refused("rageShout", "ERR_MACRO_EXISTS")
  assert(Macros.Exists(Macros.BY_KEY.rageShout) == "account")
  fresh(); assert(Macros.Exists(Macros.BY_KEY.rageShout) == nil) end},
{"Create refuses an unknown key", function() fresh(); refused("nope", "ERR_NO_MACRO"); refused(nil, "ERR_NO_MACRO") end},
{"Create refuses when the macro list can't be read", function()
  fresh(); local keep = GetNumMacros; GetNumMacros = nil; refused("rageShout", "ERR_NO_MACRO"); GetNumMacros = keep end},
{"Create calls CreateMacro with a per-character macro", function()
  fresh(); assert(Macros.Create("rageShout") == true)
  assert(made[1] == "RB Rage Shout" and made[3] == Macros.BY_KEY.rageShout.body and made[4] == true) end},
{"a shield macro needs a shield, and names the one in the bags or the off hand", function()
  fresh(); bags = { [0] = { 11 }, [2] = { false, 11 } }; refused("shieldBash", "MACRO_NEEDS_SHIELD")
  assert(Macros.Body(Macros.BY_KEY.shieldBash):find("<shield>", 1, true))     -- the template is still shown
  bags[2][3] = 10
  assert(Macros.Create("shieldWall") == true and made[3]:find("17 Worn Buckler\n", 1, true), made[3])
  assert(not made[3]:find("<", 1, true))
  bags = {}; offHand = 10
  assert(select(2, Macros.Body(Macros.BY_KEY.shieldBash)) == nil) end},
{"a shield macro equips a one-hander too when the character has one, and goes without when not", function()
  fresh(); offHand = 10
  assert(not Macros.Body(Macros.BY_KEY.shieldWall):find("16", 1, true))          -- none: the shield alone
  mainHand = 12; bags = { [1] = { 11 } }
  local body, why = Macros.Body(Macros.BY_KEY.shieldWall)
  assert(why == nil and body:find("16 Rusty Sword\n/equipslot [noworn:Shields] 17 Worn Buckler\n", 1, true), body) end},
{"the weapon swap needs all three items; a body over 255 characters is refused", function()
  fresh(); offHand = 10; mainHand = 11; refused("weaponSwap", "MACRO_NEEDS_WEAPONS")
  bags = { [0] = { 12 } }
  assert(Macros.Create("weaponSwap") == true)
  assert(made[3] == "#showtooltip Defensive Stance\n/equipslot [mod:shift] 16 Big Axe\n/equipslot [nomod:shift] 16 Rusty Sword\n/equipslot [nomod:shift] 17 Worn Buckler", made[3])
  made = nil; ITEMS[10][1] = ("Shield of Many Words "):rep(9); refused("weaponSwap", "MACRO_TOO_LONG"); ITEMS[10][1] = "Worn Buckler" end},
}

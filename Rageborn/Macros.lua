local ADDON, ns = ...

-- Rageborn: ready-made macros, as data. A new macro is a new entry in LIST plus its
-- description in Locale.lua (MACRO_<key>).
--
--   key       unique id
--   name      the macro is created as "RB <name>" (the game allows 16 characters)
--   body      the macro text; <shield> becomes the name of a shield the character carries,
--             <onehand> and <twohand> a one-handed and a two-handed weapon (a line with <onehand>
--             is left out when there is none, except in a gear macro)
--             <charge> the stances Charge works in: 1, or 1/2 with the Vanguard talent
--   requires  SPELLS keys; one rank of each is known when the character can use the macro
--   icon      SPELLS key of the spell whose icon stands for the macro; none = the first required
--   without   SPELLS keys; the macro is offered only while none of these is known
--   gear      true: it only changes equipment (no spell in it), and needs every item it names
--   spec      the specs it is listed under ("arms", "fury", "prot"); none = every spec
local U, Data = ns.U, ns.Data

local Macros = {}
ns.Macros = Macros

local ICON = "INV_Misc_QuestionMark"    -- the game then shows what #showtooltip names
local PREFIX = "RB "

-- Every rank, lowest first. Classic IDs, like Data.lua.
Macros.SPELLS = {
    charge = { 100, 6178, 11578 },
    intercept = { 20252, 20616, 20617 },
    battleStance = { 2457 },
    defensiveStance = { 71 },
    berserkerStance = { 2458 },
    pummel = { 6552, 6554 },
    shieldBash = { 72, 1671, 1672 },
    taunt = { 355 },
    deathWish = { 12328 },
    berserkerRage = { 18499 },
    mockingBlow = { 694, 7400, 7402, 20559, 20560 },
    hamstring = { 1715, 7372, 7373 },
    shieldBlock = { 2565 },
    whirlwind = { 1680 },
    disarm = { 676 },
    intimidatingShout = { 5246 },
    overpower = Data.BY_KEY.overpower.spells,
    execute = Data.BY_KEY.execute.spells,
    revenge = Data.BY_KEY.revenge.spells,
    rend = Data.BY_KEY.rend.spells,
    recklessness = Data.BY_KEY.recklessness.spells,
    retaliation = Data.BY_KEY.retaliation.spells,
    sweepingStrikes = Data.BY_KEY.sweepingStrikes.spells,
    shieldWall = Data.BY_KEY.shieldWall.spells,
    bloodrage = Data.BY_KEY.bloodrage.spells,
    battleShout = Data.BY_KEY.battleShout.spells,
    sunder = Data.BY_KEY.sunder.spells,
    lastStand = Data.BY_KEY.lastStand.spells,
    victoryRush = Data.BY_KEY.victoryRush.spells,
    heroicStrike = { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 },
    cleave = { 845, 7369, 11608, 11609, 20569 },
    thunderClap = Data.BY_KEY.thunderClap.spells,
    demoShout = Data.BY_KEY.demoShout.spells,
    challengingShout = { 1161 },
    mortalStrike = { 12294, 21551, 21552, 21553 },
    bloodthirst = { 23881, 23892, 23893, 23894 },
    shieldSlam = { 23922, 23923, 23924, 23925 },
}

Macros.LIST = {
    { key = "chargeIntercept", name = "Charge",
      body = "#showtooltip\n/dismount\n/startattack\n/cast [nocombat,stance:<charge>] Charge; [combat,stance:3] Intercept; [combat] Berserker Stance; Battle Stance",
      requires = { "charge", "intercept", "battleStance", "berserkerStance" } },
    { key = "overpowerAny", name = "Overpower",
      body = "#showtooltip Overpower\n/startattack\n/cast [nostance:1] Battle Stance; Overpower",
      requires = { "overpower", "battleStance" }, spec = { "arms", "fury" } },
    { key = "pummelAny", name = "Pummel",
      body = "#showtooltip Pummel\n/startattack\n/cast [nostance:3] Berserker Stance; Pummel",
      requires = { "pummel", "berserkerStance" } },
    { key = "shieldBash", name = "Shield Bash",
      body = "#showtooltip Shield Bash\n/startattack\n/equipslot [noworn:Shields] 16 <onehand>\n/equipslot [noworn:Shields] 17 <shield>\n/cast [stance:1/2] Shield Bash; Defensive Stance",
      requires = { "shieldBash", "defensiveStance" }, spec = { "prot" } },
    { key = "shieldWall", name = "Shield Wall",
      body = "#showtooltip Shield Wall\n/equipslot [noworn:Shields] 16 <onehand>\n/equipslot [noworn:Shields] 17 <shield>\n/cast [nostance:2] Defensive Stance; Shield Wall",
      requires = { "shieldWall", "defensiveStance" }, spec = { "prot" } },
    { key = "rageShout", name = "Rage Shout",
      body = "#showtooltip Battle Shout\n/cast Bloodrage\n/cast Battle Shout",
      requires = { "bloodrage", "battleShout" }, icon = "battleShout" },
    { key = "tauntMouseover", name = "Taunt",
      body = "#showtooltip Taunt\n/cast [nostance:2] Defensive Stance; [@mouseover,harm,nodead] Taunt; Taunt",
      requires = { "taunt", "defensiveStance" }, spec = { "prot" } },
    { key = "chargeMouseover", name = "Charge Mouse",
      body = "#showtooltip\n/dismount\n/cast [nocombat,nostance:<charge>] Battle Stance; [combat,nostance:3] Berserker Stance; [@mouseover,harm,nodead,combat][combat] Intercept; [@mouseover,harm,nodead][] Charge",
      requires = { "charge", "intercept", "battleStance", "berserkerStance" } },
    { key = "burst", name = "Death Wish",
      body = "#showtooltip Death Wish\n/cast Bloodrage\n/use 13\n/use 14\n/cast Death Wish",
      requires = { "bloodrage", "deathWish" }, icon = "deathWish", spec = { "arms", "fury" } },
    { key = "berserkerRageAny", name = "Berserk Rage",
      body = "#showtooltip Berserker Rage\n/cast [nostance:3] Berserker Stance; Berserker Rage",
      requires = { "berserkerRage", "berserkerStance" } },
    { key = "mockingBlowAny", name = "Mocking Blow",
      body = "#showtooltip Mocking Blow\n/startattack\n/cast [nostance:1] Battle Stance; Mocking Blow",
      requires = { "mockingBlow", "battleStance" }, spec = { "prot" } },
    { key = "hamstringAny", name = "Hamstring",
      body = "#showtooltip Hamstring\n/startattack\n/cast [stance:2] Battle Stance; Hamstring",
      requires = { "hamstring", "battleStance" }, spec = { "arms", "fury" } },
    { key = "shieldBlock", name = "Shield Block",
      body = "#showtooltip Shield Block\n/equipslot [noworn:Shields] 16 <onehand>\n/equipslot [noworn:Shields] 17 <shield>\n/cast [nostance:2] Defensive Stance; Shield Block",
      requires = { "shieldBlock", "defensiveStance" }, spec = { "prot" } },
    -- From the owner's own set: one ability a button, attack started, the stance fixed first.
    { key = "executeAny", name = "Execute",
      body = "#showtooltip Execute\n/startattack\n/cast [stance:2] Battle Stance; Execute",
      requires = { "execute", "battleStance" }, spec = { "arms", "fury" } },
    { key = "whirlwindAny", name = "Whirlwind",
      body = "#showtooltip Whirlwind\n/startattack\n/cast [nostance:3] Berserker Stance; Whirlwind",
      requires = { "whirlwind", "berserkerStance" }, spec = { "arms", "fury" } },
    { key = "rendAny", name = "Rend",
      body = "#showtooltip Rend\n/startattack\n/cast [stance:3] Battle Stance; Rend",
      requires = { "rend", "battleStance" }, spec = { "arms", "prot" } },
    { key = "revengeAny", name = "Revenge",
      body = "#showtooltip Revenge\n/startattack\n/cast [nostance:2] Defensive Stance; Revenge",
      requires = { "revenge", "defensiveStance" }, spec = { "prot" } },
    { key = "disarmAny", name = "Disarm",
      body = "#showtooltip Disarm\n/startattack\n/cast [nostance:2] Defensive Stance; Disarm",
      requires = { "disarm", "defensiveStance" }, spec = { "prot" } },
    { key = "recklessnessAny", name = "Recklessness",
      body = "#showtooltip Recklessness\n/startattack\n/cast [nostance:3] Berserker Stance; Recklessness",
      requires = { "recklessness", "berserkerStance" }, spec = { "arms", "fury" } },
    { key = "retaliationAny", name = "Retaliation",
      body = "#showtooltip Retaliation\n/startattack\n/cast [nostance:1] Battle Stance; Retaliation",
      requires = { "retaliation", "battleStance" }, spec = { "arms" } },
    { key = "sweepingAny", name = "Sweeping",
      body = "#showtooltip Sweeping Strikes\n/startattack\n/cast [nostance:1] Battle Stance; Sweeping Strikes",
      requires = { "sweepingStrikes", "battleStance" }, spec = { "arms" } },
    { key = "fearShout", name = "Intim. Shout",
      body = "#showtooltip Intimidating Shout\n/stopattack\n/cast Intimidating Shout",
      requires = { "intimidatingShout" } },
    -- From the Forever guides (Method, Timesaver, RankedBoost), December 2026. One spell a press
    -- unless the second is off the global cooldown.
    { key = "interrupt", name = "Interrupt",
      body = "#showtooltip\n/startattack\n/cast [stance:3] Pummel; [worn:Shields] Shield Bash; Berserker Stance",
      requires = { "pummel", "shieldBash", "berserkerStance" } },
    { key = "pummelFocus", name = "Pummel Focus",
      body = "#showtooltip Pummel\n/cast [nostance:3] Berserker Stance; [@focus,harm,nodead] Pummel; Pummel",
      requires = { "pummel", "berserkerStance" } },
    { key = "sunderMouseover", name = "Sunder",
      body = "#showtooltip Sunder Armor\n/startattack\n/cast [@mouseover,harm,nodead][] Sunder Armor",
      requires = { "sunder" } },
    { key = "heroicCleave", name = "Heroic/Cleave",
      body = "#showtooltip\n/startattack\n/cast [mod:shift] Cleave; Heroic Strike",
      requires = { "heroicStrike", "cleave" } },
    -- a new target only on Shift: the nearest enemy may be one that was not pulled
    { key = "victoryRush", name = "Victory Rush",
      body = "#showtooltip Victory Rush\n/targetenemy [mod:shift,noharm][mod:shift,dead]\n/startattack [harm,nodead]\n/cast Victory Rush",
      requires = { "victoryRush" } },
    { key = "stanceCooldown", name = "Big Cooldown",
      body = "#showtooltip\n/cast [stance:1] Retaliation; [stance:2] Shield Wall; Recklessness",
      requires = { "retaliation", "shieldWall", "recklessness" } },
    { key = "blockRevenge", name = "Block Revenge",
      body = "#showtooltip Revenge\n/startattack\n/cast [stance:2] Shield Block\n/cast [nostance:2] Defensive Stance; Revenge",
      requires = { "shieldBlock", "revenge", "defensiveStance" }, spec = { "prot" } },
    { key = "lastStandWall", name = "Last Stand",
      body = "#showtooltip\n/cast [mod:shift,nostance:2] Defensive Stance; [mod:shift] Shield Wall; Last Stand",
      requires = { "lastStand", "shieldWall", "defensiveStance" }, spec = { "prot" } },
    -- After the macro review of 2026-12-18 (the same guides, and what they have that was missing).
    { key = "chargeOnly", name = "Charge Only",
      body = "#showtooltip Charge\n/dismount\n/startattack\n/cast [nostance:<charge>] Battle Stance; Charge",
      requires = { "charge", "battleStance" }, without = { "intercept" } },
    { key = "interceptAny", name = "Intercept",
      body = "#showtooltip Intercept\n/startattack\n/cast [nostance:3] Berserker Stance; Intercept",
      requires = { "intercept", "berserkerStance" } },
    { key = "weaponSwap", name = "Weapon Swap", gear = true,
      body = "#showtooltip Defensive Stance\n/equipslot [mod:shift] 16 <twohand>\n/equipslot [nomod:shift] 16 <onehand>\n/equipslot [nomod:shift] 17 <shield>",
      requires = { "defensiveStance" } },
    { key = "clapDemo", name = "Clap/Demo",
      body = "#showtooltip\n/startattack\n/cast [mod:shift] Demoralizing Shout; [stance:3] Battle Stance; Thunder Clap",
      requires = { "thunderClap", "demoShout", "battleStance" } },
    -- the trinkets only once in the stance, so the press that switches doesn't spend them
    { key = "reckBurst", name = "Reck Burst",
      body = "#showtooltip Recklessness\n/startattack\n/use [stance:3] 13\n/use [stance:3] 14\n/cast [nostance:3] Berserker Stance; Recklessness",
      requires = { "recklessness", "berserkerStance" }, spec = { "arms", "fury" } },
    { key = "tauntAll", name = "Taunts",
      body = "#showtooltip\n/cast [mod:ctrl] Challenging Shout; [mod:shift,nostance:1] Battle Stance; [mod:shift] Mocking Blow; [nostance:2] Defensive Stance; [@mouseover,harm,nodead][] Taunt",
      requires = { "taunt", "mockingBlow", "challengingShout", "battleStance", "defensiveStance" }, spec = { "prot" } },
    { key = "mortalStrike", name = "Mortal Strike",
      body = "#showtooltip Mortal Strike\n/startattack\n/cast Mortal Strike",
      requires = { "mortalStrike" }, spec = { "arms" } },
    { key = "bloodthirst", name = "Bloodthirst",
      body = "#showtooltip Bloodthirst\n/startattack\n/cast Bloodthirst",
      requires = { "bloodthirst" }, spec = { "fury" } },
    { key = "shieldSlam", name = "Shield Slam",
      body = "#showtooltip Shield Slam\n/startattack\n/cast Shield Slam",
      requires = { "shieldSlam" }, spec = { "prot" } },
}

-- The bodies above are written with the English spell names. On another language's client each
-- is swapped for the client's own name, longest first so one name can't eat part of another.
local ENGLISH = {
    charge = "Charge", intercept = "Intercept", battleStance = "Battle Stance", defensiveStance = "Defensive Stance",
    berserkerStance = "Berserker Stance", pummel = "Pummel", shieldBash = "Shield Bash", taunt = "Taunt",
    deathWish = "Death Wish", berserkerRage = "Berserker Rage", mockingBlow = "Mocking Blow", hamstring = "Hamstring",
    shieldBlock = "Shield Block", whirlwind = "Whirlwind", disarm = "Disarm", intimidatingShout = "Intimidating Shout",
    overpower = "Overpower", execute = "Execute", revenge = "Revenge", rend = "Rend", recklessness = "Recklessness",
    retaliation = "Retaliation", sweepingStrikes = "Sweeping Strikes", shieldWall = "Shield Wall", bloodrage = "Bloodrage",
    battleShout = "Battle Shout", sunder = "Sunder Armor", lastStand = "Last Stand", victoryRush = "Victory Rush",
    heroicStrike = "Heroic Strike", cleave = "Cleave", thunderClap = "Thunder Clap", demoShout = "Demoralizing Shout",
    challengingShout = "Challenging Shout", mortalStrike = "Mortal Strike", bloodthirst = "Bloodthirst",
    shieldSlam = "Shield Slam",
}
local byLength = {}
for key in pairs(ENGLISH) do byLength[#byLength + 1] = key end
table.sort(byLength, function(a, b)
    if #ENGLISH[a] ~= #ENGLISH[b] then return #ENGLISH[a] > #ENGLISH[b] end
    return a < b
end)
local function localized(body)
    for _, key in ipairs(byLength) do
        local own = U.SpellName(Macros.SPELLS[key][1])
        if type(own) == "string" and own ~= "" and own ~= ENGLISH[key] then
            body = body:gsub("%f[%a]" .. ENGLISH[key] .. "%f[%A]", (own:gsub("%%", "%%%%")))
        end
    end
    -- [worn:] takes the client's own word for the item type (4, 6: armour, shields)
    local shields = U.Call(C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo, 4, 6)
    if type(shields) == "string" and shields ~= "" then body = body:gsub("worn:Shields", "worn:" .. shields:gsub("%%", "%%%%")) end
    return body
end

Macros.BY_KEY = {}
for _, m in ipairs(Macros.LIST) do Macros.BY_KEY[m.key] = m end

function Macros.Name(m) return PREFIX .. m.name end

-- The spell whose icon stands for the macro: the highest rank the character knows.
function Macros.IconSpell(m, isKnown)
    local ranks = Macros.SPELLS[m.icon or m.requires[1]]
    for i = #ranks, 1, -1 do
        if U.Clean(isKnown(ranks[i])) == true then return ranks[i] end
    end
    return ranks[#ranks]
end

local function knows(key, isKnown)
    for _, id in ipairs(Macros.SPELLS[key]) do
        if U.Clean(isKnown(id)) == true then return true end
    end
    return false
end

-- The spells the macro needs that the character hasn't learned, as SPELLS keys in the macro's
-- own order; empty when it knows them all.
function Macros.Missing(m, isKnown)
    local missing = {}
    for _, key in ipairs(m.requires) do
        if not knows(key, isKnown) then missing[#missing + 1] = key end
    end
    return missing
end

-- What the player calls a SPELLS key: the client's name for the spell, else the English one.
function Macros.SpellName(key)
    local own = U.SpellName(Macros.SPELLS[key][1])
    return type(own) == "string" and own ~= "" and own or ENGLISH[key]
end

-- The macros whose spells the character knows, in LIST order; with a spec, only that spec's.
-- unlearned = true: those for spells it hasn't learned as well. A macro made for the time
-- before a spell is learned (without) goes once that spell is known, either way.
function Macros.Available(isKnown, spec, unlearned)
    local list = {}
    for _, m in ipairs(Macros.LIST) do
        local all = true
        if spec and m.spec then
            all = false
            for _, s in ipairs(m.spec) do all = all or s == spec end
        end
        for _, key in ipairs(m.without or {}) do all = all and not knows(key, isKnown) end
        if all and (unlearned or #Macros.Missing(m, isKnown) == 0) then list[#list + 1] = m end
    end
    return list
end

-- What a body can name from the character's gear: the slot it goes in and the kinds that fit.
local GEAR = {
    { word = "shield", slot = 17, kinds = { INVTYPE_SHIELD = true }, lacking = "MACRO_NEEDS_SHIELD" },
    { word = "onehand", slot = 16, kinds = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }, lacking = "MACRO_NEEDS_WEAPONS" },
    { word = "twohand", slot = 16, kinds = { INVTYPE_2HWEAPON = true }, lacking = "MACRO_NEEDS_WEAPONS" },
}
-- The name of the first item of these kinds in the slot or the bags, or nil.
local function itemName(slot, kinds)
    local function name(item)
        if not item then return nil end
        local _, _, _, equipLoc = U.Call(C_Item and C_Item.GetItemInfoInstant, item)
        return kinds[equipLoc] and (U.Call(C_Item.GetItemNameByID, item) or (U.Call(GetItemInfo, item))) or nil
    end
    local found = name(U.Call(GetInventoryItemID, "player", slot))
    for bag = 0, 4 do
        for at = 1, not found and U.Call(C_Container and C_Container.GetContainerNumSlots, bag) or 0 do
            found = found or name(U.Call(C_Container.GetContainerItemID, bag, at))
        end
    end
    return found
end

-- The text Create writes, and why it can't be created yet if so: "MACRO_NEEDS_SHIELD",
-- "MACRO_NEEDS_WEAPONS", or "MACRO_TOO_LONG" (the game takes 255 characters; item and spell
-- names differ by character and language).
local VANGUARD = 1310317      -- Forever talent: Charge also works in Defensive Stance
local LIMIT = 255
function Macros.Body(m)
    local body = localized(m.body):gsub("<charge>", ns.Detect.IsKnown(VANGUARD) and "1/2" or "1")
    local why
    for _, g in ipairs(GEAR) do
        local mark = "<" .. g.word .. ">"
        if body:find(mark, 1, true) then
            local item = itemName(g.slot, g.kinds)
            if item then
                body = body:gsub(mark, (item:gsub("%%", "%%%%")))
            elseif g.word == "onehand" and not m.gear then
                body = body:gsub("[^\n]*" .. mark .. "[^\n]*\n?", "")      -- the shield alone, as far as it goes
            else
                why = why or g.lacking
            end
        end
    end
    if not why and #body > LIMIT then why = "MACRO_TOO_LONG" end
    return body, why
end

-- The game's two macro lists: "account" (General, shared by every character) and "character".
-- Newer clients keep the sizes in Constants.MacroConsts (120 and 30); older ones as globals,
-- and only once the game's macro window has loaded. nil: the client didn't say.
local SCOPES = { account = { "MAX_ACCOUNT_MACROS", 120 }, character = { "MAX_CHARACTER_MACROS", 18 } }
function Macros.Max(scope)
    local name = SCOPES[scope][1]
    local consts = type(Constants) == "table" and type(Constants.MacroConsts) == "table" and Constants.MacroConsts
    local n = consts and U.Clean(consts[name])
    if type(n) ~= "number" then n = U.Clean(_G[name]) end
    return type(n) == "number" and n > 0 and n or nil
end

-- How many macros each list holds now: account, character (nil when the game won't say).
local function counts()
    local account, mine = U.Call(GetNumMacros)
    if type(account) ~= "number" or type(mine) ~= "number" then return end
    return account, mine
end

-- Which list already holds a macro with this one's name: "account", "character" or nil.
function Macros.Exists(m)
    local account, mine = counts()
    if not account then return nil end
    local name = Macros.Name(m)
    for i = 1, account do
        if U.Call(GetMacroInfo, i) == name then return "account" end
    end
    local base = Macros.Max("account") or 120       -- character macros are numbered after these
    for i = base + 1, base + mine do
        if U.Call(GetMacroInfo, i) == name then return "character" end
    end
    return nil
end

-- The list Create writes to: the profile's choice, "account" (General) or "character".
function Macros.Scope()
    local p = ns.DB and ns.DB.Profile and ns.DB:Profile()
    return p and p.macroScope == "account" and "account" or "character"
end

-- Adds the macro to the chosen list (scope; default Macros.Scope()). Returns true, or false,
-- the L key of the reason and, for a full list, its count and size. Never replaces a macro
-- and never puts it on a bar.
function Macros.Create(key, scope)
    local m = Macros.BY_KEY[key]
    if not m then return false, "ERR_NO_MACRO" end
    if ns.Detect.InCombat() then return false, "ERR_IN_COMBAT" end
    scope = scope == "account" and "account" or scope == "character" and "character" or Macros.Scope()
    local body, why = Macros.Body(m)
    if why then return false, why end
    local account, mine = counts()
    if not account then return false, "ERR_NO_MACRO" end
    if Macros.Exists(m) then return false, "ERR_MACRO_EXISTS" end
    local have, max = scope == "account" and account or mine, Macros.Max(scope)
    local full = scope == "account" and "ERR_ACCOUNT_MACROS_FULL" or "ERR_MACROS_FULL"
    -- the size the client gives decides; a client that doesn't say is asked by trying, so an
    -- old guess (18) never refuses a list the game still has room in
    if max and have >= max then return false, full, have, max end
    if not U.Call(CreateMacro, Macros.Name(m), ICON, body, scope == "character") then
        if not max and have >= SCOPES[scope][2] then return false, full, have end     -- most likely full
        return false, "ERR_NO_MACRO"
    end
    return true
end

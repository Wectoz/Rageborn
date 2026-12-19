-- The raid-ready check: what counts, what it says, when it shows, and what Detect answers for
-- it when the game hides a value, refuses a call or lacks one.
local made = {}
CreateFrame = function(kind, name) local w = Stub.widget(); w.kind, w.name = kind, name; made[#made + 1] = w; return w end
UIParent, GameFontNormal = Stub.widget(), Stub.widget()
UIParent.GetWidth = function() return 1000 end
UIParent.GetHeight = function() return 800 end

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "Consumables.lua", "ReadyData.lua", "Ready.lua"}) do Stub.load(f, ns) end
local R, RD, DB = ns.Ready, ns.ReadyData, ns.DB
ns.U.SpellName = function(id) return id == RD.WELL_FED and "Well Fed" or nil end
local said, lines = {}, {}
ns.Say = function(text) said[#said + 1] = text end
R.Line = function(text) lines[#lines + 1] = text end

-- the buffs by name, so a test reads as what the player drank
local TITANS, GRIZZLY, MONGOOSE, STRENGTH, AGILITY, FEROCITY, BRUTE = 17626, 1250986, 17538, 11405, 11334, 1250985, 17537
local PHALANX, FORTITUDE, DEFENSE, FIREWATER, ARTHAS = 1250920, 1250931, 11348, 17038, 11371
local MIN = 60

-- A made-up character for the check: what is up (buff -> seconds), what the hands hold, what
-- is in the bags, the group, the spec.
local me
local function fresh()
  me = { buffs = {}, hidden = false, food = nil, hands = { [16] = { "weapon", 7 }, [17] = { "none" } }, stones = { [16] = false, [17] = false },
         bags = {}, group = "raid", spec = "fury", combat = false }
  RagebornDB = nil; DB:Init("Bob-Realm")
  local o = DB:Profile().ready; o.enabled = true
  said, lines = {}, {}
  R:Hide()
  Stub.now = Stub.now + 1000          -- no chat line of an earlier test is "the same one again"
  return o
end
ns.Detect = {
  BuffsLeft = function(ids, name)
    local left = {}
    for _, id in ipairs(ids) do left[id] = me.buffs[id] end
    if name and me.food then left[name] = me.food end
    return left, me.hidden
  end,
  Hand = function(slot) local h = me.hands[slot]; if h then return h[1], h[2] end end,
  WeaponBuff = function(slot) return me.stones[slot], me.enchants and me.enchants[slot] end,
  Item = function(id) return "Item " .. id, "icon" .. id, me.bags[id] or 0 end,
  Spec = function() return me.spec end,
  Group = function() return me.group end,
  InCombat = function() return me.combat end,
}
local function byKind(rows)
  local t = {}
  for _, row in ipairs(rows) do t[row.kind == "weapon" and row.hand or row.kind] = row end
  return t
end
local function facts(elixirs, hidden)
  return { flask = {}, food = {}, elixirs = { left = elixirs or {}, hidden = hidden },
           hands = { main = { holds = "none" }, off = { holds = "none" } } }
end
local function panel()
  for _, w in ipairs(made) do if w.name == "RagebornReady" then return w end end
end
local function fire(event, ...) R.frame.scripts.OnEvent(R.frame, event, ...) end
R:Start()

-- the real Detect over a fake client; every global a test sets is cleared before the next
local SET = { "C_UnitAuras", "C_Secrets", "C_PaperDollInfo", "C_Item", "GetWeaponEnchantInfo", "GetInventoryItemID",
              "GetItemInfoInstant", "IsInRaid", "IsInGroup" }
local secret = Stub.secret()
local function D(name, fn)
  return {name, function()
    for _, g in ipairs(SET) do _G[g] = nil end
    local ok, err = pcall(fn, Stub.load("Detect.lua", { U = ns.U }).Detect)
    for _, g in ipairs(SET) do _G[g] = nil end
    assert(ok, err)
  end}
end

return {
{"every flask, elixir and food row has its buff, every weapon row its enchantment, every elixir its stats", function()
  for _, role in ipairs(ns.Consumables.ROLES) do
    for _, section in ipairs(ns.Consumables.LISTS.forever[role]) do
      for _, row in ipairs(section[2]) do
        local kind, id = section[1], row[1]
        if kind == "flask" or kind == "elixir" or kind == "food" then assert(type(RD.BUFF[id]) == "number", kind .. " " .. id) end
        if kind == "weapon" then assert(type(RD.STONE[id]) == "number", id) end
        if kind == "elixir" then assert(next(RD.STATS[RD.BUFF[id]]), id) end
      end
    end
  end
  local function has(list, id) for _, v in ipairs(list) do if v == id then return true end end end
  assert(has(RD.FLASKS, TITANS) and has(RD.FLASKS, RD.BUFF[274274]) and has(RD.FOODS, RD.BUFF[20452]) and has(RD.FOODS, RD.WELL_FED))
  assert(not has(RD.FOODS, 1131) and not has(RD.FOODS, 1248401))                -- eating is not the buff
  assert(RD.BUFF[12820] == RD.BUFF[246948])                                     -- the two Firewaters leave one buff
  assert(#R.Elixirs() == 18 and has(R.Elixirs(), GRIZZLY) and has(R.Elixirs(), PHALANX)) end},
{"every text the check uses exists", function()
  for _, file in ipairs({"Rageborn/Ready.lua", "Rageborn/Options.lua"}) do
    for line in io.lines(file) do
      for key in line:gmatch("L%.(READY_[A-Z_a-z]+)") do assert(rawget(ns.L, key), key) end
    end
  end
  for _, k in ipairs({"flask", "elixir", "food", "only", "main", "off"}) do assert(rawget(ns.L, "READY_NAME_" .. k), k) end
  for _, k in ipairs(R.KINDS) do assert(rawget(ns.L, "READY_KIND_" .. k), k) end end},
{"an elixir counts for a stat it is the best at: the same stat twice is one, a shared tie is one", function()
  local U = R.Useful
  assert(U({}) == 0 and U({ GRIZZLY }) == 1)
  assert(U({ GRIZZLY, STRENGTH }) == 1)                         -- 25 Strength twice; Grizzly also has the crit
  assert(U({ GRIZZLY, MONGOOSE }) == 2)                         -- the same crit, but Strength and Agility
  assert(U({ GRIZZLY, AGILITY }) == 2 and U({ STRENGTH, AGILITY }) == 2)
  assert(U({ PHALANX, FORTITUDE }) == 1 and U({ FORTITUDE, PHALANX }) == 1)     -- whatever the order
  assert(U({ PHALANX, DEFENSE }) == 1)                          -- Phalanx: the same health as nobody, more armor
  assert(U({ BRUTE, STRENGTH }) == 2)                           -- Brute Force still brings its Stamina
  assert(U({ FEROCITY, STRENGTH, AGILITY }) == 2)               -- Ferocity is beaten on both
  assert(U({ GRIZZLY, MONGOOSE, FIREWATER }) == 3)
  -- the fewest that cover everything, in whatever order they come: Giants and Greater Agility add
  -- nothing to Grizzly and Mongoose, though each ties with one of them
  local four = { GRIZZLY, MONGOOSE, STRENGTH, AGILITY }
  for a = 1, 4 do for b = 1, 4 do for c = 1, 4 do for d = 1, 4 do
    if a ~= b and a ~= c and a ~= d and b ~= c and b ~= d and c ~= d then
      assert(U({ four[a], four[b], four[c], four[d] }) == 2, a .. b .. c .. d)
    end
  end end end end
  assert(U({ STRENGTH, AGILITY, GRIZZLY }) == 2 and U({ PHALANX, FORTITUDE, DEFENSE }) == 1)
  assert(U({ GRIZZLY, MONGOOSE, STRENGTH, AGILITY, FEROCITY, BRUTE, FIREWATER, PHALANX, FORTITUDE, DEFENSE, ARTHAS }) >= 5)
  assert(U({ ARTHAS, 999999 }) == 2) end},                      -- one the data has no stats for is its own thing
{"flask and food: fine, about to run out under the minutes exactly, missing, or hidden", function()
  local opt = fresh(); opt.elixir, opt.weapon = false, false
  local f = facts()
  local function verdict() local t = byKind(R.Judge(f, opt)); return t.flask.state, t.food.state end
  local a, b = verdict(); assert(a == "missing" and b == "missing")
  f.flask.left, f.food.left = 5 * MIN, 5 * MIN - 0.1; a, b = verdict(); assert(a == "ok" and b == "low")
  f.flask.left, f.food.left = math.huge, 1; a, b = verdict(); assert(a == "ok" and b == "low")
  f.flask = { hidden = true }; f.food = { left = 20 * MIN, hidden = true }
  a, b = verdict(); assert(a == "unknown" and b == "ok")       -- hidden and not found: can't tell; found is found
  opt.minutes = 15; assert(byKind(R.Judge(f, opt)).food.state == "ok"); opt.minutes = 25
  assert(byKind(R.Judge(f, opt)).food.state == "low")
  opt.flask, opt.food = false, false; assert(#R.Judge(f, opt) == 0) end},
{"elixirs: as many that count as asked for, now and once the ones about to go are gone", function()
  local opt = fresh(); opt.flask, opt.food, opt.weapon = false, false, false
  local function row(elixirs, hidden) return R.Judge(facts(elixirs, hidden), opt)[1] end
  local r = row({}); assert(r.state == "missing" and r.have == 0 and r.want == 2)
  r = row({ [GRIZZLY] = 40 * MIN }); assert(r.state == "missing" and r.have == 1)
  r = row({ [GRIZZLY] = 40 * MIN, [STRENGTH] = 40 * MIN }); assert(r.state == "missing" and r.have == 1)   -- the same Strength
  r = row({ [GRIZZLY] = 40 * MIN, [AGILITY] = 30 * MIN }); assert(r.state == "ok" and r.have == 2 and r.left == 30 * MIN)
  r = row({ [GRIZZLY] = 40 * MIN, [AGILITY] = 2 * MIN }); assert(r.state == "low" and r.left == 2 * MIN)
  -- a third one running out is nobody's problem while two that count stay
  r = row({ [GRIZZLY] = 40 * MIN, [AGILITY] = 30 * MIN, [FIREWATER] = 1 * MIN }); assert(r.state == "ok" and r.left == 30 * MIN)
  r = row({ [GRIZZLY] = 40 * MIN }, true); assert(r.state == "unknown")           -- the rest was hidden
  r = row({ [GRIZZLY] = 40 * MIN, [AGILITY] = 30 * MIN }, true); assert(r.state == "ok")
  opt.elixirs = 1; assert(row({ [BRUTE] = 9 * MIN }).state == "ok")
  opt.elixirs = 3; assert(row({ [GRIZZLY] = 40 * MIN, [AGILITY] = 30 * MIN }).state == "missing") end},
{"weapons: each hand that holds one, on its own; a shield or an empty hand needs nothing", function()
  local opt = fresh(); opt.flask, opt.food, opt.elixir = false, false, false
  local f = facts()
  local function hands(mainHolds, mainLeft, offHolds, offLeft)
    f.hands = { main = { holds = mainHolds, sub = 7, left = mainLeft }, off = { holds = offHolds, sub = 4, left = offLeft } }
    return byKind(R.Judge(f, opt))
  end
  local t = hands("weapon", false, "none", false); assert(t.only.state == "missing" and not t.main and not t.off)    -- a two-hander, or with a shield
  t = hands("weapon", 20 * MIN, "none", nil); assert(t.only.state == "ok" and t.only.left == 20 * MIN)
  t = hands("weapon", 20 * MIN, "weapon", false); assert(t.main.state == "ok" and t.off.state == "missing" and t.main.sub == 7 and t.off.sub == 4)
  t = hands("weapon", 2 * MIN, "weapon", 20 * MIN); assert(t.main.state == "low" and t.off.state == "ok")
  t = hands("weapon", true, "weapon", nil); assert(t.main.state == "ok" and t.main.left == nil and t.off.state == "unknown")
  t = hands(nil, false, "none", false); assert(t.only.state == "unknown")       -- what the hand holds can't be read
  t = hands("none", false, "none", false); assert(next(t) == nil)               -- no weapon at all
  opt.mainHand = false                                                          -- Windfury on the main hand
  t = hands("weapon", false, "weapon", false); assert(not t.main and t.off.state == "missing")
  t = hands("weapon", false, "none", false); assert(next(t) == nil) end},
{"a shaman's Windfury on the main hand is something on the weapon, not a stone with eight seconds left", function()
  fresh(); me.buffs = { [TITANS] = 90 * MIN, [GRIZZLY] = 50 * MIN, [AGILITY] = 50 * MIN }; me.food = 14 * MIN
  me.stones[16], me.enchants = 8, { [16] = 564 }
  local t = byKind(R.Check()); assert(t.only.state == "ok" and t.only.left == nil and R.Text(t.only) == "Weapon stone: there")
  me.enchants[16] = 2506; t = byKind(R.Check()); assert(t.only.state == "low" and t.only.left == 8)    -- a real stone about to go
  assert(RD.TOTEM[1783] and RD.TOTEM[563] and not RD.TOTEM[283]) end},        -- the totem's, not the shaman's own weapon
{"a row in words", function()
  fresh()
  local function text(row) return R.Text(row) end
  assert(text({ kind = "flask", state = "missing" }) == "Flask missing")
  assert(text({ kind = "food", state = "low", left = 170 }) == "Food: 2 min left")
  assert(text({ kind = "food", state = "low", left = 40 }) == "Food: 40 sec left")
  assert(text({ kind = "flask", state = "ok", left = 4330 }) == "Flask: 1 h 12 min left")
  assert(text({ kind = "flask", state = "ok", left = math.huge }) == "Flask: there")
  assert(text({ kind = "elixir", state = "missing", have = 1, want = 2 }) == "Elixirs: 1 of 2")
  assert(text({ kind = "elixir", state = "missing", have = 0, want = 2 }) == "Elixirs missing")
  assert(text({ kind = "weapon", hand = "off", state = "missing" }) == "Off-hand stone missing")
  assert(text({ kind = "weapon", hand = "only", state = "ok" }) == "Weapon stone: there")
  assert(text({ kind = "weapon", hand = "main", state = "unknown" }) == "Main-hand stone: can't tell right now") end},
{"what to use: the best row you carry, else the best row; for the role; only content that is out", function()
  local opt = fresh()
  local f = facts()
  local item, count = R.Suggest({ kind = "flask" }, f, opt)
  assert(item == 13510 and count == 0)              -- the Natural flasks wait for Hyjal on this list; Titans is the first out
  DB:Profile().consPatch = "hyjal"; item = R.Suggest({ kind = "flask" }, f, opt); assert(item == 274274)
  me.bags[13510] = 3; item, count = R.Suggest({ kind = "flask" }, f, opt); assert(item == 13510 and count == 3)
  item = R.Suggest({ kind = "food" }, f, opt); assert(item == 20452)
  me.spec = "prot"; item = R.Suggest({ kind = "food" }, f, opt); assert(item == 21023)        -- the tank's list
  assert(R.Suggest({ kind = "combat" }, f, opt) ~= nil and R.Suggest({ kind = "nonsense" }, f, opt) == nil) end},
{"what to use: an elixir that makes one more count, beside all that are up or beside the ones that stay", function()
  local opt = fresh()
  local function elixir(up, state) return R.Suggest({ kind = "elixir", state = state or "missing" }, facts(up), opt) end
  assert(elixir({}) == 250351)                                              -- Grizzly, the list's first
  local next = elixir({ [GRIZZLY] = 40 * MIN })
  assert(next ~= 250351 and next ~= 9206 and next ~= 8410 and RD.STATS[RD.BUFF[next]].agi)     -- no second Strength: Agility
  me.bags[9206], me.bags[9187], me.bags[250351] = 5, 2, 4                   -- Greater Strength, Greater Agility and Grizzly carried
  assert(elixir({ [GRIZZLY] = 40 * MIN }) == 9187)                          -- the Strength in the bags would add nothing
  assert(elixir({ [GRIZZLY] = 2 * MIN }) == 9187)                           -- too few now: one more first, not Grizzly again
  -- one that counts is about to go: what makes two beside the ones that stay
  assert(elixir({ [GRIZZLY] = 2 * MIN, [AGILITY] = 40 * MIN }, "low") == 250351)      -- Grizzly again
  me.bags[250351] = nil; assert(elixir({ [GRIZZLY] = 2 * MIN, [AGILITY] = 40 * MIN }, "low") == 9206)  -- or the Strength carried
  -- Giants is going too, but beside Grizzly it never counted: it is not the one to drink again
  local item, count = elixir({ [GRIZZLY] = 40 * MIN, [STRENGTH] = 1 * MIN, [AGILITY] = 2 * MIN }, "low")
  assert(item == 9187 and count == 2)
  me.bags = {}; item = elixir({ [GRIZZLY] = 40 * MIN, [STRENGTH] = 1 * MIN, [AGILITY] = 2 * MIN }, "low")
  assert(RD.BUFF[item] ~= STRENGTH and RD.BUFF[item] ~= GRIZZLY and RD.STATS[RD.BUFF[item]].agi) end},
{"what to use: a stone the game lets on this kind of weapon", function()
  local opt = fresh(); DB:Profile().consPatch = "now"
  local SWORD, MACE, STAFF, DAGGER = 7, 4, 10, 15
  local function stone(sub) return R.Suggest({ kind = "weapon", sub = sub, state = "missing" }, facts(), opt) end
  assert(stone(SWORD) == 12404 and stone(DAGGER) == 12404 and stone(MACE) == 12643 and stone(STAFF) == 12643)
  assert(stone(nil) == 12404)                                               -- the kind of weapon unknown: the list's first
  me.bags[12643] = 4; assert(stone(SWORD) == 12404)                         -- a weightstone in the bags is no use on a sword
  local item, count = stone(MACE); assert(item == 12643 and count == 4)
  me.bags[23122] = 1; item, count = stone(SWORD); assert(item == 23122 and count == 1)
  me.bags[12643] = nil; item, count = stone(MACE); assert(item == 23122 and count == 1)       -- Consecrated goes on a mace too
  me.bags = { [18262] = 2 }; DB:Profile().consPatch = ns.Consumables.PATCHES[#ns.Consumables.PATCHES]    -- everything
  item, count = stone(MACE); assert(item == 18262 and count == 2)           -- and so does Elemental
  item, count = stone(SWORD); assert(item == 18262 and count == 2)
  -- the masks are the game's: sharpening stones on edges, weightstones on blunt, these two on both
  local function fits(id, sub) return math.floor(RD.FITS[id] / 2 ^ sub) % 2 == 1 end
  for _, id in ipairs({ 18262, 12404, 12643, 23122 }) do assert(RD.FITS[id], id) end
  assert(fits(12404, SWORD) and not fits(12404, MACE) and fits(12643, MACE) and not fits(12643, SWORD))
  assert(fits(18262, MACE) and fits(18262, SWORD) and fits(23122, STAFF) and fits(23122, DAGGER)) end},
{"what to use: not a meal whose buff, fresh, would already be about to run out, while another helps", function()
  local opt = fresh()
  me.bags[13810] = 6                                                        -- Blessed Sunfruit: ten minutes
  local function food() return R.Suggest({ kind = "food", state = "missing" }, facts(), opt) end
  local item, count = food(); assert(item == 13810 and count == 6)          -- five minutes: fine
  opt.minutes = 10; item, count = food(); assert(item == 20452 and count == 0)      -- ten: a meal that lasts
  me.bags[13934] = 2; item, count = food(); assert(item == 13934 and count == 2)
  assert(RD.LASTS[RD.BUFF[13810]] == 600 and RD.LASTS[RD.BUFF[20452]] == 900 and RD.LASTS[TITANS] == 7200)
  for item, buff in pairs(RD.BUFF) do assert(RD.LASTS[buff], item) end end},
{"a ready check in a raid shows what is wrong, says it once, and stays about as long as the check", function()
  fresh(); me.buffs[TITANS] = 90 * MIN; me.food = 3 * MIN; me.bags[250351] = 4
  fire("READY_CHECK", secret, secret)               -- what the event carries is never read
  local p = panel(); assert(p.shown and R:IsShown() == "check")
  assert(#said == 1 and said[1]:find("Food: 3 min left", 1, true) and said[1]:find("Elixirs missing", 1, true)
         and said[1]:find("Weapon stone missing", 1, true) and not said[1]:find("Flask", 1, true), said[1])
  fire("START_PLAYER_COUNTDOWN"); assert(#said == 1 and p.shown)            -- the pull timer right after: not said again
  Stub.now = Stub.now + 61; fire("START_PLAYER_COUNTDOWN"); assert(#said == 2)
  Stub.now = Stub.now + 29; p.scripts.OnUpdate(p); assert(p.shown)
  Stub.now = Stub.now + 2; p.scripts.OnUpdate(p); assert(not p.shown and R:IsShown() == false) end},
{"it keeps quiet when off, alone, in a 5-man group unless ticked, in a fight, or with the addon off", function()
  local opt = fresh()
  local function shows()
    R:Hide(); said = {}; Stub.now = Stub.now + 61; fire("READY_CHECK")
    return R:IsShown() == "check" and #said == 1
  end
  assert(shows())
  opt.enabled = false; assert(not shows()); opt.enabled = true
  me.group = "solo"; assert(not shows())
  me.group = "party"; assert(not shows()); opt.party = true; assert(shows())
  me.combat = true; assert(not shows()); me.combat = false
  DB:Profile().enabled = false; assert(not shows()); DB:Profile().enabled = true
  -- nothing wrong: nothing shown, nothing said
  me.buffs = { [TITANS] = 90 * MIN, [GRIZZLY] = 50 * MIN, [AGILITY] = 50 * MIN }; me.food = 14 * MIN; me.stones[16] = 25 * MIN
  R:Hide(); said = {}; fire("READY_CHECK"); assert(R:IsShown() == false and #said == 0)
  -- what the client hides is not called missing
  me.buffs, me.food, me.hidden = {}, nil, true; me.stones[16] = nil
  fire("READY_CHECK"); assert(R:IsShown() == false and #said == 0) end},
{"/rb ready works alone and switched off, and says every line: fine, wrong or hidden", function()
  local opt = fresh(); opt.enabled = false; me.group = "solo"
  me.buffs[TITANS] = 90 * MIN; me.stones[16] = nil
  R:Run(true)
  assert(#said == 1 and said[1] == ns.L.READY_SOME and #lines == 4, #lines)
  assert(lines[1] == "Flask: 1 h 30 min left" and lines[2] == "Elixirs missing" and lines[3] == "Food missing"
         and lines[4] == "Weapon stone: can't tell right now")
  assert(R:IsShown() == "check")
  me.buffs[GRIZZLY], me.buffs[AGILITY], me.food, me.stones[16] = 50 * MIN, 50 * MIN, 14 * MIN, true
  said, lines = {}, {}; R:Run(true)
  assert(said[1] == ns.L.READY_ALL_OK and #lines == 4 and R:IsShown() == false)
  -- nothing wrong, but the weapon can't be read: that is not "raid ready"
  me.stones[16] = nil; said, lines = {}, {}; R:Run(true)
  assert(said[1] == ns.L.READY_UNSURE and lines[4] == "Weapon stone: can't tell right now" and R:IsShown() == false)
  me.stones[16] = true
  opt.flask, opt.elixir, opt.food, opt.weapon = false, false, false, false
  lines = {}; R:Run(true); assert(#lines == 1 and lines[1] == ns.L.READY_NOTHING) end},
{"the warning follows what you put right, says so when nothing is left, and goes when the fight starts", function()
  fresh(); fire("READY_CHECK")
  local p = panel()
  local function shownLines()
    local n = 0
    for _, w in ipairs(made) do if rawget(w, "use") and w.shown then n = n + 1 end end
    return n
  end
  assert(shownLines() == 4)
  me.buffs[TITANS] = 120 * MIN; fire("UNIT_AURA", "player")
  assert(shownLines() == 4)                             -- looked at again on the next frame, not in the event
  Stub.now = Stub.now + 1; p.scripts.OnUpdate(p); assert(shownLines() == 3 and R:IsShown() == "check")
  me.buffs[GRIZZLY], me.buffs[AGILITY], me.food, me.stones[16] = 60 * MIN, 60 * MIN, 15 * MIN, 30 * MIN
  fire("BAG_UPDATE_DELAYED"); Stub.now = Stub.now + 1; p.scripts.OnUpdate(p)
  assert(shownLines() == 0 and p.shown and R:IsShown() == "done" and p.title.calls.SetText[1] == ns.L.READY_DONE)
  Stub.now = Stub.now + 4; p.scripts.OnUpdate(p); assert(not p.shown)
  me.buffs = {}; fire("READY_CHECK"); assert(p.shown)
  fire("PLAYER_REGEN_DISABLED"); assert(not p.shown and R:IsShown() == false)
  fire("UNIT_AURA", "player")                           -- nothing on screen: nothing to do
  -- put right as far as can be told, the weapon hidden: it closes without calling you ready
  me.combat = false; me.stones[16] = false; fire("READY_CHECK"); assert(R:IsShown() == "check")
  me.buffs = { [TITANS] = 90 * MIN, [GRIZZLY] = 50 * MIN, [AGILITY] = 50 * MIN }; me.food = 14 * MIN; me.stones[16] = nil
  fire("UNIT_AURA", "player"); Stub.now = Stub.now + 1; p.scripts.OnUpdate(p)
  assert(R:IsShown() == "done" and p.title.calls.SetText[1] == ns.L.READY_REST)
  Stub.now = Stub.now + 4; p.scripts.OnUpdate(p); assert(not p.shown) end},
{"Test shows made-up lines that nothing on you changes; a click closes it, a drag keeps its place", function()
  local opt = fresh(); R:Test()
  local p = panel(); assert(p.shown and R:IsShown() == "test")
  me.buffs = { [TITANS] = 90 * MIN, [GRIZZLY] = 50 * MIN, [AGILITY] = 50 * MIN }; me.food = 14 * MIN; me.stones[16] = 25 * MIN
  fire("UNIT_AURA", "player"); Stub.now = Stub.now + 1; p.scripts.OnUpdate(p)
  assert(R:IsShown() == "test" and p.title.calls.SetText[1] == ns.L.READY_TITLE)     -- you lack nothing: the made-up lines stay
  p.GetCenter = function() return 700, 500 end
  p.scripts.OnDragStart(p); p.scripts.OnMouseUp(p); p.scripts.OnDragStop(p); p.scripts.OnMouseUp(p)
  assert(opt.x == 200 and opt.y == 100 and p.shown)     -- the release that ends a drag is no click, told before or after
  Stub.now = Stub.now + 1; p.scripts.OnMouseUp(p); assert(not p.shown); p.GetCenter = nil end},

D("buffs: the seconds left of each; one that ran out is not there, one without an end lasts", function(Detect)
  Stub.now = 1000
  local auras = { [17626] = { expirationTime = 1600 }, [11405] = { expirationTime = 990 }, [11334] = { expirationTime = 0 } }
  C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end }
  local left, hidden = Detect.BuffsLeft({ 17626, 11405, 11334, 17538 })
  assert(left[17626] == 600 and left[11405] == nil and left[11334] == math.huge and left[17538] == nil and hidden == false) end),
D("buffs: a hidden buff, a hidden time, a refused call or no such call is 'can't tell', never 'not there'", function(Detect)
  Stub.now = 1000
  local left, hidden = Detect.BuffsLeft({ 17626 }); assert(next(left) == nil and hidden == true)      -- this client has no such call
  C_UnitAuras = { GetPlayerAuraBySpellID = function() return secret end }
  left, hidden = Detect.BuffsLeft({ 17626 }); assert(next(left) == nil and hidden == true)
  C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if id == 17626 then return { expirationTime = secret } end return { expirationTime = 1300 } end }
  left, hidden = Detect.BuffsLeft({ 17626, 11405 }); assert(left[17626] == nil and left[11405] == 300 and hidden == true)
  C_UnitAuras = { GetPlayerAuraBySpellID = function() error("Auras cannot be accessed when secret") end }
  left, hidden = Detect.BuffsLeft({ 17626 }); assert(next(left) == nil and hidden == true)
  -- the client says buffs are hidden: nothing is asked at all
  local asked = 0
  C_UnitAuras = { GetPlayerAuraBySpellID = function() asked = asked + 1 end, GetAuraDataByIndex = function() asked = asked + 1 end }
  C_Secrets = { ShouldAurasBeSecret = function() return true end }
  left, hidden = Detect.BuffsLeft({ 17626 }, "Well Fed"); assert(next(left) == nil and hidden == true and asked == 0)
  C_Secrets = { ShouldAurasBeSecret = function() return false end }
  left, hidden = Detect.BuffsLeft({ 17626 }, "Well Fed"); assert(hidden == false and asked == 2) end),
D("buffs by name: a meal the data doesn't know is found among all your buffs, however many", function(Detect)
  Stub.now = 1000
  local list = {}
  for i = 1, 60 do list[i] = { name = "Buff " .. i, expirationTime = 5000 } end
  list[55] = { name = "Well Fed", expirationTime = 1840 }
  C_UnitAuras = { GetPlayerAuraBySpellID = function() end, GetAuraDataByIndex = function(_, i) return list[i] end }
  local left, hidden = Detect.BuffsLeft({ 19705 }, "Well Fed"); assert(left["Well Fed"] == 840 and hidden == false)
  left = Detect.BuffsLeft({ 19705 }); assert(next(left) == nil)                  -- no name: the list is not gone through
  list[55] = nil; left, hidden = Detect.BuffsLeft({ 19705 }, "Well Fed"); assert(next(left) == nil and hidden == false)
  list[3] = { name = secret, expirationTime = 5000 }                            -- a buff whose name is hidden could be it
  left, hidden = Detect.BuffsLeft({ 19705 }, "Well Fed"); assert(next(left) == nil and hidden == true)
  list[3] = nil                                                                 -- going through them fails part-way: not the end
  C_UnitAuras.GetAuraDataByIndex = function(_, i) if i == 2 then error("refused") end return list[i] end
  left, hidden = Detect.BuffsLeft({ 19705 }, "Well Fed"); assert(hidden == true) end),
D("what a hand holds: a weapon a stone goes on and its kind, or nothing that needs one", function(Detect)
  local slots = {}
  local items = { [1] = { "INVTYPE_2HWEAPON", 1 }, [2] = { "INVTYPE_WEAPON", 4 }, [3] = { "INVTYPE_SHIELD", 6 },
                  [4] = { "INVTYPE_WEAPONOFFHAND", 15 }, [5] = { "INVTYPE_HOLDABLE", 0 }, [6] = { "INVTYPE_2HWEAPON", 20 },
                  [7] = { "INVTYPE_2HWEAPON", 10 } }
  assert(Detect.Hand(16) == nil)                                                -- no such call
  GetInventoryItemID = function(_, slot) return slots[slot] end
  C_Item = { GetItemInfoInstant = function(id) local i = items[id]; if i then return id, "", "", i[1], 0, 2, i[2] end end }
  assert(Detect.Hand(16) == "none" and Detect.Hand(17) == "none")               -- empty hands
  local function hand(slot) local holds, sub = Detect.Hand(slot); return holds == "weapon" and sub end
  slots[16], slots[17] = 1, nil; assert(hand(16) == 1 and Detect.Hand(17) == "none")
  slots[16], slots[17] = 2, 3; assert(hand(16) == 4 and Detect.Hand(17) == "none")       -- a mace and a shield
  slots[17] = 4; assert(hand(17) == 15); slots[17] = 5; assert(Detect.Hand(17) == "none")
  slots[16] = 6; assert(Detect.Hand(16) == "none"); slots[16] = 7; assert(hand(16) == 10)  -- a fishing pole, a staff
  slots[16] = 99; assert(Detect.Hand(16) == nil)                                -- the game doesn't know the item yet
  GetInventoryItemID = function() return secret end; assert(Detect.Hand(16) == nil)
  GetInventoryItemID = function() error("refused") end; assert(Detect.Hand(16) == nil) end),
D("what is on a weapon for a time: seconds from the client's milliseconds, per hand, with either call", function(Detect)
  assert(Detect.WeaponBuff(16) == nil)                                          -- neither call
  local on = {}
  C_PaperDollInfo = { GetTemporaryEnchantmentInfo = function(slot) return on[slot] end }
  assert(Detect.WeaponBuff(16) == false and Detect.WeaponBuff(17) == false)
  on[16] = { remainingTimeMs = 1500000, chargesRemaining = 0, enchantID = 2506 }
  assert(Detect.WeaponBuff(16) == 1500 and Detect.WeaponBuff(17) == false and select(2, Detect.WeaponBuff(16)) == 2506)
  on[17] = { remainingTimeMs = secret, enchantID = 1643 }; assert(Detect.WeaponBuff(17) == true)      -- there, its time hidden
  on[17] = { remainingTimeMs = 0, enchantID = 0 }; assert(Detect.WeaponBuff(17) == false)             -- an empty answer
  on[17] = secret; assert(Detect.WeaponBuff(17) == nil)
  C_PaperDollInfo.GetTemporaryEnchantmentInfo = function() error("refused") end; assert(Detect.WeaponBuff(16) == nil)
  -- the older call: both hands in one answer
  C_PaperDollInfo = nil
  GetWeaponEnchantInfo = function() return true, 600000, 0, 2506, false, 0, 0, 0 end
  assert(Detect.WeaponBuff(16) == 600 and Detect.WeaponBuff(17) == false)
  GetWeaponEnchantInfo = function() return false, 0, 0, 0, true, 90000, 0, 1643 end
  assert(Detect.WeaponBuff(16) == false and Detect.WeaponBuff(17) == 90 and select(2, Detect.WeaponBuff(17)) == 1643)
  GetWeaponEnchantInfo = function() return secret, secret, secret, secret, true, secret, 0, 1643 end
  assert(Detect.WeaponBuff(16) == nil and Detect.WeaponBuff(17) == true)
  GetWeaponEnchantInfo = function() error("refused") end; assert(Detect.WeaponBuff(16) == nil) end),
D("the group: a raid, a party, or alone", function(Detect)
  assert(Detect.Group() == "solo")
  IsInGroup = function() return true end; assert(Detect.Group() == "party")
  IsInRaid = function() return true end; assert(Detect.Group() == "raid")
  IsInRaid = function() return secret end; assert(Detect.Group() == "party") end),
{"a profile from before the check gets its settings, off; an import keeps them in range", function()
  RagebornDB = nil; DB:Init("Bob-Realm")
  local text = DB:Export()
  RagebornDB.profiles["Bob-Realm"].ready = nil; DB:Init("Bob-Realm")
  local o = DB:Profile().ready
  assert(o.enabled == false and o.flask and o.elixir and o.food and o.weapon and o.elixirs == 2 and o.minutes == 5
         and o.party == false and o.mainHand == true)
  o.minutes, o.elixirs, o.enabled = 99, 7, true
  assert(DB:Import("Other", DB:Export()) == true)
  local i = RagebornDB.profiles.Other.ready; assert(i.minutes == 10 and i.elixirs == 3 and i.enabled == true)
  assert(DB:Import("Old", text) == true and RagebornDB.profiles.Old.ready.enabled == false) end},
}

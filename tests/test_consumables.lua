-- The consumables lists: well formed, and Forever's own.
local function load()
  local ns = Stub.load("Util.lua", {}); Stub.load("Locale.lua", ns); Stub.load("Consumables.lua", ns)
  return ns
end
local function each(ns, fn)
  for _, role in ipairs(ns.Consumables.ROLES) do
    local last = ns.Consumables.PATCHES[#ns.Consumables.PATCHES]       -- every row, later content included
    local sections = ns.Consumables.List(role, last, true); assert(#sections == 6, role)
    for _, section in ipairs(sections) do
      assert(rawget(ns.L, "CONS_SEC_" .. section[1]), section[1]); assert(#section[2] > 0, role .. " " .. section[1])
      local seen = {}
      for _, row in ipairs(section[2]) do
        local id = row[1] or row.spell
        assert(type(id) == "number" and not seen[id], role .. " " .. section[1] .. " " .. tostring(id)); seen[id] = true
        if row[1] then assert(type(row[2]) == "string" and type(row[3]) == "string" and not row[3]:match("^CONS_"), id) end
        if row.prof then assert(rawget(ns.L, "PROF_" .. row.prof), row.prof) end
        for _, m in ipairs(row.mats or {}) do
          assert(type(m[1]) == "number" and m[2] >= 1 and type(m[3]) == "string" and m[3] ~= "?", id)
        end
        for _, k in ipairs({"extra", "from"}) do assert(row[k] == nil or not row[k]:match("^CONS_"), id) end
        fn(row, section[1])
      end
    end
  end
end
return {
{"content not released yet is left out until its patch is chosen; every patch has a name", function()
  local ns = load(); local C = ns.Consumables
  local function has(upTo, id)
    for _, role in ipairs(C.ROLES) do for _, sec in ipairs(C.List(role, upTo, true)) do
      for _, row in ipairs(sec[2]) do if row[1] == id then return true end end end end
    return false
  end
  for _, k in ipairs(C.PATCHES) do assert(rawget(ns.L, "CONS_PATCH_" .. k), k) end
  -- Hyjal Summit, the Barrow Deeps and Onyxia's Lair are open: their flasks, the sharpening stone
  -- whose plans drop there and a fire potion for Onyxia are in the game now; Zul'Gurub is not
  assert(has(nil, 274274) and has("now", 18262) and has("now", 13457) and has(nil, 13510))
  assert(not has(nil, 20079) and not has("gone", 20079) and has("zg", 20079))
  -- a choice saved for content that has since come out reads as "now"
  assert(C.Patch("hyjal") == "now" and C.Patch("mc") == "now" and C.Patch(nil) == "now" and C.Patch("zg") == "zg")
  for _, k in ipairs({"hyjal", "mc"}) do assert(not has(k, 20079), k) end
  -- a row's patch is a key of PATCHES other than "now", and the row shows in its own role from
  -- that content on and not at the content before it
  local rank = {}
  for i, k in ipairs(C.PATCHES) do rank[k] = i end
  local function shown(sections, row)
    for _, sec in ipairs(sections) do for _, r in ipairs(sec[2]) do if r == row then return true end end end
    return false
  end
  local waiting = 0
  for role, lists in pairs(C.LISTS.forever) do for _, sec in ipairs(lists) do for _, row in ipairs(sec[2]) do
    if row.patch then
      local at = rank[row.patch]; waiting = waiting + 1
      assert(at and at > 1, role .. " " .. tostring(row[1]) .. " " .. tostring(row.patch))
      assert(shown(C.List(role, row.patch, true), row) and not shown(C.List(role, C.PATCHES[at - 1], true), row), tostring(row[1]))
    else
      assert(shown(C.List(role, "now", true), row), tostring(row[1]))
    end end end end
  for _, role in ipairs(C.ROLES) do for _, row in ipairs(C.ENCHANTS[role]) do
    local id = row.spell or row[1]
    if row.patch then
      local at = rank[row.patch]; waiting = waiting + 1
      assert(at and at > 1, role .. " " .. tostring(id) .. " " .. tostring(row.patch))
      assert(shown(C.Enchants(role, row.patch), row) and not shown(C.Enchants(role, C.PATCHES[at - 1]), row), tostring(id))
    else
      assert(shown(C.Enchants(role, "now"), row), tostring(id))
    end end end
  assert(waiting >= 10) end},
{"Forever lists use Forever's items and names", function()
  local ns, names = load(), {}
  each(ns, function(row) if row[1] then names[row[2]] = true end end)
  assert(names["Elixir of the Grizzly"] and names["Elixir of Greater Strength"] and names["Major Frenzy Potion"])
  assert(not names["Elixir of Giants"] and not names["Juju Power"]) end},
{"crafted items say who makes them, at what skill, from what", function()
  local F = load().Consumables.LISTS.forever.dps
  local function find(list, id) for _, s in ipairs(list) do for _, r in ipairs(s[2]) do if r[1] == id then return r end end end end
  local grizzly = find(F, 250351)
  assert(grizzly.prof == "alchemy" and grizzly.skill == 300 and #grizzly.mats == 3)
  assert(find(F, 8410).from:find("unconfirmed"))    -- a Classic source nobody has confirmed on Forever
  assert(grizzly.from:find("240") and find(F, 13510).extra == nil)
  assert(find(F, 274274).from:find("A Useful Concoction") and find(F, 18262).from:find("Hyjal Summit")) end},
{"elixirs that add to each other come first: one per stat, and only one elixir's crit counts", function()
  local ns = load(); local C = ns.Consumables
  local function top(role) for _, sec in ipairs(C.List(role, "now")) do if sec[1] == "elixir" then return sec[2] end end end
  local dps, tank = top("dps"), top("tank")
  assert(dps[1][1] == 250351 and dps[2][1] == 9187, "Grizzly, then Agility without a second crit")
  assert(tank[1][1] == 250329 and tank[2][1] == 13453, "Phalanx, then Brute Force rather than the same health again")
  assert(ns.L.CONS_STACK_forever:find("crit") and ns.L.CONS_F_250351:find("1 hour")) end},
{"every role and every text of the page exists", function()
  local ns = load()
  for _, role in ipairs(ns.Consumables.ROLES) do assert(rawget(ns.L, "CONS_ROLE_" .. role), role) end
  for _, k in ipairs({"OPT_CONSUMABLES", "OPT_ENCHANTING", "CONS_HINT", "ENCH_HINT", "CONS_STACK_forever", "CONS_ALL", "CONS_MORE",
                      "CONS_BAGS", "CONS_SKILL", "CONS_PATCH"}) do assert(rawget(ns.L, k), k) end
  assert(ns.L.CONS_MORE:format(3):find("3") and ns.L.CONS_BAGS:format(0):find("0") and ns.L.CONS_SKILL:format(300):find("300")) end},
{"the short list keeps the best of each section, a healing potion and Free Action against stuns", function()
  local C = load().Consumables
  -- exactly these, in this order, with the rest counted as hidden
  local want = {
    dps = { flask = {274274}, elixir = {250351, 9187}, food = {20452}, weapon = {18262, 12404, 12643}, combat = {13442, 5634, 13446} },
    tank = { flask = {13510}, elixir = {250329, 13453}, food = {21023}, weapon = {18262, 12404, 12643}, combat = {13455, 13446, 5634} },
  }
  for _, role in ipairs(C.ROLES) do
    local seen, hidden = 0, 0
    for _, sec in ipairs(C.List(role, "now")) do
      local ids = {}
      for _, r in ipairs(sec[2]) do ids[#ids + 1] = r[1] end
      assert(table.concat(ids, " ") == table.concat(want[role][sec[1]] or {}, " "), role .. " " .. sec[1] .. ": " .. table.concat(ids, " "))
      seen, hidden = seen + 1, hidden + sec[3]
    end
    assert(seen == 6 and hidden > 20, role .. " " .. hidden)       -- "extra" shows nothing but still counts its rows
  end
  for _, role in ipairs(C.ROLES) do
    local short, full = C.List(role, "zg"), C.List(role, "zg", true)
    for i, sec in ipairs(short) do
      local all = full[i]
      assert(sec[1] == all[1] and #sec[2] + sec[3] == #all[2], role .. " " .. sec[1])
      for k = 1, math.min(#all[2], C.SHORT[sec[1]]) do assert(sec[2][k] == all[2][k], sec[1]) end
      for _, row in ipairs(sec[2]) do
        local n = 0
        for _, r in ipairs(sec[2]) do if r == row then n = n + 1 end end
        assert(n == 1)
      end
    end
    local combat = {}
    for _, sec in ipairs(short) do if sec[1] == "combat" then for _, r in ipairs(sec[2]) do combat[r[1]] = true end end end
    assert(combat[13446] and combat[5634], role)
    for _, sec in ipairs(full) do assert(sec[3] == 0, sec[1]) end
  end end},
{"enchants: each in a known slot, best first by slot, with an effect, skill and materials", function()
  local ns = load(); local C = ns.Consumables
  local order = {}
  for i, slot in ipairs(C.SLOTS) do order[slot] = i; assert(rawget(ns.L, "ENCH_SLOT_" .. slot), slot) end
  for _, role in ipairs(C.ROLES) do
    local last, seen = 0, {}
    for _, sec in ipairs(C.Enchants(role, C.PATCHES[#C.PATCHES])) do
      assert(order[sec[1]] > last and #sec[2] > 0, role .. " " .. sec[1]); last = order[sec[1]]
      for _, row in ipairs(sec[2]) do
        local id = row.spell or row[1]
        assert(type(id) == "number" and not seen[id], tostring(id)); seen[id] = true
        assert(row.slot == sec[1], id)
        if row.spell then       -- an enchanter's enchant
          assert(type(row.name) == "string" and row.name ~= "", id)
          assert(type(row.effect) == "string" and row.effect ~= "" and not row.effect:match("^ENCH_"), id)
          assert(rawget(ns.L, "ENCH_E_" .. id) == row.effect, id)
          assert(row.prof == "enchanting" and type(row.skill) == "number" and #row.mats > 0, id)
        else                    -- an item used on the gear: a libram turn-in
          assert(type(row[2]) == "string" and type(row[3]) == "string" and not row[3]:match("^ENCH_"), id)
          assert(rawget(ns.L, "ENCH_I_" .. id) == row[3], id)
          assert(row.prof == nil and type(row.from) == "string" and not row.from:match("^CONS_"), id)
        end
        for _, m in ipairs(row.mats or {}) do assert(type(m[1]) == "number" and m[2] >= 1 and type(m[3]) == "string" and m[3] ~= "?", id) end
      end
    end
    assert(seen[20034], role)      -- Crusader for both
  end
  local function first(role, slot) for _, sec in ipairs(C.Enchants(role)) do if sec[1] == slot then return sec[2][1] end end end
  assert(first("dps", "gloves").spell == 1248640 and first("dps", "cloak").spell == 1219587)
  assert(first("tank", "shield").spell == 1219581 and first("tank", "shield").from:find("Dust to Dust"))
  -- head and legs: the libram turn-ins, with the libram first among what they take
  local haste, health = first("dps", "headlegs"), first("tank", "headlegs")
  assert(haste[1] == 18329 and haste.mats[1][1] == 18332 and haste.from:find("Dire Maul"))
  assert(health[1] == 11642 and health[3]:find("150") and health.mats[1][1] == 11733 and health.from:find("Burning Steppes")) end},
{"later raids: their potions and enchants stay hidden until that content is chosen, each raid adding to the last", function()
  local ns = load(); local C = ns.Consumables
  assert(table.concat(C.PATCHES, " ") == "now zg aq naxx")
  local function potion(upTo, id)
    for _, sec in ipairs(C.List("dps", upTo, true)) do for _, row in ipairs(sec[2]) do if row[1] == id then return true end end end
  end
  assert(not potion("now", 13458) and not potion("zg", 13458) and potion("aq", 13458) and potion("naxx", 13458))
  assert(not potion("aq", 13456) and potion("naxx", 13456) and potion("naxx", 13459))
  local function ench(role, upTo, slot)
    for _, sec in ipairs(C.Enchants(role, upTo)) do if sec[1] == slot then return sec[2] end end
  end
  -- shoulders have nothing until Zul'Gurub; Sapphiron's enchants go above the signet
  assert(not ench("dps", nil, "shoulder") and not ench("tank", "now", "shoulder") and not ench("dps", "gone", "shoulder"))
  assert(#ench("dps", "zg", "shoulder") == 1 and ench("dps", "aq", "shoulder")[1][1] == 20077)
  assert(ench("dps", "naxx", "shoulder")[1][1] == 23548 and ench("tank", "naxx", "shoulder")[1][1] == 23549)
  -- the Ahn'Qiraj formulas: threat on a tank's gloves, dodge on the cloak
  assert(ench("tank", "now", "gloves")[1].spell == 1248640 and ench("tank", "aq", "gloves")[1].spell == 25072)
  assert(ench("tank", "now", "cloak")[1].spell == 20015 and ench("tank", "naxx", "cloak")[1].spell == 25086)
  -- Zul'Gurub's Presence of Might goes above the tank's Arcanums
  assert(ench("tank", "now", "headlegs")[1][1] == 11642 and ench("tank", "zg", "headlegs")[1][1] == 19782)
  assert(ench("dps", "naxx", "headlegs")[1][1] == 18329)
  for _, role in ipairs(C.ROLES) do
    for _, sec in ipairs(C.Enchants(role, "naxx")) do for _, row in ipairs(sec[2]) do
      assert(row.slot == sec[1] and (row.spell or (type(row[1]) == "number" and type(row[2]) == "string" and type(row[3]) == "string")))
      if row.patch then assert(rawget(ns.L, "CONS_PATCH_" .. row.patch) and row.from and row.from:find("Forever"), tostring(row.spell or row[1])) end
    end end
  end end},
{"a note or an effect fits its one-line cell: 46 characters at most", function()
  local ns = load(); local C = ns.Consumables
  for _, role in ipairs(C.ROLES) do
    for _, sec in ipairs(C.List(role, "naxx", true)) do for _, row in ipairs(sec[2]) do
      assert(#row[3] <= 46, row[2] .. ": " .. row[3]) end end
    for _, row in ipairs(C.ENCHANTS[role]) do
      local text = row.effect or row[3]
      assert(#text <= 46, tostring(row.spell or row[1]) .. ": " .. text) end
  end end},
{"the generated locale block has an end mark, so regenerating it keeps the strings after it", function()
  local f = assert(io.open("Rageborn/Locale.lua")); local s = f:read("*a"); f:close()
  local a, b = s:find("\n%-%- Consumables page\n"), s:find("%-%- End of the consumables page\n")
  assert(a and b and a < b and s:find("L%.OPT_PLACE", b)) end},
}

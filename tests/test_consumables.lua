-- The consumables lists: well formed, and Forever's own.
local function load()
  local ns = Stub.load("Util.lua", {}); Stub.load("Locale.lua", ns); Stub.load("Consumables.lua", ns)
  return ns
end
local function each(ns, fn)
  for _, role in ipairs(ns.Consumables.ROLES) do
    local sections = ns.Consumables.List(role); assert(#sections == 7, role)
    for _, section in ipairs(sections) do
      assert(rawget(ns.L, "CONS_SEC_" .. section[1]), section[1]); assert(#section[2] > 0, role .. " " .. section[1])
      local seen = {}
      for _, row in ipairs(section[2]) do
        local id = row[1] or row.spell
        assert(type(id) == "number" and not seen[id], role .. " " .. section[1] .. " " .. tostring(id)); seen[id] = true
        if row[1] then assert(type(row[2]) == "string" and type(row[3]) == "string" and not row[3]:match("^CONS_"), id) end
        if row.prof then assert(rawget(ns.L, "PROF_" .. row.prof), row.prof) end
        if row.spell then assert(row.prof == "enchanting" and type(row.skill) == "number" and #row.mats > 0, id) end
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
    for _, role in ipairs(C.ROLES) do for _, sec in ipairs(C.List(role, upTo)) do
      for _, row in ipairs(sec[2]) do if row[1] == id then return true end end end end
    return false
  end
  for _, k in ipairs(C.PATCHES) do assert(rawget(ns.L, "CONS_PATCH_" .. k), k) end
  assert(not has(nil, 274274) and not has("now", 18262) and not has("gone", 20079) and has(nil, 13510))
  assert(has("mc", 18262) and not has("mc", 20079) and has("zg", 20079) and not has("zg", 274274) and has("hyjal", 274274))
  for _, lists in pairs(C.LISTS.forever) do for _, sec in ipairs(lists) do for _, row in ipairs(sec[2]) do
    assert(row.patch == nil or (row.patch ~= "now" and has(row.patch, row[1])), tostring(row[1])) end end end end},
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
  assert(grizzly.from:find("240") and find(F, 13510).extra == nil) end},
{"every role and every text of the page exists", function()
  local ns = load()
  for _, role in ipairs(ns.Consumables.ROLES) do assert(rawget(ns.L, "CONS_ROLE_" .. role), role) end
  for _, k in ipairs({"OPT_CONSUMABLES", "CONS_SUBTITLE", "CONS_DISCLAIMER", "CONS_STACK_forever"}) do assert(rawget(ns.L, k), k) end end},
}

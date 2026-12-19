-- The trinket lists: well formed, most worn first, and the numbers are the Warcraft Logs tally's.
local function load()
  local ns = Stub.load("Util.lua", {}); Stub.load("Locale.lua", ns); Stub.load("Trinkets.lua", ns)
  return ns
end
local function find(T, spec, id)
  for _, section in ipairs(T.List(spec)) do
    for _, row in ipairs(section[2]) do if row[1] == id then return row, section[1] end end
  end
end
-- The tally the lists were written from, added up over its raids: per spec the number of
-- parses, how often each trinket was worn, and the same on the undead bosses.
local function tally(file)
  local specs, undead = {}, {}
  for line in io.lines(file) do
    local spec, n, worn = line:match('^%s*"(%a+)": {"n": (%d+), "worn": {(.-)}}')
    if spec then
      local s = specs[spec] or { n = 0, worn = {} }
      specs[spec] = s
      s.n = s.n + tonumber(n)
      for id, count in worn:gmatch('"(%d+)":(%d+)') do s.worn[tonumber(id)] = (s.worn[tonumber(id)] or 0) + tonumber(count) end
    end
    spec, n, worn = line:match('^%s*"(%a+)": {"n": (%d+), "worn": (%d+)}')
    if spec then undead[spec] = { n = tonumber(n), worn = tonumber(worn) } end
  end
  return specs, undead
end
local NAMES = { arms = "Arms", fury = "Fury", prot = "Protection" }

return {
{"every spec has its lists: a number, a name, what it gives and where it comes from on every row", function()
  local ns = load(); local T = ns.Trinkets
  assert(#T.SPECS == 3)
  for _, spec in ipairs(T.SPECS) do
    assert(rawget(ns.L, "PRESET_" .. spec) and T.SAMPLE[spec] > 0, spec)
    local sections, seen = T.List(spec), {}
    assert(#sections >= 2 and sections[1][1] == "worn", spec)
    for _, section in ipairs(sections) do
      assert(rawget(ns.L, "TRINK_SEC_" .. section[1]), section[1]); assert(#section[2] > 0, spec .. " " .. section[1])
      for _, row in ipairs(section[2]) do
        local id = row[1]
        assert(type(id) == "number" and not seen[id], spec .. " " .. tostring(id)); seen[id] = true
        assert(type(row[2]) == "string" and #row[2] > 0, id)
        assert(type(row[3]) == "string" and not row[3]:match("^TRINK_") and #row[3] <= 38, id)    -- the cell holds one line
        assert(type(row.from) == "string" and not row.from:match("^TRINK_"), id)
        assert(type(row.seen) == "number" and row.seen >= 0 and row.seen <= (row.of or T.SAMPLE[spec]), id)
        assert(row.prof == nil and row.mats == nil and row.spell == nil, id)
      end
    end
  end
  assert(#T.List("nobody") == 0) end},
{"the share of the top 100 wearing a trinket: a whole percent, under one, or none", function()
  local T = load().Trinkets
  local heart, section = find(T, "fury", 22321)
  assert(section == "worn" and heart.share == 86 and heart.worn == "86%", heart.worn)
  assert(find(T, "arms", 11815).worn == "53%" and find(T, "prot", 272437).worn == "89%")
  assert(T.Worn(0, 100) == "0%" and T.Worn(1, 2204) == "<1%" and T.Worn(22, 2199) == "1%" and T.Worn(100, 100) == "100%")
  assert(T.Share(1887, 2204) == 86 and T.Share(1, 2204) == 0 and T.Share(0, 0) == 0)
  for _, spec in ipairs(T.SPECS) do
    for _, section in ipairs(T.List(spec)) do
      for _, row in ipairs(section[2]) do assert(row.worn == T.Worn(row.seen, row.of or T.SAMPLE[spec]), row[2]) end
    end
  end end},
{"the first list is what the top 100 wear most, most worn first", function()
  local T = load().Trinkets
  for _, spec in ipairs(T.SPECS) do
    local rows = T.List(spec)[1][2]
    for i = 2, #rows do assert(rows[i - 1].seen >= rows[i].seen, spec .. " " .. rows[i][2]) end
    assert(rows[1].share >= 50, spec)
  end
  assert(T.List("fury")[1][2][1][1] == 22321 and T.List("arms")[1][2][2][1] == 11815 and T.List("prot")[1][2][1][1] == 272437) end},
{"Seal of the Dawn is listed for the undead bosses, with its share there", function()
  local T = load().Trinkets
  for _, spec in ipairs(T.SPECS) do
    local seal, section = find(T, spec, 13209)
    assert(section == "undead" and seal.of and seal.of < T.SAMPLE[spec] and seal.share >= 50, spec)
  end end},
{"Protection has a list for staying alive: Warcraft Logs ranks tanks by damage", function()
  local ns = load(); local T = ns.Trinkets
  local stabilizer, section = find(T, "prot", 272440)
  assert(section == "survive" and stabilizer.from:find("Adaptive Combat Assistant"))     -- the two can't be worn together
  assert(select(2, find(T, "prot", 278208)) == "survive" and not find(T, "fury", 272440))
  assert(rawget(ns.L, "TRINK_NOTE_prot"):find("damage")) end},
{"the numbers are the tally's: tools/trinkets/wcl-<date>.json added up over its raids", function()
  local T = load().Trinkets
  local specs, undead = tally("tools/trinkets/wcl-" .. T.READ .. ".json")
  for _, spec in ipairs(T.SPECS) do
    local t = specs[NAMES[spec]]
    assert(t and t.n == T.SAMPLE[spec], spec)
    for _, section in ipairs(T.List(spec)) do
      for _, row in ipairs(section[2]) do
        if section[1] == "undead" then
          assert(row.seen == undead[NAMES[spec]].worn and row.of == undead[NAMES[spec]].n, spec)
        else
          assert(row.of == nil and row.seen == (t.worn[row[1]] or 0), spec .. " " .. row[2] .. " " .. tostring(t.worn[row[1]]))
        end
      end
    end
  end end},
{"every text of the page exists", function()
  local ns = load()
  for _, k in ipairs({"OPT_TRINKETS", "TRINK_HINT", "TRINK_WORN", "TRINK_SAMPLE", "TRINK_NOTE_prot", "TRINK_UNDEAD"}) do assert(rawget(ns.L, k), k) end
  assert(ns.L.TRINK_WORN:format("86%"):find("86%%") and ns.L.TRINK_SAMPLE:format("Fury", "18 Dec 2026"):find("Fury.*18 Dec 2026"))
  assert(ns.Trinkets.READ:match("^%d%d%d%d%-%d%d%-%d%d$") and type(ns.Trinkets.READ_TEXT) == "string") end},
}

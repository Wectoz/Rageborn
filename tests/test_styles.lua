local ns = Stub.load("Util.lua", {})
Stub.load("Locale.lua", ns)
local missing = {}          -- file IDs the fake client "doesn't have"
CreateFrame = function()
  local f = {}
  function f:Hide() end
  function f:CreateTexture()
    return { SetTexture = function(_, file) if missing[file] then return false end return true end }
  end
  return f
end
Stub.load("ArtList.lua", ns)
Stub.load("PaintedList.lua", ns)
Stub.load("SigilList.lua", ns)
missing[ns.ART[2][1]] = true
Stub.load("Styles.lua", ns)
local Styles = ns.Styles
local function tga(name)
  local f = assert(io.open("Rageborn/Media/Textures/" .. name .. ".tga", "rb"), name .. " missing")
  local d = f:read(18); f:close()
  local w, h = d:byte(13) + d:byte(14) * 256, d:byte(15) + d:byte(16) * 256
  return d:byte(3), d:byte(17), w, h
end
local function pow2(n) while n > 1 do if n % 2 ~= 0 then return false end n = n / 2 end return n == 1 end
-- A widget that accepts any method, remembers the last arguments of each, and returns
-- another such widget from Create* calls: enough to run every style builder.
local function widget()
  local w = { calls = {}, made = {} }
  return setmetatable(w, { __index = function(_, method)
    return function(self, ...)
      w.calls[method] = { ... }
      if method == "GetFont" then return "Fonts\\FRIZQT__.TTF", 12, "" end
      if method:match("^Create") then local c = widget(); w.made[#w.made + 1] = c; return c end
      if method == "SetTexture" then w.texture = ... end
    end
  end })
end
local function build(key, alertKey)
  local realCreate = CreateFrame
  CreateFrame = function() return widget() end
  UIParent, GameFontNormal = widget(), widget()
  local f = widget()
  local style = Styles.Get(key).build(f, { key = alertKey or "overpower", icon = "icon" })
  CreateFrame = realCreate
  return style, f
end
-- the art textures of a painted or game style: those whose file is not the icon
local function shownState(tex) local c = tex.calls.SetShown; return c == nil or c[1] == true end
local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do if a[i] ~= b[i] then return false end end
  return true
end
-- SetTexCoord with eight numbers says which point of the file each corner shows (UL, LL, UR,
-- LR). Walking the corners clockwise, the file's points go round clockwise too when the art
-- is turned (> 0) and the other way when it is mirrored (< 0).
local function turn(c)
  local p, sum = { {c[1], c[2]}, {c[5], c[6]}, {c[7], c[8]}, {c[3], c[4]} }, 0
  for i = 1, 4 do local a, b = p[i], p[i % 4 + 1]; sum = sum + a[1] * b[2] - b[1] * a[2] end
  return sum
end

return {
{"every style builds and runs all its methods without error", function()
  for _, d in ipairs(Styles.List()) do
    local s = build(d.key)
    assert(type(s.SetColor) == "function", d.key)
    Styles.Call(s, "SetColor", 1, 0.5, 0.2, true); Styles.Call(s, "SetColor", 1, 1, 1, false)
    Styles.Call(s, "SetIcon", "x"); Styles.Call(s, "SetTime", 4.2, 10); Styles.Call(s, "SetTime", nil, nil)
    Styles.Call(s, "SetStacks", 3); Styles.Call(s, "SetSpread", 1.4); Styles.Call(s, "SetHint", "x")
    Styles.Call(s, "SetHint", nil); Styles.Call(s, "SetName", "n"); Styles.Call(s, "Animate", 0.016, 1.5)
    for _, side in ipairs({"both", "left", "right"}) do Styles.Call(s, "SetSides", side) end
    for _, part in ipairs({"icon", "timer", "name"}) do Styles.Call(s, "SetPart", part, false) end
  end end},
{"two-sided styles can show one side only", function()
  for _, key in ipairs({"paint:legacy_overpower_side1", "arcs", "art" .. ns.ART[1][1]}) do
    local s = build(key); assert(s.left and s.right, key .. " has no left/right")
    s.SetSides("left");  assert(shownState(s.left) and not shownState(s.right), key .. " left")
    s.SetSides("right"); assert(not shownState(s.left) and shownState(s.right), key .. " right")
    s.SetSides("both");  assert(shownState(s.left) and shownState(s.right), key .. " both")
  end end},
{"painted art keeps its own colours until recoloured", function()
  local s = build("paint:legacy_overpower_side1")
  s.SetColor(0.2, 0.4, 1, false)
  assert(s.left.calls.SetDesaturated[1] == false); local c = s.left.calls.SetVertexColor
  assert(c[1] == 1 and c[2] == 1 and c[3] == 1)
  s.SetColor(0.2, 0.4, 1, true)
  assert(s.left.calls.SetDesaturated[1] == true); c = s.right.calls.SetVertexColor
  assert(c[1] == 0.2 and c[2] == 0.4 and c[3] == 1) end},
{"colour presets: at least eight, unique keys, valid colours", function()
  assert(#Styles.COLORS >= 8); local seen = {}
  for _, c in ipairs(Styles.COLORS) do
    assert(type(c.key) == "string" and not seen[c.key], tostring(c.key)); seen[c.key] = true
    for _, v in ipairs({c.r, c.g, c.b}) do assert(type(v) == "number" and v >= 0 and v <= 1, c.key) end
  end end},
{"the six shape styles are registered", function()
  for _, k in ipairs({"ring", "square", "arcs", "frame", "bar", "vignette"}) do
    local d = Styles.Get(k); assert(d and d.family == "shape" and type(d.build) == "function", k) end end},
{"arcs has two sides, ring does not", function() assert(Styles.Get("arcs").sides == true); assert(not Styles.Get("ring").sides) end},
{"the square style takes colour, icon and timer, and holds still", function()
  local d = Styles.Get("square"); assert(d.label == "Square" and not d.sides and not d.canPlace)
  local s, f = build("square")
  assert(s.icon.calls.SetSize[1] == 56 and s.icon.texture == "icon")
  s.SetIcon("other"); assert(s.icon.texture == "other")
  s.SetTime(4.2, 10); assert(s.timer.calls.SetText[1] == "4.2"); s.SetTime(nil); assert(s.timer.calls.SetText[1] == "")
  assert(s.timer.calls.SetPoint[5] == 0)                                     -- the timer is on the icon
  s.SetColor(0.2, 0.4, 1)
  local edges, glow = 0, nil
  for _, t in ipairs(f.made) do
    if t.calls.SetColorTexture then                                         -- the border: thin, in the alert's colour
      edges = edges + 1; local c, size = t.calls.SetVertexColor, t.calls.SetSize
      assert(c[1] == 0.2 and c[2] == 0.4 and c[3] == 1 and math.min(size[1], size[2]) == 2)
    elseif t.calls.SetBlendMode then glow = t end
  end
  assert(edges == 4 and glow.calls.SetVertexColor[3] == 1)
  assert(s.Animate == nil and glow.calls.SetVertexColor[4] == 0.18)        -- a faint halo that holds still
  s.SetPart("icon", false); assert(s.icon.calls.SetShown[1] == false) end},
{"only painted art can be placed", function()
  for _, d in ipairs(Styles.List()) do assert((d.canPlace == true) == (d.family == "painted"), d.key) end end},
{"a sides design placed on top is one copy, turned so the left of the file is up", function()
  local s = build("paint:legacy_overpower_side1"); local l, r = s.left, s.right
  local function at(t) local p = t.calls.SetPoint; return p[4], p[5] end
  local x, y = at(l); assert(x == -150 and y == 0 and l.calls.SetSize[1] == 120 and l.calls.SetSize[2] == 180)
  assert(same(l.calls.SetTexCoord, {0, 1, 0, 1}) and same(r.calls.SetTexCoord, {1, 0, 0, 1}))
  s.SetPlace("top"); x, y = at(l)
  assert(x == 0 and y == 130 and shownState(l) and not shownState(r))
  assert(l.calls.SetSize[1] == 180 and l.calls.SetSize[2] == 120)           -- the size of a top design
  local c = l.calls.SetTexCoord; assert(#c == 8)
  assert(c[1] == 0 and c[5] == 0 and c[3] == 1 and c[7] == 1)               -- top edge: the file's left; bottom: its right
  assert(turn(c) > 0)                                                       -- turned, not mirrored
  s.SetSpread(1.5); x, y = at(l); assert(x == 0 and y == 195)
  s.SetSides("right"); assert(shownState(l) and not shownState(r))          -- one copy whatever the side
  s.SetPlace("sides"); x, y = at(l); assert(x == -225 and y == 0 and not shownState(l) and shownState(r))
  s.SetPlace("top"); s.SetPlace("auto"); s.SetSides("both"); s.SetSpread(1); x, y = at(l)
  assert(x == -150 and y == 0 and shownState(l) and shownState(r) and at(r) == 150)
  assert(l.calls.SetSize[1] == 120 and l.calls.SetSize[2] == 180 and r.calls.SetSize[1] == 120)
  assert(same(l.calls.SetTexCoord, {0, 1, 0, 1}) and same(r.calls.SetTexCoord, {1, 0, 0, 1}))
  s.SetPlace("nonsense"); assert(at(l) == -150); s.SetPlace(nil); assert(at(l) == -150) end},
{"a top design placed at the sides is a pair, its foot towards the character, the right one mirrored", function()
  for _, key in ipairs({"paint:legacy_overpower_top1"}) do
    local s = build(key); local l, r = s.left, s.right
    local w, h = l.calls.SetSize[1], l.calls.SetSize[2]
    local function at(t) local p = t.calls.SetPoint; return p[4], p[5] end
    local x, y = at(l); assert(x == 0 and y == 130 and shownState(l) and not shownState(r), key)
    s.SetSides("left"); assert(shownState(l) and not shownState(r), key); s.SetSides("both")
    s.SetPlace("sides"); x, y = at(l); local rx, ry = at(r)
    assert(x == -150 and y == 0 and rx == 150 and ry == 0 and shownState(l) and shownState(r), key)
    assert(l.calls.SetSize[1] == h and l.calls.SetSize[2] == w and r.calls.SetSize[1] == h and r.calls.SetSize[2] == w, key)
    local a, b = l.calls.SetTexCoord, r.calls.SetTexCoord
    assert(a[6] == 1 and a[8] == 1 and a[2] == 0 and a[4] == 0, key)        -- left copy: the file's bottom on its right edge
    assert(b[2] == 1 and b[4] == 1 and b[6] == 0 and b[8] == 0, key)        -- right copy: the file's bottom on its left edge
    assert(turn(a) > 0 and turn(b) < 0, key)                                -- left turned, right its mirror image
    assert(same(b, {a[5], a[6], a[7], a[8], a[1], a[2], a[3], a[4]}), key)  -- exactly: left and right corners swapped
    s.SetSides("left"); assert(shownState(l) and not shownState(r), key)
    s.SetSides("right"); assert(not shownState(l) and shownState(r), key)
    s.SetSpread(2); assert(at(l) == -300 and at(r) == 300, key)
    s.SetPlace("auto"); s.SetSpread(1); x, y = at(l)
    assert(x == 0 and y == 130 and shownState(l) and not shownState(r), key)
    assert(l.calls.SetSize[1] == w and l.calls.SetSize[2] == h and same(l.calls.SetTexCoord, {0, 1, 0, 1}), key)
  end end},
{"Register rejects a duplicate key", function()
  assert(not pcall(Styles.Register, {key = "ring", family = "shape", build = function() end})) end},
{"Register rejects a style without a builder", function()
  assert(not pcall(Styles.Register, {key = "nobuild", family = "shape"})) end},
{"List puts the alert's own game piece first, shape styles next, the other game art last", function()
  local seenGame = false
  assert(Styles.List()[1].key == "gameArt" and Styles.List("overpower", "game")[1].key == "gameArt")
  for _, d in ipairs(Styles.List()) do
    if d.key == "gameArt" then elseif d.family == "game" then seenGame = true else assert(not seenGame, d.key .. " after game art") end
  end
  assert(seenGame) end},
{"List leaves out art the client doesn't have", function()
  local gone = "art" .. ns.ART[2][1]
  for _, d in ipairs(Styles.List()) do assert(d.key ~= gone) end
  assert(Styles.Get("art" .. ns.ART[1][1])) end},
{"gameArt is listed, but not for an alert without a piece of its own", function()
  assert(Styles.Get("gameArt").family == "game")
  for _, d in ipairs(Styles.List("recklessness")) do assert(d.key ~= "gameArt") end end},
{"Resolve returns the key when it exists", function() assert(Styles.Resolve("arcs") == "arcs") end},
{"Resolve falls back to ring for an unknown key", function()
  assert(Styles.Resolve("gone") == "ring"); assert(Styles.Resolve(nil) == "ring") end},
{"Resolve falls back to ring when the art file is missing", function()
  assert(Styles.Resolve("art" .. ns.ART[2][1]) == "ring") end},
{"Call ignores a method the style lacks, and a nil style", function()
  Styles.Call({SetColor = function() end}, "SetStacks", 3); Styles.Call(nil, "SetColor", 1, 1, 1) end},
{"Call passes arguments through", function()
  local got; Styles.Call({SetStacks = function(n) got = n end}, "SetStacks", 3); assert(got == 3) end},
{"FileExists answers per file and remembers", function()
  assert(Styles.FileExists(ns.ART[1][1]) == true); assert(Styles.FileExists(ns.ART[2][1]) == false) end},
{"art list has no SpellActivationOverlay-own files", function()
  assert(#ns.ART >= 70); for _, a in ipairs(ns.ART) do assert(a[1] < 30000000 and type(a[2]) == "string") end end},
{"every game piece has a class with a name; the gallery lists the warrior's first, each class together", function()
  for _, a in ipairs(ns.ART) do assert(rawget(ns.L, "CLASS_" .. a[3]), a[2]) end
  local seen, last, first = {}, nil, nil
  for _, d in ipairs(Styles.List("overpower", "game")) do
    if d.class then
      first = first or d.class
      if d.class ~= last then assert(not seen[d.class], d.class .. " listed twice"); seen[d.class] = true; last = d.class end
    end
  end
  assert(first == "WARRIOR" and seen.GENERIC and seen.MAGE) end},
{"the gallery offers every game piece the client has, whatever its class", function()
  local listed = {}
  for _, d in ipairs(Styles.List(nil, "game")) do listed[d.key] = true end
  for _, a in ipairs(ns.ART) do
    assert(listed["art" .. a[1]] or not Styles.FileExists(a[1]), a[2] .. " (" .. a[3] .. ") is not in the gallery")
  end end},
{"retail's newer overlay pieces are in the list, with their classes", function()
  local class = {}
  for _, a in ipairs(ns.ART) do assert(not class[a[1]], a[2] .. " listed twice"); class[a[1]] = a[3] end
  assert(class[4699056] == "EVOKER" and class[4699057] == "EVOKER")              -- Essence Burst, Lifespark
  assert(class[6160020] == "MAGE" and class[6160021] == "MAGE")                  -- Overpowered Missiles, Hyperthermia
  assert(class[7549744] == "DEMONHUNTER" and class[7549806] == "DEMONHUNTER")    -- Voidfall, Moment of Craving
  end},
{"the newer pieces drawn above the character are not sided; the others are", function()
  for _, file in ipairs({ 4699057, 6160020 }) do assert(Styles.Get("art" .. file).sides == false, file) end
  for _, file in ipairs({ 4699056, 6160021 }) do assert(Styles.Get("art" .. file).sides == true, file) end end},
{"a piece Forever's files lack is never offered, though the client says its file loads", function()
  -- the client answers yes to a file ID it does not have and then draws a plain block of colour
  assert(not missing[7549744] and not missing[7549806])          -- this fake client says yes too
  for _, file in ipairs({ 7549744, 7549806 }) do
    assert(ns.ART_ABSENT[file], file)
    assert(Styles.FileExists(file) == false, file)
    assert(Styles.Get("art" .. file) == nil and Styles.Resolve("art" .. file) == "ring", file)
  end
  for _, d in ipairs(Styles.List(nil, "game")) do assert(not ns.ART_ABSENT[d.file], d.label) end
  for _, d in ipairs(Styles.List("overpower", "game")) do assert(d.class ~= "DEMONHUNTER", d.label) end end},
{"every piece marked absent is on the art list, and no alert's own piece is one", function()
  local listed = {}
  for _, a in ipairs(ns.ART) do listed[a[1]] = true end
  for file in pairs(ns.ART_ABSENT) do assert(listed[file], file) end
  for key, file in pairs(Styles.OWN_ART) do assert(not ns.ART_ABSENT[file], key) end end},
{"painted art is registered from the list", function()
  assert(#ns.PAINTED >= 21)
  for _, p in ipairs(ns.PAINTED) do
    local d = Styles.Get("paint:" .. p.file); assert(d and d.family == "painted" and d.alert == p.alert, p.file)
    assert(p.layout == "sides" or p.layout == "top" or p.layout == "emblem", p.file)
    assert(d.sides == (p.layout == "sides"), p.file)
  end end},
{"every proc alert has at least two side designs and one top design", function()
  for _, key in ipairs({"overpower", "revenge", "execute", "victoryRush", "interrupt", "battleShout", "lowHealth"}) do
    local sides, tops = 0, 0
    for _, p in ipairs(ns.PAINTED) do
      if p.alert == key and p.layout == "sides" then sides = sides + 1 end
      if p.alert == key and p.layout == "top" then tops = tops + 1 end
    end
    assert(sides >= 2 and tops >= 1, key)
  end end},
{"List for an alert: the art made for it (sigil, then painted), the art made for others, shapes, game art", function()
  local rank, lastRank = {own = 1, others = 2, shape = 3, game = 4}, 0
  local own, firstOwn = 0, nil
  for _, d in ipairs(Styles.List("overpower")) do
    if d.key ~= "gameArt" then      -- the alert's own game piece comes first, before the ranks
      local r = d.alert and (d.alert == "overpower" and rank.own or rank.others) or rank[d.family]
      assert(r >= lastRank, d.key); lastRank = r
      if r == 1 then own = own + 1; firstOwn = firstOwn or d.key end
    end
  end
  assert(own >= 4 and lastRank == 4 and firstOwn == "sigil:overpower") end},
{"List without an alert still lists everything once", function()
  local seen = {}
  for _, d in ipairs(Styles.List()) do assert(not seen[d.key], d.key); seen[d.key] = true end
  assert(seen["paint:legacy_overpower_side1"] and seen.ring and seen.gameArt)
  -- the modern set is not shipped
  assert(not seen["paint:overpower_side1"] and not Styles.Get("paint:overpower_side1")) end},
{"every design is in exactly one gallery menu, its family's, and every menu has a name and designs", function()
  local n, total = {}, 0
  for _, c in ipairs(Styles.CATEGORIES) do n[c] = 0; assert(rawget(ns.L, "OPT_CAT_" .. c), c) end
  for _, d in ipairs(Styles.List()) do
    assert(n[d.category] and d.category == d.family, d.key)
    n[d.category] = n[d.category] + 1
  end
  for _, c in ipairs(Styles.CATEGORIES) do
    local list = Styles.List("overpower", c)
    assert(#list == n[c] and n[c] > 0, c); total = total + #list
    for _, d in ipairs(list) do assert(d.category == c, d.key) end
  end
  assert(total == #Styles.List("overpower")) end},
{"the sigil set is registered from its list: one piece per alert, every file a 32-bit TGA of its layout's size", function()
  assert(#ns.SIGIL == 10)
  for _, p in ipairs(ns.SIGIL) do
    local d = Styles.Get("sigil:" .. p.alert); assert(d and d.family == "sigil" and d.alert == p.alert and d.label == p.label, p.file)
    assert(d.sides == (p.layout == "sides") and not d.canPlace, p.file)
    assert(p.scale > 0.3 and p.scale <= 1 and #p.color == 3, p.file)
    local f = assert(io.open("Rageborn/Media/Art/" .. p.file .. ".tga", "rb"), p.file .. " missing")
    local h = f:read(18); local len = f:seek("end"); f:close()
    local w, hh = h:byte(13) + h:byte(14) * 256, h:byte(15) + h:byte(16) * 256
    local want = ({sides = {256, 512}, top = {512, 256}})[p.layout]
    assert(h:byte(3) == 2 and h:byte(17) == 32 and w == want[1] and hh == want[2] and len == 18 + w * hh * 4, p.file)
  end end},
{"a sigil piece is drawn solid at its own smaller size, in its own colour until Tint is on, and is not turned", function()
  local entry; for _, p in ipairs(ns.SIGIL) do if p.alert == "execute" then entry = p end end
  local s = build("sigil:execute", "execute")
  assert(s.left.calls.SetBlendMode[1] == "BLEND" and s.SetPlace == nil)
  local size = s.left.calls.SetSize
  assert(math.abs(size[1] - 128 * entry.scale) < 0.01 and math.abs(size[2] - 256 * entry.scale) < 0.01)
  assert(s.left.calls.SetPoint[4] == -150 and s.right.calls.SetPoint[4] == 150)                -- where a game piece stands
  s.SetColor(0.1, 0.2, 0.3, false); local c = s.left.calls.SetVertexColor
  assert(c[1] == entry.color[1] and c[2] == entry.color[2] and c[3] == entry.color[3])
  assert(s.left.calls.SetDesaturated[1] == false)
  s.SetColor(0.1, 0.2, 0.3, true); c = s.right.calls.SetVertexColor; assert(c[1] == 0.1 and c[2] == 0.2 and c[3] == 0.3)
  s.Animate(nil, 0); assert(s.left.calls.SetAlpha[1] == 1)
  local low = build("sigil:lowHealth", "lowHealth"); low.Animate(nil, 0)
  assert(math.abs(low.left.calls.SetAlpha[1] - 0.55) < 1e-9)                                   -- the faint one
  local top = build("sigil:interrupt", "interrupt"); local ts = top.left.calls.SetSize
  assert(ts[1] > ts[2] and top.left.calls.SetPoint[5] == 130 and top.right.calls.SetShown[1] == false) end},
{"stacks on a game piece: the whole piece stays, a gem per stack under the character, a used one emptied", function()
  local s, f = build("gameArt", "enrage")
  local function gems() local on, lit = 0, 0 for _, sl in ipairs(s.gems.slots) do if sl.on then on = on + 1; if sl.lit then lit = lit + 1 end end end return on, lit end
  for _, t in ipairs(f.made) do assert(t.texture ~= 450920) end                       -- no small arcs any more
  assert(shownState(s.left) and shownState(s.right) and gems() == 0)                 -- no stacks: no gems
  s.SetStacks(3); assert(shownState(s.left) and shownState(s.right))
  local on, lit = gems(); assert(on == 3 and lit == 3)
  Stub.now = 50; s.SetStacks(2); on, lit = gems(); assert(on == 3 and lit == 2)       -- still three sockets, one empty
  local went = s.gems.slots[3]; assert(went.went == 50 and shownState(went.gem))     -- it bursts out ...
  s.gems:Animate(50.06); assert(went.gem.calls.SetAlpha[1] < 1 and shownState(went.burst))
  s.gems:Animate(50.2); assert(not shownState(went.gem) and not shownState(went.burst))   -- ... and is gone
  s.SetStacks(nil); assert(gems() == 0)
  s.SetStacks(1); on, lit = gems(); assert(on == 1 and lit == 1)                      -- counts afresh
  s.SetStacks(nil); s.SetStacks(1, 3); on, lit = gems(); assert(on == 3 and lit == 1) -- a known maximum: all its sockets
  s.SetStacks(nil, 3); on, lit = gems(); assert(on == 3 and lit == 3)                 -- count unknown, maximum known: full
  s.SetStacks(12); on, lit = gems(); assert(on == 1 and lit == 1 and s.gems.count.calls.SetText[1] == 12)   -- too many: one gem and the count
  Stub.now = 0 end},
{"a gem gained pops in from 75 % past 110 % to its size; at the cap the gems turn gold and gleam", function()
  local s = build("square", "sunder")
  Stub.now = 10; s.SetStacks(1, 5); s.SetStacks(2, 5)
  local sl = s.gems.slots[2]; assert(sl.came == 10)
  s.gems:Animate(10); assert(math.abs(sl.gem.calls.SetSize[1] - 26 * 0.75) < 0.01)
  s.gems:Animate(10.08); assert(math.abs(sl.gem.calls.SetSize[1] - 26 * 1.1) < 0.01)
  s.gems:Animate(10.2); assert(sl.gem.calls.SetSize[1] == 26)
  s.SetStacks(5, 5, true); assert(s.gems.capped and sl.gem.calls.SetVertexColor[2] == 0.83)
  for i = 1, 5 do assert(s.gems.slots[i].came == 10) end
  s.SetStacks(4, 5, false); assert(not s.gems.capped)
  Stub.now = 0 end},
{"a design reused for another alert shows that alert's sockets: five for Sunder, then three for Gore Drinker", function()
  local s = build("square", "sunder"); s.SetStacks(3, 5); s.SetStacks(3, 3)
  local on = 0; for _, sl in ipairs(s.gems.slots) do if sl.on then on = on + 1 end end; assert(on == 3) end},
{"the bar shows stacks as one large count, gold at the cap", function()
  local s = build("bar", "sunder"); s.SetStacks(3, 5, false)
  assert(s.count.calls.SetText[1] == 3 and s.count.calls.SetTextColor[2] == 1 and #s.gems.slots == 0)
  s.SetStacks(5, 5, true); assert(s.count.calls.SetText[1] == 5 and s.count.calls.SetTextColor[2] == 0.83)
  s.SetStacks(nil); assert(s.count.calls.SetText[1] == "") end},
{"charges spent and won back within a moment: each gem plays only its latest change; the row moves as a whole", function()
  local s = build("gameArt", "goreDrinker"); Stub.now = 30; s.SetStacks(3, 3)
  Stub.now = 30.1; s.SetStacks(2, 3); Stub.now = 30.2; s.SetStacks(1, 3); Stub.now = 30.3; s.SetStacks(0 + 1, 3)
  Stub.now = 30.35; s.SetStacks(3, 3)                    -- all three back before the bursts are over
  for i = 2, 3 do local sl = s.gems.slots[i]; assert(sl.lit and sl.went == nil and sl.came == 30.35, i) end
  s.gems:Animate(30.6); for i = 1, 3 do assert(shownState(s.gems.slots[i].gem) and s.gems.slots[i].came == nil) end
  Stub.now = 30.7; s.SetStacks(2, 3); assert(s.gems.slots[3].went == 30.7 and s.gems.slots[3].came == nil)
  s.gems:SetOffset(40, -20); local p = s.gems.slots[2].socket.calls.SetPoint
  assert(p[4] == 40 and p[5] == -88 - 20)
  Stub.now = 0 end},
{"gems keep their size on screen whatever the alert's size", function()
  local s = build("gameArt", "goreDrinker"); s.SetStacks(3, 3)
  s.gems:SetScale(1 / 0.75); assert(math.abs(s.gems.slots[1].socket.calls.SetSize[1] - 26 / 0.75) < 0.01) end},
{"Gore Drinker: the claw piece's own three lines are the stacks, each behind its mask; the outer line goes first", function()
  local s, f = build("gameArt", "goreDrinker")
  local function lines() local n = {} for _, t in ipairs(f.made) do if t.calls.AddMaskTexture then n[#n + 1] = t end end return n end
  s.SetStacks(nil, 3); local l = lines(); assert(#l == 6 and not shownState(s.left))
  local masks = {}; for _, t in ipairs(f.made) do if t.calls.AddMaskTexture == nil and type(t.texture) == "string" and t.texture:find("claw") then masks[#masks + 1] = t.texture:match("claw%d r?$") or t.texture:match("[^\\]+$") end end
  assert(#masks == 6 and masks[1] == "claw1" and masks[4] == "claw1r", masks[4])
  for _, t in ipairs(l) do assert(shownState(t) and not t.used) end
  Stub.now = 20; s.SetStacks(2, 3); assert(l[1].used and l[4].used and not l[2].used and not l[3].used)
  s.SetColor(0.5, 0.4, 0.3, true); assert(l[2].calls.SetVertexColor[1] == 0.5 and l[2].calls.SetDesaturated[1] == true)
  s.Animate(0, 0); assert(l[1].calls.SetAlpha[1] > 0.6 and l[2].calls.SetAlpha[1] > 0.6)    -- the used claw fades ...
  Stub.now = 21; s.Animate(0, 0); assert(l[1].calls.SetAlpha[1] == 0 and l[2].calls.SetAlpha[1] > 0.6)   -- ... away
  local lit = 0; for _, sl in ipairs(s.gems.slots) do if sl.on and sl.lit then lit = lit + 1 end end; assert(lit == 2)
  Stub.now = 0
  for _, name in ipairs({"claw1", "claw2", "claw3", "claw1r", "claw2r", "claw3r"}) do local kind, bits, w, h = tga(name); assert(kind == 2 and bits == 32 and w == 64 and h == 128, name) end
  for _, name in ipairs({"socket", "gem", "gemshine"}) do local kind, bits, w, h = tga(name); assert(kind == 2 and bits == 32 and w == 64 and h == 64, name) end end},
{"every design shows stacks, for every alert: a row of gems, two lit of three, in the alert's colour", function()
  for _, alert in ipairs(ns.Data and ns.Data.ALERTS or {{key = "goreDrinker"}, {key = "overpower"}, {key = "shieldWall"}, {key = "sunder"}}) do
    for _, d in ipairs(Styles.List(alert.key)) do
      local s = build(d.key, alert.key)
      s.SetColor(1, 0.5, 0.2, false); s.SetStackColor(1, 0.5, 0.2); s.SetStacks(2, 3)
      local lit, dim = 0, 0
      for _, sl in ipairs(s.gems.slots) do if sl.on then if sl.lit then lit = lit + 1 else dim = dim + 1 end end end
      if d.key == "bar" then        -- plain: one large count on the icon, no gems
        assert(lit == 0 and dim == 0 and s.count.calls.SetText[1] == 2, d.key)
      else
        assert(lit == 2 and dim == 1, d.key .. " " .. alert.key .. " " .. lit .. " " .. dim)
        assert(s.gems.slots[1].gem.calls.SetVertexColor[2] == 0.5, d.key)
        s.SetStacks(nil); for _, sl in ipairs(s.gems.slots) do assert(not shownState(sl.socket), d.key) end
        s.SetStacks(nil, 3); assert(s.gems.slots[3].on and s.gems.slots[3].lit, d.key)
      end
    end
  end end},
{"the game's own combo-point art is used where the client has it", function()
  Styles._resetGems()
  C_Texture = { GetAtlasInfo = function(name) return name:find("^uf%-roguecp") and { width = 20 } or nil end }
  local s = build("ring", "goreDrinker"); s.SetStacks(2, 3)
  assert(Styles.GameGems() == true and s.gems.slots[1].gem.calls.SetAtlas[1] == "uf-roguecp-icon-red")
  assert(s.gems.slots[1].socket.calls.SetAtlas[1] == "uf-roguecp-bg" and s.gems.slots[3].socket.calls.SetAtlas[1] == "uf-roguecp-bg-dis")
  C_Texture = { GetAtlasInfo = function() return nil end }; Styles._resetGems(); assert(Styles.GameGems() == false)
  C_Texture = nil; Styles._resetGems() end},
{"game art is drawn solid and takes the tint; greyed first when asked", function()
  local s = build("gameArt", "shieldWall")
  assert(s.left.calls.SetBlendMode == nil)
  s.SetColor(0.5, 0.6, 0.7, true); assert(s.left.calls.SetDesaturated[1] == true and s.left.calls.SetVertexColor[1] == 0.5)
  s.SetColor(1, 1, 1, false); assert(s.left.calls.SetDesaturated[1] == false) end},
{"the side and spread settings apply to a game piece at the sides, not to one drawn above", function()
  assert(Styles.Sided(Styles.Get("gameArt"), "execute") == true and Styles.Sided(Styles.Get("gameArt"), "victoryRush") == false)
  assert(Styles.Sided(Styles.Get("arcs"), "execute") == true and Styles.Sided(Styles.Get("ring"), "execute") == false) end},
{"DefaultFor: the alert's sigil where it has one; GameDefault: the game piece when the client has it, else a shape", function()
  assert(Styles.DefaultFor({key = "shieldWall", defaultStyle = "square"}) == "sigil:shieldWall")
  assert(Styles.GameDefault({key = "shieldWall", defaultStyle = "square"}) == "gameArt")
  assert(Styles.DefaultFor({key = "lastStand", defaultStyle = "square"}) == "square" and Styles.GameDefault({key = "lastStand", defaultStyle = "square"}) == "square")
  for _, e in ipairs(ns.SIGIL) do assert(Styles.DefaultFor({key = e.alert, defaultStyle = "square"}) == "sigil:" .. e.alert, e.alert) end
  local file = Styles.OWN_ART.overpower; Styles.OWN_ART.overpower = ns.ART[2][1]   -- a file this client lacks
  assert(Styles.GameDefault({key = "overpower", defaultStyle = "gameArt"}) == "arcs")
  assert(Styles.DefaultFor({key = "overpower", defaultStyle = "gameArt"}) == "sigil:overpower")     -- the sigil is the addon's own file
  Styles.OWN_ART.overpower = file
  assert(Styles.GameDefault({key = "overpower", defaultStyle = "gameArt"}) == "gameArt")
  for key, f in pairs(Styles.OWN_ART) do assert(Styles.Get("art" .. f) or not Styles.FileExists(f), key) end end},
{"every painted file exists as a 32-bit TGA of the listed size", function()
  for _, p in ipairs(ns.PAINTED) do
    local f = assert(io.open("Rageborn/Media/Art/" .. p.file .. ".tga", "rb"), p.file .. " missing")
    local d = f:read(18); f:close()
    local w, h = d:byte(13) + d:byte(14) * 256, d:byte(15) + d:byte(16) * 256
    assert(d:byte(3) == 2 and d:byte(17) == 32, p.file)
    local want = ({sides = {256, 512}, top = {512, 256}, emblem = {256, 256}})[p.layout]
    assert(w == want[1] and h == want[2], p.file .. " " .. w .. "x" .. h)
  end end},
{"the generator writes valid TGAs", function()
  local want = {ring = {256, 256}, arc = {128, 256}, glow = {128, 128}, frame = {128, 128}, bar = {256, 32},
    spark = {128, 128}, edge = {64, 256}, mask = {128, 128}, corner = {64, 64}, blades = {128, 128},
    shield = {128, 128}, drop = {128, 128}}
  for name, size in pairs(want) do
    local kind, bpp, w, h = tga(name)
    assert(kind == 2 and bpp == 32, name); assert(w == size[1] and h == size[2], name)
    assert(pow2(w) and pow2(h), name)
  end end},
{"boost lifts a dark piece: a twin of each texture drawn as light at that share of its strength; none without it", function()
  local s, f = build("gameArt", "goreDrinker"); s.SetColor(1, 0.85, 0.85, false)
  s.Animate(0, 0); local n = 0; for _ in pairs(s.twins) do n = n + 1 end; assert(n == 0)
  s.SetBoost(0.5); s.Animate(0, 0)
  local lit = s.twins[s.left]; assert(lit and lit.calls.SetBlendMode[1] == "ADD" and lit.calls.SetAlpha[1] == 0.5)
  assert(lit.calls.SetVertexColor[2] == 0.85 and lit.calls.SetSize[1] == s.left.calls.SetSize[1])
  assert(s.twins[s.right].calls.SetTexCoord[1] == 1)                                 -- mirrored like its piece
  s.SetStacks(3, 3); s.Animate(0, 0); n = 0; for t, c in pairs(s.twins) do if t.calls.AddMaskTexture then n = n + 1; assert(c.calls.AddMaskTexture) end end
  assert(n == 6)                                                                     -- each claw line has its own, behind the same mask
  s.SetBoost(0); s.Animate(0, 0); assert(lit.calls.SetShown[1] == false) end},
{"low health beats in strength only, 80 to 100 %, and never in size; the screen's edge is a thin, faint rim", function()
  local s = build("gameArt", "lowHealth"); s.Animate(0, 0.25)
  assert(s.left.calls.SetSize[1] == 128 and s.left.calls.SetAlpha[1] == 1)
  s.Animate(0, 0.75); assert(math.abs(s.left.calls.SetAlpha[1] - 0.8) < 0.001 and s.left.calls.SetSize[1] == 128)
  local v = build("vignette", "lowHealth"); v.Animate(0, 0.25); assert(math.abs(v.host.calls.SetAlpha[1] - 0.28) < 0.001)
  v.Animate(0, 0.75); assert(math.abs(v.host.calls.SetAlpha[1] - 0.18) < 0.001) end},
{"icon, timer, name, stacks and stance hint never land on each other, in any design", function()
  -- the screen's edge has them too, under the character (it had no icon at all)
  local v = build("vignette", "lowHealth")
  assert(v.icon and #v.parts.icon == 1 and v.icon.calls.SetPoint[5] == -120 and v.timer.calls.SetPoint[5] == -150)
  -- top and bottom of each part, as placed, in the design's own units (an alert's size scales
  -- them together; what the gems' own size and place add on screen is not covered here)
  local function span(region, h) local p = region.calls.SetPoint; return p[5] + h / 2, p[5] - h / 2, p[4] end
  for _, key in ipairs({"ring", "square", "arcs", "frame", "bar", "vignette", "gameArt", "paint:legacy_overpower_side1", "sigil:goreDrinker"}) do
    local s = build(key, "goreDrinker")
    s.SetPart("icon", true); s.SetStacks(3, 3)
    local parts = {}
    local iconTop, iconFoot, iconX = span(s.icon, s.icon.calls.SetSize[2])
    -- meant to be on the icon: the time in Ring, Square and Frame (written over it)
    local onIcon = s.timer.calls.SetPoint[5] == s.icon.calls.SetPoint[5] and s.timer.calls.SetPoint[4] == iconX
    if not onIcon then parts[#parts + 1] = { "timer", span(s.timer, s.timer.calls.SetFont[2]) } end
    parts[#parts + 1] = { "icon", iconTop, iconFoot, iconX }
    parts[#parts + 1] = { "name", span(s.name, 12) }
    -- the lit gem (the socket's rim may touch). Not in Bar: its stacks are one count on the icon
    if key ~= "bar" then parts[#parts + 1] = { "gems", s.gems.y + 11, s.gems.y - 11, s.gems.x } end
    for i = 1, #parts do
      for j = i + 1, #parts do
        local a, b = parts[i], parts[j]
        local beside = math.abs(a[4] - b[4]) >= 60                              -- Bar: icon left, name over the bar, time at its right end
        assert(beside or a[3] >= b[2] or b[3] >= a[2], key .. ": " .. a[1] .. " over " .. b[1])
      end
    end
    -- the stance hint stands beside the icon, never on it
    s.SetHint("stance")
    local hx, hy = s.hint.calls.SetPoint[4], s.hint.calls.SetPoint[5]
    local ix = s.icon.calls.SetPoint[4]
    local apart = math.abs(hx - ix) >= (s.icon.calls.SetSize[1] + 26) / 2 - 12 or hy - 13 >= iconTop - 12 or hy + 13 <= iconFoot
    assert(apart, key .. ": the stance hint covers the icon")
  end
  -- painted art without its icon: the hint keeps the icon's place under the character
  local s = build("paint:legacy_overpower_side1", "overpower"); s.SetPart("icon", false); s.SetHint("stance")
  assert(s.hint.calls.SetPoint[4] == 0) end},

}

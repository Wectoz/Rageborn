-- The settings window, laid out: can the mouse reach every control, and does the wheel move
-- every scrolled list? (tests/layout.lua says how the client decides.)
local Layout = dofile("tests/layout.lua")
local made = {}
Stub.regions = nil
CreateFrame = function(kind, _, parent) local w = Layout.widget(kind, parent); made[#made + 1] = w; return w end
InCombatLockdown = function() return false end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
UIParent.GetCenter = function() return 960, 540 end
UIParent.GetEffectiveScale = function() return 1 end
local cursor, held = { 900, 500 }, true
GetCursorPosition = function() return cursor[1], cursor[2] end
IsMouseButtonDown = function() return held end
StaticPopupDialogs = {}
StaticPopup_Show = function() end
ACCEPT, CANCEL = "Accept", "Cancel"

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "FxList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Trinkets.lua", "ReadyData.lua", "Ready.lua", "Options.lua"}) do Stub.load(f, ns) end
ns.Say = function() end
ns.Detect = setmetatable({ IsKnown = function() return true end, InCombat = function() return false end,
                           BuffsLeft = function() return {}, false end },
  { __index = function() return function() end end })
local O, DB = ns.Options, ns.DB

local function click(label)
  for _, w in ipairs(made) do
    local text = rawget(w, "text")
    if w.kind == "Button" and Layout.shown(w) and text and text.calls.SetText[1] == label then w.scripts.OnClick(w); return end
  end
  error(label)
end

local function visit(check)
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  O:Select("general"); check("empty")
  DB:ApplyPreset("standard"); check("general")
  click("More settings"); check("more")
  for _, def in ipairs(ns.Data.ALERTS) do
    O:Select("alert", def.key); check("basics " .. def.key)
    click("Appearance"); check("appearance " .. def.key)
    if def.spells and def.kind ~= "buff" then click("Button glow"); check("glow " .. def.key) end
  end
  local o = DB:Alert("overpower")
  o.sound = "bell"; O:Select("alert","overpower"); check("muted")
  click("Appearance")
  for _, style in ipairs({"paint:legacy_overpower_side1", "gameArt", "ring", "vignette"}) do
    o.style = style; O:Refresh(); check(style)
  end
  o.onScreen = false; O:Refresh(); check("hidden art")
  ns.Detect.IsKnown = function() return false end
  O:Refresh(); check("unlearned")
  click("Only spells I know"); check("filtered"); click("Only spells I know")
  ns.Detect.IsKnown = function() return true end
  O:Select("gallery", "overpower"); check("gallery")
  O:Select("gallery", "lowHealth", true); check("gallery as picker")
  for _, page in ipairs({ "ready", "macros", "consumables", "enchanting", "trinkets", "profiles" }) do O:Select(page); check(page) end
end

return {
{"the layout model: a frame over a button blocks it, a child or a lower frame doesn't, a clipped one is out of reach", function()
  local W = Layout.widget
  local win = W("Frame", UIParent); win:SetSize(400, 300); win:SetPoint("CENTER", UIParent, "CENTER", 0, 0); win:EnableMouse(true)
  local bar = W("Frame", win); bar:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0); bar:SetSize(400, 40); bar:EnableMouse(true)
  local close = W("Button", win); close:SetPoint("TOPLEFT", win, "TOPLEFT", 360, -4); close:SetSize(36, 32)
  close:SetScript("OnClick", function() end)
  local l, b, r, t = Layout.rect(close); assert(l == 760 + 360 and t == 690 - 4 and r - l == 36 and t - b == 32)
  local lines, looked = Layout.blocked({ win, bar, close }); assert(looked == 1 and #lines == 1, lines[1])   -- the bug this was written for
  close.parent = bar; assert(#Layout.blocked({ win, bar, close }) == 0)                 -- its fix: a child of the bar
  close.parent = win; bar:EnableMouse(false); assert(#Layout.blocked({ win, bar, close }) == 0)
  bar:EnableMouse(true); close:SetFrameLevel(5); assert(#Layout.blocked({ win, bar, close }) == 0)
  close.level = nil; bar:Hide(); assert(#Layout.blocked({ win, bar, close }) == 0)
  local sf = W("ScrollFrame", win); sf:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -50); sf:SetSize(200, 100)
  local child = W("Frame", sf); child:SetSize(200, 500); sf:SetScrollChild(child)
  local row = W("Button", child); row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -300); row:SetSize(200, 20)
  row:SetScript("OnClick", function() end)
  assert(select(2, Layout.blocked({ win, sf, child, row })) == 0)                       -- below the list's foot: not on show
  sf:SetVerticalScroll(250); assert(select(2, Layout.blocked({ win, sf, child, row })) == 1)
  assert(#Layout.deafToWheel({ win, sf, child, row }) == 1)
  row:EnableMouseWheel(true); row:SetScript("OnMouseWheel", function() end); assert(#Layout.deafToWheel({ win, sf, child, row }) == 0) end},
{"nothing covers a control on any page of the settings window", function()
  local bad, total = {}, 0
  visit(function(page)
    local lines, looked = Layout.blocked(made)
    total = total + looked
    for _, line in ipairs(lines) do bad[#bad + 1] = page .. ": " .. line end
  end)
  assert(total > 300, "controls looked at: " .. total)
  assert(#bad == 0, #bad .. " covered controls, e.g.\n  " .. table.concat(bad, "\n  ", 1, math.min(#bad, 25))) end},
{"with a dropdown open, its rows can be pressed and everything else is behind the click-catcher", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("general")
  click("More settings")
  local opened = 0
  for _, d in ipairs(made) do
    if d.kind == "Button" and rawget(d, "w") and d.scripts.OnClick and Layout.shown(d) then
      d.scripts.OnClick(d); opened = opened + 1
      local rows, reach = 0, {}
      for _, line in ipairs(Layout.blocked(made)) do reach[line:match("^(.-)  <%-")] = true end
      for _, r in ipairs(made) do
        if rawget(r, "item") and Layout.shown(r) then rows = rows + 1; assert(not reach[Layout.name(r)], "popup row covered: " .. Layout.name(r)) end
      end
      assert(rows > 0, "no rows"); d.scripts.OnClick(d)      -- and shut again
    end
  end
  assert(opened > 0) end},
{"every handler of every frame on show runs without an error, with a client that answers where things are", function()
  local HANDLERS = { "OnEnter", "OnLeave", "OnMouseDown", "OnUpdate", "OnMouseUp", "OnDragStart", "OnDragStop", "OnMouseWheel",
                     "OnEditFocusGained", "OnTextChanged", "OnEnterPressed", "OnEscapePressed", "OnEditFocusLost", "OnValueChanged" }
  local ARGS = { OnMouseDown = { "LeftButton" }, OnMouseUp = { "LeftButton" }, OnUpdate = { 0.02 }, OnMouseWheel = { -1 },
                 OnTextChanged = { true }, OnValueChanged = { 80 } }
  local bad, ran = {}, 0
  visit(function(page)
    for i = 1, #made do       -- by index: a handler may make more frames
      local w = made[i]
      local on, up = true, w
      while up and up ~= UIParent do on = on and up.shown; up = rawget(up, "parent") end
      for _, h in ipairs(on and HANDLERS or {}) do
        local fn = w.scripts[h]
        if fn then
          ran = ran + 1
          cursor[2] = cursor[2] - 7       -- the cursor moves between calls, as in a drag
          local ok, err = pcall(fn, w, unpack(ARGS[h] or {}))
          if not ok then bad[#bad + 1] = page .. ": " .. h .. " of " .. Layout.name(w) .. ": " .. tostring(err) end
        end
      end
    end
  end)
  assert(ran > 1000, "handlers run: " .. ran)
  assert(#bad == 0, #bad .. " handlers failed, e.g.\n  " .. table.concat(bad, "\n  ", 1, math.min(#bad, 20))) end},
{"in every scrolled list, whatever takes the mouse passes the wheel on", function()
  local bad = {}
  visit(function(page)
    for _, line in ipairs(Layout.deafToWheel(made)) do bad[#bad + 1] = page .. ": " .. line end
  end)
  assert(#bad == 0, #bad .. " frames stop the wheel, e.g.\n  " .. table.concat(bad, "\n  ", 1, math.min(#bad, 25))) end},
{"a click on a consumable or an enchant opens its recipe under it and a second click closes it again", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  for _, page in ipairs({ "consumables", "enchanting" }) do
    O:Select(page)
    local function onShow(w) while type(w) == "table" do if not w.shown then return false end; w = rawget(w, "parent") end return true end
    local row
    for _, w in ipairs(made) do
      if w.kind == "Button" and w.width == 624 and w.height == 28 and onShow(w) and w.scripts.OnClick then row = w break end
    end
    assert(row, page)
    local function mats()
      local n = 0
      for _, w in ipairs(made) do if w.parent == row and w.kind == "Button" and w.shown then n = n + 1 end end
      return n
    end
    assert(mats() == 0, page)
    row.scripts.OnClick(row); assert(row.height > 28 and mats() > 0, page)
    assert(#Layout.blocked(made) == 0, page)
    row.scripts.OnClick(row); assert(row.height == 28 and mats() == 0, page)
  end end},
{"the Trinkets page: a tab for each spec, on every row how many of the top 100 wear it, a click opens where it comes from", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("trinkets")
  local function onShow(w) while type(w) == "table" do if not w.shown then return false end; w = rawget(w, "parent") end return true end
  local function rows()
    local list = {}
    for _, w in ipairs(made) do
      if w.kind == "Button" and w.width == 624 and rawget(w, "right") and rawget(w, "y") and onShow(w) then list[#list + 1] = w end
    end
    table.sort(list, function(a, b) return a.y < b.y end)
    return list
  end
  local function said(fs) return fs.calls.SetText and fs.calls.SetText[1] end
  local function count(spec)
    local n = 0
    for _, section in ipairs(ns.Trinkets.List(spec)) do n = n + #section[2] end
    return n
  end
  local function tab(label)
    for _, w in ipairs(made) do
      if w.kind == "Button" and w.height == 26 and rawget(w, "text") and said(w.text) == label and onShow(w) then return w end
    end
  end
  -- the character's spec isn't known here: the page opens on Fury
  local list = rows()
  assert(#list == count("fury") and list[1].itemID == 22321, #list)
  assert(said(list[1].name) == "Heart of Wyrmthalak" and said(list[1].right) == "86% wear it" and said(list[1].note):find("fire damage"))
  for _, r in ipairs(list) do assert(r.height == 28 and r.more and said(r.right):find("%% wear it$"), r.itemID) end
  list[1].scripts.OnClick(list[1])
  assert(list[1].height > 28 and list[1].source.shown and said(list[1].source):find("Blackrock Spire"))
  assert(#Layout.blocked(made) == 0)
  list[1].scripts.OnClick(list[1]); assert(list[1].height == 28 and not list[1].source.shown)
  local arms, prot = tab(ns.L.PRESET_arms), tab(ns.L.PRESET_prot)
  assert(arms and prot and tab(ns.L.PRESET_fury))
  arms.scripts.OnClick(arms); list = rows()
  assert(#list == count("arms") and list[2].itemID == 11815 and said(list[2].right) == "53% wear it")
  prot.scripts.OnClick(prot); list = rows()
  assert(#list == count("prot") and list[1].itemID == 272437 and said(list[1].right) == "89% wear it")
  assert(#Layout.blocked(made) == 0)
  -- the other lists still count what is in the bags
  O:Select("consumables")
  for _, r in ipairs(rows()) do assert(said(r.right):find("in bags"), said(r.right)) end
  -- a respec moves the page to the new spec's list the next time it opens; a tab picked by
  -- hand stays for as long as the character's spec does
  local real, now = ns.Detect.Spec, "arms"
  ns.Detect.Spec = function() return now end
  O:Select("trinkets"); list = rows()
  assert(#list == count("arms") and list[2].itemID == 11815, #list)
  prot.scripts.OnClick(prot); O:Select("consumables"); O:Select("trinkets"); list = rows()
  assert(#list == count("prot") and list[1].itemID == 272437, "the tab picked by hand is kept")
  now = "fury"; O:Select("consumables"); O:Select("trinkets"); list = rows()
  assert(#list == count("fury") and list[1].itemID == 22321, "a respec picks the new spec")
  now = nil; O:Select("consumables"); O:Select("trinkets")
  assert(#rows() == count("fury"), "an unknown spec changes nothing")
  ns.Detect.Spec = real end},
}

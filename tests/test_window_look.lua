-- How the settings window looks: the things a screenshot showed wrong, each held by a test.
-- (tests/test_options.lua says what the controls do, tests/test_hits.lua that the mouse reaches them.)
local Layout = dofile("tests/layout.lua")
local made = {}
Stub.regions = {}
CreateFrame = function(kind, _, parent) local w = Layout.widget(kind, parent); made[#made + 1] = w; return w end
InCombatLockdown = function() return false end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
UIParent.GetCenter = function() return 960, 540 end
UIParent.GetEffectiveScale = function() return 1 end
GetCursorPosition = function() return 900, 500 end
IsMouseButtonDown = function() return false end
StaticPopupDialogs = {}
StaticPopup_Show = function() end
ACCEPT, CANCEL = "Accept", "Cancel"
CreateColor = function(r, g, b, a) return { r, g, b, a } end

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "FxList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Trinkets.lua", "ReadyData.lua", "Ready.lua", "Options.lua"}) do Stub.load(f, ns) end
ns.Say = function() end
local combat = false
ns.Detect = setmetatable({ IsKnown = function() return true end, InCombat = function() return combat end },
  { __index = function() return function() end end })
local O, DB, L = ns.Options, ns.DB, ns.L

local function fresh() RagebornDB = nil; DB:Init("Bob-Realm"); O:Open() end
local function said(w) local t = rawget(w, "text"); return t and t.calls.SetText and t.calls.SetText[1] end
local function button(label)
  for _, w in ipairs(made) do if w.kind == "Button" and w.scripts.OnClick and said(w) == label and Layout.shown(w) then return w end end
end
local function window()
  for _, w in ipairs(made) do if rawget(w, "width") == 860 and rawget(w, "height") == 560 then return w end end
end
-- the text every font string shows now
local function texts()
  local seen = {}
  for _, r in ipairs(Stub.regions) do if Layout.shown(r) and r.calls.SetText then seen[tostring(r.calls.SetText[1])] = true end end
  return seen
end

local function click(label)
  local b = assert(button(label), label)
  b.scripts.OnClick(b)
end
local function count()
  local n = 0
  for _, w in ipairs(made) do
    if (w.kind == "Button" or w.kind == "Slider") and Layout.shown(w) then
      local x, _, _, top = Layout.rect(w)
      if x and x >= window():GetLeft() + 200 and top <= window():GetTop() - 41 then n = n + 1 end
    end
  end
  return n
end
local function stage()
  for _, w in ipairs(made) do
    if rawget(w, "scene") and Layout.shown(w) then
      local function at(f, x, y, width, height)
        local l, b, r, t = Layout.rect(f)
        assert(l == window():GetLeft() + x and t == window():GetTop() - y and r-l == width and t-b == height)
      end
      at(w.parent, 536,54,304,300); at(w, 538,76,300,276)
      return w
    end
  end
end

return {
{"General opens with an example, a quiet empty profile and at most ten controls", function()
  fresh()
  assert(stage() and texts()["No alerts enabled."] and texts()[ns.Alerts:Name("overpower") .. " (example)"])
  assert(button("Use Standard alerts") and button("Enable Rageborn") and button("Play Rageborn sounds"))
  assert(count() <= 10 and button("Edit alert") and texts()["Size of all alerts"])
  for _, name in ipairs({"Test all at once", "Dummy run", "Move alerts"}) do assert(not button(name).on) end
  DB:ApplyPreset("standard")
  assert(texts()["17 of 31 alerts enabled."] and count() <= 9 and not button("Use Standard alerts"))
  for _, name in ipairs({"Test all at once", "Dummy run", "Move alerts"}) do assert(button(name).on) end
  assert(not button(L.OPT_ICON_ALL) and not button(L.OPT_GLOW_MACRO) and not texts()[L.OPT_FONT_HEAD])
  local tab = button("More settings"); local y = tab:GetTop()
  click("More settings")
  assert(not stage() and tab:GetTop() == y and count() == 11, count())
  assert(button(L.OPT_ICON_ALL) and button(L.OPT_TIMER_ALL) and button(L.OPT_GLOW_MACRO) and button(L.OPT_MINIMAP))
  assert(button("Play") and texts()["Channel: Master"] and texts()[L.OPT_FONT_HEAD] and texts()[L.OPT_FONT_TEXT])
  local drops, up = 0, 0
  for _, w in ipairs(made) do
    if rawget(w, "w") and Layout.shown(w) then drops = drops + 1; if rawget(w, "up") then up = up + 1 end end
  end
  assert(drops == 4 and up == 2) end},
{"the rail folds without changing pages and wrapped names leave Off its own place", function()
  fresh(); O:Select("general")
  local list, fold, row, ready, profiles
  for _, w in ipairs(made) do
    if w.kind == "ScrollFrame" and w.parent == window() then list = w end
    if rawget(w,"page") == "library" then fold = w end
    if rawget(w,"page") == "ready" then ready = w end
    if rawget(w,"page") == "profiles" then profiles = w end
    if rawget(w,"key") == "overpower" then row = w end
  end
  assert(list.height == 343 and row.off.shown and row.off.calls.SetText[1] == "Off")
  assert(row.name.calls.SetWidth[1] == 98 and row.off.calls.SetPoint[4] >= 31 + 98)
  row.name.GetStringHeight = function() return 32 end
  fold.scripts.OnClick(); assert(row.height == 40 and list.height == 223 and stage())
  assert(ready:GetTop() == window():GetTop()-501 and profiles:GetTop() == window():GetTop()-525)
  row.name.GetStringHeight = nil
  row.scripts.OnClick(); click("Enable this alert")
  assert(not row.off.shown and row.name.calls.SetWidth[1] == 123 and row.height == 24)
  O:Select("macros"); fold.scripts.OnClick()
  assert(fold.strip.shown and fold.name.calls.SetText[1] == "Library / Macros" and button(L.MACRO_ALL))
  assert(list.height == 343 and ready:GetTop() == window():GetTop()-501)
  O:Select("gallery"); assert(list.height == 223)
  fold.scripts.OnClick(); O:Select("alert","overpower"); click("Change design"); assert(list.height == 343) end},
{"Basics has at most twelve controls and every tab keeps the same preview", function()
  fresh(); DB:ApplyPreset("standard"); O:Select("alert","overpower")
  local scene = assert(stage())
  assert(button("Change design") and count() <= 12, count())
  click("Appearance"); assert(stage() == scene and button("Show on screen") and not button("Play"))
  click("Button glow"); assert(stage() == scene and not button("Show on screen") and button("Tint"))
  for _, fx in ipairs(ns.FxList) do
    assert(36 * (fx.size / 2 + math.max(math.abs(fx.x), math.abs(fx.y))) <= 40.001, fx.key)
  end
  for _, key in ipairs({"lowHealth","enrage","goreDrinker"}) do
    O:Select("alert",key); assert(not button("Button glow") and button("Basics") and stage() == scene)
  end end},
{"Gallery explains preview only and the picker explains applying a design", function()
  fresh(); O:Select("gallery","overpower")
  assert(texts()["LIBRARY / PREVIEW ONLY"] and texts()["To use a design, open an alert and choose Change design."])
  assert(not button("Back") and not texts()["Choose a design to apply it."])
  O:Select("gallery","overpower",true)
  assert(button("Back") and texts()["Choose a design to apply it."] and not texts()["LIBRARY / PREVIEW ONLY"]) end},
{"the layout model: a region tied to one frame by two corners has a place", function()
  local W = Layout.widget
  local box = W("Frame", UIParent); box:SetSize(200, 100); box:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  local fill = W("Texture", box)
  fill:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -10); fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -10, 10)
  local l, b, r, t = Layout.rect(fill)        -- used to be nil: the second look at `box` was taken for a loop
  assert(l == 870 and r == 1050 and b == 500 and t == 580, tostring(l)) end},

{"a shaded fill is white under its gradient: the client multiplies the two, which made buttons black", function()
  fresh(); O:Select("general"); O:Select("alert", "overpower"); O:Select("profiles")
  local shaded = 0
  for _, r in ipairs(Stub.regions) do
    if r.calls.SetGradient then
      shaded = shaded + 1
      local c = r.calls.SetColorTexture
      -- a fade (the scrolled lists' top and foot) has no colour of its own to lose; a fill must be white
      local fade = r.calls.SetGradient[2][4] == 0 or r.calls.SetGradient[3][4] == 0
      assert(fade or (c and c[1] == 1 and c[2] == 1 and c[3] == 1), "a gradient over a coloured texture")
    end
  end
  assert(shaded > 20, shaded) end},

{"the window is never larger than the screen, and keeps its place at the smaller size", function()
  fresh()
  local win = window(); assert(win)
  local window = DB:Profile().window
  window.scale = 1.3; O:Open(); assert(win.scale == 1.3)             -- nothing known about the screen: as asked
  UIParent.GetWidth, UIParent.GetHeight = function() return 1366 end, function() return 768 end
  O:Open(); assert(win.scale == 1.3)                                 -- fits
  UIParent.GetWidth, UIParent.GetHeight = function() return 800 end, function() return 500 end
  O:Open(); assert(math.abs(win.scale - 500 / 560) < 1e-9, win.scale)   -- the footer can be reached
  assert(window.scale == 1.3)                                        -- the setting is kept for a larger screen
  window.x, window.y = 100, -50; O:Open()
  local p = win.points[1]; assert(math.abs(p[4] - 100 / (500 / 560)) < 1e-9 and math.abs(p[5] + 50 / (500 / 560)) < 1e-9)
  -- the screen grows while the window is open and still small: a drag saves the place at the
  -- size the window has, not at the one it would get on its next opening
  UIParent.GetWidth, UIParent.GetHeight = function() return 1366 end, function() return 768 end
  win.scripts.OnEvent(win, "DISPLAY_SIZE_CHANGED"); assert(win.scale == 1.3)      -- told of it: fitted again at once
  UIParent.GetWidth, UIParent.GetHeight = function() return 800 end, function() return 500 end
  win.scripts.OnEvent(win, "UI_SCALE_CHANGED"); assert(math.abs(win.scale - 500 / 560) < 1e-9)
  UIParent.GetWidth, UIParent.GetHeight = function() return 1366 end, function() return 768 end      -- and not told
  local bar
  for _, w in ipairs(made) do if not bar and w.scripts.OnDragStop then bar = w end end
  local keep = win.GetCenter
  win.GetCenter = function() return 625, 300 end
  bar.scripts.OnDragStop()
  win.GetCenter = keep
  assert(window.x == math.floor(625 * (500 / 560) - 960 + 0.5), window.x)
  UIParent.GetWidth, UIParent.GetHeight = nil, nil
  window.scale, window.x, window.y = nil, nil, nil; O:Open() end},

{"a tick box is a box with a tick mark, and its label stays on one line", function()
  fresh(); O:Select("general")
  local n = 0
  for _, w in ipairs(made) do
    if rawget(w, "tick") and rawget(w, "text") then
      n = n + 1
      assert(w.text.calls.SetWordWrap and w.text.calls.SetWordWrap[1] == false, said(w))
    end
  end
  assert(n >= 5, n)
  local marks = 0
  for _, r in ipairs(Stub.regions) do
    local file = r.calls.SetTexture and r.calls.SetTexture[1]
    if type(file) == "string" and file:find("Rageborn\\Media\\Textures\\tick", 1, true) then marks = marks + 1 end
  end
  assert(marks >= n, marks)
  for _, name in ipairs({ "tick", "chevron", "cross" }) do       -- the marks the window draws are in the addon
    local f = assert(io.open("Rageborn/Media/Textures/" .. name .. ".tga", "rb")); f:close()
  end end},

{"a slider's track is filled up to its thumb", function()
  fresh(); O:Select("alert", "overpower")
  click("Appearance")
  local o = DB:Profile().alerts.overpower
  local function fills()     -- widths of the filled parts shown now
    local out = {}
    for _, w in ipairs(made) do
      local done = w.kind == "Slider" and rawget(w, "done")
      if done and Layout.shown(w) and done.shown then out[#out + 1] = done.calls.SetWidth[1] end
    end
    table.sort(out); return out
  end
  o.opacity = 1; O:Refresh(); local full = fills()
  o.opacity = 0.6; O:Refresh(); local part = fills()
  local sumFull, sumPart = 0, 0
  for _, v in ipairs(full) do sumFull = sumFull + v end
  for _, v in ipairs(part) do sumPart = sumPart + v end
  assert(#full > 0 and sumPart < sumFull, ("%s %s"):format(sumFull, sumPart)) end},

{"a dropdown ticks the row in use, and a long list opens with that row in view", function()
  fresh(); O:Select("general")
  click("More settings")
  local list = ns.Sounds.CritList(); assert(#list > 8, #list)
  local late = list[#list]
  DB:Profile().critSound = late.key; O:Refresh()
  local drop
  for _, d in ipairs(made) do
    if d.kind == "Button" and rawget(d, "w") and rawget(d, "Open") and Layout.shown(d) then
      d.scripts.OnClick(d)
      local ticked, onLate = 0, false
      for _, r in ipairs(made) do
        if rawget(r, "item") and Layout.shown(r) and rawget(r, "chosen") and r.chosen.shown then
          ticked = ticked + 1
          if r.item.key == late.key then onLate = true end
        end
      end
      if onLate then drop = d; assert(ticked == 1, ticked) end     -- the last of a long list: in view, and the only tick
      d.scripts.OnClick(d)        -- closed again
    end
  end
  assert(drop, "the row in use was not in view in any list")
  DB:Profile().critSound = "none"; O:Refresh() end},

{"profiles: a change says what it did, not just 'Done'", function()
  fresh(); O:Select("profiles")
  local name
  for _, w in ipairs(made) do
    if w.kind == "EditBox" and w.calls.SetMaxLetters and w.calls.SetMaxLetters[1] == 40 and not w.calls.SetMultiLine then name = w end
  end
  name.GetText = function() return "Raid" end
  button(L.OPT_PROFILE_NEW).scripts.OnClick()
  assert(RagebornDB.profiles.Raid)
  assert(texts()[L.OPT_INFO .. " " .. L.OPT_PROFILE_CREATED:format("Raid")], "no message names the new profile")
  name.GetText = function() return "Raid 2" end
  button(L.OPT_PROFILE_RENAME).scripts.OnClick()
  assert(RagebornDB.profiles["Raid 2"] and texts()[L.OPT_INFO .. " " .. L.OPT_PROFILE_RENAMED:format("Raid", "Raid 2")])
  name.GetText = nil end},

{"a message covers no control: General, an alert's page and Profiles each have room for it", function()
  fresh()
  -- the controls on show that the message box lies on
  local function covered()
    local box
    for _, w in ipairs(made) do if rawget(w, "message") and Layout.shown(w) then box = w end end
    assert(box, "no message on show")
    local l, b, r, t = Layout.rect(box)
    local hit, looked = {}, 0
    for _, w in ipairs(made) do
      if (w.kind == "Button" or w.kind == "Slider" or w.kind == "EditBox") and Layout.shown(w) then
        local l2, b2, r2, t2 = Layout.visibleRect(w)
        if l2 then
          looked = looked + 1
          if l2 < r and r2 > l and b2 < t and t2 > b then hit[#hit + 1] = tostring(said(w) or w.kind) end
        end
      end
    end
    return hit, looked
  end
  DB:ApplyPreset("standard")
  combat = true
  for _, where in ipairs({ { "general" }, { "alert", "overpower" }, { "alert", "overpower", "Appearance" },
      { "alert", "overpower", "Button glow" }, { "alert", "lowHealth" }, { "alert", "battleShout" } }) do
    O:Select(where[1], where[2])
    if where[3] then click(where[3]) end
    click(where[2] and "Move this alert" or "Move alerts")
    assert(texts()[L.OPT_ERROR .. " " .. L.ERR_IN_COMBAT])
    local hit, looked = covered()
    assert(looked > 10 and #hit == 0, (where[2] or where[1]) .. ": " .. tostring(hit[1]))
  end
  O:Select("general")
  for _, w in ipairs(made) do assert(not (rawget(w, "message") and Layout.shown(w)), "a message outlived its page") end
  DB:Profile().critSound = "bell"; click("More settings"); assert(#covered() == 0)
  O:Select("profiles")
  button(L.OPT_PROFILE_NEW).scripts.OnClick()
  local hit, looked = covered()
  assert(looked > 10 and #hit == 0, "profiles: " .. tostring(hit[1]))
  combat = false end},

{"a list row whose effect needs two lines grows by the second line, and nothing in it is cut", function()
  fresh(); O:Select("enchanting")
  local row
  for _, w in ipairs(made) do
    if not row and rawget(w, "note") and rawget(w, "name") and Layout.shown(w) then row = w end
  end
  assert(row and row.height == 28, row and row.height)
  assert(row.note.calls.SetWordWrap[1] == true and row.note.calls.SetMaxLines[1] == 2)
  row.note.GetStringHeight = function() return 32 end       -- as the client answers for two lines of 13
  O:Refresh(); assert(row.height == 44, row.height)
  row.note.GetStringHeight = nil; O:Refresh(); assert(row.height == 28) end},

{"Reset current profile is only on Profiles", function()
  fresh(); O:Select("general")
  assert(not button(L.OPT_PROFILE_RESET)); click("More settings"); assert(not button(L.OPT_PROFILE_RESET))
  O:Select("profiles")
  assert(L.OPT_PROFILE_RESET ~= L.OPT_RESET_ALL and button(L.OPT_PROFILE_RESET)) end},

{"the design picker: all six shapes fit the page without scrolling, and the design in use is marked", function()
  fresh(); O:Select("gallery", "racial", true)
  local tab = button(L.OPT_CAT_shape); assert(tab, "no Shapes tab"); tab.scripts.OnClick(tab)
  local tiles, low, sf, ticked = 0, nil, nil, {}
  for _, w in ipairs(made) do
    local st = rawget(w, "style")
    if st and w.shown and st.family == "shape" and rawget(w, "chosen") then
      tiles = tiles + 1
      if w.chosen.shown then ticked[#ticked + 1] = st.key end
      assert(w.width == 190 and w.height == 192, w.height)
      local _, b = Layout.rect(w); low = math.min(low or b, b)
      local up = w.parent
      while up and up.kind ~= "ScrollFrame" do up = rawget(up, "parent") end
      sf = up
    end
  end
  assert(tiles >= 6 and sf, tiles)
  local used = DB:Profile().alerts.racial.style
  assert(#ticked == (ns.Styles.Get(used).family == "shape" and 1 or 0) and (ticked[1] or used) == used, #ticked)
  for _, w in ipairs(made) do       -- pick another: the tick follows
    local st = rawget(w, "style")
    if st and Layout.shown(w) and st.family == "shape" and st.key ~= used and not ticked.moved then
      w.scripts.OnClick(w); ticked.moved = st.key
    end
  end
  local now = {}
  for _, w in ipairs(made) do
    local st = rawget(w, "style")
    if st and rawget(w, "chosen") and w.chosen.shown then now[#now + 1] = st.key end     -- the page is the alert's again
  end
  assert(#now == 1 and now[1] == ticked.moved and DB:Profile().alerts.racial.style == ticked.moved, #now)
  local _, foot = Layout.rect(sf); assert(low >= foot - 0.01, ("%s under %s"):format(low, foot))
  CreateColor = nil end},
}

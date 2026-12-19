-- Move mode, laid out (tests/layout.lua): the handles, the bar that stands in for the settings
-- window, and whether the mouse can reach them.
local Layout = dofile("tests/layout.lua")
local made = {}
Stub.regions = nil
local newFrame = function(kind, name, parent) local w = Layout.widget(kind, parent); w.name = name; made[#made + 1] = w; return w end
CreateFrame = newFrame
local combat = false
InCombatLockdown = function() return combat end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
local SW, SH = 1920, 1080       -- the screen, in the game's units
UIParent.GetCenter = function() return SW / 2, SH / 2 end
UIParent.GetEffectiveScale = function() return 1 end
UIParent.GetWidth = function() return SW end
UIParent.GetHeight = function() return SH end
GetCursorPosition = function() return 900, 500 end
local leftDown = false
IsMouseButtonDown = function(button) return button == "LeftButton" and leftDown end
StaticPopupDialogs = {}
StaticPopup_Show = function() end
ACCEPT, CANCEL = "Accept", "Cancel"
-- the colour wheel, stood in for: Pick is the player turning it, Cancel its Cancel or a click elsewhere
local wheel = { shown = false }
function wheel:SetupColorPickerAndShow(info)
  self.info, self.shown = info, true
  self.r, self.g, self.b = info.r, info.g, info.b
end
function wheel:GetExtraInfo() return self.info and self.info.extraInfo end
function wheel:GetColorRGB() return self.r, self.g, self.b end
function wheel:IsShown() return self.shown end
function wheel:Hide() self.shown = false end
function wheel:Pick(r, g, b)
  assert(self.shown)
  self.r, self.g, self.b = r, g, b
  self.info.swatchFunc()
end
function wheel:Cancel()
  if not self.shown then return end
  self.info.cancelFunc()
  self:Hide()
end
UISpecialFrames = {}
local shiftDown, typingIn = false, nil
IsShiftKeyDown = function() return shiftDown end
GetCurrentKeyBoardFocus = function() return typingIn end
C_Timer = nil

local FILES = {"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "Styles.lua",
               "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Options.lua"}
local knows, said = {}, nil      -- knows: spell IDs the character lacks
local function load()
  local ns = Stub.load("Util.lua", {})
  for _, f in ipairs(FILES) do Stub.load(f, ns) end
  ns.Say = function(text) said = text end
  ns.Detect = setmetatable({ IsKnown = function(id) return not knows[id] end, InCombat = function() return combat end },
    { __index = function() return function() end end })
  return ns
end
local ns = load()
local M, DB, E, O, L = ns.Mover, ns.DB, ns.Engine, ns.Options, ns.L
local ownWheel = O.UI.Wheel       -- Rageborn's own, for the one test that runs move mode on it
O.UI.Wheel = wheel
ns.Alerts:Start()       -- the alerts hear the engine, as in the game: test mode puts them up
local notices = 0
E:Subscribe(function() notices = notices + 1 end)

local function handles()
  local t = {}
  for _, w in ipairs(made) do if type(rawget(w, "key")) == "string" and type(rawget(w, "dy")) == "number" then t[w.key .. (w.gems == true and "#gems" or "")] = w end end
  return t
end
local function bar()
  for _, w in ipairs(made) do if w.name == "RagebornMoveBar" then return w end end
end
local function escape() bar():Hide() end      -- as the game's Escape hides it
local function press(h, button)
  wheel:Cancel()       -- a click anywhere else reaches the wheel before the label
  h.scripts.OnMouseDown(h, button or "LeftButton")
end
local function fight()
  combat = true
  for _, w in ipairs(made) do
    if w.calls.RegisterEvent and w.calls.RegisterEvent[1] == "PLAYER_REGEN_DISABLED" then
      w.scripts.OnEvent(w, "PLAYER_REGEN_DISABLED")
    end
  end
end
-- the button with this label that is on show (under the bar, or anywhere)
local function button(label, under)
  for _, w in ipairs(made) do
    if w.kind == "Button" and rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1] == label
       and (not under or w.parent == under) then
      local up, seen = w, true
      while up and up ~= UIParent do seen = seen and up.shown; up = rawget(up, "parent") end
      if seen then return w end
    end
  end
end
local function click(label)
  local b = assert(button(label, bar()), label)
  leftDown = true
  b.IsMouseOver = function() return true end
  press(b)
  leftDown = false
  b.scripts.OnMouseUp(b, "LeftButton", true)
  b.scripts.OnClick(b)
  b.IsMouseOver = nil
end
-- what the bar's strip says about the picked alert
local function where()
  for _, w in ipairs(made) do
    if w.parent == bar() and w.kind == "Frame" then
      for _, fs in ipairs(w.texts or {}) do if fs.calls.SetJustifyH and fs.calls.SetJustifyH[1] == "RIGHT" then return fs.calls.SetText[1] end end
    end
  end
end
-- a drag: the mouse takes the handle to where it sits when its alert is at x, y from the screen
-- centre (a handle that makes room for another sits h.dy lower), and lets go there. For a gems
-- handle x, y is where the handle itself goes.
local function hold(h, x, y)
  h.scripts.OnDragStart(h)
  local ax, ay = 0, 0
  if not h.gems then ax, ay = h.ax, h.ay end      -- on its piece, beside or above the alert's own place
  h:ClearAllPoints(); h:SetPoint("CENTER", UIParent, "CENTER", x + ax, y + ay - h.dy)
  h.scripts.OnUpdate(h)
end
local function drag(h, x, y) hold(h, x, y); h.scripts.OnDragStop(h) end
local function centre(h) local x, y = h:GetCenter(); return x - SW / 2, y - SH / 2 end
-- the two lines a drag lands on: where each is (from the screen centre), or nil while it is hidden
local function guides()
  for _, w in ipairs(made) do
    if w.all == UIParent and rawget(w, "level") == 10 then
      local v, h = w.textures[1], w.textures[2]
      return v.shown and v.calls.SetPoint[4] or nil, h.shown and h.calls.SetPoint[5] or nil
    end
  end
end
-- the frame that listens for keys while the bar is up
local function ears(of)
  for _, w in ipairs(made) do if w.parent == (of or bar()) and w.scripts.OnKeyDown then return w end end
end
-- a key goes down: true when it went on to the game
local function key(k) local e = ears(); e.scripts.OnKeyDown(e, k); return e.passes end
-- the panel with the picked alert's look, and what is on it
local function panel()
  for _, w in ipairs(made) do if w.name == "RagebornMovePanel" then return w end end
end
local function slider(caption)
  for _, w in ipairs(made) do
    if w.parent == panel() and rawget(w, "slider") and w.texts[1].calls.SetText[1] == caption then return w end
  end
end
local function slide(caption, v) local f = assert(slider(caption), caption); f.slider.scripts.OnValueChanged(f.slider, v) end
local function able(caption) return slider(caption).slider.calls.SetEnabled[1] end
local function tick(label)
  for _, w in ipairs(made) do
    if w.parent == panel() and rawget(w, "tick") and w.text.calls.SetText[1] == label then return w end
  end
end
local function ticked(label) return assert(tick(label), label).tick.shown == true end
local function toggle(label) local t = assert(tick(label), label); t.scripts.OnClick(t) end
local function swatch()
  for _, w in ipairs(made) do
    if w.parent == panel() and w.kind == "Button" and not rawget(w, "tick") and not rawget(w, "text") then return w end
  end
end
local function openWheel()
  local s = assert(swatch()); s.scripts.OnClick(s)
  assert(wheel:IsShown() and wheel:GetExtraInfo())
  return wheel.info
end
local function title()
  for _, w in ipairs(made) do
    if w.parent == panel() and w.scripts.OnDragStop then return w.texts[1].calls.SetText[1], w end
  end
end
local function cross() local _, strip = title(); for _, w in ipairs(made) do if w.parent == strip and w.kind == "Button" then return w end end end
-- the alert whose page the settings window is on
local function page()
  for _, w in ipairs(made) do
    local t = rawget(w, "title")
    if type(t) == "table" and Layout.shown(w) and t.calls.SetText then return t.calls.SetText[1] end
  end
end
local function reset()
  M:Finish(); O:Close(); combat, shiftDown, typingIn, knows, said = false, false, nil, {}, nil
  wheel:Hide(); wheel.info = nil
  RagebornDB = nil; DB:Init("Bob-Realm"); DB:ApplyPreset("standard"); E:Reset(); E:Refresh()
end
-- a new profile starts each alert on its sigil: put these on their game piece, for what only it has (Grey, its colour)
local function onGameArt(...)
  for _, k in ipairs({...}) do DB:Alert(k).style = "gameArt"; ns.Alerts:Apply(k) end
end

-- font strings a frame made, so a test can read what the bar says
do
  local plain = Layout.widget
  Layout.widget = function(kind, parent)
    local w = plain(kind, parent)
    w.texts, w.textures = {}, {}
    -- whether the frame passes keys on to the game, as the client remembers and tells it
    function w.SetPropagateKeyboardInput(self, pass) self.calls.SetPropagateKeyboardInput = { pass }; self.passes = pass end
    function w.GetPropagateKeyboardInput(self) return self.passes end
    function w.CreateFontString(self) local fs = Stub.widget(); self.texts[#self.texts + 1] = fs; return fs end
    function w.CreateTexture(self) local t = Stub.widget(); self.textures[#self.textures + 1] = t; return t end
    return w
  end
end

return {
{"Done restores Appearance, All settings opens Basics", function()
  reset(); O:Open(); O:Select("alert","overpower")
  button("Appearance").scripts.OnClick(); button("Move this alert").scripts.OnClick()
  click(L.MOVE_DONE); assert(button("Show on screen"))
  button("Move this alert").scripts.OnClick(); M:Settings(); assert(button("Change design")) end},
{"move mode shows a handle for enabled, placeable alerts only, the bar, and test mode with them", function()
  reset(); DB:Alert("revenge").enabled = false; DB:Alert("lowHealth").style = "vignette"
  M:Toggle(true); local h = handles()
  assert(M:IsOn() and E:IsTesting() and bar().shown == true and said == L.MOVE_ON)
  assert(h.overpower.shown == true and h.revenge.shown == false and h.lowHealth.shown == false)
  M:Toggle(false); assert(not M:IsOn() and not E:IsTesting() and h.overpower.shown == false and bar().shown == false and said == L.MOVE_OFF) end},
{"with Only spells I know, an alert whose spell the character lacks gets no handle", function()
  reset(); DB:Profile().knownOnly = true; knows[871] = true; M:Toggle(true); local h = handles()
  assert(h.shieldWall.shown == false and h.lastStand.shown == true)
  knows[871] = nil; M:Toggle(false) end},
{"an alert for a spell not learned can be moved like the others, as test mode shows it", function()
  reset(); knows[871] = true; M:Toggle(true); local h = handles()
  assert(DB:Alert("shieldWall").enabled and h.shieldWall.shown == true and E:Evaluate("shieldWall", 1) == true)
  knows[871] = nil; M:Toggle(false) end},
{"Only spells I know changed while moving: Refresh takes the handle away and brings it back; off, it does nothing", function()
  reset(); knows[871] = true; M:Toggle(true); local h = handles()
  DB:Profile().knownOnly = true; assert(h.shieldWall.shown == true)        -- nothing has told the mover yet
  M:Refresh(); assert(h.shieldWall.shown == false and h.lastStand.shown == true)
  DB:Profile().knownOnly = false; M:Refresh(); assert(h.shieldWall.shown == true)
  M:Toggle(false); M:Refresh(); assert(h.shieldWall.shown == false and not M:IsOn())
  knows[871] = nil end},
{"move mode leaves test mode on when the player had it on", function()
  reset(); E:Test(true); M:Toggle(true); M:Toggle(false); assert(E:IsTesting()); E:Test(false) end},

{"the settings window steps aside for move mode and comes back when it is done: nothing covers a handle or the bar", function()
  reset(); O:Open(); O:Select("general"); assert(O:IsOpen())
  local move = assert(button(L.OPT_MOVE)); move.scripts.OnClick(move)
  assert(M:IsOn() and not O:IsOpen())
  local lines, looked = Layout.blocked(made)
  local n = 0; for _, h in pairs(handles()) do if h.shown then n = n + 1 end end
  assert(n > 5 and looked >= n + 4, looked .. " looked at, " .. n .. " handles")       -- every handle and the bar's four buttons
  assert(#lines == 0, table.concat(lines, "\n"))
  click(L.MOVE_DONE); assert(not M:IsOn() and O:IsOpen() and button(L.OPT_MOVE)) end},
{"with the window over them (what the player reported) the handles could not be reached", function()
  reset(); M:Toggle(true)
  local win; for _, w in ipairs(made) do if w.name == "RagebornOptions" then win = w end end
  win.shown = true                                            -- shown behind move mode's back, as it used to stay
  local levels = {}
  for _, h in pairs(handles()) do levels[h] = h.level; h.level = nil end      -- and no level of their own, as they used to be
  local lines = Layout.blocked(made); win.shown = false
  for h, level in pairs(levels) do h.level = level end
  local covered = 0; for _, line in ipairs(lines) do if line:find(ns.Alerts:Name("overpower"), 1, true) then covered = covered + 1 end end
  assert(covered > 0, "the layout model no longer sees the window cover a handle") end},
{"move mode begun with the window closed leaves it closed; opening the window ends move mode", function()
  reset(); M:Toggle(true); M:Finish(); assert(not O:IsOpen())
  M:Toggle(true); O:Open(); assert(not M:IsOn() and O:IsOpen() and bar().shown == false)
  M:Toggle(true); assert(not O:IsOpen()); O:Toggle(); assert(not M:IsOn() and O:IsOpen()) end},       -- the minimap button, /rb
{"Escape (the game hides the bar) ends move mode; the window comes back a moment later, once the game is done closing windows", function()
  reset(); O:Open(); M:Toggle(true)
  local named = false; for _, n in ipairs(UISpecialFrames) do named = named or n == "RagebornMoveBar" end
  assert(named)
  local later = {}; C_Timer = { After = function(_, fn) later[#later + 1] = fn end }
  bar():Hide(); assert(not M:IsOn() and not E:IsTesting() and not O:IsOpen() and #later == 1)
  later[1](); assert(O:IsOpen())
  M:Toggle(true); bar():Hide(); M:Toggle(true); later[2](); assert(M:IsOn() and not O:IsOpen())    -- move mode again meanwhile: the window stays away
  C_Timer = nil; M:Finish(); O:Open(); M:Toggle(true); bar():Hide(); assert(O:IsOpen()) end},         -- a client without the timer: at once
{"entering combat ends move mode, says why, and the window stays away", function()
  reset(); O:Open(); M:Toggle(true)
  local h, e = handles(), ears()
  press(h.execute); key("LEFT"); assert(e.passes == false)         -- an arrow is down as the fight begins
  local calls = e.calls.SetPropagateKeyboardInput
  fight()
  assert(not M:IsOn() and not O:IsOpen() and bar().shown == false and said == L.MOVE_OFF_COMBAT)
  assert(e.calls.SetPropagateKeyboardInput == calls)                                       -- nothing protected is touched in the fight
  combat = false
  combat = true; M:Toggle(true); assert(not M:IsOn()); combat = false end},                  -- and none begins in one
{"Escape just before a fight: the window does not open in the fight; nor twice, nor over a new round of move mode", function()
  reset(); O:Open(); M:Toggle(true)
  local later = {}; C_Timer = { After = function(_, fn) later[#later + 1] = fn end }
  bar():Hide(); combat = true; later[1](); assert(not O:IsOpen()); combat = false
  O:Open(); M:Toggle(true); bar():Hide(); O:Open(); O:Select("profiles"); later[2](); assert(O:IsOpen())
  C_Timer = nil end},
{"the whole interface hidden (Alt-Z) is not Escape: move mode is still there when it comes back, a handle in the hand let go", function()
  reset(); O:Open(); M:Toggle(true); local h, b = handles().execute, bar()
  hold(h, 300, 200)
  b.scripts.OnHide(b)                                     -- out of sight with its parent, but still shown itself
  assert(M:IsOn() and b.shown == true and not h.dragging and DB:Alert("execute").x == 300 and not O:IsOpen()) end},
{"Move on the page of an alert that is switched off says so, and the window stays", function()
  reset(); DB:Alert("revenge").enabled = false; O:Open(); O:Select("alert", "revenge")
  assert(M:Toggle(true, "revenge") == L.MOVE_UNAVAILABLE and not M:IsOn())
  local move = assert(button(L.OPT_MOVE_ONE)); move.scripts.OnClick(move); assert(not M:IsOn() and O:IsOpen())
  assert(M:Toggle(true, "overpower") == nil and M:Picked() == "overpower") end},
{"one arc of the Side arcs design: its label is on the arc", function()
  reset(); local o = DB:Alert("execute"); o.style, o.side, o.spread, o.size = "arcs", "left", 1.5, 1
  ns.Alerts:Apply("execute"); M:Toggle(true); local h = handles().execute
  assert(h.ax == -105 and h.ay == 0, tostring(h.ax) .. " " .. tostring(DB:Alert("execute").style) .. " " .. tostring(h.shown))
  o.side = "both"; ns.Alerts:Apply("execute"); press(h); M:Nudge(0, 0); assert(h.ax == 0) end},
{"a fight that begins in the middle of a drag lets go of the handle where it is", function()
  reset(); M:Toggle(true); local h = handles().execute
  hold(h, 300, -200); M:Finish("combat")
  local o = DB:Alert("execute"); assert(o.x == 300 and o.y == -200 and h.calls.StopMovingOrSizing and h.scripts.OnUpdate == nil and not h.dragging) end},

{"handles of alerts at one place are stacked, and dropping saves the alert's own position", function()
  reset(); M:Toggle(true); local h = handles()
  assert(h.overpower.dy == 0 and h.execute.dy > 0)       -- both start at the screen centre
  local _, y = centre(h.execute); assert(y == -h.execute.dy)
  drag(h.execute, 200, -100)
  local o = DB:Alert("execute"); assert(o.x == 200 and o.y == -100, o.x .. " " .. o.y)
  assert(h.execute.dy == 0)                              -- alone at its new place
  local x2, y2 = centre(h.execute); assert(x2 == 200 and y2 == -100)
  M:ResetPosition("execute"); assert(o.x == 0 and o.y == 0) end},
{"a handle sits where its alert is drawn: the alerts above the head make room, and close up when one is dragged away", function()
  reset(); for _, k in ipairs({"interrupt", "victoryRush", "battleShout"}) do DB:Alert(k).style = "gameArt"; ns.Alerts:Apply(k) end
  M:Toggle(true); local h = handles()
  -- these three, on their game pieces, are drawn above the head, 110 over the alert's own place at the alert's size
  local function lift(k) local _, y = centre(h[k]); return y + h[k].dy - h[k].ay - DB:Alert(k).y end
  assert(h.interrupt.ay == math.floor(110 * DB:Alert("interrupt").size + 0.5) and h.interrupt.ax == 0)
  assert(lift("interrupt") == 0 and lift("victoryRush") == 96 and lift("battleShout") == 192)
  assert(h.interrupt.dy == 0 and h.victoryRush.dy == 0 and h.battleShout.dy == 0)          -- up there each has room for its handle
  drag(h.interrupt, -400, 50)
  assert(lift("interrupt") == 0 and lift("victoryRush") == 0 and lift("battleShout") == 96) end},
{"a handle is on its alert's piece: beside the character for a one-sided design, between the two of a pair", function()
  reset(); M:Toggle(true); local h = handles()
  local o, r = DB:Alert("overpower"), DB:Alert("revenge")
  assert(o.side == "left" and r.side == "right" and DB:Alert("execute").side == "both")
  local x, y = centre(h.overpower); assert(x == o.x - 150 * o.spread * o.size and y == o.y and h.overpower.dy == 0, x)
  local x2 = centre(h.revenge); assert(x2 == r.x + 150 * r.spread * r.size)
  local g = DB:Alert("goreDrinker"); assert(centre(h.goreDrinker) == g.x - 97 and 150 * g.spread * g.size == 97.5)    -- on a whole step
  for _ = 1, 3 do drag(h.goreDrinker, g.x, g.y) end; assert(g.x == 0 and g.y == 0)             -- grabbed and let go: it stays
  assert(centre(h.execute) == 0 and h.execute.ax == 0)
  drag(h.overpower, 300, 120); assert(o.x == 300 and o.y == 120, o.x .. " " .. o.y)     -- what is saved is the alert's own place
  local x3, y3 = centre(h.overpower); assert(x3 == 300 - 150 * o.spread * o.size and y3 == 120)
  o.side = "right"; ns.Alerts:Apply("overpower"); M:Nudge(0, 0); press(h.overpower); M:Nudge(0, 0)
  assert(centre(h.overpower) == 300 + 150 * o.spread * o.size)                             -- the piece changed sides: so did the handle
  DB:Alert("execute").style = "ring"; ns.Alerts:Apply("execute"); M:Nudge(0, 0); assert(h.execute.ax == 0 and h.execute.ay == 0) end},
{"a handle is as wide as its name where the client can measure it, and narrow ones stand side by side", function()
  reset(); M:Toggle(true); local h = handles()
  assert(h.demoPull.w == 150 and h.clapPull.dy > 0)                -- unmeasured: full width, and the neighbour makes room
  M:Finish()
  for _, w in pairs(h) do w.text.GetStringWidth = function() return 40 end end
  h.overpower.text.GetStringWidth = function() return 91.4 end
  M:Toggle(true)
  assert(h.demoPull.w == 70 and h.demoPull.width == 70 and h.overpower.w == 108)
  assert(h.demoPull.dy == 0 and h.clapPull.dy == 0)                -- 70 apart, 70 wide
  M:Finish()
  h.overpower.text.GetUnboundedStringWidth = function() return 191.4 end       -- the whole name's width, where the client tells it
  h.overpower.text.GetStringWidth = function() return 40 end
  M:Toggle(true); assert(h.overpower.w == 208)
  h.overpower.text.GetUnboundedStringWidth = nil
  for _, w in pairs(h) do w.text.GetStringWidth = nil end end},
{"on a screen of the game's 768 units the bar stands where the alerts above the head are: their handles step out from under it", function()
  reset(); SW, SH = 1366, 768; Layout.screen(SW, SH)
  local ok, err = pcall(function()
    M:Toggle(true); local h, b = handles(), bar()
    local _, by = centre(b); local foot = by - 50                      -- the bar: 100 tall, 12 under the top
    assert(by == 384 - 12 - 50 and h.battleShout.ay + 192 > foot - 11)  -- the piece itself is behind the bar
    local _, y = centre(h.battleShout); assert(y == foot - 11 - 2 and h.battleShout.dy > 0, y)
    local lines, looked = Layout.blocked(made); assert(#lines == 0 and looked > 10, table.concat(lines, "\n"))
    drag(h.battleShout, 0, 150); assert(DB:Alert("battleShout").y == 150)      -- and it moves its alert as any other
    local strip; for _, w in ipairs(made) do if w.parent == b and w.scripts.OnDragStop then strip = w end end
    strip.scripts.OnDragStart(strip); b:ClearAllPoints(); b:SetPoint("TOP", UIParent, "TOP", 0, -400); strip.scripts.OnDragStop(strip)
    lines = Layout.blocked(made); assert(#lines == 0, table.concat(lines, "\n"))         -- the bar dragged onto other handles: they step out
    b:ClearAllPoints(); b:SetPoint("TOP", UIParent, "TOP", 0, -12)
  end)
  M:Finish(); SW, SH = 1920, 1080; Layout.screen(SW, SH); assert(ok, err) end},
{"the bar is as tall as its help text needs in the player's font", function()
  reset(); M:Toggle(true); local b = bar(); assert(b.h == 100 and b.height == 100)
  M:Finish()
  local help; for _, fs in ipairs(b.texts) do if fs.calls.SetText and fs.calls.SetText[1] == L.MOVE_HELP then help = fs end end
  help.GetStringHeight = function() return 39.2 end
  M:Toggle(true); assert(b.h == 115 and b.height == 115); help.GetStringHeight = nil end},
{"no handle lies on another, however the alerts stand: each can be grabbed", function()
  reset(); M:Toggle(true); local h = handles()
  local function apart()
    local list = {}
    for name, w in pairs(h) do if w.shown then local x, y = centre(w); list[#list + 1] = { name, x, y, w.w } end end
    for i, a in ipairs(list) do
      for j = i + 1, #list do
        local b = list[j]
        assert(math.abs(a[2] - b[2]) >= (a[4] + b[4]) / 2 or math.abs(a[3] - b[3]) >= 24, a[1] .. " on " .. b[1])
      end
    end
    return #list
  end
  assert(apart() > 10)
  drag(h.execute, 60, 10); drag(h.overpower, -70, -15); drag(h["goreDrinker#gems"], 20, 30); apart()
  M:ResetAll(); apart() end},
{"Gore Drinker's gems have a handle of their own: dropping it saves their offset, the alert stays; reset puts both back", function()
  reset(); DB:Alert("goreDrinker").style = "gameArt"; ns.Alerts:Apply("goreDrinker")
  M:Toggle(true); local h = handles()["goreDrinker#gems"]; assert(h and h.shown == true and handles()["overpower#gems"] == nil)
  local o = DB:Alert("goreDrinker"); local gx, gy = ns.Alerts:GemsAt("goreDrinker")
  assert(o.gemY == -37 and gx == o.x and math.abs(gy - (o.y - 88 * o.size - 37)) < 0.001, gy)    -- under the feet at its small size
  local x, y = o.x, o.y
  drag(h, gx + 120, gy - 28 + 50)                      -- 120 right, 50 up (the handle hangs 28 under)
  assert(o.gemX == 120 and o.gemY == 13 and o.x == x and o.y == y, o.gemX .. " " .. o.gemY)
  local gx2, gy2 = ns.Alerts:GemsAt("goreDrinker"); assert(gx2 == gx + 120 and math.abs(gy2 - (gy + 50)) < 0.001)
  drag(h, gx + 5, gy - 28 + 50); assert(o.gemX == 0 and o.gemY == 13)       -- near the alert's middle: on it
  M:ResetPosition("goreDrinker"); assert(o.gemX == 0 and o.gemY == -37) end},

{"a drag near a centre line of the screen lands on it and shows the line; Shift places freely", function()
  reset(); M:Toggle(true); local h = handles().execute; local o = DB:Alert("execute")
  assert(guides() == nil and select(2, guides()) == nil)
  hold(h, 5, -300); assert(o.x == 0 and o.y == -300)
  local v, across = guides(); assert(v == 0 and across == nil)
  h.scripts.OnDragStop(h); assert(o.x == 0 and o.y == -300); local x = centre(h); assert(x == 0)
  v, across = guides(); assert(v == nil and across == nil)                             -- let go: the line goes
  hold(h, 250, 4); v, across = guides(); assert(o.x == 250 and o.y == 0 and v == nil and across == 0)
  h.scripts.OnDragStop(h)
  drag(h, 250, 7); assert(o.y == 7)                                                    -- past the reach of the line
  shiftDown = true; hold(h, 3, -4); assert(o.x == 3 and o.y == -4 and guides() == nil); h.scripts.OnDragStop(h) end},
{"a drag lands in line with another alert too, on the nearest line; the gems land under their alert's middle", function()
  reset(); M:Toggle(true); local h = handles()
  local d, c, o = DB:Alert("demoPull"), DB:Alert("clapPull"), DB:Alert("execute")
  assert(d.x == -35 and c.x == 35 and d.y == -150)
  hold(h.execute, 38, -146); assert(o.x == 35 and o.y == -150, o.x .. " " .. o.y)
  local v, across = guides(); assert(v == 35 and across == -150)
  h.execute.scripts.OnDragStop(h.execute)
  drag(h.execute, -4, -146); assert(o.x == 0)                    -- the middle of the screen is a line as any other
  d.x = 3; drag(h.execute, 2, 50); assert(o.x == 3 and o.y == 50)                      -- two lines in reach: the nearer one
  hold(h.execute, 250, 195); local _, across2 = guides(); assert(o.y == 192 and across2 == 192)   -- Battle Shout, where it is drawn above the head
  h.execute.scripts.OnDragStop(h.execute); drag(h.execute, 250, 50)
  drag(h.interrupt, -300, 40)                                    -- Interrupt leaves: the two above it close up, and so do their lines
  hold(h.execute, 250, 195); assert(o.y == 195, o.y); h.execute.scripts.OnDragStop(h.execute)
  hold(h.execute, 250, 93); assert(o.y == 96); h.execute.scripts.OnDragStop(h.execute)
  drag(h.execute, 2, 50); assert(o.x == 3)
  local g = h["goreDrinker#gems"]; local a = DB:Alert("goreDrinker")
  drag(h.goreDrinker, 300, 100)
  local gx, gy = centre(g); hold(g, gx + 4, gy + 40 + g.dy); assert(a.gemX == 0 and a.gemY == 3)
  v, across = guides(); assert(v == 300 and across == nil)                             -- the line through its alert
  g.scripts.OnDragStop(g) end},
{"only how far a handle has gone counts: one held in by the screen's edge, grabbed and let go, moves nothing", function()
  reset(); M:Toggle(true); local h = handles().execute; local o = DB:Alert("execute")
  o.x, o.y = 955, -530; ns.Alerts:Apply("execute"); M:Nudge(0, 0)
  h:ClearAllPoints(); h:SetPoint("CENTER", UIParent, "CENTER", 955, -535)             -- on its alert, off the screen: the client holds it in
  local x, y = centre(h); assert(x == 960 - 75 and y == -540 + 11)
  h.scripts.OnDragStart(h); h.scripts.OnUpdate(h); h.scripts.OnDragStop(h); assert(o.x == 955 and o.y == -530)
  h:ClearAllPoints(); h:SetPoint("CENTER", UIParent, "CENTER", 955, -535)
  h.scripts.OnDragStart(h); h:ClearAllPoints(); h:SetPoint("CENTER", UIParent, "CENTER", 800, -500); h.scripts.OnUpdate(h)
  assert(o.x == 955 - 85 and o.y == -530 + 29, o.x .. " " .. o.y); h.scripts.OnDragStop(h)
  local hv0 = handles().victoryRush; local v0 = DB:Alert("victoryRush")              -- a tremble of the hand is no move: its lift stays a lift
  local tx, ty = centre(hv0); hv0.scripts.OnDragStart(hv0); hv0:ClearAllPoints(); hv0:SetPoint("CENTER", UIParent, "CENTER", tx + 0.3, ty - 0.2)
  hv0.scripts.OnUpdate(hv0); hv0.scripts.OnDragStop(hv0); assert(v0.x == 0 and v0.y == 0)
  local v = DB:Alert("victoryRush"); local _, at = ns.Alerts:At("victoryRush"); assert(at == v.y + 96)    -- lifted while it stands at home
  local hv = handles().victoryRush
  hv.scripts.OnDragStart(hv); hv.scripts.OnUpdate(hv); hv.scripts.OnDragStop(hv); assert(v.y == 0 and select(2, ns.Alerts:At("victoryRush")) == 96)
  local vx, vy = centre(hv)
  hv.scripts.OnDragStart(hv); hv:ClearAllPoints(); hv:SetPoint("CENTER", UIParent, "CENTER", vx + 200, vy + 10); hv.scripts.OnUpdate(hv)
  assert(v.x == 200 and v.y == 106)                                                    -- it stays under the mouse: no jump as the lift goes
  hv.scripts.OnDragStop(hv) end},
{"while a handle is dragged the others fade so the alerts show, the alert is redrawn only when it moves, and the keys do nothing", function()
  reset(); M:Toggle(true); local h = handles(); local o = DB:Alert("execute")
  local applied, apply = 0, ns.Alerts.Apply
  ns.Alerts.Apply = function(...) applied = applied + 1; return apply(...) end
  hold(h.execute, 200, 60); assert(applied == 1)
  assert(h.execute.calls.SetAlpha[1] == 1 and h.overpower.calls.SetAlpha[1] == 0.3 and h["goreDrinker#gems"].calls.SetAlpha[1] == 0.3)
  h.execute.scripts.OnUpdate(h.execute); h.execute.scripts.OnUpdate(h.execute); assert(applied == 1)
  assert(key("LEFT") == true and o.x == 200)
  M:Nudge(5, 5); M:ResetAll(); M:Undo(); M:ResetPicked(); assert(o.x == 200 and o.y == 60)
  h.overpower.scripts.OnDragStart(h.overpower); press(h.overpower)
  assert(not h.overpower.dragging and M:Picked() == "execute" and h.execute.level == 30 and h.overpower.level == 20)   -- one at a time, and it stays the picked one
  h.execute.scripts.OnDragStop(h.execute); ns.Alerts.Apply = apply
  assert(h.overpower.calls.SetAlpha[1] == 1 and applied == 1) end},
{"another profile in the middle of a drag: the handle is let go and nothing of the drag goes into it", function()
  reset(); M:Toggle(true); local h = handles().execute
  hold(h, 300, 200); DB:Reset(); DB:ApplyPreset("standard")
  assert(not h.dragging and h.scripts.OnUpdate == nil and DB:Alert("execute").x == 0 and guides() == nil)
  h.scripts.OnDragStop(h); assert(DB:Alert("execute").x == 0) end},
{"nothing to move: move mode says so and doesn't begin, and the window stays", function()
  reset(); DB:ApplyPreset("empty"); O:Open(); O:Select("general")
  assert(M:Toggle(true) == L.MOVE_EMPTY and not M:IsOn() and O:IsOpen() and not E:IsTesting())
  local move = assert(button(L.OPT_MOVE)); move.scripts.OnClick(move); assert(not M:IsOn() and O:IsOpen())
  DB:ApplyPreset("standard"); DB:Profile().enabled = false                 -- the addon switched off draws nothing
  assert(M:Toggle(true) == L.MOVE_EMPTY and O:IsOpen())
  DB:Profile().enabled = true; combat = true; assert(M:Toggle(true) == L.ERR_IN_COMBAT); combat = false
  assert(M:Toggle(true) == nil and M:IsOn()) end},
{"a design that shows its charges as one number has no gems to move: no handle for them", function()
  reset(); DB:Alert("goreDrinker").style = "bar"; ns.Alerts:Apply("goreDrinker")
  M:Toggle(true); local h = handles()
  assert(ns.Alerts:GemsAt("goreDrinker") == nil and h.goreDrinker.shown == true and h["goreDrinker#gems"].shown == false) end},
{"a click picks a handle: it is marked, the bar names it and says where it is; the alert page's Move picks its alert", function()
  reset(); M:Toggle(true); local h = handles()
  assert(M:Picked() == nil and where() == L.MOVE_PICK and button(L.MOVE_RESET, bar()).on == false)
  press(h.execute); assert(M:Picked() == "execute" and button(L.MOVE_RESET, bar()).on == true)
  assert(h.execute.level == 30 and h.overpower.level == 20)                 -- the picked one is drawn over its neighbours
  assert(where() == L.MOVE_AT:format(ns.Alerts:Name("execute"), 0, 0), where())
  drag(h.execute, 120, 40); assert(where() == L.MOVE_AT:format(ns.Alerts:Name("execute"), 120, 40), where())
  local g = h["goreDrinker#gems"]; press(g)
  local k, gems = M:Picked(); assert(k == "goreDrinker" and gems == true and where() == L.MOVE_AT:format(g.name, 0, -37), where())
  DB:ApplyPreset("prot"); assert(not DB:Alert("goreDrinker").enabled)      -- its alert is switched off meanwhile
  assert(M:Picked() == nil and g.shown == false and where() == L.MOVE_PICK)
  M:Finish()
  O:Open(); O:Select("alert", "revenge"); local move = assert(button(L.OPT_MOVE_ONE)); move.scripts.OnClick(move)
  assert(M:IsOn() and M:Picked() == "revenge") end},
{"the arrow keys nudge the picked alert a step, ten with Shift, and it stays on the screen; other keys go on to the game", function()
  reset(); M:Toggle(true); local h = handles(); local o = DB:Alert("execute")
  assert(ears().calls.EnableKeyboard[1] == true and ears().shown == true and bar().calls.EnableKeyboard == nil)
  assert(key("LEFT") == true and o.x == 0)                       -- nothing picked: the arrows are the game's
  press(h.execute)
  assert(key("LEFT") == false and o.x == -1 and o.y == 0)
  assert(key("UP") == false and o.y == 1); key("DOWN"); key("DOWN"); key("RIGHT"); key("RIGHT"); assert(o.x == 1 and o.y == -1)
  shiftDown = true; key("RIGHT"); key("UP"); assert(o.x == 11 and o.y == 9); shiftDown = false
  assert(key("W") == true and key("ESCAPE") == true and o.x == 11)
  typingIn = {}; assert(key("LEFT") == true and o.x == 11); typingIn = nil       -- typing in chat: the arrows are the text box's
  local x, y = centre(h.execute); assert(x == 11 and y == 9 - h.execute.dy)     -- the handle went with it
  M:Nudge(5000, -5000); assert(o.x == 949 and o.y == -529)       -- half a label inside the screen's edge
  local g = h["goreDrinker#gems"]; press(g); local a = DB:Alert("goreDrinker"); local ax = a.x
  key("LEFT"); key("DOWN"); assert(a.gemX == -1 and a.gemY == -38 and a.x == ax)
  key("LEFT"); assert(ears().passes == false); ears().scripts.OnKeyUp(ears()); assert(ears().passes == true)   -- the key let go: every key is the game's again
  a.gemX = -1
  local e = ears(); M:Finish(); assert(bar().shown == false and e.parent == bar())           -- with the bar goes its listener
  M:Nudge(1, 1); assert(a.gemX == -1) end},
{"the listener for keys takes itself away the moment the client won't do as asked: no key is ever left held back", function()
  reset(); M:Toggle(true); local h, e = handles(), ears()
  press(h.execute)
  assert(key("LEFT") == false and DB:Alert("execute").x == -1)
  local set = e.SetPropagateKeyboardInput
  e.SetPropagateKeyboardInput = function() error("not now") end           -- refused, with the arrow still held back
  e.scripts.OnKeyUp(e); assert(e.shown == false)
  e.SetPropagateKeyboardInput = function(self) self.calls.SetPropagateKeyboardInput = { "ignored" } end   -- or taken and not done
  e.shown = true; e.scripts.OnKeyDown(e, "W"); assert(e.shown == false and DB:Alert("execute").x == -1)
  e.SetPropagateKeyboardInput = set
  M:Finish(); M:Toggle(true); assert(e.shown == true and e.passes == true)  -- a new round begins with every key the game's
  combat = true; local calls = e.calls.SetPropagateKeyboardInput            -- in a fight no key is touched: it hides instead
  e.scripts.OnKeyDown(e, "LEFT"); assert(e.calls.SetPropagateKeyboardInput == calls and e.shown == false)
  combat = false end},
{"a nudge starts from where the alert is drawn: one that makes room above the head keeps its height when nudged sideways", function()
  reset(); M:Toggle(true); local h = handles().victoryRush; local v = DB:Alert("victoryRush")
  local x0, y0 = centre(h); assert(select(2, ns.Alerts:At("victoryRush")) == v.y + 96)
  press(h); key("RIGHT")
  local x1, y1 = centre(h); assert(x1 == x0 + 1 and y1 == y0, x1 .. " " .. y1)
  assert(v.x == 1 and v.y == 96 and select(2, ns.Alerts:At("victoryRush")) == 96)      -- the lift is now its own place
  M:Nudge(0, 0); assert(v.x == 1 and v.y == 96) end},
{"a nudge keeps the piece the label is on, and the gems, on the screen", function()
  reset(); M:Toggle(true); local h = handles(); local r = DB:Alert("revenge")
  press(h.revenge); assert(h.revenge.ax == 135)
  M:Nudge(5000, 0); assert(r.x == 949 - 135 and centre(h.revenge) == 960 - 75, r.x)    -- the piece at the edge, not the alert's middle; the label whole on the screen
  M:Nudge(-5000, 5000); assert(r.x == -949 - 135 and r.y == 529)
  local g = h["goreDrinker#gems"]; press(g); local a = DB:Alert("goreDrinker")
  M:Nudge(5000, -5000); local gx, gy = ns.Alerts:GemsAt("goreDrinker")
  assert(math.abs(gx - 949) <= 0.5 and math.abs(gy + 529) <= 0.5 and a.x == 0, gx .. " " .. gy) end},
{"a handle that has no room under the bar at the screen's foot is put above it, never off the screen", function()
  reset(); M:Toggle(true); local h, b = handles(), bar()
  drag(h.execute, 0, -500)                                       -- 40 above the foot of the screen
  local strip; for _, w in ipairs(made) do if w.parent == b and w.scripts.OnDragStop then strip = w end end
  strip.scripts.OnDragStart(strip); b:ClearAllPoints(); b:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0); strip.scripts.OnDragStop(strip)
  local _, y = centre(h.execute); assert(y >= -540 + 100 + 11 and DB:Alert("execute").y == -500, y)
  local lines = Layout.blocked(made); assert(#lines == 0, table.concat(lines, "\n"))
  for _, w in pairs(h) do if w.shown then local x2, y2 = centre(w); assert(math.abs(y2) <= 529 and math.abs(x2) <= 960 - w.w / 2) end end
  b:ClearAllPoints(); b:SetPoint("TOP", UIParent, "TOP", 0, -12); strip.scripts.OnDragStop(strip) end},
{"Undo puts back what move mode changed; Reset the picked alert or gems; Reset all everything", function()
  reset(); local o, g = DB:Alert("execute"), DB:Alert("goreDrinker")
  o.x, o.y = 40, 50                                    -- placed before this round of move mode
  M:Toggle(true); local h = handles(); local undo = button(L.MOVE_UNDO, bar())
  assert(undo.on == false)
  drag(h.execute, 300, 200); drag(h.overpower, -300, 100); press(h["goreDrinker#gems"]); M:Nudge(20, 0)
  assert(undo.on == true and o.x == 300 and g.gemX == 20)
  click(L.MOVE_UNDO); assert(o.x == 40 and o.y == 50 and DB:Alert("overpower").x == 0 and g.gemX == 0 and undo.on == false)
  local x, y = centre(h.execute); assert(x == 40 and y == 50)
  M:Nudge(0, 30); g.x = g.x + 15; click(L.MOVE_RESET); assert(g.gemY == -37 and g.gemX == 0 and g.x ~= ns.DB.Defaults().alerts.goreDrinker.x)   -- gems picked: only the gems
  press(h.execute); click(L.MOVE_RESET); assert(o.x == 0 and o.y == 0)
  g.gemX = 9; press(h.goreDrinker); click(L.MOVE_RESET); assert(g.x == 0 and g.gemX == 0)       -- the alert picked: its gems with it
  drag(h.execute, 300, 200); g.gemX = 9
  local off = DB:Alert("rend"); assert(not off.enabled); off.x = off.x + 7; local offX = off.x      -- switched off: no handle
  click(L.MOVE_RESET_ALL)
  for _, def in ipairs(ns.Data.ALERTS) do
    local a, d = DB:Alert(def.key), ns.DB.Defaults().alerts[def.key]
    assert(def.key == "rend" or a.x == d.x and a.y == d.y and a.gemX == d.gemX and a.gemY == d.gemY, def.key)
  end
  assert(off.x == offX)                                                                -- Reset all leaves what it doesn't show
  click(L.MOVE_UNDO); assert(o.x == 40 and o.y == 50) end},                              -- Reset all can be undone too
{"a switch to another profile in the middle of a drag: each profile keeps its own places, and Undo is the new one's", function()
  reset(); assert(DB:Create("Other", nil, "standard")); M:Toggle(true)
  hold(handles().execute, 300, 200); assert(DB:Use("Other"))
  assert(not handles().execute.dragging and DB:Alert("execute").x == 0)
  M:Undo(); assert(DB:Alert("execute").x == 0)
  assert(DB:Use("Bob-Realm")); assert(DB:Alert("execute").x == 300 and DB:Alert("execute").y == 200)
  M:Undo(); assert(DB:Alert("execute").x == 300)             -- that round's beginning is gone with the switch
  M:Finish(); DB:Delete("Other") end},
{"another profile, or the same one reset, starts its own Undo: nothing of the old one is put into it", function()
  reset(); M:Toggle(true); local h = handles()
  drag(h.execute, 300, 200); DB:Reset(); DB:ApplyPreset("standard")
  assert(button(L.MOVE_UNDO, bar()).on == false)
  M:Undo(); assert(DB:Alert("execute").x == 0)
  drag(h.execute, 100, 100); M:Undo(); assert(DB:Alert("execute").x == 0 and DB:Alert("execute").y == 0) end},
{"a click on a label brings its alert's look up beside the bar; the cross puts it away; nothing covers anything", function()
  reset(); M:Toggle(true); local h, p = handles(), panel()
  assert(p and p.shown == false and M:Picked() == nil)                 -- nothing picked: no panel
  press(h.execute)
  assert(p.shown == true and title() == ns.Alerts:Name("execute"))
  local lines, looked = Layout.blocked(made); assert(#lines == 0 and looked > 15, table.concat(lines, "\n"))
  local pl, _, pr = Layout.rect(p); local _, _, br = Layout.rect(bar()); assert(pl >= br and pr <= SW)      -- beside the bar, on the screen
  press(h.revenge); assert(p.shown == true and title() == ns.Alerts:Name("revenge"))
  local x = cross(); x.scripts.OnClick(x); assert(p.shown == false and M:Picked() == nil and M:IsOn())
  press(h.execute); M:Finish(); assert(p.shown == false) end},
{"Move on an alert's page begins with that alert's look up", function()
  reset(); O:Open(); O:Select("alert", "overpower")
  local move = assert(button(L.OPT_MOVE_ONE)); move.scripts.OnClick(move)
  assert(M:IsOn() and panel().shown == true and title() == ns.Alerts:Name("overpower")) end},
{"the panel's sliders change the alert at once, and its label follows the piece", function()
  reset(); local o = DB:Alert("execute"); o.style, o.side, o.spread, o.size = "arcs", "left", 1, 1
  ns.Alerts:Apply("execute"); M:Toggle(true); local h = handles().execute
  press(h); assert(h.ax == -70)
  slide(L.OPT_SIZE, 150); assert(o.size == 1.5 and h.ax == -105, h.ax)
  slide(L.OPT_SPREAD, 200); assert(o.spread == 2 and h.ax == -210, h.ax)
  local x = centre(h); assert(x == o.x - 210)
  slide(L.OPT_OPACITY, 40); assert(o.opacity == 0.4)
  assert(o.x == 0 and o.y == 0)                                          -- the alert's own place is as it was
  local f = slider(L.OPT_SIZE); assert(f.texts[2].calls.SetText[1] == "150%") end},
{"opacity shows the saved per cent on both sliders, while Size and Spread step by five", function()
  reset(); M:Toggle(true, "overpower"); local o = DB:Alert("overpower")
  local f = slider(L.OPT_OPACITY)
  assert(f.texts[2].calls.SetText[1] == "68%" and f.slider.calls.SetValueStep[1] == 1)
  assert(slider(L.OPT_SIZE).slider.calls.SetValueStep[1] == 5 and slider(L.OPT_SPREAD).slider.calls.SetValueStep[1] == 5)
  slide(L.OPT_OPACITY, 70); assert(o.opacity == 0.70)
  slide(L.OPT_OPACITY, 69); assert(o.opacity == 0.69)
  M:Settings(); button("Appearance").scripts.OnClick()
  local pageSlider
  for _, w in ipairs(made) do
    if rawget(w, "slider") and Layout.shown(w) and w.texts[1].calls.SetText[1] == L.OPT_OPACITY
        and w.slider.calls.SetMinMaxValues[1] == 0 then pageSlider = w end
  end
  assert(pageSlider and pageSlider.texts[2].calls.SetText[1] == "69%" and pageSlider.slider.calls.SetValueStep[1] == 1)
  local s = pageSlider.slider; s.scripts.OnValueChanged(s, 71); assert(o.opacity == 0.71) end},
{"a slider held through profile changes cannot write again until released", function()
  reset(); assert(DB:Create("Other", nil, "standard")); M:Toggle(true, "execute")
  local a, f = DB:Alert("execute"), slider(L.OPT_SIZE)
  press(f.slider); slide(L.OPT_SIZE, 150); assert(a.size == 1.5)
  assert(DB:Use("Other")); local b = DB:Alert("execute"); local size = b.size
  slide(L.OPT_SIZE, 160); slide(L.OPT_SIZE, 165)
  assert(b.size == size and f.texts[2].calls.SetText[1] == ("%d%%"):format(size * 100))
  assert(DB:Use("Bob-Realm")); slide(L.OPT_SIZE, 170); assert(a.size == 1.5)
  assert(DB:Use("Other")); slide(L.OPT_SIZE, 175); assert(b.size == size and not button(L.MOVE_UNDO, bar()).on)
  f.slider.scripts.OnMouseUp(f.slider, "LeftButton", false)
  press(f.slider); slide(L.OPT_SIZE, 175); f.slider.scripts.OnMouseUp(f.slider, "LeftButton", true)
  assert(b.size == 1.75 and a.size == 1.5)
  M:Finish(); assert(DB:Use("Bob-Realm")); DB:Delete("Other") end},
{"what does not apply to the picked alert's design is greyed: Spread, Tint, Timer, and Icon when General shows it everywhere", function()
  reset(); local e, r = DB:Alert("execute"), DB:Alert("revenge")
  e.style, r.style = "square", "arcs"; ns.Alerts:Apply("execute"); ns.Alerts:Apply("revenge")
  M:Toggle(true); local h = handles()
  press(h.execute)
  assert(able(L.OPT_SPREAD) == false and tick(L.OPT_TINT).on == false and tick(L.OPT_TIMER).on == false)       -- Execute: no time to count
  assert(tick(L.OPT_ICON).on == true and ticked(L.OPT_ICON) == (e.showIcon == true))
  press(h.revenge)
  assert(able(L.OPT_SPREAD) == true and tick(L.OPT_TIMER).on == true)
  DB:Profile().iconAll = true; M:Refresh()
  assert(tick(L.OPT_ICON).on == false and ticked(L.OPT_ICON)) end},
{"Timer on every alert greys the tick and still leaves untimed alerts without a timer", function()
  reset(); DB:Profile().timerAll = true; DB:Alert("revenge").showTimer = false
  M:Toggle(true, "revenge")
  assert(not tick(L.OPT_TIMER).on and ticked(L.OPT_TIMER))
  toggle(L.OPT_TIMER); assert(not DB:Alert("revenge").showTimer)
  press(handles().execute); assert(not tick(L.OPT_TIMER).on and not ticked(L.OPT_TIMER)) end},
{"a game piece has Grey where the others have Tint, and both are the alert's own setting", function()
  reset(); local o = DB:Alert("overpower"); assert(o.style == "sigil:overpower"); onGameArt("overpower")
  M:Toggle(true, "overpower")
  local grey = assert(tick(L.OPT_GREY)); assert(tick(L.OPT_TINT) == nil and grey.on == true and ticked(L.OPT_GREY) == (o.recolor == true))
  local was = o.recolor; grey.scripts.OnClick(grey); assert(o.recolor == not was and ticked(L.OPT_GREY) == o.recolor)
  o.style = "sigil:overpower"; ns.Alerts:Apply("overpower"); M:Refresh()
  local tint = assert(tick(L.OPT_TINT)); assert(tint == grey and not ticked(L.OPT_TINT))
  tint.scripts.OnClick(tint); assert(o.tintSigil == true and o.recolor == not was) end},
{"an alert on its sigil, as a new profile has it, has Tint and the wheel colours the sigil, not the game piece", function()
  reset(); local o = DB:Alert("overpower"); assert(o.style == "sigil:overpower")
  local game = o.colors.game.r
  M:Toggle(true, "overpower"); assert(tick(L.OPT_GREY) == nil and not ticked(L.OPT_TINT))
  local old = openWheel(); wheel:Pick(0.2, 0.4, 0.6)
  assert(o.colors.sigil.r == 0.2 and o.tintSigil == true and ticked(L.OPT_TINT) and o.colors.game.r == game)
  wheel:Hide(); click(L.MOVE_UNDO); old.cancelFunc()
  assert(o.colors.sigil.r ~= 0.2 and not o.tintSigil and not ticked(L.OPT_TINT) and o.colors.game.r == game) end},
{"icon, name and timer are ticked on the alert itself", function()
  reset(); M:Toggle(true, "revenge"); local o = DB:Alert("revenge")
  local icon, name, timer = o.showIcon, o.showName, o.showTimer
  for _, label in ipairs({ L.OPT_ICON, L.OPT_NAME, L.OPT_TIMER }) do local t = tick(label); t.scripts.OnClick(t) end
  assert(o.showIcon == not icon and o.showName == not name and o.showTimer == not timer)
  assert(ticked(L.OPT_NAME) == o.showName and ticked(L.OPT_TIMER) == o.showTimer) end},
{"the alert shows its icon, name and timer immediately without another round of engine notices", function()
  reset(); local o = DB:Alert("revenge")
  o.showIcon, o.showName, o.showTimer = false, false, false
  ns.Alerts:Apply("revenge"); M:Toggle(true, "revenge")
  ns.Alerts:Update(GetTime(), 0)
  local s, start = ns.Alerts:Style("revenge"), notices
  for label, region in pairs({ [L.OPT_ICON] = s.icon, [L.OPT_NAME] = s.name, [L.OPT_TIMER] = s.timer }) do
    local t = tick(label); assert(not region.shown)
    t.scripts.OnClick(t); assert(region.shown, label)
    t.scripts.OnClick(t); assert(not region.shown, label)
  end
  assert(s.icon.calls.SetTexture[1] and s.name.calls.SetText[1] ~= "" and s.timer.calls.SetText[1] ~= "")
  M:Pick(handles().goreDrinker); slide(L.OPT_SIZE, 150)
  ns.Alerts:Update(GetTime(), 0)
  assert(ns.Alerts:Style("goreDrinker").gems.n > 0)
  assert(notices == start, notices - start .. " engine notices") end},
{"the colour wheel colours the kind of design the alert wears; a sigil is tinted by the pick, and Cancel puts both back", function()
  reset(); local o = DB:Alert("execute"); o.style = "sigil:execute"; ns.Alerts:Apply("execute")
  local g, shape = o.colors.sigil.g, o.colors.shape.r
  M:Toggle(true, "execute"); openWheel()
  assert(wheel.r == o.colors.sigil.r)
  wheel:Pick(0.2, 0.4, 0.6); assert(o.colors.sigil.r == 0.2 and o.colors.sigil.b == 0.6 and o.tintSigil == true and ticked(L.OPT_TINT))
  assert(o.colors.shape.r == shape)                                      -- the other kinds keep theirs
  wheel:Cancel(); assert(o.colors.sigil.g == g and o.tintSigil == false and not ticked(L.OPT_TINT)) end},
{"Escape cancels painted colour and Tint before the next Escape ends move mode", function()
  reset(); local o = DB:Alert("overpower"); o.style = "paint:legacy_overpower_side1"; ns.Alerts:Apply("overpower")
  local r = o.colors.painted.r
  M:Toggle(true, "overpower"); local old = openWheel()
  wheel:Pick(0.2, 0.4, 0.6); assert(o.tintPainted and ticked(L.OPT_TINT) and o.colors.painted.r == 0.2)
  escape(); assert(not wheel:IsShown() and M:IsOn() and panel().shown)
  old.swatchFunc(); assert(o.colors.painted.r == r and not o.tintPainted and not ticked(L.OPT_TINT))
  local t = tick(L.OPT_TINT); t.scripts.OnClick(t); assert(o.tintPainted and not o.tintSigil)
  escape(); assert(not M:IsOn()) end},
{"on Rageborn's own wheel, not the stand-in: a turn colours the picked alert, Escape cancels it and move mode goes on, Done keeps", function()
  reset(); O.UI.Wheel = ownWheel
  local ok, err = pcall(function()
    local o = DB:Alert("overpower"); o.style = "paint:legacy_overpower_side1"; ns.Alerts:Apply("overpower")
    local r = o.colors.painted.r
    M:Toggle(true, "overpower"); local s = assert(swatch()); s.scripts.OnClick(s)
    assert(ownWheel:IsShown())
    local ring; for _, w in ipairs(made) do if w.kind == "ColorSelect" then ring = w end end
    ring.scripts.OnColorSelect(ring, 0.2, 0.4, 0.6); assert(o.colors.painted.r == 0.2 and o.tintPainted)
    escape(); assert(not ownWheel:IsShown() and M:IsOn() and panel().shown and o.colors.painted.r == r and not o.tintPainted)
    s.scripts.OnClick(s); ring.scripts.OnColorSelect(ring, 0.3, 0.5, 0.7)
    click(L.MOVE_DONE); assert(not M:IsOn() and not ownWheel:IsShown() and o.colors.painted.r == 0.3)
  end)
  ownWheel:Hide(); O.UI.Wheel = wheel
  assert(ok, err) end},
{"a click on another label cancels the colour wheel before picking the label", function()
  reset(); local e, r = DB:Alert("execute"), DB:Alert("revenge")
  e.style, r.style = "square", "square"; ns.Alerts:Apply("execute"); ns.Alerts:Apply("revenge")
  local er, rr, grey = e.colors.shape.r, r.colors.shape.r, e.recolor
  M:Toggle(true, "execute"); local old = openWheel()
  wheel:Pick(0.2, 0.4, 0.6); assert(e.colors.shape.r == 0.2 and e.recolor == grey)
  press(handles().revenge); assert(not wheel:IsShown() and M:Picked() == "revenge")
  old.swatchFunc(); assert(e.colors.shape.r == er and r.colors.shape.r == rr) end},
{"each opening owns its callbacks, and Done keeps the last colour", function()
  reset(); onGameArt("overpower"); M:Toggle(true, "overpower"); local c = DB:Alert("overpower").colors.game
  local first = openWheel(); wheel:Pick(0.2, 0.4, 0.6); wheel:Hide()
  first.cancelFunc(); assert(c.r == 0.2)
  local second = openWheel(); assert(second.extraInfo ~= first.extraInfo)
  wheel:Pick(0.3, 0.5, 0.7); first.cancelFunc(); assert(c.r == 0.3)
  wheel.r = 0.8; first.swatchFunc(); assert(c.r == 0.3)
  click(L.MOVE_DONE); assert(not M:IsOn() and not wheel:IsShown() and c.r == 0.3)
  O:Open(); O:Select("alert", "overpower")
  second.cancelFunc(); second.swatchFunc(); assert(c.r == 0.3 and O:IsOpen()) end},
{"ending move mode directly closes the wheel and keeps the last colour", function()
  reset(); onGameArt("overpower"); M:Toggle(true, "overpower")
  local c, old = DB:Alert("overpower").colors.game, openWheel()
  wheel:Pick(0.2, 0.4, 0.6); M:Finish()
  assert(not wheel:IsShown() and c.r == 0.2)
  old.cancelFunc(); assert(c.r == 0.2) end},
{"changing profiles or disabling the alert retires the wheel and both callbacks", function()
  reset(); onGameArt("overpower"); assert(DB:Create("Other", nil, "standard")); M:Toggle(true, "overpower")
  local a, first = DB:Alert("overpower").colors.game, openWheel()
  wheel:Pick(0.2, 0.4, 0.6); assert(DB:Use("Other") and not wheel:IsShown())
  onGameArt("overpower"); M:Refresh()
  local b = DB:Alert("overpower").colors.game
  wheel.r = 0.8; first.cancelFunc(); first.swatchFunc()
  assert(a.r == 0.2 and b.r == 1 and not button(L.MOVE_UNDO, bar()).on)
  local second = openWheel(); wheel:Pick(0.3, 0.5, 0.7)
  DB:Alert("overpower").enabled = false; M:Refresh()
  assert(not wheel:IsShown() and not panel().shown)
  DB:Alert("overpower").enabled = true; M:Refresh(); press(handles().overpower)
  wheel.r = 0.8; second.cancelFunc(); second.swatchFunc(); assert(b.r == 0.3)
  M:Finish(); assert(DB:Use("Bob-Realm") and DB:Alert("overpower").colors.game.r == 0.2); DB:Delete("Other") end},
{"Undo closes the wheel and a late Cancel cannot restore an intermediate colour", function()
  reset(); onGameArt("overpower"); M:Toggle(true, "overpower"); local c = DB:Alert("overpower").colors.game
  local r = c.r; openWheel(); wheel:Pick(0.2, 0.4, 0.6); wheel:Hide()
  local old = openWheel(); wheel:Pick(0.3, 0.5, 0.7)
  M:Undo(); assert(not wheel:IsShown() and c.r == r)
  old.cancelFunc(); assert(c.r == r)
  old.swatchFunc(); assert(c.r == r and not button(L.MOVE_UNDO, bar()).on) end},
{"the wheel taken over by another opening survives Undo and the end of move mode", function()
  reset(); onGameArt("overpower"); M:Toggle(true, "overpower"); local old, theirs = openWheel(), {}
  wheel:SetupColorPickerAndShow({ r = 0.2, g = 0.4, b = 0.6, extraInfo = theirs })
  old.swatchFunc(); assert(DB:Alert("overpower").colors.game.r == 1)
  M:Undo(); assert(wheel:IsShown() and wheel:GetExtraInfo() == theirs)
  wheel:Hide(); openWheel(); wheel:SetupColorPickerAndShow({ extraInfo = theirs })
  M:Finish(); assert(wheel:IsShown() and wheel:GetExtraInfo() == theirs); wheel:Hide() end},
{"the mouse wheel over the picked label sizes its alert, a step a notch, within the slider's ends; no other label takes the wheel", function()
  reset(); M:Toggle(true); local h = handles(); local o = DB:Alert("execute"); o.size = 1
  assert(not h.execute.wheel and not h.revenge.wheel)
  press(h.execute); assert(h.execute.wheel == true and not h.revenge.wheel)
  h.execute.scripts.OnMouseWheel(h.execute, 1); assert(math.abs(o.size - 1.05) < 1e-9, o.size)
  h.execute.scripts.OnMouseWheel(h.execute, -3); assert(math.abs(o.size - 0.9) < 1e-9, o.size)
  assert(slider(L.OPT_SIZE).texts[2].calls.SetText[1] == "90%")
  for _ = 1, 40 do h.execute.scripts.OnMouseWheel(h.execute, 1) end; assert(o.size == 2)
  for _ = 1, 40 do h.execute.scripts.OnMouseWheel(h.execute, -1) end; assert(o.size == 0.5)
  local r = DB:Alert("revenge").size; h.revenge.scripts.OnMouseWheel(h.revenge, 1); assert(DB:Alert("revenge").size == r)     -- not the picked one
  press(h.revenge); assert(h.revenge.wheel == true and h.execute.wheel == false)
  local g = h["goreDrinker#gems"]; press(g); local gs = DB:Alert("goreDrinker").size
  assert(not g.wheel); M:Resize(1); assert(DB:Alert("goreDrinker").size == gs)                 -- the gems' label sizes nothing
  M:Finish(); M:Resize(1); assert(o.size == 0.5) end},
{"the wheel sizes the art now and moves its label a quarter second after the last notch", function()
  reset(); M:Toggle(true, "overpower")
  local h, art, later = handles().overpower, ns.Alerts:Frame("overpower"), {}
  local x, y = centre(h); local scale = art:GetScale()
  C_Timer = { After = function(delay, fn) assert(delay == 0.25); later[#later + 1] = fn end }
  for i = 1, 5 do
    h.scripts.OnMouseWheel(h, 1)
    assert(art:GetScale() > scale); scale = art:GetScale()
    if i > 1 then later[i - 1]() end
    local hx, hy = centre(h); assert(hx == x and hy == y)
  end
  assert(slider(L.OPT_SIZE).texts[2].calls.SetText[1] == "115%" and button(L.MOVE_UNDO, bar()).on)
  later[5](); assert(centre(h) < x)
  h.scripts.OnMouseWheel(h, 1); M:Finish(); M:Toggle(true, "overpower")
  x = centre(h); h.scripts.OnMouseWheel(h, 1); later[6](); assert(centre(h) == x)
  later[7](); assert(centre(h) < x)
  C_Timer = nil; x = centre(h); h.scripts.OnMouseWheel(h, -1); assert(centre(h) > x) end},
{"Undo puts back the look as well as the place: size, opacity, colour, Tint, icon", function()
  reset(); local o = DB:Alert("execute"); o.style = "sigil:execute"; ns.Alerts:Apply("execute")
  local size, opacity, r, icon = o.size, o.opacity, o.colors.sigil.r, o.showIcon
  local colour = o.colors.sigil
  M:Toggle(true, "execute"); local undo = button(L.MOVE_UNDO, bar()); assert(undo.on == false)
  slide(L.OPT_SIZE, 180); assert(undo.on == true)
  slide(L.OPT_OPACITY, 30); openWheel(); wheel:Pick(0.2, 0.4, 0.6); wheel:Hide()
  local t = tick(L.OPT_ICON); t.scripts.OnClick(t)
  drag(handles().execute, 120, 80)
  assert(o.size == 1.8 and o.opacity == 0.3 and o.colors.sigil.r == 0.2 and o.tintSigil == true and o.showIcon == not icon and o.x == 120)
  click(L.MOVE_UNDO)
  assert(o.size == size and o.opacity == opacity and o.colors.sigil.r == r and o.tintSigil == false and o.showIcon == icon and o.x == 0 and o.y == 0)
  assert(o.colors.sigil == colour and undo.on == false)                    -- Undo keeps the same colour table
  assert(slider(L.OPT_SIZE).texts[2].calls.SetText[1] == ("%d%%"):format(size * 100)) end},
{"Undo restores Spread, Name, Timer and Grey on the panel and alert", function()
  reset(); onGameArt("revenge"); M:Toggle(true, "revenge"); local o = DB:Alert("revenge")
  local spread, name, timer, grey = o.spread, o.showName, o.showTimer, o.recolor
  slide(L.OPT_SPREAD, 175); toggle(L.OPT_NAME); toggle(L.OPT_TIMER); toggle(L.OPT_GREY)
  assert(o.spread == 1.75 and o.showName ~= name and o.showTimer ~= timer and o.recolor ~= grey)
  click(L.MOVE_UNDO)
  assert(o.spread == spread and o.showName == name and o.showTimer == timer and o.recolor == grey)
  assert(ticked(L.OPT_NAME) == name and ticked(L.OPT_TIMER) == timer and ticked(L.OPT_GREY) == grey)
  assert(not button(L.MOVE_UNDO, bar()).on) end},
{"Revert look restores just the picked look, keeping alert and gem places and the rest of Undo", function()
  reset(); onGameArt("goreDrinker"); local o, other = DB:Alert("goreDrinker"), DB:Alert("revenge")
  o.size, o.opacity, o.spread = 0.8, 0.67, 1.2
  local grey, name, r, otherSize = o.recolor, o.showName, o.colors.game.r, other.size
  M:Toggle(true, "revenge"); local revert = assert(button(L.MOVE_REVERT_LOOK, panel()))
  assert(not revert.on); slide(L.OPT_SIZE, 155); assert(revert.on)
  press(handles().goreDrinker); M:Nudge(35, 40); assert(not revert.on)
  press(handles()["goreDrinker#gems"]); M:Nudge(25, 30); assert(not revert.on)
  local x, y, gx, gy = o.x, o.y, o.gemX, o.gemY
  openWheel(); wheel:Pick(0.2, 0.4, 0.6); wheel:Hide(); assert(revert.on)
  slide(L.OPT_SIZE, 175); slide(L.OPT_OPACITY, 39); slide(L.OPT_SPREAD, 150)
  toggle(L.OPT_GREY); toggle(L.OPT_NAME)
  revert.scripts.OnClick(revert)
  assert(not revert.on and o.size == 0.8 and o.opacity == 0.67 and o.spread == 1.2)
  assert(o.colors.game.r == r and o.recolor == grey and o.showName == name)
  assert(o.x == x and o.y == y and o.gemX == gx and o.gemY == gy)
  assert(other.size == 1.55 and button(L.MOVE_UNDO, bar()).on)
  toggle(L.OPT_NAME); assert(revert.on); toggle(L.OPT_NAME); assert(not revert.on)
  press(handles().revenge); assert(revert.on)
  click(L.MOVE_UNDO); assert(not revert.on and other.size == otherSize and o.gemX ~= gx and o.x ~= x) end},
{"releasing a right click off a label neither picks it nor opens settings", function()
  reset(); M:Toggle(true, "execute"); local h = handles().revenge
  press(h, "RightButton"); assert(M:Picked() == "execute")
  h.scripts.OnMouseUp(h, "RightButton", false)
  assert(M:IsOn() and M:Picked() == "execute" and not O:IsOpen()) end},
{"a right click on a label, or the panel's button, ends move mode on that alert's page of the settings", function()
  reset(); M:Toggle(true); local h = handles()
  press(h.revenge, "RightButton"); h.revenge.scripts.OnMouseUp(h.revenge, "RightButton", true)
  assert(not M:IsOn() and O:IsOpen() and page() == ns.Alerts:Name("revenge"), tostring(page()))
  M:Toggle(true); press(h.execute); h.execute.scripts.OnMouseUp(h.execute, "LeftButton", true)
  assert(M:IsOn() and not O:IsOpen())                                    -- a plain click only picks
  slide(L.OPT_SIZE, 150)
  local all = assert(button(L.MOVE_ALL_SETTINGS, panel())); all.scripts.OnClick(all)
  assert(not M:IsOn() and O:IsOpen() and page() == ns.Alerts:Name("execute") and DB:Alert("execute").size == 1.5)
  O:Close(); M:Settings("execute"); assert(not O:IsOpen())               -- move mode is over: nothing to end
  M:Toggle(true); hold(h.execute, 50, 50); M:Settings("execute"); assert(M:IsOn() and not O:IsOpen())      -- not with a label in the hand
  h.execute.scripts.OnDragStop(h.execute) end},
{"on a small screen the panel stays on it, and a label where the panel stands steps out", function()
  reset(); SW, SH = 1366, 768; Layout.screen(SW, SH)
  local ok, err = pcall(function()
    local o = DB:Alert("execute"); o.style, o.x, o.y = "square", 380, 250; ns.Alerts:Apply("execute")
    M:Toggle(true); local h, p = handles(), panel()
    local x0, y0 = centre(h.execute); assert(x0 == 380 and y0 == 250 - h.execute.dy)
    press(h.execute)                              -- the panel comes up over where the label was
    local l, b, r, t = Layout.rect(p); assert(l >= 0 and r <= SW and t <= SH and b >= 0)
    local x, y = centre(h.execute); local hl, hb, hr, ht = Layout.rect(h.execute)
    assert(hr <= l or hl >= r or ht <= b or hb >= t, "the label is under the panel")
    assert(x == 380 and y < y0 and DB:Alert("execute").y == 250)          -- under the panel; the alert has not moved
    local lines, looked = Layout.blocked(made); assert(#lines == 0 and looked > 15, table.concat(lines, "\n"))
    local _, strip = title()
    strip.scripts.OnDragStart(strip); p:ClearAllPoints(); p:SetPoint("CENTER", UIParent, "CENTER", -300, 0); strip.scripts.OnDragStop(strip)
    lines = Layout.blocked(made); assert(#lines == 0, table.concat(lines, "\n"))       -- dragged onto other labels: they step out
    local x1, y1 = centre(h.execute); assert(x1 == 380 and y1 == y0)      -- and this one is back on its alert
    cross().scripts.OnClick(cross()); press(h.revenge)
    assert(centre(p) == -300 and select(2, centre(p)) == 0)
    M:Finish(); M:Toggle(true, "revenge"); assert(p:GetLeft() >= bar():GetRight())
  end)
  M:Finish(); SW, SH = 1920, 1080; Layout.screen(SW, SH); assert(ok, err) end},
{"on narrow screens the panel fits under the bar, or beside it when the bar has moved", function()
  reset(); local b, p = bar(), panel()
  local function at(x)
    b:ClearAllPoints(); b:SetPoint("TOP", UIParent, "TOP", x, -12)
  end
  local ok, err = pcall(function()
    for _, width in ipairs({ 900, 800 }) do
      SW, SH = width, 768; Layout.screen(SW, SH)
      for _, offset in ipairs({ 0, 150, -150 }) do
        M:Toggle(true); at(offset); press(handles().overpower)
        local l, bottom, r, top = Layout.rect(p)
        assert(l >= 0 and r <= SW and bottom >= 0 and top <= SH)
        if offset == 0 then assert(top <= b:GetBottom(), width)
        elseif offset > 0 then assert(r <= b:GetLeft(), width)
        else assert(l >= b:GetRight(), width) end
        local lines = Layout.blocked(made); assert(#lines == 0, table.concat(lines, "\n"))
        M:Finish()
      end
    end
  end)
  M:Finish(); SW, SH = 1920, 1080; Layout.screen(SW, SH); at(0); assert(ok, err) end},
{"the picked alert switched off, or another profile: the panel goes, or shows the new profile's look", function()
  reset(); assert(DB:Create("Other", nil, "standard")); M:Toggle(true, "execute")
  slide(L.OPT_SIZE, 150); assert(DB:Use("Other"))
  assert(panel().shown == true and slider(L.OPT_SIZE).texts[2].calls.SetText[1] == ("%d%%"):format(DB:Alert("execute").size * 100))
  assert(DB:Alert("execute").size ~= 1.5 and button(L.MOVE_UNDO, bar()).on == false)
  DB:Alert("execute").enabled = false; M:Refresh(); assert(panel().shown == false and M:Picked() == nil)
  M:Finish(); assert(DB:Use("Bob-Realm")); assert(DB:Alert("execute").size == 1.5); DB:Delete("Other") end},
{"a fight ends move mode with the panel; what was changed stays", function()
  reset(); M:Toggle(true, "execute"); local s = slider(L.OPT_SIZE).slider
  press(s); slide(L.OPT_SIZE, 150)
  fight(); slide(L.OPT_SIZE, 175); s.scripts.OnMouseUp(s, "LeftButton", false); combat = false
  assert(panel().shown == false and DB:Alert("execute").size == 1.5) end},
{"combat closes our wheel, keeps the pick and leaves no handles or keyboard listener up", function()
  reset(); onGameArt("overpower"); M:Toggle(true, "overpower")
  local c, old = DB:Alert("overpower").colors.game, openWheel()
  wheel:Pick(0.2, 0.4, 0.6); assert(Layout.shown(ears()))
  fight()
  assert(not wheel:IsShown() and not M:IsOn() and not Layout.shown(panel()) and not Layout.shown(ears()))
  for _, h in pairs(handles()) do assert(not Layout.shown(h) and not h.wheel) end
  wheel.r = 0.9; old.cancelFunc(); old.swatchFunc()
  assert(c.r == 0.2 and c.g == 0.4 and c.b == 0.6); combat = false end},
{"a client that can't pass keys on to the game gets none taken from it", function()
  reset()
  CreateFrame = function(kind, name, parent)
    local w = newFrame(kind, name, parent)
    w.SetPropagateKeyboardInput = function() error("no such thing") end
    return w
  end
  local other = load(); RagebornDB = nil; other.DB:Init("Bob-Realm"); other.DB:ApplyPreset("standard")
  local from = #made
  other.Mover:Toggle(true)
  local b; for i = from + 1, #made do if made[i].name == "RagebornMoveBar" then b = made[i] end end
  assert(b and b.shown and b.calls.EnableKeyboard == nil and b.scripts.OnKeyDown == nil)
  for i = from + 1, #made do
    if made[i].parent == b then assert(made[i].calls.EnableKeyboard == nil and made[i].scripts.OnKeyDown == nil, "a listener was made") end
  end
  other.Mover:Finish(); CreateFrame = newFrame
  RagebornDB = nil; DB:Init("Bob-Realm") end},
}

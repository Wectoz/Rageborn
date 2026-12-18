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
UIParent.GetCenter = function() return 960, 540 end
UIParent.GetEffectiveScale = function() return 1 end
UIParent.GetWidth = function() return 1920 end
UIParent.GetHeight = function() return 1080 end
GetCursorPosition = function() return 900, 500 end
IsMouseButtonDown = function() return false end
StaticPopupDialogs = {}
StaticPopup_Show = function() end
ACCEPT, CANCEL = "Accept", "Cancel"
ColorPickerFrame = { SetupColorPickerAndShow = function() end, GetColorRGB = function() return 1, 1, 1 end }
UISpecialFrames = {}
local shiftDown = false
IsShiftKeyDown = function() return shiftDown end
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
ns.Alerts:Start()       -- the alerts hear the engine, as in the game: test mode puts them up

local function handles()
  local t = {}
  for _, w in ipairs(made) do if type(rawget(w, "key")) == "string" and type(rawget(w, "dy")) == "number" then t[w.key .. (w.gems == true and "#gems" or "")] = w end end
  return t
end
local function bar()
  for _, w in ipairs(made) do if w.name == "RagebornMoveBar" then return w end end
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
local function click(label) local b = assert(button(label, bar()), label); b.scripts.OnClick(b) end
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
local function centre(h) local x, y = h:GetCenter(); return x - 960, y - 540 end
local function key(k) local b = bar(); b.scripts.OnKeyDown(b, k); return b.calls.SetPropagateKeyboardInput[1] end
local function reset()
  M:Finish(); O:Close(); combat, shiftDown, knows, said = false, false, {}, nil
  RagebornDB = nil; DB:Init("Bob-Realm"); DB:ApplyPreset("standard"); E:Reset(); E:Refresh()
end

-- font strings a frame made, so a test can read what the bar says
do
  local plain = Layout.widget
  Layout.widget = function(kind, parent)
    local w = plain(kind, parent)
    w.texts = {}
    function w.CreateFontString(self) local fs = Stub.widget(); self.texts[#self.texts + 1] = fs; return fs end
    return w
  end
end

return {
{"move mode shows a handle for enabled, placeable alerts only, the bar, and test mode with them", function()
  reset(); DB:Alert("revenge").enabled = false; DB:Alert("lowHealth").style = "vignette"
  M:Toggle(true); local h = handles()
  assert(M:IsOn() and E:IsTesting() and bar().shown == true and said == L.MOVE_ON)
  assert(h.overpower.shown == true and h.revenge.shown == false and h.lowHealth.shown == false)
  M:Toggle(false); assert(not M:IsOn() and not E:IsTesting() and h.overpower.shown == false and bar().shown == false and said == L.MOVE_OFF) end},
{"an alert whose spell the character lacks gets no handle", function()
  reset(); knows[871] = true; M:Toggle(true); local h = handles()
  assert(h.shieldWall.shown == false and h.lastStand.shown == true) end},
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
  local lines = Layout.blocked(made); win.shown = false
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
  for _, w in ipairs(made) do if w.calls.RegisterEvent and w.calls.RegisterEvent[1] == "PLAYER_REGEN_DISABLED" then w.scripts.OnEvent() end end
  assert(not M:IsOn() and not O:IsOpen() and said == L.MOVE_OFF_COMBAT)
  combat = true; M:Toggle(true); assert(not M:IsOn()); combat = false end},                  -- and none begins in one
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
  reset(); M:Toggle(true); local h = handles()
  -- these three are drawn above the head, 110 over the alert's own place at the alert's size
  local function lift(k) local _, y = centre(h[k]); return math.floor(y + h[k].dy - 110 * DB:Alert(k).size - DB:Alert(k).y + 0.5) end
  assert(h.interrupt.ay == 110 * DB:Alert("interrupt").size and h.interrupt.ax == 0)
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
  assert(centre(h.execute) == 0 and h.execute.ax == 0)
  drag(h.overpower, 300, 120); assert(o.x == 300 and o.y == 120, o.x .. " " .. o.y)     -- what is saved is the alert's own place
  local x3, y3 = centre(h.overpower); assert(x3 == 300 - 150 * o.spread * o.size and y3 == 120)
  o.side = "right"; ns.Alerts:Apply("overpower"); M:Nudge(0, 0); h.overpower.scripts.OnMouseDown(h.overpower); M:Nudge(0, 0)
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
  for _, w in pairs(h) do w.text.GetStringWidth = nil end end},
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
  reset(); M:Toggle(true); local h = handles()["goreDrinker#gems"]; assert(h and h.shown == true and handles()["overpower#gems"] == nil)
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
  local guide = {}
  for _, w in ipairs(made) do if w.all == UIParent and rawget(w, "strata") == "HIGH" then guide = w end end
  hold(h, 6, -300); assert(o.x == 0 and o.y == -300)
  h.scripts.OnDragStop(h); assert(o.x == 0 and o.y == -300); local x = centre(h); assert(x == 0)
  drag(h, 250, 7); assert(o.x == 250 and o.y == 0)
  drag(h, 250, 9); assert(o.y == 9)                                                    -- past the reach of the line
  shiftDown = true; drag(h, 3, -4); assert(o.x == 3 and o.y == -4)
  assert(guide.kind == "Frame") end},
{"a click picks a handle: it is marked, the bar names it and says where it is; the alert page's Move picks its alert", function()
  reset(); M:Toggle(true); local h = handles()
  assert(M:Picked() == nil and where() == L.MOVE_PICK and button(L.MOVE_RESET, bar()).on == false)
  h.execute.scripts.OnMouseDown(h.execute); assert(M:Picked() == "execute" and button(L.MOVE_RESET, bar()).on == true)
  assert(where() == L.MOVE_AT:format(ns.Alerts:Name("execute"), 0, 0), where())
  drag(h.execute, 120, 40); assert(where() == L.MOVE_AT:format(ns.Alerts:Name("execute"), 120, 40), where())
  local g = h["goreDrinker#gems"]; g.scripts.OnMouseDown(g)
  local k, gems = M:Picked(); assert(k == "goreDrinker" and gems == true and where() == L.MOVE_AT:format(g.name, 0, -37), where())
  DB:ApplyPreset("prot"); assert(not DB:Alert("goreDrinker").enabled)      -- its alert is switched off meanwhile
  assert(M:Picked() == nil and g.shown == false and where() == L.MOVE_PICK)
  M:Finish()
  O:Open(); O:Select("alert", "revenge"); local move = assert(button(L.OPT_MOVE)); move.scripts.OnClick(move)
  assert(M:IsOn() and M:Picked() == "revenge") end},
{"the arrow keys nudge the picked alert a step, ten with Shift, and it stays on the screen; other keys go on to the game", function()
  reset(); M:Toggle(true); local h = handles(); local o = DB:Alert("execute")
  assert(bar().calls.EnableKeyboard[1] == true)
  assert(key("LEFT") == true and o.x == 0)                       -- nothing picked: the arrows are the game's
  h.execute.scripts.OnMouseDown(h.execute)
  assert(key("LEFT") == false and o.x == -1 and o.y == 0)
  assert(key("UP") == false and o.y == 1); key("DOWN"); key("DOWN"); key("RIGHT"); key("RIGHT"); assert(o.x == 1 and o.y == -1)
  shiftDown = true; key("RIGHT"); key("UP"); assert(o.x == 11 and o.y == 9); shiftDown = false
  assert(key("W") == true and key("ESCAPE") == true and o.x == 11)
  local x, y = centre(h.execute); assert(x == 11 and y == 9 - h.execute.dy)     -- the handle went with it
  M:Nudge(5000, -5000); assert(o.x == 960 and o.y == -540)
  local g = h["goreDrinker#gems"]; g.scripts.OnMouseDown(g); local a = DB:Alert("goreDrinker"); local ax = a.x
  key("LEFT"); key("DOWN"); assert(a.gemX == -1 and a.gemY == -38 and a.x == ax)
  bar().scripts.OnKeyUp(bar()); assert(bar().calls.SetPropagateKeyboardInput[1] == true)      -- the key let go: every key is the game's again
  local calls = bar().calls.SetPropagateKeyboardInput
  combat = true; key("LEFT"); bar().scripts.OnKeyUp(bar()); combat = false
  assert(bar().calls.SetPropagateKeyboardInput == calls and a.gemX == -1)                    -- in a fight no key is touched
  M:Finish(); M:Nudge(1, 1); assert(a.gemX == -1) end},
{"Undo puts back what move mode changed; Reset the picked alert or gems; Reset all everything", function()
  reset(); local o, g = DB:Alert("execute"), DB:Alert("goreDrinker")
  o.x, o.y = 40, 50                                    -- placed before this round of move mode
  M:Toggle(true); local h = handles(); local undo = button(L.MOVE_UNDO, bar())
  assert(undo.on == false)
  drag(h.execute, 300, 200); drag(h.overpower, -300, 100); h["goreDrinker#gems"].scripts.OnMouseDown(h["goreDrinker#gems"]); M:Nudge(20, 0)
  assert(undo.on == true and o.x == 300 and g.gemX == 20)
  click(L.MOVE_UNDO); assert(o.x == 40 and o.y == 50 and DB:Alert("overpower").x == 0 and g.gemX == 0 and undo.on == false)
  local x, y = centre(h.execute); assert(x == 40 and y == 50)
  M:Nudge(0, 30); g.x = g.x + 15; click(L.MOVE_RESET); assert(g.gemY == -37 and g.gemX == 0 and g.x ~= ns.DB.Defaults().alerts.goreDrinker.x)   -- gems picked: only the gems
  h.execute.scripts.OnMouseDown(h.execute); click(L.MOVE_RESET); assert(o.x == 0 and o.y == 0)
  drag(h.execute, 300, 200); M:Nudge(0, 0); g.gemX = 9
  click(L.MOVE_RESET_ALL)
  for _, def in ipairs(ns.Data.ALERTS) do
    local a, d = DB:Alert(def.key), ns.DB.Defaults().alerts[def.key]
    assert(a.x == d.x and a.y == d.y and a.gemX == d.gemX and a.gemY == d.gemY, def.key)
  end
  click(L.MOVE_UNDO); assert(o.x == 40 and o.y == 50) end},                              -- Reset all can be undone too
{"another profile, or the same one reset, starts its own Undo: nothing of the old one is put into it", function()
  reset(); M:Toggle(true); local h = handles()
  drag(h.execute, 300, 200); DB:Reset(); DB:ApplyPreset("standard")
  assert(button(L.MOVE_UNDO, bar()).on == false)
  M:Undo(); assert(DB:Alert("execute").x == 0)
  drag(h.execute, 100, 100); M:Undo(); assert(DB:Alert("execute").x == 0 and DB:Alert("execute").y == 0) end},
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
  other.Mover:Finish(); CreateFrame = newFrame
  RagebornDB = nil; DB:Init("Bob-Realm") end},
}

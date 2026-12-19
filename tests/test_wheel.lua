-- The colour wheel: Rageborn's own box, never the game's (ColorPickerFrame), which under the
-- controller interface runs the game's pad code as Rageborn.
ColorPickerFrame = setmetatable({}, { __index = function(_, k) error("the game's colour wheel was touched: " .. tostring(k)) end })
OKAY, CANCEL = "Okay", "Cancel"
UISpecialFrames = { "ItemRefTooltip" }

-- The addon, loaded afresh. widget = false: a client that has no ColorSelect widget.
local function fresh(widget)
  local made = {}
  CreateFrame = function(kind, name, parent)
    if kind == "ColorSelect" and widget == false then error("Unknown frame type: ColorSelect") end
    local w = Stub.widget(); w.kind, w.name, w.parent = kind, name, parent
    made[#made + 1] = w
    return w
  end
  InCombatLockdown = function() return false end
  UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
  Minimap, GameTooltip = Stub.widget(), Stub.widget()
  SlashCmdList = {}
  UnitClass = function() return "Warrior", "WARRIOR" end
  C_Texture = { GetAtlasInfo = function() return {} end }
  local ns = Stub.load("Util.lua", {})
  for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "FxList.lua", "Styles.lua",
                      "Sounds.lua", "Engine.lua", "Alerts.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Trinkets.lua",
                      "ReadyData.lua", "Ready.lua", "Options.lua", "Minimap.lua", "Glow.lua", "Init.lua"}) do Stub.load(f, ns) end
  ns.Say = function() end
  ns.Ready.Line = function() end
  ns.Detect = setmetatable({ IsKnown = function() return true end, InCombat = function() return false end,
                             BuffsLeft = function() return {}, false end },
    { __index = function() return function() end end })
  RagebornDB = nil; ns.DB:Init("Bob-Realm")
  local t = { ns = ns, O = ns.Options, made = made }
  function t.named(name) local found; for _, w in ipairs(made) do if w.name == name then found = w end end; return found end
  function t.box() return t.named("RagebornWheel") end
  function t.kind(kind) for _, w in ipairs(made) do if w.kind == kind and w.parent == t.box() then return w end end end
  function t.button(label)
    for _, w in ipairs(made) do
      if w.parent == t.box() and w.kind == "Button" and w.text.calls.SetText[1] == label then return w end
    end
  end
  -- a swatch on a colour of its own: what it was set to, and how often it was cancelled
  function t.swatch(parent)
    local c, log = { r = 0.9, g = 0.8, b = 0.7 }, { sets = 0, cancels = 0 }
    local s = t.O.UI.Swatch(parent or Stub.widget(), 0, 0, "Colour", function() return c end, function(r, g, b, cancelled)
      c.r, c.g, c.b = r, g, b
      log.sets = log.sets + 1
      if cancelled then log.cancels = log.cancels + 1 end
    end)
    return s, c, log
  end
  function t.open(parent) local s, c, log = t.swatch(parent); s.scripts.OnClick(s); return c, log, s end
  -- the player turns the wheel to a colour
  function t.turn(r, g, b) local cs = t.kind("ColorSelect"); cs.scripts.OnColorSelect(cs, r, g, b) end
  function t.type(text)
    local hex = t.kind("EditBox")
    hex.GetText = function() return text end
    hex.scripts.OnTextChanged(hex, true)
  end
  return t
end
local function near(a, b) return math.abs(a - b) < 0.003 end

local T = fresh()

return {
{"no file of the addon names the game's colour wheel, but to say why it isn't used", function()
  for line in io.lines("Rageborn/Rageborn.toc") do
    local file = line:match("^([%w_]+%.lua)%s*$")
    if file then
      for code in io.lines("Rageborn/" .. file) do
        local live = code:gsub("%-%-.*$", "")
        assert(not live:find("ColorPickerFrame", 1, true), file .. ": " .. code)
      end
    end
  end end},
{"a swatch opens Rageborn's own wheel on the swatch's colour, and opening picks nothing", function()
  local c, log = T.open()
  local box = T.box(); assert(box and box.shown == true and box.parent == UIParent)
  local cs = T.kind("ColorSelect"); assert(cs and cs.calls.SetColorRGB[1] == 0.9 and cs.calls.SetColorRGB[3] == 0.7)
  local r, g, b = T.O.UI.Wheel:GetColorRGB(); assert(r == 0.9 and g == 0.8 and b == 0.7)
  -- the widget saying back the colour it was given (to within its rounding) is no pick
  T.turn(0.9, 0.8, 0.7); T.turn(0.9015, 0.7985, 0.7); assert(log.sets == 0 and c.r == 0.9)
  T.O.UI.Wheel:Hide() end},
{"turning the wheel sets the colour at once, and the hex box follows", function()
  local c, log = T.open()
  T.turn(0.2, 0.4, 0.6); assert(c.r == 0.2 and c.g == 0.4 and c.b == 0.6 and log.sets == 1 and log.cancels == 0)
  local r, g, b = T.O.UI.Wheel:GetColorRGB(); assert(r == 0.2 and g == 0.4 and b == 0.6)
  assert(T.kind("EditBox").calls.SetText[1] == "336699")
  -- back on the colour it opened with: a pick like any other, now that it has left it
  T.turn(0.9, 0.8, 0.7); assert(c.r == 0.9 and log.sets == 2)
  T.O.UI.Wheel:Hide() end},
{"Okay keeps the colour and closes; Cancel puts the first colour back and closes", function()
  local c, log = T.open()
  T.turn(0.2, 0.4, 0.6); local ok = assert(T.button(OKAY)); ok.scripts.OnClick(ok)
  assert(T.box().shown == false and c.r == 0.2 and log.cancels == 0)
  c, log = T.open()
  T.turn(0.2, 0.4, 0.6); local no = assert(T.button(CANCEL)); no.scripts.OnClick(no)
  assert(T.box().shown == false and c.r == 0.9 and c.b == 0.7 and log.cancels == 1)
  no.scripts.OnClick(no); assert(log.cancels == 1) end},      -- pressed again with nothing open: nothing
{"a click anywhere else cancels, as on the game's wheel; a click on the box does not", function()
  local c, log = T.open()
  local box = T.box(); assert(box.calls.RegisterEvent[1] == "GLOBAL_MOUSE_DOWN")
  T.turn(0.2, 0.4, 0.6)
  box.IsMouseOver = function() return true end
  box.scripts.OnEvent(box, "GLOBAL_MOUSE_DOWN"); assert(box.shown == true and c.r == 0.2)
  box.IsMouseOver = function() return false end
  box.scripts.OnEvent(box, "GLOBAL_MOUSE_DOWN"); assert(box.shown == false and c.r == 0.9 and log.cancels == 1)
  assert(box.calls.UnregisterEvent[1] == "GLOBAL_MOUSE_DOWN") end},
{"six hex digits typed pick that colour exactly; anything else is left alone", function()
  local c, log = T.open()
  T.type("3366C"); T.type("zzzzzz"); assert(log.sets == 0)
  T.type("3366cc"); assert(near(c.r, 0.2) and near(c.g, 0.4) and near(c.b, 0.8) and log.sets == 1)
  local cs = T.kind("ColorSelect"); assert(near(cs.calls.SetColorRGB[1], 0.2) and near(cs.calls.SetColorRGB[3], 0.8))
  -- the widget saying the typed colour back is no second pick
  T.turn(c.r, c.g, c.b); assert(log.sets == 1)
  T.O.UI.Wheel:Hide() end},
{"hidden by the addon it forgets its callbacks: no cancel, and a late turn sets nothing", function()
  local c, log = T.open()
  T.turn(0.2, 0.4, 0.6); T.O.UI.Wheel:Hide()
  assert(T.box().shown == false and c.r == 0.2 and log.cancels == 0 and not T.O.UI.Wheel:IsShown())
  T.turn(0.5, 0.5, 0.5); assert(c.r == 0.2 and log.sets == 1) end},
{"a second opening takes the wheel over: the first swatch hears nothing more", function()
  local c1, log1 = T.open()
  local c2, log2 = T.open()
  T.turn(0.2, 0.4, 0.6); assert(c1.r == 0.9 and log1.sets == 0 and c2.r == 0.2)
  T.O.UI.Wheel:Cancel(); assert(log1.cancels == 0 and log2.cancels == 1 and c2.r == 0.9) end},
{"what a swatch opened it with can be asked for, and is gone once it closes", function()
  local s = T.swatch()
  local token = {}
  s.onOpen = function() return token end
  s.scripts.OnClick(s); assert(T.O.UI.Wheel:GetExtraInfo() == token and T.O.UI.Wheel:IsShown())
  T.O.UI.Wheel:Cancel(); assert(T.O.UI.Wheel:GetExtraInfo() == nil) end},
{"Escape with the wheel up over the window cancels the wheel and leaves the window", function()
  T.O:Open()
  local win = T.named("RagebornOptions"); assert(win.shown == true)
  local c, log = T.open(); T.turn(0.2, 0.4, 0.6)
  win:Hide()                    -- as the game's Escape hides it
  assert(win.shown == true and T.box().shown == false and c.r == 0.9 and log.cancels == 1)
  win:Hide(); assert(win.shown == false) end},      -- Escape again: the window goes
{"the wheel is not on the game's Escape list: Escape reaches it through what it stands over", function()
  for _, name in ipairs(UISpecialFrames) do assert(name ~= "RagebornWheel") end end},
{"closing the window (/rb, the minimap button) takes the wheel with it and keeps the colour", function()
  T.O:Open()
  local win = T.named("RagebornOptions")
  local c, log = T.open(); T.turn(0.2, 0.4, 0.6)
  T.O:Close(); assert(win.shown == false and T.box().shown == false and c.r == 0.2 and log.cancels == 0) end},
{"a switched-off swatch opens nothing", function()
  local s = T.swatch(); s.Able(false)
  T.O.UI.Wheel:Hide(); s.scripts.OnClick(s); assert(not T.O.UI.Wheel:IsShown()) end},
{"a client without the wheel widget still gets the box: the hex box picks, Cancel puts back", function()
  local F = fresh(false)
  local c, log = F.open()
  assert(F.box() and F.box().shown == true and not F.kind("ColorSelect"))
  F.type("FF8000"); assert(c.r == 1 and near(c.g, 0.502) and c.b == 0 and log.sets == 1)
  local r = F.O.UI.Wheel:GetColorRGB(); assert(r == 1)
  F.O.UI.Wheel:Cancel(); assert(c.r == 0.9 and log.cancels == 1 and F.box().shown == false) end},
}

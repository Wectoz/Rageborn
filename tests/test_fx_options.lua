-- The alert page with the animated effects in the build: the Tint box of the button glow.
local made = {}
Stub.regions = {}
CreateFrame = function(kind, _, parent) local w = Stub.widget(); w.kind, w.parent = kind, parent; made[#made + 1] = w; return w end
InCombatLockdown = function() return false end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
ACCEPT, CANCEL = "Accept", "Cancel"
C_Texture = { GetAtlasInfo = function() return {} end }
local wheel         -- what the colour wheel was last opened with

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "FxList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Options.lua"}) do Stub.load(f, ns) end
ns.Say = function() end
ns.Detect = setmetatable({ IsKnown = function() return true end, InCombat = function() return false end },
  { __index = function() return function() end end })
local O, DB = ns.Options, ns.DB
-- a wheel that stands at one colour: wheel.swatchFunc() is a pick of it, wheel.cancelFunc() a cancel
O.UI.Wheel = { SetupColorPickerAndShow = function(_, info) wheel = info end,
               GetColorRGB = function() return 0.2, 0.4, 0.6 end,
               IsShown = function() return false end, Hide = function() end, Cancel = function() end }
RagebornDB = nil; DB:Init("Bob-Realm")

local shown = dofile("tests/layout.lua").shown
local function glowTab(key)
  O:Select("alert", key)
  for _, w in ipairs(made) do
    if shown(w) and rawget(w, "text") and w.text.calls.SetText[1] == "Button glow" then w.scripts.OnClick(); return end
  end
  error(key)
end
local function glowTint()
  local found
  for _, w in ipairs(made) do
    if shown(w) and rawget(w, "tick") and w.text.calls.SetText[1] == ns.L.OPT_TINT then found = w end
  end
  return found
end
local function glowSwatch()
  local found
  for _, w in ipairs(made) do if shown(w) and rawget(w, "onOpen") then found = w end end
  return found
end
-- the glow on the alert page's sample button, and the textures it drew
local function sampleGlow()
  for _, w in ipairs(made) do
    local parent = rawget(w, "parent")
    local size = parent and parent.kind == "Frame" and parent.calls.SetSize
    if size and size[1] == 36 and size[2] == 36 then return w end
  end
end

return {
{"the glow list offers the four plain styles and every effect by name", function()
  O:Open(); glowTab("execute")
  local labels = {}
  for _, k in ipairs(ns.Glow.STYLES) do labels[#labels + 1] = ns.L["GLOW_" .. k] end
  assert(#labels == 4 + #ns.FxList and labels[1] == "Proc loop" and labels[5] == ns.FxList[1].label)
  for _, l in ipairs(labels) do assert(not l:find("^GLOW_"), l) end end},
{"Tint shows for an effect only, and follows Glow being ticked", function()
  local e = DB:Alert("execute"); assert(e.glowStyle == "flames")
  glowTab("execute"); local tint = glowTint()
  assert(tint.shown == true and tint.on == true and tint.tick.calls.SetShown[1] == false)
  tint.scripts.OnClick(tint); assert(e.glowTint == true and tint.tick.calls.SetShown[1] == true)
  e.glow = false; O:Refresh(); assert(not glowTint() and tint.on == false)
  tint.scripts.OnClick(tint); assert(e.glowTint == true)                  -- hidden: a click does nothing
  e.glow, e.glowTint = true, false
  e.glowStyle = "ants"; O:Refresh(); assert(tint.shown == false)
  O:Select("alert", "enrage"); assert(tint.shown == false)               -- a buff has no button
  e.glowStyle = "flames" end},
{"picking a colour for an effect ticks Tint; Cancel on the wheel puts it back; a plain glow never ticks it", function()
  local e = DB:Alert("execute"); e.glowTint = false
  glowTab("execute"); local chip = glowSwatch()
  chip.scripts.OnClick(chip); wheel.swatchFunc()
  assert(e.glowTint == true and e.glowColor.g == 0.4)
  wheel.cancelFunc(); assert(e.glowTint == false and e.glowColor.g ~= 0.4)
  e.glowStyle = "pulse"; O:Refresh()
  chip.scripts.OnClick(chip); wheel.swatchFunc(); assert(e.glowTint == false and e.glowColor.g == 0.4)
  e.glowStyle = "flames" end},
{"Colour to all puts the colour on every button: an effect is tinted with it, a plain glow just takes it", function()
  local o, e, r = DB:Alert("overpower"), DB:Alert("execute"), DB:Alert("shieldWall")
  e.glowTint, e.glowStyle, r.glowStyle = false, "flames", "procLoop"
  o.glowColor.r, o.glowColor.g, o.glowColor.b = 0.1, 0.2, 0.9
  glowTab("overpower")
  local asked; O.Ask = function(_, _, fn) asked = fn end
  for _, w in ipairs(made) do
    if shown(w) and w.kind == "Button" and w.scripts.OnClick and rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1] == ns.L.OPT_GLOW_COLOUR_ALL then w.scripts.OnClick(w) end
  end
  assert(asked and e.glowTint == false); asked()
  assert(e.glowColor.b == 0.9 and e.glowTint == true and r.glowColor.b == 0.9 and r.glowTint == false)
  e.glowTint = false end},
{"Colour to all answered after the profile was switched writes nothing", function()
  local o = DB:Alert("overpower"); o.glowColor.r, o.glowColor.g, o.glowColor.b = 0.1, 0.2, 0.9
  glowTab("overpower")
  local asked; O.Ask = function(_, _, fn) asked = fn end
  for _, w in ipairs(made) do
    if shown(w) and w.kind == "Button" and w.scripts.OnClick and rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1] == ns.L.OPT_GLOW_COLOUR_ALL then w.scripts.OnClick(w) end
  end
  assert(asked and DB:Create("Other") and DB:Use("Other"))
  local before = DB:Alert("execute").glowColor.b; assert(before ~= 0.9)
  asked(); assert(DB:Alert("execute").glowColor.b == before and DB:Alert("execute").glowTint == false)
  -- back on the profile it was asked about, the answer counts
  DB:Use("Bob-Realm"); DB:Alert("execute").glowColor.b = 0.3; asked(); assert(DB:Alert("execute").glowColor.b == 0.9)
  DB:Alert("execute").glowTint = false end},
{"the colour wheel left open while another alert is chosen still colours the alert it was opened for", function()
  local e, o = DB:Alert("execute"), DB:Alert("overpower")
  e.glowStyle, e.glowTint, o.glowStyle, o.glowTint = "flames", false, "pulse", false
  e.glowColor.g, o.glowColor.g = 0.9, 0.8
  glowTab("execute"); local chip = glowSwatch()
  chip.scripts.OnClick(chip); glowTab("overpower"); wheel.swatchFunc()
  assert(e.glowColor.g == 0.4 and e.glowTint == true and o.glowColor.g == 0.8 and o.glowTint == false)
  wheel.cancelFunc(); assert(e.glowColor.g == 0.9 and e.glowTint == false and o.glowColor.g == 0.8)
  -- and after a switch of profile it does not reach into the new one
  chip.scripts.OnClick(chip); DB:Use("Other"); wheel.swatchFunc()
  assert(o.glowColor.g == 0.4 and DB:Alert("overpower").glowColor.g ~= 0.4)
  DB:Use("Bob-Realm"); o.glowStyle = "riposte" end},
{"the sample button plays the effect, in its own colours or tinted as the page says", function()
  local e = DB:Alert("execute"); e.glow, e.glowTint, e.glowStyle = true, false, "flames"
  glowTab("execute")
  local glow = sampleGlow(); assert(glow and glow.shown == true)
  local fx = ns.FxList[1]; assert(fx.key == "flames")
  assert(math.abs(glow.calls.SetSize[1] - 36 * fx.size) < 0.001)
  local tex
  for _, r in ipairs(Stub.regions) do
    if r.calls.SetTexture and r.calls.SetTexture[1] == "Interface\\AddOns\\Rageborn\\Media\\Fx\\flames" then tex = r end
  end
  assert(tex and tex.calls.SetDesaturated[1] == false and tex.calls.SetVertexColor[1] == 1)
  e.glowTint = true; O:Refresh(); assert(tex.calls.SetDesaturated[1] == true and tex.calls.SetVertexColor[1] == e.glowColor.r) end},
}

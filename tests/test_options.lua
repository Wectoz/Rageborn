-- Smoke test of the settings window: every page builds, every control can be used.
local made = {}
local shown = dofile("tests/layout.lua").shown
Stub.regions = {}       -- what frames made of themselves: textures, font strings
CreateFrame = function(kind, _, parent) local w = Stub.widget(); w.kind, w.parent = kind, parent; made[#made + 1] = w; return w end
InCombatLockdown = function() return false end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
local asked         -- the last question the window asked: { text, accept, fn }
ACCEPT, CANCEL = "Accept", "Cancel"
local wheel         -- what the colour wheel was last opened with

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Trinkets.lua", "ReadyData.lua", "Ready.lua", "Options.lua"}) do Stub.load(f, ns) end
ns.Say = function() end
ns.Ready.Line = function() end
local combat = false
ns.Detect = setmetatable({ IsKnown = function(id) return id ~= 871 end, InCombat = function() return combat end,
                           BuffsLeft = function() return {}, false end },
  { __index = function() return function() end end })
local O, DB = ns.Options, ns.DB
-- a wheel that stands at one colour: wheel.swatchFunc() is a pick of it, wheel.cancelFunc() a cancel
O.UI.Wheel = { SetupColorPickerAndShow = function(_, info) wheel = info end,
               GetColorRGB = function() return 0.2, 0.4, 0.6 end,
               IsShown = function() return false end, Hide = function() end, Cancel = function() end }
local realAsk = O.Ask
O.Ask = function(text, accept, fn) asked = { text = text, accept = accept, fn = fn }; return realAsk(text, accept, fn) end
RagebornDB = nil; DB:Init("Bob-Realm")

-- the status line under a page's controls ("Info: ..." / "Error: ..."): hush() forgets what the
-- pages said, said() is what one has said since
local function isStatus(r)
  local t = r.calls.SetText and r.calls.SetText[1]
  return type(t) == "string" and (t:find(ns.L.OPT_INFO, 1, true) == 1 or t:find(ns.L.OPT_ERROR, 1, true) == 1) and t or nil
end
local function hush() for _, r in ipairs(Stub.regions) do if isStatus(r) then r.calls.SetText = nil end end end
local function said() for _, r in ipairs(Stub.regions) do if shown(r) and isStatus(r) then return isStatus(r) end end end
-- opens dropdowns until one offers a row with this label, and picks it; returns the dropdown
local function pick(label)
  for _, d in ipairs(made) do
    if shown(d) and d.kind == "Button" and rawget(d, "w") and d.scripts.OnClick then
      d.scripts.OnClick(d)
      for _, r in ipairs(made) do
        if rawget(r, "item") and shown(r) and r.item.label == label then r.scripts.OnClick(r); return d end
      end
    end
  end
end
-- the tick box with this label
local function box(label)
  for _, w in ipairs(made) do
    if shown(w) and rawget(w, "tick") and w.text.calls.SetText[1] == label then return w end
  end
end
local function ticked(label) local t = box(label).tick.calls.SetShown; return t ~= nil and t[1] == true end
-- the scrolled list a frame is in
local function scrollerOf(w)
  while w and w.kind ~= "ScrollFrame" do w = rawget(w, "parent") end
  return w
end
-- the preview on the alert page's stage: the frame, and the world it stands in
local function stagePreview(key)
  for _, w in ipairs(made) do
    local a = rawget(w, "alert")
    if a and a.key == key and not a.fixedStyle and shown(w) then return w, rawget(w, "parent") end
  end
end
-- the glow on the alert page's sample button
local function sampleGlow()
  for _, w in ipairs(made) do
    local parent = rawget(w, "parent")
    local size = parent and parent.kind == "Frame" and parent.calls.SetSize
    if size and size[1] == 36 and size[2] == 36 then return w end
  end
end

-- presses every visible button whose label is this text
local function press(label)
  local n = 0
  for _, w in ipairs(made) do
    if shown(w) and w.kind == "Button" and w.scripts.OnClick and rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1] == label
       and not rawget(w, "answers") then        -- a page's button, not the question's Yes (it carries the same words)
      w.scripts.OnClick(w); n = n + 1
    end
  end
  return n
end

local function answer(label)
  for _, w in ipairs(made) do
    if rawget(w,"answers") and shown(w) and w.text.calls.SetText[1] == label then w.scripts.OnClick(); return end
  end
  error(label)
end

return {
{"every text the window uses exists", function()
  for line in io.lines("Rageborn/Options.lua") do
    for key in line:gmatch("L%.([A-Z][A-Z_a-zA-Z]+)") do assert(rawget(ns.L, key), key) end
  end
  for _, g in ipairs(ns.Data.GROUPS) do assert(rawget(ns.L, "GROUP_" .. g), g) end
  for _, d in ipairs(ns.Data.ALERTS) do assert(rawget(ns.L, "DESC_" .. d.key), d.key) end
  for _, k in ipairs({"procLoop", "ants", "pulse", "corners"}) do assert(rawget(ns.L, "GLOW_" .. k), k) end end},
{"the window opens on General and shows every page for every alert", function()
  O:Open(); O:Toggle(); O:Toggle()
  for _, d in ipairs(ns.Data.ALERTS) do
    O:Select("alert", d.key); O:Select("gallery", d.key)
  end
  O:Select("ready"); O:Select("macros"); O:Select("consumables"); O:Select("enchanting"); O:Select("profiles"); O:Select("nonsense"); O:Select("general") end},
{"the Raid ready page: its boxes write the profile, what belongs to an unticked box is greyed, and it says what is on you now", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("ready")
  local r, L = DB:Profile().ready, ns.L
  local function says(text)
    for _, w in ipairs(Stub.regions) do if w.calls.SetText and w.calls.SetText[1] == text then return true end end
  end
  assert(r.enabled == false and not ticked(L.READY_ENABLE) and box(L.READY_PARTY).on == false)
  assert(press(L.READY_ENABLE) == 1 and r.enabled == true and ticked(L.READY_ENABLE) and box(L.READY_PARTY).on == true)
  assert(press(L.READY_PARTY) == 1 and r.party == true)
  assert(says("Flask missing") and says("Elixirs missing") and says("Food: can't tell right now"))  -- this client has no name for Well Fed
  local named = ns.U.SpellName; ns.U.SpellName = function(id) return id == ns.ReadyData.WELL_FED and "Well Fed" or named(id) end
  press(L.READY_PARTY); press(L.READY_PARTY); assert(says("Food missing")); ns.U.SpellName = named
  assert(press(L.READY_KIND_flask) == 1 and r.flask == false and says(L.READY_OFF:format(L.READY_KIND_flask)))
  assert(box(L.READY_MAIN_HAND).on == true and press(L.READY_KIND_weapon) == 1 and r.weapon == false and box(L.READY_MAIN_HAND).on == false)
  press(L.READY_MAIN_HAND); assert(r.mainHand == true)          -- greyed: a click changes nothing
  -- the lines follow you: on an event, and a second later with no event at all; not in a fight
  local watch
  for _, w in ipairs(made) do if w.scripts.OnEvent and w.scripts.OnUpdate and w.calls.RegisterUnitEvent then watch = w end end
  assert(watch, "the page's watcher")
  local buffs = {}
  ns.Detect.BuffsLeft = function(ids) local t = {}; for _, id in ipairs(ids) do t[id] = buffs[id] end; return t, false end
  buffs[17626] = 400; watch.scripts.OnEvent(watch, "UNIT_AURA", "player"); assert(says("Flask: 6 min left") or r.flask == false)
  r.flask = true; watch.scripts.OnEvent(watch, "BAG_UPDATE_DELAYED"); assert(says("Flask: 6 min left"))
  buffs[17626] = 200; Stub.now = Stub.now + 2; watch.scripts.OnUpdate(watch); assert(says("Flask: 3 min left"))
  buffs[17626] = 100; watch.scripts.OnUpdate(watch); assert(says("Flask: 3 min left"))       -- once a second, not every frame
  combat = true; Stub.now = Stub.now + 2; watch.scripts.OnUpdate(watch); assert(says("Flask: 3 min left"))
  combat = false; watch.scripts.OnEvent(watch, "PLAYER_REGEN_ENABLED"); assert(says("Flask: 1 min left"))
  r.flask = false; ns.Detect.BuffsLeft = function() return {}, false end
  local told = 0
  local changed = ns.Ready.Changed; ns.Ready.Changed = function() told = told + 1 end
  assert(pick("3") and r.elixirs == 3 and told == 1)            -- a warning that stands hears of a changed setting
  press(L.READY_KIND_food); assert(told == 2); ns.Ready.Changed = changed
  local shown = 0
  local was = ns.Ready.Test; ns.Ready.Test = function() shown = shown + 1 end
  assert(press(L.READY_TEST) == 1 and shown == 1); ns.Ready.Test = was end},
{"the macros page lists every macro, names the spells not learned, and Create reports instead of failing", function()
  O:Select("macros"); press(ns.L.MACRO_ALL)
  local M = ns.Macros
  assert(#M.Available(ns.Detect.IsKnown, nil, true) > #M.Available(ns.Detect.IsKnown))     -- spell 871 is unknown in this test
  local named = 0
  for _, w in ipairs(Stub.regions) do
    local said = w.calls.SetText and w.calls.SetText[1]
    if type(said) == "string" and said:find(ns.L.MACRO_UNLEARNED:format(M.SpellName("shieldWall")), 1, true) then named = named + 1 end
  end
  assert(named == 3, named)             -- RB Shield Wall, RB Big Cooldown, RB Last Stand
  assert(press(ns.L.MACRO_CREATE) == #M.Available(ns.Detect.IsKnown, nil, true)) end},
{"Only spells I know, on the macros page: just the macros the character can use; one tick box in the rail", function()
  O:Select("macros"); press(ns.L.MACRO_ALL)
  assert(not ticked(ns.L.OPT_KNOWN_ONLY))
  local boxes = 0
  for _, w in ipairs(made) do
    if rawget(w, "tick") and w.text.calls.SetText[1] == ns.L.OPT_KNOWN_ONLY then boxes = boxes + 1 end
  end
  assert(boxes == 1, boxes)
  local told, refresh = 0, ns.Mover.Refresh        -- the mover hears of it, for its handles
  ns.Mover.Refresh = function(...) told = told + 1; return refresh(...) end
  box(ns.L.OPT_KNOWN_ONLY).scripts.OnClick()
  ns.Mover.Refresh = refresh
  assert(DB:Profile().knownOnly == true and ticked(ns.L.OPT_KNOWN_ONLY) and told == 1)
  local shown = 0
  for _, w in ipairs(made) do
    if w.kind == "Button" and w.shown and rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1] == ns.L.MACRO_CREATE
       and rawget(w.parent, "box") and w.parent.shown then shown = shown + 1 end
  end
  assert(shown == #ns.Macros.Available(ns.Detect.IsKnown), shown)
  box(ns.L.OPT_KNOWN_ONLY).scripts.OnClick(); assert(DB:Profile().knownOnly == false) end},
{"an alert for a spell not learned is listed greyed and has its page, which says so; Only spells I know takes it away", function()
  local function row(key)
    for _, w in ipairs(made) do if rawget(w, "page") == "alert" and w.key == key then return w end end
  end
  local function kicker()
    for _, w in ipairs(Stub.regions) do
      local said = w.calls.SetText and w.calls.SetText[1]
      if shown(w) and type(said) == "string" and said:find("  /  " .. ns.L.OPT_ALERT:upper(), 1, true) then return said end
    end
  end
  O:Select("alert", "shieldWall")     -- spell 871 is unknown in this test
  local wall, over = row("shieldWall"), row("overpower")
  assert(wall.shown and wall.icon.calls.SetDesaturated[1] == true and over.icon.calls.SetDesaturated[1] == false)
  assert(wall.name.calls.SetTextColor[1] ~= over.name.calls.SetTextColor[1])
  assert(kicker():find(ns.L.OPT_UNLEARNED:upper(), 1, true), kicker())
  press(ns.L.OPT_ENABLED)
  box(ns.L.OPT_KNOWN_ONLY).scripts.OnClick()        -- on the alert's own page: the list moves to its first alert
  assert(not wall.shown and over.shown and not kicker():find(ns.L.OPT_UNLEARNED:upper(), 1, true), kicker())
  O:Select("alert", "shieldWall"); assert(not kicker():find(ns.L.OPT_UNLEARNED:upper(), 1, true))    -- can't be selected now
  box(ns.L.OPT_KNOWN_ONLY).scripts.OnClick(); assert(wall.shown)
  O:Select("alert", "overpower"); press(ns.L.OPT_ENABLED)
  O:Select("gallery", "shieldWall"); press(ns.L.OPT_KNOWN_ONLY)
  local targets
  for _, w in ipairs(made) do
    if shown(w) and rawget(w, "w") then w.scripts.OnClick(); targets = w end
  end
  local found = false
  for _, w in ipairs(made) do
    if shown(w) and rawget(w, "item") then
      assert(w.item.key ~= "shieldWall")
      if w.item.key == "overpower" and w.chosen.shown then found = true end
    end
  end
  assert(found); targets.scripts.OnClick(); press(ns.L.OPT_KNOWN_ONLY) end},
{"every control on every page survives being used", function()
  for _, d in ipairs({"overpower", "battleShout", "lowHealth", "sunder"}) do
    O:Select("alert", d)
    for _, w in ipairs(made) do
      if w.scripts.OnClick and w.kind == "Button" then
        local label = rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1]
        if not rawget(w, "closes") then w.scripts.OnClick(w) end      -- everything but close
      end
      if w.scripts.OnValueChanged then w.scripts.OnValueChanged(w, 75) end
      if w.scripts.OnEnter then w.scripts.OnEnter(w); w.scripts.OnLeave(w) end
      if w.scripts.OnMouseWheel then w.scripts.OnMouseWheel(w, -1) end
    end
    if asked then asked.fn(); asked = nil end
  end end},
{"a slider writes its setting in the stored unit", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  local function slide(caption, value)
    for _, r in ipairs(Stub.regions) do
      if shown(r) and r.calls.SetText and r.calls.SetText[1] == caption and rawget(r.parent, "slider") then
        local slider = r.parent.slider
        slider.scripts.OnValueChanged(slider, value)
        return slider
      end
    end
    error(caption)
  end
  O:Select("general"); slide("Size of all alerts", 150)
  O:Select("alert", "overpower"); slide("Alert size", 150)
  press("Appearance"); slide("Opacity", 71)
  assert(DB:Alert("overpower").size == 1.5 and DB:Alert("overpower").opacity == 0.71)
  assert(DB:Profile().scale == 1.5)
  press("Button glow"); slide("Glow opacity", 60); assert(DB:Alert("overpower").glowOpacity == 0.6)
  for key, range in pairs({ battleShout={1,15}, lowHealth={10,60}, demoPull={2,6}, clapPull={2,6}, sunder={1,15}, rageDump={30,100} }) do
    O:Select("alert", key)
    local slider = slide(ns.L["OPT_THRESHOLD_" .. key], range[2])
    local bounds = slider.calls.SetMinMaxValues
    assert(bounds[1] == range[1] and bounds[2] == range[2] and slider.calls.SetValueStep[1] == 1)
    assert(DB:Alert(key).threshold == range[2]); press("Appearance"); assert(not box("Pulse"))
  end end},
{"picking a colour on the wheel tints painted art; cancelling puts it back", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  local o = DB:Alert("overpower"); o.style = "paint:legacy_overpower_side1"; O:Select("alert", "overpower")
  assert(ns.Styles.Get(o.style).family == "painted" and o.tintPainted == false and o.recolor == true)
  press("Appearance")
  for _, w in ipairs(made) do
    local size = w.calls.SetSize
    if shown(w) and w.kind == "Button" and rawget(w, "onOpen") and size and size[1] == 80 and size[2] == 26 then w.scripts.OnClick(w); break end
  end
  wheel.swatchFunc(); assert(o.tintPainted == true and o.colors.painted.r == 0.2 and o.colors.painted.b == 0.6)
  assert(o.recolor == true and o.colors.game.g == 0.75 and o.colors.sigil.g == 0.66)      -- the game piece and the sigil: as they were
  wheel.cancelFunc(); assert(o.tintPainted == false and o.colors.painted.g == 0.66) end},
{"the window keeps its place on screen at any size, and takes its fonts from the profile", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  local win, bar
  for _, w in ipairs(made) do
    if not win and w.calls.SetSize and w.calls.SetSize[1] == 860 then win = w end
    if win and not bar and w.scripts.OnDragStop then bar = w end     -- the title bar is made right after the window
  end
  local window = DB:Profile().window
  window.scale, window.textFont = 0.5, "morpheus"
  win.GetCenter = function() return 500, 300 end; UIParent.GetCenter = function() return 400, 300 end
  bar.scripts.OnDragStop(); assert(window.x == -150 and window.y == -150, window.x)
  O:Open()
  assert(win.calls.SetScale[1] == 0.5 and win.calls.SetPoint[4] == -300 and win.calls.SetPoint[5] == -300)
  local fonts = {}
  for _, w in ipairs(made) do if w.calls.SetFont then fonts[w.calls.SetFont[1]] = true end end
  assert(fonts["Fonts\\MORPHEUS.TTF"] and not fonts["Fonts\\ARIALN.TTF"])   -- text boxes already made were re-lettered
  win.GetCenter, UIParent.GetCenter = nil, nil; RagebornDB = nil; DB:Init("Bob-Realm") end},
{"a group and an alert may share a key: both keep their own place in the left list", function()
  assert(ns.Data.BY_KEY.lowHealth and ns.Data.BY_KEY.lowHealth.group == "lowHealth")
  O:Open(); O:Select("alert", "lowHealth")      -- used to hand the group's heading to the alert's row
  local heads = 0
  for line in io.lines("Rageborn/Options.lua") do if line:find("railHeads[group] = ", 1, true) then heads = heads + 1 end end
  assert(heads == 1) end},
{"profiles: nothing changes in combat", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Select("profiles")
  combat = true; assert(press(ns.L.OPT_PROFILE_NEW) == 1); combat = false
  assert(#DB:List() == 1) end},
{"profiles: New starts from the preset, Apply asks first, Export and Import pass the text on", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Select("profiles")
  -- the page's three text boxes, told apart by how they were set up; a test types by answering GetText
  local name, out, paste
  for _, w in ipairs(made) do
    if w.kind == "EditBox" and w.calls.SetMaxLetters and not w.calls.SetMultiLine then
      if w.calls.SetMaxLetters[1] == 40 then name = w elseif w.scripts.OnTextChanged then out = w else paste = w end
    end
  end
  assert(name and out and paste)
  name.GetText = function() return "Prot" end; assert(pick(ns.L.PRESET_prot) and press(ns.L.OPT_PROFILE_NEW) == 1)
  local alerts = RagebornDB.profiles.Prot.alerts; assert(alerts.revenge.enabled == true and alerts.overpower.enabled == false)
  assert(pick(ns.L.PRESET_standard))
  name.GetText = function() return "Tank" end
  assert(press(ns.L.OPT_PROFILE_NEW) == 1 and RagebornDB.profiles.Tank.alerts.overpower.enabled == true)   -- Standard
  DB:Profile().alerts.overpower.size = 1.5; asked = nil
  assert(press(ns.L.OPT_PROFILE_APPLY) == 1 and asked and asked.text:find("Standard", 1, true)); asked = nil
  assert(press(ns.L.OPT_PROFILE_EXPORT) == 1); local text = out.calls.SetText[1]
  assert(text == DB:Export("Tank")); out.scripts.OnTextChanged(out, true); out.scripts.OnMouseUp(out)
  name.GetText = function() return "Pasted" end; paste.GetText = function() return "nonsense" end
  assert(press(ns.L.OPT_PROFILE_IMPORT) == 1 and RagebornDB.profiles.Pasted == nil)
  paste.GetText = function() return text end; combat = true; press(ns.L.OPT_PROFILE_IMPORT); combat = false
  assert(RagebornDB.profiles.Pasted == nil)
  assert(press(ns.L.OPT_PROFILE_IMPORT) == 1 and RagebornDB.profiles.Pasted.alerts.overpower.enabled == true)
  assert(DB:Current() == "Bob-Realm"); name.GetText, paste.GetText = nil, nil end},
{"profiles: Import names the profile, clears the box, makes it the one to manage and asks whether to use it", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); DB:ApplyPreset("prot"); DB:Alert("revenge").size = 1.5
  local text = DB:Export(); O:Select("profiles")
  local name, out, paste
  for _, w in ipairs(made) do
    if w.kind == "EditBox" and w.calls.SetMaxLetters and not w.calls.SetMultiLine then
      if w.calls.SetMaxLetters[1] == 40 then name = w elseif w.scripts.OnTextChanged then out = w else paste = w end
    end
  end
  -- the boxes as the player has them: the paste box keeps its text until the page clears it
  local typed, pasted = "  ", "hello"
  name.GetText = function() return typed end; paste.GetText = function() return pasted end
  paste.SetText = function(_, t) pasted = t end
  local function import() hush(); asked = nil; assert(press(ns.L.OPT_PROFILE_IMPORT) == 1) end
  import(); assert(#DB:List() == 1 and asked == nil and pasted == "hello")      -- not a profile: nothing made, asked or cleared
  assert(said() == ns.L.OPT_ERROR .. " " .. ns.L.ERR_IMPORT)
  -- no name typed: "Imported"
  pasted = text; import(); assert(RagebornDB.profiles.Imported.alerts.revenge.size == 1.5 and pasted == "")
  assert(said() == ns.L.OPT_INFO .. " " .. ns.L.OPT_PROFILE_IMPORTED:format("Imported"))
  assert(asked and asked.text == ns.L.OPT_PROFILE_IMPORT_USE_ASK:format("Imported") and DB:Current() == "Bob-Realm")     -- asked, not answered
  assert(asked.accept == ns.L.OPT_PROFILE_IMPORT_USE)
  -- it is the profile to manage now: Export writes it, and says how long the text is
  hush(); assert(press(ns.L.OPT_PROFILE_EXPORT) == 1 and out.calls.SetText[1] == DB:Export("Imported"))
  assert(said() == ns.L.OPT_INFO .. " " .. ns.L.OPT_PROFILE_EXPORTED:format(#DB:Export("Imported")))
  -- again: numbered. A name left in the Name box from before (it is out of sight) and already used: numbered too
  pasted = text; import(); assert(RagebornDB.profiles["Imported 2"] ~= nil and asked.text:find("'Imported 2'", 1, true))
  typed = " Bob-Realm "; pasted = text; import()
  assert(RagebornDB.profiles["Bob-Realm 2"] ~= nil and asked.text:find("'Bob-Realm 2'", 1, true) and #DB:List() == 4)
  -- a free name typed is the name; the question comes all the same
  typed = "Friend"; pasted = text; import(); assert(RagebornDB.profiles.Friend ~= nil and asked.text:find("'Friend'", 1, true))
  -- answered in combat: nothing changes (the game closes the box; a later import asks again)
  combat = true; hush(); asked.fn(); combat = false
  assert(DB:Current() == "Bob-Realm" and said() == ns.L.OPT_ERROR .. " " .. ns.L.ERR_IN_COMBAT)
  typed = ""; pasted = text; import(); assert(asked.text:find("'Imported 3'", 1, true))
  asked.fn(); assert(DB:Current() == "Imported 3" and DB:Alert("revenge").size == 1.5)
  -- answered after the name went to another profile: not that one
  DB:Use("Bob-Realm"); pasted = text; import(); local question = asked; assert(question.text:find("'Imported 4'", 1, true))
  assert(DB:Rename("Imported 4", "Kept") == true and DB:Create("Imported 4") == true)
  hush(); question.fn(); assert(DB:Current() == "Bob-Realm" and said() == ns.L.OPT_ERROR .. " " .. ns.L.ERR_NO_PROFILE)
  -- answered after it was deleted: nothing
  pasted = text; import(); question = asked; assert(DB:Delete("Imported 5") == true)
  hush(); question.fn(); assert(DB:Current() == "Bob-Realm" and said() == ns.L.OPT_ERROR .. " " .. ns.L.ERR_NO_PROFILE)
  name.GetText, paste.GetText, paste.SetText = nil, nil, nil; asked = nil end},
{"profiles: Export warns when the text is longer than a Discord message, and says so when the profile is gone", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Select("profiles")
  local out, paste
  for _, w in ipairs(made) do
    if w.kind == "EditBox" and w.calls.SetMaxLetters and not w.calls.SetMultiLine and w.calls.SetMaxLetters[1] ~= 40 then
      if w.scripts.OnTextChanged then out = w else paste = w end
    end
  end
  local function export() hush(); assert(press(ns.L.OPT_PROFILE_EXPORT) == 1) end
  for _, a in pairs(DB:Profile().alerts) do a.glowColor, a.glowOpacity, a.x = { r = 0.25, g = 0.5, b = 0.75 }, 0.5, a.x + 3 end
  local text = DB:Export(); assert(#text > 2000)
  export(); assert(out.calls.SetText[1] == text and said() == ns.L.OPT_INFO .. " " .. ns.L.OPT_PROFILE_EXPORTED_LONG:format(#text))
  assert(said():find(tostring(#text), 1, true) and said():find("Discord", 1, true))
  -- the profile to manage went away behind the page's back (it is the one last imported)
  paste.GetText = function() return "RB1:()" end; assert(press(ns.L.OPT_PROFILE_IMPORT) == 1 and RagebornDB.profiles.Imported)
  RagebornDB.profiles.Imported = nil
  export(); assert(out.calls.SetText[1] == "" and said() == ns.L.OPT_ERROR .. " " .. ns.L.ERR_NO_PROFILE)
  paste.GetText = nil; asked = nil; RagebornDB = nil; DB:Init("Bob-Realm") end},
{"the wheel over anything in a scrolled list moves the list", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  O:Select("gallery", "overpower"); O:Select("macros"); O:Select("consumables"); O:Select("enchanting"); O:Select("profiles")
  local function moves(w, what)
    local sf = scrollerOf(w); assert(sf and w.scripts.OnMouseWheel and w.calls.EnableMouseWheel[1] == true, what)
    local at = sf.pos; w.scripts.OnMouseWheel(w, -1); local down = sf.pos
    w.scripts.OnMouseWheel(w, 1)
    assert(down ~= at or sf.pos ~= down, what)       -- down, or up when it was at the foot already
  end
  local seen = {}
  for _, w in ipairs(made) do
    local what = rawget(w, "page") == "alert" and w.shown and "rail row" or rawget(w, "stage") and w.shown and "gallery tile"
      or rawget(w, "mats") and w.shown and "consumable row" or rawget(w, "itemID") and rawget(rawget(w, "parent"), "mats") and "material"
      or w.kind == "EditBox" and scrollerOf(w) and (w.calls.SetMultiLine and "macro text" or "profile text box")
      or w.kind == "Button" and rawget(w, "w") and scrollerOf(w) and "profile dropdown"
    if what and not seen[what] then seen[what] = true; moves(w, what) end
  end
  for _, what in ipairs({"rail row", "gallery tile", "consumable row", "material", "macro text", "profile text box", "profile dropdown"}) do
    assert(seen[what], what)
  end
  -- the scrolled area itself too, where nothing is under the mouse
  for _, w in ipairs(made) do
    if w.kind == "ScrollFrame" then assert(w.scripts.OnMouseWheel and w.calls.SetScrollChild[1].scripts.OnMouseWheel) end
  end end},
{"titles are in Morpheus unless the player chose a font: an old profile's Friz Quadrata is converted once", function()
  RagebornDB = nil; DB:Init("Bob-Realm")
  local window = DB:Profile().window
  assert(window.headFont == "friz" and window.fontsV == nil)        -- what Database.lua gives a profile
  O:Open(); assert(window.headFont == "morpheus" and window.textFont == "arial" and window.fontsV == 2)
  local titles, texts = 0, 0
  for _, w in ipairs(Stub.regions) do           -- font strings
    local font = w.calls.SetFont and w.calls.SetFont[1]
    if font == "Fonts\\MORPHEUS.TTF" then titles = titles + 1 elseif font == "Fonts\\ARIALN.TTF" then texts = texts + 1 end
  end
  assert(titles > 3 and texts > 10 * titles, titles)          -- the window's name, page titles, macro names; no more
  O:Select("general"); press("More settings")
  assert(pick(ns.L.FONT_friz) and window.headFont == "friz")  -- picked on purpose: kept
  O:Toggle(); O:Open(); assert(window.headFont == "friz")
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"Position shows only for a design that can be placed, and writes the alert's place", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("alert", "overpower")
  local o = DB:Alert("overpower"); local design = ns.Styles.Get(ns.Styles.Resolve(o.style))
  local had = design.canPlace; design.canPlace = nil
  press("Appearance"); assert(not pick(ns.L.OPT_PLACE_auto))
  design.canPlace = true; O:Refresh(); local d = assert(pick(ns.L.OPT_PLACE_auto))
  assert(pick(ns.L.OPT_PLACE_top) == d and o.place == "top")
  assert(pick(ns.L.OPT_PLACE_sides) == d and o.place == "sides")
  o.place = nil; O:Refresh(); assert(pick(ns.L.OPT_PLACE_auto) == d and o.place == "auto")   -- nothing saved reads as designed
  design.canPlace = had end},
{"icon and timer on every alert: General writes the profile, the alert's own boxes show ticked and grey", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("alert", "overpower")
  local o, L = DB:Alert("overpower"), ns.L
  o.showIcon, o.showTimer = false, false; press("Appearance")
  assert(not ticked(L.OPT_ICON) and not ticked(L.OPT_TIMER) and box(L.OPT_ICON).on and box(L.OPT_TIMER).on)
  O:Select("general"); press("More settings"); assert(not ticked(L.OPT_ICON_ALL) and not ticked(L.OPT_TIMER_ALL))
  assert(press(L.OPT_ICON_ALL) == 1 and DB:Profile().iconAll == true and not DB:Profile().timerAll and ticked(L.OPT_ICON_ALL))
  O:Select("alert", "overpower")
  press("Appearance"); assert(ticked(L.OPT_ICON) and box(L.OPT_ICON).on == false and not ticked(L.OPT_TIMER) and box(L.OPT_TIMER).on)
  press(L.OPT_ICON); assert(o.showIcon == false)              -- greyed: a click changes nothing
  assert(press(L.OPT_TIMER) == 1 and o.showTimer == true)
  O:Select("general"); press("More settings")
  assert(press(L.OPT_TIMER_ALL) == 1 and DB:Profile().timerAll == true and press(L.OPT_ICON_ALL) == 1 and DB:Profile().iconAll == false)
  O:Select("alert","overpower"); press("Appearance"); assert(not ticked(L.OPT_ICON) and box(L.OPT_ICON).on and ticked(L.OPT_TIMER) and box(L.OPT_TIMER).on == false)
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"one alert's glow colour or opacity goes onto every alert, each by its own button", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("alert", "overpower")
  local o, e = DB:Alert("overpower"), DB:Alert("execute"); o.glowOpacity = 0.4
  press("Button glow"); assert(press(ns.L.OPT_GLOW_OPACITY_ALL) == 1 and e.glowOpacity == 0.65)            -- asked first: nothing yet
  asked.fn(); assert(e.glowOpacity == 0.4 and e.glowColor.g == 0.66)             -- colours stay
  o.glowColor.g = 0.5; assert(press(ns.L.OPT_GLOW_COLOUR_ALL) == 1 and e.glowColor.g == 0.66)
  asked.fn(); assert(e.glowColor.g == 0.5 and e.glowColor ~= o.glowColor)
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"the sample button carries the real glow while Glow is ticked and the page is on show", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  local o = DB:Alert("overpower"); o.glow, o.glowStyle = true, "pulse"
  O:Select("alert", "overpower")
  press("Button glow"); local glow = sampleGlow(); assert(glow and glow.shown == true)
  assert(glow.calls.SetSize[1] == 45 and glow.calls.SetFrameLevel)     -- Glow.lua's own frame: "pulse" is 1.25 of 36
  o.glow = false; O:Refresh(); assert(glow.shown == false)
  o.glow = true; O:Refresh(); assert(glow.shown == true)
  O:Select("general"); assert(glow.shown == false)             -- the page went: nothing animates unseen
  O:Select("alert", "overpower"); assert(not glow.shown); press("Button glow"); assert(glow.shown == true)
  O:Select("alert", "enrage"); assert(glow.shown == false)   -- a buff has no button to light
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"the stage shows the design whole at any size and spread, and a full-screen design as the screen", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("alert", "overpower")
  local o = DB:Alert("overpower"); assert(ns.Styles.Get(o.style).sides)
  local frame, world = stagePreview("overpower")
  local function reach() return world.calls.SetScale[1] * frame.calls.SetScale[1] * (150 * o.spread + 64) end
  local near = world.calls.SetScale[1]
  assert(near > 0.6 and frame.calls.SetScale[1] == 0.9 and reach() <= 150.01, near)      -- was 0.3 in a 198 px box
  o.size, o.spread = 2, 2; O:Refresh(); assert(frame.calls.SetScale[1] == 2 and reach() <= 150.01 and reach() > 149)
  o.size, o.spread = 0.5, 0.5; O:Refresh(); assert(world.calls.SetScale[1] == near)   -- never closer than at the defaults
  DB:Profile().scale = 2; O:Refresh(); assert(frame.calls.SetScale[1] == 1)            -- the profile's scale counts too
  DB:Alert("lowHealth").style = "vignette"; O:Select("alert", "lowHealth")
  frame, world = stagePreview("lowHealth")
  local z = world.calls.SetScale[1]
  assert(math.abs(frame.calls.SetSize[1] * z - 300) < 0.01 and math.abs(frame.calls.SetSize[2] * z - 276) < 0.01)
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"a stage shows the forest scene unstretched and the warrior figure, from textures the game can read", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("alert", "overpower")
  local frame, world = stagePreview("overpower")
  local st = rawget(world, "parent")
  local scene, figure = rawget(st, "scene"), rawget(st, "figure")
  assert(scene.calls.SetTexture[1]:match("Textures\\stage$") and figure.calls.SetTexture[1]:match("Textures\\figure$"))
  assert(figure.calls.SetPoint[2] == world and scene.calls.SetAllPoints[1] == st)   -- the figure zooms with the design, the scene does not
  local c = scene.calls.SetTexCoord                               -- 300 x 276: the middle 92 % of the square scene's height
  assert(c[1] == 0 and c[2] == 1 and math.abs(c[3] - 0.04) < 1e-9 and math.abs(c[4] - 0.96) < 1e-9)
  local s = figure.calls.SetSize; assert(math.abs(s[1] / s[2] - 128 / 189) < 0.01)   -- drawn at the picture's own shape
  for name, size in pairs({ stage = { 256, 256 }, figure = { 128, 256 } }) do
    local f = assert(io.open("Rageborn/Media/Textures/" .. name .. ".tga", "rb"), name .. " missing")
    local d = f:read(18); local len = f:seek("end"); f:close()
    local w, h = d:byte(13) + d:byte(14) * 256, d:byte(15) + d:byte(16) * 256
    assert(d:byte(3) == 2 and d:byte(17) == 32 and w == size[1] and h == size[2] and len == 18 + w * h * 4, name)
  end
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"gallery tiles are 190 wide, three to a row, each on a stage of its own; the current design is marked", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("gallery", "overpower")
  local tiles, xs = {}, {}
  local was = DB:Alert("overpower").style
  for _, w in ipairs(made) do
    if rawget(w, "stage") and w.shown then
      tiles[#tiles + 1] = w; xs[w.calls.SetPoint[4]] = true
      assert(w.calls.SetSize[1] == 190 and w.calls.SetSize[2] == 214, w.calls.SetSize[2])
      assert(rawget(w.preview, "parent") == w.stage.world)
      assert(w.stage.world.calls.SetScale[1] > 0.4 or w.style.key == "vignette")   -- was 0.26; the screen's edges show the whole screen
    end
  end
  assert(#tiles > 3 and xs[0] and xs[218] and xs[436])
  local n = 0; for _ in pairs(xs) do n = n + 1 end; assert(n == 3)
  local other; for _, t in ipairs(tiles) do if not t.current then other = t end end
  other.scripts.OnClick(other); assert(DB:Alert("overpower").style == was)      -- from the rail: a library, a click changes nothing
  O:Select("gallery", "overpower", true)                                       -- from the alert's "Browse designs": a click picks
  other.scripts.OnClick(other); assert(DB:Alert("overpower").style == other.style.key and other.current)
  local marked = 0; for _, t in ipairs(tiles) do if t.current then marked = marked + 1 end end; assert(marked == 1)
  O:Select("gallery", "overpower")
  for _, c in ipairs(ns.Styles.CATEGORIES) do assert(press(ns.L["OPT_CAT_" .. c]) == 1, c) end
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"the gallery has a menu per category; Sigilism lists the alert's own piece first and picking it shows on the alert's page", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); DB:Alert("execute").style = "gameArt"; O:Select("gallery", "execute", true)
  for _, p in ipairs(ns.SIGIL) do assert(ns.Data.BY_KEY[p.alert], p.alert) end          -- each made for an alert there is
  local function shownTiles()
    local list = {}
    for _, w in ipairs(made) do if rawget(w, "stage") and w.shown then list[#list + 1] = w end end
    return list
  end
  for _, t in ipairs(shownTiles()) do assert(t.style.category == "game", t.style.key) end   -- opens on its current design's menu
  assert(press(ns.L.OPT_CAT_sigil) == 1)
  local tiles = shownTiles(); assert(#tiles == #ns.SIGIL)
  local own, top = nil, math.huge
  for _, t in ipairs(tiles) do
    assert(t.style.family == "sigil", t.style.key)
    local y = -t.calls.SetPoint[5]; if t.style.key == "sigil:execute" then own = y end; top = math.min(top, y)
  end
  assert(own == top and own == 22)                                                       -- under the first heading, alone in its row
  for _, t in ipairs(tiles) do if t.style.key ~= "sigil:execute" then assert(-t.calls.SetPoint[5] > own + 214, t.style.key) end end
  for _, t in ipairs(tiles) do if t.style.key == "sigil:execute" then t.scripts.OnClick(t) end end
  assert(DB:Alert("execute").style == "sigil:execute")
  local named
  for _, w in ipairs(Stub.regions) do
    local text = w.calls.SetText and w.calls.SetText[1]
    if type(text) == "string" and text == "Execute  (" .. ns.L.OPT_CAT_sigil .. ")" then named = true end
  end
  assert(named)
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"the Rend macro leaves Berserker Stance only, and its text says it stays in Defensive Stance", function()
  assert(ns.Macros.BY_KEY.rendAny.body:find("/cast [stance:3] Battle Stance; Rend", 1, true))
  assert(ns.L.MACRO_rendAny:find("Defensive Stance", 1, true) and not ns.L.MACRO_rendAny:find("any stance", 1, true)) end},
{"the alert page says so when a setting can't be seen or heard: sounds off, a tint the same as the design's own", function()
  RagebornDB = nil; DB:Init("Bob-Realm")
  local function says(text)
    for _, r in ipairs(Stub.regions) do
      local t = r.calls.SetText
      if shown(r) and t and type(t[1]) == "string" and t[1]:find(text, 1, true) then return true end
    end
    return false
  end
  local L = ns.L
  local o = DB:Alert("overpower"); O:Open(); O:Select("alert", "overpower")
  assert(DB:Profile().sounds == false and not says(L.OPT_SOUND_MUTED))
  o.sound = "bell"; O:Select("alert", "overpower"); assert(says(L.OPT_SOUND_MUTED))       -- picked, but every sound is off
  DB:Profile().sounds = true; O:Select("alert", "overpower"); assert(not says(L.OPT_SOUND_MUTED))
  -- low health in a fight: the game hides your health, so its sound can't play there
  DB:Alert("lowHealth").sound = "bell"; O:Select("alert", "lowHealth"); assert(says(L.OPT_SOUND_LOW_HEALTH))
  DB:Alert("lowHealth").sound = "none"; O:Select("alert", "lowHealth"); assert(not says(L.OPT_SOUND_LOW_HEALTH))
  -- Tint on a sigil: Revenge's sigil is amber and so is the alert's colour, so ticking it changes nothing to see
  local r = DB:Alert("revenge"); r.style = "sigil:revenge"; O:Select("alert", "revenge")
  assert(ns.Styles.Get(r.style).family == "sigil" and r.tintSigil == false and not says(L.OPT_TINT_SAME))
  press("Appearance"); local tint = box(L.OPT_TINT); tint.scripts.OnClick(tint)
  assert(r.tintSigil == true and r.recolor == true and says(L.OPT_TINT_SAME))              -- the sigil's own switch (the game piece's grey is left alone), and the hint
  r.colors.sigil.r, r.colors.sigil.g, r.colors.sigil.b = 0.2, 0.4, 0.9; O:Select("alert", "revenge"); assert(not says(L.OPT_TINT_SAME))
  -- every sigil starts with its own colour as its tint, so the note shows until one is picked: a near amber is another colour
  local ov = DB:Alert("overpower"); ov.style, ov.tintSigil = "sigil:overpower", true; O:Select("alert", "overpower")
  press("Appearance"); assert(says(L.OPT_TINT_SAME)); ov.colors.sigil.g = 0.62; O:Select("alert", "overpower"); assert(not says(L.OPT_TINT_SAME))
  ov.tintSigil = false; ov.style = "gameArt"; O:Select("alert", "revenge")
  press("Appearance"); tint.scripts.OnClick(tint); assert(r.tintSigil == false)
  -- Tint on painted art is the other switch
  r.style = "paint:legacy_overpower_side1"; O:Select("alert", "revenge")
  tint = box(L.OPT_TINT); tint.scripts.OnClick(tint); assert(r.tintPainted == true and r.recolor == true and r.tintSigil == false)
  -- and Grey is the game piece's alone
  r.style = "gameArt"; O:Select("alert", "revenge")
  local grey = box(L.OPT_GREY); grey.scripts.OnClick(grey); assert(r.recolor == false and r.tintPainted == true)
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"Timer is absent where there is no countdown", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  for _, key in ipairs({"execute","queued","lowHealth","overpower"}) do
    O:Select("alert",key); press("Appearance"); assert(box(ns.L.OPT_ICON).on)
    if key == "overpower" then assert(box(ns.L.OPT_TIMER).on) else assert(not box(ns.L.OPT_TIMER)) end
  end end},
{"Timer override still needs a countdown and stance hints need a proc window", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); DB:Profile().timerAll = true
  for _, d in ipairs(ns.Data.ALERTS) do
    O:Select("alert",d.key)
    assert((box(ns.L.OPT_STANCE_HINT) ~= nil) == (d.key == "overpower" or d.key == "revenge"), d.key)
    press("Appearance")
    if ns.Data.Timed(d) then assert(ticked(ns.L.OPT_TIMER)) else assert(not box(ns.L.OPT_TIMER)) end
  end
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"the colour wheel changes the alert it was opened on, also when another alert's page is opened meanwhile", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  local e, r = DB:Alert("execute"), DB:Alert("revenge")
  e.style, r.style = "sigil:execute", "sigil:revenge"; O:Select("alert", "execute")
  local eg, rr = e.colors.sigil.g, r.colors.sigil.r
  press("Appearance")
  for _, w in ipairs(made) do
    local size = w.calls.SetSize
    if shown(w) and w.kind == "Button" and rawget(w, "onOpen") and size and size[1] == 80 and size[2] == 26 then w.scripts.OnClick(w); break end
  end
  O:Select("alert", "revenge")
  wheel.swatchFunc(); assert(e.colors.sigil.r == 0.2 and e.tintSigil == true and r.colors.sigil.r == rr and r.tintSigil == false)
  assert(e.colors.game.g == 0.49)                                                -- Execute's game piece keeps its own tint
  wheel.cancelFunc(); assert(e.colors.sigil.g == eg and e.tintSigil == false and r.colors.sigil.r == rr and r.tintSigil == false)
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"cancelling the colour wheel leaves Grey alone: only a Tint the wheel ticked is put back", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  local o = DB:Alert("overpower"); o.style = "ring"; O:Select("alert", "overpower")
  assert(ns.Styles.Get(o.style).family == "shape" and o.recolor == true)
  press("Appearance")
  for _, w in ipairs(made) do
    local size = w.calls.SetSize
    if shown(w) and w.kind == "Button" and rawget(w, "onOpen") and size and size[1] == 80 and size[2] == 26 then w.scripts.OnClick(w); break end
  end
  local was = o.colors.shape.g
  wheel.swatchFunc(); assert(o.colors.shape.r == 0.2 and o.recolor == true)
  o.style, o.recolor = "gameArt", false                       -- meanwhile: back on the game piece, Grey unticked
  wheel.cancelFunc(); assert(o.colors.shape.g == was and o.recolor == false)
  RagebornDB = nil; DB:Init("Bob-Realm") end},
{"Standard asks, keeps looks and places, and refuses combat or a different profile", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("general")
  local o = DB:Alert("overpower"); o.size, o.style, o.x, o.y = 1.6, "ring", 37, -20
  local before = DB:Export()
  assert(press("Use Standard alerts") == 1 and asked.text:find("17 Standard alerts in 'Bob-Realm'",1,true))
  answer("Cancel"); assert(DB:Export() == before)
  press("Use Standard alerts"); combat = true; answer("Enable alerts"); combat = false
  assert(DB:Export() == before and said() == ns.L.OPT_ERROR .. " " .. ns.L.ERR_IN_COMBAT)
  press("Use Standard alerts"); DB:Create("Other"); DB:Use("Other"); answer("Enable alerts")
  assert(not DB:Alert("overpower").enabled); DB:Use("Bob-Realm"); assert(DB:Export() == before)
  press("Use Standard alerts"); answer("Enable alerts")
  for _, d in ipairs(ns.Data.ALERTS) do assert(DB:Alert(d.key).enabled == (d.defaultOn == true), d.key) end
  assert(o.size == 1.6 and o.style == "ring" and o.x == 37 and o.y == -20 and press("Use Standard alerts") == 0) end},
{"tabs survive refresh and the picker, reset on navigation, reopening and profile change and never export", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("general")
  local before = DB:Export()
  press("More settings"); O:Refresh(); assert(box(ns.L.OPT_MINIMAP))
  O:Select("alert","overpower"); assert(press("Appearance") == 1)
  O:Refresh(); assert(box("Show on screen"))
  O:Select("gallery","overpower",true); press("Back"); assert(box("Show on screen"))
  O:Select("alert","execute"); assert(not box("Show on screen") and box("Only in combat"))
  press("Button glow"); O:Close(); O:Open(); assert(box("Only in combat"))
  press("Appearance"); DB:Create("Other"); assert(box("Show on screen"))
  DB:Use("Other"); assert(box("Only in combat"))
  DB:Use("Bob-Realm"); O:Select("general"); assert(box("Enable Rageborn") and DB:Export() == before) end},
{"only explicit switches restore hidden art and unmute a profile", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("alert","overpower")
  local o = DB:Alert("overpower")
  o.opacity = 0; O:Refresh()
  local sample, play = nil, ns.Sounds.Play
  ns.Sounds.Play = function(key, force) if force then sample = key end end
  assert(pick(ns.L.SOUND_RAID_WARNING) and o.sound == "raidWarning" and not DB:Profile().sounds)
  assert(press("Play") == 1 and sample == o.sound and not DB:Profile().sounds)
  ns.Sounds.Play = play
  assert(press("Turn on all Rageborn sounds") == 1 and DB:Profile().sounds and not o.enabled)
  press("Appearance"); assert(o.opacity == 0 and box("Icon"))
  press("Show on screen"); assert(not box("Icon") and not o.onScreen and o.opacity == 0)
  press("Show on screen"); assert(o.opacity == 1 and o.onScreen and not o.enabled) end},
{"General shows the last suitable alert, a learned enabled one, then an example without changing opacity", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open()
  O:Select("alert","queued"); O:Select("general")
  assert(stagePreview("queued") and not DB:Alert("queued").enabled)
  press("Edit alert"); assert(box("Only in combat") and stagePreview("queued"))
  DB:Alert("queued").onScreen = false; DB:Alert("execute").enabled = true
  O:Select("general"); assert(stagePreview("execute"))
  DB:Alert("execute").opacity = 0; O:Refresh(); assert(stagePreview("overpower"))
  for _, o in pairs(DB:Profile().alerts) do o.opacity = 0 end
  local before = DB:Export(); O:Refresh()
  assert(stagePreview("overpower").alert.opacity == 1 and DB:Export() == before and not ns.Engine:IsTesting())
  press("Edit alert"); assert(stagePreview("overpower").alert.opacity == 0 and not DB:Alert("overpower").enabled) end},
{"Test all at once can be stopped after the last alert goes off", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("general")
  DB:Alert("overpower").enabled = true; O:Refresh()
  assert(press("Test all at once") == 1 and ns.Engine:IsTesting())
  DB:Alert("overpower").enabled = false; O:Refresh()
  assert(press("Stop test") == 1 and not ns.Engine:IsTesting())
  press("Test all at once"); assert(not ns.Engine:IsTesting()) end},
{"More settings writes the specialist fields and samples the selected channel while muted", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("general"); press("More settings")
  local profile, sample, channel = DB:Profile()
  local try = ns.Sounds.Try
  ns.Sounds.Try = function(k, c) sample, channel = k, c end
  local star = ns.Sounds.CritList()[2]
  assert(pick(star.label) and pick("Channel: Dialog") and press("Play") == 1)
  ns.Sounds.Try = try
  assert(sample == star.key and channel == "Dialog" and not profile.sounds)
  assert(profile.critSound == sample and profile.critChannel == channel)
  press("Show minimap button"); press("Match every spell in a macro")
  assert(profile.minimap.hide and profile.glowEveryMacroSpell)
  assert(pick(ns.L.FONT_skurri) and profile.window.headFont == "skurri" and box(ns.L.OPT_MINIMAP)) end},
{"Profiles reset asks about the current profile and leaves a new one alone", function()
  RagebornDB = nil; DB:Init("Bob-Realm"); O:Open(); O:Select("profiles")
  DB:ApplyPreset("standard")
  press("Reset current profile"); answer("Cancel"); assert(DB:Alert("overpower").enabled)
  press("Reset current profile"); DB:Create("Other", nil, "standard"); DB:Use("Other")
  answer("Reset"); assert(DB:Alert("overpower").enabled)
  DB:Use("Bob-Realm"); press("Reset current profile"); answer("Reset"); assert(not DB:Alert("overpower").enabled) end},
}

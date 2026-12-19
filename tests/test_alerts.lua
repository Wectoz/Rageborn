-- Smoke test of Alerts and Sounds against a widget that accepts any call.
local widget = Stub.widget
CreateFrame = function() return widget() end
UIParent, GameFontNormal = widget(), widget()
local played = {}
local channel
local refuse          -- the game refusing to play: PlaySound answers false
PlaySound = function(kit, ch) played[#played + 1] = kit; channel = ch; if refuse then return false end end

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "Styles.lua",
                    "Sounds.lua", "Alerts.lua"}) do Stub.load(f, ns) end
local A, DB = ns.Alerts, ns.DB
-- sounds are off in a new profile; these tests turn them on
local function reset() RagebornDB = nil; DB:Init("Bob-Realm"); DB:Profile().sounds = true; played = {}; Stub.now = 100 end
local function alpha(key) return A:Frame(key).calls.SetAlpha[1] end
-- where a part of an alert ("icon", "hint" ...) stands on screen, from the screen's centre
local function onScreen(key, part)
  local scale = (A:Style(key).fullScreen and 1 or DB:Alert(key).size) * DB:Profile().scale
  local fp, pp = A:Frame(key).calls.SetPoint, A:Style(key)[part].calls.SetPoint
  return (fp[4] + pp[4]) * scale, (fp[5] + pp[5]) * scale
end
local function near(a, b) return math.abs(a - b) < 1e-6 end
local function showIcons(...) for _, k in ipairs({ ... }) do DB:Alert(k).enabled, DB:Alert(k).showIcon = true, true; A:Frame(k); A:Apply(k) end end
local function hide(...) for _, k in ipairs({ ... }) do A:OnAlert(k, false) end; Stub.now = Stub.now + 5; A:Update(Stub.now, 0.02) end

return {
{"sound list: none, ten game sounds, combat sounds, then spell sounds of all nine classes; unique keys", function()
  assert(#ns.Sounds.LIST == 126 and ns.Sounds.LIST[1].key == "none" and ns.Sounds.LIST[1].kit == nil)
  assert(ns.Sounds.LIST[12].label == "Combat: Sword clash" and ns.Sounds.LIST[12].kit == 154 and ns.Sounds.Find("combat: sword clash").key == "kit154")
  local classes, n = {}, 0
  for _, s in ipairs(ns.Sounds.LIST) do
    if s.class then
      assert(s.label:match("^%u[%a ]+: .") and not s.label:match("^CLASS_"), s.label)
      if not classes[s.class] then classes[s.class] = true; n = n + 1 end
    end
  end
  assert(n == 11 and classes.COMBAT and classes.WARRIOR and classes.WARLOCK)
  local seen, kits = {}, {}
  for i, s in ipairs(ns.Sounds.LIST) do
    assert(not seen[s.key] and type(s.label) == "string" and not s.label:match("^SOUND_"), s.key); seen[s.key] = true
    assert(i == 1 or type(s.kit) == "number", s.key)
    if s.class then assert(not kits[s.kit], s.label); kits[s.kit] = true end      -- no sound listed under two names
  end end},
{"crit list: none, the starred favourites (steel first, then the warrior's own), then every other sound once", function()
  local crit, seen = ns.Sounds.CritList(), {}
  assert(#crit == #ns.Sounds.LIST and crit[1].key == "none")
  local stars = { "kit154", "Sword clash", "kit182", "Axe clash", "kit168", "Great axe clash", "kit998", "Steel parry",
                  "kit1150", "Dagger through mail", "kit136", "Greatsword on shield", "kit956", "Heavy mace hit",
                  "kit3133", "Execute", "kit3112", "Cleave", "kit3134", "Rend", "kit3264", "Eviscerate" }
  for i = 1, #stars, 2 do            -- together at the top, in this order, without the group's name
    local row = crit[(i + 1) / 2 + 1]
    assert(row.key == stars[i] and row.label == "* " .. stars[i + 1], row.label)
  end
  for i, s in ipairs(crit) do
    assert(not seen[s.key], s.key); seen[s.key] = true
    assert((s.label:sub(1, 2) == "* ") == (i > 1 and i <= #stars / 2 + 1), s.label)
  end
  for _, s in ipairs(ns.Sounds.LIST) do assert(seen[s.key], s.key) end end},
{"a sound that lost its star is still in the list under its class, and a saved profile that has it keeps it", function()
  local label = {}
  for _, s in ipairs(ns.Sounds.CritList()) do label[s.key] = s.label end
  assert(label.kit14663 == "Warrior: Devastate" and label.kit5674 == "Warrior: Whirlwind" and label.kit5530 == "Rogue: Sinister Strike")
  for i, key in ipairs({ "kit14663", "kit5674", "kit5530" }) do
    RagebornDB = { profiles = { Old = { critSound = key, sounds = true } }, chars = { ["Bob-Realm"] = "Old" } }
    DB:Init("Bob-Realm"); played = {}
    assert(DB:Profile().critSound == key, key)
    ns.Sounds.OnCombat("target", "WOUND", "CRITICAL", i); assert(played[1] == tonumber(key:sub(4)), key)
  end end},
{"Play plays the kit; none and unknown keys are silent", function()
  reset(); ns.Sounds.Play("none"); ns.Sounds.Play("gone"); ns.Sounds.Play(nil); assert(#played == 0)
  ns.Sounds.Play("raidWarning"); assert(played[1] == 8959) end},
{"a crit on the target plays the crit sound, once for hits that land together", function()
  reset(); local S = ns.Sounds; DB:Profile().critSound = "bell"
  S.OnCombat("target", "WOUND", "CRITICAL", 10); S.OnCombat("target", "WOUND", "CRITICAL", 10.1)
  assert(#played == 1 and played[1] == 6594)
  S.OnCombat("target", "WOUND", nil, 11); S.OnCombat("player", "WOUND", "CRITICAL", 11)
  S.OnCombat("target", "DODGE", "CRITICAL", 11); S.OnCombat(nil, nil, nil, 11); assert(#played == 1)
  S.OnCombat("target", "WOUND", "CRITICAL", 11); assert(#played == 2 and channel == "Master")
  DB:Profile().critChannel = "Dialog"; S.OnCombat("target", "WOUND", "CRITICAL", 12); assert(channel == "Dialog")   -- its volume: that channel's
  for _, k in ipairs(S.CHANNELS) do assert(rawget(ns.L, "OPT_CHANNEL_" .. k), k) end
  DB:Profile().critChannel = "Master" end},
{"crits closer than 0.3 s share one sound; a crit that didn't count holds nothing back", function()
  reset(); local S = ns.Sounds; DB:Profile().critSound = "bell"
  S.OnCombat("target", "WOUND", "CRITICAL", 200); S.OnCombat("target", "WOUND", "CRITICAL", 200.29); assert(#played == 1)
  S.OnCombat("target", "WOUND", "CRITICAL", 200.3); assert(#played == 2)          -- 0.3 s after the one that played
  UnitCanAttack = function() return false end; S.OnCombat("target", "WOUND", "CRITICAL", 210)       -- a friend took it
  UnitCanAttack = nil; S.OnCombat("target", "WOUND", "CRITICAL", 210.1); assert(#played == 3)       -- the enemy's, right after
  DB:Profile().enabled = false; S.OnCombat("target", "WOUND", "CRITICAL", 220)
  DB:Profile().enabled = true; S.OnCombat("target", "WOUND", "CRITICAL", 220.1); assert(#played == 4)
  DB:Profile().critSound = "none"; S.OnCombat("target", "WOUND", "CRITICAL", 230)                   -- nothing to play: still the last crit
  DB:Profile().critSound = "bell"; S.OnCombat("target", "WOUND", "CRITICAL", 230.1); assert(#played == 4)
  S.OnCombat("target", "WOUND", "CRITICAL", 5); assert(#played == 5) end},        -- a clock that went back holds nothing
{"no crit sound while the addon is switched off, nor for a hit a friendly target took", function()
  reset(); local S = ns.Sounds; DB:Profile().critSound = "bell"
  DB:Profile().enabled = false; S.OnCombat("target", "WOUND", "CRITICAL", 30); assert(#played == 0)
  DB:Profile().enabled = true
  UnitCanAttack = function() return false end; S.OnCombat("target", "WOUND", "CRITICAL", 31); assert(#played == 0)
  UnitCanAttack = function() return Stub.secret() end; S.OnCombat("target", "WOUND", "CRITICAL", 32); assert(#played == 1)   -- can't tell: plays
  UnitCanAttack = nil end},
{"every sound is off in a new profile; the sounds switch silences everything but a try-out", function()
  RagebornDB = nil; DB:Init("Bob-Realm")
  assert(DB:Profile().critSound == "none" and DB:Profile().sounds == false and DB:Alert("overpower").sound == "none")
  reset(); local S = ns.Sounds
  S.OnCombat("target", "WOUND", "CRITICAL", 20); assert(#played == 0)
  DB:Profile().sounds = false; S.Play("bell"); assert(#played == 0); S.Play("bell", true); assert(#played == 1) end},
{"Find matches a key or a label whatever the capitals, and a label without its group", function()
  local S = ns.Sounds
  assert(S.Find("RAIDWARNING").key == "raidWarning" and S.Find("raid warning").key == "raidWarning")
  assert(S.Find("none").key == "none" and S.Find("") == nil and S.Find(nil) == nil)
  assert(S.Find("Sword Clash").key == "kit154" and S.Find("combat: sword clash").key == "kit154" and S.Find("KIT154").key == "kit154")
  assert(S.Find("execute").key == "kit3133" and S.Find("warrior") == nil and S.Find("clash") == nil) end},
{"trying a sound out plays it on the given channel whatever the sounds switch, and says when the game refuses", function()
  reset(); local S, said = ns.Sounds, {}
  ns.Say = function(text) said[#said + 1] = text end
  DB:Profile().sounds = false
  S.Try("kit154", "Dialog"); assert(played[1] == 154 and channel == "Dialog" and #said == 0)
  S.Try("none"); assert(#played == 1 and #said == 0)
  refuse = true; S.Try("kit998"); refuse = nil
  assert(played[2] == 998 and channel == "Master" and #said == 1 and said[1] == ns.L.SOUND_REFUSED)
  assert(S.Play("kit154", true) == true)
  ns.Say = nil end},
{"an alert appears, plays its sound once, fades and hides", function()
  reset(); DB:Alert("overpower").sound = "readyCheck"
  A:OnAlert("overpower", true, { spellID = 7384, expires = 105, duration = 5 })
  local f = A:Frame("overpower"); assert(f.shown == true and #played == 1)
  A:Update(100.05, 0.05)
  A:OnAlert("overpower", true, { spellID = 7384, expires = 104, duration = 5 })   -- news while shown: no sound
  A:Update(101, 0.05); assert(#played == 1 and math.abs(alpha("overpower") - 0.68) < 0.01)      -- drawn calm: its default strength
  Stub.now = 101; A:OnAlert("overpower", false)
  Stub.now = 101.05; A:OnAlert("overpower", false)   -- told twice: the fade doesn't restart
  A:Update(101.1, 0.1); assert(f.shown == true and alpha("overpower") < 0.6)
  A:Update(101.3, 0.2); assert(f.shown == false)
  Stub.now = 102; A:OnAlert("overpower", true, { spellID = 7384 }); assert(f.shown == true and #played == 1)   -- back within 2 s: the same alert
  Stub.now = 103; A:OnAlert("overpower", false); A:Update(103.3, 0.3); assert(f.shown == false)
  Stub.now = 106; A:OnAlert("overpower", true, { spellID = 7384 }); assert(f.shown == true and #played == 2) end},
{"an alert that flickers (gone and back within two seconds) neither sounds nor pops again", function()
  reset(); DB:Alert("execute").sound = "readyCheck"
  Stub.now = 200; A:OnAlert("execute", true, { spellID = 5308 }); assert(#played == 1)
  A:Update(201, 0.05); local f = A:Frame("execute")
  for t = 201, 205, 0.5 do                      -- rage dips under the cost and comes back, again and again
    Stub.now = t; A:OnAlert("execute", false); Stub.now = t + 0.1; A:OnAlert("execute", true, { spellID = 5308 })
  end
  A:Update(205.2, 0.05); assert(#played == 1 and f.shown == true)
  Stub.now = 206; A:OnAlert("execute", false); A:OnTarget()        -- another target: its alert is a new one
  Stub.now = 206.5; A:OnAlert("execute", true, { spellID = 5308 }); assert(#played == 2)
  Stub.now = 100 end},
{"a lasting effect fades in, holds still and dims as its time runs out, down to 40%; the pulse never flickers it", function()
  reset(); A:OnAlert("lastStand", true, { spellID = 12975, expires = 112, duration = 12 })
  assert(DB:Alert("lastStand").pulse == false and DB:Alert("overpower").pulse == true)
  A:Update(100, 0); assert(alpha("lastStand") == 0)                              -- it fades in
  A:Update(100.1, 0); assert(alpha("lastStand") > 0.45 and alpha("lastStand") < 0.55)       -- half way in
  A:Update(100.2, 0); assert(math.abs(alpha("lastStand") - 0.9833) < 0.01)       -- in, and already dimming
  A:Update(106, 0); assert(math.abs(alpha("lastStand") - 0.7) < 0.01)
  A:Update(112, 0); assert(math.abs(alpha("lastStand") - 0.4) < 0.01)
  DB:Alert("lastStand").pulse = true; A:Apply("lastStand"); A:Update(100.6, 0); assert(math.abs(alpha("lastStand") - 0.97) < 0.01)   -- the pulse is the design's: no alpha breath
  DB:Alert("lastStand").pulse = false; A:Apply("lastStand")
  DB:Alert("lastStand").fadeOut = false; A:Apply("lastStand"); A:Update(106.4, 0); assert(alpha("lastStand") > 0.8)
  assert(DB:Alert("overpower").fadeOut == false and DB:Alert("enrage").fadeOut == false and DB:Alert("recklessness").fadeOut == true and DB:Alert("queued").fadeOut == false)
  local tile = A:Preview("lastStand", widget(), "gameArt"); A:Update(109.5, 0.02)       -- a gallery tile never fades
  assert(tile.calls.SetAlpha[1] > 0.8, tile.calls.SetAlpha[1]) end},
{"veiled: the client's answer sets the body's opacity, no sound; refused, it stays unseen; each design is reset when plain again", function()
  reset(); DB:Alert("lowHealth").sound = "readyCheck"
  local made, real = {}, CreateFrame
  CreateFrame = function(...) local w = real(...); made[#made + 1] = w; return w end
  local answer = 0.25
  ns.Detect = { HealthAlpha = function(_, threshold) assert(threshold == 35); return answer ~= nil, answer end }
  local function body() for _, w in ipairs(made) do if rawget(w, "veiled") then return w end end end
  A:OnAlert("lowHealth", true, { veiled = true, threshold = 35 }); assert(#played == 0)
  local first = body(); assert(first and first.calls.SetAlpha[1] == 0)                           -- unseen from the first frame
  A:Update(100.05, 0.05); assert(first.calls.SetAlpha[1] == 0.25)
  answer = nil; A:Update(100.1, 0.05); assert(first.calls.SetAlpha[1] == 0)                      -- the client won't: unseen
  local was = DB:Alert("lowHealth").style; DB:Alert("lowHealth").style = was == "bar" and "ring" or "bar"; A:Apply("lowHealth"); answer = 0.5
  A:OnAlert("lowHealth", true, { threshold = 35 }); A:Update(100.2, 0.05)                         -- another design, plain
  DB:Alert("lowHealth").style = was; A:Apply("lowHealth"); A:Update(100.3, 0.05)                           -- back to the first
  assert(first.calls.SetAlpha[1] == 1 and not rawget(first, "veiled"))
  CreateFrame = real; ns.Detect = nil; A:OnAlert("lowHealth", false) end},
{"dim halves the opacity", function()
  reset(); A:OnAlert("battleShout", true, { spellID = 6673, dim = true })
  A:Update(100.3, 0); assert(math.abs(alpha("battleShout") - 0.5 * DB:Alert("battleShout").opacity) < 0.01) end},
{"an alert not shown on screen never shows its frame, but sounds and reaches the other subscribers", function()
  reset(); local subs, heard = {}, {}
  ns.Engine = { Subscribe = function(_, fn) subs[#subs + 1] = fn end }
  A:Start(); ns.Engine:Subscribe(function(key, shown) heard[#heard + 1] = key .. tostring(shown) end)
  local function tell(...) for _, fn in ipairs(subs) do fn(...) end end
  local o = DB:Alert("racial"); assert(o.onScreen == false and o.opacity == 1 and DB:Alert("overpower").onScreen == true)
  o.sound = "bell"; tell("racial", true, { spellID = 20589 }); tell("racial", true, { spellID = 20589 })
  local f = A:Frame("racial"); A:Update(100.5, 0.02)
  assert(f.shown == false and f.calls.SetAlpha == nil and #played == 1 and played[1] == 6594)
  assert(heard[1] == "racialtrue" and #heard == 2)
  o.onScreen = true; A:Apply("racial"); assert(f.shown == true)          -- switched on while it is up
  o.onScreen = false; A:Apply("racial"); assert(f.shown == false)
  local p = A:Preview("racial", widget()); A:Update(101, 0.02)             -- the settings preview still draws
  assert(p.shown == true and p.calls.SetAlpha[1] > 0.8)
  tell("racial", false); A:Update(102, 0.02); Stub.now = Stub.now + 5; tell("racial", true, { spellID = 20589 }); Stub.now = Stub.now - 5
  assert(f.shown == false and #played == 2) end},
{"position is the saved offset from the screen centre whatever the size", function()
  reset(); local o = DB:Alert("execute"); o.x, o.y, o.size = 100, -50, 2; DB:Profile().scale = 1
  A:Apply("execute"); local p = A:Frame("execute").calls.SetPoint
  A:Apply("execute"); p = A:Frame("execute").calls.SetPoint
  assert(p[4] == 50 and p[5] == -25 and A:Frame("execute").calls.SetScale[1] == 2) end},
{"icon and timer: the alert's own setting, or the profile-wide switch", function()
  reset(); local part, place = {}, nil
  local call = ns.Styles.Call
  ns.Styles.Call = function(s, method, a, b, ...)
    -- Overpower's own: applying it lets the alerts up beside it make room, and they are applied too
    if s == A:Style("overpower") then
      if method == "SetPart" then part[a] = b elseif method == "SetPlace" then place = a end
    end
    return call(s, method, a, b, ...)
  end
  local o, p = DB:Alert("overpower"), DB:Profile()
  A:Apply("overpower"); A:Frame("overpower")
  assert(part.icon == false and part.timer == false and part.name == false and place == "auto")
  p.iconAll = true; A:Apply("overpower"); assert(part.icon == true and part.timer == false)
  p.timerAll = true; A:Apply("overpower"); assert(part.icon == true and part.timer == true and part.name == false)
  p.iconAll, p.timerAll, o.showTimer = false, false, true; A:Apply("overpower"); assert(part.icon == false and part.timer == true)
  o.showIcon, o.showTimer, o.place = true, false, "top"; A:Apply("overpower")
  assert(part.icon == true and part.timer == false and place == "top")
  ns.Styles.Call = call end},
{"every alert draws in every style, and a preview runs", function()
  reset()
  for _, d in ipairs(ns.Data.ALERTS) do
    for _, st in ipairs({"ring", "square", "arcs", "frame", "bar", "vignette", "gameArt", "paint:legacy_overpower_side1", "gone"}) do
      for _, place in ipairs({"top", "sides", "auto"}) do
        DB:Alert(d.key).style, DB:Alert(d.key).place = st, place; A:Apply(d.key)
      end
      A:OnAlert(d.key, true, { spellID = d.spells and d.spells[1], expires = 110, duration = 10, stacks = 2, hintStance = 1 })
      A:Update(100.5, 0.02)
    end
  end
  local p = A:Preview("lowHealth", widget()); A:Update(100.5, 0.02); A:Update(111, 0.02); assert(p.shown == true) end},
{"the defaults are the design: every proc's piece, tint, size, side, strength and boost as docs/procs/audit/proposed.json has them", function()
  reset(); local id = {}; for _, e in ipairs(ns.ART) do id[e[2]] = e[1] end
  local f = assert(io.open("docs/procs/audit/proposed.json")); local text = f:read("*a"); f:close()
  local all = tonumber(text:match('"opacity":%s*([%d%.]+)')); local n = 0
  for key, art, r, g, b, grey, size, side, op, boost in text:gmatch('"(%w+)":%s*{ "art": "([^"]+)",%s*"tint": %[([%d%.]+), ([%d%.]+), ([%d%.]+)%],%s*"grey": (%a+),%s*"size": ([%d%.]+), "side": "(%a+)",%s*"opacity": ([%d%.]+), "boost": ([%d%.]+)') do
    local o = DB:Alert(key); n = n + 1
    -- (the alert starts on its sigil; this is the game piece it has when that is picked)
    assert(o.style == "sigil:" .. key and ns.Styles.GameDefault(ns.Data.BY_KEY[key]) == "gameArt" and ns.Styles.OWN_ART[key] == id[art], key .. " art")
    assert(o.colors.game.r == tonumber(r) and o.colors.game.g == tonumber(g) and o.colors.game.b == tonumber(b), key .. " tint")
    assert(o.recolor == (grey == "true") and o.size == tonumber(size) and o.boost == tonumber(boost), key)
    assert(math.abs(o.opacity - all * tonumber(op)) < 0.006, key .. " opacity " .. o.opacity)
    assert(not ns.Styles.Sided(ns.Styles.Get("gameArt"), key) or o.side == side, key .. " side")
  end
  assert(n == 10 and all == 0.75) end},
{"art holds steady: no timer, no dimming; only what you can press pulses; running effects light no button", function()
  reset()
  for _, key in ipairs({"goreDrinker", "enrage", "shieldWall"}) do local o = DB:Alert(key); assert(not o.showTimer and not o.fadeOut and not o.pulse and o.glow == false, key) end
  assert(DB:Alert("overpower").pulse and DB:Alert("interrupt").pulse and not DB:Alert("battleShout").pulse and not DB:Alert("lowHealth").pulse)
  assert(DB:Alert("lastStand").showTimer and DB:Alert("lastStand").fadeOut and DB:Alert("overpower").glow == true)
  assert(DB:Alert("lastStand").colors.shape.g == 0.84 and DB:Alert("recklessness").colors.shape.r == 0.68 and DB:Alert("taunt").colors.shape.g == 0.2)   -- borders by role
  assert(DB:Alert("interrupt").glowOpacity == 0.85 and DB:Alert("overpower").glowOpacity == 0.65) end},
{"a profile from before takes the new look only where a setting was never touched", function()
  RagebornDB = { profiles = { P = { defaultsV = 15, alerts = {
    execute = { style = "gameArt", color = { r = 1, g = 0.3, b = 0.2 }, recolor = true, size = 1.3, opacity = 1, pulse = true, glow = true, glowOpacity = 1, glowColor = { r = 1, g = 0.25, b = 0.2 } },
    overpower = { style = "gameArt", color = { r = 0.1, g = 0.9, b = 0.1 }, recolor = true, size = 1.6, opacity = 1 },      -- the player's green, larger
    enrage = { style = "gameArt", color = { r = 1, g = 1, b = 1 }, recolor = false, size = 0.75, opacity = 0.5, showTimer = true, fadeOut = true, pulse = false },
    lastStand = { style = "square", color = { r = 1, g = 0.82, b = 0.2 }, showTimer = true, fadeOut = true },
    recklessness = { style = "square", color = { r = 0, g = 0, b = 1 } } } } }, chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm")
  local e, o, n = DB:Alert("execute"), DB:Alert("overpower"), DB:Alert("enrage")
  assert(e.colors.game.g == 0.49 and e.size == 1.25 and e.opacity == 0.6 and e.glowColor.g == 0.66 and e.glowOpacity == 0.65 and e.pulse == true)
  assert(o.colors.game.g == 0.9 and o.size == 1.6 and o.opacity == 1)                    -- chosen: stays, strength and all
  assert(n.colors.game.g == 0.76 and n.size == 0.65 and n.opacity == 0.5 and n.showTimer == false and n.fadeOut == false)   -- the chosen opacity stays
  assert(DB:Alert("lastStand").colors.shape.g == 0.84 and DB:Alert("lastStand").showTimer == true and DB:Alert("recklessness").colors.shape.b == 1)
  e.size = 2; DB:Init("Bob-Realm"); assert(DB:Alert("execute").size == 2 and DB:Profile().defaultsV == 18)       -- once only
  reset() end},
{"cues above the head stack upwards while up together, Low health steps outside Execute; one the player moved is left alone", function()
  local function y(key) return A:Frame(key).calls.SetPoint[5] * DB:Alert(key).size end
  -- the design named, not left to the default: the game's pieces and the sigil set's each get their turn
  local function wear(family, ...)
    for _, key in ipairs({ ... }) do DB:Alert(key).style = family == "game" and "gameArt" or "sigil:" .. key; A:Apply(key) end
  end
  for _, family in ipairs({ "game", "sigil" }) do
    reset(); wear(family, "battleShout", "victoryRush", "interrupt")
    for _, key in ipairs({"battleShout", "victoryRush", "interrupt"}) do assert(ns.Styles.Get(ns.Styles.Resolve(DB:Alert(key).style)).family == family) end
    for _, d in ipairs(ns.Data.ALERTS) do A:OnAlert(d.key, false) end; A:Update(101, 0.5)      -- whatever earlier tests left up
    A:OnAlert("battleShout", true, { spellID = 6673 }); assert(math.abs(y("battleShout")) < 0.001)
    A:OnAlert("victoryRush", true, { spellID = 402927 }); assert(math.abs(y("victoryRush")) < 0.001 and math.abs(y("battleShout") - 96) < 0.001, y("victoryRush") .. " " .. y("battleShout"))
    A:OnAlert("interrupt", true, { spellID = 6552 })
    assert(math.abs(y("interrupt")) < 0.001 and math.abs(y("victoryRush") - 96) < 0.001 and math.abs(y("battleShout") - 192) < 0.001)
    A:OnAlert("victoryRush", false); assert(math.abs(y("battleShout") - 96) < 0.001)
    DB:Alert("battleShout").y = 40; A:Apply("battleShout"); A:OnAlert("interrupt", false); A:OnAlert("interrupt", true, { spellID = 6552 })
    assert(math.abs(y("battleShout") - 40) < 0.001)                                   -- moved by hand: where it was put
    for _, key in ipairs({"battleShout", "interrupt"}) do A:OnAlert(key, false) end
  end
  for _, family in ipairs({ "game", "sigil" }) do
    reset(); wear(family, "battleShout", "interrupt")
    A:OnAlert("interrupt", true, { spellID = 6552 }); A:OnAlert("battleShout", true, { spellID = 6673 })
    assert(math.abs(y("interrupt")) < 0.001 and math.abs(y("battleShout") - 96) < 0.001)
    DB:Alert("interrupt").style = "ring"; A:Apply("interrupt"); A:OnAlert("battleShout", false); A:OnAlert("battleShout", true, { spellID = 6673 })
    assert(math.abs(y("battleShout")) < 0.001)                                        -- a plain shape is not in the way
    for _, key in ipairs({"battleShout", "interrupt"}) do A:OnAlert(key, false) end
  end
  for _, family in ipairs({ "game", "sigil" }) do
    reset(); wear(family, "lowHealth", "execute")
    local seen, call = {}, ns.Styles.Call
    ns.Styles.Call = function(st, m, v, ...) if m == "SetSpread" then seen[#seen + 1] = v end return call(st, m, v, ...) end
    A:OnAlert("lowHealth", true, {}); assert(seen[#seen] == nil or seen[#seen] == 1)
    A:OnAlert("execute", true, { spellID = 5308 }); assert(math.abs(seen[#seen] - 1.4) < 0.001, family)      -- Low health's arcs outside Execute's
    A:OnAlert("execute", false); assert(seen[#seen] == 1)
    A:OnAlert("lowHealth", false)
    ns.Styles.Call = call
  end end},

{"a sigil piece wears its own colour, whatever the game piece's grey-and-tint says, until its own Tint is on", function()
  reset(); local o = DB:Alert("execute"); o.style = "gameArt"; A:Frame("execute")
  assert(o.recolor == true and o.tintSigil == false)        -- Execute's game piece is greyed and tinted by default
  local tint, call = {}, ns.Styles.Call
  ns.Styles.Call = function(st, m, ...) if m == "SetColor" then tint[#tint + 1] = select(4, ...) end return call(st, m, ...) end
  A:Apply("execute"); assert(tint[#tint] == true)                                   -- the game piece: as before
  o.style = "sigil:execute"; A:Apply("execute"); assert(tint[#tint] == false)       -- the sigil: its own colour
  o.tintSigil = true; A:Apply("execute"); assert(tint[#tint] == true)
  o.style = "gameArt"; o.recolor = false; A:Apply("execute"); assert(tint[#tint] == false)   -- and the sigil's Tint is not the game piece's
  ns.Styles.Call = call end},
{"every alert has an icon and a name wherever it is drawn: the rank the character knows, else the highest the client has", function()
  reset()
  local gone = { [1672] = true }      -- a rank this client lacks: neither name nor icon
  C_Spell = { GetSpellName = function(id) if not gone[id] then return "spell" .. id end end,
              GetSpellTexture = function(id) if not gone[id] then return "icon" .. id end end }
  ns.Detect = { IsKnown = function(id) return id == 20589 or id == 6552 or id == 12975 end }   -- a gnome with Pummel and Last Stand
  local seen, call = {}, ns.Styles.Call
  ns.Styles.Call = function(st, m, ...) seen[m] = { ... }; return call(st, m, ...) end
  local function preview(key, st) seen = {}; A:Preview(key, widget(), st); A:Update(100.5, 0.02); return seen.SetIcon[1], seen.SetName[1] end
  for _, d in ipairs(ns.Data.ALERTS) do
    for _, st in ipairs({"ring", "bar", "vignette", "gameArt", "sigil:execute"}) do
      local icon, name = preview(d.key, st)
      assert(icon and icon ~= "Interface\\Icons\\INV_Misc_QuestionMark", d.key .. ": no icon in " .. st)
      assert(name and name ~= "", d.key .. ": no name in " .. st)
    end
  end
  assert(preview("racial") == "icon20589")                    -- your own race's, not the last in the list
  assert(preview("interrupt") == "icon6552")                  -- the one you know
  local icon, name = preview("lowHealth"); assert(icon == "icon12975" and name == "spell12975")   -- the defensive it points at
  -- in a fight and in test mode alike: the engine names the ready defensive, or nothing at all
  DB:Alert("lowHealth").style = "ring"; A:Apply("lowHealth")
  seen = {}; A:OnAlert("lowHealth", true, { test = true }); A:Update(100.6, 0.02)
  assert(seen.SetIcon[1] == "icon12975" and seen.SetName[1] == "spell12975")
  seen = {}; A:OnAlert("lowHealth", true, { spellID = 871 }); A:Update(100.7, 0.02)
  assert(seen.SetIcon[1] == "icon871" and seen.SetName[1] == "spell871")
  A:OnAlert("lowHealth", false)
  -- a character without any of it: the alert's own icon and text, the highest rank the client has
  ns.Detect = { IsKnown = function() return false end }
  icon, name = preview("lowHealth"); assert(icon:find("Skull", 1, true) and name == ns.L.ALERT_lowHealth)
  assert(preview("interrupt") == "icon1671")
  assert(A:Icon("lowHealth"):find("Skull", 1, true) and A:Icon("interrupt") == "icon1671")     -- the settings list: as before
  ns.Styles.Call = call; C_Spell, ns.Detect = nil, nil end},
{"a timer only where the alert has time to count: a preview of Execute or low health shows none", function()
  reset()
  local T, BY = ns.Data.Timed, ns.Data.BY_KEY
  for _, k in ipairs({"overpower", "revenge", "victoryRush", "goreDrinker", "enrage", "battleShout", "shieldWall", "recklessness", "sunder"}) do assert(T(BY[k]), k) end
  for _, k in ipairs({"execute", "interrupt", "lowHealth", "queued", "rageDump", "racial", "taunt", "rend", "demoPull", "shieldBlock"}) do assert(not T(BY[k]), k) end
  local seen, call = {}, ns.Styles.Call
  ns.Styles.Call = function(st, m, ...) seen[m] = { n = select("#", ...), ... }; return call(st, m, ...) end
  A:Preview("execute", widget(), "ring"); A:Update(100.5, 0.02); assert(seen.SetTime and seen.SetTime[1] == nil)
  A:Preview("overpower", widget(), "ring"); A:Update(100.5, 0.02); assert(seen.SetTime[1] == 10 and seen.SetTime[2] == 10)
  local p = A:Preview("sunder", widget(), "bar"); A:Update(100.5, 0.02); assert(seen.SetTime[1] == 10 and seen.SetStacks[1] == 1)
  A:Retarget(p, "lowHealth"); A:Update(100.6, 0.02); assert(seen.SetTime[1] == nil)
  ns.Styles.Call = call end},
{"the screen-edge design stands at the screen's centre at the profile's size, whatever place and size the alert has for other designs", function()
  reset(); local o = DB:Alert("sunder")
  assert(o.y == -330 and o.x ~= 0)                              -- its place in the target row, near the screen's foot
  o.size = 1.5; A:Apply("sunder")
  local f = A:Frame("sunder"); assert(f.calls.SetPoint[5] == -330 / 1.5 and f.calls.SetScale[1] == 1.5)
  o.style = "vignette"; A:Apply("sunder")                       -- icon, time and name would be under the screen's foot there
  assert(f.calls.SetPoint[4] == 0 and f.calls.SetPoint[5] == 0 and f.calls.SetScale[1] == 1)
  assert(o.y == -330 and o.size == 1.5)                         -- kept for the design it goes back to
  o.style = "bar"; A:Apply("sunder"); assert(f.calls.SetPoint[5] == -330 / 1.5 and f.calls.SetScale[1] == 1.5) end},
{"low health points at the defensive that is ready; a rank the client has no art for gives way to one it has; a new spellbook is seen", function()
  reset()
  local gone = { [6554] = true }
  C_Spell = { GetSpellName = function(id) if not gone[id] then return "spell" .. id end end,
              GetSpellTexture = function(id) if not gone[id] then return "icon" .. id end end }
  local cd, knows = { [871] = 300, [12975] = 0 }, { [871] = true, [12975] = true, [6552] = true, [6554] = true }
  ns.Detect = { IsKnown = function(id) return knows[id] == true end, CooldownLeft = function(id) return cd[id] end }
  local seen, call = {}, ns.Styles.Call
  ns.Styles.Call = function(st, m, ...) seen[m] = { ... }; return call(st, m, ...) end
  local function preview(key) seen = {}; local p = A:Preview(key, widget(), "ring"); A:Update(100.5, 0.02); return seen.SetIcon[1], seen.SetName[1], p end
  local icon, name = preview("lowHealth"); assert(icon == "icon12975" and name == "spell12975")      -- Shield Wall is first, but on cooldown
  cd[12975] = 60; assert(preview("lowHealth") == "icon871")                                           -- none ready: the first you have
  icon, name = preview("interrupt"); assert(icon == "icon6552" and name == "spell6552")               -- the known rank 2 has no art here
  -- icon and name are always the same spell's
  seen = {}; A:OnAlert("interrupt", true, { spellID = 6554 }); A:Update(100.6, 0.02)
  assert(seen.SetIcon[1] == "icon6552" and seen.SetName[1] == "spell6552"); A:OnAlert("interrupt", false)
  -- Shield Bash learned and Pummel gone: the preview that is already there follows
  local _, _, p = preview("interrupt")
  knows = { [1672] = true }; A:OnSpells(); seen = {}; A:Update(100.7, 0.02)
  assert(p.alert.info.spellID == 1672)
  ns.Styles.Call = call; C_Spell, ns.Detect = nil, nil end},
{"low health that was hidden by the fight sounds once the game shows it", function()
  reset(); DB:Alert("lowHealth").sound = "readyCheck"; Stub.now = 200       -- long after any earlier warning
  ns.Detect = { HealthAlpha = function() return true, 1 end }
  A:OnAlert("lowHealth", true, { veiled = true, threshold = 35 }); assert(#played == 0)       -- can't tell yet: silent
  A:OnAlert("lowHealth", true, { threshold = 35 }); assert(#played == 1 and played[1] == 8960) -- the fight is over and health is low
  A:OnAlert("lowHealth", true, { threshold = 35, spellID = 871 }); assert(#played == 1)        -- still the same warning
  A:OnAlert("lowHealth", false); ns.Detect = nil end},
{"icons, times and names of alerts that are up together at the screen's centre stand side by side, and under Gore Drinker's gems", function()
  local function iconAt(key) local p = A:Style(key).icon.calls.SetPoint; return p[4], p[5] end
  -- the design named, not left to the default: first the sigils, then the game's pieces, which the rest goes on with
  for _, family in ipairs({ "sigil", "game" }) do
    reset()
    for _, k in ipairs({"overpower", "execute", "enrage", "revenge", "goreDrinker"}) do
      DB:Alert(k).style = family == "game" and "gameArt" or "sigil:" .. k; A:Apply(k)
      assert(ns.Styles.Get(ns.Styles.Resolve(DB:Alert(k).style)).family == family)
    end
    for _, k in ipairs({"overpower", "execute", "enrage"}) do DB:Alert(k).showIcon = true; A:Apply(k) end
    A:OnAlert("overpower", true, { spellID = 7384 }); assert(iconAt("overpower") == 0)             -- alone: where the design puts it
    A:OnAlert("execute", true, { spellID = 5308 }); A:OnAlert("enrage", true, { spellID = 12317 })
    -- in the list's order, 110 px apart on screen whatever each alert's size
    local so, se, sn = DB:Alert("overpower").size, DB:Alert("execute").size, DB:Alert("enrage").size
    assert(math.abs(iconAt("overpower") * so + 110) < 1e-6 and math.abs(iconAt("execute") * se) < 1e-6 and math.abs(iconAt("enrage") * sn - 110) < 1e-6)
    DB:Alert("revenge").enabled = true; A:OnAlert("revenge", true, { spellID = 6572 })              -- art only: it takes no place in the row
    assert(math.abs(iconAt("execute") * se) < 1e-6)
    DB:Alert("execute").x = 200; A:Apply("execute")                                                -- moved by the player: left alone, the others close up
    assert(iconAt("execute") == 0 and math.abs(iconAt("overpower") * so + 55) < 1e-6 and math.abs(iconAt("enrage") * sn - 55) < 1e-6)
    A:OnAlert("enrage", false); Stub.now = Stub.now + 1; A:Update(Stub.now, 0.02); A:OnAlert("execute", false); A:OnAlert("revenge", false)
    assert(iconAt("overpower") == 0)
    if family == "sigil" then A:OnAlert("overpower", false); Stub.now = Stub.now + 1; A:Update(Stub.now, 0.02) end
  end
  -- a ring is its icon: it never leaves its ring, and takes no place in the row
  local r = DB:Alert("revenge"); r.style, r.showIcon = "ring", true; A:Apply("revenge"); Stub.now = 110; A:OnAlert("revenge", true, { spellID = 6572 })
  assert(iconAt("revenge") == 0 and iconAt("overpower") == 0); A:OnAlert("revenge", false); A:OnAlert("overpower", false)
  -- Gore Drinker on its sigil: small (65 %), its gems at their own size 37 px lower. The details go under them
  local g = DB:Alert("goreDrinker"); g.style, g.showIcon = "sigil:goreDrinker", true; A:Apply("goreDrinker")
  assert(g.size == 0.65 and g.gemY == -37)
  local s = A:Style("goreDrinker"); local _, y = iconAt("goreDrinker")
  local iconTop, gemFoot = (y + s.icon.calls.SetSize[2] / 2) * g.size, s.gems.y * g.size + g.gemY - 13      -- on screen
  assert(iconTop <= gemFoot, iconTop .. " over " .. gemFoot)
  assert(s.timer.calls.SetPoint[5] - s.icon.calls.SetPoint[5] == -30 and s.name.calls.SetPoint[5] - s.icon.calls.SetPoint[5] == -48)   -- as one block
  -- Overpower has no gems: its sigil's details stay where the design puts them
  local o = DB:Alert("overpower"); o.style = "sigil:overpower"; A:Apply("overpower"); _, y = iconAt("overpower"); assert(y == -128) end},
{"a design is drawn in the colour of its own kind: one picked for the sigil leaves the game piece as it was", function()
  reset(); local o = DB:Alert("revenge"); o.style = "gameArt"; A:Frame("revenge")
  local seen, call = {}, ns.Styles.Call
  ns.Styles.Call = function(st, m, ...) if m == "SetColor" and st == A:Style("revenge") then seen = { ... } end return call(st, m, ...) end
  A:Apply("revenge"); assert(seen[2] == 0.66 and seen[4] == true)                               -- the game piece: amber, greyed first
  o.style, o.tintSigil = "sigil:revenge", true; o.colors.sigil.g = 0.1; A:Apply("revenge"); assert(seen[2] == 0.1 and seen[4] == true)
  o.style = "gameArt"; A:Apply("revenge"); assert(seen[2] == 0.66 and seen[4] == true)           -- back: its own amber still
  o.style, o.tintPainted = "paint:legacy_overpower_side1", false; o.colors.painted.g = 0.3; A:Apply("revenge")
  assert(seen[2] == 0.3 and seen[4] == false)                                                   -- painted: its own Tint, not the game piece's Grey
  o.style = "ring"; o.colors.shape.g = 0.7; A:Apply("revenge"); assert(seen[2] == 0.7)
  ns.Styles.Call = call; reset() end},

{"low health hidden by the fight takes no place among the icons of the alerts that are seen; it stands beyond them", function()
  reset()
  for _, k in ipairs({"execute", "lowHealth"}) do DB:Alert(k).showIcon = true; A:Frame(k); A:Apply(k) end
  local function iconAt(key) return A:Style(key).icon.calls.SetPoint[4] * DB:Alert(key).size end      -- on screen
  local function near(a, b) return math.abs(a - b) < 1e-6 end
  A:OnAlert("lowHealth", true, { threshold = 35, veiled = true })     -- a fight: up all along, seen only while health is low
  assert(near(iconAt("lowHealth"), 0))
  A:OnAlert("execute", true, { spellID = 5308 })
  assert(near(iconAt("execute"), 0), iconAt("execute")); assert(near(iconAt("lowHealth"), 110), iconAt("lowHealth"))
  A:OnAlert("lowHealth", true, { threshold = 35 })                    -- the fight is over, health still low: seen for sure, so in the row
  assert(near(iconAt("execute"), -55) and near(iconAt("lowHealth"), 55))
  A:OnAlert("execute", false); A:OnAlert("lowHealth", false) end},
{"two stance hints up together stand side by side as the icons do", function()
  reset(); DB:Alert("revenge").enabled = true
  for _, k in ipairs({"overpower", "revenge"}) do A:Frame(k); A:Apply(k) end
  local function hintAt(key) return A:Style(key).hint.calls.SetPoint[4] * DB:Alert(key).size end      -- on screen
  A:OnAlert("overpower", true, { spellID = 7384, hintStance = 1 }); local alone = hintAt("overpower")
  A:OnAlert("revenge", true, { spellID = 6572 }); assert(hintAt("overpower") == alone)                 -- no hint, no icon: no place taken
  A:OnAlert("revenge", true, { spellID = 6572, hintStance = 2 })                                       -- berserker stance: both ask for another
  assert(math.abs(hintAt("revenge") - hintAt("overpower") - 110) < 1e-6, hintAt("revenge") - hintAt("overpower"))
  A:OnAlert("revenge", true, { spellID = 6572 }); assert(math.abs(hintAt("overpower") - alone) < 1e-6)  -- into defensive stance: Revenge's hint goes
  A:OnAlert("overpower", false); A:OnAlert("revenge", false) end},
{"another alert's icon is not drawn under Gore Drinker's gems", function()
  reset(); showIcons("overpower", "revenge", "goreDrinker")
  for _, k in ipairs({"overpower", "revenge", "goreDrinker"}) do DB:Alert(k).style = "sigil:" .. k; A:Apply(k) end
  A:OnAlert("overpower", true, { spellID = 7384 }); A:OnAlert("revenge", true, { spellID = 6572 }); A:OnAlert("goreDrinker", true, { stacks = 3 })
  local gx, gy = A:GemsAt("goreDrinker")
  for _, k in ipairs({"overpower", "revenge", "goreDrinker"}) do
    local x, y = onScreen(k, "icon")
    local top = y + A:Style(k).icon.calls.SetSize[2] / 2 * DB:Alert(k).size
    assert(math.abs(x - gx) >= 60 or top <= gy - 13, k .. ": icon top " .. top .. " at x " .. x .. ", gems at " .. gx .. ", " .. gy)
  end
  hide("overpower", "revenge", "goreDrinker") end},
{"an alert lifted to make room above the head keeps its icon in the row with the others", function()
  reset(); DB:Alert("interrupt").style = "gameArt"; showIcons("interrupt", "victoryRush")
  DB:Alert("victoryRush").style = "sigil:victoryRush"; A:Apply("victoryRush")
  A:OnAlert("interrupt", true, { spellID = 6552 }); A:OnAlert("victoryRush", true, { spellID = 34428 })
  local ix, iy = onScreen("interrupt", "icon"); local vx, vy = onScreen("victoryRush", "icon")
  assert(A:Frame("victoryRush").calls.SetPoint[5] > 0)                                 -- the sigil itself did step up
  assert(math.abs(ix - vx) >= 60 or math.abs(iy - vy) >= 60, ("interrupt %d,%d victory rush %d,%d"):format(ix, iy, vx, vy))
  DB:Alert("victoryRush").style = "gameArt"; A:Apply("victoryRush")                    -- both game pieces: side by side at the centre
  ix, iy = onScreen("interrupt", "icon"); vx, vy = onScreen("victoryRush", "icon")
  assert(near(iy, 0) and near(vy, 0) and near(math.abs(vx - ix), 110), ("interrupt %d,%d victory rush %d,%d"):format(ix, iy, vx, vy))
  hide("interrupt", "victoryRush") end},
{"only what is seen takes a place in the row: no time to count yet, or drawn at no opacity, takes none", function()
  reset(); showIcons("execute", "overpower")
  local b = DB:Alert("battleShout"); b.enabled, b.showTimer = true, true; A:Frame("battleShout"); A:Apply("battleShout")
  A:OnAlert("execute", true, { spellID = 5308 })
  A:OnAlert("battleShout", true, {}); assert(near(onScreen("execute", "icon"), 0), onScreen("execute", "icon"))     -- missing: no time to show
  A:OnAlert("battleShout", true, { expires = 130, duration = 120 }); assert(near(math.abs(onScreen("execute", "icon")), 55))   -- running out: its time takes a place
  A:OnAlert("battleShout", false); Stub.now = 105; A:Update(105, 0.02)
  DB:Alert("overpower").opacity = 0; A:Apply("overpower"); A:OnAlert("overpower", true, { spellID = 7384 })
  assert(near(onScreen("execute", "icon"), 0), onScreen("execute", "icon"))
  hide("execute", "overpower") end},
{"a stance hint alone takes its place beside another sigil's icon", function()
  reset(); showIcons("revenge"); DB:Alert("overpower").showIcon = false
  for _, k in ipairs({"overpower", "revenge"}) do DB:Alert(k).style = "sigil:" .. k; A:Frame(k); A:Apply(k) end
  A:OnAlert("revenge", true, { spellID = 6572 }); A:OnAlert("overpower", true, { spellID = 7384, hintStance = 1 })
  local hx, hy = onScreen("overpower", "hint"); local rx, ry = onScreen("revenge", "icon")
  assert(math.abs(hx - rx) >= 60 or math.abs(hy - ry) >= 60, ("hint %d,%d icon %d,%d"):format(hx, hy, rx, ry))
  hide("overpower", "revenge") end},
{"an alert that goes keeps its place while it fades; the one that stays moves to the middle", function()
  reset(); showIcons("overpower", "execute")
  A:OnAlert("overpower", true, { spellID = 7384 }); A:OnAlert("execute", true, { spellID = 5308 })
  assert(near(onScreen("overpower", "icon"), -55) and near(onScreen("execute", "icon"), 55))
  A:OnAlert("execute", false)                                     -- fading: still drawn for a moment
  assert(near(onScreen("execute", "icon"), 55) and near(onScreen("overpower", "icon"), 0))
  Stub.now = 105; A:Update(105, 0.02); Stub.now = 110; A:OnAlert("overpower", false); Stub.now = 115; A:Update(115, 0.02)
  A:OnAlert("execute", true, { spellID = 5308 }); assert(near(onScreen("execute", "icon"), 0))      -- back alone: in the middle
  hide("execute") end},
{"low health sounds after a fight although it had sounded before the fight hid it", function()
  reset(); DB:Alert("lowHealth").sound = "bell"; hide("lowHealth"); played = {}
  A:OnAlert("lowHealth", true, { threshold = 35, health = 20 }); assert(#played == 1)       -- low before the pull (or shown by /rb test)
  A:OnAlert("lowHealth", true, { threshold = 35, veiled = true }); assert(#played == 1)     -- the fight hides it
  A:OnAlert("lowHealth", true, { threshold = 35, veiled = true, spellID = 871 }); assert(#played == 1)
  A:OnAlert("lowHealth", true, { threshold = 35, health = 20 }); assert(#played == 2)       -- over, and still low: said again
  A:OnAlert("lowHealth", true, { threshold = 35, health = 18 }); assert(#played == 2)
  hide("lowHealth") end},
{"a low health preview follows the defensive that comes off cooldown", function()
  reset()
  C_Spell = { GetSpellName = function(id) return "spell" .. id end, GetSpellTexture = function(id) return "icon" .. id end }
  local cd = { [871] = 300, [12975] = 0 }
  ns.Detect = { IsKnown = function(id) return id == 871 or id == 12975 end, CooldownLeft = function(id) return cd[id] end }
  local p = A:Preview("lowHealth", widget(), "ring"); A:Update(200, 0.02); assert(p.alert.info.spellID == 12975)
  A:OnAlert("lowHealth", true, { test = true }); A:Update(200.1, 0.02)
  local seen, call = {}, ns.Styles.Call
  ns.Styles.Call = function(st, m, ...) if st == A:Style("lowHealth") then seen[m] = { ... } end return call(st, m, ...) end
  cd[871] = 0; A:OnCooldowns(); A:Update(200.2, 0.02)
  ns.Styles.Call = call
  assert(p.alert.info.spellID == 871, p.alert.info.spellID); assert(seen.SetIcon and seen.SetIcon[1] == "icon871")
  hide("lowHealth"); C_Spell, ns.Detect = nil, nil end},
{"big alerts stand further apart: icons never overlap at any size the settings allow", function()
  reset(); showIcons("overpower", "execute"); DB:Profile().scale = 2
  for _, k in ipairs({"overpower", "execute"}) do DB:Alert(k).size = 2; A:Apply(k) end
  A:OnAlert("overpower", true, { spellID = 7384 }); A:OnAlert("execute", true, { spellID = 5308 })
  local wide = A:Style("execute").icon.calls.SetSize[1] * 4
  assert(onScreen("execute", "icon") - onScreen("overpower", "icon") >= wide, onScreen("execute", "icon") - onScreen("overpower", "icon"))
  hide("overpower", "execute") end},
{"making room builds no defaults in a fight", function()
  reset(); showIcons("overpower", "execute", "interrupt", "victoryRush", "lowHealth")
  local all = {"overpower", "execute", "interrupt", "victoryRush", "lowHealth"}
  for _, k in ipairs(all) do A:OnAlert(k, true, {}) end; hide(unpack(all))       -- the first time may look things up
  local n, real = 0, DB.Defaults
  DB.Defaults = function(...) n = n + 1; return real(...) end
  for _, k in ipairs({"overpower", "execute", "interrupt", "victoryRush", "lowHealth"}) do A:OnAlert(k, true, {}) end
  DB.Defaults = real; assert(n == 0, n)
  hide("overpower", "execute", "interrupt", "victoryRush", "lowHealth") end},
{"an alert that has a piece of the sigil set starts on it: at its game piece's size and place, and off", function()
  reset()
  local was = { overpower = { 0.9, 0.68, "left", true }, revenge = { 0.9, 0.75, "right", true }, execute = { 1.25, 0.6, "both", true },
                victoryRush = { 0.9, 0.75, "both", true }, interrupt = { 1.25, 0.75, "both", true }, goreDrinker = { 0.65, 0.75, "left", false },
                enrage = { 0.65, 0.71, "right", false }, battleShout = { 0.9, 0.68, "both", true }, shieldWall = { 0.65, 0.75, "both", true },
                lowHealth = { 1.25, 0.75, "both", false } }
  local n = 0
  for _, e in ipairs(ns.SIGIL) do
    local a, w = DB:Alert(e.alert), was[e.alert]; n = n + 1
    assert(a.style == "sigil:" .. e.alert, e.alert .. " starts on " .. tostring(a.style))
    assert(ns.Styles.DefaultFor(ns.Data.BY_KEY[e.alert]) == a.style and ns.Styles.GameDefault(ns.Data.BY_KEY[e.alert]) == "gameArt")
    -- everything else as its game piece had it: the sigils were drawn to those sizes
    assert(a.x == 0 and a.y == 0 and a.size == w[1] and a.opacity == w[2] and a.side == w[3] and a.recolor == w[4], e.alert)
    assert(a.showIcon == false and a.showTimer == false and a.fadeOut == false and a.tintSigil == false, e.alert)
  end
  assert(n == 10 and DB:Alert("goreDrinker").gemY == -37)
  -- an alert without one keeps its design and its place in its row
  local l, t, q = DB:Alert("lastStand"), DB:Alert("thunderClap"), DB:Alert("queued")
  assert(l.style == "square" and l.x == -35 and l.y == -240 and t.style == "bar" and t.x == 300 and q.x == 105 and q.y == -150)
  -- still nothing on screen after an install; a preset switches its alerts on in the new look
  for _, def in ipairs(ns.Data.ALERTS) do assert(DB:Alert(def.key).enabled == false, def.key) end
  assert(DB:Create("Arms", nil, "arms") == true)
  local o = RagebornDB.profiles.Arms.alerts.overpower; assert(o.enabled == true and o.style == "sigil:overpower")
  -- a client that lacks a sigil's file falls back to the game piece
  local real = ns.Styles.Get
  ns.Styles.Get = function(key) if key == "sigil:execute" then return nil end return real(key) end
  local d = DB.Defaults().alerts; ns.Styles.Get = real
  assert(d.execute.style == "gameArt" and d.execute.size == 1.25 and d.overpower.style == "sigil:overpower") end},
{"the new default changes nothing on screen: an alert that is on keeps its design, one that is off and untouched takes its sigil", function()
  RagebornDB = { profiles = { P = { preset = "standard", defaultsV = 17, alerts = {
    overpower = { enabled = true, style = "gameArt" },                          -- on: stays as it is drawn
    execute = { enabled = true },                                               -- on, in a text that names no design: the default it had
    revenge = { enabled = false, style = "gameArt" },                           -- off and as the defaults made it
    enrage = { enabled = false },
    victoryRush = { enabled = false, style = "gameArt", size = 1.5 },           -- off, but the player set its game piece up
    interrupt = { enabled = false, style = "gameArt", colors = { game = { r = 0, g = 1, b = 0 } } },
    lowHealth = { enabled = false, style = "gameArt", x = 40 },
    battleShout = { enabled = false, style = "ring" },                          -- a design the player chose
    shieldWall = { enabled = true, style = "sigil:shieldWall" },
    lastStand = { enabled = false } } } }, chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm")
  local function style(key) return DB:Alert(key).style end
  assert(style("overpower") == "gameArt" and style("execute") == "gameArt", style("execute"))
  assert(style("revenge") == "sigil:revenge" and style("enrage") == "sigil:enrage", style("revenge"))
  assert(style("victoryRush") == "gameArt" and style("interrupt") == "gameArt" and style("lowHealth") == "gameArt")
  assert(style("battleShout") == "ring" and style("shieldWall") == "sigil:shieldWall" and style("lastStand") == "square")
  -- not named at all: at its defaults, so on if the standard set has it on, and then on its game piece
  local on = ns.Data.BY_KEY.goreDrinker.defaultOn == true
  assert(DB:Alert("goreDrinker").enabled == on and DB:Alert("goreDrinker").style == (on and "gameArt" or "sigil:goreDrinker"))
  assert(DB:Profile().defaultsV == 18)
  -- once only: a game piece picked afterwards stays, on or off
  DB:Alert("revenge").style = "gameArt"; DB:Init("Bob-Realm"); assert(style("revenge") == "gameArt")
  reset() end},
{"a damaged profile from before the sigils is still that older profile: what comes back on is on its game piece", function()
  -- the alerts are gone: the preset's set comes back, as the version that saved it drew it
  RagebornDB = { profiles = { P = { preset = "fury", defaultsV = 17 } }, chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm")
  local function style(key) return DB:Alert(key).style end
  assert(DB:Alert("execute").enabled == true and style("execute") == "gameArt" and style("enrage") == "gameArt", style("execute"))
  assert(DB:Alert("overpower").enabled == false and style("overpower") == "sigil:overpower" and DB:Profile().defaultsV == 18)
  -- one alert is no table any more: it comes back at its defaults, on its game piece if those have it on
  RagebornDB = { profiles = { P = { preset = "fury", defaultsV = 17, alerts = { execute = false, revenge = "x", enrage = { enabled = true } } } }, chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm")
  for _, key in ipairs({ "execute", "revenge" }) do
    local on = ns.Data.BY_KEY[key].defaultOn == true
    assert(DB:Alert(key).enabled == on and style(key) == (on and "gameArt" or "sigil:" .. key), key .. " " .. style(key))
  end
  assert(style("enrage") == "gameArt")
  -- a profile that was never saved (no marker, no alerts) is new: the sigils
  RagebornDB = { profiles = { P = { preset = "fury" } }, chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm"); assert(DB:Alert("execute").enabled == true and style("execute") == "sigil:execute")
  -- alerts without a marker: saved by the first betas, an older profile like any other
  RagebornDB = { profiles = { P = { alerts = { execute = { enabled = true }, overpower = { enabled = false } } } }, chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm"); assert(style("execute") == "gameArt" and style("overpower") == "sigil:overpower")
  reset() end},
}

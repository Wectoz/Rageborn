-- A profile as text, between clients: each client here is its own copy of the addon, with the
-- designs loaded (the game's art decides the defaults) and its own idea of which art files
-- the game has. The reader can be a released version: tests/fixtures/Database-0.4.2.lua is
-- that version's Database.lua, and its Import is what players who haven't updated run.
local realCreateFrame = CreateFrame
-- missing: file -> true for the pieces of art this client lacks; database: another Database.lua
local function client(missing, database)
  missing = missing or {}
  CreateFrame = function()
    local f = Stub.widget()
    f.CreateTexture = function() return { SetTexture = function(_, file) return not missing[file] end } end
    return f
  end
  local ns = Stub.load("Util.lua", {})
  for _, f in ipairs({ "Locale.lua", "Data.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "FxList.lua", "Styles.lua" }) do Stub.load(f, ns) end
  for _, file in pairs(ns.Styles.OWN_ART) do ns.Styles.FileExists(file) end      -- asked once and remembered: now, with this client's answer
  for file in pairs(missing) do ns.Styles.FileExists(file) end
  -- a released version came with its own designs file, where the default was the game piece
  if database then ns.Styles.DefaultFor = ns.Styles.GameDefault end
  assert(loadfile(database or "Rageborn/Database.lua"))("Rageborn", ns)
  CreateFrame = realCreateFrame
  return ns
end
-- each client has its own saved settings
local function on(ns, saved) RagebornDB = saved; ns.DB:Init("Bob-Realm"); return ns.DB end
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
-- the text read by a client with nothing saved; the profile it makes, without what is never shared
local function read(ns, text)
  local senders = RagebornDB
  local DB = on(ns, nil); assert(DB:Import("In", text) == true, text:sub(1, 80))
  local p = RagebornDB.profiles.In; p.window, p.minimap = nil, nil
  RagebornDB = senders        -- back at the sender's computer
  return p
end
local function shared(p) local c = {}; for k, v in pairs(p) do if k ~= "window" and k ~= "minimap" then c[k] = v end end return c end
local seed
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return math.floor(seed / 65536) % n + 1 end
local STYLES = { "square", "ring", "gameArt", "bar", "vignette", "arcs", "paint:execute_side1", "sigil:overpower" }
local KINDS = { "game", "sigil", "painted", "shape" }
local GLOWS = { "procLoop", "ants", "pulse", "flames", "embers", "warcry" }
-- a profile changed the way the settings window changes one
local function changed(ns, edits)
  local DB = on(ns, nil); DB:ApplyPreset(DB.PRESETS[rnd(#DB.PRESETS)]); local p = DB:Profile()
  for _ = 1, edits do
    local a, what = p.alerts[ns.Data.ALERTS[rnd(#ns.Data.ALERTS)].key], rnd(20)
    if what == 1 then a.enabled = not a.enabled elseif what == 2 then a.x, a.y = rnd(1600) - 800, rnd(800) - 400
    elseif what == 3 then a.colors[KINDS[rnd(4)]] = { r = rnd(256) / 256, g = rnd(100) / 100, b = 0.5 } elseif what == 4 then a.size = 0.5 + rnd(150) / 100
    elseif what == 5 then a.opacity = (rnd(101) - 1) / 100 elseif what == 6 then a.onScreen = not a.onScreen
    elseif what == 7 then a.style = STYLES[rnd(#STYLES)] elseif what == 8 then a.glowColor = { r = rnd(1000) / 1000, g = 0.5, b = 0 }
    elseif what == 9 then a.showTimer = not a.showTimer elseif what == 10 then a.threshold = rnd(100)
    elseif what == 11 then a.sound, p.sounds = "bell", true elseif what == 12 then p.scale, a.side = 0.5 + rnd(150) / 100, "left"
    elseif what == 13 then p.iconAll, p.timerAll = rnd(2) == 1, rnd(2) == 1 elseif what == 14 then p.critSound, p.consPatch = "bell", "later"
    elseif what == 15 then a.gemX, a.gemY, a.boost = rnd(100) - 50, rnd(100) - 50, rnd(100) / 100
    elseif what == 16 then p.glowEveryMacroSpell, a.glowOpacity = true, rnd(100) / 100
    -- newer settings: a button effect (or the plain glow back), its Tint, Tint on art, the short list, the raid-ready check
    elseif what == 17 then a.glowStyle = GLOWS[rnd(#GLOWS)] elseif what == 18 then a.glowTint = not a.glowTint
    elseif what == 19 then a.tintSigil, a.tintPainted, a.recolor = rnd(2) == 1, rnd(2) == 1, rnd(2) == 1
    else p.knownOnly, p.ready.enabled, p.ready.minutes, p.ready.x = rnd(2) == 1, rnd(2) == 1, rnd(10), rnd(400) - 200 end
  end
  return DB, p
end
-- what a text can't carry exactly: a colour is written to three decimals
local function rounded(p)
  for _, a in pairs(p.alerts) do
    for _, c in ipairs({ a.glowColor, a.colors.game, a.colors.sigil, a.colors.painted, a.colors.shape }) do
      for _, k in ipairs({ "r", "g", "b" }) do c[k] = math.floor(c[k] * 1000 + 0.5) / 1000 end
    end
  end
  return p
end
-- A profile nobody has touched, on that preset, as this client makes it
local function untouched(ns, preset)
  local senders = RagebornDB
  local DB = on(ns, nil); DB:ApplyPreset(preset); local p = ns.U.DeepCopy(DB:Profile())
  RagebornDB = senders
  return p
end
-- What a released version makes of a text: of the settings it knows, each one the sender set
-- arrives, and each one the sender left alone is the reader's own default (the defaults are
-- not the same in every version). The one colour of old is not looked at: this version keeps
-- a colour for each kind of design, which 0.4.2 has no place for. Returns what went wrong.
local function arrived(got, sent, mine, theirs, path)
  for k, v in pairs(got) do
    local where = path .. "." .. tostring(k)
    if k == "color" then                                                    -- not carried
    elseif type(v) == "table" and type(sent[k]) == "table" and not (sent[k].r and v.r) then
      local wrong = arrived(v, sent[k], type(mine[k]) == "table" and mine[k] or {}, type(theirs[k]) == "table" and theirs[k] or {}, where)
      if wrong then return wrong end
    elseif not (same(v, sent[k]) or same(sent[k], mine[k]) and same(v, theirs[k])) then
      return where
    end
  end
end

return {
{"the art a client has decides defaults: the sigil, without its file the game piece, without that a shape", function()
  local with = client(); local piece, sigil = with.Styles.OWN_ART.overpower, with.Styles.Get("sigil:overpower").file
  on(with, nil); assert(with.DB:Alert("overpower").style == "sigil:overpower" and with.DB:Alert("overpower").size == 0.9)
  local noPiece = client({ [piece] = true })       -- the sigil ships with the addon: the game's own file doesn't matter to it
  on(noPiece, nil); assert(noPiece.DB:Alert("overpower").style == "sigil:overpower" and noPiece.DB:Alert("overpower").x == 0)
  local noSigil = client({ [sigil] = true })
  on(noSigil, nil); assert(noSigil.DB:Alert("overpower").style == "gameArt" and noSigil.DB:Alert("overpower").size == 0.9)
  local lacks = client({ [piece] = true, [sigil] = true })
  on(lacks, nil); assert(lacks.DB:Alert("overpower").style == "arcs" and lacks.DB:Alert("overpower").size == 1) end},
{"between two clients alike, and to released 0.4.2, the profile arrives as it was sent", function()
  local sender, reader, old = client(), client(), client(nil, "tests/fixtures/Database-0.4.2.lua")
  seed = 3
  for round = 1, 40 do
    local DB, p = changed(sender, rnd(45)); local text = DB:Export(); local sent = rounded(shared(sender.U.DeepCopy(p)))
    assert(not text:find("[^\33-\126]"))
    assert(same(read(reader, text), sent), "this version, round " .. round)
    local wrong = arrived(read(old, text), sent, untouched(sender, p.preset), untouched(old, p.preset), "profile")
    assert(not wrong, "0.4.2, round " .. round .. ": " .. tostring(wrong))
  end end},
{"a text with everything in it, as 0.4.2 wrote, still imports; exported again it is short", function()
  local ns = client(); local DB = on(ns, nil)
  local f = assert(io.open("tests/fixtures/profile-0.4.2.txt")); local old = f:read("*a"); f:close()
  assert(#old > 11000 and DB:Import("Old", old) == true); local p = RagebornDB.profiles.Old
  assert(p.preset == "fury" and p.scale == 1.35 and p.critSound == "bell" and p.sounds == true)
  local e = p.alerts.execute
  assert(e.style == "gameArt" and e.size == 1.5 and e.x == -212 and e.y == 40 and e.colors.game.g == 0.25 and e.color == nil and e.showName == true)
  assert(p.alerts.overpower.enabled == true and p.alerts.deathWish.glowColor.b == 0.3 and p.alerts.sunder.enabled == false)
  -- (longer than it was: each alert that is on names its game piece, now that the sigil is the default)
  local text = DB:Export("Old"); assert(#text < 600, #text); assert(DB:Import("Again", text) == true)
  assert(same(RagebornDB.profiles.Again, p))
  -- and 0.4.2 itself, given its own long text or the short one, makes the same profile
  -- (but for the one colour of old, which the short text has per kind of design, and the
  -- marker: the short text carries this version's, and 0.4.2 keeps the newer one)
  local released = client(nil, "tests/fixtures/Database-0.4.2.lua")
  local long, short = read(released, old), read(released, text)
  assert(long.alerts.execute.color.g == 0.25 and long.defaultsV == 16 and short.defaultsV == ns.DB.Defaults().defaultsV)
  for _, made in ipairs({ long, short }) do
    made.defaultsV = nil
    for _, a in pairs(made.alerts) do a.color = nil end
  end
  assert(same(long, short)) end},
{"a typical profile is under a thousand characters; a setting copied to every alert can pass Discord's 2000", function()
  local ns = client(); seed = 5
  -- (each alert that is on and has a sigil names its design: some 35 characters apiece)
  for _ = 1, 10 do local DB = changed(ns, 12); assert(#DB:Export() < 1000, #DB:Export()) end
  local DB = on(ns, nil); DB:ApplyPreset("fury")
  -- "Apply to all" with a glow colour and opacity, as the alert page offers
  for _, a in pairs(DB:Profile().alerts) do a.glowColor, a.glowOpacity = { r = 0.25, g = 0.5, b = 0.75 }, 0.5 end
  local text = DB:Export(); assert(#text > 2000 and #text < 3000, #text)
  assert(same(read(client(), text), shared(DB:Profile()))) end},
{"a colour is written to three decimals: what the colour picker hands over is three times as long", function()
  local ns = client(); local DB = on(ns, nil); local e = DB:Alert("execute")
  e.colors.sigil = { r = 0.81230002641677856, g = 0.062745101749897, b = 1 }; e.glowColor.b = 0.33333334326744
  local text = DB:Export(); assert(text:find("colors=(sigil=(b=1,g=0.063,r=0.812))", 1, true) and text:find("b=0.333,", 1, true), text)
  assert(e.colors.sigil.r == 0.81230002641677856)        -- the profile itself keeps what was picked
  local got = read(client(), text).alerts.execute; assert(got.colors.sigil.r == 0.812 and got.colors.sigil.g == 0.063 and got.glowColor.b == 0.333)
  assert(same(got.colors.game, e.colors.game) and same(got.colors.painted, e.colors.painted))      -- the kinds left alone: the defaults
  -- a colour left alone is not written, rounded or not
  DB = on(ns, nil); assert(DB:Export() == "RB1:(alerts=(),defaultsV=" .. DB:Profile().defaultsV .. ",glowFx=" .. DB:Profile().glowFx .. ",preset='empty')") end},
{"what the sender never touched takes the reader's own defaults; what was set arrives", function()
  -- the reader lacks Revenge's sigil and its piece of the game's art: its Revenge is the arcs, in the row
  local sender = client(); local piece, sigil = sender.Styles.OWN_ART.revenge, sender.Styles.Get("sigil:revenge").file
  local reader = client({ [piece] = true, [sigil] = true })
  local DB = on(sender, nil); DB:ApplyPreset("arms"); DB:Alert("execute").size = 1.4
  local got = read(reader, DB:Export())
  assert(got.alerts.revenge.enabled == false and got.alerts.revenge.style == "arcs" and got.alerts.revenge.size == 1)     -- off at the sender, never set up
  assert(got.alerts.execute.size == 1.4 and got.alerts.execute.style == "sigil:execute")
  assert(got.alerts.overpower.enabled == true and got.alerts.overpower.style == "sigil:overpower")       -- on: its design is said
  -- the sender chose a design, a size and a place for it: those arrive whatever the reader's default
  local o = DB:Alert("revenge"); o.style, o.size, o.x = "ring", 1.2, 60
  got = read(reader, DB:Export()).alerts.revenge; assert(got.style == "ring" and got.size == 1.2 and got.x == 60) end},
{"a button glow put back on the plain proc loop by hand arrives so: the text says the effects have been met", function()
  local sender, reader = client(), client(); local DB = on(sender, nil)
  assert(DB:Alert("execute").glowStyle == "flames" and DB:Profile().glowFx == 1)
  DB:Alert("execute").glowStyle = "procLoop"                                -- the plain glow, as before the effects
  local o = DB:Alert("overpower"); o.glowColor = { r = 0, g = 0, b = 1 }    -- a colour, with Tint left unticked
  local text = DB:Export(); assert(text:find("glowFx=1", 1, true), text)
  local got = read(reader, text)
  assert(got.alerts.execute.glowStyle == "procLoop" and got.glowFx == 1)
  assert(got.alerts.overpower.glowStyle == "riposte" and got.alerts.overpower.glowTint == false and got.alerts.overpower.glowColor.b == 1)
  -- a text from before the effects (it names none): its glows take their effects, as a saved profile's do
  got = read(reader, "RB1:(alerts=(execute=(enabled=t,glowStyle='procLoop'),rend=(enabled=t,glowStyle='ants')),defaultsV=16,preset='fury')")
  assert(got.alerts.execute.glowStyle == "flames" and got.alerts.rend.glowStyle == "ants") end},
{"the raid-ready check's settings travel one by one, not as a block", function()
  local sender = client(); local DB = on(sender, nil)
  DB:Profile().ready.enabled = true
  local text = DB:Export(); assert(text:find("ready=(enabled=t)", 1, true), text)
  DB:Profile().ready.minutes, DB:Profile().ready.elixirs = 8, 3; text = DB:Export()
  assert(text:find("ready=(elixirs=3,enabled=t,minutes=8)", 1, true), text)
  local got = read(client(), text).ready
  assert(got.enabled == true and got.minutes == 8 and got.elixirs == 3 and got.flask == true and got.y == DB:Profile().ready.y) end},
{"what this version has no use for is not written: an alert or setting from another version", function()
  local ns = client(); local DB = on(ns, nil); local p = DB:Profile()
  p.alerts.future = { a = { b = { c = { d = { e = { f = { g = 1 } } } } } } }      -- nested deeper than a text may be
  p.alerts.execute.later, p.someday, p.alerts.execute.size = { deep = { er = 1 } }, "x", 1.4
  p.alerts.execute.colors.game.a = 0.5
  local text = DB:Export(); assert(not text:find("future") and not text:find("later") and not text:find("someday") and not text:find("a=0.5"), text)
  assert(text:find("execute=(enabled=f,size=1.4)", 1, true) and DB:Import("In", text) == true)
  assert(p.alerts.future.a.b ~= nil and p.someday == "x") end},        -- the saved profile keeps them
{"a marker no text can carry (1e999 in a file edited by hand) counts as up to date", function()
  local ns = client()
  for _, marker in ipairs({ math.huge, -math.huge, 0 / 0 }) do
    local DB = on(ns, { profiles = { Odd = { defaultsV = marker, preset = "empty", alerts = { demoShout = { enabled = true } } } }, chars = {} })
    local text = DB:Export("Odd"); assert(text:find("defaultsV=" .. ns.DB.Defaults().defaultsV, 1, true), text)
    assert(DB:Import("In", text) == true and DB:Use("Odd") == true)
    assert(RagebornDB.profiles.Odd.defaultsV == ns.DB.Defaults().defaultsV)
    assert(RagebornDB.profiles.Odd.alerts.demoShout.enabled == true and RagebornDB.profiles.In.alerts.demoShout.enabled == true)
  end end},
{"a profile from before the sigils on a client that lacks a game piece: what is on stays as 0.5.0 drew it, saved whole or read from a text", function()
  local piece = client().Styles.OWN_ART.shieldWall
  local released, now = client({ [piece] = true }, "tests/fixtures/Database-0.5.0.lua"), client({ [piece] = true })
  for _, preset in ipairs({ "prot", "arms" }) do        -- Shield Wall on, and off
    local text = "RB1:(alerts=(),defaultsV=17,glowFx=1,preset='" .. preset .. "')"
    local was = read(released, text); local w = was.alerts.shieldWall
    assert(w.style == "square" and w.x == -35 and w.y == -240 and w.showIcon == true and w.showTimer == true and was.alerts.lastStand.x == -105)
    local fresh = untouched(now, preset).alerts
    assert(fresh.shieldWall.style == "sigil:shieldWall" and fresh.lastStand.x == -35)       -- a new profile here: the sigil, and the row closes up
    local whole = on(now, { profiles = { P = now.U.DeepCopy(was) }, chars = { ["Bob-Realm"] = "P" } }):Profile()
    for i, got in ipairs({ read(now, text), whole }) do
      for key, a in pairs(was.alerts) do
        local g = got.alerts[key]
        if a.enabled or not fresh[key].style:find("^sigil:") then
          for k, v in pairs(a) do assert(same(g[k], v), preset .. " " .. i .. " " .. key .. "." .. k .. ": " .. tostring(g[k])) end
        else        -- off and never set up: the sigil, as a new profile has it
          assert(same(g, fresh[key]), preset .. " " .. i .. " " .. key)
        end
      end
    end
  end end},
{"an alert that is on names its design in the text, so a version from before the sigils draws the same; off, it is left to the reader", function()
  local sender, reader, old = client(), client(), client(nil, "tests/fixtures/Database-0.5.0.lua")
  local DB = on(sender, nil); DB:ApplyPreset("fury")
  local text = DB:Export(); assert(text:find("execute=(enabled=t,style='sigil:execute')", 1, true) and not text:find("overpower"), text)
  assert(#text < 420, #text)
  local got, mine = read(old, text), DB:Profile()
  for key, a in pairs(mine.alerts) do
    if a.enabled then assert(got.alerts[key].style == a.style and got.alerts[key].enabled == true, key .. " " .. tostring(got.alerts[key].style)) end
  end
  assert(got.alerts.overpower.style == "gameArt" and got.alerts.overpower.enabled == false)
  assert(same(read(reader, text), shared(mine)))
  -- and back: what 0.5.0 writes (its game pieces go unsaid) is read as it drew it, whatever marker it kept
  for _, marker in ipairs({ 17, 18 }) do
    local OLD = on(old, { profiles = { P = { defaultsV = marker, preset = "arms", alerts = { execute = { enabled = true, style = "gameArt", size = 1.4 } } } }, chars = { ["Bob-Realm"] = "P" } })
    text = OLD:Export(); assert(text:find("defaultsV=" .. marker, 1, true) and not text:find("style"), text)
    got = read(reader, text).alerts
    assert(got.execute.style == "gameArt" and got.execute.size == 1.4 and got.overpower.style == "gameArt" and got.overpower.enabled == true, marker)
    assert(got.revenge.style == "sigil:revenge" and got.revenge.enabled == false)        -- off there: this version's default
  end end},
{"exporting changes nothing in the saved settings, in use or not", function()
  local ns = client(); seed = 9
  local DB, p = changed(ns, 30); RagebornDB.profiles.Stale = { scale = 1.2, alerts = { overpower = { enabled = true, style = "ring", showTimer = true } } }
  local before = ns.U.DeepCopy(RagebornDB)
  DB:Export(); DB:Export("Stale"); assert(same(before, RagebornDB) and p == DB:Profile()) end},
}

local ns = Stub.load("Util.lua", {})
Stub.load("Data.lua", ns)
Stub.load("Database.lua", ns)
local DB = ns.DB
local function fresh(saved) RagebornDB = saved; DB:Init("Bob-Realm") end
-- the frame the database makes at its first Init to hear talent changes and the end of a fight
local watcher, realCreateFrame = nil, CreateFrame
CreateFrame = function() watcher = Stub.widget(); return watcher end
fresh(nil); CreateFrame = realCreateFrame
local spec, combat, said = nil, false, nil
ns.Detect = { Spec = function() return spec end, InCombat = function() return combat end }
ns.L = setmetatable({}, { __index = function(_, k) return k end }); ns.Say = function(t) said = t end
local function event(name) watcher.scripts.OnEvent(watcher, name) end
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
local function refused(text, err)
  local ok, why = DB:Import("In", text); assert(ok == false and why == (err or "ERR_IMPORT"), tostring(text):sub(1, 40))
  assert(RagebornDB.profiles.In == nil)
end
return {
{"each preset enables exactly its alerts; Empty none; Standard the defaults", function()
  fresh(nil)
  for _, key in ipairs(DB.PRESETS) do
    assert(DB:Create(key, nil, key) == true); local alerts = RagebornDB.profiles[key].alerts
    for _, def in ipairs(ns.Data.ALERTS) do
      local want = def.defaultOn
      if key ~= "standard" then want = DB.PRESET_ALERTS[key][def.key] == true end
      assert(alerts[def.key].enabled == want, key .. " " .. def.key)
      assert(key ~= "empty" or alerts[def.key].enabled == false)
    end
  end
  local P = RagebornDB.profiles
  assert(P.prot.alerts.revenge.enabled and not P.prot.alerts.overpower.enabled and P.prot.alerts.battleShout.enabled)
  assert(P.arms.alerts.overpower.enabled and not P.arms.alerts.revenge.enabled and P.arms.alerts.lowHealth.enabled)
  assert(P.fury.alerts.deathWish.enabled and not P.fury.alerts.sunder.enabled and P.fury.alerts.interrupt.enabled)
  assert(P.arms.scale == 1 and P.arms.alerts.overpower.size == 0.9) end},
{"a preset may name alerts this version doesn't have", function()
  fresh(nil); DB.PRESET_ALERTS.arms.notYetMade = true; assert(DB:Create("A", nil, "arms") == true)
  assert(RagebornDB.profiles.A.alerts.notYetMade == nil); DB.PRESET_ALERTS.arms.notYetMade = nil end},
{"an unknown preset is refused and creates nothing", function()
  fresh(nil); assert(select(2, DB:Create("X", nil, "nope")) == "ERR_NO_PRESET"); assert(RagebornDB.profiles.X == nil)
  assert(select(2, DB:ApplyPreset("nope")) == "ERR_NO_PRESET"); assert(select(2, DB:ApplyPreset(nil)) == "ERR_NO_PRESET") end},
{"an alert a later version adds is off in a profile made from a preset that doesn't name it, on where it does, default on the standard set", function()
  fresh(nil); assert(DB:Create("Bare", nil, "empty") and DB:Create("Tank", nil, "prot") and DB:Create("Plain", nil, "standard"))
  for _, name in ipairs({ "Bare", "Tank", "Plain" }) do       -- as an older version saved them: without these two alerts
    RagebornDB.profiles[name].alerts.clapPull, RagebornDB.profiles[name].alerts.overpower = nil, nil
  end
  DB:Use("Bare"); assert(DB:Alert("clapPull").enabled == false and DB:Alert("overpower").enabled == false)
  assert(DB:Alert("clapPull").style ~= nil and DB:Alert("clapPull").colors.shape.r ~= nil)           -- the rest from the defaults
  DB:Use("Tank"); assert(DB:Alert("clapPull").enabled == true and DB:Alert("overpower").enabled == false)
  DB:Use("Plain"); assert(DB:Alert("clapPull").enabled == true and DB:Alert("overpower").enabled == true) end},
{"a profile saved before presets were remembered is taken for the preset it matches; one whose alerts are lost gets its preset's set", function()
  fresh(nil); assert(DB:Create("Bare", nil, "empty") and DB:Create("Mine", nil, "prot"))
  local bare, mine = RagebornDB.profiles.Bare, RagebornDB.profiles.Mine
  bare.preset, bare.alerts.clapPull = nil, nil                -- as an older version saved it
  mine.preset, mine.alerts.clapPull, mine.alerts.rend.enabled = nil, nil, true      -- a set of the player's own
  DB:Use("Bare"); assert(DB:Profile().preset == "empty" and DB:Alert("clapPull").enabled == false)
  DB:Use("Mine"); assert(DB:Profile().preset == "standard" and DB:Alert("clapPull").enabled == ns.Data.BY_KEY.clapPull.defaultOn)
  bare.alerts = false; DB:Use("Bare")
  for _, def in ipairs(ns.Data.ALERTS) do assert(DB:Alert(def.key).enabled == false, def.key) end end},
{"a saved value of the wrong type is put right, and a marker that is no number doesn't stop the profile loading", function()
  fresh(nil); local p = DB:Profile()
  p.defaultsV, p.scale, p.alerts.execute.size, p.alerts.execute.color, p.alerts.execute.colors.game = "14", "large", false, "red", "red"
  p.alerts.overpower.showTimer = true
  assert(DB:Use(DB:Current()) == true); p = DB:Profile()
  assert(p.defaultsV == 18 and p.scale == 1 and p.alerts.execute.size == 1.25 and p.alerts.execute.colors.game.r == 1 and p.alerts.execute.color == nil)
  assert(p.alerts.overpower.showTimer == true)                -- nothing "brought up" again
  p.defaultsV = 99; DB:Use(DB:Current()); assert(DB:Profile().defaultsV == 99) end},     -- a newer version's marker stays
{"the target's bars sit side by side, clear of each other and inside a 768 by 1024 screen", function()
  fresh(nil); local xs = {}
  for _, key in ipairs({ "sunder", "rend", "demoShout", "thunderClap" }) do
    local a = DB:Alert(key)
    if a.style == "bar" then
      assert(a.y - 32 >= -384 and math.abs(a.x) + 95 <= 512, key)        -- a bar reaches 95 to a side and 32 down
      for _, x in ipairs(xs) do assert(math.abs(x - a.x) >= 190, key) end
      xs[#xs + 1] = a.x
    end
  end
  assert(#xs == 4) end},
{"ApplyPreset changes only which alerts are on", function()
  fresh(nil); local n = 0; DB:OnChange(function() n = n + 1 end)
  DB:Profile().scale = 1.5; local a = DB:Alert("overpower"); a.size, a.x, a.style, a.colors.shape.r = 1.7, 33, "ring", 0.25
  local before = ns.U.DeepCopy(DB:Profile())
  assert(DB:ApplyPreset("prot") == true and n == 1)
  assert(a.enabled == false and DB:Alert("revenge").enabled == true and DB:Alert("sunder").enabled == true)
  for key, alert in pairs(DB:Profile().alerts) do before.alerts[key].enabled = alert.enabled end
  assert(DB:Profile().preset == "prot"); before.preset = "prot"        -- and the preset it now follows
  assert(same(before, DB:Profile()))
  DB:ApplyPreset("empty"); for _, alert in pairs(DB:Profile().alerts) do assert(alert.enabled == false) end
  DB:ApplyPreset("standard"); assert(a.enabled == true and DB:Alert("sunder").enabled == false and a.size == 1.7) end},
{"export then import gives the same profile, as printable text", function()
  fresh(nil); DB:ApplyPreset("fury"); DB:Profile().scale = 1.35; DB:Profile().critSound = "bell"
  local a = DB:Alert("execute"); a.size, a.x, a.y, a.style, a.colors.painted.g, a.opacity, a.showName = 1.25, -212.5, 40, "paint:execute_side1", 0.375, 1 / 3, true
  DB:Profile().alerts.removedAlert = { size = 2 }; DB:Profile().window.x = 77
  local text = DB:Export(); assert(text:find("^RB1:%(") and not text:find("[^\33-\126]") and not text:find("window"))
  assert(DB:Import(" Copy ", text) == true); local copy = RagebornDB.profiles.Copy
  assert(copy.window.x == 0 and copy.alerts.removedAlert == nil)
  copy.window.x = 77; DB:Profile().alerts.removedAlert = nil; assert(same(copy, DB:Profile()))
  assert(DB:Import("Wrapped", " " .. text:sub(1, 200) .. "\r\n  " .. text:sub(201) .. "\n") == true)
  assert(same(RagebornDB.profiles.Wrapped.alerts, copy.alerts))
  assert(DB:Export("Copy") == DB:Export()); assert(select(2, DB:Export("Nope")) == "ERR_NO_PROFILE") end},
{"a shared text holds only what differs from the defaults: short enough for a chat message", function()
  fresh(nil); assert(DB:Export() == "RB1:(alerts=(),defaultsV=" .. DB:Profile().defaultsV .. ",preset='empty')")
  DB:ApplyPreset("fury"); assert(DB:Export() == "RB1:(alerts=(),defaultsV=" .. DB:Profile().defaultsV .. ",preset='fury')")
  -- an alert the text names says whether it is on, even when that is what its preset says
  local e, o, r = DB:Alert("execute"), DB:Alert("overpower"), DB:Alert("racial")
  e.size, o.x = 1.5, 120; r.enabled = false
  local text = DB:Export(); assert(#text < 200, #text)
  assert(text:find("execute=(enabled=t,size=1.5)", 1, true) and text:find("overpower=(enabled=f,x=120)", 1, true))
  assert(text:find("racial=(enabled=f)", 1, true) and not text:find("revenge") and not text:find("scale"))
  -- a colour goes whole; an opacity takes "Show on screen" with it (alone, it reads as the old switch)
  e.colors.game.g = 0.25; assert(r.onScreen == false); r.opacity = 0.5; text = DB:Export()
  assert(text:find("colors=%(game=%(b=[%d%.]+,g=0.25,r=[%d%.]+%)%)") and text:find("racial=(enabled=f,onScreen=f,opacity=0.5)", 1, true))
  assert(DB:Import("Copy", text) == true); local copy = RagebornDB.profiles.Copy
  assert(copy.alerts.racial.onScreen == false and copy.alerts.racial.opacity == 0.5 and copy.alerts.revenge.enabled == false)
  copy.window, copy.minimap = DB:Profile().window, DB:Profile().minimap; assert(same(copy, DB:Profile())) end},
{"whatever is changed, export then import gives the profile back", function()
  local styles = { "square", "ring", "gameArt", "bar", "vignette", "paint:execute_side1" }
  local kinds = { "game", "sigil", "painted", "shape" }
  local seed = 7       -- the same changes at every run: a small generator of its own
  local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return math.floor(seed / 65536) % n + 1 end
  for round = 1, 60 do
    fresh(nil); DB:ApplyPreset(DB.PRESETS[rnd(#DB.PRESETS)]); local p = DB:Profile()
    if round % 10 == 0 then p.preset = "aLaterPreset" end
    for _ = 1, rnd(40) do
      local a, what = p.alerts[ns.Data.ALERTS[rnd(#ns.Data.ALERTS)].key], rnd(12)
      if what == 1 then a.enabled = not a.enabled elseif what == 2 then a.x, a.y = rnd(1600) - 800, rnd(800) - 400
      elseif what == 3 then a.colors[kinds[rnd(4)]].g = rnd(100) / 100 elseif what == 4 then a.size = 0.5 + rnd(150) / 100
      elseif what == 5 then a.opacity = (rnd(101) - 1) / 100 elseif what == 6 then a.onScreen = not a.onScreen
      elseif what == 7 then a.style = styles[rnd(#styles)] elseif what == 8 then a.glowColor = { r = rnd(100) / 100, g = 0.5, b = 0 }
      elseif what == 9 then a.showTimer = not a.showTimer elseif what == 10 then a.threshold = rnd(100)
      elseif what == 11 then a.sound, p.sounds = "bell", true else p.scale, a.side = 0.5 + rnd(150) / 100, "left" end
    end
    local text = DB:Export(); assert(not text:find("[^\33-\126]"))
    assert(DB:Import("Copy", text) == true, round); local copy = RagebornDB.profiles.Copy
    copy.window, copy.minimap = p.window, p.minimap; assert(same(copy, p), round); assert(DB:Export("Copy") == text)
  end end},
{"a profile no character has used since an update is exported as it would be used", function()
  -- from the first betas: icon and timer everywhere, rings for cooldowns, gold glows
  fresh({ profiles = { Old = { scale = 1.2, alerts = { overpower = { enabled = true, showIcon = true, showTimer = true, style = "gameArt" },
          shieldWall = { enabled = true, style = "ring", x = 35, y = -200 }, revenge = { enabled = false, size = 1.4 } } } }, chars = {} })
  local before = ns.U.DeepCopy(RagebornDB.profiles.Old)
  local text = DB:Export("Old"); assert(same(RagebornDB.profiles.Old, before))      -- exporting changes nothing
  assert(DB:Import("In", text) == true); assert(DB:Use("Old") == true)
  local old, new = RagebornDB.profiles.Old, RagebornDB.profiles.In
  new.window, new.minimap = old.window, old.minimap; assert(same(new, old))
  assert(new.scale == 1.2 and new.alerts.revenge.size == 1.4 and new.alerts.shieldWall.style == "square")
  -- saved whole before the preset was remembered: the text names the preset it turns out to be
  local alerts = {}
  for _, def in ipairs(ns.Data.ALERTS) do alerts[def.key] = { enabled = DB.PRESET_ALERTS.prot[def.key] == true } end
  fresh({ profiles = { Tank = { defaultsV = 16, alerts = alerts } }, chars = {} })
  text = DB:Export("Tank"); assert(RagebornDB.profiles.Tank.preset == nil and text:find("preset='prot'", 1, true) and #text < 60, text)
  assert(DB:Import("In", text) == true and DB:Use("Tank") == true)
  RagebornDB.profiles.In.window, RagebornDB.profiles.In.minimap = RagebornDB.profiles.Tank.window, RagebornDB.profiles.Tank.minimap
  assert(same(RagebornDB.profiles.In, RagebornDB.profiles.Tank)) end},
{"a free name: the one asked for, else numbered", function()
  fresh(nil); assert(DB:FreeName("Imported") == "Imported" and DB:FreeName(" Imported ") == "Imported")
  DB:Create("Imported"); assert(DB:FreeName("Imported") == "Imported 2")
  DB:Create("Imported 2"); assert(DB:FreeName("Imported") == "Imported 3" and DB:FreeName("Bob-Realm") == "Bob-Realm 2")
  assert(DB:FreeName("") == "Profile" and DB:FreeName(nil) == "Profile") end},
{"import keeps what it knows, fills the rest, ignores unknown keys and limits numbers", function()
  fresh(nil)
  assert(DB:Import("In", "RB1:(junk=(a=(b=(c=1))),scale=9,sounds=f,alerts=(nope=(size=1),overpower=(size=-3,sound='b%65ll',color=(r=7))))") == true)
  local p = RagebornDB.profiles.In
  assert(p.junk == nil and p.scale == 2 and p.sounds == false and p.enabled == true and p.alerts.nope == nil)
  local a = p.alerts.overpower; assert(a.size == 0.5 and a.sound == "bell" and a.color == nil and a.colors.game.r == 1 and a.colors.game.g == 0.75 and a.opacity == 0.68)   -- half a colour: the default
  -- a text from before each kind of design had its own colour: the one colour goes to the design it names
  assert(DB:Import("Old", "RB1:(alerts=(overpower=(style='sigil:overpower',tintSigil=t,color=(r=0.1,g=7,b=0.3)),revenge=(color=(r=0.1,g=0.2,b=0.3))))") == true)
  local old = RagebornDB.profiles.Old.alerts
  assert(old.overpower.colors.sigil.r == 0.1 and old.overpower.colors.sigil.g == 1 and old.overpower.colors.game.g == 0.75 and old.overpower.color == nil)
  assert(old.revenge.colors.game.g == 0.2 and old.revenge.colors.sigil.g == 0.66)
  assert(p.alerts.revenge.enabled == true); assert(DB:Import("Bare", "RB1:()") == true) end},
{"import refuses garbage, another version, too much text and wrong types", function()
  fresh(nil)
  for _, text in ipairs({ "", "hello", "RB1", "RB1:", "RB1:(", "RB1:)", "RB1:(scale=1", "RB1:(scale=1)x", "RB1:(scale=1,)",
      "RB1:(=1)", "RB1:(scale)", "RB1:(scale=)", "RB1:(scale=1.2.3)", "RB1:(scale=0x10)", "RB1:(scale=1e999)", "RB1:(scale=nan)",
      "RB1:(scale=loadstring)", "RB1:(critSound='a|b')","RB1:(critSound='a%zz')", "RB1:(critSound='a%4')", "RB1:(critSound='a)",
      "RB1:(critSound=\"a\")", "RB1:{scale=1}", "RB1:(scale=1);os.exit()", "RB1:1", "RB1:t", "RB1:'x'", "rb1:(scale=1)",
      "RB1:(a=" .. ("("):rep(2000), "RB1:(a=" .. ("(a="):rep(20) .. "1" .. (")"):rep(21),
      "RB1:(scale='big')", "RB1:(scale=t)", "RB1:(enabled=1)", "RB1:(alerts=3)", "RB1:(alerts=(overpower=1))",
      "RB1:(alerts=(overpower=(size=t)))", "RB1:(alerts=(overpower=(color=5)))", "RB1:(alerts=(overpower=(style=(a=1))))",
      "RB1:(critSound='" .. ("a"):rep(65) .. "')" }) do refused(text) end
  for _, text in ipairs({ false, 5, {}, ("x"):rep(2 ^ 20), "RB1:(a='" .. ("x"):rep(2 ^ 20) .. "')" }) do refused(text) end
  refused(nil); refused("RB2:(scale=1)", "ERR_IMPORT_VERSION"); refused("RB10:()", "ERR_IMPORT_VERSION") end},
{"import never overwrites and follows Create's name rules", function()
  fresh(nil); local text = DB:Export(); DB:Create("Tank"); RagebornDB.profiles.Tank.scale = 1.5
  assert(select(2, DB:Import("Tank", text)) == "ERR_NAME_TAKEN"); assert(RagebornDB.profiles.Tank.scale == 1.5)
  assert(select(2, DB:Import(" Tank ", text)) == "ERR_NAME_TAKEN"); assert(select(2, DB:Import("Bob-Realm", text)) == "ERR_NAME_TAKEN")
  assert(select(2, DB:Import("  ", text)) == "ERR_NAME_EMPTY"); assert(select(2, DB:Import(nil, text)) == "ERR_NAME_EMPTY")
  local n = 0; DB:OnChange(function() n = n + 1 end); assert(DB:Import("New", text) == true and n == 1)
  assert(DB:Current() == "Bob-Realm") end},
{"talents pick the profile chosen for them", function()
  fresh(nil); DB:Create("Tank"); DB:Create("Dps"); DB:SetSpecProfile("prot", "Tank"); DB:SetSpecProfile("fury", "Dps")
  spec, combat, said = "prot", false, nil; event("PLAYER_TALENT_UPDATE")
  assert(DB:Current() == "Tank" and RagebornDB.chars["Bob-Realm"] == "Tank" and said)
  said = nil; event("PLAYER_LOGIN"); assert(DB:Current() == "Tank" and said == nil)      -- already on it
  spec = "fury"; assert(DB:SpecSwitch() == true and DB:Current() == "Dps")
  spec = "arms"; assert(DB:SpecSwitch() == false and DB:Current() == "Dps")             -- nothing chosen for Arms
  DB:Init("Al-Realm"); spec = "prot"; assert(DB:SpecSwitch() == false and DB:Current() == "Al-Realm") end},   -- per character
{"talents that can't be read change nothing", function()
  fresh(nil); DB:Create("Tank"); DB:SetSpecProfile("prot", "Tank")
  spec, combat = nil, false; event("PLAYER_TALENT_UPDATE"); assert(DB:Current() == "Bob-Realm")
  ns.Detect.Spec = function() return "nonsense" end; assert(DB:SpecSwitch() == false)
  ns.Detect.Spec = function() return spec end; local D = ns.Detect; ns.Detect = nil; assert(DB:SpecSwitch() == false); ns.Detect = D end},
{"a deleted or renamed profile in the talent choice", function()
  fresh(nil); DB:Create("Tank"); DB:SetSpecProfile("prot", "Tank"); DB:SetSpecProfile("arms", "Gone")
  spec, combat = "arms", false; assert(DB:SpecSwitch() == false and DB:Current() == "Bob-Realm" and DB:SpecProfile("arms") == nil)
  DB:Rename("Tank", "Prot"); assert(DB:SpecProfile("prot") == "Prot")
  DB:Delete("Prot"); assert(DB:SpecProfile("prot") == nil and RagebornDB.specs["Bob-Realm"].prot == nil)
  spec = "prot"; assert(DB:SpecSwitch() == false and DB:Current() == "Bob-Realm") end},
{"a talent switch in combat waits for the end of the fight", function()
  fresh(nil); DB:Create("Tank"); DB:SetSpecProfile("prot", "Tank")
  spec, combat = "prot", false; event("PLAYER_REGEN_ENABLED"); assert(DB:Current() == "Bob-Realm")   -- nothing was waiting
  combat = true; event("PLAYER_TALENT_UPDATE"); assert(DB:Current() == "Bob-Realm")
  combat = false; event("PLAYER_REGEN_ENABLED"); assert(DB:Current() == "Tank")
  DB:Use("Bob-Realm"); event("PLAYER_REGEN_ENABLED"); assert(DB:Current() == "Bob-Realm") end},      -- once only
{"the spec is the talent tree with the most points, in either shape the client answers", function()
  local D = Stub.load("Detect.lua", Stub.load("Util.lua", {})).Detect
  local old = { GetTalentTabInfo, GetNumTalents, GetTalentInfo }
  local pts = { 5, 31, 15 }
  GetTalentTabInfo = function(tab) return "Tree", "icon", pts[tab] end; assert(D.Spec() == "fury")
  GetTalentTabInfo = function(tab) return 100 + tab, "Tree", "text", "icon", pts[tab] end
  assert(D.Spec() == "fury"); pts = { 8, 12, 31 }; assert(D.Spec() == "prot"); pts = { 40, 11, 0 }; assert(D.Spec() == "arms")
  pts = { 20, 20, 11 }; assert(D.Spec() == nil); pts = { 0, 0, 0 }; assert(D.Spec() == nil)
  pts = { 5, Stub.secret(), 15 }; GetNumTalents, GetTalentInfo = nil, nil; assert(D.Spec() == nil)
  GetTalentTabInfo = function() error("gone") end; assert(D.Spec() == nil)
  GetNumTalents = function() return 2 end                                        -- no tab totals: count the ranks
  GetTalentInfo = function(tab, i) return "T", "icon", 1, i, tab == 3 and 5 or 1 end; assert(D.Spec() == "prot")
  GetTalentTabInfo = nil; assert(D.Spec() == "prot"); GetNumTalents = nil; assert(D.Spec() == nil)
  GetTalentTabInfo, GetNumTalents, GetTalentInfo = old[1], old[2], old[3] end},
{"an old or corrupt save gets its talent choices", function()
  fresh({ profiles = {}, chars = {}, specs = "x" }); assert(DB:SpecProfile("prot") == nil)
  fresh({ profiles = {}, chars = {}, specs = { ["Bob-Realm"] = 5 } }); DB:SetSpecProfile("prot", "Bob-Realm")
  assert(DB:SpecProfile("prot") == "Bob-Realm")
  fresh({ profiles = {}, chars = {}, specs = { ["Bob-Realm"] = { prot = 7 }, Other = "junk" } }); spec = "prot"
  assert(DB:SpecSwitch() == false); DB:Create("T"); DB:Rename("T", "U"); DB:Delete("U") end},
{"fresh install creates the character's own profile", function()
  fresh(nil); assert(DB:Current() == "Bob-Realm"); assert(DB:Profile().enabled == true)
  assert(RagebornDB.chars["Bob-Realm"] == "Bob-Realm") end},
{"a fresh install starts with every alert off; a character already saved keeps what it has", function()
  fresh(nil); assert(DB.fresh == true and DB:Profile().preset == "empty")
  for _, def in ipairs(ns.Data.ALERTS) do assert(DB:Alert(def.key).enabled == false, def.key) end
  assert(DB:Profile().sounds == false)
  DB:ApplyPreset("prot"); DB:Init("Bob-Realm")             -- the next login: nothing switched off again
  assert(DB.fresh == false and DB:Alert("revenge").enabled == true) end},
{"New without a preset and Reset start with every alert off too; Standard still has each alert's own default", function()
  fresh(nil); assert(DB:Create("Plain") == true and DB:Use("Plain"))
  for _, def in ipairs(ns.Data.ALERTS) do assert(DB:Alert(def.key).enabled == false, def.key) end
  DB:ApplyPreset("standard"); assert(DB:Alert("battleShout").enabled == true)
  DB:Reset(); for _, def in ipairs(ns.Data.ALERTS) do assert(DB:Alert(def.key).enabled == false, def.key) end end},
{"alert defaults come from the alert's definition", function()
  fresh(nil); DB:ApplyPreset("standard"); local a = DB:Alert("battleShout")
  assert(a.enabled == true and a.style == "square" and a.threshold == 3)
  assert(DB:Alert("bloodrage").enabled == false); assert(DB:Alert("lowHealth").threshold == 35) end},
{"an alert with painted art starts on it once styles are loaded", function()
  local n2 = Stub.load("Util.lua", {}); Stub.load("Locale.lua", n2); Stub.load("Data.lua", n2)
  n2.Styles = { Get = function() return {} end, DefaultFor = function(def) return def.key == "overpower" and "paint:overpower_side1" or def.defaultStyle end }
  n2.Styles.GameDefault = n2.Styles.DefaultFor
  Stub.load("Database.lua", n2); RagebornDB = nil; n2.DB:Init("Bob-Realm")
  assert(n2.DB:Alert("overpower").style == "paint:overpower_side1"); assert(n2.DB:Alert("shieldWall").style == "square")
  -- painted art is the effect alone; a plain shape keeps its icon
  assert(n2.DB:Alert("overpower").showIcon == false and n2.DB:Alert("shieldWall").showIcon == true) end},
{"a modern painted piece gives way to the game art once; a chosen shape or legacy piece stays", function()
  local n2 = Stub.load("Util.lua", {}); Stub.load("Locale.lua", n2); Stub.load("Data.lua", n2)
  n2.Styles = { Get = function() return {} end, DefaultFor = function(def) return (def.key == "shieldWall" or def.key == "overpower" or def.key == "execute") and "gameArt" or def.defaultStyle end }
  n2.Styles.GameDefault = n2.Styles.DefaultFor         -- a client without the sigil set: the game piece is the default
  Stub.load("Database.lua", n2)
  RagebornDB = {profiles = {P = {defaultsV = 2, alerts = {shieldWall = {style = "paint:themed_shieldWall_side1", showIcon = true, x = -70, y = -200},
    overpower = {style = "paint:legacy_overpower_side1"}, execute = {style = "paint:execute_top1", color = {r = 1, g = 1, b = 1}},
    lastStand = {style = "ring", x = 35}}}}, chars = {["Bob-Realm"] = "P"}}
  n2.DB:Init("Bob-Realm")
  local w, o, e, l = n2.DB:Alert("shieldWall"), n2.DB:Alert("overpower"), n2.DB:Alert("execute"), n2.DB:Alert("lastStand")
  assert(w.style == "gameArt" and w.colors.game.r == 0.85 and w.recolor == true)
  assert(w.showIcon == true and w.x == -70 and w.y == -200)       -- the player's place and icon stay
  assert(e.style == "gameArt" and e.colors.game.g == 0.49 and e.recolor == true)
  assert(o.style == "paint:legacy_overpower_side1" and l.style == "ring" and l.x == 35)
  -- marker 4: an alert already on its game piece takes the new colour once, and keeps its place
  -- (a table as that version saved it: one colour, none per kind of design)
  RagebornDB.profiles.P.defaultsV = 6; w.colors, w.color = nil, {r = 1, g = 1, b = 1}; w.recolor = false; w.x = 40
  l.colors, l.color = nil, {r = 0.5, g = 0.84, b = 0.95}
  n2.DB:Init("Bob-Realm"); w, l = n2.DB:Alert("shieldWall"), n2.DB:Alert("lastStand")
  assert(w.colors.game.r == 0.85 and w.color == nil and w.recolor == true and w.x == 40 and l.colors.shape.r == 0.5 and l.color == nil)
  -- where this client lacks the file the alert becomes a shape, in its own place in the row
  n2.Styles.DefaultFor = function(def) return def.defaultStyle end; n2.Styles.GameDefault = n2.Styles.DefaultFor
  RagebornDB.profiles.P.defaultsV = 6; w.style, w.x = "paint:shieldWall_side1", 0
  n2.DB:Init("Bob-Realm"); w = n2.DB:Alert("shieldWall"); assert(w.style == "square" and w.x ~= 0 and w.showIcon == true)
  w.style = "paint:shieldWall_side1"; n2.DB:Init("Bob-Realm"); assert(n2.DB:Alert("shieldWall").style == "paint:shieldWall_side1")   -- only once
  -- a new profile: every setting of the look is still there to change
  RagebornDB = nil; n2.DB:Init("Bob-Realm"); local f = n2.DB:Alert("execute")
  assert(f.style == "gameArt" and f.size == 1.25 and f.opacity == 0.6 and f.x == 0 and f.y == 0 and f.spread == 1) end},
{"procs are told apart by side and size, close in: art as it came takes them once, what the player chose stays", function()
  fresh({profiles = {P = {defaultsV = 13, alerts = {execute = {spread = 1.5, size = 1}, revenge = {spread = 0.6, side = "both"},
    enrage = {size = 0.9, side = "left", spread = 1.75}, battleShout = {x = 0, y = 140}, interrupt = {x = 30, y = 70}}}}, chars = {["Bob-Realm"] = "P"}})
  local e, r, n = DB:Alert("execute"), DB:Alert("revenge"), DB:Alert("enrage")
  assert(e.spread == 1 and e.size == 1.25 and e.side == "both" and r.spread == 0.6 and r.side == "right")
  assert(n.size == 0.9 and n.side == "left" and n.spread == 1)
  assert(DB:Alert("battleShout").y ~= 140 and DB:Alert("interrupt").y == 70 and DB:Alert("overpower").side == "left") end},
{"alert defaults for the look", function()
  fresh(nil); local a = DB:Alert("overpower")
  assert(a.side == "left" and a.recolor == true and DB:Alert("enrage").recolor == false)   -- the sword is greyed to steel
  assert(a.size == 0.9 and a.opacity == 0.68 and a.spread == 1 and a.place == "auto" and a.boost == 0)
  assert(a.sound == "none" and a.glow == true and a.glowStyle == "procLoop" and a.stanceHint == true)
  assert(type(a.colors.game.r) == "number" and a.color == nil and type(a.glowColor.b) == "number")
  assert(type(a.x) == "number" and type(a.y) == "number") end},
{"a new profile shows only the effect: no name, a timer only on lasting effects, the icon only where the design is a shape around it", function()
  fresh(nil); assert(DB:Profile().iconAll == false and DB:Profile().timerAll == false)
  local shape = { ring = true, square = true, frame = true, bar = true }
  for _, def in ipairs(ns.Data.ALERTS) do
    local a = DB:Alert(def.key)
    local lasting = (def.kind == "active" or def.kind == "buff") and def.proc ~= "queued"     -- these count down
    assert(a.showTimer == (lasting and a.style ~= "gameArt") and a.showName == false and a.place == "auto", def.key)
    assert(a.showIcon == (shape[def.defaultStyle] or false), def.key)
  end
  assert(DB:Alert("shieldWall").showIcon == true and DB:Alert("battleShout").showIcon == true and DB:Alert("sunder").showIcon == true)
  assert(DB:Alert("overpower").showIcon == false and DB:Alert("interrupt").showIcon == false and DB:Alert("lowHealth").showIcon == false) end},
{"a save without place loads with auto and keeps its icon and timer choices", function()
  fresh({profiles = {P = {defaultsV = 2, alerts = {overpower = {showIcon = true, showTimer = true}, shieldWall = {showIcon = false, style = "ring"}}}},
         chars = {["Bob-Realm"] = "P"}})
  local a, w = DB:Alert("overpower"), DB:Alert("shieldWall")
  assert(a.place == "auto" and w.place == "auto" and DB:Profile().iconAll == false and DB:Profile().timerAll == false)
  assert(a.showIcon == true and a.showTimer == true and w.showIcon == false and w.style == "ring")
  a.place = "top"; DB:Init("Bob-Realm"); assert(DB:Alert("overpower").place == "top") end},
{"old save gets new keys, keeps old values", function()
  fresh({profiles = {P = {scale = 2, alerts = {overpower = {size = 3, enabled = false}}}}, chars = {["Bob-Realm"] = "P"}})
  assert(DB:Current() == "P"); assert(DB:Profile().scale == 2)
  assert(DB:Alert("overpower").size == 3 and DB:Alert("overpower").enabled == false)
  assert(DB:Alert("overpower").opacity == 0.68); assert(DB:Alert("revenge").enabled == true) end},
{"character pointing at a deleted profile falls back to its own", function()
  fresh({profiles = {}, chars = {["Bob-Realm"] = "Gone"}}); assert(DB:Current() == "Bob-Realm") end},
{"unknown alert key in the save is ignored, not an error", function()
  fresh({profiles = {P = {alerts = {removedAlert = {size = 2}}}}, chars = {["Bob-Realm"] = "P"}})
  assert(DB:Alert("removedAlert") == nil) end},
{"corrupt saves are replaced", function()
  fresh("x"); assert(DB:Profile().enabled == true)
  fresh({profiles = "x", chars = 5}); assert(DB:Profile().enabled == true)
  fresh({profiles = {["Bob-Realm"] = "x"}, chars = {}}); assert(DB:Profile().enabled == true) end},
{"two characters keep separate profiles by default", function()
  fresh(nil); DB:Profile().scale = 1.5; DB:Init("Al-Realm"); assert(DB:Profile().scale == 1)
  DB:Init("Bob-Realm"); assert(DB:Profile().scale == 1.5) end},
{"Create copies, and the copy is independent", function()
  fresh(nil); DB:Profile().scale = 1.5; assert(DB:Create("Tank", DB:Current()) == true)
  DB:Use("Tank"); assert(DB:Profile().scale == 1.5); DB:Profile().scale = 3
  DB:Use("Bob-Realm"); assert(DB:Profile().scale == 1.5) end},
{"Create without a source starts from defaults", function()
  fresh(nil); DB:Profile().scale = 1.5; assert(DB:Create("Clean")); DB:Use("Clean"); assert(DB:Profile().scale == 1) end},
{"Create refuses empty and taken names and a missing source", function()
  fresh(nil); DB:Create("Tank")
  assert(select(2, DB:Create("  ")) == "ERR_NAME_EMPTY"); assert(select(2, DB:Create(nil)) == "ERR_NAME_EMPTY")
  assert(select(2, DB:Create("Tank")) == "ERR_NAME_TAKEN"); assert(select(2, DB:Create("X", "Nope")) == "ERR_NO_PROFILE") end},
{"Create trims the name", function() fresh(nil); DB:Create("  Tank "); DB:Use("Tank"); assert(DB:Current() == "Tank") end},
{"Use an unknown profile is refused and changes nothing", function()
  fresh(nil); assert(select(2, DB:Use("Nope")) == "ERR_NO_PROFILE"); assert(DB:Current() == "Bob-Realm") end},
{"Rename moves the profile and every character using it", function()
  fresh(nil); DB:Create("Tank"); DB:Use("Tank"); RagebornDB.chars["Al-Realm"] = "Tank"
  assert(DB:Rename("Tank", "Prot") == true); assert(DB:Current() == "Prot")
  assert(RagebornDB.chars["Al-Realm"] == "Prot" and RagebornDB.profiles.Tank == nil)
  assert(select(2, DB:Rename("Prot", "Bob-Realm")) == "ERR_NAME_TAKEN")
  assert(select(2, DB:Rename("Nope", "Z")) == "ERR_NO_PROFILE"); assert(select(2, DB:Rename("Prot", " ")) == "ERR_NAME_EMPTY") end},
{"Delete refuses the current profile and unknown ones", function()
  fresh(nil); assert(select(2, DB:Delete(DB:Current())) == "ERR_PROFILE_IN_USE")
  assert(select(2, DB:Delete("Nope")) == "ERR_NO_PROFILE") end},
{"Delete sends other characters on it back to their own profile", function()
  fresh(nil); DB:Create("Tank"); RagebornDB.chars["Al-Realm"] = "Tank"; assert(DB:Delete("Tank") == true)
  DB:Init("Al-Realm"); assert(DB:Current() == "Al-Realm") end},
{"Reset restores defaults for the current profile only", function()
  fresh(nil); DB:Profile().scale = 1.5; DB:Create("Tank"); DB:Use("Tank"); DB:Profile().scale = 9
  DB:Alert("overpower").size = 4; DB:Reset(); assert(DB:Profile().scale == 1 and DB:Alert("overpower").size == 0.9)
  DB:Use("Bob-Realm"); assert(DB:Profile().scale == 1.5) end},
{"List is sorted", function()
  fresh(nil); DB:Create("Zed"); DB:Create("Alpha"); local l = DB:List()
  assert(l[1] == "Alpha" and l[2] == "Bob-Realm" and l[3] == "Zed") end},
{"the talent switch happens when the spec changes, and leaves a profile picked by hand alone", function()
  fresh(nil); DB:Create("A"); DB:Create("B"); DB:SetSpecProfile("fury", "A")
  spec, combat = "fury", false; assert(DB:SpecSwitch() == true and DB:Current() == "A")
  DB:Use("B"); assert(DB:SpecSwitch() == false and DB:Current() == "B")          -- same spec: stays
  DB:Init("Bob-Realm"); assert(DB:SpecSwitch() == false and DB:Current() == "B") -- also at the next login
  spec = "prot"; DB:SpecSwitch(); spec = "fury"; assert(DB:SpecSwitch() == true and DB:Current() == "A")
  DB:Use("B"); DB:SetSpecProfile("fury", "A"); assert(DB:SpecSwitch() == true) end},    -- a new choice applies
{"an older save: a visible glow-only alert stays visible, and a new threshold gets its default", function()
  fresh({ profiles = { ["Bob-Realm"] = { alerts = { racial = { opacity = 0.8 }, fearBreak = { opacity = 0 },
          sunder = { threshold = 0 }, lowHealth = { threshold = 20 } } } }, chars = {} })
  assert(DB:Alert("racial").onScreen == true and DB:Alert("fearBreak").onScreen == false)
  assert(DB:Alert("sunder").threshold == 5 and DB:Alert("lowHealth").threshold == 20)
  DB:Alert("racial").onScreen = false; DB:Init("Bob-Realm"); assert(DB:Alert("racial").onScreen == false) end},
{"a shared profile doesn't carry the window or the minimap button", function()
  fresh(nil); DB:Profile().minimap.hide = true; DB:Profile().window.x = 99
  assert(not DB:Export("Bob-Realm"):find("minimap") and not DB:Export("Bob-Realm"):find("window"))
  assert(DB:Import("In", DB:Export("Bob-Realm")) == true)
  assert(RagebornDB.profiles.In.minimap.hide == false and RagebornDB.profiles.In.window.x == 0) end},
{"a profile from the first betas is brought once to the effect-only defaults and squares", function()
  fresh({ profiles = { ["Bob-Realm"] = { alerts = {
    overpower = { showIcon = true, showTimer = true, showName = true },
    shieldWall = { style = "ring", showIcon = true, showTimer = true },
    recklessness = { style = "bar", showTimer = true } } } }, chars = {} })
  local o, s, r = DB:Alert("overpower"), DB:Alert("shieldWall"), DB:Alert("recklessness")
  assert(o.showTimer == false and o.showName == false and s.style == "square" and s.showIcon == true and s.showTimer == true)    -- a lasting effect counts down again
  assert(r.style == "bar")                                   -- a design the player chose stays
  o.showTimer = true; DB:Init("Bob-Realm"); assert(DB:Alert("overpower").showTimer == true)   -- only once
  fresh({profiles = {P = {defaultsV = 12, alerts = {lastStand = {x = -70, y = -200}, recklessness = {x = 12, y = -260}}}}, chars = {["Bob-Realm"] = "P"}})
  assert(DB:Alert("lastStand").y == -240 and DB:Alert("lastStand").x == -105 and DB:Alert("recklessness").x == 12)    -- off the old grid: dragged, stays
  assert(DB:Alert("recklessness").y == -260 and DB:Alert("deathWish").x == 105 and DB:Alert("shieldBlock").y == -150)
  fresh({profiles = {P = {defaultsV = 14, alerts = {demoShout = {enabled = true, opacity = 0.5}}}}, chars = {["Bob-Realm"] = "P"}})
  assert(DB:Alert("demoShout").enabled == false and DB:Alert("demoShout").opacity == 0.5)    -- it meant the opposite before
  DB:Alert("demoShout").enabled = true; DB:Init("Bob-Realm"); assert(DB:Alert("demoShout").enabled == true)   -- once only
  fresh(nil); assert(DB:Profile().defaultsV == 18 and DB:Alert("lastStand").showTimer == true and DB:Alert("enrage").showTimer == false and DB:Alert("overpower").showTimer == false and DB:Alert("demoPull").style == "square" and DB:Alert("battleShout").combatOnly == true) end},
{"every alert a preset names exists", function()
  for name, set in pairs(DB.PRESET_ALERTS) do
    for key in pairs(set) do assert(ns.Data.BY_KEY[key], name .. " " .. key) end
  end end},
{"OnChange fires after Use, Create, Rename, Delete and Reset", function()
  fresh(nil); local n = 0; DB:OnChange(function() n = n + 1 end)
  DB:Create("A"); DB:Use("A"); DB:Rename("A", "B"); DB:Reset(); DB:Use("Bob-Realm"); DB:Delete("B"); assert(n == 6, n)
  DB:Create(" "); assert(n == 6) end},
{"each kind of design has a colour and a tint of its own; a saved single colour goes to the kind the alert is drawn in", function()
  fresh(nil); local d = DB:Alert("goreDrinker")
  assert(d.color == nil and d.colors.game.g == 0.85 and d.colors.shape.r == 0.68 and d.colors.sigil.r == 0.68 and d.colors.painted.r == 0.68)   -- its piece's tint; blood elsewhere
  assert(d.recolor == false and d.tintSigil == false and d.tintPainted == false)
  assert(DB:Alert("lowHealth").colors.shape.g == 0.2 and DB:Alert("lastStand").colors.shape.g == 0.84 and DB:Alert("lastStand").colors.game.g == 0.84)
  local green = function() return { r = 0.1, g = 0.9, b = 0.1 } end
  RagebornDB = { profiles = { P = { defaultsV = 16, alerts = {
    overpower = { style = "gameArt", color = green(), recolor = true },                       -- a game piece in the player's green
    revenge = { style = "sigil:revenge", color = green(), tintSigil = true, recolor = true },    -- a sigil tinted green
    execute = { style = "sigil:execute", color = green(), tintSigil = false, recolor = true },   -- a sigil in its own colour: the green was the game piece's
    enrage = { style = "paint:legacy_overpower_side1", color = green(), recolor = true },      -- painted art, tinted
    victoryRush = { style = "paint:legacy_overpower_side1", color = green(), recolor = false }, -- painted art in its own colours
    lastStand = { style = "ring", color = green() },
    shieldWall = { style = "gameArt", color = "red" },                                         -- damaged
    interrupt = { color = green() } } } }, chars = { ["Bob-Realm"] = "P" } }                  -- a handful of settings, no design named
  DB:Init("Bob-Realm")
  local function c(key, family) return DB:Alert(key).colors[family] end
  for _, a in pairs(DB:Profile().alerts) do assert(a.color == nil) end
  assert(c("overpower", "game").g == 0.9 and c("overpower", "sigil").g == 0.66 and c("overpower", "shape").g == 0.66 and DB:Alert("overpower").recolor == true)
  assert(c("revenge", "sigil").g == 0.9 and c("revenge", "game").g == 0.66 and DB:Alert("revenge").tintSigil == true and DB:Alert("revenge").recolor == true)
  assert(c("execute", "game").g == 0.9 and c("execute", "sigil").g == 0.9)
  local e = DB:Alert("enrage"); assert(c("enrage", "painted").g == 0.9 and e.tintPainted == true and c("enrage", "game").g == 0.76 and e.recolor == false)
  local v = DB:Alert("victoryRush"); assert(v.tintPainted == false and c("victoryRush", "game").g == 0.9 and v.recolor == true)   -- Grey back at the piece's default
  assert(c("lastStand", "shape").g == 0.9 and c("lastStand", "game").g == 0.84)
  assert(c("shieldWall", "game").r == 0.78 and c("interrupt", "shape").g == 0.9)        -- damaged: the default it had (here a square's steel); no design named: its default's kind (arcs)
  c("overpower", "game").g = 0.5; DB:Init("Bob-Realm"); assert(c("overpower", "game").g == 0.5)        -- once only
  fresh(nil) end},
{"a shared text or an old file that leaves settings out is carried over as the old defaults read it", function()
  local green = function() return { r = 0.1, g = 0.9, b = 0.1 } end
  RagebornDB = { profiles = { P = { defaultsV = 16, alerts = {
    execute = { style = "paint:legacy_execute_side1", color = green() },         -- no Tint written: Execute's was on
    enrage = { style = "paint:legacy_overpower_side1", recolor = true },         -- tinted, in the colour it had by default
    overpower = { style = "gameArt", color = { r = 0.1 } },                      -- part of a colour: the rest was the default's
    revenge = { style = "ring", color = { r = 5, g = -1, b = 0.5 } },            -- out of range
    lastStand = { style = "ring", color = green(), colors = { shape = "red" } }, -- damaged
    victoryRush = { style = "sigil:victoryRush", tintSigil = true },             -- a tinted sigil in the colour it had by default
    battleShout = { enabled = true } } } }, chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm")
  local function c(key, family) return DB:Alert(key).colors[family] end
  local x = DB:Alert("execute"); assert(x.tintPainted == true and c("execute", "painted").g == 0.9 and c("execute", "game").g == 0.49 and x.recolor == true)
  local e = DB:Alert("enrage"); assert(e.tintPainted == true and c("enrage", "painted").g == 0.76 and e.recolor == false)
  assert(c("overpower", "game").r == 0.1 and c("overpower", "game").g == 0.75 and c("overpower", "game").b == 0.35)
  assert(c("revenge", "shape").r == 1 and c("revenge", "shape").g == 0 and c("revenge", "shape").b == 0.5)
  assert(c("lastStand", "shape").g == 0.9)
  assert(c("victoryRush", "sigil").r == 0.83 and c("victoryRush", "game").r == 0.83)
  assert(c("battleShout", "game").r == 0.78 and c("battleShout", "sigil").r == 0.78 and DB:Profile().defaultsV == 18)
  fresh(nil) end},
{"a profile already carried over is left alone: after a spell on an older version, and one saved before the marker", function()
  fresh(nil); local p = DB:Profile()
  local e = p.alerts.enrage; e.style, e.tintPainted, e.recolor, e.colors.painted.g = "paint:legacy_overpower_side1", false, true, 0.5
  e.color = { r = 0.1, g = 0.9, b = 0.1 }                     -- an older version wrote its one colour back
  DB:Init("Bob-Realm"); e = DB:Alert("enrage")
  assert(e.color == nil and e.recolor == true and e.tintPainted == false and e.colors.painted.g == 0.5 and e.colors.game.g == 0.76)
  DB:Profile().defaultsV = 16; DB:Init("Bob-Realm"); e = DB:Alert("enrage")       -- saved by the first build that had a colour per kind
  assert(e.recolor == true and e.tintPainted == false and e.colors.painted.g == 0.5 and e.colors.game.g == 0.76 and DB:Profile().defaultsV == 18)
  fresh(nil) end},
{"a saved design this client lacks is drawn as a ring: the colour it had goes there too", function()
  ns.Styles = { Get = function(key) return key ~= "art999999" and {} or nil end, DefaultFor = function(def) return def.defaultStyle end,
                GameDefault = function(def) return def.defaultStyle end }
  RagebornDB = { profiles = { P = { defaultsV = 16, alerts = {
    lastStand = { style = "art999999", color = { r = 0.1, g = 0.9, b = 0.1 }, recolor = false },
    shieldWall = { style = "gameArt", color = { r = 0.1, g = 0.9, b = 0.1 }, recolor = true } } } }, chars = { ["Bob-Realm"] = "P" } }
  local ok, err = pcall(DB.Init, DB, "Bob-Realm"); ns.Styles = nil; assert(ok, err)
  local l, w = DB:Alert("lastStand"), DB:Alert("shieldWall")
  assert(l.colors.shape.g == 0.9 and l.colors.game.g == 0.9 and w.colors.game.g == 0.9 and w.colors.shape.g == 0.84)
  fresh(nil) end},
{"import: a bad colour on an alert this version doesn't have is skipped like the rest of it", function()
  fresh(nil)
  assert(DB:Import("In", "RB1:(alerts=(removedAlert=(color=5),execute=(enabled=t,color=(g=0.9))))") == true)
  local x = RagebornDB.profiles.In.alerts
  assert(x.removedAlert == nil and x.execute.enabled == true and x.execute.color == nil and x.execute.colors.game.g == 0.9 and x.execute.colors.game.r == 1)
  DB:Delete("In"); refused("RB1:(alerts=(execute=(color=5)))")
  fresh(nil) end},
{"a colour saved the old way is never thrown away: a marker that is no number, a text that came back from an older version", function()
  local green = function() return { r = 0.1, g = 0.9, b = 0.1 } end
  RagebornDB = { profiles = {
    P = { defaultsV = "16", alerts = { execute = { style = "paint:legacy_execute_side1", color = green(), recolor = true } } },
    -- as 0.4.2 keeps a text this version wrote, and what the player then set there
    Q = { defaultsV = 17, alerts = { execute = { style = "paint:legacy_execute_side1", color = green(), recolor = true },
                                     overpower = { style = "gameArt", color = green(), colors = { game = { r = 0.2, g = 0.3, b = 0.4 } } } } },   -- carried over before: that stays
    R = { defaultsV = 16, alerts = { overpower = { style = "gameArt", color = { r = 1, g = 0.7508, b = 0.35 } } } } },      -- a hair off the default is still the player's
    chars = { ["Bob-Realm"] = "P" } }
  DB:Init("Bob-Realm"); local x = DB:Alert("execute")
  assert(x.color == nil and x.tintPainted == true and x.colors.painted.g == 0.9, tostring(x.tintPainted))
  DB:Use("Q"); x = DB:Alert("execute")
  assert(x.color == nil and x.tintPainted == true and x.colors.painted.g == 0.9, tostring(x.tintPainted))
  assert(DB:Alert("overpower").colors.game.g == 0.3 and DB:Alert("overpower").color == nil)
  DB:Use("R"); assert(DB:Alert("overpower").colors.game.g == 0.7508, DB:Alert("overpower").colors.game.g)
  fresh(nil) end},
}

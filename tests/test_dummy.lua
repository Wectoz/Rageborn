-- The dummy run: a staged fight played through the real engine and the real alert frames.
local made = {}
CreateFrame = function(kind, _, parent) local w = Stub.widget(); w.kind, w.parent = kind, parent; made[#made + 1] = w; return w end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
local sounds = 0
PlaySound = function() sounds = sounds + 1 end
InCombatLockdown = function() return false end
StaticPopupDialogs = {}

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Dummy.lua", "Macros.lua", "Consumables.lua",
                    "Options.lua"}) do Stub.load(f, ns) end
local E, DB, A, D, Data, L, O = ns.Engine, ns.DB, ns.Alerts, ns.Dummy, ns.Data, ns.L, ns.Options

local said, told, log = {}, {}, {}
local refreshInside = false     -- a subscriber that asks the engine for a refresh while it is being told
local stopInside = false        -- or stops the run
ns.Say = function(text) said[#said + 1] = text end
E:Subscribe(function(key, shown, info)
  told[key] = shown and info or nil; log[#log + 1] = { key = key, shown = shown, info = info, at = Stub.now }
  if refreshInside and shown then refreshInside = false; E:Refresh() end
  if stopInside and shown then stopInside = false; ns.Dummy:Stop() end
end)
E:Subscribe(function(key, shown, info) A:OnAlert(key, shown, info) end)

-- The game as it is while the run plays: nothing usable, nothing on anyone, unless a test says so.
local fake, noted
local function reset()
  if D:IsOn() then D:Stop() end
  ns.Mover:Toggle(false)
  RagebornDB = nil; DB:Init("Bob-Realm")
  for _, d in ipairs(Data.ALERTS) do DB:Alert(d.key).enabled = true; DB:Alert(d.key).combatOnly = false end
  fake = { known = true, usable = false, shout = 1e9, debuff = nil, combat = true, hp = 100 }
  noted = {}
  ns.Detect = {
    IsKnown = function(id) if type(fake.known) == "table" then return fake.known[id] ~= false end return fake.known end,
    Usable = function() return fake.usable, false end,
    CooldownLeft = function() return 0 end,
    HealthPct = function() return fake.hp end,
    PlayerBuff = function(ids) if ids[1] == 6673 and fake.shout then return fake.shout, 180 end end,     -- Battle Shout is on you
    -- Sunder Armor can't be read (as in a fight: it is counted from casts); the other debuffs are on the target
    TargetDebuff = function(ids) if ids[1] == 7386 then return nil end return 1, 1e9 end,
    TargetEnemy = function() return true end, TargetLost = function() return false end,
    Rage = function() return 0 end, Stance = function() return 1 end, TargetCasting = function() return false end,
    HasShield = function() return false end, IsQueued = function() return false end,
    InCombat = function() return fake.combat end, Enemies = function() return 0 end,
    Afflictions = function() return {} end, Quiet = function() return false end,
    NoteCast = function(id) noted[#noted + 1] = id end,
  }
  E:Reset(); E:Refresh()
  IsInInstance, UnitIsDeadOrGhost, GetServerTime = nil, nil, nil
  Stub.now = 1000
  said, told, log = {}, {}, {}
end
local function T(name, fn) return { name, function() reset(); fn(); if D:IsOn() then D:Stop() end end } end

-- Lets the game run: the dummy run, the engine's own look and the alert frames, ten times a second.
-- each(now) is called after every step.
local function play(seconds, each)
  for _ = 1, math.floor(seconds * 10 + 0.5) do
    Stub.now = Stub.now + 0.1
    D:Update(Stub.now); E:Tick(Stub.now); A:Update(Stub.now, 0.1)
    if each then each(Stub.now) end
  end
end
-- Plays until the run is over; returns every info each alert was told, in order.
local function whole(each)
  local seen = {}
  local n = 0
  while D:IsOn() do
    n = n + 1; assert(n < 5000, "the run never ends")
    local from = #log
    play(0.1, each)
    for i = from + 1, #log do
      local e = log[i]
      if e.shown then seen[e.key] = seen[e.key] or {}; table.insert(seen[e.key], e.info) end
    end
  end
  return seen
end
local function panel()
  for _, w in ipairs(made) do if rawget(w, "head") then return w end end
end
-- presses the settings window's button with this label on the page that is open; returns how many there were
local function saidLike(pattern)
  for _, s in ipairs(said) do if s:find(pattern, 1, true) then return s end end
end

return {
T("the stand-in answers everything the engine asks the game", function()
  local src = io.open("Rageborn/Engine.lua"):read("*a")
  local asked = {}
  for fn in src:gmatch("D%.(%u%w+)") do asked[fn] = true end
  for fn in src:gmatch("ns%.Detect%.(%u%w+)") do asked[fn] = true end
  asked.Begin, asked.End = nil, nil        -- the once-a-tick reads of the game itself: a scene has none
  local n = 0
  for fn in pairs(asked) do n = n + 1; assert(type(D.STAND_IN[fn]) == "function", "no stand-in for Detect." .. fn) end
  assert(n >= 18, n) end),

T("every text the dummy run can say exists", function()
  for line in io.lines("Rageborn/Dummy.lua") do
    for key in line:gmatch("L%.([A-Z][A-Z_a-zA-Z]+)") do assert(rawget(L, key), key) end
  end
  for _, why in ipairs({ "stopped", "done", "attacked", "dead", "zone", "test", "profile" }) do assert(rawget(L, "DUMMY_OFF_" .. why), why) end
  for _, why in ipairs({ "off", "unknown", "defensive" }) do assert(rawget(L, "DUMMY_LEFT_" .. why) and rawget(L, "DUMMY_SKIP_" .. why), why) end
  for _, def in ipairs(Data.ALERTS) do
    if def.kind == "usable" and def.window then assert(rawget(L, "DUMMY_PROC_" .. def.proc), def.key) end
    for _, kinds in pairs(def.needs or {}) do
      for _, kind in ipairs(kinds) do assert(rawget(L, "DUMMY_KIND_" .. kind), kind) end
    end
  end end),

T("every alert has a scene in which the engine itself shows it, with a caption in plain words", function()
  local scenes, skipped = D:Scenes()
  assert(#skipped.off == 0 and #skipped.unknown == 0 and #skipped.defensive == 0)
  assert(#scenes == #Data.ALERTS + #D.TOGETHER, #scenes)
  for i, def in ipairs(Data.ALERTS) do
    local s = scenes[i]
    assert(s.keys[def.key] and #s.beats > 0 and s.beats[1].at == 0 and s.len > 0 and s.len <= 8, def.key)
    for _, b in ipairs(s.beats) do
      assert(type(b.text) == "string" and not b.text:find("DUMMY_") and not b.text:find("%%[ds]"), def.key .. ": " .. tostring(b.text))
      assert(b.at < s.len, def.key)
    end
  end
  assert(D:Start() == nil and D:IsOn() and E:IsStaged())
  local seen = whole()
  for _, def in ipairs(Data.ALERTS) do assert(seen[def.key], def.key .. " never showed") end
  assert(not E:IsStaged() and next(told) == nil)          -- over: nothing staged is left up
  assert(saidLike("Dummy run done")) end),

T("one alert at a time: while a scene plays, only its own alerts are up, and the caption names it", function()
  D:Start()
  local scenes = D:Scenes()
  local p = panel(); assert(p and p.shown == true)
  local named = {}
  whole(function()
    if not D:IsOn() then return end
    local title = p.title.calls.SetText and p.title.calls.SetText[1] or ""
    for key in pairs(told) do
      local fits = false
      for _, s in ipairs(scenes) do if s.keys[key] and title:find(s.name, 1, true) then fits = true end end
      assert(fits, key .. " is up under the caption '" .. title .. "'")
      named[key] = true
    end
  end)
  for _, def in ipairs(Data.ALERTS) do assert(named[def.key], def.key) end
  assert(p.shown == false) end),

T("the alert frames really come up and go: a run leaves every frame hidden", function()
  D:Start()
  local up = {}
  whole(function() for key in pairs(told) do if A:Frame(key).shown then up[key] = true end end end)
  play(1)
  for _, def in ipairs(Data.ALERTS) do
    local opt = DB:Alert(def.key)
    assert(up[def.key] or opt.onScreen == false, def.key .. " was never drawn")
    assert(A:Frame(def.key).shown == false, def.key .. " is still drawn")
  end end),

T("Overpower: the stance hint first, then pressable with its window's time; without the hint just pressable", function()
  D:Start("overpower")
  local infos = {}
  play(4.5, function() if told.overpower then infos[#infos + 1] = told.overpower end end)
  assert(infos[1].hintStance == 1 and infos[1].remaining and infos[1].duration == 5)
  local lastInfo = infos[#infos]; assert(lastInfo.hintStance == nil and lastInfo.estimated and lastInfo.expires - Stub.now < 2)
  D:Stop(); DB:Alert("overpower").stanceHint = false
  local scenes = D:Scenes("overpower"); assert(#scenes == 1 and #scenes[1].beats == 1)
  D:Start("overpower"); play(1.2); assert(told.overpower and told.overpower.hintStance == nil and told.overpower.remaining) end),

T("a staged dodge is yours in a group too: the window opens whatever the game says about groups", function()
  IsInGroup = function() return true end
  D:Start("overpower"); play(1.2); assert(told.overpower and told.overpower.remaining)
  IsInGroup = nil end),

T("Sunder Armor climbs to five and turns urgent; Gore Drinker spends its three charges and goes", function()
  D:Start("sunder")
  local stacks, urgent = {}, false
  play(7, function() local i = told.sunder; if i then stacks[i.stacks] = true; urgent = urgent or i.urgent == true end end)
  for n = 1, 5 do assert(stacks[n], n) end
  assert(urgent)
  D:Stop(); D:Start("goreDrinker")
  local order = {}
  play(5.4, function() local i = told.goreDrinker; if i and order[#order] ~= i.stacks then order[#order + 1] = i.stacks end end)
  assert(table.concat(order, ",") == "3,2,1" and told.goreDrinker == nil, table.concat(order, ",")) end),

T("Rage dump names Heroic Strike, then Cleave with a second enemy, and goes once it is queued", function()
  D:Start("rageDump")
  local ids, gone = {}, false
  play(6.6, function() local i = told.rageDump; if i then if ids[#ids] ~= i.spellID then ids[#ids + 1] = i.spellID end else gone = #ids > 0 end end)
  assert(#ids == 2 and ids[1] == 25286 and ids[2] == 20569 and gone, table.concat(ids, ","))
  D:Stop(); fake.known = { [845] = false, [7369] = false, [11608] = false, [11609] = false, [20569] = false }; E:Refresh()
  assert(#D:Scenes("rageDump")[1].beats == 2) end),       -- no Cleave learned: no Cleave beat

T("an alert for two abilities plays each in turn, so each one's button lights: Pummel and Shield Bash, Heroic Strike and Cleave", function()
  local NAMES = { [6552] = "Pummel", [6554] = "Pummel", [72] = "Shield Bash", [1671] = "Shield Bash", [1672] = "Shield Bash" }
  for _, id in ipairs({ 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 }) do NAMES[id] = "Heroic Strike" end
  for _, id in ipairs({ 845, 7369, 11608, 11609, 20569 }) do NAMES[id] = "Cleave" end
  C_Spell = { GetSpellName = function(id) return NAMES[id] end }
  local function spellsShown(key, seconds)
    local ids = {}
    D:Start(key); play(seconds, function() local i = told[key]; if i and ids[#ids] ~= i.spellID then ids[#ids + 1] = i.spellID end end)
    local text = panel().text.calls.SetText[1]
    D:Stop()
    return table.concat(ids, ","), text
  end
  local ok, err = pcall(function()
    local ids = spellsShown("interrupt", 6.5)
    assert(ids == "6554,1672", ids)                                     -- Pummel's highest rank, then Shield Bash's
    assert(D:Scenes("interrupt")[1].beats[2].text:find("Shield Bash is the interrupt", 1, true))
    fake.known = { [72] = false, [1671] = false, [1672] = false }; E:Refresh()
    local only, text = spellsShown("interrupt", 2)
    assert(only == "6554" and #D:Scenes("interrupt")[1].beats == 2 and not text:find("Pummel"), only)   -- one interrupt: one cast, no name needed
    fake.known = true; E:Refresh()
    DB:Alert("queued").enabled = true
    ids = spellsShown("queued", 5.5); assert(ids == "25286,20569", ids)
  end)
  C_Spell = nil
  assert(ok, err) end),

T("spells the client can't name are not told apart: one beat for all of them, never a blank name", function()
  C_Spell = { GetSpellName = function(id) return id == 6554 and "Pummel" or nil end }
  local ok, err = pcall(function()
    local beats = D:Scenes("interrupt")[1].beats
    assert(#beats == 2 and beats[1].text == L.DUMMY_CASTING, #beats)
    D:Start("interrupt"); play(1.2); assert(told.interrupt)
  end)
  C_Spell = nil
  assert(ok, err) end),

T("an effect is gone when its time is up, alone and beside another; low health plays under any threshold", function()
  D:Start("enrage"); play(1.2); assert(told.enrage and told.enrage.remaining)
  play(3.9); assert(told.enrage == nil)                               -- 0.8 s of nothing, 4 s of Enrage: gone at 4.9, not shown on without a timer
  D:Stop(); DB:Alert("lowHealth").threshold = 1
  D:Start("lowHealth"); play(1.2); assert(told.lowHealth and told.lowHealth.health == 0.5) end),

T("each time an alert comes round it pops and sounds as new; going from one run to another sounds no real alert in between", function()
  DB:Profile().sounds = true; DB:Alert("execute").sound = "raidWarning"
  sounds = 0; D:Start("execute"); play(11); assert(sounds >= 2, sounds)       -- 4.8 s a round
  D:Stop(); fake.usable = true; E:Tick(Stub.now); assert(told.execute)        -- a real Execute, up and sounded
  DB:Alert("execute").sound = "bell"; DB:Alert("sunder").sound = "none"; DB:Alert("enrage").sound = "none"
  D:Start("sunder"); play(3); sounds = 0
  D:Start("enrage"); play(2); assert(sounds == 0 and told.enrage and told.execute == nil, sounds)
  D:Stop(); assert(sounds == 1 and told.execute) end),                  -- the run over: the real one is back, as new

T("a subscriber that stops the run while it is being told: the scene is played out, then the run ends cleanly", function()
  fake.usable = true; E:Tick(Stub.now); assert(told.execute and not told.execute.test)
  fake.usable = false; E:Tick(Stub.now)
  stopInside = true; D:Start("execute"); play(1.2)
  assert(not stopInside and not D:IsOn() and not E:IsStaged() and not E:IsInside())
  assert(next(E.errors) == nil, next(E.errors))
  assert(told.execute == nil and ns.Detect.IsKnown ~= D.STAND_IN.IsKnown)
  -- the engine itself puts off a stage change or a reset asked from inside a scene
  E:OnCast(11597, Stub.now)
  local asked = false
  E:Stage({ keys = { execute = true }, detect = setmetatable({ Usable = function()
    if not asked then asked = true; E:Stage(nil) end
    return true, false
  end }, { __index = D.STAND_IN }) })
  E:Tick(Stub.now); assert(asked and not E:IsStaged())
  E:Tick(Stub.now); assert(told.sunder and told.sunder.stacks == 1) end),   -- the real count survived

T("Battle Shout runs out with its seconds, then is missing; a missing debuff goes once it is on the target", function()
  D:Start("battleShout")
  local timed, bare = false, false
  play(5, function() local i = told.battleShout; if i then if i.remaining then timed = true else bare = timed end end end)
  assert(timed and bare)
  D:Stop(); D:Start("rend")
  play(2); assert(told.rend and told.rend.missing)
  play(2); assert(told.rend == nil) end),

T("a pressed cooldown plays its last seconds; low health names the defensive; the racial says it only glows", function()
  D:Start("deathWish"); play(1.2)
  local i = told.deathWish; assert(i and i.duration == 30 and i.expires - Stub.now < 5 and i.expires - Stub.now > 3 and not i.estimated)
  play(3.9); assert(told.deathWish == nil)                              -- run out, before the scene comes round again
  D:Stop(); D:Start("lowHealth"); play(1.2); assert(told.lowHealth.spellID == 871 and told.lowHealth.health == 25 and not told.lowHealth.veiled)
  D:Stop(); D:Start("racial"); play(1.2)
  assert(told.racial and panel().text.calls.SetText[1]:find("button glow", 1, true))
  assert(not D:Scenes("execute")[1].beats[1].text:find("button glow", 1, true)) end),

T("up together at the end: the alerts that make room for each other, when at least two of a set can play", function()
  local scenes = D:Scenes()
  local set = scenes[#Data.ALERTS + 1]
  assert(set.keys.interrupt and set.keys.victoryRush and set.keys.battleShout and set.name:find(" + ", 1, true))
  DB:Alert("interrupt").enabled = false; DB:Alert("victoryRush").enabled = false; DB:Alert("execute").enabled = false
  scenes = D:Scenes()
  assert(#scenes == #Data.ALERTS - 3 + 1 and scenes[#scenes].keys.goreDrinker and scenes[#scenes].keys.enrage)
  D:Start(); local both = false
  whole(function() both = both or (told.goreDrinker ~= nil and told.enrage ~= nil) end)
  assert(both) end),

T("alerts that are off, whose spell isn't learned, or low health without a defensive are left out and named at the end", function()
  DB:Alert("revenge").enabled = false
  fake.known = { [871] = false, [12975] = false, [1323967] = false }; E:Refresh()
  local scenes, skipped = D:Scenes()
  assert(skipped.off[1] == A:Name("revenge") and #skipped.unknown == 3 and skipped.defensive[1] == "Low health", #skipped.unknown)
  for _, s in ipairs(scenes) do assert(not (s.keys.revenge or s.keys.shieldWall or s.keys.goreDrinker or s.keys.lowHealth)) end
  D:Start(); whole()
  assert(saidLike("switched off: " .. A:Name("revenge")) and saidLike("spell not learned") and saidLike("needs Shield Wall or Last Stand: Low health"))
  assert(D:Start("revenge"):find("switched off") and D:Start("goreDrinker"):find("learned") and D:Start("lowHealth"):find("Shield Wall"))
  assert(not D:IsOn())
  for _, d in ipairs(Data.ALERTS) do DB:Alert(d.key).enabled = false end
  assert(D:Start() == L.DUMMY_NOTHING and not D:IsOn()) end),

T("nothing staged is remembered: after a run the engine knows the fight as it was, plus what really happened meanwhile", function()
  GetServerTime = function() return 5000 end
  E:OnCast(11597, Stub.now); E:OnCast(11597, Stub.now)                -- two real Sunders before the run
  E:Tick(Stub.now); assert(told.sunder.stacks == 2)
  fake.usable = true; E:Tick(Stub.now); assert(told.execute)          -- and a real Execute is up
  D:Start(); play(2)
  assert(told.execute == nil and told.sunder == nil and told.overpower)           -- real alerts are paused: the first scene plays
  E:OnCast(11597, Stub.now)                                           -- a real Sunder while the run plays
  play(2); D:Stop(); E:Tick(Stub.now)
  assert(told.sunder and told.sunder.stacks == 3 and told.sunder.estimated)       -- the real count, the cast in between included
  assert(told.execute and not told.execute.remaining and told.overpower.remaining == nil)     -- real again: no staged dodge behind it
  fake.usable = false
  local casts = ns.U.DeepCopy(DB:Casts())
  D:Start(); local seen = whole()
  assert(seen.sunder and seen.victoryRush and seen.shieldWall and seen.deathWish)
  for id, at in pairs(DB:Casts()) do assert(casts[id] == at, id) end   -- no staged cast was saved
  assert(#noted == 3)                                                 -- nor reckoned as a cooldown: only the three real ones
  E:Tick(Stub.now); assert(next(told) == nil) end),                   -- and nothing staged lingers: no proc window, no effect, no debuff

T("a scene of the same alert leaves what the engine really knew about it alone: counts, pressed cooldowns, what it last saw", function()
  E:OnCast(11597, Stub.now); E:OnCast(11597, Stub.now)                -- two real Sunders
  E:OnCast(871, Stub.now)                                             -- and a real Shield Wall, reckoned from the press
  E:Tick(Stub.now); assert(told.sunder.stacks == 2 and told.shieldWall.estimated)
  local ends = told.shieldWall.expires
  D:Start("sunder"); play(5); assert(told.sunder.stacks == 5 and not told.sunder.estimated)      -- staged: read from the "game", full
  D:Stop(); D:Start("shieldWall"); play(3); assert(told.shieldWall and not told.shieldWall.estimated)
  D:Stop(); E:Tick(Stub.now)
  assert(told.sunder.stacks == 2 and told.sunder.estimated)           -- the real count, not the staged five
  assert(told.shieldWall and told.shieldWall.estimated and told.shieldWall.expires == ends)
  E:OnCast(11597, Stub.now); E:Tick(Stub.now); assert(told.sunder.stacks == 3)
  -- a count with nothing real behind it starts from one, not from where the scene stood
  reset(); D:Start("sunder"); play(5); D:Stop()
  E:OnCast(11597, Stub.now); E:Tick(Stub.now); assert(told.sunder.stacks == 1)
  -- what can't be read is kept as it last really was, not as the scene had it
  reset(); fake.usable = nil; E:Tick(Stub.now); assert(told.execute == nil)
  D:Start("execute"); play(2); assert(told.execute); D:Stop(); E:Tick(Stub.now); assert(told.execute == nil)
  -- nor when a subscriber makes the engine look again in the middle of a scene
  refreshInside = true; D:Start("execute"); play(2); assert(told.execute and not refreshInside)
  D:Stop(); E:Tick(Stub.now); assert(told.execute == nil and ns.Detect.IsKnown ~= D.STAND_IN.IsKnown) end),

T("the fight as it is goes on being read while a run plays: a shout seen then is known after it", function()
  DB:Alert("battleShout").threshold = 3
  fake.shout, fake.combat = nil, false; E:Tick(Stub.now); assert(told.battleShout)     -- no shout: the reminder is up
  D:Start(); play(1)
  fake.shout = Stub.now + 170                                         -- someone shouts while the run plays
  play(1)
  fake.shout, fake.combat = nil, true                                 -- a fight: the game stops answering
  D:Stop(); E:Tick(Stub.now)
  assert(told.battleShout == nil) end),

T("it stops when something really attacks you, when you die, on a loading screen; a fight alone doesn't stop it", function()
  local function hear(...) local p = panel(); p.scripts.OnEvent(p, ...) end
  D:Start(); play(1)
  hear("UNIT_COMBAT", "player", "HEAL"); hear("UNIT_COMBAT", "target", "WOUND"); hear("UNIT_COMBAT", Stub.secret(), Stub.secret())
  fake.combat = true; play(1); assert(D:IsOn())
  hear("UNIT_COMBAT", "player", "WOUND"); assert(not D:IsOn() and not E:IsStaged() and saidLike("attacked you"))
  D:Start(); hear("PLAYER_DEAD"); assert(not D:IsOn())
  D:Start(); hear("PLAYER_ENTERING_WORLD"); assert(not D:IsOn())
  hear("UNIT_COMBAT", "player", "WOUND") end),                        -- with no run on: nothing

T("test mode, move mode and a profile change end the run; move mode, an instance and death refuse it", function()
  D:Start(); play(1); E:Test(true); play(0.1); assert(not D:IsOn() and E:IsTesting() and saidLike("test or move mode"))
  D:Start(); assert(not E:IsTesting())                                -- the run takes over from the show of everything
  play(1); ns.Mover:Toggle(true); play(0.1); assert(not D:IsOn())
  assert(D:Start() == L.DUMMY_MOVING); ns.Mover:Toggle(false)
  D:Start(); play(1); DB:Create("Other"); DB:Use("Other"); play(0.1); assert(not D:IsOn() and saidLike("profile changed"))
  D:Start(); play(1); DB:Profile().enabled = false; play(0.1); assert(not D:IsOn())
  assert(D:Start() == L.DUMMY_ADDON_OFF); DB:Profile().enabled = true
  IsInInstance = function() return true end; assert(D:Start() == L.DUMMY_NOT_HERE)
  IsInInstance = nil; UnitIsDeadOrGhost = function() return true end; assert(D:Start() == L.DUMMY_NOT_DEAD and not D:IsOn()) end),

T("/rb dummy starts and stops; a word picks one alert, which repeats; next skips on", function()
  D:Command(""); assert(D:IsOn()); D:Command(""); assert(not D:IsOn() and saidLike("Dummy run stopped"))
  D:Command("stop"); assert(saidLike("No dummy run is on"))
  D:Command("EXE"); assert(D:IsOn()); play(1.2); assert(told.execute and panel().title.calls.SetText[1]:find("Repeating"))
  local shows = 0
  local from = #log
  play(12); for i = from + 1, #log do if log[i].key == "execute" and log[i].shown then shows = shows + 1 end end
  assert(shows >= 2 and D:IsOn())                                     -- round and round
  DB:Alert("execute").enabled = false; play(6); assert(not D:IsOn())  -- switched off while it repeats: over
  D:Command("low health"); play(1.2); assert(told.lowHealth and told.execute == nil)
  DB:Alert("lowHealth").threshold = 80; play(5.2)                     -- its settings as they are now, each time round
  assert(told.lowHealth and told.lowHealth.health == 70, told.lowHealth and told.lowHealth.health)
  D:Command("exec"); assert(D:IsOn() and saidLike("switched off"))    -- one that can't play says why, and the run goes on
  D:Command("sunder"); D:Command("nonsense"); assert(saidLike("No alert called 'nonsense'") and D:IsOn())    -- a typo leaves the run alone
  D:Command("stop"); D:Command(""); play(1.2)
  local first = panel().title.calls.SetText[1]; assert(first:find("1 of"))
  D:Command("next"); play(0.2); assert(panel().title.calls.SetText[1]:find("2 of"), panel().title.calls.SetText[1])
  panel().next.scripts.OnClick(); play(0.2); assert(panel().title.calls.SetText[1]:find("3 of"))
  panel().stop.scripts.OnClick(); assert(not D:IsOn()) end),

T("the settings window: Dummy run on General starts the run and closes the window; on an alert's page it plays that alert", function()
  ns.Detect.Spec = function() end
  local shown = dofile("tests/layout.lua").shown
  local function button(label)
    local found
    for _, w in ipairs(made) do
      if shown(w) and w.kind == "Button" and rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1] == label then found = w end
    end
    return found
  end
  local function window()
    for _, w in ipairs(made) do
      if rawget(w, "key") == nil and w.calls.SetMovable and w.calls.SetFrameStrata and w.calls.SetFrameStrata[1] == "HIGH" then return w end
    end
  end
  O:Open(); O:Select("general")
  assert(rawget(L, "OPT_DUMMY") and rawget(L, "OPT_DUMMY_HELP"))
  local all = button(L.OPT_DUMMY); assert(all and window().shown == true)
  all.scripts.OnClick(all); assert(D:IsOn() and window().shown == false); play(1.2)
  assert(panel().title.calls.SetText[1]:find("1 of"))
  O:Open(); assert(button("Stop test") == all); all.scripts.OnClick(all); assert(not D:IsOn())                      -- pressed again: stops
  O:Open(); O:Select("alert", "execute")
  local one = assert(button("Test this alert")); assert(one ~= all)
  one.scripts.OnClick(one); assert(D:IsOn() and window().shown == true); play(1.2)      -- the window stays: its settings are being changed
  assert(told.execute and panel().title.calls.SetText[1]:find("Repeating"))
  assert(button("Stop test") == one); one.scripts.OnClick(one); assert(not D:IsOn() and button("Test this alert") == one)
  DB:Alert("execute").enabled = false
  one.scripts.OnClick(one); assert(not D:IsOn()); O:Toggle() end),    -- off: it says why on the page instead

T("a client that won't say when you are hit: no run in a fight there, and a fight that starts ends the run", function()
  local make, first = CreateFrame, #made
  CreateFrame = function(kind) local w = make(kind); w.RegisterUnitEvent = function() return false end; return w end
  local ok, err = pcall(function()
    local D2 = Stub.load("Dummy.lua", ns).Dummy                        -- loaded afresh: its panel is built on this client
    fake.combat = true; assert(D2:Start() == L.ERR_IN_COMBAT and not D2:IsOn())
    fake.combat = false; assert(D2:Start() == nil and D2:IsOn())
    local p
    for i = first + 1, #made do if rawget(made[i], "head") then p = made[i] end end
    assert(p.calls.RegisterEvent[1] == "PLAYER_REGEN_DISABLED")
    p.scripts.OnEvent(p, "PLAYER_REGEN_DISABLED"); assert(not D2:IsOn() and saidLike("a fight started"))
  end)
  CreateFrame, ns.Dummy = make, D
  assert(ok, err) end),

T("a run that can't start leaves no caption behind, and Stop always closes the caption", function()
  -- loaded afresh: the caption has never been built, as on the first /rb dummy after login
  local first = #made
  local ok, err = pcall(function()
    local D2 = Stub.load("Dummy.lua", ns).Dummy
    local function caption() for i = first + 1, #made do if rawget(made[i], "head") then return made[i] end end end
    for _, d in ipairs(Data.ALERTS) do DB:Alert(d.key).enabled = false end
    assert(D2:Start() == L.DUMMY_NOTHING and not D2:IsOn())
    assert(caption() == nil or caption().shown == false, "an empty caption is left on screen")
    DB:Alert("execute").enabled = true
    assert(D2:Start("overpower"):find("switched off")); assert(caption() == nil or caption().shown == false)
    assert(D2:Start("execute") == nil and caption().shown == true)
    caption().stop.scripts.OnClick(); assert(not D2:IsOn() and caption().shown == false)
    -- a caption that is up with no run behind it (whatever put it there) still closes
    caption():Show(); caption().stop.scripts.OnClick(); assert(caption().shown == false)
    caption():Show(); D2:Command("stop"); assert(caption().shown == false)
    caption():Show(); caption().next.scripts.OnClick(); assert(caption().shown == false)
  end)
  ns.Dummy = D
  assert(ok, err) end),

T("an alert that plays again in another scene pops as new, and an evaluator that fails leaves the engine's memory its own", function()
  D:Start("execute"); play(1.2)
  local a = A:Frame("execute"); assert(a.shown)
  D:Stop()
  -- a stand-in that throws: the engine comes back out of the scene with its own memory and Detect
  E:OnCast(11597, Stub.now); local real = ns.Detect
  E:Stage({ keys = { sunder = true, execute = true }, detect = { IsKnown = function() return true end } })
  E:Tick(Stub.now); assert(ns.Detect == real)
  E:Stage(nil); E:Tick(Stub.now); assert(told.sunder and told.sunder.stacks == 1) end),
}

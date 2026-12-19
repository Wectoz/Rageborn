-- The dummy run in the whole addon: every file of the TOC loaded in its order, a warrior logged
-- in, /rb dummy typed, and the game's frames left to run. The real Detect reads a client that
-- answers almost nothing, as in a fight.
local frames, tickers, errors, lines = {}, {}, {}, {}
CreateFrame = function(kind, _, parent) local w = Stub.widget(); w.kind, w.parent = kind, parent; frames[#frames + 1] = w; return w end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
UnitClass = function() return "Warrior", "WARRIOR" end
UnitName = function() return "Bob" end
GetRealmName = function() return "Realm" end
IsPlayerSpell = function() return true end
InCombatLockdown = function() return false end
C_Timer = { NewTicker = function(_, fn) tickers[#tickers + 1] = fn end, After = function(_, fn) fn() end }
SlashCmdList, StaticPopupDialogs = {}, {}
PlaySound = function() end
geterrorhandler = function() return function(err) errors[#errors + 1] = tostring(err) end end
IsInInstance, IsInGroup, IsInRaid, UnitIsDeadOrGhost, GetServerTime = nil, nil, nil, nil, nil
RagebornDB = nil

local say = print
print = function(text) lines[#lines + 1] = tostring(text) end
local ns = {}
local ok, err = pcall(function()
  for line in io.lines("Rageborn/Rageborn.toc") do
    local file = line:match("^([%w_]+%.lua)%s*$")
    if file then Stub.load(file, ns) end
  end
  local init = frames[#frames]          -- Init.lua's own frame: the last one made while loading
  init.scripts.OnEvent(init, "ADDON_LOADED", "Rageborn")
  init.scripts.OnEvent(init, "PLAYER_LOGIN")
end)
print = say
assert(ok, err)

-- One frame of the game: every shown frame's OnUpdate, and the engine's ticker ten times a second.
local function frame()
  Stub.now = Stub.now + 0.1
  for i = 1, #frames do
    local w = frames[i]
    if w.shown and w.scripts.OnUpdate then w.scripts.OnUpdate(w, 0.1) end
  end
  for _, fn in ipairs(tickers) do fn() end
end
local function rb(text) SlashCmdList.RAGEBORN(text) end
-- what the addon says goes to `lines` while a test runs, not to the test runner's output
local function T(name, fn)
  return { name, function()
    print = function(t) lines[#lines + 1] = tostring(t) end
    local fine, why = pcall(fn)
    print = say
    assert(fine, why)
  end }
end
local function heard(pattern)
  for _, l in ipairs(lines) do if l:find(pattern, 1, true) then return true end end
end

return {
T("the TOC loads the dummy run before the files that use it, and /rb dummy with every alert off says so", function()
  assert(ns.Dummy and ns.Engine and #tickers == 1)
  lines = {}; rb("dummy"); assert(not ns.Dummy:IsOn() and heard("No alert to play")) end),
T("/rb dummy plays a whole run in the loaded addon: every alert's frame comes up, nothing errors, real alerts return", function()
  for _, d in ipairs(ns.Data.ALERTS) do ns.DB:Alert(d.key).enabled = true end
  -- the game says Execute can be pressed: a real alert, up before the run
  local EXECUTE = { [5308] = true, [20658] = true, [20660] = true, [20661] = true, [20662] = true }
  C_Spell = { IsSpellUsable = function(id) return EXECUTE[id] == true, false end }
  ns.Engine:Refresh()
  Stub.now = 500; lines, errors = {}, {}
  frame(); assert(ns.Alerts:Frame("execute").shown == true)
  rb("dummy"); assert(ns.Dummy:IsOn() and heard("Dummy run started"))
  local drawn, n, away = {}, 0, false
  while ns.Dummy:IsOn() do
    n = n + 1; assert(n < 5000, "the run never ends")
    frame()
    for _, d in ipairs(ns.Data.ALERTS) do if ns.Alerts:Frame(d.key).shown then drawn[d.key] = true end end
    away = away or not ns.Alerts:Frame("execute").shown
  end
  frame()
  assert(away and ns.Alerts:Frame("execute").shown == true)           -- paused during the run, back after it
  C_Spell = nil; ns.Engine:Refresh()
  for _, d in ipairs(ns.Data.ALERTS) do
    assert(drawn[d.key] or ns.DB:Alert(d.key).onScreen == false, d.key .. " was never drawn")
  end
  assert(#errors == 0 and next(ns.Engine.errors) == nil, errors[1] or next(ns.Engine.errors))
  assert(heard("Dummy run done") and not ns.Engine:IsStaged())
  for _ = 1, 10 do frame() end
  assert(#errors == 0, errors[1]) end),
T("/rb dummy <alert>, next and stop work from the chat line; a fight starting doesn't end the run, /rb test does", function()
  Stub.now = 2000; lines = {}
  rb("dummy sunder"); assert(ns.Dummy:IsOn())
  for _ = 1, 30 do frame() end
  rb("dummy next"); rb("dummy stop"); assert(not ns.Dummy:IsOn() and heard("Dummy run stopped"))
  rb("dummy"); for _ = 1, 15 do frame() end
  for _, w in ipairs(frames) do      -- the fight starts: every frame that listens hears it
    if w.scripts.OnEvent and not rawget(w, "head") then pcall(w.scripts.OnEvent, w, "PLAYER_REGEN_DISABLED") end
  end
  for _ = 1, 5 do frame() end
  assert(ns.Dummy:IsOn())
  rb("test"); frame(); assert(not ns.Dummy:IsOn() and ns.Engine:IsTesting())
  rb("test"); assert(#errors == 0, errors[1]) end),
}

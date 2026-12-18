local ns = Stub.load("Util.lua", {})
Stub.load("Data.lua", ns)
local Data = ns.Data
local function set(...) local s = {}; for _, v in ipairs({...}) do s[v] = true end; return s end
local KINDS = set("usable", "reminder", "active", "lowHealth", "debuff", "buff")
local GROUPS = set("procs", "reminders", "defensives", "offensives", "lowHealth", "target")
local STYLES = set("gameArt", "arcs", "frame", "square", "vignette", "bar")
return {
{"there are alerts", function() assert(#Data.ALERTS >= 22, #Data.ALERTS) end},
{"keys are unique and BY_KEY matches", function()
  local seen = {}
  for _, d in ipairs(Data.ALERTS) do
    assert(type(d.key) == "string" and not seen[d.key], tostring(d.key)); seen[d.key] = true
    assert(Data.BY_KEY[d.key] == d)
  end end},
{"every alert has a valid kind, group and default style", function()
  for _, d in ipairs(Data.ALERTS) do
    assert(KINDS[d.kind], d.key .. " kind"); assert(GROUPS[d.group], d.key .. " group")
    assert(STYLES[d.defaultStyle], d.key .. " style"); assert(type(d.defaultOn) == "boolean", d.key .. " defaultOn")
  end end},
{"every group in GROUPS is valid and every alert's group is listed", function()
  local listed = {}
  for _, g in ipairs(Data.GROUPS) do assert(GROUPS[g], g); listed[g] = true end
  for _, d in ipairs(Data.ALERTS) do assert(listed[d.group], d.key) end end},
{"Listed: every alert, or with knownOnly just those whose spell the character has (and low health)", function()
  local function knows(id) return id == 7384 end       -- Overpower rank 1 and nothing else
  for _, d in ipairs(Data.ALERTS) do
    assert(Data.Listed(d, knows) == true and Data.Listed(d, knows, false) == true, d.key)
    assert(Data.Listed(d, knows, true) == (d.key == "overpower" or d.key == "lowHealth"), d.key)
  end end},
{"every non-lowHealth alert lists spells", function()
  for _, d in ipairs(Data.ALERTS) do
    if d.kind ~= "lowHealth" then assert(type(d.spells) == "table" and #d.spells > 0, d.key) end
  end end},
{"active alerts and battle shout have a duration", function()
  for _, d in ipairs(Data.ALERTS) do
    if (d.kind == "active" and d.proc ~= "queued") or d.key == "battleShout" then
      assert(type(d.duration) == "number" and d.duration > 0, d.key) end
  end end},
{"spec defaults: which alerts start on", function()
  local on = set("overpower", "revenge", "execute", "victoryRush", "interrupt", "battleShout",
                 "shieldWall", "lastStand", "recklessness", "deathWish", "lowHealth", "goreDrinker", "enrage", "demoPull", "clapPull", "racial", "fearBreak")
  for _, d in ipairs(Data.ALERTS) do assert(d.defaultOn == (on[d.key] or false), d.key) end end},
{"defensives and offensives default to the square design", function()
  for _, d in ipairs(Data.ALERTS) do
    if d.group == "defensives" or d.group == "offensives" then assert(d.defaultStyle == "square", d.key) end
  end end},
{"spec values", function()
  assert(Data.BY_KEY.battleShout.defaultThreshold == 3); assert(Data.BY_KEY.lowHealth.defaultThreshold == 35)
  assert(Data.BY_KEY.overpower.window == 5 and Data.BY_KEY.victoryRush.window == 20)
  assert(Data.BY_KEY.overpower.procBuff[1] == 1289681) end},
{"Forever's durations", function()
  assert(Data.BY_KEY.battleShout.duration == 180 and Data.BY_KEY.shieldWall.duration == 12) end},
{"Known returns the highest known rank", function()
  local known = {[7384] = true, [7887] = true}
  assert(Data.Known(Data.BY_KEY.overpower, function(id) return known[id] end) == 7887) end},
{"Known returns nil when nothing is learned", function()
  assert(Data.Known(Data.BY_KEY.overpower, function() return false end) == nil) end},
{"Known survives isKnown returning nil or a secret", function()
  assert(Data.Known(Data.BY_KEY.overpower, function() return nil end) == nil)
  assert(Data.Known(Data.BY_KEY.overpower, function() return Stub.secret() end) == nil) end},
{"Known is nil for an alert without spells", function()
  assert(Data.Known(Data.BY_KEY.lowHealth, function() return true end) == nil) end},
{"demo stacks: charges are spent, a debuff climbs to its cap and holds; nothing for an alert without stacks", function()
  local gore, sunder = Data.BY_KEY.goreDrinker, Data.BY_KEY.sunder
  assert(Data.DemoStacks(gore, 10) == 3 and Data.DemoStacks(gore, 7.5) == 2 and Data.DemoStacks(gore, 1) == 1)
  assert(Data.DemoStacks(sunder, 10) == 1 and Data.DemoStacks(sunder, 3) == 4 and Data.DemoStacks(sunder, 0.5) == 5)
  assert(Data.DemoStacks(Data.BY_KEY.overpower, 5) == nil) end},
}

local made = {}
CreateFrame = function() local w = Stub.widget(); made[#made + 1] = w; return w end
UIParent, GameFontNormal = Stub.widget(), Stub.widget()
UIParent.GetWidth = function() return 1000 end
UIParent.GetHeight = function() return 800 end

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Mover.lua"}) do Stub.load(f, ns) end
ns.Say = function() end
local knows = {}      -- spell IDs the character lacks
ns.Detect = { IsKnown = function(id) return not knows[id] end, Spec = function() end }
local M, DB, E = ns.Mover, ns.DB, ns.Engine
local function handles()
  local t = {}
  for _, w in ipairs(made) do if type(rawget(w, "key")) == "string" then t[w.key .. (w.gems == true and "#gems" or "")] = w end end
  return t
end
local function reset() M:Toggle(false); RagebornDB = nil; DB:Init("Bob-Realm"); DB:ApplyPreset("standard"); E:Reset() end

return {
{"move mode shows a handle for enabled, placeable alerts only, and test mode with it", function()
  reset(); DB:Alert("revenge").enabled = false; DB:Alert("lowHealth").style = "vignette"
  M:Toggle(true); local h = handles()
  assert(M:IsOn() and E:IsTesting())
  assert(h.overpower.shown == true and h.revenge.shown == false and h.lowHealth.shown == false)
  M:Toggle(false); assert(not M:IsOn() and not E:IsTesting() and h.overpower.shown == false) end},
{"with Only spells I know, an alert whose spell the character lacks gets no handle", function()
  reset(); DB:Profile().knownOnly = true; knows[871] = true; M:Toggle(true); local h = handles()
  assert(h.shieldWall.shown == false and h.lastStand.shown == true)
  knows[871] = nil; M:Toggle(false) end},
{"an alert for a spell not learned can be moved like the others, as test mode shows it", function()
  reset(); knows[871] = true; M:Toggle(true); local h = handles()
  assert(DB:Alert("shieldWall").enabled and h.shieldWall.shown == true and E:Evaluate("shieldWall", 1) == true)
  knows[871] = nil; M:Toggle(false) end},
{"Only spells I know changed while moving: Refresh takes the handle away and brings it back; off, it does nothing", function()
  reset(); knows[871] = true; M:Toggle(true); local h = handles()
  DB:Profile().knownOnly = true; assert(h.shieldWall.shown == true)        -- nothing has told the mover yet
  M:Refresh(); assert(h.shieldWall.shown == false and h.lastStand.shown == true)
  DB:Profile().knownOnly = false; M:Refresh(); assert(h.shieldWall.shown == true)
  M:Toggle(false); M:Refresh(); assert(h.shieldWall.shown == false and not M:IsOn())
  knows[871] = nil end},
{"move mode leaves test mode on when the player had it on", function()
  reset(); E:Test(true); M:Toggle(true); M:Toggle(false); assert(E:IsTesting()) end},
{"handles of alerts at one position are stacked, and dropping saves the alert's own position", function()
  reset(); M:Toggle(true); local h = handles()
  assert(h.overpower.dy == 0 and h.execute.dy > 0)       -- both start at the screen centre
  h.execute.GetCenter = function() return 700, 300 - h.execute.dy end
  h.execute.scripts.OnDragStart(h.execute); h.execute.scripts.OnDragStop(h.execute)
  local o = DB:Alert("execute"); assert(o.x == 200 and o.y == -100, o.x .. " " .. o.y)
  assert(h.execute.dy == 0)                              -- alone at its new place
  M:ResetPosition("execute"); assert(o.x == 0 and o.y == 0) end},
{"Gore Drinker's gems have a handle of their own: dropping it saves their offset, the alert stays; reset puts both back", function()
  reset(); M:Toggle(true); local h = handles()["goreDrinker#gems"]; assert(h and h.shown == true and handles()["overpower#gems"] == nil)
  local o = DB:Alert("goreDrinker"); local gx, gy = ns.Alerts:GemsAt("goreDrinker")
  assert(o.gemY == -37 and gx == o.x and math.abs(gy - (o.y - 88 * o.size - 37)) < 0.001, gy)    -- under the feet at its small size
  h.GetCenter = function() return 500 + gx + 120, 400 + gy - 28 + 50 end      -- 120 right, 50 up (the handle hangs 28 under)
  local x, y = o.x, o.y
  h.scripts.OnDragStart(h); h.scripts.OnDragStop(h)
  assert(o.gemX == 120 and o.gemY == 13 and o.x == x and o.y == y, o.gemX .. " " .. o.gemY)
  local gx2, gy2 = ns.Alerts:GemsAt("goreDrinker"); assert(gx2 == gx + 120 and math.abs(gy2 - (gy + 50)) < 0.001)
  M:ResetPosition("goreDrinker"); assert(o.gemX == 0 and o.gemY == -37) end},
{"entering combat ends move mode", function()
  reset(); M:Toggle(true)
  for _, w in ipairs(made) do if w.calls.RegisterEvent then w.scripts.OnEvent() end end
  assert(not M:IsOn()) end},
}

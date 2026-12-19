-- The animated button effects: FxList.lua as packed, Glow drawing them, their defaults and
-- the one step that brings an older profile to them.
local made = {}
CreateFrame = function(_, _, parent) local w = Stub.widget(); w.parent = parent; w.made = {}; made[#made + 1] = w
    -- its textures and animation groups, to look at what was asked of them
    local create = w.CreateTexture
    w.CreateTexture = function(self, ...) local t = create(self, ...); self.made[#self.made + 1] = t; return t end
    return w
end
InCombatLockdown = function() return false end
C_Texture = { GetAtlasInfo = function() return {} end }

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "FxList.lua"}) do Stub.load(f, ns) end
ns.Engine = { Subscribe = function() end }
ns.Bars = { OnRescan = function() end, ButtonsFor = function() return {} end, Buttons = function() return {} end }
Stub.load("Glow.lua", ns)
local G, DB, Fx = ns.Glow, ns.DB, ns.FxList
local function button() local b = Stub.widget(); b.IsProtected = function() return false end; b.GetWidth = function() return 40 end
    b.GetHeight = function() return 40 end; return b end
local function glowOf(b) for _, w in ipairs(made) do if w.parent == b then return w end end end
local function size(path)       -- width and height from a TGA's header
    local f = assert(io.open(path, "rb")); local h = f:read(18); local all = f:seek("end"); f:close()
    return h:byte(13) + h:byte(14) * 256, h:byte(15) + h:byte(16) * 256, h:byte(3), h:byte(17), all
end

return {
{"the list: a few effects, each with what Glow needs and a flipbook file of the right shape", function()
  assert(#Fx >= 3 and Fx.COLS == 8 and Fx.ROWS == 4 and Fx.FRAMES == 32)
  local seen = {}
  for _, fx in ipairs(Fx) do
    assert(fx.key:match("^%l%w*$") and not seen[fx.key] and #fx.label > 0, fx.key); seen[fx.key] = true
    assert(fx.size > 1 and fx.size < 3.3 and math.abs(fx.x) < 1 and math.abs(fx.y) < 1, fx.key)
    assert(fx.seconds >= 0.5 and fx.seconds <= 4 and (fx.blend == "ADD" or fx.blend == "BLEND"), fx.key)
    local w, h, kind, depth, bytes = size("Rageborn/Media/Fx/" .. fx.key .. ".tga")
    assert(w == 1024 and h == 512 and kind == 2 and depth == 32 and bytes == 18 + 1024 * 512 * 4, fx.key)
  end
  assert(seen.flames, "Execute's own effect") end},
{"every effect is a glow style with a name, after the four plain ones", function()
  assert(table.concat(G.STYLES, " "):find("^procLoop ants pulse corners "))
  for _, fx in ipairs(Fx) do
    assert(G.IsEffect(fx.key) and ns.L["GLOW_" .. fx.key] == fx.label)
  end
  assert(#G.STYLES == 4 + #Fx and not G.IsEffect("pulse") and not G.IsEffect("gone") and not G.IsEffect(nil)) end},
{"an effect plays its file as a flipbook, placed by its cell and blended as its artist chose", function()
  for _, fx in ipairs(Fx) do
    local b = button(); G:Show(b, fx.key, 1, 0.5, 0, 0.8)
    local f = glowOf(b); local tex = f.made[1]
    assert(f.shown and f.calls.SetAlpha[1] == 0.8)
    assert(tex.calls.SetTexture[1] == "Interface\\AddOns\\Rageborn\\Media\\Fx\\" .. fx.key and tex.calls.SetBlendMode[1] == fx.blend)
    assert(tex.calls.SetPoint[1] == "CENTER" and tex.calls.SetPoint[2] == f)
    assert(math.abs(tex.calls.SetPoint[4] - fx.x * 40) < 0.001 and math.abs(tex.calls.SetPoint[5] - fx.y * 40) < 0.001)
    assert(math.abs(tex.calls.SetSize[1] - fx.size * 40) < 0.001)
    G:Hide(b); assert(not f.shown)
  end end},
{"an effect wears its own colours; with Tint it is greyed and takes the alert's colour", function()
  local b = button(); local key = Fx[1].key
  G:Show(b, key, 1, 0.5, 0, 1); local tex = glowOf(b).made[1]
  assert(tex.calls.SetDesaturated[1] == false and tex.calls.SetVertexColor[2] == 1 and tex.calls.SetVertexColor[3] == 1)
  G:Show(b, key, 1, 0.5, 0, 1, true)
  assert(tex.calls.SetDesaturated[1] == true and tex.calls.SetVertexColor[2] == 0.5 and tex.calls.SetVertexColor[3] == 0)
  G:Show(b, key, 1, 0.5, 0, 1, false); assert(tex.calls.SetDesaturated[1] == false and tex.calls.SetVertexColor[3] == 1)
  -- a plain glow is always in the colour, Tint or not
  G:Show(b, "pulse", 0.2, 0.4, 0.6, 1); local plain = glowOf(b).made[2]
  assert(plain.calls.SetVertexColor[1] == 0.2 and plain.calls.SetDesaturated == nil) end},
{"a button that changed size since gets its glow sized and placed again", function()
  local b = button(); local fx = Fx[1]
  G:Show(b, fx.key, 1, 1, 1, 1); local f = glowOf(b); local tex = f.made[1]
  assert(math.abs(f.calls.SetSize[1] - fx.size * 40) < 0.001)
  b.GetWidth = function() return 60 end; b.GetHeight = function() return 50 end
  G:Show(b, fx.key, 1, 1, 1, 1)
  assert(math.abs(f.calls.SetSize[1] - fx.size * 60) < 0.001 and math.abs(f.calls.SetSize[2] - fx.size * 50) < 0.001)
  assert(math.abs(tex.calls.SetPoint[4] - fx.x * 60) < 0.001 and math.abs(tex.calls.SetPoint[5] - fx.y * 50) < 0.001)
  assert(math.abs(tex.calls.SetSize[1] - fx.size * 60) < 0.001)
  -- a plain glow too
  G:Show(b, "pulse", 1, 1, 1, 1); b.GetWidth = function() return 30 end; G:Show(b, "pulse", 1, 1, 1, 1)
  assert(math.abs(f.calls.SetSize[1] - 1.25 * 30) < 0.001) end},
{"a client that cannot play an effect shows the pulse instead, and never the sheet of pictures", function()
  -- a second copy of Glow: what it gives up on, it gives up on for good
  local other = Stub.load("Util.lua", {})
  for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "FxList.lua"}) do Stub.load(f, other) end
  other.Engine, other.Bars = ns.Engine, ns.Bars
  Stub.load("Glow.lua", other)
  local OG, key, refused = other.Glow, Fx[1].key, Fx[2].key
  local b = button(); OG:Show(b, "pulse", 1, 1, 1, 1); local f = glowOf(b)
  local pulse = f.made[1]; assert(pulse.shown == true)
  -- this client has no FlipBook animation
  local group = f.CreateAnimationGroup
  f.CreateAnimationGroup = function(self) local g = group(self); local create = g.CreateAnimation
    g.CreateAnimation = function(me, kind) if kind == "FlipBook" then error("no such animation") end; return create(me, kind) end
    return g end
  OG:Show(b, key, 1, 0.5, 0, 1)
  local sheet = f.made[2]
  assert(sheet.calls.SetTexture[1]:find(key, 1, true) and sheet.shown == false, "the sheet stays unseen")
  assert(pulse.shown == true and f.shown and pulse.calls.SetVertexColor[2] == 0.5, "the pulse stands in, in the alert's colour")
  OG:Show(b, key, 0, 1, 0, 1); assert(#f.made == 2, "not tried again")
  OG:Hide(b); assert(pulse.shown == false); OG:Show(b, key, 0, 1, 0, 1); assert(pulse.shown == true)
  -- on another button too, without a second attempt
  local b2 = button(); OG:Show(b2, key, 1, 1, 1, 1); assert(#glowOf(b2).made == 1)
  -- a file the client refuses
  local b3 = button(); OG:Show(b3, "pulse", 1, 1, 1, 1); local f3 = glowOf(b3)
  local texture = f3.CreateTexture
  f3.CreateTexture = function(self, ...) local t = texture(self, ...); t.SetTexture = function() return false end; return t end
  OG:Show(b3, refused, 1, 1, 1, 1)
  assert(#f3.made == 2 and f3.made[2].shown == false and f3.made[1].shown == true) end},
{"by default Execute's button is on fire, and every default names an effect there is", function()
  RagebornDB = nil; DB:Init("Bob-Realm")
  assert(DB:Alert("execute").glowStyle == "flames" and DB:Alert("execute").glowTint == false)
  assert(DB:Alert("overpower").glowStyle == "riposte" and DB:Alert("clapPull").glowStyle == "thunder" and DB:Alert("revenge").glowStyle == "steelGuard" and DB:Alert("victoryRush").glowStyle == "bloodletting")
  assert(DB:Alert("battleShout").glowStyle == "warcry" and DB:Alert("rageDump").glowStyle == "laurel")
  for _, def in ipairs(ns.Data.ALERTS) do
    local style = DB:Alert(def.key).glowStyle
    assert(style == "procLoop" or G.IsEffect(style), def.key .. " " .. tostring(style))
  end
  assert(DB:Alert("shieldWall").glowStyle == "procLoop" and DB:Profile().glowFx == 1) end},
{"an older profile: a glow still on the proc loop takes its effect once, a style the player picked stays", function()
  RagebornDB = { profiles = { ["Bob-Realm"] = { defaultsV = 16, alerts = {
    execute = { glowStyle = "procLoop" }, overpower = { glowStyle = "ants" }, shieldWall = { glowStyle = "procLoop" } } } } }
  DB:Init("Bob-Realm")
  assert(DB:Alert("execute").glowStyle == "flames" and DB:Alert("overpower").glowStyle == "ants" and DB:Alert("shieldWall").glowStyle == "procLoop")
  assert(DB:Profile().defaultsV == DB.Defaults().defaultsV and DB:Profile().glowFx == 1)
  -- a glow colour the player chose still shows on the effect (Tint); the spell's own colour leaves the effect in its colours
  local own = DB:Alert("revenge").glowColor
  RagebornDB = { profiles = { ["Bob-Realm"] = { defaultsV = 16, alerts = {
    execute = { glowStyle = "procLoop", glowColor = { r = 0, g = 0, b = 1 } },
    revenge = { glowStyle = "procLoop", glowColor = { r = own.r, g = own.g, b = own.b } },
    shieldWall = { glowStyle = "procLoop", glowColor = { r = 0, g = 0, b = 1 } },
    overpower = { glowStyle = "ants", glowColor = { r = 0, g = 0, b = 1 } } } } } }
  DB:Init("Bob-Realm")
  assert(DB:Alert("execute").glowStyle == "flames" and DB:Alert("execute").glowTint == true and DB:Alert("execute").glowColor.b == 1)
  assert(DB:Alert("revenge").glowStyle == "steelGuard" and DB:Alert("revenge").glowTint == false)
  assert(DB:Alert("shieldWall").glowTint == false and DB:Alert("overpower").glowTint == false)        -- no effect there: nothing to tint
  -- back on the proc loop by the player's hand: it stays there
  DB:Alert("execute").glowStyle = "procLoop"; DB:Init("Bob-Realm"); assert(DB:Alert("execute").glowStyle == "procLoop")
  -- a marker from a newer version, or one that is no number, is left alone or mended
  DB:Profile().glowFx = 9; DB:Init("Bob-Realm"); assert(DB:Profile().glowFx == 9)
  DB:Profile().glowFx = "x"; DB:Init("Bob-Realm"); assert(DB:Profile().glowFx == 1) end},
{"an older profile that saved a glow colour and no style: the effect comes tinted with it", function()
  RagebornDB = { profiles = { ["Bob-Realm"] = { defaultsV = 16, alerts = {
    execute = { glowColor = { r = 0, g = 0, b = 1 } }, revenge = { glow = false }, shieldWall = { glowColor = { r = 0, g = 0, b = 1 } } } } } }
  DB:Init("Bob-Realm")
  assert(DB:Alert("execute").glowStyle == "flames" and DB:Alert("execute").glowTint == true and DB:Alert("execute").glowColor.b == 1)
  assert(DB:Alert("revenge").glowStyle == "steelGuard" and DB:Alert("revenge").glowTint == false)
  assert(DB:Alert("shieldWall").glowStyle == "procLoop" and DB:Alert("shieldWall").glowTint == false) end},
{"a build without the effects keeps the proc loop everywhere", function()
  local bare = Stub.load("Util.lua", {})
  for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua"}) do Stub.load(f, bare) end
  RagebornDB = nil; bare.DB:Init("Bob-Realm"); assert(bare.DB:Alert("execute").glowStyle == "procLoop")
  -- its profile is not marked as having met the effects: the build that has them brings them
  assert(bare.DB:Profile().glowFx == nil)
  bare.DB:Alert("execute").glowColor.r, bare.DB:Alert("overpower").glowStyle = 0.123, "ants"
  DB:Init("Bob-Realm")
  assert(DB:Alert("execute").glowStyle == "flames" and DB:Alert("execute").glowTint == true and DB:Alert("overpower").glowStyle == "ants")
  assert(DB:Profile().glowFx == 1)
  bare.Engine, bare.Bars = ns.Engine, ns.Bars
  Stub.load("Glow.lua", bare); assert(#bare.Glow.STYLES == 4)
  -- and a saved effect that is gone draws the first style instead of failing
  bare.Glow:Show(button(), "flames", 1, 1, 1, 1) end},
}

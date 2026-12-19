local ADDON, ns = ...

-- Rageborn: the alert styles.
--   family "painted" our own painted art (Media\Art), painted on black and drawn with
--                   additive blending so the black is transparent. Proc art goes around
--                   and above the character, never over it: layout "sides" (a tall piece
--                   left of the character, mirrored on the right), "top" (a wide piece
--                   above the head) or "emblem" (a small piece above the head)
--   family "shape"  drawn from our own white textures (Media\Textures), tinted in game
--   family "game"   the game's own proc overlay art, by file ID, offered only when this
--                   client has the file
--   family "sigil"  the cyber sigilism set (Media\Art, SigilList.lua): white art made for one
--                   alert each, tinted in game, curved around the character or arched above
-- Each style also has a category, the gallery menu it is listed in (Styles.CATEGORIES): its
-- family.
--
-- A style is one builder: build(frame, ctx) -> style. frame is BASE_W x BASE_H, centred on
-- the alert. ctx = { key = alert key, icon = texture }. The style object may have:
--   SetColor(r, g, b, recolor)    required. Painted art keeps its own colours unless
--                                 recolor is true (then it is greyed and tinted)
--   SetSides(side)                two-sided styles: "both" | "left" | "right"; the two
--                                 pieces are style.left and style.right
--   SetIcon(texture)
--   SetTime(remaining, duration)  remaining nil = no timer
--   SetStacks(n, max, capped)     max = the most the effect can hold, when the alert knows it;
--                                 capped = at its cap (the gems turn gold). Every design shows
--                                 stacks: its own way, or a row of gems (Styles.Gems)
--   SetStackColor(r, g, b)        the colour of those gems
--   SetSpread(k)                  two-sided styles: how far apart (1 = as drawn)
--   SetPlace(place)               painted art: "auto" (as designed) | "sides" | "top"
--   SetHint(texture | nil)        a small icon of the stance to switch to
--   SetPart(part, shown)          part = "icon" | "timer" | "name"
--   SetDetails(dx, dy)            icon, time, name and stance hint as one block, moved from where the design
--                                 puts them (alerts up together make room for each other). Used
--                                 only where style.freeDetails says they stand free of the art;
--                                 in a ring, a frame or a bar the icon is the design
--   SetName(text)
--   Animate(elapsed, t)           every frame while shown; t = seconds since shown
-- Callers go through Styles.Call, so a style only implements what it draws.
-- A definition says what its style supports: def.sides (two-sided: side and spread apply)
-- and def.canPlace (it honours SetPlace).
-- Never ask a texture for "TRILINEAR" filtering: it crashes the Forever client.
local L = ns.L

local Styles = {}
ns.Styles = Styles

local TEX = "Interface\\AddOns\\Rageborn\\Media\\Textures\\"
local BASE_W, BASE_H = 240, 200
Styles.BASE_W, Styles.BASE_H = BASE_W, BASE_H

local sin, pi = math.sin, math.pi
local MAX_STACKS = 6        -- more than this is not drawn stack by stack

----------------------------------------------------------------------
-- Catalog
----------------------------------------------------------------------
local catalog, byKey = {}, {}

function Styles.Register(def)
    assert(type(def) == "table" and type(def.key) == "string", "style needs a key")
    assert(type(def.build) == "function", "style " .. def.key .. " needs a builder")
    assert(not byKey[def.key], "style " .. def.key .. " registered twice")
    def.category = def.category or def.family
    catalog[#catalog + 1] = def
    byKey[def.key] = def
end

-- Whether the client has a file (remembered). A game piece known to be missing from Forever's
-- files (ArtList.lua) is never asked about: the client says yes to it and draws a plain block.
local probe, exists = nil, {}
function Styles.FileExists(file)
    if exists[file] ~= nil then return exists[file] end
    if (ns.ART_ABSENT or {})[file] then exists[file] = false return false end
    if not probe then
        probe = CreateFrame("Frame")
        probe:Hide()
        probe.t = probe:CreateTexture()
    end
    local ok, res = pcall(probe.t.SetTexture, probe.t, file)
    pcall(probe.t.SetTexture, probe.t, nil)
    exists[file] = ok and res ~= false
    return exists[file]
end

local function usable(def)
    return def ~= nil and (def.file == nil or Styles.FileExists(def.file))
end

function Styles.Get(key)
    local def = byKey[key]
    if usable(def) then return def end
    return nil
end

-- The gallery's menus, in the order of their tabs.
Styles.CATEGORIES = { "game", "sigil", "painted", "shape" }

-- For the gallery: the alert's own game piece, the art made for this alert (sigil, then
-- painted), the art made for other alerts, the shape styles, then the rest of the game art.
-- Without an alert the made-for art is simply first.
-- category (one of Styles.CATEGORIES) keeps only that gallery menu's designs.
local ART_CLASSES = { "WARRIOR", "GENERIC", "DEATHKNIGHT", "DEMONHUNTER", "DRUID", "EVOKER", "HUNTER", "MAGE", "MONK",
                      "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK" }
function Styles.List(alertKey, category)
    local list = {}
    local function take(test)
        for _, def in ipairs(catalog) do
            if usable(def) and (category == nil or def.category == category) and test(def) then list[#list + 1] = def end
        end
    end
    -- the alert's own game piece, its default. Not offered to an alert without one: it would
    -- draw the fallback shield there.
    take(function(d) return d.key == "gameArt" and (alertKey == nil or Styles.OWN_ART[alertKey] ~= nil) end)
    for _, family in ipairs({ "sigil", "painted" }) do
        take(function(d) return d.family == family and alertKey ~= nil and d.alert == alertKey end)
    end
    for _, family in ipairs({ "sigil", "painted" }) do
        take(function(d) return d.family == family and (alertKey == nil or d.alert ~= alertKey) end)
    end
    take(function(d) return d.family == "shape" end)
    for _, class in ipairs(ART_CLASSES) do     -- the warrior's own first, then the plain arcs
        take(function(d) return d.family == "game" and d.key ~= "gameArt" and d.class == class end)
    end
    return list
end

-- The game's own overlay piece picked for an alert when this client has the file, else the
-- definition's shape (never an empty overlay). What a new profile gave an alert until the sigil
-- set became the default: older profiles are read by it (Database: repair).
function Styles.GameDefault(def)
    local file = Styles.OWN_ART[def.key]
    if file and Styles.FileExists(file) then return "gameArt" end
    if def.defaultStyle == "gameArt" then return "arcs" end
    return def.defaultStyle
end

-- The style a new profile gives an alert: its piece of the sigil set where it has one, else
-- what GameDefault says.
function Styles.DefaultFor(def)
    local sigil = "sigil:" .. def.key
    if Styles.Get(sigil) then return sigil end
    return Styles.GameDefault(def)
end

function Styles.Resolve(key)
    if Styles.Get(key) then return key end
    return "ring"
end

function Styles.Call(style, method, ...)
    local fn = style and style[method]
    if fn then return fn(...) end
end

----------------------------------------------------------------------
-- Building blocks
----------------------------------------------------------------------
local function Tex(parent, file, w, h, layer, x, y)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(file)
    t:SetSize(w, h)
    t:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
    return t
end

local function Font(parent, size, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(GameFontNormal:GetFont(), size, "OUTLINE")
    fs:SetTextColor(1, 1, 1)
    fs:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
    return fs
end

local function TimeText(rem)
    if not rem or rem <= 0 then return "" end
    if rem < 10 then return ("%.1f"):format(rem) end
    return ("%d"):format(rem + 0.5)
end
Styles.TimeText = TimeText

-- Stack gems: a row of iron sockets, one per stack the effect can hold, with a lit gem in the
-- alert's colour in each one still there (the look of combo points and runes). A charge used
-- bursts out of its socket; a new one pops in. Past MAX_STACKS: one gem with the count on it.
--   o = { size = px, gap = px between centres, x, y = the row's centre }
-- :Set(n, max, capped)  capped = the effect is at its cap (Sunder at five): the gems turn gold
-- :Animate(now)         every frame while shown
-- The game's own combo-point art (the retail rogue's, uf-roguecp-*) where the client has it,
-- else ours (tools/gen_textures.py: socket, gem, gemshine).
local SOCKET_TINT = { 0.8, 0.66, 0.48 }        -- ours: bronze, like the game's own frames
local GOLD = { 1, 0.83, 0.35 }
local BURST, POP_IN = 0.12, 0.16               -- a charge used goes out; a new one settles 75 -> 110 -> 100 %
local ATLAS = { full = "uf-roguecp-bg", empty = "uf-roguecp-bg-dis", gem = "uf-roguecp-icon-red",
                shadow = "uf-roguecp-bg-shadow" }
local atlasOK
function Styles.GameGems()
    if atlasOK == nil then
        local info = C_Texture and C_Texture.GetAtlasInfo
        atlasOK = false
        if info then
            atlasOK = true
            for _, name in pairs(ATLAS) do
                local ok, got = pcall(info, name)
                if not ok or type(got) ~= "table" then atlasOK = false end
            end
        end
    end
    return atlasOK
end
function Styles._resetGems() atlasOK = nil end      -- for the tests
local function Gems(f, o)
    local g = { slots = {}, colour = { 1, 1, 1 }, n = 0, parts = 0, capped = false, k = 1, dx = 0, dy = 0 }
    g.x, g.y = o.x or 0, o.y or 0          -- where the row is by design, before the player moves it
    local base, baseGap = o.size or 26, o.gap or ((o.size or 26) + 5)
    local size, gap = base, baseGap
    local game = Styles.GameGems()
    local count = Font(f, math.floor(size * 0.6), o.x or 0, o.y or 0)
    count:SetDrawLayer("OVERLAY", 7)
    count:Hide()
    g.count = count
    local function tint()
        local c = g.capped and GOLD or g.colour
        for _, sl in ipairs(g.slots) do
            sl.gem:SetVertexColor(unpack(c)); sl.glow:SetVertexColor(c[1], c[2], c[3], 0.55)
            sl.burst:SetVertexColor(unpack(c))
        end
    end
    local function slot(i)
        local sl = g.slots[i]
        if sl then return sl end
        sl = {}
        sl.socket = Tex(f, TEX .. "socket", size, size, "OVERLAY")
        sl.socket:SetDrawLayer("OVERLAY", 1)
        sl.glow = Tex(f, TEX .. "glow", size * 1.6, size * 1.6, "OVERLAY"); sl.glow:SetBlendMode("ADD")
        sl.glow:SetDrawLayer("OVERLAY", 2)
        sl.gem = Tex(f, TEX .. "gem", size, size, "OVERLAY"); sl.gem:SetDrawLayer("OVERLAY", 3)
        sl.shine = Tex(f, TEX .. "gemshine", size, size, "OVERLAY"); sl.shine:SetBlendMode("ADD")
        sl.shine:SetDrawLayer("OVERLAY", 4)
        if game then        -- the game's art: its socket shades itself, its red gem is greyed to take the tint
            sl.socket:SetAtlas(ATLAS.empty); sl.gem:SetAtlas(ATLAS.gem); sl.gem:SetDesaturated(true)
            sl.shadow = Tex(f, nil, size * 1.3, size * 1.3, "OVERLAY"); sl.shadow:SetAtlas(ATLAS.shadow)
            sl.shadow:SetDrawLayer("OVERLAY", 0)
            sl.shine:SetTexture(nil)
        else
            sl.socket:SetVertexColor(unpack(SOCKET_TINT))
        end
        sl.burst = Tex(f, TEX .. "spark", size * 2, size * 2, "OVERLAY"); sl.burst:SetBlendMode("ADD")
        sl.burst:SetDrawLayer("OVERLAY", 5)
        sl.burst:SetShown(false)
        g.slots[i] = sl
        tint()
        return sl
    end
    function g:SetColor(r, gg, b) self.colour = { r, gg, b }; tint() end
    function g:Set(n, max, capped)
        n = n and n > 0 and n or 0
        local many = n > MAX_STACKS
        local parts = n == 0 and 0 or many and 1 or math.min(MAX_STACKS, math.max(n, max or self.parts))     -- a known maximum wins over what was shown before
        local now = GetTime()
        for i = 1, math.max(#self.slots, parts) do
            local sl = slot(i)
            local lit = many and i == 1 or i <= n
            local wasLit = i <= self.parts and sl.lit
            -- Charges can go and come back within a moment (three used in half a second, then all
            -- three back): each gem only ever plays its latest change.
            if wasLit and not lit and i <= parts then sl.went, sl.came = now, nil end       -- used: it bursts out
            if lit and not wasLit and self.parts > 0 then sl.came, sl.went = now, nil end   -- gained: it pops in
            sl.lit, sl.on = lit, i <= parts
            sl.socket:SetPoint("CENTER", f, "CENTER", g.x + self.dx + gap * (i - (parts + 1) / 2), g.y + self.dy)
            for _, t in ipairs({ sl.glow, sl.gem, sl.shine, sl.burst, sl.shadow }) do
                t:SetPoint("CENTER", sl.socket, "CENTER", 0, sl.shadow == t and -4 * self.k or 0)
            end
            if game then sl.socket:SetAtlas(lit and ATLAS.full or ATLAS.empty); sl.socket:SetSize(size, size) end
            if sl.shadow then sl.shadow:SetShown(i <= parts) end
            sl.socket:SetShown(sl.on)
            sl.gem:SetShown(sl.on and (lit or sl.went ~= nil))
            sl.shine:SetShown(sl.on and lit); sl.glow:SetShown(sl.on and lit)
            if not sl.on then sl.went, sl.came = nil, nil; sl.burst:SetShown(false) end
        end
        count:SetText(many and n or "")
        count:SetShown(many)
        count:SetPoint("CENTER", f, "CENTER", g.x + self.dx, g.y + self.dy)
        self.n, self.parts = n, parts
        if self.capped ~= (capped == true) then
            self.capped = capped == true
            tint()
            -- at the cap: every gem gleams once
            if self.capped then for i = 1, parts do if self.slots[i].lit then self.slots[i].came = now end end end
        end
    end
    -- The player's own place for the row: an offset from the design's, in the frame's units.
    function g:SetOffset(dx, dy)
        dx, dy = dx or 0, dy or 0
        if dx == self.dx and dy == self.dy then return end
        self.dx, self.dy = dx, dy
        self:Set(self.n, self.parts > 0 and self.parts or nil, self.capped)
    end
    -- k: the gems' size against the frame's own (1 / the alert's scale, so they keep their size on screen)
    function g:SetScale(k)
        k = k or 1
        if k == self.k then return end
        self.k, size, gap = k, base * k, baseGap * k
        for _, sl in ipairs(self.slots) do
            sl.socket:SetSize(size, size); sl.gem:SetSize(size, size); sl.shine:SetSize(size, size)
            sl.glow:SetSize(size * 1.6, size * 1.6)
            if sl.shadow then sl.shadow:SetSize(size * 1.3, size * 1.3) end
        end
        count:SetFont(GameFontNormal:GetFont(), math.floor(base * 0.6 * k), "OUTLINE")
        self:Set(self.n, nil, self.capped)
    end
    function g:Clear() self.parts = 0; self:Set(0) end
    local function ease(k) return 1 - (1 - k) * (1 - k) end
    function g:Animate(now)
        for _, sl in ipairs(self.slots) do
            if sl.on and sl.went then
                local k = (now - sl.went) / BURST
                if k >= 1 then
                    sl.went = nil; sl.gem:SetShown(false); sl.burst:SetShown(false)
                else
                    sl.gem:SetShown(true); sl.gem:SetAlpha(1 - k)
                    sl.gem:SetSize(size * (1 - 0.5 * ease(k)), size * (1 - 0.5 * ease(k)))
                    sl.burst:SetShown(true); sl.burst:SetAlpha(1 - k)
                    sl.burst:SetSize(size * (1 + 0.6 * ease(k)), size * (1 + 0.6 * ease(k)))    -- to 1.6 x, no further
                end
            elseif sl.on and sl.came then
                local k = (now - sl.came) / POP_IN
                if k >= 1 then
                    sl.came = nil; sl.gem:SetSize(size, size); sl.burst:SetShown(false)
                else
                    -- 75 % up to 110 % in the first half, settling to 100 %
                    local grow = k < 0.5 and 0.75 + 0.35 * ease(k * 2) or 1.1 - 0.1 * ease(k * 2 - 1)
                    sl.gem:SetAlpha(1); sl.gem:SetSize(size * grow, size * grow)
                    sl.burst:SetShown(true); sl.burst:SetAlpha(0.8 * (1 - k)); sl.burst:SetSize(size * 1.6, size * 1.6)
                end
            elseif sl.on then
                sl.gem:SetAlpha(1)
            end
        end
    end
    return g
end
Styles.Gems = Gems

-- What every style shares: parts that can be hidden, the timer text, the name, the hint.
local function Base(f, ctx, o)
    local s = { parts = { icon = {}, timer = {}, name = {} } }
    if o.icon then
        local size = o.icon
        s.icon = Tex(f, ctx.icon, size, size, "ARTWORK", o.iconX, o.iconY)
        s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        s.parts.icon[1] = s.icon
        if o.round then
            pcall(function()
                local mask = f:CreateMaskTexture()
                mask:SetTexture(TEX .. "mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                mask:SetAllPoints(s.icon)
                s.icon:AddMaskTexture(mask)
            end)
        end
    end
    s.timer = Font(f, o.timerSize or 18, o.timerX, o.timerY or -52)
    s.parts.timer[1] = s.timer
    s.name = Font(f, 12, 0, o.nameY or -72)
    s.parts.name[1] = s.name
    s.hint = Tex(f, nil, 26, 26, "OVERLAY", o.hintX or 40, o.hintY or 40)
    s.hint:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    s.hint:Hide()

    -- Stacks, for every design that has no way of its own to show them: a row of gems under the
    -- icon (o.stackY moves it). max = the most the effect holds.
    local gemY = o.stackY or -((o.icon or 40) / 2 + 18) + (o.iconY or 0)
    s.gems = Gems(f, { size = o.gemSize or 26, gap = o.gemGap, x = o.gemX or o.iconX or 0, y = gemY })
    function s.SetStackColor(r, g, b) s.gems:SetColor(r, g, b) end
    function s.SetStacks(n, max, capped)
        if not n and max then n = max end
        s.gems:Set(n, max, capped)
    end

    function s.SetIcon(texture) if s.icon then s.icon:SetTexture(texture) end end
    function s.SetTime(rem) s.timer:SetText(TimeText(rem)) end
    function s.SetName(text) s.name:SetText(text or "") end
    function s.SetHint(texture)
        if texture then s.hint:SetTexture(texture) end
        s.hint:SetShown(texture ~= nil)
    end
    function s.SetPart(part, shown)
        for _, region in ipairs(s.parts[part] or {}) do region:SetShown(shown) end
    end
    -- Icon, time and name as one block. iconTop: the block's top edge as built, for a design
    -- that draws it under the stack gems (underGems).
    -- (the stance hint goes with them: two alerts asking for two stances show both)
    local home = { icon = { o.iconX or 0, o.iconY or 0 }, timer = { o.timerX or 0, o.timerY or -52 }, name = { 0, o.nameY or -72 },
                   hint = { o.hintX or 40, o.hintY or 40 } }
    s.iconTop = (o.iconY or 0) + (o.icon or 0) / 2
    s.iconSize = o.icon or 0
    s.dx, s.dy = 0, 0
    function s.SetDetails(dx, dy)
        s.dx, s.dy = dx or 0, dy or 0
        for part, at in pairs(home) do
            if s[part] then s[part]:SetPoint("CENTER", f, "CENTER", at[1] + s.dx, at[2] + s.dy) end
        end
    end
    return s
end

-- Two-sided styles: show both pieces or only one.
local function Sides(s, left, right)
    s.left, s.right = left, right
    function s.SetSides(side)
        left:SetShown(side ~= "right")
        right:SetShown(side ~= "left")
    end
end

-- Colour presets for the settings window.
Styles.COLORS = {
    { key = "gold",   r = 1,    g = 0.82, b = 0.2 },
    { key = "rage",   r = 1,    g = 0.15, b = 0.1 },
    { key = "orange", r = 1,    g = 0.5,  b = 0.1 },
    { key = "tan",    r = 0.78, g = 0.61, b = 0.43 },   -- the warrior class colour
    { key = "green",  r = 0.3,  g = 0.9,  b = 0.3 },
    { key = "cyan",   r = 0.3,  g = 0.85, b = 1 },
    { key = "blue",   r = 0.25, g = 0.45, b = 1 },
    { key = "purple", r = 0.7,  g = 0.35, b = 1 },
    { key = "white",  r = 1,    g = 1,    b = 1 },
}

local function breathe(t, speed) return 0.5 + 0.5 * sin(t * (speed or 4)) end

----------------------------------------------------------------------
-- Shape styles
----------------------------------------------------------------------
-- The shape designs share their numbers (docs/procs/design.md): a border at 85 %, a faint steady
-- glow at 18 % behind it, nothing that moves but the time.
local EDGE_ALPHA, HALO_ALPHA = 0.85, 0.18

-- Icon in a ring, the time left swept over the icon
local function BuildRing(f, ctx)
    local s = Base(f, ctx, { icon = 56, round = true, timerY = 0, nameY = -74 })
    local glow = Tex(f, TEX .. "glow", 104, 104, "BACKGROUND"); glow:SetBlendMode("ADD")
    local ring = Tex(f, TEX .. "ring", 88, 88, "BORDER")
    local sweep = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    sweep:SetAllPoints(s.icon)
    sweep:SetDrawEdge(false)
    sweep:SetHideCountdownNumbers(true)
    pcall(sweep.SetSwipeTexture, sweep, TEX .. "mask")
    sweep:SetSwipeColor(0, 0, 0, 0.45)
    s.parts.icon[#s.parts.icon + 1] = sweep
    local shownFor
    function s.SetColor(r, g, b) ring:SetVertexColor(r, g, b, EDGE_ALPHA); glow:SetVertexColor(r, g, b, HALO_ALPHA) end
    function s.SetTime(rem, dur)
        s.timer:SetText(TimeText(rem))
        if not (rem and dur and dur > 0) then sweep:Clear(); shownFor = nil; return end
        local ends = GetTime() + rem
        if not shownFor or math.abs(shownFor - ends) > 0.3 then
            sweep:SetCooldown(ends - dur, dur); shownFor = ends
        end
    end
    return s
end

-- Icon in a square frame: a thin border in the alert's colour and a soft glow behind it
local function BuildSquare(f, ctx)
    local s = Base(f, ctx, { icon = 56, timerY = 0, nameY = -66 })
    local glow = Tex(f, TEX .. "glow", 96, 96, "BACKGROUND"); glow:SetBlendMode("ADD")
    local edges = {}
    for i, e in ipairs({ { 60, 2, 0, 29 }, { 60, 2, 0, -29 }, { 2, 60, -29, 0 }, { 2, 60, 29, 0 } }) do
        edges[i] = Tex(f, nil, e[1], e[2], "BORDER", e[3], e[4])
        edges[i]:SetColorTexture(1, 1, 1)
    end
    function s.SetColor(r, g, b)
        for _, e in ipairs(edges) do e:SetVertexColor(r, g, b, EDGE_ALPHA) end
        glow:SetVertexColor(r, g, b, HALO_ALPHA)
    end
    return s
end

-- Two arcs, left and right of the icon: solid and steady
local function BuildArcs(f, ctx)
    local s = Base(f, ctx, { icon = 44, stackY = -96 })      -- gems under the name: the time stands right under the icon
    local left = Tex(f, TEX .. "arc", 64, 128, "ARTWORK", -70, 0)
    local right = Tex(f, TEX .. "arc", 64, 128, "ARTWORK", 70, 0)
    right:SetTexCoord(1, 0, 0, 1)
    local spread, side = 1, "both"
    Sides(s, left, right)
    local setSides = s.SetSides
    function s.SetSides(v) side = v or "both"; setSides(side) end
    function s.Anchor()             -- one arc alone: move mode's label goes on it
        return side == "left" and -70 * spread or side == "right" and 70 * spread or 0, 0
    end
    function s.SetColor(r, g, b) left:SetVertexColor(r, g, b, 0.75); right:SetVertexColor(r, g, b, 0.75) end
    function s.SetSpread(k)
        spread = k or 1
        left:SetPoint("CENTER", f, "CENTER", -70 * spread, 0)
        right:SetPoint("CENTER", f, "CENTER", 70 * spread, 0)
    end
    return s
end

-- A square frame around the icon
local function BuildFrame(f, ctx)
    local s = Base(f, ctx, { icon = 56, timerY = 0, nameY = -68 })
    local frame = Tex(f, TEX .. "frame", 84, 84, "BORDER")
    local glow = Tex(f, TEX .. "glow", 96, 96, "BACKGROUND"); glow:SetBlendMode("ADD")
    function s.SetColor(r, g, b) frame:SetVertexColor(r, g, b, EDGE_ALPHA); glow:SetVertexColor(r, g, b, HALO_ALPHA) end
    return s
end

-- Icon with a bar that drains as the time runs out. Stacks (Sunder Armor's) are one large
-- count on the icon, gold at the cap: plain, read at a glance, no gems.
local function BuildBar(f, ctx)
    local s = Base(f, ctx, { icon = 36, iconX = -80, timerSize = 13, timerX = 70, timerY = 0, nameY = 18,
                             hintX = -80, hintY = 34 })
    local back = Tex(f, TEX .. "bar", 128, 16, "BACKGROUND"); back:SetVertexColor(0, 0, 0, 0.6)
    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetSize(124, 12)
    bar:SetPoint("CENTER", f, "CENTER", 4, 0)
    back:SetPoint("CENTER", f, "CENTER", 4, 0)
    bar:SetStatusBarTexture(TEX .. "bar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    local count = Font(f, 26, -80, 0)           -- over the icon's middle, as large as the icon allows
    count:SetDrawLayer("OVERLAY", 7)
    s.count = count
    s.noGems = true                             -- the gems every design starts with are never lit here: nothing to move
    local colour, gold = { 1, 1, 1 }, false
    function s.SetColor(r, g, b) colour = { r, g, b }; bar:SetStatusBarColor(unpack(gold and GOLD or colour)) end
    function s.SetTime(rem, dur)
        s.timer:SetText(TimeText(rem))
        bar:SetValue((rem and dur and dur > 0) and math.max(0, math.min(1, rem / dur)) or 1)
    end
    function s.SetStacks(n, _, capped)
        gold = capped == true
        bar:SetStatusBarColor(unpack(gold and GOLD or colour))
        count:SetText(n and n > 0 and n or "")
        if capped then count:SetTextColor(unpack(GOLD)) else count:SetTextColor(1, 1, 1) end
        if s.icon then s.icon:SetVertexColor(n and n > 0 and 0.55 or 1, n and n > 0 and 0.55 or 1, n and n > 0 and 0.55 or 1) end   -- dimmed under the count
    end
    return s
end

-- A glow along the four screen edges (low health). The glow ignores the alert's size and
-- position; icon, timer and name stand under the character, as with painted art.
local function BuildVignette(f, ctx)
    local s = Base(f, ctx, { icon = 36, iconY = -120, timerY = -150, nameY = -168, stackY = -88 })
    s.freeDetails, s.underGems = true, true
    local host = CreateFrame("Frame", nil, f)
    host:SetAllPoints(UIParent)
    host:SetFrameStrata("BACKGROUND")
    local depth = 96            -- a thin, soft rim: it warns without covering the fight
    local edges = {}
    local function Edge(point, w, h, l, r, t, b, quarterTurns)
        local e = host:CreateTexture(nil, "BACKGROUND")
        e:SetTexture(TEX .. "edge")
        if quarterTurns then e:SetRotation(quarterTurns * pi / 2) end
        e:SetTexCoord(l, r, t, b)
        e:SetPoint(point, host, point)
        if w then e:SetWidth(w); e:SetPoint("TOP", host, "TOP"); e:SetPoint("BOTTOM", host, "BOTTOM") end
        if h then e:SetHeight(h); e:SetPoint("LEFT", host, "LEFT"); e:SetPoint("RIGHT", host, "RIGHT") end
        edges[#edges + 1] = e
    end
    Edge("LEFT", depth, nil, 0, 1, 0, 1)
    Edge("RIGHT", depth, nil, 1, 0, 0, 1)
    -- top and bottom reuse the same gradient with swapped axes (texcoord corners)
    local top = host:CreateTexture(nil, "BACKGROUND")
    top:SetTexture(TEX .. "edge")
    top:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
    top:SetPoint("TOPLEFT", host, "TOPLEFT"); top:SetPoint("TOPRIGHT", host, "TOPRIGHT"); top:SetHeight(depth)
    local bottom = host:CreateTexture(nil, "BACKGROUND")
    bottom:SetTexture(TEX .. "edge")
    bottom:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
    bottom:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT")
    bottom:SetHeight(depth)
    edges[#edges + 1], edges[#edges + 2] = top, bottom
    s.fullScreen = true
    s.host = host
    function s.SetColor(r, g, b) for _, e in ipairs(edges) do e:SetVertexColor(r, g, b) end end
    function s.Animate(_, t) host:SetAlpha(0.18 + 0.10 * breathe(t, 2 * pi)) end      -- once a second
    return s
end

Styles.Register({ key = "ring", family = "shape", label = L.STYLE_RING, build = BuildRing })
Styles.Register({ key = "square", family = "shape", label = L.STYLE_SQUARE, build = BuildSquare })
Styles.Register({ key = "arcs", family = "shape", label = L.STYLE_ARCS, build = BuildArcs, sides = true })
Styles.Register({ key = "frame", family = "shape", label = L.STYLE_FRAME, build = BuildFrame })
Styles.Register({ key = "bar", family = "shape", label = L.STYLE_BAR, build = BuildBar })
Styles.Register({ key = "vignette", family = "shape", label = L.STYLE_VIGNETTE, build = BuildVignette })

----------------------------------------------------------------------
-- Game art: the client's own proc overlays
----------------------------------------------------------------------
-- Art drawn once above the character; everything else is drawn on both sides, mirrored
local TOP = { [449487] = true, [469752] = true, [449488] = true, [457658] = true, [450923] = true, [450924] = true,
              [460831] = true,
              [4699057] = true, [6160020] = true, [7549806] = true }     -- Lifespark, Overpowered Missiles, Moment of Craving

-- "gameArt": each alert's own default overlay
-- (the owner's picks: one piece and one placement per proc)
-- No piece made for another class's signature spell (the paladin sword was rejected).
local OWN_ART = { overpower = 603339,     -- White Tiger, greyed to steel
                  revenge = 1030393,      -- Bandits Guile, greyed to amber: an attack, not a block
                  execute = 449493,       -- Sudden Death, greyed to amber: the warrior's own, and not Enrage's piece again
                  victoryRush = 460831,   -- Fury of Stormrage, above, greyed to red
                  interrupt = 469752,     -- Serendipity, above, greyed to grey-brown
                  goreDrinker = 774420,   -- Tooth and Claw
                  enrage = 962497,        -- Raging Blow
                  battleShout = 449487,   -- Blood Surge, above, greyed to steel (GenericTop 01 vanished against a bright sky)
                  lowHealth = 450920,     -- GenericArc 04: short spikes pointing inward, unlike Execute's long strokes
                  shieldWall = 449494 }   -- Sword and Board
Styles.OWN_ART = OWN_ART
local FALLBACK_ART = 449494
-- The file "gameArt" draws for an alert: its pick, or the fallback where the client lacks it.
local function ownFile(alertKey)
    local file = OWN_ART[alertKey]
    return file and Styles.FileExists(file) and file or FALLBACK_ART
end

local PULSE = { lowHealth = true }     -- beats once a second in strength (80 to 100 %), never in size
local ART_ALPHA = 1                     -- steady: how strong a piece is drawn is the alert's opacity alone
local PAINT_ALPHA = 0.9                 -- painted art is drawn as light: a little under full

-- A piece whose own lines can each be a stack: our masks (Media\\Textures, tools/gen_textures.py),
-- one per line, outer line first. Each has a mirrored twin, name .. "r", for the right side.
local STACK_MASKS = { [774420] = { "claw1", "claw2", "claw3" } }     -- Tooth and Claw
local LINE_FADE = 0.3                   -- a used line fades out over this long

local function BuildArt(file)
    local masks = STACK_MASKS[file]
    return function(f, ctx)
        -- the gems sit under the character's feet, between the two pieces
        local s = Base(f, ctx, { icon = 40, nameY = -70, stackY = -88, gemSize = 26 })     -- the name clear of the gems
        s.freeDetails = true
        -- The game draws these pieces solid (alpha), not as light: red stays red, steel stays grey.
        local top = TOP[file]
        local W, H = top and 256 or 128, top and 128 or 256
        local art = { Tex(f, file, W, H, "ARTWORK", 0, 110) }
        if not top then
            art[2] = Tex(f, file, 128, 256, "ARTWORK")
            art[2]:SetTexCoord(1, 0, 0, 1)
        end
        s.left, s.right = art[1], art[2]
        -- Boost: a tint can only darken, so a dark piece is lifted by a twin drawn as light (additive)
        -- at that strength. One twin per texture, made when first needed; it follows its texture.
        local twins, boost = {}, 0
        local function twin(t, mask)
            if twins[t] ~= nil then return twins[t] end
            local ok, lit = pcall(function()
                local c = Tex(f, file, 1, 1, "ARTWORK")
                c:SetBlendMode("ADD")
                c:SetDrawLayer("ARTWORK", 1)
                if mask then c:AddMaskTexture(mask) end
                return c
            end)
            twins[t] = ok and lit or false
            return twins[t]
        end
        local masksOf = {}                  -- line -> its mask, for the line's twin
        local colour, grey, side, spread, parts, have = { 1, 1, 1 }, false, "both", 1, 0, 0
        -- Where the piece has a mask per line, the lines themselves are the stacks: a copy of the
        -- piece per line, a used one fading away. false once the client has refused a mask.
        local lines
        local function makeLines()
            if lines ~= nil then return lines end
            local made, all = { {}, {} }, {}
            local ok = pcall(function()
                for p = 1, 2 do
                    for i, name in ipairs(masks) do
                        local t = Tex(f, file, 128, 256, "ARTWORK")
                        all[#all + 1] = t
                        if p == 2 then t:SetTexCoord(1, 0, 0, 1) end
                        local m = f:CreateMaskTexture()
                        m:SetTexture(TEX .. name .. (p == 2 and "r" or ""), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                        m:SetAllPoints(t)
                        t:AddMaskTexture(m)
                        masksOf[t] = m
                        t:SetDesaturated(grey); t:SetVertexColor(unpack(colour))
                        made[p][i] = t
                    end
                end
            end)
            if not ok then for _, t in ipairs(all) do t:Hide() end end
            lines = ok and made or false
            return lines
        end
        local usedAt = {}                   -- line -> when it was used (it fades from then)
        local function onSide(p) return side == "both" or side == (p == 2 and "right" or "left") end
        local function layout()
            local byLine = parts > 0 and masks and not top and parts <= #masks and makeLines() or nil
            for p, list in ipairs(lines or {}) do
                for i, t in ipairs(list) do
                    local used = i <= #list - have
                    if used and not t.used and byLine then usedAt[t] = GetTime() end
                    if not used then usedAt[t] = nil end
                    t.used = used
                    t:SetShown(byLine ~= nil and onSide(p))
                    t:SetPoint("CENTER", f, "CENTER", (p == 2 and 150 or -150) * spread, 0)
                end
            end
            -- the whole piece, unless its lines are standing in for it
            for p, t in ipairs(art) do
                t:SetShown(not byLine and (top or onSide(p)))
                if not top then t:SetPoint("CENTER", f, "CENTER", (p == 2 and 150 or -150) * spread, 0) end
            end
        end
        layout()
        -- recolor: grey the piece first, so a piece with strong colours of its own takes the tint
        function s.SetColor(r, g, b, recolor)
            colour, grey = { r, g, b }, recolor == true
            for _, t in ipairs(art) do t:SetDesaturated(grey); t:SetVertexColor(r, g, b) end
            for _, list in ipairs(lines or {}) do for _, t in ipairs(list) do t:SetDesaturated(grey); t:SetVertexColor(r, g, b) end end
        end
        function s.SetSides(v) side = v or "both"; layout() end
        function s.SetSpread(k) spread = k or 1; layout() end
        function s.SetBoost(k) boost = math.max(0, math.min(1, k or 0)) end
        -- Where the piece stands, from the alert's middle: above the character, at one side of
        -- it, or (a pair) around it. Move mode puts the alert's label there.
        function s.Anchor()
            if top then return 0, 110 end
            return side == "left" and -150 * spread or side == "right" and 150 * spread or 0, 0
        end
        s.twins = twins
        -- Brings a texture's twin in line with it (drawn every frame from Animate): same place,
        -- size, mirror and colour, at the boost's share of its strength.
        local function follow(t, w, h, a, flipped)
            if boost <= 0 and not twins[t] then return end
            local c = twin(t, masksOf[t])
            if not c then return end
            local on = boost > 0 and a > 0 and t:IsShown() ~= false
            c:SetShown(on)
            if not on then return end
            c:ClearAllPoints(); c:SetPoint("CENTER", t, "CENTER", 0, 0)
            c:SetSize(w, h)
            if flipped then c:SetTexCoord(1, 0, 0, 1) end
            c:SetDesaturated(grey); c:SetVertexColor(unpack(colour))
            c:SetAlpha(a * boost)
        end
        local setGems = s.SetStacks
        function s.SetStacks(n, max, capped)
            setGems(n, max, capped)
            if not n and max then n = max end      -- an effect that always has charges: full until told otherwise
            if n and n > 0 and n <= MAX_STACKS then
                parts, have = math.max(parts, n, max or 0), n
            else
                parts, have = 0, 0
            end
            layout()
        end
        function s.Animate(_, t)
            -- the art breathes in size, 100 -> 108 % and back once a second, as the game's own
            -- overlays do (SpellActivationOverlay.xml); low health beats in strength instead
            local beat = PULSE[ctx.key]
            local grow = beat and 1 or 1 + 0.08 * breathe(t - 0.25, 2 * pi)
            local a = beat and ART_ALPHA * (0.8 + 0.2 * breathe(t, 2 * pi)) or ART_ALPHA
            for p, tex in ipairs(art) do
                tex:SetSize(W * grow, H * grow); tex:SetAlpha(a)
                follow(tex, W * grow, H * grow, a, p == 2)
            end
            local now = GetTime()
            for p, list in ipairs(lines or {}) do
                for _, tex in ipairs(list) do
                    tex:SetSize(128 * grow, 256 * grow)
                    local la = a
                    if tex.used then la = usedAt[tex] and a * math.max(0, 1 - (now - usedAt[tex]) / LINE_FADE) or 0 end
                    tex:SetAlpha(la)
                    follow(tex, 128 * grow, 256 * grow, la, p == 2)
                end
            end
        end
        return s
    end
end

Styles.Register({ key = "gameArt", family = "game", label = L.STYLE_GAME_ART, sides = true,
    build = function(f, ctx)
        return BuildArt(ownFile(ctx.key))(f, ctx)
    end })

-- Whether a design is drawn at both sides for this alert (the side and spread settings apply):
-- an alert's own game piece may be one drawn above.
function Styles.Sided(def, alertKey)
    if def.key == "gameArt" then return not TOP[ownFile(alertKey)] end
    return def.sides == true
end

for _, entry in ipairs(ns.ART or {}) do
    local file, name = entry[1], entry[2]
    Styles.Register({ key = "art" .. file, family = "game", label = name, file = file, class = entry[3],
        sides = not TOP[file], build = BuildArt(file) })
end

----------------------------------------------------------------------
-- Painted art: around and above the character, never over it
----------------------------------------------------------------------
local ART = "Interface\\AddOns\\Rageborn\\Media\\Art\\"
local SIDE_X, TOP_Y = 150, 130     -- distance from the character, times the spread

local SIZE = { sides = { 120, 180 }, top = { 180, 120 }, emblem = { 110, 110 } }
-- Which corner of the file each corner of the texture shows: SetTexCoord(UL, LL, UR, LR as
-- x, y). A quarter turn is exact this way; the texture is then sized with width and height
-- swapped. Side art bulges left in the file, top art has its foot at the bottom.
local UPRIGHT, MIRRORED = { 0, 1, 0, 1 }, { 1, 0, 0, 1 }
local ARCH = { 0, 1, 1, 1, 0, 0, 1, 0 }           -- a quarter turn clockwise: the left of the file is up
local TURN_LEFT = { 1, 0, 0, 0, 1, 1, 0, 1 }      -- a quarter turn the other way: the foot points right
local TURN_RIGHT = { 1, 1, 0, 1, 1, 0, 0, 0 }     -- TURN_LEFT mirrored: the foot points left

-- entry.blend, entry.w and entry.h, entry.color (white art: its own colour, until the alert's
-- Tint is on), entry.alpha (drawn that much fainter) and entry.fixed (not turned to another
-- place) are what the sigil set adds to the painted art's builder.
local function BuildPainted(entry)
    local file = ART .. entry.file
    local own = entry.layout == "sides" and "sides" or "top"
    local w, h = entry.w or SIZE[entry.layout][1], entry.h or SIZE[entry.layout][2]
    local strength = (entry.color and 1 or PAINT_ALPHA) * (entry.alpha or 1)
    return function(f, ctx)
        -- icon, timer and name under the character's feet, the icon off by default; the stack
        -- gems above them
        local s = Base(f, ctx, { icon = 36, iconY = -128, timerY = -158, nameY = -176, hintX = 0, hintY = -128, stackY = -96 })
        s.freeDetails, s.underGems = true, true
        -- the stance hint stands where the icon would, and beside it once the icon is shown
        local setPart, setDetails, iconShown = s.SetPart, s.SetDetails, false
        local function placeHint() s.hint:SetPoint("CENTER", f, "CENTER", (iconShown and 34 or 0) + s.dx, -128 + s.dy) end
        function s.SetPart(part, shown)
            setPart(part, shown)
            if part == "icon" then iconShown = shown and true or false; placeHint() end
        end
        function s.SetDetails(dx, dy) setDetails(dx, dy); placeHint() end
        -- two pieces: left and right of the character, or the first one alone above it
        local left, right = Tex(f, file, w, h, "ARTWORK"), Tex(f, file, w, h, "ARTWORK")
        local art = { left, right }
        s.left, s.right = left, right
        for _, t in ipairs(art) do t:SetBlendMode(entry.blend or "ADD") end
        local place, side, spread, pw, ph = own, "both", 1, w, h
        local function layout()
            local pair, turned = place == "sides", place ~= own
            pw, ph = turned and h or w, turned and w or h
            for _, t in ipairs(art) do t:SetSize(pw, ph) end
            left:SetTexCoord(unpack(turned and (pair and TURN_LEFT or ARCH) or UPRIGHT))
            right:SetTexCoord(unpack(turned and TURN_RIGHT or MIRRORED))
            left:SetPoint("CENTER", f, "CENTER", pair and -SIDE_X * spread or 0, pair and 0 or TOP_Y * spread)
            right:SetPoint("CENTER", f, "CENTER", SIDE_X * spread, 0)
            left:SetShown(not pair or side ~= "right")
            right:SetShown(pair and side ~= "left")
        end
        layout()
        function s.SetColor(r, g, b, recolor)
            if entry.color then
                if not recolor then r, g, b = entry.color[1], entry.color[2], entry.color[3] end
            elseif not recolor then r, g, b = 1, 1, 1 end
            for _, t in ipairs(art) do
                t:SetDesaturated(recolor == true and not entry.color)
                t:SetVertexColor(r, g, b)
            end
        end
        if not entry.fixed then
            function s.SetPlace(p) place = (p == "sides" or p == "top") and p or own; layout() end
        end
        function s.SetSides(v) side = v or "both"; layout() end
        function s.SetSpread(k) spread = k or 1; layout() end
        function s.Anchor()           -- as the game pieces have it: where a label for the alert belongs
            if place ~= "sides" then return 0, TOP_Y * spread end
            return side == "left" and -SIDE_X * spread or side == "right" and SIDE_X * spread or 0, 0
        end
        function s.Animate(_, t)      -- steady light, breathing in size like the game's overlays
            local grow = 1 + 0.08 * breathe(t - pi / 2 / (2 * pi), 2 * pi)
            for _, tex in ipairs(art) do tex:SetSize(pw * grow, ph * grow); tex:SetAlpha(strength) end
        end
        return s
    end
end

for _, entry in ipairs(ns.PAINTED or {}) do
    Styles.Register({ key = "paint:" .. entry.file, family = "painted", label = entry.label,
        alert = entry.alert, layout = entry.layout, file = ART .. entry.file,
        sides = entry.layout == "sides", canPlace = true, build = BuildPainted(entry) })
end

----------------------------------------------------------------------
-- Cyber sigilism: white art made for one alert each, drawn like a game piece
----------------------------------------------------------------------
-- A side piece is a game piece's 128 x 256 (a top piece 256 x 128) times the entry's scale, at
-- the same place; drawn solid in its own colour, not as light, so it reads on a bright sky.
for _, entry in ipairs(ns.SIGIL or {}) do
    local top = entry.layout == "top"
    local k = entry.scale or 1
    Styles.Register({ key = "sigil:" .. entry.alert, family = "sigil", label = entry.label,
        alert = entry.alert, layout = entry.layout, file = ART .. entry.file, sides = not top,
        color = entry.color,        -- the piece's own, worn until the alert's Tint is on
        build = BuildPainted({ file = entry.file, layout = entry.layout, blend = "BLEND", fixed = true,
            w = (top and 256 or 128) * k, h = (top and 128 or 256) * k, color = entry.color, alpha = entry.alpha }) })
end

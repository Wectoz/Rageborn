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
-- Each style also has an era, the gallery menu it is listed in: "legacy" (the game's own
-- art and our painted art in the old-game look) or "modern" (everything else).
--
-- A style is one builder: build(frame, ctx) -> style. frame is BASE_W x BASE_H, centred on
-- the alert. ctx = { key = alert key, icon = texture }. The style object may have:
--   SetColor(r, g, b, recolor)    required. Painted art keeps its own colours unless
--                                 recolor is true (then it is greyed and tinted)
--   SetSides(side)                two-sided styles: "both" | "left" | "right"; the two
--                                 pieces are style.left and style.right
--   SetIcon(texture)
--   SetTime(remaining, duration)  remaining nil = no timer
--   SetStacks(n, max)             max = the most the effect can hold, when the alert knows it.
--                                 Every design shows stacks: its own way, or a row of dots
--   SetStackColor(r, g, b)        the colour of those dots
--   SetSpread(k)                  two-sided styles: how far apart (1 = as drawn)
--   SetPlace(place)               painted art: "auto" (as designed) | "sides" | "top"
--   SetHint(texture | nil)        a small icon of the stance to switch to
--   SetPart(part, shown)          part = "icon" | "timer" | "name"
--   SetName(text)
--   Animate(elapsed, t)           every frame while shown; t = seconds since shown
-- Callers go through Styles.Call, so a style only implements what it draws.
-- A definition says what its style supports: def.sides (two-sided: side and spread apply)
-- and def.canPlace (it honours SetPlace).
-- Never ask a texture for "TRILINEAR" filtering: it crashes the Forever client.
local U, L = ns.U, ns.L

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
    def.era = def.era or (def.family == "game" and "legacy" or "modern")
    catalog[#catalog + 1] = def
    byKey[def.key] = def
end

-- Whether the client has a file (remembered).
local probe, exists = nil, {}
function Styles.FileExists(file)
    if exists[file] ~= nil then return exists[file] end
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

-- For the gallery: the alert's own game piece, the alert's own painted art, the other painted
-- art (only the legacy set is shipped), the shape styles, then the rest of the game art. Without an alert the painted art is simply first.
-- era ("modern" | "legacy") keeps only that gallery menu's designs.
local ART_CLASSES = { "WARRIOR", "GENERIC", "DEATHKNIGHT", "DRUID", "HUNTER", "MAGE", "MONK", "PALADIN", "PRIEST",
                      "ROGUE", "SHAMAN", "WARLOCK" }
function Styles.List(alertKey, era)
    local list = {}
    local function take(test)
        for _, def in ipairs(catalog) do
            if usable(def) and (era == nil or def.era == era) and test(def) then list[#list + 1] = def end
        end
    end
    -- the alert's own game piece, its default. Not offered to an alert without one: it would
    -- draw the fallback shield there.
    take(function(d) return d.key == "gameArt" and (alertKey == nil or Styles.OWN_ART[alertKey] ~= nil) end)
    take(function(d) return d.family == "painted" and alertKey ~= nil and d.alert == alertKey end)
    take(function(d) return d.family == "painted" and (alertKey == nil or d.alert ~= alertKey) end)
    take(function(d) return d.family == "shape" end)
    for _, class in ipairs(ART_CLASSES) do     -- the warrior's own first, then the plain arcs
        take(function(d) return d.family == "game" and d.key ~= "gameArt" and d.class == class end)
    end
    return list
end

-- The style a new profile gives an alert: the game's own overlay piece picked for it when
-- this client has the file, else the definition's shape (never an empty overlay).
function Styles.DefaultFor(def)
    local file = Styles.OWN_ART[def.key]
    if file and Styles.FileExists(file) then return "gameArt" end
    if def.defaultStyle == "gameArt" then return "arcs" end
    return def.defaultStyle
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

    -- Stacks, for every design that has no way of its own to show them: a row of dots under the
    -- icon (o.stackY moves it), one per stack, a used one dimmed. max = the most the effect holds.
    local dots, dotColour = {}, { 1, 1, 1 }
    local dotY = o.stackY or -((o.icon or 40) / 2 + 10) + (o.iconY or 0)
    function s.SetStackColor(r, g, b)
        dotColour = { r, g, b }
        for _, d in ipairs(dots) do d:SetVertexColor(r, g, b) end
    end
    function s.SetStacks(n, max)
        if not n and max then n = max end
        local parts = n and n > 0 and n <= MAX_STACKS and math.max(n, max or 0) or 0
        for i = 1, math.max(#dots, parts) do
            local d = dots[i]
            if not d then
                d = Tex(f, TEX .. "mask", 10, 10, "OVERLAY")
                d:SetVertexColor(unpack(dotColour))
                dots[i] = d
            end
            d:SetShown(i <= parts)
            d:SetAlpha(i <= parts - (n or 0) and 0.25 or 1)        -- used from the left
            d:SetPoint("CENTER", f, "CENTER", (o.iconX or 0) + 14 * (i - (parts + 1) / 2), dotY)
        end
    end
    s.dots = dots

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
-- Icon in a slowly turning ring, the time left swept over the icon
local function BuildRing(f, ctx)
    local s = Base(f, ctx, { icon = 64, round = true, timerY = 0, nameY = -82 })
    local glow = Tex(f, TEX .. "glow", 170, 170, "BACKGROUND"); glow:SetBlendMode("ADD")
    local ring = Tex(f, TEX .. "ring", 104, 104, "BORDER")
    local sweep = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    sweep:SetAllPoints(s.icon)
    sweep:SetDrawEdge(false)
    sweep:SetHideCountdownNumbers(true)
    pcall(sweep.SetSwipeTexture, sweep, TEX .. "mask")
    sweep:SetSwipeColor(0, 0, 0, 0.6)
    s.parts.icon[#s.parts.icon + 1] = sweep
    local shownFor
    function s.SetColor(r, g, b) ring:SetVertexColor(r, g, b); glow:SetVertexColor(r, g, b, 0.5) end
    function s.SetTime(rem, dur)
        s.timer:SetText(TimeText(rem))
        if not (rem and dur and dur > 0) then sweep:Clear(); shownFor = nil; return end
        local ends = GetTime() + rem
        if not shownFor or math.abs(shownFor - ends) > 0.3 then
            sweep:SetCooldown(ends - dur, dur); shownFor = ends
        end
    end
    function s.Animate(_, t)
        ring:SetRotation(t * 0.6)
        glow:SetAlpha(0.35 + 0.3 * breathe(t))
    end
    return s
end

-- Icon in a square frame: a thin border in the alert's colour and a soft glow behind it
local function BuildSquare(f, ctx)
    local s = Base(f, ctx, { icon = 56, timerY = 0, nameY = -66 })
    local glow = Tex(f, TEX .. "glow", 130, 130, "BACKGROUND"); glow:SetBlendMode("ADD")
    local edges = {}
    for i, e in ipairs({ { 60, 2, 0, 29 }, { 60, 2, 0, -29 }, { 2, 60, -29, 0 }, { 2, 60, 29, 0 } }) do
        edges[i] = Tex(f, nil, e[1], e[2], "BORDER", e[3], e[4])
        edges[i]:SetColorTexture(1, 1, 1)
    end
    function s.SetColor(r, g, b)
        for _, e in ipairs(edges) do e:SetVertexColor(r, g, b) end
        glow:SetVertexColor(r, g, b, 0.5)
    end
    function s.Animate(_, t) glow:SetAlpha(0.35 + 0.3 * breathe(t)) end
    return s
end

-- Two arcs, left and right of the icon
local function BuildArcs(f, ctx)
    local s = Base(f, ctx, { icon = 44 })
    local left = Tex(f, TEX .. "arc", 64, 128, "ARTWORK", -70, 0)
    local right = Tex(f, TEX .. "arc", 64, 128, "ARTWORK", 70, 0)
    right:SetTexCoord(1, 0, 0, 1)
    left:SetBlendMode("ADD"); right:SetBlendMode("ADD")
    local spread = 1
    Sides(s, left, right)
    function s.SetColor(r, g, b) left:SetVertexColor(r, g, b); right:SetVertexColor(r, g, b) end
    function s.SetSpread(k)
        spread = k or 1
        left:SetPoint("CENTER", f, "CENTER", -70 * spread, 0)
        right:SetPoint("CENTER", f, "CENTER", 70 * spread, 0)
    end
    function s.Animate(_, t)
        local a = 0.65 + 0.35 * breathe(t, 5)
        left:SetAlpha(a); right:SetAlpha(a)
    end
    return s
end

-- A pulsing square frame around the icon
local function BuildFrame(f, ctx)
    local s = Base(f, ctx, { icon = 56, timerY = 0, nameY = -68 })
    local frame = Tex(f, TEX .. "frame", 84, 84, "BORDER")
    local glow = Tex(f, TEX .. "glow", 150, 150, "BACKGROUND"); glow:SetBlendMode("ADD")
    function s.SetColor(r, g, b) frame:SetVertexColor(r, g, b); glow:SetVertexColor(r, g, b) end
    function s.Animate(_, t)
        local k = breathe(t, 3.5)
        frame:SetSize(84 + 6 * k, 84 + 6 * k)
        glow:SetAlpha(0.2 + 0.35 * k)
    end
    return s
end

-- Icon with a bar that drains as the time runs out
local function BuildBar(f, ctx)
    local s = Base(f, ctx, { icon = 30, iconX = -76, timerSize = 13, timerX = 70, timerY = 0, nameY = 18,
                             hintX = -76, hintY = 30 })
    local back = Tex(f, TEX .. "bar", 128, 16, "BACKGROUND"); back:SetVertexColor(0, 0, 0, 0.6)
    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetSize(124, 12)
    bar:SetPoint("CENTER", f, "CENTER", 0, 0)
    bar:SetStatusBarTexture(TEX .. "bar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    local stacks = Font(f, 13, -76, -24)
    function s.SetColor(r, g, b) bar:SetStatusBarColor(r, g, b) end
    function s.SetTime(rem, dur)
        s.timer:SetText(TimeText(rem))
        bar:SetValue((rem and dur and dur > 0) and math.max(0, math.min(1, rem / dur)) or 1)
    end
    function s.SetStacks(n) stacks:SetText(n and n > 0 and n or "") end
    return s
end

-- A glow along the four screen edges (low health). Ignores the alert's size and position.
local function BuildVignette(f, ctx)
    local s = Base(f, ctx, {})
    local host = CreateFrame("Frame", nil, f)
    host:SetAllPoints(UIParent)
    host:SetFrameStrata("BACKGROUND")
    local depth = 180
    local edges = {}
    local function Edge(point, w, h, l, r, t, b, quarterTurns)
        local e = host:CreateTexture(nil, "BACKGROUND")
        e:SetTexture(TEX .. "edge")
        e:SetBlendMode("ADD")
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
    top:SetTexture(TEX .. "edge"); top:SetBlendMode("ADD")
    top:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
    top:SetPoint("TOPLEFT", host, "TOPLEFT"); top:SetPoint("TOPRIGHT", host, "TOPRIGHT"); top:SetHeight(depth)
    local bottom = host:CreateTexture(nil, "BACKGROUND")
    bottom:SetTexture(TEX .. "edge"); bottom:SetBlendMode("ADD")
    bottom:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
    bottom:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT")
    bottom:SetHeight(depth)
    edges[#edges + 1], edges[#edges + 2] = top, bottom
    s.fullScreen = true
    s.host = host
    function s.SetColor(r, g, b) for _, e in ipairs(edges) do e:SetVertexColor(r, g, b) end end
    function s.Animate(_, t) host:SetAlpha(0.55 + 0.45 * breathe(t, 6)) end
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
              [460831] = true }

-- "gameArt": each alert's own default overlay
-- (the owner's picks: one piece and one placement per proc)
-- No piece made for another class's signature spell (the paladin sword was rejected).
local OWN_ART = { overpower = 603339,     -- White Tiger, greyed to steel
                  revenge = 1030393,      -- Bandits Guile, greyed to amber: an attack, not a block
                  execute = 962497,       -- Raging Blow, greyed to red
                  victoryRush = 460831,   -- Fury of Stormrage, above, greyed to red
                  interrupt = 469752,     -- Serendipity, above, greyed to grey-brown
                  goreDrinker = 774420,   -- Tooth and Claw
                  enrage = 962497,        -- Raging Blow
                  battleShout = 450923,   -- GenericTop 01, above
                  lowHealth = 450921,     -- GenericArc 05
                  shieldWall = 449494 }   -- Sword and Board
Styles.OWN_ART = OWN_ART
local FALLBACK_ART = 449494
-- The file "gameArt" draws for an alert: its pick, or the fallback where the client lacks it.
local function ownFile(alertKey)
    local file = OWN_ART[alertKey]
    return file and Styles.FileExists(file) and file or FALLBACK_ART
end

local PIP = 450920              -- GenericArc 04: a small pale arc, one per stack
local MAX_PIPS = MAX_STACKS
local PULSE = { lowHealth = true }     -- beats once a second, to stand apart from the other red arcs

-- A piece whose own lines can each be a stack: our masks (Media\\Textures, tools/gen_textures.py),
-- one per line, outer line first. Each has a mirrored twin, name .. "r", for the right side.
local STACK_MASKS = { [774420] = { "claw1", "claw2", "claw3" } }     -- Tooth and Claw

local function BuildArt(file)
    local masks = STACK_MASKS[file]
    return function(f, ctx)
        local s = Base(f, ctx, { icon = 40 })
        -- The game draws these pieces solid (alpha), not as light: red stays red, steel stays grey.
        local top = TOP[file]
        local art = { Tex(f, file, top and 256 or 128, top and 128 or 256, "ARTWORK", 0, 110) }
        if not top then
            art[2] = Tex(f, file, 128, 256, "ARTWORK")
            art[2]:SetTexCoord(1, 0, 0, 1)
        end
        s.left, s.right = art[1], art[2]
        -- With stacks the piece gives way to one small arc per stack at each side (or to its own
        -- lines, below); a stack used dims its arc (from the top). parts = the most stacks seen this application.
        local pips = { {}, {} }
        local colour, grey, side, spread, parts, have = { 1, 1, 1 }, false, "both", 1, 0, 0
        -- Where the piece has a mask per line, the lines themselves are the stacks: a copy of the
        -- piece per line. false once the client has refused a mask (then the small arcs do it).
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
                        t:SetDesaturated(grey); t:SetVertexColor(unpack(colour))
                        made[p][i] = t
                    end
                end
            end)
            if not ok then for _, t in ipairs(all) do t:Hide() end end
            lines = ok and made or false
            return lines
        end
        local function layout()
            local counting = parts > 0
            local byLine = counting and masks and not top and parts <= #masks and makeLines() or nil
            for p, list in ipairs(lines or {}) do
                for i, t in ipairs(list) do
                    t.used = i <= #list - have
                    t:SetShown(byLine ~= nil and (side == "both" or side == (p == 2 and "right" or "left")))
                    t:SetPoint("CENTER", f, "CENTER", (p == 2 and 150 or -150) * spread, 0)
                end
            end
            for p, t in ipairs(art) do
                t:SetShown(not counting and (top or side == "both" or side == (p == 2 and "right" or "left")))
                if not top then t:SetPoint("CENTER", f, "CENTER", (p == 2 and 150 or -150) * spread, 0) end
            end
            local h = math.min(96, 256 / math.max(parts, 1) - 6)
            for p, list in ipairs(pips) do
                for i = 1, math.max(#list, parts) do
                    local t = list[i]
                    if not t then
                        t = Tex(f, PIP, 1, 1, "ARTWORK")
                        if p == 2 then t:SetTexCoord(1, 0, 0, 1) end
                        t:SetVertexColor(unpack(colour))
                        list[i] = t
                    end
                    t.used = i <= parts - have
                    t:SetShown(not byLine and i <= parts and (side == "both" or side == (p == 2 and "right" or "left")))
                    t:SetSize(h, 2 * h)      -- the arc is the middle of its file: drawn large, the empty margins overlap
                    t:SetPoint("CENTER", f, "CENTER", (p == 2 and 150 or -150) * spread, (h + 6) * ((parts + 1) / 2 - i))
                end
            end
        end
        layout()
        -- recolor: grey the piece first, so a piece with strong colours of its own takes the tint
        function s.SetColor(r, g, b, recolor)
            colour, grey = { r, g, b }, recolor == true
            for _, t in ipairs(art) do t:SetDesaturated(grey); t:SetVertexColor(r, g, b) end
            for _, list in ipairs(lines or {}) do for _, t in ipairs(list) do t:SetDesaturated(grey); t:SetVertexColor(r, g, b) end end
            for _, list in ipairs(pips) do for _, t in ipairs(list) do t:SetVertexColor(r, g, b) end end
        end
        function s.SetSides(v) side = v or "both"; layout() end
        function s.SetSpread(k) spread = k or 1; layout() end
        function s.SetStacks(n, max)
            if not n and max then n = max end      -- an effect that always has charges: full until told otherwise
            -- shortcut: more than MAX_PIPS stacks keeps the whole piece, the arcs would be specks
            if n and n > 0 and n <= MAX_PIPS and Styles.FileExists(PIP) then
                parts, have = math.max(parts, n, max or 0), n
            else
                parts, have = 0, 0
            end
            layout()
        end
        function s.Animate(_, t)
            local a = PULSE[ctx.key] and 0.45 + 0.55 * breathe(t, 2 * pi) or 0.7 + 0.3 * breathe(t, 3)
            for _, tex in ipairs(art) do tex:SetAlpha(a) end
            for _, list in ipairs(pips) do for _, tex in ipairs(list) do tex:SetAlpha(tex.used and 0.2 or a) end end
            for _, list in ipairs(lines or {}) do for _, tex in ipairs(list) do tex:SetAlpha(tex.used and 0.2 or a) end end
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

local function BuildPainted(entry)
    local file = ART .. entry.file
    local own = entry.layout == "sides" and "sides" or "top"
    local w, h = SIZE[entry.layout][1], SIZE[entry.layout][2]
    return function(f, ctx)
        local s = Base(f, ctx, { icon = 36, timerY = -150, nameY = -168, hintX = 0, hintY = -120, stackY = -96 })
        s.icon:SetPoint("CENTER", f, "CENTER", 0, -120)   -- under the character's feet, off by default
        s.noIcon = true
        -- two pieces: left and right of the character, or the first one alone above it
        local left, right = Tex(f, file, w, h, "ARTWORK"), Tex(f, file, w, h, "ARTWORK")
        local art = { left, right }
        s.left, s.right = left, right
        for _, t in ipairs(art) do t:SetBlendMode("ADD") end
        local place, side, spread = own, "both", 1
        local function layout()
            local pair, turned = place == "sides", place ~= own
            for _, t in ipairs(art) do t:SetSize(turned and h or w, turned and w or h) end
            left:SetTexCoord(unpack(turned and (pair and TURN_LEFT or ARCH) or UPRIGHT))
            right:SetTexCoord(unpack(turned and TURN_RIGHT or MIRRORED))
            left:SetPoint("CENTER", f, "CENTER", pair and -SIDE_X * spread or 0, pair and 0 or TOP_Y * spread)
            right:SetPoint("CENTER", f, "CENTER", SIDE_X * spread, 0)
            left:SetShown(not pair or side ~= "right")
            right:SetShown(pair and side ~= "left")
        end
        layout()
        function s.SetColor(r, g, b, recolor)
            if not recolor then r, g, b = 1, 1, 1 end
            for _, t in ipairs(art) do
                t:SetDesaturated(recolor == true)
                t:SetVertexColor(r, g, b)
            end
        end
        function s.SetPlace(p) place = (p == "sides" or p == "top") and p or own; layout() end
        function s.SetSides(v) side = v or "both"; layout() end
        function s.SetSpread(k) spread = k or 1; layout() end
        function s.Animate(_, t)
            local a = 0.75 + 0.25 * breathe(t, 3)
            for _, tex in ipairs(art) do tex:SetAlpha(a) end
        end
        return s
    end
end

for _, entry in ipairs(ns.PAINTED or {}) do
    Styles.Register({ key = "paint:" .. entry.file, family = "painted", label = entry.label,
        era = entry.legacy and "legacy" or nil,
        alert = entry.alert, layout = entry.layout, file = ART .. entry.file,
        sides = entry.layout == "sides", canPlace = true, build = BuildPainted(entry) })
end

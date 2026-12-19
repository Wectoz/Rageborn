local ADDON, ns = ...

-- Rageborn: the glow on action buttons. While an alert is up, every button that casts its
-- spell carries one of our own frames: a child of the button, never Blizzard's glow (calling
-- that on an action button taints it).
--   glow   one frame per button, made once and kept
--   part   the textures and animation of one style on that frame (textures can't be
--          destroyed, so a style the player switches away from is hidden and kept)
-- A style is a plain glow in the alert's colour (the first four) or an effect: a flipbook of
-- our own drawn in its own colours (FxList.lua: flames on Execute), which takes the alert's
-- colour only when the player ticks Tint.
local U, Data = ns.U, ns.Data

local Glow = {}
ns.Glow = Glow

Glow.STYLES = { "procLoop", "ants", "pulse", "corners" }

local TEX = "Interface\\AddOns\\Rageborn\\Media\\Textures\\"
local FX = "Interface\\AddOns\\Rageborn\\Media\\Fx\\"

local glows = {}        -- button -> { frame, parts by style; part, key, asked: the style in use; w, h }
local broken = {}       -- style -> true: this client could not set its art up, "pulse" stands in
local up = {}           -- alert key -> the spells to press, for the alerts that are up
local lit = {}          -- the buttons the alerts light now
local switch = {}       -- alert key -> the stance spell to light when none of its own buttons is on screen
local waiting = false   -- a frame could not be made during the fight

-- One of the game's two glow flipbooks. Both are 30 pictures in 6 rows of 5 and loop in a
-- second (Blizzard's ActionButtonSpellAlertTemplate and
-- ActionBarButtonAssistedCombatHighlightTemplate). Gray, so the tint is the colour chosen.
local function loop(group, tex, rows, columns, frames, seconds)
    group:SetLooping("REPEAT")
    local a = group:CreateAnimation("FlipBook")
    a:SetTarget(tex)
    a:SetFlipBookRows(rows)
    a:SetFlipBookColumns(columns)
    a:SetFlipBookFrames(frames)
    a:SetFlipBookFrameWidth(0)
    a:SetFlipBookFrameHeight(0)
    a:SetDuration(seconds)
end

-- (Every style's textures start hidden: one whose set-up fails half way is never seen.)
local function flipbook(f, group, atlas)
    local tex = f:CreateTexture(nil, "OVERLAY")
    tex:Hide()
    tex:SetAllPoints(f)
    tex:SetAtlas(atlas)
    tex:SetDesaturated(true)
    loop(group, tex, 6, 5, 30, 1)
    return { tex }
end

-- One of our own effects: a flipbook file, drawn as light or solid as its artist chose. Its
-- cell is larger than the button and need not be centred on it (flames rise above), so the
-- texture is placed when shown, from the button's size. Without its animation the whole
-- sheet of pictures would lie over the button, so a file the client refuses is an error.
local function effect(f, group, fx)
    local list = ns.FxList
    local tex = f:CreateTexture(nil, "OVERLAY")
    tex:Hide()
    if tex:SetTexture(FX .. fx.key) == false then error("no file for " .. fx.key) end
    tex:SetBlendMode(fx.blend == "ADD" and "ADD" or "BLEND")
    loop(group, tex, list.ROWS, list.COLS, list.FRAMES, fx.seconds)
    return { tex }
end

-- The corner of the glow frame each bracket sits in, and how the art (drawn for the top
-- left) is mirrored for it. Texture coordinates past 1 leave the bracket short of the
-- middle of the side.
local CORNERS = {
    { "TOPLEFT", "BOTTOMRIGHT", 0, 1.4, 0, 1.4 },
    { "TOPRIGHT", "BOTTOMLEFT", 1.4, 0, 0, 1.4 },
    { "BOTTOMLEFT", "TOPRIGHT", 0, 1.4, 1.4, 0 },
    { "BOTTOMRIGHT", "TOPLEFT", 1.4, 0, 1.4, 0 },
}

-- size: the glow frame against the button. build(frame, group) -> its textures.
local LOOK = {
    procLoop = { size = 1.4, atlas = "UI-HUD-ActionBar-Proc-Loop-Flipbook" },
    ants = { size = 66 / 45, atlas = "rotationhelper_ants_flipbook" },
    -- a square frame breathing
    pulse = { size = 1.25, build = function(f, group)
        local tex = f:CreateTexture(nil, "OVERLAY")
        tex:Hide()
        tex:SetAllPoints(f)
        tex:SetTexture(TEX .. "frame")
        group:SetLooping("BOUNCE")
        local a = group:CreateAnimation("Alpha")
        a:SetTarget(tex)
        a:SetFromAlpha(1)
        a:SetToAlpha(0.3)
        a:SetDuration(0.6)
        return { tex }
    end },
    -- four brackets turning around the button's centre
    corners = { size = 1.13, build = function(f, group)
        local list = {}
        group:SetLooping("REPEAT")
        for i, c in ipairs(CORNERS) do
            local tex = f:CreateTexture(nil, "OVERLAY")
            tex:Hide()
            tex:SetTexture(TEX .. "corner")
            tex:SetTexCoord(c[3], c[4], c[5], c[6])
            tex:SetPoint(c[1], f, c[1], 0, 0)
            tex:SetPoint(c[2], f, "CENTER", 0, 0)
            local a = group:CreateAnimation("Rotation")
            a:SetTarget(tex)
            a:SetOrigin(c[2], 0, 0)
            a:SetDegrees(-360)
            a:SetDuration(6)
            list[i] = tex
        end
        return list
    end },
}

-- The effects join the list of styles, each under its key.
for _, fx in ipairs(ns.FxList or {}) do
    if not LOOK[fx.key] then
        Glow.STYLES[#Glow.STYLES + 1] = fx.key
        LOOK[fx.key] = { size = fx.size, fx = fx }
        ns.L["GLOW_" .. fx.key] = fx.label
    end
end

-- An effect has colours of its own, and a Tint box in the settings.
function Glow.IsEffect(style) return LOOK[style] ~= nil and LOOK[style].fx ~= nil end

-- The style to draw: the first one for a name we don't have, "pulse" when the client lacks
-- the flipbook or could not set the style up.
local function resolve(style)
    if not LOOK[style] then style = Glow.STYLES[1] end
    if broken[style] then return "pulse" end
    local atlas = LOOK[style].atlas
    if atlas and not U.Call(C_Texture and C_Texture.GetAtlasInfo, atlas) then style = "pulse" end
    return style
end

local function glowFor(button)
    local glow = glows[button]
    if glow then return glow end
    -- nothing is made on a protected button during a fight: its glow starts after it
    if InCombatLockdown() and U.Call(button.IsProtected, button) ~= false then
        waiting = true
        return nil
    end
    local f = U.MakeIn(button)      -- never CreateFrame with the button as parent: see U.MakeIn
    f:SetPoint("CENTER", button, "CENTER", 0, 0)
    f:SetFrameLevel((U.Call(button.GetFrameLevel, button) or 0) + 5)
    f:Hide()
    glow = { frame = f, parts = {} }
    glows[button] = glow
    return glow
end

local function build(f, key)
    local look = LOOK[key]
    local group = f:CreateAnimationGroup()
    local textures = look.fx and effect(f, group, look.fx) or look.atlas and flipbook(f, group, look.atlas) or look.build(f, group)
    return { textures = textures, group = group, fx = look.fx }
end

-- The part of a style on a glow, made on first use, and the style it is. A style this client
-- can't set up (an animation it lacks, a file it won't read) is given up for good and "pulse"
-- stands in; nil when even that fails.
local function partFor(glow, key)
    if glow.parts[key] then return glow.parts[key], key end
    if broken[key] then return end      -- "pulse" itself: nothing is tried twice
    local ok, part = pcall(build, glow.frame, key)
    if ok then
        glow.parts[key] = part
        return part, key
    end
    broken[key] = true
    if key ~= "pulse" then return partFor(glow, "pulse") end
end

local function play(part, on)
    for _, tex in ipairs(part.textures) do tex:SetShown(on) end
    if on then part.group:Play() else part.group:Stop() end
end

-- tint: an effect greyed and coloured r, g, b instead of in its own colours (a plain glow is
-- always in that colour).
function Glow:Show(button, style, r, g, b, a, tint)
    local glow = glowFor(button)
    if not glow then return end
    local f = glow.frame
    local changed = glow.asked ~= style
    if changed then
        -- the style in use changes only once the new one stands: a failure leaves the old glow whole
        local part, key = partFor(glow, resolve(style))
        if not part then return end
        if glow.part then play(glow.part, false) end
        glow.part, glow.key, glow.asked = part, key, style
    end
    -- sized and placed from the button, again when the button has changed size since
    local w, h = U.Call(button.GetWidth, button) or 36, U.Call(button.GetHeight, button) or 36
    if changed or glow.w ~= w or glow.h ~= h then
        local look = LOOK[glow.key]
        glow.w, glow.h = w, h
        f:SetSize(w * look.size, h * look.size)
        if look.fx then
            local tex = glow.part.textures[1]
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", f, "CENTER", look.fx.x * w, look.fx.y * h)
            tex:SetSize(w * look.size, h * look.size)
        end
    end
    local own = glow.part.fx and not tint
    for _, tex in ipairs(glow.part.textures) do
        if glow.part.fx then tex:SetDesaturated(not own) end
        if own then tex:SetVertexColor(1, 1, 1) else tex:SetVertexColor(r, g, b) end
    end
    f:SetAlpha(a or 1)
    if changed or not f:IsShown() then
        f:Show()
        play(glow.part, true)
    end
end

function Glow:Hide(button)
    local glow = glows[button]
    if not glow then return end
    if glow.part then play(glow.part, false) end
    glow.frame:Hide()
end

-- Lights the buttons of the alerts that are up and puts out the others. When two alerts
-- share a button, the first in Data.ALERTS gives the look.
--
-- Up in a stance that can't press it (Overpower in Berserker Stance), its button may be on a bar
-- page the stance doesn't show: when none of its buttons is on screen, the button of the stance
-- to switch to glows instead (on the stance bar, or on a bar).
local function evaluate()
    local want = {}
    for _, def in ipairs(Data.ALERTS) do
        local opt = up[def.key] and ns.DB:Alert(def.key)
        if opt and opt.glow then
            local seen = false
            for _, id in ipairs(up[def.key]) do
                for _, button in ipairs(ns.Bars:ButtonsFor(id)) do
                    want[button] = want[button] or opt
                    seen = seen or U.Call(button.IsVisible, button) ~= false
                end
            end
            if not seen and switch[def.key] then
                for _, button in ipairs(ns.Bars:ButtonsFor(switch[def.key])) do want[button] = want[button] or opt end
            end
        end
    end
    for button in pairs(lit) do
        if not want[button] then
            lit[button] = nil
            Glow:Hide(button)
        end
    end
    for button, opt in pairs(want) do
        lit[button] = true
        local c = opt.glowColor
        Glow:Show(button, opt.glowStyle, c.r, c.g, c.b, opt.glowOpacity, opt.glowTint)
    end
end

-- Out of combat, makes the frame of every bar button, so a proc in a fight finds it ready: also
-- on a button that only gets the spell when a stance swap turns the bar's page. (A bar addon we
-- can't list the buttons of: those an alert could light now.)
local function prepare()
    for _, button in ipairs(ns.Bars.Buttons and ns.Bars:Buttons() or {}) do glowFor(button) end
    for _, def in ipairs(Data.ALERTS) do
        for _, id in ipairs(def.spells or {}) do
            for _, button in ipairs(ns.Bars:ButtonsFor(id)) do glowFor(button) end
        end
    end
    for _, id in ipairs(Data.STANCE_SPELLS) do
        for _, button in ipairs(ns.Bars:ButtonsFor(id)) do glowFor(button) end
    end
end

-- The engine's news about one alert. The spell to glow is the one the engine names (the rank
-- known, the defensive that is ready), unless the alert lists its own in `press`.
function Glow:OnAlert(key, shown, info)
    local def = Data.BY_KEY[key]
    up[key] = shown and def and def.kind ~= "buff" and not (info and info.veiled) and (def.press or { info and info.spellID }) or nil
    switch[key] = up[key] and info and info.switchTo and Data.STANCE_SPELLS[info.switchTo] or nil
    evaluate()
end

function Glow:Start()
    ns.Engine:Subscribe(function(key, shown, info) Glow:OnAlert(key, shown, info) end)
    ns.Bars:OnRescan(function() prepare(); evaluate() end)
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent", function()
        if waiting then
            waiting = false
            evaluate()
        end
    end)
    prepare()
end

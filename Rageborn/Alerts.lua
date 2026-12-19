local ADDON, ns = ...

-- Rageborn: the alerts on screen. The engine says which alerts are up; this draws them in
-- the style the player chose and animates them from one OnUpdate.
--   frame  one per alert, carries position, size and opacity
--   body   one per style the alert has used (textures can't be destroyed, so a style
--          the player switches away from is hidden and kept); carries the pop on show
local U, Data, Styles = ns.U, ns.Data, ns.Styles

local Alerts = {}
ns.Alerts = Alerts

-- As the game's own proc overlays (SpellActivationOverlay.xml): fade in over FADE_IN, out over
-- FADE, at a steady size. The design itself carries the idle pulse (Styles), so nothing else breathes.
local FADE_IN, FADE, URGENT = 0.2, 0.1, 0.5
local URGENT_FLOOR = 0.75   -- about to run out: it beats, but never so faint it can't be read
local FADE_FLOOR = 0.4      -- how strong a lasting effect still is in its last moment
local AGAIN = 2             -- an alert back this soon after it went is the same one: no second pop or sound
local STANCE_SPELL = { 2457, 71, 2458 }     -- battle, defensive, berserker
local NO_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local GEM_HALF, GEM_COLUMN = 13, 60       -- half a stack gem's height; how far aside gems still stand over the details
local DETAIL_STEP = 110                   -- between the icons of alerts up together, on screen

local alerts, previews = {}, {}

-- An alert that is no spell of its own has its own icon.
local OWN_ICON = { lowHealth = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" }

local function spellIcon(id)
    return U.SpellTexture(id) or NO_ICON
end

-- The spell an alert stands for when the engine names none (a settings preview, test mode): the
-- highest rank this character knows that the client has art for, else the highest one it has
-- art for at all (a list may hold ranks or other races' spells that this client or character
-- lacks). Low health: the defensive it points at, as the engine picks it: the first that is
-- ready, and with none ready the first the character has.
local function ownSpell(key)
    local def = Data.BY_KEY[key]
    local D = ns.Detect
    local isKnown = D and D.IsKnown
    if def.defensives then
        local first
        for _, other in ipairs(def.defensives) do
            local id = isKnown and Data.Known(Data.BY_KEY[other], isKnown)
            if id and U.SpellTexture(id) then
                if D.CooldownLeft and D.CooldownLeft(id) == 0 then return id end
                first = first or id
            end
        end
        return first
    end
    local spells = def.spells or {}
    local any
    for i = #spells, 1, -1 do
        local id = spells[i]
        if U.SpellTexture(id) then
            if isKnown and U.Clean(isKnown(id)) == true then return id end
            any = any or id
        end
    end
    return any or isKnown and Data.Known(def, isKnown) or spells[#spells]
end

-- What an alert shows for a spell: icon and name, always of one and the same spell. That spell's
-- when the client has it, else the alert's own spell's, else the alert's own icon and text.
-- Never a question mark where there is something to show, never an empty name.
local function shownAs(key, id)
    if id == nil or not U.SpellTexture(id) then id = ownSpell(key) end
    local icon = U.SpellTexture(id)
    if icon then return icon, U.SpellName(id) or Alerts:Name(key) end
    return OWN_ICON[key] or NO_ICON, Alerts:Name(key)
end
local function iconOf(key, id) return (shownAs(key, id)) end

-- What a preview tells its design: the alert's spell, and a 10 s loop where it has time to count.
local function previewInfo(key, stacks)
    return { spellID = ownSpell(key), duration = Data.Timed(Data.BY_KEY[key]) and 10 or nil, stacks = stacks }
end

local function new(key, parent, preview)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(Styles.BASE_W, Styles.BASE_H)
    frame:Hide()
    return { key = key, frame = frame, bodies = {}, preview = preview }
end

-- Re-reads the alert's settings.
local function apply(a)
    local opt = ns.DB:Alert(a.key)
    if not opt then return end
    local f = a.frame
    local styleKey = Styles.Resolve(a.fixedStyle or opt.style)
    -- "gameArt" draws each alert's own art, so a preview that changes alert needs one per alert
    local bodyKey = styleKey == "gameArt" and styleKey .. a.key or styleKey
    local b = a.bodies[bodyKey]
    if not b then
        local body = CreateFrame("Frame", nil, f)
        body:SetSize(Styles.BASE_W, Styles.BASE_H)
        body:SetPoint("CENTER", f, "CENTER", 0, 0)
        local style = Styles.Get(styleKey).build(body, { key = a.key, icon = iconOf(a.key) })
        if a.preview and style.host then          -- a full-screen style stays inside its preview
            style.host:SetAllPoints(f)
            style.host:SetFrameStrata(f:GetFrameStrata())
        end
        b = { body = body, style = style }
        a.bodies[bodyKey] = b
    end
    for _, other in pairs(a.bodies) do other.body:SetShown(other == b) end
    a.body, a.style, a.opacity = b.body, b.style, a.fixedStyle and 1 or opt.opacity or 1
    a.fadeOut = opt.fadeOut == true and not a.fixedStyle    -- gallery tiles stay at full strength
    a.pulse = opt.pulse ~= false

    if not a.preview then
        a.off = opt.onScreen == false           -- sound and button glow only: nothing is drawn
        if a.info then f:SetShown(not a.off) end
        -- A design that fills the screen has no place or size of its own (the settings offer
        -- neither): its icon, time and name stand under the character, not where the alert sits
        -- for another design (a row near the screen's foot would put them under it).
        local full = a.style.fullScreen
        local scale = math.max(0.1, (full and 1 or opt.size or 1) * (ns.DB:Profile().scale or 1))
        f:SetScale(scale)
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", full and 0 or (opt.x or 0) / scale, full and 0 or ((opt.y or 0) + (a.lift or 0)) / scale)
        -- stack gems keep their size on screen whatever the alert's size (Gore Drinker is drawn at 75 %)
        if a.style.gems then
            a.style.gems:SetScale(1 / scale)
            a.style.gems:SetOffset((opt.gemX or 0) / scale, (opt.gemY or 0) / scale)
        end
        -- Icon, time and name as one block: beside those of the alerts up with it (a.shift, from
        -- arrange), and where the design draws them under the stack gems, under the gems as they
        -- stand on screen (their own size and place don't follow the alert's size).
        local st, drop = a.style, 0
        local counts = Data.BY_KEY[a.key].maxStacks or Data.BY_KEY[a.key].cap
        if st.underGems and st.gems and counts and math.abs(opt.gemX or 0) < GEM_COLUMN then
            local foot = st.gems.y + ((opt.gemY or 0) - GEM_HALF - 2) / scale
            drop = math.min(0, foot - st.iconTop)
        end
        if st.freeDetails then Styles.Call(st, "SetDetails", (a.shift or 0) / scale, drop) end
    end
    -- Each kind of design has its own colour and its own switch: a game piece is always tinted
    -- (greyed first when asked), a sigil or painted piece wears its own colours until its Tint
    -- is on. So a colour picked for a sigil leaves the alert's game piece as it was.
    local family = Styles.Get(styleKey).family
    local s, c, all = a.style, opt.colors[family] or opt.colors.shape, ns.DB:Profile()
    local tint = opt.recolor
    if family == "sigil" then tint = opt.tintSigil == true elseif family == "painted" then tint = opt.tintPainted == true end
    Styles.Call(s, "SetColor", c.r, c.g, c.b, tint)
    local own = Data.BY_KEY[a.key].stackColor       -- the gems' own colour (Gore Drinker: blood red), else the alert's
    if own then Styles.Call(s, "SetStackColor", own[1], own[2], own[3]) else Styles.Call(s, "SetStackColor", c.r, c.g, c.b) end
    Styles.Call(s, "SetPlace", opt.place)
    Styles.Call(s, "SetSpread", (opt.spread or 1) * (a.wide or 1))
    Styles.Call(s, "SetBoost", opt.boost)
    Styles.Call(s, "SetSides", opt.side)
    Styles.Call(s, "SetPart", "icon", opt.showIcon or all.iconAll or false)     -- its own setting, or everywhere
    Styles.Call(s, "SetPart", "name", opt.showName)
    Styles.Call(s, "SetPart", "timer", opt.showTimer or all.timerAll or false)
    a.shownInfo = nil       -- the style may be new: show the info again
end

-- What changes only when the engine says so: icon, name, stacks, stance hint.
local function showInfo(a, info)
    if a.shownInfo == info then return end
    a.shownInfo = info
    local s = a.style
    local icon, name = shownAs(a.key, info.spellID)
    Styles.Call(s, "SetIcon", icon)
    Styles.Call(s, "SetName", name)
    local def = Data.BY_KEY[a.key]
    local most = def.maxStacks or def.cap         -- what the effect can hold: Gore Drinker 3, Sunder 5
    Styles.Call(s, "SetStacks", info.stacks, most, def.cap ~= nil and (info.stacks or 0) >= def.cap)
    Styles.Call(s, "SetHint", info.hintStance and spellIcon(STANCE_SPELL[info.hintStance]) or nil)
end

-- One frame of an alert. Returns false once it has faded out.
local function draw(a, info, now, elapsed, fade)
    local t = now - a.since
    showInfo(a, info)
    Styles.Call(a.style, "SetTime", info.expires and math.max(0, info.expires - now) or nil, info.duration)
    Styles.Call(a.style, "Animate", elapsed, a.pulse and t or 0)     -- still: the design held at its first moment
    if a.style.gems then a.style.gems:Animate(now) end                 -- a charge used or gained
    local come = a.preview and 1 or math.min(1, t / FADE_IN)     -- a settings preview is simply there
    local breath = info.urgent and URGENT_FLOOR + (1 - URGENT_FLOOR) * (0.5 + 0.5 * math.sin(t * 2 * math.pi / URGENT)) or 1
    local alpha = a.opacity * (info.dim and 0.5 or 1) * breath * come
    -- a lasting effect dims with its time left, down to FADE_FLOOR at the end
    -- (not one with stacks to read: the count matters more than the time)
    if a.fadeOut and info.expires and (info.duration or 0) > 0 and not (info.stacks and info.stacks > 0) then
        local left = math.min(1, math.max(0, (info.expires - now) / info.duration))
        alpha = alpha * (FADE_FLOOR + (1 - FADE_FLOOR) * left)
    end
    a.frame:SetAlpha(alpha * fade)
    -- Veiled (low health in a fight): the client sets the body's opacity from your health. If it
    -- won't, the alert stays unseen rather than showing through the whole fight.
    if info.veiled then
        -- the answer may be hidden: it goes to SetAlpha as it came, never looked at here
        local ok, seen = ns.Detect.HealthAlpha("player", info.threshold or 0)
        if not ok or not pcall(a.body.SetAlpha, a.body, seen) then a.body:SetAlpha(0) end
        a.body.veiled = true        -- on the body: each design the alert has used has its own
    elseif a.body.veiled then
        a.body:SetAlpha(1)
        a.body.veiled = nil
    end
end

function Alerts:Update(now, elapsed)
    for _, a in pairs(alerts) do
        if a.info then
            local fade = 1
            if a.hiddenAt then fade = 1 - (now - a.hiddenAt) / FADE end
            if fade <= 0 then
                a.info, a.hiddenAt = nil, nil
                a.frame:Hide()
            elseif not a.off then
                draw(a, a.info, now, elapsed, fade)
            end
        end
    end
    for _, a in ipairs(previews) do
        if a.frame:IsVisible() then
            a.since = a.since or now
            local left = 10 - (now - a.since) % 10
            local stacks = Data.DemoStacks(Data.BY_KEY[a.key], left)
            -- a new count is new info (drawn once, not every frame)
            if stacks ~= a.info.stacks then a.info = previewInfo(a.key, stacks) end
            a.info.expires = a.info.duration and now + left or nil
            draw(a, a.info, now, elapsed, 1)
        else
            a.since = nil
        end
    end
end

-- Cues that would land on one spot while up together make room, as long as they stand where
-- they came (one the player moved is left alone): the pieces above the head stack upwards,
-- nearest first, and Low health's arcs step outside Execute's.
local ABOVE, ABOVE_STEP, WIDE = { "interrupt", "victoryRush", "battleShout" }, 96, 1.4
local function up(a) return a ~= nil and a.info ~= nil and not a.hiddenAt and not a.off end
-- The art that stands around the character as a game piece does: the alert's own game piece,
-- or a piece of the sigil set.
local function artStyle(key)
    local opt = ns.DB:Alert(key)
    local def = opt and Styles.Get(opt.style)
    return def and (def.key == "gameArt" or def.family == "sigil") and def or nil
end
local function atHome(key)
    local opt, def = ns.DB:Alert(key), ns.DB.Defaults().alerts[key]
    return opt and def and opt.x == def.x and opt.y == def.y and artStyle(key) ~= nil
end
-- At the screen's centre now: a design that fills the screen, or an alert the player left in the
-- middle that hasn't been lifted to make room above the head.
local function centred(a)
    local opt = ns.DB:Alert(a.key)
    return a.style.fullScreen or (opt.x == 0 and opt.y == 0 and (a.lift or 0) == 0)
end
-- Whether the alert draws anything but its art: an icon, a name, a time it has to count, or
-- right now the stance to switch to.
local function detailed(def, a)
    local opt, all = ns.DB:Alert(def.key), ns.DB:Profile()
    return opt.showIcon or all.iconAll or opt.showName or ((opt.showTimer or all.timerAll) and Data.Timed(def))
        or a.info.hintStance ~= nil
end
local function arrange()
    local n = 0
    for _, key in ipairs(ABOVE) do
        local a = alerts[key]
        if a then
            local def = artStyle(key)
            local lift = 0
            if up(a) and atHome(key) and def and not Styles.Sided(def, key) then lift = ABOVE_STEP * n; n = n + 1 end
            if a.lift ~= lift then a.lift = lift; apply(a) end
        end
    end
    local low = alerts.lowHealth
    if low then
        local wide = up(low) and up(alerts.execute) and atHome("lowHealth") and atHome("execute") and WIDE or 1
        if low.wide ~= wide then low.wide = wide; apply(low) end
    end
    -- Icons, times and names of alerts whose design stands at the screen's centre would be drawn
    -- on each other: side by side instead, in the list's order. One row for the designs that
    -- draw them at the centre, one for those that draw them under the character.
    -- A veiled alert (low health in a fight) is up the whole fight and seen only now and then:
    -- it takes no place among the others, which would leave a gap there, and stands past the
    -- row's end instead.
    local rows, slot = { centre = { n = 0 }, under = { n = 0 } }, {}
    for pass = 1, 2 do
        for _, def in ipairs(Data.ALERTS) do
            local a = alerts[def.key]
            if up(a) and (a.info.veiled ~= nil) == (pass == 2) and a.style and a.style.freeDetails and centred(a) and detailed(def, a) then
                local row = rows[a.style.underGems and "under" or "centre"]
                row[#row + 1] = a
                if pass == 1 then row.n = #row end
                slot[a] = { row, #row }
            end
        end
    end
    for _, a in pairs(alerts) do
        local s = slot[a]
        -- the middle of the alerts that are seen for sure; with none, of the first one
        local shift = s and (s[2] - (math.max(1, s[1].n) + 1) / 2) * DETAIL_STEP or 0
        if (a.shift or 0) ~= shift then a.shift = shift; apply(a) end
    end
end

-- Another target: what appears now is about another enemy, so it pops and sounds as new.
function Alerts:OnTarget()
    for _, a in pairs(alerts) do a.wentAt = nil end
end

-- The engine's news about one alert.
function Alerts:OnAlert(key, shown, info)
    local a = alerts[key]
    if not shown then
        if a and a.info and not a.hiddenAt then a.hiddenAt = GetTime(); a.wentAt = a.hiddenAt; arrange() end
        return
    end
    if not a then
        self:Frame(key)
        a = alerts[key]
    end
    if not a.info or a.hiddenAt then          -- it appears: pop, and the sound once
        -- Back within a moment (rage dipped under the cost, one read was refused): it never
        -- really went, so it neither pops nor sounds again.
        local now = GetTime()
        local back = a.wentAt ~= nil and now - a.wentAt < AGAIN
        a.hiddenAt, a.appeared = nil, true
        if not back or not a.since then a.since = now end
        if not back then a.sounded = false end
        Styles.Call(a.style, "SetStacks", nil)    -- a new application counts its parts afresh
        a.shownInfo = nil
        a.frame:SetShown(not a.off)
        if info.veiled then a.body:SetAlpha(0); a.body.veiled = true end     -- unseen until the client has had its say
    end
    -- Its sound, once each time it appears. A veiled alert (low health in a fight) can't know
    -- whether it is seen, so it stays silent until the game shows the answer: leaving the fight
    -- with health still low sounds then.
    if not info.veiled and not a.sounded then
        a.sounded = true
        ns.Sounds.Play(ns.DB:Alert(key).sound)
    end
    -- it came, the game now shows what it hid (or hides it again), or its stance hint comes or
    -- goes: the row is counted anew
    local came = a.info == nil or a.appeared or a.info.veiled ~= info.veiled
        or (a.info.hintStance ~= nil) ~= (info.hintStance ~= nil)
    a.info, a.appeared = info, nil
    if came then arrange() end
end

-- The alert's icon for lists: its own, or its spell or talent as this character knows it.
function Alerts:Icon(key)
    return OWN_ICON[key] or iconOf(key)
end

-- What the player calls the alert: its own text when it has one, else its spell's name.
function Alerts:Name(key)
    local own = rawget(ns.L, "ALERT_" .. key)
    if own then return own end
    return U.SpellName(ownSpell(key)) or key
end

-- Where the alert's stack gems are, as an offset from the screen centre, for move mode; nil
-- for an alert without charges to count or a design that draws no gems.
function Alerts:GemsAt(key)
    local def, opt = Data.BY_KEY[key], ns.DB:Alert(key)
    if not (def and def.maxStacks and opt) then return nil end
    self:Frame(key)
    local gems = alerts[key].style.gems
    if not gems then return nil end
    local scale = math.max(0.1, (opt.size or 1) * (ns.DB:Profile().scale or 1))
    return (opt.x or 0) + gems.x * scale + (opt.gemX or 0), (opt.y or 0) + gems.y * scale + (opt.gemY or 0)
end

-- The spellbook changed (a rank learned, a talent swapped): what is on screen and every settings
-- preview work out their spell again.
function Alerts:OnSpells()
    for _, a in pairs(alerts) do a.shownInfo = nil end
    for _, a in ipairs(previews) do a.info = previewInfo(a.key, a.info.stacks) end
end

-- The design an alert is drawn in now (for the tests).
function Alerts:Style(key) return alerts[key] and alerts[key].style end

function Alerts:Frame(key)
    if not alerts[key] then
        alerts[key] = new(key, UIParent)
        alerts[key].frame:SetFrameStrata("MEDIUM")
        apply(alerts[key])
    end
    return alerts[key].frame
end

function Alerts:Apply(key)
    if alerts[key] then apply(alerts[key]); arrange() end      -- it may have been moved: the others close up
    for _, a in ipairs(previews) do
        if a.key == key then apply(a) end
    end
end

-- A second instance for the settings window: always shown, a 10 s timer running in a loop.
-- The caller places and sizes the frame. With a style it shows that design at full opacity,
-- whatever the alert is set to (the gallery).
function Alerts:Preview(key, parent, style)
    local a = new(key, parent, true)
    a.fixedStyle = style
    a.info = previewInfo(key)
    a.frame.alert = a
    previews[#previews + 1] = a
    apply(a)
    a.frame:Show()
    return a.frame
end

-- Makes a preview show another alert.
function Alerts:Retarget(frame, key)
    local a = frame.alert
    if a.key == key then return end
    a.key, a.since = key, nil       -- its 10 s loop starts over: no half-faded first look
    a.info = previewInfo(key)
    apply(a)
end

function Alerts:Start()
    ns.Engine:Subscribe(function(key, shown, info) Alerts:OnAlert(key, shown, info) end)
    ns.DB:OnChange(function()
        for key in pairs(alerts) do Alerts:Apply(key) end
        for _, a in ipairs(previews) do apply(a) end
    end)
    local driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", function(_, elapsed) Alerts:Update(GetTime(), elapsed) end)
    pcall(driver.RegisterEvent, driver, "SPELLS_CHANGED")
    driver:SetScript("OnEvent", function() Alerts:OnSpells() end)
end

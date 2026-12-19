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
local STANCE_SPELL = ns.Data.STANCE_SPELLS     -- battle, defensive, berserker
local NO_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local GEM_HALF, GEM_COLUMN = 13, 60       -- half a stack gem's height; how far aside gems still stand over the details
local DETAIL_STEP, DETAIL_GAP = 110, 30   -- between the icons of alerts up together, on screen: at least, and clear of each other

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

-- The scale an alert's frame is drawn at. A design that fills the screen has no size of its own.
local function frameScale(a, opt)
    return math.max(0.1, (a.style.fullScreen and 1 or opt.size or 1) * (ns.DB:Profile().scale or 1))
end
-- Where an alert's stack gems (or its one big count) stand on screen, from the screen's centre;
-- nil for an alert that counts nothing or a design that draws no count.
local function gemsOf(g)
    local def, opt = Data.BY_KEY[g.key], ns.DB:Alert(g.key)
    local gems = g.style and g.style.gems
    if not (gems and opt and (def.maxStacks or def.cap)) then return nil end
    local full, scale = g.style.fullScreen, frameScale(g, opt)
    return (full and 0 or opt.x or 0) + gems.x * scale + (opt.gemX or 0),
           (full and 0 or (opt.y or 0) + (g.lift or 0)) + gems.y * scale + (opt.gemY or 0)
end
-- How far down an alert's icon, time and name must go to stand under the stack gems in their
-- column: its own, and those of every other alert drawn now (Gore Drinker's gems stand under
-- the character, where another sigil's icon would be). In the frame's own units; 0 for a design
-- that doesn't draw them down there.
local function dropFor(a, opt, scale)
    local st = a.style
    if not (st.underGems and st.iconTop) then return 0 end
    local full = st.fullScreen
    -- the block's column on screen, and the frame's height without its lift (the block doesn't lift)
    local x, y = (full and 0 or opt.x or 0) + (a.shift or 0), full and 0 or opt.y or 0
    local drop = 0
    for _, g in pairs(alerts) do
        if g == a or (g.info and not g.off) then
            local gx, gy = gemsOf(g)
            if gx and math.abs(gx - x) < GEM_COLUMN then
                drop = math.min(drop, (gy - GEM_HALF - 2 - y) / scale - st.iconTop)
            end
        end
    end
    return drop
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
    a.body, a.style, a.opacity = b.body, b.style, (a.fixedStyle or a.example) and 1 or opt.opacity or 1
    a.fadeOut = opt.fadeOut == true and not (a.fixedStyle or a.example)    -- tiles and fallback examples stay at full strength
    a.pulse = opt.pulse ~= false

    if not a.preview then
        a.off = opt.onScreen == false           -- sound and button glow only: nothing is drawn
        if a.info then f:SetShown(not a.off) end
        -- A design that fills the screen has no place or size of its own (the settings offer
        -- neither): its icon, time and name stand under the character, not where the alert sits
        -- for another design (a row near the screen's foot would put them under it).
        local full, scale = a.style.fullScreen, frameScale(a, opt)
        local lift = full and 0 or a.lift or 0
        f:SetScale(scale)
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", full and 0 or (opt.x or 0) / scale, full and 0 or ((opt.y or 0) + lift) / scale)
        -- stack gems keep their size on screen whatever the alert's size (Gore Drinker is drawn at 75 %)
        if a.style.gems then
            a.style.gems:SetScale(1 / scale)
            a.style.gems:SetOffset((opt.gemX or 0) / scale, (opt.gemY or 0) / scale)
        end
        -- Icon, time and name as one block: beside those of the alerts up with it (a.shift, from
        -- arrange), under the stack gems in its column as they stand on screen (dropFor), and
        -- not lifted with the art when that steps up above the head: lifted, an icon drawn under
        -- the character would climb onto the icons at the screen's centre.
        if a.style.freeDetails then
            a.dropped = dropFor(a, opt, scale)
            Styles.Call(a.style, "SetDetails", (a.shift or 0) / scale, a.dropped - lift / scale)
        end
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

local arrange
function Alerts:Update(now, elapsed)
    local gone = false
    for _, a in pairs(alerts) do
        if a.info then
            local fade = 1
            if a.hiddenAt then fade = 1 - (now - a.hiddenAt) / FADE end
            if fade <= 0 then
                a.info, a.hiddenAt = nil, nil
                a.frame:Hide()
                gone = true
            elseif not a.off then
                draw(a, a.info, now, elapsed, fade)
            end
        end
    end
    if gone then arrange() end       -- what it left behind (its place in the row, room under its gems) is given back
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
-- Where each alert starts out (the defaults are the same all session: built once, not in a fight
-- every time alerts make room).
local homes
local function atHome(key)
    homes = homes or ns.DB.Defaults().alerts
    local opt, def = ns.DB:Alert(key), homes[key]
    return opt and def and opt.x == def.x and opt.y == def.y and artStyle(key) ~= nil
end
-- At the screen's centre: a design that fills the screen, or an alert the player left in the
-- middle (one lifted to make room above the head too: its icon, time and name don't lift).
local function centred(a)
    local opt = ns.DB:Alert(a.key)
    return a.style.fullScreen or (opt.x == 0 and opt.y == 0)
end
-- What of an alert's icon, time, name and stance hint is to be seen right now: nil when nothing
-- is (art alone, a timer with no time to count yet, an alert drawn at no opacity), else a text
-- that changes when the row has to be counted anew.
local function details(a, info)
    local opt, all = ns.DB:Alert(a.key), ns.DB:Profile()
    if (opt.opacity or 1) <= 0 then return nil end
    local timed = (opt.showTimer or all.timerAll) and info.expires ~= nil
    local hint = info.hintStance ~= nil
    if not (opt.showIcon or all.iconAll or opt.showName or timed or hint) then return nil end
    return (timed and "t" or "") .. (hint and "h" or "") .. (info.veiled and "v" or "") .. "."
end
function arrange()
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
    local rows, slot = { centre = { n = 0, step = DETAIL_STEP }, under = { n = 0, step = DETAIL_STEP } }, {}
    for pass = 1, 2 do
        for _, def in ipairs(Data.ALERTS) do
            local a = alerts[def.key]
            if up(a) and (a.info.veiled ~= nil) == (pass == 2) and a.style and a.style.freeDetails and centred(a) and details(a, a.info) then
                local row = rows[a.style.underGems and "under" or "centre"]
                row[#row + 1] = a
                if pass == 1 then row.n = #row end
                slot[a] = { row, #row }
                -- big alerts stand further apart: their icons are wider than the usual step
                local wide = (a.style.iconSize or 0) * frameScale(a, ns.DB:Alert(a.key))
                row.step = math.max(row.step, wide + DETAIL_GAP)
            end
        end
    end
    for _, a in pairs(alerts) do
        -- one that is fading out keeps its place for that moment: moved to the middle it would
        -- be drawn on the alert that stays
        if a.style and not a.hiddenAt then
            local s = slot[a]
            -- the middle of the alerts that are seen for sure; with none, of the first one
            local shift = s and (s[2] - (math.max(1, s[1].n) + 1) / 2) * s[1].step or 0
            local moved = (a.shift or 0) ~= shift
            a.shift = shift
            -- room under the gems in its column: another alert's gems may have come or gone
            local opt = ns.DB:Alert(a.key)
            if moved or (a.style.freeDetails and a.dropped ~= dropFor(a, opt, frameScale(a, opt))) then apply(a) end
        end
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
    if info.veiled then a.sounded = false end      -- hidden by the fight: what was said before it doesn't count after it
    if not info.veiled and not a.sounded then
        a.sounded = true
        ns.Sounds.Play(ns.DB:Alert(key).sound)
    end
    -- it came, or what it shows beside its art changed (the game shows what it hid, a stance
    -- hint comes or goes, a time starts to count): the row is counted anew
    local came = a.info == nil or a.appeared or details(a, a.info) ~= details(a, info)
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

-- Where the alert is drawn, as an offset from the screen centre, for move mode: its own place,
-- and the room it makes while it shares the spot above the head (arrange).
function Alerts:At(key)
    local opt = ns.DB:Alert(key)
    if not opt then return nil end
    return opt.x or 0, (opt.y or 0) + (alerts[key] and alerts[key].lift or 0)
end

-- How far from there its piece stands, for a design drawn beside or above the character (a
-- pair around it: 0, 0, as for a design drawn around its own middle). Move mode's label for
-- the alert goes on the piece, so the labels of alerts that share a place don't pile up.
function Alerts:Anchor(key)
    local opt = ns.DB:Alert(key)
    if not opt then return 0, 0 end
    self:Frame(key)
    local x, y = Styles.Call(alerts[key].style, "Anchor")
    local scale = math.max(0.1, (opt.size or 1) * (ns.DB:Profile().scale or 1))
    return (x or 0) * scale, (y or 0) * scale
end

-- Where the alert's stack gems are, as an offset from the screen centre, for move mode; nil
-- for an alert without charges to count or a design that draws no gems (the bar: one number).
function Alerts:GemsAt(key)
    local def, opt = Data.BY_KEY[key], ns.DB:Alert(key)
    if not (def and def.maxStacks and opt) then return nil end
    self:Frame(key)
    local gems = alerts[key].style.gems
    if not gems or alerts[key].style.noGems then return nil end
    local scale = math.max(0.1, (opt.size or 1) * (ns.DB:Profile().scale or 1))
    local x, y = self:At(key)
    return x + gems.x * scale + (opt.gemX or 0), y + gems.y * scale + (opt.gemY or 0)
end

-- The spellbook changed (a rank learned, a talent swapped): what is on screen and every settings
-- preview work out their spell again.
function Alerts:OnSpells()
    for _, a in pairs(alerts) do a.shownInfo = nil end
    for _, a in ipairs(previews) do a.info = previewInfo(a.key, a.info.stacks) end
end

-- A cooldown started or ended: low health points at the defensive that is ready, so where no
-- engine names the spell (test mode, a settings preview) it is worked out again.
function Alerts:OnCooldowns()
    for key, a in pairs(alerts) do
        if Data.BY_KEY[key].defensives then a.shownInfo = nil end
    end
    for _, a in ipairs(previews) do
        if Data.BY_KEY[a.key].defensives and a.info.spellID ~= ownSpell(a.key) then a.info = previewInfo(a.key, a.info.stacks) end
    end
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
function Alerts:Retarget(frame, key, example)
    local a = frame.alert
    if a.key == key and a.example == example then return end
    a.example = example      -- General can illustrate an otherwise invisible design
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
    pcall(driver.RegisterEvent, driver, "SPELL_UPDATE_COOLDOWN")
    driver:SetScript("OnEvent", function(_, event)
        if event == "SPELL_UPDATE_COOLDOWN" then Alerts:OnCooldowns() else Alerts:OnSpells() end
    end)
end

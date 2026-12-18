local ADDON, ns = ...

-- Rageborn: move mode. Every enabled alert is shown (the engine's test mode) with a labelled
-- handle to drag; dropping saves the alert's position as an offset from the screen centre.
-- Screen-edge alerts have no position and get no handle. An alert with charges (Gore Drinker)
-- has a second handle for its stack gems, which can sit anywhere on their own.
--
-- The settings window stands where the alerts do, so it steps aside while move mode is on
-- and comes back when it ends. In its place is a small bar: the picked alert and where it
-- is, Reset, Reset all, Undo and Done. A click picks a handle; the arrow keys then nudge it
-- a step at a time. A drag lands on the screen's centre lines when it comes near them.
local L = ns.L

local Mover = {}
ns.Mover = Mover

local HANDLE_W, HANDLE_H = 150, 22     -- HANDLE_W: where the client can't measure the name
local HANDLE_MIN = 70
local GEM_DROP = 28         -- a gems handle sits this far under its gems, so they stay in view
local SNAP = 8              -- a drag this near a centre line lands on it (Shift: wherever it is let go)
local BIG_STEP = 10         -- an arrow key with Shift
local BAR_W, BAR_H = 470, 112
local ARROWS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }

local on, startedTest, reopen = false, false, false
local handles, gemHandles, watcher = {}, {}, nil
local bar, guides, picked, before

local function round(v) return math.floor(v + 0.5) end
local function shift() return IsShiftKeyDown ~= nil and IsShiftKeyDown() and true or false end
-- The game lets no addon redirect keys while this holds (it starts a moment after the fight does).
local function locked() return InCombatLockdown ~= nil and InCombatLockdown() == true end

-- An alert whose spell the character doesn't have is never drawn: no handle for it either.
local function movable(key)
    local opt, def = ns.DB:Alert(key), ns.Data.BY_KEY[key]
    local has = def.kind == "lowHealth" or ns.Data.Known(def, ns.Detect.IsKnown) ~= nil
    return has and opt.enabled and opt.onScreen ~= false and ns.Styles.Resolve(opt.style) ~= "vignette"
end

-- Every handle there is: the alerts' in the order of the list, each followed by its gems'.
local function each(fn)
    for _, def in ipairs(ns.Data.ALERTS) do
        if handles[def.key] then fn(handles[def.key]) end
        if gemHandles[def.key] then fn(gemHandles[def.key]) end
    end
end

-- The lines a drag snaps to, shown while it is on one: the screen's centre lines for an
-- alert, the alert's own middle for its gems.
local function showGuides(h)
    if not guides then return end
    local opt = h and h.dragging and ns.DB:Alert(h.key)
    local v = opt and (h.gems and (opt.gemX or 0) == 0 or not h.gems and opt.x == 0)
    guides.v:SetShown(v and true or false)
    guides.h:SetShown(opt and not h.gems and opt.y == 0 or false)
    if v then
        guides.v:ClearAllPoints()
        guides.v:SetPoint("TOP", UIParent, "TOP", opt.x or 0, 0)
        guides.v:SetPoint("BOTTOM", UIParent, "BOTTOM", opt.x or 0, 0)
    end
end

-- Puts every handle on its alert: on the piece itself where the design stands beside or above
-- the character (h.ax, h.ay: how far that is from the alert's own place). No handle may lie on
-- another, or the one underneath can't be grabbed: a handle that would is put under the one
-- in its way, h.dy lower. The handle being dragged is left to the mouse.
local function place()
    local spots = {}
    local function put(h, x, y)
        local top, again = y, true
        while again do
            again = false
            for _, s in ipairs(spots) do
                if math.abs(s[1] - x) < (s[3] + h.w) / 2 and math.abs(s[2] - y) < HANDLE_H + 2 then
                    y, again = s[2] - (HANDLE_H + 2), true
                end
            end
        end
        spots[#spots + 1] = { x, y, h.w }
        h.dy = top - y
        h:ClearAllPoints()
        h:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
    for _, def in ipairs(ns.Data.ALERTS) do
        local h = handles[def.key]
        if h and not h.dragging then
            h:SetShown(on and movable(def.key))
            if h:IsShown() then
                local x, y = ns.Alerts:At(def.key)
                h.ax, h.ay = ns.Alerts:Anchor(def.key)
                put(h, x + h.ax, y + h.ay)
            end
        end
    end
    for _, def in ipairs(ns.Data.ALERTS) do       -- after the alerts' own: those keep the better places
        local g = gemHandles[def.key]
        if g and not g.dragging then
            local gx, gy = ns.Alerts:GemsAt(def.key)
            g:SetShown(on and gx ~= nil and movable(def.key))
            if g:IsShown() then put(g, gx, gy - GEM_DROP) end
        end
    end
    if picked and not picked:IsShown() then Mover:Pick(nil) end      -- its alert was switched off meanwhile
    if bar then bar.Refresh() end
end

-- Saves where the handle is as the alert's position (or, for a gems handle, as the gems'
-- offset from where the design puts them). Near a centre line it lands on the line.
local function save(h)
    local x, y = h:GetCenter()
    if not x then return end
    local opt, free = ns.DB:Alert(h.key), shift()
    x, y = x - UIParent:GetWidth() / 2, y - UIParent:GetHeight() / 2
    if h.gems then
        local gx, gy = ns.Alerts:GemsAt(h.key)
        if not gx then return end
        local dx, dy = (opt.gemX or 0) + x - gx, (opt.gemY or 0) + y + GEM_DROP + h.dy - gy
        if not free and math.abs(dx) <= SNAP then dx = 0 end        -- back under the alert's middle
        opt.gemX, opt.gemY = round(dx), round(dy)
    else
        x, y = x - h.ax, y + h.dy - h.ay
        if not free then
            if math.abs(x) <= SNAP then x = 0 end
            if math.abs(y) <= SNAP then y = 0 end
        end
        opt.x, opt.y = round(x), round(y)
    end
    ns.Alerts:Apply(h.key)
    place()             -- the others may close up, and the bar says where it is now
    showGuides(h)
end

local function drop(h)
    if not h.dragging then return end
    h:StopMovingOrSizing()
    h:SetScript("OnUpdate", nil)
    save(h)
    h.dragging = false
    showGuides(nil)
    place()
end

local function handle(key, gems)
    local UI = ns.Options.UI
    local h = CreateFrame("Frame", nil, UIParent)
    h.key, h.dy, h.ax, h.ay, h.gems, h.dragging = key, 0, 0, 0, gems == true, false
    h.w = HANDLE_W
    h:SetSize(HANDLE_W, HANDLE_H)
    h:SetFrameStrata("HIGH")
    h:SetClampedToScreen(true)
    h:SetMovable(true)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    UI.Fill(h, UI.C.body):SetAlpha(0.9)
    h.edge = UI.Border(h, UI.C.rule)
    local text = UI.Text(h, 12, UI.C.ink)
    h.text = text
    text:ClearAllPoints()
    text:SetPoint("LEFT", h, "LEFT", 6, 0)
    text:SetPoint("RIGHT", h, "RIGHT", -6, 0)
    text:SetJustifyH("CENTER")
    text:SetWordWrap(false)
    h.name = gems and L.MOVE_STACKS:format(ns.Alerts:Name(key)) or ns.Alerts:Name(key)
    text:SetText(h.name)
    -- As wide as its name needs (the font is the player's choice, so measured every time move
    -- mode begins): narrow labels leave more of the screen and each other alone.
    function h.Fit()
        -- the whole name's width where the client tells it, not what fits the label as it is
        local wide = text.GetUnboundedStringWidth and text:GetUnboundedStringWidth()
        if type(wide) ~= "number" then wide = text:GetStringWidth() end
        h.w = type(wide) == "number" and wide > 0 and math.max(HANDLE_MIN, math.ceil(wide) + 16) or HANDLE_W
        h:SetWidth(h.w)
    end
    function h.Paint(hot) h.edge(picked == h and UI.C.ember or hot and UI.C.ink or UI.C.rule) end
    h:SetScript("OnEnter", function(self) self.Paint(true) end)
    h:SetScript("OnLeave", function(self) self.Paint(false) end)
    h:SetScript("OnMouseDown", function(self) Mover:Pick(self) end)
    h:SetScript("OnDragStart", function(self)
        Mover:Pick(self)
        self.dragging = true
        self:StartMoving()
        self:SetScript("OnUpdate", save)       -- the alert follows the handle
    end)
    h:SetScript("OnDragStop", drop)
    h:Hide()
    return h
end

-- The positions as they are now, for Undo. Kept with the profile they are of: another
-- profile (or the same one reset) starts its own.
local function remember()
    before = { profile = ns.DB:Profile(), at = {} }
    for _, def in ipairs(ns.Data.ALERTS) do
        local opt = ns.DB:Alert(def.key)
        before.at[def.key] = { opt.x, opt.y, opt.gemX, opt.gemY }
    end
end

local function moved()
    if not before then return false end
    for key, was in pairs(before.at) do
        local opt = ns.DB:Alert(key)
        if opt.x ~= was[1] or opt.y ~= was[2] or opt.gemX ~= was[3] or opt.gemY ~= was[4] then return true end
    end
    return false
end

local function applyAll()
    for _, def in ipairs(ns.Data.ALERTS) do ns.Alerts:Apply(def.key) end
    place()
end

local function buildGuides()
    local UI = ns.Options.UI
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetAllPoints(UIParent)
    f:SetFrameStrata("HIGH")
    guides = { frame = f, v = f:CreateTexture(nil, "OVERLAY"), h = f:CreateTexture(nil, "OVERLAY") }
    local c = UI.C.ember
    guides.v:SetColorTexture(c[1], c[2], c[3], 0.7)
    guides.v:SetWidth(1)
    guides.h:SetColorTexture(c[1], c[2], c[3], 0.7)
    guides.h:SetHeight(1)
    guides.h:SetPoint("LEFT", UIParent, "LEFT", 0, 0)
    guides.h:SetPoint("RIGHT", UIParent, "RIGHT", 0, 0)
    guides.v:Hide()
    guides.h:Hide()
end

-- The bar that stands in for the settings window: near the top of the screen, out of the
-- alerts' way, and it can be dragged by its red strip.
local function buildBar()
    local UI = ns.Options.UI
    local C = UI.C
    bar = CreateFrame("Frame", "RagebornMoveBar", UIParent)
    bar:SetSize(BAR_W, BAR_H)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -90)
    bar:SetFrameStrata("DIALOG")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:EnableMouse(true)       -- a click on the bar is not a click on the world behind it
    bar:Hide()
    UI.Fill(bar, C.body)
    UI.Border(bar, C.rule)

    local strip = CreateFrame("Frame", nil, bar)
    UI.At(strip, bar, 1, 1, BAR_W - 2, 25)
    UI.Fill(strip, C.bar)
    strip:EnableMouse(true)
    strip:RegisterForDrag("LeftButton")
    strip:SetScript("OnDragStart", function() bar:StartMoving() end)
    strip:SetScript("OnDragStop", function() bar:StopMovingOrSizing() end)
    local title = UI.Text(strip, 14, C.ink, true)
    title:SetPoint("LEFT", strip, "LEFT", 10, 0)
    title:SetText(L.MOVE_TITLE)
    local where = UI.Text(strip, 12, C.ink)
    where:SetPoint("RIGHT", strip, "RIGHT", -10, 0)
    where:SetJustifyH("RIGHT")

    local help = UI.Text(bar, 12, C.secondary)
    help:SetPoint("TOPLEFT", bar, "TOPLEFT", 12, -34)
    help:SetWidth(BAR_W - 24)
    help:SetWordWrap(true)
    help:SetText(L.MOVE_HELP)

    local one = UI.Button(bar, 12, 76, 96, L.MOVE_RESET, function() Mover:ResetPicked() end)
    UI.Button(bar, 114, 76, 96, L.MOVE_RESET_ALL, function() Mover:ResetAll() end)
    local undo = UI.Button(bar, 216, 76, 76, L.MOVE_UNDO, function() Mover:Undo() end)
    UI.Button(bar, BAR_W - 12 - 96, 76, 96, L.MOVE_DONE, function() Mover:Finish() end)

    function bar.Refresh()
        local opt = picked and ns.DB:Alert(picked.key)
        if not opt then
            where:SetText(L.MOVE_PICK)
        elseif picked.gems then
            where:SetText(L.MOVE_AT:format(picked.name, opt.gemX or 0, opt.gemY or 0))
        else
            where:SetText(L.MOVE_AT:format(picked.name, opt.x, opt.y))
        end
        one.Able(opt ~= nil)
        undo.Able(moved())
    end

    -- Escape ends move mode: the game hides the frames on this list, and the bar going is the end.
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "RagebornMoveBar" end
    bar:SetScript("OnHide", function() if on then Mover:Finish("escape") end end)

    -- The arrow keys nudge the picked alert. Every other key goes on to the game, and so do
    -- the arrows while nothing is picked. A client that can't pass keys on gets none taken.
    -- The game doesn't let an addon redirect keys in a fight: there the bar leaves them alone
    -- (it is hidden by then anyway, and a hidden frame hears no key).
    if bar.SetPropagateKeyboardInput and pcall(bar.SetPropagateKeyboardInput, bar, true) then
        bar.keys = true
        bar:EnableKeyboard(true)
        bar:SetScript("OnKeyDown", function(self, key)
            if locked() then return end
            local d = on and picked and ARROWS[key]
            pcall(self.SetPropagateKeyboardInput, self, not d)
            if d then
                local step = shift() and BIG_STEP or 1
                Mover:Nudge(d[1] * step, d[2] * step)
            end
        end)
        -- an arrow let go: no key is held back until the next arrow goes down
        bar:SetScript("OnKeyUp", function(self)
            if not locked() then pcall(self.SetPropagateKeyboardInput, self, true) end
        end)
    else
        bar.keys = false
    end
end

local function build()
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
        watcher:SetScript("OnEvent", function() Mover:Finish("combat") end)
        ns.DB:OnChange(function()
            if on and before.profile ~= ns.DB:Profile() then remember() end
            place()
        end)
        buildGuides()
        buildBar()
    end
    for _, def in ipairs(ns.Data.ALERTS) do
        handles[def.key] = handles[def.key] or handle(def.key)
        if def.maxStacks then gemHandles[def.key] = gemHandles[def.key] or handle(def.key, true) end
    end
    each(function(h) h.Fit() end)
end

function Mover:IsOn() return on end

-- Picks the handle the bar and the arrow keys are about; nil picks none.
function Mover:Pick(h)
    if h == picked then return end
    local was = picked
    picked = h
    if was then was.Paint(false) end
    if h then h.Paint(false) end
    if bar then bar.Refresh() end
end

-- The picked handle's alert key and whether it is the gems' handle, or nil.
function Mover:Picked()
    if picked then return picked.key, picked.gems end
    return nil
end

-- Moves the picked alert (or gems) by so many screen units; it stays on the screen.
function Mover:Nudge(dx, dy)
    if not (on and picked) then return end
    local opt = ns.DB:Alert(picked.key)
    if picked.gems then
        opt.gemX, opt.gemY = (opt.gemX or 0) + dx, (opt.gemY or 0) + dy
    else
        local w, h = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
        opt.x = round(math.max(-w, math.min(w, opt.x + dx)))
        opt.y = round(math.max(-h, math.min(h, opt.y + dy)))
    end
    ns.Alerts:Apply(picked.key)
    place()
end

-- key: the alert whose handle starts out picked (the alert page's Move button).
function Mover:Toggle(want, key)
    want = want and true or false
    if want == on then return end
    if not want then self:Finish() return end
    if locked() then return end         -- never begun in a fight (the buttons and /rb move say so)
    on = true
    build()
    local O = ns.Options
    reopen = O:IsOpen()
    if reopen then O:Close() end
    remember()
    startedTest = not ns.Engine:IsTesting()
    if startedTest then ns.Engine:Test(true) end
    ns.Engine:Refresh()         -- every alert up now, so each handle finds its alert where it is drawn
    place()
    local h = key and handles[key]
    self:Pick(h and h:IsShown() and h or nil)
    if bar.keys then pcall(bar.SetPropagateKeyboardInput, bar, true) end
    bar:Show()
    ns.Say(L.MOVE_ON)
end

-- Ends move mode. why: "combat" (a fight began), "escape" (the game closed the bar),
-- "window" (the settings window is opening itself); nil for Done and /rb move.
function Mover:Finish(why)
    if not on then return end
    on = false
    each(function(h)
        if h.dragging then drop(h) end       -- let go where it is
    end)
    if startedTest then
        ns.Engine:Test(false)
        ns.Engine:Refresh()
    end
    self:Pick(nil)
    place()
    showGuides(nil)
    if bar.keys and not locked() then pcall(bar.SetPropagateKeyboardInput, bar, true) end
    bar:Hide()
    ns.Say(why == "combat" and L.MOVE_OFF_COMBAT or L.MOVE_OFF)
    local back = reopen and why ~= "combat" and why ~= "window"
    reopen = false
    if not back then return end
    local function open() if not on then ns.Options:Open() end end
    -- after Escape the game is still closing windows: the settings window opens a moment later
    if why == "escape" and C_Timer and C_Timer.After then C_Timer.After(0, open) else open() end
end

-- Puts back where everything was when move mode began.
function Mover:Undo()
    if not (on and before and before.profile == ns.DB:Profile()) then return end
    for key, was in pairs(before.at) do
        local opt = ns.DB:Alert(key)
        opt.x, opt.y, opt.gemX, opt.gemY = was[1], was[2], was[3], was[4]
    end
    applyAll()
end

-- The picked alert back to where a new profile has it; picked gems back under their alert.
function Mover:ResetPicked()
    if not picked then return end
    local opt, def = ns.DB:Alert(picked.key), ns.DB.Defaults().alerts[picked.key]
    if picked.gems then opt.gemX, opt.gemY = def.gemX, def.gemY else opt.x, opt.y = def.x, def.y end
    ns.Alerts:Apply(picked.key)
    place()
end

function Mover:ResetAll()
    local defaults = ns.DB.Defaults().alerts
    for _, def in ipairs(ns.Data.ALERTS) do
        local opt, d = ns.DB:Alert(def.key), defaults[def.key]
        opt.x, opt.y, opt.gemX, opt.gemY = d.x, d.y, d.gemX, d.gemY
    end
    applyAll()
end

-- The alert and its gems back to where a new profile has them (the alert page's button).
function Mover:ResetPosition(key)
    local opt, def = ns.DB:Alert(key), ns.DB.Defaults().alerts[key]
    if not opt then return end
    opt.x, opt.y, opt.gemX, opt.gemY = def.x, def.y, def.gemX, def.gemY
    ns.Alerts:Apply(key)
    place()
end

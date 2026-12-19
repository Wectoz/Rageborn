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
--
-- The picked alert's look is changed here too, on the alert itself as it stands on the screen:
-- a panel beside the bar holds its size, opacity, spread, colour, icon, name and timer, and
-- every change shows at once. The mouse wheel over the picked label sizes its alert. A right
-- click on a label, or the panel's button, ends move mode on that alert's page of the settings.
local L = ns.L

local Mover = {}
ns.Mover = Mover

local HANDLE_W, HANDLE_H = 150, 22     -- HANDLE_W: where the client can't measure the name
local HANDLE_MIN = 70
local GEM_DROP = 28         -- a gems handle sits this far under its gems, so they stay in view
local SNAP = 6              -- a drag this near a line lands on it (Shift: wherever it is let go)
local DIM = 0.3             -- the other labels while one is dragged: the alerts behind them show
local BIG_STEP = 10         -- an arrow key with Shift
local BAR_W, BAR_H = 470, 100         -- BAR_H: where the client can't measure the help text
local PANEL_W, PANEL_H = 236, 250
local SIZE_STEP, SIZE_MIN, SIZE_MAX = 5, 50, 200        -- per cent: a notch of the wheel; the size slider's own ends
-- Undo also keeps the places of the alert and its gems. Revert look leaves those alone.
local KEPT = { "size", "opacity", "spread", "showIcon", "showName", "showTimer",
               "tintSigil", "tintPainted", "recolor" }
-- The tick box beside the colour, by the kind of design: Tint, or Grey for a game piece.
local TINT = { sigil = "tintSigil", painted = "tintPainted", game = "recolor" }
local ARROWS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }

local on, startedTest, reopen = false, false, false
local handles, gemHandles, watcher = {}, {}, nil
local bar, panel, guides, picked, before
local panelMoved = false
local picker
local settling              -- the last notch of the wheel still waiting to move the label
local drag                  -- the drag under way: its handle, where both began, the lines it lands on

local function round(v) return math.floor(v + 0.5) end
local function shift() return IsShiftKeyDown ~= nil and IsShiftKeyDown() and true or false end
-- The game lets no addon redirect keys while this holds (it starts a moment after the fight does).
local function locked() return InCombatLockdown ~= nil and InCombatLockdown() == true end

-- An alert test mode doesn't draw gets no handle either: with "Only spells I know", one whose
-- spell the character doesn't have.
local function movable(key)
    local opt, def = ns.DB:Alert(key), ns.Data.BY_KEY[key]
    local has = ns.Data.Listed(def, ns.Detect.IsKnown, ns.DB:Profile().knownOnly)
    return has and opt.enabled and opt.onScreen ~= false and ns.Styles.Resolve(opt.style) ~= "vignette"
        and ns.DB:Profile().enabled ~= false       -- the addon switched off draws nothing, in test mode too
end

-- Every handle there is: the alerts' in the order of the list, each followed by its gems'.
local function each(fn)
    for _, def in ipairs(ns.Data.ALERTS) do
        if handles[def.key] then fn(handles[def.key]) end
        if gemHandles[def.key] then fn(gemHandles[def.key]) end
    end
end

-- The lines a drag has landed on, as offsets from the screen centre; nil hides one.
local function guide(x, y)
    if not guides then return end
    guides.v:SetShown(x ~= nil)
    guides.h:SetShown(y ~= nil)
    if x then
        guides.v:ClearAllPoints()
        guides.v:SetPoint("TOP", UIParent, "TOP", x, 0)
        guides.v:SetPoint("BOTTOM", UIParent, "BOTTOM", x, 0)
    end
    if y then
        guides.h:ClearAllPoints()
        guides.h:SetPoint("LEFT", UIParent, "LEFT", 0, y)
        guides.h:SetPoint("RIGHT", UIParent, "RIGHT", 0, y)
    end
end

-- Puts every handle on its alert: on the piece itself where the design stands beside or above
-- the character (h.ax, h.ay: how far that is from the alert's own place). No handle may lie on
-- another or under the bar or the panel, where it couldn't be grabbed: a handle that would
-- is put under what is in its way, h.dy lower. The handle being dragged is left to the mouse.
local function place()
    settling = nil
    local spots = {}            -- what is taken: middle x, y from the screen centre, width, height
    local function taken(f, w, h)
        local x, y = f:GetCenter()
        if x then spots[#spots + 1] = { x - UIParent:GetWidth() / 2, y - UIParent:GetHeight() / 2, w, h } end
    end
    if bar then taken(bar, BAR_W, bar.h) end
    if panel and panel:IsShown() then taken(panel, PANEL_W, PANEL_H) end
    -- y moved past whatever is in the way at x: downwards (dir -1) or upwards (1).
    local function clear(w, x, y, dir)
        local again = true
        while again do
            again = false
            for _, s in ipairs(spots) do
                local reach = (s[4] + HANDLE_H) / 2 + 2
                if math.abs(s[1] - x) < (s[3] + w) / 2 and math.abs(s[2] - y) < reach then
                    y, again = dir < 0 and math.floor(s[2] - reach) or math.ceil(s[2] + reach), true
                end
            end
        end
        return y
    end
    -- The client holds a handle in on the screen, so a place off it is no place: what is in
    -- the way at the screen's foot is passed upwards instead.
    local halfW, halfH = (UIParent:GetWidth() or math.huge) / 2, (UIParent:GetHeight() or math.huge) / 2
    local function put(h, x, y)
        local edgeX, edgeY = math.max(0, halfW - h.w / 2), halfH - HANDLE_H / 2
        x = round(math.max(-edgeX, math.min(edgeX, x)))        -- on whole steps, so its text is drawn sharp
        y = round(math.max(-edgeY, math.min(edgeY, y)))
        local at = clear(h.w, x, y, -1)
        if at < -edgeY then
            local up = clear(h.w, x, y, 1)
            at = up <= edgeY and up or math.max(-edgeY, at)
        end
        spots[#spots + 1] = { x, at, h.w, HANDLE_H }
        h.dy = y - at
        h:ClearAllPoints()
        h:SetPoint("CENTER", UIParent, "CENTER", x, at)
    end
    for _, def in ipairs(ns.Data.ALERTS) do
        local h = handles[def.key]
        if h and not h.dragging then
            h:SetShown(on and movable(def.key))
            if h:IsShown() then
                local x, y = ns.Alerts:At(def.key)
                local ax, ay = ns.Alerts:Anchor(def.key)
                h.ax, h.ay = round(ax), round(ay)      -- whole steps: a handle let go where it was grabbed moves nothing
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
    if panel then panel.Refresh() end
end

-- A change to an alert's look, shown at once: the alert is drawn again, and its label follows
-- the piece (a bigger or wider alert stands further out).
local function look(key)
    ns.Alerts:Apply(key)
    place()
end

-- The line nearest to v among these, if one is within reach.
local function nearest(v, lines)
    local best
    for _, l in ipairs(lines) do
        if math.abs(v - l) <= SNAP and (best == nil or math.abs(v - l) < math.abs(v - best)) then best = l end
    end
    return best
end

-- The lines the dragged alert lands on: the screen's two, and where every other alert is drawn.
local function otherLines()
    local d = drag
    d.linesX, d.linesY = { 0 }, { 0 }
    each(function(o)
        if o ~= d.h and not o.gems and o:IsShown() then
            d.linesX[#d.linesX + 1], d.linesY[#d.linesY + 1] = ns.Alerts:At(o.key)
        end
    end)
end

-- A drag begins. What counts from here on is how far the handle has gone, not where it is:
-- a handle sits beside its alert as often as on it (on its piece, under another handle, held
-- in by the screen's edge), and none of that may end up in the saved position.
--   an alert lands on the screen's centre lines and on the other alerts' own lines
--   gems land under their alert's middle (their offset back at 0)
local function grab(h)
    if drag or not on then return end
    local x, y = h:GetCenter()
    if not x then return end
    settling = nil
    local opt = ns.DB:Alert(h.key)
    drag = { h = h, x0 = x, y0 = y, linesX = { 0 }, linesY = { 0 } }
    if h.gems then
        local gx = ns.Alerts:GemsAt(h.key)
        drag.wasX, drag.wasY = opt.gemX or 0, opt.gemY or 0
        drag.fromX, drag.fromY = drag.wasX, drag.wasY
        drag.linesY, drag.base = {}, gx - drag.wasX
    else
        drag.wasX, drag.wasY = opt.x, opt.y
        drag.fromX, drag.fromY = ns.Alerts:At(h.key)       -- where it is drawn: it stays under the mouse
        otherLines()
    end
    h.dragging = true
    each(function(o) o:SetAlpha(o == h and 1 or DIM) end)
    h:StartMoving()
end

-- The alert (or the gems) follows the handle; the others close up, and the bar says where it is.
local function follow()
    local d = drag
    local x, y = d.h:GetCenter()
    if not x then return end
    local mx, my = x - d.x0, y - d.y0
    local nx, ny, lx, ly = d.wasX, d.wasY, nil, nil         -- back where it began: exactly as it was saved
    if round(mx) ~= 0 or round(my) ~= 0 then         -- a whole step at least: a tremble of the hand is no move
        nx, ny = d.fromX + mx, d.fromY + my
        if not shift() then
            lx, ly = nearest(nx, d.linesX), nearest(ny, d.linesY)
            nx, ny = lx or nx, ly or ny
        end
        nx, ny = round(nx), round(ny)
    end
    guide(lx and (d.base or 0) + lx, ly)
    local opt = ns.DB:Alert(d.h.key)
    if d.h.gems then
        if opt.gemX == nx and opt.gemY == ny then return end
        opt.gemX, opt.gemY = nx, ny
    else
        if opt.x == nx and opt.y == ny then return end
        opt.x, opt.y = nx, ny
    end
    ns.Alerts:Apply(d.h.key)
    if not d.h.gems then otherLines() end       -- the others may have closed up
    place()
end

-- The drag ends: with keep, where the handle is now is saved first.
local function drop(keep)
    local d = drag
    if not d then return end
    if keep then follow() end
    drag = nil
    d.h:StopMovingOrSizing()
    d.h:SetScript("OnUpdate", nil)
    d.h.dragging = false
    each(function(o) o:SetAlpha(1) end)
    guide(nil, nil)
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
    function h.Paint(hot)
        h.edge(picked == h and UI.C.ember or hot and UI.C.ink or UI.C.rule)
        h:SetFrameLevel(picked == h and 30 or 20)       -- the picked one is drawn over its neighbours
        -- the wheel sizes the picked alert only: over any other label it still zooms the camera
        h:EnableMouseWheel(picked == h and not h.gems)
    end
    h:SetScript("OnEnter", function(self) self.Paint(true) end)
    h:SetScript("OnLeave", function(self) self.Paint(false) end)
    h:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then Mover:Pick(self) end
    end)
    h:SetScript("OnMouseUp", function(self, button, upInside)
        if button == "RightButton" and upInside then Mover:Settings(self.key) end
    end)
    h:SetScript("OnMouseWheel", function(self, notches) if picked == self then Mover:Resize(notches) end end)
    h.Paint(false)
    h:SetScript("OnDragStart", function(self)
        Mover:Pick(self)
        grab(self)
        if drag and drag.h == self then self:SetScript("OnUpdate", follow) end
    end)
    h:SetScript("OnDragStop", function(self) if drag and drag.h == self then drop(true) end end)
    h:Hide()
    return h
end

-- Every alert's place and look as they are now, for Undo. Kept with the profile they are of:
-- another profile (or the same one reset) starts its own.
local function remember()
    before = { profile = ns.DB:Profile(), at = {} }
    for _, def in ipairs(ns.Data.ALERTS) do
        local opt = ns.DB:Alert(def.key)
        local was = { x = opt.x, y = opt.y, gemX = opt.gemX, gemY = opt.gemY, colors = {} }
        for _, name in ipairs(KEPT) do was[name] = opt[name] end
        for family, c in pairs(type(opt.colors) == "table" and opt.colors or {}) do
            if type(c) == "table" then was.colors[family] = { c.r, c.g, c.b } end
        end
        before.at[def.key] = was
    end
end

local function lookChanged(opt, was)
    for _, name in ipairs(KEPT) do
        if opt[name] ~= was[name] then return true end
    end
    for family, c in pairs(was.colors) do
        local now = type(opt.colors) == "table" and opt.colors[family]
        if type(now) ~= "table" or now.r ~= c[1] or now.g ~= c[2] or now.b ~= c[3] then return true end
    end
    return false
end

local function restoreLook(opt, was)
    for _, name in ipairs(KEPT) do opt[name] = was[name] end
    if type(opt.colors) ~= "table" then opt.colors = {} end
    for family, c in pairs(was.colors) do
        local now = opt.colors[family]
        if type(now) ~= "table" then now = {}; opt.colors[family] = now end
        now.r, now.g, now.b = c[1], c[2], c[3]
    end
end

-- Whether anything Undo would put back has changed since move mode began.
local function moved()
    if not before then return false end
    for key, was in pairs(before.at) do
        local opt = ns.DB:Alert(key)
        if opt.x ~= was.x or opt.y ~= was.y or opt.gemX ~= was.gemX or opt.gemY ~= was.gemY
            or lookChanged(opt, was) then return true end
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
    f:SetFrameLevel(10)         -- under the handles
    guides = { frame = f, v = f:CreateTexture(nil, "OVERLAY"), h = f:CreateTexture(nil, "OVERLAY") }
    local c = UI.C.ember
    guides.v:SetColorTexture(c[1], c[2], c[3], 0.7)
    guides.v:SetWidth(1)
    guides.h:SetColorTexture(c[1], c[2], c[3], 0.7)
    guides.h:SetHeight(1)
    guides.v:Hide()
    guides.h:Hide()
end

-- The bar that stands in for the settings window: at the top of the screen, out of the
-- alerts' way, and it can be dragged by its red strip.
local function buildBar()
    local UI = ns.Options.UI
    local C = UI.C
    bar = CreateFrame("Frame", "RagebornMoveBar", UIParent)
    bar:SetSize(BAR_W, BAR_H)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -12)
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
    strip:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        if panel:IsShown() then panel.BesideBar() end
        place()
    end)
    local title = UI.Text(strip, 14, C.ink, true)
    title:SetPoint("LEFT", strip, "LEFT", 10, 0)
    title:SetText(L.MOVE_TITLE)
    local where = UI.Text(strip, 12, C.ink)
    where:SetPoint("RIGHT", strip, "RIGHT", -10, 0)
    where:SetJustifyH("RIGHT")

    local one = UI.Button(bar, 12, 34, 84, L.MOVE_RESET, function() Mover:ResetPicked() end)
    UI.Button(bar, 102, 34, 84, L.MOVE_RESET_ALL, function() Mover:ResetAll() end)
    local undo = UI.Button(bar, 192, 34, 76, L.MOVE_UNDO, function() Mover:Undo() end)
    bar.done = UI.Button(bar, BAR_W - 12 - 96, 34, 96, L.MOVE_DONE, function() Mover:Finish() end)

    local help = UI.Text(bar, 11, C.secondary)      -- under the buttons: two lines in the window's usual text
    help:SetPoint("TOPLEFT", bar, "TOPLEFT", 12, -67)
    help:SetWidth(BAR_W - 24)
    help:SetWordWrap(true)
    help:SetText(L.MOVE_HELP)
    -- As tall as the help needs in the player's font (measured every time move mode begins).
    bar.h = BAR_H
    function bar.Fit()
        local tall = help:GetStringHeight()
        bar.h = type(tall) == "number" and tall > 0 and math.ceil(67 + tall + 8) or BAR_H
        bar:SetHeight(bar.h)
    end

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
    -- The bar only out of sight because the whole interface is (Alt-Z) is still up: a handle
    -- in the hand is let go, and move mode is there when the interface comes back.
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "RagebornMoveBar" end
    -- With the colour wheel up, Escape cancels the wheel and move mode stays.
    bar:SetScript("OnHide", function(self)
        if not on then return end
        local wheel = ns.Options.UI.Wheel
        if self:IsShown() then drop(true)
        elseif wheel:IsShown() then wheel:Cancel(); self:Show()
        else Mover:Finish("escape") end
    end)

    -- The arrow keys nudge the picked alert. Every other key goes on to the game, and so do
    -- the arrows while nothing is picked or a text box has the keys. The listener is a frame
    -- of its own that takes itself away the moment the client won't do as asked (it lets no
    -- addon redirect keys in a fight, and may refuse at other times): a listener left holding
    -- keys back would cost the player their movement and chat. A client that can't pass keys
    -- on, or can't say whether it does, never gets one.
    local keys = CreateFrame("Frame", nil, bar)
    keys:SetAllPoints(bar)
    keys:Hide()
    local function route(pass)
        if not locked() and pcall(keys.SetPropagateKeyboardInput, keys, pass) then
            local ok, passes = pcall(keys.GetPropagateKeyboardInput, keys)
            if ok and passes == pass then return true end
        end
        keys:Hide()
        return false
    end
    if GetCurrentKeyBoardFocus and keys.SetPropagateKeyboardInput and keys.GetPropagateKeyboardInput and route(true) then
        keys:EnableKeyboard(true)
        keys:SetScript("OnKeyDown", function(_, key)
            local d = on and picked and not drag and not GetCurrentKeyBoardFocus() and ARROWS[key]
            if route(not d) and d then
                local step = shift() and BIG_STEP or 1
                Mover:Nudge(d[1] * step, d[2] * step)
            end
        end)
        keys:SetScript("OnKeyUp", function() route(true) end)       -- an arrow let go: no key is held back
        function bar.Arm() if route(true) then keys:Show() end end
    end
end

-- Whether the one colour wheel (the settings window's swatches share it) is up for this
-- opening of ours.
local function wheelIs(token)
    local wheel = ns.Options.UI.Wheel
    return token ~= nil and wheel:IsShown() and wheel:GetExtraInfo() == token
end

-- There is one wheel. Forget our callbacks before hiding it, and only hide our own.
local function dismissPicker()
    local token = picker
    picker = nil
    if wheelIs(token) then ns.Options.UI.Wheel:Hide() end
end

-- The picked alert's look, beside the bar: what the settings window's page for the alert has
-- under Appearance, with the alert itself in view. It is up while an alert is picked.
local function buildPanel()
    local UI = ns.Options.UI
    local C = UI.C
    panel = CreateFrame("Frame", "RagebornMovePanel", UIParent)
    panel:SetSize(PANEL_W, PANEL_H)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)     -- a click between its controls is not a click on the world behind it
    panel:Hide()
    UI.Fill(panel, C.body)
    UI.Border(panel, C.rule)

    -- Clamping a panel that doesn't fit beside the bar would cover its buttons.
    function panel.BesideBar()
        if panelMoved then return end
        panel:ClearAllPoints()
        local left, right, wide = bar:GetLeft(), bar:GetRight(), UIParent:GetWidth()
        if type(left) ~= "number" or type(right) ~= "number" or type(wide) ~= "number" or wide - right >= PANEL_W + 8 then
            panel:SetPoint("TOPLEFT", bar, "TOPRIGHT", 8, 0)
        elseif left >= PANEL_W + 8 then
            panel:SetPoint("TOPRIGHT", bar, "TOPLEFT", -8, 0)
        else
            panel:SetPoint("TOP", bar, "BOTTOM", 0, -8)
        end
    end

    local strip = CreateFrame("Frame", nil, panel)
    UI.At(strip, panel, 1, 1, PANEL_W - 2, 25)
    UI.Fill(strip, C.bar)
    strip:EnableMouse(true)
    strip:RegisterForDrag("LeftButton")
    strip:SetScript("OnDragStart", function() panelMoved = true; panel:StartMoving() end)
    strip:SetScript("OnDragStop", function() panel:StopMovingOrSizing(); place() end)   -- a handle it now covers steps out
    local title = UI.Text(strip, 14, C.ink, true)
    title:SetPoint("LEFT", strip, "LEFT", 10, 0)
    title:SetPoint("RIGHT", strip, "RIGHT", -30, 0)
    title:SetWordWrap(false)
    -- the cross puts the panel away: no alert is picked then
    local close = CreateFrame("Button", nil, strip)
    close:SetSize(25, 25)
    close:SetPoint("RIGHT", strip, "RIGHT", 0, 0)
    local cross = UI.Mark(close, "cross", 12, C.ink)
    cross:SetPoint("CENTER", close, "CENTER", 0, 0)
    close:SetScript("OnEnter", function() cross:SetVertexColor(C.ember[1], C.ember[2], C.ember[3], 1) end)
    close:SetScript("OnLeave", function() cross:SetVertexColor(C.ink[1], C.ink[2], C.ink[3], 1) end)
    close:SetScript("OnClick", function() Mover:Pick(nil) end)

    -- (asked only while an alert is picked: the panel is away otherwise)
    local function opt() return ns.DB:Alert(picked.key) end
    local function style() return ns.Styles.Get(ns.Styles.Resolve(opt().style)) end
    local function everywhere(name) return ns.DB:Profile()[name] == true end      -- "on every alert", from General
    local function flag(name, get)
        return get or function() return picked ~= nil and opt()[name] == true end,
               function(v) if picked then opt()[name] = v; look(picked.key) end end
    end
    local controls = {}
    local function add(control) controls[#controls + 1] = control; return control end

    local function percent(y, caption, name, min, max, step)
        local control, held, heldPick
        control = add(UI.Slider(panel, 12, y, PANEL_W - 24, caption, min, max, step, "%d%%",
            function() return picked and (opt()[name] or 1) * 100 or 100 end,
            function(v)
                if not picked then return end
                -- A profile switch starts a new Undo even if we switch straight back.
                if held and (held ~= before or heldPick ~= picked) then control.Refresh(); return end
                opt()[name] = v / 100
                look(picked.key)
            end))
        control.slider:SetScript("OnMouseDown", function(_, button)
            if button == "LeftButton" then held, heldPick = before, picked end
        end)
        control.slider:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" then held, heldPick = nil, nil end
        end)
        return control
    end
    percent(36, L.OPT_SIZE, "size", 50, 200, 5)
    percent(74, L.OPT_OPACITY, "opacity", 0, 100, 1)
    local spread = percent(112, L.OPT_SPREAD, "spread", 50, 200, 5)

    -- The colour of the kind of design the alert is drawn in, as on its page. A painted piece
    -- or a sigil keeps its own colours until one is picked on the wheel: picking ticks Tint,
    -- cancelling the wheel puts Tint back as it was.
    local function colour() return opt().colors[style().family] or opt().colors.shape end
    local swatch = add(UI.Swatch(panel, 12, 152, L.OPT_COLOUR,
        function() return picked and colour() or { r = 1, g = 1, b = 1 } end,
        function(r, g, b, cancelled, c, token)
            if not picker or picker ~= token or token.profile ~= ns.DB:Profile() or not movable(token.key) then return end
            if not wheelIs(token) then return end
            if cancelled then
                picker = nil
                -- The wheel is cancelled on the press (a click anywhere else cancels it), before Done gets its click.
                if IsMouseButtonDown("LeftButton") and bar.done:IsMouseOver() == true then return end
            end
            if token.field then ns.DB:Alert(token.key)[token.field] = not cancelled or token.tint end
            c.r, c.g, c.b = r, g, b
            look(token.key)
        end))
    function swatch.onOpen()
        local family = style().family
        local field = (family == "painted" or family == "sigil") and TINT[family]
        picker = { profile = ns.DB:Profile(), key = picked.key, field = field, tint = field and opt()[field] }
        return picker
    end
    local tint = add(UI.Check(panel, 108, 152, PANEL_W - 120, L.OPT_TINT,
        function() local name = picked and TINT[style().family]; return name ~= nil and opt()[name] == true end,
        function(v) local name = picked and TINT[style().family]; if name then opt()[name] = v; look(picked.key) end end))

    -- icon and timer: the alert's own choice, unless General shows them on every alert; no
    -- timer where there is no time to count (Execute, low health)
    local function timed() return ns.Data.Timed(ns.Data.BY_KEY[picked.key]) end
    local icon = add(UI.Check(panel, 12, 182, 70, L.OPT_ICON,
        flag("showIcon", function() return picked ~= nil and (everywhere("iconAll") or opt().showIcon == true) end)))
    add(UI.Check(panel, 86, 182, 70, L.OPT_NAME, flag("showName")))
    local timer = add(UI.Check(panel, 160, 182, 64, L.OPT_TIMER,
        flag("showTimer", function() return picked ~= nil and timed() and (everywhere("timerAll") or opt().showTimer == true) end)))

    local revert = UI.Button(panel, 12, 214, 103, L.MOVE_REVERT_LOOK, function()
        if drag or not (on and picked and before.profile == ns.DB:Profile()) then return end
        dismissPicker()
        restoreLook(opt(), before.at[picked.key])
        look(picked.key)
    end)
    UI.Button(panel, 121, 214, 103, L.MOVE_ALL_SETTINGS, function() Mover:Settings() end)

    function panel.Refresh()
        if not picked then return end
        local st = style()
        title:SetText(ns.Alerts:Name(picked.key))
        tint.text:SetText(st.family == "game" and L.OPT_GREY or L.OPT_TINT)
        for _, control in ipairs(controls) do control.Refresh() end
        spread.Able(ns.Styles.Sided(st, picked.key) or st.canPlace == true)     -- a design with sides, or one that can be placed
        tint.Able(TINT[st.family] ~= nil)       -- a plain shape always takes the colour
        icon.Able(not everywhere("iconAll"))
        timer.Able(not everywhere("timerAll") and timed())
        revert.Able(lookChanged(opt(), before.at[picked.key]))
    end
end

local function build()
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
        watcher:SetScript("OnEvent", function() Mover:Finish("combat") end)
        ns.DB:OnChange(function()
            if on and before.profile ~= ns.DB:Profile() then
                dismissPicker()
                drop(false)         -- a drag under way was the old profile's: nothing of it goes into this one
                remember()
            end
            place()
        end)
        buildGuides()
        buildBar()
        buildPanel()
    end
    for _, def in ipairs(ns.Data.ALERTS) do
        handles[def.key] = handles[def.key] or handle(def.key)
        if def.maxStacks then gemHandles[def.key] = gemHandles[def.key] or handle(def.key, true) end
    end
    each(function(h) h.Fit() end)
    bar.Fit()
end

function Mover:IsOn() return on end

-- Which alerts can be moved changed (the settings' "Only spells I know"): the handles follow.
function Mover:Refresh() if on then place() end end

-- Picks the handle the bar, the panel and the arrow keys are about; nil picks none. The
-- panel comes with the pick and goes with it: a handle where it now stands steps out.
function Mover:Pick(h)
    if drag or h == picked then return end      -- the one in the hand stays the picked one
    dismissPicker()
    local was = picked
    picked = h
    if was then was.Paint(false) end
    if h then h.Paint(false) end
    if panel then
        if on and h and not panel:IsShown() then panel.BesideBar() end
        panel:SetShown(on and h ~= nil)
    end
    if bar then place() end
end

-- The picked handle's alert key and whether it is the gems' handle, or nil.
function Mover:Picked()
    if picked then return picked.key, picked.gems end
    return nil
end

-- Moves the picked alert (or gems) by so many screen units, from where it is drawn: an alert
-- that makes room above the head stays at its height when it is nudged sideways. The piece
-- the label is on (or the gems) stays on the screen.
function Mover:Nudge(dx, dy)
    if drag or not (on and picked) then return end
    if dx == 0 and dy == 0 then place() return end
    local opt = ns.DB:Alert(picked.key)
    local w, h = UIParent:GetWidth() / 2 - HANDLE_H / 2, UIParent:GetHeight() / 2 - HANDLE_H / 2
    -- v moved by delta, with what is seen (v + offset) kept on the screen; no delta, no change
    local function step(v, delta, offset, limit)
        if delta == 0 then return v end
        return round(math.max(-limit, math.min(limit, v + offset + delta)) - offset)
    end
    if picked.gems then
        local gx, gy = ns.Alerts:GemsAt(picked.key)
        if not gx then return end
        local x, y = opt.gemX or 0, opt.gemY or 0
        opt.gemX, opt.gemY = step(x, dx, gx - x, w), step(y, dy, gy - y, h)
    else
        local x, y = ns.Alerts:At(picked.key)
        local nx, ny = step(x, dx, picked.ax, w), step(y, dy, picked.ay, h)
        if nx == opt.x and ny == y then ny = opt.y end      -- held at the edge: nothing moved, its lift stays a lift
        opt.x, opt.y = nx, ny
    end
    ns.Alerts:Apply(picked.key)
    place()
end

-- The mouse wheel over the picked label: its alert a step bigger or smaller for every notch,
-- within what the size slider allows.
function Mover:Resize(notches)
    if drag or not (on and picked) or picked.gems or type(notches) ~= "number" then return end
    local opt = ns.DB:Alert(picked.key)
    -- in whole per cent on the slider's steps, so the wheel and the slider save the same numbers
    local size = (round((opt.size or 1) * 100 / SIZE_STEP) + notches) * SIZE_STEP
    size = math.max(SIZE_MIN, math.min(SIZE_MAX, size)) / 100
    if size ~= opt.size then
        opt.size = size
        ns.Alerts:Apply(picked.key)
    elseif not settling then return end
    -- Keep the label under the mouse until the wheel stops, even at the slider's ends.
    if not (C_Timer and C_Timer.After) then place(); return end
    bar.Refresh()
    panel.Refresh()
    local function settle() if settling == settle then place() end end
    settling = settle
    C_Timer.After(0.25, settle)
end

-- Ends move mode on the alert's page of the settings window: the picked alert's, or key's
-- (a right click on its label). What was moved or changed stays.
function Mover:Settings(key)
    key = key or (picked and picked.key)
    if drag or not (on and key) then return end
    ns.Options:Open()           -- ends move mode first: the two are never up together
    ns.Options:Select("alert", key)
end

-- key: the alert whose handle starts out picked (the alert page's Move button).
-- Returns nothing when it did as asked, else the reason it could not begin, for the player.
function Mover:Toggle(want, key)
    want = want and true or false
    if want == on then return end
    if not want then self:Finish() return end
    if locked() then return L.ERR_IN_COMBAT end         -- never begun in a fight
    if key and ns.Data.BY_KEY[key] and not movable(key) then return L.MOVE_UNAVAILABLE end
    local any = false
    for _, def in ipairs(ns.Data.ALERTS) do any = any or movable(def.key) end
    if not any then return L.MOVE_EMPTY end             -- nothing to place: the window stays
    on = true
    panelMoved = false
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
    bar:Show()
    if bar.Arm then bar.Arm() end
    ns.Say(L.MOVE_ON)
end

-- Ends move mode. why: "combat" (a fight began), "escape" (the game closed the bar),
-- "window" (the settings window is opening itself); nil for Done and /rb move.
function Mover:Finish(why)
    if not on then return end
    on = false
    bar:Hide()                  -- first: with it goes the listener for keys, whatever happens next
    dismissPicker()
    drop(true)                  -- a handle in the hand is let go where it is
    if startedTest then
        ns.Engine:Test(false)
        ns.Engine:Refresh()
    end
    self:Pick(nil)
    place()
    ns.Say(why == "combat" and L.MOVE_OFF_COMBAT or L.MOVE_OFF)
    local back = reopen and why ~= "combat" and why ~= "window"
    reopen = false
    if not back then return end
    -- by then a fight may have begun, move mode again, or the player opened the window
    local function open()
        if on or locked() or ns.Detect.InCombat() == true or ns.Options:IsOpen() then return end
        ns.Options:Open(true)      -- back to the tab we left
    end
    -- after Escape the game is still closing windows: the settings window opens a moment later
    if why == "escape" and C_Timer and C_Timer.After then C_Timer.After(0, open) else open() end
end

-- Puts back where everything was, and how it looked, when move mode began.
function Mover:Undo()
    if drag or not (on and before and before.profile == ns.DB:Profile()) then return end
    dismissPicker()
    for key, was in pairs(before.at) do
        local opt = ns.DB:Alert(key)
        opt.x, opt.y, opt.gemX, opt.gemY = was.x, was.y, was.gemX, was.gemY
        restoreLook(opt, was)
    end
    ns.Engine:Refresh()
    applyAll()
end

-- The picked alert and its gems back to where a new profile has them; picked gems alone
-- back under their alert.
function Mover:ResetPicked()
    if not picked or drag then return end
    local opt, def = ns.DB:Alert(picked.key), ns.DB.Defaults().alerts[picked.key]
    if not picked.gems then opt.x, opt.y = def.x, def.y end
    opt.gemX, opt.gemY = def.gemX, def.gemY
    ns.Alerts:Apply(picked.key)
    place()
end

-- Every alert that has a handle now; one that is switched off keeps its place.
function Mover:ResetAll()
    if drag then return end
    local defaults = ns.DB.Defaults().alerts
    for _, def in ipairs(ns.Data.ALERTS) do
        if movable(def.key) then
            local opt, d = ns.DB:Alert(def.key), defaults[def.key]
            opt.x, opt.y, opt.gemX, opt.gemY = d.x, d.y, d.gemX, d.gemY
        end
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

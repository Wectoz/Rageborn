-- Where frames are and which of them the mouse reaches: the part of the client the plain stub
-- leaves out. A click goes to the topmost frame under the cursor that takes the mouse, so a
-- button under another such frame is dead however well its OnClick is written.
--
-- Layout.widget(kind, parent) is a Stub.widget that also remembers its anchors, size, scale,
-- level and clipping. Layout.blocked(frames) lists the controls another frame covers.
local Layout = {}

local SCREEN_W, SCREEN_H = 1920, 1080
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local TAKES_MOUSE = { Button = true, CheckButton = true, Slider = true, EditBox = true }
local MOUSE_SCRIPTS = { "OnClick", "OnMouseDown", "OnMouseUp", "OnEnter", "OnLeave", "OnDragStart" }

-- The size of the screen in the game's units (a test that wants another, and puts it back).
function Layout.screen(w, h) SCREEN_W, SCREEN_H = w or 1920, h or 1080 end

function Layout.widget(kind, parent)
    local w = Stub.widget()
    w.kind, w.parent, w.points, w.scale = kind, parent, {}, 1
    function w.ClearAllPoints(self) self.points, self.all = {}, nil end
    function w.SetPoint(self, point, a, b, c, d)
        local rel, relPoint, x, y
        if type(a) == "number" then x, y = a, b else rel, relPoint, x, y = a, b, c, d end
        self.points[#self.points + 1] = { point, rel, relPoint or point, x or 0, y or 0 }
    end
    function w.SetAllPoints(self, rel) self.points, self.all = {}, rel or self.parent or UIParent end
    function w.SetSize(self, width, height) self.width, self.height = width, height end
    function w.SetWidth(self, width) self.width = width end
    function w.SetHeight(self, height) self.height = height end
    function w.SetScale(self, s) self.scale = s end
    function w.EnableMouse(self, on) self.mouse = on and true or false end
    function w.EnableMouseWheel(self, on) self.wheel = on and true or false; self.calls.EnableMouseWheel = { on } end
    function w.RegisterForDrag(self) self.drag = true end
    function w.SetFrameLevel(self, n) self.level = n end
    function w.SetFrameStrata(self, s) self.strata = s end
    function w.SetClipsChildren(self, on) self.clips = on end
    function w.SetScrollChild(self, child) self.scrollChild = child; child.scrolledBy = self; self.calls.SetScrollChild = { child } end
    function w.SetVerticalScroll(self, v) self.scroll = v end
    -- what the client answers when asked where a frame is (the plain stub answers nothing)
    function w.GetScale(self) return self.scale end
    function w.GetEffectiveScale(self) return Layout.effScale(self) end
    function w.GetWidth(self) return self.width or select(3, Layout.rect(self)) and (select(3, Layout.rect(self)) - Layout.rect(self)) / Layout.effScale(self) or 0 end
    function w.GetHeight(self) local _, b, _, t = Layout.rect(self); return self.height or b and (t - b) / Layout.effScale(self) or 0 end
    local function side(i) return function(self) local v = select(i, Layout.rect(self)); return v and v / Layout.effScale(self) end end
    w.GetLeft, w.GetBottom, w.GetRight, w.GetTop = side(1), side(2), side(3), side(4)
    function w.GetCenter(self)
        local l, b, r, t = Layout.rect(self)
        if l then return (l + r) / 2 / Layout.effScale(self), (b + t) / 2 / Layout.effScale(self) end
    end
    function w.HookScript(self, name, fn)      -- runs after the script that is there, as in the client
        local first = self.scripts[name]
        self.scripts[name] = first and function(...) first(...); fn(...) end or fn
    end
    return w
end

local function effScale(w)
    if w == UIParent then return 1 end
    local s = 1
    while w do s = s * (rawget(w, "scale") or 1); w = rawget(w, "parent") end
    return s
end

-- left, bottom, right, top on the screen (y upwards, as the client has it); nil when the frame
-- has no place: no anchors, or anchors that leave a side open and no size to close it.
local rect
local function place(w, seen)
    local s = effScale(w)
    local width, height = rawget(w, "width"), rawget(w, "height")
    width, height = width and width * s, height and height * s
    local sf = rawget(w, "scrolledBy")
    if sf then      -- a scroll child hangs from its frame's top left, moved up by the scroll
        local l, _, _, t = rect(sf, seen)
        if not l or not width or not height then return nil end
        t = t + (rawget(sf, "scroll") or 0) * s
        return l, t - height, l + width, t
    end
    if rawget(w, "all") then return rect(w.all, seen) end
    local L, R, T, B, CX, CY
    for _, p in ipairs(w.points) do
        local l, b, r, t = rect(p[2] or rawget(w, "parent") or UIParent, seen)
        if not l then return nil end
        local at = p[3]
        local x = (at:find("LEFT") and l or at:find("RIGHT") and r or (l + r) / 2) + p[4] * s
        local y = (at:find("TOP") and t or at:find("BOTTOM") and b or (b + t) / 2) + p[5] * s
        local point = p[1]
        if point:find("LEFT") then L = x elseif point:find("RIGHT") then R = x else CX = x end
        if point:find("TOP") then T = y elseif point:find("BOTTOM") then B = y else CY = y end
    end
    if not (L and R) then
        if not width then return nil end
        if L then R = L + width elseif R then L = R - width elseif CX then L, R = CX - width / 2, CX + width / 2 else return nil end
    end
    if not (T and B) then
        if not height then return nil end
        if T then B = T - height elseif B then T = B + height elseif CY then B, T = CY - height / 2, CY + height / 2 else return nil end
    end
    -- a frame told to stay on the screen is held in by the client, wherever it was put
    local clamped = w.calls.SetClampedToScreen
    if clamped and clamped[1] then
        local dx = math.max(-L, math.min(0, SCREEN_W - R))
        local dy = math.max(-B, math.min(0, SCREEN_H - T))
        L, R, B, T = L + dx, R + dx, B + dy, T + dy
    end
    return L, B, R, T
end
-- seen guards against frames anchored in a ring: it holds the frames on the way down to this
-- one, not every frame met (two anchors on the same frame are no ring).
function rect(w, seen)
    if w == UIParent then return 0, 0, SCREEN_W, SCREEN_H end
    seen = seen or {}
    if seen[w] then return nil end
    seen[w] = true
    local l, b, r, t = place(w, seen)
    seen[w] = nil
    return l, b, r, t
end
Layout.rect, Layout.effScale = rect, effScale

-- The part of the frame that can be seen: scrolled lists and clipping frames cut their children.
local function visibleRect(w)
    local l, b, r, t = rect(w)
    if not l then return nil end
    local up = rawget(w, "parent")
    while up and up ~= UIParent do
        if up.kind == "ScrollFrame" or rawget(up, "clips") then
            local l2, b2, r2, t2 = rect(up)
            if l2 then l, b, r, t = math.max(l, l2), math.max(b, b2), math.min(r, r2), math.min(t, t2) end
        end
        up = rawget(up, "parent")
    end
    if l >= r or b >= t then return nil end
    return l, b, r, t
end

local function shown(w)
    while w and w ~= UIParent do
        if not w.shown then return false end
        w = rawget(w, "parent")
    end
    return true
end

Layout.visibleRect, Layout.shown = visibleRect, shown

local function takesMouse(w)
    if rawget(w, "mouse") ~= nil then return w.mouse end
    if TAKES_MOUSE[w.kind] or rawget(w, "drag") then return true end
    for _, name in ipairs(MOUSE_SCRIPTS) do if w.scripts[name] then return true end end
    return false
end
Layout.takesMouse = takesMouse

local function isAbove(w, other)       -- other is w or one of w's ancestors
    while w do
        if w == other then return true end
        w = rawget(w, "parent")
    end
    return false
end

local function height(w)        -- strata, level: a child stands one level above its parent
    local strata, level, up = nil, nil, w
    local depth = 0
    while up and up ~= UIParent do
        strata = strata or rawget(up, "strata")
        if not level and rawget(up, "level") then level = up.level + depth end
        depth = depth + 1
        up = rawget(up, "parent")
    end
    return STRATA[strata or "MEDIUM"], level or depth
end

local function name(w)
    local label = rawget(w, "text") and w.text.calls.SetText and w.text.calls.SetText[1]
    local l, b = rect(w)
    return ("%s%s at %s,%s"):format(w.kind or "?", label and (' "' .. tostring(label) .. '"') or "",
        l and math.floor(l) or "?", b and math.floor(b) or "?")
end
Layout.name = name

-- Every control on show that the player is meant to press or drag, and the frame that covers
-- its middle if one does: a frame that takes the mouse, is neither the control's child nor its
-- ancestor, and stands as high or higher (as high: the client may put either on top).
-- Returns a list of "control <- cover" lines, and how many controls were looked at.
function Layout.blocked(frames)
    local lines, looked = {}, 0
    for _, w in ipairs(frames) do
        local control = w.scripts.OnClick or w.kind == "Slider" or w.kind == "EditBox" or w.scripts.OnMouseDown
        if control and shown(w) and takesMouse(w) then
            local l, b, r, t = visibleRect(w)
            if l then
                looked = looked + 1
                local x, y = (l + r) / 2, (b + t) / 2
                local strata, level = height(w)
                for _, o in ipairs(frames) do
                    if o ~= w and shown(o) and takesMouse(o) and not isAbove(o, w) and not isAbove(w, o) then
                        local l2, b2, r2, t2 = visibleRect(o)
                        local s2, v2 = height(o)
                        if l2 and x > l2 and x < r2 and y > b2 and y < t2 and (s2 > strata or (s2 == strata and v2 >= level)) then
                            lines[#lines + 1] = name(w) .. "  <-  " .. name(o)
                        end
                    end
                end
            end
        end
    end
    return lines, looked
end

-- Inside a scrolled list, whatever takes the mouse must pass the wheel on, or the list stands
-- still while the cursor is over it. Returns the frames that don't.
function Layout.deafToWheel(frames)
    local lines = {}
    for _, w in ipairs(frames) do
        local inList, up = false, rawget(w, "parent")
        while up do
            if up.kind == "ScrollFrame" then inList = true end
            up = rawget(up, "parent")
        end
        if inList and shown(w) and takesMouse(w) and visibleRect(w) and not (rawget(w, "wheel") and w.scripts.OnMouseWheel) then
            lines[#lines + 1] = name(w)
        end
    end
    return lines
end

return Layout

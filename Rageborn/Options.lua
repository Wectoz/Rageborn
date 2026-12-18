local ADDON, ns = ...

-- Rageborn: the settings window (docs/ui/ui-design.md). 860 x 560, drawn from plain frames,
-- solid textures and font strings; coordinates are x, y from the window's top left.
--   rail   General, Raid ready, the alerts the character knows by group, Gallery, Macros, Consumables, Enchanting, Trinkets, Profiles
--   pages  one frame each over the whole window, built on first use
-- A page lists its controls; Refresh() makes every control re-read its setting, so a
-- control never has to know who else changed it.
local L, U, Data, Styles = ns.L, ns.U, ns.Data, ns.Styles

local Options = {}
ns.Options = Options

local W, H = 860, 560
local function hex(s)
    return { tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255 }
end
local C = {
    body = hex("161112"), well = hex("0C090A"), cap = hex("211A1B"), control = hex("2A2021"),
    hover = hex("3A2E30"), rule = hex("4A3536"), quiet = hex("8C7B78"), secondary = hex("C9B9AD"),
    ink = hex("EFE6D6"), ember = hex("D8372B"), emberGround = hex("3A1614"), bar = hex("5C1512"),
}
-- The game's own fonts; the player picks one for titles (the window's name, a page's title,
-- a macro's name) and one for everything else.
local FONTS = { { "friz", "Fonts\\FRIZQT__.TTF" }, { "morpheus", "Fonts\\MORPHEUS.TTF" },
                { "skurri", "Fonts\\SKURRI.TTF" }, { "arial", "Fonts\\ARIALN.TTF" } }
local GLOW_KINDS = { "procLoop", "ants", "pulse", "corners" }
local SIDES = { "both", "left", "right" }
local THRESHOLD = { battleShout = { 1, 15, "%d s" }, lowHealth = { 10, 60, "%d%%" }, demoPull = { 2, 6, "%d" }, clapPull = { 2, 6, "%d" },
                    sunder = { 1, 15, "%d s" }, rageDump = { 30, 100, "%d" } }

local win, pages, railRows = nil, {}, {}
local applyWindow

local FONT_FILE, lettered = {}, {}      -- lettered: everything with a font, { object, size, title }
for _, f in ipairs(FONTS) do FONT_FILE[f[1]] = f[2] end
-- The window's own settings. Titles are in Morpheus unless the player chose otherwise: a
-- profile from before that was the default says "friz", which is turned into "morpheus" once
-- (fontsV marks it done, so Friz Quadrata picked on purpose afterwards is kept).
local function windowOpt()
    local w = ns.DB:Profile().window
    if w.fontsV ~= 2 then
        if w.headFont == nil or w.headFont == "friz" then w.headFont = "morpheus" end
        w.fontsV = 2
    end
    return w
end
-- These four files have Latin letters only (two of them Cyrillic too). Where the game's
-- language is written otherwise, its own font is used: it has every letter the spell names need.
local OWN_FONT = { koKR = true, zhCN = true, zhTW = true, ruRU = true }
local function fontFile(title)
    if OWN_FONT[GetLocale and GetLocale() or ""] and GameFontNormal then
        local own = GameFontNormal:GetFont()
        if type(own) == "string" then return own end
    end
    local w = windowOpt()
    return FONT_FILE[title and w.headFont or w.textFont] or FONT_FILE[title and "morpheus" or "arial"]
end
local function SetFont(obj, size, title)
    lettered[#lettered + 1] = { obj, size, title }
    obj:SetFont(fontFile(title), size, "")
end
local selected = { page = "general" }

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------
local function At(f, parent, x, y, w, h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then f:SetSize(w, h) end
    return f
end

local function Fill(f, c, layer)
    local t = f:CreateTexture(nil, layer or "BACKGROUND")
    t:SetAllPoints(f)
    t:SetColorTexture(c[1], c[2], c[3], 1)
    return t
end

-- A 1 px outline inside the frame. Returns a function that recolours it.
local function Border(f, c)
    local sides = {}
    for i, a in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                         { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetPoint(a[1], f, a[1]); t:SetPoint(a[2], f, a[2])
        if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
        sides[i] = t
    end
    local function colour(col) for _, t in ipairs(sides) do t:SetColorTexture(col[1], col[2], col[3], 1) end end
    colour(c)
    return colour
end

local function Text(parent, size, c, title)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    SetFont(fs, size, title)
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetJustifyH("LEFT")
    return fs
end

local function Label(parent, x, y, size, c, text, w, title)
    local fs = Text(parent, size, c, title)
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then fs:SetWidth(w); fs:SetWordWrap(true) end
    fs:SetText(text or "")
    return fs
end

-- Inside a scrolled area the wheel belongs to the scroller: a frame that takes the mouse
-- (a button, a text box, a slider) would otherwise keep the wheel to itself. A scroller
-- leaves Wheel on its child and on every frame it is handed, so what is built on those
-- passes the wheel on too.
local function wheel(frame, parent)
    local pass = rawget(parent, "Wheel")
    if pass then pass(frame) end
    return frame
end

local function Rule(parent, x, y, w)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetColorTexture(C.rule[1], C.rule[2], C.rule[3], 1)
    At(t, parent, x, y, w, 1)
    return t
end

-- "APPEARANCE ------------------"
local function Heading(parent, x, y, w, text)
    local f = CreateFrame("Frame", nil, parent)
    At(f, parent, x, y, w, 18)
    local fs = Label(f, 0, 2, 11, C.secondary, (text or ""):upper())
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(C.rule[1], C.rule[2], C.rule[3], 1)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 12, 0)
    line:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    return f
end

----------------------------------------------------------------------
-- Widgets. Each has Refresh() (re-read the setting) and Able(on).
----------------------------------------------------------------------
local function Button(parent, x, y, w, label, onClick)
    local b = wheel(CreateFrame("Button", nil, parent), parent)
    At(b, parent, x, y, w, 26)
    local fill = Fill(b, C.control)
    Border(b, C.rule)
    b.text = Text(b, 13, C.ink)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.text:SetText(label)
    b.on = true
    local function paint(hot)
        local c = not b.on and C.cap or hot and C.hover or C.control
        fill:SetColorTexture(c[1], c[2], c[3], 1)
        if CreateColor then     -- lit from above, where the client can shade a texture
            pcall(fill.SetGradient, fill, "VERTICAL", CreateColor(c[1] * 0.82, c[2] * 0.82, c[3] * 0.82, 1),
                  CreateColor(c[1] * 1.25, c[2] * 1.25, c[3] * 1.25, 1))
        end
        local t = b.on and C.ink or C.quiet
        b.text:SetTextColor(t[1], t[2], t[3])
    end
    b:SetScript("OnEnter", function() paint(true) end)
    b:SetScript("OnLeave", function() paint(false) end)
    b:SetScript("OnClick", function() if b.on then onClick(b) end end)
    function b.Able(on) b.on = on and true or false; paint(false) end
    function b.Refresh() end
    paint(false)
    return b
end

-- What move mode draws its bar and labels with, so they look and read as the window does.
Options.UI = { C = C, At = At, Fill = Fill, Border = Border, Text = Text, Button = Button }

local function Check(parent, x, y, w, label, get, set)
    local b = wheel(CreateFrame("Button", nil, parent), parent)
    At(b, parent, x, y, w, 26)
    local box = CreateFrame("Frame", nil, b)
    At(box, b, 0, 6, 14, 14)
    Fill(box, C.well)
    local edge = Border(box, C.rule)
    local tick = box:CreateTexture(nil, "ARTWORK")
    tick:SetAllPoints(box)
    tick:SetColorTexture(C.ember[1], C.ember[2], C.ember[3], 1)
    local text = Label(b, 22, 6, 13, C.ink, label)
    b.text, b.tick = text, tick
    b.on = true
    b:SetScript("OnEnter", function() edge(C.ink) end)
    b:SetScript("OnLeave", function() edge(C.rule) end)
    b:SetScript("OnClick", function() if b.on then set(not get()) end end)
    function b.Refresh() tick:SetShown(get() and true or false) end
    function b.Able(on)
        b.on = on and true or false
        local t = b.on and C.ink or C.quiet
        text:SetTextColor(t[1], t[2], t[3])
    end
    return b
end

-- get/set work in the units shown (per cent, seconds).
local function Slider(parent, x, y, w, caption, min, max, step, fmt, get, set)
    local f = CreateFrame("Frame", nil, parent)
    At(f, parent, x, y, w, 32)
    Label(f, 0, 0, 11, C.secondary, caption)
    local value = Text(f, 12, C.ink)
    value:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    local s = wheel(CreateFrame("Slider", nil, f), parent)
    At(s, f, 0, 18, w, 13)
    s:SetOrientation("HORIZONTAL")
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(C.control[1], C.control[2], C.control[3], 1)
    track:SetPoint("LEFT", s, "LEFT", 0, 0); track:SetPoint("RIGHT", s, "RIGHT", 0, 0); track:SetHeight(3)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(C.ink[1], C.ink[2], C.ink[3], 1)
    thumb:SetSize(8, 13)
    s:SetThumbTexture(thumb)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    local quiet, last = false, nil
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        value:SetText(fmt:format(v))
        if quiet or v == last then return end
        last = v
        set(v)
    end)
    function f.Refresh()
        last = math.floor(get() / step + 0.5) * step
        quiet = true
        s:SetValue(last)
        quiet = false
        value:SetText(fmt:format(last))
    end
    function f.Able(on) s:SetEnabled(on and true or false) end
    f.slider = s
    return f
end

-- One popup shared by every dropdown.
local popup
local function OpenPopup(owner, items, current, onPick)
    if not popup then
        local catcher = CreateFrame("Button", nil, win)      -- a click anywhere else closes it
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("DIALOG"); catcher:SetFrameLevel(100)
        popup = CreateFrame("Frame", nil, win)
        popup:SetFrameStrata("DIALOG"); popup:SetFrameLevel(110)
        Fill(popup, C.well); Border(popup, C.rule)
        popup.rows = {}
        for i = 1, 8 do
            local r = CreateFrame("Button", nil, popup)
            r:SetHeight(24)
            r:SetPoint("TOPLEFT", popup, "TOPLEFT", 4, -4 - (i - 1) * 24)
            r:SetPoint("RIGHT", popup, "RIGHT", -4, 0)
            r.fill = Fill(r, C.well)
            r.text = Text(r, 13, C.ink)
            r.text:SetPoint("LEFT", r, "LEFT", 8, 0)
            r:SetScript("OnEnter", function() r.fill:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], 1) end)
            r:SetScript("OnLeave", function() popup.Draw() end)
            r:SetScript("OnClick", function()
                local pick, item = popup.onPick, r.item
                popup:Hide()
                pick(item.key)
            end)
            popup.rows[i] = r
        end
        function popup.Draw()
            for i, r in ipairs(popup.rows) do
                local item = popup.items[i + popup.offset]
                r:SetShown(item ~= nil)
                if item then
                    r.item = item
                    r.text:SetText(item.label)
                    local c = item.key == popup.current and C.emberGround or C.well
                    r.fill:SetColorTexture(c[1], c[2], c[3], 1)
                end
            end
        end
        popup:EnableMouseWheel(true)
        popup:SetScript("OnMouseWheel", function(_, d)
            popup.offset = math.max(0, math.min(#popup.items - 8, popup.offset - d * (#popup.items > 16 and 4 or 1)))   -- long lists move faster
            popup.Draw()
        end)
        popup:SetScript("OnShow", function() catcher:Show() end)
        popup:SetScript("OnHide", function() catcher:Hide() end)
        catcher:SetScript("OnClick", function() popup:Hide() end)
        popup:Hide(); catcher:Hide()
    end
    if popup:IsShown() and popup.owner == owner then popup:Hide() return end
    popup.owner, popup.items, popup.current, popup.onPick, popup.offset = owner, items, current, onPick, 0
    popup:ClearAllPoints()
    local height = math.min(#items, 8) * 24 + 8
    local bottom, floor = owner:GetBottom(), win:GetBottom()
    -- a dropdown at the foot of the window opens upwards
    if owner.up or (bottom and floor and bottom - floor < height) then
        popup:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 2)
    else
        popup:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    end
    popup:SetSize(owner.w, height)
    popup.Draw()
    popup:Show()
end

-- items() -> { { key, label } }
local function Dropdown(parent, x, y, w, items, get, set)
    local b = wheel(CreateFrame("Button", nil, parent), parent)
    At(b, parent, x, y, w, 26)
    b.w = w
    local fill = Fill(b, C.control)
    Border(b, C.rule)
    local text = Text(b, 13, C.ink)
    text:SetPoint("LEFT", b, "LEFT", 10, 0); text:SetPoint("RIGHT", b, "RIGHT", -22, 0)
    text:SetWordWrap(false)
    local arrow = Text(b, 10, C.secondary)
    arrow:SetPoint("RIGHT", b, "RIGHT", -9, 0)
    arrow:SetText("v")
    b.on = true
    b:SetScript("OnEnter", function() if b.on then fill:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], 1) end end)
    b:SetScript("OnLeave", function() b.Able(b.on) end)
    b:SetScript("OnClick", function() if b.on then OpenPopup(b, items(), get(), set) end end)
    function b.Refresh()
        local current, shown = get(), ""
        for _, item in ipairs(items()) do if item.key == current then shown = item.label end end
        text:SetText(shown)
    end
    function b.Able(on)
        b.on = on and true or false
        local c, t = b.on and C.control or C.cap, b.on and C.ink or C.quiet
        fill:SetColorTexture(c[1], c[2], c[3], 1)
        text:SetTextColor(t[1], t[2], t[3])
    end
    return b
end

-- get() -> {r, g, b}; set(r, g, b, cancelled). Opens the game's colour wheel; cancel restores.
-- b.onOpen, when set, runs as the wheel opens.
local function Swatch(parent, x, y, label, get, set)
    local b = wheel(CreateFrame("Button", nil, parent), parent)
    At(b, parent, x, y, 80, 26)
    Label(b, 0, 6, 13, C.ink, label)
    local chip = CreateFrame("Frame", nil, b)
    At(chip, b, 52, 3, 28, 20)
    local colour = chip:CreateTexture(nil, "ARTWORK")
    colour:SetAllPoints(chip)
    local edge = Border(chip, C.quiet)
    b.on = true
    b:SetScript("OnEnter", function() edge(C.ink) end)
    b:SetScript("OnLeave", function() edge(C.quiet) end)
    b:SetScript("OnClick", function()
        if not (b.on and ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
        if b.onOpen then b.onOpen() end
        local c = get()
        local r0, g0, b0 = c.r, c.g, c.b
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r0, g = g0, b = b0, hasOpacity = false,
            -- c: the colour the wheel was opened on, for a setter that would otherwise look it up
            -- afresh (another alert's page may be open by then)
            swatchFunc = function() local r, g, bl = ColorPickerFrame:GetColorRGB(); set(r, g, bl, false, c) end,
            cancelFunc = function() set(r0, g0, b0, true, c) end,
        })
    end)
    function b.Refresh() local c = get(); colour:SetColorTexture(c.r, c.g, c.b, 1) end
    function b.Able(on) b.on = on and true or false end
    return b
end

local function Input(parent, x, y, w)
    local e = wheel(CreateFrame("EditBox", nil, parent), parent)
    At(e, parent, x, y, w, 26)
    Fill(e, C.well)
    local edge = Border(e, C.rule)
    SetFont(e, 13)
    e:SetTextColor(C.ink[1], C.ink[2], C.ink[3])
    e:SetTextInsets(8, 8, 0, 0)
    e:SetAutoFocus(false)
    e:SetMaxLetters(40)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusGained", function() edge(C.ink) end)
    e:SetScript("OnEditFocusLost", function() edge(C.rule) end)
    return e
end

-- A clipped area scrolled with the mouse wheel, with a thin position mark at its right.
-- Set child.h to the height of what is inside, then call Sync(). Every frame made inside
-- that takes the mouse goes through sf.Wheel (the widgets above do it by themselves).
local function Scroller(parent, x, y, w, h)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    At(sf, parent, x, y, w, h)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(w, h)
    sf:SetScrollChild(child)
    -- the bar: 4 wide to the eye, 12 to the hand
    local mark = CreateFrame("Button", nil, parent)
    local bar = mark:CreateTexture(nil, "OVERLAY")
    bar:SetColorTexture(C.quiet[1], C.quiet[2], C.quiet[3], 1)
    bar:SetPoint("TOPLEFT", mark, "TOPLEFT", 4, 0); bar:SetPoint("BOTTOMRIGHT", mark, "BOTTOMRIGHT", -4, 0)
    sf.pos, child.h = 0, h
    function sf.Sync()
        local over = math.max(0, child.h - h)
        sf.pos = math.max(0, math.min(over, sf.pos))
        sf:SetVerticalScroll(sf.pos)
        child:SetHeight(math.max(h, child.h))
        mark:SetShown(over > 0)
        if over > 0 then
            local len = math.max(20, h * h / child.h)
            At(mark, parent, x + w, y + (h - len) * sf.pos / over, 12, len)
        end
    end
    -- dragging the bar: the list follows the cursor, a bar's length of travel for the whole list
    local grab
    local function cursorY() local _, cy = GetCursorPosition(); return cy / mark:GetEffectiveScale() end
    mark:SetScript("OnMouseDown", function() grab = { y = cursorY(), pos = sf.pos } end)
    mark:SetScript("OnMouseUp", function() grab = nil end)
    mark:SetScript("OnUpdate", function()
        if not grab then return end
        if not IsMouseButtonDown("LeftButton") then grab = nil return end
        local over, len = math.max(0, child.h - h), math.max(20, h * h / child.h)
        if over == 0 or len >= h then return end
        if popup then popup:Hide() end
        sf.pos = grab.pos + (grab.y - cursorY()) * over / (h - len)
        sf.Sync()
    end)
    local function onWheel(_, d)
        if popup then popup:Hide() end      -- its dropdown is about to move away under it
        sf.pos = sf.pos - d * 48; sf.Sync()
    end
    function sf.Wheel(frame)
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", onWheel)
        frame.Wheel = sf.Wheel
        return frame
    end
    sf.Wheel(sf); sf.Wheel(child)
    return sf, child
end

-- The game's own yes/no box.
local function Confirm(text, accept, fn)
    StaticPopupDialogs.RAGEBORN_CONFIRM = StaticPopupDialogs.RAGEBORN_CONFIRM or {
        text = "%s", button1 = ACCEPT, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(_, data) data() end,
    }
    StaticPopupDialogs.RAGEBORN_CONFIRM.button1 = accept
    StaticPopup_Show("RAGEBORN_CONFIRM", text, nil, fn)
end

----------------------------------------------------------------------
-- The stage: a design at its true proportions around a warrior, in a dark forest
----------------------------------------------------------------------
local TEX = "Interface\\AddOns\\Rageborn\\Media\\Textures\\"
-- The figure, in the alert's own units around its centre (where the character stands on
-- screen): x, y, width, height. Its picture fills rows FIGURE_TOP to FIGURE_BOTTOM of a
-- 128 x 256 texture (tools/gen_stage.py).
local FIGURE = { 0, -15.5, 116, 171 }
local FIGURE_TOP, FIGURE_BOTTOM = 33 / 256, 222 / 256
-- How far a design reaches from its centre: side art stands SIDE_REACH away and top art
-- TOP_REACH up, both times the spread, and is up to ART_HALF across from its own middle;
-- icon, timer and name stay within CENTRE_W x CENTRE_H.
local SIDE_REACH, TOP_REACH, ART_HALF, CENTRE_W, CENTRE_H = 150, 130, 64, 130, 184
local SCREEN_H = 768        -- the screen's height in the game's units, for a full-screen design

local function reach(sided, spread)
    spread = spread or 1
    return sided and math.max(CENTRE_W, SIDE_REACH * spread + ART_HALF) or CENTRE_W,
           math.max(CENTRE_H, TOP_REACH * spread + ART_HALF)
end

-- st.world is what a preview is made on (Alerts:Preview) and centred in. st.Fit zooms the
-- figure and the design together, out as far as it takes for the design to stay inside.
local function Stage(parent, x, y, w, h)
    local st = CreateFrame("Frame", nil, parent)
    At(st, parent, x, y, w, h)
    st:SetClipsChildren(true)       -- nothing is meant to reach the edge; a design that does stops there
    -- The scene is square and does not zoom; a stage of another shape shows its middle band,
    -- so it is never stretched.
    local scene = st:CreateTexture(nil, "BACKGROUND")
    scene:SetTexture(TEX .. "stage")
    scene:SetAllPoints(st)
    local cut = (1 - math.min(w / h, h / w)) / 2
    if w >= h then scene:SetTexCoord(0, 1, cut, 1 - cut) else scene:SetTexCoord(cut, 1 - cut, 0, 1) end
    st.scene = scene
    local world = CreateFrame("Frame", nil, st)
    world:SetSize(2, 2)
    world:SetPoint("CENTER", st, "CENTER", 0, 0)
    local figure = world:CreateTexture(nil, "BACKGROUND")   -- on the world itself: the preview, its child, draws over it
    figure:SetTexture(TEX .. "figure")
    figure:SetTexCoord(0, 1, FIGURE_TOP, FIGURE_BOTTOM)
    figure:SetSize(FIGURE[3], FIGURE[4])
    figure:SetPoint("CENTER", world, "CENTER", FIGURE[1], FIGURE[2])
    st.figure = figure
    st.world = world
    local sideW, sideH = reach(true, 1)
    local closest = math.min(w / 2 / sideW, h / 2 / sideH)     -- every design at its defaults is seen from here
    -- frame: the preview. size: the alert's size on screen (1 = as drawn).
    function st.Fit(frame, style, spread, size)
        if style.key == "vignette" then         -- the whole screen: the stage is the screen
            local z = h / SCREEN_H
            world:SetScale(z)
            frame:SetScale(1)
            frame:SetSize(w / z, h / z)
            return
        end
        size = math.max(0.1, size or 1)
        local reachW, reachH = reach(style.sides or style.canPlace == true, spread)
        world:SetScale(math.min(closest, w / 2 / (reachW * size), h / 2 / (reachH * size)))
        frame:SetScale(size)
        frame:SetSize(Styles.BASE_W, Styles.BASE_H)
    end
    return st
end

----------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------
local function Page(kicker, title)
    local p = CreateFrame("Frame", nil, win)
    p:SetAllPoints(win)
    p:Hide()
    p.kicker = Label(p, 200, 53, 11, C.secondary, kicker)
    p.title = Label(p, 200, 69, 18, C.ink, title, nil, true)
    p.controls, p.statusY = {}, 461
    function p.Add(control) p.controls[#p.controls + 1] = control; return control end
    function p.Refresh() for _, c in ipairs(p.controls) do c.Refresh() end end
    -- "Info: ..." / "Error: ..." under the controls; nil clears
    local status
    function p.Say(text, isError)
        status = status or Label(p, 200, p.statusY, 13, C.ink, "", 640)
        status:SetText(text and ((isError and L.OPT_ERROR or L.OPT_INFO) .. " " .. text) or "")
    end
    return p
end

-- Whether the character has the alert's spell (low health has none of its own).
local function known(def) return Data.Listed(def, ns.Detect.IsKnown, true) end

-- Whether the alert is listed: every alert, or with "Only spells I know" the character's own.
local function listed(def) return Data.Listed(def, ns.Detect.IsKnown, ns.DB:Profile().knownOnly) end

-- The alerts that are listed, as dropdown items.
local function alertItems()
    local items = {}
    for _, def in ipairs(Data.ALERTS) do
        if listed(def) then items[#items + 1] = { key = def.key, label = ns.Alerts:Name(def.key) } end
    end
    return items
end

local function soundItems()
    local items = {}
    for _, s in ipairs(ns.Sounds.LIST) do items[#items + 1] = { key = s.key, label = s.label } end
    return items
end
local function critItems() return ns.Sounds.CritList() end

local function inCombat() return ns.Detect.InCombat() == true end

local function toggleTest()
    ns.Engine:Test(not ns.Engine:IsTesting())
    ns.Engine:Refresh()
end

-- A setting that isn't one alert's changed: every alert on screen re-reads its settings.
local function applyAll()
    for _, def in ipairs(Data.ALERTS) do ns.Alerts:Apply(def.key) end
    ns.Engine:Refresh()
end

local function moveLabel() return ns.Mover:IsOn() and L.OPT_MOVE_DONE or L.OPT_MOVE end

-- "Only spells I know": off, the alerts and macros for spells the character hasn't learned are
-- listed too (and test and move mode show those alerts). One setting, ticked in the list of
-- alerts and on the Macros page.
local function KnownOnly(parent, x, y, w)
    return Check(parent, x, y, w, L.OPT_KNOWN_ONLY, function() return ns.DB:Profile().knownOnly end, function(v)
        ns.DB:Profile().knownOnly = v
        applyAll()
        ns.Mover:Refresh()      -- in move mode: a handle for each alert now shown, none for one that went
        Options:Select(selected.page, selected.key, selected.picking)       -- an alert no longer listed gives way to the first that is
    end)
end

---------------------------------------------------------------- General
local function BuildGeneral()
    local p = Page(L.OPT_SETTINGS, L.OPT_GENERAL)
    local function prof() return ns.DB:Profile() end
    local function flag(name, after)
        return function() return prof()[name] end,
               function(v) prof()[name] = v; if after then after() end; applyAll(); p.Refresh() end
    end

    if ns.BETA then Label(p, 200, 90, 12, C.ember, L.BETA_NOTE, 640):SetWordWrap(false) end
    Heading(p, 200, 106, 640, L.OPT_TRACKING)
    p.Add(Check(p, 200, 128, 300, L.OPT_ENABLE_ADDON, flag("enabled")))
    p.Add(Slider(p, 520, 125, 300, L.OPT_GLOBAL_SCALE, 50, 200, 5, "%d%%",
        function() return prof().scale * 100 end,
        function(v) prof().scale = v / 100; applyAll() end))
    -- icon and timer on every alert; off, each alert shows its effect and says so itself
    p.Add(Check(p, 200, 158, 310, L.OPT_ICON_ALL, flag("iconAll")))
    p.Add(Check(p, 520, 158, 310, L.OPT_TIMER_ALL, flag("timerAll")))
    Label(p, 200, 186, 12, C.secondary, L.OPT_PARTS_HELP, 640):SetWordWrap(false)

    Heading(p, 200, 208, 640, L.OPT_SOUNDS)
    p.Add(Check(p, 200, 230, 300, L.OPT_SOUNDS_ON, flag("sounds")))
    Label(p, 200, 267, 13, C.ink, L.OPT_CRIT_SOUND)
    p.Add(Dropdown(p, 344, 262, 200, critItems, function() return prof().critSound end,
        function(v) prof().critSound = v; p.Refresh() end))
    local play = p.Add(Button(p, 552, 262, 54, L.OPT_PLAY, function() ns.Sounds.Try(prof().critSound, prof().critChannel) end))
    function play.Refresh() play.Able(prof().critSound ~= "none") end
    -- no volume for one sound in this game: the channel it plays on, whose volume the game sets
    p.Add(Dropdown(p, 614, 262, 190, function()
            local items = {}
            for _, k in ipairs(ns.Sounds.CHANNELS) do items[#items + 1] = { key = k, label = L["OPT_CHANNEL_" .. k] } end
            return items
        end, function() return prof().critChannel end, function(v) prof().critChannel = v; p.Refresh() end))
    Label(p, 200, 292, 12, C.secondary, L.OPT_CRIT_HELP, 630)

    Heading(p, 200, 326, 640, L.OPT_MACRO_BUTTONS)
    p.Add(Check(p, 200, 348, 500, L.OPT_GLOW_MACRO,
        flag("glowEveryMacroSpell", function() if ns.Bars and ns.Bars.Rescan then ns.Bars:Rescan() end end)))
    Label(p, 200, 376, 12, C.secondary, L.OPT_GLOW_MACRO_HELP, 630)

    Heading(p, 200, 410, 640, L.OPT_PLACEMENT)
    local move = p.Add(Button(p, 200, 434, 128, moveLabel(), function()
        if inCombat() then p.Say(L.ERR_IN_COMBAT, true) return end
        local why = ns.Mover:Toggle(not ns.Mover:IsOn())
        if why then p.Say(why, true) return end         -- nothing to move yet: it says so and the window stays
        p.Refresh()
    end))
    function move.Refresh() move.text:SetText(moveLabel()) end
    p.Add(Button(p, 336, 434, 84, L.OPT_TEST_ALL, toggleTest))
    -- the staged fight is something to watch: this window gets out of its way
    p.Add(Button(p, 428, 434, 96, L.OPT_DUMMY, function()
        if not ns.Dummy then return end
        if ns.Dummy:IsOn() then ns.Dummy:Stop() return end
        local why = ns.Dummy:Start()
        if why then p.Say(why, true) else Options:Toggle() end
    end))
    Label(p, 532, 434, 12, C.secondary, L.OPT_DUMMY_HELP, 160)
    Label(p, 200, 466, 12, C.secondary, L.OPT_MOVE_HELP, 640)
    p.Add(Check(p, 700, 434, 140, L.OPT_MINIMAP, function() return not prof().minimap.hide end,
        function(v) prof().minimap.hide = not v; if ns.Minimap then ns.Minimap:Apply() end; p.Refresh() end))

    p.statusY = 484
    Rule(p, 200, 499, 640)
    p.Add(Button(p, 200, 511, 140, L.OPT_RESET_ALL, function()
        Confirm(L.OPT_RESET_ASK:format(ns.DB:Current()), L.OPT_RESET, function()
            if inCombat() then p.Say(L.ERR_IN_COMBAT, true) return end
            ns.DB:Reset()
        end)
    end))
    -- this window's two fonts (its size is on the title bar)
    local function windowSetting(x, w, labelX, label, name, items)
        Label(p, labelX, 517, 12, C.secondary, label)
        p.Add(Dropdown(p, x, 511, w, items, function() return windowOpt()[name] end,
            function(v) windowOpt()[name] = v; applyWindow(); p.Refresh() end)).up = true
    end
    local function fontItems()
        local items = {}
        for _, f in ipairs(FONTS) do items[#items + 1] = { key = f[1], label = L["FONT_" .. f[1]] } end
        return items
    end
    windowSetting(544, 116, 486, L.OPT_FONT_HEAD, "headFont", fontItems)
    windowSetting(704, 136, 674, L.OPT_FONT_TEXT, "textFont", fontItems)
    return p
end

---------------------------------------------------------------- Alert
-- Two columns down to y 354: the controls on the left (x 200-520), the stage on the right
-- (x 536-840). Under them, behaviour on the left and the button glow on the right.
local PLACES = { "auto", "sides", "top" }

local function BuildAlert()
    local p = Page("", "")
    local previews = {}
    local function key() return selected.key end
    local function opt() return ns.DB:Alert(key()) end
    local function def() return Data.BY_KEY[key()] end
    local function style() return Styles.Get(Styles.Resolve(opt().style)) end
    local function everywhere(name) return ns.DB:Profile()[name] == true end      -- "on every alert", from General
    local function changed() ns.Alerts:Apply(key()); ns.Engine:Refresh(); p.Refresh() end
    local function field(name)
        return function() return opt()[name] end, function(v) opt()[name] = v; changed() end
    end
    local function percent(name)
        return function() return (opt()[name] or 1) * 100 end, function(v) opt()[name] = v / 100; changed() end
    end
    -- controls shown only when they apply: name -> test
    local only = {}
    local function when(control, test) only[control] = test; return p.Add(control) end

    local about = Label(p, 200, 92, 12, C.secondary, "", 320)     -- what it is and when it shows
    if about.SetMaxLines then about:SetMaxLines(2) end      -- two lines: a third would land on the tick boxes
    p.Add(Check(p, 200, 122, 100, L.OPT_ENABLED, field("enabled")))
    -- off: sound and button glow only. An opacity of 0 was the old way to say so.
    p.Add(Check(p, 310, 122, 160, L.OPT_ON_SCREEN, function() return opt().onScreen end, function(v)
        opt().onScreen = v
        if v and opt().opacity == 0 then opt().opacity = 1 end
        changed()
    end))
    Label(p, 200, 152, 11, C.secondary, L.OPT_DESIGN:upper())
    local styleName = Label(p, 200, 167, 13, C.ink, "", 188)
    styleName:SetWordWrap(false)
    p.Add(Button(p, 396, 156, 124, L.OPT_BROWSE, function() Options:Select("gallery", key(), true) end))

    -- the stage: the alert around a figure, as on screen
    local well = CreateFrame("Frame", nil, p)
    At(well, p, 536, 54, 304, 300)
    Fill(well, C.well); Border(well, C.rule)
    Label(well, 10, 6, 11, C.secondary, L.OPT_PREVIEW:upper())
    local stage = Stage(well, 2, 22, 300, 276)

    Heading(p, 200, 188, 320, L.OPT_APPEARANCE)
    local firstLook = #p.controls + 1       -- the appearance controls: greyed out when nothing is drawn
    -- Painted art keeps its own colours until one is picked on the wheel: picking turns Tint
    -- on, cancelling the wheel puts Tint back as it was.
    -- (The sigil set has a Tint of its own, off until asked for: an alert's game piece is
    -- greyed and tinted by default, and a sigil must not inherit that.)
    -- the colour and the Tint (game art: Grey) of the kind of design the alert is drawn in
    local TINT = { sigil = "tintSigil", painted = "tintPainted" }
    local function getColour() return opt().colors[style().family] or opt().colors.shape end
    local function tintField() return TINT[style().family] or "recolor" end
    -- The wheel stays open while another alert's page is chosen: it goes on changing the alert
    -- it was opened on (open), and Cancel puts that one back.
    local open
    local swatch = p.Add(Swatch(p, 200, 210, L.OPT_COLOUR, getColour, function(r, g, b, cancelled)
        local o, c = open.opt, open.colour
        -- only a Tint the wheel ticks is put back: a shape has none, and a game piece's Grey is
        -- the player's own tick, also one made while the wheel was open
        if open.tints then o[open.field] = not cancelled or open.tint end
        c.r, c.g, c.b = r, g, b
        ns.Alerts:Apply(open.key); ns.Engine:Refresh(); p.Refresh()
    end))
    function swatch.onOpen()
        local family, which = style().family, tintField()
        open = { key = key(), opt = opt(), colour = getColour(), field = which, tint = opt()[which],
                 tints = family == "painted" or family == "sigil" }
    end
    when(Check(p, 290, 210, 64, L.OPT_TINT, field("tintPainted")), function() return style().family == "painted" end)
    when(Check(p, 290, 210, 64, L.OPT_TINT, field("tintSigil")), function() return style().family == "sigil" end)
    -- game art always takes the colour; greying it first lets a strongly coloured piece take it
    when(Check(p, 290, 210, 64, L.OPT_GREY, field("recolor")), function() return style().family == "game" end)
    local sided = function() return Styles.Sided(style(), key()) end
    when(Dropdown(p, 370, 210, 150, function()
            local items = {}
            for _, s in ipairs(SIDES) do items[#items + 1] = { key = s, label = L["OPT_SIDE_" .. s] } end
            return items
        end, field("side")), sided)
    when(Slider(p, 200, 242, 150, L.OPT_SIZE, 50, 200, 5, "%d%%", percent("size")),
        function() return style().key ~= "vignette" end)
    p.Add(Slider(p, 370, 242, 150, L.OPT_OPACITY, 0, 100, 5, "%d%%", percent("opacity")))
    when(Slider(p, 200, 280, 150, L.OPT_SPREAD, 50, 200, 5, "%d%%", percent("spread")), sided)
    -- game art: a second copy drawn as light, to lift a dark piece
    when(Slider(p, 370, 280, 150, L.OPT_BOOST, 0, 100, 5, "%d%%", percent("boost")),
        function() return style().family == "game" end)
    -- where the art goes, for a design that can be drawn at the sides or above
    local movable = function() return style().canPlace == true end
    only[Label(p, 370, 280, 11, C.secondary, L.OPT_PLACE:upper())] = movable
    when(Dropdown(p, 370, 294, 150, function()
            local items = {}
            for _, k in ipairs(PLACES) do items[#items + 1] = { key = k, label = L["OPT_PLACE_" .. k] } end
            return items
        end, function() return opt().place or "auto" end, function(v) opt().place = v; changed() end), movable)
    -- icon and timer: the alert's own choice, unless General shows them on every alert
    local _, setIcon = field("showIcon")
    local _, setTimer = field("showTimer")
    local icon = p.Add(Check(p, 200, 326, 90, L.OPT_ICON,
        function() return everywhere("iconAll") or opt().showIcon end, setIcon))
    p.Add(Check(p, 300, 326, 90, L.OPT_NAME, field("showName")))
    -- never ticked where there is no time to count (Execute, low health), whatever General says
    local timer = p.Add(Check(p, 400, 326, 110, L.OPT_TIMER,
        function() return Data.Timed(def()) and (everywhere("timerAll") or opt().showTimer) end, setTimer))
    local lastLook = #p.controls

    Heading(p, 200, 360, 310, L.OPT_BEHAVIOUR)
    Label(p, 200, 387, 13, C.ink, L.OPT_SOUND)
    p.Add(Dropdown(p, 250, 382, 150, soundItems, field("sound")))
    local play = p.Add(Button(p, 408, 382, 54, L.OPT_PLAY, function() ns.Sounds.Play(opt().sound, true) end))
    function play.Refresh() play.Able(opt().sound ~= "none") end
    p.Add(Check(p, 200, 412, 150, L.OPT_COMBAT_ONLY, field("combatOnly")))
    -- the hint shows while a proc's window is open in the wrong stance: only Overpower and
    -- Revenge have such a window (Execute or Taunt in the wrong stance is simply not up)
    when(Check(p, 356, 412, 154, L.OPT_STANCE_HINT, field("stanceHint")),
        function() return def().stances and (def().window or def().procBuff) end)
    -- same slot as the stance hint: a lasting effect has no stance
    -- in the threshold slider's place: an alert with a threshold keeps its pulse as it is
    when(Check(p, 200, 440, 150, L.OPT_PULSE, field("pulse")), function() return THRESHOLD[key()] == nil end)
    when(Check(p, 356, 412, 154, L.OPT_FADE_OUT, field("fadeOut")),
        function() return (def().kind == "active" or def().kind == "buff") and not def().stances and def().proc ~= "queued" end)
    for alert, t in pairs(THRESHOLD) do
        when(Slider(p, 200, 442, 262, L["OPT_THRESHOLD_" .. alert], t[1], t[2], 1, t[3], field("threshold")),
            function() return key() == alert end)
    end

    local glowHead = Heading(p, 530, 360, 310, L.OPT_GLOW_HEAD)
    local hasButton = function() return def().spells ~= nil and def().kind ~= "buff" end
    only[glowHead] = hasButton
    when(Check(p, 530, 382, 100, L.OPT_GLOW, field("glow")), hasButton)
    -- this alert's glow colour or opacity onto every alert, for one look on all buttons
    -- asked first: it overwrites what every other alert had
    local function toAll(ask, copy)
        return function()
            local mine, profile = opt(), ns.DB:Profile()
            Confirm(ask, L.OPT_GLOW_ALL_YES, function()
                -- asked about the profile that was open: answered after a switch, nothing is written
                if ns.DB:Profile() ~= profile then return end
                for _, d in ipairs(Data.ALERTS) do copy(ns.DB:Alert(d.key), mine) end
                ns.Engine:Refresh(); p.Refresh(); p.Say(L.OPT_GLOW_ALL_DONE)
            end)
        end
    end
    local colourAll = when(Button(p, 636, 380, 98, L.OPT_GLOW_COLOUR_ALL, toAll(L.OPT_GLOW_COLOUR_ASK, function(a, mine)
        a.glowColor.r, a.glowColor.g, a.glowColor.b = mine.glowColor.r, mine.glowColor.g, mine.glowColor.b
        -- an effect shows the colour only with Tint: asked for on every button, it is ticked on each
        if ns.Glow and ns.Glow.IsEffect(a.glowStyle) then a.glowTint = true end
    end)), hasButton)
    local opacityAll = when(Button(p, 742, 380, 98, L.OPT_GLOW_OPACITY_ALL, toAll(L.OPT_GLOW_OPACITY_ASK, function(a, mine)
        a.glowOpacity = mine.glowOpacity
    end)), hasButton)
    local kind = when(Dropdown(p, 530, 416, 150, function()
            local items = {}
            for _, k in ipairs(ns.Glow and ns.Glow.STYLES or GLOW_KINDS) do
                items[#items + 1] = { key = k, label = L["GLOW_" .. k] }
            end
            return items
        end, field("glowStyle")), hasButton)
    -- an action button with the alert's spell, lit by the real glow while Glow is ticked.
    -- A frame of our own: the glow is its child and draws over the icon.
    local sample = CreateFrame("Frame", nil, p)
    At(sample, p, 694, 411, 36, 36)
    Fill(sample, C.well); Border(sample, C.rule)
    local sampleIcon = sample:CreateTexture(nil, "ARTWORK")
    sampleIcon:SetPoint("TOPLEFT", sample, "TOPLEFT", 1, -1); sampleIcon:SetPoint("BOTTOMRIGHT", sample, "BOTTOMRIGHT", -1, 1)
    sampleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    only[sample] = hasButton
    -- An effect (flames, ...) keeps its own colours until one is picked on the wheel: picking
    -- turns Tint on, cancelling the wheel puts Tint back as it was. A plain glow always takes
    -- the colour and has no Tint box.
    local isEffect = function() return hasButton() and ns.Glow ~= nil and ns.Glow.IsEffect(opt().glowStyle) end
    -- The wheel stays open while another alert or profile is chosen: what it picks goes to
    -- the alert it was opened for.
    local glowOf, glowTintBefore
    local glowColour = when(Swatch(p, 748, 416, L.OPT_COLOUR, function() return opt().glowColor end, function(r, g, b, cancelled)
        local o = glowOf or opt()
        if cancelled then o.glowTint = glowTintBefore
        elseif ns.Glow and ns.Glow.IsEffect(o.glowStyle) then o.glowTint = true end
        o.glowColor.r, o.glowColor.g, o.glowColor.b = r, g, b
        changed()
    end), hasButton)
    function glowColour.onOpen() glowOf, glowTintBefore = opt(), opt().glowTint end
    local glowOpacity = when(Slider(p, 530, 444, 236, L.OPT_OPACITY, 10, 100, 5, "%d%%", percent("glowOpacity")), hasButton)
    local glowTint = when(Check(p, 776, 446, 64, L.OPT_TINT, field("glowTint")), isEffect)
    p:SetScript("OnHide", function() if ns.Glow then ns.Glow:Hide(sample) end end)     -- nothing animates unseen

    p.statusY = 478
    Rule(p, 200, 499, 640)
    local placeable = function() return style().key ~= "vignette" end
    local move = when(Button(p, 200, 511, 122, moveLabel(), function()
        if inCombat() then p.Say(L.ERR_IN_COMBAT, true) return end
        local why = ns.Mover:Toggle(not ns.Mover:IsOn(), key())        -- this page's alert is the one picked
        if why then p.Say(why, true) return end
        p.Refresh()
    end), placeable)
    function move.Refresh() move.text:SetText(moveLabel()) end
    when(Button(p, 330, 511, 120, L.OPT_RESET_POS, function() ns.Mover:ResetPosition(key()) end), placeable)
    p.Add(Button(p, 458, 511, 64, L.OPT_TEST, toggleTest))
    -- this alert alone as a fight would show it, over and over, while its settings are changed
    p.Add(Button(p, 530, 511, 96, L.OPT_DUMMY, function()
        if not ns.Dummy then return end
        if ns.Dummy:IsOn() then ns.Dummy:Stop() return end
        p.Say(ns.Dummy:Start(key()), true)
    end))

    local refreshControls = p.Refresh
    function p.Refresh()
        local d, o = def(), opt()
        if not (d and o) then return end
        p.kicker:SetText((L["GROUP_" .. d.group] .. "  /  " .. L.OPT_ALERT .. (known(d) and "" or "  /  " .. L.OPT_UNLEARNED)):upper())
        p.title:SetText(ns.Alerts:Name(d.key))
        about:SetText(L["DESC_" .. d.key])
        for control, test in pairs(only) do control:SetShown(test() and true or false) end
        refreshControls()
        kind.Able(o.glow); glowColour.Able(o.glow); glowOpacity.Able(o.glow); colourAll.Able(o.glow); opacityAll.Able(o.glow)
        glowTint.Able(o.glow)
        for i = firstLook, lastLook do p.controls[i].Able(o.onScreen) end
        icon.Able(o.onScreen and not everywhere("iconAll"))
        -- no time to count (Execute, low health): no timer to show
        timer.Able(o.onScreen and not everywhere("timerAll") and Data.Timed(d))

        local st = style()
        styleName:SetText((st.label or st.key) .. "  (" .. L["OPT_CAT_" .. st.category] .. ")")
        -- one line under the controls for a setting that is right but can't be seen or heard
        local note = st.key ~= o.style and L.OPT_DESIGN_GONE:format(st.label or st.key) or nil
        if not note and o.sound ~= "none" then
            if ns.DB:Profile().sounds == false then note = L.OPT_SOUND_MUTED
            elseif d.kind == "lowHealth" then note = L.OPT_SOUND_LOW_HEALTH end
        end
        -- (the same colour, not a near one: a step on the wheel away is another colour)
        -- Tint ticked, colour not yet picked: every sigil's own colour is its alert's role colour,
        -- which is the sigil colour's default too, so nothing shows until one is picked
        local own = st.family == "sigil" and o.tintSigil == true and st.color
        local mine = o.colors.sigil
        if not note and own and math.abs(own[1] - mine.r) + math.abs(own[2] - mine.g) + math.abs(own[3] - mine.b) < 0.002 then
            note = L.OPT_TINT_SAME
        end
        p.Say(note)
        if not previews[d.key] then
            previews[d.key] = ns.Alerts:Preview(d.key, stage.world)
            previews[d.key]:SetPoint("CENTER", stage.world, "CENTER", 0, 0)
        end
        for k, f in pairs(previews) do f:SetShown(k == d.key) end
        stage.Fit(previews[d.key], st, o.spread, (o.size or 1) * (ns.DB:Profile().scale or 1))

        -- the sample button: the glow as chosen, while Glow is ticked and the page is on screen
        local lit = hasButton() and o.glow == true
        sampleIcon:SetTexture(ns.Alerts:Icon(d.key))
        sampleIcon:SetDesaturated(not lit)
        sampleIcon:SetAlpha(lit and 1 or 0.45)
        if ns.Glow then
            local c = o.glowColor
            if lit and p:IsVisible() then ns.Glow:Show(sample, o.glowStyle, c.r, c.g, c.b, o.glowOpacity, o.glowTint) else ns.Glow:Hide(sample) end
        end
    end
    return p
end

---------------------------------------------------------------- Gallery
local TILE, TILE_GAP_X, TILE_GAP_Y, PER_ROW = 190, 28, 12, 3       -- a tile is TILE wide, TILE + 24 tall

local function BuildGallery()
    local p = Page(L.OPT_LIBRARY, L.OPT_GALLERY)
    local tiles, heads = {}, {}
    local function key() return selected.key end

    -- From the rail it is a library: look, on any alert, and nothing changes. From an alert's
    -- "Browse designs" (selected.picking) it is that alert's own page still: a click picks the
    -- design and goes back.
    local forLabel = Label(p, 200, 106, 13, C.ink, L.OPT_DESIGNS_FOR)
    local forAlert = p.Add(Dropdown(p, 290, 101, 222, alertItems, key, function(k) Options:Select("gallery", k) end))
    local back = p.Add(Button(p, 200, 101, 70, L.OPT_BACK, function() Options:Select("alert", key()) end))
    local pickLabel = Label(p, 282, 106, 13, C.ink, L.OPT_PICK_DESIGN)
    -- a menu per category of design (Styles.CATEGORIES); the one in use is underlined
    local era, eraFor, tabs = Styles.CATEGORIES[1], nil, {}
    for i, e in ipairs(Styles.CATEGORIES) do
        local tab = p.Add(Button(p, 522 + (i - 1) * 77, 101, 73, L["OPT_CAT_" .. e], function() era = e; p.Refresh() end))
        local line = tab:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(C.ember[1], C.ember[2], C.ember[3], 1)
        line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0); line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(2)
        tabs[e] = line
    end
    local sf, child = Scroller(p, 200, 148, 626, 395)

    local function tile(style)
        local t = sf.Wheel(CreateFrame("Button", nil, child))
        t:SetSize(TILE, TILE + 24)
        local wellFrame = CreateFrame("Frame", nil, t)
        At(wellFrame, t, 0, 0, TILE, TILE)
        Fill(wellFrame, C.well)
        t.edge = Border(wellFrame, C.rule)
        t.ground = t:CreateTexture(nil, "BACKGROUND")
        At(t.ground, t, 0, TILE, TILE, 24)
        local text = Text(t, 12, C.ink)
        text:SetPoint("TOPLEFT", t, "TOPLEFT", 5, -(TILE + 5)); text:SetPoint("RIGHT", t, "RIGHT", -5, 0)
        text:SetWordWrap(false)
        text:SetText(style.label or style.key)
        t.style = style
        t.stage = Stage(wellFrame, 1, 1, TILE - 2, TILE - 2)      -- inside the border, which it would cover
        t.preview = ns.Alerts:Preview(key(), t.stage.world, style.key)
        t.preview:SetPoint("CENTER", t.stage.world, "CENTER", 0, 0)
        t:SetScript("OnEnter", function() if not t.current then t.edge(C.secondary) end end)
        t:SetScript("OnLeave", function() p.Mark() end)
        t:SetScript("OnClick", function()
            if not selected.picking then return end
            local opt = ns.DB:Alert(key())
            opt.style = style.key
            -- a plain shape is nothing without its icon: turn it on with the design
            if style.family == "shape" and style.key ~= "vignette" then opt.showIcon = true end
            ns.Alerts:Apply(key()); ns.Engine:Refresh()
            p.Mark()
            Options:Select("alert", key())
        end)
        return t
    end

    -- The border and label ground of the alert's current design.
    function p.Mark()
        local current = Styles.Resolve(ns.DB:Alert(key()).style)
        for styleKey, t in pairs(tiles) do
            t.current = styleKey == current
            t.edge(t.current and C.ember or C.rule)
            local c = t.current and C.emberGround or C.body
            t.ground:SetColorTexture(c[1], c[2], c[3], 1)
        end
    end

    local refreshControls, shownFor = p.Refresh, nil
    function p.Refresh()
        refreshControls()
        if not ns.DB:Alert(key()) then return end
        local picking, d = selected.picking == true, Data.BY_KEY[key()]
        forLabel:SetShown(not picking); forAlert:SetShown(not picking)
        back:SetShown(picking); pickLabel:SetShown(picking)
        p.kicker:SetText(picking and (L["GROUP_" .. d.group] .. "  /  " .. L.OPT_ALERT):upper() or L.OPT_LIBRARY)
        p.title:SetText(picking and ns.Alerts:Name(d.key) or L.OPT_GALLERY)
        if eraFor ~= key() then              -- a newly chosen alert opens on the menu its design is in
            eraFor = key()
            era = Styles.Get(Styles.Resolve(ns.DB:Alert(key()).style)).category
        end
        for e, line in pairs(tabs) do line:SetShown(e == era) end
        if shownFor ~= key() .. era then     -- lay the tiles out for this alert and menu
            shownFor = key() .. era
            for _, t in pairs(tiles) do t:Hide() end
            for _, h in pairs(heads) do h:Hide() end
            local y, n, family = 0, 0, nil
            local pitchX, pitchY = TILE + TILE_GAP_X, TILE + 24 + TILE_GAP_Y
            for _, style in ipairs(Styles.List(key(), era)) do
                -- game pieces: a heading per class. Art made for one alert each: this alert's
                -- own first, under its own heading, then the rest.
                local made = style.alert and (style.alert == key() and "OWN" or "OTHERS")
                local section = made or style.class or style.family
                if section ~= family then
                    if family then y = y + 24 + pitchY * math.ceil(n / PER_ROW) end
                    family, n = section, 0
                    -- a heading for whatever family the catalog has, known here or not
                    heads[family] = heads[family] or Heading(child, 0, 0, 626,
                        rawget(L, (made and "OPT_MADE_" or style.class and "CLASS_" or "OPT_FAMILY_") .. family) or family)
                    At(heads[family], child, 0, y, 626, 18):Show()
                end
                local t = tiles[style.key] or tile(style)
                tiles[style.key] = t
                ns.Alerts:Retarget(t.preview, key())
                At(t, child, pitchX * (n % PER_ROW), y + 22 + pitchY * math.floor(n / PER_ROW)):Show()
                n = n + 1
            end
            child.h = y + 24 + pitchY * math.ceil(n / PER_ROW)
            sf.pos = 0
            sf.Sync()
        end
        -- each design as the alert would draw it now (its spread), at the size it is drawn
        local spread = ns.DB:Alert(key()).spread
        for _, t in pairs(tiles) do
            if t:IsShown() then t.stage.Fit(t.preview, t.style, spread, 1) end
        end
        p.Mark()
    end
    return p
end

---------------------------------------------------------------- Macros
-- Used only where the client can't measure the text: a guess at 80 characters a line.
local function visualLines(body)
    local n = 0
    for line in body:gmatch("[^\n]+") do n = n + math.ceil(#line / 80) end
    return n
end

local function BuildMacros()
    local p = Page(L.OPT_LIBRARY, L.OPT_MACROS)
    local M = ns.Macros
    p.Add(KnownOnly(p, 200, 98, 280))
    -- tabs: every macro, or one spec's; opens on the spec the character has
    local spec, tabs = ns.Detect.Spec(), {}
    for i, key in ipairs({ "all", "arms", "fury", "prot" }) do
        local mine = key ~= "all" and key or nil
        local tab = p.Add(Button(p, 496 + (i - 1) * 86, 98, 80, key == "all" and L.MACRO_ALL or L["PRESET_" .. key],
            function() spec = mine; p.Refresh() end))
        local line = tab:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(C.ember[1], C.ember[2], C.ember[3], 1)
        line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0); line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(2)
        tabs[key] = line
    end
    local none = Label(p, 200, 140, 13, C.secondary, L.MACRO_NONE, 624)
    local sf, child = Scroller(p, 200, 140, 624, 403)
    local rows, told = {}, {}       -- told: what the last click on a macro's Create said, until the page closes
    local measure = Text(p, 12, C.ink)              -- the macro text, wrapped as the box wraps it
    measure:SetWidth(588); measure:SetWordWrap(true); measure:Hide()
    -- the page follows the bags, the macro list and the end of a fight while it is open
    local watch = CreateFrame("Frame", nil, p)
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "UPDATE_MACROS", "PLAYER_REGEN_ENABLED" }) do
        pcall(watch.RegisterEvent, watch, event)
    end
    watch:SetScript("OnEvent", function() if p:IsVisible() then p.Refresh() end end)
    p:SetScript("OnHide", function() told = {} end)

    local function row(m)
        local r = sf.Wheel(CreateFrame("Frame", nil, child))
        Rule(r, 0, 0, 624)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18); r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -10)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        Label(r, 32, 10, 15, C.ink, M.Name(m), nil, true)
        Label(r, 8, 34, 13, C.secondary, L["MACRO_" .. m.key], 608)
        local box = sf.Wheel(CreateFrame("EditBox", nil, r))
        Fill(box, C.well); Border(box, C.rule)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        SetFont(box, 12)
        box:SetTextColor(C.ink[1], C.ink[2], C.ink[3])
        box:SetTextInsets(10, 10, 7, 7)
        -- read-only: typing puts the text back; it can still be selected and copied
        box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(r.body) end end)
        box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        r.box = box
        r.note = Label(r, 8, 0, 13, C.ink, "", 608)
        r.create = Button(r, 540, 10, 76, L.MACRO_CREATE, function()
            local ok, err = M.Create(m.key)       -- eligibility is checked again here, at the click
            r.created = r.created or ok
            told[m.key] = ok and L.OPT_INFO .. " " .. L.MACRO_ADDED:format(M.Name(m)) or L.OPT_ERROR .. " " .. L[err]
            p.Refresh()
        end)
        return r
    end

    local refreshControls = p.Refresh
    function p.Refresh()
        refreshControls()
        for _, r in pairs(rows) do r:Hide() end
        local y = 0
        for key, line in pairs(tabs) do line:SetShown(key == (spec or "all")) end
        for _, m in ipairs(M.Available(ns.Detect.IsKnown, spec, not ns.DB:Profile().knownOnly)) do
            local r = rows[m.key] or row(m)
            rows[m.key] = r
            local body, why = M.Body(m)           -- the same text Create writes
            local exists = M.Exists(m)
            -- a spell not learned yet: named under the text, the icon greyed. Create stays on;
            -- the macro works from the day the spell is learned.
            local missing = M.Missing(m, ns.Detect.IsKnown)
            for i, key in ipairs(missing) do missing[i] = M.SpellName(key) end
            r.icon:SetTexture(U.SpellTexture(M.IconSpell(m, ns.Detect.IsKnown)))
            r.icon:SetDesaturated(#missing > 0)
            r.icon:SetAlpha(#missing > 0 and 0.45 or 1)
            r.body = body
            if r.box:GetText() ~= body then r.box:SetText(body) end     -- keeps a selection being copied
            measure:SetText(body)
            local textH = measure:GetStringHeight()
            local boxH = type(textH) == "number" and textH > 0 and math.ceil(textH) + 16 or 17 + 15 * visualLines(body)
            At(r.box, r, 8, 58, 608, boxH)
            r.create.text:SetText(not exists and L.MACRO_CREATE or r.created and L.MACRO_CREATED or L.MACRO_EXISTS)
            r.create.Able(not exists and not why)
            -- one line under the text: what the last click did, else why Create is off and
            -- which spells are still to learn
            local said = told[m.key] or why and L[why] or exists and not r.created and L.ERR_MACRO_EXISTS or ""
            if not told[m.key] and #missing > 0 then
                said = (said ~= "" and said .. "  " or "") .. L.MACRO_UNLEARNED:format(table.concat(missing, ", "))
            end
            r.note:SetText(said)
            At(r.note, r, 8, 62 + boxH)
            local h = 79 + boxH + (said ~= "" and 21 or 0)
            At(r, child, 0, y, 624, h):Show()
            y = y + h
        end
        none:SetShown(y == 0)
        child.h = y
        sf.Sync()
    end
    return p
end

---------------------------------------------------------------- Raid ready
-- The raid-ready check's settings (Ready.lua): when it looks, what it looks for, and what it
-- finds on you right now.
local READY_TINT = { ok = "ink", low = "ember", missing = "ember", unknown = "quiet", off = "quiet" }

local function BuildReady()
    local p = Page(L.OPT_SETTINGS, L.OPT_READY)
    local Ready = ns.Ready
    local function opt() return ns.DB:Profile().ready end
    -- a warning that stands follows the settings too
    local function set(name) return function(v) opt()[name] = v; p.Refresh(); Ready:Changed() end end
    local function flag(name)
        return function() return opt()[name] end, set(name)
    end
    -- greyed while the box it belongs to is unticked
    local function under(control, name)
        local refresh = control.Refresh
        function control.Refresh() refresh(); control.Able(opt()[name] == true) end
        return p.Add(control)
    end
    Label(p, 200, 94, 12, C.secondary, L.READY_HELP, 640)

    Heading(p, 200, 136, 640, L.READY_WHEN)
    p.Add(Check(p, 200, 158, 300, L.READY_ENABLE, flag("enabled")))
    under(Check(p, 200, 188, 300, L.READY_PARTY, flag("party")), "enabled")
    p.Add(Slider(p, 520, 155, 300, L.READY_MINUTES, 1, 10, 1, L.READY_MINUTES_FMT,
        function() return opt().minutes end, set("minutes")))

    Heading(p, 200, 228, 640, L.READY_WHAT)
    p.Add(Check(p, 200, 250, 150, L.READY_KIND_flask, flag("flask")))
    p.Add(Check(p, 200, 280, 150, L.READY_KIND_food, flag("food")))
    p.Add(Check(p, 520, 250, 110, L.READY_KIND_elixir, flag("elixir")))
    Label(p, 640, 256, 12, C.secondary, L.READY_WANT)
    under(Dropdown(p, 716, 250, 60, function()
            local items = {}
            for n = 1, 3 do items[n] = { key = n, label = tostring(n) } end
            return items
        end, function() return opt().elixirs end, set("elixirs")), "elixir")
    p.Add(Check(p, 520, 280, 150, L.READY_KIND_weapon, flag("weapon")))
    under(Check(p, 680, 280, 160, L.READY_MAIN_HAND, flag("mainHand")), "weapon")
    Label(p, 200, 312, 12, C.secondary, L.READY_ELIXIR_HELP .. " " .. L.READY_MAIN_HAND_HELP, 640)

    -- what the check finds now: a line per thing it looks at, two for two weapons
    Heading(p, 200, 378, 640, L.READY_NOW)
    local lines = {}
    for i = 1, 5 do lines[i] = Label(p, 200, 382 + i * 20, 13, C.ink, "", 300) end
    local now = p.Add({ Refresh = function()
        local rows, n = Ready.Check(), 0
        local function say(text, state)
            n = n + 1
            if not lines[n] then return end
            local c = C[READY_TINT[state]]
            lines[n]:SetText(text); lines[n]:SetTextColor(c[1], c[2], c[3])
        end
        for _, kind in ipairs(Ready.KINDS) do
            if not opt()[kind] then say(L.READY_OFF:format(L["READY_KIND_" .. kind]), "off") end
            for _, row in ipairs(rows) do
                if row.kind == kind then say(Ready.Text(row), row.state) end
            end
        end
        for i = n + 1, #lines do lines[i]:SetText("") end
    end })
    p.Add(Button(p, 520, 400, 120, L.READY_CHECK_NOW, function() Ready:Run(true) end))
    p.Add(Button(p, 648, 400, 120, L.READY_TEST, function() Ready:Test() end))
    Label(p, 520, 434, 12, C.secondary, L.READY_TEST_HELP, 320)
    -- a drink, a meal, a stone, another weapon, the end of a fight: the lines follow; and once a
    -- second anyway, since the times move with nothing else happening. Not in a fight: buffs
    -- change all the time there and the game hides them anyway.
    local watch = CreateFrame("Frame", nil, p)
    for _, event in ipairs({ "UNIT_AURA", "UNIT_INVENTORY_CHANGED" }) do ns.U.Listen(watch, event, "player") end
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "WEAPON_ENCHANT_CHANGED", "PLAYER_REGEN_ENABLED" }) do
        ns.U.Listen(watch, event)
    end
    local function look() if p:IsVisible() and not inCombat() then now.Refresh() end end
    local nextLook = 0
    watch:SetScript("OnEvent", look)
    watch:SetScript("OnUpdate", function()
        if GetTime() < nextLook then return end
        nextLook = GetTime() + 1
        look()
    end)
    return p
end

---------------------------------------------------------------- Consumables
-- Shift-click on an item's name: into the auction house search box when that is open,
-- otherwise as a link into the chat line, the way the game's own items do it.
local function linkItem(id)
    if not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    local name, link = U.Call(GetItemInfo, id)
    if link and U.Call(ChatEdit_InsertLink, link) then return end
    if name and BrowseName and BrowseName:IsVisible() then BrowseName:SetText(name) end
end

local function itemTip(owner, id, spell)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if spell then pcall(GameTooltip.SetSpellByID, GameTooltip, spell) else pcall(GameTooltip.SetItemByID, GameTooltip, id) end
    GameTooltip:Show()
end

-- Consumables and Enchanting: one look. Damage / Tank tabs, then sections best first, one line
-- a row (icon, name, what it gives, how many are in your bags or the skill it needs); a click
-- opens the recipe under it, shift-click links the item.
local libRole      -- shared by both pages; opens on tank for a Protection warrior

local function source(entry)
    local parts = {}
    if entry.prof then parts[1] = L["PROF_" .. entry.prof] .. (entry.skill and (" (" .. entry.skill .. ")") or "") end
    if entry.extra then parts[#parts + 1] = entry.extra end
    if entry.from then parts[#parts + 1] = entry.from end
    return table.concat(parts, ", ")
end

-- The rows of a library list (Consumables, Enchanting, Trinkets): one line each, and a click
-- opens the row's source and materials under it. list is the page's own: { p = the page,
-- sf, child = its scroller, rows = the rows made so far, open = the entries that are open,
-- view = the height of the scrolled area }.

-- One material of a recipe: "2x Gromsblood", with its own tooltip and shift-click
local function libMat(list, r, i)
    local m = list.sf.Wheel(CreateFrame("Button", nil, r))
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(16, 16); m.icon:SetPoint("LEFT", m, "LEFT", 0, 0)
    m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    m.text = Text(m, 12, C.ink); m.text:SetPoint("LEFT", m, "LEFT", 20, 0)
    m:SetScript("OnEnter", function() m.text:SetTextColor(C.secondary[1], C.secondary[2], C.secondary[3]); itemTip(m, m.itemID) end)
    m:SetScript("OnLeave", function()
        m.text:SetTextColor(C.ink[1], C.ink[2], C.ink[3])
        if GameTooltip then GameTooltip:Hide() end
    end)
    m:SetScript("OnClick", function() linkItem(m.itemID) end)
    r.mats[i] = m
    return m
end

local function libRow(list, i)
    local sf, open = list.sf, list.open
    local r = sf.Wheel(CreateFrame("Button", nil, list.child))
    r.mats = {}
    local fill = Fill(r, C.body)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20); r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -4)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local function cell(x, w, size, c)
        local fs = Text(r, size, c)
        fs:SetPoint("LEFT", r, "TOPLEFT", x, -14)
        fs:SetWidth(w); fs:SetWordWrap(false)
        return fs
    end
    r.name = cell(32, 226, 13, C.ink)
    r.note = cell(266, 244, 13, C.secondary)
    r.right = cell(518, 78, 12, C.ink); r.right:SetJustifyH("RIGHT")
    r.arrow = cell(606, 14, 12, C.secondary)
    r.source = Label(r, 32, 32, 12, C.secondary, "", 580)
    r.needs = Label(r, 32, 0, 12, C.secondary, L.CONS_MATS)
    r:SetScript("OnEnter", function()
        fill:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], 1)
        itemTip(r, r.itemID, r.spell)
    end)
    r:SetScript("OnLeave", function()
        fill:SetColorTexture(C.body[1], C.body[2], C.body[3], 1)
        if GameTooltip then GameTooltip:Hide() end
    end)
    r:SetScript("OnClick", function()
        if IsShiftKeyDown and IsShiftKeyDown() then
            if r.itemID then linkItem(r.itemID) end
        elseif r.more then
            open[r.key] = not open[r.key] or nil
            list.p.Refresh()
            -- an opened recipe near the foot of the list scrolls up into view
            local foot = r.y + (r.rowH or 28)
            if open[r.key] and foot > sf.pos + list.view then sf.pos = math.min(r.y, foot - list.view); sf.Sync() end
        end
    end)
    list.rows[i] = r
    return r
end

-- Fills row r with entry; returns its height.
local function libShow(list, r, entry)
    local D = ns.Detect
    r.itemID, r.spell, r.key = entry[1], entry.spell, entry[1] or ("s" .. tostring(entry.spell))
    local count
    if entry.spell then
        local full = U.SpellName(entry.spell)
        r.name:SetText(full and (full:match(" %- (.+)$") or full) or entry.name or "")
        r.icon:SetTexture(U.SpellTexture(entry.spell))
        r.note:SetText(entry.effect or "")
        r.right:SetText(entry.skill and L.CONS_SKILL:format(entry.skill) or "")
    else
        local name, icon
        name, icon, count = D.Item(entry[1])
        r.name:SetText(name or entry[2])
        r.icon:SetTexture(icon)
        r.note:SetText(entry[3])
        r.right:SetText(entry.worn and L.TRINK_WORN:format(entry.worn) or L.CONS_BAGS:format(count or 0))
    end
    local c = (count or 0) > 0 and C.ink or C.secondary
    r.right:SetTextColor(c[1], c[2], c[3])
    local from, mats = source(entry), entry.mats or {}
    r.more = from ~= "" or #mats > 0
    local isOpen = r.more and list.open[r.key]
    r.arrow:SetText(r.more and (isOpen and "-" or "+") or "")
    for _, m in ipairs(r.mats) do m:Hide() end
    r.source:SetShown(isOpen and from ~= "")
    r.needs:SetShown(isOpen and #mats > 0)
    if not isOpen then return 28 end
    r.source:SetText(from)
    local wrapped = from ~= "" and r.source.GetStringHeight and r.source:GetStringHeight()   -- a long source takes two lines
    local y = from == "" and 30 or 36 + (type(wrapped) == "number" and wrapped > 0 and math.ceil(wrapped) or 14)
    -- the materials, in a line (more when it is long)
    At(r.needs, r, 32, y + 3)
    local x, line = 80, 0
    for i, need in ipairs(mats) do
        local m = r.mats[i] or libMat(list, r, i)
        m.itemID = need[1]
        local name, icon = D.Item(need[1])
        local label = need[2] .. "x " .. (name or need[3])
        m.text:SetText(label)
        m.icon:SetTexture(icon)
        local w = (m.text.GetStringWidth and m.text:GetStringWidth() or #label * 6.5) + 24
        if x + w > 610 and x > 80 then x, line = 80, line + 1 end
        At(m, r, x, y + line * 20, w, 18):Show()
        x = x + w + 14         -- a clear gap: where one material ends and the next begins
    end
    return #mats > 0 and (y + 24 + line * 20) or (y + 2)
end

local function BuildLibraryList(title, enchanting)
    local p = Page(L.OPT_LIBRARY, title)
    local D, Cons = ns.Detect, ns.Consumables
    libRole = libRole or (D.Spec() == "prot" and "tank" or "dps")
    local showAll, open, shownRole = false, {}, nil
    local sf, child = Scroller(p, 200, 140, 624, 380)
    Label(p, 200, 530, 12, C.secondary, enchanting and L.ENCH_HINT or L.CONS_HINT, 640)

    local tabs = {}
    for i, key in ipairs(Cons.ROLES) do
        local tab = p.Add(Button(p, 200 + (i - 1) * 102, 100, 98, L["CONS_ROLE_" .. key], function()
            libRole = key; sf.pos = 0; p.Refresh()
        end))
        local stance = tab:CreateTexture(nil, "ARTWORK")       -- Berserker Stance for damage, Defensive for tank
        stance:SetSize(16, 16); stance:SetPoint("LEFT", tab, "LEFT", 8, 0)
        stance:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        stance:SetTexture(U.SpellTexture(key == "tank" and 71 or 2458))
        tab.text:ClearAllPoints(); tab.text:SetPoint("CENTER", tab, "CENTER", 10, 0)
        local line = tab:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(C.ember[1], C.ember[2], C.ember[3], 1)
        line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0); line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(2)
        tabs[key] = line
    end
    if not enchanting then
        p.Add(Check(p, 416, 100, 140, L.CONS_ALL, function() return showAll end,
            function(v) showAll = v; sf.pos = 0; p.Refresh() end))
    end
    -- what is listed: only what the game has now, or also what later content brings (one choice
    -- for both pages)
    Label(p, 570, 106, 12, C.secondary, L.CONS_PATCH)
    p.Add(Dropdown(p, 640, 100, 200, function()
            local items = {}
            for _, k in ipairs(Cons.PATCHES) do items[#items + 1] = { key = k, label = L["CONS_PATCH_" .. k] } end
            return items
        end, function() return Cons.Patch(ns.DB:Profile().consPatch) end,
        function(v) ns.DB:Profile().consPatch = v; sf.pos = 0; p.Refresh() end))

    local heads, rows = {}, {}
    local stack = Label(child, 0, 0, 12, C.secondary, L.CONS_STACK_forever, 620)
    local more = Label(child, 0, 0, 12, C.secondary, "", 620)
    -- names and icons arrive from the game a moment after they are first asked for
    local watch = CreateFrame("Frame", nil, p)
    for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "BAG_UPDATE_DELAYED" }) do pcall(watch.RegisterEvent, watch, event) end
    watch:SetScript("OnEvent", function() if p:IsVisible() then p.Refresh() end end)

    local list = { p = p, sf = sf, child = child, rows = rows, open = open, view = 380 }

    local refreshControls = p.Refresh
    function p.Refresh()
        refreshControls()
        for key, line in pairs(tabs) do line:SetShown(key == libRole) end
        if shownRole ~= libRole then sf.pos, shownRole = 0, libRole end     -- the other page may have changed it
        for _, h in pairs(heads) do h:Hide() end
        for _, r in ipairs(rows) do r:Hide() end
        stack:Hide(); more:Hide()
        local patch = ns.DB:Profile().consPatch
        local sections = enchanting and Cons.Enchants(libRole, patch) or Cons.List(libRole, patch, showAll)
        local y, n, hidden = 0, 0, 0
        for _, section in ipairs(sections) do
            hidden = hidden + (section[3] or 0)
            if #section[2] > 0 then
                local key = (enchanting and "ENCH_SLOT_" or "CONS_SEC_") .. section[1]
                heads[key] = heads[key] or Heading(child, 0, 0, 624, L[key])
                At(heads[key], child, 0, y + 4, 624, 18):Show()
                y = y + 26
                if section[1] == "elixir" then
                    -- the stacking rule; in a wide font it runs to a second line
                    At(stack, child, 0, y):Show()
                    y = y + math.max(20, math.ceil((stack.GetStringHeight and stack:GetStringHeight() or 0) + 6))
                end
                for _, entry in ipairs(section[2]) do
                    n = n + 1
                    local r = rows[n] or libRow(list, n)
                    local h = libShow(list, r, entry)
                    At(r, child, 0, y, 624, h):Show()
                    r.y, r.rowH = y, h
                    y = y + h + 2
                end
                y = y + 6
            end
        end
        if hidden > 0 then
            more:SetText(L.CONS_MORE:format(hidden))
            At(more, child, 0, y + 2):Show()
            y = y + 22
        end
        child.h = y + 8
        sf.Sync()
    end
    return p
end

local function BuildConsumables() return BuildLibraryList(L.OPT_CONSUMABLES, false) end
local function BuildEnchanting() return BuildLibraryList(L.OPT_ENCHANTING, true) end

---------------------------------------------------------------- Trinkets
-- The same look as Consumables and Enchanting: a tab for each spec (it opens on the
-- character's own), then the lists, most worn first. A row: icon, name, what it gives and how
-- many of the top 100 on Warcraft Logs wear it, bright when you have it; a click opens where
-- it comes from.
local TRINKET_TAB = { arms = 12294, fury = 23881, prot = 23922 }       -- Mortal Strike, Bloodthirst, Shield Slam

local function BuildTrinkets()
    local p = Page(L.OPT_LIBRARY, L.OPT_TRINKETS)
    local T = ns.Trinkets
    -- the tab follows the character: a respec moves it, a tab picked by hand stays until then
    local played = ns.Detect.Spec()
    local spec = played or "fury"
    local sf, child = Scroller(p, 200, 174, 624, 346)
    local sample = Label(p, 200, 136, 12, C.secondary, "", 624)
    Label(p, 200, 530, 12, C.secondary, L.TRINK_HINT, 640)

    local tabs = {}
    for i, key in ipairs(T.SPECS) do
        local tab = p.Add(Button(p, 200 + (i - 1) * 116, 100, 112, L["PRESET_" .. key], function()
            spec = key; sf.pos = 0; p.Refresh()
        end))
        local icon = tab:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16); icon:SetPoint("LEFT", tab, "LEFT", 8, 0)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetTexture(U.SpellTexture(TRINKET_TAB[key]))
        tab.text:ClearAllPoints(); tab.text:SetPoint("CENTER", tab, "CENTER", 10, 0)
        local line = tab:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(C.ember[1], C.ember[2], C.ember[3], 1)
        line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0); line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(2)
        tabs[key] = line
    end

    local heads, rows, open = {}, {}, {}
    -- a line under a list's heading that says what its numbers are
    local notes = { undead = Label(child, 0, 0, 12, C.secondary, L.TRINK_UNDEAD, 620),
                    survive = Label(child, 0, 0, 12, C.secondary, L.TRINK_NOTE_prot, 620) }
    -- names and icons arrive from the game a moment after they are first asked for; a
    -- trinket that is looted or put on turns bright
    local watch = CreateFrame("Frame", nil, p)
    for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED" }) do
        pcall(watch.RegisterEvent, watch, event)
    end
    watch:SetScript("OnEvent", function() if p:IsVisible() then p.Refresh() end end)
    local list = { p = p, sf = sf, child = child, rows = rows, open = open, view = 346 }

    local refreshControls = p.Refresh
    function p.Refresh()
        refreshControls()
        local now = ns.Detect.Spec()
        if now and now ~= played then played, spec, sf.pos = now, now, 0 end
        for key, line in pairs(tabs) do line:SetShown(key == spec) end
        sample:SetText(L.TRINK_SAMPLE:format(L["PRESET_" .. spec], T.READ_TEXT))
        for _, h in pairs(heads) do h:Hide() end
        for _, r in ipairs(rows) do r:Hide() end
        for _, note in pairs(notes) do note:Hide() end
        local y, n = 0, 0
        for _, section in ipairs(T.List(spec)) do
            local key = section[1]
            heads[key] = heads[key] or Heading(child, 0, 0, 624, L["TRINK_SEC_" .. key])
            At(heads[key], child, 0, y + 4, 624, 18):Show()
            y = y + 26
            if notes[key] then At(notes[key], child, 0, y):Show(); y = y + 20 end
            for _, entry in ipairs(section[2]) do
                n = n + 1
                local r = rows[n] or libRow(list, n)
                local h = libShow(list, r, entry)
                At(r, child, 0, y, 624, h):Show()
                r.y, r.rowH = y, h
                y = y + h + 2
            end
            y = y + 6
        end
        child.h = y + 8
        sf.Sync()
    end
    return p
end

---------------------------------------------------------------- Profiles
local function BuildProfiles()
    local p = Page(L.OPT_LIBRARY, L.OPT_PROFILES)
    local DB = ns.DB
    local target      -- the profile New/Copy/Rename/Delete/Export work on; never switched to by itself
    local preset = DB.FIRST_PRESET
    local function names()
        local items = {}
        for _, name in ipairs(DB:List()) do items[#items + 1] = { key = name, label = name } end
        return items
    end
    local function presets()
        local items = {}
        for _, key in ipairs(DB.PRESETS) do items[#items + 1] = { key = key, label = L["PRESET_" .. key] } end
        return items
    end
    local function orNone()
        local items = names()
        table.insert(items, 1, { key = "", label = L.OPT_PROFILE_NONE })
        return items
    end
    local function trimmed(name) return name:match("^%s*(.-)%s*$") end
    -- runs a profile change and reports it; nothing is changed in combat
    local function run(fn, ...)
        if inCombat() then p.Say(L.ERR_IN_COMBAT, true) return false end
        local ok, err = fn(DB, ...)
        if ok == false then p.Say(L[err], true) return false end
        p.Say(L.OPT_PROFILE_DONE)
        return true
    end

    -- the status line and Reset stay in place; everything else scrolls (y from the top of f)
    local sf, f = Scroller(p, 200, 106, 624, 330)
    Heading(f, 0, 0, 624, L.OPT_PROFILE_CURRENT)
    Label(f, 0, 31, 13, C.ink, L.OPT_PROFILE_USE)
    p.Add(Dropdown(f, 144, 26, 292, names, function() return DB:Current() end,
        function(name) run(DB.Use, name) end))
    Label(f, 0, 58, 12, C.secondary, L.OPT_PROFILE_USE_HELP, 624)

    Heading(f, 0, 88, 624, L.OPT_PROFILE_MANAGE)
    Label(f, 0, 119, 13, C.ink, L.OPT_PROFILE_TARGET)
    p.Add(Dropdown(f, 144, 114, 292, names, function() return target end,
        function(name) target = name; p.Refresh() end))
    Label(f, 0, 153, 13, C.ink, L.OPT_PROFILE_NAME)
    local input = Input(f, 144, 148, 292)
    local function typed() return input:GetText() or "" end
    Label(f, 0, 187, 13, C.ink, L.OPT_PROFILE_START)
    p.Add(Dropdown(f, 144, 182, 200, presets, function() return preset end,
        function(key) preset = key; p.Refresh() end))
    p.Add(Button(f, 352, 182, 190, L.OPT_PROFILE_APPLY, function()
        local key = preset
        Confirm(L.OPT_PROFILE_APPLY_ASK:format(DB:Current(), L["PRESET_" .. key]), L.OPT_PROFILE_APPLY,
            function() run(DB.ApplyPreset, key) end)
    end))

    p.Add(Button(f, 0, 220, 72, L.OPT_PROFILE_NEW, function()
        local name = typed()
        if run(DB.Create, name, nil, preset) then target = trimmed(name); p.Refresh() end
    end))
    p.Add(Button(f, 80, 220, 100, L.OPT_PROFILE_COPY, function()
        local name = typed()
        if run(DB.Create, name, target) then target = trimmed(name); p.Refresh() end
    end))
    p.Add(Button(f, 188, 220, 86, L.OPT_PROFILE_RENAME, function()
        local name = typed()
        if run(DB.Rename, target, name) then target = trimmed(name); p.Refresh() end
    end))
    p.Add(Button(f, 282, 220, 74, L.OPT_PROFILE_DELETE, function()
        if target == DB:Current() then p.Say(L.ERR_PROFILE_IN_USE, true) return end
        local name = target
        Confirm(L.OPT_PROFILE_DELETE_ASK:format(name), L.OPT_PROFILE_DELETE, function()
            if run(DB.Delete, name) then target = DB:Current(); p.Refresh() end
        end)
    end))
    Label(f, 0, 256, 12, C.secondary, L.OPT_PROFILE_MANAGE_HELP, 624)

    -- a profile for each talent tree, for this character
    Heading(f, 0, 302, 624, L.OPT_PROFILE_SPEC)
    for i, spec in ipairs({ "arms", "fury", "prot" }) do
        local y = 296 + i * 32
        Label(f, 0, y + 5, 13, C.ink, L["PRESET_" .. spec])
        p.Add(Dropdown(f, 144, y, 292, orNone, function() return DB:SpecProfile(spec) or "" end,
            function(name) DB:SetSpecProfile(spec, name ~= "" and name or nil); p.Refresh() end))
    end
    Label(f, 0, 426, 12, C.secondary, L.OPT_PROFILE_SPEC_HELP, 624)

    -- as text: the upper box is read-only (select and copy), the lower one takes a paste
    Heading(f, 0, 472, 624, L.OPT_PROFILE_SHARE)
    local out, paste, text = Input(f, 88, 498, 536), Input(f, 88, 530, 536), ""
    out:SetMaxLetters(0); paste:SetMaxLetters(0)
    out:SetScript("OnTextChanged", function(self, user) if user then self:SetText(text) end end)
    out:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    p.Add(Button(f, 0, 498, 80, L.OPT_PROFILE_EXPORT, function()
        local made, err = DB:Export(target)
        text = made or ""
        out:SetText(text)
        out:SetCursorPosition(0)
        if not made then p.Say(L[err], true) return end
        -- Discord sends a longer message as a file
        p.Say((#text > 2000 and L.OPT_PROFILE_EXPORTED_LONG or L.OPT_PROFILE_EXPORTED):format(#text))
    end))
    p.Add(Button(f, 0, 530, 80, L.OPT_PROFILE_IMPORT, function()
        -- The Name box is further up the page, out of sight from here, and may still hold the
        -- name of the last profile made: without a name the profile is called "Imported", and
        -- a name already used gets a number ("Imported 2", "Tank 2"). The page says which.
        local name = trimmed(typed())
        name = DB:FreeName(name ~= "" and name or L.OPT_PROFILE_IMPORTED_NAME)
        if not run(DB.Import, name, paste:GetText()) then return end
        local made = DB:Named(name)
        target = name; paste:SetText(""); p.Refresh()
        p.Say(L.OPT_PROFILE_IMPORTED:format(name))
        -- made, never switched to by itself: asked, as someone handed a text wants to see it.
        -- Answered later, the name may be another profile's by then (renamed, a new one made).
        Confirm(L.OPT_PROFILE_IMPORT_USE_ASK:format(name), L.OPT_PROFILE_IMPORT_USE, function()
            if DB:Named(name) ~= made then p.Say(L.ERR_NO_PROFILE, true) return end
            run(DB.Use, name)
        end)
    end))
    Label(f, 0, 564, 12, C.secondary, L.OPT_PROFILE_SHARE_HELP, 624)
    f.h = 624
    sf.Sync()

    p.statusY = 445
    Rule(p, 200, 499, 640)
    p.Add(Button(p, 200, 511, 158, L.OPT_PROFILE_RESET, function()
        local name = DB:Current()       -- the profile the question names; another in use by then: nothing
        Confirm(L.OPT_RESET_ASK:format(name), L.OPT_RESET, function() if DB:Current() == name then run(DB.Reset) end end)
    end))

    local refreshControls = p.Refresh
    function p.Refresh()
        local exists = false
        for _, name in ipairs(DB:List()) do if name == target then exists = true end end
        if not exists then target = DB:Current() end
        refreshControls()
    end
    return p
end

local BUILD = { general = BuildGeneral, alert = BuildAlert, gallery = BuildGallery, macros = BuildMacros, consumables = BuildConsumables,
                enchanting = BuildEnchanting, trinkets = BuildTrinkets, profiles = BuildProfiles, ready = BuildReady }

----------------------------------------------------------------------
-- The window and its rail
----------------------------------------------------------------------
local function RailRow(parent, x, y, w, label, inset, page, key)
    local b = wheel(CreateFrame("Button", nil, parent), parent)
    At(b, parent, x, y, w, 24)
    b.fill = b:CreateTexture(nil, "BACKGROUND")
    b.fill:SetAllPoints(b)
    b.strip = b:CreateTexture(nil, "ARTWORK")
    b.strip:SetColorTexture(C.ink[1], C.ink[2], C.ink[3], 1)
    b.strip:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0); b.strip:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
    b.strip:SetWidth(3)
    if page == "alert" then     -- its spell or talent icon, set when the list is laid out
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(16, 16)
        b.icon:SetPoint("LEFT", b, "LEFT", 9, 0)
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)      -- without the icon's own border
        inset = 31
    end
    local text = Text(b, 13, C.ink)
    text:SetPoint("LEFT", b, "LEFT", inset, 0)
    text:SetPoint("RIGHT", b, "RIGHT", -2, 0)
    text:SetWordWrap(false)
    text:SetText(label)
    b.name = text
    b.page, b.key = page, key
    function b.Paint(hot)
        -- an alert row is lit on its own page only; Gallery keeps its own row lit
        local at = selected.picking and "alert" or selected.page     -- picking a design: still on the alert
        local on = at == page and (page ~= "alert" or selected.key == key)
        b.strip:SetShown(on)
        local c = on and C.ember or hot and C.hover or C.well
        b.fill:SetColorTexture(c[1], c[2], c[3], 1)
    end
    b:SetScript("OnEnter", function() b.Paint(true) end)
    b:SetScript("OnLeave", function() b.Paint(false) end)
    b:SetScript("OnClick", function() Options:Select(page, key or selected.key) end)
    railRows[#railRows + 1] = b
    return b
end

local railScroll, railChild, railItems, railHeads = nil, nil, {}, {}

-- Lists the alerts group by group: all of them, those for spells the character hasn't learned
-- greyed, or with "Only spells I know" just its own. Returns the first one.
local function layoutRail()
    local y, first = 0, nil
    for _, group in ipairs(Data.GROUPS) do
        local head = railHeads[group]
        local any = false
        for _, def in ipairs(Data.ALERTS) do
            if def.group == group then
                local row = railItems[def.key]
                local show = listed(def)
                row:SetShown(show)
                if show then
                    local has = known(def)
                    local c = has and C.ink or C.quiet
                    row.name:SetTextColor(c[1], c[2], c[3])
                    row.icon:SetTexture(ns.Alerts:Icon(def.key))
                    row.icon:SetDesaturated(not has)
                    row.icon:SetAlpha(has and 1 or 0.45)
                    if not any then any = true; At(head, railChild, 8, y + 5); y = y + 22 end
                    At(row, railChild, 0, y, 159, 24)
                    y = y + 24
                    first = first or def.key
                end
            end
        end
        head:SetShown(any)
    end
    railChild.h = y
    railScroll.Sync()
    return first
end

local function savePosition()
    local x, y = win:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if not (x and cx) then return end
    local w = ns.DB:Profile().window
    local s = w.scale or 1          -- stored in screen units, so it holds at any window size
    w.x, w.y = math.floor(x * s - cx + 0.5), math.floor(y * s - cy + 0.5)
end

local function restorePosition()
    local w = ns.DB:Profile().window
    local s = w.scale or 1
    win:ClearAllPoints()
    win:SetPoint("CENTER", UIParent, "CENTER", (w.x or 0) / s, (w.y or 0) / s)
end

-- The window's size, fonts and place, from the profile.
function applyWindow()
    win:SetScale(ns.DB:Profile().window.scale or 1)
    for _, f in ipairs(lettered) do f[1]:SetFont(fontFile(f[3]), f[2], "") end
    restorePosition()
end

local function BuildWindow()
    win = CreateFrame("Frame", "RagebornOptions", UIParent)
    win:SetSize(W, H)
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:Hide()
    Fill(win, C.body); Border(win, C.rule)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "RagebornOptions" end   -- Escape closes it
    win:SetScript("OnHide", function() if popup then popup:Hide() end end)

    local bar = CreateFrame("Frame", nil, win)
    At(bar, win, 1, 1, W - 2, 39)
    local red = Fill(bar, C.bar)
    if CreateColor then     -- darker at the foot, where the client can shade a texture
        pcall(red.SetGradient, red, "VERTICAL", CreateColor(0.29, 0.06, 0.055, 1), CreateColor(0.48, 0.11, 0.09, 1))
    end
    Rule(win, 1, 40, W - 2)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() win:StartMoving() end)
    bar:SetScript("OnDragStop", function() win:StopMovingOrSizing(); savePosition() end)
    local icon = bar:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\Rageborn\\Media\\icon")
    At(icon, win, 12, 8, 24, 24)
    -- on the bar itself: a child frame draws over anything the window draws
    local name = Label(bar, 45, 9, 18, C.ink, L.ADDON_NAME, nil, true)
    if ns.BETA then         -- a test version says so beside its name
        local tag = Text(bar, 11, C.ink)
        tag:SetPoint("LEFT", name, "RIGHT", 10, -1)
        tag:SetText(L.BETA_TAG .. "  " .. ns.VERSION)
    end
    -- The window's size, here where every page has it. Applied when the slider is let go: a
    -- window resizing under the cursor would drag the slider with it.
    local size = Slider(bar, 640, 4, 150, L.OPT_WIN_SCALE, 70, 130, 10, "%d%%",
        function() return (windowOpt().scale or 1) * 100 end, function(v) windowOpt().scale = v / 100 end)
    size.slider:HookScript("OnMouseUp", function() applyWindow() end)
    win.size = size
    local close = CreateFrame("Button", nil, bar)    -- a child of the bar: as its sibling the bar took the clicks
    At(close, win, 817, 4, 36, 32)
    local x = Text(close, 16, C.ink)
    x:SetPoint("CENTER", close, "CENTER", 0, 0)
    x:SetText("x")
    close:SetScript("OnClick", function() win:Hide() end)

    -- the rail's ground is a texture of the window, not a frame of its own: a frame would
    -- cover the lines and the "LIBRARY" label the window draws there
    local rail = win:CreateTexture(nil, "BACKGROUND", nil, 1)
    rail:SetColorTexture(C.well[1], C.well[2], C.well[3], 1)
    At(rail, win, 1, 41, 178, H - 42)
    local divider = win:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(C.rule[1], C.rule[2], C.rule[3], 1)
    At(divider, win, 179, 41, 1, H - 42)

    RailRow(win, 8, 48, 159, L.OPT_GENERAL, 8, "general")
    RailRow(win, 8, 74, 159, L.OPT_READY, 8, "ready")
    Rule(win, 12, 105, 152)
    win.knownOnly = KnownOnly(win, 16, 106, 151)
    railScroll, railChild = Scroller(win, 8, 134, 159, 254)
    for _, group in ipairs(Data.GROUPS) do
        railHeads[group] = Label(railChild, 8, 0, 11, C.secondary, L["GROUP_" .. group]:upper())
    end
    for _, def in ipairs(Data.ALERTS) do
        railItems[def.key] = RailRow(railChild, 0, 0, 159, ns.Alerts:Name(def.key), 17, "alert", def.key)
    end
    Rule(win, 12, 391, 152)
    Label(win, 16, 397, 11, C.secondary, L.OPT_LIBRARY:upper())
    -- six rows where there is room for five at the old spacing: set as close as the alerts above
    for i, page in ipairs({ "gallery", "macros", "consumables", "enchanting", "trinkets", "profiles" }) do
        RailRow(win, 8, 411 + (i - 1) * 24, 159, L["OPT_" .. page:upper()], 8, page)
    end

    ns.DB:OnChange(function() if win:IsShown() then applyWindow(); Options:Refresh() end end)
end

-- Shows a page; key is the alert it is about (alert page and gallery).
-- picking: the gallery as the alert's own design picker (see BuildGallery).
function Options:Select(page, key, picking)
    if not BUILD[page] then page = "general" end
    selected.picking = page == "gallery" and picking == true
    if page == "alert" or page == "gallery" then
        local def = Data.BY_KEY[key]
        if not (def and listed(def)) then key = layoutRail() end
        if not key then page = "general" end
    end
    selected.page, selected.key = page, key or selected.key
    self:Refresh()
end

function Options:Refresh()
    if not win then return end
    layoutRail()
    local page = selected.page
    pages[page] = pages[page] or BUILD[page]()
    for name, p in pairs(pages) do p:SetShown(name == page) end
    for _, row in ipairs(railRows) do row.Paint(false) end
    win.size.Refresh()
    win.knownOnly.Refresh()
    pages[page].Refresh()
end

-- The window and move mode are never up together: the window would cover the alerts being
-- placed. Opening it ends move mode; move mode closes it and brings it back (Mover).
function Options:Open()
    if ns.Mover and ns.Mover:IsOn() then ns.Mover:Finish("window") end
    if not win then BuildWindow() end
    applyWindow()
    win:Show()
    self:Select(selected.page, selected.key)
end

function Options:IsOpen() return win ~= nil and win:IsShown() end

function Options:Close() if win then win:Hide() end end

function Options:Toggle()
    if win and win:IsShown() then win:Hide() else self:Open() end
end

-- A page in the game's own AddOns settings with one button that opens the window.
function Options:Start()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    pcall(function()
        local panel = CreateFrame("Frame")
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(180, 26)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
        b:SetText(L.OPT_OPEN)
        b:SetScript("OnClick", function() Options:Open() end)
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, L.ADDON_NAME))
    end)
end

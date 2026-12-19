-- lua5.1 tools/ui_mock.lua WIDTHS.lua PAGE [KEY] [STATE]
-- What the settings window draws on one page, as one JSON object a line, for tools/ui_mock.py.
-- Runs the addon's own Options.lua on the tests' fake client (tests/stub.lua, tests/layout.lua),
-- so the picture follows the code: every frame, texture and text where the code puts it.
-- WIDTHS.lua: how wide each letter of the two stand-in fonts is (ui_mock.py writes it).
-- PAGE: general, alert, gallery, picker, ready, macros, consumables, enchanting, trinkets, profiles.
-- STATE: "said" shows a status line, "open" opens the first dropdown, "scrolled" scrolls a list,
-- "tab:alerts|more" on General, "tab:basics|look|glow" on alerts, "library:open", "empty".
-- "wheel" opens the colour wheel from the page's first swatch.
dofile("tests/stub.lua")
local Layout = dofile("tests/layout.lua")
local WIDTHS = dofile(arg[1])
local PAGE, KEY, STATE = arg[2] or "general", arg[3], arg[4] or ""
if KEY == "-" then KEY = nil end

local SW, SH = 1920, 1080
local frames, regions, order = {}, {}, 0

----------------------------------------------------------------------
-- Text: measured with the stand-in fonts' own letter widths
----------------------------------------------------------------------
local function chars(s)     -- UTF-8 letters of s
    local out = {}
    for c in tostring(s):gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = c end
    return out
end
local function code(c)
    local b1, b2, b3 = c:byte(1, 3)
    if b1 < 128 then return b1 end
    if b1 < 224 then return (b1 - 192) * 64 + (b2 - 128) end
    if b1 < 240 then return (b1 - 224) * 4096 + (b2 - 128) * 64 + (b3 - 128) end
    return 63
end
local function width(s, font, size)
    local w, table_ = 0, WIDTHS[font]
    for _, c in ipairs(chars(s)) do w = w + (table_[code(c)] or 0.5) end
    return w * size
end
local function lineHeight(size) return math.floor(size * 1.22 + 0.5) end

-- The lines the text is drawn in: wrapped at max when it may wrap, cut with "..." when not.
local function lines(text, font, size, max, wrap, maxLines)
    local out = {}
    for para in (tostring(text) .. "\n"):gmatch("(.-)\n") do
        if not max or width(para, font, size) <= max then
            out[#out + 1] = para
        elseif not wrap then
            local cut = chars(para)
            while #cut > 1 and width(table.concat(cut) .. "...", font, size) > max do cut[#cut] = nil end
            out[#out + 1] = table.concat(cut) .. "..."
        else
            local line = ""
            for word in para:gmatch("%S+") do
                local try = line == "" and word or line .. " " .. word
                if line ~= "" and width(try, font, size) > max then out[#out + 1] = line; line = word else line = try end
            end
            out[#out + 1] = line
        end
    end
    if maxLines and #out > maxLines then for i = #out, maxLines + 1, -1 do out[i] = nil end end
    return out
end

local function fontOf(file) return tostring(file):upper():find("ARIALN", 1, true) and "text" or "title" end

local function measure(r)
    local text = rawget(r, "said") or ""
    local size, font = rawget(r, "size") or 12, rawget(r, "font") or "text"
    local ls = lines(text, font, size, rawget(r, "wrapW"), rawget(r, "wrap") ~= false, rawget(r, "maxLines"))
    local widest = 0
    for _, l in ipairs(ls) do widest = math.max(widest, width(l, font, size)) end
    r.lines, r.textW = ls, widest
    r.width = rawget(r, "wrapW") or widest
    r.height = math.max(1, #ls) * lineHeight(size)
end

----------------------------------------------------------------------
-- The fake client: frames and what they draw, remembered
----------------------------------------------------------------------
local function region(kind, parent, layer, sub)
    local r = Layout.widget(kind, parent)
    order = order + 1
    r.order, r.layer, r.sub = order, layer or "ARTWORK", sub or 0
    regions[#regions + 1] = r
    function r.SetDrawLayer(self, l, s) self.layer, self.sub = l, s or 0 end
    if kind == "FontString" then
        function r.SetText(self, t) self.said = t == nil and "" or tostring(t); self.calls.SetText = { t }; measure(self) end
        function r.GetText(self) return rawget(self, "said") end
        function r.SetFont(self, file, size) self.font, self.size = fontOf(file), size; measure(self) end
        function r.SetWidth(self, w) self.wrapW = w; measure(self) end
        function r.SetSize(self, w) self.wrapW = w; measure(self) end
        function r.SetWordWrap(self, on) self.wrap = on and true or false; measure(self) end
        function r.SetMaxLines(self, n) self.maxLines = n; measure(self) end
        function r.GetStringWidth(self) return rawget(self, "textW") or 0 end
        function r.GetUnboundedStringWidth(self) return width(rawget(self, "said") or "", rawget(self, "font") or "text", rawget(self, "size") or 12) end
        function r.GetStringHeight(self) return rawget(self, "height") or 0 end
        function r.GetNumLines(self) return #(rawget(self, "lines") or {}) end
        function r.IsTruncated(self)
            local w = rawget(self, "wrapW")
            return w ~= nil and r.GetUnboundedStringWidth(self) > w and rawget(self, "wrap") == false
        end
        measure(r)
    else
        function r.SetColorTexture(self, red, g, b, a) self.paint = { "colour", red, g, b, a or 1 } end
        function r.SetTexture(self, file) self.paint = { "file", file }; return true end
        function r.SetAtlas(self, atlas) self.paint = { "file", "atlas:" .. tostring(atlas) } end
        function r.SetGradient(self, way, from, to) self.gradient = { way, from, to } end
    end
    return r
end

CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
CreateFrame = function(kind, name, parent)
    local w = Layout.widget(kind, parent)
    order = order + 1
    w.order, w.name = order, name
    frames[#frames + 1] = w
    function w.CreateTexture(self, _, layer, _, sub) return region("Texture", self, layer, sub) end
    function w.CreateMaskTexture(self) local m = region("Texture", self); m.mask = true; return m end
    function w.CreateFontString(self, _, layer) return region("FontString", self, layer) end
    function w.SetThumbTexture(self, t) self.thumb = t end
    function w.SetMinMaxValues(self, lo, hi) self.lo, self.hi = lo, hi end
    function w.SetValue(self, v) self.value = v end
    function w.GetValue(self) return rawget(self, "value") end
    function w.SetText(self, t) self.said = tostring(t or ""); self.calls.SetText = { t } end
    function w.GetText(self) return rawget(self, "said") or "" end
    function w.SetFont(self, file, size) self.font, self.size = fontOf(file), size end
    function w.SetStatusBarTexture(self, t) self.barTexture = t end
    -- the colour wheel widget: the client draws the wheel and the brightness bar into these two
    function w.SetColorWheelTexture(self, t) t.paint = { "file", "mock:wheel" } end
    function w.SetColorValueTexture(self, t) self.valueBar = t; t.paint = { "file", "mock:value:1,1,1" } end
    function w.SetColorRGB(self, r, g, b)
        self.calls.SetColorRGB = { r, g, b }
        local bar = rawget(self, "valueBar")
        if bar then bar.paint = { "file", ("mock:value:%g,%g,%g"):format(r, g, b) } end
    end
    if name then _G[name] = w end
    return w
end
InCombatLockdown = function() return false end
UIParent = Stub.widget()
GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget()
UIParent.GetCenter = function() return SW / 2, SH / 2 end
UIParent.GetEffectiveScale = function() return 1 end
UIParent.GetWidth = function() return SW end
UIParent.GetHeight = function() return SH end
StaticPopupDialogs = {}
StaticPopup_Show = function() end
ACCEPT, CANCEL = "Accept", "Cancel"
GetCursorPosition = function() return 0, 0 end
IsMouseButtonDown = function() return false end
-- names and icons: the game's, which this drawing does not have. A spell or an item is drawn as
-- a plain tile coloured by its number.
GetSpellTexture = function(id) return "icon:" .. tostring(id) end
local SPELLS = { [20034] = "Enchant Weapon - Crusader", [23799] = "Enchant Weapon - Strength", [20013] = "Enchant Bracer - Greater Strength" }
GetSpellInfo = function(id) return SPELLS[id] end

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({ "Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "FxList.lua", "Styles.lua",
                     "Sounds.lua", "Engine.lua", "Alerts.lua", "Glow.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Trinkets.lua", "ReadyData.lua", "Ready.lua", "Options.lua" }) do
    Stub.load(f, ns)
end
ns.Say = function() end
-- a level 60 warrior out of combat, with a few things in the bags
local BAGS = { [13510] = 2, [13452] = 5, [12404] = 20, [5206] = 3 }
ns.Detect = setmetatable({
    IsKnown = function() return true end,
    InCombat = function() return false end,
    BuffsLeft = function() return {}, false end,
    Spec = function() return "fury" end,
    Item = function(id) return nil, "icon:item" .. tostring(id), BAGS[id] or 0 end,
}, { __index = function() return function() end end })
local name = ns.Alerts.Name
ns.Alerts.Name = function(self, key)
    local n = name(self, key)
    if n ~= key then return n end
    return (key:gsub("(%l)(%u)", "%1 %2"):gsub("^%l", string.upper))       -- "victoryRush" -> "Victory Rush"
end
pcall(function() ns.Alerts:Start() end)
RagebornDB = nil
ns.DB:Init("Bob-Realm")
if not ("," .. STATE .. ","):find(",empty,", 1, true) then ns.DB:ApplyPreset("standard") end
pcall(function() ns.Engine:Reset() end)

----------------------------------------------------------------------
-- The page asked for
----------------------------------------------------------------------
local O = ns.Options
-- "design:<style>" gives the alert that design first; "window:<per cent>" sets the window's size
for state in STATE:gmatch("[^,]+") do
    local design, size = state:match("^design:(.+)$"), state:match("^window:(%d+)$")
    if design then ns.DB:Alert(KEY or "overpower").style = design end
    if size then ns.DB:Profile().window.scale = tonumber(size) / 100 end
end
O:Open()
if PAGE == "picker" then O:Select("gallery", KEY or "overpower", true)
elseif PAGE == "alert" or PAGE == "gallery" then O:Select(PAGE, KEY or "overpower")
else O:Select(PAGE) end

local function shown(w)
    while w and w ~= UIParent do
        if not w.shown then return false end
        w = rawget(w, "parent")
    end
    return true
end
local function labelOf(w)
    local t = rawget(w, "text")
    return type(t) == "table" and rawget(t, "said") or nil
end

for state in STATE:gmatch("[^,]+") do
    local tab = state:match("^tab:(.+)$")
    if tab then
        local tabs = { alerts = ns.L.OPT_ALERTS, more = ns.L.OPT_MORE, basics = ns.L.OPT_BASICS,
                       look = ns.L.OPT_APPEARANCE, glow = ns.L.OPT_GLOW_HEAD }
        state = "click:" .. assert(tabs[tab], tab)
    end
    if state == "library:open" then
        for _, w in ipairs(frames) do
            if rawget(w, "page") == "gallery" and not shown(w) then RagebornOptions.library.scripts.OnClick() end
        end
    elseif state == "said" then
        -- the status line of the page: any button that reports does (Test is harmless)
        for _, w in ipairs(frames) do
            if shown(w) and w.kind == "Button" and labelOf(w) == ns.L.OPT_PROFILE_EXPORT then w.scripts.OnClick(w) end
        end
    elseif state == "open" then
        for _, w in ipairs(frames) do
            if shown(w) and w.kind == "Button" and rawget(w, "w") and w.scripts.OnClick then w.scripts.OnClick(w) break end
        end
    elseif state:match("^scroll") then
        local by = tonumber(state:match("%d+")) or 3
        for _, w in ipairs(frames) do
            if shown(w) and w.kind == "ScrollFrame" and w.scripts.OnMouseWheel and rawget(w, "parent") ~= RagebornOptions then
                for _ = 1, by do w.scripts.OnMouseWheel(w, -1) end
            end
        end
    elseif state:match("^click:") then
        local want = state:sub(7)
        for _, w in ipairs(frames) do
            if shown(w) and w.kind == "Button" and labelOf(w) == want and w.scripts.OnClick then w.scripts.OnClick(w) break end
        end
    elseif state == "wheel" then           -- opens the colour wheel from the page's first swatch
        for _, w in ipairs(frames) do
            if shown(w) and w.kind == "Button" and rawget(w, "Able") and rawget(w, "Refresh") and not rawget(w, "text")
               and not rawget(w, "tick") and w.scripts.OnClick and rawget(w, "width") == 80 then
                w.scripts.OnClick(w) break
            end
        end
    elseif state:match("^row:") then       -- opens the nth list row that can open
        local n, seen = tonumber(state:sub(5)), 0
        for _, w in ipairs(frames) do
            if shown(w) and w.kind == "Button" and rawget(w, "more") and w.scripts.OnClick then
                seen = seen + 1
                if seen == n then w.scripts.OnClick(w) break end
            end
        end
    end
end

----------------------------------------------------------------------
-- The drawing list
----------------------------------------------------------------------
-- Draw a point in the preview loop, including the spell icon and timer.
ns.Alerts:Update(0, 0)
ns.Alerts:Update(3, 0.02)
local win = RagebornOptions
local wl, _, _, wt = Layout.rect(win)
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

local function height(w)        -- strata and level; a child stands one level above its parent
    local strata, level, depth, up = nil, nil, 0, w
    while up and up ~= UIParent do
        strata = strata or rawget(up, "strata")
        if not level and rawget(up, "level") then level = up.level + depth end
        depth = depth + 1
        up = rawget(up, "parent")
    end
    return STRATA[strata or "MEDIUM"] or 3, level or depth
end
local function alpha(w)
    local a = 1
    while w and w ~= UIParent do
        local set = w.calls.SetAlpha
        if set and type(set[1]) == "number" then a = a * set[1] end
        w = rawget(w, "parent")
    end
    return a
end
local function clip(w)          -- the scrolled list or clipping frame the region is cut by
    local l, b, r, t
    local up = rawget(w, "parent")
    while up and up ~= UIParent do
        if up.kind == "ScrollFrame" or rawget(up, "clips") then
            local l2, b2, r2, t2 = Layout.rect(up)
            if l2 then
                l, b, r, t = math.max(l or l2, l2), math.max(b or b2, b2), math.min(r or r2, r2), math.min(t or t2, t2)
            end
        end
        up = rawget(up, "parent")
    end
    return l, b, r, t
end

local function num(v) return ("%.3f"):format(v) end
local function json(v)
    local kind = type(v)
    if kind == "number" then return num(v) end
    if kind == "boolean" then return tostring(v) end
    if kind == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"'
    end
    if kind == "table" then
        if #v > 0 or next(v) == nil then
            local out = {}
            for i, x in ipairs(v) do out[i] = json(x) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local out = {}
        for k, x in pairs(v) do out[#out + 1] = json(tostring(k)) .. ":" .. json(x) end
        table.sort(out)
        return "{" .. table.concat(out, ",") .. "}"
    end
    return "null"
end

local list = {}
local function box(l, b, r, t) return { l - wl, wt - t, r - l, t - b } end
local function add(owner, item, l, b, r, t, key)
    if not l then return end
    item.box = box(l, b, r, t)
    local cl, cb, cr, ct = clip(owner)
    if cl then
        if cl >= cr or cb >= ct then return end
        item.clip = box(cl, cb, cr, ct)
    end
    item.alpha = alpha(owner)
    item.key = key
    list[#list + 1] = item
end
local function colourOf(c) return c and { c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1 } or nil end

for _, r in ipairs(regions) do
    local parent = rawget(r, "parent")
    if shown(r) and parent and not rawget(r, "mask") then
        local strata, level = height(parent)
        local key = { strata, level, parent.order, LAYER[r.layer] or 3, r.sub or 0, r.order }
        if r.kind == "FontString" then
            if (rawget(r, "said") or "") ~= "" then
                local l, b, rr, t = Layout.rect(r)
                if l then
                    local size, font = rawget(r, "size") or 12, rawget(r, "font") or "text"
                    local s = Layout.effScale(r)
                    -- between two side anchors the text has that much room, whatever it measures
                    local room = (rr - l) / s
                    local ls = r.lines
                    if not rawget(r, "wrapW") and room + 0.5 < rawget(r, "textW") then
                        ls = lines(r.said, font, size, room, rawget(r, "wrap") ~= false, rawget(r, "maxLines"))
                    end
                    add(r, { kind = "text", lines = ls, font = font, size = size * s, pitch = lineHeight(size) * s,
                             colour = colourOf(r.calls.SetTextColor) or { 1, 1, 1, 1 },
                             justify = r.calls.SetJustifyH and r.calls.SetJustifyH[1] or "CENTER" }, l, b, rr, t, key)
                end
            end
        else
            local paint = rawget(r, "paint")
            local isThumb = parent.kind == "Slider" and rawget(parent, "thumb") == r
            local l, b, rr, t
            if isThumb then      -- a slider's thumb stands where its value is
                local pl, pb, pr, pt = Layout.rect(parent)
                local s = Layout.effScale(parent)
                local tw, th = (r.width or 8) * s, (r.height or 13) * s
                local lo, hi, v = parent.lo or 0, parent.hi or 1, parent.value or 0
                local x = pl + (pr - pl - tw) * (hi > lo and (v - lo) / (hi - lo) or 0)
                l, b, rr, t = x, (pb + pt) / 2 - th / 2, x + tw, (pb + pt) / 2 + th / 2
            else
                l, b, rr, t = Layout.rect(r)
            end
            if paint and l then
                local item = { kind = "tex", blend = r.calls.SetBlendMode and r.calls.SetBlendMode[1] or nil,
                               vertex = colourOf(r.calls.SetVertexColor), desat = r.calls.SetDesaturated and r.calls.SetDesaturated[1] and true or nil }
                if paint[1] == "colour" then item.colour = { paint[2], paint[3], paint[4], paint[5] }
                else item.file = tostring(paint[2]) end
                local tc = r.calls.SetTexCoord
                if tc and #tc == 4 then item.coords = { tc[1], tc[2], tc[3], tc[4] } end
                -- One cell of an animated glow, as the client would show it mid-loop.
                if item.file and item.file:find("Media\\Fx\\", 1, true) then
                    local cols, rows = ns.FxList.COLS, ns.FxList.ROWS
                    item.coords = { 2 / cols, 3 / cols, 1 / rows, 2 / rows }
                end
                local g = rawget(r, "gradient")
                if g then item.gradient = { g[1], { g[2].r, g[2].g, g[2].b, g[2].a }, { g[3].r, g[3].g, g[3].b, g[3].a } } end
                local own = r.calls.SetAlpha
                add(r, item, l, b, rr, t, key)
                if own and type(own[1]) == "number" and list[#list] == item then item.alpha = item.alpha end
            end
        end
    end
end
-- text typed into a box (the macro text, a profile's name)
for _, w in ipairs(frames) do
    if w.kind == "EditBox" and shown(w) and (rawget(w, "said") or "") ~= "" then
        local l, b, r, t = Layout.rect(w)
        if l then
            local inset = w.calls.SetTextInsets or { 0, 0, 0, 0 }
            local size, font = rawget(w, "size") or 12, rawget(w, "font") or "text"
            local s = Layout.effScale(w)
            local multi = w.calls.SetMultiLine and w.calls.SetMultiLine[1]
            local ls = lines(w.said, font, size, (r - l) / s - inset[1] - inset[2], multi and true or false)
            local strata, level = height(w)
            local top = multi and t - inset[3] * s or (t + b) / 2 + lineHeight(size) * s / 2
            add(w, { kind = "text", lines = ls, font = font, size = size * s, pitch = lineHeight(size) * s,
                     colour = colourOf(w.calls.SetTextColor) or { 1, 1, 1, 1 }, justify = "LEFT" },
                l + inset[1] * s, top - #ls * lineHeight(size) * s, r - inset[2] * s, top,
                { strata, level, w.order, 9, 0, w.order })
        end
    end
end

table.sort(list, function(a, b)
    for i = 1, 6 do if a.key[i] ~= b.key[i] then return a.key[i] < b.key[i] end end
    return false
end)
local _, _, wr, wb0 = Layout.rect(win)
local _, wb = Layout.rect(win)
io.write(json({ kind = "window", box = { 0, 0, wr - wl, wt - wb } }), "\n")
for _, item in ipairs(list) do item.key = nil; io.write(json(item), "\n") end

-- controls that overlap or leave the window: a list for the eye, on stderr
local function report()
    local blocked, looked = Layout.blocked(frames)
    io.stderr:write(("%s: %d controls, %d covered\n"):format(PAGE, looked, #blocked))
    for _, line in ipairs(blocked) do io.stderr:write("  covered: " .. line .. "\n") end
end
report()

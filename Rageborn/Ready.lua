local ADDON, ns = ...

-- Rageborn: the raid-ready check. Before a pull (a ready check, a pull countdown, or /rb ready)
-- it looks at four things on you and warns about what is missing or about to run out:
--   flask    any flask of the game
--   elixir   as many elixirs "that count" as the player asks for: of two with the same stat
--            only the higher one counts on Forever, so an elixir counts for a stat it is the
--            best at among the ones you have up
--   food     any food buff
--   weapon   something on each weapon: a stone, an oil, a shaman's totem
-- What each item leaves is in ReadyData.lua (generated from the game's data); what to use is
-- taken from the Consumables lists, best first, from what you carry.
--
-- Read() asks the game (through Detect), Judge() decides and Suggest() picks an item: Judge and
-- the counting are plain functions the tests drive. An answer the client hides is "unknown":
-- nothing is said about it, a missing buff is never guessed.
local L, U = ns.L, ns.U

local Ready = {}
ns.Ready = Ready

Ready.KINDS = { "flask", "elixir", "food", "weapon" }
local MAIN, OFF = 16, 17
local ANY_WEAPON = { 0, 1, 4, 5, 6, 7, 8, 10, 13, 15 }      -- the weapon kinds a stone can go on: axes ... daggers
local STAY = { auto = 30, manual = 12, done = 3 }       -- seconds the warning stays: a ready check lasts about 30
local SAME_CHAT = 60        -- a ready check and the pull timer after it: the chat line is said once

local function settings() return ns.DB:Profile().ready end

-- What an elixir's buff gives; one the data has no stats for counts as something of its own.
local function gives(id)
    return ns.ReadyData.STATS[id] or { [id] = 1 }
end

-- How many of these elixir buffs count: the fewest of them that together give the most of every
-- stat any of them gives. So Phalanx (health and armor) with Greater Fortitude (the same health)
-- is one, Grizzly with Mongoose (Strength, Agility, the same crit) is two, and adding Giants and
-- Greater Agility to those two still makes two. Searched in full: nobody has many elixirs up.
function Ready.Useful(ids)
    local best, stats = {}, {}
    for _, id in ipairs(ids) do
        for stat, points in pairs(gives(id)) do
            if points > 0 then
                if not best[stat] then stats[#stats + 1] = stat end
                if points > (best[stat] or 0) then best[stat] = points end
            end
        end
    end
    local fewest, picked, n = #ids, {}, 0
    local function cover(i)
        if n >= fewest then return end      -- no better than what was found already
        while i <= #stats do                -- the next stat nobody picked is the best at
            local held = false
            for id in pairs(picked) do held = held or gives(id)[stats[i]] == best[stats[i]] end
            if not held then break end
            i = i + 1
        end
        if i > #stats then fewest = n return end
        for _, id in ipairs(ids) do
            if not picked[id] and gives(id)[stats[i]] == best[stats[i]] then
                picked[id], n = true, n + 1
                cover(i + 1)
                picked[id], n = nil, n - 1
            end
        end
    end
    cover(1)
    return fewest
end

-- The elixir buffs of both roles' lists, each once.
local elixirIDs
local function elixirs()
    if elixirIDs then return elixirIDs end
    elixirIDs = {}
    local seen = {}
    for _, role in ipairs(ns.Consumables.ROLES) do
        for _, section in ipairs(ns.Consumables.LISTS.forever[role]) do
            for _, row in ipairs(section[1] == "elixir" and section[2] or {}) do
                local buff = ns.ReadyData.BUFF[row[1]]
                if buff and not seen[buff] then seen[buff] = true; elixirIDs[#elixirIDs + 1] = buff end
            end
        end
    end
    table.sort(elixirIDs)
    return elixirIDs
end
Ready.Elixirs = elixirs

-- How many of these elixirs count now, and for how many seconds at least `want` of them will:
-- looked at again at every moment one runs out, since the count can fall and rise (Phalanx
-- running out lets Greater Fortitude and Greater Defense count again). left: { [buff] = seconds }.
-- Second answer: nil when fewer than `want` count already, math.huge when that never ends.
function Ready.Lasting(left, want)
    local ids = {}
    for id in pairs(left) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b)      -- the first to go first
        if left[a] ~= left[b] then return left[a] < left[b] end
        return a < b
    end)
    local have = Ready.Useful(ids)
    if have < want then return have end
    local i = 1
    while i <= #ids and left[ids[i]] ~= math.huge do
        local at = left[ids[i]]
        while i <= #ids and left[ids[i]] == at do i = i + 1 end      -- all that go at this moment
        local after = {}
        for j = i, #ids do after[#after + 1] = ids[j] end
        if Ready.Useful(after) < want then return have, at end
    end
    return have, math.huge
end

-- What is on the player now:
--   flask, food   { left = seconds of the one that lasts longest (nil: none), hidden }
--   elixirs       { left = { [buff] = seconds }, hidden }
--   hands         main, off = { holds = "weapon" | "none" | nil, sub = the weapon's subclass,
--                               left = seconds | math.huge (there, with no end to tell) | false | nil }
-- hidden: the client kept an answer back, so what was not found may still be there.
function Ready.Read()
    local D, RD = ns.Detect, ns.ReadyData
    local function longest(ids, name)
        local left, hidden = D.BuffsLeft(ids, name)
        local most
        for _, seconds in pairs(left) do most = math.max(most or 0, seconds) end
        return { left = most, hidden = hidden }
    end
    local wellFed = U.SpellName(RD.WELL_FED)
    local facts = { flask = longest(RD.FLASKS), food = longest(RD.FOODS, wellFed) }
    -- a meal the data does not know is found by that name: without the name it can't be told
    if type(wellFed) ~= "string" and not facts.food.left then facts.food.hidden = true end
    local left, hidden = D.BuffsLeft(elixirs())
    facts.elixirs = { left = left, hidden = hidden }
    local function hand(slot)
        local on, enchant = D.WeaponBuff(slot)
        -- a shaman's totem keeps it up ten seconds at a time: there, with no time to tell
        if on and enchant and RD.TOTEM[enchant] then on = math.huge
        -- something else whose time the client hides may be about to go: can't tell
        elseif on == true then on = nil end
        local holds, sub = D.Hand(slot)
        return { holds = holds, sub = sub, left = on }
    end
    facts.hands = { main = hand(MAIN), off = hand(OFF) }
    return facts
end

-- The verdict: a list of { kind, state, left, have, want, hand, sub } for what the player has ticked.
--   state  "ok" | "low" (under opt.minutes left) | "missing" | "unknown" (the client hid it)
--   left   seconds, where there is a time to tell (elixirs: until too few count)
--   have, want   elixirs that count now, and asked for
--   hand   "main" | "off" | "only" (the one weapon: a two-hander, or a shield beside it)
--   sub    the weapon's subclass, for the stone that fits it
function Ready.Judge(facts, opt)
    local warn = (opt.minutes or 5) * 60
    local rows = {}
    local function add(row) rows[#rows + 1] = row; return row end
    local function timed(row, left, hidden)
        if type(left) ~= "number" then row.state = hidden and "unknown" or "missing"
        else row.left = left; row.state = left < warn and "low" or "ok" end
        return add(row)
    end
    if opt.flask then timed({ kind = "flask" }, facts.flask.left, facts.flask.hidden) end
    if opt.elixir then
        local row = add({ kind = "elixir", want = math.max(1, opt.elixirs or 2) })
        row.have, row.left = Ready.Lasting(facts.elixirs.left, row.want)
        -- one more elixir can make fewer count (Phalanx beside Greater Fortitude and Greater
        -- Defense), so with anything hidden neither "fine" nor "missing" can be said
        if facts.elixirs.hidden then row.state, row.left = "unknown", nil
        elseif row.have < row.want then row.state = "missing"
        else row.state = row.left < warn and "low" or "ok" end
    end
    if opt.food then timed({ kind = "food" }, facts.food.left, facts.food.hidden) end
    if opt.weapon then
        local main, off = facts.hands.main, facts.hands.off
        local two = main.holds ~= "none" and off.holds ~= "none"
        for _, hand in ipairs({ { "main", main, opt.mainHand ~= false }, { "off", off, true } }) do
            local holds, left = hand[2].holds, hand[2].left
            if hand[3] and holds ~= "none" then
                local row = { kind = "weapon", hand = two and hand[1] or "only", sub = hand[2].sub }
                if holds == nil or left == nil then row.state = "unknown"; add(row)
                else timed(row, left, false) end
            end
        end
    end
    return rows
end

-- The item to use for a row that is missing or running out: item, how many are carried (nil
-- when the bags can't be counted), and the list's own name for it. Of the role's list, the
-- rows that would help: an elixir that makes one more count (beside all that are up when too
-- few count now; beside the ones that stay when one is about to go), a stone the game lets on
-- this kind of weapon (on every kind, when the kind can't be read). Of those, in this order of
-- weight: one whose buff, fresh, is not already "about to run out"; one that is in the bags;
-- one that does not make fewer elixirs count the moment it is drunk; the list's order. Nothing
-- when the list has no row that helps.
function Ready.Suggest(row, facts, opt)
    local D, RD = ns.Detect, ns.ReadyData
    local role = D.Spec() == "prot" and "tank" or "dps"
    local warn = (opt.minutes or 5) * 60
    local now, staying = {}, {}
    for id, left in pairs(facts.elixirs.left) do
        now[#now + 1] = id
        if left >= warn then staying[#staying + 1] = id end
    end
    local beside = row.state == "low" and staying or now
    local counted, countedNow = Ready.Useful(beside), Ready.Useful(now)
    local function with(list, buff)
        local all = { buff }
        for _, id in ipairs(list) do if id ~= buff then all[#all + 1] = id end end
        return all
    end
    -- does it help; and would fewer count right after it
    local function helps(item)
        if row.kind == "elixir" then
            local buff = RD.BUFF[item]
            if not buff then return false end
            return Ready.Useful(with(beside, buff)) > counted, Ready.Useful(with(now, buff)) < countedNow
        elseif row.kind == "weapon" then
            local fits = RD.FITS[item]
            for _, sub in ipairs(fits and (row.sub and { row.sub } or ANY_WEAPON) or {}) do
                if math.floor(fits / 2 ^ sub) % 2 ~= 1 then return false end
            end
        end
        return true
    end
    local function lasts(item)
        local fresh = RD.LASTS[RD.BUFF[item] or 0]
        return not fresh or fresh > warn
    end
    local best, weight, carried, called
    -- what the game has now: the later raids the Consumables page can show are a look ahead
    for _, section in ipairs(ns.Consumables.List(role, "now", true)) do
        for _, entry in ipairs(section[1] == row.kind and section[2] or {}) do
            local item = entry[1]
            local ok, fewer = false, false
            if item then ok, fewer = helps(item) end
            if ok then
                local _, _, count, known = D.Item(item)
                if known == false then count = nil end      -- not counted is not "none"
                local w = (lasts(item) and 0 or 4) + ((count or 0) > 0 and 0 or 2) + (fewer and 1 or 0)
                if not weight or w < weight then best, weight, carried, called = item, w, count, entry[2] end
            end
        end
    end
    return best, carried, called
end

-- Everything at once: the verdict, with an item for each row that is wrong.
function Ready.Check()
    local opt = settings()
    local facts = Ready.Read()
    local rows = Ready.Judge(facts, opt)
    for _, row in ipairs(rows) do
        if row.state == "missing" or row.state == "low" then row.item, row.count, row.name = Ready.Suggest(row, facts, opt) end
    end
    return rows
end

-- "4 min", "1 h 12 min", "40 sec"
function Ready.Time(seconds)
    if seconds < 60 then return L.READY_SEC:format(math.max(1, math.floor(seconds))) end
    local minutes = math.floor(seconds / 60)
    if minutes < 60 then return L.READY_MIN:format(minutes) end
    return L.READY_HOUR:format(math.floor(minutes / 60), minutes % 60)
end

-- A row in words: "Flask missing", "Food: 3 min left", "Elixirs: 1 of 2", "Off-hand stone missing".
function Ready.Text(row)
    local name = L["READY_NAME_" .. (row.kind == "weapon" and row.hand or row.kind)]
    if row.state == "unknown" then return L.READY_UNKNOWN:format(name) end
    if row.state == "missing" then
        if row.kind == "elixir" and row.have > 0 then return L.READY_COUNT:format(name, row.have, row.want) end
        return L.READY_MISSING:format(name)
    end
    if not row.left or row.left == math.huge then return L.READY_THERE:format(name) end
    return L.READY_LEFT:format(name, Ready.Time(row.left))
end

local function wrong(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.state == "missing" or row.state == "low" then out[#out + 1] = row end
    end
    return out
end
Ready.Wrong = wrong

-- Something could not be told: with nothing wrong beside it, that is still not "raid ready".
local function unsure(rows)
    for _, row in ipairs(rows) do
        if row.state == "unknown" then return true end
    end
    return false
end

----------------------------------------------------------------------
-- The warning: a small panel of its own under UIParent. Nothing of the game's ready check is
-- touched. Lists only what is wrong; a row goes as soon as it is put right.
----------------------------------------------------------------------
local W, ROW, HEAD, FOOT = 300, 38, 30, 20
local panel, lines = nil, {}
local showing       -- nil | "check" (live: follows what you drink and eat) | "done" | "test" (made-up rows)
local byHand        -- the live check was asked for (/rb ready): it stands whatever the settings say
local shown = {}    -- the rows on it
local closeAt, checkEnds = 0, 0     -- when it goes; when the check it belongs to would have gone
local stale, again, nextLook = false, 0, 0      -- something changed on you; not looked at again before; looked at anyway
local dragging, droppedAt = false, -1
local lastChat, lastChatAt

local function place()
    local opt = settings()
    panel:ClearAllPoints()
    panel:SetPoint("CENTER", UIParent, "CENTER", opt.x or 0, opt.y or 230)
end

local function line(i)
    local r = lines[i]
    if r then return r end
    r = CreateFrame("Frame", nil, panel)
    r:SetSize(W - 20, ROW)
    r:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -(HEAD + (i - 1) * ROW))
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(28, 28)
    r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -4)
    r.text:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
    r.use = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.use:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -3)
    r.use:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.use:SetJustifyH("LEFT"); r.use:SetWordWrap(false)
    lines[i] = r
    return r
end

local function build()
    if panel then return end
    panel = CreateFrame("Frame", "RagebornReady", UIParent)
    panel:SetFrameStrata("DIALOG")      -- over the settings window (HIGH), whose test button shows it
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:Hide()
    local ground = panel:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints(panel)
    ground:SetColorTexture(0.05, 0.035, 0.04, 0.9)
    local strip = panel:CreateTexture(nil, "ARTWORK")       -- the settings window's red, along the top
    strip:SetColorTexture(0.85, 0.22, 0.17, 1)
    strip:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0); strip:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
    strip:SetHeight(2)
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -10)
    panel.hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.hint:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 10, 6)
    panel.hint:SetText(L.READY_HINT)
    -- dragged: where it stands is kept; clicked: closed. The release that ends a drag is no
    -- click, whichever of the two the client tells first.
    panel:SetScript("OnDragStart", function(self) dragging = true; self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self)
        dragging, droppedAt = false, GetTime()
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        if x and y then
            local opt = settings()
            opt.x = math.floor(x - UIParent:GetWidth() / 2 + 0.5)
            opt.y = math.floor(y - UIParent:GetHeight() / 2 + 0.5)
        end
        place()
    end)
    panel:SetScript("OnMouseUp", function()
        if dragging or GetTime() - droppedAt < 0.3 then return end
        Ready:Hide()
    end)
    -- Its time is up (not while it is being dragged). Else looked at again: at once when
    -- something changed on you, at most five times a second; and once a second anyway, for a
    -- time that crossed "about to run out" with nothing else happening.
    panel:SetScript("OnUpdate", function()
        local now = GetTime()
        if now >= closeAt and not dragging then Ready:Hide() return end
        if stale and now >= again or now >= nextLook and showing ~= "test" then
            stale, again, nextLook = false, now + 0.2, now + 1
            Ready:Follow()
        end
    end)
    ns.DB:OnChange(function() Ready:Changed() end)
end

-- Shows these rows for a number of seconds. done: nothing is wrong any more ("ok"), or nothing
-- that can be told ("unsure": the client hides the rest).
local function show(rows, seconds, done)
    build()
    shown = rows
    panel.title:SetText(done == "unsure" and L.READY_REST or done and L.READY_DONE or L.READY_TITLE)
    if done == "unsure" then panel.title:SetTextColor(1, 0.82, 0.3)
    else panel.title:SetTextColor(done and 0.45 or 1, done and 0.9 or 0.35, done and 0.45 or 0.3) end
    panel.hint:SetShown(not done)
    for i, row in ipairs(rows) do
        local r = line(i)
        local name, icon = nil, nil
        if row.item then name, icon = ns.Detect.Item(row.item) end
        name = name or row.name or L.READY_ITEM         -- the game's name may arrive a moment later
        r.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.text:SetText(Ready.Text(row))
        if not row.item then r.use:SetText(L.READY_NO_ITEM)
        elseif not row.count then r.use:SetText(L.READY_UNCOUNTED:format(name))
        elseif row.count > 0 then r.use:SetText(L.READY_USE:format(name, row.count))
        else r.use:SetText(L.READY_NONE:format(name)) end
        r:Show()
    end
    for i = #rows + 1, #lines do lines[i]:Hide() end
    panel:SetSize(W, done and HEAD + 6 or HEAD + #rows * ROW + FOOT)
    closeAt = GetTime() + seconds
    nextLook = GetTime() + 1
    if not dragging then place() end        -- not pulled from under the hand that moves it
    panel:Show()
end

function Ready:Hide()
    showing = nil
    if not panel then return end
    if dragging then dragging = false; panel:StopMovingOrSizing() end
    panel:Hide()
end

function Ready:IsShown() return panel ~= nil and panel:IsShown() and showing or false end

-- A setting or the profile changed: what stands is looked at again on the next frame.
function Ready:Changed()
    if not (panel and panel:IsShown()) then return end
    if not dragging then place() end
    stale = true
end

-- May a check that nobody asked for show now: the player switched it on, the addon is on, out
-- of a fight, and in a raid (or a 5-man group when that is ticked).
local function allowed()
    local profile = ns.DB:Profile()
    if not (profile.enabled and profile.ready.enabled) then return false end
    if ns.Detect.InCombat() then return false end
    local group = ns.Detect.Group()
    return group == "raid" or group == "party" and profile.ready.party == true
end

-- While the warning stands: looked at again after a drink, a meal, a stone, a changed setting.
-- What was put right goes; with nothing left it says so and closes ("raid ready" only when
-- nothing is hidden either), and comes back if something goes wrong again before it has
-- closed. Its time is not started again. The test's made-up rows only take the names and
-- icons that arrived.
function Ready:Follow()
    local now = GetTime()
    if showing == "test" then show(shown, math.max(0, closeAt - now)) return end
    if not showing then return end
    if not byHand and not allowed() then self:Hide() return end
    local all = Ready.Check()
    local rows = wrong(all)
    if #rows > 0 then
        local stay = showing == "check" and closeAt - now or math.max(checkEnds - now, STAY.done)
        showing = "check"
        show(rows, math.max(0, stay))
    elseif #all == 0 then
        self:Hide()         -- nothing is looked at any more
    else
        local stay = showing == "done" and closeAt - now or STAY.done
        showing = "done"
        show(rows, math.max(0, stay), unsure(all) and "unsure" or "ok")
    end
end

-- A line of a manual check in chat, under the addon's own line.
function Ready.Line(text) print("  " .. text) end

-- The check itself. manual (/rb ready, the settings' button): every line is said in chat,
-- whatever the settings and wherever you are, and "raid ready" only when nothing is wrong and
-- nothing is hidden. Otherwise only what is wrong, once a minute.
function Ready:Run(manual)
    local rows = Ready.Check()
    local bad = wrong(rows)
    if manual then
        if #rows == 0 then
            ns.Say(L.READY_NOTHING)         -- nothing ticked, or only weapons with none in your hands
        else
            ns.Say(#bad > 0 and L.READY_SOME or unsure(rows) and L.READY_UNSURE or L.READY_ALL_OK)
            for _, row in ipairs(rows) do Ready.Line(Ready.Text(row)) end
        end
    elseif #bad > 0 then
        -- the same things wrong as a moment ago (a ready check, then the pull timer): said once.
        -- The time left is not part of "the same": it moves every second.
        local parts, same = {}, {}
        for i, row in ipairs(bad) do
            parts[i] = Ready.Text(row)
            same[i] = table.concat({ row.kind, row.hand or "", row.state, row.have or "" }, ":")
        end
        local key, now = table.concat(same, ","), GetTime()
        if key ~= lastChat or now - (lastChatAt or -SAME_CHAT) >= SAME_CHAT then
            lastChat, lastChatAt = key, now
            ns.Say(L.READY_CHAT:format(table.concat(parts, ", ")))
        end
    end
    if #bad == 0 then self:Hide() return rows end
    showing, byHand = "check", manual == true
    local stay = manual and STAY.manual or STAY.auto
    checkEnds = GetTime() + stay
    show(bad, stay)
    return rows
end

-- The settings' Test: the warning with made-up rows, so its look and place can be seen.
function Ready:Test()
    local opt = settings()
    local facts = { elixirs = { left = {} } }
    local rows = {
        { kind = "flask", state = "missing" },
        { kind = "elixir", state = "missing", have = 1, want = 2 },
        { kind = "food", state = "low", left = 170 },
        { kind = "weapon", hand = "only", state = "missing", sub = 7 },
    }
    for _, row in ipairs(rows) do row.item, row.count, row.name = Ready.Suggest(row, facts, opt) end
    showing = "test"
    show(rows, STAY.manual)
end

-- A ready check or a pull countdown.
function Ready:Auto()
    if allowed() then self:Run(false) end
end

function Ready:Start()
    local frame = CreateFrame("Frame")
    -- what the events carry is not read: the client may hide it
    local FIRES = { READY_CHECK = true, START_PLAYER_COUNTDOWN = true }
    -- the last one: an item's name and icon arrive a moment after they are first asked for
    local CHANGES = { UNIT_AURA = true, UNIT_INVENTORY_CHANGED = true, PLAYER_EQUIPMENT_CHANGED = true,
                      WEAPON_ENCHANT_CHANGED = true, BAG_UPDATE_DELAYED = true, GET_ITEM_INFO_RECEIVED = true }
    for event in pairs(FIRES) do U.Listen(frame, event) end
    U.Listen(frame, "PLAYER_REGEN_DISABLED")
    for event in pairs(CHANGES) do U.Listen(frame, event, event:match("^UNIT_") and "player") end
    frame:SetScript("OnEvent", function(_, event)
        if FIRES[event] then Ready:Auto()
        elseif event == "PLAYER_REGEN_DISABLED" then Ready:Hide()       -- the fight is on: out of the way
        elseif panel and panel:IsShown() then stale = true end
    end)
    Ready.frame = frame
end

local ADDON, ns = ...

-- Rageborn: the dummy run (/rb dummy). A fight that isn't happening, staged one alert at a
-- time: the target "dodges", "casts", a debuff "stacks up", your health "drops". Every alert
-- that is switched on can be looked at on a training dummy, or anywhere, without a real fight.
--
-- Nothing is drawn here. A scene tells the engine what the game would answer (STAND_IN, in
-- place of ns.Detect) and the engine's own evaluators, Alerts, Glow and the sounds do what
-- they do in a fight. The engine keeps a staged scene apart from the fight as it is
-- (Engine:Stage), so nothing staged is remembered once the run ends.
--
--   scene  { keys, name, beats = { { at, text, apply(world, now) } }, len }
--   world  what the scene says about the fight right now; STAND_IN answers from it
local U, Data, L = ns.U, ns.Data, ns.L

local Dummy = {}
ns.Dummy = Dummy

local GAP = 0.8         -- nothing up between two scenes, so each alert comes as new
local SHOWN = 4         -- of an effect that lasts, its last seconds are played
local CHARGE = 1.5      -- seconds between two charges spent, or two stacks gained (STACK)
local STACK = 0.8
-- Alerts that make room for each other when up together (Alerts arrange), and two effects that
-- often run side by side: played once more, together, at the end of a full run.
Dummy.TOGETHER = { { "interrupt", "victoryRush", "battleShout" }, { "lowHealth", "execute" }, { "goreDrinker", "enrage" } }

----------------------------------------------------------------------
-- The staged fight, as the engine reads it
----------------------------------------------------------------------
local world, real       -- real: the game's own Detect, asked only which spells the character knows

local function fresh()
    return { usable = {}, buffs = {}, debuffs = {}, queued = {}, wrong = {},
             hp = 100, rage = 0, enemies = 1, casting = false, shield = false, lost = false, stance = nil }
end

local function first(ids, from)
    for _, id in ipairs(ids or {}) do
        if from[id] then return from[id] end
    end
end

-- Everything the engine asks ns.Detect, answered from the scene: a fight with one living enemy
-- in which nothing happens but what the scene says. Never the game itself, so a scene plays the
-- same in a city, on a dummy and in the middle of a fight.
local STAND_IN = {
    IsKnown = function(id) return real.IsKnown(id) end,
    InCombat = function() return true end,
    TargetEnemy = function() return true end,
    Quiet = function() return false end,
    Dead = function() return false end,
    Usable = function(id) return world.usable[id] == true, false end,
    CooldownLeft = function() return 0 end,
    HealthPct = function(unit) if unit == "player" then return world.hp end return 100 end,
    PlayerBuff = function(ids)
        local b = first(ids, world.buffs)
        if b then return b.expires, b.duration, b.stacks end
        return nil
    end,
    TargetDebuff = function(ids)
        local d = first(ids, world.debuffs)
        if d then return d.stacks, d.expires end
        return false        -- read, and not there
    end,
    Rage = function() return world.rage end,
    Stance = function() return world.stance end,
    TargetCasting = function() return world.casting end,
    HasShield = function() return world.shield end,
    Afflictions = function() return world.wrong end,
    Enemies = function() return world.enemies end,
    IsQueued = function(id) return world.queued[id] == true end,
    TargetLost = function() return world.lost end,
    NoteCast = function() end,
}
Dummy.STAND_IN = STAND_IN

----------------------------------------------------------------------
-- Scenes, from what Data says about each alert
----------------------------------------------------------------------
local function set(ids, value, into)
    for _, id in ipairs(ids or {}) do into[id] = value end
end

local function knows(ids, isKnown)
    for _, id in ipairs(ids or {}) do
        if isKnown(id) == true then return true end
    end
    return false
end

-- The alert's spells this character knows, one list per ability (the ranks of one share its
-- name), each with that name. An alert for two abilities (Pummel and Shield Bash, Heroic Strike
-- and Cleave) gets a beat for each, so each one's button is seen to light.
local function abilities(spells, isKnown)
    local lists, by, all = {}, {}, { name = "" }
    for _, id in ipairs(spells) do
        if isKnown(id) == true then
            local title = U.SpellName(id)
            all[#all + 1] = id
            if not title then lists.unnamed = true      -- the client can't name it (yet): no telling the abilities apart
            elseif not by[title] then
                by[title] = { name = title }
                lists[#lists + 1] = by[title]
            end
            if title then table.insert(by[title], id) end
        end
    end
    if lists.unnamed then return { all } end
    return lists
end

-- The beats of one alert's scene and how long it lasts.
local function script(def, opt, isKnown)
    local beats, len = {}, 4
    local key, spells = def.key, def.spells or {}
    local thr = opt.threshold or 0
    local function beat(at, text, apply) beats[#beats + 1] = { at = at, text = text, apply = apply } end
    local function press(w) set(spells, true, w.usable) end

    if def.kind == "usable" and def.rage then
        beat(0, L.DUMMY_RAGE, function(w) w.rage, w.enemies = 100, 1 end)
        local at = 2.5
        if knows(def.aoe, isKnown) then
            beat(at, L.DUMMY_RAGE_AOE, function(w) w.enemies = 2 end)
            at = at + 2.5
        end
        beat(at, L.DUMMY_RAGE_QUEUED, function(w) set(spells, true, w.queued) end)
        len = at + 1.5
    elseif def.kind == "usable" and def.enemies then
        local n = math.max(thr, 2)
        beat(0, L.DUMMY_PULL:format(n), function(w) w.enemies = n; press(w) end)
    elseif def.kind == "usable" and def.needs then
        local kind          -- what the spell this character has would free it from
        for i = #spells, 1, -1 do
            if not kind and isKnown(spells[i]) == true and def.needs[spells[i]] then kind = def.needs[spells[i]][1] end
        end
        beat(0, L.DUMMY_WRONG:format(L["DUMMY_KIND_" .. tostring(kind)]), function(w) w.wrong = { [kind or ""] = true }; press(w) end)
    elseif def.kind == "usable" and def.lost then
        beat(0, L.DUMMY_LOST, function(w) w.lost = true; press(w) end)
    elseif def.kind == "usable" and def.needsShield then
        beat(0, L.DUMMY_SHIELD, function(w) w.shield = true; press(w) end)
    elseif def.kind == "usable" and def.proc == "targetCasting" then
        -- the game says which interrupt can be pressed (the stance, a shield): one cast for each
        local each = abilities(spells, isKnown)
        for i, ids in ipairs(each) do
            beat((i - 1) * 3, #each > 1 and L.DUMMY_CASTING_WITH:format(ids.name) or L.DUMMY_CASTING, function(w)
                w.casting = true
                set(spells, nil, w.usable); set(ids, true, w.usable)
            end)
        end
        len = math.max(1, #each) * 3 + 1
        beat(len - 1, L.DUMMY_CAST_OVER, function(w) w.casting = false end)
    elseif def.kind == "usable" and def.window then
        local text = L["DUMMY_PROC_" .. tostring(def.proc)]
        local right = def.stances and def.stances[1]
        if right and opt.stanceHint then
            -- first in a stance that can't press it: the hint; then in the one that can
            local other = right == 1 and 2 or 1
            beat(0, text .. " " .. L.DUMMY_WRONG_STANCE, function(w, now) w.stance = other; ns.Engine:Open(key, now) end)
            beat(2.5, L.DUMMY_RIGHT_STANCE, function(w) w.stance = right; press(w) end)
            len = 5
        else
            beat(0, text, function(w, now) w.stance = right; ns.Engine:Open(key, now); press(w) end)
        end
    elseif def.kind == "usable" then
        beat(0, rawget(L, "DUMMY_SAY_" .. key) or L.DUMMY_USABLE, press)
    elseif def.kind == "active" and def.proc == "queued" then
        local each = abilities(spells, isKnown)
        for i, ids in ipairs(each) do
            beat((i - 1) * 2.5, #each > 1 and L.DUMMY_QUEUED_NAMED:format(ids.name) or L.DUMMY_QUEUED, function(w)
                set(spells, nil, w.queued); set(ids, true, w.queued)
            end)
        end
        len = math.max(1, #each) * 2.5 + 1.5
    elseif def.kind == "active" then
        local show = math.min(def.duration or SHOWN, SHOWN)
        beat(0, L.DUMMY_PRESSED:format(show), function(w, now)
            set(def.buffs or spells, { expires = now + show, duration = def.duration or show }, w.buffs)
        end)
        len = show + 0.5
    elseif def.kind == "reminder" then
        local lead = thr > 0 and math.min(thr, 3) or 0
        if lead > 0 then
            beat(0, L.DUMMY_RUNNING_OUT, function(w, now) set(spells, { expires = now + lead, duration = def.duration }, w.buffs) end)
        end
        beat(lead, L.DUMMY_BUFF_GONE, function(w) set(spells, nil, w.buffs) end)
        len = lead + 3
    elseif def.kind == "lowHealth" then
        local hp = math.max(thr - 10, thr / 2)     -- under the threshold, however low that is set
        beat(0, L.DUMMY_HEALTH:format(math.floor(hp)), function(w) w.hp = hp end)
    elseif def.kind == "debuff" and def.missing then
        beat(0, L.DUMMY_NOT_ON_TARGET, function() end)
        beat(2.5, L.DUMMY_ON_TARGET, function(w, now) set(spells, { stacks = 1, expires = now + 30 }, w.debuffs) end)
    elseif def.kind == "debuff" then
        local cap, lasts = def.cap or 1, def.duration or 30
        for i = 1, cap do
            beat((i - 1) * STACK, L.DUMMY_STACKS:format(i, cap), function(w, now)
                set(spells, { stacks = i, expires = now + lasts }, w.debuffs)
            end)
        end
        len = cap * STACK + 1
        if def.defaultThreshold and thr > 0 then    -- its last seconds: urgent
            local left = math.min(thr, 2.5)
            beat(len, L.DUMMY_URGENT, function(w, now) set(spells, { stacks = cap, expires = now + left }, w.debuffs) end)
            len = len + left
        end
    elseif def.kind == "buff" and def.maxStacks then
        local n, expires = def.maxStacks, nil
        beat(0, L.DUMMY_CHARGES:format(n), function(w, now)
            expires = now + n * CHARGE + 2
            set(def.buffs, { expires = expires, duration = n * CHARGE + 2, stacks = n }, w.buffs)
        end)
        for i = n - 1, 1, -1 do
            beat((n - i) * CHARGE, L.DUMMY_CHARGE_USED:format(i), function(w)
                set(def.buffs, { expires = expires, duration = n * CHARGE + 2, stacks = i }, w.buffs)
            end)
        end
        beat(n * CHARGE, L.DUMMY_CHARGES_GONE, function(w) set(def.buffs, nil, w.buffs) end)
        len = n * CHARGE + 0.7
    elseif def.kind == "buff" then
        beat(0, L.DUMMY_TRIGGERED:format(SHOWN), function(w, now) set(def.buffs, { expires = now + SHOWN, duration = SHOWN }, w.buffs) end)
        -- the game takes an effect away when its time is up; left on, it would show on without a timer
        beat(SHOWN, L.DUMMY_OVER, function(w) set(def.buffs, nil, w.buffs) end)
        len = SHOWN + 0.5
    end
    return beats, len
end

-- nil when the alert can show in a fight on this character, else why not: "off" | "unknown"
-- (its spell isn't learned) | "defensive" (low health without Shield Wall or Last Stand).
local function unplayable(def, isKnown)
    local opt = ns.DB:Alert(def.key)
    if not (opt and opt.enabled) then return "off" end
    if def.kind ~= "lowHealth" then return Data.Known(def, isKnown) == nil and "unknown" or nil end
    for _, key in ipairs(def.defensives or {}) do
        if Data.Known(Data.BY_KEY[key], isKnown) then return nil end
    end
    return "defensive"
end

local function name(key)
    return ns.Alerts and ns.Alerts.Name and ns.Alerts:Name(key) or rawget(L, "ALERT_" .. key) or key
end

-- Where the caption should say that nothing is drawn for this alert by the player's own choice.
local function glowOnly(key)
    local opt = ns.DB:Alert(key)
    return opt.onScreen == false or opt.opacity == 0
end

-- The scenes of a run and what is left out: scenes, skipped = { off = { names }, unknown = ..., defensive = ... }.
-- only: one alert's key, for a run of just that scene.
function Dummy:Scenes(only, isKnown)
    isKnown = isKnown or ns.Detect.IsKnown
    local scenes, skipped, by = {}, { off = {}, unknown = {}, defensive = {} }, {}
    for _, def in ipairs(Data.ALERTS) do
        if not only or only == def.key then
            local why = unplayable(def, isKnown)
            if why then
                table.insert(skipped[why], name(def.key))
            else
                local beats, len = script(def, ns.DB:Alert(def.key), isKnown)
                if glowOnly(def.key) then
                    for _, b in ipairs(beats) do b.text = b.text .. " " .. L.DUMMY_GLOW_ONLY end
                end
                local scene = { keys = { [def.key] = true }, name = name(def.key), beats = beats, len = len }
                scenes[#scenes + 1], by[def.key] = scene, scene
            end
        end
    end
    for _, group in ipairs(only and {} or Dummy.TOGETHER) do
        local keys, names, beats, len = {}, {}, {}, 0
        for _, key in ipairs(group) do
            local scene = by[key]
            if scene then
                keys[key], names[#names + 1], len = true, scene.name, math.max(len, scene.len)
                for _, b in ipairs(scene.beats) do beats[#beats + 1] = { at = b.at, apply = b.apply } end
            end
        end
        if #names > 1 then
            table.sort(beats, function(a, b) return a.at < b.at end)
            beats[1].text = L.DUMMY_TOGETHER
            scenes[#scenes + 1] = { keys = keys, name = table.concat(names, " + "), beats = beats, len = len }
        end
    end
    return scenes, skipped
end

----------------------------------------------------------------------
-- The run
----------------------------------------------------------------------
local run       -- { scenes, skipped, i, at, beat, gap, only, profile, stop }
local panel     -- the caption: what is being staged, Next and Stop
local driver    -- the run's clock: a frame of its own, so the run goes on (and ends) with the interface hidden
local watching  -- whether the game tells us when something hits you

function Dummy:IsOn() return run ~= nil end

local function button(parent, label, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(64, 20)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(b)
    bg:SetColorTexture(0.22, 0.2, 0.18, 1)
    local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER", b, "CENTER", 0, 0)
    text:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

-- What may not go on beside a staged fight: something really attacking you (a dummy never
-- does), dying, a loading screen.
local HIT = { WOUND = true, DODGE = true, PARRY = true, BLOCK = true, MISS = true, RESIST = true, ABSORB = true,
              IMMUNE = true, DEFLECT = true, REFLECT = true, EVADE = true }
local function onEvent(_, event, unit, kind)
    if not run then return end
    if event == "PLAYER_DEAD" then Dummy:Stop("dead")
    elseif event == "PLAYER_REGEN_DISABLED" then Dummy:Stop("fight")
    elseif event == "PLAYER_ENTERING_WORLD" then Dummy:Stop("zone")
    elseif event == "UNIT_COMBAT" and U.Clean(unit) == "player" and HIT[U.Clean(kind) or ""] then Dummy:Stop("attacked") end
end

local function build()
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()        -- a new frame is shown: a run that then can't start would leave it up, empty, with no run to stop
    f:SetSize(400, 92)
    -- up and to the left, clear of the alerts round the character; over the settings window when
    -- that is open, and it can be dragged out of the way
    f:SetPoint("TOP", UIParent, "TOP", -290, -130)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnHide", f.StopMovingOrSizing)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetColorTexture(0, 0, 0, 0.75)
    f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.head:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    f.head:SetText(L.DUMMY_HEAD)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -30)       -- under the buttons: a set of alerts has a long name
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -48)
    f.text:SetWidth(380)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(true)
    f.stop = button(f, L.DUMMY_STOP, function() Dummy:Stop() end)
    f.stop:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
    f.next = button(f, L.DUMMY_NEXT, function() Dummy:Next() end)
    f.next:SetPoint("RIGHT", f.stop, "LEFT", -6, 0)
    -- a scene that fails ends the run (and is reported once) instead of failing every frame
    driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", function()
        local ok, err = pcall(Dummy.Update, Dummy, GetTime())
        if ok then return end
        Dummy:Stop()
        local handler = geterrorhandler and geterrorhandler()
        if handler then pcall(handler, "Rageborn: " .. tostring(err)) end
    end)
    f:SetScript("OnEvent", onEvent)
    pcall(f.RegisterEvent, f, "PLAYER_DEAD")
    pcall(f.RegisterEvent, f, "PLAYER_ENTERING_WORLD")
    -- A client that won't say when you are hit: there a run is for out of a fight only, and a
    -- fight that starts ends it, as it ends /rb test.
    local ok, registered = pcall(f.RegisterUnitEvent, f, "UNIT_COMBAT", "player")
    watching = ok and registered ~= false
    if not watching then pcall(f.RegisterEvent, f, "PLAYER_REGEN_DISABLED") end
    return f
end

local function caption(scene, text)
    if not panel then return end
    local where = run.only and L.DUMMY_REPEATS or L.DUMMY_COUNT:format(run.i, #run.scenes)
    panel.title:SetText(where .. "  " .. scene.name)
    panel.text:SetText(text)
end

-- Nothing staged is up: between two scenes, and for a moment before the first.
local function clear(now)
    ns.Engine:Stage({ keys = {}, detect = STAND_IN })
    ns.Engine:Tick(now)
    run.gap = now + GAP
end

-- The next scene begins; false when there is none left.
local function open(now)
    local i = run.i + 1
    if i > #run.scenes then
        if not run.only then return false end
        -- one alert's scene plays until it is stopped, each time from its settings as they are
        -- now (a threshold, the stance hint); switched off meanwhile, the run is over
        local scenes = Dummy:Scenes(run.only)
        if #scenes == 0 then return false end
        run.scenes, i = scenes, 1
    end
    run.i, run.at, run.beat, run.gap = i, now, 0, nil
    world = fresh()
    ns.Engine:Stage({ keys = run.scenes[i].keys, detect = STAND_IN })
    -- as on a new target: an alert that was up a moment ago in another scene pops and sounds as new
    if ns.Alerts and ns.Alerts.OnTarget then ns.Alerts:OnTarget() end
    return true
end

function Dummy:Update(now)
    if not run then return end
    if run.stop then return self:Stop(run.stop ~= "stopped" and run.stop or nil) end     -- asked while the engine was inside a scene
    if ns.Engine:IsTesting() or (ns.Mover and ns.Mover:IsOn()) then return self:Stop("test") end
    if ns.DB:Current() ~= run.profile or not ns.DB:Profile().enabled or not ns.Engine:IsStaged() then return self:Stop("profile") end
    if run.gap then
        if now < run.gap then return end
        if not open(now) then return self:Stop("done") end
    end
    local scene = run.scenes[run.i]
    local t, stepped = now - run.at, false
    while scene.beats[run.beat + 1] and scene.beats[run.beat + 1].at <= t do
        run.beat = run.beat + 1
        local b = scene.beats[run.beat]
        b.apply(world, now)
        if b.text then caption(scene, b.text) end
        stepped = true
    end
    if stepped then ns.Engine:Tick(now) end       -- at once, not at the engine's next look
    if t >= scene.len then clear(now) end
end

-- The alert a typed word means: its key, its name, or the start of either.
local function find(word)
    local starts
    for _, def in ipairs(Data.ALERTS) do
        local key, title = def.key:lower(), name(def.key):lower()
        if key == word or title == word then return def.key end
        if not starts and (key:sub(1, #word) == word or title:sub(1, #word) == word) then starts = def.key end
    end
    return starts
end

-- Starts a run: every alert that can show, or only one. Returns why not when it can't.
-- A run that is on goes on when the new one can't start; when it can, the new one takes over
-- without the real alerts coming up (and sounding) in between.
function Dummy:Start(only)
    if ns.Engine:IsInside() then return L.DUMMY_BUSY end
    if not ns.DB:Profile().enabled then return L.DUMMY_ADDON_OFF end
    if ns.Mover and ns.Mover:IsOn() then return L.DUMMY_MOVING end
    if U.Call(IsInInstance) == true then return L.DUMMY_NOT_HERE end
    if U.Call(UnitIsDeadOrGhost, "player") == true then return L.DUMMY_NOT_DEAD end
    panel = panel or build()
    if not watching and ns.Detect.InCombat() == true then return L.ERR_IN_COMBAT end
    real = ns.Detect
    local scenes, skipped = self:Scenes(only)
    if #scenes == 0 then
        if not only then return L.DUMMY_NOTHING end
        local why = #skipped.off > 0 and "off" or #skipped.unknown > 0 and "unknown" or "defensive"
        return L["DUMMY_SKIP_" .. why]:format(name(only))
    end
    local now = GetTime()
    ns.Engine:Test(false)       -- the show of everything at once and the staged fight don't mix
    run = { scenes = scenes, skipped = skipped, i = 0, only = only, profile = ns.DB:Current() }
    panel:Show()
    driver:Show()
    panel.title:SetText("")
    panel.text:SetText("")
    clear(now)
    ns.Say(only and L.DUMMY_ON_ONE:format(name(only)) or L.DUMMY_ON:format(#scenes))
    return nil
end

function Dummy:Next()
    if not run then return self:Stop() end
    if not run.gap then
        clear(GetTime())
        run.gap = GetTime()     -- no pause: the next scene at once
    end
end

-- why: nil (you stopped it) | "done" | "attacked" | "fight" | "dead" | "zone" | "test" | "profile"
function Dummy:Stop(why)
    if not run then     -- nothing to stop; a caption that is up all the same is closed
        if panel then panel:Hide(); driver:Hide() end
        return
    end
    -- asked by a subscriber while the engine is inside the scene: the scene is played out first
    if ns.Engine:IsInside() then run.stop = why or "stopped" return end
    local was = run
    run, world = nil, nil
    if panel then panel:Hide(); driver:Hide() end
    ns.Engine:Stage(nil)
    if ns.Alerts and ns.Alerts.OnTarget then ns.Alerts:OnTarget() end
    ns.Engine:Refresh()         -- the fight as it is, told again at once
    ns.Say(L["DUMMY_OFF_" .. (why or "stopped")])
    if why ~= "done" or was.only then return end
    for _, reason in ipairs({ "off", "unknown", "defensive" }) do
        local names = was.skipped[reason]
        if #names > 0 then
            ns.Say(L["DUMMY_LEFT_" .. reason]:format(#names > 8 and L.DUMMY_MANY:format(#names) or table.concat(names, ", ")))
        end
    end
end

-- /rb dummy            starts a run, or stops the one that is on
-- /rb dummy stop|next
-- /rb dummy <alert>    one alert's scene, over and over, until stopped
function Dummy:Command(arg)
    arg = (arg or ""):lower()
    if arg == "stop" or (arg == "" and run) then
        if run then self:Stop() else self:Stop(); ns.Say(L.DUMMY_NOT_ON) end
        return
    end
    if arg == "next" then
        if run then self:Next() else ns.Say(L.DUMMY_NOT_ON) end
        return
    end
    local only
    if arg ~= "" then
        only = find(arg)
        if not only then ns.Say(L.DUMMY_NO_SUCH:format(arg)) return end
    end
    local why = self:Start(only)
    if why then ns.Say(why) end
end

local ADDON, ns = ...

-- Rageborn: saved settings. Profiles are saved per account; each character points at one
-- (its own by default). What is saved is always merged over the defaults, so a setting
-- added in a later version appears without wiping what the player chose.
local U, Data = ns.U, ns.Data

local DB = {}
ns.DB = DB

local listeners = {}
local READY_RANGE = { minutes = { 1, 10 }, elixirs = { 1, 3 } }     -- the raid-ready check's numbers
local current      -- name of the profile in use
local charKey      -- "Name-Realm"
local watcher, waiting   -- the frame that hears talent changes; a switch waiting for combat to end

-- Where the alerts drawn as buttons go: reminders in a row under the character; under them one
-- row with the defensives filling leftwards from the middle and the offensives rightwards; the
-- target's debuffs at the foot. PITCH apart; the rows leave room for the timer under an icon.
local DEFAULTS_V = 18       -- the newest "once" step in repair
local GROUP_Y = { procs = 0, reminders = -150, defensives = -240, offensives = -240, lowHealth = 0, target = -330 }
local OLD_GROUP_Y = { reminders = -140, defensives = -200, offensives = -260, target = -320 }
local PITCH = 70
local BAR_PITCH = 200       -- the target's bars are wider than the pitch; side by side, as a second
                            -- row under -330 would leave a 768-high screen
-- The look every default follows (docs/procs/design.md, designed with ASTRA 6.3): four colours,
-- each with a meaning; one brightness; three sizes; calm until it matters.
local AMBER   = { 1, 0.66, 0.28 }       -- an attack you can press
local STEEL   = { 0.78, 0.84, 0.95 }    -- protection and upkeep
local BLOOD   = { 0.68, 0.04, 0.06 }    -- your Fury buffs and running offensives
local SCARLET = { 1, 0.20, 0.14 }       -- respond now
local ROLE = { overpower = AMBER, revenge = AMBER, execute = AMBER, victoryRush = AMBER, rageDump = AMBER,
               interrupt = SCARLET, lowHealth = SCARLET, fearBreak = SCARLET, racial = SCARLET, taunt = SCARLET }
local function role(def)
    if ROLE[def.key] then return ROLE[def.key] end
    if def.kind == "buff" or (def.group == "offensives" and def.kind == "active") then return BLOOD end
    return STEEL
end
local COLOR = { vignette = SCARLET }
-- Game art: each piece's tint brings it to the same brightness as the others (measured with
-- tools/proc_audit.py: 0.29 to 0.41, Gore Drinker darker on purpose), so the tints are the
-- role colours as that piece needs them, not the role colours themselves.
local ART_COLOR = { overpower = { 1, 0.75, 0.35 }, revenge = { 1, 0.66, 0.28 }, execute = { 1, 0.49, 0.21 },
                    victoryRush = { 0.83, 0.55, 0.23 }, interrupt = { 1, 0.4, 0.26 },
                    goreDrinker = { 1, 0.85, 0.85 }, enrage = { 1, 0.76, 0.64 },
                    battleShout = { 0.78, 0.84, 0.95 }, lowHealth = { 1, 0.2, 0.14 }, shieldWall = { 0.85, 0.92, 1 } }
-- drawn calm: about three quarters strength (the game draws its own overlays at 65 %)
local ART_OPACITY = { overpower = 0.68, revenge = 0.75, execute = 0.60, victoryRush = 0.75, interrupt = 0.75,
                      goreDrinker = 0.75, enrage = 0.71, battleShout = 0.68, lowHealth = 0.75, shieldWall = 0.75 }
-- a dark piece lifted by a second copy drawn as light
local ART_BOOST = { goreDrinker = 1, interrupt = 0.4 }
-- Art that would land on the same spot when several procs are up together is told apart close
-- to the character: by its side, and by its size. Three sizes: effects running on you (small),
-- counters, the kill reward and upkeep (medium), the finisher and danger (large).
local ART_SIDE = { overpower = "left", revenge = "right", goreDrinker = "left", enrage = "right" }
local SMALL, MEDIUM, LARGE = 0.65, 0.9, 1.25
local ART_SIZE = { goreDrinker = SMALL, enrage = SMALL, shieldWall = SMALL,
                   overpower = MEDIUM, revenge = MEDIUM, victoryRush = MEDIUM, battleShout = MEDIUM,
                   execute = LARGE, lowHealth = LARGE, interrupt = LARGE }
-- Gore Drinker's gems, under the feet whatever its size: -88 x 0.65 - 37 = 94 px under the centre
local GEM_Y = { goreDrinker = -37 }
-- what one version gave them instead: each further out or higher. Undone once (repair).
local OLD_ART_SPREAD = { goreDrinker = 0.75, revenge = 1.25, execute = 1.5, enrage = 1.75, shieldWall = 2 }
local OLD_ART_Y = { interrupt = 70, battleShout = 140 }
-- Version 15's art defaults, to tell a setting the player never touched from one they chose.
local OLD15 = {
    color = { overpower = { 0.78, 0.84, 0.95 }, shieldWall = { 0.78, 0.84, 0.95 }, revenge = { 1, 0.6, 0.25 },
              execute = { 1, 0.3, 0.2 }, goreDrinker = { 0.75, 0.5, 0.5 }, victoryRush = { 1, 0.35, 0.25 },
              interrupt = { 0.75, 0.62, 0.5 }, battleShout = { 0.6, 0.5, 1 }, lowHealth = { 1, 0.1, 0.08 } },
    size = { goreDrinker = 0.75, enrage = 0.75, execute = 1.3, shieldWall = 1.15, interrupt = 0.75, battleShout = 1.25 },
    grey = { overpower = true, shieldWall = true, revenge = true, execute = true, victoryRush = true, interrupt = true },
    glow = { revenge = { 1, 0.45, 0.2 }, execute = { 1, 0.25, 0.2 }, victoryRush = { 1, 0.55, 0.15 }, interrupt = { 0.8, 0.85, 0.95 },
             shieldBlock = { 0.8, 0.85, 0.95 }, shieldBlockUp = { 0.8, 0.85, 0.95 }, battleShout = { 1, 0.25, 0.2 },
             demoPull = { 0.85, 0.55, 0.3 }, demoShout = { 0.85, 0.55, 0.3 }, shieldWall = { 0.85, 0.8, 0.65 },
             lastStand = { 1, 0.9, 0.5 }, fearBreak = { 1, 0.45, 0.2 }, berserkerRage = { 1, 0.45, 0.2 }, taunt = { 0.5, 0.9, 0.3 },
             recklessness = { 1, 0.3, 0.15 }, deathWish = { 0.7, 0.35, 0.9 }, sweepingStrikes = { 1, 0.9, 0.3 },
             bloodrage = { 0.9, 0.15, 0.15 }, sunder = { 0.9, 0.6, 0.3 }, rend = { 0.9, 0.2, 0.2 }, thunderClap = { 0.6, 0.8, 1 }, clapPull = { 0.6, 0.8, 1 } },
}
local GLOW_GOLD = { 1, 0.85, 0.3 }      -- what every glow once was (repair)
-- The animated effect a spell's button wears by default (FxList.lua), as ASTRA assigned its
-- set (docs/fx/NOTES.md): Execute is on fire, Overpower is cut by a riposte, Revenge and the
-- shield are steel plate, Victory Rush and Rend bleed, Thunder Clap and the interrupt crackle,
-- and what has no theme of its own wears the laurel. The shouts get Fable's war cry. An alert
-- not named here, and every alert on a build without the effect, keeps the proc loop.
local GLOW_FX = { execute = "flames", overpower = "riposte", fearBreak = "riposte",
                  revenge = "steelGuard", shieldBlock = "steelGuard", sunder = "steelGuard",
                  victoryRush = "bloodletting", rend = "bloodletting", lowHealth = "bloodletting",
                  clapPull = "thunder", thunderClap = "thunder", interrupt = "thunder",
                  battleShout = "warcry", demoPull = "warcry", demoShout = "warcry",
                  rageDump = "laurel", taunt = "laurel", racial = "laurel" }
local GLOW_FX_V = 1         -- the newest "once" step for the effects in repair
-- game pieces greyed before the tint: their own colours would fight it
local ART_GREY = { overpower = true, shieldWall = true, revenge = true, execute = true,
                   victoryRush = true, interrupt = true, battleShout = true }
-- designs that are a plain shape around the icon: an empty outline without it
local ICON_SHAPE = { ring = true, square = true, frame = true, bar = true }

-- an effect that lasts on you: a cooldown you pressed or a buff that triggered
local function lasting(def) return (def.kind == "active" or def.kind == "buff") and def.proc ~= "queued" end

local function defaultStyle(def) return ns.Styles and ns.Styles.DefaultFor(def) or def.defaultStyle end
-- The default before the sigil set became it (marker 18): the alert's own game piece. The steps
-- in repair that bring older profiles up read them by it. before: which of the two is asked for.
local function gameStyle(def) return ns.Styles and ns.Styles.GameDefault(def) or def.defaultStyle end
local function styleFor(def, before) if before then return gameStyle(def) end return defaultStyle(def) end
-- art that stands around the character at the screen's centre: the alert's game piece or its sigil
local function aroundYou(style) return style == "gameArt" or style:find("^sigil:") ~= nil end
-- The kind of design a style is (Styles: family), told from its key: a saved profile is read
-- before the styles are there to ask.
local function familyOf(style)
    if style == "gameArt" or style:find("^art%d") then return "game" end
    if style:find("^paint:") then return "painted" end
    if style:find("^sigil:") then return "sigil" end
    return "shape"
end
DB.FamilyOf = familyOf
-- The one colour an alert had for every design, and its Grey, as the defaults gave them before
-- each kind of design had its own (repair: what a table that names neither had).
local function oldLook(def)
    local style = gameStyle(def)
    local art = style == "gameArt"
    return art and (ART_COLOR[def.key] or { 1, 1, 1 }) or COLOR[style] or role(def), art and ART_GREY[def.key] or false
end
-- drawn as a button in its group's row: not art around the character, not the screen's edges,
-- not glow-only
local function inRow(def, before)
    local style = styleFor(def, before)
    return not aroundYou(style) and style ~= "vignette" and def.defaultOpacity ~= 0
end

-- (A build without the effects' list leaves the profile's marker unset: the step below then
-- waits for a build that has them.)
local function hasFx() return #(ns.FxList or {}) > 0 end
local function glowStyle(key)
    for _, fx in ipairs(ns.FxList or {}) do
        if fx.key == GLOW_FX[key] then return fx.key end
    end
    return "procLoop"
end

-- x: its place in the row (profileDefaults); without one, the middle.
-- A sigil stands where the alert's game piece does, at that piece's size, opacity and side: the
-- set was drawn to them, so both kinds of art share these defaults.
local function alertDefaults(def, x, before)
    local style = styleFor(def, before)
    local art = aroundYou(style)
    local rc = role(def)
    -- One colour per kind of design (Styles: family), so a colour picked for one kind doesn't
    -- follow the alert to another. Game art takes its piece's own tint; everything else
    -- (borders, bars, the screen's edge, a tinted sigil or painted piece) its role's colour.
    local function rgb(c) return { r = c[1], g = c[2], b = c[3] } end
    local colors = { game = rgb(ART_COLOR[def.key] or rc), shape = rgb(COLOR[style] or rc), sigil = rgb(rc), painted = rgb(rc) }
    -- art overlays sit around the screen centre; the others line up in a row per group
    local centred = art or style == "vignette"
    local running = def.kind == "buff" or def.kind == "active"      -- nothing to press: no button glow
    x = not centred and x or 0
    return {
        enabled = def.defaultOn, style = style,
        colors = colors, size = art and ART_SIZE[def.key] or 1,
        opacity = art and ART_OPACITY[def.key] or 1,
        boost = art and ART_BOOST[def.key] or 0,        -- game art: a second copy drawn as light, to lift a dark piece
        onScreen = def.defaultOpacity ~= 0,   -- false: sound and button glow only
        x = x, y = centred and 0 or GROUP_Y[def.group] or 0, spread = 1,
        gemX = 0, gemY = art and GEM_Y[def.key] or 0,   -- the stack gems' own place: an offset from where the design puts them
        side = ART_SIDE[def.key] or "both", recolor = art and ART_GREY[def.key] or false,   -- two-sided art: which side; game art: grey it before the tint
        tintSigil = false,                -- sigil art: wear the alert's sigil colour instead of the piece's own
        tintPainted = false,              -- painted art: greyed and tinted instead of its own colours
        place = "auto",                   -- painted art: "auto" (as designed) | "sides" | "top"
        -- only the effect; profile.iconAll / timerAll switch the icon / timer on everywhere
        showIcon = ICON_SHAPE[style] or false, showName = false,
        showTimer = lasting(def) and not art,     -- a lasting effect counts down on its icon; art stays bare
        fadeOut = lasting(def) and not art,       -- and dims as its time runs out; art holds steady
        pulse = def.kind == "usable",             -- what you can press pulses; buffs, shields and reminders hold still
        sound = "none", combatOnly = def.combatOnly or false,
        glow = not running, glowStyle = glowStyle(def.key), glowColor = { r = rc[1], g = rc[2], b = rc[3] },
        glowOpacity = rc == SCARLET and 0.85 or 0.65,
        glowTint = false,                 -- an effect: wear the glow colour instead of its own colours
        stanceHint = true, threshold = def.defaultThreshold or 0,
    }
end

-- before: as they were until the sigil set became the default design (for repair's older steps).
local function profileDefaults(before)
    local p = { preset = "standard", enabled = true, scale = 1, iconAll = false, timerAll = false, defaultsV = DEFAULTS_V, sounds = false, critSound = "none", critChannel = "Master", glowEveryMacroSpell = false, knownOnly = false, macroScope = "character", consPatch = "now", window = { x = 0, y = 0, scale = 1, headFont = "friz", textFont = "arial" }, minimap = { angle = 200, hide = false }, alerts = {} }
    -- The raid-ready check (Ready.lua): off until the player wants it, like every alert. What it
    -- looks at, how many elixirs that count it asks for, under how many minutes a buff is "about
    -- to run out", whether a 5-man group counts, whether the main hand needs a stone (not when a
    -- shaman's totem puts Windfury on it), and where its warning stands.
    p.ready = { enabled = false, flask = true, elixir = true, food = true, weapon = true, elixirs = 2,
                minutes = 5, party = false, mainHand = true, x = 0, y = 230 }
    -- A row fills from the middle outwards, the alerts that start switched on first, so what
    -- most players see sits together. Reminders and the target's row go left and right in turn.
    local index, place = {}, {}
    for pass = 1, 2 do
        for _, def in ipairs(Data.ALERTS) do
            if inRow(def, before) and (def.defaultOn == true) == (pass == 1) then
                local i = (index[def.group] or 0) + 1
                index[def.group] = i
                if def.group == "defensives" then place[def.key] = -PITCH * (i - 0.5)
                elseif def.group == "offensives" then place[def.key] = PITCH * (i - 0.5)
                else
                    local pitch = def.group == "target" and styleFor(def, before) == "bar" and BAR_PITCH or PITCH
                    place[def.key] = (i % 2 == 1 and -1 or 1) * pitch * (math.ceil(i / 2) - 0.5)
                end
            end
        end
    end
    for _, def in ipairs(Data.ALERTS) do p.alerts[def.key] = alertDefaults(def, place[def.key], before) end
    if hasFx() then p.glowFx = GLOW_FX_V end
    return p
end
DB.Defaults = function() return profileDefaults() end

-- Presets: which alerts are on. Everything else stays as the player has it (ApplyPreset) or
-- at the defaults (Create). "standard" is each alert's own default; "empty" is nothing.
-- A key this version has no alert for is skipped; an alert not named here is off.
local function set(...)
    local s = { battleShout = true, interrupt = true, victoryRush = true, racial = true, fearBreak = true, lowHealth = true }
    for _, key in ipairs({ ... }) do s[key] = true end
    return s
end
DB.PRESETS = { "standard", "arms", "fury", "prot", "empty" }
-- A profile the player didn't start from a preset or a copy (the first one on a new
-- character, a reset, New without a preset) has every alert off: installing the addon
-- changes nothing on screen until the player switches on what they want.
DB.FIRST_PRESET = "empty"
DB.PRESET_ALERTS = {
    arms = set("overpower", "execute", "rend", "sweepingStrikes", "recklessness", "retaliation"),
    fury = set("execute", "deathWish", "recklessness", "berserkerRage", "bloodrage", "rageDump", "queued", "goreDrinker", "enrage", "recklessSwings"),
    prot = set("revenge", "shieldBlock", "shieldBlockUp", "sunder", "taunt", "thunderClap", "demoPull", "clapPull",
               "shieldWall", "lastStand"),
    empty = {},
}

local function isPreset(key) return key == "standard" or DB.PRESET_ALERTS[key] ~= nil end

local function applyPreset(profile, key)
    local on = DB.PRESET_ALERTS[key]
    profile.preset = key        -- remembered: an alert a later version adds follows it (repair)
    for _, def in ipairs(Data.ALERTS) do
        local alert = profile.alerts[def.key]
        if on then alert.enabled = on[def.key] == true else alert.enabled = def.defaultOn and true or false end
    end
end

local function trim(name)
    if type(name) ~= "string" then return nil end
    name = name:match("^%s*(.-)%s*$")
    return name ~= "" and name or nil
end

local function changed()
    for _, fn in ipairs(listeners) do fn() end
end

-- the same settings, whatever tables hold them
local function alike(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not alike(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- A profile that can be used: a table, with everything the defaults have. store: where the
-- profile is kept when that is not the saved settings (Export works on a copy). before: a text
-- written by a version whose default design was the game piece, whatever marker it carries
-- (Import).
local function repair(name, store, before)
    local db = store or RagebornDB
    if type(db.profiles[name]) ~= "table" then db.profiles[name] = {} end
    -- a marker that is not a number (a file edited by hand) would stop everything below: such a
    -- profile counts as up to date, so nothing the player set is "brought up" a second time
    local marker = db.profiles[name].defaultsV
    if marker ~= nil and (type(marker) ~= "number" or marker ~= marker or marker == math.huge or marker == -math.huge) then
        db.profiles[name].defaultsV = DEFAULTS_V      -- 1e999 too: a text can't carry it, and its reader would start from the first step
    end
    -- settings saved by an older version, before the defaults fill the gaps
    local saved = db.profiles[name].alerts
    if saved ~= nil and type(saved) ~= "table" then db.profiles[name].alerts, saved = nil, nil end
    -- An alert this version adds is off in a profile made from a preset that doesn't name it
    -- ("empty" stays empty); in a profile on the standard set it takes its own default.
    -- A profile from before the preset was remembered: it is the preset whose alerts are exactly
    -- the ones it has on, if there is one. Only for a profile the game saved whole (a handful of
    -- settings, as in a text someone shared, says nothing about a preset).
    if type(saved) == "table" and db.profiles[name].preset == nil then
        local whole = 0
        for _, a in pairs(saved) do
            if type(a) == "table" and type(a.enabled) == "boolean" then whole = whole + 1 end
        end
        for _, key in ipairs(whole >= 10 and DB.PRESETS or {}) do
            local named, same = DB.PRESET_ALERTS[key], true
            for _, def in ipairs(named and Data.ALERTS or {}) do
                local a = saved[def.key]
                if type(a) == "table" and (a.enabled == true) ~= (named[def.key] == true) then same = false break end
            end
            if named and same then db.profiles[name].preset = key break end
        end
    end
    local on = DB.PRESET_ALERTS[db.profiles[name].preset]
    local lost = saved == nil and on        -- the alerts are gone from a preset's profile: its set again
    if type(saved) == "table" and on then
        for _, def in ipairs(Data.ALERTS) do
            if saved[def.key] == nil then saved[def.key] = { enabled = on[def.key] == true } end
        end
    end
    -- Profiles from the first betas showed icon and timer on everything and drew cooldowns as
    -- rings. Once, bring them to the defaults the owner settled on after seeing it in game:
    -- the effect only, squares for cooldowns. What the player changes afterwards is kept.
    if type(saved) == "table" and db.profiles[name].defaultsV == nil then
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def then
                local fresh = alertDefaults(def, nil, true)
                a.showIcon, a.showTimer, a.showName = fresh.showIcon, false, false
                if a.style == "ring" and def.defaultStyle == "square" then a.style = "square" end
            end
        end
    end
    -- The modern painted pieces gave way to the game's own overlay art. Once, an alert still on
    -- one takes its new default; a shape, game piece or legacy piece the player chose stays.
    -- (Markers 4 to 7: an alert already on its game piece takes that piece's new colour once.)
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 7 then
        local defaults = profileDefaults(true).alerts     -- with each alert's own place in its row
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def and type(a.style) == "string"
                and a.style:find("^paint:") and not a.style:find("^paint:legacy_") then
                local fresh = defaults[key]
                -- the game piece sits where the painted one did: the player's place and icon stay.
                -- Only a shape (this client lacks the file) needs its own place in the row.
                if fresh.style ~= "gameArt" then a.x, a.y, a.showIcon = fresh.x, fresh.y, fresh.showIcon end
                a.style, a.color, a.recolor = fresh.style, nil, fresh.recolor       -- no colour: the default's
            elseif type(a) == "table" and def and a.style == "gameArt" and defaults[key].style == "gameArt" then
                a.color, a.recolor = nil, defaults[key].recolor
            end
        end
    end
    -- Every glow was gold. Once, a glow still gold takes its spell's colour; one the player
    -- recoloured stays.
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 8 then
        for _, a in pairs(saved) do
            local c = type(a) == "table" and a.glowColor
            if type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number"
                and math.abs(c.r - GLOW_GOLD[1]) + math.abs(c.g - GLOW_GOLD[2]) + math.abs(c.b - GLOW_GOLD[3]) < 0.01 then
                a.glowColor = nil       -- the merge below fills in the new default
            end
        end
    end
    -- Battle Shout's reminder became combat-only by default. Once, a saved one follows; ticked
    -- off again afterwards, it stays off.
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 9 and type(saved.battleShout) == "table" then
        saved.battleShout.combatOnly = true
    end
    -- Reminders took the square the cooldowns have, in place of the frame. Once, one still on
    -- the frame follows.
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 10 then
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def and def.group == "reminders" and a.style == "frame" then a.style = "square" end
        end
    end
    -- Lasting effects show their time left by default. Once, the saved ones follow.
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 12 then
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def and lasting(def) then a.showTimer = true end
        end
    end
    -- The button rows were laid out anew. Once, a button still on the old grid (its group's old
    -- row, a half-step of the pitch across) takes its new place; one the player dragged stays.
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 13 then
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def and inRow(def, true) and type(a.x) == "number" and a.y == OLD_GROUP_Y[def.group] and a.x % 35 == 0 then
                a.x, a.y = nil, nil
            end
        end
    end
    -- Procs drew on top of each other; they are now told apart by side and size. Once, art
    -- still as it came (or as the one version that pushed it outwards left it) takes the new
    -- side and size; a side, size, spread or place the player chose stays.
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 14 then
        for key, a in pairs(saved) do
            if type(a) == "table" then
                if a.spread == OLD_ART_SPREAD[key] then a.spread = nil end
                if a.y == OLD_ART_Y[key] and a.x == 0 then a.y = nil end
                if ART_SIZE[key] and a.size == 1 then a.size = nil end
                if ART_SIDE[key] and a.side == "both" then a.side = nil end
            end
        end
    end
    -- "Demo Shout on target" became "Demo Shout missing": the opposite alert, so it starts off
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 15 and type(saved.demoShout) == "table" then
        saved.demoShout.enabled = false
    end
    -- One look for every proc (docs/procs/design.md): colours by role, one brightness, three
    -- sizes, calmer glows. Once, each setting still as version 15 gave it takes the new default;
    -- anything the player chose (a colour, a size, a side, an opacity, a switch) stays.
    if type(saved) == "table" and (db.profiles[name].defaultsV or 0) < 16 then
        local function same(c, old)
            return type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number"
                and math.abs(c.r - old[1]) + math.abs(c.g - old[2]) + math.abs(c.b - old[3]) < 0.01
        end
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def then
                local art = gameStyle(def) == "gameArt" and a.style == "gameArt"
                local was = lasting(def)
                if art then
                    local untouched = same(a.color, OLD15.color[key] or { 1, 1, 1 }) and a.recolor == (OLD15.grey[key] or false)
                    if untouched then a.color, a.recolor = nil, nil end
                    if a.size == (OLD15.size[key] or 1) then a.size = nil end
                    if a.opacity == 1 and untouched then a.opacity = nil end
                    if a.showTimer == was then a.showTimer = nil end
                    if a.fadeOut == was then a.fadeOut = nil end
                    if (a.gemY or 0) == 0 and (a.gemX or 0) == 0 then a.gemY = nil end
                elseif a.style == gameStyle(def) and same(a.color, COLOR[a.style] == SCARLET and { 1, 0.1, 0.1 } or { 1, 0.82, 0.2 }) then
                    a.color = nil           -- a border or bar still gold: its role's colour
                end
                if a.pulse == (not was) then a.pulse = nil end
                if same(a.glowColor, OLD15.glow[key] or GLOW_GOLD) then
                    a.glowColor = nil
                    if a.glowOpacity == 1 then a.glowOpacity = nil end
                    if a.glow == true then a.glow = nil end
                end
            end
        end
    end
    -- An alert had one colour for every design; now each kind of design has its own. Once, the
    -- saved colour goes to the kind the alert is drawn in, so nothing on screen changes. A sigil
    -- or painted piece that wore its own colours never showed it: there it was the game piece's.
    -- Painted art's Tint was the game piece's Grey too: it becomes Tint, and Grey its default.
    -- A setting the table lacks (a shared text names only what was changed) is read as the
    -- default it had then, and only what differs from today's default is written.
    -- An alert that has the one colour and none per kind is carried over whatever the marker
    -- says: a marker that was no number counts as up to date, and an older version keeps this
    -- version's marker on a text it reads while it drops the colours per kind.
    if type(saved) == "table" then
        local behind = (db.profiles[name].defaultsV or 0) < 17
        local defaults
        local function channel(v, old) return math.max(0, math.min(1, type(v) == "number" and v or old)) end
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def and (behind or (a.color ~= nil and a.colors == nil)) then
                defaults = defaults or profileDefaults().alerts
                local was, grey = oldLook(def)
                local style = type(a.style) == "string" and a.style or gameStyle(def)
                local family = familyOf(style)
                local c = type(a.color) == "table" and a.color or {}
                local r, g, b = channel(c.r, was[1]), channel(c.g, was[2]), channel(c.b, was[3])
                if type(a.recolor) == "boolean" then grey = a.recolor end
                if type(a.colors) ~= "table" then a.colors = {} end
                -- a kind that already has a colour (a profile carried over before) keeps it
                local function put(f)
                    local now = defaults[key].colors[f]
                    if type(a.colors[f]) ~= "table" and math.abs(r - now.r) + math.abs(g - now.g) + math.abs(b - now.b) > 1e-9 then
                        a.colors[f] = { r = r, g = g, b = b }
                    end
                end
                put(family)
                -- a design this client lacks is drawn as a ring (Styles.Resolve): a shape
                if ns.Styles and not ns.Styles.Get(style) then put("shape") end
                if family == "sigil" and a.tintSigil ~= true or family == "painted" and not grey then put("game") end
                if family == "painted" and a.tintPainted == nil then a.tintPainted, a.recolor = grey, nil end
            end
        end
    end
    -- the one colour itself is gone, also one an older version wrote back in the meantime
    for _, a in pairs(type(saved) == "table" and saved or {}) do
        if type(a) == "table" then a.color = nil end
    end
    -- The sigil set became the default design of every alert that has a piece in it. Once: an
    -- alert that is on keeps the design it is drawn in (a table that names none had the default
    -- of before: its game piece, or a shape on a client without that file), so nothing on screen
    -- changes; one that is off and still as the defaults made it takes the sigil, to come on in
    -- the new look. An alert the table doesn't name at all was at its defaults: on in the
    -- standard set, so it keeps its design as well.
    -- Where the defaults of before differ in more than the design (a shape has its place in a
    -- row, its icon and timer; the row's other buttons stand further out), an alert that keeps
    -- its look gets what the table lacks from them, and one that takes the sigil gives up what
    -- is still as they had it.
    local behind = before or (db.profiles[name].defaultsV or 0) < 18
    -- (a saved profile whose alerts are gone, or hold something that is no alert, is still that
    -- older profile: what comes back on comes back as it was drawn. Without a marker and not
    -- from a text, it was never saved: a new profile.)
    if saved == nil and behind and (before or db.profiles[name].defaultsV ~= nil) then
        saved = {}
        db.profiles[name].alerts = saved
        for _, def in ipairs(lost and Data.ALERTS or {}) do saved[def.key] = { enabled = lost[def.key] == true } end
    end
    if type(saved) == "table" and behind then
        local now, old = profileDefaults().alerts, profileDefaults(true).alerts
        local function same(v, d)
            if v == nil then return true end
            if type(d) ~= "table" then return v == d end
            return type(v) == "table" and same(v.r, d.r) and same(v.g, d.g) and same(v.b, d.b)
        end
        for _, def in ipairs(Data.ALERTS) do
            local key = def.key
            local d, o = now[key], old[key]
            if saved[key] ~= nil and type(saved[key]) ~= "table" then saved[key] = nil end
            local a = saved[key]
            local kind = familyOf(o.style)
            local switch = false
            if d.style ~= o.style then
                local shown = a and a.enabled
                if type(shown) ~= "boolean" then shown = d.enabled end
                local style = a and type(a.style) == "string" and a.style or o.style
                local untouched = a == nil or (same(a.size, o.size) and same(a.opacity, o.opacity) and same(a.side, o.side)
                    and same(a.spread, o.spread) and same(a.boost, o.boost) and same(a.recolor, o.recolor)
                    and same(a.x, o.x) and same(a.y, o.y) and same(a.gemX, o.gemX) and same(a.gemY, o.gemY)
                    and (type(a.colors) ~= "table" or same(a.colors[kind], o.colors[kind])))
                switch = not shown and style == o.style and untouched
                if not switch then
                    if not a then a = {}; saved[key] = a end
                    a.style = style
                end
            end
            if switch then
                for k, v in pairs(a or {}) do
                    if k == "colors" and type(v) == "table" then
                        for f, c in pairs(v) do
                            if o.colors[f] and alike(c, o.colors[f]) and not alike(c, d.colors[f]) then v[f] = nil end
                        end
                    elseif k ~= "enabled" and o[k] ~= nil and alike(v, o[k]) and not alike(v, d[k]) then
                        a[k] = nil      -- the merge below fills in the sigil's
                    end
                end
            else
                for k, v in pairs(o) do
                    if k == "colors" then
                        for f, c in pairs(v) do
                            local has = a and type(a.colors) == "table" and a.colors[f] ~= nil
                            if not has and not alike(c, d.colors[f]) then
                                if not a then a = {}; saved[key] = a end
                                if type(a.colors) ~= "table" then a.colors = {} end
                                a.colors[f] = { r = c.r, g = c.g, b = c.b }
                            end
                        end
                    elseif k ~= "enabled" and (a == nil or a[k] == nil) and type(v) ~= "table" and v ~= d[k] then
                        if not a then a = {}; saved[key] = a end
                        a[k] = v
                    end
                end
            end
        end
    end
    db.profiles[name].defaultsV = math.max(DEFAULTS_V, db.profiles[name].defaultsV or 0)    -- a newer version's marker stays
    -- The effects are new. Once, a button glow still on the proc loop every alert began with
    -- (or with no style saved at all) takes its spell's effect; a style the player picked
    -- stays. (A marker of its own: the effects came after version 16's look and have nothing
    -- to do with it.)
    local fxV = db.profiles[name].glowFx
    if hasFx() and type(saved) == "table" and (type(fxV) ~= "number" or fxV < GLOW_FX_V) then
        for key, a in pairs(saved) do
            local def = Data.BY_KEY[key]
            if type(a) == "table" and def and (a.glowStyle == "procLoop" or a.glowStyle == nil) then
                a.glowStyle = nil       -- the merge below fills in the new default
                -- A colour the player gave the glow must still show: the effect wears it (Tint;
                -- a profile that has not met the effects holds no Tint the player chose).
                -- A glow still in its spell's own colour gets the effect in the effect's colours.
                local c, rc = a.glowColor, role(def)
                if glowStyle(key) ~= "procLoop" and type(c) == "table"
                    and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number"
                    and math.abs(c.r - rc[1]) + math.abs(c.g - rc[2]) + math.abs(c.b - rc[3]) > 0.01 then
                    a.glowTint = true
                end
            end
        end
    end
    if hasFx() then db.profiles[name].glowFx = math.max(GLOW_FX_V, type(fxV) == "number" and fxV or 0) end
    for key, a in pairs(type(saved) == "table" and saved or {}) do
        local def = Data.BY_KEY[key]
        if type(a) == "table" and def then
            -- "Show on screen" used to be opacity 0: what the player set decides, not the default
            if a.onScreen == nil and type(a.opacity) == "number" then a.onScreen = a.opacity ~= 0 end
            -- an alert that gained a threshold was saved with 0: take the new default
            if def.defaultThreshold and a.threshold == 0 then a.threshold = nil end
        end
    end
    U.DeepMerge(db.profiles[name], profileDefaults())
    -- the raid-ready check counts in whole minutes and whole elixirs, within what its page offers
    local ready = db.profiles[name].ready
    for key, range in pairs(READY_RANGE) do
        local v = ready[key]
        if type(v) ~= "number" or v ~= v then v = profileDefaults().ready[key] end
        ready[key] = math.max(range[1], math.min(range[2], math.floor(v + 0.5)))
    end
    if lost then
        for _, def in ipairs(Data.ALERTS) do db.profiles[name].alerts[def.key].enabled = lost[def.key] == true end
    end
end

function DB:Init(key)
    charKey = key
    if type(RagebornDB) ~= "table" then RagebornDB = {} end
    local db = RagebornDB
    db.version = 1
    if type(db.profiles) ~= "table" then db.profiles = {} end
    if type(db.chars) ~= "table" then db.chars = {} end
    local name = db.chars[key]
    if type(name) ~= "string" or db.profiles[name] == nil then name = key end
    db.chars[key] = name
    current = name
    DB.fresh = db.profiles[name] == nil         -- a character the addon hasn't seen: everything starts off
    repair(name)
    if DB.fresh then applyPreset(db.profiles[name], DB.FIRST_PRESET) end
    -- which profile each talent tree uses, per character
    if type(db.specs) ~= "table" then db.specs = {} end
    if type(db.lastSpec) ~= "table" then db.lastSpec = {} end
    if type(db.specs[key]) ~= "table" then db.specs[key] = {} end
    if type(db.casts) ~= "table" then db.casts = {} end
    if type(db.casts[key]) ~= "table" then db.casts[key] = {} end
    if not watcher and CreateFrame then
        watcher = CreateFrame("Frame")
        for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED",
                                 "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_REGEN_ENABLED" }) do
            pcall(watcher.RegisterEvent, watcher, event)      -- not every client has every event
        end
        watcher:SetScript("OnEvent", function(_, event)
            if event ~= "PLAYER_REGEN_ENABLED" or waiting then DB:SpecSwitch() end
        end)
    end
end

-- When this character last cast each alert spell, in server time (Engine:Restore).
function DB:Casts() return RagebornDB.casts[charKey] end

function DB:Current() return current end
function DB:Profile() return RagebornDB.profiles[current] end

-- The settings of one alert, or nil for a key this version doesn't have.
function DB:Alert(key)
    if not Data.BY_KEY[key] then return nil end
    return RagebornDB.profiles[current].alerts[key]
end

function DB:List()
    local names = {}
    for name in pairs(RagebornDB.profiles) do names[#names + 1] = name end
    table.sort(names)
    return names
end

function DB:Use(name)
    if RagebornDB.profiles[name] == nil then return false, "ERR_NO_PROFILE" end
    current = name
    RagebornDB.chars[charKey] = name
    repair(name)
    changed()
    return true
end

-- A new profile: a copy of copyFrom, else the defaults with the preset's alerts switched on.
function DB:Create(name, copyFrom, preset)
    name = trim(name)
    if not name then return false, "ERR_NAME_EMPTY" end
    local profiles = RagebornDB.profiles
    if profiles[name] ~= nil then return false, "ERR_NAME_TAKEN" end
    if copyFrom ~= nil and profiles[copyFrom] == nil then return false, "ERR_NO_PROFILE" end
    if preset ~= nil and not isPreset(preset) then return false, "ERR_NO_PRESET" end
    profiles[name] = copyFrom and U.DeepCopy(profiles[copyFrom]) or {}
    repair(name)
    if not copyFrom then applyPreset(profiles[name], preset or DB.FIRST_PRESET) end
    changed()
    return true
end

-- Switches the current profile's alerts on and off as the preset says; nothing else changes.
function DB:ApplyPreset(key)
    if not isPreset(key) then return false, "ERR_NO_PRESET" end
    applyPreset(RagebornDB.profiles[current], key)
    changed()
    return true
end

-- Every character's talent choice that names `old` now names `new` (nil: nothing).
local function remap(old, new)
    for _, map in pairs(RagebornDB.specs or {}) do
        if type(map) == "table" then
            for spec, name in pairs(map) do if name == old then map[spec] = new end end
        end
    end
end

function DB:Rename(old, new)
    local profiles = RagebornDB.profiles
    if profiles[old] == nil then return false, "ERR_NO_PROFILE" end
    new = trim(new)
    if not new then return false, "ERR_NAME_EMPTY" end
    if profiles[new] ~= nil then return false, "ERR_NAME_TAKEN" end
    profiles[new], profiles[old] = profiles[old], nil
    for char, name in pairs(RagebornDB.chars) do
        if name == old then RagebornDB.chars[char] = new end
    end
    if current == old then current = new end
    remap(old, new)
    changed()
    return true
end

function DB:Delete(name)
    if RagebornDB.profiles[name] == nil then return false, "ERR_NO_PROFILE" end
    if name == current then return false, "ERR_PROFILE_IN_USE" end
    RagebornDB.profiles[name] = nil
    -- characters that used it fall back to their own profile at their next login (Init)
    for char, used in pairs(RagebornDB.chars) do
        if used == name then RagebornDB.chars[char] = nil end
    end
    remap(name, nil)
    changed()
    return true
end

function DB:Reset()
    RagebornDB.profiles[current] = profileDefaults()
    applyPreset(RagebornDB.profiles[current], DB.FIRST_PRESET)
    changed()
end

function DB:OnChange(fn) listeners[#listeners + 1] = fn end

----------------------------------------------------------------------
-- A profile per talent tree. spec = "arms" | "fury" | "prot" (Detect.Spec).
----------------------------------------------------------------------
-- The profile this character uses for the tree, or nil (none chosen, or it was deleted).
function DB:SpecProfile(spec)
    local name = RagebornDB.specs[charKey][spec]
    if type(name) == "string" and RagebornDB.profiles[name] ~= nil then return name end
    return nil
end

function DB:SetSpecProfile(spec, name)
    RagebornDB.specs[charKey][spec] = name
    RagebornDB.lastSpec[charKey] = nil      -- a new choice applies at the next login or talent change
end

-- Switches to the profile chosen for the character's talents; in combat it waits for the
-- end of the fight. true when it switched.
function DB:SpecSwitch()
    local D = ns.Detect
    local spec = D and D.Spec()
    local retry = waiting
    waiting = false
    if not spec then return false end
    -- Only when the spec changes: a profile the player picked by hand stays until then.
    local seen = RagebornDB.lastSpec
    if seen[charKey] == spec and not retry then return false end
    local name = self:SpecProfile(spec)
    if name and name ~= current and D.InCombat() == true then waiting = true return false end
    seen[charKey] = spec
    if not name or name == current then return false end
    self:Use(name)
    if ns.Say then ns.Say(ns.L.SPEC_SWITCHED:format(name)) end
    return true
end

----------------------------------------------------------------------
-- A profile as text: "RB1:" and the table written as (key=value,...), with 'text', numbers,
-- t and f. Printable ASCII only. Reading it never runs anything: the text is walked letter
-- by letter, and only what the defaults also have, with the same type, is kept.
-- The text holds what differs from the defaults (the profile's preset deciding which alerts
-- are on), so it is short enough to paste into a chat message; reading it fills in the rest,
-- as it does for a profile saved by an older version. A text with everything in it, as
-- versions up to 0.4.2 wrote, reads the same way.
----------------------------------------------------------------------
local MAX_IMPORT, MAX_DEPTH = 65536, 8
local RANGE = { size = { 0.5, 2 }, spread = { 0.5, 2 }, scale = { 0.5, 2 }, opacity = { 0, 1 }, threshold = { 0, 100 },
                r = { 0, 1 }, g = { 0, 1 }, b = { 0, 1 }, x = { -5000, 5000 }, y = { -5000, 5000 },
                gemX = { -5000, 5000 }, gemY = { -5000, 5000 }, boost = { 0, 1 }, glowOpacity = { 0, 1 },
                minutes = READY_RANGE.minutes, elixirs = READY_RANGE.elixirs }      -- the raid-ready check

local function pack(v)
    local t = type(v)
    if t == "boolean" then return v and "t" or "f" end
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return nil end
        local s = ("%.14g"):format(v)
        return tonumber(s) == v and s or ("%.17g"):format(v)
    end
    if t == "string" then
        return "'" .. v:gsub("[^%w_:%.%-]", function(c) return ("%%%02X"):format(c:byte()) end) .. "'"
    end
    if t ~= "table" then return nil end
    local keys, parts = {}, {}
    for k in pairs(v) do
        if type(k) == "string" and k:find("^[%a_][%w_]*$") then keys[#keys + 1] = k end
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local s = pack(v[k])
        if s then parts[#parts + 1] = k .. "=" .. s end
    end
    return "(" .. table.concat(parts, ",") .. ")"
end

-- The value that starts at s[i] and the place after it; nil when the text is malformed.
local function parse(s, i, depth)
    local c = s:sub(i, i)
    if c == "t" then return true, i + 1 end
    if c == "f" then return false, i + 1 end
    if c == "'" then
        local text, stop = s:match("^'([%w_:%.%-%%]*)'()", i)
        if not text or text:gsub("%%%x%x", ""):find("%%") then return nil end
        return text:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end), stop
    end
    if c ~= "(" then
        local digits, stop = s:match("^(%-?[%d%.]+[eE]?[%+%-]?%d*)()", i)
        local n = digits and tonumber(digits)
        if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
        return n, stop
    end
    if depth > MAX_DEPTH then return nil end
    local t = {}
    i = i + 1
    if s:sub(i, i) == ")" then return t, i + 1 end
    while true do
        local key, at = s:match("^([%a_][%w_]*)=()", i)
        if not key then return nil end
        local v
        v, i = parse(s, at, depth + 1)
        if v == nil then return nil end
        t[key] = v
        c = s:sub(i, i)
        i = i + 1
        if c == ")" then return t, i end
        if c ~= "," then return nil end
    end
end

-- What of src the defaults also have. A value of another type than its default: nil (refuse).
local function fit(src, defaults)
    local out = {}
    for k, d in pairs(defaults) do
        local v = src[k]
        if v ~= nil then
            if type(v) ~= type(d) then return nil end
            if type(d) == "table" then
                v = fit(v, d)
                if not v then return nil end
            elseif type(d) == "number" then
                local r = RANGE[k] or { -1e6, 1e6 }
                v = math.max(r[1], math.min(r[2], v))
            elseif type(d) == "string" and #v > 64 then
                return nil
            end
            out[k] = v
        end
    end
    return out
end

-- What of v its default doesn't already say; nil when that is nothing. A colour goes whole
-- when any of it differs: half a colour laid over another version's default would be a
-- third colour. What the defaults don't have at all (an alert or a setting this version
-- dropped) is left out: no reader of this version would keep it.
local function changes(v, default)
    if type(v) ~= "table" then
        if v == default then return nil end
        return v
    end
    local out, whole, plain, any = {}, {}, true, false
    for k, d in pairs(default) do
        local x = v[k]
        whole[k] = x
        if type(x) == "table" or type(d) == "table" then plain = false end
        local c
        if type(d) == "table" and type(x) == "table" then c = changes(x, d) elseif x ~= d then c = x end
        if c ~= nil then out[k], any = c, true end
    end
    if not any then return nil end
    return plain and default.r ~= nil and whole or out
end

-- A colour to three decimals: finer than the screen's 255 steps, and a third the length of
-- what the colour picker hands over (0.81230002641677856).
local function round(c)
    for _, k in ipairs({ "r", "g", "b" }) do
        if type(c[k]) == "number" then c[k] = math.floor(c[k] * 1000 + 0.5) / 1000 end
    end
end

-- The profile as text. The settings window's place, size and fonts are not included.
-- What the text leaves out, its reader fills in from its own defaults: an alert the sender
-- never touched looks as that reader's version and client draw it (a client without a piece
-- of game art has another default design for it), as it would after an update.
function DB:Export(name)
    local saved = RagebornDB.profiles[name or current]
    if type(saved) ~= "table" then return nil, "ERR_NO_PROFILE" end
    -- a copy, brought up to date first: a profile no character has used since an update still
    -- has the older version's settings, which the defaults of this one can't be compared with
    local store = { profiles = { copy = U.DeepCopy(saved) } }
    repair("copy", store)
    local profile = store.profiles.copy
    for _, a in pairs(profile.alerts) do
        if type(a) == "table" then
            if type(a.glowColor) == "table" then round(a.glowColor) end
            for _, c in pairs(type(a.colors) == "table" and a.colors or {}) do     -- one per kind of design
                if type(c) == "table" then round(c) end
            end
        end
    end
    local defaults = profileDefaults()
    if isPreset(profile.preset) then applyPreset(defaults, profile.preset) end
    local shared = changes(profile, defaults) or {}
    shared.window, shared.minimap = nil, nil
    -- always said: the preset fills in the alerts the text leaves out, and the markers tell
    -- the reader that nothing here needs bringing up to date (repair): without the effects'
    -- one, a glow the sender put back on the proc loop would take its effect again. The
    -- alerts too, if only as "()": the text is then read the way a saved profile is, step by step.
    shared.preset, shared.defaultsV, shared.glowFx = profile.preset, profile.defaultsV, profile.glowFx
    shared.alerts = shared.alerts or {}
    -- An alert that is on and has a sigil names its design even when that is the default: a
    -- version from before the sigils were the default would draw its game piece instead. (One
    -- that is off is left to its reader, which keeps a profile with nothing on a line long.)
    for _, def in ipairs(Data.ALERTS) do
        local whole = profile.alerts[def.key]
        if whole.enabled == true and defaultStyle(def) ~= gameStyle(def) then
            shared.alerts[def.key] = shared.alerts[def.key] or {}
            shared.alerts[def.key].style = whole.style
        end
    end
    for key, a in pairs(shared.alerts) do
        local whole = profile.alerts[key]
        a.enabled = whole.enabled       -- an alert the text names says whether it is on: repair fills in only the ones it doesn't name
        if a.opacity ~= nil then a.onScreen = whole.onScreen end    -- repair takes an opacity without it for the old "Show on screen"
    end
    return "RB1:" .. pack(shared)
end

-- The saved profile of that name, or nil: to tell whether a name still means the same profile.
function DB:Named(name) return RagebornDB.profiles[name] end

-- A name no profile has: base, else "base 2", "base 3" ...
function DB:FreeName(base)
    base = trim(base) or "Profile"
    local name, n = base, 1
    while RagebornDB.profiles[name] ~= nil do
        n = n + 1
        name = base .. " " .. n
    end
    return name
end

-- Creates a new profile from text made by Export. Never overwrites one.
function DB:Import(name, text)
    name = trim(name)
    if not name then return false, "ERR_NAME_EMPTY" end
    local profiles = RagebornDB.profiles
    if profiles[name] ~= nil then return false, "ERR_NAME_TAKEN" end
    if type(text) ~= "string" or #text > MAX_IMPORT then return false, "ERR_IMPORT" end
    text = text:gsub("%s+", "")
    local version, body = text:match("^RB(%d+):(.*)$")
    if not version then return false, "ERR_IMPORT" end
    if version ~= "1" then return false, "ERR_IMPORT_VERSION" end
    local t, stop = parse(body, 1, 1)
    if type(t) ~= "table" or stop ~= #body + 1 then return false, "ERR_IMPORT" end
    t.window, t.minimap = nil, nil       -- where the window and minimap button are is the reader's own
    -- A text from before each kind of design had its own colour names one colour per alert: kept
    -- aside (fit knows only today's settings) and handed to repair, which puts it where it belongs.
    local legacy = {}
    for key, a in pairs(type(t.alerts) == "table" and t.alerts or {}) do
        if type(a) == "table" and a.color ~= nil and Data.BY_KEY[key] then      -- an alert this version lacks is left out anyway
            legacy[key] = type(a.color) == "table" and fit(a.color, { r = 1, g = 1, b = 1 })
            if not legacy[key] then return false, "ERR_IMPORT" end
        end
    end
    local profile = fit(t, profileDefaults())
    if not profile then return false, "ERR_IMPORT" end
    for key, c in pairs(legacy) do
        if type(profile.alerts) == "table" and profile.alerts[key] then profile.alerts[key].color = c end
    end
    -- This version's texts name the design of every alert that is on and has a sigil (Export).
    -- One that leaves it out was written when the game piece was the default, also by a version
    -- that kept this one's marker on a profile it was handed back: read as that version drew it.
    local before = false
    local on, named = DB.PRESET_ALERTS[profile.preset], type(profile.alerts) == "table" and profile.alerts or {}
    for _, def in ipairs(Data.ALERTS) do
        local a = type(named[def.key]) == "table" and named[def.key] or {}
        local shown = a.enabled
        if type(shown) ~= "boolean" then
            if on then shown = on[def.key] == true else shown = def.defaultOn == true end
        end
        if shown and a.style == nil and defaultStyle(def) ~= gameStyle(def) then before = true end
    end
    profiles[name] = profile
    repair(name, nil, before)
    changed()
    return true
end

local ADDON, ns = ...

-- Rageborn: decides which alerts are up.
-- Evaluate(key, now) answers from ns.Detect (the game) and from what the engine remembers:
--   windows  a proc opened by something we saw (the target dodged, you blocked, a kill)
--   actives  a cooldown you pressed, with the time it lasts
--   shout    when Battle Shout runs out, as last read or as estimated from your own cast
-- Subscribers are told when an alert appears, disappears, or changes what it shows.
local U, Data = ns.U, ns.Data

local Engine = {}
ns.Engine = Engine

local subscribers = {}
local windows, actives, last, told, recast, held, counted, known, picked
local guessed         -- a window opened in a group by a dodge timed with your attack: still perhaps not yours
local shoutExpiry      -- nil = missing
local target           -- its GUID; nil when there is none or the client hides it
local testing = false
local stage            -- a staged scene and its own memory (Dummy.lua); nil = the fight as it is

local AVOID = { DODGE = true, PARRY = true, BLOCK = true }
-- A debuff cast that the target dodged, parried or was missed by didn't land. The game says the
-- target avoided something in the same moment as the cast, in either order, but not what: an
-- auto-attack that misses in that moment undoes a cast that did land, and the reminder then
-- asks once too often rather than staying quiet when it shouldn't.
local FAILED = { DODGE = true, PARRY = true, MISS = true }
local SAME_MOMENT = 0.15
local landed, failedAt      -- the last single-target debuff counted { list, key, was, at }; the last avoid
local attackAt, dodgeAt     -- your last attack on the target (Data.ATTACKS); its last dodge not yet put down to you

local inside, later = false, {}     -- inside a staged scene; what was asked of the engine there, for when it is out
function Engine:Reset()
    if inside then later[#later + 1] = function() Engine:Reset() end return end
    windows, actives, last, told, recast, held, counted, known, picked = {}, {}, {}, {}, {}, {}, {}, {}, {}
    guessed = {}
    shoutExpiry, target, landed, failedAt, attackAt, dodgeAt = nil, nil, nil, nil, nil, nil
    testing = false
    stage = nil
end
Engine:Reset()

function Engine:Subscribe(fn) subscribers[#subscribers + 1] = fn end

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
-- The spells of an alert the character knows, highest ID first. Asked of the game once and
-- kept until the spellbook changes (Engine:OnSpells); callers must not change the list.
local function knownSpells(def)
    local list = known[def.key]
    if list then return list end
    list = {}
    local D = ns.Detect
    for i = #(def.spells or list), 1, -1 do
        if D.IsKnown(def.spells[i]) == true then list[#list + 1] = def.spells[i] end
    end
    known[def.key] = list
    return list
end

local function has(list, value)
    if not list then return false end
    for _, v in ipairs(list) do if v == value then return true end end
    return false
end

-- Whether a cast is one of your attacks on the target. By name, so every rank counts; the names
-- are asked of the game once it can give them.
local attackNames
local function isAttack(spellID)
    if has(Data.ATTACKS, spellID) then return true end
    if not attackNames then
        local names, any = {}, false
        for _, id in ipairs(Data.ATTACKS) do
            local name = U.SpellName(id)
            if type(name) == "string" then names[name] = true; any = true end
        end
        if not any then return false end
        attackNames = names
    end
    local name = U.SpellName(spellID)
    return type(name) == "string" and attackNames[name] == true
end

local function windowLeft(key, now)
    local closes = windows[key]
    if closes and now < closes then return closes - now, closes end
    return nil
end

-- The game's answer for the alert's spells: true, false, or nil when it can't be read.
-- "Not enough rage" counts as up only while we know the proc is open (procOpen).
local function gameUsable(spells, procOpen, needReady)
    local D = ns.Detect
    local anyAnswer = false
    for _, id in ipairs(spells) do
        local usable, lacksRage = D.Usable(id)
        if usable ~= nil then anyAnswer = true end
        if usable == true or (lacksRage == true and procOpen) then
            if not needReady or D.CooldownLeft(id) == 0 then return true, id end
        end
    end
    if anyAnswer then return false end
    return nil
end

----------------------------------------------------------------------
-- One evaluator per kind. Each returns shown, info (info only when shown).
----------------------------------------------------------------------
local function evalUsable(def, opt, spells, now)
    local D = ns.Detect
    local left, closes = windowLeft(def.key, now)
    -- a dodge in a group may be of someone else's attack: in a stance that can press it the
    -- game knows whether it was yours, and its answer alone decides
    if left and guessed[def.key] and def.stances and has(def.stances, D.Stance()) then left, closes = nil, nil end
    if not left and def.procBuff then       -- a buff that opens it (Bloodthrill for Overpower)
        local expires = D.PlayerBuff(def.procBuff)
        if type(expires) == "number" and expires > now then left, closes = expires - now, expires end
    end
    local procOpen = left ~= nil

    if def.proc == "targetCasting" and D.TargetCasting() ~= true then return false end
    if def.needsShield and not (D.HasShield() == true and D.InCombat() == true) then return false end
    if def.needs then       -- only the spells that would help with what is wrong now
        local wrong, helps = D.Afflictions() or {}, {}
        for _, id in ipairs(spells) do
            for _, kind in ipairs(def.needs[id] or {}) do
                if wrong[kind] then helps[#helps + 1] = id; break end
            end
        end
        if #helps == 0 then return false end
        spells = helps
    end
    if def.enemies then     -- worth pressing only on a pull, and not again while it is on them
        if D.InCombat() ~= true or (D.Enemies() or 0) < (opt.threshold or 2) then return false end
        if (recast[def.key] or 0) > now or D.TargetDebuff(def.spells) then return false end
    end
    if def.rage then        -- rage to spare and no swing ability queued yet
        if D.InCombat() ~= true or (D.Rage() or 0) < (opt.threshold or 0) then return false end
        local aoe, pick = (D.Enemies() or 0) >= 2, nil
        for _, id in ipairs(spells) do              -- highest rank first within each spell
            if D.IsQueued(id) == true then return false end
            if not has(def.aoe, id) then
                pick = pick or id
            elseif aoe and not has(def.aoe, pick) then
                pick = id
            end
        end
        return pick ~= nil, { spellID = pick }
    end
    if def.lost and not (D.InCombat() == true and D.TargetLost() == true) then return false end
    local needReady = def.proc == "targetCasting" or def.needsShield or def.ready

    local usable, id = gameUsable(spells, procOpen, needReady)
    -- kept through a moment the game can't be read: the spell it showed, not the first in the list
    if usable and id then picked[def.key] = id end
    local was = usable == nil and has(spells, picked[def.key]) and picked[def.key] or nil
    local info = { spellID = id or was or spells[1] }
    if left then info.remaining, info.expires, info.duration, info.estimated = left, closes, def.window, true end

    if usable == nil then usable = last[def.key] == true end   -- can't tell right now: keep
    if usable then return true, info end

    -- The proc is open but this stance can't press it. Shown with the stance hint on; an alert
    -- wanted in every stance (Overpower) is shown without it too, and the hint is then only the
    -- small stance icon. switchTo: the stance to switch to, for the glow (Glow.lua).
    if left and def.stances and (opt.stanceHint or def.anyStance) and not has(def.stances, D.Stance()) then
        info.switchTo = def.stances[1]
        if opt.stanceHint then info.hintStance = def.stances[1] end
        return true, info
    end
    return false
end

local function evalActive(def, opt, spells, now)
    if def.proc == "queued" then
        for _, id in ipairs(spells) do
            if ns.Detect.IsQueued(id) == true then return true, { spellID = id } end
        end
        return false
    end
    -- The effect itself, while the game shows it: its real time left, and gone when it ends early.
    -- Unreadable, or never seen for this press (an ID the client names differently): the estimate.
    -- "Not there" is believed only where the buff was seen for this press, in a fight or out of
    -- one: a client that shows your buffs out of a fight may answer nothing at all inside one.
    local a = actives[def.key]
    local expires, duration = ns.Detect.PlayerBuff(def.buffs or def.spells)
    local fighting = ns.Detect.InCombat() == true
    if type(expires) == "number" then
        if a then a.seen = fighting end
        if expires > now then
            return true, { spellID = spells[1], remaining = expires - now, expires = expires, duration = duration or def.duration }
        end
    elseif expires == nil and a and a.seen == fighting then
        actives[def.key] = nil
        return false
    end
    if a and now < a.start + a.duration then
        return true, { spellID = spells[1], remaining = a.start + a.duration - now, expires = a.start + a.duration,
                       duration = a.duration, estimated = true }
    end
    return false
end

-- Reads the shout while it can be read. Also done for a reminder that is not shown now (out of a
-- fight, when it is set to fights only): a shout someone gave you before the pull is then known
-- when the fight hides it.
local function observeShout(def, inCombat)
    local D = ns.Detect
    if D.Dead and D.Dead() == true then shoutExpiry = nil return end     -- death took it, whatever was reckoned
    local expires = D.PlayerBuff(def.spells)
    if expires then
        shoutExpiry = expires
    elseif expires == nil and not inCombat then
        shoutExpiry = nil              -- read out of combat and not there: it really is gone
    end                                -- hidden (false), or in combat: the last answer stands
end

local function evalReminder(def, opt, spells, now)
    local D = ns.Detect
    local inCombat = D.InCombat() == true
    observeShout(def, inCombat)
    if D.Quiet() == true then return false end
    local left = shoutExpiry and (shoutExpiry - now) or nil
    if left and left > (opt.threshold or 0) then return false end
    local info = { spellID = spells[1], dim = not inCombat }
    if left and left > 0 then info.remaining, info.expires, info.duration = left, shoutExpiry, def.duration end
    return true, info
end

local function evalLowHealth(def, opt)
    local D = ns.Detect
    local hp = D.HealthPct("player")
    -- Hidden in a fight: the alert is up but veiled, and the client itself lets it through while
    -- health is under the threshold (Alerts, Detect.HealthAlpha). No sound or button glow then.
    local veiled = hp == nil and D.InCombat() == true or nil
    if not veiled and (not hp or hp >= (opt.threshold or 0)) then return false end
    for _, key in ipairs(def.defensives or {}) do
        for _, id in ipairs(knownSpells(Data.BY_KEY[key])) do
            if D.CooldownLeft(id) == 0 then return true, { spellID = id, health = hp, veiled = veiled, threshold = opt.threshold } end
        end
    end
    return false
end

-- What your own casts put on an enemy, for when its debuffs can't be read: one list per target
-- (by GUID; "?" while that is hidden too), and one for area spells, which land on all of them.
-- shortcut: a cast from outside your group isn't seen, nor is a debuff dispelled early. Upgrade if the client
-- lets an addon read a target's debuffs in a fight.
local function counts(def, make, scope)
    scope = scope or (def.area and "all") or target or "?"
    if not counted[scope] and make then counted[scope] = {} end
    return counted[scope]
end

local function evalDebuff(def, opt, spells, now)
    local D = ns.Detect
    local stacks, expires = D.TargetDebuff(def.spells)
    local list = counts(def)
    local c = list and list[def.key]
    if def.area and not (c and c.expires > now) then      -- or a group member's, cast at this enemy
        local theirs = counted[target or "?"]
        c = theirs and theirs[def.key] or c
    end
    if def.missing then     -- a reminder: read and not there, or hidden and not cast (or run out)
        if D.InCombat() ~= true or D.TargetEnemy() ~= true then return false end
        if stacks == false and list then list[def.key] = nil end     -- read, and not there: the count was wrong
        if stacks or (stacks == nil and c and c.expires > now) then return false end
        return true, { spellID = spells[1], missing = true }
    end
    if stacks ~= nil then
        if list then list[def.key] = nil end    -- read from the game: the count from casts is no longer needed
    elseif c and c.expires > now and D.TargetEnemy() == true then
        local info = { spellID = spells[1], stacks = c.stacks, remaining = c.expires - now, expires = c.expires,
                       duration = def.duration, estimated = true }
        if def.defaultThreshold and info.remaining <= (opt.threshold or 0) then info.urgent = true end
        return true, info
    end
    if stacks == nil then   -- can't read it right now: keep what was showing while the target stands
        -- without its own end (the game hid that) it is kept for one duration from the read, no longer
        local was = last[def.key] and held[def.key]
        if was and D.TargetEnemy() == true and (was.expires or was.keepUntil or 0) > now then
            if was.expires then
                was.remaining = was.expires - now
                was.urgent = def.defaultThreshold and was.remaining <= (opt.threshold or 0) or nil
            end
            return true, was
        end
        return false
    end
    if not stacks and not expires then held[def.key] = nil return false end     -- read, and gone: nothing to keep
    local info = { spellID = spells[1], stacks = stacks, duration = def.duration, keepUntil = now + (def.duration or 30) }
    held[def.key] = info
    if expires and expires > now then
        info.remaining, info.expires = expires - now, expires
        if def.defaultThreshold and info.remaining <= (opt.threshold or 0) then info.urgent = true end
    end
    return true, info
end

-- An effect that triggered on you: up while the game shows it, with its own time left.
local function evalBuff(def, opt, spells, now)
    local expires, duration, stacks = ns.Detect.PlayerBuff(def.buffs, def.buffNames)
    if expires == false then    -- hidden right now: keep what was showing until its time is up
        local was = last[def.key] and held[def.key]
        if was and (not was.expires or was.expires > now) then return true, was end
        return false
    end
    if not expires then return false end
    -- the count alone hidden: keep the one last read for this application
    local was = held[def.key]
    if stacks == nil and was and was.expires == expires then stacks = was.stacks end
    local info = { spellID = spells[1], stacks = stacks }
    held[def.key] = info
    if expires > now then info.remaining, info.expires, info.duration = expires - now, expires, duration end
    return true, info
end

local EVAL = { usable = evalUsable, active = evalActive, reminder = evalReminder,
               lowHealth = evalLowHealth, debuff = evalDebuff, buff = evalBuff }

function Engine:Evaluate(key, now)
    local def = Data.BY_KEY[key]
    local opt = def and ns.DB:Alert(key)
    if not opt or not opt.enabled or not ns.DB:Profile().enabled then last[key] = false; return false end
    -- An alert whose spell this character doesn't have never shows in a fight. Test mode shows
    -- it like the settings list it: always, unless that is set to "Only spells I know".
    local spells = knownSpells(def)
    if def.kind ~= "lowHealth" and #spells == 0 and not (testing and not ns.DB:Profile().knownOnly) then
        last[key] = false
        return false
    end
    if testing then
        local left = 10 - (now % 10)
        -- an unlearned spell shows its highest rank
        local info = { spellID = spells[1] or def.spells and def.spells[#def.spells], test = true, stacks = Data.DemoStacks(def, left) }
        -- the show's timer only where the alert has one in a fight
        if Data.Timed(def) then info.remaining, info.expires, info.duration = left, now + left, 10 end
        return true, info
    end
    if opt.combatOnly and ns.Detect.InCombat() ~= true then
        if def.kind == "reminder" then observeShout(def, false) end
        last[key] = false
        return false
    end
    local shown, info = EVAL[def.kind](def, opt, spells, now)
    last[key] = shown
    if shown then return true, info end
    return false
end

----------------------------------------------------------------------
-- What the engine is told
----------------------------------------------------------------------
-- A dodge of your attack: Overpower's window. grouped: put down to you by its moment, so in a
-- stance that can press it the game's answer is believed over it (evalUsable).
local function openDodge(at, grouped)
    dodgeAt = nil
    for _, def in ipairs(Data.ALERTS) do
        if def.proc == "targetDodge" then
            windows[def.key] = at + def.window
            guessed[def.key] = grouped or nil
        end
    end
end

-- unit "player" (you were missed) or "target" (your target was missed); kind as UNIT_COMBAT gives it.
function Engine:OnMiss(unit, kind, now)
    -- shortcut: the game doesn't say whose attack was avoided, so in a raid, where others miss the
    -- target all the time, casts are counted as landed. Upgrade with a swing timer if that nags.
    if unit == "target" and FAILED[kind] and not (IsInRaid and IsInRaid()) then
        if landed and now - landed.at <= SAME_MOMENT then
            landed.list[landed.key], landed = landed.was, nil
        else
            failedAt = now
        end
    end
    -- The game doesn't say whose attack the target dodged. Alone it was yours. In a group it
    -- counts as yours when it comes in the same moment as one of your attacks, in either order
    -- (the attack's cast after it: OnCast). A dodge of your plain auto-attack in a group can't
    -- be told from anyone else's and opens nothing; in Battle Stance the game itself shows those.
    if unit == "target" and kind == "DODGE" then
        if U.Call(IsInGroup) ~= true then
            openDodge(now, false)
        elseif attackAt and now - attackAt <= SAME_MOMENT then
            openDodge(now, true)
        else
            dodgeAt = now
        end
    end
    for _, def in ipairs(Data.ALERTS) do
        if def.proc == "avoided" and unit == "player" and AVOID[kind] then
            windows[def.key] = now + def.window
        end
    end
end

function Engine:OnKill(now)
    for _, def in ipairs(Data.ALERTS) do
        if def.proc == "kill" then windows[def.key] = now + def.window end
    end
end

-- One more cast of a debuff on an enemy: a stack more (up to its cap) and its time afresh.
-- Returns what was counted before.
local function countDebuff(def, spellID, now, scope)
    local list = counts(def, true, scope)
    local c = list[def.key]
    -- the count last read from the game, if it stands: read on your target, so only for that enemy
    local read = (scope == nil or scope == (target or "?")) and held[def.key] or nil
    local had = c and c.expires > now and c.stacks
        or read and read.stacks and (read.expires or read.keepUntil or 0) > now and read.stacks or 0
    list[def.key] = { stacks = math.min(def.cap or 1, had + 1),
                      expires = now + (def.durations and def.durations[spellID] or def.duration) }
    return c
end

function Engine:OnCast(spellID, now)
    if spellID == nil then return end
    if ns.Detect.NoteCast then ns.Detect.NoteCast(spellID, now) end
    local attack = isAttack(spellID)
    for _, def in ipairs(Data.ALERTS) do
        if has(def.spells, spellID) then
            if GetServerTime then ns.DB:Casts()[spellID] = GetServerTime() end     -- for Engine:Restore
            if def.window then windows[def.key] = nil end
            if def.recast then recast[def.key] = now + (def.durations and def.durations[spellID] or def.recast) end
            if def.kind == "active" and def.duration then actives[def.key] = { start = now, duration = def.duration } end
            if def.kind == "reminder" then shoutExpiry = now + def.duration end
            if def.kind == "debuff" and not def.area and failedAt and now - failedAt <= SAME_MOMENT then
                failedAt = nil      -- avoided: nothing landed
            elseif def.kind == "debuff" then
                local was = countDebuff(def, spellID, now)
                if not def.area then landed = { list = counts(def), key = def.key, was = was, at = now } end
            end
        end
    end
    -- one of your attacks: a dodge of the target in this same moment, just before, was of it (OnMiss)
    if attack then
        attackAt = now
        if dodgeAt and now - dodgeAt <= SAME_MOMENT then openDodge(dodgeAt, true) end
    end
end

-- A party or raid member's cast of a debuff that is one and the same whoever casts it (Sunder
-- Armor, Thunder Clap). guid: the enemy they had targeted; onTarget: it is your target (for when
-- its GUID is hidden). Neither known: not counted. Their area spell counts for that enemy only:
-- they may be standing far from the ones you fight.
function Engine:OnGroupCast(spellID, now, guid, onTarget)
    local scope = guid or (onTarget and (target or "?")) or nil
    for _, def in ipairs(Data.ALERTS) do
        if def.kind == "debuff" and def.shared and scope and has(def.spells, spellID) then
            countDebuff(def, spellID, now, scope)
        end
    end
end

-- After a login or /reload: the casts saved by OnCast, so a cooldown hidden in a fight is still
-- reckoned from its cast. GetTime starts over with the computer, so they are kept in server time.
local REMEMBER = 3600       -- longer than any warrior cooldown
function Engine:Restore(serverNow, now)
    local casts = ns.DB:Casts()
    for id, at in pairs(casts) do
        local ago = type(at) == "number" and serverNow - at or -1
        if ago >= 0 and ago < REMEMBER then ns.Detect.NoteCast(id, now - ago) else casts[id] = nil end
    end
end

-- The spellbook changed: ask again which ranks the character knows.
function Engine:OnSpells() known = {} end

-- Another target. What was counted stays with the enemy it was cast on, until it runs out;
-- without a GUID to tell enemies apart, what was counted says nothing about this one.
function Engine:OnTarget(guid, now)
    target, now = guid, now or GetTime()
    landed, failedAt, attackAt, dodgeAt = nil, nil, nil, nil     -- what the last target avoided says nothing about this one
    for _, def in ipairs(Data.ALERTS) do        -- nor does what was read on it, nor its dodge
        if def.kind == "debuff" then held[def.key] = nil end
        if def.proc == "targetDodge" then windows[def.key] = nil end
    end
    counted["?"] = nil
    for scope, list in pairs(counted) do
        for key, c in pairs(list) do if c.expires <= now then list[key] = nil end end
        if next(list) == nil then counted[scope] = nil end
    end
end

function Engine:Test(on) testing = on and true or false end
function Engine:IsTesting() return testing end

----------------------------------------------------------------------
-- A staged scene (Dummy.lua): a piece of a fight that isn't happening
----------------------------------------------------------------------
-- While a scene is staged the subscribers are told only about the scene's alerts, worked out
-- from what the scene says the game answers (scene.detect, in place of ns.Detect) and from a
-- memory of the scene's own. Nothing staged is remembered as real. The fight as it is goes on
-- being read and remembered, unseen (your casts, a shout, another target), and is told again
-- the moment the scene ends.

-- The engine's memory and the scene's change places; a second call puts them back.
-- Whatever the engine remembers about the fight belongs in this list.
local function swap(m)
    windows, m.windows = m.windows, windows
    actives, m.actives = m.actives, actives
    last, m.last = m.last, last
    recast, m.recast = m.recast, recast
    held, m.held = m.held, held
    counted, m.counted = m.counted, counted
    picked, m.picked = m.picked, picked
    guessed, m.guessed = m.guessed, guessed
    shoutExpiry, m.shoutExpiry = m.shoutExpiry, shoutExpiry
    target, m.target = m.target, target
    landed, m.landed = m.landed, landed
    failedAt, m.failedAt = m.failedAt, failedAt
    attackAt, m.attackAt = m.attackAt, attackAt
    dodgeAt, m.dodgeAt = m.dodgeAt, dodgeAt
end

-- scene: { keys = { [alert key] = true }, detect = a stand-in for ns.Detect }; nil ends it.
function Engine:Stage(scene)
    -- asked from inside a scene (by a subscriber): once the engine is out of it, or the memory
    -- that is put back would be the wrong one
    if inside then later[#later + 1] = function() Engine:Stage(scene) end return end
    stage = scene and { keys = scene.keys, detect = scene.detect,
                        windows = {}, actives = {}, last = {}, recast = {}, held = {}, counted = {}, picked = {}, guessed = {} } or nil
end
function Engine:IsStaged() return stage ~= nil end
function Engine:IsInside() return inside end

-- Runs fn inside the scene and always comes back out of it, whatever fn does.
-- Already inside (a subscriber that asks for a refresh while it is told): fn simply runs there;
-- swapping twice would put the scene's answers into the engine's own memory.
local report
local function inScene(scene, fn, ...)
    if inside then return fn(...) end
    local real = ns.Detect
    inside = true
    swap(scene); ns.Detect = scene.detect
    local ok, err = pcall(fn, ...)
    ns.Detect = real; swap(scene)
    inside = false
    if not ok then report(err) end
    while later[1] do table.remove(later, 1)() end
end

-- Opens an alert's proc window in the staged scene, as a dodge, a block or a kill would. Not by
-- OnMiss: that asks the game whether you are in a group, and a staged dodge is yours whatever it says.
function Engine:Open(key, now)
    local def = Data.BY_KEY[key]
    if not (stage and def and def.window) then return end
    inScene(stage, function() windows[key] = now + def.window end)
end

-- Evaluates every alert and tells the subscribers what changed.
-- A subscriber that fails is reported once, to the game's error handler, where an error addon
-- shows it; the others are still told.
local reported = {}
Engine.errors = reported
function report(err)
    err = tostring(err)
    if reported[err] then return end
    reported[err] = true
    local handler = geterrorhandler and geterrorhandler()
    if handler then pcall(handler, "Rageborn: " .. err) end
end

local function tell(self, now, only)
    local D = ns.Detect
    if D and D.Begin then D.Begin() end       -- the reads several alerts share are made once a tick
    for _, def in ipairs(Data.ALERTS) do
        local key = def.key
        -- one alert's failure is told once and leaves the others, and the tick's end, alone
        local fine, shown, info = true, false, nil
        if not only or only[key] then fine, shown, info = pcall(self.Evaluate, self, key, now) end
        if not fine then report(shown); shown, info = told[key] and true or false, nil end
        local sig = not fine and told[key] or shown and ((info.hintStance or 0) .. ":" .. (info.switchTo or 0) .. ":" .. (info.stacks or 0) .. ":" .. (info.dim and 1 or 0)
            .. ":" .. (info.urgent and 1 or 0) .. ":" .. (info.veiled and (info.threshold or 0) or -1) .. ":" .. (info.spellID or 0) .. ":" .. (info.expires and math.floor(info.expires * 2) or 0)) or false
        if told[key] ~= sig then
            told[key] = sig
            for _, fn in ipairs(subscribers) do
                local good, err = pcall(fn, key, shown, info)
                if not good then report(err) end
            end
        end
    end
    if D and D.End then D.End() end
end

function Engine:Tick(now)
    if not stage then return tell(self, now) end
    if inside then return tell(self, now, stage.keys) end
    -- the fight as it is: read, remembered and told to nobody
    local D = ns.Detect
    if D and D.Begin then D.Begin() end
    for _, def in ipairs(Data.ALERTS) do
        local fine, err = pcall(self.Evaluate, self, def.key, now)
        if not fine then report(err) end
    end
    if D and D.End then D.End() end
    inScene(stage, tell, self, now, stage.keys)
end

function Engine:Refresh()
    told, known = {}, {}
    if GetTime then self:Tick(GetTime()) end
end

----------------------------------------------------------------------
-- Wiring to the game
----------------------------------------------------------------------
function Engine:Start()
    local frame = CreateFrame("Frame")
    -- Once a moment: an event's own evaluation and the ticker's don't both run in one frame
    -- (GetTime stands still within a frame).
    local dirty, ranAt = false, nil
    local function tick()
        local now = GetTime()
        if now == ranAt and not dirty then return end
        dirty, ranAt = false, now
        Engine:Tick(now)
    end
    local handlers = {
        UNIT_SPELLCAST_SUCCEEDED = function(unit, guid, spellID)
            if unit ~= "player" then return end
            local now = GetTime()
            spellID, guid = U.Clean(spellID), U.Clean(guid)
            Engine:OnCast(spellID, now)
            -- Forever names some casts by a stand-in ID (Charge 11578 arrives as 1240289); the
            -- spell's own ID is the sixth part of the cast GUID: Cast-3-server-instance-zone-ID-uid
            local own = type(guid) == "string" and tonumber(guid:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
            if own and own ~= spellID then Engine:OnCast(own, now) end
        end,
        UNIT_COMBAT = function(unit, kind)
            unit, kind = U.Clean(unit), U.Clean(kind)
            if unit and kind then Engine:OnMiss(unit, kind, GetTime()) end
        end,
        PARTY_KILL = function() Engine:OnKill(GetTime()) end,
        PLAYER_TARGET_CHANGED = function()
            Engine:OnTarget(U.Call(UnitGUID, "target"), GetTime())
            if ns.Alerts and ns.Alerts.OnTarget then ns.Alerts:OnTarget() end
        end,
        SPELLS_CHANGED = function() Engine:OnSpells() end,
        PLAYER_REGEN_DISABLED = function()
            Engine:Test(false)          -- a fight: the real alerts, not the show
            dirty = true; tick()        -- at once: what could still be read before the pull is read now
        end,
    }
    for _, event in ipairs({ "PARTY_KILL", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
                             "SPELL_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN", "UPDATE_SHAPESHIFT_FORM", "SPELLS_CHANGED" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    pcall(frame.RegisterUnitEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player")

    -- Other warriors' Sunder Armor and Thunder Clap: the casts of party and raid members, heard
    -- only while in a group. A raid member in your own party is told twice (raidN and partyN).
    local group, heard, shared = CreateFrame("Frame"), {}, {}
    for _, def in ipairs(Data.ALERTS) do
        if def.kind == "debuff" and def.shared then
            for _, id in ipairs(def.spells) do shared[id] = true end
        end
    end
    pcall(group.RegisterEvent, group, "GROUP_ROSTER_UPDATE")
    pcall(group.RegisterEvent, group, "PLAYER_ENTERING_WORLD")
    group:SetScript("OnEvent", function(_, event, unit, cast, spellID)
        if event ~= "UNIT_SPELLCAST_SUCCEEDED" then
            pcall(U.Call(IsInGroup) == true and group.RegisterEvent or group.UnregisterEvent, group, "UNIT_SPELLCAST_SUCCEEDED")
            return
        end
        unit, cast, spellID = U.Clean(unit), U.Clean(cast), U.Clean(spellID)
        if type(unit) ~= "string" or not (unit:find("^party%d$") or unit:find("^raid%d+$")) then return end
        if U.Call(UnitIsUnit, unit, "player") ~= false then return end      -- you, or can't tell
        local own = type(cast) == "string" and tonumber(cast:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
        spellID = own or spellID
        if not shared[spellID] then return end     -- most of a raid's casts: nothing of ours
        local now = GetTime()
        local key = cast or ((U.Call(UnitGUID, unit) or unit) .. "@" .. math.floor(now * 4))
        if heard[key] then return end
        for k, at in pairs(heard) do if now - at > 5 then heard[k] = nil end end
        heard[key] = now
        local on = unit .. "target"
        Engine:OnGroupCast(spellID, now, U.Call(UnitGUID, on), U.Call(UnitIsUnit, on, "target") == true)
        dirty = true
    end)
    pcall(frame.RegisterUnitEvent, frame, "UNIT_COMBAT", "player", "target")
    pcall(frame.RegisterUnitEvent, frame, "UNIT_AURA", "player", "target")
    -- An event is taken in at once and the alerts are worked out once for all the events of a
    -- frame: rage, auras and hits come many to a moment.
    frame:SetScript("OnEvent", function(_, event, ...)
        local h = handlers[event]
        if h then h(...) end
        dirty = true
    end)
    frame:SetScript("OnUpdate", function()
        if dirty then dirty = false; tick() end
    end)
    if GetServerTime then Engine:Restore(GetServerTime(), GetTime()) end
    Engine:OnTarget(U.Call(UnitGUID, "target"), GetTime())      -- after a reload in a fight there is one already
    C_Timer.NewTicker(0.1, tick)
    ns.DB:OnChange(function() Engine:Refresh() end)
end

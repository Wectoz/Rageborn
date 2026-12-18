-- A fake of the bars: named buttons, what their slots hold, the macros.
local inCombat, timers, events, slots, macros = false, {}, nil, {}, {}
local NAMES = { [7384] = "Overpower", [11585] = "Overpower", [6572] = "Revenge", [772] = "Rend" }
InCombatLockdown = function() return inCombat end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
C_Spell = { GetSpellName = function(id) return NAMES[id] end }
CreateFrame = function() events = Stub.widget(); return events end
GetActionInfo = function(slot) local s = slots[slot]; if s then return s[1], s[2], s[3] end end
GetActionText = function(slot) return slots[slot] and slots[slot].text end
GetMacroSpell = function(macro) return macros[macro] and macros[macro].spell end
GetMacroBody = function(macro) return macros[macro] and macros[macro].body end
local function button(name, slot) local b = Stub.widget(); b.action = slot; _G[name] = b; return b end
local b1, b2, b3, b4 = button("ActionButton1", 1), button("EABButton62", 62), button("MultiBarLeftButton3", 3),
                       button("ElvUI_Bar2Button4", 4)
local lab = Stub.widget(); lab._state_action = 5; BT4Button5 = lab       -- LibActionButton keeps the slot elsewhere
local attr = Stub.widget(); attr.GetAttribute = function() return "6" end; DominosActionButton6 = attr
DominosActionButton7 = Stub.widget()                                      -- a button with no slot

local ns = Stub.load("Util.lua", {})
Stub.load("Bars.lua", ns)
local Bars = ns.Bars
local profile = { glowEveryMacroSpell = false }
ns.DB = { Profile = function() return profile end }
local scans = 0
Bars:OnRescan(function() scans = scans + 1 end)
local function fire(event) events.scripts.OnEvent(events, event) end
local function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
local function fresh(s, m) slots, macros, inCombat, profile.glowEveryMacroSpell = s, m or {}, false, false; Bars:Rescan() end
local function same(list, ...)
  local want = {...}
  assert(#list == #want, #list .. " buttons")
  for i = 1, #want do assert(list[i] == want[i], "button " .. i) end
end
local function eq(body, ...)
  local got, want = Bars.MacroSpells(body), {...}
  assert(#got == #want, "got: " .. table.concat(got, "|"))
  for i = 1, #want do assert(got[i] == want[i], "got: " .. table.concat(got, "|")) end
end
return {
{"plain cast", function() eq("/cast Overpower", "overpower") end},
{"the client's own words for the cast commands are read too, and /castrandom as a list", function()
  eq("/wirken Overpower")                                   -- not known yet
  SLASH_CAST1, SLASH_CAST2, SLASH_CASTSEQUENCE1 = "/cast", "/WIRKEN", "/zauberfolge"
  eq("/wirken [stance:1] Overpower; Battle Stance", "overpower", "battle stance")
  eq("/zauberfolge reset=5 Rend, Overpower", "rend", "overpower")
  eq("/castrandom Rend, Revenge", "rend", "revenge")
  SLASH_CAST1, SLASH_CAST2, SLASH_CASTSEQUENCE1 = nil, nil, nil end},
{"every bar button is listed, with a spell on it or not", function()
  fresh({ [1] = { "spell", 7384 } })
  local n, has = 0, {}
  for _, b in ipairs(Bars:Buttons()) do n = n + 1; has[b] = true end
  assert(n == 7 and has[b1] and has[b3] and has[DominosActionButton7]) end},
{"use and ranks", function() eq("/use Execute(Rank 3)", "execute") end},
{"conditions and alternatives", function()
  eq("/cast [stance:1] Overpower; [stance:2] Revenge", "overpower", "revenge")
  eq("/cast[stance:1] Overpower; Revenge", "overpower", "revenge") end},
{"several condition blocks before one spell", function()
  eq("/cast [@mouseover,harm][@target] Taunt", "taunt") end},
{"showtooltip and blank lines are ignored", function() eq("#showtooltip Charge\n\n/cast Charge", "charge") end},
{"castsequence with reset", function()
  eq("/castsequence reset=target/6 Rend, Overpower, null", "rend", "overpower") end},
{"castsequence with a condition before reset", function()
  eq("/castsequence [combat] reset=10 Rend, Hamstring", "rend", "hamstring") end},
{"bang prefix and trailing semicolon", function() eq("/cast !Heroic Strike;", "heroic strike") end},
{"slot numbers and items by slot are skipped", function() eq("/use 13\n/cast Bloodrage", "bloodrage") end},
{"other slash commands are ignored", function() eq("/startattack\n/equip Sword\n/cast Rend", "rend") end},
{"upper-case commands and Windows line ends", function() eq("/CAST Rend\r\n/Use Cleave\r\n", "rend", "cleave") end},
{"non-ASCII names survive", function() eq("/cast Überwältigen", "Überwältigen") end},
{"nil, empty and non-string bodies", function() eq(nil); eq(""); eq(42) end},
{"no duplicates", function() eq("/cast Rend\n/cast [mod] Rend", "rend") end},
{"an empty alternative is skipped", function() eq("/cast [mod] ; Rend", "rend") end},
{"a spell on the bar is found by name, whatever its rank and whatever the bar addon", function()
  fresh({ [1] = {"spell", 7384}, [62] = {"spell", 11585}, [3] = {"spell", 772}, [4] = {"item", 7384},
          [5] = {"spell", 7384}, [6] = {"spell", 7384} })
  same(Bars:ButtonsFor(11585), b1, b2, attr, lab); same(Bars:ButtonsFor(772), b3)
  same(Bars:ButtonsFor(6572)); same(Bars:ButtonsFor(99999)); same(Bars:ButtonsFor(nil)) end},
{"buttons with no fixed name are found through LibActionButton (a controller bar), each once", function()
  local cp1, cp2, cp3 = Stub.widget(), Stub.widget(), Stub.widget()
  cp1._state_type, cp1._state_action = "action", 3                         -- a slot, as the bars have
  cp2._state_type, cp2._state_action = "spell", 772                         -- a spell of its own, not a slot
  cp3._state_type, cp3._state_action = "item", 3                            -- an item ID is no slot
  cp1.GetName = function() return "CPB_PAD1_" end; cp2.GetName = function() return "CPB_PAD2_" end
  local buttons = { [cp2] = true, [cp1] = true, [cp3] = true, [lab] = true }   -- lab is Bartender's BT4Button5 too
  LibStub = { GetLibrary = function(_, name) if name == "LibActionButton-1.0" then
    return { GetAllButtons = function() return buttons end } end end }
  fresh({ [3] = {"spell", 772}, [5] = {"spell", 7384} })
  same(Bars:ButtonsFor(772), b3, cp1, cp2); same(Bars:ButtonsFor(11585), lab)
  local n = 0; for _, b in ipairs(Bars:Buttons()) do if b == lab then n = n + 1 end end; assert(n == 1)
  LibStub = { GetLibrary = function() error("broken") end }; fresh({}); same(Bars:ButtonsFor(772))
  LibStub = nil end},
{"a macro counts for the spell it shows; for every spell it names only when the setting is on", function()
  fresh({ [1] = {"macro", 7384, "spell", text = "Dance"}, [62] = {"macro", 9}, [3] = {"macro", 10} },
        { Dance = { body = "/cast [stance:1] Overpower; Revenge" }, [9] = { spell = 6572, body = "/cast Revenge\n/cast Rend" },
          [10] = {} })
  same(Bars:ButtonsFor(7384), b1); same(Bars:ButtonsFor(6572), b2); same(Bars:ButtonsFor(772))
  profile.glowEveryMacroSpell = true
  same(Bars:ButtonsFor(6572), b1, b2); same(Bars:ButtonsFor(772), b2) end},
{"a secret slot, action or macro text is skipped without an error", function()
  local S = Stub.secret(); b1.action = S
  fresh({ [62] = {"spell", S}, [3] = {"macro", 7384, "spell", text = S}, [4] = {S, 7384} }, {})
  b1.action = 1
  same(Bars:ButtonsFor(7384), b3) end},
{"Rescan in combat is deferred", function()   -- Review Focus 5
  fresh({}); Bars:Start(); scans = 0
  inCombat = true; Bars:Rescan(); assert(scans == 0)
  inCombat = false; fire("PLAYER_REGEN_ENABLED"); assert(scans == 1)
  fire("PLAYER_REGEN_ENABLED"); assert(scans == 1) end},
{"a bar that turns its page in a fight is read there, and again after it", function()
  fresh({ [1] = {"spell", 7384} }); same(Bars:ButtonsFor(7384), b1); scans = 0
  inCombat = true; slots = { [1] = {"spell", 772} }; Bars:Rescan()
  assert(scans == 1); same(Bars:ButtonsFor(772), b1); same(Bars:ButtonsFor(7384))
  slots = {}; Bars:Rescan(); assert(scans == 1); same(Bars:ButtonsFor(772), b1)        -- nothing readable: what was known stands
  inCombat = false; fire("PLAYER_REGEN_ENABLED"); assert(scans == 2) end},
{"a burst of bar events makes one scan", function()
  scans = 0; fire("ACTIONBAR_SLOT_CHANGED"); fire("UPDATE_MACROS"); fire("ACTIONBAR_SLOT_CHANGED")
  assert(scans == 0 and #timers == 1); runTimers(); assert(scans == 1)
  fire("SPELLS_CHANGED"); runTimers(); assert(scans == 2) end},
}

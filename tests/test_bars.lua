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
{"the game's controller bars are read: four bars of eight", function()
  local pad = "GamepadMainActionBarFramePageUnit"
  local top = button(pad .. "TopCenteredAnchorTopBarActionButton1", 21)
  local left = button(pad .. "LeftCenteredAnchorLeftBarActionButton8", 28)
  local right = button(pad .. "RightCenteredAnchorRightBarActionButton4", 34)
  local bottom = button(pad .. "BottomCenteredAnchorBottomBarActionButton5", 45)
  fresh({ [21] = {"spell", 7384}, [28] = {"spell", 772}, [34] = {"spell", 6572}, [45] = {"spell", 11585} })
  same(Bars:ButtonsFor(772), left); same(Bars:ButtonsFor(6572), right); same(Bars:ButtonsFor(7384), top, bottom)
  for _, b in ipairs({ top, left, right, bottom }) do b.action = nil end
  fresh({}) end},
-- Controller Forever: its own buttons stand in for the game's, which stay there but invisible.
{"Controller Forever's own buttons light by what they show now", function()
  local pad = "GamepadMainActionBarFramePageUnit"
  local n1, n2 = button(pad .. "TopCenteredAnchorTopBarActionButton2", 22), button(pad .. "LeftCenteredAnchorLeftBarActionButton2", 32)
  local own, other = Stub.widget(), Stub.widget()
  local standIn = { [n1] = own, [n2] = own }       -- compact: one button shows whichever set is held
  ControllerForever = { PadDisplay = { frameFor = function(native) return standIn[native] end } }
  own.action = { actionType = "spell", spellID = 772 }
  fresh({ [22] = {"spell", 6572}, [32] = {"spell", 772} })
  same(Bars:ButtonsFor(772), n2, own); same(Bars:ButtonsFor(6572), n1)      -- own shows Rend, not Revenge
  local listed = 0; for _, b in ipairs(Bars:Buttons()) do if b == own then listed = listed + 1 end end
  assert(listed == 1, "listed once, so its glow is made ahead")
  -- a macro on it: the spell it shows, or every spell it names with the setting on
  own.action = { actionType = "macro", macroName = "Dance", macroText = "/cast Revenge\n/cast Rend" }
  macros.Dance = { spell = 6572 }
  Bars:Rescan(); same(Bars:ButtonsFor(6572), n1, own); same(Bars:ButtonsFor(772), n2)
  profile.glowEveryMacroSpell = true; same(Bars:ButtonsFor(772), n2, own); profile.glowEveryMacroSpell = false
  -- one that is hidden, shows nothing, or something else (an item) is not lit
  own.action = { actionType = "spell", spellID = 772 }; own:Hide(); Bars:Rescan(); same(Bars:ButtonsFor(772), n2)
  own:Show(); own.action = nil; Bars:Rescan(); same(Bars:ButtonsFor(772), n2)
  own.action = { actionType = "item", itemID = 772 }; Bars:Rescan(); same(Bars:ButtonsFor(772), n2)
  -- a broken or missing PadDisplay costs nothing
  ControllerForever.PadDisplay.frameFor = function() error("broken") end; Bars:Rescan(); same(Bars:ButtonsFor(772), n2)
  ControllerForever = { }; Bars:Rescan(); same(Bars:ButtonsFor(772), n2)
  standIn[n1], standIn[n2] = other, nil
  ControllerForever = nil; n1.action, n2.action = nil, nil; fresh({}) end},
{"holding a trigger turns what Controller Forever's buttons show: the glow follows, with no bar event", function()
  local pad = "GamepadMainActionBarFramePageUnit"
  local n1 = button(pad .. "TopCenteredAnchorTopBarActionButton3", 23)
  local own = Stub.widget()
  ControllerForever = { PadDisplay = { frameFor = function(native) return native == n1 and own or nil end } }
  own.action = { actionType = "spell", spellID = 6572 }
  fresh({ [23] = {"spell", 6572} }); scans = 0
  local tick = events.scripts.OnUpdate
  assert(tick, "a watch on Controller Forever's buttons")
  tick(events, 0.5); assert(scans == 0, "nothing changed, nothing told")
  own.action = { actionType = "spell", spellID = 772 }           -- the trigger is held: another set shows
  tick(events, 0.01); assert(scans == 0, "looked at a few times a second, not every frame")
  tick(events, 0.2); assert(scans == 1); same(Bars:ButtonsFor(772), own); same(Bars:ButtonsFor(6572), n1)
  tick(events, 0.2); assert(scans == 1, "told once per change")
  inCombat = true; own.action = { actionType = "spell", spellID = 6572 }
  tick(events, 0.2); assert(scans == 2, "in a fight too"); same(Bars:ButtonsFor(6572), n1, own)
  inCombat = false
  ControllerForever = nil; tick(events, 0.2); same(Bars:ButtonsFor(6572), n1)
  n1.action = nil; fresh({}) end},
{"a page turn on the game's controller bars is seen with no event of the game's", function()
  local pad = "GamepadMainActionBarFramePageUnit"
  local n1 = button(pad .. "RightCenteredAnchorRightBarActionButton6", 36)
  fresh({ [36] = {"spell", 6572}, [96] = {"spell", 772} }); scans = 0
  local tick = events.scripts.OnUpdate
  tick(events, 0.2); assert(scans == 0)
  n1.action = 96                                                  -- the page turned: another slot
  tick(events, 0.2); assert(scans == 1); same(Bars:ButtonsFor(772), n1); same(Bars:ButtonsFor(6572))
  tick(events, 0.2); assert(scans == 1)
  n1.action = nil; fresh({}) end},
{"the stance bar's buttons are found by the stance each holds, the game's and the bar addons'", function()
  StanceButton1, BT4StanceButton3 = Stub.widget(), Stub.widget()
  NAMES[2457], NAMES[2458] = "Battle Stance", "Berserker Stance"
  GetShapeshiftFormInfo = function(i) return "icon", false, true, ({ 2457, 71, 2458 })[i] end
  fresh({})
  same(Bars:ButtonsFor(2457), StanceButton1); same(Bars:ButtonsFor(2458), BT4StanceButton3)
  StanceButton1, BT4StanceButton3, GetShapeshiftFormInfo = nil, nil, nil; fresh({}) end},
}

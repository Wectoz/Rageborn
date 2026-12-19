-- The yes/no box and the other places the game's controller interface would blame Rageborn:
-- no popup of the game's is opened, and no frame is made inside one of the game's frames.
local made, parents = {}, {}
CreateFrame = function(kind, name, parent)
  local w = Stub.widget(); w.kind, w.name, w.parent = kind, name, parent
  made[#made + 1] = w; parents[#parents + 1] = parent or false
  return w
end
InCombatLockdown = function() return false end
UIParent, GameFontNormal, ChatFontNormal = Stub.widget(), Stub.widget(), Stub.widget()
Minimap, GameTooltip = Stub.widget(), Stub.widget()
UISpecialFrames = { "ItemRefTooltip" }
StaticPopupDialogs = setmetatable({}, { __newindex = function() error("a dialog was added to the game's list") end })
StaticPopup_Show = function() error("the game's popup was opened") end
ACCEPT, CANCEL = "Accept", "Cancel"
SlashCmdList = {}
UnitClass = function() return "Warrior", "WARRIOR" end
C_Texture = { GetAtlasInfo = function() return {} end }

local ns = Stub.load("Util.lua", {})
for _, f in ipairs({"Locale.lua", "Data.lua", "Database.lua", "ArtList.lua", "PaintedList.lua", "SigilList.lua", "FxList.lua", "Styles.lua",
                    "Sounds.lua", "Engine.lua", "Alerts.lua", "Mover.lua", "Macros.lua", "Consumables.lua", "Trinkets.lua",
                    "ReadyData.lua", "Ready.lua", "Options.lua", "Minimap.lua", "Glow.lua", "Init.lua"}) do Stub.load(f, ns) end
ns.Say = function() end
ns.Ready.Line = function() end
ns.Detect = setmetatable({ IsKnown = function() return true end, InCombat = function() return false end,
                           BuffsLeft = function() return {}, false end },
  { __index = function() return function() end end })
local O, DB, L = ns.Options, ns.DB, ns.L
RagebornDB = nil; DB:Init("Bob-Realm")

local function named(name) local found; for _, w in ipairs(made) do if w.name == name then found = w end end; return found end
local function veil() return named("RagebornAsk") end
local function window() return named("RagebornOptions") end
-- the question's two buttons: yes carries the words asked for, no says Cancel
local function answer(yes)
  for _, w in ipairs(made) do
    if rawget(w, "answers") and (w.text.calls.SetText[1] == CANCEL) ~= yes then w.scripts.OnClick(w) return end
  end
  error("no such button")
end
local function count(list, name) local n = 0; for _, v in ipairs(list) do if v == name then n = n + 1 end end; return n end
local function at(list, name) for i, v in ipairs(list) do if v == name then return i end end end

return {
{"no file of the addon names the game's popup, but to say why it isn't used", function()
  for line in io.lines("Rageborn/Rageborn.toc") do
    local file = line:match("^([%w_]+%.lua)%s*$")
    if file then
      for code in io.lines("Rageborn/" .. file) do
        local live = code:gsub("%-%-.*$", "")
        assert(not live:find("StaticPopup", 1, true), file .. ": " .. code)
      end
    end
  end end},
{"a question shows its words and the word for yes; Yes runs it once, and the box is gone", function()
  local ran = 0
  O.Ask("Really?", "Do it", function() ran = ran + 1 end)
  local v = veil(); assert(v and v.shown == true)
  local yes; for _, w in ipairs(made) do if rawget(w, "answers") and w.text.calls.SetText[1] == "Do it" then yes = w end end
  assert(yes and v.calls.SetFrameStrata[1] == "DIALOG")
  answer(true); assert(ran == 1 and v.shown == false)
  answer(true); assert(ran == 1) end},           -- pressed again with nothing asked: nothing
{"Cancel and Escape leave it unanswered", function()
  local ran = 0
  O.Ask("Really?", "Do it", function() ran = ran + 1 end); answer(false); assert(ran == 0 and veil().shown == false)
  O.Ask("Really?", "Do it", function() ran = ran + 1 end); veil():Hide()      -- as the game's Escape hides it
  answer(true); assert(ran == 0) end},
{"a second question takes the place of the first", function()
  local first, second = 0, 0
  O.Ask("One?", "Yes", function() first = first + 1 end)
  O.Ask("Two?", "Yes", function() second = second + 1 end)
  answer(true); assert(first == 0 and second == 1 and veil().shown == false) end},
{"asked with the window closed it is a box of its own; over the window it covers the window", function()
  O.Ask("Really?", "Do it", function() end)
  local v = veil(); assert(v.calls.SetPoint[2] == UIParent and not v.calls.SetAllPoints); answer(false)
  O:Open(); O.Ask("Really?", "Do it", function() end)
  assert(v.calls.SetAllPoints[1] == window() and v.calls.EnableMouse[1] == true); answer(false); O:Close() end},
{"Escape with a question over the window drops the question and keeps the window", function()
  local ran = 0
  O:Open(); O.Ask("Really?", "Do it", function() ran = ran + 1 end)
  window():Hide()                               -- the game goes down its list: the window first
  assert(O:IsOpen() and veil().shown == false)
  answer(true); assert(ran == 0)
  window():Hide(); assert(not O:IsOpen()) end},  -- Escape again: the window
{"closing the window by /rb or the minimap button closes the question with it", function()
  local ran = 0
  O:Open(); O.Ask("Really?", "Do it", function() ran = ran + 1 end)
  O:Toggle(); assert(not O:IsOpen() and veil().shown == false)
  O:Open(); assert(veil().shown == false); answer(true); assert(ran == 0); O:Close() end},
{"a question asked with the window closed does not bring the window back when the window is then hidden", function()
  O.Ask("Really?", "Do it", function() end)
  O:Open(); window():Hide(); assert(not O:IsOpen()); answer(false) end},
{"the game's Escape list names the window before the question, each once, and keeps what the game had there", function()
  assert(UISpecialFrames[1] == "ItemRefTooltip")
  assert(count(UISpecialFrames, "RagebornOptions") == 1 and count(UISpecialFrames, "RagebornAsk") == 1)
  assert(at(UISpecialFrames, "RagebornOptions") < at(UISpecialFrames, "RagebornAsk")) end},
{"/rb reset asks in the same box and resets on Yes, the profile it named only", function()
  DB:Alert("overpower").size = 1.7
  SlashCmdList.RAGEBORN("reset")
  assert(veil().shown == true and veil().calls.SetPoint[2] == UIParent)
  answer(false); assert(DB:Alert("overpower").size == 1.7)
  SlashCmdList.RAGEBORN("reset"); assert(DB:Create("Other") and DB:Use("Other"))
  local said, real = {}, print
  print = function(text) said[#said + 1] = text end; answer(true); print = real
  assert(#said == 1 and said[1]:find(L.RESET_OTHER_PROFILE, 1, true))
  assert(DB:Use("Bob-Realm") and DB:Alert("overpower").size == 1.7)      -- asked about Bob-Realm, answered on Other: nothing
  SlashCmdList.RAGEBORN("reset"); answer(true); assert(DB:Alert("overpower").size ~= 1.7) end},
{"a glow frame is made with no parent and then put on its button: never made inside the game's button", function()
  local button = Stub.widget(); button.IsProtected = function() return false end
  local before = #parents
  ns.Glow:Show(button, "pulse", 1, 1, 1)
  assert(#parents == before + 1 and parents[#parents] == false)
  local glow = made[#made]; assert(glow.calls.SetParent[1] == button and glow.shown == true) end},
{"the minimap button too", function()
  local before = #parents
  ns.Minimap:Start()
  assert(#parents == before + 1 and parents[#parents] == false and made[#made].calls.SetParent[1] == Minimap) end},
{"no frame of the addon is made with one of the game's frames as its parent, but the screen itself", function()
  O:Open()
  for _, page in ipairs({ "general", "gallery", "macros", "ready", "consumables", "enchanting", "trinkets", "profiles" }) do O:Select(page) end
  O:Select("alert", "overpower"); O:Close()
  local ours = { [UIParent] = true }
  for _, w in ipairs(made) do ours[w] = true end
  for i, p in ipairs(parents) do assert(p == false or ours[p], "frame " .. i .. " was made inside a frame that isn't ours") end end},
}

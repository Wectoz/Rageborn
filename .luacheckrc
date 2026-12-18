-- luacheck Rageborn RagebornProbe
-- The game's own globals are not listed (there are thousands): reading an unknown global is
-- allowed, writing one is not, so a forgotten "local" is caught.
std = "lua51"
max_line_length = false
ignore = {
    "113",      -- reading a global we don't know: the game's API
    "143",      -- the same for a field of one (C_Spell.X)
    "211/ADDON", -- every file starts "local ADDON, ns = ..."
    "212",      -- unused argument
    "213",      -- unused loop variable
    "432",      -- "self" inside a script handler
}
globals = {
    "RagebornDB", "RagebornProbeDB", "Rageborn_OnCompartmentClick",
    "SLASH_RAGEBORN1", "SLASH_RAGEBORN2", "SLASH_RBPROBE1",
    "SlashCmdList", "StaticPopupDialogs", "UISpecialFrames",
}

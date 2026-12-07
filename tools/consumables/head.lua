local ADDON, ns = ...

-- Rageborn: warrior consumables and enchants, best first, as data. Generated from the Forever
-- client's own data tables (build 1.60.1.71091): names, effects, professions, skill levels and
-- materials; ranked by the effect numbers.
-- A row: { item, name (shown until the game has sent the item), note,
--          prof = profession, skill = level its recipe needs (nil = not in the data),
--          mats = { { item, count, name } }, extra / from = where else it comes from }
--   or   { spell = enchant, prof, skill, mats }: the game's tooltip says what it gives.
local L = ns.L

local Consumables = {}
ns.Consumables = Consumables

Consumables.ROLES = { "dps", "tank" }

local LISTS = {
    forever = {
@FOREVER@    },
}
Consumables.LISTS = LISTS

-- The sections for a role: { { section key, rows }, ... }.
function Consumables.List(role)
    return LISTS.forever[role] or {}
end

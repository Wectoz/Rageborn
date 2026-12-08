local ADDON, ns = ...

-- Rageborn: warrior consumables and enchants, best first, as data. Generated from the Forever
-- client's own data tables (build 1.60.1.71091): names, effects, professions, skill levels and
-- materials; ranked by the effect numbers.
-- A row: { item, name (shown until the game has sent the item), note,
--          prof = profession, skill = level its recipe needs (nil = not in the data),
--          mats = { { item, count, name } }, extra / from = where else it comes from }
--   or   { spell = enchant, prof, skill, mats }: the game's tooltip says what it gives.
-- patch = the content a row waits for (Consumables.PATCHES); without one it is in the game now.
local L = ns.L

local Consumables = {}
ns.Consumables = Consumables

Consumables.ROLES = { "dps", "tank" }

local LISTS = {
    forever = {
@FOREVER@    },
}
Consumables.LISTS = LISTS

-- Content in the order it is expected; "now" is what Forever has today. Update when a patch
-- lands: drop its key from the rows' patch (tools/consumables/gen.py, PATCH_F).
Consumables.PATCHES = { "now", "mc", "zg", "hyjal" }

-- The sections for a role: { { section key, rows }, ... }. upTo: a key of PATCHES; rows that
-- wait for later content are left out ("now" when it is nil or unknown).
function Consumables.List(role, upTo)
    local rank = {}
    for i, key in ipairs(Consumables.PATCHES) do rank[key] = i end
    local limit, out = rank[upTo] or 1, {}
    for _, section in ipairs(LISTS.forever[role] or {}) do
        local rows = {}
        for _, row in ipairs(section[2]) do
            if (rank[row.patch] or 1) <= limit then rows[#rows + 1] = row end
        end
        out[#out + 1] = { section[1], rows }
    end
    return out
end

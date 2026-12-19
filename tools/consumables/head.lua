local ADDON, ns = ...

-- Rageborn: warrior consumables and enchants, best first, as data. Generated from the Forever
-- client's own data tables (build 1.60.1.71542): names, effects, professions, skill levels and
-- materials; ranked by the effect numbers.
-- A row: { item, name (shown until the game has sent the item), note,
--          prof = profession, skill = level its recipe needs (nil = not in the data),
--          mats = { { item, count, name } }, extra / from = where else it comes from }
-- patch = the content a row waits for (Consumables.PATCHES); without one it is in the game now.
-- An enchant: { spell, slot (Consumables.SLOTS), name (shown until the game has the spell's
--          own), effect, prof, skill, mats, from, patch }. One that is an item used on the gear
--          is a row like a consumable's, with its slot: { item, name, note, slot, mats, from, patch }.
local L = ns.L

local Consumables = {}
ns.Consumables = Consumables

Consumables.ROLES = { "dps", "tank" }

local LISTS = {
    forever = {
@FOREVER@    },
}
Consumables.LISTS = LISTS

@ENCHANTS@Consumables.ENCHANTS = ENCHANTS

-- Content in the order it is expected; "now" is what Forever has today: Hyjal Summit, the Barrow
-- Deeps and Onyxia's Lair are open. Update when a patch lands: drop its key from the rows' patch
-- (tools/consumables/gen.py, PATCH_F and ENCH_PATCH). Zul'Gurub, Ahn'Qiraj and Naxxramas are
-- Classic's raids in Classic's order: Forever has not announced them, and their rows are
-- Classic's items as Forever's data holds them.
Consumables.PATCHES = { "now", "zg", "aq", "naxx" }

-- The content a saved choice stands for: the key itself, or "now" for one that is no longer in
-- PATCHES because its content has come out.
function Consumables.Patch(key)
    for _, k in ipairs(Consumables.PATCHES) do if k == key then return k end end
    return "now"
end

-- The short list: how many of the best rows each section shows until "Show all" is ticked,
-- and the rows it always shows (a healing potion and Free Action against stuns next to the
-- role's own potion, so "In the fight" never turns into damage potions only).
Consumables.SHORT = { flask = 1, elixir = 2, food = 1, weapon = 3, combat = 1, extra = 0 }
Consumables.KEEP = { [13446] = true, [5634] = true }

-- The sections for a role: { { section key, rows, hidden }, ... }. upTo: a key of PATCHES;
-- rows that wait for later content are left out ("now" when it is nil or unknown). Without
-- all, only the short list; hidden counts the rows it leaves out.
function Consumables.List(role, upTo, all)
    local rank = {}
    for i, key in ipairs(Consumables.PATCHES) do rank[key] = i end
    local limit, out = rank[upTo] or 1, {}
    for _, section in ipairs(LISTS.forever[role] or {}) do
        local rows, hidden, short = {}, 0, Consumables.SHORT[section[1]]
        for _, row in ipairs(section[2]) do
            if (rank[row.patch] or 1) <= limit then
                if all or short == nil or #rows < short or Consumables.KEEP[row[1]] then
                    rows[#rows + 1] = row
                else
                    hidden = hidden + 1
                end
            end
        end
        if #rows > 0 or hidden > 0 then out[#out + 1] = { section[1], rows, hidden } end
    end
    return out
end

-- Gear slots in the order the Enchanting page shows them.
Consumables.SLOTS = { "weapon", "twohand", "shield", "headlegs", "shoulder", "chest", "cloak", "bracer", "gloves", "boots", "necklace" }

-- The enchants for a role by slot: { { slot, rows }, ... }, empty slots left out. upTo as in
-- List: enchants that wait for later content are left out until it is chosen.
function Consumables.Enchants(role, upTo)
    local rank = {}
    for i, key in ipairs(Consumables.PATCHES) do rank[key] = i end
    local limit, out = rank[upTo] or 1, {}
    for _, slot in ipairs(Consumables.SLOTS) do
        local rows = {}
        for _, row in ipairs(ENCHANTS[role] or {}) do
            if row.slot == slot and (rank[row.patch] or 1) <= limit then rows[#rows + 1] = row end
        end
        if #rows > 0 then out[#out + 1] = { slot, rows } end
    end
    return out
end

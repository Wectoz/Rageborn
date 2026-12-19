local ADDON, ns = ...

-- Rageborn: the trinkets warriors wear, by spec, as data.
-- The first list of a spec is what the best wear: Warcraft Logs shows the two trinkets of each
-- of the top 100 by damage on a boss, and tools/trinkets/tally.js counts them over every boss
-- of Hyjal Summit (20 players), the Barrow Deeps (10) and Onyxia (40). The counts are kept in
-- tools/trinkets/wcl-<READ>.json; tools/trinkets/sums.py adds them up to the numbers here.
-- The other lists are what guides and sims name (ConquestCapped, MythicSim, SixtySim, Zockify),
-- with the same count beside them.
-- What a trinket gives is the game's own numbers (client build 1.60.1.71542) and Wowhead's
-- tooltip; where it comes from is Wowhead and the guides.
-- A row: { item, name (shown until the game has sent the item), what it gives,
--          seen = parses of the top 100 that wore it, of = the parses it could have been in
--          (nil: all of the spec's, Trinkets.SAMPLE), from = where it comes from }.
-- Trinkets.List fills in share (whole percent) and worn (the text for it) on every row.
local L = ns.L

local Trinkets = {}
ns.Trinkets = Trinkets

Trinkets.SPECS = { "arms", "fury", "prot" }

-- The day the tally was read, and the top-100 parses it holds for each spec.
Trinkets.READ = "2026-12-18"
Trinkets.READ_TEXT = "18 Dec 2026"
Trinkets.SAMPLE = { arms = 2143, fury = 2204, prot = 2199 }

local LISTS = {
    arms = {
        { "worn", {
            { 22321, "Heart of Wyrmthalak", L.TRINK_N_22321, seen = 1435, from = L.TRINK_FROM_22321 },
            { 11815, "Hand of Justice", L.TRINK_N_11815, seen = 1141, from = L.TRINK_FROM_11815 },
            { 13965, "Blackhand's Breadth", L.TRINK_N_13965, seen = 861, from = L.TRINK_FROM_13965 },
            { 19289, "Darkmoon Card: Maelstrom", L.TRINK_N_19289, seen = 439, from = L.TRINK_FROM_19289 },
            { 19120, "Rune of the Guard Captain", L.TRINK_N_19120, seen = 67, from = L.TRINK_FROM_19120 },
            { 260205, "Highborne Research Tablet", L.TRINK_N_260205, seen = 41, from = L.TRINK_FROM_260205 },
            { 280065, "Behemoth Bones", L.TRINK_N_280065, seen = 35, from = L.TRINK_FROM_280065 },
            { 270275, "Cleansed Vilebranch Medallion", L.TRINK_N_270275, seen = 31, from = L.TRINK_FROM_270275 },
        } },
        { "undead", {
            { 13209, "Seal of the Dawn", L.TRINK_N_13209, seen = 130, of = 200, from = L.TRINK_FROM_13209 },
        } },
    },
    fury = {
        { "worn", {
            { 22321, "Heart of Wyrmthalak", L.TRINK_N_22321, seen = 1887, from = L.TRINK_FROM_22321 },
            { 13965, "Blackhand's Breadth", L.TRINK_N_13965, seen = 1103, from = L.TRINK_FROM_13965 },
            { 19289, "Darkmoon Card: Maelstrom", L.TRINK_N_19289, seen = 738, from = L.TRINK_FROM_19289 },
            { 11815, "Hand of Justice", L.TRINK_N_11815, seen = 285, from = L.TRINK_FROM_11815 },
            { 19120, "Rune of the Guard Captain", L.TRINK_N_19120, seen = 58, from = L.TRINK_FROM_19120 },
            { 270275, "Cleansed Vilebranch Medallion", L.TRINK_N_270275, seen = 57, from = L.TRINK_FROM_270275 },
        } },
        { "undead", {
            { 13209, "Seal of the Dawn", L.TRINK_N_13209, seen = 154, of = 198, from = L.TRINK_FROM_13209 },
        } },
        { "guides", {
            { 10725, "Gnomish Battle Chicken", L.TRINK_N_10725, seen = 51, from = L.TRINK_FROM_10725 },
            { 260205, "Highborne Research Tablet", L.TRINK_N_260205, seen = 11, from = L.TRINK_FROM_260205 },
            { 280065, "Behemoth Bones", L.TRINK_N_280065, seen = 7, from = L.TRINK_FROM_280065 },
            { 278939, "The Hanging Thread", L.TRINK_N_278939, seen = 1, from = L.TRINK_FROM_278939 },
        } },
    },
    prot = {
        { "worn", {
            { 272437, "Adaptive Combat Assistant", L.TRINK_N_272437, seen = 1954, from = L.TRINK_FROM_272437 },
            { 18466, "Royal Seal of Eldre'Thalas", L.TRINK_N_18466, seen = 1249, from = L.TRINK_FROM_18466 },
            { 22321, "Heart of Wyrmthalak", L.TRINK_N_22321, seen = 343, from = L.TRINK_FROM_22321 },
            { 19120, "Rune of the Guard Captain", L.TRINK_N_19120, seen = 147, from = L.TRINK_FROM_19120 },
            { 13965, "Blackhand's Breadth", L.TRINK_N_13965, seen = 127, from = L.TRINK_FROM_13965 },
            { 19289, "Darkmoon Card: Maelstrom", L.TRINK_N_19289, seen = 82, from = L.TRINK_FROM_19289 },
            { 270275, "Cleansed Vilebranch Medallion", L.TRINK_N_270275, seen = 71, from = L.TRINK_FROM_270275 },
            { 13213, "Smolderweb's Eye", L.TRINK_N_13213, seen = 68, from = L.TRINK_FROM_13213 },
        } },
        { "undead", {
            { 13209, "Seal of the Dawn", L.TRINK_N_13209, seen = 104, of = 200, from = L.TRINK_FROM_13209 },
        } },
        { "survive", {
            { 272440, "Defender's Grip Stabilizer", L.TRINK_N_272440, seen = 27, from = L.TRINK_FROM_272440 },
            { 278208, "Seed of Eternity", L.TRINK_N_278208, seen = 18, from = L.TRINK_FROM_278208 },
            { 18406, "Onyxia Blood Talisman", L.TRINK_N_18406, seen = 10, from = L.TRINK_FROM_18406 },
            { 14557, "The Lion Horn of Stormwind", L.TRINK_N_14557, seen = 2, from = L.TRINK_FROM_14557 },
        } },
    },
}

-- The share of of parses that is seen, as a whole percent.
function Trinkets.Share(seen, of)
    if not of or of <= 0 then return 0 end
    return math.floor(100 * seen / of + 0.5)
end

-- The same as text: "86%", "<1%" for a trinket that is worn but rounds to nothing, "0%".
function Trinkets.Worn(seen, of)
    local share = Trinkets.Share(seen, of)
    if share == 0 and seen > 0 then return "<1%" end
    return share .. "%"
end

for spec, sections in pairs(LISTS) do
    for _, section in ipairs(sections) do
        for _, row in ipairs(section[2]) do
            local of = row.of or Trinkets.SAMPLE[spec]
            row.share, row.worn = Trinkets.Share(row.seen, of), Trinkets.Worn(row.seen, of)
        end
    end
end

-- The lists for a spec (Detect.Spec): { { list key, rows }, ... }.
function Trinkets.List(spec)
    return LISTS[spec] or {}
end

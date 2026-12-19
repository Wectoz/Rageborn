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
        dps = {
            { "flask", {
                { 274274, "Flask of Natural Aggression", L.CONS_F_274274, prof = "alchemy", skill = 300, mats = { { 248822, 1, "Death Lotus" }, { 248821, 18, "Demonsage" }, { 13465, 6, "Mountain Silversage" }, { 18256, 1, "Imbued Vial" } }, from = L.CONS_FROM_hyjal },
                { 274275, "Flask of Natural Precision", L.CONS_F_274275, prof = "alchemy", skill = 300, mats = { { 248822, 1, "Death Lotus" }, { 248823, 12, "Marefoil" }, { 13463, 9, "Dreamfoil" }, { 18256, 1, "Imbued Vial" } }, from = L.CONS_FROM_hyjal },
                { 274273, "Flask of Natural Accuracy", L.CONS_F_274273, prof = "alchemy", skill = 300, mats = { { 248822, 1, "Death Lotus" }, { 248821, 12, "Demonsage" }, { 13464, 9, "Golden Sansam" }, { 18256, 1, "Imbued Vial" } }, from = L.CONS_FROM_hyjal },
                { 274276, "Flask of Natural Swiftness", L.CONS_F_274276, prof = "alchemy", skill = 300, mats = { { 248822, 1, "Death Lotus" }, { 248823, 18, "Marefoil" }, { 13467, 6, "Icecap" }, { 18256, 1, "Imbued Vial" } }, from = L.CONS_FROM_hyjal },
                { 13510, "Flask of the Titans", L.CONS_F_13510, prof = "alchemy", skill = 300, mats = { { 8846, 20, "Gromsblood" }, { 13423, 6, "Stonescale Oil" }, { 13468, 1, "Black Lotus" }, { 8925, 1, "Crystal Vial" } }, from = L.CONS_FROM_drakk },
            } },
            { "elixir", {
                { 250351, "Elixir of the Grizzly", L.CONS_F_250351, prof = "alchemy", skill = 300, mats = { { 8846, 2, "Gromsblood" }, { 8839, 1, "Blindweed" }, { 8925, 1, "Crystal Vial" } }, from = L.CONS_FROM_favor240H },
                { 9187, "Elixir of Greater Agility", L.CONS_F_9187, prof = "alchemy", skill = 240, mats = { { 8838, 1, "Sungrass" }, { 3821, 1, "Goldthorn" }, { 8925, 1, "Crystal Vial" } } },
                { 13452, "Elixir of the Mongoose", L.CONS_F_13452, prof = "alchemy", skill = 280, mats = { { 13465, 2, "Mountain Silversage" }, { 13466, 2, "Plaguebloom" }, { 8925, 1, "Crystal Vial" } } },
                { 12820, "Winterfall Firewater", L.CONS_F_12820, from = L.CONS_FROM_furbolg },
                { 246948, "Distilled Firewater", L.CONS_F_246948, prof = "alchemy", skill = 250, mats = { { 3819, 4, "Wintersbite" }, { 8846, 1, "Gromsblood" }, { 3372, 1, "Leaded Vial" } } },
                { 250350, "Elixir of Ferocity", L.CONS_F_250350, prof = "alchemy", skill = 275, mats = { { 8846, 2, "Gromsblood" }, { 8845, 1, "Ghost Mushroom" }, { 8925, 1, "Crystal Vial" } }, from = L.CONS_FROM_favor180H },
                { 9206, "Elixir of Greater Strength", L.CONS_F_9206, prof = "alchemy", skill = 245, mats = { { 8838, 1, "Sungrass" }, { 8846, 1, "Gromsblood" }, { 8925, 1, "Crystal Vial" } } },
                { 8410, "R.O.I.D.S.", L.CONS_F_8410, from = L.CONS_FROM_blasted_u },
                { 13453, "Elixir of Brute Force", L.CONS_F_13453, prof = "alchemy", skill = 275, mats = { { 8846, 2, "Gromsblood" }, { 13466, 2, "Plaguebloom" }, { 8925, 1, "Crystal Vial" } } },
                { 8412, "Ground Scorpok Assay", L.CONS_F_8412, from = L.CONS_FROM_blasted_u },
            } },
            { "food", {
                { 20452, "Smoked Desert Dumplings", L.CONS_F_20452, prof = "cooking", skill = 285, mats = { { 20424, 1, "Sandworm Meat" }, { 3713, 1, "Soothing Spices" } } },
                { 250070, "Bear Bruscitti", L.CONS_F_250070, prof = "cooking", skill = 275, mats = { { 3730, 3, "Big Bear Meat" }, { 3713, 3, "Soothing Spices" } }, from = L.CONS_FROM_unknown },
                { 250071, "Steaming Stag Steak", L.CONS_F_250071, prof = "cooking", skill = 275, mats = { { 5471, 3, "Stag Meat" }, { 3713, 4, "Soothing Spices" } }, from = L.CONS_FROM_unknown },
                { 13934, "Mightfish Steak", L.CONS_F_13934, prof = "cooking", skill = 275, mats = { { 13893, 1, "Large Raw Mightfish" }, { 2692, 1, "Hot Spices" }, { 3713, 1, "Soothing Spices" } }, from = L.CONS_FROM_vendor },
                { 13928, "Grilled Squid", L.CONS_F_13928, prof = "cooking", skill = 240, mats = { { 13755, 1, "Raw Winter Squid" }, { 3713, 1, "Soothing Spices" } } },
                { 250069, "Flank au Poivre", L.CONS_F_250069, prof = "cooking", skill = 275, mats = { { 12203, 3, "Red Wolf Meat" }, { 3713, 3, "Soothing Spices" } }, from = L.CONS_FROM_unknown },
                { 250072, "Swiftstrike Steak", L.CONS_F_250072, prof = "cooking", skill = 275, mats = { { 12202, 3, "Tiger Meat" }, { 3713, 2, "Soothing Spices" } }, from = L.CONS_FROM_unknown },
                { 18045, "Tender Wolf Steak", L.CONS_F_18045, prof = "cooking", skill = 225, mats = { { 12208, 1, "Tender Wolf Meat" }, { 3713, 1, "Soothing Spices" } } },
                { 13810, "Blessed Sunfruit", L.CONS_F_13810 },
            } },
            { "weapon", {
                { 18262, "Elemental Sharpening Stone", L.CONS_F_18262, prof = "blacksmithing", skill = 300, mats = { { 7067, 2, "Elemental Earth" }, { 12365, 3, "Dense Stone" } }, from = L.CONS_FROM_steelbark },
                { 12404, "Dense Sharpening Stone", L.CONS_F_12404, prof = "blacksmithing", mats = { { 12365, 1, "Dense Stone" } } },
                { 12643, "Dense Weightstone", L.CONS_F_12643, prof = "blacksmithing", mats = { { 12365, 1, "Dense Stone" } } },
                { 23122, "Consecrated Sharpening Stone", L.CONS_F_23122 },
            } },
            { "combat", {
                { 13442, "Mighty Rage Potion", L.CONS_F_13442, prof = "alchemy", skill = 255, mats = { { 8846, 2, "Gromsblood" }, { 8925, 1, "Crystal Vial" } } },
                { 250943, "Major Frenzy Potion", L.CONS_F_250943, prof = "alchemy", skill = 290, mats = { { 13466, 2, "Plaguebloom" }, { 8839, 2, "Blindweed" }, { 8925, 1, "Crystal Vial" } } },
                { 250942, "Superior Frenzy Potion", L.CONS_F_250942, prof = "alchemy", skill = 240, mats = { { 8839, 3, "Blindweed" }, { 4625, 2, "Firebloom" }, { 8925, 1, "Crystal Vial" } } },
                { 5634, "Free Action Potion", L.CONS_F_5634, prof = "alchemy", skill = 150, mats = { { 6370, 2, "Blackmouth Oil" }, { 3820, 1, "Stranglekelp" }, { 3372, 1, "Leaded Vial" } } },
                { 20008, "Living Action Potion", L.CONS_F_20008, prof = "alchemy", skill = 285, mats = { { 13467, 2, "Icecap" }, { 13465, 2, "Mountain Silversage" }, { 10286, 2, "Heart of the Wild" }, { 8925, 1, "Crystal Vial" } } },
                { 3387, "Limited Invulnerability Potion", L.CONS_F_3387, prof = "alchemy", skill = 250, mats = { { 8839, 2, "Blindweed" }, { 8845, 1, "Ghost Mushroom" }, { 8925, 1, "Crystal Vial" } } },
                { 13446, "Major Healing Potion", L.CONS_F_13446, prof = "firstaid", skill = 275, mats = { { 8925, 1, "Crystal Vial" }, { 3713, 3, "Soothing Spices" }, { 13464, 1, "Golden Sansam" } } },
                { 11951, "Whipper Root Tuber", L.CONS_F_11951 },
                { 13457, "Greater Fire Protection Potion", L.CONS_F_13457, prof = "alchemy", skill = 290, mats = { { 7068, 1, "Elemental Fire" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } } },
                { 13458, "Greater Nature Protection Potion", L.CONS_F_13458, prof = "alchemy", skill = 290, mats = { { 7067, 1, "Elemental Earth" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } }, patch = "aq" },
                { 13456, "Greater Frost Protection Potion", L.CONS_F_13456, prof = "alchemy", skill = 290, mats = { { 7070, 1, "Elemental Water" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } }, patch = "naxx" },
                { 13459, "Greater Shadow Protection Potion", L.CONS_F_13459, prof = "alchemy", skill = 290, mats = { { 3824, 1, "Shadow Oil" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } }, patch = "naxx" },
                { 10646, "Goblin Sapper Charge", L.CONS_F_10646, prof = "engineering", skill = 205, mats = { { 4338, 1, "Mageweave Cloth" }, { 10505, 3, "Solid Blasting Powder" }, { 10560, 1, "Unstable Trigger" } } },
                { 14530, "Heavy Runecloth Bandage", L.CONS_F_14530, prof = "firstaid", skill = 260, mats = { { 14047, 2, "Runecloth" } } },
            } },
            { "extra", {
                { 10310, "Scroll of Strength IV", L.CONS_F_10310 },
                { 10309, "Scroll of Agility IV", L.CONS_F_10309 },
                { 252488, "Forceful Rugged Armor Kit", L.CONS_F_252488 },
                { 6043, "Iron Counterweight", L.CONS_F_6043, prof = "blacksmithing", skill = 140, mats = { { 3575, 4, "Iron Bar" }, { 3478, 2, "Coarse Grinding Stone" }, { 1705, 1, "Lesser Moonstone" } } },
                { 18641, "Dense Dynamite", L.CONS_F_18641, prof = "engineering", mats = { { 15992, 2, "Dense Blasting Powder" }, { 14047, 3, "Runecloth" } } },
                { 15993, "Thorium Grenade", L.CONS_F_15993, prof = "engineering", skill = 260, mats = { { 15994, 1, "Thorium Widget" }, { 12359, 3, "Thorium Bar" }, { 15992, 3, "Dense Blasting Powder" }, { 14047, 3, "Runecloth" } } },
                { 8956, "Oil of Immolation", L.CONS_F_8956, prof = "alchemy", mats = { { 4625, 1, "Firebloom" }, { 3821, 1, "Goldthorn" }, { 8925, 1, "Crystal Vial" } } },
            } },
        },
        tank = {
            { "flask", {
                { 13510, "Flask of the Titans", L.CONS_F_13510, prof = "alchemy", skill = 300, mats = { { 8846, 20, "Gromsblood" }, { 13423, 6, "Stonescale Oil" }, { 13468, 1, "Black Lotus" }, { 8925, 1, "Crystal Vial" } }, from = L.CONS_FROM_drakk },
                { 274273, "Flask of Natural Accuracy", L.CONS_F_274273, prof = "alchemy", skill = 300, mats = { { 248822, 1, "Death Lotus" }, { 248821, 12, "Demonsage" }, { 13464, 9, "Golden Sansam" }, { 18256, 1, "Imbued Vial" } }, from = L.CONS_FROM_hyjal },
                { 274275, "Flask of Natural Precision", L.CONS_F_274275, prof = "alchemy", skill = 300, mats = { { 248822, 1, "Death Lotus" }, { 248823, 12, "Marefoil" }, { 13463, 9, "Dreamfoil" }, { 18256, 1, "Imbued Vial" } }, from = L.CONS_FROM_hyjal },
            } },
            { "elixir", {
                { 20079, "Spirit of Zanza", L.CONS_F_20079, from = L.CONS_FROM_zg, patch = "zg" },
                { 250329, "Elixir of the Phalanx", L.CONS_F_250329, prof = "alchemy", skill = 250, mats = { { 13464, 2, "Golden Sansam" }, { 8838, 2, "Sungrass" }, { 8925, 1, "Crystal Vial" } }, from = L.CONS_FROM_favor180H },
                { 13453, "Elixir of Brute Force", L.CONS_F_13453, prof = "alchemy", skill = 275, mats = { { 8846, 2, "Gromsblood" }, { 13466, 2, "Plaguebloom" }, { 8925, 1, "Crystal Vial" } } },
                { 250335, "Elixir of Greater Fortitude", L.CONS_F_250335, prof = "alchemy", skill = 200, mats = { { 8838, 3, "Sungrass" }, { 8925, 1, "Crystal Vial" } }, from = L.CONS_FROM_favor120F },
                { 13445, "Elixir of Greater Defense", L.CONS_F_13445, prof = "alchemy", skill = 265, mats = { { 13423, 2, "Stonescale Oil" }, { 8838, 1, "Sungrass" }, { 8925, 1, "Crystal Vial" } } },
                { 21151, "Rumsey Rum Black Label", L.CONS_F_21151, from = L.CONS_FROM_wreckage_u },
                { 18269, "Gordok Green Grog", L.CONS_F_18269, from = L.CONS_FROM_diremaul_u },
                { 250334, "Elixir of Fortitude", L.CONS_F_250334, prof = "alchemy", skill = 150, mats = { { 3821, 4, "Goldthorn" }, { 3372, 1, "Leaded Vial" } } },
                { 9088, "Gift of Arthas", L.CONS_F_9088, prof = "alchemy", skill = 240, mats = { { 8836, 1, "Arthas' Tears" }, { 8839, 1, "Blindweed" }, { 8925, 1, "Crystal Vial" } } },
                { 20004, "Major Troll's Blood Elixir", L.CONS_F_20004, prof = "alchemy", skill = 290, mats = { { 8846, 1, "Gromsblood" }, { 13466, 2, "Plaguebloom" }, { 8925, 1, "Crystal Vial" } } },
            } },
            { "food", {
                { 21023, "Dirge's Kickin' Chimaerok Chops", L.CONS_F_21023, prof = "cooking", skill = 300, mats = { { 2692, 1, "Hot Spices" }, { 9061, 1, "Goblin Rocket Fuel" }, { 8150, 1, "Deeprock Salt" }, { 21024, 1, "Chimaerok Tenderloin" } } },
                { 250068, "Savory Turtle Stew", L.CONS_F_250068, prof = "cooking", skill = 275, mats = { { 3712, 3, "Turtle Meat" }, { 3713, 3, "Soothing Spices" } }, from = L.CONS_FROM_unknown },
                { 20452, "Smoked Desert Dumplings", L.CONS_F_20452, prof = "cooking", skill = 285, mats = { { 20424, 1, "Sandworm Meat" }, { 3713, 1, "Soothing Spices" } } },
                { 250070, "Bear Bruscitti", L.CONS_F_250070, prof = "cooking", skill = 275, mats = { { 3730, 3, "Big Bear Meat" }, { 3713, 3, "Soothing Spices" } }, from = L.CONS_FROM_unknown },
            } },
            { "weapon", {
                { 18262, "Elemental Sharpening Stone", L.CONS_F_18262, prof = "blacksmithing", skill = 300, mats = { { 7067, 2, "Elemental Earth" }, { 12365, 3, "Dense Stone" } }, from = L.CONS_FROM_steelbark },
                { 12404, "Dense Sharpening Stone", L.CONS_F_12404, prof = "blacksmithing", mats = { { 12365, 1, "Dense Stone" } } },
                { 12643, "Dense Weightstone", L.CONS_F_12643, prof = "blacksmithing", mats = { { 12365, 1, "Dense Stone" } } },
            } },
            { "combat", {
                { 13455, "Greater Stoneshield Potion", L.CONS_F_13455, prof = "alchemy", skill = 280, mats = { { 13423, 3, "Stonescale Oil" }, { 10620, 1, "Thorium Ore" }, { 8925, 1, "Crystal Vial" } } },
                { 3387, "Limited Invulnerability Potion", L.CONS_F_3387, prof = "alchemy", skill = 250, mats = { { 8839, 2, "Blindweed" }, { 8845, 1, "Ghost Mushroom" }, { 8925, 1, "Crystal Vial" } } },
                { 13446, "Major Healing Potion", L.CONS_F_13446, prof = "firstaid", skill = 275, mats = { { 8925, 1, "Crystal Vial" }, { 3713, 3, "Soothing Spices" }, { 13464, 1, "Golden Sansam" } } },
                { 11951, "Whipper Root Tuber", L.CONS_F_11951 },
                { 13457, "Greater Fire Protection Potion", L.CONS_F_13457, prof = "alchemy", skill = 290, mats = { { 7068, 1, "Elemental Fire" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } } },
                { 13458, "Greater Nature Protection Potion", L.CONS_F_13458, prof = "alchemy", skill = 290, mats = { { 7067, 1, "Elemental Earth" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } }, patch = "aq" },
                { 13456, "Greater Frost Protection Potion", L.CONS_F_13456, prof = "alchemy", skill = 290, mats = { { 7070, 1, "Elemental Water" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } }, patch = "naxx" },
                { 13459, "Greater Shadow Protection Potion", L.CONS_F_13459, prof = "alchemy", skill = 290, mats = { { 3824, 1, "Shadow Oil" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } }, patch = "naxx" },
                { 5634, "Free Action Potion", L.CONS_F_5634, prof = "alchemy", skill = 150, mats = { { 6370, 2, "Blackmouth Oil" }, { 3820, 1, "Stranglekelp" }, { 3372, 1, "Leaded Vial" } } },
                { 20008, "Living Action Potion", L.CONS_F_20008, prof = "alchemy", skill = 285, mats = { { 13467, 2, "Icecap" }, { 13465, 2, "Mountain Silversage" }, { 10286, 2, "Heart of the Wild" }, { 8925, 1, "Crystal Vial" } } },
                { 13442, "Mighty Rage Potion", L.CONS_F_13442, prof = "alchemy", skill = 255, mats = { { 8846, 2, "Gromsblood" }, { 8925, 1, "Crystal Vial" } } },
                { 14530, "Heavy Runecloth Bandage", L.CONS_F_14530, prof = "firstaid", skill = 260, mats = { { 14047, 2, "Runecloth" } } },
            } },
            { "extra", {
                { 10305, "Scroll of Protection IV", L.CONS_F_10305 },
                { 10307, "Scroll of Stamina IV", L.CONS_F_10307 },
                { 279258, "Wild Leather Armor Kit", L.CONS_F_279258 },
                { 15564, "Rugged Armor Kit", L.CONS_F_15564 },
                { 12645, "Thorium Shield Spike", L.CONS_F_12645, prof = "blacksmithing", skill = 250, mats = { { 12359, 4, "Thorium Bar" }, { 12644, 4, "Dense Grinding Stone" }, { 7076, 2, "Essence of Earth" } } },
                { 8956, "Oil of Immolation", L.CONS_F_8956, prof = "alchemy", mats = { { 4625, 1, "Firebloom" }, { 3821, 1, "Goldthorn" }, { 8925, 1, "Crystal Vial" } } },
                { 15993, "Thorium Grenade", L.CONS_F_15993, prof = "engineering", skill = 260, mats = { { 15994, 1, "Thorium Widget" }, { 12359, 3, "Thorium Bar" }, { 15992, 3, "Dense Blasting Powder" }, { 14047, 3, "Runecloth" } } },
            } },
        },
    },
}
Consumables.LISTS = LISTS

local ENCHANTS = {
    dps = {
        { spell = 20034, slot = "weapon", name = "Crusader", effect = L.ENCH_E_20034, prof = "enchanting", skill = 300, mats = { { 14344, 4, "Large Brilliant Shard" }, { 12811, 2, "Righteous Orb" } } },
        { spell = 23799, slot = "weapon", name = "Strength", effect = L.ENCH_E_23799, prof = "enchanting", skill = 290, mats = { { 14344, 6, "Large Brilliant Shard" }, { 16203, 6, "Greater Eternal Essence" }, { 16204, 4, "Illusion Dust" }, { 7076, 2, "Essence of Earth" } } },
        { spell = 1248668, slot = "twohand", name = "Strength", effect = L.ENCH_E_1248668, prof = "enchanting", skill = 290, mats = { { 14344, 8, "Large Brilliant Shard" }, { 16203, 10, "Greater Eternal Essence" }, { 16204, 8, "Illusion Dust" }, { 12363, 4, "Arcane Crystal" } } },
        { 18329, "Arcanum of Rapidity", L.ENCH_I_18329, slot = "headlegs", mats = { { 18332, 1, "Libram of Rapidity" }, { 18335, 1, "Pristine Black Diamond" }, { 14344, 2, "Large Brilliant Shard" }, { 12938, 2, "Blood of Heroes" } }, from = L.CONS_FROM_lydros },
        { 11645, "Lesser Arcanum of Voracity", L.ENCH_I_11645, slot = "headlegs", mats = { { 11737, 1, "Libram of Voracity" }, { 11754, 1, "Black Diamond" }, { 11951, 4, "Whipper Root Tuber" }, { 11563, 4, "Crystal Force" } }, from = L.CONS_FROM_mathredis },
        { 23548, "Might of the Scourge", L.ENCH_I_23548, slot = "shoulder", from = L.CONS_FROM_naxx, patch = "naxx" },
        { 20077, "Zandalar Signet of Might", L.ENCH_I_20077, slot = "shoulder", from = L.CONS_FROM_zg_rep, patch = "zg" },
        { spell = 20025, slot = "chest", name = "Greater Stats", effect = L.ENCH_E_20025, prof = "enchanting", skill = 300, mats = { { 14344, 4, "Large Brilliant Shard" }, { 16204, 15, "Illusion Dust" }, { 16203, 10, "Greater Eternal Essence" } } },
        { spell = 1219587, slot = "cloak", name = "Agility", effect = L.ENCH_E_1219587, prof = "enchanting", skill = 300, mats = { { 16203, 3, "Greater Eternal Essence" }, { 16204, 9, "Illusion Dust" }, { 7078, 1, "Essence of Fire" } }, from = L.CONS_FROM_favor240H },
        { spell = 25084, slot = "cloak", name = "Subtlety", effect = L.ENCH_E_25084, prof = "enchanting", skill = 300, mats = { { 20725, 4, "Nexus Crystal" }, { 14344, 6, "Large Brilliant Shard" }, { 11754, 2, "Black Diamond" } }, from = L.CONS_FROM_aq, patch = "aq" },
        { spell = 13882, slot = "cloak", name = "Lesser Agility", effect = L.ENCH_E_13882, prof = "enchanting", skill = 225, mats = { { 11174, 1, "Lesser Nether Essence" } } },
        { spell = 20010, slot = "bracer", name = "Superior Strength", effect = L.ENCH_E_20010, prof = "enchanting", skill = 295, mats = { { 16204, 6, "Illusion Dust" }, { 16203, 6, "Greater Eternal Essence" } } },
        { spell = 1248640, slot = "gloves", name = "Superior Strength", effect = L.ENCH_E_1248640, prof = "enchanting", skill = 300, mats = { { 20725, 4, "Nexus Crystal" }, { 16203, 8, "Greater Eternal Essence" }, { 7076, 2, "Essence of Earth" } }, from = L.CONS_FROM_favor240H },
        { spell = 25080, slot = "gloves", name = "Superior Agility", effect = L.ENCH_E_25080, prof = "enchanting", skill = 300, mats = { { 20725, 3, "Nexus Crystal" }, { 14344, 8, "Large Brilliant Shard" }, { 7082, 4, "Essence of Air" } }, from = L.CONS_FROM_aq, patch = "aq" },
        { spell = 20013, slot = "gloves", name = "Greater Strength", effect = L.ENCH_E_20013, prof = "enchanting", skill = 295, mats = { { 16203, 4, "Greater Eternal Essence" }, { 16204, 4, "Illusion Dust" } } },
        { spell = 20023, slot = "boots", name = "Greater Agility", effect = L.ENCH_E_20023, prof = "enchanting", skill = 295, mats = { { 16203, 8, "Greater Eternal Essence" } } },
        { spell = 1328948, slot = "boots", name = "Speed", effect = L.ENCH_E_1328948, prof = "enchanting", skill = 280, mats = { { 11178, 2, "Large Radiant Shard" }, { 11176, 8, "Dream Dust" }, { 11175, 2, "Greater Nether Essence" }, { 12361, 1, "Blue Sapphire" } }, from = L.CONS_FROM_favor180H },
        { spell = 1249019, slot = "necklace", name = "Strength", effect = L.ENCH_E_1249019, prof = "enchanting", skill = 210, mats = { { 11175, 4, "Greater Nether Essence" }, { 11178, 2, "Large Radiant Shard" }, { 11176, 10, "Dream Dust" }, { 249410, 4, "Sulfuric Acid" }, { 249425, 4, "Bauxite" } }, from = L.CONS_FROM_favor120F },
        { spell = 1249059, slot = "necklace", name = "Agility", effect = L.ENCH_E_1249059, prof = "enchanting", skill = 210, mats = { { 11175, 2, "Greater Nether Essence" }, { 11178, 2, "Large Radiant Shard" }, { 11176, 6, "Dream Dust" }, { 249410, 4, "Sulfuric Acid" }, { 249430, 2, "Magenta Dye" } }, from = L.CONS_FROM_favor120F },
    },
    tank = {
        { spell = 20034, slot = "weapon", name = "Crusader", effect = L.ENCH_E_20034, prof = "enchanting", skill = 300, mats = { { 14344, 4, "Large Brilliant Shard" }, { 12811, 2, "Righteous Orb" } } },
        { spell = 1248760, slot = "weapon", name = "Recovery", effect = L.ENCH_E_1248760, prof = "enchanting", skill = 140, mats = { { 11083, 6, "Soul Dust" }, { 11084, 4, "Large Glimmering Shard" }, { 11082, 6, "Greater Astral Essence" }, { 249391, 4, "Pyrite" }, { 2775, 4, "Silver Ore" } }, from = L.CONS_FROM_favor45 },
        { spell = 23800, slot = "weapon", name = "Agility", effect = L.ENCH_E_23800, prof = "enchanting", skill = 290, mats = { { 14344, 6, "Large Brilliant Shard" }, { 16203, 6, "Greater Eternal Essence" }, { 16204, 4, "Illusion Dust" }, { 7082, 2, "Essence of Air" } } },
        { spell = 1219581, slot = "shield", name = "Excellent Stamina", effect = L.ENCH_E_1219581, prof = "enchanting", skill = 300, mats = { { 14344, 6, "Large Brilliant Shard" }, { 16204, 18, "Illusion Dust" }, { 7076, 2, "Essence of Earth" } }, from = L.CONS_FROM_hyjal_e },
        { spell = 20017, slot = "shield", name = "Greater Stamina", effect = L.ENCH_E_20017, prof = "enchanting", skill = 265, mats = { { 11176, 6, "Dream Dust" } } },
        { spell = 1220623, slot = "shield", name = "Critical Strike", effect = L.ENCH_E_1220623, prof = "enchanting", skill = 300, mats = { { 14344, 5, "Large Brilliant Shard" }, { 16204, 15, "Illusion Dust" }, { 12938, 1, "Blood of Heroes" } }, from = L.CONS_FROM_hyjal_e },
        { 19782, "Presence of Might", L.ENCH_I_19782, slot = "headlegs", mats = { { 22637, 1, "Primal Hakkari Idol" }, { 19813, 1, "Punctured Voodoo Doll" } }, from = L.CONS_FROM_zg_idol, patch = "zg" },
        { 11642, "Lesser Arcanum of Constitution", L.ENCH_I_11642, slot = "headlegs", mats = { { 11733, 1, "Libram of Constitution" }, { 11754, 1, "Black Diamond" }, { 8411, 1, "Lung Juice Cocktail" }, { 11952, 4, "Night Dragon's Breath" } }, from = L.CONS_FROM_mathredis },
        { 18331, "Arcanum of Protection", L.ENCH_I_18331, slot = "headlegs", mats = { { 18334, 1, "Libram of Protection" }, { 18335, 1, "Pristine Black Diamond" }, { 14344, 2, "Large Brilliant Shard" }, { 12735, 1, "Frayed Abomination Stitching" } }, from = L.CONS_FROM_lydros },
        { 11643, "Lesser Arcanum of Tenacity", L.ENCH_I_11643, slot = "headlegs", mats = { { 11734, 1, "Libram of Tenacity" }, { 11754, 1, "Black Diamond" }, { 11753, 1, "Eye of Kajal" }, { 11564, 4, "Crystal Ward" } }, from = L.CONS_FROM_mathredis },
        { 23549, "Fortitude of the Scourge", L.ENCH_I_23549, slot = "shoulder", from = L.CONS_FROM_naxx, patch = "naxx" },
        { 20077, "Zandalar Signet of Might", L.ENCH_I_20077, slot = "shoulder", from = L.CONS_FROM_zg_rep, patch = "zg" },
        { spell = 20026, slot = "chest", name = "Major Stamina", effect = L.ENCH_E_20026, prof = "enchanting", skill = 275, mats = { { 16204, 6, "Illusion Dust" }, { 14343, 1, "Small Brilliant Shard" } } },
        { spell = 25086, slot = "cloak", name = "Dodge", effect = L.ENCH_E_25086, prof = "enchanting", skill = 300, mats = { { 20725, 3, "Nexus Crystal" }, { 14344, 8, "Large Brilliant Shard" }, { 12809, 8, "Guardian Stone" } }, from = L.CONS_FROM_aq, patch = "aq" },
        { spell = 20015, slot = "cloak", name = "Superior Defense", effect = L.ENCH_E_20015, prof = "enchanting", skill = 285, mats = { { 16204, 8, "Illusion Dust" } } },
        { spell = 1219587, slot = "cloak", name = "Agility", effect = L.ENCH_E_1219587, prof = "enchanting", skill = 300, mats = { { 16203, 3, "Greater Eternal Essence" }, { 16204, 9, "Illusion Dust" }, { 7078, 1, "Essence of Fire" } }, from = L.CONS_FROM_favor240H },
        { spell = 20011, slot = "bracer", name = "Superior Stamina", effect = L.ENCH_E_20011, prof = "enchanting", skill = 300, mats = { { 16204, 15, "Illusion Dust" } } },
        { spell = 1248665, slot = "bracer", name = "Superior Deflection", effect = L.ENCH_E_1248665, prof = "enchanting", skill = 300, mats = { { 14344, 3, "Large Brilliant Shard" } }, from = L.CONS_FROM_favor240H },
        { spell = 25072, slot = "gloves", name = "Threat", effect = L.ENCH_E_25072, prof = "enchanting", skill = 300, mats = { { 20725, 4, "Nexus Crystal" }, { 14344, 6, "Large Brilliant Shard" }, { 18512, 8, "Larval Acid" } }, from = L.CONS_FROM_aq, patch = "aq" },
        { spell = 1248640, slot = "gloves", name = "Superior Strength", effect = L.ENCH_E_1248640, prof = "enchanting", skill = 300, mats = { { 20725, 4, "Nexus Crystal" }, { 16203, 8, "Greater Eternal Essence" }, { 7076, 2, "Essence of Earth" } }, from = L.CONS_FROM_favor240H },
        { spell = 20020, slot = "boots", name = "Greater Stamina", effect = L.ENCH_E_20020, prof = "enchanting", skill = 260, mats = { { 11176, 6, "Dream Dust" } } },
        { spell = 1328948, slot = "boots", name = "Speed", effect = L.ENCH_E_1328948, prof = "enchanting", skill = 280, mats = { { 11178, 2, "Large Radiant Shard" }, { 11176, 8, "Dream Dust" }, { 11175, 2, "Greater Nether Essence" }, { 12361, 1, "Blue Sapphire" } }, from = L.CONS_FROM_favor180H },
        { spell = 1249060, slot = "necklace", name = "Deflection", effect = L.ENCH_E_1249060, prof = "enchanting", skill = 210, mats = { { 11175, 8, "Greater Nether Essence" }, { 11178, 2, "Large Radiant Shard" }, { 11176, 2, "Dream Dust" }, { 249409, 2, "Cerulean Dye" }, { 249430, 2, "Magenta Dye" } }, from = L.CONS_FROM_favor120F },
    },
}

Consumables.ENCHANTS = ENCHANTS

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

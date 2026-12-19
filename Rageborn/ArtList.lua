local ADDON, ns = ...

-- Rageborn: the game's own proc overlay art, by file ID (facts about the client's files;
-- the list of IDs and names comes from SpellActivationOverlay's texname.lua). The third
-- value is the class whose proc the piece was drawn for, the gallery's heading for it. A file the
-- client lacks is not offered (Styles.FileExists).
--
-- Six pieces are newer than that list and have no file name: they come from retail's own
-- SpellActivationOverlay table (build 12.1.7.71535), named after the spell that shows them.
-- Essence Burst, Lifespark, Hyperthermia and Overpowered Missiles are in the Forever client's
-- files (build 1.60.1.71542); Voidfall and Moment of Craving are not.
--
-- ART_ABSENT: the pieces Forever's files lack. The client cannot be asked: it says yes to a
-- file ID it does not have and then draws a plain block of colour (0.5.0 offered these two,
-- and blocks of colour is what the owner saw), so the answer comes from the build's file list.
-- `python3 -I tools/check_art.py` compares both tables with the newest Forever build; run it
-- after a patch, and take a piece out of ART_ABSENT once its file is there.
ns.ART_ABSENT = {
    [7549744] = true,     -- Voidfall
    [7549806] = true,     -- Moment of Craving
}
ns.ART = {
    { 449486, "Arcane Missiles", "MAGE" },
    { 1027131, "Arcane Missiles 1", "MAGE" },
    { 1027132, "Arcane Missiles 2", "MAGE" },
    { 1027133, "Arcane Missiles 3", "MAGE" },
    { 450913, "Art of War", "PALADIN" },
    { 460830, "Backlash", "WARLOCK" },
    { 801266, "Backlash Green", "WARLOCK" },
    { 1030393, "Bandits Guile", "ROGUE" },
    { 510822, "Berserk", "DRUID" },
    { 511104, "Blood Boil", "DEATHKNIGHT" },
    { 449487, "Blood Surge", "WARRIOR" },
    { 449488, "Brain Freeze", "MAGE" },
    { 603338, "Dark Tiger", "MONK" },
    { 461878, "Dark Transformation", "DEATHKNIGHT" },
    { 459313, "Daybreak", "PALADIN" },
    { 2851787, "Demonic Core", "WARLOCK" },
    { 2888300, "Demonic Core Green", "WARLOCK" },
    { 511469, "Denounce", "PALADIN" },
    { 1057288, "Echo of the Elements", "SHAMAN" },
    { 450914, "Eclipse Moon", "DRUID" },
    { 450915, "Eclipse Sun", "DRUID" },
    { 4699056, "Essence Burst", "EVOKER" },
    { 510823, "Feral OmenOfClarity", "DRUID" },
    { 450916, "Focus Fire", "HUNTER" },
    { 449489, "Frozen Fingers", "MAGE" },
    { 467696, "Fulmination", "SHAMAN" },
    { 460831, "Fury of Stormrage", "DRUID" },
    { 450917, "GenericArc 01", "GENERIC" },
    { 450918, "GenericArc 02", "GENERIC" },
    { 450919, "GenericArc 03", "GENERIC" },
    { 450920, "GenericArc 04", "GENERIC" },
    { 450921, "GenericArc 05", "GENERIC" },
    { 450922, "GenericArc 06", "GENERIC" },
    { 450923, "GenericTop 01", "GENERIC" },
    { 450924, "GenericTop 02", "GENERIC" },
    { 450925, "Grand Crusader", "PALADIN" },
    { 459314, "Hand of Light", "PALADIN" },
    { 2851788, "High Tide", "SHAMAN" },
    { 449490, "Hot Streak", "MAGE" },
    { 6160021, "Hyperthermia", "MAGE" },
    { 449491, "Imp Empowerment", "WARLOCK" },
    { 801267, "Imp Empowerment Green", "WARLOCK" },
    { 457658, "Impact", "MAGE" },
    { 458740, "Killing Machine", "DEATHKNIGHT" },
    { 4699057, "Lifespark", "EVOKER" },
    { 450926, "Lock and Load", "HUNTER" },
    { 450927, "Maelstrom Weapon", "SHAMAN" },
    { 1028136, "Maelstrom Weapon 1", "SHAMAN" },
    { 1028137, "Maelstrom Weapon 2", "SHAMAN" },
    { 1028138, "Maelstrom Weapon 3", "SHAMAN" },
    { 1028139, "Maelstrom Weapon 4", "SHAMAN" },
    { 450928, "Master Marksman", "HUNTER" },
    { 458741, "Molten Core", "WARLOCK" },
    { 801268, "Molten Core Green", "WARLOCK" },
    { 7549806, "Moment of Craving", "DEMONHUNTER" },
    { 1001511, "Monk Blackout Kick", "MONK" },
    { 623950, "Monk Ox", "MONK" },
    { 1028091, "Monk Ox 2", "MONK" },
    { 1028092, "Monk Ox 3", "MONK" },
    { 623951, "Monk Serpent", "MONK" },
    { 623952, "Monk Tiger", "MONK" },
    { 1001512, "Monk Tiger Palm", "MONK" },
    { 450929, "Nature's Grace", "DRUID" },
    { 511105, "Necropolis", "DEATHKNIGHT" },
    { 449492, "Nightfall", "WARLOCK" },
    { 6160020, "Overpowered Missiles", "MAGE" },
    { 898423, "Predatory Swiftness", "DRUID" },
    { 1518303, "Predatory Swiftness Green", "DRUID" },
    { 962497, "Raging Blow", "WARRIOR" },
    { 450930, "Rime", "DEATHKNIGHT" },
    { 469752, "Serendipity", "PRIEST" },
    { 656728, "Shadow Word Insanity", "PRIEST" },
    { 627609, "Shadow of Death", "DEATHKNIGHT" },
    { 463452, "Shooting Stars", "DRUID" },
    { 450931, "Slice and Dice", "ROGUE" },
    { 449493, "Sudden Death", "WARRIOR" },
    { 450932, "Sudden Doom", "DEATHKNIGHT" },
    { 592058, "Surge of Darkness", "PRIEST" },
    { 450933, "Surge of Light", "PRIEST" },
    { 449494, "Sword and Board", "WARRIOR" },
    { 1029138, "Thrill of the Hunt 1", "HUNTER" },
    { 1029139, "Thrill of the Hunt 2", "HUNTER" },
    { 1029140, "Thrill of the Hunt 3", "HUNTER" },
    { 774420, "Tooth and Claw", "DRUID" },
    { 627610, "Ultimatum", "WARRIOR" },
    { 7549744, "Voidfall", "DEMONHUNTER" },
    { 603339, "White Tiger", "MONK" },
}

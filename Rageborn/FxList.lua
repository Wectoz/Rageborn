local ADDON, ns = ...

-- Rageborn: the animated button effects. Written by tools/fx_sheet.py pack from the
-- modules in docs/fx: do not edit by hand.
--   size     the flipbook's cell against the button
--   x, y     where the cell's centre sits from the button's, in button sides (y up)
--   seconds  one loop
--   blend    "ADD" drawn as light, "BLEND" drawn solid
ns.FxList = {
    { key = "flames", label = "Flames", size = 1.7778, x = 0.0000, y = 0.2222, seconds = 1.60, blend = "ADD" },
    { key = "embers", label = "Embers", size = 1.7778, x = 0.0000, y = 0.0833, seconds = 2.40, blend = "ADD" },
    { key = "storm", label = "Storm", size = 1.7778, x = 0.0000, y = 0.0000, seconds = 1.40, blend = "ADD" },
    { key = "blood", label = "Blood", size = 1.7778, x = 0.0000, y = -0.1111, seconds = 3.20, blend = "BLEND" },
    { key = "warcry", label = "War cry", size = 1.8824, x = 0.0000, y = 0.2353, seconds = 1.80, blend = "ADD" },
    { key = "steel", label = "Steel", size = 1.7778, x = 0.0000, y = 0.0000, seconds = 2.20, blend = "BLEND" },
}
ns.FxList.COLS, ns.FxList.ROWS, ns.FxList.FRAMES = 8, 4, 32

# The Trinkets page's numbers

`Rageborn/Trinkets.lua` lists, for Arms, Fury and Protection, the trinkets the top 100 warriors on Warcraft Logs wear. To bring it up to date (a new raid, a patch, a few weeks of new logs):

1. Open a raid's rankings on https://forever.warcraftlogs.com in a browser and run `tally.js` in the console for each raid. It reads the "Trnk" column of the top 100 for every boss and spec.
2. Save the counts as `wcl-<date>.json`, in the shape of the one that is here.
3. `python3 tools/trinkets/sums.py tools/trinkets/wcl-<date>.json` adds them up over the raids.
4. Write the numbers into `Rageborn/Trinkets.lua` (`seen`, `SAMPLE`, `READ`, `READ_TEXT`), put new trinkets in and reorder. `tests/test_trinkets.lua` fails until the numbers match the file.

What a trinket gives comes from the client's data (wago.tools: `ItemEffect`, `ItemXItemEffect`, `SpellEffect`) and Wowhead's tooltip. Many trinkets are missing from `ItemSparse`, so their names and stats come from Wowhead. Sources come from Wowhead and the guides.

Things to know:

- Warcraft Logs ranks tanks by damage, so the Protection list shows threat trinkets. The list "For staying alive" is from guides.
- Seal of the Dawn is counted on the undead bosses only (`undead` in the JSON).
- The guides and sims read on 2026-12-18: ConquestCapped's BiS pages, MythicSim's and SixtySim's trinket sims, Zockify, RankedBoost. They disagree with each other; the logs decided the order.

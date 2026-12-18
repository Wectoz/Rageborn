# Adds up a Warcraft Logs tally (tools/trinkets/wcl-<date>.json) over its raids: for each spec,
# how many of the top-100 parses wore each trinket. These are the "seen" numbers and the sample
# sizes in Rageborn/Trinkets.lua.
# Run from the repo root: python3 tools/trinkets/sums.py tools/trinkets/wcl-2026-12-18.json
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
for spec in ("Arms", "Fury", "Protection"):
    n, worn = 0, {}
    for zone in data["zones"].values():
        n += zone[spec]["n"]
        for item, count in zone[spec]["worn"].items():
            worn[item] = worn.get(item, 0) + count
    print(f"{spec}: {n} parses")
    for item, count in sorted(worn.items(), key=lambda kv: -kv[1]):
        if count * 200 >= n or item in data["names"]:        # half a percent and up, and the named ones
            print(f"  {count:5d}  {100 * count / n:5.1f}%  {item:>6}  {data['names'].get(item, '')}")
    u = data["undead"][spec]
    print(f"  on {' and '.join(data['undead']['bosses'].values())}: {u['worn']} of {u['n']} wore {data['names'][data['undead']['item']]}")

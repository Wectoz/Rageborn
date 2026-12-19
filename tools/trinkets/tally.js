// Counts the trinkets of the top 100 Arms, Fury and Protection warriors on every boss of a raid.
// Warcraft Logs shows them in the "Trnk" column of its rankings; this reads the same table the
// page loads. Open https://forever.warcraftlogs.com/zone/rankings/<zone> in a browser, paste
// this into the console, then run for example
//   await tally(3002, [3337,3338,3345,3346,3344,3339,3340,3341,3342,3343,3347,3348,3349], 20)
// zone, boss ids and raid size as of 2026-12-18 (the boss ids are in the page's boss menu):
//   3002 Hyjal Summit, 20 players   3003 Barrow Deeps, 10 players: 3491,3486,3489,3483,3484,3487,3485,3490,3488
//   3001 Onyxia, 40 players: 251084
// It asks for one table every 1.2 seconds. Put the result in tools/trinkets/wcl-<date>.json,
// add it up with tools/trinkets/sums.py and write the numbers into Rageborn/Trinkets.lua.
async function tally(zone, bosses, size) {
  const out = {};
  for (const spec of ['Fury', 'Arms', 'Protection']) {
    const s = out[spec] = { n: 0, worn: {}, pairs: {}, boss: {} };
    for (const boss of bosses) {
      const url = `/zone/rankings/table/${zone}/dps/${boss}/3/${size}/1/Warrior/${spec}/0/0/0/0/0/` +
        '?search=&page=1&affixes=0&faction=0&dpstype=rdps&restricted=0&hardmode=null&includeProgressMap=true&externalBuffs=0';
      const text = await (await fetch(url, { headers: { 'X-Requested-With': 'XMLHttpRequest' } })).text();
      const here = { n: 0, worn: {} };
      for (const cell of text.matchAll(/trinketsCell: '([^']*)'/g)) {
        const ids = [...cell[1].matchAll(/item=(\d+)/g)].map(m => m[1]);
        if (!ids.length) continue;
        here.n++;
        for (const id of new Set(ids)) {
          s.worn[id] = (s.worn[id] || 0) + 1;
          here.worn[id] = (here.worn[id] || 0) + 1;
        }
        const pair = [...ids].sort().join('+');
        s.pairs[pair] = (s.pairs[pair] || 0) + 1;
      }
      s.n += here.n;
      s.boss[boss] = here;
      await new Promise(done => setTimeout(done, 1200));
    }
  }
  return JSON.stringify(out);
}

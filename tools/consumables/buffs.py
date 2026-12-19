# Writes Rageborn/ReadyData.lua: what the raid-ready check (Rageborn/Ready.lua) looks for.
# Run from the repo root, after gen.py: python3 tools/consumables/buffs.py
# Needs the Forever client's data tables as CSV in /tmp/wowf, from
# https://wago.tools/db2/<Table>/csv?build=<build>: ItemSparse, ItemEffect, ItemXItemEffect,
# SpellName, SpellEffect, SpellMisc, SpellDuration, SpellItemEnchantment, SpellEquippedItems.
# Build used: 1.60.1.71542.
#
# For every flask, elixir and food row of Rageborn/Consumables.lua: the buff the item leaves
# (the spell it casts when that lasts, else the lasting spell that one triggers: food gives
# its buff after ten seconds of eating). For every weapon row: the temporary enchantment.
# Besides the rows: every flask of the game, and every buff a food of the game leaves, so a
# flask or a meal that is not on the lists still counts.
import csv, re, collections
csv.field_size_limit(10**9)
D = '/tmp/wowf/'
BUILD = '1.60.1.71542'
def load(n): return list(csv.DictReader(open(D + n + '.csv', encoding='utf-8')))
names = {r['ID']: r['Display_lang'] for r in load('ItemSparse')}
sn = {r['ID']: re.sub(r'\s+', ' ', r['Name_lang']) for r in load('SpellName')}
ie = {r['ID']: r for r in load('ItemEffect')}
uses = collections.defaultdict(list)
for r in load('ItemXItemEffect'):
    if r['ItemEffectID'] in ie: uses[r['ItemID']].append(ie[r['ItemEffectID']]['SpellID'])
effects = collections.defaultdict(list)
for r in load('SpellEffect'): effects[r['SpellID']].append(r)
misc = {r['SpellID']: r for r in load('SpellMisc')}
dur = {r['ID']: int(r['Duration']) for r in load('SpellDuration')}
def seconds(s):
    m = misc.get(s)
    return dur.get(m['DurationIndex'], 0) // 1000 if m else 0
APPLY_AURA, ENCHANT_TEMP = '6', '54'
REGEN = ('84', '85')        # the health or mana you get back while you eat or drink
LASTS = 300                 # a buff of five minutes or more is the one that stays
def auras(s): return [e for e in effects[s] if e['Effect'] == APPLY_AURA]
def eating(s): return any(e['EffectAura'] in REGEN for e in effects[s])

# The buff an item leaves: (spell, seconds) or None.
def buff(item):
    for s in uses[item]:
        if seconds(s) >= LASTS and auras(s) and not eating(s): return s, seconds(s)
    for s in uses[item]:
        for e in effects[s]:
            t = e['EffectTriggerSpell']
            if t != '0' and seconds(t) >= LASTS and auras(t) and not eating(t): return t, seconds(t)
    return None
fits = {r['SpellID']: r['EquippedItemSubclass'] for r in load('SpellEquippedItems') if r['EquippedItemClass'] == '2'}
# The temporary enchantment an item puts on a weapon, and the kinds of weapon it goes on (a
# bit per weapon subclass: 0 axes ... 4 maces ... 7 swords).
def enchant(item):
    for s in uses[item]:
        for e in effects[s]:
            if e['Effect'] == ENCHANT_TEMP: return e['EffectMiscValue_0'], fits[s]
    return None

src = open('Rageborn/Consumables.lua').read()
lists = src[src.index('local LISTS'):src.index('Consumables.LISTS')]
def rows(section):
    ids = []
    for m in re.finditer(r'\{ "%s", \{(.*?)\n            \} \}' % section, lists, re.S):
        for i in re.findall(r'\n\s+\{ (\d+), "', m.group(1)):
            if i not in ids: ids.append(i)
    return ids

out, lasts = [], {}
for section in ('flask', 'elixir', 'food'):
    for i in rows(section):
        b = buff(i); assert b, (section, i, names.get(i))
        out.append('    [%s] = %s,%s-- %s: %s, %d min\n' % (i, b[0], ' ' * max(1, 20 - len(i) - len(b[0])), names[i], sn[b[0]], b[1] // 60))
        lasts[b[0]] = b[1]
# What each elixir's buff gives, for "one elixir per stat": spell -> { stat = points }.
# Left out: what is no stat (a size change, a chance to hit back with a disease).
STAT = {('29', '0'): 'str', ('29', '1'): 'agi', ('29', '2'): 'sta', ('29', '3'): 'int', ('29', '4'): 'spi'}
PLAIN = {'290': 'crit', '99': 'ap', '34': 'health', '674': 'armor', '161': 'regen'}
NO_STAT = ('61', '42')
stats, seen = [], set()
for i in rows('elixir'):
    b = buff(i)[0]
    if b in seen: continue
    seen.add(b)
    gives = []
    for e in auras(b):
        a, m = e['EffectAura'], e['EffectMiscValue_0']
        if a in NO_STAT: continue
        key = STAT.get((a, m)) or PLAIN.get(a) or (a == '22' and 'res' + m) or ('a%sm%s' % (a, m))
        gives.append('%s = %d' % (key, float(e['EffectBasePointsF'])))
    assert gives, (i, b)
    stats.append('    [%s] = { %s },%s-- %s\n' % (b, ', '.join(gives), ' ' * max(1, 34 - len(b) - len(', '.join(gives))), names[i]))
stones, stonefits = [], []
for i in rows('weapon'):
    e = enchant(i); assert e, (i, names.get(i))
    stones.append('    [%s] = %s,%s-- %s\n' % (i, e[0], ' ' * max(1, 20 - len(i) - len(e[0])), names[i]))
    stonefits.append('    [%s] = %s,%s-- %s\n' % (i, e[1], ' ' * max(1, 20 - len(i) - len(e[1])), names[i]))

# what a shaman's totem puts on a weapon for ten seconds at a time (Windfury, Flametongue):
# kept up by the totem, so its few seconds are not "about to run out"
totems = sorted((r['ID'] for r in load('SpellItemEnchantment') if re.search(r' Totem \d+$', r['Name_lang']) and 0 < int(r['Duration']) <= 60), key=int)
assert '1783' in totems
# every flask: an item named "Flask of ..." whose own spell lasts an hour or more
flasks = sorted({s for i, n in names.items() if n.startswith('Flask of ') for s in uses[i] if seconds(s) >= 3600 and auras(s)}, key=int)
# every food buff: what an item you eat or drink leaves, and every spell named Well Fed
# (the buff of a food that is cooked into another, a feast)
foods = {s for s, n in sn.items() if n == 'Well Fed'}
for i in list(uses):
    if i not in names: continue
    for s in uses[i]:
        if not (eating(s) or any(eating(e['EffectTriggerSpell']) for e in effects[s])): continue
        for e in effects[s]:
            t = e['EffectTriggerSpell']
            # 7200 and 3600: world buffs a test item hands out, not food
            if t != '0' and LASTS <= seconds(t) <= 1800 and auras(t) and not eating(t): foods.add(t)
foods |= {s for s in ('18192', '18194', '22730') if s in sn}    # Classic foods that are not in Forever's items but in its spells
foods = sorted(foods, key=int)
def wrap(ids, per=10):
    return ''.join('    ' + ', '.join(ids[k:k + per]) + ',\n' for k in range(0, len(ids), per))

lua = '''local ADDON, ns = ...

-- Rageborn: what the raid-ready check looks for, as data. Generated by
-- tools/consumables/buffs.py from the Forever client's own data tables (build %s);
-- run it again after tools/consumables/gen.py, so a new row gets its buff.
local ReadyData = {}
ns.ReadyData = ReadyData

-- The buff each flask, elixir and food of the Consumables lists leaves: item -> spell.
-- Food gives it after ten seconds of eating. Two items can leave the same buff.
ReadyData.BUFF = {
%s}

-- What each elixir's buff gives: spell -> { stat = points }. Two elixirs with the same stat
-- don't add up on Forever, so the check counts an elixir only for a stat it is the best at.
ReadyData.STATS = {
%s}

-- The temporary enchantment each row of "On the weapon" puts on it: item -> enchantment.
ReadyData.STONE = {
%s}

-- The weapons each of those goes on: item -> a bit per kind of weapon (the game's weapon
-- subclass: 0 and 1 axes, 4 and 5 maces, 6 polearms, 7 and 8 swords, 10 staves, 13 fist
-- weapons, 15 daggers). A weightstone is for blunt weapons only, a plain sharpening stone
-- for edged ones; the Elemental and the Consecrated stone go on both.
ReadyData.FITS = {
%s}

-- How long each buff of BUFF lasts when it is fresh, in seconds: spell -> seconds.
ReadyData.LASTS = {
%s}

-- What a shaman's totem keeps on a weapon, ten seconds at a time: Windfury and Flametongue
-- Totem, every rank. A stone can't go on with it, and its seconds are not "about to run out".
ReadyData.TOTEM = {
%s}

-- Every flask in the game, on the lists or not.
ReadyData.FLASKS = {
%s}

-- Every buff a food or drink of the game leaves. Most are named as WELL_FED is; a meal
-- from an item the data does not have yet is found by that name.
ReadyData.FOODS = {
%s}
ReadyData.WELL_FED = 19705
''' % (BUILD, ''.join(out), ''.join(stats), ''.join(stones), ''.join(stonefits), ''.join('    [%s] = %d,\n' % kv for kv in sorted(lasts.items(), key=lambda kv: int(kv[0]))), ''.join('    [%s] = true,\n' % t for t in totems), wrap(flasks), wrap(foods))
assert '19705' in foods
open('Rageborn/ReadyData.lua', 'w').write(lua)
print(len(out), len(stats), len(stones), len(flasks), len(foods))

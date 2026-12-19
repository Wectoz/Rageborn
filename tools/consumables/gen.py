# Writes Rageborn/Consumables.lua and the Consumables block of Rageborn/Locale.lua.
# Run from the repo root: python3 tools/consumables/gen.py
# Then run tools/consumables/buffs.py: the raid-ready check needs the buff of every new row.
# Needs each client's data tables as CSV in /tmp/wowf (Forever) and /tmp/wowera (Era), from
# https://wago.tools/db2/<Table>/csv?build=<build>: ItemSparse, SpellName, SpellEffect,
# SkillLine, SkillLineAbility, SpellReagents. Builds used: 1.60.1.71542 and 1.15.9.70576.
# The order of items, their notes and the "from" texts are written by hand below. Forever's
# sources come from community sites read on 2026-11-25 (wow.gg, warcraft.wiki.gg, zockify,
# the Blizzard forums); "unconfirmed" marks a Classic source nobody has verified on Forever.
# 2026-12-18, after Hyjal Summit, the Barrow Deeps and Onyxia's Lair opened (9 December) and the
# hotfixes up to 17 December: effects and durations checked against build 1.60.1.71542; the new
# sources come from Wowhead's Forever pages and guides (Icy Veins, Method, ConquestCapped).
# Stacking, as the guides and players report it: one elixir per stat (the highest counts) and
# only one elixir's crit, so the lists put elixirs that add to each other first.
# Later content (PATCH_F, ENCH_PATCH): Zul'Gurub, Ahn'Qiraj and Naxxramas are not announced for
# Forever. Their rows are Classic's items, which Forever's data still holds unchanged, with
# Classic's sources; Molten Core and Blackwing Lair add nothing a warrior packs that isn't out.
# The protection potions listed under a raid can be made today: their patch is the raid a warrior
# packs them for, not when they appear.
# A note or an effect is one line in a 244 px cell that does not wrap: keep it to 46 characters.
import csv,re
csv.field_size_limit(10**9)
names={d:{r['ID']:r['Display_lang'] for r in csv.DictReader(open(f'/tmp/{d}/ItemSparse.csv',encoding='utf-8'))} for d in ('wowf','wowera')}
F={
 "dps": [
  ("flask", [(274274,"+30 Stamina; +2% crit in the Hyjal raids"),(274275,"+30 Stamina; -2% dodged/parried, Hyjal raids"),(274273,"+30 Stamina; +2% hit in the Hyjal raids"),(274276,"+30 Stamina; +2% haste in the Hyjal raids"),(13510,"+1200 health, 2 hours")]),
  ("elixir", [(250351,"+25 Strength, +2% crit, 1 hour"),(9187,"+25 Agility, 1 hour"),(13452,"+25 Agility, 1 hour; +2% crit without Grizzly"),(12820,"+35 attack power, 30 min"),(246948,"+35 attack power; same buff as Winterfall"),(250350,"+18 Strength, +18 Agility, 1 hour"),(9206,"+25 Strength, 1 hour"),(8410,"+25 Strength, 1 hour"),(13453,"+18 Strength, +18 Stamina, 1 hour"),(8412,"+25 Agility, 1 hour")]),
  ("food", [(20452,"+20 Strength"),(250070,"+20 Strength"),(250071,"+20 Strength"),(13934,"+40 attack power"),(13928,"+1% crit"),(250069,"+20 Agility"),(250072,"+20 Agility"),(18045,"+15 Agility"),(13810,"+10 Strength, 10 min")]),
  ("weapon", [(18262,"+2% crit, 30 min"),(12404,"+8 damage, sharp weapons"),(12643,"+8 damage, blunt weapons"),(23122,"+100 attack power against undead")]),
  ("combat", [(13442,"Rage and +60 Strength for 20 sec"),(250943,"+80 attack power for 30 sec"),(250942,"+56 attack power for 30 sec"),(5634,"Immune to stuns and slows for 30 sec"),(20008,"Removes stuns and slows; immune 5 sec"),(3387,"Immune to physical attacks for 6 sec"),(13446,"Restores 1750 health"),(11951,"Restores 1000 health"),(13457,"Absorbs 2600 fire damage; for Onyxia"),(13458,"Absorbs 2600 nature damage; for Ahn'Qiraj"),(13456,"Absorbs 2600 frost damage; for Naxxramas"),(13459,"Absorbs 2600 shadow damage; for Naxxramas"),(10646,"600 fire damage around you"),(14530,"Heals 2504 over 8 sec")]),
  ("extra", [(10310,"+17 Strength, 30 min"),(10309,"+17 Agility, 30 min"),(252488,"Attack power, armor: chest, legs, hands, feet"),(6043,"On a two-handed weapon: faster attacks"),(18641,"400 fire damage in an area"),(15993,"400 fire damage and a 3 sec stun"),(8956,"50 fire damage around you every 3 sec")]),
 ],
 "tank": [
  ("flask", [(13510,"+1200 health, 2 hours"),(274273,"+30 Stamina; +2% hit in the Hyjal raids"),(274275,"+30 Stamina; -2% dodged/parried, Hyjal raids")]),
  ("elixir", [(20079,"+50 Stamina, 2 hours"),(250329,"+400 health, +500 armor, 1 hour"),(13453,"+18 Strength, +18 Stamina, 1 hour"),(250335,"+400 health, 1 hour"),(13445,"+450 armor, 1 hour"),(21151,"+15 Stamina, 15 min"),(18269,"+10 Stamina, 15 min"),(250334,"+200 health, 1 hour"),(9088,"Attackers may take a disease"),(20004,"20 health every 5 sec, 1 hour")]),
  ("food", [(21023,"+25 Stamina"),(250068,"+20 Stamina"),(20452,"+20 Strength"),(250070,"+20 Strength")]),
  ("weapon", [(18262,"+2% crit, 30 min"),(12404,"+8 damage, sharp weapons"),(12643,"+8 damage, blunt weapons")]),
  ("combat", [(13455,"+2000 armor for 2 min"),(3387,"Immune to physical attacks for 6 sec"),(13446,"Restores 1750 health"),(11951,"Restores 1000 health"),(13457,"Absorbs 2600 fire damage; for Onyxia"),(13458,"Absorbs 2600 nature damage; for Ahn'Qiraj"),(13456,"Absorbs 2600 frost damage; for Naxxramas"),(13459,"Absorbs 2600 shadow damage; for Naxxramas"),(5634,"Immune to stuns and slows for 30 sec"),(20008,"Removes stuns and slows; immune 5 sec"),(13442,"Rage and +60 Strength for 20 sec"),(14530,"Heals 2504 over 8 sec")]),
  ("extra", [(10305,"+240 armor, 30 min"),(10307,"+16 Stamina, 30 min"),(279258,"Defense, Stamina: chest, legs, hands, feet"),(15564,"Stamina, armor: chest, legs, hands, feet"),(12645,"On the shield: damage on every block"),(8956,"50 fire damage around you every 3 sec"),(15993,"400 fire damage and a 3 sec stun")]),
 ]}
E={
 "dps": [
  ("flask", [(13510,"+1200 health, 2 hours")]),
  ("elixir", [(13452,"+25 Agility, +2% crit, 1 hour"),(12451,"+30 Strength, 30 min"),(9206,"+25 Strength, 1 hour; not with Juju Power"),(12460,"+40 attack power, 10 min"),(12820,"+35 attack power, 20 min; not with Juju Might"),(8410,"+25 Strength, 1 hour; Blasted Lands"),(8412,"+25 Agility, 1 hour; Blasted Lands"),(9187,"+25 Agility, 1 hour; not with Mongoose")]),
  ("food", [(20452,"+20 Strength"),(13810,"+10 Strength, 10 min"),(13928,"+10 Agility"),(18045,"+12 Stamina and Spirit")]),
  ("weapon", [(18262,"+2% crit, 30 min"),(12404,"+8 damage, sharp weapons"),(12643,"+8 damage, blunt weapons"),(23122,"+100 attack power against undead")]),
  ("combat", [(13442,"45 to 75 rage and +60 Strength for 20 sec"),(5633,"30 to 60 rage"),(5634,"Immune to stuns and slows for 30 sec"),(3387,"Immune to physical attacks for 6 sec"),(13446,"Restores 1050 to 1750 health"),(11951,"Restores 700 to 900 health"),(10646,"450 to 750 fire damage around you"),(9030,"Removes one harmful effect every 5 sec"),(14530,"Heals 2000 over 8 sec")]),
  ("extra", [(10310,"+17 Strength, 30 min"),(10309,"+17 Agility, 30 min"),(12450,"+3% attack speed for 20 sec"),(6043,"On a two-handed weapon: +3% attack speed"),(18641,"340 to 460 fire damage in an area"),(15993,"300 to 500 fire damage and a 3 sec stun"),(8956,"Fire damage around you every 3 sec")]),
 ],
 "tank": [
  ("flask", [(13510,"+1200 health, 2 hours")]),
  ("elixir", [(20079,"+50 Stamina and Spirit, 2 hours"),(13445,"+450 armor, 1 hour"),(3825,"+120 health, 1 hour"),(21151,"+15 Stamina, 15 min"),(18269,"+10 Stamina, 15 min"),(9088,"Attackers may take a disease"),(20004,"20 health every 5 sec, 1 hour"),(13452,"+25 Agility, +2% crit, 1 hour")]),
  ("food", [(21023,"+25 Stamina"),(18045,"+12 Stamina and Spirit"),(20452,"+20 Strength")]),
  ("weapon", [(18262,"+2% crit, 30 min"),(12404,"+8 damage, sharp weapons"),(12643,"+8 damage, blunt weapons")]),
  ("combat", [(13455,"+2000 armor for 2 min"),(3387,"Immune to physical attacks for 6 sec"),(13446,"Restores 1050 to 1750 health"),(11951,"Restores 700 to 900 health"),(5634,"Immune to stuns and slows for 30 sec"),(13442,"45 to 75 rage and +60 Strength for 20 sec"),(9030,"Removes one harmful effect every 5 sec"),(14530,"Heals 2000 over 8 sec")]),
  ("extra", [(10305,"+240 armor, 30 min"),(10307,"+16 Stamina, 30 min"),(12645,"On the shield: 20 to 30 damage on every block"),(15564,"+40 armor on chest, legs, hands or feet"),(18251,"+3 Defense on chest, legs, hands or feet"),(8956,"Fire damage around you every 3 sec"),(15993,"300 to 500 fire damage and a 3 sec stun")]),
 ]}
ENCH={"wowera":{"dps":[20034,23799,20030,20025,20010,20013,25080,13890,20023,13882],
      "tank":[20034,23800,20026,20025,20011,25072,20020,13890,20015,25086,20017]},
 # Forever: its new enchants in; Gloves - Threat, Superior Agility and Cloak - Dodge out (no source in the game yet),
 # and so are Grand Crusader and 2H Grand Inquisitor (in the data, but nobody has reported a source)
 # Later content, hidden until it is chosen (ENCH_PATCH): the Ahn'Qiraj formulas, and on the shoulders
 # the Zandalar signet and Sapphiron's enchants, which are items (ENCH_ITEM) rather than enchanting.
 # Head and legs take the libram turn-ins (items too): in the game now, their materials as the guides
 # give them for Forever (WoW Handbook 17 Dec, ConquestCapped 2 Dec); Presence of Might waits for Zul'Gurub.
 "wowf":{"dps":[20034,1248668,23799,("item",18329),("item",11645),("item",23548),("item",20077),20025,20010,1248640,25080,20013,20023,1328948,1219587,25084,13882,1249019,1249059],
      "tank":[20034,1248760,23800,("item",19782),("item",11642),("item",18331),("item",11643),("item",23549),("item",20077),20026,20011,1248665,25072,1248640,20020,1328948,25086,20015,1219587,1219581,20017,1220623,1249060]}}
# Forever enchants: gear slot, short name (shown until the game has the spell's own) and effect.
# Effects are the enchantment's numbers from SpellItemEnchantment (build 1.60.1.71542).
SLOTS=["weapon","twohand","shield","headlegs","shoulder","chest","cloak","bracer","gloves","boots","necklace"]
ENCH_INFO={20034:("weapon","Crusader","Chance on hit: +100 Strength and a heal"),
 23799:("weapon","Strength","+15 Strength"),23800:("weapon","Agility","+15 Agility"),1248760:("weapon","Recovery","Parried or dodged: heals 5% health, 10 sec cd"),
 1248668:("twohand","Strength","+25 Strength"),20017:("shield","Greater Stamina","+9 Stamina"),
 1219581:("shield","Excellent Stamina","+12 Stamina"),1220623:("shield","Critical Strike","+1% crit"),
 20025:("chest","Greater Stats","+4 to all stats"),20026:("chest","Major Stamina","+10 Stamina"),
 25086:("cloak","Dodge","+1% dodge"),25084:("cloak","Subtlety","2% less threat"),1219587:("cloak","Agility","+5 Agility"),13882:("cloak","Lesser Agility","+3 Agility"),20015:("cloak","Superior Defense","+70 armor"),
 20010:("bracer","Superior Strength","+9 Strength"),20011:("bracer","Superior Stamina","+9 Stamina"),1248665:("bracer","Superior Deflection","+9 Defense"),
 25072:("gloves","Threat","+2% threat"),25080:("gloves","Superior Agility","+15 Agility"),1248640:("gloves","Superior Strength","+15 Strength"),20013:("gloves","Greater Strength","+10 Strength"),
 20023:("boots","Greater Agility","+7 Agility"),20020:("boots","Greater Stamina","+7 Stamina"),1328948:("boots","Speed","+8% run speed"),
 1249019:("necklace","Strength","+5 Strength"),1249059:("necklace","Agility","+5 Agility"),1249060:("necklace","Deflection","+5 Defense")}
ENCH_FROM={1248760:"favor45",1249019:"favor120F",1249059:"favor120F",1249060:"favor120F",1328948:"favor180H",1248665:"favor240H",
 1248640:"favor240H",1219587:"favor240H",1219581:"hyjal_e",1220623:"hyjal_e",
 25072:"aq",25080:"aq",25086:"aq",25084:"aq",20077:"zg_rep",23548:"naxx",23549:"naxx",
 18329:"lydros",18331:"lydros",11645:"mathredis",11642:"mathredis",11643:"mathredis",19782:"zg_idol"}
# enchants that are items used on the gear: slot and effect (the enchantment's own text in the data)
ENCH_ITEM={20077:("shoulder","+30 attack power"),23548:("shoulder","+26 attack power, +1% crit"),23549:("shoulder","+16 Stamina, +100 armor"),
 18329:("headlegs","+1% attack speed"),11645:("headlegs","+8 Strength"),11642:("headlegs","+150 health"),18331:("headlegs","+1% dodge"),
 11643:("headlegs","+125 armor"),19782:("headlegs","+10 Stamina, +7 Defense, +15 block value")}
# what a turn-in takes: the libram first, then the rest (Presence of Might: Classic's turn-in)
ENCH_MATS={18329:[(18332,1),(18335,1),(14344,2),(12938,2)],18331:[(18334,1),(18335,1),(14344,2),(12735,1)],
 11645:[(11737,1),(11754,1),(11951,4),(11563,4)],11642:[(11733,1),(11754,1),(8411,1),(11952,4)],11643:[(11734,1),(11754,1),(11753,1),(11564,4)],
 19782:[(22637,1),(19813,1)]}
# content an enchant waits for
ENCH_PATCH={25072:"aq",25080:"aq",25086:"aq",25084:"aq",20077:"zg",23548:"naxx",23549:"naxx",19782:"zg"}

PREF=["Alchemy","Cooking","Blacksmithing","Engineering","First Aid"]
# recipe skill where the data has no recipe item (taught by a trainer); standard Classic values,
# used for Forever only where its recipe is unchanged (same "turns yellow" level as Era)
KNOWN={9030:210,9187:240,14530:260,20452:285,12404:250,12643:250,10646:205,9206:245,13445:265}
EXTRA={13510:"CONS_X_lab"}
FROM_ERA={12450:"eko",18251:"mc_e",8410:"blasted",8412:"blasted",12451:"eko",12460:"eko",12820:"furbolg",13810:"argent",23122:"argent",18269:"diremaul",21151:"wreckage",20079:"zandalar",11951:"felwood"}
FROM_F={250351:"favor240H",250350:"favor180H",250329:"favor180H",250335:"favor120F",13510:"drakk",12820:"furbolg",13934:"vendor",
 274273:"hyjal",274274:"hyjal",274275:"hyjal",274276:"hyjal",250068:"unknown",250069:"unknown",250070:"unknown",250071:"unknown",250072:"unknown",
 18262:"steelbark",20079:"zg",8410:"blasted_u",8412:"blasted_u",18269:"diremaul_u",21151:"wreckage_u"}
# content a Forever row waits for (Consumables.PATCHES); remove an item when its patch is out
PATCH_F={20079:"zg",13458:"aq",13456:"naxx",13459:"naxx"}
FROM_TEXT={"mc_e":"Leatherworking pattern from Molten Core","favor45":"recipe: 45 Merchant's Favor","favor120F":"recipe: 120 Merchant's Favor (Friendly)","favor180H":"recipe: 180 Merchant's Favor (Honored)","favor240H":"recipe: 240 Merchant's Favor (Honored)",
 "drakk":"recipe from General Drakkisath","vendor":"vendor recipe","hyjal":"recipe: Guardians of Hyjal quest A Useful Concoction (Friendly); you pick one flask","hyjal_e":"formula: Guardians of Hyjal quest Dust to Dust (Friendly); you pick one formula","unknown":"recipe source not known yet",
 "steelbark":"plans drop from Steelbark Ancients in Hyjal Summit","zg":"from Zul'Gurub, which isn't in Forever yet","mathredis":"libram turn-in with 30 gold: Mathredis Firestar, Burning Steppes","lydros":"libram turn-in: Lorekeeper Lydros in the Dire Maul library","zg_idol":"Zandalar Tribe turn-in in Classic; Zul'Gurub isn't in Forever yet","zg_rep":"Zandalar Tribe at Exalted in Classic; Zul'Gurub isn't in Forever yet","aq":"formula drops in Ahn'Qiraj in Classic, which isn't in Forever yet","naxx":"drops from Sapphiron in Classic; Naxxramas isn't in Forever yet","blasted_u":"Blasted Lands quest turn-ins (unconfirmed on Forever)","diremaul_u":"Dire Maul North vendor (unconfirmed on Forever)","wreckage_u":"Fishing (unconfirmed on Forever)","blasted":"Blasted Lands quest turn-ins","eko":"Winterspring: E'ko turn-ins","furbolg":"Drops from Winterfall furbolgs","argent":"Argent Dawn quartermaster","diremaul":"Dire Maul North vendor, after a tribute run","wreckage":"Fishing: floating wreckage","zandalar":"Zandalar Tribe: Zandalar Honor Token","felwood":"Felwood: cleansed plants"}
T={}
def tables(d):
    if d in T: return T[d]
    def load(n): return list(csv.DictReader(open(f'/tmp/{d}/{n}.csv',encoding='utf-8')))
    sp=load('ItemSparse'); rec={}
    for r in sp:
        m=re.match(r'(Recipe|Plans|Formula|Schematic|Manual): (.+)',r['Display_lang'])
        if m: rec[re.sub(r'\s+',' ',m.group(2))]=int(r['RequiredSkillRank'])
    sl={r['ID']:r['DisplayName_lang'] for r in load('SkillLine')}
    sla={}
    for r in load('SkillLineAbility'): sla.setdefault(r['Spell'],r)
    made={}
    for r in load('SpellEffect'):
        if r['Effect']=='24' and r.get('EffectItemType','0')!='0': made.setdefault(r['EffectItemType'],[]).append(r['SpellID'])
    rg={}
    for r in load('SpellReagents'):
        rg[r['SpellID']]=[(int(r[f'Reagent_{k}']),int(r[f'ReagentCount_{k}'])) for k in range(8) if int(r[f'Reagent_{k}'])>0]
    sn={r['ID']:re.sub(r'\s+',' ',r['Name_lang']) for r in load('SpellName')}
    T[d]=dict(rec=rec,sl=sl,sla=sla,made=made,rg=rg,sn=sn); return T[d]
yellow={}
def craft(d,i):
    t=tables(d); best=None
    for s in t['made'].get(str(i),[]):
        a=t['sla'].get(s)
        if not a: continue
        prof=t['sl'].get(a['SkillLine'])
        if prof not in PREF: continue
        if best is None or PREF.index(prof)<PREF.index(best[0]): best=(prof,s,int(a['TrivialSkillLineRankLow']))
    if not best: return None
    prof,s,y=best; yellow[(d,i)]=y
    if d!='wowera' and i in KNOWN and ('wowera',i) not in yellow: craft('wowera',i)   # fills yellow: Era's list is no longer written
    skill=t['rec'].get(names[d][str(i)])
    if skill is None and i in KNOWN and (d=='wowera' or yellow.get(('wowera',i))==y): skill=KNOWN[i]
    return prof.lower().replace(' ',''),skill,t['rg'].get(s,[])
def mats(d,lst): return "{ "+", ".join('{ %d, %d, "%s" }'%(i,c,names[d].get(str(i),'?').replace('"','')) for i,c in lst)+" }"
notes={}
def block(data,tag,src):
    out=""
    for role in ("dps","tank"):
        out+=f"        {role} = {{\n"
        for sec,rows in data[role]:
            out+=f'            {{ "{sec}", {{\n'
            for i,note in rows:
                n=names[src].get(str(i)); assert n,(src,i)
                key=f"CONS_{tag}_{i}"; assert notes.get(key,note)==note,(key,note); notes[key]=note
                extra=""
                c=craft(src,i)
                if c:
                    extra+=f', prof = "{c[0]}"'+(f', skill = {c[1]}' if c[1] else '')
                    if c[2]: extra+=f', mats = {mats(src,c[2])}'
                    if i in EXTRA and src=='wowera': extra+=f', extra = L.{EXTRA[i]}'
                fr=(FROM_ERA if src=='wowera' else FROM_F).get(i)
                if fr: extra+=f', from = L.CONS_FROM_{fr}'
                if src=='wowf' and i in PATCH_F: extra+=f', patch = "{PATCH_F[i]}"'
                out+=f'                {{ {i}, "{n}", L.{key}{extra} }},\n'
            out+="            } },\n"
        out+="        },\n"
    return out
# The enchants, by slot and then best first: Consumables.ENCHANTS
def enchants(src):
    t=tables(src); out="local ENCHANTS = {\n"
    for role in ("dps","tank"):
        rows=[]
        for n,s in enumerate(ENCH[src][role]):
            if isinstance(s,tuple):      # an item: shown like a consumable row, with its slot
                i=s[1]; slot,effect=ENCH_ITEM[i]; nm=names[src].get(str(i)); assert nm,(src,i)
                key=f"ENCH_I_{i}"; assert notes.get(key,effect)==effect,(key,effect); notes[key]=effect
                extra=(f', mats = {mats(src,ENCH_MATS[i])}' if i in ENCH_MATS else '')+f', from = L.CONS_FROM_{ENCH_FROM[i]}'+(f', patch = "{ENCH_PATCH[i]}"' if i in ENCH_PATCH else '')
                assert '"?"' not in extra,(i,extra)
                rows.append((SLOTS.index(slot),n,f'        {{ {i}, "{nm}", L.{key}, slot = "{slot}"{extra} }},\n'))
                continue
            slot,short,effect=ENCH_INFO[s]
            nm=t['sn'][str(s)].replace('Formula: ','')
            skill=t['rec'].get(nm) or (int(t['sla'][str(s)]['TrivialSkillLineRankLow'])-20)
            fr=f', from = L.CONS_FROM_{ENCH_FROM[s]}' if s in ENCH_FROM else ''
            if s in ENCH_PATCH: fr+=f', patch = "{ENCH_PATCH[s]}"'
            key=f"ENCH_E_{s}"; assert notes.get(key,effect)==effect,(key,effect); notes[key]=effect
            rows.append((SLOTS.index(slot),n,f'        {{ spell = {s}, slot = "{slot}", name = "{short}", effect = L.{key}, prof = "enchanting", skill = {skill}, mats = {mats(src,t["rg"].get(str(s),[]))}{fr} }},\n'))
        out+=f"    {role} = {{\n"+''.join(r[2] for r in sorted(rows))+"    },\n"
    return out+"}\n\n"
# Only Forever's list is written. The Era tables are still read: Forever borrows the skill
# levels of the trainer recipes it left unchanged.
lua=open('tools/consumables/head.lua').read().replace('@FOREVER@',block(F,"F","wowf")).replace('@ENCHANTS@',enchants("wowf"))
open('Rageborn/Consumables.lua','w').write(lua)
used=set(FROM_F.values())|set(ENCH_FROM.values())      # Era's sources are no longer written
loc=open('tools/consumables/loc.txt').read()+''.join('L.CONS_FROM_%s = "%s"\n'%kv for kv in FROM_TEXT.items() if kv[0] in used)+''.join('L.%s = "%s"\n'%kv for kv in sorted(notes.items()))
# only the block between the two marks is replaced; the strings after it stay
p='Rageborn/Locale.lua'; s=open(p).read(); mark,end='\n-- Consumables page\n','-- End of the consumables page\n'
head,tail=(s[:s.index(mark)],s[s.index(end):]) if mark in s and end in s else (s,end)
open(p,'w').write(head+loc+tail)
for t in ('Rageborn.toc',):
    s=open('Rageborn/'+t).read()
    if 'Consumables.lua' not in s: open('Rageborn/'+t,'w').write(s.replace('Macros.lua\n','Macros.lua\nConsumables.lua\n'))
print(len(notes))

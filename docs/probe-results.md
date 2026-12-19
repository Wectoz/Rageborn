# Probe results

The probe (`RagebornProbe`) tells us what the game lets an addon read during a fight.

## How to run it (about 5 minutes)

1. Log in on the warrior with the addon "Rageborn Probe (throwaway)" enabled.
2. Type `/rbprobe` while standing still, out of combat, with nothing targeted.
3. Target a mob your level and fight it. Stay in Battle Stance until it dodges once
   (Overpower lights up), then Defensive Stance with a shield until you block once.
4. Cast Battle Shout during the fight. Use Heroic Strike once.
5. Kill the mob.
6. Fight one mob that casts a spell, if one is nearby.
7. Type `/reload`. That writes the log to disk. Then tell Claude it is done.

The log is read from `WTF/Account/<account>/SavedVariables/RagebornProbe.lua`.

## Results

Filled in from the log of 2026-12-08 (two fights in Defensive Stance, a block, a dodge, a parry,
two Revenge casts, two kills). "plain" = readable, "secret" = hidden, "nil" = nothing returned.

| Check | Out of combat | In combat | Decision |
|---|---|---|---|
| UnitHealth player / target | | secret | |
| UnitHealthMax player / target | | plain / secret | |
| UnitHealthPercent player (ScaleTo100) | | **secret** | the low-health alert is veiled and the client sets its opacity (see below) |
| UnitHealthPercent target (ScaleTo100) | | secret | Execute shows when the game calls it usable; the "not enough rage" hint under 20 % is gone |
| IsSpellUsable | | plain (both answers) | the proc alerts stand on this |
| GetSpellCooldown startTime / duration | | secret | cooldowns are reckoned from the cast; casts are saved across `/reload` |
| IsCurrentSpell (Heroic Strike queued) | | plain | "queued" and rage dump stay |
| Player aura Battle Shout expirationTime | | not answered: the shout wasn't up, and the probe asked for rank 1 only | timers read the buff when they can and estimate when they can't |
| Target debuff spellId / applications / expirationTime | | error: "Auras cannot be accessed when secret" | Sunder is counted from your casts; "missing" reminders can't work in a fight |
| UnitCastingInfo target | | not answered: no caster was fought | interrupt alert unconfirmed |
| UNIT_SPELLCAST_SUCCEEDED spell ID | plain | plain | cast tracking stays. Charge arrives as 1240289; its own ID is in the cast GUID |
| UNIT_COMBAT miss kind (player / target) | | plain (MISS, DODGE, PARRY, BLOCK; CRITICAL as the third value) | Overpower and Revenge windows, crit sound |
| PARTY_KILL | | plain | Victory Rush window |
| SPELL_ACTIVATION_OVERLAY_GLOW_SHOW | | never fired, though Revenge lit up twice | not used |
| Glow atlases present | both (proc loop, ants) | — | procLoop and ants glows stay |
| Overlay art files that load | 82 of 82 | — | whole game-art list stays |

### Still open

- **The reads added to the probe on 2026-12-18** (after the code review): rage (`UnitPower`),
  loss of control, `targettarget`, the target's GUID, the nameplates' units, a channelled cast,
  the cooldown flags `isActive` / `isEnabled` / `isOnGCD` (declared never hidden) with
  `GetSpellBaseCooldown`, and whether a hidden value may be compared with `nil`. Rage dump, the
  fear and racial breaks, Taunt on a lost target and the pull reminders stand on these and have
  never been seen working in a fight. `/rb status` in the addon itself shows the same at a
  glance. Until the flags are probed the addon only believes `isActive == false` ("ready").

- **Low health in a fight.** The player's health is hidden both as a number and as a percent, so
  the alert is drawn veiled and the client sets its opacity from a curve (`Detect.HealthAlpha`,
  the way BetterBlizzPlates shows its execute range). Unseen in the client so far. No sound and
  no button glow in a fight: those would need the answer in Lua.
- **Your own buffs in a fight.** `/rbprobe` now asks for every Battle Shout rank and the first
  buff by index; run one fight with the shout up.
- **A casting target.** Fight one caster so `UnitCastingInfo target` gets an answer.
- **Retail's six newer overlay pieces** (added to the art list and to the probe after the run
  above). Forever's files (build 1.60.1.71542) hold Essence Burst 4699056, Lifespark 4699057,
  Overpowered Missiles 6160020 and Hyperthermia 6160021, but not Voidfall 7549744 or Moment of
  Craving 7549806. The probe's "load" count cannot tell: in 0.5.0 the owner saw some Game art
  drawn as plain blocks of colour ("like a yellow square"), and these two are the only listed
  files the build lacks (the other 86 were downloaded from it and are real art), so `SetTexture`
  must answer yes to a file ID the client lacks. Not yet confirmed in game that the blocks
  were these two. The addon now takes the answer from the build's file list (`ART_ABSENT` in
  ArtList.lua, kept true by `tools/check_art.py`). The probe logs what `SetTexture`,
  `GetTexture`, `GetTextureFileID` and `GetSize` say for a file the client has, one it lacks
  and one no game has ("art file ..." lines): if one of them differs, the addon can ask the
  client again.

## Spell ID and duration corrections

Checked on 2026-11-25 against the Forever client's own data tables (product `wowf`, build
1.60.1.71091, from wago.tools): spell names, stance requirements, durations, cooldowns, the
warrior talent tree and the sound kits. Every spell and sound the addon uses exists there,
except as corrected below.

| What | Was (Classic) | Forever |
|---|---|---|
| Human racial | 59752 (not in the client) | Will to Survive 1259718: removes stuns, 3 min |
| Orc racial (new) | none | Shatter Curse 1299026: removes curses |
| Bloodthrill buff | 1289682 (that is the talent) | buff 1289681 / 1282733, 5 s |
| Gore Drinker buff | 1323967 (the talent) | buff 1323969, 8 s: next melee attacks restore health |
| Enrage | five talent ranks, five buffs | one talent 12317, buff 12880, 12 s |
| Battle Shout | 120 s | 180 s |
| Shield Wall | 10 s | 12 s |
| Shield Block | 5 s | 7 s |
| Demoralizing Shout | hidden 30 s after a cast | 45 s (its duration) |
| Charge | Battle Stance only | also Defensive Stance with the talent Vanguard 1310317 |
| Reckless Swings (new) | none | talent 1329555, 8 s, 15 s cooldown |

Stances confirmed as the addon has them: Overpower Battle; Revenge, Taunt, Disarm, Shield
Block, Shield Wall Defensive; Pummel, Intercept, Whirlwind, Recklessness, Berserker Rage
Berserker; Execute and Hamstring Battle or Berserker; Rend, Thunder Clap, Shield Bash Battle or
Defensive; Mocking Blow, Retaliation, Sweeping Strikes Battle. Forever has one warrior talent
tree of 53 talents, not three tabs.

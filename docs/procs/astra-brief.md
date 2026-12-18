# Design brief for ASTRA 6.3: one consistent look for every Rageborn proc

You are the art director for Rageborn, a warrior addon for WoW Forever (a modern client running
Classic-era content). You decide the look; Claude then builds exactly what you specify.

## What the owner said (his words)

> I wouldn't mind a full overhaul of all the procs, keeping those who look good, improving those
> who look a little less good. I kind of felt like there is a lack of consistency in the designs
> of the procs. Some fits really well, some looks a little off, some are too bright, some are too
> dark. There needs to be some very clear consistency with the procs. They should feel seamless
> in the UI. But still be customizable as we have them already. It shouldn't be intrusive at all.

He likes the Gore Drinker look (Tooth and Claw with three dark red stack gems under the
character). Sunder Armor must stay plain (one big number).

## How procs are drawn

The default proc art is the game's own spell-activation-overlay pieces (`Rageborn/ArtList.lua`),
drawn around the character: a side piece (128 x 256) at the left, mirrored at the right, or a top
piece (256 x 128) above the head. Each alert has a piece, a tint, an optional greying before the
tint, a size, a side (left, right or both) and an opacity. Pieces are drawn solid (alpha blend),
not as light. All of it fades in over 0.2 s, the art pulses 100 to 108 % once a second, and it
fades out over 0.1 s (Blizzard's own overlay timings). Blizzard draws its own overlays at 65 %
opacity by default.

Today's defaults are in `docs/procs/audit/current.json`. Measured (`tools/proc_audit.py table`):

| alert | piece | greyed | size | side | brightness (lum) | bright end (p95) |
|---|---|---|---|---|---|---|
| overpower | White Tiger | yes | 1.00 | left | 0.31 | 0.65 |
| revenge | Bandits Guile | yes | 1.00 | right | 0.35 | 0.38 |
| execute | Raging Blow | yes | 1.30 | both | 0.17 | 0.28 |
| victoryRush | Fury of Stormrage | yes | 1.00 | both | 0.33 | 0.38 |
| interrupt | Serendipity | yes | 0.75 | both | 0.37 | 0.52 |
| goreDrinker | Tooth and Claw | no | 0.75 | left | 0.05 | 0.13 |
| enrage | Raging Blow | no | 0.75 | right | 0.33 | 0.64 |
| battleShout | GenericTop 01 | no | 1.25 | both | 0.55 | 0.27 |
| lowHealth | GenericArc 05 | no | 1.00 | both | 0.28 | 0.15 |
| shieldWall | Sword and Board | yes | 1.15 | both | 0.35 | 0.48 |

So the owner is right by the numbers: brightness runs from 0.05 to 0.55, the palette has ten
unrelated hues (Battle Shout is purple), and sizes run from 0.75 to 1.3.

What each alert means: **overpower** the enemy dodged, strike back (Battle Stance); **revenge**
you blocked, dodged or parried, strike back (Defensive Stance); **execute** the enemy is under
20 % health; **victoryRush** you just killed something, a free heal-strike; **interrupt** the
target is casting, Pummel or Shield Bash now; **goreDrinker** a Fury buff with three charges,
each attack uses one; **enrage** a buff, you hit harder for 12 s; **battleShout** a reminder that
the shout is missing; **lowHealth** you are about to die, press a defensive; **shieldWall** the
cooldown is running (12 s). Procs that are often up together are the `groups` in the spec; they
must be told apart at a glance without covering each other.

## Your tools

`/tmp/rb-art` already holds the pieces (52 of the 82 in ArtList.lua; only those can be previewed,
so choose from those). From the repository root:

```
python3 -I tools/proc_audit.py catalogue /tmp/rb-art /tmp/rb-out/catalogue.png      every piece, as drawn and greyed
python3 -I tools/proc_audit.py table /tmp/rb-art docs/procs/audit/proposed.json     the numbers
python3 -I tools/proc_audit.py sheet /tmp/rb-art docs/procs/audit/proposed.json /tmp/rb-out/proposed.png
```

The sheet draws every alert alone and the groups together, on a dark and on a bright backdrop.
**Look at the images you render** (`/tmp/rb-out/current.png` is today's look), change the spec,
render again, and repeat until it is right. Judge with your eyes first and the numbers second.

Spec fields per alert: `art` (a name from the catalogue), `tint` [r, g, b] 0..1 (multiplies, so
it can only darken), `grey` (desaturate before the tint), `size`, `side` ("left", "right",
"both"; ignored for top pieces), `opacity`, and `boost` (0..1: lifts a dark piece by drawing it a
second time as light). The top-level `opacity` applies to every piece.

## What to deliver

1. `docs/procs/audit/proposed.json`: the full spec for all ten alerts and the groups.
2. `docs/procs/design.md`, short and concrete:
   - **The rules**: the palette (a small set of named colours and what each means), the target
     brightness range, the global opacity, the size tiers and what each tier is for, the rule for
     sides (who goes left, right, both, above) and how concurrent procs stay apart.
   - **Per alert**: keep, retint, swap the piece or "needs new art", with one line of why.
     Keep what already looks good; the owner said so.
   - **Outside the art** (read `Rageborn/Styles.lua`, `Rageborn/Alerts.lua`,
     `Rageborn/Database.lua`): what to change so the rest matches, with exact numbers: the row
     icons for reminders and cooldowns (design "square": a 56 px icon, a thin border, a glow), the
     other shape designs (ring, arcs, frame, bar), the low-health screen-edge glow ("vignette"),
     the button glow colours (`GLOW_COLOR`), and anything that is intrusive.
   - **Risks**: what you could not judge from the sheet and should be checked in game.

Constraints: these are defaults only, every setting stays customisable per alert; nothing may
cover the character; it must read on dark and bright scenes; it should feel like part of the
game's own UI, calm until it matters. Do not edit any file other than the two above.

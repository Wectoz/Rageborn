# Brief for ASTRA 6.3: cyber sigilism procs, draft 2

You drew draft 1 of this set (`sigil_astra.py` and `NOTES.md` next to this file). The owner has
seen it. Keep the script's name and interface, start from it, and redraw.

## What the owner said about draft 1

His words, shortened: "They do actually look pretty cool and good overall. The cyber sigilism
theme went pretty well." The designs "look unique and cool". Keep that.

Liked most, keep the idea:

- **Gore Drinker**: three claw cuts for its three charges. His favourite.
- **Victory Rush**, **Interrupt**, **Enrage**: good designs.
- **Shield Wall**: "cool", and the only piece where you can tell the spell at a glance.
- **Overpower**, **Revenge**: "cool too".

What he wants changed, in his order of emphasis:

1. **Everything must curve around the character, like every other proc in the addon.** "They
   should kind of curve, like curve around the character, like all the other procs we have."
   He named Shield Wall, Enrage, Overpower and Revenge, and it applies to every piece. Draft 1's
   pieces are upright objects standing beside the character. That is the main fault.
2. **You must be able to tell which spell a piece is for.** "Even though they look very cool,
   it's hard to tell what spell they're for, apart from the shields." Battle Shout "doesn't
   really scream Battle Shout".
3. **Low health is "way too much".** "Low health should be kind of in the background. You can
   see that you're on low health, but not too much."
4. **Interrupt** "can be a little bit smaller and less intrusive".
5. **More minimal, across the set.** Added after he looked again: Interrupt and Victory Rush
   are "still a bit too much. They're big and flashy, although they look cool. A bit more
   minimalistic. That should go for most of the designs."

## What "curve around the character" means here

Look at the reference sheet of the addon's current procs that comes with this brief. Every side
piece is a crescent that wraps the character like a bracket: `(` on the left, `)` on the right.
Its belly is the part furthest from the character and its two tips bend in towards them. Every
top piece is an arch over the head: highest in the middle, ends drooping.

In numbers, for your masters:

- **Side master, 256 x 512, drawn for the left; the character is off the right edge.** The
  piece's spine follows an arc of a circle centred on the character. The belly sits near
  mid-height at about x = 70 to 100. The top and bottom tips end 70 to 100 px further right
  than the belly. The whole silhouette, not only one inner line, must read as that crescent
  when blurred. Nothing may be a straight vertical object. The concave side, facing the
  character, stays open and clean; thorns, barbs and ornament grow mostly from the convex,
  outer side and along the spine.
- **Top master, 512 x 256.** The spine follows an arc that is highest at x = 256 and 50 to 80 px
  lower at both ends, mirror-symmetrical. Ornament grows upward and outward; the underside,
  facing the head, stays open.

The motif has to be built into the crescent, not placed next to a crescent. A shield bends into
a curved ward. A blade is drawn as a curved sabre or a sweeping slash. A flame leans and licks
along the arc. Three claws rake along the arc.

## What "tell which spell it is" means here

Each piece has to pass this test: shown in plain white, with no label and no colour, a warrior
player names the spell. So each needs one large, plain motif that is the spell, with the
sigil linework as its texture, not a pattern with a small symbol hidden in it. What each
ability is:

| Proc | What it is in the game | Where | Colour | Size |
|---|---|---|---|---|
| overpower | A strike the enemy cannot dodge, lit up right after they dodge you | left | amber 1/0.66/0.28 | 0.90 |
| revenge | A counterattack, lit up after you block, dodge or parry | right | amber | 0.90 |
| execute | The finishing blow on an enemy below a fifth of their health | both sides | amber | 1.25 |
| victory_rush | A free strike that heals you, lit up after a kill | top | amber | 0.90 |
| interrupt | The enemy is casting; hit Pummel (a punch) to stop the cast | top | scarlet 1/0.20/0.14 | 0.65 |
| gore_drinker | A Fury buff with three charges | left | blood 0.68/0.04/0.06 | 0.65 |
| enrage | You are enraged and hit harder | right | blood | 0.65 |
| battle_shout | Your Battle Shout buff is missing: a war cry that strengthens the party | top | steel 0.78/0.84/0.95 | 0.65 |
| shield_wall | A defensive cooldown is running on you | both sides | steel | 0.65 |
| low_health | Your own health is low | both sides | scarlet | 0.90 |

Choose the motifs yourself. Think about what a player already associates with each: the
spell's name, what its icon shows, what the move looks like. Battle Shout has to say "shout":
sound, a roar, a horn. Execute and Overpower are both blades, so they need different shapes of
blade and different gestures. Overpower and Revenge are mirror twins in placement, so one must
attack and the other must answer.

## Minimal

Draft 1 was ornate: many strokes, lace, chains, gems and a wide glow on every piece. Draft 2 is
the same language with far less of it. For each piece: one motif, one spine, and only the few
secondary lines the motif needs. As a guide, aim for roughly a third to a half of draft 1's
stroke count and lit area, a tighter and fainter glow, and plenty of empty space inside the
silhouette. If a line can be removed and the spell is still recognisable, remove it. Cool
because it is sharp and exact, not because it is big or busy. The top pieces (Victory Rush,
Interrupt, Battle Shout) sit right over the character's head and in the middle of the fight, so
they should be the narrowest and lightest of all: no wider than about 300 px of the 512 px
master.

## Quieter pieces

- **Low health** is now the quietest piece of the set, not the loudest. A thin, sparse crescent
  of a few inward thorns at each side, nothing caged or filled, drawn to work at about half the
  opacity of the others. Size 0.90 instead of 1.25. It may be up for a long time, so it must be
  possible to ignore.
- **Interrupt** drops to size 0.65 and loses mass: fewer and finer strokes, still sharp.

## The sheet

Draw `sheet.png` the way the addon will show the pieces, so the owner judges the real thing:

- At size 1 a side piece is half your master (128 x 256 on screen) and the character is about
  124 px tall, so scale your warrior to match.
- A side piece's centre sits 150 px x size from the character's centre line, level with the
  middle of the body. A top piece's centre sits 130 px x size above the middle of the body.
- Draw every piece at 75 % opacity in its colour (low health at about 40 %).
- Rows: the ten single procs, then these combinations as they happen in play: overpower +
  execute; execute + enrage + gore_drinker; revenge + shield_wall + battle_shout;
  victory_rush + overpower; interrupt + revenge + low_health. When execute is up, low_health
  moves out to 1.4 times its distance.
- Also write `sheet_blind.png`: the ten single procs in plain white, no labels, in a shuffled
  order. Use it to run the recognition test on yourself in each review, and say honestly which
  ones you would not have named.

## Rules that stay

One file, `sigil_astra.py`, Python 3 with Pillow and NumPy only, no network, deterministic,
under 520 lines. `python sigil_astra.py OUTDIR` writes the ten white RGBA masters with the glow
in the alpha (side 256 x 512 for the left, top 512 x 256), `sheet.png` and `sheet_blind.png`.
Cyber sigilism as before: fine, sharp, tapered lines, s-curves, vein-like branching, needle tips,
one clear spine, mirror symmetry where the piece is symmetrical. The set must look like one
family. Update `NOTES.md`: for each proc, the motif, why a player will recognise it, and how it
curves.

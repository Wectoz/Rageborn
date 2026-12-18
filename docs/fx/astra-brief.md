# Design brief for ASTRA 6.3: animated effects on the action button

You are the effects artist for Rageborn, a warrior addon for WoW Forever (a modern client running
Classic-era content). You design and draw the effects; Claude builds them into the addon exactly
as you deliver them.

## What the owner asked for (his words)

> I installed the addon "spell-rise". I think a similar feature but a bit different would be
> cool. Like different effects for the procs, maybe when in execute range the Execute button is
> on fire and so on. Would be really cool.

> Use Astra 6.3 for the effects combined with Fable, add a few variants.

So: when a proc is up, the action button of the spell to press comes alive with an effect that
fits that spell. Execute on fire is his own example and must be in the set. Rageborn already
lights the button with a plain glow (four styles: the game's proc loop, marching ants, a pulsing
border, rotating corners). Your effects join that list as new styles the player picks per alert.

## What you deliver

Six effects, as one Python module `docs/fx/fx_astra.py` in the form `docs/fx/fx_example.py`
shows (read it and the header of `tools/fx_sheet.py` first), plus `docs/fx/NOTES.md`.

1. **flames**: the button is on fire. For Execute (the enemy is under 20 % health: kill it now).
2. Four more, each for one kind of warrior moment. These are the moments; the motif is yours:
   - **Overpower**: the enemy dodged, strike back at once (Battle Stance). Fast, sharp.
   - **Revenge / Shield Block**: you blocked, dodged or parried, strike back (Defensive Stance). Steel.
   - **Victory Rush / Bloodthirst**: you just killed something; a strike that heals you. Blood.
   - **Shouts and Thunder Clap** (Battle Shout missing, Demoralizing Shout, Thunder Clap, also
     the interrupt Pummel): a war cry or a shock going out from the button.
3. One more of your own choice that the set still lacks (a calmer one that suits any spell is
   welcome: several alerts have no theme of their own).

Keys are short camelCase words (`flames`, ...), labels are what the settings show ("Flames").

## The owner's taste (learned the hard way on the proc art; apply all of it)

- He wants art that is rich and unmistakable, and he dislikes art that is in the way. When he
  said "more minimalistic" about your sigil set he meant **smaller and less flashy, not plainer**:
  the draft that simplified the drawings lost "almost everything that made it cool". So: full
  craft and detail in the effect, modest reach and brightness.
- "It shouldn't be intrusive at all." An effect lives on its own button. The spell's icon must
  stay readable through it, and the buttons beside it must stay readable too.
- Each one must be **recognisable as what it is** at a glance, in the corner of the eye, at game
  size: fire reads as fire, blood as blood. If two of your effects could be mixed up at game
  size, one of them is wrong. Different silhouette, different motion, different colour.
- One family: the same level of detail, the same weight and reach, the same idea of how an
  effect sits on a button. He noticed at once when the proc art was not consistent.
- WoW-themed and warrior: steel, blood, fire, rage, thunder. No sci-fi, no arcane sparkle.

## What the game can draw (the limits are hard)

- One effect is **one flipbook texture**: 32 frames, each a 128 x 128 cell, played in a loop
  over the button, drawn **above** the icon. Nothing is drawn behind the button.
- You choose per effect where the button sits in the cell (`button` = its side in cell pixels,
  `centre`), so flames can rise above it or blood can run below it. The cell is all the room
  there is. In game the button is about 45 to 70 screen pixels, so a `button` of 64 to 80 is
  near one cell pixel per screen pixel; anything thinner than about 1.5 cell pixels is lost.
- You choose the loop's length (`seconds`, 0.5 to 4; 32 frames in 1.6 s is 20 pictures a
  second) and the blend: `ADD` draws the frame as light (it can only brighten: no dark smoke,
  no dark blood, and it washes out over snow), `BLEND` draws it solid (dark and bright both
  work; this is what blood and steel need).
- The loop must be seamless: frame 32 would be frame 0 again. Build every motion from things
  that are periodic over the loop (noise that wraps in time, particles whose life is a whole
  fraction of the loop, phases that advance by whole turns).
- The cell's outer 2 pixels must stay empty in every frame, or the cell shows as a cut square.
- The player sets the opacity (the default is 65 %, 85 % on urgent alerts) and may tick
  **Tint**: the frames are then greyed and multiplied by one colour of his own. Design in the
  effect's own colours; make sure it still reads at 65 % and that the greyed version keeps its
  shape (so do not carry the drawing by hue alone).
- Draw everything in code: numpy and Pillow only, seeded so every run gives the same frames,
  no files read, nothing copied from another addon or the game. All six must render in under
  three minutes together. Supersample and scale down where it helps.

## Your tools (from the repository root)

```
.venv/bin/python -I tools/fx_sheet.py check docs/fx/fx_astra.py
.venv/bin/python -I tools/fx_sheet.py sheet docs/fx/fx_astra.py /tmp/rb-icons /tmp/rb-fx/sheet.png
.venv/bin/python -I tools/fx_sheet.py sheet docs/fx/fx_astra.py /tmp/rb-icons /tmp/rb-fx/one.png flames
```

`check` prints the numbers and fails an effect that breaks a limit:

| number | limit | meaning |
|---|---|---|
| edge | <= 0.02 | most alpha on the cell's outer 2 pixels |
| seam | <= 1.6 | the step from the last frame to the first, against the usual step |
| icon | <= 0.30 | how much of the icon's middle (inner 70 %) the effect covers, mean over the loop |
| spill | <= 0.25 | share of the effect that lands on the two neighbouring buttons |
| weight | >= 0.04 | mean alpha over the cell: fainter is not seen at game size |

The limits are the outer fence, not the target: an `icon` near 0.10 is where a good effect
sits. `sheet` draws each effect on its spell's icon in a row of three buttons: eight frames
close up, then at game size as designed, half a loop on, at 65 %, over snow, and tinted cold
blue. Icons you may name in `icon`: execute, overpower, revenge, victoryRush, interrupt,
battleShout, thunderClap, shieldBlock, heroicStrike, bloodthirst, mortalStrike, shieldWall,
lastStand, berserkerRage, whirlwind, demoShout, sunder, rend, taunt, cleave.

## How to work

1. Decide the six and write down, per effect, what it must read as at game size in three
   words. Then draw them.
2. Run `check` until all six pass, then render the sheet and **look at it**. Judge the game-size
   row first: that is what the player sees. For each effect ask: would a stranger name it
   right? Is the icon still readable? Could it be mixed up with another of the six?
3. Fix what fails and render again. Stop when the sheet holds up, not when the numbers pass.

## NOTES.md

Per effect: the three words, the motif and how the motion is built, which alerts it should be
the default for (keys: overpower, revenge, execute, victoryRush, interrupt, shieldBlock,
battleShout, demoPull, clapPull, fearBreak, taunt, rageDump, racial, lowHealth, sunder, rend,
demoShout, thunderClap), and what you are least sure of. End with your honest ranking of the
six, best to weakest.

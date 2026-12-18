# Brief for ASTRA 6.3: cyber sigilism procs, draft 3

Next to this file: `sigil_draft1.py` (your draft 1), `sigil_astra.py` (your draft 2) and
`NOTES.md`. The attached pictures are, in order: the sheet of draft 1, the sheet of draft 2, and
a few reference pictures of real cyber sigilism from the owner's own board.

## The owner's verdict on draft 2

His words: "Somehow we lost maybe almost everything that made it cool, made it look like cyber
sigilism. Now the curving is much better, but at what cost? It doesn't look like cool cyber
sigilism anymore. You really need to use the old designs, really go hard on the cyber sigilism
part and add the curves. This is not it."

So: **draft 2 got the curve right and the art wrong. Draft 1 got the art right and the curve
wrong. Draft 3 is draft 1's art on draft 2's curve.** The brief for draft 2 asked you to strip
lines out; that instruction was a mistake and is withdrawn.

## What to do

1. **Start from `sigil_draft1.py`.** Keep its Pen with everything that made the linework rich:
   pressure strokes with grooves, forked thorns, `lace`, `thread` with its beads, `gem`, the
   slotted `blade`. Keep draft 1's designs as the base for every piece: the same motifs, the
   same density, the same layered primary, secondary and hairline strokes.
2. **Take only the bend from draft 2.** In draft 2, `Pen.fill` bends every point of a side piece
   around a circle centred on the character (radius 340, spine through x = 88 at mid-height),
   so strokes, cutouts and thorns all follow the curve. Put that into draft 1's Pen. Then refit
   each draft 1 side piece into the unrolled strip so that, once bent, it stays inside the
   256 x 512 master with a few pixels to spare. A piece that was a wide upright object (Execute,
   Shield Wall, Low health, Enrage) has to be re-posed as a tall, narrow one that lives along
   the spine: stretch it along the arc, narrow it across, and let its ornament trail towards
   both tips. Do not just shear the old drawing; redraw it so it looks designed for the curve.
3. **Go harder on the cyber sigilism, not softer.** Compare your sheet with the reference
   pictures and close the gap you named yourself after draft 1: curves that are too regular,
   chains without varied weight. More of what those references have: long whip-like s-curves
   that cross and interlock, vein-like branching that thins to hairlines, barbs of irregular
   size and spacing, needle tips that overshoot, small diamonds and stars at the joints,
   negative-space windows inside the thicker blades, a chrome-like bright core with a thin
   halo. Mirror symmetry about the piece's own spine where the motif is symmetrical.
4. **Top pieces** keep draft 1's designs too (the winged crown for Victory Rush, the burst of
   crossed blades for Interrupt, the crescent with chimes for Battle Shout), arched as in
   draft 2.

## What still stands from his earlier notes

- **Favourites to protect:** Gore Drinker's three claws for three charges, Victory Rush, the
  shields, Interrupt, Enrage. Overpower and Revenge were "cool too".
- **Tell the spells apart.** Only the shields were obvious in draft 1. Where a draft 2 idea
  made the spell clearer, you may work it into the draft 1 design as part of the sigil, drawn
  in the same rich linework, never as a plain icon: for example a skull worked into Execute's
  mask, a healing cross at the heart of Victory Rush's crown. Battle Shout "doesn't really
  scream Battle Shout" in either draft and still needs an answer in sigil style.
- **Less big and flashy, not less detailed.** He found Interrupt and Victory Rush "a bit too
  much, big and flashy". Solve that with size and light, not by deleting linework: keep the
  detail, draw them smaller on screen (Interrupt 0.65, Victory Rush 0.75), keep the glow tight.
- **Low health** was "way too much" in draft 1 and must stay in the background: a sparse,
  thin sigil crescent with a few inward thorns, at 0.90 and 40 % opacity. It is the one piece
  that should be simple.

## Sizes, sheet and rules

Sizes: overpower 0.90 left, revenge 0.90 right, execute 1.25 both sides, victory_rush 0.75 top,
interrupt 0.65 top, gore_drinker 0.65 left, enrage 0.65 right, battle_shout 0.65 top,
shield_wall 0.65 both sides, low_health 0.90 both sides. Colours as before.

Keep draft 2's `sheet.png` and `sheet_blind.png` exactly as they are built now (real placement,
75 % opacity, low health 40 %, the five combinations). Fine lines have to survive at those
sizes: check the sheet, and where hairlines vanish at 0.65, thicken them slightly rather than
remove them.

One file, `sigil_astra.py`, Python 3 with Pillow and NumPy only, no network, deterministic,
under 560 lines. `python sigil_astra.py OUTDIR` writes the ten white RGBA masters with the glow
in the alpha, `sheet.png` and `sheet_blind.png`. Update `NOTES.md` briefly: per proc, what you
kept from draft 1 and how it now wraps.

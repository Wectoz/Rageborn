# Proc and stack visuals: redesign brief (2026-12-18)

Wec's ask: the proc art is where the addon can improve most. Stacks must be far easier to read
(Gore Drinker's three charges, Sunder Armor's stacks on the enemy, and so on). Procs should look
cleaner, still fit the World of Warcraft look, and feel seamless, as if they shipped with the game.

## What is wrong today (Rageborn/Styles.lua, Rageborn/Alerts.lua)

1. **Stacks are hard to read.** Gore Drinker on the game art shows its three claw lines and
   dims a used one to 20 %; other stacking art swaps the whole piece for small pale arcs.
   Every other design shows stacks as 10 px white dots. The bar design (Sunder's default)
   shows the count as 13 pt text beside a 30 px icon.
2. **Two breathing animations on top of each other.** Alerts.lua breathes the whole frame's
   alpha (0.9 to 1.0) and each style breathes its own textures again (game art 0.7 to 1.0).
   The result flickers instead of glowing steadily.
3. **The entrance is abrupt.** A 0.15 s pop from 130 % with no fade in, and alpha 1 at once.
   The game's own overlay fades in over 0.2 s and then pulses in scale, not in alpha.

## The design, as built (after ASTRA 6.3's review)

![preview](preview.png)

**A. Stack gems, one row for every design** (`Styles.Gems`). A socket per stack the effect can
hold, a lit gem in the alert's colour in each one still there. Sockets never move: they fill left
to right and empty right to left. A used charge shrinks and goes out (120 ms) with a small burst;
a new one settles 75 % to 110 % to 100 % (160 ms). Only the gem that changed animates. Past six
stacks: one gem with the count on it. The gems use the game's own combo-point art
(`uf-roguecp-bg`, `-bg-dis`, `-icon-red` greyed and tinted, `-bg-shadow`, verified in Blizzard's
RogueComboPoint.xml) when `C_Texture.GetAtlasInfo` knows them, else our own shaded socket and
gem (`tools/gen_textures.py`). The gems keep their size on screen whatever the alert's size.

**B. Gore Drinker.** Three 26 px gems in dark blood red (`stackColor` in Data.lua), 88 px under
the character. Charges can all go in half a second and come straight back (weapon procs, several
abilities refill them): each gem plays only its latest change, so fast swings never leave a gem
stuck mid-burst. The row has its own handle in `/rb move` (saved as `gemX`, `gemY`) and can sit
anywhere, apart from the claws. Its Tooth and Claw lines stay
as the art, and a used claw now fades away over 0.3 s instead of lingering at 20 %. Stacking art
without its own lines keeps its whole silhouette; the old small replacement arcs are gone.

**C. Sunder Armor (the bar design): kept plain, on Wec's word.** No gems: one large count
(26 pt) on the icon and the draining bar. At five stacks the count and the bar turn gold. In the
last seconds the alert beats, but never below 75 % (it used to drop to 30 %).

**D. Animation, as the game's own overlays** (SpellActivationOverlay.xml): fade in over 0.2 s
at a steady size; the art (only the art: gems, icons and numbers hold still) pulses 100 to 108 %
and back once a second; fade out over 0.1 s. The frame no longer breathes in alpha on top of
the design's own animation, the 130 % pop is gone, and the ring design no longer spins. An alert
with stacks no longer dims with its time left: the count matters more.

**E. Seeing it.** `/rb test` and the settings preview now play the stacks: Gore Drinker spends
a charge every two seconds, Sunder counts up to five and turns gold.

## Still to check in game

- That the `uf-roguecp-*` atlases load in WoW Forever and look right at 22 to 26 px; if they
  don't, the addon falls back to its own gems by itself.
- Gem placement under the character at the default Gore Drinker position.

## The consistency pass (same day)

The owner then asked for one consistent, calm look across every proc, designed by ASTRA 6.3.
That design, the measurements behind it and what was built are in [design.md](design.md); the
brief ASTRA worked from is [astra-brief.md](astra-brief.md). `sigil/` holds a cyber sigilism set
drawn by ASTRA 6.3 from the owner's style references: `sigil_astra.py` (Pillow and NumPy only;
`python3 sigil_astra.py OUTDIR` writes ten white, tintable pieces and a contact sheet) and ASTRA's
own [NOTES.md](sigil/NOTES.md), kept as it wrote them. This is its third draft
([brief-draft3.md](sigil/brief-draft3.md)): draft 1's rich linework, bent around the character
the way draft 2 was. Draft 1 (`sigil_draft1.py`, liked but upright) and draft 2
(`sigil_draft2.py`, curved but rejected as too plain) are kept for reference.

The set is in the addon as the design family `sigil`, one piece per alert, shown in the Gallery
under **Sigilism**. `tools/make_sigil.py` renders ASTRA's masters into
`Rageborn/Media/Art/sigil_<alert>.tga` and writes `Rageborn/SigilList.lua`. The owner found
draft 3 "a bit too large, blocking the screen", so each piece is drawn about a quarter smaller
than ASTRA's sheet (Execute 0.92 instead of 1.25) at ASTRA's distance from the character, with
its fine lines thickened to survive the smaller size. A piece wears its role's colour (amber,
steel, blood or scarlet) until the player ticks Tint, which is a setting of its own
(`tintSigil`), so the game art's grey-and-tint default does not leak into it. It has not been
seen in game.

The Gallery sorts designs into four categories (`Styles.CATEGORIES`): Game art, Sigilism,
Painted and Shapes. Every preview in the settings window stands in a dark forest scene around
a warrior figure (`tools/gen_stage.py` writes `Media/Textures/stage.tga` and `figure.tga`),
taken from ASTRA's contact sheet because the owner liked how the designs read on it.
An earlier sketch drawn without ASTRA was rejected by the owner and removed.

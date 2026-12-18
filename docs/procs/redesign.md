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

## The design

**A. Stack gems, one for every design.** A row of gem sockets under the character: a dark iron
socket per stack the effect can hold, with a lit gem in the alert's colour in each one that is
still there. A used charge empties its socket with a short flash and a shrink, so you see the
charge go. A new charge pops in. Gems are 26 px, so three are readable at a glance; more than
six stacks shows one gem with the count on it. This is the familiar look of combo points,
Holy Power and runes, so it reads as part of the game.

**B. Gore Drinker.** Its claw lines stay as the art; a used claw now fades away fully instead of
lingering at 20 %, and the three gems sit under the character. When the last charge is used the
alert leaves as normal.

**C. Sunder Armor and other target stacks (the bar design).** Five gem sockets above the bar, a
large count over the icon in the game's number style, and at five stacks the gems turn gold with
a shine. In the last seconds the bar and gems pulse (urgent), as before.

**D. Animation, like the game's own overlays.** Fade in over 0.2 s while scaling from 115 % to
100 % (eased). Then a slow scale pulse of the art (100 to 104 %, 1.2 s) with steady alpha. One
breathing animation only. Fade out over 0.2 s while growing slightly. The "pulse" setting still
turns the pulse off.

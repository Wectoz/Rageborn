# Procs drawn with the game's own overlay art (modern look)

## Why

The painted proc art is inconsistent from piece to piece and does not look like WoW.
Getting painted pieces right cost too many generation rounds. Blizzard's own proc
overlays (the SpellActivationOverlay look) set the bar, and the addon already lists
82 of them by file ID (`Rageborn/ArtList.lua`) and can draw them (`gameArt` style).

## Goals

- Every proc with art today defaults to one game overlay piece, in one placement
  (sides or above, never both).
- Modern look only. The legacy look and its painted pieces are not touched.
- No art generation in this step.

## Not in this step

- The other 18 alerts (timers, reminders, target debuffs) keep their shape designs.
- Painting new pieces for gaps. Shield Wall is the likely first candidate; decide
  after seeing it tinted in the game.
- Deleting the modern painted files from the repo or `Media/Art`.

## Must not happen

- A player who picked a design on purpose loses it. Only alerts still on a modern
  painted piece are moved.
- A proc shows nothing on a client that lacks its file (Classic Era has fewer).

## Approaches considered

- A. Game pieces only: no generation, perfect style match, but no warrior motif
  for some spells.
- B. Paint everything new in the overlay style: matching motifs, same token cost
  that caused the rework.
- **C (picked by the owner). A now, paint only where nothing in the set fits.**

## The picks (approved by the owner, revised after the review)

Pieces are drawn solid (alpha), not as glow. "grey" = desaturated before the tint.

| Alert | Piece | File ID | Where | Default colour |
|---|---|---|---|---|
| overpower | White Tiger | 603339 | sides | steel, grey |
| revenge | Bandits Guile | 1030393 | sides | amber, grey |
| execute | Raging Blow | 962497 | sides | red, grey |
| victoryRush | Fury of Stormrage | 460831 | above | red, grey |
| interrupt | Serendipity | 469752 | above | grey-brown, grey |
| goreDrinker | Tooth and Claw, one claw line per stack | 774420 | sides | darkened |
| enrage | Raging Blow | 962497 | sides | as is |
| battleShout | GenericTop 01 | 450923 | above | blue-purple |
| lowHealth | GenericArc 05 | 450921 | sides | red, beats once a second |
| shieldWall | Sword and Board | 449494 | sides | steel, grey |

Added the same day, at the owner's request:

- Stacks: with a stack count the piece gives way to one small arc (GenericArc 04) per
  stack at each side; a used stack dims its arc. Gore Drinker holds three.
- Fade: a lasting effect (kinds "active" and "buff") dims with its time left, down to
  60%, with a checkbox per alert.

## Design

- `Styles.lua`: `OWN_ART` holds the ten picks. The "above" set (`TOP`) is corrected:
  Blood Surge is added, Bandits Guile is removed (it is a side piece).
- `Styles.DefaultFor(def)`: `"gameArt"` when the alert has a pick and the client has
  the file; otherwise the definition's own style. Painted pieces are never a default.
- `Styles.List(alertKey, "modern")` no longer offers modern painted pieces. Legacy
  list unchanged.
- `Database.lua`: default colour per alert from the table above; art alerts are
  centred as today. Profile marker `defaultsV = 3`: once, an alert whose saved style
  is a modern painted piece (`paint:` without `legacy_`) takes the new default style,
  colour, position and icon setting. Any other saved choice is kept.
- Tests: `test_styles.lua` (DefaultFor, modern list), `test_database.lua` (new
  defaults, the one-time move, a chosen design is kept, legacy style is kept).

## Left to the builder

Exact tint values; whether the per-alert colour lives beside `OWN_ART` or in
`Database.lua`.

# Rageborn · ASTRA 6.3 proc defaults

Designed by ASTRA 6.3 (through Codex) on 2026-12-18 from `astra-brief.md`, over six rounds of
drawing the sheet with `tools/proc_audit.py` and looking at it. The text below is ASTRA's, word
for word; "As built" at the end says what the addon does with it.

## The rules

Use [proposed.json](audit/proposed.json) for new profiles and resets. Preserve saved choices. Keep every setting customisable per alert, including boost (0–1) and independent button colours.

| Colour | RGB for borders and buttons | Meaning |
|---|---|---|
| Amber | 1, 0.66, 0.28 | Attack available |
| Steel | 0.78, 0.84, 0.95 | Protection or upkeep |
| Blood | 0.68, 0.04, 0.06 | Fury buffs |
| Scarlet | 1, 0.20, 0.14 | Respond immediately |

Use solid blending at **0.75 × alert opacity**. Texture-specific tints target **0.28–0.41 lum** and **0.25–0.46 p95** at full visibility. Gore Drinker keeps its black shadows (0.129 / 0.159). Only the claws and Interrupt get an additive copy at the specified boost, with matching masks and fades.

| Scale | Role | Left | Right | Both | Above once |
|---|---|---|---|---|---|
| 0.65 | Effects running | Gore Drinker | Enrage | Shield Wall | — |
| 0.90 | Counters, kill reward, upkeep | Overpower | Revenge | — | Victory Rush, Battle Shout |
| 1.25 | Finisher and danger | — | — | Execute, Low Health | Interrupt |

At (0, 0), spread 1, scale places shields inside Revenge and Execute outside Overpower or both Fury buffs. For additional overlaps on default anchors only, stack concurrent top cues 96 px apart upward, nearest first in order of Interrupt, Victory Rush, Battle Shout. While Execute is up, give Low Health spread 1.40.

## Per alert

| Alert | Decision |
|---|---|
| Overpower | Retint White Tiger amber to pair the two counterattacks. |
| Revenge | Keep the amber Bandits Guile hook visible outside the right shield. |
| Execute | Swap to Sudden Death (449493). Amber downward points mark the enemy's last 20% without repeating Enrage. |
| Victory Rush | Retint Fury of Stormrage amber for a free strike after a kill. |
| Interrupt | Retint Serendipity scarlet and raise the flash clear of the head. |
| Gore Drinker | Keep Tooth and Claw and three dark blood gems. Lift the cuts for dark ground. |
| Enrage | Retint Raging Blow to soften the yellow core beside the claws. |
| Battle Shout | Swap to steel Blood Surge (449487). Its shadow holds against bright sky where GenericTop 01 vanished. |
| Low Health | Swap to GenericArc 04 (450920). Short scarlet spikes point inward, distinct from Execute's long strokes. |
| Shield Wall | Keep Sword and Board. Lighten the steel faces for the smaller size. |

## Outside the art

Use UI pixels at profile scale 1. Shape alpha precedes alert opacity. Use the role colour for borders and steady glows.

- Default game art to icon, name, timer and stance hint off. The −52 timer scales onto the body. Keep 26 px Gore Drinker gems on 31 px centres. Set `gemY` to −37, placing them at −94.2 after scaling. Cap bursts at 1.6× for 0.12 s. Keep the 0.30 s line fade.
- Keep reminders at y −150, cooldowns −240 and targets −330. Space icons 70 px apart and bars 200 px. Give missing-art procs free square slots on the reminder row. Centre 18 px outlined timers on lasting square icons.
- Fade in over 0.20 s and out over 0.10 s. Pulse attack and interrupt art 100–108% at 1 Hz. Keep buffs, shields and Shout steady without progressive dimming. Low Health beats in opacity only, 80–100% at 1 Hz. Default extra urgent flashes and sounds off.
- Set `GLOW_COLOR` to amber for overpower, revenge, execute, victoryRush and rageDump, scarlet for interrupt, lowHealth, fearBreak, racial and taunt, blood for buffs and active offensives, steel otherwise. Use `procLoop` at 0.65 opacity, scarlet at 0.85. Default buff and running cooldown glows off.

| Design | Defaults |
|---|---|
| Square | 56 px icon, 2 px border (60 outer) at 0.85, 96 px glow at 0.18. |
| Ring | 56 px icon, fixed 88 px ring at 0.85, 104 px glow at 0.18, black sweep at 0.45. |
| Arcs | 44 px icon, 64 × 128 arcs at x ±70, steady solid alpha 0.75. |
| Frame | 56 px icon, fixed 84 px frame at 0.85, 96 px glow at 0.18. |
| Bar | 36 px icon, 124 × 12 fill, 128 × 16 black track at 0.60. Sunder keeps one 26 px outlined count on a 55% icon, white through four and gold (1, 0.83, 0.35) at five. No gems or second number. |
| Vignette | Alternative to health arcs. Fade scarlet to transparent over 96 px per edge, solid blend, 0.18–0.28 alpha at 1 Hz including corners. |

## Risks to check in game

All five groups cleared the reference character through sampled pulses. Test tall models, zoom, nameplates, simultaneous overhead and health cues, Shield Wall with Fury buffs, and missing art. The audit clips boosted RGB before blending. Check actual additive highlights, one remaining claw, gem bursts and combat health visibility on snow and in dark rooms.

## As built

Everything above is in the defaults (`Rageborn/Database.lua`: the role colours, `ART_COLOR`,
`ART_OPACITY`, `ART_SIZE`, `ART_BOOST`; `Rageborn/Styles.lua`: `OWN_ART`, the shape designs, the
boost twin; `Rageborn/Alerts.lua`: the stacking of cues above the head and Low health's wider
arcs). A test holds the defaults to `audit/proposed.json`. Where the build differs, and why:

- **Opacity.** The 0.75 is folded into each alert's own default opacity (Execute 0.60, Overpower
  0.68 and so on) instead of being a fixed factor, so the opacity slider still reaches 100 %.
- **Stance hint stays on.** It is the small icon that says which stance to switch to; without it
  Overpower in the wrong stance cannot be told from one you can press.
- **Urgent pulsing stays**, softened: Sunder's last five seconds and a shout about to end beat
  between 75 and 100 %, never fainter.
- **Free slots for procs whose art is missing** are not built: this client has all 82 overlay
  files (docs/probe-results.md). Such a proc still falls back to the arcs design at the centre.
- **Saved profiles** take each new default only where the setting is still exactly what the
  previous version gave it (`repair`, step 16). A colour, size, side, opacity or switch the
  player chose stays.

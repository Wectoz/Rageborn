# Rageborn proc sigils · ASTRA 6.3 · draft 2 review

Run `python sigil_astra.py out` with Pillow and NumPy. In this workspace the interpreter is `/tmp/rb-sigil2/venv/bin/python`. Open [the white sheet](out/sheet_blind.png) at 100% first, then [the colour sheet](out/sheet.png) for the answers and five combinations.

## Review of the supplied sheets

### 1. Curve

**Enrage** still stood upright. Its root and tip bent in, but the body read as a vertical flame. **Shield Wall** and **Revenge** were borderline. The inner rim of the shield and the incoming stroke of the counterattack straightened out at the waist. The outside edges carried too much of the bend. Overpower, Gore Drinker, Execute and Low Health already bracketed the player. All three overheads arched. Battle Shout had the weakest arch once the outer line blurred into the waves.

### 2. White sheet

I had seen the labels. These are my guesses from the supplied white silhouettes and predictions of likely mistakes. No independent players took the test.

| Row | Left | Right |
|---|---|---|
| 1 | Victory Rush. Crown and healing cross make a good pair. | A slash, possibly Overpower. The guard could also be a bowstring. |
| 2 | Shield Wall. The paired shields are the clearest read. | Interrupt. The X could be crossed swords or a parry. |
| 3 | Low Health. The pulse gives it away. | Execute. Two skulls on falling blades. |
| 4 | Gore Drinker. Three cuts for three charges, though a player unfamiliar with the buff might say Rend. | A bat or a watching eye. I would miss Battle Shout. |
| 5 | Enrage. The flame says fury, though it could also be a burn. | Spell Reflection or a parry. I would hesitate to name Revenge. |

### 3. Lines to cut

Remove the extra guard and bolt contours on Overpower, the parallel strokes on Revenge, the skull brow and stray bevels on Execute, and the rim echoes on Shield Wall. Keep all three claws and drop the fine scratches beside them. Open the flame at its root. Cut the laurels and doubled crown points, the sparks around the X and the roof joining the sound waves. Low Health needs the pulse. Its thorns can be shorter.

### 4. Attention

Low Health was already the quietest by local contrast. Interrupt was small at 0.65×, but the sparks, bar and X merged into one bright knot. The revision thins the pulse and gives the X clear space on each side.

## Revised masters

Side paths follow a circular guide centred at (428, 256) with radius 340 px. The guide reaches x = 88 at the waist. The same bend applies to strokes and cutouts. Mirror the 256 × 512 white RGBA masters horizontally for the right side. Each 512 × 256 overhead mirrors across x = 256. The glow lives in alpha.

| Proc | Recognition cue | How it wraps |
|---|---|---|
| Overpower | A lightning bolt breaks the edge of a narrow sabre for the sudden strike after a dodge. | The tip and grip turn in. The bolt cuts across the outer belly above a single swept guard. |
| Revenge | A stroke doubles back into a hooked arrow for the counterattack. | The outer cut descends to the lower tip. The returning stroke follows the inside curve and turns towards the shoulder. |
| Gore Drinker | Three separate claw cuts count the charges. | Each cut bows left. Staggered tips keep the gaps open at 0.65×. |
| Enrage | A rising flame signals a burst of fury. | The root hooks towards the feet and the tongues follow the bow up towards the shoulder. |
| Victory Rush | The crown marks the kill and the cross marks the heal. | The band drops 62 px from the centre to each end. |
| Interrupt | A single X breaks a cast bar. | The two halves sweep down 59 px from the break. |
| Battle Shout | Open jaws and two detached sound waves on each side suggest a roar. | The mouth peaks in the middle. Each successive wave sits lower and farther out. |
| Execute | A skull in a broad axe blade signals the killing blow. | Both edges sweep out around the skull and fall to long inward points. |
| Shield Wall | A pair of kite shields with a cross signals protection. | The inner rim now curves with the central rib. The outer rim bows away from the player. |
| Low Health | One heartbeat breaks each fine rim. | Two short thorns flank the pulse. The tips recede towards the head and feet. |

## Final review and checks

At game size and under blur, all seven side silhouettes bracket the warrior. Enrage still has the least regular curve. The white sheet now reads as a roar to me, though the fangs could suggest a bite. I would still hesitate on **Overpower** and **Revenge**. The first could be a lightning attack and the second could mean Spell Reflection. The X communicates stopping a cast more clearly than the punch itself.

- Two runs produced 12 byte-identical PNGs. All masters have white RGB, zero alpha at their borders and the expected dimensions. The overheads are mirror-symmetric. At 15% master alpha, Victory Rush spans 262 px, Interrupt 240 px and Battle Shout 294 px.
- Summed master alpha across the set is 38% of draft 1 and 90% of the supplied draft 2. Overpower is still above the rough half-area target at 61% of draft 1. I kept its guard and grip so the sabre survives the bolt.
- Low Health stays at 0.90× and 40% opacity. Its summed master alpha fell 26% from the supplied version. At display scale after a 2 px blur its peak alpha is 61/255. Every other cue reaches at least 136/255. Interrupt stays at 0.65× and 75% opacity, with 36% less summed master alpha and a visible width of about 78 screen pixels.
- The cues clear the warrior. Revenge clears Shield Wall in the protection combination. In the last combination the right pulse still crosses Revenge because both sit at the same distance. The preview retains the 1.4× Low Health offset during Execute. Motion and bright terrain remain untested in game.

#!/usr/bin/env bash
# Spell-themed proc art: one Codex session per alert paints FOUR pieces on ONE motif taken from
# the spell's own icon: a MODERN side and top (HD) and a LEGACY side and top (SD), so the two
# gallery menus show the same idea in two renderings.
# usage: run.sh KEY "Spell name (what it means in a fight)" [MODEL] [OUTDIR]
#   MODEL  gpt-6.1-terra (default, the owner's pick) or gpt-6.2-astra, both at high effort
set -u
cd "$(dirname "$0")"
key=$1; title=$2; model=${3:-gpt-6.1-terra}; out=${4:-$key}
mkdir -p "$out"
[ -f ".icons/$key.jpg" ] && cp ".icons/$key.jpg" "$out/icon.jpg"
cat > "$out/prompt.txt" <<PROMPT
You are the art director and the artist. Design and paint four pieces of game UI art with your image generation tool and save them in the current directory.

Context: "Rageborn" is a World of Warcraft addon for warriors. When something important happens in a fight it shows glowing art AROUND the player's character: one piece to the left of the character with its mirror image on the right, or one piece arching above the head. The art never covers the character. This alert is: $title

THE MOTIF COMES FROM THE SPELL'S ICON. The file icon.jpg in this directory is the in-game icon of this ability (if the file is missing, work from the ability's name and what it does). Look at it first. A player must connect the effect with that button at a glance, so build all four pieces on the SUBJECT of the icon: if the icon shows a shield, paint shields; a skull, a skull; a blade, that blade; a fist, a fist. Decide ONE motif and use it for all four pieces. Do not copy the icon's pixels or its square frame: redraw its subject as an effect that wraps around a character. Original painting only; no logos, no text.

THEME FIRST. Before painting, say in one line what this ability IS in a fight (defence, survival, reckless offence, bloodthirst, a killing blow, a war cry...) using the description above. The motif, the materials AND the colours must all serve that one theme, so that a player who has never seen the piece knows which ability it is and whether it is defensive or offensive. Two alerts with different themes must not look alike: a defensive wall is heavy, still and grey; a reckless attack is sharp, fast and red.

ONE BIG MOTIF, NOT MANY SMALL ONES. Each piece shows ONE large, bold object that fills the shape (one shield, one skull, one blade), with at most a simple physical sweep behind it to carry the curve. The owner rejected a row of five small shields: "they look like bubbles". Never repeat the object as a chain of small copies.

HOW IT IS DRAWN IN GAME: with additive blending. Black is invisible and an evenly lit pale surface turns into a see-through bubble. So give the object a dark, mostly black interior and carry its shape with hard, bright, high-contrast light: a strong rim highlight, bright rivets and edges, deep black between them. Bold silhouette, strong contrast, no soft even shading across a dome.

THIS IS A WARRIOR, NOT A MAGE. The owner rejected a first attempt as "too magical". Everything is physical and martial: forged iron and steel, rivets, dents and scratches, leather straps, chain, wood, bone, blood, sweat and fury. Weight and force, not sorcery. FORBIDDEN: magic auras, wards, energy arcs, arcane or holy glow, runes, sparkles, lightning, mist, feathers, wings, jewels, ornate gold filigree. Take the SUBJECT from the icon but NOT its coloured background glow. Colour comes from the material and the meaning: iron and steel grey for defence, dull bronze, dark leather, blood red for bloodshed, ember orange for rage, bone white for death. One material colour plus at most one accent. The light in the picture is light falling ON the object (a hard cold highlight on a steel rim, firelight on a blade), never light the object gives off. Where a shape must link several objects into a curve, use something physical: a bar, a chain, overlapping plates, a blade's sweep, a smear of blood. (Only an alert about an ENEMY casting a spell may show magic.)

Two renderings of that one motif:
A. MODERN: high definition. Crisp, detailed, confident painting of solid objects with hard bright highlights and deep shadows, like a current game's best item art. Clean and readable, not noisy: no clouds of sparks, no lens flare, nothing that looks machine-generated or generic. The motif must be unmistakable.
B. LEGACY: standard definition, as if it shipped with the game around 2004-2010, like the old "spell activation overlay" proc textures. The SAME motif and colours as A, but painted with broad, soft, streaky brush strokes that fade out at the edges; a little blurry and low-resolution, as if painted at 256x512 and enlarged; flat tones with a lighter core; loose and visibly hand-made. No crisp edges, no fine detail, no gloss.

Rules for every image:
- Background pure flat black (#000000) with nothing in it: the art is drawn with additive blending, so black is transparent. No vignette, haze, ground or scenery.
- Keep the whole design at least 5% away from every edge: nothing may be cut off.
- Bright enough to read on a green outdoor scene: a strong mid-tone, not a dim smear.
- Readable when shrunk to one eighth of its size.
- No text, letters, numbers, borders, frames, UI chrome, logos or characters. A skull is allowed where the icon shows one.

SIDE pieces: tall portrait, 1024 wide x 1536 high. This is the piece LEFT of the character: a tall shape curved like an opening parenthesis "(" that bulges toward the LEFT edge, with its ends curling toward the RIGHT. Keep the RIGHT 35% of the image black and empty: the character stands there.
TOP pieces: wide landscape, 1536 wide x 1024 high. This floats ABOVE the head: a wide shape arched like a crown, highest in the middle, both ends curving DOWN. Keep the BOTTOM-CENTRE 35% black and empty.

Save exactly these four PNG files:
1. ${key}_modern_side1.png
2. ${key}_modern_top1.png
3. ${key}_legacy_side1.png
4. ${key}_legacy_top1.png

How to work: look at icon.jpg and name the motif. Paint each piece, then LOOK at it and judge it honestly: does it show the icon's subject at a glance, and does it match its rendering (A crisp and HD, B soft and SD)? Repaint a piece that fails, up to three attempts each. Delete any other files you made (keep icon.jpg).

Reply with: the motif in one line, then one line per file with its pixel size and what it shows.
PROMPT
( cd "$out" && timeout 2700 codex exec --skip-git-repo-check -s workspace-write -m "$model" -c model_reasoning_effort='"high"' - < prompt.txt > codex.log 2>&1; echo "codex exit $?" >> codex.log )
echo "$out: $(ls "$out"/*.png 2>/dev/null | wc -l) images ($model) $(grep -m1 -oE 'try again at [^.]*' "$out/codex.log")"

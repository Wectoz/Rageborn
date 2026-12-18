#!/usr/bin/env python3
"""Writes the two pictures behind a design in the settings window: stage.tga, a dark foggy
forest, and figure.tga, a warrior seen from behind. Both come from the contact sheets ASTRA 6.3
drew the cyber sigilism set on (docs/procs/sigil/sigil_astra.py: scene and warrior), which the
owner liked enough to want in the addon. Needs Pillow and NumPy.
Run from the repo root: python3 -I tools/gen_stage.py"""
import os, struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Rageborn", "Media", "Textures")
FIGURE_W, FIGURE_H = 128, 189       # the figure inside its 128 x 256 texture; Options.lua crops to it


def write(name, im):
    """32-bit uncompressed TGA, top row first, as the game reads it."""
    im = im.convert("RGBA")
    w, h = im.size
    r, g, b, a = im.split()
    body = Image.merge("RGBA", (b, g, r, a)).tobytes()          # TGA stores blue first
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x28)
    with open(os.path.join(OUT, name + ".tga"), "wb") as f:
        f.write(head + body)


def warrior():
    # Back view, pauldrons and a split cloak.
    layer = Image.new('RGBA', (300, 444))
    d = ImageDraw.Draw(layer)

    def plate(col, *points):
        for s in (-2, 2):
            d.polygon([(150 + s * x, 222 + y * 2) for x, y in points], col)
    plate('#090b11', (-1,-98),(7,-96),(12,-90),(12,-75),(9,-71),(14,-62),
          (17,-74),(21,-69),(40,-65),(44,-71),(45,-59),(56,-46),(52,-38),
          (56,-24),(50,-25),(57,-11),(53,8),(45,12),(39,7),(39,-6),(32,-19),
          (28,-3),(37,29),(30,37),(36,73),(34,80),(42,92),(41,98),(20,98),
          (17,94),(11,50),(-1,15))
    plate('#171c25', (-1,-63),(15,-67),(29,-45),(22,-12),(30,29),(43,81),
          (29,68),(28,81),(13,71),(8,76),(-1,72))
    plate('#0d111a', (25,-29),(20,3),(34,72),(20,52),(15,70),(1,66))
    plate('#222935', (0,-58),(22,-53),(0,-31))
    plate('#333742', (0,-97),(8,-95),(13,-86),(10,-87),(6,-93))
    plate('#434450', (14,-62),(18,-74),(21,-69),(41,-65),(50,-54),
          (38,-61),(20,-65),(30,-54))
    plate('#1b1f26', (24,-43),(48,-56),(54,-46),(42,-48))
    plate('#63564a', (0,-49),(6,-54),(0,-39))
    return layer


def scene(w, h, ground):
    """The sheet's backdrop without its figure: the figure is drawn in game, so it can zoom."""
    rng = np.random.default_rng(72)
    y, x = np.ogrid[:h, :w]
    fog = np.exp(-((y - ground + 95) / 175) ** 2)
    light = (12 + 36 * fog) * (1 - .55 * ((x - w / 2) / (w / 2)) ** 2)
    sky = Image.fromarray((light[:, :, None] * [.83, 1.04, 1.34]).astype('uint8'))
    d = ImageDraw.Draw(sky)
    for i, c in enumerate(('#1b2635', '#19212c', '#141a23')):
        for xx in range(-20, w + 60, 12):
            foot = ground - 80 + i * 31
            tip = foot - int((.4 + abs(xx - w / 2) / w) * rng.uniform(40, 200))
            d.polygon([(xx - 40, foot), (xx, tip), (xx + 44, foot)], c)
            for k in range(1, 8):
                yy = tip + (foot - tip) * k / 9
                d.polygon([(xx, yy - 25), (xx - k * 4, yy + 12), (xx + k * 4, yy + 12)], c)
    d.rectangle((0, ground - 20, w, h), '#1c2028')
    for _ in range(w * 2):
        xx, yy = rng.integers(w), rng.integers(ground - 27, h)
        d.line((xx, yy, xx + rng.integers(3, 68), yy - 1), rng.choice(['#2b2c31', '#131822']))
    rgb = np.asarray(sky.filter(ImageFilter.GaussianBlur(2.8))).astype(float)
    for n, gain in ((8, 3), (26, 2), (92, 1.3), (w, 1.5)):
        grain = Image.fromarray(rng.normal(size=(n, n)).astype('f')).resize((w, h), Image.Resampling.BICUBIC)
        rgb += np.asarray(grain)[:, :, None] * gain
    rgb += (fog * np.exp(-((x - w / 2) / 163) ** 2))[:, :, None] * [13, 17, 20]
    rgb *= np.clip((h - y) / 90, .24, 1)[:, :, None]
    return Image.fromarray(np.clip(rgb, 0, 255).astype('uint8'))


def main():
    # the ground a little under three quarters down, where the figure's feet are on the stage
    write("stage", scene(512, 512, 372).resize((256, 256), Image.Resampling.LANCZOS))
    fig = Image.new("RGBA", (128, 256))
    small = warrior().resize((FIGURE_W, FIGURE_H), Image.Resampling.LANCZOS)
    fig.paste(small, (0, (256 - FIGURE_H) // 2), small)
    write("figure", fig)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Draws, checks and packs Rageborn's animated button effects, so they can be judged by eye and
by numbers before they go into the addon.

  python3 -I tools/fx_sheet.py fetch CACHE                 download the spell icons for the mock bar (once)
  python3 -I tools/fx_sheet.py check MODULE                the numbers per effect; exit code 1 when one fails
  python3 -I tools/fx_sheet.py sheet MODULE CACHE OUT.png  every effect on a button: close up and at game size
  python3 -I tools/fx_sheet.py gif MODULE CACHE OUT.gif [N]  all of them playing on a mock action bar, N to a row (3)
  python3 -I tools/fx_sheet.py pack MODULE [MODULE ...]    write Rageborn/Media/Fx/*.tga and Rageborn/FxList.lua

MODULE is a Python file, or several with commas between them (the addon ships
docs/fx/fx_astra.py,docs/fx/fx_fable.py; docs/fx/fx_example.py shows the form), with

  EFFECTS = { "flames": {
      "label": "Flames",          the name in the settings
      "icon": "execute",          the spell icon it is shown on in the previews (a key of ICONS)
      "button": 72,               the side of the action button, in cell pixels
      "centre": (64, 74),         where the button's centre sits in the 128 x 128 cell (x right, y down)
      "seconds": 1.4,             how long the loop takes in game
      "blend": "ADD",             "ADD" (drawn as light) or "BLEND" (drawn solid)
      "frames": fn,               fn(n) -> n frames, an array (n, 128, 128, 4) of floats 0..1:
  } }                             red, green, blue, alpha (straight, not premultiplied); frame n
                                  would be frame 0 again

In game an effect is one texture: a flipbook of 32 frames (8 x 4 cells of 128 px, 1024 x 512),
played in a loop over the button by a FlipBook animation, drawn above the button's icon. The
player sets its opacity and may tick Tint: the frames are then greyed (Texture:SetDesaturated)
and multiplied by a colour of the player's own. Both are drawn here the way the client does it.
Needs Pillow and numpy.
"""
import importlib.util, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CELL, COLS, ROWS = 128, 8, 4
FRAMES = COLS * ROWS
LUMA = np.array([0.299, 0.587, 0.114], dtype=np.float32)

# The game's own icon files (file data IDs), read from wago.tools and never committed.
CASC = "https://wago.tools/api/casc/%d?download"
ICONS = {
    "execute": 135358, "overpower": 132223, "revenge": 132353, "victoryRush": 132342, "interrupt": 132938,
    "battleShout": 132333, "thunderClap": 136105, "shieldBlock": 132110, "heroicStrike": 132282,
    "bloodthirst": 136012, "mortalStrike": 132355, "shieldWall": 132362, "lastStand": 135871,
    "berserkerRage": 136009, "whirlwind": 132369, "demoShout": 132366, "sunder": 132363, "rend": 132155,
    "taunt": 136080, "cleave": 132338,
}
NEIGHBOURS = ("heroicStrike", "bloodthirst")       # the buttons left and right of the lit one
ROWS_NEAR = (("whirlwind", "mortalStrike", "cleave"), ("sunder", "shieldBlock", "berserkerRage"))   # the bars above and below

# What an effect may do. Every number is measured over all 32 frames.
LIMITS = {
    "edge": 0.02,       # most alpha on the cell's outer 2 pixels: more shows as a cut-off square
    "seam": 1.6,        # last frame -> first, against the usual step between frames: more is a visible jump
    "icon": 0.30,       # mean share of the icon's middle (its inner 70 %) that is covered: the spell must stay readable
    "spill": 0.25,      # share of the effect that lands on the four neighbouring buttons (bars side by side and stacked)
    "weight": 0.04,     # least mean alpha over the cell: fainter is not seen at game size
}


def load(paths):
    """The effects of one module, or of several named with commas between them, in that order."""
    effects = {}
    for n, path in enumerate(paths.split(",")):
        spec = importlib.util.spec_from_file_location("fx_module_%d" % n, path)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        for key, e in mod.EFFECTS.items():
            assert key not in effects, "two effects are called " + key
            effects[key] = check_form(key, e)
    return effects


def check_form(key, e):
    assert key.isalnum() and key[0].islower(), "%s: the key is a camelCase word" % key
    for field in ("label", "icon", "button", "centre", "seconds", "blend", "frames"):
        assert field in e, "%s: %s is missing" % (key, field)
    assert e["blend"] in ("ADD", "BLEND"), "%s: blend is ADD or BLEND" % key
    assert e["icon"] in ICONS, "%s: no icon called %s" % (key, e["icon"])
    assert 40 <= e["button"] <= 112, "%s: the button is 40 to 112 cell pixels" % key
    assert 0.5 <= e["seconds"] <= 4, "%s: a loop takes 0.5 to 4 seconds" % key
    frames = np.asarray(e["frames"](FRAMES), dtype=np.float32)
    assert frames.shape == (FRAMES, CELL, CELL, 4), "%s: frames are %s, not (32, 128, 128, 4)" % (key, frames.shape)
    assert np.isfinite(frames).all(), "%s: a frame holds a number that is not finite" % key
    return dict(e, key=key, frames=np.clip(frames, 0, 1))


# ---------------------------------------------------------------- the numbers
def icon_box(e, share=1.0):
    cx, cy = e["centre"]
    h = e["button"] * share / 2
    return int(round(cx - h)), int(round(cy - h)), int(round(cx + h)), int(round(cy + h))


def measure(e):
    f = e["frames"]
    a = f[..., 3]
    edge = max(a[:, :2].max(), a[:, -2:].max(), a[:, :, :2].max(), a[:, :, -2:].max())
    pm = f[..., :3] * a[..., None]
    step = [np.abs(np.concatenate([pm[i], a[i][..., None]], -1) - np.concatenate([pm[(i + 1) % FRAMES], a[(i + 1) % FRAMES][..., None]], -1)).mean()
            for i in range(FRAMES)]
    usual = float(np.median(step[:-1]))
    x0, y0, x1, y1 = icon_box(e, 0.7)
    # as light, an effect covers by how bright it is; solid, by its alpha
    cover = a if e["blend"] == "BLEND" else (pm @ LUMA)
    total = a.sum() + 1e-9
    b, gap = e["button"], e["button"] * 6 / 45
    bx0, by0, bx1, by1 = icon_box(e)
    spill = 0.0
    for nx0 in (bx0 - gap - b, bx1 + gap):                  # the buttons left and right
        l, r = int(round(max(0, nx0))), int(round(min(CELL, nx0 + b)))
        if r > l:
            spill += a[:, max(0, by0):min(CELL, by1), l:r].sum()
    for ny0 in (by0 - gap - b, by1 + gap):                  # and, on stacked bars, above and below
        u, d = int(round(max(0, ny0))), int(round(min(CELL, ny0 + b)))
        if d > u:
            spill += a[:, u:d, max(0, bx0):min(CELL, bx1)].sum()
    return {
        "edge": float(edge),
        "seam": float(step[-1] / usual) if usual > 0 else 0.0,
        "icon": float(cover[:, y0:y1, x0:x1].mean()),
        "spill": float(spill / total),
        "weight": float(a.mean()),
        "moves": float(usual),                      # how much changes from frame to frame (0 = a still picture)
        "bright": float((pm @ LUMA).sum() / total),  # mean brightness of what is drawn
    }


def check(effects):
    ok = True
    print("%-12s %6s %6s %6s %6s %7s %7s %7s  %s" % ("effect", "edge", "seam", "icon", "spill", "weight", "moves", "bright", ""))
    for key, e in effects.items():
        m = measure(e)
        bad = [k for k in ("edge", "seam", "icon", "spill") if m[k] > LIMITS[k]]
        if m["weight"] < LIMITS["weight"]:
            bad.append("weight")
        if m["moves"] <= 0:
            bad.append("moves")
        ok = ok and not bad
        print("%-12s %6.3f %6.2f %6.3f %6.3f %7.3f %7.4f %7.3f  %s" % (
            key, m["edge"], m["seam"], m["icon"], m["spill"], m["weight"], m["moves"], m["bright"],
            "FAIL: " + ", ".join(bad) if bad else "ok"))
    print("limits: edge <= %(edge)s, seam <= %(seam)s, icon <= %(icon)s, spill <= %(spill)s, weight >= %(weight)s" % LIMITS)
    return ok


# ---------------------------------------------------------------- drawing as the client does
def fetch(cache):
    os.makedirs(cache, exist_ok=True)
    for name, fdid in ICONS.items():
        png = os.path.join(cache, name + ".png")
        if os.path.exists(png):
            continue
        blp = os.path.join(cache, name + ".blp")
        code = subprocess.run(["curl", "-sL", "-o", blp, "-w", "%{http_code}", CASC % fdid], capture_output=True, text=True).stdout
        try:
            assert code == "200"
            Image.open(blp).convert("RGB").save(png)
            print("got  " + name)
        except Exception:
            print("none " + name)
        if os.path.exists(blp):
            os.remove(blp)


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def icon(cache, name, px):
    path = os.path.join(cache or "", name + ".png")
    if cache and os.path.exists(path):
        im = Image.open(path).convert("RGB")
        w = im.size[0]
        im = im.crop((int(w * 0.07), int(w * 0.07), int(w * 0.93), int(w * 0.93))).resize((px, px), Image.LANCZOS)
    else:                                           # no icon file: a plain plate with the spell's initial
        im = Image.new("RGB", (px, px), (70, 62, 54))
        ImageDraw.Draw(im).text((px * 0.32, px * 0.2), name[0].upper(), fill=(200, 190, 170), font=font(int(px * 0.5)))
    return np.asarray(im, dtype=np.float32) / 255


def scene(cache, name, px, w, h, cx, cy, bright=False):
    """A stretch of action bar w x h with the lit button's centre at (cx, cy) and one button at
    each side. bright: over snow instead of a dark bar, where light (ADD) washes out."""
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None, None]
    top, bottom = ((0.74, 0.78, 0.84), (0.56, 0.60, 0.66)) if bright else ((0.085, 0.09, 0.11), (0.045, 0.05, 0.06))
    img = np.ones((h, w, 3), dtype=np.float32) * (np.array(top, dtype=np.float32) * (1 - y) + np.array(bottom, dtype=np.float32) * y)
    gap = px * 6 / 45
    grid = [(i, 0, n) for i, n in ((-1, NEIGHBOURS[0]), (0, name), (1, NEIGHBOURS[1]))]
    grid += [(i - 1, j, n) for j, row in ((-1, ROWS_NEAR[0]), (1, ROWS_NEAR[1])) for i, n in enumerate(row)]
    for i, j, n in grid:
        x0, y0 = int(round(cx + i * (px + gap) - px / 2)), int(round(cy + j * (px + gap) - px / 2))
        art = icon(cache, n, px)
        fx0, fy0, fx1, fy1 = max(0, x0 - 1), max(0, y0 - 1), min(w, x0 + px + 1), min(h, y0 + px + 1)
        if fx1 > fx0 and fy1 > fy0:
            img[fy0:fy1, fx0:fx1] = 0.0             # the button's dark rim
        sx0, sy0, sx1, sy1 = max(0, x0), max(0, y0), min(w, x0 + px), min(h, y0 + px)
        if sx1 > sx0 and sy1 > sy0:
            img[sy0:sy1, sx0:sx1] = art[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0]
    return img


def resized(frame, scale):
    """The frame premultiplied and scaled: (rgb * alpha, alpha)."""
    size = max(1, int(round(CELL * scale)))
    pm = np.concatenate([frame[..., :3] * frame[..., 3:], frame[..., 3:]], -1)
    chans = [np.asarray(Image.fromarray(pm[..., c], "F").resize((size, size), Image.BILINEAR if scale >= 1 else Image.LANCZOS)) for c in range(4)]
    out = np.clip(np.stack(chans, -1), 0, 1)
    return out[..., :3], out[..., 3]


def draw(img, e, frame, px, cx, cy, opacity=1.0, tint=None):
    """Draws one frame over the button of side px centred at (cx, cy), as the client blends it."""
    scale = px / e["button"]
    rgb, a = resized(frame, scale)
    if tint is not None:                            # SetDesaturated, then SetVertexColor
        rgb = (rgb @ LUMA)[..., None] * np.array(tint, dtype=np.float32)
    x0, y0 = int(round(cx - e["centre"][0] * scale)), int(round(cy - e["centre"][1] * scale))
    h, w = img.shape[:2]
    sx0, sy0, sx1, sy1 = max(0, x0), max(0, y0), min(w, x0 + rgb.shape[1]), min(h, y0 + rgb.shape[0])
    if sx1 <= sx0 or sy1 <= sy0:
        return
    src = rgb[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] * opacity
    al = a[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0, None] * opacity
    dst = img[sy0:sy1, sx0:sx1]
    img[sy0:sy1, sx0:sx1] = np.clip(dst + src if e["blend"] == "ADD" else dst * (1 - al) + src, 0, 1)


def to_image(img):
    return Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")


COLD = (0.45, 0.72, 1.0)        # a tint far from fire, to see what Tint leaves of an effect


def sheet(effects, cache, out, only=None):
    """Per effect: eight frames close up (the whole cell, button 96 px), then at game size
    (button 45 px, the three buttons): two moments, at 65 % opacity, over snow, tinted cold,
    and the bare frame on black."""
    keys = [k for k in effects if not only or k in only]
    big, small, pad, head = 96, 45, 10, 26
    rows = []
    for key in keys:
        e = effects[key]
        m = measure(e)
        s = big / e["button"]
        tile = int(round(CELL * s))
        zoom = 2
        sw, sh = 150 * zoom, 104 * zoom
        w = max(pad + 8 * (tile + pad), pad + 6 * (sw + pad))
        row = Image.new("RGB", (w, head + tile + pad + sh + pad), (24, 24, 28))
        d = ImageDraw.Draw(row)
        d.text((pad, 4), "%s  (%s)   %s, %.1f s loop, on %s   icon %.2f  spill %.2f  seam %.2f  edge %.3f" % (
            e["label"], key, e["blend"], e["seconds"], e["icon"], m["icon"], m["spill"], m["seam"], m["edge"]), fill=(235, 225, 200), font=font(15))
        for i in range(8):
            cx, cy = e["centre"][0] * s, e["centre"][1] * s
            img = scene(cache, e["icon"], big, tile, tile, cx, cy)
            draw(img, e, e["frames"][i * 4], big, cx, cy)
            row.paste(to_image(img), (pad + i * (tile + pad), head))
            d.text((pad + i * (tile + pad) + 4, head + 2), "frame %d" % (i * 4), fill=(150, 150, 150), font=font(11))
        # game size, drawn at twice the pixels so it can be read in the sheet
        y0 = head + tile + pad
        looks = (("as designed", 0, 1.0, None, False), ("half a loop on", 16, 1.0, None, False), ("opacity 65 %", 8, 0.65, None, False),
                 ("over snow", 8, 1.0, None, True), ("Tint: cold blue", 8, 1.0, COLD, False), ("Tint: over snow", 24, 1.0, COLD, True))
        x = pad
        for label, fr, op, tint, bright in looks:
            cx, cy = sw / 2, sh * 0.5
            img = scene(cache, e["icon"], small * zoom, sw, sh, cx, cy, bright)
            draw(img, e, e["frames"][fr], small * zoom, cx, cy, op, tint)
            row.paste(to_image(img), (x, y0))
            d.text((x + 4, y0 + 2), label, fill=(30, 30, 30) if bright else (170, 170, 170), font=font(11))
            x += sw + pad
        rows.append(row)
    full = Image.new("RGB", (max(r.size[0] for r in rows), sum(r.size[1] for r in rows)), (24, 24, 28))
    y = 0
    for r in rows:
        full.paste(r, (0, y))
        y += r.size[1]
    full.save(out)
    print("wrote %s  %dx%d" % (out, full.size[0], full.size[1]))


def gif(effects, cache, out, fps=20, seconds=4.0, px=72, per_row=3):
    keys = list(effects)
    tw, th, label = int(px * 4.0), int(px * 2.5), 24
    cols = min(per_row, len(keys))
    rows = (len(keys) + cols - 1) // cols
    backs = {k: scene(cache, effects[k]["icon"], px, tw, th, tw / 2, th * 0.5) for k in keys}
    frames = []
    for n in range(int(fps * seconds)):
        t = n / fps
        full = Image.new("RGB", (cols * tw, rows * (th + label)), (16, 16, 19))
        d = ImageDraw.Draw(full)
        for i, k in enumerate(keys):
            e = effects[k]
            img = backs[k].copy()
            draw(img, e, e["frames"][int(t / e["seconds"] * FRAMES) % FRAMES], px, tw / 2, th * 0.5)
            x, y = (i % cols) * tw, (i // cols) * (th + label)
            full.paste(to_image(img), (x, y))
            d.text((x + 8, y + th + 3), e["label"], fill=(235, 225, 200), font=font(14))
        frames.append(full)
    # one palette for the whole film, from a strip of its frames: what does not move between two
    # frames then costs nothing in the file
    some = frames[::max(1, len(frames) // 10)]
    strip = Image.new("RGB", (some[0].width, some[0].height * len(some)))
    for i, f in enumerate(some):
        strip.paste(f, (0, i * f.height))
    palette = strip.quantize(colors=255, method=Image.MEDIANCUT, dither=Image.NONE)
    frames = [f.quantize(palette=palette, dither=Image.NONE) for f in frames]
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=int(1000 / fps), loop=0, optimize=True, disposal=1)
    print("wrote %s  %d frames" % (out, len(frames)))


# ---------------------------------------------------------------- into the addon
def bleed(rgb, a, passes=6):
    """Carries the colour of drawn pixels into the empty ones beside them, so the client's
    filtering does not pull black into an edge."""
    rgb, known = rgb.copy(), a > 0
    for _ in range(passes):
        acc, cnt = np.zeros_like(rgb), np.zeros(a.shape, dtype=np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            k = np.roll(known, (dy, dx), (0, 1))
            acc += np.roll(rgb, (dy, dx), (0, 1)) * k[..., None]
            cnt += k
        new = (~known) & (cnt > 0)
        rgb[new] = acc[new] / cnt[new][..., None]
        known = known | new
    return rgb


def pack(effects):
    media = os.path.join(ROOT, "Rageborn", "Media", "Fx")
    os.makedirs(media, exist_ok=True)
    lines = ["local ADDON, ns = ...", "",
             "-- Rageborn: the animated button effects. Written by tools/fx_sheet.py pack from the",
             "-- modules in docs/fx: do not edit by hand.",
             "--   size     the flipbook's cell against the button",
             "--   x, y     where the cell's centre sits from the button's, in button sides (y up)",
             "--   seconds  one loop",
             "--   blend    \"ADD\" drawn as light, \"BLEND\" drawn solid",
             "ns.FxList = {"]
    for key, e in effects.items():
        sheet_ = np.zeros((ROWS * CELL, COLS * CELL, 4), dtype=np.float32)
        for i, f in enumerate(e["frames"]):
            f = f.copy()
            f[..., :3] = bleed(f[..., :3], f[..., 3])
            y, x = (i // COLS) * CELL, (i % COLS) * CELL
            sheet_[y:y + CELL, x:x + CELL] = f
        px = (sheet_ * 255 + 0.5).astype(np.uint8)[..., [2, 1, 0, 3]]       # blue, green, red, alpha
        import struct
        with open(os.path.join(media, key + ".tga"), "wb") as fh:
            fh.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, COLS * CELL, ROWS * CELL, 32, 0x28) + px.tobytes())
        b = float(e["button"])
        lines.append('    { key = "%s", label = "%s", size = %.4f, x = %.4f, y = %.4f, seconds = %.2f, blend = "%s" },' % (
            key, e["label"], CELL / b, (CELL / 2 - e["centre"][0]) / b, (e["centre"][1] - CELL / 2) / b, e["seconds"], e["blend"]))
        print("packed " + key)
    for name in sorted(os.listdir(media)):      # an effect no module draws any more leaves no file behind
        if name.endswith(".tga") and name[:-4] not in effects:
            os.remove(os.path.join(media, name))
            print("removed " + name)
    lines += ["}", "ns.FxList.COLS, ns.FxList.ROWS, ns.FxList.FRAMES = %d, %d, %d" % (COLS, ROWS, FRAMES), ""]
    with open(os.path.join(ROOT, "Rageborn", "FxList.lua"), "w") as fh:
        fh.write("\n".join(lines))


if __name__ == "__main__":
    cmd, args = (sys.argv[1] if len(sys.argv) > 1 else ""), sys.argv[2:]
    if cmd == "fetch":
        fetch(args[0])
    elif cmd == "check":
        sys.exit(0 if check(load(args[0])) else 1)
    elif cmd == "sheet":
        sheet(load(args[0]), args[1], args[2], args[3:] or None)
    elif cmd == "gif":
        gif(load(args[0]), args[1], args[2], per_row=int(args[3]) if len(args) > 3 else 3)
    elif cmd == "pack":
        pack(load(",".join(args)))
    else:
        print(__doc__)
        sys.exit(2)

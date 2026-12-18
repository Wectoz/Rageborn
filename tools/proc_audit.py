#!/usr/bin/env python3
"""Measures and draws Rageborn's proc art from a spec, so the defaults can be evened out by
numbers and by eye before they go into the addon.

  python3 -I tools/proc_audit.py fetch CACHE            download the game's overlay pieces (once)
  python3 -I tools/proc_audit.py table CACHE SPEC       brightness, coverage and weight per alert
  python3 -I tools/proc_audit.py sheet CACHE SPEC OUT   each alert alone and the usual groups together
  python3 -I tools/proc_audit.py catalogue CACHE OUT    every piece there is, as drawn and greyed

The pieces are the client's own files; the copies used here come from the SpellActivationOverlay
addon's repository, or by file ID from wago.tools for the newer pieces that repository lacks,
and are never committed. SPEC is JSON (docs/procs/audit/current.json is what
the addon ships today):
  { "opacity": 0.9,                       every piece, times its own
    "alerts": { "execute": { "art": "Raging Blow", "tint": [1, 0.3, 0.2], "grey": true,
                             "size": 1.3, "side": "both", "opacity": 1, "boost": 0 }, ... },
    "groups": { "Fury": ["execute", "enrage", "goreDrinker"], ... } }
grey = desaturate before the tint (Texture:SetDesaturated), as the addon does. A tint can only
darken (the client multiplies, capped at 1): boost (0..1) lifts a dark piece by drawing it a
second time as light (additive) at that strength. Needs Pillow and numpy.
"""
import json, os, re, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RAW = "https://raw.githubusercontent.com/ennvina/SpellActivationOverlay/master/textures/"
CASC = "https://wago.tools/api/casc/%s?download"      # a file of the newest retail build, by ID
TOP = {"Blood Surge", "Serendipity", "Brain Freeze", "Impact", "GenericTop 01", "GenericTop 02", "Fury of Stormrage",
       "Lifespark", "Overpowered Missiles", "Moment of Craving"}
SIDE_X, TOP_Y = 150, 110                 # Styles.lua: where a piece sits, times nothing (spread 1)


def entries():
    src = open(os.path.join(ROOT, "Rageborn", "ArtList.lua")).read()
    return [(int(i), n) for i, n, _ in re.findall(r'\{ (\d+), "([^"]+)", "(\w+)" \}', src)]


def names():
    return [n for _, n in entries()]


def fname(name):
    return re.sub(r"[^a-z0-9]+", "_", name.lower().replace("'", "")).strip("_") + ".blp"


def fetch(cache):
    os.makedirs(cache, exist_ok=True)
    def get(url, path):
        code = subprocess.run(["curl", "-sL", "-o", path, "-w", "%{http_code}", url],
                              capture_output=True, text=True).stdout
        ok = code == "200" and open(path, "rb").read(4) == b"BLP2"
        if not ok and os.path.exists(path):
            os.remove(path)
        return ok
    for file, n in entries():
        path = os.path.join(cache, fname(n))
        if os.path.exists(path):
            continue
        ok = get(RAW + fname(n), path) or get(CASC % file, path)
        print(("got  " if ok else "none ") + n)


def have(cache):
    return [n for n in names() if os.path.exists(os.path.join(cache, fname(n)))]


def piece(cache, art, tint=(1, 1, 1), grey=False, alpha=1.0, boost=0.0):
    a = np.asarray(Image.open(os.path.join(cache, fname(art))).convert("RGBA")).astype(float) / 255
    rgb = a[..., :3]
    if grey:
        rgb = np.repeat((rgb * np.array([0.3, 0.59, 0.11])).sum(-1, keepdims=True), 3, -1)
    return np.dstack([np.clip(rgb * np.array(tint) * (1 + boost), 0, 1), a[..., 3] * alpha])


def stats(p):
    rgb, al = p[..., :3], p[..., 3]
    lum = (rgb * np.array([0.2126, 0.7152, 0.0722])).sum(-1)
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    w, seen = max(al.sum(), 1e-6), lum * al
    return {"cover": al.mean(), "lum": (lum * al).sum() / w, "sat": (sat * al).sum() / w,
            "weight": seen.mean(), "p95": float(np.percentile(seen[al > 0.05], 95)) if (al > 0.05).any() else 0.0}


def table(cache, spec):
    print("%-12s %-18s grey size  side   opac | cover  lum    sat    weight  p95   | weight*size^2" % ("alert", "art"))
    for key, a in spec["alerts"].items():
        op = spec.get("opacity", 1) * a.get("opacity", 1)
        s = stats(piece(cache, a["art"], a.get("tint", (1, 1, 1)), a.get("grey", False), op, a.get("boost", 0)))
        size = a.get("size", 1)
        print("%-12s %-18s %-4s %-5.2f %-6s %.2f | %.3f  %.3f  %.3f  %.4f  %.3f | %.4f" % (
            key, a["art"], "yes" if a.get("grey") else "no", size, a.get("side", "both"), op,
            s["cover"], s["lum"], s["sat"], s["weight"], s["p95"], s["weight"] * size * size))
    print("lum = mean brightness of the lit pixels (0..1); p95 = its bright end; weight = light on screen per area.")


def font(n):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "C:/Windows/Fonts/arialbd.ttf",
              "/System/Library/Fonts/Supplemental/Arial Bold.ttf"):
        try:
            return ImageFont.truetype(f, n)
        except OSError:
            pass
    return ImageFont.load_default()


def put(c, src, cx, cy):
    h, w = src.shape[:2]
    x, y = int(round(cx - w / 2)), int(round(cy - h / 2))
    x0, y0, x1, y1 = max(0, x), max(0, y), min(c.shape[1], x + w), min(c.shape[0], y + h)
    if x1 <= x0 or y1 <= y0:
        return
    s = src[y0 - y:y1 - y, x0 - x:x1 - x]
    a = s[..., 3:4]
    c[y0:y1, x0:x1] = c[y0:y1, x0:x1] * (1 - a) + s[..., :3] * a


def backdrop(w, h, bright):
    yy = np.linspace(0, 1, h)[:, None, None]
    top, foot = ((0.42, 0.52, 0.62), (0.50, 0.47, 0.36)) if bright else ((0.07, 0.08, 0.10), (0.16, 0.14, 0.11))
    c = np.ones((h, w, 3)) * (np.array(top) * (1 - yy) + np.array(foot) * yy)
    rng = np.random.default_rng(7)                       # a little texture, so art is not judged on a flat fill
    return np.clip(c + rng.normal(0, 0.015, (h, w, 1)), 0, 1)


def character(c, cx, cy, k):
    im = Image.new("L", (c.shape[1], c.shape[0]), 0)
    d = ImageDraw.Draw(im)
    d.ellipse([cx - 13 * k, cy - 62 * k, cx + 13 * k, cy - 36 * k], fill=255)
    d.polygon([(cx - 28 * k, cy - 34 * k), (cx + 28 * k, cy - 34 * k), (cx + 17 * k, cy + 18 * k), (cx - 17 * k, cy + 18 * k)], fill=255)
    d.rectangle([cx - 15 * k, cy + 18 * k, cx - 3 * k, cy + 62 * k], fill=255)
    d.rectangle([cx + 3 * k, cy + 18 * k, cx + 15 * k, cy + 62 * k], fill=255)
    m = np.asarray(im).astype(float)[..., None] / 255
    c[:] = c * (1 - m) + np.array([0.20, 0.16, 0.13]) * m


def draw(c, cache, spec, key, cx, cy, k):
    a = spec["alerts"][key]
    op = spec.get("opacity", 1) * a.get("opacity", 1)
    size = a.get("size", 1) * k
    p = piece(cache, a["art"], a.get("tint", (1, 1, 1)), a.get("grey", False), op, a.get("boost", 0))
    top = a["art"] in TOP

    def scaled(src):
        im = Image.fromarray((np.clip(src, 0, 1) * 255).astype("uint8"), "RGBA")
        return np.asarray(im.resize((max(1, int(src.shape[1] * size)), max(1, int(src.shape[0] * size))), Image.LANCZOS)).astype(float) / 255
    if top:
        put(c, scaled(p), cx, cy - TOP_Y * size)
        return
    side = a.get("side", "both")
    if side != "right":
        put(c, scaled(p), cx - SIDE_X * size, cy)
    if side != "left":
        put(c, scaled(p[:, ::-1]), cx + SIDE_X * size, cy)


def sheet(cache, spec, out):
    k, tw, th = 0.62, 300, 300
    tiles = [[key] for key in spec["alerts"]] + [v for v in spec.get("groups", {}).values()]
    labels = list(spec["alerts"]) + list(spec.get("groups", {}))
    cols = 5
    rows = (len(tiles) + cols - 1) // cols
    img = Image.new("RGB", (cols * tw, rows * th * 2 + 30), (12, 12, 12))
    d = ImageDraw.Draw(img)
    for bright in (0, 1):
        for i, keys in enumerate(tiles):
            c = backdrop(tw - 6, th - 6, bright)
            character(c, (tw - 6) / 2, (th - 6) / 2 + 20, k)
            for key in keys:
                draw(c, cache, spec, key, (tw - 6) / 2, (th - 6) / 2 + 20, k)
            x, y = (i % cols) * tw + 3, (i // cols) * th + 3 + bright * (rows * th + 30)
            img.paste(Image.fromarray((np.clip(c, 0, 1) * 255).astype("uint8")), (x, y))
            d.text((x + 8, y + 6), labels[i], font=font(15), fill=(240, 240, 240), stroke_width=2, stroke_fill=(0, 0, 0))
    d.text((8, rows * th + 6), "above: a dark place    below: a bright place", font=font(14), fill=(200, 200, 200))
    img.save(out)
    print("wrote", out)


def catalogue(cache, out):
    arts = have(cache)
    cols, tw, th = 9, 150, 170
    rows = (len(arts) + cols - 1) // cols
    img = Image.new("RGB", (cols * tw, rows * th), (12, 12, 12))
    d = ImageDraw.Draw(img)
    for i, art in enumerate(arts):
        c = backdrop(tw - 4, th - 4, 0)
        for j, grey in enumerate((False, True)):
            p = piece(cache, art, grey=grey)
            f = min(66 / p.shape[1], 128 / p.shape[0])
            im = Image.fromarray((np.clip(p, 0, 1) * 255).astype("uint8"), "RGBA").resize((int(p.shape[1] * f), int(p.shape[0] * f)), Image.LANCZOS)
            put(c, np.asarray(im).astype(float) / 255, 38 + j * 72, 92)
        x, y = (i % cols) * tw + 2, (i // cols) * th + 2
        img.paste(Image.fromarray((np.clip(c, 0, 1) * 255).astype("uint8")), (x, y))
        s = stats(piece(cache, art))
        d.text((x + 4, y + 3), art, font=font(11), fill=(240, 240, 240), stroke_width=1, stroke_fill=(0, 0, 0))
        d.text((x + 4, y + 17), "lum %.2f cover %.2f" % (s["lum"], s["cover"]), font=font(10), fill=(190, 190, 190))
    img.save(out)
    print("wrote", out)


if __name__ == "__main__":
    cmd, cache = sys.argv[1], sys.argv[2]
    if cmd == "fetch":
        fetch(cache)
    elif cmd == "catalogue":
        catalogue(cache, sys.argv[3])
    else:
        spec = json.load(open(sys.argv[3]))
        if cmd == "table":
            table(cache, spec)
        else:
            sheet(cache, spec, sys.argv[4])

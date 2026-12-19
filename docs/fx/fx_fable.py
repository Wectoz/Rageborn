"""Fable's set of animated button effects for Rageborn, drawn in code (see tools/fx_sheet.py
for the form and docs/fx/astra-brief.md for what an effect must do). Numpy and Pillow only,
seeded: every run gives the same frames.

Everything is drawn at twice the cell's size and scaled down. Every motion is built from
things that come round after one loop: noise that wraps, scrolled by a whole number of its
periods; particles and strikes whose life is a whole fraction of the loop.
"""
import numpy as np
from PIL import Image, ImageDraw

CELL, SS = 128, 2
N = CELL * SS
Y, X = (np.mgrid[0:N, 0:N].astype(np.float32) + 0.5) / SS       # cell pixels
TAU = 2 * np.pi


# ---------------------------------------------------------------- helpers
def smooth(lo, hi, v):
    t = np.clip((v - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def sd_box(cx, cy, half, r=5.0, x=None, y=None):
    """Signed distance to a square with rounded corners (negative inside)."""
    x, y = X if x is None else x, Y if y is None else y
    qx, qy = np.abs(x - cx) - half + r, np.abs(y - cy) - half + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


class Noise:
    """Smooth noise 0..1 that wraps: its lattice is nx by ny cells and repeats after that."""

    def __init__(self, seed, nx, ny):
        self.g = np.random.default_rng(seed).random((ny, nx)).astype(np.float32)
        self.nx, self.ny = nx, ny

    def __call__(self, u, v):
        u0, v0 = np.floor(u), np.floor(v)
        fu, fv = u - u0, v - v0
        fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv)
        i0, j0 = u0.astype(np.int64) % self.nx, v0.astype(np.int64) % self.ny
        i1, j1 = (i0 + 1) % self.nx, (j0 + 1) % self.ny
        g = self.g
        return (g[j0, i0] * (1 - fu) + g[j0, i1] * fu) * (1 - fv) + (g[j1, i0] * (1 - fu) + g[j1, i1] * fu) * fv


def ramp(v, stops):
    """Colour for v in 0..1 from a list of (at, (r, g, b))."""
    out = np.zeros(v.shape + (3,), dtype=np.float32)
    at = [s[0] for s in stops]
    for c in range(3):
        out[..., c] = np.interp(v, at, [s[1][c] for s in stops])
    return out


def window(margin=7.0):
    """1 in the cell, falling to 0 before its edge: nothing reaches the outer pixels."""
    d = np.minimum(np.minimum(X, CELL - X), np.minimum(Y, CELL - Y))
    return smooth(2.5, margin, d)


def down(rgb, a):
    """Premultiplied average over each SS x SS block, back to straight colour."""
    pm = (rgb * a[..., None]).reshape(CELL, SS, CELL, SS, 3).mean((1, 3))
    al = a.reshape(CELL, SS, CELL, SS).mean((1, 3))
    out = np.zeros((CELL, CELL, 4), dtype=np.float32)
    out[..., :3] = np.where(al[..., None] > 1e-5, pm / np.maximum(al[..., None], 1e-5), 0)
    out[..., 3] = al
    return np.clip(out, 0, 1)


def blur(a, radius):
    """Gaussian blur of one channel, radius in cell pixels."""
    sigma = radius * SS
    half = max(1, int(sigma * 3 + 0.5))
    k = np.exp(-(np.arange(-half, half + 1) / sigma) ** 2 / 2).astype(np.float32)
    k /= k.sum()
    for axis in (0, 1):
        pad = [(half, half) if ax == axis else (0, 0) for ax in (0, 1)]
        p = np.pad(a, pad, mode="edge")
        a = sum(k[j] * (p[j:j + a.shape[0]] if axis == 0 else p[:, j:j + a.shape[1]]) for j in range(2 * half + 1))
    return a.astype(np.float32)


def canvas():
    im = Image.new("F", (N, N), 0.0)
    return im, ImageDraw.Draw(im)


def over(rgb, a, rgb2, a2):
    """Layer 2 over layer 1, both straight."""
    out_a = a2 + a * (1 - a2)
    out = (rgb2 * a2[..., None] + rgb * (a * (1 - a2))[..., None]) / np.maximum(out_a[..., None], 1e-5)
    return out, out_a


def smear_up(src, length, steps):
    """Carries src upwards, fading over `length` cell pixels: the body flames rise in."""
    out = src.copy()
    for k in range(1, steps * SS + 1):
        shifted = np.zeros_like(src)
        shifted[:-k] = src[k:]
        out = np.maximum(out, shifted * np.exp(-(k / SS) / length))
    return out


WIN = window()

# ---------------------------------------------------------------- flames: the button is on fire
FIRE = [(0.0, (0.50, 0.03, 0.0)), (0.30, (0.92, 0.20, 0.02)), (0.55, (1.0, 0.52, 0.06)),
        (0.80, (1.0, 0.84, 0.36)), (1.0, (1.0, 0.97, 0.78))]


def flames(n):
    cx, cy, half = 64.0, 80.0, 36.0
    top_y = cy - half
    sd = sd_box(cx, cy, half)
    out_only = smooth(-1.5, 1.0, sd)                              # the rim and what is outside it
    top = np.exp(-(sd / 3.4) ** 2) * smooth(top_y + 10, top_y + 2, Y)
    side = np.exp(-(np.maximum(sd, -1.5) / 4.6) ** 2) * out_only * smooth(top_y + 2, top_y + 12, Y) * smooth(cy + half + 4, cy + half - 8, Y)
    foot = np.exp(-(sd / 2.8) ** 2) * smooth(cy + half - 10, cy + half - 2, Y)
    # how far the fire reaches: high over the top edge, a little up the sides, licking over the icon's foot
    body = np.maximum(np.maximum(smear_up(top, 21.0, 56), smear_up(side, 11.0, 36) * 0.95), smear_up(foot, 7.0, 24) * 0.85)
    body *= smooth(top_y - 40, top_y - 24, Y)                      # nothing up at the cell's top
    big, fine, sway = Noise(11, 8, 8), Noise(12, 16, 16), Noise(13, 6, 4)
    # the rim burns brightest where the flames stand on it, and only smoulders at the foot
    rim = np.exp(-(sd / 1.6) ** 2) * (0.45 + 0.55 * smooth(cy + half - 4, top_y + 6, Y))
    rng = np.random.default_rng(14)
    sparks = [(rng.uniform(cx - half + 4, cx + half - 4), rng.random(), rng.uniform(-7, 7), rng.uniform(22, 34), rng.integers(1, 3)) for _ in range(9)]
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        # tongues: noise stretched upwards, rising one whole period (the fine one two) a loop
        wx = X + (sway(X / 22 + 0.3, Y / 30 + t * 4) - 0.5) * 12 * smooth(cy, top_y - 20, Y)
        a_big = big(wx / 9.0, Y / 20 + t * 8)
        a_fine = fine(wx / 4.5, Y / 10 + t * 16)
        turb = 0.66 * a_big + 0.34 * a_fine
        heat = body * (0.18 + 1.75 * turb ** 1.25)
        heat = np.maximum(heat, rim * (0.55 + 0.35 * fine(X / 5 + t * 16, Y / 5)))          # the rim itself glows
        alpha = smooth(0.26, 0.60, heat)
        level = np.clip((heat - 0.24) / 1.05, 0, 1)
        for sx, phase, drift, rise, per in sparks:                                          # embers leaving the top
            life = (t * per + phase) % 1.0
            px, py = sx + drift * life + 2.5 * np.sin(TAU * (life * 2 + phase)), top_y - 4 - rise * life
            d2 = (X - px) ** 2 + (Y - py) ** 2
            s = np.exp(-d2 / 1.5) * smooth(0, 0.08, life) * smooth(1.0, 0.55, life)
            alpha = np.maximum(alpha, s)
            level = np.maximum(level, s * 0.8)
        frames[i] = down(ramp(level, FIRE), alpha * WIN)
    return frames


# ---------------------------------------------------------------- embers: a smouldering rim
def embers(n):
    cx, cy, half = 64.0, 70.0, 36.0
    sd = sd_box(cx, cy, half)
    crawl, crack = Noise(21, 12, 12), Noise(22, 32, 32)
    rng = np.random.default_rng(23)
    motes = [(rng.uniform(0, 1), rng.random(), rng.uniform(-6, 6), rng.uniform(14, 30), rng.uniform(1.2, 2.4)) for _ in range(22)]
    ang = np.arctan2(Y - cy, X - cx)
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        # heat travels round the rim once a loop, the cracks in it stand still
        wave = crawl((ang / TAU + 0.5) * 12 + t * 12 * 0 + 6 * np.sin(TAU * t) * 0, sd / 7 + t * 12)
        glow_w = 2.2 + 1.6 * wave
        coal = np.exp(-(sd / glow_w) ** 2) * (0.25 + 0.95 * wave ** 1.5) * (0.45 + 0.85 * crack(X / 3.0, Y / 3.0))
        halo = np.exp(-(np.maximum(sd, 0) / 6.0) ** 2) * smooth(-2, 1, sd) * (0.10 + 0.20 * wave)
        level = np.clip(coal * 0.78, 0, 1)
        alpha = np.clip(np.maximum(smooth(0.12, 0.7, coal), halo), 0, 1)
        level = np.maximum(level, halo * 0.9)
        for u, phase, drift, rise, size in motes:
            life = (t + phase) % 1.0
            px = cx - half + u * 2 * half + drift * life + 3 * np.sin(TAU * (life * 1.5 + phase * 3))
            py = cy - half - 1 - rise * life ** 0.8
            s = np.exp(-((X - px) ** 2 + (Y - py) ** 2) / (size * (1.2 - 0.6 * life))) * smooth(0, 0.1, life) * smooth(1.0, 0.45, life)
            alpha = np.maximum(alpha, s)
            level = np.maximum(level, s * (0.95 - 0.5 * life))
        frames[i] = down(ramp(level, FIRE), alpha * WIN)
    return frames


# ---------------------------------------------------------------- storm: lightning round the rim
def perimeter(cx, cy, half, r, u):
    """The point at share u (0..1, clockwise from the top left corner's end) of the rounded square's outline, and its outward normal."""
    straight, arc = 2 * (half - r), TAU / 4 * r
    total = 4 * (straight + arc)
    d = (u % 1.0) * total
    corners = [(cx + half - r, cy - half + r, -TAU / 4), (cx + half - r, cy + half - r, 0.0),
               (cx - half + r, cy + half - r, TAU / 4), (cx - half + r, cy - half + r, TAU / 2)]
    starts = [(cx - half + r, cy - half, 1, 0), (cx + half, cy - half + r, 0, 1), (cx + half - r, cy + half, -1, 0), (cx - half, cy + half - r, 0, -1)]
    for k in range(4):
        sx, sy, dx, dy = starts[k]
        if d <= straight:
            return sx + dx * d, sy + dy * d, dy, -dx
        d -= straight
        if d <= arc:
            ccx, ccy, a0 = corners[k]
            a = a0 + d / r
            return ccx + r * np.cos(a), ccy + r * np.sin(a), np.cos(a), np.sin(a)
        d -= arc
    return starts[0][0], starts[0][1], 0, -1


def storm(n):
    cx, cy, half = 64.0, 64.0, 36.0
    sd = sd_box(cx, cy, half)
    rng = np.random.default_rng(31)
    # strikes: each lives a few frames and comes back every loop; bolts crawl along the rim
    strikes = []
    for s in range(11):
        start, span = (s * 0.37 + rng.uniform(0, 0.1)) % 1.0, rng.uniform(0.22, 0.40)
        born, life = s / 11 + rng.uniform(-0.02, 0.02), rng.uniform(0.24, 0.34)
        pts = int(span * 64)
        jit = rng.normal(0, 1, pts + 1)
        jit = np.convolve(jit, [0.25, 0.5, 0.25], mode="same") * 3.6
        forks = [(int(rng.integers(2, pts - 2)), rng.uniform(8, 15), rng.uniform(-0.9, 0.9)) for _ in range(int(rng.integers(2, 4)))]
        strikes.append((start, span, born % 1.0, life, pts, jit, forks, rng.integers(0, 10 ** 6)))
    hum = Noise(32, 16, 4)
    ang = np.arctan2(Y - cy, X - cx)
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        core_im, core = canvas()
        for start, span, born, life, pts, jit, forks, seed in strikes:
            age = ((t - born) % 1.0) / life
            if age >= 1.0:
                continue
            power = (1.0 if age < 0.25 else 0.45 + 0.4 * (int(age * 8) % 2)) * (1 - age * 0.5)       # a strike flickers as it dies
            wob = np.random.default_rng(seed + int(age * 4)).normal(0, 0.6, pts + 1)
            line = []
            for k in range(pts + 1):
                px, py, nx, ny = perimeter(cx, cy, half + 1.5, 6.0, start + span * k / pts)
                off = (jit[k] + wob[k]) * max(0.0, np.sin(np.pi * k / pts)) ** 0.5 + 1.0
                line.append(((px + nx * off) * SS, (py + ny * off) * SS))
            core.line(line, fill=power, width=int(2.0 * SS), joint="curve")
            for at, reach, lean in forks:                                                              # a fork out into the air
                px, py, nx, ny = perimeter(cx, cy, half + 1.5, 6.0, start + span * at / pts)
                bx, by = line[at][0] / SS, line[at][1] / SS
                f_rng = np.random.default_rng(seed + at)
                fork = [(bx * SS, by * SS)]
                for step in range(1, 4):
                    bx += nx * reach / 3 + (-ny) * lean * reach / 3 + f_rng.normal(0, 1.0)
                    by += ny * reach / 3 + nx * lean * reach / 3 + f_rng.normal(0, 1.0)
                    fork.append((bx * SS, by * SS))
                core.line(fork, fill=power * 0.8, width=int(1.3 * SS))
        core_a = np.asarray(core_im, dtype=np.float32)
        core_a = np.clip(blur(core_a, 0.45) * 1.25, 0, 1)
        glow = np.clip(blur(core_a, 3.0) * 3.2, 0, 1)
        # the rim hums: a thin charged line whose brightness runs round it
        rim = np.exp(-((sd - 0.8) / 1.7) ** 2) * (0.34 + 0.40 * hum((ang / TAU + 0.5) * 16 + t * 16, t * 4))
        level = np.clip(core_a * 1.0 + glow * 0.55 + rim * 0.7, 0, 1)
        alpha = np.clip(np.maximum(np.maximum(core_a, glow * 0.8), rim), 0, 1)
        col = ramp(level, [(0.0, (0.10, 0.25, 0.85)), (0.35, (0.25, 0.55, 1.0)), (0.7, (0.62, 0.86, 1.0)), (1.0, (1.0, 1.0, 1.0))])
        frames[i] = down(col, alpha * WIN)
    return frames


# ---------------------------------------------------------------- blood: it runs down the button
def blood(n):
    cx, cy, half = 64.0, 56.0, 36.0
    top, bottom = cy - half, cy + half
    rng = np.random.default_rng(41)
    # drips: (x, phase, width, how far it runs, how many times a loop)
    xs = [cx - half + 7, cx - half + 21, cx - 3, cx + 13, cx + half - 9, cx + half - 22]
    drips = [(x + rng.uniform(-2, 2), rng.random(), rng.uniform(2.0, 3.1), rng.uniform(half * 1.0, half * 2.0 + 16), 1) for x in xs]
    drips[2] = (drips[2][0], drips[2][1], 3.3, half * 2.0 + 20, 1)                       # one long one, off the bottom
    well = Noise(42, 9, 3)
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    DARK, MID, LIT = np.array([0.30, 0.0, 0.01], np.float32), np.array([0.62, 0.02, 0.03], np.float32), np.array([1.0, 0.62, 0.58], np.float32)
    for i in range(n):
        t = i / n
        # blood wells along the top edge: a band whose lower edge hangs in scallops
        hang = 3.2 + 2.6 * well(X / 8.0, t * 3) + 1.2 * np.sin(TAU * (X / 17 + t))
        depth = Y - (top - 2.0)
        band = smooth(-0.8, 0.6, depth) * smooth(hang + 0.8, hang - 0.8, depth) * smooth(half + 2.5, half + 0.5, np.abs(X - cx))
        thick = band * np.clip(1 - depth / np.maximum(hang, 1) * 0.5, 0, 1)
        alpha, height = band.copy(), thick.copy()
        for x, phase, w, run, per in drips:
            life = (t * per + phase) % 1.0
            # it gathers, runs, slows, and thins away
            go = smooth(0.08, 0.80, life) ** 1.35
            head_y = top + 3 + run * go
            fade = smooth(1.0, 0.86, life) * smooth(0.0, 0.06, life)
            wob = 0.8 * np.sin(Y / 9.0 + phase * 20)
            dx = np.abs(X - (x + wob))
            trail_w = w * (0.42 + 0.25 * smooth(top, head_y, Y))                          # thin behind, fat at the head
            trail = smooth(trail_w + 0.7, trail_w - 0.5, dx) * smooth(top - 1, top + 2, Y) * smooth(head_y + 0.5, head_y - 1.5, Y)
            head = smooth(w + 1.1, w - 0.3, np.hypot(X - (x + wob), (Y - head_y) * 0.78))
            shape = np.maximum(trail * 0.92, head) * fade
            bump = np.maximum(trail * 0.5, head * np.clip(1 - np.hypot(X - (x + wob), Y - head_y) / (w + 1), 0, 1)) * fade
            alpha, height = np.maximum(alpha, shape), np.maximum(height, bump)
        # lit from the top left: a wet highlight where the surface turns up
        gy, gx = np.gradient(blur(height, 0.5))
        shine = np.clip((-gx - gy) * SS * 2.6, 0, 1) ** 1.6
        col = DARK + (MID - DARK) * np.clip(height * 1.6, 0, 1)[..., None]
        col = col + (LIT - col) * (shine * 0.85)[..., None]
        frames[i] = down(col, np.clip(alpha * 0.96, 0, 1) * WIN)
    return frames


# ---------------------------------------------------------------- war cry: a shout bursts out
def warcry(n):
    cx, cy, half = 64.0, 64.0, 31.0
    sd = sd_box(cx, cy, half, 6.0)
    ang = np.arctan2(Y - cy, X - cx)
    turn = (ang / TAU + 0.5)
    # the burst reaches far above, below and from the corners, and stays short at the sides,
    # where the neighbouring buttons are
    reach_by = 1.0 - 0.42 * np.abs(np.cos(ang)) ** 2
    rays = [Noise(51 + k, 90, 1) for k in range(3)]                # which directions carry a ray: thin, many, uneven
    longs = [Noise(61 + k, 30, 1) for k in range(3)]               # and how far each of them flies
    outside = smooth(-0.5, 1.5, sd)
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        level = np.zeros((N, N), dtype=np.float32)
        beat = 0.0
        for k in range(3):                                           # three shouts a loop, each with its own rays
            p = (t + k / 3) % 1.0
            far = reach_by * (0.5 + 0.5 * longs[k](turn * 30 + k * 3.1, 0 * turn))
            head = 2.0 + 27.0 * p ** 0.7 * far
            length = (15.0 * (1 - p) ** 0.6 + 3.0) * far
            ray = smooth(0.58, 0.68, rays[k](turn * 90 + k * 7.3, 0 * turn))
            # a streak: sharp and bright at its head, thinning out behind
            streak = smooth(head - length, head - 0.5, sd) ** 0.9 * smooth(head + 1.0, head - 0.4, sd)
            front = np.exp(-((sd - (2.0 + 25.0 * p ** 0.7 * reach_by)) / 1.0) ** 2) * 0.16      # a faint shock front behind the rays
            power = (1 - p) ** 0.8 * smooth(0.0, 0.07, p)
            level = np.maximum(level, np.maximum(streak * ray, front) * power * outside)
            beat = max(beat, (1 - p) ** 3 * smooth(0.0, 0.07, p))       # flares over two frames, not in one
        # the rim flares with each shout
        rim = np.exp(-((sd - 0.5) / (1.3 + 1.0 * beat)) ** 2) * (0.42 + 0.5 * beat)
        level = np.clip(np.maximum(level, rim), 0, 1)
        col = ramp(level, [(0.0, (0.80, 0.22, 0.03)), (0.45, (1.0, 0.55, 0.12)), (0.8, (1.0, 0.84, 0.48)), (1.0, (1.0, 0.97, 0.85))])
        frames[i] = down(col, smooth(0.03, 0.7, level) * WIN)
    return frames


# ---------------------------------------------------------------- steel: an edge catches the light
def steel(n):
    cx, cy, half = 64.0, 64.0, 36.0
    sd = sd_box(cx, cy, half, 4.0)
    # a bevelled steel frame round the button: outer edge dark, a bright ridge, an inner edge
    frame = smooth(-3.2, -2.2, sd) * smooth(2.4, 1.4, sd)
    ridge = np.exp(-((sd + 0.5) / 0.9) ** 2)
    grain = Noise(61, 64, 64)(X / 1.2, Y / 5.0) * 0.16
    diag = (X - cx) * 0.7071 + (Y - cy) * 0.7071                  # along the sweep, top left to bottom right
    rng = np.random.default_rng(62)
    sparks = [(rng.uniform(-0.5, 0.9), rng.uniform(-2.2, -0.6), rng.uniform(0.03, 0.12)) for _ in range(7)]      # from the top right corner
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    # (when the band is half way, the corner it flares at, which way it travels)
    passes = [(0.22, (cx + half - 3.0, cy - half + 3.0), 1), (0.72, (cx - half + 3.0, cy + half - 3.0), -1)]
    for i in range(n):
        t = i / n
        band = np.zeros((N, N), dtype=np.float32)
        for mid, _, way in passes:
            go = smooth(mid - 0.20, mid + 0.20, t)
            band = np.maximum(band, np.exp(-((diag - way * (-75 + 150 * go)) / 7.0) ** 2) * smooth(mid - 0.20, mid - 0.14, t) * smooth(mid + 0.20, mid + 0.12, t))
        shade = 0.30 + 0.16 * (-(X - cx) - (Y - cy)) / (2 * half) + grain                  # lit from the top left
        metal = np.clip(shade + ridge * 0.22 + band * 0.9, 0, 1)
        col = ramp(metal, [(0.0, (0.16, 0.18, 0.22)), (0.45, (0.50, 0.55, 0.62)), (0.8, (0.86, 0.9, 0.95)), (1.0, (1.0, 1.0, 1.0))])
        alpha = frame * 0.94
        # a faint sheen crosses the icon with the band
        sheen = band * smooth(0.5, -3.0, sd) * 0.22
        col, alpha = over(col, alpha, np.ones_like(col), sheen)
        for mid, (kx, ky), way in passes:
            # the four-pointed glint at the corner as the band passes it
            hit = np.exp(-((t - mid) / 0.075) ** 2)
            dx, dy = X - kx, Y - ky
            star = np.maximum(np.exp(-(np.abs(dx) / (1.0 + 13.0 * hit)) - (np.abs(dy) / 0.8) ** 2), np.exp(-(np.abs(dy) / (1.0 + 13.0 * hit)) - (np.abs(dx) / 0.8) ** 2))
            star = np.clip(star * 1.3 + np.exp(-(dx * dx + dy * dy) / (3 + 16 * hit)) * 0.9, 0, 1) * hit
            col, alpha = over(col, alpha, np.ones_like(col) * np.array([1.0, 0.98, 0.92], np.float32), star)
            if way < 0:
                continue
            for vx, vy, late in sparks:                             # sparks struck off the top corner, falling
                life = (t - mid + 0.04 - late) / 0.38
                if 0 < life < 1:
                    px, py = kx + vx * 26 * life, ky + vy * 12 * life + 30 * life * life
                    tail = np.exp(-((X - px) ** 2 + (Y - py) ** 2) / 1.1) * (1 - life) ** 0.7
                    col, alpha = over(col, alpha, np.ones_like(col) * np.array([1.0, 0.82, 0.45], np.float32), np.clip(tail * 1.2, 0, 1))
        frames[i] = down(col, np.clip(alpha, 0, 1) * WIN)
    return frames


# ---------------------------------------------------------------- slash: two cuts cross the button
def crescent(ax, ay, bx, by, bulge, thick, u0, u1):
    """A blade's sweep from A towards B, bowed by `bulge`, thickest in the middle and drawn
    from share u0 to u1 of its way: the polygon between an outer and an inner arc."""
    us = np.linspace(u0, u1, 28)
    dx, dy = bx - ax, by - ay
    length = np.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    outer, inner = [], []
    for u in us:
        bow = np.sin(np.pi * u)
        px, py = ax + dx * u + nx * bulge * bow, ay + dy * u + ny * bulge * bow
        w = thick * bow ** 0.8 * 0.5 + 0.15
        outer.append(((px + nx * w) * SS, (py + ny * w) * SS))
        inner.append(((px - nx * w) * SS, (py - ny * w) * SS))
    return outer + inner[::-1]


def slash(n):
    cx, cy, half = 64.0, 64.0, 36.0
    sd = sd_box(cx, cy, half)
    reach = half + 13.0
    # (when it lands, from, to, which way it bows)
    cuts = [(0.06, (cx + reach, cy - reach * 0.86), (cx - reach, cy + reach * 0.86), 7.0),
            (0.30, (cx - reach, cy - reach * 0.86), (cx + reach, cy + reach * 0.86), -7.0)]
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        core = np.zeros((N, N), dtype=np.float32)
        glow = np.zeros((N, N), dtype=np.float32)
        flash = 0.0
        for at, (ax, ay), (bx, by), bulge in cuts:
            age = (t - at) % 1.0
            if age > 0.42:
                continue
            head = smooth(0.0, 0.085, age)                           # the cut is made in three frames
            tail = smooth(0.06, 0.36, age) * 0.92                    # and closes behind the blade
            power = 1.0 - smooth(0.10, 0.40, age)
            im, d = canvas()
            d.polygon(crescent(ax, ay, bx, by, bulge, 6.4, tail, max(head, tail + 0.04)), fill=1.0)
            blade = np.asarray(im, dtype=np.float32)
            core = np.maximum(core, blur(blade, 0.35) * power)
            glow = np.maximum(glow, np.clip(blur(blade, 2.8) * 2.3, 0, 1) * power)
            flash = max(flash, power * (1 - smooth(0.0, 0.3, age)))
        rim = np.exp(-((sd - 0.5) / (1.5 + 1.1 * flash)) ** 2) * (0.42 + 0.5 * flash)
        level = np.clip(core + glow * 0.5 + rim * 0.75, 0, 1)
        alpha = np.clip(np.maximum(np.maximum(core, glow * 0.85), rim), 0, 1)
        col = ramp(level, [(0.0, (0.75, 0.10, 0.05)), (0.35, (1.0, 0.42, 0.16)), (0.7, (1.0, 0.86, 0.66)), (1.0, (1.0, 1.0, 1.0))])
        frames[i] = down(col, alpha * WIN)
    return frames


EFFECTS = {
    "flames": {"label": "Flames", "icon": "execute", "button": 72, "centre": (64, 80), "seconds": 1.6, "blend": "ADD", "frames": flames},
    "embers": {"label": "Embers", "icon": "heroicStrike", "button": 72, "centre": (64, 70), "seconds": 2.4, "blend": "ADD", "frames": embers},
    "storm": {"label": "Storm", "icon": "thunderClap", "button": 72, "centre": (64, 64), "seconds": 1.4, "blend": "ADD", "frames": storm},
    "blood": {"label": "Blood", "icon": "victoryRush", "button": 72, "centre": (64, 56), "seconds": 3.2, "blend": "BLEND", "frames": blood},
    "warcry": {"label": "War cry", "icon": "battleShout", "button": 62, "centre": (64, 64), "seconds": 1.8, "blend": "ADD", "frames": warcry},
    "steel": {"label": "Steel", "icon": "revenge", "button": 72, "centre": (64, 64), "seconds": 2.6, "blend": "BLEND", "frames": steel},
    "slash": {"label": "Slash", "icon": "overpower", "button": 72, "centre": (64, 64), "seconds": 1.5, "blend": "ADD", "frames": slash},
}

"""Fable's set of animated button effects for Rageborn, drawn in code (see tools/fx_sheet.py
for the form and docs/fx/astra-brief.md for what an effect must do). Numpy and Pillow only,
seeded: every run gives the same frames.

Everything is drawn at twice the cell's size and scaled down. Every motion is built from
things that come round after one loop: noise that wraps, scrolled by a whole number of its
periods; particles and strikes whose life is a whole fraction of the loop.

Redrawn after ASTRA's review of the first version (2026-12-19): the fire is lower and stands in
a few tongues (Blaze, since Flames is ASTRA's), Embers is a charred rim with coals instead of a
second fire, Storm's forks are thick enough to see, Blood runs in three lengths and its bulb
pinches off, War cry is wedges and pressure fronts instead of a sunburst, Slash's second cut is
steeper and both leave a glowing wound. The steel frame is gone: ASTRA's Steel Guard does it better.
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

# ---------------------------------------------------------------- blaze: the button is on fire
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
    # how far the fire reaches: over the top edge, a little up the sides, licking over the icon's foot.
    # It stays low enough to leave the button of the bar above alone: a few tongues of uneven
    # height, the tallest some 20 pixels, that lean and curl as they rise.
    top_fire, low_fire = smear_up(top, 15.5, 44), np.maximum(smear_up(side, 9.0, 30) * 0.95, smear_up(foot, 7.0, 24) * 0.85)
    big, fine, sway, tongue = Noise(11, 8, 8), Noise(12, 16, 16), Noise(13, 6, 4), Noise(15, 7, 4)
    # the rim burns brightest where the flames stand on it, and only smoulders at the foot
    rim = np.exp(-(sd / 1.6) ** 2) * (0.45 + 0.55 * smooth(cy + half - 4, top_y + 6, Y))
    rng = np.random.default_rng(14)
    sparks = [(rng.uniform(cx - half + 4, cx + half - 4), rng.random(), rng.uniform(-7, 7), rng.uniform(14, 23), rng.integers(1, 3)) for _ in range(8)]
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        # tongues: noise stretched upwards, rising one whole period (the fine one two) a loop
        wx = X + (sway(X / 22 + 0.3, Y / 30 + t * 4) - 0.5) * 15 * smooth(cy, top_y - 18, Y)
        # where a tongue stands and how tall it is now: three or four across the button
        tall = 7.0 + 15.0 * tongue(wx / 18.3 + 0.4, t * 4) ** 1.3
        body = np.maximum(top_fire * smooth(tall + 3.0, tall - 6.0, top_y - Y), low_fire)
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


# ---------------------------------------------------------------- embers: coals in the rim
def embers(n):
    """Not a fire: the rim is charred and a handful of coals glow in it. Heat passes from coal
    to coal round the button once a loop, and each coal sheds a cinder as it peaks."""
    cx, cy, half = 64.0, 68.0, 36.0
    sd = sd_box(cx, cy, half)
    crack = Noise(22, 32, 32)(X / 2.6, Y / 2.6)
    # coals: (share of the way round from the top left, length along the rim, when its heat peaks).
    # The two largest sit in the lower corners, where no icon above or below is covered.
    coals = [(0.060, 9.0), (0.205, 6.5), (0.385, 13.0), (0.520, 6.0), (0.635, 13.5), (0.800, 7.0), (0.925, 8.0)]
    rng = np.random.default_rng(23)
    spots = []
    for u, length in coals:
        px, py, nx, ny = perimeter(cx, cy, half, 5.0, u)
        along = np.abs((X - px) * -ny + (Y - py) * nx)             # distance along the rim from the coal's middle
        across = (X - px) * nx + (Y - py) * ny
        shape = np.exp(-(along / length) ** 2.6) * np.exp(-((across + 0.4) / 3.1) ** 2)
        spots.append((u, px, py, nx, ny, shape))
    # cinders: one or two per coal, leaving as it peaks and rising 8 to 16 pixels
    cinders = []
    for k in (0, 1, 2, 2, 3, 4, 4, 5, 6):
        u, px, py, nx, ny, _ = spots[k]
        cinders.append((px + rng.uniform(-3, 3), py + rng.uniform(-1, 1), u + rng.uniform(0.0, 0.10), rng.uniform(-5, 5), rng.uniform(8, 16), rng.uniform(2.5, 3.5)))
    # the charred rim: a dark, cracked band the coals sit in (drawn solid, so it shows on any bar)
    band = smooth(-2.6, -1.4, sd) * smooth(3.0, 1.8, sd)
    veins = smooth(0.62, 0.80, Noise(24, 40, 40)(X / 2.1 + 0.5, Y / 2.1))        # hairline cracks that light up near a hot coal
    soot = np.array([0.07, 0.035, 0.03], np.float32) + 0.05 * crack[..., None] * np.array([1.0, 0.7, 0.6], np.float32)
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        heat = np.zeros((N, N), dtype=np.float32)
        near = np.zeros((N, N), dtype=np.float32)
        for u, px, py, nx, ny, shape in spots:
            # the heat arrives quickly and leaves slowly, and never quite goes
            since = (t - u) % 1.0
            hot = 0.34 + 0.66 * smooth(0.0, 0.10, since) * (1 - smooth(0.10, 0.62, since))
            heat = np.maximum(heat, shape * hot * (0.70 + 0.62 * crack))
            near = np.maximum(near, np.exp(-((X - px) ** 2 + (Y - py) ** 2) / 150.0) * hot)
        heat = np.maximum(heat, veins * band * near * 0.75)
        glow = near * smooth(-3.0, 0.5, sd) * np.exp(-(np.maximum(sd, 0) / 5.5) ** 2) * 0.42      # the air over a coal
        col, alpha = over(np.broadcast_to(soot, (N, N, 3)), band * 0.86, ramp(np.clip(glow * 1.6, 0, 1), FIRE), glow * (1 - band))
        col, alpha = over(col, alpha, ramp(np.clip(heat * 1.05, 0, 1), FIRE), smooth(0.10, 0.42, heat))
        for px, py, born, drift, rise, size in cinders:
            life = ((t - born) % 1.0) / 0.55
            if life >= 1.0:
                continue
            x, y = px + drift * life + 2.0 * np.sin(TAU * (life * 1.2 + born * 3)), py - 2 - rise * life ** 0.8
            r = size * (1.0 - 0.45 * life)
            s_ = np.exp(-(((X - x) ** 2 + (Y - y) ** 2) / (r * r * 0.55))) * smooth(0, 0.12, life) * smooth(1.0, 0.5, life)
            col, alpha = over(col, alpha, ramp(np.clip(s_ * (1.0 - 0.45 * life), 0, 1), FIRE), np.clip(s_ * 1.1, 0, 1))
        frames[i] = down(col, np.clip(alpha, 0, 1) * WIN)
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
        # one fork a strike, out into the air: clearly angular, as thick as a spark is seen
        forks = [(int(rng.integers(pts // 3, pts - pts // 3 + 1)), rng.uniform(9, 13), rng.choice([-1, 1]) * rng.uniform(0.5, 0.9))]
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
            core.line(line, fill=power, width=int(2.4 * SS), joint="curve")
            for at, reach, lean in forks:                                                              # a fork out into the air
                px, py, nx, ny = perimeter(cx, cy, half + 1.5, 6.0, start + span * at / pts)
                bx, by = line[at][0] / SS, line[at][1] / SS
                f_rng = np.random.default_rng(seed + at)
                fork = [(bx * SS, by * SS)]
                for step in range(1, 4):                              # out, a sharp turn, out again
                    turn = lean * (1.0 if step != 2 else -1.4)
                    bx += nx * reach / 3 + (-ny) * turn * reach / 3 + f_rng.normal(0, 0.4)
                    by += ny * reach / 3 + nx * turn * reach / 3 + f_rng.normal(0, 0.4)
                    fork.append((bx * SS, by * SS))
                core.line(fork, fill=power * 0.85, width=int(1.9 * SS + 0.5), joint="curve")
        core_a = np.asarray(core_im, dtype=np.float32)
        core_a = np.clip(blur(core_a, 0.45) * 1.25, 0, 1)
        glow = np.clip(blur(core_a, 3.0) * 3.2, 0, 1)
        # the rim hums: a thin charged line whose brightness runs round it
        rim = np.exp(-((sd - 0.8) / 1.7) ** 2) * (0.27 + 0.32 * hum((ang / TAU + 0.5) * 16 + t * 16, t * 4))
        level = np.clip(core_a * 1.0 + glow * 0.55 + rim * 0.7, 0, 1)
        alpha = np.clip(np.maximum(np.maximum(core_a, glow * 0.8), rim), 0, 1)
        col = ramp(level, [(0.0, (0.10, 0.25, 0.85)), (0.35, (0.25, 0.55, 1.0)), (0.7, (0.62, 0.86, 1.0)), (1.0, (1.0, 1.0, 1.0))])
        frames[i] = down(col, alpha * WIN)
    return frames


# ---------------------------------------------------------------- blood: it runs down the button
def blood(n):
    """Blood wells along the top edge and hangs there in scallops. Three runs leave it, each its
    own length, the longest down the left third; at its end a run's bulb stretches, pinches off
    and falls. Two beads only swell at the lip."""
    cx, cy, half = 64.0, 54.0, 36.0
    top = cy - half
    # runs: (x, when it starts, width, how far it runs)
    runs = [(cx - half + 13.0, 0.00, 3.8, 68.0), (cx + 7.0, 0.38, 3.3, 43.0), (cx + half - 11.0, 0.71, 3.0, 26.0)]
    beads = [(cx - 12.0, 0.20, 2.9), (cx + half - 26.0, 0.64, 2.5)]
    well = Noise(42, 9, 3)
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    DARK, MID, LIT = np.array([0.30, 0.0, 0.01], np.float32), np.array([0.62, 0.02, 0.03], np.float32), np.array([1.0, 0.62, 0.58], np.float32)
    for i in range(n):
        t = i / n
        # the lip: a band whose lower edge hangs in scallops
        hang = 3.2 + 2.6 * well(X / 8.0, t * 3) + 1.2 * np.sin(TAU * (X / 17 + t))
        depth = Y - (top - 2.0)
        band = smooth(-0.8, 0.6, depth) * smooth(hang + 0.8, hang - 0.8, depth) * smooth(half + 2.5, half + 0.5, np.abs(X - cx))
        thick = band * np.clip(1 - depth / np.maximum(hang, 1) * 0.5, 0, 1)
        alpha, height = band.copy(), thick.copy()
        for x, phase, w in beads:                                     # a bead swells, hangs lower, and is drawn back
            swell = 0.5 + 0.5 * np.sin(TAU * (t + phase))
            r, by = w * (0.70 + 0.30 * swell), top + 4.0 + 2.6 * swell
            d = np.hypot(X - x, (Y - by) * 0.80)
            alpha = np.maximum(alpha, smooth(r + 0.9, r - 0.3, d))
            height = np.maximum(height, np.clip(1 - d / (r + 1), 0, 1))
        for x, phase, w, run in runs:
            life = (t + phase) % 1.0
            go = smooth(0.06, 0.58, life) ** 1.3                          # it gathers, runs and slows
            head_y = top + 3.0 + run * go
            neck = float(smooth(0.56, 0.67, life))                        # the bulb pinches off
            q = float(np.clip((life - 0.67) / 0.25, 0, 1))                # and falls
            wob = 0.8 * np.sin(Y / 9.0 + phase * 20)
            dx = np.abs(X - (x + wob))
            dry = float(smooth(1.0, 0.70, life))                          # the run thins away behind it
            trail_end = head_y - neck * 4.5
            # the run: widest where it leaves the lip and where it feeds the bulb
            trail_w = w * (0.46 + 0.50 * np.exp(-np.maximum(Y - top - 3.0, 0) / 4.5) + 0.26 * smooth(top, head_y, Y) * (1 - neck)) * (0.30 + 0.70 * dry)
            trail = (smooth(trail_w + 0.7, trail_w - 0.5, dx) * smooth(top - 1, top + 2, Y) * smooth(trail_end + 0.8, trail_end - 2.2, Y)
                     * float(smooth(0.0, 0.06, life)) * float(smooth(1.0, 0.88, life)))
            # the bulb: round while it runs, drawn long as it lets go, smaller and faster as it falls
            drop_y = head_y + 1.5 * neck + 12.0 * q * q
            r = w * float(smooth(0.0, 0.10, life)) * (1 - 0.22 * q)
            d = np.hypot(X - (x + wob), (Y - drop_y) * (0.78 - 0.20 * neck * (1 - q)))
            gone = 1 - float(smooth(0.55, 1.0, q))
            head = smooth(r + 1.1, r - 0.3, d) * gone
            alpha = np.maximum(alpha, np.maximum(trail * 0.92, head))
            height = np.maximum(height, np.maximum(trail * 0.5, np.clip(1 - d / (r + 1), 0, 1) * gone * (r > 0.3)))
        # lit from the top left: a wet highlight where the surface turns up
        gy, gx = np.gradient(blur(height, 0.5))
        shine = np.clip((-gx - gy) * SS * 2.6, 0, 1) ** 1.6
        col = DARK + (MID - DARK) * np.clip(height * 1.6, 0, 1)[..., None]
        col = col + (LIT - col) * (shine * 0.85)[..., None]
        frames[i] = down(col, np.clip(alpha * 0.96, 0, 1) * WIN)
    return frames


# ---------------------------------------------------------------- war cry: a shout bursts out
def warcry(n):
    """A shout and its echo. Each throws short wedges off the rim, in groups: three over the top,
    three under the foot, two at each side; and two broken pressure fronts follow them out. It
    carries some 14 pixels up and down and half that sideways, where the next buttons are, and
    between shouts only the rim is warm."""
    cx, cy, half, r = 64.0, 64.0, 31.0, 6.0
    sd = sd_box(cx, cy, half, r)
    ang = np.arctan2(Y - cy, X - cx)
    turn = ang / TAU + 0.5
    carry = 7.0 + 7.5 * np.abs(np.sin(ang)) ** 2                    # how far a shout carries, by direction
    outside = smooth(-0.5, 1.2, sd)
    # wedges: (share of the way round the rim, lean along it, how far it carries, width at its foot)
    edge = 2 * (half - r) / (4 * (2 * (half - r) + TAU / 4 * r))    # a straight side's share of the outline
    wedges = []
    for mid, far in ((edge / 2, 14.0), (0.5 + edge / 2, 14.0)):     # over the top, under the foot
        wedges += [(mid - 0.066, -0.42, far * 0.82, 6.0), (mid, 0.0, far, 7.4), (mid + 0.066, 0.42, far * 0.82, 6.0)]
    for mid, far in ((0.25 + edge / 2, 7.5), (0.75 + edge / 2, 7.5)):   # the sides
        wedges += [(mid - 0.050, -0.30, far, 5.0), (mid + 0.050, 0.30, far, 5.0)]
    # where each of the two fronts is broken: fixed gaps, different for each
    gaps = [smooth(0.30, 0.46, Noise(51 + k, 22, 1)(turn * 22 + 0.37 * k, 0 * turn)) for k in range(2)]
    # (when it starts, how long it lasts, how loud): the shout, then its echo
    shouts = [(0.0, 0.50, 1.0), (0.52, 0.40, 0.62)]
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        level = np.zeros((N, N), dtype=np.float32)
        beat = 0.0
        for start, lasts, loud in shouts:
            p = ((t - start) % 1.0) / lasts
            if p >= 1.0:
                continue
            attack = float(smooth(0.0, 0.14, p))                      # out in two or three frames
            power = attack * (1 - p) ** 1.1 * loud
            beat = max(beat, attack * (1 - p) ** 2.5 * loud)
            im, d = canvas()
            for u, lean, far, foot in wedges:
                px, py, nx, ny = perimeter(cx, cy, half, r, u)
                far = far * (0.75 + 0.25 * loud)
                off = 1.0 + far * 0.27 * float(smooth(0.05, 0.9, p))  # it leaves the rim and flies on
                length = far * 0.72 * attack * (1 - 0.35 * p)
                wide = foot * (1 - 0.55 * p) * 0.5
                tx, ty = -ny, nx
                bx, by = px + nx * off, py + ny * off
                tipx, tipy = bx + nx * length + tx * lean * length, by + ny * length + ty * lean * length
                d.polygon([((bx - tx * wide) * SS, (by - ty * wide) * SS), (tipx * SS, tipy * SS), ((bx + tx * wide) * SS, (by + ty * wide) * SS)], fill=1.0)
            wedge = blur(np.asarray(im, dtype=np.float32), 0.4)
            level = np.maximum(level, np.maximum(wedge, np.clip(blur(wedge, 1.8) * 1.2, 0, 1) * 0.5) * power)
            for k in range(2):                                        # the fronts: the second a step behind the first
                pk = p - 0.12 * k
                if pk <= 0:
                    continue
                at = 1.5 + (carry * (0.75 + 0.25 * loud) - 1.5) * float(smooth(0.0, 1.0, pk) ** 0.6)
                front = np.exp(-((sd - at) / 1.15) ** 2) * gaps[k] * 0.55 * float(smooth(0.0, 0.12, pk)) * (1 - pk) ** 0.9 * loud
                level = np.maximum(level, front)
        level *= outside
        # the rim flares with each shout
        rim = np.exp(-((sd - 0.5) / (1.4 + 1.0 * beat)) ** 2) * (0.46 + 0.50 * beat)
        level = np.clip(np.maximum(level, rim), 0, 1)
        col = ramp(level, [(0.0, (0.78, 0.16, 0.03)), (0.40, (1.0, 0.46, 0.10)), (0.75, (1.0, 0.80, 0.42)), (1.0, (1.0, 0.97, 0.85))])
        frames[i] = down(col, smooth(0.03, 0.62, level) * WIN)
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
    """Two cuts, the second steeper and more bowed than the first. Each closes behind the blade
    and leaves a wound that glows on: a hot line across the button, hottest where the blade went in."""
    cx, cy, half = 64.0, 64.0, 36.0
    sd = sd_box(cx, cy, half)
    reach = half + 13.0
    # (when it lands, from, to, which way it bows)
    cuts = [(0.05, (cx + reach, cy - reach * 0.86), (cx - reach, cy + reach * 0.86), 7.0),
            (0.27, (cx - reach * 0.52, cy - reach * 1.02), (cx + reach * 0.52, cy + reach * 1.02), -12.0)]
    wounds = []
    for at, (ax, ay), (bx, by), bulge in cuts:
        im, d = canvas()
        mid = crescent(ax, ay, bx, by, bulge, 0.0, 0.16, 0.84)[:28]              # the blade's middle line
        d.line(mid, fill=1.0, width=int(1.8 * SS + 0.5), joint="curve")
        line = blur(np.asarray(im, dtype=np.float32), 0.35)
        ex, ey = mid[0][0] / SS, mid[0][1] / SS
        entry = np.exp(-((X - ex) ** 2 + (Y - ey) ** 2) / 15.0)
        # hot at the entry, cooling along the cut
        along = np.clip(((X - ax) * (bx - ax) + (Y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        wounds.append((line * (1.0 - 0.55 * smooth(0.16, 0.84, along)), np.clip(blur(line, 2.2) * 1.6, 0, 1), entry))
    frames = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        t = i / n
        core = np.zeros((N, N), dtype=np.float32)
        glow = np.zeros((N, N), dtype=np.float32)
        flash = 0.0
        for (at, (ax, ay), (bx, by), bulge), (line, halo, entry) in zip(cuts, wounds):
            age = (t - at) % 1.0
            # the wound: there once the blade has passed, throbbing twice, gone before the next cut
            open_ = float(smooth(0.07, 0.16, age) * (1 - smooth(0.50, 0.90, age))) * (0.82 + 0.18 * np.cos(TAU * age * 4))
            core = np.maximum(core, np.maximum(line * 0.74, entry * 0.66) * open_)
            glow = np.maximum(glow, np.maximum(halo * 0.75, entry * 0.7) * open_)
            if age > 0.42:
                continue
            head = smooth(0.0, 0.085, age)                           # the cut is made in three frames
            tail = smooth(0.06, 0.36, age) * 0.92                    # and closes behind the blade
            power = 1.0 - smooth(0.10, 0.40, age)
            im, d = canvas()
            d.polygon(crescent(ax, ay, bx, by, bulge, 4.8, tail, max(head, tail + 0.04)), fill=1.0)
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
    "blaze": {"label": "Blaze", "icon": "execute", "button": 72, "centre": (64, 80), "seconds": 1.6, "blend": "ADD", "frames": flames},
    "embers": {"label": "Embers", "icon": "heroicStrike", "button": 72, "centre": (64, 68), "seconds": 2.8, "blend": "BLEND", "frames": embers},
    "storm": {"label": "Storm", "icon": "thunderClap", "button": 72, "centre": (64, 64), "seconds": 1.4, "blend": "ADD", "frames": storm},
    "blood": {"label": "Blood", "icon": "victoryRush", "button": 72, "centre": (64, 54), "seconds": 3.4, "blend": "BLEND", "frames": blood},
    "warcry": {"label": "War cry", "icon": "battleShout", "button": 62, "centre": (64, 64), "seconds": 1.8, "blend": "ADD", "frames": warcry},
    "slash": {"label": "Slash", "icon": "overpower", "button": 72, "centre": (64, 64), "seconds": 1.5, "blend": "ADD", "frames": slash},
}

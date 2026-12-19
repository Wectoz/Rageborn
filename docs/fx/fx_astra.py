"""Warrior action-button flipbooks. Coordinates and lengths are in cell pixels."""
import numpy as np

TAU = np.pi * 2
Y, X = np.mgrid[:128, :128].astype(np.float32) - 63.5
EDGE = np.clip((61.5 - np.maximum(abs(X), abs(Y))) / 3, 0, 1)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def glow(x, width):
    return np.exp(-np.square(x / width))


def rim(x, y, radius=6):
    """Signed distance to a 72 px button."""
    u, v = abs(x) - 36 + radius, abs(y) - 36 + radius
    return np.hypot(u.clip(0), v.clip(0)) + np.minimum(np.maximum(u, v), 0) - radius


def ramp(value, *colours):
    stops = np.linspace(0, 1, len(colours))
    return np.stack([np.interp(value, stops, c) for c in zip(*colours)], -1).astype(np.float32)


def paint(canvas, rgb, alpha):
    """Composite in premultiplied form, with colours specified on a 0..255 scale."""
    a = np.clip(alpha, 0, 1)[..., None]
    canvas *= 1 - a
    canvas[..., :3] += a * np.asarray(rgb, np.float32) / 255
    canvas[..., 3:] += a


def flipbook(draw, cy):
    # Six screen pixels separate 45 px buttons. Feather the tips of the
    # artwork as they leave this gap, including on vertically stacked bars.
    reach = np.maximum(abs(X), abs(Y - (cy - 64)))
    mask = EDGE * smooth((54 - reach) / 10)

    def frames(n):
        out = np.zeros((n, 128, 128, 4), np.float32)
        for i, frame in enumerate(out):
            draw(frame, i / n)
            alpha = frame[..., 3:]
            np.divide(frame[..., :3], alpha, out=frame[..., :3], where=alpha > 0)
            frame[..., 3] *= mask
        return out.clip(0, 1)
    return frames


def flames(frame, t):
    y = Y - 11
    d = rim(X, y)
    a = TAU * t
    # Carry the folds upward. Shorter waves break up the edges of the long ones.
    rise = .24 * y + 3 * a
    churn = np.sin(rise + .37 * X + 1.8 * np.sin(.19 * X + a))
    grain = np.sin(.65 * X - .33 * y - 5 * a + churn)
    heat = .65 + .22 * churn + .13 * grain
    paint(frame, (255, 54, 4), (.16 + .17 * heat) * glow(d, 9))
    field = .35 + .62 * heat - abs(d) / (3 + heat * 2)
    sides = abs(X) - 35 - 2.1 * np.sin(rise + np.sign(X) * a)
    lick = .74 - abs(sides) / 6 + .25 * churn + .13 * grain
    field = np.maximum(field, lick - np.maximum(abs(y) - 32, 0) / 7)

    # Set the roots just inside the icon so the tips can curl in the gap.
    h = -33.5 - y
    crown = np.full_like(X, -1)
    for j, root in enumerate((-36, -28, -19, -10, -2, 8, 17, 26, 35)):
        phase = 4.1 * j + a * (2 + j % 2)
        height = 13 + 3.8 * np.cos(2.5 * j + .9) + 4.7 * np.sin(phase) + 1.8 * np.cos(j + a)
        bend = np.sin(.32 * h - 3 * a + j * 1.7)
        centre = root + (2.5 * bend + 1.6 * np.sin(.37 * h - 2 * a)) * smooth(h / 9)
        # Below the root the lip carries the fire. Extrapolating the taper
        # there would throw a horizontal spur when a tongue burns low.
        u = (h / height).clip(0)
        width = 10 - 6.4 * u + 1.25 * np.sin(.4 * h - 4 * a + j)
        tongue = 1.05 - .8 * u - abs(X - centre) / width.clip(2)
        crown = np.maximum(crown, np.minimum(tongue, 2 * (1 - u)))
    crown += .18 * churn + .09 * grain
    crown = np.minimum(crown, 1 + h / 5 + .18 * churn)
    paint(frame, (255, 51, 0), .28 * smooth((crown + .55) * 1.95))
    fire = np.maximum(field, crown) + .09 * grain
    colour = ramp(fire, (127, 9, 3), (248, 48, 0), (255, 139, 4),
                  (255, 203, 32), (255, 248, 154))
    paint(frame, colour, smooth((fire + .1) * 6))
    # Detached hot cinders with a wider red halo.
    for j in range(9):
        life = (2 * t + .618 * j) % 1
        x = (j * 23 % 78) - 39 + 3 * np.sin(j + 6 * life)
        r = np.hypot(X - x, (h - 4 - 18 * life) * .66)
        strength = np.sin(np.pi * life)
        paint(frame, (255, 83, 4), .5 * strength * glow(r, 2.6))
        paint(frame, (255, 223, 91), strength * smooth(2.35 - r))


def riposte(frame, t):
    # Strike and counterstrike along the sword's diagonal. The light cuts
    # in one direction, then dies in place. A fine incision remains.
    for side in (-1, 1):
        p = (t + (.27 if side < 0 else .77)) % 1
        u, v = side * (X + Y) * .7071, side * (X - Y) * .7071
        head = -42 + 85 * smooth(p / .39)
        hit = smooth(p / .15) * smooth((.81 - p) / .48)
        sweep = hit * smooth((head - u) / 10)
        # Three staggered, tapering streaks along the stroke.
        for j, (length, start, gap) in enumerate(((20, -3, 46), (34, 0, 35), (21, 4, 27))):
            w = (u - start) / length
            taper = (1 - w*w).clip(0)
            d = v - gap + .005 * u*u + (2 - j * 2) * w
            width = (3.1 + 2.3 * sweep) * taper * (1 + .42 * w)
            fade = smooth(6 * taper)
            if j != 1:
                width *= .57
                fade *= .57 + .43 * hit
            paint(frame, (246, 66, 9), (.25 + .24 * hit) * glow(d, 6) * taper)
            paint(frame, (91, 20, 7), smooth(width + 2 - abs(d)) * fade)
            paint(frame, (251, 91, 12), smooth(width + .7 - abs(d)) * fade)
            paint(frame, (255, 186, 55), smooth(width * .72 + .6 - abs(d - .28 * width)) * fade)
            edge = smooth(.49 * width + .6 - abs(d - .51 * width))
            paint(frame, (255, 255, 214), edge * fade)
        # Bright impact at the leading edge and hot chips thrown forward.
        d = v - 35 + .005 * u*u
        flash = glow(u - head, 7) * glow(d, 5) * hit * smooth((38 - abs(head)) / 9)
        paint(frame, (255, 255, 231), flash)
        for j in range(7):
            life = (p - .025 * j - .08) % 1
            x = -23 + j * 6 + 27 * life
            y = 34 - .011 * x*x + (-1)**j * (6 + 23 * life)
            chip = abs(u - x) / (5 + j % 3) + abs(v - y - .24 * (-1)**j * (u - x)) / 2.2
            paint(frame, (255, 230, 129), smooth((1.3 - chip) * 2)
                  * smooth((.55 - life) * 4) * smooth(life * 10))


def plate(frame, d, light, bevel=2):
    """Light the cut edges of a piece of blued steel from above left."""
    dy, dx = np.gradient(d)
    edge = .62 - .29 * dx - .4 * dy + .17 * light
    face = light - .24 * glow(d + bevel + .5, .85)
    value = face + (edge - face) * smooth(d + bevel + .5)
    steel = ramp(value, (13, 18, 30), (41, 58, 84), (100, 133, 160),
                 (185, 210, 221), (255, 254, 241))
    paint(frame, (8, 11, 18), smooth(2.4 - d))
    paint(frame, steel, smooth(.65 - d))


def steel_guard(frame, t):
    # The four corner pieces ride on a narrower, continuous iron band.
    x, y = abs(X), abs(Y)
    d = rim(X, Y, 4)
    a = TAU * t
    sweep = X + .42 * Y - 53 * np.sin(a)
    shine = .58 * glow(sweep, 10) + .21 * glow(sweep - 16, 3)
    paint(frame, (25, 60, 101), .63 * glow(d, 9))
    plate(frame, abs(d) - 2, .4 + shine, 1)
    # Draw back, slam home and rebound a little. Opposite pairs lock together.
    p = (t + .07 * np.sign(X * Y)) % 1
    lift = 4 * smooth((p - .12) / .42) * smooth((.68 - p) / .14)
    lift += 1.4 * glow(p - .735, .034)
    u, v = x - lift, y - lift
    outer, inner = np.maximum(u, v), np.minimum(u, v)
    cut = np.maximum.reduce([outer - 40, 29 - outer, .707 * (u + v - 73),
                             .707 * (54 - u - v), 13 - inner - .52 * (outer - 29)])
    reflection = .48 + .16 * np.sin(.35 * outer) + .12 * np.cos(.46 * inner)
    # A recessed groove follows each chamfer, with a bright lower lip.
    reflection += .34 * glow(cut + 5.2, .8) - .38 * glow(cut + 3.8, .95)
    plate(frame, cut, reflection + shine)
    # Brass rivets with countersunk collars and a little reflected light below.
    bx, by = u - np.where(u > v, 34.5, 20), v - np.where(u > v, 20, 34.5)
    r = np.hypot(bx, by)
    paint(frame, (200, 220, 241), smooth(5.2 - r) * smooth(by * np.sign(Y) / 3))
    paint(frame, (18, 18, 25), smooth(4.4 - r))
    brass = .56 - .095 * (bx * np.sign(X) + by * np.sign(Y)) + .4 * shine
    paint(frame, ramp(brass, (77, 35, 18), (212, 134, 45), (255, 253, 183)), smooth(3.35 - r))

    # The shield seats in the bottom joint as the corners lock.
    h = Y - 27 - 3 * smooth((t - .16) / .38) * smooth((.68 - t) / .14)
    shield = np.maximum.reduce([x - 14 + .09 * h, -h - 4 + .25 * x,
                                .73 * (h + .78 * x + .023 * x*x - 20)])
    face = .38 - .18 * np.sign(X) + .13 * np.sin(.33 * h + a) + .6 * shine
    face -= .32 * glow(shield + 3.8, 1)
    plate(frame, shield, face, 2.2)
    chevron = np.maximum(abs(h + .62 * x - 10) - 2, x - 8.5)
    paint(frame, (47, 21, 10), smooth(1.7 - chevron))
    paint(frame, ramp(.52 - X / 19 + .5 * shine, (142, 65, 16), (247, 179, 54),
                      (255, 254, 195)), smooth(.5 - chevron))


def union(d, other, k):
    """Round the meniscus where two pools meet."""
    return np.minimum(d, other) - .25 / k * np.maximum(k - abs(d - other), 0)**2


def bloodletting(frame, t):
    y = Y + 8
    a = TAU * t
    # Pool just inside the lower rim so the drops hang in the button gap.
    d = rim(X, y + 4 * smooth((y - 18) / 12), 4)
    flow = np.sin(.28 * y - 2 * a + .15 * X) + .46 * np.sin(.6 * X - a + .2 * y)
    wet = abs(d + .9 * flow) - (3.3 + .75 * flow)
    paint(frame, (128, 0, 17), .44 * glow(d, 8))
    # Short runs from the top lip leave the central part of the icon clear.
    for j, x in enumerate((-29, -17, -10, 7, 24, 31)):
        depth = (13, 6, 3, 5, 12, 21)[j] * (.76 + .24 * np.cos(a + j))
        dx = X - x - .55 * np.sin(.31 * y - a + j)
        run = np.hypot(dx, y + 36 - (y + 36).clip(0, depth))
        wet = union(wet, run - 2.4 - .7 * glow(y + 36 - depth, 2), 5)
    # Bottom lip. A hanging drop feeds through a neck that pinches shut.
    h = y - 32
    for j, x in enumerate((-29, -16, -3, 12, 27)):
        p = (t + j * .4 + .05) % 1
        dx = X - x
        mass = smooth(p / .48)
        fall = max(0, (p - .7) / .30)
        reach = (8, 6, 10, 7, 9)[j]
        end = (2 + reach) * mass
        neck = 3.1 * smooth(p * 5) * (1 - smooth(fall * 5)) * (1 - .5 * glow(h - .58 * end, 2.3))
        length = end * (1 - smooth(fall * 3))
        stem = np.hypot(dx, h - h.clip(0, length)) - neck
        dy = h - end - 12 * fall**2
        drop = np.hypot(dx * (1 + .48 * smooth(-dy / 5)), dy * (.84 - .12 * fall))
        bead = drop - 4.4 * smooth(p * 3) * smooth((1 - fall) * 2.25)
        # Fade out the join as well as the drop, so no dimple pops at reset.
        wet = union(wet, union(stem, bead, 2) + 7 * (1 - smooth(p * 7) + smooth(fall * 4 - 3)), 4.5)

    # Model the rounded surface. A red bounce at the underside and two sizes
    # of reflection keep the drops legible even when desaturated.
    dy, dx = np.gradient(wet)
    tilt = -.73 * dx - .68 * dy
    depth = -wet
    value = .15 + .54 * glow(depth - 2.3, 2.2) + .13 * tilt + .06 * flow
    body = ramp(value, (40, 0, 10), (94, 0, 11), (160, 1, 13), (235, 8, 20), (255, 62, 48))
    paint(frame, (53, 0, 9), smooth(1.6 - wet))
    paint(frame, body, smooth(.65 - wet))
    paint(frame, (255, 62, 45), .95 * glow(depth - .9, 1.08) * smooth(-tilt))
    gloss = smooth((tilt - .51) * 2.6) * glow(depth - 1.75, 1.35)
    paint(frame, (255, 221, 193), gloss * (.94 + .12 * flow))
    # A wider reflection in the belly of each drop survives the blue tint.
    glint = glow(depth - 2.7, 1.65) * smooth((tilt - .65) * 3) * smooth(h / 6)
    paint(frame, (255, 230, 202), .85 * glint)


def thunder(frame, t):
    # Two expanding pressure fronts. Bow them around the top and bottom,
    # leaving a strip of clear air between the leading and trailing edges.
    a = TAU * t
    x, y = abs(X), abs(Y)
    for j in range(2):
        p = (t + .5 * j) % 1
        radius = 31 + 19 * p
        span = 25 + 13 * p
        arc = y + .012 * X**2 - radius
        arc += .65 * np.sin(.39 * X + 2 * a) + .43 * np.sin(.74 * X - 3 * a + Y)
        taper = (1 - (x / span)**2).clip(0)
        power = smooth(6 * p) * smooth(3 * (1 - p))
        fade = power * smooth(taper * 4)
        width = (4.1 - p * 2.2 + .65 * np.sin(.32 * X - a + .1 * Y)) * taper
        paint(frame, (41, 103, 231), .68 * power * glow(arc, 7) * taper)
        paint(frame, (10, 39, 101), fade * smooth(width + 2.6 - abs(arc)))
        paint(frame, (31, 147, 244), fade * smooth(width + 1 - abs(arc)))
        paint(frame, (117, 230, 255), fade * smooth(width * .78 + .6 - abs(arc - .26 * width)))
        paint(frame, (229, 255, 255), fade * smooth(width * .42 + .6 - abs(arc - .57 * width)))

    # A forked bolt on each flank. A short reverse stroke cuts a notch
    # in each bolt, and a few splinters flare away from the crests.
    pulse = .5 + .5 * np.cos(2 * a - 2)
    s = np.sign(X)
    u = Y + 2.5 * np.sin(2 * a + s)
    jolt = 1.4 * np.sin(4 * a + .17 * Y + s)
    # Shear the bolt so the crossbars slope. Three wedges meet at the
    # crossbars, keeping a sharp silhouette through the branching points.
    v = x - 34.5 - jolt
    z = u + .29 * v
    taper = smooth((32 - abs(z)) / 20)
    width = (3.1 + pulse) * taper
    bolt = np.minimum.reduce([
        np.maximum(abs(v + .5 * (z + 18)) - width, z + 9),
        np.maximum(abs(v + .64 * (z + 4)) - width, abs(z + 4) - 9),
        np.maximum(abs(v + .4 * (z - 14)) - width, -z),
        np.maximum(abs(z + 11.5) - 2.5, abs(v) - 5),
        np.maximum(abs(z - 2.5) - 2.5, abs(v) - 5)])
    paint(frame, (64, 94, 250), .64 * glow(bolt.clip(0), 6) * taper)
    paint(frame, (17, 26, 94), smooth(2.2 - bolt) * taper)
    paint(frame, (43, 164, 255), smooth(.7 - bolt) * taper)
    paint(frame, (222, 255, 255), smooth(.5 - .44 * width - bolt) * taper)
    fork = x - np.interp(u, [-13, -7, -5, 13], [34, 43, 39, 45]) - .5 * jolt
    paint(frame, (116, 218, 255), smooth(2.4 - abs(fork)) * smooth((14 - abs(u)) / 5) * pulse)
    for j in range(3):
        life = (2 * t + .33 * j + .09 * np.sign(X * Y)) % 1
        dy = y - 32 - 17 * life + j * 3
        dx = x - 7 - j * 8 - 7 * life
        shard = abs(dy) / 6 + abs(dx - (.28 + .2 * j) * dy) / 2.2
        paint(frame, (166, 242, 255), smooth((1.4 - shard) * 2) * np.sin(np.pi * life))


GOLD = ((48, 32, 10), (103, 69, 16), (173, 127, 34), (242, 202, 86), (255, 250, 182))


def laurel(frame, t):
    # Mirror one half of the wreath, with a delay between the branches.
    phase = TAU * t + .78 * np.sign(X)
    x = abs(X) * 1.075 + 1.55 * np.sin(phase - .045 * Y) * smooth((41 - Y) / 55)
    y = Y * 1.045 + 1.2 * np.cos(phase + .04 * X)
    # A superellipse gives the stem a flatter run beneath the button.
    stem = np.cbrt(abs(x)**3 + abs(y)**3) - 39
    extent = smooth((y + 36) / 5)
    paint(frame, (210, 156, 33), .26 * glow(stem, 9) * extent)
    paint(frame, (64, 34, 9), smooth(2.7 - abs(stem)) * extent)
    paint(frame, (255, 208, 91), smooth(1.7 - abs(stem + .35)) * extent)
    # Opposed rows of lance-shaped leaves with a fold down the midrib.
    for j, (cx, cy, angle) in enumerate(((5, 39, 3), (16, 38, 15), (26, 34, 37),
                                       (34, 26, 67), (38, 14, 84), (39, 2, 90),
                                       (39, -10, 98), (36, -22, 111), (31, -30, 137))):
        for side in (-1, 1):
            turn = np.deg2rad(angle + 32 * side) + .09 * np.sin(phase - .6 * j)
            u = (x - cx) * np.cos(turn) - (y - cy) * np.sin(turn)
            v = (x - cx) * np.sin(turn) + (y - cy) * np.cos(turn)
            length = 17 + side * .9
            f = u / length
            belly = (4 * f * (1 - f)).clip(0, 1)
            v -= side * belly * 1.4
            leaf = np.maximum(abs(v) - 3.9 * belly, abs(u - length / 2) - length / 2)
            flash = .2 * np.cos(phase - .69 * j) + .05 * side
            value = .49 + flash + .22 * np.tanh(v * side * 2) + .13 * f
            value += .22 * glow(v, .85) - .16 * glow(leaf, 1)
            paint(frame, (46, 31, 8), smooth(1.55 - leaf))
            paint(frame, ramp(value, *GOLD), smooth(.55 - leaf))
    # A faceted garnet set in a gold bezel where the branches meet.
    dy = Y - 37
    gem = abs(X) + abs(dy) * .87
    paint(frame, (56, 35, 10), smooth(10 - gem))
    paint(frame, ramp(.52 - X / 19 - dy / 22, *GOLD), smooth(8.5 - gem))
    paint(frame, (71, 20, 10), smooth(6.7 - gem))
    facet = np.where(abs(X) > abs(dy), -.17 * np.sign(X), -.3 * np.sign(dy))
    glint = glow(X + .55 * dy - 7 * np.sin(TAU * t), 2)
    paint(frame, ramp(.43 + facet + .35 * glint, (85, 3, 8), (205, 24, 11),
                      (255, 191, 107)), smooth(5.4 - gem))


def effect(label, icon, seconds, draw, cy=64):
    return dict(label=label, icon=icon, button=72, centre=(64, cy),
                seconds=seconds, blend="BLEND", frames=flipbook(draw, cy))


EFFECTS = {
    "flames": effect("Flames", "execute", 1.4, flames, 75),
    "riposte": effect("Riposte", "overpower", .9, riposte),
    "steelGuard": effect("Steel Guard", "revenge", 1.7, steel_guard),
    "bloodletting": effect("Bloodletting", "victoryRush", 2.2, bloodletting, 56),
    "thunder": effect("Thunder", "thunderClap", 1.3, thunder),
    "laurel": effect("Laurel", "heroicStrike", 3.2, laurel),
}

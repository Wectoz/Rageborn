"""Cyber sigilism proc art, drawn from tapered thorns. Side pieces are 128 x 256 (left of the
character, bulging left); top pieces are 256 x 128."""
import math, json, sys

def thorn(x0, y0, x1, y1, bend, w):
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy) or 1
    nx, ny = -dy / L, dx / L                       # a downward stroke bends left, a rightward one down
    c1 = (mx + nx * (bend + w), my + ny * (bend + w))
    c2 = (mx + nx * (bend - w), my + ny * (bend - w))
    return "M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1f Z" % (x0, y0, c1[0], c1[1], x1, y1, c2[0], c2[1], x0, y0)

def mirror_y(p, H=256):
    out = []
    for (x0, y0, x1, y1, b, w) in p:
        out.append((x0, H - y0, x1, H - y1, -b, w))
    return out

def mirror_x(p, W=256):
    return [(W - x0, y0, W - x1, y1, -b, w) for (x0, y0, x1, y1, b, w) in p]

def spine_pt(t, bulge=110, x=92):
    return x - 2 * bulge * t * (1 - t), 10 + 236 * t

def side_base(bulge=110, w=6.5, barbs=True):
    T = [(92, 10, 92, 246, bulge, w)]                         # the spine
    half = [(100, 46, 100, 128, 34, 2.2)]                      # inner echo, upper half
    half += [(92, 10, 120, 50, -14, 3.2)]                      # hook curling towards the character
    if barbs:
        for t, (ox, oy), b, bw in ((0.16, (-30, -22), 7, 3.0), (0.29, (-34, -10), 6, 2.6), (0.41, (-26, 2), 4, 2.0)):
            x, y = spine_pt(t, bulge)
            half.append((x + 3, y, x + ox, y + oy, b, bw))
        x, y = spine_pt(0.22, bulge)
        half.append((x, y + 4, x + 30, y + 34, -8, 2.4))       # an inward thorn
    return T + half + mirror_y(half)

def overpower():
    T = side_base()
    T += [(18, 214, 116, 52, 3, 4.6), (116, 52, 126, 34, 0, 1.6)]            # the blade through the arc
    T += [(74, 96, 104, 112, 5, 2.6), (60, 132, 78, 150, -4, 2.2)]            # guard
    return T

def revenge():
    T = side_base(barbs=False)
    cx, cy = 56, 128
    top, right, bot, left = (cx, cy - 50), (cx + 26, cy - 6), (cx, cy + 62), (cx - 26, cy - 6)
    T += [(top[0], top[1], right[0], right[1], -6, 3), (right[0], right[1], bot[0], bot[1], 8, 3.4),
          (bot[0], bot[1], left[0], left[1], 8, 3.4), (left[0], left[1], top[0], top[1], -6, 3)]
    T += [(cx, cy - 34, cx, cy + 40, 0, 2.2), (cx - 16, cy - 6, cx + 16, cy - 6, 0, 1.8)]     # the cross on the shield
    half = [(spine_pt(0.2)[0] + 2, spine_pt(0.2)[1], spine_pt(0.2)[0] - 28, spine_pt(0.2)[1] - 20, 6, 2.6)]
    return T + half + mirror_y(half)

def execute():
    T = side_base(bulge=96, barbs=False)
    T += [(66, 40, 52, 226, -14, 8.5)]                                           # the headsman's fang
    T += [(86, 70, 78, 176, -8, 3.2), (40, 84, 34, 160, 8, 2.6)]
    T += [(52, 226, 40, 250, 6, 1.8), (52, 226, 70, 248, -6, 1.8)]               # drip barbs
    return T

def gore():
    T = []
    for i, (bulge, x, w) in enumerate(((112, 96, 7.5), (84, 104, 6.2), (56, 112, 5.0))):   # three claws: three charges
        T += [(x, 14 + i * 14, x - 6, 242 - i * 14, bulge, w)]
        px, py = x - 2 * bulge * 0.25 * 0.75, 14 + i * 14 + (228 - i * 28) * 0.25
        T += [(px + 4, py, px - 16, py - 20, 5, 2.0)]
        px, py = x - 6 * 0.78 - 2 * bulge * 0.78 * 0.22, 14 + i * 14 + (228 - i * 28) * 0.78
        T += [(px + 2, py, px - 12, py + 24, -5, 2.0)]
    return T

def top_base(rise=88, w=6, barbs=True):
    T = [(10, 104, 246, 104, -rise, w)]                                         # the arch
    half = [(60, 96, 128, 78, -20, 2.0), (10, 104, 40, 122, 10, 3.0)]
    if barbs:
        for (x, y), (ox, oy), b, bw in (((46, 72), (-18, -30), -5, 2.8), ((78, 50), (-10, -34), -4, 2.4), ((108, 38), (-4, -26), -3, 2.0)):
            half.append((x, y + 3, x + ox, y + oy, b, bw))
    return T + half + mirror_x(half)

def victory():
    T = top_base(barbs=False)
    half = []
    for i, (ang, ln) in enumerate(((150, 78), (135, 70), (120, 58), (105, 44))):  # wing feathers
        a = math.radians(ang)
        x0, y0 = 118 - i * 16, 64 + i * 7
        half.append((x0, y0, x0 + ln * math.cos(a), y0 - ln * math.sin(a), -8, 3.4 - i * 0.4))
    T += half + mirror_x(half)
    T += [(128, 20, 128, 96, 0, 3.6)]                                            # the centre spike
    return T

def interrupt():
    T = top_base()
    T += [(128, 8, 128, 122, 0, 4.2)]                                            # the spike that cuts the cast
    T += [(96, 52, 160, 96, 0, 2.8), (160, 52, 96, 96, 0, 2.8)]                  # crossed
    return T

SIDE = {"overpower": overpower, "revenge": revenge, "execute": execute, "goreDrinker": gore}
TOPS = {"victoryRush": victory, "interrupt": interrupt}

def svg_path(T):
    return " ".join(thorn(*t) for t in T)

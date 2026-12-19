"""The form of an effects module for tools/fx_sheet.py, with one plain effect: a ring of light
that breathes around the button. Not in the addon; it shows the fields and proves the tool."""
import numpy as np

CELL = 128
Y, X = np.mgrid[0:CELL, 0:CELL].astype(np.float32) + 0.5


def ring_frames(n):
    cx, cy, half = 64.0, 64.0, 36.0                 # the button: 72 px, centred
    # distance outside a square with rounded corners
    qx, qy = np.abs(X - cx) - half + 6, np.abs(Y - cy) - half + 6
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - 6
    out = np.zeros((n, CELL, CELL, 4), dtype=np.float32)
    for i in range(n):
        breath = 0.5 - 0.5 * np.cos(2 * np.pi * i / n)          # 0 .. 1 .. 0 over the loop: frame n = frame 0
        reach = 5 + 5 * breath
        a = np.exp(-(np.abs(d - 2) / reach) ** 2) * (0.55 + 0.45 * breath)
        out[i, ..., 0], out[i, ..., 1], out[i, ..., 2], out[i, ..., 3] = 1.0, 0.82, 0.45, a
    return out


EFFECTS = {
    "ring": {
        "label": "Breathing ring",
        "icon": "heroicStrike",
        "button": 72,
        "centre": (64, 64),
        "seconds": 1.2,
        "blend": "ADD",
        "frames": ring_frames,
    },
}

"""A drawing of move mode before and after the settings window learned to step aside, laid out
with the addon's own numbers (tools/move_mock.lua runs Mover.lua on the tests' fake client).
Not a screenshot: drawn outside the game, with the sigil set standing in for every alert's art.
Run from the repository: python3 tools/move_mock.py OUT.png
With a third word, "edit", it draws move mode with an alert picked and the panel that changes
its look beside the bar: python3 tools/move_mock.py OUT.png edit [ALERT]"""
import importlib.util, os, subprocess, sys, textwrap
import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
spec = importlib.util.spec_from_file_location('A', os.path.join(REPO, 'docs/procs/sigil/sigil_astra.py'))
A = importlib.util.module_from_spec(spec); spec.loader.exec_module(A)
W, H, K = 1920, 1080, 1.4            # a 1080p screen: 1.4 pixels to the game's unit
CX, CY = W // 2, H // 2
def hx(s): return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))
C = dict(body=hx('161112'), control=hx('2A2021'), rule=hx('4A3536'), secondary=hx('C9B9AD'), ink=hx('EFE6D6'),
         ember=hx('D8372B'), bar=hx('5C1512'), cap=hx('211A1B'), quiet=hx('8C7B78'))
def font(px, bold=False):
    return ImageFont.truetype('/usr/share/fonts/truetype/liberation/LiberationSans-%s.ttf' % ('Bold' if bold else 'Regular'), round(px * K))
ART = dict(overpower='overpower', revenge='revenge', execute='execute', victoryRush='victory_rush', interrupt='interrupt',
           goreDrinker='gore_drinker', enrage='enrage', battleShout='battle_shout', shieldWall='shield_wall', lowHealth='low_health')
ASSETS = {n: A.render(n) for n in A.PROCS}

EDIT = len(sys.argv) > 2 and sys.argv[2] == 'edit'
PICKED = (sys.argv[3] if len(sys.argv) > 3 else 'overpower') if EDIT else None
rows = [l.split('\t') for l in subprocess.run(['lua5.1', 'tools/move_mock.lua'] + ([PICKED] if EDIT else []), cwd=REPO, capture_output=True, text=True, check=True).stdout.splitlines()]
PANEL = next((r for r in rows if r[0] == 'panel'), None)
HELP = next((r[1] for r in rows if r[0] == 'help'), None)
rows = [r for r in rows if r[0] not in ('panel', 'help')]
labels = [dict(key=r[0], gems=r[1] == 'gems', name=r[2], x=float(r[3]), y=float(r[4]), w=float(r[5]), dy=float(r[6]),
               ax=float(r[7]), ay=float(r[8]), style=r[9], size=float(r[10]), side=r[11]) for r in rows]

def screen():
    """The forest, the warrior and every alert of the standard preset, as test mode shows them."""
    im = A.scene(W // 2, H // 2, CY // 2 + 20).resize((W, H), Image.Resampling.BICUBIC).convert('RGBA')
    for l in labels:
        if l['gems']: continue
        x, y = CX + l['ax'] * K, CY - l['ay'] * K
        if l['key'] not in ART:                         # an icon alert
            d = ImageDraw.Draw(im)
            r = 22 * K
            d.rectangle((x - r, y - r, x + r, y + r), fill=(30, 24, 22, 255), outline=(190, 140, 70, 255), width=2)
            continue
        place, tint, _ = A.PROCS[ART[l['key']]]
        src = ASSETS[ART[l['key']]].getchannel('A')
        alpha = src.resize(tuple(round(i * l['size'] * K / 2) for i in src.size), Image.Resampling.LANCZOS).point(lambda a: round(a * .7))
        colour = tuple(round(v * 255) for v in tint)
        sides = 'T' if place == 'T' else dict(left='L', right='R', both='LR')[l['side']]
        for side in sides:
            dx = dict(L=-150, R=150, T=0)[side] * l['size'] * K
            dy = -110 * l['size'] * K if side == 'T' else 0
            m = alpha.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if side == 'R' else alpha
            layer = Image.new('RGBA', m.size, colour + (255,)); layer.putalpha(m)
            im.alpha_composite(layer, (round(x + dx - m.width / 2), round(y + dy - m.height / 2)))
    return im

def box(d, cx, cy, w, h, fill, edge):
    d.rectangle((cx - w * K / 2, cy - h * K / 2, cx + w * K / 2, cy + h * K / 2), fill=fill, outline=edge, width=2)

def before():
    """Today: 130 x 20 labels piled on the alerts' shared place, and the window over them."""
    im = screen(); d = ImageDraw.Draw(im)
    taken = {}
    for l in labels:
        if l['gems']:
            x, y = l['x'], l['y'] + l['dy']
        else:
            n = taken.get((l['ax'], l['ay'] if l['key'] in ('demoPull', 'clapPull', 'lastStand', 'fearBreak', 'recklessness', 'deathWish') else 0), 0)
            home = l['ay'] if n == 0 and l['ay'] < 0 else (l['ay'] if l['ay'] < 0 else 0)
            taken[(l['ax'], home)] = taken.get((l['ax'], home), 0) + 1
            x, y = l['ax'], home - (taken[(l['ax'], home)] - 1) * 22
        box(d, CX + x * K, CY - y * K, 130, 20, (0, 0, 0, 190), None)
        d.text((CX + x * K, CY - y * K), l['name'], font=font(10), fill=(255, 255, 255), anchor='mm')
    win = Image.open(os.path.join(REPO, 'docs/ui/mock_alert_page.png')).convert('RGBA').resize((round(860 * K), round(560 * K)), Image.Resampling.LANCZOS)
    im.alpha_composite(win, (CX - win.width // 2, CY - win.height // 2))
    return im

def panel(d):
    """The picked alert's look, as Mover.lua's buildPanel lays it out."""
    x0, y0 = float(PANEL[1]) * K, float(PANEL[2]) * K
    name, size, opacity, spread = PANEL[3], float(PANEL[4]), float(PANEL[5]), float(PANEL[6])
    colour = tuple(round(float(v) * 255) for v in PANEL[7:10])
    family, tint, icon, named, timer, sided, timed = PANEL[10], *(v == 'true' for v in PANEL[11:17])
    def u(x, y): return (x0 + x * K, y0 + y * K)
    d.rectangle((*u(0, 0), *u(236, 250)), fill=C['body'], outline=C['rule'], width=2)
    d.rectangle((*u(1, 1), *u(235, 26)), fill=C['bar'])
    d.text(u(10, 13.5), name, font=font(14, True), fill=C['ink'], anchor='lm')
    cx, cy = u(223.5, 13.5)
    for a, b in (((-4, -4), (4, 4)), ((-4, 4), (4, -4))):
        d.line((cx + a[0] * K, cy + a[1] * K, cx + b[0] * K, cy + b[1] * K), fill=C['ink'], width=2)
    def slider(y, caption, v, lo, hi, on=True):
        d.text(u(12, y), caption, font=font(11), fill=C['secondary'] if on else C['quiet'], anchor='la')
        d.text(u(224, y), '%d%%' % round(v * 100), font=font(12), fill=C['ink'] if on else C['quiet'], anchor='ra')
        part = max(0, min(1, (v * 100 - lo) / (hi - lo)))
        d.rectangle((*u(12, y + 23), *u(224, y + 27)), fill=C['cap'])
        d.rectangle((*u(12, y + 23), *u(12 + 4 + 204 * part, y + 27)), fill=C['secondary'] if on else C['quiet'])
        d.rectangle((*u(12 + 204 * part, y + 18), *u(20 + 204 * part, y + 32)), fill=C['ink'] if on else C['quiet'])
    slider(36, 'Size', size, 50, 200)
    slider(74, 'Opacity', opacity, 0, 100)
    slider(112, 'Spread', spread, 50, 200, sided)
    d.text(u(12, 165), 'Colour', font=font(13), fill=C['ink'], anchor='lm')
    d.rectangle((*u(64, 155), *u(92, 175)), fill=colour, outline=C['secondary'], width=2)
    def check(x, y, label, ticked, on=True):
        d.rectangle((*u(x, y + 5), *u(x + 16, y + 21)), fill=(C['ember'] if on else C['quiet']) if ticked else C['cap'], outline=C['rule'], width=2)
        if ticked:
            d.line((*u(x + 3.5, y + 13), *u(x + 7, y + 17), *u(x + 12.5, y + 9)), fill=C['body'], width=3)
        d.text(u(x + 24, y + 13), label, font=font(13), fill=C['ink'] if on else C['quiet'], anchor='lm')
    check(108, 152, 'Grey' if family == 'game' else 'Tint', tint, family != 'shape')
    check(12, 182, 'Icon', icon)
    check(86, 182, 'Name', named)
    check(160, 182, 'Timer', timer and timed, timed)
    d.rectangle((*u(12, 214), *u(115, 240)), fill=C['cap'], outline=C['rule'], width=2)      # greyed: nothing changed yet
    d.text(u(63.5, 227), 'Revert look', font=font(13), fill=C['quiet'], anchor='mm')
    d.rectangle((*u(121, 214), *u(224, 240)), fill=C['control'], outline=C['rule'], width=2)
    d.text(u(172.5, 227), 'All settings', font=font(13), fill=C['ink'], anchor='mm')

def after(picked='overpower'):
    """Now: the window is away, the bar stands near the top, each label is on its own piece."""
    im = screen(); d = ImageDraw.Draw(im, 'RGBA')
    if PANEL: panel(d)
    for l in labels:
        hot = l['key'] == picked and not l['gems']
        box(d, CX + l['x'] * K, CY - l['y'] * K, l['w'], 22, C['body'] + (230,), C['ember'] if hot else C['rule'])
        d.text((CX + l['x'] * K, CY - l['y'] * K), l['name'], font=font(12), fill=C['ink'], anchor='mm')
    x0, y0 = CX - 470 * K / 2, 12 * K
    def u(x, y): return (x0 + x * K, y0 + y * K)
    d.rectangle((*u(0, 0), *u(470, 100)), fill=C['body'], outline=C['rule'], width=2)
    d.rectangle((*u(1, 1), *u(469, 26)), fill=C['bar'])
    d.text(u(10, 13.5), 'Move alerts', font=font(14, True), fill=C['ink'], anchor='lm')
    d.text(u(460, 13.5), '%s   x %d   y %d' % ((PANEL[3], float(PANEL[17]), float(PANEL[18])) if PANEL else ('Overpower', 0, 0)), font=font(12), fill=C['ink'], anchor='rm')
    for x, w, s, on in ((12, 84, 'Reset', True), (102, 84, 'Reset all', True), (192, 76, 'Undo', False), (470 - 12 - 96, 96, 'Done', True)):
        d.rectangle((*u(x, 34), *u(x + w, 60)), fill=C['control'] if on else C['cap'], outline=C['rule'], width=2)
        d.text(u(x + w / 2, 47), s, font=font(13), fill=C['ink'] if on else C['quiet'], anchor='mm')
    help_ = HELP or ('Drag a label to move its alert; hold Shift to stop it snapping into line. '
                     'Click a label, then nudge it with the arrow keys (Shift: ten steps).')
    lines = textwrap.wrap(help_, 84)
    if len(lines) > 2:              # the bar grows with its text, as bar.Fit does
        d.rectangle((*u(0, 99), *u(470, 67 + len(lines) * 13 + 8)), fill=C['body'], outline=C['rule'], width=2)
        d.rectangle((*u(2, 95), *u(468, 101)), fill=C['body'])
    for i, line in enumerate(lines):
        d.text(u(12, 67 + i * 13), line, font=font(11), fill=C['secondary'], anchor='la')
    return im

def captioned(im, title, sub):
    out = Image.new('RGB', (1600, 900 + 92), (10, 9, 10))
    d = ImageDraw.Draw(out)
    d.text((24, 18), title, font=ImageFont.truetype('/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf', 30), fill=C['ink'])
    d.text((24, 56), sub, font=ImageFont.truetype('/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf', 21), fill=C['secondary'])
    out.paste(im.convert('RGB').resize((1600, 900), Image.Resampling.LANCZOS), (0, 92))
    return out

if EDIT:
    captioned(after(PICKED), 'Move mode: change an alert where it stands',
              'Click a label and its size, opacity, colour, icon, name and timer are beside the bar. Every change shows at once on the alert itself.').save(sys.argv[1])
    sys.exit(0)
a = captioned(before(), 'Before', 'Press Move and the settings window stays where the alerts are. The labels are piled up underneath it.')
b = captioned(after(), 'After', 'The window steps aside and comes back when you click Done. Each label sits on its own alert, and none covers another or hides under the bar.')
sheet = Image.new('RGB', (1600, a.height + b.height + 16), (10, 9, 10))
sheet.paste(a, (0, 0)); sheet.paste(b, (0, a.height + 16))
sheet.save(sys.argv[1])

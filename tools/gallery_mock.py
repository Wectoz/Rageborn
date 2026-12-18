"""A drawing of the Gallery's Sigilism tab, laid out with the numbers in Options.lua and
Styles.lua. Not a screenshot: drawn outside the game."""
import re, sys
from PIL import Image, ImageDraw, ImageFont
import os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Rageborn', '')
S = 2
def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
C = dict(body=hx('161112'), well=hx('0C090A'), cap=hx('211A1B'), control=hx('2A2021'), rule=hx('4A3536'),
         quiet=hx('8C7B78'), secondary=hx('C9B9AD'), ink=hx('EFE6D6'), ember=hx('D8372B'), emberGround=hx('3A1614'))
def font(px, bold=False):
    return ImageFont.truetype('/usr/share/fonts/truetype/liberation/LiberationSans-%s.ttf' % ('Bold' if bold else 'Regular'), round(px * S))
def tga(p): return Image.open(p).convert('RGBA')
scene, figure = tga(R + 'Media/Textures/stage.tga'), tga(R + 'Media/Textures/figure.tga').crop((0, 33, 128, 222))
SIGIL = []
for line in open(R + 'SigilList.lua'):
    m = re.search(r'file = "(\w+)", alert = "(\w+)", layout = "(\w+)", label = "([^"]+)", scale = ([\d.]+), color = \{ ([\d.]+), ([\d.]+), ([\d.]+) \}(?:, alpha = ([\d.]+))?', line)
    if m: SIGIL.append(dict(file=m[1], alert=m[2], layout=m[3], label=m[4], scale=float(m[5]),
                            color=tuple(round(255 * float(m[i])) for i in (6, 7, 8)), alpha=float(m[9] or 1)))

def stage(w, h, piece, size=1.0):
    """The stage of Options.lua: scene's middle band, the figure, the piece around it."""
    W, H = round(w * S), round(h * S)
    cut = (1 - min(w / h, h / w)) / 2
    sw, sh = scene.size
    box = (0, cut * sh, sw, (1 - cut) * sh) if w >= h else (cut * sw, 0, (1 - cut) * sw, sh)
    im = scene.crop(tuple(round(v) for v in box)).resize((W, H), Image.LANCZOS)
    rw, rh = 150 + 64, 130 + 64
    z = min(w / 2 / rw, h / 2 / rh, w / 2 / (rw * size), h / 2 / (rh * size)) * S
    def put(tex, cx, cy, tw, th, colour=None, alpha=1.0, flip=False):
        t = tex.resize((max(1, round(tw * z)), max(1, round(th * z))), Image.LANCZOS)
        if flip: t = t.transpose(Image.FLIP_LEFT_RIGHT)
        if colour:
            a = t.getchannel('A').point(lambda v: round(v * alpha))
            t = Image.new('RGBA', t.size, colour + (255,)); t.putalpha(a)
        im.alpha_composite(t, (round(W / 2 + cx * z - t.width / 2), round(H / 2 - cy * z - t.height / 2)))
    put(figure, 0, -15.5, 116, 171)
    if piece:
        art, k = tga(R + 'Media/Art/%s.tga' % piece['file']), piece['scale'] * size
        if piece['layout'] == 'top':
            put(art, 0, 130 * size, 256 * k, 128 * k, piece['color'], piece['alpha'])
        else:
            put(art, -150 * size, 0, 128 * k, 256 * k, piece['color'], piece['alpha'])
            put(art, 150 * size, 0, 128 * k, 256 * k, piece['color'], piece['alpha'], flip=True)
    return im

TILE, GX, GY = 190, 28, 12
own = [p for p in SIGIL if p['alert'] == 'execute']; others = [p for p in SIGIL if p['alert'] != 'execute']
rows = -(-len(others) // 3)
listH = 22 + (TILE + 24 + GY) + 24 + 22 + rows * (TILE + 24 + GY)
WIN_W, WIN_H = 860, 148 + listH + 20
im = Image.new('RGBA', (WIN_W * S, WIN_H * S), C['body'] + (255,))
d = ImageDraw.Draw(im)
def rect(x, y, w, h, fill=None, outline=None):
    d.rectangle([x * S, y * S, (x + w) * S - 1, (y + h) * S - 1], fill=fill, outline=outline, width=S if outline else 0)
def text(x, y, s, px, colour, bold=False, anchor='la'):
    d.text((x * S, y * S), s, font=font(px, bold), fill=colour, anchor=anchor)
# title bar and rail
rect(0, 0, WIN_W, 40, C['cap']); text(16, 20, 'RAGEBORN', 14, C['ink'], True, 'lm')
rect(0, 40, 186, WIN_H - 40, C['well'])
y = 54
for group, names in (('PROCS', ['Overpower', 'Revenge', 'Execute', 'Victory Rush', 'Gore Drinker', 'Enrage']),
                     ('UPKEEP', ['Battle Shout', 'Sunder Armor']), ('DEFENSIVES', ['Shield Wall', 'Last Stand']),
                     ('WARNINGS', ['Low health', 'Interrupt'])):
    text(12, y, group, 10, C['quiet']); y += 18
    for n in names:
        if n == 'Execute': rect(0, y - 4, 186, 24, C['ember']); rect(0, y - 4, 3, 24, C['ink'])
        text(31, y + 8, n, 13, C['ink'], anchor='lm'); y += 24
    y += 8
text(12, y + 6, 'LIBRARY', 10, C['quiet']); text(12, y + 32, 'Gallery', 13, C['ink'], anchor='lm')
# page head
text(200, 53, 'PROCS  /  ALERT', 11, C['secondary']); text(200, 69, 'Execute', 18, C['ink'], True)
rect(200, 101, 70, 24, C['control'], C['rule']); text(235, 113, 'Back', 12, C['ink'], anchor='mm')
text(282, 113, 'Pick a design', 13, C['ink'], anchor='lm')
for i, (name, on) in enumerate((('Game art', False), ('Sigilism', True), ('Painted', False), ('Shapes', False))):
    x = 522 + i * 77
    rect(x, 101, 73, 24, C['control'], C['rule']); text(x + 36.5, 113, name, 12, C['ink'], anchor='mm')
    if on: rect(x, 123, 73, 2, C['ember'])
# the list
def heading(y, s):
    text(200, y + 9, s.upper(), 11, C['secondary'], anchor='lm'); rect(200, y + 18, 626, 1, C['rule'])
def tile(x, y, piece, current=False):
    rect(x, y, TILE, TILE, C['well'])
    im.alpha_composite(stage(TILE - 2, TILE - 2, piece), ((x + 1) * S, (y + 1) * S))
    rect(x, y, TILE, TILE, None, C['ember'] if current else C['rule'])
    rect(x, y + TILE, TILE, 24, C['emberGround'] if current else C['cap'])
    text(x + 5, y + TILE + 12, piece['label'], 12, C['ink'], anchor='lm')
y = 148
heading(y, 'Made for this alert'); tile(200, y + 22, own[0], True)
y += 24 + TILE + 24 + GY
heading(y, 'Made for other alerts')
for i, p in enumerate(others):
    tile(200 + (TILE + GX) * (i % 3), y + 22 + (TILE + 24 + GY) * (i // 3), p)
im.convert('RGB').save(sys.argv[1])

# the alert page's own preview, at Execute's size (1.25)
big = stage(300, 276, own[0], 1.25).convert('RGB'); big.save(sys.argv[2])
print(im.size, big.size, len(SIGIL))

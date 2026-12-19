"""Draws the settings window from the addon's own code, outside the game.

tools/ui_mock.lua runs Options.lua on the tests' fake client and lists every texture and text
with its place; this script paints that list. It is a drawing, not a screenshot: the game's fonts
and icons are not here, so Liberation Sans Narrow stands in for Arial Narrow, Metamorphous for
Morpheus, and a spell or item icon is a plain coloured tile. Places, sizes and colours are the
code's. A gradient is multiplied into the texture's colour, as the client does.

Run from the repository:
    python3 tools/ui_mock.py OUT.png PAGE [KEY] [STATE] [--scale 2]
    python3 tools/ui_mock.py --sheet OUT_DIR          (every page)
Fonts: /usr/share/fonts/truetype/liberation/LiberationSansNarrow-Regular.ttf (apt package
fonts-liberation-sans-narrow) and /tmp/fonts/Metamorphous-Regular.ttf (Google Fonts)."""
import hashlib, json, os, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageFont, ImageChops

REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
FONT = {'text': '/usr/share/fonts/truetype/liberation/LiberationSansNarrow-Regular.ttf',
        'title': '/tmp/fonts/Metamorphous-Regular.ttf'}
for key, path in list(FONT.items()):
    if not os.path.exists(path):
        FONT[key] = '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf'
MEDIA = os.path.join(REPO, 'Rageborn', 'Media')
PAGES = [('general', None, 'tab:alerts'), ('general', None, 'empty'), ('general', None, 'tab:more'),
         ('general', None, 'library:open'), ('alert', 'overpower', 'tab:basics'),
         ('alert', 'overpower', 'tab:look'), ('alert', 'overpower', 'tab:glow'),
         ('alert', 'queued', ''), ('alert', 'queued', 'tab:glow'), ('alert', 'execute', 'tab:glow'),
         ('alert', 'lowHealth', ''), ('picker', 'overpower', 'click:Sigilism'),
         ('gallery', 'overpower', ''), ('macros', None, ''), ('ready', None, ''),
         ('consumables', None, ''), ('enchanting', None, ''), ('trinkets', None, ''),
         ('profiles', None, ''), ('profiles', None, 'said')]


def widths_file():
    """How wide each letter is, in ems, for the Lua side to lay text out with."""
    out = ['return {']
    for key, path in FONT.items():
        f = ImageFont.truetype(path, 1000)
        cells = []
        for cp in list(range(32, 256)) + [0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x00D7]:
            try:
                cells.append('[%d]=%.4f' % (cp, f.getlength(chr(cp)) / 1000))
            except Exception:
                pass
        out.append('  %s = { %s },' % (key, ','.join(cells)))
    out.append('}')
    fd, path = tempfile.mkstemp(suffix='.lua')
    with os.fdopen(fd, 'w') as fh:
        fh.write('\n'.join(out))
    return path


def dump(page, key=None, state='', repo=REPO):
    w = widths_file()
    try:
        run = subprocess.run(['lua5.1', os.path.join(REPO, 'tools', 'ui_mock.lua'), w, page, key or '-', state],
                             cwd=repo, capture_output=True, text=True)
    finally:
        os.unlink(w)
    if run.returncode != 0:
        raise SystemExit(run.stderr)
    return [json.loads(line) for line in run.stdout.splitlines() if line.strip()], run.stderr


_fonts, _files = {}, {}
def font(kind, px):
    px = max(4, round(px))
    if (kind, px) not in _fonts:
        _fonts[(kind, px)] = ImageFont.truetype(FONT[kind], px)
    return _fonts[(kind, px)]


def texture(name):
    """The addon's own picture for a texture path, or None for one of the game's."""
    if name in _files:
        return _files[name]
    im, low = None, name.replace('\\', '/').lower()
    if low == 'mock:wheel':            # the colour wheel widget: hue around, colour fading to white at the middle
        import colorsys, math
        n = 256
        im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
        for y in range(n):
            for x in range(n):
                dx, dy = (x + 0.5) / n * 2 - 1, 1 - (y + 0.5) / n * 2
                d = math.hypot(dx, dy)
                if d <= 1:
                    r, g, b = colorsys.hsv_to_rgb((math.atan2(dy, dx) / (2 * math.pi)) % 1, d, 1)
                    im.putpixel((x, y), (round(r * 255), round(g * 255), round(b * 255), 255))
    elif low.startswith('mock:value:'):   # its brightness bar: the colour at full brightness down to black
        import colorsys
        h_, s_, _ = colorsys.rgb_to_hsv(*[float(v) for v in low.split(':')[2].split(',')])
        im = Image.new('RGBA', (8, 128))
        for y in range(128):
            r, g, b = colorsys.hsv_to_rgb(h_, s_, 1 - y / 127)
            for x in range(8):
                im.putpixel((x, y), (round(r * 255), round(g * 255), round(b * 255), 255))
    if 'addons/rageborn/media/' in low:
        rel = low.split('addons/rageborn/media/')[1]
        for folder, _, files in os.walk(MEDIA):
            for f in files:
                full = os.path.join(folder, f)
                if os.path.relpath(full, MEDIA).lower() in (rel + '.tga', rel):
                    im = Image.open(full).convert('RGBA')
    _files[name] = im
    return im


def tile(seed, w, h):
    """A stand-in for one of the game's icons: a dark tile, its hue from the icon's number."""
    hue = int(hashlib.md5(seed.encode()).hexdigest()[:4], 16) % 360
    im = Image.new('RGBA', (max(1, w), max(1, h)))
    d = ImageDraw.Draw(im)
    for y in range(im.height):
        t = y / max(1, im.height - 1)
        d.line((0, y, im.width, y), fill=ImageColorHSV(hue, 0.55, 0.62 - 0.34 * t))
    d.rectangle((0, 0, im.width - 1, im.height - 1), outline=(0, 0, 0, 150))
    return im


def ImageColorHSV(h, s, v):
    import colorsys
    r, g, b = colorsys.hsv_to_rgb(h / 360, s, v)
    return (round(r * 255), round(g * 255), round(b * 255), 255)


def paint(items, scale=2.0, ground=(26, 22, 20)):
    win = items[0]['box']
    W, H = round(win[2] * scale), round(win[3] * scale)
    im = Image.new('RGBA', (W, H), ground + (255,))

    def px(box):
        x0, y0 = round(box[0] * scale), round(box[1] * scale)
        return x0, y0, max(x0 + 1, round((box[0] + box[2]) * scale)), max(y0 + 1, round((box[1] + box[3]) * scale))

    for it in items[1:]:
        x0, y0, x1, y1 = px(it['box'])
        w, h = x1 - x0, y1 - y0
        if w <= 0 or h <= 0 or w > 4 * W or h > 4 * H:
            continue
        alpha = max(0.0, min(1.0, it.get('alpha', 1)))
        if it['kind'] == 'tex':
            if 'colour' in it:
                r, g, b, a = it['colour']
                layer = Image.new('RGBA', (w, h), (255, 255, 255, 255))
                tint = [r, g, b, a]
            else:
                src = texture(it['file'])
                if src is None:
                    if it['file'] in ('nil', '') or it['file'].startswith('atlas:'):
                        continue
                    if it['box'][2] > 48 or it['box'][3] > 48:
                        continue            # one of the game's own pictures (proc art, a glow): not drawn
                    src = tile(it['file'], 64, 64)
                c = it.get('coords')
                if c:
                    l, r_, t, b_ = c
                    flip_x, flip_y = l > r_, t > b_
                    crop = (min(l, r_) * src.width, min(t, b_) * src.height, max(l, r_) * src.width, max(t, b_) * src.height)
                    src = src.crop(tuple(round(v) for v in crop))
                    if flip_x: src = src.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                    if flip_y: src = src.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
                if src.width == 0 or src.height == 0:
                    continue
                layer = src.resize((w, h), Image.Resampling.LANCZOS)
                if it.get('desat'):
                    grey = layer.convert('L')
                    layer = Image.merge('RGBA', (grey, grey, grey, layer.getchannel('A')))
                tint = [1, 1, 1, 1]
            v = it.get('vertex')
            if v:
                tint = [tint[i] * v[i] for i in range(4)]
            g = it.get('gradient')
            if g:       # corner colours, multiplied into what the texture already is
                way, lo, hi = g
                grad = Image.new('RGBA', (w, h))
                gd = ImageDraw.Draw(grad)
                steps = h if way == 'VERTICAL' else w
                for i in range(steps):
                    t = i / max(1, steps - 1)
                    # VERTICAL runs from the bottom (first colour) to the top; HORIZONTAL left to right
                    a_, b_ = (hi, lo) if way == 'VERTICAL' else (lo, hi)
                    col = tuple(round(255 * min(1, max(0, a_[k] + (b_[k] - a_[k]) * t))) for k in range(4))
                    if way == 'VERTICAL': gd.line((0, i, w, i), fill=col)
                    else: gd.line((i, 0, i, h), fill=col)
                layer = ImageChops.multiply(layer, grad)
            mult = Image.new('RGBA', (w, h), tuple(round(255 * min(1, max(0, t))) for t in tint[:3]) + (round(255 * min(1, max(0, tint[3] * alpha))),))
            layer = ImageChops.multiply(layer, mult)
        else:
            f = font(it['font'], it['size'] * scale)
            f_w = max(f.getlength(line) for line in it['lines']) if it['lines'] else 0
            layer = Image.new('RGBA', (max(w, round(f_w)) + 6, h + 4), (0, 0, 0, 0))     # letters a hair wider than measured are not cut
            d = ImageDraw.Draw(layer)
            col = tuple(round(255 * c) for c in it['colour'][:3]) + (round(255 * alpha),)
            pitch = it['pitch'] * scale
            top = (h - pitch * len(it['lines'])) / 2
            for i, line in enumerate(it['lines']):
                tw = f.getlength(line)
                w = max(w, 1)
                x = 0 if it['justify'] == 'LEFT' else (w - tw) if it['justify'] == 'RIGHT' else (w - tw) / 2
                d.text((x, top + pitch * i + pitch / 2), line, font=f, fill=col, anchor='lm')
        clip = it.get('clip')
        if clip:
            cx0, cy0, cx1, cy1 = px(clip)
            lx0, ly0 = max(0, cx0 - x0), max(0, cy0 - y0)
            lx1, ly1 = min(layer.width, cx1 - x0), min(layer.height, cy1 - y0)
            if lx1 <= lx0 or ly1 <= ly0:
                continue
            layer = layer.crop((lx0, ly0, lx1, ly1))
            x0, y0 = x0 + lx0, y0 + ly0
        if it.get('blend') == 'ADD':
            base = im.crop((x0, y0, x0 + layer.width, y0 + layer.height))
            black = Image.new('RGBA', layer.size, (0, 0, 0, 255))
            black.alpha_composite(layer)
            lit = ImageChops.add(base, black)
            im.paste(lit, (x0, y0))
        else:
            im.alpha_composite(layer, (max(0, x0), max(0, y0))) if x0 >= 0 and y0 >= 0 else im.alpha_composite(
                layer.crop((max(0, -x0), max(0, -y0), layer.width, layer.height)), (max(0, x0), max(0, y0)))
    return im.convert('RGB')


def render(out, page, key=None, state='', scale=2.0, repo=REPO):
    items, notes = dump(page, key, state, repo)
    paint(items, scale).save(out)
    return notes


if __name__ == '__main__':
    args = sys.argv[1:]
    scale, repo = 2.0, REPO
    if '--scale' in args:
        i = args.index('--scale'); scale = float(args[i + 1]); del args[i:i + 2]
    if '--repo' in args:        # another checkout's Rageborn/ and tests/, drawn with this tool
        i = args.index('--repo'); repo = args[i + 1]; del args[i:i + 2]
    if args and args[0] == '--sheet':
        os.makedirs(args[1], exist_ok=True)
        for page, key, state in PAGES:
            name = '-'.join(x for x in (page, key, state.replace(':', '-')) if x) + '.png'
            sys.stderr.write(render(os.path.join(args[1], name), page, key, state, scale, repo))
    else:
        sys.stderr.write(render(args[0], args[1], args[2] if len(args) > 2 else None, args[3] if len(args) > 3 else '', scale, repo))

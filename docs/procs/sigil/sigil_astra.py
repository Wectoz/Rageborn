"""Rageborn | draw white, tintable proc masks and two contact sheets. Run with OUTDIR."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

SS = 6
AMBER, STEEL, BLOOD, SCARLET = (1,.66,.28), (.78,.84,.95), (.68,.04,.06), (1,.20,.14)
# Placement, tint and UI scale. All lateral masters face left of centre.
PROCS = {
    'overpower': ('L', AMBER, .9), 'revenge': ('R', AMBER, .9),
    'gore_drinker': ('L', BLOOD, .65), 'enrage': ('R', BLOOD, .65),
    'victory_rush': ('T', AMBER, .9), 'interrupt': ('T', SCARLET, .65),
    'battle_shout': ('T', STEEL, .65), 'execute': ('LR', AMBER, 1.25),
    'shield_wall': ('LR', STEEL, .65), 'low_health': ('LR', SCARLET, .9)
}

class Pen:
    """Pressure strokes along cubic splines. Barbs grow in the local tangent frame."""
    def __init__(self, mask, x=0, y=0, sx=1, sy=1, twin=False):
        self.side = mask.width < mask.height
        self.draw = ImageDraw.Draw(mask)
        self.origin = np.array([x,y])
        self.scales = [(sx,sy),(-sx,sy)] if twin else [(sx,sy)]

    def fill(self, points, alpha):
        for scale in self.scales:
            xy = self.origin + np.asarray(points, float) * scale
            if self.side:
                # Offsets are measured from a circular spine through (88,256).
                # At half resolution the player's centre is 150 px beyond x=128.
                xy[:,0] += 340 - np.sqrt(340**2 - (xy[:,1]-256)**2)
            xy *= SS
            self.draw.polygon(np.floor(xy).astype(int).ravel().tolist(), alpha)

    t = np.linspace(0,1,65)[:,None]
    basis = np.hstack(((1-t)**3, 3*t*(1-t)**2, 3*t*t*(1-t), t**3))

    def curve(self, coords):
        ctrl = np.reshape(coords, (-1,2))
        return np.vstack([self.basis @ ctrl[i:i+4] for i in range(0,len(ctrl)-1,3)])

    def shape(self, *coords, a=255):
        """Close a hand-shaped blade or cut a window through it."""
        self.fill(self.curve(coords), a)

    def blade(self, *coords, slots=((.17,.82),), b=()):
        # Open tapered slits between two opposing contours, following their curvature.
        path = self.curve(coords)
        self.fill(path,255)
        self.thorns(path,b,255)
        rail, back = path[:65], path[:64:-1]
        for lo,hi in slots:
            i = np.arange(round(64*lo),round(64*hi)+1)
            t = np.linspace(0,1,len(i))[:,None]
            mid = rail[i]*.48 + back[i]*.52
            cut = (rail[i]-back[i]) * (.378*np.sin(np.pi*t)**.43)
            self.fill(np.vstack((mid+cut,(mid-cut)[::-1])),0)

    def __call__(self, width, *coords, b=(), a=255, end=0):
        path = self.curve(coords)
        d = np.gradient(path, axis=0)
        tangent = d / np.maximum(.001, np.linalg.norm(d,axis=1)[:,None])
        normal = tangent[:,::-1] * [-1,1]
        f = np.linspace(0,1,len(path))[:,None]
        pressure = np.sin(np.pi*f)**.79 * (1-.15*np.sin(2*np.pi*f))
        pressure = end + (1-end)*pressure
        r = normal * (pressure * width/2 + .08)
        self.fill(np.vstack((path+r, (path-r)[::-1])), a)
        self.thorns(path,b,a)

    def thorns(self, path, b, a):
        for pos, size in zip(b[::2], b[1::2]):
            i = round(pos*(len(path)-1))
            d = path[i+1]-path[i-1]
            u = d*abs(size)/max(.001,np.linalg.norm(d))
            v = u[::-1]*[-np.sign(size),np.sign(size)]
            # Draw both cuts of the thorn, then open a fork in the larger ones.
            def cut(*xy):
                return path[i] + (self.basis @ np.reshape(xy,(4,2))) @ np.array([u,v])
            tip = -.56 + .5*np.cos(23*pos + .2*size)
            hook = cut(-1,0, -.05,0, -.12,.36, tip,1)
            heel = cut(.88,0, .04,.02, -.08,.36, tip,1)
            self.fill(np.vstack((hook,heel[::-1],path[i])), a)
            if abs(size) >= 11:
                twig = cut(-.13,.14, -.11,.47, .12,.62, .39,.58)
                fork = cut(.39,.58, .08,.55, -.08,.29, tip*.72,.80)
                self.fill(np.vstack((twig,fork)), a)


# Side paths are drawn in the unrolled strip. Pen.fill bends the entire
# silhouette, including cutouts and the width of every stroke, around the body.
def overpower(m):
    p = Pen(m)
    # Back-swept sabre. Its fuller jumps the leading edge like a bolt.
    p(3.7,87,19, 81,70,72,115,67,180, b=(.57,13), end=.19)
    p(3.5,65,257, 65,284,70,317,74,340, end=.36)
    p(3.6,87,19, 112,132,96,205,104,341, end=.22)
    p.shape(99,98, 91,145,54,201,29,238, 46,232,63,229,82,227,
            67,254,45,286,30,306, 61,277,84,240,108,214,
            93,218,70,220,48,222, 68,188,95,144,99,98)
    # Swept guard, grip and pommel.
    p(5,15,296, 41,375,116,317,147,371, b=(.29,17))
    p.blade(88,339, 73,355,81,453,90,493, 96,438,106,364,88,339,
            slots=((.12,.84),), b=(.36,12))
    p(2.7,66,431, 78,468,94,442,111,439)

def revenge(m):
    p = Pen(m)
    # A riposte. The descending cut turns back on itself into an arrow.
    p(4.5,83,20, 18,138,38,300,86,491, b=(.34,17,.67,12), end=.12)
    p(6,86,491, 127,357,62,210,89,137, b=(.38,-12), end=.4)
    p.shape(130,100, 103,119,90,125,55,123, 64,137,74,141,85,141,
            85,164,97,176,111,185, 98,154,109,130,130,100)
    p.shape(114,120, 104,127,87,132,70,129, 79,136,87,137,95,136,
            91,146,96,162,102,168, 97,150,104,133,114,120, a=0)

def execute(m):
    p = Pen(m,7,0,.78)
    # Broad, bearded crescent axe. The cutting edge runs out into a falling point.
    p(7,99,21, 17,166,19,341,96,490, end=.11, b=(.29,13,.64,13))
    p(3.2,99,21, 48,183,25,325,96,490, b=(.38,-13,.8,11))
    p(4,99,21, 76,141,155,96,155,201, b=(.56,-18))
    p(3.5,155,201, 108,137,81,336,149,287, b=(.76,13))
    p(6,149,287, 146,367,79,384,96,490, b=(.32,14))
    # Skull socket and teeth at the haft.
    p.shape(68,215, 54,189,62,146,103,143, 143,141,161,184,139,210,
            150,221,141,233,130,233, 128,243,125,252,120,258,
            109,261,99,261,90,258, 85,250,83,241,82,232,
            70,232,63,224,68,215)
    p.shape(66,179, 78,131,138,141,145,182, 138,191,121,199,105,202,
            83,197,72,186,66,179,a=0)
    for sign in (-1,1):
        q = Pen(m,7+105*.78,0,sign*.78)
        q.shape(4,207, 16,202,26,196,37,187, 36,220,14,231,4,207,a=0)
        q(5,6,263, 6,255,6,245,8,242,a=0,end=.6)
    p.fill([(97,237),(105,218),(113,237),(105,233)],0)
    p(4,73,407, 77,320,109,362,157,273, b=(.45,-13,.72,12))

def gore_drinker(m):
    # Three strokes with independent entry and exit wounds.
    for x,top,foot in [(44,52,428),(88,16,494),(132,77,461)]:
        p = Pen(m,x,top,1,(foot-top)/440)
        p.blade(0,0, -21,150,-9,265,0,440, 2,267,22,144,0,0,
                slots=((.16,.79),), b=(.28,14,.72,10))

def enrage(m):
    p = Pen(m)
    # A hooked tongue feeds a rolling flame, with an open core at its root.
    p(8,88,19, -13,131,117,148,59,247, b=(.41,15))
    p(7,88,19, 26,124,165,153,98,273)
    p(7,59,247, 66,186,20,190,24,119)
    p(8,24,119, -15,218,69,231,35,327, b=(.35,12))
    p(6,35,327, 42,287,8,280,14,230)
    p(8,14,230, -6,353,72,393,88,489, b=(.51,16))
    p(6,98,273, 128,251,141,221,145,192)
    p(8,145,192, 154,294,76,355,88,489)
    p.blade(92,246, 30,350,68,401,87,458, 101,366,68,349,92,246,
            slots=((.16,.83),))

def shield_wall(m):
    # Mirror the crown. Pinch the inside rim in towards the rib at mid-height.
    p = Pen(m,88,0,twin=True)
    p(4.5,0,26, 4,103,40,143,70,111, end=.28)
    p.shape(0,212, 6,246,23,249,44,252, 27,256,7,258,0,303)
    q = Pen(m)
    q(5,18,110, 41,212,9,300,88,485, end=.25, b=(.24,13,.57,15))
    q(5,158,110, 121,198,145,295,88,485, end=.25)
    q.blade(88,26, 87,166,70,250,88,481, 106,250,89,166,88,26,
            slots=((.14,.46),(.52,.88)))

def low_health(m):
    p = Pen(m,78,256)
    # A weak pulse, with just the R peak reaching into the opening.
    p.fill([(-2,-58),(8,-38),(-19,-24),(33,-8),(-12,10),(-1,37),
            (0,30),(-7,12),(43,-9),(-12,-25),(12,-37),(0,-58)],255)
    for s in (-1,1):
        q = Pen(m,78,256,1,s)
        q(2.6,-1,33 if s>0 else 57, -9,90,-3,156,0,227, end=.13)
        q.shape(-5,75, -6,93,0,98,12,92, 0,102,-4,103,-5,113)

def victory_rush(m):
    p = Pen(m,256,0,twin=True)
    # A healing cross within the victory crown.
    p(5,0,127, 56,126,101,149,130,189, end=.12, b=(.63,-16))
    p(5,0,45, 10,93,36,99,74,70, end=.25)
    p(4.5,74,70, 65,92,60,111,61,136, end=.25)
    p.fill([(0,78),(5,78),(5,92),(19,92),(19,102),(5,102),(5,116),(0,116)],255)

def interrupt(m):
    p = Pen(m,256,0,twin=True)
    # The break in the cast bar isolates the X.
    p(5,31,110, 67,113,98,141,119,169, b=(.46,-13), end=.22)
    p(7,-42,62, -23,98,18,115,36,147)

def battle_shout(m):
    p = Pen(m,256,0,twin=True)
    # Roaring jaws with clear air between the mouth and each echo.
    p.shape(0,47, 28,47,43,57,53,78, 46,81,39,99,35,112,
            32,99,31,87,34,75, 29,64,14,59,0,59)
    p(5,51,78, 45,128,37,149,0,149, end=.45)
    p.shape(0,149, 11,144,22,136,24,117, 34,131,26,146,20,147)
    p(5.5,62,69, 97,87,106,128,73,155)
    p(5,94,82, 145,100,160,151,110,185, b=(.48,-10))

def render(name):
    size = (512,256) if PROCS[name][0]=='T' else (256,512)
    mask = Image.new('L', tuple(n*SS for n in size))
    globals()[name](mask)
    core = mask.resize(size,Image.Resampling.LANCZOS)
    haze = sum(np.asarray(core.filter(ImageFilter.GaussianBlur(r))) * gain
               for r,gain in [(1.1,.19),(3.1,.23),(5,.10)])
    if PROCS[name][1] == BLOOD:
        haze *= 1.45  # compensate for a deep tint at buff scale
    alpha = np.asarray(core) / 255.
    alpha += (1-alpha) * (1-np.exp(-haze/255))
    # Fade the last few levels of haze to zero before the texture boundary.
    y,x = np.ogrid[:size[1],:size[0]]
    edge = np.minimum(np.minimum(x,size[0]-1-x), np.minimum(y,size[1]-1-y))
    alpha *= np.minimum(1,edge/9)
    if PROCS[name][0] == 'T':
        alpha = (alpha + alpha[:,::-1])/2
    art = Image.new('RGBA',size,'white')
    art.putalpha(Image.fromarray(np.rint(255*alpha).astype('uint8')))
    return art

def warrior(im, cx, cy):
    # Back view, pauldrons and a split cloak.
    layer = Image.new('RGBA',(300,444))
    d = ImageDraw.Draw(layer)
    def plate(col, *points):
        for s in (-2,2):
            d.polygon([(150+s*x,222+y*2) for x,y in points],col)
    plate('#090b11',(-1,-98),(7,-96),(12,-90),(12,-75),(9,-71),(14,-62),
          (17,-74),(21,-69),(40,-65),(44,-71),(45,-59),(56,-46),(52,-38),
          (56,-24),(50,-25),(57,-11),(53,8),(45,12),(39,7),(39,-6),(32,-19),
          (28,-3),(37,29),(30,37),(36,73),(34,80),(42,92),(41,98),(20,98),
          (17,94),(11,50),(-1,15))
    plate('#171c25',(-1,-63),(15,-67),(29,-45),(22,-12),(30,29),(43,81),
          (29,68),(28,81),(13,71),(8,76),(-1,72))
    plate('#0d111a',(25,-29),(20,3),(34,72),(20,52),(15,70),(1,66))
    plate('#222935',(0,-58),(22,-53),(0,-31))
    plate('#333742',(0,-97),(8,-95),(13,-86),(10,-87),(6,-93))
    plate('#434450',(14,-62),(18,-74),(21,-69),(41,-65),(50,-54),
          (38,-61),(20,-65),(30,-54))
    plate('#1b1f26',(24,-43),(48,-56),(54,-46),(42,-48))
    plate('#63564a',(0,-49),(6,-54),(0,-39))
    layer = layer.resize((95,140),Image.Resampling.LANCZOS)
    im.paste(layer,(cx-47,cy-70),layer)

def scene(w,h,cy):
    rng = np.random.default_rng(72)
    y,x = np.ogrid[:h,:w]
    ground = cy+62
    fog = np.exp(-((y-ground+95)/175)**2)
    light = (12+36*fog)*(1-.55*((x-w/2)/(w/2))**2)
    sky = Image.fromarray((light[:,:,None]*[.83,1.04,1.34]).astype('uint8'))
    d = ImageDraw.Draw(sky)
    for i,c in enumerate(('#1b2635','#19212c','#141a23')):
        for xx in range(-20,w+60,12):
            foot = ground-80+i*31
            tip = foot-int((.4+abs(xx-w/2)/w)*rng.uniform(40,200))
            d.polygon([(xx-40,foot),(xx,tip),(xx+44,foot)],c)
            for k in range(1,8):
                yy = tip+(foot-tip)*k/9
                d.polygon([(xx,yy-25),(xx-k*4,yy+12),(xx+k*4,yy+12)],c)
    d.rectangle((0,ground-20,w,h),'#1c2028')
    for _ in range(w*2):
        xx,yy = rng.integers(w),rng.integers(ground-27,h)
        d.line((xx,yy,xx+rng.integers(3,68),yy-1),rng.choice(['#2b2c31','#131822']))
    d.ellipse((w//2-60,ground-4,w//2+60,ground+5),'#090b10')
    rgb = np.asarray(sky.filter(ImageFilter.GaussianBlur(2.8))).astype(float)
    for n,gain in ((8,3),(26,2),(92,1.3),(w,1.5)):
        grain = Image.fromarray(rng.normal(size=(n,n)).astype('f')).resize((w,h),Image.Resampling.BICUBIC)
        rgb += np.asarray(grain)[:,:,None]*gain
    rgb += (fog*np.exp(-((x-w/2)/163)**2))[:,:,None]*[13,17,20]
    rgb *= np.clip((h-y)/90,.24,1)[:,:,None]
    im = Image.fromarray(np.clip(rgb,0,255).astype('uint8'))
    warrior(im,w//2,cy)
    return im

COMBOS = [('overpower','execute'), ('execute','enrage','gore_drinker'),
          ('revenge','shield_wall','battle_shout'), ('victory_rush','overpower'),
          ('interrupt','revenge','low_health')]

def overlay(tile, cy, group, assets, blind):
    for name in group:
        place,tint,k = PROCS[name]
        src = assets[name].getchannel('A')
        alpha = src.resize(tuple(round(i*k/2) for i in src.size), Image.Resampling.LANCZOS)
        opacity = .40 if name == 'low_health' else .75
        alpha = alpha.point(lambda a: round(a*opacity))
        color = 'white' if blind else tuple(round(v*255) for v in tint)
        distance = 150*k
        if name == 'low_health' and 'execute' in group:
            distance *= 1.4
        for side in place:
            dx = dict(L=-distance,R=distance,T=0)[side]
            dy = -130*k if side=='T' else 0
            x = round(tile.width/2+dx-alpha.width/2)
            y = round(cy+dy-alpha.height/2)
            mask = alpha.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if side=='R' else alpha
            tile.paste(color,(x,y,x+mask.width,y+mask.height),mask)

def sheet(assets, blind=False):
    names = [(n,) for n in PROCS]
    if blind:
        np.random.default_rng(632).shuffle(names)
        rows = [(names[i:i+2],348,174) for i in range(0,10,2)]
        width = 1104
    else:
        rows = [(names[:4],306,137), (names[4:7],302,180), (names[7:],366,166),
                (COMBOS[:2],366,166), (COMBOS[2:],320,182)]
        width = 1656
    board = Image.new('RGB',(width,sum(h for _,h,_ in rows)),'#080a0e')
    font = ImageFont.load_default(size=15)
    y = 0
    for groups,height,cy in rows:
        w = width//len(groups)
        bg = scene(w-4,height-4,cy)
        for col,group in enumerate(groups):
            tile = bg.copy()
            overlay(tile,cy,group,assets,blind)
            if not blind:
                label = '   +   '.join(n.replace('_',' ').title() for n in group)
                d = ImageDraw.Draw(tile)
                d.text((tile.width//2,tile.height-21),label,font=font,anchor='mm',fill='#dbdce0')
            board.paste(tile,(col*w+2,y+2))
        y += height
    return board

if __name__ == '__main__':
    out = Path(sys.argv[1])
    out.mkdir(exist_ok=True,parents=True)
    assets = {n:render(n) for n in PROCS}
    for name, image in assets.items():
        image.save(out / (name+'.png'))
    sheet(assets).save(out / 'sheet.png')
    sheet(assets,blind=True).save(out / 'sheet_blind.png')

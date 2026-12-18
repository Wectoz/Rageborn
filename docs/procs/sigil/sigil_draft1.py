"""Rageborn | draw white, tintable proc masks and a contact sheet. Run with OUTDIR."""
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
    'victory_rush': ('T', AMBER, .9), 'interrupt': ('T', SCARLET, .9),
    'battle_shout': ('T', STEEL, .65), 'execute': ('LR', AMBER, 1.25),
    'shield_wall': ('LR', STEEL, .65), 'low_health': ('LR', SCARLET, 1.25)
}

class Pen:
    """Pressure strokes along cubic splines. Barbs grow in the local tangent frame."""
    def __init__(self, mask, x=0, y=0, sx=1, sy=1, twin=False):
        self.draw = ImageDraw.Draw(mask)
        self.origin = np.array([x,y])
        self.scales = [(sx,sy),(-sx,sy)] if twin else [(sx,sy)]

    def fill(self, points, alpha):
        for scale in self.scales:
            xy = (self.origin + points * np.array(scale)) * SS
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
            cut = (rail[i]-back[i]) * (.355*np.sin(np.pi*t)**.56)
            self.fill(np.vstack((mid+cut,(mid-cut)[::-1])),0)

    def __call__(self, width, *coords, b=(), a=255):
        path = self.curve(coords)
        d = np.gradient(path, axis=0)
        tangent = d / np.maximum(.001, np.linalg.norm(d,axis=1)[:,None])
        normal = tangent[:,::-1] * [-1,1]
        f = np.linspace(0,1,len(path))[:,None]
        pressure = np.sin(np.pi*f)**.79 * (1-.15*np.sin(2*np.pi*f))
        length = np.linalg.norm(d,axis=1).cumsum()[:,None]
        pressure *= 1 + .07*np.sin(.53*length) + .09*np.cos(.17*length)
        r = normal * (pressure * width/2 + .09)
        self.fill(np.vstack((path+r, (path-r)[::-1])), a)
        # Fine channels leave a bright edge on the broader quills.
        if width >= 3.5:
            groove = path + r*(.19 + .38*np.sin(10*f))
            cutout = r * .46 * np.sin(np.pi*f)**2 * (.74+.26*np.sin(.31*length))
            self.fill(np.vstack((groove+cutout,(groove-cutout)[::-1])), 80)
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

    def lace(self, *coords):
        self(1.6,*coords,b=(.22,5,.31,-7,.57,-5,.68,8,.84,-4),a=221)

    def thread(self, *coords):
        path = self.curve(coords)
        self(.58,*coords,a=167)
        count = round(np.linalg.norm(np.diff(path,axis=0),axis=1).sum()/5)
        for i,pt in enumerate(path[np.linspace(0,len(path)-1,count,dtype=int)][1:-1]):
            size = 1.8 if i%5==2 else 1.05
            self.fill(pt + np.array([(0,-1.7),(.91,0),(0,1.7),(-.91,0)])*size,244)

    def gem(self, x, y, w, h):
        for dx in (-w,w):
            for dy in (-h,h):
                rim = self.curve((0,1.32,.16,.29,.26,.13,1.48,0))
                bevel = self.curve((1.48,0,.74,.01,.29,-.12,0,.71))
                self.fill((x,y)+np.vstack((rim,bevel))*(dx,dy),255)

def overpower(m):
    p = Pen(m)
    p(6,205,20, 167,121,111,170,61,294, b=(.42,-20,.64,13,.83,-29))
    p(2.4,182,91, 157,172,90,207,75,274, b=(.55,-13))
    p.blade(61,294, 95,241,129,249,178,196, 152,253,103,251,61,294)
    p(5.5,178,196, 130,295,58,346,32,492, b=(.25,-15,.52,21,.66,-9))
    p(2.5,107,265, 111,318,40,368,32,492, b=(.43,14))
    p(3,141,136, 94,218,49,194,41,302, b=(.49,26,.59,-11,.78,11))
    p(2,50,253, 73,193,98,251,73,276, b=(.48,11))
    p(3,154,232, 126,284,184,302,105,338, b=(.52,-23,.63,11))
    p(1.7,144,307, 169,274,131,274,125,298)
    p(1.5,65,194, 73,169,112,182,147,99)
    p.lace(115,194, 69,251,119,252,159,223)
    p.lace(69,253, 48,221,113,220,134,148)
    p.lace(111,287, 155,241,160,301,126,336)
    p(1.8,123,258, 81,308,70,268,44,352, b=(.41,12))
    p(1.8,107,175, 140,138,111,135,169,74, b=(.5,12))
    p.lace(60,300, 41,221,81,213,94,180)
    p(1.8,154,182, 149,223,105,203,101,250, b=(.31,-12))
    p.gem(113,225,6,13)

def revenge(m):
    p = Pen(m)
    p(5,165,18, 139,126,37,158,51,313, 62,425,191,400,179,210,
      b=(.19,-17,.3,26,.37,-14,.56,22,.69,31,.81,-18))
    p(3.6,141,85, 91,171,28,296,105,351, 144,379,195,308,179,210,
      b=(.23,-21,.37,11,.67,-17))
    p(4,179,197, 182,242,135,231,123,296, b=(.64,17))
    p(3,178,205, 179,249,217,248,207,313, b=(.67,-12))
    p(2.5,133,273, 164,233,165,289,145,316)
    p(3.6,40,196, 12,308,75,272,48,380, b=(.51,19,.69,-14))
    p(3,44,340, 69,409,146,388,101,491, b=(.41,19,.65,-21))
    p(2,127,392, 143,426,102,447,108,464)
    p(2,171,343, 153,415,75,428,73,381, b=(.41,-11))
    p(2.4,74,223, 80,158,146,164,119,215, b=(.55,-21))
    p(1.6,116,186, 98,154,116,116,136,94)
    p.lace(116,109, 94,153,172,174,100,196)
    p.lace(74,204, 65,267,30,248,35,325)
    p.lace(67,299, 68,383,127,339,121,411)
    p.lace(133,274, 141,256,186,266,180,324)
    p(2,175,276, 208,221,215,295,181,296, b=(.55,-13))
    p(2,60,279, 57,363,112,319,103,372, b=(.57,-13))
    p(1.8,93,412, 63,434,95,460,103,424, b=(.68,11))
    p.gem(104,380,10,19)
    p.gem(179,249,6,14)
    p.thread(58,219, 55,306,117,339,155,293)
    p.lace(63,369, 45,335,59,296,88,328)
    p(1.6,183,321, 182,353,163,358,149,389, b=(.53,-16))
    p(1.7,116,261, 120,222,161,248,175,219, b=(.47,-12))

def execute(m):
    # The hollow brow forms the guard. Leave space below the eyes for the blade.
    p = Pen(m,105,0,twin=True)
    p.blade(76,14, 86,122,16,75,5,158, 28,94,105,130,76,14, slots=((.08,.56),(.59,.9)), b=(.16,8,.27,-9,.35,13,.64,-15,.79,-8,.85,-12))
    p(3,14,138, 64,83,5,82,32,38, b=(.31,-15,.59,19,.78,-8))
    p(2,30,118, 32,70,69,94,58,43, b=(.44,-11,.66,9))
    p(2,75,22, 72,77,32,70,43,108, b=(.51,13))
    p.lace(9,99, 45,131,84,108,91,67)
    p(4,0,24, 2,107,14,109,14,141, b=(.46,-10,.68,-12))
    p(2,2,68, 6,97,46,87,33,117, b=(.6,-7))
    p.blade(0,177, 19,104,64,160,91,110, 63,164,25,132,0,177,
            slots=((.12,.7),(.74,.91)), b=(.18,-11,.38,9,.63,-15,.82,-10))
    p(5,8,207, 11,147,55,178,78,129, b=(.39,-12,.53,10,.75,-8))
    p(4,93,185, 87,123,53,117,18,145, b=(.42,-20,.73,10))
    p(3,79,229, 74,150,56,182,56,136, b=(.49,-15,.71,10))
    p(4,67,140, 37,169,60,182,12,206, b=(.43,16,.68,-12))
    p.lace(81,171, 49,135,48,207,26,226)
    p(2.4,8,194, 37,192,21,172,46,161, b=(.5,-11))
    p.thread(79,192, 69,251,45,263,29,216)
    p.gem(54,241,5,12)
    p(1.7,54,242, 54,254,54,273,54,302, b=(.35,-6))
    p.blade(0,498, 12,320,18,227,41,173, 25,248,32,263,0,498, slots=((.13,.77),), b=(.29,-9,.38,7,.61,-12,.72,-8,.77,-11))
    p(3.2,0,455, 8,330,3,242,22,189, b=(.54,10,.73,-9))
    p(3.3,1,297, 55,272,18,233,51,202, b=(.25,-14,.66,13))
    p.lace(35,272, 9,249,41,218,10,193)
    p(2.5,0,165, 3,189,16,210,0,252, b=(.53,-10))
    p(2,0,356, 4,290,27,320,32,283, b=(.62,13))
    q = Pen(m)
    q.gem(105,144,11,34)
    q.gem(105,225,7,22)
    q.gem(105,297,6,14)

def gore_drinker(m):
    for x,y,k in [(4,9,.93),(55,38,1),(107,99,.82)]:
        p = Pen(m,x,y,.96,k)
        p.blade(136,13, 118,152,-4,177,28,454, 11,220,137,123,136,13,
                slots=((.23,.52),(.55,.78)), b=(.16,13,.22,-10,.33,9,.62,-10,.83,15,.88,7))
        p(5,124,80, 110,156,13,168,15,300, b=(.39,15*k,.62,-11,.79,9))
        p(5,26,411, 7,287,68,295,58,209, b=(.28,-10,.36,16,.64,-15))
        p(3.6,46,317, 50,237,8,263,71,172, b=(.47,-13,.72,8))
        p.lace(76,155, 12,224,70,234,30,272)
        p(3,98,105, 86,153,103,158,58,197, b=(.46,12))

def enrage(m):
    p = Pen(m)
    # A single curling tongue over a split ember. The two outer flames turn back.
    p.blade(113,472, 98,378,214,363,116,194, 242,342,126,393,113,472, b=(.21,11,.34,-14,.68,-13,.82,8))
    p.blade(113,472, 106,399,2,389,45,209, 34,345,127,374,113,472, b=(.18,13,.36,9,.65,-11,.74,12))
    p(6,105,414, 46,317,118,259,59,103, b=(.37,22,.58,-15,.77,17))
    p.blade(89,311, 100,184,199,179,128,18, 236,183,117,185,89,311, b=(.12,12,.31,-10,.64,13,.76,-10))
    p(4,152,242, 160,197,208,186,186,97, b=(.37,-18,.61,20))
    p(4.5,108,236, 122,145,54,143,122,64, b=(.32,21,.58,-16))
    p(4,89,314, 54,249,50,195,66,156, b=(.45,-19,.72,11))
    p(4,42,158, 37,252,4,270,51,359, b=(.39,-14,.7,18))
    p(5,206,214, 242,309,207,323,162,384, b=(.46,-18,.7,16))
    p(4,197,339, 225,284,166,260,184,205, b=(.55,-13))
    p(4,107,395, 147,338,62,326,126,235, b=(.42,-11,.62,13,.79,-10))
    p(4,126,230, 129,288,172,298,128,363, b=(.41,-18,.69,12))
    p.lace(39,271, 87,356,33,359,106,407)
    p.lace(101,193, 113,145,156,146,153,96)
    p.lace(127,403, 161,365,202,363,196,295)
    p.gem(114,352,12,31)

def shield_wall(m):
    p = Pen(m,128,0,.84,1,twin=True)
    p(4.3,0,108, 27,151,72,148,98,93, b=(.61,-18,))
    p.blade(98,93, 70,194,125,280,0,423, 105,271,50,195,98,93, slots=((.12,.41),(.45,.82)))
    p(2.5,99,128, 72,236,131,240,45,361, b=(.25,-14,.49,18,.73,-11))
    p(3,75,138, 46,228,94,254,0,392, b=(.42,-14,.75,12))
    p(3.5,0,127, 31,184,78,130,68,227, b=(.41,-15,.69,14))
    p(3.4,0,363, 41,281,85,218,14,177, b=(.31,-12,.66,16))
    p(5,0,39, 2,171,47,193,51,253, b=(.4,-12,.68,13))
    p(5,0,150, 6,238,24,237,68,240, b=(.55,-14))
    p(4,0,340, 5,253,18,249,67,240, b=(.48,14))
    p(2.5,0,465, 2,393,17,388,23,349)
    p(2.5,20,169, 51,177,66,213,50,239)
    p.lace(3,123, 38,206,88,123,78,242)
    p.lace(4,381, 24,320,0,319,49,265)
    p(2,20,139, 14,111,59,130,68,85, b=(.55,-12))
    p.blade(0,141, 2,208,19,250,0,350, 5,250,1,206,0,141)
    p.blade(0,240, 14,231,51,240,89,240, 46,242,22,251,0,240)
    Pen(m).gem(128,240,13,22)

def low_health(m):
    # Short side fangs spring from the same arch as the central lance.
    for sign in (-1,1):
        p = Pen(m,0,256,1,sign)
        p(5,42,-5, 39,127,137,147,157,226, b=(.24,15,.53,22,.69,-19))
        p(2.6,33,45, 59,142,113,102,131,190, b=(.37,18,.64,-15))
        p.blade(54,85, 110,87,126,117,196,48, 128,93,95,62,54,85, b=(.24,-12,.64,9,.75,-13))
        p(3.3,36,107, 88,125,100,66,196,48, b=(.32,-13,.58,17))
        p.blade(97,144, 143,124,165,184,212,105, 166,150,154,101,97,144, b=(.16,10,.34,-11,.66,-9,.78,-13))
        p(3,108,179, 132,117,159,164,202,116, b=(.42,-20,.67,11))
        p(3,51,82, 61,155,136,96,164,143, b=(.43,-16,.69,9))
        p.lace(84,133, 111,117,93,76,151,87)
        p(4,36,4, 105,4,88,27,220,0, b=(.33,-11,.45,17,.67,-10,.74,9))
        p(3,43,91, 56,34,140,51,220,0, b=(.39,-18,.59,12,.73,-9))
        p(2.6,15,31, 55,49,46,5,109,15, b=(.47,12,.63,-8))
        p.lace(52,78, 99,23,108,68,142,15)
        p(2.2,109,27, 149,31,168,6,201,4, b=(.42,-10))
    Pen(m).gem(44,256,22,44)

def victory_rush(m):
    p = Pen(m,256,0,twin=True)
    p(5,0,169, 79,202,147,121,228,47, b=(.22,-16,.36,20,.62,-21,.79,14))
    p(3.7,218,56, 158,104,97,62,81,142, b=(.35,15,.53,-12,.74,15))
    p(2.3,188,78, 159,107,105,86,110,142, b=(.58,-10))
    p(3,237,107, 177,106,131,177,78,157, b=(.42,-18,.66,10))
    p(2,213,143, 166,134,148,188,105,159)
    p.blade(21,169, 102,152,36,101,113,34, 50,132,131,143,21,169, b=(.23,-12,.26,7,.38,11,.63,-8))
    p(2.6,105,43, 74,65,121,104,70,133, b=(.43,-12,.6,13))
    p(3,71,107, 96,150,16,161,10,109, b=(.51,-12))
    p(4,0,20, 6,119,51,95,24,167, b=(.58,-13,.74,10))
    p(2.4,0,85, 2,134,69,115,39,73)
    p(2.7,1,221, 12,164,92,205,147,162, b=(.27,16,.55,13))
    p(2,1,214, 8,178,42,158,78,175)
    q = Pen(m)
    p.lace(17,105, 61,166,35,189,103,158)
    p.lace(152,136, 108,145,74,104,111,42)
    p.lace(201,74, 144,111,147,62,81,124)
    p(2,116,117, 60,177,142,163,148,123, b=(.46,14))
    p.thread(14,186, 47,226,119,200,135,168)
    p.thread(91,67, 87,120,23,121,14,85)
    p(2,128,157, 145,128,176,156,190,111, b=(.55,13))
    p(1.8,69,166, 69,180,69,211,69,236, b=(.43,-9))
    p.gem(69,204,7,14)
    q.gem(256,154,17,34)
    q.gem(256,213,5,12)

def interrupt(m):
    # The two shears sever a horizontal bar. Its broken ends kick apart.
    p = Pen(m,256,0,twin=True)
    p.blade(106,14, 61,58,27,103,0,110, 30,118,51,93,106,14, b=(.16,-12,.25,6,.34,-9,.7,-11,.83,-8))
    p(3.2,36,133, 16,109,45,100,54,81, b=(.42,-12))
    p(5,105,216, 73,169,42,135,0,114, b=(.36,-16,.62,17,.75,-10))
    p(3,81,203, 61,166,19,153,23,117, b=(.59,-15))
    p(3,46,42, 44,83,11,68,21,110, b=(.27,11,.59,-17))
    p.lace(105,63, 53,74,84,122,30,101)
    p(2,37,161, 41,115,69,119,81,165, b=(.48,-12,.74,8))
    p.shape(239,111, 143,115,120,122,77,91, 91,108,91,111,91,113,
            76,112,58,115,42,119, 121,117,136,136,239,111)
    p.shape(109,114, 139,120,145,119,181,118, 156,124,119,125,109,114, a=0)
    p(3,169,73, 123,85,135,117,86,111, b=(.42,-11,.69,14))
    p(3.4,186,154, 142,151,130,121,90,121, b=(.51,16,.76,-10))
    p.lace(197,102, 138,94,147,138,103,145)
    p(4,0,31, 2,89,13,104,32,114)
    p.shape(0,240, 2,139,19,124,34,114, 9,122,0,127,0,240)
    p(2.6,0,217, 8,160,24,158,30,135, b=(.46,-10))
    p.shape(0,94, 3,105,4,110,15,114, 7,117,4,123,0,136,a=0)
    Pen(m).gem(256,114,13,27)

def battle_shout(m):
    # A resonating crescent with two suspended chimes.
    p = Pen(m,256,0,twin=True)
    p.blade(0,153, 64,149,71,87,27,42, 92,95,63,165,0,163, slots=((.01,.79),), b=(.64,9,.85,-10))
    p(3,0,141, 45,140,51,92,27,42, b=(.41,-14,.66,9))
    p(3.2,0,179, 61,183,86,111,113,83, b=(.39,15,.66,-12))
    p(5,236,86, 145,85,112,117,43,103, b=(.47,12,.69,-16))
    p(3.6,42,113, 95,73,125,133,197,90, b=(.44,-17,.64,13))
    p(3,70,128, 99,107,130,165,185,97, b=(.57,13))
    p.lace(60,102, 110,104,108,66,156,92)
    p.thread(62,140, 88,182,133,167,143,116)
    p.gem(114,156,7,17)
    p(2,114,129, 114,151,114,176,114,198)
    p(3,0,45, 0,87,36,93,0,138, b=(.39,-10,.67,12))
    p(4,0,223, 1,180,4,150,0,104)
    Pen(m).gem(256,178,11,22)

def render(name):
    size = (512,256) if PROCS[name][0]=='T' else (256,512)
    mask = Image.new('L', tuple(n*SS for n in size))
    globals()[name](mask)
    core = mask.resize(size,Image.Resampling.LANCZOS)
    haze = sum(np.asarray(core.filter(ImageFilter.GaussianBlur(r))) * gain
               for r,gain in [(1.3,.31),(4,.39),(9,.42)])
    if PROCS[name][1] == BLOOD:
        haze *= 2.25  # compensate for a deep tint at buff scale
    alpha = np.asarray(core) / 255.
    alpha += (1-alpha) * (1-np.exp(-haze/255))
    # Fade the last few levels of haze to zero before the texture boundary.
    y,x = np.ogrid[:size[1],:size[0]]
    edge = np.minimum(np.minimum(x,size[0]-1-x), np.minimum(y,size[1]-1-y))
    alpha *= np.minimum(1,edge/9)
    if PROCS[name][0] == 'T' or name == 'shield_wall':
        alpha = (alpha + alpha[:,::-1])/2
    if name == 'low_health':
        alpha = (alpha + alpha[::-1])/2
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
    layer = layer.resize((150,222),Image.Resampling.LANCZOS)
    im.paste(layer,(cx-75,cy-111),layer)

def scene(w,h,cy):
    rng = np.random.default_rng(72)
    y,x = np.ogrid[:h,:w]
    ground = cy+98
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
    d.ellipse((w//2-92,ground-7,w//2+92,ground+7),'#090b10')
    rgb = np.asarray(sky.filter(ImageFilter.GaussianBlur(2.8))).astype(float)
    for n,gain in ((8,6),(26,3),(92,2),(w,2.4)):
        grain = Image.fromarray(rng.normal(size=(n,n)).astype('f')).resize((w,h),Image.Resampling.BICUBIC)
        rgb += np.asarray(grain)[:,:,None]*gain
    rgb += (fog*np.exp(-((x-w/2)/163)**2))[:,:,None]*[10,15,20]
    rgb *= np.clip((h-y)/90,.24,1)[:,:,None]
    im = Image.fromarray(np.clip(rgb,0,255).astype('uint8'))
    warrior(im,w//2,cy)
    return im

def sheet(assets):
    combos = [('overpower','execute'), ('execute','enrage','gore_drinker'),
              ('revenge','shield_wall','battle_shout')]
    names = [(n,) for n in PROCS]
    rows = [(names[:4],510,234), (names[4:7],510,348),
            (names[7:],690,325), (combos,690,325)]
    board = Image.new('RGB',(2736,2400),'#07090e')
    font = ImageFont.load_default(size=21)
    y = 0
    for groups,height,cy in rows:
        width = board.width//len(groups)
        bg = scene(width-6,height-6,cy)
        for col,group in enumerate(groups):
            tile, cx = bg.copy(), bg.width//2
            for name in group:
                place,tint,k = PROCS[name]
                src = assets[name].getchannel('A')
                alpha = src.resize(tuple(round(i*k) for i in src.size), Image.Resampling.LANCZOS)
                color = tuple(round(v*255) for v in tint)
                distance = {.65:136, .9:165, 1.25:228}[k]
                if len(group)>1:
                    distance = 293 if name in ('revenge','execute') else 136
                for side in place:
                    x0 = cx+dict(L=-distance,R=distance,T=0)[side]-alpha.width//2
                    y0 = cy-alpha.height//2 if side!='T' else cy-110-alpha.height
                    mask = alpha.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if side=='R' else alpha
                    tile.paste(color,(x0,y0,x0+mask.width,y0+mask.height),mask)
            label = '   +   '.join(n.replace('_',' ').title() for n in group)
            d = ImageDraw.Draw(tile)
            d.text((cx,tile.height-29),label,font=font,anchor='mm',fill='#dbdce0')
            board.paste(tile,(col*width+3,y+3))
        y += height
    return board

if __name__ == '__main__':
    out = Path(sys.argv[1])
    out.mkdir(exist_ok=True,parents=True)
    assets = {n:render(n) for n in PROCS}
    for name, image in assets.items():
        image.save(out / (name+'.png'))
    sheet(assets).save(out / 'sheet.png')

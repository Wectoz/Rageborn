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
    'victory_rush': ('T', AMBER, .75), 'interrupt': ('T', SCARLET, .65),
    'battle_shout': ('T', STEEL, .65), 'execute': ('LR', AMBER, 1.25),
    'shield_wall': ('LR', STEEL, .65), 'low_health': ('LR', SCARLET, .9)
}

class Pen:
    """Pressure strokes along cubic splines. Barbs grow in the local tangent frame."""
    def __init__(self, mask, x=0, y=0, sx=1, sy=1, twin=False):
        self.side = mask.width < mask.height
        self.fine = getattr(mask, "fine", 1)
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
        weight = width + (self.fine-1)*min(width, 2.8)
        r = normal * (pressure * weight/2 + .13)
        self.fill(np.vstack((path+r, (path-r)[::-1])), a)
        # Fine channels leave a bright edge on the broader quills.
        if width >= 3.5:
            groove = path + r*(.19 + .38*np.sin(10*f))
            cutout = r * .46 * np.sin(np.pi*f)**2 * (.74+.26*np.sin(.31*length))
            self.fill(np.vstack((groove+cutout,(groove-cutout)[::-1])), 66)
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
        self(1.85,*coords,b=(.14,4,.32,-9,.41,-4,.64,10,.86,-5),a=235)

    def thread(self, *coords):
        path = self.curve(coords)
        self(1.12,*coords,a=198)
        # Hang clusters on arc length, even where a whip doubles back.
        dist = np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
        spacings = np.cumsum([4,5,7,8,5,4,6])
        for start in np.arange(0,dist[-1],spacings[-1]):
            for d,weight in zip(start+spacings,(1,1.45,3,1.4,.84,1.12,1.8)):
                if d >= dist[-1]-2: break
                pt = path[np.searchsorted(dist,d)]
                self.fill(pt + np.array([(0,-1.85),(1,0),(0,1.85),(-1,0)])*weight*self.fine**.5,255)

    def gem(self, x, y, w, h):
        for dx in (-w,w):
            for dy in (-h,h):
                rim = self.curve((0,1.32,.16,.29,.26,.13,1.48,0))
                bevel = self.curve((1.48,0,.74,.01,.29,-.12,0,.71))
                self.fill((x,y)+np.vstack((rim,bevel))*(dx,dy),255)

    def pin(self, x, y, length):
        """A jewelled needle piercing a crossing."""
        self(2.2,x,y-length*.3, x-1,y,x,y+length*.18,x,y+length, b=(.57,-6))
        self.gem(x,y,7,15)
        self.gem(x,y+length*.47,4,8)

# The strip bends at fill time. x=88 is the spine, positive x faces the player.
def overpower(m):
    p = Pen(m,42,0,.94)
    # A broken lightning edge. The two long cuts overshoot the Z in opposite directions.
    p(8,99,12, 127,121,50,175,43,265, b=(.31,-21,.45,9,.71,-26,.84,10))
    p.blade(99,12, 125,130,73,152,43,265, 33,158,94,152,99,12,
            slots=((.13,.53),(.58,.85)), b=(.23,10,.63,-13))
    p(3.2,106,65, 84,172,10,110,24,235, b=(.38,23,.66,12))
    p(2,56,228, 70,140,132,161,124,80, b=(.35,-12,.57,9))
    p.lace(89,107, 121,184,30,145,59,228)
    p.lace(31,174, 42,134,93,163,91,76)
    p.blade(43,265, 71,203,121,232,181,173, 139,252,95,232,43,265,
            slots=((.11,.48),(.55,.9)), b=(.36,-12,.65,19,.83,-8))
    p(9,181,173, 124,290,39,329,72,498, b=(.25,-13,.48,19,.71,-10))
    p(3.4,137,231, 118,329,20,324,72,498, b=(.43,14,.62,-11))
    p(3.7,87,250, 69,311,44,274,40,362, b=(.43,18,.52,-11,.77,9))
    p(2.4,42,292, 45,247,101,267,59,307, b=(.46,12))
    p(3.5,153,216, 103,309,201,293,109,365, b=(.45,-26,.61,11))
    p(2.1,129,354, 168,296,106,295,115,336)
    p(2.5,90,387, 131,333,88,339,110,283, b=(.49,14,.73,-9))
    p.lace(109,275, 147,239,160,301,126,336)
    p.lace(46,345, 43,290,111,332,100,231)
    p(2.2,68,421, 76,360,114,381,99,316, b=(.53,-14))
    p(2,145,172, 142,225,95,178,83,238, b=(.33,-12))
    p.thread(41,210, 62,164,85,227,132,190)
    p.gem(106,222,10,21)
    p.pin(89,356,64)
    p(2.6,72,498, 65,413,116,412,95,348, b=(.42,-14,.62,8))
    p.lace(148,279, 128,353,66,302,89,382)
    p(2.3,124,80, 78,161,46,87,56,214, b=(.36,11,.59,-17))
    p.gem(61,131,5,12)
    p.thread(49,286, 53,356,88,368,127,308)

def revenge(m):
    p = Pen(m,0,0,.88)
    # The outer rail turns under the hanging chain and doubles back into a hooked spear.
    p(7.8,94,13, 49,135,13,202,26,300, 41,412,135,355,113,196,
      b=(.13,-17,.21,24,.37,-16,.56,22,.69,28,.81,-17))
    p(4,64,69, 34,159,8,268,67,320, 107,355,128,280,113,196,
      b=(.23,-21,.37,11,.67,-17,.86,11))
    p.blade(113,169, 105,215,59,199,57,263, 79,212,125,247,113,169,
            slots=((.15,.84),), b=(.31,13,.76,-16))
    p(3.7,113,169, 114,228,143,219,125,280, b=(.65,-10))
    p(3.1,62,243, 86,199,111,260,72,279, b=(.57,-13))
    p(3.8,18,161, -3,289,58,265,23,390, b=(.51,12,.69,-14))
    p(4.8,22,307, 30,414,135,372,89,498, b=(.41,23,.65,-21))
    p(2.6,104,354, 136,417,89,423,89,498, b=(.38,-14))
    p(3.2,125,289, 114,400,34,441,47,359, b=(.43,-11,.7,16))
    p(3.5,31,223, 45,149,110,146,85,206, b=(.5,-23))
    p(2.4,91,188, 46,149,104,111,95,55, b=(.64,-15))
    p.lace(59,95, 50,148,128,144,63,193)
    p.lace(36,186, 44,255,-1,205,15,298)
    p.lace(39,296, 57,363,126,339,81,402)
    p.lace(71,246, 93,213,142,250,101,292)
    p(2.5,109,243, 143,207,141,264,111,273, b=(.53,-8))
    p(2.4,41,270, 30,351,81,292,76,366, b=(.59,-15))
    p(2.7,77,386, 11,417,82,485,86,418, b=(.66,16))
    p.gem(76,349,12,25)
    p.gem(113,221,7,18)
    p.thread(25,209, 34,302,90,314,91,244)
    p.lace(38,378, 10,348,47,277,59,316)
    p(2.6,131,288, 104,339,156,334,92,383, b=(.52,-17))
    p(2.3,42,202, 71,138,99,218,110,135, b=(.47,-13))
    p(2.6,107,48, 23,137,87,95,32,202, b=(.31,-17,.57,15))
    p(2.3,114,427, 67,473,53,400,94,342, b=(.52,12))
    p.pin(54,151,66)
    p.thread(37,355, 80,441,113,376,121,322)

def execute(m):
    p = Pen(m,88,0,.95,twin=True)
    # Slotted antlers and the median spike rise from the mask's brow.
    p.blade(52,12, 66,114,4,78,7,185, 20,98,98,137,52,12,
            slots=((.07,.52),(.57,.91)), b=(.17,8,.28,-10,.4,16,.71,-13,.85,-8))
    p(3.4,9,175, 53,103,-4,109,23,37, b=(.37,-14,.62,11,.78,-8))
    p(2.4,24,139, 22,86,67,124,39,51, b=(.45,-12,.69,8))
    p(2,52,17, 47,97,8,66,34,124, b=(.47,11))
    p.lace(7,112, 42,141,88,105,73,51)
    p(4.8,0,20, 2,107,13,113,8,173, b=(.43,-8,.66,-12))
    p(2,1,69, 3,96,39,96,24,140, b=(.62,-10))
    p.blade(0,201, 13,139,50,175,68,117, 60,186,23,149,0,201,
            slots=((.13,.67),(.73,.92)), b=(.21,-11,.43,10,.62,-16,.82,-9))
    p(4,73,229, 77,149,42,138,15,160, b=(.42,-18,.73,10))
    p(3.4,69,262, 63,179,42,181,47,146, b=(.46,-14,.71,10))
    p.lace(72,203, 47,146,52,224,31,246)
    p(2.7,64,180, 55,215,92,203,62,248, b=(.45,-13,.69,10))
    p.thread(73,207, 72,269,41,276,36,224)
    p.pin(57,252,84)
    # The long descending blade splits into tendrils around the jaw.
    p.blade(0,501, 6,335,14,266,44,215, 26,286,38,319,0,501,
            slots=((.07,.53),(.54,.94)), b=(.27,-8,.38,9,.57,-13,.74,-9,.82,-12))
    p(3.4,0,470, 9,329,0,284,29,234, b=(.49,9,.73,-10))
    p(3.6,1,325, 66,303,7,260,55,216, b=(.28,-16,.64,13))
    p.lace(51,265, 22,222,41,315,3,290)
    p(2.6,0,365, 3,319,56,358,37,278, b=(.46,-16,.69,10))
    p(2.1,10,389, 33,316,54,377,46,288, b=(.6,-14))
    p.thread(17,287, 36,336,59,303,57,253)
    # Hollow sockets under hooked brows. The fangs continue into the fuller.
    p.shape(0,209, 12,170,41,181,52,150, 43,184,49,202,36,215,
            49,212,37,232,25,229, 19,245,21,258,13,270,
            14,231,4,242,5,231, 6,222,0,215,0,209)
    p.shape(5,207, 16,188,32,195,41,177, 38,206,25,224,5,207,a=0)
    p.shape(4,233, 13,234,10,253,4,263, 5,253,2,248,4,233)
    p(2.6,3,202, 14,180,48,185,55,160, b=(.43,-9))
    p(2.6,0,267, 9,291,6,328,0,352, b=(.43,-9))
    p.shape(31,209, 20,226,11,214,14,252, 17,223,27,228,31,209,a=0)
    p.shape(12,214, 6,223,12,231,10,243, 17,222,10,228,12,214,a=0)
    p.shape(5,203, 15,182,37,187,46,165, 34,190,20,180,5,203,a=0)
    p.gem(32,219,5,10)
    p(2.7,0,181, 9,117,43,146,64,115, b=(.42,-14,.73,10))
    p.shape(0,304, 9,330,3,368,0,405, 2,351,3,337,0,304,a=0)
    p(2.1,9,65, 27,151,82,102,72,148, b=(.52,-13,.71,10))
    p.thread(10,154, 34,107,61,176,65,81)
    p(2.1,41,303, 27,360,11,333,3,443, b=(.27,12,.6,-8))
    q = Pen(m)
    for y,w,h in ((168,10,30),(286,7,20),(327,8,21)):
        q.gem(88,y,w,h)

def gore_drinker(m):
    # Three distinct rakes. Stagger the wounds and let their tails run clear.
    for x,top,foot,hook,k in [(40,36,423,26,.92),(102,12,499,9,1.06),(167,86,463,30,.97)]:
        p = Pen(m,x,top,k,(foot-top)/440)
        p.blade(hook,0, 23,119,-31,195,-7,440, 2,236,50,128,hook,0,
                slots=((.1,.39),(.42,.84)), b=(.16,16,.29,-15,.41,9,.64,-9,.82,18,.89,7))
        p(5,hook-3,45, 19,117,-41,153,-23,294, b=(.38,19,.62,-13,.79,9))
        p(5,-9,398, -30,267,32,319,20,182, b=(.27,-12,.39,18,.64,-15))
        p(3.5,6,311, 21,239,-32,246,7,152, b=(.45,-13,.72,8))
        p.lace(2,157, -39,235,40,208,10,269)
        p(3.6,hook-4,38, -15,129,57,112,16,197, b=(.41,16,.69,-13))
        p(2.9,-8,379, -32,305,23,332,16,248, b=(hook/54,-15,.72,12))
        p.gem(-5,182+hook,8,21)

def enrage(m):
    p = Pen(m,9)
    # Three turns of flame. The ember's two edges braid through the central tongue.
    p.blade(105,496, 54,376,193,356,122,198, 211,335,75,400,105,496,
            slots=((.12,.29),(.34,.89)), b=(.21,17,.31,-18,.68,-16,.81,12))
    p.blade(105,496, 63,402,-2,391,24,207, 31,337,107,397,105,496,
            b=(.17,16,.37,11,.59,-18,.74,12))
    p(7,84,431, 3,327,138,246,31,83, b=(.37,24,.58,-18,.77,22))
    p.blade(60,313, 42,191,177,172,90,13, 202,155,70,201,60,313,
            slots=((.09,.72),(.76,.92)), b=(.13,18,.29,-12,.64,16,.78,-17))
    p(5.2,122,224, 120,189,202,185,158,73, b=(.36,-21,.61,23))
    p(5,81,241, 97,161,6,153,67,53, b=(.34,22,.59,-16))
    p(4.3,61,312, 28,270,25,196,48,148, b=(.45,-17,.72,11))
    p(4,26,154, 41,250,-25,272,45,369, b=(.38,-15,.7,15))
    p(6,186,192, 230,284,163,321,135,391, b=(.46,-21,.7,18))
    p(4.8,171,332, 202,264,126,250,176,154, b=(.56,-18))
    p(5.6,92,409, 117,345,10,306,117,214, b=(.42,-16,.6,13,.79,-12))
    p(5,117,214, 75,300,175,300,93,409, b=(.41,-21,.69,15))
    p.lace(21,259, 70,355,16,361,84,426)
    p.lace(84,206, 93,156,133,134,99,72)
    p.lace(91,421, 103,380,177,355,164,295)
    p(3.2,47,334, -2,181,160,262,103,105, b=(.32,15,.71,-17))
    p.thread(46,189, 78,131,96,164,93,85)
    p.gem(92,336,16,42)
    p(3.5,120,159, 134,94,58,87,90,13, b=(.33,17,.51,-13))
    p(3.5,89,354, 28,269,142,233,97,306, b=(.4,-12))
    p.gem(146,182,8,21)
    p(3.6,151,371, 235,276,150,263,211,217, b=(.53,-17))
    p(3,105,496, 41,397,170,401,138,295, b=(.68,16))

def shield_wall(m):
    p = Pen(m,88,0,.96,twin=True)
    # Scalloped shoulders, fluted ribs and a locking cross on the central boss.
    p(5,0,79, 14,145,56,143,76,79, b=(.57,-19,))
    p.blade(76,79, 48,217,102,379,0,468, 80,356,26,193,76,79,
            slots=((.08,.41),(.45,.87)), b=(.23,-10,.57,10,.75,-9))
    p(3.5,82,117, 68,217,99,304,34,422, b=(.24,-13,.49,14,.73,-13))
    p(3.6,59,130, 9,205,90,309,0,436, b=(.44,-14,.72,14))
    p(3.7,0,105, 26,180,61,130,53,229, b=(.41,-14,.69,12))
    p(3.7,0,395, 36,284,69,219,11,168, b=(.32,-12,.65,13))
    p(5,0,15, 2,165,39,185,42,264, b=(.4,-12,.68,13))
    p(5,0,154, 7,238,24,237,62,244, b=(.55,-13))
    p(4.5,0,351, 5,260,18,256,61,244, b=(.48,13))
    p(3,0,500, 1,422,13,401,21,368)
    p(2.6,15,160, 48,177,53,211,41,241)
    p.lace(2,105, 36,190,65,112,59,236)
    p.lace(7,404, 28,318,1,338,43,275)
    p(2.5,14,132, 11,97,49,121,52,66, b=(.55,-11))
    p.blade(0,101, 2,209,22,251,0,396, 5,255,1,206,0,101)
    p.blade(0,244, 14,227,51,244,73,244, 48,247,22,262,0,244)
    p.shape(0,189, 4,224,14,239,41,244, 10,250,6,262,0,305,a=0)
    p.thread(1,92, 26,121,45,95,51,77)
    p.pin(59,243,64)
    p(2.4,4,460, 28,365,55,391,62,260, b=(.37,11,.8,-9))
    p.thread(11,352, 19,322,37,360,61,305)
    for w,h in ((24,44),(7,16)):
        Pen(m).gem(88,244,w,h)

def low_health(m):
    # Two inward hooks and the attenuated point of the old central lance.
    for sign in (-1,1):
        p = Pen(m,145,256,1,sign)
        p(2.6,0,-13, -7,67,7,143,-13,229, b=(.39,-16,.71,-9))
        p.shape(-2,-2, 26,0,30,3,44,0, 27,8,7,-4,-1,34)
        p(1.7,-8,63, 2,28,20,29,25,11)
    Pen(m).gem(145,256,7,17)

def victory_rush(m):
    p = Pen(m,256,0,twin=True)
    # The wings fold down around the crown. Its highest spires cradle a cross.
    p(5.5,0,139, 66,76,151,134,242,171, b=(.22,-16,.36,20,.62,-24,.79,16))
    p(4.2,242,171, 168,108,159,38,82,130, b=(.35,21,.53,-12,.74,15))
    p(2.8,201,125, 165,115,137,68,107,130, b=(.58,-13))
    p.blade(237,218, 183,146,153,148,76,121, 145,168,173,143,237,218,
            slots=((.14,.79),), b=(.23,-15,.36,12,.69,-19))
    p(3,215,223, 157,152,128,211,95,137, b=(.35,16,.67,-13))
    p.blade(25,130, 113,121,30,74,100,21, 54,104,137,119,25,130,
            slots=((.12,.47),(.52,.9)), b=(.21,-13,.34,8,.49,12,.73,-9))
    p(3,95,28, 62,48,107,99,66,119, b=(.43,-12,.6,13))
    p(3.2,76,72, 81,115,23,128,13,91, b=(.51,-12))
    p(4.5,0,10, 8,72,63,59,25,128, b=(.58,-13,.74,10))
    p(2.7,23,94, 60,85,40,59,76,41)
    p(3,0,185, 13,124,85,176,160,163, b=(.28,14,.55,13))
    p(2.4,0,183, 15,142,39,113,91,131)
    p.lace(21,101, 61,135,38,172,111,135)
    p.lace(147,114, 100,139,63,93,99,29)
    p.lace(210,139, 149,106,149,43,92,102)
    p(2.3,111,86, 63,143,125,147,153,113, b=(.46,14))
    p.thread(17,154, 53,196,126,185,150,149)
    p.thread(91,48, 77,81,39,65,21,47)
    p(2.2,135,141, 181,118,175,169,216,185, b=(.55,13))
    p(3,239,131, 175,125,152,49,108,79, b=(.4,-19,.72,12))
    p(2,181,156, 116,184,113,117,57,132, b=(.47,-13))
    p(2.8,47,105, 54,74,16,67,48,31, b=(.45,12))
    p.pin(87,179,60)
    p.gem(158,112,8,17)
    p.shape(0,43, 9,57,6,63,6,71, 13,72,19,72,29,77,
            17,84,13,82,6,83, 6,95,6,101,0,113)
    p.shape(0,54, 2,67,1,71,3,77, 1,80,2,88,0,102,a=0)
    q = Pen(m)
    q.gem(256,135,14,24)
    q.gem(256,173,5,12)

def interrupt(m):
    # The shears cross in a hollow star. The severed bar recoils down the arch.
    p = Pen(m,256,0,twin=True)
    p.blade(112,14, 52,34,31,79,0,90, 44,98,65,53,112,14,
            slots=((.11,.48),(.54,.91)), b=(.16,-12,.25,6,.34,-9,.7,-11,.83,-8))
    p(3.6,38,111, 16,83,50,78,59,60, b=(.42,-12))
    p.blade(116,212, 67,136,36,103,0,90, 44,91,92,151,116,212,
            slots=((.19,.47),(.52,.85)), b=(.19,-17,.36,11,.69,-15,.81,12))
    p(4,84,185, 66,146,19,128,23,94, b=(.39,14,.62,-19))
    p(3.4,46,22, 44,60,11,45,21,85, b=(.27,11,.59,-17))
    p.lace(109,49, 53,55,84,98,30,78)
    p(2.6,38,145, 41,96,72,107,87,148, b=(.48,-12,.74,8))
    p.shape(242,179, 172,116,119,124,84,69, 92,90,89,95,92,99,
            74,94,63,94,48,94, 138,112,145,164,242,179)
    p.shape(102,106, 145,125,164,127,218,167, 162,145,134,123,102,106,a=0)
    p(3.8,196,95, 137,69,141,130,91,102, b=(.4,-17,.71,14))
    p(4.1,187,190, 132,171,157,122,93,108, b=(.51,20,.76,-10))
    p.lace(216,135, 155,75,142,153,91,141)
    p(4,0,18, 2,67,13,80,32,90)
    p.shape(0,173, 4,118,19,99,34,90, 8,97,0,106,0,173)
    p(3.8,0,161, 8,129,24,133,31,109, b=(.46,-12))
    p.shape(0,69, 3,81,4,86,15,90, 7,93,4,99,0,111,a=0)
    p(3,224,145, 153,99,176,77,111,118, b=(.36,14,.61,-13))
    p(2.3,136,188, 94,153,129,111,65,99, b=(.46,-13))
    p.gem(144,126,8,17)
    p(2.7,55,182, 63,125,95,149,69,101, b=(.48,-12,.71,15))
    p(2.8,102,30, 65,95,88,54,49,103, b=(.33,13,.55,-16))
    Pen(m).gem(256,90,13,26)

def battle_shout(m):
    p = Pen(m,256,0,twin=True)
    # A roaring maw inside the crescent. The echoes carry its chimes outwards.
    p.blade(0,137, 65,132,79,71,36,22, 104,83,63,151,0,150,
            slots=((.03,.82),), b=(.39,12,.65,9,.85,-10))
    p(3.4,0,125, 45,125,62,72,36,22, b=(.43,-12,.71,9))
    p(3.7,0,161, 67,164,92,96,100,66, b=(.39,15,.66,-12))
    p.shape(0,33, 17,33,39,45,48,63, 39,68,31,89,29,101,
            24,94,22,79,27,64, 21,53,8,57,0,52)
    p.shape(6,39, 20,42,40,52,40,64, 31,53,18,50,6,39,a=0)
    p.shape(0,130, 10,125,16,118,19,99, 29,108,24,120,21,126,
            13,130,8,130,0,130)
    p(3.5,0,15, 6,37,44,21,52,69, b=(.46,-9))
    p(3,0,178, 1,160,5,144,0,119)
    # Weave the old wing through two receding waves. Leave the throat open.
    p.blade(77,28, 140,63,130,127,76,165, 111,117,118,70,77,28,
            slots=((.16,.83),), b=(.27,-16,.68,-18))
    p(4.5,123,49, 193,89,169,152,126,178, b=(.35,-18,.66,16))
    p(4.3,154,58, 227,104,219,168,155,191, b=(.41,-17,.65,19))
    p(5.4,240,145, 172,102,116,119,49,86, b=(.27,-16,.47,14,.69,-21))
    p(3.9,42,109, 109,63,149,150,240,145, b=(.44,-17,.64,13))
    p(3.4,74,119, 106,114,128,188,195,139, b=(.57,16))
    p.lace(56,91, 126,121,107,49,168,91)
    p(3.2,182,70, 227,104,235,167,184,188, b=(.41,16,.63,-19))
    p(2.6,87,140, 113,161,165,105,140,77, b=(.59,14))
    p.gem(167,120,8,19)
    p.thread(62,126, 85,195,144,191,167,141)
    p.pin(114,173,67)
    p(2.8,0,174, 4,147,31,161,35,104, b=(.49,-12))
    p.lace(31,35, 83,81,22,82,51,122)
    Pen(m).gem(256,151,11,20)

def render(name):
    size = (512,256) if PROCS[name][0]=='T' else (256,512)
    mask = Image.new('L', tuple(n*SS for n in size))
    mask.fine = {.65:1.42,.75:1.26,.9:1.14,1.25:1.0}[PROCS[name][2]]
    globals()[name](mask)
    core = mask.resize(size,Image.Resampling.LANCZOS)
    haze = sum(np.asarray(core.filter(ImageFilter.GaussianBlur(r))) * gain
               for r,gain in [(.85,.38),(2.8,.4),(6,.32)])
    if PROCS[name][0] == 'T':
        haze *= .68
    if PROCS[name][1] == BLOOD:
        haze *= 1.72
        core = core.point(lambda v: 255*(v/255)**.66)  # Lift fine red strokes without widening the glow.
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

#!/usr/bin/env python3
"""Shield Wall drawn by hand as SVG (no image model): one big iron shield in front of a curved
wall of iron plate. Writes the four themed pieces into ../shieldWall/.
Drawn for additive blending: dark interior, shape carried by hard bright rims."""
import math, os, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "shieldWall")
SX = -415          # shield centre, in units from the centre of the wall's outer curve
R = 280            # shield radius

def polar(r, deg, cx=0, cy=0):
    a = math.radians(deg)
    return cx + r * math.cos(a), cy + r * math.sin(a)

def art(detail):
    p = []
    # the wall: a crescent of iron plate, tips at (-243, +-656)
    wall = "M-243,-656 A700,700 0 0 0 -243,656 A860,860 0 0 1 -243,-656 Z"
    p.append(f'<path d="{wall}" fill="url(#plate)" stroke="url(#edge)" stroke-width="9" stroke-linejoin="round"/>')
    p.append(f'<clipPath id="w"><path d="{wall}"/></clipPath><g clip-path="url(#w)">')
    for deg in range(118, 243, 13):                      # seams between the plates
        x1, y1 = polar(560, deg); x2, y2 = polar(720, deg)
        p.append(f'<line x1="{x1:.0f}" y1="{y1:.0f}" x2="{x2:.0f}" y2="{y2:.0f}" stroke="#000" stroke-width="10"/>')
        p.append(f'<line x1="{x1:.0f}" y1="{y1 + 6:.0f}" x2="{x2:.0f}" y2="{y2 + 6:.0f}" stroke="#aeb4bb" stroke-width="3" opacity=".7"/>')
    p.append('<path d="M-243,-656 A700,700 0 0 0 -243,656" fill="none" stroke="#f4f6f8" stroke-width="5" transform="translate(9,0)" opacity=".55"/></g>')
    if detail:
        for deg in [d + 6.5 for d in range(118, 235, 13)]:   # one rivet per plate
            x, y = polar(672, deg)
            p.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="9" fill="url(#rivet)"/>')
    # the shield
    p.append(f'<g transform="translate({SX},0)">')
    p.append(f'<circle r="{R + 16}" fill="#000"/>')                                   # cuts the wall away behind it
    p.append(f'<circle r="{R - 6}" fill="url(#face)"/>')
    p.append(f'<circle r="{R - 22}" fill="none" stroke="url(#rim)" stroke-width="44"/>')
    p.append(f'<circle r="{R}" fill="none" stroke="#f7f9fb" stroke-width="7"/>')
    p.append(f'<circle r="{R - 46}" fill="none" stroke="#dfe3e8" stroke-width="4" opacity=".9"/>')
    # concentric hammered bands: it must read as a solid disc, not a ring or a wheel
    for r, op in ((R - 80, .5), (R - 125, .35), (R - 165, .25)):
        p.append(f'<circle r="{r}" fill="none" stroke="#000" stroke-width="7" opacity=".8"/><circle r="{r - 6}" fill="none" stroke="#e3e7eb" stroke-width="3" opacity="{op}"/>')
    p.append(f'<path d="M{-(R-60)},-30 A{R-60},{R-60} 0 0 1 30,{-(R-60)} L18,-95 A100,100 0 0 0 -95,-18 Z" fill="#fff" opacity=".22"/>')   # sheen across the face
    p.append('<circle r="84" fill="#000"/><circle r="74" fill="url(#boss)" stroke="#f1f3f5" stroke-width="6"/>')
    p.append('<ellipse cx="-24" cy="-28" rx="22" ry="13" fill="#fff" opacity=".9" transform="rotate(-40 -24 -28)"/>')
    # the light catching the rim, upper left; a duller return lower right
    a1, a2 = polar(R - 22, 200), polar(R - 22, 285)
    p.append(f'<path d="M{a1[0]:.0f},{a1[1]:.0f} A{R - 22},{R - 22} 0 0 1 {a2[0]:.0f},{a2[1]:.0f}" fill="none" stroke="#fff" stroke-width="16" stroke-linecap="round" opacity=".95"/>')
    b1, b2 = polar(R - 22, 30), polar(R - 22, 80)
    p.append(f'<path d="M{b1[0]:.0f},{b1[1]:.0f} A{R - 22},{R - 22} 0 0 1 {b2[0]:.0f},{b2[1]:.0f}" fill="none" stroke="#cfd5db" stroke-width="8" stroke-linecap="round" opacity=".6"/>')
    if detail:
        for deg in range(0, 360, 30):
            x, y = polar(R - 22, deg + 15)
            p.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="11" fill="url(#rivet)" stroke="#000" stroke-width="3"/>')
        for x1, y1, x2, y2, w in [(-150, -120, -60, -150, 3), (60, 110, 170, 60, 4), (-120, 90, -90, 170, 3), (90, -170, 130, -110, 2)]:
            p.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#e8ebee" stroke-width="{w}" stroke-linecap="round" opacity=".75"/>')
        p.append('<path d="M120,-40 l26,-14 l-8,22 l24,4 l-30,10 z" fill="#000" stroke="#d5dade" stroke-width="3"/>')   # a dent
    p.append('</g>')
    return "".join(p)

DEFS = '''<defs>
<linearGradient id="plate" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#565b62"/><stop offset=".45" stop-color="#1d1f22"/><stop offset="1" stop-color="#3b3f45"/></linearGradient>
<linearGradient id="edge" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#eef1f4"/><stop offset=".5" stop-color="#7d838b"/><stop offset="1" stop-color="#c3c8ce"/></linearGradient>
<linearGradient id="rim" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e9edf0"/><stop offset=".35" stop-color="#8a9098"/><stop offset=".7" stop-color="#3a3d42"/><stop offset="1" stop-color="#7a8088"/></linearGradient>
<linearGradient id="strap" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9aa0a8"/><stop offset=".5" stop-color="#2c2f33"/><stop offset="1" stop-color="#5d6269"/></linearGradient>
<radialGradient id="face" cx=".32" cy=".28" r=".9"><stop offset="0" stop-color="#aab0b7"/><stop offset=".45" stop-color="#5b6068"/><stop offset="1" stop-color="#1b1d20"/></radialGradient>
<radialGradient id="boss" cx=".36" cy=".32" r=".8"><stop offset="0" stop-color="#f3f5f7"/><stop offset=".3" stop-color="#8f959d"/><stop offset="1" stop-color="#15161a"/></radialGradient>
<radialGradient id="rivet" cx=".35" cy=".3" r=".8"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#a7adb5"/><stop offset="1" stop-color="#2a2c30"/></radialGradient>
<filter id="bloom" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="14"/></filter>
<filter id="old" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".012 .03" numOctaves="2" seed="7"/><feDisplacementMap in="SourceGraphic" scale="34" xChannelSelector="R" yChannelSelector="G"/><feGaussianBlur stdDeviation="5"/><feComponentTransfer><feFuncR type="gamma" exponent=".8"/><feFuncG type="gamma" exponent=".8"/><feFuncB type="gamma" exponent=".8"/></feComponentTransfer></filter>
</defs>'''

def piece(name, w, h, place, legacy):
    body = art(detail=not legacy)
    layers = f'<g filter="url(#bloom)" opacity=".45">{body}</g>{body}'      # a little light spilling off the bright edges
    if legacy:
        layers = f'<g filter="url(#old)">{layers}</g>'
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{DEFS}<rect width="{w}" height="{h}" fill="#000"/><g transform="{place}">{layers}</g></svg>'
    page = os.path.join(HERE, ".p.html")
    open(page, "w").write(f'<body style="margin:0;background:#000">{svg}</body>')
    out = os.path.abspath(os.path.join(OUT, name))
    subprocess.run(["google-chrome", "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
                    f"--window-size={w},{h}", f"--screenshot={out}", "file://" + page],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.remove(page)
    print("wrote", name)

os.makedirs(OUT, exist_ok=True)
SIDE, TOP = "translate(790,768)", "translate(768,765) rotate(90) scale(.92)"
for era, legacy in (("modern", False), ("legacy", True)):
    piece(f"shieldWall_{era}_side1.png", 1024, 1536, SIDE, legacy)
    piece(f"shieldWall_{era}_top1.png", 1536, 1024, TOP, legacy)

#!/usr/bin/env python3
"""The pictures of the upgrades (round 93): what the merchant offers and what a weapon is given at the workbench, 32 px like the items, so they stand beside them at the same size.
   `assets/ui/upgrade_pictures.png` is one row of cells in the order of SIGNS; `scripts/upgrade_pictures.gd` says which perk has which (its ORDER must be this one: `--check`, in the gate).
   Every shape is drawn twice the size of a pixel's truth and cut down hard, then lit from the top left (`solid`): a lit edge, a body that falls off, a shaded edge."""
import math, os, re, sys
from PIL import Image, ImageDraw
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = ROOT + '/assets/ui/upgrade_pictures.png'
N, K = 32, 8
RED, PINK, BONE, STEEL, BLUE, GREEN, GOLD, FIRE, WOOD, AIR, INK = (196, 52, 52), (226, 122, 122), (232, 226, 206), (150, 164, 178), (74, 128, 200), (88, 170, 92), (232, 184, 84), (238, 120, 44), (150, 96, 56), (176, 220, 232), (44, 40, 52)


def mix(a, b, t): return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


class Pic:
    def __init__(s): s.im = Image.new('RGBA', (N, N))

    def mask(s, draw):
        m = Image.new('L', (N * K, N * K)); draw(ImageDraw.Draw(m)); m = m.resize((N, N), Image.BOX)
        return {(x, y) for x in range(N) for y in range(N) if m.getpixel((x, y)) > 120}

    def solid(s, col, draw, lit=.5, flat=False):
        m = s.mask(draw)
        if not m: return m
        x0, x1 = min(p[0] for p in m), max(p[0] for p in m); y0, y1 = min(p[1] for p in m), max(p[1] for p in m)
        for x, y in m:
            t = ((x - x0) / max(1, x1 - x0) + (y - y0) / max(1, y1 - y0)) / 2
            c = mix(col, (24, 14, 30), .26 * (round(t * 3) / 3))
            if not flat:
                if (x - 1, y) not in m or (x, y - 1) not in m: c = mix(col, (255, 250, 235), lit)
                elif (x + 1, y) not in m or (x, y + 1) not in m: c = mix(col, (24, 14, 30), .5)
            s.im.putpixel((x, y), c + (255,))
        return m

    def line(s, col, pts, w=2, **k):
        def d(g):
            q = [(x * K, y * K) for x, y in pts]; g.line(q, fill=255, width=int(w * K), joint='curve')
            for x, y in q: r = w * K / 2; g.ellipse((x - r, y - r, x + r, y + r), fill=255)
        s.solid(col, d, **k)

    def poly(s, col, pts, **k): s.solid(col, lambda g: g.polygon([(x * K, y * K) for x, y in pts], fill=255), **k)
    def oval(s, col, a, b, c, d, **k): s.solid(col, lambda g: g.ellipse((a * K, b * K, c * K, d * K), fill=255), **k)
    def box(s, col, a, b, c, d, **k): s.solid(col, lambda g: g.rectangle((a * K, b * K, c * K - 1, d * K - 1), fill=255), **k)


def arc(p, cx, cy, r, w, a0, a1, col=BONE):
    """A swing: widest in the middle, gone at both ends."""
    def d(g):
        n = 40; out, inn = [], []
        for i in range(n + 1):
            t = i / n; a = math.radians(a0 + (a1 - a0) * t); e = w * math.sin(math.pi * t) ** .7
            out.append(((cx + r * math.cos(a)) * K, (cy + r * math.sin(a)) * K)); inn.append(((cx + (r - e) * math.cos(a)) * K, (cy + (r - e) * math.sin(a)) * K))
        g.polygon(out + inn[::-1], fill=255)
    p.solid(col, d, lit=.7)


def lungs(p, y=0):
    p.line(BONE, [(16, 2 + y), (16, 12 + y)], 3); p.line(BONE, [(16, 12 + y), (12, 16 + y)], 2); p.line(BONE, [(16, 12 + y), (20, 16 + y)], 2)
    for s in (-1, 1):
        q = [(16 + s * a, b + y) for a, b in ((3, 15), (4, 8), (7, 6), (11, 11), (13, 19), (13, 26), (9, 27), (4, 24))]
        p.poly(PINK, q); p.line(RED, [(16 + s * 5, 15 + y), (16 + s * 9, 20 + y)], 1, flat=True); p.line(RED, [(16 + s * 7, 17 + y), (16 + s * 10, 15 + y)], 1, flat=True)


def shoe(p, dx=0, dy=0, col=RED):
    f = lambda q: [(x + dx, y + dy) for x, y in q]
    p.poly(col, f([(7, 9), (14, 9), (17, 14), (25, 17), (28, 21), (28, 23), (7, 23)])); p.poly(BONE, f([(7, 22), (29, 22), (28, 26), (7, 26)]))
    for i in range(3): p.line(BONE, f([(14 + i * 3, 13 + i * 1.6), (17 + i * 3, 11.5 + i * 1.6)]), 1, flat=True)
    p.box(mix(col, INK, .5), 8 + dx, 9 + dy, 13 + dx, 11 + dy, flat=True)


def feather(p):
    p.poly(AIR, [(28, 3), (29, 9), (24, 18), (15, 24), (9, 24), (9, 18), (15, 9), (22, 4)]); p.line(BONE, [(4, 29), (26, 6)], 1.4, flat=True)
    for a in ((12, 14, 15, 17), (17, 9, 20, 12), (14, 23, 15, 18), (21, 19, 20, 13)): p.line(STEEL, [a[:2], a[2:]], 1, flat=True)


def flame(p):
    p.poly(FIRE, [(17, 1), (20, 8), (24, 11), (27, 18), (25, 26), (20, 30), (12, 30), (7, 26), (5, 19), (8, 12), (11, 15), (12, 8)])
    p.poly(GOLD, [(17, 12), (20, 17), (22, 22), (20, 28), (13, 28), (10, 23), (13, 19), (15, 20)]); p.poly((255, 240, 190), [(16, 20), (19, 25), (17, 28), (14, 28), (13, 25)], flat=True)


def target(p):
    for r, c in ((14, RED), (10.5, BONE), (7, RED), (3.4, BONE)): p.oval(c, 16 - r, 16 - r, 16 + r, 16 + r)
    p.box(INK, 15, 15, 17, 17, flat=True)


def mag(p):
    for x in (9, 17): bullet(p, x, 0, 11)
    p.poly((92, 100, 118), [(7, 9), (26, 9), (25, 27), (6, 27)]); p.box(STEEL, 4, 26, 27, 31)
    for y in (13, 18, 23): p.box(GOLD, 13, y, 19, y + 3, flat=True)


def bullet(p, x, y, h=12):
    p.box(GOLD, x, y + 4, x + 7, y + h); p.solid((206, 120, 72), lambda g: g.pieslice((x * K, y * K, (x + 7) * K - 1, (y + 9) * K), 180, 360, fill=255))


def ear(p):
    p.poly((222, 164, 128), [(8, 12), (11, 5), (18, 3), (24, 7), (25, 14), (22, 19), (19, 23), (17, 28), (12, 29), (9, 25), (10, 19)])
    p.line((150, 88, 70), [(12, 13), (15, 8), (20, 9), (20, 14), (16, 17), (16, 22)], 1.6, flat=True)


def waves(p, x, col=AIR):
    for r in (5, 9): p.solid(col, lambda g, r=r: g.arc(((x - r) * K, (16 - r) * K, (x + r) * K, (16 + r) * K), -45, 45, fill=255, width=2 * K), lit=.4)


def cross(p): p.line(RED, [(4, 28), (28, 4)], 3)


def eye(p):
    p.solid(BONE, lambda g: g.polygon([((16 + 15 * math.cos(a) * 1) * K, (16 + 9 * math.sin(a) * (1 if abs(math.cos(a)) < .9 else .8)) * K) for a in [i * math.pi / 30 for i in range(60)]], fill=255))
    p.oval(GREEN, 10, 10, 22, 22); p.oval(INK, 13, 13, 19, 19, flat=True); p.box((255, 255, 255), 13, 12, 15, 14, flat=True)


def glass(p):
    p.line(WOOD, [(20, 20), (28, 28)], 5); p.oval(STEEL, 3, 3, 23, 23); p.oval(AIR, 6, 6, 20, 20); p.line((255, 255, 255), [(9, 12), (12, 9)], 2, flat=True)


def clover(p):
    p.line((60, 120, 66), [(16, 17), (19, 30)], 2)
    for x, y in ((10, 10), (22, 10), (10, 20), (22, 20)): p.oval(GREEN, x - 6, y - 6, x + 6, y + 6); p.line((150, 214, 130), [(x, y), (16, 15)], 1, flat=True)


def shove(p):
    for i, c in enumerate((STEEL, BONE, GOLD)):
        x = 2 + i * 9; p.poly(c, [(x, 5), (x + 5, 5), (x + 12, 16), (x + 5, 27), (x, 27), (x + 6, 16)])


def clock(p):
    p.box(STEEL, 13, 1, 19, 6); p.line(STEEL, [(24, 6), (26, 8)], 3); p.oval(RED, 3, 4, 29, 30); p.oval(BONE, 7, 8, 25, 26)
    p.line(INK, [(16, 17), (16, 11)], 2, flat=True); p.line(INK, [(16, 17), (20, 19)], 2, flat=True)


def breath(p):
    for y, x, r in ((9, 20, 4), (17, 25, 4), (25, 17, 3)):
        p.line(AIR, [(3, y), (x, y)], 2.6); p.solid(AIR, lambda g: g.arc(((x - r) * K, (y - 2 * r) * K, (x + r) * K, y * K + K), -120, 90, fill=255, width=int(2.6 * K)))


def drops(p):
    for x, y, r in ((12, 19, 8), (24, 12, 5)):
        p.solid(RED, lambda g: (g.ellipse(((x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K), fill=255), g.polygon([(x * K, (y - 2.2 * r) * K), ((x - r * .93) * K, (y - r * .35) * K), ((x + r * .93) * K, (y - r * .35) * K)], fill=255)))
        p.line((255, 190, 180), [(x - r * .5, y + 1), (x - r * .4, y - 1)], 1.4, flat=True)


def star(p, x, y, r, c=GOLD): p.poly(c, [(x + (r if i % 2 == 0 else r * .45) * math.sin(i * math.pi / 5), y - (r if i % 2 == 0 else r * .45) * math.cos(i * math.pi / 5)) for i in range(10)])
def stars(p): star(p, 11, 12, 9); star(p, 23, 21, 8); star(p, 25, 7, 5)


def weight(p):
    p.solid(STEEL, lambda g: g.ellipse((10 * K, 2 * K, 22 * K, 14 * K), outline=255, width=3 * K)); p.poly(STEEL, [(9, 11), (23, 11), (29, 29), (3, 29)])
    p.line(INK, [(16, 17), (16, 25)], 2.4, flat=True); p.line(INK, [(12, 21), (20, 21)], 2.4, flat=True)


def reach(p): p.poly(GOLD, [(2, 16), (10, 7), (10, 13), (22, 13), (22, 7), (30, 16), (22, 25), (22, 19), (10, 19), (10, 25)])
def speed(p):
    for x, y, w in ((3, 7, 17), (9, 14, 20), (2, 21, 18), (10, 28, 12)): p.line(AIR, [(x, y), (x + w, y)], 3)


def edge(p):
    p.poly(STEEL, [(4, 27), (4, 21), (22, 3), (28, 3), (28, 8), (10, 27)]); p.line(BONE, [(6, 21), (23, 4)], 1.4, flat=True); star(p, 24, 22, 7, (255, 244, 200))


def skull(p):
    p.oval(BONE, 4, 3, 28, 23); p.box(BONE, 10, 20, 22, 29); p.oval(INK, 8, 11, 14, 18, flat=True); p.oval(INK, 18, 11, 24, 18, flat=True)
    for x in (13, 16, 19): p.line(INK, [(x, 25), (x, 28)], 1, flat=True)
    p.line(RED, [(17, 3), (14, 6), (18, 8), (16, 11)], 1.4, flat=True)


def spanner(p):
    p.line(STEEL, [(9, 23), (22, 10)], 5); p.oval(STEEL, 17, 2, 30, 15); p.oval(STEEL, 2, 17, 15, 30)
    for q in ([(23, 8), (28, 0), (32, 5)], [(8, 24), (0, 27), (5, 32)]):
        for x, y in p.mask(lambda g: g.polygon([(a * K, b * K) for a, b in q], fill=255)): p.im.putpixel((x, y), (0, 0, 0, 0))


def tape(p):
    p.line(WOOD, [(6, 26), (26, 6)], 8)
    for i in range(3): p.line(BONE, [(8 + i * 5, 18 - i * 5), (14 + i * 5, 24 - i * 5)], 2.6)


def door(p):
    p.box((92, 56, 40), 5, 1, 27, 31); p.box(WOOD, 7, 3, 25, 31); p.box((124, 76, 46), 10, 6, 22, 14); p.box((124, 76, 46), 10, 18, 22, 28); p.box(GOLD, 21, 15, 24, 18)
    p.line(INK, [(18, 3), (13, 10), (18, 15), (12, 22), (15, 30)], 2, flat=True)


def oil(p):
    p.line(STEEL, [(18, 15), (28, 5)], 2.4); p.poly(RED, [(5, 15), (18, 15), (22, 29), (2, 29)]); p.box(STEEL, 8, 10, 15, 15); p.oval(GOLD, 26, 9, 31, 15)


def mute(p):
    p.poly(STEEL, [(3, 12), (9, 12), (17, 4), (17, 28), (9, 20), (3, 20)]); waves(p, 17); cross(p)


def pierce(p):
    p.box(STEEL, 9, 3, 13, 29); p.box(STEEL, 20, 3, 24, 29); p.line(GOLD, [(1, 16), (24, 16)], 3); p.poly(FIRE, [(24, 11), (31, 16), (24, 21)])


def blast(p):
    for r, c, o in ((15, RED, 0), (11.5, FIRE, .2), (7, GOLD, 0)):
        p.poly(c, [(16 + (r if i % 2 == 0 else r * .58) * math.sin(i * math.pi / 9 + o), 16 - (r if i % 2 == 0 else r * .58) * math.cos(i * math.pi / 9 + o)) for i in range(18)])
    p.oval((255, 244, 210), 13, 13, 19, 19, flat=True)


def luck(p): bullet(p, 3, 8, 21); q = Pic(); clover(q); p.im.alpha_composite(q.im.resize((22, 22), 0), (10, 1))
def burst(p, x, y, r, *cols):
    for k, c in enumerate(cols): star(p, x, y, r - k * 3.4, c)
def bat(p, col): p.line(INK, [(3, 29), (7, 25)], 3.4); p.line(mix(col, INK, .2), [(7, 25), (12, 20)], 4); p.line(col, [(12, 20), (19, 13)], 6.4)
def swing(p): burst(p, 22, 10, 10, BONE, GOLD); bat(p, (184, 124, 72))
def rage(p): burst(p, 22, 10, 10.5, RED, FIRE, GOLD); bat(p, (184, 124, 72))
def arcs(p): arc(p, 6, 27, 25, 7, -100, 10); arc(p, 6, 27, 15, 4, -95, 5, AIR)
def fast(p): shoe(p, 2, 0); [p.line(AIR, [(1, y), (1 + w, y)], 2) for y, w in ((11, 5), (16, 4), (21, 5))]
def lightfoot(p): shoe(p, 0, 4, BLUE); q = Pic(); feather(q); p.im.alpha_composite(q.im.resize((17, 17), 0), (15, 0))
def quiet(p): shoe(p, -6, 2, (96, 104, 120)); waves(p, 20); cross(p)
def listen(p): q = Pic(); ear(q); p.im.alpha_composite(q.im, (0, 0), (5, 0)); waves(p, 20)
def landing(p):
    p.line(BONE, [(16, 2), (16, 12)], 3.4); p.poly(BONE, [(9, 10), (23, 10), (16, 18)]); p.poly(BLUE, [(2, 21), (30, 21), (31, 29), (1, 29)])
    for x in (9, 16, 23): p.oval(INK, x - 1, 24, x + 1, 26, flat=True)


SIGNS = [lungs, breath, clock, fast, lightfoot, quiet, swing, rage, shove, target, mag, listen, eye, glass, clover, landing, feather, flame, drops, stars, arcs, spanner, tape, door, skull, edge, weight, reach, speed, oil, luck, mute, pierce, blast]


def sheet():
    im = Image.new('RGBA', (N * len(SIGNS), N))
    for i, f in enumerate(SIGNS):
        p = Pic(); f(p); im.paste(p.im, (i * N, 0))
    return im


def order():
    t = open(ROOT + '/scripts/upgrade_pictures.gd').read()
    return re.findall(r'"(\w+)"', re.search(r'const ORDER := \[(.*?)\]', t, re.S).group(1))


if __name__ == '__main__':
    im = sheet()
    if '--check' in sys.argv:
        bad = []
        if order() != [f.__name__ for f in SIGNS]: bad.append('scripts/upgrade_pictures.gd ORDER is not the order of SIGNS')
        if Image.open(OUT).convert('RGBA').tobytes() != im.tobytes(): bad.append('assets/ui/upgrade_pictures.png is stale: run tools/art/upgrade_pictures.py')
        print('\n'.join(bad) or 'upgrade pictures: %d, all fresh' % len(SIGNS)); sys.exit(1 if bad else 0)
    im.save(OUT); print(len(SIGNS))

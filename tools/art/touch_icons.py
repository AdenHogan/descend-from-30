#!/usr/bin/env python3
"""THE SIGNS ON THE TOUCH BUTTONS (owner, 2026-12-31: the touch controls "look less ugly and low quality... match the control schemes for touch on commonly played popular mobile games").

    python3 tools/art/touch_icons.py            write assets/ui/touch_icons.png
    python3 tools/art/touch_icons.py --check    the sheet on disk is what this draws (in the gate)

One row of 24 x 24 cells, in the order of ICONS (scripts/touch_stick.gd keeps the same list, and controls_test compares them). Each is drawn big, brought down to the game's
pixels, then given a lit top edge, a shaded underside and a dark line. What is in the player's hand is never drawn here: the big button shows the item's own picture."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'ui', 'touch_icons.png')
N, K = 24, 16
ICONS = ['use', 'hit', 'push', 'stairs', 'listen', 'force', 'pause', 'stop', 'blade', 'rest', 'search']
LIT, MID, LOW, INK = (252, 247, 234), (226, 217, 198), (166, 154, 138), (18, 14, 20)


class Pen:
    def __init__(self):
        self.im = Image.new('L', (N * K, N * K), 0)
        self.d = ImageDraw.Draw(self.im)

    def line(self, pts, w, v=255):
        p = [(x * K, y * K) for x, y in pts]
        self.d.line(p, fill=v, width=int(w * K), joint='curve')
        for x, y in p:
            r = w * K / 2
            self.d.ellipse((x - r, y - r, x + r, y + r), fill=v)

    def poly(self, pts, v=255):
        self.d.polygon([(x * K, y * K) for x, y in pts], fill=v)

    def arc(self, cx, cy, r, a0, a1, w, v=255):
        self.line([(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in np.linspace(a0, a1, 24)], w, v)


def draw(name):
    p = Pen()
    if name == 'use':                                   # an open hand, reaching up
        for x, y in ((7.5, 6.5), (10.7, 4), (13.9, 4.2), (17.0, 6.8)):
            p.line([(x, y), (x + (12.2 - x) * 0.12, 14)], 2.3)
        p.line([(3.8, 12.6), (8.2, 17)], 2.5)
        p.poly([(6.4, 12.5), (18.1, 12.5), (17.4, 18), (15.4, 21.4), (9.4, 21.4), (7, 18)])
    elif name == 'hit':                                 # a blow landing
        pts = []
        for i in range(16):
            r = (10.8 if i % 4 == 0 else 9.4) if i % 2 == 0 else 5.0
            a = math.radians(i * 22.5 - 90)
            pts.append((12 + r * math.cos(a), 12 + r * math.sin(a)))
        p.poly(pts)
    elif name == 'push':                                # two chevrons into something that stands there
        for x in (4, 10):
            p.line([(x, 6), (x + 5.5, 12), (x, 18)], 2.8)
        p.line([(20, 4.5), (20, 19.5)], 2.8)
    elif name == 'stairs':                              # steps going down, and the way
        p.poly([(2, 9), (7, 9), (7, 13), (12, 13), (12, 17), (17, 17), (17, 21), (2, 21)])
        p.line([(12, 4), (19, 11)], 2.4)
        p.poly([(21.6, 6.6), (21.6, 13.6), (14.6, 13.6)])
    elif name == 'listen':                              # an ear, and what reaches it
        p.arc(9.4, 9, 5.6, 170, 370, 2.4)
        p.line([(15, 9.6), (14, 13), (11.4, 15.4), (11, 18.4), (8.4, 20.4), (5.8, 19)], 2.4)
        p.arc(9.4, 9.6, 2.0, 180, 400, 1.8)
        p.arc(12, 10, 9.0, -38, 38, 2.0)
    elif name == 'force':                               # a crowbar
        p.line([(4.6, 20), (15.6, 7.6)], 2.8)
        p.line([(15.6, 7.6), (17.4, 4.6), (20.6, 5), (21, 8.4)], 2.8)
        p.line([(3.2, 17.6), (6.6, 21.4)], 2.2)
    elif name == 'pause':
        p.line([(8, 6), (8, 18)], 4.2)
        p.line([(16, 6), (16, 18)], 4.2)
    elif name == 'stop':
        p.poly([(6, 6), (18, 6), (18, 18), (6, 18)])
    elif name == 'blade':                               # a knife, point up
        p.poly([(20.8, 2.6), (20.4, 7.6), (11, 16.6), (7.8, 13.4)])
        p.line([(6.6, 12.2), (12.2, 17.8)], 2.2)
        p.line([(8, 16.4), (4, 20.4)], 3.0)
    elif name == 'rest':                                # a moon
        p.d.ellipse((3 * K, 3.5 * K, 20 * K, 20.5 * K), fill=255)
        p.d.ellipse((8.6 * K, 0.6 * K, 23.6 * K, 15.6 * K), fill=0)
    elif name == 'search':                              # a magnifying glass
        p.arc(10, 9.6, 6.2, 0, 360, 2.5)
        p.line([(14.8, 14.6), (20.2, 20.2)], 3.2)
    a = np.asarray(p.im.resize((N, N), Image.BOX)) > 118
    out = np.zeros((N, N, 4), np.uint8)
    up = np.roll(a, 1, 0); up[0] = False
    dn = np.roll(a, -1, 0); dn[-1] = False
    ink = np.zeros_like(a)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ink |= np.roll(np.roll(a, dy, 0), dx, 1)
    out[ink] = INK + (255,)
    out[a] = MID + (255,)
    out[a & ~dn] = LOW + (255,)
    out[a & ~up] = LIT + (255,)
    return out


def sheet():
    return np.concatenate([draw(n) for n in ICONS], 1)


if __name__ == '__main__':
    s = sheet()
    if '--check' in sys.argv:
        ok = os.path.exists(OUT)
        if ok:
            d = np.asarray(Image.open(OUT).convert('RGBA'))
            ok = d.shape == s.shape and np.array_equal(d[..., 3], s[..., 3]) and np.array_equal(d[s[..., 3] > 0], s[s[..., 3] > 0])
        print('touch icons:', 'OK' if ok else 'STALE - run tools/art/touch_icons.py')
        sys.exit(0 if ok else 1)
    Image.fromarray(s).save(OUT)
    print('wrote', OUT)

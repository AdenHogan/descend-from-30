"""THE RESIDENTS' DEAD (round 59). The people who lived here, where they fell: laid into the flats' stories by tools/art/nest.py (`_body`).

They were the last frame of a bought pack's Death strip, 33 px long and doubled in size: stripes of colour with no arm, leg or face to them, and since the Servant's own body was drawn again (owner:
"a bit too angular looking... just looks a bit shapey and rectangular") they lay right beside something ten times as finished. Drawn here with the same soft brush (`creatures.soft`: a limb is one form
that swells, narrows and bends) in the clothes people have on at home: slippers, socks, a cardigan, a dressing gown. Nobody dressed for this.

Each is drawn once, head to the right, feet at the left end, its underside on the last row, in at most 72 x 20 px: the footprint every scene is laid out for (nest.BODY_W / BODY_H). The colour going out
of them, and what ran out of their neck, is `nest._body`'s.
    python3 tools/art/residents_dead.py <out.png>    a sheet of all of them, big
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import creatures as C                                                  # noqa: E402
import people as P                                                     # noqa: E402
from PIL import Image                                                  # noqa: E402

K = 2.0                                                                # drawn px per design px, the Servant's
WIDE, HIGH = 44, 18                                                    # the canvas, in design px
FLOOR = 15.0                                                           # its floor row
INK = (26, 14, 34)


def tone(m, dk=0.66, dd=0.42, lt=1.24):
    """One cloth / skin / hair, lit: its shadow goes toward violet, its light toward cream (the rooms' own rule)."""
    r = P.rgb(m)[:3]
    mix = lambda a, b, t: tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))
    dark = lambda f, t: mix(tuple(v * f for v in r), (44, 26, 62), t) + (255,)
    return {'m': tuple(r) + (255,), 'd': dark(dk, 0.14), 'dd': dark(dd, 0.24), 'l': mix(tuple(min(255, v * lt) for v in r), (255, 240, 214), 0.14) + (255,), 'll': (255, 250, 236, 255)}


SKIN = {'pale': tone('d2a288'), 'tan': tone('b07c56'), 'brown': tone('8a5a3c'), 'dark': tone('65412e')}


class Body:
    """One of them, being drawn. Points are (along from the feet end, height off the floor, half-width), in design px."""

    def __init__(self):
        self.c = P.Cel()

    def q(self, pts):
        return [(x + 2.0, FLOOR - h, r) for x, h, r in pts]

    def soft(self, pts, t, near=True, over=None, mark=None):
        """A limb, a trunk. `mark(u, nx, ny)` -> another tone table where the cloth has a stripe / a check / a hem, by how far along (0..1) and which way it faces."""
        C.soft(self.c, self.q(pts), t, near=near, over=over)
        if mark is not None:
            for (x, y), (nx, ny, u) in C._swept(self.q(pts)).items():
                t2 = mark(u, nx, ny)
                if t2 is not None:
                    lit = 0.62 * nx - 0.72 * ny
                    k = 'dd' if lit < -0.74 else ('d' if lit < -0.26 else ('l' if lit > 0.42 else 'm'))
                    self.c.raw(x, y, t2[k if near else {'l': 'm', 'm': 'd', 'd': 'dd', 'dd': 'dd'}[k]])

    def dot(self, x, h, col, w=1, tall=1):
        for dx in range(w):
            for dy in range(tall):
                self.c.raw(int(round((x + 2.0) * K)) + dx, int(round((FLOOR - h) * K)) - dy, col)

    def crease(self, pts, t):
        """A fold: the cloth's own shadow - the deep one on dark cloth only (on a pale vest it was a strap)."""
        k = 'd' if sum(t['m'][:3]) > 330 else 'dd'
        C.soft(self.c, [(x + 2.0, FLOOR - h, 0.32) for x, h in pts], C.one('%02x%02x%02x' % t[k][:3]))

    # ---- hands and feet
    def hand(self, x, h, deg, skin, near=True):
        """Open and slack: a palm and three fingers, a line between them."""
        a = math.radians(deg)
        at = lambda f, s: (x + f * math.cos(a) - s * math.sin(a), h + f * math.sin(a) + s * math.cos(a))
        self.soft([at(-0.5, 0) + (0.62,), at(0.7, 0) + (0.88,)], skin, near)
        for s, ln in ((0.75, 1.6), (0.1, 2.0), (-0.55, 1.7)):
            self.soft([at(0.8, s * 0.7) + (0.42,), at(ln, s) + (0.34,)], skin, near)
        self.soft([at(0.2, 0.7) + (0.36,), at(0.9, 1.35) + (0.32,)], skin, near)           # (the thumb)

    def foot_up(self, x, h, kind, t, skin, near=True):
        """On its heel, toes in the air: somebody lying on their back."""
        if kind == 'bare':
            self.soft([(x + 0.4, h + 0.2, 0.8), (x - 0.5, h + 1.0, 0.8), (x - 0.7, h + 2.4, 0.62)], skin, near)
            for s, up in ((-0.45, 3.1), (0.15, 2.9)):
                self.soft([(x - 0.7 + s, h + 2.4, 0.4), (x - 0.7 + s, h + up, 0.34)], skin, near)
            return
        self.soft([(x + 0.4, h + 0.2, 0.9), (x - 0.4, h + 1.0, 0.95), (x - 0.7, h + 2.9, 0.75)], skin if kind == 'slipper' else t, near)
        if kind in ('slipper', 'shoe', 'trainer'):                                        # its sole, facing away from the leg
            sole = tone('3a3236') if kind != 'trainer' else tone('d8d4c8')
            self.soft([(x - 0.35, h - 0.2, 0.34), (x - 1.35, h + 1.0, 0.34), (x - 1.45, h + 3.2, 0.32)], sole, near)
        if kind == 'slipper':                                                             # its heel bare, the slipper hanging off the toes
            self.soft([(x - 0.35, h + 1.75, 1.05), (x - 0.7, h + 3.0, 0.85)], t, near)

    def foot_flat(self, x, h, kind, t, skin, near=True):
        """Sole on the floor, its toes to the left."""
        if kind == 'bare':
            self.soft([(x + 0.3, h + 0.2, 0.8), (x - 1.0, h, 0.72), (x - 2.0, h - 0.15, 0.55)], skin, near)
            return
        self.soft([(x + 0.4, h + 0.25, 0.9), (x - 0.9, h + 0.1, 0.85), (x - 2.1, h - 0.1, 0.7)], t, near)
        if kind in ('slipper', 'shoe', 'trainer'):
            self.soft([(x + 0.7, h - 0.62, 0.28), (x - 2.5, h - 0.7, 0.28)], tone('3a3236') if kind != 'trainer' else tone('d8d4c8'), near)

    # ---- heads
    def head_up(self, x, h, look):
        """Face to the ceiling, the crown to the right: chin, mouth, nose, brow along the top of it."""
        s, hair = look['skin'], look['hair']
        if look['cut'] in ('long', 'curly'):                                              # what is under the head spreads on the floor behind it
            self.soft([(x + 0.6, h - 1.0, 2.0), (x + 3.0, h - 1.5, 1.8), (x + 5.0, h - 2.0, 1.1), (x + 6.4, h - 2.3, 0.5)], hair, near=False)
        self.soft([(x - 1.7, h + 0.4, 1.35), (x - 0.4, h + 0.2, 2.15), (x + 0.9, h, 2.2)], s)
        for px_, up in ((x - 0.95, h + 2.35), (x - 0.45, h + 2.6)):                        # the nose
            self.dot(px_, up, s['l'])
        self.dot(x - 0.95, h + 1.85, s['m'], 3)
        self.dot(x - 2.1, h + 1.45, (58, 22, 26, 255), 2)                                  # the mouth has come open
        self.dot(x + 0.15, h + 1.4, s['dd'], 2)                                            # an eye shut
        self.dot(x + 0.1, h + 2.05, s['d'] if look['cut'] == 'bald' or look.get('scarf') else hair['d'], 2)      # its brow
        self.soft([(x + 0.6, h - 0.5, 0.5), (x + 0.7, h + 0.1, 0.45)], s, near=False)      # an ear
        cut = look['cut']
        if cut != 'bald':
            self.soft([(x + 1.5, h + 1.65, 0.75), (x + 2.6, h + 0.9, 1.05), (x + 2.75, h - 0.6, 1.15), (x + 1.5, h - 1.55, 0.95)], hair)
            if cut == 'bun':
                self.soft([(x + 4.0, h - 0.2, 1.2), (x + 4.5, h - 0.5, 1.1)], hair, over=0.0)
            if cut == 'curly':
                for a, b, r in ((1.9, 2.1, 0.8), (3.2, 1.5, 0.95), (3.9, 0.1, 1.0), (3.5, -1.3, 0.9), (2.0, -1.9, 0.8)):
                    self.soft([(x + a, h + b, r), (x + a + 0.2, h + b, r)], hair)
            if cut == 'long':
                self.soft([(x + 1.6, h - 0.9, 0.9), (x + 2.2, h - 1.9, 0.9), (x + 4.2, h - 2.35, 0.55)], hair, over=0.3)
        if look.get('scarf'):                                                              # a headscarf: the hair is its cloth, and it goes on round under the chin
            self.soft([(x + 1.3, h + 1.7, 0.75), (x + 0.6, h - 0.4, 0.95), (x - 0.9, h - 1.2, 1.15), (x - 2.9, h - 0.6, 1.35)], hair, over=0.0)
        if look.get('beard'):
            self.soft([(x - 2.5, h + 1.0, 0.75), (x - 1.7, h - 0.1, 1.0), (x - 0.2, h - 0.9, 0.85)], hair, over=0.0)
            self.dot(x - 2.1, h + 1.45, (58, 22, 26, 255), 2)

    def head_side(self, x, h, look):
        """On its cheek, the face to us, the crown to the right: its two eyes one above the other."""
        s, hair, cut = look['skin'], look['hair'], look['cut']
        if cut in ('long', 'curly'):
            self.soft([(x + 0.8, h + 0.8, 2.1), (x + 3.2, h - 0.3, 1.9), (x + 5.2, h - 1.6, 1.2), (x + 6.6, h - 2.0, 0.55)], hair, near=False)
        if cut != 'bald':
            self.soft([(x - 0.4, h + 1.7, 1.2), (x + 1.4, h + 1.1, 1.7), (x + 1.9, h - 0.6, 1.7)], hair)
        self.soft([(x - 1.9, h - 0.15, 1.25), (x - 0.7, h - 0.1, 1.95), (x + 0.4, h - 0.1, 1.95)], s)
        lid = s['dd']
        self.dot(x + 0.35, h + 0.55, lid, 1, 2)                                            # both eyes shut
        self.dot(x + 0.35, h - 1.15, lid, 1, 2)
        self.dot(x + 1.0, h + 0.55, hair['d'], 1, 2)
        self.dot(x + 1.0, h - 1.15, hair['d'], 1, 2)
        self.dot(x - 0.55, h - 0.3, s['l'], 2)                                             # the nose, between them
        self.dot(x - 0.55, h - 0.8, s['d'], 2)
        self.dot(x - 1.65, h - 0.75, (58, 22, 26, 255), 1, 3)                              # the mouth
        if cut in ('short', 'long', 'curly', 'bun'):                                       # the fringe, and what falls across the forehead
            self.soft([(x + 1.5, h + 1.75, 0.65), (x + 2.0, h + 0.4, 0.75), (x + 2.0, h - 1.3, 0.7)], hair, over=0.0)
        if cut == 'curly':
            for a, b, r in ((0.2, 2.35, 0.8), (1.9, 2.2, 0.95), (3.1, 1.0, 1.0), (3.2, -0.7, 0.95)):
                self.soft([(x + a, h + b, r), (x + a + 0.2, h + b, r)], hair)
        if cut == 'bun':
            self.soft([(x + 3.7, h + 0.9, 1.15), (x + 4.2, h + 0.7, 1.05)], hair, over=0.0)
        if look.get('beard'):
            self.soft([(x - 2.5, h + 0.95, 0.6), (x - 2.9, h - 0.1, 0.75), (x - 2.3, h - 1.2, 0.6)], hair, over=0.0)
            self.dot(x - 1.65, h - 0.75, (58, 22, 26, 255), 1, 3)


def stripes(t2, n, w=0.34):
    return lambda u, nx, ny: t2 if (u * n) % 1.0 < w else None


def seam(t2, at=0.0, w=0.16):
    """Along the limb, where the cloth is sewn: a cord's ribs, a tracksuit's stripe."""
    return lambda u, nx, ny: t2 if abs((nx if abs(nx) > abs(ny) else ny) - at) < w else None


def legs(b, look, far, near, far_foot, near_foot):
    """Trousers (or bare legs under a skirt), far one first; the feet go on under the cuffs."""
    t = look['legs']
    kind, shoe = look['feet']
    for pts, foot, front in ((far, far_foot, False), (near, near_foot, True)):
        (b.foot_up if foot[2] == 'up' else b.foot_flat)(foot[0], foot[1], kind, shoe, look['skin'], front)
        b.soft(pts, t, front, mark=look.get('leg_mark'))


def arm(b, look, pts, hand, near, over=None, cuff=None):
    b.hand(hand[0], hand[1], hand[2], look['skin'], near)
    b.soft(pts, look['sleeve'], near, over)
    if cuff is not None:                                                                  # a sleeve's end
        (x0, h0, r0), (x1, h1, _r) = pts[-1], pts[-2]
        ln = math.hypot(x1 - x0, h1 - h0) or 1.0
        b.soft([(x0, h0, r0 + 0.12), (x0 + (x1 - x0) / ln * 0.5, h0 + (h1 - h0) / ln * 0.5, r0 + 0.12)], cuff, near)


def on_back(b, look):
    """On their back, one knee still up, a hand gone to the neck; the other arm out past the head."""
    arm(b, look, [(22.6, 4.6, 1.5), (27.0, 4.4, 1.2), (30.6, 2.5, 1.0), (32.3, 1.5, 0.85)], (33.0, 1.1, -14), False, cuff=look.get('cuff'))
    legs(b, look, [(13.4, 3.0, 2.0), (10.8, 5.4, 1.75), (8.6, 6.8, 1.5), (7.0, 4.6, 1.25), (5.8, 1.9, 1.0)], [(13.2, 2.4, 2.2), (9.4, 2.2, 1.85), (6.2, 1.8, 1.45), (3.0, 1.5, 1.05)],
         (5.6, 0.9, 'flat'), (2.3, 0.9, 'up'))
    trunk = [(11.8, 2.7, 2.4), (15.4, 3.1, 2.8), (19.4, 3.4, 3.0), (22.6, 3.1, 2.7), (24.0, 2.8, 2.0)]
    b.soft([(23.4, 2.9, 1.35), (26.0, 3.0, 1.2)], look['skin'])
    b.soft(trunk, look['top'], mark=look.get('top_mark'))
    look['dress'](b, look, trunk)
    b.head_up(28.2, 2.9, look)
    b.hand(23.2, 4.9, 12, look['skin'])
    b.soft([(22.0, 3.2, 1.6), (19.6, 1.7, 1.4), (18.3, 1.2, 1.25), (19.6, 2.3, 1.15), (21.2, 3.7, 1.0), (22.4, 4.6, 0.85)], look['sleeve'], over=0.0)


def on_side(b, look):
    """On their side, facing us, knees drawn up, one arm under the head and out, the other fallen in front."""
    arm(b, look, [(23.0, 1.6, 1.3), (27.5, 0.9, 1.15), (31.0, 0.9, 0.95)], (32.2, 0.8, 2), False, cuff=look.get('cuff'))
    legs(b, look, [(13.6, 4.0, 2.2), (9.6, 5.2, 1.95), (6.6, 4.6, 1.6), (3.6, 2.7, 1.05)], [(13.4, 2.8, 2.3), (9.8, 2.9, 2.05), (7.0, 2.0, 1.7), (4.8, 1.3, 1.25), (3.2, 1.0, 1.0)],
         (3.4, 2.1, 'flat'), (2.8, 0.75, 'flat'))
    trunk = [(12.0, 3.3, 2.6), (15.6, 3.3, 2.7), (19.6, 3.6, 3.0), (22.8, 3.3, 2.6), (24.0, 2.9, 1.9)]
    b.soft([(23.4, 2.8, 1.35), (25.6, 2.7, 1.25)], look['skin'])
    b.soft(trunk, look['top'], mark=look.get('top_mark'))
    look['dress'](b, look, trunk)
    b.head_side(28.0, 2.8, look)
    arm(b, look, [(22.0, 4.8, 1.6), (19.8, 3.6, 1.45), (18.6, 1.9, 1.25), (20.4, 1.0, 1.05), (21.8, 0.9, 0.85)], (22.8, 0.8, -4), True, over=0.12, cuff=look.get('cuff'))


def on_front(b, look):
    """Face down, reaching: the head on its cheek, one arm out ahead, the other left along the side with its palm up."""
    arm(b, look, [(23.0, 4.0, 1.5), (27.6, 4.6, 1.2), (31.4, 2.6, 0.95), (32.6, 1.7, 0.85)], (33.3, 1.2, -24), False, cuff=look.get('cuff'))
    legs(b, look, [(13.6, 3.4, 2.1), (9.0, 3.2, 1.75), (6.0, 2.6, 1.4), (3.4, 2.0, 1.0)], [(13.4, 2.4, 2.3), (9.0, 1.9, 1.9), (6.0, 1.5, 1.45), (3.2, 1.1, 1.05)], (2.9, 1.5, 'flat'), (2.7, 0.75, 'flat'))
    trunk = [(11.8, 3.0, 2.5), (15.0, 3.0, 2.6), (19.2, 3.4, 2.9), (22.6, 3.1, 2.6), (24.0, 2.7, 1.9)]
    b.soft([(23.4, 2.7, 1.35), (25.6, 2.6, 1.25)], look['skin'])
    b.soft(trunk, look['top'], mark=look.get('top_mark'))
    look['dress'](b, look, trunk)
    b.head_side(27.8, 2.6, look)
    arm(b, look, [(22.2, 3.4, 1.6), (19.6, 1.8, 1.4), (16.4, 1.1, 1.15), (14.4, 1.0, 0.9)], (13.4, 0.9, 176), True, over=0.10, cuff=look.get('cuff'))


# ---- what they had on: each draws its own collar, hem, buttons on the trunk it is given
def _hem(b, trunk, t, r=0.0):
    x, h, w = trunk[0]
    b.soft([(x + 0.1, h + w * 0.86, 0.5), (x - 0.5, h, 0.5), (x + 0.1, h - w * 0.8, 0.5)], t)


def jumper(b, look, trunk):
    _hem(b, trunk, look['cuff'])
    b.soft([(24.0, 4.3, 0.55), (24.5, 3.0, 0.6), (24.0, 1.5, 0.55)], look['cuff'], over=0.0)
    for pts in ([(14.0, 4.6), (15.4, 3.2), (15.2, 1.8)], [(17.0, 5.2), (18.0, 4.2)]):
        b.crease(pts, look['top'])


def shirt(b, look, trunk):
    """Open at the neck, its buttons down the front, one tail out."""
    b.soft([(13.0, 1.7, 1.3), (11.0, 1.2, 1.15), (9.8, 1.0, 0.8)], look['top'], over=0.0)
    b.crease([(13.0, 4.4), (17.0, 5.0), (21.0, 5.1), (23.4, 4.4)], look['top'])
    for x, h in ((14.6, 4.3), (17.4, 4.7), (20.2, 4.8)):
        b.dot(x, h, look['top']['ll'])
    b.soft([(23.6, 4.6, 0.55), (24.9, 3.7, 0.5)], look['cuff'], over=0.0)
    b.soft([(23.6, 1.8, 0.55), (24.9, 2.5, 0.5)], look['cuff'], over=0.0)


def cardigan(b, look, trunk):
    """Hanging open over a blouse and a skirt."""
    b.soft([(12.6, 3.0, 2.5), (9.6, 3.0, 2.7), (7.2, 2.7, 2.5)], look['skirt'], over=0.0)
    b.soft([(6.9, 4.6, 0.35), (6.6, 2.6, 0.35), (6.9, 0.7, 0.35)], C.one('%02x%02x%02x' % look['skirt']['d'][:3]))
    for h in (3.9, 2.4, 1.2):
        b.crease([(11.6, h), (8.0, h - 0.1)], look['skirt'])
    b.soft([(13.4, 4.7, 0.95), (17.0, 5.0, 1.05), (21.0, 5.0, 1.0), (23.8, 4.0, 0.7)], look['under'])          # the blouse, where the cardigan has fallen open
    b.crease([(13.4, 3.7), (17.4, 3.9), (21.0, 3.9), (23.6, 3.1)], look['top'])
    for x, h in ((14.4, 3.2), (17.2, 3.4), (20.0, 3.4)):
        b.dot(x, h, look['cuff']['l'], 2, 2)
    b.soft([(11.8, 4.2, 0.45), (11.4, 2.6, 0.45), (11.8, 0.9, 0.45)], look['cuff'])


def gown(b, look, trunk):
    """A dressing gown over pyjamas: its skirts spread under the legs, the cord undone."""
    b.soft([(13.6, 1.4, 1.7), (9.6, 0.9, 1.6), (6.4, 0.6, 1.2)], look['top'], over=0.0)
    b.soft([(14.0, 5.0, 0.8), (18.0, 5.6, 0.85), (22.0, 5.2, 0.8), (24.0, 4.2, 0.6)], look['under'])
    b.soft([(12.4, 4.4, 0.55), (17.0, 4.6, 0.6), (21.6, 4.4, 0.65), (24.6, 3.0, 0.6)], look['cuff'], over=0.0)      # its shawl collar
    b.soft([(13.6, 2.9, 0.42), (12.4, 1.4, 0.42), (13.8, 0.2, 0.42), (16.2, 0.0, 0.42)], look['cuff'], over=0.0)    # the cord


def hoodie(b, look, trunk):
    _hem(b, trunk, look['cuff'])
    b.soft([(23.0, 1.2, 1.1), (25.6, 0.9, 1.3), (27.4, 1.0, 0.9)], look['top'], over=0.0)                         # the hood, under the neck
    b.soft([(14.6, 4.0, 0.35), (16.6, 4.4, 0.35), (18.4, 4.2, 0.35)], C.one('%02x%02x%02x' % look['top']['d'][:3]))   # its front pocket
    for h in (3.9, 3.0):
        b.soft([(23.6, h, 0.3), (21.4, h + 0.4, 0.3)], look['cuff'])                                              # two cords
    b.crease([(15.4, 2.6), (17.6, 1.6)], look['top'])


def long_dress(b, look, trunk):
    b.soft([(12.8, 3.1, 2.6), (9.2, 3.0, 2.7), (5.6, 2.4, 2.4), (4.2, 2.1, 2.0)], look['top'], over=0.0)
    for pts in ([(12.0, 4.2), (8.0, 4.0), (4.6, 3.0)], [(11.4, 2.4), (7.4, 2.0), (4.2, 1.4)], [(14.0, 4.6), (17.0, 5.0)]):
        b.crease(pts, look['top'])
    b.soft([(3.7, 3.6, 0.4), (3.2, 2.0, 0.4), (3.7, 0.5, 0.4)], look['cuff'])
    b.soft([(23.0, 5.0, 0.6), (24.2, 3.6, 0.7), (24.0, 1.8, 0.6)], look['hair'], over=0.0)                         # the end of the scarf, tucked in


GREY, BLACK, BROWN, GINGER, WHITE, FAIR = tone('a8a4a4'), tone('2e2830'), tone('5a3a28'), tone('a4562a'), tone('d4d0ca'), tone('c49a58')
JEANS, CORD, TRACK = tone('46597c'), tone('8a6a44'), tone('3c4048')
LOOKS = [
    dict(name='cardigan', pose=on_back, skin=SKIN['pale'], hair=GREY, cut='bun', top=tone('8a78b0'), sleeve=tone('8a78b0'), cuff=tone('6c5a94'), under=tone('d8ccb4'), skirt=tone('3a4a6c'),
         legs=tone('b48a70'), feet=('slipper', tone('b8606c')), dress=cardigan),
    dict(name='shirt', pose=on_side, skin=SKIN['dark'], hair=BLACK, cut='short', top=tone('6f8fae'), sleeve=tone('6f8fae'), cuff=tone('86a4c0'), legs=CORD, leg_mark=None, feet=('sock', tone('54606e')), dress=shirt),
    dict(name='jumper', pose=on_front, skin=SKIN['pale'], hair=BROWN, cut='long', top=tone('4e7c5c'), sleeve=tone('4e7c5c'), cuff=tone('3a6048'), legs=JEANS, feet=('bare', None), dress=jumper),
    dict(name='gown', pose=on_back, skin=SKIN['pale'], hair=WHITE, cut='bald', beard=True, top=tone('7c2e36'), sleeve=tone('7c2e36'), cuff=tone('5c2028'), under=tone('a8bccc'), legs=tone('a8bccc'),
         leg_mark=stripes(tone('6a86a4'), 11, 0.36), feet=('slipper', tone('6a4a34')), dress=gown),
    dict(name='hoodie', pose=on_side, skin=SKIN['brown'], hair=BLACK, cut='curly', top=tone('c08a34'), sleeve=tone('c08a34'), cuff=tone('946420'), legs=TRACK, leg_mark=seam(tone('d8d4c8'), 0.1, 0.13),
         feet=('trainer', tone('9a3a3c')), dress=hoodie),
    dict(name='dress', pose=on_back, skin=SKIN['tan'], hair=tone('2f7a80'), cut='short', scarf=True, top=tone('6c3456'), sleeve=tone('6c3456'), cuff=tone('c29a58'), legs=tone('4a2a3e'), feet=('shoe', tone('3a3038')),
         dress=long_dress),
    dict(name='vest', pose=on_front, skin=SKIN['tan'], hair=BLACK, cut='short', beard=True, top=tone('c8c2b4'), sleeve=SKIN['tan'], cuff=tone('a8a294'), legs=tone('5c5a7c'), leg_mark=stripes(tone('7c7a9c'), 9, 0.3),
         feet=('sock', tone('b8b0a0')), dress=jumper),
    dict(name='nurse', pose=on_side, skin=SKIN['pale'], hair=GINGER, cut='long', top=tone('5c9a98'), sleeve=tone('5c9a98'), cuff=tone('c8d4cc'), legs=tone('3c5a70'), feet=('trainer', tone('c8c4bc')), dress=shirt),
]
_MADE = {}


def person(i):
    """-> one of them (RGBA, cropped to what is drawn)."""
    i %= len(LOOKS)
    if i not in _MADE:
        with C.at_scale(K, WIDE, HIGH):
            b = Body()
            look = dict(LOOKS[i])
            if look['name'] == 'vest':                                                    # bare arms: no cuff to them
                look['cuff_'], look['cuff'] = look['cuff'], None
                b_dress = look['dress']
                look['dress'] = lambda b_, l_, t_: b_dress(b_, dict(l_, cuff=l_['cuff_']), t_)
            look['pose'](b, look)
            P._outline(b.c, INK, 0.72)
            im = b.c.im
        im = im.crop(im.getbbox())
        if (im.width > 72 or im.height > 20) and __name__ != "__main__":
            raise SystemExit('residents_dead: %s is %d x %d px, over the 72 x 20 every scene is laid out for' % (LOOKS[i]['name'], im.width, im.height))
        _MADE[i] = im
    return _MADE[i]


if __name__ == '__main__':
    z = 8
    ims = [person(i) for i in range(len(LOOKS))]
    o = Image.new('RGBA', (76 * 3, 24 * 3), (112, 106, 98, 255))
    for i, im in enumerate(ims):
        print(LOOKS[i]['name'], im.size)
        o.alpha_composite(im, ((i % 3) * 76 + 2, (i // 3) * 24 + 22 - im.height))
    o.convert('RGB').resize((o.width * z, o.height * z), 0).save(sys.argv[1])

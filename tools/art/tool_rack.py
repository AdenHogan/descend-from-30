"""The maintenance room's TOOL RACK and the WORKBENCH under it (owner 2026-12-22: "the tool rack in the maintenance room needs an improved design. It's all a bit flat").

A framed pegboard standing 3 px off the wall, every tool a solid thing hung on a bent steel hook and throwing its shadow down-right onto the board: claw hammer, tenon saw, adjustable
spanner, the EMPTY painted outline (the claw hammer's twin: somebody took it), two screwdrivers, pliers, a roll of tape, a coil of flex, a spirit level on its shelf. The light is the room's:
from above and a little left. Drawn into maintenance.png by tools/art/maintenance.py; the box (50,38)-(136,86) and the bench's (49..137, top 110) are unchanged.
"""
from pixlib import hexc, shade

BOARD = hexc('a07f55')
FRAME = hexc('6a4a30')
STEEL = hexc('8b9399')
IRON = hexc('5b6269')
ASH = hexc('b0834f')
BEECH = hexc('8d5c38')
RED = hexc('b23a30')
BLUE = hexc('3b6da0')
YEL = hexc('d8ae3c')
BLACK = hexc('2b2a2d')
CREAM = hexc('e2dac2')


def _t(col, f):
    return shade(col, f)


class Hung:
    """A tool drawn as pixels first, so its shadow can be laid on the board before it."""

    def __init__(self, c):
        self.c, self.px = c, {}

    def put(self, x, y, col):
        self.px[(int(x), int(y))] = col

    def bar_v(self, x0, x1, y0, y1, col):
        """An upright round bar: lit on the left third, dark on the right edge."""
        n = max(1, x1 - x0)
        for x in range(x0, x1 + 1):
            u = (x - x0) / n
            f = 1.22 if u < 0.34 else (0.98 if u < 0.7 else 0.66)
            for y in range(y0, y1 + 1):
                self.put(x, y, _t(col, f * (1.08 if y == y0 else 0.86 if y == y1 else 1.0)))

    def bar_h(self, x0, x1, y0, y1, col):
        """A lying round bar: lit along the top, dark under."""
        n = max(1, y1 - y0)
        for y in range(y0, y1 + 1):
            u = (y - y0) / n
            f = 1.30 if u < 0.25 else (1.02 if u < 0.7 else 0.62)
            for x in range(x0, x1 + 1):
                self.put(x, y, _t(col, f * (0.84 if x == x1 else 1.0)))

    def hang(self, shadow=2):
        for (x, y) in self.px:
            for (d, a) in ((shadow, 70), (1, 90)):
                if (x + d, y + d) not in self.px:
                    self.c.put(x + d, y + d, (24, 14, 8, a))
        for (x, y), col in self.px.items():
            self.c.put(x, y, col)


def hook(c, x, y):
    """A bent steel hook out of a hole: the stem, the lit bend, its shadow."""
    c.put(x + 1, y + 1, (24, 14, 8, 110))
    c.put(x, y - 1, _t(IRON, 0.7))
    c.put(x, y, _t(STEEL, 1.25))


def board(c):
    x0, y0, x1, y1 = 50, 38, 136, 86
    for k, a in ((3, 40), (2, 60), (1, 80)):                                  # it stands off the wall: a shadow right and under
        c.rect(x0 + 3, y1 + k, x1 + k, y1 + k, (16, 20, 16, a))
        c.rect(x1 + k, y0 + 3, x1 + k, y1 + k - 1, (16, 20, 16, a))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            e = min(x - x0, x1 - x, y - y0, y1 - y)
            if e < 3:                                                         # the frame: a rounded batten, mitred
                top, left = y - y0 == e, x - x0 == e
                f = (1.35, 1.12, 0.80)[e] if top else (1.18, 1.02, 0.78)[e] if left else (0.52, 0.80, 0.98)[e] if y1 - y == e else (0.60, 0.84, 0.94)[e]
                c.put(x, y, _t(FRAME, f * (0.93 if (x * 3 + y * 5) % 11 == 0 else 1.0)))
            else:                                                             # hardboard: lighter at the top left, mottled, dark under the frame's lip
                f = 1.13 - 0.26 * (y - y0) / (y1 - y0) - 0.08 * (x - x0) / (x1 - x0)
                f *= (0.70 if y == y0 + 3 else 0.84 if y == y0 + 4 or x == x0 + 3 else 1.0)
                f *= (1.0, 1.03, 0.97, 1.0, 0.985)[(x * 7 + y * 11 + (x * y) % 5) % 5]
                c.put(x, y, _t(BOARD, f))
    for y in range(y0 + 6, y1 - 3, 4):                                        # the holes: dark, with a lit lower lip
        for x in range(x0 + 5, x1 - 3, 4):
            c.put(x, y, _t(BOARD, 0.34))
            c.put(x, y + 1, _t(BOARD, 1.22 - 0.2 * (y - y0) / (y1 - y0)))
    for (x, y) in ((x0 + 1, y0 + 1), (x1 - 1, y0 + 1), (x0 + 1, y1 - 1), (x1 - 1, y1 - 1)):
        c.put(x, y, _t(STEEL, 1.2))                                           # corner screws


def hammer(c, x, y):
    t = Hung(c)
    t.bar_v(x + 3, x + 5, y + 5, y + 25, ASH)
    for k in (9, 14, 19):
        t.put(x + 4, y + k, _t(ASH, 0.78))
    for k in range(19, 26):                                                   # a worn dark grip
        t.put(x + 3, y + k, _t(BLACK, 1.6)); t.put(x + 4, y + k, _t(BLACK, 1.25)); t.put(x + 5, y + k, _t(BLACK, 0.8))
    t.bar_h(x + 1, x + 7, y + 1, y + 4, STEEL)
    t.bar_h(x + 7, x + 9, y, y + 5, STEEL)                                    # the face
    for (dx, dy, f) in ((0, 1, 1.25), (-1, 2, 1.15), (0, 2, 1.0), (-2, 3, 1.0), (-1, 3, 0.8), (-2, 4, 0.7)):
        t.put(x + dx, y + dy, _t(STEEL, f))                                   # the claw, curving down
    t.hang()
    hook(c, x + 2, y + 6); hook(c, x + 6, y + 6)


def outline(c, x, y):
    """Its twin's painted silhouette, worn thin, and the two hooks with nothing on them."""
    pts = [(x + i, y) for i in range(0, 10)] + [(x + 9, y + i) for i in range(1, 5)] + [(x - 1, y + 1), (x - 2, y + 2), (x - 2, y + 3), (x - 2, y + 4), (x - 1, y + 4), (x, y + 4), (x + 1, y + 5), (x + 7, y + 5), (x + 8, y + 5)]
    pts += [(x + 2, y + i) for i in range(5, 26)] + [(x + 6, y + i) for i in range(5, 26)] + [(x + i, y + 26) for i in range(2, 7)]
    for (px, py) in pts:
        if (px * 5 + py * 3) % 13 != 0:
            c.put(px, py, _t(CREAM, 1.0 if (px + py) % 3 else 0.84))
    hook(c, x + 2, y + 6); hook(c, x + 6, y + 6)


def saw(c, x, y):
    """A tenon saw hung by its handle: a brass-backed blade pointing down, teeth on the left."""
    t = Hung(c)
    for k in range(0, 24):
        w = 9 - k // 5
        for i in range(w):
            f = 1.24 - 0.42 * i / 9.0 + (0.12 if (k + i) % 9 == 3 else 0.0)
            t.put(x + 10 - i, y + 9 + k, _t(STEEL, f))
        t.put(x + 11, y + 9 + k, _t(YEL, 0.95)); t.put(x + 12, y + 9 + k, _t(YEL, 0.60))
        if k % 2 == 0:
            t.put(x + 10 - w, y + 9 + k, _t(STEEL, 0.62))
    for yy in range(0, 10):                                                   # the handle, with the hole for a hand
        for xx in range(2, 13):
            if (xx in (2, 12) and yy in (0, 1, 8, 9)) or (4 < xx < 10 and 2 < yy < 6):
                continue
            f = 1.24 if yy in (0, 6) else 0.68 if yy in (2, 9) or xx == 12 else 1.0
            t.put(x + xx, y + yy, _t(BEECH, f))
    t.put(x + 4, y + 7, _t(YEL, 1.2)); t.put(x + 9, y + 7, _t(YEL, 1.2))
    t.hang()
    hook(c, x + 7, y + 2)


def spanner(c, x, y):
    t = Hung(c)
    t.bar_v(x + 2, x + 4, y + 7, y + 27, IRON)
    for k in range(11, 23):                                                   # the recess forged down the shank
        t.put(x + 3, y + k, _t(IRON, 0.62 if k < 22 else 1.2))
    for yy in range(0, 8):
        for xx in range(0, 8):
            if 2 <= xx <= 4 and yy < 4 or (xx in (0, 7) and yy in (0, 7)):
                continue
            t.put(x + xx, y + yy, _t(STEEL, 1.28 if yy == 0 or xx == 0 else 0.62 if xx == 7 or yy == 7 else 0.98))
    for xx in range(3, 6):
        t.put(x + xx, y + 5, _t(YEL, 0.9 if xx % 2 else 0.6))                 # the worm screw
    for (dx, dy) in ((1, 27), (5, 27), (1, 28), (5, 28), (2, 29), (3, 29), (4, 29)):
        t.put(x + dx, y + dy, _t(IRON, 1.0 if dx < 4 else 0.7))               # the hanging eye
    t.put(x + 3, y + 28, _t(BOARD, 0.4))
    t.hang()
    hook(c, x + 3, y + 3)


def screwdriver(c, x, y, col, flat=True):
    t = Hung(c)
    t.bar_v(x, x + 3, y + 1, y + 11, col)
    t.put(x + 1, y, _t(col, 1.25)); t.put(x + 2, y, _t(col, 0.95))
    for k in range(3, 10, 2):
        t.put(x + 2, y + k, _t(col, 0.60)); t.put(x, y + k, _t(col, 1.45))
    t.bar_h(x, x + 3, y + 12, y + 13, IRON)
    for k in range(14, 25):
        t.put(x + 1, y + k, _t(STEEL, 1.32)); t.put(x + 2, y + k, _t(STEEL, 0.72))
    if flat:
        for dx in range(0, 4):
            t.put(x + dx, y + 25, _t(STEEL, 1.15 - 0.15 * dx))
    t.hang()
    hook(c, x - 1, y + 13); hook(c, x + 4, y + 13)


def pliers(c, x, y):
    t = Hung(c)
    for k in range(0, 6):                                                     # jaws up
        t.put(x + 3, y + k, _t(STEEL, 1.25)); t.put(x + 4, y + k, _t(STEEL, 0.9)); t.put(x + 5, y + k, _t(STEEL, 0.60))
    for (dx, dy, f) in ((2, 5, 1.2), (6, 5, 0.6), (2, 6, 1.2), (3, 6, 1.0), (4, 6, 1.4), (5, 6, 0.8), (6, 6, 0.6), (3, 7, 0.9), (4, 7, 0.7), (5, 7, 0.6)):
        t.put(x + dx, y + dy, _t(IRON, f))
    for k in range(8, 21):
        o = min(3, (k - 6) // 2) if k < 17 else 2
        for i, f in enumerate((1.28, 0.80)):
            t.put(x + 3 - o + i, y + k, _t(RED, f)); t.put(x + 5 + o - 1 + i, y + k, _t(RED, f * 0.88))
    t.hang()
    hook(c, x + 4, y + 9)


def ring(c, cx, cy, r_out, r_in, col, core=None):
    """A roll of tape / a coil of flex: a thick ring lit from the top left."""
    t = Hung(c)
    for y in range(-r_out, r_out + 1):
        for x in range(-r_out, r_out + 1):
            d = (x * x + y * y) ** 0.5
            if r_in <= d <= r_out + 0.3:
                f = 1.02 - 0.05 * (x + y) * 6.0 / r_out
                mid = abs(d - (r_in + r_out) / 2.0) / max(0.5, (r_out - r_in) / 2.0)
                base = core if (core is not None and d < r_in + 1.1) else col
                t.put(cx + x, cy + y, _t(base, max(0.45, f * (1.10 - 0.28 * mid))))
    t.hang()
    hook(c, cx, cy - r_in)


def level(c, x0, x1, y):
    """The spirit level, lying on two pegs along the bottom."""
    t = Hung(c)
    t.bar_h(x0, x1, y, y + 4, YEL)
    for x in (x0, x1):
        for k in range(5):
            t.put(x, y + k, _t(BLACK, 1.5 - 0.2 * k))
    m = (x0 + x1) // 2
    for x in range(m - 3, m + 4):
        t.put(x, y + 1, _t(BLACK, 1.2)); t.put(x, y + 2, hexc('b9d86a') if x != m else hexc('eefac0')); t.put(x, y + 3, hexc('7fa040'))
    t.put(m - 2, y + 2, _t(BLACK, 1.0)); t.put(m + 2, y + 2, _t(BLACK, 1.0))
    t.hang()
    hook(c, x0 + 5, y + 5); hook(c, x1 - 5, y + 5)


def pegboard(c):
    board(c)
    hammer(c, 57, 43)
    saw(c, 68, 43)
    spanner(c, 84, 43)
    outline(c, 97, 43)
    screwdriver(c, 109, 43, RED)
    screwdriver(c, 116, 43, BLUE, False)
    pliers(c, 122, 43)
    level(c, 56, 92, 76)
    ring(c, 101, 77, 4, 2, BLACK, CREAM)
    ring(c, 122, 75, 6, 4, hexc('c9642c'))


def _solid(c, x0, y0, x1, y1, col, lid=2):
    """A box seen from a little above: a lit top `lid` px deep, the front, a dark right edge and foot."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if y < y0 + lid:
                f = 1.34 if y == y0 else 1.20
            else:
                f = 1.02 - 0.16 * (y - y0) / max(1, y1 - y0)
                f *= 1.12 if x == x0 else 0.66 if x == x1 else 1.0
                f *= 0.62 if y == y1 else 0.78 if y == y0 + lid else 1.0
            c.put(x, y, _t(col, f))


def workbench(c):
    x0, x1, top, base = 49, 137, 110, 144
    wood = hexc('86603f')
    c.shadow(93, base, 46, 2, 110)
    c.rect(x0 + 6, top + 8, x1 - 6, 131, (10, 14, 10, 74))                    # the dark under the bench
    for lx in (x0 + 7, x1 - 9):                                               # back legs, in shade
        c.rect(lx, top + 8, lx + 2, base - 3, _t(wood, 0.40))
    for y in range(129, 135):                                                 # the lower shelf: a top and a lip
        for x in range(x0 + 3, x1 - 2):
            f = (0.86, 0.92, 0.98, 0.70, 0.62, 0.42)[y - 129] * (0.9 if (x * 3 + y) % 13 == 0 else 1.0)
            c.put(x, y, _t(wood, f))
    # on the shelf: a cantilever toolbox, a crate of offcuts, a paint tin
    _solid(c, 61, 119, 82, 131, RED, 3)
    c.hline(62, 81, 125, _t(RED, 0.50)); c.hline(62, 81, 126, _t(RED, 1.26))
    c.rect(66, 117, 77, 117, _t(IRON, 1.3)); c.put(66, 118, IRON); c.put(77, 118, _t(IRON, 0.7))
    for x in (65, 77):
        c.rect(x, 124, x + 1, 127, _t(STEEL, 1.15)); c.put(x + 1, 127, _t(STEEL, 0.6))
    for (x, yt, col) in ((95, 117, STEEL), (98, 115, hexc('9a6238')), (101, 118, IRON), (104, 114, STEEL), (107, 117, YEL)):
        for y in range(yt, 124):
            c.put(x, y, _t(col, 1.24 if y > yt else 1.45)); c.put(x + 1, y, _t(col, 0.70))
    _solid(c, 93, 122, 110, 131, hexc('9f7c4e'), 1)
    c.hline(94, 109, 126, _t(hexc('9f7c4e'), 0.48))
    for x in range(116, 126):                                                 # the tin: a cylinder with a drip
        u = (x - 116) / 9.0
        f = 0.85 + 0.45 * max(0.0, 1.0 - abs(u - 0.3) * 2.6) - 0.35 * max(0.0, u - 0.6)
        for y in range(121, 132):
            c.put(x, y, _t(CREAM if 124 <= y <= 128 else STEEL, f * (0.7 if y == 131 else 1.0)))
        c.put(x, 120, _t(STEEL, 1.3 if x < 122 else 0.9))
    for (x, y) in ((119, 121), (119, 122), (119, 123), (119, 124), (119, 125), (120, 121), (120, 122)):
        c.put(x, y, _t(hexc('4f7a5c'), 1.15))
    for lx in (x0 + 2, x1 - 6):                                               # front legs: square posts, a lit left face
        for y in range(top + 6, base + 1):
            for i, f in enumerate((1.18, 1.04, 0.98, 0.84, 0.56)):
                c.put(lx + i, y, _t(wood, f * (0.62 if y < top + 9 else 1.0) * (0.92 if (y * 5 + i) % 9 == 0 else 1.0)))
    # the top: 3 px of worn surface seen from above, a thick front edge, the dark line under it
    for x in range(x0, x1 + 1):
        for y in range(top - 2, top + 6):
            k = y - (top - 2)
            f = (1.36, 1.46, 1.40, 1.10, 1.00, 0.90, 0.74, 0.42)[k]
            if k < 3 and (x * 5 + k * 17) % 19 < 3:
                f *= 0.86
            if 3 <= k < 7 and (x + k * 9) % 17 < 4:
                f *= 0.88
            if (x == x0 or x == x1) and k == 0:
                continue
            c.put(x, y, _t(wood, f * (0.8 if x == x1 else 1.0)))
    for (x, n) in ((62, 5), (85, 7), (112, 4)):                               # saw cuts and a burn on the surface
        c.hline(x, x + n, top, _t(wood, 0.72))
    c.ellipse(97, top - 1, 4, 1, (34, 26, 22, 120))
    # on it: a jar of nails, a tobacco tin, a rag, loose nuts, the vice
    for x in range(76, 82):
        for y in range(101, 109):
            c.put(x, y, (*hexc('9fb4b0')[:3], 150) if y < 104 else _t(IRON, 1.5 if (x * 3 + y * 2) % 4 == 0 else 0.9))
        c.put(x, 100, _t(YEL, 1.2 if x < 80 else 0.75))
    c.rect(76, 101, 76, 108, hexc('d8e6e0')); c.put(81, 105, _t(IRON, 0.5))
    _solid(c, 85, 105, 92, 109, hexc('2f6a5a'), 2)
    for (x, y) in ((100, 108), (103, 109), (106, 108)):
        c.put(x, y, _t(STEEL, 1.4)); c.put(x + 1, y, _t(STEEL, 0.7)); c.put(x, y + 1, _t(IRON, 0.5))
    for (x, y, f) in ((110, 108, 1.2), (111, 107, 1.3), (112, 107, 1.1), (113, 108, 0.9), (114, 107, 1.25), (115, 108, 1.0), (111, 108, 0.95), (112, 109, 0.8), (113, 109, 0.7), (114, 109, 0.62), (116, 109, 0.7), (115, 109, 0.8)):
        c.put(x, y, _t(hexc('b5533f'), f))
    _solid(c, 122, 106, 133, 110, IRON, 1)                                    # the vice: base, two jaws, screw, handle
    _solid(c, 121, 99, 126, 106, STEEL, 2)
    _solid(c, 129, 99, 133, 106, STEEL, 2)
    for x in range(127, 129):
        c.put(x, 100, _t(BLACK, 1.2)); c.put(x, 103, _t(STEEL, 1.2)); c.put(x, 104, _t(IRON, 0.7))
    for x in range(134, 140):
        c.put(x, 103, _t(STEEL, 1.35)); c.put(x, 104, _t(STEEL, 0.65))
    c.vline(139, 99, 108, _t(STEEL, 1.1)); c.put(139, 98, _t(STEEL, 1.5)); c.put(139, 109, _t(IRON, 0.8))
    # the lamp clamped at the left: a jointed arm, an enamel shade lit inside its mouth
    c.rect(52, 106, 56, 109, _t(IRON, 0.9)); c.hline(52, 56, 106, _t(IRON, 1.4))
    c.line(54, 105, 56, 96, _t(IRON, 1.25)); c.line(55, 105, 57, 96, _t(IRON, 0.7))
    c.line(56, 95, 63, 90, _t(IRON, 1.25)); c.line(56, 96, 63, 91, _t(IRON, 0.7))
    c.rect(56, 95, 57, 96, _t(STEEL, 1.4))
    green = hexc('3f7452')
    for k in range(0, 7):
        for x in range(65 - k // 2 - 1, 68 + k):
            u = (x - (64 - k // 2)) / (4.0 + 1.5 * k)
            c.put(x, 88 + k, _t(green, 1.42 - 0.85 * u))
    for x in range(61, 75):
        c.put(x, 95, hexc('f2dc9a') if 63 <= x <= 71 else _t(green, 0.6))



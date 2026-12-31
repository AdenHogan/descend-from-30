#!/usr/bin/env python3
"""THE LOBBY'S WALL AND FLOOR (round 59: "make sure our backgrounds have that good depth again"). It was the oldest drawing in the building (round 12: flat rectangles, blank coloured notices, scribbled
marble) round the best one, the way out (tools/art/lobby_exit.py). Drawn by tools/art/corridor.py, which saves assets/corridor/corridor_lobby*.png:   python3 tools/art/corridor.py --lobby

A once-smart entrance hall, 1120 x 192, one fixed light from the upper left like every sprite (the game's own lamps and gloom do the rest):
  - a dentilled cornice, raised plaster panels, a moulded dado rail;
  - a marble wainscot, its slabs cut from one block and opened like a book (each pair mirrored), with a dark inlay, over a black marble plinth; polished chequered marble on the floor;
  - the LETTERBOXES, a joiner's unit that stands on the dado rail: brass doors with slots, cards and locks, a sorting shelf; post in the slots; more of them forced as the day goes on;
  - the RESIDENTS' BOARD: the building's own notices, the very sprites that hang in the corridors (one drawing per thing);
  - the FLOOR DIRECTORY by the lift: white letters pressed into black felt behind glass. They fall out as the day goes on.
Lamps hang at local x 320, 438, 640, 736 (scripts/floor_lighting.gd LOBBY_SCONCE_X - 115), y 55: their wall is kept bare. The way out covers x 475-602."""
import math
import os
import random

from PIL import Image

from pixlib import Canvas, hexc, mix, shade

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
DECALS = os.path.join(ROOT, 'assets', 'corridor', 'decals')
CW, CH = 1120, 192
WALL_TOP, RAIL_Y, SKIRT_Y, FLOOR_Y = 16, 96, 154, 160
LAMPS = (320, 438, 640, 736)
EXIT = (475, 602)
LIFT = (893, 1003)
WALL = hexc('c9b894')
STONE = hexc('c9bfa8')
MARBLE, BLACK = hexc('d8d2c4'), hexc('3e3a36')
INLAY = hexc('4c4a40')
BRASS = hexc('b58f4a')
WOOD = hexc('5f3b27')
PAPER = hexc('e8e2d0')
BANK = (166, 20, 305, 95)                      # the letterboxes, crown to rail
GRID = (172, 34, 8, 4)                         # first door x, y, columns, rows (pitch 16 x 13)
BOARD = (333, 25, 425, 89)
DIRECTORY = (773, 27, 843, 83)
PANELS = [(22, 64), (70, 112), (118, 160), (619, 661), (667, 709), (715, 757), (763, 853), (960, 1002)]


# --- helpers ---------------------------------------------------------------------------------------------------------------------------
def h2(x, y, s=0):
    n = (x * 374761393 + y * 668265263 + s * 1274126177) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffff) / 65535.0


def cloud(x, y, s=0):
    """Smooth noise, 0..1."""
    x0, y0 = math.floor(x), math.floor(y)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = h2(x0, y0, s) * (1 - fx) + h2(x0 + 1, y0, s) * fx
    b = h2(x0, y0 + 1, s) * (1 - fx) + h2(x0 + 1, y0 + 1, s) * fx
    return a * (1 - fy) + b * fy


def dim(c, x, y, k):
    if 0 <= x < CW and 0 <= y < CH:
        c.px[x, y] = shade(c.px[x, y], k)


def cast(c, x0, y0, x1, y1, down=3, right=2):
    """The soft shadow a thing hung on the wall throws below it and to its right."""
    for i in range(1, down + 1):
        for x in range(x0 + 1, x1 + 1 + min(i, right)):
            dim(c, x, y1 + i, 0.58 + 0.13 * i)
    for i in range(1, right + 1):
        for y in range(y0 + 2, y1 + 1):
            dim(c, x1 + i, y, 0.62 + 0.14 * i)


def bevel(c, x0, y0, x1, y1, col, hi=1.22, lo=0.56, lo2=0.70):
    """A raised plate: lit along the top and the left, in shade along the bottom and the right."""
    c.rect(x0, y0, x1, y1, col)
    c.hline(x0, x1, y1, shade(col, lo))
    c.vline(x1, y0, y1, shade(col, lo2))
    c.vline(x0, y0, y1 - 1, shade(col, 1 + (hi - 1) * 0.6))
    c.hline(x0, x1 - 1, y0, shade(col, hi))


def words(c, x, y, word, col):
    import furn
    furn.text3(c, x, y, word, col)
    return furn.text3_width(word)


# --- the wall ----------------------------------------------------------------------------------------------------------------------------
def plaster(c):
    for y in range(WALL_TOP, RAIL_Y):
        for x in range(CW):
            n = cloud(x / 31.0, y / 15.0, 3) * 0.7 + cloud(x / 9.0, y / 6.0, 4) * 0.3
            c.px[x, y] = shade(WALL, 0.965 + 0.02 * int(n * 4))


def dentils(c):
    """The cornice's blocks, the way out's own order carried round the hall."""
    face = hexc('ddd0b0')
    for x in range(0, CW, 7):
        for y in range(12, 16):
            for i in range(7):
                if x + i >= CW:
                    continue
                if i >= 4:
                    c.px[x + i, y] = shade(face, 0.50 if y > 12 else 0.62)
                else:
                    c.px[x + i, y] = shade(face, (1.10 if y == 12 else 0.98) * (0.74 if i == 3 else (1.05 if i == 0 else 1.0)) * (0.72 if y == 15 else 1.0))
    c.hline(0, CW - 1, WALL_TOP, shade(WALL, 0.60))
    c.hline(0, CW - 1, WALL_TOP + 1, shade(WALL, 0.80))


def moulding(c, x0, y0, x1, y1):
    """A raised plaster frame three pixels wide, mitred, with a sunk field inside it."""
    near, far = (1.16, 1.02, 0.74), (0.66, 0.94, 1.16)
    base = shade(WALL, 1.03)
    for y in range(y0 + 3, y1 - 2):
        for x in range(x0 + 3, x1 - 2):
            v = (y - y0) / float(y1 - y0)
            dim(c, x, y, 0.955 + 0.05 * round(v * 4) / 4)
    for i in range(3):
        c.hline(x0 + i, x1 - i, y1 - i, shade(base, far[i]))
        c.vline(x1 - i, y0 + i, y1 - i, shade(base, far[i]))
        c.vline(x0 + i, y0 + i, y1 - i, shade(base, near[i]))
        c.hline(x0 + i, x1 - i, y0 + i, shade(base, near[i]))
    for x in range(x0 + 3, x1 - 2):                      # the frame's own shade on the field
        dim(c, x, y0 + 3, 0.88)
    for y in range(y0 + 4, y1 - 2):
        dim(c, x0 + 3, y, 0.92)
    for x in range(x0 + 1, x1 + 2):                      # ...and on the wall under it
        dim(c, x, y1 + 1, 0.80)
    for y in range(y0 + 1, y1 + 1):
        dim(c, x1 + 1, y, 0.86)


def rail(c):
    for y, h in ((RAIL_Y, 'e6d8b2'), (RAIL_Y + 1, 'c8b486'), (RAIL_Y + 2, '9c875c'), (RAIL_Y + 3, '5a4a30')):
        c.hline(0, CW - 1, y, hexc(h))
    for x in range(0, CW, 96):                            # its lengths butt together
        c.vline(x + 40, RAIL_Y, RAIL_Y + 3, hexc('6a5a3c'))


# --- marble ------------------------------------------------------------------------------------------------------------------------------
def veins(w, h, seed, n=3):
    rng = random.Random(seed)
    m = [[0.0] * w for _ in range(h)]

    def walk(x, y, ang, s, left):
        base = ang
        while left > 0 and -4 <= x < w + 4 and -2 <= y < h + 2 and s > 0.16:
            xi, yi = int(round(x)), int(round(y))
            for ox, k in ((0, 1.0), (1, 0.45), (-1, 0.35)):
                if 0 <= xi + ox < w and 0 <= yi < h:
                    m[yi][xi + ox] = max(m[yi][xi + ox], s * k)
            ang = base + (ang - base) * 0.8 + rng.uniform(-0.42, 0.42)
            x += math.cos(ang)
            y += math.sin(ang)
            left -= 1
            s *= rng.uniform(0.968, 1.0)
            if s > 0.42 and rng.random() < 0.055:
                walk(x, y, base + rng.choice((-1, 1)) * rng.uniform(0.5, 1.0), s * 0.62, left // 2)
    for i in range(n):
        walk(rng.uniform(-w * 0.3, w * 0.8), -1.0, math.radians(rng.uniform(44, 72)), rng.uniform(0.62, 1.0), h * 2)
    return m


def stone_tone(v, dark=False):
    if dark:                                              # black marble carries PALE veins
        return 1.17 if v >= 0.75 else (1.09 if v >= 0.48 else (1.04 if v >= 0.28 else 1.0))
    return 0.80 if v >= 0.75 else (0.875 if v >= 0.48 else (0.94 if v >= 0.28 else 1.0))


def wainscot(c, broken=()):
    """The slabs, 48 px each, every pair a mirror of itself (one block, sawn and opened like a book)."""
    y0, y1 = RAIL_Y + 4, SKIRT_Y - 1
    maps = [veins(47, y1 - y0 + 1, 5900 + i) for i in range(6)]
    for i, x0 in enumerate(range(0, CW, 48)):
        m = maps[(i // 2 * 5) % 6]
        flip = i % 2 == 1
        tone = 0.985 + 0.03 * h2(i // 2, 7)
        for y in range(y0, y1 + 1):
            for x in range(x0, min(CW, x0 + 48)):
                u = x - x0
                if u == 47:
                    c.px[x, y] = hexc('6e675a')           # the joint
                    continue
                v = m[y - y0][46 - u if flip else u]
                k = tone * stone_tone(v) * (0.985 + 0.012 * int(cloud(x / 8.0, y / 5.0, 11) * 3))
                s = abs((u / 47.0) + (y - y0) / 150.0 - 0.36)                           # the polish: a slanting sheen across each slab
                k += 0.055 if s < 0.055 else (0.028 if s < 0.12 else 0.0)
                if y >= y1 - 5:
                    k *= 0.97
                k *= 1.07 if u == 0 else (0.84 if u == 46 else 1.0)
                c.px[x, y] = shade(MARBLE, k)
        for x in range(x0, min(CW, x0 + 47)):              # the inlay: two dark lines let into the stone
            for yy, k in ((105, 0.86), (106, 1.15), (147, 0.86), (148, 1.15)):
                c.px[x, yy] = shade(INLAY, k)
            dim(c, x, 107, 0.92)
            dim(c, x, 149, 1.05)
    for x in range(CW):                                    # the rail's shadow
        dim(c, x, y0, 0.66)
        dim(c, x, y0 + 1, 0.86)
    for (sx, kind) in broken:                              # (run 2 and 3) cracked right across, or gone from the wall
        slab_broken(c, sx, kind, y0, y1)
    for y, k in ((SKIRT_Y, 1.42), (SKIRT_Y + 1, 1.16), (SKIRT_Y + 2, 0.98), (SKIRT_Y + 3, 0.90), (SKIRT_Y + 4, 0.80), (SKIRT_Y + 5, 0.52)):
        for x in range(CW):                                # the black plinth
            v = cloud(x / 5.0, y / 2.0, 21)
            c.px[x, y] = shade(BLACK, k * (1.10 if v > 0.74 else 1.0))


def slab_broken(c, x0, kind, y0, y1):
    rng = random.Random(x0 * 7 + len(kind))
    if kind == 'off':                                      # the slab has come away: the render behind it, the dabs that held it, its lip
        for y in range(108, 147):
            for x in range(x0 + 1, x0 + 46):
                edge = min(x - x0, x0 + 46 - x, y - 107, 147 - y)
                k = 0.60 + 0.09 * int(cloud(x / 6.0, y / 5.0, 31) * 3)
                if y - 107 <= 3 or x - x0 <= 2:
                    k *= 0.62                              # in the shade of what is left
                c.px[x, y] = shade(hexc('9a9282'), k)
                if edge == 1 and (y > 140 or x > x0 + 43):
                    c.px[x, y] = shade(MARBLE, 0.92)       # the broken edge catches the light
        for (dx, dy) in ((10, 12), (34, 11), (12, 29), (35, 30), (23, 20)):
            for yy in range(-3, 4):
                for xx in range(-4, 5):
                    if (xx / 4.4) ** 2 + (yy / 3.2) ** 2 <= 1.0:
                        c.px[x0 + dx + xx, 107 + dy + yy] = shade(hexc('b9b19e'), 0.98 - 0.05 * (yy + xx * 0.5))
        for i in range(9):                                 # what is left of it at the foot of the wall
            w, h = rng.randrange(4, 11), rng.randrange(3, 7)
            sx, sy = x0 + rng.randrange(-8, 48), FLOOR_Y + 1 + rng.randrange(0, 4)
            pts = [(sx, sy), (sx + w // 2, sy - h), (sx + w, sy - 1)]
            c.poly(pts, shade(MARBLE, rng.uniform(0.74, 0.98)))
            c.line(sx, sy, sx + w // 2, sy - h, shade(MARBLE, 1.12))
            c.hline(sx, sx + w, sy + 1, shade(BLACK, 0.6))
        return
    x, y = x0 + rng.randrange(8, 38), y0 + 3
    ang = rng.choice((-1, 1)) * rng.uniform(0.3, 0.9)
    while y < y1 - 1 and x0 + 1 < x < x0 + 46:             # a crack: a dark line with a lit lip
        c.px[int(x), y] = hexc('4e483e')
        dim(c, int(x) + 1, y, 1.10)
        if rng.random() < 0.10:
            bx, by, d = x, y, rng.choice((-1, 1))
            for _ in range(rng.randrange(4, 11)):
                bx += d
                by += rng.choice((0, 0, 1))
                if x0 < bx < x0 + 46 and by < y1:
                    c.px[int(bx), by] = hexc('6a6356')
        x += ang * rng.uniform(0.0, 1.8) + rng.uniform(-0.5, 0.5)
        y += 1


def floor(c):
    """Polished marble squares: each a slab with an edge, and in the ones by the wall the wall itself, upside down."""
    rows = [160, 168, 178, 192]
    maps = [veins(32, 14, 6100 + i, 2) for i in range(7)]
    for r in range(3):
        y0, y1 = rows[r], rows[r + 1] - 1
        for i, x0 in enumerate(range(0, CW, 32)):
            white = (i + r) % 2 == 1
            m = maps[(i * 3 + r * 2) % 7]
            tone = 0.965 + 0.07 * h2(i, r, 5)
            for y in range(y0, y1 + 1):
                for x in range(x0, min(CW, x0 + 32)):
                    u = x - x0
                    v = m[y - y0][31 - u if (i // 2) % 2 else u]
                    k = tone * stone_tone(v * 0.8, not white)
                    base = MARBLE if white else BLACK
                    f = max(0.0, 1.0 - (y - FLOOR_Y) / 17.0)            # the reflection dies away from the wall
                    if white:
                        k *= 1.0 - 0.17 * f * (0.7 if (x // 3) % 2 else 1.0)
                    else:
                        k += 0.16 * f * (1.0 if (x // 3) % 2 else 0.6)
                    if y == y0:
                        k *= 1.10 if r else 1.0
                    elif y == y1:
                        k *= 0.70
                    if u == 0:
                        k *= 1.08
                    elif u == 31:
                        k *= 0.76
                    c.px[x, y] = shade(base, k)
    for x in range(CW):                                                   # the plinth's own dark along the wall
        dim(c, x, FLOOR_Y, 0.50)
        dim(c, x, FLOOR_Y + 1, 0.74)
        dim(c, x, FLOOR_Y + 2, 0.90)


def pilaster(c, a, b):
    flute = (0.40, 1.12, 1.0, 0.70, 1.08, 0.94, 0.68, 1.04, 0.90, 0.66, 1.0, 0.86, 0.62, 0.84, 0.72, 0.34)
    for x in range(a, b + 1):
        k = flute[min(15, x - a)]
        for y in range(WALL_TOP - 2, FLOOR_Y):
            c.px[x, y] = shade(STONE, k * (0.99 + 0.02 * h2(x // 3, y // 5, 41)))
    flat = lambda x: 0.42 if x == a else (0.36 if x == b else (1.06 if x == a + 1 else (0.78 if x >= b - 2 else 1.0)))
    for y, k in ((14, 1.16), (15, 1.0), (16, 0.62), (17, 0.96), (18, 0.92), (19, 1.14), (20, 0.90), (21, 0.52),
                 (146, 0.60), (147, 1.16), (148, 0.98), (149, 0.60), (150, 1.12), (151, 0.96), (152, 0.94), (153, 0.92), (154, 0.90), (155, 0.88), (156, 0.86), (157, 0.84), (158, 0.80), (159, 0.50)):
        for x in range(a, b + 1):
            c.px[x, y] = shade(STONE, k * flat(x))


# --- what hangs on it ---------------------------------------------------------------------------------------------------------------------
def letterboxes(c, forced):
    x0, y0, x1, y1 = BANK
    for i, k in ((1, 0.60), (2, 0.74), (3, 0.88)):                         # its shadow on the plaster, right
        for y in range(y0 + 3 + i, y1 + 1):
            dim(c, x1 + i, y, k)
    for y in range(y0, y1 + 1):                                            # the carcass: straight-grained mahogany
        for x in range(x0, x1 + 1):
            g = cloud(x / 17.0, y * 0.9, 51)
            c.px[x, y] = shade(WOOD, 0.90 + 0.05 * int(g * 4))
    c.vline(x0, y0 + 4, y1, shade(WOOD, 0.46))
    c.vline(x0 + 1, y0 + 4, y1, shade(WOOD, 1.22))
    c.vline(x1 - 1, y0 + 4, y1, shade(WOOD, 0.66))
    c.vline(x1, y0 + 4, y1, shade(WOOD, 0.40))
    for i, k in enumerate((1.36, 1.06, 0.80, 0.46)):                       # the crown stands proud of it
        c.hline(x0 - 2 + (i > 2), x1 + 2 - (i > 2), y0 + i, shade(WOOD, k))
    c.hline(x0 + 1, x1 - 1, y0 + 4, shade(WOOD, 0.56))
    c.hline(x0 + 2, x1 - 2, y0 + 5, shade(WOOD, 0.78))
    # a brass plate in the frieze
    bevel(c, 217, 25, 254, 31, shade(BRASS, 1.0), 1.32, 0.52, 0.70)
    import furn
    words(c, 236 - furn.text3_width('LETTERS') // 2, 26, 'LETTERS', hexc('3a2812'))
    gx, gy, cols, rows = GRID
    c.rect(gx - 2, gy - 2, gx + cols * 16, gy + rows * 13 - 1, shade(WOOD, 0.46))      # the doors are let in
    c.hline(gx - 2, gx + cols * 16, gy + rows * 13, shade(WOOD, 1.20))
    for r in range(rows):
        for k in range(cols):
            n = r * cols + k
            if n not in forced:
                letterbox(c, gx + k * 16, gy + r * 13, n)
    for n in sorted(forced, key=lambda v: -(v % cols)):
        letterbox_open(c, gx + (n % cols) * 16, gy + (n // cols) * 13, n, forced[n])
    # the sorting shelf, and the unit's foot down to the rail
    for x in range(x0 - 3, x1 + 4):
        for y, k in ((88, 1.42), (89, 1.10), (90, 0.92), (91, 0.52)):
            c.px[x, y] = shade(WOOD, k * (0.97 + 0.04 * int(cloud(x / 13.0, 2.0, 52) * 3)))
    for x in range(x0, x1 + 1):
        for y, k in ((92, 0.52), (93, 0.70), (94, 0.86), (95, 0.70)):
            c.px[x, y] = shade(WOOD, k)
    for i, k in ((92, 0.62), (93, 0.78), (94, 0.90)):
        for x in list(range(x0 - 3, x0)) + list(range(x1 + 1, x1 + 5)):
            dim(c, x, i, k)
    for (px0, n, t) in ((186, 5, 0), (206, 3, 1), (262, 4, 2)):            # flyers and unclaimed post on the shelf: little stacks, their feet on it
        stack(c, px0, 87, n, t)


def stack(c, x, y, n, seed):
    cols = (hexc('e8e2d0'), hexc('d8c9a0'), hexc('c9d4d8'), hexc('d9a898'))
    w = 11 + seed % 3 * 2
    for i in range(n):
        o = int(h2(i, seed, 61) * 3) - 1
        col = cols[int(h2(i, seed, 62) * 4) % 4]
        c.hline(x + o, x + w + o, y - i, shade(col, 0.80 if i % 2 else 0.94))
        c.px[x + w + o, y - i] = shade(col, 0.60)
    top = cols[int(h2(n - 1, seed, 62) * 4) % 4]
    c.hline(x + 1, x + w - 1, y - n, shade(top, 1.10))
    for i in range(1, 4):
        dim(c, x + w + i, y, 0.62 + 0.1 * i)


def letterbox(c, x, y, n):
    tone = 0.93 + 0.13 * h2(n, 3, 71)
    col = shade(BRASS, min(1.0, tone))
    for yy in range(11):
        for xx in range(14):
            k = 1.03 - 0.018 * yy + (0.03 if cloud((x + xx) / 4.0, (y + yy) / 5.0, 72) > 0.66 else 0.0)
            c.px[x + xx, y + yy] = shade(col, k)
    c.hline(x, x + 13, y + 10, shade(col, 0.50))
    c.vline(x + 13, y, y + 10, shade(col, 0.62))
    c.vline(x, y, y + 9, shade(col, 1.20))
    c.hline(x, x + 12, y, shade(col, 1.34))
    c.hline(x + 2, x + 11, y + 2, shade(col, 0.74))                        # the flap over the slot...
    c.hline(x + 2, x + 11, y + 3, hexc('150e08'))                          # ...the slot...
    c.hline(x + 2, x + 11, y + 4, shade(col, 1.40))                        # ...and its worn lower lip
    kind = h2(n, 9, 73)
    c.rect(x + 2, y + 6, x + 8, y + 8, shade(col, 0.60))                   # the card and its holder
    if kind > 0.12:
        card = PAPER if kind < 0.72 else hexc('dccf9e')
        c.rect(x + 3, y + 6, x + 8, y + 8, card)
        c.hline(x + 3, x + 8, y + 8, shade(card, 0.84))
        for i in range(2 + int(h2(n, 1, 74) * 3)):
            c.px[x + 4 + i, y + 7] = hexc('4a4450') if (i + n) % 4 else shade(card, 0.86)
    c.px[x + 11, y + 6] = shade(col, 1.42)                                 # the lock
    c.px[x + 11, y + 7] = hexc('2a1c0c')
    c.px[x + 11, y + 8] = shade(col, 0.72)
    if h2(n, 5, 75) > 0.80:                                                # post still in it
        env = (PAPER, hexc('d4dbe0'), hexc('e2cfa4'))[n % 3]
        w = 6 + n % 3
        c.rect(x + 3, y + 3, x + 3 + w, y + 5, env)
        c.hline(x + 3, x + 3 + w, y + 3, shade(env, 1.14))
        c.hline(x + 3, x + 3 + w, y + 5, shade(env, 0.72))
        c.vline(x + 3 + w, y + 3, y + 5, shade(env, 0.80))
        c.hline(x + 4, x + 4 + w, y + 6, shade(col, 0.56))


def letterbox_open(c, x, y, n, full):
    """Forced: the dark of the box, whatever was left in it, and its door hanging open over the next one."""
    for yy in range(11):
        for xx in range(14):
            k = 0.5 + 0.5 * (yy / 10.0) - (0.25 if xx < 3 else 0.0)
            c.px[x + xx, y + yy] = shade(hexc('30241a'), max(0.25, k))
    c.hline(x, x + 13, y + 10, shade(WOOD, 0.95))                          # its floor catches the light
    if full:
        for i, (w, col) in enumerate(((10, PAPER), (8, hexc('c9d4d8')), (9, hexc('dccf9e')))[:full]):
            yy = y + 9 - i * 2
            c.hline(x + 3, x + 3 + w - 1, yy, shade(col, 0.62))
            c.hline(x + 3 + i % 2, x + 3 + w - 1, yy - 1, shade(col, 0.95))
    col = shade(BRASS, 0.86)
    for i in range(5):                                                     # the door, end-on: hinged at the left
        xx = x - 1 - i
        for yy in range(y + i // 2, y + 11 + (i + 1) // 2):
            c.px[xx, yy] = shade(col, 0.66 - 0.04 * i)
        c.px[xx, y + i // 2] = shade(col, 1.15)
    for yy in range(y + 2, y + 13):
        c.px[x - 6, yy] = shade(BRASS, 1.34)                               # its near edge
        dim(c, x - 7, yy, 0.60)
        dim(c, x - 8, yy + 1, 0.80)


def envelope(c, x, y, seed):
    col = (PAPER, hexc('dfe4e6'), hexc('d9c490'), hexc('e6d2c4'))[seed % 4]
    w = 9 + seed % 3
    for i, (a, b, k) in enumerate(((2, w + 2, 1.10), (1, w + 1, 1.0), (1, w + 1, 0.97), (0, w, 0.93))):
        c.hline(x + a, x + b, y + i, shade(col, k))
    c.line(x + 2, y, x + w // 2 + 1, y + 2, shade(col, 0.74))              # the flap's fold
    c.line(x + w + 1, y, x + w // 2 + 2, y + 2, shade(col, 0.80))
    if seed % 2:
        c.px[x + w, y + 1] = hexc('a8483c')
    for xx in range(x + 1, x + w + 2):
        dim(c, xx, y + 4, 0.52)
    dim(c, x + w + 2, y + 2, 0.66)
    dim(c, x + w + 1, y + 3, 0.60)


def frame(c, x0, y0, x1, y1, col, w=3):
    prof = ((1.26, 1.02, 0.66), (0.50, 0.86, 1.22))
    for i in range(w):
        c.hline(x0 + i, x1 - i, y1 - i, shade(col, prof[1][i]))
        c.vline(x1 - i, y0 + i, y1 - i, shade(col, prof[1][i] * 1.06))
        c.vline(x0 + i, y0 + i, y1 - i, shade(col, prof[0][i] * 0.94))
        c.hline(x0 + i, x1 - i, y0 + i, shade(col, prof[0][i]))


def sprite(name):
    from PIL import Image
    return Image.open(os.path.join(DECALS, name + '.png')).convert('RGBA')


def board(c, run):
    """The residents' board. The sheets are the corridors' own (assets/corridor/decals); a sheet that has gone leaves its clean patch and its pin."""
    x0, y0, x1, y1 = BOARD
    cast(c, x0, y0, x1, y1, 4, 3)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            n = h2(x, y, 81)
            c.px[x, y] = shade(hexc('a27a4e'), 0.95 + 0.05 * int(cloud(x / 7.0, y / 5.0, 82) * 3) - (0.16 if n > 0.90 else 0.0) + (0.12 if n < 0.07 else 0.0))
    frame(c, x0, y0, x1, y1, hexc('7a4e30'))
    for x in range(x0 + 3, x1 - 2):
        dim(c, x, y0 + 3, 0.66)
        dim(c, x, y0 + 4, 0.86)
    for y in range(y0 + 4, y1 - 2):
        dim(c, x0 + 3, y, 0.74)
    sheets = [('notice_bins', 337, 29), ('notice_meeting', 336, 56), ('poster_lost_cat', 389, 29), ('poster_lessons', 388, 58)]
    gone = {1: (), 2: ('notice_meeting',), 3: ('notice_meeting', 'poster_lessons')}[run]
    for name, x, y in sheets:
        im = sprite(name)
        if name not in gone:
            c.img.alpha_composite(im, (x, y))
            continue
        a = im.load()
        xs = [i for i in range(im.width) if a[i, im.height // 2][3] > 200]
        for yy in range(y + 4, y + im.height - 5):
            for xx in range(x + xs[0] + 1, x + xs[-1]):
                dim(c, xx, yy, 1.10)                                       # cork the light has not reached
        c.px[x + im.width // 2, y + 3] = hexc('b8322a')
        c.px[x + im.width // 2 + 1, y + 4] = hexc('5a3820')
        for i in range(4):                                                 # the torn corner still under the pin
            c.hline(x + im.width // 2 - 3 + i, x + im.width // 2 + 3 - i, y + 4 + i, shade(PAPER, 1.0 - 0.06 * i))
        c.px[x + im.width // 2, y + 4] = hexc('d8483c')
    c.px = c.img.load()


def directory(c, run):
    """The floor directory: a brass case, black felt with its grooves, letters pushed in. They drop as the day goes on and lie along the bottom."""
    x0, y0, x1, y1 = DIRECTORY
    cast(c, x0, y0, x1, y1, 4, 3)
    felt = hexc('26231f')
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c.px[x, y] = shade(felt, 1.10 if (y - y0) % 3 == 0 else (0.86 if (y - y0) % 3 == 1 else 0.96))
    frame(c, x0, y0, x1, y1, BRASS)
    for x in range(x0 + 3, x1 - 2):
        dim(c, x, y0 + 3, 0.45)
        dim(c, x, y0 + 4, 0.70)
    rng = random.Random(77 + run)
    lost = {1: 0.0, 2: 0.10, 3: 0.24}[run]
    import furn

    def line(y, left, right, col):
        for word, x in ((left, x0 + 6), (right, x1 - 5 - furn.text3_width(right))):
            for ch in word:
                w = furn.text3_width(ch)
                if ch != ' ' and rng.random() >= lost:
                    furn.text3(c, x, y + 1, ch, shade(felt, 0.35))         # each letter stands off the felt
                    furn.text3(c, x, y, ch, col)
                x += w + 1
    white, gold = hexc('ece6d4'), hexc('d8b45e')
    line(y0 + 6, 'FLOOR', 'FLATS', gold)
    c.hline(x0 + 6, x1 - 5, y0 + 13, shade(gold, 0.62))
    for i, (a, b) in enumerate((('21-30', '2101-3003'), ('11-20', '1101-2005'), ('1-10', '101-1005'))):
        line(y0 + 17 + i * 8, a, b, white)
    c.hline(x0 + 6, x1 - 5, y0 + 42, shade(gold, 0.40))
    line(y0 + 45, 'CARETAKER', 'G', white)
    for i in range({1: 0, 2: 6, 3: 15}[run]):                              # the fallen ones
        x, y = x0 + 5 + rng.randrange(0, x1 - x0 - 10), y1 - 4 - (rng.random() < 0.3)
        c.px[x, y] = white
        c.px[x + 1, y] = shade(white, 0.8)
        if rng.random() < 0.6:
            c.px[x, y - 1] = shade(white, 0.92)
    for y in range(y0 + 4, y1 - 3):                                        # the glass: the hall in it, slanting
        for x in range(x0 + 4, x1 - 3):
            u = (x - x0) + (y - y0) * 0.55
            if 22 <= u < 31 or 34 <= u < 36:
                c.px[x, y] = mix(c.px[x, y], hexc('c8d4d8'), 0.13)
    if run >= 3:                                                           # and somebody's elbow through it
        cx, cy = x0 + 47, y0 + 24
        for a in (0.2, 1.0, 1.9, 2.7, 3.6, 4.5, 5.4):
            r, x, y = 0.0, float(cx), float(cy)
            for _ in range(rng.randrange(9, 22)):
                x += math.cos(a)
                y += math.sin(a)
                a += rng.uniform(-0.12, 0.12)
                if x0 + 3 < x < x1 - 3 and y0 + 3 < y < y1 - 3:
                    c.px[int(x), int(y)] = mix(c.px[int(x), int(y)], hexc('e8f0f2'), 0.55)
        for yy in range(-2, 3):
            for xx in range(-3, 4):
                if abs(xx) + abs(yy) < 4:
                    c.px[cx + xx, cy + yy] = shade(felt, 0.5)


# --- the whole ----------------------------------------------------------------------------------------------------------------------------
FORCED = {1: {5: 2, 13: 1, 22: 3},                                          # which letterboxes stand open, and how much was left in each
          2: {5: 1, 13: 0, 22: 2, 8: 1, 27: 0},
          3: {5: 0, 13: 0, 22: 1, 8: 0, 27: 0, 2: 2, 16: 0, 30: 1, 25: 0}}
POST = {1: ((178, 164), (199, 168), (231, 163), (262, 170)), 2: ((214, 171), (188, 163), (281, 164)), 3: ((300, 169), (168, 170), (246, 165), (222, 176), (324, 164))}
BROKEN = {1: (), 2: ((336, 'crack'), (672, 'crack'), (912, 'crack')), 3: ((336, 'crack'), (672, 'off'), (912, 'crack'), (96, 'crack'), (240, 'crack'), (768, 'crack'))}
# the hall's own wear, then what each later run adds (the corridors' own hands: corridor.py wear_*)
WEAR = {1: dict(scuffs=16, worn=0.25, stains=4, tide=1, cracks=1, ceil_stain=1, dim=1.0, yellow=0.0),
        2: dict(scuffs=20, worn=0.25, stains=7, tide=2, cracks=4, peel=2, streaks=2, ceil_stain=2, debris=12, dim=0.95, yellow=0.02),
        3: dict(scuffs=26, worn=0.30, stains=12, tide=3, cracks=7, peel=5, holes=2, streaks=4, mould=0.2, ceil_stain=2, debris=30, dim=0.88, yellow=0.03)}


def taken():
    """Local rects where no damage lands: what hangs on the wall, the lamps, the way out, the lift and the signs."""
    keep = [BANK, BOARD, DIRECTORY, (EXIT[0] - 4, 26, EXIT[1] + 4, 191), (856, 36, 876, 54), (876, 44, 954, 160)]
    keep += [(x - 9, 42, x + 9, 72) for x in LAMPS]
    return [(a - 3, b - 6, c_ + 6, d + 6) for (a, b, c_, d) in keep]


# What the residents leave down here, stood along the foot of the wall behind the lane: the corridors' own props (assets/corridor/decals, tools/art/corridor_decals.py: build those first), so an umbrella
# stand is the same umbrella stand wherever it is. (name, x of its left edge, floor row of its feet, facing left). A pair of palms by the way out, two chairs to wait on, somebody's bicycle, a delivery
# nobody has carried up, the pram that is not worth taking up the stairs. By the evening one palm is over, a chair is down and the bicycle has gone.
# Keep clear of the way out (x 475-602) and the lift (x 893-1003, scripts/lobby.gd): `stand` refuses a thing that would be behind either.
STOOD = {
    1: (('bicycle__2', 38, 165, False), ('parcels', 262, 164, False), ('plant_tall__3', 443, 164, False), ('plant_tall__3', 604, 164, True), ('chair', 652, 164, False), ('chair', 676, 164, False),
        ('umbrella_stand__2', 706, 164, False), ('pram', 806, 165, False), ('newspapers', 142, 164, False)),
    2: (('bicycle__2', 38, 165, False), ('parcels', 262, 164, False), ('plant_tall__3', 443, 164, False), ('plant_fallen', 606, 166, False), ('chair', 652, 164, False), ('chair', 676, 164, False),
        ('umbrella_stand__2', 706, 164, False), ('pram', 806, 165, False), ('newspapers', 142, 164, False)),
    3: (('parcels', 262, 164, False), ('plant_tall__3', 443, 164, False), ('plant_fallen', 606, 166, False), ('chair', 652, 164, False), ('chair, over', 678, 166, False), ('pram', 806, 165, False),
        ('newspapers', 142, 164, False)),
}


def stand(c, name, x0, feet, flip=False):
    """One of the corridors' props, stood against this wall: its shadow on the marble first (away from the nearest lamp, longer and fainter at its edge), then the thing itself with its own contact shadow."""
    if name == 'chair, over':                                              # one of THESE two, knocked down (the corridors' fallen chair is a green one)
        import corridor_props3d as V
        got = {}
        V.hall_chair(lambda n, cv: got.setdefault('im', cv.img), 'chair', 59, down=True)
        im = got['im'].convert('RGBA')
    else:
        im = Image.open(os.path.join(DECALS, name + '.png')).convert('RGBA')
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    a = im.load()
    solid = [(x, y) for y in range(im.height) for x in range(im.width) if a[x, y][3] > 200]
    y0 = feet - max(y for _, y in solid)
    x1 = x0 + max(x for x, _ in solid)
    for (a, b) in (EXIT, LIFT):
        assert x1 < a or x0 > b, '%s at %d-%d stands behind something (%d-%d)' % (name, x0, x1, a, b)
    mid = x0 + im.width / 2.0
    side = 1 if mid >= min(LAMPS, key=lambda l: abs(l - mid)) else -1
    core = {(x0 + x + side * d, y0 + y + 1) for (x, y) in solid for d in (1, 2)}
    edge = {(x0 + x + side * d, y0 + y + 2) for (x, y) in solid for d in (3, 4)} - core
    for pts, k in ((core, 0.66), (edge, 0.82)):
        for (x, y) in pts:
            if y < FLOOR_Y:
                dim(c, x, y, k)
    c.img.alpha_composite(im, (x0, y0))
    c.px = c.img.load()


def build(run):
    import corridor as cor
    cor.LAYOUT.clear()
    cor.LAYOUT.update({'recess': (1,), 'spots': []})
    c = Canvas(w=CW, h=CH, seed=75)
    cor.ceiling(c, hexc('d6cbb0'), hexc('e2d8be'), hexc('f0e8d0'))
    plaster(c)
    dentils(c)
    for (a, b) in PANELS:
        moulding(c, a, 23, b, 88)
    rail(c)
    wainscot(c, BROKEN[run])
    floor(c)
    cor.recesses(c, WALL)
    for (a, b) in (cor.PILASTER[0], cor.PILASTER[2], cor.PILASTER[3]):
        pilaster(c, a, b)
    ra, rb = cor.RECESS[1]
    for y, k in ((14, 1.10), (15, 1.0), (16, 0.92), (17, 0.80), (18, 0.44)):
        c.hline(ra, rb, y, shade(STONE, k))
    letterboxes(c, FORCED[run])
    board(c, run)
    directory(c, run)
    cor.exit_sign(c)
    # wear, on everything but what hangs there
    doors, cor.DOORS[:] = list(cor.DOORS), []                              # (nobody lives on this floor: no door keeps its patch of wall clean)
    try:
        cor.set_geom('lobby')
        sp = cor.Spots(taken())
        for r in range(1, run + 1):
            w = dict(cor._NONE, dim=1.0, yellow=0.0)
            w.update(WEAR[r])
            rng = random.Random(7500 + r)
            cor.age_paint(c, w)
            cor.wear_ceiling(c, w, rng)
            cor.wear_walls(c, w, sp, rng, None)
            cor.wear_floor(c, w, sp, rng)
            crumbs(c, w.get('debris', 0), rng)
        for q in sorted(STOOD[run], key=lambda q: q[2]):
            stand(c, *q)
        for r in range(1, run + 1):                                        # (the post last: some of it lies in front of what stands there)
            for i, (x, y) in enumerate(POST[r]):
                envelope(c, x, y, i + r)
    finally:
        cor.DOORS[:] = doors
    return c.img


def crumbs(c, n, rng):
    """Plaster and grit along the foot of the wall."""
    for _ in range(n):
        x, y = rng.randrange(20, 1000), FLOOR_Y + 1 + int(abs(rng.gauss(0, 7)))
        if EXIT[0] - 4 <= x <= EXIT[1] + 4 or y > 188:
            continue
        col = rng.choice((hexc('cbb89c'), hexc('b8b0a0'), hexc('8e8676')))
        w = rng.randrange(1, 4)
        c.hline(x, x + w, y, col)
        c.px[x, y - 1] = shade(col, 1.12)
        for i in range(w + 1):
            dim(c, x + i + 1, y + 1, 0.66)

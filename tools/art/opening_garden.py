#!/usr/bin/env python3
"""THE GROUND OF THE OPENING: the garden the tower stands in - lawn, path, walls, hedge, trees, what people left behind.

Round 59 (owner 2026-12-23: "another art pass through in the opening outside the building. I feel like the ground (trees, the running man,
the path, etc) a lot of that could still be improved"). What was there before and why it read as cheap, so nobody goes back to it:

  * every surface was one colour with a random other colour on each pixel (grass, hedge, soil, paving): television snow. Now a surface is made
    of SHAPES the size of the thing it is made of - a tuft, a leaf, a slab, a brick - each one tone, and noise is never per pixel;
  * the trees were three ellipses on a stick, cut by a straight seam. Now a crown is a heap of leafy masses, each lit from the upper left and
    dark underneath, on a trunk that flares into roots and forks into limbs you can see from below;
  * the path's walls were a stack of one-pixel steps. Now they are worked out backwards (which point of the wall is this pixel?), so the
    coping is a straight edge, and the bricks' courses and joints run to the same vanishing point as the path;
  * shadows were part of each object, so a near bush's shadow lay over the tree behind it. Now every shadow goes on the ground first.

ONE VIEW. The ground is a plane: row 0 is the building's foot, row 43 the front of the picture. The path's edges meet `HORIZON` rows above
row 0, and everything that recedes (mowing stripes, slab joints, wall courses) recedes to that point.

DEPTH ORDER. Everything that stands on the ground is painted far to near by its base row, through `Garden.later`. `opening.py` measures the
result (`garden_depth_violations`) and the gate fails on any far thing painted over a near one.

`opening.py` hands over its geometry with `bind(globals())`, draws the ground with `ground()` and everything on it with `objects()`.
"""
import math
import random

import opening_figures
from pixlib import Canvas, hexc, mix, shade

W = 288
SCENE_H = 526
GROUND_Y = 482
CX = 143
PATH_A = 16.0
PATH_B = 0.82
ROWS = 44
HORIZON = PATH_A / PATH_B           # rows above the building's foot where the path's edges would meet


def bind(g):
    global W, SCENE_H, GROUND_Y, CX, ROWS, HORIZON
    W, SCENE_H, GROUND_Y, CX = g['W'], g['SCENE_H'], g['GROUND_Y'], g['CX']
    ROWS = SCENE_H - GROUND_Y
    HORIZON = PATH_A / PATH_B


# ================================================================================================================ the plane
WALL_FROM, WALL_TO = 17, 34         # the walls run from the front of the planting bed to the gate piers (ground rows)
WALL_T = 4                          # how much lawn a wall's coping takes (px at the near end)


def path_half(yy):
    """Half-width of the paved path at ground row yy (0 at the steps): it opens out toward the viewer."""
    return int(PATH_A + yy * PATH_B)


def side_of(x, yy):
    """Where column x is across the ground plane at row yy: constant along any line that runs to the vanishing point. The path is
    -0.82 .. 0.82 at every row."""
    return (x - CX) / float(yy + HORIZON)


def near(yy):
    """How near a thing on row yy is: 0 at the building, 1 at the front of the picture. Kept mild on purpose (docs/OPENING.md): things
    grow by about half over the whole garden, not three times as true perspective would have it."""
    return max(0.0, min(1.0, yy / 43.0))


def path_zone(x0, x1, yy):
    """Where an object spanning x0..x1 at ground row yy stands: 'path' (wholly on the paving), 'lawn' (wholly clear of the path AND the
    walls that edge it) or None (it would overlap the path's edge or a wall)."""
    hw = path_half(yy)
    lo, hi = x0 - CX, x1 - CX
    if lo >= -(hw - 1) and hi <= hw - 1:
        return 'path'
    clear = hw + 2 + (WALL_T + 3 if WALL_FROM - 1 <= yy <= WALL_TO + 2 else 0)
    if hi <= -clear or lo >= clear:
        return 'lawn'
    return None


# ================================================================================================================ palettes
# dark -> light, each one hue shifting from blue-green in the shade to yellow-green in the sun
GRASS = [hexc(h) for h in ('28512c', '34692f', '437e37', '539243', '69a84c', '8dc25c', 'b4d874')]
STRAW = [hexc(h) for h in ('6d6a34', '8a8442', 'a69c54', 'c2b76c')]
OAK = [hexc(h) for h in ('1b3a2a', '26502f', '336936', '46843c', '629f44', '87bb54', 'b3d56e')]
BIRCH = [hexc(h) for h in ('35592f', '4a7436', '65913f', '86ab49', 'a9c55a', 'cbdc7c')]
CHERRY = [hexc(h) for h in ('7c3757', 'a34f74', 'c9708f', 'e595ae', 'f5bccd', 'fde0e8')]
YEW = [hexc(h) for h in ('132b22', '1a382a', '234732', '2d583a', '3b6b43', '4f8450')]
SHRUB = [hexc(h) for h in ('173530', '21493c', '2f6249', '447d58', '67a069', '98c584')]          # bluer than the lawn, so it stands off it
BOX = [hexc(h) for h in ('1b3b27', '26502c', '346834', '46803b', '5f9a45', '84b957')]
CHAR = [hexc(h) for h in ('0d0b0c', '171314', '231c1b', '332825', '4a3a34')]
SOIL = [hexc(h) for h in ('33231b', '422e22', '543b2a', '684a34')]
BARK = [hexc(h) for h in ('33251f', '4a362a', '654b38', '83654b', 'a48463')]
BIRCH_BARK = [hexc(h) for h in ('57534f', '8d8a84', 'bcb9b1', 'dcdad2', 'f1f0ea')]
CHERRY_BARK = [hexc(h) for h in ('2c1d22', '432b2f', '5e3e3e', '7d5650')]
FLAG = [hexc(h) for h in ('b3a88f', 'bfb49a', 'c9bfa6', 'aaa494', 'b9b3a3', 'd1c7ae')]          # York stone: buff, and a grey one here and there
JOINT = hexc('7d7462')
JOINT_D = hexc('635b4d')
MOSS = [hexc('4d7236'), hexc('6b9444'), hexc('8fb657')]
BRICK = [hexc(h) for h in ('5a2f29', '733d32', '8d4e3d', 'a4604a', 'b87559')]
MORTAR = hexc('8d7f70')
COPE = [hexc(h) for h in ('7f786a', 'a29a89', 'c2b9a6', 'dad2bf', 'efe8d7')]
IRON = [hexc(h) for h in ('14171c', '232830', '363d48', '56606e', '8792a0')]
BLOOD = [hexc(h) for h in ('32090d', '4b0f13', '6a181b', '8c2a28')]


# ================================================================================================================ small tools
def jig(a, b, seed):
    """A tiny integer hash in [0, 1), the same on every machine."""
    h = (int(a) * 374761393 + int(b) * 668265263 + int(seed) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFFFF) / 4294967296.0


def swell(x, y, seed):
    """Smooth ground, 0..1: broad soft patches (value noise, one octave, cosine blended)."""
    x0, y0 = math.floor(x), math.floor(y)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = jig(x0, y0, seed) * (1 - fx) + jig(x0 + 1, y0, seed) * fx
    b = jig(x0, y0 + 1, seed) * (1 - fx) + jig(x0 + 1, y0 + 1, seed) * fx
    return a * (1 - fy) + b * fy


# a LEAF is two or three pixels, never one: the shapes a brush would leave
LEAVES = [
    ((0, 0), (1, 0), (1, 1)),
    ((0, 0), (0, 1), (1, 1)),
    ((0, 0), (1, 0), (0, 1)),
    ((1, 0), (0, 1), (1, 1)),
    ((0, 0), (1, 0), (2, 0), (1, 1)),
    ((0, 1), (1, 0), (1, 1), (2, 0)),
    ((0, 0), (1, 1), (0, 1), (2, 1)),
]
SMALL_LEAVES = [((0, 0), (1, 0)), ((0, 0), (0, 1)), ((0, 0), (1, 1)), ((0, 1), (1, 0)), ((0, 0),)]


class Mass:
    """One leafy mass of a crown: an ellipse with a wandering edge."""

    def __init__(self, x, y, rx, ry, seed):
        self.x, self.y, self.rx, self.ry, self.seed = x, y, rx, ry, seed

    def inside(self, px, py):
        """How deep (px, py) is in it: 1 at the middle, 0 at the edge, below 0 outside."""
        dx, dy = (px - self.x) / self.rx, (py - self.y) / self.ry
        a = math.atan2(dy, dx)
        r = 1.0 + 0.09 * math.sin(3 * a + self.seed) + 0.07 * math.sin(5 * a + 2.1 * self.seed)
        return 1.0 - math.hypot(dx, dy) / r

    def light(self, px, py):
        """How much of the upper-left light falls here, 0..1 (a dome seen from the front)."""
        dx, dy = (px - self.x) / self.rx, (py - self.y) / self.ry
        return max(0.0, min(1.0, 0.52 - 0.26 * dx - 0.60 * dy))


def foliage(c, masses, tones, rng, whole, leaves=LEAVES, crisp=0.10, dense=0.42, under=0.0, local=0.66, ragged=1.0):
    """A crown out of `masses`, painted in the order given (behind first). Each mass is filled in bands of light, then its edge and the seams
    between its bands are broken up with whole LEAVES, so nothing in it is smaller than a leaf and no edge is a ruled curve.
    whole = (x, y, rx, ry): the crown as one dome, whose light is mixed into each mass's own (the far lower right of a tree is in its own shade).
    under: how much darker the bottom of the whole crown is. local: how much of the light is each mass's own. ragged: how far leaves stand out
    of its edge (a clipped bush: hardly)."""
    wx, wy, wrx, wry = whole
    n = len(tones)

    def tone(m, px, py, off=0.0):
        gx, gy = (px - wx) / wrx, (py - wy) / wry
        g = 0.52 - 0.30 * gx - 0.36 * gy
        v = local * m.light(px, py) + (1.0 - local) * g + off - under * max(0.0, gy)
        return tones[max(0, min(n - 1, int(v * n)))]

    for m in masses:
        x0, x1 = int(m.x - m.rx * 1.2) - 1, int(m.x + m.rx * 1.2) + 2
        y0, y1 = int(m.y - m.ry * 1.2) - 1, int(m.y + m.ry * 1.2) + 2
        for y in range(y0, y1):
            for x in range(x0, x1):
                if m.inside(x, y) > 0.02:
                    c.put(x, y, tone(m, x, y))
        area = m.rx * m.ry * 3.14
        for _ in range(int(area * dense * 0.5)):                       # leaves across the bands
            px = rng.uniform(m.x - m.rx, m.x + m.rx)
            py = rng.uniform(m.y - m.ry, m.y + m.ry)
            if m.inside(px, py) < 0.06:
                continue
            col = tone(m, px, py, rng.uniform(-crisp, crisp))
            for (lx, ly) in rng.choice(leaves):
                c.put(int(px) + lx, int(py) + ly, col)
        girth = 2 * math.pi * math.sqrt((m.rx ** 2 + m.ry ** 2) / 2.0)
        for k in range(int(girth / 2.6)):                              # leaves standing out of the edge
            a = 2 * math.pi * (k + rng.random() * 0.8) / max(1, int(girth / 2.6))
            r = 1.0 + 0.09 * math.sin(3 * a + m.seed) + 0.07 * math.sin(5 * a + 2.1 * m.seed)
            r *= 1.0 + ragged * rng.uniform(-0.08, 0.06)
            px, py = m.x + math.cos(a) * m.rx * r, m.y + math.sin(a) * m.ry * r
            col = tone(m, m.x + math.cos(a) * m.rx * 0.9, m.y + math.sin(a) * m.ry * 0.9, rng.uniform(-0.05, 0.05))
            for (lx, ly) in rng.choice(leaves):
                c.put(int(round(px)) + lx - 1, int(round(py)) + ly - 1, col)


# ================================================================================================================ the lawn
def lawn(c, run, rng, y_from=0):
    """Mown in stripes that run to the vanishing point, tufts over them in clusters. Trampled and strawy where people ran (runs 2 and 3)."""
    g0 = GROUND_Y
    for yy in range(y_from, ROWS):
        for x in range(W):
            u = side_of(x + 0.5, yy + 0.5)
            wob = (jig((x // 2), yy // 2, 5) - 0.5) * 1.6 / (yy + HORIZON)              # the stripe's edge is grass, not a ruled line
            k = int(math.floor((abs(u) - 0.82 + wob) / 0.58))
            v = 3.35 if k % 2 == 0 else 2.65
            v += 0.9 * (swell(x * 0.045 + 9, yy * 0.11, 11) - 0.5)                        # broad soft patches
            v += 0.35 * (near(yy) - 0.5)
            c.put(x, g0 + yy, GRASS[max(1, min(5, int(v)))])
    trod = (0.0, 0.5, 0.8)[run - 1]
    # tufts: far ones a dash, near ones a little fan of blades with a dark foot
    yy = float(y_from) + 1.0
    while yy < ROWS + 2:
        n = near(yy)
        step = 4.4 + 3.4 * n
        x = -rng.random() * step
        while x < W + 3:
            px, py = int(x + rng.uniform(-1.2, 1.2)), int(yy + rng.uniform(-0.6, 0.6))
            patch = swell(px * 0.05 + 40, py * 0.12, 23)
            if rng.random() < 0.20 + 0.75 * patch:
                tuft(c, px, g0 + py, n, rng, trod * max(0.0, swell(px * 0.06, py * 0.16 + 7, 31) * 1.9 - 0.75))
            x += step * rng.uniform(0.7, 1.3)
        yy += 1.7 + 1.7 * n


def tuft(c, x, y, n, rng, dry=0.0):
    ramp = GRASS
    if rng.random() < dry:                                              # trodden and dry: the same tuft, straw at its tips
        ramp = [GRASS[0], GRASS[1], GRASS[2], mix(GRASS[3], STRAW[1], 0.45), mix(GRASS[4], STRAW[2], 0.6), STRAW[3], STRAW[3]]
    if y < GROUND_Y:
        return
    lit = rng.random() < 0.45
    if n < 0.35:                                                        # far off: a short dash of shade, sometimes with a bright tip
        c.put(x, y, ramp[2 if not lit else 4])
        c.put(x + 1, y, ramp[2 if not lit else 4])
        if lit:
            c.put(x, y - 1, ramp[5])
    elif n < 0.68:
        c.put(x, y, ramp[1])
        c.put(x + 1, y, ramp[2])
        c.put(x + 2, y, ramp[1])
        c.put(x, y - 1, ramp[4])
        c.put(x + 2, y - 1, ramp[5 if lit else 4])
    else:
        c.hline(x, x + 3, y, ramp[1])
        c.put(x, y - 1, ramp[3])
        c.put(x + 1, y - 1, ramp[2])
        c.put(x + 2, y - 1, ramp[4])
        c.put(x + 3, y - 1, ramp[3])
        c.put(x - 1, y - 2, ramp[4])
        c.put(x + 1, y - 2, ramp[5])
        c.put(x + 3, y - 2, ramp[5 if lit else 4])
        if lit:
            c.put(x + 1, y - 3, ramp[6])


def daisies(c, run, rng):
    """Daisies and a few dandelions in drifts (it is spring: the cherries are out)."""
    g0 = GROUND_Y
    for (cx, cyy, rx, ry, n) in ((38, 34, 22, 6, 17), (232, 33, 20, 6, 14), (268, 38, 16, 4, 9), (84, 41, 14, 2.5, 6), (206, 40, 12, 3, 6)):
        for k in range(max(2, int(n * (1.0, 0.7, 0.45)[run - 1]))):
            a, r = rng.uniform(0, 6.283), math.sqrt(rng.random())
            x, yy = int(cx + math.cos(a) * r * rx), int(cyy + math.sin(a) * r * ry)
            if not (14 <= yy < ROWS - 1) or path_zone(x - 1, x + 2, yy) != 'lawn':
                continue
            y = g0 + yy
            if k % 5 == 4:                                              # a dandelion
                c.put(x, y, hexc('f3cf45'))
                c.put(x + 1, y, hexc('d9a72c'))
                c.put(x, y + 1, GRASS[1])
            else:
                c.put(x, y, hexc('f6f4e6'))
                if k % 3 == 0 and near(yy) > 0.75:
                    c.put(x + 1, y, hexc('f3dc7a'))
                c.put(x, y + 1, GRASS[1])


# ================================================================================================================ the path
def _courses():
    """The rows where a course of flags begins: shallow at the steps, deep at the front."""
    out, d = [0], 2.0
    while out[-1] < ROWS + 2:
        out.append(int(round(out[-1] + d)))
        d *= 1.21
    return out


COURSES = _courses()


def _flags(k, seed):
    """The joints across course k, in ground-plane units: three or four flags of different widths, never lined up with the last course."""
    r = random.Random(seed * 131 + k * 977)
    edge = 0.72
    cuts = [-edge]
    w = r.uniform(0.18, 0.5)
    while cuts[-1] + w < edge - 0.16:
        cuts.append(cuts[-1] + w)
        w = r.uniform(0.34, 0.60)
    cuts.append(edge)
    return cuts


def path(c, rng, run):
    """York-stone flags between two rows of setts. Every joint runs to the vanishing point; a flag has a lit lip at the top and the left, a
    worn lower edge, and its own stone; moss and petals lie in the joints; two flags have cracked and one has sunk."""
    g0 = GROUND_Y
    wear = (0, 1, 2)[run - 1]
    joints = {k: _flags(k, 3) for k in range(len(COURSES))}
    for yy in range(0, ROWS):
        hw = path_half(yy)
        k = 0
        while COURSES[k + 1] <= yy:
            k += 1
        top, bot = COURSES[k], COURSES[k + 1] - 1
        deep = bot - top + 1
        cuts = joints[k]
        for x in range(CX - hw, CX + hw + 1):
            y = g0 + yy
            dx = x - CX
            u = side_of(x + 0.5, yy + 0.5)
            kerb = 3 if yy < 20 else 4
            if abs(dx) > hw - kerb:                                     # the setts: little granite blocks, end to end
                b = int((yy + (0 if dx < 0 else 1)) / (2.0 + 1.6 * near(yy)))
                first = int((yy - 1 + (0 if dx < 0 else 1)) / (2.0 + 1.6 * near(yy - 1))) != b
                t = COPE[2] if jig(b, 1 if dx < 0 else 2, 77) < 0.5 else COPE[1]
                if first:
                    t = JOINT_D
                elif abs(dx) == hw:
                    t = shade(t, 0.72)
                elif abs(dx) == hw - kerb + 1:
                    t = JOINT
                c.put(x, y, t)
                continue
            j = 0
            while j + 1 < len(cuts) - 1 and u >= cuts[j + 1]:
                j += 1
            wpx = (yy + HORIZON)
            left = (u - cuts[j]) * wpx                                  # px in from the flag's left joint
            right = (cuts[j + 1] - u) * wpx
            stone = FLAG[int(jig(k, j, 19) * len(FLAG)) % len(FLAG)]
            stone = shade(stone, 0.95 + 0.09 * jig(k, j, 23))
            col = stone
            if yy == top or left < 1.0:
                col = JOINT if deep > 2 else shade(stone, 0.80)
            elif deep > 2 and yy == top + 1:
                col = shade(stone, 1.16)
            elif deep > 3 and left < 2.0:
                col = shade(stone, 1.09)
            elif deep > 3 and yy == bot:
                col = shade(stone, 0.88)
            elif deep > 4 and right < 1.4:
                col = shade(stone, 0.91)
            c.put(x, y, col)
    # corners knocked off, pits, a crack: whole marks on particular flags
    for k in range(3, len(COURSES) - 1):
        top, bot = COURSES[k], COURSES[k + 1] - 1
        cuts = joints[k]
        for j in range(len(cuts) - 1):
            q = jig(k, j, 41)
            x0 = CX + cuts[j] * (top + 2 + HORIZON) + 2
            x1 = CX + cuts[j + 1] * (top + 2 + HORIZON) - 2
            if x1 - x0 < 6 or bot - top < 3 or top + 1 >= ROWS:
                continue
            if q < 0.45:                                               # a corner gone
                cxn = int(x0) - 1 if q < 0.22 else int(x1)
                c.put(cxn, g0 + top + 1, JOINT)
                c.put(cxn + (1 if q < 0.22 else -1), g0 + top + 1, shade(FLAG[0], 0.9))
            mid = g0 + (top + bot) // 2 + 1
            if q > 0.35:                                               # tooling marks and pits
                for m in range(1 + int(q * 3)):
                    mx = int(x0 + 2 + (x1 - x0 - 5) * jig(k * 7 + m, j, 43))
                    my = mid + int(3 * jig(k * 5 + m, j, 47)) - 1
                    if my < g0 + min(bot, ROWS):
                        c.put(mx, my, (96, 86, 68, 70))
                        c.put(mx + 1, my, (96, 86, 68, 70))
                        c.put(mx, my - 1, (255, 248, 226, 60))
            if (k, j) in (((6, 1), (8, 2)) + (((5, 0), (7, 2)) if wear else ()) + (((8, 0), (4, 1)) if wear > 1 else ())):
                x, y = int((x0 + x1) / 2 + (x1 - x0) * 0.2), g0 + top + 1
                dirn = -1 if (k + j) % 2 else 1
                while y <= g0 + bot and y < SCENE_H:
                    c.put(x, y, JOINT_D)
                    c.put(x + 1, y, (255, 250, 232, 90))
                    x += dirn * (1 + (jig(x, y, 3) < 0.4))
                    y += 1
    # moss along some of the joints: runs of it, not dots
    for i in range((9, 14, 18)[run - 1]):
        k = 2 + int(jig(i, 2, 53) * (len(COURSES) - 4))
        yy = COURSES[k]
        if yy >= ROWS:
            continue
        u = -0.68 + 1.36 * jig(i, 5, 59)
        x = CX + int(u * (yy + HORIZON))
        for m in range(3 + int(5 * jig(i, 7, 61))):
            c.put(x + m, g0 + yy, MOSS[1 if m % 3 else 0])
            if jig(i, m, 67) < 0.35:
                c.put(x + m, g0 + yy - 1, MOSS[2])
    # the drain by the right-hand kerb: an iron grating in its frame
    dyy = 24
    gx = CX + 21
    c.rect(gx - 1, g0 + dyy - 1, gx + 9, g0 + dyy + 3, JOINT_D)
    c.rect(gx, g0 + dyy, gx + 8, g0 + dyy + 2, IRON[0])
    c.hline(gx - 1, gx + 9, g0 + dyy - 1, shade(FLAG[1], 1.08))
    for m in range(0, 9, 2):
        c.vline(gx + m, g0 + dyy, g0 + dyy + 2, IRON[3])
        c.put(gx + m, g0 + dyy, IRON[4])
    # the gate's threshold between the piers: a course of worn setts
    for yy in range(WALL_TO + 1, WALL_TO + 4):
        hw = path_half(yy) - 4
        for x in range(CX - hw, CX + hw + 1):
            row = yy - (WALL_TO + 1)
            b = (x - CX + 200) // 5
            t = (COPE[1], hexc('8f897e'), hexc('9b958a'), hexc('aca69b'))[int(jig(b, 9, 71) * 4)]
            if (x - CX + 200) % 5 == 0:
                t = JOINT
            elif row == 0:
                t = shade(t, 1.16)
            elif row == 2:
                t = shade(t, 0.80)
            c.put(x, g0 + yy, t)


def petals(c, run, rng, trees):
    """Blossom blown over the ground: thick under each cherry, thinning out, and drifted along the joints and against the walls."""
    g0 = GROUND_Y
    for t in trees:
        if t['kind'] != 'cherry':
            continue
        for _ in range(int(46 + 26 * (run > 1))):
            a, r = rng.uniform(0, 6.283), rng.random() ** 0.7
            x = int(t['x'] + math.cos(a) * r * t['r'] * 2.1 + 3)
            yy = int(t['y'] - g0 + math.sin(a) * r * 5.0 + 1)
            if 13 <= yy < ROWS:
                c.put(x, g0 + yy, CHERRY[4 if rng.random() < 0.6 else 5])
                if rng.random() < 0.4:
                    c.put(x + 1, g0 + yy, CHERRY[3])
    for i in range((22, 40, 26)[run - 1]):
        k = 1 + int(jig(i, 1, 83) * (len(COURSES) - 2))
        yy = COURSES[k] + (1 if jig(i, 2, 89) < 0.4 else 0)
        if yy >= ROWS:
            continue
        hw = path_half(yy) - 5
        s = -1 if jig(i, 3, 97) < 0.66 else 1                           # the wind is from the left: they lie against the left-hand wall and in its lee
        x = CX + s * int(hw * (1.0 - 0.75 * jig(i, 4, 101) ** 1.6))
        c.put(x, g0 + yy, CHERRY[4])
        if jig(i, 5, 103) < 0.55:
            c.put(x + 1, g0 + yy, CHERRY[5 if yy > 22 else 3])


# ================================================================================================================ the walls
def wall_h(yy):
    """A path wall's height at ground row yy (px): about knee high, a little taller toward the viewer."""
    return 5.0 + 0.135 * yy


def _wall_row(x, side):
    """The ground row the wall's path-side face stands on at column x (the face is the line just outside the paving)."""
    return (side * (x - CX) + 0.1 - PATH_A) / PATH_B


def walls(c, rng, run):
    """A low brick wall down each side of the path, stone-coped, from the planting bed to the gate piers (owner round 36j: "build a small wall
    alongside both sides of the path and keep plants and trees to the correct sides"). It runs toward the viewer, so what shows is its
    path-side face and the top of its coping. Every pixel is worked back to the point of the wall it shows."""
    g0 = GROUND_Y
    y_lo, y_hi = WALL_FROM, WALL_TO
    lost = {-1: (25.0, 28.4), 1: (22.0, 25.2)}
    for side in (-1, 1):
        face = (0.80 if side < 0 else 1.10)                             # the sun is on the left: the left wall's face is in shade, the right one's lit
        xs = sorted((CX + side * int(PATH_A + 1 + y_lo * PATH_B), CX + side * int(math.ceil(PATH_A + 1 + y_hi * PATH_B))))
        for x in range(xs[0], xs[1] + 1):
            r = _wall_row(x, side)
            if not (y_lo - 0.6 <= r <= y_hi + 0.6):
                continue
            r = max(y_lo, min(y_hi, r))
            h = wall_h(r)
            foot = g0 + r
            z = 1000.0 / (r + HORIZON)                                  # distance along the wall: joints get closer together as it recedes
            for y in range(int(math.floor(foot - h)), int(round(foot)) + 1):
                f = (foot - y) / h                                      # 0 at the ground, 1 under the coping
                if f > 1.0:
                    continue
                course = int(f * 2.999)
                frac = f * 3.0 - course
                bond = z / 3.4 + (0.5 if course % 2 else 0.0)
                b = int(math.floor(bond))
                t = mix(BRICK[2], BRICK[3], 0.2 + 0.6 * jig(b, course, 107 + side))
                if frac * h / 3.0 < 0.8 and course > 0:
                    t = BRICK[1]
                elif (bond - b) * 3.4 * (r + HORIZON) ** 2 / 1000.0 * PATH_B < 0.75:
                    t = mix(BRICK[1], BRICK[2], 0.4)
                col = shade(t, face)
                if f > 0.80:
                    col = shade(col, 0.72)                              # the coping's shadow under its lip
                if y >= int(round(foot)):
                    col = shade(SOIL[1], 0.9)
                c.put(x, y, col)
        # the coping: flat stones seen from a little above, running away
        for y in range(int(g0 + y_lo - wall_h(y_lo)) - 1, int(g0 + y_hi - wall_h(y_hi)) + 2):
            r = (y - g0 + 5.0) / (1.0 - 0.135)                           # the row whose top edge this is
            if not (y_lo - 0.5 <= r <= y_hi + 0.5):
                continue
            x_in = CX + side * (PATH_A + 1 + r * PATH_B)
            t_px = 2.6 + 1.9 * near(r)
            z = 1000.0 / (r + HORIZON)
            joint = (z / 7.5) % 1.0 < 0.14
            lo, hi = sorted((int(round(x_in - side)), int(round(x_in + side * t_px))))
            for x in range(lo, hi + 1):
                d = abs(x - (x_in - side)) / (t_px + 1.0)
                t = COPE[3]
                if d < 0.30:
                    t = COPE[4] if side > 0 else COPE[2]                 # its path-side lip
                elif d > 0.82:
                    t = COPE[2] if side < 0 else COPE[1]
                if joint:
                    t = COPE[1]
                if run >= 2 and lost[side][0] <= r <= lost[side][1]:         # this stone is gone: the bricks it lay on
                    t = BRICK[1] if (x + y) % 3 else MORTAR
                c.put(x, y, t)
            # the lip's drop: one row under the coping's edge
            c.put(int(round(x_in - side)), y + 1, COPE[1] if side < 0 else COPE[2])
    for i in range((9, 11, 13)[run - 1]):                               # moss on the shaded wall: specks in the joints near its foot
        r = y_lo + 2 + (y_hi - y_lo - 4) * jig(i, 3, 113)
        x = CX - int(PATH_A + 1 + r * PATH_B)
        c.put(x, int(g0 + r - 1 - jig(i, 5, 127) * 1.6), mix(MOSS[0], BRICK[1], 0.35 if i % 2 else 0.6))
    if run >= 2:                                                        # ...and where it landed, broken in two on the path
        for (side, r) in ((-1, 29), (1, 20)):
            bx = int(CX + side * (path_half(r) - 4.5))
            shade_ground(c, bx + 1, g0 + r + 1, 6, 1.4, 90)
            for (x0, x1, up) in ((bx - 4, bx, 0), (bx + 2, bx + 5, 1)):
                c.rect(x0, g0 + r - 1 + up, x1, g0 + r + up, COPE[2])
                c.hline(x0, x1, g0 + r - 2 + up, COPE[4])
                c.vline(x1, g0 + r - 1 + up, g0 + r + up, COPE[0])
                c.hline(x0, x1, g0 + r + up, COPE[1])
            c.put(bx + 1, g0 + r, COPE[1])
    if run == 3:                                                        # a hand dragged along the lit wall
        for (r, up) in ((22, 3), (23, 4), (24, 4), (25, 3), (26, 3), (27, 2)):
            x = CX + int(PATH_A + 1 + r * PATH_B)
            c.put(x, g0 + r - up, BLOOD[2])
            c.put(x, g0 + r - up + 1, BLOOD[1])


def pier(c, side, yy, h, half, ball):
    """A brick gate pier, front on, with a stone cap; `ball` = a stone ball on it. Lit on its left face."""
    g0 = GROUND_Y
    cx = CX + side * int(PATH_A + 1 + yy * PATH_B + half)
    yb = g0 + yy
    for y in range(yb - h, yb + 1):
        course = (yb - y) // 3
        for x in range(cx - half, cx + half + 1):
            i = x - (cx - half)
            q = i + (2 if course % 2 else 0)
            t = mix(BRICK[2], BRICK[3], 0.15 + 0.7 * jig(q // 4, course, 131 + side))
            if (yb - y) % 3 == 2:
                t = BRICK[1]
            elif q % 4 == 0 and i:
                t = mix(BRICK[1], BRICK[2], 0.35)
            t = shade(t, 1.16 if i == 0 else (1.08 if i == 1 else (0.70 if i == 2 * half else (0.84 if i == 2 * half - 1 else 1.0))))
            c.put(x, y, t)
    c.hline(cx - half, cx + half, yb - h, shade(BRICK[0], 0.8))          # shade under the cap
    c.hline(cx - half, cx + half, yb, shade(BRICK[0], 0.8))
    c.rect(cx - half - 1, yb - h - 3, cx + half + 1, yb - h - 1, COPE[2])
    c.hline(cx - half - 1, cx + half + 1, yb - h - 3, COPE[4])
    c.vline(cx + half + 1, yb - h - 2, yb - h - 1, COPE[1])
    c.hline(cx - half - 1, cx + half + 1, yb - h - 1, COPE[1])
    if ball:
        by = yb - h - 6
        rows = ((-1, 1), (-2, 2), (-2, 2), (-2, 2), (-1, 1))
        for i, (a, b) in enumerate(rows):
            for x in range(a, b + 1):
                v = 3 - (x + 1) * 0.55 - (i - 1) * 0.6
                c.put(cx + x, by - 2 + i, COPE[max(0, min(4, int(round(v))))])
        c.put(cx - 1, by - 1, COPE[4])
    return cx


# ================================================================================================================ the bed and the hedge
def bed(c, rng, run, front):
    """Along the building's foot: a stone edging, a clipped box hedge with a flat lit top, a border of spring flowers in front of it, and a
    second edging where the lawn begins. Never across the path."""
    g0 = GROUND_Y
    for yy in range(0, 14):
        for x in range(W):
            if front and abs(x - CX) <= path_half(yy):
                continue
            if yy <= 1:
                t = COPE[3] if yy == 0 else COPE[1]
                if (x // 1) % 17 == 5:
                    t = shade(t, 0.8)
            elif yy == 12:
                t = COPE[3] if (x + 3) % 9 else COPE[1]
            elif yy == 13:
                t = COPE[0]
            else:
                t = SOIL[1 + (jig(x // 3, yy // 2, 137) > 0.6) - (jig(x // 2, yy, 139) > 0.86)]
            c.put(x, g0 + yy, t)
    if not front:
        return
    hedge(c, 0, W - 1, 9, 8, rng, run)
    # the spring border: a stand of tulips of one colour, then a low cushion of small flowers, and so on along the hedge
    stands = ((hexc('d8443c'), hexc('f27a62')), (hexc('f0c53c'), hexc('fbe78c')), (hexc('e9e3d6'), hexc('ffffff')), (hexc('b054a0'), hexc('dd90cd')), (hexc('e8823a'), hexc('f8b26a')))
    cushions = ((hexc('5a62c0'), hexc('949cec')), (hexc('c65a86'), hexc('f0a0c0')), (hexc('d9dcd0'), hexc('ffffff')))
    keep = (1.0, 0.70, 0.30)[run - 1]
    x, i = 3, 0
    while x < W - 6:
        if i % 2 == 0:
            a, b = stands[(i // 2) % len(stands)]
            n = 4 + int(3 * jig(i, 1, 149))
            for m in range(n):
                xx = x + m * 3
                if abs(xx - CX) <= path_half(11) + 8 or xx >= W:
                    continue
                up = (5, 4, 5, 6)[m % 4]
                c.put(xx - 1, g0 + 10, BOX[4])                            # its two leaves
                c.put(xx + 1, g0 + 10, BOX[3])
                c.put(xx, g0 + 11, BOX[2])
                if jig(i, m, 151) > keep:                                  # snapped off: the head lies on the soil
                    c.put(xx, g0 + 10, BOX[4])
                    if jig(i, m, 153) < 0.5:
                        c.put(xx + 1, g0 + 11, shade(a, 0.8))
                    continue
                c.vline(xx, g0 + 11 - up + 2, g0 + 10, BOX[4])
                c.put(xx, g0 + 11 - up, b)                                 # the cup: two rows, lit on the left
                c.put(xx, g0 + 11 - up + 1, a)
                c.put(xx + 1, g0 + 11 - up, a)
                c.put(xx + 1, g0 + 11 - up + 1, shade(a, 0.80))
            x += n * 3 + 2
        else:
            a, b = cushions[(i // 2) % len(cushions)]
            n = 9 + int(7 * jig(i, 1, 155))
            for xx in range(x, min(W, x + n)):
                if abs(xx - CX) <= path_half(11) + 8:
                    continue
                f = (xx - x) / float(n - 1)
                up = int(round(2.6 * math.sin(math.pi * (0.12 + 0.76 * f))))
                for q in range(up + 1):
                    c.put(xx, g0 + 11 - q, BOX[1 if q == 0 else (3 if q < up else 4)])
                if jig(i, xx, 157) < 0.62 * keep:
                    c.put(xx, g0 + 11 - up + (1 if jig(i, xx, 159) < 0.4 else 0), b if f < 0.55 else a)
            x += n + 2
        i += 1


def hedge(c, x0, x1, foot, h, rng, run):
    """A clipped box hedge seen from the front and a little above: a flat top catching the light, a front face in shade, both in leaves."""
    g0 = GROUND_Y
    top_rows = 3
    for x in range(x0, x1 + 1):
        up = 1 + int(round(0.9 * swell(x * 0.11, 3, 163)))                # it always reaches over the edging behind it
        ytop = foot - h - up
        for yy in range(ytop, foot + 1):
            if abs(x - CX) <= path_half(max(0, yy)):
                continue
            d = yy - ytop
            if d < top_rows:
                t = BOX[4]
            else:
                t = BOX[3 if d < top_rows + 1 else (2 if yy < foot - 1 else 1)]
            c.put(x, g0 + yy, t)
    for _ in range(int((x1 - x0) * 1.7)):
        x = rng.randrange(x0, x1)
        d = rng.random()
        yy = foot - h + int(d * (h + 0.99))
        if abs(x - CX) <= path_half(max(0, yy)) + 4:
            continue
        if d < 0.36:
            col = BOX[5 if rng.random() < 0.55 else 4]
        else:
            col = BOX[max(0, min(5, 3 - int(d * 2.2) + rng.choice((-1, 0, 1))))]
        for (lx, ly) in rng.choice(LEAVES[:4]):
            c.put(x + lx, g0 + yy + ly - (1 if d < 0.2 else 0), col)


# ================================================================================================================ trees
def limb(c, x0, y0, x1, y1, w0, w1, tones, bend=0.0):
    """A tapering branch: lit on its left / upper edge, dark on its right."""
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / float(n)
        x = x0 + (x1 - x0) * t + bend * math.sin(t * math.pi)
        y = y0 + (y1 - y0) * t
        w = w0 + (w1 - w0) * t
        lo, hi = int(round(x - w / 2.0)), int(round(x + w / 2.0 - 0.51))
        hi = max(lo, hi)
        for xx in range(lo, hi + 1):
            f = (xx - lo) / float(max(1, hi - lo))
            c.put(xx, int(round(y)), tones[max(0, min(len(tones) - 1, int(round((len(tones) - 1.4) * (1.0 - f)))))])


def trunk(c, x, foot, h, w, tones, rng, flare=3.0):
    """A trunk standing in the grass: it flares into roots at the foot, the bark is broken into plates, and blades grow up over its foot."""
    for i in range(h + 1):
        y = foot - i
        t = i / float(h)
        half = w / 2.0 * (1.0 - 0.30 * t) + flare * max(0.0, 1.0 - i / 4.0) ** 2
        lo, hi = int(round(x - half)), int(round(x + half - 0.5))
        for xx in range(lo, hi + 1):
            f = (xx - lo + 0.5) / float(hi - lo + 1)
            v = 1.0 - f * 0.95
            plate = jig((xx - x + 40) // 2, (i + ((xx + 40) // 2 % 2) * 2) // 4, 167)
            v += 0.16 if plate > 0.62 else (-0.16 if plate < 0.30 else 0.0)
            c.put(xx, y, tones[max(0, min(len(tones) - 1, int(v * len(tones))))])
    for k in range(int(w) + 4):                                          # the grass at its foot
        xx = int(x - w / 2.0 - 2 + k)
        if rng.random() < 0.7:
            c.put(xx, foot, GRASS[2])
            if rng.random() < 0.5:
                c.put(xx, foot - 1, GRASS[3 if k % 2 else 4])


def oak(c, x, foot, r, rng, run):
    """The big tree: a broad crown of a dozen leafy masses on a forked trunk."""
    s = r / 20.0
    th = int(27 * s)
    cy = foot - th - 13 * s                                              # the middle of the crown
    for (bx, by, w0, w1, bend) in ((-13, -9, 4.0, 1.6, -2), (12, -11, 4.0, 1.6, 2), (-3, -20, 4.4, 1.6, -1), (6, -19, 3.4, 1.4, 1), (-20, 0, 2.6, 1.2, -2), (19, -1, 2.6, 1.2, 2)):
        limb(c, x + (1 if bx > 0 else -1) * s, foot - th * 0.72, x + bx * s, cy + (by + 9) * s, w0 * s, w1 * s, BARK, bend * s)
    trunk(c, x, foot, int(th * 0.86), 8.0 * s, BARK, rng, 3.2 * s)
    spec = [(-4, -23, 11, 7.5), (8, -21, 10, 7), (-14, -17, 10, 7.5), (17, -14, 10, 7.5), (2, -14, 12, 8), (-22, -7, 9, 7), (24, -5, 8, 6.5),
            (-10, -8, 11, 7.5), (12, -7, 11, 7.5), (-20, 2, 10, 6), (1, -2, 12, 7), (21, 3, 9.5, 5.5), (-9, 5, 10, 5.5), (11, 5.5, 10, 5.5), (0, 8.5, 7, 3.6)]
    masses = [Mass(x + dx * s, cy + dy * s, rx * s, ry * s, 1.7 * i + r) for i, (dx, dy, rx, ry) in enumerate(spec)]
    tones = OAK if run < 3 else [shade(t, 0.92) for t in OAK]
    foliage(c, masses, tones, rng, (x, cy - 7 * s, 31 * s, 24 * s), under=0.06)
    return (int(x - 32 * s), int(x + 33 * s))


def cherry(c, x, foot, r, rng, run, burnt=False):
    """A flowering cherry: a short dark trunk that forks low into spreading limbs, under a wide, flat-bottomed cloud of blossom."""
    s = r / 10.0
    th = int(11 * s)
    fork = foot - th
    tones = CHERRY_BARK if not burnt else CHAR
    if not burnt:                                                        # the shaded inside of the crown, behind the limbs: no lit window shows through the fork
        foliage(c, [Mass(x - 1, fork - 10 * s, 10 * s, 5.5 * s, 5.0 + r)], CHERRY[:3], rng, (x, fork - 15 * s, 20 * s, 12 * s), dense=0.4, crisp=0.1)
    arms = ((-10, -13, 2.6, 1.0, -2), (9, -14, 2.6, 1.0, 2), (-3, -19, 2.4, 1.0, -1), (4, -18, 2.0, 1.0, 1), (-14, -7, 1.6, 1.0, -1), (14, -8, 1.6, 1.0, 1))
    for (bx, by, w0, w1, bend) in arms:
        limb(c, x, fork + 1, x + bx * s, fork + by * s, w0 * s, w1, tones, bend * s)
    if burnt:                                                            # bare, black, a few embers in the forks
        for (bx, by, ex, ey) in ((-10, -13, -15, -17), (-10, -13, -8, -20), (9, -14, 14, -18), (9, -14, 8, -21), (-3, -19, -5, -25), (4, -18, 7, -24), (14, -8, 18, -11), (-14, -7, -18, -10)):
            limb(c, x + bx * s, fork + by * s, x + ex * s, fork + ey * s, 1.2, 1.0, tones)
        trunk(c, x, foot, th + 1, 4.2 * s, tones, rng, 1.6 * s)
        for (ex, ey) in ((-9, -12), (8, -13), (-2, -17), (0, -4), (1, -9), (12, -8)):
            c.put(int(x + ex * s), int(fork + ey * s), hexc('e8762a'))
            c.put(int(x + ex * s), int(fork + ey * s) + 1, hexc('8e2f16'))
        return (int(x - 19 * s), int(x + 19 * s))
    trunk(c, x, foot, th + 1, 4.2 * s, tones, rng, 1.6 * s)
    spec = [(-9, -17, 7.5, 5), (9, -18, 7.5, 5), (0, -21, 8, 5.5), (-14, -11, 6, 4.5), (14, -12, 6, 4.5), (-5, -13, 7, 4.5), (6, -13, 7, 4.5)]
    masses = [Mass(x + dx * s, fork + dy * s, rx * s, ry * s, 2.3 * i + r) for i, (dx, dy, rx, ry) in enumerate(spec)]
    foliage(c, masses, CHERRY, rng, (x, fork - 15 * s, 20 * s, 12 * s), dense=0.55, crisp=0.12)
    for (ax, ay, bx, by) in ((-9, -10, -5, -15), (8, -11, 5, -16), (-1, -12, -2, -17)):   # limbs seen through the blossom
        limb(c, x + ax * s, fork + ay * s, x + bx * s, fork + by * s, 1.0, 1.0, tones[1:])
    return (int(x - 21 * s), int(x + 21 * s))


def birch(c, x, foot, r, rng, run):
    """A silver birch: a thin white stem with black marks, light hanging foliage with the sky between."""
    s = r / 12.0
    th = int(50 * s)
    lean = 2.5 * s

    def stem_x(i):
        return x + lean * math.sin(1.4 * i / float(th))
    boughs = ((0.40, -7, -6), (0.47, 8, -7), (0.58, -8, -6), (0.66, 7, -6), (0.76, -6, -5), (0.84, 5, -5))
    for (at, bx, by) in boughs:
        sx, sy = stem_x(th * at), foot - th * at
        limb(c, sx, sy, sx + bx * s, sy + by * s, 1.0, 1.0, BIRCH_BARK[:2])
    back, front = [], []
    for i, (at, bx, by) in enumerate(boughs):                                # a hanging cluster at the end of each bough, a smaller one half way along it
        sx, sy = stem_x(th * at), foot - th * at
        back.append(Mass(sx + bx * s, sy + by * s + 2.4 * s, 4.6 * s, 5.6 * s, 1.9 * i + r))
        front.append(Mass(sx + bx * 0.45 * s, sy + by * 0.5 * s + 1.6 * s, 3.0 * s, 3.8 * s, 2.9 * i + r))
    top = Mass(stem_x(th) + 0.5, foot - th - 1.0 * s, 4.2 * s, 5.4 * s, 0.7)
    dome = (x + 1, foot - 38 * s, 14 * s, 22 * s)
    foliage(c, back, BIRCH, rng, dome, leaves=SMALL_LEAVES, dense=0.9, crisp=0.14, ragged=1.6)
    for i in range(th + 1):
        y = foot - i
        t = i / float(th)
        w = 3.0 * s * (1.0 - 0.66 * t)
        xx0 = int(round(stem_x(i) - w / 2.0))
        xx1 = max(xx0, int(round(stem_x(i) + w / 2.0 - 0.6)))
        if i < 2:
            xx0, xx1 = xx0 - 1, xx1 + 1
        for xx in range(xx0, xx1 + 1):
            f = (xx - xx0) / float(max(1, xx1 - xx0))
            col = BIRCH_BARK[4 if f < 0.34 else (3 if f < 0.7 else 2)]
            if jig(i // 2, 5, 177) < 0.24 and (xx - xx0) != int(2 * jig(i // 2, 6, 179)):
                col = BIRCH_BARK[0]
            if i < 5:
                col = BIRCH_BARK[1 if f < 0.5 else 0]
            c.put(xx, y, col)
    foliage(c, front + [top], BIRCH[1:], rng, dome, leaves=SMALL_LEAVES, dense=0.9, crisp=0.14, ragged=1.6)
    for m in back + front:                                                   # the hanging ends
        for k in range(4):
            hx = int(round(m.x - m.rx * 0.85 + k * m.rx * 0.56))
            hy = int(m.y + m.ry * 0.8)
            for q in range(1 + int(3 * jig(int(m.x) + k, int(m.y), 181))):
                c.put(hx, hy + q, BIRCH[2 if q == 0 else 1])
    return (int(x - 14 * s), int(x + 16 * s))


# ================================================================================================================ shrubs and pots
def shrub(c, x, foot, r, rng, burnt=False, bloom=None, tones=None):
    """A round shrub sitting ON the ground: a leafy ball sunk a little into it, so its foot is narrower than its middle; its lit side up and to the
    left. bloom = (shade, light) of its flowers: clusters of them, bright on the lit side, a few in the shade."""
    tones = CHAR if burnt else (tones or BOX)
    tmp = Canvas(int(r * 4) + 8, int(r * 3) + 8, seed=1)
    ox, oy = tmp.w // 2, tmp.h - 4                                         # it is drawn on its own sheet, then cut at the ground
    if burnt:                                                              # what is left: a cage of black twigs over a heap of ash
        for xx in range(-int(r * 0.6), int(r * 0.6) + 1):
            for q in range(int(round(1.6 * math.sqrt(max(0.0, 1.0 - (xx / (r * 0.7)) ** 2)))) + 1):
                tmp.put(ox + xx, oy - q, CHAR[(2, 1, 3)[int(jig(xx + 40, q, 41) * 3)]])
        n = int(r * 1.6) + 2
        for k in range(n):
            a = math.pi * (1.07 + 0.86 * k / float(n - 1))
            ln = r * (1.25 + 0.55 * jig(k, 2, 43))
            x0, y0 = ox + math.cos(a) * r * 0.30, oy - 1
            x1, y1 = ox + math.cos(a) * ln * 0.80, oy + math.sin(a) * ln
            xm, ym = ox + math.cos(a) * r * 0.72, oy + math.sin(a) * r * 0.62
            tmp.line(int(x0), int(y0), int(xm), int(ym), CHAR[2])
            tmp.line(int(xm), int(ym), int(x1), int(y1), CHAR[1 + k % 3])
            if k % 2:                                                       # a side twig
                tmp.line(int(xm), int(ym), int(xm + math.cos(a + 0.8) * r * 0.42), int(ym + math.sin(a + 0.8) * r * 0.42), CHAR[2])
    else:
        masses = [Mass(ox + r * 0.52, oy - r * 0.58, r * 0.62, r * 0.60, 1.1 + r), Mass(ox - r * 0.55, oy - r * 0.60, r * 0.60, r * 0.60, 4.4 + r),
                  Mass(ox - r * 0.02, oy - r * 0.88, r * 0.80, r * 0.74, 2.7 + r)]
        foliage(tmp, masses, tones, rng, (ox, oy - r * 0.75, r * 1.2, r * 1.05), leaves=LEAVES[:4] if r > 4 else SMALL_LEAVES, dense=0.5, ragged=0.7, under=0.12)
    px = tmp.px
    if bloom:
        for k in range(int(r * 2.4)):
            a, q = rng.uniform(0, 6.283), rng.random() ** 0.5 * 0.92
            bx, by = int(round(ox + math.cos(a) * r * 1.02 * q)), int(round(oy - r * 0.80 + math.sin(a) * r * 0.76 * q))
            if not px[bx, by][3]:
                continue
            lit = (bx - ox) * 0.6 + (by - oy + r * 0.8) < r * 0.25
            tmp.put(bx, by, bloom[1] if lit else shade(bloom[0], 0.82))
            if px[bx + 1, by][3]:
                tmp.put(bx + 1, by, bloom[0] if lit else shade(bloom[0], 0.68))
            if lit and k % 3 == 0 and px[bx, by - 1][3]:
                tmp.put(bx, by - 1, bloom[1])
    for yy in range(0, oy + 1):
        xs = [xx for xx in range(tmp.w) if px[xx, yy][3]]
        for xx in xs:
            t = px[xx, yy]
            if yy == oy and not burnt and (xx < min(xs) + 1 or xx > max(xs) - 1):
                continue
            c.put(x - ox + xx, foot - oy + yy, shade(t, 0.70) if yy == oy else t)


def bay(c, x, foot, rng, run, state=''):
    """A clipped bay tree in a square lead planter, one each side of the doors. The stem comes up out of the soil IN the planter.
    state 'down' = kicked over: the planter on its side, the soil spilled out of its mouth, the ball of leaves on the ground."""
    lead = [hexc(h) for h in ('343a42', '4b535d', '69727e', '8f99a5')]
    if state == 'down':                                                    # it fell toward the path: a green ball on pale stone, not lost in the hedge
        c.rect(x - 1, foot - 5, x + 4, foot, lead[1])
        c.hline(x - 1, x + 4, foot - 5, lead[3])
        c.hline(x - 1, x + 4, foot, lead[0])
        c.vline(x - 1, foot - 5, foot, lead[2])
        c.vline(x - 2, foot - 4, foot - 1, SOIL[0])                        # its mouth, soil falling out
        for (dx, dy) in ((-3, 0), (-3, -1), (-4, 0), (-5, 0), (-6, 0), (-4, -1), (-7, 1), (-5, 1), (-3, 1)):
            c.put(x + dx, foot + dy, SOIL[2 if dy else 1])
        limb(c, x - 3, foot - 2, x - 8, foot - 2, 1.0, 1.0, BARK[1:3])
        shade_ground(c, x - 12, foot + 2, 7, 1.5, 100)
        foliage(c, [Mass(x - 13, foot - 3, 5.2, 4.9, 2.0)], BOX, rng, (x - 13, foot - 3, 6, 6), leaves=SMALL_LEAVES, dense=0.7, ragged=0.35)
        return
    # the planter's mouth, the soil in it, the stem out of the soil, then its near lip
    c.rect(x - 4, foot - 7, x + 4, foot - 6, lead[2])
    c.hline(x - 3, x + 3, foot - 6, SOIL[0])
    c.vline(x, foot - 13, foot - 6, BARK[2])
    c.put(x, foot - 6, BARK[0])
    c.hline(x - 4, x + 4, foot - 5, lead[3])
    for yy in range(foot - 4, foot + 1):
        for xx in range(x - 3, x + 4):
            c.put(xx, yy, lead[2] if xx <= x - 2 else (lead[0] if xx >= x + 3 else lead[1]))
    c.hline(x - 3, x + 3, foot - 4, lead[0])
    c.hline(x - 3, x + 3, foot, lead[0])
    foliage(c, [Mass(x + 0.3, foot - 16, 5.2, 5.0, 0.4)], BOX, rng, (x, foot - 16, 6, 6), leaves=SMALL_LEAVES, dense=0.7, ragged=0.35)


# ================================================================================================================ the furniture of the garden
def bench(c, x, foot, rng, down=False):
    """A park bench: slatted seat and back between two cast-iron ends with arm rests. `down` = tipped onto its back."""
    wood = [hexc(h) for h in ('4b3021', '6d4730', '8d6040', 'b08156', 'cfa474')]
    w = 22
    if down:                                                             # on its back: the seat stands up, the legs point at us
        for (yy, t) in ((0, wood[1]), (-1, wood[2]), (-2, wood[3]), (-4, wood[2]), (-5, wood[3]), (-7, wood[2]), (-8, wood[4])):
            c.hline(x, x + w - 1, foot + yy, t)
        for yy in (-3, -6):
            c.hline(x, x + w - 1, foot + yy, wood[0])
        for ex in (x + 1, x + w - 2):
            c.vline(ex, foot - 12, foot, IRON[1])
            c.vline(ex + 1, foot - 12, foot, IRON[2])
            c.hline(ex - 1, ex + 2, foot - 13, IRON[3])
            c.put(ex + 1, foot - 9, IRON[4])
        return
    # the back: three slats with the light on their top edges
    for (yy, t) in ((-12, wood[4]), (-11, wood[2]), (-9, wood[4]), (-8, wood[2]), (-6, wood[1])):
        c.hline(x + 1, x + w - 2, foot + yy, t)
    # the seat, seen a little from above
    for (yy, t) in ((-5, wood[3]), (-4, wood[4]), (-3, wood[1])):
        c.hline(x, x + w - 1, foot + yy, t)
    for xx in range(x + 1, x + w - 1, 7):                                 # the slats' ends and bolts
        c.put(xx, foot - 4, wood[2])
    # the iron ends: a back stay, an arm, a splayed leg
    for (ex, d) in ((x, -1), (x + w - 1, 1)):
        c.vline(ex, foot - 13, foot - 6, IRON[2])
        c.put(ex, foot - 13, IRON[4])
        c.hline(min(ex, ex + d), max(ex, ex + d), foot - 7, IRON[3])
        c.vline(ex, foot - 5, foot, IRON[1])
        c.put(ex + d, foot, IRON[2])
        c.put(ex - 2 * d, foot, IRON[0])
        c.vline(ex - 2 * d, foot - 2, foot, IRON[0])


def lamp(c, x, foot, state='off'):
    """A Victorian street lamp: a cast base, a fluted column with a ladder bar, and a four-sided lantern under a cap. state: off / lit / smashed."""
    # the base: a stepped plinth
    c.rect(x - 3, foot - 1, x + 3, foot, IRON[1])
    c.hline(x - 3, x + 3, foot - 1, IRON[3])
    c.rect(x - 2, foot - 5, x + 2, foot - 2, IRON[2])
    c.vline(x - 2, foot - 5, foot - 2, IRON[4])
    c.vline(x + 2, foot - 5, foot - 2, IRON[0])
    c.hline(x - 2, x + 2, foot - 6, IRON[3])
    # the column
    for y in range(foot - 32, foot - 6):
        c.put(x - 1, y, IRON[3])
        c.put(x, y, IRON[1])
        if y > foot - 18:
            c.put(x + 1, y, IRON[0])
    c.hline(x - 2, x + 1, foot - 18, IRON[4])                              # a collar
    c.hline(x - 4, x + 3, foot - 29, IRON[2])                              # the ladder bar
    c.put(x - 4, foot - 29, IRON[4])
    c.hline(x - 2, x + 1, foot - 33, IRON[3])
    # the lantern: narrow at the bottom, wide at the shoulder
    glass = {'off': (hexc('9fb4bb'), hexc('c9d8d9'), hexc('6f858f')), 'lit': (hexc('ffd880'), hexc('fff3c4'), hexc('f0ab48')),
             'smashed': (hexc('2a2e35'), hexc('9fb4bb'), hexc('1c1f25'))}[state]
    for i, y in enumerate(range(foot - 41, foot - 33)):
        hw = 4 - (i + 1) // 3
        for xx in range(x - hw, x + hw):
            edge = xx in (x - hw, x + hw - 1)
            t = IRON[1] if edge else (glass[1] if xx < x - 1 else (glass[0] if xx < x + 1 else glass[2]))
            if xx == x and not edge:
                t = IRON[2] if state != 'lit' else glass[1]
            c.put(xx, y, t)
    c.hline(x - 5, x + 4, foot - 42, IRON[1])
    c.hline(x - 4, x + 3, foot - 43, IRON[3])
    c.hline(x - 3, x + 2, foot - 44, IRON[2])
    c.hline(x - 1, x, foot - 45, IRON[3])
    c.put(x - 1, foot - 46, IRON[4])


# ================================================================================================================ shadows
def shade_ground(c, x, foot, rx, ry, a, broken=0.0, seed=1):
    """A shadow on the ground, drawn before anything stands there. `broken` = how far the light comes through it (a crown's is dappled)."""
    for yy in range(int(-ry) - 1, int(ry) + 2):
        for xx in range(int(-rx) - 1, int(rx) + 2):
            d = (xx / rx) ** 2 + (yy / ry) ** 2
            if d > 1.0:
                continue
            y = foot + yy
            if y < GROUND_Y or y >= SCENE_H:
                continue
            if broken and d > 0.22 and jig((x + xx) // 3, (y * 2 + ((x + xx) // 3) % 2) // 3, seed) < broken * (0.35 + 0.8 * d):
                continue
            c.put(x + xx, y, (10, 20, 26, int(a * (1.0 if d < 0.55 else 0.72))))


# ================================================================================================================ what people left behind
def grid(c, x, foot, rows, pal):
    """A small thing whose every pixel was placed by hand: rows of letters, its last row on the ground row `foot`, its left edge at x."""
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != '.':
                c.put(x + i, foot - len(rows) + 1 + j, hexc(pal[ch]))


def bicycle(c, x, foot, down=False):
    """A bicycle: leaning on whatever is behind it, or (`down`) on its side where it was dropped."""
    red, red_l, red_d = hexc('3f7f8e'), hexc('74b3bd'), hexc('27525e')
    tyre, rim = hexc('1c1c22'), hexc('8f97a0')
    if down:                                                              # flat on the grass: the wheels are narrow ovals
        for cx in (x + 4, x + 17):
            for a in range(0, 360, 12):
                r = math.radians(a)
                c.put(int(round(cx + 4.6 * math.cos(r))), int(round(foot - 2 + 2.2 * math.sin(r))), tyre)
            c.hline(cx - 2, cx + 2, foot - 2, rim)
            c.put(cx, foot - 3, rim)
        c.line(x + 4, foot - 2, x + 9, foot - 5, red)
        c.line(x + 9, foot - 5, x + 15, foot - 5, red_l)
        c.line(x + 15, foot - 5, x + 17, foot - 2, red)
        c.line(x + 9, foot - 5, x + 11, foot - 1, red_d)
        c.line(x + 11, foot - 1, x + 15, foot - 5, red)
        c.hline(x + 7, x + 9, foot - 6, tyre)
        c.line(x + 15, foot - 6, x + 18, foot - 7, IRON[3])
        return
    for cx in (x + 4, x + 17):
        for a in range(0, 360, 10):
            r = math.radians(a)
            c.put(int(round(cx + 3.9 * math.cos(r))), int(round(foot - 4 + 3.9 * math.sin(r))), tyre)
        c.put(cx, foot - 4, rim)
        c.put(cx - 1, foot - 5, (143, 151, 160, 150))
        c.put(cx + 1, foot - 3, (143, 151, 160, 150))
    c.line(x + 4, foot - 4, x + 8, foot - 9, red_d)                          # the frame: seat stay, chain stay, down tube, top tube, fork
    c.line(x + 4, foot - 4, x + 10, foot - 4, red)
    c.line(x + 10, foot - 4, x + 15, foot - 9, red)
    c.line(x + 8, foot - 9, x + 15, foot - 9, red_l)
    c.line(x + 8, foot - 9, x + 10, foot - 4, red)
    c.line(x + 15, foot - 10, x + 17, foot - 4, red)
    c.hline(x + 6, x + 9, foot - 11, tyre)                                   # saddle, bars
    c.put(x + 8, foot - 10, IRON[3])
    c.hline(x + 14, x + 16, foot - 12, IRON[3])
    c.put(x + 15, foot - 11, IRON[3])
    c.put(x + 17, foot - 11, tyre)
    c.put(x + 10, foot - 3, IRON[4])                                         # the crank


def shopping(c, x, foot):
    """A shopping bag on its side, white with a blue band, what was in it rolled out over the ground: oranges, a tin."""
    kraft = [hexc(h) for h in ('8b95a0', 'c3cbd3', 'e2e7eb', 'ffffff')]
    c.rect(x, foot - 5, x + 8, foot, kraft[1])
    c.hline(x, x + 8, foot - 5, kraft[3])
    c.hline(x, x + 8, foot - 4, kraft[2])
    c.hline(x, x + 8, foot, kraft[0])
    c.vline(x + 9, foot - 4, foot - 1, hexc('3b2a1a'))                        # its mouth, dark, a torn lip
    c.put(x + 10, foot - 5, kraft[2])
    c.put(x + 10, foot, kraft[2])
    c.vline(x + 3, foot - 5, foot, hexc('6f9fd0'))                             # the band, two creases, its handles on the stone
    c.vline(x + 4, foot - 5, foot, hexc('3f6ea6'))
    c.vline(x + 5, foot - 5, foot, hexc('2f5688'))
    c.line(x + 1, foot - 3, x + 1, foot - 1, kraft[0])
    c.put(x + 7, foot - 2, kraft[0])
    c.put(x + 11, foot - 1, kraft[1])
    c.put(x + 12, foot, kraft[1])
    for (ox, oy) in ((13, 0), (18, -1), (15, 2)):                             # oranges
        c.put(x + ox, foot + oy - 1, hexc('f6b04c'))
        c.put(x + ox + 1, foot + oy - 1, hexc('e78a2a'))
        c.put(x + ox, foot + oy, hexc('d9771f'))
        c.put(x + ox + 1, foot + oy, hexc('a9540f'))
    c.rect(x + 21, foot - 2, x + 24, foot, hexc('b9c2c8'))                     # a tin on its side
    c.hline(x + 21, x + 24, foot - 2, hexc('e6ecef'))
    c.vline(x + 22, foot - 1, foot, hexc('c2453c'))
    c.vline(x + 23, foot - 1, foot, hexc('9c3029'))


def shoe(c, x, foot, flip=False):
    """One trainer, on its sole."""
    d = -1 if flip else 1
    for (dx, dy, t) in ((0, -2, 'd9dce2'), (1, -2, 'aeb4be'), (0, -1, 'e9ecf0'), (1, -1, 'd04a40'), (2, -1, 'd9dce2'), (3, -1, 'bfc5ce'), (0, 0, '4a4e57'), (1, 0, '4a4e57'), (2, 0, '4a4e57'), (3, 0, '4a4e57'), (4, 0, '4a4e57'), (4, -1, 'e9ecf0')):
        c.put(x + d * dx, foot + dy, hexc(t))


def teddy(c, x, foot):
    """A big teddy bear sat where it was dropped, facing us: round ears, a pale muzzle, a red ribbon, the soles of its feet."""
    grid(c, x, foot, ('.aa...ad.',
                      'aoaaaaaod',
                      '.aLLaaad.',
                      '.LkaaakD.',
                      '.aallladD',
                      '..alnld..',
                      '..rRrRs..',
                      '.aLbbadd.',
                      'aadbbadDd',
                      'aoPaaaPod',
                      '.PP...PP.'),
         {'a': 'b98448', 'L': 'd9a868', 'd': '8d5f31', 'D': '74491f', 'o': 'cf9a5a', 'l': 'f0d9ae', 'n': '3a2416', 'k': '20130c', 'b': 'e2bd84', 'r': 'c23b3b', 'R': 'e2625a', 's': '8c2630', 'P': 'f0d9ae'})


def pushchair(c, x, foot):
    """A pushchair, left standing: the hood up, the seat empty, a blanket trailing out of it."""
    grid(c, x, foot, ('gg............',
                      '.gp..BBBb.....',
                      '..p.BbAbAA....',
                      '..pBbAbAbA....',
                      '..pBAbAbkkk...',
                      '..PBbAbkkk....',
                      '..PbAAkkkk....',
                      '...pCccccww...',
                      '...pcccccwWc..',
                      '....pp.p.wWpc.',
                      '...p.pp..Ww.p.',
                      '..tt.p.p.wtt..',
                      '.t.ttp..pt.tt.',
                      '.tht.....tht..',
                      '..tt......tt..'),
         {'g': '1c1d24', 'p': '7d8690', 'P': 'b4bcc4', 'B': 'a9c6e2', 'b': '7ea2c8', 'A': '557aa6', 'C': '6d92ba', 'c': '3f5f88', 'k': '1a2130', 'w': 'e8d9b8', 'W': 'c9b48c', 't': '17181e', 'h': 'aeb6be'})


def suitcase(c, x, foot):
    """A suitcase left standing on the grass: leather corners, two straps, a luggage label - and a sleeve shut in its lid, packed in a hurry."""
    grid(c, x, foot, ('.....hhhh.....',
                      '....h....h....',
                      'CSSSBSSSSBSSSC',
                      'CLllBlllLBllDC',
                      'SLllBllllBllDd',
                      'SLllbllltblllD',
                      'sssskssTTksssd',
                      'SLllBllTTBwwDd',
                      'SLllBlllLBWwDd',
                      'CLllBllllBwWDC',
                      'CssdbddddbWwdC',
                      '.dd......dww..'),
         {'h': '4a3324', 'C': '6b4630', 'S': 'c08a5c', 'L': 'b0774c', 'l': 'a0683f', 'D': '855433', 'd': '5f3b25', 's': '74482d', 'B': '5a3a28', 'b': '3f281b', 'k': 'd8b45c', 'T': 'e8dfc4', 't': 'b9ad8c', 'w': '9fb9c6', 'W': 'd3e2e8'})


# ================================================================================================================ blood, water
def pool(c, x, foot, rx, ry, seed, tones=None):
    """A pool lying on the ground: a lobed flat shape, drying darker at its rim, one wet glint toward the light."""
    t = tones or BLOOD
    for yy in range(int(-ry) - 1, int(ry) + 2):
        for xx in range(int(-rx) - 3, int(rx) + 4):
            a = math.atan2(yy * rx / ry, xx)
            r = 1.0 + 0.17 * math.sin(2 * a + seed) + 0.13 * math.sin(5 * a + seed * 2.3) + 0.06 * math.sin(9 * a + seed)
            d = math.hypot(xx / rx, yy / ry) / r
            if d <= 1.0:
                c.put(x + xx, foot + yy, t[1] if d > 0.76 else t[2])
    gx = int(x - rx * 0.5)
    c.hline(gx, gx + max(1, int(rx * 0.35)), foot + max(1, int(ry * 0.5)), t[3])


def smear(c, pts, w, seed, tones=None):
    """Something was dragged along here. Strands side by side, each running out and picking up again, thick where it began and thin where it ends,
    the ground showing through: worked out for every pixel from how far along and how far across the drag it lies (rows count for more than columns,
    as they do on ground seen from this low)."""
    t = tones or BLOOD
    ky = 2.3
    legs, total = [], 0.0
    for (a, b) in zip(pts[:-1], pts[1:]):
        ln = math.hypot(b[0] - a[0], (b[1] - a[1]) * ky)
        legs.append((a, b, ln, total))
        total += ln
    x0, x1 = int(min(p[0] for p in pts)) - 5, int(max(p[0] for p in pts)) + 6
    y0, y1 = int(min(p[1] for p in pts)) - 3, int(max(p[1] for p in pts)) + 4
    for y in range(max(GROUND_Y + 1, y0), min(SCENE_H, y1)):
        for x in range(x0, x1):
            best = None
            for (a, b, ln, at) in legs:
                ux, uy = (b[0] - a[0]) / ln, (b[1] - a[1]) * ky / ln
                px, py = x - a[0], (y - a[1]) * ky
                s_ = px * ux + py * uy
                if not (-1.0 <= s_ <= ln + 1.0):
                    continue
                off = px * uy - py * ux
                if best is None or abs(off) < abs(best[0]):
                    best = (off, at + s_)
            if best is None:
                continue
            off, along = best
            f = along / total
            half = w * (0.62 + 0.5 * near(y - GROUND_Y)) * (1.0 - 0.45 * f)
            off += 0.8 * math.sin(along * 0.16 + seed)                          # it never went dead straight
            if abs(off) > half:
                continue
            strand = int(math.floor(off * 1.15 + 50))
            wet = jig(strand, int(along / 7.0 + 3.0 * jig(strand, 1, seed)), seed)    # where this strand has run out
            if wet < 0.20 + 0.42 * f + 0.22 * abs(off) / half:
                continue
            tone = t[2] if abs(off) < half * 0.55 else t[1]
            c.put(x, y, (tone[0], tone[1], tone[2], int(225 - 80 * f)))


def spatter(c, x, foot, n, spread, rng, tones=None):
    t = tones or BLOOD
    for _ in range(n):
        a, r = rng.uniform(0, 6.283), rng.random() ** 0.6
        xx, yy = int(x + math.cos(a) * r * spread), int(foot + math.sin(a) * r * spread * 0.38)
        if yy > GROUND_Y:
            c.put(xx, yy, t[2])
            if rng.random() < 0.35:
                c.put(xx + 1, yy, t[1])


def puddle(c, x, foot, rx, ry, seed):
    """Rain standing on the flags: the grey of the sky in it, a paler edge toward us."""
    water = [hexc(h) for h in ('46536b', '5d6d88', '8494b0', 'b4c2da')]
    for yy in range(int(-ry) - 1, int(ry) + 2):
        for xx in range(int(-rx) - 2, int(rx) + 3):
            a = math.atan2(yy * rx / ry, xx)
            r = 1.0 + 0.10 * math.sin(3 * a + seed) + 0.08 * math.sin(4 * a + seed * 1.7)
            d = math.hypot(xx / rx, yy / ry) / r
            if d <= 1.0:
                t = water[2] if (d > 0.72 and yy > 0) else (water[0] if yy < -ry * 0.3 else water[1])
                if jig((x + xx) // 4, yy, seed * 7 + 3) < 0.22 and d < 0.7:
                    t = water[3] if yy <= 0 else water[2]
                c.put(x + xx, foot + yy, t)


# ================================================================================================================ the whole garden
class Garden:
    """What stands on the ground: shadows first, all of them, then every object far to near by the row it stands on."""

    def __init__(self, run, meta):
        self.run, self.meta = run, meta
        self.ops, self.shades = [], []
        for k in ('trees', 'bodies', 'bushes', 'placed'):
            meta[k] = []
        meta.setdefault('fires', [])

    def shadow(self, x, yy, rx, ry, a=84, broken=0.0):
        self.shades.append((x, GROUND_Y + yy, rx, ry, a, broken))

    def later(self, name, yy, fn):
        self.ops.append((yy, len(self.ops), name, fn))

    def stand(self, what, x0, x1, yy, want):
        """It must stand wholly on the lawn (or on the path, for what people dropped there): nature never grows through the paving or its walls."""
        z = path_zone(int(x0), int(x1), int(yy))
        if z != want:
            raise SystemExit('opening garden, run %d: %s at x %d..%d, ground row %d is on %s, wanted %s' % (self.run, what, x0, x1, yy, z, want))
        self.meta['placed'].append({'what': what, 'x0': int(x0), 'x1': int(x1), 'yy': int(yy), 'zone': z})

    def paint(self, c, log=None):
        """log: a list that gets (name, base row, mask of the pixels it changed) for every object, in the order they were painted."""
        import numpy as np
        for (x, foot, rx, ry, a, broken) in self.shades:
            shade_ground(c, x, foot, rx, ry, a, broken, seed=x)
        for (yy, _i, name, fn) in sorted(self.ops, key=lambda o: (o[0], o[1])):
            before = np.array(c.img) if log is not None else None
            fn(c)
            if log is not None:
                log.append((name, GROUND_Y + yy, (before != np.array(c.img)).any(axis=2)))


def ground(c, run, front=True):
    """The ground itself. `front` = the garden layer. Without it: the strip the BUILDING stands on, which shows for a moment as the garden slides
    past it faster than the tower does (the opening's 2.5D): plain paving slabs and soil, nothing that would be seen twice."""
    if not front:
        lawn(c, run, random.Random(700 + run), 12)
        bed(c, random.Random(710 + run), run, False)
        path(c, random.Random(720 + run), run)
        return
    lawn(c, run, random.Random(700 + run), 12)
    bed(c, random.Random(710 + run), run, True)
    path(c, random.Random(720 + run), run)


def body(g, x, yy, pose, who, flip, rng, bleed=True, want='lawn'):
    """Someone lying at column x (their middle), in their own blood. A `sit`ter leans on what is behind them."""
    im = opening_figures.lying(yy, pose, who, flip)
    x0 = int(x - im.width // 2)
    g.stand('body', x0, x0 + im.width - 1, yy, want)
    g.meta['bodies'].append({'x': int(x), 'y': GROUND_Y + yy})

    def draw(c):
        foot = GROUND_Y + yy
        if bleed:
            hx = x + (im.width * 0.12) * (1 if flip else -1)
            pool(c, int(hx), foot + 1, im.width * 0.46, 2.0 + 0.8 * near(yy), 1.3 * who + x)
        else:
            shade_ground(c, x, foot, im.width * 0.5, 1.4, 90)
        px = im.load()
        for y in range(im.height):
            for xx in range(im.width):
                if px[xx, y][3]:
                    c.put(x0 + xx, foot - im.height + 1 + y, px[xx, y])
    g.later('body', yy, draw)


def objects(g):
    """Everything that stands or lies on the ground, run by run. The same garden each time: what grows does not move, what people left does."""
    run, meta = g.run, g.meta
    R = random.Random
    g0 = GROUND_Y
    meta['path'] = {'cx': CX, 'a': PATH_A, 'b': PATH_B, 'wall_t': WALL_T, 'wall_from': WALL_FROM, 'wall_to': WALL_TO}

    # ---- the trees: two flowering cherries near the building, a big old tree on the left, three birches on the right
    def tree(kind, x, yy, r, fn, x0, x1, shade_w):
        g.stand('tree ' + kind, x0, x1, yy, 'lawn')
        g.shadow(x + int(shade_w * 0.35), yy, shade_w, 3.0 + 1.6 * near(yy), 92, 0.55)
        g.later('tree', yy, fn)
        meta['trees'].append({'x': x, 'y': g0 + yy, 'r': r, 'kind': kind, 'x0': int(x0), 'x1': int(x1)})
    for (x, yy, r) in ((29, 23, 20),):
        tree('oak', x, yy, r, lambda c, x=x, yy=yy, r=r: oak(c, x, g0 + yy, r, R(800 + x), run), x - 1.65 * r, x + 1.7 * r, 27)
    for (x, yy, r) in ((71, 19, 10), (230, 17, 10)):
        burnt = run == 3 and x < CX
        tree('cherry', x, yy, r, lambda c, x=x, yy=yy, r=r, burnt=burnt: cherry(c, x, g0 + yy, r, R(820 + x), run, burnt), x - 2.1 * r, x + 2.1 * r, 14 if not burnt else 5)
    for (x, yy, r) in ((255, 20, 11.5), (269, 26, 13), (281, 21, 11)):
        tree('birch', x, yy, r, lambda c, x=x, yy=yy, r=r: birch(c, x, g0 + yy, r, R(840 + x), run), x - 1.25 * r, x + 1.4 * r, 9)

    # ---- the doors' two bay trees, the walls and their piers
    for side in (-1, 1):
        x = CX + side * 26
        down = run >= 2 and side > 0
        g.stand('planter', x - 4, x + 4, 6, 'lawn')
        g.shadow(x + 2, 6, 6, 1.6, 90)
        g.later('planter', 6, lambda c, x=x, side=side, down=down: bay(c, x, g0 + 6, R(860 + side), run, 'down' if down else ''))
        g.later('pier', WALL_FROM - 1, lambda c, side=side: pier(c, side, WALL_FROM - 1, 9, 2, False))
        g.later('pier', WALL_TO + 1, lambda c, side=side: pier(c, side, WALL_TO + 1, 14, 3, True))
        g.shadow(CX + side * 48 + 3, WALL_TO + 1, 7, 1.8, 96)
    # ---- shrubs: along the outside of each wall, a flowering one on each lawn
    lilac, rose = (hexc('a56fd0'), hexc('d9b4f0')), (hexc('d8577e'), hexc('f6a9c0'))
    for side in (-1, 1):                                                 # a clipped yew outside each wall, dark behind the stone ball
        x, yy, r = CX + side * 53, 25, 6
        g.stand('wall shrub', x - r - 1, x + r + 1, yy, 'lawn')
        g.shadow(x + 2, yy, r + 2, 1.8, 84)
        g.later('shrub', yy, lambda c, x=x, yy=yy, r=r: shrub(c, x, g0 + yy, r, R(880 + x), tones=YEW))
    for (x, yy, r, bloom) in ((50, 31, 7, lilac), (240, 30, 6, rose), (12, 34, 6, None)):
        burnt = run == 3 and x == 50
        g.stand('lawn bush', x - r - 2, x + r + 2, yy, 'lawn')
        g.shadow(x + 2, yy, r + 4, 2.4, 90)
        g.later('shrub', yy, lambda c, x=x, yy=yy, r=r, bloom=bloom, burnt=burnt: shrub(c, x, g0 + yy, r, R(890 + x), burnt, bloom if run < 3 else None, SHRUB))
        meta['bushes'].append({'x': x, 'y': g0 + yy})
    # ---- the bench, the lamps, a bicycle left against the right-hand one
    g.stand('bench', 205, 228, 23, 'lawn')
    g.shadow(218, 23, 13, 2.0, 92)
    g.later('bench', 23, lambda c: bench(c, 206, g0 + 23, R(1), down=run >= 2))
    meta['lamps'] = []
    for side in (-1, 1):
        x = CX + side * 58
        state = ('off', 'lit', 'lit' if side < 0 else 'smashed')[run - 1]
        g.stand('lamp', x - 5, x + 4, 31, 'lawn')
        g.shadow(x + 4, 31, 9, 1.4, 96)
        g.later('lamp', 31, lambda c, x=x, state=state: lamp(c, x, g0 + 31, state))
        if state == 'lit':
            meta['lamps'].append({'x': x, 'y': g0 + 31 - 38, 'foot': g0 + 31})
    if run == 1:
        g.stand('bicycle', 60, 82, 33, 'lawn')
        g.shadow(72, 33, 12, 1.5, 84)
        g.later('bicycle', 33, lambda c: bicycle(c, 60, g0 + 33))
    else:
        g.stand('bicycle', 58, 80, 34, 'lawn')
        g.shadow(69, 34, 12, 1.8, 80)
        g.later('bicycle', 34, lambda c: bicycle(c, 58, g0 + 34, down=True))

    # ---- what happened here
    if run >= 2:
        def thing(name, x, x1, yy, want, fn):
            g.stand('litter ' + name, x, x1, yy, want)
            g.shadow((x + x1) // 2 + 1, yy, (x1 - x) / 2.0 + 1, 1.4, 84)
            g.later('litter', yy, fn)
        thing('shopping', 112, 137, 34, 'path', lambda c: shopping(c, 112, g0 + 34))
        thing('shoe', 127, 132, 15, 'path', lambda c: shoe(c, 127, g0 + 15))
        thing('teddy', 146, 155, 42, 'path', lambda c: teddy(c, 146, g0 + 42))
        thing('pushchair', 212, 226, 34, 'lawn', lambda c: pushchair(c, 212, g0 + 34))
        thing('suitcase', 249, 265, 36, 'lawn', lambda c: suitcase(c, 250, g0 + 36))
        if run == 2:
            meta['fires'].append({'x': 37, 'y': g0 + 33, 'scale': 0.9})
        g.stand('burnt shrub', 31, 43, 35, 'lawn')
        g.later('shrub', 35, lambda c: shrub(c, 37, g0 + 35, 5, R(5), True))
    if run == 2:
        body(g, 128, 25, 'face', 2, False, R(6), want='path')
    if run == 3:
        meta['fires'].append({'x': 50, 'y': g0 + 28, 'scale': 0.9})
        meta['fires'].append({'x': 68, 'y': g0 + 19 - 15, 'scale': 0.55})
        for (x, yy, pose, who, flip, want) in (
                (133, 9, 'face', 0, False, 'path'), (152, 19, 'back', 1, True, 'path'), (128, 25, 'face', 2, False, 'path'), (158, 31, 'side', 4, True, 'path'), (181, 42, 'back', 0, True, 'path'),
                (85, 33, 'sit', 3, False, 'lawn'), (68, 42, 'back', 1, True, 'lawn'), (17, 41, 'face', 4, False, 'lawn'), (203, 33, 'sit', 2, True, 'lawn'),
                (248, 26, 'side', 3, False, 'lawn'), (268, 41, 'back', 0, False, 'lawn'), (206, 42, 'face', 1, True, 'lawn')):
            body(g, x, yy, pose, who, flip, R(x), want=want)


def scorch(c, x, yy, rx, ry):
    """Grass burnt round a fire: darkest under it, thinning out in patches, the blades still showing through."""
    for q in range(int(-ry), int(ry) + 1):
        for xx in range(-rx, rx + 1):
            d = (xx / float(rx)) ** 2 + (q / ry) ** 2
            if yy + q < 14 or path_zone(x + xx, x + xx, yy + q) != 'lawn' or d > 0.75 + 0.5 * jig((x + xx) // 2, yy + q, 191):
                continue
            c.put(x + xx, GROUND_Y + yy + q, (18, 13, 10, 205 if d < 0.3 else (150 if d < 0.7 else 90)))


def on_the_ground(c, g):
    """What lies IN the ground's own plane, under everything that stands: petals, daisies, rain, blood, the marks people made."""
    run, g0 = g.run, GROUND_Y
    rng = random.Random(900 + run)
    petals(c, run, rng, [t for t in g.meta['trees'] if not (run == 3 and t['x'] < CX)])
    daisies(c, run, rng)
    if run == 3:
        for (x, yy, rx, ry, sd) in ((121, 16, 7, 1.7, 1), (163, 24, 9, 2.0, 2), (138, 36, 11, 2.4, 3), (174, 41, 8, 2.0, 4), (110, 31, 6, 1.7, 5)):
            puddle(c, CX + (x - CX), g0 + yy, rx, ry, sd)
        for (x, yy, rx) in ((37, 35, 11), (50, 31, 13), (71, 20, 12)):
            scorch(c, x, yy, rx, 3.6)
    if run == 2:
        scorch(c, 37, 35, 9, 2.8)
        smear(c, [(133, g0 + 27), (145, g0 + 31), (161, g0 + 34), (180, g0 + 42)], 3.2, 7)
        spatter(c, 134, g0 + 26, 12, 15, rng)
    if run == 3:
        smear(c, [(126, g0 + 41), (133, g0 + 30), (138, g0 + 18), (139, g0 + 10)], 4.0, 7)
        smear(c, [(158, g0 + 33), (166, g0 + 37), (178, g0 + 43)], 3.2, 8)
        smear(c, [(216, g0 + 33), (240, g0 + 27)], 2.6, 9)
        smear(c, [(152, g0 + 19), (149, g0 + 11), (146, g0 + 2)], 3.6, 10)
        for (x, yy, n, sp) in ((134, 11, 10, 12), (152, 21, 14, 14), (128, 27, 12, 14), (158, 33, 12, 15), (181, 43, 8, 10), (248, 28, 8, 11), (68, 43, 8, 11), (19, 43, 6, 11)):
            spatter(c, x, g0 + yy, n, sp, rng)


LAMP_REACH = (62.0, 18.0)                                # how far a lamp's pool of light goes on the ground: columns, rows


def relight(img, plain, meta, run):
    """What still burns in a garden the time of day has already darkened. The ground round a lit lamp, and what stands near it, comes back up to its
    own colours (`plain` = the picture before the time of day was laid over it), warm, in four flat steps whose edges are broken up; the air round
    the lantern glows in three rings. A fire does the same, redder and smaller. Nothing out of their reach changes."""
    if run == 1:
        return
    px, op = img.load(), plain.load()

    def lay(cx, cy, foot, reach, air, top, warm, seed):
        for y in range(max(0, int(cy - air) - 1), SCENE_H):
            for x in range(max(0, int(cx - reach[0]) - 2), min(W, int(cx + reach[0]) + 3)):
                r, gg, b, a = px[x, y]
                if not a:
                    continue
                n = jig(x // 2, y, seed) - 0.5
                ground_d = math.hypot((x - cx) / reach[0], (y - foot) / reach[1])
                air_d = math.hypot((x - cx) / air, (y - cy) / (air * 1.25))
                v = max(1.0 - ground_d, 0.85 * (1.0 - air_d)) + 0.05 * n
                if v <= 0.04:
                    continue
                v = top * (0.20 if v < 0.20 else (0.45 if v < 0.42 else (0.72 if v < 0.66 else 1.0)))
                o = op[x, y]
                lit = (o[0] * warm[0] + warm[3], o[1] * warm[1] + warm[4], o[2] * warm[2])
                px[x, y] = (min(255, int(r + (lit[0] - r) * v)), min(255, int(gg + (lit[1] - gg) * v)), min(255, int(b + (lit[2] - b) * v)), a)

    def glow(cx, cy, rings, col, seed):
        for y in range(max(0, cy - rings[-1][0] - 1), min(SCENE_H, cy + rings[-1][0] + 2)):
            for x in range(max(0, cx - rings[-1][0] - 1), min(W, cx + rings[-1][0] + 2)):
                d = math.hypot(x - cx + 0.5, y - cy + 0.5) + 1.3 * (jig(x // 2, y // 2, seed) - 0.5)
                for (rad, al) in rings:
                    if d <= rad:
                        r, gg, b, a = px[x, y]
                        if a == 0:
                            px[x, y] = (col[0], col[1], col[2], al)
                        elif a == 255:
                            k = al / 255.0
                            px[x, y] = (int(r + (col[0] - r) * k), int(gg + (col[1] - gg) * k), int(b + (col[2] - b) * k), 255)
                        break

    for f in meta.get('fires', []):
        on_grass = f['y'] > GROUND_Y + 8
        if run == 3:
            lay(f['x'], f['y'] - 5, f['y'] + (4 if on_grass else 15), (30.0, 9.0), 17.0, 0.50, (1.05, 0.62, 0.34, 20, 4), 211)
    for lp in meta.get('lamps', []):
        lx, ly, foot = lp['x'], lp['y'], lp['foot']
        lay(lx, ly, foot, LAMP_REACH, 27.0, 0.86 if run == 3 else 0.34, (1.02, 0.80, 0.48, 14, 7), 197)
        glow(lx, ly, ((7, 84), (12, 46), (19, 22)) if run == 3 else ((6, 60), (10, 30), (15, 13)), (255, 196, 104), 199)
        for y in range(ly - 4, ly + 6):                                                          # the glass itself: as bright as it was drawn
            for x in range(lx - 4, lx + 4):
                o = op[x, y]
                if o[3] and o[0] > 200:
                    px[x, y] = o
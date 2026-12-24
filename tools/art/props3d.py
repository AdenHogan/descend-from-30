"""THE SMALL THINGS EVERY BAKED ROOM SHARES — drawn with volume (owner round 48j: "every item needs to have depth and not just be flat 2D. We really need consistency on this across the board").

`tools/art/furn.py` holds the helpers the baked room modules call for the small things — a pendant, a table lamp, a potted plant, a tin, a bin bag, a cardboard box, a stack of books. They were
silhouettes (a lamp shade a filled trapezoid, a plant a handful of sticks, a box a front face with a label), while the furniture library (data/furniture.json) and the corridor props are shaded
solids. Each helper in furn.py now delegates here, to the same kit the library uses (`propkit` shaded cylinders / frustums / spheres / slabs, `corridor_props3d` boxes / sacks / rods / leaves):
a lit left, a shaded right, a visible top or rim, a contact shadow, a selective outline — and the SAME signature and footprint as before, so no room's layout, node or light moves.

Every function draws on the canvas it is given (a room canvas, or the layer `pixlib.setback` hands a piece) through a `propkit.Layer`, so the outline is added once round the whole thing.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import corridor_props3d as CP
import propkit as K
from pixlib import hexc, shade, mix, Canvas, flat_piece

_CORD = hexc('2a2622')


def _rose(c, x):
    """The ceiling rose a flex hangs from."""
    c.hline(x - 2, x + 2, 0, hexc('cfc8b8'))
    c.hline(x - 1, x + 1, 1, hexc('8a8478'))


# ================================================================================================================================ ceiling lights
def pendant(c, x, drop, sc, sd, dome):
    """A pendant: the flex and its rose, a shade lit on the left and shaded on the right with its rim bowed toward us, the bulb glinting under it."""
    L = K.Layer(c)
    lc = L.c
    _rose(lc, x)
    lc.vline(x, 2, drop - 7, _CORD)
    top_ = drop - 6
    K.sphere(lc, x, drop + 2.2, 1.7, 1.6, hexc('f0e6c8'), n=3, lo=0.8, hi=1.1)                    # the bulb under the rim
    if dome:
        # a paper dome: a half sphere, its rim a darker band, a lit seam up the left
        K.sphere(lc, x, drop - 1.0, 7.2, 5.0, sc, n=5, lo=0.62, hi=1.16)
        px = lc.img.load()
        for yy in range(int(drop) + 1, int(drop) + 7):                                                # the lower half is not there
            for xx in range(int(x) - 9, int(x) + 10):
                px[xx, yy] = (0, 0, 0, 0)
        lc.hline(x - 7, x + 6, drop, sd)
        lc.hline(x - 6, x + 5, drop + 1, shade(sd, 0.8))
    else:
        K.frustum(lc, x, top_, drop, 2.2, 7.3, sc, ry_t=0.8, ry_b=1.8, rim=shade(sc, 1.22), n=5, lo=0.6, hi=1.18, band=(sd, 1))
    L.flush()


def bare_bulb(c, x, drop):
    """A bare bulb on a flex: a socket with a ridge, a glass bulb with a highlight."""
    L = K.Layer(c)
    lc = L.c
    lc.vline(x, 0, drop - 4, _CORD)
    K.cyl(lc, x, drop - 3.6, drop - 2.0, 1.7, hexc('6e6e6a'), ry=0.6, n=4)
    lc.hline(x - 1, x + 1, drop - 2, shade(hexc('6e6e6a'), 0.7))
    K.sphere(lc, x, drop + 0.4, 2.5, 2.6, hexc('ece6d0'), n=4, lo=0.72, hi=1.12, gloss=True)
    L.flush()


def flush_light(c, x):
    """A flush ceiling dome: a shallow glass bowl seen from below the rim, a lit left, a darker mounting ring."""
    L = K.Layer(c)
    lc = L.c
    K.sphere(lc, x, 0.5, 8.0, 3.8, hexc('e6e0d0'), n=5, lo=0.62, hi=1.12)
    lc.hline(x - 8, x + 7, 0, hexc('bdb6a4'))
    L.flush()


def tube_light(c, x, w):
    """A fluorescent batten: a steel housing with a lit top edge, the opal lens along its underside, end caps."""
    L = K.Layer(c)
    lc = L.c
    x0, x1 = x - w // 2, x + w // 2
    K.slab(lc, x0, 0, x1, 2, hexc('c9c6bc'), d=0, inset=0, n=4, lo=0.7, hi=1.1)
    lc.hline(x0 + 1, x1 - 1, 3, hexc('eef0ec'))
    for ex in (x0, x1):
        lc.put(ex, 3, hexc('7a7870'))
        lc.vline(ex, 0, 2, hexc('8a8880'))
    L.flush()


# ================================================================================================================================ lamps
def table_lamp(c, x, surface, sc, sd, bc, tall):
    """A table lamp: a turned foot, a stem, a fabric shade (lit left, shaded right, its rim bowed, a darker hem). Same height as before."""
    L = K.Layer(c)
    lc = L.c
    h = 8 if tall else 5
    K.cyl(lc, x, surface - 2.4, surface - 0.6, 2.7, bc, ry=0.9, n=4, lo=0.55, hi=1.25)               # the foot
    CP.rod(lc, (x + 0.5, surface - 2.0), (x + 0.5, surface - 2 - h - 1.5), 0.8, 0.8, bc, n=4)         # the stem
    top = surface - 2 - h - 7
    K.frustum(lc, x, top, top + 6, 3.0, 5.2, sc, ry_t=0.8, ry_b=1.5, rim=shade(sc, 1.2), n=5, lo=0.6, hi=1.18, band=(sd, 1))
    L.flush()
    return top


# ================================================================================================================================ plants, bins, tins, boxes


def mop_bucket(c, cx, base, r, h, col, tip, water=hexc('56665e')):
    """A mop stood in its bucket: tapering plastic with a rolled lip, two moulded rings and a wire handle folded down its front, grey water in it, the mop's head down in the water with its strands
    spread on the top of it, and the pole leaning out over the lip to `tip`, against the wall. The bathroom's and the kitchen's are this one drawing."""
    L = K.Layer(c)
    lc = L.c
    top = base - h
    ry = max(2.0, r * 0.36)
    c.shadow(cx + 1, base + 0.6, r + 3, 1.8, 105)
    K.frustum(lc, cx, top, base - 1, r, r - 1.6, col, ry_t=ry, ry_b=1.3, inner=water, rim=shade(col, 1.36), n=6, lo=0.42, hi=1.3, gloss=True)
    for f in (0.42, 0.78):                                                       # the moulded rings, bowed like the lip
        yy, rr = top + (h - 1) * f, r - 1.6 * f
        for x in range(int(math.ceil(cx - rr)), int(cx + rr)):
            u = (x + 0.5 - cx) / rr
            if abs(u) < 1.0:
                y = int(round(yy + ry * 0.8 * math.sqrt(1.0 - u * u)))
                lc.put(x, y, shade(col, 0.62 - 0.12 * max(0.0, u)))
                lc.put(x, y + 1, shade(col, 1.18 - 0.5 * max(0.0, u + 0.2)))
    mx, my, mrx, mry = cx, top + 0.35, r - 0.9, ry - 0.75
    for x in range(int(cx - mrx * 0.7), int(cx - mrx * 0.1)):                    # the light on the water
        lc.put(x, int(my - mry * 0.35), shade(water, 1.45))
    foot = (cx - 0.12 * r, top + 6.0)
    at = lambda y: foot[0] + (tip[0] - foot[0]) * (foot[1] - y) / (foot[1] - tip[1])     # where the pole is on row y

    def mop(d):
        s = at(my)
        for k in range(-4, 5):                                                   # the strands, floating out from under the pole
            sx = s + k * mrx * 0.17
            if abs(sx + 0.5 - cx) < mrx - 0.6:
                d.vline(int(sx), int(my + 0.2 * abs(k) - 0.6), int(my + mry), hexc('d8d0b4') if k % 2 else hexc('a49c84'))
        CP.rod(d, (at(my + 1.0), my + 1.0), (at(my - 2.2), my - 2.2), 1.5, 1.2, hexc('8c8f92'), lo=0.5, hi=1.35)      # the collar the strands hang from
        CP.rod(d, foot, tip, 0.95, 0.9, hexc('b8935c'), lo=0.5, hi=1.35)
    K.into(lc, mx, my, mrx, mry, mop, dark=0.62)
    wire, ear = hexc('9a9ea2'), hexc('4a4d52')
    for i in range(int(2 * r) - 1):                                              # the wire handle, dropped against the front
        u = -1.0 + 2.0 * (i + 0.5) / (2 * r - 1)
        y = top + 1.4 + (h * 0.42) * (1.0 - u * u) ** 0.8
        lc.put(int(cx + u * (r - 0.5)), int(y), wire if u < 0.2 else shade(wire, 0.75))
    lc.put(int(cx - r), int(top + 1), ear); lc.put(int(cx + r - 1), int(top + 1), ear)
    L.flush()


def ice_bucket(c, cx, base, turned=0.0):
    """Champagne on ice: a gilt bucket on a slender three-legged stand, ice heaped in its mouth, the bottle's neck leaning out of it in its foil, a folded napkin over the lip. Searched (`turned`),
    the bottle has been pushed over to the other side of the ice."""
    L = K.Layer(c)
    lc = L.c
    gold = hexc('c99a34')
    c.shadow(cx, base + 0.5, 9, 1.8, 110)
    rim, r, h = base - 24, 6.6, 9
    CP.rod(lc, (cx, rim + h), (cx, base - 3), 0.7, 0.6, shade(gold, 0.55), n=4)              # the leg behind
    for side in (-1, 1):
        CP.rod(lc, (cx + side * 4.4, rim + h - 1), (cx + side * 5.6, base - 6), 0.8, 0.7, shade(gold, 1.0 if side < 0 else 0.72), n=4)
        CP.rod(lc, (cx + side * 5.6, base - 6), (cx + side * 7.4, base - 0.4), 0.8, 0.8, shade(gold, 1.0 if side < 0 else 0.72), n=4)
    lc.hline(int(cx - 5), int(cx + 4), base - 7, shade(gold, 0.62)); lc.hline(int(cx - 5), int(cx + 4), base - 8, shade(gold, 1.15))      # the stretcher
    K.frustum(lc, cx, rim, rim + h, r, r - 2.0, gold, ry_t=2.5, ry_b=1.5, inner=hexc('3c4a52'), rim=shade(gold, 1.5), n=6, lo=0.40, hi=1.5, gloss=True, band=(shade(gold, 0.8), 2))
    mx, my, mrx, mry = cx, rim + 0.35, r - 0.9, 1.75

    def bottle(d):
        glass, foil = hexc('2c5236'), hexc('d8b04a')
        s = 1.0 - 2.5 * turned
        CP.rod(d, (cx - 0.6 * s, rim + 6), (cx + 1.6 * s, rim - 5.0), 2.1, 1.9, glass, lo=0.42, hi=1.6)       # its shoulders just clear of the ice
        CP.rod(d, (cx + 1.6 * s, rim - 5.0), (cx + 2.8 * s, rim - 11.0), 1.5, 1.0, foil, lo=0.5, hi=1.4)       # the neck in its foil
        CP.rod(d, (cx + 2.8 * s, rim - 11.0), (cx + 3.0 * s, rim - 12.6), 1.3, 1.2, shade(foil, 0.9))          # the cork under its cage
    K.into(lc, mx, my, mrx, mry, bottle, dark=0.6)
    for (dx, dy, rr) in ((-3.6, -0.3, 1.5), (-1.9, 0.7, 1.3), (4.0, 0.0, 1.3), (2.4, 1.0, 1.2), (0.4, 1.3, 1.2)):      # the ice, packed round it
        K.sphere(lc, cx + dx, rim + dy, rr, rr * 0.8, hexc('c4dce4'), n=4, lo=0.7, hi=1.2)
    for k in range(4):                                                                                  # the napkin over the lip, three folds
        lc.vline(int(cx - 6 + k), int(rim + 0.6 + (0.6 if k else 0)), int(rim + 7 - (k == 0)), (hexc('f2ece0'), hexc('d6cdbc'), hexc('f2ece0'), hexc('c4baa8'))[k])
    L.flush()


def tin(c, cx, base, r, h, body, label, lid, open_col, handle):
    """A tin / paint can: a cylinder lit on the left, a label band that follows its curve, a rolled seam top and bottom, a lid (or open, with the paint inside), a wire handle."""
    L = K.Layer(c)
    lc = L.c
    ry = max(1.0, r * 0.4)
    top = base - h
    c.shadow(cx + 1, base + 1, r + 2, 1.5, 100)
    K.cyl(lc, cx, top, base - 1, r, body, ry=ry, cap=True, cap_col=shade(lid, 0.9) if open_col is None else shade(lid, 0.8), inner=open_col, n=5, lo=0.5, hi=1.3)
    if label is not None:
        lt_ = top + max(2, h // 3)
        lh = max(2, h // 3)
        for x in range(int(cx - r), int(cx + r)):
            u = (x + 0.5 - cx) / float(r)
            if abs(u) > 1.0:
                continue
            nz = math.sqrt(1.0 - u * u)
            col = shade(label, 1.12 - 0.5 * max(0.0, u + 0.35))
            for yy in range(lt_, lt_ + lh + 1):
                lc.put(x, yy, col)
    for x in range(int(cx - r), int(cx + r)):                                    # the rolled seams
        u = (x + 0.5 - cx) / float(r)
        if abs(u) <= 1.0:
            lc.put(x, top + 1, shade(body, 1.3 - 0.6 * max(0.0, u + 0.3)))
            lc.put(x, base - 2, shade(body, 0.7))
    if handle:
        hc = hexc('6a6e70')
        lc.line(cx - r, int(top), cx - r + 2, int(top - ry - 3), hc)
        lc.line(cx - r + 2, int(top - ry - 3), cx + r - 2, int(top - ry - 3), hc)
        lc.line(cx + r - 2, int(top - ry - 3), cx + r, int(top), hc)
    L.flush()


def bin_bag(c, cx, base, w, h, knot, split, seed):
    """A tied black bin bag: corridor_props3d.sack (the same bag the corridor sets out by a door), split open with a can and paper spilling for the torn one."""
    c.shadow(cx, base + 1, w / 2.0 + 3, 2, 110)
    L = K.Layer(c)
    lc = L.c
    CP.sack(lc, cx, base, w, h, seed=seed, tilt=0.0)
    px = lc.img.load()                                                    # the corridor's bag has a cool sheen; a room's bag is plain black plastic: pull the blue out
    for yy in range(lc.img.height):
        for xx in range(lc.img.width):
            r_, g_, b_, a_ = px[xx, yy]
            if a_:
                lum = 0.3 * r_ + 0.59 * g_ + 0.11 * b_
                px[xx, yy] = (int(lum + (r_ - lum) * 0.35), int(lum + (g_ - lum) * 0.35), int(lum + (b_ - lum) * 0.35), a_)
    if split:
        sy = base - h // 3
        lc.poly([(cx + 1, sy - 3), (cx + w // 3, sy - 1), (cx + w // 4, sy + 3)], hexc('141312'))
        K.cyl(lc, cx + 5, sy, sy + 3, 1.8, hexc('b0453a'), ry=0.7, n=4)                  # a can fallen out
    L.flush()
    if split:
        K.slab(c, cx - 1, base, cx + 3, base + 1, hexc('d8d2c2'), d=1, inset=0, n=3)     # paper


def cardboard_box(c, x0, x1, top, base, label=True, col=hexc('a88a5c'), seed=1):
    """The FRONT of a packed cardboard box, for a piece that is set back (pixlib.setback gives it its side and its top; `box_top` draws the taped flaps on that): the board's bands, its lit upper edge,
    a hand hole, a crease, a packing label. (Round 59: it had a side and a top of its own as well, so in the room both its sides were seen at once.)"""
    rng = random.Random(seed)
    n = float(max(1, base - top))
    for y in range(top, base + 1):
        k = 1.06 - 0.20 * (y - top) / n
        for x in range(x0, x1 + 1):
            c.put(x, y, shade(col, k * (1.0 if (x - x0) % 5 else 0.965)))
    c.hline(x0, x1, top, shade(col, 1.26)); c.hline(x0, x1, base, shade(col, 0.60))
    c.vline(x0, top, base, shade(col, 1.10)); c.vline(x1, top, base, shade(col, 0.74))
    mx, hy = (x0 + x1) // 2, top + min(4, (base - top) // 2 - 1)
    c.hline(mx - 2, mx + 1, hy, shade(col, 0.42)); c.hline(mx - 2, mx + 1, hy + 1, shade(col, 0.56)); c.hline(mx - 2, mx + 1, hy + 2, shade(col, 1.16))      # the hand hole
    y = top + (base - top) * 2 // 3
    if label:
        c.rect(x0 + 3, y - 2, x0 + 10, y + 2, hexc('ece4cc')); c.hline(x0 + 3, x0 + 10, y + 3, shade(col, 0.6))
        c.hline(x0 + 4, x0 + 9, y - 1, hexc('9a927e')); c.hline(x0 + 4, x0 + 7, y + 1, hexc('9a927e'))
    for _ in range(3 if base - top > 12 else 0):                                 # scuffs
        x = rng.randrange(x0 + 2, x1 - 4)
        c.hline(x, x + 2, rng.randrange(top + 8, base - 1), shade(col, 0.84))


def box_top(c, tf, x0, x1, col=hexc('a88a5c')):
    """The shut flaps on the top of that box once it has come forward (pixlib.TopFace): the seam along the middle, brown tape over it."""
    y = tf.row(0.5)
    c.hline(tf.x_at(x0, y), tf.x_at(x1, y), y, hexc('8f6a3a')); c.hline(tf.x_at(x0, y - 1), tf.x_at(x1, y - 1), y - 1, hexc('c9a468'))


def book_stack(c, x0, top_y, widths, cols):
    """Books lying flat in a stack whose top rests at top_y: each a lit cover edge, the paper block (pale, ruled), a dark under-cover, the top one with its cover seen from above."""
    L = K.Layer(c)
    lc = L.c
    n = len(widths)
    for i, (w_, col) in enumerate(zip(widths, cols)):
        y = top_y - 3 - i * 3
        x = x0 + (i % 2) * 2
        lc.hline(x, x + w_, y, shade(col, 1.22))                                    # the upper cover's edge
        pages = hexc('e0d6bc')
        lc.hline(x + 1, x + w_ - 1, y + 1, pages)                                   # the paper block
        lc.put(x + w_ - 1, y + 1, shade(pages, 0.8))
        lc.hline(x, x + w_, y + 2, shade(col, 0.66))                                # the lower cover
        lc.vline(x, y, y + 2, shade(col, 1.0))                                      # the spine
        lc.vline(x + w_, y, y + 2, shade(col, 0.55))
        lc.put(x + 2, y + 1, shade(col, 0.8)) if w_ > 8 else None                    # a band across the spine
        if i == n - 1:                                                                # the top book shows its cover
            lc.hline(x + 1, x + w_ - 1, y - 1, shade(col, 1.35))
            lc.hline(x + 2, x + w_ - 2, y - 2, shade(col, 1.1)) if w_ > 6 else None
    L.flush()


# ================================================================================================================================ a bearskin rug
def bearskin(c, pelt, head, eye, nose, seed=5):
    """A bearskin rug on the boards: a pelt with a rolled, shadowed edge (it has thickness), fur laid in short strokes that run away from the head, a paler belly line, the head a raised dome
    (lit upper left) with ears, a snout, a dark nose and glass eyes. `pelt` / `head` = polygon points; `eye` / `nose` = pixels."""
    from PIL import Image, ImageDraw
    rng = random.Random(seed)
    W_, H_ = c.img.size

    def mask_of(pts):
        im = Image.new('L', (W_, H_), 0)
        ImageDraw.Draw(im).polygon(pts, fill=255)
        return im.load()
    pm, hm = mask_of(pelt), mask_of(head)
    fur = hexc('9a7450')
    tn = K.tones(fur, 6, 0.46, 1.30)
    xs = [p[0] for p in pelt + head]
    ys = [p[1] for p in pelt + head]
    x0, x1, y0, y1 = min(xs) - 2, max(xs) + 2, min(ys) - 2, max(ys) + 3
    inside = lambda m, x, y: 0 <= x < W_ and 0 <= y < H_ and m[x, y] > 0
    # the thickness: the pelt's lower edge casts a dark rim one row below it
    for y in range(y1, y0, -1):
        for x in range(x0, x1):
            if inside(pm, x, y - 1) and not inside(pm, x, y) and not inside(hm, x, y):
                c.put(x, y, shade(fur, 0.34))
    cx = (min(p[0] for p in pelt) + max(p[0] for p in pelt)) / 2.0
    for y in range(y0, y1):
        for x in range(x0, x1):
            if not inside(pm, x, y):
                continue
            d = 0                                                               # steps in from the edge (up to 3)
            while d < 3 and all(inside(pm, x + dx, y + dy) for dx, dy in ((-d - 1, 0), (d + 1, 0), (0, -d - 1), (0, d + 1))):
                d += 1
            lam = 0.30 + 0.09 * d + 0.12 * math.sin(x * 0.55 + seed) * math.cos(y * 1.3)       # the pelt swells toward its middle
            lam += 0.12 * (1.0 if (x * 3 + y * 7) % 5 == 0 else (-0.12 if (x * 5 + y * 3) % 4 == 0 else 0.0))   # fur strokes: a lighter and a darker tick
            if abs(y - (y0 + y1) / 2.0) < 1.6:
                lam += 0.14                                                     # the paler spine
            if rng.random() < 0.05:
                lam += 0.18
            c.put(x, y, K._pick(tn, min(0.98, max(0.02, lam))))
    for k in range(int((x1 - x0) * 0.8)):                                       # a few long hairs lying over the edge
        x = rng.randint(x0, x1 - 1)
        y = rng.randint(y0, y1 - 1)
        if inside(pm, x, y) and not inside(pm, x, y + 1):
            c.put(x, y + 1, tn[3])
    # the head: a raised dome
    hx = [p[0] for p in head]
    hy = [p[1] for p in head]
    hcx, hcy = (min(hx) + max(hx)) / 2.0, (min(hy) + max(hy)) / 2.0
    hrx, hry = (max(hx) - min(hx)) / 2.0 + 0.5, (max(hy) - min(hy)) / 2.0 + 0.5
    for y in range(int(hcy - hry) - 1, int(hcy + hry) + 3):
        for x in range(int(hcx - hrx) - 1, int(hcx + hrx) + 2):
            if not inside(hm, x, y):
                continue
            u, v = (x + 0.5 - hcx) / hrx, (y + 0.5 - hcy) / hry
            nz = math.sqrt(max(0.0, 1.0 - min(1.0, u * u + v * v)))
            lam = max(0.0, K.LX * u + K.LY * v + K.LZ * nz)
            c.put(x, y, K._pick(tn, 0.12 + 0.62 * lam + (0.10 if (x * 5 + y * 3) % 4 == 0 else 0.0)))
    K.sphere(c, hcx - hrx * 0.55, hcy - hry * 0.75, 1.9, 1.9, fur, n=5, lo=0.4, hi=1.2)          # the ears
    K.sphere(c, hcx + hrx * 0.45, hcy - hry * 0.85, 1.9, 1.9, fur, n=5, lo=0.4, hi=1.2)
    K.sphere(c, hcx + hrx * 0.62, hcy + hry * 0.2, hrx * 0.42, hry * 0.5, hexc('b8946a'), n=5)      # the snout
    c.put(nose[0], nose[1], hexc('1a1410')); c.put(nose[0] - 1, nose[1], hexc('2a2018'))
    c.put(eye[0], eye[1], hexc('120e0a')); c.put(eye[0], eye[1] - 1, hexc('d9cfb8'))


# ================================================================================================================================ chest of drawers
def chest(c, x0, x1, top, base, P, drawers, open_row, knobs, legs, dark):
    """A chest of drawers / sideboard against the wall (the baked rooms' `furn.chest`, SAME footprint and drawer rows as before so no node or opening moves): a polished top with a lit
    front edge and a lip, a shadow under it, raised-panel drawer fronts (a lit top / left bevel, a shaded bottom / right one, wood grain along the front), bail pulls, bracket feet that
    are lit on the left and shaded on the right; an `open_row` drawer stands pulled out with its dark gap above and its own shadow. Returns the drawer fronts, top one first: (x0, y0, x1, y1)."""
    b, lt, dk, out = P
    c.shadow((x0 + x1) // 2, base + 1, (x1 - x0) // 2 + 2, 2, 100)
    c.rect(x0 - 1, top, x1 + 1, top + 2, shade(lt, 1.08))                                   # the top: a polished slab, two rows thick (the set-back pass lights it as a surface)
    c.hline(x0 - 1, x1 + 1, top, out)
    c.hline(x0, x1, top + 1, shade(lt, 1.28))                                                # its lit front edge
    c.hline(x0 - 1, x1 + 1, top + 2, shade(lt, 0.82))                                        # the lip's underside
    c.put(x0 - 1, top + 1, shade(lt, 1.2)); c.put(x1 + 1, top + 1, shade(dk, 1.0))
    foot = 3 if legs else 0
    c.box(x0, top + 3, x1, base - foot, b, out)                                              # the carcass
    c.vline(x0 + 1, top + 4, base - foot - 1, shade(lt, 0.96))                               # lit left edge, shaded right
    c.vline(x1 - 1, top + 4, base - foot - 1, shade(dk, 1.0))
    c.hline(x0 + 1, x1 - 1, top + 4, dk)                                                     # the shadow under the top
    c.hline(x0 + 1, x1 - 1, top + 5, shade(dk, 1.15))
    h = (base - foot - top - 5) // drawers
    fronts = []
    for i in range(drawers):
        y0 = top + 5 + i * h
        y1 = y0 + h - 2
        fronts.append((x0 + 1, y0 + 2, x1 - 1, y1 + 1) if i == open_row else (x0 + 2, y0, x1 - 2, y1))
        if i == open_row:
            c.rect(x0 + 2, y0, x1 - 2, y0 + 1, dark)                                         # the gap the drawer came out of
            c.box(x0 + 1, y0 + 2, x1 - 1, y1 + 1, b, out)
            c.hline(x0 + 2, x1 - 2, y0 + 3, lt)
            c.hline(x0 + 2, x1 - 2, y1 + 2, shade(dk, 0.7))                                  # its shadow on the drawer below
            front = (y0 + 4, y1)
        else:
            c.box(x0 + 2, y0, x1 - 2, y1, b, dk)
            c.hline(x0 + 3, x1 - 3, y0 + 1, lt)
            front = (y0 + 2, y1 - 1)
        fy0, fy1 = front                                                                      # the raised panel on the drawer front
        if fy1 - fy0 >= 2 and x1 - x0 > 12:
            c.rect(x0 + 4, fy0, x1 - 4, fy1, shade(b, 1.06))
            c.hline(x0 + 4, x1 - 4, fy0, shade(lt, 1.12)); c.vline(x0 + 4, fy0, fy1, shade(lt, 1.05))
            c.hline(x0 + 4, x1 - 4, fy1, shade(dk, 0.95)); c.vline(x1 - 4, fy0, fy1, shade(dk, 0.95))
            rng = random.Random(x0 * 31 + y0)
            for _ in range(max(1, (fy1 - fy0) // 2)):                                         # grain along the front
                gy = rng.randint(fy0 + 1, max(fy0 + 1, fy1 - 1))
                gx = rng.randint(x0 + 6, max(x0 + 6, x1 - 12))
                for j in range(rng.randint(3, 6)):
                    if gx + j < x1 - 5:
                        c.put(gx + j, gy, shade(b, 0.92) if (gy + j) % 2 else shade(lt, 1.0))
        my = (y0 + y1) // 2 + (1 if i == open_row else 0)
        pulls = ((x0 + 6, x0 + 9), (x1 - 9, x1 - 6)) if x1 - x0 > 24 else (((x0 + x1) // 2 - 1, (x0 + x1) // 2 + 1),)
        for (a, z) in pulls:                                                                  # a bail pull: a lit bar on two dark posts
            c.hline(a, z, my, knobs)
            c.hline(a, z, my - 1, shade(knobs, 1.3))
            c.put(a - 1, my, shade(knobs, 0.5)); c.put(z + 1, my, shade(knobs, 0.5))
            c.hline(a, z, my + 1, shade(knobs, 0.45))                                         # its shadow on the drawer
    if legs:
        for fx in (x0 + 1, x1 - 3):                                                           # bracket feet: lit on the left, shaded on the right
            c.rect(fx, base - 2, fx + 2, base, out)
            c.vline(fx, base - 2, base - 1, shade(lt, 0.9)); c.put(fx + 1, base - 2, shade(b, 0.9)); c.put(fx + 2, base - 1, shade(dk, 0.7))
    return fronts


# ================================================================================================================================ cabinet doors
def door_slab(c, x0, y0, x1, y1, door, lt, dk, shaker=False):
    """A cabinet door — the ONE drawing the furniture library's kitchen units (`furn_kitchen._door_slab`) and the baked kitchen's wall / base cupboards share: a flat-fronted door is not one
    colour (lit toward the top, a hair darker at the foot, a faint fleck of grain, a second soft bevel row inside the edge), a shaker door is a frame with an inset panel; both have a lit
    top / left edge and a shaded bottom / right edge."""
    c.rect(x0, y0, x1, y1, door)
    if not shaker and x1 - x0 >= 6 and y1 - y0 >= 8:
        h = y1 - y0
        for yy in range(y0, y1 + 1):
            f = (yy - y0) / float(max(1, h))
            c.hline(x0, x1, yy, shade(door, 1.05 - 0.10 * f))
        for k, yy in enumerate(range(y0 + 5, y1 - 2, 7)):
            c.hline(x0 + 2 + (k * 5) % 5, min(x1 - 2, x0 + 4 + (k * 5) % 5), yy, shade(door, 0.95))
        c.hline(x0 + 1, x1 - 1, y0 + 1, shade(lt, 0.98))
        c.vline(x1 - 1, y0 + 1, y1 - 1, shade(dk, 1.08))
    c.hline(x0, x1, y0, lt)
    c.vline(x0, y0, y1, lt)
    c.hline(x0, x1, y1, dk)
    c.vline(x1, y0, y1, dk)
    if shaker and x1 - x0 >= 8 and y1 - y0 >= 9:
        c.rect(x0 + 2, y0 + 2, x1 - 2, y1 - 2, shade(door, 0.94))
        c.hline(x0 + 2, x1 - 2, y1 - 2, lt)
        c.vline(x1 - 2, y0 + 2, y1 - 2, lt)
        c.hline(x0 + 2, x1 - 2, y0 + 2, dk)
        c.vline(x0 + 2, y0 + 2, y1 - 2, dk)


# ================================================================================================================================ a hanging copper pot
def copper_pot(c, x, rail_y, r):
    """A copper pan hung from a rail by its handle's hook: a rounded body lit on the upper left with a bright glint, a darker rolled rim, a dark inside showing at the lip, a short handle."""
    cy = rail_y + 4 + r
    L = K.Layer(c)
    lc = L.c
    lc.vline(x, rail_y, rail_y + 4, hexc('3a3a36'))                                          # the hook
    K.sphere(lc, x, cy + 1, r, r * 0.92, hexc('b8703a'), n=6, lo=0.52, hi=1.3, gloss=True)
    lc.hline(x - r + 1, x + r - 1, cy - r + 1, hexc('4a2a18'))                                # the lip, dark inside
    lc.hline(x - r + 2, x + r - 2, cy - r, hexc('d8904a'))
    lc.rect(x + r, cy - 1, x + r + 3, cy, hexc('6a4a30'))                                     # the handle
    L.flush()


# ================================================================================================================================ toilet paper
CARD = hexc('b08a5c')                 # the cardboard tube


def _roll_tones(paper):
    return K.tones(paper, 5, 0.66, 1.1)


def toilet_roll(c, x, y, paper=hexc('ece6d6'), sheet=0.3):
    """A roll on a wall holder, seen from the front and a little above (owner round 48k: "that toilet roll is flat. it needs to be an object"): a chrome bracket off a wall plate, a
    cylinder of paper lying along the wall — lit along its top, shaded under, wraps showing — its END facing the room as a disc with the rings of the paper round a hollow cardboard
    tube (what makes it read as a roll), and the sheet hanging down the wall off the front: perforations, a ragged tear, a little shadow on the wall. `sheet` 0..1 = how much is pulled
    off (the searched roll unrolls: the toilet's own animation draws this at 0 .. 1). (x, y) = the top-left of the roll's body; 7 + 3 px wide, 10 tall, the sheet below it."""
    L = K.Layer(c)
    lc = L.c
    bw, d = 7, 10
    tn = _roll_tones(paper)
    ln = int(round(4 + 11 * max(0.0, min(1.0, sheet))))                                       # the hanging sheet, in rows
    c.shadow(x + bw / 2.0 + 1, y + d + ln, bw * 0.6, 1.2, 70)                                    # on the wall under the sheet
    CH, CD = hexc('aab0b2'), hexc('6e7478')
    lc.rect(x - 3, y + 2, x - 2, y + d - 2, CD)                                               # the plate on the wall…
    lc.vline(x - 3, y + 2, y + d - 2, CH)
    lc.hline(x - 1, x, y + d // 2, CD)                                                        # …and the arm into the tube
    lc.hline(x - 1, x, y + d // 2 - 1, CH)
    for j in range(d):                                                                       # the body: a horizontal cylinder, light from above
        u = (j + 0.5 - d / 2.0) / (d / 2.0)
        nz = math.sqrt(max(0.0, 1.0 - u * u))
        lam = max(0.0, -0.45 * u + 0.78 * nz)
        col = K._pick(tn, 0.10 + 0.95 * lam)
        for i in range(bw):
            lc.put(x + i, y + j, col)
    for j in (3, 6):                                                                         # wraps along the roll
        lc.hline(x + 1, x + bw - 1, y + j, shade(paper, 0.86 if j == 3 else 0.7))
    lc.vline(x, y + 1, y + d - 2, shade(paper, 0.82))                                         # the holder end, in shade
    ex, ey = x + bw + 0.4, y + d / 2.0                                                        # the end disc, facing the room
    K.ell(lc, ex, ey, 2.7, d / 2.0, shade(paper, 1.08))
    K.ell(lc, ex, ey, 1.9, d / 2.0 - 1.5, shade(paper, 0.86))                                 # the rings of paper round the tube…
    K.ell(lc, ex + 0.1, ey, 1.2, 2.0, CARD)                                                   # …the cardboard tube…
    K.ell(lc, ex + 0.2, ey, 0.7, 1.2, hexc('3a2a1c'))                                         # …and the hole through it
    sx0, sx1 = x + 1, x + bw - 1
    top_ = y + d - 2
    for r in range(ln):                                                                      # the sheet off the front of the roll, down the wall
        t = r / float(max(1, ln - 1))
        base = shade(paper, 0.80 + 0.17 * min(1.0, r / 2.0) - 0.05 * t)
        for i in range(sx0, sx1 + 1):
            lc.put(i, top_ + r, base)
        lc.put(sx0, top_ + r, shade(paper, 0.98))
        lc.put(sx1, top_ + r, shade(paper, 0.7))
        if r in (5, 11) and r < ln - 1:                                                       # the perforations
            for i in range(sx0 + 1, sx1, 2):
                lc.put(i, top_ + r, shade(paper, 0.68))
    if ln > 2:
        for i in range(sx0, sx1 + 1):                                                         # the torn end: ragged
            if (i + ln) % 3 == 0:
                lc.put(i, top_ + ln - 1, (0, 0, 0, 0))
        lc.hline(sx0, sx1, top_ + ln - 2, shade(paper, 1.06))
    L.flush()


def spare_roll(c, cx, base, paper=hexc('ece6d6')):
    """A spare roll standing on its end (on a cistern, on a shelf): a short cylinder, wraps showing, the cardboard tube hollow at the top."""
    L = K.Layer(c)
    lc = L.c
    tn = _roll_tones(paper)
    c.shadow(cx, base + 0.4, 4.2, 1.1, 90)
    K.cyl(lc, cx, base - 7.0, base - 0.6, 3.4, paper, ry=1.4, cap=True, cap_col=shade(paper, 1.06), n=5, lo=0.66, hi=1.1, inner=CARD)
    for yy in (base - 5, base - 3):
        for x in range(int(cx - 3), int(cx + 3)):
            u = (x + 0.5 - cx) / 3.4
            if abs(u) <= 1.0:
                lc.put(x, yy, shade(paper, 1.0 - 0.34 * (u + 1.0) * 0.5 - 0.12))
    L.flush()


def roll_stack(c, x, base, n=3, paper=hexc('d8d2c2')):
    """Spare rolls stacked against the wall: two on the floor, one on top (n = 1..3)."""
    spots = [(0, 0), (8, 0), (4, -6)][:n]
    for (dx, dh) in spots:
        spare_roll(c, x + dx + 3, base + dh, paper)


# ================================================================================================================================ things let INTO a worktop (pixlib.TopFace)
def basin(c, tf, x0, x1, t0=0.1, t1=0.92, metal=hexc('9aa1a3'), inside=hexc('5f6b6a'), plug=False):
    """A basin let into a worktop, looked down into from the front (round 59: the sinks were a strip on the front lip, or stood up on the back edge): a rim all round, the far wall and the
    wall away from us in shade, the bottom / the water in it, a glint. The same drawing for a steel sink and a china one: only the colours differ."""
    rs = tf.rows(t0, t1)
    lt = shade(metal, 1.24)
    for y in rs:
        c.hline(tf.x_at(x0, y), tf.x_at(x1, y), y, metal)
    if len(rs) < 3:
        return
    far, near = rs[0], rs[-1]
    c.hline(tf.x_at(x0, far), tf.x_at(x1, far), far, lt)                                            # the rim: far edge, near edge
    hole = rs[1:-1]
    left_turns = (x0 + x1) / 2.0 <= tf.vpx                                                          # which inner side wall we see: the one away from the room's middle
    wall_rows = max(1, int(round(len(hole) * 0.36)))
    for i, y in enumerate(hole):
        a, b = tf.x_at(x0, y) + 1, tf.x_at(x1, y) - 1
        c.hline(a, b, y, shade(inside, 0.62) if i < wall_rows else inside)                          # the far wall falls away from the light; then the bottom
        if left_turns:
            c.put(a, y, shade(inside, 0.80 if i >= wall_rows else 0.52)); c.put(b, y, shade(inside, 0.50))
        else:
            c.put(b, y, shade(inside, 0.80 if i >= wall_rows else 0.52)); c.put(a, y, shade(inside, 0.50))
        if i == wall_rows and b - a > 7:                                                            # the light on the water / the glaze
            c.hline(a + 2, a + 2 + max(1, (b - a) // 5), y, shade(inside, 1.34))
    if plug and len(hole) > wall_rows + 1:
        y = hole[-2] if len(hole) > wall_rows + 2 else hole[-1]
        px_ = tf.x_at((x0 + x1) / 2.0, y)
        c.hline(px_ - 1, px_ + 1, y, shade(inside, 0.55)); c.put(px_, y, shade(inside, 0.3))
    c.hline(tf.x_at(x0, near), tf.x_at(x1, near), near, lt)
    c.put(tf.x_at(x1, near), near, metal)
    for y in rs[1:]:
        c.put(tf.x_at(x0, y), y, lt); c.put(tf.x_at(x1, y), y, metal)


def drainer(c, tf, x0, x1, t0=0.1, t1=0.92, metal=hexc('9aa1a3')):
    """The ribbed draining board beside a basin: its grooves run back to the wall, toward the room's vanishing point."""
    rs = tf.rows(t0, t1)
    for y in rs:
        a, b = tf.x_at(x0, y), tf.x_at(x1, y)
        c.hline(a, b, y, metal)
        c.put(b, y, shade(metal, 0.72))
    for gx in range(int(x0) + 2, int(x1) - 1, 3):
        for y in rs[1:-1] or rs:
            c.put(tf.x_at(gx, y), y, shade(metal, 0.74)); c.put(tf.x_at(gx + 1, y), y, shade(metal, 1.16))
    if rs:
        c.hline(tf.x_at(x0, rs[0]), tf.x_at(x1, rs[0]), rs[0], shade(metal, 1.2))
        c.hline(tf.x_at(x0, rs[-1]), tf.x_at(x1, rs[-1]), rs[-1], shade(metal, 1.24))


def mixer_tap(c, x, y, h=9, reach=5, metal=hexc('9aa1a3'), hot=True):
    """A swan-neck mixer standing on the worktop at (x, y = its foot's row), its spout out over the basin (reach > 0 = to the right). Returns the spout's tip."""
    s_ = 1 if reach > 0 else -1
    lt, dk = shade(metal, 1.28), shade(metal, 0.66)
    c.hline(x - 1, x + 2, y, shade(metal, 0.42))                                                    # its own shade on the worktop
    c.rect(x - 1, y - 1, x + 2, y - 1, dk); c.hline(x - 1, x + 1, y - 2, metal)                     # the base plate
    c.vline(x, y - h + 1, y - 2, lt); c.vline(x + 1, y - h + 1, y - 2, dk)                          # the neck, a lit side and a shaded one
    x1 = x + (reach if s_ > 0 else reach + 1)
    c.hline(min(x + (0 if s_ > 0 else 1), x1), max(x + (0 if s_ > 0 else 1), x1), y - h, lt)        # over
    c.hline(min(x + s_ + (0 if s_ > 0 else 1), x1), max(x + s_ + (0 if s_ > 0 else 1), x1), y - h + 1, dk)
    c.put(x1, y - h + 1, metal); c.put(x1, y - h + 2, dk)                                           # and down
    c.put(x - 1, y - 2, hexc('b84a3a') if hot else lt); c.put(x + 2, y - 2, hexc('3a6ab8') if hot else metal)      # hot and cold, standing on the plate
    return (x1, y - h + 2)


def plate_rack(c, x0, x1, y, plates=(hexc('ece6d4'), hexc('d4ccb8'))):
    """Plates standing on edge in a wire rack, feet on row y."""
    wire = hexc('6d7476')
    c.hline(x0, x1, y, shade(wire, 0.55))                                                           # its shade on the drainer
    for i, px_ in enumerate(range(x0 + 1, x1, 2)):
        col = plates[i % len(plates)]
        c.vline(px_, y - 5, y - 1, col); c.put(px_, y - 6, shade(col, 0.86)); c.put(px_, y - 1, shade(col, 0.7))
    c.hline(x0, x1, y - 1, wire); c.hline(x0, x1, y - 3, shade(wire, 1.2))
    c.vline(x0, y - 4, y, wire); c.vline(x1, y - 4, y, shade(wire, 0.75))


def hob_ring(c, tf, x, t, r=3, plate=hexc('2a2826')):
    """A cooker's ring lying in the hob: an ellipse in the plane of the top (the deeper the top is drawn, the rounder it looks), its rim catching the light. Returns its middle."""
    y = tf.row(t)
    cx = tf.x_at(x, y)
    deep = (tf.front - tf.back) >= 10
    ry = 2 if deep and r >= 4 else 1
    for dy in range(-ry, ry + 1):
        if y + dy >= int(tf.front):
            continue
        hw = int(round(r * math.sqrt(max(0.0, 1.0 - (dy / (ry + 0.55)) ** 2))))
        c.hline(cx - hw, cx + hw, y + dy, hexc('56514a') if dy < 0 else hexc('4a4640'))
        if abs(dy) < ry or ry == 1 and dy == 0:
            c.hline(cx - hw + 1, cx + hw - 1, y + dy, shade(plate, 0.75))
    return cx, y


def plate_stack(c, cx, base, r=5, n=4, china=hexc('ddd7c8')):
    """Washed plates stacked flat on the drainer: their edges one over another, the top one seen from a little above."""
    c.hline(int(cx - r), int(cx + r) + 1, base + 1, shade(hexc('9aa1a3'), 0.6))
    for k in range(n):
        y = base - k
        c.hline(int(cx - r) + (k % 2), int(cx + r) - (1 if k % 3 == 1 else 0), y, shade(china, (0.72, 0.98)[k % 2]))
    K.ell(c, cx + 0.5, base - n + 0.5, r + 0.4, 1.5, china)
    K.ell(c, cx + 0.5, base - n + 0.6, r - 1.6, 0.8, shade(china, 0.84))


def chrome_lid(c, tf, x, t, r=8):
    """The domed lid over a range's hotplate, lying shut: a low chrome dome with its coil handle toward us."""
    y = tf.row(t)
    cx = tf.x_at(x, y)
    chrome = hexc('aab2b6')
    K.ell(c, cx + 0.5, y + 1.0, r + 1.0, 3.2, shade(chrome, 0.42))                                  # the hinge ring it sits in
    K.sphere(c, cx + 0.5, y + 0.2, r, 3.0, chrome, n=6, gloss=False, lo=0.55, hi=1.5)
    c.hline(cx - r // 2, cx + r // 4, y - 2, hexc('f2f6f8'))                                        # the window in the dome
    c.hline(cx - 2, cx + 3, y + 2, hexc('2a2a2c')); c.hline(cx - 1, cx + 2, y + 1, hexc('c8ced2'))  # the coil handle


def saucepan(c, cx, base, r=4, h=5, col=hexc('7a6f63'), lid=False, handle=-1):
    """A pan standing on row `base`: round, its handle out to one side (-1 left / 1 right)."""
    K.contact_shadow(c, cx, base, r + 1, 1.2, 90)
    K.cyl(c, cx, base - h, base - 1, r, col, ry=min(1.8, max(1.0, r * 0.34)), cap=True, inner=None if lid else hexc('2e2a26'), gloss=True)      # (a bow of 2.0 left two pixels alone under the pan)
    if lid:
        c.put(int(cx), int(base - h - 2), hexc('2e2a26')); c.put(int(cx) - 1, int(base - h - 2), hexc('4a4640'))
    hx = int(round(cx + (r if handle > 0 else -r - 1)))                                             # from the pan's own wall outward
    for i in range(4):
        c.put(hx + handle * i, base - h + 1, hexc('4a4640')); c.put(hx + handle * i, base - h + 2, hexc('22201d'))


def kettle(c, ox, oy, col=hexc('b4bcc0')):
    """THE kettle (one drawing: on the worktop, on a cooker's ring, on a painted kitchen's range): 13 px wide from ox, its foot on row oy. A domed body, a lid with its knob, a black handle on
    the left, the spout on the right."""
    K.contact_shadow(c, ox + 6, oy + 0.5, 6.0, 1.4, 90)
    L = K.Layer(c)
    lc = L.c
    K.frustum(lc, ox + 6.0, oy - 11, oy - 1, 3.6, 5.2, col, ry_t=1.2, ry_b=1.4, rim=shade(col, 1.25), gloss=True)
    K.sphere(lc, ox + 6.0, oy - 12.5, 1.3, 1.1, hexc('2a2622'))                                       # the lid knob
    lc.line(ox + 10, oy - 6, ox + 12, oy - 9, shade(col, 0.8)); lc.put(ox + 12, oy - 9, shade(col, 0.6))   # the spout
    lc.vline(ox + 1, oy - 9, oy - 4, hexc('2a2622')); lc.hline(ox + 1, ox + 3, oy - 10, hexc('2a2622'))    # the handle
    L.flush()


def teapot(c, ox, oy, col, band=None, lid_off=False):
    """THE teapot (one drawing: the kitchens' and dining rooms' piece, the silver one on the panelled room's sideboard): 12 px wide from ox, its foot on row oy. `lid_off`: searched, the lid
    lies beside it and we look into the pot."""
    K.contact_shadow(c, ox + 5, oy + 0.5, 5.6, 1.4, 90)
    L = K.Layer(c)
    lc = L.c
    K.cyl(lc, ox + 5.0, oy - 2, oy - 1, 2.6, shade(col, 0.7), ry=0.8)
    K.sphere(lc, ox + 5.0, oy - 5.0, 4.4, 3.8, col, gloss=True)
    if lid_off:
        lc.hline(ox + 3, ox + 6, oy - 9, shade(col, 0.86)); lc.hline(ox + 2, ox + 7, oy - 8, shade(col, 1.16)); lc.hline(ox + 3, ox + 6, oy - 8, hexc('4a2c1c'))      # its mouth, the tea in it
    else:
        K.sphere(lc, ox + 5.0, oy - 9.0, 1.4, 1.0, shade(col, 1.2))
    lc.line(ox + 9, oy - 6, ox + 11, oy - 8, shade(col, 0.8))
    lc.vline(ox, oy - 7, oy - 3, shade(col, 0.7)); lc.put(ox + 1, oy - 7, shade(col, 0.7))
    if band is not None:
        lc.hline(ox + 2, ox + 7, oy - 3, band)
    L.flush()
    if lid_off:                                                                                       # the lid, laid down in front of it, its knob up
        K.contact_shadow(c, ox + 1, oy + 2.4, 3.4, 1.0, 80)
        c.hline(ox - 1, ox + 2, oy + 2, shade(col, 0.74)); c.hline(ox - 2, ox + 3, oy + 1, shade(col, 0.98)); c.hline(ox - 1, ox + 2, oy, shade(col, 1.16)); c.put(ox, oy - 1, shade(col, 1.2)); c.put(ox + 1, oy - 1, shade(col, 0.9))      # the lid, its knob up


def boombox(c, ox, oy, body=hexc('3a3a3d')):
    """THE boombox (one drawing: the library's piece and the party room's sideboard): 22 px wide from ox, its foot on row oy. A box seen a little from above, two round speakers in their rings,
    the cassette deck between them with its two hubs, keys under it, a carry handle up, the aerial pulled out at the corner."""
    chrome = hexc('aab2b6')
    K.contact_shadow(c, ox + 11, oy + 0.5, 11, 1.4, 95)
    L = K.Layer(c)
    lc = L.c
    K.slab(lc, ox + 1, oy - 12, ox + 20, oy - 1, body, d=2, top=shade(body, 1.4))
    for px in (ox + 5, ox + 16):
        K.ell(lc, px + 0.5, oy - 5.5, 3.6, 3.6, shade(body, 0.5))                                 # the ring
        K.ell(lc, px + 0.5, oy - 5.5, 2.6, 2.6, shade(chrome, 0.66))                              # the cone, its upper left lit
        lc.put(px - 1, oy - 7, shade(chrome, 0.95)); lc.put(px, oy - 7, shade(chrome, 0.95)); lc.put(px - 1, oy - 6, shade(chrome, 0.95))
        lc.put(px + 2, oy - 5, shade(chrome, 0.45)); lc.put(px + 1, oy - 4, shade(chrome, 0.45)); lc.put(px, oy - 4, shade(chrome, 0.52))
        lc.put(px, oy - 6, shade(chrome, 1.22))                                                    # the dust cap
    lc.rect(ox + 9, oy - 11, ox + 12, oy - 6, shade(chrome, 0.86))                                 # the deck, its window, two hubs
    lc.rect(ox + 9, oy - 10, ox + 12, oy - 8, hexc('201e1c'))
    lc.put(ox + 9, oy - 9, hexc('d9c24a')); lc.put(ox + 12, oy - 9, hexc('d9c24a'))
    for k, col in enumerate((hexc('d8d8d0'), shade(body, 0.6), hexc('d8d8d0'), hexc('c0453a'))):   # the keys, record in red
        lc.put(ox + 9 + k, oy - 4, col)
    lc.vline(ox + 4, oy - 17, oy - 15, shade(chrome, 0.8)); lc.vline(ox + 17, oy - 17, oy - 15, shade(chrome, 0.6))      # the handle
    lc.hline(ox + 5, ox + 16, oy - 18, shade(chrome, 1.05))
    lc.line(ox + 19, oy - 15, ox + 21, oy - 21, shade(chrome, 1.1))                                # the aerial
    L.flush()


def tray(c, cx, y, rx, ry, col=hexc('b9bfc1')):
    """A round tray lying on a top: its rim catches the light on the far side, the near lip is shaded, the floor of it a shade darker."""
    K.contact_shadow(c, cx, y + ry, rx + 1, 1.0, 80)
    K.ell(c, cx, y, rx, ry, shade(col, 1.16))
    K.ell(c, cx, y + 0.5, rx - 0.6, ry - 0.1, shade(col, 0.62))
    K.ell(c, cx, y, rx - 1.2, max(0.8, ry - 0.7), shade(col, 0.88))


def cup_lying(c, ox, oy, china, inside):
    """A cup on its side, its mouth to the left (what was in it runs out of it), its ear in the air; its belly touches row oy."""
    L = K.Layer(c)
    lc = L.c
    for x, (a, b) in enumerate(((5, 0), (5, 0), (5, 0), (5, 0), (4, 1), (4, 1))):                  # the bowl narrowing to its foot, rows up from oy
        for y in range(b, a + 1):
            t = (y - b) / max(1.0, float(a - b))
            lc.put(ox + 2 + x, oy - y, shade(china, 0.62 + 0.5 * t))
    lc.vline(ox + 8, oy - 3, oy - 1, shade(china, 0.6))                                            # the foot ring
    K.ell(lc, ox + 1.5, oy - 2.0, 1.6, 3.2, shade(china, 1.12)); lc.vline(ox + 1, oy - 4, oy - 1, inside)      # the mouth: its round lip, the dark inside
    lc.hline(ox + 4, ox + 5, oy - 7, shade(china, 1.0)); lc.put(ox + 3, oy - 6, shade(china, 0.95)); lc.put(ox + 6, oy - 6, shade(china, 0.7))      # the ear in the air, you can see through it
    L.flush()
    for x in (ox + 4, ox + 5):
        c.put(x, oy - 6, shade(inside, 0.8))


def sugar_tipped(c, ox, oy, col, sugar=hexc('f2efe6')):
    """A sugar bowl on its side, its mouth to the left, a little drift of sugar run out of it along row oy."""
    L = K.Layer(c)
    lc = L.c
    K.sphere(lc, ox + 4.5, oy - 2.4, 3.2, 2.6, col, gloss=True)
    lc.vline(ox + 1, oy - 4, oy - 1, shade(col, 1.2)); lc.vline(ox + 2, oy - 3, oy - 1, sugar)
    L.flush()
    c.hline(ox - 3, ox + 1, oy, sugar); c.hline(ox - 1, ox + 1, oy - 1, sugar); c.put(ox - 5, oy, sugar); c.put(ox - 4, oy + 1, shade(sugar, 0.9))
    c.hline(ox - 2, ox + 1, oy + 1, shade(sugar, 0.8))


def plate_up(c, cx, base, d, rim=hexc('3a5a98'), china=hexc('e8eaee'), pattern='band', cast=True):
    """A plate standing on its edge on a shelf, facing us: ROUND, `d` px across (odd), its foot on row `base` (round 59: the dressers' plates were lozenges with single-pixel points and read
    as a row of little ghosts). A glazed rim lit at the upper left, a band of colour, the well a shade deeper, its own shade on the back of the rack."""
    r = d / 2.0
    cx0, cy = int(cx) + 0.5, base - d // 2 + 0.5
    cells = {}
    for y in range(base - d + 1, base + 1):
        for x in range(int(cx) - d // 2, int(cx) + d // 2 + 1):
            dx, dy = x + 0.5 - cx0, y + 0.5 - cy
            q = math.sqrt(dx * dx + dy * dy)
            if q <= r + 0.02:
                cells[(x, y)] = (q, (-dx - dy) / (1.42 * r))
    for (x, y) in cells:                                                                            # its shade on what is behind it, to the right and below
        if cast and (x + 1, y) not in cells and c.px[min(c.w - 1, x + 1), y][3]:
            c.put(x + 1, y, shade(c.px[min(c.w - 1, x + 1), y], 0.6))
    for (x, y), (q, lam) in cells.items():
        lit = 0.92 + 0.10 * lam
        if q > r - 1.05:
            col = shade(china, lit)                                                                 # the lip
        elif q > r - 2.1 and pattern != 'plain':
            col = shade(rim, 1.0 + 0.18 * lam) if pattern == 'band' or (x + y) % 2 == 0 else shade(china, lit)
        else:
            col = shade(china, 0.86 + 0.08 * lam)                                                   # the well
        c.put(x, y, col)
    if d >= 7:
        for (dx, dy) in ((0, 0), (-1, 0), (0, -1)) if pattern != 'plain' else ():                    # a sprig in the middle
            c.put(int(cx) + dx, base - d // 2 + dy, mix(rim, china, 0.35))
        c.put(int(cx) - d // 2 + 1, base - d // 2 - 1, hexc('ffffff'))                              # the glaze


def mug(c, cx, base, r, h, col):
    """A mug: a round body lit from the left, its OPEN MOUTH seen from a little above (the rim at the back, the dark inside, the near rim's two corners) and an EAR you could put a finger through, joined to it
    at both ends. It stands on row base - 1."""
    xs = [x_ for x_ in range(int(cx - r) - 1, int(cx + r) + 2) if abs(x_ + 0.5 - cx) <= r + 1e-6]
    x0, x = xs[0], xs[-1]
    n = max(1, len(xs) - 1)
    dk = shade(col, 0.62)
    for x_ in xs:
        k = 1.14 - 0.5 * ((x_ - x0) / float(n)) ** 1.6
        for y in range(base - h + 2, base):
            c.put(x_, y, shade(col, k * (0.86 if y == base - 1 else 1.0)))
        c.put(x_, base - h + 1, shade(col, 1.16 if x_ == x0 else 0.84) if x_ in (x0, x) else shade(col, 0.4))         # the rim's corners, the inside between them
        if x_ not in (x0, x):
            c.put(x_, base - h, shade(col, 1.2 if x_ < cx else 1.02))                                                  # the rim at the back
    c.put(x + 1, base - h + 2, col); c.put(x + 2, base - h + 3, dk); c.put(x + 2, base - h + 4, dk); c.put(x + 1, base - 2, shade(col, 0.72))


# ================================================================================================================================ things on the floor
_BOXES = {}


def under_bed_box(c, x0, x1, bed_base, col=hexc('8f7a5a'), reach=5, label=hexc('ded6c0'), lid=None, opened=0.0, holds='papers'):
    """A flat storage box half pulled out from under a bed whose front legs stand on row `bed_base`. Only what has come out past the bed is drawn, so it needs no gap the bed does not have: the strip of its
    lid seen from above (in the bed's shade at the back), the lid's rim, the box's own front with a paper label and a finger hole. x0..x1 = its front face, `reach` = how far it has come. Returns the front
    face (x0, y0, x1, y1) - what a searched box slides out by (openables.py)."""
    lid = lid or shade(col, 1.1)
    reach += int(round(3 * opened))                                        # searched, it comes out a little further and its lid goes back under the bed: we see what it `holds`
    d0, d1 = bed_base - 100, bed_base - 100 + reach
    y1 = bed_base + reach                                                  # its foot
    y0 = int(round(95.8 * (100 + d1) / 100.0))                             # the top of its front
    yb = int(round(95.8 * (100 + d0) / 100.0)) + 1                         # where the lid goes in under the bed
    c.shadow((x0 + x1) / 2.0, y1 + 1, (x1 - x0) / 2.0 + 3, 2, 110)
    for y in range(yb, y0):
        k = (y * 100.0) / (y0 * 100.0)                                     # the lid narrows toward the room's middle as it goes back
        xa, xb = int(round(160 + (x0 - 1 - 160) * k)), int(round(160 + (x1 + 1 - 160) * k))
        f = (y - yb) / float(max(1, y0 - 1 - yb))
        c.hline(xa, xb, y, shade(lid, 0.62 + 0.42 * f))
        c.put(xa, y, shade(lid, 0.42)); c.put(xb, y, shade(lid, 0.42))
        if opened and y >= yb + int(round((y0 - yb) * (1.0 - 0.80 * opened))):
            box = _BOXES.setdefault((x1 - x0 + 1, y0 - yb, holds, x0), drawer_inside(x1 - x0 + 1, max(4, y0 - yb), holds, col, seed=x0)).load()
            for x in range(xa + 1, xb):
                c.put(x, y, box[int((x - xa) * (x1 - x0) / float(max(1, xb - xa))), y - yb])
    c.hline(x0 - 1, x1 + 1, y0, shade(lid, 1.22))                          # the rim's lit edge, and its face
    c.hline(x0 - 1, x1 + 1, y0 + 1, shade(lid, 0.86))
    c.put(x0 - 1, y0, shade(lid, 0.5)); c.put(x1 + 1, y0, shade(lid, 0.5))
    c.rect(x0, y0 + 2, x1, y1, col)
    c.hline(x0, x1, y0 + 2, shade(col, 0.66))                              # the lid's shadow on the box
    c.hline(x0, x1, y1, shade(col, 0.55))
    c.vline(x0, y0 + 2, y1, shade(col, 0.6)); c.vline(x1, y0 + 2, y1, shade(col, 0.5))
    m = (x0 + x1) // 2
    c.rect(m - 3, y0 + 3, m + 3, y1 - 1, label); c.hline(m - 2, m + 1, y0 + 3, shade(label, 0.62))
    return x0, y0, x1, y1


def candlestick(c, cx, base, h=5, metal=hexc('c9a24a')):
    """A candlestick with its candle: a turned foot, a waisted stem, a drip pan, the candle and its wick. `h` = the candle's height."""
    L = K.Layer(c)
    lc = L.c
    K.cyl(lc, cx + 0.5, base - 1.6, base - 0.6, 2.5, metal, ry=0.9, n=4, lo=0.55, hi=1.35)                     # the foot
    lc.vline(cx, base - 5, base - 2, metal); lc.put(cx - 1, base - 4, shade(metal, 1.3)); lc.put(cx + 1, base - 4, shade(metal, 0.62))      # the stem and its knop
    lc.hline(cx - 1, cx + 1, base - 6, shade(metal, 1.35)); lc.put(cx + 1, base - 6, shade(metal, 0.7))          # the pan
    for y in range(base - 6 - h, base - 6):
        lc.put(cx, y, hexc('efe8d4')); lc.put(cx + 1, y, hexc('c6bda4'))
    lc.put(cx, base - 7 - h, hexc('3a2a20'))
    L.flush()


def metronome(c, cx, base, wood=hexc('6a4230')):
    """A clockwork metronome: a tapering wooden case, its lit left face, the open front with a scale, the pendulum rod leaning over with its weight."""
    L = K.Layer(c)
    lc = L.c
    for i in range(11):                                                                                      # 11 rows, 7 px at the foot, 3 at the top
        hw = 3 if i < 3 else 2 if i < 8 else 1
        for x in range(cx - hw, cx + hw + 1):
            lc.put(x, base - i, shade(wood, 1.28 if x == cx - hw else 0.66 if x == cx + hw else 1.0))
    lc.hline(cx - 3, cx + 3, base, shade(wood, 0.6))
    lc.vline(cx, base - 8, base - 3, hexc('d8c79a'))                                                         # the scale
    for (dx, dy) in ((0, 3), (0, 4), (1, 5), (1, 6), (1, 7), (2, 8), (2, 9), (2, 10)):
        lc.put(cx + dx, base - dy, hexc('d9dde0'))
    lc.put(cx + 1, base - 7, hexc('c9a24a')); lc.put(cx + 2, base - 7, hexc('8a6a2a'))                         # its weight
    L.flush()


def cup_saucer(c, cx, base, china=hexc('ece6d6'), band=None):
    """A teacup on its saucer, seen a little from above: the saucer's rim, the cup's open mouth with tea in it, its ear."""
    L = K.Layer(c)
    lc = L.c
    lc.hline(cx - 3, cx + 3, base, shade(china, 0.78)); lc.hline(cx - 4, cx + 4, base - 1, china); lc.put(cx - 4, base - 1, shade(china, 1.08)); lc.put(cx + 4, base - 1, shade(china, 0.8))
    for (dy, x0, x1) in ((2, -1, 1), (3, -2, 2), (4, -2, 2)):
        for x in range(cx + x0, cx + x1 + 1):
            lc.put(x, base - dy, shade(china, 1.08 if x < cx else 0.94 if x == cx else 0.8))
    if band:
        lc.hline(cx - 2, cx + 2, base - 3, band)
    lc.hline(cx - 2, cx + 2, base - 5, shade(china, 1.1)); lc.hline(cx - 1, cx + 1, base - 5, hexc('6a3f22'))   # the tea in it
    lc.put(cx + 3, base - 4, shade(china, 0.86)); lc.put(cx + 3, base - 3, shade(china, 0.72))                  # the ear
    L.flush()


def fire_irons(c, cx, base, iron=hexc('4a4a48')):
    """A companion set on a hearth: a round foot, a stem with a ring handle and a crossbar, the poker, the shovel and the brush hung from it."""
    L = K.Layer(c)
    lc = L.c
    brass, dk = hexc('b58f4a'), shade(iron, 0.6)
    K.cyl(lc, cx + 0.5, base - 1.6, base - 0.6, 4.5, iron, ry=1.1, n=4, lo=0.5, hi=1.5)                        # the foot
    lc.vline(cx, base - 25, base - 2, shade(iron, 1.35)); lc.vline(cx + 1, base - 25, base - 2, dk)             # the stem
    for (dx, dy, t) in ((0, 28, 1.3), (1, 28, 1.0), (-1, 27, 1.2), (2, 27, 0.7), (0, 26, 1.0), (1, 26, 0.7)):   # the ring you lift it by
        lc.put(cx + dx, base - dy, shade(brass, t))
    lc.hline(cx - 4, cx + 5, base - 23, brass); lc.hline(cx - 4, cx + 5, base - 22, shade(brass, 0.6))          # the crossbar
    for (x, tool) in ((cx - 4, 'poker'), (cx + 4, 'shovel')):
        lc.vline(x, base - 21, base - 9, shade(iron, 1.25)); lc.vline(x + 1, base - 21, base - 9, dk)
        lc.put(x, base - 21, brass); lc.put(x + 1, base - 21, shade(brass, 0.6))
        if tool == 'poker':
            lc.vline(x, base - 9, base - 5, shade(iron, 1.1)); lc.put(x + 1, base - 6, dk); lc.put(x - 1, base - 6, shade(iron, 1.3))
        else:
            for k in range(5):
                w = 1 if k in (0, 4) else 2
                lc.hline(x - w + 1, x + w, base - 9 + k, shade(iron, 1.15 if k < 2 else 0.9)); lc.put(x + w, base - 9 + k, dk)
    L.flush()


def doily(c, cx, cy, rx, ry, lace=hexc('e6ddc8')):
    """A crocheted mat lying on a table top: a solid middle, a ring of holes, a scalloped edge."""
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            r = math.sqrt(((x - cx) / float(rx)) ** 2 + ((y - cy) / float(ry)) ** 2)
            if r <= 0.62:
                c.put(x, y, lace)
            elif r <= 0.86:
                c.put(x, y, lace if (x + y) % 2 else shade(lace, 0.8))
            elif r <= 1.04 and x % 2 == 0:
                c.put(x, y, shade(lace, 0.92))


def rug_medallion(c, cx, cy, light, dark, field):
    """A woven medallion lying in a rug: a stepped lozenge with a border, its inner lozenge and a small cross at the heart (foreshortened - it lies on the floor)."""
    for (dy, hw) in ((-4, 3), (-3, 6), (-2, 9), (-1, 12), (0, 14), (1, 12), (2, 9), (3, 6), (4, 3)):
        c.hline(cx - hw, cx + hw, cy + dy, light)
        if hw > 3:
            c.hline(cx - hw + 3, cx + hw - 3, cy + dy, field)
        if abs(dy) <= 2:
            iw = (7, 5, 2)[abs(dy)]
            c.hline(cx - iw, cx + iw, cy + dy, dark)
    c.hline(cx - 3, cx + 3, cy, light); c.put(cx, cy - 1, light); c.put(cx, cy + 1, light)
    for sx in (-1, 1):
        c.put(cx + sx * 17, cy, light); c.put(cx + sx * 19, cy, dark)


def drink_can(c, cx, base, col):
    """A drinks can, 4 px across: the printed body lit from the left with a pale band, the bright rolled rim, the dark mouth."""
    L = K.Layer(c)
    lc = L.c
    al = hexc('c9d0d4')
    for i, x in enumerate(range(cx - 1, cx + 3)):
        k = (1.22, 1.06, 0.86, 0.6)[i]
        for y in range(base - 6, base):
            lc.put(x, y, shade(hexc('e4ded0') if y == base - 4 else col, k))
        lc.put(x, base - 1, shade(al, k * 0.72))
        lc.put(x, base - 7, shade(al, k))
    lc.put(cx, base - 7, hexc('3a3e42'))
    L.flush()



# ================================================================================================================================ round 59: what the studies and dining rooms keep
def _stamp(c, x, y, rows, pal):
    """A small thing drawn by hand, a letter a pixel: `rows` top to bottom, all as wide as the first, `pal` letter -> colour, '.' = nothing."""
    for (dy, row) in enumerate(rows):
        if len(row) != len(rows[0]):
            raise ValueError('_stamp: row %d is %d wide, the first is %d: %r' % (dy, len(row), len(rows[0]), row))
        for (dx, k) in enumerate(row):
            if k != '.':
                c.put(x + dx, y + dy, pal[k])


def file_box(c, x0, x1, top, base, col=hexc('b09a6e'), lid=True, label=True, d=4, s=3):
    """An archive box of files in corrugated card: a hand hole, a written label, and either its lid (a lip standing out all round, its shadow under it) or, with the lid off, the folders inside with their
    tabs stepping back into the box."""
    c.shadow((x0 + x1) // 2 + 1, base + 1, (x1 - x0) // 2 + 4, 1.6, 95)
    L = K.Layer(c)
    lc = L.c
    CP.box3d(lc, x0, x1, top, base, d, col, s=s, lo=0.58, hi=1.2)
    mid = (x0 + x1) // 2
    hy = top + (7 if lid else 5)
    lc.hline(mid - 2, mid + 2, hy, shade(col, 0.36)); lc.hline(mid - 2, mid + 2, hy + 1, shade(col, 0.5)); lc.hline(mid - 1, mid + 1, hy + 2, shade(col, 1.25))        # the hand hole
    if label:
        lc.rect(x0 + 3, base - 6, x0 + 11, base - 3, hexc('ece4cc')); lc.hline(x0 + 3, x0 + 11, base - 2, shade(col, 0.6))
        lc.hline(x0 + 4, x0 + 9, base - 5, hexc('8a7a6a')); lc.hline(x0 + 4, x0 + 7, base - 4, hexc('a89a86'))
    if lid:
        CP.box3d(lc, x0 - 1, x1 + 1, top, top + 2, d, shade(col, 1.08), s=s, lo=0.62, hi=1.22)
        lc.hline(x0, x1, top + 3, shade(col, 0.5))                                                  # the shadow its lip throws
    else:
        for k in range(1, d + 1):                                                                   # the dark mouth
            sh = int(round(s * k / float(d)))
            lc.hline(x0 + 1 + sh, x1 - 1 + sh, top - k, shade(col, 0.34))
        papers = (hexc('c9b58a'), hexc('d8cdb0'), hexc('b8a478'), hexc('cfc09a'))
        tabs = (hexc('c0584a'), hexc('5a7aa0'), hexc('d9b44a'), hexc('6a8a5a'))
        n = 4
        for i in range(n - 1, -1, -1):                                                              # the folders, back to front
            k = 1 + int(round(i * (d - 1) / float(n - 1)))
            sh = int(round(s * k / float(d)))
            y = top - k
            a, b = x0 + 2 + sh, x1 - 2 + sh
            p = shade(papers[i], 1.0 - 0.09 * i)
            lc.rect(a, y - 2, b, y, p); lc.hline(a, b, y - 2, shade(p, 1.14))
            tx = a + 1 + (i * 5) % max(1, b - a - 5)
            lc.rect(tx, y - 4, tx + 4, y - 3, tabs[i]); lc.hline(tx, tx + 4, y - 4, shade(tabs[i], 1.25))
        lc.hline(x0, x1, top, shade(col, 1.24)); lc.hline(x0 + 1, x1 - 1, top + 1, shade(col, 0.8))     # the near rim, in front of them
    L.flush()


def headphones(c, x, base):
    """A pair of headphones stood on their pads, 17 wide and 12 high: a padded band over two deep ear cups, the lead curling off the right one."""
    P = {'l': hexc('8a8a92'), 'd': hexc('303036'), 'k': hexc('16161a'), 'm': hexc('484850'), 'M': hexc('6c6c76'), 'c': hexc('26262c'), 's': hexc('b0b4bc')}
    _stamp(c, x, base - 11, ('.....lllllll.....',
                             '...lldddddddkk...',
                             '..ldkk.....kkdk..',
                             '..ldk.......kdk..',
                             '..sd.........ds..',
                             '.sdd.........dds.',
                             '.Mmmckk...kkcMmd.',
                             'MMmmckk...kkcMmmd',
                             'Mmmmckk...kkcMmmd',
                             'Mmmmckk...kkcmmmd',
                             'mmmdckk...kkcmmdk',
                             '.kkkkk.....kkkkk.'), P)


def lead(c, pts, col=hexc('1c1c20')):
    """A flex lying where it fell: a chain of points."""
    for a, b in zip(pts, pts[1:]):
        c.line(a[0], a[1], b[0], b[1], col)


def desk_mic(c, x, base):
    """A table microphone, 9 wide and 14 high: a heavy round foot, a stem, a grilled head tipped toward whoever sits there."""
    P = {'h': hexc('b8bcc4'), 'g': hexc('7a8088'), 'G': hexc('4a4e56'), 'd': hexc('26282c'), 's': hexc('a8acb4'), 'b': hexc('5a5e66'), 'B': hexc('40444a'), 'r': hexc('c04438')}
    _stamp(c, x, base - 13, ('..hhg....',
                             '.hgGgd...',
                             '.gGgGd...',
                             '.hgGgd...',
                             '.gGgGd...',
                             '..dBBd...',
                             '....sd...',
                             '....sd...',
                             '....sd...',
                             '....sd...',
                             '...ssd...',
                             '.hbbbbbd.',
                             'hbbbbrbBd',
                             '.ddddddd.'), P)


def handset(c, x, base, body=hexc('3e4640')):
    """A two-way radio stood on its end, 7 wide and 17 high: a stub aerial, a grille, a lit dial, a row of buttons."""
    lt, dk, out = shade(body, 1.5), shade(body, 0.62), shade(body, 0.36)
    P = {'a': hexc('1c1c20'), 'A': hexc('4a4a52'), 'l': lt, 'b': body, 'd': dk, 'o': out, 's': shade(body, 0.45), 't': shade(body, 1.2), 'g': hexc('c8a040'), 'G': hexc('f0d078'), 'r': hexc('d84a3a'), 'w': hexc('b8bcb4')}
    _stamp(c, x, base - 16, ('.A.....',
                             '.Aa....',
                             '.Aa....',
                             '.Aa....',
                             '.Aa.ww.',
                             '.Aa.oo.',
                             'llllltd',
                             'ltststd',
                             'lststsd',
                             'ltststd',
                             'lststsd',
                             'lGggGbd',
                             'lgGggbd',
                             'lbbbbbd',
                             'lwbwbrd',
                             'lbbbbbd',
                             '.oooooo'), P)


def brush_jar(c, cx, base, water, bristles, h=9, r=3.4):
    """A jam jar of brushes: clear glass with dirty painty water in it, a lit left edge, and the brushes standing IN it (propkit.into): handles down, bristles up, each its own colour."""
    glass = hexc('b4c4c6')
    L = K.Layer(c)
    lc = L.c
    K.cyl(lc, cx, base - h, base - 1.6, r, glass, ry=1.1, inner=hexc('6e7c7e'), n=5, lo=0.66, hi=1.18)
    K.cyl(lc, cx, base - h * 0.52, base - 1.6, r, shade(mix(glass, water, 0.62), 0.94), ry=1.0, cap_col=shade(water, 1.12), n=5, lo=0.6, hi=1.12)
    for y in range(int(base - h) + 2, int(base) - 1):
        lc.put(int(cx - r) + 1, y, hexc('eef4f4'))                                                    # the light down the glass
    wood = (hexc('b07a44'), hexc('8a5a30'), hexc('c08c50'))

    def brushes(l):
        for i, (dx, lean, up, col) in enumerate(bristles):
            fx, fy = cx + dx * 0.4, base - 2.5
            tx, ty = cx + dx + lean, base - h - up
            steps = int(fy - ty)
            for k in range(steps + 1):
                x = int(math.floor(fx + (tx - fx) * k / float(steps)))
                y = int(math.floor(fy)) - k
                left = steps - k
                q = shade(col, 1.1) if left < 3 else hexc('c9ccd0') if left == 3 else wood[i % 3]          # bristles, ferrule, handle
                l.put(x, y, q)
                if left < 3 and left > 0:
                    l.put(x + 1, y, shade(col, 0.7))
    K.into(lc, cx, base - h + 0.3, r - 0.5, 0.9, brushes)
    L.flush()


def palette_board(c, x, base, wood=hexc('b98a56'), paints=(hexc('c0453a'), hexc('3a6a9a'), hexc('d9b43a'), hexc('f0ece0'), hexc('4e8a5a'), hexc('7a3a6a'))):
    """A painter's palette lying on a table top, 19 wide: the thumb hole, dabs of paint standing up off it, the board's own thickness along its near edge."""
    P = {'p': wood, 'h': shade(wood, 1.24), 'd': shade(wood, 0.58), 'q': shade(wood, 0.88), 'o': hexc('3a3228')}
    _stamp(c, x, base - 4, ('....hhhhhhhhhh.....',
                            '..hhpppppppppphhh..',
                            '.hpoopppppppppppph.',
                            '.qppoqppppppppppqq.',
                            '..dddddddddddddd...'), P)
    for (i, (dx, dy)) in enumerate(((6, 3), (9, 3), (12, 3), (15, 2), (13, 1), (9, 1))):
        col = paints[i % len(paints)]
        c.put(x + dx, base - 4 + dy, col); c.put(x + dx + 1, base - 4 + dy, shade(col, 0.72)); c.put(x + dx, base - 5 + dy, shade(col, 1.3))


def paper_roll(c, x0, x1, base, paper=hexc('e6e0cc'), band=None):
    """A rolled drawing lying along a surface: lit along its top, its near end a spiral of paper round a dark hole, a band round its middle. Its underside is row `base`."""
    for (dy, f) in ((0, 0.62), (1, 0.84), (2, 1.0), (3, 1.12), (4, 1.02)):
        c.hline(x0 + (0 if dy in (1, 2, 3) else 1), x1 - (0 if dy in (1, 2, 3) else 1), base - dy, shade(paper, f))
    for (dx, dy, f) in ((0, 1, 0.8), (0, 2, 0.95), (0, 3, 1.05), (1, 0, 0.6), (1, 4, 0.92), (2, 1, 0.74), (2, 2, 0.8), (2, 3, 0.86), (1, 1, 0.9), (1, 3, 1.0)):
        c.put(x0 + dx, base - dy, shade(paper, f))
    c.put(x0 + 1, base - 2, hexc('4a4236'))
    if band:
        m = (x0 + x1) // 2 + 1
        for (dy, f) in ((0, 0.6), (1, 0.85), (2, 1.0), (3, 1.2), (4, 1.0)):
            c.put(m, base - dy, shade(band, f))


def handbag(c, x, base, leather=hexc('8a5236')):
    """A leather handbag stood on the floor, 19 wide and 20 high: a flap with a brass clasp, a gusset in shade, the handle standing up off two rings."""
    P = {'h': shade(leather, 0.62), 'H': shade(leather, 1.1), 'r': hexc('d8b25a'), 'L': shade(leather, 1.42), 'l': shade(leather, 1.2), 'f': shade(leather, 1.06), 'm': leather, 's': shade(leather, 0.62),
         'd': shade(leather, 0.66), 'D': shade(leather, 0.42), 'b': hexc('d8b25a'), 'B': hexc('8a6a2a'), 't': shade(leather, 0.82)}
    c.shadow(x + 9, base, 10, 1.4, 90)
    _stamp(c, x, base - 18, ('......HHHHHH.......',
                             '....HHhhhhhhhh.....',
                             '...Hhh.....hhhh....',
                             '...Hh........hh....',
                             '..Hh..........hh...',
                             '..rh..........rh...',
                             '.LrLLLLLLLLLLLrLd..',
                             'LlllllllllllllllmdD',
                             'LffffffffffffffmmdD',
                             'LfffffffffffffmmmdD',
                             'LffffffbbffffffmtdD',
                             'DsffffLbBffffmssmdD',
                             'LmDssssbBsssDDmmmdD',
                             'LmmmmmmBBmmmmmmmtdD',
                             'LmmmmmmmmmmmmmmmtdD',
                             'LmmmmmmmmmmmmmmttdD',
                             'LmmmmmmmmmmmmmmttdD',
                             'mtttttttttttttttddD',
                             '.DDDDDDDDDDDDDDDDD.'), P)


def spilled(c, x, base):
    """What rolled out of a handbag: a lipstick with its cap off, a powder compact, two coins, a phone on its face."""
    P = {'g': hexc('d8b25a'), 'G': hexc('8a6a2a'), 'r': hexc('c8344a'), 'R': hexc('8a2030'), 'k': hexc('2a2a30'), 'K': hexc('5a5a66'), 'o': hexc('141418'), 'p': hexc('c08a9a'), 'P': hexc('e0b4c0'), 'q': hexc('7a4a5a'), 'c': hexc('c0c4c8'), 'C': hexc('7a7e84')}
    _stamp(c, x, base - 6, ('..............',
                            '.........KKKKo',
                            '....PPp..Kkkko',
                            '...PppppqKkkko',
                            'ggrrpppqqKkkko',
                            'GGRR.qqqc.oooo',
                            '..........c...'), P)


def broken_chairs(c, cx, base, wood=hexc('6b4a31'), seat=hexc('8a6443')):
    """Two dining chairs thrown down in a heap (the same 3D chairs a table has round it): one on its side, the other across it, a leg snapped off and lying in front, splinters."""
    import chair3d as C3
    import pixlib as PX
    kept = list(PX.FLOOR_PIECES)
    pal = {'fab': seat, 'wood': wood, 'seat': seat}
    C3.draw_model(c, cx - 4, base, C3.fall(C3.dining_chair('ladder'), 'side'), 35, pal, srad=20)
    C3.draw_model(c, cx + 3, base - 15, C3.fall(C3.dining_chair('ladder'), 'back'), -60, {'fab': shade(seat, 1.08), 'wood': shade(wood, 1.12), 'seat': shade(seat, 1.08)}, shadow=False)
    PX.FLOOR_PIECES[:] = kept                                                                          # (a heap against the wall: it is one thing, not two that clip)
    CP.rod(c, (cx - 24, base + 0.5), (cx - 11, base + 2.5), 1.2, 1.0, shade(wood, 1.3))                    # the leg
    c.put(cx - 10, base + 1, hexc('d8b47c')); c.put(cx - 9, base + 2, hexc('d8b47c')); c.put(cx - 10, base + 3, hexc('b08a54'))
    for (dx, dy) in ((8, 3), (13, 2), (-2, 4), (19, 3)):
        c.put(cx + dx, base + dy, hexc('c9a06a')); c.put(cx + dx + 1, base + dy, shade(wood, 1.2))


def parts_box(c, x0, x1, top, base, col):
    """A small component box on a shelf: its lid's lip, a label holder, a finger pull, its own shade down the right."""
    c.rect(x0, top, x1, base, col)
    c.hline(x0, x1, top, shade(col, 1.36)); c.hline(x0, x1, top + 1, shade(col, 1.12)); c.hline(x0, x1, top + 2, shade(col, 0.62))
    c.vline(x0, top + 1, base, shade(col, 1.2)); c.vline(x1, top, base, shade(col, 0.6))
    c.hline(x0, x1, base, shade(col, 0.55))
    if x1 - x0 >= 3:
        c.hline(x0 + 1, x1 - 1, top + 4, hexc('ece4cc'))
        c.put((x0 + x1) // 2, base - 1, hexc('c9b06a'))


def open_book(c, x, base, cover=hexc('5a2a26'), page=hexc('eae4d2'), ink=hexc('6a6a72')):
    """A ledger lying open, 23 wide and 6 deep, seen a little from above: two pages falling away from the gutter, written lines, the block's thickness along the near edge, the cover showing round it."""
    c.shadow(x + 11, base + 0.6, 13, 1.2, 90)
    out = shade(cover, 0.5)
    for (dy, a, b) in ((0, 0, 22), (1, 0, 22), (2, 1, 21), (3, 1, 21), (4, 2, 20), (5, 2, 20)):
        c.hline(x + a, x + b, base - dy, cover if dy else out)
    for (dy, a, b, f) in ((1, 1, 21, 0.72), (2, 2, 20, 1.0), (3, 2, 20, 1.02), (4, 3, 19, 1.05), (5, 3, 19, 1.08)):
        for xx in range(x + a, x + b + 1):
            k = 1.0 - 0.13 * max(0, 3 - abs(xx - (x + 11)))                       # the pages dip into the gutter
            c.put(xx, base - dy, shade(page, f * k * (1.0 if xx < x + 11 else 0.95)))
    for (dy, a, b) in ((4, 4, 8), (3, 3, 9), (4, 13, 18), (3, 13, 16)):
        c.hline(x + a, x + b, base - dy, ink if dy == 3 else shade(ink, 1.25))
    c.put(x + 11, base, shade(out, 0.7))


def car_battery(c, x, base):
    """A car battery on a shelf, 20 wide and 11 high: a ribbed black case, a lit lid with two posts (a red cap, a bare one) and the two leads coming off them."""
    L = K.Layer(c)
    lc = L.c
    K.slab(lc, x, base - 8, x + 18, base, hexc('34363c'), d=2, top=hexc('5a5e66'))
    for xx in range(x + 2, x + 18, 3):
        lc.vline(xx, base - 5, base - 2, hexc('484b52')); lc.vline(xx + 1, base - 5, base - 2, hexc('24262a'))
    lc.rect(x + 5, base - 6, x + 13, base - 4, hexc('d9c25a')); lc.hline(x + 6, x + 11, base - 5, hexc('7a6a28')); lc.hline(x + 5, x + 13, base - 4, hexc('a8923c'))
    for (px_, col) in ((x + 3, hexc('c8402e')), (x + 15, hexc('9aa0a8'))):
        lc.rect(px_, base - 11, px_ + 1, base - 9, col); lc.put(px_, base - 11, shade(col, 1.4)); lc.put(px_ + 1, base - 9, shade(col, 0.6))
    L.flush()


def canvas_back(c, x0, y0, x1, y1, linen=hexc('d6ccae'), wood=hexc('b48a58')):
    """A stretched canvas with its BACK to us: the stretcher's four bars mitred at the corners with their wedges, a cross bar on a tall one, the raw linen sunk behind them."""
    out = shade(wood, 0.4)
    c.box(x0, y0, x1, y1, wood, out)
    c.hline(x0 + 1, x1 - 1, y0 + 1, shade(wood, 1.3)); c.vline(x0 + 1, y0 + 1, y1 - 1, shade(wood, 1.16)); c.vline(x1 - 1, y0 + 2, y1 - 1, shade(wood, 0.72)); c.hline(x0 + 2, x1 - 1, y1 - 1, shade(wood, 0.74))
    ax, ay, bx, by = x0 + 4, y0 + 4, x1 - 4, y1 - 4
    if bx <= ax or by <= ay:
        return
    for y in range(ay, by + 1):
        for x in range(ax, bx + 1):
            f = 0.8 if (y == ay or x == ax) else 1.04 if (x + 2 * y) % 5 == 0 else 1.0                   # the bars' shadow on the linen, its weave
            c.put(x, y, shade(linen, f * (1.0 - 0.10 * (y - ay) / max(1, by - ay))))
    if y1 - y0 > 34:
        m = (y0 + y1) // 2
        c.rect(ax, m - 1, bx, m + 1, wood); c.hline(ax, bx, m - 1, shade(wood, 1.24)); c.hline(ax, bx, m + 1, shade(wood, 0.62)); c.hline(ax, bx, m + 2, shade(linen, 0.72))
    for (kx, ky) in ((ax, ay), (bx, ay), (ax, by), (bx, by)):                                              # the little wedges knocked into the corners
        c.put(kx, ky, shade(wood, 0.6))


def seascape(c, x0, y0, x1, y1, frame=hexc('4a3422')):
    """A picture of a boat under sail in a thin frame: a sky paling to the horizon with a bank of cloud, a sea darkening toward us with broken light on it, the boat's hull, two sails and their reflection."""
    from propkit import mix
    c.box(x0, y0, x1, y1, frame, shade(frame, 0.5))
    c.hline(x0 + 1, x1 - 1, y0 + 1, shade(frame, 1.7)); c.vline(x0 + 1, y0 + 1, y1 - 1, shade(frame, 1.4)); c.vline(x1 - 1, y0 + 2, y1 - 1, shade(frame, 0.75))
    ax, ay, bx, by = x0 + 2, y0 + 2, x1 - 2, y1 - 2
    hz = ay + int(round((by - ay) * 0.52))
    for y in range(ay, by + 1):
        for x in range(ax, bx + 1):
            if y < hz:
                t = (y - ay) / float(max(1, hz - ay))
                col = mix(hexc('6fa2cc'), hexc('dfe6e2'), t)
                if (x * 5 + y * 3) % 13 == 0:
                    col = shade(col, 1.06)
            else:
                t = (y - hz) / float(max(1, by - hz))
                col = mix(hexc('4e86a8'), hexc('1c3c58'), t)
                d = y - hz
                if d % 3 == 2 and (x + d * 5) % (7 + d // 3) < 2 + d // 6:                                       # broken light: short dashes, longer and further apart toward us
                    col = mix(col, hexc('a8cede'), 0.42)
            c.put(x, y, col)
    w = bx - ax
    for (dx, dy, n) in ((w * 0.08, 4, w * 0.34), (w * 0.02, 5, w * 0.52), (w * 0.62, 7, w * 0.3)):             # cloud
        cy = ay + dy
        if cy < hz - 3:
            c.hline(int(ax + dx), min(bx, int(ax + dx + n)), cy, hexc('eef0ea')); c.hline(int(ax + dx) + 1, min(bx, int(ax + dx + n)) - 1, cy + 1, hexc('c4d0d4'))
    mx = ax + int(round(w * 0.5))
    sh = max(5, int(round((hz - ay) * 0.62)))
    c.vline(mx, hz - sh - 1, hz, hexc('3a2a1c'))
    for k in range(sh):                                                                                     # the mainsail and, before the mast, the jib
        n = 1 + int(round(k * 0.62))
        c.hline(mx + 1, min(bx, mx + n), hz - sh + k, hexc('f6f0dc')); c.put(min(bx, mx + n), hz - sh + k, hexc('cfc6ac'))
        m = int(round((k - 2) * 0.45))
        if m > 0:
            c.hline(max(ax, mx - m), mx - 1, hz - sh + k, hexc('dcd4bc'))
    c.hline(max(ax, mx - 4), min(bx, mx + 5), hz, hexc('8a3c28')); c.hline(max(ax, mx - 3), min(bx, mx + 4), hz + 1, hexc('4a2016'))
    for (dy, a, b) in ((2, -3, 4), (4, -1, 3), (6, 0, 2)):                                                       # broken up on the water
        if hz + dy <= by:
            c.hline(max(ax, mx + a), min(bx, mx + b), hz + dy, mix(hexc('f6f0dc'), hexc('2c5674'), 0.55))


def tower_front(c, x0, y0, x1, y1, case=hexc('d6cfb8')):
    """What the front of a desktop computer's tower has on it: two drive bays, a floppy slot, a power button and its light, vents at its foot."""
    lt, dk, blk = shade(case, 1.14), shade(case, 0.72), hexc('2a2a2e')
    c.vline(x0 + 1, y0 + 1, y1 - 1, lt); c.vline(x1 - 1, y0 + 1, y1 - 1, dk)
    for k in range(2):
        yy = y0 + 2 + k * 3
        c.rect(x0 + 3, yy, x1 - 3, yy + 1, shade(case, 0.9)); c.hline(x0 + 3, x1 - 3, yy + 1, dk); c.hline(x0 + 4, x1 - 6, yy, blk if k == 0 else shade(case, 1.08)); c.put(x1 - 4, yy, hexc('6a665a'))
    yy = y0 + 8
    c.hline(x0 + 4, x1 - 6, yy, blk); c.put(x1 - 4, yy, hexc('5ac85a'))
    c.rect(x1 - 5, yy + 2, x1 - 4, yy + 3, shade(case, 0.8)); c.put(x1 - 5, yy + 2, lt)
    for k in range(3):
        if y1 - 2 - k * 2 > yy + 3:
            c.hline(x0 + 3, x0 + 8, y1 - 2 - k * 2, dk)


def pen_pot(c, cx, base, col=hexc('3f6a8a')):
    """A pot of pens and a ruler, 6 wide: they stand IN it."""
    L = K.Layer(c)
    lc = L.c
    K.cyl(lc, cx, base - 5, base, 2.9, col, ry=0.9, inner=shade(col, 0.35))
    def pens(l):
        for (dx, h, pc) in ((-2, 11, hexc('c8b060')), (-1, 9, hexc('2a3a7a')), (0, 12, hexc('b8bcc0')), (1, 10, hexc('b03a30'))):
            l.vline(int(cx) + dx, base - h, base - 4, pc); l.put(int(cx) + dx, base - h, shade(pc, 1.4))
    K.into(lc, cx, base - 5 + 0.3, 2.3, 0.8, pens)
    L.flush()



# ================================================================================================================================ on a laid table (round 59: the painted dining rooms' tableware was
# flat strokes - plates as equals signs, a tureen as a box, wine as a red cross)
MEAT, MEAT_LT, PEAS, MASH = hexc('7a4426'), hexc('a5683c'), hexc('5e8240'), hexc('dccf9e')
STEEL = hexc('c6cdd0')


def plate_down(c, cx, cy, r=5.5, china=hexc('ece6d6'), band=None, food=False, cutlery=None):
    """A plate lying on a table, seen from a little above, its middle on row cy: its shade on the cloth, the rim (lit at the back, turned under at the front), a line of colour round it, the well.
    `food` = what is left of a dinner. `cutlery`: 'laid' = fork and knife either side, 'done' = put together on the plate."""
    ry = max(1.6, r * 0.34)
    c.shadow(cx + 1, cy + 1.4, r + 1.2, ry, 70)
    K.ell(c, cx + 0.5, cy + 1.2, r, ry, shade(china, 0.58))                                        # the underside of the near rim
    K.ell(c, cx + 0.5, cy + 0.5, r, ry, shade(china, 1.04))
    if band is not None:
        K.ell(c, cx + 0.5, cy + 0.5, r - 0.8, ry - 0.35, band)
        K.ell(c, cx + 0.5, cy + 0.5, r - 1.5, ry - 0.6, china)
    K.ell(c, cx + 0.5, cy + 0.7, r - 2.0, max(0.7, ry - 0.8), shade(china, 0.82))                  # the well
    c.put(int(cx - r * 0.6), int(cy - ry * 0.4), hexc('ffffff'))
    if food:
        for (dx, dy, col) in ((-3, 0, MEAT), (-2, 0, MEAT), (-1, 0, shade(MEAT, 0.7)), (-3, -1, MEAT_LT), (-2, -1, MEAT_LT), (1, 0, MASH), (2, 0, shade(MASH, 0.8)), (1, -1, shade(MASH, 1.08)),
                              (0, 1, PEAS), (2, 1, PEAS), (3, 0, shade(PEAS, 1.25)), (-1, 1, shade(PEAS, 0.75))):
            c.put(int(cx) + dx, int(cy) + dy, col)
    if cutlery == 'laid':
        x = int(cx - r - 2)
        for (dx, dy, k) in ((0, -2, 1.15), (0, -1, 1.1), (0, 0, 1.0), (0, 1, 0.85), (0, 2, 0.7), (-1, -2, 1.0), (1, -2, 0.8), (1, -1, 0.7)):      # the fork
            c.put(x + dx, int(cy) + dy, shade(STEEL, k))
        x = int(cx + r + 3)
        for (dy, k) in ((-2, 1.2), (-1, 1.15), (0, 1.0), (1, 0.62), (2, 0.55)):                                                                  # the knife
            c.put(x, int(cy) + dy, shade(STEEL, k))
        c.put(x + 1, int(cy) - 2, shade(STEEL, 0.75)); c.put(x + 1, int(cy) - 1, shade(STEEL, 0.75))
    elif cutlery == 'done':                                                                        # knife and fork laid together across it, their handles on the rim
        c.hline(int(cx) - 2, int(cx + r), int(cy), shade(STEEL, 1.12)); c.hline(int(cx) - 1, int(cx + r) + 1, int(cy) + 1, shade(STEEL, 0.62))


def tureen(c, cx, base, china=hexc('ece6d6'), band=hexc('6a86ac')):
    """A lidded tureen: a foot, a round belly with a line of colour under its rim, the domed lid and its knob, an ear at each side. 17 px wide, 13 high, its foot on row base."""
    K.contact_shadow(c, cx + 0.5, base + 0.5, 7.5, 1.4, 95)
    L = K.Layer(c)
    lc = L.c
    K.cyl(lc, cx + 0.5, base - 1.6, base - 0.6, 3.4, shade(china, 0.82), ry=0.9, n=4)
    K.sphere(lc, cx + 0.5, base - 4.6, 6.8, 3.4, china, gloss=True)
    for x in range(cx - 6, cx + 7):                                                                 # the rim's line, following its bow
        lc.put(x, base - 5 + (1 if abs(x - cx) < 4 else 0), shade(band, 1.1 - 0.05 * (x - cx)))
    K.sphere(lc, cx + 0.5, base - 7.4, 5.6, 2.2, shade(china, 1.04))                                # the lid
    lc.hline(cx - 2, cx, base - 9, hexc('ffffff'))
    lc.put(cx, base - 10, shade(china, 1.1)); lc.put(cx + 1, base - 10, shade(china, 0.8)); lc.put(cx, base - 11, china); lc.put(cx + 1, base - 11, shade(china, 0.75))
    for (x, k) in ((cx - 7, 1.0), (cx + 7, 0.7)):
        lc.vline(x, base - 6, base - 4, shade(china, k))
    L.flush()


def wine_glass(c, cx, base, wine=None, glass=hexc('d6e6e8')):
    """A stemmed glass standing on row base: 5 px across, 11 high - you see the table through it."""
    c.shadow(cx + 1, base + 0.5, 3, 0.8, 70)
    g = glass[:3]
    c.hline(cx - 2, cx + 2, base, shade(glass, 0.92)); c.put(cx + 2, base, shade(glass, 0.6)); c.hline(cx - 1, cx, base - 1, shade(glass, 1.1))
    c.vline(cx, base - 4, base - 2, shade(glass, 0.86))
    for (dy, hw) in ((5, 1), (6, 2), (7, 2), (8, 2), (9, 2), (10, 2)):
        for x in range(cx - hw + 1, cx + hw):
            c.put(x, base - dy, g + (70,))
        c.put(cx - hw, base - dy, g + (235,)); c.put(cx + hw, base - dy, shade(glass, 0.62)[:3] + (225,))
        if wine is not None and dy <= 7:
            c.hline(cx - hw + 1, cx + hw - 1, base - dy, shade(wine, 1.35 if dy == 7 else 1.0))
    if wine is not None:
        c.put(cx - 1, base - 6, shade(wine, 1.6))
    c.hline(cx - 1, cx + 1, base - 11, shade(glass, 1.08))                                          # the rim at the back


def glass_lying(c, x, y, glass=hexc('d6e6e8'), wine=None):
    """The same glass knocked over: its mouth to the left at x, its bowl touching row y, the stem and the foot's disc to the right (12 px long)."""
    g = glass[:3]
    c.shadow(x + 6, y + 1, 6, 0.9, 80)
    for dx, (a, b) in enumerate(((4, 0), (5, 0), (5, 0), (5, 0), (4, 1), (3, 2))):
        for dy in range(b + 1, a):
            c.put(x + dx, y - dy, g + (64,))
        c.put(x + dx, y - a, g + (240,)); c.put(x + dx, y - b, shade(glass, 0.6)[:3] + (235,))
    for dy in range(1, 4):
        c.put(x, y - dy, g + (210,))                                                               # the mouth's lip
    if wine is not None:
        c.hline(x + 1, x + 3, y - 1, wine); c.put(x + 1, y - 2, shade(wine, 1.4))
    c.hline(x + 6, x + 9, y - 2, shade(glass, 1.0)); c.hline(x + 6, x + 9, y - 1, shade(glass, 0.6)[:3] + (150,))
    for dy in range(0, 5):
        c.put(x + 10, y - dy, shade(glass, 1.05 - 0.09 * (4 - dy)))
    c.put(x + 11, y - 3, shade(glass, 0.62)); c.put(x + 11, y - 2, shade(glass, 0.62)); c.put(x + 11, y - 1, shade(glass, 0.55))


def spill(c, cx, cy, rx, ry, col, lean=1):
    """Something poured out over a surface: one main pool and two lobes running off it, a darker near edge, the light on its wet far side."""
    for (dx, dy, k) in ((0, 0.6, 0.62), (0, 0, 1.0)):
        cc = shade(col, k)
        K.ell(c, cx + dx, cy + dy, rx, ry, cc)
        K.ell(c, cx + lean * rx * 0.75, cy + dy + ry * 0.35, rx * 0.55, ry * 0.72, cc)
        K.ell(c, cx - lean * rx * 0.72, cy + dy - ry * 0.15, rx * 0.5, ry * 0.6, cc)
    c.hline(int(cx - rx * 0.4), int(cx + rx * 0.05), int(cy - ry * 0.45), shade(col, 1.7))


def bottle(c, cx, base, col, label=hexc('e8dcc0'), h=13, r=2.4, cap=hexc('c8a050'), shadow=True):
    """A bottle standing on row base - 1: shoulders, a neck, a foil cap, a paper label; the glass lit from the left. (One drawing: the library's row of three, the drinks cabinets.)"""
    if shadow:
        c.shadow(cx + 0.5, base + 0.5, r + 1.4, 1.0, 80)
    b = h - 5
    K.cyl(c, cx, base - b, base - 1, r, col, ry=0.8, gloss=True)
    K.cyl(c, cx, base - h, base - b, 1.1, col, ry=0.5, gloss=True)
    if label is not None:
        c.rect(int(cx) - 1, base - b + 2, int(cx), base - 3, label)
        c.vline(int(cx), base - b + 2, base - 3, shade(label, 0.86))
    if cap is not None:
        c.put(int(cx), base - h - 1, cap)


def tumbler(c, x, base, h=4, spirit=None):
    """A short glass, 4 px wide from x."""
    glass = hexc('d6e6e8')
    c.rect(x + 1, base - h, x + 2, base - 1, glass[:3] + (80,))
    c.vline(x, base - h, base - 1, glass); c.vline(x + 3, base - h, base - 1, shade(glass, 0.6)); c.hline(x, x + 3, base, shade(glass, 0.78)); c.hline(x + 1, x + 2, base - h - 1, shade(glass, 0.95))
    if spirit is not None:
        c.hline(x + 1, x + 2, base - 1, spirit); c.hline(x + 1, x + 2, base - 2, shade(spirit, 1.3))


def candelabra(c, cx, base, metal=hexc('c8ccd0'), arm=4, candles=((6, True), (6, True), (6, True))):
    """A three-branched candelabrum: a turned foot, a stem with a knop, two arms sweeping out and up, a drip pan under every candle. `candles` = (height, lit) left, middle, right; a height of 0
    leaves the cup bare with a bead of wax. `arm` = how far the arms reach."""
    K.contact_shadow(c, cx + 0.5, base + 0.5, 5.5, 1.2, 95)
    L = K.Layer(c)
    lc = L.c
    lt, dk = shade(metal, 1.3), shade(metal, 0.62)
    K.cyl(lc, cx + 0.5, base - 1.6, base - 0.6, 3.4, metal, ry=1.0, gloss=True)
    lc.vline(cx, base - 12, base - 2, lt); lc.vline(cx + 1, base - 12, base - 2, dk)
    K.sphere(lc, cx + 1.0, base - 5.5, 2.0, 1.8, metal, gloss=True)
    n = arm
    for s in (-1, 1):                                                                              # an arm: out from the stem, dipping, then up to its cup
        for i in range(1, n + 1):
            f = i / float(n)
            dip = int(round(2.0 * math.sin(math.pi * min(1.0, f * 1.05))))
            y = base - 10 + dip
            x = cx + s * i if s < 0 else cx + 1 + i
            lc.put(x, y, metal if s < 0 else shade(metal, 0.86)); lc.put(x, y + 1, dk)
    wide = arm >= 6
    for k, (h, lit) in enumerate(candles):
        x = (cx - arm, cx, cx + 1 + arm)[k]
        y = base - (13 if k == 1 else 11)
        lc.hline(x - 1, x + (2 if k == 1 else 1), y, lt); lc.put(x + (2 if k == 1 else 1), y, dk)      # the pan
        lc.put(x, y + 1, metal)
        w = 1 if wide or k == 1 else 0
        for j in range(1, h + 1):
            lc.put(x, y - j, hexc('f0e9d4'))
            if w:
                lc.put(x + 1, y - j, hexc('c4baa0'))
        if h and wide:                                                                             # wax run down the shaded side
            lc.put(x + 1, y - max(1, h - 2), hexc('ded5bc'))
        if lit and h:
            lc.put(x, y - h - 1, hexc('ffe9a0')); lc.put(x, y - h - 2, hexc('f8b850'))
        elif h:
            lc.put(x, y - h - 1, hexc('3a2a20'))
        else:
            lc.put(x, y - 1, hexc('d8cfb4'))
    L.flush()


# ================================================================================================================================ party things
def balloon(c, x, y, col, tie, rx=4.8, ry=5.8, seed=0, thread=hexc('b4aa92')):
    """A balloon on its thread: a round skin with a soft highlight, the tied end, one thread with a lazy curl down to `tie` = (x, y)."""
    n = max(8, int(abs(tie[1] - y) * 1.3))
    pts = []
    for i in range(n + 1):
        t = i / float(n)
        px = x + (tie[0] - x) * t ** 1.4 + math.sin(t * 6.283 + seed) * 0.8 * (1 - t)
        p = (int(round(px)), int(round(y + ry + 0.6 + (tie[1] - y - ry - 0.6) * t)))
        if not pts or p != pts[-1]:
            pts.append(p)
    for i, (a, b) in enumerate(pts):
        c.put(a, b, shade(thread, 1.1 if i % 5 < 3 else 0.86))
    L = K.Layer(c)
    lc = L.c
    K.sphere(lc, x + 0.5, y + 0.5, rx, ry, col, n=6, lo=0.52, hi=1.36, gloss=True)
    sx, sy = int(round(x - rx * 0.42)), int(round(y - ry * 0.35))
    lc.put(sx, sy + 1, shade(col, 1.5))
    lc.put(int(x), int(y + ry + 0.5), shade(col, 0.62)); lc.put(int(x) + 1, int(y + ry + 0.5), shade(col, 0.5))      # the tied end
    L.flush()


def bunting(c, x0, x1, y, sag, cols, step=10, string=hexc('6a5438')):
    """Paper pennants on a sagging string: each a folded triangle, its left half lit, its right half turned away, a hem over the string, its shade on the wall."""
    ys = {}
    for x in range(x0, x1 + 1):
        t = (x - x0) / float(x1 - x0)
        ys[x] = y + int(round(4 * sag * t * (1 - t)))
    for x in range(x0, x1 + 1):
        c.put(x + 1, ys[x] + 2, hexc('000000', 34))
        c.put(x, ys[x], string)
    k = 0
    for x in range(x0 + step // 2, x1 - 3, step):
        col, top = cols[k % len(cols)], ys[x]
        k += 1
        for r, hw in enumerate((3, 3, 2, 2, 1, 1, 0)):
            for dx in range(-hw, hw + 1):
                c.put(x + dx + 2, top + 2 + r, hexc('000000', 40))
        for r, hw in enumerate((3, 3, 2, 2, 1, 1, 0)):
            for dx in range(-hw, hw + 1):
                c.put(x + dx, top + r, shade(col, 1.34 if r == 0 else (1.12 if dx < 0 else 0.98 if dx == 0 else 0.76)))
    for x in (x0, x1):                                                                             # a pin at each end
        c.put(x, y - 1, hexc('d8dcde')); c.put(x + 1, y, hexc('6a6e72'))


def hammer(c, x, base, wood=hexc('b98a56'), steel=hexc('8a9094')):
    """A claw hammer dropped on the floor, seen from a little above: the ash handle to the left, the head across its end - the round face toward us, the claw curling away. 17 px long from x, the
    face's near edge on row base."""
    c.shadow(x + 6, base - 1, 7, 1.0, 80); c.shadow(x + 14, base + 1, 4, 1.0, 100)
    L = K.Layer(c)
    lc = L.c
    for i in range(13):
        lc.put(x + i, base - 5, shade(wood, 1.28 if i % 5 else 1.1)); lc.put(x + i, base - 4, shade(wood, 0.92)); lc.put(x + i, base - 3, shade(wood, 0.6))
    lc.vline(x, base - 5, base - 3, shade(wood, 0.7))
    for (dy, a, b) in ((9, 12, 13), (8, 12, 14), (7, 13, 15), (6, 13, 15), (5, 13, 15), (4, 13, 15), (3, 13, 15), (2, 12, 16), (1, 12, 16), (0, 12, 16)):
        for dx in range(a, b + 1):
            k = 1.36 if dx == a else 0.62 if dx == b else 1.0
            lc.put(x + dx, base - dy, shade(steel, k * (0.72 if dy == 0 else 1.1 if dy == 2 else 1.0)))
    lc.put(x + 11, base - 9, shade(steel, 1.2))                                                     # the claw's tip, and the slot in it
    lc.put(x + 14, base - 8, shade(steel, 0.45))
    L.flush()


# ================================================================================================================================ marks
def hand_print(c, x, y, col, thin=None, dark=None, side=1, small=False, drag=0, seed=1, drip=True):
    """The print of a hand pressed on a wall: finger pads, the joints a lighter gap, the knuckles, the hollow of the palm paler than its heel, the thumb out to `side`. 11 px wide, 12 high from its
    upper left corner (x, y); `small` = a child's, 7 x 8. `drag` = how many rows it was pulled down. (One drawing: as an oval with four sticks on it a hand read as a fork.)"""
    rng = random.Random(seed)
    thin = thin or col[:3] + (int((col[3] if len(col) > 3 else 255) * 0.62),)
    dark = dark or shade(col, 0.78)
    if small:
        rows = ('..o.o...', '.oo.oo..', '.+o.o+..', '.o+.+o.o', '.oOoOo+.', '.OoooOo.', '.o++oO..', '..OOO...')
    else:
        rows = ('....o......',
                '..o.o.o....',
                '..o.o.o....',
                'o.+.+.+....',
                'o.o.o.o....',
                '+.+.+.+...o',
                'oooOoOoo.oo',
                '.OoooooO+o.',
                '.Oo+++oooo.',
                '.oO+++oOo..',
                '..OOooOO...',
                '...OOOO....')
    w = len(rows[0])
    for r, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == '.':
                continue
            px = x + (i if side > 0 else w - 1 - i)
            c.put(px, y + r, {'o': col, 'O': dark, '+': thin}[ch])
    h = len(rows)
    body = range(1, 7) if not small else range(1, 5)
    if drag:
        for i in body:
            n = max(1, int(drag * rng.uniform(0.45, 1.0)))
            px = x + (i if side > 0 else w - 1 - i)
            for k in range(n):
                f = k / float(n)
                if rng.random() < 0.95 - 0.45 * f:
                    c.put(px, y + h - 1 + k, thin if f > 0.35 else col)
    elif drip:
        i = 4 if not small else 3
        px = x + (i if side > 0 else w - 1 - i)
        n = rng.randrange(4, 9) if not small else rng.randrange(2, 5)
        c.vline(px, y + h, y + h + n, col); c.put(px, y + h + n + 1, dark)


# ================================================================================================================================ what stands on a kitchen shelf (round 59: every open cupboard, larder and
# fridge held plain coloured blocks - packets with no top, tins with no end, a bucket as a blue square. One set of goods, in the library's units and the painted kitchens alike.)
def packet(c, x, base, w, h, col, band=None):
    """A box or packet of food stood on row base - 1, `w` wide and `h` high: its top seen a little from above, the front lit from the left, the end in shade, a printed band with a line of type on it."""
    top = base - h
    for y in range(top + 1, base):
        f = (y - top) / float(max(1, h))
        c.hline(x, x + w - 1, y, shade(col, 1.06 - 0.20 * f))
    c.hline(x + (1 if w > 4 else 0), x + w - 1, top, shade(col, 1.45))
    c.vline(x, top + 1, base - 1, shade(col, 1.26))
    c.vline(x + w - 1, top + 1, base - 1, shade(col, 0.60))
    if h >= 5 and w >= 4:
        band = band or (hexc('ece4cc') if sum(col[:3]) < 480 else shade(col, 0.52))
        by = top + 2 + (h - 4) // 3
        c.hline(x + 1, x + w - 2, by, band); c.hline(x + 1, x + w - 2, by + 1, shade(band, 0.86))
        if h >= 8 and w >= 5:
            c.hline(x + 1, x + w - 3, by + 1, shade(col, 0.55))
            c.put(x + w // 2, base - 3, shade(band, 0.95))
    c.hline(x, x + w - 1, base - 1, shade(col, 0.56))


def can(c, cx, base, r, h, label, metal=hexc('b8bebf')):
    """A tin of food stood on row base - 1: the rolled seam at each end, a paper label round it, the ridged lid seen a little from above."""
    x0, x1 = int(round(cx - r)), int(round(cx + r)) - 1
    n = float(max(1, x1 - x0))
    for x in range(x0, x1 + 1):
        u = (x - x0) / n
        k = 1.24 - 0.72 * u ** 1.5
        for y in range(base - h + 1, base):
            c.put(x, y, shade(label, k))
        c.put(x, base - h + 1, shade(metal, k)); c.put(x, base - 1, shade(metal, k * 0.72))
        c.put(x, base - h, shade(metal, 1.18 if 0 < u < 1 else 0.86))
    if h >= 6:
        c.hline(x0 + 1, x1 - 1, base - h + 3, shade(hexc('ece4cc'), 0.98))
    c.put(x0 + 1, base - h, hexc('eef2f2'))


def jar(c, cx, base, r, h, fill, lid=hexc('c8a050')):
    """A glass jar stood on row base - 1: what is in it up to its shoulder, the clear glass over that, a screw lid with its lit top, a streak of light down the left."""
    x0, x1 = int(round(cx - r)), int(round(cx + r)) - 1
    n = float(max(1, x1 - x0))
    glass = hexc('cfdcdc')
    for x in range(x0, x1 + 1):
        u = (x - x0) / n
        k = 1.16 - 0.62 * u ** 1.5
        for y in range(base - h + 2, base):
            c.put(x, y, shade(glass, k * 0.82) if y == base - h + 2 else shade(fill, k * (0.72 if y == base - 1 else 1.0)))
        c.put(x, base - h + 1, shade(lid, k)); c.put(x, base - h, shade(lid, 1.34 if x < x1 else 0.9))
    c.vline(x0 + 1 if x1 - x0 > 2 else x0, base - h + 3, base - 3, shade(fill, 1.75))


def sack(c, x, base, w, h, col=hexc('e0d6bc'), mark=hexc('5a7aa0')):
    """A paper bag of flour or sugar: a soft block, its top folded over and pinched, creases at the corners, a printed mark."""
    top = base - h
    for y in range(top + 2, base):
        f = (y - top) / float(h)
        ins = 1 if y == top + 2 or y == base - 1 else 0
        for xx in range(x + ins, x + w - ins):
            u = (xx - x) / float(max(1, w - 1))
            c.put(xx, y, shade(col, (1.10 - 0.42 * u ** 1.6) * (1.0 - 0.12 * f)))
    c.hline(x + 1, x + w - 2, top + 1, shade(col, 0.70))                                              # the shade under the fold
    c.hline(x + 1, x + w - 2, top, shade(col, 1.16)); c.put(x + w - 2, top, shade(col, 0.8))
    c.put(x + 1, top + 4, shade(col, 0.78)); c.put(x + w - 2, base - 3, shade(col, 0.55))
    if w >= 5:
        c.hline(x + 1, x + w - 3, base - h // 2, mark); c.hline(x + 2, x + w - 3, base - h // 2 + 1, shade(mark, 0.8))


GOODS_COLS = (hexc('d4b04a'), hexc('b84a3a'), hexc('5e8a54'), hexc('e4dcc4'), hexc('8a6238'), hexc('4f6f8a'), hexc('d0803a'))


def goods(c, x0, x1, base, room=9, seed=1, kinds=None):
    """A shelf of food: things stood side by side on row base - 1 from x0 to x1, none higher than `room` rows, each casting its shade on the back of the cupboard. The same seed is always the same shelf."""
    rng = random.Random(seed * 131 + 7)
    kinds = list(kinds or ('packet', 'can', 'jar', 'packet', 'can', 'sack', 'jar', 'can'))
    rng.shuffle(kinds)
    cols = list(GOODS_COLS)
    rng.shuffle(cols)
    x, i, row = x0, 0, []
    while True:
        kind, col = kinds[i % len(kinds)], cols[i % len(cols)]
        w = {'packet': rng.choice((4, 5, 5)), 'can': rng.choice((4, 4, 5)), 'jar': 4, 'sack': rng.choice((5, 6))}[kind]
        if x + w - 1 > x1:
            break
        h = {'packet': rng.randint(max(5, room - 3), room), 'can': min(room, rng.choice((5, 6, 6))), 'jar': min(room, rng.choice((6, 7))), 'sack': min(room, rng.choice((7, 8)))}[kind]
        row.append((kind, x, w, h, col))
        x += w + rng.choice((0, 1, 1))
        i += 1
    slack = x1 - (row[-1][1] + row[-1][2] - 1) if row else 0                                           # what is left over is left between two of them, not all at one end
    cut = rng.randrange(0, len(row) + 1) if row else 0
    for k, (kind, gx, w, h, col) in enumerate(row):
        gx += slack if k >= cut else 0
        for y in range(base - h + 1, base):
            q = c.px[gx + w, y] if gx + w <= x1 else None
            if q is not None and q[3]:
                c.put(gx + w, y, shade(q, 0.62))                                                      # its shade on the board behind
        if kind == 'packet':
            packet(c, gx, base, w, h, col)
        elif kind == 'can':
            can(c, gx + w / 2.0, base, w / 2.0, h, col)
        elif kind == 'jar':
            jar(c, gx + w / 2.0, base, w / 2.0, h, col if sum(col[:3]) < 560 else hexc('8a3a2a'), lid=(hexc('c8a050'), hexc('b0b6b8'), hexc('b84a3a'))[k % 3])
        else:
            sack(c, gx, base, w, h)


def shelf_board(c, x0, x1, y, wood, room=None):
    """A shelf seen from a little above, inside a cupboard: its top (row y - 1), its lit front edge (row y), the shade it throws on what is under it."""
    c.hline(x0, x1, y - 1, shade(wood, 0.78)); c.hline(x0, x1, y, shade(wood, 1.18))
    for x in range(x0, x1 + 1):
        for (dy, k) in ((1, 0.52), (2, 0.72)):
            q = c.px[x, y + dy]
            if q[3]:
                c.put(x, y + dy, shade(q, k))


def bucket_small(c, cx, base, h=9, r=4.6, col=hexc('4f6f8a')):
    """A plastic bucket stood under a sink: it widens to its rim, a dark mouth, the wire handle fallen to the front."""
    K.frustum(c, cx, base - h, base - 2, r, r * 0.78, col, ry_t=1.3, ry_b=1.0, inner=shade(col, 0.32), rim=shade(col, 1.4))
    for k in range(int(-r) + 1, int(r)):                                                              # the handle, a bow hanging below the rim
        c.put(int(cx) + k, base - h + 2 + int(round(2.4 * (1.0 - (k / float(r)) ** 2))), hexc('c4cacc') if k < 1 else hexc('8a9094'))


# ================================================================================================================================ on a kitchen table, on a kitchen floor
def loaf(c, x, base, crust=hexc('b87838')):
    """A tin loaf, cut: 13 wide and 7 high, its domed crust lit from the left, the white of the cut end on the right, two slices fallen from it."""
    c.shadow(x + 8, base + 0.5, 10, 1.1, 80)
    for (dy, a, b) in ((6, 1, 8), (5, 0, 9), (4, 0, 9), (3, 0, 9), (2, 0, 9), (1, 0, 9), (0, 1, 9)):
        for dx in range(a, b + 1):
            c.put(x + dx, base - dy, shade(crust, (1.34 if dy == 6 else 1.16 if dy == 5 else 1.0 if dy > 2 else 0.80) * (1.10 if dx < 2 else 1.0)))
    for (dx, dy) in ((3, 6), (6, 6), (4, 5), (7, 5)):
        c.put(x + dx, base - dy, shade(crust, 0.78))                                                  # the crust's splits
    crumb = hexc('f0e2c0')
    for (dy, a, b) in ((5, 9, 11), (4, 9, 12), (3, 9, 12), (2, 9, 12), (1, 9, 12), (0, 9, 12)):
        c.hline(x + a, x + b, base - dy, shade(crumb, 1.0 if dy > 2 else 0.90))
        c.put(x + b, base - dy, shade(crust, 0.8))
    c.hline(x + 9, x + 11, base - 6, shade(crust, 1.1))
    c.hline(x + 14, x + 19, base, shade(crust, 0.9)); c.hline(x + 14, x + 19, base - 1, crumb); c.hline(x + 15, x + 20, base - 2, shade(crumb, 0.94)); c.put(x + 20, base - 1, shade(crust, 0.8))
    c.put(x + 13, base + 1, crumb); c.put(x + 16, base + 1, crumb); c.put(x + 22, base, crumb)        # crumbs


def jug(c, cx, base, col=hexc('5f7896'), h=11):
    """An earthenware jug: a round belly, a narrower neck, a lip that pours to the left, an ear, a pale band."""
    K.contact_shadow(c, cx + 0.5, base + 0.5, 4.8, 1.1, 90)
    L = K.Layer(c)
    lc = L.c
    K.sphere(lc, cx + 0.0, base - 4.0, 4.2, 3.9, col, gloss=True)
    K.cyl(lc, cx + 0.0, base - h + 1, base - 6, 2.6, col, ry=0.9, cap=True, inner=shade(col, 0.32))
    lc.put(int(cx) - 4, base - h, shade(col, 1.3)); lc.put(int(cx) - 3, base - h, shade(col, 1.3))
    for (dx, dy) in ((3, -h + 2), (4, -h + 2), (5, -h + 3), (5, -h + 4), (5, -h + 5), (4, -h + 6)):
        lc.put(int(cx) + dx, base + dy, shade(col, 0.72))
    for dx in range(-4, 4):
        lc.put(int(cx) + dx, base - 4, shade(hexc('d8d0b8'), 1.1 - 0.06 * (dx + 4)))
    L.flush()


def carrier_bag(c, cx, base, w=13, h=12, col=hexc('e6e0cc'), mark=None, seed=1, handles=5):
    """A full plastic carrier bag slumped on a surface: gathered at the neck, bulging where the shopping is, creases running down from the handles, the two loops standing up, a printed panel; lit from
    the left, its right side and its foot in shade."""
    rng = random.Random(seed)
    hw = w / 2.0
    mark = mark or (hexc('b84a3a') if sum(col[:3]) > 560 else hexc('ece4cc'))
    K.contact_shadow(c, cx + 0.5, base + 0.5, hw + 0.8, 1.3, 95)
    L = K.Layer(c)
    lc = L.c
    lump = [rng.uniform(-0.5, 0.6) for _ in range(6)]
    for y in range(base - h, base + 1):
        f = (y - (base - h)) / float(h)
        half = hw * (0.60 + 0.42 * math.sin(min(1.0, f * 1.15) * math.pi / 2.0)) - (0.9 if y == base else 0.0)
        a, b = int(round(cx - half - 0.4 * lump[int(f * 5)])), int(round(cx + half + 0.4 * lump[5 - int(f * 5)])) - 1
        for x in range(a, b + 1):
            u = (x - a) / float(max(1, b - a))
            k = 1.14 - 0.46 * u ** 1.5 - 0.16 * f
            lc.put(x, y, shade(col, k))
    for (sx, ex, k) in ((-0.42, -0.72, 0.80), (-0.18, -0.10, 1.14), (0.10, 0.28, 0.80), (0.40, 0.66, 0.72)):       # the creases, from the neck out to where the shopping pushes
        lc.line(int(cx + sx * hw), base - h + 1, int(cx + ex * hw), base - 3, shade(col, k))
    for dy in (0, 1, 2):                                                                             # the printed panel, wrinkled
        for dx in range(-int(hw * 0.45), int(hw * 0.45) + 1):
            if (dx + dy * 2 + seed) % 5:
                lc.put(int(cx) + dx, base - h // 2 + dy, shade(mark, 1.06 - 0.10 * dy - 0.05 * dx))
    n = int(hw * 0.62)
    for (a, k, up) in ((-n, 1.0, 0), (1, 0.78, 1)):                                                  # the two loops, one behind the other
        lc.vline(int(cx) + a, base - h - handles + 1 + up, base - h, shade(col, k)); lc.vline(int(cx) + a + n - 1, base - h - handles + 1 + up, base - h, shade(col, k * 0.74))
        lc.hline(int(cx) + a, int(cx) + a + n - 1, base - h - handles + up, shade(col, k * 1.08))
    L.flush()


def paper_lying(c, x, y, w=20, d=7, skew=-3, paper=hexc('dcd4bc'), seed=1, thick=1):
    """A folded newspaper lying on the floor: its near left corner at (x, y), `w` wide, `d` rows deep, its far edge drawn `skew` px over; a masthead, a grey picture, columns of print; the fold's thickness
    along the near edge and its shade on the floor."""
    rng = random.Random(seed)
    ink, grey = hexc('4a463e'), hexc('8c8674')
    for k in range(thick + 1):                                                                       # the shade it throws, then the edge of the fold
        c.hline(x + 1, x + w, y + 1 + k, hexc('1c1814', 110) if k == thick else shade(paper, 0.62))
    pic = (int(w * 0.56), int(w * 0.90))
    for r in range(d):                                                                                # r = 0 the near edge
        t = r / float(max(1, d - 1))
        ins = int(round(t * w * 0.05))
        x0 = x + int(round(skew * t)) + ins
        n = w - 2 * ins
        for i in range(n):
            u = i / float(n)
            col = shade(paper, (0.92 + 0.12 * t) * (1.03 if u < 0.5 else 0.95) * (0.84 if abs(u - 0.5) < 0.6 / n else 1.0))
            c.put(x0 + i, y - r, col)
        if r == d - 2:                                                                                # the masthead
            for i in range(int(n * 0.10), int(n * 0.90)):
                if i % 5 != 4:
                    c.put(x0 + i, y - r, ink)
        elif 0 < r < d - 2:
            for i in range(int(n * 0.08), int(n * 0.92)):
                if pic[0] <= i * w / float(n) <= pic[1] and r >= 2:
                    c.put(x0 + i, y - r, shade(grey, 0.8 + 0.12 * ((i + r) % 3)))
                elif r % 2 == 1 and i % 6 != 5 and rng.random() < 0.86:
                    c.put(x0 + i, y - r, shade(grey, 1.12))
    c.vline(x + w - 1, y - 1, y, shade(paper, 0.7))


def pet_bowl(c, cx, base, col=hexc('5a86ac'), food=hexc('6a4a2a'), r=6):
    """A cat's bowl on the floor, seen from above: a round dish, its rolled rim lit at the back, the near side of it turning under, what is left of a dinner at the bottom."""
    K.contact_shadow(c, cx + 0.5, base + 0.5, r + 1.0, 1.4, 100)
    for (dy, half, k) in ((0, r - 1, 0.55), (1, r, 0.78), (2, r, 0.96)):                                # the side, widening to its foot
        for dx in range(-half, half):
            c.put(int(cx) + dx, base - dy, shade(col, k * (1.18 - 0.5 * ((dx + half) / float(2 * half)) ** 1.5)))
    K.ell(c, int(cx), base - 3.0, r, 2.1, shade(col, 1.36))                                            # the rim
    K.ell(c, int(cx), base - 2.9, r - 1.2, 1.4, shade(col, 0.5))                                       # the hollow
    for (dx, dy, k) in ((-3, 0, 1.0), (-2, 0, 1.15), (-1, 0, 0.9), (0, 0, 1.1), (1, 0, 0.85), (-2, -1, 1.35), (-1, -1, 1.2), (0, -1, 1.3)):
        c.put(int(cx) + dx, base - 3 + dy, shade(food, k))


def tin_lying(c, x, y, r=3, n=8, label=hexc('c9763a'), metal=hexc('b8bebf'), lid=True):
    """An opened tin rolled on its side, resting on row y: `n` long and 2 r high, the label round its middle, its open end to the right with the dark inside, the lid that was cut out of it on the floor."""
    c.shadow(x + n // 2 + 1, y + 1, n // 2 + 2, 1.0, 95)
    h = 2 * r
    for dy in range(h):
        f = dy / float(h - 1)
        k = 0.58 + 0.86 * f if f < 0.85 else 1.14                                                      # round: dark under, lit along its upper side
        c.hline(x + 1, x + n - 2, y - dy, shade(label, k))
        c.put(x, y - dy, shade(metal, k * 0.92))
        if 0 < dy < h - 1:                                                                             # the mouth, a narrow oval: its near edge, the dark, its far edge
            c.put(x + n - 1, y - dy, shade(metal, k * 1.02)); c.put(x + n, y - dy, hexc('241c18')); c.put(x + n + 1, y - dy, shade(metal, 0.72 + 0.1 * dy))
        else:
            c.put(x + n - 1, y - dy, shade(metal, k)); c.put(x + n, y - dy, shade(metal, 1.2 if dy else 0.6))
    if lid:
        c.hline(x + n + 4, x + n + 7, y + 1, shade(metal, 1.16)); c.hline(x + n + 5, x + n + 8, y + 2, hexc('1c1814', 100)); c.put(x + n + 7, y + 1, shade(metal, 0.8))


def chair_beyond(c, cx, base, wood, seat=None, style='ladder', yaw=0):
    """A chair on the far side of a table, turned to it: the same 3D chair the rooms' other tables have (draw it first, then the table over its legs)."""
    import chair3d as C3
    seat = seat or shade(wood, 1.12)
    C3.draw_model(c, cx, base, C3.dining_chair(style), yaw, {'fab': seat, 'wood': wood, 'seat': seat}, srad=10)


def door_ajar(c, x, y0, y1, n, side, door, lt, dk, drop=(2, 4)):
    """A cupboard door hanging open, seen nearly edge-on: hinged at column x, `n` px wide on the picture, swung out to `side` (-1 left, 1 right). Its free edge is nearer to us, so it hangs lower there
    (`drop` = rows at its top, at its bottom). What shows is its inside, in shade; the free edge catches the light."""
    for i in range(n):
        f = i / float(max(1, n - 1))
        xx = x + side * i
        a, b = y0 + int(round(drop[0] * f)), y1 + int(round(drop[1] * f))
        for y in range(a, b + 1):
            c.put(xx, y, shade(door, (0.60 + 0.20 * f) * (1.06 - 0.16 * (y - a) / float(max(1, b - a)))))
        if n >= 4 and 0 < i < n - 1:                                                                  # the rails of its frame
            c.put(xx, a + 3, shade(dk, 0.72)); c.put(xx, b - 3, shade(dk, 0.72))
        c.put(xx, a, shade(lt, 0.92)); c.put(xx, b, shade(dk, 0.55))
    c.vline(x, y0, y1, shade(dk, 0.50))
    if n >= 2:
        xx = x + side * (n - 1)
        c.vline(xx, y0 + drop[0], y1 + drop[1] - 1, shade(lt, 1.02))


def cupboard(c, x0, y0, x1, y1, inside, wood, shelves=1, seed=1, floor=None, kinds=None, clear=None):
    """An open cupboard: the dark inside, deeper at the top and down its left side, `shelves` boards across it, food on every board and on its floor (`floor` = a function (c, x0, x1, base) that stands
    something else there: a bucket, a stack of bowls). `clear` = {bay, counted from the top: columns at its right-hand end with nothing in them}: room for a thing the room stands there itself."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c.put(x, y, shade(inside, 1.12 if y > y0 + 1 else 0.7))
    c.vline(x0, y0, y1, shade(inside, 0.72)); c.vline(x1, y0, y1, shade(inside, 1.16))
    h = (y1 + 1 - y0) / float(shelves + 1)
    at = [y0 + int(round(h * (k + 1))) for k in range(shelves)]
    lo = y0
    for k, y in enumerate(at + [y1 + 2]):
        room = min(12, y - lo - 3)
        if k < shelves or floor is None:
            goods(c, x0 + 1, x1 - 1 - (clear or {}).get(k, 0), y - 1, room=max(5, room), seed=seed * 5 + k, kinds=kinds)
        else:
            floor(c, x0, x1, y - 1)
        if k < shelves:
            shelf_board(c, x0, x1, y, wood)
        lo = y


def fridge_inside(c, x0, y0, x1, y1, milk=True):
    """What is in an open fridge: a lit white box, its left wall catching the lamp, wire shelves, a week's food - jars and a butter dish, milk and sauce, a covered plate - and the salad drawer at the
    bottom with a lettuce and tomatoes behind its clear front."""
    back = hexc('ccd8d6')
    for y in range(y0, y1 + 1):
        f = (y - y0) / float(max(1, y1 - y0))
        c.hline(x0, x1, y, shade(back, 1.12 - 0.22 * f))
    c.vline(x0, y0, y1, hexc('eef4f2')); c.vline(x0 + 1, y0, y1, hexc('e2eae8')); c.vline(x1, y0, y1, shade(back, 0.72)); c.hline(x0, x1, y0, shade(back, 0.72))
    w = x1 - x0 + 1
    c.rect(x0 + w // 2 - 2, y0 + 1, x0 + w // 2 + 1, y0 + 2, hexc('fff6cc'))                         # the lamp
    crisp = y1 - 9
    n = max(2, (crisp - y0) // 15)
    step = (crisp - y0) / float(n)
    P = {'m': hexc('f4f2ea'), 'b': hexc('4a72ac'), 'r': hexc('b84a3a'), 'g': hexc('6e8a3e'), 'y': hexc('e2c458'), 'o': hexc('d0803a')}
    for k in range(n):
        y = y0 + int(round(step * (k + 1))) - 1
        c.hline(x0 + 1, x1 - 1, y, hexc('8e9c9a')); c.hline(x0 + 1, x1 - 1, y + 1, hexc('eef4f2')); c.hline(x0 + 2, x1 - 1, y + 2, shade(back, 0.84))
        room = int(step) - 4
        x = x0 + 3
        if k % 3 == 0:                                                                               # jars, a butter dish
            jar(c, x + 2, y, 2, min(room, 7), P['g'], lid=hexc('b0b6b8')); jar(c, x + 7, y, 2, min(room, 6), P['r'])
            if x + 17 < x1:
                packet(c, x + 11, y, 7, 4, P['y'], band=P['m'])
            if x + 23 < x1:
                can(c, x + 21, y, 2, min(room, 6), P['b'])
        elif k % 3 == 1:                                                                             # milk, sauce, a covered plate
            if milk:
                packet(c, x, y, 5, min(room, 10), P['m'], band=P['b'])
            bottle(c, x + 8, y, P['r'], label=P['m'], h=min(room, 10), r=1.6, cap=P['m'], shadow=False)
            if x + 20 < x1:
                K.ell(c, x + 16, y - 1.0, 4.5, 1.5, P['m']); K.sphere(c, x + 16, y - 2.6, 3.0, 1.8, hexc('a86a3a')); c.hline(x + 13, x + 17, y - 4, hexc('eaf2f2'))
        else:
            sack(c, x, y, 6, min(room, 7), hexc('e4dcc4')); jar(c, x + 10, y, 2, min(room, 7), P['o'])
            if x + 18 < x1:
                packet(c, x + 14, y, 5, min(room, 8), P['g'])
    c.rect(x0 + 1, crisp + 1, x1 - 1, y1 - 1, hexc('b4c4c2'))                                        # the salad drawer
    for (dx, r, col) in ((5, 3.0, P['g']), (12, 2.0, P['r']), (16, 2.0, P['r']), (21, 2.4, hexc('8aa84e'))):
        if x0 + dx + r < x1 - 1:
            K.sphere(c, x0 + dx + 0.5, y1 - 1 - r, r, r, col, gloss=True)
    c.hline(x0 + 1, x1 - 1, crisp + 1, hexc('f4f8f8')); c.hline(x0 + 1, x1 - 1, crisp + 2, hexc('e6eeee', 170))
    c.hline(x0 + 1, x1 - 1, y1, shade(back, 0.6))


def fridge_door(c, x, y0, y1, n, col):
    """An open fridge door seen nearly edge-on, hinged at column x, `n` px wide back to the left: its white inside in shade, the bins across it with eggs, sauce and a carton standing in them, the rubber
    seal along the edge that is nearer to us."""
    inside = shade(col, 0.80)
    for i in range(n):
        f = i / float(max(1, n - 1))
        for y in range(y0, y1 + 1):
            c.put(x - i, y, shade(inside, (0.86 + 0.18 * f) * (1.04 - 0.14 * (y - y0) / float(y1 - y0))))
    c.vline(x, y0, y1, shade(col, 0.52)); c.vline(x - n + 1, y0, y1, shade(col, 1.12)); c.vline(x - n + 2, y0 + 1, y1 - 1, shade(col, 0.58))
    c.hline(x - n + 1, x, y0, shade(col, 1.02)); c.hline(x - n + 1, x, y1, shade(col, 0.48))
    if n < 5:
        return
    H = y1 - y0
    for k, (f, stuff) in enumerate(((0.20, 'eggs'), (0.45, 'sauce'), (0.72, 'carton'))):
        y = y0 + int(H * f)
        a, b = x - n + 3, x - 1
        if stuff == 'eggs':
            for xx in range(a, b, 3):
                c.rect(xx, y - 2, xx + 1, y - 1, hexc('ecd8b4')); c.put(xx, y - 2, hexc('f8ecd0'))
        elif stuff == 'sauce':
            c.rect(a, y - 7, a + 1, y - 1, hexc('b84a3a')); c.put(a, y - 8, hexc('f0ece0')); c.vline(a + 1, y - 7, y - 1, hexc('7e2e24'))
            if b - a > 5:
                c.rect(a + 3, y - 5, a + 4, y - 1, hexc('dcb040')); c.vline(a + 4, y - 5, y - 1, hexc('9a7624'))
        else:
            c.rect(a, y - 9, a + 2, y - 1, hexc('f0ece0')); c.hline(a, a + 2, y - 6, hexc('4a72ac')); c.vline(a + 2, y - 9, y - 1, hexc('b8b4a8'))
        c.hline(a, b, y, hexc('dfe6e6')); c.hline(a, b, y + 1, hexc('9aa6a6')); c.hline(a, b, y + 2, shade(inside, 0.62))


def basket_veg(c, cx, base):
    """A round wicker basket of vegetables stood on row base: 18 wide, 15 high - potatoes, an onion, carrots with their tops hanging over the rim, a cabbage behind."""
    K.contact_shadow(c, cx + 0.5, base + 0.5, 8.0, 1.5, 95)
    L = K.Layer(c)
    lc = L.c
    wick = hexc('b08a52')
    K.sphere(lc, cx - 1.0, base - 11.0, 3.6, 3.2, hexc('7aa04a'), gloss=True)                          # the cabbage at the back, a vein down it
    lc.vline(cx - 2, base - 13, base - 10, hexc('b4cc86'))
    K.sphere(lc, cx - 5.0, base - 9.4, 2.4, 2.2, hexc('c0986a')); K.sphere(lc, cx + 3.6, base - 10.0, 2.4, 2.4, hexc('c87a34'), gloss=True)
    lc.put(cx + 3, base - 13, hexc('8a6238')); lc.put(cx + 4, base - 13, hexc('8a6238'))
    K.frustum(lc, cx + 0.0, base - 8, base - 2, 8.0, 6.2, wick, ry_t=1.6, ry_b=1.4, rim=shade(wick, 1.34))
    for y in range(base - 7, base):                                                                    # the weave
        for x in range(cx - 8, cx + 8):
            q = lc.px[x, y]
            if q[3] and (x + 2 * y) % 4 < 2 and (y % 2):
                lc.put(x, y, shade(q, 0.78))
    for (x0, y0, x1, y1) in ((cx + 5, base - 9, cx + 9, base - 5), (cx + 6, base - 9, cx + 10, base - 6)):       # two carrots over the rim, their feathers
        lc.line(x0, y0, x1, y1, hexc('d8783a')); lc.line(x0, y0 + 1, x1 - 1, y1, hexc('a8542a'))
    for (dx, dy) in ((4, -10), (5, -11), (6, -10), (5, -10), (6, -11), (4, -11), (7, -11)):
        lc.put(cx + dx, base + dy, hexc('5e9a48') if (dx + dy) % 2 else hexc('3e7232'))
    L.flush()


def plate_broken(c, x, base, china=hexc('ddd7c8')):
    """A plate dropped on a hard floor: two big curved pieces lying apart, one on its rim against the other, splinters thrown round them. 15 px wide."""
    c.shadow(x + 7, base + 1, 8, 1.0, 80)
    for (dx, dy, k) in ((0, 0, 0.7), (1, 0, 0.8), (2, 0, 0.8), (3, 0, 0.78), (4, 0, 0.6), (0, 1, 1.12), (1, 1, 1.05), (2, 1, 0.92), (3, 1, 0.9), (4, 1, 1.0), (1, 2, 1.18), (2, 2, 1.1), (3, 2, 1.04),
                        (7, 0, 0.72), (8, 0, 0.76), (9, 0, 0.7), (6, 1, 0.98), (7, 1, 0.9), (8, 1, 0.9), (9, 1, 1.0), (7, 2, 1.12), (8, 2, 1.16), (9, 3, 1.1), (8, 3, 1.05)):
        c.put(x + dx, base - dy, shade(china, k))
    for (dx, dy, k) in ((12, 0, 0.95), (13, 0, 0.7), (5, 2, 1.1), (14, 1, 1.05), (-2, 0, 1.0), (11, 2, 0.9)):
        c.put(x + dx, base - dy, shade(china, k))


def kitchen_scraps(c, x, base):
    """What came out of a split bin bag: a ball of kitchen paper, an apple core, half an eggshell. 15 px wide."""
    c.shadow(x + 7, base + 0.8, 8, 1.0, 80)
    K.sphere(c, x + 2.5, base - 2.0, 2.6, 2.2, hexc('ddd6c4')); c.put(x + 2, base - 3, hexc('ffffff')); c.put(x + 3, base - 1, hexc('a8a290')); c.put(x + 1, base - 1, hexc('b8b2a0'))
    for (dx, dy, col) in ((7, 0, '6a4a2a'), (8, 0, '8a6a3a'), (9, 0, '6a4a2a'), (8, 1, 'e0cc94'), (8, 2, 'cdb67a'), (7, 3, 'b84a3a'), (8, 3, 'c8604a'), (9, 3, '8a3428'), (9, 4, '4a3420')):   # the core
        c.put(x + dx, base - dy, hexc(col))
    for (dx, dy, col) in ((12, 0, 'c8b496'), (13, 0, 'd8c6a8'), (14, 0, 'a89678'), (12, 1, 'ecdcc0'), (13, 1, '9a8a70'), (14, 1, 'd8c6a8'), (12, 2, 'f4e8d0'), (14, 2, 'e4d4b6')):             # the shell
        c.put(x + dx, base - dy, hexc(col))


def towel_on_rail(c, x0, x1, y0, y1, cloth=hexc('dcd5c2'), stripe=hexc('b0453a')):
    """A tea towel hung over a rail: the roll where it goes over, folds falling from it, two woven stripes above a fringed hem, its shade on what is behind."""
    n = x1 - x0
    for y in range(y0 + 1, y1 + 2):
        q = c.px[x1 + 1, y]
        if q[3]:
            c.put(x1 + 1, y, shade(q, 0.66))
    for x in range(x0, x1 + 1):
        u = (x - x0) % 4
        k = (1.06, 1.0, 0.90, 0.80)[u] - 0.08 * (x - x0) / float(max(1, n))
        for y in range(y0, y1 + 1):
            col = stripe if y in (y1 - 2, y1 - 4) else cloth
            c.put(x, y, shade(col, k * (1.12 if y == y0 else 0.86 if y == y0 + 1 else 1.0)))
        if (x - x0) % 2 == 0:
            c.put(x, y1 + 1, shade(cloth, k * 0.86))


def sink_trap(c, x, y0, y1):
    """The waste pipe under a sink: down from the basin, the U of the trap, off into the wall."""
    pipe = hexc('cfd2cc')
    for y in range(y0, y1 - 3):
        c.put(x, y, shade(pipe, 1.1)); c.put(x + 1, y, shade(pipe, 0.72))
    c.hline(x - 1, x + 2, y0 + 2, shade(pipe, 0.9))                                                   # the collar
    for (dx, dy) in ((0, -3), (1, -2), (2, -2), (3, -2), (4, -3), (4, -4), (4, -5)):
        c.put(x + dx, y1 + dy, shade(pipe, 0.94)); c.put(x + dx + (1 if dx > 3 else 0), y1 + dy + (1 if dx < 4 else 0), shade(pipe, 0.6))
    c.hline(x + 5, x + 8, y1 - 6, shade(pipe, 0.9)); c.hline(x + 5, x + 8, y1 - 5, shade(pipe, 0.58))


def paper_stack(c, x0, base, w, h, seed=1, lean=0, bundle=13):
    """Old newspapers kept in tied bundles, one on another, `w` wide and `h` high with their foot on row base: thin folded sheets of mixed newsprint, print showing on the folds, each bundle sitting a
    touch askew on the one below, its string over the middle. (One drawing: the library's stacks and the hoarder's painted kitchen.)"""
    rng = random.Random(seed)
    tones = [hexc('dad3bf'), hexc('cfc7b0'), hexc('e2dbc8'), hexc('c6bda4'), hexc('d6cdb2'), hexc('d8c898')]
    ink, twine = hexc('8f887a'), hexc('7e5c36')
    y, n = base, 0
    while y > base - h:
        rows = min(bundle + rng.choice((-1, 0, 1)), y - (base - h))
        if rows < 4:
            rows = y - (base - h)
        jog = rng.choice((-1, 0, 1)) + int(round(lean * n / 2.0))
        col, dx = tones[0], 0
        for i in range(rows):
            yy = y - i
            if i % 2 == 0:
                col, dx = rng.choice(tones), rng.choice((0, 0, 0, 1))
            a = x0 + jog + (dx if 0 < i < rows - 1 else 0)
            for x in range(a, a + w):
                k = (1.07 - 0.24 * ((x - a) / float(w - 1)) ** 1.3) * (0.82 if i % 2 == 0 else 1.0) * (0.72 if i == 0 else 1.0)
                c.put(x, yy, shade(col, k))
            if i % 2 and 0 < i < rows - 1:
                for _ in range(2):
                    px = a + rng.randrange(1, max(2, w - 4))
                    c.hline(px, min(a + w - 2, px + rng.randrange(1, 4)), yy, ink)
        c.hline(x0 + jog, x0 + jog + w - 1, y - rows + 1, shade(tones[2], 1.12))                      # the top sheet
        mid = x0 + jog + w // 2
        c.vline(mid, y - rows + 1, y, twine); c.vline(mid + 1, y - rows + 2, y, shade(col, 0.70))      # the string, biting in, its shade
        y -= rows
        n += 1


def napkin_dropped(c, x, base, cloth=hexc('f0eadc')):
    """A linen napkin let fall: two soft folds over one another, a corner turned up, its shade under it. 12 px wide."""
    c.shadow(x + 6, base + 0.8, 7, 1.0, 85)
    rows = ((0, 1, 11, 0.74), (1, 0, 11, 0.98), (2, 1, 10, 1.05), (3, 3, 9, 1.12))
    for (dy, a, b, k) in rows:
        c.hline(x + a, x + b, base - dy, shade(cloth, k))
    for (dx, dy, k) in ((4, 1, 0.80), (5, 2, 0.84), (6, 3, 0.9), (8, 1, 0.82), (9, 2, 0.86), (10, 4, 1.16), (9, 4, 1.08), (10, 3, 0.92)):
        c.put(x + dx, base - dy, shade(cloth, k))


# ================================================================================================================================ the bathrooms' cloth, chrome and fur (round 59)
def hung_cloth(c, x0, x1, top, bot, col, back=3, fringe=True, band=True):
    """A towel folded over a bar (or the edge of a bath): the lit roll over the bar, its own shade under that, the front falling in two soft folds, the pile of the terry, a woven band and a hem;
    the back half (`back` rows longer, 0 = not seen) shows as a dark edge down the right."""
    if back:
        for (x, k) in ((x1 - 1, 0.66), (x1, 0.56)):
            c.vline(x, top + 2, bot + back, shade(col, k))
        c.hline(x1 - 1, x1, bot + back, shade(col, 0.42))
        x1 -= 2
    w = float(max(1, x1 - x0))
    for x in range(x0, x1 + 1):
        u = (x - x0) / w
        k = 1.08 - 0.20 * u + 0.09 * math.cos(2 * math.pi * (u * 2.3 + 0.05))
        for y in range(top, bot + 1):
            t = k * (1.16 if y == top else 1.05 if y == top + 1 else 0.76 if y == top + 2 else 0.90 if y == top + 3 else 1.0)
            if y > top + 3 and (x * 3 + y * 5) % 7 == 0:
                t *= 0.94
            if band and y in (bot - 4, bot - 3):
                t *= 1.18 if y == bot - 4 else 0.80
            if y == bot:
                t *= 0.72
            c.put(x, y, shade(col, min(t, 1.24)))
        if fringe and (x - x0) % 2 == 0:
            c.put(x, bot + 1, shade(col, 0.58))


def towel_slung(c, x0, x1, top, bot, col):
    """The same towel slung over the side of a bath: its shade falls on the enamel beside and under it."""
    c.vline(x1 + 1, top + 3, bot, hexc('000000', 56)); c.hline(x0 + 1, x1 + 1, bot + 2, hexc('000000', 60)); c.hline(x0 + 1, x1, bot + 3, hexc('000000', 28))
    hung_cloth(c, x0, x1, top, bot, col, back=0)


def shower_set(c, x, top, foot, reach=8, metal=hexc('a9b0b3'), to=-1, valve=True):
    """A shower on a tiled wall: the riser on two brackets from row `foot` up to `top`, the arm swept out (`to` -1 left, 1 right), the rose tipped toward us with its jets; `valve` = its own bar valve
    with two knobs at the foot (without, the riser stands on a bath's mixer)."""
    lt, dk = shade(metal, 1.4), shade(metal, 0.58)
    for y in range(top + 2, foot):
        c.put(x + 2, y + 1, hexc('000000', 46))                                                       # its shade on the tiles
        c.put(x, y, lt if y % 9 else metal); c.put(x + 1, y, dk)
    for y in (top + 8, foot - 7):                                                                     # brackets
        c.hline(x - 1, x + 2, y, metal); c.hline(x - 1, x + 2, y + 1, dk); c.put(x - 1, y, lt)
    ax = x if to < 0 else x + 1
    for i in range(reach + 1):                                                                        # the arm
        y = top + (2 if i == 0 else 1 if i <= 1 else 0 if i < reach - 1 else 1)
        c.put(ax + to * i, y, lt); c.put(ax + to * i, y + 1, dk)
    rx = ax + to * reach + (1 if to > 0 else 0)
    c.rect(rx - 1, top + 2, rx, top + 3, metal); c.put(rx, top + 3, dk)
    c.hline(rx - 3, rx + 2, top + 4, lt); c.hline(rx - 4, rx + 3, top + 5, metal); c.hline(rx - 3, rx + 2, top + 6, dk)
    for i in range(rx - 3, rx + 3, 2):
        c.put(i, top + 6, shade(metal, 0.34))
    if not valve:
        return
    y = foot                                                                                          # the valve
    c.hline(x - 6, x + 7, y + 3, hexc('000000', 60))
    c.hline(x - 6, x + 7, y, lt); c.hline(x - 6, x + 7, y + 1, metal); c.hline(x - 6, x + 7, y + 2, dk)
    for (kx, dot) in ((x - 7, 'c84a3e'), (x + 6, '4a7ac0')):
        c.rect(kx, y - 1, kx + 2, y + 3, metal); c.hline(kx, kx + 2, y - 1, lt); c.hline(kx, kx + 2, y + 3, dk); c.vline(kx + 2, y, y + 2, dk); c.put(kx + 1, y + 1, hexc(dot))


def handset_rail(c, x, top, bot, metal=hexc('a9b0b3')):
    """A hand shower in its cradle on a slide rail: the rail between two wall plates, the handset tipped forward, its round rose. Returns where the hose leaves the handle."""
    lt, dk = shade(metal, 1.4), shade(metal, 0.58)
    for y in range(top, bot + 1):
        c.put(x + 2, y + 1, hexc('000000', 44)); c.put(x, y, lt); c.put(x + 1, y, dk)
    for y in (top, bot - 1):
        c.rect(x - 1, y, x + 2, y + 1, metal); c.hline(x - 1, x + 2, y, lt); c.put(x + 2, y + 1, dk)
    cy = top + 7
    c.rect(x - 2, cy, x + 2, cy + 2, metal); c.hline(x - 2, x + 2, cy, lt); c.hline(x - 2, x + 2, cy + 2, dk)       # the cradle
    for (dx, dy, k) in ((-2, 3, 0.8), (-2, 4, 0.7), (-3, -1, 1.2), (-2, -1, 0.8), (-4, -2, 1.25), (-3, -2, 0.85), (-4, -3, 1.0)):   # the handle, through it
        c.put(x + dx, cy + dy, shade(metal, k))
    for (dy, a, b, k) in ((-6, -7, -4, 1.4), (-5, -8, -3, 1.2), (-4, -8, -3, 0.95), (-3, -8, -4, 0.7), (-2, -7, -5, 0.5)):       # the rose
        c.hline(x + a, x + b, cy + dy, shade(metal, k))
    for (dx, dy) in ((-7, -4), (-5, -4), (-6, -3)):
        c.put(x + dx, cy + dy, shade(metal, 0.4))
    return x - 2, cy + 5


def hose(c, a, b, sag, metal=hexc('8f979b')):
    """A shower hose from a to b in one slack curve through `sag`: two tones, so that it reads as a ribbed tube."""
    n = int(max(abs(a[0] - b[0]), abs(a[1] - b[1])) * 1.6) + 8
    last = None
    k = 0
    for i in range(n + 1):
        t = i / float(n)
        x = int(round((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * sag[0] + t * t * b[0]))
        y = int(round((1 - t) ** 2 * a[1] + 2 * t * (1 - t) * sag[1] + t * t * b[1]))
        if (x, y) == last:
            continue
        last = (x, y)
        c.put(x + 1, y, shade(metal, 0.5)); c.put(x, y, shade(metal, 1.4) if k % 3 else shade(metal, 0.9))
        k += 1


def bath_taps(c, x, y, metal=hexc('a9b0b3')):
    """A pair of taps and their spout on the wall over a bath: 15 wide, from row y down to y + 9."""
    lt, dk = shade(metal, 1.4), shade(metal, 0.55)
    c.hline(x + 1, x + 14, y + 5, hexc('000000', 60))
    c.hline(x + 1, x + 13, y + 3, lt); c.hline(x + 1, x + 13, y + 4, dk)                                  # the bar
    for (hx, dot) in ((x, 'c84a3e'), (x + 11, '4a7ac0')):
        c.rect(hx + 1, y + 2, hx + 2, y + 5, metal); c.vline(hx + 2, y + 2, y + 5, dk)                    # its body
        c.hline(hx, hx + 3, y + 1, metal); c.put(hx, y + 1, lt); c.put(hx + 3, y + 1, dk)                # a cross head
        c.vline(hx + 1, y, y + 1, lt); c.vline(hx + 2, y, y + 1, metal); c.put(hx + 1, y + 1, hexc(dot))
    c.rect(x + 6, y + 2, x + 8, y + 6, metal); c.vline(x + 6, y + 2, y + 6, lt); c.vline(x + 8, y + 3, y + 6, dk)      # the spout, coming out at us
    c.hline(x + 6, x + 8, y + 7, metal); c.hline(x + 6, x + 8, y + 8, dk); c.put(x + 7, y + 8, shade(metal, 0.28))


def roll_upright(c, x, base, paper=hexc('f2ecdf')):
    """A toilet roll stood on its end on a shelf, 5 wide and 6 high from (x, base): a paper cylinder, the card tube in its top."""
    for i in range(5):
        c.vline(x + i, base - 4, base, shade(paper, (1.06, 1.02, 0.95, 0.86, 0.74)[i]))
    c.hline(x + 1, x + 3, base - 5, shade(paper, 1.1)); c.hline(x, x + 4, base - 4, shade(paper, 1.04)); c.put(x + 4, base - 4, shade(paper, 0.86))
    c.hline(x + 1, x + 3, base - 4, hexc('a08860')); c.put(x + 2, base - 4, hexc('4a3a28'))
    c.hline(x, x + 4, base, shade(paper, 0.66))


def towel_folded(c, x0, x1, base, col):
    """One folded towel on a pile, three rows high on row base: rounded folds at the left, the layers showing, a shaded underside."""
    for x in range(x0, x1 + 1):
        u = (x - x0) / float(max(1, x1 - x0))
        c.put(x, base - 2, shade(col, 1.16 - 0.14 * u)); c.put(x, base - 1, shade(col, 1.0 - 0.10 * u)); c.put(x, base, shade(col, 0.72 - 0.06 * u))
    c.put(x0, base - 2, shade(col, 0.82)); c.hline(x0 + 2, x1 - 1, base - 1, shade(col, 0.88)); c.put(x1, base - 1, shade(col, 0.7)); c.put(x1, base - 2, shade(col, 0.9))


def hamper_wicker(c, x0, x1, top, base, cane=hexc('efe8d8')):
    """The front of a square cane laundry hamper: the weave (over two, under two), a braided rim and foot, a carrying hole. Rows top..base."""
    for y in range(top, base + 1):
        r = (y - top) // 2
        for x in range(x0, x1 + 1):
            u = (x - x0) / float(max(1, x1 - x0))
            over = ((x - x0) // 3 + r) % 2 == 0
            k = (1.04 if over else 0.86) - 0.12 * u
            if (y - top) % 2 == 1:
                k *= 0.88
            if (x - x0) % 3 == 2:
                k *= 0.90
            c.put(x, y, shade(cane, k))
    for (y, k) in ((top, 1.08), (base, 0.66)):
        for x in range(x0, x1 + 1):
            c.put(x, y, shade(cane, k * (1.0 if x % 2 else 0.88)))
    mx = (x0 + x1) // 2
    c.hline(mx - 2, mx + 2, top + 3, hexc('4a4038')); c.hline(mx - 2, mx + 2, top + 4, hexc('6a5e50')); c.hline(mx - 2, mx + 2, top + 5, shade(cane, 1.1))


def cloth_caught(c, x, y, w=8, n=6, col=hexc('c26b5a')):
    """A corner of cloth shut under a lid, hanging down the front from row y: a gathered top, two folds, a pointed corner."""
    for i in range(w):
        u = i / float(w - 1)
        drop = n - int(round(abs(u - 0.62) * n * 1.1))
        k = 1.12 - 0.34 * u + 0.12 * math.cos(u * 9.0)
        for r in range(max(1, drop)):
            c.put(x + i, y + r, shade(col, min(1.22, k * (0.74 if r == 0 else 1.0))))
        c.put(x + i, y + max(1, drop), shade(col, 0.52))


def leopard(c, cells, base=hexc('cf9e52'), seed=7):
    """A leopard-skin rug over `cells` = {(x, y)}: short fur in three tones, rosettes - a broken dark ring round a deeper middle, squashed because the rug lies flat - a lit far edge, a dark near one."""
    rng = random.Random(seed)
    cells = set(cells)
    if not cells:
        return
    for (x, y) in cells:
        c.put(x, y, shade(base, (0.94, 1.0, 1.07, 0.98)[(x * 5 + y * 3 + (x * y) % 3) % 4]))
    y0, y1 = min(p[1] for p in cells), max(p[1] for p in cells)
    dark, mid = hexc('4a3220'), shade(base, 0.74)
    ring = ((-2, 0, 1), (-1, -1, 1), (0, -1, 1), (1, -1, 0), (2, 0, 1), (1, 1, 1), (0, 1, 1), (-1, 1, 0), (-1, 0, 2), (0, 0, 2), (1, 0, 2))
    rows = list(range(y0 + 2, y1 - 1, 4))
    for r, cy in enumerate(rows):
        xs = [p[0] for p in cells if p[1] == cy]
        if not xs:
            continue
        for cx in range(min(xs) + 3 + (r % 2) * 4, max(xs) - 2, 8):
            ox, oy = cx + rng.choice((-1, 0, 1)), cy + rng.choice((0, 0, 1))
            gap = rng.randrange(len(ring))
            for i, (dx, dy, kind) in enumerate(ring):
                q = (ox + dx, oy + dy)
                if q in cells and i != gap and kind:
                    c.put(q[0], q[1], dark if kind == 1 else mid)
    for (x, y) in cells:
        if (x, y - 1) not in cells:
            c.put(x, y, shade(base, 1.24))
        elif (x, y + 1) not in cells:
            c.put(x, y, shade(base, 0.62))
            c.put(x, y + 1, hexc('000000', 60))


def mat_tufted(c, x0, x1, top, bot, col, rake=0.35):
    """A deep-pile bath mat lying flat: tufts lit on their crowns, the far edge shorter than the near one, a bound edge, the thickness of the pile along the front and its shade on the floor."""
    with flat_piece(c):                                                      # it lies flat: the dead may lie on it (nest.py)
        n = float(max(1, bot - top))
        for y in range(top, bot + 1):
            ins = int(round((bot - y) * rake))
            a, b = x0 + ins, x1 - ins
            for x in range(a, b + 1):
                t = (x + (y // 1) * 2) % 4
                k = (1.10, 0.98, 0.88, 1.0)[t] * (0.96 + 0.08 * (y - top) / n)
                c.put(x, y, shade(col, k))
            c.put(a, y, shade(col, 0.84)); c.put(b, y, shade(col, 0.72))
        c.hline(x0 + int(round((bot - top) * rake)), x1 - int(round((bot - top) * rake)), top, shade(col, 1.18))
        for x in range(x0, x1 + 1):
            c.put(x, bot + 1, shade(col, 0.66 if x % 2 else 0.54))
        c.hline(x0 + 1, x1 + 2, bot + 2, hexc('000000', 54))


def fish_print(c, x, y, col, flip=False):
    """A little fish printed on a shower curtain, 9 x 5: a round body lit along its back, a forked tail, an eye - and nothing hanging under it (a fin there read as a bird's legs)."""
    rows = ('..LLL...L', '.LoooL.Lo', 'ooooooooo', '.odood.do', '..ddd...d')
    pal = {'L': shade(col, 1.2), 'o': col, 'd': shade(col, 0.72)}
    for r, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != '.':
                c.put(x + (8 - i if flip else i), y + r, pal[ch])
    c.put(x + (6 if flip else 2), y + 1, hexc('3a2a2a'))


def bleach(c, x, base, cap=hexc('3f6ea8')):
    """A bleach bottle, 5 wide and 10 high from its left foot (x, base): white plastic, a moulded grip, a label, a child-proof cap."""
    w = hexc('eceae2')
    c.hline(x + 1, x + 2, base - 9, shade(cap, 1.2)); c.hline(x + 1, x + 2, base - 8, shade(cap, 0.8))
    c.hline(x + 1, x + 3, base - 7, shade(w, 0.96)); c.put(x + 3, base - 7, shade(w, 0.72))
    for y in range(base - 6, base + 1):
        for i in range(5):
            c.put(x + i, y, shade(w, (1.05, 1.0, 0.94, 0.84, 0.68)[i]))
    c.put(x + 3, base - 6, hexc('4a4640')); c.put(x + 3, base - 5, hexc('4a4640'))                      # the grip
    c.hline(x, x + 3, base - 3, cap); c.hline(x, x + 3, base - 2, shade(cap, 1.3)); c.put(x + 4, base - 3, shade(cap, 0.66)); c.put(x + 4, base - 2, shade(cap, 0.8))
    c.hline(x, x + 4, base, shade(w, 0.58))


def spray_bottle(c, x, base, body=hexc('63a8a4'), head=hexc('c4503c')):
    """A trigger spray, 5 wide and 11 high: the nozzle to the left, a trigger, a clear waisted body with what is left in it."""
    c.hline(x, x + 3, base - 10, head); c.hline(x, x + 3, base - 9, shade(head, 0.72)); c.put(x, base - 10, shade(head, 1.2)); c.put(x + 4, base - 9, shade(head, 0.6))
    c.put(x + 1, base - 8, shade(head, 0.8)); c.hline(x + 2, x + 3, base - 8, hexc('e6e2d8')); c.hline(x + 2, x + 3, base - 7, shade(body, 1.1))
    for y in range(base - 6, base + 1):
        a, b = (x + 1, x + 4) if base - 5 <= y <= base - 4 else (x, x + 4)
        for i in range(a, b + 1):
            full = y > base - 4
            c.put(i, y, shade(body, (1.0 if full else 1.2) * (1.12 - 0.13 * (i - x))))
    c.hline(x + 1, x + 3, base - 2, hexc('ece6d4')); c.hline(x, x + 4, base, shade(body, 0.55))


def sponge(c, x, base):
    """A washing-up sponge, 6 wide and 4 high: a green scourer on a yellow block with its holes."""
    y_, g = hexc('dcc04e'), hexc('5f7f45')
    c.hline(x, x + 5, base - 3, shade(g, 1.2)); c.hline(x, x + 5, base - 2, shade(g, 0.78))
    c.hline(x, x + 5, base - 1, y_); c.hline(x, x + 5, base, shade(y_, 0.76))
    c.put(x + 1, base - 1, shade(y_, 0.74)); c.put(x + 4, base - 1, shade(y_, 0.74)); c.put(x + 5, base - 1, shade(y_, 0.84)); c.put(x + 3, base, shade(y_, 0.56))


def under_basin(c, x0, y0, x1, y1, wood):
    """What a bathroom keeps behind the door under the basin: bleach, a spray and a sponge on the shelf, spare rolls and a folded cloth on the floor of it - the waste pipe coming down at the back."""
    dark = hexc('3a3228')
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c.put(x, y, shade(dark, 0.62 if y <= y0 + 1 else 0.78 if x == x0 else 1.14 if x == x1 else 1.0))
    mid = (y0 + y1) // 2 + 2
    sink_trap(c, x1 - 9, y0, mid - 1)
    shelf_board(c, x0, x1, mid, wood)
    bleach(c, x0 + 1, mid - 1)
    if x1 - x0 >= 14:
        sponge(c, x0 + 7, mid - 1)
    if x1 - x0 >= 21:
        spray_bottle(c, x1 - 5, mid - 1)
    n = max(1, (x1 - x0 - 7) // 6)
    for k in range(min(2, n)):
        roll_upright(c, x0 + 1 + k * 6, y1)
    towel_folded(c, x0 + 2 + 6 * min(2, n), x1 - 1, y1, hexc('7f9cb4')); towel_folded(c, x0 + 2 + 6 * min(2, n), x1 - 1, y1 - 3, hexc('d8cfb8'))


def pipe_joint(c, x, y, metal=hexc('6a6760')):
    """A compression joint on a waste pipe, 5 wide and 5 high, centred on column x: two collars and a nut, a little rust wept out of its lower edge down the wall."""
    for (dy, k) in ((0, 1.24), (1, 0.70), (2, 1.0), (3, 0.92), (4, 0.62)):
        for dx in range(-2, 3):
            c.put(x + dx, y + dy, shade(metal, k * (1.12, 1.18, 1.0, 0.84, 0.66)[dx + 2]))
    c.put(x - 1, y + 4, hexc('8a5a38')); c.put(x + 1, y + 4, hexc('6e4428'))
    for (dx, n) in ((-1, 4), (1, 2)):
        for i in range(n):
            c.put(x + dx, y + 5 + i, hexc('8a5230', 130 - i * 30))


def slash(c, x, y, fab, stuff=hexc('d8cfbb'), flip=False):
    """A cushion that has been cut open, 12 wide and 7 high from (x, y): a dark split running down to the right, pulled open in the middle where the wadding swells out over its lower lip."""
    rows = ('oo..........', '.ooo........', '..oSSo......', '..lSsSSoo...', '...lsSSsooo.', '....llss.ooo', '......ll....')
    pal = {'l': shade(fab, 1.18), 'o': shade(fab, 0.36), 'S': shade(stuff, 0.98), 's': shade(stuff, 0.72)}
    for r, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != '.':
                c.put(x + (11 - i if flip else i), y + r, pal[ch])


def magazines_lying(c, x0, x1, base, seed=1, cols=None):
    """Magazines and a newspaper lying in piles along a low shelf, x0..x1 on row base: thin glossy covers, white page edges under each, no two piles the same height."""
    rng = random.Random(seed)
    cols = cols or [hexc(k) for k in ('a0584a', '4f7890', 'c8a850', '7a5a84', '5f8a5a', 'd8d0bc')]
    x, k = x0, seed
    while x + 7 <= x1:
        w = min(rng.choice((9, 10, 11)), x1 - x)
        n = rng.choice((1, 2, 2))
        c.shadow(x + w / 2.0, base + 0.6, w / 2.0, 0.6, 70)
        for j in range(n):
            col = cols[(k + j) % len(cols)]
            jog = rng.choice((0, 0, 1))
            for i in range(w - 1):
                c.put(x + jog + i, base - 2 * j, shade(hexc('ece6d6'), 0.92 if i < w - 3 else 0.72))      # its pages
                c.put(x + jog + i, base - 2 * j - 1, shade(col, 1.24 - 0.5 * i / float(w)))                 # its cover
            c.put(x + jog, base - 2 * j, shade(col, 0.72))                                                # the spine
        x += w + 2
        k += 2


def ash_bed(c, cx, base, r):
    """What is left in a grate: a soft bank of ash, higher in the middle, paler on its crown, a few black cinders in it."""
    rng = random.Random(int(cx) * 3 + r)
    ash = hexc('6e6862')
    for x in range(int(cx) - r, int(cx) + r + 1):
        u = (x - cx) / float(r)
        h = max(1, int(round(3.4 * math.sqrt(max(0.0, 1.0 - u * u)) + 0.5 * math.sin(x * 1.7))))
        for k in range(h):
            c.put(x, base - k, shade(ash, 0.62 + 0.24 * (k + 1) - 0.14 * u))
    for _ in range(max(3, r // 2)):
        x = int(cx) + rng.randrange(-r + 2, r - 1)
        c.put(x, base - rng.randrange(0, 2), hexc('2a2622')); c.put(x + 1, base, hexc('38322c'))


def wall_glass(c, x0, y0, x1, y1, crack=False):
    """Mirror glass, x0..x1 by y0..y1: the room's dimness gathering toward the foot, the frame's shade along its top and left, two long slanting reflections; `crack` = a run across it that catches the light."""
    tb, bt = hexc('a6b4ba'), hexc('68787f')
    h, w = float(max(1, y1 - y0)), float(max(1, x1 - x0))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            f = (y - y0) / h
            c.put(x, y, shade(mix(tb, bt, f), 1.04 - 0.10 * (x - x0) / w))
    c.hline(x0, x1, y0, shade(bt, 0.72)); c.vline(x0, y0, y1, shade(bt, 0.84))
    for (off, n, k) in ((0, h * 0.72, 1.18), (3, h * 0.5, 1.10)):
        for i in range(int(n)):
            x, y = int(x0 + 3 + off + i * 0.42), int(y1 - 3 - i)
            if x <= x1 - 2 and y >= y0 + 2:
                c.put(x, y, shade(mix(tb, bt, (y - y0) / h), k))
    if crack:
        pts = [(x0 + w * 0.92, y0 + 1), (x0 + w * 0.66, y0 + h * 0.30), (x0 + w * 0.74, y0 + h * 0.52), (x0 + w * 0.50, y0 + h * 0.78)]
        glass_crack(c, pts, shade(bt, 0.56), shade(tb, 1.10), branch=(1, x0 + w * 0.34, y0 + h * 0.20), thin=shade(bt, 0.66))


def glass_crack(c, pts, dark, lit, branch=None, thin=None):
    """A crack across a pane, through `pts`: a dark hairline with the light catching the edge beside it; `branch` = (index of the point it forks at, x, y), one line only (`thin`)."""
    def run(a, b):
        n = max(1, int(max(abs(a[0] - b[0]), abs(a[1] - b[1]))))
        return [(int(round(a[0] + (b[0] - a[0]) * i / n)), int(round(a[1] + (b[1] - a[1]) * i / n))) for i in range(n + 1)]
    for (a, b) in zip(pts, pts[1:]):
        for (x, y) in run(a, b):
            c.put(x, y, dark); c.put(x + 1, y, lit)
    if branch:
        for (x, y) in run(pts[branch[0]], branch[1:]):
            c.put(x, y, thin or dark)


def shoes_small(c, x, base, col=hexc('5a3e2c')):
    """A pair of shoes seen end on at the bottom of a cupboard, 9 wide and 3 high: rounded toes, a dark mouth, soles."""
    for k in range(2):
        a = x + k * 5
        c.hline(a, a + 2, base - 2, shade(col, 0.6)); c.put(a + 1, base - 2, hexc('1a1410'))
        c.hline(a, a + 3, base - 1, col); c.put(a, base - 1, shade(col, 1.3)); c.put(a + 1, base - 1, shade(col, 1.2)); c.put(a + 3, base - 1, shade(col, 0.7))
        c.hline(a, a + 3, base, hexc('1e1814'))


# ================================================================================================================================ what is inside a thing that has been opened
def drawer_inside(w, d, kind, body, seed=1):
    """What we look down on in a drawer that has been pulled out: `w` across, `d` from the back (row 0) to its front. The box's own wood in the shade of what is above it, its sides, and what is kept in it.
    kind: linen, clothes, papers, files, cutlery, medicine, odds. (Round 59: two plain coloured blocks.)"""
    c = Canvas(w=w, h=d, bg=(0, 0, 0, 0), seed=seed)
    rng = random.Random(seed)
    for y in range(d):
        c.hline(0, w - 1, y, shade(body, 0.20 + 0.20 * y / float(max(1, d - 1))))
    deep = lambda y: 0.60 + 0.42 * min(1.0, (y + 1) / float(max(1, d * 0.55)))     # the carcass above shades the back of it

    def cloth(x0, x1, y0, y1, col):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                k = 1.14 if y == y0 else 0.72 if y == y1 else 1.0
                c.put(x, y, shade(col, k * deep(y) * (0.80 if x == x1 else 1.06 if x == x0 else 1.0)))
        if y1 - y0 >= 3:
            c.hline(x0 + 1, x1 - 1, (y0 + y1) // 2, shade(col, 0.84 * deep((y0 + y1) // 2)))
    a, b, t, e = 1, w - 2, 1, d - 2
    if kind == 'files':                                            # folders hung across it, each one's tab standing up a different place along it
        cols = [(200, 180, 132), (188, 164, 114), (208, 190, 146), (176, 152, 104)]
        tabs = [(200, 84, 70), (86, 124, 164), (222, 196, 88), (110, 146, 96)]
        for y in range(t, e + 1):
            col = cols[y % 4]
            c.hline(a, b, y, shade(col, deep(y) * (1.06 if y % 2 else 0.80)))
        for i, y in enumerate(range(t, e + 1, 2)):
            x = a + 1 + (i * 5) % max(1, b - a - 5)
            c.hline(x, x + 3, y, shade(tabs[i % 4], deep(y))); c.put(x, y, shade((244, 240, 226), deep(y)))
    elif kind == 'cutlery':                                        # a tray in four, the handles all one way
        n = max(2, (b - a + 1) // 6)
        for k in range(n):
            x0, x1 = a + (b - a + 1) * k // n, a + (b - a + 1) * (k + 1) // n - 1
            for y in range(t, e + 1):
                c.hline(x0, x1, y, shade((150, 118, 80), 0.74 * deep(y))); c.put(x1, y, shade((186, 150, 104), deep(y)))
            for x in range(x0 + 1, x1 - 1, 3):                          # (two columns each and one between: a single column of steel broke into dots when the drawer was seen at an angle)
                for y in range(t, e + 1):
                    steel = k % 2 == 0 or y < (t + e) // 2
                    for i in range(2):
                        c.put(x + i, y, shade((206, 212, 218) if steel else (112, 74, 52), deep(y) * (1.12 if y == t else 1.0) * (0.78 if i else 1.0)))
    elif kind == 'papers':
        c.rect(a, t, b, e, shade((150, 120, 84), 0.62))
        for (u, v, ww, col) in ((0.0, 1, 0.5, (226, 220, 200)), (0.36, 0, 0.44, (212, 202, 172)), (0.62, 2, 0.36, (190, 160, 112))):
            x0 = a + int((b - a) * u)
            x1 = min(b, x0 + int((b - a) * ww))
            y0 = min(e - 2, t + v)
            for y in range(y0, e + 1):
                for x in range(x0, x1 + 1):
                    c.put(x, y, shade(col, deep(y) * (1.08 if y == y0 else 0.78 if x == x1 else 1.0)))
            for y in range(y0 + 2, e, 2):
                c.hline(x0 + 2, x1 - 2 - rng.randrange(0, 3), y, shade(col, 0.70 * deep(y)))
        c.hline(a + 2, a + 2 + max(4, (b - a) // 3), e, shade((206, 156, 58), 1.0)); c.put(a + 2 + max(4, (b - a) // 3) + 1, e, (52, 44, 40))      # a pencil at the front
    elif kind == 'medicine':
        c.rect(a, t, b, e, shade(body, 0.34))
        x = a
        for (ww, col, lab) in ((6, (232, 232, 224), (96, 140, 176)), (4, (196, 126, 60), (236, 228, 206)), (6, (224, 214, 190), (176, 78, 70)), (4, (196, 126, 60), (236, 228, 206)), (6, (206, 222, 214), (90, 140, 110))) * 3:
            if x + ww - 1 > b:
                break
            y0 = t + rng.randrange(0, 2)
            for y in range(y0, e + 1):
                for i in range(ww):
                    c.put(x + i, y, shade(lab if (y - y0) == 2 else col, deep(y) * (1.12 if y == y0 else 0.74 if i == ww - 1 or y == e else 1.0)))
            x += ww + 1
    elif kind == 'clothes':
        n = max(2, (b - a + 1) // 9)
        cols = [(92, 112, 146), (176, 92, 82), (206, 198, 178), (106, 126, 96), (150, 118, 150)]
        for k in range(n):
            cloth(a + (b - a + 1) * k // n, a + (b - a + 1) * (k + 1) // n - 2, t + (k % 2), e, cols[(k + seed) % 5])
    elif kind == 'washing':                                        # worn things thrown in: rumpled, each lying half over the next
        c.rect(a, t, b, e, shade((120, 110, 100), 0.5))
        heaps = [(0.10, 0.9, (206, 198, 184)), (0.86, 0.9, (120, 142, 172)), (0.34, 0.2, (190, 104, 100)), (0.68, 0.2, (226, 220, 206)), (0.22, 0.55, (96, 118, 98)), (0.52, 0.75, (214, 160, 160)), (0.94, 0.3, (188, 170, 120))]
        for (u, v, col) in heaps:
            hx, hy = a + (b - a) * u, t + (e - t) * v
            rx, ry = max(3.0, (b - a) * 0.21), max(1.4, (e - t) * 0.5)
            for y in range(t, e + 1):
                for x in range(a, b + 1):
                    q, r = (x + 0.5 - hx) / rx, (y + 0.5 - hy) / ry
                    m = q * q + r * r
                    if m <= 1.0:
                        fold = 0.12 * math.sin(q * 5.0 + r * 3.0 + u * 9.0)
                        c.put(x, y, shade(col, deep(y) * (1.06 - 0.22 * r - 0.10 * q + fold) * (0.70 if m > 0.80 and r > -0.2 else 1.0)))
    elif kind == 'odds':                                           # string, a torch, a box of matches, a tape: the drawer where things end up
        c.rect(a, t, b, e, shade(body, 0.36))
        x = a + 1
        for (ww, hh, col) in ((5, 4, (178, 74, 62)), (7, 3, (70, 78, 88)), (4, 4, (214, 190, 124)), (6, 3, (98, 128, 110)), (5, 4, (196, 178, 146)), (6, 3, (86, 104, 146))) * 2:
            if x + ww - 1 > b:
                break
            y1 = e - rng.randrange(0, 2)
            for y in range(max(t, y1 - hh), y1 + 1):
                for i in range(ww):
                    c.put(x + i, y, shade(col, deep(y) * (1.22 if y == max(t, y1 - hh) else 0.70 if y == y1 or i == ww - 1 else 1.0)))
            x += ww + 1 + rng.randrange(0, 2)
    else:                                                          # linen: table cloths and napkins, folded
        cols = [(222, 214, 194), (160, 92, 84), (206, 200, 186), (112, 138, 156)]
        n = max(2, (b - a + 1) // 11)
        for k in range(n):
            cloth(a + (b - a + 1) * k // n, a + (b - a + 1) * (k + 1) // n - 2, t, e, cols[(k + seed) % 4])
    c.vline(0, 0, d - 1, shade(body, 0.30)); c.vline(w - 1, 0, d - 1, shade(body, 0.62))
    return c.img


# A box, a hamper, a pizza box that a search opens (pixlib.swap): `q` = its top face as it lies on the screen, (front left, front right, back left, back right).
def top_quad(tf, x0, x1):
    """The top face of a set-back piece (pixlib.TopFace) from wall column x0 to x1, as such a quad."""
    ys = tf.rows()
    return ((tf.x_at(x0, ys[-1]), ys[-1]), (tf.x_at(x1, ys[-1]), ys[-1]), (tf.x_at(x0, ys[0]), ys[0]), (tf.x_at(x1, ys[0]), ys[0]))


def _face_rows(q):
    (ax, ay), (bx, by), (cx, cy), (dx, dy) = q
    n = float(max(1, ay - cy))
    return [(y, int(round(cx + (ax - cx) * (y - cy) / n)), int(round(dx + (bx - dx) * (y - cy) / n))) for y in range(cy, ay + 1)]


def mouth(c, q, body, holds, seed=1, inside=None):
    """The open top of a box: its rim, the far wall of its inside, what it `holds` (drawer_inside), in the shade of its near wall."""
    rows = _face_rows(q)
    w = max(b - a + 1 for (_, a, b) in rows)
    img = drawer_inside(w, max(5, len(rows)), holds, inside or body, seed).load()
    for i, (y, a, b) in enumerate(rows):
        for x in range(a, b + 1):
            u = int((x - a) * (w - 1) / float(max(1, b - a)))
            c.put(x, y, shade(body, 0.98) if i == 0 else shade(inside or body, 0.50) if i == 1 and len(rows) > 4 else img[u, i])
        c.put(a, y, shade(body, 0.84)); c.put(b, y, shade(body, 0.66))
    (y, a, b) = rows[-1]
    c.hline(a, b, y, shade(body, 1.22))


def lid_raised(c, q, h, angle, top_col, under, frame=None):
    """A lid turned `angle` degrees up about its back edge (90 = straight up, more = leant back on the wall), `h` px deep: its top while it still lies toward us, then its underside in its `frame`,
    and the lit edge of its thickness."""
    a = math.radians(angle)
    (fl, fr, bl, br) = q
    p0 = (bl[0] + (fl[0] - bl[0]) * math.cos(a), bl[1] + (fl[1] - bl[1]) * math.cos(a) - h * math.sin(a))
    p1 = (br[0] + (fr[0] - br[0]) * math.cos(a), br[1] + (fr[1] - br[1]) * math.cos(a) - h * math.sin(a))
    shown_under = p0[1] < bl[1] - 0.5
    y0, y1 = int(round(min(p0[1], bl[1]))), int(round(max(p0[1], bl[1])))
    n = float(max(1, y1 - y0))
    frame = frame or shade(under, 0.72)
    for y in range(y0, y1 + 1):
        t = (bl[1] - y) / float(bl[1] - p0[1]) if abs(bl[1] - p0[1]) > 0.5 else 1.0       # 0 at the hinge, 1 at the free edge
        xa, xb = int(round(bl[0] + (p0[0] - bl[0]) * t)), int(round(br[0] + (p1[0] - br[0]) * t))
        k = (y - y0) / n
        for x in range(xa, xb + 1):
            if not shown_under:
                col = shade(top_col, 1.12 - 0.18 * k)
            elif x in (xa, xb) or y == y1:
                col = shade(frame, 0.86 if x == xa else 0.62)
            elif x in (xa + 1, xb - 1) or y == y0 + 1:
                col = frame
            else:
                col = shade(under, 0.98 - 0.22 * k)
            c.put(x, y, col)
        if y == y0:
            c.hline(xa, xb, y, shade(top_col, 1.24))
    if not shown_under:
        c.hline(int(round(p0[0])), int(round(p1[0])), y1 + 1, shade(top_col, 0.6))


def flaps(c, q, t, col, size=6):
    """The four flaps of a cardboard box folded out, `t` of the way: the back one up behind (its inside lit, a dark line where it is creased), one leaning out at each side, the near one down over the front."""
    (ax, ay), (bx, by), (cx, cy), (dx, dy) = q
    n = max(1, int(round((size - 2) * t)))
    for k in range(1, n + 1):                                                    # the back one
        c.hline(cx, dx, cy - k, shade(col, 1.02 + 0.05 * k)); c.put(cx, cy - k, shade(col, 0.72)); c.put(dx, cy - k, shade(col, 0.62))
    c.hline(cx, dx, cy - n - 1, shade(col, 0.60)); c.hline(cx, dx, cy, shade(col, 0.56))
    w = max(1, int(round((size - 2) * t)))
    for (sx, x0, y0, x1, y1, k0) in ((-1, cx, cy, ax, ay, 1.10), (1, dx, dy, bx, by, 0.80)):      # the side ones: from the edge of the mouth out and down
        e = [(x0 + sx, y0), (x0 + sx * w, y0 + w // 2), (x1 + sx * w, y1 + w // 2), (x1 + sx, y1)]
        c.poly(e, shade(col, k0))
        for (p_, q_, k) in ((e[0], e[1], 0.62), (e[1], e[2], 0.56), (e[2], e[3], 0.58)):
            c.line(p_[0], p_[1], q_[0], q_[1], shade(col, k))
    m = max(1, int(round((size - 2) * t)))
    for k in range(1, m + 1):                                                    # the near one, down over the front, its shade under it
        c.hline(ax, bx, ay + k, shade(col, 1.20 - 0.05 * k)); c.put(ax, ay + k, shade(col, 0.74)); c.put(bx, ay + k, shade(col, 0.64))
    c.hline(ax, bx, ay + m + 1, shade(col, 0.58)); c.hline(ax + 1, bx, ay + m + 2, (0, 0, 0, 70))


def pizza_round(c, cx, cy, rx, ry, eaten=0.0):
    """A pizza seen from a little above, on its card: the crust, the cheese, slices of sausage and a leaf or two; `eaten` = the part of it gone from the near side."""
    crust, cheese, red = hexc('b9803e'), hexc('e2b354'), hexc('a83428')
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            r = math.hypot(u, v)
            if r > 1.0:
                continue
            if eaten and (math.atan2(v, u) % (2 * math.pi)) < 2 * math.pi * eaten:            # (0 = to the right, on toward us)
                continue
            col = shade(crust, 1.16 - 0.34 * (v + 1) / 2.0) if r > 0.74 else shade(cheese, 1.10 - 0.16 * (v + 1) / 2.0)
            c.put(x, y, col)
    for (dx, dy) in ((-0.42, -0.22), (0.05, -0.5), (-0.12, 0.26), (0.46, -0.28), (-0.6, 0.18)):
        if eaten and (math.atan2(dy, dx) % (2 * math.pi)) < 2 * math.pi * eaten:
            continue
        x, y = int(cx + dx * rx), int(cy + dy * ry)
        c.hline(x, x + 1, y, red); c.put(x, y, shade(red, 1.3))


def pizza_boxes(c, x0, x1, base, d=4, n=2, lean=0, opened=0.0, card=hexc('c8ac78')):
    """Flat square pizza boxes in a pile on the floor, `d` rows of the top one's lid seen, its back edge moved `lean` px (toward the middle of the room): each a card edge with its shaded slot, askew on
    the one below; the pizzeria's red band and a grease ring through the lid. Searched (`opened`), the top one's lid goes back: what is left of a pizza."""
    c.shadow((x0 + x1) // 2 + 1, base + 1, (x1 - x0) // 2 + 3, 2, 110)
    q = None
    for i in range(n):
        dx = (0, 1, -1, 0)[i % 4]
        y1 = base - 3 * i
        col = shade(card, (0.92, 1.0, 0.96, 1.04)[i % 4])
        xa, xb = x0 + dx, x1 + dx
        yt = y1 - 1
        q = ((xa, yt), (xb, yt), (xa + lean, yt - d), (xb + lean, yt - d))
        rows = _face_rows(q)
        edge = {y: (a, b) for (y, a, b) in rows}
        for y in range(yt - d, y1 + 2):                                              # the side of the box we can see: the lid's near edge, three rows deep (without it the box under it stuck out)
            (la, lb) = edge.get(y, (xa, xb))
            up = [edge[y - k] for k in range(1, 4) if y - k in edge]
            if up and lean < 0:
                c.hline(min(a for (a, _b) in up), la - 1, y, shade(col, 0.66)) if min(a for (a, _b) in up) < la else None
            elif up and lean > 0:
                c.hline(lb + 1, max(b for (_a, b) in up), y, shade(col, 0.52)) if max(b for (_a, b) in up) > lb else None
        for (y, a, b) in rows:                                                       # its lid, seen from above
            c.hline(a, b, y, shade(col, 1.16 - 0.10 * (y - yt + d) / float(max(1, d))))
            c.put(b, y, shade(col, 0.70)); c.put(a, y, shade(col, 0.94))
        c.hline(rows[0][1], rows[0][2], rows[0][0], shade(col, 0.72))                 # the back edge of the lid
        c.hline(xa, xb, yt, shade(col, 1.30)); c.hline(xa, xb, y1, shade(col, 0.62)); c.hline(xa, xb, y1 + 1, shade(col, 0.42))      # its lit front edge, the card's slot, the dark under it
        c.put(xa + 3, y1, shade(col, 0.9)); c.put(xb - 3, y1, shade(col, 0.9))        # the tabs
        if i == n - 1:
            if opened:
                break
            (y0_, a0, b0), (y1_, a1, b1) = rows[1], rows[-2]                           # the pizzeria's print, lying flat on the lid: a red roundel with a pale slice in it, seen as shallow as the lid is
            mx, my, rx, ry = (a0 + b0 + a1 + b1) / 4.0 + 0.5, (y0_ + y1_) / 2.0 + 0.5, min(6.0, (b1 - a1) * 0.26), max(1.0, (y1_ - y0_ + 1) / 2.0 - 0.4)
            red = mix(hexc('b0453a'), shade(col, 1.0), 0.15)
            for y in range(y0_, y1_ + 1):
                for x in range(int(mx - rx) - 1, int(mx + rx) + 2):
                    u, v = (x + 0.5 - mx) / rx, (y + 0.5 - my) / ry
                    if u * u + v * v <= 1.0:
                        c.put(x, y, shade(red, 1.10 - 0.10 * v))
            for (y, w) in ((int(my), 1), (int(my) - 1, 2)) if d >= 5 else ():
                c.hline(int(mx) - w, int(mx) + w - 1, y, hexc('ecdcb4'))
    if opened:
        rows = _face_rows(q)
        for (y, a, b) in rows:
            c.hline(a, b, y, shade(card, 0.86 if y == rows[0][0] else 1.02)); c.put(a, y, shade(card, 1.2)); c.put(b, y, shade(card, 0.62))
        (ya, a, b), (yb, a2, b2) = rows[0], rows[-1]
        pizza_round(c, (a + b + a2 + b2) / 4.0 + 0.5, (ya + yb) / 2.0 + 0.4, (b2 - a2) / 2.0 - 1.5, max(1.8, (yb - ya) / 2.0 - 0.1), eaten=0.38)
        c.hline(a2, b2, yb, shade(card, 1.3))
        lid_raised(c, q, int((x1 - x0) * 0.62), 25 + 77 * opened, card, shade(card, 1.06), frame=shade(card, 0.74))


def first_aid_box(c, x0, x1, top, base, opened=0.0):
    """A white tin first-aid box, its red cross on the front, a carrying handle; searched, its lid stands up behind: a rolled bandage, a bottle, a folded dressing."""
    tin = hexc('e6e8e2')
    if opened:
        h = max(1, int(round(6 * opened)))
        for y in range(top - h, top):                                                 # the inside of the lid, in its shade
            c.hline(x0, x1, y, shade(tin, 0.72 if y > top - 3 else 0.84))
            c.put(x0, y, shade(tin, 1.0)); c.put(x1, y, shade(tin, 0.6))
        c.hline(x0, x1, top - h, shade(tin, 1.12))
        if h >= 4:
            c.rect(x0 + 2, top - 3, x0 + 4, top - 1, hexc('f4f0e6')); c.put(x0 + 3, top - 2, hexc('c9c2b0'))       # a bandage on end
            c.rect(x0 + 6, top - 4, x0 + 7, top - 1, hexc('b8691e')); c.hline(x0 + 6, x0 + 7, top - 5, hexc('ece8dc'))      # a bottle
            c.rect(x0 + 9, top - 2, min(x1 - 1, x0 + 11), top - 1, hexc('d8dfe0'))
    for y in range(top, base + 1):
        c.hline(x0, x1, y, shade(tin, 1.10 if y == top else 0.70 if y == base else 1.0 - 0.10 * (y - top) / float(base - top)))
    c.vline(x0, top, base - 1, shade(tin, 1.12)); c.vline(x1, top, base, shade(tin, 0.72))
    mx, my = (x0 + x1) // 2, (top + base) // 2 + 1
    c.hline(mx - 2, mx + 2, my, hexc('c0453a')); c.vline(mx, my - 2, my + 2 if my + 2 < base else base - 1, hexc('c0453a')); c.put(mx, my - 2, hexc('d8655a'))
    if not opened:
        c.hline(mx - 1, mx + 1, top - 1, hexc('7e868a')); c.put(mx - 2, top, hexc('7e868a')); c.put(mx + 2, top, hexc('7e868a'))      # the handle, folded flat


def box_on_floor(c, x0, x1, base, h, d, col, holds, opened=0.0, label=False):
    """A packed box (cardboard, or a wooden paint box) standing on the floor under a table, its front x0..x1, `h` rows high, its top seen `d` rows deep: the flaps taped shut; searched, they are folded
    out and we see what it `holds` (drawer_inside)."""
    top = base - h + 1
    c.shadow((x0 + x1) // 2 + 1, base + 1, (x1 - x0) // 2 + 3, 1.5, 100)
    q = ((x0, top), (x1, top), (x0 + 1, top - d), (x1 - 1, top - d))
    for (y, a, b) in _face_rows(q):
        c.hline(a, b, y, shade(col, 1.14 if y > top - d else 0.70))
    y = top - (d + 1) // 2
    c.hline(x0 + 1, x1 - 1, y, shade(col, 0.80))
    cardboard_box(c, x0, x1, top, base, label=label, col=col, seed=x1 - x0)
    if opened:
        mouth(c, q, col, holds, seed=5); flaps(c, q, opened, col, size=5)

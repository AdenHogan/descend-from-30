"""Maintenance room art (scenes/maintenance.tscn, every 3rd floor) — one 416 x 176 painted overlay
over its placeholder tiles: a cross-section frame, a blockwork back wall with pipes, a TOOL RACK over
a proper WORKBENCH (the scrap upgrade station; both drawn by tools/art/tool_rack.py), a FUSE BOX (painted by
tools/art/fuse_box.py: a flat board and its three EMPTY holders — the cartridge fuses, pilot lamps and
the electricity are laid over it live by scripts/fuse_box_fx.gd), a wired-glass window with the city behind it, an
oil drum, and a crate + a tool chest under the two loot nodes.

Run:  python3 tools/art/maintenance.py
Out:  assets/rooms/maintenance.png, assets/rooms/maintenance.json (where the glass is), docs/art_reference/modules/maintenance_x4.png

Local (0,0) = world (97,208) — the tilemap's used rect. Geometry (local):
  frame: slab y 0..15, floor edge y 160..175, right end x 400..415, left end x 0..15 with the
  doorway hole y 48..143; back wall y 16..135; floor y 136..159 (feet on world 352 = 144: things
  stand ON the floor with some of it behind them, not against the wall's foot).
  window x 288..351, y 32..111; workbench centre x 93 (world 190), top 110; fuse box
  x 192..238 y 58..108 (world 312,290); every coordinate inside it
  is written once, in tools/art/fuse_box.py, which also writes assets/rooms/fuse_box.json for the
  runtime; loot nodes at (311,132) + (375,132).
"""
import json
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import Canvas, hexc, mix, shade
import corridor_props3d as C3
import furn as F
import fuse_box as fuse_box_art
import propkit as K
import tool_rack as tool_rack_art

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
MW, MH = 416, 176
SLAB = hexc('4a4844')
SLAB_DK = hexc('34322e')
SLAB_LT = hexc('5e5b56')
PAINT = hexc('7a8a7a')
PAINT_DK = hexc('5e6e60')
MORTAR = hexc('6a7a6a')
PIPE = hexc('8a8a82')
PIPE_DK = hexc('5a5a54')
PIPE_LT = hexc('a8a8a0')
WOOD = hexc('7a5438')
WOOD_DK = hexc('5a3a26')
WOOD_LT = hexc('94694a')
STEEL = hexc('6a7074')
STEEL_DK = hexc('4a5054')
STEEL_LT = hexc('8a9094')
RED = hexc('a8322c')
YEL = hexc('d9b43a')
OIL = hexc('2a2622')
SEAM = 136                                   # where the wall meets the floor: a step BEHIND the feet line (144), so whatever stands in the room has floor under it and behind it
GLASS = (291, 35, 348, 108)                  # the window's glass: a HOLE (inclusive), the city is hung behind it by scripts/stair_window.gd


def frame(c):
    c.rect(0, 0, MW - 1, 15, SLAB)
    c.hline(0, MW - 1, 15, SLAB_DK)
    c.dither(0, 0, MW - 1, 12, SLAB_LT, 0.12, pattern='random')
    c.rect(0, 160, MW - 1, MH - 1, SLAB)
    c.hline(0, MW - 1, 160, SLAB_LT)
    c.dither(0, 162, MW - 1, MH - 1, SLAB_DK, 0.2, pattern='random')
    c.rect(400, 0, MW - 1, MH - 1, SLAB)
    c.vline(400, 16, 159, SLAB_DK)
    c.rect(0, 0, 15, MH - 1, SLAB)
    c.vline(15, 16, 47, SLAB_DK); c.vline(15, 144, 159, SLAB_DK)
    # the doorway through the left end: dark beyond, a steel frame on the room side
    c.rect(0, 48, 15, 143, hexc('141210'))
    c.dither(0, 48, 15, 60, hexc('24201c'), 0.5)
    c.rect(14, 44, 19, 143, STEEL)
    c.rect(0, 44, 19, 47, STEEL)
    c.vline(19, 44, 143, STEEL_DK)
    c.hline(0, 19, 47, STEEL_DK)


def _n(x, y, salt=0):
    """A cheap deterministic hash in [0, 1)."""
    v = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
    v = (v ^ (v >> 13)) * 1274126177
    return ((v ^ (v >> 16)) & 0xFFFF) / 65536.0


def wall(c):
    """Painted blockwork: every block a tone of its own with a lit upper edge and a shaded lower one, the joints raked back between them; darker gloss below, and a worn hazard band at the foot."""
    for y in range(16, SEAM - 6):
        row, low = y // 8, y >= 100
        off = 8 if row % 2 else 0
        for x in range(16, 400):
            bx, col = (x - off) // 16, PAINT_DK if low else PAINT
            k = 0.975 + 0.05 * _n(bx, row, 3)
            if y % 8 == 0 or (x - off) % 16 == 0:
                c.put(x, y, shade(MORTAR if not low else shade(PAINT_DK, 0.90), 0.97))          # the joint
                continue
            if y % 8 == 1:
                k += 0.055 if not low else 0.045
            elif y % 8 == 7:
                k -= 0.06 if not low else 0.05
            if (x - off) % 16 == 15:
                k -= 0.03
            c.put(x, y, shade(col, k))
    c.hline(16, 399, 100, shade(PAINT_DK, 0.72)); c.hline(16, 399, 99, shade(PAINT, 0.90))       # where the two paints meet
    blk, yel = hexc('2a2a2c'), hexc('b5963a')
    for y in range(SEAM - 6, SEAM):                                                 # the hazard band, scuffed through to the paint in places
        for x in range(16, 400):
            col = yel if ((x + y) // 5) % 2 else blk
            if _n(x // 3, y // 2, 9) > 0.86:
                col = mix(col, PAINT_DK, 0.65)
            c.put(x, y, shade(col, 1.08 if y == SEAM - 6 else (0.80 if y >= SEAM - 2 else 0.96)))
    F.ceiling_damp(c, 346, 398, 27, hexc('57502f'), seed=4, top=16, runs=2)


def _tube(c, x0, y0, x1, y1, col, across=True):
    """A length of pipe: lit along its top (or its left side), rolling into shade, and what it throws on the wall."""
    n = (y1 - y0) if across else (x1 - x0)
    for k in range(n + 1):
        t = k / float(max(1, n))
        q = shade(col, 1.30 if k == (1 if n > 2 else 0) else (1.12 if t < 0.5 else (0.86 if t < 0.85 else 0.58)))
        if across:
            c.hline(x0, x1, y0 + k, q)
        else:
            c.vline(x0 + k, y0, y1, q)
    for (k, a) in ((1, 84), (2, 40)):
        if across:
            c.hline(x0, x1, y1 + k, (0, 0, 0, a))
        else:
            c.vline(x1 + k, y0, y1, (0, 0, 0, a))


def _collar(c, x0, y0, x1, y1, col=None):
    """A joint on an upright pipe: a band wider than it by a pixel each side, lit on its top edge and its left."""
    col = col or PIPE
    c.rect(x0, y0, x1, y1, shade(col, 0.92))
    c.vline(x0 + 1, y0, y1, shade(col, 1.24)); c.vline(x1, y0, y1, shade(col, 0.56)); c.vline(x1 + 1, y0, y1, (0, 0, 0, 80))
    c.hline(x0, x1, y0, shade(col, 1.16)); c.hline(x0, x1, y1, shade(col, 0.60))


def _valve(c, cx, cy):
    """The stop valve on the riser: its cast body between two flanges, and the red handwheel out in front of it - a rim, four spokes, a nut - with its shade on the pipe behind."""
    import math
    for y in (cy - 9, cy + 7):
        _collar(c, cx - 4, y, cx + 4, y + 2, STEEL)
    c.rect(cx - 3, cy - 6, cx + 3, cy + 6, shade(PIPE, 0.88)); c.vline(cx - 2, cy - 6, cy + 6, PIPE_LT); c.vline(cx + 3, cy - 6, cy + 6, shade(PIPE, 0.55))
    for (dx, dy, dark) in ((2, 2, True), (0, 0, False)):
        for y in range(cy - 8, cy + 9):
            for x in range(cx - 8, cx + 9):
                r = math.hypot(x - cx, y - cy)
                spoke = r < 5.2 and (abs(x - cx) == abs(y - cy) or (r < 1.9))
                if not (4.9 <= r <= 6.9 or spoke):
                    continue
                if dark:
                    c.put(x + dx, y + dy, (0, 0, 0, 92))
                    continue
                lit = 1.0 - 0.40 * ((x - cx) + (y - cy)) / 9.6
                if r <= 1.9:
                    c.put(x, y, shade(hexc('b9bdbc'), 1.2 if (x - cx) + (y - cy) < 0 else 0.72))          # the nut
                elif r > 4.9:
                    c.put(x, y, shade(RED, lit * (1.12 if r < 6.1 else 0.82)))
                else:
                    c.put(x, y, shade(RED, 0.72 * lit))


def pipes(c):
    _tube(c, 16, 19, 399, 22, PIPE)
    _tube(c, 16, 25, 399, 27, PIPE)
    for x in range(40, 400, 64):                                    # the straps that hold them up: a bent steel strip over both, two screws
        c.rect(x, 17, x + 4, 29, shade(PIPE_DK, 0.95)); c.vline(x, 17, 29, shade(PIPE_DK, 1.35)); c.vline(x + 4, 17, 29, shade(PIPE_DK, 0.62)); c.vline(x + 5, 18, 29, (0, 0, 0, 78))
        c.hline(x, x + 4, 19, shade(PIPE_DK, 1.5)); c.hline(x, x + 4, 25, shade(PIPE_DK, 1.42)); c.hline(x, x + 4, 23, shade(PIPE_DK, 0.6))
        c.put(x + 2, 17, hexc('c8c8c0')); c.put(x + 2, 29, hexc('c8c8c0')); c.hline(x + 1, x + 4, 30, (0, 0, 0, 70))
    _tube(c, 258, 29, 261, SEAM + 1, PIPE, across=False)                 # a riser, teed off the lower one, down into the floor
    _collar(c, 257, 24, 262, 30); _collar(c, 257, SEAM - 8, 262, SEAM - 5); _collar(c, 256, SEAM - 1, 263, SEAM + 1)
    _valve(c, 260, 62)
    for (y, n) in ((74, 9), (77, 16), (81, 7)):                     # it has wept rust down the paint
        c.vline(263 + (y % 2), y, y + n, hexc('8a5a3a', 96))


def pegboard(c):
    tool_rack_art.pegboard(c)


def workbench(c):
    tool_rack_art.workbench(c)


def fuse_box(c):
    fuse_box_art.paint_box(c, STEEL, STEEL_DK, STEEL_LT)


def window(c):
    """A steel window of Georgian wired glass, let into the blocks. The glass is a HOLE: the city stands behind it (scripts/stair_window.gd, the stairwells' own view), and what is IN the glass -
    a little dust, the wire mesh, the light across it, the cracks - is drawn over the hole see-through. A sill comes out under it."""
    x0, y0, x1, y1 = 288, 32, 351, 111
    mid = (y0 + y1) // 2
    for (k, a) in ((1, 90), (2, 56), (3, 28)):                       # its shade on the wall
        c.vline(x1 + k, y0 + k, y1, (0, 0, 0, a))
    c.box(x0, y0, x1, y1, STEEL_DK, shade(STEEL_DK, 0.62))
    gx0, gy0, gx1, gy1 = GLASS

    def film(x, y, col, a):                                          # (Canvas.put blends with what is under it, and under a hole there is nothing: this sets the pixel)
        if gx0 <= x <= gx1 and gy0 <= y <= gy1:
            c.px[x, y] = tuple(col[:3]) + (a,)
    for y in range(gy0, gy1 + 1):
        for x in range(gx0, gx1 + 1):
            edge = min(x - gx0, gx1 - x, y - gy0, gy1 - y)
            film(x, y, hexc('a4aca8'), int(20 + 12 * _n(x // 2, y // 2, 5) + max(0, 5 - edge) * 9))      # dust, thicker into the corners
            if (x + y) % 10 == 0 or (x - y) % 10 == 0:
                film(x, y, hexc('2c343a'), 150)                      # the wire
    for (ya, yb) in ((gy0, mid - 2), (mid + 2, gy1)):
        c.hline(gx0, gx1, ya, shade(hexc('5a6870'), 0.5)); c.vline(gx0, ya, yb, shade(hexc('5a6870'), 0.55))          # the frame's own shade along its top and left
        for k in range(yb - ya - 3):                                 # and the light across it
            x = x1 - 12 - int(k * 0.55)
            for (dx, a) in ((0, 62), (1, 62), (4, 38)):
                if x0 + 5 < x + dx < x1 - 4:
                    film(x + dx, ya + 2 + k, (232, 240, 242), a)
    for (a, b, y, k) in ((x0 + 1, x1 - 1, y0 + 1, 1.62), (x0 + 1, x1 - 1, y1 - 1, 0.86), (x0 + 3, x1 - 3, mid - 1, 1.50), (x0 + 3, x1 - 3, mid + 1, 0.66), (x0 + 3, x1 - 3, y1 - 2, 1.42)):
        c.hline(a, b, y, shade(STEEL_DK, k))                         # the steel: a lit upper edge to every bar
    c.vline(x0 + 1, y0 + 2, y1 - 1, shade(STEEL_DK, 1.36)); c.vline(x1 - 2, y0 + 3, y1 - 2, shade(STEEL_DK, 1.22)); c.vline(x1 - 1, y0 + 2, y1 - 1, shade(STEEL_DK, 0.74))
    c.rect(x0 + 30, mid - 3, x0 + 34, mid + 1, STEEL_DK); c.hline(x0 + 30, x0 + 34, mid - 3, STEEL_LT); c.vline(x0 + 32, mid - 2, mid + 5, STEEL_LT); c.vline(x0 + 33, mid - 1, mid + 5, shade(STEEL, 0.7))      # the catch
    def crack(pts, lit):                                             # a dark hairline, the light caught on the edge beside it
        for (a, b) in zip(pts, pts[1:]):
            n = max(1, abs(a[0] - b[0]), abs(a[1] - b[1]))
            for i in range(n + 1):
                x, y = a[0] + int(round((b[0] - a[0]) * i / n)), a[1] + int(round((b[1] - a[1]) * i / n))
                film(x, y, hexc('1c262c'), 200); film(x + 1, y, (232, 240, 242), lit)
    hit = (x0 + 19, y0 + 15)                                         # something struck it here
    for (pts, lit) in (((hit, (x0 + 12, y0 + 7), (x0 + 9, y0 + 3)), 215), ((hit, (x0 + 17, y0 + 23), (x0 + 26, y0 + 34)), 225), ((hit, (x0 + 27, y0 + 12), (x0 + 38, y0 + 13)), 190),
                       ((hit, (x0 + 10, y0 + 18), (x0 + 4, y0 + 25)), 170), ((hit, (x0 + 24, y0 + 6)), 160)):
        crack(pts, lit)
    for (dx, dy) in ((0, 0), (1, 0), (0, 1), (-1, 1), (1, -1)):
        film(hit[0] + dx, hit[1] + dy, (238, 244, 246), 235)
    for (k, col) in ((0, shade(STEEL, 1.34)), (1, shade(STEEL, 1.20)), (2, shade(STEEL, 0.90)), (3, shade(STEEL, 0.62))):      # the sill: its top, its lip
        c.hline(x0 - 2 - (k > 0), x1 + 2 + (k > 0), y1 + k, col)
    c.hline(x0 - 1, x1 + 3, y1 + 4, (0, 0, 0, 96)); c.hline(x0, x1 + 3, y1 + 5, (0, 0, 0, 44))


def floor(c):
    """Cast slabs: a tone each, their joints cut in with one lit edge, the wall's shade along the back; three oil spills soaked in, and the drain under the riser."""
    import math
    for y in range(SEAM, 160):
        for x in range(16, 400):
            sx, sy = (x - 16) // 32, (y >= 141) + (y >= 149)          # the slabs shorten towards the wall
            k = 0.965 + 0.06 * _n(sx, sy, 7) + 0.035 * (_n(x, y, 2) - 0.5) + 0.05 * (y - SEAM) / 24.0
            if (x - 16) % 32 == 0 or y in (141, 149):
                k *= 0.84
            elif (x - 16) % 32 == 1 or y in (142, 150):
                k *= 1.06
            c.put(x, y, shade(hexc('6a6a64'), k))
    for (y, a) in ((SEAM, 130), (SEAM + 1, 86), (SEAM + 2, 50), (SEAM + 3, 24)):
        c.hline(16, 399, y, (12, 12, 10, a))
    for (x, y, rx, seed) in ((150, 154, 9, 3), (238, 155, 6, 5), (331, 154, 11, 8)):          # oil soaks IN: darkest in the middle, no tide mark, a little of its shine left
        F.floor_stain(c, x, y, rx, 2.7, OIL, seed=seed, alpha=(96, 172))
        for k in range(rx // 2):
            c.put(x - rx // 3 + k, y - 1, (126, 134, 146, 62 if k % 3 else 96))
    for y in range(147, 153):                                        # the drain: an iron grate in its ring
        for x in range(254, 268):
            r = math.hypot((x - 260.5) / 6.4, (y - 149.6) / 2.7)
            if r <= 1.0:
                c.put(x, y, hexc('7c7c76') if r > 0.74 and y < 150 else (hexc('484844') if r > 0.74 else (hexc('161614') if x % 2 else hexc('5c5c57'))))


def _grounded(c, x0, x1, base):
    """What makes a thing STAND on the floor: a tight black line where it touches, and its shade lying on the slabs beside and in front of it, away from the light."""
    for (k, a) in ((1, 200), (2, 110), (3, 60), (4, 28)):
        c.hline(x0 + k - 1, x1 + 2 + k, base + k, (12, 10, 9, a))
    for y in range(SEAM + 1, base + 1):                              # along its shaded side, back to the wall
        for k in range(1, 8):
            c.put(x1 + k, y, (12, 10, 9, max(0, 116 - 15 * k)))


def _crate(c, x0, x1, top, base, d, s, salt):
    """A deal packing crate: boards between corner battens, a brace across, nail heads, a boarded lid, its far end in shade."""
    col = hexc('9a7a4e')
    _grounded(c, x0, x1 + s, base)
    b = C3.box3d(c, x0, x1, top, base, d, col, s=s, lo=0.44, hi=1.26)
    tn = b['tn']
    bh = 8
    for y in range(top, base + 1):                                   # boards, each its own tone, grained
        i, row = (y - top) % bh, (y - top) // bh
        for x in range(x0, x1 + 1):
            k = 1.13 if i == 0 else (0.50 if i == bh - 1 else 1.0 - 0.03 * i)
            k *= 0.93 + 0.08 * _n(row, salt, 6) + 0.09 * _n(x // 6, y, 4 + salt) - 0.10 * (y - top) / float(base - top)
            c.put(x, y, shade(col, k))
    n = x1 - x0 - 10
    for k in range(n + 1):                                           # the brace, corner to corner, standing off them
        x, y = x0 + 5 + k, base - 2 - int(round(k * (base - top - 6) / float(n)))
        for (dy, f) in ((-3, 1.34), (-2, 1.14), (-1, 1.08), (0, 0.92), (1, 0.40)):
            c.put(x, y + dy, shade(col, f))
    for bx in (x0, x1 - 4):                                          # the battens down its corners
        for x in range(bx, bx + 5):
            c.vline(x, top, base, shade(col, 1.26 if x == bx else (0.68 if x == bx + 4 else 1.06)))
        if bx == x0:
            c.vline(bx + 5, top + 1, base, shade(col, 0.50))
        for y in range(top + 3, base, bh):
            c.put(bx + 2, y, hexc('4a3a26')); c.put(bx + 3, y - 1, hexc('c8b48c'))
    c.hline(x0, x1, top, shade(col, 1.36)); c.hline(x0, x1, base, shade(col, 0.42))
    for k in range(2, d, 2):                                         # the lid's boards
        sh = int(round(s * k / float(d)))
        c.hline(x0 + sh, x1 + sh, top - k, shade(tn[4], 0.74))
        for x in (x0 + 4, x1 - 3):
            c.put(x + sh, top - k + 1, hexc('5e4a2e'))
    c.vline(x0, top, base, shade(col, 1.30))


def crate(c):
    """The packing crate under loot node a (311,132): knee-high to nobody, it fills the wall under the window up to its sill."""
    _crate(c, 290, 334, 121, 144, 5, 4, 0)


def oil_drum(c):
    """A steel oil drum in the corner by the riser: two rolled hoops, a rim, a bung in its lid, the paint worn to rust where it has been rolled."""
    cx, rx, top, base = 276, 11, 108, 143
    blue = hexc('3f5f70')
    _grounded(c, cx - rx + 1, cx + rx - 1, base + 1)
    K.cyl(c, cx, top, base - 1, rx, blue, ry=2.2, cap=True, lo=0.42, hi=1.36, n=7)
    for y in (top + 11, top + 23):                                   # the hoops stand out of it: lit above, a shade below
        for x in range(cx - rx, cx + rx):
            u = (x + 0.5 - cx) / rx
            dy = int(round(2.2 * (1 - u * u) ** 0.5))
            f = 1.30 - 0.75 * abs(u + 0.35)
            c.put(x, y + dy - 1, shade(blue, f * 1.18)); c.put(x, y + dy, shade(blue, f * 0.92)); c.put(x, y + dy + 1, shade(blue, f * 0.50))
    for x in range(cx - rx, cx + rx):                                # the chime round its lid
        u = (x + 0.5 - cx) / rx
        dy = int(round(2.2 * (1 - u * u) ** 0.5))
        c.put(x, top + dy, shade(blue, 1.62 - 0.7 * abs(u + 0.3))); c.put(x, top + dy + 1, shade(blue, 0.55))
        c.put(x, base - 1 + dy, shade(blue, 0.42))
    c.rect(cx + 2, top - 1, cx + 5, top, hexc('22282c')); c.hline(cx + 2, cx + 5, top - 1, hexc('8f9a9e'))          # the bung
    for (x, y, n) in ((cx - 8, top + 15, 4), (cx - 6, top + 16, 3), (cx + 3, top + 28, 5), (cx - 3, top + 5, 3), (cx + 6, top + 14, 2), (cx - 9, top + 30, 5)):
        c.hline(x, x + n, y, hexc('7a4a30', 190)); c.put(x + 1, y + 1, hexc('5c3626', 170))
    c.rect(cx - 5, top + 15, cx + 3, top + 21, hexc('c9b98e')); c.hline(cx - 5, cx + 3, top + 21, hexc('8f8262')); c.vline(cx + 3, top + 15, top + 21, hexc('a3956f'))      # a paper label, half gone
    c.hline(cx - 4, cx + 1, top + 17, hexc('5a4a38')); c.hline(cx - 4, cx - 1, top + 19, hexc('5a4a38')); c.put(cx + 3, top + 15, shade(blue, 0.8)); c.put(cx + 2, top + 21, shade(blue, 0.8))


def tool_chest(c):
    """A roller cabinet, chest high: a red enamelled top box on a deeper base, a chrome pull along every drawer, one left out with the spanners showing, a rubber mat, an oil can and a rag
    on top, and four castors you can see the floor between."""
    x0, x1, top, mid, base = 357, 391, 92, 114, 138
    s = 5
    _grounded(c, x0 + 1, x1 + s - 1, 144)
    c.rect(x0 + 2, base + 1, x1 + s - 2, 143, (10, 8, 8, 176))       # the dark under it
    for (wx, back) in ((x0 + 9, True), (x1 - 4, True), (x0 + 1, False), (x1 - 6, False)):                 # the castors: the far pair in shade, the near pair on the floor
        y0 = base + 1
        k = 0.55 if back else 1.0
        if back:
            continue
        c.rect(wx, y0, wx + 5, y0 + 1, shade(hexc('8a9094'), k)); c.hline(wx, wx + 5, y0, shade(hexc('b4babc'), k))
        for (dy, a, b) in ((2, 1, 4), (3, 0, 5), (4, 0, 5), (5, 1, 4)):
            c.hline(wx + a, wx + b, y0 + dy - 0, hexc('1a1a1c'))
        c.put(wx + 1, y0 + 3, hexc('4a4e52')); c.rect(wx + 2, y0 + 3, wx + 3, y0 + 4, hexc('9aa1a4'))
    C3.box3d(c, x0, x1, mid, base, 3, RED, s=s, lo=0.40, hi=1.24)
    C3.box3d(c, x0 + 1, x1 - 1, top, mid - 2, 5, RED, s=s, lo=0.44, hi=1.34)
    c.hline(x0, x1 + 1, mid - 1, shade(RED, 0.30))
    for k in range(1, 5):                                            # the mat let into its top
        sh = int(round(s * k / 5.0))
        c.hline(x0 + sh + 3, x1 + sh - 3, top - k, hexc('26282a') if k < 4 else hexc('3a3e42'))
    pull, dark = hexc('c4c9cb'), shade(RED, 0.30)

    def drawer(y, h, a, z, k=1.0):
        c.rect(a, y, z, y + h - 1, shade(RED, 1.02 * k)); c.hline(a, z, y + h - 1, shade(RED, 0.62 * k)); c.vline(a, y, y + h - 1, shade(RED, 1.28 * k)); c.vline(z, y, y + h - 1, shade(RED, 0.70 * k))
        c.hline(a + 1, z - 1, y, pull); c.hline(a + 1, z - 1, y + 1, shade(RED, 0.48)); c.hline(a + 3, a + 6, y, hexc('f2f6f6'))
        c.hline(a, z, y + h, dark); c.vline(a - 1, y, y + h, shade(RED, 0.5)); c.vline(z + 1, y, y + h, shade(RED, 0.5))
    a, z = x0 + 4, x1 - 4
    drawer(94, 4, a, z); drawer(99, 4, a, z); drawer(104, 7, a, z)
    c.rect(a, 116, z, 137, dark)
    # the one that is out: we look down past its pull onto the tools
    c.rect(a, 116, z, 120, hexc('1a1614'))
    for (x, y, n, col) in ((a + 2, 117, 10, hexc('9aa1a4')), (a + 4, 119, 11, hexc('b4babc')), (a + 16, 117, 7, hexc('9aa1a4')), (a + 18, 119, 6, hexc('c8963a'))):
        c.hline(x, x + n, y, col); c.put(x, y - 1, shade(col, 1.2)); c.put(x + n, y - 1, shade(col, 0.8))
    c.hline(a, z, 118, hexc('2c2624'))
    drawer(130, 7, a, z)
    drawer(121, 7, a - 2, z + 2, k=1.08)
    c.hline(a - 1, z + 3, 128, (0, 0, 0, 160)); c.hline(a, z + 3, 129, (0, 0, 0, 100)); c.hline(a + 1, z + 2, 130, (0, 0, 0, 50))
    for (y, col) in ((107, hexc('d8d2c0')), (108, hexc('c8c2b0')), (109, hexc('a8a290'))):   # a maker's plate
        c.hline(z - 8, z - 3, y, col)
    for (x, y) in ((x0 + 2, 124), (x0 + 2, 133), (x1 - 2, 98), (x0 + 3, 110)):               # chips through the enamel
        c.put(x, y, hexc('6a5a54')); c.put(x, y + 1, shade(RED, 0.6))
    K.contact_shadow(c, x0 + 10, top - 1, 5, 1.2)
    K.cyl(c, x0 + 9, top - 9, top - 2, 3.4, hexc('b8862e'), ry=1.1)  # the oil can: a drum, a cone, a long spout
    K.frustum(c, x0 + 9, top - 13, top - 10, 0.8, 3.0, hexc('b8862e'), ry_t=0.4, ry_b=1.0)
    c.line(x0 + 10, top - 14, x0 + 15, top - 19, hexc('8f979b')); c.put(x0 + 15, top - 19, hexc('dfe4e4'))
    for (dy, xa, xb) in ((-3, 1, 7), (-2, 0, 8), (-1, -1, 8), (0, -1, 7), (1, 0, 7), (2, 0, 7), (3, 0, 6), (4, 1, 6), (5, 1, 4), (6, 2, 3)):          # a rag over the edge
        for x in range(xa, xb + 1):
            c.put(x1 - 13 + x, top + dy, shade(hexc('8a98a8'), (1.16 if (x + dy) % 4 == 0 else (0.72 if (x + dy) % 4 == 2 else 0.95)) - (0.12 if dy > 0 else 0.0)))


def loot_props(c):
    oil_drum(c)
    crate(c)                                                         # node a, 311,132
    tool_chest(c)                                                    # node b, 375,132


def build():
    c = Canvas(w=MW, h=MH, seed=81)
    wall(c)
    pipes(c)
    window(c)
    pegboard(c)
    fuse_box(c)
    floor(c)
    workbench(c)
    loot_props(c)
    frame(c)
    return c


if __name__ == '__main__':
    c = build()
    holes = [(x, y) for y in range(MH) for x in range(MW) if c.img.getpixel((x, y))[3] != 255 and not (GLASS[0] <= x <= GLASS[2] and GLASS[1] <= y <= GLASS[3])]
    if holes:
        sys.exit('transparent pixels outside the glass %s' % holes[:5])
    out = os.path.join(ROOT, 'assets', 'rooms', 'maintenance.png')
    ref = os.path.join(ROOT, 'docs', 'art_reference', 'modules', 'maintenance_x4.png')
    from PIL import Image
    meta = os.path.join(ROOT, 'assets', 'rooms', 'maintenance.json')
    said = json.dumps({'glass': list(GLASS)}) + '\n'
    x4 = c.img.resize((MW * 4, MH * 4), Image.NEAREST)
    if '--check' in sys.argv:
        # the gate: the committed art is what this file paints (stale = lamps and fuses laid over the wrong cabinet)
        bad = [os.path.relpath(p, ROOT) for p, im in ((out, c.img), (ref, x4))
               if not os.path.exists(p) or Image.open(p).convert('RGBA').tobytes() != im.tobytes()]
        if not os.path.exists(meta) or open(meta).read() != said:
            bad.append(os.path.relpath(meta, ROOT))
        if bad:
            print('MAINTENANCE: out of date: ' + ', '.join(bad))
            sys.exit(1)
        print('maintenance art current')
        sys.exit(0)
    c.img.save(out)
    x4.save(ref)
    with open(meta, 'w') as fh:
        fh.write(said)
    print('wrote', out)

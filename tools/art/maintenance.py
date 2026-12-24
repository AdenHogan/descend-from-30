"""Maintenance room art (scenes/maintenance.tscn, every 3rd floor) — one 416 x 176 painted overlay
over its placeholder tiles: a cross-section frame, a blockwork back wall with pipes, a TOOL RACK over
a proper WORKBENCH (the scrap upgrade station; both drawn by tools/art/tool_rack.py), a FUSE BOX with its door hanging open (painted by
tools/art/fuse_box.py: the cabinet and its three EMPTY holders — the cartridge fuses, pilot lamps and
the electricity are laid over it live by scripts/fuse_box_fx.gd), a wired-glass window, and a crate +
a tool chest under the two loot nodes.

Run:  python3 tools/art/maintenance.py
Out:  assets/rooms/maintenance.png, docs/art_reference/modules/maintenance_x4.png

Local (0,0) = world (97,208) — the tilemap's used rect. Geometry (local):
  frame: slab y 0..15, floor edge y 160..175, right end x 400..415, left end x 0..15 with the
  doorway hole y 48..143; back wall y 16..143; floor strip y 144..159 (feet on world 352 = 144).
  window x 288..351, y 32..111; workbench centre x 93 (world 190), top 110; fuse box
  x 192..238 (its door hangs open to x 249), y 58..108 (world 312,290); every coordinate inside it
  is written once, in tools/art/fuse_box.py, which also writes assets/rooms/fuse_box.json for the
  runtime; loot nodes at (311,132) + (365,132).
"""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import Canvas, hexc, mix, shade
import corridor_props3d as C3
import furn as F
import fuse_box as fuse_box_art
import propkit as K
import props3d as P3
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
    for y in range(16, 138):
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
    for y in range(138, 144):                                                 # the hazard band, scuffed through to the paint in places
        for x in range(16, 400):
            col = yel if ((x + y) // 5) % 2 else blk
            if _n(x // 3, y // 2, 9) > 0.86:
                col = mix(col, PAINT_DK, 0.65)
            c.put(x, y, shade(col, 1.08 if y == 138 else (0.80 if y >= 142 else 0.96)))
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
    _tube(c, 258, 29, 261, 143, PIPE, across=False)                 # a riser, teed off the lower one, down into the floor
    _collar(c, 257, 24, 262, 30); _collar(c, 257, 134, 262, 137); _collar(c, 256, 141, 263, 143)
    _valve(c, 260, 62)
    for (y, n) in ((74, 9), (77, 16), (81, 7)):                     # it has wept rust down the paint
        c.vline(263 + (y % 2), y, y + n, hexc('8a5a3a', 96))
    _tube(c, 214, 29, 216, 57, STEEL_DK, across=False)              # conduit down to the fuse box, saddled to the wall
    for y in (36, 48):
        c.hline(212, 218, y, shade(STEEL, 1.15)); c.hline(212, 218, y + 1, shade(STEEL, 0.7)); c.put(212, y, hexc('c8ccca')); c.put(218, y, hexc('c8ccca'))


def pegboard(c):
    tool_rack_art.pegboard(c)


def workbench(c):
    tool_rack_art.workbench(c)


def fuse_box(c):
    fuse_box_art.paint_box(c, STEEL, STEEL_DK, STEEL_LT)


def window(c):
    """A steel window of Georgian wired glass, let into the blocks: the frame's lit edges and its shade on the glass, daylight thinning down the frosting, the mesh in it, one pane cracked, a
    sill that comes out."""
    x0, y0, x1, y1 = 288, 32, 351, 111
    mid = (y0 + y1) // 2
    for (k, a) in ((1, 90), (2, 56), (3, 28)):                       # its shade on the wall
        c.vline(x1 + k, y0 + k, y1, (0, 0, 0, a))
    c.box(x0, y0, x1, y1, STEEL_DK, shade(STEEL_DK, 0.62))
    for (ya, yb) in ((y0 + 3, mid - 2), (mid + 2, y1 - 3)):
        for y in range(ya, yb + 1):
            f = (y - y0) / float(y1 - y0)
            for x in range(x0 + 3, x1 - 2):
                g = 1.10 - 0.30 * f - 0.05 * (x - x0) / 63.0 + 0.05 * (_n(x, y, 5) - 0.5)
                c.put(x, y, shade(hexc('8696a1'), g))
                if (x + y) % 8 == 0 or (x - y) % 8 == 0:
                    c.put(x, y, shade(hexc('5e6e78'), 1.06 - 0.2 * f))         # the wire
        c.hline(x0 + 3, x1 - 3, ya, shade(hexc('5a6870'), 0.72)); c.hline(x0 + 3, x1 - 3, ya + 1, (20, 26, 30, 70))          # the frame's own shade along its top and left
        c.vline(x0 + 3, ya, yb, shade(hexc('5a6870'), 0.82)); c.vline(x0 + 4, ya + 1, yb, (20, 26, 30, 46))
        for k in range(yb - ya - 3):                                 # and the light across it
            x = x1 - 12 - int(k * 0.55)
            for (dx, a) in ((0, 44), (1, 44), (4, 26)):
                if x0 + 5 < x + dx < x1 - 4:
                    c.put(x + dx, ya + 2 + k, (232, 240, 242, a))
    for (a, b, y, k) in ((x0 + 1, x1 - 1, y0 + 1, 1.62), (x0 + 1, x1 - 1, y1 - 1, 0.86), (x0 + 3, x1 - 3, mid - 1, 1.50), (x0 + 3, x1 - 3, mid + 1, 0.66), (x0 + 3, x1 - 3, y1 - 2, 1.42)):
        c.hline(a, b, y, shade(STEEL_DK, k))                         # the steel: a lit upper edge to every bar
    c.vline(x0 + 1, y0 + 2, y1 - 1, shade(STEEL_DK, 1.36)); c.vline(x1 - 2, y0 + 3, y1 - 2, shade(STEEL_DK, 1.22)); c.vline(x1 - 1, y0 + 2, y1 - 1, shade(STEEL_DK, 0.74))
    c.rect(x0 + 30, mid - 3, x0 + 34, mid + 1, STEEL_DK); c.hline(x0 + 30, x0 + 34, mid - 3, STEEL_LT); c.vline(x0 + 32, mid - 2, mid + 5, STEEL_LT); c.vline(x0 + 33, mid - 1, mid + 5, shade(STEEL, 0.7))      # the catch
    P3.glass_crack(c, [(x0 + 12, y0 + 5), (x0 + 19, y0 + 13), (x0 + 17, y0 + 20), (x0 + 26, y0 + 31)], (44, 56, 64, 170), (226, 236, 238, 210), branch=(1, x0 + 31, y0 + 11), thin=(226, 236, 238, 150))
    for (k, col) in ((0, shade(STEEL, 1.34)), (1, shade(STEEL, 1.20)), (2, shade(STEEL, 0.90)), (3, shade(STEEL, 0.62))):      # the sill: its top, its lip
        c.hline(x0 - 2 - (k > 0), x1 + 2 + (k > 0), y1 + k, col)
    c.hline(x0 - 1, x1 + 3, y1 + 4, (0, 0, 0, 96)); c.hline(x0, x1 + 3, y1 + 5, (0, 0, 0, 44))


def floor(c):
    """Cast slabs: a tone each, their joints cut in with one lit edge, the wall's shade along the back; three oil spills soaked in, and the drain under the riser."""
    import math
    for y in range(144, 160):
        for x in range(16, 400):
            sx, sy = (x - 16) // 32, 0 if y < 152 else 1
            k = 0.965 + 0.06 * _n(sx, sy, 7) + 0.035 * (_n(x, y, 2) - 0.5) + 0.05 * (y - 144) / 16.0
            if (x - 16) % 32 == 0 or y == 152:
                k *= 0.84
            elif (x - 16) % 32 == 1 or y == 153:
                k *= 1.06
            c.put(x, y, shade(hexc('6a6a64'), k))
    for (y, a) in ((144, 120), (145, 78), (146, 46), (147, 22)):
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


def crate(c):
    """A deal packing crate: boards between corner battens, a brace across, nail heads, a boarded lid, its far end in shade."""
    x0, x1, top, base = 297, 321, 124, 143
    col = hexc('9a7a4e')
    c.shadow(312, 145, 17, 2, 120)
    b = C3.box3d(c, x0, x1, top, base, 5, col, s=3, lo=0.44, hi=1.26)
    tn = b['tn']
    for y in range(top, base + 1):                                   # three boards, grained
        i = (y - top) % 7
        for x in range(x0, x1 + 1):
            k = 1.13 if i == 0 else (0.52 if i == 6 else 1.0 - 0.035 * i)
            k *= 0.95 + 0.09 * _n(x // 5, y, 4) - 0.10 * (y - top) / float(base - top)
            c.put(x, y, shade(col, k))
    n = x1 - x0 - 8
    for k in range(n + 1):                                           # the brace, corner to corner, standing off them
        x, y = x0 + 4 + k, base - 2 - int(round(k * (base - top - 5) / float(n)))
        c.put(x, y - 2, shade(col, 1.34)); c.put(x, y - 1, shade(col, 1.12)); c.put(x, y, shade(col, 0.96)); c.put(x, y + 1, shade(col, 0.40))
    for bx in (x0, x1 - 3):                                          # the battens down its corners
        for x in range(bx, bx + 4):
            c.vline(x, top, base, shade(col, 1.24 if x == bx else (0.70 if x == bx + 3 else 1.06)))
        if bx == x0:
            c.vline(bx + 4, top + 1, base, shade(col, 0.50))
        for y in (top + 2, top + 9, top + 16):
            c.put(bx + 1, y, hexc('4a3a26')); c.put(bx + 2, y - 1, hexc('c8b48c'))
    c.hline(x0, x1, top, shade(col, 1.36)); c.hline(x0, x1, base, shade(col, 0.42))
    for k in (2, 4):                                                 # the lid's boards
        sh = int(round(3 * k / 5.0))
        c.hline(x0 + sh, x1 + sh, top - k, shade(tn[4], 0.74))
    for (x, k) in ((x0 + 3, 1), (x1 - 2, 1), (x0 + 4, 3), (x1 - 1, 3)):
        c.put(x, top - k, hexc('5e4a2e'))
    c.vline(x0, top, base, shade(col, 1.30))


def tool_chest(c):
    """A roller cabinet: a red enamelled chest on castors, a chrome pull along each drawer, one left out with the spanners showing, a rubber mat, an oil can and a rag on top."""
    x0, x1, top, base = 351, 375, 113, 140
    c.shadow(365, 145, 17, 2, 125)
    for wx in (x0 + 2, x1 - 4, x1 + 1):                              # the castors
        c.rect(wx, 141, wx + 2, 143, hexc('1e1e20')); c.put(wx, 141, hexc('5a5e62')); c.put(wx + 1, 142, hexc('8a8e92')); c.hline(wx, wx + 2, 143, hexc('101012'))
    b = C3.box3d(c, x0, x1, top, base, 5, RED, s=3, lo=0.44, hi=1.34)
    for k in range(1, 5):                                            # the mat let into its top
        sh = int(round(3 * k / 5.0))
        c.hline(x0 + sh + 2, x1 + sh - 2, top - k, hexc('26282a') if k < 4 else hexc('3a3e42'))
    pull, dark = hexc('c4c9cb'), shade(RED, 0.30)

    def drawer(y, h, a=x0 + 2, z=x1 - 2, k=1.0):
        c.rect(a, y, z, y + h - 1, shade(RED, 1.02 * k)); c.hline(a, z, y + h - 1, shade(RED, 0.62 * k)); c.vline(a, y, y + h - 1, shade(RED, 1.28 * k)); c.vline(z, y, y + h - 1, shade(RED, 0.70 * k))
        c.hline(a + 1, z - 1, y, pull); c.hline(a + 1, z - 1, y + 1, shade(RED, 0.48)); c.put(a + 2, y, hexc('f2f6f6'))
        c.hline(a, z, y + h, dark)
    drawer(115, 4); drawer(120, 4)
    c.rect(x0 + 2, 125, x1 - 2, 139, dark)
    drawer(133, 6)
    # the one that is out: we look down past its pull onto the tools
    c.rect(x0 + 2, 125, x1 - 2, 128, hexc('1a1614'))
    for (x, y, n, col) in ((x0 + 4, 126, 8, hexc('9aa1a4')), (x0 + 5, 128, 9, hexc('b4babc')), (x0 + 15, 126, 5, hexc('9aa1a4')), (x0 + 16, 128, 5, hexc('c8963a'))):
        c.hline(x, x + n, y, col); c.put(x, y - 1, shade(col, 1.2)); c.put(x + n, y - 1, shade(col, 0.8))
    c.hline(x0 + 2, x1 - 2, 127, hexc('2c2624'))
    drawer(129, 6, a=x0 + 1, z=x1 - 1, k=1.06)
    c.hline(x0 + 2, x1, 135, (0, 0, 0, 150)); c.hline(x0 + 3, x1, 136, (0, 0, 0, 90))
    for (y, col) in ((117, hexc('d8d2c0')), (118, hexc('b8b2a0'))):   # a maker's plate
        c.hline(x1 - 7, x1 - 4, y, col)
    c.vline(x1 + 3, 117, 128, hexc('9aa1a4')); c.put(x1 + 3, 117, hexc('e2e6e6')); c.put(x1 + 2, 118, hexc('6a7074')); c.put(x1 + 2, 127, hexc('6a7074'))        # the push bar at its end
    K.contact_shadow(c, x0 + 8, top - 1, 4, 1.2)
    K.cyl(c, x0 + 7, top - 7, top - 2, 2.6, hexc('b8862e'), ry=1.0)  # the oil can: a drum, a cone, a long spout
    K.frustum(c, x0 + 7, top - 10, top - 8, 0.6, 2.2, hexc('b8862e'), ry_t=0.4, ry_b=0.8)
    c.line(x0 + 8, top - 11, x0 + 12, top - 15, hexc('8f979b')); c.put(x0 + 12, top - 15, hexc('dfe4e4'))
    for (dy, xa, xb) in ((-2, 0, 6), (-1, -1, 6), (0, -1, 5), (1, 0, 5), (2, 0, 4), (3, 1, 4), (4, 1, 2)):          # a rag over the edge
        for x in range(xa, xb + 1):
            c.put(x1 - 10 + x, top + dy, shade(hexc('8a98a8'), (1.16 if (x + dy) % 4 == 0 else (0.72 if (x + dy) % 4 == 2 else 0.95)) - (0.12 if dy > 0 else 0.0)))


def loot_props(c):
    crate(c)                                                         # node a, 311,132
    tool_chest(c)                                                    # node b, 365,132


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
    holes = [(x, y) for y in range(MH) for x in range(MW) if c.img.getpixel((x, y))[3] != 255]
    if holes:
        sys.exit('transparent pixels %s' % holes[:5])
    out = os.path.join(ROOT, 'assets', 'rooms', 'maintenance.png')
    ref = os.path.join(ROOT, 'docs', 'art_reference', 'modules', 'maintenance_x4.png')
    from PIL import Image
    x4 = c.img.resize((MW * 4, MH * 4), Image.NEAREST)
    if '--check' in sys.argv:
        # the gate: the committed art is what this file paints (stale = lamps and fuses laid over the wrong cabinet)
        bad = [os.path.relpath(p, ROOT) for p, im in ((out, c.img), (ref, x4))
               if not os.path.exists(p) or Image.open(p).convert('RGBA').tobytes() != im.tobytes()]
        if bad:
            print('MAINTENANCE: out of date: ' + ', '.join(bad))
            sys.exit(1)
        print('maintenance art current')
        sys.exit(0)
    c.img.save(out)
    x4.save(ref)
    print('wrote', out)

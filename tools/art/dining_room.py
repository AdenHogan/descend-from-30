"""Dining room module — 320 x 144 native pixel art, in the living room's style.

Run:  python3 tools/art/dining_room.py
Out:  assets/rooms/dining_room.png (+ dining_room_floor.png, docs preview)

Layout (left -> right): x 4..96 is where the BALCONY doors go on a balcony slot (the scene's Balcony
node draws over the art there), so it only holds a low sideboard and a radiator. Then the dining
table pulled forward to the lane like the bed and the bath, a meal abandoned on it (nodes: either end
of the table top), chairs behind it and one knocked over in front; a pendant lamp and two pictures
above it; a dead plant under the R window box; and a Welsh dresser in the right corner (nodes: the
plate rack drawers, the cupboard below). Damask paper over a painted wainscot; boards that repeat
every 32px.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
import pixlib as PX
from pixlib import persp
from pixlib import Canvas, hexc, shade, W, H, finish_module

SEED = 61

PAPER = hexc('7a5a4c')          # faded rose damask
PAPER_MOTIF = hexc('86665a')
PAPER_MOTIF2 = hexc('6e5045')
PAPER_TOP = hexc('6c4f43')
CROWN = hexc('4c3a33')
CROWN_HI = hexc('625047')
WAINS = hexc('b3a88f')          # painted wainscot, gone yellow
WAINS_DK = hexc('9a8f77')
WAINS_LT = hexc('c4baa2')
RAIL = hexc('5c4436')
RAIL_HI = hexc('745746')
SKIRT = hexc('3e2d23')
SKIRT_HI = hexc('56433a')
SEAM = hexc('241a14')

BOARD = hexc('4f3a2b')          # dark stained boards
BOARD_DK = hexc('44321f')
BOARD_LT = hexc('5a4332')
BOARD_LINE = hexc('33251a')

WOOD = hexc('5e3d28')
WOOD_DK = hexc('472d1d')
WOOD_LT = hexc('76513a')
WOOD_OUT = hexc('27180f')
BRASS = hexc('b09456')
CLOTH = hexc('d6d0bf')          # tablecloth
CLOTH_DK = hexc('b9b2a0')
PLATE = hexc('e8e4d8')
PLATE_BLUE = hexc('5f7896')
FRAME = hexc('7a5a2a')
FRAME_DK = hexc('3b2718')
DAMP = hexc('4f3d36', 70)


def wall(c):
    c.rect(0, 0, W - 1, 93, PAPER)
    # damask: a small diamond-and-dot motif on a 16px grid, staggered rows
    for y in range(18, 56, 12):
        off = 0 if ((y - 18) // 12) % 2 == 0 else 8
        for x in range(off + 4, W, 16):
            c.put(x, y, PAPER_MOTIF)
            c.put(x - 1, y + 1, PAPER_MOTIF); c.put(x + 1, y + 1, PAPER_MOTIF)
            c.put(x - 2, y + 2, PAPER_MOTIF2); c.put(x + 2, y + 2, PAPER_MOTIF2)
            c.put(x - 1, y + 3, PAPER_MOTIF); c.put(x + 1, y + 3, PAPER_MOTIF)
            c.put(x, y + 4, PAPER_MOTIF)
            c.put(x, y + 2, PAPER_MOTIF2)
    c.rect(0, 6, W - 1, 8, PAPER_TOP)
    c.dither(0, 9, W - 1, 13, PAPER_TOP, 0.5)
    c.rect(0, 0, W - 1, 4, CROWN)
    c.hline(0, W - 1, 4, CROWN_HI)
    c.hline(0, W - 1, 5, shade(CROWN, 0.8))
    # the wainscot: a dado rail, tongue-and-groove boards painted cream
    c.rect(0, 60, W - 1, 93, WAINS)
    for x in range(0, W, 8):
        c.vline(x, 64, 93, WAINS_DK)
        c.vline(x + 1, 64, 93, WAINS_LT)
    c.rect(0, 60, W - 1, 63, RAIL)
    c.hline(0, W - 1, 60, RAIL_HI)
    c.hline(0, W - 1, 64, shade(WAINS, 0.8))
    c.rect(0, 94, W - 1, 99, SKIRT)
    c.hline(0, W - 1, 94, SKIRT_HI)
    c.hline(0, W - 1, 99, SEAM)


def decay(c):
    # damp stains + a strip of paper peeling off, the wainscot scuffed and chipped
    import furn as F
    F.ceiling_damp(c, 226, 270, 12, DAMP, seed=63)
    c.poly([(208, 20), (216, 18), (214, 36), (209, 40)], shade(PAPER, 1.12))
    c.line(209, 40, 214, 36, PAPER_MOTIF2)
    for x in (110, 176, 238):
        c.dither(x, 84, x + 6, 92, WAINS_DK, 0.5)
    import furn as F


@persp
def floor(c):
    # dark boards running along the room, joints staggered on a 32px cycle
    c.rect(0, 100, W - 1, H - 1, BOARD)
    rows = [100, 104, 109, 115, 122, 130, 139, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        col = (BOARD, BOARD_DK, BOARD_LT)[r % 3]
        c.rect(0, y0, W - 1, y1, col)
        c.hline(0, W - 1, y0, BOARD_LINE)
        j = (r * 11) % 32
        for x in range(j, W, 32):
            c.vline(x, y0, y1, BOARD_LINE)
        for x in range(W):                                    # grain, 32-periodic
            if (x * 5 + r * 7) % 32 in (2, 17) and y1 - y0 > 3:
                c.put(x, y0 + 2, shade(col, 0.88))
    c.hline(0, W - 1, 100, shade(BOARD, 0.55))
    c.hline(0, W - 1, 101, shade(BOARD, 0.75))


# --- the balcony strip (x 4..96): only things the balcony may cover ---------------------------
def sideboard(c):
    # a low sideboard left of the L window box, candlesticks and a fruit bowl gone to rot
    x0, x1, top, base = 8, 46, 70, 100
    c.shadow(27, base, 20, 2, 90)
    c.rect(x0 - 1, top, x1 + 1, top + 2, WOOD_LT)
    c.hline(x0 - 1, x1 + 1, top, shade(WOOD_LT, 1.1))
    c.box(x0, top + 3, x1, base - 5, WOOD, WOOD_OUT)
    c.box(x0 + 2, top + 5, 26, base - 7, WOOD, WOOD_DK)
    c.box(28, top + 5, x1 - 2, base - 7, WOOD, WOOD_DK)
    c.rect(24, top + 13, 25, top + 15, BRASS)
    c.rect(29, top + 13, 30, top + 15, BRASS)
    c.rect(x0 + 1, base - 4, x0 + 3, base - 1, WOOD_DK)
    c.rect(x1 - 3, base - 4, x1 - 1, base - 1, WOOD_DK)


# --- the room ---------------------------------------------------------------------------------
def pictures(c):
    # a pendant lamp over the table, a landscape and a small portrait either side of it
    c.box(140, 22, 168, 42, FRAME, FRAME_DK)                  # landscape (240 px module: right of the balcony strip)
    import wall_art3d                                          # the furniture library's landscape in the frame (one drawing per thing)
    wall_art3d.landscape(c, 143, 25, 165, 39, seed=7)
    c.line(154, 16, 140, 22, FRAME_DK); c.line(154, 16, 168, 22, FRAME_DK)
    # the family on their wedding day (round 17: a scratched-out blank read as nothing)
    import furn as F
    F.photo(c, 208, 26, 220, 42, [(hexc('e0c0a0'), hexc('6a4a2a'), hexc('f4f0e4'), 10),
                                  (hexc('d8b89a'), hexc('3a2a1e'), hexc('2a2a30'), 11)],
            bg=hexc('c9c2b1'), ground=hexc('a8a090'), frame=FRAME)
    c.line(209, 24, 214, 19, FRAME_DK); c.line(219, 24, 214, 19, FRAME_DK)
    # the pendant lamp: a cord from the ceiling, a fabric shade — the shared shaded pendant (furn.pendant), a cream shade on a long flex
    F.pendant(c, 185, 42, 'cream')


CHAIR_PAL = {'wood': hexc('6a4630'), 'seat': hexc('7e5638')}


def back_chairs(c):
    # two ladder-backs tucked in behind the table, their backs to us (round 21c: real 3D chairs,
    # not flat cut-outs); the one on the right pushed back and turned, as if someone got up fast
    import chair3d as C3
    C3.draw_model(c, 143, 104, C3.dining_chair('ladder'), 180, CHAIR_PAL, srad=10)
    C3.draw_model(c, 190, 102, C3.dining_chair('ladder'), 150, CHAIR_PAL, srad=10)


def table(c):
    # pulled forward to the lane (base 114); we look down onto the cloth-covered top (86..95), the
    # cloth hangs over the front edge; a meal left half-eaten (nodes: either end of the top)
    import furn as F
    import props3d as PR
    x0, x1, top, base = 118, 208, 86, 114                         # (90 px wide: it was 96 - the 240 px module)
    F.table_front(c, x0, x1, top, base, (WOOD, WOOD_LT, WOOD_DK, WOOD_OUT), depth=9, cloth=CLOTH, cloth_dk=CLOTH_DK, hem=104)
    wine = hexc('7a1f2c')
    # the meal: three places, the tureen, a candle burnt down, the wine gone over the edge
    PR.plate_down(c, 131, 91, 6.0, band=PLATE_BLUE, food=True, cutlery='laid')
    PR.tureen(c, 148, 90)
    PR.candlestick(c, 164, 91, h=3)
    PR.spill(c, 180, 92, 7.0, 1.8, wine)
    c.vline(182, 94, 101, wine); c.vline(183, 94, 98, shade(wine, 0.7)); c.put(182, 102, shade(wine, 1.2))
    PR.glass_lying(c, 178, 91, wine=wine)
    PR.wine_glass(c, 170, 90, wine=wine)
    PR.plate_down(c, 198, 91, 6.0, band=PLATE_BLUE, food=True, cutlery='laid')


def dresser(c):
    # a Welsh dresser in the right corner: plate rack over drawers + a cupboard (nodes: the upper
    # drawers, the cupboard below)
    x0, x1, base = 274, 310, 100
    c.shadow(292, base, 20, 2, 100)
    # the rack
    c.box(x0 + 2, 14, x1 - 2, 56, WOOD, WOOD_OUT)
    c.rect(x0, 12, x1, 14, WOOD_LT)
    c.hline(x0, x1, 12, shade(WOOD_LT, 1.1))
    # (2px stiles: the set-back samples 2px in for its side face — round 17: at 1px it picked up the
    # plates and the dark back, white dashes down the side)
    c.rect(x0 + 5, 16, x1 - 5, 55, hexc('2a1c13'))
    for sy in (29, 42, 55):
        c.rect(x0 + 5, sy, x1 - 5, sy + 1, WOOD_LT)
    # plates standing on edge along the rack (round, the library's own: props3d.plate_up), a gap where one is gone, and mugs on the lowest shelf
    import props3d
    for i, px in enumerate((x0 + 10, x0 + 19, x0 + 28)):
        if i != 1:
            props3d.plate_up(c, px, 28, 9, china=PLATE, rim=hexc('3a5a98'))
        props3d.plate_up(c, px - (1 if i == 0 else 0), 41, 9, china=PLATE, rim=hexc('8a5a4a') if i % 2 == 0 else hexc('3a5a98'), pattern='dots')
    for i, px in enumerate((x0 + 10, x0 + 18, x0 + 26)):
        props3d.mug(c, px, 55, 2.4, 5, (PLATE, hexc('8a5a4a'), PLATE_BLUE)[i])
    # the counter, two drawers, the cupboard
    c.rect(x0 - 1, 57, x1 + 1, 59, WOOD_LT)
    c.hline(x0 - 1, x1 + 1, 57, shade(WOOD_LT, 1.1))
    c.box(x0, 60, x1, base - 1, WOOD, WOOD_OUT)
    c.box(x0 + 2, 62, 291, 69, WOOD, WOOD_DK)
    PX.opens('anchor_right_upperdrawers', x0 + 2, 62, 291, 69)
    c.box(293, 62, x1 - 2, 69, WOOD, WOOD_DK)
    c.rect(282, 65, 285, 65, BRASS)
    c.rect(299, 65, 302, 65, BRASS)
    # the right-hand drawer stands open: we look down into it (its floor in shade, folded napkins), its front hangs a little lower and nearer
    c.rect(294, 62, x1 - 3, 65, shade(WOOD_DK, 0.55)); c.hline(294, x1 - 3, 62, shade(WOOD_DK, 0.36))
    c.vline(294, 62, 65, shade(WOOD, 0.8)); c.vline(x1 - 3, 62, 65, shade(WOOD, 0.62))
    for (nx, col) in ((296, 'd8d2c2'), (301, 'c4a49a')):
        c.rect(nx, 63, nx + 3, 65, hexc(col)); c.hline(nx, nx + 3, 63, shade(hexc(col), 1.14)); c.vline(nx + 3, 64, 65, shade(hexc(col), 0.78))
    c.rect(292, 66, x1 - 1, 72, WOOD); c.hline(292, x1 - 1, 66, shade(WOOD_LT, 1.12)); c.vline(292, 67, 72, WOOD_LT); c.vline(x1 - 1, 67, 72, WOOD_DK); c.hline(292, x1 - 1, 72, WOOD_DK)
    c.hline(293, x1 - 2, 73, shade(WOOD, 0.5))                             # its shade on the door below
    c.rect(299, 69, 302, 69, BRASS); c.hline(299, 302, 70, shade(BRASS, 0.6))
    c.box(x0 + 2, 71, 291, base - 3, WOOD, WOOD_DK)
    c.box(293, 71, x1 - 2, base - 3, WOOD, WOOD_DK)
    PX.opens('anchor_right_lowerdrawers', 293, 74, x1 - 2, base - 3)               # (from under the open drawer)
    c.hline(x0 + 3, 290, 72, WOOD_LT)
    c.hline(294, x1 - 3, 72, WOOD_LT)
    c.rect(289, 82, 289, 85, BRASS)
    c.rect(295, 82, 295, 85, BRASS)
    c.rect(x0 + 1, base - 2, x1 - 1, base - 1, WOOD_DK)


def strip(c):
    # (240 px module, docs/MODULE_WIDTH.md: the balcony strip is design x 44..136 now, so its pieces stand 40 px right of where they were drawn)
    import furn as F
    import furn_embed as FE
    import props3d as PR
    sh = PX.setback(c, lambda l: F.moved(l, sideboard, 40, 0), depth=4, top=70, x_range=(47, 87), rake=1.0, plain_side=True)     # with depth (owner round 14)
    tf = PX.TopFace(70, sh, rake=1.0)                                                                   # on it: a pair of candlesticks, a bowl of fruit gone over
    y = tf.row(0.5)
    FE.lay(c, 'fruit_bowl', 'rotten', tf.x_at(46, y), y, floor=False)                              # (all of it left of the window box, design x 72)
    for x in (60, 67):
        PR.candlestick(c, tf.x_at(x, y), y, h=5)
    PR.plate_stack(c, tf.x_at(80, y), y, 5, 2, hexc('e6dfcf'))
    FE.lay(c, 'radiator', 'iron', 94, 105, floor=False)


def build(c=None):
    c = c or Canvas(seed=SEED)
    wall(c)
    decay(c)
    floor(c)
    pictures(c)
    import furn as F
    F.moved(c, back_chairs, 21, 0)                      # the table and its chairs stand right of the balcony strip (the pulled-out chair and the trolley went with the 80 px)
    F.moved(c, table, 21, 0)
    # the dresser with depth (owner round 14)
    from pixlib import setback
    setback(c, lambda l: F.moved(l, dresser, -38, 0), depth=4, top=12, x_range=(232, 274), rake=1.0, plain_side=True)
    return c


def bare(c):
    wall(c)
    decay(c)


ANCHORS = [('anchor_table_left', 149, 90, ''), ('anchor_table_right', 207, 90, ''),
           ('anchor_right_upperdrawers', 246, 65, 'bp'),
           ('anchor_right_lowerdrawers', 262, 85, 'bp'), ('anchor_dining_sideboard', 60, 80, 'bp s')]


if __name__ == '__main__':
    finish_module('dining_room', 'dining_room', SEED, bare, floor, build, ANCHORS, strip_fn=strip, window='L')

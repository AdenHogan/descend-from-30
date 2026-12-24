"""Kitchen module — 320 x 144 native pixel art, in the living room's style.

Run:  python3 tools/art/kitchen.py
Out:  assets/rooms/kitchen.png  (+ docs/art_reference/modules/kitchen_x4.png preview)

Layout (left -> right): an old rounded fridge (node: its door), a counter run along the back wall
with wall cupboards above (nodes: a wall cupboard, the cupboard under the counter), the cooker with a
pot on the hob (node: the oven), the sink with the cupboard under it (nodes: the sink, the cupboard),
and a pedal bin out on the floor by the walking lane (node). Everything but the bin stands against
the back wall — the step-up plane. The runtime window boxes stay bare wall (nothing taller than the
counter top inside them). The lino repeats every 32px so the floor carries on past the module edge
at a doorway (scripts/module_walls.gd FLOOR_STRIP).
"""
import pixlib as PX
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import persp
from pixlib import Canvas, hexc, shade, W, H, finish_module


# --- palette (greasy, sun-faded, 1970s) --------------------------------------------------------
PAINT = hexc('a39a6b')         # tired yellow-olive paint
PAINT_TOP = hexc('8a8259')
CROWN = hexc('6d6647')
CROWN_HI = hexc('857d58')
TILE = hexc('c8c1a8')          # splashback tiles
TILE_DK = hexc('b1aa92')
GROUT = hexc('8f8873')
KICK = hexc('3b3027')
SEAM = hexc('2a1f19')

LINO_A = hexc('9aa08a')        # sage / cream checker lino
LINO_B = hexc('c2bd9f')
LINO_LINE = hexc('7c806c')
OUT = hexc('2a1c17')

CAB = hexc('6f7f73')           # painted cabinets, chipped
CAB_DK = hexc('5b695e')
CAB_LT = hexc('829184')
CAB_OUT = hexc('2e2c27')
CAB_IN = hexc('2c2620')
CHIP = hexc('8b6a4c')
WORKTOP = hexc('8f8a7c')
WORKTOP_LT = hexc('a6a193')
WORKTOP_EDGE = hexc('5e5a50')
HANDLE = hexc('b7b3a6')

CHROME = hexc('a9aeb0')

OVEN = hexc('dcd5bf')
OVEN_DK = hexc('b8b19b')
OVEN_GLASS = hexc('2f2a26')
HOB = hexc('2e2c29')
POT = hexc('7a6f63')

STEEL = hexc('9aa1a3')
WATER = hexc('5f6b62')

GREASE = hexc('5b4a2e', 70)
DAMP = hexc('5e5a3c', 60)
BLOOD = hexc('4a1d1b', 150)


def wall(c):
    c.rect(0, 0, W - 1, 93, PAINT)
    c.rect(0, 6, W - 1, 8, PAINT_TOP)
    c.dither(0, 9, W - 1, 13, PAINT_TOP, 0.5)
    c.rect(0, 0, W - 1, 4, CROWN)
    c.hline(0, W - 1, 4, CROWN_HI)
    c.hline(0, W - 1, 5, shade(CROWN, 0.8))
    # a tiled splashback band behind the counter (part of the wall — it runs behind everything)
    c.rect(0, 50, W - 1, 69, TILE)
    for y in range(50, 70, 7):
        c.hline(0, W - 1, y, GROUT)
    for row, y in enumerate(range(50, 70, 7)):
        off = 0 if row % 2 == 0 else 8
        for x in range(off, W, 16):
            c.vline(x, y, min(y + 6, 69), GROUT)
    c.hline(0, W - 1, 70, GROUT)
    # kick board + seam
    c.rect(0, 94, W - 1, 99, KICK)
    c.hline(0, W - 1, 99, SEAM)


def decay(c):
    import furn as F
    F.ceiling_damp(c, 128, 172, 11, DAMP, seed=64)                            # damp from the flat above
    c.put(100, 60, TILE_DK); c.line(100, 60, 104, 66, GROUT)   # a cracked tile


@persp
def floor(c):
    # checker lino: 16px tiles, rows growing toward the viewer; the pattern repeats every 32px.
    rows = [100, 104, 109, 115, 122, 130, 139, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for x in range(0, W, 16):
            col = LINO_A if ((x // 16) + r) % 2 == 0 else LINO_B
            c.rect(x, y0, x + 15, y1, col)
            c.vline(x, y0, y1, LINO_LINE)
        c.hline(0, W - 1, y0, LINO_LINE)
    c.hline(0, W - 1, 100, shade(LINO_A, 0.6))
    c.hline(0, W - 1, 101, shade(LINO_A, 0.8))
    # scuffs + a worn path along the lane (horizontal only — keeps the 32px repeat)
    for y in range(124, 134):
        for x in range(W):
            if (x + 3 * y) % 4 == 0:
                c.put(x, y, shade(c.px[x, y], 0.92))


def fridge(c):
    """The library's own round-shouldered fridge (one drawing per thing), left of the counter; somebody's hand slid down its door."""
    import furn_embed as FE
    import props3d as P3
    x, foot = 46, 105
    FE.lay(c, 'fridge_tall', 'cream', x, foot)
    PX.opens('anchor_centre_fridge', x + 2, foot - 51, x + 30, foot - 8)
    P3.hand_print(c, x + 2, foot - 30, BLOOD, drag=11, seed=3)


def counter(c):
    # the counter run along the back wall: x 48..262, worktop at 69..72 (below the window boxes)
    x0, x1 = 94, 270                                          # 240 px module (docs/MODULE_WIDTH.md): the run starts right of the fridge
    c.shadow(178, 100, 84, 2, 90)
    # base cabinets
    c.box(x0, 73, x1, 98, CAB, CAB_OUT)
    for dx0 in range(x0 + 2, x1 - 20, 22):
        if 140 <= dx0 <= 176:                               # the cooker sits here
            continue
        import props3d
        if dx0 == 228:
            # one door hanging open (the centre cupboard node): the dark inside + a tin
            props3d.cupboard(c, 228, 75, 247, 93, CAB_IN, hexc('8a6a4a'), shelves=1, seed=6)
            props3d.door_ajar(c, 228, 75, 93, 7, -1, CAB, CAB_LT, CAB_DK, drop=(1, 2))
            continue
        props3d.door_slab(c, dx0, 75, dx0 + 19, 96, CAB, CAB_LT, CAB_DK)
        c.rect(dx0 + 16, 83, dx0 + 16, 88, HANDLE)
        c.put(dx0 + 17, 83, shade(HANDLE, 0.5)); c.put(dx0 + 15, 83, shade(HANDLE, 1.4))
    # chips in the paint
    for (px, py) in ((60, 90), (88, 78), (140, 92), (236, 80)):
        c.put(px, py, CHIP); c.put(px + 1, py, CHIP)
    # worktop
    c.rect(x0 - 2, 69, x1 + 2, 72, WORKTOP)
    c.hline(x0 - 2, x1 + 2, 69, WORKTOP_LT)
    c.hline(x0 - 2, x1 + 2, 72, WORKTOP_EDGE)
    c.rect(x0, 94, x1, 98, KICK)
    c.hline(x0, x1, 94, shade(KICK, 1.3))


def wall_cupboards(c):
    # between the two window boxes (x 98..222), above the splashback
    x0, x1, top, bot = 94, 202, 16, 48                         # left of the R window box (204..248)
    c.box(x0, top, x1, bot, CAB, CAB_OUT)
    c.hline(x0, x1, bot, shade(CAB, 0.7))
    doors = [(x0 + 2, x0 + 36), (x0 + 38, x0 + 72), (x0 + 74, x1 - 2)]
    for i, (a, b) in enumerate(doors):
        if i == 2:
            # the right-hand door hangs open (the left cupboard node: it moved here when the room got 80 px narrower, so the table could stand under the others): shelves, a jar, a box of cereal
            import props3d
            props3d.cupboard(c, a, top + 2, b, bot - 2, CAB_IN, hexc('8a6a4a'), shelves=1, seed=8)
            props3d.door_ajar(c, a, top + 2, bot - 2, 6, -1, CAB, CAB_LT, CAB_DK, drop=(1, 2))
        else:
            import props3d
            props3d.door_slab(c, a, top + 2, b, bot - 2, CAB, CAB_LT, CAB_DK)
            c.rect(a + 3, bot - 8, a + 3, bot - 5, HANDLE)
            c.put(a + 4, bot - 8, shade(HANDLE, 0.5)); c.put(a + 2, bot - 8, shade(HANDLE, 1.4))
    c.put(140, 30, CHIP); c.put(141, 30, CHIP)


def cooker(c):
    # an enamel cooker in the counter run (x 152..188), a pot on the hob, grease above
    x0, x1 = 152, 188
    c.box(x0, 70, x1, 98, OVEN, OUT)
    c.rect(x0, 69, x1, 72, OUT)                                  # hob: its own front edge, right across the run's (the worktop's lit line used to run through it)
    c.rect(x0 + 1, 69, x1 - 1, 72, HOB)
    c.hline(x0 + 1, x1 - 1, 69, hexc('5a5650'))
    c.rect(x0 + 3, 74, x1 - 3, 76, OVEN_DK)                      # knob panel
    for kx in range(x0 + 6, x1 - 4, 6):
        c.put(kx, 75, OUT)
    c.box(x0 + 4, 79, x1 - 4, 94, OVEN, OVEN_DK)                 # oven door (the node)
    PX.opens('anchor_centre_oven', x0 + 4, 79, x1 - 4, 94)
    c.rect(x0 + 8, 82, x1 - 8, 89, OVEN_GLASS)
    c.hline(x0 + 8, x1 - 8, 82, hexc('4a423c'))
    c.rect(x0 + 8, 80, x1 - 8, 80, CHROME)                        # handle


def grease(c):
    from pixlib import wall_mark
    with wall_mark(c):                                           # a mark, not decor: it runs up behind the cupboards
        for i in range(5):                                       # grease up the tiles over the hob
            c.ellipse(170 + (i % 2) * 3, 58 - i * 4, 7 - i, 3, GREASE)


def on_the_run(c, shift):
    """What is let INTO the worktop and what stands ON it, once the run has come forward (round 59: drawn with the body, the sink was a steel strip along the front edge, the pot was cut in
    two at it): the hob's rings and the pot on one of them, the basin of dirty water under a dripping tap, the drainer with a stack of plates."""
    import props3d as P3
    from pixlib import TopFace, TOP_RAKE
    tf = TopFace(69, shift, rake=TOP_RAKE)
    for (hx, t) in ((150, 0.24), (150, 0.74), (170, 0.74), (170, 0.24)):
        P3.hob_ring(c, tf, hx, t, 4)
    y = tf.row(0.20)
    P3.saucepan(c, tf.x_at(168, y), y, 6.0, 8, POT, handle=-1)
    P3.basin(c, tf, 183, 201, 0.12, 0.90, STEEL, WATER)
    P3.drainer(c, tf, 202, 214, 0.12, 0.90, STEEL)
    back = tf.row(0.95)
    tip = P3.mixer_tap(c, tf.x_at(189, back), back, 9, 5, STEEL)                                    # (left of the R window box, x 204)
    PX.anim(tip[0], tip[1] + 1, 'drip', fall=tf.row(0.42) - tip[1] - 1, color='b8ccd4')            # still dripping into the dirty water
    y = tf.row(0.34)
    P3.plate_stack(c, tf.x_at(208, y), y, 5, 4)                                                    # (under the window box's sill, row 66)
    tin_box(c, tf)


def sink(c):
    # the cupboard under the sink: doors, one ajar with a bucket inside (the sink cupboard node). The basin itself: on_the_run
    import props3d

    def under(cc, x0, x1, base):
        props3d.sink_trap(cc, x0 + 1, 76, base - 3)
        props3d.bucket_small(cc, x0 + 7.5, base, h=8, r=4.0, col=hexc('4f6f8a'))
    props3d.cupboard(c, 208, 75, 220, 93, CAB_IN, hexc('8a6a4a'), shelves=0, floor=under)
    props3d.door_slab(c, 196, 75, 207, 93, CAB, CAB_LT, CAB_DK)
    c.vline(205, 83, 88, HANDLE); c.put(206, 83, shade(HANDLE, 0.5))


def counter_end(c):
    # right of the counter, on the wall (the 240 px module has no room for the tea towel any more): a calendar, pages curling, right of the R window box
    import furn as F
    F.calendar(c, 251, 26)             # (owner round 17) every flat's calendar stops on the same day


def bin_bags(c):
    import furn as F
    # rubbish at the end of the counter, against the wall (the trash node): two tied black bin bags,
    # one split with rubbish spilling onto the lino
    F.bin_bag(c, 256, 100, 20, 24, seed=3)
    F.bin_bag(c, 267, 100, 14, 16, split=True, seed=7)
    import props3d
    props3d.kitchen_scraps(c, 246, 103)
    props3d.plate_broken(c, 188, 102)                                       # a plate dropped at the foot of the counter


def table(c):
    # the kitchen table pulled out toward the lane, a chair on its far side, a checked oilcloth, the teapot, a mug and a tin: the library's own (node: its top)
    import furn_embed as FE
    FE.lay(c, 'table_kitchen', 'cloth', 98, 121)


def tin_box(c, tf):
    # a row of tins on the worktop at the end of the counter (node: the tins) — right of the R window box (x 248). The cardboard box they stood in on the floor went when the room lost 80 px.
    import furn as F
    y = tf.row(0.20)
    for i, col in enumerate((hexc('b0453a'), hexc('c9b86a'), hexc('6a8a5a'))):
        F.tin(c, tf.x_at(255 + i * 7, y), y, 3, 6 if i != 1 else 5, hexc('b4b8b4'), label=col, handle=False)


def _run(c):
    counter(c)
    shifted_x(c, cooker, -10)                                  # the sink's tap must stay left of the R window box (x 204): cooker + sink moved 10 px left
    shifted_x(c, sink, -10)


def build(c=None):
    # WITH DEPTH (owner round 14 — set-back pieces "look so flat against the back wall"): the fridge,
    # the counter run (its worktop now reads as a worktop), the wall cupboards; the box of tins and
    # the bin bags come forward with the counter so they still stand in front of it.
    from pixlib import setback
    c = c or Canvas(seed=33)
    wall(c)
    decay(c)
    grease(c)
    floor(c)
    fridge(c)
    on_the_run(c, setback(c, _run, depth=7, top=69, x_range=(92, 272), plain_side=True))
    setback(c, wall_cupboards, depth=4, top=16, plain_side=True)
    counter_end(c)
    setback(c, bin_bags, depth=0, forward=7)          # soft sacks: brought forward, never extruded
    PX.settled(c)                                     # (the oven's door drops behind the table's cloth)
    table(c)
    import furn as F
    F.tube_light(c, 160)                  # a fluorescent batten above the wall cupboards
    return c


def shifted_x(c, fn, dx):
    from PIL import Image
    lyr = Canvas(bg=(0, 0, 0, 0), seed=11)
    from pixlib import push_light_offset, pop_light_offset
    push_light_offset(dx, 0)
    try:
        fn(lyr)
    finally:
        pop_light_offset()
    moved = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    moved.paste(lyr.img, (dx, 0), lyr.img)
    c.img.alpha_composite(moved)
    c.px = c.img.load()


def bare(c):
    wall(c)
    decay(c)


ANCHORS = [('anchor_centre_fridge', 60, 70, 'bp'), ('anchor_right_trashcan', 261, 88, 'bp'),
           ('anchor_left_cupboard', 184, 40, 'bp'), ('anchor_centre_cupboard', 237, 88, 'bp'),
           ('anchor_centre_oven', 160, 86, 'bp'), ('anchor_right_sink', 194, 70, 'bp'),
           ('anchor_right_sinkcupboard', 204, 90, 'bp'),
           ('anchor_kitchen_table', 128, 95, ''), ('anchor_kitchen_teapot', 112, 91, ''),
           ('anchor_kitchen_tins', 261, 71, 'bp')]


if __name__ == '__main__':
    finish_module('kitchen', 'kitchen', 33, bare, floor, build, ANCHORS, window='R')

"""Bedroom module — 320 x 144 native pixel art, in the living room's style.

Run:  python3 tools/art/bedroom.py
Out:  assets/rooms/bedroom.png  (+ docs/art_reference/modules/bedroom_x4.png preview)

Layout (left -> right): a dressing table with a mirror against the wall (node: its top), a bedside
table with a squat lamp (node: its drawer), the bed lengthwise along the wall with the pillow at the
left (nodes: the pillow, a box pushed under the bed), clothes on the floor, and a wardrobe on the
right with one door ajar (nodes: its top shelf, its bottom drawer). The dressing table, bedside and
wardrobe stand against the back wall (the step-up plane); the bed comes forward to the walking lane.
The runtime window boxes stay bare wallpaper. The carpet repeats every 32px so the floor carries on
past the module edge at a doorway (scripts/module_walls.gd FLOOR_STRIP).
"""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
import pixlib as PX
from pixlib import persp
from pixlib import Canvas, hexc, shade, W, H, finish_module
import props3d as PR


# --- palette (dusty, faded, lived-in) -------------------------------------------------------
WALL = hexc('5f6a78')          # faded blue-grey paper
WALL_DK = hexc('56606d')
WALL_SPRIG = hexc('6c7786')
WALL_SPRIG2 = hexc('7b7066')   # tiny rust flower
WALL_TOP = hexc('515b67')
CROWN = hexc('464c55')
CROWN_HI = hexc('5b626c')
PICRAIL = hexc('6a5446')
PICRAIL_HI = hexc('7e6655')
SKIRT = hexc('3c2d24')
SKIRT_HI = hexc('54423a')
SEAM = hexc('2a1f19')

CARPET = hexc('7b5f63')        # dusty mauve carpet
CARPET_DK = hexc('6c5257')
CARPET_LT = hexc('886b6e')
CARPET_WORN = hexc('92797a')

WOOD = hexc('5d3f2c')
WOOD_LT = hexc('71503a')
WOOD_OUT = hexc('2b1c13')
BRASS = hexc('b09456')

SHEET = hexc('c9c2b1')
BED_WOOD = hexc('4f3526')
BED_WOOD_LT = hexc('66462f')


WARD = hexc('6a4a33')
WARD_DK = hexc('533826')
WARD_LT = hexc('7e5a3f')
WARD_IN = hexc('2c211b')

CLOTH = [hexc('8a4a42'), hexc('4e5d70'), hexc('c1b69c'), hexc('5f6b4e'), hexc('7d6a8a')]
BOX = hexc('9a7a4e')
FRAME = hexc('6b4a2c')
FRAME_DK = hexc('3b2718')
DAMP = hexc('4f5a52', 60)


def wall(c):
    c.rect(0, 0, W - 1, 93, WALL)
    # sprig wallpaper: a small repeating motif on a 16px grid, staggered rows
    for y in range(22, 92, 10):
        off = 0 if (y // 10) % 2 == 0 else 8
        for x in range(off + 4, W, 16):
            c.put(x, y, WALL_SPRIG)
            c.put(x - 1, y + 1, WALL_SPRIG)
            c.put(x + 1, y + 1, WALL_SPRIG)
            c.put(x, y + 2, WALL_SPRIG2)
    for x in range(0, W, 32):                   # faint paper seams
        c.vline(x + 15, 18, 92, WALL_DK)
    c.rect(0, 6, W - 1, 8, WALL_TOP)
    c.dither(0, 9, W - 1, 13, WALL_TOP, 0.5)
    c.rect(0, 0, W - 1, 4, CROWN)
    c.hline(0, W - 1, 4, CROWN_HI)
    c.hline(0, W - 1, 5, shade(CROWN, 0.8))
    # picture rail
    c.rect(0, 16, W - 1, 17, PICRAIL)
    c.hline(0, W - 1, 16, PICRAIL_HI)
    # skirting + seam
    c.rect(0, 94, W - 1, 99, SKIRT)
    c.hline(0, W - 1, 94, SKIRT_HI)
    c.hline(0, W - 1, 99, SEAM)


def decay(c):
    # damp come through from the ceiling, top right (on the wall itself, so it may lie under the R window box)
    import furn as F
    F.ceiling_damp(c, 224, 272, 13, DAMP, seed=62, runs=2)
    # wallpaper peeling by the door edge: the bare plaster where it came away, the flap curling down
    c.poly([(1, 38), (9, 36), (8, 52), (1, 56)], hexc('b9ae98'))
    c.poly([(8, 36), (13, 41), (12, 50), (9, 47)], shade(WALL, 1.12))
    c.line(8, 36, 12, 50, shade(WALL, 0.72))
    c.line(1, 56, 8, 52, WALL_DK)
    # scuffs along the skirting
    for x in (60, 131, 198):
        c.hline(x, x + 5, 92, shade(WALL, 0.85))


@persp
def floor(c):
    # dusty carpet: flat, a soft darkening under the skirting, a worn path. Every texture element
    # repeats every 32px (x) so the floor tiles on seamlessly past the module edge at a doorway.
    c.rect(0, 100, W - 1, H - 1, CARPET)
    c.hline(0, W - 1, 100, shade(CARPET, 0.72))
    c.hline(0, W - 1, 101, shade(CARPET, 0.84))
    for y in range(103, H):
        for x in range(W):
            k = (x * 7 + y * 13) % 32          # 32-periodic speckle
            if k == 3 or k == 19:
                c.put(x, y, CARPET_DK)
            elif k == 11:
                c.put(x, y, CARPET_LT)
    # the worn walking path (horizontal band — no x variation, so it tiles)
    for y in range(124, 136):
        for x in range(W):
            if (x + 2 * y) % 4 == 0:
                c.put(x, y, CARPET_WORN)


def picture(c):
    # a small framed photo hanging a little askew above the bed (between the window boxes)
    import furn as F
    F.photo(c, 130, 38, 148, 52, [(hexc('d8b89a'), hexc('4a3424'), hexc('5a7aa0'), 10),
                                   (hexc('e0c0a0'), hexc('a8783a'), hexc('b0453a'), 9),
                                   (hexc('e0c0a0'), hexc('6a4a2a'), hexc('d9c24a'), 5)],
            bg=hexc('b8d0dc'), ground=hexc('c9b48a'), frame=FRAME)            # a family at the seaside
    c.line(139, 30, 128, 36, FRAME_DK)                  # the string
    c.line(139, 30, 150, 36, FRAME_DK)
    # where a second picture used to hang — taken when they left: the unfaded paper, a line of dust
    # round it, its nail and a broken end of string (round 18: a bare pale box read as nothing)
    c.rect(168, 38, 184, 52, shade(WALL, 1.1))
    for (x0_, y0_, x1_, y1_) in ((168, 38, 184, 38), (168, 52, 184, 52), (168, 38, 168, 52), (184, 38, 184, 52)):
        c.line(x0_, y0_, x1_, y1_, shade(WALL, 0.9))
    c.put(176, 32, FRAME_DK); c.put(176, 33, shade(FRAME_DK, 1.4))             # its nail
    c.line(176, 33, 173, 37, FRAME_DK)                                        # the snapped string


def wall_mirror(c):
    """The bedroom's mirror, on the wall on its own (the 240 px module has no room for a dressing table: docs/MODULE_WIDTH.md): a moulded frame, glass that dims toward its foot, a crack across it."""
    c.box(12, 30, 40, 63, WOOD, WOOD_OUT)
    c.hline(13, 39, 31, WOOD_LT); c.vline(13, 31, 62, shade(WOOD, 1.14)); c.hline(13, 39, 62, shade(WOOD, 0.72)); c.vline(39, 32, 62, shade(WOOD, 0.78))
    PR.wall_glass(c, 14, 32, 38, 61, crack=True)


def bedside(c):
    # against the wall by the head of the bed: the furniture library's own nightstand, table lamp and glass (one drawing per thing, round 59: this one was a box with a trapezium on it)
    import furn_embed as FE
    FE.lay(c, 'nightstand_wood', 'dark', 50, 105, opens='anchor_bedside')
    FE.lay(c, 'lamp_table', 'cream_walnut', 52, 81, floor=False)
    FE.lay(c, 'glass_water', 'half', 67, 82, floor=False)


def bed(c):
    import furn as F
    # lengthwise along the wall, coming forward to the walking lane (legs on 114 like the sofa), drawn
    # in perspective (owner round 16): the headboard and footboard run back to the wall, the mattress
    # top narrows toward it, the covers drape over the front edge. Dressed like the library's beds (tools/art/bedding.py): a dented pillow, the sheet turned down, creases, a knitted throw - and a
    # dark stain soaking into it by the pillow
    import bedding as BD
    import furn_beds as FB
    F.persp_bed(c, 78, 190, 114, head='left', head_top=68, foot_top=80, board=(BED_WOOD, BED_WOOD_LT, WOOD_OUT),
                bedding=BD.dress(dict(FB.WOOD_COVERS['sage'], seed=6, stain=True)))
    # a storage box half pulled out from under it (the underbed node)
    PX.swap(c, 'anchor_floor_underbed', lambda l, t: PR.under_bed_box(l, 114, 136, 114, BOX, opened=t))


def floor_clutter(c):
    # clothes dropped at the foot of the bed and a pair of slippers, clear of where the character steps up to the mirror and the wardrobe
    import furn_embed as FE
    FE.lay(c, 'slippers', 'tan', 224, 113)
    FE.lay(c, 'clothes_pile', 'blue_red', 162, 121)


def wardrobe(c):
    # tall, right of the R window box (x > 270); one door ajar showing a shelf + hanging clothes
    x0, x1, top, base = 272, 306, 28, 100
    c.shadow(295, base, 22, 2, 100)
    c.rect(x0 - 1, top, x1 + 1, top + 3, WARD_DK)          # cornice
    c.hline(x0 - 1, x1 + 1, top, WARD_LT)
    c.box(x0, top + 4, x1, base - 1, WARD, WOOD_OUT)
    mid = (x0 + x1) // 2
    # left door, closed
    c.box(x0 + 2, top + 6, mid - 1, base - 16, WARD, WARD_DK)
    c.box(x0 + 5, top + 10, mid - 4, base - 20, WARD, WARD_DK)
    c.rect(mid - 4, (top + base) // 2 - 4, mid - 3, (top + base) // 2 - 1, BRASS)
    PX.opens('anchor_wall_right_upper', x0 + 2, top + 6, mid - 1, base - 16)
    # right door AJAR: the dark interior, a top shelf with a hatbox (node), clothes hanging
    c.rect(mid, top + 6, x1 - 2, base - 16, WARD_IN)
    c.hline(mid, x1 - 2, top + 16, WARD_LT)                # the shelf
    hb = hexc('9c8474')                                                          # a hat box: a round drum, its lid's lip, a cord
    for i in range(11):
        k = (0.74, 1.0, 1.16, 1.2, 1.12, 1.02, 0.94, 0.86, 0.76, 0.66, 0.54)[i]
        c.vline(mid + 3 + i, top + 11, top + 15, shade(hb, k)); c.vline(mid + 3 + i, top + 9, top + 10, shade(hexc('b49a86'), k))
        c.put(mid + 3 + i, top + 11, shade(hb, k * 0.7))
    c.vline(mid + 8, top + 9, top + 15, hexc('6a3a3e'))
    rail = top + 21
    c.hline(mid + 1, x1 - 3, rail, BRASS)                  # rail
    hanging_clothes(c, mid, rail)
    # the door, swung out toward us: its lit edge, a panel seen at the same slant, the shade where it meets the hinge
    for i in range(6):
        x = x1 - 1 + i
        ya, yb = top + 6 + i * 2 // 5, base - 16 - i // 5
        c.vline(x, ya, yb, shade(WARD_LT, (0.72, 0.92, 1.0, 1.0, 0.96, 1.16)[i]))
        c.put(x, ya, WARD_DK); c.put(x, yb, WARD_DK)
        if 1 <= i <= 4:
            for (pa, pb) in ((ya + 4, (ya + yb) // 2 - 3), ((ya + yb) // 2 + 2, yb - 4)):
                c.vline(x, pa, pb, shade(WARD, 0.94 if i in (2, 3) else 0.70 if i == 1 else 1.18)); c.put(x, pa, shade(WARD, 0.66)); c.put(x, pb, shade(WARD_LT, 1.1))
    # bottom drawer (node)
    c.box(x0 + 2, base - 14, x1 - 2, base - 3, WARD, WARD_DK)
    c.hline(x0 + 3, x1 - 3, base - 13, WARD_LT)
    c.rect(mid - 2, base - 9, mid + 2, base - 9, BRASS)
    PX.opens('anchor_wall_right_lower', x0 + 2, base - 14, x1 - 2, base - 3)


def _hanger(c, cx, rail):
    # a hook over the rail + a little wooden bar under it
    c.put(cx, rail - 1, shade(BRASS, 0.7))
    c.hline(cx - 1, cx + 1, rail + 1, WOOD_LT)


def hanging_clothes(c, x, rail):
    """Three garments on hangers, drawn pixel by pixel inside the 16px-wide open wardrobe (x .. x+15):
    a long navy coat (lapels, a V of shirt collar, buttons, a pocket flap), a checked shirt (collar,
    placket + buttons, cuffs, a breast pocket) and a flared dress (straps, bodice, belt, folds)."""
    y0 = rail + 2                                   # shoulders start under the hanger bar
    # --- long coat, x+1 .. x+6 ---------------------------------------------------------------
    coat, coat_dk, coat_lt = CLOTH[1], shade(CLOTH[1], 0.72), shade(CLOTH[1], 1.12)
    cx0 = x + 1
    _hanger(c, cx0 + 2, rail)
    c.hline(cx0 + 1, cx0 + 4, y0, coat)                     # sloped shoulders
    c.rect(cx0, y0 + 1, cx0 + 5, y0 + 23, coat)
    c.vline(cx0 + 5, y0 + 1, y0 + 23, coat_dk)              # the far side in shade
    c.vline(cx0 + 1, y0 + 2, y0 + 21, coat_lt)
    c.put(cx0 + 2, y0, SHEET); c.put(cx0 + 3, y0, SHEET)    # the collar V (a shirt under it)
    c.put(cx0 + 2, y0 + 1, SHEET); c.put(cx0 + 3, y0 + 1, SHEET)
    c.put(cx0 + 2, y0 + 2, SHEET)
    for (lx, ly) in ((cx0 + 1, y0 + 1), (cx0 + 1, y0 + 2), (cx0 + 4, y0 + 1), (cx0 + 4, y0 + 2), (cx0 + 3, y0 + 3)):
        c.put(lx, ly, coat_dk)                              # lapel edges
    for by in (y0 + 6, y0 + 10, y0 + 14):
        c.put(cx0 + 3, by, shade(BRASS, 0.8))               # buttons
    c.hline(cx0, cx0 + 2, y0 + 15, coat_dk)                 # pocket flap
    c.hline(cx0, cx0 + 5, y0 + 23, coat_dk)                 # hem
    # --- checked shirt, x+7 .. x+11 ------------------------------------------------------------
    sh, sh_dk, sh_lt = CLOTH[0], shade(CLOTH[0], 0.72), shade(CLOTH[0], 1.18)
    sx0 = x + 7
    _hanger(c, sx0 + 2, rail)
    c.hline(sx0 + 1, sx0 + 3, y0, sh)
    c.rect(sx0, y0 + 1, sx0 + 4, y0 + 15, sh)
    for yy in range(y0 + 1, y0 + 16):                        # the check
        for xx in range(sx0, sx0 + 5):
            if (xx * 2 + yy) % 4 == 0:
                c.put(xx, yy, sh_dk)
    c.put(sx0 + 1, y0, sh_lt); c.put(sx0 + 3, y0, sh_lt)    # collar points
    c.put(sx0 + 2, y0, shade(sh, 0.5))                       # the neck
    c.vline(sx0 + 2, y0 + 1, y0 + 15, sh_lt)                 # placket
    for by in (y0 + 3, y0 + 7, y0 + 11):
        c.put(sx0 + 2, by, SHEET)                            # buttons
    c.put(sx0 + 3, y0 + 3, sh_dk)                            # breast pocket
    c.put(sx0, y0 + 11, sh_lt); c.put(sx0 + 4, y0 + 11, sh_lt)   # cuffs of the hanging sleeves
    c.hline(sx0, sx0 + 4, y0 + 15, sh_dk)                    # tail
    # --- dress, x+12 .. x+15 ---------------------------------------------------------------------
    dr, dr_dk, dr_lt = CLOTH[4], shade(CLOTH[4], 0.72), shade(CLOTH[4], 1.15)
    dx0 = x + 12
    _hanger(c, dx0 + 1, rail)
    c.put(dx0, y0, dr); c.put(dx0 + 2, y0, dr)               # straps
    c.rect(dx0, y0 + 1, dx0 + 3, y0 + 6, dr)                 # bodice
    c.vline(dx0 + 3, y0 + 1, y0 + 6, dr_dk)
    c.hline(dx0, dx0 + 3, y0 + 7, dr_dk)                     # belt
    c.put(dx0 + 1, y0 + 7, shade(BRASS, 0.9))
    c.rect(dx0, y0 + 8, dx0 + 3, y0 + 25, dr)                # skirt
    for fx, fy0 in ((dx0 + 1, y0 + 10), (dx0 + 3, y0 + 9)):
        c.vline(fx, fy0, y0 + 24, dr_dk)                     # folds
    c.vline(dx0 + 2, y0 + 12, y0 + 24, dr_lt)
    c.hline(dx0, dx0 + 3, y0 + 25, dr_dk)                    # hem
    # a pair of shoes on the wardrobe floor
    PR.shoes_small(c, x + 2, rail + 32)


def build(c=None):
    c = c or Canvas(seed=21)
    wall(c)
    decay(c)
    picture(c)
    import furn as F
    F.flush_light(c, 160)                 # a ceiling dome over the bed
    floor(c)
    # WITH DEPTH (owner round 14): the dressing table (its mirror stands on it), the bedside table,
    # the wardrobe (5px right of where it stood flat, so its side clears window R)
    from pixlib import setback
    setback(c, lambda l: _moved(l, wall_mirror, 184), depth=2, top=30, x_range=(196, 225), rake=1.0)
    bedside(c)
    sh = setback(c, lambda l: _moved(l, wardrobe, -36), depth=4, top=28, x_range=(236, 275), rake=1.0, plain_side=True)
    # a suitcase on the wardrobe: laid on its top once the wardrobe has come forward (drawn with it, the case was torn in two between the front edge and the back one)
    import furn_embed as FE
    import pixlib as PX
    FE.lay(c, 'suitcase', 'brown', 241, PX.TopFace(28, sh, rake=1.0).row(0.4), floor=False)
    bed(c)
    floor_clutter(c)
    return c


def _moved(c, fn, dx):
    import furn as F
    F.moved(c, fn, dx, 0)


def bare(c):
    wall(c)
    decay(c)


ANCHORS = [('anchor_wall_left', 210, 52, 'bp'), ('anchor_bedside', 63, 87, 'bp'),
           ('anchor_bed_pillow', 99, 88, ''), ('anchor_floor_underbed', 125, 116, ''),
           ('anchor_wall_right_upper', 261, 40, 'bp'), ('anchor_wall_right_lower', 253, 91, 'bp'),
           ('anchor_bedroom_clothes', 178, 116, '')]


if __name__ == '__main__':
    finish_module('bedroom', 'bedroom', 21, bare, floor, build, ANCHORS, window='L')

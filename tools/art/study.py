"""Study module — 320 x 144 native pixel art, in the living room's style.

Run:  python3 tools/art/study.py
Out:  assets/rooms/study.png (+ study_floor.png, docs preview)

Layout (left -> right): x 4..96 is where the BALCONY doors go on a balcony slot (the scene's Balcony
node draws over the art there), so it only holds a radiator and a box of files — nothing a node
needs. Then a tall bookcase against the wall (nodes: upper + lower shelves), a writing desk with a
green lamp and a pinned-up wall of notes above it (node: the desk top), its chair pulled out, a
rug, a pile of papers under the R window box, and shelving over a filing cabinet in the right
corner (node). Dark panelling below a deep green paper; parquet that repeats every 32px.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import persp, flat_piece
from pixlib import Canvas, hexc, shade, W, H, finish_module

SEED = 51

PAPER = hexc('3f5448')          # deep green paper
PAPER_DK = hexc('374a3f')
PAPER_STRIPE = hexc('465c4f')
CROWN = hexc('2f3a33')
CROWN_HI = hexc('45524a')
PANEL = hexc('4a3426')          # dark wood panelling (dado)
PANEL_DK = hexc('3a281d')
PANEL_LT = hexc('5c4231')
RAIL = hexc('604433')
RAIL_HI = hexc('77573f')
SEAM = hexc('211712')

PARQ_A = hexc('6b4a31')         # parquet
PARQ_B = hexc('624430')
PARQ_LINE = hexc('48311f')

WOOD_OUT = hexc('26180f')
NOTE = hexc('d8cfb4')
NOTE_DK = hexc('b7ad92')
CORK = hexc('9a7650')
CORK_DK = hexc('7e5e3e')
RUG = hexc('6a2f2c')
RUG_DK = hexc('55241f')
RUG_PAT = hexc('a58a5a')
DAMP = hexc('2e3b33', 70)
BLOOD = hexc('4a1d1b', 150)
BOOKS = [hexc('7a2e28'), hexc('2f4a63'), hexc('5d6b3a'), hexc('8a6a3a'), hexc('4b3a5c'),
         hexc('b8a782'), hexc('3b5550'), hexc('6b4a36'), hexc('9c4f33')]


def wall(c):
    c.rect(0, 0, W - 1, 93, PAPER)
    for x in range(0, W, 8):                          # a narrow two-tone stripe, 8px period
        c.vline(x + 5, 12, 57, PAPER_STRIPE)
    c.rect(0, 6, W - 1, 8, PAPER_DK)
    c.dither(0, 9, W - 1, 13, PAPER_DK, 0.5)
    c.rect(0, 0, W - 1, 4, CROWN)
    c.hline(0, W - 1, 4, CROWN_HI)
    c.hline(0, W - 1, 5, shade(CROWN, 0.8))
    # the dado: a moulded rail, raised panels, a deep skirting
    c.rect(0, 58, W - 1, 93, PANEL)
    c.rect(0, 58, W - 1, 60, RAIL)
    c.hline(0, W - 1, 58, RAIL_HI)
    c.hline(0, W - 1, 61, PANEL_DK)
    for x in range(0, W, 32):
        c.box(x + 4, 65, x + 27, 89, PANEL, PANEL_DK)
        c.hline(x + 5, x + 26, 66, PANEL_LT)
        c.vline(x + 5, 66, 88, PANEL_LT)
    c.rect(0, 94, W - 1, 99, PANEL_DK)
    c.hline(0, W - 1, 94, PANEL_LT)
    c.hline(0, W - 1, 99, SEAM)


def decay(c):
    # damp bleeding down the paper from the ceiling, and a gouge in the panelling
    import furn as F
    F.ceiling_damp(c, 188, 232, 12, DAMP, seed=65)
    c.line(248, 72, 256, 80, PANEL_DK)
    c.line(256, 80, 254, 86, PANEL_DK)


@persp
def floor(c):
    # parquet: 16px blocks laid in alternating directions, rows staggered; repeats every 32px
    c.rect(0, 100, W - 1, H - 1, PARQ_A)
    rows = [100, 105, 111, 118, 126, 135, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        off = 0 if r % 2 == 0 else 16
        for x in range(0, W + 32, 32):
            bx = x - off
            # a block of boards running across, then one of boards running into the room
            c.rect(bx, y0, bx + 15, y1, PARQ_A)
            for yy in range(y0 + 2, y1, 3):
                c.hline(bx, bx + 15, yy, PARQ_B)
            c.rect(bx + 16, y0, bx + 31, y1, PARQ_B)
            for xx in range(bx + 20, bx + 32, 4):
                c.vline(xx, y0, y1, PARQ_A)
            c.vline(bx, y0, y1, PARQ_LINE)
            c.vline(bx + 16, y0, y1, PARQ_LINE)
        c.hline(0, W - 1, y0, PARQ_LINE)
    c.hline(0, W - 1, 100, shade(PARQ_A, 0.5))
    c.hline(0, W - 1, 101, shade(PARQ_A, 0.72))


# --- the balcony strip (x 4..96): only things the balcony may cover ---------------------------
# --- the room ---------------------------------------------------------------------------------
def board(c):
    # a family corkboard over the desk (owner round 17: the red string read as a conspiracy board):
    # holiday photos, a child's drawing, the vet on Tuesday — and one note smeared
    import furn as F
    x0, x1, y0, y1 = 158, 212, 22, 52
    c.box(x0, y0, x1, y1, CORK, WOOD_OUT)
    c.dither(x0 + 1, y0 + 1, x1 - 1, y1 - 1, CORK_DK, 0.3, pattern='random')
    F.photo(c, 161, 25, 173, 37, [(hexc('d8b89a'), hexc('4a3424'), hexc('5a7aa0'), 7),
                                  (hexc('e0c0a0'), hexc('a8783a'), hexc('b0453a'), 6)])
    F.photo(c, 175, 26, 187, 38, [(hexc('e0c0a0'), hexc('6a4a2a'), hexc('d9c24a'), 4),
                                  (hexc('d8b89a'), hexc('4a3424'), hexc('5a7aa0'), 7)],
            bg=hexc('9ac0d8'), ground=hexc('e0cc90'))                                    # the beach
    F.pin(c, 167, 25); F.pin(c, 181, 26)
    # a child's drawing: a house, a sun, three stick people
    c.rect(161, 40, 177, 50, hexc('f4f0e4'))
    c.ellipse(174, 42, 1.5, 1.5, hexc('e8b83a'))
    c.poly([(163, 46), (166, 43), (169, 46)], hexc('b0453a')); c.rect(164, 46, 168, 49, hexc('c9a06a'))
    for sx in (171, 173, 175):
        c.put(sx, 45, hexc('2a2622')); c.vline(sx, 46, 48, hexc('2a2622'))
    F.pin(c, 169, 40, hexc('3a7ab0'))
    F.note(c, 190, 25, ['CALL', 'MUM'])
    c.line(199, 40, 207, 41, BLOOD)                                        # a note smeared: along its foot, never through the words (it closed the U of MUM and the note read MOM)
    F.sticky(c, 181, 41, 'VET')


def desk(c):
    """A pedestal desk pulled out into the room, its panelled BACK to us with the chair tucked in behind it - so its drawers are where the chair is (owner round 14). The furniture library's desk, chair and
    banker's lamp (round 59), papers, a mug; more papers slid off onto the rug."""
    import furn_study as FS
    import pixlib
    import furn_embed as FE
    import props3d as PR
    from furn_living2 import FIN_C
    x0, x1, top, base = 180, 240, 90, 117                                                       # (60 px wide: it was 72 - the 240 px wall)
    FS._chair_behind(c, 210, base - 5, 'wing', hexc('7a3a30'))
    pixlib_feet(c, x0, x1, base)
    c.shadow(210, base + 1, 34, 3, 110)
    FS._desk_body(c, x0, x1, top, base, FIN_C['walnut'], leather=hexc('2a5a3e'), drawers=False)
    FE.lay(c, 'lamp_banker', 'green', 183, top + 1, floor=False)
    FE.lay(c, 'papers_pile', 'messy', 201, top + 1, floor=False)
    pixlib.part(c, 'anchor_centre_desk', lambda l: PR.mug(l, 232, top + 1, 2.6, 6, hexc('c9c2b1')))
    # papers slid off the top, lying on the rug beside the desk (round 17: they hung down its side like a sticker)
    c.poly([(x1 + 4, base - 3), (x1 + 16, base - 4), (x1 + 19, base + 1), (x1 + 6, base + 2)], NOTE_DK)
    c.poly([(x1 + 9, base - 1), (x1 + 21, base - 1), (x1 + 23, base + 4), (x1 + 10, base + 4)], NOTE)
    c.hline(x1 + 10, x1 + 23, base + 4, shade(NOTE_DK, 0.7))
    for (ly, a, b) in ((base, 12, 19), (base + 2, 12, 17)):
        c.hline(x1 + a, x1 + b, ly, NOTE_DK)


def pixlib_feet(c, x0, x1, base):
    """The desk's feet, for the pipeline's check that nothing on the floor stands in anything else."""
    import furn as F
    F._register_feet('desk', [(x0 + 1, x0 + 15), (x1 - 15, x1 - 1)], base)


def rug(c):
    with flat_piece(c):
        _rug(c)


def _rug(c):
    # a worn oriental rug in front of the desk (floor furniture — not part of the floor strip); 240 px module: the desk and its rug stand 14 px right of where they were
    m = lambda x: int(round(178 + (x - 146) * 84.0 / 92.0))                          # the rug is 84 px wide now (it was 92)
    c.poly([(m(146), 104), (m(238), 104), (m(246), 124), (m(138), 124)], RUG)
    c.poly([(m(150), 106), (m(234), 106), (m(240), 122), (m(144), 122)], RUG_DK)
    c.poly([(m(154), 108), (m(230), 108), (m(235), 120), (m(149), 120)], RUG)
    for x in range(156, 230, 8):
        c.put(m(x), 111, RUG_PAT); c.put(m(x) + 2, 116, RUG_PAT)
    c.hline(m(148), m(236), 105, RUG_PAT)
    c.hline(m(141), m(243), 123, RUG_PAT)
    for x in range(138, 247, 2):                                            # fringe
        c.put(m(x), 125, RUG_PAT)
    import furn as F
    F.floor_stain(c, m(180), 114, 16, 3.5, hexc('3c1a17'), seed=35)            # a dark stain soaked into the rug


def strip(c):
    """The balcony strip (design x 44..136): two archive boxes, the top one's lid off; the radiator under the window; a pile of books on a low cabinet. (240 px module: docs/MODULE_WIDTH.md)"""
    from pixlib import setback
    import pixlib
    import furn as F
    import furn_embed as FE
    import props3d as PR
    PR.file_box(c, 46, 69, 87, 104)
    PR.file_box(c, 48, 66, 74, 84, lid=False, col=hexc('bda678'))
    FE.lay(c, 'radiator', 'iron', 75, 105)
    sh = setback(c, lambda l: F.side_cabinet(l, 115, 135, 86, 101, F.WOOD), depth=3, top=86, x_range=(115, 135), plain_side=True)
    tf = pixlib.TopFace(86, sh, rake=pixlib.TOP_RAKE)
    PR.book_stack(c, 116, tf.row(0.35) + 1, [17, 15, 15, 12], [BOOKS[1], BOOKS[0], BOOKS[3], BOOKS[6]])


def build(c=None):
    c = c or Canvas(seed=SEED)
    wall(c)
    decay(c)
    floor(c)
    rug(c)
    # the furniture library's own mahogany bookcase, a globe on its top, two wall shelves (round 59: one drawing per thing; the filing cabinet went with the 80 px)
    import furn as F
    import furn_embed as FE
    FE.lay(c, 'bookcase_tall', 'mahogany', 139, 105)
    FE.lay(c, 'globe', 'old', 151, 29, floor=False)
    F.moved(c, board, 20, 0)
    FE.lay(c, 'wall_shelf', 'a', 240, 11, floor=False)
    FE.lay(c, 'wall_shelf', 'b', 240, 34, floor=False)                       # (clear of the dado rail)
    desk(c)
    return c


def bare(c):
    wall(c)
    decay(c)


ANCHORS = [('anchor_centre_bookcaseupper', 152, 42, 'bp'), ('anchor_centre_bookcaselower', 158, 70, 'bp'),
           ('anchor_centre_desk', 210, 88, ''), ('anchor_study_desk_drawer', 230, 105, ''),
           ('anchor_right_shelf', 262, 45, 'bp'),
           ('anchor_study_file_boxes', 60, 88, 'bp s'), ('anchor_study_book_pile', 125, 93, 'bp s')]


if __name__ == '__main__':
    finish_module('study', 'study', SEED, bare, floor, build, ANCHORS, strip_fn=strip, window='L')

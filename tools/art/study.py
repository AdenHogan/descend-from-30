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
from pixlib import (Canvas, hexc, shade, W, H, check_window_boxes, check_edge_columns,
                    save_floor_strip, floor_is_periodic, rrect, finish_module)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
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

WOOD = hexc('5a3b27')
WOOD_DK = hexc('432b1c')
WOOD_LT = hexc('70503a')
WOOD_OUT = hexc('26180f')
BRASS = hexc('b09456')
LEATHER = hexc('6e2f26')
LEATHER_DK = hexc('55231c')
LEATHER_LT = hexc('84403a')
GREEN_GLASS = hexc('3f7a52')
GREEN_GLASS_LT = hexc('5e9c72')
NOTE = hexc('d8cfb4')
NOTE_DK = hexc('b7ad92')
CORK = hexc('9a7650')
CORK_DK = hexc('7e5e3e')
METAL = hexc('6f7572')
METAL_DK = hexc('565b59')
METAL_LT = hexc('878d89')
RUG = hexc('6a2f2c')
RUG_DK = hexc('55241f')
RUG_PAT = hexc('a58a5a')
RED_STRING = hexc('a8322c')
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
    for i in range(6):
        c.ellipse(196 + i * 6, 16 + (i % 2) * 4, 7, 5, DAMP)
    import furn as F
    F.water_stain(c, 24, 11, 14, 6, DAMP, seed=33)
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
def radiator(c):
    # under the L window box (y > 66)
    x0, x1, top, base = 54, 90, 74, 97
    c.shadow(72, 100, 18, 2, 80)
    c.box(x0, top, x1, base, METAL, METAL_DK)
    for x in range(x0 + 3, x1 - 1, 4):
        c.vline(x, top + 2, base - 2, METAL_DK)
        c.vline(x + 1, top + 2, base - 2, METAL_LT)
    c.rect(x0 - 3, base - 3, x0 - 1, base - 1, METAL_DK)          # the valve
    c.dither(x0 + 2, base - 4, x1 - 2, base - 1, hexc('7a4a2e', 150), 0.4, pattern='random')


def file_boxes(c):
    # two archive boxes stacked against the wall, the top one's lid off
    c.shadow(28, 100, 20, 2, 90)
    c.box(12, 82, 44, 99, hexc('9a8a66'), hexc('4d4230'))
    c.rect(24, 88, 32, 92, NOTE)
    c.box(16, 68, 40, 81, hexc('a89770'), hexc('4d4230'))
    c.rect(18, 66, 22, 70, NOTE)                                    # files sticking out
    c.rect(24, 65, 27, 69, hexc('c9b58a'))
    c.rect(30, 66, 35, 70, NOTE_DK)


# --- the room ---------------------------------------------------------------------------------
def bookcase(c):
    # floor to near-ceiling between the window boxes (nodes: an upper and a lower shelf)
    x0, x1, top, base = 100, 140, 14, 100
    c.shadow(120, base, 22, 2, 100)
    c.box(x0, top, x1, base - 1, WOOD, WOOD_OUT)
    c.rect(x0 - 1, top - 2, x1 + 1, top, WOOD_LT)                    # cornice
    c.hline(x0 - 1, x1 + 1, top - 2, shade(WOOD_LT, 1.1))
    c.rect(x0 + 2, top + 2, x1 - 2, base - 6, hexc('24180f'))        # the dark inside
    shelves = [top + 2, 30, 46, 62, 78, base - 6]
    for i in range(len(shelves) - 1):
        s0, s1 = shelves[i], shelves[i + 1]
        x = x0 + 3
        while x < x1 - 3:
            bw = c.rng.choice((2, 2, 3, 3, 4))
            if x + bw > x1 - 3:
                break
            if c.rng.random() < 0.12 and i != 1:                      # a gap — books taken
                x += bw + 1
                continue
            bh = c.rng.randint(9, 13)
            col = c.rng.choice(BOOKS)
            if c.rng.random() < 0.15 and x + bw + 5 < x1 - 3:           # one leaning over (crisp)
                import furn as F
                F.leaning_book(c, x + 3, s1, bh, max(bw, 3), col, lean=-1)
                x += max(bw, 3) + 4
                continue
            c.rect(x, s1 - bh, x + bw - 1, s1 - 1, col)
            c.hline(x, x + bw - 1, s1 - bh + 2, shade(col, 1.2))
            x += bw
        c.rect(x0 + 2, s1, x1 - 2, s1 + 1, WOOD_LT)                     # the shelf board
    c.rect(x0 + 2, base - 5, x1 - 2, base - 2, WOOD_DK)                  # plinth
    # a skull-less memento: a small brass carriage clock on the upper shelf, stopped
    c.box(128, 39, 135, 45, BRASS, hexc('5e4c28'))
    c.rect(130, 41, 133, 43, NOTE)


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
    """A pedestal desk pulled out into the room, facing us (node: the desk top), the top seen from a
    little above, a green banker's lamp, papers. The chair is tucked in BEHIND it (drawn first) — only
    its studded back shows over the top. So we see the desk's FRONT: panelled pedestals and a modesty
    panel — its drawers face the chair, on the far side (owner round 14: "people would have their
    drawers where their chair is")."""
    x0, x1, top, base = 146, 206, 90, 117                                  # (60 px wide: it was 72 — the 240 px wall)
    # the chair behind
    c.box(166, 70, 186, 90, LEATHER, hexc('2d1410'))
    c.hline(167, 185, 71, LEATHER_LT)
    for x in range(168, 185, 3):
        c.put(x, 73, BRASS)
    c.shadow(176, base + 1, 34, 3, 110)
    # the top
    c.rect(x0 - 2, top, x1 + 2, top + 4, WOOD_LT)
    c.hline(x0 - 2, x1 + 2, top, shade(WOOD_LT, 1.12))
    c.rect(x0 + 12, top + 1, x1 - 12, top + 3, hexc('3d5a44'))             # leather inlay
    c.hline(x0 - 2, x1 + 2, top + 4, WOOD_OUT)
    # the two pedestals' backs, panelled + the modesty panel between them
    for (p0, p1) in ((x0, x0 + 20), (x1 - 20, x1)):
        c.box(p0, top + 5, p1, base - 1, WOOD, WOOD_OUT)
        for (d0, d1) in ((top + 7, top + 15), (top + 17, base - 3)):          # raised panels, no knobs
            c.box(p0 + 3, d0, p1 - 3, d1, WOOD, WOOD_DK)
            c.hline(p0 + 4, p1 - 4, d0 + 1, WOOD_LT)
            c.vline(p0 + 4, d0 + 1, d1 - 1, WOOD_LT)
    c.box(x0 + 21, top + 5, x1 - 21, base - 6, WOOD_DK, WOOD_OUT)
    c.box(x0 + 24, top + 8, x1 - 24, base - 9, WOOD_DK, shade(WOOD_DK, 0.8))
    c.rect(x0 + 21, base - 5, x1 - 21, base - 1, hexc('2a1d14'))           # the dark gap under it
    # papers slid off the top, lying on the rug beside the desk (round 17: they hung down its side
    # like a sticker)
    c.poly([(x1 + 4, base - 3), (x1 + 16, base - 4), (x1 + 19, base + 1), (x1 + 6, base + 2)], NOTE_DK)
    c.poly([(x1 + 9, base - 1), (x1 + 21, base - 1), (x1 + 23, base + 4), (x1 + 10, base + 4)], NOTE)
    for ly in (base, base + 2):
        c.hline(x1 + 12, x1 + 20, ly, NOTE_DK)
    # on the top: the lamp (left), papers, a mug, a pen
    c.rect(152, top - 2, 160, top - 1, BRASS)
    c.vline(156, top - 13, top - 3, BRASS)
    c.poly([(148, top - 13), (164, top - 13), (162, top - 18), (150, top - 18)], GREEN_GLASS)
    c.hline(150, 162, top - 17, GREEN_GLASS_LT)
    from pixlib import light
    light(156, top - 13, 'desk')                                            # the green banker's lamp
    c.poly([(172, top - 1), (190, top - 1), (192, top - 5), (174, top - 5)], NOTE)
    c.hline(174, 191, top - 3, NOTE_DK)
    c.line(180, top - 2, 186, top - 4, BLOOD)
    c.rect(194, top - 5, 198, top - 1, hexc('c9c2b1'))
    c.put(199, top - 3, hexc('c9c2b1'))
    c.rect(170, top - 2, 173, top - 1, hexc('2b2622'))


def chair(c):
    pass            # (the chair is drawn with the desk — tucked in behind it)


DESK_DX = 34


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


def paper_pile(c):
    # the newspapers kept in a wire magazine rack under the R window box (y > 66)
    import furn as F
    F.magazine_rack(c, 252, 274, 86, 101)


def filing_cabinet(c):
    x0, x1 = 274, 310
    c.shadow(292, 100, 20, 2, 100)
    # the filing cabinet
    c.box(x0 + 2, 62, x1 - 2, 99, METAL, METAL_DK)
    for (d0, d1) in ((64, 75), (77, 88), (90, 97)):
        c.box(x0 + 4, d0, x1 - 4, d1, METAL, METAL_DK)
        c.hline(x0 + 5, x1 - 5, d0 + 1, METAL_LT)
        c.rect(290, d0 + 3, 294, d0 + 4, METAL_LT)
        c.rect(286, d0 + 6, 290, d0 + 8, NOTE)                                 # card labels
    c.poly([(x0 + 4, 77), (x1 - 4, 77), (x1 - 2, 82), (x0 + 2, 82)], METAL_DK)  # a drawer yanked open
    c.rect(x0 + 6, 74, x1 - 6, 77, NOTE)


def right_shelf(c):
    # two wall shelves above the filing cabinet, on brackets (node: the shelves)
    x0, x1 = 274, 310
    for sy in (24, 44):
        c.rect(x0, sy, x1, sy + 1, WOOD_LT)
        c.hline(x0, x1, sy + 2, WOOD_OUT)
        c.line(x0 + 3, sy + 3, x0 + 6, sy + 6, WOOD_DK)
        c.line(x1 - 3, sy + 3, x1 - 6, sy + 6, WOOD_DK)
    x = x0 + 2
    for w_, h_, col in ((3, 12, BOOKS[4]), (3, 11, BOOKS[6]), (4, 13, BOOKS[2]), (3, 12, BOOKS[8])):
        c.rect(x, 24 - h_, x + w_ - 1, 23, col)
        x += w_
    c.box(x0 + 20, 14, x1 - 2, 23, hexc('9a8a66'), hexc('4d4230'))           # a box of tapes
    c.rect(x0 + 2, 36, x0 + 16, 43, hexc('3e3a36'))                           # an old radio
    c.rect(x0 + 4, 38, x0 + 9, 41, METAL_LT)
    c.put(x0 + 13, 39, BRASS)
    c.rect(x0 + 22, 34, x0 + 28, 43, BOOKS[5])
    c.rect(x0 + 29, 36, x0 + 33, 43, BOOKS[1])


def book_pile(c):
    """Books pulled off the shelves, stacked on a low cabinet beside the radiator (balcony strip,
    node) — on furniture, never loose on the floor."""
    import furn as F
    F.side_cabinet(c, 46, 76, 84, 101, F.WOOD)
    F.book_stack(c, 48, 84, [24, 22, 20, 18], [BOOKS[1], BOOKS[0], BOOKS[3], BOOKS[6]])
    c.poly([(66, 72), (74, 70), (75, 73), (67, 75)], BOOKS[5])              # one left open on top
    c.line(70, 71, 71, 74, NOTE_DK)


def strip(c):
    # (240 px module, docs/MODULE_WIDTH.md: the balcony strip is module x 4..96 = design x 44..136 now, so its pieces stand 40 px right of where they were drawn)
    from pixlib import setback
    import furn as F
    setback(c, lambda l: F.moved(l, file_boxes, 32, 0), depth=3, top=66, x_range=(44, 76))
    setback(c, lambda l: F.moved(l, radiator, 40, 0), depth=2, top=74, x_range=(94, 130))              # stands off the wall on its brackets
    setback(c, lambda l: F.moved(l, book_pile, 40, 0), depth=3, top=84, x_range=(86, 116))   # on a low cabinet against the radiator


def build(c=None):
    c = c or Canvas(seed=SEED)
    wall(c)
    decay(c)
    floor(c)
    rug(c)
    # WITH DEPTH (owner round 14): the bookcase, the filing cabinet (the strip's pieces in strip())
    from pixlib import setback
    import furn as F
    setback(c, lambda l: F.moved(l, bookcase, 38, 0), depth=4, top=12, x_range=(138, 180), rake=1.0)   # right of the balcony strip (design x 44..136)
    F.moved(c, board, 20, 0)
    F.moved(c, right_shelf, -38, 0)                                                                    # (the filing cabinet went: the 240 px wall has no room for it)
    F.moved(c, desk, DESK_DX, 0)
    return c


def bare(c):
    wall(c)
    decay(c)


ANCHORS = [('anchor_centre_bookcaseupper', 152, 42, 'bp'), ('anchor_centre_bookcaselower', 158, 70, 'bp'),
           ('anchor_centre_desk', 210, 88, ''), ('anchor_study_desk_drawer', 230, 105, ''),
           ('anchor_right_shelf', 262, 40, 'bp'),
           ('anchor_study_file_boxes', 60, 88, 'bp s'), ('anchor_study_book_pile', 100, 94, 'bp s')]


if __name__ == '__main__':
    finish_module('study', 'study', SEED, bare, floor, build, ANCHORS, strip_fn=strip, window='L')

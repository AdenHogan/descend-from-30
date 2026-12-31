"""Study VARIANTS b-d (variant a is tools/art/study.py). Same rules via pixlib.finish_module.
A study can hold the BALCONY doors (x 4..96): that strip's furniture goes in strip() — hidden, with
its nodes, on a balcony slot.

Run:  python3 tools/art/study_variants.py [b c d]

  b  90s home office — a beige computer on a desk against the wall, an office chair rolled out,
     a printer on a stand, box files; strip: a low bookshelf + a stack of files on the floor.
  c  library — two tall bookcases with a ladder, a wingback reading chair + side table + lamp
     out in the room, a globe; strip: a third bookcase + books piled on the floor.
  d  the radio room — a ham radio bench, a street map with pins, boxes of parts + a tool chest
     out in the room, a folding chair with a gas mask; strip: shelves of tins.
"""
import pixlib as PX
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import persp, flat_piece
from pixlib import hexc, shade, mix, finish_module, setback
import furn as F
import chair3d as C3
import furn_embed as FE
import props3d as PR
import propkit as K

BEIGE = (hexc('d6cfb8'), hexc('e6e0cc'), hexc('b9b29a'), hexc('5e584a'))


# ============================================================================================
# B — 90s home office
# ============================================================================================
def b_wall(c):
    F.wall_plain(c, hexc('a9aeb0'), hexc('7e8486'), hexc('5a5e60'), texture=hexc('9ea3a5'),
                 dado=hexc('7c8a94'), dado_y=62)
    F.ceiling_damp(c, 228, 268, 11, hexc('7a7a6a'), seed=58)


def b_decor(c):
    import wallart                                                                                  # a certificate in a black frame
    wallart.draw_certificate(c, 138, 24, 170, 46)
    def board(c):
        c.box(148, 20, 200, 52, hexc('9a7650'), hexc('3b2718'))                              # a corkboard
        c.dither(149, 21, 199, 51, hexc('86653f'), 0.3, pattern='random')
        # (every sheet inside the frame and no sheet over another's words: the photograph had taken the T of RENT and the last note hung out over the frame)
        F.note(c, 150, 22, ['TAX', 'DUE'])
        F.sticky(c, 168, 23, 'RENT')
        F.photo(c, 188, 22, 198, 33, [(hexc('e0c0a0'), hexc('6a4a2a'), hexc('d9c24a'), 5)]) # the kid
        F.pin(c, 193, 22)
        F.sticky(c, 150, 41, 'BANK', col=hexc('e88aa0'))
        F.note(c, 171, 34, ['BACK', 'MON'], paper=hexc('dfe8ec'))
    F.moved(c, board, 32, -4)                 # hung clear of the monitor's top (round 23); 240 px module: right of the balcony strip


@persp
def b_floor(c):
    F.floor_carpet(c, hexc('6a6e74'), hexc('7a7e84'), hexc('5a5e64'), worn=hexc('82868c'))


def b_strip(c):
    # a low bookshelf against the wall, a plant and a pot of pens on it; the box files kept in a small file shelf beside it (not stacked on the floor)
    # (240 px module, docs/MODULE_WIDTH.md: the strip is design x 44..136; what stands on the shelf stays left of the window box's x 72)
    sh = setback(c, lambda l: F.shelves(l, 48, 86, 70, 100, F.TEAK, [83, 96], c.rng), depth=3, top=70, x_range=(48, 86), plain_side=True)
    tf = PX.TopFace(70, sh)
    FE.lay(c, 'plant_desk', 'succulent', 50, tf.row(0.45), floor=False)
    PR.pen_pot(c, 69, tf.row(0.4), hexc('8a4a3a'))
    setback(c, lambda l: F.file_shelf(l, 90, 118, 70, 101, F.TEAK, c.rng), depth=3, top=70, plain_side=True)


def b_furniture(c):
    # EVEN SPACING (owner round 13b — "good even spacing across the modules is essential for our
    # scavenge nodes"): strip shelves | desk + office chair | printer stand | armchair turned to the
    # desk + its side table | a bin in the corner — the right end no longer piles up (the tall shelf
    # that sat behind the side table went).
    def desk(c):
        # the computer desk against the wall
        c.shadow(146, 100, 36, 2, 100)
        c.rect(108, 70, 184, 73, BEIGE[1])
        c.hline(108, 184, 70, BEIGE[3])
        c.hline(108, 184, 73, BEIGE[2])
        c.box(110, 74, 128, 99, BEIGE[0], BEIGE[3])
        for (d0, d1) in ((76, 83), (85, 92)):
            c.box(112, d0, 126, d1, BEIGE[0], BEIGE[2])
            c.rect(117, (d0 + d1) // 2, 121, (d0 + d1) // 2, hexc('7e8486'))
        c.rect(180, 74, 182, 99, BEIGE[2])
        PX.opens('anchor_study_desk_drawer', 112, 76, 126, 83)
    shift = setback(c, lambda l: F.moved(l, desk, 29, 0), depth=5, top=70, x_range=(137, 213), rake=1.0)
    tf = PX.TopFace(70, shift, rake=1.0)
    PR.mug(c, 146, tf.row(0.3), 2.6, 6, hexc('e6e0cc'))
    # the computer (owner round 38: "the computer is too flat"): a real CRT lofted away behind its bezel, a keyboard in
    # front of it, and the tower beside it — boxes standing ON the desk top in the desk's own perspective
    F.crt_on_top(c, shift, 175, 70, with_can=False, opens='anchor_centre_desk')
    P = F.top_projector(shift)
    b = F.box_on_top(c, P, 192, 55, 207, 70, 0.34, 0.8, BEIGE[0], BEIGE[1], BEIGE[2], BEIGE[3])
    PR.tower_front(c, b['fl'][0], b['fl'][1], b['fbr'][0], b['fbr'][1], BEIGE[0])
    # an office chair rolled out from the desk and left swivelled at an angle (owner round 13: the
    # square-on chair "looks a bit weird" — built in 3D like the armchairs). It stands at the desk's
    # RIGHT end, clear of the desk's back-plane spot at the drawer end — upright or knocked over.
    C3.office_chair_at(c, 197, 118, 40, {'fab': hexc('3a3a44'), 'metal': hexc('2a2a30')},
                       plan={2: 'down', 3: 'down_blood'}, key='study_b_office', outline=hexc('141418'))
    PAPER, PAPER_DK, INK = hexc('f0ece2'), hexc('d6d0c2'), hexc('b3aea3')

    def words(c, xa, ya, xb, yb, rng):
        """One line of 'writing': short pale dashes with 1px gaps along a line — reads as text."""
        n = max(int(abs(xb - xa)), 1)
        k, word = 0, rng.randrange(2, 5)
        while k <= n:
            if word > 0:
                t = k / n
                c.put(int(round(xa + (xb - xa) * t)), int(round(ya + (yb - ya) * t)), INK)
                word -= 1
            else:
                word = rng.randrange(2, 5)
            k += 1

    # (the printer on its stand went with the 80 px; the printed sheets lie where they slid to)

    def sheet(pts):
        # a printed sheet lying flat on the FLOOR (below the skirting line): pale dashed lines of text
        c.poly(pts, PAPER)
        c.line(pts[3][0], pts[3][1], pts[2][0], pts[2][1], PAPER_DK)
        (x0, y0), (x1, y1), (x2, y2), (x3, y3) = pts
        for t in (0.35, 0.7):
            words(c, x0 + (x3 - x0) * t + 2, y0 + (y3 - y0) * t, x1 + (x2 - x1) * t - 2, y1 + (y2 - y1) * t, c.rng)
    # two sheets that slid off the stand onto the floor at its foot
    sheet([(214, 104), (228, 103), (231, 108), (217, 109)])
    sheet([(221, 111), (236, 111), (238, 116), (223, 116)])
    # the armchair pulled up for reading printouts, turned toward the desk, a side table at its elbow
    C3.armchair(c, 248, 117, 35, {'fab': hexc('6a6a5a'), 'fab_lt': hexc('7a7a68'), 'wood': hexc('3a2a1e')},
                style='club', plan={3: 'side'}, key='study_b')
    # (the side table and the wastepaper basket went: the 240 px wall has no room for them)
    F.tube_light(c, 190)                                                 # the office fluorescent

B_ANCHORS = [('anchor_study_low_shelf', 66, 88, 'bp s'), ('anchor_study_box_files', 104, 88, 'bp s'),
             ('anchor_centre_desk', 165, 66, 'bp'), ('anchor_study_desk_drawer', 148, 88, 'bp'),
             ('anchor_study_office_chair', 197, 100, ''),
             ('anchor_study_armchair', 248, 98, '')]


# ============================================================================================
# C — library
# ============================================================================================
def c_wall(c):
    F.wall_plain(c, hexc('6a3a34'), hexc('4a2824'), hexc('3a2019'), rail=hexc('8a6443'), rail_y=16,
                 dado=hexc('4a2a22'), dado_y=64)
    F.wall_motif(c, hexc('7a4a42'), hexc('5a2e2a'), y1=60)
    F.ceiling_damp(c, 214, 250, 14, hexc('3a2019'), seed=59, rail=(16, 17))


def c_decor(c):
    # the old man whose books these were, in oils in a gilt frame (round 17: a blank oval read as nothing)
    F.portrait(c, 196, 24, 216, 50, sitter='old', bg=hexc('3e4a3a'), coat=hexc('2a2422'), frame=hexc('b58f4a'))     # (240 px module: over the reading corner now)
    c.line(199, 22, 206, 16, shade(hexc('b58f4a'), 0.55)); c.line(213, 22, 206, 16, shade(hexc('b58f4a'), 0.55))


@persp
def c_floor(c):
    import living_room_variants as LV
    LV.parquet_floor(c, hexc('7a5238'), hexc('6a4630'), hexc('4a3020'))


def c_strip(c):
    setback(c, lambda l: F.shelves(l, 44, 68, 18, 100, F.WOOD, [34, 50, 66, 82, 96], c.rng), depth=3, rake=1.0, plain_side=True)    # 24 px wide: it must clear the L window box (x 72)
    # books pulled off the shelf, stacked on a low cabinet at its foot
    sh = setback(c, lambda l: F.side_cabinet(l, 88, 118, 86, 101, F.WOOD), depth=3, top=86, x_range=(88, 118), plain_side=True)
    tf = PX.TopFace(86, sh)
    PR.book_stack(c, 91, tf.row(0.35) + 1, [24, 22, 20, 17], [F.BOOKS[1], F.BOOKS[0], F.BOOKS[5], F.BOOKS[3]])


def writing_slope(c, tf):
    """A writing slope standing on the chest: a wedge - its far edge raised, the leather falling toward us, its lit front board and shaded end - with a sheet on it, an inkwell beside it and the pen stood in the well."""
    b, lt, dk, out = F.WOOD
    near, far = tf.row(0.12), tf.row(0.78)
    x0, x1 = 246, 266
    c.shadow((x0 + x1) // 2 + 1, near + 0.6, 12, 1.2, 100)
    top = far - 7                                                             # how high the back edge stands
    c.poly([(x0, near - 3), (x1, near - 3), (x1 - 2, top), (x0 + 2, top)], hexc('5a2f2a'))
    c.line(x0, near - 3, x0 + 2, top, lt); c.line(x1, near - 3, x1 - 2, top, dk); c.hline(x0 + 2, x1 - 2, top, shade(lt, 1.15)); c.hline(x0 + 2, x1 - 2, top - 1, out)
    c.rect(x0, near - 3, x1, near, b); c.hline(x0, x1, near - 3, shade(lt, 1.2)); c.hline(x0, x1, near, out); c.vline(x0, near - 3, near, lt); c.vline(x1, near - 3, near, dk)
    c.put((x0 + x1) // 2, near - 1, hexc('d8b25a'))                              # its little lock
    pg = hexc('ece6d2')
    c.poly([(x0 + 4, near - 5), (x1 - 6, near - 5), (x1 - 7, top + 2), (x0 + 5, top + 2)], pg)
    c.hline(x0 + 4, x1 - 6, near - 5, shade(pg, 0.76))
    for (y, a, e) in ((top + 4, 7, 13), (top + 6, 6, 15), (top + 8, 6, 11)):
        if y < near - 5:
            c.hline(x0 + a, x0 + e, y, hexc('6a6a78'))
    ix = 271                                                                    # the inkwell, the pen in it
    y = tf.row(0.3)
    L = K.Layer(c)
    K.cyl(L.c, ix, y - 3, y, 2.4, hexc('4a5a6a'), ry=0.8, inner=hexc('101018'), gloss=True)
    K.into(L.c, ix, y - 2.7, 1.9, 0.8, lambda l: l.line(ix - 1, y - 2, ix + 2, y - 13, hexc('2b2622')))
    L.flush()
    c.put(ix + 2, y - 13, hexc('d8d0b8')); c.put(ix + 2, y - 12, hexc('b8b098'))


def c_furniture(c):
    # (240 px module: right of the balcony strip there is room for ONE bookcase — the ladder bookcase went)
    setback(c, lambda l: F.shelves(l, 138, 180, 12, 100, F.WOOD, [28, 44, 60, 76, 96], c.rng), depth=4, rake=1.0, plain_side=True)
    # the reading corner out in the room: wingback, side table, lamp — in front of the LADDER
    # bookcase (it has no back-plane spot), keeping the centre bookcase's spot clear to step up to
    # (owner round 13b; pixlib.check_back_plane_clear)
    def corner(c):
        # a worn rug under the reading corner ties the chair, table and lamp together
        for y in range(111, 125):
            t = (y - 111) / 13.0
            x0, x1 = int(118 - 8 * t), int(200 + 8 * t)                           # wider nearer us
            for x in range(x0, x1 + 1):
                edge = y in (111, 124) or x in (x0, x1)
                inner = y in (113, 122) or x in (x0 + 3, x1 - 3)
                col = hexc('5a2a26') if edge else hexc('c9a86a') if inner else (hexc('7a3a30') if (x // 4 + y // 3) % 5 else hexc('4a5a6a'))
                c.put(x, y, col)
        for x in range(110, 209, 2):                                               # fringe
            c.put(x, 125, hexc('d8ccb0'))
    with flat_piece(c):
        F.moved(c, corner, 60, 0)
    C3.armchair(c, 201, 117, -30, {'fab': hexc('3e5a4a'), 'fab_lt': hexc('4a6a58'), 'wood': hexc('3a2618')},
                style='wing', plan={2: 'blood', 3: 'tipped'}, key='study_c')   # turned toward the lamp
    # a chest against the wall with a writing slope on it, an inkwell and its pen
    sh = setback(c, lambda l: F.chest(l, 240, 274, 70, 100, F.WOOD, drawers=3, open_row=0), depth=4, top=70, x_range=(239, 275), plain_side=True)
    writing_slope(c, PX.TopFace(70, sh))
    FE.lay(c, 'side_table', 'round', 219, 121)                                  # the library's round table at its elbow: a book, a cup of tea gone cold
    PR.book_stack(c, 222, 97, [8], [F.BOOKS[0]])
    PR.cup_saucer(c, 236, 98)
    F.flush_light(c, 220)                                                      # the room's light: a ceiling dome (the standard lamp that stood by the reading chair did not fit the 240 px room — docs/MODULE_WIDTH.md)


C_ANCHORS = [('anchor_study_tall_shelf', 56, 58, 'bp s'), ('anchor_study_floor_books', 100, 96, 'bp s'),
             ('anchor_centre_bookcaseupper', 158, 40, 'bp'), ('anchor_centre_bookcaselower', 160, 72, 'bp'),
             ('anchor_study_wingback', 194, 96, ''), ('anchor_study_side_table', 228, 101, ''),
             ('anchor_right_shelf', 256, 72, 'bp')]


# ============================================================================================
# D — a radio hobbyist's room
# ============================================================================================
def d_wall(c):
    F.wall_plain(c, hexc('7a8270'), hexc('5a6250'), hexc('3a3a30'), texture=hexc('727a68'))
    F.ceiling_damp(c, 34, 74, 13, hexc('4a5240'), seed=60)


def d_decor(c):
    F.moved(c, _d_decor, 40, -3)                      # (240 px module: the map hangs right of the balcony strip, clear of the set's aerial)
    import wallart
    wallart.draw_certificate(c, 221, 24, 245, 46)


def _d_decor(c):
    # (owner round 17: the marked-up map read as a conspiracy board; round 47i: the event is brand new, so
    # nothing here is about it) a street map of the town: the river, the blocks, this building ringed in red,
    # a scatter of coloured pins where the owner has made contact with someone
    # (round 23: pinned a hand's width clear of the aerial lead and of the transceiver below)
    import wallart
    wallart.sheet(c, 104, 22, 176, 55, hexc('e4dcc0'), seed=5, fold=None, curl='br', grain=0.02)
    for x in range(110, 176, 12):
        c.vline(x, 23, 54, hexc('c9c0a6'))                                                    # streets
    for y in range(28, 55, 8):
        c.hline(105, 175, y, hexc('c9c0a6'))
    for y in range(23, 55):                                                                     # the river
        rx = 130 + int(6 * __import__('math').sin(y / 5.0)) + (y - 23) // 3
        c.hline(rx, rx + 4, y, hexc('8ab0c8'))
    c.rect(160, 23, 175, 34, hexc('a8c898'))                                                    # a park
    red = hexc('b0332a')
    for (dy, runs) in enumerate((((3, 5),), ((1, 2), (6, 7)), ((0, 0), (8, 8)), ((0, 0), (8, 8)), ((0, 0), (8, 8)), ((1, 2), (6, 7)), ((3, 5),))):     # this building, ringed in red pencil
        for (a, b) in runs:
            c.hline(110 + a, 110 + b, 45 + dy, red)
    c.rect(113, 47, 115, 49, hexc('6a6258')); c.hline(113, 115, 47, hexc('8a8274'))
    for (x_, y_, col_) in ((126, 38, '3a6ab0'), (150, 45, 'e0b830'), (167, 40, 'c8302a'), (138, 30, '3a9a52'), (120, 28, 'e0b830'), (156, 51, '3a6ab0')):
        c.rect(x_, y_, x_ + 1, y_ + 1, hexc(col_)); c.put(x_, y_, shade(hexc(col_), 1.45)); c.put(x_ + 1, y_ + 1, shade(hexc(col_), 0.7)); c.put(x_ + 2, y_ + 2, hexc('8a8068'))     # a pin: a round head, its shadow
    wallart.paper_folds(c, 104, 22, 176, 55, vert=(128, 152), horiz=(38,))                       # it was folded to fit a pocket
    wallart.pushpin(c, 103, 22, hexc('c0453a')); wallart.pushpin(c, 173, 22, hexc('3a6a9a'))
    # the operator's licence, framed


@persp
def d_floor(c):
    F.floor_planks(c, [hexc('4e4a40'), hexc('46423a'), hexc('544f44')], hexc('2e2b24'))


def d_strip(c):
    def _rack(c):
        F.shelves(c, 44, 68, 34, 100, F.METAL, [52, 70, 86, 97], c.rng, fill=0.0)                 # (24 px wide: it must clear the L window box)
        for (y, h) in ((52, 8), (70, 10), (86, 9)):
            for k, x in enumerate(range(47, 64, 6)):                                                      # boxes of components
                if (y, k) == (52, 1):
                    continue                                                                              # (one is out on the bench)
                PR.parts_box(c, x, x + 4, y - h, y - 1, [hexc('7a8a9a'), hexc('c9b894'), hexc('5a6a8a')][(k + y) % 3])
        PR.parts_box(c, 48, 58, 92, 96, hexc('8a6a4a'))
    setback(c, lambda l: _rack(l), depth=3, top=34, x_range=(44, 68), rake=1.0, plain_side=True)
    # a cardboard box of cables against the wall by the shelves, a pair of headphones on its lid, their lead hanging down it
    PR.file_box(c, 90, 115, 86, 102, col=hexc('b08e5e'))
    PR.headphones(c, 93, 84)
    PR.lead(c, [(109, 83), (112, 84), (113, 88), (112, 93), (114, 98), (119, 102), (124, 102)])


def d_furniture(c):
    # WITH DEPTH (owner round 14): the radio bench
    sh = setback(c, _d_bench, depth=5, top=72, x_range=(140, 224), rake=1.0)
    y = PX.TopFace(91, sh, rake=1.0).row(0.25)                                               # on its lower shelf: the battery it all runs off, a box of spares
    PR.car_battery(c, 150, y)
    PR.file_box(c, 175, 193, y - 8, y, col=hexc('9a7a4e'), d=2, s=1)
    PR.parts_box(c, 198, 208, y - 6, y, hexc('5a6a8a'))
    tf = PX.TopFace(72, sh, rake=1.0)
    y = tf.row(0.35)
    FE.lay(c, 'radio_gear', 'set', 145, y, floor=False)                                      # the library's own: the set and its speaker, still listening
    PX.opens('anchor_study_radio', 149, y - 8, 157, y - 7)
    amplifier(c, 186, y)
    PR.desk_mic(c, 209, y)
    # the aerial lead: off the back of the transceiver, clipped up the wall BESIDE the map (round 17: it
    # was drawn straight across the notice) to a hook in the ceiling where it goes through to the roof
    lead = hexc('26262a')
    c.line(148, 64, 139, 62, lead)                               # along under the map, then up the wall
    c.vline(138, 13, 62, lead)
    for y_ in range(20, 56, 9):
        c.put(137, y_, hexc('d9d0b0')); c.put(139, y_, hexc('d9d0b0'))                            # its clips
    c.rect(137, 11, 139, 12, hexc('4a4a44'))
    _d_rest(c)


def amplifier(c, x, base):
    """The amplifier beside the set: a green steel case, louvres in its lid, a big round meter, two knobs, a lamp."""
    c.shadow(x + 9, base + 0.6, 10, 1.3, 95)
    L = K.Layer(c)
    lc = L.c
    K.slab(lc, x, base - 11, x + 17, base, hexc('4a5a4a'), d=3, top=hexc('66786a'))
    for xx in range(x + 3, x + 15, 3):
        lc.hline(xx, xx + 1, base - 13, hexc('2c382e'))
    for (r_, row) in enumerate(('.ddddd.', 'dwwwwwd', 'dwwnwwd', 'dwnwwwd', 'dcccccd', '.ddddd.')):
        for (k_, ch) in enumerate(row):
            if ch != '.':
                lc.put(x + 2 + k_, base - 9 + r_, {'d': hexc('1c241c'), 'w': hexc('ece2c4'), 'n': hexc('b0332a'), 'c': hexc('b8ae92')}[ch])
    for (kx, ky) in ((x + 11, base - 8), (x + 14, base - 8), (x + 11, base - 4)):
        lc.put(kx, ky, hexc('d0d4d0')); lc.put(kx + 1, ky, hexc('8a908a')); lc.put(kx, ky + 1, hexc('7a807a')); lc.put(kx + 1, ky + 1, hexc('1e241e'))
    lc.put(x + 15, base - 3, hexc('6ac86a'))
    lc.hline(x + 2, x + 8, base - 2, hexc('38463a'))
    L.flush()


def _d_bench(c):
    # the radio bench against the wall: a slatted top on steel legs, a shelf under it with the battery it all runs off and a box of spares
    b, lt, dk, out = hexc('6a6a5a'), hexc('8a8a78'), hexc('4a4a40'), hexc('3e3e36')
    c.shadow(182, 100, 42, 2, 100)
    for lx in (142, 220):                                                                    # the back legs' shade, the front legs
        c.rect(lx, 76, lx + 3, 99, b); c.vline(lx, 76, 99, lt); c.vline(lx + 3, 76, 99, dk); c.hline(lx - 1, lx + 4, 99, out)
    c.rect(145, 91, 220, 93, b); c.hline(145, 220, 91, lt); c.hline(145, 220, 93, out)
    c.rect(140, 72, 224, 76, b); c.hline(140, 224, 72, lt); c.hline(140, 224, 73, shade(lt, 0.92)); c.hline(140, 224, 75, dk); c.hline(140, 224, 76, out)
    c.vline(140, 72, 76, lt); c.vline(224, 72, 76, dk)
    c.hline(144, 219, 77, hexc('1a1a16', 120))


def _d_rest(c):
    # (the boxes of parts, the tool chest and the computer tower went with the 80 px)
    # a folding table out in the room: the log open on it, a mug, a two-way radio stood on its end
    F.table_front(c, 182, 240, 98, 121, F.METAL, depth=5)
    PR.open_book(c, 187, 101)
    c.line(211, 100, 216, 98, hexc('d9b43a')); c.put(217, 98, hexc('2b2622'))                    # its pencil
    PR.mug(c, 221, 100, 2.6, 6, hexc('8a4a3a'))
    PX.part(c, 'anchor_study_handset', lambda l: PR.handset(l, 229, 101))
    # a tall shelving unit of manuals and magazines against the wall on the right
    setback(c, lambda l: F.shelves(l, 253, 275, 41, 98, F.WOOD, [56, 70, 84, 96], c.rng), depth=2, top=41, rake=1.0, plain_side=True)
    F.bare_bulb(c, 266, 22)

D_ANCHORS = [('anchor_study_parts', 56, 62, 'bp s'), ('anchor_study_headphones', 103, 87, 'bp s'),
             ('anchor_study_radio', 164, 64, 'bp'), ('anchor_centre_desk', 160, 86, 'bp'),
             ('anchor_study_log_table', 211, 97, ''),
             ('anchor_study_handset', 232, 95, ''),
             ('anchor_right_shelf', 264, 66, 'bp')]


# ============================================================================================
# E — artist's studio
# ============================================================================================
SPLASH = [hexc('c0453a'), hexc('3a6a9a'), hexc('d9b43a'), hexc('4e8a5a'), hexc('7a3a6a')]


def e_wall(c):
    F.wall_plain(c, hexc('d8d2c4'), hexc('a8a294'), hexc('8a8478'), texture=hexc('ccc6b8'))
    for x in range(0, 320, 16):                                                   # whitewashed brick
        for y in range(16, 92, 8):
            off = 8 if (y // 8) % 2 else 0
            c.hline(0, 319, y, hexc('c9c3b5'))
            c.vline((x + off) % 320, y, y + 7, hexc('c9c3b5'))
    F.ceiling_damp(c, 34, 72, 12, hexc('9a9486'), seed=61)


def e_decor(c):
    # (round 17: paint flicked all over the wall read as confetti) what a painter pins up: a charcoal
    # study for the boat on the canvas below, a watercolour of flowers in a jug, and the colours tried
    # out on the wall, a stroke of each
    import furn_embed as FE
    FE.lay(c, 'sketches_wall', 'sheets', 208, 27, floor=False)                         # the furniture library's pair: a charcoal boat and a watercolour of flowers, two same-size sheets, the paint tubes on a string


@persp
def e_floor(c):
    F.floor_planks(c, [hexc('9a8a70'), hexc('928266'), hexc('a09076')], hexc('6a5e4a'))
    plank = hexc('938367')                                                        # paint trodden and dripped over the years, repeating every 32 px as a floor must: five drops, no two alike, sunk
    for (dx, y, n, k, m) in ((5, 106, 2, 0, 0.45), (21, 111, 1, 2, 0.55), (12, 118, 3, 3, 0.62), (27, 125, 1, 1, 0.5), (3, 133, 2, 4, 0.58), (17, 139, 1, 0, 0.6)):   # into the boards (round 59:
        for x in range(dx, 320, 32):                                              # one bright dot on every tenth row read as a pattern)
            c.hline(x, x + n - 1, y, mix(SPLASH[k % len(SPLASH)], plank, m)); c.put(x + n + 1, y - 1, mix(SPLASH[k % len(SPLASH)], plank, m + 0.15))


def e_strip(c):
    # a plan chest with rolled drawings on it, tins of paint on the floor beside it (240 px module: the strip is design x 44..136)
    sh = setback(c, lambda l: F.chest(l, 45, 75, 70, 100, F.WOOD, drawers=4, open_row=1), depth=4, top=70, x_range=(44, 76), rake=1.0, plain_side=True)
    tf = PX.TopFace(70, sh, rake=1.0)
    c.shadow(59, tf.row(0.3) + 0.5, 12, 1.2, 90)
    PR.paper_roll(c, 50, 70, tf.row(0.75), hexc('d9d0b0'))
    PR.paper_roll(c, 48, 66, tf.row(0.25), hexc('e6e0cc'), band=hexc('b03a30'))
    # paint tins: cylinders seen from a little above — two shut, one open with its paint showing
    # and a drip down its side, a lid dropped beside them (owner round 16)
    F.tin(c, 94, 100, 4, 10, hexc('9aa3a8'), label=SPLASH[0])
    F.tin(c, 104, 100, 4, 11, hexc('9aa3a8'), label=SPLASH[1], open_col=SPLASH[1], handle=False)
    c.vline(101, 90, 94, SPLASH[1])
    F.tin(c, 114, 100, 4, 9, hexc('9aa3a8'), label=SPLASH[2])
    steel = hexc('a8b0b4')
    c.shadow(123, 101.4, 4, 0.8, 90)
    for (dy, a, b, col) in ((0, 120, 126, shade(steel, 0.6)), (-1, 119, 127, steel), (-2, 120, 126, shade(SPLASH[1], 0.9)), (-3, 121, 125, shade(SPLASH[1], 1.15))):      # the lid, paint side up, on the floor
        c.hline(a, b, 101 + dy, col)
    c.put(119, 100, shade(steel, 1.3)); c.put(120, 99, shade(steel, 1.2)); c.put(126, 99, shade(steel, 0.8)); c.put(120, 98, shade(steel, 1.1)); c.put(126, 98, shade(steel, 0.9))


def e_furniture(c):
    FE.lay(c, 'canvases_leaning', 'stack', 139, 105)                                 # the furniture library's: stretched canvases, their backs to us, the front one a boat at sea
    FE.lay(c, 'easel', 'portrait', 184, 121)                                         # a portrait left half-painted
    _e_trestle(c)
    F.bare_bulb(c, 196, 24)


def _e_trestle(c):
    # a paint-spattered trestle table out by the lane: jars of brushes, a palette, a rag
    F.table_front(c, 210, 264, 96, 121, (hexc('b9ae92'), hexc('c9c0a8'), hexc('8a8270'), hexc('4a4638')), depth=5)
    for (x, y, col, n) in ((214, 98, SPLASH[0], 2), (233, 100, SPLASH[1], 1), (240, 97, SPLASH[2], 2), (258, 100, SPLASH[3], 2), (224, 101, SPLASH[4], 1), (250, 101, SPLASH[1], 1)):
        c.hline(x, x + n - 1, y, col)
    PR.brush_jar(c, 219, 99, hexc('7a8aa0'), [(-1.2, -1, 6, SPLASH[0]), (0, 0, 8, SPLASH[1]), (1.4, 1, 5, SPLASH[2])])
    PX.part(c, 'anchor_study_trestle', lambda l: PR.brush_jar(l, 230, 99, hexc('a07a8a'), [(-1, -2, 7, SPLASH[3]), (1.2, 1, 8, SPLASH[4])]))
    PR.palette_board(c, 240, 100)
    # (the shelves of jars and rags on the right went with the 80 px)

E_ANCHORS = [('anchor_study_plan_chest', 62, 88, 'bp s'), ('anchor_study_paint_tins', 94, 94, 'bp s'),
             ('anchor_study_canvases', 157, 70, 'bp'), ('anchor_study_easel', 190, 104, ''),
             ('anchor_study_trestle', 236, 97, '')]


VARIANTS = {
    'b': ('study_b', 52, (b_wall, b_decor, b_floor, b_furniture, b_strip), B_ANCHORS),
    'c': ('study_c', 53, (c_wall, c_decor, c_floor, c_furniture, c_strip), C_ANCHORS),
    'd': ('study_d', 54, (d_wall, d_decor, d_floor, d_furniture, d_strip), D_ANCHORS),
    'e': ('study_e', 55, (e_wall, e_decor, e_floor, e_furniture, e_strip), E_ANCHORS),
}


# which wall's window box each variant keeps bare (the other wall may carry tall furniture): docs/MODULE_WIDTH.md — the balcony strip is on the left, so a study's window is on the left
WINDOW_SIDE = {}


def make(fns):
    wall, decor, floor, furniture, strip = fns

    def bare(c):
        wall(c)

    def build(c):
        wall(c)
        decor(c)
        floor(c)
        furniture(c)
        return c
    return bare, floor, build, strip


if __name__ == '__main__':
    for v in (sys.argv[1:] or sorted(VARIANTS)):
        name, seed, fns, anchors = VARIANTS[v]
        bare, floor, build, strip = make(fns)
        finish_module(name, 'study', seed, bare, floor, build, anchors, strip_fn=strip,
                      per_run=lambda r: setattr(C3, 'RUN', r), window=WINDOW_SIDE.get(v, 'L'))

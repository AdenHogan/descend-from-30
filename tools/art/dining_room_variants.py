"""Dining room VARIANTS b-d (variant a is tools/art/dining_room.py). Same rules via
pixlib.finish_module. A dining room can hold the BALCONY doors (x 4..96): that strip's furniture goes
in strip() — hidden, with its nodes, on a balcony slot.

Run:  python3 tools/art/dining_room_variants.py [b c d]

  b  70s — a round tulip table + tulip chairs in 3D (one knocked over, dinner interrupted), sage trellis
     paper over a cream dado, parquet, a serving hatch, a white sideboard with a record player still
     turning; strip: a mustard drinks cabinet, a velvet pouffe (round 21c redraw).
  c  formal — a long table with a candelabra, high-backed chairs, a grandfather clock, a silver
     sideboard, portraits; strip: a glass-front china cabinet.
  d  barricaded — the table flipped on its side across the room as a barricade, made in a panic
     TODAY (something behind it), chairs stacked, planks, blood, a dropped handbag; strip: a pile of broken chairs.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import persp
from pixlib import hexc, shade, finish_module, setback
from pixlib import pp, _ip as _ipt
import furn as F
import chair3d as C3
import pixlib as PX
import party3d as P3
import propkit as K
import props3d as PR

BLOOD = hexc('4a1d1b', 150)
BLOOD_DK = hexc('3a1512', 190)
PLATE = hexc('e8e4d8')
SILVER = hexc('b9bfc1')


# ============================================================================================
# B — 70s round table
# ============================================================================================
SAGE, SAGE_LT, SAGE_DK = hexc('7d9e94'), hexc('93b3a8'), hexc('5f8276')
CREAM, CREAM_DK = hexc('e8e0cc'), hexc('c9bfa6')
LACQUER = (hexc('e4ddcc'), hexc('f2ede2'), hexc('bdb4a0'), hexc('6a6252'))     # a white-lacquered sideboard
TULIP = {'shell': hexc('eee8da'), 'fab': hexc('d9662e'), 'top': hexc('f2eee4')}
MUSTARD = hexc('d6a540')


def b_wall(c):
    # (owner round 21c: the old brown dots "incredibly bland… how brown it all is") a sage trellis
    # paper above a picture rail, cream panelled dado below — a bright 70s room someone liked
    F.wall_plain(c, SAGE, CREAM, hexc('e2dac6'), rail=hexc('efe8d6'), rail_y=18, dado=CREAM, dado_y=62)
    for y in range(21, 61):
        for x in range(320):
            if (x + y) % 12 == 0 or (x - y) % 12 == 0:
                c.put(x, y, SAGE_LT)
    for y in range(21 + 5, 61, 12):                                    # a leaf where the lattice crosses
        for x in range((y - 21 + 1) % 12, 320, 12):
            if (x + y) % 12 == 0 and (x - y) % 12 == 0:
                for (dx, dy) in ((-1, 0), (1, 0), (0, -1)):
                    c.put(x + dx, y + dy, SAGE_DK)
                c.put(x, y, hexc('efe6c8'))
    for x0 in range(2, 320, 40):                                       # the dado's panels
        c.rect(x0 + 2, 68, x0 + 34, 69, shade(CREAM, 1.06))
        c.rect(x0 + 2, 68, x0 + 3, 90, shade(CREAM, 1.06))
        c.hline(x0 + 2, x0 + 34, 90, CREAM_DK)
        c.vline(x0 + 34, 68, 90, CREAM_DK)


def b_decor(c):
    # a framed geometric print + a snapshot of the family who ate here
    import wallart                                                                            # behind glass, a card mat, a thin black frame
    F.photo(c, 142, 30, 158, 44, [(hexc('e0c0a0'), hexc('3a2a1e'), hexc('d9662e'), 9), (hexc('d8b89a'), hexc('6a4a2a'), hexc('2f6a6a'), 10),
                                  (hexc('e8c8a8'), hexc('b08a50'), hexc('e8b83a'), 6)], frame=hexc('3a2718'))
    # the serving hatch to the kitchen: folding louvred doors open onto the dim kitchen beyond
    def _hatch(c):
        c.box(168, 28, 216, 62, hexc('efe8d6'), hexc('7a7262'))
        c.rect(170, 30, 214, 60, hexc('2e2c26'))
        c.rect(170, 30, 214, 32, hexc('1e1c18'))
        c.rect(182, 42, 202, 42, hexc('6a5a48')); c.hline(182, 202, 43, hexc('1c1a16'))                # a shelf of jars
        for (jx, h, col, lid) in ((185, 6, '8a7a4a', 'b84a3a'), (190, 5, '8a5a3a', 'a89868'), (195, 6, '6a7a5a', 'b84a3a'), (200, 5, '8a6a4a', 'a89868')):
            PR.jar(c, jx, 42, 2, h, shade(hexc(col), 0.86), lid=shade(hexc(lid), 0.8))
        c.vline(196, 43, 47, hexc('4a4a48')); K.ell(c, 196.5, 50.5, 3.4, 3.4, hexc('45453f')); K.ell(c, 196.5, 50.5, 2.2, 2.2, hexc('38382f'))      # a pan on a hook
        c.rect(170, 55, 214, 57, hexc('3a362e'))
        c.rect(168, 58, 216, 62, hexc('f2ede2'))                                                 # its sill
        c.hline(168, 216, 62, hexc('bdb4a0'))
        for (d0, d1) in ((171, 181), (203, 213)):
            c.rect(d0, 31, d1, 57, hexc('efe8d6'))
            for y in range(33, 56, 3):
                c.hline(d0 + 1, d1 - 1, y, hexc('c9bfa6'))
        PR.plate_stack(c, 189, 57, 4, 3, PLATE)                                                   # plates waiting on the sill to be carried through
    F.moved(c, _hatch, 28, 0)                                                                 # (240 px module: the hatch, the photo and the clock hang right of the balcony strip)
    # a sunburst clock over the sideboard — the furniture library's starburst clock (one drawing per thing)
    import furn_embed as FE
    FE.lay(c, 'clock_sunburst', 'brass', 250, 24, floor=False)


@persp
def b_floor(c):
    # honey-oak parquet, basket-woven in 16px blocks (repeats every 32)
    rows = [101, 104, 108, 113, 119, 126, 134, 144]
    oak, oak2, seam = hexc('c4a176'), hexc('b38d5f'), hexc('8a6a48')                       # round 47h: softer honey (the old c89a62 / b88852 was bright orange at saturation 0.55)
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for bx in range(0, 320, 16):
            flip = ((bx // 16) + r) % 2
            col = oak if flip else oak2
            c.rect(bx, y0, bx + 15, y1, col)
            if flip:
                for x in range(bx + 4, bx + 16, 4):
                    c.vline(x, y0 + 1, y1, shade(col, 0.9))
            else:
                for y in range(y0 + 1, y1, max(2, (y1 - y0) // 3)):
                    c.hline(bx + 1, bx + 15, y, shade(col, 0.9))
            c.vline(bx, y0, y1, seam)
        c.hline(0, 319, y0, shade(oak, 1.08))
        c.hline(0, 319, y1, seam)
    c.hline(0, 319, 100, shade(oak2, 0.5))
    c.dither(0, 101, 319, 102, hexc('1f1812', 90), 0.5)


def b_strip(c):
    setback(c, lambda l: F.moved(l, _drinks, 33, 0), depth=4, top=62, x_range=(45, 67), rake=1.0, plain_side=True)           # (240 px module: the balcony strip is design x 44..136; the cabinet is narrower so it stays left of the L window box)
    _pouffe_at(c)


def _drinks(c):
    # a mustard-lacquered drinks cabinet, its flap down, bottles inside
    out = hexc('6a4a18')
    c.shadow(23, 100, 16, 2, 100)
    c.box(11, 62, 34, 99, MUSTARD, out)
    c.hline(12, 33, 63, shade(MUSTARD, 1.15))
    c.rect(13, 64, 32, 81, hexc('2a1d14')); c.hline(13, 32, 64, hexc('1a110b')); c.hline(13, 32, 65, hexc('1a110b')); c.vline(13, 64, 81, hexc('1e140d')); c.vline(32, 64, 81, hexc('3a2a1c'))
    c.rect(14, 80, 31, 81, hexc('4a3424'))                                                    # the floor of it
    PR.bottle(c, 17, 81, hexc('3a5a3a'), hexc('e8dcc0'), h=14, r=2.4, shadow=False)
    PR.bottle(c, 23, 81, hexc('7a4a2a'), hexc('d8c088'), h=12, r=2.4, cap=hexc('b0453a'), shadow=False)
    PR.bottle(c, 29, 81, hexc('9ab0b0'), hexc('5a7aa0'), h=13, r=2.0, shadow=False)
    c.rect(12, 86, 33, 97, shade(MUSTARD, 0.96)); c.hline(12, 33, 86, shade(MUSTARD, 1.12)); c.hline(12, 33, 97, shade(MUSTARD, 0.7)); c.vline(33, 87, 97, shade(MUSTARD, 0.76)); c.vline(12, 87, 97, shade(MUSTARD, 1.1))
    c.rect(21, 90, 25, 90, F.BRASS); c.hline(21, 25, 91, shade(F.BRASS, 0.55))
    for y in range(82, 85):                                                                   # the drop flap, let down toward us on its stays
        k = (y - 82)
        c.hline(13 - k, 32 + k, y, shade(MUSTARD, 1.08 + 0.06 * k))
    c.hline(11, 34, 85, shade(MUSTARD, 0.72)); c.hline(12, 33, 86, shade(MUSTARD, 0.6))
    c.line(13, 74, 11, 82, hexc('b0a890')); c.line(32, 74, 34, 82, hexc('8a8470'))
    PR.tumbler(c, 25, 83, h=3, spirit=hexc('c07a2a'))                                          # poured, not drunk


def _pouffe_at(c):
    import furn_embed as FE
    FE.lay(c, 'pouf', 'teal', 91, 107)                                                        # a round velvet pouffe beside the cabinet (the library's own)


def b_furniture(c):
    # the round tulip table + chairs, rendered in 3D (owner round 21c — "flat and small"): one chair
    # pulled round behind, one on the left, one knocked over on its side — dinner didn't finish
    def _tbl(c):
        cx, base = 158, 118
        C3.draw_model(c, cx, 105, C3.tulip_chair(), 0, TULIP, srad=9)                              # behind the table
        C3.draw_model(c, cx, base, C3.tulip_table(), 0, TULIP, srad=26)
        # what was on the table: two places laid, a vase of tulips going over, a glass knocked down,
        # the wine running off the edge
        top = base - 24
        ware, glaze = hexc('cdb688'), hexc('9a5a2a')                                                # 70s stoneware
        PR.plate_down(c, 145, top - 2, 5.5, china=ware, band=glaze, cutlery='laid')
        PR.plate_down(c, 172, top + 1, 6.0, china=ware, band=glaze, food=True, cutlery='done')

    def _spilt(c):
        cx, base = 158, 118
        top = base - 24
        for (x, y, col) in ((163, top + 3, 'e8503a'), (160, top + 5, 'c0453a')):                    # dropped petals
            c.hline(x, x + 1, y, hexc(col)); c.put(x + 1, y + 1, shade(hexc(col), 0.6))
        wine = hexc('7a1f2c')
        PR.spill(c, 147, top + 5, 5.0, 1.3, wine)                                                   # a glass knocked over near the front edge, its wine over the side
        PR.glass_lying(c, 147, top + 4, wine=wine)
        c.vline(143, top + 6, top + 8, wine)
        PX.anim(143, top + 9, 'drip', 21, color='7a1f2c')                                          # still dripping
        PR.spill(c, 143, base + 4, 4.0, 1.4, wine)                                                 # a puddle below
    import furn_embed as FE
    F.moved(c, _tbl, 12, 0)
    PX.part(c, 'anchor_table_left', lambda l: FE.lay(l, 'vase_flowers', 'tulips', 164, 94, floor=False))      # a vase of tulips in the middle of it: searched, it goes over, across the plate
    F.moved(c, _spilt, 12, 0)                                                                # the table stands 12 px right of where it was (the chair that stood at its left went with the 80 px)
    fallen = C3.fall(C3.tulip_chair(), 'side', 8.0)
    C3.draw_model(c, 212, 121, fallen, 35, TULIP, shadow='footprint')                         # knocked over — behind the walking line (base row 121; owner round 45b)
    cx, base = 158, 118
    # a plate smashed on the floor by the fallen chair, a napkin dropped
    PR.plate_broken(c, 190, 135)
    PR.napkin_dropped(c, 226, 137)
    # a white-lacquered sideboard with a record player on the right (with depth)
    def _sb(c):
        fr = F.chest(c, 244, 294, 72, 100, LACQUER, drawers=2, open_row=1)
        PX.opens('anchor_right_lowerdrawers', *fr[1])
        c.rect(243, 72, 295, 73, hexc('b07a4a'))                                               # its teak edge
    tf = PX.TopFace(72, setback(c, lambda l: F.moved(l, _sb, -23, 0), depth=4, top=72, x_range=(220, 274), plain_side=True), rake=PX.TOP_RAKE)
    # on it, the furniture library's own things (one drawing per thing): a bowl of fruit, records in their sleeves, the record player still turning
    y = tf.rows()[-1]                                                                          # (nearest the room: the serving hatch's sill hangs just above, rows to 62)
    FE.lay(c, 'fruit_bowl', 'fresh', tf.x_at(224, y), y, floor=False)
    y = tf.row(0.30)
    for i, col in enumerate((hexc('2f4a63'), hexc('d9c24a'), hexc('c0453a'))):                  # each sleeve a hair of its own edge, the top one seen whole
        c.hline(238 + i % 2, 248 + i % 2, y - i, shade(col, 0.8))
    for k in range(3):
        c.hline(239 + k // 2, 249 + k // 2, y - 3 - k, hexc('c0453a'))
    c.hline(242, 246, y - 4, hexc('e8d8b0'))
    PX.swap(c, 'anchor_dining_record_player', lambda l, t: FE.lay(l, 'record_player', 'teak', 250, y + 1, floor=False, state=t), frames=3)      # searched, the arm is lifted off the record
    F.pendant(c, cx + 12, 22, 'orange', dome=True)                                           # a 70s dome pendant

B_ANCHORS = [('anchor_dining_drinks_cabinet', 56, 72, 'bp s'), ('anchor_dining_pouffe', 102, 97, 's'),
             ('anchor_table_left', 166, 90, ''), ('anchor_table_right', 186, 95, ''),
             ('anchor_dining_record_player', 258, 67, 'bp'),
             ('anchor_right_lowerdrawers', 253, 88, 'bp')]


# ============================================================================================
# C — formal
# ============================================================================================
def c_wall(c):
    F.wall_plain(c, hexc('3e4a5a'), hexc('2a3240'), hexc('2a1e18'), rail=hexc('b58f4a'), rail_y=16,
                 dado=hexc('4a3024'), dado_y=62)
    F.wall_motif(c, hexc('4a586a'), hexc('34404e'), y1=58)
    for x in range(0, 320, 32):                                                                # dado panels
        c.box(x + 4, 67, x + 27, 90, hexc('4a3024'), hexc('36221a'))
    F.ceiling_damp(c, 34, 70, 15, hexc('2a303a'), seed=46, rail=(16, 17))


def c_decor(c):
    F.moved(c, _c_portraits, 30, 0)                  # (240 px module: the portraits hang over the table, right of the balcony strip)


def _c_portraits(c):
    # three generations in oils (round 17: blank ovals read as nothing): grandfather, grandmother —
    # her canvas slashed — and their son
    gilt = hexc('b58f4a')
    for (x0, x1, sitter, bg, hair) in ((134, 156, 'old', hexc('4a4a3a'), hexc('c9c4bc')),
                                       (166, 188, 'woman', hexc('3e4a4a'), hexc('5a3a26')),
                                       (198, 220, 'man', hexc('4a3e34'), hexc('2a1e16'))):
        F.portrait(c, x0 + 2, 26, x1 - 2, 50, sitter=sitter, bg=bg, hair=hair, frame=gilt)
        mx = (x0 + x1) // 2
        c.line(x0 + 3, 24, mx, 18, shade(gilt, 0.55)); c.line(x1 - 3, 24, mx, 18, shade(gilt, 0.55))
    c.line(170, 30, 184, 48, hexc('1e1a16'))                                                  # one slashed
    c.line(171, 30, 185, 48, hexc('8a7a5a'))                                                  # the torn canvas edge


@persp
def c_floor(c):
    import living_room_variants as LV
    LV.parquet_floor(c, hexc('5a3a26'), hexc('4e321f'), hexc('33200f'))


def c_strip(c):
    # the china cabinet with depth (owner round 14): the library's own, 23 px wide so that it stays left of the window box (design x 72)
    from furn_living2 import china_cabinet
    p = {'fin': 'walnut', 'open': 0.0, 'w': 23}
    def _cab(k):
        PX.opens('anchor_dining_cabinet_cupboard', *china_cabinet(k, 45, 99, p))
    setback(c, _cab, depth=3, top=25, x_range=(44, 69), rake=1.0, plain_side=True)


def c_furniture(c):
    import furn_embed as FE
    FE.lay(c, 'clock_grandfather', 'mahogany', 140, 105, floor=False)
    PX.opens('anchor_dining_grandfather_clock', 143, 58, 156, 92)
    def _c_table(c):
        # the long table, high-backed chairs behind it, a candelabra
        HIGH = {'wood': hexc('4a2c1c'), 'seat': hexc('5a3622'), 'fab': hexc('6a2a2e')}
        for (x, yaw) in ((148, 180), (178, 180)):                                                # high-backs, backs to us
            C3.draw_model(c, x, 100, C3.dining_chair('high'), yaw, HIGH, srad=10)
        pass                                                                                       # (the toppled chair is drawn after the group moves, at its true place)   # (base row 121, behind the walking line — owner round 45b) the third, knocked flying — CLEAR of the table's legs (owner round 34) AND of the sideboard's step-up spot (owner round 36i: the player walked over it)
        F.table_front(c, 126, 206, 92, 120, F.WOOD, depth=6)                                       # (80 px wide: it was 110 — the 240 px module)
        # a linen runner down the middle, dragged askew at one end
        linen = hexc('d6d0bf')
        for (y, a, b_) in ((93, 138, 197), (94, 137, 199), (95, 136, 201), (96, 136, 203)):
            c.hline(a, b_, y, shade(linen, 1.04 if y < 95 else 0.96))
        c.hline(136, 203, 97, shade(linen, 0.72))
        for x in range(137, 203, 3):
            c.put(x, 96, shade(linen, 0.84))
        silver = hexc('b8bec2')
        # a DINNER LEFT MID-MEAL (owner round 20: "a broken cup and a puddle… says way more than four
        # generic cups in a row"): one plate still served, one shoved back, a chair's place bare, a wine
        # glass knocked over - the wine runs to the edge and still drips to the floor
        gold = hexc('c9a24a')
        PR.plate_down(c, 135, 95, 5.5, band=gold, food=True, cutlery='laid')
        PR.plate_down(c, 183, 94, 5.5, band=gold, cutlery='done')                                 # shoved back, empty
        # (the candelabra itself: after the table has moved to its place, below - it falls over when it is searched)
        c.hline(169, 174, 96, hexc('efe6cc')); c.hline(169, 174, 97, hexc('b0a68a')); c.put(175, 96, hexc('3a2a1a'))      # - lying on the runner
        PR.spill(c, 175, 98, 2.4, 0.8, BLOOD)                                                     # someone bled here
        wine = hexc('7a1f2c')
        PR.spill(c, 194, 97, 5.0, 1.2, wine)                                                      # the spill, to the edge
        PR.glass_lying(c, 193, 96, wine=wine)
        c.vline(191, 98, 103, wine); c.vline(192, 98, 100, shade(wine, 0.7))                      # down the apron
        PX.anim(191, 104, 'drip', fall=14, color='7a1f2c')
        PR.spill(c, 191, 119, 4.0, 1.2, wine)                                                     # the drip's pool below
    # a sideboard with the TEA SET — someone was pouring when it happened (round 20: it stood in a
    # tidy row): the tray pushed askew, the teapot's lid off beside it, one cup still on its saucer,
    # the sugar bowl tipped, the other cup on its side in its own spill (added after the setback, on
    # the top face) and its twin smashed on the floor
    def _sb(c):
        fr = F.chest(c, 250, 290, 72, 100, F.WOOD, drawers=2)
        PX.opens('anchor_right_upperdrawers', *fr[0])                                       # (40 px wide: it was 60 — the 240 px module)
    tf = PX.TopFace(72, setback(c, lambda l: F.moved(l, _sb, -18, 0), depth=4, top=72, x_range=(232, 273), plain_side=True), rake=PX.TOP_RAKE)
    _tea_things(c, tf)
    PX.settled(c)
    F.moved(c, _c_table, 37, 0)
    PX.part(c, 'anchor_dining_candelabra', lambda l: PR.candelabra(l, 197, 96, hexc('b8bec2'), arm=7, candles=((6, False), (2, False), (0, False))))      # burnt down unevenly, one guttered to a stub, the third knocked out
    #                                                               # the table stands 37 px right of where it was drawn (right of the clock's spot)
    HIGH = {'wood': hexc('4a2c1c'), 'seat': hexc('5a3622'), 'fab': hexc('6a2a2e')}
    C3.draw_model(c, 215, 121, C3.fall(C3.dining_chair('high'), 'side', -8.0), -30, HIGH, shadow='footprint')   # the third chair, knocked over (base row 121, behind the walking line — owner round 45b)
    F.flush_light(c, 207)                                                         # above the portraits

C_ANCHORS = [('anchor_dining_china_cabinet', 55, 52, 'bp s'), ('anchor_dining_cabinet_cupboard', 53, 86, 'bp s'),
             ('anchor_dining_grandfather_clock', 147, 70, 'bp'), ('anchor_table_left', 179, 95, ''),
             ('anchor_table_right', 232, 95, ''), ('anchor_dining_candelabra', 197, 86, ''),
             ('anchor_right_upperdrawers', 260, 80, 'bp')]


# ============================================================================================
# D — barricaded
# ============================================================================================
def d_wall(c):
    F.wall_plain(c, hexc('8a7a6a'), hexc('6a5a4a'), hexc('3e3026'), texture=hexc('7e6e5e'))
    F.ceiling_damp(c, 32, 78, 15, hexc('5a4a3a'), seed=47, runs=2)
    F.ceiling_damp(c, 212, 262, 9, hexc('5a4a3a'), seed=48)


def _board(c, x0, y0, x1, y1, th=4):
    """A rough board nailed across a gap: a parallelogram `th` rows thick from (x0, y0) to (x1, y1) — a lit top edge, a mid body with grain running along it, a shaded underside, a soft shadow
    thrown on the wall below, a nail head at each end with its own tiny shadow."""
    wood, lt, dk = hexc('8a6a44'), hexc('b8946a'), hexc('4e3822')
    n = max(abs(x1 - x0), 1)
    for i in range(n + 1):
        x = x0 + i
        y = y0 + int(round((y1 - y0) * i / float(n)))
        c.put(x, y + th + 1, hexc('000000', 52))                                              # the shadow it throws on the wall
        c.put(x, y + th + 2, hexc('000000', 26))
        for k in range(th):
            f = k / float(max(1, th - 1))
            col = lt if k == 0 else dk if k == th - 1 else (wood if (i // 5 + k) % 3 else shade(wood, 0.9))
            c.put(x, y + k, col)
        if i % 9 == 4:
            c.put(x, y + 1 + (i // 9) % 2, shade(wood, 0.78))                                   # a grain flake
    for (nx, ny) in ((x0 + 3, y0 + int(round((y1 - y0) * 3 / float(n)))), (x1 - 3, y1 - int(round((y1 - y0) * 3 / float(n))))):
        c.put(nx, ny + 1, hexc('b9bdbe')); c.put(nx, ny + 2, hexc('4a4c4e')); c.put(nx + 1, ny + 2, hexc('000000', 60))


def d_decor(c):
    # planks nailed across where something came through the plaster: the hole has depth (dark toward the middle, broken lath, a chipped plaster lip) and two boards with grain, edges and nails
    hole = [(150, 30), (172, 26), (180, 40), (170, 56), (152, 52)]
    c.poly(hole, hexc('2a2019'))
    for yy in range(28, 56):                                                              # darker toward the middle of the gap
        for xx in range(151, 180):
            if c.px[xx, yy][:3] == hexc('2a2019')[:3]:
                d = abs(xx - 166) / 14.0 + abs(yy - 41) / 16.0
                c.put(xx, yy, shade(hexc('2a2019'), 0.55 + 0.45 * min(1.0, d)))
    for (ly, la, lb) in ((36, 156, 176), (45, 154, 172)):                                  # a broken lath showing through
        c.hline(la, lb, ly, hexc('5a4630')); c.hline(la, lb, ly + 1, hexc('3a2e1e'))
    c.line(150, 30, 172, 26, hexc('d8d0c0')); c.line(172, 26, 180, 40, hexc('b8b0a0'))     # the plaster lip: chipped, lit on the top and the left edges
    c.line(180, 40, 170, 56, hexc('6a5e50')); c.line(170, 56, 152, 52, hexc('6a5e50')); c.line(152, 52, 150, 30, hexc('c8c0b0'))
    for (px_, py_) in ((148, 33), (147, 41), (182, 33), (181, 47), (160, 24)):   # plaster crumbs on the wall round it
        c.put(px_, py_, hexc('d8d0c0'))
    _board(c, 142, 32, 188, 36, 4)
    _board(c, 140, 44, 190, 48, 4)
    with PX.wall_mark(c):                  # a mark on the wall: it can run down behind the sideboard
        PR.hand_print(c, 196, 46, BLOOD, dark=BLOOD_DK, drag=14, seed=5)                      # a bloody hand, dragged down the wall (240 px module: right of the hole, over the table)


@persp
def d_floor(c):
    F.floor_planks(c, [hexc('5a4432'), hexc('523e2e'), hexc('604a36')], hexc('33261a'))


def d_strip(c):
    # a heap of broken chairs piled against the wall (bits to barricade with, pulled over in a panic), and a handbag dropped by whoever dragged them over, its things spilled beside it
    # (240 px module: the balcony strip is design x 44..136)
    PR.broken_chairs(c, 71, 100, F.WOOD[0], F.WOOD[1])
    PR.handbag(c, 100, 99)
    PR.spilled(c, 121, 100)


def d_furniture(c):
    # the table flipped onto its side across the room: its top faces us, its legs sticking straight
    # BACK toward the wall (round 17: they poked straight up like sticks) — seen from above, they
    # run in toward the vanishing point, and the tabletop's edge shows along the top
    def _d_table(c):
        x0, x1, top, base = 118, 214, 80, 121
        wood_top = shade(F.WOOD[0], 1.15)
        PR.chair_beyond(c, 160, 100, F.WOOD[0], F.WOOD[1], 'ladder', yaw=168)                     # a chair wedged behind it
        c.shadow((x0 + x1) // 2, base + 1, (x1 - x0) // 2 - 4, 3, 120)
        for lx in (x0 + 6, x1 - 10):                                                              # the legs, running back
            ax, ay = lx, top
            bx, by = _ipt(pp(160 + (lx - 160) / 1.21, 66, 5))
            c.poly([(ax, ay), (ax + 4, ay), (bx + 3, by), (bx, by)], F.WOOD[2])
            c.line(ax, ay, bx, by, shade(F.WOOD[2], 1.2))
            c.line(ax + 4, ay, bx + 3, by, F.WOOD[3])
            c.hline(bx, bx + 3, by, shade(F.WOOD[2], 1.25))                                        # the foot, end-on
        c.poly([(x0, top), (x1, top), (x1 - 2, top - 2), (x0 + 2, top - 2)], wood_top)             # the tabletop's edge
        c.hline(x0 + 2, x1 - 2, top - 2, F.WOOD[3])
        c.box(x0, top, x1, base, F.WOOD[0], F.WOOD[3])                                            # the underside of the top
        c.rect(x0 + 4, top + 4, x1 - 4, top + 7, F.WOOD[2])                                       # its apron rails
        c.rect(x0 + 4, base - 7, x1 - 4, base - 4, F.WOOD[2])
        for y in range(top + 10, base - 8, 5):
            c.hline(x0 + 2, x1 - 2, y, shade(F.WOOD[0], 0.9))
        for (x, y) in ((140, 94), (176, 100), (196, 90)):                                        # gouges, something clawed at it
            c.line(x, y, x + 6, y + 8, hexc('2a1a10'))
            c.line(x + 3, y, x + 9, y + 8, hexc('2a1a10'))
        K.ell(c, 160.5, 103.5, 5.2, 3.0, BLOOD_DK); K.ell(c, 163.5, 101.5, 2.4, 1.6, BLOOD_DK)      # blood against it, run down
        for (x, n) in ((157, 13), (160, 7), (163, 4)):
            c.vline(x, 106, 106 + n, BLOOD); c.put(x, 107 + n, BLOOD_DK)
    F.moved(c, _d_table, 20, 0)                                                              # (240 px module: the table stands 20 px right of where it was, clear of the balcony strip)
    # a MATTRESS dragged off a bed and propped against the wall (the planks that leaned beside it went with the 80 px): its top against the wall, its foot out on the floor
    _leaning_mattress(c, 243, 260, 30, 100)
    PR.hammer(c, 235, 122)                                                      # the hammer, dropped at the table's foot


def _leaning_mattress(c, wx0, wx1, wtop, wbot, lean=6, thick=4):
    """A mattress stood on end and leaned on the wall: its back top against the wall, its foot `lean`
    px out on the floor, `thick` px thick. We see its striped TICKING front, its left side (the room's
    middle is to the left) and a sliver of its top — buttons in rows, a stain, a sag."""
    tick, tick_st, side = hexc('d8d0bc'), hexc('9aa8b8'), hexc('a8a090')
    btl, btr = _ipt(pp(wx0, wtop, 0)), _ipt(pp(wx1, wtop, 0))
    ftl, ftr = _ipt(pp(wx0, wtop + 1, thick)), _ipt(pp(wx1, wtop + 1, thick))
    fbl, fbr = _ipt(pp(wx0, wbot, lean + thick)), _ipt(pp(wx1, wbot, lean + thick))
    bbl = _ipt(pp(wx0, wbot, lean))
    c.shadow((fbl[0] + fbr[0]) // 2, fbl[1] + 1, (fbr[0] - fbl[0]) // 2 + 3, 2, 110)
    c.poly([btl, ftl, fbl, bbl], side)                                          # its left side
    for t in (0.25, 0.5, 0.75):                                                 # the side's quilting seam
        c.put(int(round(ftl[0] + (fbl[0] - ftl[0]) * t)) - 1, int(round(ftl[1] + (fbl[1] - ftl[1]) * t)), shade(side, 0.8))
    c.poly([btl, btr, ftr, ftl], shade(tick, 1.08))                            # a sliver of its top
    c.poly([ftl, ftr, fbr, fbl], tick)                                          # the front
    rows = fbl[1] - ftl[1]
    for k in range(1, 7):                                                       # ticking stripes, in perspective
        u = k / 7.0
        a_ = (ftl[0] + (ftr[0] - ftl[0]) * u, ftl[1])
        b_ = (fbl[0] + (fbr[0] - fbl[0]) * u, fbl[1])
        c.line(int(round(a_[0])), int(round(a_[1])), int(round(b_[0])), int(round(b_[1])), tick_st)
    for r in range(1, 5):                                                       # tufted buttons in rows
        v = r / 5.0
        for k in (1, 3, 5):
            u = k / 6.0
            x = ftl[0] + (ftr[0] - ftl[0]) * u + ((fbl[0] - ftl[0]) + ((fbr[0] - fbl[0]) - (ftr[0] - ftl[0])) * u) * v
            y = ftl[1] + rows * v
            c.put(int(round(x)), int(round(y)), shade(tick, 0.6))
    sx, sy = (ftl[0] + ftr[0]) // 2 + 2, ftl[1] + 36                            # a dried stain, tide-marked
    F.floor_stain(c, sx, sy, 6.0, 9.0, hexc('a08a58'), seed=3)
    c.line(ftl[0], ftl[1], fbl[0], fbl[1], shade(side, 0.7))                   # outline
    c.line(ftr[0], ftr[1], fbr[0], fbr[1], shade(tick, 0.62))
    c.line(fbl[0], fbl[1], fbr[0], fbr[1], shade(tick, 0.55))
    c.line(btl[0], btl[1], btr[0], btr[1], shade(tick, 0.7))


D_ANCHORS = [('anchor_dining_broken_chairs', 64, 86, 'bp s'), ('anchor_dining_handbag', 109, 91, 'bp s'),
             ('anchor_dining_behind_table', 188, 90, ''), ('anchor_table_right', 224, 110, ''),
             ('anchor_dining_mattress', 254, 64, 'bp'), ('anchor_dining_hammer', 243, 118, '')]


# ============================================================================================
# E — a birthday party, abandoned
# ============================================================================================
PARTY = [hexc('d86a5a'), hexc('5a8ac0'), hexc('e6c24a'), hexc('6aa06a'), hexc('b07ab8')]


def e_wall(c):
    F.wall_plain(c, hexc('d9c9a0'), hexc('a8986e'), hexc('6a5438'), rail=hexc('8a6443'), rail_y=64)
    F.wall_motif(c, hexc('c9b98e'), hexc('b0a078'), y1=60)
    c.rect(0, 66, 319, 93, hexc('b9a880'))
    F.ceiling_damp(c, 34, 72, 12, hexc('8a7a50'), seed=49)


def e_decor(c):
    # bunting strung across the wall, a hand-painted banner, a few balloons gone soft
    PR.bunting(c, 142, 258, 18, 8, PARTY)                                         # (240 px module: right of the balcony strip, left of the edge)
    import wallart as WA                                                         # the banner: a sheet of paper (grain, a soft light-to-shade gradient, a curling corner) taped at both ends, hand-painted
    WA.sheet(c, 140, 34, 218, 44, hexc('efe8d8'), seed=3, fold=None, curl='br', grain=0.05)
    WA.tape(c, 140, 33, 6, 3, 0); WA.tape(c, 213, 33, 6, 3, 0)
    word = 'HAPPY BIRTHDAY'
    x = 140 + (79 - F.text3_width(word)) // 2
    for i, ch in enumerate(word):
        g = F.FONT3.get(ch, F.FONT3[' '])
        F.text3(c, x, 37, ch, PARTY[i % len(PARTY)] if ch != ' ' else PARTY[0])
        x += len(g[0]) + 1


@persp
def e_floor(c):
    F.floor_carpet(c, hexc('8a5a4a'), hexc('9a6a58'), hexc('7a4a3c'), worn=hexc('a07060'))


def e_strip(c):
    # (the gift table + the torn box are FRONT-LAYER pieces — drawn above the runtime window, e_front_strip below)
    pass


# --- the gift table: a small pine table in true perspective, the presents stacked on it ---------------------
G_TOP = 72.0            # wall y of the gift table's top surface (a tall little table: the stack reaches the window's sill)


STRIP_DX = 15           # (240 px module: the stack stands in front of the left window, whose box is now design x 72..116)


def e_front_strip(c):
    F.moved(c, _e_front_strip, STRIP_DX, 0)


def _e_front_strip(c):
    """The presents, owner round 36e: SMALLER (they were huge), on a TABLE, standing in front of the left wall's window — a
    stack reaching up across the window's lower pane — and the torn-open box on the floor under the table. Drawn in the FRONT
    layer so the window sits behind them (it is only there when this slot has no balcony, exactly when the strip shows)."""
    P3.table3d(c, 54, 104, 6, 17, G_TOP, F.PINE[0], F.PINE[1], F.PINE[2], F.PINE[3])
    # (wall x0, x1, height, d0, d1, paper, ribbon, y_base) — bottom row, then a second layer, then the top one
    top = G_TOP
    P3.gift(c, 59, 72, top, 7, 8, 15, PARTY[1], PARTY[2])
    P3.gift(c, 75, 86, top, 5, 9, 16, PARTY[0], PARTY[3])
    P3.gift(c, 89, 99, top, 6, 8, 14, PARTY[4], PARTY[2])
    P3.gift(c, 61, 70, top - 7, 6, 9, 14, PARTY[2], PARTY[0])
    P3.gift(c, 77, 85, top - 5, 4, 10, 15, PARTY[3], PARTY[4])
    P3.gift(c, 63, 69, top - 13, 5, 10, 13, PARTY[0], PARTY[2])
    # balloons tied to the stack, drifting up across the window's glass behind them
    _balloon(c, 60, 36, PARTY[4], 59, tie=56)
    _balloon(c, 71, 29, PARTY[1], 59, tie=58)
    P3.torn_box(c, 74, 88, 9, 17, 100.0, 9.0, PARTY[3], shade(PARTY[3], 0.62), hexc('9cc89c'), hexc('efe8d8'))


# --- the party table ---------------------------------------------------------------------------------------
T_X0, T_X1, T_D0, T_D1, T_TOP = 123.0, 199.0, 8.0, 20.0, 75.0
PARTY_DX = 25           # (240 px module: a shorter table 25 px right, clear of the balcony strip and of the sideboard; the head and end chairs went)
CLOTH, CLOTH_DK = hexc('efe8d8'), hexc('cfc6b0')


def _e_balloons(c):
    # balloons TIED to the chair backs (round 17: their strings ended in mid-air; round 23: drawn in FRONT of the chairs,
    # the string knotted round the top rail instead of vanishing behind it). The LEFT one is part of the room; the cluster
    # over the right-hand chair is a front-layer piece (e_front) so it can drift across the window beside it.
    for (x, y, col, top) in ((136, 55, PARTY[1], 70),):
        _balloon(c, x, y, col, top)


def _balloon(c, x, y, col, top, tie=None):
    PR.balloon(c, x, y, col, (tie if tie is not None else x, top), seed=x)
    tx = tie if tie is not None else x
    c.put(tx - 1, top, hexc('b4aa92')); c.put(tx + 1, top, hexc('8a8270'))                      # tied round the rail


def e_front(c):
    # a bunch of balloons rising off the right-hand chair — the last one drifts out over the window on that side
    for (x, y, col) in ((201 + PARTY_DX, 57, PARTY[0]), (210 + PARTY_DX, 50, PARTY[2]), (218 + PARTY_DX, 42, PARTY[3])):
        _balloon(c, x, y, col, 70, tie=201 + PARTY_DX)


def _party(c):
    # the party table out in the room: a cake with the candles burnt down, paper plates, hats
    PINEP = {'wood': hexc('b58a55'), 'seat': hexc('c9a06a')}
    mdl = C3.dining_chair('spindle')
    for (x, yaw) in ((136, 168), (171, 198), (201, 184)):                                    # spindle-backs round the table, none square-on
        C3.draw_model(c, x, 100, mdl, yaw, PINEP, srad=10)
    _e_balloons(c)
    t = P3.table3d(c, T_X0, T_X1, T_D0, T_D1, T_TOP, F.PINE[0], F.PINE[1], F.PINE[2], F.PINE[3],
                   cloth=CLOTH, cloth_dk=CLOTH_DK, hem=13)
    top = T_TOP
    for xw in range(128, 196, 8):                                                  # a paper cloth, printed (dots in perspective)
        for dd in (10.5, 14.5, 18.5):
            px, py = P3.scr(xw + (4 if dd == 14.5 else 0), top, dd)
            c.put(px, py, PARTY[(xw // 8 + int(dd)) % len(PARTY)])
        px, py = P3.scr(xw, top + 4.5, T_D1 + 1.2)
        c.put(px, py, PARTY[(xw // 8) % len(PARTY)])
    # plates + the hats left on them
    P3.disc(c, 137, top, 13.5, 6.0, hexc('efe8d8'), edge=hexc('c3beb0'))                       # (its hat: _first_hat, which falls over when the table is searched)
    for (xw, dd, col, dk) in ((150, 17.0, PARTY[1], shade(PARTY[1], 0.7)),
                              (187, 12.5, PARTY[3], shade(PARTY[3], 0.7)), (199, 16.5, PARTY[4], shade(PARTY[4], 0.7))):
        P3.disc(c, xw, top, dd, 6.0, hexc('efe8d8'), edge=hexc('c3beb0'))
        P3.cone(c, xw, top, 10.0, dd, 3.6, col, dk, stripe=hexc('efe8d8'), pom=PARTY[2])
    # paper cups
    for (xw, dd) in ((159, 18.0), (178, 11.5)):
        P3.cyl(c, xw, top, 4.5, dd, 2.3, hexc('efe8d8'), hexc('f8f4ea'), hexc('d0c8b4'), rim=hexc('b8b0a0'))
        c.hline(*(lambda b: (b[0] - 2, b[0] + 2, b[1] - 2))(P3.scr(xw, top, dd)), PARTY[1])
    # the cake: a plate, a pink-iced sponge with a slice cut from it, candles burnt down
    cx_, cd = 166.0, 14.0
    P3.disc(c, cx_, top, cd, 11.5, hexc('efe8d8'), edge=hexc('c3beb0'))
    bx, by, ty, rx, ry = P3.cyl(c, cx_, top - 0.4, 7.0, cd, 8.4, hexc('d98aa0'), hexc('f4d6de'), hexc('b86880'), rim=hexc('f0d0dc'))
    for xx in range(int(bx - rx) + 1, int(bx + rx), 2):                            # the icing's drips down the side
        c.put(xx, int(ty + ry * 0.6) + 2, hexc('f0d0dc'))
    # the slice cut out of the front-right: sponge showing on the cut faces
    c.poly([(bx, ty + 1), (bx + rx, ty + 1), (bx + rx - 1, by + 1), (bx + 1, by + ry * 0.7)], hexc('8a5a3a'))
    c.poly([(bx, ty + 1), (bx + rx, ty + 1), (bx + rx * 0.6, ty + ry * 0.8)], hexc('c89a68'))
    c.hline(int(bx + 1), int(bx + rx - 1), int((ty + by) / 2), hexc('e8d8c0'))        # the cream layer
    for k, (ox, oy) in enumerate(((-4, -0.4), (-1.5, 0.5), (1, -0.5), (-6.5, 0.4))):  # four candles, burnt to stubs
        px, py = int(round(bx + ox)), int(round(ty + oy))
        c.vline(px, py - 3, py, PARTY[(k * 2 + 1) % 5])
        c.put(px, py - 4, hexc('3a2a1a'))
    # the blood on the cloth + a dropped knife
    s_ = P3.disc(c, 193.0, top, 15.5, 4.2, BLOOD)
    P3.disc(c, 196.0, top, 16.5, 2.2, BLOOD_DK)
    P3.knife(c, 188.0, top, 17.0, ang=0.5)
    # the toppled chair, clear of the table's legs (owner round 36e: a leg was clipping into it) and CLEAR OF THE WALKING LINE (owner round 45b:
    # at base row 131 it lay across the lane, so a player standing at it looked to be clipping through — 'the chair is way too close').
    # Its base is row 121, eight rows behind the lane (129): the player walks in front of it, and a body on the lane lies in front of it too.
    C3.draw_model(c, 175, 121, C3.fall(mdl, 'side', 8.0), 40, PINEP, shadow='footprint')


def _tea_things(c, tf):
    """What was going on when they left the table (round 59: drawn ON the sideboard's top with the shared things: as flat marks they were one heap of cream and grey, and the tray's silver lay
    along the front edge): the silver tray pushed askew with its teapot, the sugar tipped over on it, a cup on its side and the coffee gone over the edge."""
    silver, china = SILVER, hexc('e6ddc8')
    coffee, coffee_lt = hexc('3a2010'), hexc('7a5030')
    y = tf.row(0.45)
    x = tf.x_at(262, y)
    PR.tray(c, x, y, 10.0, 2.6, silver)
    PR.teapot(c, x - 6, y + 1, silver)
    y = tf.row(0.30)
    PR.sugar_tipped(c, tf.x_at(247, y), y, silver)
    y = tf.row(0.25)
    front = tf.rows()[-1]
    x = tf.x_at(236, y)
    for (yy, a, b) in ((y, x - 3, x + 2), (y + 1, x - 5, x + 4), (front, x - 4, x - 1)):       # the spill, from its mouth to the edge
        if yy <= front:
            c.hline(a, b, yy, coffee)
    c.put(x - 2, y, coffee_lt); c.put(x - 3, min(front, y + 1), coffee_lt)
    PR.cup_lying(c, x + 1, y, china, coffee)
    c.vline(x - 3, front + 1, front + 11, coffee); c.vline(x - 2, front + 1, front + 7, hexc('5a3418'))      # run down the front
    PX.anim(x - 3, front + 12, 'drip', fall=104 - (front + 12), color='4a2c16')
    K.ell(c, x - 2, 104.5, 6.5, 1.6, coffee); c.put(x - 5, 104, coffee_lt); c.put(x, 104, coffee_lt)               # a puddle on the boards,
    shard, shard_dk = hexc('c8bea8'), hexc('7e7662')                                           # the cup's twin smashed in it
    for (sx, sy, sw) in ((x + 3, 104, 2), (x + 6, 106, 1), (x - 7, 106, 1)):
        c.hline(sx, sx + sw, sy, shard); c.put(sx, sy + 1, shard_dk)
    c.put(x + 9, 104, shard_dk); c.put(x + 10, 103, shard); c.put(x + 10, 105, shard_dk)       # its snapped-off handle


def _first_hat(c):
    P3.cone(c, 137, T_TOP, 10.0, 13.5, 3.6, PARTY[0], shade(PARTY[0], 0.7), stripe=hexc('efe8d8'), pom=PARTY[2])


def e_furniture(c):
    F.moved(c, _party, PARTY_DX, 0)
    PX.part(c, 'anchor_table_left', lambda l: F.moved(l, _first_hat, PARTY_DX, 0))
    # a sideboard with a cassette player (240 px module: a narrower chest against the right wall, the boombox on it)
    def _sb(c):
        fr = F.chest(c, 244, 274, 72, 100, F.PINE, drawers=2, open_row=0)
        PX.opens('anchor_right_upperdrawers', *fr[0])
    tf = PX.TopFace(72, setback(c, _sb, depth=4, top=72, x_range=(243, 275), plain_side=True), rake=PX.TOP_RAKE)
    y = tf.row(0.45)
    PR.boombox(c, tf.x_at(273, y) - 21, y)                                                     # the party's boombox (the library's own)
    y = tf.row(0.2)
    x = tf.x_at(247, y)
    K.contact_shadow(c, x, y + 0.5, 4, 1.0, 90)
    K.frustum(c, x, y - 3, y - 1, 3.8, 2.4, hexc('c0453a'), ry_t=1.2, ry_b=0.9, inner=hexc('7a2a22'))      # a bowl of crisps, heaped
    for (dx, dy, col) in ((-2, -4, 'e8b83a'), (-1, -5, 'f0cf6a'), (0, -4, 'd89a2a'), (1, -5, 'e8b83a'), (2, -4, 'f0cf6a'), (0, -6, 'e8b83a')):
        c.put(int(x) + dx, y + dy, hexc(col))
    F.flush_light(c, 160)

E_ANCHORS = [('anchor_dining_presents', 66 + STRIP_DX, 77, 's'), ('anchor_dining_torn_box', 82 + STRIP_DX, 114, 's'),
             ('anchor_table_left', 140 + PARTY_DX, 90, ''), ('anchor_dining_cake', 166 + PARTY_DX, 86, ''),
             ('anchor_table_right', 192 + PARTY_DX, 90, ''), ('anchor_right_upperdrawers', 259, 82, 'bp')]

FRONTS = {'e': (e_front, e_front_strip)}


VARIANTS = {
    'b': ('dining_room_b', 62, (b_wall, b_decor, b_floor, b_furniture, b_strip), B_ANCHORS),
    'c': ('dining_room_c', 63, (c_wall, c_decor, c_floor, c_furniture, c_strip), C_ANCHORS),
    'd': ('dining_room_d', 64, (d_wall, d_decor, d_floor, d_furniture, d_strip), D_ANCHORS),
    'e': ('dining_room_e', 65, (e_wall, e_decor, e_floor, e_furniture, e_strip), E_ANCHORS),
}


# which wall's window box each variant keeps bare: the balcony strip is on the left, so a dining room's window is on the left (docs/MODULE_WIDTH.md)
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
        ff, fs = FRONTS.get(v, (None, None))
        finish_module(name, 'dining_room', seed, bare, floor, build, anchors, strip_fn=strip, front_fn=ff, front_strip_fn=fs, window=WINDOW_SIDE.get(v, 'L'))

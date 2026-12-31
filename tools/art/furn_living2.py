"""THE LIVING ROOM, part two: the sideboard + the TVs, open shelving, the milk-crate cubes, the piano, the china cabinet and the hearth (owner round 47f). See furn_living.py."""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import furn as F
import furnlib as FL
import propkit as K
from furnlib import piece
from furn_case import _book
import pixlib
from pixlib import hexc, shade, mix

BRASS, BRASS_LT = hexc('b89a48'), hexc('e4cc78')

FIN = {
    'teak': dict(body='9a6234', lt='c08a52', dk='5e3a1e', out='2e1c10', handle='c8a050'),
    'walnut': dict(body='5e3a2a', lt='84553e', dk='36201a', out='1c100c', handle='c8a050'),
    'cream': dict(body='d6ceb4', lt='ece6d0', dk='aaa28a', out='5e5846', handle='8a8a84'),
    'oak': dict(body='b08a58', lt='d2aa72', dk='7a5a34', out='3e2a14', handle='4a3a2a'),
}
FIN_C = {k: {kk: hexc(vv) for kk, vv in v.items()} for k, v in FIN.items()}


def _slab_door(c, x0, y0, x1, y1, f, hinge='left', opens=None):
    """A cupboard door: a lit slab with a thin dark joint, its handle away from the hinge. `opens`: the one that swings open when the piece is searched, and what is behind it (tools/art/openables.py)."""
    if opens:
        pixlib.front(x0, y0, x1, y1, kind='door_h', hinge=hinge[0], swing=0.30, cavity=opens)
    c.rect(x0, y0, x1, y1, f['body'])
    c.hline(x0, x1, y0, f['lt'])
    c.vline(x0, y0, y1, shade(f['lt'], 0.95))
    c.hline(x0, x1, y1, f['dk'])
    c.vline(x1, y0, y1, f['dk'])
    hx = x1 - 3 if hinge == 'left' else x0 + 2
    c.vline(hx, (y0 + y1) // 2 - 2, (y0 + y1) // 2 + 2, f['handle'])
    c.put(hx, (y0 + y1) // 2 - 2, BRASS_LT)


# ================================================================================================================================ the sideboard
@piece('sideboard', 66, 28, 'wall', rooms={'living_room': 7, 'dining_room': 7}, styles={'mid': 8, 'parlour': 3, 'cosy': 2, 'formal': 4, 'family': 4, 'diner': 5, 'party': 6}, tags=('storage', 'sideboard'), depth=5,
       variants={'teak': {'fin': 'teak', 'for': ['mid', 'diner']}, 'walnut': {'fin': 'walnut', 'for': ['parlour', 'formal']}, 'cream': {'fin': 'cream', 'for': ['cosy', 'family', 'party']},
                 'oak': {'fin': 'oak', 'for': ['cosy', 'family', 'formal', 'party']}},
       slots=({'id': 'top', 'dx0': 4, 'dx1': 62, 'dy': -26, 'top': True, 'kinds': ('lamp', 'small', 'tv', 'big')},),
       anchors=({'name': 'sideboard', 'dx': 50, 'dy': -12}, {'name': 'sideboard_drawers', 'dx': 33, 'dy': -14}), opens={'kind': 'door_h', 'frames': 3, 'anchor': 'sideboard'}, feet=(105, 108),
       note='a long sideboard on tapered legs: a cupboard each end and three drawers between, brass pulls, a lipped top; the right-hand door swings open when searched')
def sideboard(c, ox, oy, p):
    f = FIN_C[p['fin']]
    x0, x1 = ox + 1, ox + 64
    top, body_b = oy - 26, oy - 6
    c.shadow((x0 + x1) // 2, oy + 1, 35, 2, 100)
    for lx in (x0 + 3, x1 - 5):                                                                  # the legs: tapered, splayed a pixel
        for k in range(6):
            c.hline(lx + (0 if k < 3 else 1) - (1 if lx < ox + 30 else 0), lx + 1 + (0 if k < 3 else 0), oy - 5 + k, f['dk'] if k % 2 else shade(f['dk'], 1.15))
    c.rect(x0, top + 3, x1, body_b, f['out'])                                                    # the carcass
    c.rect(x0 + 1, top + 3, x1 - 1, body_b - 1, shade(f['dk'], 0.92))
    c.rect(x0 - 1, top, x1 + 1, top + 2, f['lt'])                                                # the lipped top
    c.hline(x0 - 1, x1 + 1, top, shade(f['lt'], 1.25))
    c.hline(x0 - 1, x1 + 1, top + 2, f['body'])
    c.hline(x0 - 1, x1 + 1, top + 3, f['out'])
    ya, yb = top + 5, body_b - 2
    _slab_door(c, x0 + 1, ya, x0 + 20, yb, f, 'right')                                      # left cupboard
    for k in range(3):                                                                           # three drawers between
        y0 = ya + k * 5
        c.rect(x0 + 22, y0, x1 - 22, y0 + 4, f['body'])
        c.hline(x0 + 22, x1 - 22, y0, f['lt'])
        c.hline(x0 + 22, x1 - 22, y0 + 4, f['dk'])
        c.hline(ox + 30, ox + 36, y0 + 2, f['handle'])
        c.put(ox + 30, y0 + 2, BRASS_LT)
    _slab_door(c, x1 - 20, ya, x1 - 1, yb, f, 'left', opens='cupboard')                                         # right cupboard (opens)
    c.hline(x0, x1, body_b, f['dk'])
    for k in range(4):                                                                           # the grain
        c.hline(x0 + 2 + k * 14, x0 + 6 + k * 14, top + 1, shade(f['lt'], 0.86))


# ================================================================================================================================ the TVs
@piece('tv_crt', 26, 28, 'top', rooms={'living_room': 6}, styles={'mid': 8, 'cosy': 1, 'parlour': 0.4}, tags=('tv',), on=('tv',), limit=1,
       variants={'wood': {'case': '8a5a34', 'for': ['mid', 'cosy']}, 'white': {'case': 'd8d2c0', 'for': ['mid']}, 'black': {'case': '2a2a2e', 'for': ['mid', 'cosy']}},
       anchors=({'name': 'tv', 'dx': 13, 'dy': -11, 'top': True},), opens={'kind': 'screen_off', 'frames': 1, 'anchor': 'tv'},
       anims=({'kind': 'static', 'dx': 4, 'dy': -15, 'w': 13, 'h': 11, 'color': 'c8d4d0', 'top': True},),
       note='a small CRT television on a cabinet case with rabbit-ear aerials: a curved glass with a glare, two knobs and a speaker grille; its live picture is snow, and goes dark when it is searched')
def tv_crt(c, ox, oy, p):
    case = hexc(p['case'])
    on = p['open'] <= 0.001
    L = K.Layer(c)
    lc = L.c
    cx = ox + 11
    c.shadow(cx + 2, oy, 14, 1.6, 100)
    for ex, ey in ((-1, 0), (1, 0)):                                                             # rabbit ears
        lc.line(cx + 1, oy - 20, cx + 1 + ex * 7, oy - 27, hexc('b8bcc0'))
    K.slab(lc, ox + 1, oy - 18, ox + 23, oy - 1, case, d=2, top=shade(case, 1.22))
    lc.rect(ox + 3, oy - 16, ox + 17, oy - 4, shade(case, 0.55))                                # the bezel
    glass = hexc('2a3a38') if on else hexc('1a1e1e')
    lc.rect(ox + 4, oy - 15, ox + 16, oy - 5, glass)
    lc.hline(ox + 4, ox + 16, oy - 15, shade(glass, 1.6))
    lc.vline(ox + 4, oy - 15, oy - 5, shade(glass, 1.3))
    for k in range(3):                                                                           # the glare
        lc.put(ox + 6 + k, oy - 13 + k // 2, hexc('9aaaa6') if on else hexc('4a5a58'))
    for ky in (oy - 14, oy - 11):                                                                # two knobs and a grille on the right
        lc.rect(ox + 19, ky, ox + 20, ky + 1, hexc('b8b0a0'))
    for gy in range(oy - 8, oy - 3, 2):
        lc.hline(ox + 19, ox + 21, gy, shade(case, 0.5))
    lc.put(ox + 3, oy - 3, hexc('d8483a') if on else hexc('3a1a18'))
    for fx in (ox + 3, ox + 20):
        lc.rect(fx, oy, fx + 1, oy, shade(case, 0.4))
    L.flush()


@piece('tv_wall', 42, 28, 'decor', rooms={'living_room': 6}, styles={'squat': 8}, tags=('tv',), limit=1, wall_y=(26, 36),
       variants={'black': {}}, anims=({'kind': 'tv', 'dx': 3, 'dy': 3, 'w': 36, 'h': 20, 'color': 'c8d4d0'},),
       note='a big flat-screen on the wall: a thin bezel, the black glass with a diagonal glare, a standby light, the cable hanging down behind — its picture is the struck-TV detail: snow, flashes, a crack')
def tv_wall(c, ox, oy, p):
    import wall_art3d
    wall_art3d.tv_wall(c, ox, oy, p)


# ================================================================================================================================ open shelving
FL.SIDE_COLOURS['shelving_open'] = lambda p: '%02x%02x%02x' % tuple(FIN_C[p['fin']]['body'][:3])          # its uprights are lit, its cupboard is not: the side is one board


@piece('shelving_open', 34, 64, 'wall', rooms={'living_room': 6, 'study': 5}, styles={'mid': 8, 'lodge': 1}, tags=('books', 'storage'), depth=6,
       variants={'teak': {'fin': 'teak', 'seed': 4}, 'oak': {'fin': 'oak', 'seed': 9}},
       slots=({'id': 'top', 'dx0': 4, 'dx1': 30, 'dy': -62, 'top': True, 'kinds': ('small', 'lamp')},),
       anchors=({'name': 'shelving_upper', 'dx': 17, 'dy': -44}, {'name': 'shelving_records', 'dx': 17, 'dy': -17}), feet=(105, 108),
       note='mid-century open shelving: a teak frame with three open shelves — books, an orange vase and a bust, a rack of vinyl records — over a closed cupboard on tapered legs')
def shelving_open(c, ox, oy, p):
    f = FIN_C[p['fin']]
    rng = random.Random(p['seed'])
    x0, x1 = ox + 1, ox + 32
    top, base = oy - 62, oy
    c.shadow((x0 + x1) // 2, base + 1, 18, 2, 100)
    c.rect(x0 - 1, top, x1 + 1, base - 5, f['out'])
    c.rect(x0 + 1, top + 2, x1 - 1, base - 18, shade(f['dk'], 0.5))                              # the dark back
    for sx0, sx1, lit in ((x0, x0 + 1, True), (x1 - 1, x1, False)):                              # uprights
        c.rect(sx0, top + 1, sx1, base - 6, f['body'])
        c.vline(sx0, top + 1, base - 6, f['lt'] if lit else f['dk'])
    c.rect(x0 - 1, top, x1 + 1, top + 2, f['lt'])                                                # the top board
    c.hline(x0 - 1, x1 + 1, top, shade(f['lt'], 1.25))
    c.hline(x0 - 1, x1 + 1, top + 2, f['dk'])
    shelves = (top + 15, top + 28)                                                               # (round 59: they stood at 21 and 38, which left the records a bay four rows high)
    bays = ((top + 3, shelves[0] - 1), (shelves[0] + 2, shelves[1] - 1), (shelves[1] + 2, base - 19))
    for sy in shelves + (base - 18,):
        c.rect(x0, sy, x1, sy + 1, f['body'])
        c.hline(x0, x1, sy, f['lt'])
        c.hline(x0, x1, sy + 2, shade(f['dk'], 0.6))
    ya, yb = bays[0][0], bays[0][1]                                                              # top bay: books, a vase, a bust
    x = x0 + 2
    for w in (2, 3, 2, 3):
        h = rng.randint(8, 11)
        _book(c, x, yb, w, h, rng.choice(F.BOOKS), rng)
        x += w
    vx = x1 - 9                                                                                  # an orange glass vase: a round belly, a neck, a flared lip, the light through it
    for (dy, r) in ((0, 2), (-1, 3), (-2, 4), (-3, 4), (-4, 4), (-5, 3), (-6, 2), (-7, 1), (-8, 1), (-9, 2)):
        for dx in range(-r, r + 1):
            u = (dx + 0.5) / (r + 0.8)
            c.put(vx + dx, yb + dy, shade(hexc('d8803a'), (1.16 if u < -0.35 else 1.02 if u < 0.25 else 0.80 if u < 0.7 else 0.58) * (0.72 if dy == 0 else 1.0)))
    c.put(vx - 2, yb - 4, hexc('fbd8a8')); c.put(vx - 2, yb - 3, hexc('f4b87a')); c.hline(vx - 1, vx + 1, yb - 9, shade(hexc('d8803a'), 0.5))
    ya, yb = bays[1][0], bays[1][1]                                                              # middle bay: a plant and a framed photo, a few lying books
    px, pot = x0 + 8, hexc('d2c4ac')                                                             # a trailing plant in its pot, a vine over the shelf's edge
    for dy in range(5):
        r = 3 if dy < 3 else 2 if dy == 3 else 3
        for dx in range(-r, r + 1):
            c.put(px + dx, yb - 4 + dy - (0 if dy < 4 else 0), shade(pot, (1.14, 1.06, 0.92, 0.72)[min(3, max(0, (dx + r) * 4 // (2 * r + 1)))] * (0.7 if dy == 4 else 1.0)))
    greens = [hexc('2f6a3a'), hexc('4c9054'), hexc('62a864'), hexc('3c7c46')]
    for (dx, dy, k) in ((-3, -5, 0), (-2, -6, 1), (-1, -5, 3), (0, -7, 2), (1, -6, 1), (2, -5, 0), (3, -6, 3), (-4, -4, 3), (4, -4, 0), (0, -5, 0), (-1, -7, 1), (2, -7, 2), (1, -8, 1)):
        c.put(px + dx, yb + dy, greens[k]); c.put(px + dx + 1, yb + dy, shade(greens[k], 0.72))
    for (dx, dy, k) in ((-5, -3, 1), (-5, -2, 0), (-6, -1, 2), (-5, 0, 3), (-6, 1, 1), (-6, 2, 0), (-5, 3, 2), (-6, 4, 3)):
        c.put(px + dx, yb + dy, greens[k])
    for k, col in enumerate(('7a2e28', '2f4a63', 'b8a782')):                                     # three books lying
        a_, b_ = x0 + 15 + (k == 1), x0 + 26 + (k == 0)
        c.hline(a_, b_, yb - 3 * k, shade(hexc(col), 0.62)); c.hline(a_ + 1, b_, yb - 1 - 3 * k, hexc('e2d9c2')); c.put(a_, yb - 1 - 3 * k, hexc(col)); c.put(b_, yb - 1 - 3 * k, hexc('b8ae98'))
        c.hline(a_, b_, yb - 2 - 3 * k, shade(hexc(col), 1.24))
    ya, yb = bays[2][0], bays[2][1]                                                              # bottom open bay: vinyl records
    x = x0 + 2
    while x < x1 - 2:
        col = rng.choice(('2a2a2e', '7a2e28', '2f4a63', 'b8a782', '5d6b3a', 'c8a050', '4b3a5c'))
        w = rng.choice((1, 2, 2, 3))
        c.rect(x, yb - 13, x + w - 1, yb, hexc(col))
        c.vline(x, yb - 13, yb, shade(hexc(col), 1.25))
        if w >= 2 and rng.random() < 0.5:
            c.rect(x, yb - 9, x + w - 1, yb - 6, mix(hexc(col), hexc('f0e4c0'), 0.55))          # a sleeve's label band
        x += w
    c.rect(x0, base - 17, x1, base - 6, f['out'])                                                # the cupboard below
    c.rect(x0 + 1, base - 16, x1 - 1, base - 7, f['body'])
    c.vline((x0 + x1) // 2, base - 16, base - 7, f['dk'])
    c.hline(x0 + 1, x1 - 1, base - 16, f['lt'])
    for hx in ((x0 + x1) // 2 - 3, (x0 + x1) // 2 + 2):
        c.vline(hx, base - 13, base - 10, f['handle'])
    for lx in (x0 + 2, x1 - 4):                                                                  # the tapered legs
        c.rect(lx, base - 5, lx + 1, base, f['dk'])
        c.put(lx, base - 5, f['lt'])


# ================================================================================================================================ milk-crate cubes
@piece('crate_cubes', 34, 40, 'wall', rooms={'living_room': 6}, styles={'squat': 8}, tags=('books', 'storage'), depth=5,
       variants={'primary': {'cols': ('e0b830', 'c43a30', '2f5aa8', '3a8a4a'), 'seed': 1}, 'dairy': {'cols': ('d8d8d0', 'c43a30', 'e0b830', '2f5aa8'), 'seed': 2}},
       anchors=({'name': 'crates_upper', 'dx': 17, 'dy': -30}, {'name': 'crates_lower', 'dx': 17, 'dy': -10}), feet=(105, 108),
       note='four milk crates stacked two by two on their sides, each stuffed with paperbacks and vinyl — a squatter\'s bookshelf')
def crate_cubes(c, ox, oy, p):
    rng = random.Random(p['seed'])
    cols = [hexc(k) for k in p['cols']]
    c.shadow(ox + 17, oy + 1, 20, 2, 100)
    for r in range(2):
        for k in range(2):
            x0, y0 = ox + 1 + k * 16, oy - 38 + r * 19
            col = cols[(r * 2 + k) % 4]
            c.rect(x0, y0, x0 + 15, y0 + 18, shade(col, 0.55))                                   # the crate's outline and shadowed inside
            c.rect(x0 + 2, y0 + 2, x0 + 13, y0 + 16, hexc('1c1814'))
            xx = x0 + 3
            while xx < x0 + 13:                                                                  # the spines inside
                w = rng.choice((1, 2, 2))
                h = rng.randint(8, 13)
                bc = rng.choice(F.BOOKS)
                c.rect(xx, y0 + 16 - h, xx + w - 1, y0 + 15, bc)
                c.vline(xx, y0 + 16 - h, y0 + 15, shade(bc, 1.25))
                xx += w
            c.rect(x0, y0, x0 + 15, y0 + 1, col)                                                 # the crate's rim and slotted sides
            c.hline(x0, x0 + 15, y0, shade(col, 1.3))
            c.rect(x0, y0, x0 + 1, y0 + 18, col)
            c.rect(x0 + 14, y0, x0 + 15, y0 + 18, shade(col, 0.82))
            c.rect(x0, y0 + 17, x0 + 15, y0 + 18, shade(col, 0.7))
            for sy in (y0 + 5, y0 + 9, y0 + 13):                                                 # the handle slots
                c.put(x0, sy, shade(col, 0.4)); c.put(x0 + 15, sy, shade(col, 0.4))


# ================================================================================================================================ the piano
@piece('piano_upright', 46, 60, 'wall', rooms={'living_room': 6}, styles={'parlour': 9, 'lodge': 1}, tags=('music', 'storage'), depth=7,
       variants={'mahogany': {'fin': 'walnut'}, 'ebonised': {'fin': 'black'}},
       slots=({'id': 'top', 'dx0': 4, 'dx1': 42, 'dy': -58, 'top': True, 'kinds': ('small', 'lamp')},),
       anchors=({'name': 'piano', 'dx': 23, 'dy': -26},), feet=(105, 108),
       needs={'tag': 'stool_piano', 'dx': [40, 44], 'dx_left': [-31, -27], 'chance': 1.0},
       note='an upright piano: a panelled case with a music desk and sheet music, a keyboard of ivory and black keys, a candle bracket each side, pedals; the stool is a separate piece')
def piano_upright(c, ox, oy, p):
    """An upright piano, front elevation (owner round 48i: it "looks like a giant vending machine with vertical piano keys"): a cornice, a music desk in front of a pierced
    fret over silk with sheet music standing ON its ledge, a fallboard with a thin brass name strip, the KEYBOARD (eleven ivory keys, black keys in the real 2-and-3 pattern, cheek
    blocks either side) over a key slip that projects past the case with its shadow below, a panelled lower board, three brass pedals and bun feet."""
    walnut = p['fin'] == 'walnut'
    f = FIN_C['walnut'] if walnut else dict(body=hexc('2a2a30'), lt=hexc('484a54'), dk=hexc('14141a'), out=hexc('0a0a0e'), handle=BRASS)
    silk = hexc('5a2430') if walnut else hexc('1e3a34')
    slat = hexc('9a7a40') if walnut else hexc('8a8e98')
    ivory, gap = hexc('eee6cf'), hexc('b2aa94')
    x0, x1 = ox + 1, ox + 44
    top, base = oy - 58, oy
    mid = (x0 + x1) // 2

    def grad(xa, ya, xb, yb, col, g0=1.08, g1=0.88):
        for y in range(ya, yb + 1):
            k = (y - ya) / float(max(1, yb - ya))
            c.hline(xa, xb, y, shade(col, g0 + (g1 - g0) * k))

    c.shadow(mid, base + 1, 26, 2, 105)
    c.rect(x0, top, x1, base - 6, f['out'])                                                       # the case's dark outline
    # --- cornice: a lit moulding that overhangs the case, a shadow line under it
    c.rect(x0 - 1, top + 1, x1 + 1, top + 3, f['lt'])
    c.hline(x0 - 1, x1 + 1, top, shade(f['lt'], 1.3))
    c.hline(x0, x1, top + 2, shade(f['lt'], 0.88))
    c.hline(x0, x1, top + 4, f['dk'])
    # --- the upper case: stiles each side, a recessed pierced fret over silk between them
    grad(x0 + 1, top + 5, x1 - 1, top + 24, f['body'], 1.05, 0.9)
    c.vline(x0 + 1, top + 5, top + 24, f['lt'])
    c.vline(x1 - 1, top + 5, top + 24, f['dk'])
    px0, px1, py0, py1 = x0 + 5, x1 - 5, top + 7, top + 22
    c.rect(px0 - 1, py0 - 1, px1 + 1, py1 + 1, f['dk'])                                           # the panel's dark frame
    c.hline(px0 - 1, px1 + 1, py1 + 1, f['lt'])                                                   # ...lit along its lower lip
    grad(px0, py0, px1, py1, silk, 0.78, 1.0)                                                     # silk, darker where the frame shades it
    for sx in range(px0 + 1, px1, 4):                                                             # the fret: a pale slat every fourth column over the silk
        c.vline(sx, py0, py1, shade(slat, 0.82))
        c.vline(sx + 1, py0, py1, shade(silk, 0.82))
    c.hline(px0, px1, py0, shade(silk, 0.5))
    for side in (-1, 1):                                                                          # a brass candle bracket + candle each side of the desk
        bx = (x0 + 4) if side < 0 else (x1 - 4)
        c.rect(bx, top + 15, bx + 1, top + 15, BRASS)
        c.put(bx, top + 14, BRASS_LT)
        c.rect(bx, top + 10, bx, top + 13, hexc('e8e0c8'))
        c.put(bx, top + 9, hexc('f0c060'))
    # --- sheet music: standing on the desk's ledge, leaning back against the fret, with a staff and a few notes
    sx0, sx1 = mid - 7, mid + 7
    c.rect(sx1 + 1, py0 + 6, sx1 + 1, py1, shade(silk, 0.45))                                     # its shadow on the silk
    c.rect(sx0, py0 + 5, sx1, py1, hexc('efe8d2'))
    c.hline(sx0, sx1, py0 + 5, hexc('fffaf0'))
    c.vline(sx1, py0 + 5, py1, hexc('c9c2aa'))
    c.put(sx1, py0 + 5, hexc('d8d0b8'))                                                           # a curled corner
    for ly in range(py0 + 8, py0 + 15, 2):                                                        # five staff lines
        c.hline(sx0 + 1, sx1 - 1, ly, hexc('9a9484'))
    ink = hexc('2a2622')
    for (nx, ny) in ((sx0 + 3, py0 + 12), (sx0 + 7, py0 + 10), (sx0 + 11, py0 + 14)):             # three notes: a head on a line, a one-pixel stem
        c.put(nx, ny, ink); c.put(nx + 1, ny, ink)
        c.vline(nx + 1, ny - 3, ny - 1, ink)
    c.rect(x0 + 3, py1 + 1, x1 - 3, py1 + 2, f['lt'])                                             # the music desk's ledge...
    c.hline(x0 + 3, x1 - 3, py1 + 3, f['dk'])                                                     # ...and the shadow under it
    # --- the fallboard, with a thin brass name strip
    grad(x0 + 1, top + 26, x1 - 1, top + 29, f['body'], 1.12, 0.92)
    c.hline(x0 + 2, x1 - 2, top + 26, f['lt'])
    c.hline(x0 + 4, x1 - 4, top + 27, shade(BRASS, 0.8))
    c.hline(mid - 5, mid + 5, top + 28, BRASS)
    c.hline(x0 + 1, x1 - 1, top + 30, f['dk'])
    # --- the keyboard: cheek blocks, then eleven ivory keys with the black keys in the real pattern
    kx0, keys = x0 + 5, 11
    kx1 = kx0 + 3 * keys - 1
    for (a, b, edge_x) in ((x0 + 1, kx0 - 1, x0 + 1), (kx1 + 1, x1 - 1, x1 - 1)):
        grad(a, top + 31, b, top + 42, f['body'], 1.0, 0.85)
        c.vline(edge_x, top + 31, top + 42, f['lt'] if a == x0 + 1 else f['dk'])
    c.rect(kx0, top + 31, kx1, top + 42, shade(f['dk'], 0.6))                                    # the dark keybed behind the keys
    for i in range(keys):
        kx = kx0 + 3 * i
        c.rect(kx, top + 32, kx + 1, top + 39, ivory)
        c.vline(kx + 2, top + 32, top + 39, gap)
        c.hline(kx, kx + 1, top + 40, shade(ivory, 0.8))                                           # the key's front lip
    for i in range(keys - 1):
        if i % 7 in (0, 1, 3, 4, 5):
            bx = kx0 + 3 * (i + 1) - 1
            c.rect(bx, top + 32, bx + 1, top + 36, hexc('1c1a20'))
            c.put(bx, top + 32, hexc('3c3c46'))
            c.vline(bx + 2, top + 33, top + 37, shade(ivory, 0.74))                               # the shadow a black key throws
    # --- the key slip projects past the case; the board under it sits in its shadow
    c.rect(x0 - 1, top + 43, x1 + 1, top + 44, f['lt'])
    c.hline(x0 - 1, x1 + 1, top + 43, shade(f['lt'], 1.25))
    c.hline(x0 - 1, x1 + 1, top + 45, f['out'])
    grad(x0 + 1, top + 46, x1 - 1, base - 7, f['body'], 0.78, 0.92)                              # the lower board, shaded under the slip
    c.vline(x0 + 1, top + 46, base - 7, shade(f['lt'], 0.9))
    c.rect(x0 + 5, top + 48, x1 - 5, base - 9, shade(f['body'], 0.86))                           # its panel
    c.hline(x0 + 5, x1 - 5, top + 48, f['dk'])
    c.vline(x0 + 5, top + 48, base - 9, f['dk'])
    c.hline(x0 + 5, x1 - 5, base - 9, shade(f['lt'], 0.9))
    c.vline(x1 - 5, top + 48, base - 9, shade(f['lt'], 0.8))
    for gx in range(x0 + 8, x1 - 6, 5):                                                           # a little grain
        c.vline(gx, top + 50, base - 11, shade(f['body'], 0.78))
    # --- plinth, pedals and bun feet
    c.rect(x0 + 1, base - 6, x1 - 1, base - 4, f['dk'])
    c.hline(x0 + 1, x1 - 1, base - 6, shade(f['dk'], 1.3))
    for px_ in (mid - 6, mid - 1, mid + 4):
        c.rect(px_, base - 3, px_ + 2, base - 2, BRASS)
        c.hline(px_, px_ + 2, base - 3, BRASS_LT)
    for lx in (x0 + 1, x1 - 4):
        c.rect(lx, base - 3, lx + 3, base - 1, f['body'])
        c.vline(lx, base - 3, base - 1, f['lt'])
        c.hline(lx, lx + 3, base - 1, f['dk'])


# ================================================================================================================================ the china cabinet
@piece('china_cabinet', 34, 77, 'wall', rooms={'living_room': 5, 'dining_room': 8}, styles={'parlour': 8, 'cosy': 1, 'formal': 8, 'family': 3}, tags=('storage', 'display'), depth=6,
       variants={'mahogany': {'fin': 'walnut'}, 'oak': {'fin': 'oak'}},
       anchors=({'name': 'china_cabinet', 'dx': 17, 'dy': -53}, {'name': 'cabinet_cupboard', 'dx': 17, 'dy': -17}), opens={'kind': 'door_h', 'frames': 3, 'anchor': 'cabinet_cupboard'}, feet=(105, 108),
       note='a glazed china cabinet: a pediment, two glass doors over shelves of blue-and-white plates, cups and a tureen, a drawer and a panelled cupboard below on bracket feet')
def china_cabinet(c, ox, oy, p):
    f = FIN_C[p['fin']]
    rng = random.Random(7)
    x0, x1 = ox + 1, ox + p.get('w', 34) - 2                                                      # (a painted room may want a narrower one: 23 at the least)
    narrow = x1 - x0 < 26
    top, base = oy - 74, oy
    c.shadow((x0 + x1) // 2, base + 1, (x1 - x0) // 2 + 4, 2, 100)
    c.rect(x0 - 1, top + 3, x1 + 1, base - 3, f['out'])
    c.rect(x0 - 2, top, x1 + 2, top + 3, f['lt'])                                                 # the cornice
    c.hline(x0 - 2, x1 + 2, top, shade(f['lt'], 1.25))
    c.hline(x0 - 2, x1 + 2, top + 3, f['dk'])
    if not narrow:
        c.rect(x0 + 8, top - 2, x1 - 8, top, f['lt'])                                             # a pediment
        c.hline(x0 + 8, x1 - 8, top - 2, shade(f['lt'], 1.25))
    c.rect(x0, top + 4, x1, top + 44, f['body'])
    gx0, gx1, gy0, gy1 = x0 + 2, x1 - 2, top + 6, top + 42                                       # the glazed front: the dark inside shows plates on shelves
    c.rect(gx0, gy0, gx1, gy1, shade(f['dk'], 0.4))
    for sy in (gy0 + 11, gy0 + 23):
        c.rect(gx0, sy, gx1, sy + 1, f['lt'])
        c.hline(gx0, gx1, sy + 2, shade(f['dk'], 0.6))
    import props3d
    mid = (gx0 + gx1) // 2
    for px in ((gx0 + 6, gx1 - 6) if not narrow else (gx0 + 4, gx1 - 4)):                         # the best service: two big plates behind each door on the top shelf …
        props3d.plate_up(c, px, gy0 + 10, 9 if not narrow else 7, pattern='band')
    for (px, d, pt) in (((gx0 + 3, 7, 'dots'), (gx0 + 10, 7, 'band'), (gx1 - 10, 7, 'band'), (gx1 - 3, 7, 'dots')) if not narrow else ((gx0 + 4, 7, 'dots'), (gx1 - 4, 7, 'dots'))):      # … small ones along the bottom one
        props3d.plate_up(c, px, gy1, d, pattern=pt, cast=px < gx1 - 3)
    for k in (-1, 1):                                                                             # … cups on their saucers and a lidded tureen between them on the middle one
        cx_ = mid + k * (9 if not narrow else 5)
        c.hline(cx_ - 3, cx_ + 2, gy0 + 22, hexc('b8bcc4')); c.rect(cx_ - 2, gy0 + 18, cx_ + 1, gy0 + 21, hexc('e8eaee'))
        c.vline(cx_ + 1, gy0 + 18, gy0 + 21, hexc('b4b8c0')); c.hline(cx_ - 2, cx_ + 1, gy0 + 19, hexc('3a5a98')); c.put(cx_ + 2, gy0 + 19, hexc('c4c8d0')); c.put(cx_ + 2, gy0 + 20, hexc('9a9ea6'))
    if not narrow:
        K.sphere(c, mid + 0.5, gy0 + 18.6, 5.2, 3.6, hexc('f0ece0'), gloss=True)                      # the tureen: a belly, a lid with its knob, two ears, a foot
        c.hline(mid - 5, mid + 5, gy0 + 17, hexc('c8c4b8')); c.hline(mid - 1, mid + 1, gy0 + 14, hexc('f4f0e6')); c.hline(mid - 3, mid + 3, gy0 + 22, hexc('b8b4a8'))
        c.put(mid - 6, gy0 + 18, hexc('d8d4c8')); c.put(mid + 6, gy0 + 18, hexc('a8a498'))
    c.vline((x0 + x1) // 2, gy0, gy1, f['dk'])                                                    # the door meeting
    for hx in ((x0 + x1) // 2 - 2, (x0 + x1) // 2 + 2):
        c.put(hx, gy0 + 18, BRASS_LT)
    from PIL import Image
    streak = Image.new('RGBA', (c.w, c.h), (0, 0, 0, 0))                                          # the glass: one long soft reflection down each door (a single pale pixel was a chip in the dark)
    for dx0 in (gx0 + 9, gx1 - 1):
        for k in range(gy1 - gy0 + 1):
            for (w_, a_) in ((0, 34), (1, 34), (4, 20)):
                x_ = dx0 - k // 3 - w_
                if (gx0 if dx0 < mid else mid + 2) <= x_ <= (mid - 2 if dx0 < mid else gx1):
                    streak.putpixel((x_, gy0 + k), (220, 232, 240, a_))
    c.img.alpha_composite(streak); c.px = c.img.load()
    c.rect(x0 - 1, top + 45, x1 + 1, top + 47, f['lt'])                                           # the ledge
    c.hline(x0 - 1, x1 + 1, top + 45, shade(f['lt'], 1.25))
    c.rect(x0, top + 48, x1, base - 3, shade(f['dk'], 0.92))                                      # the lower carcass (its stiles are what the side panel is made of), the shade round the doors
    c.vline(x0, top + 48, base - 3, f['body']); c.vline(x1, top + 48, base - 3, f['body'])
    c.rect(x0, top + 48, x1, top + 53, f['body'])                                                 # a drawer
    c.hline(x0, x1, top + 48, f['lt'])
    c.hline((x0 + x1) // 2 - 3, (x0 + x1) // 2 + 4, top + 50, BRASS)
    _slab_door(c, x0 + 1, top + 56, (x0 + x1) // 2 - 1, base - 6, f, 'right')               # the cupboard doors below
    _slab_door(c, (x0 + x1) // 2 + 1, top + 56, x1 - 1, base - 6, f, 'left', opens='linen')
    c.rect(x0, base - 5, x1, base - 3, f['dk'])
    for lx in (x0 + 1, x1 - 4):
        c.rect(lx, base - 3, lx + 3, base, f['body'])
    return ((x0 + x1) // 2 + 1, top + 56, x1 - 1, base - 6)                                     # (the door that opens, for a painted room that draws the cabinet itself)


# ================================================================================================================================ the hearth
@piece('fireplace', 72, 82, 'wall', rooms={'living_room': 8}, styles={'lodge': 10, 'parlour': 2, 'cosy': 1}, tags=('hearth', 'storage'), depth=5,
       variants={'stone': {'kind': 'stone'}, 'brick': {'kind': 'brick'}},
       slots=({'id': 'top', 'dx0': 6, 'dx1': 66, 'dy': -41, 'top': True, 'kinds': ('small', 'lamp')},),
       anchors=({'name': 'fireplace', 'dx': 36, 'dy': -18},), feet=(105, 108),
       note='a hearth: a stone (or brick) surround, a timber mantel, a dark firebox with a grate, logs and a heap of embers, a hearth slab in front; the chimney breast runs up to the ceiling')
def fireplace(c, ox, oy, p):
    stone = p['kind'] == 'stone'
    base_c, lt, dk = (hexc('8a8a84'), hexc('aaaaa2'), hexc('55554f')) if stone else (hexc('9a4a3a'), hexc('b8604a'), hexc('5e2a22'))
    rng = random.Random(3 if stone else 5)
    x0, x1 = ox + 2, ox + 69
    top, base = oy - 80, oy
    c.shadow((x0 + x1) // 2, base + 1, 40, 2, 105)
    c.rect(x0 + 8, top, x1 - 8, base - 40, base_c)                                                # the chimney breast above the mantel
    c.vline(x0 + 8, top, base - 40, lt)
    c.vline(x1 - 8, top, base - 40, dk)
    for ry in range(top + 2, base - 40, 5):                                                       # courses of stone / brick
        c.hline(x0 + 8, x1 - 8, ry, dk)
        off = 0 if ((ry - top) // 5) % 2 == 0 else (6 if stone else 4)
        step = 12 if stone else 9
        for rx in range(x0 + 8 + off, x1 - 8, step):
            c.vline(rx, ry, ry + 4, dk)
    c.rect(x0, base - 41, x1, base - 38, hexc('7a5638'))                                          # the mantel beam
    c.hline(x0, x1, base - 41, hexc('a2784a'))
    c.hline(x0, x1, base - 38, hexc('3e2a1a'))
    for cx in (x0 + 4, x1 - 5):                                                                   # the surround: two piers
        c.rect(cx - 3, base - 37, cx + 4, base - 4, base_c)
        c.vline(cx - 3, base - 37, base - 4, lt)
        c.vline(cx + 4, base - 37, base - 4, dk)
        for ry in range(base - 36, base - 4, 5):
            c.hline(cx - 3, cx + 4, ry, dk)
    fx0, fx1, fy0, fy1 = x0 + 10, x1 - 10, base - 37, base - 5                                    # the firebox
    c.rect(fx0, fy0, fx1, fy1, hexc('17120e'))
    c.hline(fx0, fx1, fy0, hexc('0a0806'))
    c.rect(fx0 + 1, fy0 + 1, fx0 + 3, fy1 - 1, hexc('221a14'))
    for k in range(7):                                                                            # the grate bars and the logs
        c.rect(fx0 + 8 + k * 6, fy1 - 8, fx0 + 8 + k * 6, fy1 - 1, hexc('3a3a3e'))
    c.rect(fx0 + 6, fy1 - 9, fx1 - 6, fy1 - 8, hexc('4a4a50'))
    K.cyl(c, (fx0 + fx1) / 2.0 - 8, fy1 - 12, fy1 - 10, 2.2, hexc('5a3a22'), ry=0.8)
    for lx, ly, lr in ((fx0 + 11, fy1 - 12, 8), (fx0 + 24, fy1 - 14, 9), (fx0 + 37, fy1 - 11, 7)):
        c.rect(lx, ly, lx + lr, ly + 3, hexc('4a2e1c'))
        c.hline(lx, lx + lr, ly, hexc('6a4228'))
        c.put(lx + lr, ly + 1, hexc('2a1810')); c.put(lx + lr, ly + 2, hexc('a8782a'))
    for k in range(10):                                                                           # embers, a few bright
        c.put(fx0 + 6 + rng.randint(0, fx1 - fx0 - 12), fy1 - 2 - rng.randint(0, 3), hexc('c8441c') if k % 3 else hexc('f0a030'))
    c.rect(x0 - 3, base - 3, x1 + 3, base - 1, hexc('6e6a64'))                                    # the hearth slab
    c.hline(x0 - 3, x1 + 3, base - 3, hexc('9a968a'))
    c.hline(x0 - 3, x1 + 3, base - 1, hexc('3e3a34'))
    c.rect(x0 - 2, base, x1 + 2, base, hexc('1c1a16'))

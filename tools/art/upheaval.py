#!/usr/bin/env python3
"""ROOMS TURNED OVER (owner 2026-12-22: "if those items have physics and weight and are real distinct assets, couldn't they then be repopulated into rooms and allow for more distinct positioning
in apartments?"): furniture tipped, toppled, leaning and tipped out, for the flats somebody has already been through (scripts/upheaval.gd says which, and where in the room).

HOME LOGIC (round 59: a second laundry basket lay beside the bathroom's own, an artist's easel in a solicitor's office): what lies on the floor is what THIS room could have owned.
  * every piece names the rooms AND the styles it belongs to: a library piece by its own record (data/furniture.json: rooms, styles, the variant's `for` / `not`), a thing drawn here by `OWN`
    (a dining chair is one of the very set round that table). A mess lies only where all of its pieces belong; nothing here is typed in twice.
  * what a room has ONE of (`one`) is never doubled: in a laid-out room its own piece is the one that went over (the game takes the standing one away) or the mess is not there; a PAINTED room says
    what it shows (`PAINTED`).
  * a chair of a set wants its table in the room (`with`).
Things are let go on one another by the barricades' solver (stair_barricade.Heap): each lies on both sides of its centre of gravity or the generator stops. Chairs, armchairs and what was tipped out
are 3D models knocked over (chair3d.fall), so they lie turned to us, on the floor, lit from above; boxes and cases are the library's sprites, turned.
Nothing with loose things standing in it is tipped (a bookcase on its side with its books still in rows is wrong): the books lie on the floor instead.

Out: assets/furniture/upheaval/<name>.png (as it lies), <name>_base.png (what is left once the loose pieces have come down), <name>_pieces.png (the pieces side by side) and upheaval.json
{messes: {name: {rooms: {room: [styles]}, one: [...], with: [...], w, h, weight, falls, pieces}}, painted: {module: [ids]}}. A mess with a loose piece on top (`falls`) comes down when something barges into it.

Run:  python3 tools/art/upheaval.py [--check] [--sheet out.png] [--homes]
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image
import chair3d as C3
import furn_dining as FD
import furn_fillers as FF
import furn_medical as FM
import furn_props2 as FP
import furn_seats as FS
import propkit as K
import props3d as P3
import stair_barricade as sb
from pixlib import Canvas, hexc, shade
from stair_barricade import FLOOR, ROOT, Heap, piece

OUT = os.path.join(ROOT, 'assets', 'furniture', 'upheaval')
MAX_W, MAX_H = 80, 62
sb.MATERIAL = (('filing_cabinet', 'metal'), ('trolley', 'metal'), ('lamp', 'metal'), ('bucket', 'metal'), ('pedal_bin', 'metal'), ('champagne', 'metal'), ('armchair', 'soft'), ('pouf', 'soft'),
               ('basket', 'soft'), ('bin_bags', 'soft'), ('clothes', 'soft'), ('suitcase', 'card'), ('box', 'card'), ('', 'wood'))
LIB = json.load(open(os.path.join(ROOT, 'data', 'furniture.json')))
ITEMS = LIB['items']


# ---------------------------------------------------------------------------------------------------------------------------------- things drawn here
def _shot(draw, mat, w=90, h=70):
    """What `draw(c, x, base)` puts on an empty canvas, without its shadow on the floor (the heap has its own)."""
    c = Canvas(w, h)
    draw(c, w // 2, h - 12)
    img = sb.solid(c.img)
    img.info['mat'] = mat
    return img


def _over(model, how, lean, yaw, pal, mat='wood'):
    return lambda: _shot(lambda c, x, b: C3.draw_model(c, x, b, C3.fall(model, how, lean), yaw, pal, shadow=None), mat)


# how a chair lies: on its right side, on its left, on its back
POSES = {'r': ('side', 6.0, 25), 'l': ('side', -8.0, -35), 'l2': ('side', -8.0, 25), 'b': ('back', 6.0, -35)}


def _wood(w, s):
    return {'wood': w, 'seat': s, 'fab': s}


CHAIRS = {
    # the bedrooms' plain chairs are the library's own (`as` = the piece the room would have had standing)
    'bed_dark': (C3.dining_chair('ladder'), _wood(FS.WOODS['dark'], FS.SEATS['cloth']), {'as': 'chair_wood'}),
    'bed_oak': (C3.dining_chair('spindle'), _wood(FS.WOODS['oak'], FS.SEATS['rush']), {'as': 'chair_wood'}),
    'bed_white': (C3.dining_chair('ladder'), _wood(FS.WOODS['white'], FS.SEATS['blue']), {'as': 'chair_wood'}),
    'kid_red': (FD._kid_chair(), _wood(FS.KID_PAINTS['red'], shade(FS.KID_PAINTS['red'], 1.25)), {'like': 'chair_child'}),
    'kid_blue': (FD._kid_chair(), _wood(FS.KID_PAINTS['blue'], shade(FS.KID_PAINTS['blue'], 1.25)), {'like': 'chair_child'}),
    'kid_yellow': (FD._kid_chair(), _wood(FS.KID_PAINTS['yellow'], shade(FS.KID_PAINTS['yellow'], 1.25)), {'like': 'chair_child'}),
    'office': (C3.office_chair(), {'fab': hexc('2e2e34'), 'metal': hexc('5a5a60')}, {'as': 'chair_office'}),
    # one of the set round the dining table of that style (furn_dining.table_dining)
    'family': (C3.dining_chair('spindle'), _wood(FS.WOODS['oak'], FS.SEATS['rush']), {'at': ('dining_room', 'family'), 'with': 'table_dining'}),
    'formal': (C3.dining_chair('high'), _wood(FS.WOODS['dark'], FS.SEATS['cloth']), {'at': ('dining_room', 'formal'), 'with': 'table_dining'}),
    'shared_dark': (C3.dining_chair('ladder'), _wood(FS.WOODS['dark'], FS.SEATS['cloth']), {'at': ('dining_room', 'houseshare'), 'with': 'table_dining'}),
    'shared_white': (C3.dining_chair('spindle'), _wood(FS.WOODS['white'], FS.SEATS['blue']), {'at': ('dining_room', 'houseshare'), 'with': 'table_dining'}),
    'shared_green': (C3.dining_chair('ladder'), _wood(FS.WOODS['green'], FS.SEATS['rush']), {'at': ('dining_room', 'houseshare'), 'with': 'table_dining'}),
    'party_pink': (FD._kid_chair(), FD._kid_pal('d98aa0'), {'at': ('dining_room', 'party'), 'with': 'table_dining'}),
    'party_blue': (FD._kid_chair(), FD._kid_pal('4a7ab0'), {'at': ('dining_room', 'party'), 'with': 'table_dining'}),
    'diner': (C3.tulip_chair(), {'shell': hexc('e8742a'), 'fab': hexc('f0e0c0')}, {'at': ('dining_room', 'diner'), 'with': 'table_dining'}),
    # ...and round the kitchen's (furn_kitchen.table_kitchen; the country kitchen's own two stand in the painted one)
    'classic': (C3.dining_chair('ladder'), _wood(hexc('6a4a33'), shade(hexc('6a4a33'), 1.12)), {'at': ('kitchen', 'classic'), 'with': 'table_kitchen'}),
    'retro': (C3.dining_chair('ladder'), _wood(hexc('b4bcc0'), hexc('d8584a')), {'at': ('kitchen', 'retro'), 'with': 'table_kitchen'}),
    'country': (C3.dining_chair('ladder'), _wood(hexc('b0824a'), hexc('c89a5e')), {'at': ('kitchen', 'country'), 'with': 'table_kitchen'}),
}


def _lay(m, tilt=90.0, turn=0.0):
    """A model of something upright (a tin, a bottle, a log) laid on its side, its top toward -x, then turned on the floor."""
    out = C3.Model()
    out.lying = True
    t, r = math.radians(tilt), math.radians(turn)
    for pts, part, mat, src in m.faces:
        q = []
        for x, y, z in pts:
            x, z = x * math.cos(t) - z * math.sin(t), x * math.sin(t) + z * math.cos(t)
            q.append((x * math.cos(r) - y * math.sin(r), x * math.sin(r) + y * math.cos(r), z))
        out.faces.append((q, part, mat, src))
    low = min(p[2] for f in out.faces for p in f[0])
    out.faces = [([(x, y, z - low) for x, y, z in pts], part, mat, src) for pts, part, mat, src in out.faces]
    return out


def _book(w=11.0, d=8.0, h=3.0):
    m = C3.Model()
    m.box(0, w, 0, d, 0, 0.7, 'under', 'fab')
    m.box(0.9, w - 0.5, 0.5, d - 0.5, 0.7, h - 0.7, 'pages', 'page')
    m.box(0, 0.9, 0, d, 0, h, 'spine', 'fab')
    m.box(0, w, 0, d, h - 0.7, h, 'over', 'fab')
    return m


def _tent(w=9.0, d=7.0, h=5.0):
    """A book dropped open on its face: two covers meeting in a ridge, the pages between them."""
    m = C3.Model()
    for s in (-1, 1):
        a = [(0, 0, h), (0, d, h), (s * w, d, 0.2), (s * w, 0, 0.2)]
        m.add(a, 'cover%d' % s, 'fab')
        b = [(0, 0.4, h - 1.0), (0, d - 0.4, h - 1.0), (s * (w - 1.2), d - 0.4, 0.0), (s * (w - 1.2), 0.4, 0.0)]
        m.add(b, 'page%d' % s, 'page')
        m.add([(0, 0.2, h - 0.8), (s * (w - 0.8), 0.2, 0.0), (s * 1.0, 0.2, 0.0)], 'edge%d' % s, 'page')
    return m


def _tin(r=3.2, h=8.0):
    m = C3.Model()
    C3.prism(m, 0, 0, r, 0, 0.8, 'rim0', 'metal', 12)
    C3.prism(m, 0, 0, r - 0.2, 0.8, h - 0.8, 'label', 'fab', 12)
    C3.prism(m, 0, 0, r, h - 0.8, h, 'rim1', 'metal', 12)
    return m


def _bottle():
    m = C3.Model()
    C3.prism(m, 0, 0, 2.6, 0, 9.0, 'body', 'fab', 12)
    C3.prism(m, 0, 0, 2.7, 3.0, 7.0, 'label', 'page', 12)
    C3.prism(m, 0, 0, 1.9, 9.0, 10.5, 'shoulder', 'fab', 10)
    C3.prism(m, 0, 0, 1.0, 10.5, 14.0, 'neck', 'fab', 8)
    return m


def _log(r=2.8, h=15.0):
    m = C3.Model()
    C3.prism(m, 0, 0, r, 0, h - 0.6, 'bark', 'fab', 9)
    C3.prism(m, 0, 0, r - 0.3, h - 0.6, h, 'cut', 'page', 9)
    return m


def _roll():
    m = C3.Model()
    C3.prism(m, 0, 0, 3.4, 0, 6.0, 'paper', 'page', 14)
    C3.prism(m, 0, 0, 1.3, 6.0, 6.15, 'core', 'core', 10)
    return m


def _put(c, x, base, model, yaw, **pal):
    C3.draw_model(c, int(x), int(base), model, yaw, {k: (hexc(v) if isinstance(v, str) else v) for k, v in pal.items()}, shadow=None)


PAGE = 'e6dfc8'
METAL = 'b8bebf'


def books(c, x, b):
    """Shelves emptied on to the floor: three books slid in a pile, one on its face, one open, the rest where they fell."""
    _put(c, x - 12, b - 5, _book(12, 8, 3.2), 14, fab='7a3430', page=PAGE)
    _put(c, x + 7, b - 6, _book(11, 8, 2.8), -28, fab='35506e', page=PAGE)
    _put(c, x - 9, b - 9, _book(11, 7, 2.6), -10, fab='4e6a44', page=PAGE)
    _put(c, x + 20, b - 3, _tent(), 18, fab='8a6a2e', page=PAGE)
    _put(c, x - 22, b, _book(10, 7, 2.6), 38, fab='5a4068', page=PAGE)
    import props3d as P3
    P3.open_book(c, x - 6, b, hexc('5a2a26'))
    c.put(x + 24, b, hexc(PAGE)); c.put(x + 25, b, hexc(PAGE)); c.put(x + 26, b - 1, hexc(PAGE)); c.put(x + 25, b - 1, shade(hexc(PAGE), 1.06)); c.put(x + 24, b - 1, shade(hexc(PAGE), 0.9))


def papers(c, x, b):
    """A drawer of papers tipped out: sheets one over another, a buff folder with a tab, a ring binder on its side."""
    m = C3.Model()
    m.box(0, 13, 0, 10, 0, 4.2, 'binder', 'fab')
    m.box(12.2, 13.4, 0.6, 9.4, 0.8, 3.4, 'leaves', 'page')
    _put(c, x + 15, b - 3, m, -24, fab='39424e', page=PAGE)
    for k, (dx, dy, w, d, sk, col) in enumerate(((-24, -1, 15, 6, 3, 'efe9d8'), (-13, -4, 15, 6, -4, 'e2dac4'), (2, -6, 14, 5, 4, 'efe9d8'), (-2, 0, 17, 7, -3, 'c9a868'), (-15, 1, 14, 5, 5, 'f4efe0'))):
        base, page = b + dy, hexc(col)
        for r in range(d):
            t = r / float(d - 1)
            x0 = x + dx + int(round(sk * t))
            for i in range(w):
                f = 0.93 + 0.10 * t - (0.05 if i > w * 0.6 else 0.0)
                c.put(x0 + i, base - r, shade(page, f))
            if 0 < r < d - 1 and k != 3 and r % 2 == 1:
                for i in range(2, w - 2 - (r * 3 + k) % 5):
                    if (i + k) % 6 != 5:
                        c.put(x0 + i, base - r, shade(page, 0.66))
        c.hline(x + dx, x + dx + w - 1, base + 1, shade(page, 0.52))
        if k == 3:                                                                  # the folder's tab, and what it was called
            c.hline(x + dx + sk + 10, x + dx + sk + 14, base - d, shade(page, 1.1)); c.hline(x + dx + 3, x + dx + 8, base - 2, shade(page, 0.7))


def _box_side(w=22.0, d=14.0, h=13.0, t=0.8):
    """A carton on its side, its mouth toward us, its four flaps open."""
    m = C3.Model()
    m.box(0, w, d - t, d, 0, h, 'bottom', 'dark')
    m.box(0, w, 0, d, 0, t, 'floor', 'fab')
    m.box(0, w, 0, d, h - t, h, 'roof', 'fab')
    m.box(0, t, 0, d, t, h - t, 'left', 'fab')
    m.box(w - t, w, 0, d, t, h - t, 'right', 'fab')
    m.add([(0.4, 0, 0.3), (w - 0.4, 0, 0.3), (w - 1.4, -6, 0.1), (1.4, -6, 0.1)], 'flap_b', 'fab')
    m.add([(0.4, 0, h), (w - 0.4, 0, h), (w - 1.2, -3.6, h + 3.6), (1.2, -3.6, h + 3.6)], 'flap_t', 'fab')
    m.add([(0, 0, 0.8), (0, 0, h - 0.8), (-4.4, -2.6, h - 1.8), (-4.4, -2.6, 1.6)], 'flap_l', 'fab')
    m.add([(w, 0, 0.8), (w, 0, h - 0.8), (w + 4.4, -2.6, h - 1.8), (w + 4.4, -2.6, 1.6)], 'flap_r', 'fab')
    return _mid(m, w, d)


def _crate_side(w=24.0, d=14.0, h=12.0, t=1.0):
    """A slatted crate on its side, its mouth toward us."""
    m = C3.Model()
    m.box(0, w, d - t, d, 0, h, 'bottom', 'dark')
    for k in range(3):
        y0 = 0.3 + k * (d - 2) / 3.0
        y1 = y0 + (d - 2) / 3.0 - 1.2
        m.box(0, w, y0, y1, 0, t, 'floor%d' % k, 'fab')
        m.box(0, w, y0, y1, h - t, h, 'roof%d' % k, 'fab')
        m.box(0, t, y0, y1, t, h - t, 'l%d' % k, 'fab')
        m.box(w - t, w, y0, y1, t, h - t, 'r%d' % k, 'fab')
    for x0, z0 in ((0, 0), (w - 2.0, 0), (0, h - 2.0), (w - 2.0, h - 2.0)):
        m.box(x0, x0 + 2.0, 0, d, z0, z0 + 2.0, 'post%d%d' % (x0 > 0, z0 > 0), 'post')
    return _mid(m, w, d)


def _mid(m, w, d):
    m.faces = [([(x - w / 2, y - d / 2, z) for x, y, z in p], a, b, [(x - w / 2, y - d / 2, z) for x, y, z in q]) for p, a, b, q in m.faces]
    return m


def _ball(c, x, y, r, col):
    K.sphere(c, x, y, r, r * 0.95, hexc(col), n=5, lo=0.55, hi=1.35)


def tins(c, x, b):
    """A carton of tins gone over: two still in its mouth, the rest where they rolled."""
    _put(c, x - 12, b - 5, _box_side(), 48, fab='b08a58', dark='6a4e30')
    _put(c, x - 6, b - 6, _lay(_tin(2.8, 7.0), 90, 60), 0, fab='3e6a8a', metal=METAL)
    _put(c, x - 1, b - 3, _tin(3.0, 7.0), 0, fab='d8b040', metal=METAL)
    _put(c, x + 8, b, _lay(_tin(), 90, 40), 0, fab='c0463a', metal=METAL)
    _put(c, x + 19, b - 2, _lay(_tin(), 90, -34), 0, fab='5a8a4a', metal=METAL)


def bottles(c, x, b):
    """A carton of bottles gone over."""
    _put(c, x - 12, b - 5, _box_side(), 48, fab='b08a58', dark='6a4e30')
    _put(c, x - 4, b - 5, _lay(_bottle(), 90, 150), 0, fab='3e5a3a', page='d8cfae')
    _put(c, x + 7, b - 1, _lay(_bottle(), 90, 196), 0, fab='6a4426', page='d8cfae')
    _put(c, x + 19, b - 3, _lay(_bottle(), 90, 24), 0, fab='3a5a72', page='d8cfae')


def veg(c, x, b):
    """The vegetable crate gone over: a cabbage in its mouth and one rolled clear, potatoes, carrots."""
    _put(c, x - 12, b - 5, _crate_side(), 46, fab='a07a4c', dark='54402a', post='7a5a38')
    _ball(c, x - 7, b - 8, 4.4, '6a8e42')
    c.line(x - 10, b - 9, x - 6, b - 5, hexc('a8c078')); c.line(x - 6, b - 11, x - 5, b - 7, hexc('a8c078'))
    _ball(c, x + 5, b - 4, 4.6, '7a9a4a')
    c.line(x + 2, b - 5, x + 6, b - 1, hexc('b4ca86')); c.line(x + 6, b - 8, x + 7, b - 3, hexc('b4ca86')); c.line(x + 3, b - 7, x + 5, b - 4, hexc('5a7a36'))
    for dx, dy, r, col in ((13, -2, 2.4, 'a8804a'), (17, -1, 2.0, 'b89058'), (-1, -1, 2.0, 'b08a52'), (21, -3, 2.2, 'a07844')):
        _ball(c, x + dx, b + dy, r, col)
    for x0, y0, n in ((9, -8, 8), (12, -6, 7)):                                     # two carrots, their tops still on
        for k in range(n):
            c.vline(x + x0 + k, b + y0 - (1 if k < n - 3 else 0), b + y0 + (1 if k < n // 2 else 0), shade(hexc('d0702a'), 1.18 - 0.05 * k))
        c.hline(x + x0 - 4, x + x0 - 1, b + y0 - 1, hexc('4e7a34')); c.hline(x + x0 - 5, x + x0 - 2, b + y0, hexc('6a9a48'))


def logs(c, x, b):
    """Split logs rolled out of the basket, their cut ends to us."""
    _put(c, x + 4, b - 5, _lay(_log(3.0, 14), 90, 44), 0, fab='5e4430', page='c8a474')
    _put(c, x + 13, b - 2, _lay(_log(3.0, 15), 90, 28), 0, fab='6a4e38', page='d6b486')
    _put(c, x + 2, b, _lay(_log(2.8, 12), 90, 52), 0, fab='72543c', page='d0ae7e')


def rubbish(c, x, b):
    """What a kitchen bin holds: peelings and tea leaves in a heap, a tin, balled paper, an egg box."""
    for dx, dy, r, col in ((-7, -2, 3.0, '6a5238'), (-3, -1.6, 3.4, '7a6040'), (1, -1.4, 2.6, '5a4632')):
        _ball(c, x + dx, b + dy, r, col)
    for dx, dy, col in ((-9, -3, 'c8a23a'), (-8, -4, 'e0c050'), (-7, -4, 'c8a23a'), (-4, -4, 'a8c070'), (-3, -4, '7a9a4a'), (-1, -3, 'c8a23a'), (0, -3, 'e0c050'), (-5, -1, '8a3a30'), (2, -2, 'b06a3a'), (-2, 0, 'c0a878'), (-6, 0, 'd0b888')):
        c.put(x + dx, b + dy, hexc(col))
    _put(c, x + 8, b - 3, _lay(_tin(2.8, 7.0), 90, 38), 0, fab='c0463a', metal=METAL)
    for dx, dy, r in ((15, -3, 2.8), (6, 0, 2.2)):
        _ball(c, x + dx, b + dy, r, 'd8d2c0')
        c.line(int(x + dx - 1), int(b + dy - 1), int(x + dx + 1), int(b + dy), hexc('a49e8c')); c.put(int(x + dx), int(b + dy - 2), hexc('f2ecdc'))
    for k in range(8):                                                              # the egg box, upside down: a row of humps
        c.vline(x + 18 + k, b - 2 - (1 if k % 3 == 1 else 0), b, shade(hexc('8e8a80'), (1.22, 1.05, 0.82)[k % 3]))
    c.hline(x + 18, x + 25, b + 1, hexc('4a463e'))


def linen(c, x, b):
    """The airing cupboard on the floor: bath towels in a heap, the spare toilet rolls."""
    CL = {'a': 0, 'b': 1, 'c': 1}
    keep = list(FP.CLOTH)
    FP.CLOTH[0], FP.CLOTH[1] = hexc('6a94a0'), hexc('ded6c2')
    try:
        FP.clothes_pile(c, x - 24, b, CL)
    finally:
        FP.CLOTH[:] = keep
    P3.spare_roll(c, x + 16, b - 2)
    P3.spare_roll(c, x + 24, b)
    c.hline(x + 8, x + 13, b, hexc('f2ecdf')); c.hline(x + 9, x + 14, b + 1, hexc('b8b2a2'))


def _pan(r=5.6, h=5.6, grip=9.0):
    """A saucepan: its steel side, the dark inside, a black handle. Made so that `_lay(_pan(), 90, 90)` lies on its side, its mouth to us, the handle's end down on the floor to the left."""
    m = C3.Model()
    C3.prism(m, 0, 0, r, 0, h, 'side', 'metal', 16)
    C3.prism(m, 0, 0, r - 0.9, h, h + 0.12, 'inside', 'dark', 16)
    C3.prism(m, 0.6, 0, r - 2.4, h + 0.12, h + 0.2, 'depth', 'deep', 12)
    a = math.pi - math.acos(r / (r + grip))                                         # (the way the handle points, so that the end of it touches the floor)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    q = [(u[0] * k + v[0] * e, u[1] * k + v[1] * e) for k, e in ((r - 0.6, -0.8), (r + grip, -0.8), (r + grip, 0.8), (r - 0.6, 0.8))]
    m.add([(x, y, h - 0.4) for x, y in q], 'handle_t', 'fab')
    m.add([(x, y, h - 1.8) for x, y in q], 'handle_b', 'fab')
    for n in range(4):
        e, f = q[n], q[(n + 1) % 4]
        m.add([(e[0], e[1], h - 1.8), (f[0], f[1], h - 1.8), (f[0], f[1], h - 0.4), (e[0], e[1], h - 0.4)], 'handle%d' % n, 'fab')
    return m


def _drawer(w=23.0, d=5.0, h=15.0, t=1.0):
    """A cutlery drawer pulled right out, on its side: we look into it (its compartments), its painted front with the knob is the left end."""
    m = C3.Model()
    m.box(0, w, d - t, d, 0, h, 'floor', 'inner')
    m.box(0, w, 0, d, 0, t, 'side0', 'fab')
    m.box(0, w, 0, d, h - t, h, 'side1', 'fab')
    m.box(w - t, w, 0, d, t, h - t, 'back', 'fab')
    m.box(0, w - t, 1.0, d - t, h * 0.42, h * 0.42 + 1.0, 'part0', 'fab')           # one long partition, one across
    m.box(w * 0.58, w * 0.58 + 1.0, 1.0, d - t, h * 0.42 + 1.0, h - t, 'part1', 'fab')
    m.box(-1.6, 0, -1.2, d + 0.6, -0.0, h + 0.9, 'front', 'paint')
    m.box(-2.9, -1.6, d / 2 - 1.2, d / 2 + 1.2, h / 2 - 1.2, h / 2 + 1.2, 'knob', 'metal')
    return _mid(m, w, d)


STEEL = hexc('c4cacc')


def _cutlery(c, kind, x, y, slope=0):
    """A knife, a fork, a spoon or a wooden spoon lying on the floor, its handle's end at x, y, eleven pixels long, rising `slope` rows to the right."""
    L = K.Layer(c)
    lc = L.c
    at = lambda k: y - int(round(slope * k / 10.0))
    grip = {'knife': hexc('3a332e'), 'wood': hexc('b48a56')}.get(kind, STEEL)
    for k in range(11):
        lc.put(x + k, at(k), shade(grip if k < 5 or kind == 'wood' else STEEL, 1.16 - 0.03 * k))
    if kind == 'knife':
        for k in range(5, 10):
            lc.put(x + k, at(k) - 1, shade(STEEL, 1.3))
    elif kind == 'fork':
        for k in (8, 9, 10):
            lc.put(x + k, at(8) - 1, shade(STEEL, 1.25)); lc.put(x + k, at(8), shade(STEEL, 0.55)); lc.put(x + k, at(8) + 1, shade(STEEL, 0.95))
        lc.put(x + 7, at(8) - 1, STEEL); lc.put(x + 7, at(8) + 1, STEEL)
    elif kind in ('spoon', 'wood'):
        for k in (8, 9, 10):
            lc.put(x + k, at(9) - 1, shade(grip, 1.28)); lc.put(x + k, at(9), shade(grip, 0.72 if k == 9 else 1.0)); lc.put(x + k, at(9) + 1, shade(grip, 0.86 if k < 10 else 0.7))
    L.flush()


def crockery(c, x, b):
    """A cupboard of crockery on the floor: a pan on its side, plates in pieces, one that did not break, a cup."""
    _put(c, x - 13, b - 3, _lay(_pan(), 90, 68), 0, metal='9aa2a6', dark='4a4a4e', deep='2a282c', fab='2a2a2e')
    P3.plate_down(c, x + 7, b - 6, r=6.5, china=hexc('e6e2d6'), band=hexc('4a6a9a'))
    P3.plate_broken(c, x - 7, b + 1, hexc('e2ddd0'))
    P3.cup_lying(c, x + 16, b - 3, hexc('b8493c'), hexc('5a2a22'))
    P3.plate_broken(c, x + 14, b + 2, hexc('cfd8dc'))
    for dx, dy, col in ((-13, 1, 'e2ddd0'), (-9, 2, 'cfc8b8'), (11, 0, '4a6a9a'), (10, 1, 'e2ddd0'), (-2, -4, 'e2ddd0'), (29, -2, 'cfd8dc')):
        c.put(x + dx, b + dy, hexc(col))


def cutlery(c, x, b):
    """The cutlery drawer pulled out and dropped on its side, what was in it over the floor."""
    _put(c, x - 14, b - 5, _drawer(), -30, fab='c49a66', inner='5c432a', paint='dcd4bc', metal='6a6e72')
    for kind, dx, dy, sl in (('wood', 3, -8, -2), ('fork', 12, -9, 1), ('spoon', 16, -5, -1), ('knife', -4, -3, 1), ('fork', 5, 0, -1), ('knife', 18, 1, 1), ('spoon', -11, 1, 0)):
        _cutlery(c, kind, x + dx, b + dy, sl)


def medicine(c, x, b):
    """The bathroom cabinet emptied by somebody who wanted something out of it: a chemist's bottle and what was in it, a blister pack, a box of plasters, toothpaste and brush, shampoo leaking."""
    L = K.Layer(c)                                                                  # the toothbrush
    for k in range(11):
        L.c.put(x - 25 + k, b - 7 - k // 6, shade(hexc('3a78a8'), 1.2 - 0.03 * k))
    L.c.hline(x - 17, x - 15, b - 9, hexc('f2f0ea'))
    L.flush()
    L = K.Layer(c)                                                                  # toothpaste, squeezed in the middle
    for k, h in enumerate((3, 3, 3, 2, 2, 2, 3, 3, 3, 2, 2)):
        for r in range(h):
            L.c.put(x - 27 + k, b - r, shade(hexc('e8e6e0') if k < 9 else hexc('b8493c'), 0.74 + 0.18 * r))
    L.c.hline(x - 25, x - 21, b - 1, hexc('b8493c'))
    L.flush()
    q = C3.Model()                                                                  # brown glass, its cap off
    C3.prism(q, 0, 0, 2.9, 0, 8.0, 'glass', 'fab', 14)
    C3.prism(q, 0, 0, 3.0, 2.2, 5.6, 'label', 'page', 14)
    C3.prism(q, 0, 0, 2.1, 8.0, 9.2, 'neck', 'fab', 12)
    C3.prism(q, 0, 0, 1.5, 9.2, 9.3, 'mouth', 'dark', 10)
    _put(c, x - 8, b - 3, _lay(q, 90, 196), 0, fab='a86428', page='efe9d8', dark='3a1e0c')
    for dx, dy, col in ((0, -2, 'f4f0e6'), (1, -2, 'c8c2b4'), (2, 0, 'f4f0e6'), (3, 0, 'c8c2b4'), (-2, 0, 'f4f0e6'), (-1, 0, 'c8c2b4'), (5, -1, 'f4f0e6'), (6, -1, 'c8c2b4'), (0, 1, 'd87a6a'), (1, 1, 'b05a4c'), (-6, 1, 'f4f0e6'), (4, 2, 'd87a6a'), (5, 2, 'b05a4c')):
        c.put(x + dx, b + dy, hexc(col))
    K.cyl(c, x - 11, b - 1, b + 1, 1.8, hexc('f2f0ea'), ry=0.7)                     # the cap
    box = C3.Model()                                                                # plasters
    box.box(0, 11, 0, 5, 0, 6.0, 'box', 'fab')
    box.box(2.0, 9.0, -0.05, 0, 2.0, 4.0, 'print', 'page')
    _put(c, x + 7, b - 6, _mid(box, 11, 5), -24, fab='e8c4a0', page='8a5a3a')
    for k in range(9):                                                              # a blister pack, some of it pressed out
        for r in range(4):
            c.put(x + 7 + k + r // 2, b + 1 - r, shade(hexc('b8bec4'), (1.2, 1.0, 1.05, 1.3)[r] - 0.02 * k))
        if k % 2 == 1:
            c.put(x + 7 + k, b, hexc('f4f0e6') if k < 5 else hexc('4a4e54')); c.put(x + 8 + k, b - 2, hexc('f4f0e6') if k < 7 else hexc('4a4e54'))
    c.hline(x + 7, x + 15, b + 2, hexc('5a5e64'))
    P3.spill(c, x + 24, b + 1, 7, 1.7, hexc('8ab4b0'))
    m = C3.Model()                                                                  # the shampoo, on its side
    C3.prism(m, 0, 0, 3.0, 0, 10.0, 'body', 'fab', 14)
    C3.prism(m, 0, 0, 3.1, 2.8, 7.2, 'label', 'page', 14)
    C3.prism(m, 0, 0, 1.5, 10.0, 12.4, 'cap', 'metal', 10)
    _put(c, x + 25, b - 3, _lay(m, 90, 22), 0, fab='4e9a92', page='efe9d8', metal='e8e4d8')


def coat_stand(col):
    """A coat stand knocked over: the pole along the floor and the coat still on it; the hat has come off and lies by it."""
    c = Canvas(60, 90)
    FF.coat_stand(c, 20, 84, {'coat': FF.COATS[col]}, bare=True)
    img = sb.solid(c.img).rotate(-90, expand=True)
    img = sb.relight(img.crop(img.getbbox()))
    out = Canvas(img.width + 14, img.height)
    out.img.paste(img, (0, 0), img)
    x, b = img.width + 5, img.height - 1
    hat = hexc('3a3a42')
    out.px = out.img.load()
    K.sphere(out, x, b - 3, 4.0, 3.6, hat, n=5, lo=0.55, hi=1.5)                       # a bowler: the crown, its band, the brim it stands on
    out.hline(x - 4, x + 3, b - 2, hexc('8a2e3a')); out.hline(x - 7, x + 6, b - 1, shade(hat, 1.25)); out.hline(x - 6, x + 5, b, shade(hat, 0.55))
    img = sb.solid(out.img)
    img.info['mat'] = 'wood'
    return img


LIKE = lambda i: {r: ([s for s in _styles_of(r) if ITEMS[i].get('styles') is None or ITEMS[i]['styles'].get(s)]) for r, w in ITEMS[i]['rooms'].items() if w}


def _styles_of(room):
    return [k.split('/')[1] for k in LIB['recipes'] if k.split('/')[0] == room]


ANY = {'study': ['den', 'library', 'office', 'radio'], 'living_room': ['cosy', 'lodge', 'mid', 'parlour']}
OWN = {
    # name: (picture, {room: [styles]}, {'as': the standing piece it is, 'with': what must be in the room})
    'wheelchair': (_over(FM.wheelchair_model(), 'back', 6.0, -60, {'metal': hexc('b4bcc0'), 'tyre': hexc('34343a'), 'fab': hexc('4c4c56'), 'arm': hexc('3a3a40'), 'blanket': hexc('7a5a8a')}, 'metal'),
                   LIKE('wheelchair'), {'as': 'wheelchair'}),
    'books': (lambda: _shot(books, 'soft'), ANY, {}),
    'papers': (lambda: _shot(papers, 'soft'), {'study': ['den', 'library', 'office', 'radio']}, {}),
    'tins': (lambda: _shot(tins, 'card'), {'kitchen': ['classic', 'hoarder', 'student']}, {}),
    'bottles': (lambda: _shot(bottles, 'card'), {'kitchen': ['classic', 'country', 'retro']}, {}),
    'veg': (lambda: _shot(veg, 'wood'), {'kitchen': ['country', 'hoarder']}, {'as': 'crate_veg'}),
    'logs': (lambda: _shot(logs, 'wood'), {'living_room': ['cosy', 'lodge', 'parlour']}, {}),
    'rubbish': (lambda: _shot(rubbish, 'soft'), {'kitchen': ['classic', 'country', 'hoarder', 'retro', 'student']}, {}),
    'crockery': (lambda: _shot(crockery, 'metal'), {'kitchen': ['classic', 'country', 'hoarder', 'retro', 'student']}, {}),
    'cutlery': (lambda: _shot(cutlery, 'wood'), {'kitchen': ['classic', 'country', 'hoarder', 'retro', 'student']}, {}),
    'medicine': (lambda: _shot(medicine, 'metal'), {'bathroom': ['avocado', 'gilded', 'pink', 'tub', 'wetroom']}, {}),
    'linen': (lambda: _shot(linen, 'soft'), {'bathroom': ['avocado', 'gilded', 'pink', 'tub', 'wetroom']}, {}),
}
for _n, (_m, _p, _w) in CHAIRS.items():
    for _k, (_how, _lean, _yaw) in POSES.items():
        _lib = _w.get('as') or _w.get('like')
        OWN['chair_%s:%s' % (_n, _k)] = (_over(_m, _how, _lean, _yaw, _p), LIKE(_lib) if _lib else {_w['at'][0]: [_w['at'][1]]}, _w)
for _s, _v in (('club', 'red'), ('club', 'mustard'), ('wing', 'green'), ('club', 'brown'), ('club', 'grey'), ('wing', 'rose'), ('club', 'teal')):
    _f = FP.FABRICS[_v]
    _for = ITEMS['armchair']['variants']['%s_%s_l35' % (_s, _v)]['params']['for']
    _pal = {'fab': _f, 'fab_lt': shade(_f, 1.14), 'wood': hexc('3a2618')}
    for _k, (_how, _lean, _yaw) in {'b': ('back', 6.0, 200), 's': ('side', 7.0, 28), 't': ('side', -7.0, -60)}.items():
        OWN['armchair_%s:%s' % (_v, _k)] = (_over(C3.build(_s, True), _how, _lean, _yaw, _pal, 'soft'), {r: [s for s in ss if s in _for] for r, ss in LIKE('armchair').items()}, {'as': 'armchair'})
for _c in ('green', 'grey', 'mustard', 'navy'):
    OWN['coat_stand:' + _c] = ((lambda col: lambda: coat_stand(col))(_c), None, {'as': 'coat_stand', 'like': 'coat_stand_' + _c})


# ---------------------------------------------------------------------------------------------------------------------------------- the messes
# (how, what, turn, x from the middle): '.' stands / lies on the floor; '+' is let go on them and comes down when something barges in; '=' is let go too, but wedged there for good. A name with a
# colon, or one in OWN, is drawn here and lies as it is drawn (its turn is 0).
MESS = {
    # bedrooms
    'chair_dark':      [('.', 'chair_bed_dark:r', 0, 0)],
    'chair_oak':       [('.', 'chair_bed_oak:l2', 0, 0)],
    'chair_white':     [('.', 'chair_bed_white:l', 0, 0)],
    'chest_case':      [('.', 'chest_drawers_dark_b3', 90, 0), ('+', 'suitcase_green', 0, 2)],
    'chest_clothes':   [('.', 'clothes_pile_blue_red', 0, 24), ('.', 'chest_drawers_light_b3', -90, -10)],
    'case_clothes':    [('.', 'suitcase_brown', 90, -14), ('.', 'clothes_pile_green_grey', 0, 8)],
    'crate_chair':     [('.', 'crate_bedside_pine_b3', 90, 0), ('+', 'chair_bed_dark:l2', 0, 0)],
    'nightstand_case': [('.', 'nightstand_wood_light_b3', -90, -10), ('.', 'suitcase_brown', 0, 16)],
    'nightstand_down': [('.', 'nightstand_wood_dark_b3', 90, 0)],
    'stool_case':      [('.', 'suitcase_tan', 0, 0), ('+', 'stool_dressing_oak_rose', 180, 0)],
    'office_down':     [('.', 'chair_office:r', 0, 0)],
    'kid_chairs':      [('.', 'chair_kid_red:r', 0, -11), ('.', 'chair_kid_blue:b', 0, 12)],
    'kid_crate':       [('.', 'crate_bedside_grey_b3', 90, 0), ('+', 'chair_kid_yellow:l2', 0, 0)],
    'wheelchair_down': [('.', 'wheelchair', 0, 0)],
    'boxes_clothes':   [('.', 'boxes_stack_open_b3', -90, -10), ('.', 'clothes_pile_plum_tan', 0, 20)],
    # living rooms, studies
    'armchair_red':    [('.', 'armchair_red:s', 0, 0)],
    'armchair_mustard': [('.', 'armchair_mustard:s', 0, 0)],
    'armchair_green':  [('.', 'armchair_green:s', 0, 0)],
    'armchair_brown':  [('.', 'armchair_brown:s', 0, 0)],
    'armchair_grey':   [('.', 'armchair_grey:s', 0, 0)],
    'armchair_table':  [('.', 'armchair_rose:s', 0, -12), ('.', 'side_table_round_b3', 90, 20)],
    'coat_navy':       [('.', 'coat_stand:navy', 0, 0)],
    'coat_mustard':    [('.', 'coat_stand:mustard', 0, 0)],
    'trunk_table':     [('.', 'trunk_leather_b3', 0, -8), ('+', 'side_table_drawer_b3', 90, -4)],
    'table_round':     [('.', 'side_table_round_b3', 90, 0)],
    'table_books':     [('.', 'side_table_drawer_b3', -90, -20), ('.', 'books', 0, 12)],
    'clock_oak':       [('.', 'clock_grandfather_oak_b3', 90, 0)],
    'clock_mahogany':  [('.', 'clock_grandfather_mahogany_b3', -90, 0)],
    'kidney_over':     [('.', 'coffee_table_kidney', 180, 0)],
    'tea_over':        [('.', 'coffee_table_tea', 90, 0)],
    'pallet_pouf':     [('.', 'coffee_table_pallet', 180, 0), ('+', 'pouf_teal', 90, 4)],
    'lamp_pouf':       [('.', 'pouf_mustard', 0, 14), ('+', 'lamp_floor_black', -72, 0)],
    'lamp_brass':      [('.', 'lamp_floor_brass', 90, 0)],
    'logs_out':        [('.', 'log_basket_wicker', -90, -14), ('.', 'logs', 0, 10)],
    'guitar_down':     [('.', 'guitar_stand_acoustic', 90, 0)],
    'books_out':       [('.', 'books', 0, 0)],
    'cabinet_papers':  [('.', 'filing_cabinet_grey_b3', 90, -12), ('.', 'papers', 0, 14)],
    'papers_out':      [('.', 'papers', 0, 0)],
    'easel_down':      [('.', 'easel_blank', -90, 0)],
    'boxes_down':      [('.', 'boxes_stack_open_b3', 90, 0)],
    'boxes_table':     [('.', 'boxes_stack_closed_b3', 0, -10), ('.', 'side_table_drawer_b3', -90, 18)],
    # dining rooms: chairs of the set round that very table
    'family_chair':    [('.', 'chair_family:r', 0, 0)],
    'family_chairs':   [('.', 'chair_family:l', 0, -13), ('.', 'chair_family:b', 0, 14)],
    'family_pile':     [('.', 'chair_family:l', 0, 0), ('+', 'chair_family:r', 0, 2)],
    'formal_chair':    [('.', 'chair_formal:l2', 0, 0)],
    'formal_chairs':   [('.', 'chair_formal:r', 0, -14), ('.', 'chair_formal:b', 0, 18)],
    'shared_chair':    [('.', 'chair_shared_green:r', 0, 0)],
    'shared_chairs':   [('.', 'chair_shared_dark:l', 0, -13), ('.', 'chair_shared_white:b', 0, 14)],
    'shared_pile':     [('.', 'chair_shared_white:r', 0, 0), ('+', 'chair_shared_green:l2', 0, -2)],
    'party_chair':     [('.', 'chair_party_pink:r', 0, 0)],
    'party_chairs':    [('.', 'chair_party_blue:l', 0, -11), ('.', 'chair_party_pink:b', 0, 11)],
    'diner_chair':     [('.', 'chair_diner:r', 0, 0)],
    # kitchens
    'classic_chair':   [('.', 'chair_classic:r', 0, 0)],
    'retro_chair':     [('.', 'chair_retro:l2', 0, 0)],
    'country_chair':   [('.', 'chair_country:r', 0, 0)],
    'classic_pile':    [('.', 'chair_classic:l', 0, 0), ('+', 'chair_classic:r', 0, 3)],
    'bin_green':       [('.', 'pedal_bin_green', -90, -14), ('.', 'rubbish', 0, 12)],
    'bin_steel':       [('.', 'pedal_bin_steel', -90, -14), ('.', 'rubbish', 0, 12)],
    'crockery_out':    [('.', 'crockery', 0, 0)],
    'cutlery_out':     [('.', 'cutlery', 0, 0)],
    'tins_out':        [('.', 'tins', 0, 0)],
    'bottles_out':     [('.', 'bottles', 0, 0)],
    'veg_out':         [('.', 'veg', 0, 0)],
    # kitchens and bathrooms
    'mop_yellow':      [('.', 'bucket_mop_yellow', -90, 0)],
    'mop_blue':        [('.', 'bucket_mop_blue', -90, 0)],
    # bathrooms
    'mop_red':         [('.', 'mop_bucket3d_red_b3', -90, 0)],
    'basket_plastic':  [('.', 'laundry_basket3d_plastic_b3', -90, 0)],
    'basket_wicker':   [('.', 'laundry_basket3d_wicker_b3', 90, 0)],
    'basket_white':    [('.', 'laundry_basket3d_white_b3', 90, 0)],
    'champagne_down':  [('.', 'champagne_stand_gold_b3', 90, 0)],
    'linen_out':       [('.', 'linen', 0, 0)],
    'medicine_out':    [('.', 'medicine', 0, 0)],
}
# The same thing in two or three colours is still one thing: together they are dealt as often as any other (`weight` in the JSON, by the first word of the name; the rest 1).
WEIGHT = {'mop': 0.34, 'clock': 0.5, 'coat': 0.5}
# What a room has ONE of, whatever it is called (by kind: `laundry_basket` and `laundry_basket3d` are both the washing basket), besides the library's own "one of a kind" groups.
ONE_KINDS = ('laundry_basket', 'cleaning', 'coat_stand', 'coffee_table', 'floor_lamp', 'pouf', 'trunk', 'long_case_clock', 'dressing_stool', 'art_supplies', 'filing_cabinet', 'chest_of_drawers')
# ...or by its own name, where the kind is wider than the thing (two chairs of different sorts are no fault).
ONE_IDS = ('chair_wood', 'chair_office', 'wheelchair', 'armchair', 'guitar_stand', 'log_basket', 'champagne_stand', 'pedal_bin', 'nightstand_wood', 'crate_bedside', 'boxes_stack', 'crate_veg')
# What the PAINTED rooms show of all that, and the tables their chairs belong to (one picture: the game cannot ask it, so it is written down here; every module must be named).
PAINTED = {
    'bedroom': ['nightstand_wood', 'suitcase'], 'bedroom_b': ['chair_office', 'nightstand_wood', 'pouf'], 'bedroom_c': ['wheelchair', 'nightstand_wood'], 'bedroom_d': ['boxes_stack'], 'bedroom_e': [],
    'bathroom': ['laundry_basket3d'], 'bathroom_b': [], 'bathroom_c': ['champagne_stand'], 'bathroom_d': [], 'bathroom_e': ['laundry_basket3d'],
    'study': [], 'study_b': ['chair_office', 'armchair', 'filing_cabinet'], 'study_c': ['armchair', 'chest_drawers'], 'study_d': [], 'study_e': ['easel'],
    'kitchen': ['table_kitchen'], 'kitchen_b': ['table_kitchen'], 'kitchen_c': ['table_kitchen'], 'kitchen_d': ['table_kitchen'], 'kitchen_e': ['table_kitchen'],
    'living_room': ['armchair', 'coffee_table', 'clock_grandfather'], 'living_room_b': ['armchair', 'coffee_table', 'clock_grandfather'], 'living_room_c': ['coffee_table', 'pouf', 'guitar_stand'],
    'living_room_d': ['armchair', 'coffee_table'], 'living_room_e': ['log_basket'],
    'dining_room': ['table_dining'], 'dining_room_b': ['table_dining', 'clock_grandfather', 'chest_drawers'], 'dining_room_c': ['table_dining', 'clock_grandfather', 'chest_drawers'], 'dining_room_d': ['table_dining'],
    'dining_room_e': ['table_dining', 'chest_drawers'],
}


def lib_id(name):
    ids = [k for k in ITEMS if name == k or name.startswith(k + '_')]
    if not ids:
        raise SystemExit('UPHEAVAL: %s is no piece of the library' % name)
    return max(ids, key=len)


def homes(name):
    """{room: [styles]} a piece belongs in: its library record (rooms, styles, the variant's own), or OWN's."""
    if name in OWN and OWN[name][1] is None:
        name = OWN[name][2]['like']                      # at home wherever the library's own is
    elif name in OWN:
        return {r: list(s) for r, s in OWN[name][1].items() if s}
    i = lib_id(name)
    rec, rest = ITEMS[i], name[len(i) + 1:]
    vs = [v for v in rec['variants'] if rest == v or rest.startswith(v + '_b')]
    if not vs:
        raise SystemExit('UPHEAVAL: %s has no variant %s' % (i, rest))
    par = rec['variants'][max(vs, key=len)].get('params', {})
    out = {}
    for room, st in LIKE(i).items():
        st = [s for s in st if (par.get('for') is None or s in par['for']) and s not in par.get('not', [])]
        if st:
            out[room] = st
    return out


def home_of(rows):
    out = None
    for r in rows:
        h = homes(r[1])
        out = h if out is None else {k: [s for s in v if s in h.get(k, [])] for k, v in out.items()}
    return {k: sorted(v) for k, v in sorted(out.items()) if v}


def stands_for(name):
    """The library piece this would have been, standing (None: there are always more of them, or it was never one)."""
    if name in OWN:
        return OWN[name][2].get('as')
    return lib_id(name)


def heap(rows):
    h = Heap()
    for mark, name, turn, cx in rows:
        if name in OWN:
            img = OWN[name][0]()
            if mark in '+=':
                h.rest(img, cx)
            else:
                h.floor(img, cx)
        elif mark in '+=':
            h.settle(name, turn, cx)
        else:
            h.floor(piece(name, turn), cx)
    return h


def build():
    files, table, bad = {}, {}, []
    for name, rows in MESS.items():
        h = heap(rows)
        img = h.picture()
        at = home_of(rows)
        if not at:
            bad.append('%s: there is no home with all of its pieces' % name)
        if img.width > MAX_W or img.height > MAX_H:
            bad.append('%s is %dx%d, over %dx%d' % (name, img.width, img.height, MAX_W, MAX_H))
        sheet, recs = h.record()
        for q, r in zip(recs, rows):
            q['loose'] = r[0] == '+'
            for k in ('back', 'plank', 'turn'):
                del q[k]
        box = h.img.getbbox()
        base = Heap()
        for q, r in zip(h.pieces, rows):
            if r[0] != '+':
                base.at(q['img'], q['x'], q['y'])
        files[name + '.png'], files[name + '_pieces.png'] = img, sheet
        falls = any(r[0] == '+' for r in rows)
        if falls:
            files[name + '_base.png'] = base.img.crop(box)
        ids = [i for i in (stands_for(r[1]) for r in rows) if i]
        one = sorted({i for i in ids if i in ONE_IDS} | {'kind:' + ITEMS[i]['kind'] for i in ids if ITEMS[i].get('kind') in ONE_KINDS})
        table[name] = {'rooms': at, 'one': one, 'with': sorted({OWN[r[1]][2]['with'] for r in rows if r[1] in OWN and OWN[r[1]][2].get('with')}), 'w': img.width, 'h': img.height,
                       'weight': WEIGHT.get(name.split('_')[0], 1.0), 'falls': falls, 'pieces': recs}
    painted = {}
    for m, ids in PAINTED.items():
        painted[m] = sorted(set(ids) | {'kind:' + ITEMS[i]['kind'] for i in ids if ITEMS[i].get('kind')})
    for k, rec in LIB['recipes'].items():                                          # and every home has something of its own to turn over, laid out or painted
        room, style = k.split('/')
        shown = painted[room + ('' if rec['legacy'] == 0 else '_' + 'abcde'[rec['legacy']])]
        some = [n for n in table if style in table[n]['rooms'].get(room, [])]
        there = [n for n in some if fits(table[n], room, style, shown or ('nothing',))]
        if len(some) < 3 or len(there) < 2:
            bad.append('%s has only %s, %s of them in its painted room' % (k, some, len(there)))
    return files, {'messes': table, 'painted': painted}, bad


def fits(t, room, style, shown=()):
    return style in t['rooms'].get(room, []) and not any(o in shown for o in t['one']) and all(w in shown or not shown for w in t['with'])


def main():
    check = '--check' in sys.argv
    files, table, bad = build()
    os.makedirs(OUT, exist_ok=True)
    text = json.dumps(table, indent=1, sort_keys=True) + '\n'
    path = os.path.join(OUT, 'upheaval.json')
    for f, img in files.items():
        p = os.path.join(OUT, f)
        if not check:
            Image.frombytes('RGBA', img.size, img.tobytes()).save(p)
        elif not os.path.exists(p) or Image.open(p).convert('RGBA').tobytes() != img.tobytes():
            bad.append('out of date: ' + os.path.relpath(p, ROOT))
    for f in sorted(os.listdir(OUT)):                                            # (a mess that was taken off the list leaves nothing behind)
        if f.endswith('.png') and f not in files:
            if check:
                bad.append('left over: ' + f)
            else:
                for p in (os.path.join(OUT, f), os.path.join(OUT, f + '.import')):
                    if os.path.exists(p):
                        os.remove(p)
    if not check:
        open(path, 'w', encoding='utf8').write(text)
    elif not os.path.exists(path) or open(path, encoding='utf8').read() != text:
        bad.append('out of date: ' + os.path.relpath(path, ROOT))
    if '--sheet' in sys.argv:
        o = Image.new('RGB', (9 * 84, ((len(MESS) - 1) // 9 + 1) * 72), (104, 92, 80))
        for i, n in enumerate(MESS):
            im = files[n + '.png']
            o.paste(im, ((i % 9) * 84 + 2, (i // 9) * 72 + 68 - im.height), im)
        o.resize((o.width * 3, o.height * 3), 0).save(sys.argv[sys.argv.index('--sheet') + 1])
    messes, painted = table['messes'], table['painted']
    for key, rec in LIB['recipes'].items():
        room, style = key.split('/')
        n = [m for m in messes if fits(messes[m], room, style)]
        mod = room + ['', '_b', '_c', '_d', '_e'][int(rec['legacy'])]
        if mod not in painted:
            bad.append('PAINTED does not say what %s shows' % mod)
            continue
        p = [m for m in messes if fits(messes[m], room, style, painted[mod] or ('nothing',))]
        if '--homes' in sys.argv:
            print('%-24s %2d laid out, %2d in %-14s %s' % (key, len(n), len(p), mod, ' '.join(n)))
        if len(n) < 3 or len(p) < 2:
            bad.append('only %d for a %s (%d in its painted room)' % (len(n), key, len(p)))
    for b in bad:
        print('UPHEAVAL: ' + b)
    if not bad:
        print('upheaval current' if check else 'wrote %d messes' % len(messes))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())

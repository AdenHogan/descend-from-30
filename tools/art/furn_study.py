"""THE STUDY — desks with their chairs, filing cabinets, tall bookcases, the radio room's gear and the painter's studio (owner round 47f: "expand to other module types too… a big pass").

A study is a SHELL plus PIECES laid by the planner, in five STYLES — den (the green-papered den with the mahogany partners desk, the banker's lamp and the cork board), office (the grey
open-plan cubicle: a steel desk, a computer, a printer, a swivel chair), library (the maroon-papered library of two tall bookcases, a portrait, a wing chair and a reading lamp), radio (the
hobbyist's radio room: a trestle table of amateur radio gear, a street map with pins, shelves of boxed parts) and studio (the painter's white-brick studio: canvases leaning, an easel,
a paint-stained table, shelves of tins). A desk carries its chair behind it, like the dining table carries its chairs.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import chair3d as C3
import furn as F
import propkit as K
from furnlib import piece
from furn_case import _book
from furn_living2 import FIN_C, BRASS, BRASS_LT
import pixlib
import props3d
from pixlib import hexc, shade, mix

STEEL = {'body': hexc('8a929a'), 'lt': hexc('b8c0c8'), 'dk': hexc('5a626a'), 'out': hexc('2a2e34'), 'handle': hexc('d8dce0')}


# ================================================================================================================================ desks
def _desk_variants():
    return {'mahogany': {'kind': 'mahogany', 'for': ['den']}, 'steel': {'kind': 'steel', 'for': ['office']}, 'writing': {'kind': 'writing', 'for': ['library']},
            'trestle': {'kind': 'trestle', 'open_kind': 'lid', 'for': ['radio']}, 'bench': {'kind': 'bench', 'open_kind': 'lid', 'for': ['studio']}}


@piece('desk_study', 68, 40, 'front', rooms={'study': 10}, styles=None, tags=('work', 'storage', 'desk'), variants=_desk_variants(), limit=1, feet=(110, 114),
       needs={'tag': 'bin_desk', 'dx': [70, 73], 'dx_left': [-17, -14], 'chance': 0.6, 'optional': True},
       slots=({'id': 'top', 'dx0': 6, 'dx1': 62, 'dy': -27, 'top': True, 'kinds': ('desk', 'small', 'lamp')},),
       anchors=({'name': 'desk', 'dx': 34, 'dy': -24, 'top': True}, {'name': 'desk_drawer', 'dx': 12, 'dy': -12, 'if': {'kind': ('mahogany', 'steel', 'writing')}}, {'name': 'desk_drawer', 'dx': 31, 'dy': -5, 'if': {'kind': ('trestle', 'bench')}}),
       opens={'kind': 'drawer', 'frames': 3, 'anchor': 'desk_drawer'},
       note='the study\'s desk with its chair behind it: a mahogany partners desk with a green leather top and a swivel leather chair (den), a grey steel desk with a laminate top and an office chair (office), a small walnut writing desk (library), a steel trestle for the transmitters (radio), a long splashed bench (studio)')
def desk_study(c, ox, oy, p):
    k = p['kind']
    x0, x1 = ox + 2, ox + 65
    top, base = oy - 27, oy
    c.shadow((x0 + x1) // 2, base + 1, 36, 2, 100)
    if k == 'mahogany':
        _chair_behind(c, ox + 34, oy - 6, 'wing', hexc('7a3a30'))
        _desk_body(c, x0, x1, top, base, FIN_C['walnut'], leather=hexc('2a5a3e'), drawers=True)
    elif k == 'steel':
        _chair_behind(c, ox + 20, oy - 6, 'office', hexc('2e2e34'))
        _desk_body(c, x0, x1, top, base, STEEL, leather=hexc('d8d4c4'), drawers=True, steel=True)
    elif k == 'writing':
        _chair_behind(c, ox + 34, oy - 6, 'wing', hexc('3e5a4a'))
        _desk_body(c, ox + 8, ox + 59, top + 2, base, FIN_C['oak'], leather=hexc('5a2e2a'), drawers=True)
    elif k == 'trestle':
        steel = STEEL
        c.rect(x0, top + 1, x1, top + 4, hexc('7a7e82'))                                                  # a steel trestle table: a thick plank top on two A-frame legs
        c.hline(x0, x1, top + 1, hexc('b8bcc0'))
        c.hline(x0, x1, top + 4, hexc('3a3e42'))
        for lx in (x0 + 4, x1 - 4):
            c.line(lx, top + 5, lx - 4, base, steel['dk'])
            c.line(lx, top + 5, lx + 4, base, steel['dk'])
            c.line(lx + 1, top + 5, lx - 3, base, steel['body'])
            c.line(lx + 1, top + 5, lx + 5, base, steel['body'])
        c.hline(x0 + 8, x1 - 8, base - 8, steel['dk'])
        props3d.box_on_floor(c, x0 + 22, x0 + 36, base, 8, 4, hexc('a88a5c'), 'papers', p['open'])        # a cardboard box shoved underneath: it opens when the table is searched
    else:                                                                                                  # the painter's bench: planks over trestles, daubed with paint
        wood = hexc('b8b8a8')
        c.rect(x0, top + 2, x1, top + 5, wood)
        c.hline(x0, x1, top + 2, hexc('d8d8c8'))
        c.hline(x0, x1, top + 5, hexc('6a6a5a'))
        for lx in (x0 + 3, x1 - 5):
            c.rect(lx, top + 6, lx + 2, base, hexc('8a8a7a'))
            c.vline(lx, top + 6, base, hexc('b0b0a0'))
        c.hline(x0 + 4, x1 - 4, base - 9, hexc('8a8a7a'))
        props3d.box_on_floor(c, x0 + 21, x0 + 37, base, 7, 4, hexc('8a6844'), 'odds', p['open'])          # the paint box under it: rags, tubes, a brush or two
        rng = random.Random(3)
        for _ in range(26):
            c.put(rng.randint(x0 + 1, x1 - 1), rng.randint(top + 2, top + 4), hexc(rng.choice(('d8483a', '3a7ad8', 'e0b830', '3a9a52', 'a85ac8', 'f0ece0'))))


def _chair_behind(c, cx, by, kind, col):
    if kind == 'office':
        C3.office_chair_at(c, cx, by, 0, {'fab': col, 'metal': hexc('3a3a3d')}, plan={}, key='study_chair', outline=hexc('111114'))
    else:
        pal = {'fab': col, 'fab_lt': shade(col, 1.14), 'wood': hexc('3a2618')}
        C3.armchair(c, cx, by, 0, pal, style='wing')


def _desk_body(c, x0, x1, top, base, f, leather, drawers, steel=False):
    """A pedestal desk. `drawers`: its drawers face us (a partners desk has them on both sides); without, we see its BACK - raised panels on the pedestals and a modesty panel between them (the baked study:
    "people would have their drawers where their chair is", owner round 14)."""
    c.rect(x0, top + 4, x1, base, f['out'])
    kx0, kx1 = x0 + 17, x1 - 17                                                                           # the kneehole
    c.rect(kx0, top + 4, kx1, base - 1, shade(f['dk'], 0.5))
    c.hline(kx0, kx1, top + 4, shade(f['dk'], 0.3))
    def panel(px0, py0, px1, py1, body):
        c.rect(px0, py0, px1, py1, shade(body, 0.72))
        c.rect(px0 + 1, py0 + 1, px1 - 1, py1 - 1, shade(body, 1.06))
        c.hline(px0 + 1, px1 - 1, py0 + 1, f['lt']); c.vline(px0 + 1, py0 + 1, py1 - 1, shade(f['lt'], 0.94))
        c.hline(px0 + 1, px1 - 1, py1 - 1, f['dk']); c.vline(px1 - 1, py0 + 2, py1 - 1, f['dk'])
        c.hline(px0 + 1, px1 - 1, py1, shade(f['dk'], 0.6))
    if not drawers:
        c.rect(kx0, top + 5, kx1, base - 5, shade(f['body'], 0.8)); c.hline(kx0, kx1, top + 5, shade(f['dk'], 0.6)); c.hline(kx0, kx1, base - 5, f['out'])
        panel(kx0 + 3, top + 8, kx1 - 3, base - 8, shade(f['body'], 0.8))
    for (p0, p1) in ((x0 + 1, x0 + 15), (x1 - 15, x1 - 1)):                                              # the two pedestals
        c.rect(p0, top + 4, p1, base - 1, f['body'])
        c.vline(p0, top + 4, base - 1, f['lt'])
        c.vline(p1, top + 4, base - 1, f['dk'])
        if not drawers:
            m = (top + base) // 2 + 1
            panel(p0 + 2, top + 7, p1 - 2, m - 1, f['body']); panel(p0 + 2, m + 1, p1 - 2, base - 3, f['body'])
            continue
        n = 3
        h = (base - 1 - (top + 5)) // n
        for k in range(n):
            y0 = top + 5 + k * h
            if k == 1 and p0 == x0 + 1:
                pixlib.front(p0 + 1, y0, p1 - 1, y0 + h - 2, kind='drawer', depth=8, holds='papers')                                              # (this one opens: tools/art/openables.py)
            c.rect(p0 + 1, y0, p1 - 1, y0 + h - 2, shade(f['body'], 0.95))
            c.hline(p0 + 1, p1 - 1, y0, f['lt'])
            c.hline(p0 + 1, p1 - 1, y0 + h - 2, f['dk'])
            hx = (p0 + p1) // 2
            c.hline(hx - 2, hx + 1, y0 + h // 2 - 1, f['handle'])
            c.put(hx - 2, y0 + h // 2 - 1, BRASS_LT if not steel else hexc('f0f4f8'))
    c.rect(x0 - 1, top, x1 + 1, top + 3, f['lt'])                                                         # the top
    c.hline(x0 - 1, x1 + 1, top, shade(f['lt'], 1.2))
    c.rect(x0 + 3, top - 1, x1 - 3, top + 2, leather)                                                      # the inset leather / laminate
    c.hline(x0 + 3, x1 - 3, top - 1, shade(leather, 1.3))
    c.hline(x0 - 1, x1 + 1, top + 4, f['out'])
    if not drawers:
        return
    c.hline(kx0 + 2, kx1 - 2, top + 5, f['dk'])
    c.rect(kx0 + 3, top + 5, kx1 - 3, top + 7, f['body'])                                                  # the pencil drawer
    c.put((kx0 + kx1) // 2, top + 6, BRASS_LT if not steel else hexc('f0f4f8'))


# ================================================================================================================================ things on a desk
@piece('lamp_banker', 14, 20, 'top', rooms={'study': 7}, styles={'den': 8, 'library': 5, 'office': 1}, tags=('light', 'lamp'), on=('lamp', 'desk'), limit=1,
       variants={'green': {'shade': '2e6a46'}, 'amber': {'shade': 'b8742a'}}, lights=({'dx': 7, 'dy': -14, 'kind': 'table', 'top': True},),
       note='a banker\'s lamp: a brass stem and base under a long green glass shade, the light pooling on the leather')
def lamp_banker(c, ox, oy, p):
    shd = hexc(p['shade'])
    K.contact_shadow(c, ox + 7, oy + 0.5, 6, 1.3, 95)
    L = K.Layer(c)
    lc = L.c
    K.cyl(lc, ox + 5, oy - 2, oy - 1, 3.4, BRASS, ry=1.0, gloss=True)
    lc.vline(ox + 5, oy - 12, oy - 2, BRASS)
    lc.vline(ox + 6, oy - 12, oy - 2, shade(BRASS, 0.7))
    for x in range(ox + 1, ox + 13):                                                                      # the long shade
        f = (x - ox - 1) / 11.0
        for y in range(oy - 17 + (1 if x > ox + 9 else 0), oy - 11 + (1 if x > ox + 9 else 0)):
            lc.put(x, y, shade(shd, 0.7 + 0.7 * (1.0 - f)) if y > oy - 16 else shade(shd, 1.4 - 0.5 * f))
    lc.hline(ox + 1, ox + 12, oy - 12, hexc('f8e8a8'))
    L.flush()


@piece('typewriter', 16, 11, 'top', rooms={'study': 5}, styles={'den': 6, 'library': 5, 'radio': 2}, tags=('small', 'work'), on=('desk',), limit=1,
       variants={'black': {'body': '2a2a2e'}, 'green': {'body': '3e5a4a'}},
       note='a manual typewriter with a sheet in the roller: a curved key bank, a round-keyed front, the carriage on top')
def typewriter(c, ox, oy, p):
    body = hexc(p['body'])
    K.contact_shadow(c, ox + 8, oy + 0.5, 8, 1.3, 95)
    L = K.Layer(c)
    lc = L.c
    K.slab(lc, ox + 1, oy - 6, ox + 15, oy - 1, body, d=3, top=shade(body, 1.3))
    lc.rect(ox + 2, oy - 11, ox + 14, oy - 8, shade(body, 0.8))
    lc.rect(ox + 4, oy - 13, ox + 12, oy - 10, hexc('ece6d4'))                                            # the paper in the roller
    for k in range(4):
        lc.put(ox + 3 + k * 3, oy - 4, hexc('d8d4c4'))
    L.flush()


@piece('globe', 14, 18, 'top', rooms={'study': 5}, styles={'library': 7, 'den': 4}, tags=('small',), on=('desk', 'small'), limit=1, edge=True,
       variants={'blue': {'sea': '3a5a8a'}, 'old': {'sea': 'b8a060'}},
       note='a globe on a wooden stand: tilted on its brass meridian, blue seas and pale continents (or a yellowed old one)')
def globe(c, ox, oy, p):
    """(owner round 49f: "this globe looks like it is floating") a round walnut foot with a lit rim and a brass ring, a stem you can see, the brass meridian arc that holds the sphere
    running down to the stem, and the sphere sitting low on it, its shadow on the foot."""
    sea = hexc(p['sea'])
    wood, wood_lt, wood_dk = hexc('6a4630'), hexc('8a6446'), hexc('3e2818')
    K.contact_shadow(c, ox + 7, oy + 0.5, 7, 1.4, 120)
    L = K.Layer(c)
    lc = L.c
    cx = ox + 7
    K.cyl(lc, cx, oy - 2, oy - 1, 4.6, wood, ry=1.1, lo=0.62, hi=1.10)                     # the foot
    lc.hline(cx - 3, cx + 3, oy - 2, wood_lt)                                              # its lit top edge
    lc.hline(cx - 4, cx + 4, oy - 1, BRASS)                                                # a brass ring round the foot
    lc.rect(cx - 1, oy - 6, cx, oy - 3, wood)                                              # the stem
    lc.vline(cx - 1, oy - 6, oy - 3, wood_lt)
    lc.vline(cx, oy - 6, oy - 3, wood_dk)
    cy = oy - 11
    K.sphere(lc, cx, cy, 5.6, 5.6, sea, gloss=True)
    land = hexc('c8b880') if p['sea'] == '3a5a8a' else hexc('9a7a3a')
    for (dx, dy, r) in ((-2, -2, 2.2), (2, 1, 1.9), (-1, 3, 1.5)):
        K.sphere(lc, cx + dx, cy + dy, r, r * 0.8, land)
    import math
    for k in range(0, 17):                                                                 # the brass meridian: an arc round the right and lower side of the globe, down to the stem
        t = math.radians(105 - k * 11.0)
        mx, my = int(round(cx + 6.6 * math.cos(t))), int(round(cy - 6.6 * math.sin(t)))
        lc.put(mx, my, BRASS if k % 3 else shade(BRASS, 1.3))
    lc.put(cx, cy + 6, BRASS); lc.put(cx, cy + 7, BRASS) if cy + 7 < oy - 6 else None
    L.flush()


@piece('papers_pile', 22, 8, 'top', rooms={'study': 8}, styles=None, tags=('small', 'paper'), on=('desk',), limit=2,
       variants={'tidy': {'n': 5}, 'messy': {'n': 8}},
       note='a pile of papers and a folder: squared off on a tidy desk, slid and fanned on a messy one')
def papers_pile(c, ox, oy, p):
    import furn_small3d
    furn_small3d.papers_pile(c, ox, oy, p)


@piece('computer_crt', 26, 26, 'top', rooms={'study': 7}, styles={'office': 8, 'radio': 1}, tags=('small', 'work'), on=('desk',), limit=1,
       variants={'beige': {'case': 'd8d0b8'}, 'grey': {'case': '8a8e94'}},
       anims=({'kind': 'static', 'dx': 5, 'dy': -17, 'w': 12, 'h': 9, 'color': '4a9a6a', 'top': True},),
       opens={'kind': 'screen_off', 'frames': 1, 'anchor': 'terminal'}, anchors=({'name': 'terminal', 'dx': 10, 'dy': -10, 'top': True},),
       note='an early desktop computer: a deep CRT monitor with a green phosphor glow, a keyboard in front and the beige base box under it')
def computer_crt(c, ox, oy, p):
    case = hexc(p['case'])
    on = p['open'] <= 0.001
    K.contact_shadow(c, ox + 13, oy + 0.5, 13, 1.4, 95)
    L = K.Layer(c)
    lc = L.c
    K.slab(lc, ox + 1, oy - 5, ox + 24, oy - 1, case, d=2, top=shade(case, 1.15))                           # the base box
    K.slab(lc, ox + 3, oy - 20, ox + 18, oy - 6, case, d=3, top=shade(case, 1.2))                          # the monitor
    lc.rect(ox + 5, oy - 18, ox + 16, oy - 9, hexc('15221a') if on else hexc('101414'))
    if on:
        for ty in (oy - 17, oy - 15, oy - 13, oy - 11):
            lc.hline(ox + 6, ox + 6 + (ty % 5) + 3, ty, hexc('5ac48a'))
    lc.hline(ox + 5, ox + 16, oy - 18, shade(hexc('15221a'), 1.6))
    lc.rect(ox + 4, oy - 3, ox + 21, oy - 1, shade(case, 0.88))                                           # the keyboard
    for kx in range(ox + 5, ox + 21, 2):
        lc.put(kx, oy - 3, shade(case, 1.2))
    L.flush()


# ================================================================================================================================ cabinets and shelves
@piece('filing_cabinet', 26, 44, 'wall', rooms={'study': 7}, styles={'den': 6, 'office': 8, 'radio': 3, 'library': 1, 'studio': 2}, tags=('storage', 'files'), depth=5,
       variants={'grey': {'f': 'grey'}, 'green': {'f': 'green'}, 'cream': {'f': 'cream'}},
       slots=({'id': 'top', 'dx0': 3, 'dx1': 22, 'dy': -42, 'top': True, 'kinds': ('small', 'desk')},),
       anchors=({'name': 'filing_cabinet', 'dx': 13, 'dy': -26}, {'name': 'filing_lower', 'dx': 13, 'dy': -10}), opens={'kind': 'drawer', 'frames': 3, 'anchor': 'filing_cabinet'}, feet=(105, 108),
       note='a steel filing cabinet of three drawers with label holders and recessed handles; the top drawer pulls out when searched')
def filing_cabinet(c, ox, oy, p):
    col = {'grey': hexc('8a929a'), 'green': hexc('5a7a62'), 'cream': hexc('d0c8ae')}[p['f']]
    lt, dk, out = shade(col, 1.25), shade(col, 0.68), shade(col, 0.4)
    x0, x1 = ox + 1, ox + 24
    top, base = oy - 42, oy
    c.shadow((x0 + x1) // 2, base + 1, 14, 2, 100)
    c.rect(x0 - 1, top, x1 + 1, base, out)
    c.rect(x0, top + 1, x1, base - 1, col)
    c.vline(x0, top + 1, base - 1, lt)
    c.vline(x1, top + 1, base - 1, dk)
    c.hline(x0, x1, top + 1, lt)
    h = 13
    for k in range(3):
        y0 = top + 3 + k * (h + 1)
        if k == 0:
            pixlib.front(x0 + 1, y0, x1 - 1, y0 + h - 1, kind='drawer', depth=10, holds='files')                                              # (it opens: tools/art/openables.py)
        c.rect(x0 + 1, y0, x1 - 1, y0 + h - 1, shade(col, 0.96))
        c.hline(x0 + 1, x1 - 1, y0, lt)
        c.hline(x0 + 1, x1 - 1, y0 + h - 1, dk)
        c.rect(x0 + 8, y0 + 2, x0 + 15, y0 + 4, hexc('ece6d4'))                                       # the label holder
        c.hline(x0 + 8, x0 + 15, y0 + 2, shade(col, 0.5))
        c.hline(x0 + 7, x0 + 16, y0 + 8, hexc('d8dce0'))                                              # the recessed handle
        c.hline(x0 + 7, x0 + 16, y0 + 9, dk)
    c.rect(x0, base - 2, x1, base - 1, dk)


@piece('bookcase_tall', 36, 74, 'wall', rooms={'study': 8, 'living_room': 3}, styles={'library': 9, 'den': 6, 'studio': 1, 'cosy': 2}, tags=('books', 'storage'), depth=6,
       variants={'mahogany': {'fin': 'walnut', 'seed': 2}, 'oak': {'fin': 'oak', 'seed': 6}, 'ladder': {'fin': 'walnut', 'seed': 4, 'ladder': True}},
       slots=({'id': 'top', 'dx0': 4, 'dx1': 32, 'dy': -72, 'top': True, 'kinds': ('small',)},),
       anchors=({'name': 'bookcase_upper', 'dx': 18, 'dy': -52}, {'name': 'bookcase_lower', 'dx': 18, 'dy': -22}), feet=(105, 108),
       note='a tall library bookcase with a moulded cornice, five shelves of books of every height with a few lying flat and gaps where one was taken, a panelled cupboard base — one with a library ladder on a brass rail')
def bookcase_tall(c, ox, oy, p):
    f = FIN_C[p['fin']]
    rng = random.Random(p['seed'])
    x0, x1 = ox + 1, ox + 34
    top, base = oy - 72, oy
    c.shadow((x0 + x1) // 2, base + 1, 20, 2, 100)
    c.rect(x0 - 1, top, x1 + 1, base - 3, f['out'])
    c.rect(x0 + 2, top + 5, x1 - 2, base - 15, shade(f['dk'], 0.4))
    for (sx0, sx1, lit) in ((x0, x0 + 1, True), (x1 - 1, x1, False)):
        c.rect(sx0, top + 3, sx1, base - 3, f['body'])
        c.vline(sx0, top + 3, base - 3, f['lt'] if lit else f['dk'])
    c.rect(x0 - 2, top, x1 + 2, top + 2, f['lt'])                                                         # the cornice
    c.hline(x0 - 2, x1 + 2, top, shade(f['lt'], 1.25))
    c.hline(x0 - 1, x1 + 1, top + 3, f['body'])
    c.hline(x0 - 1, x1 + 1, top + 4, shade(f['dk'], 0.7))
    shelf_ys = [top + 17 + k * 12 for k in range(5)]
    bays = []
    yb = top + 5
    for sy in shelf_ys:
        bays.append((yb, sy - 1))
        yb = sy + 2
    for (ya, yb2), sy in zip(bays, shelf_ys):
        x = x0 + 3
        bay_h = yb2 - ya + 1
        while x < x1 - 4:
            if rng.random() < 0.08:
                x += rng.randint(1, 3)
                continue
            w = rng.choice((2, 2, 3, 3, 3, 4))
            if x + w > x1 - 2:
                break
            _book(c, x, yb2, w, rng.randint(max(5, bay_h - 5), bay_h - 1), rng.choice(F.BOOKS), rng)
            x += w
        c.rect(x0 + 2, sy, x1 - 2, sy + 1, f['lt'])
        c.hline(x0 + 2, x1 - 2, sy, shade(f['lt'], 1.25))
        c.hline(x0 + 2, x1 - 2, sy + 2, shade(f['dk'], 0.5))
    c.rect(x0 + 1, base - 16, x1 - 1, base - 6, f['body'])                                                # the cupboard base
    c.hline(x0 + 1, x1 - 1, base - 16, f['lt'])
    c.rect(x0 + 4, base - 14, (x0 + x1) // 2 - 1, base - 8, shade(f['body'], 0.9))
    c.rect((x0 + x1) // 2 + 1, base - 14, x1 - 4, base - 8, shade(f['body'], 0.9))
    for hx in ((x0 + x1) // 2 - 3, (x0 + x1) // 2 + 2):
        c.vline(hx, base - 12, base - 10, BRASS)
    c.rect(x0, base - 5, x1, base - 3, f['dk'])
    for lx in (x0 + 1, x1 - 4):
        c.rect(lx, base - 3, lx + 3, base, f['body'])
    if p.get('ladder'):                                                                                   # a library ladder leaning on a brass rail
        c.line(x1 - 6, top + 6, x1 - 2, base - 8, hexc('8a6a46'))
        c.line(x1 - 8, top + 6, x1 - 4, base - 8, hexc('6a4a2e'))
        for k in range(8):
            c.hline(x1 - 7 + k // 2, x1 - 5 + k // 2, top + 12 + k * 7, hexc('8a6a46'))
        c.hline(x0 + 2, x1 - 2, top + 6, BRASS)


# ================================================================================================================================ the notice board
@piece('noticeboard', 40, 28, 'decor', rooms={'study': 8}, styles={'den': 9, 'office': 8, 'radio': 2}, tags=('notice', 'picture'), wall_y=(20, 34), limit=1,
       variants={'home': {'a': ('CALL', 'MUM'), 'b': ('VET', 'TUE'), 'c': 'MILK'}, 'work': {'a': ('TAX', 'DUE'), 'b': ('OFF', 'FRI'), 'c': 'RENT'}},
       note='a cork board pinned over with a snapshot and notes that each say one thing: CALL MUM, VET TUE, MILK — or TAX DUE, OFF FRI, RENT')
def noticeboard(c, ox, oy, p):
    import wall_art3d
    wall_art3d.noticeboard(c, ox, oy, p)


# ================================================================================================================================ the radio room (a hobbyist's)
@piece('radio_gear', 36, 20, 'top', rooms={'study': 8}, styles={'radio': 9}, tags=('small', 'radio'), on=('desk',), limit=1,
       variants={'set': {'k': 0}},
       opens={'kind': 'screen_off', 'frames': 1, 'anchor': 'radio_set'}, anchors=({'name': 'radio_set', 'dx': 14, 'dy': -8, 'top': True},), sound=None, anims=({'kind': 'blink', 'dx': 18, 'dy': -4, 'color': 'e8452e', 'top': True},),
       note='an amateur radio station on the table: a long transmitter with a row of dials and amber lights, a smaller receiver with a speaker grille, a coiled lead and a telescopic aerial')
def radio_gear(c, ox, oy, p):
    K.contact_shadow(c, ox + 18, oy + 0.5, 18, 1.4, 95)
    L = K.Layer(c)
    lc = L.c
    case = hexc('3a3e3a')
    K.slab(lc, ox + 1, oy - 11, ox + 26, oy - 1, case, d=3, top=hexc('5a5e58'))
    for x in range(ox + 5, ox + 23, 3):                                                                    # cooling slots in its lid
        lc.hline(x, x + 1, oy - 13, hexc('2a2e2a'))
    lc.rect(ox + 3, oy - 9, ox + 13, oy - 6, hexc('1c1410'))                                               # the tuning scale, lit from behind, its needle
    pixlib.front(ox + 4, oy - 8, ox + 12, oy - 7, kind='screen_off', glass=(24, 20, 16))                   # (it goes dark when the set is searched)
    lc.hline(ox + 4, ox + 12, oy - 8, hexc('f2c860')); lc.hline(ox + 4, ox + 12, oy - 7, hexc('d99a38'))
    for x in range(ox + 4, ox + 13, 2):
        lc.put(x, oy - 8, hexc('7a4a18'))
    lc.vline(ox + 9, oy - 8, oy - 7, hexc('c83a2a'))
    lc.rect(ox + 15, oy - 9, ox + 18, oy - 6, hexc('1c1c18')); lc.rect(ox + 15, oy - 8, ox + 18, oy - 7, hexc('e8e0c4')); lc.put(ox + 17, oy - 8, hexc('2a2a2a')); lc.put(ox + 16, oy - 7, hexc('8a4a3a'))   # the signal meter
    for (r_, row) in enumerate(('.hll.', 'hlmmd', 'lmmmd', 'mmmdk', '.dkk.')):                             # the big tuning knob
        for (k_, ch) in enumerate(row):
            if ch != '.':
                lc.put(ox + 20 + k_, oy - 8 + r_, {'h': hexc('d4d8d4'), 'l': hexc('a4aaa4'), 'm': hexc('767c76'), 'd': hexc('4c524c'), 'k': hexc('262a26')}[ch])
    lc.put(ox + 21, oy - 7, hexc('f0f0e8'))
    for x in range(ox + 3, ox + 18, 4):                                                                    # a row of small ones
        lc.put(x, oy - 4, hexc('c8ccc8')); lc.put(x + 1, oy - 4, hexc('8a908a')); lc.put(x, oy - 3, hexc('7a807a')); lc.put(x + 1, oy - 3, hexc('242824'))
    K.slab(lc, ox + 28, oy - 9, ox + 35, oy - 1, hexc('4a5a44'), d=2, top=hexc('6a7a62'))                   # the speaker beside it
    for y in range(oy - 7, oy - 2):
        for x in range(ox + 30, ox + 34):
            lc.put(x, y, hexc('26321f') if (x + y) % 2 else hexc('3c4a36'))
    lc.line(ox + 33, oy - 12, ox + 35, oy - 20, hexc('b8bcc0')); lc.put(ox + 35, oy - 20, hexc('eef0f0'))
    lc.vline(ox + 30, oy - 13, oy - 11, hexc('2a2a2a'))
    L.flush()


@piece('map_street', 46, 34, 'decor', rooms={'study': 6}, styles={'radio': 9, 'den': 2, 'office': 1}, tags=('picture', 'notice'), wall_y=(20, 34), limit=1, variants={'pins': {}},
       note='a large street map of the town pinned to the wall: a blue river, a grid of streets, and a scatter of coloured pins where the owner has made contact with someone')
def map_street(c, ox, oy, p):
    import wall_art3d
    wall_art3d.map_street(c, ox, oy, p)



# ================================================================================================================================ the studio
@piece('easel', 24, 52, 'floor', keep='tall', rooms={'study': 7}, styles={'studio': 9}, tags=('clutter', 'art'), limit=1,
       variants={'portrait': {'k': 'portrait'}, 'seascape': {'k': 'sea'}, 'blank': {'k': 'blank'}},
       anchors=({'name': 'easel', 'dx': 12, 'dy': -26},), feet=(108, 120),
       note='a wooden A-frame easel with a canvas on it — a half-finished portrait, a seascape with a sail, or a blank canvas — and a tray of tubes')
def easel(c, ox, oy, p):
    K.contact_shadow(c, ox + 12, oy + 0.5, 11, 1.4, 95)
    wood, wd, wl = hexc('9a7448'), hexc('5e4430'), hexc('c8a070')
    cx = ox + 12
    c.line(cx, oy - 46, cx, oy - 4, shade(wd, 0.9))                                                        # the rear leg, behind, its foot further back
    for s_ in (-1, 1):                                                                                     # the front legs: two rows of tone, feet on the floor
        c.line(cx + s_ * 9, oy, cx + s_ * 3, oy - 46, wood if s_ < 0 else shade(wood, 0.82))
        c.line(cx + s_ * 9 - s_, oy, cx + s_ * 3 - s_, oy - 46, wd)
        c.hline(cx + s_ * 9 - 1, cx + s_ * 9 + 1, oy, shade(wd, 0.7))
    c.rect(cx - 2, oy - 48, cx + 2, oy - 46, wood); c.hline(cx - 2, cx + 2, oy - 48, wl)                   # the head block and the clamp over the canvas
    c.rect(cx - 8, oy - 12, cx + 8, oy - 11, wood); c.hline(cx - 8, cx + 8, oy - 12, wl); c.hline(cx - 8, cx + 8, oy - 10, shade(wd, 0.8))   # a tray across the legs …
    for (tx, col) in ((cx - 6, hexc('c8483a')), (cx - 1, hexc('3a7ad8')), (cx + 4, hexc('e0b830'))):       # … with three tubes lying IN it
        c.hline(tx, tx + 2, oy - 14, shade(col, 1.25)); c.hline(tx, tx + 2, oy - 13, shade(col, 0.8)); c.put(tx + 3, oy - 13, hexc('e4e0d4'))
    c.rect(cx - 10, oy - 20, cx + 10, oy - 18, wood)                                                       # the ledge the canvas stands on
    c.hline(cx - 10, cx + 10, oy - 20, wl); c.hline(cx - 10, cx + 10, oy - 18, wd)
    cv = hexc('f0ece0')
    c.rect(cx - 9, oy - 45, cx + 9, oy - 21, cv)                                                           # the canvas, its bottom edge ON the ledge
    c.hline(cx - 9, cx + 9, oy - 45, hexc('fbf8ee')); c.vline(cx - 9, oy - 45, oy - 21, hexc('f8f4e8'))
    c.vline(cx + 9, oy - 45, oy - 21, hexc('b0ac9c')); c.hline(cx - 9, cx + 9, oy - 21, hexc('c4c0b0'))
    k = p['k']
    if k == 'portrait':                                                                                    # a sitter, half painted: the head finished, the coat still blocked in, the ground scrubbed on
        for y in range(oy - 43, oy - 22):
            for x in range(cx - 7, cx + 8):
                c.put(x, y, shade(hexc('46586a'), 1.10 - 0.020 * (y - (oy - 43)) - (0.10 if (x * 3 + y * 5) % 7 == 0 else 0.0)))
        for y in range(oy - 29, oy - 22):                                                                  # the coat: shoulders, a lapel
            hw = min(7, 3 + (y - (oy - 29)) * 2)
            for x in range(cx - hw, cx + hw + 1):
                c.put(x, y, shade(hexc('8a3230'), 1.12 if x < cx - 1 else 0.86))
        c.line(cx - 2, oy - 29, cx, oy - 25, hexc('e4dccc')); c.line(cx + 2, oy - 29, cx, oy - 25, hexc('b8b0a0'))
        c.rect(cx - 1, oy - 31, cx + 1, oy - 29, hexc('b98868'))                                           # the neck, in shade
        K.sphere(c, cx + 0.5, oy - 34.5, 3.4, 4.2, hexc('e0b898'), n=4)                                    # the head
        for x in range(cx - 3, cx + 4):                                                                    # hair, over the crown and down the far side
            c.vline(x, oy - 40 if abs(x - cx) < 3 else oy - 38, oy - 37 if x < cx + 3 else oy - 33, hexc('4a2c1c') if x > cx - 2 else hexc('6a4228'))
        c.put(cx - 1, oy - 35, hexc('2a1c14')); c.put(cx + 2, oy - 35, hexc('2a1c14')); c.put(cx, oy - 33, hexc('b98060')); c.hline(cx, cx + 1, oy - 32, hexc('a0483a'))
    elif k == 'sea':
        for y in range(oy - 43, oy - 22):
            t_ = (y - (oy - 43)) / 20.0
            c.hline(cx - 7, cx + 7, y, mix(hexc('7fb0d8'), hexc('dce8ec'), min(1.0, t_ * 2.0)) if t_ < 0.5 else mix(hexc('3f7aa6'), hexc('1e4468'), (t_ - 0.5) * 2.0))
        for (dx, dy, n_) in ((-6, -31, 4), (3, -30, 3), (-3, -27, 5), (1, -24, 5)):                        # the light on the swell
            c.hline(cx + dx, cx + dx + n_, oy + dy, hexc('8fc0dc'))
        c.poly([(cx, oy - 39), (cx + 4, oy - 33), (cx, oy - 33)], hexc('f8f4e8')); c.vline(cx, oy - 39, oy - 33, hexc('c8c4b4'))
        c.hline(cx - 3, cx + 4, oy - 32, hexc('5a3420')); c.hline(cx - 2, cx + 3, oy - 31, hexc('3a2214'))
    else:                                                                                                  # primed, a pencilled horizon and a few dabs trying a colour
        for y in range(oy - 43, oy - 22):
            for x in range(cx - 7, cx + 8):
                if (x * 7 + y * 3) % 11 == 0:
                    c.put(x, y, hexc('e4dfd0'))
        c.hline(cx - 7, cx + 7, oy - 32, hexc('b8b4a6')); c.line(cx - 5, oy - 32, cx - 1, oy - 38, hexc('c0bcae')); c.line(cx - 1, oy - 38, cx + 4, oy - 32, hexc('c0bcae'))
        for (dx, dy, col) in ((-6, -26, 'c8803a'), (-4, -26, 'd8a04a'), (-6, -24, '4a7a9a')):
            c.rect(cx + dx, oy + dy, cx + dx + 1, oy + dy + 1, hexc(col))


@piece('canvases_leaning', 44, 54, 'wall', rooms={'study': 7}, styles={'studio': 9, 'library': 1}, tags=('storage', 'art'), depth=0,
       variants={'stack': {'k': 0}, 'few': {'k': 1}},
       anchors=({'name': 'canvases', 'dx': 20, 'dy': -26},), feet=(105, 108),
       note='a stack of framed and stretched canvases leaning against the wall, backs out, the front one turned round to show a seascape with a sail')
def canvases_leaning(c, ox, oy, p):
    """(No depth to extrude: they are thin things stood on their edges and leant on the wall, not a chest - the lean had given them a cupboard's side.)"""
    import props3d as PR
    c.shadow(ox + 22, oy + 1, 24, 2, 100)
    layers = [(ox + 2, 38, 52, 'd8ceb0', 'b48a58'), (ox + 9, 30, 44, 'cfc4a2', 'a67c4c'), (ox + 15, 24, 39, 'd4caae', 'be945f')] if p['k'] == 0 else [(ox + 4, 32, 45, 'd8ceb0', 'b48a58'), (ox + 14, 24, 40, 'cfc4a2', 'a67c4c')]
    for (x, w, h, linen, wood) in layers:                                                                   # backs to us: the stretchers, the raw linen
        PR.canvas_back(c, x, oy - h, x + w - 1, oy, hexc(linen), hexc(wood))
        if x != layers[0][0]:
            for y in range(oy - h + 1, oy + 1):                                                             # each throws its shade on the one behind
                c.put(x - 1, y, hexc('1a1410', 90))
    PR.seascape(c, ox + 20, oy - 35, ox + 42, oy)                                                          # the front one turned round: a boat at sea


@piece('paint_shelf', 28, 52, 'wall', rooms={'study': 6}, styles={'studio': 9, 'radio': 1}, tags=('storage', 'art', 'books'), depth=5,
       variants={'pine': {'fin': 'oak'}},
       anchors=({'name': 'paint_shelf_upper', 'dx': 14, 'dy': -38}, {'name': 'paint_shelf_lower', 'dx': 14, 'dy': -14}), feet=(105, 108),
       note='a pine shelving unit of paint tins, jars of brushes, bottles of turps and tubes — rows of labelled tins with drips of colour down the sides')
def paint_shelf(c, ox, oy, p):
    f = FIN_C[p['fin']]
    x0, x1 = ox + 1, ox + 26
    top, base = oy - 50, oy
    c.shadow((x0 + x1) // 2, base + 1, 15, 2, 100)
    c.rect(x0 - 1, top, x1 + 1, base, f['out'])
    back = shade(f['dk'], 0.5)
    c.rect(x0, top + 1, x1, base - 1, back)
    prev = top
    for sy in (top + 16, top + 33, base - 3):
        c.hline(x0 + 1, x1 - 1, prev + 1, shade(back, 0.6)); c.vline(x0 + 1, prev + 1, sy - 1, shade(back, 0.7))
        c.rect(x0, sy, x1, sy + 1, f['lt'])
        c.hline(x0, x1, sy + 2, f['dk'])
        prev = sy + 2
    c.vline(x0, top + 1, base - 1, f['lt'])
    c.vline(x1, top + 1, base - 1, f['dk'])
    rng = random.Random(2)
    steel = hexc('b4babe')
    for row, ya in enumerate((top + 16, top + 33, base - 3)):
        x = x0 + 2
        while x + 5 < x1:
            col = hexc(rng.choice(('d8483a', '3a7ad8', 'e0b830', '3a9a52', 'a85ac8', 'f0ece0', 'c8c8c0')))
            w = rng.choice((5, 5, 6)) if x + 6 < x1 else 5
            h = rng.choice((8, 9, 10)) if row else rng.choice((6, 8))
            for k in range(w):                                                                             # a round tin: bare steel top and foot, its colour on the band
                fx = (1.12, 1.3, 1.0, 0.86, 0.68, 0.56)[k if w == 6 else (0, 1, 2, 3, 5)[k]]
                c.vline(x + k, ya - h, ya - 1, shade(steel, fx))
                c.vline(x + k, ya - h + 2, ya - 2, shade(col, fx))
            c.hline(x + 1, x + w - 2, ya - h, shade(steel, 1.34)); c.hline(x + 1, x + w - 2, ya - h + 1, shade(steel, 0.6)); c.put(x, ya - h, back); c.put(x + w - 1, ya - h, back)      # the lid sunk in its rim
            c.hline(x + 1, x + w - 3, ya - h + 4, hexc('efe9d8')); c.put(x + w - 2, ya - h + 4, hexc('b8b2a0'))                                                                  # the label
            if rng.random() < 0.5:
                c.vline(x + 1 + rng.randint(0, w - 3), ya - h + 1, ya - h + 3, shade(col, 1.25))        # a drip of colour
            x += w + 1


@piece('printer_stand', 28, 36, 'floor', keep='stand', rooms={'study': 6}, styles={'office': 9}, tags=('clutter', 'work'), limit=1,
       variants={'cream': {'case': 'd8d0b8'}},
       anchors=({'name': 'printer', 'dx': 14, 'dy': -22},), feet=(108, 120),
       note='a printer on a wire stand: a beige dot-matrix with a fan of paper feeding out and a spill of printouts on the floor')
def printer_stand(c, ox, oy, p):
    case = hexc(p['case'])
    K.contact_shadow(c, ox + 14, oy + 0.5, 14, 1.4, 95)
    L = K.Layer(c)
    lc = L.c
    for lx in (ox + 3, ox + 24):
        lc.vline(lx, oy - 22, oy - 1, hexc('8a8e94'))
        lc.vline(lx + 1, oy - 22, oy - 1, hexc('5a5e64'))
    lc.rect(ox + 2, oy - 22, ox + 26, oy - 21, hexc('8a8e94'))
    lc.rect(ox + 2, oy - 12, ox + 26, oy - 11, hexc('8a8e94'))
    K.slab(lc, ox + 4, oy - 31, ox + 24, oy - 23, case, d=3, top=shade(case, 1.2))
    lc.rect(ox + 6, oy - 29, ox + 22, oy - 28, shade(case, 0.7))
    lc.rect(ox + 9, oy - 37, ox + 19, oy - 33, hexc('ece6d4'))                                            # paper standing out of the back
    lc.rect(ox + 8, oy - 24, ox + 20, oy - 15, hexc('f4f0e4'))                                            # a sheet fanning from the front
    for k in range(3):
        lc.hline(ox + 9, ox + 19, oy - 22 + k * 3, hexc('b8b4a4'))
    lc.rect(ox + 5, oy - 4, ox + 13, oy - 2, hexc('ece6d4'))                                              # printouts spilled below
    lc.rect(ox + 15, oy - 3, ox + 22, oy - 1, hexc('d8d4c4'))
    L.flush()


@piece('waste_bin', 14, 16, 'floor', keep='rubbish', rooms={'study': 6}, styles={'office': 8, 'den': 4, 'library': 2, 'studio': 3, 'radio': 1}, tags=('clutter', 'rubbish', 'bin_desk'), limit=1, companion_only=True,
       variants={'wire': {'col': '4a4e54', 'wire': True}, 'steel': {'col': '8a9098'}},
       feet=(110, 116), anchors=({'name': 'trashcan', 'dx': 7, 'dy': -8},),
       note='a waste basket beside the desk: black wire mesh or dented steel, crumpled paper heaped over the rim (owner round 49f: it stood alone in the middle of the room — it is only ever put at a desk now)')
def waste_bin(c, ox, oy, p):
    col = hexc(p['col'])
    K.contact_shadow(c, ox + 7, oy + 0.5, 7, 1.2, 95)
    L = K.Layer(c)
    lc = L.c
    K.frustum(lc, ox + 7, oy - 12, oy - 1, 5.6, 4.4, col, ry_t=1.6, ry_b=1.2, inner=hexc('1a1a1e'), rim=shade(col, 1.3))
    if p.get('wire'):
        for k in range(-4, 5, 2):
            lc.vline(int(ox + 7 + k), oy - 11, oy - 2, shade(col, 0.6))
        lc.hline(ox + 3, ox + 11, oy - 7, shade(col, 0.6))
    for (dx, dy, r) in ((-2, -13, 2.2), (1, -14, 2.4), (3, -12, 2.0)):
        K.sphere(lc, ox + 7 + dx, oy + dy, r, r, hexc('ece6d4'))
    L.flush()


@piece('sketches_wall', 36, 28, 'decor', rooms={'study': 6}, styles={'studio': 9, 'library': 1}, tags=('picture', 'art'), wall_y=(20, 36), limit=1, variants={'sheets': {}},
       note='sheets of paper pinned to the plaster: a line drawing of a sailing boat, a watercolour of tulips in a blue vase, and a row of paint tubes hung below on a string')
def sketches_wall(c, ox, oy, p):
    import wall_art3d
    wall_art3d.sketches_wall(c, ox, oy, p)
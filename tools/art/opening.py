#!/usr/bin/env python3
"""THE OPENING — the exterior shot a NEW GAME begins on (owner round 35: "a nice pixel art exterior image of our building,
clouds in the sky, city scape in the background. Camera pans up the building, then the title of the game, fade to black, then the
run information").

THREE LOOKS (owner round 35b: "three versions for different run times… a player loading a file might be on a run 2 or 3 save…
that exterior can also be used to show more damage and disaster outside"): run 1 MORNING (an ordinary spring morning: the front door whole and
lit), run 2 AFTERNOON (a smoke-dimmed day, the lamps on, more broken windows, the doors stopped up from inside, what people dropped on the path),
run 3 NIGHT (a charcoal deck lit from below by the fires, rain, a breach in the wall, one lamp left, the garden full of those who ran). Files are `<layer>_<run>.png` + `opening_meta_<run>.json`. The BURNT FLOORS are NOT baked: the game reads this playthrough's real
fire (`WorldState.fire_intensity`) and lays `burn.png`'s charred windows, soot and animated flames on those floors.

ONE look at a time, drawn at the game's native look (288x162 shown at 4x = the 1152x648 screen) as PARALLAX LAYERS the game slides at
different rates while the camera climbs the tower from the street to the roof:

    sky.png    p 0.30   the sky and a low sun (opening_sky.py)        (288 x 330)
    clouds.png  --      an atlas of pixel clouds, placed + drifted by the game (opening_meta.json "clouds")
    far.png    p 0.50   pale hazy skyline, a crane, a radio mast      (288 x 230)
    mid.png    p 0.75   darker towers with window grids, rooftop kit  (288 x 300)
    scene.png  p 1.00   THE BUILDING (30 floors: opening_facade.py), its front doors (opening_front.py)   (288 x 526)
    garden.png p 1.18   the communal garden in front of it: path, walls, trees, what lies there (opening_garden.py; who moves there: opening_figures.py)
    fore.png   p 1.30   a telegraph pole + wires + crows              (288 x 200)

The building's three sections read like the corridors inside it (owner: sectional identity): floors 21-30 faded hotel stone with a
cornice, 11-20 brick, 1-10 grey institutional concrete, getting more dilapidated downward — a sheet hung out saying HELP, a burnt
stretch with soot, boarded and broken windows, a few lamps still on. Floor 30 (where you wake) keeps one warm window.

Everything the game animates (smoke from the burnt windows, a flickering lamp, the roof beacon, the clouds, birds) is listed in
`assets/opening/opening_meta.json` in each layer's own pixel coordinates.

    python3 tools/art/opening.py            # writes assets/opening/*
    python3 tools/art/opening.py --preview  # also docs/art_reference/opening.png (composites at several camera heights)
    python3 tools/art/opening.py --check    # the gate: regenerate in memory, compare to the files on disk
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from PIL import Image  # noqa: E402
from pixlib import Canvas, hexc, mix, shade  # noqa: E402
import opening_sky  # noqa: E402
import opening_city  # noqa: E402
import opening_birds  # noqa: E402
import opening_facade  # noqa: E402
import opening_figures  # noqa: E402
import opening_front  # noqa: E402
import opening_garden  # noqa: E402

RUNS = (1, 2, 3)
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'opening')

W = 288
VIEW_H = 162

# ---- the building (scene.png coordinates) -----------------------------------------------------------------------------
BX0, BX1 = 78, 209                 # facade, inclusive (132 wide)
BAYS = 8
BAY_W = 15
INNER_X0 = BX0 + 6                 # 6 px pilaster each side, 8 bays of 15 between
FH = 14                            # a floor
TOP_Y = 30                         # floor 30's top edge
LOBBY_Y = TOP_Y + 30 * FH          # 450
LOBBY_H = 32
GROUND_Y = LOBBY_Y + LOBBY_H       # 482 — the sidewalk's top
SCENE_H = 526
PARAPET_Y = 22

SKY_H, FAR_H, MID_H, FORE_H = 330, 230, 300, 200
GARDEN_P = 1.18                    # the garden layer slides this much per px of camera climb (the building 1.00): the 2.5D separation
STREET_FROM_BOTTOM = 44            # the ground line sits this far above each city layer's bottom

INNER_X0 = BX0 + 6                 # (restated here so the facade module can be bound before the helper functions are defined)
opening_facade.bind(globals())


def floor_y(n):
    """Top row of floor n's band (30 = the top floor)."""
    return TOP_Y + (30 - n) * FH


def section(n):
    """The tower is ONE material from the pavement to the parapet (owner round 49c: "the building goes from red brick to white structure
    halfway up… one colour only would be best")."""
    return 'brick'


PAL = {'brick': opening_facade.BRICK}                     # one palette: brick, stone trim, cream-painted frames

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def bayer(x, y):
    return (BAYER[y & 3][x & 3] + 0.5) / 16.0


# ================================================================================================================ LOOKS
# The sky, the clouds and the skyline live in opening_sky.py / opening_city.py (owner round 49 — they read as a generated look: one
# gradient, one set of puffballs recoloured three times, rectangles with random windows). What stays here is what the BUILDING and the
# street need per time of day.
LOOK = {
    1: dict(grade=None, wear=0.0, lit_p=0.07, helps=0, city_fires=0, city_smokes=(0, 0), survivors=0.22, passers=0.30, city_lit=(0.04, 0.07), columns=(0, 0)),
    2: dict(grade=dict(sat=0.88, mul=(1.00, 0.91, 0.76), add=(5, 0, -4)), wear=0.07, lit_p=0.16, helps=2, city_fires=2, city_smokes=(3, 2),
            survivors=0.12, passers=0.25, city_lit=(0.08, 0.12), columns=(2, 0)),
    3: dict(grade=dict(sat=0.60, mul=(0.27, 0.23, 0.21), add=(6, 2, 0)), wear=0.13, lit_p=0.05, helps=3, city_fires=5, city_smokes=(4, 3),
            survivors=0.10, passers=0.10, city_lit=(0.06, 0.10), columns=(3, 0)),
}
NIGHT_GLOWS = [(58, 304, 1.5), (118, 312, 1.1), (204, 306, 1.6), (262, 300, 1.2)]      # where the fires stand, under the night's cloud deck


# =============================================================================================================== SKY
def draw_sky(run):
    return opening_sky.paint_sky(run, W, SKY_H, fires=NIGHT_GLOWS if run == 3 else None)


def draw_clouds(run):
    """The atlas of drifting clouds: ten cells, the SAME sizes in every run (the game places them by index), each time of day with its
    own kinds (opening_sky.CELL_KINDS)."""
    specs = [('big', 84, 34), ('big', 72, 30), ('big', 96, 38), ('mid', 52, 20), ('mid', 44, 18), ('mid', 60, 22),
             ('wisp', 80, 9), ('wisp', 64, 8), ('mid', 36, 14), ('big', 64, 26)]
    sprites = [opening_sky.cloud_cell(w, h, 31 + i * 7 + run, opening_sky.CELL_KINDS[run][k], run) for i, (k, w, h) in enumerate(specs)]
    aw = max(s.width for s in sprites)
    ah = sum(s.height + 2 for s in sprites)
    atlas = Image.new('RGBA', (aw, ah), (0, 0, 0, 0))
    meta = []
    y = 0
    for i, s in enumerate(sprites):
        atlas.paste(s, (0, y))
        meta.append({'i': i, 'x': 0, 'y': y, 'w': s.width, 'h': s.height, 'kind': specs[i][0]})
        y += s.height + 2
    return atlas, meta


# ============================================================================================================= CITY
def draw_far(run):
    L = LOOK[run]
    return opening_city.skyline('far', W, FAR_H, FAR_H - STREET_FROM_BOTTOM, run, L['city_lit'][0], sun_gap=(34, 100, 30),
                                columns=L['columns'][0], low=[(0, 60, 56)])


def draw_mid(run):
    L = LOOK[run]
    return opening_city.skyline('mid', W, MID_H, MID_H - STREET_FROM_BOTTOM, run, L['city_lit'][1], sun_gap=(30, 104, 44), low=[(0, 72, 70)],
                                columns=L['columns'][1])


# ======================================================================================================= THE BUILDING
FONT3 = {
    'H': ['X.X', 'X.X', 'XXX', 'X.X', 'X.X'],
    'E': ['XXX', 'X..', 'XX.', 'X..', 'XXX'],
    'L': ['X..', 'X..', 'X..', 'X..', 'XXX'],
    'P': ['XX.', 'X.X', 'XX.', 'X..', 'X..'],
    'S': ['XXX', 'X..', 'XXX', '..X', 'XXX'],
    'O': ['XXX', 'X.X', 'X.X', 'X.X', 'XXX'],
}


def text3(c, x, y, word, col):
    for ch in word:
        g = FONT3[ch]
        for yy, row in enumerate(g):
            for xx, v in enumerate(row):
                if v == 'X':
                    c.put(x + xx, y + yy, col)
        x += 4


DARK_IN = hexc('3e4256')


def bay_x(b):
    return INNER_X0 + b * BAY_W


def draw_facade(c, rng, meta, run=1):
    """The tower's 30 floors in one material, windows in all their states (drawn by `opening_facade`, a small strict grammar — owner round 49c)."""
    # The SAME building in all three runs: every window's choices come from its own seeded draw, so a window that was broken in the
    # morning is still broken at dusk and the damage only ever GROWS (the thresholds below shift with the run). The burnt floors are
    # not here — the game lays those from the playthrough's real fire.
    L = LOOK[run]
    wear_shift = L['wear']
    lit_p = L['lit_p']
    balcony_bays = {1, 4, 6}
    P = PAL['brick']
    for n in range(30, 0, -1):
        y = floor_y(n)
        opening_facade.brick_wall(c, BX0, BX1, y, FH, P)
        opening_facade.pilasters(c, y, FH, P)
        for b in range(BAYS):
            bx = bay_x(b)
            wr = random.Random(n * 1013 + b * 17 + 404)               # this window's own details
            sr = random.Random(n * 131 + b * 7 + 9)
            r = sr.random()
            r2 = sr.random()
            r3 = sr.random()
            if b in balcony_bays and (n + b) % 2 == 0 and n != 30:
                opening_facade.balcony_bay(c, bx, y, wr, meta, n, b, P)
                continue
            sick = False
            if n == 30 and b == 2:
                state = 'lit'                                         # where you wake
            else:
                wear = (30 - n) / 29.0                                # more ruin the further down
                b1 = 0.07 + 0.05 * wear + wear_shift
                if r < b1:
                    state = 'broken' if r2 < 0.6 else 'boarded'
                elif r < b1 + 0.07:
                    state = 'open'
                elif r < b1 + 0.07 + lit_p:
                    state = 'lit'
                elif r < 0.56 + wear_shift:
                    state = 'curtain'
                else:
                    state = 'dark'
                if run == 3 and n <= opening_facade.LOW_GROWTH_TOP and state in ('dark', 'curtain') and r3 < 0.04 + 0.006 * (opening_facade.LOW_GROWTH_TOP - n):
                    state, sick = 'lit', True                         # the sick floors: a window lit a bile-yellow green
            opening_facade.window(c, bx, y, state, wr, meta, n, b, L['survivors'] if (n != 30 or b != 2) else 0.0, sick, P)
        # the piers between the bays are slightly proud of the glass: a lit edge on the left, a shaded one on the right
        for b in range(BAYS):
            bx = bay_x(b)
            for yy in range(y + 1, y + FH - 1):
                c.put(bx + 14, yy, (255, 255, 255, 26))
                c.put(bx + 13, yy, (20, 14, 20, 34))
        # the pilasters are round-ish: a lit left edge, a shaded right one
        for (px0, px1) in ((BX0, BX0 + 5), (BX1 - 5, BX1)):
            for yy in range(y, y + FH):
                c.put(px0 + 1, yy, (255, 255, 255, 30))
                c.put(px1 - 1, yy, (10, 8, 14, 52))
        if n == 1:                                                    # the plinth course over the lobby
            c.hline(BX0 - 1, BX1 + 1, y + FH - 1, shade(P['trim_lo'], 0.85))
    # sheets hung out of windows with a word on them (more of them as it gets worse)
    for (hf, hbay, word) in [(24, 5, 'HELP'), (13, 1, 'SOS'), (6, 3, 'HELP')][:L['helps']]:
        hang_sheet(c, bay_x(hbay), floor_y(hf), word, hf * 7 + hbay, meta)
    # the lit / shaded sides of the whole block, so it has a form against the sun
    for x in range(BX0, BX1 + 1):
        t = (x - BX0) / float(BX1 - BX0)
        k = 1.07 - 0.20 * t
        for y in range(TOP_Y, LOBBY_Y):
            r, g, b, a = c.px[x, y]
            if a:
                c.px[x, y] = (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)), a)
    # the right-hand edge in shadow, the left in light
    c.vline(BX0 - 1, TOP_Y, GROUND_Y - 1, P['trim_hi'])
    c.vline(BX1 + 1, TOP_Y, GROUND_Y - 1, shade(P['trim_lo'], 0.7))
    if run == 2:
        wreck_balcony(c, bay_x(4), floor_y(14))
    if run == 3:
        wreck_balcony(c, bay_x(4), floor_y(14))
        breach(c, bay_x(3) + 3, floor_y(8) + 1, meta)


def hang_sheet(c, bx, y, word, seed, meta):
    """A bedsheet hung out of the window whose floor band starts at row `y` (bay x `bx`), with the word painted on it.

    Owner round 49 ("help signs clipping things"): the old sheet was a flat 20 x 13 rectangle painted over the whole facade — wider than its
    window, so it ran over the piers and the frames of the windows either side. This one is exactly as wide as a window frame plus a pixel
    each side (13), is tied by its top corners to its own sill and falls over the window BELOW it — whole, never half over a neighbour —
    with folds, a lit edge and a shaded one, a ragged hem, a shadow on the wall, and letters painted by hand (each a pixel off the last,
    one running).

    Owner round 49c ("the letters should be under one another like that, it's difficult to read and bad art. HELP should be together, not two
    letters above two below"): a word is ALWAYS one line. SOS (11 px of 3x5 letters) fits the 13 px sheet; HELP (15 px) needs a 17 px one, which
    hangs from the same two knots at the frame's edges but belly out three pixels past each side — over the piers (4 px of brick between two
    frames), never over a neighbour's frame."""
    rr = random.Random(seed * 31 + 7)
    fx = bx + 2                                                   # the window frame's left edge (the frame is 11 wide)
    wide = len(word) > 3
    x0, x1 = (fx - 3, fx + 13) if wide else (fx - 1, fx + 11)     # 13 wide (SOS): a pixel proud of the frame each side; 17 wide (HELP): three, over the piers but clear of the neighbours' frames
    top = y + 12                                                  # the window's own sill row
    bot = y + 25                                                  # the lower window's frame ends here; the hem sits at its foot
    base, lit, shd, fold = hexc('ece6d6'), hexc('f6f1e4'), hexc('c9c2b0'), hexc('d9d2c0')
    for yy in range(top, bot + 1):                                # a faint shadow the sheet throws on the wall to its right and below
        c.put(x1 + 1, yy + 1, (22, 16, 20, 70))
        c.put(x1 + 2, yy + 2, (22, 16, 20, 34))
    for xx in range(x0 + 1, x1 + 2):
        c.put(xx, bot + 1, (22, 16, 20, 60))
    hem = {k: bot - (1 if (k * 5 + seed) % 7 in (0, 3) else 0) for k in range(x0, x1 + 1)}     # a ragged hem: a notch or two
    for xx in range(x0, x1 + 1):
        k = xx - x0
        col = lit if k == 0 else shd if k == x1 - x0 else (fold if k % 4 == 2 else base)
        for yy in range(top, hem[xx] + 1):
            c.put(xx, yy, col)
        if k % 4 == 2:                                            # a fold drawn down the cloth, fading toward the hem
            for yy in range(top + 1, hem[xx] - 3):
                c.put(xx, yy, mix(fold, shd, 0.35 if yy % 2 else 0.1))
    for xx in range(x0, x1 + 1):                                  # the hem: a darker row, and the top edge where it is tied
        c.put(xx, hem[xx], shd)
        c.put(xx, top, mix(base, shd, 0.5))
    knot = hexc('4a4038')
    for kx, side in ((fx, 1), (fx + 10, -1)):                     # tied to the sill at the frame's two top corners, the cloth belled out past them
        c.put(kx, top, knot)
        c.put(kx, top - 1, knot)
        c.put(kx + side, top + 1, mix(knot, base, 0.4))
    red = hexc('b3231c')
    tw = len(word) * 4 - 1                                        # the word on ONE line: 3 px letters, a pixel between
    tx = x0 + (x1 - x0 + 1 - tw) // 2
    ty = top + 4
    for k, ch in enumerate(word):
        jy = rr.choice((0, 0, 1))                                 # painted by hand: each letter a little off the line
        text3(c, tx + k * 4, ty + jy, ch, red)
        if rr.random() < 0.34:                                    # and the paint ran on one
            for d in range(1, rr.choice((2, 3))):
                c.put(tx + k * 4 + rr.choice((0, 1, 2)), ty + jy + 5 + d - 1, mix(red, base, 0.25 + 0.2 * d))
    meta['helps'].append({'x': x0, 'y': top, 'w': x1 - x0 + 1, 'h': bot - top + 1, 'word': word})


def wreck_balcony(c, bx, y):
    """A balcony whose far half has gone: the slab and rail hang from one side, the door behind it stands open on black."""
    for yy in range(y + 8, y + 14):
        for xx in range(bx + 8, bx + 15):
            c.put(xx, yy, mix(DARK_IN, hexc('1c1e2a'), 0.5))
    for k in range(7):                                             # the rail, slanting down from the post that is left
        c.put(bx + 7 + k, y + 9 + k // 2, hexc('2c3440'))
        c.put(bx + 7 + k, y + 10 + k // 2, hexc('4a5262'))
    c.hline(bx, bx + 7, y + 12, hexc('e0d9c4'))
    c.hline(bx, bx + 7, y + 13, hexc('3e362e'))
    for k in range(5):                                             # the slab's broken end
        c.put(bx + 8 + k, y + 14 + k // 2, hexc('b8b19c'))


def breach(c, x, y, meta=None):
    """A hole blown through the wall, about two windows wide and a floor and a half high (owner round 49: "broken holes in the walls… a clear
    lack of finesse"). It was a black smudge with a lit edge; it is now a wall that has been broken open:
      * a ragged opening cut by noise, its RIM the broken wall in layers — the cream facing stone, the grey concrete behind it, a patch of
        red brick, the pits of spalling round the edge — lit on top and shadowed beneath;
      * REBAR bent out of the rim, a sheet of floor slab hanging off one side;
      * the flat seen in section through it: the ceiling slab and the floor slab as bands, wallpaper, a doorway, a wardrobe and a bed head
        in silhouette, a pendant lamp on its flex, and a low red-orange glow from something burning inside;
      * cracks running out across the facade, a fall of soot above, and rubble and splinters spilled down the face below.
    `meta['breach']` tells the game where the hole is, so it can light it (flames, a flicker, smoke)."""
    import numpy as np
    import opening_sky as K
    rng = random.Random(77)
    w, h = 33, 23
    gx, gy = np.meshgrid(np.arange(w, dtype=np.float64), np.arange(h, dtype=np.float64))
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0 + 1.0
    nz = K.fbm(gx * 0.42 + 3.0, gy * 0.42 + 9.0, 71, 4)
    rr = np.sqrt(((gx - cx) / (w * 0.5)) ** 2 + ((gy - cy) / (h * 0.5)) ** 2)
    inside = rr < 0.98 + (nz - 0.5) * 0.95
    inside[:2, :] = False
    inside[h - 1:, :] = False
    edge = inside & ~(np.roll(inside, 1, 0) & np.roll(inside, -1, 0) & np.roll(inside, 1, 1) & np.roll(inside, -1, 1))
    near_edge = np.zeros_like(inside)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            near_edge |= np.roll(np.roll(edge, dy, 0), dx, 1)
    layer_n = K.fbm(gx * 0.85 + 11.0, gy * 0.85 + 5.0, 83, 3)
    near_edge &= inside
    # the flat behind: ceiling slab, wallpaper, floor slab (rows are in the hole's own frame)
    ceil_y, floor_y_ = 4, 15
    for dy in range(h):
        for dx in range(w):
            if not inside[dy, dx]:
                continue
            if dy <= ceil_y:
                col = hexc('2e2a2e') if dy == ceil_y else hexc('1b181d')                 # the ceiling slab, its underside
            elif dy >= floor_y_:
                col = hexc('5a544e') if dy == floor_y_ else (hexc('2c262a') if dy == floor_y_ + 1 else hexc('141116'))   # the floor slab: a lit lip, then its shadow
            else:
                t = (dy - ceil_y) / float(floor_y_ - ceil_y)
                paper = mix(hexc('2a2127'), hexc('3a2a2a'), t)
                col = mix(paper, hexc('4a3030'), 0.35) if dx % 4 == 1 else paper                 # wallpaper stripes
            c.put(x + dx, y + dy, col)
    # furniture in section: a wardrobe at the left, a bed head at the right, a doorway between, a pendant lamp
    for dx in range(4, 10):
        for dy in range(7, floor_y_):
            if inside[dy, dx]:
                c.put(x + dx, y + dy, hexc('28222a') if dx > 4 else hexc('3a2e34'))
    for dx in range(22, 29):
        for dy in range(10, floor_y_):
            if inside[dy, dx]:
                c.put(x + dx, y + dy, hexc('2a2226') if dy > 11 else hexc('4a3838'))
    for dy in range(7, floor_y_):                                                             # a doorway: darker, a jamb
        for dx in range(14, 18):
            if inside[dy, dx]:
                c.put(x + dx, y + dy, hexc('0e0c10') if 14 < dx < 17 else hexc('3a2c2e'))
    c.vline(x + 19, y + ceil_y + 1, y + 8, hexc('555058'))                                    # a pendant lamp hanging on its flex
    c.put(x + 19, y + 9, hexc('8a7a50'))
    c.put(x + 18, y + 9, hexc('5a5040'))
    c.put(x + 20, y + 9, hexc('5a5040'))
    for dx in range(w):                                                                       # a low red-orange glow along the floor: something burns inside
        for dy in range(floor_y_ - 4, floor_y_):
            if inside[dy, dx] and ((dx * 7 + dy * 3) % 5 < (dy - (floor_y_ - 5))):
                c.put(x + dx, y + dy, (196, 85, 42, 150 - 28 * (floor_y_ - dy)))
    # the rim: the broken wall in layers
    for dy in range(h):
        for dx in range(w):
            if not inside[dy, dx]:
                continue
            if edge[dy, dx]:
                up = dy < cy
                base = hexc('e6dcc0') if up else hexc('6a6054')
                c.put(x + dx, y + dy, shade(base, 0.9 + 0.2 * ((dx * 13 + dy * 7) % 3) / 2.0))
            elif near_edge[dy, dx]:
                lay = layer_n[dy, dx]
                col = hexc('9a948a') if lay < 0.46 else (hexc('8a4a3c') if lay < 0.58 else hexc('b8b0a0'))   # concrete, a patch of brick, pale stone
                c.put(x + dx, y + dy, shade(col, 0.7 if dy > cy else 1.0))
    # spalling: pits of lighter plaster round the hole, and cracks running out across the facade
    for _ in range(46):
        px_, py_ = x + rng.randrange(-5, w + 5), y + rng.randrange(-4, h + 6)
        ok = not (0 <= px_ - x < w and 0 <= py_ - y < h and inside[py_ - y, px_ - x])
        near = any(0 <= px_ - x + ddx < w and 0 <= py_ - y + ddy < h and inside[py_ - y + ddy, px_ - x + ddx] for ddx in (-3, 0, 3) for ddy in (-3, 0, 3))
        if ok and near:
            c.put(px_, py_, hexc('f0e8d2') if rng.random() < 0.5 else hexc('7a7064'))
    for (sx, sy, dx_, dy_) in ((3, 3, -1, -1), (w - 3, 4, 1, -1), (5, h - 3, -1, 1), (w - 5, h - 2, 1, 1), (cx, 2, 0, -1)):
        px_, py_ = x + int(sx), y + int(sy)
        for step in range(rng.randrange(6, 11)):                                              # a crack: a random walk away from the rim
            px_ += dx_ if rng.random() < 0.6 else rng.choice((-1, 0, 1))
            py_ += dy_ if rng.random() < 0.7 else rng.choice((-1, 0, 1))
            c.put(px_, py_, (30, 24, 26, 210))
    # rebar bent out of the rim
    for (sx, sy, ex, ey) in ((6, h - 5, 2, h - 2), (w - 7, 5, w - 3, 2), (11, 3, 9, 0), (w - 10, h - 3, w - 6, h)):
        c.line(x + sx, y + sy, x + ex, y + ey, hexc('2a2628'))
        c.put(x + ex, y + ey, hexc('6a5a50'))
    # a sheet of floor slab hanging off the lower left, folded down
    for k in range(7):
        c.hline(x + 1 + k, x + 6 + k // 2, y + floor_y_ + 2 + k // 2, hexc('6a645c') if k % 2 else hexc('4a4440'))
    c.vline(x + 14, y + floor_y_ + 1, y + floor_y_ + 8, hexc('5a5a62'))                      # a cable down the face
    c.put(x + 14, y + floor_y_ + 9, hexc('c4552a'))
    for k in range(1, 26):                                                                    # soot rolling up the wall from it
        half = 6 + k // 2
        for xx in range(-half, half + 1):
            if rng.random() < 0.78 - k * 0.02:
                c.put(x + w // 2 + xx + int(math.sin(k * 0.6) * 2), y - k, (28, 24, 24, int(150 * (1 - k / 26.0)) - abs(xx) * 5))
    for _ in range(34):                                                                       # rubble and splinters spilled down the face
        c.put(x + rng.randrange(-1, w + 1), y + h + rng.randrange(0, 12), hexc('8a8274') if rng.random() < 0.7 else hexc('5a5248'))
    if meta is not None:
        meta['breach'] = {'x': x, 'y': y, 'w': w, 'h': h, 'floor_y': y + floor_y_, 'cx': x + int(cx)}


def draw_roof(c, rng, meta):
    """The roof and parapet (opening_facade.roof): a stair head, a water tank on a frame, chimney stacks, condensers, a lattice mast."""
    opening_facade.roof(c, meta, PAL['brick'])


# ================================================================================================================ THE GARDEN
# Owner round 36h: "I don't like the bottom of the building. Get rid of the road. An apartment community sort of garden with trees… a small
# pixel black cat running across the ground. In the afternoon a human running in fear. In the night bodies everywhere and blood on the ground."
# The drawing of it is opening_garden.py (round 59); here are the layer, what crosses it (`RUNNERS`, `THINGS`) and the checks on both.
CX = (BX0 + BX1) // 2
opening_garden.bind(globals())
path_half = opening_garden.path_half
path_zone = opening_garden.path_zone


def draw_garden(c, run, log=None):
    """The garden layer: the ground, what lies in it, then everything that stands on it far to near. -> its meta. `log` (a list) gets every object's
    pixels (opening_garden.Garden.paint): the measuring side of `garden_depth_violations` and `runner_clearance`."""
    import numpy as np
    meta = {}
    g = opening_garden.Garden(run, meta)
    opening_garden.objects(g)
    opening_garden.ground(c, run)
    opening_garden.on_the_ground(c, g)
    before = np.array(c.img)
    opening_garden.walls(c, random.Random(55 + run), run)
    if log is not None:
        log.append(('walls', -1, (before != np.array(c.img)).any(axis=2)))
    g.paint(c, log)
    garden_runner(meta, run)
    return meta


def garden_runner(meta, run):
    """The one thing that crosses the garden (the game animates it; here only where): a black cat in the morning, a person running in fear
    in the afternoon, nothing at night. See `RUNNERS`."""
    rn = dict(RUNNERS.get(run, {'kind': ''}))
    rn['y0'] = GROUND_Y                                           # the row the building stands on: a path point (x, r) is drawn at y = y0 + r
    rn['tiers'] = dict(opening_figures.TIERS)                     # which hand-drawn size a figure on row r uses (assets/opening/figures.png): L from row 28, M from 14, S below
    meta['runner'] = rn
    meta['things'] = [dict(t) for t in THINGS.get(run, [])]            # the night's monsters in the garden (the game draws them: scripts/opening_exterior.gd `_Things`)


# Where the runner goes, in the garden layer's own pixels (y is the row it stands on: GROUND_Y = the foot of the building, +43 = the
# viewer's edge). It does NOT run along the bottom edge any more (owner round 49): it comes in from the front and goes DEEPER into the scene,
# drawn in one of three hand-drawn sizes by the row it stands on (`opening_figures.TIERS`), and `runner_clearance(run)` checks that nothing standing
# NEARER than it covers it on the way (it is drawn over the garden, so the path has to stay clear of every nearer object).
RUNNERS = {
    # the black cat comes up out of the bottom of the screen at the front-left, trots across the front of the lawn SIDE ON (the way it is drawn),
    # stops on the path and sits there; when the crows go it looks up after them. It never runs at the building and never vanishes (owner 2026-11-11).
    1: {'kind': 'cat', 'speed': 40.0, 'start': 0.2, 'end': 'sit', 'path': [[60, 47], [67, 40], [110, 40], [126, 40]]},
    # a person comes in off the right, across the lawn in front of the wall, turns up the path and runs AWAY from us to the doors — which are stopped
    # up from inside — and hammers on them, looking back over a shoulder (the camera leaves them there)
    2: {'kind': 'human', 'speed': 64.0, 'start': 0.15, 'end': 'pound', 'path': [[302, 39], [214, 39], [180, 37], [161, 28], [151, 19], [145, 10], [143, 5]]},
    3: {'kind': ''},
}


# The night's MONSTERS standing in the garden (owner 2026-11-14: the exteriors, after the enemies in play): the new monsters (tools/art/creatures.py
# `write_opening_things` -> assets/monsters/opening_things.png), placed on free ground (`_runner_blocked` checked), idling and slowly shifting
# their weight. kind = a row of the sheet; x / row in the garden layer's pixels (row 0 = the building's foot, 43 the viewer's edge); dir faces them.
THINGS = {
    3: [{'kind': 'standard', 'x': 150, 'row': 29, 'dir': 1, 'phase': 0.0}, {'kind': 'standard', 'x': 172, 'row': 34, 'dir': -1, 'phase': 2.3},
        {'kind': 'big', 'x': 236, 'row': 37, 'dir': -1, 'phase': 1.1}, {'kind': 'crawler', 'x': 118, 'row': 40, 'dir': 1, 'phase': 3.4}],
}


def garden_footprints(run):
    """The run's garden with every standing / lying object's pixels recorded: [(name, base y, mask of its pixels)] in the order they were painted,
    the path walls first. The measuring tool behind `garden_depth_violations` and `runner_clearance`."""
    log = []
    meta = draw_garden(Canvas(W, SCENE_H, seed=505), run, log)
    return log, meta


def garden_depth_violations(run):
    """[(pixels, nearer object, farther object)] — a FARTHER object painted over pixels of a NEARER one. Must be empty (see `opening_garden.Garden`: far to near)."""
    log, _ = garden_footprints(run)
    bad = []
    log = [e for e in log if e[0] != 'walls']
    for i in range(len(log)):
        for j in range(i + 1, len(log)):
            ni, yi, mi = log[i]
            nj, yj, mj = log[j]
            if yj < yi - 1:
                ov = int((mi & mj).sum())
                if ov > 3:
                    bad.append((ov, '%s@%d' % (ni, yi), '%s@%d' % (nj, yj)))
    return sorted(bad, reverse=True)


RUNNER_PAD = 1                                 # a figure's footprint is its drawing plus a pixel either side (arms swing, a tail flicks, dust)
RUNNER_X_MIN, RUNNER_X_MAX = -16, 304          # the lane runs a little past both screen edges (the runner enters and leaves off-screen)
RUNNER_ROW_MAX = 47                            # …and a few rows below the picture's front edge (row 43): it can come up out of the bottom of the screen


def _runner_blocked(log, kind, x, yy):
    """Would a runner of this kind, standing at (x, row yy), be covered by — or stand inside — something? Objects NEARER than it
    (base row at or below its own: the ones it would have to pass in front of) and the path walls (its feet may not stand on them)."""
    fw, fh = opening_figures.size_of('cat' if kind == 'cat' else 'person', yy)
    fw += 2 * RUNNER_PAD
    y = GROUND_Y + yy
    x0, x1 = int(x) - fw // 2, int(x) - fw // 2 + fw
    if x0 < 0 or x1 > W:
        return False                                                   # off the edge of the picture: nobody sees it
    for (nm, by, mask) in log:
        if nm == 'walls':
            if mask[y - 1:y + 1, x0:x1].any():
                return True
        elif by >= y and mask[y - fh + 1:y + 1, x0:x1].any():
            return True
    return False


def plan_lane(run, kind, start, goal, step=1, front=1.6):
    """A shortest route over FREE ground from `start` to `goal` (both (x, row yy)), by A* on a grid; the planner's answer is then
    pasted into RUNNERS as waypoints (the game never plans) and `runner_clearance` keeps it honest."""
    import heapq
    log, _ = garden_footprints(run)
    xs = list(range(RUNNER_X_MIN, RUNNER_X_MAX + 1, step))
    ys = list(range(0, 44))
    sx = min(xs, key=lambda v: abs(v - start[0]))
    gx = min(xs, key=lambda v: abs(v - goal[0]))
    startn, goaln = (sx, start[1]), (gx, goal[1])
    openq = [(0.0, startn)]
    came = {}
    cost = {startn: 0.0}
    cache = {}

    def blocked(n):                                                    # a node is only free if its 4 neighbours are too (a diagonal run rounds onto them)
        if n not in cache:
            cache[n] = any(_runner_blocked(log, kind, n[0] + dx, min(43, max(0, n[1] + dy))) for (dx, dy) in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)))
        return cache[n]
    while openq:
        _, cur = heapq.heappop(openq)
        if cur == goaln:
            break
        for dx in (-step, 0, step):
            for dy in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                n = (cur[0] + dx, cur[1] + dy)
                if not (RUNNER_X_MIN <= n[0] <= RUNNER_X_MAX and 0 <= n[1] <= RUNNER_ROW_MAX) or (blocked(n) and n != goaln):
                    continue
                c = cost[cur] + (dx * dx + (dy * 2.4) ** 2) ** 0.5 * (1.0 + front * n[1] / 43.0)    # the front edge costs more: go deeper
                if c < cost.get(n, 1e9):
                    cost[n] = c
                    came[n] = cur
                    heapq.heappush(openq, (c + ((goaln[0] - n[0]) ** 2 + ((goaln[1] - n[1]) * 2.4) ** 2) ** 0.5, n))
    if goaln not in came and startn != goaln:
        return []
    path = [goaln]
    while path[-1] != startn:
        path.append(came[path[-1]])
    path.reverse()
    # keep the corners: drop points that lie on a straight run
    out = [path[0]]
    for i in range(1, len(path) - 1):
        a, b, c = out[-1], path[i], path[i + 1]
        if (b[0] - a[0]) * (c[1] - b[1]) != (b[1] - a[1]) * (c[0] - b[0]):
            out.append(b)
    out.append(path[-1])
    return [[int(x), int(y)] for (x, y) in out]


def runner_clearance(run):
    """Rows / columns on the runner's route where something would cover it, or stand under its feet: [(x, row)]. Must be empty."""
    rn = RUNNERS.get(run, {})
    if not rn.get('path'):
        return []
    log, _ = garden_footprints(run)
    pts = rn['path']
    bad = []
    for (a, b) in zip(pts[:-1], pts[1:]):                              # sampled finely, rounded exactly as the game rounds what it draws
        n = max(abs(b[0] - a[0]), abs(b[1] - a[1]), 1) * 4
        for i in range(n + 1):
            x = math.floor(a[0] + (b[0] - a[0]) * i / n + 0.5)
            yy = int(math.floor(a[1] + (b[1] - a[1]) * i / n + 0.5))
            if _runner_blocked(log, rn['kind'], x, yy):
                bad.append((x, yy))
    return sorted(set(bad))


def things_covered(run):
    """[(monster, nearer object, pixels)] — a creature of the night standing where something NEARER than it is drawn (the game lays them over the whole
    garden), or with its feet on a wall. Must be empty. Every picture of its idle and its sway of a pixel either way are looked at."""
    import numpy as np
    if not THINGS.get(run):
        return []
    log, _ = garden_footprints(run)
    d = os.path.join(ROOT, 'assets', 'monsters')
    with open(os.path.join(d, 'opening_things.json')) as f:
        m = json.load(f)
    sheet = Image.open(os.path.join(d, 'opening_things.png')).convert('RGBA')
    cw, ch = m['cell']
    bad = []
    for t in THINGS[run]:
        row = m['kinds'].index(t['kind'])
        seen = np.zeros((SCENE_H + ch, W + 2 * cw), bool)                  # padded: one may stand half off the picture
        foot = GROUND_Y + t['row']
        for f in range(sheet.width // cw):
            im = sheet.crop((f * cw, row * ch, (f + 1) * cw, (row + 1) * ch))
            if t['dir'] < 0:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            a = np.array(im)[:, :, 3] > 40
            for sway in (-1, 0, 1):
                x0 = t['x'] + sway - cw // 2 + cw
                seen[foot - ch:foot, x0:x0 + cw] |= a
        seen = seen[:SCENE_H, cw:cw + W]
        for (nm, by, mask) in log:
            if nm == 'walls':
                n = int((seen[foot - 2:foot + 1] & mask[foot - 2:foot + 1]).sum())
            else:
                n = int((seen & mask).sum()) if by > foot else 0
            if n:
                bad.append(('%s@%d,%d' % (t['kind'], t['x'], t['row']), nm, n))
    return bad


def draw_scene(run=1):
    """TWO pictures on the SAME grid (owner round 36j: "the garden is a front facing image, the building doesn't need to be a 3D cuboid… 2.5D
    where items in the foreground appear on a different plane from the background"): the BUILDING — a flat, front-on facade with a crisp
    silhouette — on a plain back lawn, and the GARDEN (lawn, path, walls, trees, what happened) as its own layer the game slides faster. At
    camera 0 they coincide exactly; as it climbs the garden slides away and the building looms behind."""
    rng = random.Random(404)
    L = LOOK[run]
    c = Canvas(W, SCENE_H, seed=404)
    meta = {'lit': [], 'smoke': [], 'beacon': [], 'survivors': [], 'helps': [],
            'grid': {'x0': INNER_X0, 'bay_w': BAY_W, 'bays': BAYS, 'floor0_y': TOP_Y, 'floor_h': FH, 'frame': [2, 2, 11, 10]}}
    draw_facade(c, rng, meta, run)
    draw_roof(c, rng, meta)
    opening_front.draw(c, BX0, BX1, LOBBY_Y, run)                 # the ground floor: stone, two windows, the doors the path leads to
    opening_garden.ground(c, run, front=False)                    # the back plane the building stands on
    edge_light(c, run)
    xr = random.Random(900 + run)
    if run == 3:
        for k in range(18):                                       # parapet knocked off at the corner, the pieces down the face
            x0 = BX0 - 1 + k
            for yy in range(PARAPET_Y, PARAPET_Y + 2 + (k * 7) % 5):
                if xr.random() < 0.9 - k * 0.02:
                    c.px[x0, yy] = (0, 0, 0, 0)
    if L['grade'] is not None:
        grade_scene(c.img, L['grade'], meta['lit'] + opening_front.lanterns(BX0, BX1, LOBBY_Y, run), run)
        if run == 3:
            night_light(c.img)
        c.px = c.img.load()
    keep = [(hp['x'] - 1, hp['y'] - 2, hp['x'] + hp['w'] + 1, hp['y'] + hp['h'] + 2) for hp in meta['helps']]
    opening_facade.mould(c, run, floor_y)                         # the Green's stains: on the wall, still
    c.px = c.img.load()
    meta['passers'] = choose_passers(meta, run)
    meta['_over'] = window_overlays(c.img, meta)          # the frames of the people's windows, cut from the FINISHED (graded) picture: the game lays them back over its figures
    # the sick lower floors' growth (nothing above floor 12) is its OWN transparent layer, drawn the way the night is lit and laid by the game over the
    # facade (and under everything the game adds to it) — so the game can make it WRITHE (owner round 49d: "make them sort of wriggle, as if they are
    # trying to consume the building"). Laid flat it is exactly what used to be baked into the wall.
    cgr = Canvas(W, SCENE_H, seed=606)
    opening_facade.growth(cgr, run, floor_y, dim={1: 1.0, 2: 0.9, 3: 0.66}[run])
    for r in keep:                                                # …but a HELP sheet is the point of its window: no vine grows over it
        cgr.img.paste((0, 0, 0, 0), r)
    cgr.px = cgr.img.load()
    if cgr.img.getbbox() is not None:
        top, foot = opening_facade.growth_rows(floor_y)
        meta['_growth'] = cgr.img
        meta['growth'] = {'top': top, 'foot': foot}
    # the garden layer, on its own canvas
    cg = Canvas(W, SCENE_H, seed=505)
    gmeta = draw_garden(cg, run)
    base_shadow(cg, run)
    if L['grade'] is not None:
        plain = cg.img.copy()
        grade_scene(cg.img, L['grade'], [], run)
        opening_garden.relight(cg.img, plain, gmeta, run)
    return c.img, meta, cg.img, gmeta


# People at windows (owner round 49c: "the people seem to be clipping the window frame… a size inconsistency"). The glass is 9 x 8: col 0 = the
# jamb's shadow, rows 0-1 = the lintel's shadow, col 4 = the mullion, row 7 = the sill. A figure is a bust inside ONE pane, clipped to the glass, and the
# game draws the window's own frame pixels back OVER it so it stands BEHIND the mullion / jamb / lintel like a real person behind a real window.
OVER_ROWS = (0, 1, 7)                                          # lintel (two rows) and sill: always over a figure
OVER_COLS_PERSON = (0, 4)                                      # jamb + mullion
OVER_COLS_PASSER = (0, 1, 4, 7, 8)                             # …and the curtains drawn back to either side of a window with nobody at it


def choose_passers(meta, run):
    """Lit windows with nobody at them in which a shadow now and then walks across behind the curtain: a seeded share of the rest."""
    pr = random.Random(6100 + run)
    taken = {(w['floor'], w['bay']) for w in meta['survivors']}
    out = []
    for w in meta['lit']:
        if w['floor'] == 30 or (w['floor'], w['bay']) in taken or w['tint']:
            continue
        if pr.random() < LOOK[run]['passers']:
            out.append({'x': w['x'], 'y': w['y'], 'w': 9, 'h': 8, 'floor': w['floor'], 'bay': w['bay'],
                        'phase': round(pr.random(), 3), 'period': 9 + pr.randrange(0, 8)})
    return out


def window_overlays(img, meta):
    """A strip of 9 x 8 tiles, one per window that has a figure in it (the people first, then the passers; each entry's 'over' = its tile),
    holding ONLY that window's frame pixels, copied from the finished picture. None when no window has anyone."""
    wins = [(w, OVER_COLS_PERSON) for w in meta['survivors']] + [(w, OVER_COLS_PASSER) for w in meta['passers']]
    if not wins:
        return None
    strip = Image.new('RGBA', (9, 8 * len(wins)), (0, 0, 0, 0))
    src = img.load()
    dst = strip.load()
    for i, (w, cols) in enumerate(wins):
        w['over'] = i
        for yy in range(8):
            for xx in range(9):
                if yy in OVER_ROWS or xx in cols:
                    dst[xx, i * 8 + yy] = src[w['x'] + xx, w['y'] + yy]
    return strip



def edge_light(c, run):
    """A crisp silhouette for the flat facade: a dark hairline down each side with a pale rim on the sunward (left) edge, so the front-on
    tower stands off the sky and the city behind it instead of melting into them."""
    top, bot = PARAPET_Y, GROUND_Y - 1
    c.vline(BX0 - 1, top, bot, hexc('2c2824'))
    c.vline(BX1 + 1, top, bot, hexc('2c2824'))
    rim = (hexc('d6c9a8'), hexc('c9a98a'), hexc('8a5636'))[run - 1]
    c.vline(BX0, top + 2, bot, mix(rim, hexc('2c2824'), 0.25))
    c.vline(BX1 + 2, top, bot, (20, 16, 24, 70))                  # a faint soft edge-shadow on the sky side
    c.hline(BX0 - 1, BX1 + 1, top - 1, hexc('2c2824'))


def base_shadow(cg, run):
    """The building's contact shadow on the planting bed, in the garden layer (so it travels with the ground it falls on)."""
    for yy in range(0, 10):
        a = int((60, 70, 30)[run - 1] * (1.0 - yy / 10.0))
        for x in range(BX0 - 2, BX1 + 4):
            cg.put(x, GROUND_Y + yy, (0, 0, 0, a))


def night_light(img):
    """What the night's light does to the FACADE after the grade has flattened it to one dim brown (round 49b: the upper tower read as a
    slab, the glass as holes). Three things, all from where the light really is:
      * the street's fires light the FOOT of the tower and its left side (they stand left of it); the top, far from them, takes only the
        dull cool sheen of the cloud deck — warm below, cool above, so the one tower has two colours of dark;
      * big soft patches of lighter and darker wall (rain-wet stone, soot, uneven glow), posterised to four steps so it stays pixel art;
      * the dark GLASS reflects the sky: warm toward the fires below, cool above, each pane its own strength, a third with a diagonal glint.
    Lit windows (the lamps) and the transparent parapet gap are left alone."""
    import numpy as np
    px = img.load()
    top, bot = PARAPET_Y, GROUND_Y
    span = float(bot - top)
    gy_, gx_ = np.mgrid[0:SCENE_H, 0:W].astype(np.float64)
    patches = opening_sky.fbm(gx_ * 0.045 + 3.0, gy_ * 0.028 + 9.0, 71, 3, 0.5) - 0.5
    patches = np.round(patches * 4.0) / 4.0 * 0.55                   # four steps, +-0.27
    for y in range(0, top):                                          # the roof's furniture: lifted so it reads against the glowing deck (it is lit from the city below)
        for x in range(BX0 - 2, BX1 + 3):
            r, g, b, a = px[x, y]
            if a and 0.30 * r + 0.59 * g + 0.11 * b < 160:
                px[x, y] = (min(255, int(r * 2.2 + 8)), min(255, int(g * 2.0 + 4)), min(255, int(b * 1.8 + 4)), a)
    for y in range(top, bot):
        t = (y - top) / span                                        # 0 at the cornice, 1 at the street
        warm = t ** 1.7
        cool = (1.0 - t) ** 1.2
        for x in range(BX0 - 1, BX1 + 3):
            r, g, b, a = px[x, y]
            if not a or 0.30 * r + 0.59 * g + 0.11 * b > 84:
                continue
            side = 1.0 - 0.45 * (x - BX0) / float(BX1 - BX0)        # the fires stand to the left
            m = 1.0 + float(patches[y, x])
            r = r * m * (1.0 + 0.62 * warm * side - 0.30 * cool)
            g = g * m * (1.0 + 0.30 * warm * side - 0.22 * cool)
            b = b * m * (1.0 - 0.04 * warm - 0.10 * cool) + 2.0 * cool
            px[x, y] = (max(0, min(255, int(r))), max(0, min(255, int(g))), max(0, min(255, int(b))), a)
    fl = 0
    y = TOP_Y
    while y + FH <= LOBBY_Y:
        t = (y + FH * 0.5 - top) / span
        for bay in range(BAYS):
            gx, gy = INNER_X0 + bay * BAY_W + 3, y + 3                 # the glass: 9 x 8 inside the 11 x 10 frame
            reflect = 0.30 + 0.70 * _h01(bay, fl, 516)
            glint = _h01(bay, fl, 517) < 0.34
            warm = t ** 1.2
            col = (mix_rgb((14, 18, 26), (50, 26, 11), warm))
            for yy in range(8):
                for xx in range(9):
                    r, g, b, a = px[gx + xx, gy + yy]
                    if not a or 0.30 * r + 0.59 * g + 0.11 * b > 40:
                        continue
                    k = reflect * (1.0 - 0.55 * yy / 7.0)               # the reflection fades toward the sill
                    add = k
                    if glint and (xx + yy) in (5, 6):
                        add = k + 0.55
                    px[gx + xx, gy + yy] = (min(255, int(r + col[0] * add)), min(255, int(g + col[1] * add)),
                                            min(255, int(b + col[2] * add)), a)
        y += FH
        fl += 1


def _h01(a, b, seed):
    """A tiny integer hash in [0, 1) (the same on every machine)."""
    h = (a * 374761393 + b * 668265263 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFFFF) / 4294967296.0


def mix_rgb(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def grade_scene(img, g, lit, run):
    """The time of day over the whole picture: desaturate, multiply by the light, add its cast — then put the LAMPS back on top, still
    warm (a lit window must read as light at dusk and glow at night), with a faint halo round each."""
    px = img.load()
    before = img.copy()
    bp = before.load()
    for y in range(img.height):
        for x in range(img.width):
            r, gg, b, a = px[x, y]
            if not a:
                continue
            lum = 0.30 * r + 0.59 * gg + 0.11 * b
            r = lum + (r - lum) * g['sat']
            gg = lum + (gg - lum) * g['sat']
            b = lum + (b - lum) * g['sat']
            px[x, y] = (max(0, min(255, int(r * g['mul'][0] + g['add'][0]))), max(0, min(255, int(gg * g['mul'][1] + g['add'][1]))),
                        max(0, min(255, int(b * g['mul'][2] + g['add'][2]))), a)
    for w in lit:
        x0, y0 = w['x'], w['y']
        for yy in range(y0 - 2, y0 + w['h'] + 2):
            for xx in range(x0 - 2, x0 + w['w'] + 2):
                inside = x0 <= xx < x0 + w['w'] and y0 <= yy < y0 + w['h']
                if inside:
                    r, gg, b, a = bp[xx, yy]
                    px[xx, yy] = (min(255, int(r * 1.04)), min(255, int(gg * 1.0)), min(255, int(b * 0.96)), a)
                elif run == 3:
                    r, gg, b, a = px[xx, yy]
                    if a:
                        add = (12, 24, 6) if w.get('tint') else (26, 16, 4)             # a sick window throws a sick light
                        px[xx, yy] = (min(255, r + add[0]), min(255, gg + add[1]), min(255, b + add[2]), a)


# =============================================================================================================== FORE
def draw_fore(run=1):
    rng = random.Random(9)
    c = Canvas(W, FORE_H, seed=9)
    if run == 3:
        # By night there is NOTHING in the foreground (owner round 49c: "those weird telephone poles… I don't know what they are"): the pole and its wires
        # exist for the crows (runs 1 and 2); at night the birds are gone and a snapped wire hanging down the face of the tower only read as a black rod.
        return c.img, {'perches': []}
    dark = hexc('26262c')
    px = 14
    c.rect(px, 0, px + 4, FORE_H - 1, hexc('4a3a2e'))
    c.vline(px + 4, 0, FORE_H - 1, hexc('2c2218'))
    c.vline(px, 0, FORE_H - 1, hexc('6a5440'))
    for k in range(20, 60, 3):
        c.put(px + 1, k, hexc('362a20'))
    c.rect(px - 8, 24, px + 12, 26, hexc('4a3a2e'))                 # cross arms
    c.rect(px - 6, 40, px + 10, 41, hexc('4a3a2e'))
    for ix in (px - 7, px - 2, px + 6, px + 11):
        c.rect(ix, 20, ix + 1, 23, hexc('9ab4a8'))                  # insulators
    wires = []
    last_x = W if run == 1 else (W if run == 2 else 168)         # by night the wires have come down
    for k, (y0, sag) in enumerate(((22, 10), (23, 8), (21, 12))):
        pts = []
        for x in range(px + 10, last_x):
            t = (x - px - 10) / float(W - px - 10)
            y = y0 + sag * math.sin(t * math.pi / 2.0) * 0.9 + t * 8
            pts.append((x, int(round(y))))
            c.put(x, int(round(y)), dark)
        wires.append(pts)
        if run == 3 and k != 1:                                      # a snapped end swinging down
            ex, ey = pts[-1]
            for d in range(1, 40 + 10 * k):
                c.put(ex + int(math.sin(d * 0.11) * 2.0), ey + d, dark)
    if run == 2:                                                     # one wire sagging low, nearly on the cars
        for x in range(px + 10, W):
            t = (x - px - 10) / float(W - px - 10)
            c.put(x, int(round(30 + 40 * math.sin(t * math.pi / 2.0) * 0.8)), dark)
    perches = []                                                     # where the crows sit (owner round 49: they are live now, they startle and fly)
    if run <= 2:
        for (wi, x) in ((0, 104), (0, 117), (1, 190)):
            for (xx, yy) in wires[wi]:
                if xx == x:
                    perches.append({'x': xx, 'y': yy})
    if run >= 2:
        g = LOOK[run]['grade']
        img = c.img
        pxl = img.load()
        for y in range(img.height):
            for x in range(img.width):
                r, gg, b, a = pxl[x, y]
                if a:
                    pxl[x, y] = (max(0, min(255, int(r * g['mul'][0]))), max(0, min(255, int(gg * g['mul'][1]))),
                                 max(0, min(255, int(b * g['mul'][2]))), a)
    return c.img, {'perches': perches}


# ================================================================================================================== FOG
def draw_fog(run, kind):
    """The afternoon's FOG (owner round 36j: "in the afternoon we can add a little fog"): soft, dithered banks that tile sideways so the game can
    drift them. 'mid' lies between the building and the garden — a thick bank on the ground, a thin one up the tower; 'front' lies over the
    garden — a low veil. Pixel-honest: alpha steps through four levels with a Bayer dither at the edges, no smooth gradient."""
    rng = random.Random(8800 + (1 if kind == 'mid' else 2))
    img = Image.new('RGBA', (W, SCENE_H), (0, 0, 0, 0))
    px = img.load()

    def noise(gw, gh, seed):
        r = random.Random(seed)
        g = Image.new('L', (gw, gh))
        gp = g.load()
        for yy in range(gh):
            for xx in range(gw):
                gp[xx, yy] = r.randrange(256)
        big = Image.new('L', (gw * 3, gh))
        for k in range(3):
            big.paste(g, (k * gw, 0))
        big = big.resize((W * 3, SCENE_H), Image.BICUBIC)
        return big.crop((W, 0, W * 2, SCENE_H)).load()
    n1 = noise(9, 40, 11 + (0 if kind == 'mid' else 50))
    n2 = noise(20, 90, 23 + (0 if kind == 'mid' else 50))
    tint = (236, 206, 204)
    for y in range(SCENE_H):
        if kind == 'mid':
            ground = math.exp(-((y - (GROUND_Y - 8)) / 20.0) ** 2) * 1.0           # a bank hugging the ground line
            tower = math.exp(-((y - 300) / 26.0) ** 2) * 0.42 + math.exp(-((y - 120) / 22.0) ** 2) * 0.30
            env = max(ground, tower)
        else:
            env = math.exp(-((y - (GROUND_Y + 30)) / 16.0) ** 2) * 0.75
        if env < 0.02:
            continue
        for x in range(W):
            v = (0.62 * n1[x, y] + 0.38 * n2[x, y]) / 255.0
            a = (v - 0.34) * 2.2 * env
            a += (bayer(x, y) - 0.5) * 0.12
            lvl = 0 if a < 0.12 else (1 if a < 0.30 else (2 if a < 0.52 else 3))
            if lvl:
                px[x, y] = tint + ((0, 34, 64, 98)[lvl],)
    return img


# ============================================================================================================== BURN
def draw_burn():
    """What the game lays over a floor that is ACTUALLY on fire in this playthrough (WorldState.fire_intensity): three charred windows
    (11x10, the frame sooted, the glass black and cracked) and four soot streaks (11x20, dense at the foot — the window — and
    feathering up the wall). Shared by all three runs."""
    img = Image.new('RGBA', (48, 32), (0, 0, 0, 0))
    c = Canvas(48, 32, seed=3)
    rng = random.Random(31)
    cells = {'char': [], 'soot': []}
    for i in range(3):
        x0 = i * 12
        c.rect(x0, 0, x0 + 10, 9, hexc('231c1a'))
        c.rect(x0 + 1, 1, x0 + 9, 8, hexc('0e0c10'))
        for k in range(4 + i):
            c.put(x0 + rng.randrange(1, 10), rng.randrange(1, 9), hexc('3a3236'))
        for k in range(3):                                          # a pane left hanging, cracked
            c.put(x0 + 2 + k, 1 + k, hexc('4a4044'))
        c.hline(x0 + 5, x0 + 9, 8, hexc('3a2a22'))
        cells['char'].append({'x': x0, 'y': 0, 'w': 11, 'h': 10})
    for i in range(4):
        x0, y0 = i * 12, 12
        for yy in range(20):
            t = 1.0 - yy / 19.0                                     # 1 at the foot, 0 at the top
            half = 2 + int(3.0 * t) + rng.randrange(0, 2)
            for dx in range(-half, half + 1):
                if rng.random() < 0.35 + 0.65 * t:
                    a = int(210 * (t ** 1.3)) - abs(dx) * 14
                    if a > 6:
                        c.put(x0 + 5 + dx, y0 + yy, (24, 20, 20, a))
        cells['soot'].append({'x': x0, 'y': y0, 'w': 11, 'h': 20})
    return c.img, cells


# ============================================================================================================== BUILD
def build(run):
    out = {}
    out['sky_%d.png' % run] = draw_sky(run)
    atlas, cloud_meta = draw_clouds(run)
    out['clouds_%d.png' % run] = atlas
    far, far_meta = draw_far(run)
    out['far_%d.png' % run] = far
    mid, mid_meta = draw_mid(run)
    out['mid_%d.png' % run] = mid
    scene, scene_meta, garden, garden_meta = draw_scene(run)
    out['scene_%d.png' % run] = scene
    over = scene_meta.pop('_over', None)
    if over is not None:
        out['winover_%d.png' % run] = over
    growth_img = scene_meta.pop('_growth', None)
    if growth_img is not None:
        out['growth_%d.png' % run] = growth_img
    out['garden_%d.png' % run] = garden
    if run == 2:                                                  # the afternoon's fog (owner round 36j)
        out['fog_2.png'] = draw_fog(2, 'mid')
        out['fogf_2.png'] = draw_fog(2, 'front')
    fore, fore_meta = draw_fore(run)
    out['fore_%d.png' % run] = fore
    L = LOOK[run]
    meta = {
        'run': run,
        'view': [W, VIEW_H],
        'layers': {'sky': {'p': 0.30, 'h': SKY_H}, 'far': {'p': 0.50, 'h': FAR_H}, 'mid': {'p': 0.75, 'h': MID_H},
                   'scene': {'p': 1.00, 'h': SCENE_H}, 'fog': {'p': 1.08, 'h': SCENE_H, 'drift': 3.0},
                   'garden': {'p': GARDEN_P, 'h': SCENE_H}, 'fogf': {'p': 1.22, 'h': SCENE_H, 'drift': 5.0}, 'fore': {'p': 1.30, 'h': FORE_H, 'lift': 30}},
        'scroll': 457,
        'clouds_atlas': cloud_meta,
        'far': far_meta, 'mid': mid_meta, 'scene': scene_meta, 'garden': garden_meta, 'fore': fore_meta,
        'building': {'x0': BX0, 'x1': BX1, 'ground': GROUND_Y, 'parapet': PARAPET_Y, 'top_floor_y': TOP_Y, 'floor_h': FH},
        'look': {'city_fires': L['city_fires'], 'city_smokes': list(L['city_smokes']), 'rain': run == 3,
                 'night': run == 3, 'fog': run == 2},
    }
    return out, meta


def clouds_placement():
    """Where the game puts clouds: {i atlas index, x, y at camera 0, p parallax, v drift px/s}. A cloud with parallax p sits on
    screen at y + p*c; the targets are picked for the END of the pan (c = scroll) so the title's sky is dressed, then a few
    more are scattered so the middle of the climb has some too."""
    rng = random.Random(2024)
    S = 457
    out = []
    # (x, y on screen at the end of the pan, parallax, atlas index): the sky above the roof — clouds at the edges, the middle open
    end = [(4, 20, 0.50, 0), (196, 30, 0.58, 2), (-14, 68, 0.70, 1), (214, 78, 0.64, 9), (120, 8, 0.46, 6), (96, 96, 0.80, 3),
           (60, 44, 0.54, 7), (236, 52, 0.52, 4), (150, 60, 0.74, 5), (-20, 108, 0.86, 8)]
    for (x, ye, p, i) in end:
        out.append({'i': i, 'x': x, 'y': int(ye - p * S), 'p': p, 'v': round(rng.uniform(1.5, 5.0), 2)})
    # through the middle of the climb (c ~ 150-330), mostly out to the sides of the tower
    for k in range(7):
        p = rng.choice((0.62, 0.7, 0.78, 0.86))
        c_mid = rng.uniform(150, 340)
        ys = rng.randrange(10, 130)
        side = -1 if k % 2 == 0 else 1
        x = rng.randrange(-30, 40) if side < 0 else rng.randrange(196, 262)
        out.append({'i': rng.randrange(0, 10), 'x': x, 'y': int(ys - p * c_mid), 'p': p, 'v': round(rng.uniform(1.5, 5.0), 2)})
    return out


def build_all():
    files = {}
    metas = {}
    for run in RUNS:
        f, m = build(run)
        m['clouds'] = clouds_placement()
        files.update(f)
        metas['opening_meta_%d.json' % run] = m
    burn, cells = draw_burn()
    files['burn.png'] = burn
    birds, birds_meta = opening_birds.draw_birds()
    files['birds.png'] = birds
    monsters, monsters_meta = opening_birds.draw_monsters()
    files['monsters.png'] = monsters
    figures, figures_meta = opening_figures.draw_sheet()
    files['figures.png'] = figures
    for m in metas.values():
        m['burn'] = cells
        m['birds'] = birds_meta
        m['monsters'] = monsters_meta
        m['figures'] = figures_meta
    return files, metas


def write_all(dst=OUT):
    os.makedirs(dst, exist_ok=True)
    files, metas = build_all()
    for name, im in files.items():
        im.save(os.path.join(dst, name))
    for name, m in metas.items():
        with open(os.path.join(dst, name), 'w') as f:
            json.dump(m, f, indent=1, sort_keys=True)
            f.write('\n')
    return files, metas


def compose(files, meta, cam, run):
    img = Image.new('RGBA', (W, VIEW_H), (0, 0, 0, 255))
    L = meta['layers']
    for key in ('sky', 'far', 'mid'):
        top = VIEW_H - L[key]['h'] + int(round(L[key]['p'] * cam))
        img.alpha_composite(files['%s_%d.png' % (key, run)], (0, top))
    atlas = files['clouds_%d.png' % run]
    for cl in meta['clouds']:
        a = meta['clouds_atlas'][cl['i']]
        spr = atlas.crop((a['x'], a['y'], a['x'] + a['w'], a['y'] + a['h']))
        y = cl['y'] + int(round(cl['p'] * cam))
        if -a['h'] < y < VIEW_H:
            img.alpha_composite(spr, (cl['x'], y))
    top = VIEW_H - L['scene']['h'] + int(round(L['scene']['p'] * cam))
    img.alpha_composite(files['scene_%d.png' % run], (0, top))
    if ('growth_%d.png' % run) in files:                          # the vines, laid flat (the game wriggles them)
        img.alpha_composite(files['growth_%d.png' % run], (0, top))
    for key, f in (('fog', 'fog_%d.png'), ('garden', 'garden_%d.png'), ('fogf', 'fogf_%d.png')):
        if (f % run) in files:
            top = VIEW_H - L[key]['h'] + int(round(L[key]['p'] * cam))
            img.alpha_composite(files[f % run], (0, top))
    top = VIEW_H - L['fore']['h'] + L['fore']['lift'] + int(round(L['fore']['p'] * cam))
    img.alpha_composite(files['fore_%d.png' % run], (0, top))
    return img.convert('RGB')


def preview(files, metas):
    """Composites of the screen at several camera heights, one row per run — what the game will show (without the animation)."""
    rows = []
    for run in RUNS:
        meta = metas['opening_meta_%d.json' % run]
        S = meta['scroll']
        shots = [compose(files, meta, c_, run) for c_ in (0, 120, 240, 340, S)]
        row = Image.new('RGB', (W * len(shots) + 4 * (len(shots) - 1), VIEW_H), (0, 0, 0))
        for i, sh in enumerate(shots):
            row.paste(sh, (i * (W + 4), 0))
        rows.append(row)
        for i, c_ in enumerate((0, 240, S)):
            compose(files, meta, c_, run).resize((W * 4, VIEW_H * 4), Image.NEAREST).save('/tmp/opening_r%d_%d.png' % (run, i))
    sheet = Image.new('RGB', (rows[0].width, sum(r.height for r in rows) + 4 * (len(rows) - 1)), (0, 0, 0))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height + 4
    big = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
    os.makedirs(os.path.join(ROOT, 'docs', 'art_reference'), exist_ok=True)
    big.save(os.path.join(ROOT, 'docs', 'art_reference', 'opening.png'))


def check():
    files, metas = build_all()
    bad = opening_figures.self_check()
    for name, im in files.items():
        p = os.path.join(OUT, name)
        if not os.path.exists(p):
            bad.append('missing ' + name)
            continue
        if Image.open(p).convert('RGBA').tobytes() != im.convert('RGBA').tobytes():
            bad.append('stale ' + name)
    for run in RUNS:                                               # the runner's route must stay clear of everything nearer than it
        for (x, r) in runner_clearance(run)[:3]:
            bad.append('runner run %d: covered at x %d, row %d (re-plan with plan_lane)' % (run, x, r))
    for (kind, sd, at) in opening_city.fire_seats():               # a fire on a roof stands on the roof
        bad.append('skyline: the fire on a %s has nothing solid under it (seed %d, %s)' % (kind, sd, at))
    for run in RUNS:                                               # the night's monsters stand on free ground
        for (who, nm, n) in things_covered(run):
            bad.append('garden run %d: the %s is drawn over a nearer %s (%d px)' % (run, who, nm, n))
    for run in RUNS:                                               # the garden's depth order (a far object over a near one is a clipping fault)
        for (ov, near, far) in garden_depth_violations(run):
            bad.append('garden run %d: %s is painted over by the FARTHER %s (%d px)' % (run, near, far, ov))
    for name, m in metas.items():
        mp = os.path.join(OUT, name)
        if not os.path.exists(mp):
            bad.append('missing ' + name)
            continue
        with open(mp) as f:
            if json.load(f) != json.loads(json.dumps(m, sort_keys=True)):
                bad.append('stale ' + name)
    return bad


if __name__ == '__main__':
    if '--check' in sys.argv:
        bad = check()
        if bad:
            print('opening art is out of date:', ', '.join(bad))
            sys.exit(1)
        print('opening art current')
        sys.exit(0)
    files, metas = write_all()
    if '--preview' in sys.argv:
        preview(files, metas)
    print('wrote', ', '.join(sorted(files)), '+', ', '.join(sorted(metas)))

"""Corridor art for floors 1-29 (building_floors) — a painted overlay replacing the old tile look.

Run:  python3 tools/art/corridor.py
Out:  assets/corridor/corridor_<section>_w<wear><variant>.png (+ _r2 / _r3 run looks),
      corridor_hallway / corridor_lobby, fire_<zone>.png overlays; previews in
      docs/art_reference/corridor/.

One 1120 x 192 image covers the corridor band exactly (world x 115..1235, y 243..435 — the
tilemap's used rect; building_floors.add_corridor_art puts it just above the TileMapLayer, so
doors, stairs, the elevator, lamps, fire and actors all still draw over it). Rows (local y):
  0..15    ceiling + cornice
  16..95   wall (paper / paint)
  96..153  dado rail + wainscot / lower wall
  154..159 skirting
  160..191 floor, feet line at 176 (world 419)
The two stairwell recesses (local x 16..95 and 1024..1103) get a dim stairwell wall + a framed
opening; the staircase sprites draw over them.

SECTIONAL IDENTITY (docs/ART_REQUIREMENTS.md) — three looks, owner-approved (round 12):
  high (21-29) a faded HOTEL-like hallway: teal damask, mahogany panels, a red runner;
  mid  (11-20) tired RESIDENTIAL: mustard stripes, cream tongue-and-groove, brown runner;
  low  (1-10)  INSTITUTIONAL: two-tone gloss paint, a painted line, pipes, checker lino.
Each look has three near-identical VARIANTS a/b/c (palette shift, picture order, one extra
fixture), picked per floor (building_floors.corridor_variant).

DILAPIDATION, three layers of it:
  DEPTH  a wear level by floor (building_floors.corridor_wear: 29-24 -> 0 .. 5-1 -> 4), baked in:
         damp + tide marks, cracks, paper torn to the plaster, holes to the blockwork, kicked-in
         panels, tags, a worn / torn runner, bin bags; pictures go missing, then fall (never crooked).
  TIME   run 2 / run 3 redraw the SAME corridor and add more of the same damage + blood (the day
         wears on — the time skip), and the pictures keep failing where they were already loose.
  FIRE   fire_<zone>.png (l / m / r / lm / mr / all): soot plumes up the walls and over the door
         heads, a blackened ceiling, charred runner, ash along the skirting. Drawn ABOVE the
         doors at runtime, picked from where fire has actually burned on that floor
         (WorldState.fire_scar_zone) — the scars stay after the fire is out, and across runs.
Wear never lands on a door, picture, fixture, stair or the elevator (Spots).
"""
import math
import os
import random
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import side_by_side, Canvas, hexc, shade, mix

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
CW, CH = 1120, 192
RECESS = ((16, 95), (1024, 1103))           # stair openings (the staircase art covers these)
PILASTER = ((0, 15), (96, 111), (1008, 1023), (1104, 1119))
DOORS = [201, 329, 455, 581, 714]            # apartment doors (local x centres), ±28
ELEVATOR = (880, 950)
KIT_X = 814                                  # wall extinguisher / maintenance door
WALL_TOP, RAIL_Y, SKIRT_Y, FLOOR_Y = 16, 96, 154, 160
SPOTS = [265, 392, 518, 647]                 # between doors: the sconces (+ a console / radiator / call point)
# the WALL SCONCES (scripts/floor_lighting.gd SCONCE_X − 115, bulb at local y 55): the light source of
# every floor (owner round 24). Drawn live (they light up), so the art keeps their wall bare.
SCONCES = SPOTS + [770]
SCONCE_Y = 55
LAYOUT = {'recess': (0, 1), 'spots': SPOTS}  # set per scene (hallway: left stair only; lobby: right)
DOOR_TOP = 74                                # door sprites cover y >= ~79 at DOORS ±28
ELEV_TOP = 64                                # the elevator sprite covers y >= ~69
EXIT_SIGN = (860, 40, 872, 50)
PIC_DY = 26                                  # wall fixtures (call points, hose reels) sit just above the rail
# where the game draws its live signs (scripts/floor_signs.gd taken_local — keep the two in step): the
# STAIRS signs, the floor numbers, the lift indicator, every door's number plate. No damage lands there.
SIGNS = ([(12, 12, 100, 38), (1020, 12, 1108, 38), (112, 32, 168, 82), (950, 32, 1004, 82), (898, 48, 932, 64)]
         + [(d - 50, 90, d - 24, 108) for d in DOORS] + [(814 - 56, 90, 814 - 24, 108)]    # STAFF is wider
         + [(x - 10, SCONCE_Y - 12, x + 10, SCONCE_Y + 12) for x in SCONCES])             # the sconces
# wear geometry, set per section (set_geom): the dado rail's top, the lower wall's top, skirting
DADO_Y, LOWER_Y, SKIRT_TOP = RAIL_Y, 100, SKIRT_Y
G = {}
LAST_TAKEN = []                              # what the last corridor() put on the wall/floor


def clear_of_openings(x):
    for (a, b) in [RECESS[i] for i in LAYOUT['recess']]:
        if a - 4 <= x <= b + 20:
            return False
    return True


# --- pieces ----------------------------------------------------------------------------------
def ceiling(c, col, cornice, cornice_hi):
    c.rect(0, 0, CW - 1, 9, shade(col, 0.8))
    c.dither(0, 6, CW - 1, 9, shade(col, 0.7), 0.5)
    c.rect(0, 10, CW - 1, 15, cornice)
    c.hline(0, CW - 1, 10, cornice_hi)
    c.hline(0, CW - 1, 12, shade(cornice, 0.85))
    c.hline(0, CW - 1, 15, shade(cornice, 0.6))


def recesses(c, wall):
    """The stairwell shafts behind the openings: a dim wall with a darker band at the top."""
    dim = shade(wall, 0.45)
    for (a, b) in [RECESS[i] for i in LAYOUT['recess']]:
        c.rect(a, WALL_TOP, b, FLOOR_Y - 1, dim)
        c.dither(a, WALL_TOP, b, WALL_TOP + 20, shade(dim, 0.7), 0.5)
        c.vline(a, WALL_TOP, FLOOR_Y - 1, shade(dim, 0.6))
        c.vline(b, WALL_TOP, FLOOR_Y - 1, shade(dim, 0.6))


def pilasters(c, col, hi, out):
    """Moulded door-casing pilasters framing each stair opening + the corridor's end walls."""
    inner = {0: PILASTER[1], 1: PILASTER[2]}
    for (a, b) in [PILASTER[0], PILASTER[3]] + [inner[i] for i in LAYOUT['recess']]:
        c.rect(a, WALL_TOP - 2, b, FLOOR_Y - 1, col)
        c.vline(a, WALL_TOP - 2, FLOOR_Y - 1, out)
        c.vline(b, WALL_TOP - 2, FLOOR_Y - 1, out)
        c.vline(a + 2, WALL_TOP, FLOOR_Y - 4, hi)
        c.vline(b - 3, WALL_TOP, FLOOR_Y - 4, shade(col, 0.8))
        c.rect(a, FLOOR_Y - 8, b, FLOOR_Y - 1, shade(col, 0.8))           # plinth block
        c.hline(a, b, FLOOR_Y - 8, hi)
    for (a, b) in [RECESS[i] for i in LAYOUT['recess']]:                   # the lintel over each opening
        c.rect(a, WALL_TOP - 2, b, WALL_TOP + 2, col)
        c.hline(a, b, WALL_TOP + 2, out)
        c.hline(a, b, WALL_TOP - 1, hi)


def floor_boards(c, cols, seam):
    rows = [160, 164, 169, 175, 182, 192]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        col = cols[r % len(cols)]
        c.rect(0, y0, CW - 1, y1, col)
        c.hline(0, CW - 1, y1, seam)
        for x in range((r * 29) % 64, CW, 64):
            c.vline(x, y0, y1, seam)
    c.hline(0, CW - 1, FLOOR_Y, shade(cols[0], 0.5))


def runner(c, base, border, pattern, y0=166, y1=186):
    c.rect(0, y0, CW - 1, y1, base)
    c.hline(0, CW - 1, y0, border)
    c.hline(0, CW - 1, y0 + 1, border)
    c.hline(0, CW - 1, y1, border)
    c.hline(0, CW - 1, y1 - 1, border)
    for x in range(0, CW, 16):
        cy = (y0 + y1) // 2
        c.put(x + 8, cy - 2, pattern); c.put(x + 7, cy - 1, pattern); c.put(x + 9, cy - 1, pattern)
        c.put(x + 6, cy, pattern); c.put(x + 10, cy, pattern)
        c.put(x + 7, cy + 1, pattern); c.put(x + 9, cy + 1, pattern); c.put(x + 8, cy + 2, pattern)
    for x in range(0, CW, 2):                                               # worn fibre
        if (x * 7) % 5 == 0:
            c.put(x, y0 + 4 + (x % 11), shade(base, 1.12))


def exit_sign(c):
    import fixtures                                                            # the running-man EXIT sign
    fixtures.exit_sign(c)


def light_switches(c, plate):
    for d in DOORS:                                                          # beside every door
        x, y0 = d + 35, 86
        c.box(x - 2, y0, x + 2, y0 + 5, plate, shade(plate, 0.62))
        c.put(x, y0 + 2, shade(plate, 0.5))


def doormats(c, mats, lvl):
    """A mat outside some flats — the residents who still bother. Fewer and filthier lower down."""
    for i in (mats[:max(0, len(mats) - lvl // 2)] if lvl < 4 else ()):
        d = DOORS[i] + (3 if lvl >= 2 and i % 2 else 0)
        col = shade(hexc('9a7448' if i % 2 else '5a6a58'), 1.0 - 0.07 * lvl)
        x0, x1, y0, y1 = d - 15, d + 15, 161, 167
        c.rect(x0, y0, x1, y1, col)
        c.hline(x0, x1, y0, shade(col, 1.1))
        c.hline(x0, x1, y1, shade(col, 0.6))
        c.vline(x0, y0, y1, shade(col, 0.75))
        c.vline(x1, y0, y1, shade(col, 0.7))
        for x in range(x0 + 2, x1 - 1, 2):
            c.vline(x, y0 + 2, y1 - 2, shade(col, 0.88))


def wall_shade(c, x0, y0, x1, y1, deep=2):
    """What a box screwed to the wall throws on it: the sconce is above, so it falls under the box and a little to the right, softer as it goes."""
    for k in range(1, deep + 1):
        a = 104 - 38 * (k - 1)
        c.hline(x0 + 1, x1 + 1, y1 + k, (0, 0, 0, a))
        if k == 1:
            c.vline(x1 + 1, y0 + 2, y1, (0, 0, 0, 72))


def radiator(c, cx):
    """The column radiator between two doors: the furniture library's own, seen straight on (one drawing per thing: furn_fillers.radiator)."""
    import furnlib as FL
    import furn_fillers                                                       # noqa: F401  (registers it)
    pc = FL.REGISTRY['radiator']
    spr, info = FL.render(pc, pc.variants['cream'], 160)                      # 160 = the vanishing point's own column: no side shows, only the top
    c.img.alpha_composite(spr, (cx - pc.w // 2 - info['rx'], FLOOR_Y + 2 - info['ry']))


def console_table(c, cx, wood):
    """A hotel console under a sconce, flowers and the post on it: the corridor dressing's own hall table (one drawing per thing: corridor_props3d.hall_table)."""
    import corridor_props3d as C3
    from corridor_props import SHADOW
    got = []
    C3.hall_table(lambda _name, k: got.append(k.img), 'console', 11, kind='flowers', wood=wood)
    c.img.alpha_composite(got[0], (cx - got[0].width // 2, FLOOR_Y + 5 - (got[0].height - 1 - SHADOW)))


def call_point(c, cx, cy):
    """A fire-alarm call point: a red box standing off the wall, its face let into it - the black dot one presses and the two arrows at it - and the keyhole under it."""
    red = hexc('b02e28')
    x0, y0, x1, y1 = cx - 6, cy - 6, cx + 6, cy + 6
    wall_shade(c, x0, y0, x1, y1)
    c.box(x0, y0, x1, y1, red, hexc('561814'))
    c.hline(x0 + 1, x1 - 1, y0 + 1, shade(red, 1.42)); c.vline(x0 + 1, y0 + 2, y1 - 1, shade(red, 1.22))
    c.hline(x0 + 1, x1 - 1, y1 - 1, shade(red, 0.62)); c.vline(x1 - 1, y0 + 2, y1 - 1, shade(red, 0.72))
    c.box(cx - 4, cy - 3, cx + 4, cy + 3, hexc('ece8dc'), shade(red, 0.52))
    c.hline(cx - 3, cx + 3, cy - 2, hexc('b9b3a4')); c.vline(cx - 3, cy - 1, cy + 2, hexc('cfc9ba'))        # the lip's shade on the face
    ink = hexc('1e1c1c')
    c.rect(cx - 1, cy - 1, cx + 1, cy + 1, ink); c.put(cx - 1, cy - 1, hexc('55504c'))
    c.put(cx - 3, cy, ink); c.put(cx + 3, cy, ink)
    c.put(cx, y1 - 1, hexc('2a0c0a'))


def hose_reel(c, cx):
    """A fire-hose cabinet: a red steel box with a glazed door, the hose wound on its drum in the dark inside, the brass nozzle clipped beside it, a latch."""
    import math
    d = PIC_DY + 6                                                            # under the sconce
    x0, y0, x1, y1 = cx - 11, 30 + d, cx + 11, 58 + d
    red = hexc('b8322a')
    wall_shade(c, x0, y0, x1, y1, deep=3)
    c.box(x0, y0, x1, y1, red, hexc('561814'))
    c.hline(x0 + 1, x1 - 1, y0 + 1, shade(red, 1.40)); c.vline(x0 + 1, y0 + 2, y1 - 1, shade(red, 1.20))
    c.hline(x0 + 1, x1 - 1, y1 - 1, shade(red, 0.60)); c.vline(x1 - 1, y0 + 2, y1 - 1, shade(red, 0.70))
    gx0, gy0, gx1, gy1 = x0 + 3, y0 + 3, x1 - 3, y1 - 3
    c.rect(gx0, gy0, gx1, gy1, hexc('2c2624'))
    for y in range(gy0 + 1, gy1 + 1):                                         # the back of the box, the lamp reaching into its foot
        c.hline(gx0 + 1, gx1, y, shade(hexc('6a4a42'), 0.62 + 0.40 * (y - gy0) / float(gy1 - gy0)))
    rx, ry, R = cx, gy0 + 10, 7.4
    for y in range(int(ry - R), int(ry + R) + 2):
        for x in range(int(rx - R), int(rx + R) + 2):
            r = math.hypot(x - rx, y - ry)
            if r > R:
                continue
            lit = 1.0 - 0.34 * ((x - rx) + (y - ry)) / (R * 1.42)              # lit from above and the left
            if r > R - 1.2:
                col = shade(red, 0.90 * lit)                                  # the drum's rim
            elif r > 2.6:
                col = shade(hexc('8d8478'), (0.98 if int(r * 1.05) % 2 else 0.60) * lit)      # the hose, turn upon turn
            else:
                col = shade(hexc('9aa0a0'), 0.92 * lit) if r > 0.8 else hexc('2c2624')         # the steel hub, the spindle's end in it
            c.put(x, y, col)
    c.vline(rx + 7, ry + 1, gy1 - 4, hexc('8d8478')); c.put(rx + 7, ry, hexc('b9b0a2'))                      # the free end, down to its nozzle
    c.rect(rx + 6, gy1 - 3, rx + 8, gy1 - 2, hexc('b88a3a')); c.put(rx + 6, gy1 - 3, hexc('f0d488')); c.put(rx + 7, gy1 - 1, hexc('8a6426'))
    for y in range(gy0 + 1, gy1 + 1):                                         # the pane: the light slants across its corner, and a thin line after it
        for x in range(gx0 + 1, gx1 + 1):
            s = (x - gx0) + (y - gy0)
            if s <= 7 or 10 <= s <= 11:
                c.put(x, y, (222, 232, 232, 50 if s <= 7 else 34))
    c.hline(gx0, gx1, gy1 + 1, shade(red, 1.30))                              # the sill of the door's frame catches the light
    c.rect(x1 - 2, y0 + 13, x1 - 1, y0 + 16, hexc('9aa0a2')); c.put(x1 - 2, y0 + 13, hexc('dfe4e4')); c.hline(x1 - 2, x1 - 1, y0 + 17, shade(red, 0.55))     # the latch


# --- the three sections, and their near-identical variants -----------------------------------
HIGH = {
    'a': dict(wall='3f5a5a', motif='7a8a6a', runner=('7a2424', 'b58f4a', 'a8483a'), mats=(1, 3)),
    'b': dict(wall='3a5462', motif='6f8492', runner=('6a2632', 'b58f4a', '9a4452'), console=1, mats=(0, 2)),
    'c': dict(wall='465f58', motif='83926e', runner=('7e3222', 'c09a52', 'aa5638'), mats=(2, 4)),
}
MID = {
    'a': dict(wall='b39a5a', dark='a38a4e', light='bca562', pitch=8,
              runner=('6a5040', '4a3428', '8a6a54'), mats=(0, 3)),
    'b': dict(wall='a99e62', dark='988e54', light='b4aa6e', pitch=8,
              runner=('5a4a44', '3e3230', '7a6660'),
              radiators=True, mats=(1, 2, 4)),
    'c': dict(wall='b8955a', dark='a6844c', light='c4a266', pitch=10,
              runner=('6e4a3a', '4e3024', '946a54'), mats=(3,)),
}
LOW = {
    'a': dict(upper='a9b8a0', lower='3e5a48', lino=('8a8a78', '5a5e52'),
              fixtures=(None, 'call', None, 'call'), mats=(2,)),
    'b': dict(upper='a8b6b6', lower='3e4e5c', lino=('8a8a82', '4e5662'),
              fixtures=('call', None, 'call', None), mats=(0,)),
    'c': dict(upper='b6b69c', lower='5a4a3c', lino=('8c7c62', '5a4e40'),
              fixtures=(None, 'call', 'hose', None), mats=(1, 4)),
}


def high(c, P, occ):
    """Upper floors: a faded hotel-like hallway."""
    wall, motif = hexc(P['wall']), hexc(P['motif'])
    ceiling(c, hexc('c9c0a8'), hexc('d8cfb4'), hexc('ece4cc'))
    c.rect(0, WALL_TOP, CW - 1, RAIL_Y - 1, wall)
    for y in range(WALL_TOP + 6, RAIL_Y - 4, 12):                            # damask diamonds
        off = 0 if ((y - WALL_TOP) // 12) % 2 == 0 else 12
        for x in range(off, CW, 24):
            for (dx, dy) in ((0, -3), (-1, -2), (1, -2), (-2, -1), (2, -1), (-3, 0), (3, 0),
                             (-2, 1), (2, 1), (-1, 2), (1, 2), (0, 3)):
                c.put(x + dx, y + dy, motif)
            c.put(x, y, hexc('b58f4a'))
    c.rect(0, RAIL_Y, CW - 1, RAIL_Y + 3, hexc('b58f4a'))                     # a brass-capped rail
    c.hline(0, CW - 1, RAIL_Y, hexc('d9b86a'))
    c.hline(0, CW - 1, RAIL_Y + 3, hexc('5a3a20'))
    wood, wood_dk, wood_lt = hexc('4a2a1e'), hexc('3a1f16'), hexc('5e3828')
    c.rect(0, RAIL_Y + 4, CW - 1, SKIRT_Y - 1, wood)
    for x in range(0, CW, 40):                                                # raised panels
        c.box(x + 4, RAIL_Y + 9, x + 35, SKIRT_Y - 5, wood, wood_dk)
        c.hline(x + 5, x + 34, RAIL_Y + 10, wood_lt)
        c.vline(x + 5, RAIL_Y + 10, SKIRT_Y - 6, wood_lt)
    c.rect(0, SKIRT_Y, CW - 1, FLOOR_Y - 1, hexc('2a1810'))
    c.hline(0, CW - 1, SKIRT_Y, wood_lt)
    floor_boards(c, [hexc('6a4630'), hexc('5e3e2a'), hexc('704a34')], hexc('3a2418'))
    rb, rd, rp = (hexc(h) for h in P['runner'])
    runner(c, rb, rd, rp)
    recesses(c, wall)
    pilasters(c, hexc('5e3828'), hexc('7a4a34'), hexc('2a1810'))
    light_switches(c, hexc('b58f4a'))
    # (owner round 24: no picture frames out in a corridor — a sconce hangs between the doors)
    for i, x in enumerate(LAYOUT['spots']):
        if P.get('console') == i:
            console_table(c, x, hexc('6e4230'))
            occ.append((x - 17, 104, x + 17, FLOOR_Y + 7))
    exit_sign(c)


def mid(c, P, occ):
    """Middle floors: tired residential."""
    wall = hexc(P['wall'])
    ceiling(c, hexc('c9bda0'), hexc('d6cbb0'), hexc('e6dcc2'))
    c.rect(0, WALL_TOP, CW - 1, RAIL_Y - 1, wall)
    p = P['pitch']
    for x in range(0, CW, p):                                                  # stripes
        c.vline(x + 2, WALL_TOP, RAIL_Y - 1, hexc(P['dark']))
        c.vline(x + 3, WALL_TOP, RAIL_Y - 1, hexc(P['dark']))
        c.vline(x + p - 2, WALL_TOP, RAIL_Y - 1, hexc(P['light']))
    c.dither(0, WALL_TOP, CW - 1, WALL_TOP + 6, hexc('8a7644'), 0.5)
    c.rect(0, RAIL_Y, CW - 1, RAIL_Y + 3, hexc('8a6443'))
    c.hline(0, CW - 1, RAIL_Y, hexc('a47a54'))
    c.hline(0, CW - 1, RAIL_Y + 3, hexc('4a3020'))
    cream = hexc('d6cbb0')
    c.rect(0, RAIL_Y + 4, CW - 1, SKIRT_Y - 1, cream)
    for x in range(0, CW, 6):                                                  # tongue and groove
        c.vline(x, RAIL_Y + 4, SKIRT_Y - 1, hexc('b9ae92'))
        c.vline(x + 1, RAIL_Y + 4, SKIRT_Y - 1, hexc('e2d8be'))
    c.dither(0, SKIRT_Y - 10, CW - 1, SKIRT_Y - 1, hexc('a89e84'), 0.5)        # scuffed low down
    c.rect(0, SKIRT_Y, CW - 1, FLOOR_Y - 1, hexc('6b4a31'))
    c.hline(0, CW - 1, SKIRT_Y, hexc('8a6443'))
    floor_boards(c, [hexc('7a5a3e'), hexc('6e5036'), hexc('846244')], hexc('4a3424'))
    rb, rd, rp = (hexc(h) for h in P['runner'])
    runner(c, rb, rd, rp)
    recesses(c, wall)
    pilasters(c, hexc('d6cbb0'), hexc('ece4cc'), hexc('7a6a50'))
    light_switches(c, hexc('e6e0cc'))
    for i, x in enumerate(LAYOUT['spots']):
        if P.get('radiators'):
            radiator(c, x)
            occ.append((x - 20, 124, x + 19, FLOOR_Y + 3))
    exit_sign(c)


def low(c, P, occ):
    """Lower floors: institutional two-tone gloss paint, pipes, checker lino."""
    upper, lower = hexc(P['upper']), hexc(P['lower'])
    ceiling(c, hexc('b9bdb0'), hexc('c9ccc0'), hexc('dcdfd4'))
    c.rect(0, WALL_TOP, CW - 1, RAIL_Y - 1, upper)
    c.dither(0, WALL_TOP, CW - 1, RAIL_Y - 1, shade(upper, 1.05), 0.08, pattern='random')
    c.rect(0, 18, CW - 1, 21, hexc('7a8480'))                                   # a pipe run along the top
    c.hline(0, CW - 1, 18, hexc('9aa3a0'))
    c.hline(0, CW - 1, 21, hexc('4a524e'))
    for x in range(40, CW, 96):
        c.rect(x, 17, x + 3, 22, hexc('5a625e'))                                # brackets
    c.rect(0, 24, CW - 1, 25, hexc('6a7270'))                                   # a thin conduit
    c.rect(0, RAIL_Y, CW - 1, RAIL_Y + 2, hexc('26302a'))                       # the painted line
    c.rect(0, RAIL_Y + 3, CW - 1, SKIRT_Y - 1, lower)
    c.dither(0, RAIL_Y + 3, CW - 1, RAIL_Y + 6, shade(lower, 1.18), 0.5)
    c.rect(0, SKIRT_Y, CW - 1, FLOOR_Y - 1, hexc('26302a'))
    rows = [160, 165, 171, 178, 186, 192]                                       # checker lino
    la, lb = hexc(P['lino'][0]), hexc(P['lino'][1])
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for x in range(0, CW, 16):
            c.rect(x, y0, x + 15, y1, la if ((x // 16) + r) % 2 else lb)
    c.hline(0, CW - 1, FLOOR_Y, hexc('3a3e36'))
    recesses(c, upper)
    pilasters(c, hexc('7a8480'), hexc('9aa3a0'), hexc('3a403e'))
    light_switches(c, hexc('c8ccc4'))
    for i, x in enumerate(LAYOUT['spots']):                                     # the building's own fixtures
        kind = P['fixtures'][i]
        d = PIC_DY + 4                                                          # under the sconce
        if kind == 'call':
            call_point(c, x, 46 + d)
            occ.append((x - 7, 39 + d, x + 7, 53 + d))
        elif kind == 'hose':
            hose_reel(c, x)
            occ.append((x - 12, 34 + PIC_DY + 6, x + 12, 62 + PIC_DY + 6))
    exit_sign(c)


# per-section wear geometry + materials (what the damage reveals, what a tag is drawn in)
SECTION = {
    'high': dict(fn=high, variants=HIGH, lower=RAIL_Y + 4, peel='paper', floor='runner',
                 boards=('6a4630', '5e3e2a', '704a34'), tags=('c8c4b8', 'c84a3a', 'd8c040')),
    'mid': dict(fn=mid, variants=MID, lower=RAIL_Y + 4, peel='paper', floor='runner',
                boards=('7a5a3e', '6e5036', '846244'), tags=('1e1e22', '8a2a2a', '2a3a6a')),
    'low': dict(fn=low, variants=LOW, lower=RAIL_Y + 3, peel='paint', floor='lino',
                boards=None, tags=('1e1e22', '8a2a2a', '2a3a6a')),
    'lobby': dict(lower=RAIL_Y + 4, peel='paint', floor='lino', boards=None, tags=('1e1e22', '8a2a2a', '2a3a6a')),      # drawn by lobby_wall.py; only its wear comes through here
}
# which wear levels each section can meet (building_floors.corridor_wear over its floors)
SECTION_LEVELS = {'high': (0, 1), 'mid': (1, 2, 3), 'low': (3, 4)}


def set_geom(section):
    global LOWER_Y
    G.clear()
    G.update(SECTION[section])
    LOWER_Y = G['lower']


class Spots:
    """What's already on the wall, so wear and props never land on a fixture, a door or a stair."""

    def __init__(self, taken=()):
        self.taken = list(taken)

    def take(self, x0, y0, x1, y1):
        self.taken.append((x0, y0, x1, y1))

    def free(self, x0, y0, x1, y1, pad=2):
        if x0 < 6 or x1 > CW - 7:
            return False
        for (a, b) in [RECESS[i] for i in LAYOUT['recess']]:
            if x1 >= a - 8 and x0 <= b + 20:
                return False
        if y1 >= DOOR_TOP:
            for d in DOORS:
                if x1 >= d - 30 - pad and x0 <= d + 30 + pad:
                    return False
        if y1 >= ELEV_TOP and x1 >= ELEVATOR[0] - 4 and x0 <= ELEVATOR[1] + 4:
            return False
        if x1 >= KIT_X - 14 and x0 <= KIT_X + 14 and y1 >= 70:
            return False
        for (a, b, c_, d) in self.taken:
            if x1 >= a - pad and x0 <= c_ + pad and y1 >= b - pad and y0 <= d + pad:
                return False
        return True

    def find(self, rng, w, h, y_lo, y_hi, tries=60, pad=2, zones=None):
        for _ in range(tries):
            x0 = rng.randrange(8, CW - 8 - w)
            if zones and rng.random() < 0.8:                  # damage gathers where the rot is
                x0 = min(max(8, int(rng.gauss(rng.choice(zones), 55)) - w // 2), CW - 8 - w)
            y0 = rng.randrange(y_lo, max(y_lo + 1, y_hi - h))
            if self.free(x0, y0, x0 + w, y0 + h, pad):
                return x0, y0
        return None


# --- pictures failing: gone (a clean patch + the nail), then down on the floor --------------------
# (owner round 23: they no longer hang crooked first — "photo frames that are sort of diagonal in the
# corridor… weird")
def _lum(p):
    return 0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]


# --- wear -------------------------------------------------------------------------------------
WEAR = {
    0: dict(dim=1.00, yellow=0.00, scuffs=6, worn=0.0, stains=0, tide=0, cracks=0, graffiti=0,
            peel=0, kick=0, holes=0, mould=0.0, streaks=0, torn=0, tape=0,
            bags=0, boxes=0, debris=0, ceil_stain=0),
    1: dict(dim=0.98, yellow=0.03, scuffs=22, worn=0.35, stains=4, tide=1, cracks=2, graffiti=0,
            peel=1, kick=0, holes=0, mould=0.0, streaks=0, torn=0, tape=0,
            bags=0, boxes=0, debris=0, ceil_stain=1),
    2: dict(dim=0.955, yellow=0.06, scuffs=36, worn=0.55, stains=9, tide=3, cracks=5, graffiti=2,
            peel=3, kick=1, holes=0, mould=0.0, streaks=2, torn=0, tape=1,
            bags=0, boxes=0, debris=4, ceil_stain=2),
    3: dict(dim=0.925, yellow=0.1, scuffs=50, worn=0.75, stains=14, tide=4, cracks=9, graffiti=4,
            peel=6, kick=2, holes=1, mould=0.25, streaks=4, torn=2, tape=2,
            bags=1, boxes=1, debris=12, ceil_stain=3),
    4: dict(dim=0.89, yellow=0.14, scuffs=60, worn=0.9, stains=20, tide=6, cracks=14, graffiti=6,
            peel=9, kick=3, holes=4, mould=0.5, streaks=7, torn=4, tape=2,
            bags=4, boxes=2, debris=30, ceil_stain=4),
}
# Run 2 / run 3 (the time skip): the same corridor, more of the same damage on top. (The blood,
# bullet holes, scrawls etc. are per-FLOOR runtime decals — scripts/corridor_decals.gd — so they
# differ floor to floor instead of repeating with the baked image.)
_NONE = {k: 0 for k in WEAR[0]}
RUN_EXTRA = {
    2: dict(_NONE, dim=0.95, scuffs=20, stains=6, tide=1, cracks=3, peel=2,
            graffiti=1, debris=10, bags=1),
    3: dict(_NONE, dim=0.88, scuffs=30, stains=12, tide=2, cracks=6, peel=4, holes=1,
            kick=1, graffiti=2, mould=0.2, torn=1, debris=24, bags=2),
}
TAN = (140, 112, 76, 255)


def _blob(rng, cx, cy, rx, ry):
    ph = [rng.random() * 6.28 for _ in range(3)]

    def f(x, y):
        a = math.atan2((y - cy) / ry, (x - cx) / rx)
        k = 1.0 + 0.26 * math.sin(3 * a + ph[0]) + 0.14 * math.sin(5 * a + ph[1]) + 0.07 * math.sin(9 * a + ph[2])
        return (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2) ** 0.5 / k
    return f


def _mul(p, r, g, b):
    return (int(p[0] * r), int(p[1] * g), int(p[2] * b), 255)


def age_paint(c, w):
    """Grime + nicotine yellowing: the whole band dims, the walls yellow."""
    if w['dim'] >= 1.0 and w['yellow'] <= 0.0:
        return
    for y in range(CH):
        wall = WALL_TOP <= y < SKIRT_Y
        yb = 1.0 - w['yellow'] if wall else 1.0 - w['yellow'] * 0.4
        for x in range(CW):
            p = c.px[x, y]
            c.px[x, y] = _mul(p, w['dim'], w['dim'] * (1.0 - w['yellow'] * 0.25), w['dim'] * yb)


def wear_walls(c, w, sp, rng, zones):
    px = c.px

    def wall_ok(x, y):
        return 0 <= x < CW and WALL_TOP + 1 <= y < SKIRT_Y and sp.free(x, y, x, y, 0)

    def put(x, y, col):
        if wall_ok(x, y):
            c.put(x, y, col)

    def get(x, y):
        return px[min(max(x, 0), CW - 1), min(max(y, 0), CH - 1)]
    for i in range(w['tide']):                                              # damp coming through
        at = sp.find(rng, 50, 30, WALL_TOP + 1, 60, pad=4, zones=zones)
        if not at:
            continue
        cx = at[0] + 25
        rx, ry = rng.randrange(14, 26), rng.randrange(12, 26)
        f = _blob(rng, cx, WALL_TOP, rx, ry)                                 # hangs off the ceiling
        for y in range(WALL_TOP + 1, WALL_TOP + ry * 2):
            for x in range(cx - rx * 2, cx + rx * 2):
                if not wall_ok(x, y):
                    continue
                d, p = f(x, y), px[x, y]
                if d < 0.84:                                                  # a faint brown wash
                    put(x, y, mix(p, TAN, 0.14))
                elif d < 0.97:                                                # the dried tide line
                    put(x, y, mix(mix(p, TAN, 0.45), (60, 44, 30, 255), 0.25))
                elif d < 1.08 and (x + y) % 2:
                    put(x, y, mix(p, TAN, 0.25))
        for _ in range(w['streaks'] // max(1, w['tide']) + (1 if w['streaks'] else 0)):
            x = cx + rng.randrange(-rx // 2, rx // 2 + 1)                     # water running down
            for y in range(WALL_TOP + ry, WALL_TOP + ry + 20 + rng.randrange(0, 60)):
                put(x, y, mix(get(x, y), TAN, 0.3))
                if rng.random() < 0.06:
                    x += rng.choice((-1, 1))
        if w['mould'] > 0:                                                    # black mould in the wet
            for y in range(WALL_TOP + 1, WALL_TOP + ry):
                for x in range(cx - rx, cx + rx):
                    k = w['mould'] * max(0.0, 0.9 - f(x, y)) * (1.0 - (y - WALL_TOP) / ry)
                    if rng.random() < k * 1.6:
                        put(x, y, hexc('222820', 170 + int(80 * min(1.0, k * 2))))
    for _ in range(w['cracks']):
        x, y = rng.randrange(20, CW - 20), rng.randrange(WALL_TOP + 1, 70)
        if zones and rng.random() < 0.7:
            x = min(max(20, int(rng.gauss(rng.choice(zones), 60))), CW - 20)
        for k in range(rng.randrange(10, 34)):
            put(x, y, mix(get(x, y), (26, 22, 18, 255), 0.5))
            x += rng.choice((-1, 0, 1, 1))
            y += 1
    plaster = hexc('cbb89c')
    backing = hexc('ddd3bc') if G['peel'] == 'paper' else hexc('c8c2a0')    # paper backing / old paint
    for _ in range(w['peel']):                                               # paper torn / paint flaking
        at = sp.find(rng, 18, 22, WALL_TOP + 4, DADO_Y - 4, pad=3, zones=zones)
        if not at:
            continue
        x0, y0 = at
        f = _blob(rng, x0 + 9, y0 + 11, rng.randrange(5, 9), rng.randrange(6, 11))
        g = _blob(rng, x0 + 9, y0 + 12, rng.randrange(2, 6), rng.randrange(3, 7))
        for y in range(y0 - 6, y0 + 28):
            for x in range(x0 - 6, x0 + 24):
                d = f(x, y)
                if d <= 1.0:
                    put(x, y, plaster if g(x, y) <= 1.0 else (backing if (x * 5 + y * 3) % 11 else shade(backing, 0.92)))
                elif d <= 1.14:
                    p = get(x, y)                                             # the lifted, curling lip
                    put(x, y, shade(p, 1.25) if (y < y0 + 11) == (x < x0 + 9) else _mul(p, 0.6, 0.58, 0.55))
        if G['peel'] == 'paper' and rng.random() < 0.6:                       # a strip hanging down
            sx = x0 + rng.randrange(4, 14)
            for y in range(y0 + 18, y0 + 18 + rng.randrange(6, 14)):
                put(sx, y, backing)
                put(sx + 1, y, shade(backing, 0.86))
        sp.take(x0, y0, x0 + 18, y0 + 22)
    for _ in range(w['holes']):                                              # through to the blockwork
        at = sp.find(rng, 22, 18, 30, DADO_Y - 6, pad=4, zones=zones)
        if not at:
            continue
        x0, y0 = at
        cx, cy = x0 + 11, y0 + 9
        f = _blob(rng, cx, cy, rng.randrange(7, 11), rng.randrange(5, 8))
        for y in range(cy - 16, cy + 16):
            for x in range(cx - 20, cx + 20):
                d = f(x, y)
                sh = 6 if (y // 5) % 2 else 0
                if d <= 1.0:
                    blk = hexc('6e6a64') if ((y // 5) + (x + sh) // 12) % 2 else hexc('7a766e')
                    if y % 5 == 0 or (x + sh) % 12 == 0:
                        blk = hexc('4a4640')
                    if d > 0.8 and y < cy:
                        blk = hexc('2e2a26')                                  # the lip's shadow
                    put(x, y, blk)
                elif d <= 1.3:
                    put(x, y, plaster if (x + y) % 3 else shade(plaster, 0.9))
        sp.take(x0 - 6, y0 - 4, x0 + 28, y0 + 22)
        for k in range(12):                                                  # what fell out, at the wall
            dx = x0 + rng.randrange(-6, 28)
            dy = FLOOR_Y + 1 + rng.randrange(0, 4)
            c.rect(dx, dy, dx + rng.randrange(0, 3), dy + rng.randrange(0, 2), plaster)
    for _ in range(w['kick']):                                               # a kicked-in panel
        at = sp.find(rng, 14, 10, LOWER_Y + 8, SKIRT_Y - 6, pad=3, zones=zones)
        if not at:
            continue
        x0, y0 = at
        f = _blob(rng, x0 + 7, y0 + 5, 6, 4)
        for y in range(y0 - 4, y0 + 12):
            for x in range(x0 - 4, x0 + 18):
                d = f(x, y)
                if d <= 1.0:
                    put(x, y, hexc('1e1a16') if y < y0 + 3 else hexc('36302a'))
                elif d <= 1.3 and (x + 2 * y) % 3:
                    put(x, y, shade(get(x, y), 1.35))                         # splinters / chips
        sp.take(x0, y0, x0 + 14, y0 + 10)
    for i in range(w['graffiti']):                                           # a marker tag, 2px strokes
        at = sp.find(rng, 30, 14, 44, DADO_Y - 4, pad=4, zones=zones)
        if not at:
            continue
        x0, y0 = at
        col = hexc(G['tags'][i % 3])
        x, y = x0, y0 + 7
        for k in range(rng.randrange(22, 34)):
            put(x, y, col)
            put(x, y + 1, col)
            if k % 4 == 3:
                x += 2
            else:
                y += rng.choice((-2, -1, 1, 2)) if 1 < y - y0 < 11 else (2 if y - y0 <= 1 else -2)
                x += rng.choice((0, 1))
        if rng.random() < 0.5:
            c.hline(x0 - 1, min(x + 2, x0 + 30), y0 + 14, col)
        sp.take(x0, y0, x0 + 30, y0 + 14)
    for _ in range(w['scuffs']):                                             # knocks and scrapes
        x, y = rng.randrange(8, CW - 20), rng.choice((rng.randrange(LOWER_Y + 2, SKIRT_Y - 1),
                                                      rng.randrange(DADO_Y - 18, DADO_Y - 1)))
        for k in range(rng.randrange(2, 9)):
            p = get(x + k, y)
            put(x + k, y + (k // 4), shade(p, 1.22) if _lum(p) < 90 else _mul(p, 0.8, 0.79, 0.77))


def wear_ceiling(c, w, rng):
    for i in range(w['ceil_stain']):
        cx = rng.randrange(60, CW - 60)
        f = _blob(rng, cx, 5, rng.randrange(10, 20), 5)
        for y in range(0, 10):
            for x in range(cx - 30, cx + 30):
                if 0 <= x < CW and f(x, y) <= 1.0:
                    c.px[x, y] = mix(c.px[x, y], TAN, 0.4 if f(x, y) > 0.7 else 0.15)


def wear_floor(c, w, sp, rng):
    px = c.px
    runner_kind = G['floor'] == 'runner'
    if w['worn'] > 0:                                                        # the walked-on path
        for y in range(169, 184):
            k = 1.0 - abs(y - 176) / 8.0
            for x in range(CW):
                if rng.random() < w['worn'] * k * 0.5:
                    p = px[x, y]
                    px[x, y] = mix(p, (150, 132, 112, 255), 0.2) if runner_kind else _mul(p, 0.9, 0.88, 0.84)
    for _ in range(w['stains']):
        sx, sy = rng.randrange(10, CW - 10), rng.randrange(163, 190)
        f = _blob(rng, sx, sy, rng.randrange(4, 13), rng.randrange(1, 4))
        col = rng.choice([(0.72, 0.66, 0.58), (0.8, 0.78, 0.74), (0.62, 0.5, 0.46)])
        for y in range(sy - 6, sy + 6):
            for x in range(sx - 20, sx + 20):
                if 0 <= x < CW and FLOOR_Y + 2 <= y < CH and f(x, y) <= 1.0:
                    px[x, y] = _mul(px[x, y], *col)
    screed, glue = hexc('8e8a80'), hexc('6e6440')
    for i in range(w['torn']):                                               # runner / lino torn up
        x0 = rng.randrange(40, CW - 140)
        ww = rng.randrange(40, 90) + 30 * (w['torn'] >= 4)
        if runner_kind:                                                      # the runner, to the boards
            f = _blob(rng, x0 + ww // 2, 176, ww // 2, 11)
            boards = [hexc(b) for b in G['boards']]
            r = [160, 164, 169, 175, 182, 192]
            for y in range(166, 187):
                for x in range(x0 - 10, x0 + ww + 10):
                    if not (0 <= x < CW):
                        continue
                    d = f(x, y)
                    if d <= 1.0:
                        band = max(k for k in range(5) if r[k] <= y)
                        col = boards[band % 3]
                        if y == r[band + 1] - 1 or (x - (band * 29) % 64) % 64 == 0:
                            col = hexc('3a2418')
                        px[x, y] = shade(col, 0.9)
                    elif d <= 1.14:
                        px[x, y] = shade(px[x, y], 1.3) if (x + y) % 2 else shade(px[x, y], 0.7)   # fraying
        else:                                                                # lino, to the screed
            f = _blob(rng, x0 + ww // 2, rng.randrange(166, 180), ww // 2, rng.randrange(6, 11))
            for y in range(FLOOR_Y + 2, CH):
                for x in range(x0 - 10, x0 + ww + 10):
                    if not (0 <= x < CW):
                        continue
                    d = f(x, y)
                    if d <= 1.0:
                        px[x, y] = glue if (x * 7 + y * 3) % 23 == 0 else (screed if (x + y) % 5 else shade(screed, 0.92))
                    elif d <= 1.12:
                        px[x, y] = shade(px[x, y], 1.2) if y < 176 else shade(px[x, y], 0.6)
    for i in range(w['tape']):                                               # gaffer tape over a split
        x0 = rng.randrange(40, CW - 60)
        y0 = rng.randrange(168, 182)
        for k in range(rng.randrange(18, 36)):
            for t in range(3):
                x, y = x0 + k, y0 + t + k // 12
                if 0 <= x < CW and y < CH:
                    px[x, y] = hexc('a8aaa6') if t else hexc('c8cac6')


def flat_box(c, x0, sp, rng):
    """A flattened cardboard box stood against the wall: two panels either side of a scored fold, the flaps top and bottom slit from each other, the corrugations showing along its cut edge,
    a strip of brown tape hanging off it, this-way-up arrows, its foot gone dark with damp - and the shade it throws on the wall behind."""
    w = rng.randrange(20, 28)
    y0, y1 = 124, FLOOR_Y + 3
    card, ink = hexc('a8845a'), hexc('5c422a')
    fold = int(w * 0.62)
    c.shadow(x0 + w // 2, y1, w // 2 + 2, 2, alpha=90)

    def at(y):
        return x0 + int(round(5.0 * (y1 - y) / (y1 - y0)))                    # it has slid a little to one side
    for y in range(y0 + 2, y1 + 1):                                          # the shade on the wall: wider toward the foot, which stands out from it
        k = 2 + int(round(3.0 * (y - y0) / (y1 - y0)))
        for x in range(at(y) + w + 2, at(y) + w + 2 + k):
            if y < FLOOR_Y:
                c.put(x, y, (0, 0, 0, 62))
    for y in range(y0, y1 + 1):
        a, f = at(y), (y - y0) / float(y1 - y0)
        damp = max(0.0, (f - 0.84) / 0.16)
        for x in range(w + 1):
            main = x < fold
            k = (1.10 if main else 0.95) - 0.16 * f - 0.24 * damp
            if x % 4 == 2:
                k -= 0.035                                                   # the flutes under the paper
            c.put(a + x, y, shade(card, k))
        c.put(a, y, shade(card, 1.26 - 0.2 * f))
        c.put(a + fold, y, shade(card, 0.70)); c.put(a + fold + 1, y, shade(card, 1.12 - 0.16 * f))                          # the fold: a crease and its lit far side
        c.put(a + w + 1, y, shade(card, 0.86 if y % 2 else 0.52))            # the cut edge: paper, gap, paper
    for (ya, away) in ((y0 + 7, -1), (y1 - 8, 1)):                           # the scores the flaps turn on, and the slits between the flaps
        a = at(ya)
        c.hline(a + 1, a + w, ya, shade(card, 0.76)); c.hline(a + 1, a + w, ya + 1, shade(card, 1.08))
        for n in range(1, 7):
            y = ya + away * n
            c.put(at(y) + fold, y, shade(card, 0.36)); c.put(at(y) + fold + 1, y, shade(card, 0.56))
    a = at(y0)
    c.hline(a, a + w, y0, shade(card, 1.30))
    for k in range(3):                                                       # one top flap leans out at its corner: a lit lip, its shade under it
        c.hline(a + 2, a + fold - 3 - k, y0 + 1 + k, shade(card, 1.22 - 0.05 * k))
    c.hline(at(y0 + 4) + 2, at(y0 + 4) + fold - 6, y0 + 4, shade(card, 0.66))
    xa, ya = at(y0 + 16) + (fold - 5) // 2, y0 + 12                           # this way up: one broad arrow over a line
    for (n, half) in ((0, 0), (1, 1), (2, 2)):
        c.hline(xa + 2 - half, xa + 2 + half, ya + n, ink)
    c.vline(xa + 2, ya + 3, ya + 7, ink); c.hline(xa - 1, xa + 5, ya + 9, ink)
    tape = hexc('bd9a62')
    for y in range(y1 - 14, y1 - 2):                                         # the brown tape that held its bottom shut, still stuck across the score, its top end peeling
        xa = at(y) + fold - 6
        for (n, k) in ((0, 1.16), (1, 1.02), (2, 0.90)):
            c.put(xa + n, y, shade(tape, k - 0.012 * (y - y1 + 14)))
        c.put(xa + 3, y, (0, 0, 0, 80 if y < y1 - 11 else 34))
    xa = at(y1 - 15) + fold - 6
    c.hline(xa + 1, xa + 3, y1 - 15, shade(tape, 1.3)); c.put(xa + 4, y1 - 15, (0, 0, 0, 80))
    sp.take(x0, y0, x0 + w + 6, y1)


def props(c, w, sp, rng, zones):
    # (round 24b: no bin bags baked in at random along the wall — rubbish is put out BESIDE A DOOR, by the
    # per-floor decals, scripts/corridor_decals.gd; `bags` in WEAR / RUN_EXTRA is no longer drawn)
    for _ in range(w['boxes']):
        at = sp.find(rng, 34, 36, 122, 124, pad=3, zones=zones)
        if at:
            flat_box(c, at[0], sp, rng)
    for _ in range(w['debris']):                                            # grit along the wall
        x = rng.randrange(8, CW - 8)
        y = FLOOR_Y + 2 + rng.randrange(0, 4)
        c.rect(x, y, x + rng.randrange(0, 2), y, rng.choice([hexc('d2c2a6'), hexc('8a8478'), hexc('5a544a')]))


def corridor(section, variant, level, run, seed):
    """One section corridor at a wear level (depth) and run (time), as an Image."""
    set_geom(section)
    P = SECTION[section]['variants'][variant]
    fn = SECTION[section]['fn']
    c = Canvas(w=CW, h=CH, seed=seed)
    occ = []
    fn(c, P, occ)
    doormats(c, P.get('mats', ()), min(4, level + run - 1))
    sp = Spots(occ + [EXIT_SIGN] + [(d + 32, 85, d + 38, 92) for d in DOORS] + SIGNS)
    w = WEAR[level]
    rng = random.Random(seed)
    # the rot gathers in a few stretches (a leak, a flat that went bad) rather than evenly
    zones = [rng.randrange(170, CW - 170) for _ in range(1 + level // 2)] if level >= 2 else None
    age_paint(c, w)
    wear_ceiling(c, w, rng)
    wear_walls(c, w, sp, rng, zones)
    wear_floor(c, w, sp, rng)
    props(c, w, sp, rng, zones)
    if run > 1:                                                      # the time skip, on top
        rr = random.Random(seed * 7 + run * 1009)
        zones = zones or [rr.randrange(170, CW - 170) for _ in range(1 + run // 2)]
        for r in range(2, run + 1):                                  # run 3 carries run 2's damage
            x = RUN_EXTRA[r]
            rr = random.Random(seed * 7 + r * 1009)
            age_paint(c, dict(x, yellow=0.0))
            wear_walls(c, x, sp, rr, zones)
            wear_floor(c, x, sp, rr)
            props(c, x, sp, rr, zones)
    LAST_TAKEN[:] = sp.taken
    return c.img


# --- FIRE: soot + char overlays, one per burnt stretch of the corridor --------------------------
# Zones are in local x; building_floors picks one from WorldState.fire_scar_zone (which thirds have
# burned). Drawn ABOVE the doors (soot climbs door frames too), below the stairs and everything
# spawned at runtime. Alpha-blended (not multiply) so the lighting treats it like the wall.
FIRE_ZONES = {'l': (0, 400), 'm': (350, 770), 'r': (720, 1120), 'lm': (0, 770),
              'mr': (350, 1120), 'all': (0, 1120)}


def _vnoise(seed):
    """Smooth value noise (0..1) for blotchy soot."""
    rng = random.Random(seed)
    grid = {}

    def g(ix, iy):
        if (ix, iy) not in grid:
            grid[(ix, iy)] = rng.random()
        return grid[(ix, iy)]

    def n(x, y, s):
        fx, fy = x / s, y / s
        ix, iy = int(math.floor(fx)), int(math.floor(fy))
        tx, ty = fx - ix, fy - iy
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        a = g(ix, iy) + (g(ix + 1, iy) - g(ix, iy)) * tx
        b = g(ix, iy + 1) + (g(ix + 1, iy + 1) - g(ix, iy + 1)) * tx
        return a + (b - a) * ty
    return lambda x, y: 0.6 * n(x, y, 23.0) + 0.3 * n(x, y, 9.0) + 0.1 * n(x, y, 4.0)


def fire_overlay(zone, seed):
    """Soot and char where the corridor burned: the smoke banked under the ceiling and left a
    black band that fades down the wall, blotchy staining, charred patches low on the wall where
    it burned hottest, soot over the door heads, the paper burnt through to the plaster in places,
    a charred runner and ash along the skirting. No shapes — everything is noise-driven."""
    from PIL import Image
    a, b = FIRE_ZONES[zone]
    img = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(seed)
    big = _vnoise(seed)
    fine = _vnoise(seed + 1)
    feather = 80

    def edge(x, y):                                         # 0 outside .. 1 well inside the zone
        k = 1.0
        wob = 50 * (big(5.0, y * 1.2) - 0.5)
        if a > 0:
            k = min(k, (x - a - wob) / feather)
        if b < CW:
            k = min(k, (b - x + wob) / feather)
        return max(0.0, min(1.0, k))
    # where it burned hottest: charred patches low on the wall + char on the floor below
    hot = []
    x = a + rng.randrange(30, 80)
    while x < b - 30:
        hot.append((x, rng.randrange(18, 34), rng.randrange(22, 40)))
        x += rng.randrange(90, 190)
    heads = [d for d in DOORS if a + 20 < d < b - 20]
    blobs = [(_blob(rng, hx, 138, rx, ry), hx, rx, ry) for (hx, rx, ry) in hot]
    soot = (28, 23, 20)
    for y in range(CH):
        for x in range(CW):
            e = edge(x, y)
            if e <= 0.0:
                continue
            n, f = big(x, y), fine(x * 1.7, y * 1.7)
            if y < WALL_TOP:
                s = 0.84 + 0.1 * n                               # the ceiling: blackest
            elif y < FLOOR_Y:
                # the smoke layer: dense under the ceiling, a soft wavering lower edge
                line = 40 + 34 * big(x * 0.35, 3.0)
                d = y - line
                s = 0.72 - 0.22 * (y - WALL_TOP) / max(1.0, line - WALL_TOP) if d < 0 else 0.5 * math.exp(-d / 18.0)
                s = max(s, 0.06)
                for d0 in heads:                                 # soot rolled out over the door head
                    dx, dy = (x - d0) / 40.0, (y - (DOOR_TOP - 4)) / 30.0
                    g = math.exp(-(dx * dx + dy * dy) * 1.6)
                    if y > DOOR_TOP and abs(x - d0) < 29:        # the door face: scorched from the top
                        g = max(g, 0.55 * math.exp(-(y - DOOR_TOP) / 26.0))
                    s = max(s, 0.62 * g)
                for (fb, hx, rx, ry) in blobs:                   # a smoky scorch rising off the floor
                    t = (FLOOR_Y - y) / float(ry * 2.4)          # 0 at the skirting .. 1 at its top
                    if 0.0 <= t < 1.0:
                        cxw = hx + 14 * (big(hx * 0.3, y * 0.9) - 0.5) * (1 + 2 * t)   # wanders
                        half = rx * (1.0 - 0.45 * t) * (0.8 + 0.4 * f)
                        dx = abs(x - cxw)
                        if dx < half + 12:
                            soft = max(0.0, min(1.0, (half + 12 - dx) / 16.0))
                            s = max(s, 0.8 * soft * math.exp(-t * 2.4))
            else:
                s = 0.22 + 0.3 * n                               # the floor, grimed
            s *= (0.7 + 0.6 * n) * (0.85 + 0.3 * f) * e
            if RECESS[0][0] <= x <= RECESS[0][1] or RECESS[1][0] <= x <= RECESS[1][1]:
                s *= 0.55                                        # the stair shafts, less so
            s = min(0.92, s)
            if s > 0.03:
                px[x, y] = soot + (int(255 * s),)
    # the paper burnt through: ragged holes to the plaster with a scorched brown-black rim
    for _ in range(max(1, (b - a) // 170)):
        cx0 = rng.randrange(a + 30, b - 30)
        if any(abs(cx0 - d) < 34 for d in DOORS) or any(abs(cx0 - s_) < 22 for s_ in SPOTS):
            continue
        cy0 = rng.randrange(30, 80)
        # never under a sign / number plate (floor_signs.gd draws them over this overlay; a hole round
        # a plaque's edge reads as the plaque clipping into the wall)
        if any(cx0 + 26 >= x0 - 3 and cx0 - 26 <= x1 + 3 and cy0 + 26 >= y0 - 3 and cy0 - 26 <= y1 + 3
               for (x0, y0, x1, y1) in SIGNS):
            continue
        fb = _blob(rng, cx0, cy0, rng.randrange(7, 14), rng.randrange(8, 16))
        for y in range(cy0 - 26, cy0 + 26):
            for x in range(cx0 - 30, cx0 + 30):
                if not (0 <= x < CW and WALL_TOP < y < SKIRT_Y) or edge(x, y) < 0.5:
                    continue
                k = fb(x, y) + 0.3 * (fine(x * 2.0, y * 2.0) - 0.5)
                if k < 0.75:
                    px[x, y] = (176, 162, 138, 255) if (x + 2 * y) % 5 else (150, 138, 118, 255)
                elif k < 0.9:
                    px[x, y] = (92, 58, 34, 255)
                elif k < 1.05:
                    px[x, y] = (22, 16, 12, 255)
    # char on the floor below the hottest spots, in clumps; scorched brown at the edges
    for (hx, rx, ry) in hot:
        cx0 = hx + rng.randrange(-16, 17)
        fb = _blob(rng, cx0, 176, rng.randrange(34, 66), rng.randrange(9, 15))
        for y in range(FLOOR_Y + 1, CH):
            for x in range(max(0, cx0 - 100), min(CW, cx0 + 100)):
                if edge(x, y) < 0.5:
                    continue
                k = fb(x, y) + 0.4 * (fine(x * 1.6, y * 1.6) - 0.5)
                if k <= 0.85:
                    g = fine(x * 2.3, y * 2.3)
                    px[x, y] = (16, 12, 10, 255) if g < 0.62 else (46, 40, 36, 255) if g < 0.8 else (92, 86, 80, 255)
                elif k <= 1.1:
                    px[x, y] = (58, 34, 22, 180)
    # ash drifted along the skirting, blistered paint in the hot band
    for x in range(CW):
        e = edge(x, FLOOR_Y)
        if e <= 0.2:
            continue
        depth = int(1 + 3 * fine(x * 0.3, 3.0))
        for k in range(depth):
            if rng.random() < e * 0.9:
                px[x, FLOOR_Y + k] = (124, 118, 110, 255) if k < depth - 1 else (86, 80, 74, 255)
    for _ in range(int((b - a) / 5)):
        x, y = rng.randrange(a, b), rng.randrange(WALL_TOP + 30, 110)
        if edge(x, y) > 0.4 and not (y >= DOOR_TOP and any(abs(x - d) < 30 for d in DOORS)):
            px[x, y] = (150, 136, 118, 170)
            if y + 1 < CH:
                px[x, y + 1] = (18, 14, 12, 200)
    for _ in range(int((b - a) / 12)):                       # charred scraps along the wall base
        x = rng.randrange(max(4, a), min(CW - 6, b))
        if edge(x, FLOOR_Y) < 0.4:
            continue
        y = FLOOR_Y + 1 + rng.randrange(0, 5)
        col = rng.choice([(24, 20, 16, 255), (58, 50, 44, 255), (150, 142, 128, 255)])
        for dx in range(rng.randrange(1, 4)):
            px[x + dx, y] = col
    return img


# --- the endpoint floors -----------------------------------------------------------------------
# floor 30 (hallway — the upper look in a PALE cream damask so the tutorial's red wall hints read,
# only the LEFT stair, and no pictures: the tutorial's hints live between its doors) and the lobby
# (0 — only the RIGHT stair, its own older run overlay `ruin`).
HALLWAY = dict(HIGH['a'], wall='cdbf9c', motif='b9a882', mats=(1, 3))


LOOK = {1: '', 2: '_r2', 3: '_r3'}


def _draw(job):
    """One image, and what already stands in it (for main's pool)."""
    if job[0] == 'lobby':
        import lobby_wall
        return lobby_wall.build(job[1]), []
    LAYOUT.clear()
    LAYOUT.update({'recess': (0,), 'spots': []} if job[0] == 'hallway' else {'recess': (0, 1), 'spots': SPOTS})
    if job[0] == 'fire':
        return fire_overlay(job[1], job[2]), []
    return corridor(*job), list(LAST_TAKEN)


def main():
    from PIL import Image
    import lobby_wall
    out_dir = os.path.join(ROOT, 'assets', 'corridor')
    if '--lobby' in sys.argv:                              # the lobby alone (a few seconds; the rest is untouched)
        for run in (1, 2, 3):
            lobby_wall.build(run).save(os.path.join(out_dir, 'corridor_lobby%s.png' % ('' if run == 1 else '_r%d' % run)))
        print('wrote corridor_lobby')
        return
    prev_dir = os.path.join(ROOT, 'docs', 'art_reference', 'corridor')
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(prev_dir, exist_ok=True)
    made = {}
    keep = set()
    layout = {}

    def save(name, im):
        if not name.startswith('fire_'):
            holes = [(x, y) for y in range(CH) for x in range(CW) if im.getpixel((x, y))[3] != 255]
            if holes:
                sys.exit('%s: transparent pixels %s' % (name, holes[:5]))
        im.save(os.path.join(out_dir, '%s.png' % name))
        made[name] = im.copy()
        keep.add(name)
    SECTION['hallway'] = dict(SECTION['high'], variants={'h': HALLWAY})
    jobs = []                                              # (the image's name, the base image whose layout it adds to, what to draw)
    for si, section in enumerate(('high', 'mid', 'low')):
        for level in SECTION_LEVELS[section]:
            for vi, variant in enumerate(('a', 'b', 'c')):
                base = 'corridor_%s_w%d%s' % (section, level, variant)
                for run in (1, 2, 3):
                    jobs.append((base + LOOK[run], base, (section, variant, level, run, 200 + si * 100 + level * 10 + vi)))
    jobs += [('corridor_hallway' + LOOK[run], None, ('hallway', 'h', 0, run, 74)) for run in (1, 2, 3)]
    jobs += [('corridor_lobby' + LOOK[run], None, ('lobby', run)) for run in (1, 2, 3)]
    jobs += [('fire_%s' % zone, None, ('fire', zone, 900 + i)) for i, zone in enumerate(FIRE_ZONES)]
    for ((name, base, _args), (im, taken)) in zip(jobs, side_by_side(_draw, [j[2] for j in jobs])):
        save(name, im)
        if base:
            rects = layout.setdefault(base, [])
            for r in taken:                                # everything taken in ANY run's look
                r = [int(v) for v in r]
                if r not in rects:
                    rects.append(r)
    print('wrote', len(jobs), 'corridor images')
    import json
    with open(os.path.join(out_dir, 'corridor_layout.json'), 'w') as fh:     # for corridor_decals.gd
        json.dump({'note': 'tools/art/corridor.py: per base image, local rects [x0,y0,x1,y1] already '
                           'holding a fixture, picture, prop or damage in any run look',
                   'taken': layout}, fh, separators=(',', ':'))
    for f in os.listdir(out_dir):                          # old looks this script no longer makes
        if f.endswith('.png') and f[:-4] not in keep:
            os.remove(os.path.join(out_dir, f))
            if os.path.exists(os.path.join(out_dir, f + '.import')):
                os.remove(os.path.join(out_dir, f + '.import'))

    def sheet(names, out, under=None):
        im = Image.new('RGBA', (CW, (CH + 4) * len(names)), (0, 0, 0, 255))
        for i, n in enumerate(names):
            if n.startswith('fire_'):
                base = made[under].copy()
                base.alpha_composite(made[n])
                im.paste(base, (0, (CH + 4) * i))
            else:
                im.paste(made[n], (0, (CH + 4) * i))
        im.save(os.path.join(prev_dir, out))
    for f in os.listdir(prev_dir):                         # previews: rebuilt from scratch
        if (f.endswith('.png') or f.endswith('.png.import')) and not f.startswith('corridor_decals'):
            os.remove(os.path.join(prev_dir, f))
    sheet(['corridor_high_w0a', 'corridor_high_w1a', 'corridor_mid_w1a', 'corridor_mid_w2a',
           'corridor_mid_w3a', 'corridor_low_w3a', 'corridor_low_w4a'], 'corridor_descent.png')
    for s in ('high', 'mid', 'low'):
        lv = SECTION_LEVELS[s][0]
        sheet(['corridor_%s_w%d%s' % (s, lv, v) for v in 'abc'], 'corridor_%s_variants.png' % s)
    sheet(['corridor_mid_w2b', 'corridor_mid_w2b_r2', 'corridor_mid_w2b_r3'], 'corridor_time.png')
    sheet(['fire_%s' % z for z in FIRE_ZONES], 'corridor_fire.png', under='corridor_high_w1a')
    sheet(['corridor_hallway', 'corridor_hallway_r3', 'corridor_lobby'], 'corridor_endpoints.png')


if __name__ == '__main__':
    main()

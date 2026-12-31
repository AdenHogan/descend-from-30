"""THE BEDROOM PIECES — every piece of furniture and object a bedroom can hold, each its own asset (owner round 47; the system is tools/art/furnlib.py).

The five old bedroom variants (tools/art/bedroom.py + bedroom_variants.py) were five baked pictures. Their pieces live here now, separately, with the logic of where they belong:
styles `adult` (A: the faded blue-papered main bedroom), `teen` (B: posters, a desk with an old computer), `sick` (C: the sick room — an iron bedstead, a drip stand, a wheelchair),
`bedsit` (D: a young renter's room — a mattress on the floor, crates for a bedside, a clothes rail, a rucksack, moving boxes), `kid` (E: the child's room — a dolls' house, a rocking horse, a toy chest). A piece lists the
styles it suits, so the planner never puts a drip stand in the child's room or a dolls' house in the bedsit; a piece lists the ROOMS it suits, so a bed can never turn up in a kitchen.

Each piece is `draw(c, ox, oy, p)`: its FRONT-LEFT corner at x = ox, the last row of its front face (its feet) at y = oy, `p` the variant's parameters (colourway…) plus p['open'] (0..1,
an opening piece drawn that far open). Set-back pieces ('wall' plane, depth > 0) are drawn FLAT and brought forward + leaned toward the module's middle by the kit (pixlib.setback).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import furn as F
from furnlib import piece
from pixlib import hexc


# --- palettes shared by the adult room's pieces (from bedroom.py) --------------------------------------------------------------


def _legacy(c, fn, dx, dy=0):
    """Run a legacy absolute-coordinate draw function shifted by (dx, dy) onto this canvas."""
    F.moved(c, fn, dx, dy)


# ================================================================================================================================ ADULT (A)
# --- things that stand ON a surface (slots) ------------------------------------------------------------------------------------------------------
# --- the floor -----------------------------------------------------------------------------------------------------------------------------------
CLOTH = [hexc('8a4a42'), hexc('4e5d70'), hexc('c1b69c'), hexc('5f6b4e'), hexc('7d6a8a'), hexc('2e2e33')]


# --- on the walls ---------------------------------------------------------------------------------------------------------------------------------
# --- the ceiling ----------------------------------------------------------------------------------------------------------------------------------
# --- the rug --------------------------------------------------------------------------------------------------------------------------------------
# ================================================================================================================================ ADULT, more pieces




# --- a chair to sit in ---------------------------------------------------------------------------------------------------------------------------------


# --- small things ---------------------------------------------------------------------------------------------------------------------------------
# --- on the floor ---------------------------------------------------------------------------------------------------------------------------------
# --- on the wall ----------------------------------------------------------------------------------------------------------------------------------
# --- more pictures --------------------------------------------------------------------------------------------------------------------------------
def _landscape_variants():
    import wall_art3d
    v = {}
    frames = [hexc('6b4a2c'), hexc('b09456'), hexc('3a2a22'), hexc('d8d0c0'), hexc('8a6a3a')]
    for i, k in enumerate(wall_art3d.HILLS):
        v['hills_' + k] = {'water': None, 'boat': False, 'fr': frames[i % len(frames)], 'pal': k, 'seed': 1 + i}
    for i, k in enumerate(wall_art3d.SEAS):
        v['sea_' + k] = {'water': hexc('5a7a9a'), 'boat': True, 'fr': frames[(i + 1) % len(frames)], 'pal': k, 'seed': 3}
    return v


@piece('picture_landscape', 24, 24, 'decor', rooms={'bedroom': 5, 'living_room': 6, 'dining_room': 5, 'study': 3, 'kitchen': 2}, styles={'adult': 5, 'sick': 2, 'kid': 1}, tags=('picture',),
       variants=_landscape_variants(), wall_y=(22, 38),
       note='a painted landscape in a frame: hills in green, autumn, dusk, snow or meadow, or the sea with a sailing boat whose water, sky, sail and hull come in six colourways - the boat is kept inside the picture')
def picture_landscape(c, ox, oy, p):
    import wall_art3d
    wall_art3d.picture_landscape(c, ox, oy, p)


def _portrait_variants():
    import portrait_gallery as PG
    return {'p%02d' % s['i']: {'i': s['i']} for s in PG.SPECS}


@piece('picture_portrait', 26, 32, 'decor', rooms={'bedroom': 5, 'living_room': 6, 'dining_room': 5, 'study': 5}, styles={'adult': 4, 'sick': 3}, tags=('picture',),
       variants=_portrait_variants(), wall_y=(20, 34),
       note='a framed portrait of someone - one of a gallery of 36 sitters (men, women, children, the old; oil portraits, studio and school photographs) so no two flats hang the same faces')
def picture_portrait(c, ox, oy, p):
    import portrait_gallery as PG
    import wallart as W
    spec = PG.SPECS[int(p['i'])]
    r = W.frame(c, ox, oy + 1, ox + 25, oy + 31, PG.frame_kind(spec), mat=PG.mat_for(spec), thick=1, hang='wire', lip=True, matw=1)
    PG.paint(c, r[0], r[1], r[2], r[3], spec)
    W.glint(c, r, 36)


@piece('calendar_wall', 25, 36, 'decor', rooms={'bedroom': 3, 'kitchen': 7, 'study': 4, 'living_room': 2}, styles={'adult': 3, 'teen': 1, 'bedsit': 2, 'sick': 1}, tags=('notice',), limit=1,
       wall_y=(28, 44), note='a wall calendar: the days crossed off in red up to the 12th — and then nothing')
def calendar_wall(c, ox, oy, p):
    F.calendar(c, ox, oy + 3, month='MAY', crossed=12, ringed=19)

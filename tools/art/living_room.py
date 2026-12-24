"""Living room module mockup — 320 x 144 native pixel art.

Run:  python3 tools/art/living_room.py
Out:  assets/rooms/living_room.png  (+ docs/art_reference/modules/living_room_x4.png preview)

Layout follows the module's scavenge anchors (scenes/Room_Modules/living_room.tscn) so each glowing
node sits ON its piece of furniture, keeps both runtime window slots clear, and puts every base on
the floor in front of the wall/floor seam. Flat/neutral lighting — the engine lights the room.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
import pixlib as PX
import props3d
from pixlib import persp, flat_piece
from pixlib import Canvas, hexc, shade, SEAM_Y, W, H, finish_module

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))

# --- palette (muted, lived-in, slightly tired) --------------------------------
WALL = hexc('6b775e')          # faded sage wallpaper
WALL_STRIPE = hexc('636f57')
WALL_MOTIF = hexc('76836a')
WALL_TOP = hexc('5d684f')      # nicotine/soot darkening near the ceiling
CROWN = hexc('4a5242')
CROWN_HI = hexc('5f6a55')
RAIL = hexc('7a5a3e')
RAIL_HI = hexc('8f6c4c')
RAIL_LO = hexc('4d3726')
WAINS = hexc('5c4230')
WAINS_LINE = hexc('47321f')
WAINS_HI = hexc('6a4c37')
SKIRT = hexc('3f2c1e')
SKIRT_HI = hexc('58402e')
SEAM = hexc('2c1f17')
PLANK = [hexc('6f4b31'), hexc('775139'), hexc('6a472f'), hexc('73503a')]
PLANK_SEAM = hexc('4a321f')
PLANK_HI = hexc('82603f')
OUT = hexc('2a1c14')           # general dark outline (never pure black)

RUG = hexc('6c302c')
RUG_DK = hexc('4f2320')
RUG_PAT = hexc('87493a')
RUG_BORDER = hexc('9c7b4c')
RUG_FRINGE = hexc('c4b595')


STUFF = hexc('d8cfbb')






FRAME = hexc('6b4a2c')
FRAME_DK = hexc('3b2718')

CLOCK_FACE = hexc('d6cdb6')


def wall(c):
    # wallpaper field
    c.rect(0, 0, W - 1, 71, WALL)
    for x in range(0, W, 16):                      # soft vertical stripes
        c.rect(x + 7, 6, x + 8, 71, WALL_STRIPE)
    for y in range(12, 70, 12):                    # tiny diamond motif, staggered
        off = 0 if (y // 12) % 2 == 0 else 8
        for x in range(off + 3, W, 16):
            c.put(x, y, WALL_MOTIF)
            c.put(x - 1, y + 1, WALL_MOTIF)
            c.put(x + 1, y + 1, WALL_MOTIF)
            c.put(x, y + 2, WALL_MOTIF)
    # age: darker toward the ceiling (dithered, not a gradient)
    c.rect(0, 6, W - 1, 9, WALL_TOP)
    c.dither(0, 10, W - 1, 15, WALL_TOP, 0.5)
    # crown moulding
    c.rect(0, 0, W - 1, 4, CROWN)
    c.hline(0, W - 1, 4, CROWN_HI)
    c.hline(0, W - 1, 5, shade(CROWN, 0.8))
    # chair rail + wainscot
    c.rect(0, 70, W - 1, 72, RAIL)
    c.hline(0, W - 1, 70, RAIL_HI)
    c.hline(0, W - 1, 73, RAIL_LO)
    c.rect(0, 74, W - 1, 93, WAINS)
    for x0 in range(4, W, 40):                     # raised panels
        c.box(x0, 77, x0 + 33, 90, WAINS, WAINS_LINE)
        c.hline(x0 + 1, x0 + 32, 78, WAINS_HI)
        c.vline(x0 + 1, 78, 89, WAINS_HI)
    # skirting + seam
    c.rect(0, 94, W - 1, 99, SKIRT)
    c.hline(0, W - 1, 94, SKIRT_HI)
    c.hline(0, W - 1, SEAM_Y, SEAM)


@persp
def floor(c):
    # planks, rows getting taller toward the viewer (a gentle perspective)
    rows = [101, 104, 108, 113, 119, 126, 134, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        col = PLANK[r % len(PLANK)]
        c.rect(0, y0, W - 1, y1, col)
        c.hline(0, W - 1, y0, PLANK_HI if r > 0 else shade(col, 0.85))
        c.hline(0, W - 1, y1, PLANK_SEAM)
        # staggered butt joints, one plank end per 32px per row (the floor repeats every 32px so
        # it tiles on seamlessly past the module edge at a doorway)
        x = (r * 13) % 32
        while x < W:
            c.vline(x, y0 + 1, y1, PLANK_SEAM)
            x += 32
        # a little grain, also on the 32px cycle
        for k in range(4):
            gx0 = (r * 7 + k * 9) % 32
            gy = y0 + 1 + (r + k) % max(1, y1 - y0 - 1)
            ln = 3 + (r + k) % 5
            for gx in range(gx0 - 32, W, 32):
                c.hline(max(gx, 0), min(gx + ln, W - 1), gy, shade(col, 0.9))


def rug(c):
    top, bot = 113, 138
    pts = [(84, top), (252, top), (266, bot), (70, bot)]
    c.poly(pts, RUG_BORDER)
    inner = [(88, top + 2), (248, top + 2), (261, bot - 2), (75, bot - 2)]
    c.poly(inner, RUG)
    field = [(93, top + 5), (243, top + 5), (254, bot - 5), (82, bot - 5)]
    c.poly(field, RUG_DK)
    c.poly([(97, top + 7), (239, top + 7), (249, bot - 7), (87, bot - 7)], RUG)
    # medallions
    for cx in (118, 168, 218):
        cy = 125
        for d in range(0, 5):
            c.hline(cx - d, cx + d, cy - 4 + d, RUG_PAT)
            c.hline(cx - d, cx + d, cy + 4 - d, RUG_PAT)
        c.put(cx, cy, RUG_BORDER)
    # fringe along the front edge
    for x in range(71, 266, 2):
        c.vline(x, bot + 1, bot + 2, RUG_FRINGE)
    # a worn, stained patch
    import furn as F
    F.floor_stain(c, 144, 126, 13, 3.4, shade(RUG, 0.70), seed=6)


def picture(c):
    x0, y0, x1, y1 = 104, 26, 154, 54
    c.box(x0, y0, x1, y1, FRAME, FRAME_DK)
    c.box(x0 + 2, y0 + 2, x1 - 2, y1 - 2, FRAME_DK)
    import wall_art3d                                          # the painting is the furniture library's own landscape (one drawing per thing), in this frame
    wall_art3d.landscape(c, x0 + 3, y0 + 3, x1 - 3, y1 - 3, seed=4)
    props3d.glass_crack(c, [(x0 + 3, y1 - 14), (x0 + 8, y1 - 11), (x0 + 11, y1 - 7), (x0 + 17, y1 - 3)], (30, 44, 34, 130), (226, 236, 230, 190), branch=(1, x0 + 14, y1 - 14), thin=(226, 236, 230, 130))     # its glass cracked at a corner
    # the wire it hangs from
    c.line(x0 + 10, y0, 129, 18, FRAME_DK)
    c.line(x1 - 10, y0, 129, 18, FRAME_DK)
    c.put(129, 17, OUT)


def clock(c):
    import furn_embed as FE
    FE.lay(c, 'clock_wall', 'brass', 181, 29, floor=False)          # the furniture library's own wall clock (one drawing per thing)


def decay(c):
    # damp come through the ceiling in the corner
    import furn as F
    F.ceiling_damp(c, 222, 268, 13, hexc('5e5838'), seed=66)
    # the floor darkens right at the wall (contact shade under the skirting — ambient, not a light)
    c.dither(0, 101, W - 1, 102, hexc('2c1f17', 90), 0.5)


def shifted(c, fn, dy, dx=0):
    """Draw `fn` on its own transparent layer and composite it moved by (dx, dy) — dy negative =
    back, away from the player's walking line at feet 129; dx keeps pieces clear of window boxes."""
    from PIL import Image
    lyr = Canvas(bg=(0, 0, 0, 0), seed=11)
    from pixlib import push_light_offset, pop_light_offset
    push_light_offset(dx, dy)
    try:
        fn(lyr)
    finally:
        pop_light_offset()
    moved = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    moved.paste(lyr.img, (dx, dy), lyr.img)
    c.img.alpha_composite(moved)
    c.px = c.img.load()


def build(c=None):
    c = c or Canvas(seed=7)
    wall(c)
    decay(c)
    picture(c)
    clock(c)
    floor(c)
    with flat_piece(c):                                   # the rug lies flat (tools/art/nest.py)
        shifted(c, rug, -8, 8)
    from pixlib import setback
    # 3px left of where it stood flat: its side panel now reaches toward the room, clear of window L
    # the furniture library's own pieces (one drawing per thing, round 59): the dark bookcase, a photo and a dead plant stood on its top once it leans
    import furn_embed as FE
    import props3d as PR
    FE.lay(c, 'bookcase_low', 'dark', 47, 105)
    FE.lay(c, 'photo_small', 'wood_sky', 50, 53, floor=False)
    FE.lay(c, 'plant_desk', 'dead', 63, 53, floor=False)
    # EVEN SPACING (owner round 13b — "good even spacing across the modules is essential for our
    # scavenge nodes"): bookshelf | sofa | coffee table | armchair turned back to the sofa | drawers,
    # one piece every ~55px, nodes spread the whole width (no lamp / plant crowding the right end).
    FE.lay(c, 'sofa', 'gold', 85, 116)
    # a slashed cushion, its stuffing spilling
    PR.slash(c, 131, 96, hexc('c2a04a'), stuff=STUFF)
    # a wooden coffee table: a mug, an ashtray with a cigarette still going (its smoke is live), a couple of magazines
    FE.lay(c, 'coffee_table', 'wood', 178, 118)
    PX.part(c, 'anchor_centre_coffeetable', lambda l: PR.mug(l, 189, 99, 2.6, 6, CLOCK_FACE))
    FE.lay(c, 'ashtray_pack', 'glass', 194, 99, floor=False)
    FE.lay(c, 'magazines', 'a', 208, 99, floor=False)
    import chair3d as C3                  # an oxblood club chair across the table, turned to the sofa
    C3.armchair(c, 252, 118, 40, {'fab': hexc('7a302b'), 'fab_lt': hexc('8e3a33'), 'wood': hexc('3a2618')},
                style='club', plan={2: 'blood', 3: 'tipped'}, key='living_a')
    import furn as F
    F.pendant(c, 164, 22, 'rose')          # a pendant over the sofa and table (clear of the picture + clock)
    return c


def bare(c):
    wall(c)
    decay(c)


ANCHORS = [('anchor_left_bookshelf_upper', 56, 58, 'bp'), ('anchor_left_bookshelf_lower', 69, 86, 'bp'),
           ('anchor_centre_sofaleft', 110, 103, ''), ('anchor_centre_sofaright', 145, 101, ''),
           ('anchor_centre_coffeetable', 202, 98, ''), ('anchor_living_armchair', 252, 104, '')]


if __name__ == '__main__':
    import chair3d
    finish_module('living_room', 'living_room', 7, bare, floor, build, ANCHORS,
                  per_run=lambda r: setattr(chair3d, 'RUN', r), window='R')

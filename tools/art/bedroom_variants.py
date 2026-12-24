"""Bedroom VARIANTS b-d (variant a is tools/art/bedroom.py). Same rules via pixlib.finish_module.

Run:  python3 tools/art/bedroom_variants.py [b c d]

  b  teenager's room — posters, a desk with an old computer, a single bed on the RIGHT with a
     starry duvet, a beanbag out in the room, a clothes pile.
  c  sick room — an iron bedstead in the middle with a drip stand, a wheelchair and a medicine
     trolley out in the room, a mirrored wardrobe, a cabinet of pill bottles.
  d  bedsit — a mattress on the floor with a sleeping bag, a freestanding clothes rail, a
     backpack, crates with books on, moving boxes; bare stained plaster, a gig poster and a rent note.
"""
import pixlib as PX
import os
import random
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import persp
from pixlib import hexc, shade, finish_module
import furn as F
import propkit as K

BLOOD = hexc('4a1d1b', 150)


# ============================================================================================
# B — teenager's room
# ============================================================================================
B_WALL = hexc('5e7f86')


def b_wall(c):
    F.wall_plain(c, B_WALL, hexc('4a656b'), hexc('d8d2c2'), texture=hexc('587880'))


def b_decor(c):
    # posters (owner round 38: "posters with generic words like SPACE… just image posters with better visuals and
    # poster / picture-frame borders") — pictures, no title words, each in its own paper margin held up with pins,
    # a roller map on its rods, and a pinned school timetable where the EXAM sticky was
    F.poster_game(c, 52, 14, 82, 38)                       # (240 px module, docs/MODULE_WIDTH.md: the posters hang between the desk and the R window box, x 204)
    F.poster_gig(c, 92, 18, 122, 48)
    F.poster_film(c, 128, 22, 154, 58, torn=True)
    F.poster_map(c, 160, 26, 196, 50)
    import wallart
    wallart.draw_timetable(c, 170, 54)


@persp
def b_floor(c):
    # round 47h: the teen's room was blue on blue on blue (teal wall, blue-violet carpet, navy duvet — 53 % of its colour in one hue family); a warm taupe carpet is the wall's complement and lets the
    # navy duvet and the pine desk read
    F.floor_carpet(c, hexc('6e5e56'), hexc('7e6e64'), hexc('5c4c46'), worn=hexc('86766c'))


def _b_desk(c):
    # the desk against the wall (x < 50), SYMMETRIC (owner round 14: the monitor sat over a one-sided
    # pedestal and "goes over the right side… no symmetry"): a pedestal of drawers at each end, the
    # CRT centred on the top, the keyboard centred under it, two cans at the end
    x0, x1, cx = 9, 51, 30
    c.shadow(cx, 100, 22, 2, 100)
    c.rect(x0, 72, x1, 74, F.PINE[1])
    c.hline(x0, x1, 72, F.PINE[3])
    for (p0, p1) in ((x0 + 2, x0 + 12), (x1 - 12, x1 - 2)):
        c.box(p0, 75, p1, 99, F.PINE[0], F.PINE[3])
        for (d0, d1) in ((77, 84), (86, 93)):
            c.box(p0 + 2, d0, p1 - 2, d1, F.PINE[0], F.PINE[2])
            c.put((p0 + p1) // 2, (d0 + d1) // 2, F.BRASS)
        if p0 < cx:
            PX.opens('anchor_bedroom_desk_drawer', p0 + 2, 77, p1 - 2, 84)
    c.rect(x0 + 13, 75, x1 - 13, 77, F.PINE[2])                                            # the modesty rail


def b_furniture(c):
    from pixlib import setback
    shift = setback(c, lambda l: F.moved(l, _b_desk, 37, 0), depth=8, top=72, x_range=(46, 88), rake=1.0)
    F.crt_on_top(c, shift, 67, 72, opens='anchor_bedroom_desk')
    # the desk chair rolled back from the desk and swivelled toward the room (3D, like the study's) —
    # clear of the desk's back-plane spot, upright or knocked over (owner round 13b)
    import chair3d as C3
    C3.office_chair_at(c, 100, 118, -40, {'fab': hexc('2e2e34'), 'metal': hexc('3a3a3d')},
                       plan={3: 'down'}, key='bedroom_b_chair', outline=hexc('111114'))
    def _beanbag(c):
        # a lounger bean bag against the wall under the posters (tools/art/beanbag3d.py: back rest, seat with its dip, gore seams, stitched hem)
        import beanbag3d
        beanbag3d.draw(c, 128, 121, hexc('a8522c'), 34, 22, -3, 3)
        for (gx, gy, tone) in ((0, 0, '4a4a50'), (1, 0, '5e5e66'), (2, 0, '4a4a50'), (3, 0, '4a4a50'), (4, 0, '5e5e66'), (5, 0, '4a4a50'),         # a games controller on the seat: two grips,
                               (-1, 1, '3a3a40'), (0, 1, '4a4a50'), (1, 1, '2a2a2e'), (2, 1, '4a4a50'), (3, 1, '4a4a50'), (4, 1, 'c0453a'), (5, 1, '4a4a50'), (6, 1, '2e2e33'),      # a stick, a red button
                               (-1, 2, '2e2e33'), (0, 2, '2e2e33'), (5, 2, '2e2e33'), (6, 2, '232327')):
            c.put(133 + gx, 108 + gy, hexc(tone))
    F.moved(c, _beanbag, 8, -19)
    # the single bed on the RIGHT: headboard at the right end (kept clear of the crate's back-plane
    # spot in the corner)
    x0, x1 = 156, 242
    import bedding as BD                                                                    # dressed like the library's pine bed (round 59): the starry cover, its creases, the sheet turned down
    import furn_beds as FB
    import furn_embed as FE
    import props3d as PR
    F.persp_bed(c, x0, x1, 114, head='right', head_top=70, foot_top=84, board=(F.PINE[0], F.PINE[1], F.PINE[3]),
                bedding=BD.dress(dict(FB.TEEN_COVERS['stars'], seed=17)))
    PX.swap(c, 'anchor_floor_underbed', lambda l, t: PR.under_bed_box(l, 206, 224, 114, hexc('c8bfa9'), reach=4, label=hexc('a8322c'), lid=hexc('ded6c2'), opened=t))         # a shoebox half out from under it
    FE.lay(c, 'clothes_pile', 'green_grey', 166, 120)                                       # clothes and trainers dropped in front of the bed
    # a crate as a bedside table in the corner: a lava lamp (its wax is live: module_anim `lava`), an alarm clock - the library's own, stood on its top
    FE.lay(c, 'crate_bedside', 'pine', 251, 105)
    FE.lay(c, 'lamp_lava', 'purple', 251, 83, floor=False)
    FE.lay(c, 'alarm_clock', 'red', 261, 84, floor=False)
    F.flush_light(c, 148)                                                                  # the ceiling dome


B_ANCHORS = [('anchor_bedroom_desk', 68, 78, 'bp'), ('anchor_bedroom_desk_drawer', 54, 88, 'bp'),
             ('anchor_bedroom_clothes_pile', 180, 115, ''), ('anchor_bedroom_beanbag', 136, 90, 'bp'),
             ('anchor_bed_pillow', 224, 88, ''), ('anchor_floor_underbed', 215, 115, ''),
             ('anchor_bedroom_crate', 261, 90, 'bp')]


# ============================================================================================
# C — the sick room
# ============================================================================================
C_PAPER = hexc('b3a88a')


def c_wall(c):
    F.wall_plain(c, C_PAPER, hexc('8a8068'), hexc('5e4a3a'), rail=hexc('7a6048'), rail_y=16)
    F.wall_motif(c, hexc('a0957a'), hexc('8a6a5a'))
    # decay: a brown damp tide mark, the paper yellowed behind where the bed stood
    F.ceiling_damp(c, 34, 72, 17, hexc('7a6a4a'), seed=42, rail=(16, 17))


def c_decor(c):
    # (owner round 17: pictures of people, words you can read) the wedding photo, sepia
    F.photo(c, 136, 32, 160, 50, [(hexc('e0c8a8'), hexc('5a4028'), hexc('f4f0e4'), 12),
                                  (hexc('d8b89a'), hexc('2a2420'), hexc('2e2e33'), 13)],
            bg=hexc('c8b89a'), ground=hexc('a8987a'), frame=hexc('6b4a2c'))
    c.line(148, 24, 134, 30, hexc('3b2718')); c.line(148, 24, 162, 30, hexc('3b2718'))
    import furn_embed as FE
    FE.lay(c, 'sampler_home', 'a', 170, 26, floor=False)                                  # a cross-stitch sampler — the furniture library's own


@persp
def c_floor(c):
    F.floor_planks(c, [hexc('6b4f3a'), hexc('634835'), hexc('705440')], hexc('3f2d20'))


def iron_bed(c, x0, x1, base):
    iron, knob = hexc('2e2c2a'), F.BRASS
    # an iron bedstead in perspective (owner round 16): posts, rails and spindles running back to the
    # wall at both ends, a mattress + a patchwork quilt
    import bedding as BD                                                                    # dressed like the library's iron bed (round 59): a real patchwork, the stain at the pillow end
    import furn_beds as FB
    F.persp_bed(c, x0, x1, base, head='left', head_top=70, foot_top=80, board=(iron, shade(iron, 1.3), iron), iron=True, knob=knob, rail=True,
                bedding=BD.dress(dict(FB.IRON_COVERS['patch'], seed=8, pillow=hexc('d4cdbc'), pillow_band=hexc('7a6a5a'), sheet=hexc('c8c0aa'), stain=True, creases=3, hem=7)))


def c_furniture(c):
    # WITH DEPTH (owner round 14): the wardrobe (3px left, clear of window L), the pill cabinet
    from pixlib import setback
    setback(c, lambda l: F.moved(l, _c_wardrobe, 38, 0), depth=5, top=23, x_range=(45, 83), rake=1.0, plain_side=True)
    _c_rest(c)
    import furn_embed as FE
    FE.lay(c, 'pill_cabinet', 'a', 248, 105, opens='anchor_bedroom_pill_cabinet')                                              # a cabinet crowded with pill bottles, against the wall in the corner (the library's)
    F.flush_light(c, 167)                                                                  # a dome over the bed


def _c_wardrobe(c):
    # a tall wardrobe with a mirror door on the far left (x < 50)
    c.shadow(26, 100, 20, 2, 100)
    c.box(8, 26, 44, 99, F.WOOD[0], F.WOOD[3])
    c.rect(7, 23, 45, 26, F.WOOD[1])
    # two raised panels on the plain door; the other door's glass, bevelled, darker toward its foot, a gleam across it
    WA, WA_LT, WA_DK, out = F.WOOD[0], F.WOOD[1], F.WOOD[2], F.WOOD[3]
    import furn_wardrobes as FW
    c.box(10, 30, 25, 94, WA, WA_DK)
    PX.opens('anchor_bedroom_wardrobe', 10, 30, 25, 94)
    FW._raised(c, 13, 34, 22, 56, WA, WA_LT, WA_DK, shade(WA_DK, 0.7))
    FW._raised(c, 13, 62, 22, 90, WA, WA_LT, WA_DK, shade(WA_DK, 0.7))
    c.box(27, 30, 42, 94, WA, WA_DK)
    c.rect(29, 32, 40, 92, out)
    for y in range(33, 92):
        c.hline(30, 39, y, shade(hexc('9aa9ae'), 1.06 - 0.32 * (y - 33) / 58.0))
    for (x0, y0, ln) in ((31, 78, 26), (34, 84, 30)):
        for k in range(ln):
            x = x0 + k // 4
            if x <= 39:
                c.put(x, y0 - k, hexc('c4ced0'))
    c.vline(30, 33, 91, hexc('b4c0c4')); c.hline(30, 39, 33, hexc('b4c0c4'))
    for hx in (24, 27):
        c.rect(hx, 59, hx + 1, 63, F.BRASS); c.vline(hx, 59, 63, shade(F.BRASS, 1.3)); c.hline(hx, hx + 1, 64, shade(F.BRASS, 0.6))


def _c_rest(c):
    import furn_embed as FE
    FE.lay(c, 'wheelchair', 'purple_l', 82, 120)                                          # the furniture library's own wheelchair (one drawing per thing)
    FE.lay(c, 'drip_stand', 'clear', 103, 116)                                            # still dripping (its own live drop)
    iron_bed(c, 116, 209, 116)                                                            # (240 px module: the bed is 22 px shorter than it was)
    # the medicine trolley pulled up beside the foot of the bed
    PX.swap(c, 'anchor_bedroom_med_trolley', lambda l, t: FE.lay(l, 'med_trolley', 'a', 209, 119, state=t))      # (the first-aid box on its lower tray opens)


C_ANCHORS = [('anchor_bedroom_wardrobe', 53, 60, 'bp'), ('anchor_bedroom_wheelchair', 100, 99, ''),
             ('anchor_bedroom_quilt', 164, 92, ''), ('anchor_bed_pillow', 130, 89, ''),
             ('anchor_bedroom_med_trolley', 219, 88, ''), ('anchor_bedroom_pill_cabinet', 261, 86, 'bp')]


# ============================================================================================
# D — squat
# ============================================================================================
D_PLASTER = hexc('a39a88')


def d_wall(c):
    F.wall_plain(c, D_PLASTER, hexc('7a7262'), hexc('6a6252'), texture=hexc('938a78'))
    F.ceiling_damp(c, 132, 196, 10, hexc('6f6a52'), seed=43, runs=2)
    F.rising_damp(c, 196, 240, 15, hexc('6f6a52'), seed=44)
    for pts in (((130, 6), (134, 16), (131, 26), (136, 38)), ((214, 70), (218, 80), (215, 90))):
        for a, b in zip(pts, pts[1:]):
            c.line(a[0], a[1], b[0], b[1], hexc('6a6252'))


def d_decor(c):
    # (owner round 47i: the event is brand new — nothing on this wall is about it) a rented room's wall:
    # a gig poster, a horror film one-sheet, the landlord's reminder
    import wallart
    wallart.poster_guitar(c, 102, 26, 131, 55, 'sun')
    wallart.poster_horror(c, 140, 26, 165, 61)
    F.note(c, 171, 30, ['RENT', 'DUE', 'FRI!'], fix='tape')                          # (the window hangs between it and the boxes, clear of both)


@persp
def d_floor(c):
    F.floor_planks(c, [hexc('5a4a3a'), hexc('524334'), hexc('604f3e')], hexc('33281e'))


def d_furniture(c):
    # WITH DEPTH (owner round 14): the crates (3px left, clear of window L), the boxes in the corner
    from pixlib import setback
    sh = setback(c, lambda l: F.moved(l, _d_crates, 37, 0), depth=4, top=62, x_range=(45, 83), rake=1.0)
    # what stands on them is laid on once they have come forward (drawn with them it was smeared across the lean): paperbacks on the top crate, a mug on the lower one
    import furn_embed as FE
    import props3d as PR
    FE.lay(c, 'book_pile', 'b', 58, PX.TopFace(62, sh, rake=1.0).row(0.45), floor=False)
    PR.mug(c, 49, 80 + sh - 1, 2.4, 5, hexc('c8c0a8'))
    def _stack(l, t):
        # two packed boxes against the wall, right corner; searched, the upper one's flaps are folded out: jumpers and odds and ends
        for (x0, x1, top, base, lab) in ((251, 271, 78, 99, True), (256, 270, 62, 77, False)):
            tf = PX.TopFace(top, setback(l, lambda k: PR.cardboard_box(k, x0, x1, top, base, label=lab, seed=top), depth=4, top=top, x_range=(x0, x1), plain_side=True), rake=PX.TOP_RAKE)
            if lab or not t:
                PR.box_top(l, tf, x0, x1)
        if t:
            q = PR.top_quad(tf, x0, x1)
            PR.mouth(l, q, hexc('a88a5c'), 'clothes', seed=3); PR.flaps(l, q, t, hexc('a88a5c'))
    PX.swap(c, 'anchor_bedroom_boxes', _stack, frames=2)
    _d_rest(c)


def _d_crates(c):
    # crates against the wall on the left (what stands on them is laid on after the lean: d_furniture)
    c.shadow(28, 100, 22, 2, 100)
    for (cx0, cy0, col) in ((8, 80, hexc('9a7a4e')), (28, 80, hexc('8a6a44')), (16, 62, hexc('9a7a4e'))):
        c.box(cx0, cy0, cx0 + 18, cy0 + 17 if cy0 == 62 else 99, col, shade(col, 0.6))
        for gy in range(cy0 + 4, (cy0 + 17 if cy0 == 62 else 99), 5):
            c.hline(cx0 + 1, cx0 + 17, gy, shade(col, 0.8))


def _d_rest(c):
    # the mattress on the floor, a sleeping bag half off it: the library's `mattress_floor` (ticking with tufts and stains, the bag's fold, a dented pillow), head on the left.
    # (240 px module, docs/MODULE_WIDTH.md: the mattress lies toward the RIGHT so a body has a clear 74 px of floor on the LEFT — 240 px has no room for the mattress, the clothes
    # rail AND the dead; the rail stays a library piece for the planned bedsit)
    import furn_beds as FB
    FB.mattress_floor(c, 140, 116, {'head': 'left', 'bag': 'blue'})
    F.floor_stain(c, 112, 107, 12, 2.5, hexc('9a8a5a'), seed=34)                              # a dried stain


# the crates are a FRONT node now (the left corner has no room for a step-up spot's stand zone AND a body's 74 px of floor); the boxes in the right corner keep the step-up
D_ANCHORS = [('anchor_bedroom_crates', 59, 70, ''), ('anchor_bed_pillow', 152, 104, ''), ('anchor_bedroom_sleeping_bag', 202, 108, ''),
             ('anchor_bedroom_boxes', 261, 86, 'bp')]


# ============================================================================================
# E — a child's room
# ============================================================================================
E_WALL = hexc('b9c9d6')


def _paper_duck(c, x, y):
    """One duck of the child's wallpaper, printed: a round head with an eye and a beak, a breast, a tail turned up (a flattened ellipse with a dot on it read as a star)."""
    INK = {'y': hexc('e6d27a'), 'h': hexc('f0e09a'), 'd': hexc('cdb75f'), 'o': hexc('d98a4a'), 'e': hexc('6a5a3a')}
    for (dy, row) in enumerate(('....hy...', '....yeo..', 'y...yy...', 'yy.hyyy..', '.yyyyyyy.', '.dyyyyyd.', '..ddddd..')):
        for (dx, k) in enumerate(row):
            if k != '.':
                c.put(x + dx, y + dy, INK[k])


def e_wall(c):
    F.wall_plain(c, E_WALL, hexc('8a9aa6'), hexc('e0dcd0'))
    for y in range(22, 60, 16):                                                  # a duck frieze... in rows
        off = 0 if ((y - 22) // 16) % 2 == 0 else 12
        for x in range(off + 6, 320, 24):
            _paper_duck(c, x - 4, y - 3)
    c.rect(0, 62, 319, 65, hexc('e6d27a'))                                       # a border strip
    for x in range(0, 320, 8):
        c.rect(x, 63, x + 3, 64, hexc('7aa0c8'))
    F.ceiling_damp(c, 150, 192, 11, hexc('7a8a8a'), seed=45)


def e_decor(c):
    # height marks pencilled up the door frame side of the wall, the last one much later
    # (owner round 17: context) — each pencil tick has the age beside it, and her name at the top
    for (y, age) in ((84, '3'), (78, '4'), (72, '5'), (66, '6')):
        c.hline(118, 123, y, hexc('4a4a4a'))
        F.text3(c, 125, y - 2, age, hexc('5a5a5a'))
    F.text3(c, 118, 57, 'MIA', hexc('5a5a5a'))
    import wallart                                                                # (240 px module: the crayon drawing went; the rainbow poster is taped up beside the lamp)
    wallart.poster_rainbow(c, 96, 22, 114, 46)


@persp
def e_floor(c):
    F.floor_carpet(c, hexc('7a9ab0'), hexc('8aaac0'), hexc('6a8aa0'), worn=hexc('92b0c4'))


def e_furniture(c):
    # WITH DEPTH (owner round 14): the dollhouse table (3px left), the little wardrobe
    from pixlib import setback
    setback(c, lambda l: F.moved(l, _e_dollhouse, 37, 0), depth=4, top=80, x_range=(45, 86), rake=1.0)
    # the house itself is a little 3D building (owner round 48i: "still a flat object on the back... no depth or shape"): it brings its own side wall and roof
    # planes, so it is drawn AFTER the table's lean, standing on the table's top (what stands on a set-back piece comes forward half as far as its body)
    import dollhouse3d
    from pixlib import setback_depth
    sh = setback_depth(4)
    dollhouse3d.draw(c, 48, 80 + (sh // 2 if sh > 1 else sh), 'cream', 'r', top_col=F.PINE[1])
    _e_toys_wall(c)
    _e_rest(c)
    _e_wardrobe(c)
    import chair3d
    if chair3d.RUN >= 3:
        _e_night_blood(c)


def _e_dollhouse(c):
    # the low pine table the dolls' house stands on, against the wall (x < 50); the house is tools/art/dollhouse3d.py, drawn on top (e_furniture)
    c.shadow(29, 100, 24, 2, 100)
    c.rect(8, 80, 52, 82, F.PINE[1]); c.rect(10, 83, 12, 99, F.PINE[2]); c.rect(48, 83, 50, 99, F.PINE[2])


# the child's room gets MORE TOYS (owner round 14: "I love the child's bedroom, add more toys") —
# each where a toy would be put away: on a wall shelf, stacked against the wall, sat on the bed
TOY_R, TOY_Y, TOY_B, TOY_G = hexc('c8423a'), hexc('e6c24a'), hexc('4a7ac0'), hexc('5aa05a')


TOWER_X, HORSE_X, HORSE_BASE, WARDROBE_X = 96, 122, 116, 254        # the tower's left edge, the horse's centre column and its rockers' row (behind the walking line, <= 122)


def tower(c):
    """Three blocks and a roof block, square on one another against the wall (feet on the wall's foot, row 99), their depth toward the room's middle."""
    import toys3d as T3
    rng = random.Random(25)
    x, w = TOWER_X, 8
    L = K.Layer(c)
    c.shadow(x + 6, 100, 9, 1, 90)
    T3.cube(L.c, x, 99, w, TOY_B, 'A', rng)
    T3.cube(L.c, x, 91, w, TOY_R, 'heart', rng)
    T3.cube(L.c, x, 83, w, TOY_Y, 'B', rng)
    T3.roof(L.c, x + w // 2, 75, w, 5, TOY_R)
    L.flush()


def _e_toys_wall(c):
    # the painted toy shelf (clear of the window boxes: x 198..225): the LIBRARY's own piece — three lettered blocks, a plush bunny and a toy car — so the baked room and a planned one are one drawing
    import furn_embed as FE
    FE.lay(c, 'toy_shelf', 'a', 160, 41, floor=False)
    # a tower of blocks stacked against the wall beside the dollhouse table: TOWER_X is a clear gap off the table's right leg (owner round 48j: "too close to clipping the table"),
    # the three blocks sit square on one another and the roof block is a real prism — the same drawing as the planned `block_tower` (tools/art/toys3d.py)
    PX.part(c, 'anchor_bedroom_dollhouse', tower)


def _e_rest(c):
    F.pendant(c, 152, 20, 'white', dome=True)                                                 # a paper-shade pendant
    # the rocking horse out on the carpet: the planned piece's own 3D model (rockers, legs, barrel, neck, head, mane, saddle), facing the room
    import toys3d as T3
    PX.part(c, 'anchor_bedroom_rocking_horse', lambda l: T3.horse(l, HORSE_X, HORSE_BASE, 'white', -62))
    # a small bed with a teddy, pushed against the wall
    x0, x1 = 138, 200
    import bedding as BD                                                                      # dressed like the library's child's bed (round 59)
    import furn_beds as FB
    F.persp_bed(c, x0, x1, 114, head='left', head_top=76, foot_top=84,
                board=FB.KID_BOARD, bedding=BD.dress(dict(FB.KID_COVERS['pink'], seed=5, creases=3, hem=7)))
    # the teddy: the library's own bear, sat against the pillow
    def _bear(l):
        FB._teddy(l, 155, 94)
        l.line(150, 94, 160, 90, BLOOD)
    PX.part(c, 'anchor_bed_pillow', _bear)
    # a rag doll sat on the bed, against the foot: the library's doll
    import furn_embed as FE
    FE.lay(c, 'rag_doll', 'a', 172, 97, floor=False)
    # a toy chest at the foot of the bed, lid up, toys heaped in it: the library's chest (centre column 212, feet row 117 — where the baked one stood)
    FE.lay(c, 'toy_chest', 'blue', 204, 117)


def _e_wardrobe(c):
    # the small cream wardrobe in the corner: the library's `wardrobe_small` (scalloped pelmet, raised-panel doors, stencilled star and moon, round knobs, bracket feet), 28 wide where a
    # window box and the end wall leave no more than that; laid at its lean bucket with the library's own finishing pass
    import furn_embed as FE
    import furn_wardrobes as FW
    FE.lay(c, 'wardrobe_small', 'pink', WARDROBE_X, 105, floor=False, opens='anchor_bedroom_small_wardrobe',
           override=dict(w=21, draw=lambda cc, ox, oy, p: FW.draw_small_wardrobe(cc, ox, oy, FW.KID_WARD['pink'], 21)))


def _e_night_blood(c):
    # NIGHT (owner round 14: "it's grim but also in run 3 add more blood"): small handprints at a
    # child's height on the wall by the bed, the duvet soaked, spatter across the dollhouse, and a drag
    # trail over the carpet from the bed toward the wardrobe
    B1, B2, B3 = hexc('6a1812'), hexc('4a0e0c'), hexc('84241a')
    for (hx, hy) in ((124, 80), (132, 74), (190, 76)):                         # small hands, dragged down
        c.rect(hx, hy, hx + 3, hy + 3, B1)
        for k in range(4):
            c.vline(hx + k, hy - 3 + (k % 2), hy - 1, B1)
        c.put(hx + 4, hy + 1, B1)
        for k in range(1, 4):
            c.vline(hx + k, hy + 4, hy + 4 + (k * 3) % 7, B2)
    c.ellipse(170, 92, 16, 4, B2)                                              # the duvet, soaked
    c.ellipse(168, 91, 12, 3, B1)
    c.vline(180, 96, 103, B2); c.vline(158, 96, 101, B2)                       # dripping off the edge
    for (x, y) in ((53, 60), (58, 64), (64, 58), (70, 66), (61, 71), (74, 61), (51, 70)):
        c.put(x, y, B1)                                                         # spatter on the dollhouse
    c.rect(66, 62, 67, 63, B3)
    for x in range(186, 248):                                                   # the drag trail
        t = (x - 186) / 62.0
        y = 122 + int(3 * t)
        w = 3 - int(2 * t)
        for k in range(w):
            if (x * 5 + k) % 7:
                c.put(x, y + k, B1 if k else B2)
    for x in range(200, 246, 9):                                                # small bloody footprints
        c.rect(x, 128 - (x // 9) % 2 * 3, x + 1, 130 - (x // 9) % 2 * 3, B2)


E_ANCHORS = [('anchor_bedroom_dollhouse', 71, 74, 'bp'), ('anchor_bedroom_rocking_horse', 122, 100, ''),
             ('anchor_bed_pillow', 148, 88, ''), ('anchor_bedroom_toy_chest', 222, 107, ''),
             ('anchor_bedroom_small_wardrobe', 262, 70, 'bp')]


VARIANTS = {
    'b': ('bedroom_b', 22, (b_wall, b_decor, b_floor, b_furniture), B_ANCHORS),
    'c': ('bedroom_c', 23, (c_wall, c_decor, c_floor, c_furniture), C_ANCHORS),
    'd': ('bedroom_d', 24, (d_wall, d_decor, d_floor, d_furniture), D_ANCHORS),
    'e': ('bedroom_e', 25, (e_wall, e_decor, e_floor, e_furniture), E_ANCHORS),
}


# which wall's window box each variant keeps bare (the other wall may carry tall furniture): docs/MODULE_WIDTH.md
WINDOW_SIDE = {'b': 'R', 'c': 'R', 'd': 'R', 'e': 'R'}


def make(fns):
    wall, decor, floor, furniture = fns

    def bare(c):
        wall(c)

    def build(c):
        wall(c)
        decor(c)
        floor(c)
        furniture(c)
        return c
    return bare, floor, build


if __name__ == '__main__':
    for v in (sys.argv[1:] or sorted(VARIANTS)):
        name, seed, fns, anchors = VARIANTS[v]
        bare, floor, build = make(fns)
        import chair3d
        finish_module(name, 'bedroom', seed, bare, floor, build, anchors,
                      per_run=lambda r: setattr(chair3d, 'RUN', r), window=WINDOW_SIDE.get(v, 'LR'))

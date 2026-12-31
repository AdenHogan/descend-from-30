"""Living room STYLE variants (mockups for the owner to compare) — same module geometry and rules as
tools/art/living_room.py (variant A): the walking lane stays clear, both runtime window boxes stay
bare wall, and each room has a SET-BACK piece on the left and the right (future scavenge spots on
an upper plane). Turned armchairs are built in 3D by chair3d.py; sofas stay straight (B/C show
one from behind, facing the TV).

Run:  python3 tools/art/living_room_variants.py [b c d]
Out:  assets/rooms/living_room_{b,c,d}.png (+ _floor.png), scenes/Room_Modules/living_room_{b,c,d}.tscn
      (wired: room.MODULE_VARIANTS), previews + node overlays in docs/art_reference/modules/.
"""
import pixlib as PX
import os
import random
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import persp, flat_piece
from pixlib import Canvas, hexc, shade, SEAM_Y, W, H, rrect, finish_module, setback
import living_room as lr

ROOT = lr.ROOT


# --- shared bits -------------------------------------------------------------------------------

def plain_wall(c, base, trim, skirt, texture=None):
    """A painted wall (no wallpaper): flat paint with a faint plaster texture, a picture rail."""
    c.rect(0, 0, W - 1, 99, base)
    if texture is not None:
        c.dither(0, 6, W - 1, 93, texture, 0.07, 'random')
    c.rect(0, 0, W - 1, 3, shade(base, 0.8))
    c.hline(0, W - 1, 4, shade(base, 0.9))
    c.rect(0, 20, W - 1, 21, trim)                 # picture rail
    c.hline(0, W - 1, 20, shade(trim, 1.15))
    c.rect(0, 94, W - 1, 99, skirt)
    c.hline(0, W - 1, 94, shade(skirt, 1.2))
    c.hline(0, W - 1, SEAM_Y, lr.SEAM)


def parquet_floor(c, a, b, seam):
    """Brick-laid parquet, 16px blocks (two colours → the floor repeats every 32px), rows taller
    toward the viewer, alternate rows offset half a block."""
    rows = [100, 104, 108, 113, 119, 126, 134, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        off = (r % 2) * 8
        for k, x in enumerate(range(-off, W, 16)):
            col = a if (k + r) % 2 == 0 else b
            c.rect(max(x, 0), y0, min(x + 15, W - 1), y1, col)
            if x >= 0:
                c.vline(x, y0, y1, seam)
        c.hline(0, W - 1, y1, seam)
        c.hline(0, W - 1, y0, shade(a, 1.1))


def carpet_floor(c, base, fleck_lt, fleck_dk):
    """Cord carpet: flecks on a 32px-periodic hash (so it tiles at a doorway)."""
    c.rect(0, 100, W - 1, H - 1, base)
    for y in range(100, H):
        for x in range(W):
            k = (x * 7 + y * 13 + (y * y) % 5) % 32
            if k in (3, 11, 26):
                c.put(x, y, fleck_lt)
            elif k in (7, 19):
                c.put(x, y, fleck_dk)
    c.dither(0, 101, W - 1, 103, hexc('1f1d1c', 90), 0.5)


# --- B: MID-CENTURY ----------------------------------------------------------------------------

def b_wall(c):
    TEAL = hexc('3f6663')
    plain_wall(c, TEAL, hexc('7a5537'), hexc('6b4a31'), hexc('466f6b'))
    # damp come through the ceiling (its first drawing was a streak that read as a cord hanging behind the print, its second read as a tree)
    import furn as F
    F.ceiling_damp(c, 182, 232, 13, hexc('38504a'), seed=57, top=5, rail=(20, 21))


def b_decor(c):
    # a mid-century print above the sofa, behind glass in a thin black frame with a card mat
    import wallart
    wallart.picture_print(c, 100, 30, 142, 56, 'black')
    # a starburst clock (between the left window and the TV) — the furniture library's own (one drawing per thing)
    import furn_embed as FE
    FE.lay(c, 'clock_sunburst', 'brass', 52, 12, floor=False)


@persp
def b_floor(c):
    parquet_floor(c, hexc('8a6443'), hexc('7c5a3b'), hexc('5b3e28'))


def sofa_back(c, cx, base, pal, wear=False):
    """The owner-approved sofa seen from BEHIND (round 13b — a TV room: the sofa faces the set on the
    back wall, full width, never turned): the same silhouette as the front view — a tall back panel
    between two lower arms — with piping along the top, the panel seams, a skirt and the back legs.
    `wear` adds a split with stuffing and a stain (the student flat)."""
    SOFA, SOFA_DK, SOFA_LT, SOFA_OUT = pal
    x0, x1, b = cx - 43, cx + 43, base
    c.shadow(cx, b + 1, 46, 3, 110)
    for lx in (x0 + 5, x1 - 6):                                         # the back legs
        c.rect(lx, b - 1, lx + 1, b, lr.OUT)
    # the back panel
    rrect(c, x0 + 6, b - 35, x1 - 6, b - 2, SOFA_OUT, 3)
    rrect(c, x0 + 7, b - 34, x1 - 7, b - 3, SOFA, 2)
    for yy in range(b - 33, b - 10):                                    # the cloth is lit from above and darkens toward the seat
        c.hline(x0 + 8, x1 - 8, yy, shade(SOFA, 1.05 - 0.14 * (yy - (b - 33)) / 23.0))
    c.hline(x0 + 9, x1 - 9, b - 34, SOFA_LT)                            # the top, seen from a little above
    c.hline(x0 + 8, x1 - 8, b - 33, shade(SOFA_LT, 0.94))
    c.hline(x0 + 8, x1 - 8, b - 31, SOFA_DK)                            # piping
    for k in (1, 2):                                                    # panel seams
        sx = x0 + 6 + (x1 - x0 - 12) * k // 3
        c.vline(sx, b - 30, b - 10, shade(SOFA, 0.88))
    c.rect(x0 + 7, b - 9, x1 - 7, b - 3, SOFA_DK)                        # the skirt
    c.hline(x0 + 7, x1 - 7, b - 9, shade(SOFA_DK, 0.85))
    c.dither(x0 + 8, b - 29, x1 - 8, b - 11, shade(SOFA, 0.95), 0.12, 'random')
    for ty in (b - 24, b - 16):                                         # tufted buttons: a dark dimple with a lit rim, in two staggered rows
        for k in range(1, 7):
            tx = x0 + 6 + (x1 - x0 - 12) * k // 7 + (4 if ty == b - 16 else 0)
            if x0 + 10 < tx < x1 - 10:
                c.put(tx, ty, shade(SOFA_DK, 0.9)); c.put(tx - 1, ty - 1, shade(SOFA_LT, 1.05)); c.put(tx + 1, ty + 1, shade(SOFA, 0.82))
    # the arms, lower, at each end
    for ax0 in (x0, x1 - 9):
        rrect(c, ax0, b - 27, ax0 + 9, b - 2, SOFA_OUT, 2)
        rrect(c, ax0 + 1, b - 26, ax0 + 8, b - 3, SOFA, 1)
        c.hline(ax0 + 2, ax0 + 7, b - 26, SOFA_LT)
        c.rect(ax0 + 1, b - 9, ax0 + 8, b - 3, SOFA_DK)
    for lx in (x0 + 1, x1 - 3):                                         # the front legs, peeking under the arms
        c.rect(lx, b - 1, lx + 1, b, lr.OUT)
    if wear:
        import props3d
        props3d.slash(c, cx + 9, b - 27, SOFA, stuff=lr.STUFF)                # a split, stuffing showing
        for (dy, xa, xb) in ((-3, -2, 1), (-2, -4, 3), (-1, -5, 4), (0, -5, 5), (1, -4, 5), (2, -3, 2), (3, 0, 1)):                             # a stain soaked in: darker at its rim
            for x_ in range(xa, xb + 1):
                c.put(cx - 18 + x_, b - 16 + dy, shade(SOFA, 0.78 if x_ in (xa, xb) else 0.88))


def b_furniture(c):
    # (No scavenge node on the TV: it stands BEHIND the sofa, so there's nowhere to step up to it —
    # pixlib.check_back_plane_clear.)
    # WATCHING THE TELLY FROM BEHIND (owner round 13b, picked from mockups): the TV sits centred
    # against the back wall on a teak sideboard, the rust sofa faces it with its BACK to us (straight,
    # full width), the armchair on the right turned toward the set; the kidney table on the left,
    # the shelving + rubber plant at the ends — evenly spaced.
    CX = 164                                                                    # (the module is 240 wide, docs/MODULE_WIDTH.md: everything moves in)
    with flat_piece(c):
        c.ellipse(CX, 121, 88, 12, hexc('8d6a2c'))                       # an oval mustard rug
        c.ellipse(CX, 121, 85, 10, hexc('b58a3a'))
        c.dither(CX - 80, 111, CX + 80, 131, hexc('a47c33'), 0.25, 'random')
    # LEFT set-back: a teak shelving unit — records below, ornaments above (with depth: owner round
    # 14; 3px left of where it stood flat, so its side panel stays clear of window L)
    # (round 59: the furniture library's own unit — a vase, books, a trailing plant and a shelf of records; this one was coloured blocks)
    import furn_embed as FE
    import props3d as PR
    FE.lay(c, 'shelving_open', 'teak', 45, 105)
    # the sideboard + the wooden TV on it (screen cracked), rabbit ears — tall enough that the
    # sideboard's top shows over the sofa (else the set reads as perched on the sofa's back)
    TEAK, TEAK_DK, TEAK_LT = hexc('7c5a3b'), hexc('3f2a1b'), hexc('9e7550')

    def _sideboard(c):
        _sideboard_tv(c, CX, TEAK, TEAK_DK, TEAK_LT)
    sh = setback(c, _sideboard, depth=6, top=72, x_range=(CX - 34, CX + 34), plain_side=True)
    tf = PX.TopFace(72, sh, rake=PX.TOP_RAKE)
    # what stands on it is laid on once it has come forward (the lamp's foot was cut by the lean): the set, its screen cracked, and a lamp at the end
    PX.swap(c, 'anchor_centre_sofaleft', lambda l, t: FE.lay(l, 'tv_crt', 'wood', CX - 13, tf.row(0.3), floor=False, live=False, state=t), frames=1)      # (searched, it goes off)
    gx, gy = CX - 13, tf.row(0.3)
    for (dx, dy) in ((6, -15), (7, -14), (8, -13), (9, -12), (10, -11), (11, -10), (12, -9), (13, -8), (10, -13), (11, -14), (9, -10), (8, -9)):                    # the crack
        c.put(gx + dx, gy + dy, hexc('8fa09a'))
    import furn as F
    F.table_lamp(c, CX - 25, tf.row(0.3), 'mustard')
    # the kidney coffee table on the left
    FE.lay(c, 'coffee_table', 'kidney', 73, 118)
    PR.mug(c, 88, 100, 2.6, 6, hexc('d9cfb8'))
    FE.lay(c, 'magazines', 'b', 97, 100, floor=False)
    # the rust sofa, its back to us, facing the set
    sofa_back(c, CX, 118, (hexc('a4532e'), hexc('843f22'), hexc('bd6a41'), hexc('4a2412')))
    # a big rubber plant in the corner, some leaves browning (clear of the side-wall column x 316)
    FE.lay(c, 'plant_floor', 'rubber_slate', 249, 108)


def _sideboard_tv(c, CX, TEAK, TEAK_DK, TEAK_LT):
    # the low teak sideboard the set stands on (the set and the lamp are laid on its top: b_furniture)
    c.shadow(CX, 101, 36, 2, 90)
    c.box(CX - 34, 72, CX + 34, 97, TEAK, TEAK_DK)
    c.hline(CX - 33, CX + 33, 73, TEAK_LT)
    c.hline(CX - 33, CX + 33, 75, TEAK_DK)
    for sx in (CX - 11, CX + 11):
        c.vline(sx, 76, 95, TEAK_DK)
    for lx in (CX - 31, CX + 30):
        c.rect(lx, 98, lx + 1, 100, hexc('2a2a2c'))


def c_wall(c):
    plain_wall(c, hexc('9b978a'), hexc('8a867a'), hexc('6f6c63'), hexc('a6a293'))
    # damp: through the ceiling twice, and drawn up out of the floor
    import furn as F
    F.ceiling_damp(c, 30, 66, 13, hexc('6d6b50'), seed=53, top=5, rail=(20, 21))
    F.ceiling_damp(c, 226, 270, 11, hexc('6d6b50'), seed=54, top=5, rail=(20, 21))
    F.rising_damp(c, 228, 268, 14, hexc('6d6b50'), seed=55)
    # cracks
    for (pts) in (((120, 4), (124, 12), (122, 20), (127, 30)), ((230, 88), (236, 80), (234, 72))):
        for a, b in zip(pts, pts[1:]):
            c.line(a[0], a[1], b[0], b[1], hexc('5e5b52'))
    # a fist-sized hole in the plaster: the dark behind it with a lath crossing, a broken edge that catches the light below and lies in shade above, cracks running off it
    HOLE = {'s': hexc('6f6a5e'), 'd': hexc('2b2622'), 'w': hexc('6a5238'), 'l': hexc('c6bfab'), 'c': hexc('77725f')}
    for (dy, row) in enumerate(('c..........', '.c.sss.....', '..sdddsc...', '..sdddds.cc', '.sddwwwdl..', '.sdddddddl.', '..ldddddl..', '..clldlll..', '.c....l....', 'c..........')):
        for (dx, k) in enumerate(row):
            if k != '.':
                c.put(207 + dx, 53 + dy, HOLE[k])


# Owner round 14: the old posters (a black slab with a red block, a yellow shape) "don't really make
# any sense" — now a gig poster you can read (LIVE, a guitarist in a spotlight) and a holiday poster
# with its corner torn away. The guitar (it was "so squished and slim", squeezed under window R) now
# stands upright on a floor stand at full size, right of the window box.


def gig_poster(c, x0, y0, x1, y1):
    """A music poster (owner round 38: pictures, not title words): a magenta sunburst, a vinyl record with the
    tonearm's needle on it, a strip of tour dates, pinned at the corners."""
    import wallart
    wallart.poster_record(c, x0, y0, x1, y1, 'pins', seed=x0 + y0)


def travel_poster(c, x0, y0, x1, y1):
    """A holiday poster half torn away: a sunset, the sun going down into the sea, a palm, a sail — the
    bottom corner torn off with the flap folded down, its white back out."""
    import wallart
    wallart.poster_travel(c, x0, y0, x1, y1, 'tape', seed=x0 + y0)
    for j in range(5):                                                      # the flap: the torn-off corner folded down
        for i in range(6 - j):
            c.put(x1 - i, y1 - 4 + j, hexc('ece6d4') if i else hexc('c8c0aa'))


def c_decor(c):
    gig_poster(c, 104, 26, 128, 58)
    travel_poster(c, 256, 30, 272, 54)          # clear of the TV and of the window's frame


@persp
def c_floor(c):
    carpet_floor(c, hexc('59605f'), hexc('6b7271'), hexc('474d4c'))


def c_furniture(c):
    # LEFT set-back: milk crates stacked as shelving (with depth; 3px left of where they stood flat)
    # (round 59: the furniture library's own crates, with real books in them)
    import furn_embed as FE
    import props3d as PR
    FE.lay(c, 'crate_cubes', 'primary', 45, 105)
    # WATCHING THE TELLY FROM BEHIND (owner round 13b): the CRT on two crates centred against the
    # back wall, the slumped grey sofa facing it with its back to us; the pallet table on the left,
    # a guitar against the wall and a beanbag on the right — evenly spaced.
    CX = 172

    # a pallet table: pizza boxes, drinks cans (one on its side)
    FE.lay(c, 'coffee_table', 'pallet', 78, 118)
    FE.lay(c, 'pizza_boxes', 'a', 82, 101, floor=False)
    PR.drink_can(c, 110, 101, hexc('a8453a'))
    PR.drink_can(c, 115, 102, hexc('4a7a9a'))
    # THE TV ON THE WALL (owner round 22): a wide flat screen on a bracket over a low crate that holds
    # the console; its cable hangs down behind. The screen's live detail ('tv', scripts/module_anim.gd):
    # snow, now and then a flash, a big crack with a dead patch and colour bleeding from it, and every so
    # often it goes badly wrong — bars of colour smeared across it — as if something heavy struck it.
    from living_c_props import wall_tv, guitar_on_floor
    TW, TH = 52, 28
    sx0, sy0 = wall_tv(c, CX - TW // 2 - 4, 34, TW, TH)          # (two pixels short of the window's frame)
    PX.anim(sx0, sy0, 'tv', color='c8d4d0', w=TW, h=TH)
    PX.opens('anchor_centre_sofaleft', sx0, sy0, sx0 + TW - 1, sy0 + TH - 1)
    for y in range(sy0 + TH + 3, 87):                                       # its cable, down to the crate
        c.put(CX + 12 + (1 if (y // 6) % 2 else 0), y, hexc('141416'))

    def _crate(c):
        col = hexc('2f4f7a')
        c.shadow(CX, 101, 18, 2, 90)
        c.box(CX - 15, 87, CX + 15, 100, col, shade(col, 0.6))
        c.rect(CX - 13, 89, CX + 13, 98, shade(col, 0.45))
        for gx in range(CX - 11, CX + 13, 5):
            c.vline(gx, 89, 91, col)
        c.rect(CX - 11, 92, CX + 3, 95, hexc('5a5a5f'))                          # the console inside
        c.put(CX + 1, 93, hexc('7ac04a'))
    setback(c, _crate, depth=4, top=87, x_range=(CX - 16, CX + 16))
    sofa_back(c, CX, 118, (hexc('6d6e70'), hexc('555658'), hexc('848587'), hexc('2c2d2f')), wear=True)
    # a slumped beanbag by the sofa, under window R
    import beanbag3d
    beanbag3d.draw(c, 228, 112, hexc('7a2e28'), 32, 21, 3, 5)
    # the guitar, dropped on the floor in the corner after it was swung at something (round 22)
    guitar_on_floor(c, 250, 119, 3.26)
    import furn as F
    F.bare_bulb(c, 138, 30)                                          # a bare bulb on a flex


# --- D: GRANDMOTHER'S PARLOUR ------------------------------------------------------------------

ROSE = hexc('9a6d70')


def d_wall(c):
    c.rect(0, 0, W - 1, 71, ROSE)
    for y in range(8, 70, 10):                                             # rosebud sprigs
        off = 0 if (y // 10) % 2 == 0 else 6
        for x in range(off + 3, W, 12):
            c.put(x, y, hexc('b8878a'))
            c.put(x + 1, y, hexc('b8878a'))
            c.put(x, y + 1, hexc('c69a9c'))
            c.put(x - 1, y + 2, hexc('6f7d58'))
            c.put(x + 2, y + 2, hexc('6f7d58'))
    c.rect(0, 0, W - 1, 4, hexc('6e4a45'))
    c.hline(0, W - 1, 4, hexc('8a5f59'))
    # dark mahogany wainscot (reusing variant A's structure in other wood)
    keep = (lr.WAINS, lr.WAINS_LINE, lr.WAINS_HI, lr.RAIL, lr.RAIL_HI, lr.RAIL_LO, lr.SKIRT, lr.SKIRT_HI)
    lr.WAINS, lr.WAINS_LINE, lr.WAINS_HI = hexc('4a2a22'), hexc('361d17'), hexc('5a352b')
    lr.RAIL, lr.RAIL_HI, lr.RAIL_LO = hexc('5e3a2e'), hexc('74493a'), hexc('33201a')
    lr.SKIRT, lr.SKIRT_HI = hexc('33201a'), hexc('4a2e24')
    tmp = Canvas(seed=44)
    lr.wall(tmp)
    c.img.paste(tmp.img.crop((0, 70, W, 101)), (0, 70))
    c.px = c.img.load()
    lr.WAINS, lr.WAINS_LINE, lr.WAINS_HI, lr.RAIL, lr.RAIL_HI, lr.RAIL_LO, lr.SKIRT, lr.SKIRT_HI = keep


def d_decor(c):
    # a pair of framed portraits, a man and a woman side by side - the furniture library's own (owner round 49f: the oval cameos "look like weird dinner plates"); his glass cracked
    import furn_embed as FE
    import portrait_gallery as PG
    FE.lay(c, 'picture_portrait', 'p%02d' % PG.pick('woman', 'oil'), 100, 24, floor=False)
    FE.lay(c, 'picture_portrait', 'p%02d' % PG.pick('man', 'oil'), 130, 24, floor=False)
    for (ax, ay, bx, by) in ((147, 32, 149, 29), (147, 32, 150, 34), (147, 32, 144, 30)):   # a star crack in his glass
        c.line(ax, ay, bx, by, hexc('f4f0e4', 150))


@persp
def d_floor(c):
    lr.floor(c)


def d_furniture(c):
    # EVEN SPACING (owner round 13b): piano | armchair turned to the sofa | tea table | sofa | china
    # cabinet — one piece every ~50px, the group sitting on the carpet in the middle.
    # an ornate green carpet with a gold border
    top, bot = 106, 130
    with flat_piece(c):                                   # it lies flat: the dead may lie on it (nest.py)
        c.poly([(100, top), (266, top), (277, bot), (89, bot)], hexc('b58f4a'))                      # (the module is 240 wide: docs/MODULE_WIDTH.md — the group sits further in)
        c.poly([(104, top + 2), (262, top + 2), (272, bot - 2), (94, bot - 2)], hexc('3f5a45'))
        import props3d as PR
        for cx_ in (126, 184, 242):                                                                          # woven medallions (they were two ellipses each)
            PR.rug_medallion(c, cx_, 121, hexc('c2a45e'), hexc('a0505a'), hexc('5a7a5e'))
        for x in range(90, 277, 2):
            c.vline(x, bot + 1, bot + 2, hexc('d9cfb8'))
    # LEFT: an upright piano against the wall — a real one, not a box (owner round 18): its keyboard
    # comes out toward the room on the keybed; photos and a metronome on top
    piano3d(c, 60.0, 100.0)
    _d_rest(c)


def piano3d(c, wx0=24.0, wx1=64.0):
    """An upright piano against the back wall (owner round 18 — the extruded box "looks like a big
    blocky cuboid"; its keys and music were a small picture on the front). Built in the room's
    perspective (pixlib.pp / pbox): the case 0..7 out from the wall under an overhanging lid; the
    KEYBED projecting to 12 with the keyboard ON it, seen from above — white keys running back,
    the black keys in their twos and threes; a cheek at each end, a leg + toe under each; a
    panelled upper front with a music desk and a sheet of music; the fallboard folded back; a
    panelled knee board with three brass pedals."""
    from pixlib import pp, pbox
    P = lambda x, y, d: (int(round(pp(x, y, d)[0])), int(round(pp(x, y, d)[1])))
    MAH, MAH_LT, MAH_DK, OUT = hexc('5a2c20'), hexc('7e4430'), hexc('3a1a12'), hexc('1e0e0a')
    BRASS = hexc('c9a24a')
    mid = pp((wx0 + wx1) / 2, 100, 7)
    c.shadow(mid[0], mid[1] + 1, 26, 3, 100)
    # the case + the lid
    f = pbox(c, wx0, 69, wx1, 100, 0, 7, MAH, MAH_LT, MAH_DK, OUT)
    pbox(c, wx0 - 1, 67, wx1 + 1, 69, 0, 8, MAH_LT, shade(MAH_LT, 1.12), MAH, OUT)
    fl, fr, fbr = f['fl'], f['fr'], f['fbr']
    # the upper front: two raised panels either side of a fretwork centre, a music desk, the music
    kb = P(wx0, 83, 7)[1]
    for (a, b) in ((wx0 + 3, wx0 + 13), (wx1 - 13, wx1 - 3)):
        p0, p1 = P(a, 71, 7), P(b, 79, 7)
        c.box(p0[0], p0[1], p1[0], p1[1], MAH, MAH_DK)
        c.hline(p0[0] + 1, p1[0] - 1, p0[1] + 1, MAH_LT)
    q0, q1 = P(wx0 + 15, 71, 7), P(wx1 - 15, 76, 7)
    c.rect(q0[0], q0[1], q1[0], q1[1], MAH_DK)
    for x in range(q0[0] + 1, q1[0], 2):                                     # the fretwork
        c.put(x, q0[1] + 1 + (x % 4 == 1), hexc('8a5a3a'))
    m0, m1 = P(wx0 + 14, 76, 8), P(wx1 - 14, 77, 8)                          # the music desk
    c.rect(m0[0], m0[1], m1[0], m1[1], MAH_LT)
    s0, s1 = P(wx0 + 16, 70, 7.5), P(wx0 + 26, 76, 7.5)                      # a sheet of music
    c.poly([(s0[0], s0[1]), (s1[0], s0[1] - 1), (s1[0], s1[1]), (s0[0], s1[1])], hexc('e6ddc8'))
    for y in range(s0[1] + 1, s1[1], 2):
        c.hline(s0[0] + 1, s1[0] - 1, y, hexc('9a927e'))
    # the knee board below: a long raised panel, three brass pedals at its foot
    k0, k1 = P(wx0 + 5, 87, 7), P(wx1 - 5, 96, 7)
    c.box(k0[0], k0[1], k1[0], k1[1], MAH, MAH_DK)
    c.hline(k0[0] + 1, k1[0] - 1, k0[1] + 1, MAH_LT)
    pc = P((wx0 + wx1) / 2, 98, 8)
    for dx in (-4, 0, 4):
        c.rect(pc[0] + dx - 1, pc[1], pc[0] + dx + 1, pc[1] + 1, BRASS)
    # the KEYBED coming out, the fallboard folded back on it, the keys from above
    pbox(c, wx0 + 3, 83, wx1 - 3, 86, 7, 12, MAH_DK, MAH, shade(MAH_DK, 0.8), OUT)   # key slip + bed
    fb = [P(wx0 + 4, 81, 7), P(wx1 - 4, 81, 7), P(wx1 - 4, 83, 8), P(wx0 + 4, 83, 8)]
    c.poly(fb, MAH_LT)                                                        # the fallboard, folded back
    keys = [P(wx0 + 4, 83, 8), P(wx1 - 4, 83, 8), P(wx1 - 4, 83, 11.5), P(wx0 + 4, 83, 11.5)]
    c.poly(keys, hexc('ece6d6'))                                              # the white keys
    n = 22
    for k in range(1, n):                                                     # the gaps between them
        wx = wx0 + 4 + (wx1 - wx0 - 8) * k / float(n)
        a_, b_ = P(wx, 83, 8.6), P(wx, 83, 11.5)
        c.line(a_[0], a_[1], b_[0], b_[1], hexc('b9b09a'))
    for k in range(n):                                                        # the black keys, 2s and 3s
        if k % 7 in (2, 6):
            continue
        wx = wx0 + 4 + (wx1 - wx0 - 8) * (k + 1) / float(n)
        a_, b_ = P(wx - 0.5, 83, 8), P(wx + 0.5, 83, 10)
        c.rect(a_[0], a_[1], max(a_[0], b_[0]), b_[1], hexc('1a1614'))
    for (a, b) in ((wx0, wx0 + 3), (wx1 - 3, wx1)):                           # the cheeks
        pbox(c, a, 80, b, 86, 7, 12, MAH, MAH_LT, MAH_DK, OUT)
    for lx in (wx0 + 1.5, wx1 - 1.5):                                         # a leg + toe under each
        a_, b_ = P(lx, 86, 11), P(lx, 100, 11)
        c.rect(a_[0] - 1, a_[1], a_[0] + 1, b_[1] - 2, MAH)
        c.vline(a_[0] - 1, a_[1], b_[1] - 2, MAH_LT)
        t0, t1 = P(lx - 1.5, 98, 11.5), P(lx + 1.5, 100, 11.5)
        c.rect(t0[0], t0[1], t1[0], t1[1], MAH_DK)
    # on the lid: two photographs and a metronome, stood on it (the library's own frames)
    import furn_embed as FE
    import props3d as PR
    FE.lay(c, 'photo_small', 'brass_warm', P(wx0 + 2, 67, 4)[0], P(wx0, 67, 4)[1], floor=False)
    FE.lay(c, 'photo_small', 'wood_sky', P(wx0 + 14, 67, 4)[0], P(wx0, 67, 3)[1], floor=False)
    PR.metronome(c, P(wx0 + 31, 67, 4)[0], P(wx0, 67, 4)[1])


def _d_rest(c):
    # the chintz sofa (cream with a regular rose print) and the small mahogany tea table: the furniture library's own pieces (round 59)
    import furn_embed as FE
    import props3d as PR
    FE.lay(c, 'sofa', 'floral', 184, 116)
    FE.lay(c, 'coffee_table', 'tea', 135, 118)
    PR.doily(c, 160, 99, 10, 2)                                          # a lace mat under a china teapot and a cup
    PX.swap(c, 'anchor_living_tea_table', lambda l, t: PR.teapot(l, 150, 100, hexc('ece6d6'), band=hexc('5a7a9a'), lid_off=t > 0), frames=1)
    PR.cup_saucer(c, 169, 101, hexc('ece6d6'), band=hexc('5a7a9a'))
    import furn as F
    F.pendant(c, 172, 22, 'cream', dome=True)


# --- E: HUNTING LODGE --------------------------------------------------------------------------

def e_wall(c):
    import furn as F
    F.wall_plain(c, hexc('3e4a36'), hexc('2e3628'), hexc('3a2618'), rail=hexc('6b4a31'), rail_y=58)
    c.rect(0, 60, W - 1, 93, hexc('6b4a31'))                                     # vertical boarding
    for x in range(0, W, 7):
        c.vline(x, 60, 93, hexc('5a3d28'))
        c.vline(x + 1, 60, 93, hexc('7a5638'))
    c.rect(0, 58, W - 1, 60, hexc('8a6443'))
    c.hline(0, W - 1, 58, hexc('9e7550'))
    import furn as F
    F.ceiling_damp(c, 202, 246, 12, hexc('2e3628'), seed=56)


def e_decor(c):
    # the antlers on their shield plaque and the hunting-lodge landscape are the furniture library's own pieces (tools/art/furn_embed.py: one drawing per thing)
    import furn_embed as FE
    FE.lay(c, 'stag_head', 'twelve', 130, 14, floor=False)
    FE.lay(c, 'picture_landscape', 'hills_green', 98, 26, floor=False)


CAB_STATE = 'locked'     # the gun cabinet's look: locked | open | smashed | open_empty | smashed_empty


@persp
def e_floor(c):
    import furn as F
    F.floor_planks(c, [hexc('5e4230'), hexc('563c2a'), hexc('644734')], hexc('36261a'))


def _cabinet_floor(c):
    # In front of a broken-into gun cabinet (owner round 20b: the old glass "too uniform… doesn't
    # immediately register that it's been broken into"): glass scattered on the boards — thick right
    # under the door, fanning out, every piece a different size, a few catching the light. Looted
    # (someone else): its top drawer yanked out and dropped, its contents spilled.
    if not (CAB_STATE.startswith('smashed') or CAB_STATE == 'looted'):
        return
    rng = random.Random(9031)
    lt, mid, dk = hexc('e4f2f2'), hexc('9cbcc0'), hexc('5a7a80')
    for i in range(34):
        near = i < 20
        x = int(rng.gauss(23, 7 if near else 11))
        y = int(107 + (abs(rng.gauss(0, 1.6)) if near else rng.uniform(2, 10)))
        x = max(5, min(47, x))
        size = rng.choice((1, 1, 1, 2, 2, 3))
        if size == 1:
            c.put(x, y, rng.choice((mid, mid, dk, dk)))
        elif size == 2:
            c.put(x, y, mid); c.put(x + 1, y, lt if rng.random() < 0.25 else dk)
        else:
            c.poly([(x, y), (x + 3, y), (x + 1, y - 1)], mid); c.put(x + 1, y - 1, lt); c.put(x + 3, y, dk)
    for (x, y) in ((14, 108), (27, 110), (35, 107)):                              # a couple of big pieces
        c.poly([(x, y + 1), (x + 4, y + 1), (x + 2, y - 1)], mid); c.put(x + 2, y - 1, lt); c.hline(x, x + 4, y + 1, dk)
    if CAB_STATE != 'looted':
        return
    import furn as F
    wood, wood_dk, wood_lt = hexc('4e301e'), hexc('24160e'), hexc('6e4630')
    x0, y0 = 13, 111                                                               # the drawer, dropped face-up
    c.shadow(x0 + 11, y0 + 5, 13, 1, 110)
    c.rect(x0, y0, x0 + 22, y0 + 4, wood); c.hline(x0, x0 + 22, y0, wood_lt)      # its front
    c.rect(x0 + 9, y0 + 2, x0 + 13, y0 + 3, F.BRASS)
    c.poly([(x0 + 1, y0), (x0 + 21, y0), (x0 + 19, y0 - 3), (x0 + 3, y0 - 3)], hexc('1e140c'))   # inside, seen from above
    c.hline(x0 + 3, x0 + 19, y0 - 3, wood_lt)
    c.rect(x0 + 5, y0 - 2, x0 + 7, y0 - 1, hexc('e0dccc'))                        # papers left in it
    for (px, py) in ((x0 + 25, y0 + 2), (x0 + 27, y0 + 3), (x0 - 3, y0 + 3), (x0 + 24, y0 + 4)):
        c.put(px, py, hexc('c8a24a')); c.put(px + 1, py, hexc('8a6a2a'))          # cartridges rolled out
    c.rect(x0 + 26, y0 - 1, x0 + 29, y0 + 1, hexc('3a4a2a')); c.hline(x0 + 26, x0 + 29, y0 - 1, hexc('5a6a3a'))  # an empty ammo box


def e_furniture(c):
    import furn as F
    import furn_embed as FE
    FX = 150                                                          # the fireplace's centre (design x; 160 in the 320 room — the room is 240 now, docs/MODULE_WIDTH.md)
    CAB_DX = 39                                                       # the cabinet stands 39 px in from where it stood: the window is on the RIGHT wall only, so the left wall may carry it

    def _gun_cabinet(c):
        # THE GUN CABINET (owner round 20b: the racks read as "a trophy case for billiards sticks").
        # A walnut cabinet, glazed upper door: three LONG GUNS stand in the rack — a scoped rifle, a
        # double-barrel shotgun, a lever-action — each a real silhouette (steel barrel, action, the
        # wooden stock swelling to the butt), a steel cable padlocked through their trigger guards
        # (why you can't take them); under them a HANDGUN on a felt shelf — the prize; the brass
        # keyhole on the door. The glass has REFLECTIONS (two slanting streaks), not a dot pattern.
        # CAB_STATE draws the other looks (rendered as overlays by _cabinet_overlays()).
        wood, wood_dk, wood_lt = hexc('4e301e'), hexc('24160e'), hexc('6e4630')
        felt, felt_dk = hexc('2c3a2c'), hexc('1e281e')
        steel, steel_lt, steel_dk = hexc('3c3e44'), hexc('7a7e86'), hexc('1c1d20')
        stock, stock_lt, stock_dk = hexc('8a5530'), hexc('b57a48'), hexc('5a341c')
        brass = F.BRASS
        st = CAB_STATE
        looted = st == 'looted'
        smashed = st.startswith('smashed') or looted
        opened = st.startswith('open')
        gun_gone = st.endswith('_empty') or looted
        c.shadow(26, 101, 21, 2, 110)
        c.box(8, 25, 44, 99, wood, wood_dk)                                        # the carcass
        c.rect(7, 22, 45, 25, wood_lt); c.hline(7, 45, 22, hexc('8a5a3a'))         # its cornice
        c.hline(7, 45, 25, wood_dk)
        c.rect(12, 28, 40, 76, felt)                                               # the felt-lined back
        for x in range(13, 40, 4):
            c.vline(x, 29, 75, felt_dk)
        c.rect(12, 33, 40, 34, wood_lt); c.hline(12, 40, 34, wood_dk)              # the barrel rest
        c.rect(12, 63, 40, 65, wood_lt); c.hline(12, 40, 65, wood_dk)              # the butt cradle

        def rifle(cx, kind):
            if kind == 'shotgun':                                                   # two barrels
                c.vline(cx, 31, 50, steel); c.vline(cx + 1, 31, 50, steel_lt)
                c.rect(cx - 1, 50, cx + 1, 53, steel)                              # the break action
            else:
                c.vline(cx, 30, 51, steel); c.put(cx, 30, steel_lt)                # the barrel
                c.rect(cx - 1, 50, cx + 1, 54, steel)                              # the action
                c.put(cx + 2, 52, steel_lt)                                        # bolt handle
            if kind == 'scope':
                c.rect(cx - 3, 42, cx - 2, 51, steel_dk); c.vline(cx - 3, 43, 50, steel_lt)
                c.rect(cx - 3, 41, cx - 2, 41, steel); c.rect(cx - 3, 52, cx - 2, 52, steel)
            if kind == 'lever':
                c.vline(cx + 2, 54, 57, steel_lt); c.put(cx + 1, 58, steel_lt)     # the lever loop
            else:
                c.put(cx + 2, 55, steel_dk); c.put(cx + 2, 56, steel_dk)            # the trigger guard
            c.vline(cx - 1, 34, 49, stock_dk)                                      # the fore-end under the barrel
            for y in range(54, 63):                                                # the stock: wrist, then the butt
                w = 1 if y < 57 else (2 if y < 60 else 3)
                c.hline(cx - 1, cx - 1 + w, y, stock)
                c.put(cx - 1, y, stock_lt); c.put(cx - 1 + w, y, stock_dk)
            c.hline(cx - 1, cx + 2, 62, stock_dk)                                  # the butt plate
        if not looted:
            rifle(17, 'scope')
            rifle(26, 'shotgun')
            rifle(34, 'lever')
            c.hline(13, 39, 56, hexc('9aa0a8'))                                    # the lock cable through the guards
            c.rect(38, 56, 40, 58, brass); c.put(39, 55, hexc('9aa0a8'))           # its padlock
        else:
            for cx in (17, 26, 34):                                                # pale felt where each stood
                c.vline(cx, 31, 51, hexc('4c604c')); c.rect(cx - 1, 54, cx + 1, 62, hexc('4c604c'))
                c.put(cx + 1, 30, hexc('4c604c'))
            c.line(13, 56, 16, 60, hexc('9aa0a8')); c.line(39, 56, 37, 61, hexc('9aa0a8'))   # the cable, cut
        c.rect(12, 67, 40, 68, hexc('6a4a32')); c.hline(12, 40, 67, hexc('8a6242'))   # the handgun shelf
        c.rect(17, 69, 35, 75, hexc('6a1e24')); c.hline(17, 35, 69, hexc('84303a'))   # its felt rest
        if gun_gone:
            c.rect(20, 71, 32, 73, hexc('7c2a32'))                                 # unfaded where it lay
        else:
            gm, gd, gl = hexc('3a3a40'), hexc('1a1a1e'), hexc('a6a8b2')           # the handgun
            c.rect(20, 70, 32, 71, gm); c.hline(20, 32, 70, gl); c.put(32, 71, gd)
            c.rect(20, 72, 22, 74, hexc('4a3020')); c.put(20, 72, hexc('6a4a30'))  # its grip
            c.rect(23, 72, 26, 72, gd); c.put(26, 73, gd)                          # the trigger guard
        # the door frame: stiles + rails round the glass
        for (x0, x1) in ((10, 11), (41, 42)):
            c.rect(x0, 26, x1, 78, wood_lt)
        c.rect(10, 26, 42, 27, wood_lt); c.rect(10, 77, 42, 78, wood_lt)
        c.hline(10, 42, 26, hexc('8a5a3a'))
        if smashed:
            # what's left of the glass: jagged pieces still in the frame, cracked, of all sizes
            sh, sh_lt = hexc('a8c4c8', 110), hexc('e0f0f0')
            for pts in (((12, 28), (21, 28), (12, 39)),                            # a big corner piece
                        ((12, 76), (12, 66), (15, 72), (18, 76)),
                        ((40, 28), (36, 28), (38, 31), (40, 36)),                  # a small tooth
                        ((40, 76), (40, 58), (38, 66), (35, 76)),                  # a long sliver
                        ((26, 28), (31, 28), (28, 34))):
                c.poly(list(pts), sh)
                c.put(pts[0][0], pts[0][1], sh_lt)
            c.line(13, 30, 18, 33, sh_lt); c.line(14, 69, 16, 73, sh_lt)           # cracks catching the light
            c.rect(10, 46, 11, 58, hexc('b08a5a'))                                 # the stile splintered at the lock
            c.put(9, 47, hexc('b08a5a')); c.put(9, 55, hexc('b08a5a')); c.put(12, 51, hexc('d0aa7a'))
            c.put(10, 52, brass)
        else:
            if not opened:                                                        # intact glass: reflections
                for k in range(0, 24):                                             # two clean slanting streaks
                    x, y = 13 + k, 75 - 2 * k
                    c.put(x, y, hexc('dcecec', 75)); c.put(x, y - 1, hexc('dcecec', 75))
                    c.put(x + 1, y, hexc('dcecec', 35))
                    if 6 <= k <= 20:
                        c.put(x + 5, y - 1, hexc('dcecec', 45)); c.put(x + 5, y - 2, hexc('dcecec', 45))
                c.hline(12, 16, 28, hexc('dcecec', 90)); c.vline(12, 28, 33, hexc('dcecec', 90))
            c.rect(10, 50, 11, 54, brass); c.put(11, 52, hexc('1a120c'))           # the keyhole
        if opened:
            # the glazed door swung out on its right-hand hinge, seen nearly edge-on
            c.poly([(44, 25), (49, 23), (49, 81), (44, 79)], wood_lt)
            c.poly([(45, 28), (48, 27), (48, 77), (45, 76)], hexc('5a7272'))
            c.line(46, 33, 46, 44, hexc('dcecec')); c.put(49, 51, brass)
        # the lower cupboard: two drawers
        if looted:
            c.rect(11, 81, 41, 88, hexc('140c08'))                                 # the top drawer's gone: a hole
            c.box(11, 90, 41, 96, wood, wood_dk); c.rect(24, 92, 28, 93, brass)
        else:
            for (y0, y1) in ((81, 88), (90, 96)):
                c.box(11, y0, 41, y1, wood, wood_dk)
                c.rect(24, (y0 + y1) // 2, 28, (y0 + y1) // 2 + 1, brass)

    def _fireplace(c):
        # a stone fireplace against the wall, SYMMETRIC about x 128 (owner round 13): hearth, stone
        # surround laid in courses mirrored about the centre, an arched firebox with the grate and its
        # charred logs centred, a candlestick at each end of the mantel, the antlers above the middle.
        # The poker stand stands on the hearth to the right, a log basket to the left (the old game bag
        # slumped on the floor went — owner: "strange items just on the floor").
        # EVEN SPACING (owner round 13b): gun cabinet | armchair turned to the fire | the fireplace in the
        # MIDDLE under the antlers | sofa — the room's pieces spread across it, not piled on the right.
        STONE, STONE_HI, MORTAR = hexc('8a8478'), hexc('a09a8c'), hexc('5e584e')
        c.shadow(FX, 101, 32, 2, 100)
        c.rect(FX - 30, 97, FX + 30, 100, hexc('7a7468'))                          # the hearth slab
        c.hline(FX - 30, FX + 30, 97, hexc('948e82'))
        c.rect(FX - 24, 57, FX + 24, 96, MORTAR)                                   # the surround
        for k, y in enumerate(range(57, 96, 5)):
            offs = range(-24, 25, 10) if k % 2 == 0 else range(-29, 25, 10)
            for ox in offs:
                x0, x1 = max(FX + ox, FX - 24), min(FX + ox + 8, FX + 24)
                if x1 >= x0:
                    c.rect(x0, y, x1, y + 3, STONE)
                    c.hline(x0, x1, y, STONE_HI)
        for y in range(57, 97):                                                    # mirror = exact symmetry
            for dx in range(1, 25):
                c.put(FX + dx, y, c.px[FX - dx, y])
        c.rect(FX - 28, 52, FX + 28, 56, hexc('6b4a31'))                           # the mantel
        c.hline(FX - 28, FX + 28, 52, hexc('8a6443'))
        c.hline(FX - 28, FX + 28, 56, hexc('4a3020'))
        c.rect(FX - 12, 70, FX + 12, 96, hexc('1e1a16'))                           # the firebox
        for i in range(4):                                                         # the arch, pixel-mirrored
            c.hline(FX - 9 - i, FX + 9 + i, 66 + i, hexc('1e1a16'))
            c.put(FX - 10 - i, 66 + i, hexc('6a645a'))
            c.put(FX + 10 + i, 66 + i, hexc('6a645a'))
        c.hline(FX - 9, FX + 9, 65, hexc('6a645a'))
        import props3d as _P3D
        _P3D.ash_bed(c, FX, 96, 10)                                                # ash
        for (lx0, lx1, ly) in ((FX - 8, FX - 1, 87), (FX + 1, FX + 8, 87), (FX - 4, FX + 4, 84)):   # charred logs
            c.rect(lx0, ly, lx1, ly + 2, hexc('2e2620'))
            c.hline(lx0, lx1, ly, hexc('4a3e34'))
            c.put(lx0, ly + 1, hexc('6a5a4a'))
            c.put(lx1, ly + 1, hexc('6a5a4a'))
        c.rect(FX - 10, 90, FX + 10, 92, hexc('3a3a36'))                           # the grate
        for x in range(FX - 8, FX + 9, 4):
            c.vline(x, 86, 90, hexc('3a3a36'))

    # with depth (owner round 14): the cabinet 3px left of where it stood flat (clear of window L)
    setback(c, lambda l: lr.shifted(l, _gun_cabinet, 0, CAB_DX), depth=5, top=22, x_range=(5 + CAB_DX, 41 + CAB_DX), rake=1.0)
    _cabinet_floor(c)
    sh = setback(c, _fireplace, depth=4, top=52, x_range=(FX - 30, FX + 30))
    tf = PX.TopFace(52, sh, rake=PX.TOP_RAKE)
    import props3d
    for dx in (-22, 22):                                             # candlesticks on the mantel, stood on it once it has come forward
        props3d.candlestick(c, FX + dx, tf.row(0.3), 6)
    FE.lay(c, 'log_basket', 'wicker', FX - 50, 99)                    # the library's log basket on the hearth, left (a set-back scavenge spot)
    props3d.fire_irons(c, FX + 35, 105)                              # the companion set on the hearth, right (extruded, it was a grey blob)
    # a chesterfield in oxblood leather, and a bear-skin rug before it
    FE.lay(c, 'sofa', 'oxblood', 192, 116)
    with flat_piece(c):                                              # the bear-skin: the pelt and its head (tools/art/props3d.py bearskin — fur, a rolled edge, a domed head)
        props3d.bearskin(c, [(96, 126), (106, 120), (110, 116), (118, 120), (148, 119), (156, 115), (162, 120), (174, 124),
                             (162, 128), (156, 132), (148, 128), (118, 129), (110, 133), (106, 129)],
                         [(172, 124), (181, 118), (191, 120), (196, 126), (190, 131), (179, 129)], eye=(184, 122), nose=(194, 125))
    import furn as F
    F.pendant(c, 262, 22, 'mustard')                                 # over the chesterfield


E_ANCHORS = [('anchor_living_gun_cabinet', 62, 56, 'bp'), ('anchor_living_fireplace', 150, 90, 'bp'),
             ('anchor_living_log_basket', 110, 92, 'bp'), ('anchor_centre_sofaleft', 215, 103, ''),
             ('anchor_centre_sofaright', 250, 101, '')]                  # the reading chair is gone: no room for it in 240 px


# Turned armchairs (tools/art/chair3d.py — built in 3D so the angle is right), each grouped with
# what it's for: B watches the TV, D sits at the rug's end facing the sofa, E is the reading chair
# by the lamp, turned toward the fire. (C, the bare student flat, has none.)
import chair3d as C3


def b_chair(c):
    C3.armchair(c, 228, 118, 110, {'fab': hexc('a8843a'), 'fab_lt': hexc('b8944a'), 'wood': hexc('3a2618')},
                style='club', plan={3: 'tipped'}, key='living_b')              # mustard, facing the telly


def d_chair(c):
    C3.armchair(c, 122, 118, -35, {'fab': hexc('6a7a5a'), 'fab_lt': hexc('7a8a68'), 'wood': hexc('4a2e1e')},
                style='wing', plan={2: 'side', 3: 'side'}, key='living_d')      # sage tall-back, at the rug's end


def _with(furniture, chair):
    def f(c):
        furniture(c)
        chair(c)
    return f


def _variant(wall, decor, floor, furniture, seed):
    def bare(c):
        wall(c)

    def build(c):
        wall(c)
        decor(c)
        floor(c)
        furniture(c)
        return c
    return bare, floor, build


B_ANCHORS = [('anchor_living_records', 59, 86, 'bp'), ('anchor_living_teak_shelf', 67, 72, 'bp'),
             ('anchor_living_kidney_table', 102, 100, ''),
             ('anchor_centre_sofaleft', 142, 100, ''), ('anchor_centre_sofaright', 186, 98, ''),
             ('anchor_living_armchair', 228, 104, '')]
C_ANCHORS = [('anchor_living_crates', 51, 68, 'bp'), ('anchor_living_crate_books', 65, 92, 'bp'),
             ('anchor_living_pallet_table', 97, 101, ''), ('anchor_centre_sofaleft', 150, 100, ''),
             ('anchor_centre_sofaright', 194, 98, ''), ('anchor_living_beanbag', 228, 102, '')]
D_ANCHORS = [('anchor_living_piano', 58, 74, 'bp'), ('anchor_living_tea_table', 160, 99, ''),
             ('anchor_centre_sofaleft', 207, 103, ''), ('anchor_centre_sofaright', 242, 101, ''),
             ('anchor_living_armchair', 122, 104, '')]

# which wall's window box each variant keeps bare (the other wall may carry tall furniture): docs/MODULE_WIDTH.md
WINDOW_SIDE = {'b': 'R', 'c': 'R', 'd': 'R', 'e': 'R'}

VARIANTS = {
    'b': ('living_room_b', 21, (b_wall, b_decor, b_floor, _with(b_furniture, b_chair)), B_ANCHORS),
    'c': ('living_room_c', 33, (c_wall, c_decor, c_floor, c_furniture), C_ANCHORS),
    'd': ('living_room_d', 44, (d_wall, d_decor, d_floor, _with(d_furniture, d_chair)), D_ANCHORS),
    'e': ('living_room_e', 45, (e_wall, e_decor, e_floor, e_furniture), E_ANCHORS),
}


CAB_STATES = ('open', 'smashed', 'open_empty', 'smashed_empty', 'looted')
CAB_BOX = (44, 10, 100, 120)      # where the cabinet's looks differ (design x: the cabinet 46..90 and its open door; the log basket starts at 102)


def _cabinet_overlays():
    """The gun cabinet's other looks as OVERLAYS over living_room_e (scripts/gun_cabinet_art.gd):
    each state rendered through the SAME pipeline (run 1 + the run-2/3 looks), then only the pixels
    that differ from the locked render inside CAB_BOX are kept —
    assets/rooms/living_room_e_cabinet_<state>[_r2|_r3].png."""
    global CAB_STATE
    import tempfile
    from PIL import Image
    import pixlib as PL
    from modscene import ROOT
    name, seed, fns, anchors = VARIANTS['e']

    def render(state):
        global CAB_STATE
        CAB_STATE = state
        bare, floor, build = _variant(*fns, seed)
        imgs = {}
        for r in (1, 2, 3):
            C3.RUN = r
            PL.LIGHTS.clear(); PL.ANIMS.clear(); PL.SETBACKS.clear()
            cv = Canvas(seed=seed)
            build(cv)
            imgs[r] = cv.img
        C3.RUN = 1
        bw = Canvas(seed=seed); bare(bw)
        bf = Canvas(seed=seed); bare(bf); floor(bf)
        tmp = tempfile.mkdtemp()
        os.makedirs(os.path.join(tmp, 'assets', 'rooms'))
        runs = PL.run_looks(name, tmp, imgs[1], imgs[1], bw.img, bf.img, floor, seed, False,
                            per_level={2: (imgs[2], imgs[2]), 3: (imgs[3], imgs[3])})
        return {1: imgs[1], 2: runs[2], 3: runs[3]}

    locked = render('locked')
    x0, y0, x1, y1 = CAB_BOX
    for st in CAB_STATES:
        look = render(st)
        for r in (1, 2, 3):
            ov = Image.new('RGBA', (W, H), (0, 0, 0, 0))
            a_, b_ = look[r].load(), locked[r].load()
            n = 0
            for y in range(y0, y1):
                for x in range(x0, x1):
                    if a_[x, y] != b_[x, y]:
                        ov.putpixel((x, y), a_[x, y])
                        n += 1
            if n == 0:
                sys.exit('cabinet %s run %d: no change from the locked look' % (st, r))
            ov = PL.frame(ov)                                                          # the module is the central 240 columns of the design canvas
            ov.save(os.path.join(ROOT, 'assets', 'rooms', 'living_room_e_cabinet_%s%s.png'
                                 % (st, '' if r == 1 else '_r%d' % r)))
    CAB_STATE = 'locked'
    print('wrote the gun cabinet looks (%s)' % ', '.join(CAB_STATES))


if __name__ == '__main__':
    for v in (sys.argv[1:] or sorted(VARIANTS)):
        name, seed, fns, anchors = VARIANTS[v]
        bare, floor, build = _variant(*fns, seed)
        finish_module(name, 'living_room', seed, bare, floor, build, anchors,
                      per_run=lambda r: setattr(C3, 'RUN', r), window=WINDOW_SIDE.get(v, 'LR'))
        if v == 'e':
            _cabinet_overlays()

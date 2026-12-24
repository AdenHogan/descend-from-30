"""Kitchen VARIANTS b-d (variant a is tools/art/kitchen.py). Same rules via pixlib.finish_module.

Run:  python3 tools/art/kitchen_variants.py [b c d]

  b  60s galley — yellow units + a cooker along the left, a formica dinette table with chrome
     chairs out in the middle of the room, a tall larder cupboard on the right.
  c  farmhouse — a pine dresser, a butler sink, a green range cooker in a brick chimney recess
     with copper pans over it, a long pine table with a bench out in the room, a veg basket.
  d  student wreck — a short counter drowning in dishes, a microwave, the fridge left hanging
     open, a stack of pizza boxes and a camping table out in the room, bin bags.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from pixlib import persp
from pixlib import Canvas, hexc, shade, mix, finish_module, setback
import furn as F
import pixlib as PX
import propkit as K

CHROME = hexc('a9aeb0')
CHROME_DK = hexc('7b8083')
STEEL = hexc('9aa1a3')
DARK = hexc('2c2620')


def base_units(c, x0, x1, top, P, worktop, worktop_edge, doors=None, open_door=None, kick=hexc('3b3027')):
    """A run of floor cupboards against the wall: worktop (top..top+3), door fronts, a kick plate."""
    b, lt, dk, out = P
    c.shadow((x0 + x1) // 2, 100, (x1 - x0) // 2 + 2, 2, 100)
    c.rect(x0 - 1, top, x1 + 1, top + 3, worktop)
    c.hline(x0 - 1, x1 + 1, top, shade(worktop, 1.1))
    c.hline(x0 - 1, x1 + 1, top + 3, worktop_edge)
    c.box(x0, top + 4, x1, 95, b, out)
    c.rect(x0, 96, x1, 99, kick)
    doors = doors or max(1, (x1 - x0) // 20)
    w = (x1 - x0 - 2) // doors
    for i in range(doors):
        d0 = x0 + 2 + i * w
        d1 = d0 + w - 2
        if i == open_door:
            import props3d
            props3d.cupboard(c, d0, top + 6, d1, 93, DARK, hexc('7a5e44'), shelves=1, seed=x0 + i)
            props3d.door_ajar(c, d0, top + 6, 93, 6, -1, b, lt, dk, drop=(1, 2))
            continue
        c.box(d0, top + 6, d1, 93, b, dk)
        c.hline(d0 + 1, d1 - 1, top + 7, lt)
        hx = d1 - 3 if i % 2 == 0 else d0 + 2
        c.rect(hx, top + 12, hx + 1, top + 17, CHROME)


def wall_units(c, x0, x1, top, bottom, P, open_door=None):
    b, lt, dk, out = P
    c.box(x0, top, x1, bottom, b, out)
    doors = max(1, (x1 - x0) // 18)
    w = (x1 - x0 - 2) // doors
    for i in range(doors):
        d0 = x0 + 2 + i * w
        d1 = d0 + w - 2
        if i == open_door:
            import props3d
            props3d.cupboard(c, d0, top + 2, d1, bottom - 2, DARK, hexc('7a5e44'), shelves=1, seed=x0)
            props3d.door_ajar(c, d1, top + 2, bottom - 2, 5, 1 if i == doors - 1 else -1, b, lt, dk, drop=(1, 2))
            continue
        c.box(d0, top + 2, d1, bottom - 2, b, dk)
        c.hline(d0 + 1, d1 - 1, top + 3, lt)
        hx = d1 - 3 if i % 2 == 0 else d0 + 2
        c.rect(hx, bottom - 8, hx + 1, bottom - 4, CHROME)


def cooker(c, x0, top, body, body_dk, out, hob=hexc('2e2c29'), opens='anchor_centre_oven'):
    """A free-standing cooker slotted into the run: hob on top, a knob strip, the oven door."""
    x1 = x0 + 26
    c.rect(x0, top - 1, x1, top + 2, hob)
    c.hline(x0 + 1, x1 - 1, top - 1, shade(hob, 1.2))
    c.box(x0, top + 3, x1, 99, body, out)
    c.rect(x0 + 1, top + 4, x1 - 1, top + 7, body_dk)
    for kx in range(x0 + 4, x1 - 2, 5):
        c.put(kx, top + 5, out)
    c.box(x0 + 3, top + 10, x1 - 3, 94, body, out)
    PX.opens(opens, x0 + 3, top + 10, x1 - 3, 94)
    c.rect(x0 + 6, top + 14, x1 - 6, top + 22, hexc('2f2a26'))
    c.hline(x0 + 5, x1 - 5, top + 11, CHROME)


def steel_sink(c, tf, x0, x1, tap_h=8):
    """A steel sink let INTO the worktop (round 59: it was a strip along the front edge): the basin, the drainer to its right, a mixer tap at the wall. `tf` = the worktop's pixlib.TopFace."""
    import props3d as P3
    split = x0 + int(round((x1 - x0) * 0.62))
    P3.basin(c, tf, x0, split, 0.10, 0.92, STEEL, hexc('5f6b62'))
    P3.drainer(c, tf, split + 1, x1, 0.10, 0.92, STEEL)
    back = tf.rows()[0]
    P3.mixer_tap(c, tf.x_at((x0 + split) // 2 - 3, back), back, tap_h, 5, STEEL)
    return split


# ============================================================================================
# B — 60s galley
# ============================================================================================
B_WALL = hexc('b9c9b0')
YEL = (hexc('d9b84a'), hexc('e8cc6a'), hexc('b89830'), hexc('5e4a18'))


def b_wall(c):
    F.wall_plain(c, B_WALL, hexc('8a9a80'), hexc('3a3a36'))
    # a band of small square tiles behind the counter (x < 150), grease-streaked
    c.rect(0, 56, 172, 93, hexc('e6e2d4'))
    for y in range(56, 94, 6):
        c.hline(0, 172, y, hexc('c8c2b0'))
    for x in range(0, 173, 6):
        c.vline(x, 56, 93, hexc('c8c2b0'))
    F.grease(c, 136, 65, 15, 7, hexc('b8a068'))                                              # grease behind the hob, soaked into the grout
    F.ceiling_damp(c, 176, 212, 11, hexc('8a9a70'), seed=50)


def b_decor(c):
    import furn_embed as FE
    FE.lay(c, 'clock_wall', 'brass', 176, 23, floor=False)                                  # the furniture library's wall clock (one drawing per thing)


@persp
def b_floor(c):
    F.floor_lino(c, hexc('2e2e33'), hexc('dcd8cc'), size=16)


def b_furniture(c):
    # WITH DEPTH (owner round 14): the wall unit, the counter run (a real worktop), the larder.
    # 240 px module (docs/MODULE_WIDTH.md): the window is on the LEFT wall only (design box x 72..116), so the sink stands left of it, the cooker right of it, and the larder at the right end.
    setback(c, lambda l: wall_units(l, 120, 156, 22, 50, YEL, open_door=1), depth=3, top=22, rake=1.0)

    def _run(c):
        base_units(c, 48, 170, 70, YEL, hexc('d6d2c4'), hexc('8a8678'), doors=6, open_door=2)
        cooker(c, 122, 70, hexc('ece8dc'), hexc('c9c5b8'), hexc('5e5a50'))
    tf = PX.TopFace(69, setback(c, _run, depth=7, top=69, x_range=(47, 171), rake=1.0, plain_side=True))
    import furn_embed as FE
    import props3d as P3
    steel_sink(c, tf, 51, 69)
    for hx in (129, 142):
        P3.hob_ring(c, tf, hx, 0.5, 4)
    P3.kettle(c, tf.x_at(129, tf.row(0.5)) - 6, tf.row(0.5))                                    # the kettle and a red pan on the rings, the bread bin beside them (the library's own)
    P3.saucepan(c, tf.x_at(142, tf.row(0.4)), tf.row(0.4), 4.0, 5, hexc('b0453a'), handle=1)
    FE.lay(c, 'bread_bin', 'cream', 154, tf.row(0.45), floor=False)
    # the dinette: a formica table with chrome legs, a chair pulled out from it, turned half round (the second chair went with the 80 px)
    chr_ = (CHROME, hexc('c9ced0'), CHROME_DK, hexc('4a4e50'))
    P3.chair_beyond(c, 165, 119, CHROME, hexc('d8584a'), 'ladder', 48)
    F.table_front(c, 178, 232, 92, 120, chr_, depth=5, cloth=hexc('d86a5a'), cloth_dk=hexc('b0453a'), hem=101)
    for y in range(93, 97):
        for x in range(181, 230, 6):
            c.put(x + (y % 2) * 3, y, hexc('e8a090'))
    P3.plate_down(c, 194, 95, r=5.5, cutlery='done')
    PX.part(c, 'anchor_kitchen_formica_table', lambda l: P3.mug(l, 210, 97, 2.6, 6, hexc('6f8fa0')))
    P3.packet(c, 219, 96, 6, 9, hexc('e0b83a'))
    # the library's tall larder at the right end, the last tin on its middle shelf standing on its own (it goes over when you search; until round 59 it hung in the air above the others)
    FE.lay(c, 'larder_tall', 'yellow', 240, 105, params={'clear': {1: 11}})
    PX.part(c, 'anchor_kitchen_larder', lambda l: P3.can(l, 262.5, 84, 2.5, 6, hexc('b84a3a')))
    F.pendant(c, 205, 24, 'orange', dome=True)                                    # over the table (clear of the clock)

B_ANCHORS = [('anchor_kitchen_wall_units', 138, 42, 'bp'), ('anchor_kitchen_base_units', 98, 84, 'bp'),
             ('anchor_centre_oven', 136, 88, 'bp'), ('anchor_kitchen_formica_table', 206, 94, ''),
             ('anchor_kitchen_dinette_chair', 166, 102, ''), ('anchor_kitchen_larder', 252, 74, 'bp')]


# ============================================================================================
# C — farmhouse
# ============================================================================================
C_WALL = hexc('d6cbb0')
BRICK = hexc('9a5a3e')


def c_wall(c):
    F.wall_plain(c, C_WALL, hexc('a89a78'), hexc('5e4a3a'), texture=hexc('c9bda0'))
    # the chimney breast recess for the range (x 127..199; 240 px module — it stays left of the R window box, x 204): brick, sooty at the top
    c.rect(127, 26, 199, 99, hexc('3a2a22'))
    for y in range(28, 99, 4):
        off = 0 if (y // 4) % 2 == 0 else 4
        for x in range(127 + off, 200, 8):
            c.rect(x, y, min(x + 6, 199), y + 2, BRICK)
    c.dither(129, 28, 197, 44, hexc('2a1e18', 150), 0.5, pattern='random')
    c.rect(121, 22, 201, 26, hexc('6b4a31'))                                                # the mantel beam
    c.hline(121, 201, 22, hexc('8a6443'))
    for y in range(27, 99):
        c.put(126, y, shade(C_WALL, 0.8)); c.put(200, y, shade(C_WALL, 0.8))


def c_decor(c):
    # copper pans hanging on a rail over the range
    c.hline(133, 193, 30, hexc('3a3a36'))
    import props3d
    for (x, r) in ((141, 6), (159, 8), (179, 5)):
        props3d.copper_pot(c, x, 30, r)


@persp
def c_floor(c):
    # quarry tiles: 16px terracotta squares, alternating a shade (repeats every 32px)
    rows = [100, 105, 111, 118, 126, 135, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for x in range(0, 320, 16):
            col = hexc('a06c54') if ((x // 16) + r) % 2 else hexc('925f49')                 # round 47h: a muted quarry tile (the old a8583a / 9a4e34 was saturation 0.65 over the whole floor)
            c.rect(x, y0, x + 15, y1, col)
            c.vline(x, y0, y1, hexc('6a4434'))
        c.hline(0, 319, y0, hexc('6a4434'))
    c.hline(0, 319, 100, hexc('48302a'))


def range_cooker(c, x0, x1, top):
    green, green_dk, green_lt, out = hexc('3e6a4a'), hexc('2e5238'), hexc('4e7e5a'), hexc('1a2a1e')
    c.shadow((x0 + x1) // 2, 100, (x1 - x0) // 2 + 2, 2, 110)
    c.rect(x0 - 1, top - 3, x1 + 1, top, hexc('9aa1a3'))                                   # hob lids
    c.hline(x0 - 1, x1 + 1, top - 3, hexc('c4cacc')); c.hline(x0 - 1, x1 + 1, top, hexc('6a7072'))
    c.box(x0, top + 1, x1, 99, green, out)
    c.hline(x0 + 1, x1 - 1, top + 2, green_lt)
    for (d0, d1) in ((x0 + 3, (x0 + x1) // 2 - 2), ((x0 + x1) // 2 + 2, x1 - 3)):
        c.box(d0, top + 5, d1, top + 18, green, green_dk)
        c.hline(d0 + 2, d1 - 2, top + 7, hexc('d6d2c4'))
        c.box(d0, top + 21, d1, 95, green, green_dk)
        if d1 == x1 - 3:                                                                    # (the other oven's door has the towel over it)
            PX.opens('anchor_centre_oven', d0, top + 5, d1, top + 18)
        c.hline(d0 + 2, d1 - 2, top + 23, hexc('d6d2c4'))
    c.hline(x0 - 2, x1 + 2, top + 3, hexc('d6d2c4'))                                        # the rail
    import props3d
    props3d.towel_on_rail(c, x0 + 5, x0 + 12, top + 3, top + 14)                            # a tea towel on it


def c_furniture(c):
    # WITH DEPTH (owner round 14): the dresser (3px left, clear of window L), the butler sink, the range
    setback(c, lambda l: F.moved(l, _dresser, 39, 0), depth=5, top=20, x_range=(44, 82), rake=1.0, plain_side=True)
    F.moved(c, butler_sink, 40, 0)                                                          # (240 px module: everything left of the range moved 36-39 px in)
    tf = PX.TopFace(67, setback(c, lambda l: range_cooker(l, 135, 191, 70), depth=6, top=67, rake=1.0, plain_side=True))
    import props3d
    for hx in (149, 177):                                                                   # its two domed lids, lying shut IN the top (torn across its front edge they were two crosses)
        props3d.chrome_lid(c, tf, hx, 0.5, 9)
    _c_rest(c)


def _dresser(c):
    # a pine dresser on the left (x < 50): plates on the rack, drawers below
    c.shadow(27, 100, 20, 2, 100)
    c.box(8, 20, 46, 58, F.PINE[0], F.PINE[3])
    c.rect(10, 22, 44, 57, hexc('4a3620'))
    for sy in (34, 46):
        c.rect(10, sy, 44, sy + 1, F.PINE[1])
    import props3d
    for i, px in enumerate((15, 27, 39)):                                                   # the plates, round and standing on edge along the rack, one gone from the lower row
        props3d.plate_up(c, px, 33, 9, china=hexc('e6ddc8'), rim=hexc('4f6a90'))
        if i != 1:
            props3d.plate_up(c, px, 45, 9, china=hexc('e6ddc8'), rim=hexc('b0453a'), pattern='dots')
    props3d.mug(c, 16, 57, 3.0, 6, hexc('c9a06a')); props3d.mug(c, 27, 57, 3.0, 6, hexc('7a8a5a')); props3d.mug(c, 38, 57, 3.0, 6, hexc('5f7896'))
    PX.opens('anchor_kitchen_dresser_drawer', *F.chest(c, 8, 46, 60, 100, F.PINE, drawers=2, open_row=1)[1])


def butler_sink(c):
    """A deep white butler sink on brick piers, in true perspective (owner round 17: the flat white
    box read as a block): we look down into the basin, a curtain hangs between the piers, the tap
    comes off the wall over it."""
    from pixlib import pp, pbox
    ip = lambda p_: (int(round(p_[0])), int(round(p_[1])))
    porc, porc_dk, out = hexc('ece8dc'), hexc('c9c5b8'), hexc('7a766a')
    foot = pp(72, 100, 6)
    c.shadow(foot[0], foot[1] + 1, 18, 2, 100)
    for (px0, px1) in ((58.0, 62.0), (82.0, 86.0)):                       # the brick piers
        pbox(c, px0, 86, px1, 100, 2, 10, BRICK, shade(BRICK, 1.1), shade(BRICK, 0.72), shade(BRICK, 0.55))
    a_, b_ = ip(pp(62.5, 87, 9)), ip(pp(81.5, 100, 9))                    # a curtain between them
    for x in range(a_[0], b_[0] + 1):
        c.vline(x, a_[1], b_[1], hexc('8a6a5a') if (x - a_[0]) % 3 else hexc('6e5446'))
    c.hline(a_[0], b_[0], a_[1], hexc('4a3620'))
    f = pbox(c, 56, 72, 88, 86, 1, 11, porc, shade(porc, 1.05), porc_dk, out)
    q = [ip(pp(59, 72, 3)), ip(pp(85, 72, 3)), ip(pp(85, 72, 9)), ip(pp(59, 72, 9))]
    c.poly(q, hexc('b9b5a8'))                                             # the basin
    q2 = [ip(pp(61, 72, 5)), ip(pp(83, 72, 5)), ip(pp(84, 72, 9)), ip(pp(60, 72, 9))]
    c.poly(q2, hexc('a8a498'))
    c.line(*q[0], *q[1], hexc('8a867a'))
    d_ = ip(pp(72, 72, 7))
    c.put(d_[0], d_[1], hexc('5a5850'))                                   # the plughole
    c.hline(f['fl'][0] + 1, f['fr'][0] - 1, f['fl'][1] + 1, hexc('f8f6ee'))
    c.hline(f['fl'][0] + 2, f['fr'][0] - 2, f['fbl'][1] - 1, porc_dk)
    import props3d
    props3d.mixer_tap(c, 68, 73, 6, 5, hexc('b4bcc0'))                    # the tap, at the wall (under the L window box)


def _c_rest(c):
    # the long pine table with a bench, out in the room
    import props3d as P3
    for (cx, yaw) in ((222, 8), (253, -8)):
        P3.chair_beyond(c, cx, 114, F.PINE[0], None, 'ladder', yaw)
    F.table_front(c, 204, 270, 94, 121, F.PINE, depth=6)
    c.hline(208, 266, 111, shade(F.PINE[1], 1.12)); c.hline(207, 267, 112, F.PINE[1])       # the bench along its near side, its seat seen from above
    c.rect(207, 113, 267, 114, shade(F.PINE[0], 0.92)); c.hline(208, 266, 115, F.PINE[3])
    for lx in (210, 262):
        for k, t in enumerate((1.12, 0.9, 0.62)):
            c.vline(lx + k, 116, 121, shade(F.PINE[0], t))
    P3.basket_veg(c, 221, 97)
    PX.part(c, 'anchor_kitchen_pine_table', lambda l: P3.jug(l, 238, 98, hexc('5f7896')))
    P3.loaf(c, 245, 98)
    F.pendant(c, 258, 24, 'green')                                                # over the pine table (right of the R window box)

C_ANCHORS = [('anchor_kitchen_pine_dresser', 62, 40, 'bp'), ('anchor_kitchen_dresser_drawer', 63, 88, 'bp'),
             ('anchor_kitchen_butler_sink', 112, 78, 'bp'), ('anchor_kitchen_veg_basket', 218, 86, ''),
             ('anchor_centre_oven', 163, 84, 'bp'), ('anchor_kitchen_pine_table', 240, 97, ''),
             ('anchor_kitchen_bench', 234, 113, '')]


# ============================================================================================
# D — student wreck
# ============================================================================================
D_WALL = hexc('c9c0a0')


def d_wall(c):
    F.wall_plain(c, D_WALL, hexc('9a927a'), hexc('4a4a48'), texture=hexc('b9b090'))
    c.rect(100, 58, 230, 93, hexc('d8d2c2'))                                                 # a white splashback
    for y in range(58, 94, 7):
        c.hline(100, 230, y, hexc('b9b3a4'))
    F.grease(c, 170, 67, 14, 7, hexc('a89458'))                                              # grease behind the hob
    F.ceiling_damp(c, 34, 78, 13, hexc('6a6a4a'), seed=52)


def d_decor(c):
    # (owner round 17: things on the wall say something) — the flatmates' notes
    F.note(c, 177, 24, ['RENT', 'DUE', 'FRI!'], fix='tape')                          # (moved left of the R window box)
    F.sticky(c, 104, 30, 'MILK')
    F.sticky(c, 122, 34, 'EGGS', col=hexc('e88aa0'))


@persp
def d_floor(c):
    F.floor_lino(c, hexc('8a8a78'), hexc('9a9a86'), size=16)
    for y in range(104, 144):
        for x in range(320):
            if (x * 3 + y * 17) % 32 == 5:
                c.put(x, y, hexc('6a6a58'))


def d_furniture(c):
    # WITH DEPTH (owner round 14): the fridge (3px left; its open door just moves), the counter run
    setback(c, lambda l: F.moved(l, _d_fridge, 37, 0), depth=5, top=34, x_range=(45, 77), rake=1.0)
    _d_fridge_door(c)                                                  # after the setback, so it isn't extruded
    # the spilt milk, run out over the fridge's sill into a puddle on the lino (nobody came back to it)
    for (px_, py_, rx, ry) in ((53, 109, 7, 2), (59, 111, 5, 1.6), (49, 111, 3, 1)):
        c.ellipse(px_, py_, rx, ry, hexc('d8d4c8')); c.ellipse(px_ - 0.5, py_ - 0.3, rx - 1, max(0.6, ry - 0.6), hexc('f2efe4'))
    c.put(51, 108, hexc('ffffff')); c.put(58, 110, hexc('ffffff'))
    _d_on_the_run(c, setback(c, _d_run, depth=7, top=72, x_range=(99, 233), rake=1.0, plain_side=True))
    _d_rest(c)


def _d_fridge(c):
    # the fridge, door hanging wide open (left, x < 50). Its CAVITY has depth (round 19): the lit
    # inner wall on the left, a darker back wall, glass shelves seen from above running back — and it
    # TELLS SOMETHING (owner round 19 — "active storytelling"): the food is spread about at different
    # depths, and on the bottom shelf a carton of milk lies knocked over, milk pooled on the glass and
    # DRIPPING (a live drip — pixlib.anim / scripts/module_anim.gd) onto the fridge floor, over the
    # sill and into a puddle on the lino; nobody came back to wipe it up. The door's bins hold things
    # you can name: eggs in the egg tray, ketchup and mustard, orange juice and brown sauce.
    import pixlib as PX
    ox0, oy0, ox1, oy1 = 10, 36, 38, 97                                   # the opening
    k = 100.0 / 112.0
    bx = lambda x: 160 + (x - 160) * k
    c.shadow(24, 100, 18, 2, 100)
    c.box(8, 34, 40, 99, hexc('e6e2d6'), hexc('6d6c64'))
    back, wall_l = hexc('a9b6b8'), hexc('dfe8e8')
    MILK = hexc('f2efe4')
    c.rect(ox0, oy0, ox1, oy1, back)                                      # the back wall
    for y in range(oy0, oy1 + 1):                                         # the inner left wall
        c.hline(ox0, int(round(bx(ox0))), y, wall_l if (y // 3) % 5 else shade(wall_l, 0.95))
    c.hline(ox0, ox1, oy0, shade(back, 0.8))
    c.rect(int(bx(ox0)) + 2, oy0 + 1, int(bx(ox0)) + 8, oy0 + 2, hexc('fff4c8'))   # the light
    for sy in (52, 67, 82):                                               # glass shelves, from above
        for y in range(sy - 5, sy + 1):
            c.hline(ox0, ox1, y, hexc('dfeaea') if y < sy else hexc('b9c8c8'))
        c.hline(ox0, ox1, sy, hexc('8a9a9c'))
        c.line(ox0, sy, int(bx(ox0)), sy - 5, hexc('c0cccc'))
    def jar(x, base, w, h, col, lid):                                      # a jar / tub with a body
        c.rect(x, base - h, x + w, base, col)
        c.vline(x, base - h, base, shade(col, 1.15)); c.vline(x + w, base - h, base, shade(col, 0.7))
        c.hline(x, x + w, base - h, lid); c.hline(x + 1, x + w - 1, base - h - 1, shade(lid, 1.1))
    # TOP SHELF — pickles at the back left, a butter tub at the back, jam at the front right
    jar(13, 49, 3, 5, hexc('7a8a3a'), hexc('b9b0a0'))
    jar(20, 48, 6, 3, hexc('ece6d4'), hexc('d9c24a'))
    jar(31, 52, 3, 4, hexc('b0453a'), hexc('d9c24a'))
    # MIDDLE SHELF — last night's leftovers under cling film at the front, wine lying at the back
    c.ellipse(16, 67, 5, 1.2, hexc('e6e0cc'))
    c.ellipse(16, 65.5, 3.5, 1.8, hexc('a86a3a')); c.put(14, 65, hexc('c9a06a'))
    c.line(12, 66, 20, 64, hexc('f4f8f8'))                                 # the film's shine
    c.rect(24, 60, 33, 62, hexc('3a5a3a')); c.rect(34, 61, 36, 61, hexc('3a5a3a'))          # the wine bottle, on its side
    c.hline(24, 33, 60, hexc('5a7a5a')); c.rect(25, 61, 28, 61, hexc('e6ddc8'))
    # BOTTOM SHELF — the milk: a carton knocked over, its cap end at the front, milk pooled + dripping
    c.rect(11, 78, 19, 81, MILK); c.hline(11, 19, 78, hexc('fbf8f0'))
    c.rect(14, 78, 16, 81, hexc('4e6ea0'))                                 # its blue band
    c.rect(10, 79, 10, 80, hexc('d9d2c0')); c.put(9, 80, hexc('4e6ea0'))  # the spout, open
    c.ellipse(15, 82, 5, 1, MILK); c.hline(12, 20, 82, MILK)                # the milk across the glass
    c.put(16, 83, MILK)                                                    # hanging off the lip
    PX.anim(16, 84, 'drip', fall=11, color='f2efe4')
    jar(27, 79, 7, 5, hexc('f4f0e4'), hexc('c0453a'))                      # a takeaway carton at the back
    c.put(29, 76, hexc('c0453a')); c.put(31, 76, hexc('c0453a'))
    jar(21, 82, 3, 3, hexc('9aa3a8'), hexc('7a8a5a'))                      # a tub, gone green
    c.put(22, 78, hexc('8a9a5a'))
    # the fridge floor: a crisper on the right (lettuce, a tomato); on the left the milk has pooled
    # and run out over the sill
    c.rect(23, 89, 37, 96, hexc('b9c8c8')); c.hline(23, 37, 89, hexc('dfeaea'))
    K.sphere(c, 28.0, 93.0, 2.9, 2.6, hexc('7a9a4a'), gloss=True); K.sphere(c, 33.5, 93.6, 1.9, 1.9, hexc('c0453a'), gloss=True); K.sphere(c, 36.0, 94.0, 1.4, 1.5, hexc('c0453a'))
    c.hline(11, 22, 96, MILK); c.hline(12, 20, 95, shade(MILK, 0.92))
    c.vline(15, 97, 99, MILK); c.vline(16, 97, 98, shade(MILK, 0.9))        # over the sill


# The fridge's front plane AFTER setback + the -3 move (measured off the render: x 5..37, y 42..107).
# The open door is drawn in TRUE perspective about that plane (owner round 34: "the fridge door is
# lacking proportion") — see door_quad / pixlib.quad_cols. It is hinged on the front-right edge,
# full fridge width, swung 145 degrees (any wider and its free edge runs into the window box): its free edge is NEARER the camera, so it is taller and lower.
FRIDGE_FRONT = (45, 77, 42, 107)
FRIDGE_DOOR_ANGLE = 145.0


def _d_fridge_door(c):
    import pixlib as PX
    x0, x1, yt, yb = FRIDGE_FRONT
    quad = PX.door_quad(x1, yt, yb, x1 - x0, FRIDGE_DOOR_ANGLE, front_d=8)
    n = quad['n']
    Hs = 66
    src = PX.Canvas(w=n, h=Hs, bg=(0, 0, 0, 0))
    face, edge = hexc('d8d4c8'), hexc('8a8678')
    src.rect(0, 0, n - 1, Hs - 1, face)
    src.vline(n - 1, 0, Hs - 1, edge)                                     # the free edge's lip
    src.hline(0, n - 1, 0, hexc('eceadf')); src.hline(0, n - 1, Hs - 1, shade(face, 0.8))
    src.vline(0, 0, Hs - 1, shade(face, 0.85))                            # the hinge side
    w = n - 2
    def bin_(sy):                                                          # a shelf ledge, lit on top
        src.rect(1, sy, w, sy + 2, hexc('b9b5a8')); src.hline(1, w, sy, hexc('d9d5c8'))
        src.hline(1, w, sy + 3, shade(face, 0.72))
    # the egg tray at the top: a row of eggs in their cups
    for i in range(3):
        ex = 3 + i * max(2, (w - 4) // 3 + 1)
        for (dx, dy, k) in ((0, 0, 1.12), (-1, 1, 1.06), (0, 1, 1.2), (1, 1, 0.94), (-1, 2, 1.0), (0, 2, 1.04), (1, 2, 0.84), (0, 3, 0.86), (-1, 3, 0.9)):      # an egg, small end up
            src.put(ex + dx, 7 + dy, shade(hexc('e6d2ae'), k))
    bin_(13)
    kx = 2                                                                  # ketchup + mustard on the shelf
    src.rect(kx, 21, kx + 2, 29, hexc('b0453a')); src.put(kx + 1, 20, hexc('f4f0e4')); src.put(kx, 22, hexc('d8625a'))
    src.rect(kx + 4, 24, kx + 5, 29, hexc('d9b43a')); src.hline(kx + 4, kx + 5, 23, hexc('7a5a36'))
    bin_(30)
    src.rect(2, 38, 4, 49, hexc('e88a3a')); src.poly([(2, 38), (3, 36), (4, 38)], hexc('f0a860'))   # orange juice
    src.rect(6, 41, 7, 49, hexc('5a3422')); src.put(6, 40, hexc('b0453a'))                         # brown sauce
    bin_(50)
    PX.quad_cols(c, src, quad)


def _d_run(c):
    # the counter run with a sink full of dishes and a microwave
    base_units(c, 100, 232, 72, (hexc('e6e2d6'), hexc('f0ece2'), hexc('c9c5b8'), hexc('6d6c64')),
               hexc('6a6a66'), hexc('3a3a38'), doors=6, open_door=4)


def _d_on_the_run(c, shift):
    """On the student's worktop: a steel sink with the washing-up still IN it (two plates and a bowl standing in the water), a pan and a mug on the drainer, the microwave, a box of cereal, a tin."""
    import furn_embed as FE
    import props3d as P3
    tf = PX.TopFace(72, shift)
    split = steel_sink(c, tf, 124, 160, tap_h=10)
    foot = tf.row(0.30)
    wash = Canvas(bg=(0, 0, 0, 0), seed=12)                                                      # what stands in the basin, on a layer of its own: its feet are under the water
    for (x, rim, dy) in ((129, hexc('8aa0b8'), 0), (134, hexc('b0453a'), 0)):                   # two plates on edge, one half behind the other
        P3.plate_up(wash, tf.x_at(x, foot), foot + dy, 9, rim=rim, china=hexc('e6ddc8'))
    x = tf.x_at(143, foot)
    K.cyl(wash, x, foot - 10, foot, 4.6, hexc('8a9094'), ry=1.5, cap=True, inner=hexc('34383a'), gloss=True)      # a stock pot left to soak, a band and two ears
    wash.hline(x - 4, x + 3, foot - 6, hexc('6a7072')); wash.put(x - 6, foot - 8, hexc('5a6062')); wash.put(x + 5, foot - 8, hexc('4a5052'))
    wash.hline(x - 6, x - 5, foot - 7, hexc('7a8082')); wash.hline(x + 4, x + 5, foot - 7, hexc('4a5052'))
    for y in range(foot - 13, foot + 2):
        for xx in range(tf.x_at(124, foot), tf.x_at(split, foot) + 3):
            q = wash.px[xx, y]
            if q[3]:
                c.put(xx, y, mix(q, hexc('4c5852'), 0.70) if y >= foot - 1 else q)               # the waterline
    c.hline(tf.x_at(124, tf.rows(0.10)[-1]), tf.x_at(split, tf.rows(0.10)[-1]), tf.rows(0.10)[-1], shade(STEEL, 1.24))      # the near rim, in front of all of it
    y = tf.row(0.42)
    P3.saucepan(c, tf.x_at(split + 6, y), y, 4.6, 6, hexc('8a9094'), handle=1)
    y = tf.row(0.45)
    FE.lay(c, 'microwave', 'black', tf.x_at(173, y), y, floor=False, opens='anchor_kitchen_microwave')      # (left of the R window box, x 204)
    x = tf.x_at(108, y)
    K.slab(c, x, y - 9, x + 6, y, hexc('c9a24a'), d=2, inset=1)                                 # cereal: a tall box, its band and its bowl
    c.rect(x + 1, y - 7, x + 5, y - 5, hexc('b0453a')); c.rect(x + 2, y - 3, x + 4, y - 2, hexc('f0e8d0'))
    F.tin(c, tf.x_at(120, y), y, 3, 6, hexc('b4b8b4'), label=hexc('4e7aa0'), handle=False)


def _d_rest(c):
    # the camping table out in the room: a kettle, mugs, an ashtray (240 px module: it stands in front of the counter's left end, 28 px right of where it was)
    import furn_embed as FE
    import furn_kitchen as FK
    FE.lay(c, 'table_kitchen', 'camping', 94, 119, override=dict(draw=lambda cc, ox, oy, p: FK.table_kitchen(cc, ox, oy, dict(p, seat=False))))      # (its chair has no room between two step-up spots)
    _d_rest_floor(c)


def _d_rest_floor(c):
    # two pizza boxes on the floor against the wall, between the counter and the bins (owner round 17:
    # the old stack of four with its lid up against the wall clipped the counter and looked messy) —
    # flat square boxes seen from above, a grease ring through the top lid
    import props3d
    PX.swap(c, 'anchor_kitchen_pizza_boxes', lambda l, t: props3d.pizza_boxes(l, 230, 249, 109, d=8, n=2, lean=-6, opened=t))      # searched, the top one's lid goes back
    F.bin_bag(c, 255, 105, 22, 24, seed=11)                                    # standing out on the floor
    F.bin_bag(c, 267, 106, 14, 16, seed=5)
    F.bare_bulb(c, 160, 26)

D_ANCHORS = [('anchor_centre_fridge', 61, 60, 'bp'), ('anchor_kitchen_camp_table', 116, 95, ''),
             ('anchor_kitchen_dishes', 146, 70, 'bp'), ('anchor_kitchen_student_cupboard', 186, 84, 'bp'),
             ('anchor_kitchen_microwave', 184, 64, 'bp'), ('anchor_kitchen_pizza_boxes', 236, 99, 'bp'), ('anchor_kitchen_kettle', 104, 94, ''),
             ('anchor_right_trashcan', 257, 90, 'bp')]


# ============================================================================================
# E — the hoarder
# ============================================================================================
E_WALL = hexc('b8a888')


def e_wall(c):
    F.wall_plain(c, E_WALL, hexc('8a7a5e'), hexc('4a3a2a'), texture=hexc('a89878'))
    c.rect(0, 60, 319, 93, hexc('c9b894'))                                      # old tiles, nicotine yellow
    for y in range(60, 94, 8):
        c.hline(0, 319, y, hexc('a89878'))
    for x in range(0, 320, 8):
        c.vline(x, 60, 93, hexc('a89878'))
    c.dither(0, 6, 319, 30, hexc('8a7a4a', 60), 0.3, pattern='random')          # smoke-stained ceiling line


def e_decor(c):
    # (owner round 17: the pinned clippings + red string read as a conspiracy board; round 47i: the event is
    # brand new, so nothing here is about it) the notes of someone who keeps everything: a note for whoever
    # feeds the cat, the gas bill, the calendar crossed off to the day it stopped, a reminder to ring the vet
    F.note(c, 100, 24, ['CAT', 'FOOD', 'TUES'], fix='tape')
    F.note(c, 126, 24, ['PAY', 'GAS', 'BILL'], paper=hexc('e4dcc4'))
    F.calendar(c, 152, 24)
    F.note(c, 178, 30, ['RING', 'VET'], paper=hexc('e4dcc4'))              # (240 px module: all of them left of the R window box, x 204)


@persp
def e_floor(c):
    F.floor_lino(c, hexc('8a7a5e'), hexc('a08e6e'), size=16)


def e_furniture(c):
    # WITH DEPTH (owner round 14): the counter run + cooker, the newspaper stacks
    _e_on_the_run(c, setback(c, _e_run, depth=7, top=71, x_range=(99, 211), rake=1.0, plain_side=True))
    setback(c, _e_stacks, depth=4, rake=1.0, x_range=(46, 102))
    _e_rest(c)


def _e_run(c):
    # the old cooker + a counter buried in stuff, against the wall
    base_units(c, 100, 182, 72, (hexc('d6cfb8'), hexc('e6e0cc'), hexc('b9b29a'), hexc('5e584a')),
               hexc('8a8270'), hexc('4a4638'), doors=4, open_door=2)
    cooker(c, 184, 72, hexc('e6e0cc'), hexc('c9c2b1'), hexc('5e584a'))


def _e_on_the_run(c, shift):
    """What the hoarder keeps ON the worktop (tins, jars and cartons, some at the wall, some nearer: drawn with the run they were cut in two at its front edge), and a pile of pans on the
    old cooker's hob: the biggest at the bottom, one IN another (left of the R window box)."""
    import props3d as P3
    tf = PX.TopFace(71, shift)
    def stand(cc, x, h, t, kind, col):
        y = tf.row(t) + 1
        x = tf.x_at(x, y)
        w = {'packet': 8, 'can': 7, 'jar': 6}[kind]
        cc.shadow(x + w / 2.0 + 0.5, y, w / 2.0 + 1.5, 1.2, 90)
        L = K.Layer(cc)
        if kind == 'packet':
            P3.packet(L.c, x, y, w, h, hexc(col))
        elif kind == 'can':
            P3.can(L.c, x + 3.5, y, 3.5, h, hexc(col))
        else:
            P3.jar(L.c, x + 3.0, y, 3.0, h, hexc(col), lid=hexc('b84a3a') if h > 10 else hexc('c8a050'))
        L.flush()
    for it in ((125, 17, 0.75, 'packet', 'd8cfb4'), (110, 13, 0.75, 'jar', 'c9a24a'), (141, 12, 0.75, 'can', '5f7896'), (160, 11, 0.7, 'packet', 'b84a3a'), (102, 10, 0.4, 'can', 'c9b86a'),
               (117, 9, 0.35, 'can', 'b0453a'), (172, 11, 0.45, 'jar', '8a4a2a')):
        stand(c, *it)
    PX.part(c, 'anchor_kitchen_buried_counter', lambda l: stand(l, 149, 8, 0.3, 'can', '7a8a5a'))
    y = tf.row(0.4)
    x = tf.x_at(195, y)
    P3.saucepan(c, x, y, 7.0, 5, hexc('7a6a58'), handle=-1)
    P3.saucepan(c, x + 1, y - 5, 5.4, 4, hexc('5e564c'), handle=1)
    P3.saucepan(c, x, y - 9, 4.2, 4, hexc('8a7a66'), handle=-1)


def _e_stacks(c):
    # newspaper stacks along the left wall
    import props3d as P3
    for k, (x, h) in enumerate(((48, 40), (66, 52), (84, 30))):
        c.shadow(x + 8, 99, 10, 1, 110)
        L = K.Layer(c)
        P3.paper_stack(L.c, x, 99, 16, h, seed=21 + k)
        L.flush()


def _e_rest(c):
    # a stack slid off the pile: newspapers FANNED across the floor at its foot, print showing (a flat
    # slab read as planks — owner round 14)
    import props3d as P3
    for i, (sx, sy, skew) in enumerate(((105, 111, -4), (87, 113, 2), (106, 118, -2))):
        P3.paper_lying(c, sx, sy, 20, 6, skew, hexc('d8cfb4') if i % 2 else hexc('cfc6aa'), seed=i + 2)
    # a table out in the room buried in plastic carrier bags + cat food tins
    F.table_front(c, 214, 274, 96, 121, F.WOOD, depth=5)
    for k, (x, col) in enumerate(((222, hexc('e6e0cc')), (235, hexc('c0453a')), (248, hexc('e6e0cc')))):
        P3.carrier_bag(c, x, 99, w=13, h=(11, 12, 10)[k], col=col, seed=k + 1)
    PX.part(c, 'anchor_kitchen_bag_table', lambda l: P3.carrier_bag(l, 262, 99, w=12, h=11, col=hexc('4e6ea0'), seed=4))
    # (round 18: nine tins in a perfect row read as a pattern) cat food tins under the table: a
    # stack, two by it, one rolled over on its side
    tin_c, lab = hexc('b9bfc1'), hexc('c9763a')
    for (x, base) in ((228, 120), (228, 115), (236, 120)):
        F.tin(c, x, base, 3, 4, tin_c, label=lab, handle=False)
    F.tin(c, 244, 121, 3, 4, tin_c, label=hexc('4e7aa0'), handle=False)
    PX.part(c, 'anchor_kitchen_cat_tins', lambda l: P3.tin_lying(l, 251, 121, r=2, n=7, label=hexc('4e7aa0'), lid=False))
    # a cat bowl by the cooker, a cat nowhere to be seen
    P3.pet_bowl(c, 169, 113)                                                 # (clear of the spots where the player steps up to the cupboard and the cooker)
    F.bare_bulb(c, 262, 24)

E_ANCHORS = [('anchor_kitchen_paper_stacks', 72, 70, 'bp'), ('anchor_kitchen_toppled_papers', 106, 112, ''),
             ('anchor_kitchen_buried_counter', 140, 80, 'bp'), ('anchor_centre_oven', 197, 88, 'bp'),
             ('anchor_kitchen_bag_table', 250, 92, ''), ('anchor_kitchen_cat_tins', 234, 116, '')]


VARIANTS = {
    'b': ('kitchen_b', 34, (b_wall, b_decor, b_floor, b_furniture), B_ANCHORS),
    'c': ('kitchen_c', 35, (c_wall, c_decor, c_floor, c_furniture), C_ANCHORS),
    'd': ('kitchen_d', 36, (d_wall, d_decor, d_floor, d_furniture), D_ANCHORS),
    'e': ('kitchen_e', 37, (e_wall, e_decor, e_floor, e_furniture), E_ANCHORS),
}


# which wall's window box each variant keeps bare (the other wall may carry tall furniture): docs/MODULE_WIDTH.md
WINDOW_SIDE = {'b': 'L', 'c': 'R', 'd': 'R', 'e': 'R'}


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
        finish_module(name, 'kitchen', seed, bare, floor, build, anchors, window=WINDOW_SIDE.get(v, 'LR'))

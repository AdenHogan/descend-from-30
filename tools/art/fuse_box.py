#!/usr/bin/env python3
"""The maintenance room's FUSE BOX (owner 2026-12-07: "I'm not fond of how fuses look in the fuse box. I'd like
them to look more designed and maybe add some crackles of electricity to show they are powering things up").

Before: a flat grey cabinet with a black panel, and three flat colour bars laid over it by room.gd. Now one DESIGNED
object, drawn once here and read by everything that shows it (one drawing per thing):

  paint_box(c, steel, steel_dk, steel_lt)   the cabinet, painted into assets/rooms/maintenance.png by maintenance.py:
        a bevelled steel case with corner screws, a hazard plate (a bolt in a triangle) and a stencilled LIFT plate, a
        recessed board with three cream PORCELAIN fuse bases, each with a brass clip top and bottom, an engraved number
        and a pilot-lamp socket, copper busbars along the top and bottom with a wire to every clip, and the door hanging
        open with the circuit card taped inside it.  The holders are EMPTY here: the live layer puts the fuses in.
  build_sheet()                             assets/rooms/fuse_box_fx.png — the live layer's frames: the CARTRIDGE FUSE (the same
        glass, zig-zag wire and brass caps as the inventory icon, tools/art/item_icons.fuse) cold / standing by (an ember) /
        hot (white-hot wire, a warm glass, flickering), a bloom for each, and the three pilot lamps (dark / amber / green).
  fuse_box.json                             every coordinate the runtime needs (slots, lamps, clip terminals, busbars, frames),
        so scripts/fuse_box_fx.gd reads the numbers from here and none are written twice.

The electricity itself (arcs along the glass, jumps between the busbar and the clips, sparks) is drawn pixel by pixel at
run time by scripts/fuse_box_fx.gd — it is different every time, which a baked frame cannot be.

Run:  python3 tools/art/fuse_box.py            (maintenance.py calls paint_box; run that to refresh the room)
Out:  assets/rooms/fuse_box_fx.png, assets/rooms/fuse_box.json
"""
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image
from pixlib import Canvas, hexc, mix, shade

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT_SHEET = os.path.join(ROOT, 'assets', 'rooms', 'fuse_box_fx.png')
OUT_JSON = os.path.join(ROOT, 'assets', 'rooms', 'fuse_box.json')

# --- geometry (maintenance-canvas local px; local (0,0) = world (97,208)) ---------------------------------------------
BOX = (192, 58, 238, 108)            # the cabinet, inclusive: 47 wide (centre x 215 = room.gd _FUSE_BOX_X 312), 51 tall
OPENING = (196, 70, 234, 103)        # the recessed board
SLOT_CX = (203, 215, 227)            # the three holders' centres; each base is 11 wide (cx-5 .. cx+5), y 78..99
BASE_Y = (80, 101)
FUSE_W, FUSE_H = 7, 14               # the cartridge: caps 7 wide, glass 5; 3 + 8 + 3 tall
FUSE_TOP = 84                        # its top row when seated (y 84..97), between the clips
LAMP_CY = 74                         # the pilot lamps' centre row
LAMP_DX = 3                          # a lamp sits this far right of the holder's centre (the engraved number is to its left)
BUS_TOP_Y = (78, 79)                 # the copper busbars
BUS_BOT_Y = 102
PAD = 4                              # the fuse frames carry this much room round the cartridge for the bloom
LAMP_W, LAMP_H, LAMP_PAD = 5, 4, 3

# --- palette --------------------------------------------------------------------------------------------------------
GLASS = hexc('a9d8e8')               # == tools/art/item_icons.fuse(): glass, wire, brass caps
WIRE_COLD = hexc('4d5359')
BRASS = hexc('b8914a')
BRASS_HI, BRASS_DK, BRASS_DEEP = hexc('e2c470'), hexc('7e5f2c'), hexc('4a3818')
GLASS_LT, GLASS_MID, GLASS_DK = hexc('cfe8f0'), hexc('6e9aac'), hexc('34596a')
GLASS_WARM = hexc('f4b868')
PORC, PORC_HI, PORC_DK, PORC_DEEP = hexc('b4ac95'), hexc('d3ccb6'), hexc('877f6c'), hexc('5c5546')
NICKEL, NICKEL_HI, NICKEL_DK, NICKEL_DEEP = hexc('9aa0a4'), hexc('d0d5d8'), hexc('646a6e'), hexc('3a3f43')   # the spring clips (brass caps sit in them)
WELL, WELL_DK = hexc('1a1410'), hexc('0e0a08')
BOARD, BOARD_DK, BOARD_LT = hexc('23282c'), hexc('15181b'), hexc('2f353a')
COPPER, COPPER_HI, COPPER_DK = hexc('c27a48'), hexc('e6a572'), hexc('7e4a2a')
CREAM, CREAM_DK, INK = hexc('e6e0cc'), hexc('b8b29a'), hexc('26262a')
HAZ, HAZ_DK = hexc('d9b43a'), hexc('9a7c20')
STEEL_SH = hexc('2f3438')
STEEL_HI = hexc('a9afb3')
RUST = hexc('6e4a34')
HOT_CORE, HOT_MID, HOT_OUT = hexc('fff4d2'), hexc('ffb45a'), hexc('e0702a')
LAMP_OFF, LAMP_OFF_HI = hexc('1b2a22'), hexc('3a5446')
LAMP_AMBER, LAMP_AMBER_HI = hexc('ffb23a'), hexc('ffe3a0')
LAMP_GREEN, LAMP_GREEN_HI = hexc('4fe878'), hexc('c4ffd2')
BEZEL, BEZEL_HI = hexc('2a2e32'), hexc('565c62')

# A 3 x 5 stencil for the engraved numbers and the LIFT plate (rows top to bottom, '#' = ink).
FONT = {
    '1': ('.#.', '##.', '.#.', '.#.', '###'),
    '2': ('##.', '..#', '.#.', '#..', '###'),
    '3': ('##.', '..#', '.#.', '..#', '##.'),
    'L': ('#..', '#..', '#..', '#..', '###'),
    'I': ('###', '.#.', '.#.', '.#.', '###'),
    'F': ('###', '#..', '##.', '#..', '#..'),
    'T': ('###', '.#.', '.#.', '.#.', '.#.'),
}


def _glyph(c, x, y, ch, col):
    for ry, row in enumerate(FONT[ch]):
        for rx, v in enumerate(row):
            if v == '#':
                c.put(x + rx, y + ry, col)


def _screw(c, x, y, steel):
    """A round-head screw, 3 x 3: lit top-left, a slot across it, a shadow bottom-right."""
    c.rect(x, y, x + 2, y + 2, steel['mid'])
    c.put(x, y, steel['hi'])
    c.put(x + 2, y + 2, steel['dk'])
    c.put(x + 1, y + 1, steel['sh'])
    c.put(x + 2, y, steel['dk'])


def _steel(c, steel, steel_dk, steel_lt):
    return {'mid': steel, 'dk': steel_dk, 'lt': steel_lt, 'hi': STEEL_HI, 'sh': STEEL_SH}


# --- the cabinet --------------------------------------------------------------------------------------------------------
# The hazard plate: a yellow square with a black bolt (9 x 9). '#' ink, 'y' yellow, 'd' shaded yellow.
HAZARD = (
    '#########',
    '#yyyyyyy#',
    '#yyy##yy#',
    '#yy##yyy#',
    '#y#####y#',
    '#yyy##yy#',
    '#yy##yyy#',
    '#yy#yyyd#',
    '#########',
)


def paint_box(c, steel_mid, steel_dk, steel_lt):
    s = _steel(c, steel_mid, steel_dk, steel_lt)
    x0, y0, x1, y1 = BOX
    ox0, oy0, ox1, oy1 = OPENING
    cx = (x0 + x1) // 2

    # the wall shadow: the case stands off the blockwork by a couple of pixels
    for k, a in ((3, 38), (2, 58), (1, 80)):
        c.rect(x0 + k, y0 + k, x1 + k, y1 + k, (20, 16, 14, a))
    # the conduit's gland where the pipe comes down into the lid (the pipe itself is painted by maintenance.pipes)
    c.rect(cx - 3, y0 - 3, cx + 3, y0 - 1, steel_dk)
    c.hline(cx - 3, cx + 3, y0 - 3, steel_lt)
    c.vline(cx - 3, y0 - 3, y0 - 1, s['hi'])
    c.hline(cx - 3, cx + 3, y0 - 1, STEEL_SH)

    # the case: lit top and left, shaded bottom and right, a dark outline all round
    c.rect(x0, y0, x1, y1, steel_mid)
    c.hline(x0, x1, y0, STEEL_SH)
    c.hline(x0, x1, y1, STEEL_SH)
    c.vline(x0, y0, y1, STEEL_SH)
    c.vline(x1, y0, y1, STEEL_SH)
    c.hline(x0 + 1, x1 - 1, y0 + 1, s['hi'])
    c.vline(x0 + 1, y0 + 1, y1 - 1, steel_lt)
    c.hline(x0 + 2, x1 - 1, y0 + 2, steel_lt)
    c.vline(x1 - 1, y0 + 2, y1 - 1, steel_dk)
    c.hline(x0 + 2, x1 - 1, y1 - 1, steel_dk)
    c.hline(x0 + 3, x1 - 2, y1 - 2, shade(steel_mid, 0.88))
    # pressed-in panel lines above and below the opening (a folded sheet, not a block)
    c.hline(x0 + 3, x1 - 3, oy0 - 1, steel_dk)
    c.hline(x0 + 3, x1 - 3, oy0 - 2, steel_lt)
    c.hline(x0 + 3, x1 - 3, oy1 + 1, steel_lt)
    c.hline(x0 + 3, x1 - 3, oy1 + 2, steel_dk)
    # screws in the four corners
    for (sx, sy) in ((x0 + 3, y0 + 3), (x1 - 5, y0 + 3), (x0 + 3, y1 - 5), (x1 - 5, y1 - 5)):
        _screw(c, sx, sy, s)

    # header: the hazard plate at the left, the LIFT plate at the right
    hx, hy = x0 + 7, y0 + 2
    for ry, row in enumerate(HAZARD):
        for rx, v in enumerate(row):
            col = {'#': INK, 'y': HAZ, 'd': HAZ_DK}[v]
            c.put(hx + rx, hy + ry, col)
    px0, py0 = x1 - 23, y0 + 3
    c.rect(px0, py0, px0 + 18, py0 + 6, CREAM)
    c.hline(px0, px0 + 18, py0, CREAM_DK)
    c.vline(px0 + 18, py0, py0 + 6, CREAM_DK)
    c.hline(px0, px0 + 18, py0 + 6, CREAM_DK)
    c.put(px0, py0, steel_dk)
    for i, ch in enumerate('LIFT'):
        _glyph(c, px0 + 3 + i * 4, py0 + 1, ch, INK)

    # the recess: a deep lip on the top and left (light falls from upper left), a lit lip along the bottom
    c.rect(ox0, oy0, ox1, oy1, BOARD)
    c.hline(ox0, ox1, oy0, BOARD_DK)
    c.hline(ox0, ox1, oy0 + 1, BOARD_DK)
    c.vline(ox0, oy0, oy1, BOARD_DK)
    c.vline(ox0 + 1, oy0 + 2, oy1, shade(BOARD, 0.78))
    c.hline(ox0 + 1, ox1, oy1, steel_lt)
    c.vline(ox1, oy0 + 2, oy1 - 1, steel_dk)
    for (mx, my) in ((ox0 + 3, oy1 - 3), (ox1 - 3, oy1 - 3)):
        c.put(mx, my, BOARD_DK)                                      # the board's mounting holes, along the foot

    # busbars: copper, along the top and the bottom of the holders
    bx0, bx1 = SLOT_CX[0] - 5, SLOT_CX[2] + 5
    c.hline(bx0, bx1, BUS_TOP_Y[0], COPPER_HI)
    c.hline(bx0, bx1, BUS_TOP_Y[1], COPPER)
    c.hline(bx0 + 1, bx1, BUS_TOP_Y[1] + 1, shade(BOARD, 0.6))        # its shadow on the board
    c.hline(bx0, bx1, BUS_BOT_Y, COPPER_DK)

    for n, cxs in enumerate(SLOT_CX):
        _holder(c, cxs, n + 1, s)
        _lamp_socket(c, cxs + LAMP_DX)
        _glyph(c, cxs - 5, LAMP_CY - 2, str(n + 1), CREAM_DK)        # the engraved number, light paint on the board

    _door(c, s)
    _wear(c, s)


def _holder(c, cx, n, s):
    """A porcelain fuse base: a nickel spring clip at each end of an empty, recessed well, wired to the busbars."""
    x0, x1 = cx - 5, cx + 5
    y0, y1 = BASE_Y
    c.rect(x0, y0, x1, y1, PORC)
    c.hline(x0, x1, y0, PORC_HI)
    c.vline(x0, y0, y1, PORC_HI)
    c.vline(x1, y0 + 1, y1, PORC_DK)
    c.hline(x0 + 1, x1, y1, PORC_DK)
    c.put(x1, y1, PORC_DEEP)
    c.vline(x1 - 1, y0 + 2, y1 - 1, shade(PORC, 0.94))
    for (gx, gy) in ((x0 + 2, y0 + 1), (x1 - 3, y1 - 1)):
        c.put(gx, gy, PORC_DK)                                       # glaze crazing
    # the well the cartridge stands in
    wy0, wy1 = FUSE_TOP, FUSE_TOP + FUSE_H - 1
    c.rect(cx - 4, wy0, cx + 4, wy1, WELL)
    c.hline(cx - 4, cx + 4, wy0, WELL_DK)
    c.vline(cx - 4, wy0, wy1, WELL_DK)
    c.vline(cx + 4, wy0 + 1, wy1, shade(WELL, 1.5))
    c.hline(cx - 4, cx + 4, wy1, shade(WELL, 1.6))
    # the two clips; the wires run from the busbars to them
    _clip(c, cx, wy0 - 2, top=True)
    _clip(c, cx, wy1 + 1, top=False)
    c.vline(cx - 1, BUS_TOP_Y[1] + 1, wy0 - 3, hexc('8a2a24'))
    c.vline(cx, BUS_TOP_Y[1] + 1, wy0 - 3, INK)
    c.vline(cx, wy1 + 3, BUS_BOT_Y - 1, INK)


def _clip(c, cx, y, top):
    """A nickel spring clip, 9 wide and 2 tall, with a leg down (or up) either side where it holds the cap, and a brass screw."""
    c.rect(cx - 4, y, cx + 4, y + 1, NICKEL)
    c.hline(cx - 4, cx + 4, y if top else y + 1, NICKEL_HI if top else NICKEL_DK)
    c.hline(cx - 4, cx + 4, y + 1 if top else y, NICKEL_DK if top else NICKEL_HI)
    c.put(cx - 4, y, NICKEL_HI)
    c.put(cx + 4, y + 1, NICKEL_DEEP)
    c.put(cx + 2, y if top else y + 1, BRASS)                         # the terminal screw
    c.put(cx - 2, y if top else y + 1, BRASS_DK)
    for ly in range(FUSE_TOP if top else FUSE_TOP + FUSE_H - 3, (FUSE_TOP + 3) if top else (FUSE_TOP + FUSE_H)):
        c.put(cx - 4, ly, NICKEL_HI if ly == (FUSE_TOP if top else FUSE_TOP + FUSE_H - 3) else NICKEL)    # the spring legs
        c.put(cx + 4, ly, NICKEL_DK)


def _lamp_socket(c, cx):
    """The pilot lamp's socket: a dark bezel with an unlit lens; the live layer lights it."""
    x0, y0 = cx - LAMP_W // 2, LAMP_CY - LAMP_H // 2
    c.rect(x0, y0, x0 + LAMP_W - 1, y0 + LAMP_H - 1, BEZEL)
    c.hline(x0, x0 + LAMP_W - 1, y0, BEZEL_HI)
    c.vline(x0, y0, y0 + LAMP_H - 1, BEZEL_HI)
    c.rect(x0 + 1, y0 + 1, x0 + LAMP_W - 2, y0 + LAMP_H - 2, LAMP_OFF)
    c.put(x0 + 1, y0 + 1, LAMP_OFF_HI)


def _door(c, s):
    """The door, hanging open on the right: foreshortened, hinge barrels down its edge, the circuit card inside."""
    x0, y0, x1, y1 = BOX
    dx = 11
    top0, top1 = y0 + 2, y0 + 7                                       # the hinge side is the full height; the far edge is pulled in
    bot0, bot1 = y1 - 2, y1 - 7
    c.poly([(x1, top0), (x1 + dx, top1), (x1 + dx, bot1), (x1, bot0)], s['mid'])
    for i in range(dx):                                               # shade across the door, light at the hinge, darker away from it
        t = i / float(dx)
        ytop = int(round(top0 + (top1 - top0) * t))
        ybot = int(round(bot0 + (bot1 - bot0) * t))
        c.vline(x1 + i, ytop, ybot, mix(s['lt'], s['dk'], t * 0.9))
    c.line(x1, top0, x1 + dx, top1, s['hi'])
    c.line(x1, bot0, x1 + dx, bot1, STEEL_SH)
    c.vline(x1 + dx, top1, bot1, STEEL_SH)
    # the circuit card taped to the inside of the door
    cy = (top0 + bot0) // 2 - 9
    c.rect(x1 + 3, cy, x1 + 8, cy + 14, CREAM)
    c.vline(x1 + 8, cy, cy + 14, CREAM_DK)
    for k in range(4):
        c.hline(x1 + 4, x1 + 6 + (k % 2), cy + 2 + k * 3, INK)
    c.put(x1 + 5, cy + 13, hexc('8a2a24'))
    c.vline(x1 + 3, cy, cy + 3, hexc('c8c2aa'))                       # tape
    # the latch lever on the free edge, and the hinge barrels
    c.rect(x1 + 9, (top0 + bot0) // 2 - 2, x1 + 10, (top0 + bot0) // 2 + 2, s['sh'])
    for hy in (y0 + 6, (y0 + y1) // 2, y1 - 6):
        c.rect(x1 - 1, hy - 1, x1 + 1, hy + 1, s['dk'])
        c.put(x1 - 1, hy - 1, s['hi'])


def _wear(c, s):
    """A worked-on box: chips, a rust streak under the lower screw, grime along the foot."""
    x0, y0, x1, y1 = BOX
    for (wx, wy) in ((x0 + 9, y0 + 14), (x0 + 30, y1 - 8), (x1 - 4, y0 + 20)):
        c.put(wx, wy, s['hi'])
        c.put(wx + 1, wy + 1, s['dk'])
    c.put(x1 - 4, y1 - 4, RUST)
    c.put(x1 - 4, y1 - 3, RUST)
    c.put(x1 - 4, y1 - 2, shade(RUST, 0.8))
    # the grime has its OWN random stream: drawing it from the canvas's would shift every random dither painted after the box (the floor, the frame)
    # and so move pixels all over the room that have nothing to do with the fuse box
    grime = random.Random(5301)
    for y in range(y1 - 3, y1 - 1):
        for x in range(x0 + 2, x1 - 2):
            if grime.random() < 0.22:
                c.put(x, y, STEEL_SH)


# --- the live frames --------------------------------------------------------------------------------------------------
def _glass_cols(h):
    return (mix(GLASS_LT, GLASS_WARM, 0.45 * h), mix(GLASS_MID, GLASS_WARM, 0.6 * h), mix(GLASS_DK, hexc('9a5a28'), 0.55 * h))


def fuse_frame(heat, flick=0):
    """One cartridge fuse on a (FUSE_W + 2 PAD) x (FUSE_H + 2 PAD) transparent card. heat 0 = cold, ~0.3 = standing by (an ember),
    1 = hot. `flick` shifts which wire pixels are white-hot, so a run of frames shimmers."""
    w, h = FUSE_W + 2 * PAD, FUSE_H + 2 * PAD
    c = Canvas(w=w, h=h)
    x, y = PAD, PAD                                                   # the cartridge's top-left
    lt, mid, dk = _glass_cols(heat)
    # glass body: 5 wide between the caps
    gx0, gx1, gy0, gy1 = x + 1, x + FUSE_W - 2, y + 3, y + FUSE_H - 4
    c.rect(gx0, gy0, gx1, gy1, mid)
    c.vline(gx0, gy0, gy1, lt)
    c.vline(gx1, gy0, gy1, dk)
    c.put(gx0, gy0, hexc('ffffff'))                                   # a glint
    c.put(gx0 + 1, gy0, lt)
    c.hline(gx0, gx1, gy1, mix(dk, WELL, 0.3))
    # the zig-zag wire, left / centre / right / centre …
    zz = (-1, 0, 1, 0, -1, 0, 1, 0)
    for k in range(gy1 - gy0 + 1):
        wx = x + 3 + zz[k % len(zz)]
        if heat <= 0.02:
            col = WIRE_COLD
        else:
            hot = (k + flick) % 2 == 0
            col = mix(HOT_OUT, HOT_CORE, 0.65 if hot else 0.0) if heat > 0.7 else mix(WIRE_COLD, HOT_OUT, heat * 1.1)
            if heat > 0.95 and (k + flick) % 3 == 0:
                col = HOT_CORE
        c.put(wx, gy0 + k, col)
        if heat > 0.7:
            c.put(wx - 1 if zz[k % len(zz)] >= 0 else wx + 1, gy0 + k, mix(mid, HOT_MID, 0.55))   # the glass round the wire glows
    # brass end caps, 7 wide x 3 tall: a cylinder, lit left, shaded right
    for cy0, lip in ((y, 'top'), (y + FUSE_H - 3, 'bottom')):
        c.rect(x, cy0, x + FUSE_W - 1, cy0 + 2, BRASS)
        c.vline(x, cy0, cy0 + 2, BRASS_HI)
        c.vline(x + 1, cy0, cy0 + 2, mix(BRASS, BRASS_HI, 0.5))
        c.vline(x + FUSE_W - 1, cy0, cy0 + 2, BRASS_DK)
        c.vline(x + FUSE_W - 2, cy0, cy0 + 2, mix(BRASS, BRASS_DK, 0.5))
        c.hline(x, x + FUSE_W - 1, cy0 + (0 if lip == 'top' else 2), BRASS_DK if lip == 'top' else BRASS_DEEP)
        if lip == 'top':
            c.hline(x + 1, x + FUSE_W - 2, cy0 + 1, mix(BRASS, BRASS_HI, 0.4))
        else:
            c.hline(x + 1, x + FUSE_W - 2, cy0 + 1, BRASS)
    c.put(x, y, (0, 0, 0, 0))
    c.put(x + FUSE_W - 1, y, (0, 0, 0, 0))
    c.put(x, y + FUSE_H - 1, (0, 0, 0, 0))
    c.put(x + FUSE_W - 1, y + FUSE_H - 1, (0, 0, 0, 0))
    if heat > 0.5:                                                    # the caps catch the glow
        c.put(x + 2, y + 2, mix(BRASS_HI, HOT_MID, 0.4))
    return c.img


def bloom_frame(strength):
    """A warm halo for the fuse, drawn ADDITIVELY over it by the runtime: soft, in two or three steps of alpha."""
    w, h = FUSE_W + 2 * PAD, FUSE_H + 2 * PAD
    c = Canvas(w=w, h=h)
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    for yy in range(h):
        for xx in range(w):
            d = (((xx - cx) / (FUSE_W / 2.0 + 2.6)) ** 2 + ((yy - cy) / (FUSE_H / 2.0 + 2.2)) ** 2) ** 0.5
            if d >= 1.0:
                continue
            a = int(255 * strength * (1.0 - d) ** 1.4)
            if a > 0:
                c.put(xx, yy, (255, 150, 60, a))
    return c.img


def lamp_frame(kind):
    """A pilot lamp's lens (LAMP_W - 2 by LAMP_H - 2 pixels inside its bezel) on a card with room for the bloom: off / amber / green."""
    w, h = LAMP_W + 2 * LAMP_PAD, LAMP_H + 2 * LAMP_PAD
    c = Canvas(w=w, h=h)
    x0, y0 = LAMP_PAD, LAMP_PAD
    base, hi = {'off': (LAMP_OFF, LAMP_OFF_HI), 'amber': (LAMP_AMBER, LAMP_AMBER_HI), 'green': (LAMP_GREEN, LAMP_GREEN_HI)}[kind]
    c.rect(x0 + 1, y0 + 1, x0 + LAMP_W - 2, y0 + LAMP_H - 2, base)
    c.put(x0 + 1, y0 + 1, hi)
    if kind != 'off':
        c.put(x0 + 2, y0 + 1, mix(base, hi, 0.5))
        col = (base[0], base[1], base[2])
        for yy in range(h):                                           # its bloom, a few steps of alpha round the bezel
            for xx in range(w):
                if x0 + 1 <= xx <= x0 + LAMP_W - 2 and y0 + 1 <= yy <= y0 + LAMP_H - 2:
                    continue
                d = max(abs(xx - (x0 + LAMP_W / 2.0 - 0.5)) / (LAMP_W / 2.0 + 1.5), abs(yy - (y0 + LAMP_H / 2.0 - 0.5)) / (LAMP_H / 2.0 + 1.5))
                if d < 1.0:
                    c.put(xx, yy, col + (int(150 * (1.0 - d) ** 1.5),))
    return c.img


FRAMES = (
    ('fuse_cold',   lambda: fuse_frame(0.0)),
    ('fuse_ember_0', lambda: fuse_frame(0.34, 0)),
    ('fuse_ember_1', lambda: fuse_frame(0.40, 1)),
    ('fuse_hot_0',  lambda: fuse_frame(1.0, 0)),
    ('fuse_hot_1',  lambda: fuse_frame(1.0, 1)),
    ('fuse_hot_2',  lambda: fuse_frame(1.0, 2)),
    ('fuse_flash',  lambda: fuse_frame(1.0, 0)),                       # recoloured white by the runtime (modulate)
    ('bloom_ember', lambda: bloom_frame(0.30)),
    ('bloom_hot',   lambda: bloom_frame(0.62)),
    ('lamp_off',    lambda: lamp_frame('off')),
    ('lamp_amber',  lambda: lamp_frame('amber')),
    ('lamp_green',  lambda: lamp_frame('green')),
)


def build_sheet():
    """Lay the frames out in one row-wrapped sheet; returns (image, {name: [x, y, w, h]})."""
    imgs = [(n, f()) for n, f in FRAMES]
    cols = 6
    cell_w = max(i.width for _, i in imgs)
    cell_h = max(i.height for _, i in imgs)
    rows = (len(imgs) + cols - 1) // cols
    sheet = Image.new('RGBA', (cell_w * cols, cell_h * rows), (0, 0, 0, 0))
    rects = {}
    for k, (n, im) in enumerate(imgs):
        gx, gy = (k % cols) * cell_w, (k // cols) * cell_h
        sheet.paste(im, (gx, gy))
        rects[n] = [gx, gy, im.width, im.height]
    return sheet, rects


def geometry():
    """Everything the runtime needs, in the maintenance canvas's local px (the room adds MAINTENANCE_ART_POS)."""
    slots = []
    for n, cx in enumerate(SLOT_CX):
        y0, y1 = BASE_Y
        slots.append({
            'n': n + 1,
            'cx': cx,
            'fuse': [cx - FUSE_W // 2 - PAD, FUSE_TOP - PAD],             # top-left of the fuse card (cartridge + PAD each side)
            'lamp': [cx + LAMP_DX - LAMP_W // 2 - LAMP_PAD, LAMP_CY - LAMP_H // 2 - LAMP_PAD],
            'clip_top': [cx, FUSE_TOP - 2],                               # the clips' top rows: where the electricity jumps from / to
            'clip_bot': [cx, FUSE_TOP + FUSE_H],
            'bus_top': [cx, BUS_TOP_Y[1]],
            'glass': [cx, FUSE_TOP + 3, FUSE_TOP + FUSE_H - 4],           # x, first and last glass row
        })
    return {
        'box': list(BOX), 'opening': list(OPENING), 'pad': PAD, 'lamp_pad': LAMP_PAD,
        'fuse_size': [FUSE_W, FUSE_H], 'lamp_size': [LAMP_W, LAMP_H],
        'bus_top': [SLOT_CX[0] - 5, SLOT_CX[2] + 5, BUS_TOP_Y[0]],
        'bus_bot': [SLOT_CX[0] - 5, SLOT_CX[2] + 5, BUS_BOT_Y],
        'slots': slots,
    }


def build_all():
    """-> (sheet image, geometry dict incl. frames): exactly what write() puts on disk."""
    sheet, rects = build_sheet()
    g = geometry()
    g['frames'] = rects
    g['lift_box'] = list(LIFT_BOX[:2])
    return sheet, g


# --- the maintenance worker's box ----------------------------------------------------------------------------------------
LIFT_BOX = (184, 51, 251, 143)       # what is cut out for the corridor (scripts/lift_panel.gd lays it so that x 188 is the lift's frame and y 154 the feet line)
OUT_LIFT = os.path.join(ROOT, 'assets', 'rooms', 'lift_box.png')


def build_lift_box():
    """The same cabinet on the corridor's wall (quest 004), wired into the lift's frame by hand: a conduit off its top, and three loose wires out of its foot into a hole he has made."""
    c = Canvas(w=416, h=176)
    st, dk, lt = hexc('6a7074'), hexc('4a5054'), hexc('8a9094')      # maintenance.py's STEEL three
    x0, y0, x1, y1 = BOX
    cx = (x0 + x1) // 2
    # the conduit: down into the lid's gland, along to the frame
    for k, col in enumerate((lt, st, dk)):
        c.hline(LIFT_BOX[0], cx + 1 - k, y0 - 6 + k, col)
        c.vline(cx + 1 - k if k else cx + 1, y0 - 6 + k, y0 - 3, dk if k == 0 else (st if k == 1 else lt))
    c.hline(LIFT_BOX[0], cx - 2, y0 - 3, (20, 16, 14, 70))
    for sx in (189, 203):                                            # its saddles
        c.vline(sx, y0 - 7, y0 - 3, st)
        c.put(sx, y0 - 7, lt)
    paint_box(c, st, dk, lt)
    # the hole in the wall by the frame, and what he has pulled out of it
    c.rect(184, 114, 189, 121, WELL)
    c.hline(184, 189, 114, WELL_DK)
    c.hline(184, 189, 121, hexc('8a7f6a'))
    for (px, py) in ((190, 116), (190, 119), (185, 122), (188, 122), (183, 118)):
        c.put(px, py, hexc('a89c84'))
    for k, (sx, sag, col) in enumerate(((198, 9, '9a3428'), (203, 13, 'c9a03a'), (208, 18, '3f6a8c'))):
        col = hexc(col)
        ex, ey = 189, 116 + k * 2
        n = 40
        last = None
        for i in range(n + 1):                                       # a hanging wire: straight down out of the case, then across
            t = i / float(n)
            x = sx + (ex - sx) * t * t
            y = (y1 + 1) + (ey - y1 - 1) * t + sag * 4 * t * (1 - t) * 0.55
            p = (int(round(x)), int(round(y)))
            if p != last:
                c.put(p[0] + 1, p[1] + 1, (16, 12, 10, 90))
                c.put(p[0], p[1], shade(col, 1.18) if i % 7 == 1 else col)
            last = p
        c.put(sx, y1 + 1, INK)
    return c.img.crop((LIFT_BOX[0], LIFT_BOX[1], LIFT_BOX[2] + 1, LIFT_BOX[3] + 1))


def check():
    """The gate: the committed sheet and JSON are what this file draws (stale = the live fuses laid over the wrong cabinet)."""
    sheet, g = build_all()
    bad = []
    if not os.path.exists(OUT_SHEET) or Image.open(OUT_SHEET).convert('RGBA').tobytes() != sheet.tobytes():
        bad.append(os.path.relpath(OUT_SHEET, ROOT))
    if not os.path.exists(OUT_LIFT) or Image.open(OUT_LIFT).convert('RGBA').tobytes() != build_lift_box().tobytes():
        bad.append(os.path.relpath(OUT_LIFT, ROOT))
    try:
        with open(OUT_JSON) as f:
            on_disk = json.load(f)
    except (OSError, ValueError):
        on_disk = None
    if on_disk != json.loads(json.dumps(g)):
        bad.append(os.path.relpath(OUT_JSON, ROOT))
    if bad:
        print('FUSEBOX: out of date: ' + ', '.join(bad))
        return 1
    print('fuse box live layer current')
    return 0


def write():
    sheet, rects = build_sheet()
    os.makedirs(os.path.dirname(OUT_SHEET), exist_ok=True)
    sheet.save(OUT_SHEET)
    build_lift_box().save(OUT_LIFT)
    g = geometry()
    g['frames'] = rects
    g['lift_box'] = list(LIFT_BOX[:2])
    with open(OUT_JSON, 'w') as f:
        json.dump(g, f, indent=1, sort_keys=True)
        f.write('\n')
    print('wrote', os.path.relpath(OUT_SHEET, ROOT), sheet.size, 'and', os.path.relpath(OUT_JSON, ROOT))


if __name__ == '__main__':
    if '--check' in sys.argv:
        sys.exit(check())
    write()

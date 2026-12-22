#!/usr/bin/env python3
"""The maintenance room's SPRINKLER panel (docs/FIRE_SUPPRESSION.md): the second thing in the room that takes a fuse.

A red-enamelled steel case beside the lift's grey one, fed by a red water main that drops from the ceiling pipes: a pressure gauge, a pilot lamp, ONE porcelain fuse base (the fuse box's
own holder and the same cartridge, so a player who knows one reads the other: tools/art/fuse_box.py), a water-drop plate and a brass stop valve on the pipe below.
One strip of two frames (assets/rooms/sprinkler_panel.png): 0 = idle (empty base, lamp dark, needle resting), 1 = flooding (the fuse in and white hot, lamp green, needle over).

Run:  python3 tools/art/sprinkler_panel.py [--check]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image
import fuse_box as fb
from pixlib import Canvas, hexc, mix, shade

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'rooms', 'sprinkler_panel.png')
FW, FH = 42, 92                       # a frame; its top edge hangs from the ceiling pipes
CASE = (6, 36, 35, 83)                # inclusive
CX = (CASE[0] + CASE[2]) // 2
RED, RED_LT, RED_HI, RED_DK, RED_SH = hexc('9c2f26'), hexc('b9463a'), hexc('d97a66'), hexc('6d1f1a'), hexc('3c1210')
DIAL, DIAL_DK = hexc('e6e0cc'), hexc('b8b29a')
# the plate: a drop of water (a word would be three pixels wide a letter)
WATER, WATER_HI, WATER_DK = hexc('2f7fb0'), hexc('8fd0ea'), hexc('1c5276')
DROP = ('..#..', '..#..', '.###.', '#o##d', '#o##d', '.#dd.')
GAUGE = (CX - 6, 47)


def pipe(c, x, y0, y1):
    for dx, col in enumerate((RED_DK, RED_LT, RED_HI, RED, RED_DK)):
        c.vline(x - 2 + dx, y0, y1, col)


def collar(c, x, y):
    c.rect(x - 4, y, x + 4, y + 3, RED)
    c.hline(x - 4, x + 4, y, RED_HI)
    c.hline(x - 4, x + 4, y + 3, RED_SH)
    c.vline(x + 4, y + 1, y + 2, RED_DK)
    c.put(x - 2, y + 1, RED_LT)
    c.put(x + 2, y + 2, RED_DK)


def frame(flooding):
    c = Canvas(FW, FH, seed=30)
    x0, y0, x1, y1 = CASE
    # the main, down the wall behind the case and out under it to the stop valve
    c.vline(CX + 3, 2, y0, (20, 16, 14, 70))
    pipe(c, CX, 0, y0)
    collar(c, CX, 8)
    collar(c, CX, y0 - 5)
    # the case: off the wall (its shadow), lit top and left, shaded bottom and right, a folded lip round the opening
    for k, a in ((3, 38), (2, 58), (1, 80)):
        c.rect(x0 + k, y0 + k, x1 + k, y1 + k, (20, 16, 14, a))
    c.rect(x0, y0, x1, y1, RED)
    for y in range(y0 + 2, y1):                                                         # enamel: a slow fall of light down the face
        c.hline(x0 + 2, x1 - 2, y, mix(RED_LT, RED, min(1.0, (y - y0) / 20.0)))
    for (a, b, y, col) in ((x0, x1, y0, RED_SH), (x0, x1, y1, RED_SH), (x0 + 1, x1 - 1, y0 + 1, RED_HI), (x0 + 1, x1 - 1, y1 - 1, RED_DK)):
        c.hline(a, b, y, col)
    c.vline(x0, y0, y1, RED_SH)
    c.vline(x1, y0, y1, RED_SH)
    c.vline(x0 + 1, y0 + 2, y1 - 1, RED_LT)
    c.vline(x1 - 1, y0 + 2, y1 - 1, RED_DK)
    s = fb._steel(c, fb.NICKEL, fb.NICKEL_DK, fb.NICKEL_HI)
    for (sx, sy) in ((x0 + 2, y0 + 2), (x1 - 4, y0 + 2), (x0 + 2, y1 - 4), (x1 - 4, y1 - 4)):
        fb._screw(c, sx, sy, s)
    for (px, py, n) in ((x0 + 3, y1 - 7, 3), (x1 - 3, y0 + 12, 2), (x0 + 9, y0 + 1, 2)):    # chipped enamel, bare steel and a run of rust
        for i in range(n):
            c.put(px + (i % 2), py + i, fb.STEEL_SH if i % 2 else fb.RUST)
    # the pressure gauge: a brass bezel, a cream dial, a red quarter, the needle
    gx, gy = GAUGE
    c.ellipse(gx + 1, gy + 1, 6, 6, (20, 10, 8, 110))
    c.ellipse(gx, gy, 6, 6, fb.BRASS_DK)
    c.ellipse(gx, gy, 5, 5, fb.BRASS_HI)
    c.ellipse(gx, gy, 4, 4, DIAL)
    for (dx, dy) in ((3, 2), (2, 3), (1, 4), (3, 1)):
        c.put(gx + dx, gy + dy, DIAL_DK)
    for (dx, dy) in ((3, -1), (3, 0), (2, -2)):
        c.put(gx + dx, gy + dy, RED_LT)
    end = (gx + 3, gy - 2) if flooding else (gx - 2, gy + 2)
    c.line(gx, gy, end[0], end[1], fb.INK)
    c.put(gx, gy, fb.BRASS_DK)
    # the plate and the pilot lamp, right of the dial
    c.rect(CX + 2, y0 + 5, CX + 14 - 1, y0 + 11, fb.CREAM)
    c.hline(CX + 2, CX + 13, y0 + 11, fb.CREAM_DK)
    for ry, row in enumerate(DROP):
        for rx, v in enumerate(row):
            if v != '.':
                c.put(CX + 5 + rx, y0 + 5 + ry, {'#': WATER, 'o': WATER_HI, 'd': WATER_DK}[v])
    lx, ly = CX + 5, y0 + 13
    c.rect(lx, ly, lx + 4, ly + 3, fb.BEZEL)
    c.hline(lx, lx + 4, ly, fb.BEZEL_HI)
    c.rect(lx + 1, ly + 1, lx + 3, ly + 2, fb.LAMP_GREEN if flooding else fb.LAMP_OFF)
    c.put(lx + 1, ly + 1, fb.LAMP_GREEN_HI if flooding else fb.LAMP_OFF_HI)
    # the recess and its one fuse base: the fuse box's own holder, moved here
    hx0, hx1 = CX - 8, CX + 8
    c.rect(hx0, y0 + 19, hx1, y1 - 3, fb.BOARD)
    c.hline(hx0, hx1, y0 + 19, fb.BOARD_DK)
    c.vline(hx0, y0 + 19, y1 - 3, fb.BOARD_DK)
    c.hline(hx0, hx1, y1 - 3, RED_HI)
    c.vline(hx1, y0 + 20, y1 - 4, RED_DK)
    h = Canvas(60, 120)
    fb._holder(h, 30, 1, s)
    base = h.img.crop((24, fb.BASE_Y[0], 37, fb.BASE_Y[1] + 1))
    c.img.alpha_composite(base, (CX - 6, y0 + 22))
    if flooding:
        c.img.alpha_composite(fb.fuse_frame(1.0, 0), (CX - fb.FUSE_W // 2 - fb.PAD, y0 + 22 + fb.FUSE_TOP - fb.BASE_Y[0] - fb.PAD))
    # the outlet below, with a brass stop valve
    pipe(c, CX, y1 + 1, FH - 1)
    c.rect(CX - 6, y1 + 3, CX + 6, y1 + 4, fb.BRASS)
    c.hline(CX - 6, CX + 6, y1 + 3, fb.BRASS_HI)
    c.hline(CX - 6, CX + 6, y1 + 5, fb.BRASS_DEEP)
    return c.img


def build():
    out = Image.new('RGBA', (FW * 2, FH), (0, 0, 0, 0))
    out.paste(frame(False), (0, 0))
    out.paste(frame(True), (FW, 0))
    return out


if __name__ == '__main__':
    img = build()
    if '--check' in sys.argv:
        if not os.path.exists(OUT) or Image.open(OUT).convert('RGBA').tobytes() != img.tobytes():
            print('SPRINKLER: out of date: ' + os.path.relpath(OUT, ROOT))
            sys.exit(1)
        print('sprinkler panel current')
    else:
        img.save(OUT)
        print('wrote', os.path.relpath(OUT, ROOT), img.size)

#!/usr/bin/env python3
"""The foot of the opening's tower: the stone ground floor, its two windows, the front doors under their awning (round 59).

The path ends here and so does the running person, so it is what the eye is led to - and it was the plainest thing in the picture: grey slabs without
relief, a crack in the glass that read as a stick man, a black hole for a door. Now: dressed stone in courses, each block with its lit edge and its
joint; a pair of panelled doors with glass in them under a fanlight; a striped awning that hangs and is lit; a lantern on each side.

The three runs, one day (CLAUDE.md "Context"): in the MORNING it is an ordinary front door, both windows whole and the lobby's lamps on behind them.
By the AFTERNOON the doors are shut and stopped up from INSIDE - planks and a chair against the glass, which is what the person outside is hammering
on; one window is broken in, the other boarded today. By NIGHT the glass is out of the doors, the awning hangs in rags, one lantern is still lit.

Coordinates: y0 = the row the ground floor begins on (LOBBY_Y), 32 rows down to the ground; x from BX0 to BX1.
"""
import math

from pixlib import hexc, mix, shade

STONE = [hexc(h) for h in ('55534f', '6f6c66', '88847b', '9c978b', 'b1ab9d', 'cbc4b3', 'e2dbc8')]
WOOD = [hexc(h) for h in ('20140f', '3a251a', '553726', '724c33', '936545')]
GLASS = [hexc(h) for h in ('1f2836', '2f3d52', '465a75', '6a83a0', '9ab4cb', 'd2e2ec')]
WARM = [hexc(h) for h in ('5a3a22', '8f6032', 'cd9648', 'f0c36a', 'ffe6a6')]
BRASS = [hexc(h) for h in ('6e5226', 'b48c3e', 'e6c976')]
IRON = [hexc(h) for h in ('14171c', '232830', '363d48', '56606e')]
BOARD = [hexc(h) for h in ('4b3522', '6e5236', '94714a', 'b89468')]
GREEN = [hexc(h) for h in ('16302a', '1f463b', '2d6151', '3f7d69')]
CREAM = [hexc(h) for h in ('8f8567', 'bdb28f', 'e0d6b4', 'f6efd6')]
DARK = hexc('0e0c12')
BLOOD = [hexc(h) for h in ('32090d', '4b0f13', '6a181b')]


def jig(a, b, seed):
    h = (int(a) * 374761393 + int(b) * 668265263 + int(seed) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFFFF) / 4294967296.0


def lanterns(BX0, BX1, y0, run):
    """[{x, y, w, h}] of the lit glass of the two wall lanterns: kept bright by the time-of-day pass."""
    cx = (BX0 + BX1) // 2
    sides = {1: (), 2: (-1, 1), 3: (1,)}[run]
    return [{'x': cx + s * 17 - 1, 'y': y0 + 12, 'w': 3, 'h': 4} for s in sides]


def draw(c, BX0, BX1, y0, run):
    y1 = y0 + 31
    stone(c, BX0, BX1, y0, y1)
    window(c, BX0 + 11, y0 + 9, run, 'broken' if run >= 2 else 'whole', 1)
    window(c, BX1 - 34, y0 + 9, run, 'boarded' if run >= 2 else 'whole', 2)
    doors(c, (BX0 + BX1) // 2, y0, y1, run)
    awning(c, (BX0 + BX1) // 2, y0, run)
    for s in (-1, 1):
        lantern(c, (BX0 + BX1) // 2 + s * 17, y0 + 10, run == 2 or (run == 3 and s > 0))


def stone(c, x0, x1, y0, y1):
    """Dressed stone: a string course along the top, five courses of blocks with their own tone, lit edge and shaded joint, a plinth."""
    for y in range(y0, y1 + 1):
        r = y - y0
        for x in range(x0, x1 + 1):
            if r == 0:
                t = STONE[6]
            elif r == 1:
                t = STONE[4]
            elif r == 2:
                t = STONE[1]                                            # the string course's own shadow
            elif r >= 28:
                t = STONE[5] if r == 28 else (STONE[2] if r < 31 else STONE[1])      # the plinth: a lit ledge, a face in shade
                if r in (29, 30) and (x - x0) % 22 == 9:
                    t = STONE[1]
            else:
                course = (r - 3) // 5
                f = (r - 3) % 5
                shift = 8 if course % 2 else 0
                b = (x - x0 + shift) // 16
                u = (x - x0 + shift) % 16
                v = 3 + (1 if jig(b, course, 11) > 0.72 else 0) - (1 if jig(b, course, 13) > 0.80 else 0)
                t = STONE[v]
                if f == 0:
                    t = STONE[min(6, v + 1)]                            # the block's top edge in the light
                elif f == 4 or u == 15:
                    t = STONE[1]                                        # its joint
                elif u == 0:
                    t = mix(STONE[v], STONE[min(6, v + 1)], 0.6)
                elif jig(x, y, 17) > 0.93:
                    t = STONE[v - 1]                                    # pitting
            c.put(x, y, t)
        for k in range(6):                                              # the corners: round to the light on the left, out of it on the right
            c.put(x0 + k, y, shade(c.px[x0 + k, y], 1.14 - 0.02 * k))
            c.put(x1 - k, y, shade(c.px[x1 - k, y], 0.66 + 0.05 * k))


def window(c, x, y, run, state, seed):
    """A lobby window, 23 x 14 of glass in three lights, in a stone surround with a sill. state: whole / broken / boarded."""
    w, h = 23, 14
    c.rect(x - 2, y - 2, x + w + 1, y - 1, STONE[5])                      # the lintel, the jambs, the sill and its shadow
    c.hline(x - 2, x + w + 1, y - 2, STONE[6])
    c.hline(x - 1, x + w, y - 1, STONE[3])
    c.rect(x + 10, y - 3, x + 12, y - 1, STONE[6])                        # keystone
    c.vline(x + 12, y - 3, y - 1, STONE[4])
    c.vline(x - 1, y, y + h - 1, STONE[4])
    c.vline(x + w, y, y + h - 1, STONE[6])
    c.rect(x - 2, y + h, x + w + 1, y + h + 1, STONE[5])
    c.hline(x - 2, x + w + 1, y + h, STONE[6])
    c.hline(x - 1, x + w + 1, y + h + 2, STONE[1])
    room = {1: 0.55, 2: 0.0, 3: 0.0}[run]                                 # how much of the lobby's lamplight is behind the glass
    lamp = (x + (11 if seed == 1 else 11), y + 5)
    for yy in range(h):
        for xx in range(w):
            sky = 0.75 - yy / float(h) * 0.9 + 0.10 * math.sin(xx * 0.5 + seed)     # it mirrors the sky at the top, the hedges at the foot
            t = GLASS[max(0, min(4, int(1.2 + sky * 2.6)))]
            if yy >= h - 4 - int(1.6 * jig((xx + 3) // 3, seed, 19)):
                t = mix(GLASS[1], GREEN[1], 0.5)
            d = math.hypot((x + xx - lamp[0]) / 6.5, (y + yy - lamp[1]) / 5.5)
            if room and d < 1.0:
                t = mix(t, WARM[2 if d > 0.6 else 3], room * (0.55 if d > 0.6 else 0.95))
            if (xx + yy * 1.4) % 15 < 2.4 and yy < h - 2:                   # the glass itself catches the light
                t = mix(t, GLASS[5], 0.38)
            c.put(x + xx, y + yy, t)
    if room:                                                              # a table lamp in the middle light, curtains tied back at the sides: an ordinary lobby
        c.hline(lamp[0] - 1, lamp[0] + 1, lamp[1] - 1, WARM[4])
        c.hline(lamp[0] - 2, lamp[0] + 2, lamp[1], WARM[4])
        c.hline(lamp[0] - 2, lamp[0] + 2, lamp[1] + 1, WARM[3])
        c.vline(lamp[0], lamp[1] + 2, lamp[1] + 4, BRASS[1])
        c.hline(lamp[0] - 1, lamp[0] + 1, lamp[1] + 5, BRASS[0])
        c.hline(x + 8, x + 14, lamp[1] + 6, WOOD[3])
        c.hline(x + 8, x + 14, lamp[1] + 7, WOOD[1])
    if room or state == 'boarded':
        for yy in range(1, h):
            n = 4 if yy < 5 else (3 if yy < 8 else (2 if yy < 10 else 3))
            for k in range(n):
                t = (CREAM[2], CREAM[1], CREAM[0], CREAM[1])[k]
                c.put(x + 1 + k, y + yy, mix(t, GLASS[2], 0.28))
                c.put(x + w - 2 - k, y + yy, mix((CREAM[1], CREAM[2], CREAM[1], CREAM[0])[k], GLASS[1], 0.34))
    if state == 'broken':
        # knocked in: a ragged hole, black inside, teeth of glass still in the putty, two long cracks running out to the frame
        hole = {3: (10, 13), 4: (8, 15), 5: (7, 15), 6: (6, 17), 7: (6, 18), 8: (7, 18), 9: (5, 17), 10: (7, 16), 11: (8, 18), 12: (7, 19), 13: (6, 19)}
        if run == 3:
            hole = {1: (8, 12), 2: (5, 14), 3: (4, 16), 4: (2, 17), 5: (2, 19), 6: (1, 19), 7: (2, 20), 8: (1, 21), 9: (2, 20), 10: (1, 20), 11: (2, 21), 12: (1, 21), 13: (0, 21)}
        for yy, (a, b) in hole.items():
            for xx in range(a, b + 1):
                c.put(x + xx, y + yy, DARK if xx > a + 1 or yy < 4 else GLASS[0])
            c.put(x + a, y + yy, GLASS[5] if jig(yy, 3, 23) > 0.35 else GLASS[3])        # the broken edge catches the light
            c.put(x + b, y + yy, GLASS[3])
        if run == 2:
            for pts in (((15, 4), (18, 2), (22, 1)), ((6, 6), (3, 5), (0, 2)), ((17, 9), (20, 10), (22, 12))):
                for (p, q) in zip(pts[:-1], pts[1:]):
                    c.line(x + p[0], y + p[1], x + q[0], y + q[1], GLASS[4])
        c.line(x + 12, y + 8, x + 15, y + 13, shade(CREAM[1], 0.7))                       # a curtain sucked out through it
        c.line(x + 13, y + 8, x + 16, y + 13, shade(CREAM[1], 0.5))
        c.vline(x + 15, y + h, y + h + 3, CREAM[1])
        c.vline(x + 16, y + h, y + h + 2, CREAM[0])
        if run == 3:
            c.hline(x + 5, x + 9, y + h, BLOOD[2])
            c.vline(x + 6, y + h + 1, y + h + 4, BLOOD[1])
            c.vline(x + 8, y + h + 1, y + h + 2, BLOOD[1])
    mull = WOOD[1] if state != 'broken' else WOOD[0]
    for xx in (7, 15):                                                    # the mullions and the frame
        if state == 'broken' and xx == 15:
            c.vline(x + xx, y, y + 3, mull)
            continue
        c.vline(x + xx, y, y + h - 1, mull)
    c.hline(x, x + w - 1, y, WOOD[1])
    c.vline(x, y, y + h - 1, WOOD[2])
    c.vline(x + w - 1, y, y + h - 1, WOOD[1])
    if state == 'boarded':
        # nailed over it today, whatever came to hand: every board its own length, its own lean
        for i, (yy, a, b, lean, thick) in enumerate(((1, -2, 21, 1, 3), (5, 1, 25, -1, 3), (9, -3, 23, 1, 3))):
            if run == 3 and i == 1:                                         # one nail has gone: it hangs from the other end
                for k in range(15):
                    for q in range(3):
                        c.put(x + 22 - q - int(k * 0.35), y + 4 + k, BOARD[(3, 2, 1)[q]])
                c.put(x + 21, y + 5, IRON[0])
                continue
            for xx in range(a, b + 1):
                yb = y + yy + int(round(lean * (xx - a) / float(b - a)))
                for q in range(thick):
                    t = BOARD[3] if q == 0 else (BOARD[2] if q < thick - 1 else BOARD[1])
                    if q == 1 and jig(xx // 3, i, 29) > 0.72:
                        t = BOARD[1]
                    c.put(x + xx, yb + q, t)
                c.put(x + xx, yb + thick, shade(c.px[x + xx, yb + thick], 0.55))         # it stands off the glass: a line of shade under it
            for nx in (a + 2, b - 2):
                yb = y + yy + int(round(lean * (nx - a) / float(b - a)))
                c.put(x + nx, yb + 1, IRON[0])


def doors(c, cx, y0, y1, run):
    """The front doors: two leaves of dark wood with tall panes over a kicking panel, a fanlight over them, brass handles, a stone surround, two steps."""
    dx0, dx1 = cx - 12, cx + 12
    top = y0 + 8
    c.rect(dx0 - 3, y0 + 4, dx1 + 3, y1, STONE[4])                          # the surround: a pilaster each side
    for s, x in ((-1, dx0 - 3), (1, dx1 + 1)):
        c.vline(x, y0 + 4, y1, STONE[6] if s < 0 else STONE[5])
        c.vline(x + 1, y0 + 4, y1, STONE[5] if s < 0 else STONE[4])
        c.vline(x + 2, y0 + 4, y1, STONE[3] if s < 0 else STONE[1])
        c.rect(x, y1 - 4, x + 2, y1, STONE[3])
        c.hline(x, x + 2, y1 - 5, STONE[6])
    c.rect(dx0, y0 + 4, dx1, y1 - 2, WOOD[1])
    lobby = {1: (WARM[1], WARM[2], WARM[3]), 2: (hexc('241c20'), hexc('33272a'), hexc('46352f')), 3: (DARK, hexc('17131a'), hexc('221a1f'))}[run]
    # the fanlight: a low band of glass with glazing bars that fan out
    for y in range(top, top + 3):
        for x in range(dx0 + 1, dx1):
            c.put(x, y, lobby[2] if run == 1 else (GLASS[2] if run == 2 else lobby[1]))
    for x in range(dx0 + 1, dx1, 4):
        c.vline(x + (0 if x < cx else 1), top, top + 2, WOOD[1])
    c.hline(dx0, dx1, top + 3, WOOD[3])
    c.hline(dx0, dx1, top + 4, WOOD[0])
    # the two leaves
    for s in (-1, 1):
        a, b = (dx0, cx - 1) if s < 0 else (cx + 1, dx1)
        c.rect(a, top + 5, b, y1 - 3, WOOD[2])
        c.vline(a, top + 5, y1 - 3, WOOD[3] if s < 0 else WOOD[2])
        c.vline(b, top + 5, y1 - 3, WOOD[1])
        for (p0, p1) in ((a + 2, a + 5), (a + 7, b - 2)):                    # two tall panes a leaf
            for y in range(top + 6, y1 - 8):
                for x in range(p0, p1 + 1):
                    f = (y - top - 6) / float(y1 - 14 - top)
                    t = lobby[2] if f < 0.35 else (lobby[1] if f < 0.75 else lobby[0])
                    if run < 3 and (x + y) % 9 < 2:                          # the glass over it
                        t = mix(t, GLASS[5], 0.30 if run == 1 else 0.24)
                    c.put(x, y, t)
            c.hline(p0, p1, top + 5, WOOD[0])
            c.hline(p0, p1, y1 - 8, WOOD[3])
        c.rect(a + 2, y1 - 6, b - 2, y1 - 4, WOOD[1])                         # the kicking panel, sunk
        c.hline(a + 2, b - 2, y1 - 4, WOOD[3])
        hx = cx - 2 if s < 0 else cx + 2                                     # brass pulls by the meeting edge
        c.vline(hx, top + 11, top + 14, BRASS[1])
        c.put(hx, top + 11, BRASS[2])
    c.vline(cx, top + 5, y1 - 3, WOOD[0])
    if run >= 2:
        stopped_up(c, cx, dx0, dx1, top, y1, run)
    # the step, worn in the middle, and the one below it
    c.hline(dx0 - 4, dx1 + 4, y1 - 2, STONE[6])
    c.hline(dx0 - 4, dx1 + 4, y1 - 1, STONE[4])
    c.hline(cx - 5, cx + 5, y1 - 2, STONE[5])
    c.hline(dx0 - 6, dx1 + 6, y1, STONE[5])
    c.put(dx1 + 4, y1 - 1, STONE[2])


def stopped_up(c, cx, dx0, dx1, top, y1, run):
    """What is piled against the doors from INSIDE, seen through their glass: boards wedged across, the back of a chair, by night a fridge as well.
    It is drawn only on the panes, so the doors stay in front of it."""
    panes = [(dx0 + 2, dx0 + 5), (dx0 + 7, cx - 3), (cx + 3, cx + 6), (cx + 8, dx1 - 2)]

    def through(x, y, t):
        if top + 6 <= y <= y1 - 9 and any(a <= x <= b for (a, b) in panes):
            c.put(x, y, t)
    for (yy, lean) in ((8, 2), (13, -1)):                                     # the boards
        for x in range(dx0, dx1 + 1):
            yb = top + yy + int(round(lean * (x - dx0) / 24.0))
            for q in range(3):
                through(x, yb + q, (BOARD[2], BOARD[1], BOARD[0])[q])
    if run == 2:                                                              # a chair's back against the left leaf
        for x in range(dx0 + 2, dx0 + 9):
            through(x, top + 10, WOOD[4])
            through(x, top + 11, WOOD[3])
        for x in (dx0 + 2, dx0 + 5, dx0 + 8):
            for y in range(top + 10, y1 - 8):
                through(x, y, WOOD[3])
        for (x, y) in ((cx + 9, top + 7), (cx + 10, top + 8), (cx + 9, top + 9), (cx + 11, top + 9), (cx + 8, top + 8), (cx + 10, top + 10)):
            through(x, y, GLASS[5])                                             # a pane starred where it was hit
    else:
        for x in range(cx + 3, dx1 - 1):                                       # the fridge, pale behind the right leaf
            for y in range(top + 9, y1 - 8):
                through(x, y, hexc('7d8894') if x < cx + 5 else hexc('59636f'))
        for (a, b) in panes:                                                    # no glass left but teeth round the edges
            for x in range(a, b + 1):
                if jig(x, 5, 31) > 0.45:
                    c.put(x, top + 6, GLASS[4])
                if jig(x, 7, 37) > 0.6:
                    c.put(x, y1 - 9, GLASS[3])
        for (x, y, n) in ((dx0 + 6, top + 9, 6), (cx - 1, top + 12, 7), (cx + 7, top + 10, 5), (dx1 - 1, top + 14, 4)):       # hands on the wood
            c.rect(x - 1, y, x, y + 1, BLOOD[2])
            c.vline(x, y + 2, y + n, BLOOD[1])


def awning(c, cx, y0, run):
    """A striped canvas awning on an iron frame: its slope in the light, its scalloped edge hanging in shade, a shadow under it. By night it is in rags."""
    dy = 0
    for r in range(0, 6):                                                     # the slope: narrow at the wall, wide at its front edge
        half = 21 + r * 0.7
        for x in range(int(math.ceil(cx - half)), int(math.floor(cx + half)) + 1):
            u = (x - cx) / half
            stripe = int(math.floor((u + 1.0) * 6.5 + 1e-6)) % 2
            t = (GREEN[2 if r < 4 else 1] if stripe == 0 else CREAM[2 if r < 4 else 1])
            if r == 0:
                t = GREEN[3] if stripe == 0 else CREAM[3]
            if x == int(math.floor(cx + half)):
                t = shade(t, 0.7)
            c.put(x, y0 + 1 + r + dy, t)
    half = 24.5
    for x in range(int(cx - half), int(cx + half) + 1):                          # the valance: each stripe ends in a rounded tongue
        u = (x - cx) / half
        k = (u + 1.0) * 6.5
        stripe = int(math.floor(k + 1e-6)) % 2
        f = k - math.floor(k)
        ln = 2 if 0.2 < f < 0.85 else 1
        for q in range(ln):
            c.put(x, y0 + 7 + q, shade(GREEN[1] if stripe == 0 else CREAM[1], 0.92 - 0.12 * q))
        c.put(x, y0 + 7 + ln, shade(c.px[x, y0 + 7 + ln], 0.52))                  # its shadow on what is behind it
        c.put(x, y0 + 8 + ln, shade(c.px[x, y0 + 8 + ln], 0.74))
    if run == 2:                                                                # torn at one corner: a strip hangs
        for q in range(4):
            c.put(cx + 20 + q // 2, y0 + 8 + q, CREAM[1])
            c.put(cx + 21 + q // 2, y0 + 8 + q, CREAM[0])
    if run == 3:
        for (a, b, r0, r1) in ((-15, -10, 2, 6), (4, 7, 3, 6), (14, 19, 1, 6)):     # holes, the wall dark through them
            for r in range(r0, r1 + 1):
                for x in range(cx + a + (r % 2), cx + b - (r // 3) % 2 + 1):
                    c.put(x, y0 + r, DARK if r > r0 else STONE[1])
        for (x, n, t) in ((-13, 6, CREAM[1]), (-12, 4, CREAM[0]), (6, 5, GREEN[1]), (17, 7, GREEN[1]), (18, 5, GREEN[0]), (22, 4, CREAM[0])):
            for q in range(n):
                c.put(cx + x + (q // 3), y0 + 7 + q, t)


def lantern(c, x, y, lit):
    """An iron lantern on a bracket beside the doors."""
    c.hline(x - 1, x + 1, y, IRON[2])
    c.hline(x - 2, x + 2, y + 1, IRON[1])
    c.rect(x - 1, y + 2, x + 1, y + 5, WARM[3] if lit else GLASS[3])
    c.vline(x, y + 2, y + 5, WARM[4] if lit else GLASS[4])
    if not lit:
        c.vline(x + 1, y + 2, y + 5, GLASS[2])
    c.hline(x - 1, x + 1, y + 6, IRON[1])
    c.put(x, y + 7, IRON[1])

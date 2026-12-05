#!/usr/bin/env python3
"""THE SEAM, as SHIPPED art (round 50u; the owner chose it from the round-50t concept sheets, `tools/art/enemy_concepts_b.py`, and asked for it to be wired in fully).

The flyer is a heavy black drop with a rift of colour-cycling light down its middle.  Closed, the rift is a hairline that crackles with lightning; near the player the two halves swing
apart (the thing gets WIDER), the inside shows somewhere bright, bolts leave it and rings spread from it - the shriek.  It is LIGHT, and the game gives it a real light to match
(scripts/enemy_zombie_flyer.gd): in a dark corridor it is the only lamp in the bay.

This module is the drawing; `tools/art/creatures.py` is the pipeline (it calls `body` / `glow` for the living poses, `death_body` / `death_glow` for the Death strip, `corpse` for Dead_Dead,
`slash_body` / `slash_glow` for the hazard it leaves, and writes the strips).  The same two-pass rule as the concept:
  1. the BODY (black, lit from the upper left, cut down the rift so the halves can part) goes through the usual grade / outline / rim passes;
  2. the LIGHT (the inside of the rift, lightning, rays, rings, glints, the drop at its point) is laid on AFTER them, on empty pixels only: an outline round a spark would be a dark halo.
Nothing here says WHAT is wrong with it or why (CLAUDE.md "Context" 4), and nothing may read as anatomy (CLAUDE.md rule 10): it is a drop of black with light in it, the light is cold and
saturated (never flesh), and what falls from its point is a bead of light.
"""
import math
import random
from contextlib import contextmanager

import people as P

SCALE = 1.5                              # drawn px per design px (the Seam is ~29 x 44 px closed; Joe is 80)
CANVAS_W, CANVAS_H = 76, 51              # design columns / rows of the cell it is drawn on: the shriek's rings reach right, the burst's spikes reach up
CELL_WIDE = 1.8                          # the strips' cell width as a multiple of its height (the rings are wide)
SEAM_CX, SEAM_CY = 30.0, 30.0            # where the body hangs in its cell (design px)

# the slash it leaves behind: its own strips, its own (smaller) cell
SLASH_W, SLASH_H = 40, 48                # design cols / rows
SLASH_CX, SLASH_CY = 20.0, 24.0          # the slash's middle
SLASH_LEN = 26.0                         # design rows from tip to tip
SLASH_FORM = ((0.30, 0.9), (0.58, 2.0), (0.84, 3.2), (1.0, 3.8))          # (length as a share of the full slash, its width in design px) while it forms
SLASH_LOOP = 6                           # frames of the standing slash (the colour makes one lap round them)
SLASH_FADE = (3.4, 2.8, 2.2, 1.6, 1.1, 0.6)                                 # its width as it thins: the tell that it is nearly gone
SLASH_FADE_BROKEN = (0.10, 0.22, 0.34, 0.46, 0.58, 0.70)                    # ...and how much of it has broken up (a share of its pixels missing)

# the palettes: the void body, and the light that is not the building's
def _rgb(h):
    return P.rgb(h)


def pal(m, d, dd, l):
    return {'m': _rgb(m), 'd': _rgb(d), 'dd': _rgb(dd), 'l': _rgb(l), 'll': (255, 255, 255, 255)}


def one(col):
    c = _rgb(col) if isinstance(col, str) else col
    return {k: c for k in ('m', 'd', 'dd', 'l', 'll')}


BODY = pal('1a1430', '100b22', '05030c', '342a5c')               # blacker than the first drawing (it read as a purple balloon): the body only takes the light
RAMPS = [                                                         # the three colours the light inside it cycles through: white-hot at the heart, dark at the edge (cold, saturated; never flesh)
    [(255, 255, 255, 255), (206, 250, 255, 255), (96, 224, 255, 255), (36, 138, 242, 255), (28, 58, 172, 255), (18, 18, 104, 255)],      # ice, cyan, blue
    [(255, 255, 255, 255), (238, 216, 255, 255), (190, 132, 255, 255), (122, 66, 232, 255), (64, 30, 152, 255), (30, 14, 92, 255)],       # lilac, violet
    [(255, 255, 255, 255), (216, 255, 238, 255), (112, 250, 192, 255), (32, 198, 142, 255), (14, 112, 102, 255), (8, 52, 72, 255)],        # mint, green
]
FRINGE_L = (206, 104, 255, 255)                                   # the edge of the rift slips out of register: violet one side,
FRINGE_R = (84, 238, 255, 255)                                    # cyan the other
SPARK = [(255, 255, 255, 255), (190, 240, 255, 255), (214, 190, 255, 255), (170, 255, 214, 255)]      # the stars inside it
HOT = (255, 255, 255, 255)
DROP_DY = (8, 0, 1, 2, 4, 6)                                      # drawn px below the point where a bead of light is, by frame (mod 6): it gathers, falls faster, goes, and the next gathers
STEP = [0.5]                                                      # how far the colour moves round its three ramps each frame (0.5 = one lap per 6-frame idle; the walk's 12 frames use 0.25)
OVR = {}                                                          # the death strips borrow the living pose with a few things changed (set and cleared by the death functions)


@contextmanager
def override(**kw):
    OVR.update(kw)
    try:
        yield
    finally:
        OVR.clear()


# ----------------------------------------------------------------------------------------------------------------------------------------------- helpers
def px(c, X_, Y_, col):
    if 0 <= X_ < P.CW and 0 <= Y_ < P.CH:
        c.raw(X_, Y_, col)


def empty(c, X_, Y_):
    return 0 <= X_ < P.CW and 0 <= Y_ < P.CH and c.px[X_, Y_][3] == 0


def lay(c, X_, Y_, col):
    """A pixel of light on an EMPTY pixel only: behind the black body, never over it."""
    if empty(c, X_, Y_):
        c.px[X_, Y_] = col


def bres(a, b):
    """The drawn pixels of a straight line from a to b (floats, drawn px)."""
    x0, y0, x1, y1 = int(round(a[0])), int(round(a[1])), int(round(b[0])), int(round(b[1]))
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    out = []
    while True:
        out.append((x0, y0))
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy
    return out


def lathe(c, cx, y0, y1, prof, t, tilt=0.0):
    """A solid of revolution seen from the side, shaded as a round thing lit from the upper left: for each row the half-width is prof(v) (v = 0 top .. 1 bottom), each pixel's 'normal' comes from
    where it sits across that width, and the four bands of the palette are cut from that.  `tilt` leans the axis (design px over the height)."""
    K = P.K
    for Y_ in range(int(y0 * K), int(y1 * K) + 1):
        v = (Y_ + 0.5 - y0 * K) / ((y1 - y0) * K)
        hw = prof(v) * K
        if hw <= 0.4:
            continue
        xc = (cx + tilt * (v - 0.5)) * K
        for X_ in range(int(xc - hw) - 1, int(xc + hw) + 2):
            nx = (X_ + 0.5 - xc) / hw
            if abs(nx) > 1.0:
                continue
            z = math.sqrt(max(0.0, 1.0 - nx * nx))
            lit = -0.62 * nx + 0.50 * z - 0.55 * (v - 0.30)
            k = 'dd' if lit < -0.30 else ('d' if lit < 0.06 else ('l' if lit > 0.58 else 'm'))
            px(c, X_, Y_, t[k])


def ramp_at(u, fr, shift=0.0):
    """The ramp the light is at, at height u (0 top .. 1 point) on frame `fr`: (this, the next, how far between)."""
    h = (u * 2.1 + fr * STEP[0] + shift) % 3.0
    i = int(h)
    return RAMPS[i], RAMPS[(i + 1) % 3], h - i


def seam_c():
    """Where the body hangs in this cell (design px): the living poses' own, or the death strips' (OVR)."""
    return OVR.get('cx', SEAM_CX), OVR.get('cy', SEAM_CY)


def pose(atk, walking, pulse=0.0):
    """-> (open_w, lean, swell, wind, strike): how far the rift is parted (design px), how the body leans, how it swells.  `atk` is the Attack strip's phase: -1 fully wound up .. +1 the strike's peak."""
    wind = max(0.0, -atk) if atk is not None else 0.0
    strike = max(0.0, atk) if atk is not None else 0.0
    open_w = OVR.get('open', 0.4 + (0.8 if walking else 0.0) + 4.6 * wind + 9.4 * strike)
    lean = (1.4 if walking else 0.0) + 2.0 * strike - 1.2 * wind
    swell = 0.8 * wind + 0.3 * pulse
    return open_w, lean, swell, wind, strike


def geom(open_w, lean):
    """The rift's rows in DRAWN pixels - [(Y, Xc, s, jl, jr, u)]: down the body's own axis (a little toward the player), where each half swings out by `s` (smooth, so the outside of the body stays a
    clean curve) and how much more is torn from the left and right edge there (`jl`, `jr`: the inside edges are ragged)."""
    K = P.K
    cx, cy = seam_c()
    cx += lean
    top, bot = cy - 13.0, cy + 15.0
    y0, y1 = top + 1.6, bot - 1.4
    yA, yB = int(math.floor(y0 * K + 0.5)), int(math.floor(y1 * K + 0.5))                  # (the rows are WHOLE drawn rows, one each: round() would double and skip rows on half-integers)
    n = max(1, yB - yA)
    rows = []
    for r in range(n + 1):
        u = r / float(n)
        y = y0 + (y1 - y0) * u
        v = (y - top) / (bot - top)
        x = cx - 3.4 * (v - 0.5) + 1.2 + 0.9 * math.sin(u * 7.0 + 0.6) + 0.45 * math.sin(u * 19.0)
        half = 0.5 * open_w * (math.sin(math.pi * min(1.0, u) ** 0.85) ** 0.7) * (0.78 + 0.22 * math.sin(u * 11.0 + 1.3))
        s = int(round(half * K * 0.78))
        jag = half * K * 0.30 + (0.6 if open_w >= 1.5 else 0.0)
        jl = int(round(jag * (0.2 + 0.8 * abs(math.sin(u * 15.0 + 0.8)) + 0.3 * (int(u * 21.0) % 2))))
        jr = int(round(jag * (0.2 + 0.8 * abs(math.sin(u * 12.0 + 2.9)) + 0.3 * (int(u * 17.0 + 1.0) % 2))))
        rows.append((yA + r, int(math.floor(x * K + 0.5)), s, jl, jr, u))
    return rows


def gap_bounds(row):
    """The first and last drawn column of the opening on one row (a hairline is the one column)."""
    (Yd, Xc, s, jl, jr, u) = row
    if s + jl + jr == 0:
        return Xc, Xc
    return Xc - jl - s, Xc + jr + s - 1


# ----------------------------------------------------------------------------------------------------------------------------------------------- the living body
def body(c, ph, pulse, walking, fr, atk):
    """The black body, split along the rift (the halves swing apart as it opens).  The light inside is added by `glow`, after the passes."""
    K = P.K
    open_w, lean, swell, wind, strike = pose(atk, walking, pulse)
    cx, cy = seam_c()
    cx += lean
    top, bot = cy - 13.0, cy + 15.0 + 0.6 * strike

    def prof(v):                                                                           # a heavy drop: a round dome on top, tapering to a point that hangs
        if v < 0.40:
            return (9.6 + swell) * math.sqrt(max(0.0, 1.0 - ((0.40 - v) / 0.40) ** 2))
        return (9.6 + swell) * max(0.0, 1.0 - (v - 0.40) / 0.60) ** 0.85
    # the whole body on a sheet of its own first, so it can be cut down the rift and the halves moved
    sheet = P.Cel()
    lathe(sheet, cx, top, bot, prof, BODY, tilt=-3.4)
    for (u_a, u_b, dx_a, dx_b) in ((0.12, 0.62, -5.6, -4.4), (0.26, 0.78, -3.4, -2.8)):                 # old scars down the back: sutured, dark
        P.limb(sheet, (cx + dx_a, top + 28.0 * u_a), (cx + dx_b - 0.8, top + 28.0 * u_b), 0.5, one((10, 5, 20, 255)))
        P.limb(sheet, (cx + dx_a + 0.4, top + 28.0 * u_a + 0.4), (cx + dx_b - 0.4, top + 28.0 * u_b + 0.4), 0.3, one((74, 60, 112, 255)))
    rows = geom(open_w, lean)
    rr = random.Random(41)
    for k in range(6):                                                                       # cracks across the rift, each a hairline of dark indigo with one pixel of light in it
        (Yc, xc, _, _, _, u) = rows[int((0.12 + 0.14 * k) * (len(rows) - 1))]
        dl, dr_ = (3.0 + rr.uniform(0.0, 3.0)) * K, (3.0 + rr.uniform(0.0, 3.0)) * K
        dy = rr.uniform(-2.0, 2.4) * K
        for (X_, Y_) in bres((xc - dl, Yc + dy), (xc, Yc)) + bres((xc, Yc), (xc + dr_, Yc - dy * 0.7)):
            if 0 <= X_ < P.CW and 0 <= Y_ < P.CH and sheet.px[X_, Y_][3]:                    # only on the body: a crack does not stick out of it
                px(sheet, X_, Y_, (62, 46, 108, 255))
        if 0 <= int(xc - dl) < P.CW and 0 <= int(Yc + dy) < P.CH and sheet.px[int(xc - dl), int(Yc + dy)][3]:
            px(sheet, int(xc - dl), int(Yc + dy), RAMPS[k % 3][4])
    # cut it down the rift: each half swings out, the edge torn raggedly
    cut = {r[0]: r for r in rows}
    for Yd in range(P.CH):
        row = cut.get(Yd)
        for X_ in range(P.CW):
            col = sheet.px[X_, Yd]
            if not col[3]:
                continue
            if row is None:
                c.raw(X_, Yd, col)
                continue
            (_, Xc, s_, jl, jr, _) = row
            if X_ < Xc - jl:
                c.raw(X_ - s_, Yd, col)
            elif X_ >= Xc + jr:
                c.raw(X_ + s_, Yd, col)
            elif s_ + jl + jr == 0:
                c.raw(X_, Yd, col)


def seam_light(c, rows, fr, open_w):
    """What is inside the rift: a white spine, then the colour - ice, cyan, blue / lilac, violet / mint, green - changing down it and from frame to frame; the coloured edges (one violet, one cyan);
    streaks of brighter light across it, stars, and the colour thrown onto the black either side."""
    for row in rows:
        (Yd, Xc, s, jl, jr, u) = row
        if not (0 <= Yd < P.CH):
            continue
        xa, xb = gap_bounds(row)
        w = xb - xa + 1
        r0, r1, fq = ramp_at(u, fr)
        mid_x = (xa + xb + 1) * 0.5
        for X_ in range(xa, xb + 1):
            if not (0 <= X_ < P.CW):
                continue
            a_ = abs((X_ + 0.5 - mid_x) / max(1.0, w * 0.5))
            lvl = 0.0 if a_ < 0.12 else 0.9 + 2.7 * (a_ ** 0.85)                                  # a white spine, then the colour out to the edges
            if w <= 2:
                lvl = 0.0 if (Yd * 13 + fr * 7) % 9 >= 3 else 1.0                              # closed: a hairline of white that flickers down to ice
            if (Yd * 7 + fr * 3) % 5 == 0:
                lvl = max(0.0, lvl - 0.9)                                                       # streaks of brighter light across it
            idx = int(lvl + (0.45 if (X_ + Yd) % 2 == 0 and lvl % 1.0 > 0.55 else 0.0))
            src = r1 if (fq > 0.72 and (X_ + Yd) % 2 == 0) else r0
            c.px[X_, Yd] = src[min(5, idx)]
        for (X_, col) in ((xa - 1, FRINGE_L), (xb + 1, FRINGE_R)):                              # the edges: one violet, one cyan
            if 0 <= X_ < P.CW:
                c.px[X_, Yd] = col
        for k, wt in ((1, 0.55), (2, 0.36), (3, 0.2), (4, 0.1)):                                # its light on the black beside it
            for X_ in (xa - 1 - k, xb + 1 + k):
                if 0 <= X_ < P.CW and c.px[X_, Yd][3]:
                    o = c.px[X_, Yd]
                    sc = r0[2]
                    c.px[X_, Yd] = (int(o[0] + (sc[0] - o[0]) * wt), int(o[1] + (sc[1] - o[1]) * wt), int(o[2] + (sc[2] - o[2]) * wt), 255)
    rr = random.Random(900 + fr)
    if open_w >= 4.0:                                                                           # stars where there is no wall
        for _ in range(int(open_w * 1.2)):
            row = rows[rr.randrange(len(rows))]
            xa, xb = gap_bounds(row)
            if xb - xa > 5:
                X_ = rr.randint(xa + 2, xb - 2)
                if 0 <= X_ < P.CW and 0 <= row[0] < P.CH:
                    c.px[X_, row[0]] = rr.choice(SPARK)


def bolt(c, p0, p1, rr, aura, segs=4, amp=2.4, fork=True):
    """A jagged line of lightning from p0 to p1 (drawn px): a white core and a one-pixel aura of colour on the empty pixels beside it, with a short fork off the middle."""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / L, dx / L
    pts = [p0]
    for i in range(1, segs):
        t = i / float(segs)
        off = rr.uniform(-amp, amp) * (1.0 - 0.3 * t)
        pts.append((p0[0] + dx * t + nx * off, p0[1] + dy * t + ny * off))
    pts.append(p1)
    line = []
    for a, b in zip(pts[:-1], pts[1:]):
        line += bres(a, b)
    if fork and segs >= 3:
        a = pts[len(pts) // 2]
        ang = math.atan2(dy, dx) + rr.choice((-1, 1)) * rr.uniform(0.6, 1.0)
        fl = L * rr.uniform(0.28, 0.42)
        line += bres(a, (a[0] + fl * math.cos(ang), a[1] + fl * math.sin(ang)))
    on = set(line)
    for (X_, Y_) in on:
        for (ax, ay) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (X_ + ax, Y_ + ay) not in on and (X_ + Y_ + ax) % 2 == 0:                          # a broken aura: a glow, not a second line
                lay(c, X_ + ax, Y_ + ay, aura)
    for (X_, Y_) in on:
        if 0 <= X_ < P.CW and 0 <= Y_ < P.CH:
            c.px[X_, Y_] = HOT


def star(c, X_, Y_, col):
    """A four-point glint: a white centre and a cross of colour."""
    if not empty(c, X_, Y_):
        return
    for (ax, ay) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        lay(c, X_ + ax, Y_ + ay, col)
    c.px[X_, Y_] = HOT


def glow(c, atk, walking, fr, open_w=None):
    """Everything that is light, laid on the finished picture: the inside of the rift, the lightning crossing it and leaving it, the rays round the black halves, the rings of the shriek, the bead of
    light that gathers at the point and falls."""
    K = P.K
    STEP[0] = 0.25 if walking else 0.5
    ow, lean, swell, wind, strike = pose(atk, walking)
    if open_w is not None:
        ow = open_w
    rows = geom(ow, lean)
    seam_light(c, rows, fr, ow)
    mid = rows[len(rows) // 2]
    mx, my = float(mid[1]), float(mid[0])
    rr = random.Random(5000 + fr * 31 + (7 if atk is None else (11 if atk < 0 else 13)))
    pick = lambda u_: rows[max(0, min(len(rows) - 1, int(u_ * (len(rows) - 1))))]
    # rays: light getting out round the black halves
    n_rays = 0 if ow < 4.0 else (3 if strike < 0.5 else 8)
    for q in range(n_rays):
        ang = math.radians(-78 + 156 * q / max(1, n_rays - 1)) if q % 4 != 3 else math.radians(180 + rr.uniform(-40, 40))
        r_start = 8.0 * K
        reach = (15.0 + 8.0 * strike + rr.uniform(0, 5)) * K
        col_ramp = RAMPS[(q + fr) % 3]
        for s in range(int(r_start), int(reach)):
            if s % 4 == 3:
                continue
            fade = (s - r_start) / max(1.0, reach - r_start)
            lay(c, int(round(mx + s * math.cos(ang))), int(round(my + s * math.sin(ang) * 1.1)), col_ramp[1 + min(3, int(fade * 4))])
    # lightning leaving it
    if atk is None:
        n_b = rr.choice((0, 1, 1, 2)) if not walking else rr.choice((1, 1, 2, 2))
    else:
        n_b = (3 + rr.choice((0, 1))) if wind > 0 else 4
    for q in range(n_b):
        row = pick(rr.uniform(0.10, 0.90))
        xa, xb = gap_bounds(row)
        side = rr.choice((-1, 1)) if strike == 0 else (1 if q % 3 != 2 else -1)
        ox = xb + 1.0 if side > 0 else xa - 1.0
        ang = rr.uniform(-1.0, 1.0) + (0.0 if side > 0 else math.pi)
        L = (5.0 + 4.0 * wind + 12.0 * strike + rr.uniform(0.0, 5.0)) * K
        bolt(c, (ox, row[0]), (ox + L * math.cos(ang), row[0] + L * math.sin(ang)), rr, ramp_at(row[5], fr)[0][3], segs=4 if L > 8 * K else 3, fork=(q % 2 == 0))
    # lightning jumping the gap, from one black half to the other
    if ow >= 4.0:
        for q in range(2 if strike < 0.5 else 3):
            row = pick(0.22 + 0.28 * q + rr.uniform(-0.05, 0.05))
            xa, xb = gap_bounds(row)
            bolt(c, (xa, row[0]), (xb, row[0] + rr.uniform(-3.0, 3.0)), rr, ramp_at(row[5], fr + 1)[0][3], segs=5, amp=2.2, fork=False)
    # glints, in the air round it
    for q in range(1 + (2 if atk is not None else 0) + int(strike * 2)):
        row = pick(rr.uniform(0.05, 0.95))
        xa, xb = gap_bounds(row)
        side = rr.choice((-1, 1))
        star(c, int((xb if side > 0 else xa) + side * rr.uniform(8.0, 14.0 + 12 * strike)), row[0] + rr.randrange(-6, 7), ramp_at(row[5], fr)[0][1])
    # the point gathers light, and a bead of it falls (DROP_DY: frame 0 is the lowest it gets, so the idle's first frame stands on the cell's last row)
    cxl, cyl = seam_c()
    tip_x, tip_y = int((cxl + lean - 1.7) * K), int((cyl + 15.0 + 0.6 * strike) * K)
    r_t = RAMPS[fr % 3]
    for q in range(1 if atk is None else 2):
        dy = min(DROP_DY[(fr + q * 3) % 6], P.CH - 1 - tip_y)
        X_, Y_ = tip_x + q, tip_y + dy
        for (ay, col) in ((0, r_t[0]), (-1, r_t[1]), (-2, r_t[3])):
            lay(c, X_, Y_ + ay, col)
    for ay in (-1, -2):
        if 0 <= tip_x < P.CW and 0 <= tip_y + ay < P.CH and c.px[tip_x, tip_y + ay][3]:
            c.px[tip_x, tip_y + ay] = r_t[1 if ay == -1 else 2]
    # the shriek: rings spreading from the opening, broken, fainter the further they go
    if strike > 0.5:
        for ri, (rad, span, lspan) in enumerate(((23.0, 52.0, 30.0), (30.0, 40.0, 0.0), (37.0, 30.0, 0.0))):
            rd = rad * K
            col_ramp = RAMPS[(ri + fr) % 3]
            for deg in range(-int(span * 4), int(span * 4) + 1):
                d_ = math.radians(deg / 4.0)
                if (deg // 3 + ri * 2) % 5 == 0:
                    continue
                lay(c, int(round(mx + rd * math.cos(d_))), int(round(my + rd * math.sin(d_) * 1.05)), col_ramp[1 + ri])
            if lspan > 0:
                for deg in range(-int(lspan * 4), int(lspan * 4) + 1):
                    d_ = math.radians(180 + deg / 4.0)
                    if (deg // 3) % 4 == 0:
                        continue
                    lay(c, int(round(mx + rd * math.cos(d_))), int(round(my + rd * math.sin(d_) * 1.05)), col_ramp[3])


# ----------------------------------------------------------------------------------------------------------------------------------------------- the death
def disc(c, cx, cy, r, cols, dither=False):
    """A flat flash: concentric colours from the centre out, optionally dithered at each band's edge."""
    K = P.K
    for Y_ in range(int((cy - r - 1) * K), int((cy + r + 1) * K)):
        for X_ in range(int((cx - r - 1) * K), int((cx + r + 1) * K)):
            d = math.hypot((X_ + 0.5) / K - cx, (Y_ + 0.5) / K - cy)
            if d > r:
                continue
            u = d / r
            i = min(len(cols) - 1, int(u * len(cols)))
            if dither and (X_ + Y_) % 2 == 0 and (u * len(cols)) % 1.0 > 0.6 and i + 1 < len(cols):
                i += 1
            px(c, X_, Y_, cols[i])


def halves(c, cx, cy, spread, dy, crumble, seed):
    """The two halves of the black body, thrown apart: a crescent each, the cut edge toward the middle slipped out of register (violet one side, cyan the other), breaking up at the far edge.
    `spread` is how far the cut edges are from the middle (design px), `dy` how far they have dropped, `crumble` 0..1 how much has gone."""
    K = P.K
    for sgn in (-1, 1):
        for Yd in range(int((cy + dy - 13) * K), int((cy + dy + 14) * K)):
            u = (Yd / K - (cy + dy - 13)) / 27.0
            half = 6.5 * math.sin(math.pi * min(1.0, max(0.0, u))) ** 0.8
            xx = cx + sgn * (spread + 5.0 * abs(u - 0.5) * 2.0)                                # a crescent: the cut edge toward the middle
            rr = random.Random(Yd * 3 + (1 if sgn > 0 else 0) + seed * 101)
            for xo in range(int(half * K)):
                if rr.random() < 0.05 + 0.5 * (xo / max(1.0, half * K)) ** 3 + 0.55 * crumble * rr.random():
                    continue                                                                    # breaking up at the far edge, and all over once it is going
                if crumble > 0.3 and (Yd // 3 + xo // 3 + seed) % 5 < int(crumble * 4):
                    continue                                                                    # whole scraps gone
                px(c, int(xx * K + sgn * xo), Yd, BODY['m'] if xo < half * K * 0.35 else (BODY['d'] if xo < half * K * 0.75 else BODY['dd']))
            if crumble < 0.6:
                px(c, int(xx * K - sgn * 1), Yd, FRINGE_L if sgn < 0 else FRINGE_R)             # the cut edge, slipped out of register


# the 12 beats of the Death strip: what it does in the air where it died (the hazard it leaves is its own strip, below).  (what, parameter)
DEATH_OPEN = (5.5, 11.0)


def death_body(c, i):
    """The body, before the passes: frames 0-1 the living Seam splitting open, 3-7 the two halves thrown apart and breaking up.  The rest is all light (death_glow)."""
    cx, cy = SEAM_CX, SEAM_CY
    if i <= 1:
        with override(open=DEATH_OPEN[i], cx=cx, cy=cy):
            body(c, 0.0, 0.0, False, 3 + i, [-1.0, 1.0][i])
        return
    if 3 <= i <= 7:
        halves(c, cx, cy, [11.0, 13.5, 15.5, 17.0, 18.0][i - 3], [0.0, 1.0, 3.0, 5.5, 9.0][i - 3], [0.0, 0.18, 0.4, 0.66, 0.86][i - 3], i)


def death_glow(c, i):
    """The light of each death frame, laid on after the passes: the shriek as it splits, the white-out, the burst of lightning, then the embers."""
    K = P.K
    STEP[0] = 0.5
    cx, cy = SEAM_CX, SEAM_CY
    rr = random.Random(7000 + i)
    if i <= 1:
        with override(cx=cx, cy=cy):
            glow(c, [-1.0, 1.0][i], False, 3 + i, open_w=DEATH_OPEN[i])
        return
    if i == 2:                                                                                 # the white-out: all of it is light for a frame
        disc(c, cx, cy, 11.0, [RAMPS[0][0], RAMPS[0][0], RAMPS[0][1], RAMPS[1][1]], dither=True)
        for q in range(12):                                                                    # spikes of light, each its own colour
            ang = 2 * math.pi * q / 12.0 + 0.2
            for r in range(int(11 * K), int((17 + (q % 3) * 3) * K)):
                lay(c, int(cx * K + r * math.cos(ang)), int(cy * K + r * math.sin(ang) * 1.1), RAMPS[q % 3][0] if r < 14 * K else RAMPS[q % 3][2])
        for q in range(5):
            ang = 2 * math.pi * (q / 5.0) + 0.5
            L = (16.0 + rr.uniform(0, 5)) * K
            bolt(c, (cx * K, cy * K), (cx * K + L * math.cos(ang), cy * K + L * math.sin(ang) * 1.05), rr, RAMPS[q % 3][2], segs=4)
        return
    if i <= 7:                                                                                 # the burst: lightning every way, glints, a core that shrinks
        disc(c, cx, cy, [3.5, 2.6, 1.8, 1.2, 0.0][i - 3], [RAMPS[0][0], RAMPS[0][1], RAMPS[0][2]])
        for q in range(([8, 6, 4, 2, 0][i - 3])):
            ang = 2 * math.pi * (q / 8.0) + 0.2 + 0.3 * (i - 3)
            L = (13.0 - 1.5 * (i - 3) + rr.uniform(0, 8)) * K
            bolt(c, (cx * K + 3 * math.cos(ang), cy * K + 3 * math.sin(ang)), (cx * K + L * math.cos(ang), cy * K + L * math.sin(ang) * 1.05), rr, RAMPS[q % 3][2], segs=4)
        for q in range([7, 6, 5, 3, 2][i - 3]):
            ang = rr.uniform(0, 2 * math.pi)
            d_ = rr.uniform(10, 24) * K
            star(c, int(cx * K + d_ * math.cos(ang)), int(cy * K + d_ * math.sin(ang) * 0.9), RAMPS[q % 3][1])
        return
    # the embers: a few points of colour left where it was, drifting down, going out
    n = [9, 7, 5, 3, 1][i - 8]
    for q in range(n):
        ang = rr.uniform(0, 2 * math.pi)
        d_ = rr.uniform(3, 15) * K
        X_ = int(cx * K + d_ * math.cos(ang))
        Y_ = int(cy * K + d_ * math.sin(ang) * 0.9 + (i - 7) * 3.0)
        col = RAMPS[q % 3][1 + (q + i) % 3]
        if empty(c, X_, Y_):
            c.px[X_, Y_] = col
            if q % 2 == 0:
                lay(c, X_, Y_ - 1, RAMPS[q % 3][4])


def corpse(c):
    """DEAD_DEAD: what it leaves on the floor - a scorched smear where the rift touched the ground, two flat scraps of the black body, and a hairline of dim light still in the crack between them.
    Drawn on the cell's bottom rows (the feet row); nothing here is light enough to count as a light."""
    K = P.K
    cx = SEAM_CX
    y_ = (P.CH - 1) / K                                                     # the last design row
    # the smear: three flat ellipses on the floor, darker at the edge, and a ragged rim
    for (rx, ry, col) in ((15.0, 1.5, BODY['dd']), (11.5, 1.15, BODY['d']), (6.8, 0.8, (22, 14, 40, 255))):
        for Y_ in range(int((y_ - ry * 2.0) * K), P.CH):
            for X_ in range(int((cx - rx - 1) * K), int((cx + rx + 1) * K)):
                dx, dy = (X_ + 0.5) / K - cx, ((Y_ + 0.5) / K - (y_ - ry * 0.7)) / ry
                if (dx / rx) ** 2 + dy * dy <= 1.0 and not (X_ * 7 + Y_ * 3) % 11 == 0:
                    px(c, X_, Y_, col)
    # two flat scraps of the body, each with a lit top edge and a violet / cyan cut
    for sgn, (w, h) in ((-1, (4.6, 1.5)), (1, (3.8, 1.3))):
        x0 = cx + sgn * 5.4
        for Y_ in range(int((y_ - h * 2.2) * K), int((y_ - 0.2) * K)):
            v = (Y_ + 0.5 - (y_ - h * 2.2) * K) / max(1.0, (h * 2.0 - 0.2) * K)
            for X_ in range(int((x0 - w) * K), int((x0 + w) * K)):
                u = ((X_ + 0.5) / K - x0) / w
                if abs(u) > 1.0 - 0.35 * v * v:
                    continue
                px(c, X_, Y_, BODY['m'] if v < 0.3 else (BODY['d'] if v < 0.7 else BODY['dd']))
        edge_x = int((x0 - sgn * w) * K) if sgn > 0 else int((x0 - sgn * w) * K) - 1
        for Y_ in range(int((y_ - h * 2.0) * K), int((y_ - 0.3) * K)):
            px(c, edge_x, Y_, FRINGE_L if sgn < 0 else FRINGE_R)


def corpse_glow(c):
    """The hairline on the floor between the scraps: one pixel of dim lilac, a few cold specks.  (Laid after the passes, like all light - and dim, because it is not a light any more.)"""
    K = P.K
    cx = SEAM_CX
    Y_ = P.CH - 2
    for X_ in range(int((cx - 4.2) * K), int((cx + 4.2) * K)):
        if (X_ % 5) != 0:
            c.px[X_, Y_] = (150, 112, 214, 255) if abs(X_ - cx * K) < 4 else (96, 72, 158, 255)
    for (dx, col) in ((-2, (190, 160, 255, 255)), (1, (120, 214, 255, 255)), (3, (96, 72, 158, 255))):
        X_ = int(cx * K) + dx
        if 0 <= X_ < P.CW:
            c.px[X_, Y_ - 1] = col


# ----------------------------------------------------------------------------------------------------------------------------------------------- the slash it leaves
def slash(c, cx, cy, wdt, frac, fr, broken):
    """A slash of coloured light standing in the air - the rift, torn open where it died: its colour changes down it, its edges are violet and cyan, and when it is thinning it breaks up.
    `frac` is how much of its length it has (forming), `broken` the share of its pixels that are gone (fading)."""
    K = P.K
    ln = SLASH_LEN * frac
    Y0 = int(math.floor((cy - ln / 2.0) * K + 0.5))
    for r in range(int(ln * K)):
        u = r / (ln * K)
        xx = cx + 1.2 * math.sin(math.pi * u * 2.0)
        half = wdt * (math.sin(math.pi * u) ** 0.6) * K * 0.5
        r0, r1, fq = ramp_at(u, fr)
        Yd = Y0 + r                                                                           # (one WHOLE row per step: round() on half-integers doubled and skipped rows, and the slash had dark bars across it)
        for xo in range(-int(half) - 4, int(half) + 5):                                       # a dithered glow round it, then the slash itself
            if abs(xo) > half + 1 and (xo + r) % 2 == 0 and abs(xo) <= half + 1 + 3 * math.sin(math.pi * u) ** 0.5 and ((r * 5 + xo * 3) % 10) / 10.0 >= broken:
                lay(c, int(xx * K) + xo, Yd, r0[4 if abs(xo) > half + 2.5 else 3])
        for xo in range(-int(half) - 1, int(half) + 2):
            if ((r * 7 + xo * 13 + 3) % 10) / 10.0 < broken:
                continue
            if abs(xo) > half:
                col = FRINGE_L if xo < 0 else FRINGE_R
            else:
                src = r1 if (fq > 0.72 and (xo + r) % 2 == 0) else r0
                col = src[min(4, int(abs(xo) / max(1.0, half + 1.0) * 3.4))]
            px(c, int(xx * K) + xo, Yd, col)


def slash_glow(c, kind, i):
    """One frame of the hazard: `kind` 'form' (it tears open from the burst), 'loop' (it stands, crackling) or 'fade' (it thins and breaks up: the tell).  All light, so it is laid directly."""
    K = P.K
    STEP[0] = 0.5
    cx, cy = SLASH_CX, SLASH_CY
    rr = random.Random(8100 + {'form': 0, 'loop': 20, 'fade': 40}[kind] + i)
    if kind == 'form':
        frac, wdt = SLASH_FORM[i]
        slash(c, cx, cy, wdt, frac, 2 + i, 0.0)
        n_b, n_s, reach = [1, 2, 2, 3][i], [1, 1, 2, 2][i], 5.0 + 2.0 * i
    elif kind == 'loop':
        slash(c, cx, cy, SLASH_FORM[-1][1], 1.0, 2 + i, 0.0)
        n_b, n_s, reach = 2 + (i % 2), 2, 6.0
    else:
        slash(c, cx, cy, SLASH_FADE[i], 1.0, 2 + i, SLASH_FADE_BROKEN[i])
        n_b, n_s, reach = [2, 2, 1, 1, 1, 0][i], [2, 1, 1, 1, 0, 0][i], 5.0 - 0.5 * i
    for q in range(n_b):                                                                      # lightning leaving it
        u = rr.uniform(0.15, 0.85)
        yy = cy - SLASH_LEN / 2.0 + SLASH_LEN * u
        xx = cx + 1.2 * math.sin(math.pi * u * 2.0)
        side = rr.choice((-1, 1))
        L = (reach + rr.uniform(0, 5)) * K
        ang = rr.uniform(-0.9, 0.9) + (0.0 if side > 0 else math.pi)
        bolt(c, (xx * K + side * 2, yy * K), (xx * K + side * 2 + L * math.cos(ang), yy * K + L * math.sin(ang)), rr, ramp_at(u, 2 + i)[0][2], segs=3)
    for q in range(n_s):                                                                      # glints in the air beside it
        u = rr.uniform(0.1, 0.9)
        star(c, int((cx + rr.choice((-1, 1)) * rr.uniform(3, 9)) * K), int((cy - SLASH_LEN / 2.0 + SLASH_LEN * u) * K), ramp_at(u, 2 + i)[0][1])

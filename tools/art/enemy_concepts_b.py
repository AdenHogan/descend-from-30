#!/usr/bin/env python3
"""Concept art, part 2 (owner 2026-12-05): THE FLYER under the owner's code theme "dimensional boundary failure" - "a distinct enemy design that feels weighted and heavy in
world but menacing, concerning, and maybe explodes on death which gives the player an additional hazard to watch for".  Round one drew three options (the Seam, the Gap, the Shards);
the owner chose THE SEAM and redrew its brief: "I think the things flying around it aren't needed. Instead, we can have bits of light or lightning flash from it, and when it gets close
to player it opens that vertical slice in the middle, become wider and shriek. And it will be full of bright colour and light" - so the Seam is a black body with a rift of colour-cycling
light down its middle, lightning, and rings for the shriek, laid on AFTER the grade / outline / rim passes (the GLOW / DEATH_GLOW registries) so an outline never rings a spark.
The Gap, the Shards and THE GULLET's rounds (the bloom, the Lantern, the Pouch: "mutation and body horror") are REJECTED and stay below as history; the spitter's replacement, the
reptiles, is enemy_concepts_c.py.  Drawn with the SAME generator as the shipped monsters (tools/art/creatures.py helpers, the grade / outline / rim passes), so what a sheet shows is
what would ship.  A PREVIEW ONLY: nothing here is wired into creatures.py, KINDS, SCALE, GOO or the enemy scenes (precedent: enemy_concepts.py, big_concepts.py).

    python3 tools/art/enemy_concept_sheets_b.py OUT_DIR [seam|reptile|cast|all]
        ->  concept_seam.png (idle / walk / wind-up / strike), concept_seam_opening.png (the attack in six steps + six crackling idle frames), concept_seam_death.png (what it leaves),
            concept_spitter3.png (the three reptiles), concept_cast3.png (the cast at one scale with them in it)

THE LOOK OF A FAILING BOUNDARY (nothing here says WHAT is wrong, or why - CLAUDE.md "Context" 4): the world is warm, lit from one side and made of plaster, paper and tile; the failure is none of
those.  A void-black body that takes no light, a cold white-blue inside that is not the building's, a one-pixel red / cyan split along its edge (a picture that has slipped out of register), and
- the Gap's and the Shards' part, which the owner dropped from the Seam - the room's own surfaces (a scrap of wallpaper, a tile, a bit of door) pulled loose and hanging round it, lit from the wrong side.

    flyer  THE SEAM      CHOSEN: a heavy black drop with a rift of coloured light down its middle; closed it is a hairline that crackles; near the player the halves swing apart (it gets WIDER),
                         it shows somewhere bright, throws lightning and shrieks (the rings)
           the Gap       rejected: a thick black ring with a hole through the middle that is not a hole in the air; it turns to face you
           the Shards    rejected: no body: a black pinprick of a core and a cloud of the room's own broken pieces, lit from inside; they pull into a point to strike
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import creatures as C
import creatures_hd as HD
import people as P
import enemy_concepts as X
from creatures import blob, pal, one

# --- the hue passes (shadow / light / rim) the concept kinds are graded with
HD.SHADOW.update({'seam': (22, 8, 56), 'gap': (22, 8, 56), 'shards': (30, 18, 52)})
HD.LIGHT.update({'seam': (236, 214, 255), 'gap': (236, 214, 255), 'shards': (255, 236, 220)})
HD.RIM.update({'seam': (150, 210, 255), 'gap': (150, 210, 255), 'shards': (160, 214, 255)})
HD.MOTTLE.update({'seam': 0.15, 'gap': 0.3, 'shards': 0.5})

# --- the palettes: the void body, and the light that is not the building's
VOID = pal('30244a', '1c1432', '0a0616', '66549a')
VOID_FAR = pal('1c1432', '100a1e', '06030c', '3a2c58')
ELSE = [(255, 255, 255, 255), (214, 238, 255, 255), (96, 200, 255, 255), (40, 110, 230, 255), (30, 40, 150, 255), (14, 10, 64, 255)]   # white -> ice -> cyan -> blue -> indigo: cold, never flesh
MAG = (255, 72, 72, 255)                                    # the red half of the out-of-register split (hard red, not pink)
CYA = (80, 230, 255, 255)
STAR = [(255, 255, 255, 255), (200, 226, 255, 255), (130, 230, 255, 255)]
# what the building is made of (the scraps hanging round it): base, lit, shade
MATERIALS = {
    'paper': ((196, 170, 124, 255), (236, 214, 168, 255), (118, 94, 68, 255)),
    'wood': ((124, 82, 52, 255), (176, 124, 80, 255), (64, 38, 26, 255)),
    'tile': ((208, 208, 216, 255), (248, 248, 254, 255), (128, 128, 146, 255)),
    'plaster': ((152, 146, 138, 255), (198, 192, 182, 255), (84, 80, 76, 255)),
}


def put(c, x, y, col):
    """One DRAWN pixel at design (x, y), kept inside the cell."""
    X_, Y_ = int(math.floor(x * C.K)), int(math.floor(y * C.K))
    if 0 <= X_ < P.CW and 0 <= Y_ < P.CH:
        c.raw(X_, Y_, col)


def px(c, X_, Y_, col):
    if 0 <= X_ < P.CW and 0 <= Y_ < P.CH:
        c.raw(X_, Y_, col)


def poly(c, pts, shade):
    """Fill a polygon (design coordinates); `shade(x, y)` gives each drawn pixel's colour (design coordinates of its centre)."""
    K = C.K
    xs, ys = [p[0] * K for p in pts], [p[1] * K for p in pts]
    n = len(pts)
    for Y_ in range(int(math.floor(min(ys))), int(math.ceil(max(ys))) + 1):
        for X_ in range(int(math.floor(min(xs))), int(math.ceil(max(xs))) + 1):
            qx, qy = X_ + 0.5, Y_ + 0.5
            inside = False
            j = n - 1
            for i in range(n):
                if (ys[i] > qy) != (ys[j] > qy) and qx < (xs[j] - xs[i]) * (qy - ys[i]) / (ys[j] - ys[i]) + xs[i]:
                    inside = not inside
                j = i
            if inside:
                px(c, X_, Y_, shade(qx / K, qy / K))


def shard(c, ctr, size, ang, kind, light, seed=0, tilt=0.0):
    """A torn scrap of the building - a four-sided piece, one edge ragged - lit on the side that faces `light` (the thing, not a window): the lit face is bright and a little blue, the far face dark."""
    rr = random.Random(seed)
    base, lit, shade = MATERIALS[kind]
    cx, cy = ctr
    w, h = size, size * rr.uniform(0.55, 0.85)
    corners = [(-w, -h * 0.9), (w * 0.9, -h), (w, h * 0.8), (-w * 0.8, h)]
    ca, sa = math.cos(ang), math.sin(ang)
    pts = []
    for (qx, qy) in corners:
        qx += rr.uniform(-0.5, 0.5)
        qy += rr.uniform(-0.4, 0.4)
        pts.append((cx + qx * ca - qy * sa, cy + qx * sa + qy * ca))
    ldx, ldy = light[0] - cx, light[1] - cy
    ll = math.hypot(ldx, ldy) or 1.0
    ldx, ldy = ldx / ll, ldy / ll

    def shade_fn(x, y):
        s = ((x - cx) * ldx + (y - cy) * ldy) / max(0.5, w)
        if kind == 'paper' and int((x - cx) * 2.0 + 20) % 4 == 0:
            return (150, 56, 62, 255) if s < 0.2 else (206, 92, 96, 255)         # the wallpaper's stripe
        if kind == 'tile' and abs((x - cx) * ca + (y - cy) * sa) < 0.18:
            return (96, 96, 112, 255)                                              # a line of grout
        if s > 0.45:
            return lit
        if s < -0.35:
            return shade
        return base
    poly(c, pts, shade_fn)
    # a bright edge on the side that faces the light, and a red spill on it
    best = max(range(4), key=lambda i: ((pts[i][0] + pts[(i + 1) % 4][0]) * 0.5 - cx) * ldx + ((pts[i][1] + pts[(i + 1) % 4][1]) * 0.5 - cy) * ldy)
    a, b = pts[best], pts[(best + 1) % 4]
    for q in range(9):
        u = q / 8.0
        put(c, a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, (200, 228, 255, 255) if q % 2 == 0 else MAG)
    if kind == 'wood' and seed % 2 == 0:
        put(c, cx + 0.5, cy, (214, 176, 80, 255))                                  # a brass handle: it was a door


def lathe(c, cx, y0, y1, prof, t, tilt=0.0, creases=(), crease_col=None):
    """A solid of revolution seen from the side, shaded as a round thing lit from the upper left: for each row the half-width is prof(v) (v = 0 top .. 1 bottom), each pixel's
    'normal' comes from where it sits across that width, and the four bands of the palette are cut from that.  `tilt` leans the axis (design px over the height)."""
    K = C.K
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
            col = t[k]
            for cv in creases:                                                  # a crease across the body, bowed with the volume
                yc = (cv * (y1 - y0) + y0) * K + 1.6 * nx * nx
                if abs(Y_ + 0.5 - yc) < 0.55:
                    col = crease_col or t['dd']
            px(c, X_, Y_, col)
    return None


def void_light(c, x, y, near):
    """The inside of a failing boundary at one drawn pixel: `near` 0 (the edge, dark) .. 1 (the heart, white-hot), banded and dithered, with the odd star."""
    k = near * (len(ELSE) - 1)
    lo = int(len(ELSE) - 1 - math.floor(k))
    frac = k - math.floor(k)
    idx = lo if frac < 0.5 or (int(x) + int(y)) % 2 == 0 and frac < 0.8 else max(0, lo - 1)
    return ELSE[max(0, min(len(ELSE) - 1, idx))]


# =================================================================================================================================================================== FLYER A: THE SEAM (round two: the owner's notes)
# "Bits of light or lightning flash from it, and when it gets close to the player it opens that vertical slice in the middle, becomes wider and shrieks. And it will be full of bright colour and light."
# So: a black body that takes no light, a rift down the MIDDLE of it, and the light is the monster.  Closed it is a hairline that crackles; near the player the body splits along it, the two
# halves swing apart (it gets WIDER), and what is inside is bright, saturated and changing - ice to violet to mint, white-hot at the spine - with lightning crossing the gap and leaving it, light
# rays round the black halves, and the rings of a shriek.  The body and the inside are drawn through the usual grade / outline / rim passes; the lightning, rays and rings are EMISSIVE and
# are laid on after them (an outline round a spark would be a dark halo on a flash), only on pixels the body has not taken.
SEAM_CX, SEAM_CY = 28.0, 22.0                                    # where the body hangs in its cell (design px)
SEAM_BODY = pal('1a1430', '100b22', '05030c', '342a5c')           # blacker than the first drawing (it read as a purple balloon): the body only takes the light
# the three colours the light inside it cycles through, white-hot at the heart, dark at the edge (cold and saturated; never flesh)
RAMPS = [
    [(255, 255, 255, 255), (206, 250, 255, 255), (96, 224, 255, 255), (36, 138, 242, 255), (28, 58, 172, 255), (18, 18, 104, 255)],      # ice, cyan, blue
    [(255, 255, 255, 255), (238, 216, 255, 255), (190, 132, 255, 255), (122, 66, 232, 255), (64, 30, 152, 255), (30, 14, 92, 255)],       # lilac, violet
    [(255, 255, 255, 255), (216, 255, 238, 255), (112, 250, 192, 255), (32, 198, 142, 255), (14, 112, 102, 255), (8, 52, 72, 255)],        # mint, green
]
FRINGE_L = (206, 104, 255, 255)                                   # the edge of the rift slips out of register: violet one side,
FRINGE_R = (84, 238, 255, 255)                                    # cyan the other
SPARK = [(255, 255, 255, 255), (190, 240, 255, 255), (214, 190, 255, 255), (170, 255, 214, 255)]      # the stars inside it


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


def empty(c, X_, Y_):
    return 0 <= X_ < P.CW and 0 <= Y_ < P.CH and c.px[X_, Y_][3] == 0


def lay(c, X_, Y_, col):
    """A pixel of light on an EMPTY pixel only: behind the black body, never over it."""
    if empty(c, X_, Y_):
        c.px[X_, Y_] = col


def ramp_at(u, fr, shift=0.0):
    """The ramp the light is at, at height u (0 top .. 1 point) on frame `fr`: (this, the next, how far between)."""
    h = (u * 2.1 + fr * 0.41 + shift) % 3.0
    i = int(h)
    return RAMPS[i], RAMPS[(i + 1) % 3], h - i


def seam_c():
    """Where the body hangs in this cell (design px): the living poses' own, or the death strips' (OVR)."""
    return OVR.get('cx', SEAM_CX), OVR.get('cy', SEAM_CY)


def seam_pose(atk, walking, pulse=0.0):
    """-> (open_w, lean, swell, wind, strike): how far the rift is parted (design px), how the body leans, how it swells."""
    wind = max(0.0, -atk) if atk is not None else 0.0
    strike = max(0.0, atk) if atk is not None else 0.0
    open_w = OVR.get('open', 0.4 + (0.8 if walking else 0.0) + 4.6 * wind + 9.4 * strike)
    lean = (1.4 if walking else 0.0) + 2.0 * strike - 1.2 * wind
    swell = 0.8 * wind + 0.3 * pulse
    return open_w, lean, swell, wind, strike


def seam_geom(open_w, lean):
    """The rift's rows in DRAWN pixels - [(Y, Xc, s, jl, jr, u)]: down the body's own axis (a little toward the player), where each half swings out by `s` (smooth, so the outside of the body stays a clean
    curve) and how much more is torn from the left and right edge there (`jl`, `jr`: the inside edges are ragged)."""
    K = C.K
    cx, cy = seam_c()
    cx += lean
    top, bot = cy - 13.0, cy + 15.0
    y0, y1 = top + 1.6, bot - 1.4
    n = int((y1 - y0) * K)
    rows = []
    for r in range(n + 1):
        u = r / float(max(1, n))
        y = y0 + (y1 - y0) * u
        v = (y - top) / (bot - top)
        x = cx - 3.4 * (v - 0.5) + 1.2 + 0.9 * math.sin(u * 7.0 + 0.6) + 0.45 * math.sin(u * 19.0)
        half = 0.5 * open_w * (math.sin(math.pi * min(1.0, u) ** 0.85) ** 0.7) * (0.78 + 0.22 * math.sin(u * 11.0 + 1.3))
        s = int(round(half * K * 0.78))
        jag = half * K * 0.30 + (0.6 if open_w >= 1.5 else 0.0)
        jl = int(round(jag * (0.2 + 0.8 * abs(math.sin(u * 15.0 + 0.8)) + 0.3 * (int(u * 21.0) % 2))))
        jr = int(round(jag * (0.2 + 0.8 * abs(math.sin(u * 12.0 + 2.9)) + 0.3 * (int(u * 17.0 + 1.0) % 2))))
        rows.append((int(round(y * K)), int(round(x * K)), s, jl, jr, u))
    return rows


def gap_bounds(row):
    """The first and last drawn column of the opening on one row (a hairline is the one column)."""
    (Yd, Xc, s, jl, jr, u) = row
    if s + jl + jr == 0:
        return Xc, Xc
    return Xc - jl - s, Xc + jr + s - 1


def seam(c, ph, pulse, walking, fr):
    """The black body, split along the rift (the halves swing apart as it opens).  The light inside is added by seam_glow, after the passes."""
    a = C.ATK
    K = C.K
    open_w, lean, swell, wind, strike = seam_pose(a, walking, pulse)
    cx, cy = seam_c()
    cx += lean
    t = ph if walking else fr / 6.0
    top, bot = cy - 13.0, cy + 15.0 + 0.6 * strike

    def prof(v):                                                                           # a heavy drop: a round dome on top, tapering to a point that hangs
        if v < 0.40:
            return (9.6 + swell) * math.sqrt(max(0.0, 1.0 - ((0.40 - v) / 0.40) ** 2))
        return (9.6 + swell) * max(0.0, 1.0 - (v - 0.40) / 0.60) ** 0.85
    # the whole body on a sheet of its own first, so it can be cut down the rift and the halves moved
    body = P.Cel()
    lathe(body, cx, top, bot, prof, SEAM_BODY, tilt=-3.4)
    for (u_a, u_b, dx_a, dx_b) in ((0.12, 0.62, -5.6, -4.4), (0.26, 0.78, -3.4, -2.8)):                 # old scars down the back: sutured, dark
        P.limb(body, (cx + dx_a, top + 28.0 * u_a), (cx + dx_b - 0.8, top + 28.0 * u_b), 0.5, one((10, 5, 20, 255)))
        P.limb(body, (cx + dx_a + 0.4, top + 28.0 * u_a + 0.4), (cx + dx_b - 0.4, top + 28.0 * u_b + 0.4), 0.3, one((74, 60, 112, 255)))
    rows = seam_geom(open_w, lean)
    rr = random.Random(41)
    for k in range(6):                                                                       # cracks across the rift, each a hairline of dark indigo with one pixel of light in it
        (Yc, xc, _, _, _, u) = rows[int((0.12 + 0.14 * k) * (len(rows) - 1))]
        dl, dr_ = (3.0 + rr.uniform(0.0, 3.0)) * K, (3.0 + rr.uniform(0.0, 3.0)) * K
        dy = rr.uniform(-2.0, 2.4) * K
        for (X_, Y_) in bres((xc - dl, Yc + dy), (xc, Yc)) + bres((xc, Yc), (xc + dr_, Yc - dy * 0.7)):
            if 0 <= X_ < P.CW and 0 <= Y_ < P.CH and body.px[X_, Y_][3]:                       # only on the body: a crack does not stick out of it
                px(body, X_, Y_, (62, 46, 108, 255))
        if 0 <= int(xc - dl) < P.CW and 0 <= int(Yc + dy) < P.CH and body.px[int(xc - dl), int(Yc + dy)][3]:
            px(body, int(xc - dl), int(Yc + dy), RAMPS[k % 3][4])
    # cut it down the rift: each half swings out, the edge torn raggedly
    cut = {r[0]: r for r in rows}
    for Yd in range(P.CH):
        row = cut.get(Yd)
        for X_ in range(P.CW):
            col = body.px[X_, Yd]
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
            c.px[X_, Y_] = (255, 255, 255, 255)


def star(c, X_, Y_, col):
    """A four-point glint: a white centre and a cross of colour."""
    if not empty(c, X_, Y_):
        return
    for (ax, ay) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        lay(c, X_ + ax, Y_ + ay, col)
    c.px[X_, Y_] = (255, 255, 255, 255)


def seam_glow(c, atk, walking, fr, open_w=None):
    """Everything that is light, laid on the finished picture: the inside of the rift, the lightning crossing it and leaving it, the rays round the black halves, the rings of the shriek, the drops of
    light that gather at the point and fall."""
    K = C.K
    ow, lean, swell, wind, strike = seam_pose(atk, walking)
    if open_w is not None:
        ow = open_w
    rows = seam_geom(ow, lean)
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
    # the point gathers light, and drops of it fall
    cxl, cyl = seam_c()
    tip_x, tip_y = int((cxl + lean - 1.7) * K), int((cyl + 15.0 + 0.6 * strike) * K)
    r_t = RAMPS[fr % 3]
    for q in range(1 if atk is None else 2):
        dy = 2 + ((fr + q * 2) % 4) * 2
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


# =================================================================================================================================================================== FLYER B: THE GAP
def gap(c, ph, pulse, walking, fr):
    a = C.ATK
    K = C.K
    cx, cy = 20.0, 19.0
    t = ph if walking else fr / 6.0
    wind = max(0.0, -a) if a is not None else 0.0
    strike = max(0.0, a) if a is not None else 0.0
    face = OVR.get('face', 0.34 + (0.10 if walking else 0.0) + 0.62 * wind + 0.66 * strike)   # 0 = edge-on (a thick bar), 1 = turned to face you (a ring with a hole)
    face = min(1.0, face)
    cx += (1.2 if walking else 0.0) + 2.8 * strike - 1.4 * wind
    flare = OVR.get('flare', 1.0 + 0.10 * strike - 0.05 * wind + 0.015 * pulse)
    big, tube = 12.6 * flare, 4.7 * (1.0 + 0.16 * wind)
    ax_o = tube * 0.5 + (big - tube * 0.5) * face                                          # the outer half-width on screen
    ax_i = max(0.0, (big - tube) * face - 0.2)                                              # the hole's half-width: it opens as it turns
    ay_o, ay_i = big, big - tube
    seed = fr * 17 + 3
    # what hangs from it: heavy tendrils, each ending in a bead
    for k_, (dx, ln) in enumerate(((-4.6, 7.0), (-0.4, 9.4), (4.2, 6.6))):
        sw = math.sin(2 * math.pi * t + k_ * 1.9) * (1.4 if walking else 0.6)
        whip = strike * 7.0 - wind * 2.0
        p0 = (cx + dx * face, cy + ay_o * 0.86)
        p1 = (p0[0] + sw * 0.5 + whip * 0.5, p0[1] + ln * 0.55)
        p2 = (p0[0] + sw + whip, p0[1] + ln - strike * 2.0)
        P.limb2(c, p0, p1, p2, 2.1, 1.0, VOID_FAR, near=False)
        blob(c, p2[0], p2[1] + 0.3, 1.5, 1.5, VOID, wet=False)
        put(c, p2[0] + 0.4, p2[1] - 0.2, MAG)
    # the ring itself: a tube, lit as a round thing is; the tube is thicker at one place (a knuckle) and thin at another
    rr = random.Random(77)
    lump = [(rr.uniform(0, 2 * math.pi), rr.uniform(0.9, 1.5)) for _ in range(6)]
    Lx, Ly, Lz = -0.50, -0.60, 0.62
    for Y_ in range(int((cy - ay_o - 3) * K), int((cy + ay_o + 3) * K)):
        for X_ in range(int((cx - ax_o - 3) * K), int((cx + ax_o + 3) * K)):
            dx_, dy_ = (X_ + 0.5) / K - cx, (Y_ + 0.5) / K - cy
            if ax_o < 0.1:
                continue
            ro = math.hypot(dx_ / ax_o, dy_ / ay_o)                                         # 1 on the outer edge
            if ro > 1.04:
                continue
            th = math.atan2(dy_ / ay_o, dx_ / max(ax_o, 0.1))
            thick = 1.0 + 0.30 * math.sin(2 * th + 0.8) + 0.10 * math.sin(5 * th)           # the tube's own thickness varies round the ring
            ri = max(0.0, 1.0 - (tube * thick) / big) if face > 0.18 else 0.0               # the hole's edge, normalised
            if face > 0.18 and ro < ri:
                continue                                                                    # (the hole: drawn after)
            mid = (1.0 + ri) * 0.5
            sh = (ro - mid) / max(0.08, (1.0 - ri) * 0.5) if face > 0.18 else (ro - 0.0) * 1.0
            sh = max(-1.0, min(1.0, sh))
            z = math.sqrt(max(0.0, 1.0 - sh * sh))
            nx_, ny_ = sh * math.cos(th), sh * math.sin(th)
            lit = nx_ * Lx + ny_ * Ly + z * Lz
            k = 'dd' if lit < -0.18 else ('d' if lit < 0.16 else ('l' if lit > 0.62 else 'm'))
            px(c, X_, Y_, VOID[k])
    # crust: lumps round the outer rim
    for ang_, sz in lump:
        lx_, ly_ = cx + ax_o * 0.97 * math.cos(ang_), cy + ay_o * 0.97 * math.sin(ang_)
        blob(c, lx_, ly_, sz * 1.25, sz * 1.1, VOID, wet=False)
    # cracks across the tube, leaking light
    for k_ in range(4):
        ang_ = 0.7 + k_ * 1.55
        rin, rout = (1.0 + (1.0 - tube / big)) * 0.5 - 0.10, 1.0 - 0.04
        P.limb(c, (cx + ax_o * rin * math.cos(ang_), cy + ay_o * rin * math.sin(ang_)), (cx + ax_o * rout * math.cos(ang_), cy + ay_o * rout * math.sin(ang_)), 0.42, one((110, 190, 255, 255)))
    # the hole: somewhere else
    if face > 0.18 and ax_i > 0.5:
        for Y_ in range(int((cy - ay_i - 1) * K), int((cy + ay_i + 1) * K)):
            for X_ in range(int((cx - ax_i - 1) * K), int((cx + ax_i + 1) * K)):
                dx_, dy_ = (X_ + 0.5) / K - cx, (Y_ + 0.5) / K - cy
                rho = math.hypot(dx_ / ax_i, dy_ / ay_i)
                if rho > 1.0:
                    continue
                spin = (math.atan2(dy_, dx_) + 2 * math.pi * 0.0) * 0.5
                near = (1.0 - rho) ** 1.25
                near = max(0.0, min(1.0, near + 0.07 * math.sin(spin * 3 + rho * 9.0)))
                px(c, X_, Y_, void_light(c, X_, Y_, min(1.0, near * (0.82 + 0.16 * wind + 0.18 * strike) + OVR.get('bright', 0.0))))
                if rho > 0.97:
                    px(c, X_, Y_, VOID['dd'])
        rr2 = random.Random(seed)
        for _ in range(7):                                                                 # stars: the odd one, where there is no wall
            ang_, rad_ = rr2.uniform(0, 2 * math.pi), rr2.uniform(0.15, 0.8)
            px(c, int((cx + ax_i * rad_ * math.cos(ang_)) * K), int((cy + ay_i * rad_ * math.sin(ang_)) * K), rr2.choice(STAR))
        # the hole's lips slip out of register: red on the left edge, cyan on the right
        for q_ in range(int(ay_i * 2 * K)):
            yy = cy - ay_i + q_ / K
            u_ = (yy - cy) / ay_i
            ex = ax_i * math.sqrt(max(0.0, 1.0 - u_ * u_))
            if ex > 0.4:
                px(c, int((cx - ex) * K) - 1, int(yy * K), MAG)
                px(c, int((cx + ex) * K), int(yy * K), CYA)


# =================================================================================================================================================================== FLYER C: THE SHARDS
CORE = pal('120a1e', '0a0612', '020106', '2c2046')
SHARD_SPEC = [('wood', 6.0, 14.0, 0.02, 1), ('paper', 4.6, 15.0, 0.16, 1), ('tile', 4.0, 13.5, 0.30, 1), ('plaster', 5.2, 15.0, 0.44, 1), ('paper', 3.6, 14.0, 0.58, 1),
              ('tile', 4.4, 15.0, 0.72, 1), ('plaster', 3.8, 13.5, 0.86, 1)]          # a broken ring of the room, wide of the core: a halo, not a cloud


def shards(c, ph, pulse, walking, fr):
    a = C.ATK
    K = C.K
    cx, cy = 23.0, 23.0
    t = ph if walking else fr / 6.0
    wind = max(0.0, -a) if a is not None else 0.0
    strike = max(0.0, a) if a is not None else 0.0
    cx += (1.0 if walking else 0.0) + 1.0 * strike
    orbit = 0.5 * t if a is None else 0.0
    seed = fr * 11 + 5
    items = []
    for k, (kind, size, rad, phase, dirn) in enumerate(SHARD_SPEC):
        th = 2 * math.pi * (phase + orbit * dirn)
        r = rad * (1.0 - 0.42 * wind)
        x = cx + r * math.cos(th) - 5.0 * wind
        y = cy + 1.0 + r * math.sin(th) * 0.74
        ang = th * 1.2 + k
        z = math.sin(th)
        if strike > 0.0:                                                                    # launched forward in a cone, each turned to point the way it flies
            f = (k % 5) / 4.0
            vx, vy = 8.0 + 14.0 * (0.5 + 0.5 * math.cos(th)), (f - 0.5) * 18.0
            x = cx + (r * 0.3 + vx) * strike + (1 - strike) * (x - cx)
            y = cy + vy * strike + (1 - strike) * (y - cy)
            ang = (1 - strike) * ang + strike * math.atan2(vy, vx + 0.1)
            z = 0.5
        items.append((z, (x, y), size * (0.95 + 0.1 * (k % 2)), ang, kind, seed + k))
    items.sort(key=lambda it: it[0])
    for z, ctr, size, ang, kind, sd in items:
        if z < 0.0:
            shard(c, ctr, size * 0.92, ang, kind, (cx, cy), sd)
    # a streak behind each one that is flying
    if strike > 0.3:
        for z, ctr, size, ang, kind, sd in items:
            for q in range(1, 5):
                px(c, int((ctr[0] - q * 1.7 * math.cos(ang)) * K), int((ctr[1] - q * 1.7 * math.sin(ang)) * K), ELSE[1] if q < 3 else ELSE[3])
    # the core: a black sphere, a bright pinprick in it, and a halo that does not belong
    r0 = 5.6 + 0.35 * pulse + 0.5 * wind
    gl = 1.2 + 3.2 * wind + 2.6 * strike
    for Y_ in range(int((cy - r0 - gl - 2) * K), int((cy + r0 + gl + 2) * K)):
        for X_ in range(int((cx - r0 - gl - 2) * K), int((cx + r0 + gl + 2) * K)):
            d = math.hypot((X_ + 0.5) / K - cx, (Y_ + 0.5) / K - cy)
            if r0 < d < r0 + gl and (X_ + Y_) % 2 == 0:
                u = (d - r0) / gl
                px(c, X_, Y_, ELSE[1] if u < 0.35 else (ELSE[2] if u < 0.7 else ELSE[3]))
    blob(c, cx, cy, r0, r0, CORE, wet=False)
    for q in range(40):                                                                     # the rim slips out of register: red on the left, cyan on the right
        ang_ = math.pi * 0.5 + (q / 39.0 - 0.5) * math.pi
        px(c, int((cx + (r0 + 0.4) * math.cos(ang_ + math.pi)) * K), int((cy + (r0 + 0.4) * math.sin(ang_ + math.pi)) * K), MAG)
        px(c, int((cx + (r0 + 0.4) * math.cos(ang_)) * K), int((cy + (r0 + 0.4) * math.sin(ang_)) * K), CYA)
    ex, ey = cx + 1.0 + 0.8 * strike, cy - 0.2
    pw = 0.7 + 0.5 * wind + 0.5 * strike
    ph_ = 0.7 + 3.0 * strike + 0.8 * wind                                                   # the pinprick becomes a slit when it strikes
    for Y_ in range(int((ey - ph_) * K), int((ey + ph_) * K) + 1):
        for X_ in range(int((ex - pw) * K), int((ex + pw) * K) + 1):
            d = math.hypot((X_ + 0.5) / K - ex, ((Y_ + 0.5) / K - ey) * (pw / ph_))
            if d <= pw:
                px(c, X_, Y_, ELSE[0] if d < pw * 0.6 else ELSE[1])
    for z, ctr, size, ang, kind, sd in items:
        if z >= 0.0:
            shard(c, ctr, size, ang, kind, (cx, cy), sd)


# =================================================================================================================================================================== WHAT EACH ONE LEAVES BEHIND (death strips, 6 frames each, cell 64 x 50 design px)
DEATH_W, DEATH_H = 64, 50


def disc(c, cx, cy, r, cols, dither=False):
    """A flat flash: concentric colours from the centre out, optionally dithered at each band's edge."""
    K = C.K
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


def shock_ring(c, cx, cy, r, th, density, fade=0.0):
    """A thin ring that is spreading: white where it is thickest, blue outside, gaps in it as it thins."""
    K = C.K
    for Y_ in range(int((cy - r - th - 2) * K), int((cy + r + th + 2) * K)):
        for X_ in range(int((cx - r - th - 2) * K), int((cx + r + th + 2) * K)):
            d = math.hypot((X_ + 0.5) / K - cx, (Y_ + 0.5) / K - cy)
            e = abs(d - r)
            if e > th:
                continue
            if density < 1.0 and ((X_ * 7 + Y_ * 13) % 10) / 10.0 > density:
                continue
            px(c, X_, Y_, ELSE[0] if e < th * 0.35 else (ELSE[1] if e < th * 0.65 else ELSE[2 + int(fade)]))


def slash(c, cx, cy, wdt, fr, broken):
    """A slash of coloured light standing in the air - what the Seam leaves where it died: its colour changes down it, its edges are violet and cyan, and when it is thinning it breaks up."""
    K = C.K
    for r in range(int(26 * K)):
        u = r / (26.0 * K)
        yy = cy - 13 + 26 * u
        xx = cx + 1.2 * math.sin(math.pi * u * 2.0)
        half = wdt * (math.sin(math.pi * u) ** 0.6) * K * 0.5
        r0, r1, fq = ramp_at(u, fr)
        Yd = int(round(yy * K))                                                               # (int() dropped a row here and there: float error, and the slash had dark bars across it)
        for xo in range(-int(half) - 4, int(half) + 5):                                       # a dithered glow round it, then the slash itself
            if abs(xo) > half + 1 and (xo + r) % 2 == 0 and abs(xo) <= half + 1 + 3 * math.sin(math.pi * u) ** 0.5:
                lay(c, int(xx * K) + xo, Yd, r0[4 if abs(xo) > half + 2.5 else 3])
        for xo in range(-int(half) - 1, int(half) + 2):
            if broken and (r * 3 + xo) % 5 == 0:
                continue
            if abs(xo) > half:
                col = FRINGE_L if xo < 0 else FRINGE_R
            else:
                src = r1 if (fq > 0.72 and (xo + r) % 2 == 0) else r0
                col = src[min(4, int(abs(xo) / max(1.0, half + 1.0) * 3.4))]
            px(c, int(xx * K) + xo, Yd, col)


def death_seam(c, i):
    """The body, before the passes: frames 0-1 the living seam splitting open (drawn at the middle of the cell), 3 the two halves thrown apart.  The rest is all light (death_seam_glow)."""
    K = C.K
    cx, cy = 32.0, 21.0
    if i <= 1:
        OVR.update({'open': [5.5, 11.0][i], 'cx': cx, 'cy': cy})
        C.ATK = None
        try:
            seam(c, 0.0, 0.0, False, 3 + i)
        finally:
            OVR.clear()
        return
    if i == 3:
        for sgn in (-1, 1):                                                                    # the two halves of the body, thrown apart and already breaking up
            for Yd in range(int((cy - 13) * K), int((cy + 14) * K)):
                u = (Yd / K - (cy - 13)) / 27.0
                half = 6.5 * math.sin(math.pi * min(1.0, max(0.0, u))) ** 0.8
                xx = cx + sgn * (11.0 + 5.0 * abs(u - 0.5) * 2.0)                              # a crescent: the cut edge toward the middle
                rr = random.Random(Yd * 3 + (1 if sgn > 0 else 0))
                for xo in range(int(half * K)):
                    if rr.random() < 0.05 + 0.5 * (xo / max(1.0, half * K)) ** 3:
                        continue                                                               # breaking up at the far edge
                    px(c, int(xx * K + sgn * xo), Yd, SEAM_BODY['m'] if xo < half * K * 0.35 else (SEAM_BODY['d'] if xo < half * K * 0.75 else SEAM_BODY['dd']))
                px(c, int(xx * K - sgn * 1), Yd, FRINGE_L if sgn < 0 else FRINGE_R)             # the cut edge, slipped out of register


def death_seam_glow(c, i):
    """The light of each death frame, laid on after the passes: the shriek as it splits, the white-out, the burst of lightning, the slash that stays."""
    K = C.K
    cx, cy = 32.0, 21.0
    rr = random.Random(7000 + i)
    if i <= 1:
        OVR.update({'cx': cx, 'cy': cy})
        try:
            seam_glow(c, [-1.0, 1.0][i], False, 3 + i, open_w=[5.5, 11.0][i])
        finally:
            OVR.clear()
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
    if i == 3:                                                                                 # the burst: lightning every way, glints
        disc(c, cx, cy, 3.5, [RAMPS[0][0], RAMPS[0][1], RAMPS[0][2]])
        for q in range(8):
            ang = 2 * math.pi * (q / 8.0) + 0.2
            L = (13.0 + rr.uniform(0, 8)) * K
            bolt(c, (cx * K + 3 * math.cos(ang), cy * K + 3 * math.sin(ang)), (cx * K + L * math.cos(ang), cy * K + L * math.sin(ang) * 1.05), rr, RAMPS[q % 3][2], segs=4)
        for q in range(7):
            ang = rr.uniform(0, 2 * math.pi)
            d_ = rr.uniform(10, 24) * K
            star(c, int(cx * K + d_ * math.cos(ang)), int(cy * K + d_ * math.sin(ang) * 0.9), RAMPS[q % 3][1])
        return
    slash(c, cx, cy, 3.8 if i == 4 else 1.9, 2 + i, broken=(i == 5))                         # the slash that stays: hurts whatever stands in it
    for q in range(3 if i == 4 else 2):
        u = rr.uniform(0.15, 0.85)
        yy = cy - 13 + 26 * u
        xx = cx + 1.2 * math.sin(math.pi * u * 2.0)
        side = rr.choice((-1, 1))
        L = (6.0 + rr.uniform(0, 5)) * K
        ang = rr.uniform(-0.9, 0.9) + (0.0 if side > 0 else math.pi)
        bolt(c, (xx * K + side * 2, yy * K), (xx * K + side * 2 + L * math.cos(ang), yy * K + L * math.sin(ang)), rr, ramp_at(u, 2 + i)[0][2], segs=3)
    for q in range(2 + (2 if i == 4 else 0)):
        u = rr.uniform(0.1, 0.9)
        star(c, int((cx + rr.choice((-1, 1)) * rr.uniform(3, 9)) * K), int((cy - 13 + 26 * u) * K), ramp_at(u, 2 + i)[0][1])


def death_gap(c, i):
    K = C.K
    cx, cy = 32.0, 21.0
    if i <= 1:
        OVR.update({'face': 1.0, 'flare': [0.86, 0.5][i], 'bright': [0.25, 0.7][i]})
        tmp = P.Cel()
        C.ATK = None
        gap(tmp, 0.0, 0.0, False, 1)
        OVR.clear()
        im = tmp.im
        c.im.paste(im, (int((cx - 20.0) * K), 0), im)
        return
    if i == 2:
        disc(c, cx, cy, 6.0, [ELSE[0], ELSE[0], ELSE[1], ELSE[2]], dither=True)
        for q in range(16):
            ang = 2 * math.pi * q / 16.0
            for r in range(int(5 * K), int((11 + (q % 2) * 4) * K)):
                px(c, int(cx * K + r * math.cos(ang)), int(cy * K + r * math.sin(ang)), ELSE[0] if r < 8 * K else ELSE[1])
        return
    r = [0, 0, 0, 13.0, 21.0, 29.0][i]
    th = [0, 0, 0, 2.2, 1.6, 1.1][i]
    shock_ring(c, cx, cy, r, th, [1, 1, 1, 1.0, 0.8, 0.55][i], fade=(i - 3) * 0.5)
    if i == 3:
        disc(c, cx, cy, 2.5, [ELSE[0], ELSE[1]])


def death_shards(c, i):
    K = C.K
    cx, cy = 32.0, 21.0
    base = [(-1, 'wood', 6.0), (1, 'paper', 4.6), (-1, 'tile', 4.0), (1, 'plaster', 5.2), (-1, 'paper', 3.6), (1, 'tile', 4.4), (-1, 'plaster', 3.8)]
    n = len(base)
    items = []
    for k, (sg, kind, size) in enumerate(base):
        th = 2 * math.pi * (k / float(n)) + 0.3
        if i == 0:
            r, x, y, ang = 7.0, None, None, th * 1.2 + k                                       # pulled in tight round the core
        elif i == 1:
            r, x, y, ang = 9.0, None, None, th
        elif i == 2:
            r, x, y, ang = 17.0, None, None, th
        elif i == 3:
            r = 22.0
            x, y, ang = cx + r * math.cos(th) * 1.15, cy + r * math.sin(th) * 0.55 + 8.0, th + 0.6 * k
        elif i == 4:
            x, y, ang = cx + 24 * math.cos(th) * 1.15, 40.0 - (k % 3) * 2.0 - 1.0, 0.25 * (k - 3)
        else:
            x, y, ang = cx + 25 * math.cos(th) * 1.15, 43.0, 0.12 * (k - 3)
        if i <= 2:
            x, y = cx + r * math.cos(th), cy + r * math.sin(th) * 0.9
        items.append(((x, y), size * (0.9 if i in (0, 1) else 1.0), ang, kind, 560 + k))
    if i <= 2:
        for (ctr, size, ang, kind, sd) in items:
            if i == 2:
                for q in range(1, 5):
                    px(c, int((ctr[0] - q * 1.8 * math.cos(ang)) * K), int((ctr[1] - q * 1.8 * math.sin(ang)) * K), ELSE[1] if q < 3 else ELSE[3])
        if i == 0:
            blob(c, cx, cy, 5.0, 5.0, CORE, wet=False)
            disc(c, cx + 1.0, cy - 0.2, 1.0, [ELSE[0], ELSE[1]])
        elif i == 1:
            disc(c, cx, cy, 8.0, [ELSE[0], ELSE[1], ELSE[2], ELSE[3]], dither=True)
        else:
            disc(c, cx, cy, 3.0, [ELSE[0], ELSE[1], ELSE[2]])
    for (ctr, size, ang, kind, sd) in items:
        shard(c, ctr, size, ang, kind, (cx, cy), sd)
    if i == 5:                                                                                  # where they landed, the floor is marked: ringed, uneven
        for q in range(60):
            ang = 2 * math.pi * q / 60.0
            rr = random.Random(q)
            if rr.random() < 0.55:
                px(c, int((cx + 29 * math.cos(ang) * 1.12) * K), int((46.0 + 2.0 * math.sin(ang)) * K), ELSE[2])


def render_death(fn, key, i):
    C.CANVAS_W[key], C.CANVAS_H[key] = DEATH_W, DEATH_H
    with C.at_scale(FK, DEATH_W, DEATH_H):
        c = P.Cel()
        C.ATK = None
        try:
            fn(c, i)
        finally:
            C.ATK = None
        HD.grade(c.im, key)
        P._outline(c, (26, 14, 34), 0.8)
        HD.rim(c.im, key)
        if key in DEATH_GLOW:                                                                  # the light is laid on after the passes (an outline round a spark would be a dark halo)
            c.px = c.im.load()
            DEATH_GLOW[key](c, i)
        return c.im


DEATH_GLOW = {'seam': death_seam_glow}
DEATHS = [('seam', death_seam, 'seam'), ('gap', death_gap, 'gap'), ('shards', death_shards, 'shards')]



# =================================================================================================================================================================== THE GULLET, ITERATED (owner: "gullet still needs iteration and design change. Our code can be mutation and body horror")
# What the first Gullet taught: the see-through throat with the acid climbing it is the right TELL; its head was the weakest part, it stood 104 px (the shipped spitter is 78), and a long thin tube
# on a stooped body is still the shape of the Deep's family.  So: a shorter, lower figure, an ORGAN that is wrong rather than a long neck, and a head that is either small and slack or not there.
GUL = X.GUL
GUL_FAR = X.GUL_FAR
WALL = X.WALL
ACID = X.ACID
EMPTY = X.EMPTY
BONE = X.BONE
DARK = X.DARK
phase = X.phase
key3 = X.key3
bez3 = X.bez3
add = X.add
HD.SHADOW.update({'bloom': (44, 40, 36)})
HD.LIGHT.update({'bloom': (236, 224, 170)})
HD.RIM.update({'bloom': (170, 255, 190)})


def gul_dot(c, x, y, col, n=1):
    X.dot(c, x, y, col, n)


def gul_body(c, ph, pulse, walking, fr, open_chest=False):
    """The stooped, bird-legged body the Gullet keeps: far arm, far leg, trunk, hump, near leg.  Returns the anchors the organ and the head hang from."""
    a = C.ATK
    t = (ph if walking else fr / 6.0)
    wind, strike = phase(a)
    sw = math.sin(2 * math.pi * t)
    bob = 0.8 * math.sin(4 * math.pi * ph) if walking else 0.4 * pulse
    px0, py0 = 15.0 + 2.0 * strike - 1.5 * wind, 44.0 + 3.0 * wind - 0.8 * strike + bob          # the hips (lower than the first Gullet: it is squatter)
    sx, sy = px0 + 5.0 + 1.5 * strike - 1.0 * wind, py0 - 11.0 + 0.5 * wind                    # the shoulders
    S = (sx + 1.0, sy + 2.0)

    def leg_pair(far_):
        f = C.step(ph + (0.5 if far_ else 0.0) + 0.25, (21.0 if far_ else 12.0), 8.0 if walking else 0.0, 3.5)
        hip = (px0 + (3.0 if far_ else -1.0), py0 + 3.0)
        knee = (hip[0] - 3.4, (hip[1] + f[1]) * 0.5 + 0.5)                                       # a bird's knee: the wrong way
        P.limb2(c, hip, knee, (f[0], f[1] - 1.0), 5.0, 3.0, GUL_FAR if far_ else GUL, near=not far_)
        c.rect(f[0] - 2, f[1] - 1, f[0] + 3, f[1], DARK)
    arm_far = ((S[0] - 3.0, S[1] + 6.0), (S[0] - 2.0 + 0.8 * sw, S[1] + 13.0))
    P.limb2(c, (S[0] - 2.0, S[1]), arm_far[0], arm_far[1], 2.8, 1.9, GUL_FAR, near=False)
    leg_pair(True)
    P.limb(c, (px0, py0 - 1.0), (sx, sy + 1.0), 8.6, GUL)
    blob(c, px0, py0 - 1.0, 5.6, 5.0, GUL, wet=False)
    if not open_chest:
        blob(c, sx - 1.0, sy + 1.0, 6.8 + 0.3 * pulse, 7.0, GUL)                                # the chest
    blob(c, sx - 5.4, sy - 2.2, 4.2, 4.4, GUL, wet=False)                                       # the hump of its back
    leg_pair(False)
    return {'a': a, 't': t, 'wind': wind, 'strike': strike, 'sw': sw, 'px0': px0, 'py0': py0, 'sx': sx, 'sy': sy, 'S': S}


def gul_arm(c, A, E, H):
    P.limb2(c, A['S'], E, H, 3.4, 2.3, GUL)
    blob(c, H[0], H[1], 1.7, 1.7, GUL, wet=False)


def gul_spit(c, M, strike, ph_t):
    if strike > 0.0:
        for i in range(1, 10):
            u = i / 9.0
            r = max(0.6, 1.8 - 1.1 * u)
            blob(c, M[0] + 2.7 * i * (0.55 + 0.45 * strike), M[1] + 0.35 * i + 0.26 * i * i, r, r, ACID, wet=(i < 3))
    else:
        C.drip(c, M[0], M[1] + 1.4, ph_t + 0.3, ACID['m'], ACID['l'], length=4.0)


# --------------------------------------------------------------------------------------------------------------------------------------------------------------- GULLET V2: THE BLOOM
PET = pal('7a5a82', '4e3258', '261230', 'b48ab8')              # the petals' outside: bruised mauve, not the body's slate
PET_IN = pal('d88aa0', 'a45874', '5a2a42', 'f4c0cc')            # their inside: raw, wet, pink


def bloom(c, ph, pulse, walking, fr):
    A = gul_body(c, ph, pulse, walking, fr)
    a, t, wind, strike, sw, sx, sy = A['a'], A['t'], A['wind'], A['strike'], A['sw'], A['sx'], A['sy']
    if a is None:
        fill = 0.50 + (0.12 * math.sin(4 * math.pi * ph) if walking else 0.12 * sw)
    elif a < 0:
        fill = 0.50 + 0.50 * wind
    else:
        fill = 1.0 - 0.75 * strike
    glow_ = (sx + 0.8, sy + 3.0)
    C.glow(c, glow_[0], glow_[1], 2.0 + 1.0 * fill, (180, 240, 64, 255))                          # the sac the acid is made in, seen through the skin
    # the stalk: the neck, drawn out into a thick see-through stem with the acid climbing it
    base = (sx + 1.5, sy - 4.0)
    p1 = add(base, key3(a, wind, strike, (0.0, -5.0), (3.0, -6.0), (5.0, -3.0)))
    p2 = add(base, key3(a, wind, strike, (2.5, -9.0), (2.0, -10.5), (11.0, -3.0)))
    hd = add(base, key3(a, wind, strike, (7.0 + 1.0 * sw, -11.5), (-1.5, -14.0), (16.0, 0.5)))
    n = 14
    pts = [bez3(base, p1, p2, hd, i / float(n)) for i in range(n + 1)]
    wdt = lambda s_: 8.6 - 2.8 * s_ + 1.6 * wind * math.sin(math.pi * s_)
    for i in range(n):
        P.limb(c, pts[i], pts[i + 1], wdt(i / float(n)), WALL)
    for i in range(n):
        s_ = (i + 0.5) / float(n)
        P.limb(c, pts[i], pts[i + 1], wdt(s_) - 2.6, ACID if s_ <= fill else EMPTY)
    mi = min(n - 1, int(fill * n))
    mx_, my_ = pts[mi]
    tdx, tdy = pts[mi + 1][0] - pts[mi][0], pts[mi + 1][1] - pts[mi][1]
    tl = math.hypot(tdx, tdy) or 1.0
    nx_, ny_ = -tdy / tl, tdx / tl
    hw = (wdt(mi / float(n)) - 2.6) * 0.5
    P.limb(c, (mx_ - nx_ * hw, my_ - ny_ * hw), (mx_ + nx_ * hw, my_ + ny_ * hw), 0.8, one((244, 255, 190, 255)))
    # the bloom: where the head was, a flower - five petals that are shut like a bud at rest, peel apart to cock the spit, and fold right back to fire it
    dx, dy = pts[n][0] - pts[n - 2][0], pts[n][1] - pts[n - 2][1]
    ln = math.hypot(dx, dy) or 1.0
    dx, dy = dx / ln, dy / ln
    jx, jy = -dy, dx
    opn = 0.10 + 0.55 * wind + 0.95 * strike                                                     # radians between neighbouring petals
    Lp = 8.2 + 0.8 * strike
    petals = []
    for k in (-2, -1, 1, 2, 0):
        ang = k * opn
        ca, sa = math.cos(ang), math.sin(ang)
        d2 = (dx * ca - dy * sa, dx * sa + dy * ca)
        petals.append((abs(k), k, (hd[0], hd[1]), (hd[0] + d2[0] * Lp * (1.0 - 0.10 * abs(k)), hd[1] + d2[1] * Lp * (1.0 - 0.10 * abs(k))), d2))
    petals.sort(key=lambda q: -q[0])
    mo = (hd[0] + dx * 1.2, hd[1] + dy * 1.2)
    if opn > 0.3:
        blob(c, mo[0] + dx * 1.2, mo[1] + dy * 1.2, 3.0, 2.2 + 2.4 * min(1.0, opn - 0.3), one('1a0a12'), wet=False)       # the throat, seen down between the petals
        if fill > 0.7 or strike > 0.0:
            blob(c, mo[0] + dx * 1.4, mo[1] + dy * 1.4, 1.6, 1.4, ACID, wet=False)
    for _, k, b0, b1, d2 in petals:
        pj = (-d2[1], d2[0])
        wp = 3.6 - 0.5 * abs(k)
        P.limb2(c, b0, ((b0[0] + b1[0]) * 0.5 + pj[0] * 0.5 * k * 0.3, (b0[1] + b1[1]) * 0.5 + pj[1] * 0.5 * k * 0.3), b1, wp, 0.7, PET, near=(k >= 0))
        if opn > 0.35:                                                                           # the wet pink inside of each petal, once they are open
            P.limb2(c, (b0[0] + d2[0] * 1.2, b0[1] + d2[1] * 1.2), ((b0[0] + b1[0]) * 0.5, (b0[1] + b1[1]) * 0.5), (b1[0] - d2[0] * 1.0, b1[1] - d2[1] * 1.0), wp * 0.55, 0.4, PET_IN, near=True)
        gul_dot(c, b0[0] + d2[0] * Lp * 0.45 + pj[0] * 0.7, b0[1] + d2[1] * Lp * 0.45 + pj[1] * 0.7, PET['ll'], 1)    # a pale speck on each: a boil
    for q in range(4):                                                                           # teeth at the throat's lip
        gul_dot(c, mo[0] + dx * 0.4 + jx * (q - 1.5) * 0.9, mo[1] + dy * 0.4 + jy * (q - 1.5) * 0.9, BONE, 1)
    E = key3(a, wind, strike, (sx + 3.0, sy + 6.0), (sx + 6.0, sy - 1.0), (sx - 4.0, sy + 5.0))
    H = key3(a, wind, strike, (sx + 4.0, sy + 13.0), (pts[3][0] + 2.0, pts[3][1] + 1.0), (sx - 9.0, sy + 11.0))
    gul_arm(c, A, E, H)
    gul_spit(c, (hd[0] + dx * (Lp - 1.0), hd[1] + dy * (Lp - 1.0)), strike, t)


# =================================================================================================================================================================== THE GULLET, ROUND TWO
# Owner, 2026-12-05, of the BLOOM above (a see-through stalk that rose out of the body and ended in a pink, spiked cap, spitting from its tip): "the neck and head look like a penis. Add in the spitting and we have
# an ejaculating cock monster". They were right, and every reason is in the drawing: a column of one width, a cap of another colour on its end, an opening in the cap, and a fluid that leaves it.  The rules round two is drawn under:
#   1. NO COLUMN: nothing stands up out of the body as a tube. The acid lives in a ROUNDED ORGAN (a belly, a pouch, a hump) about as wide as it is tall.
#   2. A HEAD IS A HEAD: a skull, a brow, an eye, a jaw with teeth - never a cap on a stalk.
#   3. NO PINK: the membrane is green, the raw edge where it comes out of the body is dark red, bone is bone.
#   4. THE SPIT IS VOMIT, not a jet: it leaves an open jaw as a fat gout and breaks into gobs of different sizes along a lobbed arc.
#   5. NOTHING HANGS BETWEEN THE LEGS, and nothing is a vertical slit with lips.
RAWR = pal('8a3040', '5a1a2c', '2c0c16', 'b85468')            # the raw edge where the organ comes out of the body: dark wet red (the bloom's was pink)
SKIN = GUL
SKIN_FAR = GUL_FAR
EYE = (238, 234, 130, 255)
HD.SHADOW.update({'lantern': (44, 34, 58), 'pouch': (44, 34, 58)})
HD.LIGHT.update({'lantern': (232, 224, 190), 'pouch': (232, 224, 190)})
HD.RIM.update({'lantern': (170, 255, 190), 'pouch': (170, 255, 190)})
HD.MOTTLE.update({'lantern': 0.35, 'pouch': 0.35})                # big plain skin: the speckle made a screen of dots on it
BONE2 = pal('d0c19c', '9c8c6e', '584c3a', 'ece2c6')                           # bone that is not paper-white (the first ribs read as straps)
VEIN_G = (30, 74, 30, 255)
VEIN_P = (98, 40, 92, 255)


def k1(a, wind, strike, rest, wk, st):
    """One pose NUMBER: rest -> the wind-up's peak -> the strike's peak."""
    if a is None:
        return rest
    return rest + (wk - rest) * wind if a < 0 else rest + (st - rest) * strike


def rot(p, th):
    ct, st = math.cos(th), math.sin(th)
    return (p[0] * ct - p[1] * st, p[0] * st + p[1] * ct)


def loc(H, th, p):
    """A point in the head's own frame (x forward along the face, y down it) placed in the drawing: th = 0 faces right, - turns the face up, + turns it down."""
    q = rot(p, th)
    return (H[0] + q[0], H[1] + q[1])


def g3_state(ph, pulse, walking, fr):
    a = C.ATK
    t = ph if walking else fr / 6.0
    wind, strike = phase(a)
    sw = math.sin(2 * math.pi * t)
    bob = 0.7 * math.sin(4 * math.pi * ph) if walking else 0.4 * pulse
    if a is None:
        fill = 0.50 + (0.12 * math.sin(4 * math.pi * ph) if walking else 0.12 * sw)
    elif a < 0:
        fill = 0.50 + 0.50 * wind
    else:
        fill = 1.0 - 0.78 * strike
    return a, t, wind, strike, sw, bob, fill


def edge_x(c, y):
    """The first painted column on design row y (the back of the body as drawn so far), in design px - so a knob of the spine sits ON the surface."""
    Y_ = int(y * C.K)
    if not (0 <= Y_ < P.CH):
        return None
    for X_ in range(P.CW):
        if c.px[X_, Y_][3] > 0:
            return X_ / C.K
    return None


def g3_neck(c, sx, sy, H, th):
    """A thick short neck from the shoulders to the back of the skull, so the head never floats (it is thrust well forward to spit)."""
    P.limb(c, (sx + 0.8, sy - 0.6), loc(H, th, (-1.7, 1.7)), 6.8, SKIN)


def g3_leg(c, ph, walking, hx, hy, home, far):
    """A short, thick, human leg: the knee forward, a broad flat foot (the Gullet is heavy and low; the owner's complaint about the spitter and the long-arm was that both were thin and insect-legged)."""
    f = C.step(ph + (0.5 if far else 0.0) + 0.25, home, 7.0 if walking else 0.0, 3.2)
    hip = (hx + (2.2 if far else -0.4), hy + 2.2)
    kn = ((hip[0] + f[0]) * 0.5 + 3.4, (hip[1] + f[1]) * 0.5 - 0.3)
    tone = SKIN_FAR if far else SKIN
    P.limb2(c, hip, kn, (f[0], f[1] - 1.5), 6.6, 4.4, tone, near=not far)
    blob(c, f[0] + 1.5, f[1] - 1.0, 3.8, 1.8, tone, wet=False)


def g3_arm(c, S, E, Hd, near=True, w0=4.6, w1=3.1):
    tone = SKIN if near else SKIN_FAR
    P.limb2(c, S, E, Hd, w0, w1, tone, near=near)
    blob(c, Hd[0], Hd[1], 2.3, 2.1, tone, wet=False)
    for q in (-1, 0, 1):                                                          # three bone claws, hooked down (the far hand's are dim: it is in shade)
        gul_dot(c, Hd[0] + 0.7 + 0.9 * q, Hd[1] + 1.5 + 0.3 * abs(q), BONE if near else (112, 102, 88, 255), 1)


def g3_trunk(c, hx, hy, sx, sy, pulse, chest_rx=6.2, spine_rows=()):
    P.limb(c, (hx, hy - 1.0), (sx, sy + 1.5), 9.8, SKIN)
    blob(c, hx, hy - 1.0, 6.4, 5.6, SKIN, wet=False)                              # hips and the lower belly
    blob(c, sx - 5.4, sy - 1.6, 4.8, 5.0, SKIN, wet=False)                        # the hump of the shoulders
    blob(c, sx - 0.8, sy + 1.2, chest_rx + 0.3 * pulse, 6.8, SKIN)                # the chest
    for yy in spine_rows:                                                         # the spine shows through the back: bone under stretched skin, sitting ON the back as drawn
        ex = edge_x(c, yy)
        if ex is not None:
            blob(c, ex + 0.7, yy, 1.25, 1.1, BONE2, wet=False)


def g3_head(c, H, th, gape, bar_jaw=False):
    """The head: skull, a heavy brow, a pale eye in a dark socket, a muzzle, a mouth, teeth. With `bar_jaw` the lower jaw is left to the caller (the pouch's bone bar)."""
    sk = loc(H, th, (0.0, 0.0))
    blob(c, sk[0], sk[1], 4.9, 4.5, SKIN)
    sn = loc(H, th, (3.0, 1.0))
    blob(c, sn[0], sn[1], 2.8, 2.1, SKIN, wet=False)                              # the muzzle
    mo = loc(H, th, (3.3, 2.6 + 0.2 * gape))
    blob(c, mo[0], mo[1], 2.8, 0.9 + 1.0 * gape, one('1a0a12'), wet=False)         # the mouth
    if not bar_jaw:
        jw = loc(H, th, (2.6, 3.6 + 1.7 * gape))
        blob(c, jw[0], jw[1], 2.9, 1.5, SKIN)                                     # the slack lower jaw
        for q in range(3):
            tp = loc(H, th, (1.9 + 0.95 * q, 3.0 + 1.5 * gape))
            gul_dot(c, tp[0], tp[1], BONE, 1)
    b = loc(H, th, (2.2, -2.0))
    blob(c, b[0], b[1], 2.5, 1.1, SKIN_FAR, wet=False)                            # a heavy brow
    e = loc(H, th, (1.8, -0.7))
    blob(c, e[0] + 0.3, e[1] + 0.3, 1.4, 1.2, one((22, 10, 26, 255)), wet=False)     # a dark socket...
    gul_dot(c, e[0], e[1], EYE, 2)                                                # ...with a small pale eye in it
    for q in range(4):
        tp = loc(H, th, (1.7 + 0.9 * q, 2.0))
        gul_dot(c, tp[0], tp[1], BONE, 1)                                         # the upper teeth


def g3_spit(c, M, strike, t, reach=23.0, wind=0.0):
    """Thrown from an open jaw: a fat gout at the lips that breaks into gobs of different sizes along a LOBBED arc - up, then down (never a thin level jet).  Before the strike a string of it hangs from the lip."""
    if strike <= 0.0:
        if wind > 0.45:
            blob(c, M[0], M[1] + 0.9, 1.5, 1.2, ACID, wet=True)                    # brimming at the lip
        else:
            C.drip(c, M[0], M[1] + 0.6, t + 0.3, ACID['m'], ACID['l'], length=4.0)
        return
    n = 12
    for i in range(n):
        u = i / float(n - 1)
        x = M[0] + reach * strike * (u ** 0.9)
        y = M[1] - 9.0 * strike * u + 24.0 * strike * u * u
        r = 0.9 + 1.7 * (1.0 - u) ** 1.3 + 0.45 * math.sin(i * 2.9)
        blob(c, x, y, max(0.7, r), max(0.7, r * (0.85 + 0.15 * math.sin(i * 1.7))), ACID, wet=(i < 4))


def d_ellipse(cx, cy, rx, ry):
    def f(x, y):
        nx, ny = (x - cx) / rx, (y - cy) / ry
        return (1.0 - math.sqrt(nx * nx + ny * ny)) * min(rx, ry)
    return f


def d_gourd(cx, top, bot, rtop, rmax, sway):
    """A hanging bag: narrow where it hangs from, fullest in its lower third, round at the bottom, swung sideways by `sway` at its foot."""
    def f(x, y):
        if y < top or y > bot:
            return 0.0
        u = (y - top) / max(0.1, bot - top)
        half = rtop + (rmax - rtop) * math.sin(0.5 * math.pi * min(1.0, u / 0.52)) if u < 0.52 else rmax * math.sqrt(max(0.0, 1.0 - ((u - 0.52) / 0.48) ** 2.0))
        half *= 1.0 + 0.05 * math.sin(u * 7.0 + 1.3)                                                                                     # sagged and stretched: not a perfect glass
        return half - abs(x - (cx + sway * u))
    return f


def sac_paint(c, depth, bbox, level, t, edge=1.15):
    """The inside of a see-through organ from its DEPTH function (design px to the nearest edge, <= 0 outside): a wall band round the edge, acid below the surface `level(x)`, dim glass above it, a bright line at the surface, bubbles climbing."""
    K = C.K
    x0, y0, x1, y1 = bbox
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    hw, hh = max(0.5, (x1 - x0) * 0.5), max(0.5, (y1 - y0) * 0.5)
    for Y_ in range(int(y0 * K), int(y1 * K) + 1):
        yy = (Y_ + 0.5) / K
        for X_ in range(int(x0 * K), int(x1 * K) + 1):
            xx = (X_ + 0.5) / K
            d = depth(xx, yy)
            if d <= 0.0:
                continue
            lit = -0.6 * (xx - cx) / hw - 0.45 * (yy - cy) / hh
            lv = level(xx)
            if d < edge:
                col = WALL['l'] if lit > 0.35 else (WALL['m'] if lit > -0.3 else WALL['d'])
            elif yy >= lv:
                col = ACID['ll'] if lit > 0.62 else (ACID['l'] if lit > 0.28 else (ACID['m'] if lit > -0.25 else ACID['d']))
            else:
                col = EMPTY['l'] if lit > 0.5 else (EMPTY['m'] if lit > -0.1 else EMPTY['d'])
            if d >= edge and abs(yy - lv) <= 0.5 / K:
                col = (244, 255, 190, 255)
            c.raw(X_, Y_, col)
    for q in range(5):
        sb = (q * 0.19 + 0.3 * t) % 1.0
        yy = y1 - 0.9 - sb * max(0.1, (y1 - level(cx)) - 1.4)
        xx = cx + hw * 0.45 * math.sin(q * 2.3 + 6.28 * t)
        if depth(xx, yy) > edge + 0.5 and yy > level(xx):
            put(c, xx, yy, (240, 255, 190, 255))


# --------------------------------------------------------------------------------------------------------------------------------------------------------------- A: THE LANTERN
def lantern(c, ph, pulse, walking, fr):
    """The torso IS the organ: a see-through belly pushed out through the front of the body, ringed by raw skin, with the ribs sprung from the spine and caged across it. A small see-through bulge under the jaw swells after the belly fills."""
    a, t, wind, strike, sw, bob, fill = g3_state(ph, pulse, walking, fr)
    hx, hy = 17.0 + 1.5 * strike - 1.5 * wind, 43.0 + 2.0 * wind - 0.8 * strike + bob
    sx, sy = hx + 5.5 + 2.5 * strike - 2.5 * wind, hy - 12.5 + 1.5 * wind + 0.8 * strike
    S = (sx + 0.5, sy + 2.0)
    g3_leg(c, ph, walking, hx, hy, hx + 8.0, True)
    g3_arm(c, (S[0] - 1.5, S[1]), (S[0] - 0.8, S[1] + 7.0), (S[0] - 0.2 + 0.8 * sw, S[1] + 14.0), near=False)
    g3_trunk(c, hx, hy, sx, sy, pulse, chest_rx=5.0, spine_rows=(sy - 3.0, sy + 2.5, sy + 8.0))
    g3_leg(c, ph, walking, hx, hy, hx + 1.5, False)
    th = k1(a, wind, strike, 0.30, -0.80, 0.55)
    H = add((sx + 6.8, sy - 2.2), key3(a, wind, strike, (0.8 * sw, 0.0), (-3.4, -4.0), (5.6, 3.0)))
    g3_neck(c, sx, sy, H, th)
    ox, oy = sx + 2.0 + 0.8 * strike, sy + 8.2 - 0.8 * strike
    rx, ry = 6.4 + 1.2 * wind - 1.4 * strike + 0.3 * pulse, 7.2 + 1.3 * wind - 2.2 * strike
    blob(c, ox, oy, rx + 1.1, ry + 1.1, RAWR)
    tilt = 0.30 * strike
    sac_paint(c, d_ellipse(ox, oy, rx, ry), (ox - rx, oy - ry, ox + rx, oy + ry), lambda x: oy + ry - fill * 2.0 * ry + tilt * (x - ox), t)
    for (vx0, vy0, vx1, vy1) in ((0.2, -0.6, 0.55, 0.0), (0.0, 0.3, 0.6, 0.7), (-0.3, 0.6, 0.1, 0.95)):         # veins across the membrane
        P.limb(c, (ox + rx * vx0, oy + ry * vy0), (ox + rx * vx1, oy + ry * vy1), 0.5, one(VEIN_G))
    spx = ox - rx * 0.86
    for q in range(4):                                                            # the ribs: sprung from the spine, bowed over the belly, tapering to a point
        yq = oy - ry * 0.80 + q * ry * 0.52
        P.limb2(c, (spx - 0.5, yq - 0.6), (ox + rx * 0.10, yq + 1.5 + 0.4 * q), (ox + rx * (0.82 - 0.06 * q), yq + 3.6 + 0.6 * q), 1.8, 0.8, BONE2)
        blob(c, spx - 0.1, yq - 0.3, 1.3, 1.15, BONE2, wet=False)                  # a vertebra at the root of each
    thr = max(0.0, min(1.0, (fill - 0.6) / 0.4)) if (a is None or a < 0) else 0.3 * fill
    N = loc(H, th, (-1.0, 4.4))
    rn = 2.8 + 1.4 * thr
    sac_paint(c, d_ellipse(N[0], N[1], rn, rn), (N[0] - rn, N[1] - rn, N[0] + rn, N[1] + rn), lambda x: N[1] + rn - max(0.04, thr) * 2.0 * rn, t, edge=1.0)
    gape = 0.5 + 0.8 * wind + 0.9 * strike
    g3_head(c, H, th, gape)
    E = key3(a, wind, strike, (S[0] + 4.5, S[1] + 6.5), (S[0] + 6.5, S[1] + 3.0), (S[0] + 7.0, S[1] + 5.0))
    Hh = key3(a, wind, strike, (ox + rx * 0.75, oy + ry * 0.5), (ox + rx * 0.8, oy - ry * 0.35), (ox + rx * 0.7, oy + ry * 0.2))
    g3_arm(c, S, E, Hh)
    g3_spit(c, loc(H, th, (5.4, 2.8 + 0.6 * gape)), strike, t, wind=wind)


# --------------------------------------------------------------------------------------------------------------------------------------------------------------- B: THE POUCH
def pouch(c, ph, pulse, walking, fr):
    """The lower jaw has stretched into a bag: a bar of bone with a rim of teeth, and hanging from it a see-through pouch of acid that swings as it walks. The head thrown back fills it; the head snapped forward flings it out over the teeth."""
    a, t, wind, strike, sw, bob, fill = g3_state(ph, pulse, walking, fr)
    hx, hy = 17.0 + 1.5 * strike - 1.5 * wind, 43.0 + 2.0 * wind - 0.8 * strike + bob
    sx, sy = hx + 5.0 + 2.5 * strike - 2.5 * wind, hy - 13.0 + 1.5 * wind + 0.8 * strike
    S = (sx + 0.5, sy + 2.0)
    g3_leg(c, ph, walking, hx, hy, hx + 8.0, True)
    g3_arm(c, (S[0] - 1.5, S[1]), (S[0] - 0.8, S[1] + 7.0), (S[0] - 0.2 + 0.8 * sw, S[1] + 14.0), near=False)
    g3_trunk(c, hx, hy, sx, sy, pulse, spine_rows=(sy - 3.0, sy + 2.5, sy + 8.0))
    g3_leg(c, ph, walking, hx, hy, hx + 1.5, False)
    th = k1(a, wind, strike, 0.18, -0.80, 0.60)
    H = add((sx + 7.4, sy - 3.4), key3(a, wind, strike, (0.8 * sw, 0.0), (-3.6, -5.0), (6.2, 2.2)))
    g3_neck(c, sx, sy, H, th)
    E = key3(a, wind, strike, (S[0] + 3.0 + 0.8 * sw, S[1] + 7.0), (S[0] + 5.0, S[1] + 5.0), (S[0] + 8.0, S[1] + 6.0))
    Hh = key3(a, wind, strike, (S[0] + 4.2 + 1.0 * sw, S[1] + 14.0), (S[0] + 6.5, S[1] + 11.0), (S[0] + 11.0, S[1] + 11.0))
    g3_arm(c, S, E, Hh)                                                           # the near arm hangs at its side: the pouch hangs in FRONT of it, in plain view
    gape = 0.5 + 0.8 * wind + 0.9 * strike
    hinge = loc(H, th, (-2.2, 2.8))
    chin = loc(H, th, (3.8, 3.8 + 1.6 * gape))
    top = min(hinge[1], chin[1]) + 0.4
    ln = 13.5 + 2.4 * wind - 3.6 * strike
    rmax = 6.4 + 1.2 * wind - 0.9 * strike
    cxp = (hinge[0] + chin[0]) * 0.5 + 0.8
    sway = (-1.9 * math.sin(2 * math.pi * (t - 0.12)) if walking else 0.7 * sw) + 1.4 * strike - 0.8 * wind
    bot = top + ln
    tilt = 0.32 * strike
    sac_paint(c, d_gourd(cxp, top, bot, rmax * 0.80, rmax, sway), (cxp - rmax - 2.0, top, cxp + rmax + 2.0, bot + 0.6),
              lambda x: bot - fill * (bot - top - 0.6) + tilt * (x - cxp), t, edge=1.5)
    for (vx0, vy0, vx1, vy1) in ((-0.3, 0.30, -0.1, 0.62), (0.3, 0.38, 0.4, 0.70), (0.0, 0.62, 0.15, 0.85)):          # veins across the bag
        P.limb(c, (cxp + sway * vy0 + rmax * vx0, top + ln * vy0), (cxp + sway * vy1 + rmax * vx1, top + ln * vy1), 0.5, one(VEIN_P))
    if strike <= 0.0 and wind < 0.45:
        C.drip(c, cxp + sway - 0.4, bot - 0.2, t + 0.1, ACID['m'], ACID['l'], length=3.0)         # it weeps through the wall at the foot
    blob(c, cxp + 0.3, top + 0.8, rmax * 0.62, 1.7, SKIN, wet=False)             # the skin of the jaw, bunched where the bag hangs from it
    P.limb(c, hinge, chin, 2.2, BONE2)                                            # the jaw: a bar of bone, the pouch's rim
    for q in range(5):
        u = 0.16 + 0.19 * q
        gul_dot(c, hinge[0] + (chin[0] - hinge[0]) * u, hinge[1] + (chin[1] - hinge[1]) * u - 1.5, BONE, 1)
    g3_head(c, H, th, gape, bar_jaw=True)
    g3_spit(c, (chin[0] + 1.8, chin[1] - 0.2), strike, t, wind=wind)


# =================================================================================================================================================================== register
FK = 1.5                                                                      # the flyers' drawing scale (drawn px per design px): one number to make all three bigger or smaller (the shipped flyer is 0.97)
GULLET2 = []                                                                  # filled below, after the functions exist
OVR = {}                                                                     # the death strips borrow the living poses with a few things changed (set and cleared by the death functions)


FLYER2 = [
    ('FLYER A  THE SEAM', seam, 'seam', FK, 68, 46),
    ('FLYER B  THE GAP', gap, 'gap', FK, 40, 40),
    ('FLYER C  THE SHARDS', shards, 'shards', FK, 50, 46),
]


GLOW = {'seam': seam_glow}                                                    # kinds whose light is laid on AFTER the grade / outline / rim passes


def render_f(fn, key, k, atk=None, walking=False, ph=0.0, fr=1, wd=40, ht=40):
    """One pose, drawn exactly as enemy_concepts.render() does (grade -> outline -> rim) on a cell of its own size, then - for the kinds that are light - the light."""
    C.CANVAS_W[key], C.CANVAS_H[key] = wd, ht
    if key not in GLOW:
        return X.render(fn, key, k, atk, walking, ph, fr, wd)
    with C.at_scale(k, wd, ht):
        c = P.Cel()
        C.ATK = atk
        try:
            fn(c, ph, math.sin(2 * math.pi * fr / 6.0), walking, fr)
        finally:
            C.ATK = None
        HD.grade(c.im, key)
        P._outline(c, (26, 14, 34), 0.8)
        HD.rim(c.im, key)
        c.px = c.im.load()
        GLOW[key](c, atk, walking, fr)
        return c.im


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp'
    from PIL import Image
    cells = []
    for name, fn, key, k, wd, ht in FLYER2:
        for (_, atk, walking, ph, fr) in X.POSES:
            cells.append(render_f(fn, key, k, atk, walking, ph, fr, wd, ht))
    w = sum(c.width for c in cells) + 8 * (len(cells) + 1)
    im = Image.new('RGBA', (w, max(c.height for c in cells) + 16), (88, 80, 78, 255))
    x = 8
    for c in cells:
        im.alpha_composite(c, (x, 8))
        x += c.width + 8
    im = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
    im.convert('RGB').save(os.path.join(out, 'flyer2_preview.png'))
    print('ok', im.size)
    rows = []
    for nm, fn, key in DEATHS:
        rows.append([render_death(fn, key, i) for i in range(6)])
    cw, ch = rows[0][0].size
    dim = Image.new('RGBA', (cw * 6 + 8 * 7, ch * 3 + 8 * 4), (88, 80, 78, 255))
    for r, row in enumerate(rows):
        for j, cc in enumerate(row):
            dim.alpha_composite(cc, (8 + j * (cw + 8), 8 + r * (ch + 8)))
    dim = dim.resize((dim.width * 2, dim.height * 2), Image.NEAREST)
    dim.convert('RGB').save(os.path.join(out, 'flyer2_death_preview.png'))
    print('death ok', dim.size)


GULLET2[:] = [('SPITTER A  THE LANTERN', lantern, 'lantern', 2.38, 72, None), ('SPITTER B  THE POUCH', pouch, 'pouch', 2.26, 72, None)]
GULLET_REJECTED = [('THE BLOOM', bloom, 'bloom', 2.0, 72, None)]

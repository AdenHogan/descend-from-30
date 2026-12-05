#!/usr/bin/env python3
"""Concept art for the three weak enemies (owner 2026-12-04, after the side-by-side: the standard, the crawler and THE DEEP are the best; the flyer, the spitter and the long-arm are the weakest - "the flyer
just seems like any menace", the spitter and the long-arm are "more of those insectlike long legged" designs, which the Deep already masters; each wants ONE wrong, specific, horrific feature and a silhouette
none of the others has).  Six options, two per enemy, drawn with the SAME generator as the shipped monsters (tools/art/creatures.py helpers, the grade / outline / rim passes), so what a sheet shows is what
would ship.  A PREVIEW ONLY: nothing here is wired into creatures.py, KINDS, SCALE, GOO or the enemy scenes (precedent: big_concepts.py).

    python3 tools/art/enemy_concept_sheets.py OUT_DIR      ->  concept_flyer / concept_spitter / concept_longarm .png (shipped vs A vs B, idle / walk / wind-up / strike), concept_cast.png, concept_silhouettes.png

    flyer    A THE SWARM       a loose cloud of black flecks that pulls itself into a screaming face for the strike
             B THE LEECH       an eel-thin wet thing that swims through the air; its front is nothing but a ring of tiny teeth
    spitter  A THE GULLET      a stooped figure with a huge see-through throat: the acid is seen climbing it before the spit
             B THE SWALLOWED   a bloated glassy sack on stumpy legs with a half-dissolved person screaming inside it
    longarm  A ONE ARM         short, wasted, one enormous arm that is plainly somebody else's (stitched on, raw red) and a spade of bone for a hand
             B THE STRETCHED   a person pulled far too tall: a long neck, a small screaming head, arms to the floor, clothes now too short

Every `kind(c, ph, pulse, walking, fr)` reads the global `C.ATK` (-1 wound up .. 0 rest .. +1 the strike) exactly as the shipped kinds do; `render(...)` draws one pose on a canvas that can be made WIDER than the
shipped 46-column design grid (`wd`) for a long reach or a stream of spit.  Wiring a winner in later also touches SCALE / GOO / ATTACK_STRIKE in creatures.py, the enemy scene's collision and hover, enemy_variety_test
and the animation audits.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import creatures as C
import creatures_hd as HD
import people as P
from creatures import blob, leg, step, veins, pal, one, glow, drip, teeth, G

# --- the hue passes the concept kinds are graded with (shadow / light / rim), the same idea as creatures_hd's tables
HD.SHADOW.update({'swarm': (24, 14, 44), 'leech': (70, 30, 64), 'gullet': (50, 40, 30), 'swallowed': (40, 52, 30), 'onearm': (30, 48, 56), 'stretched': (44, 40, 66)})
HD.LIGHT.update({'swarm': (190, 170, 220), 'leech': (255, 226, 214), 'gullet': (236, 224, 160), 'swallowed': (230, 240, 170), 'onearm': (200, 226, 214), 'stretched': (226, 220, 236)})
HD.RIM.update({'swarm': (150, 190, 255), 'leech': (190, 220, 255), 'gullet': (170, 255, 190), 'swallowed': (180, 255, 190), 'onearm': (170, 230, 255), 'stretched': (180, 200, 255)})


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def bez(p0, p1, p2, t):
    u = 1.0 - t
    return (u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0], u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1])


def dot(c, x, y, col, n=2):
    """An n x n block of drawn pixels at design (x, y)."""
    X, Y = int(round(x * C.K)), int(round(y * C.K))
    for dy in range(n):
        for dx in range(n):
            c.raw(X + dx, Y + dy, col)


# =================================================================================================================================================================== FLYER A: THE SWARM
FLY_BODY = ((40, 28, 56, 255), (26, 18, 38, 255), (96, 82, 122, 255))     # body, shadow, glint
_SW = {}


def _swarm_model(n=300, seed=5):
    """Every fleck's home in the cloud, how it orbits, and where it goes on the face. The face is DRAWN IN DARKS, as a stipple is: the flecks gather where a face is dark (two eye sockets, the brows, the nostrils, a
    screaming mouth) and thin out where it is light (forehead, cheeks), with a ragged ring for the jaw - so it reads as a face on any wall, not as an outline."""
    if n in _SW:
        return _SW[n]
    rng = random.Random(seed)
    face = []
    gsz = {}

    def add(x, y, g):
        face.append((x, y))
        gsz[(x, y)] = g

    def fill(cx, cy, rx, ry, k, jitter=0.0, g=2):
        for _ in range(k):
            while True:
                x, y = rng.uniform(-1, 1), rng.uniform(-1, 1)
                if x * x + y * y <= 1.0:
                    break
            add(cx + rx * x + rng.uniform(-jitter, jitter), cy + ry * y, g)
    for s_ in (-1, 1):
        fill(s_ * 4.9, -4.2, 3.2, 3.8, 34, g=3)                              # the eye sockets: packed dark
        for i in range(11):                                                  # the brows: heavy, slanting down toward the nose
            add(s_ * (9.6 - i * 0.78), -10.2 + i * 0.34, 2)
            add(s_ * (9.6 - i * 0.78), -9.0 + i * 0.34, 2)
        for i in range(9):                                                   # a tear-streak under each eye: it is weeping
            add(s_ * (5.2 + 0.1 * i), 0.8 + i * 1.15, 2)
    fill(0.0, 9.0, 4.4, 6.6, 70, g=3)                                        # the mouth: a long open scream, packed dark round a red throat
    fill(0.0, 1.8, 1.0, 3.2, 9)                                              # the bridge of the nose
    for s_ in (-1, 1):
        fill(s_ * 2.0, 4.6, 1.0, 0.9, 5)                                     # the nostrils
    for i in range(46):                                                      # the jaw and the sides of the face: a ragged ring
        a = 2 * math.pi * i / 46.0
        x, y = 12.4 * math.cos(a) + rng.uniform(-0.6, 0.6), 15.8 * math.sin(a) + rng.uniform(-0.6, 0.6)
        if y > -9.0 or abs(x) > 9.0:                                         # (the top of the head is left to the cloud: it frays upward)
            add(x, y, 2)
    for s_ in (-1, 1):                                                       # cheekbones: a few light flecks under each eye, hollows below
        fill(s_ * 8.6, 3.0, 2.0, 2.4, 6)
    fill(0.0, -11.5, 6.0, 2.6, 8)                                            # the forehead: sparse
    while len(face) < n:
        a = rng.uniform(0, 2 * math.pi)
        r = 14.5 * rng.random() ** 0.5
        add(r * 0.82 * math.cos(a), r * math.sin(a), 2)
    face = face[:n]
    rng.shuffle(face)
    fl = []
    for i in range(n):
        r = (rng.random() ** 0.62)
        th = rng.uniform(0, 2 * math.pi)
        fl.append({'r': r, 'th': th, 'm': rng.choice((1, 1, 2, -1, -2, 3, -3)), 'rw': rng.uniform(0.0, 6.28), 'sz': rng.choice((1, 2, 2, 2, 3)), 'tgt': face[i], 'gs': gsz.get(face[i], 2),
                   'lag': rng.uniform(0.0, 0.35), 'wing': rng.random() < 0.45, 'dir': rng.choice((-1, 1)), 'halo': rng.random() < 0.13})
    _SW[n] = fl
    return fl


def swarm(c, ph, pulse, walking, fr):
    a = C.ATK
    cx, cy = 22.0, 38.0
    t = (ph if walking else fr / 6.0)
    drift = 1.4 * math.sin(2 * math.pi * t) if walking else 0.0
    w = 0.0                                                                    # 0 = a cloud, 1 = the face
    tight = 1.0
    if a is not None:
        if a < 0:
            tight = 1.0 + 0.55 * a                                             # it draws in on itself: the tell
        else:
            w = smooth(a * 1.15)
    fl = _swarm_model()
    order = sorted(range(len(fl)), key=lambda i: fl[i]['r'])
    for i in order:
        f = fl[i]
        th = f['th'] + 2 * math.pi * f['m'] * t * (1.6 if (a is not None and a < 0) else 1.0)
        rr = f['r'] * tight
        hx = cx + drift + rr * 13.0 * math.cos(th) + 1.6 * math.sin(2 * math.pi * 2 * t + f['rw'])
        hy = cy + rr * 10.5 * math.sin(th) * 0.9 + 1.4 * math.cos(2 * math.pi * 3 * t + f['rw'])
        tx, ty = cx + 1.0 + f['tgt'][0], cy - 3.0 + f['tgt'][1]
        ww = smooth((w - f['lag']) / (1.0 - f['lag'])) if w > 0 else 0.0
        if f['halo']:
            ww *= 0.12                                                         # a few never join it: it is still a swarm
        x = hx + (tx - hx) * ww + (1 - ww) * 0.0
        y = hy + (ty - hy) * ww
        body, shade, glint = FLY_BODY
        n = f['gs'] if ww > 0.5 else f['sz']
        # wings: two pale pixels either side of the body, only when it is flying free
        if f['wing'] and ww < 0.6:
            dot(c, x - 1.3 * f['dir'], y - 1.1, (110, 100, 130, 255), 1)
            dot(c, x + 0.4 * f['dir'], y - 1.4, (96, 88, 118, 255), 1)
        dot(c, x, y, shade, n)
        dot(c, x, y, body, max(1, n - 1))
        if n >= 2 and f['rw'] > 3.4:
            dot(c, x, y, glint, 1)
    if w > 0.55:                                                               # the mouth is a throat, not a hole: something dark red at the back of it
        k = smooth((w - 0.55) / 0.45)
        blob(c, cx + 1.0, cy - 3.0 + 9.0, 2.5 * k, 4.8 * k, pal('7a1428', '4a0a1c', '200410', 'c03a54'), wet=False)
        blob(c, cx + 1.0, cy - 3.0 + 10.0, 1.2 * k, 2.6 * k, one('1a0208'), wet=False)


# =================================================================================================================================================================== FLYER B: THE LEECH
LEECH = pal('c4a39e', '8a6670', '4a3040', 'ecd6cc')
LEECH_BACK = pal('8a6670', '5e404e', '2e1c28', 'b08a90')
LIP = pal('d88a8a', '9a4a58', '5a2230', 'f0b4b0')


def leech(c, ph, pulse, walking, fr):
    a = C.ATK
    t = (ph if walking else fr / 6.0)
    amp = 4.2
    lunge = 0.0
    coil = 0.0
    if a is not None:
        coil = max(0.0, -a)
        lunge = max(0.0, a)
    n = 22
    hx, hy = 34.0 + 3.0 * lunge - 7.0 * coil, 34.0 + 3.0 * coil
    pts = []
    for i in range(n + 1):
        s = i / float(n)                                                       # 0 = the head, 1 = the tail
        wave = math.sin(2 * math.pi * (1.35 * s - t)) * amp * (0.35 + 0.9 * s) * (1.0 - 0.75 * lunge)
        rise = (1.0 + 2.0 * coil) * math.sin(math.pi * min(1.0, s * 1.4)) * -3.0 * coil
        x = hx - 38.0 * s * (1.0 - 0.38 * coil) + 3.0 * math.sin(math.pi * s) * coil
        y = hy + wave + rise + 3.0 * s * s
        pts.append((x, y))
    wid = lambda s: (3.2 + 2.6 * math.sin(math.pi * min(1.0, 0.18 + s * 1.15)) * (1.0 - s) + 3.4 * max(0.0, 1.0 - s * 7.0)) * (0.5 + 0.5 * (1.0 - s)) + 0.5
    for i in range(n, 0, -1):                                                  # tail first, so the head overlaps it
        s = i / float(n)
        P.limb(c, pts[i], pts[i - 1], wid(s) * 1.05, LEECH_BACK, near=True)
    for i in range(n, 0, -1):                                                  # the pale belly / flank, thinner, along the lit side
        s = i / float(n)
        p0, p1 = pts[i], pts[i - 1]
        P.limb(c, (p0[0], p0[1] + 0.5 * wid(s) * 0.35), (p1[0], p1[1] + 0.5 * wid(s - 1.0 / n) * 0.35), wid(s) * 0.62, LEECH)
    # the seven gill slits behind the head: the thing that says "lamprey"
    for g in range(7):
        s = 0.16 + g * 0.045
        i = int(s * n)
        x, y = pts[i]
        dot(c, x - 0.3, y - 0.9, (58, 24, 40, 255), 1)
        dot(c, x - 0.3, y - 0.2, (58, 24, 40, 255), 1)
    for s in (0.35, 0.5, 0.62, 0.74):                                          # mottle along the back
        i = int(s * n)
        blob(c, pts[i][0], pts[i][1] - 1.2, 1.2, 0.8, LEECH_BACK, wet=False)
    # the sucker: a funnel opening toward the front, seen a little from the side: lips, a ring of teeth, a rasp, a throat
    open_ = 0.55 + 0.75 * lunge - 0.3 * coil + 0.08 * pulse
    mx, my = pts[0][0] + 1.4, pts[0][1]
    ry = 3.6 + 4.4 * open_
    rx = 2.1 + 1.6 * open_
    blob(c, mx - 1.0, my, rx + 1.6, ry + 0.8, LIP)                             # the lips
    blob(c, mx, my, rx + 0.2, ry - 0.8, one('4a0a1c'), wet=False)             # the mouth's cup
    blob(c, mx + 0.4, my + 0.2, max(0.8, rx - 1.0), max(1.0, ry - 2.6), one('1a0208'), wet=False)
    nt = 15 if lunge > 0.3 else 11
    for q in range(nt):                                                        # ring of tiny teeth, none the same
        ang = 2 * math.pi * (q + 0.3 * math.sin(q * 2.1)) / nt
        px_, py_ = mx + rx * math.cos(ang), my + (ry - 0.9) * math.sin(ang)
        ln = 1.2 + 0.9 * abs(math.sin(q * 1.7)) + 0.6 * lunge
        P.limb(c, (px_, py_), (px_ - 0.8 * ln * math.cos(ang) * 0.6, py_ - ln * math.sin(ang) * 0.85), 0.75, one('f4eed8'))
    for q in range(5):                                                         # the rasp in the middle
        dot(c, mx + 0.2 + 0.5 * math.cos(q * 1.26), my - 0.2 + 1.3 * math.sin(q * 1.26), (236, 226, 196, 255), 1)
    if lunge > 0.4 or fr % 3 == 0:
        drip(c, mx - 0.6, my + ry + 1.0, t + 0.2, (170, 70, 90, 255), (236, 170, 180, 255), length=3.0)


# =================================================================================================================================================================== render
def render(fn, key, k, atk=None, walking=False, ph=0.0, fr=1, wd=None):
    with C.at_scale(k):
        if wd:
            P.CW = int(wd * k)                                                     # a wider canvas for the long reaches and the spit (at_scale puts it back)
        c = P.Cel()
        C.ATK = atk
        try:
            fn(c, ph, math.sin(2 * math.pi * fr / 6.0), walking, fr)
        finally:
            C.ATK = None
        HD.grade(c.im, key)
        P._outline(c, (26, 14, 34), 0.8)
        HD.rim(c.im, key)
        return c.im


POSES = (('idle', None, False, 0.0, 1), ('walk', None, True, 0.1, 2), ('wind-up', -1.0, False, 0.25, 4), ('strike', 1.0, False, 0.25, 5))
CONCEPTS = [
    ('FLYER A  THE SWARM', swarm, 'swarm', 1.4, None),
    ('FLYER B  THE LEECH', leech, 'leech', 1.2, None),
]


# ================================================================================================================================================================
# the spitter and long-arm options (part 2)
# ================================================================================================================================================================
BONE = (236, 226, 196, 255)
DARK = (10, 6, 16, 255)


def bez3(p0, p1, p2, p3, t):
    u = 1.0 - t
    return (u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0],
            u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def phase(a):
    """-> (wind, strike): how far into the wind-up / the strike the frame is (0..1 each)."""
    if a is None:
        return 0.0, 0.0
    return max(0.0, -a), max(0.0, a)


def key3(a, wind, strike, rest, wk, st):
    """Interpolate a pose value: rest -> the wind-up's peak -> the strike's peak."""
    if a is None:
        return rest
    return lerp(rest, wk, wind) if a < 0 else lerp(rest, st, strike)


# =================================================================================================================================================================== SPITTER A: THE GULLET
GUL = pal('50466a', '342c4a', '181230', '8478a2')           # slick slate-violet skin, wet-looking
GUL_FAR = pal('342c4a', '201a34', '0e0a1c', '584e72')
WALL = pal('7a8a5c', '4e5c3a', '28321c', 'b4c490')          # the throat's membrane
ACID = pal('b4f040', '62ac20', '2c6410', 'eaffa8')
EMPTY = pal('44543a', '2c3a26', '16200f', '6a8250')            # the throat above the acid: dim, still glass


def gullet_a(c, ph, pulse, walking, fr):
    a = C.ATK
    t = (ph if walking else fr / 6.0)
    wind, strike = phase(a)
    sw = math.sin(2 * math.pi * t)
    bob = 0.8 * math.sin(4 * math.pi * ph) if walking else 0.4 * pulse
    px0, py0 = 15.0 + 2.0 * strike - 1.5 * wind, 42.0 + 3.2 * wind - 0.8 * strike + bob          # the hips
    sx, sy = px0 + 6.0 + 1.5 * strike - 1.0 * wind, py0 - 13.0 + 0.5 * wind                     # the shoulders: forward of the hips, it stoops
    if a is None:
        fill = 0.52 + (0.12 * math.sin(4 * math.pi * ph) if walking else 0.12 * sw)
    elif a < 0:
        fill = 0.52 + 0.48 * wind
    else:
        fill = 1.0 - 0.75 * strike
    S = (sx + 1.0, sy + 2.0)
    arm_far = ((S[0] - 3.0, S[1] + 7.0), (S[0] - 2.0 + 0.8 * sw, S[1] + 14.0))

    def leg_pair(far_):
        f = step(ph + (0.5 if far_ else 0.0) + 0.25, (21.0 if far_ else 12.0), 8.0 if walking else 0.0, 3.5)
        hip = (px0 + (3.0 if far_ else -1.0), py0 + 3.0)
        knee = (hip[0] - 3.4, (hip[1] + f[1]) * 0.5 + 0.5)                                       # a bird's knee: the wrong way
        P.limb2(c, hip, knee, (f[0], f[1] - 1.0), 5.4, 3.2, GUL_FAR if far_ else GUL, near=not far_)
        c.rect(f[0] - 2, f[1] - 1, f[0] + 3, f[1], DARK)
    P.limb2(c, (S[0] - 2.0, S[1]), arm_far[0], arm_far[1], 3.0, 2.0, GUL_FAR, near=False)
    leg_pair(True)
    P.limb(c, (px0, py0 - 1.0), (sx, sy + 1.0), 9.5, GUL)
    blob(c, px0, py0 - 1.0, 6.0, 5.4, GUL, wet=False)
    blob(c, sx - 1.0, sy + 1.0, 7.4 + 0.3 * pulse, 7.6, GUL)                                    # the chest
    blob(c, sx - 6.0, sy - 2.5, 4.4, 4.6, GUL, wet=False)                                       # the hump of its back
    glow(c, sx + 0.8, sy + 3.6, 2.2 + 1.1 * fill, (180, 240, 64, 255))                           # the sac the acid is made in, seen through the skin
    leg_pair(False)
    # the throat: from the chest to the head, a thick tube you can see through; the acid is in it, as high as `fill`
    base = (sx + 1.5, sy - 5.0)
    p1 = add(base, key3(a, wind, strike, (-0.5, -6.0), (4.0, -7.0), (6.0, -3.0)))
    p2 = add(base, key3(a, wind, strike, (2.5, -11.0), (3.0, -13.0), (13.0, -2.0)))
    hd = add(base, key3(a, wind, strike, (8.0 + 1.0 * sw, -13.5), (-2.5, -16.5), (19.0, 1.0)))
    n = 16
    pts = [bez3(base, p1, p2, hd, i / float(n)) for i in range(n + 1)]
    wdt = lambda s: 10.2 - 3.4 * s + 1.8 * wind * math.sin(math.pi * s)
    for i in range(n):
        P.limb(c, pts[i], pts[i + 1], wdt(i / float(n)), WALL)
    for i in range(n):
        s = (i + 0.5) / float(n)
        P.limb(c, pts[i], pts[i + 1], wdt(s) - 2.8, ACID if s <= fill else EMPTY)
    mi = min(n - 1, int(fill * n))
    mx_, my_ = pts[mi]                                                                          # the acid's surface: a bright line ACROSS the tube
    tdx, tdy = pts[mi + 1][0] - pts[mi][0], pts[mi + 1][1] - pts[mi][1]
    tl = math.hypot(tdx, tdy) or 1.0
    nx_, ny_ = -tdy / tl, tdx / tl
    hw = (wdt(mi / float(n)) - 2.8) * 0.5
    P.limb(c, (mx_ - nx_ * hw, my_ - ny_ * hw), (mx_ + nx_ * hw, my_ + ny_ * hw), 0.8, one((244, 255, 190, 255)))
    for q in range(5):                                                                          # bubbles climbing the acid
        s = ((q * 0.19 + 0.3 * t) % 1.0) * max(0.05, fill - 0.05)
        i = min(n - 1, int(s * n))
        dot(c, pts[i][0] + 0.9 * math.sin(q * 2.0 + 6.28 * t), pts[i][1], (240, 255, 190, 255), 1)
    # the head: a small skull behind a slack, open mouth; the throat is the mouth's back
    dx, dy = pts[n][0] - pts[n - 2][0], pts[n][1] - pts[n - 2][1]
    ln = math.hypot(dx, dy) or 1.0
    dx, dy = dx / ln, dy / ln
    jx, jy = -dy, dx
    gape = 0.4 + 0.6 * wind + 0.9 * strike
    cr = (hd[0] - dx * 1.2 - jx * 1.7, hd[1] - dy * 1.2 - jy * 1.7)
    blob(c, cr[0], cr[1], 4.3, 3.9, GUL)
    mo = (hd[0] + dx * 1.4 + jx * 0.6, hd[1] + dy * 1.4 + jy * 0.6)
    blob(c, mo[0], mo[1], 3.0, 3.2 + 0.5 * gape, one('1a0a12'), wet=False)
    if fill > 0.8:
        blob(c, mo[0], mo[1], 1.6, 1.8, ACID, wet=False)
    jw = (hd[0] + dx * 0.6 + jx * (3.0 + 1.6 * gape), hd[1] + dy * 0.6 + jy * (3.0 + 1.6 * gape))
    blob(c, jw[0], jw[1], 3.3, 2.1, GUL)
    for ang in (-72, -50, -28):                                                              # small bone teeth round the front of the mouth
        ca, sa = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        dot(c, mo[0] + (dx * ca + jx * sa) * 3.1, mo[1] + (dy * ca + jy * sa) * 3.4, BONE, 1)
    # the near arm
    E, H = key3(a, wind, strike, (S[0] + 2.0 + 0.8 * sw, S[1] + 7.0), (S[0] + 6.0, S[1] - 1.0), (S[0] - 5.0, S[1] + 5.0)), \
        key3(a, wind, strike, (S[0] + 3.5 + 1.2 * sw, S[1] + 14.0), (base[0] + 2.0, base[1] + 1.0), (S[0] - 10.0, S[1] + 11.0))
    P.limb2(c, S, E, H, 3.6, 2.4, GUL)
    blob(c, H[0], H[1], 1.7, 1.7, GUL, wet=False)
    # the spit
    M = (hd[0] + dx * 3.0 + jx * 0.6, hd[1] + dy * 3.0 + jy * 0.6)
    if strike > 0.0:
        for i in range(1, 10):
            u = i / 9.0
            r = max(0.6, 1.8 - 1.1 * u)
            blob(c, M[0] + 2.7 * i * (0.55 + 0.45 * strike), M[1] + 0.35 * i + 0.26 * i * i, r, r, ACID, wet=(i < 3))
    else:
        drip(c, jw[0], jw[1] + 1.6, t + 0.3, ACID['m'], ACID['l'], length=4.0)


# =================================================================================================================================================================== SPITTER B: THE SWALLOWED
SW_SKIN = pal('b8b094', '7c7864', '403e38', 'dcd4b8')
MEMB = pal('6a8a50', '44623a', '24401e', 'a4c47c')
LIQ = pal('9ccc3c', '5a9024', '285c12', 'dcf890')
FIG = pal('d0c8b0', '90a078', '4e6044', 'f0ecd4')


def swallowed(c, ph, pulse, walking, fr):
    a = C.ATK
    t = (ph if walking else fr / 6.0)
    wind, strike = phase(a)
    sw = math.sin(2 * math.pi * t)
    bob = 0.7 * math.sin(4 * math.pi * ph) if walking else 0.35 * pulse
    swell = 1.0 + 0.10 * wind - 0.24 * strike
    rx, ry = 16.0 * swell, 13.0 * swell
    sx, sy = 20.0 + (0.8 * sw if walking else 0.0) - 1.0 * strike, 51.0 - ry + bob
    for far_ in (True, False):                                                                  # stumpy legs under the sack
        f = step(ph + (0.5 if far_ else 0.0) + 0.25, sx + (8.0 if far_ else -6.0), 6.0 if walking else 0.0, 2.5)
        hip = (sx + (6.0 if far_ else -6.0), 46.0 + bob)
        knee = (hip[0] + (1.8 if far_ else -1.8), (hip[1] + f[1]) * 0.5)
        P.limb2(c, hip, knee, (f[0], f[1] - 1.0), 5.2, 3.8, SW_SKIN, near=not far_)
        c.rect(f[0] - 2, f[1] - 1, f[0] + 3, f[1], (30, 26, 24, 255))
    # the neck and head, small, on the sack's upper front
    nb = (sx + rx * 0.5, sy - ry * 0.62)
    head = add(nb, key3(a, wind, strike, (5.5 + 0.8 * sw, -7.0), (1.0, -10.5), (13.0, -2.5)))
    P.limb(c, add(nb, (-1.5, 1.0)), head, 5.6 - 1.4 * strike, SW_SKIN)
    if wind > 0.0:
        u = smooth(wind)
        bx, by = lerp(nb, head, 0.2 + 0.7 * u)
        blob(c, bx, by, 2.4, 2.4, LIQ, wet=False)                                               # a gulp climbing the neck
    # the sack: a glassy membrane, full of acid
    blob(c, sx, sy, rx, ry, MEMB)
    blob(c, sx + 0.4, sy + 0.2, rx - 1.5, ry - 1.5, LIQ, wet=False)
    # the half-dissolved person: curled, screaming, one hand flat to the glass
    fy = 1.0 * sw * (0.0 if a is not None else 1.0) + 2.4 * strike - 1.2 * wind
    face = (sx + 3.0 + 1.5 * wind, sy - 2.2 + fy)
    dis = lambda x, y: ((int(x * 2.0) * 7 + int(y * 2.0) * 13) % 5) != 0
    P.limb(c, (face[0] - 1.0, face[1] + 2.0), (sx - 6.0, sy + 6.0 + fy), 6.4, FIG)
    blob(c, sx - 2.0, sy + 8.0 + fy, 3.6, 2.6, FIG, wet=False, keep=dis)
    P.limb2(c, (face[0] - 1.0, face[1] + 2.4), (sx + 6.0, sy + 3.5 + fy), (sx + 10.0 + 1.2 * wind, sy + 1.5 + fy), 2.4, 1.8, FIG)
    hx, hy = sx + 10.4 + 1.2 * wind, sy + 1.5 + fy
    for k in range(4):                                                                          # fingers splayed on the glass
        an = -1.2 + 0.7 * k
        P.limb(c, (hx, hy), (hx + 2.8 * math.cos(an), hy + 2.8 * math.sin(an)), 0.9, FIG)
    blob(c, face[0], face[1], 3.3, 3.5, FIG)
    dot(c, face[0] - 1.9, face[1] - 1.2, (28, 40, 24, 255), 2)                                  # the face: two holes and a mouth wide open
    dot(c, face[0] + 0.4, face[1] - 1.2, (28, 40, 24, 255), 2)
    blob(c, face[0] - 0.4, face[1] + 1.9, 0.9, 1.3 + 0.4 * wind, one('1c2818'), wet=False)
    for q in range(6):                                                                          # bubbles
        bxq = sx - 9.0 + q * 3.6 + 1.2 * math.sin(q * 2.3 + 6.28 * t)
        byq = sy + ry - 1.0 - ((q * 0.17 + t) % 1.0) * (2 * ry - 2.0)
        if ((bxq - sx) / (rx - 2.2)) ** 2 + ((byq - sy) / (ry - 2.2)) ** 2 < 1.0:
            dot(c, bxq, byq, (236, 255, 190, 255), 1)
    for (a0, a1, a2) in ((200, 235, 3.0), (120, 150, -2.0), (-20, 20, 2.0)):                      # veins in the glass, dark, near the rim
        pv = [(sx + (rx - 2.6 + 0.9 * math.sin(k * 3.0)) * math.cos(math.radians(a0 + (a1 - a0) * k / 4.0)), sy + (ry - 2.6 + 0.9 * math.sin(k * 3.0)) * math.sin(math.radians(a0 + (a1 - a0) * k / 4.0))) for k in range(5)]
        for q in range(4):
            P.limb(c, pv[q], pv[q + 1], 0.9, one('3a6a1e'))
    for ang in (-78, -66, -54, -42, -30):                                                       # the glassy shine along the upper right
        rr = math.radians(ang)
        dot(c, sx + (rx - 1.2) * math.cos(rr), sy + (ry - 1.2) * math.sin(rr), (246, 255, 220, 255), 1)
    # the near arm, stubby, hanging off the front of the sack
    S = (sx + rx * 0.72, sy + 3.0)
    E = key3(a, wind, strike, (S[0] + 3.0, S[1] + 6.0), (S[0] + 5.0, S[1] - 2.0), (S[0] - 2.0, S[1] + 8.0))
    Hd = key3(a, wind, strike, (S[0] + 5.0 + sw, S[1] + 12.0), (S[0] + 6.0, S[1] - 9.0), (S[0] - 4.0, S[1] + 14.0))
    P.limb2(c, S, E, Hd, 3.4, 2.4, SW_SKIN)
    blob(c, Hd[0], Hd[1], 1.8, 1.8, SW_SKIN, wet=False)
    # the head itself: bald, blank, a wide slack mouth
    gape = 0.3 + 0.9 * wind + 1.1 * strike
    blob(c, head[0], head[1], 4.3, 3.9, SW_SKIN)
    blob(c, head[0] + 2.3, head[1] + 1.0, 2.2 + 0.6 * gape, 1.9 + 1.1 * gape, one('1c1410'), wet=False)
    if wind > 0.4 or strike > 0.0:
        blob(c, head[0] + 2.0, head[1] + 1.2, 1.2, 1.0 + 0.6 * gape, LIQ, wet=False)
    blob(c, head[0] + 1.2, head[1] + 3.2 + 0.7 * gape, 2.3, 1.4, SW_SKIN, wet=False)
    M = (head[0] + 4.2, head[1] + 1.8)
    if strike > 0.0:
        for i in range(1, 10):
            u = i / 9.0
            r = max(0.6, 1.8 - 1.1 * u)
            blob(c, M[0] + 2.7 * i * (0.55 + 0.45 * strike), M[1] + 0.35 * i + 0.26 * i * i, r, r, LIQ, wet=(i < 3))
    else:
        drip(c, head[0] + 1.4, head[1] + 4.4, t + 0.3, LIQ['m'], LIQ['l'], length=4.0)


# =================================================================================================================================================================== LONG-ARM A: ONE ARM
ONE_BODY = pal('8ea298', '5e7270', '34424a', 'c4d8cc')         # the wasted body: cold grey-green
ONE_FAR = pal('5e7270', '3c4c52', '1c262c', '8aa098')
ONE_ARM = pal('b87260', '84483e', '3e1e24', 'e8a890')          # the arm: raw red-brown meat, thick, somebody else's
ONE_BONE = pal('dccfa4', 'a89a74', '5e5238', 'f6ecc8')         # the spade of a hand


def one_arm(c, ph, pulse, walking, fr):
    a = C.ATK
    t = (ph if walking else fr / 6.0)
    wind, strike = phase(a)
    sw = math.sin(2 * math.pi * t)
    bob = 0.9 * math.sin(4 * math.pi * ph) if walking else 0.5 * pulse
    lean = 3.0 * strike - 2.5 * wind
    hx, hy = 14.0 + lean * 0.6, 45.0 + bob + 1.5 * wind
    sx, sy = hx + 3.0 + lean, hy - 12.0 + 1.0 * wind
    S2 = (sx - 3.0, sy + 1.0)
    P.limb2(c, S2, (S2[0] + 1.0, S2[1] + 8.0), (S2[0] + 3.0 + 0.6 * sw, S2[1] + 14.0), 2.4, 1.5, ONE_FAR, near=False)       # the withered arm
    for far_ in (True, False):
        f = step(ph + (0.5 if far_ else 0.0) + 0.25, (hx + 6.0) if far_ else (hx - 4.0), 7.0 if walking else 0.0, 3.0)
        hip = (hx + (2.0 if far_ else -1.0), hy)
        knee = (hip[0] + 3.0, (hip[1] + f[1]) * 0.5)
        P.limb2(c, hip, knee, (f[0], f[1] - 1.0), 6.2, 4.2, ONE_FAR if far_ else ONE_BODY, near=not far_)
        c.rect(f[0] - 2, f[1] - 1, f[0] + 3, f[1], DARK)
    P.limb(c, (hx, hy - 2.0), (sx, sy + 2.0), 11.0, ONE_BODY)
    blob(c, hx, hy - 1.0, 7.0, 6.0, ONE_BODY, wet=False)
    blob(c, sx - 1.0, sy + 1.5, 8.6 + 0.3 * pulse, 8.4, ONE_BODY)
    blob(c, sx - 7.0, sy - 3.0, 4.6, 5.0, ONE_BODY, wet=False)                                  # a hump
    # the arm: out from the front shoulder, every pose a keyframe
    S = (sx + 3.0, sy + 1.0)
    E = key3(a, wind, strike, (S[0] + 10.0, S[1] + 12.0), (S[0] - 6.0, S[1] - 14.0), (S[0] + 14.0, S[1] - 2.0))
    W = key3(a, wind, strike, (S[0] + 20.0 + (3.0 * sw if walking else 0.0), S[1] + 18.0), (S[0] - 3.0, S[1] - 26.0), (S[0] + 26.0, S[1] + 14.0))
    ex, ey = W[0] - E[0], W[1] - E[1]
    el = math.hypot(ex, ey) or 1.0
    ex, ey = ex / el, ey / el
    for q in range(9):                                                                          # the seam: black stitches where the arm is sewn on
        an = math.radians(100 + q * 20.0)
        p0 = (S[0] + 7.4 * math.cos(an), S[1] + 0.5 + 7.0 * math.sin(an))
        p1 = (S[0] + 5.2 * math.cos(an + 0.15), S[1] + 0.5 + 4.9 * math.sin(an + 0.15))
        P.limb(c, p0, p1, 0.9, one('1c1014'))
    for q in range(4):                                                                          # ribs, standing out on the wasted chest
        P.limb(c, (sx - 7.0, sy + 3.0 + q * 2.6), (sx - 2.0, sy + 4.4 + q * 2.6), 0.8, ONE_BODY['dd'] and one('34424a'))
    for q in range(4):                                                                          # and the spine along the hump
        dot(c, sx - 10.6 + q * 0.6, sy - 4.5 + q * 2.8, ONE_BODY['l'], 1)
    blob(c, S[0], S[1] + 0.5, 6.4, 6.0, ONE_ARM)                                                # the shoulder: a meat knot
    P.limb2(c, S, E, W, 10.0, 7.0, ONE_ARM)
    blob(c, (S[0] + E[0]) * 0.5, (S[1] + E[1]) * 0.5 - 1.0, 5.0, 4.6, ONE_ARM, wet=False)       # the bulk of the upper arm
    B1 = (W[0] + ex * 8.5, W[1] + ey * 8.5)
    P.limb(c, W, B1, 7.0, ONE_BONE)                                                             # the spade: bone, flat, wide
    for k in (-2.4, -0.8, 0.8, 2.4):                                                            # the fused fingers: ridges along it
        P.limb(c, (W[0] + ex * 3.0 - ey * k, W[1] + ey * 3.0 + ex * k), (B1[0] - ey * k * 1.15, B1[1] + ex * k * 1.15), 0.8, one('7a6a48'))
    for k in (-2.8, -0.9, 0.9, 2.8):                                                            # ragged claws on its edge
        p0 = (B1[0] - ey * k, B1[1] + ex * k)
        P.limb(c, p0, (p0[0] + ex * 2.4, p0[1] + ey * 2.4), 1.3, one('d8cc9c'))
    hd = (sx + 6.0 + 1.0 * strike - 1.5 * wind, sy - 8.5 + 1.5 * strike + 1.0 * wind)
    blob(c, hd[0], hd[1], 3.9, 3.7, ONE_BODY)                                                   # a small blank head: no eyes, a gash of a mouth
    P.limb(c, (hd[0] + 0.4, hd[1] + 1.6), (hd[0] + 3.6, hd[1] + 1.1 + 0.8 * wind), 1.0, one('1c0a14'))
    for i in range(4):
        dot(c, hd[0] + 0.9 + i * 0.7, hd[1] + 0.7, BONE, 1)
    if strike > 0.7:                                                                            # it hits the floor: grit thrown up
        for q in range(6):
            dot(c, B1[0] + ex * 2.0 + (q - 2.5) * 2.2, B1[1] - 2.0 - (q % 3) * 2.4 - 3.0 * (strike - 0.7), (176, 168, 150, 255), 2)


# =================================================================================================================================================================== LONG-ARM B: THE STRETCHED
STR_SKIN = pal('b8b8c8', '82809a', '484660', 'e4e4f2')          # pale, cold, stretched tight
STR_FAR = pal('82809a', '5a5870', '2c2a3c', 'aaa8be')
STR_SHIRT = pal('7a8aa8', '4e5c78', '28303e', 'a8b8d0')        # a blue shirt, now far too short
STR_TROUSER = pal('544e58', '363240', '1a1822', '7c7684')


def stretched(c, ph, pulse, walking, fr):
    a = C.ATK
    t = (ph if walking else fr / 6.0)
    wind, strike = phase(a)
    sw = math.sin(2 * math.pi * t) if a is None else 0.0
    bob = 0.7 * math.sin(4 * math.pi * ph) if walking else 0.3 * pulse
    lean = 2.0 * strike - 3.0 * wind
    hipx, hipy = 17.0, 38.0 + bob
    shx, shy = hipx + 0.5 + lean + 0.4 * sw, 22.0 + bob + 1.5 * wind
    S = (shx + 1.0, shy + 1.0)

    def arm(far_):
        ph_ = 0.5 if far_ else 0.0
        swing = math.sin(2 * math.pi * (ph + ph_)) if walking else 0.0
        S_ = (S[0] - (3.0 if far_ else 0.0), S[1])
        E = key3(a, wind, strike, (S_[0] + 2.0 + 1.5 * swing + 0.8 * sw, S_[1] + 14.0), (S_[0] - 9.0, S_[1] - 10.0), (S_[0] + 12.0, S_[1] + 0.0)) if not far_ else \
            key3(a, wind, strike, (S_[0] + 2.0 - 1.5 * swing, S_[1] + 14.0), (S_[0] - 8.0, S_[1] - 9.0), (S_[0] - 6.0, S_[1] + 12.0))
        W = key3(a, wind, strike, (S_[0] + 3.0 + 2.5 * swing + 1.2 * sw, S_[1] + 26.5), (S_[0] - 4.0, S_[1] - 22.0), (S_[0] + 22.0, S_[1] + 17.0)) if not far_ else \
            key3(a, wind, strike, (S_[0] + 3.0 - 2.5 * swing, S_[1] + 26.5), (S_[0] - 3.0, S_[1] - 20.0), (S_[0] - 4.0, S_[1] + 24.0))
        tone = STR_FAR if far_ else STR_SKIN
        P.limb2(c, S_, E, W, 3.3, 2.5, tone, near=not far_)
        P.limb(c, S_, (S_[0] + (E[0] - S_[0]) * 0.92, S_[1] + (E[1] - S_[1]) * 0.92), 3.9, STR_SHIRT if not far_ else pal('4e5c78', '34405a', '1c2230', '7a8aa8'), near=not far_)      # the sleeve ends at the elbow
        d = (W[0] - E[0], W[1] - E[1])
        ln_ = math.hypot(*d) or 1.0
        d = (d[0] / ln_, d[1] / ln_)
        hc = (W[0] + d[0] * 1.6, W[1] + d[1] * 1.6)
        blob(c, hc[0], hc[1], 2.0, 2.0, tone, wet=False)
        for k in (-1.4, -0.45, 0.45, 1.4):                                                      # long, loose fingers
            P.limb(c, (hc[0] + k, hc[1]), (hc[0] + k * 1.5 + d[0] * 2.0, hc[1] + d[1] * 3.6 + 0.4), 1.0, tone, near=not far_)
    arm(True)
    for far_ in (True, False):
        f = step(ph + (0.5 if far_ else 0.0) + 0.25, hipx + (4.0 if far_ else -3.0), 11.0 if walking else 0.0, 4.0)
        hip = (hipx + (1.0 if far_ else -1.0), hipy)
        knee = (hip[0] + 0.5 * (f[0] - hip[0]) + 3.2, (hip[1] + f[1]) * 0.5 + 1.0)
        ankle = (f[0], f[1] - 1.0)
        P.limb2(c, hip, knee, ankle, 4.6, 3.0, STR_FAR if far_ else STR_SKIN, near=not far_)
        kn = (knee[0] + (ankle[0] - knee[0]) * 0.32, knee[1] + (ankle[1] - knee[1]) * 0.32)      # the trousers end above the ankle
        P.limb2(c, hip, knee, kn, 4.6, 3.9, pal('3c3844', '28242e', '14121a', '5a5464') if far_ else STR_TROUSER, near=not far_)
        c.rect(f[0] - 1, f[1] - 1, f[0] + 3, f[1], (60, 56, 70, 255))
    P.limb(c, (hipx, hipy - 1.0), (shx, shy + 2.0), 6.4, STR_SKIN)                              # the long bare middle
    blob(c, hipx, hipy - 0.6, 3.9, 3.0, STR_TROUSER, wet=False)
    blob(c, shx - 0.3, shy + 4.4, 4.3, 5.6, STR_SHIRT, wet=False, keep=lambda x, y: y < shy + 8.4)      # the shirt stops above the navel
    for q in range(5):                                                                          # the spine, standing out along the back
        u = q / 4.0
        dot(c, lerp((hipx - 4.4, hipy - 3.0), (shx - 4.4, shy + 2.0), u)[0], lerp((hipx - 4.4, hipy - 3.0), (shx - 4.4, shy + 2.0), u)[1], STR_SKIN['l'], 1)
    # the neck: far too long, curving forward to a small head
    nb = (shx + 0.5, shy - 2.0)
    hd = (shx + 3.2 + 1.2 * sw + 3.0 * strike - 3.0 * wind, 8.5 + 0.8 * bob - 2.0 * wind)
    npts = [bez3(nb, (shx + 0.3, shy - 8.0), (hd[0] - 1.5, hd[1] + 6.5), hd, i / 8.0) for i in range(9)]
    for i in range(8):
        P.limb(c, npts[i], npts[i + 1], 3.6 - 0.4 * (i / 8.0), STR_SKIN)
    blob(c, hd[0], hd[1], 3.1, 4.9, STR_SKIN)                                                   # a long, narrow head
    mo = 0.5 + 1.2 * strike + 0.6 * wind
    blob(c, hd[0] + 3.0, hd[1] + 0.2, 0.9, 1.1, STR_SKIN, wet=False)                             # a nose
    blob(c, hd[0] + 1.6, hd[1] + 2.3, 1.1 + 0.2 * mo, 1.3 + 0.8 * mo, one('1c0a18'), wet=False)  # a mouth open in a silent scream, with a chin under it
    dot(c, hd[0] + 1.4, hd[1] - 1.6, (28, 22, 40, 255), 2)                                       # one dark socket
    arm(False)


# =================================================================================================================================================================== register
CONCEPTS.extend([
    ('SPITTER A  THE GULLET', gullet_a, 'gullet', 2.0, 72),
    ('SPITTER B  THE SWALLOWED', swallowed, 'swallowed', 2.0, 72),
    ('LONGARM A  ONE ARM', one_arm, 'onearm', 2.0, 66),
    ('LONGARM B  THE STRETCHED', stretched, 'stretched', 2.0, 62),
])

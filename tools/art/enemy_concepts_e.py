#!/usr/bin/env python3
"""Concept art, part 5 (owner 2026-12-05): THE TANGLE - a long-arm made of twisting cord.

The owner, of the four spitters of round four (A the Weeper, B the Ribjaw, C the Dragger): "None of those options work." And of the long-arm: "I've just scrolled up and seen the design.  It's not great
if I'm honest.  I've been thinking about the aliens from Edge of Tomorrow.  Those strange creatures with shifting bodies and limbs.  Maybe it's also hard to see here but I saw a trailer for a game Erebus,
and the creatures in that have this contortion to their bodies that stretch all sinewy.  This is what we need.  No eyes, no mouth, just something that twists within itself and have no real distinct form
but juts out these pincers that cause damage from far away."  (A screenshot of Erebus came with it: a mass of braided red cords curling and whipping in the dark, with embers.)

So: no head, no face, no limbs in the usual sense - a body that is only CORD.  Every cord is drawn the same way (`strand`): a tapered tube, shaded across its width toward the light, a dark edge so a cord that
crosses another is a line you can see, fine fibres along it (it is sinew, not rubber), and a curved diagonal band that reads as a TWIST and that runs along the cord as time passes.  The cords are 3D curves
turned about the upright axis and painted far to near in short arcs, so they really do pass over and under each other as the thing shifts.  Two ways of being a mass of cord:

    A THE KNOT    a HEAP of thick oxblood sinew: open cords lying over each other in a low pile that shifts and rolls, draped cords spilling along the floor, three long cords lifted out of it ending in pincers
                  and one trailing; ember-lit from inside, embers coming off it
    B THE BRAID   ONE cable of four ivory tendons wound round a glowing heart: a fat spindle that arches, stretches and coils - its twist visibly RUNS along it - the strands coming apart at the front into
                  three pincer-tipped whips and a frayed one, and at the back into trailing ends

Drawn under CLAUDE.md "Consistency and logic" 10 (nothing a player could read as genitals): no head, no eye, no mouth, nothing pink; the body is a mass of many cords (A) or a fat rounded spindle with its strands
coming apart at BOTH ends (B), never one plain tube with a cap; the reaching cords leave it at different heights and angles, taper, and end in a hooked pincer (two curved prongs); the strike is a FAN of three
at three heights, never one shaft.  Under "Context": a reaction of the body, no cause, nothing made by anyone.

A PREVIEW ONLY: nothing here is wired into creatures.py, KINDS, SCALE or the enemy scenes (precedent: enemy_concepts_d.py).  Same pipeline (the people's cel, the HD grade, the plum outline, the rim); the ember
light is the preview post-pass of enemy_concepts_d (`post_glow`), in the game it would be a small lamp like the Seam's.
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
import enemy_concepts_b as XB
import enemy_concepts_d as D
from creatures import blob, pal, one

lerp = D.lerp
phase = X.phase
key3 = X.key3
bez3 = X.bez3
add = X.add


def pal2(m, d, dd, l, ll):
    t = pal(m, d, dd, l)
    t['ll'] = P.rgb(ll)
    return t


# --- A: THE KNOT - oxblood sinew with a warm tendon light; pincers of near-black horn with a pale edge
SIN_A = pal2('94362a', '5a1a2a', '200a16', 'e48c5c', 'ffd2a0')
SIN_A_MID = pal2('5c241e', '381420', '140a12', 'a85e40', 'e0a074')
SIN_A_FAR = pal2('34161a', '22101a', '0a0509', '6a3e30', '987058')
HORN = pal2('4e3a5c', '2e2240', '120c1c', 'b8a4c8', 'efe4f4')
HORN_FAR = pal2('30243c', '1e1628', '0a060e', '74647e', 'a89cb4')
CORE_A = pal2('e8702c', 'a83c22', '5a2016', 'ffb264', 'ffe0a0')
# --- B: THE BRAID - ivory tendon (the only pale thing but the Stretched), a hot heart between the strands, pincers of dark horn
SIN_B = pal2('d2bc92', '94745a', '3c2830', 'f8ecc8', 'ffffff')
SIN_B_MID = pal2('a48e6c', '6c523f', '2c1c22', 'd6c49e', 'f2e6c4')
SIN_B_FAR = pal2('6e5c4c', '46362a', '1a1016', '9a8868', 'c4b48e')
HEART = pal2('ff9a40', 'c85a28', '5c2016', 'ffe0a0', 'ffffff')
HORN_B = pal2('44343e', '281c26', '0e0a12', 'a494aa', 'f0e8f0')
HORN_B_FAR = pal2('2a2030', '1a1220', '08060c', '665a70', 'a49aac')

HD.SHADOW.update({'knot': (44, 12, 36), 'braid': (60, 34, 50)})
HD.LIGHT.update({'knot': (255, 214, 170), 'braid': (255, 236, 196)})
HD.RIM.update({'knot': (255, 150, 90), 'braid': (255, 176, 104)})
HD.MOTTLE.update({'knot': 0.06, 'braid': 0.06})

LX, LY = 0.45, -0.89                                        # the light: from above and a little to the right
_n = math.hypot(LX, LY)
LX, LY = LX / _n, LY / _n
EMBER = (255, 150, 70)


# ============================================================================================================================================================ the cord
def cr(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3) for a, b, c, d in zip(p0, p1, p2, p3))


def spline(pts, closed=False, per=5):
    """A Catmull-Rom curve through the points (2D or 3D), sampled `per` times a span (a closed one does not repeat its first point)."""
    n = len(pts)
    out = []
    for i in range(n if closed else n - 1):
        p0 = pts[(i - 1) % n] if (closed or i > 0) else pts[0]
        p3 = pts[(i + 2) % n] if (closed or i + 2 < n) else pts[-1]
        for j in range(per):
            out.append(cr(p0, pts[i], pts[(i + 1) % n], p3, j / float(per)))
    if not closed:
        out.append(pts[-1])
    return out


def resample(pts, step, extra=()):
    """Even samples `step` apart along a polyline: -> (points, arc length at each, [each list of `extra` (one number per input point) carried along])."""
    n = len(pts)
    cum = [0.0]
    for i in range(1, n):
        cum.append(cum[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    tot = cum[-1]
    if tot <= 1e-6:
        return list(pts), [0.0] * n, [list(e) for e in extra]
    m = max(2, int(tot / step) + 1)
    out, us, ex = [], [], [[] for _ in extra]
    j = 0
    for k in range(m + 1):
        s = tot * k / m
        while j < n - 2 and cum[j + 1] < s:
            j += 1
        seg = (cum[j + 1] - cum[j]) or 1.0
        f = (s - cum[j]) / seg
        out.append((pts[j][0] + (pts[j + 1][0] - pts[j][0]) * f, pts[j][1] + (pts[j + 1][1] - pts[j][1]) * f))
        us.append(s)
        for e, o in zip(extra, ex):
            o.append(e[j] + (e[j + 1] - e[j]) * f)
    return out, us, ex


def pick(tone, z):
    """`tone` is one palette, or (near, mid, far) with `z` in -1..1 (1 = toward the viewer)."""
    if isinstance(tone, dict):
        return tone
    return tone[0] if z > 0.25 else (tone[2] if z < -0.25 else tone[1])


def strand(c, pts, w0=3.0, w1=None, tone=None, ws=None, zs=None, twist=True, period=5.0, u0=0.0, contrast=1.0, cap0=True, cap1=True, fib=0, edge=True, taper=1.0):
    """A CORD along the polyline `pts` (design px): `w0` thick at its start and `w1` at its end (or `ws`, a width per point), shaded across its width toward the light, a dark rim so a cord crossing another is a
    line you can see, fine fibres along it, and a curved diagonal band - light, dark, light - that reads as a twist (`u0` slides the bands along it, which is what makes it turn).  `zs` (one per point, -1..1) picks
    the near / mid / far tone; `cap0` / `cap1` say whether an end is a real end (a rounded one) or a joint with the next arc of the same cord (cut square, no rim)."""
    K = C.K
    if len(pts) < 2:
        return
    extra = []
    if ws is not None:
        extra.append(ws)
    if zs is not None:
        extra.append(zs)
    rp, us, ex = resample(pts, 0.7 / K, extra)
    ws_r = ex[0] if ws is not None else None
    zs_r = ex[-1] if zs is not None else None
    n = len(rp)
    tot = us[-1] or 1.0
    if w1 is None:
        w1 = w0
    rad = [max(0.9, (ws_r[i] if ws_r is not None else w0 + (w1 - w0) * (us[i] / tot) ** taper) * K / 2.0) for i in range(n)]
    tan, nor = [], []
    for i in range(n):
        a_, b_ = rp[max(0, i - 1)], rp[min(n - 1, i + 1)]
        dx, dy = b_[0] - a_[0], b_[1] - a_[1]
        ln = math.hypot(dx, dy) or 1.0
        tan.append((dx / ln, dy / ln))
        nor.append((dy / ln, -dx / ln))
    best = {}
    for i, (x, y) in enumerate(rp):
        cx, cy, r = x * K, y * K, rad[i]
        tx, ty = tan[i]
        for yy in range(int(cy - r - 1), int(cy + r + 2)):
            for xx in range(int(cx - r - 1), int(cx + r + 2)):
                ox, oy = xx + 0.5 - cx, yy + 0.5 - cy
                d = math.hypot(ox, oy)
                if d > r:
                    continue
                if i == 0 and not cap0 and ox * tx + oy * ty < 0:
                    continue
                if i == n - 1 and not cap1 and ox * tx + oy * ty > 0:
                    continue
                b = best.get((xx, yy))
                if b is None or d < b[0]:
                    best[(xx, yy)] = (d, i, ox, oy)
    for (xx, yy), (d, i, ox, oy) in best.items():
        r = rad[i]
        nx, ny = nor[i]
        across = max(-1.0, min(1.0, (ox * nx + oy * ny) / r))
        shade = (ox * LX + oy * LY) / r
        v = shade * 0.75
        if twist and r > 2.4:
            q = (us[i] + u0) / period + math.asin(across) / math.pi
            v += (0.40 if (q - math.floor(q)) < 0.5 else -0.30) * contrast
        if fib and r > 3.0:
            if (int((across + 1.0) * r * 0.5) * 7 + fib * 3) % 5 == 0:
                v -= 0.20
        if edge and r > 1.5 and d > r - 1.0:
            v -= 0.95 if shade < 0.3 else 0.35
        k = 'll' if v > 1.15 else ('l' if v > 0.62 else ('m' if v > 0.05 else ('d' if v > -0.55 else 'dd')))
        c.raw(xx, yy, pick(tone, zs_r[i] if zs_r is not None else 0.0)[k])


def pincer(c, tip, ang, opn, size, tone, tone_far):
    """Two hooked prongs on a knuckle, pointing along `ang` (radians, screen coordinates): shut they cross at their points, open they sweep wide and curl back in like a crab's claw.  A pale point on each."""
    K = C.K
    for sgn, tn in ((1, tone_far), (-1, tone)):
        pts = []
        x, y = tip
        spread = 0.14 + 0.72 * opn
        steps = 12
        for s in range(steps + 1):
            u = s / float(steps)
            pts.append((x, y))
            th = ang + sgn * spread - sgn * (1.55 * u * u + 0.15 * u)
            x += math.cos(th) * 10.0 * size / steps
            y += math.sin(th) * 10.0 * size / steps
        strand(c, pts, 3.0 * size, 0.5 * size, tn, twist=False, edge=True)
        c.raw(int(pts[-1][0] * K), int(pts[-1][1] * K), tn['ll'])
        mid = pts[5]
        c.raw(int(mid[0] * K), int(mid[1] * K), tn['l'])
    blob(c, tip[0], tip[1], 2.2 * size, 1.9 * size, tone, wet=False)


EMBERS = []                                                # (x, y, strength) in design px, noted while a creature is drawn and laid on the picture AFTER the grade / outline / rim


def ember(c, x, y, k=1.0):
    """A spark: noted here, painted by `lay_embers` once the picture is graded (the grade would dull a lone pixel), with a small light on the body."""
    EMBERS.append((x, y, k))
    D.add_glow(x, y, 3.2, 0.30 * k)


def lay_embers(im, k):
    """Each spark a bright 2 x 2 with a hot pixel in it and a faint halo of its own."""
    px = im.load()
    W, H = im.size
    for (x, y, st) in EMBERS:
        X_, Y_ = int(x * k), int(y * k)
        if any(0 <= X_ + dx < W and 0 <= Y_ + dy < H and px[X_ + dx, Y_ + dy][3] > 0 for dx in range(-1, 3) for dy in range(-1, 3)):
            continue                                                                                        # on the body, or touching it: a pale dot in a dark hollow reads as an eye
        for dx in range(-1, 3):
            for dy in range(-1, 3):
                xx, yy = X_ + dx, Y_ + dy
                if not (0 <= xx < W and 0 <= yy < H):
                    continue
                core = 0 <= dx <= 1 and 0 <= dy <= 1
                if core:
                    px[xx, yy] = (255, 238, 190, 255) if (dx, dy) == (0, 0) else (255, 170, 84, 255)
                else:
                    o = px[xx, yy]
                    if o[3] == 0:
                        px[xx, yy] = (255, 150, 70, int(120 * st))
                    else:
                        px[xx, yy] = tuple(int(o[i] * (1.0 - 0.45 * st) + (255, 150, 70)[i] * 0.45 * st) for i in range(3)) + (o[3],)


def project(pts3, ang, tilt, C0, stretch=(1.0, 1.0)):
    """Turn 3D points about the upright axis, tip them toward the viewer, and (the contortion) stretch the picture of them about the middle: it gathers tall for a wind-up and spreads long for a lunge."""
    ca, sa, ct, st = math.cos(ang), math.sin(ang), math.cos(tilt), math.sin(tilt)
    out = []
    for (x, y, z) in pts3:
        x2, z2 = x * ca + z * sa, -x * sa + z * ca
        out.append((C0[0] + x2 * stretch[0], C0[1] + (y * ct - z2 * st) * stretch[1], y * st + z2 * ct))
    return out


def paint_cords(c, cords, ang, tilt, C0, tones, zref, flow, period, arc=6, contrast=1.0, extra=(), stretch=(1.0, 1.0)):
    """Every cord (a dict: pts = 3D points, closed, w = its thickness, end = how much its ends taper, id) turned about the upright axis, cut into short arcs, and the arcs painted far to near."""
    items = []
    for cord in cords:
        pr = project(cord['pts'], ang, tilt, C0, stretch)
        smp = spline(pr, closed=cord['closed'], per=6)
        if cord['closed']:
            smp.append(smp[0])
        n = len(smp)
        cum = [0.0]
        for i in range(1, n):
            cum.append(cum[-1] + math.hypot(smp[i][0] - smp[i - 1][0], smp[i][1] - smp[i - 1][1]))
        tot = cum[-1] or 1.0
        ws, zs = [], []
        for i in range(n):
            f = cum[i] / tot
            e = cord['end']
            tp = 1.0 if cord['closed'] else min(1.0, f / e, (1.0 - f) / e) if e > 0 else 1.0
            ws.append(cord['w'] * (0.42 + 0.58 * tp) * (1.0 + 0.10 * smp[i][2] / zref))
            zs.append(max(-1.0, min(1.0, smp[i][2] / zref)))
        for a0 in range(0, n - 1, arc - 1):
            a1 = min(n, a0 + arc)
            if a1 - a0 < 2:
                continue
            items.append((sum(zs[a0:a1]) / (a1 - a0), cord, [(p[0], p[1]) for p in smp[a0:a1]], ws[a0:a1], zs[a0:a1], cum[a0],
                          (a0 == 0 and not cord['closed']), (a1 == n and not cord['closed'])))
    items.extend((z, fn) for (z, fn) in extra)
    items.sort(key=lambda it: it[0])
    for it in items:
        if callable(it[1]):
            it[1]()
            continue
        zm, cord, xy, ws, zs, u_at, c0, c1 = it
        strand(c, xy, tone=tones, ws=ws, zs=zs, twist=True, period=period, u0=u_at + flow * period + cord['id'] * 2.3, cap0=c0, cap1=c1, fib=cord['id'] + 1, contrast=contrast)


# ============================================================================================================================================================ A: the knot
def make_pile(seed, n, R, flat=0.62, wide=1.35, w=4.0, lie=0.0):
    """`n` open cords lying over each other in a low heap.  Each is a COIL: a loop of a turn and a half (in a random plane) that drifts as it goes, so the cords really do loop over and under each other; the
    whole heap is then squashed flat (3D: x right, y down, z toward the viewer)."""
    rnd = random.Random(seed)
    cords = []
    for k in range(n):
        nv = [rnd.uniform(-1, 1) for _ in range(3)]
        nv = [nv[0] * (1.0 - lie), nv[1] * (1.0 - lie) + lie * rnd.choice((-1.0, 1.0)), nv[2] * (1.0 - lie)]      # `lie` tips the coils toward lying flat (their ring axis upright)
        ln = math.sqrt(sum(v * v for v in nv)) or 1.0
        nv = [v / ln for v in nv]
        ref = (1.0, 0.0, 0.0) if abs(nv[0]) < 0.8 else (0.0, 1.0, 0.0)
        U = [nv[1] * ref[2] - nv[2] * ref[1], nv[2] * ref[0] - nv[0] * ref[2], nv[0] * ref[1] - nv[1] * ref[0]]
        lu = math.sqrt(sum(v * v for v in U)) or 1.0
        U = [v / lu for v in U]
        V = [nv[1] * U[2] - nv[2] * U[1], nv[2] * U[0] - nv[0] * U[2], nv[0] * U[1] - nv[1] * U[0]]
        rl = R * rnd.uniform(0.40, 0.72)
        turns = rnd.uniform(1.1, 1.8)
        s0 = rnd.uniform(0, 2 * math.pi)
        c0 = (rnd.uniform(-0.55, 0.55) * R, rnd.uniform(-0.3, 0.5) * R, rnd.uniform(-0.5, 0.5) * R)
        dv = [rnd.uniform(-1, 1) * R * 0.42 for _ in range(3)]
        pts = []
        for j in range(11):
            f = j / 10.0
            ang = s0 + turns * 2 * math.pi * f
            q = [c0[i] + dv[i] * (f - 0.5) + rl * (math.cos(ang) * U[i] + math.sin(ang) * V[i]) for i in range(3)]
            pts.append((q[0] * wide, q[1] * flat, q[2]))
        cords.append(dict(pts=pts, closed=False, w=w, end=0.12, id=k))
    return cords


ARMS = (
    # root (relative to the heap's middle, in units of R / 17), then the three pose sets: rest / wind-up / strike - each three more points (the last is where the pincer is)
    dict(root=(11.0, -2.0), rest=((20, -18), (30, -26), (40, -16)), wind=((10, -22), (-2, -40), (-16, -44)), strike=((30, -10), (52, -6), (68, -4)), pinc=True, front=True, w=5.2, ph=0.0, z=0.1),
    dict(root=(3.0, -5.0), rest=((12, -26), (20, -40), (34, -40)), wind=((4, -30), (6, -48), (22, -58)), strike=((24, -22), (44, -26), (60, -30)), pinc=True, front=True, w=4.8, ph=0.3, z=0.0),
    dict(root=(14.0, 4.0), rest=((24, 4), (36, 0), (48, 7)), wind=((18, -8), (34, -20), (46, -26)), strike=((34, 6), (54, 8), (72, 8)), pinc=True, front=False, w=4.6, ph=0.6, z=-0.2),
    dict(root=(-13.0, -1.0), rest=((-24, -8), (-34, -2), (-44, -9)), wind=((-24, -10), (-34, -16), (-44, -8)), strike=((-24, -8), (-36, -2), (-50, -8)), pinc=False, front=False, w=4.2, ph=0.9, z=-0.4),
)
SPILL = ((-13.0, -1.0, 0.0), (-5.0, 7.0, 0.5), (6.0, 1.0, 0.25), (14.0, 6.0, 0.75))        # root x on the heap (R/17 units), the foot's offset from it, gait phase


def knot_a(c, ph, pulse, walking, fr):
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    spec = SPEC_A
    K = C.K
    gy = D.ground()
    R = spec['R'] * (1.0 - 0.08 * wind + 0.04 * strike)
    u = R / 17.0
    cx = 50.0 - 2.0 * wind + 5.0 * strike
    cy = gy - spec['rest_y'] * u + (1.5 * wind + 1.0 * strike) - (0.9 * abs(math.sin(2 * math.pi * ph)) if walking else 0.45 * pulse)
    C0 = (cx, cy)
    period = spec['period']
    flow = t                                                                                              # one band-length per loop of the animation: a seamless run
    ang = 0.35 + 0.55 * math.sin(2 * math.pi * t) + 0.9 * wind - 0.4 * strike + (0.45 * math.sin(4 * math.pi * ph) if walking else 0.0)
    tilt = 0.38 + 0.06 * math.sin(2 * math.pi * t)
    wv = 2.6 * (1.0 - 0.6 * wind - 0.75 * strike) + (0.8 if walking else 0.0)                              # how much the long cords wave

    def arm_pts(arm):
        r0 = (cx + arm['root'][0] * u, cy + arm['root'][1] * u)
        ctrl = [r0] + [add((cx, cy), key3(a, wind, strike, arm['rest'][i], arm['wind'][i], arm['strike'][i])) for i in range(3)]
        raw = [bez3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], s / 40.0) for s in range(41)]
        out = []
        for i, (x, y) in enumerate(raw):
            f = i / 40.0
            dx, dy = (raw[min(40, i + 1)][0] - raw[max(0, i - 1)][0]), (raw[min(40, i + 1)][1] - raw[max(0, i - 1)][1])
            ln = math.hypot(dx, dy) or 1.0
            off = wv * math.sin(2 * math.pi * (f * 1.25 - t + arm['ph'])) * math.sin(math.pi * min(1.0, f * 1.1))
            out.append((x + dy / ln * off, y - dx / ln * off))
        return out

    def draw_arm(arm):
        pts = arm_pts(arm)
        tone = SIN_A if arm['front'] else SIN_A_MID
        strand(c, pts, arm['w'], 2.2, tone, period=period * 1.25, u0=flow * period * 1.25 + arm['ph'] * 9, contrast=0.62, cap1=not arm['pinc'], fib=3 + int(arm['ph'] * 10))
        if arm['pinc']:
            (x0, y0), (x1, y1) = pts[-4], pts[-1]
            opn = (0.78 + 0.12 * math.sin(2 * math.pi * t + arm['ph'] * 7)) if a is None else (0.82 + 0.18 * wind if a < 0 else 1.0 - 0.06 * strike)
            pincer(c, pts[-1], math.atan2(y1 - y0, x1 - x0), opn, spec['pin'], HORN, HORN_FAR)
        else:
            ex, ey = pts[-1]
            for dv in (-0.7, -0.15, 0.4):                                                                    # a frayed end: three loose cords fanning out
                tp = [(ex + math.cos(math.pi + dv + 0.05 * i * dv) * i * 1.7, ey + math.sin(math.pi + dv) * i * 1.5 + 0.12 * i * i) for i in range(9)]
                strand(c, tp, 2.2, 0.5, SIN_A_MID, twist=False)

    def draw_spill(root, fdx, gp, near):
        r0 = (cx + root * u, cy + 7.0 * u)
        if walking:
            f = C.step(ph + gp + 0.25, cx + (root + fdx) * u, 7.0, 4.5)
            fx, fy = f[0], f[1] + (gy - C.G)
        else:
            fx, fy = cx + (root + fdx) * u + (0.7 * math.sin(2 * math.pi * t + gp * 6.0) if a is None else 0.0), gy - 1.3
        sgn = 1.0 if fdx >= 0 else -1.0
        p1 = (r0[0] + sgn * 5.0 * u, r0[1] + 6.0 * u)
        p2 = (fx - sgn * 5.0, fy - 3.5)
        pts = [bez3(r0, p1, p2, (fx, fy), s / 16.0) for s in range(17)]
        for q in range(1, 7):                                                                               # the tip lies along the floor and thins to a point (a ring of cord under the heap read as an eye)
            pts.append((fx + sgn * q * 1.5, fy - 0.05 * q * q))
        tone = SIN_A if near else SIN_A_FAR
        strand(c, pts, 4.4, 1.2, tone, period=period * 1.25, u0=gp * 9.0 + flow * period * 1.25, contrast=0.62, fib=7)

    # back to front: the far spill, the dark inside the heap, then the heap's coils AND the long cords in one far-to-near order (a near coil lies over a cord's root), then the near spill
    for (root, fdx, gp) in SPILL[:2]:
        draw_spill(root, fdx, gp, False)
    blob(c, cx, cy + 0.2 * u, R * 1.15, R * 0.20, CORE_A, wet=False)
    D.add_glow(cx, cy, R * 1.4, 0.06 + 0.20 * fill)
    stretch = (1.0 + 0.28 * strike - 0.14 * wind + 0.04 * math.sin(2 * math.pi * t), 1.0 - 0.22 * strike + 0.12 * wind - 0.05 * math.sin(2 * math.pi * t))        # the contortion: it gathers for the wind-up and spreads long for the lunge
    paint_cords(c, spec['cords'], ang, tilt, C0, (SIN_A, SIN_A_MID, SIN_A_FAR), R, flow, period, contrast=0.85, stretch=stretch,
                extra=[(arm['z'], (lambda arm=arm: draw_arm(arm))) for arm in ARMS])
    for (root, fdx, gp) in SPILL[2:]:
        draw_spill(root, fdx, gp, True)
    for q in range(4):                                                                                       # embers coming off it, scattered (never a pair)
        f = (t * 1.0 + q * 0.27) % 1.0
        ember(c, cx + (-18.0 + 13.0 * q + 3.0 * math.sin(6.0 * f + q)) * u, cy - (6.0 + 22.0 * f) * u - 2.0 * q, 1.0 - 0.8 * f)


SPEC_A = dict(R=24.0, rest_y=9.0, period=7.0, pin=1.6, cords=make_pile(1, 4, 24.0, flat=0.9, w=6.4, lie=0.6))


# ============================================================================================================================================================ B: the braid
BRAID_SPINE = (
    # four control points (x from the middle, height above the floor), then the three whips' middle point and tip (x, height) from the front end - rest / wind-up / strike
    dict(rest=((-27, 4), (-22, 38), (6, 44), (28, 16)), wind=((-19, 4), (-25, 46), (2, 54), (22, 34)), strike=((-30, 4), (-8, 26), (22, 28), (46, 14))),
)
WHIPS = (
    dict(rest=((16, 20), (36, 17)), wind=((-26, 44), (-8, 28)), strike=((30, 16), (60, 24)), pinc=True, w=5.0, ph=0.0, bow=4.0),
    dict(rest=((20, 8), (42, 5)), wind=((-14, 34), (8, 18)), strike=((36, 2), (72, 0)), pinc=True, w=4.8, ph=0.35, bow=3.0),
    dict(rest=((14, -4), (31, -9)), wind=((-4, 22), (16, 6)), strike=((26, -3), (54, -9)), pinc=True, w=4.6, ph=0.7, bow=-3.0),
)


def braid_b(c, ph, pulse, walking, fr):
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    spec = SPEC_B
    K = C.K
    gy = D.ground()
    cx = 62.0
    sp = BRAID_SPINE[0]
    ctrl = []
    for i in range(4):
        px_, py_ = key3(a, wind, strike, sp['rest'][i], sp['wind'][i], sp['strike'][i])
        ctrl.append((cx + px_, gy - py_))
    br = math.sin(2 * math.pi * t)
    if walking:                                                                                              # an inchworm: it gathers (the back comes forward, the arch rises) and stretches
        g = 0.5 + 0.5 * math.sin(2 * math.pi * ph)
        ctrl[0] = (ctrl[0][0] + 11.0 * g, ctrl[0][1])
        ctrl[1] = (ctrl[1][0] + 5.0 * g, ctrl[1][1] - 6.0 * g)
        ctrl[2] = (ctrl[2][0] + 1.0 * g, ctrl[2][1] - 5.0 * g)
        ctrl[3] = (ctrl[3][0] + 1.0 * g, ctrl[3][1])
    else:
        ctrl[2] = (ctrl[2][0], ctrl[2][1] - 1.4 * br)
        ctrl[1] = (ctrl[1][0], ctrl[1][1] - 0.9 * math.sin(2 * math.pi * t + 1.2))
    NS = 130
    spn = [bez3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], s / float(NS)) for s in range(NS + 1)]
    ss = [0.0]
    for i in range(1, NS + 1):
        ss.append(ss[-1] + math.hypot(spn[i][0] - spn[i - 1][0], spn[i][1] - spn[i - 1][1]))
    L = ss[-1]
    tn_, nr_ = [], []
    for i in range(NS + 1):
        a_, b_ = spn[max(0, i - 1)], spn[min(NS, i + 1)]
        dx, dy = b_[0] - a_[0], b_[1] - a_[1]
        ln = math.hypot(dx, dy) or 1.0
        tn_.append((dx / ln, dy / ln))
        nr_.append((dy / ln, -dx / ln))
    R0 = spec['R0'] * (1.0 - 0.26 * strike + 0.10 * wind)
    pitch = spec['pitch'] * (1.0 + 0.55 * strike - 0.15 * wind)
    tau = -2 * math.pi * t * (1.0 + 0.8 * strike)
    sw0 = spec['sw'] * (1.0 - 0.18 * strike)
    cph = [0.0]                                                                                              # the twist's phase along the spine: the pitch itself varies (tight here, slack there)
    for k in range(1, NS + 1):
        pl = pitch * (1.0 + 0.30 * math.sin(2 * math.pi * (k / float(NS) * 0.9) + 0.6))
        cph.append(cph[-1] + 2 * math.pi * (ss[k] - ss[k - 1]) / pl)
    items = []                                                                                               # (depth, draw): everything painted far to near
    # the heart: a hot cord down the middle that shows between the strands
    hp = [(spn[i][0], spn[i][1]) for i in range(NS + 1)]
    hw = [R0 * 1.15 * (math.sin(math.pi * (0.05 + 0.90 * i / NS)) ** 0.7) + 0.8 for i in range(NS + 1)]
    items.append((-9.0, lambda hp=hp, hw=hw: strand(c, hp, tone=HEART, ws=hw, twist=False, edge=False)))
    bundle_end = []                                                                                          # where each strand is at the two ends, for the whips and the trailing ends
    for si in range(4):
        pts, zs, ws = [], [], []
        for k in range(NS + 1):
            u = k / float(NS)
            env = math.sin(math.pi * (0.05 + 0.90 * u)) ** 0.7
            rho = R0 * env * (1.0 + (0.85 * math.exp(-((u - 0.40) / 0.09) ** 2) if si == 1 else 0.0) + (0.6 * math.exp(-((u - 0.68) / 0.07) ** 2) if si == 2 else 0.0))      # a strand lifting off the cable
            phi = cph[k] + tau + si * math.pi / 2 + 0.45 * math.sin(2 * math.pi * (u * 1.3 + 0.17 * si))
            nx, ny = nr_[k]
            pts.append((spn[k][0] + nx * rho * math.cos(phi), spn[k][1] + ny * rho * math.cos(phi)))
            zs.append(max(-1.0, min(1.0, math.sin(phi) * env)))
            ws.append(sw0 * (0.60 + 0.40 * env) * (1.0 + 0.12 * math.sin(2 * math.pi * (u * 2.0 + si * 0.37))))
        bundle_end.append((pts[0], pts[-1], zs[0], zs[-1]))
        arc = 6
        for a0 in range(0, NS, arc - 1):
            a1 = min(NS + 1, a0 + arc)
            if a1 - a0 < 2:
                continue
            seg, sz, sws = pts[a0:a1], zs[a0:a1], ws[a0:a1]
            u_at = ss[a0]
            items.append((sum(sz) / len(sz), lambda seg=seg, sz=sz, sws=sws, u_at=u_at, si=si, a0=a0, a1=a1: strand(
                c, seg, tone=(SIN_B, SIN_B_MID, SIN_B_FAR), ws=sws, zs=sz, twist=True, period=spec['bandp'], u0=u_at + t * spec['bandp'], contrast=0.55,
                cap0=(a0 == 0), cap1=(a1 == NS + 1), fib=si + 1)))
    F = ctrl[3]
    ftan = tn_[-1]
    wv = 2.6 * (1.0 - 0.6 * wind - 0.75 * strike) + (0.8 if walking else 0.0)
    for wi, wh in enumerate(WHIPS):
        st_pt, z1 = bundle_end[wi][1], bundle_end[wi][3]
        p2k = key3(a, wind, strike, wh['rest'][0], wh['wind'][0], wh['strike'][0])
        tk = key3(a, wind, strike, wh['rest'][1], wh['wind'][1], wh['strike'][1])
        p2 = (F[0] + p2k[0], F[1] - p2k[1])
        tip = (F[0] + tk[0], F[1] - tk[1])
        p1 = (st_pt[0] + ftan[0] * 3.0 + (p2[0] - st_pt[0]) * 0.30, st_pt[1] + ftan[1] * 3.0 + (p2[1] - st_pt[1]) * 0.30)      # leaves the bundle along it, then heads for where it is going
        raw = [bez3(st_pt, p1, p2, tip, s / 40.0) for s in range(41)]
        pts = []
        for i, (x, y) in enumerate(raw):
            f = i / 40.0
            dx, dy = (raw[min(40, i + 1)][0] - raw[max(0, i - 1)][0]), (raw[min(40, i + 1)][1] - raw[max(0, i - 1)][1])
            ln = math.hypot(dx, dy) or 1.0
            off = wv * math.sin(2 * math.pi * (f * 1.25 - t + wh['ph'])) * math.sin(math.pi * min(1.0, f * 1.1)) + wh.get('bow', 0.0) * strike * math.sin(math.pi * f)
            pts.append((x + dy / ln * off, y - dx / ln * off))
        tone = SIN_B if z1 > -0.2 else SIN_B_MID

        def draw_whip(pts=pts, wh=wh, tone=tone, wi=wi):
            strand(c, pts, wh['w'], 2.3, tone, period=spec['bandp'], u0=t * spec['bandp'] + wi * 5.0, contrast=0.55, cap0=False, fib=wi + 2, taper=1.5)
            (x0, y0), (x1, y1) = pts[-4], pts[-1]
            opn = (0.78 + 0.12 * math.sin(2 * math.pi * t + wh['ph'] * 7)) if a is None else (0.82 + 0.18 * wind if a < 0 else 1.0 - 0.06 * strike)
            pincer(c, pts[-1], math.atan2(y1 - y0, x1 - x0), opn, spec['pin'], HORN_B, HORN_B_FAR)
        items.append((z1 + 0.5, draw_whip))

    def draw_hairs():                                                                                       # the fourth strand does not reach: it thins to a loose wisp that curls up and forward
        ex, ey = bundle_end[3][1]
        ang0 = math.atan2(ftan[1], ftan[0])
        tp = []
        for i in range(14):
            f = i / 13.0
            tp.append((ex + math.cos(ang0 - 0.9 * f) * i * 1.2, ey + math.sin(ang0 - 0.9 * f) * i * 1.2 - 3.0 * f * f))
        strand(c, tp, 3.4, 0.6, SIN_B_MID, twist=False, cap0=False, taper=1.2)
    items.append((bundle_end[3][3] + 0.4, draw_hairs))
    for ri in range(3):                                                                                      # the back comes apart too: three ends trailing on the floor
        s0 = bundle_end[ri + 1][0]
        gpx = spn[0][0] - 7.0 - 8.0 * ri
        if walking:
            gpx -= 5.0 * math.sin(2 * math.pi * (ph + ri * 0.3))
        fy = gy - 1.5
        pts = [bez3(s0, (s0[0] - 4.0, s0[1] + 6.0), (gpx + 6.0, fy - 5.0 - 2.0 * ri), (gpx, fy), s / 16.0) for s in range(17)]
        items.append((bundle_end[ri + 1][2] - 0.3, lambda pts=pts, ri=ri: strand(c, pts, 4.6 - 0.4 * ri, 1.6, SIN_B_MID, period=spec['bandp'], u0=ri * 6.0, contrast=0.55, cap0=False, taper=1.4)))
    D.add_glow(spn[NS // 2][0], spn[NS // 2][1], R0 * 2.2, 0.16 + 0.42 * fill)
    items.sort(key=lambda it: it[0])
    for _, fn in items:
        fn()
    for q in range(4):                                                                                       # embers coming off it
        f = (t * 1.0 + q * 0.31) % 1.0
        ember(c, spn[NS // 2][0] + (-20.0 + 12.0 * q + 3.0 * math.sin(5.0 * f + q)), spn[NS // 2][1] - (10.0 + 22.0 * f) - 2.0 * q, 1.0 - 0.8 * f)


SPEC_B = dict(R0=9.0, sw=5.6, pitch=36.0, bandp=11.0, pin=1.6)


# ============================================================================================================================================================ the harness
def render_e(fn, key, k, atk=None, walking=False, ph=0.0, fr=1, wd=150, ht=None):
    old = D.LIGHT_TINT
    D.LIGHT_TINT = EMBER
    del EMBERS[:]
    try:
        im = D.render_d(fn, key, k, atk, walking, ph, fr, wd, ht)
        lay_embers(im, k)
        return im
    finally:
        D.LIGHT_TINT = old


TANGLES = [('LONG-ARM A  THE KNOT', knot_a, 'knot', 1.4, 150, 78), ('LONG-ARM B  THE BRAID', braid_b, 'braid', 1.4, 190, 84)]


def poses(fn, key, k, wd, ht):
    return [render_e(fn, key, k, atk, walking, ph, fr, wd, ht) for (_, atk, walking, ph, fr) in X.POSES]


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp'
    which = sys.argv[2:] or [s[2] for s in TANGLES]
    from PIL import Image
    for name, fn, key, k, wd, ht in TANGLES:
        if key not in which:
            continue
        cells = poses(fn, key, k, wd, ht)
        w = sum(c.width for c in cells) + 8 * (len(cells) + 1)
        im = Image.new('RGBA', (w, max(c.height for c in cells) + 16), (88, 80, 78, 255))
        x = 8
        for c in cells:
            im.alpha_composite(c, (x, 8))
            x += c.width + 8
        im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
        im.convert('RGB').save(os.path.join(out, 'prev_%s.png' % key))
        print('ok', key, im.size)

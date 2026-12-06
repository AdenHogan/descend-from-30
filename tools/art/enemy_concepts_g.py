#!/usr/bin/env python3
"""Concept art, part 7 (owner 2026-12-05): THE KNOT AND BRAID - the long-arm's two cord creatures made one.

The owner, looking at round 50w's A the Knot (a heap of fat oxblood coils) and B the Braid (an ivory cable of four tendons round a hot heart), asked for them to be combined:
"combine knot and brand [braid]. Remove the claws, make a red tendril strike first, then a white".

So (all in `enemy_concepts_e.py`'s own drawing - the same cord, the same palettes, the same grade - only the arrangement and the attack are new):

    the body      the Knot's HEAP of oxblood coils lies on the floor with its spill cords; the Braid's ivory CABLE grows out of the middle of it (the cable's rear end is lost among the coils - the near
                  coils lie over it) and arches forward over the heap, thicker in the middle than at either end; every cord is painted far to near in ONE list, so a white strand really does pass over
                  one red coil and under the next
    no claws      no pincer anywhere: every tendril thins to a plain whip-point
    the attack    the red tendril and the white one are cocked back together (the wind-up), then the RED one lashes out first - low, straight, quick - and while it is still coming back the WHITE one
                  follows - the cable stretches forward and its longest whip comes over the top in an arc.  One number drives it (`C.ATK`): -1..0 the wind-up, 0..1.25 the red lash, 0.85..2.4 the white one
                  (`lash()`; the sheets and the GIF choose the values)

Drawn under CLAUDE.md "Consistency and logic" 10 (nothing a player could read as genitals): no head, eye or mouth, nothing pink (oxblood and ivory), the body a mass of many cords and an arched cable that comes
apart into several whips at its front - never one plain tube with a cap; the tendrils leave the body at different heights and angles, taper to a point, and the two strikes are at two heights (red low, white over
the top).  Under "Context": a reaction of the body, no cause, nothing made by anyone.

A PREVIEW ONLY: nothing here is wired into creatures.py, KINDS, SCALE or the enemy scenes (precedent: enemy_concepts_e.py).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import creatures as C
import creatures_hd as HD
import enemy_concepts as X
import enemy_concepts_d as D
import enemy_concepts_e as E
from creatures import blob

bez3 = X.bez3
strand, spline, project, make_pile, ember = E.strand, E.spline, E.project, E.make_pile, E.ember

# (the Chimera's grade tones - HD.SHADOW / LIGHT / RIM / MOTTLE['cross'] - live in creatures_hd.py with every other kind's: the game's strips are graded with the same numbers)

RED3 = (E.SIN_A, E.SIN_A_MID, E.SIN_A_FAR)
WHITE3 = (E.SIN_B, E.SIN_B_MID, E.SIN_B_FAR)


# ============================================================================================================================================================ the attack clock
def ramp(x, a, b):
    """0 before a, 1 after b, an ease between."""
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


RED_OUT, RED_BACK = (0.0, 0.30), (0.65, 1.25)                # the red lash snaps out quickly and comes back slowly...
WHITE_OUT, WHITE_BACK = (0.85, 1.35), (1.65, 2.40)           # ...the white one starts while the red is still coming back, and takes longer


def lash(a):
    """-> (red cocked, red out, white cocked, white out), 0..1 each; what is left of 1 is the rest pose.  `a` is the attack value: None = no attack, below 0 = the wind-up (both cocked, by how far),
    above 0 = the combo's clock: the red lash first, then the white."""
    if a is None:
        return 0.0, 0.0, 0.0, 0.0
    if a < 0:
        w = min(1.0, -a)
        return w, 0.0, w, 0.0
    ro, wo = ramp(a, *RED_OUT), ramp(a, *WHITE_OUT)
    return 1.0 - ro, ro - ramp(a, *RED_BACK), 1.0 - wo, wo - ramp(a, *WHITE_BACK)


def mix_pts(rest, cock, ext, c, e):
    """One tendril's control points between its rest, cocked and struck poses (weights c, e; the rest takes what is left)."""
    r = 1.0 - c - e
    return [(rest[i][0] * r + cock[i][0] * c + ext[i][0] * e, rest[i][1] * r + cock[i][1] * c + ext[i][1] * e) for i in range(len(rest))]


# ============================================================================================================================================================ the parts
HEAP_R = 19.0
CABLE = dict(                                                # the cable's four spine points (x from the middle, height above the floor): rest / cocked / struck
    rest=((-6.0, 10.0), (-4.0, 40.0), (24.0, 50.0), (46.0, 22.0)),
    cock=((-6.0, 10.0), (-18.0, 40.0), (2.0, 58.0), (30.0, 24.0)),
    ext=((-6.0, 10.0), (-10.0, 26.0), (22.0, 30.0), (48.0, 16.0)),
)
WHITES = (                                                   # the cable's front comes apart into whips: (the middle point, the tip) from its front end, up positive - rest / cocked / struck
    dict(rest=((16, 20), (36, 17)), cock=((-14, 8), (-34, 4)), ext=((36, 40), (70, 8)), w=5.0, ph=0.0, bow=5.0),                         # the striker: over the top in an arc
    dict(rest=((20, 8), (42, 5)), cock=((-12, 2), (-30, -4)), ext=((-8, 10), (-26, 14)), w=4.6, ph=0.35, bow=1.0),
    dict(rest=((14, -4), (31, -9)), cock=((-10, -6), (-26, -14)), ext=((-8, 0), (-24, -4)), w=4.4, ph=0.7, bow=-1.0),
)
REDS = (                                                     # the heap's tendrils: root (from the heap's middle), then the three control points - rest / cocked / struck (design px, y down)
    dict(root=(11.0, 1.0), rest=((20, 3), (32, 6), (44, 3)), cock=((10, -16), (-6, -30), (-20, -33)), ext=((36, -8), (68, -17), (100, -9)), w=6.2, ph=0.0, z=0.12, frayed=False),   # the striker: low and straight
    dict(root=(-8.0, -4.0), rest=((-12, -18), (-22, -30), (-34, -26)), cock=((-12, -22), (-24, -36), (-38, -34)), ext=((-14, -12), (-26, -18), (-42, -12)), w=4.6, ph=0.45, z=-0.35, frayed=False),
    dict(root=(-13.0, -1.0), rest=((-24, -8), (-34, -2), (-44, -9)), cock=((-24, -10), (-34, -16), (-44, -8)), ext=((-24, -8), (-36, -2), (-50, -8)), w=4.2, ph=0.9, z=-0.4, frayed=False),
)
SPILL = ((-13.0, -1.0, 0.0), (-5.0, 7.0, 0.5), (6.0, 1.0, 0.25), (14.0, 6.0, 0.75))        # the heap's feet: root x on the heap (R / 17 units), the foot's offset from it, gait phase
SPILL_STRIDE = 10.0                                                                         # how far a foot steps in a walk (design px): 2 x 10 x 1.4 / 1.33 s = 21 px/s is the speed the drawn walk is right for (scripts/enemy_zombie_longarm.gd WALK_DESIGN_SPEED); it was 7 until round 51c
SPEC_C = dict(period=7.0, cords=make_pile(1, 4, HEAP_R, flat=0.9, w=5.8, lie=0.6), R0=8.4, sw=5.2, pitch=34.0, bandp=11.0)


def pile_items(c, cords, ang, tilt, C0, R, flow, period, stretch, contrast=0.85, arc=6):
    """The heap's coils as (depth in design px, painter) arcs: `enemy_concepts_e.paint_cords` cut the same way, but handed back so the cable's arcs can be sorted in among them."""
    out = []
    for cord in cords:
        pr = project(cord['pts'], ang, tilt, C0, stretch)
        smp = spline(pr, closed=False, per=6)
        n = len(smp)
        cum = [0.0]
        for i in range(1, n):
            cum.append(cum[-1] + math.hypot(smp[i][0] - smp[i - 1][0], smp[i][1] - smp[i - 1][1]))
        tot = cum[-1] or 1.0
        ws, zs = [], []
        for i in range(n):
            f = cum[i] / tot
            e = cord['end']
            tp = min(1.0, f / e, (1.0 - f) / e) if e > 0 else 1.0
            ws.append(cord['w'] * (0.42 + 0.58 * tp) * (1.0 + 0.10 * smp[i][2] / R))
            zs.append(max(-1.0, min(1.0, smp[i][2] / R)))
        for a0 in range(0, n - 1, arc - 1):
            a1 = min(n, a0 + arc)
            if a1 - a0 < 2:
                continue
            xy = [(p[0], p[1]) for p in smp[a0:a1]]
            zm = sum(p[2] for p in smp[a0:a1]) / (a1 - a0)
            out.append((zm, lambda xy=xy, w=ws[a0:a1], zz=zs[a0:a1], u0=cum[a0], c0=(a0 == 0), c1=(a1 == n), cid=cord['id']: strand(
                c, xy, tone=RED3, ws=w, zs=zz, twist=True, period=period, u0=u0 + flow * period + cid * 2.3, cap0=c0, cap1=c1, fib=cid + 1, contrast=contrast)))
    return out


def cross_c(c, ph, pulse, walking, fr):
    a = C.ATK
    t = ph if walking else fr / 6.0
    sw = math.sin(2 * math.pi * t)
    rc, re_, wc, we = lash(a)
    cock, lunge = max(rc, wc), max(re_, we)
    fill = max(0.0, min(1.0, 0.50 + 0.12 * sw * (1.0 - cock) + 0.50 * cock - 0.25 * lunge))
    spec = SPEC_C
    K = C.K
    gy = D.ground()
    cx = 66.0
    R = HEAP_R
    u = R / 17.0
    hx = cx - 6.0 - 2.0 * cock + 5.0 * re_                                                                  # the heap: it draws in for the wind-up and shoves forward on the red lash
    hy = gy - 9.0 * u + 1.5 * cock + 1.0 * re_ - (0.9 * abs(math.sin(2 * math.pi * ph)) if walking else 0.45 * pulse)
    period = spec['period']
    flow = t
    ang = 0.35 + 0.55 * math.sin(2 * math.pi * t) + 0.9 * cock - 0.4 * re_ + (0.45 * math.sin(4 * math.pi * ph) if walking else 0.0)
    tilt = 0.38 + 0.06 * math.sin(2 * math.pi * t)
    stretch = (1.0 + 0.28 * re_ - 0.14 * rc + 0.04 * math.sin(2 * math.pi * t), 1.0 - 0.22 * re_ + 0.12 * rc - 0.05 * math.sin(2 * math.pi * t))
    items = []                                                                                              # (depth in design px, painter): everything painted far to near

    # ---- the cable: its spine, then four strands wound round a hot heart (enemy_concepts_e.braid_b, with its rear end inside the heap)
    ctrl = [(cx + p[0], gy - p[1]) for p in mix_pts(CABLE['rest'], CABLE['cock'], CABLE['ext'], wc, we)]
    br = math.sin(2 * math.pi * t)
    if walking:                                                                                              # it gathers as the heap rolls
        g = 0.5 + 0.5 * math.sin(2 * math.pi * ph)
        ctrl[1] = (ctrl[1][0] + 3.0 * g, ctrl[1][1] - 4.0 * g)
        ctrl[2] = (ctrl[2][0] + 1.0 * g, ctrl[2][1] - 4.0 * g)
    elif a is None:
        ctrl[2] = (ctrl[2][0], ctrl[2][1] - 1.4 * br)
        ctrl[1] = (ctrl[1][0], ctrl[1][1] - 0.9 * math.sin(2 * math.pi * t + 1.2))
    NS = 130
    spn = [bez3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], s / float(NS)) for s in range(NS + 1)]
    ss = [0.0]
    for i in range(1, NS + 1):
        ss.append(ss[-1] + math.hypot(spn[i][0] - spn[i - 1][0], spn[i][1] - spn[i - 1][1]))
    tn_, nr_ = [], []
    for i in range(NS + 1):
        a_, b_ = spn[max(0, i - 1)], spn[min(NS, i + 1)]
        dx, dy = b_[0] - a_[0], b_[1] - a_[1]
        ln = math.hypot(dx, dy) or 1.0
        tn_.append((dx / ln, dy / ln))
        nr_.append((dy / ln, -dx / ln))
    R0 = spec['R0'] * (1.0 - 0.26 * we + 0.10 * wc)
    pitch = spec['pitch'] * (1.0 + 0.55 * we - 0.15 * wc)
    tau = -2 * math.pi * t * (1.0 + 0.8 * we)
    sw0 = spec['sw'] * (1.0 - 0.18 * we)
    cph = [0.0]
    for k in range(1, NS + 1):
        pl = pitch * (1.0 + 0.30 * math.sin(2 * math.pi * (k / float(NS) * 0.9) + 0.6))
        cph.append(cph[-1] + 2 * math.pi * (ss[k] - ss[k - 1]) / pl)
    hp = [(spn[i][0], spn[i][1]) for i in range(NS + 1)]
    hw = [(R0 * 1.15 * (math.sin(math.pi * (0.05 + 0.90 * i / NS)) ** 0.7)) * ramp(i / float(NS), 0.16, 0.46) + 0.2 for i in range(NS + 1)]
    items.append((-R0 * 1.3 - 2.0, lambda: strand(c, hp, tone=E.HEART, ws=hw, twist=False, edge=False)))
    bundle_end = []
    for si in range(4):
        pts, zs, zpx, ws = [], [], [], []
        for k in range(NS + 1):
            uu = k / float(NS)
            env = math.sin(math.pi * (0.05 + 0.90 * uu)) ** 0.7
            rho = R0 * env * (1.0 + (0.85 * math.exp(-((uu - 0.40) / 0.09) ** 2) if si == 1 else 0.0) + (0.6 * math.exp(-((uu - 0.68) / 0.07) ** 2) if si == 2 else 0.0))
            phi = cph[k] + tau + si * math.pi / 2 + 0.45 * math.sin(2 * math.pi * (uu * 1.3 + 0.17 * si))
            nx, ny = nr_[k]
            pts.append((spn[k][0] + nx * rho * math.cos(phi), spn[k][1] + ny * rho * math.cos(phi)))
            zs.append(max(-1.0, min(1.0, math.sin(phi) * env)))
            zpx.append(rho * math.sin(phi))
            ws.append(sw0 * (0.60 + 0.40 * env) * (1.0 + 0.12 * math.sin(2 * math.pi * (uu * 2.0 + si * 0.37))))
        bundle_end.append((pts[0], pts[-1], zs[0], zs[-1]))
        arc = 6
        for a0 in range(0, NS, arc - 1):
            a1 = min(NS + 1, a0 + arc)
            if a1 - a0 < 2:
                continue
            seg, sz, sws = pts[a0:a1], zs[a0:a1], ws[a0:a1]
            items.append((sum(zpx[a0:a1]) / (a1 - a0), lambda seg=seg, sz=sz, sws=sws, u_at=ss[a0], si=si, a0=a0, a1=a1: strand(
                c, seg, tone=WHITE3, ws=sws, zs=sz, twist=True, period=spec['bandp'], u0=u_at + t * spec['bandp'], contrast=0.55, cap0=(a0 == 0), cap1=(a1 == NS + 1), fib=si + 1)))
    F = ctrl[3]
    ftan = tn_[-1]
    for wi, wh in enumerate(WHITES):                                                                         # the whips: the first is the striker, over the top in an arc
        st_pt, z1 = bundle_end[wi][1], bundle_end[wi][3]
        (p2k, tk) = mix_pts(wh['rest'], wh['cock'], wh['ext'], wc, we)
        p2 = (F[0] + p2k[0], F[1] - p2k[1])
        tip = (F[0] + tk[0], F[1] - tk[1])
        p1 = (st_pt[0] + ftan[0] * 3.0 + (p2[0] - st_pt[0]) * 0.30, st_pt[1] + ftan[1] * 3.0 + (p2[1] - st_pt[1]) * 0.30)
        raw = [bez3(st_pt, p1, p2, tip, s / 40.0) for s in range(41)]
        wv = 2.6 * (1.0 - 0.6 * wc - 0.75 * we) + (0.8 if walking else 0.0)
        pts = []
        for i, (x, y) in enumerate(raw):
            f = i / 40.0
            dx, dy = (raw[min(40, i + 1)][0] - raw[max(0, i - 1)][0]), (raw[min(40, i + 1)][1] - raw[max(0, i - 1)][1])
            ln = math.hypot(dx, dy) or 1.0
            off = wv * math.sin(2 * math.pi * (f * 1.25 - t + wh['ph'])) * math.sin(math.pi * min(1.0, f * 1.1)) + wh['bow'] * we * math.sin(math.pi * f)
            pts.append((x + dy / ln * off, y - dx / ln * off))
        tone = E.SIN_B if z1 > -0.2 else E.SIN_B_MID
        items.append(((z1 + 0.5) * R0, lambda pts=pts, wh=wh, tone=tone, wi=wi: strand(
            c, pts, wh['w'], 0.9, tone, period=spec['bandp'], u0=t * spec['bandp'] + wi * 5.0, contrast=0.55, cap0=False, fib=wi + 2, taper=1.5)))

    def draw_wisp():                                                                                         # the fourth strand does not reach: it thins to a loose wisp that curls up and forward
        ex, ey = bundle_end[3][1]
        ang0 = math.atan2(ftan[1], ftan[0])
        tp = [(ex + math.cos(ang0 - 0.9 * (i / 13.0)) * i * 1.2, ey + math.sin(ang0 - 0.9 * (i / 13.0)) * i * 1.2 - 3.0 * (i / 13.0) ** 2) for i in range(14)]
        strand(c, tp, 3.4, 0.6, E.SIN_B_MID, twist=False, cap0=False, taper=1.2)
    items.append(((bundle_end[3][3] + 0.4) * R0, draw_wisp))

    # ---- the heap's coils
    items.extend(pile_items(c, spec['cords'], ang, tilt, (hx, hy), R, flow, period, stretch))

    # ---- the red tendrils
    for ri, rd in enumerate(REDS):
        r0 = (hx + rd['root'][0], hy + rd['root'][1])
        cp = mix_pts(rd['rest'], rd['cock'], rd['ext'], rc, re_)
        cc = [r0] + [(hx + p[0], hy + p[1]) for p in cp]
        raw = [bez3(cc[0], cc[1], cc[2], cc[3], s / 40.0) for s in range(41)]
        wv = 2.6 * (1.0 - 0.6 * rc - 0.75 * re_) + (0.8 if walking else 0.0)
        pts = []
        for i, (x, y) in enumerate(raw):
            f = i / 40.0
            dx, dy = (raw[min(40, i + 1)][0] - raw[max(0, i - 1)][0]), (raw[min(40, i + 1)][1] - raw[max(0, i - 1)][1])
            ln = math.hypot(dx, dy) or 1.0
            off = wv * math.sin(2 * math.pi * (f * 1.25 - t + rd['ph'])) * math.sin(math.pi * min(1.0, f * 1.1))
            pts.append((x + dy / ln * off, y - dx / ln * off))

        def draw_red(pts=pts, rd=rd, ri=ri):
            tone = E.SIN_A if rd['z'] > 0 else E.SIN_A_MID
            strand(c, pts, rd['w'], 1.5, tone, period=period * 1.25, u0=flow * period * 1.25 + rd['ph'] * 9, contrast=0.62, cap1=True, fib=3 + ri, taper=2.0)
            if rd['frayed']:
                ex, ey = pts[-1]
                for dv in (-0.7, -0.15, 0.4):                                                                # a frayed end: three loose cords fanning out
                    tp = [(ex + math.cos(math.pi + dv + 0.05 * i * dv) * i * 1.7, ey + math.sin(math.pi + dv) * i * 1.5 + 0.12 * i * i) for i in range(9)]
                    strand(c, tp, 2.2, 0.5, E.SIN_A_MID, twist=False)
        items.append((rd['z'] * R, draw_red))
    items.sort(key=lambda it: it[0])

    def draw_spill(root, fdx, gp, near):
        r0 = (hx + root * u, hy + 7.0 * u)
        if walking:
            f = C.step(ph + gp + 0.25, hx + (root + fdx) * u, SPILL_STRIDE, 4.5)
            fx, fy = f[0], f[1] + (gy - C.G)
        else:
            fx, fy = hx + (root + fdx) * u + (0.7 * math.sin(2 * math.pi * t + gp * 6.0) if a is None else 0.0), gy - 1.3
        sgn = 1.0 if fdx >= 0 else -1.0
        p1 = (r0[0] + sgn * 5.0 * u, r0[1] + 6.0 * u)
        p2 = (fx - sgn * 5.0, fy - 3.5)
        pts = [bez3(r0, p1, p2, (fx, fy), s / 16.0) for s in range(17)]
        for q in range(1, 7):                                                                                # the tip lies along the floor and thins to a point
            pts.append((fx + sgn * q * 1.5, fy - 0.05 * q * q))
        strand(c, pts, 4.4, 1.2, E.SIN_A if near else E.SIN_A_FAR, period=period * 1.25, u0=gp * 9.0 + flow * period * 1.25, contrast=0.62, fib=7)

    # back to front: the far spill, the dark inside the heap, the cords (heap, cable and tendrils in one list), the near spill
    for (root, fdx, gp) in SPILL[:2]:
        draw_spill(root, fdx, gp, False)
    blob(c, hx, hy + 0.2 * u, R * 1.15, R * 0.20, E.CORE_A, wet=False)
    D.add_glow(hx, hy, R * 1.4, 0.06 + 0.20 * fill)
    D.add_glow(spn[NS // 2][0], spn[NS // 2][1], R0 * 2.2, 0.16 + 0.42 * fill)
    for _, fn in items:
        fn()
    for (root, fdx, gp) in SPILL[2:]:
        draw_spill(root, fdx, gp, True)
    for q in range(4):                                                                                       # embers coming off it, scattered (never a pair)
        f = (t * 1.0 + q * 0.29) % 1.0
        ember(c, hx + (-16.0 + 12.0 * q + 3.0 * math.sin(6.0 * f + q)) * u, hy - (8.0 + 24.0 * f) * u - 2.0 * q, 1.0 - 0.8 * f)


# the values of the attack the sheets show: the wind-up, the red lash out, the white lash out
A_WIND, A_RED, A_WHITE = -1.0, 0.45, 1.50
CROSS = ('LONG-ARM C  KNOT AND BRAID', cross_c, 'cross', 1.4, 200, 82)
POSES_C = (('idle', None, False, 0.0, 1), ('walk', None, True, 0.1, 2), ('wind-up', A_WIND, False, 0.25, 4), ('RED lashes', A_RED, False, 0.25, 5), ('WHITE lashes', A_WHITE, False, 0.25, 5))


def poses(fn=cross_c, key='cross', k=1.4, wd=200, ht=82):
    return [E.render_e(fn, key, k, atk, walking, ph, fr, wd, ht) for (_, atk, walking, ph, fr) in POSES_C]


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp'
    from PIL import Image
    cells = poses()
    w = sum(c.width for c in cells) + 8 * (len(cells) + 1)
    im = Image.new('RGBA', (w, max(c.height for c in cells) + 16), (88, 80, 78, 255))
    x = 8
    for c in cells:
        im.alpha_composite(c, (x, 8))
        x += c.width + 8
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    im.convert('RGB').save(os.path.join(out, 'prev_cross.png'))
    print('ok cross', im.size)

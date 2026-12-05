#!/usr/bin/env python3
"""Concept art, part 3 (owner 2026-12-05): THE SPITTER, round three.

The owner, of the Gullet's round two (a see-through belly, a bag of a jaw): "I don't really like where the designs are going for our spitter. These aren't great", and then "our theme can be more
reptilian".  So this is not a person with an organ any more: it is an animal, a REPTILE, drawn the way a lizard is built - a long low body on four splayed legs (or a hunched two), a heavy tail,
a wedge of a head with a brow, an amber eye with a slit pupil, scales, a crest - with the spit made where a lizard would make it, in the THROAT (a pouch that swells and glows with acid before it
spits), thrown from an open jaw in a lobbed arc.

    A THE BASILISK   a long, low, olive lizard on four legs, a rust crest down its back, a pale throat pouch that swells with acid; it rears up and throws its head forward
    B THE FRILL      a hunched, upright thing on two thick legs with a tail to balance it and a FAN of skin behind the head that flares open, lit green from inside with the acid, when it spits
    C THE GILA       a squat, wide, armoured brute in the warning colours of a beaded lizard (black with orange beads), its jaw swollen into two glowing glands; slow, heavy, low

Drawn under the owner's round-50t rules for creatures (CLAUDE.md "Consistency and logic" 10) so nothing can be read as what the bloom was read as: no upright tube with a cap or an opening, a HEAD that is a
head (a skull, a brow, an eye, a jaw with teeth), no fleshy pink, the spit thrown from an open jaw as a lobbed gout, nothing hanging between the legs.  (The throat pouch hangs under the CHIN, far
forward of the legs, and is skin with a light in it - a lizard's, not an organ's.)

A PREVIEW ONLY: nothing here is wired into creatures.py, KINDS, SCALE, GOO or the enemy scenes (precedent: enemy_concepts.py, enemy_concepts_b.py).  Same generator, same passes.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import creatures as C
import creatures_hd as HD
import people as P
import enemy_concepts as X
import enemy_concepts_b as XB
from creatures import blob, pal, one

ACID = X.ACID
phase = X.phase
key3 = X.key3
bez3 = X.bez3
add = X.add
BONE = X.BONE
DARK = X.DARK
MOUTH = (38, 8, 16, 255)                                   # the inside of a mouth: a dark wine, not a pink
TONGUE = (154, 30, 58, 255)
HORN = (70, 58, 40, 255)                                   # claws

# --- A: THE BASILISK - olive back, a sickly yellow belly, a rust crest
BAS = pal('68782e', '46561e', '222c0e', '9aae50')
BAS_FAR = pal('46561e', '2e3a14', '161c08', '687a34')
BELLY = pal('c8b45a', 'a08c3a', '5e4e1c', 'e8da8a')
CREST = pal('c0602a', '8c4018', '482008', 'e8904c')
SACSKIN = pal('d4c468', 'ac9a42', '68581e', 'eee29c')
# --- C: THE GILA - black, with orange beads, a dull dark belly
GIL = pal('3a2c2c', '261c1e', '100a0c', '665250')
GIL_FAR = pal('261c1e', '181012', '0a0708', '463836')
GBELLY = pal('786654', '584a3c', '30261c', '9c8a74')
GCREST = pal('ec9c2a', 'b87214', '6a3c06', 'ffcc62')
# --- B: THE FRILL - teal scales, a pale green belly, an amber rim, the frill dull until the acid is in it
FRL = pal('3e7c7a', '285a5c', '122c30', '70bcae')
FRL_FAR = pal('285a5c', '183c40', '0a1a1e', '468480')
FBELLY = pal('bccf72', '96a84a', '566424', 'e2eea2')
FCREST = pal('e8aa3a', 'b47a1a', '684006', 'ffd674')
FRDULL = pal('86924c', '5e6c38', '30401e', 'b0be72')
FRLIT = pal('c4f050', '8cc828', '3c7a10', 'f0ffb0')
# --- hue passes
HD.SHADOW.update({'basilisk': (30, 36, 18), 'frill': (20, 36, 44), 'gila': (36, 18, 12)})
HD.LIGHT.update({'basilisk': (244, 236, 170), 'frill': (220, 244, 210), 'gila': (255, 216, 150)})
HD.RIM.update({'basilisk': (190, 255, 160), 'frill': (170, 255, 200), 'gila': (255, 196, 110)})
HD.MOTTLE.update({'basilisk': 0.25, 'frill': 0.25, 'gila': 0.2})


def lz_state(ph, pulse, walking, fr):
    a = C.ATK
    t = ph if walking else fr / 6.0
    wind, strike = phase(a)
    sw = math.sin(2 * math.pi * t)
    bob = 0.6 * math.sin(4 * math.pi * ph) if walking else 0.25 * pulse
    if a is None:
        fill = 0.40 + (0.10 * math.sin(4 * math.pi * ph) if walking else 0.10 * sw)
    elif a < 0:
        fill = 0.40 + 0.60 * wind
    else:
        fill = 1.0 - 0.85 * strike
    return a, t, wind, strike, sw, bob, fill


def scale_texture(c, tones, pitch=3):
    """Scales: a half-drop lattice of marks, each pixel a tone darker than the one it sits on (only on the body's own colours: never on an eye, a tooth, a crest or the outline)."""
    order = {}
    for tn in tones:
        order[tn['l']] = tn['m']
        order[tn['m']] = tn['d']
        order[tn['d']] = tn['dd']
    for Y_ in range(1, P.CH - 1, pitch):
        off = (pitch + 1) // 2 if (Y_ // pitch) % 2 else 0
        for X_ in range(1 + off, P.CW - 1, pitch + 1):
            col = c.px[X_, Y_]
            if col in order and c.px[X_ - 1, Y_] in order and c.px[X_, Y_ - 1] in order:
                c.px[X_, Y_] = order[col]
                if c.px[X_ + 1, Y_] in order and c.px[X_ + 1, Y_ - 1] in order:
                    c.px[X_ + 1, Y_] = order[c.px[X_ + 1, Y_]]


def bead_texture(c, tones, bead, seed=3):
    """Beads: 2 x 2 blocks of orange, in clusters that come and go (a beaded lizard's blotches), each in the tone of the shading it sits on."""
    order = {}
    for tn in tones:
        for k_ in ('l', 'm', 'd', 'dd'):
            order[tn[k_]] = k_
    for Y_ in range(1, P.CH - 2, 3):
        off = 2 if (Y_ // 3) % 2 else 0
        for X_0 in range(1 + off, P.CW - 3, 4):
            X_ = X_0 + ((X_0 * 7 + Y_ * 13) % 3 - 1) * (1 if (X_0 + Y_) % 5 else 0)                    # a bead is not always where the lattice puts it
            f = math.sin(X_ * 0.23 + 1.3 + seed) + math.sin(Y_ * 0.31 + X_ * 0.07) + 0.6 * math.sin((X_ + Y_) * 0.13)
            if f < 0.15 or (X_0 * 5 + Y_ * 3) % 11 == 0:
                continue
            ks = [order.get(c.px[X_ + dx, Y_ + dy]) for dx in (0, 1) for dy in (0, 1)]
            if None in ks:
                continue
            k0 = ks[0]
            c.px[X_, Y_] = bead[k0]
            c.px[X_ + 1, Y_] = bead[{'l': 'm', 'm': 'd', 'd': 'dd', 'dd': 'dd'}[ks[2]]]
            c.px[X_, Y_ + 1] = bead[{'l': 'm', 'm': 'd', 'd': 'dd', 'dd': 'dd'}[ks[1]]]
            c.px[X_ + 1, Y_ + 1] = bead[{'l': 'd', 'm': 'dd', 'd': 'dd', 'dd': 'dd'}[ks[3]]]


def ring_texture(c, tones, bead, period=6):
    """Rings round the tail: every other band is the bead colour, in the shading it sits on."""
    order = {}
    for tn in tones:
        for k_ in ('l', 'm', 'd', 'dd'):
            order[tn[k_]] = k_
    for X_ in range(P.CW):
        if (X_ // period) % 2:
            continue
        for Y_ in range(P.CH):
            k_ = order.get(c.px[X_, Y_])
            if k_ is not None:
                c.px[X_, Y_] = bead[k_]


def belly_wash(c, a, b, tone, belly, depth, back=0.0):
    """The pale belly: every pixel of the body's own colours that lies on the FRONT-LOW side of the line a -> b (design px; more than `depth` from it, within its length) is recoloured into the belly's tones, so it follows
    the silhouette instead of lying on it as a strap."""
    K = C.K
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dy) or 1.0
    ux, uy = dx / ln, dy / ln
    nx, ny = -uy, ux
    if ny < 0:
        nx, ny = -nx, -ny
    order = {tone[k_]: k_ for k_ in ('l', 'm', 'd', 'dd')}
    for Y_ in range(P.CH):
        for X_ in range(P.CW):
            k_ = order.get(c.px[X_, Y_])
            if k_ is None:
                continue
            x, y = (X_ + 0.5) / K - a[0], (Y_ + 0.5) / K - a[1]
            along = (x * ux + y * uy) / ln
            side = x * nx + y * ny
            if side > depth and 0.0 + back <= along <= 1.0:
                c.px[X_, Y_] = belly[k_]


def lz_foot(c, f, tone, sc=1.0, claws=True):
    blob(c, f[0] + 1.6 * sc, f[1] - 0.9, 3.4 * sc, 1.5, tone, wet=False)
    if claws:
        for q in range(3):
            C.dot(c, f[0] + 4.2 * sc + 0.9 * q, f[1] - 0.8 + 0.1 * q, HORN, 1)


def lz_frame(H, th, S):
    sc = S['head']
    return lambda x, y: XB.loc(H, th, (x * sc, y * sc))


def lz_head(c, H, th, gape, S, flick=False):
    """A lizard's head from its own frame (x along the face, y down it): a wedge of skull and snout, a heavy brow, an amber eye with a slit pupil, a nostril, a hinged lower jaw, teeth - and,
    when it is open, a dark mouth."""
    sc = S['head']
    sn = S.get('snout', 1.0)
    tone, jtone, brow, eye = S['body'], S['belly'], S['crest'], S['eye']
    L = lz_frame(H, th, S)
    hinge, tip = L(0.5, 2.6), L(10.4 * sn, 3.2 + 3.8 * gape)
    P.limb(c, hinge, tip, 2.5 * sc, jtone)                                              # the lower jaw: pale underneath
    if gape > 0.10:
        XB.poly(c, [L(1.4, 2.6), L(10.8 * sn, 3.2), L(10.2 * sn, 3.2 + 3.8 * gape - 0.4), L(2.2, 2.8 + 1.7 * gape)], lambda x, y: MOUTH)
    for q in range(4):                                                                  # teeth in the lower jaw
        p = L((4.2 + 1.6 * q) * sn, 3.0 + 3.8 * gape * (4.2 + 1.6 * q) * sn / (10.4 * sn) - 0.2)
        C.dot(c, p[0], p[1], BONE, 1)
    for q in range(3 if S.get('horns', True) else 0):                                   # the spines at the back of the skull
        b = L(-2.4 - 0.9 * q, -2.6 + 1.4 * q)
        P.limb(c, b, (b[0] - 2.6 * sc, b[1] - (2.6 - 0.5 * q) * sc), 1.5 * sc, S['crest'])
    sk = L(0.0, 0.0)
    blob(c, sk[0], sk[1], 4.8 * sc, 3.9 * sc, tone)
    s1 = L(5.2 * sn, 1.0)
    blob(c, s1[0], s1[1], 4.6 * sc * (0.6 + 0.4 * sn), 2.5 * sc * (1.0 + 0.5 * (1.0 - sn)), tone, wet=False)
    s2 = L(9.2 * sn, 1.5)
    blob(c, s2[0], s2[1], 3.0 * sc * (0.6 + 0.4 * sn), 1.9 * sc * (1.0 + 0.5 * (1.0 - sn)), tone, wet=False)
    bw = L(2.0, -2.5)
    blob(c, bw[0], bw[1], 2.9 * sc, 1.1 * sc, brow, wet=False)                          # a heavy ridge over the eye
    e = L(2.2, -0.9)
    blob(c, e[0], e[1], 1.5 * sc, 1.5 * sc, one((26, 14, 10, 255)), wet=False)          # a dark socket,
    C.dot(c, e[0] - 0.4, e[1] - 0.6, eye, 2)                                            # an amber eye,
    X_, Y_ = int((e[0] + 0.1) * C.K), int((e[1] - 0.4) * C.K)
    c.raw(X_, Y_, DARK)                                                                 # and a slit for a pupil
    c.raw(X_, Y_ + 1, DARK)
    c.raw(X_, Y_ + 2, DARK)
    nz = L(10.4 * sn, 0.7)
    C.dot(c, nz[0], nz[1], DARK, 1)                                                     # a nostril
    for q in range(5):                                                                  # teeth in the upper jaw
        p = L((4.4 + 1.3 * q) * sn, 3.2)
        C.dot(c, p[0], p[1], BONE, 1)
    if flick:                                                                           # the tongue: a thin dark line, forked
        m0 = L(10.8 * sn, 3.4 + 1.2 * gape)
        m1 = (m0[0] + 5.0 * math.cos(th + 0.1), m0[1] + 5.0 * math.sin(th + 0.1))
        P.limb(c, m0, m1, 0.8, one(TONGUE))
        for sgn in (-1, 1):
            P.limb(c, m1, (m1[0] + 2.0 * math.cos(th + sgn * 0.7), m1[1] + 2.0 * math.sin(th + sgn * 0.7)), 0.6, one(TONGUE))
    return L


ACIDGLOW = pal('c4f050', '8cc828', '4c8410', 'f0ffb0')


def lz_sac(c, L, fill, S):
    """The throat pouch: a bag of pale skin hung along the underside of the jaw, from the chin back to the neck (a bearded dragon's, a pelican's), with the acid showing through it as a light.  It sags as it
    fills; it is skin first and light second, so it reads as part of the throat, not a ball held under it."""
    sc = S['head']
    N = L(2.6, 3.2)
    rx, ry = (5.2 + 0.9 * fill) * sc, (1.5 + 4.8 * fill) * sc
    blob(c, N[0], N[1], rx, ry, SACSKIN)
    gx, gy = N[0] + 0.3, N[1] + ry * 0.34
    blob(c, gx, gy, rx * 0.60, max(0.8, ry * (0.36 + 0.34 * fill)), ACIDGLOW, wet=False)
    if fill > 0.55:
        for q in range(-1, 2):                                                            # veins in the skin, over the light
            C.dot(c, N[0] + 1.8 * q - 0.3, N[1] + ry * 0.55, (96, 120, 36, 255), 1)


def lz_jowl(c, L, fill, S):
    """The Gila's venom glands: the lower jaw swollen under the cheek into a bag of black skin with the acid showing through it as a light (it is the jaw, not a pouch hung from it)."""
    sc = S['head']
    J = L(0.2, 4.6)
    rx, ry = (3.6 + 0.8 * fill) * sc, (2.2 + 1.8 * fill) * sc
    blob(c, J[0], J[1], rx, ry, S['body'])
    blob(c, J[0] + 0.5, J[1] + ry * 0.30, rx * 0.46, max(0.9, ry * (0.30 + 0.30 * fill)), ACIDGLOW, wet=False)                    # a window of light in it
    for q in range(3):                                                                                                             # beads on the swollen skin
        C.dot(c, J[0] - rx * 0.5 + q * rx * 0.55, J[1] - ry * 0.55 + 0.4 * (q % 2), S['crest']['m'], 2)


def lizard(c, ph, pulse, walking, fr, S):
    a, t, wind, strike, sw, bob, fill = lz_state(ph, pulse, walking, fr)
    K = C.K
    g = C.G
    body, far, belly, crest = S['body'], S['far'], S['belly'], S['crest']
    # --- the frame: hips and shoulders; it rears at the wind-up and lunges at the strike
    hx, hy = S['hx'] - 0.8 * wind + 1.0 * strike, g - S['hip_h'] + 1.0 * wind + bob
    sx = hx + S['length'] - 1.5 * wind + 3.2 * strike
    sy = g - S['sh_h'] - S['rear'] * wind + 1.8 * strike + bob
    # --- the tail: heavy at the root, swung from side to side as it walks, lifted to balance at the wind-up
    n = 16
    sway = math.sin(2 * math.pi * (t - 0.2)) * (2.8 if walking else 1.0)
    tb = (hx - 2.5, hy - 0.5)
    tl = S['tail']
    tp = [tb, (hx - 0.32 * tl, hy + 2.5 + 0.4 * sway), (hx - 0.66 * tl, g - 6.0 - 3.0 * wind + 0.9 * sway),
          (hx - tl, g - 11.0 - 6.5 * wind + 1.6 * sway + 1.0 * strike)]
    tpts = [bez3(tp[0], tp[1], tp[2], tp[3], i / float(n)) for i in range(n + 1)]
    for i in range(n):
        u = i / float(n)
        P.limb(c, tpts[i], tpts[i + 1], S['tail_w'] + (S['tail_tip'] - S['tail_w']) * u ** 0.75, body)
    if S.get('rings'):
        ring_texture(c, [body], S['crest'])
    # --- the far legs
    legs = S['legs']

    def hind(far_, off):
        f = C.step(ph + off + 0.25, hx - 4.0 + (3.0 if far_ else 0.0) - 1.0 * wind, S['stride'] if walking else 0.0, S['lift'])
        hip = (hx + (1.0 if far_ else -1.0), hy + 2.0)
        kn = ((hip[0] + f[0]) * 0.5 + 4.6, (hip[1] + f[1]) * 0.5 - 0.6)                      # a lizard's knee: out and FORWARD, the shin back to the foot
        P.limb2(c, hip, kn, (f[0], f[1] - 1.2), legs[0], legs[1], far if far_ else body, near=not far_)
        lz_foot(c, f, far if far_ else body, S['foot'])

    def fore(far_, off):
        f = C.step(ph + off + 0.25, sx + 4.0 + (3.0 if far_ else 0.0) - 2.0 * wind + 1.0 * strike, S['stride'] if walking else 0.0, S['lift'])
        sh = (sx - 1.0 + (1.5 if far_ else 0.0), sy + 2.4)
        el = ((sh[0] + f[0]) * 0.5 - 4.4, (sh[1] + f[1]) * 0.5 + 0.8)                         # the elbow out and BACK
        P.limb2(c, sh, el, (f[0], f[1] - 1.2), legs[0], legs[1], far if far_ else body, near=not far_)
        lz_foot(c, f, far if far_ else body, S['foot'])
    hind(True, 0.0)
    fore(True, 0.5)
    # --- the trunk: deep, long, a pale belly under it
    P.limb(c, (hx, hy), (sx, sy), S['torso_w'], body)
    blob(c, hx, hy, S['hips'][0], S['hips'][1], body, wet=False)
    blob(c, sx, sy, S['chest'][0], S['chest'][1], body)
    P.limb(c, (hx + 3.0, hy + S['torso_w'] * 0.33), (sx - 2.0, sy + S['torso_w'] * 0.33), S['torso_w'] * 0.34, belly)
    # --- the neck, from the shoulders to the back of the skull
    th = XB.k1(a, wind, strike, S['th'][0], S['th'][1], S['th'][2])
    H = add((sx + S['neck'][0], sy + S['neck'][1]), key3(a, wind, strike, (0.8 * sw * (0.0 if walking else 1.0), 0.0), (-1.2, -3.4), (6.0, 3.0)))
    P.limb2(c, (sx - 1.0, sy - 1.0), ((sx + H[0]) * 0.5 - 1.0, (sy + H[1]) * 0.5 - 0.8), (H[0] - 1.0, H[1] + 0.5), S['neck_w'][0], S['neck_w'][1], body)
    # --- the near legs go over the trunk
    hind(False, 0.5)
    fore(False, 0.0)
    scale_texture(c, [body, far], S['pitch'])
    if S.get('beads'):
        bead_texture(c, [body, far], S['crest'])
    # --- the crest down the back: spines along the head, the neck, the trunk and the tail's root, flaring at the wind-up
    back = [(H[0] - 2.0 + (sx - H[0]) * u_, H[1] - 2.2 + (sy - 5.0 - (H[1] - 2.2)) * u_) for u_ in (0.0, 0.25, 0.5, 0.75)]
    back += [(sx + (hx - sx) * u_, sy - S['torso_w'] * 0.5 + (hy - sy) * u_) for u_ in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0)]
    back += [(p[0], p[1] - 3.0) for p in tpts[1:7:2]]
    for i, p in enumerate(back if S['crest_h'] > 0 else []):
        h = (S['crest_h'] * (1.0 - 0.3 * i / len(back)) + 1.8 * wind) * (0.8 if walking else 1.0)
        XB.poly(c, [(p[0] - 1.3, p[1] + 0.6), (p[0] + 1.3, p[1] + 0.6), (p[0] - 0.9, p[1] - h)], lambda x, y, p=p: crest['l'] if x > p[0] - 0.4 else crest['m'])
        if fill > 0.55 and i % 2 == 0:                                                      # the acid climbs the crest as it charges: the tips light up
            C.dot(c, p[0] - 1.2, p[1] - h - 0.3, ACIDGLOW['l'] if fill < 0.9 else ACIDGLOW['ll'], 1)
    # --- the head, the pouch under its chin, the spit
    gape = 0.35 + 0.8 * wind + 0.95 * strike
    if S.get('sac', 'throat') == 'throat':
        lz_sac(c, lambda x, y: XB.loc(H, th, (x * S['head'], y * S['head'])), fill, S)
    L = lz_head(c, H, th, gape, S, flick=(a is not None and a < 0 and wind > 0.5) or (a is None and fr % 3 == 0 and not walking))
    if S.get('sac') == 'jowl':
        lz_jowl(c, L, fill, S)
        for (bx, by) in ((-1.4, -2.9), (0.9, -3.3), (3.4, -2.6)):                           # a beaded head
            q = L(bx, by)
            C.dot(c, q[0], q[1], S['crest']['m'], 2)
    M = L(11.0 * S.get('snout', 1.0), 3.0 + 2.0 * gape)
    XB.g3_spit(c, M, strike, t, reach=21.0, wind=wind)


BASILISK_SPEC = dict(body=BAS, far=BAS_FAR, belly=BELLY, crest=CREST, eye=(255, 196, 36, 255), hx=38.0, hip_h=12.0, sh_h=12.4, length=21.0, rear=3.4,
                     torso_w=9.6, hips=(6.0, 5.0), chest=(7.0, 6.0), legs=(5.2, 3.0), foot=1.0, stride=8.0, lift=3.4, tail=36.0, tail_w=7.4, tail_tip=0.9,
                     head=1.0, th=(0.10, -0.80, 0.50), neck=(9.0, -6.0), neck_w=(7.2, 5.6), crest_h=2.8, pitch=3)


def basilisk(c, ph, pulse, walking, fr):
    lizard(c, ph, pulse, walking, fr, BASILISK_SPEC)


def two_bone(hip, ankle, l1, l2, forward=True):
    """The knee of a two-bone leg (lengths l1, l2) from the hip to the ankle: bent forward (a bird's / a theropod's knee) or back."""
    dx, dy = ankle[0] - hip[0], ankle[1] - hip[1]
    full = math.hypot(dx, dy) or 1.0
    d = max(abs(l1 - l2) + 0.01, min(full, l1 + l2 - 0.01))
    ux, uy = dx / full, dy / full
    a_ = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
    h = math.sqrt(max(0.0, l1 * l1 - a_ * a_))
    qx, qy = -uy, ux
    if (qx > 0) != forward:
        qx, qy = -qx, -qy
    return (hip[0] + ux * a_ + qx * h, hip[1] + uy * a_ + qy * h)


FRILL_SPEC = dict(body=FRL, far=FRL_FAR, belly=FBELLY, crest=FCREST, eye=(252, 206, 40, 255), head=1.0, snout=1.0, horns=False, tail=31.0, pitch=3)


def frill(c, ph, pulse, walking, fr):
    """A hunched thing on two thick legs, a tail to balance it, small clawed arms held in at the chest, and a FAN of skin behind the head that is folded flat and dull at rest and flares, lit green from inside with the
    acid, as it rears to spit."""
    a, t, wind, strike, sw, bob, fill = lz_state(ph, pulse, walking, fr)
    S = FRILL_SPEC
    g = C.G
    body, far, belly = S['body'], S['far'], S['belly']
    hx, hy = 38.0 - 1.0 * wind + 1.5 * strike, g - 21.5 + 1.2 * wind + bob
    sx, sy = hx + 10.0 - 3.0 * wind + 3.5 * strike, hy - 10.5 - 2.5 * wind + 3.0 * strike
    # the tail: out behind, thick at the root, the tip swinging
    n = 16
    sway = math.sin(2 * math.pi * (t - 0.2)) * (2.4 if walking else 0.9)
    tl = S['tail']
    tp = [(hx - 3.0, hy - 0.5), (hx - 0.35 * tl, hy + 0.5 + 0.4 * sway), (hx - 0.68 * tl, hy + 2.5 + 0.9 * sway - 2.0 * wind), (hx - tl, hy + 5.0 + 1.6 * sway - 5.0 * wind + 1.0 * strike)]
    tpts = [bez3(tp[0], tp[1], tp[2], tp[3], i / float(n)) for i in range(n + 1)]
    for i in range(n):
        P.limb(c, tpts[i], tpts[i + 1], 8.2 + (1.0 - 8.2) * (i / float(n)) ** 0.75, body)

    def leg(far_, off):
        tone = far if far_ else body
        f = C.step(ph + off + 0.25, hx + 1.5 + (3.0 if far_ else 0.0), 7.0 if walking else 0.0, 3.6)
        hip = (hx + (1.5 if far_ else 0.0), hy + 2.0)
        ank = (f[0] - 3.8, f[1] - 7.4)
        kn = two_bone(hip, ank, 9.4, 9.0, True)
        P.limb2(c, hip, kn, ank, 8.2, 4.6, tone, near=not far_)
        P.limb(c, ank, (f[0] + 0.4, f[1] - 1.3), 3.6, tone, near=not far_)
        blob(c, f[0] + 2.2, f[1] - 0.9, 4.6, 1.5, tone, wet=False)
        for q in range(3):
            C.dot(c, f[0] + 5.6 + 0.8 * q, f[1] - 0.8 + 0.1 * q, HORN, 1)

    def arm(far_):
        tone = far if far_ else body
        S0 = (sx + 0.6 + (1.5 if far_ else 0.0), sy + 3.0)
        E = add(S0, key3(a, wind, strike, (1.6, 4.4), (5.0, 2.4), (6.0, 4.6)))
        Hd = add(S0, key3(a, wind, strike, (5.6, 6.2), (10.0, 0.8), (11.6, 4.0)))
        P.limb2(c, S0, E, Hd, 3.8, 2.5, tone, near=not far_)
        blob(c, Hd[0], Hd[1], 1.8, 1.6, tone, wet=False)
        for q in (-1, 0, 1):
            C.dot(c, Hd[0] + 1.2 + 0.9 * q, Hd[1] + 1.2 + 0.4 * abs(q), HORN, 1)
    arm(True)
    leg(True, 0.0)
    # the trunk: hunched, a pale belly down its front
    P.limb(c, (hx, hy), (sx, sy), 11.4, body)
    blob(c, hx, hy, 6.8, 6.0, body, wet=False)
    blob(c, sx, sy, 7.6, 6.8, body)
    th = XB.k1(a, wind, strike, 0.16, -0.62, 0.40)
    H = add((sx, sy), key3(a, wind, strike, (7.6 + 0.5 * sw * (0.0 if walking else 1.0), -5.6), (4.8, -8.2), (11.0, -0.6)))
    P.limb2(c, (sx - 1.0, sy - 1.5), ((sx + H[0]) * 0.5 - 1.0, (sy + H[1]) * 0.5 - 0.6), (H[0] - 1.0, H[1] + 1.0), 7.8, 6.2, body)
    belly_wash(c, (hx + 1.5, hy + 0.5), (sx + 1.0, sy + 1.0), body, belly, 1.5, back=0.10)
    leg(False, 0.5)
    arm(False)
    scale_texture(c, [body, far, belly], S['pitch'])
    # the frill: spokes fanned behind the head, skin between them; flat and dull at rest, wide and lit from inside once it is charged
    L = lz_frame(H, th, S)
    flare = XB.k1(a, wind, strike, 0.0, 1.0, 0.85)
    R = 5.0 + 6.8 * flare
    span = 0.40 + 0.90 * flare
    lit = flare > 0.45
    pl = FRLIT if lit else FRDULL
    F0 = (-1.8, 0.4)
    Fc = L(F0[0], F0[1])
    nsp = 8

    def tip(i, rr):
        ang = math.pi + span * (2.0 * i / (nsp - 1.0) - 1.0)
        return L(F0[0] + rr * math.cos(ang), F0[1] + rr * math.sin(ang))
    radii = [R * (1.0 - 0.12 * abs(2.0 * i / (nsp - 1.0) - 1.0)) for i in range(nsp)]

    def shade(x, y):
        d = math.hypot(x - Fc[0], y - Fc[1]) / max(1.0, R)
        if lit and d > 0.9:
            return pl['ll']
        return pl['dd'] if d < 0.24 else (pl['d'] if d < 0.52 else (pl['m'] if d < 0.8 else pl['l']))
    for i in range(nsp - 1):
        ang_m = math.pi + span * ((2.0 * i + 1.0) / (nsp - 1.0) - 1.0)
        rm = 0.80 * 0.5 * (radii[i] + radii[i + 1])
        mid = L(F0[0] + rm * math.cos(ang_m), F0[1] + rm * math.sin(ang_m))
        XB.poly(c, [Fc, tip(i, radii[i]), mid, tip(i + 1, radii[i + 1])], shade)
    for i in range(nsp):
        tp_ = tip(i, radii[i])
        P.limb(c, Fc, tp_, 0.9, one((34, 58, 54, 255)))
        C.dot(c, tp_[0] - 0.4, tp_[1] - 0.4, S['crest']['l'] if lit else S['crest']['d'], 1)
    gape = 0.35 + 0.8 * wind + 0.95 * strike
    L = lz_head(c, H, th, gape, S, flick=(a is not None and a < 0 and wind > 0.5) or (a is None and fr % 3 == 0 and not walking))
    M = L(11.0, 3.0 + 2.0 * gape)
    XB.g3_spit(c, M, strike, t, reach=21.0, wind=wind)


GILA_SPEC = dict(body=GIL, far=GIL_FAR, belly=GBELLY, crest=GCREST, eye=(250, 190, 40, 255), hx=40.0, hip_h=13.0, sh_h=13.6, length=19.0, rear=2.6,
                 torso_w=11.0, hips=(6.8, 5.6), chest=(8.0, 6.8), legs=(7.0, 4.6), foot=1.3, stride=6.0, lift=2.6, tail=19.0, tail_w=9.0, tail_tip=3.0,
                 head=1.22, snout=0.86, th=(0.14, -0.62, 0.12), neck=(8.6, -3.6), neck_w=(9.0, 7.8), crest_h=0.0, horns=False, sac='jowl', pitch=3, beads=True, rings=True)


def gila(c, ph, pulse, walking, fr):
    lizard(c, ph, pulse, walking, fr, GILA_SPEC)


SPIT3 = [('SPITTER A  THE BASILISK', basilisk, 'basilisk', 1.7, 112, None), ('SPITTER B  THE FRILL', frill, 'frill', 1.7, 112, None), ('SPITTER C  THE GILA', gila, 'gila', 1.7, 112, None)]


def render_c(fn, key, k, atk=None, walking=False, ph=0.0, fr=1, wd=112, ht=None):
    C.CANVAS_W[key], C.CANVAS_H[key] = wd, ht
    return X.render(fn, key, k, atk, walking, ph, fr, wd)


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp'
    from PIL import Image
    cells = []
    for name, fn, key, k, wd, ht in SPIT3:
        for (_, atk, walking, ph, fr) in X.POSES:
            cells.append(render_c(fn, key, k, atk, walking, ph, fr, wd, ht))
    w = sum(c.width for c in cells) + 8 * (len(cells) + 1)
    im = Image.new('RGBA', (w, max(c.height for c in cells) + 16), (88, 80, 78, 255))
    x = 8
    for c in cells:
        im.alpha_composite(c, (x, 8))
        x += c.width + 8
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    im.convert('RGB').save(os.path.join(out, 'spit3_preview.png'))
    print('ok', im.size)

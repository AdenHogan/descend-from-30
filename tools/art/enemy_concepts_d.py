#!/usr/bin/env python3
"""Concept art, part 4 (owner 2026-12-05): THE SPITTER, round four.

The owner, of the three reptiles (the Basilisk, the Frill, the Gila): "I don't like the reptile look of the spitter that you made, they look too dinosaur like, and not very horror monster.
I want something violent, otherworldly, and cruel."  (Earlier: "they don't look like horror creatures out of Lovecraft, they feel like silly aliens"; they liked THE DEEP for its "weirdly horrific,
messed up disproportionate teeth" and the Stretched for a deformed human with one human eye.)

So no animal at all this time.  Each of these is a body that is WRONG in one way you can read at once, with a face or a mouth that means it, and the acid is a LIGHT inside the body that the body
visibly pumps up to the mouth before it is thrown from an open jaw in a lobbed arc (the rule that came out of round 50t):

    A THE WEEPER   CRUEL.        a hunched, knuckle-walking thing the colour of a bruise, its mouth torn back past its eyes into a grin of too many small human teeth, its face being eaten by its own acid
                                 (a tear that glows, holes burnt through the cheek and temple, light leaking from the cracks in its skin); a second pair of small hands wring at its belly; it rears back and
                                 the jaw comes off its hinge
    B THE RIBJAW   OTHERWORLDLY. a drowned grey-blue PERSON with no mouth in its calm face and one human eye that never leaves you; its CHEST is the mouth, the ribs its teeth, lit from inside and locked
                                 together when it is shut; it leans back, the chest opens like a jaw, and the acid is thrown out of it
    C THE DRAGGER  VIOLENT.      half a person hauling itself along on two huge arms, the rest of it torn away at the waist: ribs torn through the flank with the acid showing between them, the spine
                                 trailing along the floor, the mouth never shut; it rears on its arms and slams down to spit

What was tried and dropped on the way (so nobody draws them again): B was first THE CAGE (a tall black-sinewed frame with ivory ribs round an acid core: a skeleton costume, and the Stretched's tall pale
silhouette again), then THE BACKBEND (a belly-up crab-walker with an upside-down head: it read as an arched insect, not a body), then the Ribjaw with a big-skulled grey head (a Roswell grey: silly alien)
before it became a person's head.  A was first a brown ape (a glowing organ in the hump read as a lantern), then a reptile snout, a gagged mouth, a visor brow and red buttons for wounds.

Drawn under CLAUDE.md "Consistency and logic" 10 (nothing a player could read as genitals): every head is a head (a brow, an eye, a jaw with teeth); the only thing that ends in an opening is a JAW;
no upright tube of one width, no fleshy pink, nothing hangs between the legs (the glow sits in the chest, the ribs, the cracks and the flank, never low and never at the tip of a tube), the spit leaves an open jaw (B's opened chest) as a lobbed gout.  And under "Context": a
reaction of the body, no cause, no elapsed time (no tally marks, no instruments of anyone's making).

A PREVIEW ONLY: nothing here is wired into creatures.py, KINDS, SCALE, GOO or the enemy scenes (precedent: enemy_concepts_c.py).  Same pipeline (the people's cel, the HD grade, the plum outline, the rim).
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
import enemy_concepts_c as XC
from creatures import blob, pal, one

ACID = X.ACID
phase = X.phase
key3 = X.key3
bez3 = X.bez3
add = X.add
k1 = XB.k1
loc = XB.loc


def lerp(a, b, t):
    """One number between a and b (enemy_concepts.lerp is for points)."""
    return a + (b - a) * t

MOUTH = (44, 8, 20, 255)                                   # the inside of a mouth: a dark wine, never a pink
GUM = (150, 28, 44, 255)
TOOTH = (238, 226, 184, 255)
TOOTH_D = (176, 160, 118, 255)
CLAW = (52, 40, 36, 255)
INK = (14, 8, 18, 255)

# --- A: THE GRIN - the colour of liver, with a bruise-black shadow; teeth, claws and the eye are the only pale things on it
GRN = pal('6c3e4e', '44203e', '180a20', '9a6e7c')
GRN_FAR = pal('3a2034', '241220', '0e0610', '70485c')
WOUND = pal('b02a3c', '741830', '360818', 'e85c78')
ACIDDIM = pal('62ac20', '3e8418', '1c5010', '9ed838')
EYE_A = (244, 232, 148, 255)
# --- B: THE BACKBEND - a drowned grey-blue (cold, so the acid is the only warm thing on it), bone-coloured knobs and teeth, a black wet eye
BKB = pal('6a8490', '445a6c', '16202e', '9cb4be')
BKB_FAR = pal('3e5260', '263442', '0c121c', '627a88')
BKH = pal('92aab4', '627a8c', '243444', 'c4d8de')

# --- C: THE DRAGGER - tallow-yellow, dead-looking, shadows gone olive-black; the wound is the only warm light on it
TAL = pal('a8955a', '76673a', '2c2412', 'd6c88a')
TAL_FAR = pal('6a5e38', '443c22', '1a160c', '948660')

HD.SHADOW.update({'grin': (44, 12, 44), 'back': (16, 24, 52), 'dragger': (60, 20, 52)})
HD.LIGHT.update({'grin': (206, 212, 186), 'back': (204, 232, 238), 'dragger': (255, 238, 186)})
HD.RIM.update({'grin': (120, 205, 130), 'back': (150, 255, 200), 'dragger': (170, 255, 170)})
HD.MOTTLE.update({'grin': 0.45, 'back': 0.3, 'dragger': 0.5})


GLOWS = []                                                 # (x, y, radius, strength) in design px: the acid's light, noted while a creature is drawn and laid on the body AFTER the passes
LIGHT_TINT = (176, 255, 96)


def add_glow(x, y, r, k):
    if k > 0.02:
        GLOWS.append((x, y, r, min(1.0, k)))


def post_glow(im, k):
    """Light the body from the acid: every opaque pixel within a source's radius is pulled toward the acid's colour by its falloff (pixels that are already acid are left alone).  A preview of what a light does;
    in the game the same job would be a PointLight2D (the Seam's)."""
    px = im.load()
    W, H = im.size
    for (gx, gy, r, st) in GLOWS:
        cx, cy, R = gx * k, gy * k, r * k
        for y in range(max(0, int(cy - R)), min(H, int(cy + R) + 1)):
            for x in range(max(0, int(cx - R)), min(W, int(cx + R) + 1)):
                p_ = px[x, y]
                if p_[3] == 0 or (p_[1] > p_[0] + 40 and p_[1] > p_[2] + 40):
                    continue
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy) / R
                if d >= 1.0:
                    continue
                w = (1.0 - d) ** 2 * st
                px[x, y] = tuple(min(255, int(p_[i] * (1.0 - 0.25 * w) + LIGHT_TINT[i] * 0.62 * w)) for i in range(3)) + (p_[3],)


def ground():
    """The ground row, in design px, of the canvas being drawn on (the feet stand on its last row whatever its height)."""
    return P.CH / C.K - 1.0


def in_poly(pts, x, y):
    """Is the point (x, y) inside the polygon `pts` (all design px)?"""
    ins, j = False, len(pts) - 1
    for i in range(len(pts)):
        if (pts[i][1] > y) != (pts[j][1] > y) and x < (pts[j][0] - pts[i][0]) * (y - pts[i][1]) / (pts[j][1] - pts[i][1]) + pts[i][0]:
            ins = not ins
        j = i
    return ins


def body_keep(c):
    """A `keep` for blob(): only where the body is already drawn (so a patch can never hang off the silhouette)."""
    def f(x, y):
        X_, Y_ = int(x * C.K), int(y * C.K)
        return 0 <= X_ < P.CW and 0 <= Y_ < P.CH and c.px[X_, Y_][3] > 0
    return f


def gash(c, x, y, ln, ang, w=1.0):
    """A long wound across the skin: a dark red cut with a lit lip along one side and a drip or two below it (thin, so it reads at this size; a patch of red read as a button)."""
    keep = body_keep(c)
    dx, dy = math.cos(ang), math.sin(ang)
    n = int(ln * C.K * 1.6)
    for i in range(n + 1):
        u = i / float(n)
        px_, py_ = x + dx * ln * u, y + dy * ln * u + 0.45 * math.sin(u * 9.0)
        blob(c, px_, py_, w * 0.9, w * 0.55, one(WOUND['dd']), wet=False, keep=keep)
        blob(c, px_ + 0.1, py_ + 0.25, w * 0.55, w * 0.3, one(WOUND['m']), wet=False, keep=keep)
        if i % 5 == 2:
            C.dot(c, px_, py_ - 0.9, WOUND['l'], 1)
    for q in (0.3, 0.7):
        C.dot(c, x + dx * ln * q, y + dy * ln * q + 1.2, WOUND['d'], 1)
        C.dot(c, x + dx * ln * q, y + dy * ln * q + 2.2, WOUND['dd'], 1)


def hand(c, W, d, tone, near, claws=3, size=1.0, spread=1.0, ln=3.6):
    """A hand: a palm, knuckles and `claws` hooked claws pointing along `d` (a unit vector in design px)."""
    px_, py_ = -d[1], d[0]
    blob(c, W[0] + d[0] * 0.8, W[1] + d[1] * 0.8, 2.5 * size, 2.1 * size, tone, wet=False)
    for q in range(claws):
        o = (q - (claws - 1) * 0.5) * 1.5 * spread
        b = (W[0] + d[0] * 2.2 + px_ * o, W[1] + d[1] * 2.2 + py_ * o)
        tip = (b[0] + d[0] * ln * size + px_ * o * 0.25, b[1] + d[1] * ln * size + py_ * o * 0.25)
        P.limb(c, b, tip, 1.3 * size, tone, near=near)
        C.dot(c, tip[0] - 0.4, tip[1] - 0.4, CLAW, 1)


# =================================================================================================================================================================== A: THE GRIN
def grin_head(c, H, th, gape, wind, strike, fill, pulse, tone=None, tone_far=None, weep=True, slope=15.0):
    """A bald long-domed head in profile, facing right.  The MOUTH does not stop where a mouth stops: it runs back to the hinge of the jaw, UP under the eye (the cheek is pulled up into a squint: that is
    what a smile looks like from the side), and is full of small even human teeth; the corner is torn.  Above it a heavy brow slants down toward the nose over a small pale eye: it is looking at you and it is
    enjoying it.  `gape` 0 is the clenched grin; 1 is the jaw off its hinge."""
    body, far = (tone or GRN), (tone_far or GRN_FAR)
    hs = 1.3                                                                             # the head is the threat: bigger than the body would carry
    L = lambda x, y: loc(H, th, (x * hs, y * hs))
    base = math.radians(slope)                                                           # the closed mouth's slope: rising toward the back (a smile) or falling (a scream)
    ang = base + math.radians(54.0 * gape)
    hp = (-0.3, 1.4)                                                                     # the hinge (and the torn corner of the mouth), in the head's frame
    hinge = L(*hp)

    def rot_(px_, py_, a_):
        return (hp[0] + px_ * math.cos(a_) - py_ * math.sin(a_), hp[1] + px_ * math.sin(a_) + py_ * math.cos(a_))

    def lip(px_, py_):                                                                   # a point fixed to the skull (the upper lip line and its teeth)
        return L(*rot_(px_, py_, base))

    def jaw(px_, py_):                                                                   # a point fixed to the lower jaw (it turns about the hinge)
        return L(*rot_(px_, py_, ang))
    wedge = [hinge, lip(7.0, 0.0), jaw(7.0, 0.0)]
    if gape > 0.08:                                                                      # the inside of the mouth: dark wine, the acid lit at the back of it (clipped to the mouth)
        XB.poly(c, [hinge, lip(7.0, 0.0), jaw(7.0, 0.0), jaw(2.0, 0.6)], lambda x, y: MOUTH)
        bk = ((hinge[0] + lip(4.6, 0.0)[0] + jaw(4.6, 0.0)[0]) / 3.0, (hinge[1] + lip(4.6, 0.0)[1] + jaw(4.6, 0.0)[1]) / 3.0)
        blob(c, bk[0], bk[1], 2.0 + 2.6 * min(1.0, fill) * gape, 1.6 + 2.0 * min(1.0, fill) * gape, one(ACID['m']), wet=False, keep=lambda x, y: in_poly(wedge, x, y))
        add_glow(bk[0], bk[1], 7.0, 0.8 * min(1.0, fill) * gape)
    chin = jaw(7.0, 1.6)
    P.limb(c, hinge, chin, 3.4 * hs, body)                                               # the lower jaw: a bar of muscle
    blob(c, chin[0], chin[1], 1.9 * hs, 1.6 * hs, body, wet=False)                       # a human chin
    P.limb(c, L(-1.2, 1.0), L(-2.8, 4.2 + 0.8 * gape), 1.1, one(GUM))                    # the torn cheek: strips hang from the corner
    P.limb(c, L(-0.8, 1.6), L(-1.8, 5.8 + 1.8 * gape), 0.8, one(WOUND['d']))
    sk = L(-0.2, -0.8)                                                                   # the cranium: a long bald dome
    blob(c, sk[0], sk[1], 5.6 * hs, 4.8 * hs, body)
    fc = L(3.3, 0.9)
    blob(c, fc[0], fc[1], 3.0 * hs, 2.6 * hs, body, wet=False)                           # the flat of the face
    ck = L(1.3, 1.3)
    blob(c, ck[0], ck[1], 2.2 * hs, 1.5 * hs, body, wet=False)                           # the cheek, pushed up under the eye
    P.limb(c, L(0.2, 0.2), L(3.0, 0.1), 0.6, one(body['l']))                             # the crease of the squint: a light line under the eye
    e = L(2.3, -0.5)                                                                     # the eye: a sunken socket, a slit of pale light with a black pinprick in it, a brow slanting down over it
    blob(c, e[0] + 0.2, e[1] + 0.2, 2.5, 1.5, one(INK), wet=False)
    for q in range(3):
        C.dot(c, e[0] - 1.0 + 0.95 * q, e[1] - 0.1 + (0.0 if q == 1 else 0.3), EYE_A, 2)
    C.dot(c, e[0] + 0.9, e[1] + 0.1, INK, 1)
    P.limb(c, L(-0.4, -2.6), L(4.6, -1.0), 1.0 * hs, one(far['dd']))
    P.limb(c, L(0.4, -2.0), L(4.0, -0.3), 0.5, one(far['d']))
    if weep:                                                                             # two holes the acid has eaten through the cheek and temple: a dark rim, a wet red lip, and the light behind
        for hx_, hy_, hr_ in ((0.7, 0.55, 0.95), (-1.0, 0.1, 0.65)):
            hp_ = L(hx_, hy_)
            blob(c, hp_[0], hp_[1], hr_ + 0.5, hr_ + 0.4, one(WOUND['d']), wet=False)
            blob(c, hp_[0], hp_[1] + 0.1, hr_, hr_ * 0.9, one(MOUTH), wet=False)
            C.dot(c, hp_[0] - 0.3, hp_[1] - 0.2, ACID['m'] if fill > 0.45 else ACIDDIM['m'], 1)
            add_glow(hp_[0], hp_[1], 4.0, 0.06 + 0.85 * fill * fill)
    nz = L(5.5, 0.3)                                                                     # a small flat nose: a bump and a dark nostril
    blob(c, nz[0], nz[1], 1.4 * hs, 1.1 * hs, body, wet=False)
    C.dot(c, nz[0] + 0.5, nz[1] + 0.6, INK, 1)
    for t_ in (0, 1):
        P.limb(c, L(1.0 + 1.2 * t_, -3.9 - 0.3 * t_), L(3.4 + 0.8 * t_, -3.3 + 0.2 * t_), 0.6, one(WOUND['d']))   # a vein or two across the dome
    P.limb(c, lip(7.0, -1.0), hinge, 1.0, one(GUM))                                      # the upper lip line, back to the hinge
    for i in range(7):                                                                   # upper teeth hang from it; lower teeth stand on the jaw (they move with it)
        tx, ty = lip(6.3 - i * 1.0, -0.2)
        C.dot(c, tx, ty, TOOTH if i % 2 == 0 else TOOTH_D, 2)
    for i in range(7):
        tx, ty = jaw(6.0 - i * 1.0, 0.7)
        C.dot(c, tx, ty, TOOTH if i % 2 == 1 else TOOTH_D, 2)
    if weep:                                                                             # the tear: a bright track of acid from the eye down across the grin, a bead at the end of it (longer as it fills)
        p0 = L(3.4, 0.3)
        tl_ = 4.4 + 3.2 * fill + 1.6 * wind
        for q in range(int(tl_ * C.K)):
            xx_ = p0[0] + 0.12 * math.sin(q * 0.55)
            c.raw(int(xx_ * C.K), int((p0[1] + q / C.K * 0.95) * C.K * 0.0 + (p0[1] * C.K + q * 0.95)), ACID['l'] if q % 4 == 1 else ACID['m'])
        C.dot(c, p0[0] + 0.1, p0[1] + tl_ * 0.95, ACID['ll'], 2)
        add_glow(p0[0], p0[1] + 2.0, 4.5, 0.05 + 0.7 * fill * fill)
    if gape > 0.5:                                                                       # drool: two strings of acid from the lower teeth
        for q, ux_ in enumerate((2.6, 5.0)):
            p0 = jaw(ux_, 1.0)
            n_ = int((2.0 + 2.2 * gape + q) * C.K)
            for j in range(n_):
                c.raw(int(p0[0] * C.K), int(p0[1] * C.K) + j, ACID['m'] if j < n_ - 1 else ACID['ll'])
    return ((lip(7.2, 0.0)[0] + jaw(7.2, 0.0)[0]) * 0.5, (lip(7.2, 0.0)[1] + jaw(7.2, 0.0)[1]) * 0.5)      # the mouth: where the spit leaves


def grin(c, ph, pulse, walking, fr):
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    gy = ground()
    body, far = GRN, GRN_FAR
    hx = 27.0 - 2.5 * wind + 3.0 * strike
    hy = gy - 14.5 + bob + 1.8 * wind - 0.8 * strike
    sx = hx + 10.5 - 4.6 * wind + 5.4 * strike + (0.5 * sw if not walking and a is None else 0.0)
    sy = hy - 13.6 - 5.2 * wind + 3.6 * strike
    th = k1(a, wind, strike, 0.16 + 0.05 * sw * (0.0 if walking else 1.0), -0.80, 0.34)
    Hh = add((sx, sy), key3(a, wind, strike, (9.0, 2.0), (4.2, -5.6), (13.4, 3.6)))
    gape = 0.06 + (0.04 * math.sin(4 * math.pi * t) if a is None else 0.0)
    if a is not None:
        gape = 0.18 + 0.82 * wind if a < 0 else 1.0 - 0.10 * strike
    def leg(far_):
        tone = GRN_FAR if far_ else GRN
        f = C.step(ph + (0.5 if far_ else 0.0) + 0.25, hx + 7.5 + (2.8 if far_ else 0.0), 5.5 if walking else 0.0, 3.0)
        f = (f[0], f[1] + (gy - C.G))
        hip = (hx + (1.8 if far_ else -0.6), hy + 1.0)
        ank = (f[0] - 2.2, f[1] - 2.3)
        kn = XC.two_bone(hip, ank, 9.2, 9.6, True)
        P.limb2(c, hip, kn, ank, 5.4, 3.0, tone, near=not far_)
        blob(c, kn[0], kn[1], 2.0, 1.9, tone, wet=False)
        P.limb(c, ank, (f[0] + 5.0, f[1] - 0.9), 2.2, tone, near=not far_)
        for q in range(3):
            C.dot(c, f[0] + 4.4 + 0.95 * q, f[1] - 0.9 + 0.1 * q, CLAW, 1)

    def arm(far_):
        tone = GRN_FAR if far_ else GRN
        S0 = (sx + (-2.2 if far_ else 0.2), sy + 2.4)
        if a is None:
            hnd = C.step(ph + (0.0 if far_ else 0.5) + 0.25, sx + 9.5 + (-4.5 if far_ else 0.0), 6.5 if walking else 0.0, 4.2)
            hnd = (hnd[0], hnd[1] + (gy - C.G) - 1.3)
        else:
            rest = (sx + 9.5 + (-4.5 if far_ else 0.0), gy - 2.6)
            wk = (sx + (3.2 if far_ else 4.4), sy + 17.5 - (1.5 if far_ else 0.0))
            st = (sx + 3.4 + (-4.0 if far_ else 0.0), gy - 2.6)
            hnd = (lerp(rest[0], wk[0], wind) if a < 0 else lerp(rest[0], st[0], strike), lerp(rest[1], wk[1], wind) if a < 0 else lerp(rest[1], st[1], strike))
        E = XC.two_bone(S0, hnd, 14.8, 15.0, False)
        P.limb2(c, S0, E, hnd, 4.6, 2.6, tone, near=not far_)
        blob(c, E[0], E[1], 2.1, 2.0, tone, wet=False)
        d = (0.55, 0.83) if (a is None and not walking) or (a is not None and a >= 0) or hnd[1] > gy - 6.0 else (0.25, 0.97)
        hand(c, hnd, d, tone, not far_, claws=4, size=0.95, ln=5.4, spread=0.85)

    leg(True)
    arm(True)
    # the trunk: hips, a long gaunt waist, a barrel of ribs, and a hump over the shoulders the head hangs under
    P.limb(c, (hx, hy), (sx, sy + 2.0), 7.8, body)
    blob(c, hx, hy, 4.6, 4.2, body, wet=False)
    blob(c, sx - 5.6, sy - 1.6, 6.0, 5.2, body, wet=False)
    blob(c, sx - 0.4, sy + 4.2, 6.2 + 0.4 * pulse, 7.2, body)
    for yy in (sy - 3.4, sy - 0.6, sy + 2.2, sy + 5.0, sy + 7.8, sy + 10.6):          # the spine, knob by knob, standing out of the back
        ex = XB.edge_x(c, yy)
        if ex is not None:
            blob(c, ex + 0.8, yy, 1.35, 1.2, XB.BONE2 if hasattr(XB, 'BONE2') else GRN['ll'], wet=False)
    for q, (ry, ln2) in enumerate(((sy + 1.6, 5.4), (sy + 4.2, 5.8), (sy + 6.8, 5.4))):   # ribs under the skin: a dark line with a lit one under it
        x1, x0 = sx + 2.4 - 0.4 * q, sx - 3.6
        P.limb(c, (x1, ry), (x0, ry + 2.0), 0.7, one(GRN['dd']))
        P.limb(c, (x1 - 0.3, ry + 0.9), (x0 + 0.3, ry + 2.9), 0.5, one(GRN['l']))
    gash(c, sx - 6.6, sy + 4.4, 6.0, 0.55)                                               # three long cuts: across the flank...
    gash(c, sx - 6.0, sy + 8.2, 5.0, 0.5)
    gash(c, hx + 1.0, hy + 2.0, 5.0, -0.35)                                              # ...and the haunch
    # no organ: the acid is working through the skin all over, and shows in cracks - a few across the hump and shoulder, a few down the flank - hotter and wider as it fills
    keep_ = body_keep(c)
    Hg = (sx - 5.2, sy - 1.0)
    crack = ACID['m'] if fill > 0.5 else ACIDDIM['m']
    for pts_ in (((-3.6, -3.6), (-2.2, -1.8), (-0.4, -0.6), (1.8, -0.2), (3.6, 1.4)),
                 ((-2.0, 3.8), (-0.8, 2.0), (0.6, 1.0), (2.4, 2.4)),
                 ((1.0, -4.4), (0.4, -2.6), (1.6, -0.9)),
                 ((-4.6, 0.6), (-3.0, 1.6), (-2.4, 3.6), (-3.4, 5.4))):
        for (x0_, y0_), (x1_, y1_) in zip(pts_[:-1], pts_[1:]):
            for q_ in range(6):
                u_ = q_ / 5.0
                blob(c, Hg[0] + lerp(x0_, x1_, u_), Hg[1] + lerp(y0_, y1_, u_), 0.62, 0.62, one(crack), wet=False, keep=keep_)
            if fill > 0.75:
                blob(c, Hg[0] + x0_, Hg[1] + y0_, 0.4, 0.4, one(ACID['ll']), wet=False, keep=keep_)
    add_glow(Hg[0], Hg[1], 9.0, 0.20 + 0.60 * fill)
    for fx, fy in ((sx - 1.0, sy + 6.0), (hx + 3.0, hy - 5.0)):                           # and down the flank: two short ones
        for q_ in range(5):
            blob(c, fx + 0.5 * q_, fy + 1.0 * q_ + 0.4 * math.sin(q_ * 1.7), 0.6, 0.6, one(crack), wet=False, keep=keep_)
        add_glow(fx + 1.0, fy + 2.0, 5.0, 0.2 + 0.5 * fill)
    leg(False)
    # the neck is thick and short (a person's, with the cords standing); the glow climbs it in the wind-up
    P.limb(c, (sx + 1.2, sy + 0.2), loc(Hh, th, (-2.4, 2.0)), 7.0, body)
    M = grin_head(c, Hh, th, gape, wind, strike, fill, pulse)
    arm(False)
    # the second pair: small hands clasped in front of the belly, wringing (a villain's fidget); thrown open when it rears up; flung wide at the strike
    for far_ in (True, False):
        tone = GRN_FAR if far_ else GRN
        S2 = (sx + 2.2 + (-1.8 if far_ else 0.0), sy + 7.4)
        fid = 0.55 * math.sin(2 * math.pi * (t * 2.0 if a is None else 0.0) + (0.0 if far_ else 1.9))
        rest = (sx + 9.8 + (-0.9 if far_ else 0.8), sy + 10.4 + (-0.5 if far_ else 0.6) + fid)
        wide = (sx + 5.4 + (0.0 if far_ else 7.0), sy + 6.4 - (0.0 if far_ else 1.6))
        fling = (sx + 14.2 + (0.0 if far_ else -1.4), sy + 12.0 + (1.0 if far_ else -3.8))
        h2 = rest if a is None else ((lerp(rest[0], wide[0], wind), lerp(rest[1], wide[1], wind)) if a < 0 else (lerp(rest[0], fling[0], strike), lerp(rest[1], fling[1], strike)))
        E2 = XC.two_bone(S2, h2, 7.0, 7.4, False)
        P.limb2(c, S2, E2, h2, 3.8, 2.4, tone, near=True)
        hand(c, h2, (0.45, 0.89), tone, True, claws=3, size=0.78, ln=3.6)
    XB.g3_spit(c, M, strike, t, reach=22.0, wind=wind)


# ============================================================================================================================================================== B: THE RIBJAW
def rot2(v, a_):
    ca, sa = math.cos(a_), math.sin(a_)
    return (v[0] * ca - v[1] * sa, v[0] * sa + v[1] * ca)


def maw(c, Hm, f, gape, fill, size=1.0):
    """A jaw set across the FRONT OF A CHEST.  The hinge `Hm` is at the back of the ribcage and `f` is the way the chest faces; the upper half of the chest turns up and the lower half turns down, and the teeth are
    RIBS - long curved bone, no two alike, that stand out of the edge of each half and lock together when it is shut.  Dark wine inside, the acid lit at the back of it.  Returns where the spit leaves."""
    aU, aL = -0.07 - 0.62 * gape, 0.07 + 0.55 * gape
    ln = 11.5 * size
    fu, fl = rot2(f, aU), rot2(f, aL)
    tipU = (Hm[0] + fu[0] * ln, Hm[1] + fu[1] * ln)
    tipL = (Hm[0] + fl[0] * ln, Hm[1] + fl[1] * ln)
    nu, nl = (fu[1], -fu[0]), (-fl[1], fl[0])                                            # each half's outward side
    wu, wl = 6.6 * size, 5.4 * size
    P.limb(c, (Hm[0] + nu[0] * wu * 0.5, Hm[1] + nu[1] * wu * 0.5), (tipU[0] + nu[0] * wu * 0.5, tipU[1] + nu[1] * wu * 0.5), wu, BKB)
    P.limb(c, (Hm[0] + nl[0] * wl * 0.5, Hm[1] + nl[1] * wl * 0.5), (tipL[0] + nl[0] * wl * 0.5, tipL[1] + nl[1] * wl * 0.5), wl, BKB)
    for tip_, nn_, ww_ in ((tipU, nu, wu), (tipL, nl, wl)):                              # round the front of each half
        blob(c, tip_[0] + nn_[0] * ww_ * 0.5, tip_[1] + nn_[1] * ww_ * 0.5, ww_ * 0.52, ww_ * 0.52, BKB, wet=False)
    wedge = [Hm, tipU, tipL]
    XB.poly(c, [(Hm[0] - f[0] * 0.8, Hm[1] - f[1] * 0.8), tipU, (tipL[0], tipL[1])], lambda x, y: MOUTH)
    P.limb(c, Hm, tipU, 0.7, one(WOUND['d']))                                            # a raw rim along both edges
    P.limb(c, Hm, tipL, 0.7, one(WOUND['d']))
    for tip_, nn_, k_ in ((tipU, nu, 1.0), (tipL, nl, 0.7)):                             # skin torn and hanging from the corners
        P.limb(c, (tip_[0] + nn_[0] * 1.6, tip_[1] + nn_[1] * 1.6), (tip_[0] + nn_[0] * 1.2 - 0.6, tip_[1] + nn_[1] * 1.2 + 3.4 * k_ + 1.5 * gape), 0.9, one(WOUND['d']))
    if gape > 0.06:
        bk = ((Hm[0] + tipU[0] + tipL[0]) / 3.0, (Hm[1] + tipU[1] + tipL[1]) / 3.0)
        fl_ = min(1.0, fill)
        blob(c, bk[0] - 0.8, bk[1], 1.8 + 3.0 * fl_ * gape, 1.5 + 2.2 * fl_ * gape, one(ACID['m']), wet=False, keep=lambda x, y: in_poly(wedge, x, y))
        add_glow(bk[0], bk[1], 11.0, 0.22 + 0.9 * fl_ * gape)
    upl = (3.0, 5.4, 2.4, 4.6, 3.4, 5.8, 2.6)                                            # the rib-teeth
    lwl = (4.4, 2.6, 5.2, 3.0, 4.8, 2.4)
    for i, tl_ in enumerate(upl):
        u_ = (0.14 + 0.115 * i) * ln
        b_ = (Hm[0] + fu[0] * u_, Hm[1] + fu[1] * u_)
        d_ = (-nu[0] * 0.92 + fu[0] * 0.42, -nu[1] * 0.92 + fu[1] * 0.42)
        tip = (b_[0] + d_[0] * tl_ * size, b_[1] + d_[1] * tl_ * size)
        P.limb(c, b_, tip, 1.0, one(TOOTH if i % 2 == 0 else TOOTH_D))
        C.dot(c, b_[0] - nu[0] * 0.5, b_[1] - nu[1] * 0.5, WOUND['d'], 1)
    for i, tl_ in enumerate(lwl):
        u_ = (0.20 + 0.125 * i) * ln
        b_ = (Hm[0] + fl[0] * u_, Hm[1] + fl[1] * u_)
        d_ = (-nl[0] * 0.92 + fl[0] * 0.42, -nl[1] * 0.92 + fl[1] * 0.42)
        tip = (b_[0] + d_[0] * tl_ * size, b_[1] + d_[1] * tl_ * size)
        P.limb(c, b_, tip, 1.0, one(TOOTH_D if i % 2 == 0 else TOOTH))
        C.dot(c, b_[0] - nl[0] * 0.5, b_[1] - nl[1] * 0.5, WOUND['d'], 1)
    return ((tipU[0] + tipL[0]) * 0.5 + f[0] * 1.2, (tipU[1] + tipL[1]) * 0.5 + f[1] * 1.2)


def ribjaw_head(c, H, th, look):
    """A PERSON's head with no mouth: a bald skull, an ear, a small nose, a human eye with a dark ring under it that is always on you, and where the mouth should be only smooth skin - a few lank hairs hanging
    from the back of it.  (The mouth is in its chest.)  `look` slides the pupil (0 = ahead, 1 = down at the target)."""
    L = lambda x, y: loc(H, th, (x, y))
    sk = L(-0.8, -0.8)
    blob(c, sk[0], sk[1], 4.6, 4.2, BKH)
    fc = L(2.2, 1.4)
    blob(c, fc[0], fc[1], 2.7, 3.3, BKH, wet=False)
    ch = L(2.5, 4.0)
    blob(c, ch[0], ch[1], 1.6, 1.4, BKH, wet=False)                                      # a human chin
    ear = L(-1.8, 1.0)
    blob(c, ear[0], ear[1], 1.0, 1.6, BKH, wet=False)
    C.dot(c, ear[0] + 0.1, ear[1] + 0.2, BKH['dd'], 1)
    nz = L(5.0, 1.0)
    blob(c, nz[0], nz[1], 1.25, 1.2, BKH, wet=False)
    C.dot(c, nz[0] + 0.5, nz[1] + 0.5, INK, 1)
    for q in range(4):                                                                   # lank hair, a few strands down the back of the skull
        P.limb(c, L(-3.6 + 0.5 * q, -2.6 + 0.9 * q), L(-5.0 + 0.3 * q, 2.4 + 1.4 * q), 0.45, one(INK))
    e = L(2.4, -0.1)
    blob(c, e[0], e[1] + 0.9, 2.2, 1.0, one((74, 62, 96, 255)), wet=False)               # the dark ring under it: no sleep
    blob(c, e[0], e[1], 2.2, 1.9, one(BKH['dd']), wet=False)                             # the socket
    blob(c, e[0], e[1], 1.75, 1.5, one((226, 232, 214, 255)), wet=False)                 # the eye
    for q, an in enumerate((0.7, 2.3, 4.2)):                                             # red veins in from the rim
        P.limb(c, (e[0] + 1.5 * math.cos(an), e[1] + 1.3 * math.sin(an)), (e[0] + 0.9 * math.cos(an), e[1] + 0.8 * math.sin(an)), 0.3, one(WOUND['m']))
    pu = (e[0] + 0.7 + 0.2 * look, e[1] + 0.15 + 0.4 * look)
    blob(c, pu[0], pu[1], 0.8, 0.8, one(INK), wet=False)
    C.dot(c, pu[0] - 0.3, pu[1] - 0.35, (240, 244, 255, 255), 1)
    P.limb(c, L(0.4, -2.5), L(4.4, -1.8), 0.7, one(BKH['dd']))                           # a flat brow


def ribjaw(c, ph, pulse, walking, fr):
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    gy = ground()
    body, far = BKB, BKB_FAR
    gape = 0.20 + (0.03 * math.sin(4 * math.pi * t) if a is None else 0.0)
    if a is not None:
        gape = 0.20 + 0.80 * wind if a < 0 else 1.0 - 0.10 * strike
    lean = k1(a, wind, strike, 0.20 + 0.03 * sw * (0.0 if walking else 1.0), -0.20, 0.52)
    hx, hy = 31.0 - 1.5 * wind + 3.0 * strike, gy - 22.0 + bob + 1.0 * wind + 1.5 * strike
    uu = (math.sin(lean), -math.cos(lean))                                               # up the trunk
    ff = (math.cos(lean), math.sin(lean))                                                # the way the chest faces
    Cc = (hx + uu[0] * 13.0, hy + uu[1] * 13.0)
    Hm = (Cc[0] - ff[0] * 3.6 + uu[0] * 0.5, Cc[1] - ff[1] * 3.6 + uu[1] * 0.5)

    def leg(far_):
        tone = far if far_ else body
        f = C.step(ph + (0.5 if far_ else 0.0) + 0.25, hx + 2.0 + (2.5 if far_ else 0.0), 6.5 if walking else 0.0, 3.2)
        f = (f[0], f[1] + (gy - C.G))
        hip = (hx + (1.2 if far_ else -0.6), hy + 1.2)
        ank = (f[0] - 1.8, f[1] - 2.4)
        kn = XC.two_bone(hip, ank, 11.6, 12.0, True)
        P.limb2(c, hip, kn, ank, 6.0, 3.0, tone, near=not far_)
        blob(c, kn[0], kn[1], 1.9, 1.8, tone, wet=False)
        P.limb(c, ank, (f[0] + 5.8, f[1] - 0.9), 2.0, tone, near=not far_)
        for q in range(3):
            C.dot(c, f[0] + 5.2 + 0.9 * q, f[1] - 0.9 + 0.1 * q, CLAW, 1)

    def arm(far_):
        tone = far if far_ else body
        S0 = (Cc[0] - ff[0] * 4.4 + uu[0] * 5.4 + (-1.4 if far_ else 0.2), Cc[1] - ff[1] * 4.4 + uu[1] * 5.4 + 1.0)
        rest = (S0[0] + 3.0 + (-2.0 if far_ else 1.0) + (1.6 * math.sin(2 * math.pi * t + (0.0 if far_ else 1.5)) if a is None and not walking else 0.0), gy - 7.5)
        if walking:
            hnd = C.step(ph + (0.0 if far_ else 0.5) + 0.25, S0[0] + 2.0 + (-2.0 if far_ else 1.0), 7.0, 4.0)
            hnd = (hnd[0], hnd[1] + (gy - C.G) - 9.0)
        elif a is None:
            hnd = rest
        else:
            wide = (S0[0] + 14.0 + (-4.0 if far_ else 0.0), S0[1] + 2.0 - (0.0 if far_ else 3.0))
            fling = (S0[0] + 14.0 + (-3.0 if far_ else 4.0), S0[1] + 17.0 + (0.0 if far_ else -2.0))
            hnd = (lerp(rest[0], wide[0], wind), lerp(rest[1], wide[1], wind)) if a < 0 else (lerp(rest[0], fling[0], strike), lerp(rest[1], fling[1], strike))
        E = XC.two_bone(S0, hnd, 13.0, 13.4, False)
        P.limb2(c, S0, E, hnd, 4.4, 2.4, tone, near=not far_)
        blob(c, E[0], E[1], 1.9, 1.8, tone, wet=False)
        d_ = (0.2, 0.98) if (a is None or a >= 0) else (0.75, 0.66)
        hand(c, hnd, d_, tone, not far_, claws=4, size=0.9, spread=0.85, ln=5.2)

    leg(True)
    arm(True)
    # the trunk: a pelvis, a starved waist, and behind the hinge the deep back of the chest; then the jaws across its front
    blob(c, hx, hy, 4.4, 4.0, body, wet=False)
    P.limb(c, (hx, hy), (Cc[0] - ff[0] * 3.0, Cc[1] - ff[1] * 3.0 + 3.0), 4.8, body)
    blob(c, Cc[0] - ff[0] * 4.2, Cc[1] - ff[1] * 4.2, 7.4, 10.0, body)
    for q in range(6):                                                                   # the spine, knob by knob, down the back
        yy = Cc[1] - 7.0 + 3.4 * q
        ex = XB.edge_x(c, yy)
        if ex is not None:
            blob(c, ex + 0.5, yy, 0.9, 0.85, one(BKB['dd'] if q % 2 else TOOTH_D), wet=False)
    gash(c, Cc[0] - 8.5, Cc[1] - 3.0, 5.0, 0.7)
    keep_ = body_keep(c)
    rp_ = (Cc[0] - ff[0] * 8.0 - uu[0] * 4.5, Cc[1] - ff[1] * 8.0 - uu[1] * 4.5)                 # three ribs torn through the lower back, in raw meat
    blob(c, rp_[0], rp_[1] + 1.0, 2.4, 3.6, one(WOUND['dd']), wet=False, keep=keep_)
    for q in range(3):
        P.limb(c, (rp_[0] - 1.2 + 1.2 * q, rp_[1] - 3.4), (rp_[0] - 0.2 + 1.2 * q, rp_[1] + 4.0), 0.8, one(TOOTH if q % 2 == 0 else TOOTH_D))
    leg(False)
    M = maw(c, Hm, ff, gape, fill, 1.0)
    # the neck is thin and a little too long; the head hangs over the jaws and watches you
    nb = (Cc[0] - ff[0] * 3.0 + uu[0] * 8.4, Cc[1] - ff[1] * 3.0 + uu[1] * 8.4)
    Hh = (nb[0] + uu[0] * 5.0 + ff[0] * 2.6 + 0.3 * sw * (0.0 if walking or a is not None else 1.0), nb[1] + uu[1] * 5.0 + ff[1] * 2.6)
    th = k1(a, wind, strike, 0.10, -0.12, 0.55)
    P.limb(c, nb, loc(Hh, th, (-2.2, 2.4)), 3.6, body)
    ribjaw_head(c, Hh, th, 0.0 if a is None else (wind if a < 0 else 1.0))
    arm(False)
    XB.g3_spit(c, M, strike, t, reach=22.0, wind=wind)


# ================================================================================================================================================================ C: THE DRAGGER
def dragger(c, ph, pulse, walking, fr):
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    gy = ground()
    body, far = TAL, TAL_FAR
    ang = k1(a, wind, strike, 0.52, 1.10, 0.20)                                          # how steeply the trunk rises toward the front: it drags low, REARS on its arms, then slams down
    sx = 52.0 - 2.0 * wind + 3.0 * strike
    sy = gy - 19.5 + bob - 13.0 * wind + 2.0 * strike
    ca, sa = math.cos(ang), math.sin(ang)
    TL = 23.0
    Sp = (sx - TL * ca, min(gy - 5.5, sy + TL * sa))                                     # the torn end of it (it rests on the floor, never in it)
    ax, ay = Sp[0] - sx, Sp[1] - sy
    al = math.hypot(ax, ay) or 1.0
    ax, ay = ax / al, ay / al                                                            # along the trunk, toward the torn end
    pxn, pyn = -ay, ax                                                                   # across it
    Hh = add((sx, sy), key3(a, wind, strike, (10.0, -8.5), (7.0, -10.5), (14.0, -5.0)))
    th = k1(a, wind, strike, 0.26, -0.50, 0.42)
    gape = 0.40 + (0.05 * math.sin(4 * math.pi * t) if a is None else 0.0)               # it never shuts its mouth
    if a is not None:
        gape = 0.40 + 0.60 * wind if a < 0 else 1.0 - 0.10 * strike

    def arm(far_):
        tone = far if far_ else body
        S0 = (sx - 1.0 + (-2.6 if far_ else 0.0), sy + 1.5)
        rest = (sx + (15.0 if far_ else 22.0), gy - 2.6)
        if walking:
            hnd = C.step(ph + (0.5 if far_ else 0.0) + 0.25, sx + (12.0 if far_ else 19.0), 9.5, 5.0)
            hnd = (hnd[0], hnd[1] + (gy - C.G) - 0.4)
        elif a is None:
            hnd = rest
        else:
            wide = (sx + (5.0 if far_ else 17.0), gy - 2.6)
            slam = (sx + (13.0 if far_ else 26.0), gy - 2.6)
            hnd = (lerp(rest[0], wide[0], wind), lerp(rest[1], wide[1], wind)) if a < 0 else (lerp(rest[0], slam[0], strike), lerp(rest[1], slam[1], strike))
        E = XC.two_bone(S0, hnd, 15.0, 16.0, False)
        P.limb2(c, S0, E, hnd, 7.0, 4.2, tone, near=not far_)
        blob(c, E[0], E[1], 3.2, 3.0, tone, wet=False)
        hand(c, hnd, (0.5, 0.86) if (walking or a is None) else ((0.2, 0.98) if a < 0 else (0.72, 0.70)), tone, not far_, claws=3, size=1.5, spread=1.2, ln=6.4)

    arm(True)
    # the trunk: a deep ribcage and a hump over the shoulders, then a starved waist narrowing to the torn end
    blob(c, sx - 5.0 * ca, sy + 2.0 - 3.0 * sa, 8.6, 9.0, body)
    P.limb2(c, (sx - 9.0 * ca, sy + 3.0 * ca + 4.0 * sa), (sx + ax * 12.0, sy + ay * 12.0 + 1.0), Sp, 8.0, 6.6, body)
    blob(c, sx - 4.0, sy - 6.0, 6.6, 5.0, body, wet=False)                               # the hump
    for q in range(6):                                                                   # the spine standing out of the back
        u = q / 5.0
        blob(c, lerp(sx - 7.0, Sp[0] + 1.5, u) + 0.9 * pxn * 0.0, lerp(sy - 9.4, Sp[1] - 3.2, u) - 0.4 * sa, 1.2 - 0.12 * q, 1.1 - 0.1 * q, one(TOOTH_D), wet=False)
    keep_ = body_keep(c)
    for q in range(4):                                                                   # ribs under the skin of the chest: a dark line with a lit one under it
        ry_ = sy - 1.0 + 3.4 * q
        P.limb(c, (sx - 1.0 - 0.5 * q, ry_), (sx - 9.0, ry_ + 3.0), 0.7, one(body['dd']))
        P.limb(c, (sx - 1.3 - 0.5 * q, ry_ + 0.9), (sx - 9.3, ry_ + 3.9), 0.5, one(body['l']))
    mx0, my0 = sx + ax * 14.5, sy + ay * 14.5
    blob(c, mx0 + 1.0, my0 + 0.5, 3.6, 4.6, one(WOUND['dd']), wet=False, keep=keep_)
    add_glow(mx0 + 1.0, my0 + 0.5, 13.0, 0.18 + 0.82 * fill)
    for q in range(3):                                                                   # and three ribs torn right through the waist: the acid shows between them
        mx_, my_ = sx + ax * 14.5 + 0.9 * q, sy + ay * 14.5 + 0.2 * q
        blob(c, mx_ + 0.2, my_ + 0.5, 1.6, 3.4, one(ACIDDIM['m'] if fill < 0.6 else ACID['m']), wet=False, keep=keep_)
        P.limb(c, (mx_ - 0.4, my_ - 3.8), (mx_ + 1.2, my_ + 3.4), 0.9, one(TOOTH if q % 2 == 0 else TOOTH_D))
    gash(c, sx - 8.0, sy - 3.0, 7.0, 0.5)
    gash(c, sx - 3.0, sy + 4.0, 6.0, 0.25)
    # the torn end: ragged raw meat (never a neat round cut), rib-ends out of it, strips of skin hanging, the acid lit inside; the spine trails from it and lies along the floor
    jit = (0.6, 1.6, 0.4, 1.9, 0.8, 1.4, 0.3)
    for q, o in enumerate((-3.3, -2.2, -1.1, 0.0, 1.1, 2.2, 3.3)):
        bp = (Sp[0] + pxn * o + ax * (0.4 + jit[q]), Sp[1] + pyn * o + ay * (0.4 + jit[q]))
        blob(c, bp[0], bp[1], 1.9 + 0.3 * (q % 2), 1.7, one(WOUND['d'] if q % 2 else WOUND['dd']), wet=False)
    for q, o in enumerate((-2.6, -0.8, 1.2, 2.8)):
        b_ = (Sp[0] + pxn * o + ax * 1.0, Sp[1] + pyn * o + ay * 1.0)
        P.limb(c, b_, (b_[0] + ax * (2.8 + 0.7 * (q % 2)), b_[1] + ay * (2.8 + 0.7 * (q % 2)) + 0.4), 0.8, one(TOOTH if q % 2 == 0 else TOOTH_D))
    for o, ln_ in ((-1.8, 4.0), (0.6, 5.4), (2.4, 3.4)):                                 # strips of skin hanging
        b_ = (Sp[0] + pxn * o + ax * 1.6, Sp[1] + pyn * o + ay * 1.6)
        P.limb(c, b_, (b_[0] + ax * 1.0 - 0.3, min(gy - 1.0, b_[1] + ln_)), 0.9, one(body['d']))
    add_glow(Sp[0] + ax * 1.4, Sp[1] + ay * 1.4, 9.0, 0.10 + 0.40 * fill)
    px_, py_, dirn = Sp[0] + ax * 3.4, Sp[1] + ay * 3.4 + 0.6, math.atan2(ay, ax)
    prev = (px_, py_)
    for q in range(9):                                                                   # the spine: knuckles on a cord that bends to lie along the floor
        blob(c, px_, py_, 1.55 - 0.09 * q, 1.4 - 0.08 * q, one(TOOTH_D if q % 2 == 0 else TOOTH), wet=False)
        dirn += (math.pi - dirn) * 0.30 if dirn < math.pi else 0.0
        nx_, ny_ = px_ + math.cos(dirn) * 2.8, min(gy - 1.1, py_ + math.sin(dirn) * 2.8)
        P.limb(c, (px_, py_), (nx_, ny_), 0.6, one(body['dd']))
        prev, px_, py_ = (px_, py_), nx_, ny_
    C.drip(c, Sp[0] + ax * 1.8 + 0.6, min(gy - 3.0, Sp[1] + ay * 1.8 + 3.8), t + 0.2, ACID['m'], ACID['l'], length=3.0)
    # the neck and the head: carried high and forward, between the arms, the mouth never shut
    P.limb(c, (sx + 1.0, sy - 3.0), loc(Hh, th, (-2.2, 1.6)), 7.0, body)
    M = grin_head(c, Hh, th, gape, wind, strike, fill, pulse, tone=TAL, tone_far=TAL_FAR, weep=False, slope=-7.0)
    arm(False)
    XB.g3_spit(c, M, strike, t, reach=24.0, wind=wind)


# ================================================================================================================================================================ the harness
def render_d(fn, key, k, atk=None, walking=False, ph=0.0, fr=1, wd=84, ht=None):
    C.CANVAS_W[key], C.CANVAS_H[key] = wd, ht
    del GLOWS[:]
    im = X.render(fn, key, k, atk, walking, ph, fr, wd)
    post_glow(im, k)
    return im


SPIT4 = [('SPITTER A  THE WEEPER', grin, 'grin', 1.7, 84, None), ('SPITTER B  THE RIBJAW', ribjaw, 'back', 1.7, 84, 62), ('SPITTER C  THE DRAGGER', dragger, 'dragger', 1.7, 108, 62)]


def poses(fn, key, k, wd, ht):
    return [render_d(fn, key, k, atk, walking, ph, fr, wd, ht) for (_, atk, walking, ph, fr) in X.POSES]


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp'
    which = sys.argv[2:] or [s[2] for s in SPIT4]
    from PIL import Image
    for name, fn, key, k, wd, ht in SPIT4:
        if key not in which:
            continue
        cells = poses(fn, key, k, wd, ht)
        w = sum(c.width for c in cells) + 8 * (len(cells) + 1)
        im = Image.new('RGBA', (w, max(c.height for c in cells) + 16), (88, 80, 78, 255))
        x = 8
        for c in cells:
            im.alpha_composite(c, (x, 8))
            x += c.width + 8
        z = int(sys.argv[0] and 3)
        im = im.resize((im.width * z, im.height * z), Image.NEAREST)
        im.convert('RGB').save(os.path.join(out, 'prev_%s.png' % key))
        print('ok', key, im.size)

#!/usr/bin/env python3
"""Concept art, part 6 (owner 2026-12-05): THE SPITTER, round five - a plant.

The owner, of the four spitters of round four (the Weeper, the Ribjaw, the Dragger) and of the cord creatures: "As for the spitter, I actually am starting to hate that it has a face.  Don't give it a face.
We need two versions of the spitter.  A larger more boss like one that can be gotten past and must be dealt with.  The spitter should be plant like we discussed long ago about making the building look more
decayed and covered in vines as the play continues.  The spitter should connect to that theme.  The larger one should be like a larger plant bulb creature that is rooted into the ground that fires out in a quick
burst upwards using the same physics as our bottles and cans.  The smaller one, our moving spitter, is the same design but is perched on smaller spider like legs and it is turned around more so it can fire horizontally."

So: no face, no eyes, no mouth, no head - a plant.  Two sizes of ONE design (two designs are offered):

    BIG    ROOTED, a boss-sized obstacle: a bulb sitting in a mat of its own roots that have lifted and cracked the floor, vines climbing from it.  It never walks.  The burst: it swells, gathers, and
           throws a fan of acid globs UP and out, each lobbed on the thrown-can physics (`scripts/thrown_can.gd`) so they come down around the player.
    SMALL  the SAME bulb on thin woody legs (a spider's walk), the crown turned forward so it throws ONE glob level, along the corridor, like the spitter's shot now (`scripts/spit_projectile.gd`); the roots
           it has pulled out of the floor trail behind it.

    A THE BULB   an aubergine-purple teardrop bulb with fine meridian ribs and a few papery husks peeling at the neck, that opens at the top into a flower: a crown of long leathery petals, green outside,
                 lit lime inside, round a cup of glowing acid.  Long roots, a few vines.
    B THE POD    a garlic-like HUSK bulb: ivory papery skin streaked with wine, splitting, with peeling flaps; its top is a CLOSED BUD of dry olive sheaths that clenches and then splits wide open, lime inside
                 (a tulip going off).  Bark roots, a collar of broad leaves, vines.

Drawn under CLAUDE.md "Consistency and logic" 10 (nothing a player could read as genitals) - the rules this file keeps, each checked at 1x on every pose:
    * the bulb is ROUNDED and WIDER than the crown it carries; there is no neck, no shaft and no stalk, only a bulb in a bowl of petals or leaves
    * the opening is a wide, glowing BOWL ringed by many uneven petals (A), or a bud of seven overlapping sheaths that is a dome WIDER than it is tall when shut and a wide flung-open flower when it fires (B) -
      never a single tube, a cap on a stem, or a vertical slit with lips
    * no fluid is ever drawn LEAVING a tip: the glob forms inside the bowl and is thrown as a separate ball with its own droplets, lobbed in an arc; several at once on the big one
    * nothing hangs between the legs of the small one: the roots trail from the BACK of the bulb, the legs are thin and apart, the underside is clean
    * nothing pink; no pair of round dark marks anywhere on the bulb or the crown (those are eyes)
Under "Context": a reaction, no cause, nothing made by anyone - a plant that has grown through a floor.  The leaf / vine greens are the building's own overgrowth palette (`tools/art/growth.py` GREENS), so a
vine on the sprite and a vine on the wall are the same vine.

A PREVIEW ONLY: nothing here is wired into creatures.py, KINDS, SCALE or the enemy scenes (precedent: enemy_concepts_e.py).  Same pipeline (the people's cel, the HD grade, the plum outline, the rim);
the acid's light is the preview post-pass of this file (`lamp`), in the game it would be a small lamp like the Seam's.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import creatures as C
import creatures_hd as HD
import people as P
import enemy_concepts as X
import enemy_concepts_b as XB
import enemy_concepts_c as XC
import enemy_concepts_d as D
import enemy_concepts_e as E
from creatures import blob, pal

lerp = D.lerp
key3 = X.key3
bez3 = X.bez3
add = X.add
pal2 = E.pal2
strand = E.strand

# ============================================================================================================================================================ palettes
# the building's own greens (growth.py GREENS[0] / [3], WOOD) -> leaves and vines are the wall's vines
LEAF = pal2('3a6630', '23401f', '0c1a0e', '5a9040', '9fd060')                       # outside of a leaf: forest green, a lime edge
LEAF_MID = pal2('2c4e26', '1b3318', '09140a', '47763a', '7aa84c')
LEAF_FAR = pal2('1f3a22', '142818', '070e0a', '33582f', '5a8444')
LEAF_IN = pal2('86bc3a', '4c8826', '1c4416', 'b8de5c', 'e2f88e')                    # the inside of a petal, lit by the acid in the bowl
LEAF_IN_FAR = pal2('6c9a38', '3e6c26', '183a14', '9cc450', 'cce486')
STEM = pal2('3a5a2c', '23401f', '0c1a0e', '5a8a40', '8cc060')
WOOD = pal2('5a4630', '3e2f22', '1a120c', '7a6242', 'b09a68')                       # growth.py WOOD: legs, bark
WOOD_FAR = pal2('3c2e22', '281e16', '100a08', '54442e', '8a7a52')
ROOT = pal2('5e4238', '3a2528', '170e14', '8f6a58', 'c8a07c')
ROOT_FAR = pal2('3c2a2a', '261a1e', '0c070c', '5e463e', '9a7a62')
DEAD = pal2('75612f', '4a3c22', '1e1810', '9c8640', 'c2ad5e')                          # growth.py DRY: a leaf that has died on the vine
THORN = pal2('a89878', '6a5c44', '2a2218', 'd8cca8', 'f6eed4')                        # a thorn: pale horn, dark at the root
HUSK = pal2('b8a070', '8a7448', '3e3420', 'dcc896', 'f4e8c0')                        # papery tan: the husks
SOIL = pal2('4a3a34', '2e2220', '140e10', '6e5a4c', '9a8470')
SLAB = pal2('766e64', '524c44', '221e1c', '9c9484', 'ccc4b0')                        # a lifted floor tile (a placeholder for the corridor's floor)
ACID = pal2('b4f040', '62ac20', '2c6410', 'eaffa8', 'ffffe0')
ACID_DIM = pal2('62ac20', '3e8418', '1c5010', '9ed838', 'd0f070')
# A: the bulb
BULB_A = pal2('46204f', '2c1236', '0e0614', '7a4a92', 'd8a8e8')                      # aubergine / plum gone near black, a wet lilac light
BULB_A2 = pal2('44203c', '2a122c', '0e0610', '74486c', 'c898c0')                     # the same skin gone redder and darker, in loose marbling
BARK = pal2('6a5a48', '453a2e', '1c1612', '98866a', 'c8b690')                         # bark: the pod's roots
HUSK_D = pal2('8a7448', '5e4e30', '2a2012', 'b49c68', 'dcc890')                      # a flap of husk peeling off: darker than the skin it lifts from, so it shows
HUSK_A = pal2('5a3a52', '3a2238', '160c14', '86607e', 'b898b2')                      # the husk of the ARMED bulb: stained plum
BULB_B = pal2('a89c78', '786c4c', '30281c', 'd0c49c', 'f0e6c4')                      # ivory parchment, a little sick: the husk bulb's skin
WINE_B = pal2('6a3a52', '44223a', '1c0e18', '946282', 'c898b4')                      # streaks of wine under the husk (a purple-striped garlic)
SHEATH_B = pal2('5e4c30', '3c301e', '181008', '8a7240', 'bca466')                     # the bud's sepals: dry, brown-olive sheaths that split to show lime inside
SHEATH_B_MID = pal2('463a24', '2c2416', '100a06', '6a5830', '948050')
SHEATH_B_FAR = pal2('30281a', '1e180e', '0a0704', '4a3c22', '706030')
# B: the pod

# the grade tables for the plants ('bulb', 'bulbw', 'pod', 'podw': shadows go to a cold teal-violet, lights to a warm lime, the rim is a pale lime) live in creatures_hd.py since round 51d, where the game's
# strips are graded from them too (one table, whoever draws the plant)

LIGHT3 = np.array([0.50, -0.78, 0.62])
LIGHT3 = LIGHT3 / np.linalg.norm(LIGHT3)
ACID_TINT = (176, 255, 96)


# ============================================================================================================================================================ the bulb: a shaded body of revolution
def profile(ctrl):
    """A smooth profile from control points [(s, r)] (s from -1 at the base to +1 at the crown, r in design px): -> (S, R) tables for np.interp."""
    pts = E.spline(list(ctrl), per=28)
    S = np.array([p[0] for p in pts])
    R = np.array([p[1] for p in pts])
    o = np.argsort(S, kind='stable')
    return S[o], R[o]


def mix_pal(p0, p1, t):
    """A palette `t` (0..1) of the way from `p0` to `p1`, band by band: the colour change of the armed bulb, where a whole palette has to move at once."""
    t = max(0.0, min(1.0, t))
    return {k: tuple(int(round(a * (1.0 - t) + b * t)) for a, b in zip(p0[k], p1[k])) for k in p0}


def _noise(phi, s, seed, n=5):
    """A smooth, wrapping noise on the surface (longitude phi, axial s) in -1..1: a few random waves (whole numbers of them round the bulb, so it has no seam)."""
    rnd = random.Random(seed)
    tot = np.zeros_like(phi)
    for i in range(n):
        k = rnd.choice((1, 2, 3, 4))
        m = rnd.uniform(0.8, 3.2)
        a = rnd.uniform(0.5, 1.0)
        tot = tot + a * np.sin(k * phi + m * math.pi * s + rnd.uniform(0, 6.28))
    return np.clip(tot / (n * 0.55), -1.0, 1.0)


def body_frame(cx, cy, ang, tilt, half, prof, swell=1.0, squash=1.0, lean=0.0):
    """Where a body of revolution is: its axis A (base to crown), the two directions round it, the middle of its top face, its lip radius - everything a crown, a vine or a root needs to be put ON it."""
    ca, sa, ct, st = math.cos(ang), math.sin(ang), math.cos(tilt), math.sin(tilt)
    A = np.array([sa * ct, -ca * ct, st])
    P1 = np.array([ca, sa, 0.0])
    P2 = np.cross(A, P1)
    h = half * squash
    rmax = float(prof[1].max()) * swell
    c3 = np.array([cx, cy, 0.0])
    top = c3 + A * h + P1 * (lean * rmax)
    return dict(c3=c3, A=A, P1=P1, P2=P2, h=h, rmax=rmax, lean=lean, swell=swell, S=prof[0], R=prof[1], top=(float(top[0]), float(top[1])), top3=top,
                lip=float(np.interp(1.0, prof[0], prof[1])) * swell)


def surf(fr, s, phi, k=1.0):
    """The 3D point on the body at axial position `s` (-1..1) and longitude `phi`, `k` x its radius (1 = on the skin)."""
    rho = float(np.interp(s, fr['S'], fr['R'])) * fr['swell'] * k
    shift = fr['lean'] * fr['rmax'] * ((s + 1.0) * 0.5) ** 2
    return fr['c3'] + fr['A'] * (s * fr['h']) + fr['P1'] * (rho * math.cos(phi) + shift) + fr['P2'] * (rho * math.sin(phi))


def lathe(c, cx, cy, ang, tilt, half, prof, tone, K, rib=(0, 0.0, 0.5, 0.0), swell=1.0, squash=1.0, patch=None, patch_at=0.45, seed=1, clip_y=None, wart=0.0, cap='cup', fill=0.5,
          lean=0.0, lump=0.0, veins=None, fiss=None, fiss_fill=0.5, marble=None, cap_dim=False, cap_t=0.0, fiss_dark=None, marble_n=6, vbias=0.0, flush=None):
    """Paint a BODY OF REVOLUTION into the cel: centre (cx, cy) design px, its axis `ang` radians from straight up (+ = leaning right) and `tilt` toward the viewer, `half` long each way, radius from `prof`
    (x `swell`), `rib` = (count, depth, groove width, phase) grooves along the meridians.  Each pixel is ray-marched to its surface and shaded against LIGHT3 into the palette's five bands; `patch` is a second
    palette laid where the surface noise is high; `wart` dots it; `cap` = 'cup' paints the top face as a glowing pool (brightness `fill`), 'lid' as a lid with radial ridges.  `lean` shifts the crown off the
    base (a body that is not a vase), `lump` roughens the radius, `veins` = (palette, seed, width) a network of dark raised veins, `fiss` = (seed, width) jagged fissures lit from inside with the acid (`fiss_fill`),
    `marble` = (palette, seed, level) a second skin colour in loose marbling.  Returns where the top face is."""
    S_t, R_t = prof
    h = half * squash
    rmax = float(R_t.max()) * swell
    ext = h + rmax + 2.0
    x0, x1 = max(0, int((cx - ext) * K)), min(P.CW, int((cx + ext) * K) + 1)
    y0, y1 = max(0, int((cy - ext) * K)), min(P.CH, int((cy + ext) * K) + 1)
    if x1 <= x0 or y1 <= y0:
        return None
    xs = (np.arange(x0, x1) + 0.5) / K - cx
    ys = (np.arange(y0, y1) + 0.5) / K - cy
    X_, Y_ = np.meshgrid(xs, ys)
    ca, sa, ct, st = math.cos(ang), math.sin(ang), math.cos(tilt), math.sin(tilt)
    A = np.array([sa * ct, -ca * ct, st])
    P1 = np.array([ca, sa, 0.0])
    P2 = np.cross(A, P1)
    nrib, drib, wrib, prib = rib
    lip = float(np.interp(1.0, S_t, R_t)) * swell

    def F(Xa, Ya, Za):
        u = Xa * A[0] + Ya * A[1] + Za * A[2]
        v = Xa * P1[0] + Ya * P1[1]
        w = Xa * P2[0] + Ya * P2[1] + Za * P2[2]
        s = u / h
        if lean:
            v = v - lean * rmax * ((s + 1.0) * 0.5) ** 2
        rho = np.hypot(v, w)
        phi = np.arctan2(w, v)
        r = np.interp(s, S_t, R_t) * swell
        if lump:
            r = r * (1.0 + lump * _noise(phi, s, seed + 5, 4))
        if nrib:
            g = np.exp(-(np.sin(nrib * phi / 2.0 + prib * math.pi) ** 2) / (2.0 * wrib * wrib))
            r = r * (1.0 - drib * g * (1.0 - 0.55 * np.abs(s) ** 3))
        return rho - r, s, phi, rho

    dz = 0.45
    zs = np.arange(ext, -ext, -dz)
    hit = np.full(X_.shape, np.nan)
    todo = np.ones(X_.shape, bool)
    prev_z = ext
    for z in zs:
        f, s, _, _ = F(X_, Y_, z)
        ins = todo & (f < 0) & (np.abs(s) <= 1.0)
        hit[ins] = z
        todo &= ~ins
        if not todo.any():
            break
    got = ~np.isnan(hit)
    if not got.any():
        return None
    ys_i, xs_i = np.nonzero(got)
    Xh, Yh = X_[got], Y_[got]
    zin = hit[got]
    zout = zin + dz
    for _ in range(6):                                                    # bisect between the last outside and the first inside sample
        zm = (zin + zout) * 0.5
        f, s, _, _ = F(Xh, Yh, zm)
        ins = (f < 0) & (np.abs(s) <= 1.0)
        zin = np.where(ins, zm, zin)
        zout = np.where(ins, zout, zm)
    Zh = zin
    f, s, phi, rho = F(Xh, Yh, Zh)
    eps = 0.12
    gx = F(Xh + eps, Yh, Zh)[0] - F(Xh - eps, Yh, Zh)[0]
    gy = F(Xh, Yh + eps, Zh)[0] - F(Xh, Yh - eps, Zh)[0]
    gz = F(Xh, Yh, Zh + eps)[0] - F(Xh, Yh, Zh - eps)[0]
    ln = np.sqrt(gx * gx + gy * gy + gz * gz) + 1e-9
    N = np.stack([gx / ln, gy / ln, gz / ln])
    top = s > 0.985
    bot = s < -0.985
    N[:, top] = A[:, None]
    N[:, bot] = -A[:, None]
    lam = N[0] * LIGHT3[0] + N[1] * LIGHT3[1] + N[2] * LIGHT3[2]
    v = lam.copy()
    v -= 0.30 * (1.0 - np.abs(N[2])) ** 2.2                                # the contour darkens a little
    if nrib:
        gr = np.exp(-(np.sin(nrib * phi / 2.0 + prib * math.pi) ** 2) / (2.0 * (wrib * 0.8) ** 2)) * (1.0 - 0.55 * np.abs(s) ** 3)
        v -= 0.55 * gr
        v += 0.12 * np.clip(np.cos(nrib * phi / 2.0 + prib * math.pi) ** 2 - 0.5, 0.0, 1.0)      # a ridge catches the light
    nz = _noise(phi, s, seed)
    use2 = np.zeros(v.shape, bool)
    if patch is not None:
        use2 = nz > patch_at
    if marble is not None:
        use2 = use2 | (_noise(phi, s, marble[1], marble_n) > marble[2])
    if wart:
        wn = _noise(phi * 3, s * 5, seed + 11, 3)
        v -= wart * np.clip((wn - 0.55) * 3.0, 0.0, 1.0)
    vein = np.zeros(v.shape, bool)
    if veins is not None:
        n1 = _noise(phi * 2.0, s * 2.0, veins[1], 6)
        n2 = _noise(phi * 3.0, s * 3.0, veins[1] + 7, 6)
        vein = (np.abs(n1) < veins[2]) | (np.abs(n2) < veins[2] * 0.8)
        v -= 0.30 * vein
    fis = np.zeros(v.shape, bool)
    fis_edge = np.zeros(v.shape, bool)
    if fiss is not None:
        f1 = _noise(phi * 2.0, s * 2.5, fiss[0], 6)
        core = (np.abs(f1 - 0.15) < fiss[1]) & (s < 0.72) & (s > -0.82)
        grid = np.zeros(X_.shape, bool)
        grid[ys_i[core], xs_i[core]] = True
        thick = grid.copy()                                                               # a crack one pixel wide breaks into dots: grow it a pixel, down and right
        thick[:-1, :] |= grid[1:, :]
        thick[:, :-1] |= grid[:, 1:]
        fis = thick[ys_i, xs_i] & got[ys_i, xs_i]
        fis_edge = fis & ~core
    v += 0.06 * nz + vbias
    key = np.where(v > 0.96, 4, np.where(v > 0.64, 3, np.where(v > 0.14, 2, np.where(v > -0.38, 1, 0))))
    names = ('dd', 'd', 'm', 'l', 'll')
    keyf, flv = None, None
    if flush is not None:                                                                 # `flush` = (palette, marbling palette, seed, level): a second skin that floods in over the first as the level falls
        vf = v - vbias                                                                    # (shaded as if the first skin's bias were not there: the second is a dark skin and was drawn without it)
        keyf = np.where(vf > 0.96, 4, np.where(vf > 0.64, 3, np.where(vf > 0.14, 2, np.where(vf > -0.38, 1, 0))))
        flv = _noise(phi, s, flush[2], 6) > flush[3]
    px_x = xs_i + x0
    px_y = ys_i + y0
    for i in range(len(px_x)):
        X0, Y0 = int(px_x[i]), int(px_y[i])
        if clip_y is not None and Y0 > clip_y:
            continue
        if top[i] and cap:
            col = _cap_pixel(cap, rho[i] / max(lip, 1e-6), phi[i], (fill * 0.35 if cap_dim else fill), v[i], cap_dim, cap_t)
        elif fis[i]:
            if fiss_dark is not None and fiss_fill <= 0.62:
                col = fiss_dark['d' if fis_edge[i] else 'dd']                                          # a split in the husk, dark inside, until it is charged
            elif fiss_fill < 0.30:
                col = ACID_DIM['dd' if fis_edge[i] else 'd']                                         # an ember in the skin
            else:
                col = (ACID if fiss_fill > 0.55 else ACID_DIM)[('d' if fiss_fill < 0.4 else 'm') if fis_edge[i] else ('ll' if fiss_fill > 0.75 else ('l' if fiss_fill > 0.4 else 'm'))]
        else:
            pal_ = marble[0] if (marble is not None and use2[i] and patch is None) else (patch if use2[i] else tone)
            band = names[int(key[i])]
            if flush is not None and flv[i] and not top[i]:
                pal_ = flush[1] if (marble is not None and use2[i]) else flush[0]
                band = names[int(keyf[i])]
            col = pal_[band if (not top[i]) else 'm']
        c.raw(X0, Y0, col)
    return body_frame(cx, cy, ang, tilt, half, prof, swell, squash, lean)


BUBBLES = ((0.30, 0.6, 0.15, 0.50), (0.46, 2.4, 0.11, -0.70), (0.20, 4.1, 0.09, 1.00), (0.52, 5.3, 0.13, 0.30))      # (radius from the middle, angle, size, drift): where the acid is boiling


def _cap_pixel(cap, q, phi, fill, v, dim=False, tclock=0.0):
    """The top face: 'cup' = a bowl (the far half is its inner wall in shade, the near half a pool of acid that is brighter toward the middle as `fill` rises); 'lid' = a dome with radial ridges."""
    if cap == 'cup':
        far = math.sin(phi) < 0.0
        q = q * (1.0 + 0.09 * math.sin(5 * phi + 0.7) + 0.05 * math.sin(9 * phi + 2.0))           # a ruffled rim, not a disc
        if q > 0.88:
            return LEAF_FAR['dd'] if far else BULB_A['dd']
        if far and q > 0.28:
            return ACID_DIM['d'] if q > 0.66 else ACID_DIM['m']
        if q > 0.72:
            return ACID_DIM['d']
        for (qb, pb, rb, sp) in BUBBLES:                                                          # bubbles in the acid, drifting round and coming up
            a_ = pb + tclock * sp * 2 * math.pi
            d_ = math.hypot(q * math.cos(phi) - qb * math.cos(a_), q * math.sin(phi) - qb * math.sin(a_))
            if d_ < rb:
                if not dim:
                    return ACID['ll'] if d_ < rb * 0.45 else ACID['l']
                return ACID_DIM['l'] if d_ < rb * 0.45 else ACID_DIM['m']
        lvl = (1.0 - q) * (0.55 + 0.9 * fill)
        k = 'm' if lvl < 0.50 else ('l' if lvl < 0.85 else 'll')
        if dim:
            return ACID_DIM['dd' if q > 0.45 else 'd']
        return (ACID_DIM if fill < 0.45 else ACID)[k]
    n = 12
    ridge = 0.5 + 0.5 * math.cos(n * phi)
    k = 'dd' if q > 0.93 else ('d' if ridge < 0.35 else ('m' if ridge < 0.8 else 'l'))
    return LID_B[k]


# ============================================================================================================================================================ a leaf
def blade(c, pts, ws, tone, lit_in=False, veins=True, vein_gap=3.6, vein_w=0.24, mid=True, tip=True, side=1.0, edge=True, soft=0.0, grad=0):
    """A LEAF along the polyline `pts` (design px), `ws` wide at each point (a width per point; 0 at a pointed tip): two planes meeting at a light midrib (the half that faces the light is lit, the other in shade),
    a dark edge and a lit rim, and veins that slant from the midrib toward the tip.  `side` = +1 / -1 picks which half is the lit one (a leaf seen from the other face)."""
    K = C.K
    if len(pts) < 2:
        return
    rp, us, ex = E.resample(pts, 0.6 / K, [ws])
    wr = ex[0]
    n = len(rp)
    tot = us[-1] or 1.0
    rad = [max(0.45, w * K / 2.0) for w in wr]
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
        for yy in range(int(cy - r - 1), int(cy + r + 2)):
            for xx in range(int(cx - r - 1), int(cx + r + 2)):
                ox, oy = xx + 0.5 - cx, yy + 0.5 - cy
                d = math.hypot(ox, oy)
                if d > r:
                    continue
                b = best.get((xx, yy))
                if b is None or d < b[0]:
                    best[(xx, yy)] = (d, i, ox, oy)
    for (xx, yy), (d, i, ox, oy) in best.items():
        r = rad[i]
        nx, ny = nor[i]
        across = max(-1.0, min(1.0, (ox * nx + oy * ny) / r))
        lit_half = (across * side * (1.0 if (nx * E.LX + ny * E.LY) >= 0 else -1.0)) > 0
        f = us[i] / tot
        t_ = tone[0] if (isinstance(tone, tuple) and f < 0.5) else (tone[1] if isinstance(tone, tuple) else tone)
        a_abs = abs(across)
        if mid and a_abs < 0.13 and r > 1.8:
            k = 'l' if lit_half or a_abs < 0.06 else 'm'
        else:
            k = 'm' if lit_half else 'd'
            if lit_half and a_abs > 0.55:
                k = 'l'
            if (not lit_half) and a_abs > 0.7:
                k = 'dd' if r > 2.4 else 'd'
            if veins and r > 2.6:
                q = ((us[i] * 1.0) - a_abs * r / K * 1.25) / vein_gap
                if (q - math.floor(q)) < vein_w:
                    k = {'m': 'd', 'l': 'm', 'd': 'dd', 'dd': 'dd'}[k] if not lit_half else {'m': 'l', 'l': 'll', 'd': 'm', 'dd': 'd'}[k]
        if edge and r > 1.6 and d > r - 0.9:
            k = 'dd' if not lit_half else ('ll' if r > 2.4 else 'l')
        if tip and f > 0.93 and k not in ('dd',):
            k = 'll' if lit_half else 'l'
        if grad and k != 'dd':
            order = ('dd', 'd', 'm', 'l', 'll')
            j = order.index(k)
            if grad > 0 and f < 0.22:
                j = max(0, j - 1)                                                        # an outer face: in the bulb's shadow where it joins
            elif grad < 0 and f < 0.40:
                j = min(4, j + 1)                                                        # an inner face: lit by the acid where it joins
            k = order[j]
        c.raw(xx, yy, t_[k])


def leaf_pts(base, ang, length, bend, n=14, droop=0.0):
    """A leaf's centreline: from `base` along `ang` (radians, screen), curving `bend` radians over its length (+ = clockwise on screen) and sagging `droop` px at the tip."""
    pts, x, y = [], base[0], base[1]
    for i in range(n + 1):
        f = i / float(n)
        pts.append((x, y + droop * f * f))
        th = ang + bend * f
        x += math.cos(th) * length / n
        y += math.sin(th) * length / n
    return pts


def leaf_ws(n, w, peak=0.38, base=0.30):
    """Widths along a leaf of `n`+1 points: narrow where it joins (`base` of `w`), widest at `peak` of its length, a point at the tip."""
    out = []
    for i in range(n + 1):
        f = i / float(n)
        g = math.sin(math.pi * min(1.0, f ** 0.62 / 1.0)) if f < 1.0 else 0.0
        env = (base + (1.0 - base) * g) if f < peak else (g ** 0.85)
        out.append(max(0.0, w * env))
    return out


# ============================================================================================================================================================ the glow (a preview of the lamp)
LAMPS = []                                                  # (x, y, radius, strength) in design px, noted while a plant is drawn and laid on the picture AFTER the grade
HALO = [True]                                               # the haze round a lamp is a preview aid: off when a sprite is measured


def lamp(x, y, r, k):
    if k > 0.02:
        LAMPS.append((x, y, r, min(1.0, k)))


def lay_lamps(im, k):
    """Light the body from the acid in the bowl: every opaque pixel within a lamp's radius is pulled toward lime by its falloff, whatever its colour (a preview of what a PointLight2D does)."""
    px = im.load()
    W, H = im.size
    for (gx, gy, r, st) in LAMPS:
        cx, cy, R = gx * k, gy * k, r * k
        for y in range(max(0, int(cy - R)), min(H, int(cy + R) + 1)):
            for x in range(max(0, int(cx - R)), min(W, int(cx + R) + 1)):
                p_ = px[x, y]
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy) / R
                if d >= 1.0:
                    continue
                w = (1.0 - d) ** 2 * st
                if p_[3] == 0:
                    if HALO[0] and d > 0.0:
                        px[x, y] = (186, 255, 110, int(70 * (1.0 - d) ** 2.4 * st))
                    continue
                px[x, y] = tuple(min(255, int(p_[i] * (1.0 - 0.14 * w) + ACID_TINT[i] * 0.40 * w)) for i in range(3)) + (p_[3],)


# ============================================================================================================================================================ the crown: petals round a bowl
PETAL_TONES_A = dict(out=(LEAF, LEAF_MID), out_far=(LEAF_MID, LEAF_FAR), inn=(LEAF_IN, LEAF_IN_FAR))


def petal3(info, theta, length, o, bend, n=16):
    """The 3D centreline of a petal rising from the rim ring at azimuth `theta`: it leaves along the axis tipped `g0` toward outward and curls over by the tip (`g1`), both set by how open (`o`, 0..1) the crown is.
    -> (points [(x, y, z)], face normals' z along it, the screen width factor of a ribbon whose width runs round the rim)."""
    A, P1, P2 = info['A'], info['P1'], info['P2']
    top3 = info['top3']
    rho = math.cos(theta) * P1 + math.sin(theta) * P2
    pos = top3 + rho * info['lip'] * 0.97
    g0 = lerp(0.08, 0.95, o)
    g1 = lerp(0.30, 1.95, o) + bend
    pts, nzs = [tuple(pos)], []
    for i in range(n):
        f = (i + 0.5) / n
        gam = g0 + (g1 - g0) * f ** 1.25
        d = math.cos(gam) * A + math.sin(gam) * rho
        nz_ = -math.sin(gam) * A[2] + math.cos(gam) * rho[2]
        pos = pos + d * length / n
        pts.append(tuple(pos))
        nzs.append(nz_)
    wdir = -math.sin(theta) * P1 + math.cos(theta) * P2
    return pts, nzs, max(0.34, math.hypot(wdir[0], wdir[1]))


def paint_petal(c, pts, nzs, wf, width, shade_far=False, tip_col=None, tones=None, pk=0.40):
    """One petal, from the 3D curve: which face we see (the outer, green, if its normal faces us; else the inner, lit lime by the bowl), its width foreshortened by `wf`."""
    xy = [(p[0], p[1]) for p in pts]
    l3 = sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))
    l2 = sum(math.dist(xy[i], xy[i + 1]) for i in range(len(xy) - 1))
    if l2 < 0.5 * l3:
        return
    tail = nzs[len(nzs) // 3:]
    out_face = (sum(tail) / len(tail)) > 0
    ws = [w * wf for w in leaf_ws(len(xy) - 1, width, peak=pk, base=0.34)]
    tn = tones or PETAL_TONES_A
    if out_face:
        tone = tn['out'] if not shade_far else tn['out_far']
    else:
        tone = tn['inn']
    blade(c, xy, ws, tone, side=1.0 if out_face else -1.0, vein_gap=3.4, grad=1 if out_face else -1)


# ============================================================================================================================================================ roots and the floor they have lifted
def paint_root(c, pts, w0, w1, tone, fib=0, period=6.0, seed=1):
    """A root: it writhes, it thickens into knots, it thins to a point."""
    rnd = random.Random(seed * 17 + 3)
    n = len(pts)
    k1, k2 = rnd.uniform(0.25, 0.4), rnd.uniform(0.55, 0.75)
    out, ws = [], []
    for i, (x, y) in enumerate(pts):
        f = i / float(n - 1)
        a_, b_ = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
        dx, dy = b_[0] - a_[0], b_[1] - a_[1]
        ln = math.hypot(dx, dy) or 1.0
        off = 1.3 * math.sin(2 * math.pi * (f * 2.6 + seed * 0.37)) * math.sin(math.pi * f)
        out.append((x + dy / ln * off, y - dx / ln * off))
        base = w1 + (w0 - w1) * (1.0 - f) ** 1.15
        ws.append(base * (1.0 + 0.30 * math.exp(-((f - k1) / 0.06) ** 2) + 0.22 * math.exp(-((f - k2) / 0.05) ** 2)))
    strand(c, out, ws=ws, tone=tone, twist=False, edge=True, fib=fib)
    return out


def slab(c, x, y, w, h, tilt, tone=SLAB):
    """A broken floor tile heaved up on one edge: the low edge at (x, y), rising `tilt` radians along `w`; a lit top face, a thick shaded front edge, a crack across it."""
    K = C.K
    ca, sa = math.cos(tilt), math.sin(tilt)
    top_t = max(2.2, h * 0.38)                                                  # the top face's thickness as seen from the side
    p0, p1 = (x, y), (x + w * ca, y + w * sa)
    top = [p0, p1, (p1[0], p1[1] + top_t), (p0[0], p0[1] + top_t)]
    front = [(p0[0], p0[1] + top_t), (p1[0], p1[1] + top_t), (p1[0], p1[1] + h), (p0[0], p0[1] + h)]
    for pts, kind in ((front, 'f'), (top, 't')):
        x0, y0 = int(min(p[0] for p in pts) * K) - 1, int(min(p[1] for p in pts) * K) - 1
        x1, y1 = int(max(p[0] for p in pts) * K) + 2, int(max(p[1] for p in pts) * K) + 2
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                if not D.in_poly(pts, (xx + 0.5) / K, (yy + 0.5) / K):
                    continue
                u = ((xx + 0.5) / K - x) / max(w * ca, 1e-6)
                if kind == 't':
                    k = 'l' if u > 0.5 else 'm'
                    if abs(u - 0.48 - 0.07 * math.sin(yy * 0.7)) < 0.022:
                        k = 'dd'
                else:
                    k = 'd'
                    if abs(u - 0.48 - 0.07 * math.sin(yy * 0.7)) < 0.022:
                        k = 'dd'
                c.raw(xx, yy, tone[k])


# ============================================================================================================================================================ vines
def vine(c, pts, w, tone=STEM, leaf_gap=8.5, leaf_len=9.0, t=0.0, ph=0.0, sway=0.0, leaves=True, seed=1, flip=1.0, tip_leaf=True, dead=0.0, thorn_gap=0.0):
    """A vine along `pts` (design px, base first): a thin stem that sways more toward its tip (`sway` px), small heart leaves along it, alternating, each hanging off at an angle."""
    rnd = random.Random(seed)
    rp, us, _ = E.resample(pts, 0.8, [])
    n = len(rp)
    if n < 3:
        return
    tot = us[-1] or 1.0
    sp = []
    for i, (x, y) in enumerate(rp):
        f = us[i] / tot
        sp.append((x + sway * math.sin(2 * math.pi * (f * 0.9 - t + ph)) * f, y + 0.3 * sway * math.sin(2 * math.pi * (f * 1.3 - t + ph + 0.2)) * f))
    strand(c, sp, w, w * 0.45, tone, twist=False, edge=True, taper=1.0)
    if thorn_gap:
        d_t = thorn_gap * 0.5
        sd = flip
        for i in range(1, n - 1):
            if us[i] < d_t:
                continue
            d_t = us[i] + thorn_gap * rnd.uniform(0.8, 1.3)
            tx, ty = sp[i + 1][0] - sp[i - 1][0], sp[i + 1][1] - sp[i - 1][1]
            tl = math.hypot(tx, ty) or 1.0
            nx_, ny_ = ty / tl * sd, -tx / tl * sd
            ln_ = 2.8 + 1.4 * rnd.random()
            x0, y0 = sp[i]
            strand(c, [(x0, y0), (x0 + nx_ * ln_ * 0.5 + tx / tl * 0.6, y0 + ny_ * ln_ * 0.5 + ty / tl * 0.6), (x0 + nx_ * ln_ + tx / tl * 1.4, y0 + ny_ * ln_ + ty / tl * 1.4)], 1.9, 0.25, THORN, twist=False, edge=True, cap0=False)
            sd = -sd
    if not leaves:
        return
    side = flip
    d_next = leaf_gap * 0.6
    for i in range(1, n - 1):
        if us[i] < d_next:
            continue
        d_next = us[i] + leaf_gap * rnd.uniform(0.8, 1.25)
        tx, ty = sp[i + 1][0] - sp[i - 1][0], sp[i + 1][1] - sp[i - 1][1]
        tl = math.hypot(tx, ty) or 1.0
        ang = math.atan2(ty, tx) + side * rnd.uniform(0.95, 1.35)
        f = us[i] / tot
        L = leaf_len * (1.0 - 0.45 * f) * rnd.uniform(0.85, 1.15)
        pts_l = leaf_pts(sp[i], ang, L, -side * rnd.uniform(0.2, 0.7), n=8, droop=L * 0.30)
        wsl = leaf_ws(8, L * 0.62, peak=0.30, base=0.50)
        is_dead = rnd.random() < dead
        blade(c, pts_l, wsl, (DEAD, DEAD) if is_dead else ((LEAF, LEAF_MID) if f < 0.7 else (LEAF_MID, LEAF_FAR)), side=side, veins=False)
        side = -side
    if tip_leaf:
        x, y = sp[-1]
        pts_l = leaf_pts((x, y), math.atan2(sp[-1][1] - sp[-3][1], sp[-1][0] - sp[-3][0]) + 0.3, leaf_len * 0.6, 0.5, n=7, droop=2.0)
        blade(c, pts_l, leaf_ws(7, leaf_len * 0.36, peak=0.30, base=0.5), (LEAF_MID, LEAF_FAR), veins=False)


def wrap_vine(c, fr, s0, s1, phi0, turns, w, t, ph, sway=1.0, seed=1, leaf_gap=10.0, leaf_len=10.0, front_only=True, dead=0.0, thorn_gap=0.0):
    """A vine wound up the body from axial `s0` to `s1`, `turns` times round: only the half that faces us is painted (the rest is behind the body)."""
    pts = []
    n = 60
    for i in range(n + 1):
        f = i / float(n)
        s_ = lerp(s0, s1, f)
        phi = phi0 + turns * 2 * math.pi * f + 0.12 * math.sin(2 * math.pi * (f * 2.0 - t + ph))
        q = surf(fr, s_, phi, 1.045)
        pts.append((q[0], q[1], q[2]))
    run = []
    for q in pts:
        if q[2] > 0.5:
            run.append((q[0], q[1]))
        else:
            if len(run) > 3:
                vine(c, run, w, t=t, ph=ph, sway=0.0, seed=seed, leaf_gap=leaf_gap, leaf_len=leaf_len, tip_leaf=False, dead=dead, thorn_gap=thorn_gap)
            run = []
    if len(run) > 3:
        vine(c, run, w, t=t, ph=ph, sway=0.0, seed=seed + 3, leaf_gap=leaf_gap, leaf_len=leaf_len, dead=dead, thorn_gap=thorn_gap)


def root_hairs(c, pts, n, ln, tone, seed, t=0.0):
    """Fine roots branching off a root: short thin strands, heading on along it and down toward the floor, each curling a little."""
    rnd = random.Random(seed)
    m = len(pts)
    for j in range(n):
        i = int(m * (0.25 + 0.7 * (j + rnd.random() * 0.6) / n))
        i = max(1, min(m - 2, i))
        x, y = pts[i]
        dx, dy = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        ang = math.atan2(dy, dx) + rnd.choice((-1, 1)) * rnd.uniform(0.5, 1.2)
        L = ln * rnd.uniform(0.6, 1.2)
        hp = []
        for q in range(7):
            f = q / 6.0
            th = ang + 0.9 * f * rnd.choice((-1, 1)) * 0.5 + 0.12 * math.sin(2 * math.pi * (f - t + j * 0.3))
            hp.append((x + math.cos(th) * L * f, y + math.sin(th) * L * f + 0.8 * f * f * L * 0.3))
        strand(c, hp, 1.5, 0.3, tone, twist=False, edge=False, cap0=False)


def chips(c, x, y, spread, n, seed, tone=SLAB):
    """Rubble: small broken bits of tile and plaster on the floor round a heave."""
    rnd = random.Random(seed)
    for _ in range(n):
        cx_ = x + rnd.uniform(-spread, spread)
        cy_ = y - abs(rnd.gauss(0, 1.0)) * 1.2
        r = rnd.uniform(0.9, 2.1)
        blob(c, cx_, cy_, r, r * 0.6, tone, wet=False)


# ============================================================================================================================================================ the globs
GLOBS = []                                                   # (x, y, radius, direction of travel, droplets) in design px: laid on the picture AFTER the grade, like the Tangle's sparks
FLIGHT = [None]                                              # seconds since the globs left the plant (a preview harness sets it; the sheets' strike pose uses a default)
G_DESIGN = 1411.0                                            # px / s^2: scripts/thrown_can.gd's GRAVITY_SCALE 1.44 x the engine's 980 (drawn px; divided by K where it is used)
SPIT_SPEED, SPIT_RANGE = 260.0, 360.0                        # px/s and px: scripts/spit_projectile.gd's SPEED and MAX_DIST (the small one's level glob)
HEAD_STAND, HEAD_CROUCH = 59.0, 43.0                         # px above the feet: scripts/player.gd's HEAD_HEIGHT_STAND / HEAD_HEIGHT_CROUCH


RELEASE = {}                                                 # grade key -> (x, y, floor y, K, body centre x), design px: where the globs leave the plant (set by each drawing function as it is drawn; the arc diagram reads it)
GROUND = [None]                                              # the floor line (design px) while a plant is drawn: a glob that has come down to it has landed and is not drawn
VINES = [True]                                               # the wall vines behind the big plants are scenery: off when the plant itself is measured


def glob(x, y, r=3.4, ang=-math.pi / 2, trail=2):
    if GROUND[0] is not None and y > GROUND[0]:
        return
    GLOBS.append((x, y, r, ang, trail))


def _ball(px, W, H, cx, cy, r, rim=(12, 50, 14, 255), glint=True):
    """One ball of acid in the spit's own colours (the shipped `spit.png`): a dark green rim, three bands lit from above right, a white glint."""
    for y in range(max(0, int(cy - r - 2)), min(H, int(cy + r + 3))):
        for x in range(max(0, int(cx - r - 2)), min(W, int(cx + r + 3))):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if d > r + 0.9:
                continue
            if d > r:
                px[x, y] = rim
                continue
            nx, ny = (x + 0.5 - cx) / max(r, 0.5), (y + 0.5 - cy) / max(r, 0.5)
            lit = 0.62 * nx - 0.72 * ny
            k = 'd' if lit < -0.45 else ('m' if lit < 0.15 else ('l' if lit < 0.62 else 'll'))
            col = ACID[k]
            if glint and r > 2.6 and (nx - 0.34) ** 2 + (ny + 0.42) ** 2 < 0.07:
                col = (255, 255, 240)
            px[x, y] = col + (255,) if len(col) == 3 else col


def lay_globs(im, k, off=0.0):
    px = im.load()
    W, H = im.size
    for (x, y, r, ang, trail) in GLOBS:
        x += off
        for j in range(trail, 0, -1):                                                 # droplets first: they are behind it
            d = r * (1.25 + 1.05 * j)
            _ball(px, W, H, (x - math.cos(ang) * d) * k, (y - math.sin(ang) * d) * k, max(1.0, r * (0.62 - 0.14 * j)) * k, glint=False)
        _ball(px, W, H, x * k, y * k, r * k)


def throw(origin, vx, vy, t, k):
    """Where a glob thrown from `origin` (design px) at (vx, vy) drawn-px/s is `t` seconds on, and which way it is going (thrown_can.gd's gravity)."""
    x = origin[0] + vx * t / k
    y = origin[1] - vy * t / k + 0.5 * G_DESIGN * t * t / k
    dvx, dvy = vx, -(vy - G_DESIGN * t)
    return x, y, math.atan2(dvy, dvx)


def spit(origin, t, k):
    """Where the small one's glob is `t` seconds after it left the bud: it flies LEVEL at the shipped spit's speed (scripts/spit_projectile.gd has no gravity), unlike the big one's lobs."""
    return origin[0] + SPIT_SPEED * t / k, origin[1]


# ------------------------------------------------------------------------------------------------------------------------------------------------ mucus and the residue it leaves (round 50z)
# The owner (round 50z) of the big plant's globs: "bigger, mucusey and gross, and potentially leave a green residue on the floor".  A glob is a CLOT: a main ball with lumps round it and a fat lobe behind,
# merged, darker in the middle and lit at its edges, with bubbles, a dark clot inside, a wet highlight and short drips hanging from its underside.  Coming down it is a puddle on the floor, which stays.
# NO strand ever joins a glob to the bud, and none trails behind it as one thin tail (a round head and a thin tail reads as the wrong thing, CLAUDE.md rule 10): drips hang DOWN, short, and end in a bead.
MUCUS = []             # (x, y, radius, seed, seconds in flight, how far it is from the bud 0..1) in design px: the big plant's globs in the air, laid AFTER the grade
SPLATS = []            # (x, radius, seconds since it landed, seed) in design px: the residue a glob left on the floor
FADE = [1.0]           # the residue's opacity (a GIF fades it out only so that its loop can restart; how long it stays in the game is open)
ORIGIN = [None]        # (x, y) where the globs left the bud, design px in the plant's own canvas, fixed at the moment of release by a harness (the body recoils afterwards, the globs do not)
PAD_X = {'pod': (60.0, 60.0), 'podw': (0.0, 150.0)}  # design px added (left, right) to a plant's canvas so its globs' flight (and the big one's puddles) are inside the picture
MUCUS_PAL = pal2('9cbc30', '6a8a20', '3e5a12', 'cde65a', 'eef79a')                        # snot green: yellower and duller than the acid, so it reads as mucus
M_RIM, M_SPEC, M_STAIN = (24, 46, 14), (255, 255, 232), (44, 66, 22)
M_CLOT, M_CLOT_L = (88, 96, 30), (126, 128, 48)                                           # a dark clot inside it
M_LIGHT = (0.55, -0.62, 0.56)                                                              # toward the light: up and to the right, as the shipped spit is lit (y grows downward)


def _put(px, W, H, x, y, col, a=255):
    """One pixel, laid over what is there (`a` below 255 blends)."""
    if not (0 <= x < W and 0 <= y < H) or a <= 0:
        return
    col = tuple(col[:3])
    if a >= 255:
        px[x, y] = col + (255,)
        return
    r0, g0, b0, a0 = px[x, y]
    fa = a / 255.0
    fb = (a0 / 255.0) * (1.0 - fa)
    na = fa + fb
    px[x, y] = (int((col[0] * fa + r0 * fb) / na), int((col[1] * fa + g0 * fb) / na), int((col[2] * fa + b0 * fb) / na), int(na * 255))


def _height(x, y, balls):
    """A clot's height field: the sum of its balls' hemispheres (each (x, y, along, across, angle): an ellipsoid whose long axis lies along `angle`), so a lump merges into the main body with a soft neck."""
    h = 0.0
    for (bx, by, ra, rb, th) in balls:
        dx, dy = x - bx, y - by
        u = (dx * math.cos(th) + dy * math.sin(th)) / ra
        v = (-dx * math.sin(th) + dy * math.cos(th)) / rb
        q = u * u + v * v
        if q < 1.0:
            h += 0.5 * (ra + rb) * math.sqrt(1.0 - q)
    return h


def _glob_balls(cx, cy, r, seed, t):
    """The balls of one clot (final px): a main body, four lumps of different sizes bunched on one side more than the other (a cauliflower, never an egg) and a heavy lump that hangs low.  They breathe a
    little with `t`, so it wobbles as it flies."""
    rnd = random.Random(seed * 131 + 7)
    th0 = rnd.uniform(0.0, 6.28)
    balls = [(cx, cy, 0.96 * r, 0.96 * r, 0.0)]
    for i, (dist, rad, at) in enumerate(((0.84, 0.46, 0.0), (0.76, 0.38, 0.95), (0.90, 0.32, 2.1), (0.70, 0.28, 3.9))):
        th = th0 + at + rnd.uniform(-0.3, 0.3) + 0.28 * math.sin(5.0 * t + i * 1.9 + seed)
        rr = rad * r * (1.0 + 0.10 * math.sin(7.0 * t + i + seed))
        balls.append((cx + math.cos(th) * dist * r, cy + math.sin(th) * dist * r, rr, rr, 0.0))
    sag = 0.42 * r * (1.0 + 0.07 * math.sin(6.0 * t + seed))
    balls.append((cx + 0.05 * r, cy + 0.70 * r, sag, sag, 0.0))
    return balls


def _bead(px, W, H, cx, cy, r):
    """A small drop: a dark rim, the mucus green, a bright dot."""
    for y in range(int(cy - r - 2), int(cy + r + 3)):
        for x in range(int(cx - r - 2), int(cx + r + 3)):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if d > r + 0.9:
                continue
            if d > r:
                _put(px, W, H, x, y, M_RIM)
                continue
            lit = 0.62 * (x + 0.5 - cx) / max(r, 0.5) - 0.72 * (y + 0.5 - cy) / max(r, 0.5)
            _put(px, W, H, x, y, MUCUS_PAL['ll'] if lit > 0.55 else (MUCUS_PAL['l'] if lit > 0.05 else (MUCUS_PAL['m'] if lit > -0.45 else MUCUS_PAL['d'])))


def _mucus(px, W, H, cx, cy, r, seed, t, lead):
    """One glob of mucus at (cx, cy), radius r (final px).  `lead` (0..1) is how far it has got from the bud: its strings grow with it, so none ever joins it to the bud."""
    balls = _glob_balls(cx, cy, r, seed, t)
    thr = 0.26 * r
    x0, x1 = int(cx - 1.8 * r) - 1, int(cx + 1.8 * r) + 2
    y0, y1 = int(cy - 1.6 * r) - 1, int(cy + 1.7 * r) + 2
    hf = {}
    for y in range(y0 - 1, y1 + 1):
        for x in range(x0 - 1, x1 + 1):
            hf[(x, y)] = _height(x + 0.5, y + 0.5, balls)
    inside = set(p for p, h in hf.items() if h > thr)
    rnd = random.Random(seed * 17 + 3)
    bubbles = [(cx + 0.22 * r + 0.5 * math.sin(6.0 * t), cy + 0.34 * r + 0.5 * math.cos(5.0 * t), max(1.8, 0.19 * r)),
               (cx - 0.40 * r + 0.5 * math.sin(5.0 * t + 1.0), cy - 0.30 * r + 0.5 * math.cos(6.0 * t + 1.0), max(1.3, 0.12 * r))]
    flecks = [(cx + rnd.uniform(-0.55, -0.25) * r, cy + rnd.uniform(0.10, 0.40) * r, 0.24 * r), (cx + rnd.uniform(0.05, 0.40) * r, cy + rnd.uniform(-0.05, 0.12) * r, 0.14 * r)]      # dark flecks of clot, never in a row
    order = ('dd', 'd', 'm', 'l', 'll')
    for (x, y) in inside:
        h = hf[(x, y)]
        nx, ny = -(hf[(x + 1, y)] - hf[(x - 1, y)]) * 0.5, -(hf[(x, y + 1)] - hf[(x, y - 1)]) * 0.5
        nl = math.sqrt(nx * nx + ny * ny + 1.0)
        lit = (nx * M_LIGHT[0] + ny * M_LIGHT[1] + M_LIGHT[2]) / nl
        i = 4 if lit >= 0.80 else (3 if lit >= 0.52 else (2 if lit >= 0.18 else (1 if lit >= -0.20 else 0)))
        if h < 0.42 * r and lit < 0.15:                                                       # the thin edge on the shadow side: light comes through it
            i = min(4, i + 1)
        elif h > 0.80 * r and lit < 0.55:                                                      # the thick middle: murkier
            i = max(0, i - 1)
        col = MUCUS_PAL[order[i]]
        px_, py_ = x + 0.5, y + 0.5
        for (fx_, fy_, fr_) in flecks:
            if math.hypot(px_ - fx_, py_ - fy_) <= fr_ * (1.0 + 0.3 * math.sin(3.0 * math.atan2(py_ - fy_, px_ - fx_) + seed)):
                col = M_CLOT_L if lit > 0.25 else M_CLOT
        for (bx, by, br) in bubbles:
            d = math.hypot(px_ - bx, py_ - by)
            if br - 1.0 <= d <= br:
                col = MUCUS_PAL['ll'] if (px_ - bx) - (py_ - by) > 0 else MUCUS_PAL['dd']
            elif d < br - 1.0:
                col = MUCUS_PAL[order[min(4, i + 1)]]
        for (sx, sy, sa, sb, sth) in ((cx + 0.32 * r, cy - 0.46 * r, 0.22 * r, 0.11 * r, 0.71), (cx + 0.58 * r, cy - 0.14 * r, 0.08 * r, 0.08 * r, 0.0)):
            u = (px_ - sx) * math.cos(sth) + (py_ - sy) * math.sin(sth)
            v = -(px_ - sx) * math.sin(sth) + (py_ - sy) * math.cos(sth)
            if (u / max(sa, 0.6)) ** 2 + (v / max(sb, 0.6)) ** 2 <= 1.0:
                col = M_SPEC
        _put(px, W, H, x, y, col)
    for (x, y) in inside:                                                                      # the dark rim, outside the body
        for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in inside:
                _put(px, W, H, x + dx, y + dy, M_RIM)
    for i, (off, ln, bead) in enumerate(((-0.34, 1.05, True), (0.30, 0.50, False))):          # two strings hanging from its underside, one long with a bead, one short: not a pair
        L = ln * r * lead
        if L < 2.0:
            continue
        xc = int(cx + off * r)
        yb = None
        for yy in range(int(cy), y1):
            if (xc, yy) in inside:
                yb = yy
            elif yb is not None:
                break
        if yb is None:
            continue
        n = int(L)
        for j in range(1, n + 1):
            xj = xc + int(round(0.7 * math.sin(7.0 * t + j * 0.4 + i)))
            _put(px, W, H, xj, yb + j, MUCUS_PAL['l'] if j % 3 == 0 else MUCUS_PAL['m'])
            if bead and j > n - 3:                                                              # the drop swelling at its end
                _put(px, W, H, xj + 1, yb + j, MUCUS_PAL['d'])
                _put(px, W, H, xj - 1, yb + j, MUCUS_PAL['ll'] if j == n - 1 else MUCUS_PAL['l'])
        if bead:
            _put(px, W, H, xc + int(round(0.7 * math.sin(7.0 * t + (n + 1) * 0.4 + i))), yb + n + 1, M_RIM)


def lay_mucus(im, k, off=0.0):
    px = im.load()
    W, H = im.size
    for (x, y, r, seed, t, lead) in MUCUS:
        _mucus(px, W, H, (x + off) * k, y * k, r * k, seed, t, lead)


def _puddle(px, W, H, x0, fy, r, age, seed):
    """The residue one glob left on the floor (final px; `fy` is the floor row): a stain, a flat wet film with two or three heaps of gloop on it (each lit on its top and its right, with a bright lip), bubbles
    and a wet streak, drops on the floor round it, and, for the first third of a second, the drops it threw up as it landed.  It spreads in a tenth of a second and then stays."""
    rnd = random.Random(seed * 53 + 11)
    s = 0.30 + 0.70 * (1.0 - math.exp(-age / 0.055))
    A, B = 2.3 * r * s, max(1.6, 0.22 * r * s)
    cy = fy - B + 0.6
    phi = rnd.uniform(0.0, 6.28)
    a255 = int(255 * FADE[0])

    def rho(u):
        return 1.0 + 0.16 * math.sin(3.1 * math.pi * u + phi) + 0.09 * math.sin(7.3 * math.pi * u + 2.0 * phi) + 0.05 * math.sin(13.0 * math.pi * u)

    for y in range(int(fy - 2.6 * B) - 1, int(fy) + 1):                                         # the stain it leaves under and round it
        for x in range(int(x0 - 1.5 * A), int(x0 + 1.5 * A) + 1):
            u, v = (x + 0.5 - x0) / (1.30 * A), (y + 0.5 - (fy - 0.9 * B)) / (1.9 * B)
            q = u * u + v * v
            if q <= 1.0:
                _put(px, W, H, x, y, M_STAIN, int(130 * min(1.0, (1.0 - q) * 2.4) * FADE[0]))
    body = {}                                                                                    # (x, y) -> (kind, a, b): the film (u, v) or a heap (t, depth)
    top = {}
    for y in range(int(cy - B) - 1, int(cy + B) + 2):
        v = (y + 0.5 - cy) / B
        if abs(v) > 1.0:
            continue
        w = math.sqrt(1.0 - v * v)
        for x in range(int(x0 - 1.4 * A), int(x0 + 1.4 * A) + 1):
            u = (x + 0.5 - x0) / A
            if abs(u) <= rho(u) * w:
                body[(x, y)] = ('f', u, v)
                top[x] = min(top.get(x, y), y)
    heaps = [(-0.46 + rnd.uniform(-0.08, 0.08), 0.24, 0.40), (0.02 + rnd.uniform(-0.08, 0.08), 0.32, 0.62), (0.50 + rnd.uniform(-0.08, 0.08), 0.22, 0.34)] if s > 0.55 else []
    for (um, wm, hm) in heaps:
        xm, half, hh = x0 + um * A, wm * A, hm * r * s * 0.9
        for x in range(int(xm - half), int(xm + half) + 1):
            t_ = (x + 0.5 - xm) / half
            if abs(t_) >= 1.0 or x not in top:
                continue
            zs = hh * math.sqrt(1.0 - t_ * t_)
            for y in range(int(top[x] - zs), top[x]):
                body[(x, y)] = ('h', t_, ((y + 0.5) - (top[x] - zs)) / max(zs, 0.5))
    bubbles = [(x0 + rnd.uniform(-0.7, 0.7) * A, fy - rnd.uniform(1.5, 1.5 + B), rnd.uniform(1.2, 1.6)) for _ in range(3)] if s > 0.7 else []
    for (x, y), (kind, p1, p2) in body.items():
        if kind == 'f':
            col = MUCUS_PAL['ll'] if p2 < -0.62 else (MUCUS_PAL['l'] if p2 < -0.15 else (MUCUS_PAL['m'] if p2 < 0.42 else MUCUS_PAL['d']))
            if abs(p1) > 0.80:
                col = MUCUS_PAL['d'] if col == MUCUS_PAL['m'] else MUCUS_PAL['dd']
        else:
            lit = 0.60 * p1 - 0.80 * p2 + 0.45
            col = MUCUS_PAL['ll'] if lit >= 0.72 else (MUCUS_PAL['l'] if lit >= 0.42 else (MUCUS_PAL['m'] if lit >= 0.0 else (MUCUS_PAL['d'] if lit >= -0.4 else MUCUS_PAL['dd'])))
        for (bx, by, br) in bubbles:
            d = math.hypot(x + 0.5 - bx, y + 0.5 - by)
            if br - 1.0 <= d <= br:
                col = MUCUS_PAL['ll'] if (x + 0.5 - bx) - (y + 0.5 - by) > 0 else MUCUS_PAL['dd']
        _put(px, W, H, x, y, col, a255)
    for (x, y) in body:                                                                          # the rim: dark round the sides and the near edge, a bright lip along every top edge
        if (x, y - 1) not in body:
            _put(px, W, H, x, y, MUCUS_PAL['ll'], a255)
        for (dx, dy) in ((1, 0), (-1, 0), (0, 1)):
            if (x + dx, y + dy) not in body and y + dy <= fy:
                _put(px, W, H, x + dx, y + dy, M_RIM, a255)
        if (x, y - 1) not in body:                                                               # and a dark line above the lip, so a heap stands out from the floor behind it
            _put(px, W, H, x, y - 1, M_RIM, a255)
    if heaps:
        um, wm, hm = heaps[1]
        xs = int(x0 + um * A + 0.15 * wm * A)
        for dx in range(0, 3):
            if (xs + dx, int(top.get(xs + dx, fy)) - 2) in body:
                _put(px, W, H, xs + dx, int(top.get(xs + dx, fy)) - 2, M_SPEC, a255)
    if s > 0.5:                                                                                  # drops that landed round it
        for i in range(4):
            sg = 1.0 if i % 2 else -1.0
            xd = int(x0 + sg * A * rnd.uniform(1.18, 1.75))
            for (dx, dy, tone) in ((-1, 0, M_RIM), (1, 0, M_RIM), (0, 0, MUCUS_PAL['m']), (0, -1, MUCUS_PAL['l']), (-1, -1, M_RIM), (1, -1, M_RIM), (0, -2, M_RIM)):
                _put(px, W, H, xd + dx, int(fy) - 1 + dy, tone, a255)
    if age < 0.40:                                                                               # the drops it threw up as it landed: low and wide, never a jet
        for i in range(6):
            sg = -1.0 if i % 2 == 0 else 1.0
            vx = sg * (40.0 + 28.0 * ((seed + i * 3) % 5))
            vy = 150.0 + 22.0 * ((seed * 2 + i * 5) % 6)
            h = vy * age - 0.5 * G_DESIGN * age * age
            if h > 0.4:
                _bead(px, W, H, x0 + vx * age, fy - B - h, 1.0 + 0.2 * (i % 3))


def lay_splats(im, k, off=0.0):
    px = im.load()
    W, H = im.size
    for (x, r, age, seed) in SPLATS:
        _puddle(px, W, H, (x + off) * k, H - 1.0, r * k, age, seed)


def volley(origin, fan, k, gy, t_fl):
    """The big plant's globs `t_fl` seconds after they left the bud (`origin`, design px): each is a clot of mucus in the air or, once it has come down, the puddle it left on the floor."""
    h0 = (gy - origin[1]) * k
    for i, (vx, vy, r_) in enumerate(fan):
        t_land = (vy + math.sqrt(vy * vy + 2.0 * G_DESIGN * h0)) / G_DESIGN
        if t_fl < t_land:
            x, y, _ = throw(origin, vx, vy, t_fl, k)
            MUCUS.append((x, y, r_, i + 1, t_fl, min(1.0, max(0.0, (math.hypot(x - origin[0], y - origin[1]) - 0.8 * r_) / (1.6 * r_)))))
        else:
            SPLATS.append((origin[0] + vx * t_land / k, r_, t_fl - t_land, i + 1))


# ============================================================================================================================================================ A: THE BULB (big, rooted)
U_A = 1.25
TILT_A = 0.40                                                                           # how far the crown is tipped toward us: enough to see into the bowl
A_CTRL = ((-1.0, 8.0), (-0.85, 17.0), (-0.6, 23.0), (-0.3, 25.5), (0.0, 24.0), (0.3, 20.0), (0.6, 16.0), (0.85, 14.0), (1.0, 13.5))
PROF_A = profile([(s_, r_ * U_A) for s_, r_ in A_CTRL])
OUTER_A = ((0.25, 31.0, 13.5, 0.00), (1.30, 27.0, 12.5, 0.08), (2.35, 34.0, 14.5, -0.06), (3.40, 29.0, 13.0, 0.10), (4.30, 33.0, 14.0, -0.02), (5.30, 26.0, 12.0, 0.06))
INNER_A = ((0.80, 17.0, 7.6), (2.50, 14.0, 6.6), (3.85, 19.0, 7.8), (5.30, 13.0, 6.2))
ROOTS_A = (
    # (longitude on the bulb's lower belly, axial s, x of the tip from the bulb, tip height above the floor, how far it arches, width at the bulb, at the tip, near?)
    (-2.35, -0.68, -40.0, 0.5, 5.0, 8.0, 1.2, False), (-0.75, -0.70, 38.0, 0.5, 5.0, 7.6, 1.2, False), (-1.55, -0.80, -14.0, 1.0, 2.5, 5.6, 1.0, False),
    (2.30, -0.62, -52.0, 0.5, 9.0, 9.6, 1.2, True), (0.80, -0.60, 54.0, 0.5, 9.0, 9.2, 1.2, True), (1.30, -0.80, 25.0, 1.5, 3.0, 6.8, 1.0, True), (1.95, -0.78, -24.0, 1.5, 3.5, 6.8, 1.0, True),
)
SLABS_A = ((-60.0, -5.0, 20.0, 11.0, -0.50), (-38.0, -2.0, 17.0, 8.0, -0.22), (42.0, -5.0, 20.0, 11.0, 0.46), (24.0, -2.0, 15.0, 7.0, 0.20))
FAN_A = ((-150.0, 330.0, 3.5), (-52.0, 420.0, 4.1), (60.0, 395.0, 3.7), (155.0, 318.0, 3.4))      # (vx, vy, radius): a fan of four lobbed up and out, drawn px / s
WALL_VINES_A = (
    # base x offset, base height, then the path as (dx, dy up) from the base, width, phase, which way the first leaf hangs
    (-36.0, 6.0, ((0, 0), (-9, 14), (-2, 30), (-14, 46), (-5, 66), (-15, 84), (-9, 104)), 3.0, 0.0, 1.0),
    (32.0, 6.0, ((0, 0), (10, 12), (3, 30), (15, 44), (6, 62), (17, 80), (9, 100)), 2.8, 0.4, -1.0),
    (-14.0, 8.0, ((0, 0), (-4, 18), (3, 34), (-3, 52), (4, 70)), 2.2, 0.8, -1.0),
)


def a_state(ph, pulse, walking, fr):
    """The rooted bulb's state: how open the crown is, how swollen the belly, how stretched, how lit, and a clock.  `walking` means ALERT here (it has noticed you: the crown lifts and flutters, the belly
    swells a little, the light comes up) - it never walks."""
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    if a is None:
        o = 0.58 + 0.05 * sw
        swell = 1.0 + 0.030 * sw
        squash = 1.0 + 0.012 * sw
        if walking:
            o = 0.78 + 0.10 * math.sin(6 * math.pi * ph + 1.0)
            swell = 1.05 + 0.025 * math.sin(4 * math.pi * ph)
            squash = 0.985
            fill = min(1.0, 0.82 + 0.10 * math.sin(4 * math.pi * ph))
    elif a < 0:
        o = lerp(0.58, 0.14, wind)
        swell = 1.0 + 0.22 * wind
        squash = 1.0 - 0.12 * wind
    else:
        o = lerp(0.58, 1.0, min(1.0, strike * 1.6))
        swell = 1.0 + 0.22 * (1.0 - strike) - 0.04 * strike
        squash = 1.0 - 0.12 * (1.0 - strike) + 0.10 * strike
    return a, t, wind, strike, o, swell, squash, fill


def bulb_a_big(c, ph, pulse, walking, fr):
    a, t, wind, strike, o, swell, squash, fill = a_state(ph, pulse, walking, fr)
    K = C.K
    gy = D.ground()
    cx = 68.0
    half = 22.5 * U_A
    cy = gy - 24.0 * U_A
    lean = 0.10 + 0.03 * math.sin(2 * math.pi * t) + 0.05 * strike
    del LAMPS[:]
    frame = body_frame(cx, cy, 0.0, TILT_A, half, PROF_A, swell, squash, lean)

    # the vines on the wall behind
    for (bx, bh, path, w, ph_, flip) in (WALL_VINES_A if VINES[0] else ()):
        pts = [(cx + bx + dx, gy - bh - dy) for (dx, dy) in path]
        vine(c, pts, w, STEM, leaf_gap=10.0, leaf_len=12.0, t=t, ph=ph_, sway=(4.2 if walking else 2.4), seed=int(bx) + 7, flip=flip, dead=0.22, thorn_gap=11.0)

    def roots(near):
        for i, (phi0, s0, dx, dyt, lift, w0, w1, nr) in enumerate(ROOTS_A):
            if nr != near:
                continue
            p0 = surf(frame, s0, phi0, 0.92)
            tip_x = cx + dx * (1.0 + 0.025 * math.sin(2 * math.pi * (t + i * 0.2)))
            tip_y = gy - dyt
            dirx = 1.0 if dx > 0 else -1.0
            ctrl = [(p0[0], p0[1]), (p0[0] + dirx * 10.0, p0[1] + 12.0), (tip_x - dirx * 20.0, gy - lift - 4.0 + (1.6 * math.sin(2 * math.pi * (t + i * 0.3)) if walking else 0.0)), (tip_x, tip_y)]
            pts = [bez3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], q / 24.0) for q in range(25)]
            tone = ROOT if near else ROOT_FAR
            pts = paint_root(c, pts, w0, w1, tone, fib=i + 1, seed=i + 1)
            root_hairs(c, pts, 4 if near else 3, 11.0, tone, seed=i + 40, t=t)

    roots(False)
    for (sx, sy, sw_, sh_, st_) in SLABS_A:
        slab(c, cx + sx, gy + sy, sw_, sh_, st_)
        chips(c, cx + sx + sw_ * 0.5, gy - 0.5, sw_ * 0.7, 4, seed=int(sx))
    petals = []
    sway = 1.6 if walking else 1.0
    for i, (th, ln, wd, oo) in enumerate(OUTER_A):
        front = max(0.0, math.sin(th) - 0.2)                                            # the petals on the near side are short and lie flatter, so the bowl is open to us
        oi = max(0.0, min(1.0, o + oo + 0.30 * front * (0.4 + 0.6 * o) + 0.05 * math.sin(2 * math.pi * (t + i * 0.31)) * sway))
        pts, nzs, wf = petal3(frame, th, ln * (0.92 + 0.08 * swell) * (1.0 - 0.38 * front), oi, 0.0)
        petals.append((pts[0][2], pts, nzs, wf, wd))
    for i, (th, ln, wd) in enumerate(INNER_A):
        oi = max(0.0, min(1.0, o * 0.45 + 0.04 + 0.04 * math.sin(2 * math.pi * (t + i * 0.43))))
        pts, nzs, wf = petal3(frame, th, ln, oi, 0.0)
        petals.append((pts[0][2] - 0.001, pts, nzs, wf, wd))
    far = sorted([p for p in petals if p[0] < frame['top3'][2]], key=lambda p: p[0])
    near = sorted([p for p in petals if p[0] >= frame['top3'][2]], key=lambda p: p[0])
    for (z, pts, nzs, wf, wd) in far:
        paint_petal(c, pts, nzs, wf, wd, shade_far=True)
    lathe(c, cx, cy, 0.0, TILT_A, half, PROF_A, BULB_A, K, rib=(11, 0.045, 0.22, 0.0), swell=swell, squash=squash, seed=3, clip_y=int(gy * K), fill=fill, lean=lean, lump=0.04,
          veins=(None, 5, 0.030), fiss=(9, 0.03), fiss_fill=fill, marble=(BULB_A2, 21, 0.38), cap_t=t)
    blob(c, cx, gy - 2.0, 36.0, 5.5, SOIL, wet=False)
    wrap_vine(c, frame, -0.82, 0.62, -0.9, 0.80, 3.4, t, 0.0, seed=4, leaf_gap=13.0, leaf_len=12.5, dead=0.2, thorn_gap=9.0)
    wrap_vine(c, frame, -0.78, 0.35, 1.9, -0.70, 3.0, t, 0.5, seed=9, leaf_gap=14.0, leaf_len=11.0, dead=0.3, thorn_gap=10.0)
    for (z, pts, nzs, wf, wd) in near:
        paint_petal(c, pts, nzs, wf, wd)
    roots(True)
    lamp(frame['top'][0], frame['top'][1] - 2.0, 44.0, 0.20 + 0.66 * fill)
    RELEASE['bulb'] = (frame['top'][0], frame['top'][1] - 3.0, gy, K, cx)
    if a is not None and a > 0:
        t_fl = FLIGHT[0] if FLIGHT[0] is not None else 0.20
        for (vx, vy, r_) in FAN_A:
            x, y, ang = throw(RELEASE['bulb'], vx, vy, t_fl, K)
            glob(x, y, r_, ang, 1)


# ============================================================================================================================================================ legs
def knee_up(hip, foot, l1, l2, out=1.0):
    """The knee of a two-bone leg from `hip` to `foot` (lengths l1, l2): of the two ways to bend it, the HIGHER one - a spider's arch."""
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    full = math.hypot(dx, dy) or 1.0
    d = max(abs(l1 - l2) + 0.01, min(full, l1 + l2 - 0.01))
    ux, uy = dx / full, dy / full
    a_ = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
    h = math.sqrt(max(0.0, l1 * l1 - a_ * a_))
    k1 = (hip[0] + ux * a_ - uy * h, hip[1] + uy * a_ + ux * h)
    k2 = (hip[0] + ux * a_ + uy * h, hip[1] + uy * a_ - ux * h)
    return k1 if (k1[1] - k2[1]) * 1.0 + out * 0.0 < 0 else k2


def stride_foot(q, home, stride, lift, gy):
    """A foot on the floor: it slides back through the stance (the first half of the cycle) and swings forward in an arc."""
    q %= 1.0
    if q < 0.5:
        return (home + stride * (0.5 - 2.0 * q), gy)
    u = (q - 0.5) / 0.5
    return (home - stride * 0.5 + stride * u, gy - lift * math.sin(math.pi * u))


def woody_leg(c, hip, foot, l1, l2, far, w=3.0, leaf=True, seed=1):
    """One leg: a jointed cane of wood (growth.py's WOOD) with a bow in each segment, thick at the hip and fine at the foot, bark fibres, a thorn or two on the femur, a knuckle at the knee with a leaf
    sprouting from it, and three root-hairs gripping at the foot."""
    tone = WOOD_FAR if far else WOOD
    kn = knee_up(hip, foot, l1, l2)

    def seg(a_, b_, w0, w1, bow, fib):
        mx, my = (a_[0] + b_[0]) * 0.5, (a_[1] + b_[1]) * 0.5
        dx, dy = b_[0] - a_[0], b_[1] - a_[1]
        ln = math.hypot(dx, dy) or 1.0
        mid = (mx + dy / ln * bow, my - dx / ln * bow)
        pts = [bez3(a_, (a_[0] + (mid[0] - a_[0]) * 1.2, a_[1] + (mid[1] - a_[1]) * 1.2), (b_[0] + (mid[0] - b_[0]) * 1.2, b_[1] + (mid[1] - b_[1]) * 1.2), b_, q / 10.0) for q in range(11)]
        strand(c, pts, w0, w1, tone, twist=False, edge=True, fib=fib, taper=0.8)
        return pts

    fem = seg(hip, kn, w, w * 0.72, -1.6, seed)
    seg(kn, foot, w * 0.74, w * 0.46, 1.2, seed + 2)
    blob(c, kn[0], kn[1], w * 0.68, w * 0.60, tone, wet=False)
    if not far:
        for tq in (0.35, 0.65):                                                                  # thorns on the femur, pointing away from the body
            i = int(tq * 10)
            x0, y0 = fem[i]
            nx_, ny_ = (fem[i + 1][1] - fem[i - 1][1]), -(fem[i + 1][0] - fem[i - 1][0])
            nl = math.hypot(nx_, ny_) or 1.0
            sgn = -1.0 if ny_ > 0 else 1.0
            strand(c, [(x0, y0), (x0 + sgn * nx_ / nl * 1.6, y0 + sgn * ny_ / nl * 1.6), (x0 + sgn * nx_ / nl * 3.2, y0 + sgn * ny_ / nl * 3.2)], 1.7, 0.2, THORN, twist=False, edge=True, cap0=False)
        for dx in (-2.4, 0.2, 2.6):
            strand(c, [foot, (foot[0] + dx * 0.6, foot[1] + 0.2), (foot[0] + dx, foot[1] + 0.6)], 1.3, 0.3, tone, twist=False, edge=False, cap0=False)
    if leaf and not far:
        sg = 1 if kn[0] > hip[0] else -1
        pts_l = leaf_pts((kn[0], kn[1] - 0.6), -math.pi / 2 + sg * 0.9, 6.0, 0.4 * sg, n=7, droop=1.6)
        blade(c, pts_l, leaf_ws(7, 3.6, peak=0.30, base=0.5), (LEAF, LEAF_MID), veins=False)


# ============================================================================================================================================================ A: THE BULB (small, walking)
U_W = 0.50
PET_W = 0.45                                                                            # the walker's petals: the big one's, scaled to its bulb (a petal is about one belly radius long)
PROF_AW = profile([(s_, r_ * U_W) for s_, r_ in A_CTRL])
TILT_W = 0.60                                                                           # the crown turns toward us as well as forward: seen edge-on its bowl is a slit
LEGS_W = (
    # (far?, hip x from the body, foot's home x from the body, gait group)
    (True, 5.0, 15.0, 1), (True, -4.0, -4.0, 0), (True, -10.0, -23.0, 1),
    (False, 8.0, 21.0, 0), (False, -1.0, 4.0, 1), (False, -8.0, -19.0, 0),
)
ROOT_TAIL_W = ((-0.2, 36.0, 4.6), (1.0, 30.0, 4.0), (-1.2, 25.0, 3.2))             # (longitude on the base, length, width): the roots it pulled out of the floor, dragging behind


def w_state(ph, pulse, walking, fr):
    """The walker's state: the body's angle (crown turned this far from upright), how open the crown, how swollen the belly, how lit, how high on its legs, and the stride."""
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    ang = 1.20 + 0.025 * sw
    o = 0.55 + 0.05 * sw
    swell = 1.0 + 0.03 * sw
    rise = 0.0
    stride = 0.0
    if a is None:
        if walking:
            ang = 1.20 + 0.05 * math.sin(4 * math.pi * ph)
            stride = 9.0
            swell = 1.0 + 0.02 * math.sin(4 * math.pi * ph)
            o = 0.58 + 0.05 * math.sin(2 * math.pi * ph)
            fill = 0.55
    elif a < 0:
        ang = lerp(1.20, 0.74, wind)
        o = lerp(0.55, 0.14, wind)
        swell = 1.0 + 0.20 * wind
        rise = 3.0 * wind
    else:
        ang = lerp(1.20, 1.42, strike)
        o = lerp(0.55, 1.0, min(1.0, strike * 1.6))
        swell = 1.0 + 0.20 * (1.0 - strike)
        rise = -2.2 * strike + 3.0 * (1.0 - strike)
    return a, t, wind, strike, ang, o, swell, rise, stride, fill, bob


def bulb_a_small(c, ph, pulse, walking, fr):
    a, t, wind, strike, ang, o, swell, rise, stride, fill, bob = w_state(ph, pulse, walking, fr)
    K = C.K
    gy = D.ground()
    cx = 46.0
    cy = gy - 16.5 - rise - (0.9 * abs(math.sin(2 * math.pi * ph)) if walking and a is None else 0.45 * bob)
    half = 22.5 * U_W
    del LAMPS[:]
    frame = body_frame(cx, cy, ang, TILT_W, half, PROF_AW, swell, 1.0, 0.08)

    def legs(far):
        for i, (fr_, hx, fx, grp) in enumerate(LEGS_W):
            if fr_ != far:
                continue
            hip = (cx + hx * 0.85, cy + 9.5)
            q = ph * 1.0 + grp * 0.5
            foot = stride_foot(q, cx + fx, stride, 6.0, gy) if stride else (cx + fx, gy)
            woody_leg(c, hip, foot, 13.5, 16.5, far, w=3.2 if not far else 2.8, seed=i + 1)

    legs(True)
    legs(False)
    # the roots it pulled out of the floor drag from the BACK of the bulb along the floor behind it (never between the legs)
    for i, (phi, ln, w) in enumerate(ROOT_TAIL_W):
        p0 = surf(frame, -0.97, phi, 0.7)
        sw_ = math.sin(2 * math.pi * (t * (2.0 if walking and a is None else 1.0) - i * 0.19))
        e = (p0[0] - ln, gy - 0.8)
        ctrl = [(p0[0], p0[1]), (p0[0] - ln * 0.25, p0[1] + 6.0 + 2.0 * sw_), (p0[0] - ln * 0.6, gy - 4.0 - 2.5 * sw_ - 1.5 * i), e]
        pts = [bez3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], q / 18.0) for q in range(19)]
        tone = ROOT_FAR if i % 2 else ROOT
        pts = paint_root(c, pts, w, 0.7, tone, fib=i + 3, seed=i + 2)
        root_hairs(c, pts, 3, 6.0, tone, seed=i + 60, t=t)
    petals = []
    for i, (th, ln, wd, oo) in enumerate(OUTER_A):
        front = max(0.0, math.sin(th) - 0.2)
        oi = max(0.0, min(1.0, o + oo + 0.30 * front * (0.4 + 0.6 * o) + 0.05 * math.sin(2 * math.pi * (t + i * 0.31))))
        pts, nzs, wf = petal3(frame, th, ln * PET_W * (0.92 + 0.08 * swell) * (1.0 - 0.38 * front), oi, 0.0, n=12)
        petals.append((pts[0][2], pts, nzs, wf, wd * PET_W * 1.25))
    for i, (th, ln, wd) in enumerate(INNER_A):
        oi = max(0.0, min(1.0, o * 0.45 + 0.04 + 0.04 * math.sin(2 * math.pi * (t + i * 0.43))))
        pts, nzs, wf = petal3(frame, th, ln * PET_W, oi, 0.0, n=12)
        petals.append((pts[0][2] - 0.001, pts, nzs, wf, wd * PET_W * 1.25))
    ztop = frame['top3'][2]
    for (z, pts, nzs, wf, wd) in sorted([p for p in petals if p[0] < ztop], key=lambda p: p[0]):
        paint_petal(c, pts, nzs, wf, wd, shade_far=True)
    lathe(c, cx, cy, ang, TILT_W, half, PROF_AW, BULB_A, K, rib=(11, 0.05, 0.22, 0.0), swell=swell, seed=3, fill=fill, lean=0.08, lump=0.04,
          veins=(None, 5, 0.034), fiss=None, fiss_fill=fill, marble=(BULB_A2, 21, 0.38), cap_dim=False, cap_t=t)
    wrap_vine(c, frame, -0.80, 0.55, -0.9, 0.9, 1.8, t, 0.0, seed=4, leaf_gap=8.0, leaf_len=6.0, dead=0.2, thorn_gap=7.0)
    for (z, pts, nzs, wf, wd) in sorted([p for p in petals if p[0] >= ztop], key=lambda p: p[0]):
        paint_petal(c, pts, nzs, wf, wd)
    lamp(frame['top'][0], frame['top'][1], 20.0, 0.20 + 0.66 * fill)
    RELEASE['bulbw'] = (frame['top'][0] + 3.0, frame['top'][1] - 1.0, gy, K, cx)
    if a is not None and a > 0:
        t_fl = FLIGHT[0] if FLIGHT[0] is not None else 0.14
        x, y = spit(RELEASE['bulbw'], t_fl, K)
        glob(x, y, 3.4, 0.0, 2)


# ============================================================================================================================================================ B: THE POD (a husk bulb whose top is a closed bud)
U_B = 1.10
B_CTRL = ((-1.0, 8.0), (-0.85, 17.0), (-0.55, 25.0), (-0.15, 29.0), (0.25, 27.0), (0.60, 20.0), (0.85, 14.5), (1.0, 12.0))          # a garlic bulb: fat in the belly, drawn in toward the neck
PROF_B = profile([(s_, r_ * U_B) for s_, r_ in B_CTRL])
TILT_B = 0.40
HALF_B = 19.5
PETAL_TONES_B = dict(out=(SHEATH_B, SHEATH_B_MID), out_far=(SHEATH_B_MID, SHEATH_B_FAR), inn=(LEAF_IN, LEAF_IN_FAR))
def arm_tones(arm):
    """The bud's sheaths at `arm`: dry olive-brown at rest, the leaf green of the armed bulb when it fires (the inside stays lime: it is lit by the acid either way)."""
    return dict(out=(mix_pal(SHEATH_B, LEAF, arm), mix_pal(SHEATH_B_MID, LEAF_MID, arm)), out_far=(mix_pal(SHEATH_B_MID, LEAF_MID, arm), mix_pal(SHEATH_B_FAR, LEAF_FAR, arm)),
                inn=(LEAF_IN, LEAF_IN_FAR))


SEPALS_B = ((0.10, 1.00, 16.0, 0.00), (0.98, 0.92, 15.0, 0.03), (1.88, 1.04, 16.0, -0.02), (2.78, 0.95, 15.5, 0.03), (3.68, 1.03, 16.0, -0.02), (4.58, 0.93, 15.0, 0.02), (5.48, 1.00, 15.5, 0.00))   # (azimuth, length x, width, open +/-)
INNER_B = ((0.70, 17.0, 6.6), (2.60, 14.0, 6.0), (4.00, 18.0, 6.6), (5.60, 12.0, 5.6))
SEP_LEN = 28.0
MARB_B = (47, 0.25, 6)                                                               # (seed, level, octaves) of the wine streaks
CLOSE_BEND = -2.0                                                                    # how far a closed sepal's tip is turned in over the bud (radians, on top of its opening)
FLAPS_B = ((1.40, -0.10, 13.0, 6.0), (0.62, 0.22, 11.0, 5.2), (2.40, -0.32, 12.0, 5.6), (1.95, 0.34, 9.5, 4.6), (0.15, -0.45, 10.0, 5.0))   # (longitude, axial position, length, width): husk peeling off the belly
COLLAR_B = (
    # (side, tip distance from the bulb, rise of the tip, length, width, near?)  broad leaves lying round its foot, and two rising behind it
    (-1, 46.0, 4.0, 38.0, 16.0, True), (1, 50.0, 5.0, 40.0, 17.0, True), (-1, 30.0, 1.0, 26.0, 13.0, True), (1, 28.0, 1.5, 26.0, 13.0, True),
    (-1, 44.0, 26.0, 42.0, 16.0, False), (1, 46.0, 30.0, 44.0, 17.0, False), (-1, 20.0, 40.0, 40.0, 15.0, False), (1, 18.0, 36.0, 38.0, 15.0, False),
)
ROOTS_B = (
    (-2.35, -0.62, -34.0, 0.5, 5.0, 11.0, 1.4, False), (-0.75, -0.66, 36.0, 0.5, 5.0, 10.4, 1.4, False),
    (2.35, -0.56, -44.0, 0.5, 8.0, 12.4, 1.4, True), (0.80, -0.54, 46.0, 0.5, 8.0, 12.0, 1.4, True), (1.45, -0.78, 18.0, 1.5, 3.0, 8.0, 1.2, True),
)
SLABS_B = ((-58.0, -5.0, 18.0, 10.0, -0.46), (44.0, -5.0, 18.0, 10.0, 0.42))
FAN_B = ((-300.0, 300.0, 5.6), (-167.0, 395.0, 6.2), (160.0, 388.0, 6.0), (286.0, 306.0, 5.8))      # (vx, vy, radius in design px): FOUR heavy clots of mucus lobbed up and out, an outer flat one and an inner high one each side (drawn px / s)
# Round 51e (the game's fan): they come down 176 and 115 px to the left of the body's centre and 115 and 176 to the right (the bud is 3.2 px right of centre). The first drawing's fan (-262 / -140 / 136 / 258) came down at -153 / -96 / +99 / +160,
# which put the inner pair's hit zone inside the Bulb's own melee reach: a player a few px off its body was under a glob. Widened so the pocket against the body (+-72 px) is really safe and the ring a player must cross is 73-197 px out;
# the glob sprites do not depend on it (they are drawn by radius), only the flight does (scripts/enemy_zombie_bulb.gd FAN, tests/bulb_test.gd).


ARM = [True]                                                                          # False draws the husk bulb as first designed (B): never armed, always ivory


def arm_of(a, wind, strike):
    """How far the bulb has turned from a husk (0) to the ARMED bulb (1): ivory to plum, the sheaths green, the cracks lit.  It is the ivory husk asleep, idle, alert AND walking (the owner, round 50z:
    "sleeping, moving, idle, just not attack"); only an attack changes it - winding up it floods in, it holds through the spit and fades back as the bud closes."""
    if not ARM[0] or a is None:
        return 0.0
    if a < 0:
        return wind
    return min(1.0, strike / 0.4)


def b_state(ph, pulse, walking, fr):
    """The husk bulb's state: how far its bud is open (0 shut .. 1 flung open), how tightly the shut sepals are turned in, how swollen the belly, how stretched, how lit.  `walking` means ALERT (it never walks)."""
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    if a is None:
        o = 0.25 + 0.02 * sw
        close = 1.0
        swell = 1.0 + 0.03 * sw
        squash = 1.0 + 0.012 * sw
        if walking:                                                                                   # alert: still the ivory husk (cracks dark, no colour), the bud lifting a little and the belly breathing slowly
            o = 0.30 + 0.04 * math.sin(6 * math.pi * ph + 1.0)
            close = 0.92
            swell = 1.04 + 0.02 * math.sin(4 * math.pi * ph)
            squash = 0.99
            fill = 0.52 + 0.06 * math.sin(4 * math.pi * ph)
    elif a < 0:
        o = lerp(0.25, 0.10, wind)
        close = 1.0
        swell = 1.0 + 0.22 * wind
        squash = 1.0 - 0.12 * wind
    else:
        k = min(1.0, strike * 1.7)
        o = lerp(0.25, 1.0, k)
        close = 1.0 - k
        swell = 1.0 + 0.22 * (1.0 - strike) - 0.04 * strike
        squash = 1.0 - 0.12 * (1.0 - strike) + 0.10 * strike
    return a, t, wind, strike, o, close, swell, squash, fill


def bud_petals(frame, o, close, ln, wsc, swell, t, sway, n, cb=None):
    """The bud's sepals as 3D curves: [(z of the base, points, face normals, width factor, width)] - closed they bulge out and turn in over the top; open they are flung back and the short inner leaves show."""
    out = []
    for i, (th, lf, wd, oo) in enumerate(SEPALS_B):
        oi = max(0.0, min(1.0, o + oo + 0.04 * math.sin(2 * math.pi * (t + i * 0.31)) * sway))
        pts, nzs, wf = petal3(frame, th, ln * lf * (0.92 + 0.08 * swell), oi, (CLOSE_BEND if cb is None else cb) * close, n=n)
        out.append((pts[0][2], pts, nzs, wf, wd * wsc))
    inner = max(0.0, min(1.0, (o - 0.45) / 0.40))
    if inner > 0.05:
        for i, (th, l_, wd) in enumerate(INNER_B):
            oi = max(0.0, min(1.0, o * 0.45 + 0.04 + 0.04 * math.sin(2 * math.pi * (t + i * 0.43))))
            pts, nzs, wf = petal3(frame, th, l_ * ln / SEP_LEN * inner, oi, 0.0, n=n)
            out.append((pts[0][2] - 0.001, pts, nzs, wf, wd * wsc * (0.5 + 0.5 * inner)))
    return out


def paint_bud(c, petals, ztop, near, tones=PETAL_TONES_B):
    """The sepals behind the bulb (near=False, in shade) or in front of it (near=True), far to near."""
    sel = [p for p in petals if (p[0] >= ztop) == near]
    for (z, pts, nzs, wf, wd) in sorted(sel, key=lambda p: p[0]):
        paint_petal(c, pts, nzs, wf, wd, shade_far=not near, tones=tones, pk=0.46)


def cracks(c, frame, seed, fill, n=7, width=1.0, arm=0.0):
    """Splits in the husk, drawn as LINES on the surface (a noise contour breaks into dashes): each starts under the shoulder on the side we see, runs down the belly with a wobble and forks once.  Dark inside until
    the bulb is charged (`fill` above 0.62, the same line the lathe's cracks use), then lit with the acid.  Painted only onto what is already the body."""
    K = C.K
    rnd = random.Random(seed)
    lit = fill > 0.62
    if lit:
        core, rim = (ACID['ll'] if fill > 0.80 else ACID['l']), ACID['m']
    elif arm > 0.5:                                                                                  # armed but spent (it has just spat): embers on the plum
        core, rim = ACID_DIM['d'], ACID_DIM['dd']
    else:
        core, rim = WINE_B['dd'], WINE_B['d']

    def paint(pts_xy):
        for i in range(len(pts_xy) - 1):
            (x0, y0), (x1, y1) = pts_xy[i], pts_xy[i + 1]
            steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * K * 2.0))
            for q in range(steps + 1):
                X, Y = int((x0 + (x1 - x0) * q / steps) * K), int((y0 + (y1 - y0) * q / steps) * K)
                for (dx, dy, col) in ((0, 0, core), (1, 0, rim), (0, 1, rim)) if width > 0.7 else ((0, 0, core),):
                    xx, yy = X + dx, Y + dy
                    if 0 <= xx < P.CW and 0 <= yy < P.CH and c.px[xx, yy][3] > 0 and (dx == 0 and dy == 0 or tuple(c.px[xx, yy][:3]) != tuple(core)):
                        c.raw(xx, yy, col)

    def run(s0, phi0, steps, drift):
        pts, s_, phi = [], s0, phi0
        for _ in range(steps):
            if math.sin(phi) < 0.10:
                break
            p3 = surf(frame, s_, phi, 1.0)
            pts.append((p3[0], p3[1]))
            s_ -= 0.065 + rnd.uniform(0.0, 0.035)
            phi += drift + rnd.uniform(-0.09, 0.09)
        return pts, s_, phi

    for i in range(n):
        s0 = rnd.uniform(0.35, 0.62)
        phi0 = 0.35 + (2.45 * (i + rnd.uniform(0.1, 0.9)) / n)
        pts, s_, phi = run(s0, phi0, rnd.randint(9, 14), rnd.uniform(-0.05, 0.05))
        paint(pts)
        if len(pts) > 6:                                                                              # a fork off the middle of it
            k = len(pts) // 2
            sub, _, _ = run(s0 - 0.07 * k, phi0 + 0.2 * (1 if i % 2 else -1), rnd.randint(4, 7), 0.16 * (1 if i % 2 else -1))
            paint(sub)


def husk_flaps(c, frame, wsc, t, only_near=True, tone=(HUSK_D, HUSK_D)):
    """Papery husk peeling off the belly: a few curled flaps lying out from the skin on the side we see."""
    for i, (phi, s_, ln, wd) in enumerate(FLAPS_B):
        if only_near and math.sin(phi) < 0.15:
            continue
        p0 = surf(frame, s_, phi, 0.98)
        p1 = surf(frame, s_, phi, 1.30)
        rx, ry = p1[0] - p0[0], p1[1] - p0[1]
        base = math.atan2(ry, rx) if math.hypot(rx, ry) > 0.2 else (1.2 if math.cos(phi) > 0 else math.pi - 1.2)
        sg = 1.0 if math.cos(phi) >= 0 else -1.0
        sway = 0.06 * math.sin(2 * math.pi * (t + i * 0.23))
        pts_l = leaf_pts((p0[0], p0[1]), base * 0.6 + (1.25 if sg > 0 else math.pi - 1.25) * 0.4 + sway, ln * wsc, -sg * 0.9, n=9, droop=1.5 * wsc)
        blade(c, pts_l, leaf_ws(9, wd * wsc, peak=0.5, base=0.7), tone, veins=False, side=sg, grad=0)


def pod_b_big(c, ph, pulse, walking, fr):
    a, t, wind, strike, o, close, swell, squash, fill = b_state(ph, pulse, walking, fr)
    arm = arm_of(a, wind, strike)
    tones = arm_tones(arm)
    flush = (BULB_A, BULB_A2, 71, 1.01 - 2.02 * arm) if arm > 0.0 else None
    hk = mix_pal(HUSK_D, HUSK_A, arm)
    K = C.K
    gy = D.ground()
    cx = 68.0
    half = HALF_B * U_B
    cy = gy - 21.0 * U_B
    lean = 0.04 + 0.02 * math.sin(2 * math.pi * t)
    del LAMPS[:]
    frame = body_frame(cx, cy, 0.0, TILT_B, half, PROF_B, swell, squash, lean)

    for (bx, bh, path, w, ph_, flip) in (WALL_VINES_A if VINES[0] else ()):
        pts = [(cx + bx * 1.05 + dx, gy - bh - dy * 0.9) for (dx, dy) in path]
        vine(c, pts, w * 1.15, STEM, leaf_gap=11.0, leaf_len=13.0, t=t, ph=ph_, sway=(4.0 if walking else 2.2), seed=int(bx) + 17, flip=flip, dead=0.15, thorn_gap=7.0)

    def roots(near):
        for i, (phi0, s0, dx, dyt, lift, w0, w1, nr) in enumerate(ROOTS_B):
            if nr != near:
                continue
            p0 = surf(frame, s0, phi0, 0.92)
            tip_x = cx + dx * (1.0 + 0.02 * math.sin(2 * math.pi * (t + i * 0.2)))
            dirx = 1.0 if dx > 0 else -1.0
            ctrl = [(p0[0], p0[1]), (p0[0] + dirx * 8.0, p0[1] + 9.0), (tip_x - dirx * 16.0, gy - lift - 3.0), (tip_x, gy - dyt)]
            pts = [bez3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], q / 22.0) for q in range(23)]
            tone = BARK if near else ROOT_FAR
            pts = paint_root(c, pts, w0, w1, tone, fib=i + 5, seed=i + 11)
            root_hairs(c, pts, 3, 9.0, tone, seed=i + 80, t=t)

    def collar(near):
        for i, (sd, dist, rise, ln, wd, nr) in enumerate(COLLAR_B):
            if nr != near:
                continue
            base = (cx + sd * 12.0, gy - 5.0 - (0 if near else 18.0))
            ang = (-0.10 - rise / ln * 0.9) if sd > 0 else (math.pi + 0.10 + rise / ln * 0.9)
            sway_ = 0.05 * math.sin(2 * math.pi * (t + i * 0.27)) * (2.0 if walking else 1.0)
            pts_l = leaf_pts(base, ang + sd * sway_, ln, sd * -0.5 - 0.15 * sd * (1 if near else -1), n=14, droop=3.0 if near else 0.0)
            blade(c, pts_l, leaf_ws(14, wd, peak=0.40, base=0.28), (LEAF, LEAF_MID) if near else (LEAF_MID, LEAF_FAR), veins=True, vein_gap=4.0, side=float(sd), grad=1)

    roots(False)
    collar(False)
    for (sx, sy, sw_, sh_, st_) in SLABS_B:
        slab(c, cx + sx, gy + sy, sw_, sh_, st_)
        chips(c, cx + sx + sw_ * 0.5, gy - 0.5, sw_ * 0.7, 4, seed=int(sx) + 3)
    petals = bud_petals(frame, o, close, SEP_LEN, 1.0, swell, t, 1.6 if walking else 1.0, 14)
    ztop = frame['top3'][2]
    paint_bud(c, petals, ztop, False, tones)
    lathe(c, cx, cy, 0.0, TILT_B, half, PROF_B, BULB_B, K, rib=(12, 0.10, 0.23, 0.0), vbias=-0.20, swell=swell, squash=squash, seed=7, clip_y=int(gy * K), fill=fill, lean=lean, lump=0.05,
          veins=(None, 12, 0.020), fiss=None, fiss_fill=fill, marble=(WINE_B, MARB_B[0], MARB_B[1]), marble_n=MARB_B[2], fiss_dark=WINE_B, flush=flush, cap_dim=close > 0.5, cap_t=t)
    blob(c, cx, gy - 2.0, 40.0, 5.5, SOIL, wet=False)
    cracks(c, frame, 4, fill, n=8, width=1.0, arm=arm)
    husk_flaps(c, frame, 1.0, t, tone=(hk, hk))
    wrap_vine(c, frame, -0.80, 0.50, -0.9, 0.85, 3.2, t, 0.0, seed=14, leaf_gap=13.0, leaf_len=12.0, dead=0.25, thorn_gap=8.0)
    wrap_vine(c, frame, -0.75, 0.30, 1.9, -0.70, 2.8, t, 0.5, seed=19, leaf_gap=14.0, leaf_len=10.5, dead=0.30, thorn_gap=9.0)
    paint_bud(c, petals, ztop, True, tones)
    collar(True)
    roots(True)
    lamp(frame['top'][0], frame['top'][1] - 2.0, 40.0, 0.14 + 0.66 * fill)
    rel = (frame['top'][0], frame['top'][1] - 3.0, gy, K, cx)
    RELEASE['pod'] = rel
    if FLIGHT[0] is not None or (a is not None and a > 0):
        volley(ORIGIN[0] if ORIGIN[0] is not None else rel, FAN_B, K, gy, FLIGHT[0] if FLIGHT[0] is not None else 0.20)


# ============================================================================================================================================================ B: THE POD (small, walking)
U_BW = 0.50
LIFT_BW = 29.5                                                                       # the body's height above the floor, design px (round 50z: it was 19.5; the spit now leaves ABOVE a crouching player's head)
LEG_BW = (19.0, 22.0)                                                                # thigh and shin, design px (were 15.5 and 18.5: the legs grew with the body, so it is the same spider)
TILT_BW = 0.60
ANG_BW = (0.95, 0.60, 1.40)                                                          # the body's angle from upright: at rest, wound up (reared back), striking (the bud level)
CLOSE_BEND_W = -1.3
WSC_BW = 0.60
ROOT_TAIL_BW = ((-0.2, 28.0, 3.6), (1.0, 23.0, 3.2), (-1.2, 19.0, 2.6))             # shorter than the first walker's: the pod's body is wider, and the tail must not bury its legs
PROF_BW = profile([(s_, r_ * U_BW) for s_, r_ in B_CTRL])
SEP_LEN_W = 17.0


def bw_state(ph, pulse, walking, fr):
    """The walking pod's state: the body's angle (the bud turned this far from upright), how open the bud, how tight the shut sepals, how swollen the belly, how high on its legs, and the stride."""
    a, t, wind, strike, sw, bob, fill = XB.g3_state(ph, pulse, walking, fr)
    ang = ANG_BW[0] + 0.025 * sw
    o = 0.25 + 0.02 * sw
    close = 1.0
    swell = 1.0 + 0.03 * sw
    rise = 0.0
    stride = 0.0
    if a is None:
        if walking:
            ang = ANG_BW[0] + 0.05 * math.sin(4 * math.pi * ph)
            stride = 9.0
            swell = 1.0 + 0.02 * math.sin(4 * math.pi * ph)
            o = 0.30 + 0.05 * math.sin(2 * math.pi * ph)
            fill = 0.55
    elif a < 0:
        ang = lerp(ANG_BW[0], ANG_BW[1], wind)
        o = lerp(0.25, 0.10, wind)
        swell = 1.0 + 0.20 * wind
        rise = 3.0 * wind
    else:
        ang = lerp(ANG_BW[0], ANG_BW[2], strike)
        k = min(1.0, strike * 1.7)
        o = lerp(0.25, 1.0, k)
        close = 1.0 - k
        swell = 1.0 + 0.20 * (1.0 - strike)
        rise = -2.2 * strike + 3.0 * (1.0 - strike)
    return a, t, wind, strike, ang, o, close, swell, rise, stride, fill, bob


def pod_b_small(c, ph, pulse, walking, fr):
    a, t, wind, strike, ang, o, close, swell, rise, stride, fill, bob = bw_state(ph, pulse, walking, fr)
    arm = arm_of(a, wind, strike)
    tones = arm_tones(arm)
    flush = (BULB_A, BULB_A2, 71, 1.01 - 2.02 * arm) if arm > 0.0 else None
    hk = mix_pal(HUSK_D, HUSK_A, arm)
    K = C.K
    gy = D.ground()
    cx = 46.0
    cy = gy - LIFT_BW - rise - (0.9 * abs(math.sin(2 * math.pi * ph)) if walking and a is None else 0.45 * bob)
    half = HALF_B * U_BW
    del LAMPS[:]
    frame = body_frame(cx, cy, ang, TILT_BW, half, PROF_BW, swell, 1.0, 0.05)

    def legs(far):
        for i, (fr_, hx, fx, grp) in enumerate(LEGS_W):
            if fr_ != far:
                continue
            hip = (cx + hx * 0.85, cy + 9.0)
            q = ph * 1.0 + grp * 0.5
            foot = stride_foot(q, cx + fx, stride, 6.0, gy) if stride else (cx + fx, gy)
            woody_leg(c, hip, foot, LEG_BW[0], LEG_BW[1], far, w=3.2 if not far else 2.8, seed=i + 1)

    legs(True)
    legs(False)
    for i, (phi, ln, w) in enumerate(ROOT_TAIL_BW):                                           # the roots it pulled out of the floor drag from the BACK of the bulb along the floor behind it
        p0 = surf(frame, -0.97, phi, 0.7)
        sw_ = math.sin(2 * math.pi * (t * (2.0 if walking and a is None else 1.0) - i * 0.19))
        e = (p0[0] - ln, gy - 0.8)
        ctrl = [(p0[0], p0[1]), (p0[0] - ln * 0.25, p0[1] + 6.0 + 2.0 * sw_), (p0[0] - ln * 0.6, gy - 4.0 - 2.5 * sw_ - 1.5 * i), e]
        pts = [bez3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], q / 18.0) for q in range(19)]
        tone = ROOT_FAR if i % 2 else ROOT
        pts = paint_root(c, pts, w, 0.7, tone, fib=i + 3, seed=i + 2)
        root_hairs(c, pts, 3, 6.0, tone, seed=i + 60, t=t)
    petals = bud_petals(frame, o, close, SEP_LEN_W, WSC_BW, swell, t, 1.0, 11, CLOSE_BEND_W)
    ztop = frame['top3'][2]
    paint_bud(c, petals, ztop, False, tones)
    lathe(c, cx, cy, ang, TILT_BW, half, PROF_BW, BULB_B, K, rib=(12, 0.10, 0.23, 0.0), vbias=-0.20, swell=swell, seed=7, fill=fill, lean=0.05, lump=0.05,
          veins=(None, 12, 0.026), fiss=None, fiss_fill=fill, marble=(WINE_B, MARB_B[0], MARB_B[1]), marble_n=MARB_B[2], flush=flush, cap_dim=close > 0.5, cap_t=t)
    cracks(c, frame, 4, fill, n=4, width=0.6, arm=arm)
    husk_flaps(c, frame, 0.5, t, tone=(hk, hk))
    wrap_vine(c, frame, -0.80, 0.50, -0.9, 0.9, 1.8, t, 0.0, seed=14, leaf_gap=8.0, leaf_len=6.0, dead=0.25, thorn_gap=7.0)
    paint_bud(c, petals, ztop, True, tones)
    lamp(frame['top'][0], frame['top'][1], 20.0, 0.16 + 0.66 * fill)
    rel = (frame['top'][0] + 3.0, frame['top'][1] - 1.0, gy, K, cx)
    RELEASE['podw'] = rel
    if a is not None and a > 0:
        t_fl = FLIGHT[0] if FLIGHT[0] is not None else 0.14
        x, y = spit(ORIGIN[0] if ORIGIN[0] is not None else rel, t_fl, K)
        glob(x, y, 3.4, 0.0, 2)


# ============================================================================================================================================================ the harness
A_RELEASE = 0.45                                             # the strike frame in which the globs leave the bud


def release_at(fn, key, k, wd, ht):
    """(x, y, floor y, K, body centre x), in the padded picture's design px, of the bud's mouth in the first strike frame: where every glob leaves, whichever frame of the strike is drawn (the body recoils
    after the release, the globs do not)."""
    render_f(fn, key, k, A_RELEASE, False, 0.25, 5, wd, ht, 0.0, (0.0, 0.0))
    return RELEASE[key]


def render_f(fn, key, k, atk=None, walking=False, ph=0.0, fr=1, wd=150, ht=None, t_fl=None, origin=None, fade=1.0):
    """One picture of a plant.  `t_fl` is the seconds since its globs left the bud (None: the default instant of a strike pose), `origin` where they left it (design px, the plant's own canvas; left out,
    it is the bud's mouth at the release, `release_at`) and `fade` the opacity of the residue.  A plant's picture is padded (PAD_X) for its globs' flight."""
    if origin is None and key in PAD_X and ((atk is not None and atk > 0) or t_fl is not None):
        rx, ry = release_at(fn, key, k, wd, ht)[:2]
        origin = (rx - PAD_X[key][0], ry)
    C.CANVAS_W[key], C.CANVAS_H[key] = wd, ht
    FLIGHT[0], ORIGIN[0], FADE[0] = t_fl, origin, fade
    GROUND[0] = D.ground()
    for lst in (LAMPS, GLOBS, MUCUS, SPLATS):
        del lst[:]
    try:
        im = X.render(fn, key, k, atk, walking, ph, fr, wd)
        lay_lamps(im, k)
        pl, pr = PAD_X.get(key, (0.0, 0.0))
        if pl or pr:
            wide = Image.new('RGBA', (im.width + int(round(pl * k)) + int(round(pr * k)), im.height), (0, 0, 0, 0))
            wide.paste(im, (int(round(pl * k)), 0))
            im = wide
            if key in RELEASE:
                rx, ry, rgy, rk, rcx = RELEASE[key]
                RELEASE[key] = (rx + pl, ry, rgy, rk, rcx + pl)
        lay_globs(im, k, pl)
        lay_mucus(im, k, pl)
        lay_splats(im, k, pl)
        return im
    finally:
        FLIGHT[0] = ORIGIN[0] = None
        FADE[0] = 1.0
        GROUND[0] = None


def measure(fn, key, k, wd, ht, atk=None, walking=False, ph=0.0, fr=1):
    """The sprite with no haze and no globs: its bounding box (what the game would see as the body)."""
    HALO[0] = False
    try:
        im = render_f(fn, key, k, atk, walking, ph, fr, wd, ht)
    finally:
        HALO[0] = True
    return im.getchannel('A').point(lambda p: 255 if p > 8 else 0).getbbox()


def poses(fn, key, k, wd, ht):
    return [render_f(fn, key, k, atk, walking, ph, fr, wd, ht) for (_, atk, walking, ph, fr) in X.POSES]


PLANTS = (
    # (name, drawing function, grade key, scale, canvas width, canvas height)
    ('bulb_big', bulb_a_big, 'bulb', 1.6, 132, 124),
    ('bulb_small', bulb_a_small, 'bulbw', 1.6, 100, 64),
    ('pod_big', pod_b_big, 'pod', 1.6, 132, 124),
    ('pod_small', pod_b_small, 'podw', 1.6, 100, 64),
)

if __name__ == '__main__':
    print('the four plant spitters: bulb_big, bulb_small, pod_big, pod_small - see enemy_concept_sheets_f.py for the sheets and GIFs')

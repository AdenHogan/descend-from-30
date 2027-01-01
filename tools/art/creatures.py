#!/usr/bin/env python3
"""THE THINGS — the game's enemies as original monsters, not zombies (owner 2026-11-12: "grotesque monsters that fit the standard, crawler, big, long
arm, spitter names… horror, pulsating, gross, some can have multiple arms, some might have no discernable heads. Some could look more fly or
creature like"). A DESIGN pass on the people's own canvas, pixels, cel shading and line (tools/art/people.py): idle (it breathes, it pulses) and walk.
Nothing here names or explains what they are (CLAUDE.md "Context" 4): they are bodies, not a story.

    standard   THE HUSK      no head. A hunched trunk on two bent legs, split down the front by a mouth that runs from where the neck was to
                             the belly; a cluster of small eyes on one shoulder; two arms that end in hooks; sacs on its back that swell.
    crawler    THE BLOB      a heap of wet pink lobes with no face and no front: every lobe swells and sinks out of step, blisters rise on them and
                             burst, and it humps along the floor on a wave of flowing.
    flyer      THE SEAM      a heavy black drop with a rift of colour-cycling light down its middle: lightning flashes off it, nothing orbits it, and near you the rift parts wider and it shrieks
                             (it HOVERS and lunges: scripts/enemy_zombie_flyer.gd; it is a real light, the torch burns it, and where it dies the rift hangs in the air as a slash of light —
                             the drawing is tools/art/creatures_seam.py, the slash's strips are write_slash below). It replaced THE FUZZ (round 50u).
    big        THE BULK      a sack as wide as the corridor allows on four pillars of leg. No head: a ring of teeth at the front, boils that
                             rise and sink across its back, a fringe of small arms hanging under the mouth.
    longarm    THE STRETCHED a naked, hairless, wet thing, nearly a person and nearly a baby: skin so thin it shows its veins, ribs and spine, a huge smooth head with
                             a small wide wrong face, arms to the floor ending in long taloned fingers, a bony stub of a tail (owner 2026-12-05; it replaced the four-armed THE REACH).
    spitter    THE HEAP      a hunched mass of matted fur with no head: raw bald patches, eyes of different sizes that open where they like, a beard
                             of pale tentacles, thin black legs under its skirts, and one puckered tube out of its back that fills with green and spits.
"""
import math
import random
import sys
from contextlib import contextmanager, nullcontext

import people as P
import creatures_hd as HD
import creatures_seam as SM
import creatures_moved as MV                                            # the motion Pixel Lab made for some of them (round 89)

if __name__ == '__main__':      # the concept drawings the shipped kinds are built from (enemy_concepts_g / _f) say `import creatures as C`: run as a script, that must be THIS module (its ATK, K, G), not a second copy of the file
    sys.modules.setdefault('creatures', sys.modules['__main__'])

G = P.ANKLE_Y + 3            # the ground row, in design pixels
K = P.K
WHITE = (255, 250, 236, 255)


def pal(m, d, dd, l):
    """A body's colours, LOUD on purpose (owner: "the monsters are great, but lack colour, depth and shading… All of it is so flat and soft colouring.
    Too soft"): a saturated base, a shadow that changes HUE as well as value, a deep core shadow, a hot light."""
    if ROTTEN:
        m, d, dd, l = ROT_OF.get(m, (m, d, dd, l))
    return {'m': P.rgb(m), 'd': P.rgb(d), 'dd': P.rgb(dd), 'l': P.rgb(l), 'll': WHITE}


# THE ROT (round 63, floors 20-13): the SAME drawings as the Servant and the Bloated with ROTTEN set for the whole of a kind's build (`build_kind`), so nothing of theirs is drawn twice. Their living tones are
# answered with these (keyed by the middle tone `pal` is asked for), and the places that show the rot itself (`_rot_front`, `_rot_heap`...) ask the flag. False = byte for byte what they were.
ROTTEN = False
ROT_BASE = {'rotten': 'standard', 'crawler_rotten': 'crawler'}
ROT_OF = {'76666c': ('746644', '4a3c2e', '221a18', 'a4925e'), '5c4654': ('544a38', '342b26', '181314', '706448'), '5e4c5a': ('544a38', '342b26', '181314', '706448'),
          '6a5468': ('a48e46', '6a5430', '32241a', 'dccb80'),
          'a04c5c': ('766a3e', '48392a', '201814', 'aa9c5e'), '6a2a38': ('5c4f34', '392e22', '1a130e', '80724a'), 'b86474': ('8a6a4c', '564032', '281a14', 'b89a70'),
          'd8c890': ('6c5a86', '43345a', '1f162e', 'b09ccc')}
MOULD = ('b4baa8', '788074', '3e463e', 'e4e8d8')
MOULD_DK = ('4a5648', '2c362e', '141a16', '7a8a74')
SLIME = ('8a7a34', '54461e', '241c0e', 'd0c068')


def mould(c, x, y, r, seed=0):
    """A colony of mould on the thing's skin: a ragged patch that follows what it grows on (never a ball stuck on it): sunk and dark at its edge, furred pale toward its middle, pitted, a few threads standing off it."""
    x, y = _tp(x, y)
    cx, cy, R = x * K, y * K, r * 1.35 * K
    dk, lt = pal(*MOULD_DK), pal(*MOULD)
    rnd = random.Random(seed * 31 + 7)
    ph = [rnd.uniform(0, 2 * math.pi) for _ in range(3)]
    was = {}
    for yy in range(int(cy - R * 1.3), int(cy + R * 1.3) + 1):
        for xx in range(int(cx - R * 1.3), int(cx + R * 1.3) + 1):
            if not (0 <= xx < P.CW and 0 <= yy < P.CH):
                continue
            dx, dy = (xx + 0.5 - cx) / R, (yy + 0.5 - cy) / (R * 0.8)
            th = math.atan2(dy, dx)
            d = math.hypot(dx, dy) / (1.0 + 0.22 * math.sin(3 * th + ph[0]) + 0.14 * math.sin(5 * th + ph[1]) + 0.10 * math.sin(9 * th + ph[2]))
            if d > 1.0:
                continue
            if not c.px[xx, yy][3]:                                                    # off the skin: only its fur
                if d < 0.55 and (xx * 7 + yy * 3 + seed) % 3 == 0:
                    was[(xx, yy)] = lt['d']
                continue
            n = (xx * 13 + yy * 7 + seed * 5) % 11
            if d > 0.78:
                col = dk['dd'] if n % 2 else dk['d']
            elif d > 0.52:
                col = dk['m'] if n % 3 else dk['l']
            elif n in (0, 5):
                col = lt['dd']
            else:
                col = lt['d'] if dy > 0.15 or dx < -0.3 else (lt['l'] if n in (2, 7) else lt['m'])
            was[(xx, yy)] = col
    for (xx, yy), col in was.items():
        c.raw(xx, yy, col)


def slime(c, x, y, ln, w=0.8, t=0.0):
    """A thick rope of it hanging: wide where it leaves, a neck, a heavy bead at the end with a light on it. `t` swings and stretches it."""
    m = pal(*SLIME)
    e = ln * (1.0 + 0.16 * math.sin(2 * math.pi * t))
    soft(c, [(x, y, w * 1.3), (x + 0.2, y + e * 0.35, w * 0.7), (x + 0.3, y + e * 0.75, w * 0.5), (x + 0.3, y + e, w * 1.25)], m)
    X, Y = _tp(x + 0.5, y + e - 0.3)
    c.raw(int(X * K), int(Y * K), (250, 240, 190, 255))


def one(col):
    c = P.rgb(col) if isinstance(col, str) else col
    return {k: c for k in ('m', 'd', 'dd', 'l', 'll')}


def blob(c, cx, cy, rx, ry, t, wet=True, keep=None):
    """A wet, round mass in FOUR hard bands — deep core shadow, shadow, flesh, a lit crescent — and, if it is wet, a white glint where the light
    hits. Hard edges between the bands (it is a cartoon), but enough of them that the thing has weight."""
    if TURN is not None:
        return _blob_turned(c, cx, cy, rx, ry, t, wet)
    cx, cy, rx, ry = cx * K, cy * K, max(0.6, rx * K), max(0.6, ry * K)
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if nx * nx + ny * ny > 1.0 or (keep is not None and not keep(x / K, y / K)):
                continue
            lit = 0.62 * nx - 0.72 * ny
            k = 'dd' if lit < -0.78 else ('d' if lit < -0.28 else ('l' if lit > 0.52 else 'm'))
            if wet and (nx - 0.38) ** 2 + (ny + 0.48) ** 2 < 0.035 and rx > 2.5:
                k = 'll'
            c.raw(x, y, t[k])


# A BODY GETTING UP (round 59): while TURN = (degrees, where the hip is), everything `blob`, `teeth`, `P.limb` (see `turned`) are asked to draw is swung about the standing drawing's hip and set down
# with that hip there: the whole trunk, mouth, teeth, arms, in the SAME drawing, lit where it is now (not the finished picture rotated, which shears the pixels and turns the light with it).
TURN = None
HIP = (22.0, 40.0)                                          # the hip in the standing drawing (`husk`)


def _tp(x, y):
    """A point of the standing drawing, where the turn puts it."""
    if TURN is None:
        return (x, y)
    a, (hx, hy), about = math.radians(TURN[0]), TURN[1], TURN[2]
    dx, dy = x - about[0], y - about[1]
    return (hx + dx * math.cos(a) - dy * math.sin(a), hy + dx * math.sin(a) + dy * math.cos(a))


@contextmanager
def turned(deg, hip, about=HIP):
    """What is drawn inside is swung `deg` (clockwise) about `about` and set down with that point at `hip`."""
    global TURN
    straight = P.limb
    TURN = (deg, hip, about)
    P.limb = lambda c, a, b, w, t, near=True: straight(c, _tp(*a), _tp(*b), w, t, near=near)
    try:
        yield
    finally:
        TURN = None
        P.limb = straight


def _blob_turned(c, cx, cy, rx, ry, t, wet):
    cx, cy = _tp(cx, cy)
    a = math.radians(TURN[0])
    ca, sa = math.cos(a), math.sin(a)
    cx, cy, rx, ry = cx * K, cy * K, max(0.6, rx * K), max(0.6, ry * K)
    r = max(rx, ry)
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            nx, ny = (dx * ca + dy * sa) / rx, (-dx * sa + dy * ca) / ry
            if nx * nx + ny * ny > 1.0:
                continue
            nx, ny = nx * ca - ny * sa, nx * sa + ny * ca            # which way this pixel's skin faces NOW
            lit = 0.62 * nx - 0.72 * ny
            k = 'dd' if lit < -0.78 else ('d' if lit < -0.28 else ('l' if lit > 0.52 else 'm'))
            if wet and (nx - 0.38) ** 2 + (ny + 0.48) ** 2 < 0.035 and rx > 2.5:
                k = 'll'
            c.raw(x, y, t[k])


def flow(pts, n=9):
    """A smooth line THROUGH the given (x, y, half-width) points: what a limb with nothing holding it stiff does. -> the same triples, close together."""
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
        for j in range(n):
            u = j / float(n)
            out.append(tuple(0.5 * (2 * b + (c_ - a) * u + (2 * a - 5 * b + 4 * c_ - d) * u * u + (3 * b - a - 3 * c_ + d) * u ** 3) for a, b, c_, d in zip(p0, p1, p2, p3)))
    return out + [tuple(pts[-1])]


def _swept(pts):
    """Every drawn pixel of a line of round things -> (x, y): which way its skin faces there (nx, ny), of the one that stands highest, and how far along the line that one is (0..1). The skin faces straight
    out from the LINE (only the two ends are round caps): taken from each round thing's own middle, the shade ran in scallops down a slanting limb."""
    beads = [(x * K, y * K, max(0.55, r * K)) for x, y, r in (tuple(_tp(q[0], q[1])) + (q[2],) for q in flow(pts))]
    m = len(beads) - 1
    way = []
    for i in range(m + 1):
        (x0, y0, _), (x1, y1, _) = beads[max(0, i - 1)], beads[min(m, i + 1)]
        ln = math.hypot(x1 - x0, y1 - y0) or 1.0
        way.append(((x1 - x0) / ln, (y1 - y0) / ln))
    out = {}
    for y in range(int(min(b[1] - b[2] for b in beads)) - 1, int(max(b[1] + b[2] for b in beads)) + 2):
        for x in range(int(min(b[0] - b[2] for b in beads)) - 1, int(max(b[0] + b[2] for b in beads)) + 2):
            top, at = 0.0, None
            for i, (bx, by, r) in enumerate(beads):
                dx, dy = x + 0.5 - bx, y + 0.5 - by
                z = r * r - dx * dx - dy * dy
                if z > top:
                    top, at = z, (i, dx, dy, r)
            if at is not None:
                i, dx, dy, r = at
                along = dx * way[i][0] + dy * way[i][1]
                if not ((i == 0 and along < 0.0) or (i == m and along > 0.0)):
                    dx, dy = dx - along * way[i][0], dy - along * way[i][1]
                out[(x, y)] = (dx / r, dy / r, i / float(m))
    return out


def soft(c, pts, t, near=True, over=None):
    """A LIMB, or anything else soft, as ONE form (round 59, owner, of the dead Servant made of straight bones end to end: "too angular looking especially at the legs so it just looks a bit shapey and
    rectangular"): `pts` = (x, y, half-width) along it - hip, thigh, knee, calf, ankle - and it swells, narrows and bends through them, lit as one round thing. `over` = it lies on what is already drawn,
    from that far along it on (0..1; a shoulder grows out of the body, the forearm lies on it): its shadow falls there first, on the side away from the light."""
    skin = _swept(pts)
    if over is not None:
        for (x, y), n in skin.items():
            if n[2] < over:
                continue
            for dx, dy in ((-1, 1), (0, 1), (-1, 0), (-2, 1), (-1, 2)):
                q = (x + dx, y + dy)
                if q not in skin and 0 <= q[0] < P.CW and 0 <= q[1] < P.CH and c.px[q][3]:
                    c.px[q] = tuple(int(v) for v in P._mix(c.px[q][:3], (22, 12, 34), 0.40)) + (255,)
    for (x, y), (nx, ny, _along) in skin.items():
        lit = 0.62 * nx - 0.72 * ny
        k = 'dd' if lit < -0.74 else ('d' if lit < -0.26 else ('l' if lit > 0.42 else 'm'))
        if not near:
            k = {'l': 'm', 'm': 'd', 'd': 'dd', 'dd': 'dd'}[k]
        c.raw(x, y, t[k])


def leg(c, hip, foot, bend, w0, w1, t, near=True):
    """A leg from hip to ankle, the knee pushed `bend` px off the line: thigh, knee, calf and a thin ankle, one form."""
    mx, my = (hip[0] + foot[0]) * 0.5, (hip[1] + foot[1]) * 0.5
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    ln = math.hypot(dx, dy) or 1.0
    knee = (mx - dy / ln * bend, my + dx / ln * bend)
    along = lambda a, b, u, r: (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, r)
    soft(c, [hip + (w0 * 0.50,), along(hip, knee, 0.45, w0 * 0.52), along(hip, knee, 0.85, w0 * 0.43), along(knee, foot, 0.08, w0 * 0.45), along(knee, foot, 0.42, w1 * 0.55), along(knee, foot, 1.0, w1 * 0.36)],
         t, near=near)
    return knee


def step(q, home, stride, lift):
    q %= 1.0
    if q < 0.5:
        return (home + stride * (0.5 - 2.0 * q), G)
    u = (q - 0.5) / 0.5
    return (home - stride * 0.5 + stride * u, G - lift * math.sin(math.pi * u))


def teeth(c, pts, col=(255, 246, 214, 255)):
    """Each tooth a clean 2 x 2 block: big enough to read as a tooth, not a speck."""
    for (x, y) in pts:
        x, y = _tp(x, y)
        for dx in (0, 1):
            for dy in (0, 1):
                c.raw(int(x * K) + dx, int(y * K) + dy, col)


def drip(c, x, y, t, col, hi, length=9.0):
    """Something thick leaving the body: a string that stretches, a bead that swells on its end, lets go, falls, and lands as a spot. t in 0..1."""
    t %= 1.0
    x0, y0 = int(x * K), int(y * K)
    if t < 0.55:                                             # the string stretches
        n = int(1 + length * K * 0.45 * (t / 0.55))
        for i in range(n):
            c.raw(x0, y0 + i, col)
        c.raw(x0, y0 + n, col)
        c.raw(x0 + 1, y0 + n, col)
        c.raw(x0, y0 + n + 1, hi)
        c.raw(x0 + 1, y0 + n + 1, col)
    else:                                                    # it lets go
        u = (t - 0.55) / 0.45
        yy = int(y0 + length * K * 0.45 + (G * K - y0 - length * K * 0.45) * u * u)
        for i in range(2):
            c.raw(x0, y0 + i, col)
        if yy < G * K + 1:
            c.raw(x0, yy, col)
            c.raw(x0 + 1, yy, col)
            c.raw(x0, yy + 1, hi)
            c.raw(x0 + 1, yy + 1, col)
        if u > 0.8:
            for dx in (-2, -1, 0, 1, 2, 3):
                c.raw(x0 + dx, int((G + 1) * K) - 1, col)


def splat(c, x, y, u, col, hi):
    """A boil going: a few fat drops thrown out in a ring (they were single pixels, which read as dirt). u in 0..1."""
    for i in range(4):
        a = -math.pi * (0.15 + 0.7 * i / 3.0)
        r = 2.4 + 4.0 * u
        blob(c, x + r * math.cos(a), y + r * math.sin(a) + 2.0 * u * u, 1.1, 1.1, {'m': col, 'd': col, 'dd': col, 'l': hi, 'll': hi}, wet=False)


def glow(c, cx, cy, r, col):
    """A light under the skin: a solid patch with a brighter heart (it was a checker of pixels, which read as a mesh)."""
    dim = tuple(int(v * 0.72) for v in col[:3]) + (255,)
    blob(c, cx, cy, r, r, {'m': dim, 'd': dim, 'dd': dim, 'l': dim, 'll': dim}, wet=False)
    blob(c, cx + 0.2, cy - 0.2, r * 0.55, r * 0.55, {'m': col, 'd': col, 'dd': col, 'l': col, 'll': col}, wet=False)


def veins(c, pts, col):
    """(Hair-thin lines across a body read as scratches: a vein is drawn thick enough to be a shape, or not at all.)"""
    for (a, b) in zip(pts[:-1], pts[1:]):
        P.limb(c, a, b, 1.3, one(col))


def dot(c, x, y, col, n=2):
    """An n x n block of DRAWN pixels at design (x, y): a knuckle, a tooth, a bead."""
    X, Y = int(round(x * K)), int(round(y * K))
    for dy in range(n):
        for dx in range(n):
            c.raw(X + dx, Y + dy, col)


def bez3(p0, p1, p2, p3, t):
    """A point on a cubic bezier (a neck that curves)."""
    u = 1.0 - t
    return (u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0],
            u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1])


# ------------------------------------------------------------------------------------------------------------------------------------ standard
ATK = None          # the Attack animation's phase for the frame being drawn: -1 = fully wound up, 0 = at rest, +1 = the strike's peak (None outside an attack). Read by the kinds with their own choreography.
ATK_PHASE = [-0.35, -0.70, -1.00, 0.20, 1.00, 0.80, 0.55, 0.35, 0.15, 0.00]      # frame 0..9 of the Attack strip (the strike frame is 4: see ATTACK_STRIKE)
ATK_PHASES = {'longarm': [-0.40, -0.75, -1.00, 0.15, 0.45, 0.95, 1.20, 1.50, 1.95, 2.40],      # a kind with its own clock (the Chimera's combo: cocked, the RED lash out at frame 4, the WHITE one out at frame 7: enemy_concepts_g.lash)
              'spitter': [-0.35, -0.70, -1.00, 0.20, 0.45, 1.00, 0.80, 0.55, 0.30, 0.00],
              'bulb': [-0.35, -0.70, -1.00, 0.20, 0.45, 1.00, 0.80, 0.55, 0.30, 0.00]}      # (the Pod: wound up and flooding plum over frames 0-2, the bud splitting at frame 3, frame 4 the pose the spit LEAVES in (0.45, the concept's own release instant: A_RELEASE), then the flower fully open and closing)


# THE OVERGROWN SERVANT (round 59; owner 2026-12: "a standard servant enemy that is now overgrown with plant rot, and hits hard but is more fire damagable"): the SAME Servant (one drawing: GROWN False = the Servant,
# byte for byte), taken by what is taking the lower floors: a bush has broken out of its back where the sacs were, moss lies over its shoulders, ivy is wound round the trunk and the thigh, bracket fungus steps up its
# spine, roots trail from its heels, and the arm it strikes with has knotted into a heavy root (the hard blow is a thing you can SEE). The mouth stays: it is still a Servant under there.
GROWN = False
MOSS = ('4e6a2c', '2c4420', '14220f', '86a444')
LEAF_A = ('3f7a34', '22502a', '0f2a18', '7cb84c')
LEAF_B = ('6a8a34', '3c5a24', '1a2e14', 'a8c45c')
LEAF_DRY = ('8a7434', '564420', '2a2010', 'bca45a')
ROOT = ('6e5236', '452f22', '20140f', '9c7c50')
FUNGUS = ('c08a48', '7e4e2a', '3a2216', 'ecc684')


def leaf(c, x, y, ang, ln, w, t):
    """One leaf from its stalk at (x, y): a lit half, a shaded half, a dark midrib. `ang` in degrees, 0 = to the right, 90 = up."""
    if TURN is not None:
        x, y = _tp(x, y)
        ang -= TURN[0]
    a = math.radians(ang)
    dx, dy = math.cos(a), -math.sin(a)
    n = max(4, int(ln * K * 1.5))
    for i in range(n + 1):
        u = i / float(n)
        half = w * math.sin(math.pi * min(1.0, 0.12 + 0.88 * u)) ** 0.8 * 0.5
        m = max(1, int(half * K * 1.5))
        for j in range(-m, m + 1):
            v = half * j / float(m)
            px, py = x + dx * ln * u - dy * v, y + dy * ln * u + dx * v
            up = v * dx < 0 or (abs(dx) < 0.2 and v * dy > 0)              # which half faces the light (up)
            c.raw(int(px * K), int(py * K), t['dd'] if j == 0 and 0.1 < u < 0.85 else (t['l'] if up and u > 0.35 else (t['m'] if up else t['d'])))


def _grown_back(c, bob, pulse, sway):
    """Behind the trunk: the bush that has broken out of its back, on stems, breathing with it."""
    la, lb, dry, root = pal(*LEAF_A), pal(*LEAF_B), pal(*LEAF_DRY), pal(*ROOT)
    s = 0.8 * pulse - 0.5 * sway
    for (x0, y0, x1, y1) in ((16, 27, 9.0, 18.5), (15, 31, 6.5, 27.0), (15, 35, 7.0, 36.0), (17, 24, 13.0, 13.5)):
        P.limb(c, (x0, y0 + bob), (x1 + s, y1 + bob), 1.1, root, near=False)
    under = {'m': P.rgb(LEAF_A[1]), 'd': P.rgb(LEAF_A[2]), 'dd': P.rgb('0a1c12'), 'l': P.rgb(LEAF_A[0]), 'll': P.rgb(LEAF_A[0])}
    for x, y, rx, ry in ((11.0, 20.0, 5.0, 4.8), (10.0, 27.5, 5.6, 5.2), (11.0, 35.0, 4.6, 4.0)):       # the mass of it, dark inside: the leaves stand on this
        blob(c, x + s, y + bob, rx, ry, under, wet=False)
    for i, (x, y, a, ln) in enumerate(((9.5, 19, 150, 6.5), (9.5, 19, 100, 6.5), (10.5, 20, 200, 6.0), (13, 14.5, 120, 6.5), (13, 14.5, 62, 6.0), (13.2, 15.5, 175, 5.5), (7.5, 27, 165, 6.0), (7.5, 27, 215, 5.5),
                                       (8.5, 25.5, 120, 5.5), (8.0, 36, 190, 5.5), (8.0, 36, 235, 5.5), (9.0, 34, 150, 5.0), (12, 22.5, 160, 6.0), (12, 31, 185, 6.0), (12.5, 38, 220, 5.0))):
        leaf(c, x + s, y + bob, a + 5.0 * pulse * (1 if i % 2 else -1), ln, 4.4, (la, lb, la, dry, la, lb, la)[i % 7])


def _grown_front(c, bob, pulse):
    """Over the trunk: moss on the shoulders, ivy round the body, bracket fungus down the spine, small pale flowers. The mouth is left clear."""
    moss, la, lb, root, fg = pal(*MOSS), pal(*LEAF_A), pal(*LEAF_B), pal(*ROOT), pal(*FUNGUS)
    for x, y, rx, ry in ((17.0, 19.2, 4.6, 2.6), (21.6, 18.0, 4.0, 2.0), (14.8, 22.4, 2.4, 2.4), (16.2, 40.2, 3.0, 1.8)):
        blob(c, x, y + bob, rx, ry, moss, wet=False)
    for i in range(9):                                                     # the moss's ragged hem hangs down the flesh
        x = 13.4 + 1.3 * i
        P.limb(c, (x, 20.4 + bob), (x, 22.0 + (i * 7 % 4) * 0.7 + bob), 0.7, one(MOSS[1] if i % 2 else MOSS[0]))
    for y, r in ((26.5, 2.5), (30.2, 2.0), (33.4, 1.5)):                    # bracket fungus: shelves, lit on top
        blob(c, 13.6, y + bob, r, 1.1, fg, wet=False)
        P.limb(c, (13.6 - r + 0.4, y + 0.9 + bob), (13.6 + r - 0.4, y + 0.9 + bob), 0.5, one(FUNGUS[2]))
    vine = [(13.8, 37.5), (17.0, 35.0), (20.6, 35.6), (21.6, 33.0)], [(14.4, 28.6), (17.6, 27.2), (20.4, 28.2), (21.4, 25.6), (19.6, 22.6)], [(16.6, 41.0), (20.0, 39.4), (23.6, 40.6)]
    for pts in vine:
        for p, q in zip(pts, pts[1:]):
            P.limb(c, (p[0], p[1] + bob), (q[0], q[1] + bob), 0.9, root)
        for i, p in enumerate(pts):
            leaf(c, p[0], p[1] + bob, (70, 130, 40, 110, 20)[i % 5] + 4.0 * pulse, 3.4, 2.6, la if i % 2 else lb)
    for x, y in ((19.6, 17.4), (14.4, 18.8), (22.8, 18.4)):                 # three small pale flowers in the moss
        x, y = _tp(x, y + bob)
        y -= bob
        for dx, dy in ((-0.7, 0), (0.7, 0), (0, -0.7), (0, 0.7)):
            c.raw(int((x + dx) * K), int((y + dy + bob) * K), (226, 214, 190, 255))
        c.raw(int(x * K), int((y + bob) * K), (206, 150, 52, 255))


def _grown_arm(c, pts, bob):
    """The striking arm from the elbow down: the hook has gone into a knotted mass of root, with rootlets and a leaf or two on it."""
    root, moss, la = pal(*ROOT), pal(*MOSS), pal(*LEAF_A)
    e, w, h = pts[1], pts[2], pts[3]
    P.limb(c, (e[0], e[1] + bob), (w[0], w[1] + bob), 2.6, root)
    blob(c, w[0], w[1] + bob, 3.6, 3.2, root, wet=False)
    blob(c, (w[0] + h[0]) / 2 - 0.6, (w[1] + h[1]) / 2 + 1.2 + bob, 2.6, 2.4, root, wet=False)
    for dx, dy in ((3.6, 1.4), (2.0, 3.6), (-1.6, 3.8)):                    # blunt broken root ends
        P.limb(c, (w[0], w[1] + bob), (w[0] + dx, w[1] + dy + bob), 1.2, root)
    P.limb(c, (w[0] - 2.2, w[1] - 0.8 + bob), (w[0] + 1.6, w[1] + 1.6 + bob), 0.6, one(ROOT[2]))
    P.limb(c, (w[0] - 0.4, w[1] - 2.0 + bob), (w[0] + 2.6, w[1] - 0.2 + bob), 0.6, one(ROOT[2]))
    blob(c, w[0] - 1.2, w[1] - 2.0 + bob, 1.8, 1.0, moss, wet=False)
    leaf(c, e[0], e[1] + bob, 130, 4.0, 2.8, la)
    leaf(c, (e[0] + w[0]) / 2, (e[1] + w[1]) / 2 + bob, 60, 3.4, 2.4, la)


def _grown_feet(c, f_far, f_near):
    """Rootlets trailing from its heels, one wound round each ankle, moss above it. (Laid across the foot they were the strap of a sandal: its feet are bare.)"""
    root = pal(*ROOT)
    for f in (f_far, f_near):
        soft(c, [(f[0] - 1.6, f[1] - 1.6, 0.5), (f[0] - 3.4, f[1] - 0.7, 0.45), (f[0] - 5.2, f[1] - 0.5, 0.35)], root)
        soft(c, [(f[0] - 1.5, f[1] - 4.6, 0.4), (f[0] + 0.2, f[1] - 3.7, 0.45), (f[0] + 1.4, f[1] - 4.2, 0.35)], root)
        blob(c, f[0] - 0.6, f[1] - 6.2, 1.5, 0.9, pal(*MOSS), wet=False)


def overgrown(c, ph, pulse, walking, fr):
    global GROWN
    GROWN = True
    try:
        husk(c, ph, pulse, walking, fr)
    finally:
        GROWN = False


def _husk_trunk(c, bob, pulse, sway, ph, walking, fr, gap=None, tongue=True):
    """Everything between its legs and its near arm: the sacs, the trunk, the stump, the veins, the mouth. The standing body and the one getting up off the floor (`husk_rise`) are this one drawing."""
    flesh = pal('76666c', '4c3a4a', '241826', 'a09088')
    sac = pal('6a5468', '3c2c46', '1c1426', '9c8498')
    sq = 0.5 * pulse                                                                  # it swells and sinks as it breathes
    # the sacs on its back: each fills as the other empties, tight and shining (the Overgrown: a bush where they were)
    if GROWN:
        _grown_back(c, bob, pulse, sway)
    else:
        blob(c, 13.0, 24.6 + bob, 3.4 + 1.5 * pulse, 3.4 + 1.5 * pulse, sac)
        blob(c, 12.2, 32.4 + bob, 3.0 - 1.3 * pulse, 3.2 - 1.3 * pulse, sac)
        blob(c, 15.4, 37.6 + bob, 1.9 + 0.8 * pulse, 1.9 + 0.8 * pulse, sac)
    # the trunk
    blob(c, 20.5, 31.0 + bob, 7.6 + sq, 10.8 - sq * 0.6, flesh)
    blob(c, 22.5, 21.6 + bob, 6.8 + sq * 0.5, 5.4, flesh)
    blob(c, 17.0, 20.2 + bob, 3.4, 2.8, flesh, wet=False)                              # the stump
    blob(c, 17.0, 19.0 + bob, 2.2, 1.2, one('5a0a1a'), wet=False)
    gx, gy = _tp(17.0, 18.6 + bob)
    c.raw(int(gx * K), int(gy * K), (176, 44, 60, 255))
    # veins, dark and thick enough to be shapes, running over the shoulder and down the back of the trunk
    veins(c, [(21.0, 20.6 + bob), (19.4, 25.0 + bob), (20.8, 29.0 + bob), (18.6, 34.0 + bob), (19.6, 39.0 + bob)], '3a1626')
    veins(c, [(24.6, 21.4 + bob), (23.0, 24.6 + bob), (24.2, 27.4 + bob)], '4a1c30')
    veins(c, [(16.4, 29.0 + bob), (14.6, 33.0 + bob)], '3a1626')
    # the mouth: it runs from the collar to the belly and it never quite shuts. Wide on the breath, strings across it, a tongue that comes out
    if gap is None:
        gap = 2.4 + 1.5 * (0.5 + 0.5 * pulse)
    blob(c, 25.4, 31.0 + bob, gap + 0.8, 8.2, one('6a3040'), wet=False)                # the lips: dead, split
    blob(c, 25.4, 31.0 + bob, gap, 7.6, one('14040e'), wet=False)
    blob(c, 25.6, 32.0 + bob, gap * 0.55, 5.4, pal('7a1428', '4a0a1c', '22040e', 'b02c40'), wet=False)
    BONE = (214, 200, 160, 255)
    # teeth that are not a row: uneven in height and gap, some missing, one long
    teeth(c, [(25.4 - gap + 0.2 + 0.4 * ((i * 5) % 3 - 1), y + bob) for i, y in enumerate((24.6, 26.4, 29.0, 30.8, 33.6, 36.2)) if i != 3] + [(25.4 + gap - 0.8, y + bob) for i, y in enumerate((25.4, 28.0, 29.8, 32.6, 35.4)) if i != 1], BONE)
    teeth(c, [(25.4 + gap - 1.8, 33.6 + bob)], BONE)
    if (pulse > 0.2 or walking) and tongue:                                            # the tongue
        tl = 5.0 + 3.0 * max(0.0, pulse)
        tx = 26.0 + tl * 0.8
        ty = 31.0 + bob + 2.0 * math.sin(2 * math.pi * (ph * 2 if walking else fr / 6.0))
        P.limb(c, (25.6, 31.4 + bob), (tx, ty), 1.9, pal('7a2a3c', '4a1426', '22060e', 'a8505c'))
        P.limb(c, (tx, ty), (tx + 2.4, ty + 1.8), 1.1, one('8a3a4a'))
    if ROTTEN:
        _rot_front(c, bob, pulse, ph if walking else fr / 6.0)


def _rot_front(c, bob, pulse, t):
    """What the rot has done to the Servant: its side has fallen in on its ribs, mould has furred its shoulders and hip, one sac has split and runs down its back."""
    bone = pal('c8ba8a', '8a7850', '46382a', 'ece2b8')
    hole = pal('3a2018', '200e0c', '100606', '5c3424')
    blob(c, 17.6, 32.4 + bob, 3.9, 6.0, pal('5e4a30', '3c2c20', '1c130f', '8a744a'), wet=False)      # the edge of it, curling
    blob(c, 17.7, 32.5 + bob, 3.1, 5.2, hole, wet=False)
    for i, y in enumerate((28.8, 31.4, 34.0, 36.3)):
        w = (2.3, 3.1, 3.0, 2.0)[i]
        soft(c, [(17.6 - w, y + 0.9 + bob, 0.55), (17.4, y - 0.1 + bob, 0.75), (17.6 + w, y + 0.7 + bob, 0.55)], bone)
    for i, (x, y, r_) in enumerate(((21.8, 18.6, 3.2), (16.8, 20.6, 2.2), (15.0, 38.6, 2.2), (21.8, 40.0, 2.2), (13.4, 24.0, 2.0))):
        mould(c, x, y + bob, r_, i)
    slime(c, 12.4, 26.6 + bob, 8.0 + 1.6 * pulse, 0.9, t)
    slime(c, 15.4, 39.6 + bob, 5.4, 0.7, t + 0.4)


def husk(c, ph, pulse, walking, fr):
    # (owner 2026-11-29: "the basic enemy looks like Mr Blobby... scarier, perhaps remove the eyes, more horrific": it was candy pink with yellow spots and big yellow eyes. Now: grey, bruised, dead flesh,
    # dark necrotic growths where the bright sacs were, NO eyes, a dark mouth with bone-yellow teeth, veins across the trunk.)
    flesh = pal('76666c', '4c3a4a', '241826', 'a09088')
    far = pal('5c4654', '3a2a3c', '1c1424', '7c6a6c')
    q = ph if walking else 0.25
    bob = 1.0 if (walking and (ph % 0.5) < 0.12) else 0.4 * pulse
    f_far, f_near = step(q + 0.5, 24.0, 9.0 if walking else 0.0, 3.0), step(q, 19.0, 9.0 if walking else 0.0, 3.0)
    hy = 40.0 + bob
    stood(c, f_far, far, near=False, walking=walking)
    leg(c, (23.5, hy), (f_far[0], f_far[1] - 1.6), 3.2, 4.6, 3.4, far, near=False)
    sway = 2.4 * math.sin(2 * math.pi * ph) if walking else 1.2 * pulse
    P.limb(c, (25.0, 24.0 + bob), (31.0 + sway, 31.0 + bob), 3.2, far, near=False)
    P.limb(c, (31.0 + sway, 31.0 + bob), (35.0 + sway, 37.0 + bob), 1.8, one('2a0a22'), near=False)
    P.limb(c, (35.0 + sway, 37.0 + bob), (33.6 + sway, 40.0 + bob), 1.3, one('2a0a22'), near=False)
    _husk_trunk(c, bob, pulse, sway, ph, walking, fr)
    # (no eyes: it does not look at anything)
    drip(c, 25.4, 38.6 + bob, (fr / 6.0 if not walking else ph * 2), P.rgb('a0243a'), (214, 170, 160, 255))
    stood(c, f_near, flesh, walking=walking)
    leg(c, (18.5, hy), (f_near[0], f_near[1] - 1.6), 3.6, 5.0, 3.8, flesh)
    if GROWN:
        _grown_front(c, bob, pulse)
        _grown_feet(c, f_far, f_near)
    # the near arm: at rest it hangs; in an ATTACK it is drawn back over the shoulder (the tell) and then flung forward and down, the hook reaching
    rest = ((22.0 - sway, 33.0), (27.0 - sway, 41.0), (30.4 - sway, 44.0), (28.4 - sway, 47.0))
    back = ((14.5, 24.0), (10.5, 16.0), (8.5, 12.5), (11.0, 10.5))
    fwd = ((28.5, 28.5), (37.0, 35.0), (41.0, 38.5), (42.5, 42.5))
    if ATK is None:
        pts = rest
    else:
        tgt, a = (fwd, ATK) if ATK > 0 else (back, -ATK)
        pts = tuple((r[0] + (t[0] - r[0]) * a, r[1] + (t[1] - r[1]) * a) for r, t in zip(rest, tgt))
    P.limb(c, (19.0, 24.0 + bob), (pts[0][0], pts[0][1] + bob), 3.8, flesh)
    P.limb(c, (pts[0][0], pts[0][1] + bob), (pts[1][0], pts[1][1] + bob), 2.8, flesh)
    blob(c, pts[0][0], pts[0][1] + bob, 2.1, 2.1, flesh, wet=False)
    if GROWN:
        _grown_arm(c, pts, bob)
        return
    if ROTTEN:                                                                        # the skin has slid down its forearm and hangs off it (seen when the arm is up or out: at rest it hung in front of the hips)
        if ATK is not None:
            slime(c, (pts[0][0] + pts[1][0]) / 2.0, (pts[0][1] + pts[1][1]) / 2.0 + 1.0 + bob, 5.6, 0.9, ph if walking else fr / 6.0)
        mould(c, pts[0][0] - 0.4, pts[0][1] - 0.8 + bob, 1.4, 9)
    P.limb(c, (pts[1][0], pts[1][1] + bob), (pts[2][0], pts[2][1] + bob), 1.7, one('2a0a22'))
    P.limb(c, (pts[2][0], pts[2][1] + bob), (pts[3][0], pts[3][1] + bob), 1.2, one('2a0a22'))


# ------------------------------------------------------------------------------------------------------------------------------------- crawler
# THE BLOATED'S HALF (round 51b; owner 2026-12-05: "when it dies it should explode into two smaller, weaker, but faster and more dangerous halves"): the SAME heap, drawn smaller - one drawing for the Bloated and
# its half (CLAUDE.md consistency rule 8). `SIZE` is the heap's size as a fraction of the Bloated's (1.0 = the Bloated itself, and then nothing below is touched: its strips stay byte for byte); `ooze_half` sets it.
SIZE = 1.0
HEAP_CX = 22.0                       # the heap's centre column (design px): a smaller heap shrinks about it and stands on the same floor row
HALF_SIZE = 0.70                     # each half is HALF the Bloated's area (0.7 x 0.7 = 0.49): the two of them are the heap that burst


def ooze(c, ph, pulse, walking, fr):
    """THE BLOB (owner 2026-11-17, on a first jelly with eyes: "too cute, a blobby rubber duck. We need horror, no face, no discernible features, something
    pulsating, blisters popping, pink almost flesh-like blobbiness, as it grimly grossly moves towards the player"; the reference is the glossy red-pink
    heap of bulbous lobes from the film): a HEAP of wet pink lobes with no front and no face. Every lobe swells and sinks out of step with the others;
    blisters rise on them, tighten, BURST and spit, and begin again; walking, a wave of flowing runs through the heap so it humps forward, a thick rope of
    slime behind it."""
    gy = G + 0.45                                                                      # (on the cell's last row, like every other kind: the death's puddle is measured from it)
    s = SIZE
    X = (lambda x: x) if s == 1.0 else (lambda x: HEAP_CX + (x - HEAP_CX) * s)         # a smaller heap shrinks about its centre column (at 1.0 this is the identity, exactly)
    t = (ph if walking else fr / 6.0) % 1.0
    freq = 2.0 if walking else 1.0
    # (owner 2026-11-29: "make the other enemies scarier too": raw livid meat, not candy pink; pus-coloured blisters; a seam of teeth along its front that SPLITS OPEN into a maw when it lunges)
    flesh = pal('a04c5c', '60222e', '2a0c16', 'd09098')
    deep = pal('6a2a38', '3e1620', '180810', '98505c')
    # the floor under it: a wet smear that trails
    for x in range(int(X(2) * K), int(X(42) * K)):
        c.raw(x, int((gy + 0.3) * K), deep['dd'])
        if x % 3 != 0:
            c.raw(x, int((gy + 0.3) * K) - 1, deep['d'])
    back = ((11.0, -7.0, 6.0), (18.0, -11.5, 7.0), (26.0, -10.5, 7.0), (33.0, -7.0, 6.0), (22.0, -16.0, 5.0), (30.0, -14.0, 4.4))
    front = ((7.5, -3.2, 5.0), (14.0, -4.5, 6.4), (21.5, -5.6, 7.0), (29.0, -4.8, 6.6), (36.0, -3.4, 5.2), (17.5, -10.5, 4.6), (26.5, -10.6, 4.8), (22.5, -14.8, 3.6), (33.0, -9.6, 3.4), (11.0, -9.0, 3.2))

    LOW = 0.74                                                                         # it is LOW: a heap along the floor, not a hill

    def lobe(i, x, y, r, tone, out_of_step):
        w = 2.0 * math.pi * (freq * t + i * 0.137 + out_of_step)
        rr = r * (1.0 + 0.13 * math.sin(w))                                           # it swells and sinks
        xx = x + (2.4 * math.sin(2.0 * math.pi * (t - x / 44.0)) if walking else 0.5 * math.sin(w))
        yy = y - (0.9 * abs(math.sin(w)) if y < -8 else 0.0) + (-0.12 * (rr - r))
        if y > -8:                                                                    # the lowest lobes rest on the floor, whatever their size
            yy = -rr * 0.82 / LOW + 0.4 * math.sin(w)
        elif ATK is not None:                                                         # the lunge: it crouches down on itself (the tell), then the FRONT of it rears up and over
            yy += (1.2 * (-ATK) if ATK < 0 else -7.5 * ATK * (x / 36.0) ** 1.5)
        blob(c, X(xx), gy + yy * LOW * s, rr * 1.12 * s, rr * 0.92 * LOW * s, tone)
        return X(xx), gy + yy * LOW * s, rr * LOW * s
    spots = []
    for i, (x, y, r) in enumerate(back):
        lobe(i, x, y, r, deep, 0.0)
    for i, (x, y, r) in enumerate(front):
        spots.append(lobe(i + 7, x, y, r, flesh, 0.3))
    # the dark creases between lobes, and the red threads under the skin
    for (a, b_) in ((0, 5), (1, 6), (2, 3), (5, 6), (7, 8)):
        if a < len(spots) and b_ < len(spots):
            (x0, y0, r0), (x1, y1, r1) = spots[a], spots[b_]
            P.limb(c, (x0 + r0 * 0.3, y0 + r0 * 0.5), (x1 - r1 * 0.2, y1 + r1 * 0.4), 0.7, one('7a2038'))
    # BLISTERS: each on a lobe, rising, tightening, bursting, gone, again
    for k, (li, dx_, dy_, ph0) in enumerate(((1, -1.5, -3.5, 0.0), (2, 2.0, -4.0, 0.34), (3, 0.5, -3.0, 0.67), (5, -0.8, -2.2, 0.17), (6, 1.0, -2.6, 0.5), (8, 0.0, -2.6, 0.83))):
        if li >= len(spots):
            continue
        sx, sy, sr = spots[li]
        bx, by_ = sx + dx_ * s, sy + dy_ * s
        u = (t * (1.0 if not walking else 2.0) + ph0) % 1.0
        if u < 0.70:
            r = (0.7 + 2.3 * (u / 0.70)) * s
            blob(c, bx, by_, r, r * 0.9, pal('d8c890', 'a08850', '5a4a28', 'f4ecc0'))              # a blister of pus: yellow-white, tight, glossy
        elif u < 0.84:                                                                 # it bursts: a dark crater and drops thrown up and out
            v = (u - 0.70) / 0.14
            blob(c, bx, by_ + 0.4 * s, 1.8 * s, 1.0 * s, one('3a0c1e'))
            for q in range(6):
                ang = math.pi * (0.1 + 0.16 * q)
                rd = (1.5 + 4.0 * v) * s
                c.put(bx + rd * math.cos(ang) * (1 if q % 2 else -1), by_ - rd * math.sin(ang) + 2.2 * v * v * s, (240, 226, 170, 255) if q % 2 else (150, 40, 56, 255))
    if ROTTEN:                                                                         # mould over the heap's back, thick as fur, riding on its lobes
        for i, (li, dx_, dy_, r_) in enumerate(((5, -0.4, -2.6, 3.0), (7, 0.6, -2.0, 2.8), (0, -0.6, -2.8, 2.2), (6, 1.4, -2.2, 2.0), (8, 0.8, -1.4, 1.7))):
            mould(c, spots[li][0] + dx_ * s, spots[li][1] + dy_ * s, r_ * s, i)
        for i, (li, dx_) in enumerate(((1, -1.0), (3, 1.6))):
            slime(c, spots[li][0] + dx_, spots[li][1] - 0.6, 3.4 * s, 0.8, t + 0.3 * i)
    # the MOUTH: a seam of teeth down the front at rest; in an attack the wind-up parts it a little and the strike splits it wide open
    m = 0.10 if ATK is None else (0.30 * (-ATK) if ATK < 0 else ATK)
    mxx, myy = X(35.0), gy - 5.2 * s
    mrx, mry = (0.8 + 5.4 * m) * s, (1.8 + 6.4 * m) * s
    blob(c, mxx, myy, mrx + 0.8, mry + 0.8, one('4a1422'), wet=False)                   # the torn lips
    blob(c, mxx, myy, mrx, mry, one('14040a'), wet=False)                              # the dark
    if m > 0.5:
        blob(c, mxx + 0.2, myy + mry * 0.35, mrx * 0.6, mry * 0.45, pal('7a1428', '4a0a1c', '22040e', 'b02c40'), wet=False)   # a tongue
    nt = 5 + int(8 * m)
    teeth(c, [(mxx + (mrx - 0.4) * math.cos(a), myy + (mry - 0.4) * math.sin(a)) for a in [i * 2.0 * math.pi / nt + 0.5 for i in range(nt)]], (214, 200, 160, 255))
    # slime hanging from the heap and a rope of it dragged behind
    drip(c, X(9.0), gy - 1.5 * s, (fr / 6.0 + 0.2) if not walking else ph * 2 + 0.2, flesh['m'], WHITE, length=3.5 * s)
    drip(c, X(33.0), gy - 1.5 * s, (fr / 6.0 + 0.7) if not walking else ph * 2 + 0.7, flesh['l'], WHITE, length=3.0 * s)


def ooze_half(c, ph, pulse, walking, fr):
    """THE BLOATED'S HALF: the Bloated's own heap drawn at HALF_SIZE (see SIZE above)."""
    global SIZE
    SIZE = HALF_SIZE
    try:
        ooze(c, ph, pulse, walking, fr)
    finally:
        SIZE = 1.0


# ------------------------------------------------------------------------------------------------------------------------------------- flyer
# THE SEAM (round 50u; owner 2026-12-05: "For our flyer, I really like the Seam"): a heavy black drop with a rift of colour-cycling light down its middle. The drawing is tools/art/creatures_seam.py; this is the wrapper the
# pipeline calls. Its body goes through the usual passes, its LIGHT is laid on AFTER them (GLOW, below): an outline round a spark would be a dark halo.
def seam(c, ph, pulse, walking, fr):
    SM.body(c, ph, pulse, walking, fr, ATK)



# ----------------------------------------------------------------------------------------------------------------------------------------- big
def bulk(c, ph, pulse, walking, fr):
    """THE BIG ONE: THE DEEP (owner 2026-11-29: first "a diseased elephant", then "a big cow... think of these words: abyssal horror"). Something from the bottom of the sea, on land: a towering lightless mantle, a wide
    horizontal maw of long needle teeth, a glowing LURE hanging over it on a stalk, pale spots of cold light along its flank, and no legs — thick tentacles it drags itself on. Attack = the lure whips up and back (the
    tell), the jaw unhinges as the whole mass lunges, the front tentacles thrown forward."""
    mantle = pal('2e3650', '1a2034', '0a0e1a', '6070a0')
    tent = pal('262e48', '161c2e', '080c16', '4a5a82')
    tent_f = pal('161c2e', '0c101c', '04060c', '2e3a58')
    fang = pal('f0ecd8', 'b8b29a', '5a5640', 'ffffff')
    cold = (150, 232, 255, 255)
    bob = 0.7 * math.sin(4 * math.pi * ph) if walking else 0.7 * pulse
    gape = 0.16 + 0.10 * pulse
    lure = (35.0, 11.0)
    if ATK is not None:
        bob = -3.0 * (-ATK) if ATK < 0 else 2.0 * ATK
        gape = 0.04 if ATK < 0 else 0.5 + 0.5 * ATK
        lure = (26.0 + 8.0 * ATK, 6.0 + 14.0 * ATK) if ATK > 0 else (27.0 + 8.0 * (1.0 + ATK), 6.0 + 5.0 * (1.0 + ATK))     # up and back, then down in front of the mouth
    cy = 31.0 + bob
    t = (ph if walking else fr / 6.0)
    # the tentacles: a heap of them under the mantle, rear ones trailing and heaving, the two front ones doing the pulling
    for i, x0 in enumerate((6.0, 10.0, 14.0, 18.0, 22.0)):
        w = math.sin(2 * math.pi * (t * (2.0 if walking else 1.0) + i * 0.21))
        tip = (x0 - 3.0 + 1.6 * w, G - 0.5)
        mid = (x0 - 1.0 - 2.0 * abs(w), G - 8.0 - 2.0 * w)
        P.limb(c, (x0 + 2.0, cy + 14.0), mid, 5.0 - 0.4 * i * 0.3, tent_f, near=False)
        P.limb(c, mid, tip, 3.0, tent_f, near=False)
    for k, (x0, hx) in enumerate(((28.0, 36.0), (23.0, 31.0))):                          # the front two: planted, hauling
        rest = step(ph + 0.5 * k, hx, 8.0 if walking else 0.0, 4.0)
        f = rest
        if ATK is not None:                                                              # thrown forward on the strike, drawn in on the wind-up
            tgt = (rest[0] - 5.0, G - 12.0) if ATK < 0 else (rest[0] + 8.0, G - 4.0 - 5.0 * k)
            w_ = abs(ATK)
            f = (rest[0] + (tgt[0] - rest[0]) * w_, rest[1] + (tgt[1] - rest[1]) * w_)
        leg(c, (x0, cy + 13.0), (f[0], f[1] - 1), -3.0, 6.4, 3.6, tent if k == 0 else tent_f, near=(k == 0))
    blob(c, 19.0, cy + 12.0, 13.0, 6.0, mantle, wet=False)                               # where the tentacles join it
    blob(c, 19.0, cy, 13.6 + 0.5 * pulse, 17.0 - 0.4 * pulse, mantle)                    # the mantle: tall, bulging, leaning into its mouth
    blob(c, 25.0, cy - 6.0, 8.0, 9.0, mantle, wet=False)
    for i in range(8):                                                                    # the cold lights along its flank: some steady, some going out and coming back
        x, y = 8.0 + (i % 4) * 4.4, cy - 9.0 + (i // 4) * 9.0 + 2.0 * math.sin(i * 1.9)
        lit = (fr + i * 2) % 6 != 0
        if lit:
            blob(c, x, y, 0.9, 0.9, one('cdf4ff'), wet=False)
            glow(c, x, y, 1.6, cold)
    # the stalk and the LURE
    sx, sy = 24.0, cy - 15.0
    mid = ((sx + lure[0]) * 0.5, min(sy, lure[1]) - 5.0)
    P.limb(c, (sx, sy), mid, 1.6, tent)
    P.limb(c, mid, lure, 1.1, tent)
    glow(c, lure[0], lure[1] + 1.4, 3.6 + 0.8 * pulse, cold)
    blob(c, lure[0], lure[1] + 1.4, 1.9, 1.9, one('e8fcff'), wet=False)
    # THE MAW: a wide horizontal slit that parts, needle teeth hanging from the upper jaw and rising from the lower
    mx, my = 31.0, cy + 2.0
    gh = 1.4 + 9.5 * gape
    blob(c, mx, my, 8.6, gh + 1.0, one('1a2238'), wet=False)                              # the jaws' rims
    blob(c, mx + 0.2, my, 7.8, gh, one('0c0408'), wet=False)                              # the throat
    if gape > 0.4:
        blob(c, mx + 1.0, my + gh * 0.3, 5.0, gh * 0.5, pal('5a1428', '38081a', '1a0410', '8a2a44'), wet=False)
    # needle teeth: few, crooked, none the same — they hang from the upper jaw and rise from the lower, slanting in toward the throat
    for q in range(7):
        u = (q + 0.5 + 0.28 * math.sin(q * 3.7)) / 7.0
        x = mx - 7.0 + 14.0 * u
        arch = (1.0 - (2.0 * u - 1.0) ** 2) ** 0.5
        ln = 3.2 + 3.2 * abs(math.sin(q * 2.3 + 0.6)) + 2.4 * gape
        lean = 0.9 * math.sin(q * 1.7)
        P.limb(c, (x, my - gh * arch * 0.92), (x + lean + 0.8, my - gh * arch * 0.92 + ln), 1.2, one('f0ecd8'))
        xl = x + 0.9 + 0.5 * math.sin(q * 2.9)
        P.limb(c, (xl, my + gh * arch * 0.92), (xl - lean + 0.6, my + gh * arch * 0.92 - ln * (0.7 + 0.3 * math.sin(q * 1.3))), 1.1, one('d8d4bc'))
    drip(c, mx - 3.0, my + gh + 1.4, t + 0.3, (70, 90, 130, 255), (200, 220, 255, 255), length=6.0)   # it never stops running
    if ATK is not None and ATK > 0.5:                                                    # the lunge throws the water it carries out along the floor
        for dx, rr in ((-3.0, 3.0), (-8.0, 2.2), (40.0, 2.6)):
            blob(c, 20.0 + dx, G - 1.2, rr, 1.5, pal('9ac0e0', '6a90b8', '3a5878', 'e0f4ff'), wet=False)


# ------------------------------------------------------------------------------------------------------------------------------------- longarm
# THE STRETCHED (owner 2026-12-05: "I'm thinking something like that weird baby human looking alien in Alien Resurrection" - "it still needs change in colour and style"): a naked, hairless, WET thing that is
# nearly a person and nearly a baby - skin so thin it is pink-white and see-through (veins in blue, the ribs, the spine and every joint showing), a huge smooth head on a thin stalk of neck with a small, wide,
# wrong face (deep-set glossy eyes, a snub of a nose, a mouth that opens far too wide), a body pulled gaunt, arms that hang to the floor and end in long fingers with dark talons, and a bony stub of a tail.
# 105 px against Joe's 80. (First built as a pale grey-blue clothed figure with a long neck and a small head; the owner asked for the colour and the style to change.) It replaced the olive four-armed THE REACH
# (an insect on stilts, which the Deep already owned). The long arm's job is unchanged: the long reach.
NB_SKIN = pal('ecc4be', 'bf8aa6', '6a4680', 'fff0e8')           # pink-white flesh, violet shadows, a warm-white light: thin and wet
NB_FAR = pal('c69cae', '926c8e', '4e3868', 'e2c0c8')
NB_BONE = pal('f2ead2', 'd2c4a8', '8a7c70', 'fffaf0')           # what shows through where the skin is thinnest: knuckles, knees, ribs, the spine
NB_VEIN = (84, 98, 196, 255)                                     # blue veins under the skin...
NB_VEIN_R = (158, 60, 118, 255)                                  # ...and a few that are red
NB_ROSE = (222, 132, 152, 255)                                   # the flush at the ends: fingertips, toes, nose
NB_ROSE_D = (170, 86, 118, 255)
NB_MOUTH = (84, 12, 44, 255)
NB_GUM = (206, 98, 126, 255)
NB_TOOTH = (250, 244, 226, 255)
NB_EYE = (12, 8, 22, 255)
NB_SOCKET = (100, 60, 116, 255)
NB_CLAW = (46, 30, 54, 255)
NB_SPLIT = (120, 24, 56, 255)                                    # a split in the skin...
NB_LIP = (238, 156, 176, 255)                                    # ...and its raw, wet edge
STR_CANVAS_W = 56                                                # design columns: the strike's reach and the wind-up's raised arms need more than the shipped 46 columns (build() centres the figure in its cell)
STR_CANVAS_H = 64                                                # design rows: the raised arms of the wind-up stand above the head (the feet stay on the bottom row: `Y0` below is the headroom)
STR_STRIDE = 12.0                                                # the drawn stride: 2 x 12 x 2.0 / 1.33 s = 36 px/s is what WALK_DESIGN_SPEED in scripts/enemy_zombie_longarm.gd must say
# An arm is (upper-arm angle, forearm angle, upper-arm length, forearm length), the angles in degrees: 0 = straight down, + = forward, 180 = straight up. The near arm chops (up over its head, then forward and DOWN,
# longer than it hangs - the pull); the far one follows it up and is flung back as the near one lands. The strike's hand ends ~67 px in front of the sprite's centre: the long arm's ATTACK_RANGE (62) is that reach.
STR_ARM_NEAR = {'rest': (8.0, 12.0, 13.0, 12.0), 'wind': (222.0, 157.0, 13.0, 12.5), 'mid': (160.0, 100.0, 12.5, 14.5), 'strike': (80.0, 55.0, 11.5, 14.2)}
STR_ARM_FAR = {'rest': (-6.0, -2.0, 12.5, 11.5), 'wind': (222.0, 155.0, 11.5, 11.5), 'mid': (214.0, 130.0, 12.0, 12.5), 'strike': (-30.0, 8.0, 12.8, 11.8)}


def _mix(p, q, u):
    return tuple(a + (b - a) * u for a, b in zip(p, q))


def stretch(c, ph, pulse, walking, fr):
    a = ATK
    i = (fr - 3) if a is not None else None                      # the Attack strip's frame: frames() / build() draw frame i with fr = 3 + i
    wind = max(0.0, -a) if a is not None else 0.0
    strike = max(0.0, a) if a is not None else 0.0
    if i == 3:
        strike = 0.55                                            # the arm is over the top: the body is already falling into the blow
    Y0 = P.CH / K - 1.0 - G                                      # the headroom above the shipped 58-row grid: everything below is written for that grid and shifted down by it
    t = ph if walking else fr / 6.0
    sw = math.sin(2 * math.pi * t) if a is None else 0.0         # the slow sway of something too heavy-headed for its own legs
    bob = 0.7 * math.sin(4 * math.pi * ph) if walking else 0.3 * pulse
    fold = 3.0 + 3.5 * strike - 3.0 * wind + (1.0 if walking else 0.0)      # how far the shoulders hang forward of the hips: a stalking stoop; it rears up to cock the blow and folds into it
    hipx, hipy = 19.0, 39.0 + Y0 + bob
    shx, shy = hipx + fold + 0.4 * sw, 23.0 + Y0 + bob + 1.2 * wind
    S = (shx + 0.8, shy + 1.2)

    def vein(p, q, bow=0.8, col=NB_VEIN):                        # a vein under the skin: two short lines with a bend in them
        dx, dy = q[0] - p[0], q[1] - p[1]
        ln_ = math.hypot(dx, dy) or 1.0
        m = ((p[0] + q[0]) * 0.5 - dy / ln_ * bow, (p[1] + q[1]) * 0.5 + dx / ln_ * bow)
        P.limb(c, p, m, 0.35, one(col))
        P.limb(c, m, q, 0.35, one(col))

    def arm(far_):
        tab = STR_ARM_FAR if far_ else STR_ARM_NEAR
        S_ = (S[0] - (2.6 if far_ else 0.0), S[1])
        if a is None:
            swing = math.sin(2 * math.pi * (ph + (0.5 if far_ else 0.0))) if walking else 0.0
            th, fo, la, lf = tab['rest']
            th, fo = th + 5.0 * swing + 3.0 * sw * (-1.0 if far_ else 1.0), fo + 7.0 * swing + 4.0 * sw * (-1.0 if far_ else 1.0)       # (idle: the two arms sway out of step, like weights on strings)
        elif i == 3:
            th, fo, la, lf = tab['mid']
        else:
            th, fo, la, lf = _mix(tab['rest'], tab['wind'], wind) if a < 0 else _mix(tab['rest'], tab['strike'], strike)
        E = (S_[0] + la * math.sin(math.radians(th)), S_[1] + la * math.cos(math.radians(th)))
        W = (E[0] + lf * math.sin(math.radians(fo)), E[1] + lf * math.cos(math.radians(fo)))
        tone = NB_FAR if far_ else NB_SKIN
        P.limb2(c, S_, E, W, 3.0, 2.0, tone, near=not far_)
        if not far_:
            vein((S_[0] + (E[0] - S_[0]) * 0.15, S_[1] + (E[1] - S_[1]) * 0.15), (S_[0] + (E[0] - S_[0]) * 0.85, S_[1] + (E[1] - S_[1]) * 0.85), 0.5)
            vein((E[0] + (W[0] - E[0]) * 0.2, E[1] + (W[1] - E[1]) * 0.2), (E[0] + (W[0] - E[0]) * 0.9, E[1] + (W[1] - E[1]) * 0.9), -0.5, NB_VEIN_R)
        blob(c, E[0], E[1], 1.2, 1.2, NB_BONE, wet=False)                                                              # the elbow: all bone
        d = (math.sin(math.radians(fo)), math.cos(math.radians(fo)))
        perp = (-d[1], d[0])
        hc = (W[0] + d[0] * 1.5, W[1] + d[1] * 1.5)
        blob(c, hc[0], hc[1], 1.8, 1.8, tone, wet=False)                                                               # the palm
        blob(c, hc[0] + d[0] * 0.8, hc[1] + d[1] * 0.8, 1.0, 1.0, one(NB_ROSE), wet=False)                             # flushed at the knuckles
        for k, ln_ in ((-1.4, 3.8), (-0.45, 4.8), (0.45, 4.8), (1.4, 4.0)):                                            # long fingers, never quite still, each with a dark talon
            ln_ *= 1.0 + 0.10 * math.sin(4 * math.pi * t + k * 2.0 + (1.5 if far_ else 0.0)) if a is None else 1.0
            base = (hc[0] + perp[0] * k, hc[1] + perp[1] * k)
            tip = (base[0] + d[0] * ln_ + perp[0] * k * 0.5, base[1] + d[1] * ln_ + perp[1] * k * 0.5)
            P.limb(c, base, tip, 0.9, tone, near=not far_)
            dot(c, tip[0] - 0.5, tip[1] - 0.5, NB_ROSE_D, 2)
            P.limb(c, tip, (tip[0] + d[0] * 1.7, tip[1] + d[1] * 1.7), 0.5, one(NB_CLAW))

    # the tail: a bony stub, a few knuckles of spine that never finished, swinging a beat behind the body
    tw = math.sin(2 * math.pi * t - 0.9)
    tl = [(hipx - 2.6, hipy - 0.4), (hipx - 5.6 - 0.8 * tw, hipy + 3.4), (hipx - 6.6 - 1.8 * tw, hipy + 8.2)]
    P.limb2(c, tl[0], tl[1], tl[2], 2.2, 0.9, NB_FAR, near=False)
    for q_ in (0.45, 0.75, 1.0):
        dot(c, tl[0][0] + (tl[2][0] - tl[0][0]) * q_ - 0.5, tl[0][1] + (tl[2][1] - tl[0][1]) * q_ - 0.5, NB_BONE['m'], 2)
    arm(True)
    for far_ in (True, False):                                   # the legs: thin, knobbly, bent, ending in long bare feet
        f = step(ph + (0.5 if far_ else 0.0) + 0.25, hipx + (4.0 if far_ else -2.0) + 0.5 * sw, STR_STRIDE if walking else 0.0, 4.5 if walking else 0.0)
        f = (f[0], f[1] + Y0 + 0.5)                                                                                     # (+0.5: the planted foot's lowest row is the cell's last row, as every other kind's is: the dead body is laid on the same ground row)
        hip = (hipx + (1.0 if far_ else -1.0), hipy)
        knee = (hip[0] + 0.5 * (f[0] - hip[0]) + 3.6, (hip[1] + f[1]) * 0.5 + 0.6)
        ankle = (f[0], f[1] - 1.0)
        tone = NB_FAR if far_ else NB_SKIN
        P.limb2(c, hip, knee, ankle, 3.8, 2.2, tone, near=not far_)
        if not far_:
            vein((hip[0] + (knee[0] - hip[0]) * 0.2, hip[1] + (knee[1] - hip[1]) * 0.25), (knee[0] - 0.4, knee[1] - 0.6), 0.5)
        blob(c, knee[0], knee[1], 1.4, 1.4, NB_BONE, wet=False)                                                         # the knee: all bone
        P.limb(c, (ankle[0] - 0.6, f[1] - 0.9), (f[0] + 4.8, f[1] - 0.2), 1.9, tone, near=not far_)                      # a long bare foot...
        for tx in (3.2, 4.4, 5.6):                                                                                      # ...with long toes, flushed at the tips
            dot(c, f[0] + tx, f[1] - 0.8, NB_ROSE_D, 2)
    P.limb(c, (hipx, hipy - 1.0), (shx - 0.4, shy + 3.0), 4.4, NB_SKIN)                                                # the body: pulled gaunt
    blob(c, hipx, hipy - 0.6, 3.5, 2.8, NB_SKIN)                                                                       # the hips
    blob(c, shx - 0.5, shy + 3.8, 4.1, 5.4, NB_SKIN)                                                                   # the ribcage
    cx_ = shx - 0.5                                                                                                    # (the ribs: a dark line with a lit one under it, so they stand out like relief)
    for q, ry_ in enumerate((shy + 2.2, shy + 4.6, shy + 7.0)):
        x1, x0 = cx_ + 2.8 - 0.3 * q, cx_ - 2.4
        P.limb(c, (x1, ry_), (x0, ry_ + 1.8), 0.6, one((92, 52, 112, 255)))
        P.limb(c, (x1 - 0.2, ry_ + 1.0), (x0 + 0.3, ry_ + 2.7), 0.4, one(NB_SKIN['ll']))
    P.limb(c, (shx - 0.6, shy - 0.4), (shx + 3.0, shy + 0.4), 0.5, one(NB_SKIN['l']))                                  # a collarbone
    for y_, ax, bx, ay, by_ in ((shy + 10.2, -2.0, 1.4, 0.0, 0.6), (shy + 11.8, -0.8, 2.2, 0.3, -0.3)):              # the skin has split: two wet slits across the belly
        x_ = hipx + (shx - hipx) * ((hipy - y_) / (hipy - shy))
        P.limb(c, (x_ + ax, y_ + ay), (x_ + bx, y_ + by_), 0.55, one(NB_SPLIT))
        P.limb(c, (x_ + ax + 0.5, y_ + ay + 0.9), (x_ + bx - 0.3, y_ + by_ + 0.9), 0.35, one(NB_LIP))
    vein((cx_ + 1.2, shy + 1.0), (cx_ - 0.4, shy + 8.4), 0.9)
    for q in range(6):                                                                                                 # the spine stands out along the back, a bone at a time
        u = q / 5.0
        kx, ky = (hipx - 3.4) + ((shx - 4.8) - (hipx - 3.4)) * u, (hipy - 2.0) + ((shy + 0.4) - (hipy - 2.0)) * u
        dot(c, kx, ky + 0.6, NB_BONE['d'], 2)
        dot(c, kx, ky, NB_BONE['m'], 2)
        dot(c, kx + 0.5, ky - 0.3, NB_BONE['l'], 1)
    # the head: huge and smooth, hanging forward on a thin stalk of neck
    mo = 0.3 + 1.3 * strike + 0.8 * wind                                                                                # how far the mouth is open
    hd = (shx + 4.8 + 1.8 * sw + 3.0 * strike - 3.6 * wind + (1.4 if walking else 0.0), 10.4 + Y0 + 0.8 * bob - 2.4 * wind + 1.6 * strike + (0.5 * math.sin(2 * math.pi * t + 0.8) if a is None else 0.0))
    nb = (shx + 0.4, shy - 1.2)
    ha = (hd[0] - 1.8, hd[1] + 5.0)
    npts = [bez3(nb, (shx + 0.6, shy - 5.0), (ha[0] - 1.0, ha[1] + 2.8), ha, q / 7.0) for q in range(8)]
    for q in range(7):
        P.limb(c, npts[q], npts[q + 1], 3.0 + 0.6 * (q / 7.0), NB_SKIN)
    for q in range(1, 6):                                                                                               # the cords of the neck stand out
        P.limb(c, (npts[q][0] + 0.7, npts[q][1]), (npts[q + 1][0] + 0.7, npts[q + 1][1]), 0.5, one(NB_SKIN['d']))
    jx, jy = hd[0] + 2.2 + 0.2 * mo, hd[1] + 5.0 + 1.3 * mo
    blob(c, jx, jy, 2.0, 1.7, NB_SKIN, wet=False)                                                                       # the jaw, dropped as it opens
    blob(c, hd[0], hd[1], 4.8, 6.0, NB_SKIN)                                                                            # the skull: big, smooth, bald
    blob(c, hd[0] + 2.2, hd[1] + 3.2, 2.7, 2.4, NB_SKIN, wet=False)                                                     # a plump cheek
    vein((hd[0] - 2.8, hd[1] - 4.0), (hd[0] + 0.6, hd[1] - 1.4), 0.9)                                                  # veins across the dome
    vein((hd[0] - 3.6, hd[1] - 0.6), (hd[0] - 0.8, hd[1] + 1.6), -0.8)
    vein((hd[0] - 1.2, hd[1] - 5.0), (hd[0] + 2.2, hd[1] - 3.8), 0.5, NB_VEIN_R)
    ex, ey = hd[0] + 2.6, hd[1] + 0.9
    blob(c, ex, ey, 2.1, 1.9, one(NB_SOCKET), wet=False)                                                                # the eye socket, deep-set
    blob(c, ex + 0.1, ey, 1.55, 1.4, one((246, 236, 240, 255)), wet=False)                                              # the white of a human eye...
    blob(c, ex + 0.75, ey + 0.1, 0.95, 1.05, one(NB_EYE), wet=False)                                                    # ...with a big dark iris, looking straight at you
    dot(c, ex + 0.3, ey - 0.5, (255, 255, 255, 255), 1)
    P.limb(c, (hd[0] + 1.2, hd[1] - 0.8), (hd[0] + 4.4, hd[1] - 0.6), 0.5, one(NB_SKIN['dd']))                          # the brow
    blob(c, hd[0] + 4.8, hd[1] + 2.6, 0.95, 0.8, one(NB_ROSE), wet=False)                                               # a snub of a nose
    dot(c, hd[0] + 5.0, hd[1] + 2.6, NB_ROSE_D, 1)
    my = hd[1] + 4.4 + 0.45 * mo
    blob(c, hd[0] + 3.0, my, 2.4 + 0.3 * mo, 0.55 + 0.95 * mo, one(NB_MOUTH), wet=False)                                # a mouth far too wide: a notch in the profile, a gape when it screams
    for tx in (1.0, 2.0, 3.0, 4.0):                                                                                     # small teeth, in two rows
        dot(c, hd[0] + tx, my - 0.5 - 0.95 * mo, NB_TOOTH, 2)
        if mo > 1.0:
            dot(c, hd[0] + tx + 0.3, my + 0.5 * mo, NB_TOOTH, 2)
    arm(False)


# ------------------------------------------------------------------------------------------------------------------------------------- spitter
def gullet(c, ph, pulse, walking, fr):
    """THE SPITTER: THE TICK (owner 2026-12-02: "spitter and regular look way too similar in style... they don't look like horror creatures out of Lovecraft, they feel like silly aliens... the big green glob is massive,
    way too big... googly eyes"). Nothing like the husk now: no eyes at all and no big mouth. A bloated, glossy, mottled SAC of a body on six thin jointed legs, bristling with wiry hairs, warts along its back, and a long rubbery
    SIPHON that curves up and forward from its front to a small puckered tip. The acid is a small pale bladder you can see swelling under the skin at the siphon's root. ATTACK = the siphon rears back and up and the bladder swells
    (the tell), then it whips forward and down and the tip throws a thin stream."""
    skin = pal('3e3250', '261e34', '120c1c', '78668e')
    far = pal('241c30', '160f20', '0a0610', '4a3c5c')
    wart = pal('6a5a78', '423650', '221a2c', '9c8ab0')
    acid = pal('a8e840', '5aa020', '2a5a10', 'e4ffa0')
    tube = pal('7a4a5e', '502838', '28101c', 'b07890')
    t = (fr / 6.0) if not walking else ph * 2.0
    a_ = ATK
    wind = (-a_ if a_ < 0 else 0.0) if a_ is not None else 0.0
    strike = (a_ if a_ > 0 else 0.0) if a_ is not None else 0.0
    bob = 0.7 * math.sin(4 * math.pi * ph) if walking else 0.5 * pulse
    if a_ is not None:
        bob = 1.6 * wind if a_ < 0 else -0.8 * strike                                  # it sinks onto its legs to rear, rises as it lashes
    cx, cy = 17.0, 34.0 + bob
    sw = math.sin(2 * math.pi * t)
    # the legs: six, thin, jointed the wrong way (the knee up over the back), three a side; the far three darker
    for k, (hx, home, ph_off) in enumerate(((9.0, 4.0, 0.0), (15.0, 12.0, 0.5), (21.0, 20.0, 0.25))):
        f = step(ph + ph_off + 0.25, home + 1.0, 6.0 if walking else 0.0, 3.0)
        leg(c, (hx + 1.0, cy + 8.0), (f[0] - 2.0, f[1]), -4.5, 1.6, 1.1, far, near=False)
    # the body: a sac, heavier behind, tilted; a seam of lighter skin down its flank and wet warts
    blob(c, cx - 1.0, cy + 1.0, 11.6 + 0.4 * pulse, 9.6 - 0.3 * pulse, skin)
    blob(c, cx + 7.0, cy - 0.5, 6.4, 6.4, skin, wet=False)
    for (x, y, r) in ((cx - 6.0, cy - 7.0, 1.5), (cx - 1.0, cy - 8.6, 1.2), (cx + 4.0, cy - 7.4, 1.4), (cx - 8.6, cy - 1.0, 1.1), (cx - 3.0, cy + 6.4, 1.2)):
        blob(c, x, y, r, r, wart, wet=False)
    for i in range(12):                                                                # wiry bristles standing off the back and the flank, each its own length and lean
        ang = math.pi * (1.02 + 0.075 * i)
        x0, y0 = cx - 1.0 + 11.2 * math.cos(ang), cy + 1.0 + 9.4 * math.sin(ang)
        ln = 2.2 + 1.8 * abs(math.sin(i * 2.3))
        P.limb(c, (x0, y0), (x0 + ln * math.cos(ang + 0.35 * math.sin(i * 1.7)), y0 + ln * math.sin(ang + 0.35 * math.sin(i * 1.7))), 0.7, one('120c1c'))
    # the bladder: a pale acid bulge under the skin on the sac's front, swelling (small: you see it through the skin, it is not a thing on top of it)
    fill = 0.35 + 0.25 * math.sin(2 * math.pi * t - 1.2)
    if a_ is not None:
        fill = 0.35 + 0.65 * wind if a_ < 0 else 1.0 - 0.6 * strike
    br = 1.5 + 1.3 * fill
    blob(c, cx + 6.5, cy - 0.5, br, br * 0.85, pal('7ab838', '4a7a1c', '264a0e', 'c4f070'), wet=True)
    # the SIPHON: short, thick and HOOKED like a gooseneck: from the front of the sac up, over, and down to a small puckered tip
    base = (cx + 9.0, cy - 3.5)
    if a_ is None:
        top = (cx + 12.5 + 0.8 * sw, cy - 13.5)
        tip = (cx + 19.0 + 1.2 * sw, cy - 7.0 + 0.8 * math.sin(2 * math.pi * t + 1.0))
    elif a_ < 0:
        top = (cx + 8.0 - 2.0 * wind, cy - 15.0 - 2.0 * wind)                          # rears back and up
        tip = (cx + 11.0 - 4.0 * wind, cy - 8.0 - 6.0 * wind)
    else:
        top = (cx + 15.0 + 3.0 * strike, cy - 9.0 + 4.0 * strike)                      # whips forward and down
        tip = (cx + 22.0 + 7.0 * strike, cy - 2.0 + 6.0 * strike)
    q1 = (base[0] + 1.6, (base[1] + top[1]) * 0.5)
    segs = (base, q1, top, ((top[0] + tip[0]) * 0.5 + 1.2, (top[1] + tip[1]) * 0.5 - 0.6), tip)
    for i in range(4):
        P.limb(c, segs[i], segs[i + 1], 4.0 - 0.7 * i, tube)
    for i in (1, 2, 3):                                                                # rings along it, like a hose
        px_, py_ = segs[i]
        blob(c, px_, py_, 1.0, 1.0, pal('3a1c2a', '24101a', '100608', '7a4458'), wet=False)
    gape = 0.7 + 1.0 * strike
    blob(c, tip[0], tip[1], 2.0 + 0.4 * gape, 2.0 + 0.4 * gape, pal('9a5a70', '5a2e40', '2a1020', 'd08aa0'), wet=False)     # the puckered tip: small
    blob(c, tip[0] + 0.3, tip[1] + 0.1, 1.0 + 0.5 * gape, 1.0 + 0.5 * gape, one('14040a'), wet=False)
    for q in range(6):
        an = 2.0 * math.pi * q / 6.0
        c.put(tip[0] + (2.2 + 0.3 * gape) * math.cos(an), tip[1] + (2.2 + 0.3 * gape) * math.sin(an), (222, 206, 168, 255))
    if strike > 0.0:                                                                   # a thin stream, drops thinning as they go
        for i in range(1, 7):
            u = i / 6.0
            blob(c, tip[0] + 2.2 * i * (0.6 + 0.4 * strike), tip[1] + 1.0 * i + 0.25 * i * i, max(0.5, 1.2 - 0.6 * u), max(0.5, 1.2 - 0.6 * u), acid, wet=(i < 2))
    else:
        drip(c, tip[0], tip[1] + 2.0, t + 0.3, acid['m'], acid['l'], length=4.0)
    for k, (hx, home, ph_off) in enumerate(((7.0, 2.0, 0.5), (13.0, 9.0, 0.0), (19.0, 16.0, 0.75))):       # the near legs
        f = step(ph + ph_off + 0.25, home + 1.0, 6.0 if walking else 0.0, 3.0)
        leg(c, (hx + 1.0, cy + 8.6), (f[0] - 2.0, f[1]), -4.5, 1.9, 1.3, skin, near=False)
        c.rect(f[0] - 3, f[1], f[0] - 1, f[1], P.rgb('0a0610'))


# THE CHIMERA (round 51c; owner 2026-12-06: "Wire it all yeah"): the long-arm slot's final creature - the Knot and the Braid made one. The DRAWING stays where the owner saw it (`enemy_concepts_g.cross_c`: one drawing
# per thing - the concept sheets, the roster sheet and these strips call the same function); this module only builds its strips. It is imported on first use: the concept modules say `import creatures as C`.
CHIMERA_CX = 60.0               # the heap's centre column in that drawing (design px): the cell is centred on THE HEAP (not on the whole figure's bbox), so the node's origin is the heap the player hits and the whips reach out of the
#                                 cell's right half (flipped: the left)


def chimera(c, ph, pulse, walking, fr):
    import enemy_concepts_d as D
    import enemy_concepts_e as E
    import enemy_concepts_g as G
    del D.GLOWS[:]                                          # the drawing notes its light sources and sparks as it goes: this frame's only
    del E.EMBERS[:]
    G.cross_c(c, ph, pulse, walking, fr)


def chimera_glow(c, walking, fr):
    """Laid after the grade / outline / rim passes (what `enemy_concepts_e.render_e` does): the heart's ember light on the cords, then the sparks that drift off it."""
    import enemy_concepts_d as D
    import enemy_concepts_e as E
    old = D.LIGHT_TINT
    D.LIGHT_TINT = E.EMBER
    try:
        D.post_glow(c.im, K)
        E.lay_embers(c.im, K)
    finally:
        D.LIGHT_TINT = old


# THE POD (round 51d; owner 2026-12-06 "Wire it all yeah"): the spitter slot's creature - the small walking plant (an ivory husk on six woody legs, a shut bud that floods plum and splits open to spit). The DRAWING stays where the
# owner saw it (`enemy_concepts_f.pod_b_small`: one drawing per thing); this module only builds its strips. The spit itself (the glob) is the game's own sprite (`spit_projectile`), so the globs, the mucus and the splats the concept
# lays on its sheets are NOT laid here. Imported on first use, like the Chimera.
POD_CX = 46.0                   # the body's centre column in that drawing (design px): the cell is centred on THE BODY, so the node's origin is the body the player hits (the roots it trails behind it would drag a bbox centre back)


def pod(c, ph, pulse, walking, fr):
    import enemy_concepts_d as D
    import enemy_concepts_f as F
    for lst in (F.LAMPS, F.GLOBS, F.MUCUS, F.SPLATS):      # the drawing notes its lamp (and, in a strike, a glob) as it goes: this frame's only
        del lst[:]
    F.FLIGHT[0] = F.ORIGIN[0] = None
    F.GROUND[0] = D.ground()
    F.pod_b_small(c, ph, pulse, walking, fr)


def pod_glow(c, walking, fr):
    """Laid after the grade / outline / rim passes: the acid in the bud's bowl lights the body round it (the concept's lamp, baked: the strips are prerendered)."""
    import enemy_concepts_f as F
    F.HALO[0] = True
    F.lay_lamps(c.im, K)


def _muzzle(name, key, ph, atk, fr):
    """Where a plant's spit leaves the bud in the pose drawn with attack phase `atk`, as (px forward of the body's centre, px above the floor) at the kind's own scale: the numbers the script reads (monsters.json 'muzzle').
    `key` is the concept's release record for that drawing (`enemy_concepts_f.RELEASE`)."""
    global ATK
    k = SCALE[name]
    with at_scale(k, CANVAS_W.get(name), CANVAS_H.get(name)):
        import enemy_concepts_f as F
        c = P.Cel()
        ATK = atk
        try:
            KINDS[name](c, ph, 0.0, False, fr)
        finally:
            ATK = None
        x, y, gy, _k, cx = F.RELEASE[key]
        return (x - cx) * k, (gy - y) * k


def pod_muzzle(ph, atk, fr):
    """The Pod's: where its level glob leaves the bud (tests/pod_test.gd checks the script against it)."""
    return _muzzle('spitter', 'podw', ph, atk, fr)


# THE BULB (round 51e; owner 2026-12-06 "Wire it all yeah"): the big, rooted plant - the Pod's own plant (the ivory husk, the shut bud that floods plum and splits open) 189 x 110 px, never moving. The DRAWING stays where the owner saw
# it (`enemy_concepts_f.pod_b_big`, the combined design: not `bulb_a_big`, the first colourway that was plum all the time); this module builds its strips, and (`write_mucus`) the sprites of its four globs and of the gloop they
# leave - the concept lays those on its sheets, the game's own nodes draw them here. Imported on first use, like the Pod.
BULB_CX = 68.0                  # the body's centre column in that drawing (`pod_b_big`'s own `cx`, design px): the cell is centred on THE BODY, so the node's origin is the body the player hits


def bulb(c, ph, pulse, walking, fr):
    import enemy_concepts_d as D
    import enemy_concepts_f as F
    for lst in (F.LAMPS, F.GLOBS, F.MUCUS, F.SPLATS):      # the drawing notes its lamp (and, in a strike, its globs) as it goes: this frame's only
        del lst[:]
    F.FLIGHT[0] = F.ORIGIN[0] = None
    F.GROUND[0] = D.ground()
    old = F.VINES[0]
    F.VINES[0] = False                                      # the vines up the wall behind it are scenery (the concept's measuring mode): the corridor's wall is the game's, and so are its vines (docs/OVERGROWTH.md)
    try:
        F.pod_b_big(c, ph, pulse, walking, fr)
    finally:
        F.VINES[0] = old


def bulb_muzzle(ph, atk, fr):
    """Where the Bulb's globs leave the bud: (px forward of the body's centre, px above the floor)."""
    return _muzzle('bulb', 'pod', ph, atk, fr)


KINDS = {'standard': husk, 'overgrown': overgrown, 'crawler': ooze, 'crawler_half': ooze_half, 'flyer': seam, 'big': bulk, 'longarm': chimera, 'spitter': pod, 'bulb': bulb}
GLOW = {'flyer': lambda c, walking, fr: SM.glow(c, ATK, walking, fr), 'longarm': chimera_glow, 'spitter': pod_glow, 'bulb': pod_glow}      # kinds that are LIGHT: their light is laid on AFTER the grade / outline / rim passes (on empty pixels only)
GRADE_OF = {'overgrown': 'standard', 'longarm': 'cross', 'spitter': 'podw', 'bulb': 'pod'}      # the tone table a kind is graded with when it is not its own name (creatures_hd.py; the Stretched's 'longarm' tones stay for its concept sheets, the Gullet's 'spitter' ones for its)
SHRIVEL = ('spitter', 'bulb')                                  # the plants: they do not fall over and burst, they dry up and sag (`_wither` / `_shrivel_body` in build)


def frames(name, kind, glow=True):
    """-> [(image, {})]: the idle breathes over 6 frames, the walk is the people's 12. Every frame knows its number, so things can happen ONCE in a
    cycle (a boil goes, a mouthful comes up) rather than only swing back and forth. `glow=False` leaves the kind's own light off (a plant that is dying has none)."""
    out = []
    n = P.WALK_N if kind == 'walk' else 6
    for i in range(n):
        c = P.Cel()
        if kind == 'walk':
            KINDS[name](c, i / float(n), math.sin(2 * math.pi * i / float(n) * 2.0), True, i)
        else:
            KINDS[name](c, 0.0, math.sin(2 * math.pi * i / 6.0), False, i)
        HD.grade(c.im, GRADE_OF.get(name, name))             # the refinement pass: hue-shifted shadows and lights, a mottle (tools/art/creatures_hd.py)
        P._outline(c, (26, 14, 34), 0.8)                     # the things keep their hard line: it is the people who are soft
        HD.rim(c.im, GRADE_OF.get(name, name))               # ...and a cool rim light inside it, a hot specular on each mass
        if name in GLOW and glow:                            # the kinds that are light: laid after the passes, on empty pixels only (an outline round a spark would be a dark halo)
            c.px = c.im.load()
            GLOW[name](c, kind == 'walk', i)
        out.append((c.im, {}))
    return out


# ============================================================================================================================================
# IN THE GAME (owner 2026-11-14: "the second one… the corridors and enemies in play"): every monster as a full set of the animations the enemy scripts
# play — Idle, Walk, Attack, Hit, Death and Dead_Dead — in a sheet and a SpriteFrames resource that drops into the old enemy scenes.
#
#     python3 tools/art/creatures.py [--regen]  ->  assets/monsters/<kind>/<Anim>.png  <kind>_frames.tres  monsters.json
#
# Each monster is drawn at its OWN scale (`SCALE`) so its height in the world matches the enemy it replaces (the old art was 28-36 texels tall at the
# scene's 3x; this is drawn at whole-pixel blocks of 2, so the sprite's scale in the scene is 1). Attack, Hit and Death are made from the same drawing:
# the attack re-renders it with the pulse at its widest and drives it forward; the hit throws it back, squashed, in a white flash; the death rolls it
# off its feet and lets it spread. Everything stands on the cell's bottom row, centred on the cell, facing right (the game flips it).
# ============================================================================================================================================
import json
import os

from PIL import Image, ImageDraw

# (watched in the game: the louse at 2.0 was 130 px long, the reach at 1.5 filled the corridor's height; the old fuzz at 1.9 was 74 x 53 px (87 x 74 screaming) and "dominated the screen" — owner 2026-12-03: "the flying enemy is crazy big. I think
# reduce the size by half". The Seam's own SCALE (1.5, creatures_seam.py) keeps that: its mass is ~29 x 41 px, ~37 wide shrieking. Nothing else changes with it: the scene keeps its sprite at the origin and EnemyFeet lifts the drawn feet to the player's
# line by measurement (Idle frame 0's lowest pixel: the falling bead), so the hover's `_h` is the air under that pixel — see scripts/enemy_zombie_flyer.gd MASS_DROP.)
SCALE = {'standard': 2.0, 'overgrown': 2.0, 'rotten': 2.0, 'crawler_rotten': 1.9, 'crawler': 1.9, 'crawler_half': 1.9, 'flyer': SM.SCALE, 'big': 2.0, 'longarm': 1.4, 'spitter': 1.6, 'bulb': 1.6}      # (a half is drawn at the Bloated's own pixel size: the heap is what is smaller; the Pod at the 1.6 the owner saw it at: 102 x 77 px idle)
GOO = {'standard': ('b02840', '6a1028', '2a0612'), 'crawler': ('a83a4c', '5a1a28', '240810'), 'flyer': ('8a7c96', '4a3e58', '1a1026'), 'big': ('8a6a78', '4a3446', '24182c'),
       'longarm': ('8a2a34', '4c1218', '200608'), 'spitter': ('a4ff2a', '3ab81e', '167a2a'), 'bulb': ('a4ff2a', '3ab81e', '167a2a')}
GOO['overgrown'] = ('5a4a28', '34301a', '14160c')     # sap and rot, not blood
GOO['rotten'] = GOO['crawler_rotten'] = ('6e5c2c', '3e3218', '181109')      # what is left when flesh has gone to water
GOO['crawler_half'] = GOO['crawler']                  # the same flesh, the same puddle
ANIMS = (('Idle', 6, 6.0, True), ('Walk', 12, 9.0, True), ('Attack', 10, 12.0, True), ('Hit', 4, 8.0, True), ('Death', 12, 10.0, False), ('Dead_Dead', 1, 1.0, True))
RISE_FRAMES = 18                                      # the getting up itself; the strip has three before it: lying, and two twitches
RISE = ('Rise', 3 + RISE_FRAMES, 12.0, False)          # ...and, for the kinds that can be found lying on a flat's floor, the strip that gets them up (`husk_rise`)
RISES = ('standard', 'overgrown', 'rotten')


def anims_of(name):
    return ANIMS + ((RISE,) if name in RISES else ())


# PER-KIND FEEL (a kind only appears here if its drawing needs something the shared transforms below do not give it; every other kind takes the defaults, bit for bit):
CANVAS_W = {'overgrown': 54, 'longarm': 200, 'spitter': 100, 'bulb': 132, 'flyer': SM.CANVAS_W}                           # design columns of the drawn canvas where the shipped 46 are too narrow (the Chimera's lashes reach 174 px right of its heap: 200 columns x 1.4)
CANVAS_H = {'longarm': 82, 'spitter': 64, 'bulb': 80, 'flyer': SM.CANVAS_H}                            # ...and design rows where the shipped 58 are too few (the Chimera's cable arches 70 px up; the feet stay on the bottom row)
CELL_WIDE = {'big': 1.7, 'longarm': 3.2, 'spitter': 1.9, 'bulb': 1.8, 'flyer': SM.CELL_WIDE}             # the cell's width as a multiple of its height (default 1.4): what the DEATH spreads to (the big's was clipped at 1.4; a 108 px figure falling backward needs more)
ATTACK_FEEL = {'crawler': {'lunge': 2.4, 'squash': 1.0},              # THE BITE MUST REACH (owner 2026-12-07, from the creature GIFs: "the bloated doesn't appear to get actually that close to look like a connecting attack"). Measured: it halts 68 px from
               'crawler_half': {'lunge': 2.3, 'squash': 1.0}}          # Joe's centre (60 on floors 29-30), and the default lunge put its snout 58 px out at the blow - 3 px into his 13 px of body - so the bite only grazed the air in front of him.
#                                                                        2.4 x the default shift (6.4 design px at the strike) puts it 75 px out, 7 past his centre (the Deep overshoots by 10): the lunge IS the bite, so the strip is what changed, not a number. A half halts ~56 px
#                                                                        out and its drawn snout was 42 (its lunge was scaled by HALF_SIZE with the heap): 2.3 puts it 61 out. The wind-up now rears back further too, which is the tell a bigger snap needs.
POOL_SIZE = {'crawler_half': HALF_SIZE, 'longarm': 1.25}                     # the puddle a death leaves, as a fraction of the default's radius (a half's is its own size)
HIT_FEEL = {'longarm': {'squash': 1.0, 'rock': 0.4}, 'bulb': {'squash': 0.5, 'rock': 0.25, 'push': 0.0}}       # the hit's squash and its rock about the feet, scaled: a low heap is squashed like a blob and barely rocks (its whips would swing 12 px at the default)
DEATH_FEEL = {'longarm': {'dx': 3.0, 'sx': 0.30, 'sy': 0.80, 'rot': 0.0}}   # the death's backward slide, its widening, its compression and its fall (the default is 9, 0.25, 0.45 and 84 degrees over): a heap does not topple, it slumps and spreads
OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'monsters'))


@contextmanager
def at_scale(k, wd=None, ht=None):
    """Draw at scale `k` (the people's module and this one both read it), on a canvas `wd` columns wide / `ht` rows tall (design px) where the shipped grid is too small."""
    global K
    old = (P.K, P.CW, P.CH, K)
    P.K, P.CW, P.CH, K = k, int((P.W if wd is None else wd) * k), int((P.H if ht is None else ht) * k), k
    try:
        yield
    finally:
        P.K, P.CW, P.CH, K = old


def _ease(t):
    return t * t * (3.0 - 2.0 * t)


def _xform(im, foot, dx=0.0, sx=1.0, sy=1.0, rot=0.0):
    """Scale about `foot`, rotate about it (degrees, + clockwise), then shift by dx — nearest-neighbour, so it stays a pixel drawing."""
    a = math.radians(rot)
    ca, sa = math.cos(a), math.sin(a)
    fx, fy = foot
    # forward: p' = foot + dx + R * S * (p - foot);  inverse for PIL
    def inv(x, y):
        px, py = x - fx - dx, y - fy
        qx, qy = ca * px + sa * py, -sa * px + ca * py
        return fx + qx / sx, fy + qy / sy
    x0, y0 = inv(0, 0)
    x1, y1 = inv(1, 0)
    x2, y2 = inv(0, 1)
    return im.transform(im.size, Image.AFFINE, (x1 - x0, x2 - x0, x0, y1 - y0, y2 - y0, y0), Image.NEAREST)


def _flash(im, k):
    """Blend toward white (a hit): k 0..1, only where it is drawn."""
    px = im.load()
    out = im.copy()
    op = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                op[x, y] = (int(r + (255 - r) * k), int(g + (255 - g) * k), int(b + (255 - b) * k), a)
    return out


def _pool(size, foot, name, radius):
    """The stuff it leaves on the floor: three flat ellipses on the feet row, darker at the edge."""
    c1, c2, c3 = (P.rgb(h) for h in (GOO['rotten'] if ROTTEN else GOO[name]))
    im = Image.new('RGBA', size, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    fx, fy = foot
    for (col, k) in ((c3, 1.0), (c2, 0.78), (c1, 0.46)):
        rx, ry = radius * k, max(1.0, radius * 0.16 * k)
        d.ellipse([fx - rx, fy - ry, fx + rx, fy + ry * 0.5], fill=col)
    return im


# THE PLANTS SHRIVEL (round 51d; owner 2026-12-05: "defeating a plant enemy, they shrivel up and that's fine. Player can walk past them."): a plant does not fall over and burst, it dries where it stands - the green, the ivory and
# the plum go out of it toward the tones of a leaf that has died on the vine (the shading stays), and it sags and leans over as its legs give. What is left (Dead_Dead) is a dry husk that blocks nothing.
WITHER_RAMP = ((0.00, (30, 24, 16)), (0.25, (74, 60, 34)), (0.55, (117, 97, 47)), (0.80, (156, 134, 64)), (1.00, (194, 173, 94)))      # a dead leaf by lightness (tools/art/growth.py DRY, enemy_concepts_f.DEAD)


def _wither(im, amount):
    """Pull every drawn pixel toward the dead-leaf ramp by its own lightness (0 = untouched, 1 = fully dry): the shading stays, the colour of the living plant goes."""
    px = im.load()
    out = im.copy()
    op = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            lum = (0.3 * r + 0.59 * g + 0.11 * b) / 255.0
            for (l0, c0), (l1, c1) in zip(WITHER_RAMP, WITHER_RAMP[1:]):
                if lum <= l1:
                    u = (lum - l0) / (l1 - l0)
                    dry = tuple(c0[i] + (c1[i] - c0[i]) * u for i in range(3))
                    break
            else:
                dry = WITHER_RAMP[-1][1]
            op[x, y] = (int(r + (dry[0] - r) * amount), int(g + (dry[1] - g) * amount), int(b + (dry[2] - b) * amount), a)
    return out


def _shrivel_frame(src, foot, t, k, sag=0.52, lean=7.0):
    """Frame of a plant's Death at time `t` (0..1): drying from the first frame, dry by 0.7, sagging onto its legs and leaning over."""
    e = _ease(t)
    body = _wither(src, min(1.0, t / 0.7) ** 0.8)
    return _xform(body, foot, dx=-1.5 * k * e, sx=1.0 + 0.10 * e, sy=1.0 - sag * e * e, rot=lean * e)


# THE BLOATED BURSTS (round 51b; owner 2026-12-05: "when it dies it should explode into two smaller, weaker, but faster and more dangerous halves"). Its Death strip is the burst: the heap swells and flashes (the blow),
# goes off in a spray of gobbets, and what is left slumps flat in a spreading puddle while the gobbets fly, fall and land as splats. The two halves are NOT in this strip - they are the game's own nodes
# (scripts/enemy_zombie_crawler_half.gd), thrown out of it the instant it dies - so the strip shows a burst, never two creatures.
BURST_BITS = 13                                        # gobbets thrown out
BURST_GRAVITY = 1100.0                                 # px / s^2 on the gobbets (a frame of the Death strip is 0.1 s)
BURST_SWELL = ((1.10, 1.28, 0.80), (1.28, 1.02, 0.45), (1.42, 0.70, 0.22))     # per frame: the heap's width and height (x the idle's) and its white flash
BURST_FALLS = (1.42, 1.22, 1.00, 0.86, 1.05, 0.97, 1.0, 1.0, 1.0)             # ...and from there on it is empty: how high its skin (`ooze_dead`) stands as it comes down, a frame each


def _burst_frame(i, src, foot, k, wide, ch):
    """The Bloated's Death, frame `i` of 12: the swelling heap, its puddle and the gobbets, in the placed cell (wide x ch). Drawn inside `at_scale(k, ...)`."""
    t = i / 11.0
    if i < len(BURST_SWELL):
        sx, sy, fl = BURST_SWELL[i]
        body = _flash(_xform(src, foot, dx=-1.0 * k * _ease(t), sx=sx, sy=sy), fl)
    else:                                                                          # (round 59: it was the heap at a tenth of its height, and then it jumped up again into the drawing)
        body = _xform(lying('crawler', k, wide, ch), foot, sy=BURST_FALLS[i - len(BURST_SWELL)])
    # the gobbets: a fixed fan thrown up and out of the heap's middle, drawn in the cell's own pixels, then graded / outlined like the body
    old = (P.CW, P.CH)
    P.CW, P.CH = wide, ch
    try:
        c, behind = P.Cel(), P.Cel()
        rng = random.Random(51)
        flesh = pal('a04c5c', '60222e', '2a0c16', 'd09098')
        pus = pal('d8c890', 'a08850', '5a4a28', 'f4ecc0')
        x0, floor = wide / 2.0, ch - 1.0
        tau = 0.05 + 0.1 * i
        h0 = 16.0 * k / 1.9                                                        # where in the heap they leave from: about its middle
        for q in range(BURST_BITS):
            a = (q + rng.uniform(0.15, 0.85)) / BURST_BITS
            where = (a - 0.5) * 2.0 * rng.uniform(46.0, 70.0) * k / 1.9            # the spot each comes down on (px from the heap's middle), so none is thrown out of the cell
            vy = -(rng.uniform(55.0, 120.0) if q % 4 == 3 else rng.uniform(170.0, 340.0))      # every fourth is a low spray sideways, the rest go up and over
            land = (-vy + math.sqrt(vy * vy + 2.0 * BURST_GRAVITY * h0)) / BURST_GRAVITY
            vx = where / land
            r = rng.choice((2.5, 3.0, 3.5, 4.0, 5.0, 6.0, 7.0)) * k / 1.9
            vx *= min(1.0, (wide / 2.0 - r * 1.7 - 3.0) / max(1.0, abs(where)))      # (round 59: the splat's own width counts too, or it is cut at the cell's edge)
            tone = pus if rng.random() < 0.3 else flesh
            x, y = x0 + vx * min(tau, land), floor - h0 + vy * tau + 0.5 * BURST_GRAVITY * tau * tau
            back = (q * 5) % 13 * 0.55 * k / 1.9                                   # how far back on the floor it comes down (they lay in a row along the cell's last line)
            if y >= floor - back - r * 0.5:                                        # landed: a flat splat where it came down, with what flew off it
                on = behind if back > 2.6 else c
                spilt = pal('b8a46c', '8a7442', '4c3c20', 'dccfa0') if tone is pus else tone
                for d, up, w_, h_ in ((0.95, 0.10, 0.62, 0.26), (-0.90, -0.04, 0.72, 0.30), (0.0, 0.0, 1.05, 0.44)):      # (one even ellipse was a plate)
                    blob(on, (x + d * r) / k, (floor - 1.0 - back - up * r) / k, r * w_ / k, r * h_ / k, spilt, wet=False)
                for d, up in ((-1.95, 0.25), (1.75, -0.2), (2.35, 0.3)):
                    if r > 3.0:
                        on.raw(int(x + d * r), int(floor - 1.0 - back - up * r * 0.6), tone['d'])
            else:
                blob(c, x / k, y / k, r / k, r * 0.85 / k, tone)
        for cel in (behind, c):
            HD.grade(cel.im, 'crawler')
            P._outline(cel, (26, 14, 34), 0.8)
            HD.rim(cel.im, 'crawler')
    finally:
        P.CW, P.CH = old
    floor_ = spilled('crawler', k, wide, ch, min(1.0, 0.2 + 0.8 * min(1.0, t / 0.5) ** 0.6))
    floor_.alpha_composite(behind.im)
    out = set_down(floor_, body)
    out.alpha_composite(c.im)
    return out


# THE BODIES (round 59; owner 2026-12-23: "what does need fixing is the dead body of enemies. The asset is unfinished"). The Servant's and the Deep's body was the standing drawing tipped over ABOUT ITS FEET, so all of it
# that swung below the floor row was cut away (half a body beside a puddle nobody lay in); the Bloated's puddle ran off both sides of the cell; the Chimera was itself at a fifth of its height, a smear. Each now has a
# body DRAWN lying on the floor, whole, in the middle of its cell, in an uneven puddle, and its fall ends in that very drawing. (The plants' husks and the Seam's mark were right and are not touched.)
# Drawn in design px with x from the cell's middle; the floor is G.
def _puddle(c, X, half, name, seed=3):
    """What ran out of it, seen along the floor: an uneven pool with a NEAR edge as well as a far one (it was the upper half of an ellipse standing on the cell's last row, so it ended in a ruled line), a dark
    skin at the rim, lit where the light lies on it, a few drops thrown clear."""
    c1, c2, c3 = (P.rgb(h) for h in (GOO['rotten'] if ROTTEN else GOO[name]))
    lit = tuple(min(255, int(v * 1.35) + 24) for v in c1[:3]) + (255,)
    r = random.Random(seed)
    last = int(math.ceil((G + 1.0) * K)) - 1
    n = half * K
    deep = 2.7 * K * min(1.0, half / 26.0) ** 0.6                                        # half of it, from the far edge to the near one
    mid = last + 0.5 - deep
    runs = [(0.0, 0.04, 0.60, 0.96), (-0.44, -0.08, 0.44, 0.70), (0.42, -0.10, 0.44, 0.66), (0.80, 0.10, 0.20, 0.36), (-0.84, 0.10, 0.16, 0.32)]      # (where, how far across, how deep) of what it ran into
    ph = [r.uniform(0, 6.28) for _ in range(3)]
    for y in range(int(mid - deep) - 1, last + 1):
        for x in range(int(X * K - n) - 1, int(X * K + n) + 2):
            u, v = (x + 0.5 - X * K) / n, (y + 0.5 - mid) / deep
            wob = 0.07 * math.sin(6.0 * u + ph[0]) + 0.03 * math.sin(13.0 * u + ph[1] + 2.0 * v)
            f = max((1.0 - math.hypot((u - a) / w, (v - b) / d)) * d for a, b, w, d in runs) + wob * 0.8
            if f <= 0.0:
                continue
            col = c3 if f * deep < 1.0 else (c2 if f * deep < 2.0 or v < -0.35 else c1)
            if col is c1 and 0.08 < v < 0.34 and math.sin(11.0 * u + ph[2]) > 0.66:
                col = lit
            c.raw(x, y, col)
    for side, off, back, rx, ry in ((-1, 2.2, 1.4, 1.5, 0.75), (-1, 5.2, 3.0, 0.9, 0.5), (-1, 4.4, 0.3, 0.8, 0.5), (1, 1.8, 0.5, 1.4, 0.7), (1, 5.4, 1.4, 1.0, 0.55), (1, 8.0, 0.2, 0.7, 0.45)):
        rx, ry = rx * K, ry * K                                                          # the drops: round things on a floor, each on its own row, never cut by the cell's edge
        cx, cy = (X + side * (half + off)) * K, last + 0.4 - ry - back * K
        for y in range(int(cy - ry), int(cy + ry) + 2):
            for x in range(int(cx - rx), int(cx + rx) + 2):
                u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                if u * u + v * v <= 1.0 and y <= last:
                    c.raw(x, y, c1 if v < 0.2 and u < 0.5 else c2)


def bare_foot(c, ankle, deg, t, near=True, long=3.4, over=None):
    """Its foot, BARE (owner, of the dark block at the end of its leg: "it looks like it has shoes"): a round heel, a sole that narrows at the arch, and at the end of it a big toe and two smaller ones
    stepping back from it, a dark line between them, their nails gone black like its fingers. (Three spread toes read as a HAND.) `deg` = which way it points (0 = along the floor to the right, -90 = up)."""
    a = math.radians(deg)
    at = lambda f, s, r: (ankle[0] + f * math.cos(a) - s * math.sin(a), ankle[1] + f * math.sin(a) + s * math.cos(a), r)
    soft(c, [at(-1.2, 0.5, 1.35), at(0.3, 0.2, 1.35), at(long * 0.55, -0.1, 1.15), at(long, 0.1, 1.5)], t, near=near, over=over)
    toes = ((-0.75, long + 2.1, 0.85), (0.55, long + 1.5, 0.6), (1.45, long + 0.7, 0.5))
    for s_, f, r in toes:
        soft(c, [at(long, s_ * 0.9, r), at(f, s_, r)], t, near=near)
    for s_, f in ((0.0, long + 1.6), (1.0, long + 0.9)):
        for u in (0.0, 0.5, 1.0):
            x, y, _r = at(f + 0.6 * u - 0.3, s_, 0)
            c.raw(int(x * K), int(y * K), t['dd'])
    for s_, f, r in toes:
        x, y, _r = at(f + r * 0.75, s_, 0)
        c.raw(int(x * K), int(y * K), P.rgb('2a0a22'))


def stood(c, f, t, near=True, walking=True):
    """The foot of a leg it is standing on or stepping with: f = where `step` puts it. Lifted in a stride, its toes hang."""
    up = max(0.0, G - f[1]) if walking else 0.0
    bare_foot(c, (f[0], f[1] - 1.0 - 0.25 * up), 9.0 * up, t, near=near, long=2.5)


def claws(c, hand, ends, bend=0.7, w=0.55):
    """The long black fingers of a hand let go of: each a thin curve from the hand to where its tip lies, arched up at the knuckle, a dull light along its top (black on a dark body they were lost)."""
    for ex, ey in ends:
        mx, my = (hand[0] * 0.5 + ex * 0.5), (hand[1] * 0.5 + ey * 0.5) - bend
        soft(c, [(hand[0], hand[1], w), (mx, my, w), (ex, ey, w * 0.6)], pal('2a0a22', '2a0a22', '1c0618', '543048'))


DEAD_LIFT = 1.9                      # how far back from the near edge of its pool the Servant lies (design px)


def husk_dead(c, X, lift=DEAD_LIFT, waits=None, tilt=0.0):
    """Let go of: on its back and rolled a little toward us, the neck to the left. The whole weight of it has settled on the floor, the mouth has fallen open and the tongue over its lip; one leg lies out
    along the floor, the other has sunk over behind it, both with their toes up; one arm dropped in front of it, one flung out past its neck. (Drawn again in round 59 from soft forms: see `soft`.)
    `waits` = this one is not dead (`husk_rise`): None, or 0 (lying still) .. 1 (its far hand jerks up off its hip, its mouth comes open, its toes stretch). `tilt` = its trunk, coming up off the floor."""
    flesh = pal('76666c', '4c3a4a', '241826', 'a09088')
    far = pal('5e4c5a', '3e2e42', '1f1628', '705e6a')
    sac = pal('6a5468', '3c2c46', '1c1426', '9c8498')
    floor = G - lift
    q = lambda pts: [(X + x, floor - h, r) for x, h, r in pts]                          # (px from the middle, px above the floor it lies on, half its thickness there)
    at = lambda x, h: (X + x, floor - h)
    jerk = waits or 0.0
    hip = at(8.4, 4.8)
    trunk = (lambda: turned(tilt, hip, about=hip)) if tilt else nullcontext
    # the far leg: the knee has sunk over
    bare_foot(c, at(23.6, 3.7), -60 + 12 * jerk, far)
    soft(c, q([(8.5, 6.8, 3.5), (13.4, 8.2, 2.95), (17.6, 8.3, 2.3), (21.0, 6.2, 2.1), (23.6, 3.7, 1.35)]), far)
    with trunk():
        # the far arm, flung out past the neck
        if waits is None:
            hand = at(-30.2, 2.1)
            claws(c, hand, [at(-35.4, 4.0), at(-36.4, 1.9), at(-34.6, 0.1)])
            soft(c, q([(-12.5, 6.8, 2.0), (-18.8, 7.0, 1.65), (-23.6, 4.9, 1.45), (-27.4, 2.9, 1.0), (-30.2, 2.1, 1.15)]), far)
        if GROWN:
            _grown_under(c, at)
        else:                                                                                # the sacs of its back, burst under it
            blob(c, X - 20.6, floor - 1.3, 2.6, 1.5, sac, wet=False)
            blob(c, X - 16.0, floor - 2.5, 4.4, 2.8, sac, wet=False)
        # the neck, torn through: a ragged end with a splinter of spine out of it (a pale round thing there is an EYE, and it has none)
        P.limb(c, at(-20.4, 8.0), at(-23.0, 9.0), 1.5, pal('b8a880', '7c6a50', '4a3a30', 'd8caa0'))
        P.limb(c, at(-20.6, 6.6), at(-22.2, 6.4), 0.8, one('8a7858'))
        soft(c, q([(-13.0, 6.2, 4.2), (-17.0, 7.2, 3.5), (-19.4, 7.5, 3.0)]), flesh)
        for x_, h_, rx, ry, col in ((-20.6, 7.4, 1.7, 2.9, '6a1020'), (-21.0, 7.2, 1.1, 2.0, '34080f')):
            blob(c, X + x_, floor - h_, rx, ry, one(col), wet=False)
        for (ax, ah), (bx, bh) in (((-19.8, 9.9), (-21.8, 9.3)), ((-19.8, 5.2), (-21.9, 4.3))):       # strips of its skin
            soft(c, q([(ax, ah, 0.7), (bx, bh, 0.4)]), flesh)
        soft(c, q([(-21.2, 4.6, 0.45), (-20.7, 3.2, 0.5), (-21.3, 1.6, 0.45), (-20.9, 0.2, 0.5)]), one(GOO['overgrown' if GROWN else 'standard'][1]))
        # the trunk: one long slack weight, thickest at the chest, falling away to the hips
        soft(c, q([(-14.8, 5.7, 4.8), (-10.4, 6.7, 6.0), (-4.0, 7.0, 6.7), (3.0, 6.3, 6.1), (8.4, 5.3, 4.9), (11.0, 4.6, 4.0)]), flesh)
        vein = one('3a1626')
        soft(c, q([(-14.2, 9.4, 0.3), (-15.4, 7.6, 0.5), (-14.6, 5.8, 0.5), (-16.0, 4.0, 0.3)]), vein)
        # the mouth: a long slack gash along its upper side
        gash = [(-11.2, 10.0, 0.3), (-7.4, 10.8 - 0.3 * jerk, 1.7 + 0.5 * jerk), (-1.8, 10.8 - 0.5 * jerk, 2.3 + 0.8 * jerk), (3.4, 9.5 - 0.3 * jerk, 1.8 + 0.5 * jerk), (7.2, 7.3, 0.3)]
        soft(c, q([(x, h - 0.5, r + 0.8) for x, h, r in gash]), pal('6a3040', '4a1c2c', '2a0c1a', '7c4450'))
        soft(c, q(gash), one('14040e'))
        soft(c, q([(-7.0, 10.0, 0.7), (-2.0, 9.9, 1.3), (2.6, 8.9, 1.0)]), pal('7a1428', '4a0a1c', '22040e', 'b02c40'))
        BONE = (214, 200, 160, 255)
        teeth(c, [at(x, h) for x, h in ((-8.6, 12.3), (-6.2, 13.0), (-3.0, 13.3), (-0.4, 13.1), (3.0, 11.6), (5.0, 10.2))], BONE)
        lick = pal('7a2a3c', '4a1426', '22060e', '98485a')                                   # the tongue: broad over the lip, a groove down it, thinning to a point
        soft(c, q([(-1.2, 9.4, 1.1), (0.2, 8.8, 1.6), (1.3, 7.6, 1.6), (2.0, 6.2, 1.2), (2.7, 5.0, 0.45)]), lick, over=0.0)
        soft(c, q([(-0.2, 8.9, 0.28), (0.9, 7.7, 0.28), (1.7, 6.4, 0.28)]), one('3a0e1e'))
        teeth(c, [at(x, h) for x, h in ((-8.0, 9.6), (-5.4, 9.2), (-3.0, 8.8), (3.8, 8.1), (5.8, 7.6))], BONE)
        if ROTTEN:
            for i, (x, h, r_) in enumerate(((-13.6, 9.6, 2.0), (5.6, 10.4, 1.7), (-9.0, 5.0, 1.4))):
                mould(c, *at(x, h), r_, i)
    # the near leg, out along the floor
    bare_foot(c, at(28.2, 1.9), -54 + 9 * jerk, flesh)
    soft(c, q([(8.4, 4.8, 4.4), (13.6, 3.7, 3.4), (18.4, 3.0, 2.5), (22.6, 2.6, 2.4), (28.0, 1.9, 1.4)]), flesh, over=0.25)
    soft(c, q([(10.2, 6.6, 0.3), (12.6, 5.4, 0.5), (15.4, 5.2, 0.45), (18.0, 3.9, 0.3)]), vein)
    with trunk():
        if GROWN:
            _grown_over(c, at, waits is None)
        if waits is not None:                                                           # the far arm of one that is waiting lies over its hip from behind; it is the first thing that moves
            up = jerk ** 0.7
            hand = at(9.8, 9.9 + 7.4 * up)
            soft(c, q([(0.6, 11.8 + 0.6 * up, 1.3), (3.8, 12.8 + 3.0 * up, 1.35), (7.4, 11.8 + 5.4 * up, 1.0), (9.8, 9.9 + 7.4 * up, 1.1)]), far)
            claws(c, hand, [at(14.0, 8.2 + 9.0 * up), at(13.4, 6.4 + 6.6 * up), at(11.6, 5.6 + 5.0 * up)], bend=0.6 + 1.2 * up)
        # the near arm, dropped in front of it
        arm = q([(-11.0, 8.8, 2.4), (-11.7, 5.4, 2.05), (-9.2, 2.0, 1.85), (-3.6, 0.9, 1.5), (0.8, 0.5 + 0.8 * jerk, 0.95), (3.4, 0.4 + 1.2 * jerk, 1.1)])
        if GROWN:
            soft(c, arm[:-2], flesh, over=0.42)
            _grown_hand(c, at)
        else:
            low = max(-1.9, -0.65 - lift)                                                 # (its fingers lie on the floor, never under it)
            claws(c, arm[-1][:2], [at(9.4 - 1.2 * jerk, 0.3), at(8.8 - 1.6 * jerk, max(low, -1.4)), at(5.6 - 0.6 * jerk, low)], bend=0.5 + 1.5 * jerk)
            soft(c, arm, flesh, over=0.42)


def _grown_under(c, at):
    """What the Overgrown fell on: its own bush, crushed flat and spread out from under its back and neck."""
    la, lb, dry = pal(*LEAF_A), pal(*LEAF_B), pal(*LEAF_DRY)
    under = {'m': P.rgb(LEAF_A[1]), 'd': P.rgb(LEAF_A[2]), 'dd': P.rgb('0a1c12'), 'l': P.rgb(LEAF_A[0]), 'll': P.rgb(LEAF_A[0])}
    for x, h, rx, ry in ((-17.5, 3.2, 6.2, 3.4), (-15.0, 7.6, 4.4, 3.8), (12.0, 5.0, 4.0, 3.4)):
        blob(c, *at(x, h), rx, ry, under, wet=False)
    for i, (x, h, a, ln) in enumerate(((-12.4, 9.0, 74, 5.4), (-16.0, 8.4, 138, 6.4), (-17.4, 6.4, 164, 6.4), (-18.5, 3.0, 184, 7.0), (-19.5, 1.6, 172, 6.0), (-15.0, 8.0, 108, 4.6), (-21.0, 1.0, 196, 5.0),
                                       (11.4, 7.6, 66, 5.4), (12.6, 7.4, 36, 5.0))):
        leaf(c, *at(x, h), a, ln, 4.2, (la, lb, la, lb, dry, dry, la, la, lb)[i])


def _grown_over(c, at, shed=True):
    """On the Overgrown's front as it lies: the moss on its shoulder and hip with its ragged hem, bracket fungus along its flank, ivy round the trunk and the thigh, leaves pressed out under it on our side."""
    moss, la, lb, fg, root = pal(*MOSS), pal(*LEAF_A), pal(*LEAF_B), pal(*FUNGUS), pal(*ROOT)
    for i, (x, h, a, ln) in enumerate(((-15.0, 0.8, 200, 5.0), (-3.0, 0.8, 344, 5.0), (5.6, 1.0, 12, 5.6), (7.0, 0.6, 344, 5.0), (11.6, 1.0, 14, 4.6))):
        leaf(c, *at(x, h), a, ln, 3.4, (la, lb, la, lb, la)[i])
    for x, h, rx, ry in ((-13.4, 10.6, 4.2, 1.8), (-16.6, 8.6, 2.4, 2.2), (9.6, 8.2, 3.4, 1.7)):
        blob(c, *at(x, h), rx, ry, moss, wet=False)
    for i in range(8):                                                                   # the hem of it hangs down the flesh
        x = -17.6 + 1.15 * i
        P.limb(c, at(x, 9.0 + 0.12 * i), at(x, 7.4 + 0.12 * i - (i * 5 % 3) * 0.7), 0.7, one(MOSS[1] if i % 2 else MOSS[0]))
    for x, h, r in ((-6.4, 5.4, 2.3), (-3.0, 4.2, 1.8), (0.4, 3.6, 1.4)):
        blob(c, *at(x, h), r, 1.05, fg, wet=False)
        P.limb(c, at(x - r + 0.4, h - 0.9), at(x + r - 0.4, h - 0.9), 0.5, one(FUNGUS[2]))
    for vine in (((7.8, 9.6), (6.2, 7.2), (6.8, 4.6), (5.4, 2.2)), ((15.0, 6.9), (16.4, 4.6), (15.2, 2.2)), ((21.0, 4.9), (22.2, 2.6), (21.6, 0.6))):
        soft(c, [at(x, h) + (0.42,) for x, h in vine], root)
        for i, (x, h) in enumerate(vine):
            leaf(c, *at(x, h), (70, 130, 40, 110)[i % 4], 3.4, 2.6, la if i % 2 else lb)
    for x, h in ((-24.6, 0.4), (-22.8, -0.9), (-12.4, -1.3), (12.8, -1.0), (15.6, -0.4)) if shed else ():  # its small pale flowers have dropped their petals (whole, on the moss, two of them were a frog's eyes)
        X, Y = at(x, h)
        c.raw(int(X * K), int(Y * K), (214, 202, 180, 255))
        c.raw(int(X * K) + 1, int(Y * K), (188, 172, 150, 255))


def _grown_hand(c, at):
    """The Overgrown's near hand as it lies: the knotted club of root, let go of on the floor."""
    root, moss, la = pal(*ROOT), pal(*MOSS), pal(*LEAF_A)
    for ex, eh in ((9.8, 1.2), (9.2, -0.6), (6.6, -1.4)):                                # blunt broken root ends
        soft(c, [at(4.4, 0.9) + (0.8,), at((4.4 + ex) / 2, (0.9 + eh) / 2 + 0.6) + (0.7,), at(ex, eh) + (0.45,)], root)
    soft(c, [at(-2.4, 0.9) + (1.5,), at(1.6, 1.3) + (2.2,), at(4.6, 1.4) + (2.5,), at(6.4, 0.9) + (1.6,)], root, over=0.0)
    for (ax, ah), (bx, bh) in (((0.8, 2.6), (3.8, 0.4)), ((3.2, 3.2), (6.4, 1.2))):
        P.limb(c, at(ax, ah), at(bx, bh), 0.6, one(ROOT[2]))
    blob(c, *at(1.4, 3.0), 1.8, 0.9, moss, wet=False)
    leaf(c, *at(-2.0, 1.9), 130, 3.8, 2.6, la)
    leaf(c, *at(3.4, 3.4), 60, 3.2, 2.4, la)


def _bead(c, x, y, r, t):
    """A small round thing seen face on - a light gone out, a blister, a lure: round at any size (set on a pixel's middle; off it, a 4 px one comes out square), a dark rim under it, a glint above."""
    cx, cy, rr = int(x * K) + 0.5, int(y * K) + 0.5, r * K
    for py in range(int(cy - rr) - 1, int(cy + rr) + 2):
        for px_ in range(int(cx - rr) - 1, int(cx + rr) + 2):
            u, v = (px_ + 0.5 - cx) / rr, (py + 0.5 - cy) / rr
            if u * u + v * v > 1.0:
                continue
            lit = 0.62 * u - 0.72 * v
            c.raw(px_, py, t['dd' if lit < -0.62 else ('d' if lit < -0.12 else ('l' if lit > 0.62 else 'm'))])


def _crease(c, pts, dark, light):
    """A fold in skin with nothing left to hold it up: a dark line, and on the side the light comes from the lip of the skin that hangs over it."""
    soft(c, [(x + 0.2, y - 0.75, 0.42) for x, y in pts], one(light))
    soft(c, [(x, y, 0.36) for x, y in pts], one(dark))


# The Deep, standing and gone down: the same lines, point for point (x from its middle, height off the floor, half-width), so that going down is every one of them on its way from the first to the second.
BULK_FAR = [([(x + 2.0, 12.0, 2.5), (x + 1.0, 10.2, 2.4), (x - 0.4, 8.4, 2.2), (x - 1.4, 5.6, 1.8), (x - 2.2, 3.0, 1.6), (x - 3.0, 0.4, 1.4)], down) for x, down in (
    (-14.75, [(-10.0, 7.0, 3.0), (-19.0, 6.4, 2.5), (-26.0, 2.6, 1.9), (-33.0, 1.5, 1.35), (-38.5, 2.4, 0.9), (-39.6, 4.4, 0.6)]),        # the far tentacles: let go of, each ends in the curl it stopped in
    (-10.75, [(-8.0, 9.0, 2.8), (-14.0, 10.0, 2.5), (-20.0, 9.4, 2.0), (-25.4, 6.8, 1.6), (-29.5, 4.4, 1.2), (-33.4, 4.6, 0.8)]),
    (-6.75, [(-8.0, 6.0, 2.4), (-9.0, 5.2, 2.2), (-10.0, 4.2, 2.0), (-11.0, 3.2, 1.6), (-12.0, 2.4, 1.3), (-13.0, 1.6, 1.0)]),
    (-2.75, [(-3.0, 6.0, 2.4), (-3.0, 5.0, 2.2), (-2.6, 4.0, 2.0), (-2.0, 3.2, 1.6), (-1.6, 2.4, 1.3), (-1.0, 1.6, 1.0)]),
    (1.25, [(10.0, 6.0, 2.8), (17.0, 4.2, 2.4), (23.6, 2.8, 1.9), (30.0, 2.6, 1.5), (36.0, 3.0, 1.0), (38.6, 4.8, 0.65)]))]
BULK_NEAR = (([(2.25, 13.0, 3.2), (5.5, 11.2, 3.2), (8.3, 9.2, 2.8), (9.3, 6.6, 2.4), (9.8, 4.0, 1.9), (10.4, 0.8, 1.3)], [(1.0, 5.6, 3.3), (-8.0, 3.2, 3.0), (-17.0, 1.9, 2.3), (-26.0, 0.8, 1.7), (-31.5, 1.3, 1.1), (-33.0, 3.0, 0.65)]),
             ([(7.25, 13.0, 3.2), (10.5, 11.2, 3.2), (13.3, 9.2, 2.8), (14.3, 6.6, 2.4), (14.8, 4.0, 1.9), (15.4, 0.3, 1.3)], [(3.0, 4.6, 3.0), (7.0, 2.2, 2.5), (12.0, 0.9, 1.9), (17.0, 0.1, 1.5), (21.6, -0.2, 1.1), (25.4, 0.6, 0.75)]))
BULK_BAG = ([(-1.6, 13.0, 7.0), (-1.5, 18.0, 11.6), (-1.2, 23.5, 14.2), (-0.4, 29.0, 14.0), (1.4, 34.0, 11.6), (3.2, 37.5, 8.0)],
            [(-21.0, 4.8, 3.6), (-15.5, 8.4, 7.2), (-7.0, 10.6, 9.6), (1.5, 9.2, 8.2), (9.0, 7.6, 7.0), (15.0, 6.6, 6.0)])        # the mantle: one slack bag, highest where its own tentacles are heaped under it
BULK_STALK = ([(3.25, 41.0, 0.8), (5.4, 45.0, 0.8), (8.0, 49.6, 0.7), (10.4, 49.8, 0.62), (12.6, 47.6, 0.55), (14.0, 45.6, 0.5)],
              [(3.0, 15.8, 1.0), (9.6, 19.2, 0.8), (18.6, 18.8, 0.7), (25.8, 13.4, 0.62), (29.8, 6.4, 0.55), (31.6, 3.2, 0.5)])
BULK_LIGHTS = (((-12.75, 35.0), (-17.4, 9.8), 1.25, 0.32), ((-8.35, 33.1), (-12.4, 12.4), 1.45, 0.70), ((-3.95, 36.2), (-6.4, 12.2), 1.45, 0.45), ((0.45, 36.1), (-0.4, 12.6), 1.25, 0.12),
               ((-12.75, 24.0), (-13.2, 6.4), 1.25, 0.84), ((-8.35, 26.1), (-7.0, 6.8), 1.45, 0.24), ((-3.95, 28.0), (-1.0, 8.2), 1.25, 0.55))       # each: standing, lying, how big, and when in its going down it goes out


def bulk_dead(c, X, down=1.0):
    """The Deep, out of the water for good: the mantle has gone down in folds on its own tentacles, the maw lies open on the floor, the lights along it are out and the lure has dropped in front of it.
    `down` = how far it has got (0 = standing, 1 = lying): it topples on to its face, its tentacles go out from under it, and its lights go out one after another, the lure last."""
    mantle = pal('2e3650', '1a2034', '0a0e1a', '6070a0')
    tent = pal('262e48', '161c2e', '080c16', '4a5a82')
    cold = (150, 232, 255, 255)
    q = lambda pts: [(X + x, G - h, r) for x, h, r in pts]
    way = lambda a, b, u: tuple(v + (w - v) * u for v, w in zip(a, b))
    on = lambda pair, u=down: [way(a, b, u) for a, b in zip(*pair)]
    splay = min(1.0, down * 1.15)
    for pair in BULK_FAR:
        soft(c, q(on(pair, splay)), tent, near=False)
    soft(c, q(on(BULK_BAG)), mantle)
    if down >= 0.8:
        for pts in (((-19.5, 11.6), (-15.0, 8.8), (-9.0, 8.6), (-4.0, 11.0)), ((-17.6, 6.6), (-11.0, 4.6), (-3.0, 5.2), (2.0, 7.6)), ((-12.6, 17.0), (-8.0, 14.4), (-1.6, 14.4), (3.6, 16.0)), ((1.6, 12.4), (4.4, 9.0), (4.8, 5.4))):
            _crease(c, [(X + x, G - h) for x, h in pts], '0a0e1a', '465480')
    out = pal('4a5a72', '2a364a', '0c1220', '9ab0c0')
    for a, b, r, goes in BULK_LIGHTS:                                                    # the cold lights along it
        x, h = way(a, b, down)
        if down < goes:
            _bead(c, X + x, G - h, 0.95, one('cdf4ff'))
            glow(c, X + x, G - h, 1.6, cold)
        else:
            _bead(c, X + x, G - h, r, out)
    # the maw, dropped open: its lips, the throat, a tongue run out over the lower one on to the floor
    (rx, rh, ra, rb), (tx, th, ta, tb) = way((10.25, 24.0, 8.6, 3.9), (15.0, 6.8, 8.6, 6.4), down), way((10.45, 24.0, 7.8, 2.9), (15.8, 6.4, 7.3, 4.9), down)
    blob(c, X + rx, G - rh, ra, rb, pal('222c46', '141a2c', '080c16', '3e4c74'), wet=False)
    blob(c, X + tx, G - th, ta, tb, one('0c0408'), wet=False)
    fang = pal('e4e0cc', 'b4b09c', '6a6660', 'fcf8ec')
    arch = lambda u: tb * math.sqrt(max(0.0, 1.0 - (u / ta) ** 2))
    for u, ln, lean in ((-6.2, 3.4, 0.5), (-4.0, 5.6, 0.2), (-1.8, 4.2, 0.7), (0.2, 6.2, -0.3), (2.6, 4.0, 0.4), (4.6, 4.8, -0.6)):       # needle teeth, crooked, none the same
        x, top = tx + u, th + arch(u) + 0.3
        soft(c, q(((x, top, 0.78), (x + lean * 0.5, top - ln * 0.6, 0.55), (x + lean, top - ln, 0.2))), fang)
    lower = lambda u, ln, base: soft(c, q(((tx + u, base, 0.7), (tx + u + 0.3, base + ln * 0.6, 0.5), (tx + u + 0.2, base + ln, 0.2))), fang)
    for u, ln in ((-6.0, 2.2), (-3.6, 3.4)):
        lower(u, ln, th - arch(u) - 0.2)
    tongue = [(13.6, 3.8, 1.5), (17.4, 4.0, 1.9), (21.4, 2.6, 1.8), (25.2, 1.0, 1.7), (28.4, 0.6, 1.25)]
    if down > 0.6:
        lolls = (down - 0.6) / 0.4
        soft(c, q([way((tx - 1.0 + i * 0.6, th - 1.4 + 0.1 * i, 1.4), p, lolls) for i, p in enumerate(tongue)]), pal('7a2a3c', '4a1426', '22060e', 'a8505c'), over=0.5)
    for u, ln in ((-0.2, 2.8), (2.4, 2.2)):                                               # (two of the lower ones stand in front of it)
        lower(u, ln, th - arch(u) + 0.2)
    for pair in BULK_NEAR:                                                               # the front two, slack along the floor
        soft(c, q(on(pair, splay)), tent, over=0.2)
    # the stalk, bent down over its face, and the lure on the floor with its light gone: the last of it to come down
    late = down ** 1.6
    soft(c, q([way(a, b, down + (late - down) * i / 5.0) for i, (a, b) in enumerate(zip(*BULK_STALK))]), tent)
    x, h, r = way((14.25, 44.6, 1.9), (32.4, 1.6, 2.4), late)
    if down < 0.95:
        glow(c, X + x, G - h, 3.6 * (1.0 - 0.8 * down), cold)
        _bead(c, X + x, G - h, r, one('e8fcff') if down < 0.6 else pal('b8d4e0', '7c96a8', '3c4a5c', 'e8fcff'))
    else:
        _bead(c, X + x, G - h, r, pal('8ea2b0', '5c6e80', '2c3848', 'd4e4ea'))


def ooze_dead(c, X, s=1.0):
    """The Bloated's skin with nothing left in it: one side of it not quite empty yet, the other gone flat, the tear in the dip between them, slack skin run out on the floor in front (hung from the tear in
    even lobes it was a hand; sloped evenly up to it, a hill), its teeth lying about."""
    flesh = pal('a04c5c', '60222e', '2a0c16', 'd09098')
    deep = pal('6a2a38', '3e1620', '180810', '98505c')
    lip = pal('b86474', '7a3040', '3a1220', 'e0a8ac')
    pus = pal('d8c890', 'a08850', '5a4a28', 'f4ecc0')
    q = lambda pts: [(X + a * s, G - b * s, r * s) for a, b, r in pts]
    soft(c, q(((-3.0, 4.6, 2.4), (3.0, 6.2, 2.7), (10.0, 4.4, 2.5), (17.0, 2.4, 1.7), (22.4, 1.6, 0.9))), deep)       # the far side of it
    soft(c, q(((-20.4, 2.0, 1.7), (-16.4, 4.6, 3.2), (-11.0, 6.4, 4.0), (-5.4, 5.6, 3.3), (-2.0, 4.4, 2.2))), flesh)       # what is still in it has run to this end
    blob(c, X + 1.6 * s, G - 5.2 * s, 6.2 * s, 2.3 * s, one('14040a'), wet=False)       # where it opened
    fang = pal('d6c8a0', 'a09068', '5a4c34', 'f4ecc8')
    for x_, h, dx, dy in ((-2.6, 7.3, 0.4, -1.9), (0.6, 7.9, 0.2, -2.3), (3.8, 7.7, -0.2, -1.8), (6.6, 6.8, -0.5, -1.7)):      # its teeth, still round the tear
        soft(c, q(((x_, h, 0.65), (x_ + dx, h + dy, 0.3))), fang)
    soft(c, q(((-4.6, 5.0, 1.0), (-0.8, 3.3, 1.35), (3.8, 3.0, 1.35), (7.6, 4.4, 1.0))), lip)       # the near edge, sunk and rolled out
    for x_, h, dx, dy in ((-1.2, 4.2, 0.1, 1.4), (3.0, 3.9, -0.2, 1.6)):
        soft(c, q(((x_, h, 0.6), (x_ + dx, h + dy, 0.3))), fang)
    soft(c, q(((8.0, 3.8, 2.0), (12.6, 3.2, 2.5), (17.6, 1.6, 2.0), (22.0, 0.4, 1.2))), flesh, over=0.2)       # the empty end: flat, its folds one over the other
    soft(c, q(((3.4, 1.9, 1.7), (8.6, 1.5, 2.1), (13.8, 0.1, 1.5), (16.8, -0.3, 0.9))), flesh, over=0.0)
    soft(c, q(((-23.8, 0.9, 1.0), (-19.6, 1.4, 1.8), (-14.6, 2.0, 2.3), (-9.0, 1.2, 1.9), (-6.4, 0.6, 1.3))), flesh, over=0.0)
    soft(c, q(((-9.8, 0.1, 1.0), (-5.4, 1.1, 1.9), (0.4, 0.9, 1.9), (5.4, -0.1, 1.2))), flesh, over=0.0)
    for pts in (((-17.0, 6.0), (-12.4, 7.0), (-8.0, 5.0)), ((-15.2, 4.2), (-11.0, 4.8), (-7.6, 3.4)), ((10.4, 3.9), (14.4, 3.1), (18.4, 1.6)), ((-3.6, 1.7), (0.0, 1.7), (3.0, 0.9)), ((-17.6, 1.9), (-13.8, 2.4), (-10.4, 1.6))):
        soft(c, [(x, y, 0.34 * s) for x, y in ((X + a * s, G - b * s) for a, b in pts)], one('4a1626'))
    for bx, by, r in ((-13.8, 8.4, 1.5), (-6.8, 7.2, 1.1), (14.0, 4.2, 1.3), (-17.6, 3.0, 1.0), (9.4, 1.9, 1.1)):       # blisters gone slack
        blob(c, X + bx * s, G - by * s, r * 1.2 * s, r * 0.8 * s, pus, wet=False)
    if ROTTEN:
        for i, (bx, by, r_) in enumerate(((-11.6, 8.8, 2.2), (-16.6, 5.0, 1.6), (5.2, 7.0, 1.7), (13.6, 4.0, 1.5))):
            mould(c, X + bx * s, G - by * s, r_ * s, i)
    for x_, h, dx, dy in ((27.0, 1.5, 1.8, 0.3), (-28.0, 1.2, -1.7, 0.4)):                # ...and two that are not in it any more
        soft(c, q(((x_, h, 0.85), (x_ + dx, h + dy, 0.45))), fang)


def chimera_dead(c, X):
    """The heap has let go of itself: the red cords lie in a slack tangle, the pale cable has come down along the floor, its whips trailing."""
    red = pal('8a3428', '5a1e1a', '2a0c0c', 'c05a3a')
    pale = pal('c8a878', '8e6c48', '4a3424', 'f0dcb0')
    pale_f = pal('8e6c48', '5c442e', '2e2018', 'b08e60')
    q = lambda pts: [(X + a, G - b, r) for a, b, r in pts]
    for pts, t in ((((-12, 5.0, 2.6), (-22, 5.6, 2.1), (-31, 2.8, 1.5), (-40, 2.6, 1.1), (-48, 4.2, 0.8), (-54, 3.2, 0.5)), red),       # behind: cords run off either side of it, and the loops at the back of the heap
                   (((12, 5.0, 2.4), (22, 3.4, 1.9), (31, 4.4, 1.4), (39, 6.0, 1.0), (45, 4.8, 0.6)), red),
                   (((-20, 3.0, 2.6), (-14, 10.2, 2.9), (-5, 13.6, 3.0), (5, 12.0, 2.9), (13, 5.4, 2.6)), red),
                   (((-3, 4.0, 2.6), (4, 11.6, 3.0), (13, 13.4, 2.9), (22, 9.4, 2.7), (29, 3.4, 2.3)), pale)):
        soft(c, q(pts), t, near=False)
    for pts in (((-24, 2.0, 2.2), (-18, 7.4, 2.7), (-9, 9.8, 2.9), (-1, 7.0, 2.8), (4, 2.6, 2.4)), ((-9, 2.8, 2.4), (-3, 8.0, 2.8), (6, 10.2, 2.9), (15, 7.6, 2.8), (21, 2.4, 2.4))):
        soft(c, q(pts), red, over=0.0)
    blob(c, X + 3.4, G - 4.6, 8.0, 2.9, one('200808'), wet=False)                        # where the ember was: a dead coal in the hollow between them
    _bead(c, X - 0.4, G - 4.8, 1.7, pal('5a4038', '3a2826', '1c1214', '8a6a58'))
    # the cable, down along the floor: two strands still wound round each other, coming apart toward the end
    n = 34
    w = lambda t, k_: 3.6 + 1.9 * math.sin(t * 24.0 + math.pi * k_) * (1.0 - 0.35 * t) - 0.9 * t + 0.9 * math.sin(2.6 * t)
    thick = lambda u: 2.45 - 0.75 * u
    for front in (False, True):
        for k_ in (0, 1):
            i = 0
            while i < n:
                if (math.cos((i + 0.5) / n * 24.0 + math.pi * k_) >= 0) != front:
                    i += 1
                    continue
                e = i
                while e < n and (math.cos((e + 0.5) / n * 24.0 + math.pi * k_) >= 0) == front:
                    e += 1
                run = [(9.0 + 46.0 * v / n, w(v / float(n), k_), thick(v / float(n))) for v in range(i, e + 1)]
                soft(c, q(run), pale if front else pale_f, over=0.0 if front else None)
                i = e
    # ...and its whips: each a cord of its own, lying where it fell (side by side they made a hoof)
    soft(c, q(((52, 4.2, 1.5), (59, 7.0, 1.35), (66, 7.8, 1.15), (73, 5.2, 0.95), (79, 3.6, 0.75), (85, 4.6, 0.5))), pale_f)
    soft(c, q(((52, 3.4, 1.7), (60, 3.0, 1.45), (68, 4.2, 1.2), (77, 2.4, 0.95), (86, 1.6, 0.75), (95, 2.6, 0.5))), pale, over=0.1)
    soft(c, q(((53, 2.2, 1.6), (60, 0.7, 1.35), (67, 0.4, 1.1), (73, 1.0, 0.85), (78.5, 0.1, 0.5))), pale, over=0.1)
    # in front: two more cords of the heap, and one that has run out along the floor
    soft(c, q(((-16, 5.0, 2.5), (-25, 2.0, 2.0), (-34, 1.4, 1.5), (-42, 0.4, 1.05), (-49, 0.9, 0.6))), red, over=0.2)
    soft(c, q(((-22, 0.9, 1.8), (-15, 4.0, 2.4), (-7, 3.4, 2.4), (-1, 0.6, 1.9))), red, over=0.0)
    soft(c, q(((-4, 0.8, 1.8), (4, 3.8, 2.3), (12, 3.0, 2.2), (19, 0.3, 1.6))), red, over=0.0)


# GETTING UP (round 59, owner: "what does need fixing is the dead body of enemies. The asset is unfinished"). A body on a flat's floor that turns out not to be dead (scripts/enemy_zombie_standard.gd
# `start_riser`: the tutorial's neighbour, and one now and then after that) was the standing picture turned on its side and squashed to half its width, which is the first of them every new player saw. It
# is drawn now: the same trunk (`_husk_trunk`) swung about its hip, legs and arms posed. Frame 0 lies there, 1 and 2 are its twitches, then it sits up all of a piece, draws its feet in, pushes itself
# up bent double, and its knees go back the wrong way under it. Each key: when (0..1), the trunk's turn, the hip (px ahead of where it will stand, px off the floor), near foot and how far its knee is
# out of line (- up / forward, + back), far foot and knee, near arm (upper, fore, hook, tip: degrees from hanging straight down, + forward), far arm, the mouth.
RISE_KEYS = (
    (0.00, -90.0, (-6.4, 7.6), (12.8, 1.6), -0.4, (8.2, 2.4), -4.2, (76.0, 86.0, 98.0, 62.0), (96.0, 66.0, 20.0), 1.1),
    (0.14, -78.0, (-7.4, 7.4), (11.6, 1.6), -0.8, (7.0, 2.0), -4.8, (70.0, 86.0, 98.0, 62.0), (92.0, 62.0, 16.0), 1.8),
    (0.36, -12.0, (-11.0, 6.2), (6.6, 1.0), -1.2, (2.0, 1.0), -6.0, (12.0, 26.0, 44.0, -30.0), (36.0, 30.0, -20.0), 4.0),
    (0.56, 16.0, (-11.6, 6.6), (-3.0, 1.0), -7.6, (2.0, 1.0), -7.6, (34.0, 16.0, 34.0, -30.0), (46.0, 26.0, -20.0), 3.2),
    (0.76, 38.0, (-6.0, 12.0), (-3.0, 1.0), -5.6, (2.0, 1.0), -6.0, (6.0, 10.0, 30.0, -30.0), (18.0, 14.0, -22.0), 2.5),
    (0.90, 9.0, (-0.8, 18.2), (-3.0, 1.0), 0.0, (2.0, 1.0), 0.0, (18.0, 26.0, 46.0, -34.0), (40.0, 33.0, -24.0), 3.6),
    (1.00, 0.0, (0.0, 17.0), (-3.0, 1.0), 3.6, (2.0, 1.0), 3.2, (18.4, 32.0, 48.6, -33.7), (40.6, 33.7, -25.0), 3.15),
)


def _flat_key(k):
    return [k[1], *k[2], *k[3], k[4], *k[5], k[6], *k[7], *k[8], k[9]]


def _rise_pose(u):
    """The pose at u (0 lying .. 1 stood up): a smooth curve through the keys."""
    ks = RISE_KEYS
    i = max(0, min(len(ks) - 2, sum(1 for k in ks if k[0] <= u) - 1))
    t0, t1 = ks[i][0], ks[i + 1][0]
    f = max(0.0, min(1.0, (u - t0) / (t1 - t0)))
    p1, p2 = _flat_key(ks[i]), _flat_key(ks[i + 1])
    p0 = _flat_key(ks[i - 1]) if i > 0 else p1
    p3 = _flat_key(ks[i + 2]) if i + 2 < len(ks) else p2
    s0 = (t1 - t0) / (t1 - ks[i - 1][0]) if i > 0 else 0.0
    s1 = (t1 - t0) / (ks[i + 2][0] - t0) if i + 2 < len(ks) else 0.0
    h00, h10, h01, h11 = 2 * f ** 3 - 3 * f * f + 1, f ** 3 - 2 * f * f + f, -2 * f ** 3 + 3 * f * f, f ** 3 - f * f
    return [h00 * b + h10 * (c - a) * s0 + h01 * c + h11 * (d - b) * s1 for a, b, c, d in zip(p0, p1, p2, p3)]


LIES_AT = RISE_KEYS[0][2][0] - 8.4     # where the middle of the lying one is, from the column it stands over
WAKES = 0.20                         # up to here in its getting up it is drawn as the dead one it seemed to be, tilting; after it, as the standing one


def husk_rise(c, stand_x, u, twitch=0.0, dying=False):
    """The Servant getting up: `stand_x` = the column its hip will be over once it is up. `twitch` 0..1: the far hand and the near arm jerk, the mouth comes open. `dying` = the same, let go of: played
    backwards it is how it goes down (`fallen`), and what it ends as is the dead one."""
    th, hx, hh, nx, nh, nb, fx, fh, fb, a1, a2, a3, a4, b1, b2, b3, gap = _rise_pose(u)
    if u < WAKES:                                                                     # it lies there as every dead one lies: the same drawing, until its trunk is well off the floor
        husk_dead(c, stand_x + LIES_AT, lift=DEAD_LIFT if dying else -0.3, waits=None if dying else twitch, tilt=max(0.0, th + 90.0))
        return
    flesh = pal('76666c', '4c3a4a', '241826', 'a09088')
    far = pal('5c4654', '3a2a3c', '1c1424', '7c6a6c')
    dark = one('2a0a22')
    hip = (stand_x + hx, G - hh)
    with turned(th + 4.0 * twitch, hip):
        jn, jf, sn, sf = _tp(18.5, 40.0), _tp(23.5, 40.0), _tp(19.0, 24.0), _tp(25.0, 24.0)
    foot_n, foot_f = (stand_x + nx, G - nh), (stand_x + fx, G - fh)

    def chain(p, bones):
        out = [p]
        for ln, deg in bones:
            a = math.radians(deg)
            q = (out[-1][0] + ln * math.sin(a), out[-1][1] + ln * math.cos(a))
            out.append((q[0], min(q[1], G - 0.8)))                                    # (a hand rests on the floor, never in it)
        return out
    up = max(0.0, min(1.0, (u - 0.3) / 0.25))                                         # its feet: toes up while it lies, flat once they are under it
    far_leg = pal('5e4c5a', '3e2e42', '1f1628', '705e6a') if up < 1.0 else far
    bare_foot(c, foot_f, -58.0 * (1.0 - up), far_leg, near=up < 1.0, long=3.4 - 0.9 * up)
    leg(c, jf, foot_f, fb, 4.6, 3.4, far_leg, near=up < 1.0)
    b = chain(sf, ((9.2, b1 + 34.0 * twitch), (7.2, b2 + 78.0 * twitch), (3.3, b3 + 60.0 * twitch)))
    P.limb(c, b[0], b[1], 3.2, far, near=False)
    P.limb(c, b[1], b[2], 1.8, dark, near=False)
    P.limb(c, b[2], b[3], 1.3, dark, near=False)
    with turned(th + 4.0 * twitch, hip):
        _husk_trunk(c, 0.0, 0.0, 0.0, 0.0, False, 0, gap=gap + 1.5 * twitch, tongue=False)
        if GROWN:
            _grown_front(c, 0.0, 0.0)
    bare_foot(c, foot_n, -54.0 * (1.0 - up), flesh, long=3.4 - 0.9 * up)
    leg(c, jn, foot_n, nb, 5.0, 3.8, flesh)
    if GROWN and up >= 1.0:
        _grown_feet(c, (foot_f[0], foot_f[1] + 1.0), (foot_n[0], foot_n[1] + 1.0))
    p = chain(sn, ((9.5, a1 + 10.0 * twitch), (9.4, a2 + 22.0 * twitch), (4.5, a3 + 40.0 * twitch), (3.6, a4 + 30.0 * twitch)))
    P.limb(c, p[0], p[1], 3.8, flesh)
    P.limb(c, p[1], p[2], 2.8, flesh)
    blob(c, p[1][0], p[1][1], 2.1, 2.1, flesh, wet=False)
    if GROWN:
        _grown_arm(c, p, 0.0)
        return
    P.limb(c, p[2], p[3], 1.7, dark)
    P.limb(c, p[3], p[4], 1.2, dark)


def rising(name, k, wide, ch, stand_x):
    """The Rise strip: lying, two twitches, then RISE_FRAMES of it getting up."""
    global GROWN, G
    old, P.CW, P.CH = (P.CW, P.CH), wide, ch
    g0, G = G, ch / k - 1.0
    GROWN = name == 'overgrown'
    out = []
    try:
        for u, tw in [(0.0, 0.0), (0.0, 0.5), (0.0, 1.0)] + [((i + 1) / float(RISE_FRAMES), 0.0) for i in range(RISE_FRAMES)]:
            c = P.Cel()
            mid = wide / 2.0 / k + 1.5                                                   # (both kinds LIE in the same place in the cell - the game sets their feet down on a spot - and are over their own by the time they are half up)
            husk_rise(c, mid + (stand_x - mid) * min(1.0, u / 0.5), u, tw)
            g = GRADE_OF.get(name, name)
            HD.grade(c.im, g)
            P._outline(c, (26, 14, 34), 0.8)
            HD.rim(c.im, g)
            out.append(c.im)
        return out
    finally:
        P.CW, P.CH = old
        G = g0
        GROWN = False


BODY_PUDDLE = {'standard': (27.0, -4.0), 'overgrown': (27.0, -4.0), 'big': (33.0, 0.0), 'crawler': (31.0, 0.0), 'crawler_half': (20.0, 0.0), 'longarm': (34.0, 0.0)}       # (half its width, where its middle is) in design px
BODY_AT = 8                          # the Death frame (of 12) from which the drawn body lies there


def lying(name, k, wide, ch):
    """The drawn body alone, in the cell, on its floor row."""
    global GROWN, G
    old, P.CW, P.CH = (P.CW, P.CH), wide, ch
    g0, G = G, ch / k - 1.0                                  # (the floor of THIS cell: a taller canvas has more rows above the design's own ground row)
    try:
        c = P.Cel()
        X = wide / 2.0 / k
        if name in ('standard', 'overgrown'):
            GROWN = name == 'overgrown'
            try:
                husk_dead(c, X)
            finally:
                GROWN = False
        elif name == 'big':
            bulk_dead(c, X)
        elif name == 'longarm':
            chimera_dead(c, X)
        else:
            ooze_dead(c, X, HALF_SIZE if name == 'crawler_half' else 1.0)
        g = GRADE_OF.get(name, name)
        HD.grade(c.im, g)
        P._outline(c, (26, 14, 34), 0.8)
        HD.rim(c.im, g, under=False)
        return c.im
    finally:
        P.CW, P.CH = old
        G = g0


def spilled(name, k, wide, ch, grow):
    global G
    old, P.CW, P.CH = (P.CW, P.CH), wide, ch
    g0, G = G, ch / k - 1.0
    try:
        c = P.Cel()
        if grow > 0.05:
            half, off = BODY_PUDDLE[name]
            _puddle(c, wide / 2.0 / k + off, half * grow, name)
        return c.im
    finally:
        P.CW, P.CH = old
        G = g0


def set_down(pool, body):
    """The body on its pool: right under it the wet is in its shadow (or it hangs a finger above the floor)."""
    out = pool.copy()
    o, b = out.load(), body.load()
    w, h = out.size
    for x in range(w):
        col = [y for y in range(h) if b[x, y][3]]
        if col:
            for j, a in ((1, 0.55), (2, 0.30)):
                y = col[-1] + j
                if y < h and o[x, y][3] and not b[x, y][3]:
                    o[x, y] = tuple(int(v) for v in P._mix(o[x, y][:3], (14, 4, 12), a)) + (255,)
    out.alpha_composite(body)
    return out


def _toppled(src, foot, rot, sx, sy, to_middle):
    """The standing drawing turned about its feet and then set DOWN on the floor row, whole (nothing of it is ever below the floor), its middle moved `to_middle` (0..1) of the way to the cell's."""
    w, h = src.size
    pad = Image.new('RGBA', (w * 3, h * 3), (0, 0, 0, 0))
    pad.alpha_composite(src, (w, h))
    im = _xform(pad, (foot[0] + w, foot[1] + h), sx=sx, sy=sy, rot=rot)
    b = im.getbbox()
    mid = (b[0] + b[2]) / 2.0 - w
    dx = int(round((foot[0] - mid) * to_middle))
    out = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    x0 = b[0] - w + dx
    part = im.crop(b)
    out.paste(part, (x0, h - (b[3] - b[1])))
    return out


GOES_DOWN = (0.93, 0.80, 0.66, 0.50, 0.33, 0.13)      # frames 2..7 of the Servant's death, as places in its getting up (`RISE_KEYS`)
SINKS = (0.05, 0.18, 0.38, 0.62, 0.84, 0.97)          # ...and of the Deep's, as how far down it has got (`bulk_dead`)


def _going_down(name, k, wide, ch, stand_x, u):
    """The Servant as its legs go from under it: its knees fold, it sits, it falls back (round 59: it was the standing picture turned stiff about its feet until they were in the air, and then it was flat). The
    Deep as it topples on to its face (it was the standing picture squashed to half its height, and then it was taller again)."""
    global GROWN, G
    old, P.CW, P.CH = (P.CW, P.CH), wide, ch
    g0, G = G, ch / k - 1.0
    GROWN = name == 'overgrown'
    try:
        c = P.Cel()
        if name == 'big':
            bulk_dead(c, wide / 2.0 / k, u)
        else:
            husk_rise(c, stand_x + (wide / 2.0 / k - LIES_AT - stand_x) * (1.0 - u) ** 1.15, u, dying=True)      # (its feet slide out from under it as it goes: it ends in the middle of its cell)
        g = GRADE_OF.get(name, name)
        HD.grade(c.im, g)
        P._outline(c, (26, 14, 34), 0.8)
        HD.rim(c.im, g)
        return c.im
    finally:
        P.CW, P.CH = old
        G = g0
        GROWN = False


def fallen(name, idle, foot, k, wide, ch, stand_x):
    """The Death strip of a kind whose body is drawn (12 frames): it goes down, lands, settles into `lying`."""
    body = lying(name, k, wide, ch)
    out = []
    for i in range(12):
        t = i / float(BODY_AT)
        pool = spilled(name, k, wide, ch, max(0.0, (i - 3) / 8.0) ** 0.6 if i > 3 else 0.0)
        if i < BODY_AT:
            src = idle[(i * 2) % 6]
            e = _ease(min(1.0, t))
            if name in ('standard', 'overgrown', 'big'):
                fig = _going_down(name, k, wide, ch, stand_x, (SINKS if name == 'big' else GOES_DOWN)[i - 2]) if i >= 2 else _toppled(src, foot, -4.0 * i, 1.0, 1.0, 0.0)      # (it staggers back first)
            else:                                                                          # the low ones go DOWN, not over: they spread as they sink
                flat = {'longarm': (1.06, 0.40), 'crawler_half': (1.15, 0.45)}[name]
                fig = _toppled(src, foot, 0.0, 1.0 + (flat[0] - 1.0) * e, 1.0 - (1.0 - flat[1]) * e * e, 0.0)
            if i == 0:
                fig = _flash(fig, 0.35)
        else:                                                                              # it lands: a hair too flat, a hair up, still
            fig = _xform(body, foot, sy=(0.86, 1.07, 0.97, 1.0)[i - BODY_AT], sx=(1.03, 0.99, 1.0, 1.0)[i - BODY_AT])
        out.append(set_down(pool, fig))
    return out


def build(name):
    """-> (list of (anim, [images]) in sheet order, cell (w, h)) for one monster, centred on a wide cell."""
    global ATK
    k = SCALE[name]
    with at_scale(k, CANVAS_W.get(name), CANVAS_H.get(name)):
        base = {kind: [im for im, _ in frames(name, kind)] for kind in ('idle', 'walk')}
        cw, ch = P.CW, P.CH
        bs = [im.getbbox() for im in base['idle'] + base['walk']]
        cx = (min(b[0] for b in bs) + max(b[2] for b in bs)) / 2.0
        if name == 'longarm':
            cx = CHIMERA_CX * k                                              # (the Chimera centres on its heap: the whips are what swing about, and they would drag a bbox centre with them)
        if name == 'spitter':
            cx = POD_CX * k                                                  # (the Pod centres on its body: the roots it trails behind it would drag a bbox centre back)
        if name == 'bulb':
            cx = BULB_CX * k                                                 # (the Bulb centres on its body: the roots and the lifted slabs on either side are not symmetrical)
        if name == 'flyer':
            cx = SM.SEAM_CX * k                                              # (the Seam centres on its body: the bolts and glints that flash off it are random and would drag a bbox centre about)
        wide = int(ch * CELL_WIDE.get(name, 1.4)) // 2 * 2                 # (the big's death spreads wider than the others': it was clipped at the cell edge)
        ox = int(round(wide / 2.0 - cx))
        foot = (wide / 2.0, ch - 1.0)

        def place(im):
            out = Image.new('RGBA', (wide, ch), (0, 0, 0, 0))
            out.alpha_composite(im, (ox, 0))
            return out
        idle = [place(im) for im in base['idle']]
        walk = [place(im) for im in base['walk']]
        # the attack: the drawing at its widest (a mouth, arms, a sack at full) driven forward — wind back, strike, recover
        pulses = (-0.4, -0.8, -1.0, 1.0, 1.0, 0.9, 0.5, 0.2, 0.0, -0.2)
        shifts = (-0.6, -1.4, -2.4, 3.6, 6.4, 5.2, 2.6, 0.8, 0.0, 0.0)           # x design px
        sqs = ((1.00, 1.00), (1.02, 0.97), (1.04, 0.95), (1.12, 0.96), (1.20, 0.92), (1.14, 0.95), (1.06, 0.98), (1.02, 1.0), (1.0, 1.0), (1.0, 1.0))
        attack = []
        phases = ATK_PHASES.get(name, ATK_PHASE)
        for i in range(10):
            c = P.Cel()
            ATK = phases[i]
            try:
                KINDS[name](c, 0.25, pulses[i], False, 3 + i)
            finally:
                ATK = None
            HD.grade(c.im, GRADE_OF.get(name, name))
            P._outline(c, (26, 14, 34), 0.8)
            HD.rim(c.im, GRADE_OF.get(name, name))
            if name in GLOW:                                                 # the Seam: the rift opens and it shrieks IN PLACE (no lunge, no squash: the lunge is the game's, the strike frame is held there)
                c.px = c.im.load()
                ATK = phases[i]
                try:
                    GLOW[name](c, False, 3 + i)
                finally:
                    ATK = None
                attack.append(place(c.im))
                continue
            fe = ATTACK_FEEL.get(name)
            if fe is None:
                attack.append(_xform(place(c.im), foot, dx=shifts[i] * k, sx=sqs[i][0], sy=sqs[i][1]))
            else:
                attack.append(_xform(place(c.im), foot, dx=shifts[i] * k * fe['lunge'], sx=1.0 + (sqs[i][0] - 1.0) * fe['squash'], sy=1.0 + (sqs[i][1] - 1.0) * fe['squash']))
        # the hit: thrown back, squashed, flashing white, then it rights itself
        hit = []
        for i, (dx, sy, fl) in enumerate(((-3.0, 0.90, 0.55), (-5.0, 0.84, 0.32), (-3.0, 0.92, 0.10), (-1.0, 0.97, 0.0))):
            src = idle[(i + 1) % 6]
            rock = 1.0
            if name in HIT_FEEL:
                sy, rock = 1.0 - (1.0 - sy) * HIT_FEEL[name]['squash'], HIT_FEEL[name]['rock']
                dx *= HIT_FEEL[name].get('push', 1.0)                       # (a rooted body is not thrown back: the Bulb's 'push' is 0)
            hit.append(_flash(_xform(src, foot, dx=dx * k, sx=1.0 + (1.0 - sy) * 0.6, sy=sy, rot=-4.0 * (1.0 - i / 3.0) * rock), fl) if fl else
                       _xform(src, foot, dx=dx * k, sy=sy, rot=-2.0 * rock))
        # the death: it rocks, goes over backward, hits the floor, and what is in it comes out
        if name == 'flyer':                                                        # ...the Seam does none of that: it splits, goes up in light and comes apart in the AIR (the hazard it leaves is its own strips: write_slash)
            death = []
            for i in range(12):
                c = P.Cel()
                SM.death_body(c, i)
                HD.grade(c.im, name)
                P._outline(c, (26, 14, 34), 0.8)
                HD.rim(c.im, name)
                c.px = c.im.load()
                SM.death_glow(c, i)
                death.append(place(c.im))
            c = P.Cel()                                                            # Dead_Dead: what lies on the floor (a scorch, two scraps, a hairline of dim light)
            SM.corpse(c)
            HD.grade(c.im, name)
            P._outline(c, (26, 14, 34), 0.8)
            HD.rim(c.im, name)
            c.px = c.im.load()
            SM.corpse_glow(c)
            return [('Idle', idle), ('Walk', walk), ('Attack', attack), ('Hit', hit), ('Death', death), ('Dead_Dead', [place(c.im)])], (wide, ch)
        if name in SHRIVEL:                                                            # a plant dries where it stands (no pool, no fall): it has no light as it dies
            dry = [place(im) for im, _ in frames(name, 'idle', glow=False)]
            death = [_flash(_shrivel_frame(dry[(i * 2) % 6], foot, i / 11.0, k), 0.35) if i == 0 else _shrivel_frame(dry[(i * 2) % 6], foot, i / 11.0, k) for i in range(12)]
            return [('Idle', idle), ('Walk', walk), ('Attack', attack), ('Hit', hit), ('Death', death), ('Dead_Dead', [death[-1]])], (wide, ch)
        if name in BODY_PUDDLE and name != 'crawler':
            death = fallen(name, idle, foot, k, wide, ch, HIP[0] + ox / float(k))
            sets = [('Idle', idle), ('Walk', walk), ('Attack', attack), ('Hit', hit), ('Death', death), ('Dead_Dead', [death[-1]])]
            if name in RISES:
                sets.append(('Rise', rising(name, k, wide, ch, HIP[0] + ox / float(k))))
            return sets, (wide, ch)
        death = []
        for i in range(12):
            t = i / 11.0
            e = _ease(t)
            src = idle[(i * 2) % 6]
            if name == 'crawler':                                                      # the Bloated BURSTS: the swelling heap, its puddle and the gobbets (_burst_frame)
                death.append(_burst_frame(i, src, foot, k, wide, ch))
                continue
            pool = _pool((wide, ch), foot, name, (4.0 + 24.0 * max(0.0, t - 0.25) ** 0.7) * k * POOL_SIZE.get(name, 1.0))
            if name == 'crawler_half':                                                 # a half does not burst: it slumps, flattens and spreads where it was (the Bloated's old death), at its own size
                body = _xform(src, foot, dx=-1.0 * k * e, sx=1.0 + 0.45 * e, sy=1.0 - 0.82 * e * e)
            else:
                df = DEATH_FEEL.get(name, {'dx': 9.0, 'sx': 0.25, 'sy': 0.45})
                body = _xform(src, foot, dx=-df['dx'] * k * e, sx=1.0 + df['sx'] * e, sy=1.0 - df['sy'] * e * e, rot=df.get('rot', -84.0) * e)
            if i == 0:
                body = _flash(body, 0.35)
            out = Image.new('RGBA', (wide, ch), (0, 0, 0, 0))
            out.alpha_composite(pool)
            out.alpha_composite(body)
            death.append(out)
        dead = [death[-1]]
        return [('Idle', idle), ('Walk', walk), ('Attack', attack), ('Hit', hit), ('Death', death), ('Dead_Dead', dead)], (wide, ch)


REGEN = '--regen' in sys.argv

# WHEN THE HIT LANDS (owner 2026-11-29: "we need to look at enemy attacks"). The enemy scripts deliver the blow when the attack state's timer runs out (standard / long arm / crawler / spitter 0.8 s,
# the big 1.2 s) — but the Attack art peaked at frame 4 (~0.4 s) and was back to its recovery frames by the time the blow landed, so the strike was seen 0.4 s BEFORE it hurt. Now the Attack's per-frame
# durations are set from those timer values: a slow WIND-UP (the tell), a short lunge, the STRIKE frame on screen as the blow lands, then the recovery.
ATTACK_STRIKE = {'standard': 0.8, 'overgrown': 1.0, 'rotten': 0.9, 'crawler_rotten': 0.8, 'big': 1.2, 'longarm': 0.77, 'spitter': 0.8, 'bulb': 1.0, 'crawler': 0.8, 'crawler_half': 0.5, 'flyer': 0.7}      # (the Bloated's half bites in half a second: scripts/enemy_zombie_crawler_half.gd `ATTACK_WIND`)
STRIKE_FRAME = 4                      # the frame of the Attack drawing where the lunge peaks (`shifts` in build)


WALK_FPS = {'crawler_half': 15.0}      # a kind whose Walk plays at its own rate (the default is ANIMS' 9 fps): the Bloated's half crawls at 62 px/s on the same hump as its parent's 26, so its 12-frame wave runs in
#                                        0.8 s (1.25 pulses a second) instead of 1.33 s, and the surge keeps in step with the strip (scripts/enemy_zombie_crawler.gd `_hump` follows the drawn frame)


ATTACK_SECS = {'longarm': (0.20, 0.20, 0.20, 0.05, 0.12, 0.10, 0.10, 0.12, 0.12, 0.12)}      # a kind with TWO blows (the Chimera) sets every frame's seconds: cocked 0.60 s, the RED lash lands as frame 4 ends (0.77 s), the WHITE one as frame 7 ends (1.09 s),
#                                                                                              then the two recovery frames (scripts/enemy_zombie_longarm.gd RED_BLOW_AT / ATTACK_WIND; tools/art/anim_consistency.py checks both)


def attack_durations(kind, n=10, fps=12.0):
    """Per-frame durations (in frame units at `fps`) so the strike frame ENDS exactly when the script's timer delivers the blow."""
    if kind in ATTACK_SECS:
        return [s * fps for s in ATTACK_SECS[kind]]
    T = ATTACK_STRIKE[kind]
    strike, lunge, rec = 0.09, 0.09, 0.07
    wind = max(0.1, T - strike - lunge) / float(STRIKE_FRAME - 1)          # frames 0..2 share the wind-up
    secs = [wind] * (STRIKE_FRAME - 1) + [lunge, strike] + [rec] * (n - STRIKE_FRAME - 1)
    return [s * fps for s in secs]


def build_kind(name):
    """`build`, for a kind that may be the ROT's version of another (ROT_BASE): that one's drawing, with ROTTEN set while it is made."""
    global ROTTEN
    ROTTEN = name in ROT_BASE
    try:
        sets, cell = build(ROT_BASE.get(name, name))
        k, base = SCALE[name], ROT_BASE.get(name, name)
        with at_scale(k, CANVAS_W.get(base), CANVAS_H.get(base)):
            def lay(i, body):                                                # (the blood runs out from under its chest: MV.LIES ahead of the middle, and the puddle's own drawing sits behind it)
                pool = spilled(base, k, cell[0], cell[1], max(0.0, (i - 5) / 6.0) ** 0.6 if i > 5 else 0.0)
                return set_down(MV._at(pool, cell, 16, 0), body)
            return MV.dress(name, sets, cell, lay=lay, xform=_xform, flash=_flash), cell
    finally:
        ROTTEN = False


def write_all():
    """One PNG STRIP per animation per monster: assets/monsters/<kind>/<Anim>.png (Idle, Walk, Attack, Hit, Death, Dead_Dead), frames left to right (owner 2026-11-25: "a sprite sheet for each
    animation type"). The SpriteFrames points at those files; an existing strip is not overwritten unless the generator is run with --regen (a hand-redrawn one is safe); the frame count is
    read from the file."""
    from pixlib import side_by_side
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for name, (sets, (cw, ch)) in zip(SCALE, side_by_side(build_kind, list(SCALE))):
        kdir = os.path.join(OUT, name)
        os.makedirs(kdir, exist_ok=True)
        files = {}
        for (an, _n, _fps, _loop), (_, fr) in zip(anims_of(name), sets):
            path = os.path.join(kdir, an + '.png')
            if REGEN or not os.path.exists(path):
                strip = Image.new('RGBA', (len(fr) * cw, ch), (0, 0, 0, 0))
                for c, im in enumerate(fr):
                    strip.alpha_composite(im, (c * cw, 0))
                strip.save(path)
            with Image.open(path) as im:
                files[an] = max(1, im.width // cw)
        res = ['[gd_resource type="SpriteFrames" format=3]', '']
        for (an, _n, _fps, _loop) in anims_of(name):
            res.append('[ext_resource type="Texture2D" path="res://assets/monsters/%s/%s.png" id="s_%s"]' % (name, an, an))
        res.append('')
        sub = []
        body = []
        for (an, _n, fps, loop) in anims_of(name):
            if an == 'Walk':
                fps = WALK_FPS.get(name, fps)
            n = files[an]
            fl = []
            for c in range(n):
                sid = 'a_%s_%s_%d' % (name, an, c)
                sub += ['[sub_resource type="AtlasTexture" id="%s"]' % sid, 'atlas = ExtResource("s_%s")' % an, 'region = Rect2(%d, 0, %d, %d)' % (c * cw, cw, ch), '']
                fl.append('{\n"duration": %.3f,\n"texture": SubResource("%s")\n}' % (attack_durations(name)[c] if an == 'Attack' and c < 10 else 1.0, sid))
            body.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (', '.join(fl), 'true' if (loop and an != 'Attack') else 'false', an, fps))
        res += sub + ['[resource]', 'animations = [%s]' % ', '.join(body), '']
        with open(os.path.join(OUT, name + '_frames.tres'), 'w') as fh:
            fh.write('\n'.join(res))
        meta[name] = dict(cell=[cw, ch], scale=SCALE[name], feet_row=ch - 1, anims={an: [r, files[an]] for r, (an, _n, _f, _l) in enumerate(anims_of(name))},
                          files={an: 'res://assets/monsters/%s/%s.png' % (name, an) for (an, _n, _f, _l) in anims_of(name)})
        if name == 'spitter':                       # where the Pod's spit leaves the bud, in the pose of the attack's frame 4 (px forward of the body's centre, px above the floor): scripts/enemy_zombie_spitter.gd reads it, tests/pod_test.gd checks it
            mx, mh = pod_muzzle(0.25, ATK_PHASES['spitter'][4], 7)
            meta[name]['muzzle'] = [round(mx, 1), round(mh, 1)]
            # the frames of the Attack strip the petals are OPEN in (a phase of 0.2 or more: the bud splitting, the fan and the rosette, the petals closing; the strip begins and ends shut): the spit must leave on one of them and the strip plays
            # on through the rest (scripts/enemy_zombie_spitter.gd RECOVER_FRAME; owner 2026-12-07: the glob came out when the petals were closed). tests/pod_test.gd reads it.
            opened = [i for i, p in enumerate(ATK_PHASES['spitter']) if p >= 0.2]
            meta[name]['open'] = [opened[0], opened[-1]]
            meta[name]['splat'] = write_spit_hit()  # the glob's splat on a body / the floor (assets/monsters/spit_hit.png): scripts/spit_splat.gd reads the cell, the origins and the ages from here
        if name == 'bulb':                          # where the Bulb's four globs leave the bud (the pose of the attack's frame 4): scripts/enemy_zombie_bulb.gd reads it, tests/bulb_test.gd checks it
            mx, mh = bulb_muzzle(0.25, ATK_PHASES['bulb'][4], 7)
            meta[name]['muzzle'] = [round(mx, 1), round(mh, 1)]
            meta[name].update(write_mucus(kdir))
    with open(os.path.join(OUT, 'monsters.json'), 'w') as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
    return meta


GLOB_FRAMES = 8
GLOB_FPS = 12.0                                         # a glob is 0.60-0.71 s in the air: eight frames at 12 fps are 0.67 s (the last one holds)
GLOOP_AGES = (0.02, 0.05, 0.09, 0.16, 0.26, 0.50)       # seconds since a glob landed: the splash spreading, the drops it threw up falling (the concept's puddle spreads in a tenth of a second and throws drops up for 0.4 s), then the heap that stays


def write_mucus(kdir):
    """THE BULB'S TWO GAME SPRITES, drawn by the concept's own functions (`enemy_concepts_f._mucus` / `_puddle`: one drawing per thing) at the Bulb's scale: `Glob.png` - one row per glob of the fan (the concept's seeds 1-4 and
    radii, `FAN_B`), `GLOB_FRAMES` wobbling frames each, the strings growing as it leaves the bud - and `Gloop.png` - one row per glob, the splash spreading and settling (`GLOOP_AGES`) into the heap it leaves on the floor. Returns the
    numbers the game reads (`monsters.json`, key 'bulb'): the cells, where the glob's centre / the floor is in them, and the fan itself."""
    import enemy_concepts_f as F
    k = SCALE['bulb']
    fan = F.FAN_B
    globs, gloops = [], []
    for i, (vx, vy, r) in enumerate(fan):
        rr = r * k
        row = []
        for f in range(GLOB_FRAMES):
            im = Image.new('RGBA', (96, 96), (0, 0, 0, 0))
            tt = f / GLOB_FPS
            F._mucus(im.load(), 96, 96, 48.0, 36.0, rr, i + 1, tt, min(1.0, tt / 0.10))
            row.append(im)
        globs.append(row)
        row = []
        for age in GLOOP_AGES:
            im = Image.new('RGBA', (160, 64), (0, 0, 0, 0))
            F._puddle(im.load(), 160, 64, 80.0, 63.0, rr, age, i + 1)
            row.append(im)
        gloops.append(row)

    def union(rows):
        boxes = [im.getbbox() for row in rows for im in row if im.getbbox()]
        return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    gb, pb = union(globs), union(gloops)
    gw, gh = gb[2] - gb[0], gb[3] - gb[1]
    pw, ph = pb[2] - pb[0], pb[3] - pb[1]
    for fname, rows, box, (cw, chh) in (('Glob.png', globs, gb, (gw, gh)), ('Gloop.png', gloops, pb, (pw, ph))):
        path = os.path.join(kdir, fname)
        if REGEN or not os.path.exists(path):
            sheet = Image.new('RGBA', (len(rows[0]) * cw, len(rows) * chh), (0, 0, 0, 0))
            for ri, row in enumerate(rows):
                for ci, im in enumerate(row):
                    sheet.alpha_composite(im.crop(box), (ci * cw, ri * chh))
            sheet.save(path)
    return {'glob': {'file': 'res://assets/monsters/bulb/Glob.png', 'cell': [gw, gh], 'centre': [48.0 - gb[0], 36.0 - gb[1]], 'rows': len(fan), 'frames': GLOB_FRAMES, 'fps': GLOB_FPS,
                     'radius': [round(r * k, 2) for (_vx, _vy, r) in fan]},
            'gloop': {'file': 'res://assets/monsters/bulb/Gloop.png', 'cell': [pw, ph], 'floor': [80.0 - pb[0], 63.0 - pb[1]], 'rows': len(fan), 'ages': list(GLOOP_AGES),
                      'half_width': [round(2.3 * r * k, 1) for (_vx, _vy, r) in fan]},
            'fan': [[vx, vy] for (vx, vy, _r) in fan]}


def write_slash():
    """THE SEAM'S SLASH, the hazard it leaves where it died (a node of its own: scenes/seam_slash.tscn): three strips in `assets/monsters/flyer/` - Form (the rift tears open from the burst), Slash (it stands, crackling; loops)
    and Fade (it thins and breaks up: the tell that it is nearly gone) - a SpriteFrames, `assets/monsters/seam_slash_frames.tres`, and the numbers the game reads (the slash's drawn length and width at each frame, the
    cell) in `data/seam_slash.json`, so what the player sees and what hurts them are the same figures. All light: no body, no outline, laid directly."""
    k = SM.SCALE
    kdir = os.path.join(OUT, 'flyer')
    os.makedirs(kdir, exist_ok=True)
    strips = (('Form', 'form', len(SM.SLASH_FORM), 10.0, False), ('Slash', 'loop', SM.SLASH_LOOP, 6.0, True), ('Fade', 'fade', len(SM.SLASH_FADE), 5.0, False))
    with at_scale(k, SM.SLASH_W, SM.SLASH_H):
        cw, ch = P.CW, P.CH
        for (an, kind, n, _fps, _loop) in strips:
            path = os.path.join(kdir, an + '.png')
            if REGEN or not os.path.exists(path):
                strip = Image.new('RGBA', (n * cw, ch), (0, 0, 0, 0))
                for i in range(n):
                    c = P.Cel()
                    SM.slash_glow(c, kind, i)
                    strip.alpha_composite(c.im, (i * cw, 0))
                strip.save(path)
    res = ['[gd_resource type="SpriteFrames" format=3]', '']
    for (an, _kind, _n, _fps, _loop) in strips:
        res.append('[ext_resource type="Texture2D" path="res://assets/monsters/flyer/%s.png" id="s_%s"]' % (an, an))
    res.append('')
    sub, body = [], []
    for (an, _kind, n, fps, loop) in strips:
        with Image.open(os.path.join(kdir, an + '.png')) as im:
            n = max(1, im.width // cw)
        fl = []
        for c in range(n):
            sid = 'a_slash_%s_%d' % (an, c)
            sub += ['[sub_resource type="AtlasTexture" id="%s"]' % sid, 'atlas = ExtResource("s_%s")' % an, 'region = Rect2(%d, 0, %d, %d)' % (c * cw, cw, ch), '']
            fl.append('{\n"duration": 1.000,\n"texture": SubResource("%s")\n}' % sid)
        body.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (', '.join(fl), 'true' if loop else 'false', an, fps))
    res += sub + ['[resource]', 'animations = [%s]' % ', '.join(body), '']
    with open(os.path.join(OUT, 'seam_slash_frames.tres'), 'w') as fh:
        fh.write('\n'.join(res))
    meta = {'generated_by': 'tools/art/creatures.py (write_slash); do not hand-edit',
            'cell': [cw, ch], 'scale': k, 'centre': [cw / 2.0, ch / 2.0],
            'len_px': round(SM.SLASH_LEN * k, 2),
            'glow_px': 4.0,                                                                   # the dithered glow reaches this far beyond the bright edge
            'form': [{'len_frac': f, 'width_px': round(w * k, 2)} for f, w in SM.SLASH_FORM],
            'loop_width_px': round(SM.SLASH_FORM[-1][1] * k, 2),
            'fade_width_px': [round(w * k, 2) for w in SM.SLASH_FADE],
            'fps': {'Form': 10.0, 'Slash': 6.0, 'Fade': 5.0},
            'frames': {'Form': len(SM.SLASH_FORM), 'Slash': SM.SLASH_LOOP, 'Fade': len(SM.SLASH_FADE)}}
    data_dir = os.path.abspath(os.path.join(OUT, '..', '..', 'data'))
    with open(os.path.join(data_dir, 'seam_slash.json'), 'w') as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
        fh.write('\n')
    return meta


def write_spit():
    """The spitter's shot: a fat blob of green with a bright core and drops trailing off it, six frames of 64 x 64 (the old sheet's size), flying right."""
    acid = pal('a4ff2a', '3ab81e', '167a2a', 'f4ffb0')
    sheet = Image.new('RGBA', (64 * 6, 64), (0, 0, 0, 0))
    with at_scale(2.0):
        for i in range(6):
            c = P.Cel()
            a = 2.0 * math.pi * i / 6.0
            r = 5.0 + 0.5 * math.sin(a)
            blob(c, 23.0 + 1.4, 29.0, r, r * (0.92 - 0.06 * math.sin(a)), acid)
            for j in range(3):                                                         # drops trailing behind, jostling
                x = 23.0 - 5.0 - j * 3.2
                y = 29.0 + 1.6 * math.sin(a + j * 1.9)
                blob(c, x, y, 2.1 - 0.5 * j, 2.1 - 0.5 * j, acid, wet=False)
            blob(c, 24.6, 27.2, 1.6, 1.3, {'m': WHITE, 'd': WHITE, 'dd': WHITE, 'l': WHITE, 'll': WHITE}, wet=False)   # the shine
            P._outline(c, (10, 40, 12), 0.7)
            sheet.alpha_composite(c.im.crop((14, 26, 78, 90)), (64 * i, 0))
    sheet.save(os.path.join(OUT, 'spit.png'))


# THE SPIT'S SPLAT (owner 2026-12-07, of the Pod's glob in the creature GIFs: "it just disappears, and seemingly has no animation for when it connects with the hit box"). Two rows of SPLAT_FRAMES cells, drawn in the glob's own
# four bands and dark green rim (write_spit above: one drawing per thing), as the glob comes in from the LEFT (the sheet is mirrored for a glob that flies left):
#   BODY  - it hits a person: the blob flattens against them, spreads up and down the surface, throws drops back the way it came and starts to run in two drips; the origin is the impact point
#   FLOOR - it lands: the blob squashes, spreads into a thin wet film, throws a crown of drops up that fall as spots round it; the origin is the floor line under the landing
# `SPLAT_AGES` are the seconds since the impact at which each frame is shown (the last one holds); scripts/spit_splat.gd reads them, and the cell and the origins, from `monsters.json` -> spitter.splat (tests/pod_test.gd compares).
SPLAT_FRAMES = 7
SPLAT_CELL = (96, 64)
SPLAT_ORIGIN = {'body': (48, 32), 'floor': (48, 52)}                    # px in the cell: the impact point / the floor line under the landing (the cell's middle column both times, so a mirrored sheet stays on its origin)
SPLAT_AGES = {'body': (0.00, 0.04, 0.08, 0.13, 0.19, 0.26, 0.34), 'floor': (0.00, 0.04, 0.08, 0.14, 0.22, 0.32, 0.50)}
SPLAT_G = 220.0                                                         # design px / s^2 on the drops (the glob's own flight is the game's, this is only how the thrown drops fall)
SPLAT_DRAG = 0.20                                                       # seconds: a drop's sideways speed dies away with this time constant, so none leaves the cell
SPLAT_RIM = (10, 40, 12)


def _acid_parts(c, parts, t):
    """Shade shapes of acid in `blob`'s four hard bands and its white glint - the same lighting as the flying glob - each by its OWN frame, so a thin run down a body is lit across its width instead of being one dark stripe.
    A part is (inside, (x0, y0, x1, y1), (cx, cy, rx, ry), glint): `inside(x, y)` says whether a design-px point is in the shape, the box bounds the search, the frame is what the bands are measured against. Drawn in order."""
    for inside, (x0, y0, x1, y1), (cx, cy, rx, ry), glint in parts:
        for y in range(int(y0 * K), int(y1 * K) + 1):
            for x in range(int(x0 * K), int(x1 * K) + 1):
                if not inside((x + 0.5) / K, (y + 0.5) / K):
                    continue
                nx, ny = ((x + 0.5) / K - cx) / max(rx, 0.3), ((y + 0.5) / K - cy) / max(ry, 0.3)
                lit = 0.62 * nx - 0.72 * ny
                k = 'dd' if lit < -0.78 else ('d' if lit < -0.28 else ('l' if lit > 0.52 else 'm'))
                if glint and (nx - 0.38) ** 2 + (ny + 0.48) ** 2 < 0.035 and rx > 2.0:
                    k = 'll'
                c.raw(x, y, t[k])


def _acid_mass(c, cx, cy, rx, ry, t, phi=0.0, glint=True):
    """A lumpy mass of acid (cx, cy, rx, ry in design px): the edge wanders a little - a splat is not an ellipse."""
    def inside(x, y):
        nx, ny = (x - cx) / max(rx, 0.3), (y - cy) / max(ry, 0.3)
        th = math.atan2(ny, nx)
        rho = 1.0 + 0.11 * math.sin(3.0 * th + phi) + 0.07 * math.sin(5.0 * th + 2.0 * phi)
        return nx * nx + ny * ny <= rho * rho
    _acid_parts(c, [(inside, (cx - rx * 1.2 - 1, cy - ry * 1.2 - 1, cx + rx * 1.2 + 1, cy + ry * 1.2 + 1), (cx, cy, rx, ry), glint)], t)


def _star(ix, iy, radius, spikes, grow, sx=1.0, sy=1.0):
    """`inside` for a burst: a round mass of `radius` with a ragged spike thrown out along each of `spikes` (angle, length as a multiple of the radius, half-width in radians) as `grow` goes 0..1;
    (sx, sy) stretch the whole of it (a mass running down a surface is taller than it is wide)."""
    def inside(x, y):
        dx, dy = (x - ix) / sx, (y - iy) / sy
        r = math.hypot(dx, dy)
        if r > radius * (1.0 + 1.4 * grow) + 0.5:
            return False
        th = math.atan2(dy, dx)
        rho = 1.0
        for (al, ln, w) in spikes:
            d = abs((th - al + math.pi) % (2.0 * math.pi) - math.pi)
            if d < w:
                rho = max(rho, 1.0 + ln * grow * (1.0 - d / w) ** 1.4)
        return r <= radius * rho
    return inside


def _run(x, y0, length, w0, w1, bead):
    """`inside` for a string of acid hanging from (x, y0) down `length` design px, tapering from half-width w0 to w1, ending in a bead of radius `bead`."""
    def inside(px, py):
        if y0 <= py <= y0 + length:
            return abs(px - x) <= w0 + (w1 - w0) * (py - y0) / max(length, 0.1)
        return math.hypot(px - x, py - (y0 + length)) <= bead
    return inside


def _thrown_drops(seed, n, spread, speed, life, size):
    """The drops a splat throws: (angle, speed, lifetime, radius, start offset) per drop, seeded so every frame of a row sees the SAME drops, a little further on. `spread` is (lowest, highest angle) in radians."""
    rnd = random.Random(seed)
    return [(rnd.uniform(*spread), rnd.uniform(*speed), rnd.uniform(*life), rnd.uniform(*size), rnd.uniform(-1.0, 1.0)) for _ in range(n)]


def _drop_at(x0, y0, ang, v, a):
    """Where a thrown drop is `a` seconds on (design px, y down): its sideways speed dies away (SPLAT_DRAG), gravity keeps pulling it down."""
    tau = SPLAT_DRAG * (1.0 - math.exp(-a / SPLAT_DRAG))
    return x0 + math.cos(ang) * v * tau, y0 + math.sin(ang) * v * tau + 0.5 * SPLAT_G * a * a


def _splat_body(a, acid):
    """One frame of the BODY splat, `a` seconds after the glob hit: design canvas (60 x 58 design px at K = 2), the impact point at (30, 29)."""
    c = P.Cel()
    ix, iy = 30.0, 29.0
    e = _ease(min(1.0, a / 0.09))                                      # it bursts open in under a tenth of a second (frame 0 is the glob itself, flattened: the same size, so nothing jumps)
    run = min(1.0, max(0.0, (a - 0.12) / 0.22))                        # then the mass sags, thins and runs down them
    R = 5.0 + 1.4 * e - 2.4 * run
    cy = iy + 3.4 * run * run
    rnd = random.Random(31)
    spikes = [(2.0 * math.pi * k / 8.0 + rnd.uniform(-0.28, 0.28), rnd.uniform(0.55, 1.25), rnd.uniform(0.20, 0.34)) for k in range(8)]
    grow = 0.9 * e * (1.0 - run)
    box = (ix - R * 2.4 - 1, cy - R * 2.4 - 1, ix + R * 2.4 + 1, cy + R * 2.4 + 8.0)
    for (ang, v, life, r, off) in _thrown_drops(31, 12, (math.pi * 0.55, math.pi * 1.45), (34.0, 88.0), (0.18, 0.36), (0.8, 2.0)) + _thrown_drops(32, 4, (-math.pi, math.pi), (28.0, 60.0), (0.14, 0.26), (0.7, 1.4)):
        if a >= life or a <= 0.0:
            continue                                                   # (none in the first frame: it is still the glob)
        x, y = _drop_at(ix + math.cos(ang) * R, cy + math.sin(ang) * R, ang, v, a + 0.01)
        rr = max(0.55, r * (1.0 - (a / life) ** 2))
        blob(c, x, y, rr, rr, acid, wet=False)
    parts = []
    sx, sy = 1.0 - 0.18 * run, 1.0 + 0.75 * run                       # what is left of it is a smear, taller than it is wide, not a bead
    if run > 0.0:                                                      # two runs hang from the lower edge, one longer, each ending in a bead: drawn first, so the burst lies over where they start
        for (dx, longest) in ((-1.5, 7.0), (1.2, 4.2)):
            ln = longest * run
            top = cy + R * sy * 0.5
            parts.append((_run(ix + dx, top, ln + R * 0.3, 1.25, 0.75, 1.25), (ix + dx - 3.0, cy, ix + dx + 3.0, top + ln + R * 0.3 + 3.0), (ix + dx, top + (ln + R * 0.3) * 0.5, 1.2, (ln + R * 0.3) * 0.5 + 1.0), False))
    parts.append((_star(ix, cy, R, spikes, grow, sx, sy), box, (ix, cy, R * 1.65 * sx, R * 1.65 * sy), False))
    _acid_parts(c, parts, acid)
    if run < 0.75:                                                     # the wet glint on the mass's lit upper right (the spikes carry none: they are thin)
        blob(c, ix + 0.40 * R, cy - 0.50 * R * sy, 1.5 - 0.5 * run, 1.2 - 0.4 * run, {'m': WHITE, 'd': WHITE, 'dd': WHITE, 'l': WHITE, 'll': WHITE}, wet=False)
    P._outline(c, SPLAT_RIM, 0.7)
    return c.im.crop((60 - SPLAT_ORIGIN['body'][0], 58 - SPLAT_ORIGIN['body'][1], 60 + SPLAT_CELL[0] - SPLAT_ORIGIN['body'][0], 58 + SPLAT_CELL[1] - SPLAT_ORIGIN['body'][1]))


def _splat_floor(a, acid):
    """One frame of the FLOOR splat, `a` seconds after the glob landed: the floor line is design row 50, the landing at column 30."""
    c = P.Cel()
    fx, fy = 30.0, 50.0
    e = _ease(min(1.0, a / 0.09))                                      # it squashes and spreads in under a tenth of a second...
    settle = min(1.0, max(0.0, (a - 0.09) / 0.41))                     # ...and then slowly thins
    rx, ry = 4.8 + 6.6 * e + 1.2 * settle, 4.6 - 3.0 * e - 0.4 * settle
    stain = _ease(min(1.0, a / 0.14))                                  # the wet mark under and round the film, darker than it
    if stain > 0.0:
        _acid_mass(c, fx, fy - 0.5, (rx + 2.2) * stain, 0.9 + 0.5 * stain, {k: acid['dd'] for k in ('m', 'd', 'dd', 'l', 'll')}, phi=2.1, glint=False)
    for (ang, v, life, r, off) in _thrown_drops(47, 9, (-math.pi + 0.35, -0.35), (55.0, 95.0), (0.30, 0.55), (0.9, 1.8)):                 # a crown of drops thrown up and out
        x0, y0 = fx + off * 2.2, fy - 2.5
        x, y = _drop_at(x0, y0, ang, v, a)
        if y < fy - 0.8 and a < life:
            rr = max(0.6, r * (1.0 - 0.5 * (a / life)))
            blob(c, x, y, rr, rr, acid, wet=False)
        else:                                                          # it has come down: a spot on the floor where it landed (the same place every frame after)
            al = a
            while al > 0.0 and _drop_at(x0, y0, ang, v, al)[1] >= fy - 0.8:
                al -= 0.01
            xl = _drop_at(x0, y0, ang, v, max(al, 0.0))[0]
            if a > 0.0 and abs(xl - fx) > rx * 0.55:
                blob(c, xl, fy - 0.6, r * 1.3, 0.6, acid, wet=False)
    _acid_mass(c, fx, fy - ry, rx, ry, acid, phi=0.4)
    P._outline(c, SPLAT_RIM, 0.7)
    return c.im.crop((60 - SPLAT_ORIGIN['floor'][0], 100 - SPLAT_ORIGIN['floor'][1], 60 + SPLAT_CELL[0] - SPLAT_ORIGIN['floor'][0], 100 + SPLAT_CELL[1] - SPLAT_ORIGIN['floor'][1]))


def write_spit_hit():
    """`assets/monsters/spit_hit.png` (the sheet above: two rows, BODY then FLOOR, SPLAT_FRAMES cells each) - returns the numbers the game reads (`monsters.json` -> spitter.splat)."""
    acid = pal('a4ff2a', '3ab81e', '167a2a', 'f4ffb0')
    sheet = Image.new('RGBA', (SPLAT_CELL[0] * SPLAT_FRAMES, SPLAT_CELL[1] * 2), (0, 0, 0, 0))
    with at_scale(2.0, 60):
        for r, (row, make) in enumerate((('body', _splat_body), ('floor', _splat_floor))):
            for i, a in enumerate(SPLAT_AGES[row]):
                sheet.alpha_composite(make(a, acid), (SPLAT_CELL[0] * i, SPLAT_CELL[1] * r))
    sheet.save(os.path.join(OUT, 'spit_hit.png'))
    return {'file': 'res://assets/monsters/spit_hit.png', 'cell': list(SPLAT_CELL), 'frames': SPLAT_FRAMES, 'rows': ['body', 'floor'],
            'origin': {k: list(v) for k, v in SPLAT_ORIGIN.items()}, 'ages': {k: list(v) for k, v in SPLAT_AGES.items()}}


OPENING_SCALE = {'standard': 0.55, 'big': 0.42, 'crawler': 0.62}


def write_opening_things():
    """The monsters as they are seen from the street (the night opening: far across the garden, 15-30 px tall): the idle cycle drawn at a small scale,
    cropped to one cell, on one sheet — a row a monster, six frames. `assets/monsters/opening_things.png` + `.json`."""
    rows = []
    cell = [0, 0]
    for name, k in OPENING_SCALE.items():
        with at_scale(k):
            frs = [im for im, _ in frames(name, 'idle')]
            if name in MV.LOW_KINDS:                                         # (the one that lives in a crouch now: its own idle strip, made small)
                strip = Image.open(os.path.join(OUT, name, 'Idle.png')).convert('RGBA')
                cw, r = strip.width // 6, k / SCALE[name]
                frs = [strip.crop((i * cw, 0, i * cw + cw, strip.height)) for i in range(6)]
                frs = [MV._clean(im.resize((int(im.width * r), int(im.height * r)), Image.BOX), 1) for im in frs]
            bs = [im.getbbox() for im in frs]
            x0, x1 = min(b[0] for b in bs), max(b[2] for b in bs)
            y0, y1 = min(b[1] for b in bs), max(b[3] for b in bs)
            rows.append((name, [im.crop((x0, y0, x1, y1)) for im in frs]))
            cell = [max(cell[0], x1 - x0), max(cell[1], y1 - y0)]
    sheet = Image.new('RGBA', (cell[0] * 6, cell[1] * len(rows)), (0, 0, 0, 0))
    for r, (name, frs) in enumerate(rows):
        for c, im in enumerate(frs):
            sheet.alpha_composite(im, (c * cell[0] + (cell[0] - im.width) // 2, r * cell[1] + cell[1] - im.height))
    sheet.save(os.path.join(OUT, 'opening_things.png'))
    with open(os.path.join(OUT, 'opening_things.json'), 'w') as fh:
        json.dump({'cell': cell, 'frames': 6, 'kinds': [n for n, _ in rows]}, fh, indent=1)
    return cell


if __name__ == '__main__':
    m = write_all()
    write_spit()
    write_slash()
    print('opening things cell', write_opening_things())
    for k, v in m.items():
        print(k, v['cell'], v['scale'])

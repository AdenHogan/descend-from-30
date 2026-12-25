"""LONG HAIR THAT MOVES (round 61, for tools/art/cast.py): a lock is a string of points hung from the head, with weight, drag and the head's own movement on it; what it does over a clip is worked out once, run round until it
repeats if the clip loops, and each frame's string is drawn as a fine strand of whole pixels that thins to its tip. Many fine ones that move together: the first try was two thick ones, and the owner saw ropes ("two thick strands.
Looks a bit matted"). Each strand is one tone, the streaks of the cap going on down; only the far edge of the whole head of hair is dark.

Everything is in Joe's native pixels and seconds. No picture is turned or stretched to make it move: the strings move, the ribbons are drawn fresh on them.
"""
import math

import numpy as np

GRAVITY = 215.0                                                         # px/s2. He is 46 px for about 1.7 m, so a real fall is 265: a little less, and it floats
DRAG = 0.030                                                            # what the air does to it, by the square of the speed through it
SUB = 14                                                                # steps between two frames


def swing(roots, fps, wind=0.0, loop=True, length=16.0, n=8, stiff=0.55, gravity=GRAVITY, drag=DRAG, floor=None, damp=2.2, reach=40.0, settle=0):
    """One lock over one clip. `roots` = [(x, y, dx, dy)]: where it leaves the head on each frame, and which way. `wind` = how fast the body goes forward (the air comes back past it). `reach` = how far (degrees) its tip may
    swing to either side of the way it hangs in that wind: a jerk of the head throws it out, never up over the face. `settle` = over how many of its last frames a clip that plays once comes to rest. Returns [(n + 1) x 2 points] a frame."""
    seg = length / n
    r = np.array([q[:2] for q in roots], float)
    d = np.array([q[2:4] for q in roots], float)
    d /= np.maximum(1e-6, np.hypot(d[:, 0], d[:, 1]))[:, None]
    dt = 1.0 / (fps * SUB)
    p = np.array([r[0] + d[0] * seg * k for k in range(n + 1)])
    old = p.copy()
    air = np.array([-wind, 0.0])

    def step(root, way):
        nonlocal p, old
        v = (p - old) / dt
        rel = air - v
        speed = np.hypot(rel[:, 0], rel[:, 1])[:, None]
        a = np.array([0.0, gravity]) + drag * speed * rel - damp * v
        new = p + (p - old) * 0.995 + a * dt * dt
        old = p
        p = new
        p[0] = root
        k = stiff                                                        # it leaves the head the way it is combed, and forgets that further down
        p[1] = p[1] * (1 - k) + (root + way * seg) * k
        for _ in range(10):
            p[0] = root
            for j in range(n):
                e = p[j + 1] - p[j]
                L = math.hypot(e[0], e[1]) or 1e-6
                c = e * (1 - seg / L)
                if j == 0:
                    p[1] = p[1] - c
                else:
                    p[j] = p[j] + c * 0.5
                    p[j + 1] = p[j + 1] - c * 0.5
        if hung is not None:
            for j in range(n):
                e = p[j + 1] - p[j]
                turn = (math.atan2(e[1], e[0]) - hung[j] + math.pi) % (2 * math.pi) - math.pi
                most = math.radians(reach) * (0.35 + 0.65 * (j + 1) / n)
                if abs(turn) > most:
                    a = hung[j] + math.copysign(most, turn)
                    q = p[j] + np.array([math.cos(a), math.sin(a)]) * seg
                    old[j + 1] += (q - p[j + 1]) * 0.92                  # (stopped, not bounced)
                    p[j + 1] = q
        if floor is not None:
            p[:, 1] = np.minimum(p[:, 1], floor)

    hung = None
    for _ in range(int(fps * SUB * 2.0)):                                # hang still first
        step(r[0], d[0])
    rest = p - r[0]
    old = p.copy()
    e = rest[1:] - rest[:-1]
    hung = np.arctan2(e[:, 1], e[:, 0])
    out = []
    laps = 7 if loop else 1
    for lap in range(laps):
        for i in range(len(r)):
            j = (i - 1) % len(r) if loop or i else i
            for s in range(1, SUB + 1):
                t = s / SUB
                w = d[j] + (d[i] - d[j]) * t
                step(r[j] + (r[i] - r[j]) * t, w / max(1e-6, math.hypot(w[0], w[1])))
            if lap == laps - 1:
                q = p
                if settle and not loop and i > len(r) - 1 - settle:
                    w = (i - (len(r) - 1 - settle)) / settle
                    q = p * (1 - w) + (rest + r[i]) * w
                out.append(np.round(q * 16.0) / 16.0)                    # (the same on every machine)
    return out


def wave(points, deep, phase, waves=1.15):
    """The same lock with a soft wave in it that grows towards the tip: `deep` pixels to either side there."""
    pts = np.asarray(points, float)
    n = len(pts) - 1
    d = np.zeros_like(pts)
    d[1:-1] = pts[2:] - pts[:-2]
    d[0], d[-1] = pts[1] - pts[0], pts[-1] - pts[-2]
    d /= np.maximum(1e-6, np.hypot(d[:, 0], d[:, 1]))[:, None]
    s = np.arange(n + 1) / n
    k = (deep * s * np.sin(2 * math.pi * (waves * s - phase)))[:, None]
    return np.round((pts + np.stack([-d[:, 1], d[:, 0]], 1) * k) * 16.0) / 16.0


def curve(knots, n=14):
    """A smooth line through a few points put down by hand."""
    k = np.array([knots[0]] + list(knots) + [knots[-1]], float)
    out = []
    for i in range(1, len(k) - 2):
        for j in range(n):
            t = j / n
            out.append(0.5 * ((2 * k[i]) + (k[i + 1] - k[i - 1]) * t + (2 * k[i - 1] - 5 * k[i] + 4 * k[i + 1] - k[i + 2]) * t * t + (3 * k[i] - k[i - 1] - 3 * k[i + 1] + k[i + 2]) * t ** 3))
    out.append(k[-2])
    return np.round(np.array(out) * 16.0) / 16.0


def strand(points, wide, taper=0.5, tip=0.42):
    """The pixels of a fine lock along `points`: `wide` = its half width, the last `taper` of its length thins to `tip`."""
    pts = np.asarray(points, float)
    seg = np.hypot(*(pts[1:] - pts[:-1]).T)
    along = np.concatenate([[0.0], np.cumsum(seg)])
    total = max(1e-6, along[-1])
    out = set()
    for y in range(int(pts[:, 1].min() - wide - 2), int(pts[:, 1].max() + wide + 3)):
        for x in range(int(pts[:, 0].min() - wide - 2), int(pts[:, 0].max() + wide + 3)):
            px, py = x + 0.5, y + 0.5
            best = (1e9, 0.0)
            for j in range(len(seg)):
                (ax, ay), (bx, by) = pts[j], pts[j + 1]
                vx, vy = bx - ax, by - ay
                L = vx * vx + vy * vy
                u = 0.0 if L == 0 else max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / L))
                qx, qy = px - ax - u * vx, py - ay - u * vy
                best = min(best, (qx * qx + qy * qy, along[j] + u * seg[j]))
            s = best[1] / total
            w = wide if s < 1 - taper else wide + (tip - wide) * (s - 1 + taper) / taper
            if math.sqrt(best[0]) <= w + 0.02:
                out.add((x, y))
    return out

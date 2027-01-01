"""EVERY OPEN EYE IS THREE PIXELS WIDE, FOUR APART (owner, round 90: "Vivianne's eyes don't match the others, they are wider in pixel count, specifically the left one"). A strip is laid in its cells at 1.75, so an eye two
true pixels wide came out 3 or 4 by where the head happened to stand, and one answer had made hers three wide (6). `even(strip, skin)` is the last thing done to a strip of Vivianne's, Amina's or Alex's: the outer column
of the far-left eye and the inner one of the other go back to the skin between them. Nothing else of the face is touched; a back view, a face in a hand and a head on its side have no such pair and stay."""
import numpy as np
from PIL import Image
from scipy import ndimage

CELL, WIDE, APART = 108, 3, 4
SKIN = {'vivianne': (243, 201, 165), 'amina': (160, 94, 46), 'alex': (122, 74, 54)}


def pair(f, skin):
    """(left eye, right eye, the skin between them) as (x, y, w, h), or None."""
    dark = (f[..., :3].max(-1) < 14) & (f[..., 3] > 0)
    found = [(s[1].start, s[0].start, s[1].stop - s[1].start, s[0].stop - s[0].start) for s in ndimage.find_objects(ndimage.label(dark)[0])]
    found, best = [b for b in found if 2 <= b[2] <= 7 and b[3] <= 5], None
    for p in found:
        for q in found:
            gap = q[0] - p[0] - p[2]
            if not (2 <= gap <= 5 and abs(p[1] - q[1]) <= 1 and abs(p[3] - q[3]) <= 1) or best and best[0][1] <= p[1]: continue
            mid = f[p[1], p[0] + p[2] + gap // 2]
            if mid[3] and np.abs(mid[:3].astype(int) - skin).max() < 46: best = (p, q, mid.copy())
    return best


def even(strip, who):
    a = np.array(strip.convert('RGBA'))
    if who not in SKIN or a.shape[0] != CELL or a.shape[1] % CELL: return strip
    for i in range(a.shape[1] // CELL):
        f = a[:, i * CELL:(i + 1) * CELL]; got = pair(f, np.array(SKIN[who]))
        if got is None: continue
        (lx, ly, lw, lh), (rx, ry, rw, rh), skin = got
        inner = min(max(rw - WIDE, 0), max(0, APART - (rx - lx - lw)))             # off the near side of the right eye only until they stand four apart; the rest comes off its far side
        for x0, x1, y, h in ((lx, lx + lw - WIDE, ly, lh), (rx, rx + inner, ry, rh), (rx + inner + WIDE, rx + rw, ry, rh)):
            if x1 > x0:
                c = f[y:y + h, x0:x1]; c[(c[..., :3].max(-1) < 14) & (c[..., 3] > 0)] = skin
    return Image.fromarray(a)

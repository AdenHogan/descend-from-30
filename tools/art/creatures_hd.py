"""THE REFINEMENT PASS for the things (owner 2026-11-28: "do the same refinement pass on the enemies"; the same asks as for the players: more detail, more colour, more quality — the variety of
hue of the classic 2D side-scrollers).

`grade(im, kind)` runs on each finished frame BEFORE the outline: SHADOWS are pushed toward a kind-specific cold tone (indigo, wine, deep teal) and LIGHTS toward a warm or acid one, so no creature is one
hue made darker and lighter; a fine MOTTLE (a sparse darker speck pattern on the mid-tones) gives the flesh a surface. `rim(im, kind)` runs AFTER the outline: a thin cool light just inside the
lower-right edge (a comic-book rim) and a hot wet SPECULAR on the upper-left of every large mass.
"""
import math

import people as P

SHADOW = {'standard': (36, 20, 60), 'big': (10, 16, 44), 'longarm': (100, 56, 116), 'spitter': (40, 16, 56), 'crawler': (70, 18, 40), 'flyer': (22, 8, 56), 'cross': (50, 20, 42),
          'bulb': (34, 14, 58), 'bulbw': (34, 14, 58), 'pod': (36, 24, 44), 'podw': (36, 24, 44)}      # (the plants: shadows go to a cold teal-violet, lights to a warm lime)
LIGHT = {'standard': (222, 210, 180), 'big': (170, 214, 246), 'longarm': (255, 240, 232), 'spitter': (214, 255, 126), 'crawler': (232, 176, 184), 'flyer': (236, 214, 255), 'cross': (255, 226, 184),
         'bulb': (232, 255, 150), 'bulbw': (232, 255, 150), 'pod': (240, 255, 150), 'podw': (240, 255, 150)}
MOTTLE = {'longarm': 0.4, 'flyer': 0.15, 'cross': 0.06, 'bulb': 0.10, 'bulbw': 0.10, 'pod': 0.22, 'podw': 0.22}                                                         # how strong the skin's speckle is (default 1.0): the long arm's skin is thin, smooth and wet
RIM = {'standard': (150, 214, 255), 'big': (170, 200, 255), 'longarm': (176, 212, 255), 'spitter': (150, 255, 200), 'crawler': (190, 220, 255), 'flyer': (150, 210, 255), 'cross': (255, 160, 94),
       'bulb': (176, 255, 150), 'bulbw': (176, 255, 150), 'pod': (200, 255, 140), 'podw': (200, 255, 140)}
KIND_OF = {'crawler_half': 'crawler'}              # a kind that is made of another's flesh is graded with its tones (the Bloated's half: the same heap, drawn smaller)


def _lum(c):
    return (0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]) / 255.0


def grade(im, kind):
    kind = KIND_OF.get(kind, kind)
    px = im.load()
    W, H = im.size
    sh, li = SHADOW[kind], LIGHT[kind]
    mot = MOTTLE.get(kind, 1.0)
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            L = _lum((r, g, b))
            col = (r, g, b)
            s = max(0.0, min(1.0, (0.42 - L) / 0.42))
            h = max(0.0, min(1.0, (L - 0.60) / 0.40))
            if s > 0.0:
                col = P._mix(col, sh, 0.58 * s)
            if h > 0.0:
                col = P._mix(col, li, 0.42 * h)
            if 0.20 < L < 0.66 and (x * 3 + y * 5) % 7 == 0:           # the mottle: a darker speck on the mid-tones (a skin, not a plastic)
                col = P._mix(col, sh, 0.42 * mot)
            elif 0.40 < L < 0.80 and (x * 5 + y * 3) % 13 == 0:        # ...and a lighter one, so it is not just dark spots
                col = P._mix(col, li, 0.30 * mot)
            px[x, y] = tuple(int(v) for v in col) + (a,)


FEET = {'standard': 18}                             # drawn px above the floor row within which a kind's edges get no light from UNDER them (its bare feet: dashes of it under every toe)


def rim(im, kind, under=True):
    """The cold light along its edge and the wet points on it. under=False: only the edges that face the side and
    up, and none on a thin part (a thing lying on a floor has no light under it: the line ran along its belly in dashes, and lay over its toes)."""
    kind = KIND_OF.get(kind, kind)
    px = im.load()
    W, H = im.size
    src = im.copy().load()

    def opaque(x, y):
        return 0 <= x < W and 0 <= y < H and src[x, y][3] > 0

    def is_edge(x, y):
        return opaque(x, y) and not (opaque(x + 1, y) and opaque(x - 1, y) and opaque(x, y + 1) and opaque(x, y - 1))
    rc = RIM[kind]
    for y in range(H):
        for x in range(W):
            if not opaque(x, y) or is_edge(x, y):
                continue
            # an inner pixel that touches the lower-right edge: the rim light
            if ((is_edge(x + 1, y) or is_edge(x, y + 1)) if under and y < H - FEET.get(kind, 0) else (is_edge(x + 1, y) and not opaque(x + 2, y - 1) and opaque(x - 5, y))) and _lum(src[x, y][:3]) > 0.22 and not (is_edge(x - 1, y) or is_edge(x, y - 1)):
                px[x, y] = tuple(int(v) for v in P._mix(src[x, y][:3], rc, 0.52)) + (255,)
    # a hot wet SPECULAR on the upper-left of each big mass: the brightest-lit pixel of each coarse cell whose neighbours above and to the left are in shadow
    cell = 9
    for cy in range(0, H, cell):
        for cx in range(0, W, cell):
            best, bp = 0.0, None
            for y in range(cy, min(H, cy + cell)):
                for x in range(cx, min(W, cx + cell)):
                    if src[x, y][3] and _lum(src[x, y][:3]) > best and not is_edge(x, y):
                        best, bp = _lum(src[x, y][:3]), (x, y)
            if bp and best > 0.70:
                x, y = bp
                px[x, y] = (255, 255, 250, 255)
                if opaque(x + 1, y) and _lum(src[x + 1, y][:3]) > 0.7:
                    px[x + 1, y] = tuple(int(v) for v in P._mix(src[x + 1, y][:3], (255, 255, 250), 0.6)) + (255,)

"""THE THROWING HAND, WHOLE (owner, round 90, of Alex letting go of a bottle: "hands look weird, clipped"). The service drew the open hand of a throw as splayed bits, each finger a pixel or two: Joe's, Vivianne's and
Alex's. Each is taken off at the wrist and closed into the plain hand they have everywhere else; Alex's head in the follow-through, which came back with one eye, is his own from the frame before."""
import numpy as np
from PIL import Image

CELL = 108
HAND = ('hhhm.', 'hhhhm', 'hhmmm', '.mddd')                                  # true pixels, laid at 1.75 like the strips
TONES = {'joe': ((240, 216, 190), (212, 176, 148), (176, 140, 114)), 'vivianne': ((243, 201, 166), (220, 160, 124), (196, 136, 104)), 'alex': ((140, 90, 68), (108, 66, 50), (76, 44, 34))}
# {who: {frame of arm_throw.png: (the box the broken hand is in, where the new one's top left goes)}}
THROW = {'joe': {2: ((88, 44, 104, 60), (88, 48)), 3: ((77, 53, 94, 68), (77, 57))},
         'vivianne': {1: ((93, 60, 108, 79), (93, 65)), 2: ((91, 55, 108, 75), (91, 61))},
         'alex': {2: ((94, 52, 108, 70), (93, 56)), 3: ((84, 52, 108, 70), (84, 56))}}
HEADS = {'alex': {3: (2, (60, 24, 88, 52), -4)}}                            # frame: (the frame it is taken from, its box there, how far across)


def whole(strip, who, name):
    if name != 'arm_throw.png' or who not in THROW: return strip
    a = np.array(strip.convert('RGBA')); h, m, d = TONES[who]
    for i, (box, at) in THROW[who].items():
        if (i + 1) * CELL > a.shape[1]: continue
        f = a[:, i * CELL:(i + 1) * CELL]; x0, y0, x1, y1 = box; c = f[y0:y1, x0:x1]
        warm = (c[..., 3] > 0) & (c[..., 0].astype(int) > c[..., 1] + 14) & (c[..., 0].astype(int) > c[..., 2] + 20) if who != 'joe' else (c[..., 3] > 0) & (c[..., 2] > 95)
        warm |= (c[..., 3] > 0) & (np.abs(c[..., 0].astype(int) - c[..., 2]) < 8) & (c[..., 0] > 150)         # (a fleck of cuff left between the fingers)
        c[warm] = 0
        for y in range(7):
            for x in range(9):
                k = HAND[int(y / 1.75)][int(x / 1.75)]
                if k != '.': f[at[1] + y, min(CELL - 1, at[0] + x)] = (*{'h': h, 'm': m, 'd': d}[k], 255)
    for i, (src, (x0, y0, x1, y1), dx) in HEADS.get(who, {}).items():
        if (i + 1) * CELL > a.shape[1]: continue
        a[y0:y1, i * CELL + x0 + dx:i * CELL + x1 + dx] = a[y0:y1, src * CELL + x0:src * CELL + x1].copy()
    return Image.fromarray(a)

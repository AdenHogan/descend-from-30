"""JOE'S STRAY TUFT (owner, 2027-01-02: "make the adjustments so none of the assets, avatars and profiles look deformed"). The drawing that was agreed, and so every clip made from it, has one true pixel of hair
standing straight out of the back of the head: in the game a spike, a pixel or two high. It comes off at the very end, in the finished 108 px cells, so the service's answers and every check on them stay as they were."""
import numpy as np
from PIL import Image

CELL = 108
HAIR = ((186, 140, 78), (136, 98, 52), (226, 184, 112))
HIGH = 27                # the head: this far down from the top of the figure


def spikes(a):
    """[(y0, y1, x)] in one cell: an edge column of hair one true pixel high (two of the cell's at most), with nothing over it, under it or beyond it."""
    on = a[:, :, 3] > 0
    if not on.any(): return []
    top = int(np.nonzero(on.any(1))[0][0]); out = []
    hair = on & np.any([(np.abs(a[:, :, :3].astype(int) - h).sum(-1) <= 24) for h in HAIR], axis=0)
    for y in range(top + 5, min(top + HIGH, CELL - 2)):
        xs = np.nonzero(on[y])[0]
        for x, step in ((int(xs[0]), -1), (int(xs[-1]), 1)) if len(xs) else ():
            if hair[y, x] and not on[y - 1, x]:
                h = 1
                while h < 4 and y + h < CELL and hair[y + h, x]: h += 1
                if h <= 2 and not on[y + h, x] and not on[y - 1:y + h + 1, x + step].any(): out.append((y, y + h, x))
    return out


def tidy(strip):
    a = np.array(strip.convert('RGBA'))
    if a.shape[0] != CELL or a.shape[1] % CELL: return strip
    for i in range(0, a.shape[1], CELL):
        c = a[:, i:i + CELL]
        for _ in range(3):                   # (a spike may be a pixel or two long)
            for y0, y1, x in spikes(c): c[y0:y1, x] = 0
    return Image.fromarray(a)

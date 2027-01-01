"""WHAT THE SERVICE SMUDGED, PUT BACK (round 85): Amina and Alex as they were drawn, where an answer drew over them. Made on its true-pixel frames before they are laid in their cells.
  Alex's head    his own drawing for that view (alex_look.py) laid back over every frame in which the head is plainly that one: now and then an answer closed one of his eyes or broke it up. A frame where the head is turned,
                 tilted or has a hand at it is left as it came.
  the boots      a sole that came back pure black is the boots' own dark.
  Amina's jacket running, the inside of the open jacket came back pure black: it is the jacket's own dark."""
from functools import lru_cache

import numpy as np
from PIL import Image

LINING = (74, 24, 36)
HEAD_ROWS = 12                                                               # of Alex's, down to where the jaw meets the neck
ALWAYS = {'walk_se': 70, 'search_ne_n': 50, 'swing_stab_n': 40}                                   # takes in which the head never turns: put back however badly it came
OFF = 16                                                                     # how many of its ~120 pixels may differ and it is still that head


@lru_cache(None)
def _head(direction):
    import cast_order as O
    a = np.asarray(O.still('alex', direction)).astype(int); y, x = np.nonzero(a[:, :, 3]); t = y.min()
    h = a[t:t + HEAD_ROWS]; xs = np.nonzero(h[:, :, 3].any(0))[0]
    return h[:, xs.min():xs.max() + 1]


def head(f, direction, off=OFF):
    """(the frame, how many pixels were put right) or (the frame, None) when the head in it is not that one."""
    a = np.array(f).astype(int); h = _head(direction); on = h[:, :, 3] > 0; best = None
    ys, xs = np.nonzero(a[:, :, 3] >= 128)
    if not len(ys): return f, None
    for y in range(max(0, ys.min() - 1), min(ys.min() + 4, a.shape[0] - HEAD_ROWS)):
        for x in range(max(0, xs.min() - 2), min(xs.max(), a.shape[1] - h.shape[1])):
            w = a[y:y + HEAD_ROWS, x:x + h.shape[1]]; d = (np.abs(w[:, :, :3] - h[:, :, :3]).sum(2) > 40) | (w[:, :, 3] < 128); n = int((d & on).sum())
            if best is None or n < best[0]: best = (n, y, x)
    if best is None or best[0] > off or best[0] == 0: return f, best[0] if best and best[0] == 0 else None
    n, y, x = best; a[y:y + HEAD_ROWS, x:x + h.shape[1]][on] = h[on]
    return Image.fromarray(a.astype('uint8')), n


BOOT = {'amina': (28, 20, 18), 'alex': (60, 42, 32)}                          # the darkest of their boots, where a sole came back pure black
LEATHER = {'amina': ((90, 58, 44), (60, 38, 30)), 'alex': ((174, 118, 63), (130, 85, 45), (207, 150, 88))}


def boots(f, who):
    a = np.array(f); c = a[:, :, :3].astype(int); on = a[:, :, 3] >= 128; black = on & (c.max(2) < 20)
    if not black.any(): return f
    near = np.zeros_like(on)
    for t in LEATHER[who]: near |= on & (np.abs(c - t).sum(2) < 20)
    for _ in range(6):                                                       # the black that runs on from the leather, however thick the sole
        g = near.copy(); g[1:] |= near[:-1]; g[:-1] |= near[1:]; g[:, 1:] |= near[:, :-1]; g[:, :-1] |= near[:, 1:]
        near |= g & black
    a[near & black, :3] = BOOT[who]
    return Image.fromarray(a)


def necked(f, direction):
    """The head back down on its shoulders, where an answer let the neck grow: as tall as the still is, no taller."""
    import cast_order as O
    tall = lambda im: im.getbbox()[3] - im.getbbox()[1]
    n = tall(f) - tall(O.still('alex', direction))
    if n < 1: return f
    top = f.getbbox()[1]; up = f.crop((0, 0, f.width, top + HEAD_ROWS + 1)); out = f.copy()
    out.paste((0, 0, 0, 0), (0, 0, f.width, top + HEAD_ROWS + 1 + n)); body = f.crop((0, top + HEAD_ROWS + 1 + n, f.width, f.height))
    out.paste(body, (0, top + HEAD_ROWS + 1 + n)); out.paste(up, (0, n), up)
    return out


def mended(f, who, direction, take):
    if who not in BOOT: return f
    f = boots(f, who)
    if take == 'search_ne_n': f = necked(f, direction)
    if who == 'alex': return head(f, direction, ALWAYS.get(take, OFF))[0]
    a = np.array(f); k = (np.abs(a[:, :, :3].astype(int) - (135, 146, 147)).sum(2) < 12) & (a[:, :, 3] >= 128)      # (a grey glint on her hair: her hair's own light)
    if k.any(): a[k, :3] = (87, 80, 105); f = Image.fromarray(a)
    if 'run' in take:
        a = np.array(f); k = (a[:, :, 3] >= 128) & (a[:, :, :3].max(2) < 8); k[:np.nonzero(a[:, :, 3])[0].min() + 14] = False; a[k, :3] = LINING
        return Image.fromarray(a)
    return f

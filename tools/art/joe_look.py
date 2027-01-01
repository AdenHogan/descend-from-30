"""JOE'S CLOTHES, CLEAN (owner, round 90: "Joe's torso and jacket are beginning to look a bit noisy, there's a lot of colour especially around the chest sort of blurring and not registering. It's not as clean looking as
the clothing for our other characters"). One colour a garment, like theirs: the jacket is olive to its hem (it changed to a brown, nearly the shirt's own, across the bottom third), the shirt is one clear rust, and the buttons,
pocket ticks and loose stripes between them are gone. Nothing moves: only the colours of pixels he already has."""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

OLIVE, SHADE, DEEP, BAND = (118, 104, 58), (88, 76, 42), (60, 50, 28), (92, 64, 40)
SHIRT, SHIRT_DARK = (136, 88, 56), (100, 62, 40)
SIDE = (104, 91, 50)                              # the jacket's own shaded side, so the far sleeve can be SHADE and still be told from it
HAIR_DARK = (136, 98, 52)
RUST, RUST_DARK = (178, 92, 54), (134, 64, 42)
SMALL = 9                                         # px in the strips' own 1.75 scale: a jacket patch no bigger than this is a speck
STRIPE = 60                                       # …and a light stripe this big, no wider than 4, with the shaded side all round it, is a crease that reads as noise
REACH = 5                                         # px: dark shirt further than this from the shirt's own light is jacket (the service ran the two browns together)


HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.join(HERE, 'joe_raw')                 # his strips BEFORE this pass: what the neighbours, the pose reader and the answers' own checks are measured on
SHOWN = os.path.join(HERE, '..', '..', 'assets', 'players', 'joe_v2')


def pair(name, im):
    """The two files a strip of his is: as it was drawn, and as the game shows it."""
    if name.startswith('wear') or 'preview' in name or not name.startswith(('clip_', 'arm_', 'walk_', 'run_', 'idle.')): return [(os.path.join(SHOWN, name), im)]
    return [(os.path.join(RAW, name), im), (os.path.join(SHOWN, name), clean(im))]


def _same(p, im): return os.path.exists(p) and Image.open(p).size == im.size and Image.open(p).convert('RGBA').tobytes() == im.convert('RGBA').tobytes()


def same(name, im): return all(_same(p, o) for p, o in pair(name, im))


def save(name, im):
    for p, o in pair(name, im):
        if not _same(p, o): o.save(p)


def clean(strip, cell=108, small=SMALL):
    a = np.array(strip.convert('RGBA'))
    for i in range(max(1, a.shape[1] // cell)):
        f = a[:, i * cell:(i + 1) * cell]; on = f[..., 3] > 0
        is_ = lambda c: on & (f[..., :3] == c).all(-1)
        band = is_(BAND); lit = is_(SHIRT)
        if lit.any(): band = band | (is_(SHIRT_DARK) & ~ndimage.binary_dilation(lit, np.ones((5, 2 * REACH + 1))))
        if band.any():
            for x in np.where(band.any(0))[0]:                 # the band takes the tone the jacket has above it
                last = OLIVE
                for y in range(f.shape[0]):
                    if band[y, x]: f[y, x, :3] = last
                    elif on[y, x] and tuple(f[y, x, :3]) in (OLIVE, SHADE): last = tuple(int(v) for v in f[y, x, :3])
        shirt = is_(SHIRT) | is_(SHIRT_DARK)
        if shirt.any():
            coat = is_(OLIVE) | is_(SHADE) | is_(DEEP)
            lab, n = ndimage.label(is_((172, 124, 86)) | is_((176, 140, 114)))
            for k in range(1, n + 1):                          # a button: a speck of another colour with the shirt all round it
                m = lab == k; ring = ndimage.binary_dilation(m) & ~m
                if m.sum() <= 9 and (shirt | coat)[ring].mean() > .7: f[m, :3] = SHIRT if shirt[ring].sum() >= coat[ring].sum() else OLIVE
        for tone in (SHADE, OLIVE, DEEP):
            lab, n = ndimage.label(is_(tone))
            for k in range(1, n + 1):
                m = lab == k
                wide = m.any(0).sum()
                if m.sum() > (STRIPE if tone == OLIVE and wide <= 4 else small): continue
                ring = ndimage.binary_dilation(m) & ~m & on
                votes = {c: int((f[ring][:, :3] == c).all(-1).sum()) for c in (OLIVE, SHADE, DEEP)}
                best = max(votes, key=votes.get)
                if ring.any() and votes[best] >= .6 * ring.sum() and best != tone: f[m, :3] = best
        for tone in (SHIRT, SHIRT_DARK):                       # shirt where there is no shirt: a speck on the coat is coat; a speck by the face is hair, or nothing at all when it sticks out of it
            lab, n = ndimage.label(is_(SHIRT) | is_(SHIRT_DARK))
            for k in range(1, n + 1):
                m = lab == k; ring = ndimage.binary_dilation(m) & ~m; coat = is_(OLIVE) | is_(SHADE) | is_(DEEP)
                if m.sum() > 24: continue
                if coat[ring].mean() >= .6: f[m, :3] = OLIVE
                elif not coat[ring].any(): f[m] = (*HAIR_DARK, 255) if on[ring].mean() > .6 else 0
        on = f[..., 3] > 0
        # THE SHADE (owner: "the left arm shading is too dark compared to the shading on the other characters"): theirs drops a quarter, his dropped a half. Broad dark parts go up one step; the thin edges stay.
        for was, now in ((SHADE, SIDE), (DEEP, SHADE)):
            m = is_(was); core = ndimage.binary_opening(m, np.ones((4, 4)))
            f[m & ndimage.binary_dilation(core, iterations=2), :3] = now
        for was, now in ((SHIRT, RUST), (SHIRT_DARK, RUST_DARK)): f[is_(was), :3] = now
    return Image.fromarray(a)


if __name__ == '__main__':                                                  # the idle has no assembler of its own (joe_sheet.py drew it once)
    im = Image.open(os.path.join(RAW, 'idle.png')).convert('RGBA')
    if '--check' not in sys.argv: save('idle.png', im)
    ok = same('idle.png', im); print('joe as he is shown:', 'up to date' if ok else 'STALE - run python3 tools/art/joe_look.py'); sys.exit(0 if ok else 1)

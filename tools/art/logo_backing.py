#!/usr/bin/env python3
"""THE OPENING TITLE'S BLACK GROUND (owner 2027-01-01: "I don't want the edges of the letters to just have a black border, but a clear black background behind all the letters, with the stylised looking
sides").  One solid black sweep of ink behind DESCEND and FROM, its edge rough like a dry brush, its ends bristled, a few thin runs under it.  It stops UNDER the hand's first finger and the palm:
NOTHING is added round the handprint (the owner of the first try, which was made of round blots and went all round the 30: "too circly and you've added more black to the handprint background which ruins
and overwhelms the look. It was perfect before").  Written at half the logo layers' canvas with a margin round it, the same middle; scripts/opening_exterior.gd lays it under the hand.
It lives in assets/title, not assets/logo (logo.py refuses a file it did not write).      python3 tools/art/logo_backing.py [--check]"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
SRC = os.path.join(ROOT, 'assets', 'logo', 'logo_layer_text_dark.png')
HAND = os.path.join(ROOT, 'assets', 'logo', 'logo_layer_hand_dark.png')
OUT = os.path.join(ROOT, 'assets', 'title', 'logo_backing.png')
SEED = 30
MARGIN = 200         # canvas px of room on every side, so the ink is never cut off
AIR = 34             # the black round the words
WORDS_END = 1480     # canvas x: DESCEND and FROM are left of it, the 30 right of it
TUCK = 1740          # canvas x where the black ends: behind the first finger and the palm


def _noise(n, scale, rng):
    k = n // scale + 4
    z = np.interp(np.arange(n) / scale, np.arange(k), rng.standard_normal(k))
    return ndi.gaussian_filter1d(z, scale * 0.25)


def _words():
    a = np.asarray(Image.open(SRC).convert('RGBA'))[..., 3] > 100
    w = a.copy()
    w[:, WORDS_END:] = False
    return a, w


def backing():
    a, w = _words()
    H, W = a.shape
    rows = np.nonzero(w.any(1))[0]
    gap = rows[np.argmax(np.diff(rows))], rows[np.argmax(np.diff(rows)) + 1]          # DESCEND's foot, FROM's head
    rng = np.random.default_rng(SEED)
    x = np.arange(W + 2 * MARGIN) - MARGIN
    y = np.arange(H + 2 * MARGIN) - MARGIN
    out = np.zeros((len(y), len(x)), bool)
    for top, foot in ((rows[0], gap[0]), (gap[1], rows[-1])):
        cols = np.nonzero(w[top:foot + 1].any(0))[0]
        rough = lambda n: 9 * _noise(n, 210, rng) + 4 * _noise(n, 46, rng) + 2.2 * _noise(n, 9, rng)
        t = top - AIR + rough(len(x))
        f = foot + AIR + rough(len(x))
        # the left end: bristles, each row of them as long as it happened to be
        bristle = 20 * _noise(len(y), 60, rng) + 15 * _noise(len(y), 13, rng) + 6 * _noise(len(y), 5, rng)
        l = cols[0] - AIR - 14 + np.clip(bristle, -52, 12)
        m = (y[:, None] >= t[None, :]) & (y[:, None] <= f[None, :]) & (x[None, :] >= l[:, None]) & (x[None, :] <= TUCK)
        out |= m
    out[:, (x >= 1000)] |= ((y >= gap[0] - 40) & (y <= gap[1] + 40))[:, None] & (x[x >= 1000] <= TUCK)[None, :]
    # thin runs: from under FROM, straight down, each tapering to its own end
    foot = rows[-1] + AIR
    left = np.nonzero(w[gap[1]:].any(0))[0][0]
    for at, long, fat in ((left + 70, 62, 9), (left + 214, 128, 11), (left + 246, 40, 6), (left + 520, 84, 9)):
        for i in range(-60, long):
            k = max(i, 0) / long
            r = fat * (1.0 - 0.72 * k) + (9.0 * np.exp(-max(i, 0) / 9.0))
            out[foot + i + MARGIN, int(at + MARGIN - r):int(at + MARGIN + r) + 1] = True
    # nothing may show round the hand: right of the words the black is kept to where the hand's own picture, or the gap between it and the words, is
    hand = np.pad(np.asarray(Image.open(HAND).convert('RGBA'))[..., 3] > 200, MARGIN)
    for r in range(out.shape[0]):
        h = np.nonzero(hand[r, MARGIN + WORDS_END:MARGIN + TUCK])[0]
        out[r, MARGIN + WORDS_END + (h[-1] + 1 if len(h) else 0):] = False
    out = ndi.binary_fill_holes(out | hand) & (out | ~hand) & (np.arange(out.shape[1]) < MARGIN + TUCK)[None, :]          # no speck of sky between the two words, or between the thumb and the 3
    al = ndi.gaussian_filter(out.astype(np.float32), 1.6)
    al = np.clip((al - 0.5) * 2.2 + 0.5, 0, 1)
    arr = np.zeros(out.shape + (4,), np.uint8)
    arr[..., 3] = (al * 255 + 0.5).astype(np.uint8)
    return Image.fromarray(arr, 'RGBA').resize((arr.shape[1] // 2, arr.shape[0] // 2), Image.LANCZOS)


def main():
    im = backing()
    if '--check' not in sys.argv:
        os.makedirs(os.path.dirname(OUT), exist_ok=True)
        im.save(OUT, optimize=True)
        print('wrote', os.path.relpath(OUT, ROOT), im.size)
        return 0
    bad = []
    have = Image.open(OUT).convert('RGBA') if os.path.exists(OUT) else None
    if have is None or have.size != im.size or np.abs(np.asarray(have).astype(int) - np.asarray(im).astype(int)).max() > 2:
        bad.append('assets/title/logo_backing.png is not what this script draws: run it again')
    else:
        al = np.asarray(have)[..., 3]
        text = np.pad(_words()[1], MARGIN)[::2, ::2]
        if al[text].min() < 250:
            bad.append('a letter of DESCEND FROM stands off the black')
        if max(al[0].max(), al[-1].max(), al[:, 0].max(), al[:, -1].max()) > 8:
            bad.append('the black is cut off by the edge of the picture')
        if al[:, (MARGIN + TUCK) // 2 + 2:].max() > 8:
            bad.append('the black goes round the hand')
    print('LOGO BACKING: ' + ('; '.join(bad) if bad else 'solid black under DESCEND FROM, whole, none round the hand, and as drawn'))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())

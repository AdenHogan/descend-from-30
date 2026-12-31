#!/usr/bin/env python3
"""THE BACKPACK IN THE CORNER, OPENING (owner, 2026-12-31: "when player opens the bag, I'd like the bag icon itself to open up too"): one sprite sheet, drawn on from the rucksack of scripts/pack_art.gd.

    python3 tools/art/backpack_open.py            write assets/ui/backpack_open.png
    python3 tools/art/backpack_open.py --check    the sheet on disk is what this draws (in the gate)

A cell is 16 x 26 of the bag's pixels: the bag stands in the lower 20, the lid swings up through the other 6. Columns: shut, buckles sprung, lid off the bag, lid going over, lid up, things risen, open.
Rows: a pack with nothing in it, a pack with something. scripts/hud_pack_button.gd plays it forwards to open and backwards to shut."""
import os, re, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'ui', 'backpack_open.png')
W, H, UP, N = 16, 26, 6, 7
src = open(os.path.join(ROOT, 'scripts', 'pack_art.gd'), encoding='utf-8').read()
PAL = {k: (int(r), int(g), int(b)) for k, r, g, b in re.findall(r'"(\w)": Color8\((\d+), (\d+), (\d+)\)', src)}
ROWS = re.findall(r'^\t"([.\w]{16})",?$', src, re.M)
assert len(ROWS) == 20
PAL.update({'k': (20, 17, 15), 'K': (34, 29, 24), 'n': (74, 62, 46), 'N': (56, 46, 35), 'm': (98, 83, 60), 'w': (236, 236, 228), 'W': (176, 184, 192), 'r': (196, 44, 46), 'R': (128, 26, 34),
            'y': (240, 146, 44), 'Y': (186, 96, 28), 'q': (92, 100, 112), 'Q': (56, 62, 74), 'e': (238, 214, 140)})

POCKET = {y + UP: ROWS[y] for y in range(12, 20)}
# the front of the bag, that the lid had covered: the lower halves of the straps, their buckles open, and the near lip of the mouth
FRONT = {11: '.oghhhhhhhhhhgo.', 12: '..olgtTgggtTGo..', 13: '..olgtTgggtTGo..', 14: '..olgbbgggbbGo..', 15: '..olgsbgggsbGo..', 16: '..olggggggGGGo..', 17: '..oGGGGGGGGGGo..'}
MOUTH = {7: '..oGGPPPPPPGGo..', 8: '.oGkkkkkkkkkkGo.', 9: '.olkkkkkkkkkkGo.', 10: '.ohlKkkkkkkKlgo.'}        # it gapes: wider than the bag is
LID_UP = {2: '....oooooooo....', 3: '...ollllllllo...', 4: '..olnnnnnnnNGo..', 5: '..olnmmmmmNNGo..', 6: '..oGNNNNNNNNGo..'}
LID_OVER = {4: '...bb......bb...', 5: '...tTooooootT...', 6: '..oltTggggtTGo..', 7: '..oGGGGGGGGGGo..'}
THINGS = [                                        # a bandage, a bottle of pills, a torch: x, the row its top stands at when it has risen, its rows
    (3, 5, ['.ww.', 'wKww', 'wwrW', 'wrrr', 'wwrW', 'wwwW']),
    (7, 3, ['www', 'wwW', 'yyY', 'yyY', 'wrW', 'wwW', 'yyY', 'yyY']),
    (10, 4, ['eee', 'qqQ', 'qqQ', '.qQ', '.qQ', '.qQ', '.qQ'])]


def lay(o, rows, dy=0):
    for y, r in rows.items():
        for x, k in enumerate(r):
            if k != '.' and 0 <= y + dy < H:
                o[y + dy][x] = k


def frame(i, full):
    o = [['.'] * W for _ in range(H)]
    closed = {y + UP: r for y, r in enumerate(ROWS)}
    if i == 0:
        lay(o, closed)
    elif i == 1:                                  # the buckles spring: the brass jumps off the straps
        lay(o, closed)
        lay(o, {16: '....gg....gg....', 17: '..ooooooooooo...'})
        lay(o, {15: '...b.tT...tTb...', 14: '...b........b...'})
    else:
        if i > 2:
            lay(o, MOUTH)
        lay(o, POCKET)
        if i == 2:                                # the lid comes off the front of it, still facing us
            lay(o, FRONT)
            lay(o, {y + UP: r for y, r in enumerate(ROWS) if y < 9}, -2)
            lay(o, {13: '..oPPtTPPPtTPo..', 14: '...obbooobboo...', 15: '..oKKKKKKKKKKo..'})
        elif i == 3:                              # on its edge, going over
            lay(o, LID_OVER)
            lay(o, FRONT)
        else:                                     # over: its lining to us, the straps hanging off the far side
            lay(o, LID_UP, 1 if i == 4 else 0)
            lay(o, MOUTH)
            if full:
                sink = {4: 4, 5: -1, 6: 0}[i]
                for x, y, rows in THINGS:
                    for j in range(11 - y - sink):         # (down into the bag, however high it has jumped)
                        lay(o, {y + j + sink: '.' * x + rows[min(j, len(rows) - 1)]})
                lay(o, {10: '.oh..........go.'})
            lay(o, FRONT)
            lay(o, POCKET)
    a = np.zeros((H, W, 4), 'uint8')
    for y in range(H):
        for x in range(W):
            if o[y][x] != '.':
                a[y, x] = (*PAL[o[y][x]], 255)
    return a


def main():
    a = np.concatenate([np.concatenate([frame(i, f) for i in range(N)], 1) for f in (False, True)], 0)
    if '--check' in sys.argv:
        ok = os.path.exists(OUT) and np.array_equal(np.array(Image.open(OUT).convert('RGBA')), a)
        print('backpack_open: %s' % ('OK' if ok else 'stale: run python3 tools/art/backpack_open.py'))
        return 0 if ok else 1
    Image.fromarray(a).save(OUT)
    return 0


if __name__ == '__main__':
    sys.exit(main())

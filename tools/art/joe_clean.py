#!/usr/bin/env python3
"""JOE, THE OWNER'S OWN EDIT CLEANED UP (owner 2026-12-03: "I've given it an adjustment myself. It needs cleaning up in a very meticulous way, going pixel by pixel... make it picture perfect and clear up any errant pixels, or bits
that are inconsistent"). `joe_owner_edit.json` is his edited image read back as an exact 18 x 46 grid with its 20-colour palette; `CLEANUP` is the complete list of what was changed from it, each with the reason, so every
change can be audited or reverted. Nothing else of his is touched.

    python3 tools/art/joe_clean.py OUT.png [SCALE]      ->  his version (left) and the cleaned version (right)"""
import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = json.load(open(os.path.join(HERE, 'joe_owner_edit.json')))
PAL = {k: tuple(v) for k, v in SRC['pal'].items()}
PAL['.'] = None
ROWS = list(SRC['rows'])

# (row, col, new letter, why)
CLEANUP = [
    (31, 14, '.', "a coat-fold pixel hanging off the end of the belt (the thin brown sliver right of the hem)"),
    (45, 14, '.', "the right boot's bottom row was 4 wide against 3 above it: one pixel sticking out backwards"),
    (33, 11, 'q', "the inner crotch edge of the right thigh takes the darkest jeans tone, as the left thigh's does at (33, 7)"),
    (34, 5, 'f', "left thigh, row 34: 'fdd' like every row of the leg below, not a block of the dark tone ..."),
    (34, 6, 'd', "... (the dark top of the thigh is the crotch shade at row 33, not a second row)"),
    (34, 7, 'd', "... "),
    (34, 13, 'd', "right thigh row 34 was carrying the highlight a row above the left thigh's: it is 'fdd' here, the highlight is on row 35 for BOTH legs"),
    (35, 11, 'f', "right thigh row 35 'fdt' (highlight at the outer edge) to match the left thigh's 'fdt' on the same row"),
    (35, 12, 'd', "..."),
    (35, 13, 't', "..."),
    (22, 3, 'g', "three hem-brown pixels (a different red-brown) inside the olive far sleeve read as a bruise: the sleeve is one colour down its length"),
    (23, 3, 'g', "..."),
    (24, 3, 'g', "..."),
]


# THE CROTCH (owner 2026-12-03: "the crotch area still looks a little wonky... the pixels don't feel as clean or blocky... a little more rounded... small incremental adjustments so the image matches cleanly head to toe"):
# his hips were a one-row bridge with a flat-topped three-pixel notch under it, and a hip that stepped in on the left only. A clean BLOCKY crotch steps: the pelvis is two full rows (cols 4-13), a single dark seam pixel at the centre of the second,
# the legs part at a ONE-pixel gap (row 34, with the dark inner edges), then the full three-pixel gap from row 35 on. His leg columns (5-7 and 11-13) and widths are untouched.
CROTCH = {
    32: "....fffffffddd....",
    33: "....ffffqqqddd....",                     # the UPPER shade is a three-pixel bar (cols 8-10) over the gap, not a single pixel
    34: ".....fddd.qfdd....",                     # the lower-left dark pixel (it was at col 8, beside the gap) moves LEFT into the thigh (see CROTCH_LOWER_LEFT)
}
CROTCH_LOWER_LEFT = 5        # the owner: "two to three pixels to the left" of col 8: col 6 (two: an isolated dark speck inside the thigh) or col 5 (three: it sits on the leg's own dark outer column, so it reads as that edge darkening toward the hip). Three is the default; `refined(6)` gives two.

# THE HEM OVER THE BELT (owner 2026-12-03: "I would like the hem of the jacket to go over the belt a bit. It looks tucked in with how on the belt it is"): the two front panels' brown hem runs one row further down,
# over the belt's ends, with its dark underside on the belt's row; the belt shows only between the panels (cols 6-9, where the shirt is), the buckle in the middle.
HEM_OVER_BELT = {
    30: "....jjehhejjjj....",
    31: "....ggossogggg....",
}


def refined(lower_left=None):
    g = cleaned()
    for r, v in list(CROTCH.items()) + list(HEM_OVER_BELT.items()):
        assert len(v) == len(g[r]), (r, len(v), len(g[r]))
        g[r] = v
    c = CROTCH_LOWER_LEFT if lower_left is None else lower_left
    row = list(g[34])
    row[c] = 'q'
    g[34] = ''.join(row)
    return g


def cleaned():
    g = [list(r) for r in ROWS]
    for r, c, ch, _ in CLEANUP:
        g[r][c] = ch
    return [''.join(r) for r in g]


def render(rows, scale=16, bg=(122, 122, 122)):
    h, w = len(rows), len(rows[0])
    im = Image.new('RGB', (w * scale, h * scale), bg)
    px = im.load()
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            c = PAL.get(ch)
            if c is None:
                continue
            for dy in range(scale):
                for dx in range(scale):
                    px[x * scale + dx, y * scale + dy] = c
    return im


if __name__ == '__main__':
    scale = int(sys.argv[2]) if len(sys.argv) > 2 else 16
    a, b, c = render(ROWS, scale), render(cleaned(), scale), render(refined(), scale)
    sheet = Image.new('RGB', (a.width * 3 + 80, a.height), (122, 122, 122))
    sheet.paste(a, (0, 0))
    sheet.paste(b, (a.width + 40, 0))
    sheet.paste(c, (a.width * 2 + 80, 0))
    sheet.save(sys.argv[1])
    print("\n".join("%2d %s" % (i, s) for i, s in enumerate(refined())))

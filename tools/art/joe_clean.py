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

# PALETTES. `reference` is the owner's edit exactly (the reference's mustard coat, a grey undershirt). `portrait` is Joe's real colours from his AI temp portrait (assets/Health_Bar/blond_man - 1 - Healthy.png): an olive-brown
# jacket (sampled #685828, lights #988858, lining #382818) over a warm brown knit (#885838, shade #784828). ONLY the coat and the undershirt change; every pixel and every shading step is the same, the hair, skin, jeans,
# belt, buckle and boots are untouched (owner 2026-12-03: "It looks fantastic. Yes. Adjust the colours").
PORTRAIT_OVERRIDES = {
    'a': (118, 104, 58),     # the coat: olive (was the reference's mustard 190,149,93)
    'b': (88, 76, 42),       # its folds, lapels, seams, pocket, outer edge shade
    'g': (60, 50, 28),       # the deep tone: the far sleeve, the hem's underside, the shadow behind the hand
    'j': (92, 64, 40),       # the hem band: a warm brown (the lining's colour), distinct from the olive above and the deep tone below
    'h': (136, 88, 56),      # the undershirt: the knit's brown (was grey 156,162,170)
    'e': (100, 62, 40),      # its shade
    'r': (172, 124, 86),     # its rib / button highlights
}
PALETTES = {'reference': dict(PAL), 'portrait': {**PAL, **{k: v for k, v in PORTRAIT_OVERRIDES.items()}}}


def use_palette(name):
    """Switch the module's palette (`render` and the sheet writer read it)."""
    PAL.clear()
    PAL.update(PALETTES[name])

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
    32: "....fffffffdddd...",                   # one blue pixel added at the top right of the pelvis (col 14): the right hip steps in a pixel to the leg (col 13), the mirror of the left, not a straight edge up the leg
    33: ".....fffqqfddd....",                     # TWO dark pixels (cols 8-9) in a straight row, directly above the gap; the pelvis's lower-left pixel (col 4) is gone so the left hip steps down one pixel a row (diagonal), not in a two-row plateau
    34: ".....fdq..qfdd....",                     # the bottom-left dark pixel (col 7: one left of its old col 8) and the bottom-right (col 10), level with each other; the one-pixel gap is col 9; the mid-blue pixel that sat at col 8 (right of the left dark mark) is REMOVED (owner: it looked out of place), so the gap is cols 8-9 and the two dark marks above sit exactly over it
}
# (owner 2026-12-03: "bottom left should go one pixel to the left; the top should now be two, above and in between the bottom left and right dark blues. Don't make them angled: it makes the shading look like a dick." The
# marks are a level arch now - two over, one either side beneath - never a diagonal V.)

# BEHIND THE HAND (owner 2026-12-03: "behind the hand there is a grey space... a bite taken out of the jacket. Fill that in. There is still a clear boundary: the arm, hand and jacket are not connected, so shade accordingly"): the three
# empty cells in col 14 above and below the thumb take the hem's DARK underside tone, so the jacket runs on behind the hand, in the hand's shadow, and the skin against it keeps the boundary clear.
BEHIND_HAND = [(26, 14), (28, 14), (29, 14)]


# THE HEM OVER THE BELT (owner 2026-12-03: "I would like the hem of the jacket to go over the belt a bit. It looks tucked in with how on the belt it is"): the two front panels' brown hem runs one row further down,
# over the belt's ends, with its dark underside on the belt's row; the belt shows only between the panels (cols 6-9, where the shirt is), the buckle in the middle.
HEM_OVER_BELT = {
    30: "...jjjehhejjjjj...",                  # the hem FLARES one pixel past the hips on both sides (cols 3 and 14; the hips and belt are cols 4-13), so the jacket hangs OUTSIDE the jeans, not into them
    31: "...gggossoggggg...",
}
# (owner 2026-12-03: "have the bottom left and right hems of the jacket stick out a little. It still looks like the jacket is tucked into the jeans")


# THE COAT BESIDE THE LEFT ARM (owner 2026-12-03: "improve the colouring on that left arm for the original joe image, just so the dark shadow between the jacket and the arm aren't so apparent"). The arm is the far sleeve
# (blue 9 in tools/art/joe_rig.py, Joe's own left; cols 1-2 of this grid). Down the coat's edge beside it ran a one-pixel column of the sleeve's deep near-black, unbroken from the shoulder to the hem (col 3 here, rows 18-29;
# the pixels the rig calls COAT, not arm), so the lit olive jacket met a hard dark line with the sleeve beside it. It now takes the COAT's own colours: the fold shade `b` beside the sleeve (rows 18-25, so the jacket steps
# lit olive -> shade -> deep sleeve instead of olive -> deep), and the hem band's brown `j` beside the hem (rows 26-29, where the hem continues one column further, as it already does on row 30). 12 pixels; the sleeve itself is untouched.
COAT_BESIDE_SLEEVE = [(r, 3, 'b') for r in range(18, 26)] + [(r, 3, 'j') for r in range(26, 30)]


def refined():
    g = cleaned()
    for r, v in list(CROTCH.items()) + list(HEM_OVER_BELT.items()):
        assert len(v) == len(g[r]), (r, len(v), len(g[r]))
        g[r] = v
    for r, c in BEHIND_HAND:
        assert g[r][c] == '.', (r, c, g[r][c])
        g[r] = g[r][:c] + 'g' + g[r][c + 1:]
    for r, c, ch in COAT_BESIDE_SLEEVE:
        assert g[r][c] == 'g', (r, c, g[r][c])                  # it can only recolour the near-black it was written for
        g[r] = g[r][:c] + ch + g[r][c + 1:]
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

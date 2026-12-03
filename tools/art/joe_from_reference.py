#!/usr/bin/env python3
"""JOE, MADE FROM THE OWNER'S REFERENCE (owner 2026-12-03: "all we want to check is, can you take everything you know about Joe, including the AI temp UI picture, and swap the provided image with our version with correct pixel
shades too. The legs, arms, torso, face are effectively done, albeit the torso in the base is a little overweight: shave a few kilos off the belly and no need for boobs. As a test keep the same clothing colours, but make the legs blue
for jeans with correct pixel shading"). The reference is a 20 x 45 native-pixel grid of 13 colours (extracted from the image he sent); this EDITS that grid rather than redrawing it: Joe's hair and skin from his portrait, a slimmer
torso (the bust fold and the belly pouch lines out, two columns off the middle, tapering at the waist), jeans whose shading follows the reference's own leg logic (dark on the left, light on the right)."""
import json
import sys
from PIL import Image

REF = json.load(open(sys.argv[1] if len(sys.argv) > 1 else 'ref_grid.json'))
rows = list(REF['rows'])
PAL = {k: tuple(v) for k, v in REF['pal'].items()}
PAL['.'] = None
# Joe: dark-blond hair (his portrait: golden brown, swept, a lighter top), light warm skin
PAL.update({'n': (176, 140, 114), 'B': (70, 50, 40), 'Z': (214, 176, 80), 'K': (156, 162, 170), 'Q': (106, 112, 124), 'R': (196, 202, 208), 'H': (136, 98, 52), 'G': (186, 140, 78), 'Y': (226, 184, 112),
            'j': (240, 216, 190), 'm': (212, 176, 148),
            # jeans: dark on the left, mid, light on the right, the darkest at the waistband
            'W': (38, 54, 96), 'U': (56, 82, 134), 'V': (86, 120, 178), 'T': (118, 154, 208)})


def pad(s, n=20):
    return (s + '.' * n)[:n]


# ---- the head: short swept hair (the reference's long hair removed), the SAME face: white-ish stripe flanked by two black block eyes at the same place
HEAD = [
    "....HGGGGG..........",
    "...HGGGYYGGG.......",
    "...HGGYYYGGGG......",
    "...HGGjjGGGGYY......",
    "...HGGjjGGGGYY......",
    "...HlljjllGGYYY.....",
    "...HlljjllGGYY......",
    "...HmmjjjjGGYY......",
    "...HmmjjjjGGY.......",
    "....mmmjjjGG........",
    ".....mmmmmm.........",
    "......mmm...........",
    "......mmm...........",
]
# ---- the shoulders (rows 12-17): the reference's hair fell over them; Joe's does not
SHOULDERS = {
    12: ".....dfmmmfaaa......",
    13: "....ddfaaaaaaaaa....",
    14: "...ddfaaaaaaaaaaaa..",
    15: "...daaaaaaaaaaafaaa.",
}
body = list(rows)
for r, s in SHOULDERS.items():
    body[r] = pad(s)
for r in range(len(HEAD)):
    if r < 12:
        body[r] = pad(HEAD[r])
    else:
        body[r] = pad(SHOULDERS.get(r, HEAD[r]))
# ---- no bust fold, no belly pouch lines
body[20] = pad("..ddaaaaaaaaaaafaaaa")
body[21] = pad(".dddfaaaaaaaaaaafaaa")


def delete_run(row, ch, n):
    """Delete n cells from the middle of the longest run of `ch`: the same edges, a narrower middle."""
    best, i = (0, 0), 0
    while i < len(row):
        if row[i] == ch:
            j = i
            while j < len(row) and row[j] == ch:
                j += 1
            if j - i > best[0]:
                best = (j - i, i)
            i = j
        else:
            i += 1
    ln, st = best
    if ln <= n:
        return row
    mid = st + ln // 2
    return pad(row[:mid - n // 2] + row[mid - n // 2 + n:])


# the waist TAPERS: the chest keeps its width, the belly loses two columns, the hem a little flare back
TAPER = {16: 1, 17: 1, 18: 1, 19: 1, 20: 2, 21: 2, 22: 2, 23: 2, 24: 2, 25: 2, 26: 2, 27: 2}
for r, n in TAPER.items():
    body[r] = delete_run(body[r], 'a', n)
for r in (28, 29, 30):
    body[r] = delete_run(body[r], 'c', 1)
# ---- the legs: JEANS. The reference's shorts band (h) and legs (g dark left, k light right) become blue with the same logic
LEGMAP = {'h': 'W', 'g': 'U', 'k': 'V'}
for r in range(31, 43):
    body[r] = ''.join(LEGMAP.get(ch, ch) for ch in body[r])
# a highlight down the right of each thigh, and a darker turn-up at the ankle
for r in (34, 35, 36, 37):
    body[r] = body[r].replace('VV', 'VT') if 'VV' in body[r] else body[r]
body[42] = body[42].replace('U', 'W')
# ---- the hands: Joe's skin (the reference's near hand was white, its far hand a shade)
body = [''.join('j' if ch == 'j' and r >= 26 else ch for ch in row) for r, row in enumerate(body)]



def _build_coat_rows():
    """Rows 10-34 of the open coat, written as explicit pieces per row so the silhouette is under control. Facing left like the reference. Letters: a coat, f its fold / inner-edge shade, d deep shade / far sleeve, c the hem's brown,
    K / Q / R the pale grey undershirt (mid / shade / rib), m / n / j skin (shade / deep shade under the jaw / light), B belt, Z buckle, U / W jeans."""
    rows = {}
    rows[10] = ".....mmmmmm........."                                   # the jaw
    rows[11] = "......nnnn.........."                                   # the NECK: bare skin, four wide, shadowed under the jaw
    rows[12] = "....ffmmmmff........"                                   # ...with the coat's collar standing either side of it (and no shoulder block behind: that was the hump)
    rows[13] = "...ffQKKKKQff......."                                   # the shirt's neckband at the base of the neck, the shoulders just starting (both sides at the same height)
    rows[14] = "..ddafQKKQfaaaaa...."                                   # the shoulders slope away from the neck, the far side and the near side alike
    # the near sleeve: four wide from the shoulder to the cuff, its inner edge shaded where it meets the coat, NO crease lines down it (they read as a brown spike)
    top = {15: "..daafQKQfaaafaaa...", 16: "..daafQKQfaaafaaa...", 17: "..daafQRQfaaafaaa...", 18: "..ddafQKQfaaafaaa...", 19: "..ddafQKQfaaafaaa...", 20: "..ddafQKQfaaafaaa..."}
    rows.update(top)
    far = {21: '..dd', 22: '.ddd', 23: '.ddd', 24: '.ddd', 25: 'mddc', 26: 'mddc', 27: 'mmdc', 28: 'mmdd', 29: '..dd', 30: '...d', 31: '...d', 32: '...d', 33: '....'}
    for r in range(21, 34):
        row = ['.'] * 20
        for i, ch in enumerate(far[r]):
            row[i] = ch
        row[4] = 'f' if 27 <= r <= 28 else 'a'                        # the front panel of the coat: coat colour, a little shade only where it meets the hem
        row[5] = 'f'                                                 # the inner edge of the left lapel / front
        for c, ch in zip(range(6, 10), 'QKKQ'):
            row[c] = ch                                              # the undershirt, open all the way down, a column wider than at the chest (the coat flares)
        if r in (24, 28):
            row[7] = 'R'
        row[10] = 'f'                                                # the inner edge of the right front
        row[11] = row[12] = 'a'
        # the near sleeve (owner 2026-12-03: "too bulky... the separation line is one straight line: make it go down a few pixels, then one to the right, like the template"): three wide, its inner edge
        # (the dark line between arm and torso) running down at col 13 through row 20 and STEPPING one column right at row 21 (as the reference's does), the outer edge stepping with it, so the arm is a slim 3 px
        # that angles back a little as it hangs: clearly slimmer than the far arm.
        if r <= 28:
            row[13] = 'a'
            row[14] = 'f'
            row[15], row[16] = 'a', 'a'
            row[17] = 'f' if 22 <= r <= 26 else 'a'                  # a soft shade down the back edge from the elbow
            if r == 28:
                row[15] = row[16] = row[17] = 'f'                    # the cuff: ONE thin shade line at the wrist, not a dark block (the brown block over the hand read as a bleed)
        rows[r] = ''.join(row)
    # the pocket flap on the right front with the fold it throws
    for r, cols in ((25, (11, 12)),):                                 # the pocket: one clean dark mouth line on the right front
        row = list(rows[r])
        for c in cols:
            row[c] = 'f'
        rows[r] = ''.join(row)
    for r in (24, 26):                                                 # (and nothing round it: the old cluster read as a stain)
        row = list(rows[r])
        row[11] = row[12] = 'a'
        rows[r] = ''.join(row)
    # the hem: each front panel has its own band with a gap between them (the shirt shows through), the underside a shade darker
    for r in (29, 30, 31, 32):
        row = list(rows[r])
        row[4] = row[5] = 'c'
        for c in range(10, 13):                                       # (cols 10-12 only: col 13 stays clear, so the hem's brown never touches the hand)
            row[c] = 'c'
        for c, ch in zip(range(6, 10), 'QKKQ'):
            row[c] = ch
        rows[r] = ''.join(row)
    row = list(rows[33])
    row[4] = row[5] = 'd'
    for c in range(10, 13):
        row[c] = 'd'
    for c, ch in zip(range(6, 10), 'QKKQ'):
        row[c] = ch
    rows[33] = ''.join(row)
    # the hand (thumb forward, fingers shaded) under the cuff
    for r, hand in ((29, ".jjm"), (30, "jjjm"), (31, ".jjm"), (32, ".mm.")):          # hangs from the cuff (cols 14-17): the thumb forward (left), the fingers shaded on the far side
        row = list(rows[r])
        for i, ch in enumerate(hand):
            if ch != '.':
                row[14 + i] = ch
        rows[r] = ''.join(row)
    # the belt with its buckle (the shirt is tucked in), jeans below
    rows[34] = "....BBBZZBBBBB......"
    for r, v in rows.items():
        assert len(v) == 20, (r, len(v), v)
    return rows


COAT_ROWS = _build_coat_rows()


def coat_version(base):
    """The same Joe in a COAT, hand-drawn row by row on the reference's own construction rather than flattened into a rectangle (owner 2026-12-03: "it's literally a straight line with no correct curvature... the right hand is three
    strange pixels... no under-shirt colouring at the collar... bland compared to the correct shadows of the left images"): a ribbed brown turtleneck (Joe's portrait) showing under a stand collar and lapels, a front opening that
    closes with buttons below the chest, a narrow waist, a pocket flap with its fold, a cuff and a real hand (thumb forward, fingers shaded), a flared hem with its underside in shadow, the jeans' waist under it."""
    g = list(base)
    for r, row in COAT_ROWS.items():
        row = (row.rstrip('.') + '.' * 20)[:20]           # (trailing dots are padding)
        assert len(row.rstrip('.')) <= 20 and len(row) == 20, (r, row)
        g[r] = row
    # PROPORTIONS (owner 2026-12-03: "the legs have gotten a little short... a rectangle walking on tiny baby legs: stretch the legs up and reduce the torso, proportionally correct"): the coat's torso was 22 rows
    # (13-34) and the legs 10 (jeans 8 + shoes 2); the reference has a ~20-row torso and 13-row legs. Three rows come out of the middle of the torso (rows 18-20, the repeated chest rows) and three go into the
    # legs (the straight shin), so the figure is the same height with the legs a third longer: torso 19, legs 13, as in the template.
    h = len(g)
    g = g[:18] + g[21:]
    shin = 36                                              # a straight run of the lower leg (it was row 39 before the cut)
    g = g[:shin] + [g[shin]] * 3 + g[shin:]
    assert len(g) == h, (len(g), h)
    # THE CROTCH (owner 2026-12-03: "legs that end in belt: put some crotch in there"): under the belt the jeans are one piece for three rows (the hips, a centre seam), the legs part at a single-pixel
    # crotch point whose inner edges are shaded dark, and the gap widens to the stance below it.
    crotch = {
        32: "....UUUUUWUUUV......",
        33: "....UUUUUWUUVV......",
        34: ".....UUUUWUUUV......",
        35: ".....UUVW.WUVV......",
        36: ".....UVV...UVV......",
    }
    for r, v in crotch.items():
        assert len(v) == 20, (r, len(v), v)
        g[r] = v
    return g


def render(rows, scale=8, bg=(122, 122, 122)):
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
    out = sys.argv[2]
    ref = render(rows)
    joe = render(body)
    joe_coat = render(coat_version(body))
    sheet = Image.new('RGB', (ref.width * 3 + 80, ref.height), (122, 122, 122))
    sheet.paste(ref, (0, 0))
    sheet.paste(joe, (ref.width + 40, 0))
    sheet.paste(joe_coat, (ref.width * 2 + 80, 0))
    sheet.save(out)
    print("\n".join("%2d %s" % (i, s) for i, s in enumerate(body)))

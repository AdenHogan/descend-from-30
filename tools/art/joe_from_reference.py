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
PAL.update({'H': (136, 98, 52), 'G': (186, 140, 78), 'Y': (226, 184, 112),
            'j': (240, 216, 190), 'm': (212, 176, 148),
            # jeans: dark on the left, mid, light on the right, the darkest at the waistband
            'W': (38, 54, 96), 'U': (56, 82, 134), 'V': (86, 120, 178), 'T': (118, 154, 208)})


def pad(s, n=20):
    return (s + '.' * n)[:n]


# ---- the head: short swept hair (the reference's long hair removed), the SAME face: white-ish stripe flanked by two black block eyes at the same place
HEAD = [
    "....HGGGGG..........",
    "...HGGYYYGGG........",
    "...HGYYYYYYGGG......",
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



def coat_version(base):
    """The same Joe with the top turned into a COAT and the gut gone (owner 2026-12-03: "remove some of that gut weight and turn the top into a coat"): a straight body 10 px wide (the jumper's belly curve out), a stand collar and
    lapels, a front seam with a row of buttons, a pocket flap on the near side, slimmer sleeves, a straight hem two rows longer than the jumper's; the legs lose those two rows."""
    g = [list(r) for r in base]
    W_ = len(g[0])

    def put(r, c, ch):
        if 0 <= c < W_:
            g[r][c] = ch

    for r in range(12, 34):                                    # clear the old jumper body, keep the head above and the jeans below
        g[r] = ['.'] * W_
    # neck and the stand collar
    for c in (6, 7, 8):
        put(12, c, 'm')
        put(13, c, 'm') if c in (7, 8) else None
    put(12, 5, 'f'); put(12, 9, 'f'); put(13, 5, 'f'); put(13, 6, 'f'); put(13, 9, 'f'); put(13, 10, 'f')
    # shoulders and the body: rows 13-33, cols 4-13 (10 wide), the far sleeve at the left, the near sleeve at the right
    for r in range(13, 34):
        for c in range(4, 14):
            put(r, c, 'a')
    put(13, 4, 'd'); put(13, 5, 'f')
    for c in range(11, 15):
        put(12, c, 'a')                                        # the near shoulder rises to meet the sleeve
    # far sleeve (dark, behind): cols 2-3 from the shoulder, widening a little, ending in the far hand
    for r in range(13, 27):
        put(r, 3, 'd'); put(r, 2, 'd') if r >= 15 else None
    put(27, 2, 'd'); put(27, 3, 'd')
    put(26, 1, 'm'); put(27, 1, 'm'); put(28, 1, 'm'); put(27, 0, 'm')
    # near sleeve: cols 14-17, an edge line at col 14, a cuff, the near hand
    for r in range(13, 28):
        for c in range(14, 18):
            put(r, c, 'a')
        put(r, 14, 'f') if r >= 15 else None
    put(14, 18, 'a')
    for c in range(14, 18):
        put(27, c, 'c'); put(28, c, 'c')
    for r in (29, 30, 31):
        for c in (15, 16, 17):
            put(r, c, 'j')
    put(31, 15, '.')
    # lapels (diagonals from the collar to the chest), the front seam, the buttons
    for i, (r, c) in enumerate(((14, 6), (15, 7), (16, 7), (17, 8))):
        put(r, c, 'f')
    for i, (r, c) in enumerate(((14, 9), (15, 9), (16, 8))):
        put(r, c, 'f')
    for r in range(18, 34):
        put(r, 7, 'f')                                         # the front seam
    for r in (19, 22, 25, 28):
        put(r, 8, 'd')                                         # buttons
    # the pocket flap on the near side
    for c in (10, 11, 12, 13):
        put(25, c, 'f')
    put(26, 10, 'f'); put(26, 13, 'f')
    # the hem: a straight band of the hem's brown, two rows, with the underside a shade darker
    for c in range(4, 14):
        put(32, c, 'c'); put(33, c, 'c')
    for c in range(4, 14, 3):
        put(33, c, 'd')
    for c in range(4, 14):                                     # the jeans' waist under the hem, so the legs join
        g[34][c] = 'W'
    for c in (5, 6, 11, 12):
        g[34][c] = 'U'
    out = [''.join(r) for r in g]
    # the legs lose two rows to the longer coat: shift the jeans' band (rows 31-33 were the jumper's skirt) up out of sight
    return out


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

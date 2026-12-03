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
    sheet = Image.new('RGB', (ref.width * 2 + 40, ref.height), (122, 122, 122))
    sheet.paste(ref, (0, 0))
    sheet.paste(joe, (ref.width + 40, 0))
    sheet.save(out)
    print("\n".join("%2d %s" % (i, s) for i, s in enumerate(body)))

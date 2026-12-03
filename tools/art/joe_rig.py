"""JOE'S PARTS MAP AND MOVE TOOL (owner 2026-12-03: "strip out the colour, label each limb and body part with an identifier, so I can say 'move green' or 'move 4 two pixels to the right entirely'").
The agreed Joe (the picture's own, right-facing orientation, 18 x 46) is cut into numbered PARTS by fixed rules (every pixel belongs to exactly one part: `parts_of` asserts it). A frame is `compose(moves, hidden, order)`:
each part is lifted out whole with its own colours, moved by (dx, dy) as one piece, and drawn back in DRAW ORDER (a moved part lands ON TOP of what it overlaps, in that order). Nothing is clipped or shaved: a part that is not moved is untouched,
a part that is moved keeps every pixel. `python3 joe_rig.py` writes the labelled sheet to docs/art_reference/joe_rig_parts.png (flat colours + numbers + legend)."""
import json, sys
import joe_clean as J, joe_sheet as S
from PIL import Image, ImageDraw, ImageFont

PARTS = {1: 'HAIR', 2: 'FACE', 3: 'EYES', 4: 'NECK', 5: 'COLLAR', 6: 'TORSO (brown knit)', 7: 'ARM-L (picture left)', 8: 'HAND-L', 9: 'ARM-R (picture right)',
         10: 'HAND-R', 11: 'COAT (front + hem)', 12: 'BELT', 13: 'SEAT (pelvis)', 14: 'LEG-L', 15: 'LEG-R', 16: 'FOOT-L', 17: 'FOOT-R'}
COLOURS = {1: (232, 190, 70), 2: (255, 150, 170), 3: (30, 30, 30), 4: (190, 130, 90), 5: (150, 90, 200), 6: (230, 120, 40), 7: (100, 200, 60), 8: (250, 240, 60), 9: (40, 130, 230),
           10: (240, 60, 60), 11: (150, 150, 150), 12: (255, 215, 0), 13: (200, 60, 160), 14: (70, 220, 220), 15: (30, 100, 160), 16: (255, 255, 255), 17: (120, 80, 40)}
# back to front: what is later is drawn over what is earlier
DEFAULT_ORDER = [13, 14, 15, 16, 17, 11, 6, 12, 5, 9, 10, 7, 8, 4, 2, 3, 1]


SLEEVE_EXTENSION = [(27, 15), (28, 15)]       # the picture-right sleeve ran down only 1 cell wide beside the hem; with the hand lowered it needs the same 2 cells it has above, so it meets the hand


def orig_rows():
    J.use_palette('portrait')
    rows = [list(r[::-1]) for r in J.refined()]
    for r, c in SLEEVE_EXTENSION:
        if rows[r][c] == '.':
            rows[r][c] = 'g'
    return [''.join(r) for r in rows]


def parts_of(rows):
    """{(row, col): part number} for every non-empty pixel of the 18-wide picture-orientation grid."""
    out = {}
    for r, row in enumerate(rows):
        knit = [i for i, ch in enumerate(row) if ch == 'e']
        el, er = (knit[0], knit[-1]) if knit else (None, None)
        for c, ch in enumerate(row):
            if ch == '.':
                continue
            if r <= 9:
                p = 3 if ch == 'l' else (1 if ch in 'cmn' else 2)
            elif r == 10:
                p = 2                                       # the chin (the top row under the face) is the FACE, not the neck
            elif r == 11:
                p = 4
            elif r == 12:
                p = 5 if ch == 'b' else 4
            elif r == 13:
                p = 5 if ch == 'b' else 6
            elif r <= 25:
                if c < el - 4:
                    p = 7                                   # the sleeve: everything outside the armhole seam
                elif c < el:
                    p = 11                                  # the coat's front panel beside the knit (the 4 cells inside the seam)
                elif c <= er:
                    p = 6
                elif c <= er + 2:
                    p = 11                                  # ...and the same on the picture's right (2 cells)
                else:
                    p = 10 if ch == 'i' else 9
            elif r <= 30:
                firstj = min((i for i, x in enumerate(row) if x == 'j'), default=el)
                if c < el:
                    p = 8 if c < firstj and r <= 29 else 11
                elif c <= er:
                    p = 6
                else:
                    p = 9 if (ch == 'g' and c >= 15) else 11   # beside the hem only the outermost cell is sleeve; the cell inside it is the coat
            elif r == 31:
                p = 12
            elif r <= 33:
                p = 13
            elif r <= 43:
                if c in (4, 5, 6):
                    p = 14
                elif c >= 10:
                    p = 15
                else:
                    p = 13
            else:
                p = 16 if c <= 7 else 17
            out[(r, c)] = p
    for r in {r for (r, c), p in out.items() if p == 9 and r <= 25}:
        inner = min(c for (rr, c), p in out.items() if rr == r and p == 9)
        out[(r, inner)] = 11                        # shave one line down the inner side of the sleeve: the coat
    return out


# the neutral pose of the rig: the agreed Joe with HAND-R lowered to the other hand's level (owner 2026-12-03: it sat too high for the length of the arm; "where this arrow is pointing")
NEUTRAL = {10: (-1, 3)}


def compose(base, moves=None, hidden=(), order=None, pad=0, width=None):
    """The picture grid with `moves` {part: (dx, dy)} applied. A canvas of the base's width + 2*pad."""
    moves = {**NEUTRAL, **(moves or {})}
    m = parts_of(base)
    H = len(base)
    W = (width or len(base[0])) + 2 * pad
    g = [['.'] * W for _ in range(H)]
    for p in (order or DEFAULT_ORDER):
        if p in hidden:
            continue
        dx, dy = moves.get(p, (0, 0))
        for (r, c), q in m.items():
            if q == p:
                rr, cc = r + dy, c + dx + pad
                if 0 <= rr < H and 0 <= cc < W:
                    g[rr][cc] = base[r][c]
    return [''.join(x) for x in g]


def sheet(path):
    base = orig_rows()
    m = parts_of(base)
    # every pixel is in exactly one part, and with no moves the composition IS the original
    assert all(base[r][c] == '.' or (r, c) in m for r in range(len(base)) for c in range(len(base[0]))), 'a pixel has no part'
    assert compose(base, {10: (0, 0)}) == base, 'composing with no moves changed the picture'
    Sx = 18
    h, w = len(base), len(base[0])
    flat = Image.new('RGBA', (w * Sx, h * Sx), (122, 122, 122, 255))
    px = flat.load()
    shifted = {}
    for (r, c), p in sorted(m.items(), key=lambda kv: DEFAULT_ORDER.index(kv[1])):      # back to front, so a part drawn later wins a shared cell (as in compose)
        dx, dy = NEUTRAL.get(p, (0, 0))
        shifted[(r + dy, c + dx)] = p
    shifted_order = {(k): v for k, v in shifted.items()}
    for (r, c), p in sorted(shifted.items(), key=lambda kv: DEFAULT_ORDER.index(kv[1])):
        for yy in range(Sx):
            for xx in range(Sx):
                px[c * Sx + xx, r * Sx + yy] = COLOURS[p] + (255,)
    real = S.native(compose(base)).resize((w * Sx, h * Sx), Image.NEAREST)
    realbg = Image.new('RGBA', real.size, (122, 122, 122, 255)); realbg.alpha_composite(real)
    dr = ImageDraw.Draw(flat)
    try:
        f = ImageFont.load_default(size=22)
    except TypeError:
        f = ImageFont.load_default()
    for p in PARTS:
        cells = [(r, c) for (r, c), q in shifted.items() if q == p]
        # the number goes on the cell nearest the part's centre
        cr = sum(r for r, c in cells) / len(cells); cc = sum(c for r, c in cells) / len(cells)
        r0, c0 = min(cells, key=lambda t: (t[0] - cr) ** 2 + (t[1] - cc) ** 2)
        col = (255, 255, 255, 255) if sum(COLOURS[p]) < 330 else (0, 0, 0, 255)
        dr.text((c0 * Sx + 2, r0 * Sx - 2), str(p), fill=col, font=f)
    legend_w = 330
    cv = Image.new('RGBA', (w * Sx * 2 + 70 + legend_w, h * Sx + 10), (60, 60, 60, 255))
    cv.alpha_composite(realbg, (5, 5)); cv.alpha_composite(flat, (w * Sx + 20, 5))
    d2 = ImageDraw.Draw(cv)
    y = 12
    for p, n in PARTS.items():
        x = w * Sx * 2 + 70
        d2.rectangle([x, y, x + 22, y + 22], fill=COLOURS[p])
        d2.text((x + 32, y), '%d  %s' % (p, n), fill=(255, 255, 255, 255), font=f)
        y += 34
    cv.save(path)
    return cv.size


def render(moves, hidden, path, pad=2, Sx=12):
    base = orig_rows()
    g = compose(base, moves, hidden, pad=pad)
    im = S.native(g).resize((len(g[0]) * Sx, len(g) * Sx), Image.NEAREST)
    bg = Image.new('RGBA', im.size, (122, 122, 122, 255)); bg.alpha_composite(im); bg.save(path)
    return g


if __name__ == '__main__':
    if len(sys.argv) > 2 and sys.argv[1] == 'frame':
        # python3 joe_rig.py frame out.png "7:2,0 8:2,0" [hide "10"]   (part:dx,dy, picture orientation: +x is right, +y is down)
        mv = {}
        for tok in sys.argv[3].split():
            p, d = tok.split(':'); dx, dy = d.split(','); mv[int(p)] = (int(dx), int(dy))
        hid = [int(t) for t in sys.argv[4].split()] if len(sys.argv) > 4 else []
        render(mv, hid, sys.argv[2]); print('wrote', sys.argv[2])
    else:
        print(sheet('../../docs/art_reference/joe_rig_parts.png'))

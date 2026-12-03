"""WALK FRAME 1 by hand (owner 2026-12-03): the agreed Joe with ONLY the notes applied, in the picture's own (right-facing) orientation, on a canvas padded PAD columns each side.
Notes: (1) the lead foot (the right foot in the picture) shows the first step but 'moves too much -> back in by one pixel'; its one stray black pixel at the heel side of the shoe goes;
(2) the left hand one pixel LEFT; (3) the jacket + belt one pixel RIGHT; (4) the right arm one pixel (RIGHT, with the turn); (5) the eyes one pixel RIGHT."""
import joe_clean as J, joe_sheet as S
PAD = 2


def rows_r():
    J.use_palette('portrait')
    return [r[::-1] for r in J.refined()]


def pad(rows):
    return ['.' * PAD + r + '.' * PAD for r in rows]


def move(g, r0, r1, c0, c1, dx, fill='.'):
    """Move the pixels in rows r0..r1, cols c0..c1 by dx; vacated cells become `fill` (a letter) or stay '.'"""
    for r in range(r0, r1 + 1):
        seg = [(c, g[r][c]) for c in range(c0, c1 + 1)]
        for c, ch in seg:
            g[r][c] = fill if fill != 'keep' else g[r][c]
        for c, ch in seg:
            if ch != '.' or True:
                if ch != '.':
                    g[r][c + dx] = ch


def build(foot_forward):
    g = [list(r) for r in pad(rows_r())]
    P = PAD
    # (3)+(4) the whole upper body right by one: rows 12-31, EXCEPT the left hand (rows 26-29, picture cols 0-3), which gets its own move below
    hand = {(r, c): g[r][c] for r in range(26, 30) for c in range(P + 0, P + 4) if g[r][c] != '.'}
    for r in range(26, 30):
        for c in range(P + 0, P + 4):
            g[r][c] = '.'
    for r in range(12, 36):                   # rows 12-31 the coat + belt, rows 32-35 the jeans' seat and crotch (they hang from the belt: they go with it); the legs from row 36 stay
        row = g[r]
        for c in range(len(row) - 2, -1, -1):
            row[c + 1] = row[c]
        row[P - 1 + 0] = row[P - 1]          # (the leftmost cell after the shift is blank)
        row[0] = '.'
    # (2) the left hand one pixel LEFT of where it stood
    for (r, c), ch in hand.items():
        g[r][c - 1] = ch
    # (5) the eyes one pixel right (rows 5-6: left eye picture cols 8-9, right eye 12-13)
    for r in (5, 6):
        row = g[r]
        L, Rr = P + 8, P + 12
        left_neighbour, skin = row[L - 1], row[P + 10]
        for c in (L, L + 1):
            row[c] = skin if c == L + 1 else left_neighbour
        # left eye now at L+1..L+2 ; right eye (cols Rr..Rr+1) -> Rr+1..Rr+2
        old = row[:]
        for c in (L + 1, L + 2):
            row[c] = 'l'
        row[Rr] = skin
        for c in (Rr + 1, Rr + 2):
            row[c] = 'l'
    # (1) the lead foot: the stray black heel pixel (row 44, picture col 10) goes; the foot stays on its own spot or one pixel forward
    g[44][P + 10] = '.'
    if foot_forward:
        for r, cols in ((44, range(P + 14, P + 10, -1)), (45, range(P + 14, P + 10, -1))):
            for c in cols:
                g[r][c + 1] = g[r][c]
        g[44][P + 11] = '.'
        g[45][P + 11] = '.'
    return [''.join(r) for r in g]


if __name__ == '__main__':
    from PIL import Image, ImageDraw, ImageFont
    orig = pad(rows_r())
    cands = [('ORIGINAL JOE', orig), ('1: foot stays where it was (heel pixel gone)', build(False)), ('2: foot one pixel forward (heel pixel gone)', build(True))]
    ims = [S.native(g) for _, g in cands]
    Sx, pd, lab = 12, 10, 34
    w, h = ims[0].size
    cv = Image.new('RGBA', (len(ims) * (w * Sx + pd) + pd, h * Sx + lab + pd), (122, 122, 122, 255))
    dr = ImageDraw.Draw(cv)
    f = ImageFont.load_default()
    for i, ((n, _), im) in enumerate(zip(cands, ims)):
        x = pd + i * (w * Sx + pd)
        cv.alpha_composite(im.resize((w * Sx, h * Sx), Image.NEAREST), (x, lab))
        dr.text((x, 8), n, fill=(255, 255, 255, 255), font=f)
    cv.save('/tmp/claude-0/f1_v2.png')
    print(cv.size)

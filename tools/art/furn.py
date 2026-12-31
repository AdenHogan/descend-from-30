"""Reusable furniture for the room-module variants (tools/art/*_variants.py).

Every piece takes a palette P = (base, light, dark, outline) so a variant restyles it, and draws
flat (no baked light — the engine lights it), with a soft contact shadow and its OWN outline so
overlapping pieces stay readable. Coordinates are module-local (320 x 144; wall/floor seam y 100,
walking line 129). Pieces against the back wall stand on y 99/100; pieces out in the room stand
on 108..122 (the nearer, the bigger y).
"""
from pixlib import hexc, shade, mix, light, flat_piece

WOOD = (hexc('5e3d28'), hexc('76513a'), hexc('472d1d'), hexc('27180f'))
PINE = (hexc('b58a55'), hexc('c9a06a'), hexc('93703f'), hexc('4a3620'))
TEAK = (hexc('8a6443'), hexc('9e7550'), hexc('6b4a31'), hexc('3a2718'))
METAL = (hexc('6f7572'), hexc('878d89'), hexc('565b59'), hexc('2e3130'))
BOOKS = [hexc('7a2e28'), hexc('2f4a63'), hexc('5d6b3a'), hexc('8a6a3a'), hexc('4b3a5c'),
         hexc('b8a782'), hexc('3b5550'), hexc('6b4a36'), hexc('9c4f33')]
BRASS = hexc('b09456')
PAPER = hexc('d8cfb4')
PAPER_DK = hexc('b7ad92')
DARK = hexc('24180f')


def chest(c, x0, x1, top, base, P, drawers=3, open_row=None, knobs=BRASS, legs=True):
    """A chest of drawers / cabinet against the wall: a top lip, drawers, feet. `open_row` pulls
    that drawer out (its dark inside shows). Drawn with volume in tools/art/props3d.py (round 48j)."""
    import props3d
    return props3d.chest(c, x0, x1, top, base, P, drawers, open_row, knobs, legs, DARK)


def shelves(c, x0, x1, top, base, P, rows, rng, fill=0.85, back=DARK):
    """An open shelving unit / bookcase: uprights (the left one lit), thick boards at `rows` (y of each board) with a shadow under each, a dark back, and books the way the furniture library's bookcases
    have them (furn_case: every height, banded spines, one leaning - round 59: these were flat coloured strips). fill=0 leaves the shelves bare for something else."""
    from furn_case import _bay
    b, lt, dk, out = P
    c.shadow((x0 + x1) // 2, base + 1, (x1 - x0) // 2 + 2, 2, 100)
    c.box(x0, top, x1, base - 1, b, out)
    c.rect(x0 + 2, top + 2, x1 - 2, base - 3, back)
    c.vline(x0 + 1, top + 1, base - 2, shade(lt, 1.08)); c.vline(x1 - 1, top + 1, base - 2, dk)
    c.hline(x0 + 1, x1 - 1, top + 1, shade(lt, 1.12))
    prev = top + 1
    for ry in rows:
        c.hline(x0 + 2, x1 - 2, prev + 1, shade(back, 0.55)); c.vline(x0 + 2, prev + 1, ry - 1, shade(back, 0.7))
        if fill > 0 and ry - prev >= 9:
            _bay(c, x0 + 3, x1 - 2, ry - 1, min(13, ry - prev - 2), rng)
        c.hline(x0 + 2, x1 - 2, ry, shade(lt, 1.12)); c.hline(x0 + 2, x1 - 2, ry + 1, dk)
        prev = ry + 1
    c.rect(x0 + 2, base - 3, x1 - 2, base - 2, dk)
    c.hline(x0 + 2, x1 - 2, base - 3, b)


def leaning_book(c, x_foot, shelf_y, h, w, col, lean=-1, slope=0.34):
    """A book leaning over against its neighbour (owner round 14: the old slanted ones "look like
    extended blurred shapes"): drawn as a crisp slanted block — every row exactly `w` px, stepping one
    pixel sideways every ~3 rows — with a dark spine edge on the side it leans toward, a pale page
    edge along the top, and its foot flat on the shelf at x_foot..x_foot+w-1. lean -1 leans left."""
    dk, lt = shade(col, 0.62), shade(col, 1.18)
    rows = int(h * 0.94)                                   # a tilted book stands a touch lower
    for r in range(rows):
        off = int(round(r * slope)) * lean
        y = shelf_y - 1 - r
        x0 = x_foot + off
        c.hline(x0, x0 + w - 1, y, col)
        c.put(x0 if lean < 0 else x0 + w - 1, y, dk)       # the edge it leans toward, in shadow
        if r == rows - 1:
            c.hline(x0, x0 + w - 1, y, hexc('e6ddc8'))     # the page edge
        elif r == rows - 3:
            c.hline(x0 + 1, x0 + w - 2, y, lt)             # a band on the spine


# --- POSTERS you can read (owner round 14: abstract colour-block posters "don't really make any sense")
FONT3 = {  # 3x5 capitals
    'A': ['010', '101', '111', '101', '101'], 'C': ['011', '100', '100', '100', '011'],
    'D': ['110', '101', '101', '101', '110'], 'E': ['111', '100', '110', '100', '111'],
    'G': ['011', '100', '101', '101', '011'], 'H': ['101', '101', '111', '101', '101'],
    'I': ['1', '1', '1', '1', '1'], 'K': ['101', '101', '110', '101', '101'],
    'L': ['100', '100', '100', '100', '111'], 'M': ['10001', '11011', '10101', '10001', '10001'],
    'N': ['1001', '1101', '1011', '1001', '1001'], 'O': ['010', '101', '101', '101', '010'],
    'P': ['110', '101', '110', '100', '100'], 'R': ['110', '101', '110', '101', '101'],
    'S': ['011', '100', '010', '001', '110'], 'T': ['111', '010', '010', '010', '010'],
    'U': ['101', '101', '101', '101', '111'], 'V': ['101', '101', '101', '101', '010'],
    'W': ['10001', '10001', '10101', '11011', '10001'], 'Y': ['101', '101', '010', '010', '010'],
    ' ': ['0', '0', '0', '0', '0'],
    'B': ['110', '101', '110', '101', '110'], 'F': ['111', '100', '110', '100', '100'],
    'J': ['001', '001', '001', '101', '010'], 'Q': ['010', '101', '101', '110', '011'],
    'X': ['101', '101', '010', '101', '101'], 'Z': ['111', '001', '010', '100', '111'],
    '0': ['111', '101', '101', '101', '111'], '1': ['01', '11', '01', '01', '01'],
    '2': ['110', '001', '010', '100', '111'], '3': ['110', '001', '010', '001', '110'],
    '4': ['101', '101', '111', '001', '001'], '5': ['111', '100', '110', '001', '110'],
    '6': ['011', '100', '110', '101', '010'], '7': ['111', '001', '010', '010', '010'],
    '8': ['010', '101', '010', '101', '010'], '9': ['010', '101', '011', '001', '110'],
    '!': ['1', '1', '1', '0', '1'], '?': ['110', '001', '010', '000', '010'],
    '-': ['00', '00', '11', '00', '00'], '.': ['0', '0', '0', '0', '1'],
    "'": ['1', '1', '0', '0', '0'], ':': ['0', '1', '0', '1', '0'], '/': ['001', '001', '010', '100', '100'],
}


def text3(c, x, y, word, col):
    """Draw `word` in the 3x5 pixel capitals; returns its width."""
    x0 = x
    for ch in word:
        g = FONT3.get(ch, FONT3[' '])
        for gy, row in enumerate(g):
            for gx, v in enumerate(row):
                if v == '1':
                    c.put(x + gx, y + gy, col)
        x += len(g[0]) + 1
    return x - x0 - 1


def text3_width(word):
    return sum(len(FONT3.get(ch, FONT3[' '])[0]) + 1 for ch in word) - 1


def _paper(c, x0, y0, x1, y1, bg):
    """A sheet of paper stuck to the wall (tools/art/wallart.py: grain, a lit and a shaded edge, a drop shadow,
    a curled corner) held up by a strip of tape at each top corner."""
    import wallart
    wallart.sheet(c, x0, y0, x1, y1, bg, seed=x0 * 31 + y0, curl='br' if (x0 + y0) % 2 else 'bl')
    wallart.tape(c, x0 - 2, y0 - 1, 5, 3, 1)
    wallart.tape(c, x1 - 4, y0 - 1, 5, 3, -1)


# Owner round 38 ("posters with generic words like SPACE… image posters with better visuals and poster /
# picture-frame borders"): the posters are PICTURES now — no title words — drawn by tools/art/wallart.py in
# their own paper margin or frame. The old `title` / colour arguments are accepted and ignored so every
# caller keeps working (the picture is the poster).
def poster_gig(c, x0, y0, x1, y1, title=None, paper=None, ink=None, spot=None, scheme='sun', fix='pins'):
    """A rock poster: a sunburst, a guitar slashed across it, a lightning bolt, a strip of tour dates."""
    import wallart
    wallart.poster_guitar(c, x0, y0, x1, y1, scheme, fix, seed=x0 + y0)


def poster_film(c, x0, y0, x1, y1, title=None, torn=False):
    """A horror one-sheet: a bruised sky, a moon, a house on a hill with two lit windows, bats, blood from the top edge."""
    import wallart
    wallart.poster_horror(c, x0, y0, x1, y1, 'pins', seed=x0 + y0, torn=torn)


def poster_map(c, x0, y0, x1, y1):
    """A roller wall map: rods top and bottom, a cord to a nail, the continents, three pins."""
    import wallart
    wallart.poster_map(c, x0, y0, x1, y1, seed=x0 + y0)


def poster_game(c, x0, y0, x1, y1, title=None):
    """A space poster: a nebula, stars, a ringed planet, a little rocket, a moon."""
    import wallart
    wallart.poster_space(c, x0, y0, x1, y1, 'pins', seed=x0 + y0)


def _register_feet(name, spans, base):
    """Each (xa, xb) leg's foot (the last 3 rows) goes in the floor-clip registry (pixlib.FLOOR_PIECES)."""
    import pixlib as PX
    for (xa, xb) in spans:
        PX.register_floor_piece('%s leg at x%d' % (name, xa), 'feet',
                                {(x, y) for x in range(xa, xb + 1) for y in range(base - 2, base + 1)})


def table_front(c, x0, x1, top, base, P, depth=5, cloth=None, cloth_dk=None, hem=None):
    """A table standing out in the room, seen from the front and a little above: the top surface (`depth` rows, its back edge drawn in toward the room's middle the way everything here is), a moulded
    edge, an apron in its shade, four square legs lit on the left (the far pair set back and darker). Optional cloth, hanging in folds over a scalloped hem."""
    b, lt, dk, out = P
    c.shadow((x0 + x1) // 2, base + 1, (x1 - x0) // 2 + 3, 3, 110)
    _register_feet('table', [(x0 + 2, x0 + 4), (x1 - 4, x1 - 2), (x0 + 6, x0 + 7), (x1 - 7, x1 - 6)], base)
    for (a, z) in ((x0 + 6, x0 + 7), (x1 - 7, x1 - 6)):                      # far legs
        c.rect(a, top + depth + 3, z, base - 3, shade(dk, 0.72)); c.vline(a, top + depth + 3, base - 3, shade(dk, 0.86))
    for a in (x0 + 2, x1 - 4):                                                 # near legs: the lit arris, the front, the shaded side
        for (k, t) in enumerate((1.22, 0.96, 0.62)):
            c.vline(a + k, top + depth + 2, base, shade(b, t))
        c.hline(a, a + 2, base, shade(dk, 0.6))
    front = top + depth
    ink = b if cloth is None else cloth

    def edge(x, y):                                                            # where the top's edge is on row y: straight to the vanishing point (160, 0), eased - the table is not as deep as its top is drawn
        k = 1.0 - (front - y) * 0.0085
        return int(round(160 + (x - 160) * k))
    ex0, ex1 = (x0, x1) if cloth is None else (x0 - 1, x1 + 1)
    for y in range(top, front + 1):
        f = (y - top) / float(max(1, depth))
        a, z = edge(ex0, y), edge(ex1, y)
        c.hline(a, z, y, shade(lt if cloth is None else ink, 0.90 + 0.14 * f))
        if cloth is None and 0 < y - top:                                      # the grain, a few long flakes a row
            for x in range(a + 3 + (y * 7) % 13, z - 6, 17 + (y % 3) * 5):
                c.hline(x, x + 4 + (x + y) % 4, y, shade(lt, 0.84 + 0.1 * f))
    c.hline(edge(ex0, top), edge(ex1, top), top, shade(lt, 1.12) if cloth is None else shade(ink, 1.05))
    if cloth is None:
        c.hline(x0, x1, front, shade(lt, 1.2))                                 # the near arris
        c.rect(x0, front + 1, x1, front + 2, b)
        c.hline(x0, x1, front + 1, shade(b, 1.12)); c.hline(x0, x1, front + 2, shade(b, 0.82))
        c.hline(x0 + 1, x1 - 1, front + 3, out)
        c.rect(x0 + 5, front + 4, x1 - 5, front + 5, shade(dk, 0.92)); c.hline(x0 + 5, x1 - 5, front + 4, shade(dk, 0.62))     # the apron under the overhang
        c.vline(x1, front + 1, front + 2, dk)
    else:
        hem = hem or (top + depth + 7)
        for x in range(x0 - 1, x1 + 2):
            h = hem + (1 if (x // 3) % 2 == 0 else 0)
            u = (x - x0) % 11
            for y in range(front + 1, h + 1):
                t = 0.98 - 0.10 * (y - front) / float(max(1, h - front))
                t *= 0.80 if u == 0 else 1.07 if u in (1, 2) else 0.95 if u >= 8 else 1.0      # each fold: its crease, its lit shoulder, turning away
                c.put(x, y, shade(cloth, t))
            c.put(x, h, shade(cloth_dk, 0.86))
        c.hline(x0 - 1, x1 + 1, front + 1, shade(cloth, 1.12))
        c.vline(x1 + 1, front + 1, hem, shade(cloth, 0.74))


# --- walls + floors --------------------------------------------------------------------------
W_ = 320


def wall_plain(c, base, crown_col, skirt, rail=None, rail_y=18, texture=None, dado=None, dado_y=60):
    """A painted wall: crown moulding (hidden under the ceiling slab, rows 0..9), an optional
    picture rail, an optional dado (lower wall colour below a rail at dado_y), the skirting."""
    c.rect(0, 0, W_ - 1, 93, base)
    if texture is not None:
        for y in range(6, 93):
            for x in range(W_):
                if (x * 7 + y * 11 + (x * y) % 7) % 29 == 0:
                    c.put(x, y, texture)
    c.rect(0, 0, W_ - 1, 4, crown_col)
    c.hline(0, W_ - 1, 4, shade(crown_col, 1.2))
    c.hline(0, W_ - 1, 5, shade(crown_col, 0.8))
    c.dither(0, 6, W_ - 1, 10, shade(base, 0.9), 0.5)
    if rail is not None:
        c.rect(0, rail_y, W_ - 1, rail_y + 1, rail)
        c.hline(0, W_ - 1, rail_y, shade(rail, 1.15))
    if dado is not None:
        c.rect(0, dado_y, W_ - 1, 93, dado)
        c.rect(0, dado_y, W_ - 1, dado_y + 2, shade(dado, 0.75))
        c.hline(0, W_ - 1, dado_y, shade(dado, 1.1))
    c.rect(0, 94, W_ - 1, 99, skirt)
    c.hline(0, W_ - 1, 94, shade(skirt, 1.2))
    c.hline(0, W_ - 1, 99, shade(skirt, 0.5))


def wall_motif(c, motif, motif2, y0=14, y1=90, step_x=16, step_y=12):
    """A small repeating wallpaper motif (a sprig/flower) on a staggered grid."""
    for y in range(y0, y1, step_y):
        off = 0 if ((y - y0) // step_y) % 2 == 0 else step_x // 2
        for x in range(off + 4, W_, step_x):
            c.put(x, y, motif)
            c.put(x - 1, y + 1, motif)
            c.put(x + 1, y + 1, motif)
            c.put(x, y + 2, motif2)


def floor_planks(c, cols, seam, hi=None):
    """Boards along the room, rows taller toward the viewer, one plank end per row every 32px."""
    rows = [101, 104, 108, 113, 119, 126, 134, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        col = cols[r % len(cols)]
        c.rect(0, y0, W_ - 1, y1, col)
        c.hline(0, W_ - 1, y0, hi or shade(col, 1.08))
        c.hline(0, W_ - 1, y1, seam)
        for x in range((r * 13) % 32, W_, 32):
            c.vline(x, y0 + 1, y1, seam)
        for k in range(3):
            gx0 = (r * 7 + k * 11) % 32
            gy = y0 + 1 + (r + k) % max(1, y1 - y0 - 1)
            for gx in range(gx0 - 32, W_, 32):
                c.hline(max(gx, 0), min(gx + 4, W_ - 1), gy, shade(col, 0.9))
    c.hline(0, W_ - 1, 100, shade(cols[0], 0.5))
    c.dither(0, 101, W_ - 1, 102, hexc('1f1812', 90), 0.5)


def floor_carpet(c, base, lt, dk, worn=None):
    c.rect(0, 100, W_ - 1, 143, base)
    for y in range(102, 144):
        for x in range(W_):
            k = (x * 7 + y * 13) % 32
            if k in (3, 19):
                c.put(x, y, dk)
            elif k == 11:
                c.put(x, y, lt)
    if worn is not None:
        for y in range(124, 136):
            for x in range(W_):
                if (x + 2 * y) % 4 == 0:
                    c.put(x, y, worn)
    c.hline(0, W_ - 1, 100, shade(base, 0.6))
    c.hline(0, W_ - 1, 101, shade(base, 0.8))


def floor_lino(c, a, b, size=16, line=None):
    rows = [100, 105, 111, 118, 126, 135, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for x in range(0, W_, size):
            c.rect(x, y0, x + size - 1, y1, a if ((x // size) + r) % 2 else b)
        if line is not None:
            c.hline(0, W_ - 1, y0, line)
    c.hline(0, W_ - 1, 100, shade(a, 0.5))
    c.hline(0, W_ - 1, 101, shade(a, 0.72))


def moved(c, fn, dx, dy):
    """Draw `fn` on its own transparent layer and composite it shifted by (dx, dy) — to put a piece
    (with its shadow) somewhere else without rewriting every coordinate in it."""
    from PIL import Image
    from pixlib import Canvas, push_light_offset, pop_light_offset
    lyr = Canvas(w=c.w, h=c.h, bg=(0, 0, 0, 0), seed=11)
    push_light_offset(dx, dy)
    try:
        fn(lyr)
    finally:
        pop_light_offset()
    out = Image.new('RGBA', (c.w, c.h), (0, 0, 0, 0))
    out.paste(lyr.img, (dx, dy), lyr.img)
    c.img.alpha_composite(out)
    c.px = c.img.load()


def file_shelf(c, x0, x1, top, base, P, rng):
    """A small two-tier shelf for box files: files standing upright on the top tier (rounded spines, labels, finger holes with a ring), a few lying flat on the bottom tier. Stands on the floor at the wall."""
    b, lt, dk, out = P
    mid = (top + base) // 2
    c.shadow((x0 + x1) // 2, base + 1, (x1 - x0) // 2 + 2, 2, 100)
    c.box(x0, top, x1, base - 1, b, out)
    c.rect(x0 + 2, top + 2, x1 - 2, base - 3, DARK)
    c.vline(x0 + 1, top + 1, base - 2, shade(lt, 1.08)); c.vline(x1 - 1, top + 1, base - 2, dk); c.hline(x0 + 1, x1 - 1, top + 1, shade(lt, 1.12))
    cols = [hexc('3a6088'), hexc('9a3a32'), hexc('6e8048'), hexc('3a6088'), hexc('a8824a'), hexc('5e4a74')]
    card = hexc('e6e0cc')
    x = x0 + 3
    i = 0
    while x + 4 < x1 - 1:                                    # upright files on the top tier
        col = cols[(i + rng.randrange(0, 2)) % len(cols)]
        h = min(mid - top - 4, rng.choice((11, 12, 12)))
        for (dx, f) in ((0, 1.25), (1, 1.1), (2, 1.0), (3, 0.86), (4, 0.6)):
            c.vline(x + dx, mid - h, mid - 1, shade(col, f))
        c.hline(x, x + 4, mid - h, shade(col, 1.4)); c.hline(x, x + 4, mid - 1, shade(col, 0.55))
        c.rect(x + 1, mid - h + 2, x + 3, mid - h + 4, card); c.vline(x + 3, mid - h + 2, mid - h + 4, shade(card, 0.8)); c.hline(x + 1, x + 2, mid - h + 3, hexc('8a8272'))      # the label
        c.put(x + 2, mid - 4, hexc('141010')); c.put(x + 2, mid - 5, hexc('c8ccd0'))                      # the finger hole in its metal ring
        x += 5
        i += 1
    c.hline(x0 + 2, x1 - 2, mid, shade(lt, 1.12)); c.hline(x0 + 2, x1 - 2, mid + 1, dk); c.hline(x0 + 2, x1 - 2, mid + 2, shade(DARK, 0.55))                                     # the middle shelf
    for k in range(3):                                         # files lying flat below
        col = cols[(k * 2 + 1) % len(cols)]
        y = base - 7 - k * 4
        xs, xe = x0 + 3 + (k % 2), x1 - 4 - (k % 2) * 2
        c.rect(xs, y, xe, y + 3, col)
        c.hline(xs, xe, y, shade(col, 1.36)); c.hline(xs, xe, y + 3, shade(col, 0.55)); c.vline(xs, y, y + 3, shade(col, 1.2)); c.vline(xe, y, y + 3, shade(col, 0.62))
        c.rect(xs + 2, y + 1, xs + 6, y + 2, card); c.hline(xs + 3, xs + 5, y + 2, hexc('a89e88'))
    c.rect(x0 + 2, base - 3, x1 - 2, base - 2, dk)
    c.hline(x0 + 2, x1 - 2, base - 3, b)


def side_cabinet(c, x0, x1, top, base, P):
    """A low closed cabinet (a lipped top, two raised-panel doors, brass knobs) - something to put things ON instead of the floor."""
    b, lt, dk, out = P
    c.shadow((x0 + x1) // 2, base + 1, (x1 - x0) // 2 + 2, 2, 100)
    c.box(x0, top, x1, base - 1, b, out)
    c.hline(x0 + 1, x1 - 1, top + 1, shade(lt, 1.15)); c.hline(x0 + 1, x1 - 1, top + 2, dk)
    c.vline(x0 + 1, top + 3, base - 2, lt); c.vline(x1 - 1, top + 3, base - 2, dk)
    mid = (x0 + x1) // 2
    for (a, e) in ((x0 + 2, mid - 1), (mid + 1, x1 - 2)):
        c.box(a, top + 3, e, base - 4, b, dk)
        c.box(a + 2, top + 5, e - 2, base - 6, shade(b, 1.08), shade(b, 0.8)); c.hline(a + 2, e - 2, top + 5, lt)
    for (kx, f) in ((mid - 2, 1.0), (mid + 2, 0.85)):
        ky = (top + base) // 2
        c.put(kx, ky, shade(hexc('d8b25a'), f)); c.put(kx, ky + 1, hexc('6e5426'))
    c.vline(mid, top + 3, base - 4, out)
    c.rect(x0 + 1, base - 3, x1 - 1, base - 2, dk)


# --- LIGHT FIXTURES (owner round 14) ---------------------------------------------------------------
# Each draws the fixture UNLIT (the engine lights it) and registers its bulb (pixlib.light) — the
# runtime (scripts/apartment_lights.gd) decides per apartment + run whether it's on, steady,
# flickering or cutting out. Ceiling fixtures hang from y 0 (the ceiling line); keep them out of the
# window boxes' columns (x 50-94, 226-270) when they hang lower than y 10.
LAMP_SHADES = {'cream': (hexc('d9c9a0'), hexc('b7a67c')), 'rose': (hexc('c98f8a'), hexc('a06a66')),
               'green': (hexc('4e7a5a'), hexc('365a40')), 'mustard': (hexc('c9a03a'), hexc('9c7a28')),
               'white': (hexc('e6e0d0'), hexc('bdb6a4')), 'orange': (hexc('d0763a'), hexc('a65a28')),
               'teal': (hexc('4f8a86'), hexc('356662'))}


def table_lamp(c, x, surface, shade='cream', base=None, tall=False):
    """A table lamp standing on a surface (a desk, the top of a chest, a coffee / side table):
    a turned foot, a stem, a tapered fabric shade. `surface` = the y the foot stands on."""
    import props3d
    sc, sd = LAMP_SHADES[shade]
    top = props3d.table_lamp(c, x, surface, sc, sd, base or hexc('8a6a44'), tall)
    light(x, top + 5, 'table')


def pendant(c, x, drop=24, shade='cream', dome=False):
    """A pendant hanging from the ceiling: a flex and a shade (a cone, or a dome)."""
    import props3d
    sc, sd = LAMP_SHADES[shade]
    props3d.pendant(c, x, drop, sc, sd, dome)
    light(x, drop + 1, 'pendant')


def bare_bulb(c, x, drop=26):
    """A bare bulb on a flex — the cheap / stripped-out flat."""
    import props3d
    props3d.bare_bulb(c, x, drop)
    light(x, drop, 'bulb')


def flush_light(c, x):
    """A flush ceiling dome."""
    import props3d
    props3d.flush_light(c, x)
    light(x, 4, 'flush')


def tube_light(c, x, w=34):
    """A fluorescent batten on the ceiling (kitchens, home offices)."""
    import props3d
    props3d.tube_light(c, x, w)
    light(x, 3, 'tube')


# --- A BED IN PERSPECTIVE (owner round 16: "do the beds") ------------------------------------------
# Lengthwise along the back wall, its front legs on the floor at `base`. Built in wall coordinates
# (pixlib.pp): the headboard and footboard are real boards running back to the wall (we see the face
# turned to the room's middle), the mattress top narrows toward the wall, the pillow lies ON it and the
# duvet covers the rest and drapes over the front edge. x0 / x1 are where the bed's FRONT shows on
# screen (the old flat coordinates). Returns the geometry so a room can add its own things on top.
BED_SHEET, BED_SHEET_DK = hexc('c9c2b1'), hexc('aaa293')
BED_PILLOW, BED_PILLOW_DK = hexc('d8d1bf'), hexc('b7af9c')


def _q(p_):
    return (int(round(p_[0])), int(round(p_[1])))


def persp_bed(c, x0, x1, base, head='left', head_top=70, foot_top=80, board=None, duvet=None,
              iron=False, knob=None, sheet=(BED_SHEET, BED_SHEET_DK), pillow=(BED_PILLOW, BED_PILLOW_DK),
              legs=True, rail=True, fold=True, rumples=True, hem_drop=8, low=False, bedding=None):
    from pixlib import pp, pbox
    d1 = base - 100
    s1 = (100.0 + d1) / 100.0
    wx0 = 160 + (x0 - 160) / s1
    wx1 = 160 + (x1 - 160) / s1
    T = 2 if iron else 3
    # heights (wall coords, 100 = the floor): legs 96-100, rail 91-96, mattress 85-91, duvet 84.5
    ym, ymb, yr0, yr1 = 85.0, 91.0, 91.0, 96.0
    if low:                                     # a mattress straight on the floor
        ym, ymb = 93.0, 100.0
    col, lt, out = board if board is not None else (hexc('6e4a2e'), hexc('8a5e3a'), hexc('2e1c10'))
    left_top, right_top = (head_top, foot_top) if head == 'left' else (foot_top, head_top)
    ends = []
    if not low:
        ends = [('l', wx0, wx0 + T, left_top), ('r', wx1 - T, wx1, right_top)]
    foot = pp((wx0 + wx1) / 2, 100, d1)
    c.shadow(foot[0], foot[1] + 1, (x1 - x0) / 2 + 3, 3, 110)

    def draw_board(side, bx0, bx1, top, part='back'):
        if iron:
            k_ = knob or hexc('c9a24a')
            import propkit as K_
            hi = mix(col, hexc('b4b8be'), 0.42)                         # iron catches the light: a soft grey line (it was shade(col, 1.9), which is white: a zigzag down each rail)
            for dd in ((0.5,) if part == 'back' else (d1,)):          # the post(s): a lit side and a shaded one, a brass ball on top
                a_, b_ = _q(pp(bx0 + 1, top, dd)), _q(pp(bx0 + 1, 100 if dd == d1 else ymb, dd))
                c.rect(a_[0] - 1, a_[1], a_[0], b_[1], col if dd == d1 else shade(col, 0.8))
                c.vline(a_[0] - 1, a_[1] + 1, b_[1] - 1, mix(col, hi, 0.55) if dd == d1 else shade(col, 1.05))
                K_.sphere(c, a_[0], a_[1] - 0.5, 1.9, 1.9, k_, n=5, gloss=True)
            if part != 'back':
                return
            y_lo = ym - 1
            for yy in (top + 3, y_lo):                                  # the rails, back to front
                a_, b_ = _q(pp(bx0 + 1, yy, 0.5)), _q(pp(bx0 + 1, yy, d1))
                c.line(a_[0], a_[1], b_[0], b_[1], col)
                c.line(a_[0], a_[1] - 1, b_[0], b_[1] - 1, hi)
            across = abs(pp(bx0 + 1, top, d1)[0] - pp(bx0 + 1, top, 0.5)[0])
            n_ = max(1, int(across / 2.4) - 1)                          # spindles: as many as the frame has ROOM for, seen this nearly edge-on (six closed up into a black panel)
            for k in range(1, n_ + 1):
                dd = 0.5 + (d1 - 0.5) * k / float(n_ + 1)
                a_, b_ = _q(pp(bx0 + 1, top + 3, dd)), _q(pp(bx0 + 1, y_lo, dd))
                c.line(a_[0], a_[1], b_[0], b_[1], col)
                c.put(a_[0], a_[1] + 2, hi)
            return
        f = pbox(c, bx0, top, bx1, 100, 0, d1 + 0.5, col, lt, shade(col, 0.82), out)
        # a panel moulding on the face we see
        xs = bx1 if side == 'l' else bx0
        if (side == 'l' and bx1 < 160) or (side == 'r' and bx0 > 160):
            a_, b_ = _q(pp(xs, top + 4, 3)), _q(pp(xs, top + 4, d1 - 2))
            c2, d2 = _q(pp(xs, ym - 2, 3)), _q(pp(xs, ym - 2, d1 - 2))
            c.line(a_[0], a_[1], b_[0], b_[1], lt)
            c.line(c2[0], c2[1], d2[0], d2[1], shade(col, 0.7))
            c.line(a_[0], a_[1], c2[0], c2[1], shade(col, 0.7))
            c.line(b_[0], b_[1], d2[0], d2[1], lt)

    def faces_in(side, bx0, bx1):
        return (side == 'l' and bx1 < 160) or (side == 'r' and bx0 > 160)
    for (side, bx0, bx1, top) in ends:
        if faces_in(side, bx0, bx1) or iron:
            draw_board(side, bx0, bx1, top)
    xm0, xm1 = (wx0 + T, wx1 - T) if not low else (wx0, wx1)
    if rail and not low:
        a_, b_ = _q(pp(xm0, yr0, d1)), _q(pp(xm1, yr1, d1))
        c.rect(a_[0], a_[1], b_[0], b_[1], col)
        c.hline(a_[0], b_[0], a_[1], lt)
        c.hline(a_[0], b_[0], b_[1], out)
    if legs and not low:
        for lx in (xm0 + 1, xm1 - 3):
            a_, b_ = _q(pp(lx, yr1, d1)), _q(pp(lx + 2, 100, d1))
            c.rect(a_[0], a_[1] + 1, b_[0], b_[1], out)
    sh, sh_dk = sheet
    pbox(c, xm0, ym, xm1, ymb, 0, d1, sh_dk, sh, shade(sh_dk, 0.85))
    if bedding is not None:                      # a piece that dresses its own bed (tools/art/bedding.py — the furniture library): it paints the pillow, the covers and whatever lies
        geo = {'wx0': wx0, 'wx1': wx1, 'xm0': xm0, 'xm1': xm1, 'd1': d1, 'ym': ym, 'ymb': ymb, 'head': head, 'low': low}      # on the mattress, then the board that stands in front of them
        bedding(c, geo)
        for (side, bx0, bx1, top) in ends:
            if iron:
                draw_board(side, bx0, bx1, top, 'front')
            elif not faces_in(side, bx0, bx1):
                draw_board(side, bx0, bx1, top)
        return geo
    # the pillow at the head end, lying on the mattress
    pw = 14
    px0, px1 = (xm0 + 1, xm0 + 1 + pw) if head == 'left' else (xm1 - 1 - pw, xm1 - 1)
    pc, pdk = pillow
    q = [_q(pp(px0, ym - 2, 2)), _q(pp(px1, ym - 2, 2)), _q(pp(px1, ym - 2, d1 - 2)), _q(pp(px0, ym - 2, d1 - 2))]
    c.poly(q, pc)
    c.line(q[3][0] + 1, q[3][1] + 1, q[2][0] - 1, q[2][1] + 1, pdk)          # its front, in shade
    c.line(q[0][0] + 1, q[0][1], q[1][0] - 1, q[1][1], shade(pc, 1.06))
    mid_a, mid_b = _q(pp((px0 + px1) / 2 - 3, ym - 2, d1 / 2)), _q(pp((px0 + px1) / 2 + 3, ym - 2, d1 / 2))
    c.hline(mid_a[0], mid_b[0], mid_a[1], pdk)                                # the dent
    geo = {'wx0': wx0, 'wx1': wx1, 'xm0': xm0, 'xm1': xm1, 'd1': d1, 'ym': ym, 'pillow': (px0, px1)}
    if duvet is not None:
        dc, ddk, dlt = duvet
        da, db = (px1 + 1, xm1) if head == 'left' else (xm0, px0 - 1)
        yd = ym - 0.5
        top = [_q(pp(da, yd, 0)), _q(pp(db, yd, 0)), _q(pp(db, yd, d1 + 0.6)), _q(pp(da, yd, d1 + 0.6))]
        c.poly(top, dc)
        c.line(top[0][0], top[0][1], top[1][0], top[1][1], ddk)                # tucked against the wall
        if fold:                                                               # turned down at the pillow
            fa, fb = (da, da + 5) if head == 'left' else (db - 5, db)
            fq = [_q(pp(fa, yd, 0)), _q(pp(fb, yd, 0)), _q(pp(fb, yd, d1 + 0.6)), _q(pp(fa, yd, d1 + 0.6))]
            c.poly(fq, shade(dlt, 1.06))
            e_ = fq[1] if head == 'left' else fq[0]
            e2 = fq[2] if head == 'left' else fq[3]
            c.line(e_[0], e_[1], e2[0], e2[1], ddk)
        if rumples:
            n = max(2, int((db - da) / 26))
            for k in range(n):
                rx = da + 8 + k * (db - da - 16) / max(1, n - 1) if n > 1 else da + 8
                dd = [4.0, 9.0, 6.0, 11.0, 5.0][k % 5]
                a_, b_ = _q(pp(rx, yd, dd)), _q(pp(rx + 10, yd, dd))
                c.hline(a_[0], min(b_[0], top[1][0] - 2), a_[1], dlt)
                c.hline(a_[0] + 2, min(b_[0] + 1, top[1][0] - 1), a_[1] + 1, shade(dc, 0.88))
        # the drape over the front edge, an uneven hem, darker as it turns away
        fa_, fb_ = top[3], top[2]
        hem = [0, 1, 1, 2, 1, 0, 0, 1, 2, 2, 1, 0]
        span = fb_[0] - fa_[0] + 1
        for x in range(fa_[0], fb_[0] + 1):
            k = int((x - fa_[0]) * len(hem) / max(1, span))
            hy = fa_[1] + hem_drop + hem[min(k, len(hem) - 1)]
            c.vline(x, fa_[1] + 1, hy, ddk)
            c.put(x, hy, shade(ddk, 0.8))
        c.hline(fa_[0], fb_[0], fa_[1], dc)
        c.hline(fa_[0], fb_[0], fa_[1] + 1, shade(dc, 0.92))
        for k in range(1, 5):
            fx = fa_[0] + span * k // 5
            c.vline(fx, fa_[1] + 3, fa_[1] + hem_drop - 2, shade(ddk, 0.82))
            c.vline(fx + 1, fa_[1] + 2, fa_[1] + hem_drop - 3, shade(ddk, 1.1))
        geo['duvet'] = (da, db)
    for (side, bx0, bx1, top) in ends:
        if iron:
            draw_board(side, bx0, bx1, top, 'front')
        elif not faces_in(side, bx0, bx1):
            draw_board(side, bx0, bx1, top)
    return geo


# --- SMALL THINGS WITH VOLUME (owner round 16: "the small items… little things that just look off") --
def tin(c, cx, base, r, h, body, label=None, lid=hexc('b8bcbc'), open_col=None, handle=True):
    """A tin / paint can standing on the floor: a cylinder — the lit left edge, the shadowed right,
    a label band, and its TOP seen from above (a lid with a rim, or open with the paint inside)."""
    import props3d
    props3d.tin(c, cx, base, r, h, body, label, lid, open_col, handle)


def bin_bag(c, cx, base, w, h, knot=True, split=False, seed=1):
    """A tied black bin bag slumped on the floor (the corridor's own sack, tools/art/corridor_props3d.py)."""
    import props3d
    props3d.bin_bag(c, cx, base, w, h, knot, split, seed)



# --- WALL PIECES WITH A STORY (owner round 17: "the wall decorations and photos… look meaningless and
# lacking context… the papers with red lines… look weird like conspiracy boards"). Every paper on a wall
# now SAYS something you can read at the room's scale (the 3x5 capitals), and every photo has people in
# it. Keep the words short and plain: a month, a crossed-off day, "MILK", "MISSING", "STAY INDOORS".
PAPER, PAPER_DK, INK, RED_INK = hexc('ece4cc'), hexc('b9b09a'), hexc('2a2622'), hexc('b0332a')


def pin(c, x, y, col=hexc('c0453a')):
    c.put(x, y, col)
    c.put(x + 1, y + 1, shade(col, 0.6))


def note(c, x0, y0, lines, w=None, paper=PAPER, ink=INK, fix='pin', tilt=0):
    """A paper with words: each line in the 3x5 capitals, centred; `fix` = 'pin' / 'tape' / None."""
    import wallart
    w = w or max(text3_width(t) for t in lines) + 5
    return wallart.draw_note(c, x0, y0, lines, w, paper, ink, RED_INK, fix)


def sticky(c, x0, y0, word, col=hexc('e8d45a')):
    """A square sticky note with one word on it, its bottom edge curling."""
    import wallart
    w = max(9, text3_width(word) + 4)
    return wallart.draw_sticky(c, x0, y0, word, col, INK, w)


def calendar(c, x0, y0, month='MAY', crossed=12, ringed=19, header=hexc('4a6e8a'), picture=None):
    """A wall calendar hung on a nail: a picture on the top page, the month in the band under it, a
    7-day grid with the days CROSSED OFF in red up to `crossed` — then nothing: the day it stopped —
    and one day ringed (something that never happened)."""
    w, top_h = 23, 10
    grid_y = y0 + top_h + 7
    x1, y1 = x0 + w, grid_y + 5 * 3 + 1
    c.line(x0 + w // 2, y0 - 3, x0 + 2, y0, hexc('6a6258')); c.line(x0 + w // 2, y0 - 3, x1 - 2, y0, hexc('6a6258'))
    _paper(c, x0, y0, x1, y1, PAPER)
    if picture is None:                                  # a landscape on the top page
        c.rect(x0 + 1, y0 + 1, x1 - 1, y0 + top_h, hexc('9ac0d8'))
        c.poly([(x0 + 1, y0 + top_h), (x0 + 8, y0 + 4), (x0 + 13, y0 + 8), (x0 + 17, y0 + 5), (x1 - 1, y0 + top_h)], hexc('6a8a5a'))
        c.ellipse(x1 - 5, y0 + 3, 1.5, 1.5, hexc('f0d27a'))
    else:
        picture(c, x0 + 1, y0 + 1, x1 - 1, y0 + top_h)
    c.rect(x0 + 1, y0 + top_h + 1, x1 - 1, y0 + top_h + 6, header)
    text3(c, x0 + (w - text3_width(month)) // 2 + 1, y0 + top_h + 1, month, hexc('f4efe0'))
    day = 1
    for r in range(5):
        for k in range(7):
            if day > 31:
                break
            cx, cy = x0 + 2 + k * 3, grid_y + r * 3
            if day <= crossed:
                c.put(cx, cy, RED_INK); c.put(cx + 1, cy + 1, RED_INK)
                c.put(cx + 1, cy, shade(RED_INK, 1.2)); c.put(cx, cy + 1, shade(RED_INK, 1.2))
            else:
                c.put(cx, cy, PAPER_DK)
            if day == ringed:
                for (dx, dy) in ((-1, 0), (2, 0), (0, -1), (1, -1), (0, 2), (1, 2)):
                    c.put(cx + dx, cy + dy, hexc('2a58a0'))
            day += 1
    return (x0, y0, x1, y1)


def photo(c, x0, y0, x1, y1, people, bg=hexc('9ac0d8'), ground=hexc('7a9a5a'), border=hexc('f4f0e4'), frame=None):
    """A photograph of PEOPLE (owner round 17 — pictures of nothing read as meaningless): a white
    border (or a frame), sky + ground, and a row of little figures — each (skin, hair, clothes, height)."""
    if frame is not None:
        import wallart
        wallart.frame(c, x0 - 2, y0 - 2, x1 + 2, y1 + 2, wallart.kind_for(frame), mat=None, thick=1, lip=False)
    else:
        for xx in range(x0 + 1, x1 + 2):                                                 # a snapshot: a hair of shadow
            c.put(xx, y1 + 1, hexc('000000', 60))
        for yy in range(y0 + 1, y1 + 2):
            c.put(x1 + 1, yy, hexc('000000', 46))
    c.rect(x0, y0, x1, y1, border)
    ix0, iy0, ix1, iy1 = x0 + 1, y0 + 1, x1 - 1, y1 - (3 if frame is None else 1)
    hz = iy1 - (iy1 - iy0) // 3
    for y in range(iy0, hz):                                                   # the sky pales toward the horizon
        c.hline(ix0, ix1, y, shade(bg, 0.94 + 0.16 * (y - iy0) / float(max(1, hz - iy0))))
    c.hline(ix0, ix1, hz - 1, shade(ground, 0.78))                             # a hedge along it
    for y in range(hz, iy1 + 1):
        c.hline(ix0, ix1, y, shade(ground, 1.10 - 0.22 * (y - hz) / float(max(1, iy1 - hz))))
    n = len(people)
    span = ix1 - ix0
    for i, (skin, hair, cloth, hgt) in enumerate(people):
        px = ix0 + int(span * (i + 1) / (n + 1))
        base = iy1 - 1
        top = base - hgt
        c.hline(px, px + 2, base + 1, shade(ground, 0.62))                     # the shade at their feet
        for x, t in ((px - 1, 1.16), (px, 1.0), (px + 1, 0.74)):               # the body: lit, front, turned away (narrower at the neck for anyone tall enough to have shoulders)
            c.vline(x, top + 3, base, shade(cloth, t))
        if hgt >= 9:
            c.put(px - 2, top + 5, shade(cloth, 1.1)); c.put(px + 2, top + 5, shade(cloth, 0.66)); c.vline(px - 2, top + 5, top + 7, shade(cloth, 1.08)); c.vline(px + 2, top + 5, top + 7, shade(cloth, 0.62))
            c.put(px - 2, top + 8, shade(skin, 0.96)); c.put(px + 2, top + 8, shade(skin, 0.74))
            c.vline(px, base - 2, base, shade(cloth, 0.62))
        c.rect(px - 1, top, px + 1, top + 2, skin); c.put(px + 1, top + 2, shade(skin, 0.76)); c.put(px + 1, top + 1, shade(skin, 0.84))
        c.hline(px - 1, px + 1, top, hair); c.put(px - 1, top, shade(hair, 1.3))
        c.put(px - 1, top + 1, hair)
    return (x0, y0, x1, y1)


def portrait(c, x0, y0, x1, y1, sitter='man', bg=None, coat=None, skin=None, hair=None, frame=None, nth=0):
    """A head-and-shoulders portrait someone sat for: the furniture library's own painter (tools/art/portrait_gallery.py - a face with planes to it, a coat with its lit shoulder, a studio backdrop),
    so a painted room's grandfather and a planned room's are the same hand (round 59: these were the flat figures the owner likened to a cartoon in round 49f). `sitter` = 'man', 'woman', 'girl', 'old'
    (an old man) or 'old_woman'; `nth` picks another of the same. bg / coat / skin / hair are accepted for the old callers and not used: the gallery decides."""
    import portrait_gallery as PG
    import wallart
    spec = dict(PG.SPECS[PG.pick({'old': 'old_man'}.get(sitter, sitter), 'oil', nth)], kind='oil')
    if frame is not None:
        wallart.frame(c, x0 - 2, y0 - 2, x1 + 2, y1 + 2, wallart.kind_for(frame), mat=None, thick=1, lip=True)
    PG.paint(c, x0, y0, x1, y1, spec)
    wallart.glint(c, (x0, y0, x1, y1))
    return (x0, y0, x1, y1)


def _stain(c, lobes, col, rng, line, up=False, rail=None, runs=0):
    """The one way damp is drawn on a wall (round 59; it was see-through ovals, which come out spiky at this size): the union of a few rounded `lobes` (cx, rx, reach) hanging from row `line` (the ceiling),
    or standing on it (`up`: rising from the skirting); a 1 px TIDE MARK where it dried, a fainter, broken, older mark inside it, `runs` weeping from its lowest points. `rail` = the rows of a wooden rail
    that stands proud of the wall and stays dry."""
    def mask(shrink):
        out = set()
        for (cx, rx, reach) in lobes:
            rx_, ry_ = rx - shrink, reach - shrink
            if rx_ < 1 or ry_ < 1:
                continue
            for k in range(int(ry_) + 1):
                for x in range(int(cx - rx_) - 1, int(cx + rx_) + 2):
                    if ((x - cx) / float(rx_)) ** 2 + ((k + 0.5) / float(ry_)) ** 2 <= 1.0:
                        out.add((x, line - k if up else line + k))
        return set(p for p in out if sum(((p[0] + dx, p[1] + dy) in out) for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 2)      # no lone pixels at a lobe's tip

    beyond = 1 if up else -1                                                 # the row past the line the damp comes from: not an edge
    def rim(m):
        return set((x, y) for (x, y) in m if any(((x + dx, y + dy) not in m) and y + dy != line + beyond for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1))))

    dry = set(range(rail[0], rail[1] + 1)) if rail else set()
    body = mask(0)
    if not body:
        return
    edge, old = rim(body), rim(mask(3))
    tide = shade(col, 0.72)
    reach = float(max(abs(p[1] - line) for p in body) or 1)
    for (x, y) in sorted(body):
        if y in dry:
            continue
        if (x, y) in edge:
            c.put(x, y, tide[:3] + (104 + 22 * ((x * 5 + y * 3) % 3 == 0),))
        elif (x, y) in old and (x * 7 + y * 11) % 5:
            c.put(x, y, tide[:3] + (62,))
        else:
            c.put(x, y, col[:3] + (int(40 + 26 * (1.0 - abs(y - line) / reach) + 12 * ((x * 3 + y * 7) % 7 == 0)),))
    low = {}
    for (x, y) in edge:
        low[x] = max(low.get(x, -1), y)
    done = []
    for x in sorted(low, key=lambda k: (-low[k], k)):                         # a run weeps from the lowest points of the edge; a second is far off and much shorter (two alike read as legs)
        if len(done) >= runs:
            break
        if all(abs(x - d) > 12 for d in done):
            ln = rng.randrange(6, 11) if not done else rng.randrange(2, 4)
            done.append(x)
            for k in range(ln):
                if low[x] + 1 + k not in dry:
                    c.put(x, low[x] + 1 + k, tide[:3] + (int(112 * (1 - k / float(ln)) + 18),))


def ceiling_damp(c, x0, x1, depth, col, seed=1, rail=None, runs=1, top=6):
    """Damp come through from the flat above: it hangs from the ceiling line in soft lobes between x0 and x1, `depth` rows at its deepest."""
    import random as _r
    rng = _r.Random(seed)
    w = x1 - x0
    mid = x0 + w * (0.4 + 0.2 * rng.random())
    lobes = [(mid, w * 0.27, depth), (x0 + w * 0.21, w * 0.21, depth * (0.5 + 0.22 * rng.random())), (x1 - w * 0.2, w * 0.2, depth * (0.42 + 0.22 * rng.random()))]
    if w > 30:
        lobes.append((mid + w * (0.2 if rng.random() < 0.5 else -0.2), w * 0.14, depth * (0.74 + 0.14 * rng.random())))
    _stain(c, lobes, col, rng, top, rail=rail, runs=runs)


def rising_damp(c, x0, x1, height, col, seed=1, base=93):
    """Damp drawn up out of the floor: it stands on the skirting in soft lobes between x0 and x1, with the same tide mark."""
    import random as _r
    rng = _r.Random(seed)
    w = x1 - x0
    lobes = [(x0 + w * (0.4 + 0.2 * rng.random()), w * 0.3, height), (x0 + w * 0.22, w * 0.22, height * (0.5 + 0.25 * rng.random())), (x1 - w * 0.22, w * 0.22, height * (0.45 + 0.25 * rng.random()))]
    _stain(c, lobes, col, rng, base, up=True)


def grease(c, cx, cy, rx, ry, col):
    """Cooking grease on a wall or a splashback: a yellowed bloom with no edge to it (it thins out in the dither), a few spots thrown wider."""
    bayer = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            d = ((x - cx) / float(rx)) ** 2 + ((y - cy) / float(ry)) ** 2
            if d < 1.0 and (1.0 - d) * 1.25 > (bayer[y % 4][x % 4] + 0.5) / 16.0:
                c.put(x, y, col[:3] + (int(56 + 40 * (1.0 - d)),))
    for (dx, dy) in ((-1.05, -0.5), (0.9, -0.75), (1.12, 0.2), (-0.85, 0.85), (0.35, -1.2), (-0.4, 1.15)):
        c.put(int(cx + dx * rx), int(cy + dy * ry), col[:3] + (120,))


def floor_stain(c, cx, cy, rx, ry, col, seed=1, alpha=(120, 80), spots=3):
    """A dried spill on a floor, a rug or a mattress: an irregular tide-line with an unbroken darker rim, a paler middle, a few spots flicked out beyond the edge. `alpha` = the rim's
    and the middle's. One drawing for the painted rooms and the laid-out stain (furn_floor.py)."""
    import math as _m
    import random as _r
    rng = _r.Random(seed)
    ph = [rng.random() * 6.28 for _ in range(3)]

    def r_at(x, y):
        u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
        th = _m.atan2(v, u)
        return _m.sqrt(u * u + v * v) / (1.0 + 0.16 * _m.sin(2 * th + ph[0]) + 0.10 * _m.sin(3 * th + ph[1]) + 0.05 * _m.sin(5 * th + ph[2]))
    with flat_piece(c):
        ys, xs = range(int(_m.floor(cy - ry * 1.3)) - 1, int(cy + ry * 1.3) + 2), range(int(_m.floor(cx - rx * 1.3)) - 1, int(cx + rx * 1.3) + 2)
        wet = {(x, y): r_at(x, y) for y in ys for x in xs if r_at(x, y) <= 1.0}
        for ((x, y), r) in sorted(wet.items()):
            if r > 0.82 or any((x + dx, y + dy) not in wet for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                c.put(x, y, shade(col, 0.8 if rng.random() < 0.18 else 0.62)[:3] + (alpha[0],))           # the dried rim
            else:
                q = mix(shade(col, 0.92), shade(col, 1.18), 1.0 - r) if rng.random() > 0.12 else shade(col, 0.85)
                c.put(x, y, tuple(q[:3]) + (alpha[1],))
        for _ in range(spots):
            a = rng.random() * 6.28
            k = 1.12 + 0.18 * rng.random()
            c.put(int(round(cx + _m.cos(a) * rx * k)), int(round(cy + _m.sin(a) * ry * k)), shade(col, 0.7)[:3] + (alpha[0],))


# --- THINGS STANDING ON A SET-BACK PIECE'S TOP, in the same perspective as the piece (owner round 38: "the computer
# is too flat") ----------------------------------------------------------------------------------------------------
def top_projector(shift):
    """Points ON a set-back piece's top surface, matching pixlib.setback exactly: the piece's flat drawing is moved DOWN
    by `shift` (its front plane, x unchanged) and everything behind it converges on the vanishing point (160, 0) so its
    back lands on the seam. P(x, y, u): flat wall coords (x, y), u = 0 at the front lip .. 1 at the wall -> art pixel."""
    import pixlib as PX
    k0 = PX.SEAM_Y / float(PX.SEAM_Y + shift)

    def P(x, y, u):
        k = 1.0 - u * (1.0 - k0)
        return (int(round(160 + (x - 160) * k)), int(round((y + shift) * k)))
    return P


def box_on_top(c, P, x0, y0, x1, y1, uf, ub, front, top, side, out):
    """A box standing on a top surface: x0..x1 wide, y0 (its top) .. y1 (its base) in flat coords, from depth uf (nearer)
    to ub (further). Left of the vanishing point its right side shows, right of it its left side, across it neither."""
    fl, fr, fbl, fbr = P(x0, y0, uf), P(x1, y0, uf), P(x0, y1, uf), P(x1, y1, uf)
    bl, br, bbl, bbr = P(x0, y0, ub), P(x1, y0, ub), P(x0, y1, ub), P(x1, y1, ub)
    if x1 <= 160:
        c.poly([br, fr, fbr, bbr], side)
    elif x0 >= 160:
        c.poly([bl, fl, fbl, bbl], side)
    c.poly([bl, br, fr, fl], top)
    c.rect(fl[0], fl[1], fbr[0], fbr[1], front)
    if out is not None:
        c.line(bl[0], bl[1], br[0], br[1], out); c.line(fl[0], fl[1], bl[0], bl[1], out)
        c.line(fr[0], fr[1], br[0], br[1], out)
        if x1 <= 160:
            c.line(br[0], br[1], bbr[0], bbr[1], out); c.line(bbr[0], bbr[1], fbr[0], fbr[1], out)
        elif x0 >= 160:
            c.line(bl[0], bl[1], bbl[0], bbl[1], out); c.line(bbl[0], bbl[1], fbl[0], fbl[1], out)
        c.hline(fl[0], fr[0], fl[1], out); c.hline(fbl[0], fbr[0], fbl[1], out)
        c.vline(fl[0], fl[1], fbl[1], out); c.vline(fr[0], fr[1], fbr[1], out)
    return {'fl': fl, 'fr': fr, 'fbl': fbl, 'fbr': fbr, 'bl': bl, 'br': br}


def crt_on_top(c, shift, cx, top, with_can=True, opens=None):
    """An old beige CRT computer standing on a desk whose top is at flat y `top` (a set-back piece moved forward by
    `shift`): a slab keyboard with rows of keys at the front lip, a swivel foot, the bezel with the tube housing LOFTED
    away behind it (the back face smaller and set up and to the right, the way the desk's own sides converge, so the
    top and right flank of the housing show), a recessed screen with a lit text prompt and a blinking cursor, a power
    light and a floppy slot — and optionally a can beside it."""
    import pixlib as PX
    P = top_projector(shift)
    beige, beige_lt, beige_dk, edge = hexc('cfc8b6'), hexc('e2dccb'), hexc('a49d8c'), hexc('5e5a50')
    c.shadow(cx + 2, top + shift * 0.7, 16, 2.2, 90)
    kb = box_on_top(c, P, cx - 11, top - 1, cx + 11, top, 0.06, 0.34, hexc('b9b3a2'), hexc('dcd6c6'), hexc('8e8878'), edge)
    for r_ in range(3):                                                                        # rows of keys on the sloping top
        t = (r_ + 0.8) / 3.6
        ya = kb['fl'][1] + (kb['bl'][1] - kb['fl'][1]) * t
        xa = kb['fl'][0] + (kb['bl'][0] - kb['fl'][0]) * t + 2
        xb = kb['fr'][0] + (kb['br'][0] - kb['fr'][0]) * t - 2
        for x in range(int(round(xa)), int(round(xb)) + 1):
            if (x + r_) % 2 == 0:
                c.put(x, int(round(ya)), hexc('8e8878'))
    box_on_top(c, P, cx - 6, top - 3, cx + 6, top, 0.44, 0.72, hexc('a9a496'), hexc('c2bdae'), hexc('7e7a6c'), edge)   # the foot
    (fx0, fy0), (fx1, fy1) = P(cx - 11, top - 21, 0.42), P(cx + 11, top - 3, 0.42)
    bw, bh, ox, oy = 7, 6, 6, -5                                    # half width / half height of the back face, its offset
    mx, my = (fx0 + fx1) // 2 + ox, (fy0 + fy1) // 2 + oy
    bx0, bx1, by0, by1 = mx - bw, mx + bw, my - bh, my + bh
    c.poly([(fx1, fy0), (bx1, by0), (bx1, by1), (fx1, fy1)], beige_dk)                       # the right flank
    c.poly([(fx0, fy0), (fx1, fy0), (bx1, by0), (bx0, by0)], beige_lt)                      # the top
    c.line(fx0, fy0, bx0, by0, edge); c.line(fx1, fy0, bx1, by0, edge); c.line(bx0, by0, bx1, by0, edge)
    c.line(bx1, by0, bx1, by1, edge); c.line(bx1, by1, fx1, fy1, edge)
    for k in range(5):                                              # cooling slots across the top and down the flank
        t = (k + 1) / 6.0
        c.put(int(round(fx0 + (bx0 - fx0) * 0.5 + (fx1 - fx0) * t * 0.55)), int(round(fy0 + (by0 - fy0) * 0.5)), edge)
    for k in range(3):
        xx = int(round(fx1 + (bx1 - fx1) * 0.55))
        c.hline(xx - 1, xx + 1, int(round(fy0 + (fy1 - fy0) * (0.25 + 0.2 * k))), shade(beige_dk, 0.7))
    c.rect(fx0, fy0, fx1, fy1, beige)                                                         # the bezel's front face
    c.hline(fx0, fx1, fy0, beige_lt); c.vline(fx0, fy0, fy1, beige_lt)
    c.hline(fx0, fx1, fy1, beige_dk); c.vline(fx1, fy0, fy1, beige_dk)
    c.hline(fx0, fx1, fy0, edge); c.hline(fx0, fx1, fy1, edge); c.vline(fx0, fy0, fy1, edge); c.vline(fx1, fy0, fy1, edge)
    (sx0, sy0), (sx1, sy1) = P(cx - 8, top - 17.5, 0.42), P(cx + 8, top - 6.5, 0.42)
    c.rect(sx0 - 1, sy0 - 1, sx1 + 1, sy1 + 1, hexc('4a463e'))                               # the recess
    c.rect(sx0, sy0, sx1, sy1, hexc('1c2824'))
    c.hline(sx0, sx1, sy0, hexc('0e1614')); c.vline(sx0, sy0, sy1, hexc('0e1614'))            # shadow inside the lip
    for (ly, lw) in ((sy0 + 3, 9), (sy0 + 5, 5), (sy0 + 7, 8)):                              # a few lines of text,
        c.hline(sx0 + 2, min(sx1 - 2, sx0 + 2 + lw), ly, hexc('4e8a5a'))
    if opens:                                                       # (the anchor whose search puts the screen out)
        PX.opens(opens, sx0, sy0, sx1, sy1)
    c.hline(sx0 + 2, sx0 + 4, sy0 + 9, hexc('7ac08a'))                                       # the prompt,
    PX.anim(sx0 + 6, sy0 + 9, 'blink', color='9ae0aa', w=2, h=1)                             # the cursor waiting
    c.put(sx0 + 1, sy0 + 1, hexc('5a7a6a')); c.put(sx0 + 2, sy0 + 1, hexc('4a6a5a')); c.put(sx0 + 1, sy0 + 2, hexc('4a6a5a'))   # glass glare
    c.put(sx1 - 2, sy1 + 2, hexc('5ac85a'))                                                   # the power light
    c.hline(sx0 + 1, sx0 + 7, sy1 + 2, beige_dk)                                              # the floppy slot
    if with_can:
        cc = box_on_top(c, P, cx + 14, top - 6, cx + 17, top, 0.36, 0.5, hexc('b0453a'), hexc('d8887a'), hexc('7a2a22'), hexc('4a1a14'))
        c.hline(cc['fl'][0] + 1, cc['fr'][0] - 1, cc['fl'][1] + 2, hexc('e8e2d0'))

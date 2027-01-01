#!/usr/bin/env python3
"""JOE'S SPRITE SHEET (owner 2026-12-03: "put that on a viable sprite sheet after a final quality check, then we can begin to work on an animation sprite sheet for idle: a slight move up and down with blinking").
Builds, from the finished grid (`joe_clean.refined()`), every file an animation pass needs:

  native_left.png    18 x 46, exactly as drawn (facing LEFT, like the reference)        <- hand this to an outside pixel-animation service
  native_right.png   18 x 46, mirrored to face RIGHT (the game's own facing; it flips for left)
  cell.png           108 x 108: the still in the GAME'S cell (x1.5, nearest-neighbour: 69 px tall, the current Joe is 67; hips on the centre column 54, the lowest foot pixel on the bottom row 107, transparent)
  idle_native.png    the idle strip at native size (8 frames of 18 x 46, facing right)
  idle.png           the idle strip in game cells (8 frames of 108 x 108)
  idle_preview.png   the idle strip enlarged on grey for a look (not a game asset)
  palette.hex        the 20 colours, one hex per line, in the grid's letter order
  idle.json          the frame order and suggested timing

    python3 tools/art/joe_sheet.py [portrait|reference]   writes assets/players/joe_v2/ (NOT the files the game loads: assets/players/joe/); default = Joe's portrait colours

THE IDLE (first try): the head, torso and hem sink ONE native pixel (1-2 px in the cell) over the fixed pelvis and legs for the exhale and come back for the inhale; the blink is the eyes' top row
closing (a thin line) on one frame. The cycle is 8 frames: 4 up (the last blinks), 4 down."""
import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import joe_clean as J
import joe_tidy as JT

OUT = os.path.abspath(os.path.join(HERE, '..', '..', 'assets', 'players', 'joe_v2'))
CELL = 108
SCALE = 1.75           # (owner 2026-12-03, from the phone: 1.5 made Joe look like a child beside the doors; his head top should reach the top of the flat-number plate -> about 80 px tall. 2.0 (92 px) was too tall.)
                       # rest of the game's art is drawn too (the old rig draws a design pixel at 1.5 px: blocks alternate 1 and 2 px wide). `python3 tools/art/joe_sheet.py` always writes x1.5.
LEGS_MID = 9.5            # native x (pixel edges) of the middle of the two legs: it lands on the cell's hip column
HIP_COL = 54
EYE_TOP_ROW = 5           # the top row of the two black eye blocks (cols 4-5 and 8-9): a blink makes it skin


def blank(w, h):
    return Image.new('RGBA', (w, h), (0, 0, 0, 0))


def native(rows):
    h, w = len(rows), len(rows[0])
    im = blank(w, h)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            c = J.PAL.get(ch)
            if c is not None:
                im.putpixel((x, y), c + (255,))
    return im


def flip(im):
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def to_cell(im_right):
    """The native frame (facing right) in the game's 108 x 108 cell."""
    w, h = im_right.size
    big = im_right.resize((int(round(w * SCALE)), int(round(h * SCALE))), Image.NEAREST)
    cell = blank(CELL, CELL)
    ox = int(round(HIP_COL - (w - LEGS_MID) * SCALE))        # the mirrored leg midpoint lands on the hip column
    oy = CELL - big.height                                   # the lowest row of the boots is the cell's bottom row
    cell.alpha_composite(big, (ox, oy))
    return JT.tidy(cell)


# ---- the idle ---------------------------------------------------------------------------------------------------------------------------------------
def sink(rows, n=1):
    """The head, torso and hem (rows 0-31, down to the belt) drop n pixels over the fixed pelvis and legs: the belt and the hem's flare overlap the top of the jeans."""
    h, w = len(rows), len(rows[0])
    top = rows[:32]
    out = list(rows)
    for r in range(0, 32 + n):
        out[r] = '.' * w
    for r, row in enumerate(top):
        tr = r + n
        base = out[tr] if tr < 32 + n and tr < h else rows[tr]
        if tr >= 32:
            base = rows[tr]
        merged = ''.join(a if a != '.' else b for a, b in zip(row, base))
        out[tr] = merged
    return out


def blink(rows, eye_row):
    g = [list(r) for r in rows]
    for c in (4, 5):
        g[eye_row][c] = 'i'            # the left eye's top row becomes the skin shade beside it
    for c in (8, 9):
        g[eye_row][c] = 'k'            # the right eye's top row becomes the face's light skin
    return [''.join(r) for r in g]


def idle_grids():
    up = J.refined()
    down = sink(up, 1)
    up_blink = blink(up, EYE_TOP_ROW)
    return [('up', up), ('up', up), ('up', up), ('up_blink', up_blink), ('down', down), ('down', down), ('down', down), ('down', down)]


def strip(frames, w, h):
    s = blank(w * len(frames), h)
    for i, f in enumerate(frames):
        s.alpha_composite(f, (i * w, 0))
    return s


def write_all(palette='portrait'):
    J.use_palette(palette)                                   # 'portrait' (Joe's real colours: the default) or 'reference' (the mustard / grey test colours)
    os.makedirs(OUT, exist_ok=True)
    rows = J.refined()
    nl = native(rows)
    nr = flip(nl)
    nl.save(os.path.join(OUT, 'native_left.png'))
    nr.save(os.path.join(OUT, 'native_right.png'))
    to_cell(nr).save(os.path.join(OUT, 'cell.png'))
    grids = idle_grids()
    natives = [flip(native(g)) for _, g in grids]
    cells = [to_cell(n) for n in natives]
    w, h = natives[0].size
    strip(natives, w, h).save(os.path.join(OUT, 'idle_native.png'))
    strip(cells, CELL, CELL).save(os.path.join(OUT, 'idle.png'))
    prev = strip(cells, CELL, CELL)
    bg = Image.new('RGBA', prev.size, (122, 122, 122, 255))
    bg.alpha_composite(prev)
    bg.resize((prev.width * 2 // 2, prev.height), Image.NEAREST).save(os.path.join(OUT, 'idle_preview.png'))
    with open(os.path.join(OUT, 'palette.hex'), 'w') as fh:
        for k in sorted(J.PAL):
            if J.PAL[k] is not None:
                fh.write('%02x%02x%02x\n' % J.PAL[k])
    json.dump({
        'frames': [n for n, _ in grids], 'native_size': [w, h], 'cell': [CELL, CELL], 'scale': SCALE, 'hip_column': HIP_COL, 'facing': 'right',
        'suggested_ms': [330, 330, 330, 130, 330, 330, 330, 330],
        'note': 'up = standing; down = head, torso and hem one native pixel lower over fixed legs; up_blink = the eyes closed to a line. 8 frames, ~2.4 s per cycle.',
    }, open(os.path.join(OUT, 'idle.json'), 'w'), indent=1)
    return OUT, len(cells)


if __name__ == '__main__':
    out, n = write_all(sys.argv[1] if len(sys.argv) > 1 else 'portrait')
    print("wrote %d idle frames and the stills to %s" % (n, out))

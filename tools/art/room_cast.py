"""THE SHADOWS A PAINTED ROOM'S FURNITURE THROWS (round 59; owner 2026-12-23: "make sure our backgrounds have that good depth again").

In a planned flat every piece is its own sprite, so scripts/room_depth.gd throws each one's shadow on the wall and puts a dark strip under its feet. A BAKED module (the tutorial's flats, the
breach rooms, the gun-cabinet lodge) is one picture, and had neither: the first rooms a new player sees were the flattest in the building. Its shadows are worked out HERE, while
pixlib.finish_module still holds the picture and the bare room it was drawn on, and exported as one thin layer, assets/rooms/<name>_cast.png: black, its alpha the shadow. The art itself is not
changed by a pixel; room_depth.gd lays the layer over it, under the opened drawers, the window and everybody.

The layer is a sheet of module-sized cells: a row per run (1, 2, 3 - the furniture can change and the afternoon's low sun throws further), and across it the light on the LEFT, in the MIDDLE (a ceiling
lamp, by night) and on the RIGHT, and for a room that can have a balcony the same three again without the furniture of the balcony strip. The numbers are room_depth.gd's own (CAST, CAST_SPAN, CAST_LEN_BY_RUN, CAST_ALPHA_BY_RUN, the SEAM_ four): a
painted room and a planned one must read as the same building. `--check` (in the gate) holds them equal and every sheet present.

    python3 tools/art/room_cast.py --check
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

SEAM = 100                                       # pixlib.SEAM_Y / room_depth.SEAM_ROW
H = 144
# [dx, dy, alpha] per kind of piece: a core and a longer, fainter edge (room_depth.CAST "wall" and "decor")
STANDS = [(4.0, 1.0, 0.26), (7.0, 2.0, 0.12)]
HANGS = [(2.0, 2.0, 0.26), (3.0, 3.0, 0.10)]
SPAN = 64.0
LEN_BY_RUN = {1: 1.0, 2: 1.5, 3: 1.0}
ALPHA_BY_RUN = {1: 1.0, 2: 1.1, 3: 0.9}
BAND = 0.028
SEAM_UP, SEAM_UP_AO, SEAM_DOWN, SEAM_DOWN_AO = 14.0, 0.13, 10.0, 0.24       # the line where the wall meets the floor, darker on both sides of it (room_depth.gd's DepthSeam), only where it is bare
CONTACT = {-2: 0.10, -1: 0.21, 0: 0.32, 1: 0.32, 2: 0.21, 3: 0.10}     # the strip under what touches the floor, by rows from its foot row (ground_shadow.gd CORE / MID / RIM at contact()'s 0.95): as dark as that and
                                                 # no darker, whatever soft shadow was painted there already
SHADES = ((20, 14, 12), (0, 0, 0))               # what a soft shadow is painted with (Canvas.shadow; the hair of shadow beside a pinned sheet)
SHADE_TOL = 3
FEET_NEAR = 34                                   # a column's lowest pixel is a FOOT when nothing of the same thing within this many columns stands lower (a table's apron is not one)
FEET_ROWS = 5                                    # ...by more than this (a chair's back feet, a counter's plinth beside a bag that lies nearer us, are feet too, each on its own row)
LEG_GAP = 64                                     # the strip runs on between two feet this close (a bed's legs, a chair's)
SPECK = 14
WALL_PX, FOOT_PX = (250, 4000), (500, 4000)        # what a cell of the sheet must hold (measured: 465-2183 px thrown on the wall, 816-2192 dark on the floor): an empty one, or one that shades the whole room, is a fault
HOLE = 400                                       # a patch of wall this small shut in on every side belongs to the thing round it (the dark back of a shelf, the wall inside a picture's cord)


def _dimmed(p, b):
    """How much of `b` is left where `p` is `b` under a soft painted shadow (1.0 = `b` itself), or None where `p` is something else."""
    if p == b:
        return 1.0
    for sh in SHADES:
        depth = sum(b[:3]) - sum(sh)
        if depth < 12:
            continue
        a = (sum(b[:3]) - sum(p[:3])) / float(depth)
        if 0.0 <= a <= 0.75 and all(abs(p[i] - (b[i] + (sh[i] - b[i]) * a)) <= SHADE_TOL for i in range(3)):
            return 1.0 - a
    return None


def _things(img, bare, flats, marks):
    """What stands (1) or hangs (2) at each pixel of the room (0 = nothing), in module space; the label of every pixel's own thing; what is not bare wall or floor; and how much a soft shadow painted
    there already leaves of it. Arrays [x][y]. `flats` / `marks`: {(x, y): colour} of the rugs and of the stains on the wall, as they were laid - a sofa on the rug covers both."""
    import numpy as np
    import nest
    w = img.width
    _bare, flat, _clear = nest._masks(img, bare, flats)
    p, b = img.load(), bare.load()
    solid = [[False] * H for _ in range(w)]
    left = np.ones((w, H))
    for x in range(w):
        for y in range(H):
            if p[x, y] == b[x, y] or marks.get((x, y)) == p[x, y]:
                continue
            k = _dimmed(p[x, y], flats[(x, y)]) if (x, y) in flats else None
            if k is None:
                k = _dimmed(p[x, y], b[x, y])
            if k is not None:
                left[x][y] = k
            elif not (y >= SEAM and flat[x][y]):
                solid[x][y] = True
    seen = [[False] * H for _ in range(w)]
    for x0 in range(w):
        for y0 in range(H):
            if solid[x0][y0] or seen[x0][y0]:
                continue
            seen[x0][y0] = True
            stack, patch, edge = [(x0, y0)], [], False
            while stack:
                x, y = stack.pop()
                patch.append((x, y))
                edge = edge or x in (0, w - 1) or y in (0, H - 1)
                for (q, r) in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= q < w and 0 <= r < H and not solid[q][r] and not seen[q][r]:
                        seen[q][r] = True
                        stack.append((q, r))
            if not edge and len(patch) <= HOLE and max(c[1] for c in patch) < SEAM + 4:       # (never the floor seen between a table's legs)
                for (x, y) in patch:
                    solid[x][y] = True
    kind = [[0] * H for _ in range(w)]
    label = [[0] * H for _ in range(w)]
    n = 0
    for x0 in range(w):
        for y0 in range(H):
            if not solid[x0][y0] or label[x0][y0]:
                continue
            n += 1
            label[x0][y0] = n
            stack, comp = [(x0, y0)], []
            while stack:
                x, y = stack.pop()
                comp.append((x, y))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        q, r = x + dx, y + dy
                        if 0 <= q < w and 0 <= r < H and solid[q][r] and not label[q][r]:
                            label[q][r] = n
                            stack.append((q, r))
            top, low = min(c[1] for c in comp), max(c[1] for c in comp)
            if len(comp) < SPECK or (top <= 3 and low < 60):         # a speck; a lamp hanging from the ceiling, which is nowhere near the wall
                continue
            for (x, y) in comp:
                kind[x][y] = 2 if low < SEAM - 4 else 1
    return np.array(kind), label, np.array(solid), left


def _cast(kind, solid, light_x, run):
    """The alpha of every bare wall pixel [x][y]: each thing's own silhouette laid on the wall again, pushed away from the light - twice, a core and a longer, fainter edge (room_depth._cast_shadows)."""
    import numpy as np
    w = kind.shape[0]
    xs, ys = np.meshgrid(np.arange(w), np.arange(H), indexing='ij')
    k = np.clip((xs - light_x) / SPAN, -1.0, 1.0)                        # which way, and how far: straight under the light a shadow only drops
    keep = np.ones((w, H))
    for cls, spec in ((1, STANDS), (2, HANGS)):
        for (sx, sy, a) in spec:
            q, r = np.rint(xs - sx * LEN_BY_RUN[run] * k).astype(int), ys - int(sy)
            hit = (q >= 0) & (q < w) & (r >= 0) & (kind[np.clip(q, 0, w - 1), np.clip(r, 0, H - 1)] == cls)
            keep = np.where(hit, keep * (1.0 - min(0.6, a * ALPHA_BY_RUN[run])), keep)
    out = 1.0 - keep
    out[solid] = 0.0
    out[:, :4] = 0.0
    out[:, SEAM:] = 0.0
    return out


def _contact(kind, label, solid, left):
    """The alpha of the floor's pixels [x][y]: the dark strip along the feet of whatever stands on it."""
    import numpy as np
    w = kind.shape[0]
    low = {}
    for x in range(w):
        for y in range(H - 2, SEAM, -1):
            if kind[x][y] == 1:
                low[x] = y
                break
    feet = {}
    for x, y in low.items():
        me = label[x][y]
        base = max(low[q] for q in range(x - FEET_NEAR, x + FEET_NEAR + 1) if q in low and label[q][low[q]] == me)
        if y >= base - FEET_ROWS:
            feet[x] = y
    out = np.zeros((w, H))
    xs = sorted(feet)
    i = 0
    while i < len(xs):
        j = i
        while j + 1 < len(xs) and xs[j + 1] - xs[j] <= LEG_GAP and abs(feet[xs[j + 1]] - feet[xs[j]]) <= FEET_ROWS and label[xs[j + 1]][feet[xs[j + 1]]] == label[xs[i]][feet[xs[i]]]:
            j += 1
        if xs[j] - xs[i] >= 3:
            run = xs[i:j + 1]
            rows = np.rint(np.interp(np.arange(run[0] - 2, run[-1] + 3), run, [feet[q] for q in run])).astype(int)       # every foot on its own row, and a straight line from one leg to the next
            for x, base in zip(range(run[0] - 2, run[-1] + 3), rows):
                edge = min(x - (run[0] - 2), run[-1] + 2 - x)
                for r, a in CONTACT.items():
                    y = int(base) + r
                    if 0 <= x < w and SEAM <= y < H and not solid[x][y]:
                        out[x][y] = max(out[x][y], 1.0 - (1.0 - a * min(1.0, (edge + 1) / 3.0)) / left[x][y])
        i = j + 1
    return out


def _seam():
    """room_depth.seam_at: the dark of each picture row, for the line where the wall meets the floor."""
    def smooth(t):
        t = max(0.0, min(1.0, t))
        return t * t * (3.0 - 2.0 * t)
    rows = []
    for y in range(H):
        a = SEAM_UP_AO * smooth(1.0 - (SEAM - y) / SEAM_UP) if y < SEAM else SEAM_DOWN_AO * (1.0 - smooth((y - SEAM) / SEAM_DOWN))
        rows.append(int(a / BAND + 0.5) * BAND)
    return rows


def lights(w, inset):
    """Where the light can stand, across a module `w` wide: a window on its left, a lamp in the middle, a window on its right (room_depth.gd takes the nearest)."""
    return (float(inset), w * 0.5, float(w - inset))


def write(name, looks, bare, inset, root):
    """`looks`: {run: (full, main or None, flats, marks)} in module space; `inset`: how far in from its wall a window's light falls."""
    import numpy as np
    from PIL import Image
    w = bare.width
    where = lights(w, inset)
    pictures = 2 if looks[1][1] is not None else 1
    sheet = Image.new('RGBA', (w * len(where) * pictures, H * 3), (0, 0, 0, 0))
    done = {}
    for run in (1, 2, 3):
        full, main, flats, marks = looks[run]
        for n, img in enumerate((full, main)[:pictures]):
            if id(img) not in done:
                done[id(img)] = _things(img, bare, flats, marks)
            kind, label, solid, left = done[id(img)]
            under = (1.0 - _contact(kind, label, solid, left)) * (1.0 - np.where(solid, 0.0, np.array(_seam())[None, :]))
            for c, x in enumerate(where):
                a = np.rint((1.0 - (1.0 - _cast(kind, solid, x, run)) * under) * 255).astype('uint8').T
                cell = Image.new('RGBA', (w, H), (0, 0, 0, 0))
                cell.putalpha(Image.fromarray(a))
                sheet.paste(cell, (w * (n * len(where) + c), H * (run - 1)))
    from PIL.PngImagePlugin import PngInfo
    info = PngInfo()
    info.add_text('art', _digest(looks[1][0]))                       # which picture these are the shadows of: --check fails a room redrawn without them
    sheet.save(os.path.join(root, 'assets', 'rooms', name + '_cast.png'), optimize=True, pnginfo=info)


def _digest(img):
    import hashlib
    return hashlib.md5(img.convert('RGBA').tobytes()).hexdigest()


def check(root):
    src = open(os.path.join(root, 'scripts', 'room_depth.gd')).read()
    bad = []

    def numbers(pat):
        m = re.search(pat, src, re.S)
        return [float(v) for v in re.findall(r'-?\d+\.\d+', m.group(1))] if m else None
    for what, pat, mine in (('CAST wall', r'"wall": (\[\[.*?\]\])', [v for s in STANDS for v in s]), ('CAST decor', r'"decor": (\[\[.*?\]\])', [v for s in HANGS for v in s]),
                            ('CAST_SPAN', r'const CAST_SPAN := (\S+)', [SPAN]), ('CAST_LEN_BY_RUN', r'const CAST_LEN_BY_RUN := (\[.*?\])', [LEN_BY_RUN[r] for r in (1, 2, 3)]),
                            ('CAST_ALPHA_BY_RUN', r'const CAST_ALPHA_BY_RUN := (\[.*?\])', [ALPHA_BY_RUN[r] for r in (1, 2, 3)]),
                            ('BAND', r'const BAND := (\S+)', [BAND]), ('SEAM_UP', r'const SEAM_UP := (\S+)', [SEAM_UP]), ('SEAM_UP_AO', r'const SEAM_UP_AO := (\S+)', [SEAM_UP_AO]),
                            ('SEAM_DOWN', r'const SEAM_DOWN := (\S+)', [SEAM_DOWN]), ('SEAM_DOWN_AO', r'const SEAM_DOWN_AO := (\S+)', [SEAM_DOWN_AO]),
                            ('BAKED_LIGHTS', r'const BAKED_LIGHTS := (\[.*?\])', list(lights(240, 54)))):
        got = numbers(pat)
        if got != mine:
            bad.append('%s: room_depth.gd says %s, this file %s' % (what, got, mine))
    import json
    import numpy as np
    from PIL import Image
    from modscene import BALCONY_TYPES
    rooms = json.load(open(os.path.join(root, 'assets', 'rooms', 'window_sides.json')))
    for name in sorted(rooms):
        p = os.path.join(root, 'assets', 'rooms', name + '_cast.png')
        if not os.path.exists(p):
            bad.append('%s has no _cast.png (run its generator)' % name)
            continue
        im = Image.open(p)
        art = Image.open(os.path.join(root, 'assets', 'rooms', name + '.png')).convert('RGBA')
        for more in ('_strip', '_front', '_front_strip'):             # (what stands on a balcony's strip, and what is drawn in front of the nodes, are pictures of their own)
            strip = os.path.join(root, 'assets', 'rooms', name + more + '.png')
            if os.path.exists(strip):
                art.alpha_composite(Image.open(strip).convert('RGBA'))
        if im.info.get('art') != _digest(art):
            bad.append('%s_cast.png was made for another picture of the room (run its generator)' % name)
        cols = 6 if any(name.startswith(t) for t in BALCONY_TYPES) else 3
        if im.size != (art.width * cols, art.height * 3):
            bad.append('%s_cast.png is %s, not %d x 3 cells of the module' % (name, im.size, cols))
            continue
        a = np.array(im.getchannel('A'))
        for c in range(cols):
            for r in range(3):
                cell = a[r * H:(r + 1) * H, c * art.width:(c + 1) * art.width] > 0
                wall, foot = int(cell[:int(SEAM - SEAM_UP)].sum()), int(cell[SEAM:].sum())       # what is thrown on the wall, above the seam's own dark; the floor against the wall and under the feet
                if not (WALL_PX[0] <= wall <= WALL_PX[1] and FOOT_PX[0] <= foot <= FOOT_PX[1]):
                    bad.append('%s_cast.png column %d run %d: %d px of shadow on the wall, %d on the floor' % (name, c, r + 1, wall, foot))
    for b in bad[:20]:
        print('  ' + b)
    print('room_cast: %d painted rooms, %d problems' % (len(rooms), len(bad)))
    return not bad


if __name__ == '__main__':
    ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
    sys.exit(0 if check(ROOT) else 1)

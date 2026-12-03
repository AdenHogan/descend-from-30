"""JOE'S WALK, TRACED FROM THE PLACEHOLDER (owner 2026-12-03: "adjust our Joe sprite to match frame for frame the exact points of movement for a walk animation based exactly off the exact points from the placeholder").
The 8-frame walk of the 2D-Pixel-Art-Character-Template (assets/2D-Pixel-Art-Character-Template/Walk/PlayerWalk 48x48.png: a plain side-on figure, each limb its own flat colour) is MEASURED per frame:
 * each leg's x centre on every row, relative to the torso's centre (hip to foot, where the foot is raised the leg simply ends higher),
 * each hand's x offset (the arm swing), and the torso's top row (the body bob).
Joe's frame is the standing grid with the legs REPLACED by those measured leg lines (his own 3-wide shaft 'fdd' + boot), the head / torso dropped by the template's bob, and the hands shifted by the template's swing
(scaled down: his arms hang in a three-quarter view). The canvas is widened by PAD on each side for the stride. Writes assets/players/joe_v2/walk.png (8 cells), walk_native.png, walk_preview.gif, walk.json."""
import os, sys, json
from PIL import Image
import joe_clean as J
import joe_sheet as S

TEMPLATE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', '2D-Pixel-Art-Character-Template', 'Walk', 'PlayerWalk 48x48.png'))
COL = {'torso': [(196, 100, 35), (223, 113, 38)], 'legA': [(209, 204, 96), (251, 242, 54)], 'legB': [(206, 80, 80), (172, 50, 50)], 'arm_n': [(106, 190, 48)], 'arm_f': [(149, 23, 153)]}
TOP, FOOT = 34, 44          # Joe's first leg row; his two boot rows are 44-45
PAD = 7                     # columns added each side of the 18-wide grid for the stride
STRIDE = 0.8                # template x offsets are used 1:1 (Joe's legs are the template's length)
HAND = 0.30                 # the arm swing as a fraction of the template's (a three-quarter view)
CX = 9                      # the hips' centre column in the unpadded grid


def measure():
    im = Image.open(TEMPLATE).convert('RGBA')
    frames = []
    for i in range(im.width // 48):
        px = im.crop((i * 48, 0, (i + 1) * 48, 48)).load()
        pts = {k: [] for k in COL}
        for y in range(48):
            for x in range(48):
                p = px[x, y]
                if p[3]:
                    for k, c in COL.items():
                        if p[:3] in c:
                            pts[k].append((x, y))
        tx = sum(x for x, y in pts['torso']) / len(pts['torso'])
        ty = min(y for x, y in pts['torso'])
        f = {'torso_top': ty}
        for k in ('legA', 'legB'):
            rows = {}
            for x, y in pts[k]:
                rows.setdefault(y, []).append(x)
            f[k] = {y: sum(v) / len(v) - tx for y, v in rows.items()}
        for k in ('arm_n', 'arm_f'):
            f[k] = (max(pts[k], key=lambda p: p[1])[0] - tx) if pts[k] else None
        frames.append(f)
    return frames


def interp(d, y):
    ys = sorted(d)
    if y <= ys[0]:
        return d[ys[0]]
    if y >= ys[-1]:
        return d[ys[-1]]
    for a, b in zip(ys, ys[1:]):
        if a <= y <= b:
            t = (y - a) / float(b - a)
            return d[a] * (1 - t) + d[b] * t


SEAT_TOP, SEAT_BOT = 34, 37     # the jeans' seat: solid between the legs, crotch point on the last row
KEEP = 36                   # rows above this are the BASE's own (pelvis, crotch, seat: owner 2026-12-03 "he loses his crotch and ass of the jeans"); the swing is applied from here down
BASE_COL = {'A': 5, 'B': 11}      # the standing legs' first column (the base grid, unpadded)


def _foot(prof):
    return prof[max(prof)]


def _smooth(prof, y0, y1, u):
    """The measured leg reduced to three points (hip, knee, foot) joined by straight lines: the template's one-pixel jitter row to row would make Joe's legs wobble."""
    a, k, b = interp(prof, y0), interp(prof, y0 + 0.5 * (y1 - y0)), interp(prof, y1)
    return a + (k - a) * (u / 0.5) if u <= 0.5 else k + (b - k) * ((u - 0.5) / 0.5)


def leg_cells(prof, kind):
    """{row: (col, text)} for the part of one leg BELOW the hips, facing LEFT (the grid is flipped later): the template's +x (forward) is Joe's -x. The swing is the template's x offset at each depth MINUS its offset at
    the hip, so it is zero where the leg meets the base's pelvis and grows to the foot."""
    ys = sorted(prof)
    y0, y1 = ys[0], ys[-1]
    lift = max(0, min(3, 39 - y1))                           # the foot is raised where the template's leg ends above its floor row
    last = FOOT - 1 - lift                                   # last shaft row
    out = {}
    span = max(1, last - (KEEP - 1))
    hip = interp(prof, y0)
    x0 = PAD + BASE_COL[kind]
    for r in range(KEEP, last + 1):
        u = (r - (KEEP - 1)) / float(span)
        d = (_smooth(prof, y0, y1, u) - hip) * STRIDE
        out[r] = (int(round(x0 - d)), 'fdd')
    d = (_smooth(prof, y0, y1, 1.0) - hip) * STRIDE
    fx = int(round(x0 - d))
    t1, t2 = ('lllll', 'llll') if kind == 'A' else ('llll', 'lll')
    out[last + 1] = (fx - 2, t1)
    out[last + 2] = (fx - 2, t2)
    return out


def pose(base, f, bob_n):
    pad = '.' * PAD
    rows = S.sink(base, bob_n) if bob_n else list(base)
    g = [list(pad + r + pad) for r in rows]
    W = len(g[0])
    for r in range(KEEP, len(g)):
        g[r] = ['.'] * W
    fwd = 'legA' if _foot(f['legA']) >= _foot(f['legB']) else 'legB'      # the leg reaching further FORWARD this frame (template +x) takes Joe's forward side (A, the left column of the left-facing grid); the other takes the back side
    back = 'legB' if fwd == 'legA' else 'legA'
    for kind, key in (('B', back), ('A', fwd)):                         # A (the near leg) is drawn last
        for r, (c, txt) in leg_cells(f[key], kind).items():
            for i, ch in enumerate(txt):
                if 0 <= c + i < W:
                    g[r][c + i] = ch
    # THE SEAT AND CROTCH (owner 2026-12-03: "no ass or crotch, it's still just leg straight to body"): rows SEAT_TOP..SEAT_BOT are filled solid between the legs' outer edges (the jeans' seat), and the crotch's point is the shade
    # 'q' on the row below, between the legs: they diverge from there.
    for r in range(SEAT_TOP, SEAT_BOT + 1):
        cols = [c for c in range(W) if g[r][c] in 'fdq']
        if cols:
            for c in range(min(cols), max(cols) + 1):
                if g[r][c] == '.':
                    g[r][c] = 'd' if c > (min(cols) + max(cols)) // 2 else 'f'
    r = SEAT_BOT
    cols = [c for c in range(W) if g[r][c] in 'fdq']
    if cols:
        mid = (min(cols) + max(cols)) // 2
        for c in (mid - 1, mid, mid + 1):
            g[r][c] = 'q'
    return [''.join(r) for r in g]


def walk_grids():
    base = J.refined()
    fr = measure()
    tops = [f['torso_top'] for f in fr]
    hi = min(tops)
    out = []
    for f, t in zip(fr, tops):
        out.append(pose(base, f, min(1, t - hi)))                           # the template's torso rows: 18 highest -> 0 px sunk, 19 -> 1, 20 -> 2
    return out


def write(palette='portrait'):
    J.use_palette(palette)
    grids = walk_grids()
    nat = [S.flip(S.native(g)) for g in grids]
    old = S.LEGS_MID
    S.LEGS_MID = old + PAD                                            # the hips' middle in the padded grid
    try:
        cells = [S.to_cell(n) for n in nat]
    finally:
        S.LEGS_MID = old
    w, h = nat[0].size
    S.strip(nat, w, h).save(os.path.join(S.OUT, 'walk_native.png'))
    S.strip(cells, S.CELL, S.CELL).save(os.path.join(S.OUT, 'walk.png'))
    fr = []
    for n in nat:
        bg = Image.new('RGBA', (w + 8, h + 4), (122, 122, 122, 255))
        bg.alpha_composite(n, (4, 2))
        fr.append(bg.resize(((w + 8) * 6, (h + 4) * 6), Image.NEAREST).convert('P', palette=Image.ADAPTIVE))
    fr[0].save(os.path.join(S.OUT, 'walk_preview.gif'), save_all=True, append_images=fr[1:], duration=110, loop=0, disposal=2)
    json.dump({'frames': len(cells), 'cell': [S.CELL, S.CELL], 'fps': 9, 'facing': 'right', 'traced_from': 'Walk/PlayerWalk 48x48.png'}, open(os.path.join(S.OUT, 'walk.json'), 'w'))
    return len(cells)


if __name__ == '__main__':
    print(write(sys.argv[1] if len(sys.argv) > 1 else 'portrait'), 'walk frames')

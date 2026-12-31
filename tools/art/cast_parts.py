"""JOE TAKEN APART (round 61): every frame of the player's strips as two grids - what each pixel IS and how lit it is - in all the ways he is seen, for tools/art/cast.py to dress as somebody else.

tools/art/neighbours.py does this for the frames that show him from the front three-quarters (`parts`). The player has more: his back (the walk up, the stairs up, the way onto the banister), his front (the stairs
down), his side (the walk east), his back three-quarters (the walk up and across, a search at a wall), and two where he is flat in the air. This is those, and the way each frame goes back to EXACTLY where Joe's own
stands in the game's 108 x 108 cell: `shots()` rebuilds his own strips from the letters to the byte (`python3 tools/art/cast_parts.py` says so, a colour to a part with a file name).
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path[:0] = [HERE, os.path.join(ROOT, 'tools', 'pixellab')]
import neighbours as NB                                                 # noqa: E402
import joe_sheet as JS                                                  # noqa: E402
import anim_assemble as AA                                              # noqa: E402
import walk_assemble as WA                                              # noqa: E402
import walk_test as WT                                                  # noqa: E402

W, H, HIP, FEET = NB.W, NB.H, NB.HIP, NB.FEET
R, NAME = NB.R, NB.NAME
CELL, SCALE = 108, 1.75                                                 # the game's cell, and what one of his pixels is in it


# ---- where each frame stands ------------------------------------------------------------------------------------------------------------------------
class Shot:
    """One frame of Joe's: `g` his letters on the 64 x 60 cell, and how that cell lies in the game's."""

    def __init__(self, g, w, h, bw, bh, dx, dy, ox, oy):
        self.g, self.w, self.h, self.bw, self.bh, self.dx, self.dy, self.ox, self.oy = g, w, h, bw, bh, dx, dy, ox, oy


def _letters(im):
    px, table = im.convert('RGBA').load(), NB._letters()
    return np.array([[table[px[x, y][:3]] if px[x, y][3] >= 128 else '.' for x in range(im.width)] for y in range(im.height)], dtype='<U1')


def _onto(g, dx, dy):
    out = np.full((H, W), '.', dtype='<U1')
    for y, x in zip(*np.nonzero(g != '.')):
        X, Y = x + dx, y + dy
        assert 0 <= X < W and 0 <= Y < H, 'a frame of Joe\'s does not fit the cell (%d, %d)' % (X, Y)
        out[Y, X] = g[y, x]
    return out


_TIES = {}


def _axis(n, m, o, d):
    """For each of the cell's 108 columns (or rows) the column of the 64 x 60 cell it shows: a picture `n` long drawn `m` long from `o` on, by the picture library's own rounding (it settles the ties its own way: read, not
    imitated), and on beyond its ends in the same step, so that something held out further than he ever reached still lands on the grid."""
    if (n, m) not in _TIES:
        _TIES[(n, m)] = np.asarray(Image.fromarray(np.arange(n, dtype=np.int32)[None, :]).resize((m, 1), Image.NEAREST))[0]
    t = _TIES[(n, m)]
    return np.array([(int(t[k - o]) if 0 <= k - o < m else int(np.floor((k - o + 0.5) * n / m))) + d for k in range(CELL)])


def back(pic, s):
    """A picture of the 64 x 60 cell in the game's 108 x 108 cell, exactly where Joe's own frame stands."""
    src, X, Y = np.asarray(pic), _axis(s.w, s.bw, s.ox, s.dx), _axis(s.h, s.bh, s.oy, s.dy)
    out = np.zeros((CELL, CELL, 4), np.uint8)
    okx, oky = (X >= 0) & (X < W), (Y >= 0) & (Y < H)
    out[np.ix_(oky, okx)] = src[np.ix_(Y[oky], X[okx])]
    return Image.fromarray(out)


# Where the game's own strips were tidied after they were scaled (anim_assemble.STRAYS / FILLS), said again on his own pixels: {(clip, frame): {(x, y): letter}}. Found by `_tidied()`, held by `--check` of the cast.
def _tidied(name, i, s, want):
    """His letters with the strays the assembler took off (or filled in) put right: read off the strip the game shows."""
    import joe_clean as J
    inv = {tuple(v)[:3]: k for k, v in J.PAL.items() if v}
    X, Y = _axis(s.w, s.bw, s.ox, s.dx), _axis(s.h, s.bh, s.oy, s.dy)
    px = np.asarray(want)
    g = s.g.copy()
    for y in range(H):
        for x in range(W):
            rows, cols = np.nonzero(Y == y)[0], np.nonzero(X == x)[0]
            if len(rows) == 0 or len(cols) == 0:
                continue
            p = px[rows[len(rows) // 2], cols[len(cols) // 2]]
            c = inv.get(tuple(int(v) for v in p[:3]), '?') if p[3] else '.'
            if c != '?' and c != g[y, x]:
                g[y, x] = c
    return g


def file_of(name):
    return {'idle': 'idle.png', 'walk_se2': 'walk_se2.png', 'walk_e': 'walk_e.png', 'run_se': 'run_se.png'}.get(name, 'clip_%s.png' % name)


def shots(tidy=True):
    """{strip: [Shot, ...]}: everything the game shows of Joe, in his own letters."""
    out = {}
    JS.J.use_palette('portrait')
    row = []
    for _, grid in JS.idle_grids():
        im = JS.flip(JS.native(grid))
        w, h = im.size
        dx, dy = int(round(HIP - (w - JS.LEGS_MID))), FEET - (h - 1)
        bw, bh = int(round(w * SCALE)), int(round(h * SCALE))
        row.append(Shot(_onto(_letters(im), dx, dy), w, h, bw, bh, dx, dy, int(round(JS.HIP_COL - (w - JS.LEGS_MID) * SCALE)), CELL - bh))
    out['idle'] = row
    big = lambda f: (f.width, f.height, int(round(f.width * SCALE)), int(round(f.height * SCALE)))
    for group, table, used in (('walk', WA.WALKS, ('se2', 'e')), ('run', WA.RUNS, ('se',))):
        for k in used:
            fs, _ = WA.frames_of(table[k])
            _, ox, oy = WA.cell_frames(fs)
            dx, dy = int(round(HIP - (WT.upper_centre(fs[0]) + 0.5))), FEET - WA.solid_rows(fs[0])[1]
            out['%s_%s' % (group, k)] = [Shot(_onto(_letters(f), dx, dy), *big(f), dx, dy, ox, oy) for f in fs]
    for name, spec in AA.CLIPS.items():
        resp = AA.load_response(spec['src'])
        _, ox, oy, _, _, fs = AA.build_cells(spec, resp)
        ref = fs[0] if spec['anchor'] == 'settle' else AA.snapped_ref(resp)
        hip = WT.upper_centre(ref) + 0.5
        low = max(WA.solid_rows(f)[1] for f in [ref] + list(fs))
        row = []
        for f in fs:
            alone = spec.get('ground') == 'frame'                        # (the death: each frame lies on the floor by itself)
            dx, dy = int(round(HIP - hip)), FEET - (WA.solid_rows(f)[1] if alone else low)
            o = (CELL - 1) - WA.solid_rows(f.resize((int(round(f.width * SCALE)),) * 2, Image.NEAREST))[1] if alone else oy
            row.append(Shot(_onto(_letters(f), dx, dy), *big(f), dx, dy, ox, o))
        out[name] = row
    if tidy:
        for name, i in sorted({(n, v[0]) for table in (AA.STRAYS, AA.FILLS) for n, vs in table.items() for v in vs}):
            s = out[name][i]
            strip = Image.open(os.path.join(ROOT, 'assets', 'players', 'joe_v2', file_of(name))).convert('RGBA')
            s.g = _tidied(name, i, s, strip.crop((i * CELL, 0, (i + 1) * CELL, CELL)))
    return out


# ---- which way he is seen ---------------------------------------------------------------------------------------------------------------------------
def view_of(name, i):
    """'se' the front three-quarters · 's' the front · 'e' the side · 'n' the back · 'ne' the back three-quarters · 'bow' on his knees, the head down · 'lie' face down on the floor · 'tip' going over the banister head first,
    the back to us · 'over' flat on his back over it."""
    if name in ('walk_up', 'stairs_up') or name == 'vault_up' and i < 5:
        return 'n'
    if name in ('walk_up_diag', 'grab_up', 'crouch_grab_up'):
        return 'ne'
    return {'walk_e': 'e', 'stairs_down': 's', 'vault_up': 'tip', 'vault_over': 'over'}.get(name) or ('se' if name != 'death' or i < 2 else ('bow' if i < 5 else 'lie'))


HAIR = list('mcns')
SKIN = list('kip')


def _head(g, view):
    """(the head's pixels, the neck's): the big clump of hair, and the skin and the black that touch it above his collar."""
    hair = set(NB._clusters(np.isin(g, HAIR))[0])
    x0, x1 = min(x for x, _ in hair), max(x for x, _ in hair)
    y0, y1 = min(y for _, y in hair), max(y for _, y in hair)
    head = set(hair)
    todo = list(hair)
    side = 0 if view in ('n', 'tip') else (1 if view == 's' else 3)
    while todo:
        x, y = todo.pop()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                q = (x + dx, y + dy)
                if q in head or not (0 <= q[0] < W and 0 <= q[1] < H) or not (x0 - 1 <= q[0] <= x1 + side) or not (y0 - 1 <= q[1] <= y1 + 4):
                    continue
                if g[q[1], q[0]] in 'kipl' and g[q[1], q[0]] != '.':
                    head.add(q)
                    todo.append(q)
    neck = set()
    if view in ('n', 's', 'e', 'ne'):                                    # under the chin: skin in shade, no wider than five, down to the collar
        for x, y in list(head):
            row = [q for q in head if q[1] == y]
            if g[y, x] in 'ip' and y > y1 - 1 and all(g[q[1], q[0]] in 'ip' for q in row):
                neck.add((x, y))
    return head - neck, neck


def _put(f, x, y, role, tone):
    f.r[y, x] = R[role]
    f.t[y, x] = tone


def _knots(g, taken, big=3, top=2):
    """The hands: clumps of skin off the head, the largest first."""
    skin = np.isin(g, SKIN)
    for x, y in taken:
        skin[y, x] = False
    return [c for c in NB._clusters(skin) if len(c) >= big][:top]


def standing(g, view):
    """A frame seen from the back, the front, the side or the back three-quarters."""
    f = NB.Fig()
    f.view = view
    head, neck = _head(g, view)
    f.head, f.under = head, set()
    top = min(y for _, y in head)
    hx = [x for x, y in head if top + 2 <= y <= top + 7]
    f.skull = ((min(hx) + max(hx)) / 2.0, top)                           # the middle of the head, its highest row
    eyes = [(x, y) for x, y in head if g[y, x] == 'l']
    f.eye = (min(x for x, _ in eyes), min(y for _, y in eyes)) if eyes else None
    c0, c1 = max(0, int(f.skull[0]) - 5), min(W, int(f.skull[0]) + 7)     # (an arm held up is beside the head, not under it)
    cloth = lambda y: [x for x in range(c0, c1) if g[y, x] in list('abgj') and (x, y) not in head]
    collar = min(y for y in range(top + 8, H) if len(cloth(y)) >= (2 if view in ('s', 'e') else 5))
    cx = [x for x in range(c0, c1) if g[collar, x] != '.' and (x, collar) not in head]
    f.neck = ((min(cx) + max(cx)) / 2.0, collar - 1)
    jeans = np.isin(g, list('dftq'))
    hem = max(y for y in range(collar + 6, H) if (g[y] == 'g').sum() >= 6 and (y + 1 == H or jeans[max(0, y - 1):y + 3].any()))
    row = [x for x in range(W) if g[hem, x] in 'gjs']
    f.belt = ((min(row) + max(row)) / 2.0, hem)
    f.hem = hem
    for x, y in neck:
        _put(f, x, y, 'neck', NB.TONE[g[y, x]])
    knots = _knots(g, head | neck)
    hands = {}
    if knots:
        mids = [NB._mid(c) for c in knots]
        lit = [sum(1 for x, y in c if g[y, x] == 'k') / len(c) for c in knots]
        near = max(range(len(knots)), key=lambda k: (lit[k], -mids[k][0] if view != 'ne' else mids[k][0]))
        for k, c in enumerate(knots):
            role = 'hand' if k == near else 'hand2'
            for p in c:
                hands[p] = role
            if k == near:
                f.hand = mids[k]
            else:
                f.hand2 = mids[k]
    for y in range(H):
        for x in range(W):
            c = g[y, x]
            if c == '.' or (x, y) in head or (x, y) in neck:
                continue
            t = NB.TONE[c]
            if (x, y) in hands:
                _put(f, x, y, hands[(x, y)], t)
            elif c in 'dftq':
                if y <= hem - 3 and view != 'ne':                        # (a fleck of his jeans' light up on the coat)
                    _put(f, x, y, 'body', 2)
                else:
                    _put(f, x, y, 'leg2' if view == 'e' and c == 'q' or view == 'ne' and c in 'fq' else 'leg', t)
            elif c == 'l':
                _put(f, x, y, 'shoe' if y > hem else 'body', 1 if y > hem else 3)
            elif c in 'kip':                                             # a stray fleck of skin on the cloth
                _put(f, x, y, 'body' if y <= hem else 'leg', 2)
            elif c == 's':
                _put(f, x, y, 'belt' if y >= hem - 1 else 'knit', 1)
            elif c in 'hero' and view in ('s', 'e'):
                _put(f, x, y, 'knit', t)
            elif c in 'heromcn':
                _put(f, x, y, 'body', 2)
            elif c == 'j':
                _put(f, x, y, 'low' if y >= hem - 6 else 'body', 1 if y >= hem - 6 else 2)
            elif c == 'g' and abs(y - hem) <= 0.5:
                _put(f, x, y, 'hem', 3)
            else:
                _put(f, x, y, 'body', t)
    _sleeves(f, g, view)
    return f


def _sleeves(f, g, view):
    """Which of the coat's pixels are its arms."""
    hem, collar = f.hem, int(f.neck[1]) + 1
    if view in ('n', 's'):                                               # the coat's own edges are where its lowest band's are: what hangs outside them is an arm
        low = [x for x in range(W) if f.r[hem, x] in (R['hem'], R['low'], R['belt'])]
        a, b = min(low), max(low)
        for y in range(collar, hem + 1):
            for x in range(W):
                if f.r[y, x] == R['body']:
                    mid = (a + b) / 2.0
                    k = 1 if y - collar > 3 else 3                       # (the shoulder is the coat's; the arm starts under it)
                    if x < a - (0 if k == 1 else -1) and y - collar >= 2 or x > b + (0 if k == 1 else -1) and y - collar >= 2:
                        f.r[y, x] = R['sleeve' if x < mid else 'sleeve2']
        return
    if view == 'ne':                                                     # the far arm is the deep tone out behind him; the near one lies along the fold of the coat's front edge, out to the hand
        low = [x for x in range(W) if f.r[hem, x] == R['hem']]
        a, b = min(low), max(low)
        for c in NB._clusters((f.r == R['body']) & (f.t == 3)):
            if len(c) >= 6 and NB._mid(c)[0] < f.neck[0] - 3:
                for x, y in c:
                    f.r[y, x] = R['sleeve2']
        for y in range(collar + 2, hem + 6):
            for x in range(W):
                if f.r[y, x] == R['body'] and x > b:
                    f.r[y, x] = R['sleeve']
        return
    # the side: the far arm is the deep tone beyond the coat, front or back; the near one is found from the hand up
    for c in NB._clusters((f.r == R['body']) & (f.t == 3)):
        if len(c) >= 4 and min(y for _, y in c) > collar + 1:
            for x, y in c:
                f.r[y, x] = R['sleeve2']
    if f.hand is not None:
        s = f.shoulder = (f.neck[0] - 2.5, f.neck[1] + 5.0)
        e = f.elbow = NB.bend(s, f.hand, NB.UPPER, NB.FORE)
        for y in range(collar + 2, H):
            for x in range(W):
                if f.r[y, x] == R['body']:
                    d1, _ = NB.seg_dist((x, y), s, e)
                    d2, u = NB.seg_dist((x, y), e, f.hand)
                    if min(d1, d2) <= 2.2:
                        f.r[y, x] = R['cuff' if d2 < d1 and u > 0.3 else 'sleeve']


# The nine frames in the air over the banister: (the head's middle, the way from it down the neck in degrees (0 = to the right, 90 = straight down), the nearest corner of the coat). Read off his own frames.
FLAT = {('vault_up', 5): ((30.5, 13.5), 78), ('vault_up', 6): ((26.0, 11.5), 60), ('vault_up', 7): ((22.0, 11.5), 38), ('vault_up', 8): ((19.0, 11.5), 8),
        ('vault_over', 0): ((16.5, 21.5), 14), ('vault_over', 1): ((15.5, 25.0), 6), ('vault_over', 2): ((15.0, 28.5), 4), ('vault_over', 3): ((15.0, 31.5), 6), ('vault_over', 4): ((15.0, 31.5), 14)}


def flat(g, name, i):
    """A frame in the air: his head comes off as a disc, everything else by its colour."""
    f = NB.Fig()
    f.view = view_of(name, i)
    hair = NB._clusters(np.isin(g, HAIR))[0]
    xs, ys = [x for x, _ in hair], [y for _, y in hair]
    f.skull = ((min(xs) + max(xs)) / 2.0, (min(ys) + max(ys)) / 2.0)
    f.tilt = FLAT[(name, i)][1]
    r = 7.4 if f.view == 'over' else 6.4
    head = set(hair)
    for y in range(H):
        for x in range(W):
            if g[y, x] in 'kipl' and g[y, x] != '.' and np.hypot(x - f.skull[0], y - f.skull[1]) <= r and x < f.skull[0] + 8:
                head.add((x, y))
    f.head, f.under = head, set()
    f.eye = f.neck = f.belt = None
    for y in range(H):
        for x in range(W):
            c = g[y, x]
            if c == '.' or (x, y) in head:
                continue
            t = NB.TONE[c]
            if c in 'kip':
                _put(f, x, y, 'hand' if c == 'k' or f.view == 'tip' else 'hand2', t)
            elif c in 'dftq':
                _put(f, x, y, 'leg' if x > f.skull[0] + 8 or y > f.skull[1] + 12 else 'body', t)
            elif c == 'l':
                _put(f, x, y, 'shoe', 1)
            elif c == 'j':
                _put(f, x, y, 'low', 1)
            elif c in 'heromcns':
                _put(f, x, y, 'body', 2)
            else:
                _put(f, x, y, 'body', t)
    return f


def _shut_eyes(g):
    """Where his head sits on a frame whose eyes are closed or whose mouth is open: matched on the hair alone, then the eyes and the mouth are drawn open and shut again so that `NB.parts` knows him."""
    hair = [(i - 5, j - 5, c) for j, row in enumerate(NB.HEAD) for i, c in enumerate(row) if c in 'mcn']
    best, at = 0, None
    for y in range(5, H - 8):
        for x in range(6, W - 8):
            n = sum(1 for i, j, c in hair if g[y + j, x + i] == c)
            if n > best:
                best, at = n, (x, y)
    if at is None or best < 0.8 * len(hair):
        return g
    g = g.copy()
    for j, row in enumerate(NB.HEAD):
        for i, c in enumerate(row):
            if c != '.':
                g[at[1] + j - 5, at[0] + i - 5] = c
    return g


def figure(name, i, s):
    """The frame as a Fig (tools/art/neighbours.py) with `view`, `head` (the pixels his own head covered) and the anchors that view is dressed by."""
    view = view_of(name, i)
    g = s.g
    if view in ('tip', 'over'):
        f = flat(g, name, i)
    elif view in ('n', 'ne', 's', 'e'):
        f = standing(g, view)
    else:
        if view == 'se' and NB._eye(g) is None:
            g = _shut_eyes(g)
        f = NB.parts(g, lie=view == 'lie')
        if f.eye is not None:                                            # (landing off the banister the arm behind him is as high as his neck)
            for y, x in zip(*np.nonzero(f.r == R['neck'])):
                if abs(x - f.neck[0]) > 5:
                    f.r[y, x] = R['hand2']
        f.head = {(int(x), int(y)) for y, x in zip(*np.nonzero(g != '.')) if not f.r[y, x]}
        if view != 'se':
            f.head = {(int(x), int(y)) for y, x in zip(*np.nonzero(np.isin(f.r, (R['hair'], R['face'], R['eye']))))}
            for x, y in f.head:
                f.r[y, x] = f.t[y, x] = 0
        f.view = view
    f.name, f.i = name, i
    f.look = {('idle', 3): 'blink', ('vault_fall', 2): 'yell', ('vault_fall', 3): 'yell', ('vault_fall', 4): 'ow', ('vault_fall', 5): 'shut', ('hurt', 0): 'ow', ('hurt', 1): 'ow', ('death', 1): 'ow'}.get((name, i), '')
    return f


COLOUR = {'none': (0, 0, 0), 'hair': (226, 184, 112), 'face': (240, 200, 170), 'eye': (0, 0, 0), 'neck': (255, 150, 150), 'body': (118, 104, 58), 'low': (92, 64, 40), 'hem': (30, 20, 10), 'knit': (200, 90, 40), 'belt': (255, 220, 0),
          'sleeve': (60, 160, 90), 'cuff': (120, 230, 120), 'hand': (255, 255, 255), 'sleeve2': (120, 40, 160), 'cuff2': (200, 110, 240), 'hand2': (255, 120, 220), 'leg': (86, 120, 178), 'leg2': (40, 60, 110), 'shoe': (0, 0, 0), 'shoe2': (0, 0, 0)}


def _main(argv):
    all_ = shots()
    import joe_clean as J
    pal = {k: tuple(v)[:3] + (255,) for k, v in J.PAL.items() if v}
    bad = 0
    for name, row in all_.items():
        want = Image.open(os.path.join(ROOT, 'assets', 'players', 'joe_v2', file_of(name))).convert('RGBA')
        for i, s in enumerate(row):
            im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
            for y, x in zip(*np.nonzero(s.g != '.')):
                im.putpixel((int(x), int(y)), pal[s.g[y, x]])
            a, b = np.asarray(back(im, s)).astype(int), np.asarray(want.crop((i * CELL, 0, (i + 1) * CELL, CELL))).astype(int)
            d = int(((np.abs(a - b).sum(axis=2) > 0) & ((a[:, :, 3] > 0) | (b[:, :, 3] > 0))).sum())
            if d:
                bad += 1
                print('%s %d: %d pixels are not his' % (name, i, d))
    print('Joe rebuilt from his letters: %d frames, %d not his to the byte' % (sum(len(r) for r in all_.values()), bad))
    if len(argv) > 1:
        names = argv[2:] or list(all_)
        n = max(len(all_[k]) for k in names)
        out = Image.new('RGB', (n * W, len(names) * H), (150, 146, 140))
        for j, k in enumerate(names):
            for i, s in enumerate(all_[k]):
                f = figure(k, i, s)
                for y in range(H):
                    for x in range(W):
                        if f.r[y, x]:
                            c, m = COLOUR[NAME[f.r[y, x]]], (1.15, 1.0, 0.8, 0.62)[f.t[y, x]]
                            out.putpixel((i * W + x, j * H + y), tuple(min(255, int(v * m)) for v in c))
                        elif (x, y) in f.head:
                            out.putpixel((i * W + x, j * H + y), (196, 192, 186))
                for q, c in ((f.neck, (255, 0, 0)), (f.belt, (0, 255, 255)), (getattr(f, 'eye', None), (0, 255, 0)), (getattr(f, 'skull', None), (255, 0, 255))):
                    if q is not None:
                        out.putpixel((i * W + int(q[0]), j * H + int(q[1])), c)
        out.resize((out.width * 3, out.height * 3), Image.NEAREST).save(argv[1])
        print(out.size)
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(_main(sys.argv))

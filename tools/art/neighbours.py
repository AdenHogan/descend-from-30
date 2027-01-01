#!/usr/bin/env python3
"""THE NEIGHBOURS (round 60): the living people of the building - the survivors of the corridors (scripts/survivor.gd) and the residents behind their doors (scripts/resident_npc.gd).

They were a bought pack: 33 px figures in neon with a black line round them, blown up to 53 px beside a Joe who stands 80, so everybody he met was the size of a child. These are drawn ON JOE'S OWN FRAMES (his
agreed standing sprite, his walk, run, crouch, flinch and fall: the grids the player's clips are built from, tools/pixellab/*), so they are his size, in his manner, and move the way he moves. Nothing here
calls the service: it reads the frames that are already in the repository.

HOW A PERSON IS MADE
  1. `load()`     every frame of Joe's is on an exact 20-colour palette, a colour range to a material. `parts()` turns it into two grids: what each pixel IS (`R`: sleeve, body, knit, belt, near leg, shoe, hand...) and how
                  lit it is (0 light, 1 main, 2 fold, 3 deep). His head comes off; where the eyes are says where the next one goes.
  2. POSES        what his clips do not have (a swing, an aim, hammering on a door, pleading, arms over the head, sat on the floor hurt) is composed from the same grids, with arms laid along two bones.
  3. `BUILD`      rows and columns taken out or put in: a short old woman, a tall man, a broad one.
  4. `PEOPLE`     a head drawn by hand on the eyes, and what they have on: colours per part, a pattern that follows the lean of the body, a skirt, a dressing gown, an apron, a tie.
Everything is whole pixels at Joe's native size; the game draws it at his 1.75 (scripts/neighbour_rig.gd).

    python3 tools/art/neighbours.py              writes assets/neighbours/ (a sheet a person, held.png, neighbours.json)
    python3 tools/art/neighbours.py --check      fails when what is on disk is not what this draws, or a figure breaks one of its own rules
    python3 tools/art/neighbours.py --parts out.png    how his frames were taken apart, a colour to a part
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path[:0] = [HERE, os.path.join(ROOT, 'tools', 'pixellab')]
import joe_sheet as JS                                                  # noqa: E402
import anim_assemble as AA                                              # noqa: E402
import joe_gait as G                                                    # noqa: E402
import walk_assemble as WA                                              # noqa: E402
import walk_test as WT                                                  # noqa: E402
import neighbour_heads as NH                                            # noqa: E402

OUT = os.path.join(ROOT, 'assets', 'neighbours')
W, H = 64, 60                                                           # a cell, in Joe's native pixels
HIP = 32                                                                # the hips' middle is the line between columns 31 and 32
FEET = H - 1                                                            # the lowest row of the boots
SCALE = 1.75                                                            # what the game draws them at: his own

# ---- what a pixel is
R = {k: i for i, k in enumerate(['none', 'hair', 'face', 'eye', 'neck', 'body', 'low', 'hem', 'knit', 'belt', 'sleeve', 'cuff', 'hand', 'sleeve2', 'cuff2', 'hand2', 'leg', 'leg2', 'shoe', 'shoe2'])}
NAME = {v: k for k, v in R.items()}
ARM = (R['sleeve'], R['cuff'], R['hand'])
ARM2 = (R['sleeve2'], R['cuff2'], R['hand2'])
TORSO = (R['body'], R['low'], R['hem'], R['knit'], R['belt'])


class Fig:
    """One frame as two grids (role, tone) on the cell, and where its joints are."""

    def __init__(self):
        self.r = np.zeros((H, W), np.uint8)
        self.t = np.zeros((H, W), np.uint8)
        self.eye = None            # (x, y): the left eye's top-left pixel, where a head is laid; None = the frame has a head of its own (bowed, on the floor)
        self.neck = None           # (x, y): the middle of the neck
        self.belt = None           # (x, y): the buckle
        self.hand = None           # (x, y): the near fist's middle
        self.elbow = None
        self.lie = False           # on the floor
        self.face = ''             # '', 'blink', 'shut', 'open' (a shout), 'ow'
        self.grip = None           # (x, y, degrees): where a thing held sits, and which way it points (0 = ahead, 90 = down)

    def copy(self):
        f = Fig()
        f.__dict__.update({k: (v.copy() if isinstance(v, np.ndarray) else v) for k, v in self.__dict__.items()})
        return f

    def at(self, x, y):
        return self.r[y, x] if 0 <= x < W and 0 <= y < H else 0

    def put(self, x, y, role, tone):
        x, y = int(x), int(y)
        if 0 <= x < W and 0 <= y < H:
            self.r[y, x] = R[role] if isinstance(role, str) else role
            self.t[y, x] = tone

    def clear(self, roles):
        m = np.isin(self.r, roles)
        self.r[m] = 0
        self.t[m] = 0

    def shift(self, dx, dy, rows=None):
        """The figure (or only its `rows`, a slice) moved; what it leaves is empty."""
        a, b = (0, H) if rows is None else rows
        r, t = self.r[a:b].copy(), self.t[a:b].copy()
        self.r[a:b] = 0
        self.t[a:b] = 0
        for y in range(r.shape[0]):
            for x in range(W):
                if r[y, x]:
                    self.put(x + dx, y + a + dy, int(r[y, x]), int(t[y, x]))
        for k in ('eye', 'neck', 'belt', 'hand', 'elbow'):
            v = getattr(self, k)
            if v is not None and a <= v[1] < b:
                setattr(self, k, (v[0] + dx, v[1] + dy))


# ---- Joe's frames, on the cell -----------------------------------------------------------------------------------------------------------------------
def _letters():
    AA.T.palette()
    return G._letters()


def _place(im, hip, feet):
    """`im`'s letters on the cell: its hip column on HIP, its `feet` row on FEET."""
    px, L = im.convert('RGBA').load(), _letters()
    dx, dy = int(round(HIP - hip)), FEET - feet
    g = np.full((H, W), '.', dtype='<U1')
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] >= 128:
                X, Y = x + dx, y + dy
                assert 0 <= X < W and 0 <= Y < H, 'a frame of Joe\'s does not fit the cell (%d, %d)' % (X, Y)
                g[Y, X] = L.get(px[x, y][:3], '?')
    assert not (g == '?').any(), 'a colour that is not one of Joe\'s'
    return g


def load():
    """{clip: [letter grid, ...]}: everything of his the neighbours use."""
    out = {}
    JS.J.use_palette('portrait')
    out['idle'] = [_place(JS.flip(JS.native(g)), 18 - JS.LEGS_MID, 45) for _, g in JS.idle_grids()]
    for name, spec in (('walk', WA.WALKS['se2']), ('run', WA.RUNS['se'])):
        fs, _ = WA.frames_of(spec)
        hip, low = WT.upper_centre(fs[0]) + 0.5, WA.solid_rows(fs[0])[1]
        out[name] = [_place(f, hip, low) for f in fs]
    for name in ('crouch_down', 'crouch_walk', 'hurt', 'death', 'dying_idle', 'dying_walk', 'grab'):
        spec = AA.CLIPS[name]
        resp = AA.load_response(spec['src'])
        fs, _, _ = AA.prepare(spec, resp)
        ref = AA.snapped_ref(resp)
        hip = WT.upper_centre(ref) + 0.5
        low = max(WA.solid_rows(f)[1] for f in [ref] + list(fs))
        out[name] = [_place(f, hip, WA.solid_rows(f)[1] if spec.get('ground') == 'frame' else low) for f in fs]
    return out


HEAD = ['.....cccccn', '...cccmmcccn', '..ccccmmmccn', '.mmcccckkccn', '.mmcccckkccn', 'mmmccllkklln', '.mmccllkklln', '.mmcckkkkiin', '..mcckkkkiin', '...cckkkiii.', '....iiiiii..']   # the agreed head, from 5 left and 5 above of the eye


def _eye(g):
    """Where the agreed head sits on this frame: the left eye's top-left pixel, or None. Matched on the whole head, not only two black blocks (his boots are black too)."""
    best, at = 0, None
    want = [(i - 5, j - 5, c) for j, row in enumerate(HEAD) for i, c in enumerate(row) if c != '.']
    for y in range(5, H - 8):
        for x in range(6, W - 8):
            if g[y, x] != 'l' or g[y, x + 1] != 'l':
                continue
            n = sum(1 for i, j, c in want if g[y + j, x + i] == c)
            if n > best:
                best, at = n, (x, y)
    return at if best >= 0.8 * len(want) else None


TONE = {'a': 1, 'b': 2, 'g': 3, 'j': 1, 'h': 1, 'e': 2, 'r': 0, 'o': 3, 's': 1, 't': 0, 'd': 1, 'f': 2, 'q': 3, 'l': 1, 'm': 0, 'c': 1, 'n': 2, 'k': 0, 'i': 1, 'p': 2}


def _near(cells, x, y, d):
    return any(abs(cx - x) <= d and abs(cy - y) <= d for cx, cy in cells)


def _clusters(mask):
    """The 8-connected groups of a mask, largest first: lists of (x, y)."""
    todo = {(int(x), int(y)) for y, x in zip(*np.nonzero(mask))}
    out = []
    while todo:
        stack = [todo.pop()]
        got = []
        while stack:
            x, y = stack.pop()
            got.append((x, y))
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    q = (x + dx, y + dy)
                    if q in todo:
                        todo.remove(q)
                        stack.append(q)
        out.append(got)
    return sorted(out, key=len, reverse=True)


def _mid(c):
    return (sum(p[0] for p in c) / len(c), sum(p[1] for p in c) / len(c))


def bend(s, h, up, fore, back=True):
    """The elbow of an arm whose shoulder and hand are where they are: two bones, bent toward the back (an elbow points behind, never ahead)."""
    dx, dy = h[0] - s[0], h[1] - s[1]
    d = max(0.01, math.hypot(dx, dy))
    if d >= up + fore - 0.05:
        k = up / (up + fore)
        return (s[0] + dx * k, s[1] + dy * k)
    d = max(d, abs(up - fore) + 0.05)
    a = (up * up - fore * fore + d * d) / (2 * d)
    hh = math.sqrt(max(0.0, up * up - a * a))
    mx, my = s[0] + dx * a / d, s[1] + dy * a / d
    c = [(mx - dy / d * hh, my + dx / d * hh), (mx + dy / d * hh, my - dx / d * hh)]
    return min(c) if back else max(c)


def seg_dist(p, a, b):
    vx, vy = b[0] - a[0], b[1] - a[1]
    L = vx * vx + vy * vy
    u = 0.0 if L == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / L))
    return math.hypot(p[0] - a[0] - u * vx, p[1] - a[1] - u * vy), u


UPPER, FORE = 6.6, 6.4                                                  # his two arm bones


def parts(g, lie=False):
    """A letter grid of Joe's as a Fig with no head on it (unless it is bowed or on the floor, where the service drew the head: that one stays, as hair and face)."""
    f = Fig()
    f.lie = lie
    eye = None if lie else _eye(g)
    g = g.copy()
    if eye is not None:
        f.eye = eye
        for j, row in enumerate(HEAD):
            for i, c in enumerate(row):
                if c != '.':
                    g[eye[1] + j - 5, eye[0] + i - 5] = '.'
        f.neck = (eye[0] + 1.5, eye[1] + 6)
    # the head the service drew: the big clump of hair and everything skin or black that touches it
    head = set()
    if eye is None:
        cl = _clusters(np.isin(g, list('mcn')))
        assert cl, 'no head on a frame without the agreed one'
        head = set(cl[0])
        cx, cy = _mid(cl[0])
        for y in range(H):
            for x in range(W):
                if g[y, x] in 'mcnkipls' and g[y, x] != '.' and math.hypot(x - cx, y - cy) < 8.2 and _near(head, x, y, 2):
                    head.add((x, y))
                elif g[y, x] in 'hero' and math.hypot(x - cx, y - cy) < 8.8 and y < cy + 3.5 and _near(cl[0], x, y, 1):
                    head.add((x, y))                                     # (a light in his hair, not his jumper)
        f.neck = (cx, cy + 5)
    jeans = np.isin(g, list('dftq'))
    top_leg = min((y for y in range(H) if jeans[y].sum() >= 3), default=H)
    # the buckle
    gold = [c for c in _clusters(g == 's') if (_mid(c)[1] > f.neck[1] + 8 or lie) and not any(p in head for p in c)]
    f.belt = _mid(max(gold, key=lambda c: (len(c), _mid(c)[1]))) if gold else None
    if f.belt is None and not lie:                                       # (the run and the flinch draw it in another tone: the waist is where the legs begin)
        xs = [int(x) for y, x in zip(*np.nonzero(jeans)) if y <= top_leg + 1]
        f.belt = ((min(xs) + max(xs)) / 2.0, top_leg - 1)
    elif f.belt is None:
        f.belt = (HIP - 6, H - 5)
    # the two hands: clumps of skin off the head
    skin = np.isin(g, list('kip'))
    for x, y in head:
        skin[y, x] = False
    if f.neck and eye is not None:
        for y in range(int(f.neck[1]), int(f.neck[1]) + 2):             # (the neck, and the V under it)
            for x in range(W):
                if skin[y, x]:
                    f.put(x, y, 'neck', TONE[g[y, x]])
                    skin[y, x] = False
    hands = [c for c in _clusters(skin) if len(c) >= 3][:2]
    f_roles = {}
    if hands:
        lit = [sum(1 for x, y in c if g[y, x] == 'k') / len(c) for c in hands]
        near = 0
        if len(hands) == 2:                                             # the near hand is the lit one; the far one is in shade
            near = 0 if (lit[0], -_mid(hands[0])[0]) >= (lit[1], -_mid(hands[1])[0]) else 1
        elif lit[0] < 0.2 and _mid(hands[0])[0] > f.neck[0]:
            near = -1
        for i, c in enumerate(hands):
            role = 'hand' if i == near else 'hand2'
            for p in c:
                f_roles[p] = role
            if role == 'hand':
                f.hand = _mid(c)
            else:
                f.hand2 = _mid(c)
    # the near arm: two bones from the shoulder to the hand
    s = (f.neck[0] - 6.5, f.neck[1] + 4.5)
    f.shoulder = s
    e = bend(s, f.hand, UPPER, FORE) if f.hand is not None and not lie else None
    f.elbow = e
    hem_y = f.belt[1]
    for y in range(H):
        for x in range(W):
            c = g[y, x]
            if c == '.':
                continue
            if (x, y) in head:
                f.put(x, y, 'eye' if c == 'l' else ('hair' if c in 'mcnshero' else 'face'), 1 if c in 'hr' else min(2, TONE[c]))
                continue
            if (x, y) in f_roles:
                f.put(x, y, f_roles[(x, y)], TONE[c])
                continue
            if c in 'kip':
                if f.at(x, y) == R['neck']:
                    continue
                c = 'h' if y < hem_y + 1 else 'd'                       # a stray fleck of skin on his front or his knee
            if c == 'l' and (y < FEET - 9 or lie and x > HIP - 4) and not lie:
                c = 'q' if y > hem_y else 'g'                           # a black fleck high up is a fold, not a boot (a boot in the air behind him is kept below)
                if y > hem_y + 3:
                    f.put(x, y, 'shoe', 1)
                    continue
            if c in 'dftq':
                f.put(x, y, 'leg2' if c in 'fq' else 'leg', TONE[c])
                continue
            if c == 'l':
                f.put(x, y, 'shoe', 1)
                continue
            if c == 's':
                f.put(x, y, 'belt' if abs(y - f.belt[1]) <= 2 and abs(x - f.belt[0]) <= 3 or lie else 'knit', 1)
                continue
            if c in 'mcn':
                c = {'m': 'r', 'c': 'h', 'n': 'e'}[c]                   # (his hair's tones turn up as lights on the knit)
            if c in 'hero':
                f.put(x, y, 'knit', TONE[c])
                continue
            if c == 'j':
                f.put(x, y, 'low', 1)
                continue
            # a, b, g: a sleeve or the coat's body
            if e is not None and not lie:
                d1, _ = seg_dist((x, y), s, e)
                d2, u2 = seg_dist((x, y), e, f.hand)
                if min(d1, d2) <= 2.6 and (c != 'g' or d2 <= 2.2):
                    f.put(x, y, 'cuff' if d2 < d1 and u2 > 0.05 else 'sleeve', TONE[c])
                    continue
            if c == 'g' and abs(y - hem_y) <= 1.2 and not lie:
                f.put(x, y, 'hem', 3)
                continue
            f.put(x, y, 'body', TONE[c])
    if eye is None and not lie and f.hand is not None:                  # bent over, his jumper hangs out below the jacket behind: on them it is more of the coat
        for y in range(int(f.neck[1]) + 6, H):
            for x in range(int(f.hand[0]) + 1):
                if f.r[y, x] == R['knit']:
                    f.put(x, y, 'low', 2)
    if eye is None:                                                      # a fleck of his jumper's light on a cuff or by a hand is only a light on the cloth
        for c in _clusters(f.r == R['knit']):
            if len(c) <= 2:
                for x, y in c:
                    f.put(x, y, 'body', 2)
    # the far arm: his far sleeve is the deep tone, a clump of it on the far side
    if not lie:
        for c in _clusters((f.r == R['body']) & (f.t == 3)):
            m = _mid(c)
            if len(c) >= 4 and m[0] > f.neck[0] + 1:
                for x, y in c:
                    f.put(x, y, 'sleeve2', 3)
        h2 = getattr(f, 'hand2', None)
        if h2 is not None:
            for y in range(H):
                for x in range(W):
                    if f.r[y, x] == R['sleeve2'] and math.hypot(x - h2[0], y - h2[1]) < 6.2:
                        f.r[y, x] = R['cuff2']
    # which leg is which: the far one is all shade; a boot belongs to the leg it hangs from
    return f



# ---- limbs drawn new --------------------------------------------------------------------------------------------------------------------------------


def drop_arm(f, near=True, far=True):
    """Takes an arm (or both) off a figure. The near one hung in front of the coat: the coat is whole behind it, out to six columns from the body's own line."""
    if near:
        f.clear(ARM)
        f.hand = f.elbow = None
        (nx, ny), (bx, by) = f.neck, f.belt
        for y in range(int(ny) + 2, int(round(by))):
            u = max(0.0, min(1.0, (y - ny) / max(1.0, by - ny)))
            edge = int(round(nx + (bx - nx) * u - 5.5 + (1.5 if y < ny + 4 else 0.0)))
            xs = [x for x in range(W) if f.r[y, x] in TORSO]
            if not xs:
                continue
            for x in range(min(xs), edge):                               # what the arm left hanging outside it
                f.put(x, y, 0, 0)
            low = y > by - 5.5
            for x in range(edge, max(xs)):
                if not f.r[y, x]:
                    f.put(x, y, 'low' if low else 'body', 1)
            if f.r[y, edge] in (R['body'], R['low']):
                f.put(edge, y, 'body', 2)
    if far:
        f.clear(ARM2)
        f.hand2 = None
    return f


# Their back to us, standing at something: laid out by hand on the proportions of Joe's walk up the stairs, one pixel in from each side of the cell's middle line being the spine. S the arm on the left, T the one on
# the right (in shade), s t their cuffs, H G the hands, B the coat with v its folds, w e its skirt and hem, d f q the legs, l the heels.
BEHIND = '''
............NNNN............
............NNNN............
...........vBBBBv...........
........SvBBBBBBBBvT........
.......SSBBBBBBBBBBTT.......
......SSSvBBBBBBBBvTTT......
......SSSvBBBBBBBBvTTT......
......SSSvBBBBBBBBvTTT......
......SSSvBBBBvBBBvTTT......
......SSSvBBBBvBBBvTTT......
......SSSvBBBBBBBBvTTT......
......sssvBBBBBBBBvttt......
......sssvBBBBBBBBvttt......
......sssvBBBBBBBBvttt......
......sssvBBBBBBBBvttt......
......sssvwwwwwwwwvttt......
......HHHvwwwwwwwwvGGG......
......HHHvwwwwwwwwvGGG......
......HHHvwwwwwwwwvGGG......
.......HHwwwwwwwwwwGG.......
.........eeeeeeeeee.........
.........ddfffffffd.........
.........ddffqqffdd.........
.........ddfq..qfdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........ddf....fdd.........
.........lll....lll.........
.........lll....lll.........
.........lll....lll.........'''
BEHIND_AS = {'N': ('neck', 1), 'S': ('sleeve2', 1), 'T': ('sleeve2', 2), 's': ('cuff2', 1), 't': ('cuff2', 2), 'H': ('hand2', 1), 'G': ('hand2', 2), 'B': ('body', 1), 'v': ('body', 2), 'w': ('low', 1), 'e': ('hem', 3),
             'd': ('leg', 1), 'f': ('leg2', 2), 'q': ('leg2', 3), 'l': ('shoe', 1)}


def behind(raised=False):
    """A figure with its back to us; `raised` = without the right arm, which is up at something (`lift` puts it on)."""
    f = Fig()
    f.back = True
    rows = BEHIND.strip('\n').split('\n')
    y0, x0 = H - len(rows), HIP - 14
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            if c != '.' and not (raised and c in 'TtG'):
                role, tone = BEHIND_AS[c]
                if tone == 1 and c in 'Bw' and i == 17 or tone == 2 and c in 'TtG' and row[i + 1] != '.':
                    tone = 3 - tone                                      # the side away from the light: the coat's last column, and the sleeve only along its outside
                f.put(x0 + i, y0 + j, role, tone)
    f.neck, f.belt = (HIP - 0.5, y0 + 1), (HIP - 0.5, y0 + 20)
    return f


def raised_arms():
    """{(frame, 'near' | 'far'): {(dx, dy) from the neck: (role, tone)}}: his own arms held up, from the frames where he reaches for the banister (straight out, right up, half up). He has his back to us there; a sleeve is a
    sleeve. Every raised arm the neighbours have is one of these (round 61): the ones laid along two bones by hand looked broken at the elbow, and the owner saw it ("disabled joints")."""
    import cast_parts as CP
    row, out = CP.shots()['vault_up'], {}
    for i in (2, 3, 4):
        f = CP.figure('vault_up', i, row[i])
        nx, ny = int(math.floor(f.neck[0])), int(f.neck[1])
        for side in ('near', 'far'):
            cells = {}
            for y in range(H):
                for x in range(W):
                    role = NAME[f.r[y, x]]
                    dx, dy = x - nx, y - ny
                    if role in ('none', 'neck', 'leg', 'leg2', 'shoe') or dy > 7 or not (dx <= -5 if side == 'near' else dx >= 6):
                        continue
                    kind = 'hand' if role in ('hand', 'hand2') else 'sleeve'
                    cells[(dx, dy)] = (kind, int(f.t[y, x]))
            hand = [q for q, v in cells.items() if v[0] == 'hand']
            for q, v in list(cells.items()):
                if v[0] == 'sleeve' and any(abs(q[0] - a) + abs(q[1] - b) <= 2 for a, b in hand):
                    cells[q] = ('cuff', v[1])
            out[(i, side)] = cells
    return out


def lift(f, cells, near=True, dx=0, dy=0, over=True, dark=0):
    """One of those arms on `f`, from its own neck."""
    nx, ny = int(math.floor(f.neck[0])) + dx, int(f.neck[1]) + dy
    tail = '' if near else '2'
    hand = []
    for (a, b), (kind, t) in cells.items():
        q = (nx + a, ny + b)
        if over or not f.at(*q):
            f.put(q[0], q[1], kind + tail, min(3, t + dark if kind != 'hand' else t))
        if kind == 'hand':
            hand.append(q)
    at = (sum(q[0] for q in hand) / len(hand) + 0.5, sum(q[1] for q in hand) / len(hand) + 0.5)
    if near:
        f.hand, f.shoulder = at, (f.neck[0] - 5.0, f.neck[1] + 5.0)
        low = max(b for _, b in cells)
        side = [a for a, b in cells if b >= low - 5]
        f.elbow = (nx + sum(side) / len(side), ny + low - 2.0)
    else:
        f.hand2 = at
    return f


def on_legs(top, legs):
    """`top`'s figure from the belt up on `legs`' legs: the two belts laid on one another."""
    out = legs.copy()
    dx, dy = int(round(top.belt[0] - legs.belt[0])), int(round(top.belt[1] - legs.belt[1]))
    out.clear([v for k, v in R.items() if k not in ('none', 'leg', 'leg2', 'shoe', 'shoe2')])
    for y in range(H):
        for x in range(W):
            if top.r[y, x] and top.r[y, x] not in (R['leg'], R['leg2'], R['shoe'], R['shoe2']) and (y <= top.belt[1] + 1 or top.r[y, x] in ARM + ARM2):      # (a dark speck by a lifted foot of his is not cloth)
                out.put(x - dx, y - dy, int(top.r[y, x]), int(top.t[y, x]))
    for k in ('eye', 'neck', 'belt', 'hand', 'elbow', 'shoulder'):
        v = getattr(top, k, None)
        setattr(out, k, None if v is None else (v[0] - dx, v[1] - dy))
    out.face = top.face
    for blob in _clusters(~np.isin(out.r, [R[v] for v in ('none', 'leg', 'leg2', 'shoe', 'shoe2', 'hand', 'hand2')])):
        if len(blob) <= 3:                                               # (nor is one level with his hem)
            for x, y in blob:
                out.put(x, y, 0, 0)
    return out


def lean(f, k):
    """The figure above the belt sheared `k` columns forward at the head."""
    out = f.copy()
    by, ny = int(f.belt[1]), int(f.neck[1])
    out.r[:by + 1] = 0
    out.t[:by + 1] = 0
    sh = lambda y: int(round(k * max(0.0, min(1.0, (by - y) / float(by - ny)))))
    for y in range(by + 1):
        for x in range(W):
            if f.r[y, x]:
                out.put(x + sh(y), y, int(f.r[y, x]), int(f.t[y, x]))
    for a in ('eye', 'neck', 'hand', 'elbow', 'shoulder', 'hand2'):
        v = getattr(f, a, None)
        if v is not None and v[1] <= by + 1:
            setattr(out, a, (v[0] + sh(int(v[1])), v[1]))
    return out


# ---- every animation --------------------------------------------------------------------------------------------------------------------------------
def animations():
    """{name: {'figs': [...], 'ms': [...], 'loop': bool, 'speed': the ground speed (world px/s) its feet are right for}} on Joe's own body."""
    src = load()
    P = {k: [None] * len(v) for k, v in src.items()}
    for k, gs in src.items():
        for i, g in enumerate(gs):
            if k == 'idle' and i == 3:
                f = parts(gs[0])
                f.face = 'blink'
            else:
                f = parts(g, lie=(k == 'death' and i >= 5))
            if k == 'dying_idle' and getattr(f, 'hand2', None) is not None and f.hand is not None and f.hand2[0] < f.hand[0]:
                f = _swap_hands(g, f)
            P[k][i] = f
    A = {}

    def add(name, figs, ms, loop=True, speed=0.0):
        A[name] = {'figs': figs, 'ms': ms if isinstance(ms, list) else [ms] * len(figs), 'loop': loop, 'speed': speed}

    up, down = P['idle'][0], P['idle'][4]
    # ---- his own clips
    add('Idle', [f.copy() for f in P['idle']], [330, 330, 330, 130, 330, 330, 330, 330])
    meta = json.load(open(os.path.join(ROOT, 'assets', 'players', 'joe_v2', 'walk.json'), encoding='utf-8'))
    add('Walk', P['walk'], 1000.0 / 12.0, speed=meta['walks']['se2']['design_speed'])
    add('Run', P['run'], 1000.0 / 14.0, speed=meta['runs']['se']['design_speed'])
    # ---- a careful step: his short-stepping legs under a body that is not hurt, the arms swinging half as far (the walk's own quieter frames)
    clips = json.load(open(os.path.join(ROOT, 'assets', 'players', 'joe_v2', 'clips.json'), encoding='utf-8'))['clips']
    small = [on_legs(P['walk'][(7, 7, 6, 2, 2, 2, 6, 7)[k]], P['dying_walk'][k]) for k in range(8)]
    add('Step', small, 125, speed=float(clips['dying_walk']['design_speed']))
    add('Down', P['crouch_down'][1:5], 60, loop=False)
    add('Hurt', [P['hurt'][0], P['hurt'][1], P['hurt'][2], P['hurt'][3]], [90, 90, 80, 80], loop=False)
    for f in A['Hurt']['figs'][:2]:
        f.face = 'ow'
    add('Wounded', P['dying_idle'][1:], 170)
    add('Limp', P['dying_walk'], 125, speed=float(clips['dying_walk']['design_speed']))
    add('Death', P['death'], [90, 110, 150, 150, 170, 110, 110, 130, 400], loop=False)
    P['death'][1].face = 'ow'
    # ---- crouched and quiet: his crouch without the arm he feels ahead with
    low = drop_arm(P['crouch_down'][8].copy(), near=False, far=True)
    crouch = [low.copy(), low.copy(), low.copy(), low.copy()]
    crouch[2].shift(0, 1, (0, int(low.belt[1]) - 4))
    crouch[2].put(int(low.belt[0]), int(low.belt[1]) - 4, 'knit', 1)
    crouch[3].face = 'blink'
    add('Crouch', crouch, [700, 260, 700, 130])
    # ---- down on the floor with the arms over the head
    up_arms = raised_arms()
    ball = drop_arm(P['crouch_down'][8].copy(), near=True, far=True)
    cow = []
    for k in range(4):
        f = ball.copy()
        f.eye = (f.eye[0] + 1, f.eye[1] + 4)
        f.face = 'shut'
        f.late = lambda g: _cover_head(g, up_arms)
        f.shake = (0, 1, 0, -1)[k]
        cow.append(f)
    add('Cower', cow, [90, 90, 90, 90])
    # ---- sat against whatever is behind them, a hand on the wound
    sit = []
    for k in range(4):
        f = P['dying_idle'][3 + (0, 1, 2, 1)[k]].copy()
        sit.append(_sit(f, P['death'][8], k))
    add('Sit', sit, [520, 420, 520, 420])
    # ---- and going over backwards from there: the fall's own last frames turned about, the face up
    over = [sit[0].copy()]
    over[0].face = 'shut'
    for k in (5, 6, 7, 8):
        f = P['death'][k].copy()
        f.supine = True
        over.append(f)
    add('Slump', over, [420, 110, 110, 130, 400], loop=False)
    # ---- on their knees, the head down
    add('Kneel', [P['death'][3].copy(), P['death'][4].copy(), P['death'][4].copy(), P['death'][3].copy()], [900, 260, 900, 260])
    # ---- a thing in the hand, held ready: the fist he runs with, up in front of the chest, on planted feet; and the blow, out of the same strides of his: the elbow drawn back, the fist through, the hand low across him
    wide, run = P['walk'][3], P['run']
    bare, bare2 = drop_arm(up.copy(), far=False), drop_arm(down.copy(), far=False)

    def out_of(top, k, ang=None, face='', legs=wide):
        """A body of his on other legs, brought `k` columns more upright or further over, what is held in the near fist pointing `ang` degrees."""
        f = lean(on_legs(top, legs), k)
        f.face = face
        f.grip = None if ang is None else (f.hand[0], f.hand[1], ang)
        return f

    def breath(f):
        f = f.copy()
        f.shift(0, 1, (0, int(f.belt[1]) - 5))
        f.put(int(round(f.belt[0])), int(f.belt[1]) - 5, 'knit', 1)
        if getattr(f, 'grip', None):
            f.grip = (f.grip[0], f.grip[1] + 1, f.grip[2] + 2)
        return f
    out_ahead = {}                                                       # his far arm thrown forward: what stands clear of his chest
    f = run[6]
    for y in range(int(f.neck[1]) + 2, int(f.neck[1]) + 12):
        for x in range(int(f.neck[0]) + 5, W):
            if f.r[y, x]:
                out_ahead[(x - int(math.floor(f.neck[0])), y - int(f.neck[1]))] = ('hand' if f.r[y, x] == R['hand2'] else ('cuff' if f.r[y, x] == R['cuff2'] else 'sleeve'), int(f.t[y, x]))
    ready = out_of(run[3], -4, -58)

    def up_and_back(i, ang):
        """The arm raised to strike: upright, one arm over the head. (It was the widest frames of his run stood up straight, both arms out sideways from a squashed chest: "horrors from the thing", owner round 68.)"""
        f = lift(on_legs(bare, wide), up_arms[(i, 'near')])
        f.grip = (f.hand[0], f.hand[1], ang)
        return f
    add('Guard', [ready, breath(ready)], [420, 420])
    add('Swing', [up_and_back(4, -104), up_and_back(3, -122), out_of(run[2], -2, -50, 'ow'), out_of(run[3], 0, 14, 'ow'), out_of(run[4], -1, 50), out_of(run[3], -3, -30)], [90, 200, 60, 90, 90, 90], loop=False)
    # ---- and coming on with it raised: a careful step, a brisk one
    for name, legs, ms, speed in (('Advance', P['dying_walk'], 125, float(clips['dying_walk']['design_speed'])), ('Charge', P['walk'], 1000.0 / 12.0, meta['walks']['se2']['design_speed'])):
        add(name, [out_of(run[3], -4 if name == 'Advance' else -2, (-58, -57, -56, -56, -60, -58, -56, -56)[k], legs=legs[k]) for k in range(8)], ms, speed=speed)
    # ---- a gun: the fist out ahead and the other arm thrown forward to steady it
    def point(k, ang, dx=0, dy=0):
        f = lift(out_of(run[2], k), out_ahead, near=False, dx=dx, dy=dy, over=False, dark=1)
        f.grip = (f.hand2[0] - 0.5, f.hand2[1] + 0.5, ang)
        return f
    aim = point(-3, 0)
    low = breath(aim)
    low.grip = (aim.grip[0], aim.grip[1] + 1, 0)
    add('Aim', [aim, low], [420, 420])
    add('Shoot', [point(-3, 0), point(-5, -24), point(-4, -9)], [350, 80, 110], loop=False)
    # ---- standing at the lift with their back to us, now and then looking up at the number over the doors; and a fist on them
    wait = [behind() for _ in range(4)]
    for k in (1, 3):                                                     # a breath out
        wait[k].shift(0, 1, (0, int(wait[k].neck[1]) + 14))
    wait[3].face = 'up'
    add('Wait', wait, [900, 800, 900, 1500])
    add('Knock', [lift(behind(True), up_arms[(i, 'far')], near=False) for i in (4, 3, 3, 4)], [70, 70, 110, 80], loop=False)
    # ---- calling for help: an arm swung up over the head and down again
    sh = []
    for k, i in enumerate((3, 4, 3, 4)):                                  # (never the arm straight out behind the shoulder: a peg)
        f = lift(on_legs(bare if k % 2 == 0 else bare2, wide), up_arms[(i, 'near')])
        f.face = 'open'
        f.grip = (f.hand[0], f.hand[1], (-100, -92, -100, -92)[k])
        sh.append(f)
    add('Shout', sh, 130)
    # ---- please: down on bent knees, both hands out in front
    pl = [P['crouch_down'][k].copy() for k in (2, 1, 2, 3)]
    pl[0].face = 'open'
    add('Plead', pl, [260, 200, 260, 200])
    # ---- holding something out (his far hand, open: in the shade it came out one flat square, so it is a column narrower with its underside darker)
    for f in P['grab']:
        ys, xs = np.nonzero(f.r == R['hand2'])
        if len(xs) and xs.max() - xs.min() >= 3:
            for x, y in zip(xs, ys):
                if x == xs.max():
                    f.put(int(x), int(y), 0, 0)
                elif y == ys.max() or x == xs.min():
                    f.t[y, x] = 2
    add('Give', [P['grab'][0], P['grab'][1], P['grab'][5], P['grab'][6], P['grab'][3]], [90, 420, 420, 120, 100], loop=False)
    add('Offer', [P['grab'][1].copy(), P['grab'][5].copy()], [620, 620])
    return A


def _swap_hands(g, f):
    """The hand on the belly is the FAR arm's (its sleeve is the dark one that comes round from behind): the near hand is the one that hangs."""
    want = f.hand2
    a, b = f.r == R['hand'], f.r == R['hand2']
    f.r[a], f.r[b] = R['hand2'], R['hand']
    f.clear([])                                                          # (the sleeves are sorted again below)
    f.hand, f.hand2 = want, f.hand
    s, e = f.shoulder, bend(f.shoulder, f.hand, UPPER, FORE)
    f.elbow = e
    for y in range(H):
        for x in range(W):
            if f.r[y, x] in (R['sleeve'], R['cuff'], R['body']) and g[y, x] in 'ab':
                d1, _ = seg_dist((x, y), s, e)
                d2, u2 = seg_dist((x, y), e, f.hand)
                f.r[y, x] = (R['cuff'] if d2 < d1 and u2 > 0.05 else R['sleeve']) if min(d1, d2) <= 2.6 else R['body']
            elif g[y, x] in 'go' and f.r[y, x] in (R['sleeve'], R['cuff'], R['body'], R['knit'], R['cuff2']) and x > f.neck[0] + 1.5 and y < f.belt[1] - 1:
                f.r[y, x], f.t[y, x] = R['cuff2'] if math.hypot(x - f.hand2[0], y - f.hand2[1]) < 5 else R['sleeve2'], 3
    return f


def _cover_head(f, arms):
    """The arms of somebody cowering, laid over the head once it is on: a hand on either side of the crown."""
    lift(f, arms[(4, 'far')], near=False, dx=-3, dy=1, dark=1)
    lift(f, arms[(4, 'near')], dx=3, dy=1)


def _sit(f, lying, k):
    """`f`'s body sat on the floor, the legs straight out ahead: the legs of the figure lying down, turned about."""
    out = f.copy()
    out.clear([R[x] for x in ('leg', 'leg2', 'shoe', 'shoe2')])
    drop = FEET - 1 - int(round(f.belt[1]))
    out.shift(0, drop)
    out.shoulder = (f.shoulder[0], f.shoulder[1] + drop)
    out.hand2 = None if getattr(f, 'hand2', None) is None else (f.hand2[0], f.hand2[1] + drop)
    x0 = int(out.belt[0]) - 2
    near = ((0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1), (1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1), (1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1), (2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2))
    for i in range(15):                                                  # the far leg, a little bent, behind
        y = FEET - 4 - int(round(1.6 * math.sin(math.pi * i / 14.0)))
        for d in range(3):
            if not out.at(x0 + 3 + i, y + d) in TORSO:
                out.put(x0 + 3 + i, y + d, 'leg2', 2 if d < 2 else 3)
    for j, row in enumerate(near):
        for i, t in enumerate(row):
            out.put(x0 + 2 + i, FEET - 3 + j, 'leg', t)
    for j, w in enumerate((2, 2, 3, 3, 3)):                              # the boots, toes up
        for i in range(w):
            out.put(x0 + 17 + i, FEET - 6 + j, 'shoe2', 1 if j < 3 else 2)
            out.put(x0 + 16 + i, FEET - 4 + j, 'shoe', 1)
    out.face = ('', '', 'blink', '')[k]
    out.sit = True
    return out


# ---- builds -----------------------------------------------------------------------------------------------------------------------------------------
def rebuild(f, b):
    """Rows and columns out of (or into) the figure: {'legs': n, 'torso': n, 'wide': n}. A lying or kneeling figure keeps its height and gives in its length."""
    f = f.copy()
    if not b:
        return f
    legs, torso, wide = b.get('legs', 0), b.get('torso', 0), b.get('wide', 0)

    def rows(y, n):
        """`n` rows out (negative) or in (positive) at row y: everything above moves."""
        for _ in range(abs(n)):
            if n < 0:
                f.r[1:y + 1], f.t[1:y + 1] = f.r[:y].copy(), f.t[:y].copy()
            else:
                f.r[:y], f.t[:y] = f.r[1:y + 1].copy(), f.t[1:y + 1].copy()
        for k in ('eye', 'neck', 'belt', 'hand', 'elbow', 'shoulder', 'hand2'):
            v = getattr(f, k, None)
            if v is not None and v[1] < y + 0.5:
                setattr(f, k, (v[0], v[1] - n))
        if f.grip is not None and f.grip[1] < y + 0.5:
            f.grip = (f.grip[0], f.grip[1] - n, f.grip[2])

    if f.lie:
        return f
    if legs:
        leg_len = FEET - f.belt[1]
        if leg_len > 6:
            rows(int(f.belt[1] + leg_len * 0.55), legs)
    if torso and f.belt[1] - f.neck[1] > 12:
        rows(int(f.belt[1] - 7), torso)
    if wide:
        a, z = int(f.neck[1]) + 1, int(f.belt[1]) + 2                    # in the coat's near panel, on a line that leans when the body does
        (nx, ny), (bx, by) = f.neck, f.belt
        seam = lambda y: int(round(nx + (bx - nx) * max(0.0, min(1.0, (y - ny) / max(1.0, by - ny))))) - 3
        d = -1 if wide > 0 else 1
        for _ in range(abs(wide)):
            for y in range(a, min(z, H)):
                cx = seam(y)
                if d < 0:
                    f.r[y, 1:cx], f.t[y, 1:cx] = f.r[y, 2:cx + 1].copy(), f.t[y, 2:cx + 1].copy()
                else:
                    f.r[y, 2:cx + 1], f.t[y, 2:cx + 1] = f.r[y, 1:cx].copy(), f.t[y, 1:cx].copy()
            for k in ('hand', 'elbow', 'shoulder'):
                v = getattr(f, k, None)
                if v is not None and a <= v[1] < z and v[0] < seam(v[1]):
                    setattr(f, k, (v[0] + d, v[1]))
            if f.grip is not None and a <= f.grip[1] < z and f.grip[0] < seam(f.grip[1]):
                f.grip = (f.grip[0] + d,) + f.grip[1:]
    return f


# ---- colour -----------------------------------------------------------------------------------------------------------------------------------------
def rgb(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


CREAM, PLUM = (255, 240, 214), (44, 26, 58)


def _ramp(h):
    """A material in four tones (light, main, fold, deep), by the steps Joe's own coat and jeans take: the fold three quarters of the main, the deep one half, the shade drifting a little to violet."""
    if isinstance(h, (list, tuple)):
        return [rgb(x) if isinstance(x, str) else tuple(x) for x in h]
    m = rgb(h)
    dim = lambda k, t: mix(tuple(v * k for v in m), PLUM, t)
    return [mix(tuple(min(255, v * 1.14) for v in m), CREAM, 0.16), m, dim(0.77, 0.08), dim(0.54, 0.16)]


_RAMPS = {}


def ramp(h):
    k = tuple(h) if isinstance(h, list) else h
    if k not in _RAMPS:
        _RAMPS[k] = _ramp(h)
    return _RAMPS[k]


SKIN = {                                                                # light, main, shade (his own is the first)
    'pale': ('f0d8be', 'd4b094', 'b08c72', '8a6a56'),
    'rosy': ('f2cdb4', 'd8a288', 'b27a66', '8c5c50'),
    'grey': ('dccfbe', 'bca896', '96826f', '766452'),
    'tan': ('dcae84', 'ba8a62', '936848', '6e4c36'),
    'brown': ('b47e56', '93603e', '6e452d', '513224'),
    'dark': ('8c5c42', '6e4431', '513124', '3b241c'),
}
BLACK = (0, 0, 0)
MOUTH = (62, 20, 24)


# ---- what each of them has on -----------------------------------------------------------------------------------------------------------------------
def dress(f, p):
    """The figure `f` as the person `p`: an RGBA picture of the cell."""
    f = rebuild(f, p.get('build'))
    r, t = f.r, f.t
    img = np.zeros((H, W, 4), np.uint8)
    skin = ramp(SKIN[p['skin']])
    main, legs = ramp(p['main']), ramp(p['legs'])
    inner = ramp(p.get('inner', p['main']))
    slv = ramp(p.get('sleeve', p['main']))
    shoe, sole = ramp(p['shoe']), ramp(p.get('sole', '2a2226'))
    hair = ramp(p['hair'])
    hat = ramp(p.get('hat', p['main']))
    top = p.get('top', 'open')
    bx, by = f.belt
    nx, ny = f.neck
    tuck = p.get('tuck') and not f.lie
    axis = lambda y: nx + (bx - nx) * max(0.0, min(1.2, (y - ny) / max(1.0, by - ny)))
    back = getattr(f, 'back', False)

    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            img[y, x] = tuple(c[:3]) + (255,)

    # the skirt, or the skirts of a gown: laid over the legs, under the hands
    over = {}
    sk = p.get('skirt')
    low_pose = not f.lie and by > FEET - 10
    if sk and (f.lie or getattr(f, 'sit', False)):                        # off its feet: it lies along the legs from the hip
        cloth = ramp(sk.get('hex', p['main']))
        trunk = [int(x) for x in np.nonzero(np.isin(r, TORSO))[1]]
        hip = (min(trunk) if f.lie else int(bx))
        for y in range(H):
            for x in range(W):
                if NAME[r[y, x]] in ('leg', 'leg2'):
                    d = hip - x if f.lie else x - hip
                    if d <= sk['len'] + 2:
                        over[(x, y)] = cloth[3 if d >= sk['len'] + 1 else (2 if t[y, x] >= 2 else 1)]
    elif sk:
        cloth = ramp(sk.get('hex', p['main']))
        n = int(sk['len'])
        lo, hi = None, None
        rows = range(int(round(by)), min(FEET - 1, int(round(by)) + n + 1))
        for y in rows:
            xs = [x for x in range(W) if NAME[r[y, x]] in ('leg', 'leg2') or lo is None and r[y, x] in TORSO]
            if xs:                                                       # it hangs from the hips and is carried out by the legs, a column a row at the most: cloth, not a tent
                a, b = min(xs) - 1, max(xs) + 1
                lo, hi = (a, b) if lo is None else (max(lo - 1, min(lo, a)), min(hi + 1, max(hi, b)))
                if not low_pose:                                         # and only so far from the hips, whatever the feet are doing
                    reach = 6.5 + 0.75 * (y - by)
                    lo, hi = max(lo, int(bx - reach)), min(hi, int(bx + reach + 1))
            if lo is None:
                continue
            last = y == rows[-1]
            for x in range(lo, hi + 1):
                if NAME[r[y, x]] in ('hand', 'hand2', 'sleeve', 'cuff', 'sleeve2', 'cuff2') or (y <= by and r[y, x] not in TORSO):
                    continue
                if sk.get('open') and not low_pose and not back and bx + 0.5 < x < bx + 2.5 + (y - by) * 0.55 and y > by + 1:          # a gown falls open in front: the night things under it
                    continue
                w = (x - lo) / max(1.0, float(hi - lo))
                k = 3 if last else (2 if w > 0.72 or (x - lo) % 5 == 4 else (0 if (x - lo) % 5 == 1 and w < 0.5 and sk.get('pleat') else 1))
                over[(x, y)] = cloth[k]
                if sk.get('stripe') and (y - int(by)) % 4 == 2 and not last:
                    over[(x, y)] = ramp(sk['stripe'])[k]
    vlow = by - (5.5 if by - ny > 16 or f.lie else 3.0)                  # (bent double there is less shirt to show: the waist is at the hips)
    knit = {(int(x), int(y)) for y, x in zip(*np.nonzero(r == R['knit']))}

    def cloth_at(x, y, role, tone):
        """The cloth of a pixel of the top half: which ramp, which tone."""
        side = x - axis(y)
        if role in ('sleeve', 'cuff', 'sleeve2', 'cuff2'):
            if p.get('short') and role in ('cuff', 'cuff2'):
                return skin, (min(2, tone + 1) if role == 'cuff2' and tone < 3 else (2 if role == 'cuff2' else max(0, tone - 1)))
            return slv, (2 if role in ('sleeve2', 'cuff2') and sum(slv[1]) > 480 and not back else tone)               # (a white shirt's far arm is in shade, not in mourning)
        if tuck and y >= vlow and role in ('low', 'knit', 'hem', 'belt', 'body'):
            if y < vlow + 1.0:
                return ramp(p.get('strap', '3a2a24')), 1
            return legs, (2 if side > 2.5 or role == 'belt' else 1)
        if role == 'belt':
            return (ramp(p['buckle']), 1) if p.get('buckle') else ((inner, 2) if top == 'open' else (main, 3))
        if role == 'hem':
            return main, 3
        if role == 'low':
            return main, (2 if side > 3.6 or (p.get('rib') and x % 2 == 0 and y > by - 2.6) else 1)
        if role == 'knit':
            if top == 'open':
                return inner, tone
            return main, (2 if side > 3.2 or (p.get('rib') and x % 2 == 0 and by - 2.6 < y) else 1)
        # the coat's body: on a closed top the two edges of its opening are not there
        if top != 'open' and tone == 2 and any((x + d, y) in knit for d in (-1, 1)):
            return main, 1
        return main, tone

    pat = p.get('pattern')
    pcol = ramp(pat[1]) if pat else None
    ip = p.get('inner_pattern')
    icol = ramp(ip[1]) if ip else None

    def printed(kind, x, y, role, f=f):
        """Whether the cloth's second colour is at this pixel, on the body's own rows and columns so that a pattern leans with it."""
        v = math.floor(y - ny + 0.5)                                     # (not round(): it takes every half to the even number, and the spine sits on a half - a pinstripe came out plain)
        u = math.floor(x - axis(y) + 0.5)
        if role in ('sleeve', 'cuff') and f.elbow is not None and f.hand is not None:
            d1, u1 = seg_dist((x, y), f.shoulder, f.elbow)
            d2, u2 = seg_dist((x, y), f.elbow, f.hand)
            v = math.floor(3.5 + (u1 * UPPER if d1 <= d2 else UPPER + u2 * FORE))
        if kind == 'stripes':
            return v % 4 in (2, 3)
        if kind == 'thin':
            return v % 3 == 0
        if kind == 'check':
            return v % 4 == 0 or u % 4 == 0
        if kind == 'band':
            return 6 <= v <= 7 and role in ('body', 'knit')         # (two rows: four became a slab across him whenever he bent)
        if kind == 'pin':
            return u % 2 == 0
        if kind == 'diamond':
            return (abs(u) + abs((v % 8) - 4)) % 8 in (3, 4) and role in ('body', 'knit', 'low')
        raise ValueError(kind)

    def cloth(x, y, role, tone, f=f):
        """The colour of a pixel of the top half, with what is printed on it."""
        cl, k = cloth_at(x, y, role, tone)
        arm_ = role in ('sleeve', 'cuff', 'sleeve2', 'cuff2')
        if pat and cl in (main, slv) and role not in ('hem', 'belt') and not (arm_ and p.get('sleeve')) and not (f.lie and pat[0] in ('check', 'pin')) and printed(pat[0], x, y, role, f):
            cl = pcol
        if ip and cl is inner and printed(ip[0], x, y, role, f):
            cl = icol
        return cl[k]

    under = [int(x) for x in np.nonzero(np.isin(r[min(H - 1, int(by) + 1):int(by) + 4], (R['leg'], R['leg2'])))[1]] if tuck else []
    seat = (min(under), max(under)) if under and abs(nx - bx) <= 3 and not low_pose else None      # (standing up: bent over or on his knees the shirt has ridden out of them)
    for y in range(H):
        for x in range(W):
            role, tone = NAME[r[y, x]], int(t[y, x])
            if role == 'none':
                continue
            if role in ('hand', 'neck', 'face'):
                put(x, y, skin[tone])
            elif role == 'hand2':
                put(x, y, skin[max(1, tone)])
            elif role == 'eye':
                put(x, y, BLACK)
            elif role == 'hair':
                put(x, y, _bowed_hair(p, tone, hair, hat, skin))
            elif role in ('leg', 'leg2'):
                c = legs[tone]
                if p.get('leg_stripe') and role == 'leg' and (_outer_leg(r, x, y) or back and r[y, x + 1] not in (R['leg'], R['leg2']) and x > bx):
                    c = rgb(p['leg_stripe'])
                if p.get('leg_pattern') and (math.floor(y - by + 0.5) % 4 in (1, 2)) and not f.lie:
                    c = ramp(p['leg_pattern'])[tone]
                put(x, y, c)
            elif role in ('shoe', 'shoe2'):
                low = f.at(x, y + 1) not in (R['shoe'], R['shoe2'])
                put(x, y, sole[1] if low and p.get('sole') else shoe[2 if low or role == 'shoe2' else 1])
            elif tuck and role in ('hem', 'low', 'knit', 'body') and y >= vlow + 1 and seat and not seat[0] <= x <= seat[1]:
                continue                                                 # (the coat hung wider than the trousers it is tucked into)
            else:
                put(x, y, cloth(x, y, role, tone))
    for (x, y), c in over.items():
        put(x, y, c)
    if back:
        _from_behind(f, p, put, axis, r, skin, hair, hat)
    elif not f.lie and f.eye is not None:
        _details(f, p, put, axis, r, skin)
        rows = []
        _head(f, p, lambda x, y, c: (rows.append(y), put(x, y, c)), skin, hair, hat)
        f.head_top = min(rows)
        if f.hand is not None and f.hand[1] < ny + 4:                    # an arm raised past the head is on our side of it
            for y in range(H):
                for x in range(W):
                    if r[y, x] in ARM:
                        role, tone = NAME[r[y, x]], int(t[y, x])
                        put(x, y, skin[tone] if role == 'hand' else cloth(x, y, role, tone))
        late = getattr(f, 'late', None)
        if late is not None:
            g = Fig()
            g.neck, g.eye, g.belt = f.neck, f.eye, f.belt
            late(g)
            for y in range(H):
                for x in range(W):
                    if g.r[y, x]:
                        role, tone = NAME[g.r[y, x]], int(g.t[y, x])
                        put(x, y, skin[tone if role == 'hand' else max(1, tone)] if role in ('hand', 'hand2') else cloth(x, y, role, tone, g))
        if getattr(f, 'shake', 0):
            img = np.roll(img, f.shake, axis=1)
    if f.eye is None and not back:
        _bowed_extra(f, p, put, hair, hat, skin)
    if getattr(f, 'supine', False):                                      # gone over backwards: the lying figure turned about, the head with its face to the ceiling
        head = np.isin(r, (R['hair'], R['face'], R['eye']))
        if head.any():
            ys, xs = np.nonzero(head)
            y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
            box = img[y0:y1 + 1, x0:x1 + 1].copy()
            mask = head[y0:y1 + 1, x0:x1 + 1]
            img[y0:y1 + 1, x0:x1 + 1][mask] = 0
            up = box[::-1]
            img[y0:y1 + 1, x0:x1 + 1][mask[::-1]] = up[mask[::-1]]
        img = img[:, ::-1].copy()
    return Image.fromarray(img, 'RGBA'), f


def _outer_leg(r, x, y):
    """The near leg's outer edge on this row: where a tracksuit's stripe runs."""
    return r[y, x - 1] not in (R['leg'], R['leg2']) and r[y, x + 1] in (R['leg'], R['leg2'])


def _bowed_hair(p, tone, hair, hat, skin):
    """The hair of a head the service drew bowed or face down, as this person's: a crown that is bald, or covered, is not hair."""
    kind = p['head']
    if kind in ('scarf', 'hood'):
        return hat[(0, 1, 2)[tone]]
    if kind == 'beanie':
        return hat[1] if tone == 0 else hair[tone]
    if kind in ('beard_old', 'tufts'):
        return skin[0] if tone == 0 else hair[tone]
    return hair[(0, 1, 2)[tone]] if tone else mix(hair[0], hair[1], 0.55)


def _bowed_extra(f, p, put, hair, hat, skin):
    """What falls off a bowed head, or lies round it on the floor: long hair, a bun."""
    xs = [(int(x), int(y)) for y, x in zip(*np.nonzero(f.r == R['hair']))]
    if not xs:
        return
    x0, x1, y0, y1 = min(a for a, _ in xs), max(a for a, _ in xs), min(b for _, b in xs), max(b for _, b in xs)
    k = p['head']
    if k in ('bun', 'ethel'):
        # the knot of it sits on the back of the crown, which is the top now: round, and half sunk in the hair
        cx, cy = (x0, y0 - 2) if not f.lie else (x1 - 3, y0 - 1)
        for j, row in enumerate(('.CMC.', 'CMMCN', 'CCCCN', '.NCN.')):
            for i, c in enumerate(row):
                if c != '.' and (cy + j < H):
                    put(cx + i, cy + j, hair['MCN'.index(c)])
    elif k in ('scarf', 'hood') and not f.lie:                           # wrapped round the neck and over the shoulders, whichever way the head hangs; and no fringe
        eyes = [(int(x), int(y)) for y, x in zip(*np.nonzero(f.r == R['eye']))]
        ex, ey = min(q[0] for q in eyes), max(q[1] for q in eyes)
        face = [(int(x), int(y)) for y, x in zip(*np.nonzero(f.r == R['face'])) if x >= ex - 2]
        low = max(q[1] for q in face)
        for y in range(H):
            for x in range(W):
                role = f.at(x, y)
                if role == R['face']:
                    if x < ex - 1 or y >= max(ey + 3, low):              # the cheek's edge and the chin are under it
                        put(x, y, hat[2 if y < low else 1])
                elif role in TORSO + (R['neck'], R['sleeve']):
                    d = min(math.hypot((x - q[0]) * 0.8, y - q[1]) for q in face)
                    if d < 3.6 and y > ey - 3:
                        put(x, y, hat[2 if d > 2.7 else (0 if d < 1.4 and x < ex + 1 else 1)])
    elif k in ('long', 'bob', 'curls'):
        if f.lie:                                                        # spread on the floor beyond the crown
            for dx, dy, c in ((0, -1, 2), (1, -1, 1), (2, -1, 2), (3, 0, 2), (0, 0, 1), (1, 0, 1), (2, 0, 2), (4, 0, 2), (0, -2, 1), (1, -2, 2), (5, 0, 2) if k == 'long' else (2, 0, 2)):
                if not _taken(f, x1 + dx, FEET + dy):
                    put(x1 + dx, FEET + dy, hair[c])
        else:
            for i in range(5 if k == 'long' else 2):
                for dx, c in ((0, 2), (1, 1), (2, 1)):
                    put(x1 - 3 + dx, y1 + i, hair[c])


def _taken(f, x, y):
    return f.at(x, y) in (R['hand'], R['hand2'], R['face'])


def _details(f, p, put, axis, r, skin):
    """What is worn over the cloth: a collar, a tie, an apron, a name badge, a sash, a stain."""
    nx, ny = f.neck
    bx, by = f.belt
    top = (R['body'], R['knit'], R['low'], R['hem'], R['belt'])
    on = lambda x, y: f.at(x, y) in top
    if p.get('collar'):
        c = ramp(p['collar'])
        for dx, dy, k in ((-2, 1, 0), (-1, 1, 0), (-1, 2, 1), (3, 1, 1), (2, 1, 0), (2, 2, 1), (-2, 0, 1), (3, 0, 1)):
            put(int(round(nx)) + dx, int(ny) + dy, c[k])
    if p.get('tie'):
        c = ramp(p['tie'])
        for v in range(2, int(by - ny) - (6 if p.get('tuck') else 2)):
            y = int(ny) + v
            x = int(round(axis(y)))
            for d, k in ((0, 1), (1, 2)):
                if on(x + d, y) and not (v > 9 and v % 5 == 0 and d == 1):
                    put(x + d, y, c[0 if v == 2 else k])
    if p.get('buttons'):
        c = rgb(p['buttons'])
        for v in range(4, int(by - ny) - 1, 4):
            y = int(ny) + v
            x = int(round(axis(y))) + 1
            if on(x, y):
                put(x, y, c)
    if p.get('strings'):
        c = rgb(p['strings'])
        for d, n in ((0, 6), (3, 5)):
            for v in range(2, n):
                y = int(ny) + v
                x = int(round(axis(y))) - 1 + d
                if on(x, y):
                    put(x, y, c)
    if p.get('sash'):
        c = ramp(p['sash'])
        y = int(round(by)) - 5
        for x in range(W):
            for d in (0, 1):
                if f.at(x, y + d) in top:
                    put(x, y + d, c[1 if d == 0 else 2])
        x = int(round(axis(y)))
        for d, n in ((-1, 7), (1, 5)):
            for v in range(1, n):
                if f.at(x + d, y + v) not in ARM + ARM2:
                    put(x + d, y + v, c[1 if d < 0 else 2])
    if p.get('apron'):
        c = ramp(p['apron'])
        y0 = int(ny) + 6
        for y in range(y0, int(round(by)) + 7):
            a = axis(min(y, by))
            half = 3 if y < y0 + 5 else 5
            for x in range(int(round(a)) - half, int(round(a)) + half + 1):
                if f.at(x, y) in top + (R['leg'], R['leg2']) or (y > by and f.at(x, y) == 0 and abs(x - a) < 4):
                    put(x, y, c[3 if y == int(round(by)) + 6 else (2 if x > a + half - 2 or x == int(round(a)) - half else (0 if x == int(round(a)) - 1 and y < by - 6 else 1))])
        for v in range(2, 6):
            for d in (-3, 3):
                if on(int(round(axis(ny + v))) + d, int(ny) + v):
                    put(int(round(axis(ny + v))) + d, int(ny) + v, c[2])
    if p.get('pocket'):
        c = ramp(p['pocket'])
        y = int(ny) + 7
        x = int(round(axis(y))) - 4
        for dx in range(3):
            for dy, k in ((0, 2), (1, 1)):
                if on(x + dx, y + dy):
                    put(x + dx, y + dy, c[k])
    if p.get('blood') and f.elbow is not None:                           # a bitten arm: the sleeve soaked from the wrist up, and where it lay against him
        wet = [(int(x), int(y)) for y, x in zip(*np.nonzero(r == R['cuff']))]
        for x, y in wet:
            put(x, y, (84, 14, 20) if (x * 3 + y * 5) % 7 < 3 else (122, 24, 26))
        for x, y in wet:
            for q in ((x + 1, y), (x + 2, y + 1)):
                if f.at(*q) in top and (q[0] + q[1]) % 3:
                    put(q[0], q[1], (96, 26, 32))


def _from_behind(f, p, put, axis, r, skin, hair, hat):
    """What shows of them with their back to us: the collar's fold, a sash or an apron's strings tied behind, the back of the head."""
    nx, ny = f.neck
    bx, by = f.belt
    top = (R['body'], R['knit'], R['low'], R['hem'], R['belt'])
    x0 = int(round(nx + 0.5))
    if p.get('collar'):
        c = ramp(p['collar'])
        for x in range(x0 - 3, x0 + 3):
            put(x, int(ny) + 1, c[0 if x < x0 + 1 else 1])
    for key, y in (('sash', int(round(by)) - 5), ('apron', int(round(by)) - 6)):
        if not p.get(key):
            continue
        c = ramp(p[key])
        for x in range(W):
            if f.at(x, y) in top:
                put(x, y, c[1])
                if key == 'sash':
                    put(x, y + 1, c[2])
        for dx, dy, k in ((-3, -1, 1), (-2, -1, 0), (-1, 0, 2), (0, 0, 2), (1, -1, 0), (2, -1, 1), (-2, 0, 1), (1, 0, 1), (-1, 1, 1), (-2, 2, 1), (-2, 3, 2), (0, 1, 1), (1, 2, 1), (1, 3, 1), (1, 4, 2)):
            put(x0 + dx, y + dy, c[k])                                   # the bow, its two ends hanging
        if key == 'apron':                                               # and the loop round the neck
            for d in (-3, 2):
                put(x0 + d, int(ny) + 2, c[2])
    g = NH.grid(p['head'], back=True)
    rim = rgb(p.get('rim', '3a3034'))
    col = {'M': hair[0], 'C': hair[1], 'N': hair[2], 'K': skin[1], 'I': skin[2], 'P': skin[2], 'h': hat[1], 'g': hat[0], 'j': hat[2], 'o': rim}
    rows = []
    up = 1 if f.face == 'up' else 0                                      # looking up: the crown comes back and down over the neck
    for j, row in enumerate(g):
        for i, c in enumerate(row):
            if c == '.' or (up and NH.BACK_NECK - 2 <= j <= NH.BACK_NECK - 1 and c in 'IKP'):
                continue
            X, Y = x0 - 7 + i, int(ny) + j - NH.BACK_NECK + up
            put(X, Y, col[c])
            rows.append(Y)
    f.head_top = min(rows)


def _head(f, p, put, skin, hair, hat):
    """The person's own head, its eyes on the frame's, with the look the frame asks for."""
    ex, ey = f.eye
    g = NH.grid(p['head'])
    rim = rgb(p.get('rim', '3a3034'))
    col = {'M': hair[0], 'C': hair[1], 'N': hair[2], 'K': skin[0], 'I': skin[1], 'P': skin[2], 'L': BLACK, 'W': (214, 224, 226), 'h': hat[1], 'g': hat[0], 'j': hat[2], 'o': rim, 'R': (150, 70, 62)}
    for j, row in enumerate(g):
        for i, c in enumerate(row):
            if c == '.':
                continue
            X, Y = ex + i - NH.EYE[0], ey + j - NH.EYE[1]
            if j > 12 and f.at(X, Y) in (R['hand'], R['hand2']):
                continue
            if c in 'LW' and j == NH.EYE[1] and f.face in ('blink', 'shut', 'ow'):
                c = 'K'
            put(X, Y, col[c])
    beard = p['head'] in ('beard_old', 'beanie', 'cropped')
    if f.face in ('ow', 'open'):
        w, h = (2, 1) if f.face == 'ow' else (2, 2)
        for a in range(w):
            for b in range(h):
                put(ex + 2 + a, ey + (4 if beard else 3) + b, MOUTH)


# ---- the people -------------------------------------------------------------------------------------------------------------------------------------
# Ids 1-6 are in saved games (a resident's or a survivor's `look`): never renumber. 21-24 are the quests' own people and are dealt to nobody else (data/quests.json).
PEOPLE = {
    1: {'name': 'bun', 'head': 'bun', 'hair': '7a4a32', 'skin': 'rosy', 'top': 'open', 'main': '3f7f86', 'inner': 'e2d6bc', 'legs': '4a4652', 'shoe': 'b06a62', 'sole': '6a3c3a', 'rib': True, 'build': {'legs': -1, 'torso': -1}},
    2: {'name': 'beard_old', 'head': 'beard_old', 'hair': 'b4b0a8', 'skin': 'rosy', 'top': 'open', 'main': '7a4a34', 'inner': 'd8c89c', 'inner_pattern': ('check', 'a8683c'), 'legs': '6a6250', 'shoe': '5a3a2c', 'buttons': None, 'build': {'wide': 1}},
    3: {'name': 'gown', 'head': 'goatee', 'hair': '3a2c28', 'skin': 'pale', 'top': 'open', 'main': '8a3440', 'inner': 'c8d2de', 'inner_pattern': ('pin', '7c93b4'), 'legs': 'aebccc', 'leg_pattern': None, 'shoe': '4c3a30', 'sole': 'c8b894',
        'skirt': {'len': 9, 'open': True}, 'sash': '6a2230', 'build': {'legs': 1, 'torso': 1}},
    4: {'name': 'long', 'head': 'long', 'hair': '2c2430', 'skin': 'pale', 'top': 'closed', 'main': 'd2788c', 'pattern': ('stripes', 'f0e2d8'), 'legs': '465a86', 'shoe': 'ece6da', 'sole': 'b8b0a4', 'rib': True, 'build': {'legs': -1, 'wide': -1}},
    5: {'name': 'beanie', 'head': 'beanie', 'hair': '5a3422', 'skin': 'rosy', 'hat': 'b4502e', 'top': 'open', 'main': '3e6a44', 'pattern': ('check', '27472f'), 'inner': 'd6d0c2', 'legs': '3e4658', 'shoe': '6a4a2c', 'sole': '2c2420', 'build': {'wide': 2}},
    6: {'name': 'hood', 'head': 'hood', 'hair': '6a4a30', 'skin': 'pale', 'hat': '7c8494', 'top': 'closed', 'main': '7c8494', 'strings': 'e4e2dc', 'legs': '34363e', 'leg_stripe': 'e4e2dc', 'shoe': 'f0eee8', 'sole': 'a8a6a2', 'rib': True, 'build': {'wide': -1}},
    7: {'name': 'scarf', 'head': 'scarf', 'hair': '2a2224', 'skin': 'tan', 'hat': 'c89a3e', 'top': 'closed', 'main': '5c4478', 'legs': '3a2c4a', 'shoe': '7a5a44', 'skirt': {'len': 10}, 'build': {'legs': -1, 'wide': -1}},
    8: {'name': 'curls', 'head': 'curls', 'hair': '2e211f', 'skin': 'dark', 'top': 'closed', 'main': 'd8a83a', 'legs': '3a2f3c', 'shoe': '8a4a3a', 'skirt': {'len': 6, 'hex': '4a6488'}, 'rib': True, 'build': {'wide': -1}},
    9: {'name': 'glasses', 'head': 'glasses', 'hair': '231c22', 'skin': 'brown', 'rim': '2a2428', 'top': 'shirt', 'main': 'dfe3e6', 'collar': 'f4f4f0', 'tie': '9a3440', 'tuck': True, 'legs': '4c4f5a', 'shoe': '2e2422', 'build': {}},
    10: {'name': 'cropped', 'head': 'cropped', 'hair': 'd2cec6', 'skin': 'dark', 'top': 'open', 'main': '46587c', 'inner': 'cfa24a', 'sleeve': 'dedace', 'collar': 'eeeae0', 'legs': '7a6a52', 'shoe': '4a3428', 'build': {'legs': 1}},
    11: {'name': 'fringe', 'head': 'fringe', 'hair': '1f1b24', 'skin': 'pale', 'top': 'closed', 'main': '2e3440', 'pattern': ('band', 'c8553d'), 'short': True, 'legs': '5c7a9c', 'shoe': 'd8d4ca', 'sole': '9a968e', 'build': {}},
    12: {'name': 'bob', 'head': 'bob', 'hair': 'b05a2c', 'skin': 'rosy', 'top': 'closed', 'main': '9fb8a2', 'apron': 'e8e0cc', 'legs': '5a4450', 'shoe': '7a4a4a', 'build': {'legs': -1, 'wide': 1}},
    21: {'name': 'ethel', 'head': 'ethel', 'hair': 'd6d2d0', 'skin': 'rosy', 'rim': 'b08a3c', 'top': 'open', 'main': 'a48ab4', 'inner': 'f0e8dc', 'buttons': '6a5478', 'legs': 'b89a86', 'shoe': '7a5464', 'sole': '4a3040', 'skirt': {'len': 8, 'hex': '6a5a5e', 'pleat': True}, 'build': {'legs': -3, 'torso': -2}},
    22: {'name': 'husband', 'head': 'tufts', 'hair': 'b6b0a8', 'skin': 'grey', 'top': 'shirt', 'main': 'aebccc', 'pattern': ('pin', '6e84a6'), 'collar': 'c8d2de', 'legs': 'aebccc', 'shoe': '6a4438', 'sole': 'c8b894', 'blood': True, 'build': {'legs': -1}},
    23: {'name': 'johnny', 'head': 'swept', 'hair': '4a3a34', 'skin': 'tan', 'top': 'open', 'main': '2e2a30', 'inner': 'a83c34', 'inner_pattern': ('check', '3a2a30'), 'buckle': 'd6b050', 'legs': '45587c', 'shoe': '7a5034', 'sole': '2c2420', 'build': {'legs': 1}},
    24: {'name': 'maintenance', 'head': 'cap', 'hair': '8e8a86', 'skin': 'tan', 'hat': '39434f', 'top': 'closed', 'main': '39597a', 'collar': 'e0b83a', 'buttons': 'c8ccd0', 'buckle': 'b8914a', 'legs': '33506f', 'shoe': '6e4c30', 'sole': '241e1c'},
    25: {'name': 'merchant', 'head': 'trilby', 'hair': '2e2620', 'skin': 'tan', 'hat': '4a4038', 'top': 'closed', 'main': '5e564a', 'collar': '7a705e', 'buttons': 'b8965a', 'buckle': 'b8965a', 'legs': '2e2c32', 'shoe': '3a2a22', 'sole': '1c1816',
         'skirt': {'len': 9}, 'build': {}},          # the man who trades from the lift (round 86): a long belted coat done up to the neck, a hat pulled down over his eyes
}


# ---- what they hold ---------------------------------------------------------------------------------------------------------------------------------
# Each drawn along +x from the fist at (0, 0), in Joe's pixels (he is 46 of them tall: one is about 4 cm), then turned to every 15 degrees by sampling the shape, never by turning a small picture: the pixels stay
# square and on the grid. The middle 3 x 3 is left out: that is the fist, which shows in front of the handle.
ANGLES = 24
WCELL = 71                                                              # odd: the fist's middle pixel is the cell's (35, 35)
WMID = WCELL // 2


def _poly(pts):
    def inside(x, y):
        hit = np.zeros(x.shape, bool)
        j = len(pts) - 1
        for i in range(len(pts)):
            (xi, yi), (xj, yj) = pts[i], pts[j]
            if yi != yj:
                hit ^= ((yi > y) != (yj > y)) & (x < (xj - xi) * (y - yi) / (yj - yi) + xi)
            j = i
        return hit
    return inside


def _taper(x0, x1, r0, r1):
    return lambda x, y: (x0 <= x) & (x <= x1) & (np.abs(y) <= r0 + (r1 - r0) * (x - x0) / float(x1 - x0))


# item id -> [(shape, colour above the middle line, colour below it)], drawn in order. The numbers are data/Items.json's.
HELD = {
    '001': [(_taper(-2.6, 2.6, 1.05, 1.05), '3a2c2a', '241a1c'), (_poly([(2.4, -1.6), (7.4, -1.6), (10.6, 1.3), (2.4, 1.3)]), '5f6a78', 'c9d2da')],                                                  # a kitchen knife
    '002': [(_taper(-3.4, 7.0, 1.0, 1.0), 'a8703c', '74482a'), (_poly([(5.6, -3.6), (8.8, -3.6), (8.8, 3.0), (5.6, 3.0)]), '8d949e', '5a606c')],                                                    # a hammer
    '003': [(_taper(-5.0, 2.6, 0.9, 0.9), '3a2a30', '241a20'), (_poly([(2.3, -2.4), (3.5, -2.4), (3.5, 2.4), (2.3, 2.4)]), 'c8a040', '8c6a28'), (_poly([(3.4, -1.05), (18.6, -1.05), (21.0, 0.6), (18.6, 1.05), (3.4, 1.05)]), 'eef2f4', 'a2aeba')],     # a sword
    '004': [(_poly([(-2.2, -1.0), (1.4, -1.0), (0.6, 3.6), (-3.0, 3.6)]), '4a3228', '3a2620'), (_poly([(-2.4, -3.4), (8.6, -3.4), (8.6, -1.5), (-2.4, -1.5)]), '9aa2ae', '9aa2ae'), (_poly([(-2.0, -1.5), (6.6, -1.5), (6.6, -0.3), (-2.0, -0.3)]), '4e525e', '4e525e'),
            (_poly([(1.4, -0.4), (4.4, -0.4), (4.4, 1.6), (1.4, 1.6)]), '34363e', '34363e')],                      # a gun
    '012': [(_taper(-6.8, 4.2, 1.05, 0.9), '3a3842', '1f1d24'), (_taper(4.0, 27.2, 0.7, 0.7), 'dfe4e8', 'aab2bc'), (_poly([(25.6, -1.1), (28.0, -1.2), (29.6, 4.0), (28.6, 5.4), (25.8, 4.6)]), 'c2c8d0', '7c8490')],         # a golf club: a wrapped grip, a thin shaft, an iron's head
    '013': [(_taper(-6.8, 3.0, 1.05, 1.05), '35658a', '1f3e56'), (_poly([(2.8, -1.0), (5.4, -2.4), (29.8, -2.4), (30.8, -1.5), (30.8, 1.5), (29.8, 2.4), (5.4, 2.4), (2.8, 1.0)]), 'ead2a0', 'c39f64'), (_poly([(6.0, -0.45), (29.4, -0.45), (29.4, 0.45), (6.0, 0.45)]), 'd9ba80', 'd9ba80')],                 # a cricket bat: the bound handle is just what the hands need, the rest is blade, with its ridge
    '014': [(_poly([(-7.4, -1.6), (-6.2, -1.6), (-6.2, 1.6), (-7.4, 1.6)]), '8a5a32', '5a3620'), (_taper(-6.4, 1.5, 0.9, 0.9), '6a4a38', '45302a'), (_taper(1.4, 11.0, 0.9, 1.35), 'c08a50', '8e6238'), (_taper(10.8, 19.0, 1.35, 2.45), 'cf9a5c', '94683c'), (_taper(18.8, 26.6, 2.45, 2.55), 'd8a566', '9a6c3e'), (_taper(26.4, 27.8, 2.4, 1.5), 'c8925a', '8e6238')],    # a baseball bat: a knob, a taped grip, one long taper, a round end
    '017': [(_poly([(-7.4, -1.6), (-6.2, -1.6), (-6.2, 1.6), (-7.4, 1.6)]), '2c2a30', '1c1a20'), (_taper(-6.4, 1.5, 0.9, 0.9), '3a3842', '201e26'), (_taper(1.4, 11.0, 0.9, 1.35), 'c2cad2', '808a96'), (_taper(10.8, 19.0, 1.35, 2.45), 'd8dee4', '8b95a1'), (_taper(18.8, 26.6, 2.45, 2.55), 'e6eaee', '949eaa'), (_taper(26.4, 27.8, 2.4, 1.5), 'c2cad2', '7c8692')],    # an aluminium one: the same shape, a black cap
    'torch': [(_taper(-3.6, 4.4, 1.05, 1.05), '4a4e58', '2c2e36'), (_poly([(4.2, -1.2), (6.0, -2.1), (8.2, -2.1), (8.2, 2.1), (6.0, 2.1), (4.2, 1.2)]), '8a909c', '565c68'), (_poly([(8.0, -1.7), (9.2, -1.7), (9.2, 1.7), (8.0, 1.7)]), 'fff2c8', 'f0d890')],      # the torch (the players')
}


# Put away, a blade is in its sheath and a gun in its holster: what shows is the handle and the leather.
STOWED = {
    '002': [(_poly([(-2.2, -3.2), (0.8, -3.2), (0.8, 2.8), (-2.2, 2.8)]), '8d949e', '5a606c'), (_taper(0.8, 7.2, 1.0, 1.0), 'a8703c', '74482a')],      # by its head, in a loop of the belt
    '001': [(_taper(-3.4, 1.4, 1.05, 1.05), '3a2c2a', '241a1c'), (_poly([(1.0, -1.7), (2.2, -1.7), (2.2, 1.7), (1.0, 1.7)]), 'a08a58', '6e5c38'), (_poly([(2.0, -1.5), (4.8, -1.4), (6.6, 0.2), (4.8, 1.4), (2.0, 1.5)]), '7a5034', '4e3222')],
    '004': [(_poly([(-3.4, -1.4), (0.6, -1.4), (0.2, 2.4), (-3.6, 3.2)]), '4a3228', '3a2620'), (_poly([(-1.0, -2.6), (1.0, -2.6), (1.0, -1.2), (-1.0, -1.2)]), '9aa2ae', '7c8490'), (_poly([(0.4, -2.6), (4.8, -2.1), (5.8, -0.2), (4.6, 1.3), (0.4, 1.9)]), '6e4a30', '472e20'), (_poly([(1.6, -2.6), (2.7, -2.5), (2.7, 1.8), (1.6, 1.9)]), '9a7048', '6a4830')],
}
ON_BACK, ON_HIP = ('003', '012', '013', '014', '017'), ('001', '002', '004')      # where each is worn when it is put away (the owner, round 71: long ones on the back, guns and knives on the hip; a hammer hangs from the belt)
TWO_HANDED = ('012', '013', '014', '017')                               # too heavy for one fist (scripts/player.gd: their own stance, walk, run and blow)


STOWED_CUT = 18                                                              # how far past the fist's place a put-away thing with its handle out of sight begins


def stowed(item, turn, hidden=False):
    """A thing put away. `hidden`: with its handle out of sight (behind the head of somebody bent forward); the cut end is behind their back."""
    im = held(item, turn, whole=True)
    if hidden:
        a = np.array(im); yy, xx = np.mgrid[0:im.height, 0:im.width]; t = math.radians(turn * 360.0 / ANGLES)
        a[(xx - WMID) * math.cos(t) + (yy - WMID) * math.sin(t) < STOWED_CUT] = 0; im = Image.fromarray(a)
    return im


def held(item, turn, sub=5, whole=False):
    """The item pointing `turn` x 15 degrees (0 = ahead, 6 = straight down), on its cell. Past the vertical it is mirrored about its own length, so an edge that faces down still does."""
    d = turn * 360.0 / ANGLES
    d += {15: -0.964, 30: -3.435, 60: 3.435, 75: 0.964}.get(int(round(d % 90)), 0.0)      # one across to four, two, one down: an edge of even steps (at 30 and 60 degrees the steps come out uneven, and a bat looks knobbly)
    a = math.radians(d)
    ca, sa = math.cos(a), math.sin(a)
    back = -1.0 if ca < -0.01 else 1.0
    step = (np.arange(WCELL * sub) + 0.5) / sub - WMID - 0.5
    px, py = np.meshgrid(step, step)
    u, v = px * ca + py * sa, (-px * sa + py * ca) * back
    which = np.zeros(px.shape, np.int32)                                 # 0 = nothing, else 1 + the colour's number; a later shape lies over an earlier one
    cols = []
    for shape, up, low in STOWED.get(item, HELD[item]) if whole else HELD[item]:
        m = shape(u, v)
        for c, side in ((up, v < 0.15), (low, v >= 0.15)):
            if c not in cols:
                cols.append(c)
            which[m & side] = 1 + cols.index(c)
    votes = np.stack([(which == i + 1).reshape(WCELL, sub, WCELL, sub).sum(axis=(1, 3)) for i in range(len(cols))])
    img = np.zeros((WCELL, WCELL, 4), np.uint8)
    solid = votes.sum(axis=0) >= 0.42 * sub * sub
    if item in ('013', '014', '017'):                                               # a pixel hanging on by one side is a splinter on a clean edge (never the golf club: its shaft on the slant is all corners)
        q = np.pad(solid, 1).astype(int)
        solid &= (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) > 1
    if not whole: solid[WMID - 1:WMID + 2, WMID - 1:WMID + 2] = False      # (`whole`: put away, with no fist round it)
    table = np.array([rgb(c) + (255,) for c in cols], np.uint8)
    img[solid] = table[votes.argmax(axis=0)[solid]]
    return Image.fromarray(img, 'RGBA')


def grip_of(f, name):
    """[x, y, turn] of what this frame's near fist holds, or None: the pose's own angle, or for his own clips forward of the forearm, the way a thing hangs in a hand."""
    if name in ('Cower', 'Plead', 'Wait', 'Knock', 'Kneel', 'Sit', 'Slump', 'Wounded') or f.hand is None or f.lie:
        return None
    if f.grip is not None:
        x, y, ang = f.grip
        x, y = int(round(x - 1.5)) + 1, int(round(y - 1.5)) + 1
    else:
        x, y = int(round(f.hand[0])), int(round(f.hand[1]))
        fx, fy = (f.hand[0] - f.elbow[0], f.hand[1] - f.elbow[1]) if f.elbow is not None else (0.0, 1.0)
        ang = math.degrees(math.atan2(fy, fx)) - (62 if name in ('Run', 'Limp') else 48)
        if name in ('Crouch', 'Down'):                                   # low down it is held towards the floor in front of the knees, never across the face
            ang = 38
    fist = [(int(i), int(j)) for j, i in zip(*np.nonzero(f.r == R['hand'])) if abs(i - x) <= 4 and abs(j - y) <= 4]          # the fist as it is DRAWN (a slighter or a broader build has moved it)
    if not fist:
        return None
    mx, my = sum(q[0] for q in fist) / len(fist), sum(q[1] for q in fist) / len(fist)
    x, y = min(fist, key=lambda q: (abs(q[0] - mx) + abs(q[1] - my), q))
    return [x, y, int(round(ang / (360.0 / ANGLES))) % ANGLES]


# ---- the files --------------------------------------------------------------------------------------------------------------------------------------
POOL = [k for k in PEOPLE if k < 20]                                     # who can be anybody; the rest belong to the quests
GROUNDED = ['Idle', 'Walk', 'Limp', 'Down', 'Hurt', 'Wounded', 'Crouch', 'Cower', 'Sit', 'Kneel', 'Guard', 'Swing', 'Aim', 'Shoot', 'Wait', 'Knock', 'Shout', 'Plead', 'Give', 'Offer', 'Step', 'Advance', 'Charge', 'Slump', 'Death']      # (a run leaves the floor)


def build():
    """{file name: picture or table}: everything this script writes."""
    A = animations()
    cols = max(len(v['figs']) for v in A.values())
    out, people = {}, {}
    for k, p in PEOPLE.items():
        im = Image.new('RGBA', (W * cols, H * len(A)), (0, 0, 0, 0))
        grips, tops, palms = {}, {}, {}
        for j, (name, a) in enumerate(A.items()):
            for i, f in enumerate(a['figs']):
                pic, g = dress(f, p)
                im.paste(pic, (i * W, j * H))
                grips.setdefault(name, []).append(grip_of(g, name))
                seen = np.nonzero(np.asarray(pic)[:, :, 3].any(axis=1))[0]
                tops.setdefault(name, []).append(int(getattr(g, 'head_top', None) if getattr(g, 'head_top', None) is not None else seen[0]))
                if name in ('Give', 'Offer'):
                    palms.setdefault(name, []).append([int(round(v)) for v in g.hand2])
        out['%d.png' % k] = im
        people[str(k)] = {'name': p['name'], 'pool': k in POOL, 'tops': tops, 'palms': palms, 'grips': {n: v for n, v in grips.items() if any(v)}}
    im = Image.new('RGBA', (WCELL * ANGLES, WCELL * len(HELD)), (0, 0, 0, 0))
    for j, item in enumerate(HELD):
        for t in range(ANGLES):
            im.paste(held(item, t), (t * WCELL, j * WCELL))
    out['held.png'] = im
    im = Image.new('RGBA', (im.width, im.height * 2), (0, 0, 0, 0))       # the same, put away: whole, with no fist left out of the handle; and below them all again with the handle out of sight
    for j, item in enumerate(HELD):
        for t in range(ANGLES):
            for k in (0, 1): im.paste(stowed(item, t, k == 1), (t * WCELL, (j + k * len(HELD)) * WCELL))
    out['stowed.png'] = im
    out['neighbours.json'] = {
        '_made_by': 'tools/art/neighbours.py: never edit by hand',
        'cell': [W, H], 'hip': HIP, 'scale': SCALE,
        'anims': {n: {'row': j, 'ms': [round(m, 2) for m in a['ms']], 'loop': a['loop'], 'speed': a['speed']} for j, (n, a) in enumerate(A.items())},
        'held': {'back': list(ON_BACK), 'hip': list(ON_HIP), 'cell': WCELL, 'turns': ANGLES, 'items': list(HELD), 'two_handed': list(TWO_HANDED)},
        'people': people}
    return out


def pieces(px):
    """How many separate pieces the opaque pixels of a frame are in."""
    return len([c for c in _clusters(px[:, :, 3] > 0) if len(c) >= 1])


def problems(files):
    """What is wrong with the drawings themselves, as sentences."""
    meta, out = files['neighbours.json'], []
    idles = {}
    for k in PEOPLE:
        sheet = np.asarray(files['%d.png' % k])
        who = '%d (%s)' % (k, PEOPLE[k]['name'])
        for name, a in meta['anims'].items():
            for i in range(len(a['ms'])):
                px = sheet[a['row'] * H:(a['row'] + 1) * H, i * W:(i + 1) * W]
                op = px[:, :, 3] > 0
                at = '%s, %s %d' % (who, name, i)
                if op.sum() < 250:
                    out.append(at + ': next to nothing is drawn')
                    continue
                if op[:, 0].any() or op[:, -1].any() or op[0].any():
                    out.append(at + ': runs off its cell')
                if name in GROUNDED and not op[H - 1].any():
                    out.append(at + ': off the floor')
                n = pieces(px)
                if n > 1:
                    out.append(at + ': in %d pieces' % n)
        px = sheet[:H, :W]
        idles[k] = px
        tall = int((px[:, :, 3] > 0).any(axis=1).sum())
        if not 41 <= tall <= 51:
            out.append('%s stands %d pixels tall beside a Joe of 46' % (who, tall))
    ks = list(idles)
    for i, a in enumerate(ks):
        for b in ks[i + 1:]:
            pa, pb = idles[a], idles[b]
            either = (pa[:, :, 3] > 0) | (pb[:, :, 3] > 0)
            same = either & (np.abs(pa.astype(int) - pb.astype(int)).sum(axis=2) < 30)
            if same.sum() > 0.45 * either.sum():
                out.append('%d and %d are the same person: %d %% alike' % (a, b, 100 * same.sum() / either.sum()))
    return out


def main(argv):
    files = build()
    bad = problems(files)
    if '--check' in argv:
        for name, want in files.items():
            path = os.path.join(OUT, name)
            if not os.path.exists(path):
                bad.append('%s is missing' % name)
            elif name.endswith('.json'):
                if json.load(open(path, encoding='utf-8')) != json.loads(json.dumps(want)):
                    bad.append('%s is not what this draws (run tools/art/neighbours.py)' % name)
            else:
                have = Image.open(path).convert('RGBA')
                if have.size != want.size or have.tobytes() != want.tobytes():
                    bad.append('%s is not what this draws (run tools/art/neighbours.py)' % name)
    for b in bad:
        print('PROBLEM: ' + b)
    if bad:
        return 1
    if '--check' not in argv:
        os.makedirs(OUT, exist_ok=True)
        for name, f in files.items():
            path = os.path.join(OUT, name)
            if name.endswith('.json'):
                json.dump(f, open(path, 'w', encoding='utf-8'), separators=(',', ':'), ensure_ascii=False)
            else:
                f.save(path, optimize=True)
    print('the neighbours: %d people, %d animations, %d things to hold%s' % (len(PEOPLE), len(files['neighbours.json']['anims']), len(HELD), ' - as drawn' if '--check' in argv else ''))
    return 0


if __name__ == '__main__' and sys.argv[1:2] != ['--parts']:
    sys.exit(main(sys.argv[1:]))
if __name__ == '__main__' and sys.argv[1:2] == ['--parts']:
    COL = {'none': (0, 0, 0, 0), 'hair': (226, 184, 112), 'face': (240, 200, 170), 'eye': (0, 0, 0), 'neck': (255, 150, 150), 'body': (118, 104, 58), 'low': (92, 64, 40), 'hem': (30, 20, 10), 'knit': (200, 90, 40), 'belt': (255, 220, 0),
           'sleeve': (60, 160, 90), 'cuff': (120, 230, 120), 'hand': (255, 255, 255), 'sleeve2': (120, 40, 160), 'cuff2': (200, 110, 240), 'hand2': (255, 120, 220), 'leg': (86, 120, 178), 'leg2': (40, 60, 110), 'shoe': (0, 0, 0), 'shoe2': (0, 0, 0)}
    src = load()
    rows = []
    for k, fs in src.items():
        row = Image.new('RGBA', (W * len(fs), H), (150, 146, 140, 255))
        for i, g in enumerate(fs):
            f = parts(g, lie=(k == 'death' and i >= 5))
            for y in range(H):
                for x in range(W):
                    if f.r[y, x]:
                        c = COL[NAME[f.r[y, x]]]
                        m = (1.15, 1.0, 0.8, 0.62)[f.t[y, x]]
                        row.putpixel((i * W + x, y), tuple(min(255, int(v * m)) for v in c[:3]) + (255,))
            if f.elbow and not f.lie:
                row.putpixel((i * W + int(f.elbow[0]), int(f.elbow[1])), (255, 0, 0, 255))
        rows.append(row)
    o = Image.new('RGBA', (max(r.width for r in rows), H * len(rows)), (60, 58, 54, 255))
    for i, r in enumerate(rows):
        o.paste(r, (0, i * H))
    o = o.resize((o.width * 3, o.height * 3), Image.NEAREST)
    o.convert('RGB').save(sys.argv[2])
    print(o.size, {k: len(v) for k, v in src.items()})

#!/usr/bin/env python3
"""THE AVATAR IN THE CORNER (round 75): one sprite sheet a character, made from their OWN in-game idle frame (never a generated face: docs/ui_concepts/README.md 6-7).

    python3 tools/art/avatars.py            write assets/ui/avatar_<character>.png
    python3 tools/art/avatars.py --check    the sheets on disk are what this draws, and every stage and every face can be told apart (in the gate)
    python3 tools/art/avatars.py --sheet F  a big contact sheet to look at

A cell is CELL_W x CELL_H of the game's own big pixels; the middle of the head is always at HEAD_X and its top at TOP_Y, so the stamina arc (scripts/hud_stamina.gd) never moves. Columns = FRAMES (what the
face is doing), rows = the health stages 0-4 and, last, the dead. scripts/hud_avatar.gd holds the same names in the same order (tests/avatar_test.gd compares them)."""
import argparse, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'ui', 'avatar_%s.png')
WHO = {'blond_man': 'joe', 'dark_woman': 'amina', 'bald_man': 'alex', 'blond_woman': 'vivianne'}
SCALE = 1.75                                  # how far the in-game sheets are blown up from their true pixels
CELL_W, CELL_H, HEAD_X, TOP_Y = 28, 27, 15, 2
# The three short-haired ones are given a head as big as Vivianne's with all her hair, by doubling rows and columns of their own picture (owner, 2026-12-31: "give them a bit more presence. Especially for
# Joe, look at him compared to viviannes avatar"): which rows, which columns, counted in the true-size frame. Everybody's eyes are three rows tall, as hers are.
GROW = {'joe': ((1, 5, 9), (6, 14)), 'amina': ((3, 9), (2, 13)), 'alex': ((1, 5, 8), (6, 15)), 'vivianne': ((11,), (5,))}      # (hers: a fuller cheek, since her scarf is gone and there is a face to see)
# ... and the FAR side of those heads, drawn round again. Doubling a column that near the edge pushed the far ear / hair out as a square block with a flat top (owner, 2027-01-02, of Amina and Alex: "this strange
# protrusion... hunchback of Notre Dame-ish and deformed"). row -> (the first column this speaks for, what stands there to the end of the row); letters are FAR_COL's, '.' is nothing. `lump` below keeps it so.
FAR_COL = {'joe': {'a': (186, 140, 78), 'b': (136, 98, 52), 'f': (212, 176, 148)},
           'amina': {'f': (134, 80, 46)},
           'alex': {'a': (140, 90, 68), 'b': (168, 122, 92), 'c': (108, 66, 50), 'd': (76, 44, 34), 'e': (0, 0, 0)}}
FAR = {'joe': {1: (15, 'b.'), 10: (15, 'b.')},
       'amina': {13: (13, 'f')},                                             # (the jaw runs up into the hair beside it)
       # His whole head is drawn here (owner, the next day: "still looking a bit deformed and bulbous"): straight sides, a jaw, and an ear that is an ear.
       'alex': {0: (0, '.........bbaaa.....'),
                1: (0, '.......abbaaaaaa...'),
                2: (0, '......aabbaaaaaac..'),
                3: (0, '......aabaaaaaaac..'),
                4: (0, '......aabaddaaddc..'),
                5: (0, '.....caaaaaaaaaac..'),
                6: (0, '.....caaaaeeaaeec..'),
                7: (0, '....cccaaaeeaaeec..'),
                8: (0, '....cdcaaaeeaaeec..'),
                9: (0, '....ccdaaaaaaaaac..'),
                10: (0, '.....ccaaaaaaaaac..'),
                11: (0, '......ccaaaaaaac...'),
                12: (0, '......cccaaaaaac...'),
                13: (0, '.......cccaaaac....'),
                14: (0, '.........ccccc.....')}}
FRAMES = ['calm', 'calm_left', 'calm_right', 'blink', 'tired_in', 'tired_out', 'wince', 'scared', 'scream', 'grit', 'grit_left', 'grit_right', 'grit_blink', 'attack']
STAGES = 6                                    # healthy, hurt, injured, wounded, severe (dying is this one, blinking red), dead
PAD = 3
RED, DARK = (178, 30, 34), (112, 16, 24)
PUR, PUR2 = (104, 48, 104), (142, 76, 124)
BAN, BAN2, BAN3 = (240, 242, 240), (188, 196, 204), (120, 126, 140)      # a cold white, so it is never taken for fair hair or pale skin (the owner, of Joe and Vivianne)
BONE, BONE2, BONE3 = (232, 222, 196), (186, 170, 138), (128, 110, 84)
INK, EYE, WHITE, TONGUE = (18, 14, 20), (8, 6, 10), (240, 236, 226), (168, 62, 66)
EYE_GROWS = True                                  # to the left: where eyes.py took it from
SWEAT = (150, 206, 232)


def open_eyes(a, left=EYE_GROWS):
    """Their eyes are 3 px wide on the body (eyes.py), which is between one true pixel and two; up close they are two, as Joe's are. Each grows back by a pixel."""
    a = a.copy(); black = (a[..., :3] == 0).all(-1) & (a[..., 3] > 0)
    for y in range(a.shape[0]):
        x = 1
        while x < a.shape[1] - 4:
            if black[y, x] and not black[y, x - 1]:
                n = 1
                while black[y, x + n]: n += 1
                if n == 3: a[y, x - 1 if left else x + 3] = a[y, x]
                x += n
            x += 1
    return a


def native(name):
    """The first idle frame at its true pixel size. The sheet is a 1.75x nearest blow-up: the phase is the one that rebuilds it best."""
    b = Image.open(os.path.join(ROOT, 'assets/players', name + '_v2', 'idle.png')).convert('RGBA')
    k = b.height
    a = open_eyes(np.array(b.crop((0, 0, k, k)))) if name != 'joe' else np.array(b.crop((0, 0, k, k)))
    n = int(k / SCALE)
    best = None
    for oy in np.arange(-1, 1, .125):
        for ox in np.arange(-1, 1, .125):
            f = lambda o: np.clip(((np.arange(n) + .5) * SCALE + o).astype(int), 0, k - 1)
            g = lambda o: np.clip(((np.arange(k) - o) / SCALE).astype(int), 0, n - 1)
            m = a[f(oy)][:, f(ox)]
            e = int((m[g(oy)][:, g(ox)] != a).any(-1).sum())
            if best is None or e < best[0]:
                best = (e, m)
    m = best[1]
    ys, xs = np.nonzero(m[..., 3])
    m = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    rows, cols = GROW.get(name, ((), ()))
    m = np.repeat(m, [2 if y in rows else 1 for y in range(m.shape[0])], 0)
    m = np.repeat(m, [2 if x in cols else 1 for x in range(m.shape[1])], 1).copy()
    for y, (x0, row) in FAR.get(name, {}).items():
        for i, q in enumerate(row):
            m[y, x0 + i] = (0, 0, 0, 0) if q == '.' else (*FAR_COL[name][q], 255)
    return m


def lump(m):
    """The steps of a head's far edge, top to chin, that are too big to be a round head: [(row, step)]. Out by 3 at most near the crown, by 1 below it; in by 2 at most."""
    far = [int(np.nonzero(m[y, :, 3])[0][-1]) for y in range(14)]
    return [(y, far[y] - far[y - 1]) for y in range(1, 14) if far[y] - far[y - 1] > (1 if y > 3 else 3) or far[y] - far[y - 1] < -2]


class Face:
    """One picture being drawn: the figure, and where its eyes, mouth and neck are."""

    def __init__(self, src):
        h, w = src.shape[:2]
        self.m = np.zeros((h + PAD, w + 2 * PAD, 4), 'uint8')
        self.m[PAD:, PAD:-PAD] = src
        dark = (self.m[..., 3] > 0) & (self.m[..., :3].max(-1) < 12)
        ys, xs = np.nonzero(dark[:20 + PAD])
        cols = sorted(set(xs))
        cut = [i for i in range(1, len(cols)) if cols[i] > cols[i - 1] + 1][0]
        self.y0, self.y1 = int(ys.min()), int(ys.max())
        self.a, self.b, self.c, self.d = int(cols[0]), int(cols[cut - 1]), int(cols[cut]), int(cols[-1])
        self.skin = self.m[self.y1 + 1, self.b + 1, :3].astype(float).copy()
        self.top = int(np.nonzero((self.m[..., 3] > 0).any(1))[0][0])
        self.neck = next(y for y in range(self.y1 + 2, self.y1 + 9)
                         if y == self.y1 + 8 or np.abs(self.m[y, self.b:self.c + 1, :3].astype(float) - self.skin).sum(-1).max() > 150)
        hd = self.m[:self.y1 + 3, :, 3] > 0
        xs = np.nonzero(hd.any(0))[0]
        self.cx = max((self.b + self.c) // 2 - 2, int(round((xs[0] + xs[-1] + 1) / 2)))
        hair = self.m[self.top + 1, (self.b + self.c) // 2, :3].astype(float)
        self.brow = np.array((84, 50, 26.)) if hair.sum() > 260 else np.array((24, 16, 22.))

    def p(self, x, y, col):
        if 0 <= y < self.m.shape[0] and 0 <= x < self.m.shape[1] and self.m[y, x, 3]:
            self.m[y, x, :3] = [int(q) for q in col]

    def box(self, x0, y0, x1, y1, col):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.p(x, y, col)

    def pale(self, t, col):
        q = self.m[self.top:self.neck, :, :3].astype(float)
        k = (np.abs(q - self.skin).sum(-1) < 95) & (self.m[self.top:self.neck, :, 3] > 0)
        k[:, :self.a - 1] = False
        k[:, self.d + 2:] = False
        q[k] = q[k] * (1 - t) + np.array(col) * t
        self.m[self.top:self.neck, :, :3] = q.astype('uint8')

    # ---- what they have been through --------------------------------------------------------------------------------------------------------------------------------------------
    def wounds(self, s):
        y0, y1, a, b, c, d, r, p, box = self.y0, self.y1, self.a, self.b, self.c, self.d, self.y1 + 1, self.p, self.box
        if s in (1, 2):                       # a black eye
            for x in range(a - 1, b + 2):
                for y in range(y0 - 1, y1 + 3):
                    e = (x in (a - 1, b + 1)) + (y in (y0 - 1, y1 + 2))
                    if e < 2:
                        p(x, y, PUR2 if e else PUR)
            box(a, y1, b, y1, EYE)
        if s == 2:                            # ... and a split brow over the other, bleeding
            for x, y in ((c - 1, y0 - 2), (c, y0 - 2), (d, y0 - 1), (d + 1, y0 - 1), (d + 1, y0), (d + 1, y1), (d, r), (d, r + 1)):
                p(x, y, RED)
            p(c - 1, y0 - 2, DARK)
            for x, y, k in ((d, r + 2, RED), (d - 1, r + 3, RED), (d, r + 3, DARK), (c, r, RED)):
                p(x, y, k)
        if s == 3:                            # blood from the hairline down half the face and into the collar
            self.pale(.15, (214, 196, 186))
            for x, u, v in ((c - 1, y0 - 2, y0 - 1), (c, y0 - 3, y0 - 1), (c, y1 + 1, y1 + 2), (d, y0 - 3, y0 - 1), (d, y1 + 1, self.neck - 1), (d + 1, y0 - 2, self.neck - 2)):
                box(x, u, x, v, RED)
            for x, y in ((c, y0 - 3), (d, y0 - 2), (d, r + 1), (d + 1, y0)):
                p(x, y, DARK)
            box(a, r, b, r, PUR2)
            p(a - 1, y1, PUR2)
            for y in range(self.neck, self.m.shape[0]):
                for x in range(c - 1, d + 2):
                    if (x - c + 1) + (y - self.neck) < 5 + (x % 2):
                        p(x, y, RED if (x + y) % 4 else DARK)
        if s == 4:                            # a bandage over the brow and one eye, the wound showing through
            self.pale(.06, (212, 204, 190))
            x0, x1 = a - 4, d + 2
            for x in range(x0, x1 + 1):       # the hair and the face darken along both edges of it: it is wound ROUND them
                for y in (y0 - 4, y0):
                    if 0 <= x < self.m.shape[1] and self.m[y, x, 3]:
                        self.m[y, x, :3] = (self.m[y, x, :3] * .58).astype('uint8')
            for y in range(y0 - 3, y0):
                box(x0, y, x1, y, BAN)
            for x in range(x0, x1 + 1):       # two turns that cross, each with its own edge
                p(x, y0 - 3 + (x - x0) * 3 // (x1 - x0 + 1), BAN2)
            box(a - 1, y0, b, y1, BAN)        # and a pad over one eye
            box(a - 1, r, b, r, BAN3)
            box(a - 2, y0, a - 2, y1, BAN3)
            box(b + 1, y0, b + 1, y1, self.skin * .62)
            p(a, y1, BAN2)
            for x, y in ((c - 1, y0 - 3), (c, y0 - 3), (d, y0 - 3), (c - 1, y0 - 2), (c, y0 - 2), (d, y0 - 2), (d + 1, y0 - 2), (c, y0 - 1), (d, y0 - 1), (d + 1, y0 - 1)):
                p(x, y, RED)                  # soaked through ...
            p(c, y0 - 2, DARK)
            p(d, y0 - 2, DARK)
            for y in range(y0, self.neck):    # ... and still running, down the side of the face and off the jaw
                p(d + 1, y, RED)
            for x, y in ((d, r), (d, r + 1), (d, self.neck - 1), (d - 1, self.neck - 1)):
                p(x, y, RED)
            p(d + 1, r, DARK)
            for x, y in ((d - 1, 0), (d, 0), (d, 1), (d + 1, 1), (d, 2), (d, 4)):
                p(x, self.neck + y, RED if y < 3 else DARK)

    # ---- what they are doing about it ------------------------------------------------------------------------------------------------------------------------------------------
    def eye(self, x0, x1, how, lid):
        y0, y1, p, box = self.y0, self.y1, self.p, self.box
        if how == 'open':
            box(x0, y0, x1, y1, EYE)
        elif how[0] in '<>':                  # looking to one side: the eye goes over by a pixel, the skin shows where it was
            top = y0 + (how == '<half' or how == '>half')
            if top > y0:
                box(x0, y0, x1, y0, lid)
            d = -1 if how[0] == '<' else 1
            box(x0, top, x1, y1, self.skin)
            box(x0 + d, top, x1 + d, y1, EYE)
        elif how == 'half':
            box(x0, y0, x1, y0, lid)
            box(x0, y0 + 1, x1, y1, EYE)
        elif how == 'shut':
            box(x0, y0, x1, y1 - 1, lid)
            box(x0, y1, x1, y1, lid * .42)
        elif how == 'tight':                  # screwed up: a hard line with a crease each side
            box(x0, y0, x1, y1, lid)
            box(x0 - 1, y1, x1 + 1, y1, lid * .30)
            p(x0 - 1, y1 - 1, lid * .55)
        elif how == 'wide':                   # the white shows all round
            box(x0, y0 - 1, x1, y1, WHITE)
            box(x1, y0, x1, y1, EYE)

    def mouth(self, how):
        x, y, p, box = self.b + 1, self.y1 + 2, self.p, self.box
        w = max(self.c - self.b - 1, 2)
        if how == 'sore':
            p(x, y, self.skin * .60)
        elif how == 'set':
            box(x - 1, y, x + w, y, self.skin * .40)
        elif how == 'gasp':
            box(x, y, x + 1, y, INK)
        elif how == 'pant':
            box(x, y, x + 1, y + 1, INK)
            p(x, y + 1, TONGUE)
        elif how == 'teeth':
            box(x - 1, y, x + w, y, INK)
            box(x, y, x + w - 1, y, WHITE)
        elif how == 'shout':
            box(x, y, x + w - 1, y, INK)      # wider at the bottom: a snarl (the other way up it is a grin)
            box(x - 1, y + 1, x + w, y + 1, INK)
            box(x, y + 1, x + w - 1, y + 1, WHITE)
        elif how == 'scream':
            box(x - 1, y - 1, x + w, y + 1, INK)
            box(x, y + 1, x + w - 1, y + 1, TONGUE)

    def brows(self, how, s):
        a, b, c, d, y, k, p = self.a, self.b, self.c, self.d, self.y0, self.brow, self.p
        left = s not in (1, 2, 4)             # swollen or under the bandage: that brow says nothing
        right = s != 4
        if how == 'angry':                    # down toward the nose
            if left:
                p(a - 1, y - 2, k); p(a, y - 2, k); p(b, y - 1, k); p(b + 1, y - 1, k)
            if right:
                p(c - 1, y - 1, k); p(c, y - 1, k); p(d, y - 2, k); p(d + 1, y - 2, k)
        elif how == 'afraid':                 # up in the middle
            if left:
                p(a - 1, y - 2, k); p(a, y - 2, k); p(b, y - 3, k)
            if right:
                p(c, y - 3, k); p(d, y - 2, k); p(d + 1, y - 2, k)

    def express(self, f, s):
        lid = self.skin * .82
        eyes, mouth, brows = {'calm': ('open', '', ''), 'calm_left': ('<', '', ''), 'calm_right': ('>', '', ''), 'blink': ('shut', '', ''), 'tired_in': ('half', 'gasp', 'afraid'), 'tired_out': ('shut', 'pant', 'afraid'),
                              'wince': ('tight', 'teeth', 'angry'), 'scared': ('wide', 'gasp', 'afraid'), 'scream': ('wide', 'scream', 'afraid'),
                              'grit': ('open', 'set', 'angry'), 'grit_left': ('<', 'set', 'angry'), 'grit_right': ('>', 'set', 'angry'), 'grit_blink': ('shut', 'set', 'angry'),
                              'attack': ('open', 'shout', 'angry')}[f]
        if s == 5:
            # dead (owner, 2027-01-02: a grey one showed nothing, a pale one was a mime, a slumped one "looks melted": "show some skull and bone through broken flesh. Don't melt them"). The head stands up, whole and
            # in its own colours; the far side of the face is torn off the bone: brow, an empty socket, the cheekbone, the hole of the nose, teeth, and raw flesh all round it. The other eye is open and sees nothing
            a, b, c, d, y0, y1, n, p, box = self.a, self.b, self.c, self.d, self.y0, self.y1, self.neck, self.p, self.box
            T = {'R': RED, 'D': DARK, 'B': BONE, 'S': BONE2, 'K': BONE3, 'E': INK}
            rows = ['....RD.', '..DRRRD', '..RBBRR', '.DRBKBS'] + ['.RBEES.'] * (y1 - y0) + ['.DBEESR', '.RBBBSR', '.RESBR.', 'RBEBED.', 'DEBERR.', '.RDR...']
            for k, row in enumerate(rows):
                for m, q in enumerate(row):
                    if q != '.' and y0 - 4 + k < n: p(c - 3 + m, y0 - 4 + k, T[q])
            box(a, y0, b, y0, self.skin * .66)                               # a heavy lid
            box(a, y0 + 1, b, y1, EYE)
            p(b, y0 + 1, BAN3)                                               # and the light gone flat in it
            for x, y, q in ((c - 1, n, RED), (c, n, RED), (d, n, DARK), (c, n + 1, RED), (d, n + 1, RED), (c, n + 2, DARK), (d, n + 2, RED), (d, n + 3, RED), (d, n + 4, DARK)):
                p(x, y, q)
            return
        if s >= 4 and eyes in ('open', '<', '>') and brows != 'angry':      # weary; on guard the eye that is left opens again
            eyes = {'open': 'half'}.get(eyes, eyes + 'half')
        if mouth == '' and s >= 3:
            mouth = 'sore'
        self.brows(brows, s)
        self.eye(self.c, self.d, eyes, lid)
        if s == 4 and brows == 'angry' and eyes in ('open', '<', '>'):      # no brow to lower: the lid does it
            self.p(self.c - 1, self.y0, self.brow)
        if s in (0, 3):
            self.eye(self.a, self.b, eyes, lid)
        elif s in (1, 2) and eyes in ('shut', 'tight'):
            self.box(self.a, self.y1, self.b, self.y1, PUR2)
        self.mouth(mouth)
        if f.startswith('tired'):             # sweat
            x, y = self.d + 1, self.y0 - 1 + (f == 'tired_out')
            self.p(x, y, SWEAT)
            self.p(self.a - 1, self.y1 + (f == 'tired_out'), SWEAT)

    def pose(self, dx, dy, tilt=False, heave=0):
        """Move the head over the body (dy down = it sinks), or lift the shoulders under it."""
        n = self.neck
        head, body = self.m[:n].copy(), self.m[n:].copy()
        if tilt:                              # fallen to one side
            t = np.zeros_like(head)
            t[:, 1:] = head[:, :-1]
            t[self.y1 + 2:] = head[self.y1 + 2:]
            head = t
        o = np.zeros_like(self.m)
        for part, x, y in ((body, 0, n - heave), (head, dx, dy)):
            for yy in range(part.shape[0]):
                for xx in range(part.shape[1]):
                    if part[yy, xx, 3] and 0 <= yy + y < o.shape[0] and 0 <= xx + x < o.shape[1]:
                        o[yy + y, xx + x] = part[yy, xx]
        if heave:                             # the row uncovered at the foot
            o[-heave:] = self.m[-heave:]
        self.m = o


POSE = {'wince': (-1, 1, 0)}      # only a blow moves the head. Everything else is the face alone (the owner: "when the body itself is sort of bouncing up and down too frequently, it's a little distracting"; their model is Doom's)


def cell(src, s, f):
    g = Face(src)
    cx, top = g.cx, g.top
    g.wounds(s)
    g.express(f, s)
    dx, dy, heave = POSE.get(f, (0, 0, 0)) if s < 5 else (0, 1, 0)
    if s == 4:
        dy += 1
    g.pose(dx, dy, heave=heave)
    o = np.zeros((CELL_H, CELL_W, 4), 'uint8')
    ox, oy = HEAD_X - cx, TOP_Y - top
    for y in range(CELL_H):
        for x in range(CELL_W):
            if 0 <= y - oy < g.m.shape[0] and 0 <= x - ox < g.m.shape[1] and g.m[y - oy, x - ox, 3]:
                o[y, x] = (*g.m[y - oy, x - ox, :3], 255)
    k = o[..., 3] > 0                         # one dark pixel all round, so the figure stands off the arc and the wall
    q = np.pad(k, 1)
    ring = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~k
    o[ring] = (*INK, 255)
    return o


def sheet(cid):
    src = native(WHO[cid])
    o = np.zeros((CELL_H * STAGES, CELL_W * len(FRAMES), 4), 'uint8')
    for s in range(STAGES):
        for i, f in enumerate(FRAMES):
            o[s * CELL_H:(s + 1) * CELL_H, i * CELL_W:(i + 1) * CELL_W] = cell(src, s, f)
    return o


def apart(a, b):
    """How many big pixels a person would see change between two cells."""
    d = np.abs(a[..., :3].astype(int) * (a[..., 3:] > 0) - b[..., :3].astype(int) * (b[..., 3:] > 0)).sum(-1)
    return int((d > 60).sum())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--check', action='store_true')
    ap.add_argument('--sheet')
    A = ap.parse_args()
    bad, sheets = [], {}
    at = lambda o, s, f: o[s * CELL_H:(s + 1) * CELL_H, FRAMES.index(f) * CELL_W:(FRAMES.index(f) + 1) * CELL_W]
    for cid in WHO:
        for y, n in lump(native(WHO[cid])):
            bad.append('%s: the far side of the head jumps %+d at row %d: a head is round' % (cid, n, y))
        o = sheets[cid] = sheet(cid)
        for f in ('calm', 'grit', 'scared', 'tired_in'):       # the stages: never two that could be taken for one another
            for s in range(STAGES - 1):
                n = apart(at(o, s, f), at(o, s + 1, f))
                if n < 8:
                    bad.append('%s: stages %d and %d differ by only %d pixels (%s)' % (cid, s, s + 1, n, f))
        for s in range(STAGES - 1):                                # ... nor two faces
            for f, g in (('calm', 'blink'), ('calm', 'grit'), ('calm', 'scared'), ('scared', 'scream'), ('grit', 'attack'), ('calm', 'wince'), ('tired_in', 'tired_out'), ('calm', 'calm_left'), ('calm', 'calm_right'), ('grit', 'grit_left'), ('grit', 'grit_right')):
                n = apart(at(o, s, f), at(o, s, g))
                if n < (2 if g == 'blink' or 'left' in g or 'right' in g else 4):
                    bad.append('%s stage %d: %s and %s differ by only %d pixels' % (cid, s, f, g, n))
        path = OUT % cid
        if A.check:
            if not os.path.exists(path) or not np.array_equal(np.array(Image.open(path).convert('RGBA')), o):
                bad.append('%s is stale: run python3 tools/art/avatars.py' % os.path.relpath(path, ROOT))
        elif not A.sheet:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            Image.fromarray(o).save(path)
    if A.sheet:
        k = 5
        o = np.concatenate([sheets[c] for c in WHO], 0)
        im = Image.new('RGB', (o.shape[1] * k, o.shape[0] * k), (44, 40, 50))
        t = Image.fromarray(o).resize(im.size, 0)
        im.paste(t, (0, 0), t)
        im.save(A.sheet)
    for b in bad:
        print('AVATARS:', b)
    print('avatars: %d sheets of %d faces x %d stages, %s' % (len(WHO), len(FRAMES), STAGES, 'OK' if not bad else '%d FAILED' % len(bad)))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())

#!/usr/bin/env python3
"""THE OTHER THREE (round 61): Vivianne, Amina and Alex, every strip the player has, drawn on Joe's own frames.

They were the colour-coded mannequin (round 53 put everybody back to it, to be made one at a time; Joe came first, from the service). The owner, 2026-12-25: "Maybe we can get you to try Amina Vivianne and Alex. See if
you can make their assets"; and of the first look: "Vivianne's hair is too short, and it does need to flow more rather than be a static block". Nothing here calls the service. The frames are Joe's, already paid for and in
the repository, so all four walk, climb, crouch and fall as one cast, and every foot lands on the pixel his does.

HOW ONE IS MADE
  1. tools/art/cast_parts.py   takes each of his 197 frames apart (what each pixel is, how lit it is), in the ten ways he is seen, and knows its exact place in the game's cell.
  2. `rebuild`                 rows and columns out or in: Amina is shorter and slighter, Alex taller and broader.
  3. `wear`                    what they have on, by the person: a coat to the calf, belted, over a roll-neck; a sweatshirt over scrubs; a work jacket over a patterned roll-neck, keys on the hip.
  4. tools/art/cast_heads.py   a head drawn by hand for every way it is seen.
  5. tools/art/cast_hair.py    Vivianne's hair, hung in locks and swung by what the head does over the clip.
Whole pixels at Joe's native size; `cast_parts.back` puts each picture in the 108 x 108 cell at his 1.75.

    python3 tools/art/cast.py                 writes assets/players/<name>_v2/ (his file names, his frame counts: walk.json and clips.json are his)
    python3 tools/art/cast.py --check         fails when what is on disk is not what this draws, or a figure breaks one of its own rules
    python3 tools/art/cast.py --sheet out.png [zoom] [strips...]    every frame of those strips, Joe first
"""
import json
import math
import multiprocessing
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path[:0] = [HERE, os.path.join(ROOT, 'tools', 'pixellab')]
import cast_hair as HAIR                                                # noqa: E402
import cast_heads as HEADS                                              # noqa: E402
import cast_parts as CP                                                 # noqa: E402
import neighbours as NB                                                 # noqa: E402

W, H, FEET, HIP = NB.W, NB.H, NB.FEET, NB.HIP
R, NAME = NB.R, NB.NAME
OUT = os.path.join(ROOT, 'assets', 'players')
PIXELLAB = {'vivianne', 'amina', 'alex'}                                                 # their moves are the service's now (tools/pixellab/cast_assemble.py): only the idle is still drawn here
FOLDER = {'vivianne': 'vivianne_v2', 'amina': 'amina_v2', 'alex': 'alex_v2'}

TORSO = ('body', 'low', 'hem', 'knit', 'belt')
SLEEVES = ('sleeve', 'cuff', 'sleeve2', 'cuff2')
HANDS = ('hand', 'hand2')
LEGS = ('leg', 'leg2')

# ---- who they are -----------------------------------------------------------------------------------------------------------------------------------
# Each material in four tones: light, main, fold, deep. Taken from the owner's portraits and lifted a little, because a corridor at night is darker than a health bar.
CAST = {
    'vivianne': {
        'skin': ('fadcc0', 'f3c9a6', 'dca07c', 'b87a5c'), 'cheek': 'dc9484',
        'hair': ('f0cf86', 'd9a758', 'a8743c', '7c5230'),
        'coat': ('678a60', '4c6c4a', '38523b', '25382b'),
        'knit': ('c2b797', 'a59a7b', '7f755b', '5c543f'),
        'belt': ('9a683f', '74482b', '523020', '38211a'), 'metal': ('f0d890', 'd8b050', '9a7a34', '6a5224'),
        'legs': ('64657f', '4e4f66', '3a3b50', '282938'),
        'shoe': ('a87048', '855335', '613a25', '40261a'), 'sole': '2c1c18', 'shaft': 5,
        'build': {'legs': -1, 'torso': -1, 'wide': -1}},
    'amina': {
        'skin': ('be8253', 'aa6a3e', '86502e', '623522'), 'cheek': '9c5a38',
        'hair': ('575069', '332e40', '1f1b28', '14111b'),
        'coat': ('6576a2', '4c5a84', '394464', '282f48'),
        'legs': ('74beb4', '4f9d95', '387874', '275652'),
        'shoe': ('faf7f0', 'e2ded6', 'b8b3ac', '8c8882'), 'sole': 'a09b94', 'shaft': 0,
        'watch': ('f2f5f6', 'd8e0e4', 'a4b0b8', 'c4423c'),
        'build': {'legs': 1, 'torso': -4, 'wide': -1}},                      # (her legs are a third of her, as his are: they were 27 %, and moving they came out a quarter; owner, round 70b)
    'alex': {
        'skin': ('a87a5c', '8c5a44', '6c4232', '4c2c22'), 'cheek': '7c4c3a',
        'hair': ('a87a5c', '8c5a44', '6c4232', '4c2c22'),
        'coat': ('a98e70', '8a7058', '695442', '48392e'), 'collar': ('bca184', 'a0856a', '7c6550', '5a4838'),
        'knit': ('6c93a6', '507386', '3a5564', '283c48'), 'band': ('d89a5c', 'bc6f40', '8c4e30', '603622'),
        'legs': ('656b80', '4e5366', '3b3f4f', '292c38'),
        'shoe': ('cf9658', 'ae763f', '82552d', '583a20'), 'sole': '3c2a20', 'shaft': 2,
        'keys': ('f6dc84', 'd0a644', 'e4eaee', '9aa8b2'),
        'build': {'legs': 1, 'wide': 1}},
}
BLACK, MOUTH = (0, 0, 0), (54, 18, 22)


class Page:
    """One frame as it is painted: which material each pixel is and how lit. The colours come last, so a shadow is a step down its own material's tones."""

    def __init__(self, who):
        self.p = CAST[who]
        self.names = ['']
        self.m = np.zeros((H, W), np.int16)
        self.t = np.zeros((H, W), np.int8)

    def put(self, x, y, mat, tone=1):
        x, y = int(x), int(y)
        if 0 <= x < W and 0 <= y < H:
            if mat not in self.names:
                self.names.append(mat)
            self.m[y, x] = self.names.index(mat)
            self.t[y, x] = max(0, min(3, int(tone)))

    def at(self, x, y):
        return self.names[self.m[y, x]] if 0 <= x < W and 0 <= y < H else ''

    def clear(self, x, y):
        if 0 <= x < W and 0 <= y < H:
            self.m[y, x] = 0

    def shade(self, x, y, mats, least=2):
        if self.at(x, y) in mats and self.t[y, x] < least:
            self.t[y, x] += 1

    def picture(self):
        img = np.zeros((H, W, 4), np.uint8)
        table = {}
        for k, name in enumerate(self.names):
            if not name:
                continue
            v = self.p.get(name)
            if name == 'eye':
                v = [BLACK] * 4
            elif name == 'mouth':
                v = [MOUTH] * 4
            elif isinstance(v, str):
                v = [NB.rgb(v)] * 4
            else:
                v = [NB.rgb(c) for c in v]
            table[k] = v
        for y, x in zip(*np.nonzero(self.m)):
            img[y, x] = table[self.m[y, x]][self.t[y, x]] + (255,)
        return Image.fromarray(img)


# ---- builds -----------------------------------------------------------------------------------------------------------------------------------------
ANCHORS = ('eye', 'neck', 'belt', 'hand', 'elbow', 'shoulder', 'hand2', 'skull')
FLYING = {('vault_up', 4)}                                              # off the ground with the hands on the rail: a shorter pair of legs leaves the floor earlier, the hands stay where they hold


def pieces(mask, wide=False):
    """The separate pieces of a mask, each a list of (x, y); `wide`: corner to corner counts as joined."""
    left, out = {(int(x), int(y)) for y, x in zip(*np.nonzero(mask))}, []
    way = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1) if (a or b) and (wide or not (a and b))]
    while left:
        todo, blob = [left.pop()], []
        while todo:
            a, b = todo.pop()
            blob.append((a, b))
            for dx, dy in way:
                if (a + dx, b + dy) in left:
                    left.remove((a + dx, b + dy))
                    todo.append((a + dx, b + dy))
        out.append(sorted(blob))
    return sorted(out)


def tidy(f):
    """Pixels of his that were read as the wrong thing: a dark one down among the legs or on a shoe is what is round it; the crease at the back of his jacket is not the jumper inside it; the heel of a foot that is up
    behind him, running, is the shoe's and not the trouser's."""
    for blob in pieces(np.isin(f.r, [R[k] for k in TORSO + SLEEVES])):
        if len(blob) <= 3:
            near = [f.at(a + dx, b + dy) for a, b in blob for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
            near = [v for v in near if v in (R['leg'], R['leg2'], R['shoe'])]
            if near:
                for a, b in blob:
                    f.r[b, a] = max(sorted(set(near)), key=near.count)
                    f.t[b, a] = 2
    if f.neck is not None and f.belt is not None and f.view in ('se', 'e'):
        ax = axis_of(f)
        for blob in pieces(f.r == R['knit'], True):
            if len(blob) <= 5 and all(a < ax(b) - 3.0 for a, b in blob):
                for a, b in blob:
                    f.r[b, a], f.t[b, a] = R['body'], 2
    if f.name == 'run_se':
        shoe = f.r == R['shoe']
        for blob in pieces(shoe | ((f.r == R['leg2']) & (f.t == 3)), True):
            if any(shoe[b, a] for a, b in blob) and max(b for _, b in blob) < FEET - 6:
                for a, b in blob:
                    f.r[b, a], f.t[b, a] = R['shoe'], 1
        for y in range(1, H - 1):                                        # and a nick in the sole, which is nothing in his black ones, shows in a pair that is light
            for x in range(1, W - 1):
                around = [f.r[y, x - 1] == R['shoe'], f.r[y, x + 1] == R['shoe'], f.r[y - 1, x] == R['shoe'], f.r[y + 1, x] == R['shoe']]
                if not f.r[y, x] and sum(around) >= 3:
                    f.put(x, y, 'shoe', 1)
                elif f.r[y, x] == R['shoe'] and sum(around) == 1 and around[3] and not f.r[y - 1, x] and not f.r[y, x - 1] and not f.r[y, x + 1]:
                    f.put(x, y, 0, 0)


def rebuild(f, b):
    """Rows and columns taken out of (or put into) the figure, whichever way it is seen: {'legs': n, 'torso': n, 'wide': n}."""
    f = f.copy()
    f.head = set(f.head)
    tidy(f)
    if not b or f.view in ('tip', 'over', 'lie'):
        return f
    mask = np.zeros((H, W), np.uint8)
    for x, y in f.head:
        mask[y, x] = 1
    grids = [f.r, f.t, mask]

    def rows(y, n):
        for _ in range(abs(n)):
            for g in grids:
                if n < 0:
                    g[1:y + 1] = g[:y].copy()
                    g[0] = 0
                else:
                    g[:y] = g[1:y + 1].copy()
        for k in ANCHORS:
            v = getattr(f, k, None)
            if v is not None and v[1] < y + 0.5:
                setattr(f, k, (v[0], v[1] - n))

    legs, torso, wide = b.get('legs', 0), b.get('torso', 0), b.get('wide', 0)
    leg_len = FEET - f.belt[1]
    if legs and leg_len > 6:
        for k in range(abs(legs)):                                       # one from the shin, one from the thigh
            rows(int(f.belt[1] + (FEET - f.belt[1]) * (0.62, 0.34)[k % 2]), 1 if legs > 0 else -1)
    if torso and f.belt[1] - f.neck[1] > 12:
        rows(int(f.belt[1] - 7), torso)
    if wide and f.view != 'e':
        a, z = int(f.neck[1]) + 1, int(f.belt[1]) + 2
        (nx, ny), (bx, by) = f.neck, f.belt
        seam = lambda y: int(round(nx + (bx - nx) * max(0.0, min(1.0, (y - ny) / max(1.0, by - ny))))) - 3
        for _ in range(abs(wide)):
            for y in range(0, min(z, H)):
                cx = seam(y) if y >= a else int(nx) - 6                  # (above the collar only an arm that is held up: not the head)
                if cx < 3:
                    continue
                for g in (f.r, f.t):
                    if wide > 0:
                        g[y, 1:cx] = g[y, 2:cx + 1].copy()
                    else:
                        g[y, 2:cx + 1] = g[y, 1:cx].copy()
            for k in ('hand', 'elbow', 'shoulder', 'hand2'):
                v = getattr(f, k, None)
                if v is not None and v[1] < z and v[0] < (seam(v[1]) if v[1] >= a else nx - 6):
                    setattr(f, k, (v[0] + (-1 if wide > 0 else 1), v[1]))
    if (f.name, f.i) in FLYING:
        n = legs + torso
        for g in grids:
            g[:] = np.roll(g, n, axis=0)
        for k in ANCHORS:
            v = getattr(f, k, None)
            if v is not None:
                setattr(f, k, (v[0], v[1] + n))
    f.head = {(int(x), int(y)) for y, x in zip(*np.nonzero(mask))}
    f.hem = int(round(f.belt[1]))
    return f


# ---- what they have on ------------------------------------------------------------------------------------------------------------------------------
def axis_of(f):
    """x of the middle of the front (or of the back) on a row."""
    (nx, ny), (bx, by) = f.neck, f.belt
    return lambda y: nx + (bx - nx) * max(0.0, min(1.2, (y - ny) / max(1.0, by - ny)))


def limbs(pg, f, who):
    """Legs, boots, hands and neck: the same for everybody but for the colours."""
    p = CAST[who]
    shoes = [(int(x), int(y)) for y, x in zip(*np.nonzero(f.r == R['shoe']))]
    for y in range(H):
        for x in range(W):
            role, tone = NAME[f.r[y, x]], int(f.t[y, x])
            if role in LEGS:
                pg.put(x, y, 'legs', tone if role == 'leg' else max(2, tone))
            elif role in HANDS or role == 'neck':
                pg.put(x, y, 'skin', min(3, tone + 1 + (1 if role == 'hand2' and tone == 0 else 0)))
    for x, y in shoes:
        low = f.at(x, y + 1) != R['shoe']
        pg.put(x, y, 'sole' if low and (y == FEET or f.at(x, y + 1) == 0) else 'shoe', 1 if f.at(x - 1, y) == R['shoe'] or f.at(x + 1, y) != R['shoe'] else 0)
        if f.at(x - 1, y) != R['shoe'] and f.at(x + 1, y) != R['shoe'] and (f.at(x - 1, y) or f.at(x + 1, y)):
            pg.put(x, y, 'shoe', 3)                                      # (the edge of the far one, passing behind the leg)
    # the shaft of a boot: so many steps up the leg from the shoe
    low_down = f.belt is not None and f.view not in ('tip', 'over', 'lie') and FEET - f.belt[1] < 10
    step, seen = [q for q in shoes if (q[0] - 1, q[1]) in set(shoes) or (q[0] + 1, q[1]) in set(shoes)], set(shoes)      # (a sliver of the far foot behind the near leg has none)
    on_floor = {q for q in shoes if q[1] >= FEET - 2}
    for k in range(min(p['shaft'], 3) if low_down else p['shaft']):
        nxt = []
        for x, y in step:
            if p['shaft'] < 4 and k and on_floor and not any(abs(x - a) <= 3 for a, _ in on_floor):                     # (a short boot on a foot that is up: mostly sole)
                continue
            for q in ((x, y - 1), (x - 1, y), (x + 1, y), (x - 1, y - 1), (x + 1, y - 1)):
                if q not in seen and f.at(*q) in (R['leg'], R['leg2']) and (f.lie or q[1] <= y):
                    seen.add(q)
                    nxt.append(q)
        for x, y in nxt:
            pg.put(x, y, 'shoe', 2 if f.t[y, x] >= 2 or f.r[y, x] == R['leg2'] else 1)
        step = nxt


def plain(f):
    """His jacket's own drawing taken off the cloth: the two pockets, the edges of its opening. {(x, y): tone} for the pixels that change."""
    out = {}
    knit = f.r == R['knit']
    for y in range(1, H - 1):
        run = []
        for x in range(W + 1):
            on = x < W and f.r[y, x] == R['body'] and f.t[y, x] == 2 and f.t[y - 1, x] <= 1 and f.t[y + 1, x] <= 1 and f.r[y - 1, x] in (R['body'], R['sleeve']) and f.r[y + 1, x] in (R['body'], R['low'])
            if on:
                run.append(x)
            else:
                if len(run) >= 2:
                    for q in run:
                        out[(q, y)] = 1
                run = []
        for x in range(1, W - 1):
            if f.r[y, x] == R['body'] and f.t[y, x] == 2 and (knit[y, x - 1] or knit[y, x + 1]):
                out[(x, y)] = 1
    return out


def tops(pg, f, who):
    """The top half, by the person."""
    view = f.view
    flat = view in ('tip', 'over', 'lie')
    ax = axis_of(f) if f.neck is not None and f.belt is not None else (lambda y: 0.0)
    ny, by = (f.neck[1], f.belt[1]) if not flat else (0, H)
    ease = plain(f) if who != 'alex' else {}
    back = view in ('n', 'ne', 'tip')
    for y in range(H):
        for x in range(W):
            role, tone = NAME[f.r[y, x]], int(f.t[y, x])
            if role not in TORSO + SLEEVES:
                continue
            tone = ease.get((x, y), tone)
            u, v = x - ax(y), y - ny
            if role in SLEEVES:
                pg.put(x, y, 'coat', tone)
                continue
            if flat and role in ('low', 'hem', 'belt'):
                pg.put(x, y, 'coat', max(1, min(2, tone)))
                continue
            if role in ('low', 'hem', 'belt') or role == 'body' and view != 'over' and not back and tone == 3 and abs(u) < 5:
                tone = 2 if (u > 3.4 and not back) or (back and u > 3.6) else 1
            if role == 'knit':
                if who == 'alex' or who == 'vivianne' and view != 'e' and v < 9 and abs(u) <= 0.6 + 2.1 * (1 - v / 9.0):
                    pg.put(x, y, 'knit', tone)
                    continue
                tone = 2 if u > 3.2 else 1
            if back and tone == 3 and view != 'ne':
                tone = 2
            pg.put(x, y, 'coat', tone)
    if who != 'alex':                                                    # (his creases are the jacket's own)
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                if pg.at(x, y) == 'coat' and pg.t[y, x] == 2 and all(pg.at(x + dx, y + dy) == 'coat' and pg.t[y + dy, x + dx] <= 1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy):
                    pg.t[y, x] = 1
    if not flat:
        {'vivianne': _vivianne, 'amina': _amina, 'alex': _alex}[who](pg, f, ax)
    else:
        _flat_trim(pg, f, who)


def hips(f):
    """The first and the last column of the body where his jacket ends."""
    top = int(round(f.belt[1]))
    xs = [x for x in range(W) for y in (top - 1, top) if y < H and NAME[f.r[y, x]] in TORSO]
    return (min(xs), max(xs)) if xs else (int(f.belt[0]) - 5, int(f.belt[0]) + 5)


def _on(pg, f, x, y, mats=('coat', 'knit')):
    return pg.at(x, y) in mats and 0 <= x < W and 0 <= y < H and NAME[f.r[y, x]] in TORSO


def _vivianne(pg, f, ax):
    """A long coat, belted, over a roll-neck."""
    view = f.view
    (nx, ny), (bx, by) = f.neck, f.belt
    skirt(pg, f)
    # the lapels, and the edge where it laps over
    if view in ('se', 's', 'bow'):
        for y in range(int(ny) + 2, int(by) + 1):
            row = [x for x in range(W) if pg.at(x, y) == 'knit']
            if row and y < ny + 10:
                for x, k in ((min(row) - 1, 0), (max(row) + 1, 2)):
                    if _on(pg, f, x, y, ('coat',)):
                        pg.put(x, y, 'coat', k)
            elif y >= ny + 9:
                x = int(round(ax(y) + 0.6))
                if _on(pg, f, x, y, ('coat',)):
                    pg.put(x, y, 'coat', 2)
                if (y - int(ny)) % 4 == 2 and _on(pg, f, x - 1, y, ('coat',)):
                    pg.put(x - 1, y, 'metal', 2)
    if view == 'e':                                                      # from the side: the lapel's edge
        for y in range(int(ny) + 2, int(ny) + 9):
            row = [x for x in range(W) if _on(pg, f, x, y, ('coat',))]
            if row:
                pg.put(max(row), y, 'coat', 0)
                pg.put(max(row) - 1, y, 'coat', 2)
    # the belt
    wy = int(round(by)) - 6
    hl, hr = hips(f)
    for y, k in ((wy, 1), (wy + 1, 2)):
        for x in range(hl - 2, hr + 3):
            if _on(pg, f, x, y):
                pg.put(x, y, 'belt', k if x - ax(y) < 3.2 or view in ('n', 'ne') else 2)
    if view in ('se', 's'):
        x = int(round(ax(wy) + 0.6))
        for dx in (0, 1):
            if _on(pg, f, x + dx, wy, ('belt',)):
                pg.put(x + dx, wy, 'metal', dx)
                pg.put(x + dx, wy + 1, 'metal', 1 + dx)
    roll(pg, f)


def _amina(pg, f, ax):
    """A sweatshirt: a ribbed neck, cuffs and hem, and the fob watch a nurse pins on."""
    view = f.view
    (nx, ny), (bx, by) = f.neck, f.belt
    hem = int(round(by))
    for y in (hem - 1, hem):                                             # the rib it is gathered into
        for x in range(W):
            if NAME[f.r[y, x]] in TORSO:
                pg.put(x, y, 'coat', 2 if (x + (1 if y == hem else 0)) % 2 or y == hem else 1)
    for x in range(W):                                                   # and the fold it makes over it
        if NAME[f.r[hem - 2, x]] in TORSO and pg.t[hem - 2, x] < 2 and x - ax(hem) > -1:
            pg.put(x, hem - 2, 'coat', 2 if (x - int(ax(hem))) % 4 != 1 else 1)
    cuffs(pg, f, 2)
    if view in ('se', 's', 'bow', 'e'):
        a, b = int(math.ceil(nx - 2.6)), int(math.floor(nx + 2.6)) + (1 if view == 'e' else 0)
        for x in range(a, b + 1):                                        # the neckband, a shallow curve
            y = int(ny) + (2 if a < x < b else 1)
            if pg.at(x, y) in ('coat', 'skin') or _on(pg, f, x, y):
                pg.put(x, y, 'coat', 0 if y == int(ny) + 2 else 2)
            for q in range(y + 1, y + 5):                                # his collar was open lower than that
                if f.at(x, q) == R['neck']:
                    pg.put(x, q, 'coat', 1)
    else:
        for x in range(W):
            if NAME[f.r[int(ny) + 1, x]] in TORSO:
                pg.put(x, int(ny) + 1, 'coat', 2)
    if view in ('se', 's'):
        y = int(ny) + 7
        x = int(round(ax(y))) + (3 if view == 'se' else 3)
        if _on(pg, f, x, y) and _on(pg, f, x, y + 2):
            pg.put(x, y, 'watch', 3)
            pg.put(x, y + 1, 'watch', 0)
            pg.put(x, y + 2, 'watch', 1)
            if _on(pg, f, x + 1, y + 2) or _on(pg, f, x + 1, y + 1):
                pg.put(x + 1, y + 1, 'watch', 2)
                pg.put(x + 1, y + 2, 'watch', 2)


def _alex(pg, f, ax):
    """A work jacket, open, over a roll-neck with a band knitted across it; what he carries on his belt."""
    view = f.view
    (nx, ny), (bx, by) = f.neck, f.belt
    hem = int(round(by))
    for y in range(H):
        for x in range(W):
            if pg.at(x, y) == 'knit':
                v = y - int(ny)
                if v in (6, 7, 8, 9):
                    if v in (6, 9) or (x + v) % 2:
                        pg.put(x, y, 'band', pg.t[y, x])
    for y in (hem - 1, hem):                                             # the hem's band
        for x in range(W):
            if NAME[f.r[y, x]] in ('low', 'hem', 'body') and pg.at(x, y) == 'coat':
                pg.put(x, y, 'coat', 2 if y == hem else 1)
    for x in range(W):
        if NAME[f.r[hem - 2, x]] in ('low', 'body') and pg.at(x, hem - 2) == 'coat':
            pg.put(x, hem - 2, 'coat', 2)
    if view in ('se', 's'):                                              # a breast pocket with a flap
        y = int(ny) + 8
        x0 = int(round(ax(y))) - (6 if view == 'se' else 5)
        for x in range(x0, x0 + 3):
            if _on(pg, f, x, y, ('coat',)):
                pg.put(x, y, 'coat', 0)
            if _on(pg, f, x, y + 1, ('coat',)):
                pg.put(x, y + 1, 'coat', 2)
    cuffs(pg, f, 2)
    if view not in ('n', 'ne'):
        roll(pg, f)
    c = int(round(nx - 0.01))
    if view in ('se', 's', 'bow'):                                       # the collar, turned down over the roll of the neck
        for dx, dy, k in ((-3, 1, 0), (-4, 2, 0), (-3, 2, 1), (-4, 3, 1), (-3, 3, 2), (4, 1, 1), (5, 2, 1), (4, 2, 2), (5, 3, 2), (4, 3, 2)):
            q = (c + dx, int(ny) + dy)
            if pg.at(*q) in ('coat', 'knit', 'skin') or pg.at(q[0], q[1] + 1) in ('coat', 'collar') and abs(dx) < 5:
                pg.put(q[0], q[1], 'collar', k)
    elif view == 'e':
        for dx, dy, k in ((-3, 0, 0), (-2, 0, 0), (-3, 1, 1), (-2, 1, 1), (-1, 1, 0), (-1, 2, 1), (0, 2, 0), (0, 3, 1), (1, 3, 1)):
            pg.put(c + dx, int(ny) + dy + 1, 'collar', k)
    else:
        for x in range(W):
            if NAME[f.r[int(ny) + 1, x]] in TORSO and abs(x - nx) <= 4.5:
                pg.put(x, int(ny) + 1, 'collar', 0 if x < nx + 1 else 1)
                pg.put(x, int(ny) + 2, 'collar', 2)


def roll(pg, f):
    """The rolled neck of a jumper: over the throat, up to the chin, and down inside the collar."""
    nx, y0 = f.neck[0], int(f.neck[1])
    a, b = int(math.ceil(nx - 2.1)), int(math.floor(nx + 2.1))
    if f.view == 'e':
        a, b = a + 1, b + 1
    for y in range(y0 + 2, y0 + 7):
        for x in range(a - 2, b + 3):
            if f.at(x, y) == R['neck']:
                pg.put(x, y, 'knit', 1)
    for y, k in ((y0 - 1, 0), (y0, 1), (y0 + 1, 2 if f.view != 'n' else 1)):
        for x in range(a, b + 1):
            pg.put(x, y, 'knit', min(3, k + (1 if x == b else 0)))


def cuffs(pg, f, tone):
    """The last of each sleeve before the hand."""
    hands = [(int(x), int(y)) for y, x in zip(*np.nonzero((f.r == R['hand']) | (f.r == R['hand2'])))]
    for y in range(H):
        for x in range(W):
            if pg.at(x, y) == 'coat' and NAME[f.r[y, x]] in SLEEVES + ('body',) and any(abs(x - a) <= 1 and abs(y - b) <= 1 for a, b in hands):
                if NAME[f.r[y, x]] in SLEEVES or f.view in ('tip', 'over', 'lie'):
                    pg.t[y, x] = max(pg.t[y, x], tone)


# ---- the skirts of a coat ---------------------------------------------------------------------------------------------------------------------------
LONG = 8                                                                # how far below his jacket's hem Vivianne's coat goes


def skirt(pg, f):
    """The coat below the belt: it hangs from the hips, is carried out by the legs a column a row at the most, and falls open in front, where the legs are seen through it with its dark inside behind them."""
    view = f.view
    (bx, by) = f.belt
    top = int(round(by))
    if top >= H:
        return
    hl, hr = hips(f)
    leg = lambda x, y: 0 <= x < W and 0 <= y < H and NAME[f.r[y, x]] in LEGS + ('shoe',)
    low = FEET - top < 12                                                # crouched, or on his knees
    n = min(LONG, FEET - top - (1 if low else 2))
    lo, hi = float(hl), float(hr)
    wind = 1.6 if f.name == 'run_se' else 0.0
    for k in range(1, n + 1):
        y = top + k
        xs = [x for x in range(W) if leg(x, y)]
        a, b = (min(xs), max(xs)) if xs else (hl, hr)
        want_l, want_r = min(hl - k / 3.5, a - 1), max(hr + k / 4.0, b + 1)
        if view in ('se', 'e', 'bow'):                                   # it does not follow a leg that is out in front: that comes out through the opening
            want_r = min(want_r, hr + 1 + k / (3.0 if view == 'se' else 4.0))
        lo = max(want_l, lo - 1.0, hl - (0.62 if wind else 0.75) * k - 1.0)
        hi = min(want_r, hi + 1.0, hr + 0.6 * k + 1.0)
        l, r = int(round(lo)), int(round(hi))
        cut_l, cut_r = _opening(view, bx, k, l, r, low)
        if view == 's' and k <= n - 2:                                   # a knee that is lifted is under it
            for x in xs:
                if x < l or x > r:
                    pg.put(x, y, 'coat', 0 if not leg(x, y - 1) else (3 if not leg(x, y + 1) else 1))
        for x in range(l, r + 1):
            if NAME[f.r[y, x]] in HANDS + SLEEVES:
                continue
            last = k == n
            if cut_l is not None and cut_l < x < cut_r:
                if not leg(x, y):
                    pg.put(x, y, 'coat', 3)
                continue
            far = cut_l is not None and x >= cut_r and view != 's'
            if far and leg(x, y):                                        # the far side of it is behind the legs
                continue
            w = (x - l) / max(1.0, float(r - l))
            tone = 2 if far else 1
            if not far:
                fold = _folds(view, x, k, hl, hr, bx)
                tone = fold if fold is not None else tone
                if w > 0.86 and view in ('n', 's', 'ne'):
                    tone = max(tone, 2)
            pg.put(x, y, 'coat', 3 if last and not far else (3 if last else tone))
    if low and view in ('se', 'bow'):                                    # what is behind him goes to the floor
        for y in range(top + 1, FEET):
            d = y - top
            for x in range(hl - 2 - d // 3, hl + 2):
                if 0 <= x < W and pg.at(x, y) in ('', 'legs') and NAME[f.r[y, x]] not in HANDS + SLEEVES + ('shoe',):
                    pg.put(x, y, 'coat', 2 if x > hl else (3 if y == FEET - 1 else 1))


def _opening(view, bx, k, l, r, low):
    """(the last column of the near side, the first of the far one) of the coat's front on the k-th row under the belt; (None, None) where it is whole."""
    if view in ('n', 'ne'):
        return None, None
    if view == 's':
        return bx - 0.2 - 0.26 * k, bx + 0.2 + 0.26 * k
    if view == 'e':
        return bx + 1.5 - 0.15 * k, 99
    if low:
        return bx - 0.5 - 0.5 * k, bx + 3.0 + 0.2 * k
    return bx + 0.6 - 0.05 * k, bx + 2.6 + 0.35 * k


def _folds(view, x, k, hl, hr, bx):
    """The tone of a fold at this place of the skirt, or None: two or three lines that start at the belt and lean out with the cloth."""
    if view == 'n':
        c = int(round(bx + 0.5))
        if x == c and k > 1:
            return 3 if k > 4 else 2                                     # the vent
        if x in (hl + 2 - k // 4, hr - 2 + k // 4):
            return 2
        return 0 if x == hl + 1 - k // 4 and k < 7 else None
    if x == hl + 3 - k // 3 or x == hl + 7 - k // 5:
        return 2
    if x == hl + 1 - k // 3 and k < 7:
        return 0
    return None


def biggest(cells):
    """The largest of the pieces these pixels make."""
    mask = np.zeros((H, W), bool)
    for x, y in cells:
        mask[y, x] = True
    return max(pieces(mask, True), key=len, default=[])


def _flat_trim(pg, f, who):
    """Going over the banister, or down on the floor: only what still shows."""
    p = CAST[who]
    low = biggest([(int(x), int(y)) for y, x in zip(*np.nonzero((f.r == R['low']) | (f.r == R['hem'])))])
    legs = [(int(x), int(y)) for y, x in zip(*np.nonzero((f.r == R['leg']) | (f.r == R['leg2'])))]
    if who == 'alex':
        for x, y in low:
            if f.r[y, x] == R['hem']:
                pg.put(x, y, 'coat', 2)
    if who in ('alex', 'amina'):
        cuffs(pg, f, 2)
    if who == 'amina':
        for x, y in low:
            if f.r[y, x] == R['hem'] or any(q in legs for q in ((x + 1, y), (x, y + 1), (x - 1, y))):
                pg.put(x, y, 'coat', 2)
    if who == 'vivianne' and low and legs:                               # the coat goes on down the legs from the hem, the way they point
        cx, cy = sum(q[0] for q in low) / len(low), sum(q[1] for q in low) / len(low)
        far = sorted(legs, key=lambda q: -math.hypot(q[0] - cx, q[1] - cy))[:12]
        tx, ty = sum(q[0] for q in far) / len(far) - cx, sum(q[1] for q in far) / len(far) - cy
        L = math.hypot(tx, ty) or 1.0
        tx, ty = tx / L, ty / L
        edge = max((x - cx) * tx + (y - cy) * ty for x, y in low)
        side = [(x - cx) * -ty + (y - cy) * tx for x, y in low]
        a, b = min(side), max(side)
        for y in range(H):
            for x in range(W):
                s, q = (x - cx) * tx + (y - cy) * ty, (x - cx) * -ty + (y - cy) * tx
                d = s - edge
                if -1.0 <= d <= LONG - 1 and a - 0.3 - d * 0.12 <= q <= b + 0.3 + d * 0.12 and NAME[f.r[y, x]] in ('none',) + LEGS:
                    if f.view == 'lie' and y > FEET or f.view == 'over' and NAME[f.r[y, x]] == 'none' and q < (a + b) / 2 and d > 3:
                        continue
                    pg.put(x, y, 'coat', 3 if d > LONG - 2 else (2 if q > b - 1.5 or abs(q - (a + b) / 2) < 0.6 and f.view == 'tip' else 1))
        # her belt, across the small of the back
        for y in range(H):
            for x in range(W):
                s = (x - cx) * tx + (y - cy) * ty - edge
                if -8.0 <= s < -6.0 and NAME[f.r[y, x]] in ('body', 'low') and pg.at(x, y) == 'coat' and a - 0.5 <= (x - cx) * -ty + (y - cy) * tx <= b + 0.5:
                    pg.put(x, y, 'belt', 1 if s < -7.0 else 2)


# ---- heads and hair ---------------------------------------------------------------------------------------------------------------------------------
def head_of(f):
    """(which head, x and y of its top left corner) for this frame."""
    view = f.view
    if view == 'ne' and not (f.name == 'walk_up_diag' or f.name == 'grab_up' and f.i < 3):
        sx, top = f.skull                                                # searching a wall or the floor by it: the face has come round to the side
        return 'e', int(round(sx - 6 + 0.01)), int(top) - 3
    if view == 'se' and f.name == 'run_se':
        return 'blown', int(f.eye[0]) - 8, int(f.eye[1]) - 8
    if view in ('tip', 'over'):
        return view, 0, 0
    kind, px, py = HEADS.PIN[view]
    if kind == 'eye':
        return view, int(f.eye[0]) - px, int(f.eye[1]) - py
    if kind == 'nape':
        return view, int(math.floor(f.skull[0] - px + 0.3)), int(f.neck[1]) - py
    xs, ys = [x for x, _ in f.head], [y for _, y in f.head]
    if view == 'lie':
        return view, min(xs) - px, FEET - 11
    return view, min(xs) - px, min(ys) - py


def quarter(rows):
    """A head on its back: the side view turned a quarter, the crown to the left and the face up. (Of his own four frames over the rail, each is this.)"""
    n = len(rows[0])
    return [''.join(rows[j][i] for j in range(len(rows))) for i in range(n - 1, -1, -1)]


def head(pg, f, who, which, x0, y0):
    if which in ('tip', 'over'):
        return _air_head(pg, f, who, which)
    rows = HEADS.grid(who, which if which in HEADS.HEADS[who] else 'se')
    ey = y0 + 8
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            if c == '.':
                continue
            if c == 'L' and f.look and j == 8:                           # shut, for a blink or a blow: a line
                c = 'K'
            _letter(pg, x0 + i, y0 + j, c)
    if f.look in ('yell', 'ow') and which in ('se', 'blown'):
        for dx in ((2, 3, 4) if f.look == 'yell' else (3, 4)):
            for dy in (3, 4) if f.look == 'yell' else (3,):
                pg.put(x0 + 8 + dx, ey + dy, 'mouth')


def _letter(pg, x, y, c):
    if c in 'MCND':
        pg.put(x, y, 'hair', 'MCND'.index(c))
    elif c in 'HKIP':
        pg.put(x, y, 'skin', 'HKIP'.index(c))
    elif c == 'L':
        pg.put(x, y, 'eye')
    elif c == 'R':
        pg.put(x, y, 'cheek')
    elif c == 'W':
        pg.put(x, y, 'watch', 0)


def _air_head(pg, f, who, which):
    """Over the banister. On the back: the side view turned a quarter. Head first with the back to us: the back of the head, leant over by whole pixels as far as it will go and then a quarter turn."""
    sx, sy = f.skull
    if which == 'over':
        rows = quarter(HEADS.grid(who, 'e'))
        ys = [j for j, r in enumerate(rows) if r.strip('.')]
        xs = [i for r in rows for i, c in enumerate(r) if c != '.']
        x0, y0 = int(round(sx - (min(xs) + max(xs)) / 2.0)), int(round(sy - (min(ys) + max(ys)) / 2.0))
        for j, row in enumerate(rows):
            for i, c in enumerate(row):
                if c != '.':
                    _letter(pg, x0 + i, y0 + j, c)
        return
    rows = HEADS.grid(who, 'n')[:12]
    a = math.radians(90 - f.tilt)                                        # how far it has gone over
    cells = {}
    mid = (7.5, 7.0)
    ca, sa = math.cos(a), math.sin(a)
    for y in range(int(sy) - 11, int(sy) + 12):
        for x in range(int(sx) - 11, int(sx) + 12):
            dx, dy = x - sx, y - sy
            u, v = dx * ca - dy * sa + mid[0], dx * sa + dy * ca + mid[1]
            i, j = int(round(u)), int(round(v))
            if 0 <= j < len(rows) and 0 <= i < len(rows[0]) and rows[j][i] != '.':
                cells[(x, y)] = rows[j][i]
    for (x, y), c in cells.items():                                      # a single odd pixel left by the turn takes the colour round it
        near = [cells.get((x + dx, y + dy)) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy)]
        if near.count(c) <= 1:
            pick = [q for q in near if q]
            c = max(sorted(set(pick)), key=pick.count) if pick else c
        _letter(pg, x, y, c)


# Vivianne's hair: where each strand leaves the head (in the grid of that head), which way, how long, how wide, its tone, and whether it is seen behind her or in front. To just past her shoulders, as in her portrait.
def _lock(x, y, dx, dy, long_, wide, tone, layer='front'):
    return {'at': (x, y), 'way': (dx, dy), 'long': long_, 'wide': wide, 'tone': tone, 'layer': layer}


LOCKS = {
    'se': [_lock(16.0, 8.5, 0.10, 1, 8.5, 0.8, 2), _lock(14.9, 9.5, 0.04, 1, 9.0, 0.8, 1),
           _lock(7.4, 10.5, 0.02, 1, 8.0, 0.8, 2), _lock(3.4, 9.0, -0.12, 1, 11.0, 0.9, 1), _lock(6.3, 10.5, -0.02, 1, 10.5, 0.85, 1), _lock(4.9, 10.0, -0.07, 1, 12.0, 0.9, 0)],
    'blown': [_lock(13.4, 11.0, -0.6, 0.8, 8.0, 0.8, 2, 'behind'), _lock(4.6, 11.0, -0.75, 0.65, 10.0, 0.85, 2), _lock(1.8, 6.6, -1, 0.25, 12.0, 0.9, 1), _lock(3.4, 10.2, -0.85, 0.5, 12.0, 0.9, 1),
              _lock(1.9, 8.0, -1, 0.32, 13.0, 0.9, 0), _lock(2.4, 9.2, -0.95, 0.4, 12.5, 0.85, 1)],
    'e': [_lock(6.4, 10.5, 0.03, 1, 8.5, 0.8, 2), _lock(2.0, 9.5, -0.12, 1, 11.0, 0.9, 1), _lock(5.2, 10.5, -0.02, 1, 10.5, 0.9, 1), _lock(3.5, 10.0, -0.07, 1, 12.0, 0.9, 0)],
    's': [_lock(3.0, 9.5, -0.08, 1, 10.5, 0.85, 1), _lock(4.2, 10.0, -0.02, 1, 11.0, 0.85, 0), _lock(5.3, 10.5, 0.02, 1, 8.5, 0.75, 2),
          _lock(14.6, 9.5, 0.08, 1, 10.5, 0.85, 2), _lock(13.4, 10.0, 0.02, 1, 11.0, 0.85, 1), _lock(12.3, 10.5, -0.02, 1, 8.5, 0.75, 1)],
    'ne': [_lock(2.0, 10.0, -0.10, 1, 10.0, 0.9, 1), _lock(10.8, 10.5, 0.04, 1, 9.0, 0.9, 2), _lock(9.4, 10.5, 0.02, 1, 10.5, 0.9, 1), _lock(7.8, 10.5, 0.0, 1, 11.0, 0.9, 1), _lock(4.7, 10.5, -0.04, 1, 11.5, 0.9, 1),
           _lock(6.2, 10.5, -0.02, 1, 11.0, 0.85, 0), _lock(3.3, 10.5, -0.07, 1, 11.0, 0.9, 0)],
    'n': [_lock(2.0, 10.0, -0.10, 1, 9.5, 0.9, 1), _lock(14.0, 10.0, 0.10, 1, 9.5, 0.9, 2), _lock(12.6, 10.5, 0.06, 1, 10.5, 0.9, 1), _lock(11.1, 10.5, 0.03, 1, 11.0, 0.9, 1), _lock(8.1, 10.5, 0.0, 1, 11.0, 0.8, 2),
          _lock(9.6, 10.5, 0.01, 1, 11.5, 0.9, 1), _lock(4.9, 10.5, -0.03, 1, 11.0, 0.9, 1), _lock(6.5, 10.5, -0.01, 1, 11.5, 0.9, 0), _lock(3.4, 10.5, -0.06, 1, 10.5, 0.9, 0)],
    'bow': [_lock(13.8, 7.5, 0.08, 1, 9.5, 0.85, 2), _lock(12.7, 8.0, 0.04, 1, 10.5, 0.85, 1), _lock(5.0, 9.0, 0.0, 1, 8.5, 0.8, 2), _lock(2.6, 8.0, -0.06, 1, 10.5, 0.9, 1), _lock(3.9, 8.5, -0.03, 1, 11.0, 0.9, 0)],
}


LAID = [([(10.5, 4.5), (13.0, 6.2), (15.0, 8.8), (19.0, 10.6)], 0.95, 1), ([(9.5, 5.0), (12.0, 7.4), (14.0, 9.8), (17.5, 11.0)], 0.95, 0), ([(8.5, 6.0), (10.5, 8.6), (12.5, 10.4), (15.0, 11.2)], 0.9, 1),
        ([(4.4, 4.5), (2.2, 6.8), (0.8, 9.6), (-2.0, 10.9)], 0.9, 1), ([(4.8, 6.0), (3.2, 8.4), (1.6, 10.6)], 0.85, 0)]                   # where it lies when she does, put down by hand


def air_locks(f):
    """Where the strands leave a head that is over the banister: out of its crown, and hanging."""
    sx, sy = f.skull
    if f.view == 'over':
        return [_lock(sx - 4.4 + 1.45 * k, sy + 3.0 + (0, 1.2, 1.8, 1.9, 1.6, 1.0)[k], -0.35 + 0.13 * k, 1, (9.5, 11.0, 11.5, 11.0, 10.0, 8.0)[k], 0.9, (1, 0, 1, 1, 0, 2)[k]) for k in range(6)]
    a = math.radians(f.tilt)
    nx, ny = math.cos(a), math.sin(a)                                    # down the neck
    px, py = -ny, nx                                                     # across it
    return [_lock(sx + px * s + nx * 2.0, sy + py * s + ny * 2.0, nx * 0.6, ny * 0.6 + 0.6, long_, 0.95, tone) for s, long_, tone in ((-4.2, 9, 1), (-2.8, 10, 0), (-1.4, 11, 1), (0.0, 11, 2), (1.4, 11, 1), (2.8, 10, 0), (4.2, 9, 1))]


CLIPS = json.load(open(os.path.join(OUT, 'joe_v2', 'clips.json'), encoding='utf-8'))['clips']
WALKS = json.load(open(os.path.join(OUT, 'joe_v2', 'walk.json'), encoding='utf-8'))
WIND = {'walk_se2': 42.0, 'walk_e': 42.0, 'run_se': 101.0, 'walk_up_diag': 24.0, 'crouch_walk': 34.0, 'dying_walk': 20.0}      # px/s of air past her: how far back it lies (walking, less than she really goes: a coat and a stairwell)
STILL = {'idle': 0.9, 'grab': 0.6, 'crouch_grab': 0.6, 'pack_open': 0.8, 'dying_idle': 0.7, 'grab_up': 0.6, 'crouch_grab_up': 0.6}     # she stands or kneels: what moves it is the draught, a wave that runs down it once a round
ROUND = {'idle', 'walk_se2', 'walk_e', 'run_se', 'walk_up', 'walk_up_diag', 'stairs_up', 'stairs_down', 'crouch_walk', 'dying_walk', 'dying_idle', 'grab', 'crouch_grab', 'pack_open', 'crouch_grab_up'}


def fps_of(name):
    if name == 'idle':
        return 3.0
    if name in CLIPS:
        return float(CLIPS[name]['fps'])
    group, key = name.split('_', 1)
    return float(WALKS[group + 's'][key]['fps'])


def hang(figs, name):
    """[[(lock, its points)] a frame]: the hair over the whole clip. A clip that shows the head two ways is worked out a stretch at a time."""
    marks = [head_of(f) for f in figs]
    out = [[] for _ in figs]
    i = 0
    while i < len(figs):
        j = i
        while j + 1 < len(figs) and marks[j + 1][0] == marks[i][0]:
            j += 1
        which = marks[i][0]
        if which != 'lie':
            per = [(air_locks(figs[k]) if which in ('tip', 'over') else LOCKS[which]) for k in range(i, j + 1)]
            whole = i == 0 and j == len(figs) - 1
            for n in range(len(per[0])):
                roots = []
                for k in range(i, j + 1):
                    lk, (_, x0, y0) = per[k - i][n], marks[k]
                    roots.append((x0 + lk['at'][0], y0 + lk['at'][1], lk['way'][0], lk['way'][1]))
                loop = whole and name in ROUND
                lk0 = per[0][n]
                long_ = lk0['long']
                if which == 'se' and lk['at'][0] > 13:                    # the lock on the far side of her face: shorter when she leans out over it, or it hangs like a rope
                    out_ = max(abs(figs[k].neck[0] - figs[k].belt[0]) for k in range(i, j + 1)) if loop else 0.0
                    long_ -= max(0.0, min(3.0, (out_ - 3.0) * 0.8))
                pts = HAIR.swing(roots, fps_of(name), WIND.get(name, 0.0), loop, long_, floor=FEET - 0.5, gravity=HAIR.GRAVITY if loop else 520.0, damp=2.2 if loop else 6.0,
                                 reach=46.0 if which == 'blown' else 38.0, settle=0 if loop or j < len(figs) - 1 else 4)
                for k in range(i, j + 1):
                    q = pts[k - i]
                    if which not in ('blown', 'tip', 'over'):
                        run = (k - i) / float(j - i + 1) if name in STILL else 0.0
                        q = HAIR.wave(q, STILL.get(name, 0.55), run + 0.02 * lk0['at'][0], 0.9)
                    out[k].append((per[k - i][n], q))
        else:
            for k in range(i, j + 1):
                _, x0, y0 = marks[k]
                up = 3.0 if k == i else 0.0                               # the frame she lands on: it has not all come down
                for knots, wide, tone in LAID:
                    line = [(x0 + a, y0 + b - up * max(0.0, (m - 1) / (len(knots) - 1.0))) for m, (a, b) in enumerate(knots)]
                    out[k].append((_lock(0, 0, 0, 1, 1, wide, tone), HAIR.curve(line)))
        i = j + 1
    return out


def comb(pg, f, locks, layer):
    """The strands of one layer: each its own tone, the far edge of them all dark; and the shade they throw on the cloth."""
    drawn = {}
    for lk, pts in locks:
        if lk['layer'] == layer:
            for q in HAIR.strand(pts, lk['wide']):
                drawn[q] = lk['tone']
    eyes = [(int(x), int(y)) for y, x in zip(*np.nonzero(pg.m == pg.names.index('eye')))] if 'eye' in pg.names else []
    drawn = {q: t for q, t in drawn.items() if q[1] <= FEET and not any(q[0] == a and abs(q[1] - b) <= 1 for a, b in eyes)}      # (never over an eye)
    hair = lambda x, y: (x, y) in drawn or pg.at(x, y) == 'hair'
    for _ in range(2):                                                   # no pinholes where the strands part, and no single pixel off by itself
        for x, y in sorted({(x + a, y + b) for x, y in drawn for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))} - set(drawn)):
            if pg.at(x, y) != 'hair' and y <= FEET and (hair(x - 1, y) + hair(x + 1, y) + hair(x, y - 1) + hair(x, y + 1)) >= 3 and not any(x == a and abs(y - b) <= 1 for a, b in eyes):
                drawn[(x, y)] = 2
    for x, y in [q for q in drawn if hair(q[0] - 1, q[1]) + hair(q[0] + 1, q[1]) + hair(q[0], q[1] - 1) + hair(q[0], q[1] + 1) == 0]:
        del drawn[(x, y)]
    was = {q for q in drawn if pg.at(*q) == 'hair'}
    for (x, y), t in drawn.items():
        if (x, y) in was and layer == 'front' and f.view not in ('lie', 'tip', 'over'):                                       # over the cap: the cap's own streaks stay
            continue
        edge = (x + 1, y) not in drawn and pg.at(x + 1, y) != 'hair'
        pg.put(x, y, 'hair', min(3, max(t, 2) if edge and t else (1 if edge else t)) if layer != 'behind' else min(3, t + 1))
    if layer != 'behind':
        for x, y in drawn:
            for q in ((x + 1, y), (x, y + 1), (x + 1, y + 1)):
                if q not in drawn:
                    pg.shade(q[0], q[1], ('coat', 'knit', 'belt', 'legs'))


# ---- one frame --------------------------------------------------------------------------------------------------------------------------------------
def under_head(pg, f):
    """Where his head hid his shoulders and theirs does not: the cloth goes on under it."""
    todo = [(x, y) for x, y in f.head if not pg.at(x, y)]
    for _ in range(12):
        new = []
        for x, y in todo:
            side = [pg.at(x + d, y) == 'coat' or pg.at(x + d, y) == 'knit' for d in (-1, 1)]
            below = pg.at(x, y + 1) in ('coat', 'knit')
            if (side[0] and side[1]) or below and (side[0] or side[1]) and f.neck is not None and y > f.neck[1] - 1:
                new.append((x, y))
        if not new:
            break
        for x, y in new:
            pg.put(x, y, 'coat', 2)
            todo.remove((x, y))


def throat(pg, f, who):
    """No daylight between a chin and a collar: the neck goes on up to the head, whichever way the head lies."""
    mat = 'skin' if who == 'amina' else 'knit'
    flesh = ('skin', 'hair', 'cheek', 'eye', 'mouth', 'watch')
    if f.view == 'over':                                                 # on the back, the crown to the left
        cy = int(round(f.skull[1]))
        for y in range(cy - 1, cy + 3):
            face = [x for x in range(W) if pg.at(x, y) in flesh and x < f.skull[0] + 9]
            if not face:
                continue
            gap = [x for x in range(max(face) + 1, max(face) + 6) if not pg.at(x, y)]
            if gap and gap[0] == max(face) + 1 and pg.at(gap[-1] + 1, y) and gap[-1] - gap[0] == len(gap) - 1:
                for x in gap:
                    pg.put(x, y, mat, 2 if y > cy else 1)
        return
    if f.neck is None or f.view in ('tip', 'lie', 'bow'):
        return
    nx, ny = f.neck
    for x in range(int(math.ceil(nx - 2.1)), int(math.floor(nx + 2.1)) + 1):
        up = [y for y in range(int(ny) - 6, int(ny) + 2) if pg.at(x, y) in flesh and not pg.at(x, y + 1)]
        for y0 in up[-1:]:
            y = y0 + 1
            while y <= ny + 2 and not pg.at(x, y):
                pg.put(x, y, mat, 2)
                y += 1


def paint(f, who, locks):
    """`f` (already rebuilt) as `who`, a picture of the 64 x 60 cell."""
    pg = Page(who)
    which, x0, y0 = head_of(f)
    comb(pg, f, locks, 'behind')
    limbs(pg, f, who)
    tops(pg, f, who)
    under_head(pg, f)
    if who == 'alex' and f.view not in ('tip', 'over', 'lie'):
        _keys(pg, f)
    comb(pg, f, locks, 'over')
    if f.view in ('n', 'ne', 'tip'):
        head(pg, f, who, which, x0, y0)
        comb(pg, f, locks, 'front')
    else:
        head(pg, f, who, which, x0, y0)
        comb(pg, f, locks, 'front')
    throat(pg, f, who)
    if locks and f.neck is not None:                                     # between her cheek and her collar it is more hair, in the dark there
        for y in range(int(f.neck[1]) - 4, int(f.neck[1]) + 3):
            on = [x for x in range(W) if 0 <= y < H and pg.at(x, y) == 'hair']
            for x in range(min(on), max(on)) if len(on) > 1 else ():
                if not pg.at(x, y) and all(any(pg.at(x + d * k, y) for k in range(1, 5)) for d in (-1, 1)):
                    pg.put(x, y, 'hair', 3)
    if locks:                                                            # a hand that is up in front of her is in front of her hair too
        for y in range(H):
            for x in range(W):
                role = NAME[f.r[y, x]]
                if role in HANDS and pg.at(x, y) == 'hair' and f.view in ('se', 'e', 's', 'bow'):
                    pg.put(x, y, 'skin', min(3, int(f.t[y, x]) + 1 + (1 if role == 'hand2' and f.t[y, x] == 0 else 0)))
    return pg.picture()


def _keys(pg, f):
    """The super's keys, on a ring at his right hip: they show below the jacket."""
    if f.view in ('ne',) or f.belt is None:
        return
    top = int(round(f.belt[1]))
    if FEET - top < 9:
        return
    xs = [x for x in range(W) if NAME[f.r[top, x]] in TORSO]
    if not xs:
        return
    x = {'n': max(xs) - 2, 's': min(xs) + 2, 'se': min(xs) + 2, 'bow': min(xs) + 2, 'e': min(xs) + 3}[f.view]
    sway = {'walk_se2': (0, -1, -1, 0, 0, 1, 1, 0), 'walk_e': (0, -1, -1, 0, 0, 1, 1, 0, 0), 'run_se': (-1, -1, 0, 0, -1, -1, 0, 0)}.get(f.name, (0,) * 16)[f.i]
    for dx, dy, k in ((0, 1, 1), (1, 1, 0), (sway, 2, 2), (sway + 1, 2, 1), (sway, 3, 3), (sway + 1, 3, 2), (sway, 4, 2)):
        if NAME[f.r[min(H - 1, top + dy), x + dx]] not in HANDS:
            pg.put(x + dx, top + dy, 'keys', k)


_SHOTS = {}


def _strip(job):
    """One strip of one of them: [picture of the 64 x 60 cell as an array, ...]."""
    who, name = job
    p = CAST[who]
    figs = [rebuild(CP.figure(name, i, s), p['build']) for i, s in enumerate(_SHOTS[name])]
    locks = hang(figs, name) if who == 'vivianne' else [[] for _ in figs]
    return [np.asarray(paint(f, who, lk)) for f, lk in zip(figs, locks)]


def strips(names=None):
    """{who: {strip: [picture of the 64 x 60 cell, ...]}} and the shots they stand on. Every strip is its own job, shared out over the machine's cores."""
    if not _SHOTS:
        _SHOTS.update(CP.shots())
    jobs = [(who, name) for who in CAST for name in _SHOTS if (not names or name in names) and (name == 'idle' or who not in PIXELLAB)]
    jobs.sort(key=lambda q: -len(_SHOTS[q[1]]))
    n = min(4, os.cpu_count() or 1)
    if n > 1 and len(jobs) > 3:
        with multiprocessing.get_context('fork').Pool(n) as pool:
            done = pool.map(_strip, jobs, chunksize=1)
    else:
        done = [_strip(q) for q in jobs]
    out = {who: {} for who in CAST}
    for (who, name), pics in zip(jobs, done):
        out[who][name] = [Image.fromarray(p) for p in pics]
    return out, _SHOTS


# The far sleeve was the darkest step of its cloth, and held out it read as another garment (owner, round 70b, of Alex). The stills that were sent keep the old step; whatever reaches the game is repainted, here and in cast_assemble.py.
REPAINT = {'alex': {'48392e': '5b4939'},
           # (a mustard jumper with a cream T-shirt at its neck, and blue jeans, where a navy sweatshirt and teal scrubs were: owner, 2027-01-02, "her hair colour and clothes colouring are similar"... "like a nurse")
           'amina': {'6576a2': 'e6d8b8', '4c5a84': 'cc9a3e', '394464': 'a07230', '282f48': '7a5526', '74beb4': '6a84b0', '4f9d95': '4a6290', '387874': '364a70', '275652': '263450'}}


def repaint(im, who):
    a = np.array(im.convert('RGBA'))
    for old, new in REPAINT.get(who, {}).items():
        o, n = ([int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in (old, new)); a[(a[:, :, :3] == o).all(axis=2) & (a[:, :, 3] > 0), :3] = n
    return Image.fromarray(a)


# Amina's shorter body squashed her far hand to one row of pixels at the hip (round 70b). The still that was sent keeps it (no answer copied it); standing in the game she has a whole hand, his size: column, row, wide, high in the cell.
FAR_HAND = {('amina', 'idle'): (67, 4, (3, 5), (134, 80, 46))}               # the squashed row's first column and width, the hand's size, its tone; its row is found (she breathes)


def far_hand(im, who, name):
    if (who, name) in FAR_HAND:
        x, n, (w, h), tone = FAR_HAND[(who, name)]
        for c in range(0, im.width, CP.CELL):
            rows = [y for y in range(60, 80) if all(im.getpixel((c + i, y)) == tone + (255,) for i in range(x, x + n))]
            assert rows, 'frame %d: the squashed hand is not where FAR_HAND says: look at her and move it' % (c // CP.CELL)
            im.paste((0, 0, 0, 0), (c + x, rows[0], c + x + n, rows[-1] + 1)); im.paste(tone + (255,), (c + x, rows[0], c + x + w, rows[0] + h))
    return im


def shoulder(pic):
    """Alex standing: his near shoulder was a flat ledge with a square corner (owner, round 75: "too rectangular... missing some pixels to round it"). A slope off the collar, and the corners taken off."""
    a = np.array(pic.convert('RGBA'))
    x0 = int(np.nonzero(a[:, :, 3])[1].min()); top = int(np.nonzero(a[:, :, 3])[0].min())
    y = next(y for y in range(top + 12, top + 22) if a[y, x0 + 1, 3])
    m = a[:, x0:]
    jacket = m[y, 2].copy()
    m[y, 1] = 0
    m[y - 1, 3:5] = jacket
    m[y - 1, 3, :3] = (jacket[:3] * 1.12).clip(0, 255)
    m[y - 2, 4] = jacket
    m[y, 2, :3] = (jacket[:3] * 1.10).clip(0, 255)
    x = int(np.nonzero(m[y - 2, :, 3])[0][-1])
    m[y - 2, x] = 0
    m[y - 1, x, :3] = (m[y - 1, x, :3] * .85).astype('uint8')
    return Image.fromarray(a)


SKIN_V, SHADE_V, NECK_V = (243, 201, 166), (220, 160, 124), (184, 122, 92)
SCARF_V = {(127, 117, 91): (160, 164, 162), (194, 183, 151): (222, 224, 218), (165, 154, 123): (196, 199, 195), (92, 84, 63): (132, 136, 136)}      # the scarf's four tones -> the plain off-white T-shirt that is there now (a purple one read as a bruise: owner)
HAIR_V = {(217, 167, 88), (240, 207, 134), (168, 116, 60)}


def eyes(a):
    """Both eyes of a picture at its true size: (the lower row, first column, last column), or None when two are not to be seen (from behind, from the side, lying down)."""
    on = np.nonzero(a[:, :, 3])[0]
    if not len(on): return None
    top, best = int(on.min()), None
    for y in range(top + 3, min(top + 15, a.shape[0])):
        xs = np.nonzero((a[y, :, 3] > 0) & (a[y, :, :3].max(-1) < 12))[0]
        if 2 <= len(xs) <= 5 and 3 <= xs[-1] - xs[0] <= 6 and (np.diff(xs) > 1).sum() == 1:
            if best is None or y == best[0] + 1: best = (y, int(xs[0]), int(xs[-1]))
    return best


def jaw(pic):
    """Vivianne's face, down to the chin (owner, 2027-01-02: "the bottom of Vivianne's face is missing face. She seems to lack the shadows of face"): her scarf began two rows under her eyes, where the other three
    have a cheek, a jaw and a chin. Four rows now, in her own two skins, the far side in shade; only coat, scarf and the shade behind the hair give way, never a lock of hair or a hand."""
    a = np.array(pic.convert('RGBA')); e = eyes(a)
    if e is None: return topped(a)
    y, l, r = e
    for dy, x0, x1, lit in ((1, l, r, r), (2, l, r, r - 2), (3, l, r - 1, r - 2), (4, l + 1, r - 2, r - 4)):
        if y + dy >= a.shape[0]: break
        for x in range(x0, x1 + 1):
            c = tuple(int(v) for v in a[y + dy, x, :3])
            if a[y + dy, x, 3] and c not in HAIR_V and c != BLACK:
                a[y + dy, x, :3] = SKIN_V if x <= lit else SHADE_V
    for dy, x0, x1, tone in ((5, l, r - 1, NECK_V), (6, l, r - 1, SHADE_V), (7, l + 1, r - 2, SKIN_V)):      # the neck, in the chin's shadow and out of it, where the scarf was
        for x in range(x0, x1 + 1):
            if y + dy < a.shape[0] and a[y + dy, x, 3] and tuple(int(v) for v in a[y + dy, x, :3]) in list(SCARF_V) + [(124, 82, 48)]:
                a[y + dy, x, :3] = tone
    b = a[y + 1:y + 6]                       # what is left of it beside the jaw is the shade behind her hair
    for old in SCARF_V:
        b[(b[:, :, :3] == old).all(axis=2) & (b[:, :, 3] > 0), :3] = (168, 116, 60)
    return topped(a)


def topped(a):
    """No scarf (owner, the same day: "maybe remove the scarf then because it's tough to see"): a plain top under the coat."""
    for old, new in SCARF_V.items():
        a[(a[:, :, :3] == old).all(axis=2) & (a[:, :, 3] > 0), :3] = new
    return Image.fromarray(a)


HAIR_A = ((87, 80, 105), (51, 46, 64), (31, 27, 40))                          # Amina's: lit, plain, dark
TIE, TIE_D = (216, 96, 74), (158, 62, 52)
def _is(a, c, near=14):
    return (a[:, :, 3] > 0) & (np.abs(a[:, :, :3].astype(int) - c).max(axis=2) <= near)


def tied(pic):
    """Amina out of uniform (owner, 2027-01-02: "they make her look like a nurse, which I know is unintentional"; "improve Amina's hairband"). The fob watch goes, and the dark line between her head and her bun becomes a
    coral hair tie. Her colours are changed after this, by REPAINT. The earring is the watch's white too, so only a white that touches the watch's red or grey is the watch."""
    a = np.array(pic.convert('RGBA')); h, w = a.shape[:2]; c = a[:, :, :3].astype(int); on = a[:, :, 3] > 0
    dye = [tuple(int(t[i:i + 2], 16) for i in (0, 2, 4)) for k in ('hair', 'coat', 'legs') for t in CAST['amina'][k]]      # navy and her black hair were near enough for an answer to mix them up: a speck of one in the middle of the other is put right
    cool = on & (c[:, :, 2] > c[:, :, 0]) & (c.max(2) > 14) & (c.min(2) < 120)
    near = np.array([np.abs(c - t).sum(2) for t in dye]).argmin(0); kind = np.where(cool, near // 4, -1)
    for y, x in zip(*np.nonzero(cool & (kind < 2))):
        box = kind[max(y - 2, 0):y + 3, max(x - 2, 0):x + 3]; k = kind[y, x]; mine, other = (box == k).sum(), (box == 1 - k).sum()
        if other > 2 * mine: a[y, x, :3] = dye[1 if k else 6]
    todo = {(y, x) for y, x in zip(*np.nonzero(kind == 0))}; parts = []      # ... and a far sleeve that came back as dark as her hair, all of it: a patch of hair that is nowhere near her head
    while todo:
        new, part = [todo.pop()], []
        while new:
            y, x = new.pop(); part.append((y, x))
            for q in ((y + i, x + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
                if q in todo: todo.discard(q); new.append(q)
        parts.append(part)
    if parts:
        head = max(parts, key=len)
        for part in parts:
            if part is not head and min(y for y, _x in part) > min(y for y, _x in head) + 9:
                for y, x in part: a[y, x, :3] = dye[6 if near[y, x] < 2 else 7]
    c = a[:, :, :3].astype(int)
    cloth = on & (c[:, :, 2] > c[:, :, 0] + 20) & (c[:, :, 2] > c[:, :, 1] + 15) & (c.max(2) > 50)
    pale = on & (c.min(2) > 120) & (c.max(2) - c.min(2) < 42) | on & (c[:, :, 0] > 150) & (c[:, :, 1] < 90)
    was = a.copy()
    for y, x in zip(*np.nonzero(pale)):
        box = (slice(max(y - 2, 0), y + 3), slice(max(x - 2, 0), x + 3)); rest = on[box] & ~pale[box]
        if rest.any() and cloth[box].sum() * 2 > rest.sum():
            tones = [tuple(t) for t in was[box][cloth[box]]]; a[y, x] = max(sorted(set(tones)), key=tones.count)
    lit, dark = _is(a, HAIR_A[0]) | _is(a, HAIR_A[1]), _is(a, HAIR_A[2])
    hair = lit | dark
    if hair.sum() < 30: return Image.fromarray(a)
    top = int(np.nonzero(hair.any(1))[0][0]); black = np.nonzero(on[:top + 14] & (c[:top + 14].max(2) < 12)); hit = []
    if len(black[0]) >= 2:                                                   # her face to be seen: the tie is at the back of it, between the head and the bun
        y, l = int(black[0].max()), int(black[1].min())
        for r in range(y, min(y + 6, h)):
            row = [x for x in range(max(l - 9, 2), l) if dark[r, x] and lit[r, x - 2:x].any() and hair[r, :x].sum() >= 2 and (not hit or abs(x - hit[-1][1]) <= 1)]
            if row: hit.append((r, row[0] if not hit else min(row, key=lambda x: abs(x - hit[-1][1] - 0.5))))
            elif hit: break
    else:                                                                    # from behind: the top of the bun
        mid = np.nonzero(hair)[1].mean()
        for x in range(max(int(mid) - 3, 1), min(int(mid) + 5, w - 1)):
            col = [r for r in range(top + 5, min(top + 12, h - 2)) if dark[r, x] and lit[r + 1, x] and hair[r - 1, x]]
            if col: hit.append((col[0], x))
    if len(hit) >= 2:
        for k, (r, x) in enumerate(hit): a[r, x, :3] = TIE_D if k == len(hit) - 1 else TIE
    return Image.fromarray(a)


def files(pics, S):
    """{path under assets/players: strip as the game cuts it}: his file names, his cells, each picture where his own frame stands."""
    out = {}
    for who, row in pics.items():
        for name, ps in row.items():
            im = Image.new('RGBA', (CP.CELL * len(ps), CP.CELL), (0, 0, 0, 0))
            for i, (pic, shot) in enumerate(zip(ps, S[name])):
                if (who, name) == ('alex', 'idle'):
                    pic = shoulder(pic)
                if who == 'vivianne':
                    pic = jaw(pic)
                if who == 'amina':
                    pic = tied(pic)
                im.paste(CP.back(pic, shot), (i * CP.CELL, 0))
            out['%s/%s' % (FOLDER[who], CP.file_of(name))] = far_hand(repaint(im, who), who, name)
    return out


# ---- what may be wrong with a drawing ---------------------------------------------------------------------------------------------------------------
TALL = {'vivianne': (42, 48), 'amina': (40, 45), 'alex': (45, 50)}       # standing, in rows; Joe is 46


def problems(pics, S):
    """The faults of the drawings themselves, as sentences: each of these is something that was wrong once."""
    import joe_clean as J
    out = []
    his = {tuple(v)[:3] for k, v in J.PAL.items() if v} - {BLACK}
    for who, row in pics.items():
        for name, ps in row.items():
            for i, (pic, shot) in enumerate(zip(ps, S[name])):
                px, at = np.asarray(pic), '%s, %s %d' % (who, name, i)
                on = px[:, :, 3] > 0
                hisown = shot.g != '.'
                if on.sum() < 0.6 * hisown.sum():
                    out.append(at + ': half of the body is missing')
                    continue
                n = len(pieces(on, True))
                if n > 1 and n > len(pieces(hisown, True)):
                    out.append('%s: in %d pieces' % (at, n))
                low, his_low = int(np.nonzero(on.any(axis=1))[0][-1]), int(np.nonzero(hisown.any(axis=1))[0][-1])
                if low > FEET or his_low == FEET and low != FEET:        # (off the floor hair may hang lower than he does, and a shorter pair of legs is up sooner)
                    out.append('%s: its lowest pixel is on row %d, his on %d' % (at, low, his_low))
                cell = np.asarray(CP.back(pic, shot))
                if (cell[:, :, 3] > 0).sum() < on.sum() * 2.6:           # (1.75 x 1.75 = 3.06 pixels of the game's to one of these)
                    out.append(at + ': runs off its cell')
                if (cell[0, :, 3] > 0).any() or (cell[:, 0, 3] > 0).any() or (cell[:, -1, 3] > 0).any():
                    out.append(at + ': touches the edge of its cell')
                if {tuple(int(v) for v in c) for c in px[on][:, :3]} & his:
                    out.append(at + ': has a colour of his in it')
                view = CP.view_of(name, i)
                if view in ('se', 's') and not CP.figure(name, i, shot).look:
                    eyes = len(pieces((px[:, :, :3] == 0).all(axis=2) & on))
                    if eyes != 2:
                        out.append('%s: %d eyes' % (at, eyes))
        if 'idle' in row:
            on = np.asarray(row['idle'][0])[:, :, 3] > 0
            tall = int(on.any(axis=1).sum())
            if not TALL[who][0] <= tall <= TALL[who][1]:
                out.append('%s stands %d rows tall beside a Joe of 46' % (who, tall))
    ks = [k for k in pics if 'idle' in pics[k]]
    for a in range(len(ks)):
        for b in range(a + 1, len(ks)):
            pa, pb = np.asarray(pics[ks[a]]['idle'][0]).astype(int), np.asarray(pics[ks[b]]['idle'][0]).astype(int)
            either = (pa[:, :, 3] > 0) | (pb[:, :, 3] > 0)
            same = either & (np.abs(pa - pb).sum(axis=2) < 30)
            if same.sum() > 0.3 * either.sum():
                out.append('%s and %s are the same person: %d %% alike' % (ks[a], ks[b], 100 * same.sum() / either.sum()))
    return out


def main(argv):
    pics, S = strips()
    made = files(pics, S)
    bad = ['PROBLEM ' + p for p in problems(pics, S)]
    if '--check' in argv:
        for path, im in sorted(made.items()):
            p = os.path.join(OUT, path)
            if not os.path.exists(p):
                bad.append('NOT WRITTEN ' + path)
            elif Image.open(p).size != im.size or (np.asarray(Image.open(p).convert('RGBA')) != np.asarray(im)).any():
                bad.append('STALE ' + path)
        for who, folder in FOLDER.items():
            for name in sorted(os.listdir(os.path.join(OUT, folder))) if os.path.isdir(os.path.join(OUT, folder)) else []:
                if name.endswith('.png') and who not in PIXELLAB and '%s/%s' % (folder, name) not in made:
                    bad.append('NOBODY DRAWS %s/%s' % (folder, name))
    else:
        for path, im in made.items():
            p = os.path.join(OUT, path)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            if not os.path.exists(p) or Image.open(p).size != im.size or (np.asarray(Image.open(p).convert('RGBA')) != np.asarray(im)).any():
                im.save(p)
    for b in bad:
        print(b)
    print('the other three: %d strips, %d frames each%s' % (len(made), sum(len(v) for v in S.values()), ', %d faults' % len(bad) if bad else ''))
    return 1 if bad else 0


def _sheet(argv):
    path, rest = argv[0], argv[1:]
    zoom = int(rest.pop(0)) if rest and rest[0].isdigit() else 3
    pics, S = strips(rest or None)
    names = rest or list(S)
    import joe_clean as J
    pal = {k: tuple(v)[:3] + (255,) for k, v in J.PAL.items() if v}
    n = max(len(S[k]) for k in names)
    out = Image.new('RGBA', (n * W, len(names) * 4 * H), (58, 34, 26, 255))
    for j, name in enumerate(names):
        for i, s in enumerate(S[name]):
            im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
            for y, x in zip(*np.nonzero(s.g != '.')):
                im.putpixel((int(x), int(y)), pal[s.g[y, x]])
            for r, pic in enumerate([im] + [pics[w][name][i] for w in CAST if name in pics[w]]):
                out.alpha_composite(pic, (i * W, (j * 4 + r) * H))
    out.resize((out.width * zoom, out.height * zoom), Image.NEAREST).convert('RGB').save(path)
    print(path, out.size)


if __name__ == '__main__':
    if sys.argv[1:2] == ['--sheet']:
        _sheet(sys.argv[2:])
    else:
        sys.exit(main(sys.argv[1:]))

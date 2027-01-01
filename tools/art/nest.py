"""BREACH-ROOM STORIES + THE DEAD IN ORDINARY FLATS (owner rounds 21b / 21c).

A breached flat reads as ONE event (21b: "logical and immersive… considering the storytelling"),
kept SHORT (21c: "we don't need a corpse to have dragged itself across all three modules"):
  DOOR     (the front door's room): the door came in (splinters), the resident ran — their keys dropped
           by the door, a shoe, a spilt bag — and the dead came in after them (bare bloody prints).
  KILL     (the next room, where they got to): a hand on the wall that slid to the skirting, a pool at
           its foot, one arc of spatter, a drag of a few steps, and the dead where it stopped — two
           laid against the back wall where there's room, else one on the floor; torn cloth, and what came off
           them (a slipper, their glasses, their phone).
  DOORKILL (both in the door's own room): the flight by the door, caught further in.
The third room is left alone. No words in blood, nothing growing out of the ceiling, no scattered gore.
  CORPSE   (an ORDINARY flat, now and then — 21c "sporadically there should be bodies across the
           building"): one of the dead where they fell, a dried stain, flies. No story needed.
           Round 22 ("sometimes… our enemies dead nearby… that neighbour fought and killed one but died
           of their wounds"): about half the time one of THEM lies near — the Servant's own dead body, the
           one the game leaves when you kill it (it was the old bought zombie until round 59, long after
           the things stopped being zombies) — and whatever the resident fought with lies by their hand.
  RISE     (round 22 — "watch some of them get up… like our neighbour in the tutorial"): the same
           story WITHOUT the body: a real zombie lies there instead (room.gd, the riser) and gets up
           as the player comes close. Its spot is recorded in the meta ("riser": [feet x, floor y, s]).

For every room-module variant pixlib.finish_module calls write(), which renders
assets/rooms/<name>_nest_<role>.png for the eight roles (door / kill / doorkill / corpse × l/r; _l =
the front door on the LEFT, so the story runs left → right — for a corpse it's just which way the head
lies) and records where flies gather (over the pool, the dead) in assets/rooms/nest_meta.json.
room.gd picks the roles (breach_nest_roles / WorldState.apartment_corpse_slot). Every mark knows the
module's own layout (bare wall / bare floor / furniture masks from the art), so a trail passes BEHIND
a table and a handprint never lands on a picture; the dead are the residents of tools/art/residents_dead.py
(round 59; they were a bought pack's Death frame, doubled).

THE DEAD ARE THEIR OWN LAYER (owner round 37 — "there's a clipping situation with this corpse position. If it's a little higher then we
can have player walk behind the corpse, as it would cover the player's lower legs"): the character is drawn over all baked art, so a
body baked into the overlay was always UNDER a player stepping up behind it. The lying dead (a person, or the zombie they killed) are
now drawn into assets/rooms/<name>_nest_<role>_dead.png instead — everything else stays in the overlay — and each body sits up to
BODY_RISE px further back than the floor row it was placed on (as far as the rows above it are clear floor: never into furniture), so
it reaches up over the lower legs of a player stood behind it. nest_meta.json records each one's rect + feet row ("dead": [[x0, y0, x1,
y1, feet], …]); room.gd lays them as sprites that draw IN FRONT of the player while the player is further back than the body
(corpse_depth.gd) and under them otherwise. BODY_RISE must equal corpse_depth.gd RISE (breach_test checks).
"""
import json
import math
import os
import random
import sys
import zlib

from PIL import Image

import dropped
import shared_json
from pixlib import MW as W          # the MODULE's width (pixlib.MW: the frame the exports are cropped to)
H, SEAM = 144, 100
STAND_Y0, STAND_Y1 = 102, 118                      # = pixlib.STAND_ROWS (the stand zone of a back-plane spot)
BODY_RISE = 0                    # a lying body sits ON the floor row it was placed on (= scripts/corpse_depth.gd BAKED_RISE). It was 6 (round 37: sat back so it could cover a back-plane player's legs); owner round 48h: "I am standing on top of bodies" — a body 6 px back is BEHIND a player on the lane, who then draws over it. Bodies now draw in front of whoever stands level with them (corpse_depth.gd).
LANE_Y = 129                     # the walking line (world 353 − the module's top 224): the trail's line
LANE_FRONT = 131                 # = pixlib.LANE_FRONT_ROW: a thing whose top is no higher than this lies wholly in front of everybody's feet
OBJECT_BASE_MAX = 122                # dropped OBJECTS (a shoe, a bag, a weapon) sit at or behind this row — never on the walking line (owner round 45b:
                                    # "player standing on the… things that are flat on the floor"; the player draws over every baked pixel). Small flat marks (keys, a bone, a rag) may lie anywhere
ROLES = ('door_l', 'kill_l', 'doorkill_l', 'corpse_l', 'rise_l', 'door_r', 'kill_r', 'doorkill_r', 'corpse_r', 'rise_r')

BLOOD = (112, 12, 14, 255)
BLOOD_DK = (70, 8, 8, 255)
BLOOD_DRY = (100, 22, 18, 255)
BLOOD_OLD = (72, 20, 16, 255)
RAGS = [(70, 78, 96, 255), (96, 84, 66, 255), (80, 64, 70, 255), (110, 106, 96, 255), (58, 70, 60, 255)]
SPLINTER = [(112, 84, 56, 255), (86, 62, 40, 255), (150, 118, 80, 255)]
WASH = {'door': (14, 6, 5, 16), 'kill': (12, 5, 4, 40), 'doorkill': (12, 5, 4, 32), 'corpse': (0, 0, 0, 0), 'rise': (0, 0, 0, 0)}


class Layer:
    def __init__(self):
        self.img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        self.px = self.img.load()
        self.rects = []                 # [x0, y0, x1, y1, the row it lies on] of each body and each dropped thing drawn

    def put(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < W and 0 <= y < H:
            self.px[x, y] = c

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                if ((x - cx) / max(rx, 0.5)) ** 2 + ((y - cy) / max(ry, 0.5)) ** 2 <= 1.0:
                    self.put(x, y, c)


def _masks(full, bare_floor, flat_pieces=None, keep_clear=()):
    fp, bp = full.load(), bare_floor.load()
    bare = [[fp[x, y] == bp[x, y] for y in range(H)] for x in range(W)]
    # FLAT = bare floor, or art lying flat ON the floor (a rug): a run of non-bare pixels down a column
    # that starts well below the seam, stays short and doesn't join anything standing up — so a drag
    # trail crosses a rug but passes behind a sofa, a table leg or a bath
    flat = [col[:] for col in bare]
    clear = [col[:] for col in bare]
    for x in range(W):
        y = SEAM
        while y < H:
            if bare[x][y]:
                y += 1
                continue
            y0 = y
            while y < H and not bare[x][y]:
                y += 1
            if y0 >= SEAM + 6 and y - y0 <= 24 and bare[x][y0 - 1]:
                for yy in range(y0, y):
                    flat[x][yy] = True
                    if y - y0 <= 5:                 # a shadow / a rug's edge — not a thing lying there
                        clear[x][yy] = True
    # rugs etc. registered by the art (pixlib.flat_piece): flat wherever they still show in the finished
    # art — a sofa drawn on the rug covers those pixels, so it stays upright
    # CLEAR = bare floor, a registered rug, or a short run (a shadow) — where the dead and dropped things
    # may go (round 22: a guitar lying on the floor is a longer run too, and a body was laid over it)
    for (x, y), col in (flat_pieces or {}).items():
        if y >= SEAM and fp[x, y] == col:
            flat[x][y] = True
            clear[x][y] = True
    # the step-up spots' stand zones (pixlib.stand_bands): the character is drawn over all baked art, so nothing may lie there — no body, no
    # dropped bag or weapon, no mark (owner round 36k: "we cannot have any clipping through or over items")
    for (lo, hi) in keep_clear:
        for x in range(lo, hi + 1):
            for y in range(STAND_Y0, STAND_Y1 + 1):
                flat[x][y] = False
                clear[x][y] = False
    return bare, flat, clear


# ---------------------------------------------------------------------------------------- the marks

def _handprint(L, x, y, s, rng, col=BLOOD):
    # a palm with four fingers up and a thumb out to the side `s` points away from
    for (dx, dy) in ((0, 3), (1, 3), (2, 3), (3, 3), (0, 4), (1, 4), (2, 4), (3, 4), (1, 5), (2, 5),
                     (0, 0), (0, 1), (1, -1), (1, 0), (2, -1), (2, 0), (3, 0), (3, 1), (0, 2), (3, 2)):
        if rng.random() < 0.88:
            L.put(x + dx, y + dy, col)
    L.put(x + (4 if s > 0 else -1), y + 2, col)
    L.put(x + (5 if s > 0 else -2), y + 1, col)


def _slide_down(L, rng, x, y0, y1):
    # the hand that slid down the wall to the skirting: palm-wide at the top, breaking into finger
    # lines, thinning as the blood ran out
    n = max(1, y1 - y0)
    for d in range(n):
        f = d / n
        for w in range(5):
            if f < 0.5:
                ok = rng.random() < 0.92 - f * 0.6
                col = BLOOD_DRY if w in (0, 4) else BLOOD_DK
            else:
                ok = w != 2 and rng.random() < 1.05 - f
                col = BLOOD_DRY
            if ok:
                L.put(x + w + int(0.12 * d * math.sin(d * 0.2)), y0 + d, col)


def _spatter(L, rng, ox, oy, s):
    # ONE arc of it, low on the wall, thrown the way the struggle went — a few runs off the bigger drops
    ang0 = -math.pi / 2 - s * rng.uniform(0.3, 0.9)
    for k in range(rng.randint(16, 26)):
        t = rng.random() ** 0.8
        a = ang0 + rng.gauss(0, 0.35)
        r = 4 + 22 * t
        x, y = ox + math.cos(a) * r, oy + math.sin(a) * r * 0.7
        size = 2 if t < 0.25 else 1
        for dx in range(size):
            for dy in range(size):
                L.put(x + dx, y + dy, BLOOD_DK)
        if size == 2 and rng.random() < 0.4:
            for d in range(rng.randint(2, 7)):
                L.put(x, y + 2 + d, BLOOD_DRY)


def _pool(L, rng, cx, cy, big=1.0):
    # a pool that has dried at its rim — flattened by the floor's perspective, glossy only at the heart
    blobs = [(cx + rng.randint(-5, 5), cy + rng.randint(-1, 1), rng.uniform(4, 9) * big) for _ in range(rng.randint(2, 3))]
    for (bx, by, r) in blobs:
        L.ellipse(bx, by, r, r * 0.32, BLOOD_OLD)
    for (bx, by, r) in blobs:
        L.ellipse(bx, by, r * 0.72, r * 0.22, BLOOD_DK)
    bx, by, r = blobs[0]
    for x in range(int(bx - r * 0.35), int(bx + r * 0.05)):
        L.put(x, by - 1, BLOOD)


def _trail(L, rng, pts):
    # the drag: a smear one body wide, laid down in STREAKS along the way it went (each row stays on or
    # off for a stretch, so it reads as dragged, not dotted), heavier at the heart, thinning at the rims
    rows = list(range(-3, 4))
    on = {w: True for w in rows}
    for i, (x, y) in enumerate(pts):
        for w in rows:
            edge = abs(w) == 3
            p_off = 0.10 if edge else (0.04 if abs(w) == 2 else 0.015)
            p_on = 0.10 if edge else 0.30
            on[w] = (rng.random() > p_off) if on[w] else (rng.random() < p_on)
            if on[w] and not (edge and i % 3 == 0):
                col = BLOOD_OLD if abs(w) >= 2 else (BLOOD_DRY if w else BLOOD_DK)
                L.put(x, y + w, col)
        if i % 11 == 0 and rng.random() < 0.3:                          # a darker clot where it stalled
            L.put(x, y, BLOOD_DK); L.put(x, y - 1, BLOOD_DK)


def _path(rng, x0, y0, x1, y1):
    # a gently wandering line from (x0,y0) to (x1,y1), one point per column
    step = 1 if x1 >= x0 else -1
    n = abs(x1 - x0)
    ph, amp = rng.uniform(0, 6.3), rng.uniform(0.8, 2.2)
    out = []
    for i in range(n + 1):
        t = i / max(1, n)
        y = y0 + (y1 - y0) * (t * t * (3 - 2 * t)) + amp * math.sin(ph + i * 0.045) * math.sin(math.pi * t)
        out.append((x0 + i * step, int(round(y))))
    return out


def _claw_hand(L, rng, x, y, s):
    # a hand pressed flat to the floor while being dragged, its nails scoring streaks back the way
    # they'd come (s = the way the trail runs)
    _handprint(L, x, y - 2, -s, rng, BLOOD_DK)
    for f in range(4):
        for d in range(rng.randint(5, 10)):
            L.put(x + f - s * (2 + d), y - 2 + f // 2, BLOOD_DRY if d > 2 else BLOOD_DK)


def _footprint(L, rng, x, y, s, fade):
    # a bare, smudged foot — heel, sole, toes pointing the way it walked
    if rng.random() < fade * 0.5:
        return
    for (dx, dy) in ((0, 0), (1, 0), (2, 0), (3, 1), (4, 1), (5, 0)):
        if rng.random() < 0.85 - fade * 0.5:
            L.put(x + s * dx, y + dy, BLOOD_DRY)
    for t in range(3):
        L.put(x + s * (6 + t % 2), y - 1 + t, BLOOD_OLD)


_PLACED = []        # (kind, x, the row it lies on, its top row) of every dropped thing this render — the objects are checked against OBJECT_BASE_MAX / LANE_FRONT


_ROOM = None             # render()'s room, for laying things in it: {'bare', 'flat': the masks, 'foot': where what stands at a pixel meets the floor, 'bands': the step-up spots' columns}. None = open floor (a corridor's)
_LAID = []               # (kind, picture, column, row) of every dropped thing where it was laid: render() looks for all of it in the finished picture
_TAKEN = []              # the boxes of what already lies there: the dead, then each dropped thing as it finds its place
_WAITING = []            # the dropped things of a room, in the order their dice were thrown: they find their places once the dead lie where they lie (_settle)
_NUDGES = sorted(((dx, dy) for dx in range(-60, 61) for dy in range(-14, 33)), key=lambda d: (abs(d[0]) + 2 * abs(d[1]), d))
FIRST = ('bag', 'weapon', 'shoe', 'keys', 'glasses', 'phone', 'slipper', 'rag')      # who chooses first: the big things
MOST = {'glasses': 1, 'phone': 1, 'rag': 1}                                           # nobody loses two pairs of glasses
_WHO = []                # which of the residents lie in this scene (residents_dead.LOOKS)


def _behind(x, y, base):
    """Is what is drawn at that pixel BEHIND a thing lying on row `base` (it meets the floor further back)?"""
    return y <= base - 3 and _ROOM['foot'][x][y] <= base - 3


def _seen(pic, x, y, s):
    """Would every pixel of a dropped thing be seen there? Not one off the picture, under what stands nearer, across another dropped thing, or in a step-up spot (the character is drawn over all of this: they would stand in it)."""
    im, start, foot = pic
    ox, oy = x - start if s > 0 else x - (im.width - 1 - start), y - foot
    if any(ox <= b[2] and ox + im.width - 1 >= b[0] and oy <= b[3] and oy + im.height - 1 >= b[1] for b in _TAKEN):
        return False
    ip = im.load()
    for yy in range(im.height):
        for xx in range(im.width):
            if ip[xx, yy][3] < 255:
                continue
            tx, ty = ox + xx, oy + yy
            if not (2 <= tx < W - 2 and SEAM - 16 <= ty < H - 1):
                return False
            if STAND_Y0 <= ty <= STAND_Y1 and any(lo <= tx <= hi for (lo, hi) in _ROOM['bands']):
                return False
            if not ((_ROOM['bare'] if ty < SEAM else _ROOM['flat'])[tx][ty] or _behind(tx, ty, y)):
                return False
    return True


def _drop(kind, L, pics, x, y, s, lowest=None):
    """A dropped thing for (x, y): `pics` = its pictures, the one we would rather have first (or a function that says which, once we know who lies here). `lowest` = an object, which may lie no further forward than that row or else wholly in front of the walking line. In a room it waits
    for the dead (_settle); on a corridor's open floor it is laid at once."""
    if _ROOM is None:
        _lay(L, pics[0], x, y, s)
    else:
        _WAITING.append((FIRST.index(kind), len(_WAITING), kind, L, pics, x, y, s, lowest))


def _settle(lying):
    """Lay everything that was dropped as near to where it fell as ALL of it is seen, or not at all: half a handbag is worse than none (round 59: they were cut off wherever a step-up spot or a desk began). `lying` = the
    boxes of the dead, and of the one that will get up: they are drawn over all of this."""
    _TAKEN.extend(lying)
    for (_, _, kind, L, pics, x, y, s, lowest) in sorted(_WAITING, key=lambda w: w[:2]):
        if sum(1 for t in _PLACED if t[0] == kind) >= MOST.get(kind, 9):
            continue
        for pic in (pics() if callable(pics) else pics):
            tall = pic[2]
            spot = next(((x + dx, y + dy) for (dx, dy) in _NUDGES if SEAM + 5 <= y + dy <= H - 3
                         and (lowest is None or y + dy <= lowest or y + dy - tall >= LANE_FRONT) and _seen(pic, x + dx, y + dy, s)), None)
            if spot is not None:
                _LAID.append((kind, pic[0]) + _lay(L, pic, spot[0], spot[1], s))
                _PLACED.append((kind, spot[0], spot[1], spot[1] - tall))
                break


def _lay(L, pic, x, y, s):
    """A dropped thing (tools/art/dropped.py) with the end it starts from at column x, lying on row y toward s; its shadow falls on what is already there."""
    im, start, foot = pic
    ox, oy = x - start if s > 0 else x - (im.width - 1 - start), y - foot
    L.rects.append([ox, oy, ox + im.width - 1, oy + im.height - 1, y])
    _TAKEN.append(L.rects[-1])
    ip = im.load()
    for yy in range(im.height):
        for xx in range(im.width):
            tx, ty = ox + xx, oy + yy
            if ip[xx, yy][3] and 0 <= tx < W and 0 <= ty < H:
                L.px[tx, ty] = _over(L.px[tx, ty], ip[xx, yy])
    return ox, oy


def _over(under, top):
    """One pixel laid over another, either of them see-through."""
    a, b = top[3] / 255.0, under[3] / 255.0
    out = a + b * (1.0 - a)
    if out <= 0.0:
        return (0, 0, 0, 0)
    return tuple(int(round((top[k] * a + under[k] * b * (1.0 - a)) / out)) for k in range(3)) + (int(round(out * 255)),)


def _shoe(L, rng, x, y, s):
    k = rng.choice((0, 1, 2, 3))
    _drop('shoe', L, lambda: _off_their_feet('shoe', k, s), x, y, s, OBJECT_BASE_MAX)


def _off_their_feet(kind, k, s):
    """What came off somebody's feet, [] for nothing. Where one of the residents lies dead it is THEIRS: the other of the slippers or the shoes they have on, the pair of slippers for one in socks or barefoot (unless
    they had shoes on); nobody with boots on has lost a slipper. Where nobody lies, whoever ran out of here lost a shoe."""
    import residents_dead
    slipper = lambda col: [dropped.dropped(lambda c, x, base: dropped.slipper(c, x, base, col), s)]
    lost = [t[0] for t in _PLACED if t[0] in ('shoe', 'slipper')]
    if not _WHO:
        return [dropped.shoe(k, s)] if kind == 'shoe' else []
    (on, tone) = residents_dead.LOOKS[_WHO[0]]['feet']
    if on == 'slipper':
        return [] if lost else slipper(tone['m'])
    if on in dropped.WORN:
        return [] if lost or kind == 'slipper' else [dropped.shoe(dropped.WORN[on](tone['m']), s)]
    if kind == 'shoe':
        return [] if lost else [dropped.shoe(k, s)]
    return [] if 'shoe' in lost or len(lost) > 1 else slipper(dropped.SLIPPERS[_WHO[0] % 4])


def _bag(L, rng, x, y, s):
    # a handbag on its back, and what rolled out of it
    k = rng.choice((0, 1, 2))
    jog = [rng.randint(0, 1) for _ in range(4)]
    _drop('bag', L, [dropped.spilt_bag(k, jog, s), dropped.dropped(lambda c, x_, base: dropped.handbag(c, x_, base, dropped.LEATHERS[k]), s)], x, y, s, OBJECT_BASE_MAX)


def _splinters(L, rng, e, s, bare):
    # the door came in: pieces of it and plaster dust fanned across the floor just inside
    for k in range(rng.randint(14, 22)):
        x = e + s * int(abs(rng.gauss(0, 14)) + 4)
        y = rng.randint(106, 140)
        if not (0 <= x < W) or not bare[x][y]:
            continue
        c = rng.choice(SPLINTER) if rng.random() < 0.7 else (200, 190, 170, 255)
        for i in range(rng.choice((1, 2, 2, 3, 4))):
            L.put(x + s * i, y - (i // 2 if rng.random() < 0.3 else 0), c)


def _rag(L, rng, x, y):
    col = rng.choice(RAGS)
    w, h = rng.randint(4, 8), rng.randint(2, 3)
    roll = [rng.random() for _ in range(w * h) if rng.random() < 0.85]              # (the dice a scene has always thrown for it: what comes after stays where it was)
    _drop('rag', L, [dropped.dropped(lambda c, x_, base: dropped.rag(c, x_, base, 0 if w < 6 else 1 if w < 8 else 2, col, (roll + [0.5] * 5)[:5]))], x, y + h - 1, 1)


def _lost(L, rng, x, y):
    # what came off them: a slipper, their glasses, their phone (it was a bone or two until round 59: hours after it began, beside somebody who is all there)
    k = rng.randint(4, 7) - 4
    turn = rng.choice((-1, 0, 0, 1))
    _drop(('phone', 'glasses', 'slipper', 'slipper')[k], L, (lambda: _off_their_feet('slipper', k, turn or 1)) if k > 1 else [dropped.dropped((dropped.phone, dropped.spectacles)[k], turn or 1)], x, y + 1, turn or 1)


def _shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


_FLAT = None                     # render()'s FLAT mask — what a body's rise is checked against


def _rise(x0, x1, y_top):
    """How far back (up) a body whose top row is y_top may sit: up to BODY_RISE, but only while every row it moves into is clear floor
    across its width (a body never rises into a table leg or a wall)."""
    flat = _FLAT
    if flat is None:
        return 0
    lo, hi = int(min(x0, x1)), int(max(x0, x1))
    r = BODY_RISE
    while r > 0:
        if all(0 <= x < W and 0 <= y < H and flat[x][y] for x in range(lo, hi + 1, 2) for y in range(int(y_top) - r, int(y_top))):
            return r
        r -= 1
    return 0


def _dead_sprite(rng, who=0):
    # one of the residents (tools/art/residents_dead.py: eight of them, in what they had on at home), lying with the head to the right. It was the last frame of a bought pack's Death strip, 33 px long and
    # doubled: stripes of colour. (The one draw it took from the scene's dice is still taken, so every scene is laid out as it was.) `who` = the how-manieth of them in this scene: never the same person twice.
    import residents_dead
    rng.randint(1, 6)
    _WHO.append((zlib.crc32(repr(rng.getstate()[1][:3]).encode()) + who) % len(residents_dead.LOOKS))
    return residents_dead.person(_WHO[-1])


def _body(L, rng, x, y, s, bitten=True, who=0):
    # one of the dead, on their back at the player's scale (a real person sprite, not a smudge): feet at
    # x, head toward s, its underside on floor row y. Greyed a little (the colour's gone out of them) and
    # stained through at the neck and chest where they were bitten — dried dark, not painted red.
    spr = _dead_sprite(rng, who)
    if s < 0:
        spr = spr.transpose(Image.FLIP_LEFT_RIGHT)
    w, h = spr.size
    x0 = x if s > 0 else x - w + 1
    y0 = y - h + 1
    r = _rise(x0, x0 + w - 1, y0)                                              # sits back from the floor row it was placed on
    y, y0 = y - r, y0 - r
    L.rects.append([int(x0), int(y0), int(x0 + w - 1), int(y + 1), int(y)])
    sp = spr.load()
    bite = rng.uniform(0.66, 0.76) - 0.05                                      # the neck / shoulder (never up over the face: there is one to see now)
    for yy in range(h):
        for xx in range(w):
            c = sp[xx, yy]
            if c[3] < 128:
                continue
            g = (c[0] + c[1] + c[2]) // 3
            c = tuple(int((v * 0.7 + g * 0.3) * 0.82) for v in c[:3]) + (255,)
            t = ((xx // 2 * 2) / w) if s > 0 else (1 - (xx // 2 * 2) / w)       # 0 at the feet, 1 at the head
            if bitten and sum(c[:3]) > 90:                                     # soaked through (not the outline)
                low = yy / float(h)                                            # it ran down: wider at the floor than at the top, its edge never straight
                d = ((t - bite + 0.012 * math.sin(yy * 1.9)) / (0.055 + 0.05 * low)) ** 2 + ((low - 0.62) / 0.75) ** 2
                if d < 1.0:                                                    # (into the cloth, its folds still there: it was a flat square of red)
                    k = 0.34 + 0.66 * min(1.0, g / 150.0)
                    c = tuple(int((v * 0.82 + o * 0.18) * k) for v, o in zip((BLOOD_DK if d < 0.35 else BLOOD_OLD)[:3], c[:3])) + (255,)
            L.put(x0 + xx, y0 + yy, c)
    for xx in range(w):                                                        # its shadow on the floor
        if sp[xx, h - 1][3] >= 128 and rng.random() < 0.9:
            L.put(x0 + xx, y + 1, (26, 18, 14, 255))
    return (x0 + w // 2, y - h // 2)                                         # its middle: the search spot


def _stain(L, rng, x0, x1, y, depth=3):
    # the floor under the dead, soaked black at the heart and dried brown at the rim
    for x in range(min(x0, x1), max(x0, x1) + 1):
        for j in range(depth + 1):
            if rng.random() < 0.9 - 0.18 * j:
                L.put(x, y + j, BLOOD_OLD if j else BLOOD_DK)


def _heap(L, D, rng, cx, y, s):
    # the dead pulled together where they fed: one laid out along the wall, the next dragged in and
    # dropped in front of it, head to feet
    _stain(L, rng, cx - 40, cx + 40, y, 3)
    return [_body(D, rng, cx - s * 52, y - 3, s), _body(D, rng, cx + s * 52, y + 4, -s, who=1)]


MONSTERS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'monsters')
_SERVANT = []
ZB_W, ZB_H = 132, 10             # a dead Servant's footprint: its toes to the claws of the arm flung past its neck, and the floor rows it lies across. The picture stands taller than that (33): what is behind it is hidden by it


def _servant_dead():
    # the Servant's dead body, exactly as it lies in the game (tools/art/creatures_moved.py: on its front since round 89), its head end to the RIGHT. This one has been dead since the morning: what ran out of it has gone dark
    if not _SERVANT:
        f = Image.open(os.path.join(MONSTERS, 'standard', 'Dead_Dead.png')).convert('RGBA')
        f = f.crop(f.getbbox())
        a = f.load()
        for y in range(f.height):
            for x in range(f.width):
                p = a[x, y]
                if p[3] and p[0] > 84 and p[1] < 0.5 * p[0] and p[2] < 0.62 * p[0]:
                    a[x, y] = tuple(int(v * 0.34 + b * 0.66) for v, b in zip(p[:3], BLOOD_DK[:3])) + (255,)
        _SERVANT.append(f)
    return _SERVANT[0]


def _paste(L, spr, x0, y1, dim=1.0, under=False):
    # an RGBA sprite, its bottom-left on (x0, y1); under = behind what is drawn there already
    sp = spr.load()
    for yy in range(spr.height):
        for xx in range(spr.width):
            c = sp[xx, yy]
            x, y = x0 + xx, y1 - spr.height + 1 + yy
            if c[3] >= 128 and not (under and 0 <= x < W and 0 <= y < H and L.px[x, y][3]):
                L.put(x, y, _shade(c, dim))


BEHIND, BEFORE = 8, 16           # how much further back / nearer one of THEM lies when it lies across from the resident who killed it (floor rows; nearer = enough that the resident still shows over it)


def _zombie_dead(L, D, rng, x, y, s, under=False):
    # one of THEM, dead, in the blood that ran out of it. (x, y) = its feet end on the floor row y, the rest of it toward s. under = it lies behind the resident.
    spr = _servant_dead()
    if s < 0:
        spr = spr.transpose(Image.FLIP_LEFT_RIGHT)
    x0 = x if s > 0 else x - spr.width + 1
    r = _rise(x0, x0 + spr.width - 1, y - spr.height + 1)
    D.rects.append([int(x0), int(y - spr.height + 1 - r), int(x0 + spr.width - 1), int(y + 1 - r), int(y - r)])
    _paste(D, spr, x0, y - r, 0.86 if under else 0.92, under)
    return (x0 + spr.width // 2, y - 6 - r)


WEAPONS = tuple(dropped.WEAPONS)


def _weapon(L, rng, x, y, s, kind):
    # what the resident fought with, dropped by their hand, bloodied at the business end
    _drop('weapon', L, [dropped.weapon(kind, s)], x, y, s, OBJECT_BASE_MAX)


def _fought_back(floor, obj, dead, rng, flat, fx, fy, s, taken):
    # the one they killed, lying near them (None if there's no room). taken = rects already used: it lies clear of them, or across them - BEHIND rows further back, or BEFORE rows nearer, counted
    # from where they really ended up lying (a room's floor is 36 rows deep and the Servant is twice as long as they are: end to end there is hardly ever the room)
    cands = []
    lies = dead.rects[-1][4] if dead.rects else fy                    # the row the resident really lies on (`_rise`)
    sw, sh = _servant_dead().size
    for y in range(max(SEAM + 14, fy - 20), min(H - 3, fy + 28) + 1, 2):
        for zx in range(6, W - 6, 3):
            zs = rng.choice((1, -1))
            x0, x1 = (zx, zx + ZB_W) if zs > 0 else (zx - ZB_W, zx)
            sx = zx if zs > 0 else zx - sw + 1                            # (the whole picture stays in the room, the flung arm with it)
            if x0 < 2 or x1 > W - 3 or sx < 1 or sx + sw > W - 1 or not _fits(flat, x0, x1, y - ZB_H, y + 3):
                continue
            across = any(not (x1 < a0 - 4 or x0 > a1 + 4 or y - ZB_H > b1 or y + 3 < b0) for (a0, b0, a1, b1) in taken)
            if across:
                at = y - _rise(sx, sx + sw - 1, y - sh + 1)
                if lies - BEHIND < at < lies + BEFORE:
                    continue
                across = at < lies
            elif y > fy + 12:
                continue
            d = abs((x0 + x1) / 2 - (fx + s * BODY_W / 2))
            if d < 170:
                cands.append((d, zx, y, zs, across))
    if not cands:
        return None
    cands.sort()
    _, zx, y, zs, across = rng.choice(cands[:max(1, len(cands) // 3)])      # near them, not always the nearest
    return _zombie_dead(obj, dead, rng, zx, y, zs, across)


# ------------------------------------------------------------------------------------------ helpers

def _bare_run(bare, x0, x1, ys):
    return all(0 <= x < W and 0 <= y < H and bare[x][y] for x in range(min(x0, x1), max(x0, x1) + 1, 2) for y in ys)


def _pick_wall_x(bare, rng, lo, hi, y0, y1, width=6):
    # an x in [lo, hi] where a hand-width of wall is bare from y0 to y1
    cands = [x for x in range(max(1, lo), min(W - width - 1, hi) + 1)
             if all(bare[x + w][y] for w in range(0, width, 2) for y in range(y0, y1 + 1, 3))]
    return rng.choice(cands) if cands else None


def _pick_floor(bare, rng, xs, ys, half=8):
    cands = [(x, y) for x in xs for y in ys if _bare_run(bare, x - half, x + half, (y - 1, y, y + 1))]
    return rng.choice(cands) if cands else None


# ------------------------------------------------------------------------------------------- render

def _flight(wall, floor, obj, rng, bare, flat, e, s):
    # the front door's room: the door came in (splinters), the resident ran (keys dropped by the door,
    # a shoe, a spilt bag) and the dead came in after them — bare bloody prints heading into the flat
    _drop('keys', floor, [dropped.dropped(dropped.keys, s)], e + s * rng.randint(8, 16), rng.randint(124, 136), s)
    spot = _pick_floor(flat, rng, list(range(min(e + s * 40, e + s * 90), max(e + s * 40, e + s * 90), 4)),
                       range(110, OBJECT_BASE_MAX + 1, 3), 5)
    if spot:
        _shoe(obj, rng, spot[0], spot[1], -s)
    spot = _pick_floor(flat, rng, list(range(min(e + s * 16, e + s * 70), max(e + s * 16, e + s * 70), 4)),
                       range(110, OBJECT_BASE_MAX + 1, 2), 22)
    if spot:
        _bag(obj, rng, spot[0], spot[1], s)
    _splinters(floor, rng, e, s, flat)
    y0 = LANE_Y + rng.choice((-4, 3))
    for k in range(rng.randint(5, 7)):
        _footprint(floor, rng, e + s * (14 + k * 15), y0 + (4 if k % 2 else -4), s, k / 7)


BODY_W, BODY_H = 74, 21          # the widest dead sprite (72x20) + a pixel: its whole footprint must be clear
RISER_W, RISER_H = 116, 12       # a real zombie lying there (enemy_zombie_standard.gd riser): toes to neck; its floor footprint
FOUGHT_BACK = 0.82               # the roll for the resident having taken one of them with them: "about half the time" (owner round 22), and in a third of the rooms there is no place for the 132 px of it


def _fits(flat, x0, x1, y0, y1):
    # every pixel of the rect is floor (or a rug): nothing standing there for a body to clip into
    return all(0 <= x < W and 0 <= y < H and flat[x][y]
               for x in range(int(min(x0, x1)), int(max(x0, x1)) + 1, 2) for y in range(int(y0), int(y1) + 1, 2))


def _one_spot(flat, rng, lo, hi, s, ys=range(112, 135, 2), width=BODY_W, height=BODY_H):   # behind the lane (129) first
    # (feet x, floor y) for ONE body lying toward s, fully clear of furniture, or None
    cands = []
    for y in ys:
        for fx in range(max(4, lo), min(W - 4, hi) + 1, 3):
            hx = fx + s * width
            if 2 <= hx <= W - 3 and _fits(flat, fx, hx, y - height, y + 2):
                cands.append((fx, y))
    return rng.choice(cands) if cands else None


def _first(fn, masks):
    # the first spot found on CLEAR floor, else on FLAT (a rug nobody registered) — so the dead lie back
    # from the walking line as before, but on bare floor wherever there's room for them
    for m in masks:
        r = fn(m)
        if r is not None:
            return r
    return None


def _heap_spot(flat, rng, lo, hi):
    # the centre of TWO laid side by side (head to feet), as far back as there's room
    cands = [(cx, y) for y in range(SEAM + 20, 126, 2) for cx in range(max(56, lo), min(W - 56, hi) + 1, 3)
             if _fits(flat, cx - 54, cx + 54, y - BODY_H - 3, y + 7)]
    if not cands:
        return None
    back = min(y for (_, y) in cands)
    near = [c for c in cands if c[1] <= back + 6]
    return rng.choice(near)


def _bleed(wall, floor, rng, bare, flat, fx, fy, s, how):
    # what the blood says about how they died, ending at their feet (fx, fy) — returns fly spots.
    #   crawl    — bitten further back and crawled here: a pool where it happened, a trail on to
    #              where they gave out, bloody hands clawing along it
    #   pool     — they didn't get up: lying in it
    #   struggle — pinned at the wall: a hand slid down it, spatter, then a few steps before they fell
    flies = []
    if how == 'crawl':
        sx = max(8, min(W - 8, fx - s * rng.randint(60, 120)))
        sy = max(SEAM + 8, min(H - 5, fy + rng.randint(-8, 6)))
        _pool(floor, rng, sx, sy, 0.9)
        pts = _path(rng, sx + s * 4, sy + 1, fx, fy - 2)
        _trail(floor, rng, pts)
        for k in range(rng.randint(2, 3)):
            i = rng.randint(len(pts) // 5, max(len(pts) // 5 + 1, len(pts) - 8))
            _claw_hand(floor, rng, pts[i][0], pts[i][1] + rng.choice((-4, 4)), s)
        flies.append((sx, sy - 4))
    elif how == 'struggle':
        wx = _pick_wall_x(bare, rng, *sorted((fx - s * 70, fx - s * 10)), 60, 98)
        if wx is not None:
            hy_ = rng.randint(58, 68)
            _handprint(wall, wx, hy_, s, rng)
            _slide_down(wall, rng, wx, hy_ + 6, SEAM - 1)
            _spatter(wall, rng, wx + 2, rng.randint(72, 86), -s)
            px, py = wx + 2, SEAM + rng.randint(5, 8)
            _pool(floor, rng, px, py, 0.8)
            _trail(floor, rng, _path(rng, px, py + 2, fx, fy - 2))
        else:
            how = 'pool'
    if how == 'pool':
        _pool(floor, rng, fx + s * rng.randint(34, 52), fy + 1, 1.8)          # spread out from under them
    return flies


def _scattered(d, hx, s):
    """Where something that came off them lies, for a die of -44..40: clear of the body, two in three of them back along the way they were dragged (s = the way they were going), the others past the head."""
    return hx - s * (BODY_W // 2 + 6 + 2 * (d + 44)) if d < 12 else hx + s * (BODY_W // 2 + 4 + (d - 12))


def _kill(wall, floor, obj, dead, rng, bare, masks, s, lo, hi):
    # where they were caught: a hand on the wall that slid to the skirting, a pool at its foot, one
    # arc of spatter — then a SHORT drag (a few steps) to where they lie. Returns (flies, bodies).
    spot = _first(lambda m: _heap_spot(m, rng, lo, hi), masks)
    bodies = []
    if spot is not None:
        hx, hy = spot
        bodies = _heap(obj, dead, rng, hx, hy, s)
        body_back = hx - s * 52
    else:
        spot = (_first(lambda m: _one_spot(m, rng, lo, hi, s), masks)
                or _first(lambda m: _one_spot(m, rng, 4, W - 4, s, range(104, 142, 2)), masks))
        if spot is None:
            return [], []
        fx, hy = spot
        hx = fx + s * BODY_W // 2
        _stain(obj, rng, hx - 26, hx + 26, hy, 2)
        bodies = [_body(dead, rng, fx, hy, s)]
        body_back = fx
    # the attack: a few steps back from the body, toward the way they came
    ax = int(body_back - s * rng.randint(30, 60))
    ax = max(12, min(W - 12, ax))
    wx = _pick_wall_x(bare, rng, ax - 14, ax + 10, 60, 98)
    if wx is not None:
        hy_ = rng.randint(58, 68)
        _handprint(wall, wx, hy_, s, rng)
        _slide_down(wall, rng, wx, hy_ + 6, SEAM - 1)
        _spatter(wall, rng, wx + 2, rng.randint(74, 86), -s)
        px, py = wx + 2, SEAM + rng.randint(6, 9)
    else:
        px, py = ax, LANE_Y - rng.randint(0, 6)
    _pool(floor, rng, px, py, 1.1)
    _trail(floor, rng, _path(rng, px + s * 5, py + 2, int(body_back), hy + 1))
    if rng.random() < 0.6:                                         # clawed at the floor as they went
        mx = (px + body_back) // 2
        _claw_hand(floor, rng, int(mx), (py + hy) // 2 + rng.choice((-4, 4)), s)
    for k in range(rng.randint(1, 3)):
        _lost(floor, rng, _scattered(rng.randint(-40, 36), hx, s), hy + rng.randint(3, 10))
    for k in range(rng.randint(1, 2)):
        _rag(floor, rng, _scattered(rng.randint(-44, 40), hx, s), hy + rng.randint(3, 12))
    return [(hx, hy - 9), (px, py - 4)], bodies


def render(name, full, bare_floor, seed, role, flat_pieces=None, keep_clear=()):
    part, side = role.split('_')
    s = 1 if side == 'l' else -1                 # the way the story runs across the flat
    e = 0 if s > 0 else W - 1                     # the edge it comes in from (the front door, in ENTRY)
    far = W - 1 if s > 0 else 0
    rng = random.Random(zlib.crc32(('nest:%s:%s:%d' % (name, role, seed)).encode()))
    _PLACED.clear()
    for l in (_TAKEN, _WAITING, _LAID, _WHO):
        l.clear()
    bare, flat, clear = _masks(full, bare_floor, flat_pieces, keep_clear)
    foot = [[H] * H for _ in range(W)]                                # where the thing standing at a pixel meets the floor
    for x in range(W):
        f = H
        for y in range(H - 1, -1, -1):
            if (bare[x][y] if y < SEAM else flat[x][y]):
                f = y
            foot[x][y] = f
    global _FLAT, _ROOM
    _FLAT = flat
    _ROOM = {'bare': bare, 'flat': flat, 'foot': foot, 'bands': [tuple(b) for b in keep_clear]}
    masks = (clear, flat)
    wall, floor, obj, dead = Layer(), Layer(), Layer(), Layer()
    flies, bodies, riser, zombies = [], [], None, []
    if part in ('door', 'doorkill'):
        _flight(wall, floor, obj, rng, bare, clear, e, s)
    if part in ('kill', 'doorkill'):
        if part == 'kill':                                  # they got this far, fleeing from the door
            lo, hi = (70, W - 40) if s > 0 else (40, W - 70)
        else:                                               # caught further in, in the door's own room
            lo, hi = (170, W - 40) if s > 0 else (40, W - 170)
        f_, b_ = _kill(wall, floor, obj, dead, rng, bare, masks, s, lo, hi)
        flies += f_
        bodies += b_
    if part in ('corpse', 'rise'):                          # one of the dead, and how they came to be there
        how = rng.choices(('crawl', 'pool', 'struggle'), (0.4, 0.35, 0.25))[0]
        lo, hi = ((70, W - 4) if s > 0 else (4, W - 70)) if how == 'crawl' else (4, W - 4)
        if part == 'rise':                                  # a real zombie lies here: on the walking line,
            lo, hi = max(lo, 26), min(hi, W - 26)           # clear of the walls at the module's ends
            spot = (_first(lambda m: _one_spot(m, rng, lo, hi, s, range(127, 132), RISER_W, RISER_H), masks)
                    or _first(lambda m: _one_spot(m, rng, 26, W - 26, s, range(125, 134), RISER_W, RISER_H), masks)
                    or _first(lambda m: _one_spot(m, rng, 26, W - 26, s, range(112, 140, 2), RISER_W, RISER_H), masks))
        else:
            spot = (_first(lambda m: _one_spot(m, rng, lo, hi, s), masks)
                    or _first(lambda m: _one_spot(m, rng, 4, W - 4, s), masks)
                    or _first(lambda m: _one_spot(m, rng, 4, W - 4, s, range(104, 142, 2)), masks))
        if spot is not None:
            fx, fy = spot
            ln = RISER_W if part == 'rise' else BODY_W
            flies += _bleed(wall, floor, rng, bare, clear, fx, fy, s, how)
            _stain(obj, rng, fx + s * 10, fx + s * (ln - 6), fy, 2)
            if part == 'rise':
                riser = [int(fx), int(fy), s]
            else:
                bodies.append(_body(dead, rng, fx, fy, s))
            if rng.random() < 0.4:
                _rag(floor, rng, fx + s * rng.randint(-30, 70), fy + rng.randint(2, 6))
            flies.append((fx + s * ln // 2, fy - 9))
            if rng.random() < FOUGHT_BACK:                  # they took one of them with them
                x0, x1 = sorted((fx, fx + s * ln))
                wx = fx + s * rng.randint(40, 56)                # their hand, about the chest: what they fought with
                _weapon(obj, rng, wx, min(fy + rng.randint(4, 6), OBJECT_BASE_MAX), s if rng.random() < 0.5 else -s, rng.choice(WEAPONS))
                z = _first(lambda m: _fought_back(floor, obj, dead, rng, m, fx, fy, s, [(x0, fy - BODY_H, x1, fy + 3)]), masks)
                if z is not None:
                    flies.append(z)
                    zombies.append(z)
    lying = [r[:4] for r in dead.rects]
    if riser is not None:
        lying.append([min(riser[0], riser[0] + s * RISER_W), riser[1] - RISER_H, max(riser[0], riser[0] + s * RISER_W), riser[1] + 2])
    _settle(lying)
    low = [t for t in _PLACED if t[0] in ('bag', 'weapon', 'shoe') and t[2] > OBJECT_BASE_MAX and t[3] < LANE_FRONT]
    if low:
        sys.exit('%s %s: dropped objects on the walking line (row > %d): %s' % (name, role, OBJECT_BASE_MAX, low))
    def before(layer, x, y):
        # a body or a dropped thing hides what stands behind it, and is hidden by what stands in front of it (it used to be cut away wherever there was not bare floor: a tall body lost its shoulder to a chair leg behind it,
        # a handbag its whole top to the desk it lay before)
        return any(a <= x <= b and t <= y <= u and _behind(x, y, r) for (a, t, b, u, r) in layer.rects)
    # composite through the masks: wall marks on bare wall only, floor marks on bare floor only
    out = Image.new('RGBA', (W, H), WASH[part])
    op = out.load()
    for layer, ok in ((wall, lambda x, y: y < SEAM and bare[x][y]),
                      (floor, lambda x, y: y >= SEAM and flat[x][y]),
                      (obj, lambda x, y: bare[x][y] if y < SEAM else flat[x][y])):
        lp = layer.px
        for y in range(H):
            for x in range(W):
                if lp[x, y][3] and (ok(x, y) or before(layer, x, y)):
                    op[x, y] = lp[x, y] if lp[x, y][3] == 255 else _over(op[x, y], lp[x, y])
    dead_img = Image.new('RGBA', (W, H), (0, 0, 0, 0))                # the lying dead, on their own layer (same masks as the objects)
    dp, lp = dead_img.load(), dead.px
    for y in range(H):
        for x in range(W):
            if lp[x, y][3] and (before(dead, x, y) or (bare[x][y] if y < SEAM else flat[x][y])):
                dp[x, y] = lp[x, y]
    for (kind, im, ox, oy) in _LAID:                                  # every dropped thing is all there in the finished picture
        ip = im.load()
        lost = sum(1 for yy in range(im.height) for xx in range(im.width) if ip[xx, yy][3] == 255 and (op[ox + xx, oy + yy][3] < 255 or dp[ox + xx, oy + yy][3]))
        if lost:
            sys.exit('%s %s: a dropped %s at (%d, %d) is cut: %d of its pixels do not show' % (name, role, kind, ox, oy, lost))
    return (out, [[int(x), int(y)] for (x, y) in flies], [[int(x), int(y)] for (x, y) in bodies], riser,
            [[int(x), int(y)] for (x, y) in zombies], dead_img, [list(r) for r in dead.rects])


META = os.path.join('assets', 'rooms', 'nest_meta.json')


def write(name, full, bare_floor, seed, root, flat_pieces=None, keep_clear=()):
    d = os.path.join(root, 'assets', 'rooms')
    old = os.path.join(d, name + '_nest.png')                         # the round-21 single overlay
    for p in (old, old + '.import'):
        if os.path.exists(p):
            os.remove(p)
    if os.environ.get('NEST_DEBUG'):
        bare, flat, _clear = _masks(full, bare_floor, flat_pieces)
        m = Image.new('RGB', (W, H))
        for x in range(W):
            for y in range(H):
                m.putpixel((x, y), (0, 160, 0) if bare[x][y] else ((200, 200, 0) if flat[x][y] else (60, 0, 0)))
        m.resize((W * 3, H * 3)).save(os.environ['NEST_DEBUG'] + '/' + name + '_mask.png')
    meta_path = os.path.join(root, META)
    meta, imgs = {}, {}                                                 # this room's lines of the record
    for role in ROLES:
        img, flies, bodies, riser, zombies, dead_img, dead_rects = render(name, full, bare_floor, seed, role, flat_pieces, keep_clear)
        img.save(os.path.join(d, '%s_nest_%s.png' % (name, role)))
        dead_path = os.path.join(d, '%s_nest_%s_dead.png' % (name, role))
        if dead_rects:                                                  # the lying dead (round 37): their own layer
            dead_img.save(dead_path)
        else:
            for p_ in (dead_path, dead_path + '.import'):
                if os.path.exists(p_):
                    os.remove(p_)
        meta['%s_nest_%s' % (name, role)] = {'flies': flies, 'bodies': bodies}
        if dead_rects:
            meta['%s_nest_%s' % (name, role)]['dead'] = dead_rects
        if riser is not None:
            meta['%s_nest_%s' % (name, role)]['riser'] = riser
        if zombies:                                                     # the one they killed (round 22)
            meta['%s_nest_%s' % (name, role)]['zombies'] = zombies
        if _LAID:                                                       # what was dropped there, each thing's box: a turned-over room's pile keeps off them (room.gd _upheaval_obstacles)
            meta['%s_nest_%s' % (name, role)]['things'] = [[ox, oy, ox + im.width - 1, oy + im.height - 1] for (_, im, ox, oy) in _LAID]
        imgs[role] = img
    shared_json.update(meta_path, lambda data: data.update(meta), lambda data: shared_json.lines(data, separators=(', ', ': ')))
    return imgs


def _overlay(a, rooms, name, role):
    # composite one story onto a module's art: the overlay, then the lying dead on top (their own layer — round 37)
    a.alpha_composite(Image.open(os.path.join(rooms, '%s_nest_%s.png' % (name, role))))
    dp = os.path.join(rooms, '%s_nest_%s_dead.png' % (name, role))
    if os.path.exists(dp):
        a.alpha_composite(Image.open(dp))


def preview(root):
    # docs/art_reference/modules/breach_nests.png: per room type, two breached flats — the door on the
    # LEFT with the story over two rooms (a = DOOR, b = KILL, c untouched), then the door on the RIGHT
    # with it all in the door's own room (c = DOORKILL). docs/.../human_dead.png: every variant's CORPSE.
    from PIL import ImageDraw
    types = ['living_room', 'bedroom', 'kitchen', 'bathroom', 'study', 'dining_room']
    rooms = os.path.join(root, 'assets', 'rooms')
    pad = 6
    sheet = Image.new('RGB', (2 * (3 * W + pad) + pad, len(types) * (H + 14) + pad), (18, 18, 20))
    d = ImageDraw.Draw(sheet)
    for r, t in enumerate(types):
        for k, roles in enumerate((['door_l', 'kill_l', None], [None, None, 'doorkill_r'])):
            for i, (v, role) in enumerate(zip(['', '_b', '_c'], roles)):
                a = Image.open(os.path.join(rooms, t + v + '.png')).convert('RGBA')
                if role:
                    _overlay(a, rooms, t + v, role)
                x, y = pad + k * (3 * W + pad) + i * W, pad + r * (H + 14)
                sheet.paste(a.convert('RGB'), (x, y + 12))
            d.text((pad + k * (3 * W + pad), pad + r * (H + 14)),
                   '%s - %s' % (t, 'door left: fled a room, caught in the next' if k == 0 else 'door right: caught in the door room'),
                   fill=(220, 210, 190))
    prev = os.path.join(root, 'docs', 'art_reference', 'modules')
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(os.path.join(prev, 'breach_nests.png'))
    dead = Image.new('RGB', (5 * (W + pad) + pad, len(types) * (H + pad) + pad), (18, 18, 20))
    for r, t in enumerate(types):
        for i, v in enumerate(['', '_b', '_c', '_d', '_e']):
            a = Image.open(os.path.join(rooms, t + v + '.png')).convert('RGBA')
            _overlay(a, rooms, t + v, 'corpse_' + ('l' if i % 2 else 'r'))
            dead.paste(a.convert('RGB'), (pad + i * (W + pad), pad + r * (H + pad)))
    dead.save(os.path.join(prev, 'human_dead.png'))
    # risers.png (round 22): every variant's RISE story with the one that will get up lying where the game lays it (frame 0 of the Servant's Rise strip)
    meta = json.load(open(os.path.join(root, META)))
    up = Image.open(os.path.join(MONSTERS, 'standard', 'Rise.png')).convert('RGBA')
    lie = up.crop((0, 0, json.load(open(os.path.join(MONSTERS, 'monsters.json')))['standard']['cell'][0], up.height))
    lie = lie.crop(lie.getbbox())
    rise = Image.new('RGB', (5 * (W + pad) + pad, len(types) * (H + pad) + pad), (18, 18, 20))
    for r, t in enumerate(types):
        for i, v in enumerate(['', '_b', '_c', '_d', '_e']):
            role = 'rise_' + ('l' if i % 2 else 'r')
            a = Image.open(os.path.join(rooms, t + v + '.png')).convert('RGBA')
            _overlay(a, rooms, t + v, role)
            e = meta.get('%s%s_nest_%s' % (t, v, role), {}).get('riser')
            if e:
                fx, fy, s_ = e
                g = lie.transpose(Image.FLIP_LEFT_RIGHT) if s_ > 0 else lie
                x0 = fx if s_ > 0 else fx - g.width + 1
                a.alpha_composite(g, (max(0, min(W - g.width, x0)), fy - g.height + 1))
            rise.paste(a.convert('RGB'), (pad + i * (W + pad), pad + r * (H + pad)))
    rise.save(os.path.join(prev, 'risers.png'))
    print('wrote breach_nests.png + human_dead.png + risers.png')


if __name__ == '__main__':
    preview(os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')))

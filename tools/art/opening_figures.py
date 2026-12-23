#!/usr/bin/env python3
"""The people and the cat of the opening's garden: a person running for the doors, the ones who did not get there, a black cat.

THE PERSON (round 59, owner 2026-12-23: "the running man... could still be improved"). Three things made the last one poor, and each is a rule now:

  * it was built of blocks: a coat with no arms to speak of, two legs that slid past each other. It is a BODY now - hip, neck, head, two
    jointed arms, two jointed legs - posed over a real run (contact, down, pass, push, then the same on the other leg: eight pictures), drawn
    eight times too big out of simple shapes and sampled down to whole pixels, so a knee is always where a knee is and a hand is on its arm;
  * it was drawn side on while it ran straight up the picture at the building, a person sliding sideways. Running AWAY it is seen from
    behind (`run_back`): the soles of its shoes, its elbows, the back of its head. Those are small enough that every pixel is placed by hand;
  * it was as tall as the bench. A person is `PERSON_H` px: about the height of a door handle and a half at the doors, a bit more at the front.

Never go back to a drawing rescaled to a fractional size (owner round 49c: "gets weirdly smaller... strange body pixel proportions"): there are
three sizes, chosen by the ground row (`TIERS`), and each is drawn for itself.

The figure is the game's neighbour in the red duffel coat (tools/art/people.py). The light comes from the upper left, whichever way it faces.
`lying` draws the others: on the back, face down with an arm out, curled up, sat against something.

Sheet: assets/opening/figures.png + meta['figures'] = {name: {x, y, w, h}}. Names: person_<L|M|S>_r<0..7> (running, side on, facing right: the game
mirrors them), person_<M|S>_n<0..7> (running away from us), person_S_pound_<a|b> and person_S_look (at the doors, from behind), cat_L_<frame>.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, 'assets', 'opening')

# ground rows (0 = the building's foot, 43 = the front edge): a figure standing on row >= the tier's `row` is drawn at that tier
TIERS = {'L': 28, 'M': 14, 'S': 0}
SCALE = {'L': 1.0, 'M': 0.84, 'S': 0.68}
PERSON_H = {'L': 21, 'M': 18, 'S': 15}                  # the height of its pictures: the figure standing is one less
RUN_FRAMES = 8
SS = 8                                                  # shapes are drawn at this many times the size, then sampled down


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def ramp(*hs):
    return [rgb(h) for h in hs]


# dark -> light
HAIR = ramp('1d1319', '33222c', '4d3541', '6b4c5a')
SKIN = ramp('a86f58', 'd59c7e', 'f0c3a2', 'fbdcc0')
COAT = ramp('571b22', '842a2b', 'b03c36', 'd2574a', 'ec8468')
LEG = ramp('1f2030', '2f3248', '464b68', '626a8c')
SHOE = ramp('15131a', '2c2833')
EYE, MOUTH = rgb('241019'), rgb('7a2a2c')
PAL = {'cat': (14, 14, 18, 255), 'eye': (206, 214, 84, 255)}


# ---- shapes -> whole pixels ---------------------------------------------------------------------------------------------------------
class Part:
    """One part of a body: some shapes, a tone for each pixel, and how much of a pixel it has to cover to own it."""

    def __init__(self, name, tone, need=0.5):
        self.name, self.tone, self.need, self.shapes = name, tone, need, []

    def cap(self, pts, w0, w1=None):
        """A limb: round ended, through `pts`, tapering from w0 to w1."""
        self.shapes.append(('cap', pts, w0, w0 if w1 is None else w1))
        return self

    def poly(self, pts):
        self.shapes.append(('poly', pts))
        return self

    def oval(self, cx, cy, rx, ry):
        self.shapes.append(('oval', cx, cy, rx, ry))
        return self

    def cover(self, w, h):
        im = Image.new('L', (w * SS, h * SS), 0)
        d = ImageDraw.Draw(im)
        for q in self.shapes:
            if q[0] == 'poly':
                d.polygon([(x * SS, y * SS) for (x, y) in q[1]], fill=255)
            elif q[0] == 'oval':
                _, cx, cy, rx, ry = q
                d.ellipse([(cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS], fill=255)
            else:
                _, pts, w0, w1 = q
                total = sum(math.dist(a, b) for a, b in zip(pts[:-1], pts[1:])) or 1.0
                done = 0.0
                for a, b in zip(pts[:-1], pts[1:]):
                    seg = math.dist(a, b)
                    n = max(1, int(seg * SS))
                    for j in range(n + 1):
                        t = j / float(n)
                        r = (w0 + (w1 - w0) * (done + seg * t) / total) / 2.0
                        x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                        d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=255)
                    done += seg
        return np.asarray(im, dtype=np.float64).reshape(h, SS, w, SS).mean(axis=(1, 3)) / 255.0


def render(parts, w, h):
    """The parts back to front: a pixel belongs to the front-most part that covers enough of it. -> (image, {pixel: part name})."""
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    px = img.load()
    who = {}
    for p in parts:
        cov = p.cover(w, h)
        for y in range(h):
            for x in range(w):
                if cov[y, x] >= p.need:
                    px[x, y] = p.tone(x + 0.5, y + 0.5)
                    who[(x, y)] = p.name
    return img, who


def reach(o, ang, length):
    """The point `length` from o, `ang` degrees from straight down, forward (right) positive."""
    r = math.radians(ang)
    return (o[0] + math.sin(r) * length, o[1] + math.cos(r) * length)


# ---- running, side on, facing right ---------------------------------------------------------------------------------------------------
# near / far: (thigh angle, how far the knee is folded); arms: (upper arm angle, how far the elbow is folded). They go against the legs.
CYCLE = [
    dict(name='contact', near=(30, 16), far=(-16, 74), arm=(-52, 92), farm=(40, 98), dip=0.0, wave=0.2, tail=0.6),
    dict(name='down', near=(24, 46), far=(6, 108), arm=(-42, 90), farm=(32, 96), dip=0.42, wave=0.8, tail=0.2),
    dict(name='pass', near=(-4, 20), far=(36, 104), arm=(-8, 86), farm=(4, 88), dip=0.06, wave=0.5, tail=0.5),
    dict(name='push', near=(-30, 10), far=(60, 84), arm=(30, 94), farm=(-36, 90), dip=-0.9, wave=-0.3, tail=1.2),
]
AXIS = 13.0                                              # the hip's column on the working canvas


def run_side(tier, i):
    k = SCALE[tier]
    h, w = PERSON_H[tier], 27
    p = CYCLE[i % 4]
    other = i >= 4                                       # the second half of the stride: the same, on the other leg
    near, far = (p['far'], p['near']) if other else (p['near'], p['far'])
    arm, farm = (p['farm'], p['arm']) if other else (p['arm'], p['farm'])
    g = float(h)
    bone = 3.9 * k
    up = p['near']                                       # the leg that bears the weight sets the hip's height
    hip = (AXIS, g - max(k, 0.8) - math.cos(math.radians(up[0])) * bone - math.cos(math.radians(up[0] - up[1])) * bone + p['dip'] * k)
    neck = (hip[0] + math.sin(math.radians(17)) * 5.6 * k, hip[1] - math.cos(math.radians(17)) * 5.6 * k)
    head = (neck[0] + 0.9 * k, neck[1] - 2.7 * k)
    lw = max(1.75, 2.2 * k)

    def leg(o, q):
        knee = reach(o, q[0], bone)
        return knee, reach(knee, q[0] - q[1], bone)

    def shoe(part, ankle, ang):                          # square to the shin, and flat when it is on the ground
        toe = reach(ankle, min(100, max(20, 90 + ang * 0.8)), 1.7 * k)
        return part.cap([ankle, (toe[0], min(toe[1], g - 0.5))], 1.5 * max(k, 0.8), 1.3 * max(k, 0.8))
    nk, na = leg((hip[0] + 0.2, hip[1]), near)
    fk, fa = leg((hip[0] - 0.2, hip[1]), far)
    parts = []
    s2 = (neck[0] + 0.6 * k, neck[1] + 1.5 * k)
    e2 = reach(s2, farm[0], 2.9 * k)
    h2 = reach(e2, farm[0] + farm[1], 2.6 * k)
    parts.append(Part('far arm', lambda x, y: COAT[1]).cap([s2, e2, h2], 1.9 * max(k, .85)))
    parts.append(Part('far hand', lambda x, y: SKIN[1], 0.42).oval(h2[0], h2[1], 0.85 * max(k, .8), 0.85 * max(k, .8)))
    parts.append(Part('far leg', lambda x, y: LEG[0]).cap([(hip[0] - 0.2, hip[1]), fk, fa], lw, lw * 0.8))
    parts.append(shoe(Part('far shoe', lambda x, y: SHOE[0], 0.45), fa, far[0] - far[1]))
    parts.append(Part('near leg', lambda x, y: LEG[2] if x > (hip[0] + nk[0]) / 2.0 else LEG[1]).cap([(hip[0] + 0.2, hip[1]), nk, na], lw * 1.05, lw * 0.85))
    parts.append(shoe(Part('near shoe', lambda x, y: SHOE[1], 0.45), na, near[0] - near[1]))
    wv = p['wave']                                       # hair to the collar, blown back by the running
    parts.append(Part('hair behind', lambda x, y: HAIR[1] if y < head[1] + 1.4 * k else HAIR[0]).cap(
        [(head[0] - 0.8 * k, head[1] - 0.3 * k), (head[0] - 3.4 * k, head[1] + (0.8 + wv) * k), (head[0] - 5.2 * k, head[1] + (1.1 - wv * 1.3) * k)], 4.4 * k, 1.3 * k))
    t = p['tail']                                        # the coat: to the thigh, its tail flying
    body = [(neck[0] - 1.7 * k, neck[1] + 0.1 * k), (neck[0] + 1.3 * k, neck[1] + 0.2 * k), (neck[0] + 2.0 * k, neck[1] + 2.2 * k), (hip[0] + 2.5 * k, hip[1] + 0.6 * k),
            (hip[0] + 2.3 * k, hip[1] + 2.2 * k), (hip[0] - 0.6 * k, hip[1] + 2.5 * k), (hip[0] - (3.4 + t * 0.7) * k, hip[1] + (2.1 - t) * k), (hip[0] - 2.3 * k, hip[1] - 0.6 * k), (neck[0] - 2.5 * k, neck[1] + 1.8 * k)]

    def coat(x, y):
        f = (y - neck[1]) / (hip[1] + 2.5 * k - neck[1])
        d = (x - (neck[0] + (hip[0] - neck[0]) * min(1.0, f))) / (2.4 * k)
        if y > hip[1] + 1.5 * k:
            return COAT[1] if d > -1.0 else COAT[0]
        return COAT[4] if d > 0.62 and f < 0.75 else (COAT[3] if d > 0.1 else (COAT[2] if d > -0.65 else COAT[1]))
    parts.append(Part('coat', coat).poly(body))
    parts.append(Part('face', lambda x, y: SKIN[2] if y < head[1] + 1.6 * k else SKIN[1]).oval(head[0] + 0.7 * k, head[1] + 0.3 * k, 2.35 * k, 2.6 * k))
    parts.append(Part('hair', lambda x, y: HAIR[2] if (y < head[1] - 1.7 * k and x > head[0] - 1.4 * k) else HAIR[1]).poly(
        [(head[0] - 2.9 * k, head[1] + 2.0 * k), (head[0] - 3.1 * k, head[1] - 0.6 * k), (head[0] - 2.1 * k, head[1] - 2.5 * k), (head[0] + 0.2 * k, head[1] - 3.2 * k), (head[0] + 1.9 * k, head[1] - 2.8 * k),
         (head[0] + 2.6 * k, head[1] - 1.7 * k), (head[0] + 0.7 * k, head[1] - 1.5 * k), (head[0] - 0.3 * k, head[1] - 0.2 * k), (head[0] - 0.5 * k, head[1] + 2.4 * k)]))
    s1 = (neck[0] - 0.5 * k, neck[1] + 1.6 * k)
    e1 = reach(s1, arm[0], 2.9 * k)
    h1 = reach(e1, arm[0] + arm[1], 2.6 * k)
    parts.append(Part('arm', lambda x, y: COAT[3] if y > s1[1] + 0.4 else COAT[4]).cap([s1, e1, h1], 2.1 * max(k, .85), 1.9 * max(k, .85)))
    parts.append(Part('hand', lambda x, y: SKIN[3], 0.42).oval(h1[0] + 0.2, h1[1], 0.9 * max(k, .8), 0.9 * max(k, .8)))
    im, who = render(parts, w, h)
    px = im.load()
    for (x, y), n in list(who.items()):                  # the near arm throws a line of shade on the coat under it
        if n == 'coat' and (who.get((x, y - 1)) == 'arm' or who.get((x + 1, y)) == 'arm'):
            px[x, y] = COAT[1]
    at = (int(head[0] + 1.6 * k), int(head[1] + 0.2 * k))
    if who.get(at) == 'face':
        px[at] = EYE
    at = (int(head[0] + 2.0 * k), int(head[1] + 1.9 * k))
    if k > 0.75 and who.get(at) == 'face':               # out of breath
        px[at] = MOUTH
    half = max(abs(x - int(AXIS)) for (x, y) in _pixels(im))
    return im, half


def _pixels(im):
    px = im.load()
    return [(x, y) for y in range(im.height) for x in range(im.width) if px[x, y][3]]


_side_cache = {}


def side_frames(tier):
    """The eight pictures of the run at one size, all the same width, the hip on the middle column of each."""
    if tier not in _side_cache:
        got = [run_side(tier, i) for i in range(RUN_FRAMES)]
        half = max(h for (_im, h) in got)
        ax = int(AXIS)
        _side_cache[tier] = [im.crop((ax - half, 0, ax + half + 1, im.height)) for (im, _h) in got]
    return _side_cache[tier]


# ---- seen from behind: every pixel placed by hand ------------------------------------------------------------------------------------------
# Letters are PARTS, not colours: H hair, C coat, A sleeve, F hand, W / w face, E eye, L leg, S shoe. The colours are laid on afterwards for a light
# in the upper left, so the mirrored half of the run is lit like the first half. A lifted foot shows its sole (two rows of S) under the coat.
BACK = {
    'M': [
        ['...........', '....HHH....', '...HHHHH...', '...HHHHH...', '...HHHHH...', '....HHH....', '...CCCCC...', '.AACCCCCA..', 'AA.CCCCCAA.', 'A..CCCCC.A.',
         '...CCCCC.F.', '..CCCCCCC..', '..CCCCCCC..', '...LL.LL...', '...LL.SS...', '...LL.SS...', '...SS......', '...........'],
        ['...........', '...........', '....HHH....', '...HHHHH...', '...HHHHH...', '...HHHHH...', '....HHH....', '...CCCCC...', '.AACCCCCA..', 'AA.CCCCCAA.',
         '...CCCCC.A.', '...CCCCC.F.', '..CCCCCCC..', '..CCCCCCC..', '...LL.SS...', '...LL.SS...', '...LL......', '...SS......'],
        ['...........', '....HHH....', '...HHHHH...', '...HHHHH...', '...HHHHH...', '....HHH....', '...CCCCC...', '..ACCCCCA..', '.AACCCCCAA.', '.A.CCCCC.A.',
         '.F.CCCCC.F.', '..CCCCCCC..', '..CCCCCCC..', '...LL.SS...', '...LL.SS...', '...LL......', '...LL......', '...SS......'],
        ['....HHH....', '...HHHHH...', '...HHHHH...', '...HHHHH...', '....HHH....', '...CCCCC...', '..ACCCCCAA.', '.AACCCCC.AA', '.A.CCCCC..A', '.F.CCCCC...',
         '..CCCCCCC..', '..CCCCCCC..', '...LL.LL...', '...LL.LL...', '...LL.SS...', '...LL.SS...', '...SS......', '...SS......'],
    ],
    'S': [
        ['.........', '...HHH...', '..HHHHH..', '..HHHHH..', '...HHH...', '..CCCCC..', 'AACCCCCA.', 'A.CCCCCAA', '..CCCCC.F', '.CCCCCCC.', '..LL.LL..', '..LL.SS..', '..LL.SS..', '..SS.....', '.........'],
        ['.........', '.........', '...HHH...', '..HHHHH..', '..HHHHH..', '...HHH...', '..CCCCC..', 'AACCCCCA.', 'A.CCCCCAA', '..CCCCC.F', '.CCCCCCC.', '..LL.SS..', '..LL.SS..', '..LL.....', '..SS.....'],
        ['.........', '...HHH...', '..HHHHH..', '..HHHHH..', '...HHH...', '..CCCCC..', '.ACCCCCA.', 'AACCCCCAA', 'F.CCCCC.F', '.CCCCCCC.', '..LL.SS..', '..LL.SS..', '..LL.....', '..LL.....', '..SS.....'],
        ['...HHH...', '..HHHHH..', '..HHHHH..', '...HHH...', '..CCCCC..', '.ACCCCCAA', 'AACCCCC.A', 'F.CCCCC..', '.CCCCCCC.', '..LL.LL..', '..LL.LL..', '..LL.SS..', '..LL.SS..', '..SS.....', '..SS.....'],
    ],
}
DOOR = {
    'pound': ['.F.........', '.AA........', '.AA.HHH....', '..AHHHHH...', '..AHHHHH.F.', '..A.HHH.AA.', '..ACCCCCAA.', '...CCCCCA..', '...CCCCC...', '...CCCCC...', '..CCCCCCC..',
              '...LL.LL...', '...LL.LL...', '...LL.LL...', '...SS.SS...'],
    'look': ['...........', '...........', '....HHH....', '...HHHWW...', '.F.HHHWE.F.', '.A..HWw..A.', '.AACCCCCAA.', '...CCCCC...', '...CCCCC...', '...CCCCC...', '..CCCCCCC..',
             '...LL.LL...', '...LL.LL...', '...LL.LL...', '...SS.SS...'],
}


def from_parts(rows, flip=False):
    """A grid of part letters, lit from the upper left."""
    if flip:
        rows = [r[::-1] for r in rows]
    w, h = len(rows[0]), len(rows)
    assert all(len(r) == w for r in rows), 'a ragged grid'
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    px = im.load()
    span = {}
    for ch in 'HC':
        for y, r in enumerate(rows):
            xs = [x for x, c in enumerate(r) if c == ch]
            if xs:
                span[(ch, y)] = (min(xs), max(xs))
    hy = [y for (ch, y) in span if ch == 'H']
    cy = [y for (ch, y) in span if ch == 'C']
    mid = sum((span[('C', y)][0] + span[('C', y)][1]) / 2.0 for y in cy) / len(cy)
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == '.':
                continue
            if c == 'H':
                a, b = span[('H', y)]
                t = HAIR[0] if x == b else (HAIR[2] if y <= min(hy) + 1 and x <= (a + b) / 2.0 else HAIR[1])
            elif c == 'C':
                a, b = span[('C', y)]
                i = 3 if x == a else (1 if x >= b - (1 if b - a > 4 else 0) else 2)
                if y == max(cy):
                    i -= 1                                       # the hem
                if y == min(cy) and a < x < b:
                    i = 1                                        # the collar, under the hair
                t = COAT[i]
            elif c == 'A':
                t = COAT[3] if x < mid else COAT[1]
            elif c == 'F':
                t = SKIN[3] if x < mid else SKIN[2]
            elif c == 'L':
                t = LEG[2] if (x == 0 or r[x - 1] != 'L') else LEG[1]
            elif c == 'S':
                t = SHOE[1] if y + 1 < h and rows[y + 1][x] == 'S' else SHOE[0]
            else:
                t = {'W': SKIN[2], 'w': SKIN[1], 'E': EYE}[c]
            px[x, y] = t
    return im


# ---- the ones who did not get to the doors ------------------------------------------------------------------------------------------------
CLOTHES = [                                              # coat (4 tones), trousers (3), hair (2), skin (3)
    (ramp('1e2a45', '2c3f63', '3f5784', '5b77a6'), ramp('2a2622', '403a33', '5a5147'), ramp('2a1b14', '46301f'), ramp('9a654c', 'c98f6e', 'e6b694')),
    (ramp('5b3a14', '82561d', 'ab772b', 'cf9c45'), ramp('1f2433', '2f374d', '465273'), ramp('17120f', '2b2119'), ramp('5d3a28', '85573c', 'a87350')),
    (ramp('24382f', '345245', '49705d', '66917a'), ramp('33251c', '4d392a', '6c5139'), ramp('6b4a26', '977040'), ramp('a87258', 'd49c7c', 'f0c3a2')),
    (ramp('5d5a57', '85817c', 'aeaaa2', 'd3cfc6'), ramp('1c1c22', '2c2c35', '42424f'), ramp('33302e', '55504c'), ramp('8c5c45', 'b98263', 'd9a684')),
    (ramp('4a1f33', '6e2f4b', '944366', 'b86587'), ramp('23262e', '353a46', '4d5566'), ramp('1b1411', '31241d'), ramp('6e4631', '996546', 'bd865f')),
]
POSES = ('back', 'face', 'side', 'sit')


def lying(row, pose, who, flip=False):
    """Someone lying on ground row `row`: 'back' (a knee up, an arm thrown out), 'face' (face down, an arm still reaching), 'side' (curled up), 'sit' (sat down
    against something, chin on the chest). Its bottom row is the ground."""
    k = 0.74 + 0.26 * max(0.0, min(1.0, row / 40.0))
    coat, leg, hair, skin = CLOTHES[who % len(CLOTHES)]
    h = int(math.ceil((10 if pose == 'sit' else 7.5) * k))
    w = int(math.ceil((13 if pose == 'sit' else 21) * k))
    parts = []

    def P(name, tone, need=0.5):
        parts.append(Part(name, tone, need))
        return parts[-1]

    def y(v):
        return h - v * k

    def x(v):
        return v * k

    def q(*pts):
        return [(x(a), y(b)) for (a, b) in pts]
    lw = max(1.6, 2.1 * k)
    arm, hand, sole = 1.9 * max(k, .86), 0.9 * max(k, .85), 1.6 * max(k, .8)

    def cloth(top, r):                                   # lit from above: the top row bright, the one on the ground dark
        return lambda a, b: r[max(0, min(len(r) - 1, len(r) - 1 - int((b - y(top)) / (4.2 * k) * len(r) * 0.95)))]
    if pose == 'back':
        P('far leg', lambda a, b: leg[1] if b < y(3.4) else leg[0]).cap(q((11.6, 2.7), (14.6, 5.4), (16.4, 1.5)), lw)
        P('far shoe', lambda a, b: SHOE[0], 0.42).cap(q((16.4, 1.1), (17.8, 0.9)), sole)
        P('leg', cloth(3.2, leg)).cap(q((11.4, 1.9), (15.4, 1.6), (18.4, 1.3)), lw * 1.05)
        P('shoe', lambda a, b: SHOE[1], 0.42).cap(q((18.8, 1.0), (19.4, 2.6)), sole)
        P('hair behind', lambda a, b: hair[0]).oval(x(2.7), y(1.7), 2.4 * k, 1.7 * k)
        P('coat', cloth(4.5, coat)).poly(q((4.8, 3.5), (6.4, 4.6), (10.0, 4.3), (12.8, 3.6), (13.0, 0.8), (8.4, 0.3), (5.0, 0.9)))
        P('face', lambda a, b: skin[2] if b < y(3.4) else skin[1]).oval(x(3.4), y(3.1), 1.9 * k, 1.9 * k)
        P('hair', lambda a, b: hair[1]).poly(q((0.8, 1.0), (0.9, 3.6), (2.2, 5.0), (3.4, 5.1), (2.6, 3.6), (2.2, 1.2)))
        P('arm', lambda a, b: coat[2]).cap(q((6.6, 2.4), (6.0, 0.9)), arm)
        P('hand', lambda a, b: skin[2], 0.42).oval(x(4.9), y(0.6), hand, hand * 0.8)
    elif pose == 'face':
        P('far leg', lambda a, b: leg[0]).cap(q((7.0, 2.6), (4.2, 3.6), (2.4, 1.8)), lw)
        P('far shoe', lambda a, b: SHOE[0], 0.42).cap(q((1.9, 1.2), (1.3, 2.4)), sole)
        P('leg', cloth(3.0, leg)).cap(q((7.0, 1.8), (3.6, 1.4), (1.4, 1.0)), lw * 1.05)
        P('shoe', lambda a, b: SHOE[1], 0.42).cap(q((1.0, 0.8), (0.4, 0.9)), sole)
        P('far arm', lambda a, b: coat[0]).cap(q((12.6, 3.2), (15.8, 3.6), (17.4, 2.8)), arm)
        P('coat', cloth(4.6, coat)).poly(q((5.6, 3.6), (8.6, 4.6), (12.4, 4.6), (14.0, 3.4), (13.8, 0.9), (9.6, 0.3), (5.6, 0.7)))
        P('arm', lambda a, b: coat[2]).cap(q((12.8, 1.8), (16.2, 1.0), (18.4, 0.9)), arm)
        P('hand', lambda a, b: skin[2], 0.42).oval(x(19.5), y(0.8), hand, hand * 0.8)
        P('hair', lambda a, b: hair[1] if b < y(2.6) else hair[0]).oval(x(15.4), y(2.7), 2.4 * k, 2.1 * k)
    elif pose == 'side':
        P('hair', lambda a, b: hair[1] if b < y(2.8) else hair[0]).oval(x(3.4), y(2.7), 2.6 * k, 2.4 * k)
        P('coat', cloth(5.0, coat)).poly(q((4.8, 4.2), (7.0, 5.1), (11.0, 4.9), (13.6, 3.8), (13.4, 0.9), (8.4, 0.6), (5.0, 1.2)))
        P('leg', lambda a, b: leg[1]).cap(q((12.4, 2.6), (9.4, 1.3), (13.6, 1.0), (15.4, 1.0)), lw * 1.05)
        P('shoe', lambda a, b: SHOE[1], 0.42).cap(q((15.8, 0.8), (16.6, 1.4)), sole)
        P('face', lambda a, b: skin[2] if b < y(2.4) else skin[1]).oval(x(4.2), y(2.1), 1.6 * k, 1.6 * k)
        P('arm', lambda a, b: coat[3]).cap(q((7.0, 3.4), (8.4, 1.9), (6.4, 1.2)), arm)
        P('hand', lambda a, b: skin[2], 0.42).oval(x(5.8), y(0.9), hand, hand * 0.8)
    else:
        P('hair', lambda a, b: hair[1] if a < x(6.6) else hair[0]).oval(x(6.4), y(7.6), 2.4 * k, 2.3 * k)
        P('coat', lambda a, b: coat[2] if a < x(5.4) else (coat[1] if a < x(7.4) else coat[0])).poly(q((4.0, 6.0), (8.8, 6.0), (9.6, 1.4), (3.2, 1.4)))
        P('face', lambda a, b: skin[1]).oval(x(6.4), y(6.4), 1.5 * k, 1.3 * k)
        P('leg', lambda a, b: leg[2]).cap(q((5.0, 1.9), (3.0, 1.0)), lw * 1.1)
        P('far leg', lambda a, b: leg[1]).cap(q((8.0, 1.9), (10.0, 1.0)), lw * 1.1)
        P('shoe', lambda a, b: SHOE[1], 0.42).oval(x(2.0), y(1.0), 1.1 * max(k, .85), 1.1 * max(k, .85))
        P('far shoe', lambda a, b: SHOE[1], 0.42).oval(x(11.0), y(1.0), 1.1 * max(k, .85), 1.1 * max(k, .85))
        P('arm', lambda a, b: coat[2]).cap(q((4.0, 5.0), (2.6, 2.6)), arm)
        P('hand', lambda a, b: skin[2], 0.42).oval(x(2.2), y(1.8), hand, hand)
        P('far arm', lambda a, b: coat[0]).cap(q((8.8, 5.0), (9.8, 2.8)), arm)
    im, own = render(parts, w, h)
    if pose == 'back':
        at = (int(x(4.0)), int(y(3.6)))
        if own.get(at) == 'face':
            im.putpixel(at, skin[0])                     # the closed eye
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


# ---- the cat: HAND-PLACED pixels (owner 2026-11-11: "I hate how the cat looks and runs up towards the building and disappears"). The old cat
# was a line-skeleton galloping INTO the picture in three shrinking sizes and fading out at the door: a side-view drawing moving away from the
# viewer. Now it does what a cat does: it trots in across the front of the garden, side on (the way it is drawn), stops on the path and SITS,
# its tail flicking, and looks up when the crows go. It never leaves. One size (the front of the garden), every pixel placed by hand:
# K the coat, L the sheen along the back, D the far legs, E the eye.
CAT_TONES = {'K': PAL['cat'], 'L': (50, 50, 64, 255), 'D': (36, 36, 48, 255), 'E': PAL['eye']}
CAT_FRAMES = ('a', 'p1', 'b', 'p2', 'sit_a', 'sit_b', 'look')
_CAT_TOP = [
    '.K..........K.K.',
    'K...........KKK.',
    'K..........KKKEK',
    'K..LLLLLLLLKKKKK',
    '.KKKKKKKKKKKKKK.',
    '.KKKKKKKKKKKK...',
    '..KKKKKKKKKK....',
]
_CAT_TOP2 = ['K...........K.K.', 'K...........KKK.', '.K.........KKKEK', '.K.LLLLLLLLKKKKK'] + _CAT_TOP[4:]      # the tail's tip the other way
_CAT = {
    'a': _CAT_TOP + ['..K.D.....D.K...', '.K..D....D...K..', 'K....D...D....K.'],
    'p1': _CAT_TOP2 + ['...KD.....DK....', '...KD.....DK....', '...K.D....D.K...'],
    'b': _CAT_TOP + ['....DK...K.D....', '...D.K...K..D...', '..D...K.K....D..'],
    'p2': _CAT_TOP2 + ['...DK.....KD....', '...DK.....KD....', '...D.K....K.D...'],
    'sit_a': [
        '.....K.K..',
        '.....KKK..',
        '....KKKEK.',
        '....KKKKK.',
        '....LKKK..',
        '...LKKKK..',
        '..LKKKKK..',
        '.LKKKKDK..',
        '.KKKKKDK..',
        'KKKKKKDKKK',
    ],
    'sit_b': [
        '.....K.K..',
        '.....KKK..',
        '....KKKEK.',
        '....KKKKK.',
        '....LKKK..',
        '...LKKKK..',
        '..LKKKKK..',
        '.LKKKKDK..',
        '.KKKKKDK.K',
        'KKKKKKDKK.',
    ],
    'look': [
        '......K.KK',
        '.....KKKEK',
        '....KKKKK.',
        '....KKKK..',
        '....LKKK..',
        '...LKKKK..',
        '..LKKKKK..',
        '.LKKKKDK..',
        '.KKKKKDK..',
        'KKKKKKDKKK',
    ],
}


def cat(tier, frame):
    """The cat's drawing for `frame` (one size: `tier` is accepted for the callers that ask by ground row)."""
    rows = _CAT[frame]
    w = len(rows[0])
    assert all(len(r) == w for r in rows), 'cat %s: a ragged grid' % frame
    im = Image.new('RGBA', (w, len(rows)), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != '.':
                px[x, y] = CAT_TONES[ch]
    return im


# ---- the sheet ------------------------------------------------------------------------------------------------------------------
def all_sprites():
    out = {}
    for tier in PERSON_H:
        for i, im in enumerate(side_frames(tier)):
            out['person_%s_r%d' % (tier, i)] = im
    for tier in BACK:
        for i in range(RUN_FRAMES):
            out['person_%s_n%d' % (tier, i)] = from_parts(BACK[tier][i % 4], i >= 4)
    out['person_S_pound_a'] = from_parts(DOOR['pound'])
    out['person_S_pound_b'] = from_parts(DOOR['pound'], True)
    out['person_S_look'] = from_parts(DOOR['look'])
    for f in CAT_FRAMES:
        out['cat_L_%s' % f] = cat('L', f)
    return out


def draw_sheet():
    spr = all_sprites()
    gap = 1
    names = sorted(spr)
    wid = sum(spr[n].width + gap for n in names)
    hei = max(spr[n].height for n in names)
    sheet = Image.new('RGBA', (wid, hei), (0, 0, 0, 0))
    meta = {}
    x = 0
    for n in names:
        im = spr[n]
        sheet.paste(im, (x, 0))
        meta[n] = {'x': x, 'y': 0, 'w': im.width, 'h': im.height}
        x += im.width + gap
    return sheet, meta


def tier_for(row):
    """Which of the three drawings a figure standing on ground row `row` uses."""
    for name in ('L', 'M'):
        if row >= TIERS[name]:
            return name
    return 'S'


def size_of(kind, row):
    """(w, h) of the figure on that row, as drawn: what the art tool's clearance check measures."""
    t = tier_for(row)
    im = cat(t, 'a') if kind == 'cat' else side_frames(t)[0]
    return im.width, im.height


def joined(im):
    """How many of its pixels hang loose from the body (an arm or a leg that does not join is exactly the "mangled" look this module is against)."""
    todo = _pixels(im)
    left = set(todo)
    stack = [todo[0]]
    left.discard(todo[0])
    while stack:
        x, y = stack.pop()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if (x + dx, y + dy) in left:
                    left.discard((x + dx, y + dy))
                    stack.append((x + dx, y + dy))
    return len(left)


def self_check():
    errs = []
    spr = all_sprites()
    lie = {'lying %s %d row %d' % (p, w, r): lying(r, p, w) for p in POSES for w in range(len(CLOTHES)) for r in (14, 28, 41)}
    for n, im in list(spr.items()) + list(lie.items()):
        if im.getbbox() is None:
            errs.append('%s: empty' % n)
            continue
        # a figure stands on its bottom row; running, it may be one row off the ground (the push, the flight)
        air = im.height - im.getbbox()[3]
        if air > (1 if n[:7] == 'person_' and n[9:10] in 'rn' else 0):
            errs.append('%s: its feet are %d px off the ground' % (n, air))
        if joined(im):
            errs.append('%s: %d pixels are not joined to the body' % (n, joined(im)))
    for t in PERSON_H:
        fr = [spr['person_%s_r%d' % (t, i)] for i in range(RUN_FRAMES)]
        if len({f.tobytes() for f in fr}) != RUN_FRAMES:
            errs.append('person %s: its run repeats a picture' % t)
        if len({f.size for f in fr}) != 1 or fr[0].height != PERSON_H[t]:
            errs.append('person %s: its run is not one size (%s)' % (t, sorted({f.size for f in fr})))
    if not (PERSON_H['L'] > PERSON_H['M'] > PERSON_H['S'] >= 14):
        errs.append('person tiers must shrink in steps and never below 14 px (a person at the doors, whose opening is 25)')
    return errs


if __name__ == '__main__':
    errs = self_check()
    if '--preview' in sys.argv:
        spr = all_sprites()
        out = sys.argv[sys.argv.index('--preview') + 1]
        names = sorted(spr)
        wid = sum(spr[n].width + 2 for n in names)
        hei = max(spr[n].height for n in names)
        sheet = Image.new('RGBA', (wid, hei), (74, 130, 66, 255))
        x = 0
        for n in names:
            sheet.alpha_composite(spr[n], (x, 0))
            x += spr[n].width + 2
        sheet.resize((sheet.width * 6, sheet.height * 6), Image.NEAREST).save(out)
        print('wrote', out, len(names))
    if errs:
        print('\n'.join(errs))
        sys.exit(1)
    print('opening figures: OK')

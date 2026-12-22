#!/usr/bin/env python3
"""The STAIRWELL BARRICADES (owner 2026-12-22: "They are kind of placeholder junk right now as three squares"): furniture out of the flats, shoved into the stairs in a hurry.

Every piece is the furniture library's OWN sprite (assets/furniture, "one drawing per thing"), turned on its side, upended or leant, and let go on the heap: `Heap.settle` tips it until it
lies on both sides of its centre of gravity and presses a dark seam where it bears down (owner 2026-12-22: "there is a weightless issue there… it doesn't really sit correctly in the
stack"), so nothing floats or balances. Each piece throws a shadow on the ones behind it, and the back row stands in the dark. Two boards are wedged across the front.
Three heaps x two shapes, in assets/corridor/barricade/: `<a|b|c>_wide.png` (a stairwell up: the whole opening) and `<a|b|c>_steps.png` (a stairwell down: a narrow stack on the steps, 50 px at
most, so the banister beside it stays clear - docs/STAIR_BARRICADES.md). The same letter is the same furniture, so the two ends of one staircase agree. scripts/barricade_prop.gd draws them,
bottom centre on the floor line.

Run:  python3 tools/art/stair_barricade.py [--check]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
FURN = os.path.join(ROOT, 'assets', 'furniture')
OUT = os.path.join(ROOT, 'assets', 'corridor', 'barricade')
STEPS_MAX_W = 50
W, H = 160, 140
FLOOR = 130


def solid(img):
    """Without the soft contact shadow the library bakes under a piece (it belongs to a floor, not to a heap)."""
    img = img.convert('RGBA')
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 200 else (0, 0, 0, 0)
    return img.crop(img.getbbox())


def mul(img, f):
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a:
                px[x, y] = (min(255, int(r * f)), min(255, int(g * f)), min(255, int(b * f)), a)
    return out


def relight(img):
    """After a turn the light still falls from above: a lit rim along whatever faces up now, shade along whatever faces down."""
    out = img.copy()
    a, px = img.load(), out.load()
    w, h = img.size
    for x in range(w):
        col = [y for y in range(h) if a[x, y][3]]
        if not col:
            continue
        for y, f in ((col[0], 0.80), (col[0] + 1, 1.30), (col[0] + 2, 1.14), (col[-1], 0.50), (col[-1] - 1, 0.66), (col[-1] - 2, 0.80)):
            if 0 <= y < h and a[x, y][3]:
                r, g, b, _ = a[x, y]
                px[x, y] = (min(255, int(r * f)), min(255, int(g * f)), min(255, int(b * f)), 255)
    return out


def piece(name, turn=0, dark=1.0):
    """A library sprite, turned `turn` degrees anticlockwise. A right angle is exact; any other is turned at 6x and read back at the pixels' centres, so no colour is invented."""
    img = solid(Image.open(os.path.join(FURN, name + '.png')))
    if turn % 90 == 0:
        img = img.rotate(turn, expand=True)
    else:
        k = 6
        big = img.resize((img.width * k, img.height * k), 0).rotate(turn, Image.NEAREST, expand=True)
        w, h = big.width // k, big.height // k
        img = big.transform((w, h), Image.AFFINE, (k, 0, k // 2, 0, k, k // 2), Image.NEAREST)
    img = img.crop(img.getbbox())
    if turn:
        img = relight(img)
    return mul(img, dark) if dark != 1.0 else img


def board(length, turn, tone=(150, 108, 68)):
    """A floorboard: a lit edge, grain, a knot, a nail at each end, split ends."""
    h = 7
    img = Image.new('RGBA', (length, h), (0, 0, 0, 0))
    px = img.load()
    rows = (0.55, 1.30, 1.08, 1.0, 0.94, 0.80, 0.48)
    for y in range(h):
        for x in range(length):
            f = rows[y]
            if 1 < y < 5 and (x * 7 + y * 13) % 23 < 6:
                f *= 0.86
            if (x == 0 and y in (0, 1, 5)) or (x == length - 1 and y in (0, 4, 6)):
                continue
            px[x, y] = tuple(int(c * f) for c in tone) + (255,)
    kx = length // 3
    for (dx, dy, f) in ((0, 3, 0.45), (1, 3, 0.55), (-1, 3, 0.7), (0, 2, 0.7), (0, 4, 0.7)):
        px[kx + dx, dy + 0] = tuple(int(c * f) for c in tone) + (255,)
    for nx in (4, length - 5):
        px[nx, 3] = (206, 210, 212, 255)
        px[nx, 4] = (58, 52, 48, 255)
    k = 6
    big = img.resize((length * k, h * k), 0).rotate(turn, Image.NEAREST, expand=True)
    w2, h2 = big.width // k, big.height // k
    img = big.transform((w2, h2), Image.AFFINE, (k, 0, k // 2, 0, k, k // 2), Image.NEAREST)
    return img.crop(img.getbbox())


class Heap:
    def __init__(self):
        self.img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        self.hold = Image.new('L', (W, H), 0)          # what can carry a piece: the front row and what lies on it, never the shaded furniture stood behind

    def _shadow(self, spr, x, y):
        """`spr` throws its shadow on whatever is already there."""
        px, sp = self.img.load(), spr.load()
        for (dx, dy, f) in ((2, 2, 0.80), (1, 1, 0.62)):
            for sy in range(spr.height):
                for sx in range(spr.width):
                    if sp[sx, sy][3]:
                        gx, gy = x + sx + dx, y + sy + dy
                        if 0 <= gx < W and 0 <= gy < H and px[gx, gy][3]:
                            r, g, b, a = px[gx, gy]
                            px[gx, gy] = (int(r * f), int(g * f), int(b * f), a)

    def at(self, spr, x, y, carries=True):
        self._shadow(spr, x, y)
        self.img.alpha_composite(spr, (x, y))
        if carries:
            self.hold.paste(255, (x, y), spr.getchannel('A'))

    def floor(self, spr, cx, up=0):
        """Stood on the floor, centred on cx (px from the middle); `up` = how far back it stands (its feet that much higher)."""
        self.at(spr, W // 2 + cx - spr.width // 2, FLOOR - up - spr.height, up == 0)

    def _rest(self, spr, x):
        """Where `spr` comes to rest at column x: (y, how far its contacts reach left and right of its centre of gravity, that centre). A contact = a column within 2 px of touching."""
        sp, hold = spr.load(), self.hold.load()
        gap, mass, mx, my = {}, 0, 0, 0
        for sx in range(spr.width):
            col = [y for y in range(spr.height) if sp[sx, y][3]]
            if not col:
                continue
            mass += len(col)
            mx += sx * len(col)
            my += sum(col)
            top = next((y for y in range(H) if 0 <= x + sx < W and hold[x + sx, y]), FLOOR)
            gap[sx] = top - col[-1] - 1
        y = min(gap.values())
        touch = [sx for sx, g in gap.items() if g - y <= 2]
        return y, mx / mass - touch[0], touch[-1] - mx / mass, my / mass + y, len(touch), touch

    def settle(self, name, turn, cx, dark=1.0, swing=16, sink=1):
        """Let a piece go near `turn` degrees: it tips, up to `swing` either way, to the lowest lie in which something holds it up on BOTH sides of its centre of gravity (never balanced on a
        corner), and presses a dark line into what it lies on. Refuses (raises) if there is no such lie."""
        best = None
        for t in range(turn - swing, turn + swing + 1, 2):
            spr = piece(name, t, dark)
            x = W // 2 + cx - spr.width // 2
            y, left, right, cog, n, touch = self._rest(spr, x)
            if left < spr.width * 0.18 or right < spr.width * 0.18:
                continue
            score = -(cog + 0.25 * n) + 0.06 * abs(t - turn)          # low, and lying on as much of itself as it can
            if best is None or score < best[0]:
                best = (score, spr, x, y, touch, t)
        if best is None:
            raise SystemExit('BARRICADE: %s at %d has nothing to lie on' % (name, turn))
        _, spr, x, y, touch, t = best
        self.at(spr, x, y + sink)
        px, sp = self.img.load(), spr.load()
        for sx in touch:                                                      # the weight: a dark seam where it bears down, and shade just under it
            foot = max(yy for yy in range(spr.height) if sp[sx, yy][3]) + y + sink
            for dy, f in ((0, 0.45), (1, 0.40), (2, 0.62), (3, 0.80)):
                gx, gy = x + sx, foot + dy
                if 0 <= gx < W and gy < FLOOR and px[gx, gy][3]:
                    r, g, b, a = px[gx, gy]
                    px[gx, gy] = (int(r * f), int(g * f), int(b * f), a)
        return t

    def done(self):
        return self.img.crop(self.img.getbbox())


def a_wide():
    h = Heap()
    h.floor(piece('table_kitchen_pine', 78, 0.62), 22, 5)
    h.floor(piece('bookcase_tall_oak_b3', 9, 0.58), 6, 5)
    h.floor(piece('wardrobe_wood_walnut_b3', 90), -4)
    h.settle('armchair_club_brown_l35', -90, -20)
    h.settle('suitcase_blue_stickered', 7, 17)
    h.at(board(66, 17), W // 2 - 32, FLOOR - 36)
    return h.done()


def a_steps():
    h = Heap()
    h.floor(piece('chest_drawers_dark_b3'), 0)
    h.settle('armchair_club_brown_l35', -90, 0)
    h.at(board(46, 24), W // 2 - 21, FLOOR - 42)
    return h.done()


def b_wide():
    h = Heap()
    h.floor(piece('bookcase_low_oak_b3', 12, 0.66), 26, 5)
    h.floor(piece('table_kitchen_pine', 90, 0.60), -24, 5)
    h.floor(piece('filing_cabinet_green_b3', 90), -19)
    h.floor(piece('trunk_leather_b3'), 24)
    h.settle('boxes_stack_closed_b3', 0, -22)
    h.settle('suitcase_brown', -5, 22)
    h.at(board(66, -11, (124, 86, 54)), W // 2 - 34, FLOOR - 24)
    return h.done()


def b_steps():
    h = Heap()
    h.floor(piece('trunk_leather_b3'), 0)
    h.settle('filing_cabinet_green_b3', 90, 0)
    h.settle('boxes_stack_closed_b3', 0, -4)
    h.at(board(46, -26, (124, 86, 54)), W // 2 - 21, FLOOR - 56)
    return h.done()


def c_wide():
    h = Heap()
    h.floor(piece('bookcase_low_oak_b3', -14, 0.62), 22, 5)
    h.floor(piece('china_cabinet_oak_b3', 90, 0.92), 0)
    h.floor(piece('washer_unit_white_b3', 0), 27)
    h.settle('armchair_wing_green_l35', -90, -16)
    h.settle('box_cardboard_flat', 0, 26)
    h.at(board(62, 13), W // 2 - 34, FLOOR - 30)
    return h.done()


def c_steps():
    h = Heap()
    h.floor(piece('washer_unit_white_b3'), -6)
    h.floor(piece('suitcase_brown', 90, 0.9), 15)
    h.settle('armchair_wing_green_l35', -90, -4)
    h.at(board(44, 24), W // 2 - 22, FLOOR - 36)
    return h.done()


SHAPES = {'a_wide': a_wide, 'a_steps': a_steps, 'b_wide': b_wide, 'b_steps': b_steps, 'c_wide': c_wide, 'c_steps': c_steps}


def main():
    check = '--check' in sys.argv
    bad = []
    os.makedirs(OUT, exist_ok=True)
    for name, fn in SHAPES.items():
        img = fn()
        if name.endswith('_steps') and img.width > STEPS_MAX_W:
            bad.append('%s is %d px wide, over the %d that keeps the banister clear' % (name, img.width, STEPS_MAX_W))
        path = os.path.join(OUT, name + '.png')
        if check:
            if not os.path.exists(path) or Image.open(path).convert('RGBA').tobytes() != img.tobytes():
                bad.append('out of date: ' + os.path.relpath(path, ROOT))
        else:
            img.save(path)
            print('wrote', os.path.relpath(path, ROOT), img.size)
    for b in bad:
        print('BARRICADE: ' + b)
    if not bad and check:
        print('stair barricades current')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())

"""THE ROT (round 63): what floors 20-13 grow instead of plants. Slime roping down from the ceiling, colonies of mould over the wallpaper, damp climbing out of the skirting and lifting the paper off, wet crusts along the
skirting, shelves of fungus, puffballs and grey fur on the floor, and what has run out of all of it lying in the boards.

    python3 tools/art/rot.py  ->  assets/rot/*.png  assets/rot/rot.json  docs/art_reference/rot.png

The KINDS use the plants' own names (hang, creeper, moss, fungus, flower, tuft, roots) so the same rules place both (scripts/corridor_growth.gd, scripts/room_growth.gd); `bloom` is its own: anywhere on a wall.
Authored flat-lit (the light is the engine's) from the upper left; feet row = the last row; a stain is see-through so the wall's own paper shows in it."""
import json
import math
import os
import random

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'rot')


def rgb(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


BILE = [rgb(h) for h in ('15110a', '2f2715', '4f4421', '6d602e', '8f8048', 'cfc490')]        # dark rim -> glint
PLUM = [rgb(h) for h in ('110e10', '292226', '40363a', '5a4d4e', '7a6b68', 'b8aa9c')]
INK = [rgb(h) for h in ('0e1210', '1c2420', '2e3a32', '48564a', '6c7a68', 'a4ae98')]         # mould, from its heart out
CHALK = [rgb(h) for h in ('2c322c', '4c544a', '707868', '949a86', 'bcc0aa', 'e2e4d2')]
FLESH = [rgb(h) for h in ('20140f', '463026', '6e5240', '92745a', 'b4977a', 'd8c4a4')]


class Sheet:
    def __init__(self, w, h, seed):
        self.w, self.h, self.im, self.r = w, h, Image.new('RGBA', (w, h), (0, 0, 0, 0)), random.Random(seed)
        self.px = self.im.load()

    def put(self, x, y, col):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = col

    def on(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and self.px[x, y][3] > 0

    def ball(self, cx, cy, rx, ry, pal, gloss=True):
        """A wet round mass: rim, shadow, body, light, glint."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                d = nx * nx + ny * ny
                if d > 1.0:
                    continue
                lit = -0.6 * nx - 0.75 * ny
                k = 0 if d > 0.72 and lit < 0.1 else (1 if lit < -0.25 else (2 if lit < 0.25 else (3 if lit < 0.66 else 4)))
                if gloss and (nx + 0.36) ** 2 + (ny + 0.42) ** 2 < 0.05:
                    k = 5
                self.put(x, y, pal[k])

    def crop(self, top=False, bottom=False):
        x0, y0, x1, y1 = self.im.getbbox()
        return self.im.crop((x0, 0 if top else y0, x1, self.h if bottom else y1))


def wobble(r, n=3):
    ph = [(r.uniform(0, 6.28), k) for k in range(2, 2 + n)]
    return lambda th: 1.0 + sum(math.sin(k * th + p) * 0.17 / (i + 1) ** 0.6 for i, (p, k) in enumerate(ph))


def rope(s, x, y0, ln, w, pal, bead=True):
    """One rope of slime: thick where it leaves the ceiling, a long thinning neck with a swelling or two, a heavy bead at the end; lit down its left side."""
    r = s.r
    ph, sw = r.uniform(0, 6.28), r.uniform(0.25, 0.8)
    lumps = [(r.uniform(0.3, 0.85), r.uniform(0.5, 1.1)) for _ in range(2)]
    for j in range(ln):
        u = j / float(ln)
        half = w * (0.42 + 0.95 * (1 - u) ** 2.6) + sum(a * math.exp(-((u - c) * ln / 2.6) ** 2) for c, a in lumps)
        cx = x + math.sin(u * 3.4 + ph) * sw
        a, b = int(round(cx - half)), int(round(cx + half))
        for i in range(a, b + 1):
            t = (i - a) / float(max(1, b - a))
            k = 0 if (i == b and b > a) else (4 if i == a and (j // 3) % 4 != 1 else (3 if t < 0.45 else 2))
            if b == a:
                k = 3 if (j // 2) % 3 else 4
            s.put(i, y0 + j, pal[k])
    if bead:
        s.ball(x + math.sin(3.4 + ph) * sw + 0.5, y0 + ln + w * 0.6, max(1.6, w * 1.05), max(2.2, w * 1.4), pal)


def hang(seed, n, span, ln, pal, w):
    s = Sheet(span + 18, ln + 14, seed)
    r = s.r
    mid = s.w / 2.0
    # the wet mouth it comes out of: a sagging skin along the ceiling, thick at the middle
    for x in range(int(mid - span / 2.0 - 5), int(mid + span / 2.0 + 6)):
        u = abs(x - mid) / (span / 2.0 + 5.0)
        d = (1 - u * u) * (3.0 + 1.6 * math.sin(x * 0.9 + seed)) + 0.6
        for y in range(int(d) + 1):
            s.put(x, y, pal[1] if y == 0 else (pal[0] if y >= int(d) else (pal[3] if (x + y) % 5 == 0 else pal[2])))
    xs = [mid + (0 if n == 1 else -span / 2.0 + span * k / (n - 1.0)) + r.uniform(-1.6, 1.6) for k in range(n)]
    order = list(range(n))
    r.shuffle(order)
    for k in order:
        rope(s, xs[k], 1, int(ln * r.uniform(0.34, 1.0 if k == order[-1] else 0.8)), w * r.uniform(0.6, 1.1), pal)
    for k in range(n - 1):                                                       # a web strung between two of them, sagging
        if r.random() < 0.6 and xs[k + 1] - xs[k] < 14:
            y, dip = r.randint(4, 9), r.uniform(2, 5)
            for x in range(int(xs[k]), int(xs[k + 1]) + 1):
                u = (x - xs[k]) / max(1.0, xs[k + 1] - xs[k])
                s.put(x, y + dip * 4 * u * (1 - u), pal[3] if x % 3 else pal[4])
    return s.crop(top=True)


def bloom(seed, w, h, n):
    """Mould over wallpaper: colonies run together, each dark at the heart, a grey felt, a pale growing edge, and spores speckling the clean paper round them."""
    s = Sheet(w, h, seed)
    r = s.r
    cols = []
    for k in range(n):
        R = (0.42 if k == 0 else r.uniform(0.14, 0.30)) * min(w, h)
        a = r.uniform(0, 6.28)
        q = 0 if k == 0 else r.uniform(0.35, 0.95)
        cols.append((w / 2.0 + math.cos(a) * q * (w / 2.0 - R - 2), h / 2.0 + math.sin(a) * q * (h / 2.0 - R - 2), R, wobble(r)))
    for y in range(h):
        for x in range(w):
            best = 9.0
            for cx, cy, R, f in cols:
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                best = min(best, math.hypot(dx, dy) / (R * f(math.atan2(dy, dx))))
            g = r.random()
            ring = math.sin(best * 21.0 + 1.3 * math.sin(x * 0.45) + math.sin(y * 0.6))      # it grows in rings, and they are not even
            lit = (cols[0][0] - x) * 0.6 + (cols[0][1] - y) * 0.8                     # a furred cushion: its upper left catches the light
            if best < 0.34:
                c = INK[0] if g < 0.45 else (INK[1] if g < 0.85 else INK[2])
                c = INK[4] if g > 0.975 else c                                    # fruiting heads
            elif best < 0.80:
                c = INK[2] if ring > 0.25 else (INK[1] if g < 0.7 else INK[2])
                c = INK[3] if lit > 0 and ring > 0.1 and g > 0.55 else (INK[4] if g > 0.985 else c)
            elif best < 1.0:                                                      # the growing edge: thin, broken, the paper showing between
                q = (1.0 - best) / 0.2
                c = (INK[3] if g < 0.5 else (CHALK[2] if lit > 0 and g < 0.72 else INK[2])) if r.random() < 0.30 + 0.70 * q else rgb('4a3c1e', 90)
                c = c[:3] + (min(c[3], int(150 + 105 * q)),)
            elif best < 1.6 and g < 0.17 * (1.65 - best):
                c = INK[1][:3] + (190,)
            elif best < 1.3:
                c = rgb('3e3218', int(78 * (1.3 - best) / 0.3) + 8)               # the paper itself gone brown round it
            else:
                continue
            if c[3]:
                s.put(x, y, c)
    return s.crop()


def damp(seed, w, h, flaps):
    """Damp climbing out of the skirting: a brown stain with a tide line, streaks run down through it, and the paper blistered and come away in curls that show the wet wall behind."""
    s = Sheet(w, h, seed)
    r = s.r
    ph = [r.uniform(0, 6.28) for _ in range(3)]
    top = [h * (0.16 + 0.55 * (abs(x - w / 2.0) / (w / 2.0)) ** 2.2) + 3.0 * math.sin(x * 0.21 + ph[0]) + 1.8 * math.sin(x * 0.53 + ph[1]) for x in range(w)]
    for x in range(w):
        edge = min(x, w - 1 - x)
        streak = math.sin(x * 0.9 + ph[2]) + math.sin(x * 0.37 + ph[1])
        for y in range(max(0, int(top[x])), h):
            u = (y - top[x]) / max(1.0, h - top[x])
            a = 70 + 95 * u + (26 if streak > 0.9 else 0)
            if y - top[x] < 2:
                a = 150                                                           # the tide line
            elif abs(y - top[x] - h * 0.16) < 1:
                a += 40                                                           # ...and the one before it
            if edge < 5:
                a *= (edge + 1) / 6.0
            s.put(x, y, rgb('2e2412' if u > 0.45 or y - top[x] < 2 else '4a3a1c', int(min(205, a))))
    for _ in range(int(w * h / 40)):                                              # specks of mould, thicker toward the floor
        x, y = r.randrange(2, w - 2), int(h * (1 - r.random() ** 1.7 * 0.8)) - 1
        if s.on(x, y):
            s.put(x, y, INK[r.choice((0, 1, 1, 3))])
            if r.random() < 0.35:
                s.put(x + 1, y, INK[1])
    for _ in range(flaps):                                                        # paper come away: torn wide at the top, hanging by its foot, the loose tongue curled forward and down
        fw, fh = r.randint(9, 15), r.randint(12, max(13, int(h * 0.36)))
        x0, y0 = r.randint(4, max(5, w - fw - 5)), r.randint(int(h * 0.30), max(int(h * 0.30) + 1, h - fh - 9))
        slope, side = r.uniform(-0.35, 0.35), r.choice((-1, 1))
        jag = [r.choice((0, 0, 1, 1, 2)) for _ in range(fh + 14)]
        for y in range(fh):                                                       # the wet wall it has left bare: a ragged wedge, its upper lip in shadow
            v = y / float(fh)
            half = fw / 2.0 * (0.35 + 0.65 * min(1.0, v * 2.2)) * (1.0 - 0.25 * max(0.0, v - 0.6))
            mid = x0 + fw / 2.0 + slope * y
            lo, hi = int(mid - half) + jag[y] , int(mid + half) - jag[y + 7]
            for x in range(lo, hi + 1):
                g = (x * 5 + y * 3) % 7
                col = rgb('211912') if y < 2 or x <= lo + 1 else (rgb('56493c') if g == 0 else (rgb('3a3028') if g < 4 else rgb('443930')))
                s.put(x, y0 + y, rgb('b4a27a') if x == hi and y > 2 else col)     # (its torn far edge, white where the paper split)
        mid = x0 + fw / 2.0 + slope * fh
        for x in range(int(mid - fw / 2.0), int(mid + fw / 2.0) + 1):              # the tongue: a curl that is deeper at one end than the other, pale back, lit roll, dark mouth, its shadow on the paper below
            u = (x - (mid - fw / 2.0)) / float(fw)
            q = u if side > 0 else 1 - u
            y1 = y0 + fh - 4 + 2.4 * q + slope * 2 + 0.8 * math.sin(x * 1.3)
            deep = 3.0 + 5.0 * q
            for j in range(int(deep) + 3):
                v = j / deep
                col = rgb('8e7d59') if v < 0.16 else (rgb('c0b088') if v < 0.42 else (rgb('a39270') if v < 0.62 else (rgb('75654a') if v < 0.84 else (rgb('352a1c') if v <= 1.0 else rgb('140e08', 110)))))
                if y1 + j < h:
                    s.put(x, y1 + j, col)
    return s.crop(bottom=True)


def crust(seed, w, h, pal):
    """A wet crust along the skirting: lobes grown over each other, back ones first, each with its own light."""
    s = Sheet(w, h, seed)
    r = s.r
    for row in range(3):
        for k in range(int(w / 5) - row):
            x = 4 + (w - 8) * (k + r.random()) / max(1.0, w / 5.0 - row)
            u = 1 - abs(x - w / 2.0) / (w / 2.0)
            R = (2.0 + 3.6 * u ** 0.7) * r.uniform(0.7, 1.05)
            y = h - R * 0.7 - (2 - row) * (h * 0.22) * u - 0.5
            s.ball(x, max(R, y), R * 1.25, R * 0.9, pal if (k + row) % 4 else (PLUM if pal is BILE else BILE))
    for _ in range(3):
        rope(s, r.uniform(6, w - 6), h * 0.55, int(h * 0.3), 0.9, pal, bead=False)
    return s.crop(bottom=True)


def shelf(seed, n):
    """Shelves of fungus out of a damp wall: a lit upper face with growth rings, a pale lip, dark gills and a shadow on the wall under each."""
    s = Sheet(40, 40, seed)
    r = s.r
    for k in range(n):
        w = r.randint(9, 15) - k
        cx, y = 19 + r.randint(-5, 5), 6 + k * 9
        for x in range(-w, w + 1):
            u = x / float(w)
            up = 3.4 * math.sqrt(max(0.0, 1 - u * u))
            for j in range(int(-up), 1):
                q = -j / max(1.0, up)
                s.put(cx + x, y + j, FLESH[4] if j == 0 else (FLESH[3] if int(math.hypot(u, q * 0.8) * 7.0) % 2 else FLESH[2]))
            s.put(cx + x, y + 1, FLESH[5] if abs(u) < 0.6 else FLESH[4])
            dn = 3.0 * math.sqrt(max(0.0, 1 - u * u))
            for j in range(2, 2 + int(dn)):
                s.put(cx + x, y + j, FLESH[1] if j < 3 else FLESH[0])
            if dn > 1.4:
                s.put(cx + x + 1, y + 2 + int(dn), rgb('140c08', 120))
    return s.crop()


def puffs(seed, n, w):
    """Puffballs on the floor: round, tight, pale; one of them split and blown, dark inside."""
    s = Sheet(w, 22, seed)
    r = s.r
    balls = sorted([(r.uniform(5, w - 5), r.uniform(2.6, 6.0)) for _ in range(n)], key=lambda b: -b[1])
    for i, (x, R) in enumerate(balls):
        back = (n - i) * 0.35
        s.ball(x, 21 - R * 0.86 - back, R, R * 0.9, CHALK if i % 3 else FLESH, gloss=False)
        for _ in range(int(R)):                                                   # its warts
            a, q = r.uniform(0, 6.28), r.uniform(0, 0.7) * R
            s.put(x + math.cos(a) * q, 21 - R * 0.86 - back + math.sin(a) * q * 0.8, FLESH[1])
        if i == 1:
            s.ball(x + 0.4, 21 - R * 1.25 - back, R * 0.52, R * 0.36, INK, gloss=False)
    return s.crop(bottom=True)


def fur(seed, w, h):
    """Grey fur on the boards: a low mound of threads, each a stroke from dark to light, longest in the middle, a fruiting bead on some."""
    s = Sheet(w, h + 4, seed)
    r = s.r
    for layer in range(3):
        for x in range(1, w - 1):
            u = 1 - abs(x - w / 2.0) / (w / 2.0)
            n = int((h * u ** 0.6) * r.uniform(0.45, 1.0) * (1.0 - 0.24 * layer))
            lean = (x - w / 2.0) / w * 3 + r.uniform(-0.6, 0.6)
            for j in range(n):
                t = j / float(max(1, n - 1))
                s.put(x + lean * t * t, h + 3 - j - (2 - layer) * 0.5, CHALK[min(4, int(t * 3.4) + (1 if layer else 0))])
            if n > h * 0.62 and r.random() < 0.22:
                s.put(x + lean, h + 3 - n, INK[0] if r.random() < 0.6 else CHALK[5])
    return s.crop(bottom=True)


def seep(seed, w, d, pal):
    """What has run out of the walls and lies on the floor: an uneven slick with a near and a far edge, a skin at the rim, light lying across it, bubbles that have not gone yet."""
    s = Sheet(w, d * 2 + 3, seed)
    r = s.r
    ph = [r.uniform(0, 6.28) for _ in range(3)]
    runs = [(0.0, 0.0, 0.62, 0.95)] + [(r.uniform(-0.7, 0.7), r.uniform(-0.2, 0.2), r.uniform(0.24, 0.42), r.uniform(0.4, 0.75)) for _ in range(4)]
    for y in range(s.h):
        for x in range(w):
            u, v = (x + 0.5) / w * 2 - 1, (y + 0.5) / s.h * 2 - 1
            f = max((1 - math.hypot((u - a) / p, (v - b) / q)) * q for a, b, p, q in runs) + 0.05 * math.sin(9 * u + ph[0]) + 0.03 * math.sin(17 * u + ph[1])
            if f <= 0:
                continue
            k = 0 if f < 0.10 else (3 if f < 0.18 and v < 0 else (1 if f < 0.42 else 2))
            if f > 0.2 and abs(v + 0.25) < 0.16 and math.sin(8 * u + ph[2]) > 0.35:
                k = 4
            s.put(x, y, pal[k][:3] + (235,))
    for _ in range(max(2, w // 14)):
        x, y, R = r.uniform(0.22, 0.78) * w, r.uniform(0.35, 0.7) * s.h, r.uniform(1.2, 2.4)
        if s.on(int(x), int(y)):
            s.ball(x, y, R, R * 0.8, pal)
    return s.crop()


def pool():
    """What a Rot Bloated leaves (scripts/rot_burst.gd): five cells of 120 x 24, the slick running out from under it; its middle on (60, 13)."""
    W, H, N = 120, 24, 5
    out = Image.new('RGBA', (W * N, H), (0, 0, 0, 0))
    for i, (w, d) in enumerate(((34, 3), (58, 5), (78, 7), (90, 8), (96, 8))):
        im = seep(2900, w, d, BILE)
        out.alpha_composite(im, (i * W + 60 - im.width // 2, 13 - im.height // 2))
    return out


def build():
    o = {}

    def add(name, kind, im):
        o[name] = {'kind': kind, 'pin': 'top' if kind == 'hang' else 'none', 'img': im}
    for i, (n, sp, ln, pal, w) in enumerate(((1, 2, 26, BILE, 1.3), (2, 9, 32, BILE, 1.4), (3, 17, 40, PLUM, 1.5), (4, 26, 50, BILE, 1.7), (6, 38, 62, BILE, 1.8), (5, 30, 46, PLUM, 1.6))):
        add('rot_hang_%d' % (i + 1), 'hang', hang(2100 + i, n, sp, ln, pal, w))
    for i, (w, h, n) in enumerate(((18, 16, 2), (26, 22, 3), (34, 30, 4), (46, 36, 6), (58, 44, 8), (40, 52, 7))):
        add('rot_bloom_%d' % (i + 1), 'bloom', bloom(2200 + i, w, h, n))
    for i, (w, h, f) in enumerate(((30, 34, 0), (40, 46, 1), (52, 58, 1), (62, 72, 2), (46, 80, 2))):
        add('rot_creeper_%d' % (i + 1), 'creeper', damp(2300 + i, w, h, f))
    for i, (w, h, p) in enumerate(((24, 10, BILE), (36, 13, BILE), (50, 17, PLUM), (64, 20, BILE))):
        add('rot_moss_%d' % (i + 1), 'moss', crust(2400 + i, w, h, p))
    for i, n in enumerate((2, 3)):
        add('rot_fungus_%d' % (i + 1), 'fungus', shelf(2500 + i, n))
    for i, (n, w) in enumerate(((3, 18), (5, 26), (7, 36))):
        add('rot_flower_%d' % (i + 1), 'flower', puffs(2600 + i, n, w))
    for i, (w, h) in enumerate(((14, 6), (22, 8), (32, 11))):
        add('rot_tuft_%d' % (i + 1), 'tuft', fur(2700 + i, w, h))
    for i, (w, d, p) in enumerate(((30, 3, BILE), (46, 4, BILE), (64, 5, PLUM), (84, 6, BILE))):
        add('rot_roots_%d' % (i + 1), 'roots', seep(2800 + i, w, d, p))
    return o


def main():
    os.makedirs(OUT, exist_ok=True)
    o, meta = build(), {}
    for n, d in o.items():
        d['img'].save(os.path.join(OUT, n + '.png'))
        meta[n] = {'kind': d['kind'], 'pin': d['pin'], 'w': d['img'].width, 'h': d['img'].height}
    with open(os.path.join(OUT, 'rot.json'), 'w') as fh:
        json.dump({'note': 'written by tools/art/rot.py: sprite -> kind / pin / size', 'sprites': meta}, fh, indent=1, sort_keys=True)
    pool().save(os.path.join(OUT, 'pool.png'))
    sheet, x, y, row = Image.new('RGBA', (1500, 1500), (120, 108, 84, 255)), 8, 8, 0
    for n, d in o.items():
        im = d['img'].resize((d['img'].width * 4, d['img'].height * 4), Image.NEAREST)
        if x + im.width > 1490:
            x, y, row = 8, y + row + 10, 0
        sheet.alpha_composite(im, (x, y))
        x, row = x + im.width + 12, max(row, im.height)
    sheet.crop((0, 0, 1500, y + row + 8)).save(os.path.join(ROOT, 'docs', 'art_reference', 'rot.png'))
    print('wrote %d sprites -> %s' % (len(meta), OUT))


if __name__ == '__main__':
    main()

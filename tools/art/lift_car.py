#!/usr/bin/env python3
"""THE LIFT CAR (round 59; it was a dozen plain rectangles drawn in code). Two pictures for scripts/elevator_car.gd:
  assets/rooms/lift_car.png       192 x 160, the inside of the car seen from the front, with the DOORWAY CUT OUT (x 42..149, y 45..140): what stands behind it (the floor's own corridor, the door panels) is drawn first
  assets/rooms/lift_door.png       54 x 96, one door panel (the other is the same picture mirrored); it slides away BEHIND the car's wall
Its own light: one tube in the ceiling, so the walls are bright under it and go dark toward the corners and the floor.   python3 tools/art/lift_car.py"""
import math
import os
import random
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'rooms')
W, H = 192, 160
SIDE, CEIL, FLOOR = 17, 14, 144                    # the side walls' width, the ceiling's rows, the first floor row
DOOR = (42, 45, 150, 141)                          # the opening
STEEL = (118, 124, 134)
LAMP = (255, 240, 190)


def shade(c, k, warm=0.0):
    r, g, b = (v * k for v in c)
    return (int(max(0, min(255, r + 26 * warm))), int(max(0, min(255, g + 18 * warm))), int(max(0, min(255, b + 2 * warm))), 255)


def step(v, n=18):
    return round(v * n) / n                         # a few hard tones, like the rest of the building


def car():
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    px = im.load()
    rng = random.Random(3059)
    grain = [rng.uniform(-0.035, 0.035) for _ in range(W)]
    sgrain = [rng.uniform(-0.03, 0.03) for _ in range(H)]

    def lit(x, y):                                  # the tube's light on the back wall
        d = math.hypot((x - 96) / 84.0, (y - 12) / 150.0)
        return max(0.0, 1.0 - d)
    for y in range(H):
        for x in range(W):
            # the ceiling and the floor are cut on the slant by the side walls
            left = SIDE * 1.0
            edge = min(x, W - 1 - x)
            on_side = edge < left
            top = CEIL * (edge / left if on_side else 1.0)
            foot = H - (H - FLOOR) * (edge / left if on_side else 1.0)
            if y < top:                              # ceiling: a dropped tray, dark, lit round the tube
                k = 0.34 + 0.30 * max(0.0, 1.0 - abs(x - 96) / 62.0) * (y / float(CEIL))
                px[x, y] = shade(STEEL, step(k), 0.3 * k)
            elif y >= foot:                           # floor: chequer plate
                v = (y - foot) / max(1.0, H - foot)
                k = 0.30 + 0.16 * max(0.0, 1.0 - abs(x - 96) / 90.0) - 0.10 * v
                cx, cy = (x + (y // 4) * 3) % 8, y % 4
                if cy == 1 and cx in (1, 2, 3):
                    k += 0.11
                elif cy == 2 and cx in (2, 3, 4):
                    k -= 0.08
                px[x, y] = shade(STEEL, step(k, 28), 0.2 * k)
            elif on_side:                              # a side wall going away from us: darker, darkest at the corner it makes with the back wall
                u = edge / left
                k = 0.34 + 0.12 * (1.0 - y / float(H)) - 0.12 * u ** 3 + sgrain[y] * 0.5
                if edge in (5, 11):
                    k -= 0.10
                elif edge in (6, 12):
                    k += 0.05
                px[x, y] = shade(STEEL, step(k))
            else:                                      # the back wall: brushed upright, in panels
                k = 0.40 + 0.44 * lit(x, y) + grain[x]
                e = min(x - SIDE, W - SIDE - 1 - x)
                k *= 0.74 + 0.26 * min(1.0, e / 14.0)                     # the corner
                k *= 0.62 + 0.38 * min(1.0, (y - CEIL) / 9.0)             # under the ceiling tray
                k *= 0.80 + 0.20 * min(1.0, (FLOOR - 1 - y) / 14.0)       # down at the floor
                px[x, y] = shade(STEEL, step(k, 30), 0.55 * lit(x, y))

    def rect(x0, y0, x1, y1, f):
        for y in range(y0, y1):
            for x in range(x0, x1):
                p = px[x, y]
                px[x, y] = f(x, y, p)

    def mul(k):
        return lambda x, y, p: (int(min(255, p[0] * k)), int(min(255, p[1] * k)), int(min(255, p[2] * k)), 255)
    # the tube behind its diffuser, and its frame
    rect(62, 3, 130, 11, mul(0.45))
    for y in range(4, 10):
        for x in range(64, 128):
            f = 1.0 if y in (6, 7) else 0.86
            if x % 16 == 0:
                f *= 0.80
            px[x, y] = shade(LAMP, f)
    rect(62, 11, 130, 12, mul(1.5))
    # panel seams with a lit lip, and their screws
    for sx in (34, 157):
        rect(sx, CEIL, sx + 1, FLOOR, mul(0.55))
        rect(sx + 1, CEIL, sx + 2, FLOOR, mul(1.18))
    for sx in (21, 30, 161, 170):
        for sy in (22, 134):
            px[sx, sy] = shade(STEEL, 1.05)
            px[sx + 1, sy + 1] = shade(STEEL, 0.28)
    # the kick plate, scuffed
    rect(SIDE, 128, W - SIDE, 129, mul(1.35))
    rect(SIDE, 129, W - SIDE, 130, mul(0.62))
    for _ in range(26):
        x, y, n = rng.choice((rng.randint(19, 38), rng.randint(152, 170))), rng.randint(131, 141), rng.randint(1, 4)
        rect(x, y, min(W - SIDE, x + n), y + 1, mul(rng.choice((0.7, 0.8, 1.2))))
    # the door frame: a proud steel surround, lit on its left and top, its shadow on the wall to the right and below the head
    x0, y0, x1, y1 = DOOR
    rect(x0 - 5, y0 - 5, x1 + 8, y0 - 1, mul(0.85))
    rect(x1 + 4, y0 - 2, x1 + 8, FLOOR, lambda x, y, p: mul(0.60 + 0.09 * (x - x1 - 4))(x, y, p))
    for i in range(4):
        k = (1.02, 0.80, 0.66, 0.36)[i]
        for y in range(y0 - 4 + i, FLOOR):
            px[x0 - 4 + i, y] = shade(STEEL, k * (1.0 - 0.30 * (y - y0) / 100.0), 0.1)
            px[x1 + 3 - i, y] = shade(STEEL, (0.44, 0.70, 0.60, 0.30)[i] * (1.0 - 0.30 * (y - y0) / 100.0))
        for x in range(x0 - 4 + i, x1 + 4 - i):
            px[x, y0 - 4 + i] = shade(STEEL, (1.16, 0.90, 0.74, 0.30)[i], 0.2)
    # the sill the doors run in
    for y in range(y1, FLOOR):
        for x in range(x0 - 1, x1 + 1):
            px[x, y] = shade(STEEL, (0.80, 0.26, 0.52)[y - y1])
    # the lintel plate over the doors: brass, engraved
    for y in range(24, 35):
        for x in range(70, 122):
            e = x in (70, 121) or y in (24, 34)
            px[x, y] = shade((176, 140, 74), 0.55 if (y == 34 or x == 121) else (1.12 if e else 0.86 - 0.012 * (y - 24)))
    rect(71, 35, 123, 37, mul(0.62))
    F = {'M': ('101', '111', '111', '101', '101'), 'A': ('010', '101', '111', '101', '101'), 'X': ('101', '101', '010', '101', '101'), '8': ('111', '101', '111', '101', '111'),
         'P': ('110', '101', '110', '100', '100'), 'E': ('111', '100', '110', '100', '111'), 'R': ('110', '101', '110', '101', '101'), 'S': ('011', '100', '010', '001', '110'), 'O': ('010', '101', '101', '101', '010'), 'N': ('110', '101', '101', '101', '101'), ' ': ('000',) * 5}
    tx = 73
    for ch in 'MAX 8 PERSONS':
        for r, row in enumerate(F[ch]):
            for q, on in enumerate(row):
                if on == '1' and tx + q < 121:
                    px[tx + q, 27 + r] = (58, 40, 22, 255)
        tx += 2 if ch == ' ' else 4
    # the button plate, right of the doors: two rows of worn brass buttons, one of them lit
    for y in range(66, 112):
        for x in range(159, 172):
            e = 1.10 if (x == 159 or y == 66) else (0.40 if (x == 171 or y == 111) else 0.72)
            px[x, y] = shade((150, 154, 160), e * (1.0 - 0.25 * (y - 66) / 46.0))
    rect(172, 68, 174, 113, mul(0.62))
    rect(161, 112, 174, 114, mul(0.62))
    for r in range(8):
        for q in range(2):
            bx, by = 162 + q * 5, 70 + r * 5
            on = (r, q) == (5, 1)
            c = (255, 214, 120) if on else (184, 150, 86)
            for dy in range(3):
                for dx in range(3):
                    px[bx + dx, by + dy] = shade(c, 1.1 if on else (1.1 if dx + dy < 2 else (0.5 if dx + dy > 2 else 0.8)))
    # the handrails either side of the doors: a round bar on two brackets, with its shadow
    for a, b in ((19, 36), (155, 173)):
        if a > 100:
            continue
        for x in range(a, b):
            for i, k in enumerate((1.25, 0.95, 0.60)):
                px[x, 92 + i] = shade(STEEL, k, 0.1)
            for i in range(3):
                px[x, 96 + i] = mul(0.70 + 0.08 * i)(x, 96 + i, px[x, 96 + i])
        for bx in (a + 2, b - 4):
            for y in range(95, 99):
                px[bx, y] = shade(STEEL, 0.75)
                px[bx + 1, y] = shade(STEEL, 0.35)
    # the doorway itself
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = (0, 0, 0, 0)
    return im


def door():
    w, h = 54, 96
    im = Image.new('RGBA', (w, h))
    px = im.load()
    rng = random.Random(959)
    grain = [rng.uniform(-0.04, 0.04) for _ in range(w)]
    for y in range(h):
        for x in range(w):
            k = 0.62 - 0.24 * (y / float(h)) + 0.10 * (1.0 - abs(x - 34) / 34.0) + grain[x]
            k *= 0.58 + 0.42 * min(1.0, y / 8.0)                         # the head of the frame shades it
            if 7 <= x < 47 and 10 <= y < 70:                                # one long pressed panel
                e = min(x - 7, 46 - x, y - 10, 69 - y)
                if e == 0:
                    k *= 0.60 if (x == 7 or y == 10) else 1.28
                else:
                    k *= 0.94
            if y >= 76:
                k *= 1.08
                if y == 76:
                    k *= 1.25
            if y == 75:
                k *= 0.62
            if x >= w - 2:
                k *= 0.42 if x == w - 1 else 0.78                           # the meeting edge: a rubber lip
            if x == 0:
                k *= 0.7
            px[x, y] = shade(STEEL, step(k, 30), 0.10)
    for _ in range(18):                                                     # scuffs and scratches
        x, y, n = rng.randint(3, 44), rng.choice((rng.randint(30, 66), rng.randint(78, 93))), rng.randint(2, 6)
        k = rng.choice((0.78, 1.20))
        for i in range(n):
            p = px[min(w - 3, x + i), min(h - 1, y + i // 3)]
            px[min(w - 3, x + i), min(h - 1, y + i // 3)] = tuple(int(min(255, v * k)) for v in p[:3]) + (255,)
    return im


if __name__ == '__main__':
    car().save(os.path.join(OUT, 'lift_car.png'))
    door().save(os.path.join(OUT, 'lift_door.png'))

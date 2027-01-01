"""The merchant (rounds 86-87): what is seen between the open doors of the jammed lift, the man himself and the case he trades out of. Before this it was a black rectangle, a brown bar on two legs and two
flat squares. The car is in the lift car's own steel (tools/art/lift_car.py); the stall is an open suitcase on a plain table,
and he is Pixel Lab's drawing in the cast's own style, as big as anybody else, given eyes that follow, a breath and a blink here.

    python3 tools/art/merchant_stall.py            writes assets/corridor/merchant_car.png, merchant_man.png and merchant_stall.png
    python3 tools/art/merchant_stall.py --check    fails when what is on disk is not what this draws
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path[:0] = [HERE]
import lift_car                                                          # noqa: E402
import propkit as P                                                      # noqa: E402
from corridor_props3d import box3d, rod                                  # noqa: E402
from pixlib import Canvas, hexc                                          # noqa: E402

OUT = os.path.join(ROOT, 'assets', 'corridor')
CAR_W, CAR_H = 58, 83                                                    # the opening between the door frames
BACK = (5, 7, 9)                                                         # the back wall's inset: each side, the ceiling, the floor
RAIL = 42
STAND = 79                                                               # the row he stands on
W, H = 42, 42
MAN_W, MAN_H = 30, 54
LOOKS = (-1, 0, 1)                                                       # where his eyes are: merchant_man.png is these three, then the same three breathed in, then a blink


def car():
    """The inside of the lift seen from the corridor, in the lift car's own steel (lift_car.STEEL), with the DEPTH of a car: the side walls, the ceiling and the chequer-plate floor run back to a wall
    that is smaller than the doorway, so what stands at the back of it stands at the back of it. One failing tube in the ceiling; the doorway's own shadow falls just inside."""
    im = Image.new('RGBA', (CAR_W, CAR_H))
    px = im.load()
    for y in range(CAR_H):
        for x in range(CAR_W):
            l, r, t, b = x / BACK[0], (CAR_W - 1 - x) / BACK[0], y / BACK[1], (CAR_H - 1 - y) / BACK[2]      # how far in from each edge, 1.0 = the back wall
            d = min(l, r, t, b)
            warm = 0.0
            if d >= 1.0:                                                 # the back wall
                e = abs(x - CAR_W / 2 + 0.5) / (CAR_W / 2 - BACK[0])
                v = 0.62 - 0.20 * e ** 2 - 0.30 * (y - BACK[1]) / CAR_H + 0.025 * ((x * 7) % 3 - 1)
                warm = max(0.0, 0.6 - y / 55.0) * (1 - e)
                v += {0: -0.14, 1: 0.09}.get((x - BACK[0]) % 14, 0.0)
                if 0 <= y - RAIL < 3:
                    v += (0.22, 0.02, -0.16)[y - RAIL]
            elif d == t:                                                 # the ceiling, its tube half-way back
                v, warm = 0.20 + 0.14 * t, 0.1
                if 0.35 <= t <= 0.75 and abs(x - CAR_W / 2 + 0.5) < 9 + 2 * (1 - t):
                    v, warm = 1.5, 0.9
            elif d == b:                                                 # the floor: the plate's squares narrow as they go back
                u = (x - CAR_W / 2 + 0.5) / (CAR_W / 2 - BACK[0] * b)
                v = 0.20 + 0.20 * b - 0.05 * ((int((u + 1) * 5) + int(b ** 0.7 * 5)) % 2)
                if b > 0.9:
                    v -= 0.08
            else:                                                        # the side walls, darker the nearer the door
                v = 0.16 + 0.17 * d - (0.03 if d == r else 0.0)
                if d > 0.86:
                    v -= 0.05                                            # the corner
                ry = RAIL + (1 - d) * 5
                if ry <= y < ry + 2:
                    v += 0.14
            px[x, y] = lift_car.shade(lift_car.STEEL, lift_car.step(max(0.08, v), 24), warm)
    # what he and his crates stand on is darker under them
    for y in range(CAR_H):
        for x in range(CAR_W):
            k = ((x - CAR_W / 2) / 21.0) ** 2 + ((y - (STAND + 1)) / 3.2) ** 2
            if k < 1.0:
                r, g, b_, a = px[x, y]
                f = 0.55 if k < 0.6 else 0.75
                px[x, y] = (int(r * f), int(g * f), int(b_ * f), a)
    return im


def stall():
    """An open suitcase on a plain table: what he can shut and carry off in a hurry. The lid stands up behind the goods with things strapped inside it."""
    c = Canvas(W, H)
    hide, lining, strap = P.tones(hexc('8a6238'), 5), P.tones(hexc('3c5a5c'), 5), hexc('c09a5a')
    wood = P.tones(hexc('8a6844'), 5)                                    # the table: a board and four thin legs, and nothing else
    for x, t in ((6, 0), (34, 0), (2, 2), (37, 2)):
        foot = H - 3 if t == 0 else H - 1                                # (the far pair stands further back)
        c.vline(x, 26, foot, wood[t + 1]); c.vline(x + 1, 26, foot, wood[t])
    c.rect(0, 23, 40, 25, wood[2])
    c.hline(0, 40, 23, wood[4]); c.hline(0, 40, 25, wood[1]); c.hline(1, 39, 26, wood[0])
    c.rect(4, 2, 36, 14, hide[1])                                        # the lid: its leather edge...
    c.hline(5, 35, 2, hide[4]); c.vline(4, 3, 14, hide[3])
    c.rect(6, 4, 34, 13, lining[1])                                      # ...and its lining, darker at the top where the edge shades it
    c.hline(6, 34, 4, lining[0])
    for x in range(8, 34, 5):
        c.vline(x, 5, 13, lining[2])
    c.hline(6, 34, 7, strap)                                             # a strap along it, and what hangs from it: watches, a knife, a torch, a key
    for x, kind in ((9, 'watch'), (14, 'knife'), (20, 'torch'), (26, 'key'), (31, 'watch')):
        if kind == 'watch':
            c.vline(x, 6, 12, hexc('5a3a28')); c.rect(x - 1, 8, x + 1, 10, hexc('d8b45a')); c.put(x, 9, hexc('f4f0e0'))
        elif kind == 'knife':
            c.vline(x, 5, 7, hexc('3a2a22')); c.rect(x, 8, x + 1, 11, hexc('c8ced4')); c.put(x, 12, hexc('c8ced4')); c.vline(x + 1, 8, 10, hexc('8a929a'))
        elif kind == 'torch':
            c.rect(x - 1, 6, x + 1, 11, hexc('b04438')); c.vline(x + 1, 6, 11, hexc('7c2c26')); c.hline(x - 1, x + 1, 12, hexc('f0e4b0'))
        else:
            c.rect(x - 1, 6, x + 1, 7, hexc('d8b45a')); c.vline(x, 8, 12, hexc('b8923e')); c.put(x + 1, 11, hexc('b8923e'))
    for x in (6, 8, 10):                                                 # his hand over the edge of it
        c.vline(x, 1, 4, hexc('d8ac86')); c.put(x, 3, hexc('3f4a4c')); c.put(x, 4, hexc('3f4a4c')); c.vline(x + 1, 1, 3, hexc('7a5a44'))
    box3d(c, 2, 36, 18, 22, 3, hexc('8a6238'), top_col=hexc('35504f'))   # the case itself: a shallow tray of the same leather
    for x in (2, 35):
        c.rect(x, 19, x + 1, 22, hexc('c8a050'))                         # brass corners
    for x in (10, 26):
        c.rect(x, 19, x + 1, 20, hexc('d8c080'))                         # the catches
    for i, col in enumerate(('a8acb0', 'b87a4a', '8a9a6a')):             # goods standing in it: tins...
        P.cyl(c, 6.5 + i * 4.0, 13, 17, 1.6, hexc(col), ry=0.7, cap=True, cap_col=hexc('d0d4d8'))
    box3d(c, 17, 23, 14, 17, 2, hexc('d8d4c8'))                          # ...a first-aid box...
    c.put(20, 15, hexc('b83a34')); c.hline(19, 21, 16, hexc('b83a34')); c.put(20, 17, hexc('b83a34'))
    P.cyl(c, 27.0, 13, 17, 1.4, hexc('6a4a2a'), gloss=True); P.cyl(c, 27.0, 10, 13, 0.7, hexc('5a3e24'))    # ...a brown bottle...
    box3d(c, 30, 34, 15, 17, 2, hexc('c89a3e'))                          # ...a box of rounds
    return c.img


# Him: drawn by Pixel Lab in the cast's own style (tools/pixellab/merchant_order.py; owner: "Do the merchant in pixellab please"), his eyes, his breath and his blink put in here
MAN_ART = os.path.join(ROOT, 'docs', 'art_reference', 'merchant_pixellab.png')
WAIST = 41                                                               # what is above this row of the drawing rises with a breath


def man(look=0, breath=0, blink=False):
    """One frame of him. A breath lifts everything above the waist by a pixel; his eyes go to whoever is at the table."""
    src = Image.open(MAN_ART).convert('RGBA')
    l, t, r, b = src.getbbox()
    px = src.load()
    eyes = [(x, y) for y in range(t, t + 16) for x in range(l, r) if px[x, y][3] and max(px[x, y][:3]) < 14]
    assert len(eyes) == 8, 'his two square eyes: %r' % (eyes,)
    lid = px[eyes[0][0] - 1, eyes[0][1]]
    for x, y in eyes:
        px[x, y] = lid
    for x, y in eyes:
        if blink:
            if y == max(e[1] for e in eyes):
                px[x, y] = tuple(int(v * 0.62) for v in lid[:3]) + (255,)
        else:
            px[x + look, y] = (0, 0, 0, 255)
    out = Image.new('RGBA', (MAN_W, MAN_H))
    fig = src.crop((l, t, r, b))
    out.paste(fig, ((MAN_W - fig.width) // 2, MAN_H - fig.height))
    if breath:
        top = MAN_H - fig.height
        up = out.crop((0, top, MAN_W, WAIST))
        out.paste(up, (0, top - 1))
    return out


def men():
    """Every frame of him in one strip."""
    sheet = Image.new('RGBA', (MAN_W * 7, MAN_H))
    for i, a in enumerate([(l, b, False) for b in (0, 1) for l in LOOKS] + [(0, 0, True)]):
        sheet.paste(man(*a), (i * MAN_W, 0))
    return sheet


def main():
    bad = 0
    for name, im in (('merchant_car.png', car()), ('merchant_man.png', men()), ('merchant_stall.png', stall())):
        path = os.path.join(OUT, name)
        if '--check' in sys.argv:
            same = os.path.exists(path) and np.array_equal(np.asarray(Image.open(path).convert('RGBA')), np.asarray(im))
            bad += not same
            if not same:
                print('STALE', name, '- run: python3 tools/art/merchant_stall.py')
        else:
            im.save(path)
    print('merchant stall: %s' % ('STALE' if bad else 'ok'))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())

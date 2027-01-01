"""ALEX'S CLOTHES: what was offered (owner, 2027-01-01: "the jacket needs appropriate shading. Also maybe a different colour, or just remove the jacket and give him a t shirt so he doesn't look too much like a
black version of joe"). A drawing to choose from, used by nothing in the game. `python3 tools/art/alex_looks.py out.png`"""
import os
import sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'pixellab')]
from PIL import Image  # noqa: E402
import back_look as B  # noqa: E402
import cast_grips as H  # noqa: E402

SKIN = {'a': '8c5a44', 'b': 'a87a5c', 'c': '6c4232', 't': '4e5366', 'w': '3b3f4f', 'j': '3b3f4f', 'k': '4e5366'}
MUSTARD = {'L': 'e2b04e', 'T': 'c8923a', 'D': '9c6c2c', 'K': '6e4a22'}
TEAL = {'L': '6c9ca6', 'T': '4a7a86', 'D': '36596a', 'K': '263f4e'}
TEE = {'south-east': (23, '''
......TDcccDT......
.....LTTDDDTTT.....
...LLTTTTTTTTTDD...
..LLTDTTTTTTTTDDK..
..LTTDTTTTTTTTDDK..
..LTTDTTTTTTTTDDK..
..LTTDTTTTTTTTDDK..
..LTTDTTTTTTTTDDK..
..DDDDLTTTTTTTDKK..
..aacDLTTTTTTTDcc..
..aacDLTTTTTTTDcc..
..aacDTTTTTTTTDcc..
..aacDTTTTTTTTDcc..
..aacDTTTTTTTTDcc..
..aaaDTTTTTTTTDcc..
..aaaDTTTTTTTTD....
..cacDTTTTTTTTD....
...c.DTTTTTTTTD....
.....DDDDDDDDDK....
.....tttwwwwww.....
.....tttwwwwww.....'''), 'north-east': (22, '''
....KDDDDDDK......
...DTTTTTTTTLL....
..KDTTTTTTTDTLL...
.KKDTTTTTTTDTTL...
.KKDTTTTTTTDTTL...
.KKDTTTTTTTDTTL...
.KKDTTTTTTTDTTL...
.KKDTTTTTTTDTTTL..
.KKDTTTTTTTDDDDD..
.ccDTTTTTTTTDaaa..
.ccDTTTTTTTTDcaa..
.ccDTTTTTTTTDcaaa.
.ccDTTTTTTTTDDcaa.
.ccDTTTTTTTTDDcaaa
.ccDTTTTTTTTDD.caa
.ccDTTTTTTTTDD..c.
...DTTTTTTTTDD....
...DTTTTTTTTDD....
...DTTTTTTTTDD....
...KDDDDDDDDDK....
...jjjjjjjkkk.....''')}
JACKET = {'8a7058': 'c8923a', '695442': '9c6c2c', '48392e': '6e4a22', 'bca184': 'f0cc7c', 'a0856a': 'e2b04e', '7c6550': '9c6c2c', 'a98e70': 'e2b04e',      # the jacket, mustard
          '3a5564': 'c9c3b4', '507386': 'e9e4d6', '6c93a6': 'f6f2e8', '283c48': '8f8a7e', '8c4e30': 'e9e4d6', 'd89a5c': 'e9e4d6', 'bc6f40': 'e9e4d6'}   # the shirt, off-white


def base(d):
    f = H.still('alex_before', d)
    return (B.better(f, 'alex') if d == 'north-east' else f), f.getbbox()


def tee(d, cloth):
    f, b = base(d); f = f.copy(); px = f.load(); y0, rows = TEE[d]; rows = rows.strip('\n').split('\n'); ink = {**SKIN, **cloth}
    for y in range(y0, y0 + len(rows)):
        for x in range(f.width): px[x, y] = (0, 0, 0, 0)
    for y, r in enumerate(rows):
        for x, k in enumerate(r):
            if k != '.': px[b[0] + x, y0 + y] = B._rgb(ink[k]) + (255,)
    return f


def jacket(d):
    f, b = base(d); f = f.copy(); px = f.load()
    for y in range(22, 43):
        for x in range(f.width):
            k = '%02x%02x%02x' % px[x, y][:3]
            if px[x, y][3] and k in JACKET: px[x, y] = B._rgb(JACKET[k]) + (255,)
    if d == 'north-east':                                                    # the back is not one flat tone: lit across the shoulders, in shade down the far side and under the near arm
        x0 = b[0]
        for x, y, k in [(x, 23, 'L') for x in range(4, 10)] + [(3, y, 'D') for y in range(27, 38)] + [(10, y, 'D') for y in range(30, 38)] + [(12, 24, 'L'), (13, 25, 'L'), (13, 26, 'L')]:
            px[x0 + x, y] = B._rgb(MUSTARD[k]) + (255,)
    return f


def main(out):
    looks = [lambda d: base(d)[0], jacket, lambda d: tee(d, MUSTARD), lambda d: tee(d, TEAL)]
    W = Image.new('RGBA', (5 * 290, 1230), (90, 92, 96, 255))
    for r, d in enumerate(('south-east', 'north-east')):
        for i, f in enumerate([H.still('joe', d)] + [k(d) for k in looks]):
            b = f.getbbox(); m = f.crop((b[0], b[3] - 49, b[2], b[3])); W.alpha_composite(m.resize((m.width * 12, m.height * 12), 0), (i * 290 + 30, r * 610 + 20))
    W.save(out)


if __name__ == '__main__': main(sys.argv[1])

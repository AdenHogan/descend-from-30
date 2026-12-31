"""WHAT SOMEBODY DROPPED: the things lying on the floor of a flat that was broken into, or beside one of the dead (tools/art/nest.py, corridor_decals.py).

Round 59: they were a few blocks of one colour, drawn small and doubled (a handbag was a brown rectangle, a knife two bars), in rooms where everything else has a lit top, a shaded side and a shadow. Each is drawn here
once, at the game's own scale (a grown person lying down is 72 px long: a kitchen knife is 14, a golf club 40), lit from above so that it may be turned the other way round without its light being wrong. What the rest of
the game already draws is used, not drawn again: the shoes are the corridors' (corridor_props.shoe_side), the hammer and what rolls out of a handbag the painted rooms' (props3d).

Every function draws on a see-through canvas with the thing's left end at x, its lowest row on `base`, lying toward the right; `dropped()` hands back the finished picture, turned toward `s`.

    python3 tools/art/dropped.py <out.png>        # a sheet of all of them beside one of the residents, for looking at
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image

import props3d
from corridor_props import shoe_side
from pixlib import Canvas, hexc, mix, shade

BLOOD = hexc('700c0e')
STEEL, WOOD, PALE = hexc('a4aab0'), hexc('8a5c36'), hexc('c49a64')
LEATHERS = (hexc('7a4530'), hexc('3c3a44'), hexc('94754e'))
SHOES = (('brogue', hexc('3a322e')), ('brogue', hexc('6e4a30')), ('trainer', hexc('9a4440')), ('trainer', hexc('b8b4aa')))


def _bar(c, x0, x1, y, col, tones):
    """A round bar along the floor: one row a tone, top to bottom from row y, its ends a shade darker."""
    for (k, t) in enumerate(tones):
        for x in range(x0, x1 + 1):
            c.put(x, y + k, shade(col, t * (0.84 if x in (x0, x1) and len(tones) > 2 else 1.0)))


def _bloody(c, cells, k=0.72):
    """Blood on what is already drawn there: it takes the shape and most of the light of the thing."""
    px = c.img.load()
    for (x, y) in cells:
        if 0 <= x < c.w and 0 <= y < c.h and px[x, y][3] == 255:
            px[x, y] = mix(px[x, y], shade(BLOOD, 0.7 + 0.6 * sum(px[x, y][:3]) / 765.0), k)


def handbag(c, x, base, leather):
    """A handbag fallen on its back with its mouth open toward the right and the handle flopped on the floor beyond it: we see its flap with the clasp, the end of the bag in shade, the dark inside. 27 wide."""
    P = {'L': shade(leather, 1.5), 'l': shade(leather, 1.26), 'f': shade(leather, 1.1), 'm': leather, 'n': shade(leather, 0.8), 't': shade(leather, 0.66), 'd': shade(leather, 0.5), 'D': shade(leather, 0.34),
         'i': hexc('1c1416'), 'I': hexc('3a2c2c'), 'h': shade(leather, 0.62), 'H': shade(leather, 1.12), 'b': hexc('e0bc66'), 'B': hexc('8a6a2a')}
    c.shadow(x + 10, base, 12, 1.8, 105)
    c.shadow(x + 23, base - 2, 5, 1.4, 70)
    props3d._stamp(c, x, base - 10, ('....LLLLLLLLLLLLLL.........',
                                     '..LlllllllnLllllllL........',
                                     '.LlffffffnLlffffffmI.HHHH..',
                                     '.LffffffnLffffffffmiHh..HH.',
                                     'LfffffffnbLffffffmmih....Hh',
                                     'LmmmmmmmnBmmmmmmmmtii.....h',
                                     'nnnnnnnnnnnnnnnnnnniI....Hh',
                                     'dtttttttttttttttttdiih..Hh.',
                                     'dtttttdttttttttttttiIhHHh..',
                                     '.dddddddddddddddddddD......',
                                     '..DDDDDDDDDDDDDDDDDD.......'), P)


def keys(c, x, base):
    """A bunch of keys: a split ring, a brass key, a steel one, a plastic tag. 12 wide."""
    P = {'g': hexc('aab0b8'), 'G': hexc('5c626c'), 'y': hexc('d8b054'), 'Y': hexc('8a6c28'), 'w': hexc('d4dae0'), 'W': hexc('727a86'), 'r': hexc('b8483e'), 'R': hexc('6e2420'), 'p': hexc('d88a78')}
    c.shadow(x + 6, base, 6, 1.2, 80)
    props3d._stamp(c, x, base - 5, ('...gg.......',
                                    '..g..gyyy.y.',
                                    'pr.G.GYyYyYy',
                                    'rRRgGww.....',
                                    'RR...wWwwWw.',
                                    '......W.....'), P)


def knife(c, x, base):
    """A kitchen knife: a black handle with its rivets, the blade with its lit flat and its bright edge. 14 long."""
    P = {'h': hexc('5a4e48'), 'k': hexc('2c2422'), 'v': hexc('b8b0a4'), 'd': hexc('171211'), 's': shade(STEEL, 0.62), 'w': shade(STEEL, 1.08), 'W': shade(STEEL, 1.38), 'e': shade(STEEL, 0.86)}
    c.shadow(x + 7, base, 7, 1.0, 75)
    props3d._stamp(c, x, base - 3, ('hhhhh.........',
                                    'kvkvksssssss..',
                                    'dddddwWWWwwwws',
                                    '.....eeeeees..'), P)
    _bloody(c, [(x + i, base - r) for (i, r) in ((8, 1), (9, 1), (10, 1), (11, 1), (12, 1), (13, 1), (10, 2), (11, 2), (9, 0), (10, 0))])


def rolling_pin(c, x, base):
    """A wooden rolling pin: the barrel round, a turned handle at each end. 22 long."""
    c.shadow(x + 11, base, 12, 1.3, 90)
    for a in (x, x + 18):
        _bar(c, a, a + 3, base - 4, shade(PALE, 0.82), (1.2, 0.92, 0.62))
    _bar(c, x + 4, x + 17, base - 5, PALE, (1.16, 1.34, 1.08, 0.86, 0.6))
    for i in (6, 9, 13):                                                            # the grain
        c.hline(x + i, x + i + 2, base - 3, shade(PALE, 0.96))
    _bloody(c, [(x + i, base - r) for (i, r) in ((12, 5), (13, 5), (14, 5), (13, 4), (14, 4), (15, 4), (14, 3), (15, 3), (16, 3), (15, 2), (13, 3))])


def golf_club(c, x, base):
    """An iron: a rubber grip, a thin steel shaft, the head lying on its face with the grooves in it. 40 long."""
    c.shadow(x + 17, base, 18, 0.9, 60)
    c.shadow(x + 36, base, 5, 1.3, 90)
    _bar(c, x, x + 8, base - 2, hexc('3a3a42'), (1.5, 0.7))
    for i in range(1, 8, 2):
        c.put(x + i, base - 2, hexc('2a2a30'))
    _bar(c, x + 9, x + 33, base - 2, STEEL, (1.3, 0.58))
    props3d._stamp(c, x + 32, base - 5, ('....ww..',
                                         '..wWWWs.',
                                         '.wWgWgWs',
                                         'wwgWgWss',
                                         's.wwwss.',
                                         '...sss..'), {'w': shade(STEEL, 1.08), 'W': shade(STEEL, 1.36), 'g': shade(STEEL, 0.84), 's': shade(STEEL, 0.52)})
    _bloody(c, [(x + i, base - r) for (i, r) in ((36, 4), (37, 4), (36, 3), (37, 3), (38, 3), (37, 2), (38, 2), (39, 2), (36, 2))])


def frying_pan(c, x, base):
    """A cast-iron frying pan, seen a little from above: the long handle, the rim lit, the black inside, its side below. 25 long."""
    iron = hexc('3e3e46')
    cx, cy = x + 17, base - 4
    c.shadow(x + 16, base, 11, 1.6, 105)
    _bar(c, x, x + 10, cy - 1, iron, (1.45, 0.72))
    c.put(x, cy - 1, shade(iron, 0.8)); c.put(x + 1, cy, hexc('121214'))               # the hole it hangs by
    for dy in (2, 1):                                                                   # its side
        c.ellipse(cx, cy + dy, 7, 3, shade(iron, 0.55 if dy == 2 else 0.8))
    c.ellipse(cx, cy, 7, 3, shade(iron, 1.7))
    c.ellipse(cx, cy, 6, 2, shade(iron, 0.62))
    for (i, r) in ((-4, 1), (-3, 1), (-2, 1), (-3, 0)):                                 # the light in the bottom of it
        c.put(cx + i, cy + r, shade(iron, 1.05))
    _bloody(c, [(cx + i, cy + r) for (i, r) in ((3, -2), (4, -2), (5, -1), (6, 0), (7, 0), (4, -1), (5, 0), (6, 1), (3, -1), (6, 2))])


def chair_leg(c, x, base):
    """A turned chair leg, snapped off: the foot, a ring, the square block, and the pale torn wood where it broke. 24 long."""
    c.shadow(x + 12, base, 12, 1.2, 85)
    _bar(c, x, x + 2, base - 3, WOOD, (1.2, 0.95, 0.6))
    _bar(c, x + 3, x + 11, base - 3, WOOD, (1.35, 0.8))
    c.vline(x + 12, base - 4, base, shade(WOOD, 1.1)); c.vline(x + 13, base - 4, base, shade(WOOD, 0.74))
    _bar(c, x + 14, x + 20, base - 4, WOOD, (1.42, 1.12, 0.92, 0.62))
    for (i, r) in ((21, 4), (22, 4), (21, 3), (22, 3), (23, 3), (21, 2), (21, 1), (22, 1)):
        c.put(x + i, base - r, shade(PALE, 1.12 if r > 2 else 0.8))
    _bloody(c, [(x + i, base - r) for (i, r) in ((16, 4), (17, 4), (18, 4), (17, 3), (18, 3), (19, 3), (18, 2), (19, 2), (20, 3), (21, 3))])


RAGS = (('....lLl..',
         '.lLlfmnl.',
         'lfnmfddmf',
         'tdtddttd.'),
        ('...lLLl....',
         '.lLfnmfll..',
         'lfmndfmnfLl',
         '.tdddtddmdt'),
        ('.....lLLl....',
         '..lLffnmfLl..',
         '.lfmndfmnnmfl',
         'lfmdd.fmddnmd',
         '.tdt..tdt.dt.'))


def rag(c, x, base, size, col, blood):
    """A torn piece of cloth where it fell, in a heap: `size` 0..2 (9, 11, 13 wide), its folds lit along their crests; `blood` = five numbers 0..1 that say how much of one end is soaked."""
    rows = RAGS[size]
    w, h = len(rows[0]), len(rows)
    c.shadow(x + w * 0.5, base, w * 0.5 + 1, 1.1, 80)
    props3d._stamp(c, x, base - h + 1, rows, {k: shade(col, t) for (k, t) in (('L', 1.5), ('l', 1.26), ('f', 1.06), ('m', 0.9), ('n', 0.74), ('d', 0.56), ('t', 0.42))})
    left = blood[0] < 0.5
    _bloody(c, [(x + (i if left else w - 1 - i), base - k) for i in range(5) for k in range(h) if i + k * 0.5 < 1.5 + 3.0 * blood[1 + k % 4]], 0.6)


def phone(c, x, base):
    """A phone on its back, its glass cracked. 9 wide."""
    P = {'e': hexc('7c828c'), 'E': hexc('3a3e48'), 'k': hexc('171b24'), 'K': hexc('2c3644'), 'c': hexc('a6b2bc')}
    c.shadow(x + 4, base, 5, 1.0, 85)
    props3d._stamp(c, x, base - 4, ('..eeeeee.',
                                    '.ekkKKkke',
                                    'ekkckKKke',
                                    'EkkkckkkE',
                                    '.EEEEEEE.'), P)


def spectacles(c, x, base):
    """A pair of glasses on their face, one arm folded and one up behind. 12 wide."""
    P = {'g': hexc('241e1a'), 'G': hexc('7a6858'), 'w': (176, 200, 204, 70), 'W': (228, 238, 236, 190)}      # (glass: the floor shows through)
    c.shadow(x + 5, base, 6, 0.9, 80)
    props3d._stamp(c, x, base - 4, ('.........GG.',
                                    '.ggg..gggG..',
                                    'gWwwgggWwwg.',
                                    'gwwwg.gwwwg.',
                                    '.ggg...ggg..'), P)


def slipper(c, x, base, col):
    """A house slipper, trodden down at the back, its lining showing. 12 wide."""
    P = {'L': shade(col, 1.5), 'l': shade(col, 1.2), 'm': col, 'n': shade(col, 0.76), 'd': shade(col, 0.52), 'i': hexc('cfc2ac'), 'I': hexc('8e806c'), 's': hexc('2a221e')}
    c.shadow(x + 6, base, 7, 1.1, 90)
    props3d._stamp(c, x, base - 4, ('.....mLLLl..',
                                    '....LLlllmm.',
                                    'iiiIlllmmmnd',
                                    'nmmmmmmmnndd',
                                    '.sssssssssss'), P)


WORN = {'trainer': lambda col: 2 if col[0] > col[1] + 40 else 3, 'shoe': lambda col: 0}        # which of shoe()'s four somebody has on (residents_dead: red trainers, pale ones, dark shoes)
SLIPPERS = (hexc('8c4a40'), hexc('4e5e80'), hexc('86684c'), hexc('5e7460'))

WEAPONS = {'knife': knife, 'hammer': lambda c, x, base: (props3d.hammer(c, x, base - 1),
                                                         _bloody(c, [(x + i, base - 1 - r) for (i, r) in ((12, 0), (13, 0), (14, 0), (12, 1), (13, 1), (14, 1), (15, 1), (13, 2), (12, 2))])),
           'pin': rolling_pin, 'club': golf_club, 'pan': frying_pan, 'leg': chair_leg}


def dropped(fn, s=1):
    """fn(canvas, x, base) as a picture of its own, turned toward s (1 right, -1 left): (picture, how far in from its near end the thing starts, the row it stands on) - its shadow reaches a little beyond both."""
    c = Canvas(w=80, h=40, bg=(0, 0, 0, 0), seed=1)
    fn(c, 8, 30)
    box = c.img.getchannel('A').getbbox()
    im = c.img.crop(box)
    return (im if s > 0 else im.transpose(Image.FLIP_LEFT_RIGHT)), 8 - box[0], 30 - box[1]


def weapon(kind, s=1):
    return dropped(WEAPONS[kind], s)


def shoe(k, s=1):
    style, col = SHOES[k]
    return dropped(lambda c, x, base: (c.shadow(x + 5, base, 6, 1.2, 90), shoe_side(c, x, base, style, col)), s)


def spilt_bag(k, jog, s=1):
    """The bag and what rolled out of it; jog = four 0 / 1 that nudge the things about."""
    def draw(c, x, base):
        handbag(c, x, base, LEATHERS[k])
        props3d.spilled(c, x + 27 + jog[0] + jog[1], base - 1 + jog[2] + jog[3])
    return dropped(draw, s)


def main(out):
    import nest
    c = Canvas(w=250, h=100, bg=(112, 96, 80, 255), seed=1)

    def lay(pic, x, base):
        im, _start, foot = pic
        c.img.alpha_composite(im, (x, base - foot))
    c.img.alpha_composite(nest._dead_sprite(random.Random(1), 0), (4, 10))
    for (i, k) in enumerate(LEATHERS):
        lay(spilt_bag(i, (0, 1, 1, 0), 1 if i != 1 else -1), 84 + i * 54, 28)
    for i in range(4):
        lay(shoe(i, 1 if i % 2 else -1), 4 + i * 16, 48)
    lay(dropped(keys), 72, 48); lay(dropped(keys, -1), 88, 48)
    x = 108
    for k in ('knife', 'hammer', 'pin', 'pan', 'leg'):
        lay(weapon(k), x, 48)
        x += weapon(k)[0].width + 6
    x = 4
    for k in ('club', 'knife', 'hammer', 'pin', 'pan', 'leg'):
        lay(weapon(k, -1), x, 66)
        x += weapon(k)[0].width + 6
    for i in range(6):
        lay(dropped(lambda cc, xx, b: rag(cc, xx, b, i % 3, nest.RAGS[i % 5], (i % 2 * 0.9, 0.3, 0.8, 0.5, 0.2))), 4 + i * 18, 84)
    x = 120
    for fn in (phone, spectacles) + tuple((lambda cc, xx, b, k=k: slipper(cc, xx, b, k)) for k in SLIPPERS):
        lay(dropped(fn), x, 84)
        x += 18
    c.img.convert('RGB').resize((c.w * 6, c.h * 6), Image.NEAREST).save(out)


if __name__ == '__main__':
    main(sys.argv[1])

#!/usr/bin/env python3
"""The pictures we post (LinkedIn, Instagram): the staged stills and the tower's three skies at whole-number sizes, with the game's logo and the studio's white circle laid on.
Run:  python3 docs/promo/make_posts.py <folder of raw stills>      (sword gun ceiling fire bat .png 336 x 189, p1 p2 p3 460 x 192, sky_1 sky_2 sky_3 1152 x 648)"""
import os, re, sys
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..', '..'); RAW = sys.argv[1]


def logo():
    """The logo as the opening shows it: the one black shape behind all the letters, the hand on it, the lettering on top (scripts/opening_exterior.gd: three layers about one centre)."""
    code = open(os.path.join(ROOT, 'scripts/opening_exterior.gd'), encoding='utf-8').read()
    at = lambda n: Image.open(os.path.join(ROOT, n)).convert('RGBA')
    hand, words, black = at('assets/logo/logo_layer_hand_dark.png'), at('assets/logo/logo_layer_text_dark.png'), at('assets/title/logo_backing.png')
    k = float(eval(re.search(r'const BLACK_SCALE := ([^#\n]+)', code)[1], {'LOGO_SCALE': (ls := float(re.search(r'const LOGO_SCALE := ([\d.]+)', code)[1]))})) / ls
    black = black.resize((round(black.width * k), round(black.height * k)), Image.LANCZOS)
    w, h = max(black.width, hand.width), max(black.height, hand.height); o = Image.new('RGBA', (w, h))
    for m in (black, hand, words): o.alpha_composite(m, ((w - m.width) // 2, (h - m.height) // 2))
    return o


DARK = logo()
DISC = Image.open(os.path.join(ROOT, 'docs/logo/studio/mammoth_disc_clear.png')).convert('RGBA')
raw = lambda n: Image.open(os.path.join(RAW, n + '.png')).convert('RGB')
big = lambda im, k: im.resize((im.width * k, im.height * k), Image.NEAREST)


def put(im, mark, h, x, y, shade=.0):
    """`mark` at height h; x, y: where its box goes, 0..1 of what is left, with a margin. `shade`: a soft dark behind it, for a busy ground."""
    m = mark.crop(mark.getbbox()); m = m.resize((round(m.width * h / m.height), h), Image.LANCZOS); g = round(im.height * .035)
    at = (round(g + (im.width - m.width - 2 * g) * x), round(g + (im.height - m.height - 2 * g) * y))
    if shade:
        s = Image.new('L', im.size, 0); s.paste(m.getchannel('A'), at); s = s.filter(ImageFilter.GaussianBlur(h * .09)).point(lambda v: min(255, int(v * shade)))
        im.paste((6, 5, 8), (0, 0), s)
    im.paste(m, at, m)


def save(im, name): im.save(os.path.join(HERE, name + '.jpg'), quality=95, subsampling=0); print(name, im.size)


STILLS = {'sword': (0, 1, 74), 'gun': (1, 0, 50), 'ceiling': (0, 0, 74), 'fire': (0, 0, 56), 'bat': (0, 0, 80)}          # logo's corner (x, y); the square's left edge
if __name__ == '__main__':
    for n, (x, y, left) in STILLS.items():
        im = big(raw(n), 8); put(im, DARK, 300, x, y); put(im, DISC, 170, 1 - x, y); save(im, n + '_wide')
        im = big(raw(n).crop((left, 0, left + 189, 189)), 11); put(im, DARK, 330, x, y); put(im, DISC, 180, 1 - x, y); save(im, n + '_square')
    for r, n in ((1, 'morning'), (2, 'afternoon'), (3, 'night')):
        a = raw('sky_%d' % r)
        if r == 3: a = a.point(lambda v: min(255, round(255 * (v / 255) ** .72)))                                        # (a phone in daylight shows nothing of the night otherwise)
        im = big(a, 2); put(im, DARK, 660, .5, 0); put(im, DISC, 190, 1, 1); save(im, 'tower_%s_wide' % n)
        im = big(a.crop((252, 0, 900, 648)), 3); put(im, DARK, 990, .5, 0); put(im, DISC, 230, 1, 1); save(im, 'tower_%s_square' % n)
    w = Image.new('RGB', (460, 576))
    for i in range(3): w.paste(raw('p%d' % (i + 1)), (0, i * 192))
    im = big(w, 4); put(im, DARK, 330, 0, 1); put(im, DISC, 190, 1, 1); save(im, 'three_floors_tall')

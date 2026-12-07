#!/usr/bin/env python3
"""THE GIFS OF A WALK TEST (owner 2026-12-07: "a gif for each walking animation to see it running live, then I can field that out to outside eyes").
Reads the `walk_00.png` ... `walk_08.png` frames that `walk_test.py` wrote for two walks (frame 0 is the standing sprite that was fed in, 1-8 the
walk) and writes, one scale for both, into OUT_DIR:

    joe_walk_SE.gif / joe_walk_E.gif   one GIF per walk, playing alone, with a plain caption, so each can be shared cold (frames 0-8: that loop closes best)
    walk_se_vs_e.gif                   the two side by side
    walk_se_vs_e_sheet.png             every frame of both, stacked

    python3 tools/pixellab/walk_gifs.py SE_DIR E_DIR OUT_DIR

It prints how many pixels change between neighbouring frames and across the loop point (a generated clip is not promised to loop, so the seam is the weak spot).
Spends nothing; never calls the service."""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

GREY = (96, 96, 104)
CROP = (14, 8, 50, 60)          # x0, y0, x1, y1 on the 64 x 64 canvas: the same window for both, so the scale and the feet row match
FEET = 57                       # the canvas row the feet stand on (the turn's convention)
MS = 110                        # one frame, in milliseconds


def font(size):
    for p in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf'):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def load(d):
    return [Image.open(os.path.join(d, 'walk_%02d.png' % i)).convert('RGBA') for i in range(9)]


def diff(a, b):
    pa, pb = a.load(), b.load()
    n = 0
    for y in range(a.height):
        for x in range(a.width):
            va, vb = pa[x, y], pb[x, y]
            if (va[3] >= 128) != (vb[3] >= 128) or (va[3] >= 128 and va[:3] != vb[:3]):
                n += 1
    return n


def save_gif(frames, path):
    pal = [f.convert('RGB').quantize(colors=64, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE) for f in frames]
    pal[0].save(path, save_all=True, append_images=pal[1:], duration=MS, loop=0, optimize=False, disposal=1)
    print('  %s  %s  %d frames  %d KB' % (os.path.basename(path), frames[0].size, len(frames), os.path.getsize(path) // 1024))


def single(frames, label, path, sc=10):
    cw, ch = (CROP[2] - CROP[0]) * sc, (CROP[3] - CROP[1]) * sc
    top = 44
    ground = top + (FEET - CROP[1] + 1) * sc
    seq = []
    for f in frames:                                              # 0..8: the standing frame included, because that loop closes best
        c = Image.new('RGBA', (cw, top + ch), GREY + (255,))
        d = ImageDraw.Draw(c)
        d.text((14, 12), label, fill=(240, 240, 240, 255), font=font(17))
        d.line([(0, ground), (cw, ground)], fill=(70, 70, 78, 255), width=2)
        c.alpha_composite(f.crop(CROP).resize((cw, ch), Image.NEAREST), (0, top))
        seq.append(c)
    save_gif(seq, path)


def side_by_side(se, e, path, sc=8):
    cw, ch = (CROP[2] - CROP[0]) * sc, (CROP[3] - CROP[1]) * sc
    pad, top = 24, 46
    w, h = pad * 3 + cw * 2, top + ch + pad
    f1, f2 = font(22), font(15)
    line = top + (FEET - CROP[1] + 1) * sc
    seq = []
    for i in range(1, 9):
        c = Image.new('RGBA', (w, h), GREY + (255,))
        d = ImageDraw.Draw(c)
        d.text((pad, 8), 'SE', fill=(255, 255, 255, 255), font=f1)
        d.text((pad + 44, 13), 'the 3/4 view the game plays', fill=(225, 225, 225, 255), font=f2)
        d.text((pad * 2 + cw, 8), 'E', fill=(255, 255, 255, 255), font=f1)
        d.text((pad * 2 + cw + 30, 13), 'the side profile', fill=(225, 225, 225, 255), font=f2)
        c.alpha_composite(se[i].crop(CROP).resize((cw, ch), Image.NEAREST), (pad, top))
        c.alpha_composite(e[i].crop(CROP).resize((cw, ch), Image.NEAREST), (pad * 2 + cw, top))
        d.line([(pad, line), (pad + cw, line)], fill=(255, 255, 255, 60), width=1)
        d.line([(pad * 2 + cw, line), (pad * 2 + cw * 2, line)], fill=(255, 255, 255, 60), width=1)
        seq.append(c)
    save_gif(seq, path)


def sheet(se, e, path, sc=5):
    cw, ch = (CROP[2] - CROP[0]) * sc, (CROP[3] - CROP[1]) * sc
    lab = 70
    f1, f2 = font(22), font(15)
    img = Image.new('RGBA', (lab + 9 * (cw + 6) + 6, 24 + 2 * (ch + 6) + 6), GREY + (255,))
    d = ImageDraw.Draw(img)
    for i in range(9):
        d.text((lab + i * (cw + 6) + cw // 2 - 4, 4), 'in' if i == 0 else str(i), fill=(255, 235, 140, 255), font=f2)
    for r, (name, fr) in enumerate((('SE', se), ('E', e))):
        d.text((8, 24 + r * (ch + 6) + ch // 2), name, fill=(255, 255, 255, 255), font=f1)
        for i in range(9):
            img.alpha_composite(fr[i].crop(CROP).resize((cw, ch), Image.NEAREST), (lab + i * (cw + 6), 24 + r * (ch + 6)))
    img.convert('RGB').save(path)
    print('  %s  %s' % (os.path.basename(path), img.size))


def main(argv):
    if len(argv) != 3:
        raise SystemExit(__doc__)
    se_dir, e_dir, out = argv
    os.makedirs(out, exist_ok=True)
    se, e = load(se_dir), load(e_dir)
    for name, fr in (('SE', se), ('E', e)):
        print(name, 'pixels that change between frames 1..8:', [diff(fr[i], fr[i + 1]) for i in range(1, 8)],
              '| loop 8->1:', diff(fr[8], fr[1]), '| 8->0 (the standing frame):', diff(fr[8], fr[0]), '| 0->1:', diff(fr[0], fr[1]))
    single(se, 'Joe  |  walking  |  3/4 view', os.path.join(out, 'joe_walk_SE.gif'))
    single(e, 'Joe  |  walking  |  side view', os.path.join(out, 'joe_walk_E.gif'))
    side_by_side(se, e, os.path.join(out, 'walk_se_vs_e.gif'))
    sheet(se, e, os.path.join(out, 'walk_se_vs_e_sheet.png'))
    print('DONE')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

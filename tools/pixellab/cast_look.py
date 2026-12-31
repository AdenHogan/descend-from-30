#!/usr/bin/env python3
"""LOOK at the takes that came back, every frame, before anybody else does (CLAUDE.md, consistency rule 11). Free: it reads the saved answers.

    python3 tools/pixellab/cast_look.py who out.png take [take ...]      one row a take, frames left to right, 4x"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art')]
import anim_assemble as AA  # noqa: E402
import cast_order as O  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

Z, W, H = 3, 62, 60


def main(who, out, *takes):
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    pic = Image.new('RGB', (W * Z * 9, (H * Z + 14) * len(takes)), (96, 96, 104)); pen = ImageDraw.Draw(pic)
    for y, t in enumerate(takes):
        p = os.path.join(O.OUT, who, t, 'response.json'); top = y * (H * Z + 14)
        if not os.path.exists(p):
            pen.text((4, top), t + ': NOT BACK', fill='red'); continue
        fr = [f.convert('RGBA') for f in AA.raw_frames(json.load(open(p, encoding='utf-8')))]
        pen.text((4, top), '%s  (%d frames)' % (t, len(fr)), fill='white')
        for x, f in enumerate(fr[:9]):
            a, b = (f.width - W) // 2, f.height - H - 2          # (the same window for every frame: a figure that slides or leaves its feet is seen to)
            g = f.crop((a, b, a + W, b + H)).resize((W * Z, H * Z), Image.NEAREST); pic.paste(g, (x * W * Z, top + 14), g)
    pic.save(out)


if __name__ == '__main__':
    main(*sys.argv[1:])

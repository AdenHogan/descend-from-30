#!/usr/bin/env python3
"""The moving pictures we post: each scene's frames (drawn by motion.gd.txt from motion.py.txt) as a looping GIF (LinkedIn) and the same as an MP4 (Instagram takes no GIFs), logo and white circle laid on.
Run:  python3 docs/promo/make_gifs.py <folder of scene folders> [scene ...]      (sword gun ceiling fire bat 336 x 189; p1 p2 p3 460 x 192 stacked into `floors`; 0.06 s a frame)"""
import glob, os, subprocess, sys
import numpy as np
from PIL import Image
sys.argv, ARGS = [sys.argv[0], ''], sys.argv[1:]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_posts import DARK, DISC, HERE, big, put

OUT = os.path.join(HERE, 'moving'); CORNER = {'sword': (0, 1), 'gun': (1, 1), 'ceiling': (0, 1), 'fire': (0, 0), 'bat': (0, 0), 'seam': (0, 0)}
CLOSE = {'gun': (18, (52, 88, 136, 135))}
load = lambda d: [Image.open(f).convert('RGB') for f in sorted(glob.glob(os.path.join(ARGS[0], d, '*.png')))]


def marks(size, spots):
    """The marks once, as a layer with its own see-through: every frame gets the very same pixels, so they never shimmer."""
    a, b = Image.new('RGB', size, (0, 0, 0)), Image.new('RGB', size, (255, 255, 255))
    for im in (a, b):
        for s in spots: put(im, *s)
    p, q = np.asarray(a).astype(float), np.asarray(b).astype(float); al = 1 - (q - p).mean(2, keepdims=True) / 255
    return p, al


def write(name, fr, k_gif, k_mp4, spots):
    for k, kind in ((k_gif, 'gif'), (k_mp4, 'mp4')):
        if not k: continue                                                                                              # (three floors as a GIF is 21 MB: nobody takes it)
        w, h = fr[0].width * k, fr[0].height * k; p, al = marks((w, h), [(m, round(s * h), x, y) for m, s, x, y in spots])
        full = [Image.fromarray(np.clip(np.asarray(big(f, k)) * (1 - al) + p, 0, 255).astype('uint8')) for f in fr]; to = os.path.join(OUT, name + '.' + kind)
        if kind == 'gif':                                                                                               # one palette for the loop, by ffmpeg (Pillow's turned a bat pink); CLOSE: a part seen for a moment whose colours must be in it
            n, box = CLOSE.get(name, (0, None)); near = full[n].crop([v * k for v in box]).resize((w, h), Image.NEAREST) if box else None; pal = os.path.join(OUT, name + '.png')
            r = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{w}x{h}', '-i', '-', '-vf', 'palettegen=stats_mode=full', '-update', '1', '-frames:v', '1', pal], stdin=subprocess.PIPE)
            for f in full + [near] * (40 if near else 0): r.stdin.write(f.tobytes())
            r.stdin.close(); r.wait()
        how = (['-i', pal, '-filter_complex', '[0][1]paletteuse=dither=none:diff_mode=rectangle', '-loop', '0'] if kind == 'gif' else
               ['-vf', 'fps=30,scale=out_color_matrix=bt709', '-c:v', 'libx264', '-crf', '17', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-movflags', '+faststart'])
        r = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{w}x{h}', '-r', '50/3', '-i', '-', *how, to], stdin=subprocess.PIPE)
        for _ in range(1 if kind == 'gif' else 2):                                                                      # (a video goes twice round: long enough for a reel)
            for f in full: r.stdin.write(f.tobytes())
        r.stdin.close(); r.wait()
        if kind == 'gif': os.remove(pal)
        print(name, kind, (w, h), len(fr), '%.1f MB' % (os.path.getsize(to) / 1e6))


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in ARGS[1:]:
        if n == 'floors':
            three = [load('p%d' % i) for i in (1, 2, 3)]; fr = []
            for t in zip(*three):
                o = Image.new('RGB', (460, 576))
                for i, f in enumerate(t): o.paste(f, (0, 192 * i))
                fr.append(o)
            write(n, fr, 0, 3, [(DARK, .143, 0, 1), (DISC, .082, 1, 1)])
        else:
            x, y = CORNER[n]; write(n, load(n), 3, 6, [(DARK, .2, x, y), (DISC, .11, 1 - x, y)])

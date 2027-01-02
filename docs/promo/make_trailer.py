#!/usr/bin/env python3
"""The trailer, cut from the studio's scenes (make_gifs.py) and the tower's climb, to the breach music's own beat (140 a minute), with the game's own sounds. 1920 x 1080, 50 pictures a second (the scenes hold 3, the tower 2).
Run:  python3 docs/promo/make_trailer.py <folder of scene folders> <out.mp4> [--sound | --strip]      (sword gun ceiling fire bat seam chase calm 336 x 189; p1-p3; tower1 tower3 1152 x 648)"""
import glob, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
RAW, OUT = sys.argv[1:3]; FLAG = sys.argv[3] if len(sys.argv) > 3 else ''; sys.argv = [sys.argv[0], '']
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_posts import DARK, DISC, ROOT
A = os.path.join(ROOT, 'assets/audio/'); FPS, SR = 50, 44100; W, H = 1920, 1080; B = 60 / 140

# ---- the cut: (what, from, how long): a scene's own seconds; 'black' / 'card:words' ----
CUT = [('tower1', 7.3, 6.2), ('card:Thirty floors.', 0, 1.7), ('calm', .3, 3.5), ('card:One way down.', 0, 1.7), ('seam', 0, 3.06), ('black', 0, .5),
       ('chase', .55, 8 * B), ('sword', 1.5 - 2 * B, 4 * B), ('sword', 3 - 2 * B, 4 * B), ('gun', 1.1 - B, 6 * B), ('bat', 1.4 - 2 * B, 4 * B), ('bat', 2.9 - B, 2 * B), ('fire', 1.75 - 2 * B, 6 * B),
       ('ceiling', 2.7 - 2 * B, 6 * B), ('floors', .7, 8 * B), ('seam', 4.75 - 4 * B, 6 * B), ('black', 0, .6), ('tower3', 13.6, 6.0)]
# ---- what is heard, in the scene's own seconds: (when, file, loudness) ----
steps = lambda a, b, n, kind, g: [(a + i * (b - a) / n, f'footsteps/footstep_{kind}_00{i * 3 % 5}.ogg', g) for i in range(n)]
SND = {'tower1': [(7.3, 'opening/hum.wav', .5), (9, 'opening/siren.wav', .16), (11.6, 'opening/flutter.wav', .35)],
 'calm': steps(.3, 3.8, 14, 'carpet', .5) + [(1.9, 'foley/far_thud_1.wav', .6), (3.0, 'foley/far_shout_1.wav', .5)],
 'seam': [(0, 'stealth/heartbeat_deep.wav', .7), (1.0, 'stealth/heartbeat_deep.wav', .8), (.1, 'creatures/flyer_idle_1.wav', .35), (1.5, 'creatures/flyer_spot_1.wav', .6), (2.1, 'creatures/flyer_shriek_1.wav', .9), (2.75, 'fight/swing_bat_2.wav', .8)]
         + steps(0, 1.5, 6, 'carpet', .4) + [(3.8, 'creatures/flyer_hurt_1.wav', .6), (4.25, 'creatures/flyer_hurt_2.wav', .7), (4.75, 'creatures/flyer_slash_1.wav', 1.), (4.75, 'fight/fall_big_1.wav', .9)],
 'chase': steps(.55, 3.95, 18, 'concrete', .5) + [(.55, 'zombie/moan_2.wav', .6), (1.1, 'zombie/moan_4.wav', .6), (2.2, 'zombie/moan_1.wav', .6), (.7, 'foley/heavy_step_1.wav', .5), (1.5, 'foley/heavy_step_2.wav', .5)],
 'sword': [(1.38, 'fight/swing_sword_1.wav', .8), (1.5, 'fight/blade_1.wav', 1.), (1.55, 'fight/wet_1.wav', .6), (2.2, 'fight/fall_1.wav', .6), (2.88, 'fight/swing_sword_3.wav', .8), (3., 'fight/blade_3.wav', 1.), (3.05, 'fight/wet_2.wav', .6), (3.7, 'fight/fall_2.wav', .6)],
 'gun': [(t, 'gunshot.wav', .9) for t in (1.1, 1.7, 2.3, 2.75)] + [(1.13, 'fight/bullet_1.wav', .6), (1.75, 'creatures/big_hurt_1.wav', .7), (2.33, 'fight/bullet_2.wav', .6), (2.8, 'creatures/big_death_1.wav', .8), (1.9, 'foley/casing_1.wav', .4)],
 'bat': [(1.25, 'fight/swing_bat_1.wav', .8), (1.4, 'fight/blunt_2.wav', 1.), (1.45, 'fight/plant_1.wav', .6), (1.5, 'creatures/overgrown_hurt_1.wav', .6), (2.78, 'fight/swing_bat_3.wav', .8), (2.9, 'fight/blunt_4.wav', 1.), (2.95, 'fight/crack_1.wav', .6)],
 'fire': [(1.15, 'fire/molotov_whoosh_0.wav', .7), (1.75, 'impacts/glass_smash_1.wav', .9), (1.78, 'fire/molotov_ignite_0.wav', 1.), (1.9, 'fire/fire_loop.wav', .5), (2.1, 'zombie/moan_3.wav', .7)],
 'ceiling': [(1.9, 'foley/slither_1.wav', .6), (2.45, 'creatures/rotten_spot_1.wav', .8), (2.7, 'fight/fall_big_2.wav', .9), (3.15, 'fight/swing_bat_4.wav', .6), (3.25, 'fight/boot_1.wav', 1.), (3.9, 'fight/fall_3.wav', .6)],
 'tower3': [(13.6, 'ambience/rain_loop.wav', .45), (14.3, 'ambience/thunder_1.wav', 1.), (14.3, 'fight/fall_big_1.wav', .8)]}
SND['floors'] = [(t, f, g * .5) for k in ('gun', 'bat', 'sword', 'ceiling') for t, f, g in SND[k] if g >= .8]
LOGO_AT = 14.3; BOLT = (14.25, 15.61)

T = [0.]
for c in CUT: T.append(T[-1] + c[2])
GO = T[6]; END = T[16]                                                                                                  # where the fight's music starts, and where it is cut dead


def heard(f):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', A + f, '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True, check=True); return np.frombuffer(r.stdout, 'f4').reshape(-1, 2)


def sound(to):
    mix = np.zeros((int(T[-1] * SR) + SR, 2)); n = lambda t: int(round(t * SR))

    def lay(f, at, g, stop=None, fin=.0, fout=.01, skip=0.):
        a = heard(f)[n(skip):]; a = a[:n(stop) - n(at)] if stop else a; a = a[:len(mix) - n(at)].copy(); k = len(a); i, o = min(k, n(fin)), min(k, n(fout))
        if i: a[:i] *= np.linspace(0, 1, i)[:, None]
        if o: a[-o:] *= np.linspace(1, 0, o)[:, None]
        mix[n(at):n(at) + k] += a * g
    lay('music/title_loop.ogg', 0, .75, T[3] - .2, 1.5, .8); lay('music/dread_loop.ogg', T[3], .8, T[5] - .5, .3, .5)
    lay('music/breach_loop.ogg', GO, .62, END, .0, .03); lay('music/fallen_hit.ogg', T[17] + LOGO_AT - 13.6, .8, T[-1] + .6, .0, 1.5)
    for i, (what, a, long) in enumerate(CUT):
        if what.startswith('card'): lay('fight/fall_big_2.wav', T[i], .55)
        for t, f, g in SND.get(what, []):
            if a - .03 <= t < a + long: lay(f, max(0, T[i] + t - a), g, min(T[i] + long + (.0 if T[i + 1] in (GO, END) else .5), END if T[i] < END else T[-1] + .5), 0, .08)
    mix = mix[:n(T[-1])]; ease = np.interp(np.arange(len(mix)) / SR, [0, T[4], T[5] - 1, T[5], GO, GO + .01], [.5, .6, .6, .85, .85, 1.5])[:, None]      # quiet, a fright, then loud
    mix = np.tanh(mix * ease); k = n(.8); mix[-k:] *= np.linspace(1, 0, k)[:, None]
    raw = to + '.f32'; mix.astype('f4').tofile(raw); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-i', raw, '-af', 'volume=-1.2dB,alimiter=limit=0.84:level=false', '-ar', '48000', to], check=True); os.remove(raw)


files = {}; kept = {}
def frame(d, k):
    fs = files.setdefault(d, sorted(glob.glob(os.path.join(RAW, d, '*.png')))); k = max(0, min(k, len(fs) - 1))
    if kept.get(d, (None,))[0] != k: kept[d] = (k, Image.open(fs[k]).convert('RGB'))
    return kept[d][1]


def card(words, t, long):
    im = Image.new('RGB', (W, H), (6, 5, 7)); f = ImageFont.truetype(os.path.join(ROOT, 'assets/fonts/menu/Jersey10.ttf'), 160); d = ImageDraw.Draw(im); d.fontmode = '1'; x0, y0, x1, y1 = d.textbbox((0, 0), words, font=f)
    k = max(0, min(1, t / .12, (long - t) / .25)); d.text(((W - x1 - x0) // 2, (H - y1 - y0) // 2), words, font=f, fill=tuple(round(6 + (v - 6) * k) for v in (238, 230, 214))); return im


def mark(im, m, h, cx, cy, k=1.):
    m = m.crop(m.getbbox()); m = m.resize((round(m.width * h / m.height), round(h)), Image.LANCZOS)
    if k < 1: m.putalpha(m.getchannel('A').point(lambda v: round(v * k)))
    im.paste(m, (round(cx - m.width / 2), round(cy - m.height / 2)), m)


def picture(i, t):
    what, a, long = CUT[i]; s = a + t
    if what == 'black': return ('b',), lambda: Image.new('RGB', (W, H), (0, 0, 0))
    if what.startswith('card'): return (i, round(min(t, .12) + max(0, t - long + .25), 3)), lambda: card(what[5:], t, long)
    if what == 'tower1':
        k = int((s - 7.0) / .04 + 1e-6); fade = max(0, min(1, t / .7, (long - t) / .25)); return (i, k, fade), lambda: Image.blend(Image.new('RGB', (W, H)), frame('tower1', k).crop((96, 54, 1056, 594)).resize((W, H), Image.NEAREST), fade)
    if what == 'tower3':
        k = int((s - 13.0) / .04 + 1e-6); on = s >= LOGO_AT; fade = max(0, min(1, t / .5, (long - t) / .7)); grow = 1 + .03 * max(0, s - LOGO_AT) / 5

        def end():
            im = frame('tower3', k).crop((96, 108, 1056, 648)).resize((W, H), Image.NEAREST).point(lambda v: min(255, round(255 * (v / 255) ** .72)))
            if on: mark(im, DARK, 560 * grow, W / 2, 372)
            if s > LOGO_AT + 1.4: mark(im, DISC, 150, W - 130, H - 130, min(1, (s - LOGO_AT - 1.4) / .5))
            return Image.blend(Image.new('RGB', (W, H)), im, fade)
        return (i, k, on and round(s, 2), fade), end
    k = int(s / .06 + 1e-6)
    if what == 'floors':
        u = t / long; u = max(0, min(1, (u - .1) / .8)); y = 6 * (5 + (576 - 190) * (u * u * (3 - 2 * u)))

        def three():
            o = Image.new('RGB', (460, 576))
            for j in range(3): o.paste(frame('p%d' % (j + 1), k), (0, 192 * j))
            return o.resize((2760, 3456), Image.NEAREST).crop((390, round(y), 390 + W, round(y) + H))
        return (i, k, round(y)), three
    return (i, k), lambda: frame(what, k).crop((8, 5, 328, 185)).resize((W, H), Image.NEAREST)


def at(t):
    i = max(j for j in range(len(CUT)) if T[j] <= t + 1e-6); return picture(i, t - T[i])


if __name__ == '__main__':
    print('length %.1f s, fight from %.2f to %.2f' % (T[-1], GO, END))
    if FLAG == '--strip':
        ts = [T[i] + c[2] * f for i, c in enumerate(CUT) for f in (.3, .8) if c[0] != 'black']; o = Image.new('RGB', (6 * 336, 190 * ((len(ts) + 5) // 6)))
        for n, t in enumerate(ts): o.paste(at(t)[1]().resize((334, 188)), (n % 6 * 336, n // 6 * 190))
        o.save(OUT); sys.exit()
    sound(OUT + '.wav')
    if FLAG == '--sound': sys.exit()
    r = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-', '-i', OUT + '.wav', '-vf', 'scale=out_color_matrix=bt709', '-c:v', 'libx264', '-crf', '17', '-preset', 'veryfast',
        '-pix_fmt', 'yuv420p', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-c:a', 'aac', '-b:a', '256k', '-movflags', '+faststart', '-shortest', OUT], stdin=subprocess.PIPE)
    was, data = None, None
    for n in range(int(T[-1] * FPS)):
        key, draw = at(n / FPS)
        if key != was: was, data = key, draw().tobytes()
        r.stdin.write(data)
    r.stdin.close(); r.wait(); os.remove(OUT + '.wav'); print(OUT, '%.1f MB' % (os.path.getsize(OUT) / 1e6))

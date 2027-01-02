#!/usr/bin/env python3
"""The trailer, cut from the studio's scenes (make_gifs.py) and the tower's climb, to the breach music's own beat (140 a minute), with the game's own sounds. 1920 x 1080, 50 pictures a second (the scenes hold 3, the tower 2).
Run:  python3 docs/promo/make_trailer.py <action|gameplay> <folder of scene folders> <out.mp4> [--sound | --strip]      (sword gun ceiling fire bat seam chase calm 336 x 189; p1-p3; q1-q3 the calm floors; tower3 1152 x 648; g_<take> 1920 x 1080: the real game, filmed by tools/scene_capture.tscn, 25 a second, and the stairs by tools/pan_capture.tscn, 50)"""
import glob, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
WHICH, RAW, OUT = sys.argv[1:4]; FLAG = sys.argv[4] if len(sys.argv) > 4 else ''; sys.argv = [sys.argv[0], '']
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_posts import DARK, DISC, ROOT
A = os.path.join(ROOT, 'assets/audio/'); FPS, SR = 50, 44100; W, H = 1920, 1080; B = 60 / 140

# ---- the cut: (what, from, how long): a scene's own seconds; 'black' / 'card:words' ----
FIGHT = [('gun', 1.1 - B, 6 * B), ('bat', 1.4 - 2 * B, 4 * B), ('bat', 2.9 - B, 2 * B), ('fire', 1.75 - 2 * B, 6 * B), ('ceiling', 2.7 - 2 * B, 6 * B)]
FALLEN = [('d_viv', .12, 3 * B), ('d_amina', 1.5, 3 * B), ('d_alex', 2.2, 5 * B), ('d_viv', 2.2, 5 * B)]                                        # hurt one after another (the portrait shows it), and then not getting up
END_OF_IT = [('floors:p', .7, 6 * B), ('seam', 4.75 - 4 * B, 6 * B)] + FALLEN + [('black', 0, .6), ('tower3', 13.6, 6.0)]
HOME = [('floors:q', 0, 8.0), ('card:Thirty floors.', 0, 1.7)]; DOWN = [('card:One way down.', 0, 1.7)]; FRIGHT = [('seam', 0, 3.06), ('black', 0, .5), ('chase', .55, 8 * B)]
CUT = {'action': HOME + [('calm', .3, 3.5)] + DOWN + FRIGHT + [('sword', 1.5 - 2 * B, 4 * B), ('sword', 3 - 2 * B, 4 * B)] + FIGHT + END_OF_IT,
 'gameplay': HOME + [('g_fridge', .3, 1.9), ('g_fridge', 4.3, 2.0), ('g_table', .4, 1.7), ('g_table', 4.0, 2.7)] + DOWN + [('g_stairs', 0, 3.3), ('g_walker', .4, 2.9), ('g_ethel2', .2, 4.6), ('g_merch', 0, 2.4), ('g_wares', .1, 1.5)]
  + FRIGHT + [('g_fight', 1.9, 6 * B)] + FIGHT + [('g_stairs3', 0, 8 * B)] + END_OF_IT}[WHICH]
# ---- what is heard, in the scene's own seconds: (when, file, loudness) ----
steps = lambda a, b, n, kind, g: [(a + i * (b - a) / n, f'footsteps/footstep_{kind}_00{i * 3 % 5}.ogg', g) for i in range(n)]
SND = {'floors:q': steps(.2, 7.8, 15, 'carpet', .22) + [(2.0, 'doors/metalLatch.ogg', .25)],
 'g_fridge': steps(.3, 1.2, 4, 'concrete', .5) + [(1.3, 'room/fridge_0.wav', .8), (1.6, 'room/clink_1.wav', .5), (4.6, 'room/rustle_1.wav', .6), (5.75, 'foley/bandage_1.wav', .9)],
 'g_table': [(.45 + .25 * i, 'foley/step_wood_%d.wav' % (i + 1), .7) for i in range(3)] + [(1.05, 'foley/cloth_1.wav', .7), (1.4, 'room/rustle_0.wav', .7), (4.1, 'room/rustle_2.wav', .6), (5.75, 'foley/grab_1.wav', 1.), (6.0, 'foley/cloth_2.wav', .7)],
 'g_stairs': [(.25 + .3 * i, 'foley/step_stair_%d.wav' % (i % 4 + 1), .8) for i in range(10)] + [(2.2, 'creatures/flyer_idle_1.wav', .4)],
 'g_walker': steps(.4, 3.3, 11, 'carpet', .5), 'g_ethel2': steps(.2, 1.5, 5, 'concrete', .45) + [(3.05 + .22 * i, 'voices/w2_%02d.wav' % k, .8) for i, k in enumerate((3, 7, 11, 5, 14, 9))],
 'g_merch': steps(0, .9, 4, 'carpet', .5) + [(.15, 'elevator_ding.wav', .6), (1.3, 'foley/cloth_3.wav', .5)], 'g_wares': [(.1, 'ui/page_0.wav', .8), (.9, 'ui/notes_0.wav', .7)],
 'g_fight': [(2.4, 'fight/swing_sword_1.wav', .8), (2.5, 'fight/blade_1.wav', .9), (1.7, 'zombie/moan_4.wav', .6), (2.9, 'fight/blade_2.wav', 1.), (2.93, 'fight/wet_2.wav', .6), (3.15, 'fight/fall_2.wav', .8), (4.1, 'fight/swing_sword_3.wav', .8), (4.2, 'fight/blade_3.wav', 1.)],
 'g_stairs3': [(0, 'fire/fire_loop.wav', .6)] + [(.25 + .3 * i, 'foley/step_stair_%d.wav' % (i % 4 + 1), .8) for i in range(10)],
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
for who in ('viv', 'amina', 'alex'): SND['d_' + who] = [(.3, 'fight/claw_1.wav', 1.), (.33, 'fight/wet_1.wav', .6), (.9, 'zombie/moan_2.wav', .5), (1.8, 'fight/claw_3.wav', 1.), (1.83, 'fight/wet_3.wav', .7), (2.35, 'fight/claw_2.wav', .9), (2.9, 'fight/fall_big_1.wav', 1.), (3.1, 'zombie/moan_4.wav', .6), (3.3, 'stealth/heartbeat_deep.wav', .9)] + [(w, 'body/%s_%s_1.wav' % ('m' if who == 'alex' else 'f', k), 1.) for w, k in ((.36, 'hurt'), (1.86, 'hurt'), (2.45, 'death'))]
SND['floors:p'] = [(t, f, g * .5) for k in ('gun', 'bat', 'sword', 'ceiling') for t, f, g in SND[k] if g >= .8]
LOGO_AT = 14.3; BOLT = (14.25, 15.61)

T = [0.]
for c in CUT: T.append(T[-1] + c[2])
spot = lambda w, last=False: [T[i] for i, c in enumerate(CUT) if c[0] == w][-1 if last else 0]
TURN = spot('card:One way down.'); FEAR = spot('seam'); DARKS = spot('black'); GO = spot('chase'); END = spot('black', True)                                                                                                  # where the fight's music starts, and where it is cut dead


def heard(f):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', A + f, '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True, check=True); return np.frombuffer(r.stdout, 'f4').reshape(-1, 2)


def sound(to):
    mix = np.zeros((int(T[-1] * SR) + SR, 2)); n = lambda t: int(round(t * SR))

    def lay(f, at, g, stop=None, fin=.0, fout=.01, skip=0.):
        a = heard(f)[n(skip):]; a = a[:n(stop) - n(at)] if stop else a; a = a[:len(mix) - n(at)].copy(); k = len(a); i, o = min(k, n(fin)), min(k, n(fout))
        if i: a[:i] *= np.linspace(0, 1, i)[:, None]
        if o: a[-o:] *= np.linspace(1, 0, o)[:, None]
        mix[n(at):n(at) + k] += a * g
    lay('music/title_loop.ogg', 0, .85, TURN, .6, .9); lay('music/dread_loop.ogg', TURN + .1, .8, DARKS - .5, .3, .5)                     # one piece of music at a time, and nothing else with a tune under it
    bar = len(heard('music/breach_loop.ogg')) / SR
    for again in range(1 + int((END - GO) / bar)): lay('music/breach_loop.ogg', GO + again * bar, .62, END, .0, .03)                      # it loops without a join; lay('music/fallen_hit.ogg', spot('tower3') + LOGO_AT - 13.6, .8, T[-1] + .6, .0, 1.5)
    for i, (what, a, long) in enumerate(CUT):
        if what.startswith('card'): lay('fight/fall_big_2.wav', T[i], .55)
        for t, f, g in SND.get(what, []):
            if a - .03 <= t < a + long: lay(f, max(0, T[i] + t - a), g, min(T[i] + long + (.0 if T[i + 1] in (GO, END) else .5), END if T[i] < END else T[-1] + .5), 0, .08)
    mix = mix[:n(T[-1])]; ease = np.interp(np.arange(len(mix)) / SR, [0, FEAR, DARKS - 1, DARKS, GO, GO + .01], [.5, .6, .6, .85, .85, 1.5])[:, None]      # quiet, a fright, then loud
    mix = np.tanh(mix * ease); k = n(.8); mix[-k:] *= np.linspace(1, 0, k)[:, None]
    raw = to + '.f32'; mix.astype('f4').tofile(raw); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-i', raw, '-af', 'volume=-1.2dB,alimiter=limit=0.84:level=false,volume=-1.6dB', '-ar', '48000', to], check=True); os.remove(raw)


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
    if what[:2] in ('g_', 'd_'):
        k = int(s * (50 if 'stairs' in what else 25) + 1e-6)
        if what[0] == 'd': return (i, k), lambda: frame(what, k).crop((0, 360, 1280, 1080)).resize((W, H), Image.LANCZOS)          # nearer, for the portrait
        return (i, k), lambda: frame(what, k)
    if what == 'tower3':
        k = int((s - 13.0) / .04 + 1e-6); on = s >= LOGO_AT; fade = max(0, min(1, t / .5, (long - t) / .7)); grow = 1 + .03 * max(0, s - LOGO_AT) / 5

        def end():
            im = frame('tower3', k).crop((96, 108, 1056, 648)).resize((W, H), Image.NEAREST).point(lambda v: min(255, round(255 * (v / 255) ** .72)))
            if on: mark(im, DARK, 560 * grow, W / 2, 372)
            if s > LOGO_AT + 1.4: mark(im, DISC, 150, W - 130, H - 130, min(1, (s - LOGO_AT - 1.4) / .5))
            return Image.blend(Image.new('RGB', (W, H)), im, fade)
        return (i, k, on and round(s, 2), fade), end
    k = int(s / .06 + 1e-6)
    if what.startswith('floors'):
        u = t / long; u = max(0, min(1, (u - .1) / .8)); y = 6 * (5 + (576 - 190) * (u * u * (3 - 2 * u)))

        up = min(1, t / .8) if i == 0 else 1.

        def three():
            o = Image.new('RGB', (460, 576))
            for j in range(3): o.paste(frame('%s%d' % (what[-1], j + 1), k), (0, 192 * j))
            return Image.blend(Image.new('RGB', (W, H)), o.resize((2760, 3456), Image.NEAREST).crop((390, round(y), 390 + W, round(y) + H)), up)
        return (i, k, round(y), up), three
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

#!/usr/bin/env python3
"""THE OTHERS' STRIPS, FROM PIXEL LAB'S ANSWERS (round 69e, 2026-12-28). It never calls the service: it reads the saved, paid answers in docs/art_reference/cast_pixellab/<who>/ and writes assets/players/<who>_v2/ over
the hand-made strips of the same names (tools/art/cast.py still draws the idle, and everything for whoever is not in DONE yet).

Joe's table says which frames of which take make a strip and how it is driven (tools/pixellab/anim_assemble.py CLIPS), so all four stay in step; what is different about a person is here: a take asked for again (INSTEAD) and
their own walks and run, whose numbers go in their own walk.json (a walk of six frames is not one of eight).

    python3 tools/pixellab/cast_assemble.py            write the strips
    python3 tools/pixellab/cast_assemble.py --check    fails when what is on disk is not what the answers build, or a strip is not fit (in the gate)
    python3 tools/pixellab/cast_assemble.py --sheet out.png [who]"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art')]
import anim_assemble as AA  # noqa: E402
import cast as C  # noqa: E402
import cast_grips as H  # noqa: E402
import cast_order as O  # noqa: E402
import joe_gait as G  # noqa: E402
import walk_test as W  # noqa: E402
from PIL import Image  # noqa: E402

PLAYERS = os.path.join(O.REPO, 'assets', 'players')
CELL, SCALE, HIP_COL = AA.CELL, AA.SCALE, AA.HIP_COL
DONE = ('joe', 'vivianne', 'amina', 'alex')
INSTEAD = {'vivianne': {'dying_idle': 'dying_idle_b', 'vault_over': 'vault_over_n2'}, 'amina': {'vault_over': 'vault_over_n'}, 'alex': {'vault_over': 'vault_over_n'}}                       # {who: {the take Joe's table names: the one of theirs that is used}}
GAITS = {'vivianne': {'walks': {'se2': ('walk_se_c', 'walk_se2.png', 9.0), 'e': ('walk_e', 'walk_e.png', 12.0)}, 'runs': {'se': ('run_se', 'run_se.png', 14.0)}}}        # take, file, fps
GAITS.update({w: {'walks': dict(GAITS['vivianne']['walks'], se2=('walk_se', 'walk_se2.png', 9.0)), 'runs': GAITS['vivianne']['runs']} for w in ('amina', 'alex')})
FRAMES = {('amina', 'vault_over'): [2, 3, 2, 7, 8], ('vivianne', 'vault_over'): [1, 2, 6, 7, 8]}                                                                  # {(who, clip): other frames of their take, as many as his}
NOT_OURS = {'idle'}                                                          # the strips tools/art/cast.py still draws for them


def frames_of(who, take):
    resp = json.load(open(os.path.join(O.OUT, who, take, 'response.json'), encoding='utf-8'))
    return [H.swept(f.convert('RGBA')) for f in AA.raw_frames(resp)], resp


def own_colours(who):
    out = set()
    for d in list(O.VIEWS) + list(O.MIRRORED):
        out |= {c[:3] for _n, c in H.still(who, d).getcolors(4096) if c[3] >= 128}
    return out


LEAPS = ('vault_up', 'vault_land', 'vault_fall')                             # the clips that leave the floor and come back: theirs are off it in just the frames his are, whatever the service drew


def airborne(key):
    s = Image.open(os.path.join(PLAYERS, 'joe_v2', 'clip_%s.png' % key)).convert('RGBA')
    return tuple(i for i in range(s.width // CELL) if s.crop((i * CELL, 0, (i + 1) * CELL, CELL)).getbbox()[3] < CELL)


def cells(frames, direction, ground, air=(), at=None):
    """The service's own placement under ONE offset sideways (the middle of the still that was sent: swinging hair must not pull the body about); `ground` 'frame' = every frame's lowest pixel is on the floor, 'clip' = the clip's."""
    pad = (frames[0].width - G.CANVAS) / 2.0
    hip = W.upper_centre(G.turn_canvas(O.MIRRORED.get(direction, direction))) + 0.5 + pad
    big = [f.resize((round(f.width * SCALE),) * 2, Image.NEAREST) for f in frames]
    solid = [b.getchannel('A').point(lambda v: 255 if v >= 128 else 0) for b in big]
    lows = [s.getbbox()[3] for s in solid]
    ox, out = round(HIP_COL - hip * SCALE), []
    over = max(s.getbbox()[2] for s in solid) + ox - (CELL - 2)               # a reach a few pixels past the cell: the whole clip stands that much further back, never a finger cut off
    ox -= over if 0 < over <= 6 else 0
    if at is not None: at += [(ox, CELL - (low if ground == 'frame' else max(lows))) for low in lows]      # where the service's canvas landed in each cell
    for i, (b, s, low) in enumerate(zip(big, solid, lows)):
        c = Image.new('RGBA', (CELL, CELL), (0, 0, 0, 0))
        c.paste(b, (ox, CELL - (low if ground == 'frame' and i not in air else max(lows))), s)
        out.append((c, s.histogram()[255] - c.getchannel('A').point(lambda v: 255 if v >= 128 else 0).histogram()[255]))
    return out


def stride(frames):
    """The widest the boots stand apart, middle to middle, in native px."""
    best = 0.0
    for f in frames:
        a = f.getchannel('A').load(); low = f.getbbox()[3]
        groups = []
        for x in (x for x in range(f.width) if any(a[x, y] >= 128 for y in range(low - 4, low))):
            groups[-1].append(x) if groups and x - groups[-1][-1] <= 1 else groups.append([x])
        if len(groups) > 1:
            best = max(best, (groups[-1][0] + groups[-1][-1] - groups[0][0] - groups[0][-1]) / 2.0)
    return best


def arms(who, strip, recipes, plain):
    """Their clips with something in the hand (cast_grips.ARMS), as arms.json's table: only the ones whose take is back."""
    table = {}
    for key, spec in H.ARMS.items():
        got = H.clip(who, key)
        if got is None: continue
        fr, order, grips = got; at = []; take = H.OTHER.get(who, {}).get(spec['src'], spec['src'])
        strip('arm_%s.png' % key, fr, recipes[take]['dir'], 'frame', (), at)
        e = {'file': 'arm_%s.png' % key, 'what': spec['what'], 'source': take, 'source_frames': order, 'frames': len(fr), 'fps': spec.get('fps', 10.0), 'loop': spec.get('loop', False), 'drive': spec.get('drive', 'own')}
        if 'loop_from' in spec: e['loop_from'] = spec['loop_from']
        if spec.get('gait'):                                                 # (a long coat or a foot in the air hides the stride: never less than 0.6 of their plain walk or run)
            e['design_speed'] = max(round(2 * stride(fr) * SCALE * e['fps'] / G_CYCLE, 1), round(0.6 * plain['runs' if key.endswith('run') else 'walks']['se' if key.endswith('run') else 'se2']['design_speed'], 1))
        if 'grip' in spec: e['grips'] = [[round(ox + (g[0] + 0.5) * SCALE, 1), round(oy + (g[1] + 0.5) * SCALE, 1), g[2]] if g else None for g, (ox, oy) in zip(grips, at)]
        table[key] = e
    return table


def arms_file(table):
    return {'cell': [CELL, CELL], 'scale': SCALE, 'note': 'tools/pixellab/cast_grips.py ARMS, built by cast_assemble.py; grips = the fist in each frame [x, y in the cell, turn of assets/neighbours/held.png]', 'clips': table}


G_CYCLE = 8.0                                                                # the frames of two steps in every one of these takes (a loop of four of them is one step, repeated)


def build(who):
    """({file: picture or table}, faults)"""
    files, bad, pal = {}, [], own_colours(who)
    def strip(name, pics, direction, ground, air=(), at=None, after=None):
        done = cells(pics, direction, ground, air, at)
        if after is not None: done = list(zip(AA.carried_on([c for c, _l in done], after.crop((after.width - CELL, 0, after.width, CELL))), [l for _c, l in done]))      # (it takes over in mid-air)
        s = Image.new('RGBA', (CELL * len(done), CELL), (0, 0, 0, 0))
        for i, (c, lost) in enumerate(done):
            s.paste(c, (i * CELL, 0))
            if lost: bad.append('%s %s: frame %d is cut by its cell (%d px)' % (who, name, i, lost))
        off = {c[:3] for _n, c in s.getcolors(4096) if c[3] >= 128} - pal
        if off:                                                              # (now and then a take comes back a shade out: each goes to the nearest of their own; one with no near one is a fault)
            near = {c: min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q))) for c in off}
            far = [c for c, q in near.items() if sum((a - b) ** 2 for a, b in zip(c, q)) > 65 ** 2]
            far = [c for c in far if sum(n for n, q in s.getcolors(4096) if q[:3] == c) > 12]      # (a pixel or two is nobody's colour scheme)
            if far: bad.append('%s %s: colours that are not theirs %s' % (who, name, far))
            px = s.load()
            for y in range(s.height):
                for x in range(s.width):
                    if px[x, y][3] >= 128 and px[x, y][:3] in near: px[x, y] = near[px[x, y][:3]] + (255,)
        files[name] = C.repaint(s, who)
    recipes = O.takes(who)
    if who == 'joe':                                                         # his own strips are anim_assemble.py's and walk_assemble.py's: only what he holds is built here
        files['arms.json'] = arms_file(arms(who, strip, recipes, json.load(open(os.path.join(PLAYERS, 'joe_v2', 'walk.json'), encoding='utf-8'))))
        return files, bad
    for key, spec in AA.CLIPS.items():
        take = INSTEAD.get(who, {}).get(spec['src'], spec['src']); fr, _r = frames_of(who, take)
        strip('clip_%s.png' % key, [fr[i] for i in FRAMES.get((who, key), spec['frames'])], recipes[take]['dir'], 'frame' if spec['anchor'] == 'settle' or key in LEAPS else spec.get('ground', 'clip'), airborne(key) if key in LEAPS else (), None, files['clip_%s.png' % AA.CARRIES_ON[key]] if key in AA.CARRIES_ON else None)
    table = {'cell': [CELL, CELL], 'scale': SCALE, 'note': 'tools/pixellab/cast_assemble.py; design_speed as in joe_v2/walk.json', 'walks': {}, 'runs': {}}
    for group, rows in GAITS[who].items():
        for key, (take, name, fps) in rows.items():
            fr, resp = frames_of(who, take); step = stride(fr)
            strip(name, fr, recipes[take]['dir'], 'frame')
            table[group][key] = {'file': name, 'what': recipes[take]['note'], 'job': resp.get('id'), 'frames': len(fr), 'fps': fps, 'step_px': round(step * SCALE, 2), 'design_speed': round(2 * step * SCALE * fps / len(fr), 1)}
    files['walk.json'] = table
    files['arms.json'] = arms_file(arms(who, strip, recipes, table))
    return files, bad


def main(argv):
    bad = []
    for who in DONE:
        files, faults = build(who); bad += faults
        for name, obj in files.items():
            p = os.path.join(PLAYERS, who + '_v2', name)
            if isinstance(obj, dict):
                same = os.path.exists(p) and json.load(open(p, encoding='utf-8')) == json.loads(json.dumps(obj))
            else:
                same = os.path.exists(p) and Image.open(p).size == obj.size and Image.open(p).convert('RGBA').tobytes() == obj.tobytes()
            if same: continue
            if '--check' in argv: bad.append('STALE %s_v2/%s' % (who, name))
            elif isinstance(obj, dict): json.dump(obj, open(p, 'w', encoding='utf-8'), indent=1)
            else: obj.save(p)
        if '--sheet' in argv:
            pics = [(n, o) for n, o in files.items() if not isinstance(o, dict)]
            s = Image.new('RGB', (CELL * 9 * 2 + 20, CELL * ((len(pics) + 1) // 2)), (96, 96, 104))
            for i, (n, o) in enumerate(pics):
                o = o.crop((0, 0, min(o.width, CELL * 9), CELL)); s.paste(o, ((i % 2) * (CELL * 9 + 20), (i // 2) * CELL), o)
            s.save(argv[argv.index('--sheet') + 1])
        for k, m in [] if who == 'joe' else list(files['walk.json']['walks'].items()) + list(files['walk.json']['runs'].items()):
            if '--check' not in argv: print(who, k, m['frames'], 'frames, feet right for', m['design_speed'], 'px/s')
    print('\n'.join(bad + ['the cast from Pixel Lab: %s%s' % (', '.join(DONE), ', %d faults' % len(bad) if bad else ' (every strip is what the answers build)')]))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

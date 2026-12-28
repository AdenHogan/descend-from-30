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
import cast_order as O  # noqa: E402
import joe_gait as G  # noqa: E402
import walk_test as W  # noqa: E402
from PIL import Image  # noqa: E402

PLAYERS = os.path.join(O.REPO, 'assets', 'players')
CELL, SCALE, HIP_COL = AA.CELL, AA.SCALE, AA.HIP_COL
DONE = ('vivianne',)
INSTEAD = {'vivianne': {'dying_idle': 'dying_idle_b'}}                       # {who: {the take Joe's table names: the one of theirs that is used}}
GAITS = {'vivianne': {'walks': {'se2': ('walk_se_c', 'walk_se2.png', 9.0), 'e': ('walk_e', 'walk_e.png', 12.0)}, 'runs': {'se': ('run_se', 'run_se.png', 14.0)}}}        # take, file, fps
NOT_OURS = {'idle'}                                                          # the strips tools/art/cast.py still draws for them


def frames_of(who, take):
    resp = json.load(open(os.path.join(O.OUT, who, take, 'response.json'), encoding='utf-8'))
    return [f.convert('RGBA') for f in AA.raw_frames(resp)], resp


def own_colours(who):
    out = set()
    for d in list(O.VIEWS) + list(O.MIRRORED):
        out |= {c[:3] for _n, c in Image.open(O.path_of(who, d)).convert('RGBA').getcolors(4096) if c[3] >= 128}
    return out


AIR = {'vault_fall': (1,)}                                                    # a strip that sits on the floor but for these frames (the service drew hers sitting a row or two up)


def cells(frames, direction, ground, air=()):
    """The service's own placement under ONE offset sideways (the middle of the still that was sent: swinging hair must not pull the body about); `ground` 'frame' = every frame's lowest pixel is on the floor, 'clip' = the clip's."""
    pad = (frames[0].width - G.CANVAS) / 2.0
    hip = W.upper_centre(G.turn_canvas(O.MIRRORED.get(direction, direction))) + 0.5 + pad
    big = [f.resize((round(f.width * SCALE),) * 2, Image.NEAREST) for f in frames]
    solid = [b.getchannel('A').point(lambda v: 255 if v >= 128 else 0) for b in big]
    lows = [s.getbbox()[3] for s in solid]
    ox, out = round(HIP_COL - hip * SCALE), []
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


def build(who):
    """({file: picture or table}, faults)"""
    files, bad, pal = {}, [], own_colours(who)
    def strip(name, pics, direction, ground, air=()):
        done = cells(pics, direction, ground, air); s = Image.new('RGBA', (CELL * len(done), CELL), (0, 0, 0, 0))
        for i, (c, lost) in enumerate(done):
            s.paste(c, (i * CELL, 0))
            if lost: bad.append('%s %s: frame %d is cut by its cell (%d px)' % (who, name, i, lost))
        off = {c[:3] for _n, c in s.getcolors(4096) if c[3] >= 128} - pal
        if off: bad.append('%s %s: %d colours that are not theirs' % (who, name, len(off)))
        files[name] = s
    recipes = O.takes(who)
    for key, spec in AA.CLIPS.items():
        take = INSTEAD.get(who, {}).get(spec['src'], spec['src']); fr, _r = frames_of(who, take)
        strip('clip_%s.png' % key, [fr[i] for i in spec['frames']], recipes[take]['dir'], 'frame' if spec['anchor'] == 'settle' or key in AIR else spec.get('ground', 'clip'), AIR.get(key, ()))
    table = {'cell': [CELL, CELL], 'scale': SCALE, 'note': 'tools/pixellab/cast_assemble.py; design_speed as in joe_v2/walk.json', 'walks': {}, 'runs': {}}
    for group, rows in GAITS[who].items():
        for key, (take, name, fps) in rows.items():
            fr, resp = frames_of(who, take); step = stride(fr)
            strip(name, fr, recipes[take]['dir'], 'frame')
            table[group][key] = {'file': name, 'what': recipes[take]['note'], 'job': resp.get('id'), 'frames': len(fr), 'fps': fps, 'step_px': round(step * SCALE, 2), 'design_speed': round(2 * step * SCALE * fps / len(fr), 1)}
    files['walk.json'] = table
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
        for k, m in list(files['walk.json']['walks'].items()) + list(files['walk.json']['runs'].items()):
            if '--check' not in argv: print(who, k, m['frames'], 'frames, feet right for', m['design_speed'], 'px/s')
    print('\n'.join(bad + ['the cast from Pixel Lab: %s%s' % (', '.join(DONE), ', %d faults' % len(bad) if bad else ' (every strip is what the answers build)')]))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

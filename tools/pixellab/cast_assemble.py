#!/usr/bin/env python3
"""THE OTHERS' STRIPS, FROM PIXEL LAB'S ANSWERS (round 69e, 2026-12-28). It never calls the service: it reads the saved, paid answers in docs/art_reference/cast_pixellab/<who>/ and writes assets/players/<who>_v2/ over
the hand-made strips of the same names (tools/art/cast.py still draws the idle, and everything for whoever is not in DONE yet).

Joe's table says which frames of which take make a strip and how it is driven (tools/pixellab/anim_assemble.py CLIPS), so all four stay in step; what is different about a person is here: a take asked for again (INSTEAD) and
their own walks and run, whose numbers go in their own walk.json (a walk of six frames is not one of eight).

    python3 tools/pixellab/cast_assemble.py            write the strips
    python3 tools/pixellab/cast_assemble.py --check    fails when what is on disk is not what the answers build, or a strip is not fit (in the gate)
    python3 tools/pixellab/cast_assemble.py --sheet out.png [who]"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art')]
import anim_assemble as AA  # noqa: E402
import cast as C  # noqa: E402
import cast_grips as H  # noqa: E402
import cast_order as O  # noqa: E402
import joe_gait as G  # noqa: E402
import back_look as BL  # noqa: E402
import looked as LK  # noqa: E402
import eyes as EY  # noqa: E402
import hands as HA  # noqa: E402
import joe_tidy as JT  # noqa: E402
import joe_look as JL  # noqa: E402
import walk_test as W  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

PLAYERS = os.path.join(O.REPO, 'assets', 'players')
CELL, SCALE, HIP_COL = AA.CELL, AA.SCALE, AA.HIP_COL
DONE = ('joe', 'vivianne', 'amina', 'alex')
INSTEAD = {'vivianne': {'dying_idle': 'dying_idle_b', 'vault_over': 'vault_over_n2'}, 'amina': {'vault_over': 'vault_over_n'}, 'alex': {'vault_over': 'vault_over_n', 'search_ne': 'search_ne_n'}}                       # {who: {the take Joe's table names: the one of theirs that is used}}
GAITS = {'vivianne': {'walks': {'se2': ('walk_se_c', 'walk_se2.png', 9.0), 'e': ('walk_e', 'walk_e.png', 12.0)}, 'runs': {'se': ('run_se', 'run_se.png', 14.0)}}}        # take, file, fps
GAITS.update({w: {'walks': dict(GAITS['vivianne']['walks'], se2=('walk_se', 'walk_se2.png', 9.0)), 'runs': GAITS['vivianne']['runs']} for w in ('amina', 'alex')})
FRAMES = {('amina', 'vault_over'): [2, 3, 6, 7, 8], ('alex', 'vault_over'): [2, 3, 5, 7, 8], ('vivianne', 'vault_over'): [1, 2, 6, 7, 8]}                                                                  # {(who, clip): other frames of their take, as many as his}
NOT_OURS = {'idle'}                                                          # the strips tools/art/cast.py still draws for them


def frames_of(who, take):
    resp = json.load(open(os.path.join(O.OUT, who, take, 'response.json'), encoding='utf-8'))
    return [LK.mended(H.swept(f.convert('RGBA')), who, O.takes(who)[take]['dir'], take) for f in AA.raw_frames(resp)], resp


def own_colours(who):
    out = set()
    for d in list(O.VIEWS) + list(O.MIRRORED):
        out |= {c[:3] for _n, c in H.still(who, d).getcolors(4096) if c[3] >= 128}
    return out


LEAPS = ('vault_up', 'vault_land', 'vault_fall')                             # the clips that leave the floor and come back: theirs are off it in just the frames his are, whatever the service drew


def airborne(key):
    s = Image.open(os.path.join(JL.RAW, 'clip_%s.png' % key)).convert('RGBA')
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
    if who == 'vivianne': pal |= set(C.SCARF_V.values()) | {C.NECK_V}
    def strip(name, pics, direction, ground, air=(), at=None, after=None):
        if who == 'vivianne': pics = [C.jaw(p) for p in pics]                # (the scarf had most of her chin)
        if name[:-4] in BL.STRIPS: pics = [BL.better(p, who, name) for p in pics]  # (turned away: the eye at the front of the face, the far shoulder sloping)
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
        files[name] = JT.tidy(s) if who == 'joe' else s
    recipes = O.takes(who)
    if who == 'joe':                                                         # his own strips are anim_assemble.py's and walk_assemble.py's: only what he holds is built here
        files['arms.json'] = arms_file(arms(who, strip, recipes, json.load(open(os.path.join(PLAYERS, 'joe_v2', 'walk.json'), encoding='utf-8'))))
        return files, bad
    for key, spec in AA.CLIPS.items():
        take = INSTEAD.get(who, {}).get(spec['src'], spec['src']); fr, _r = frames_of(who, take)
        strip('clip_%s.png' % key, [fr[i] for i in FRAMES.get((who, key), spec['frames'])], recipes[take]['dir'], 'frame' if spec['anchor'] == 'settle' or key in LEAPS else spec.get('ground', 'clip'), airborne(key) if key in LEAPS else (), None, files['clip_%s.png' % AA.CARRIES_ON[key]] if key in AA.CARRIES_ON else None)
    table = {'cell': [CELL, CELL], 'scale': SCALE, 'note': 'tools/pixellab/cast_assemble.py; design_speed as in joe_v2/walk.json', 'walks': {}, 'runs': {}}
    JOES = json.load(open(os.path.join(PLAYERS, 'joe_v2', 'walk.json'), encoding='utf-8'))
    for group, rows in GAITS[who].items():
        for key, (take, name, fps) in rows.items():
            fr, resp = frames_of(who, take); step = stride(fr)
            strip(name, fr, recipes[take]['dir'], 'frame')
            table[group][key] = {'file': name, 'what': recipes[take]['note'], 'job': resp.get('id'), 'frames': len(fr), 'fps': fps, 'step_px': round(step * SCALE, 2), 'design_speed': max(round(2 * step * SCALE * fps / len(fr), 1), round(0.9 * JOES[group][key]['design_speed'], 1))}      # (both boots off the floor at the widest: no measuring it. They are as tall as he is)
    files['walk.json'] = table
    files['arms.json'] = arms_file(arms(who, strip, recipes, table))
    return files, bad


# ---- where a weapon that is put away is worn (round 71) ------------------------------------------------------------------------------------------------
# Every strip in which they are upright, frame by frame: [the handle's x, y and turn (of assets/neighbours/stowed.png) on the back, the same on the hip], in px of the cell. Read off the drawing: the middle of the head, and of the chest
# under it. Where they are NOT upright (rolling, tumbling over a rail, falling dead) a drawing cannot be measured from its top down, so the line of the back was read off it by eye (`SPINES`, round 72).
BACKS = ('clip_vault_up', 'clip_walk_up', 'clip_walk_up_diag', 'clip_stairs_up', 'clip_grab_up', 'clip_crouch_grab_up', 'arm_listen', 'arm_knock')
NOT_WORN = ('arm_air_spin', 'walk_test')                                      # (the turn on the spot is only ever played with nothing to take out)
# strip -> (is it their back that is seen: then what is on it lies OVER them, per character {frame: (where the neck meets the back, the waist)}), in px of the cell. A frame that is not here is upright enough to be measured.
SPINES = {
    'arm_roll': (False, {
        'joe': {0: (68, 68, 44, 76), 1: (69, 84, 52, 64), 2: (62, 94, 66, 70), 3: (46, 92, 74, 94), 4: (46, 80, 64, 94)},
        'vivianne': {0: (66, 62, 50, 76), 1: (72, 84, 50, 74), 2: (57, 86, 60, 65), 3: (46, 80, 68, 78), 4: (42, 66, 58, 84)},
        'amina': {0: (66, 58, 52, 78), 1: (76, 74, 56, 74), 2: (76, 88, 74, 66), 3: (58, 92, 78, 76), 4: (54, 92, 74, 94), 5: (52, 74, 60, 92)},
        'alex': {0: (70, 60, 48, 74), 1: (74, 86, 58, 64), 2: (66, 94, 78, 76), 3: (54, 94, 76, 94), 4: (48, 78, 52, 96)}}),
    'clip_vault_over': (True, {
        'joe': {0: (48, 32, 72, 37), 1: (54, 50, 68, 34), 2: (45, 46, 71, 54), 3: (51, 46, 59, 70), 4: (50, 60, 60, 84)},
        'vivianne': {0: (46, 23, 64, 37), 1: (45, 37, 62, 32), 2: (44, 41, 62, 49), 3: (45, 49, 62, 66), 4: (54, 50, 58, 76)},
        'amina': {0: (46, 40, 66, 44), 1: (50, 50, 70, 50), 2: (50, 62, 70, 58), 3: (48, 64, 68, 70), 4: (57, 56, 58, 80)},
        'alex': {0: (48, 26, 70, 42), 1: (48, 36, 74, 40), 2: (50, 52, 72, 38), 3: (52, 46, 68, 72), 4: (57, 46, 60, 78)}}),
    'clip_vault_up': (True, {
        'joe': {5: (54, 38, 62, 68), 6: (52, 32, 70, 58), 7: (50, 24, 73, 48), 8: (45, 25, 74, 30)},
        'vivianne': {5: (60, 40, 64, 61), 6: (56, 36, 66, 50), 7: (54, 34, 69, 38), 8: (48, 28, 65, 27)},
        'amina': {5: (56, 46, 58, 68), 6: (54, 42, 62, 62), 7: (50, 38, 68, 52), 8: (46, 34, 70, 34)},
        'alex': {5: (56, 40, 62, 70), 6: (58, 34, 72, 58), 7: (56, 28, 80, 44), 8: (52, 32, 78, 32)}}),
    'clip_death': (True, {                                                    # (they fall on their face: from there on it is the back that is seen)
        'joe': {5: (74, 96, 46, 96), 6: (74, 98, 44, 98), 7: (74, 98, 44, 98), 8: (74, 98, 44, 98)},
        'vivianne': {4: (72, 98, 50, 98), 5: (74, 98, 50, 98), 6: (74, 98, 52, 98), 7: (74, 98, 52, 98), 8: (74, 98, 52, 98)},
        'amina': {5: (70, 96, 50, 97), 6: (68, 96, 48, 97), 7: (68, 96, 48, 97), 8: (68, 96, 48, 97)},
        'alex': {6: (70, 96, 46, 97), 7: (70, 96, 46, 97), 8: (70, 96, 46, 97)}}),
}


def _middle(a, y0, y1):
    xs = sorted(x for y in range(max(0, int(y0)), min(a.height, int(y1))) for x in range(a.width) if a.getpixel((x, y)) >= 128)
    return xs[len(xs) // 2] if xs else None


MOVING = ('clip_crouch_down', 'clip_pack_kneel', 'clip_hurt', 'clip_vault_', 'clip_death', 'arm_roll')                 # these go from one posture to another; in every other strip the thing keeps ONE angle (it twitched as they walked)


LONG, SMALL = ('003', '012', '013', '014', '017'), ('001', '002', '004')       # (tools/art/neighbours.py ON_BACK / ON_HIP)
OUT, OUT_BENT = 22, 13                                                                    # the furthest any of it may be from the figure, in px of a strip
WINDOW = 48                                                                   # the side of the piece cut out round the hip, in px of a strip
_stowed = {}


def _stow(item, turn, hidden=False):
    """The opaque pixels of a put-away thing round its handle, as the engine shows them: (N, 2) of x, y. `hidden`: without its handle."""
    if (item, turn, hidden) not in _stowed:
        import neighbours as N
        c = N.stowed(item, turn, hidden); side = round(c.width * SCALE)
        a = np.asarray(c.resize((side, side), Image.NEAREST).getchannel('A')) >= 128; ys, xs = np.nonzero(a)
        _stowed[(item, turn, hidden)] = np.stack([xs - side // 2, ys - side // 2], 1)
    return _stowed[(item, turn, hidden)]


def _grown(m, r):
    out = m.copy()
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 1): out |= np.roll(np.roll(m, dx, 1), dy, 0)
    return out


def _reach(body):
    """How far every pixel is from the figure (up to just past OUT)."""
    d = np.where(body, 0, OUT + 1); m = body
    for n in range(1, OUT + 1):
        m = _grown(m, 1); d = np.where(m & (d > n), n, d)
    return d


def _fits(f, place, back):
    """Is a long thing at (x, y, turn, handle hidden) clear of the head and off the floor in this frame, every one of them? Seen from the front it is behind them, so only what shows round them counts; a pixel of air round the head."""
    x, y, turn, hidden = place
    for item in LONG:
        p = _stow(item, turn, bool(hidden)) + (x, y)
        if p[:, 1].max() >= f['feet']: return False
        q = p[(p[:, 0] >= 0) & (p[:, 0] < CELL) & (p[:, 1] >= 0)]
        if len(q) < len(p): return False                                      # (off the picture is further out than anything may hang)
        on = f['body'][q[:, 1], q[:, 0]]; gap = f['reach'][q[:, 1], q[:, 0]][~on]
        if hidden:                                                            # where it begins must be behind them, or a cut end hangs in the air
            along = (q[:, 0] - x) * math.cos(turn * math.tau / H.TURNS) + (q[:, 1] - y) * math.sin(turn * math.tau / H.TURNS)
            if not on[along < along.min() + 5].all(): return False
        elif not back and on.mean() < 0.4: return False                       # ON the back, not beside it (the owner: "the weapons aren't really attached on the back they are floating")
        if len(gap) and gap.max() > (OUT_BENT if hidden else OUT): return False                          # nor "hanging way too far out"
        if (f['head2'][q[:, 1], q[:, 0]] & (True if back else ~f['body'][q[:, 1], q[:, 0]])).any(): return False
    return True


def _back_places(f, back, upright):
    """Every place tried for a long thing, the best first: across the back with its handle over the far shoulder. Where they bend so far forward that the handle would come out beside the face, it is out of sight behind the head (the
    owner, of the first ones: "the handle of the weapon seemingly goes through the characters head"); folded up it lies flatter, off the floor."""
    x, y = f['chest'], f['top'] + 19
    if back:
        for down in (0, 3, 6, 9, 12):
            for turn in (4, 3, 2, 1):
                for dx in (12, 14, 16, 18, 20): yield (x - dx, y + down, turn, 0)
        return
    if upright:
        for turn, dx in ((8, 11), (8, 12), (8, 13), (9, 12), (9, 13), (9, 14), (9, 15), (9, 16), (9, 17), (9, 18)):
            for dy in (0, 2, 4): yield (x + dx, y + dy, turn, 0)
    for turn in (8, 9, 10, 11):
        for on in (*range(0, 24, 2), *range(-2, -14, -2)):                    # further up the back until no more than a short end of it shows below
            a = turn * math.tau / H.TURNS; yield (x + 11 - round(on * math.cos(a)), y - round(on * math.sin(a)), turn, 1)


def _read(strip, i, who):
    im = strip.crop((i * CELL, 0, (i + 1) * CELL, CELL)); body = np.asarray(im.getchannel('A')) >= 128
    if not body.any(): return None
    a = im.getchannel('A'); rows = np.nonzero(body.any(1))[0]; t, b = int(rows[0]), int(rows[-1]) + 1; full = min(1.0, (b - t) / 78.0)       # (crouched they are shorter: the head keeps its size, the rest folds)
    head, chest, low = _middle(a, t + 6, t + 22), _middle(a, t + 30, t + 30 + 18 * full), _middle(a, t + 24 + 26 * full, t + 24 + 33 * full)
    if None in (head, chest, low): return None
    hm = body.copy(); hm[t + 20:] = False; hm[:, :max(0, head - 16)] = False; hm[:, head + 17:] = False
    return {'im': im, 'body': body, 'top': t, 'feet': b, 'full': full, 'head': head, 'chest': chest, 'low': low, 'head2': _grown(hm, 1), 'reach': _reach(body)}


def _arm(f, who, hip, side):
    """The near arm where it passes the hip, cut out of the drawing: it goes OVER what hangs there (the engine lays this piece on top)."""
    x, y = hip; out = Image.new('L', (CELL, CELL), 0)
    hands = [p for p in H.hands(who, f['im']) if len(p) >= 12]
    near = [p for p in hands if abs(sum(q[0] for q in p) / len(p) - x) < 24 and abs(sum(q[1] for q in p) / len(p) - y) < 24]
    if near:
        hand = min(near, key=lambda p: side * sum(q[0] for q in p) / len(p))
        cx, cy = sum(q[0] for q in hand) / len(hand), sum(q[1] for q in hand) / len(hand); sx, sy = f['chest'] - side * 12, f['top'] + 24 + 12 * f['full']
        ImageDraw.Draw(out).line([(cx, cy), (sx, sy)], fill=255, width=9)
        for q in hand: out.putpixel(q, 255)
    keep = Image.new('RGBA', (CELL, CELL)); keep.paste(f.get('shown', f['im']), (0, 0), Image.composite(f['im'].getchannel('A'), Image.new('L', (CELL, CELL)), out))
    return keep.crop((x - WINDOW // 2, y - WINDOW // 2, x + WINDOW // 2, y + WINDOW // 2))


def _laid(spine, name, over, feet):
    """The row of a frame whose back was read by eye (`SPINES`). Over a rail the long thing lies as it does upright: across the back, its handle over the far shoulder, beside the head. Curled up its handle is out
    of sight behind them and the rest runs down the back from the neck. The small one stays at the waist, along the thigh."""
    sx, sy, hx, hy = spine; n = math.hypot(hx - sx, hy - sy); dx, dy = (hx - sx) / n, (hy - sy) / n; bx, by = -dy, dx     # d: down their back, b: out of it (upright: to the left)
    along = math.atan2(dy, dx) * H.TURNS / math.tau; flat = name.startswith('clip_death')
    if flat:                                                                  # the whole of it, its handle against the shoulder and the rest down the back and the legs
        hid, turn, x, y = 0, round(along - 1) % H.TURNS, sx + dx * 8 + bx * 6, sy + dy * 8 + by * 6
    elif name.startswith('clip_vault'):
        hid, turn = 0, round(along - 1.6) % H.TURNS; side = 13 if name.startswith('clip_vault_up') else 10; x, y = sx + bx * side - dx * 3, sy + by * side - dy * 3
    else:
        hid, turn = 1, round(along) % H.TURNS; a = turn * math.tau / H.TURNS; q = _stow('014', turn, True); cut = (q[:, 0] * math.cos(a) + q[:, 1] * math.sin(a)).min()
        x, y = sx + bx * 8 - math.cos(a) * cut, sy + by * 8 - math.sin(a) * cut
    x, y = round(x), round(y)
    while max(_stow(item, turn, bool(hid))[:, 1].max() for item in LONG if item != '012' or not flat) + y >= feet: y -= 1      # (nothing goes through the floor; a golf club has a seat of its own, below)
    hip = round(along) % H.TURNS; gx, gy = round(hx - dx * 2 - bx * (5 if flat else 2)), round(hy - dy * 2 - by * (5 if flat else 2))
    while max(_stow(item, hip)[:, 1].max() for item in SMALL) + gy >= feet: gy -= 1
    row = [x, y, turn, gx, gy, hip, hid, int(over)]
    if flat:                                                                  # the longest, with a head that hangs: further up the back and clear of the floor (the owner: "gangly... so it's not so far below the feet")
        cx, cy = x - round(dx * 6), y - round(dy * 6)
        while _stow('012', turn)[:, 1].max() + cy >= feet + 2: cy -= 1
        row.append([cx, cy])
    return row


def worn(strip, back, steady, who, name, bad):
    """([[x, y, turn on the back, x, y, turn on the hip] or None a frame], the arm's piece a frame)."""
    over, eye = SPINES.get(name[:-4], (False, {})); eye = eye.get(who, {})
    fs = [None if i in eye else _read(strip, i, who) for i in range(strip.width // CELL)]; seen = [f for f in fs if f]; rows, arms = [_laid(eye[i], name, over, CELL) if i in eye else None for i in range(len(fs))], [None] * len(fs)
    if not seen: return rows, arms
    if who == 'joe':                                                          # (read off the drawing, shown in the clothes of the strip it lies over)
        shown = JL.clean(strip)
        for i, f in enumerate(fs):
            if f: f['shown'] = shown.crop((i * CELL, 0, (i + 1) * CELL, CELL))
    pick = {}
    for group in ([seen] if steady else [[f] for f in seen]):                # one way of wearing it for the whole strip, or it twitches as they walk
        lean = sorted(f['head'] - f['chest'] for f in group)[len(group) // 2]
        tries = list(zip(*[list(_back_places(f, back, lean < 7)) for f in group]))
        good = next((k for k, places in enumerate(tries) if all(_fits(f, pl, back) for f, pl in zip(group, places))), None)
        if good is None: bad.append('%s %s: nowhere on the back is clear of the head and the floor' % (who, name)); good = len(tries) - 1
        for f, pl in zip(group, tries[good]): pick[id(f)] = pl
    side = -1 if back else 1                                                  # the NEAR hip: on the left as they face right, on the right once their back is turned
    for i, f in enumerate(fs):
        if f is None: continue
        fold = f['full'] < 0.86
        hip = (f['low'] - side * (8 if not fold else 6), min(f['feet'] - 15, round(f['top'] + 24 + (24 if not fold else 22) * f['full'])))
        rows[i] = list(pick[id(f)][:3]) + [hip[0], hip[1], (9 if f['full'] < 0.74 else 7) if fold and not back else 6, pick[id(f)][3], int(back)]
        arms[i] = _arm(f, who, hip, side)
    return rows, arms


def wear(who, files, bad):
    folder, out, pieces = os.path.join(PLAYERS, who + '_v2'), {}, {}
    names = {n for n in os.listdir(folder) if n.endswith('.png')} | {n for n in files if n.endswith('.png')}
    for n in sorted(names):
        if not n.startswith(('clip_', 'arm_', 'walk_', 'run_', 'idle')) or n.startswith(NOT_WORN) or 'preview' in n or 'native' in n: continue
        im = files.get(n) or Image.open(os.path.join(JL.RAW if who == 'joe' else folder, n)).convert('RGBA')
        if im.height == CELL and im.width % CELL == 0: out[n], pieces[n] = worn(im, n.startswith(BACKS), not n.startswith(MOVING), who, n, bad)
    sheet = Image.new('RGBA', (WINDOW * max(len(p) for p in pieces.values()), WINDOW * len(pieces)))
    for y, n in enumerate(sorted(pieces)):
        for x, c in enumerate(pieces[n]):
            if c: sheet.paste(c, (x * WINDOW, y * WINDOW))
    files['wear_arm.png'] = sheet
    files['wear.json'] = {'note': 'tools/pixellab/cast_assemble.py: [x, y, turn on the back, x, y, turn on the hip, 1 = the handle on the back is out of sight behind the head, 1 = it is their back that is seen, so what is on it lies over them, and on a body flat on its face a seat for the golf club alone] a frame; arm = the row of wear_arm.png with the near arm where it passes the hip', 'window': WINDOW,
                          'arm': {n: y for y, n in enumerate(sorted(pieces))}, 'strips': out}


def main(argv):
    bad = []
    for who in DONE:
        files, faults = build(who); bad += faults
        files = {n: EY.even(HA.whole(o, who, n), who) if n.endswith('.png') else o for n, o in files.items()}      # (every eye the same width, round 90)
        wear(who, files, bad)
        for name, obj in files.items():
            p = os.path.join(PLAYERS, who + '_v2', name)
            if isinstance(obj, dict):
                same = os.path.exists(p) and json.load(open(p, encoding='utf-8')) == json.loads(json.dumps(obj))
            else:
                same = JL.same(name, obj) if who == 'joe' else os.path.exists(p) and Image.open(p).size == obj.size and Image.open(p).convert('RGBA').tobytes() == obj.tobytes()
            if same: continue
            if '--check' in argv: bad.append('STALE %s_v2/%s' % (who, name))
            elif isinstance(obj, dict): json.dump(obj, open(p, 'w', encoding='utf-8'), indent=1)
            elif who == 'joe': JL.save(name, obj)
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

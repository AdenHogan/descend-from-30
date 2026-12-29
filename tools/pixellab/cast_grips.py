#!/usr/bin/env python3
"""WHAT THEY HOLD, AND WHERE (round 70): the clips the players fight, aim and light their way with, and where the fist is in every frame of them, found on the drawing itself.

Every piece of skin in a frame but the face is a hand. Which one holds the thing, and which way the thing points, is each clip's own rule (`ARMS`); `FIX` is for a frame where the drawing hides it. cast_assemble.py writes
the strips and the table (assets/players/<who>_v2/arms.json); scripts/hand_drawn_overlay.gd lays the thing in the fist from assets/neighbours/held.png, the same drawings the neighbours hold.

    python3 tools/pixellab/cast_grips.py who out.png [clip ...]     every clip with something in the hand, 3x, to look at (free)"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art')]
import anim_assemble as AA  # noqa: E402
import cast_order as O  # noqa: E402
import joe_gait as G  # noqa: E402
from PIL import Image, ImageChops, ImageDraw, ImageStat  # noqa: E402

SKIN = {'joe': ('f0d8be', 'd4b094', 'b08c72'), 'vivianne': ('f3c9a6', 'dca07c'), 'amina': ('aa6a3e', '86502e', '623522'), 'alex': ('8c5a44', '6c4232', 'a87a5c')}
AHEAD, BEHIND, BOTH, HIGH = 'ahead', 'behind', 'both', 'high'                                          # the hand furthest to the right / to the left (they are drawn facing right)

# clip: the take, its frames (LOOP = the stretch that closes best on itself), pace, and for each frame [which hand, degrees]: 0 = ahead, -90 = straight up, 90 = down. One entry = the same for every frame. No `grip` = empty hands.
LOOP = 'loop'
ARMS = {
    'hold_idle': {'src': 'hold_idle', 'frames': [4, 5, 6, 7, 8, 7, 6, 5], 'fps': 6.0, 'loop': True, 'grip': [(AHEAD, -62)], 'what': 'a weapon in the fist, standing ready'},
    'hold_walk': {'src': 'hold_walk', 'frames': LOOP, 'fps': 9.0, 'loop': True, 'gait': True, 'grip': [(AHEAD, -62)], 'what': 'walking with a weapon up'},
    'hold_run': {'src': 'hold_run', 'frames': LOOP, 'fps': 13.0, 'loop': True, 'gait': True, 'grip': [(AHEAD, -50)], 'what': 'running with a weapon'},
    'hold2_idle': {'src': 'hold2_idle', 'frames': [4, 5, 6, 7, 8, 7, 6, 5], 'fps': 6.0, 'loop': True, 'grip': [(BOTH, -30)], 'what': 'a bat in both hands, standing ready'},      # (owner, round 70b: the heavy ones are held in two: neighbours.py TWO_HANDED)
    'hold2_walk': {'src': 'hold2_walk', 'frames': LOOP, 'fps': 9.0, 'loop': True, 'gait': True, 'grip': [(BOTH, -30)], 'what': 'walking with a bat in both hands'},
    'hold2_run': {'src': 'hold2_run', 'frames': LOOP, 'fps': 13.0, 'loop': True, 'gait': True, 'grip': [(BOTH, -30)], 'what': 'running with a bat in both hands'},
    'swing_bat': {'src': 'swing_heavy_n', 'frames': [5, 6, 7, 8, 8], 'grip': [(BEHIND, -110), (BEHIND, -120), (BOTH, -15), (BOTH, 15), (BOTH, 30)], 'what': 'the heavy blow: both hands up beside the ear, then down through, both on it to the end'},
    'swing_sword': {'src': 'swing_slash', 'frames': [3, 4, 5, 6, 7], 'grip': [(BEHIND, -110), (AHEAD, -8), (AHEAD, 8), (AHEAD, 20), (AHEAD, 35)], 'what': 'the cut: one arm up and back, then across'},
    'swing_knife': {'src': 'swing_stab', 'frames': [3, 4, 5, 6], 'grip': [(AHEAD, -20), (AHEAD, 0), (AHEAD, 0), (AHEAD, -10)], 'what': 'the stab: straight out and back'},
    'gun_idle': {'src': 'gun_idle', 'frames': [3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'fps': 6.0, 'loop': True, 'grip': [(AHEAD, 0)], 'what': 'the gun held out, standing'},
    'gun_walk': {'src': 'gun_walk', 'frames': LOOP, 'fps': 9.0, 'loop': True, 'gait': True, 'grip': [(AHEAD, 0)], 'what': 'walking behind the gun'},
    'gun_run': {'src': 'gun_run', 'frames': LOOP, 'fps': 13.0, 'loop': True, 'gait': True, 'grip': [(AHEAD, -45)], 'what': 'running, the gun held to the chest'},
    'gun_shoot': {'src': 'gun_shoot', 'frames': [2, 3, 4, 5, 6, 7], 'grip': [(AHEAD, 0), (AHEAD, -18), (AHEAD, -40), (AHEAD, -18), (AHEAD, 0), (AHEAD, 0)], 'what': 'the shot: the hands jump and settle'},
    'torch_idle': {'src': 'torch_idle_n', 'frames': [3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'fps': 6.0, 'loop': True, 'grip': [(AHEAD, 0)], 'what': 'the torch held out, standing'},
    'torch_walk': {'src': 'torch_walk_n', 'frames': LOOP, 'fps': 9.0, 'loop': True, 'gait': True, 'grip': [(AHEAD, 0)], 'what': 'walking behind the torch'},
    'torch_run': {'src': 'torch_run_n', 'frames': LOOP, 'fps': 13.0, 'loop': True, 'gait': True, 'grip': [(AHEAD, 0)], 'what': 'running behind the torch'},
    'draw_back': {'src': 'draw_back', 'frames': [2, 4, 6, 7, 8], 'grip': [None, None, None, (AHEAD, -105), (AHEAD, -62)], 'what': 'a long weapon off the back (backwards: put away); while there is no fist for it, it is still where it is worn'},
    'draw_gun': {'src': 'draw_gun', 'frames': [1, 3, 6, 7, 8], 'grip': [None, None, (HIGH, 45), (HIGH, 0), (HIGH, 0)], 'what': 'the gun out of the holster on the near hip, with the near hand'},
    'draw_blade': {'src': 'draw_blade', 'frames': [2, 4, 5, 7, 8], 'grip': [None, None, (AHEAD, 150), (AHEAD, -120), (AHEAD, -62)], 'what': 'a knife or a hammer across the body, off the near hip'},
    'draw_hip': {'src': 'draw_hip', 'frames': [1, 3, 5, 6, 7], 'grip': [None, None, (AHEAD, 15), (AHEAD, 0), (AHEAD, 0)], 'what': 'the torch, or anything else, out of a pocket'},
    'throw': {'src': 'throw', 'frames': [3, 4, 5, 6, 7], 'what': 'the overhand throw'},
    'shove': {'src': 'shove', 'frames': [2, 3, 4, 5, 6, 7], 'what': 'both hands flat, shoving'},
    'kick': {'src': 'kick', 'frames': [2, 6, 7, 7, 8], 'what': 'the shove at something low: a boot out and down'},
    'air_spin': {'src': 'lash', 'frames': [1, 2, 3, 4, 5, 6, 7, 8], 'fps': 9.0, 'drive': 'main', 'what': 'the turn on the spot (changing between searching and fighting)'},
    'roll': {'src': 'roll', 'frames': [2, 3, 4, 5, 6, 7, 8], 'fps': 9.0, 'drive': 'main', 'what': 'the dive roll'},
    'listen': {'src': 'listen', 'frames': [1, 2, 3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'fps': 8.0, 'loop': True, 'loop_from': 3, 'what': 'a hand to the ear, leaning in'},
    'knock': {'src': 'knock', 'frames': [1, 2, 3, 4, 5, 6, 7, 8], 'fps': 10.0, 'what': 'knocking at a door'},
    'hide_curled': {'src': 'hide_curled', 'frames': [3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'fps': 4.0, 'loop': True, 'what': 'hidden, sitting small'},
    'hide_upright': {'src': 'hide_upright', 'frames': [1, 2, 3, 4, 5, 6, 7, 8, 7, 6, 5, 4, 3, 2], 'fps': 4.0, 'loop': True, 'what': 'hidden, shut in'},
    'hide_flat': {'src': 'hide_flat', 'frames': [3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'fps': 4.0, 'loop': True, 'what': 'hidden, flat to the wall'},
}
FIX = {}                                                                     # (who, take, frame): (x, y) on the service's canvas
OTHER = {'joe': {'torch_run_n': 'torch_run_n2', 'swing_stab': 'swing_stab_n'},      # {who: {take: the second take that is used}}
         'vivianne': {'hold_idle': 'hold_idle_b', 'swing_slash': 'swing_slash_b', 'hide_flat': 'hide_flat_b', 'swing_heavy_n': 'swing_heavy_n2'},
         'amina': {'draw_gun': 'draw_gun_n2', 'swing_heavy_n': 'swing_heavy_n2'}, 'alex': {'draw_gun': 'draw_gun_n2', 'listen': 'listen_b', 'swing_heavy_n': 'swing_heavy_n2', 'swing_stab': 'swing_stab_n'}}
INSTEAD = {'joe': {'gun_shoot': [2, 3, 4, 5, 6, 6], 'throw': [4, 5, 6, 7], 'air_spin': [1, 3, 4, 5, 6, 7, 8]}, 'vivianne': {'kick': [2, 5, 6, 6, 7], 'draw_gun': [2, 3, 5, 6, 8], 'torch_run': [2, 3, 4, 5], 'swing_bat': [4, 5, 6, 7, 8]}, 'alex': {'draw_back': [1, 2, 6, 7, 8], 'torch_run': [5, 6, 7, 8], 'torch_idle': [5, 6, 7, 8, 7, 6], 'swing_knife': [2, 3, 4, 5], 'throw': [4, 5, 6, 7], 'swing_sword': [4, 5, 6, 7, 8], 'gun_shoot': [4, 5, 6, 5, 7, 8]}, 'amina': {'kick': [2, 5, 6, 6, 7], 'draw_gun': [1, 3, 5, 6, 7], 'swing_bat': [4, 5, 6, 7, 8], 'swing_sword': [3, 5, 6, 7, 8], 'swing_knife': [4, 5, 4, 5], 'torch_run': [5, 6, 7, 8], 'hold_run': [5, 6, 7, 8], 'gun_shoot': [2, 3, 4, 5, 6, 6], 'throw': [4, 5, 6, 7]}}      # {who: {clip: other frames of their take}}: a hand let drop, a longer wind-up, a streak painted across one frame
TURNS = 24                                                                   # held.png's angles (tools/art/neighbours.py ANGLES)


def frames_of(who, take):
    p = os.path.join(O.OUT, who, OTHER.get(who, {}).get(take, take), 'response.json')
    return [swept(f.convert('RGBA')) for f in AA.raw_frames(json.load(open(p, encoding='utf-8')))] if os.path.exists(p) else None


def still(who, d):
    return (G.turn_canvas(d) if who == 'joe' else Image.open(O.path_of(who, d))).convert('RGBA')


def swept(f):
    """The frame without the specks the service leaves in the air (dust, a spark): every piece of eight pixels or fewer that touches nothing."""
    f = f.copy(); px = f.load(); on = {(x, y) for y in range(f.height) for x in range(f.width) if px[x, y][3] > 0}
    while on:
        todo, part = [on.pop()], []
        while todo:
            x, y = todo.pop(); part.append((x, y))
            for q in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                if q in on: on.discard(q); todo.append(q)
        if len(part) <= 8:
            for q in part: px[q] = (0, 0, 0, 0)
    return f


def hands(who, f):
    """Every hand in a frame as its list of pixels: the pieces of skin that are not the one round the eyes."""
    cols = {tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in SKIN[who]}; px = f.load(); w, h = f.size
    on = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] >= 128 and px[x, y][:3] in cols}; parts = []
    eyes = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] >= 128 and px[x, y][:3] == (0, 0, 0)]
    box = f.getchannel('A').getbbox(); eyes = [e for e in eyes if e[1] < box[1] + (box[3] - box[1]) * 0.45]      # (Joe's boots are black too)
    while on:
        todo, part = [on.pop()], []
        while todo:
            x, y = todo.pop(); part.append((x, y))
            for q in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                if q in on: on.discard(q); todo.append(q)
        parts.append(part)
    if eyes:
        ex, ey = sum(e[0] for e in eyes) / len(eyes), sum(e[1] for e in eyes) / len(eyes)
        parts = [p for p in parts if min(abs(x - ex) + abs(y - ey) for x, y in p) > 6]
    return [p for p in parts if len(p) >= 4]


def fist(who, take, i, f, which):
    """The middle of the hand that holds the thing, a pixel of its own, or None."""
    if (who, take, i) in FIX: return FIX[(who, take, i)]
    hs = hands(who, f)
    if not hs: return None
    if which == BOTH:                                                        # one fist behind the other on the same handle: the front one, wherever the two run together
        h = [q for p in hs for q in p]; end = max(q[0] for q in h); h = [q for q in h if q[0] >= end - 3]
        mx, my = sum(q[0] for q in h) / len(h), sum(q[1] for q in h) / len(h)
        return min(h, key=lambda q: (abs(q[0] - mx) + abs(q[1] - my), q))
    h = min(hs, key=lambda p: min(q[1] for q in p)) if which == HIGH else max(hs, key=lambda p: max(q[0] for q in p)) if which == AHEAD else min(hs, key=lambda p: min(q[0] for q in p))
    mx, my = sum(q[0] for q in h) / len(h), sum(q[1] for q in h) / len(h)
    return min(h, key=lambda q: (abs(q[0] - mx) + abs(q[1] - my), q))


def best_loop(fr):
    """The stretch of a take (after its first two frames, which are the still coming to life) whose next frame is most like its first."""
    def far(a, b): return sum(ImageStat.Stat(ImageChops.difference(a.convert('RGB'), b.convert('RGB'))).sum)
    best = None
    for a in range(2, len(fr) - 4):
        for n in range(4, len(fr) - a):
            d = far(fr[a + n], fr[a]) / float(sum(far(fr[i], fr[i + 1]) for i in range(a, a + n)) / n)      # against the clip's own frame-to-frame change
            if best is None or d < best[0]: best = (d, list(range(a, a + n)))
    return best[1]


def clip(who, name):
    """(frames as pictures, their numbers, [[x, y, turn] or None a frame]) or None when the take is not back."""
    spec = ARMS[name]; fr = frames_of(who, spec['src'])
    if fr is None: return None
    order = INSTEAD.get(who, {}).get(name) or (best_loop(fr) if spec['frames'] == LOOP else spec['frames']); grips = []
    for k, i in enumerate(order):
        if 'grip' not in spec: grips.append(None); continue
        g = spec['grip'][k if len(spec['grip']) > 1 else 0]
        if g is None: grips.append(None); continue
        which, deg = g; at = fist(who, spec['src'], i, fr[i], which)
        grips.append([at[0], at[1], round(deg / (360.0 / TURNS)) % TURNS] if at else None)
    return [fr[i] for i in order], order, grips


def main(who, out, *names):
    import neighbours as N
    Z, W, H = 3, 88, 66; names = names or list(ARMS)
    held = {'swing_bat': '014', 'hold2_idle': '014', 'hold2_walk': '013', 'hold2_run': '017', 'swing_sword': '003', 'swing_knife': '001', 'hold_idle': '014', 'hold_walk': '003', 'hold_run': '013'}
    pic = Image.new('RGB', (W * Z * 8, (H * Z + 14) * len(names)), (96, 96, 104)); pen = ImageDraw.Draw(pic)
    for r, n in enumerate(names):
        c = clip(who, n); top = r * (H * Z + 14)
        if c is None: pen.text((4, top), n + ': NOT BACK', fill='red'); continue
        fr, order, grips = c; pen.text((4, top), '%s %s%s' % (n, order, '' if all(grips) or 'grip' not in ARMS[n] else '  NO FIST in ' + str([i for i, g in zip(order, grips) if not g])), fill='white')
        for x, (f, g) in enumerate(zip(fr[:8], grips)):
            big = Image.new('RGBA', (f.width + 40, f.height + 40)); big.paste(f, (20, 20))
            if g:
                h = N.held(held.get(n, '004' if n.startswith('gun') else 'torch'), g[2]); big.alpha_composite(h, (g[0] + 20 - N.WMID, g[1] + 20 - N.WMID))
            a, b = (big.width - W) // 2, big.height - 22 - H
            t = big.crop((a, b, a + W, b + H)).resize((W * Z, H * Z), Image.NEAREST); pic.paste(t, (x * W * Z, top + 14), t)
    pic.save(out)


if __name__ == '__main__':
    main(*sys.argv[1:])

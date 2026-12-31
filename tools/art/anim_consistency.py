#!/usr/bin/env python3
"""THE ANIMATION CONSISTENCY CHECK (owner 2026-11-29: "search for inconsistencies in the animations"): reads the strips and SpriteFrames ON DISK and the scripts that play them, and reports where they
disagree. Writes docs/ANIMATION_CONSISTENCY.md and exits non-zero if any HARD check fails.

    python3 tools/art/anim_consistency.py

Checks
  names     every animation NAME a script plays on the player / an enemy exists in that sprite's SpriteFrames (all four players, all six kinds)
  parity    the four players have the same strips with the same frame counts and cell size; every monster has its six animations
  loop      a looping animation's last frame is as close to its first as to its neighbours (no pop at the seam)
  pops      no frame-to-frame jump in a gait that is far outside the rest of that strip
  stand     standing / walking frames keep the feet on the cell's bottom row; the figure's height is within a few px across the four players
  strike    an enemy's Attack: the strike frame ENDS when the script's attack timer delivers the blow
  colours   no strip uses a colour the character's other strips never do (a stale or half-regenerated strip)
"""
import glob
import json
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
PL = os.path.join(ROOT, 'assets', 'players')
MO = os.path.join(ROOT, 'assets', 'monsters')
hard, soft = [], []


def strip_frames(path, cell):
    im = np.array(Image.open(path).convert('RGBA'))
    n = max(1, im.shape[1] // cell[0])
    return [im[:, i * cell[0]:(i + 1) * cell[0]] for i in range(n)]


def tres_anims(path):
    txt = open(path).read()
    out = {}
    for m in re.finditer(r'\{\s*"frames": \[(.*?)\],\s*"loop": (\w+),\s*"name": &"([^"]+)",\s*"speed": ([\d.]+)', txt, re.S):
        durs = [float(d) for d in re.findall(r'"duration": ([\d.]+)', m.group(1))]
        out[m.group(3)] = dict(n=len(durs), durs=durs, speed=float(m.group(4)), loop=m.group(2) == 'true')
    return out


def diff(a, b):
    ma, mb = a[..., 3] > 0, b[..., 3] > 0
    return float(np.logical_xor(ma, mb).sum()) + float((np.abs(a[..., :3].astype(int) - b[..., :3].astype(int)).sum(2) * (ma & mb)).sum()) / 255.0


def played_names(files):
    names = set()
    for f in files:
        for m in re.finditer(r'(?:animated_sprite|spr|sprite)\.play\(\s*"([A-Za-z_]+)"', open(f).read()):
            names.add(m.group(1))
    return names


def main():
    pj = json.load(open(os.path.join(PL, 'players.json')))
    cell = tuple(pj['cell'])
    mj = json.load(open(os.path.join(MO, 'monsters.json')))
    # ---- names
    pl_scripts = [os.path.join(ROOT, 'scripts', n) for n in ('player.gd', 'stair_pan.gd', 'balcony_pan.gd', 'player_corpse.gd', 'player_rig.gd')]
    pl_names = played_names([f for f in pl_scripts if os.path.exists(f)])
    for who in pj['players']:
        have = set(tres_anims(os.path.join(PL, who + '_frames.tres')))
        for n in sorted(pl_names - have):
            hard.append('names: scripts play "%s" on the player but %s has no such animation' % (n, who))
    mo_names = played_names(glob.glob(os.path.join(ROOT, 'scripts', 'enemy_zombie_*.gd')))
    for kind in mj:
        have = set(tres_anims(os.path.join(MO, kind + '_frames.tres')))
        for n in sorted(mo_names - have):
            if n[0].isupper():
                hard.append('names: enemy scripts play "%s" but %s has no such animation' % (n, kind))
    # ---- parity
    ref = pj['players']['joe']['rows']
    for who, meta in pj['players'].items():
        if set(meta['rows']) != set(ref):
            hard.append('parity: %s has different strips from joe (%s)' % (who, sorted(set(meta['rows']) ^ set(ref))))
        for k, (r, n) in meta['rows'].items():
            if ref.get(k) and n != ref[k][1]:
                hard.append('parity: %s %s has %d frames, joe has %d' % (who, k, n, ref[k][1]))
    for kind, info in mj.items():
        want = {'Idle', 'Walk', 'Attack', 'Hit', 'Death', 'Dead_Dead'}
        if kind in ('standard', 'overgrown', 'rotten'):                      # the Servant that lies in a flat and gets up (enemy_zombie_standard.gd `start_riser`): its own strip since round 59
            want.add('Rise')
        if set(info['files']) != want:
            hard.append('parity: %s has the wrong strips (%s)' % (kind, sorted(set(info['files']) ^ want)))
    # ---- loop seams and pops (players)
    figures = {}
    for who in pj['players']:
        for key in pj['players'][who]['files']:
            frs = strip_frames(os.path.join(PL, who, key + '.png'), cell)
            an = [a for a, k in pj['alias'].items() if k == key][0]
            loop = tres_anims(os.path.join(PL, who + '_frames.tres')).get(an, {}).get('loop', True)
            ds = [diff(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs))]
            if loop and len(frs) >= 4 and key not in ('death', 'roll', 'air_spin', 'idle', 'crouch_idle', 'listen', 'hide_inside', 'hide_in', 'hide_behind', 'hide_flat', 'hide_dark'):
                top = max(ds[:-1])      # small sinusoids snap to pixels unevenly, so the seam is judged against the LARGEST step, not the median
                if ds[-1] > 1.5 * top + 20:
                    soft.append('loop: %s %s: the seam (last -> first) differs by %.0f against a largest step of %.0f' % (who, key, ds[-1], top))
            if key in ('walk', 'run', 'crouch_walk', 'gun_walk', 'gun_run'):
                med = float(np.median(ds)) or 1.0
                for i, d in enumerate(ds):
                    if d > 2.6 * med + 30:
                        soft.append('pops: %s %s frame %d -> %d jumps by %.0f (typical %.0f)' % (who, key, i, (i + 1) % len(frs), d, med))
            if key in ('idle', 'walk', 'run', 'crouch_idle', 'crouch_walk', 'hold_bat_idle', 'torch_idle'):
                tops, feet = [], []
                for f in frs:
                    ys = np.nonzero((f[..., 3] > 0).any(axis=1))[0]
                    tops.append(ys.min()); feet.append(ys.max())
                if min(feet) < cell[1] - 6:
                    soft.append('stand: %s %s: the lowest foot rises to row %d of %d (a gait lifts a foot; the other must stand on the floor)' % (who, key, min(feet), cell[1] - 1))
                figures.setdefault(key, {})[who] = (min(tops), max(feet))
    for key, d in figures.items():
        tops = [t for t, _ in d.values()]
        if max(tops) - min(tops) > 7:
            soft.append('stand: %s: the figure tops differ by %d px across the four players (%s)' % (key, max(tops) - min(tops), ', '.join('%s %d' % (w, t) for w, (t, _) in d.items())))
    # ---- colours: a strip with colours the character's idle never uses (beyond items / blood)
    for who in pj['players']:
        base = set()
        for key in ('idle', 'walk', 'run', 'crouch_idle'):
            for f in strip_frames(os.path.join(PL, who, key + '.png'), cell):
                a = f[f[..., 3] > 200][:, :3]
                base |= {tuple(c) for c in a}
        for key in pj['players'][who]['files']:
            if key in ('death', 'hurt'):
                continue
            used = set()
            for f in strip_frames(os.path.join(PL, who, key + '.png'), cell):
                a = f[f[..., 3] > 200][:, :3]
                used |= {tuple(c) for c in a}
            stray = used - base
            if len(stray) > 0.45 * max(1, len(used)):
                soft.append('colours: %s %s uses %d of %d colours the idle / walk / run never do (a stale strip?)' % (who, key, len(stray), len(used)))
    # ---- face: the face must be the SAME PIXELS in every frame of a walk / run (owner 2026-12-02: "the faces are melty... like clay-face"); only a blink may change it
    for who in pj['players']:
        for key in ('walk', 'run', 'gun_walk', 'torch_walk', 'hold_bat_walk'):
            if key not in pj['players'][who]['files']:
                continue
            frs = strip_frames(os.path.join(PL, who, key + '.png'), cell)
            crops = []
            for f in frs:
                a_ = f[..., 3] > 0
                ys = np.nonzero(a_.any(axis=1))[0]
                top = int(ys.min())
                row = a_[top + 2]
                xs = np.nonzero(row)[0]
                # the face block: 20 columns x 22 rows below the crown, registered on the crown's pixel row and the head's right-hand edge at the eyes
                eye = np.argwhere((f[..., 0] == 26) & (f[..., 1] == 18) & (f[..., 2] == 34) & (f[..., 3] > 0))
                eye = eye[(eye[:, 0] > top) & (eye[:, 0] < top + 24)]
                if len(eye) == 0:
                    crops.append(None)
                    continue
                ey, ex = int(eye[:, 0].min()), int(eye[:, 1].min())
                crops.append(f[ey - 6:ey + 10, ex - 4:ex + 14].copy())
            ok = [c_ for c_ in crops if c_ is not None and c_.shape[0] == 16]
            if len(ok) >= 2:
                worst = max(diff(ok[0], c_) for c_ in ok[1:])
                if worst > 40:
                    soft.append('face: %s %s: the face differs between frames by up to %.0f (it should be the same pixels each frame)' % (who, key, worst))
    # ---- the strike (enemies)
    timers = {'standard': 0.8, 'longarm': 0.77, 'spitter': 0.8, 'crawler': 0.8, 'crawler_half': 0.5, 'big': 1.2}
    for kind, want in timers.items():
        an = tres_anims(os.path.join(MO, kind + '_frames.tres')).get('Attack')
        if not an:
            continue
        t = sum(an['durs'][:5]) / an['speed']                               # the end of frame 4 (the strike frame), in seconds
        if abs(t - want) > 0.06:
            hard.append('strike: %s lands its blow at %.2f s in the script but the strike frame ends at %.2f s' % (kind, want, t))
        if kind == 'longarm' and len(an['durs']) >= 8:                      # the Chimera's WHITE lash: the second blow, as frame 7 ends
            t2 = sum(an['durs'][:8]) / an['speed']
            if abs(t2 - 1.09) > 0.06:
                hard.append('strike: longarm lands its second blow at 1.09 s in the script but the white lash\'s strike frame ends at %.2f s' % t2)
        if an['loop']:
            soft.append('strike: %s Attack loops (it should play once)' % kind)
    # ---- report
    md = ['# Animation consistency (GENERATED by `tools/art/anim_consistency.py`; do not hand-edit)\n']
    md.append('HARD failures (the game would show a wrong or missing animation): **%d**; SOFT findings (look at them): **%d**\n' % (len(hard), len(soft)))
    md += ['## Hard\n'] + (['- ' + h for h in hard] or ['- none']) + ['\n## Soft\n'] + (['- ' + s for s in soft] or ['- none'])
    open(os.path.join(ROOT, 'docs', 'ANIMATION_CONSISTENCY.md'), 'w').write('\n'.join(md) + '\n')
    print('hard %d, soft %d' % (len(hard), len(soft)))
    for h in hard[:20]:
        print('HARD', h)
    for s in soft[:40]:
        print('soft', s)
    return 1 if (hard or (soft and '--check' in sys.argv)) else 0


if __name__ == '__main__':
    sys.exit(main())

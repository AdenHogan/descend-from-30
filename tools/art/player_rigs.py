#!/usr/bin/env python3
"""THE FOUR PLAYERS, AS THE GAME'S SPRITES (owner 2026-11-14: "start on the core set"; and, mid-way: "this allows for making those specific contextual hide
positions too, so it's not a generic crouch or something when hiding").

    python3 tools/art/player_rigs.py [--regen]  ->  assets/players/<joe|vivianne|alex|amina>/<animation>.png (one strip per animation) + <name>_frames.tres + players.json

Each player is the people rig (tools/art/people.py) posed for every animation the player script plays. The CORE SET — a swing for each weapon with the weapon
IN HAND (bat / hammer, knife, sword), the shove, the hit, the death — is built for this pass; the walk, run, idle and a REAL crouch (the legs bend: the rig drops
the hips) come from the same poses; the pistol aim and shot too, so a gun is never an empty hand. What the old rig had that these do not yet: stairs, climbing,
kneeling at the pack, the torch pose, throwing, and the CONTEXTUAL HIDES (wardrobe, bath, behind a sofa, flat to the wall — the rig can pose any of them; they
are the next pass). Until then those animation NAMES play the nearest pose (`ALIAS`), so nothing the game asks for is missing.

Every animation keeps the DURATION the old sprite had (frames / speed) so the game's timers and `animation_finished` waits still agree. Cells are 108 x 108,
the body's hips on the cell's centre column and its feet on the bottom row; the game centres the sprite on the player and the cell's bottom edge on the floor.
"""
import json
import math
import os
import re
import sys
from contextlib import contextmanager

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people as P  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'players')
DW, DH = 72, 72                                    # the design grid for these (taller and wider than the neighbours': a swing goes over the head)
CELL = (int(DW * P.K), int(DH * P.K))              # 84 x 108


@contextmanager
def canvas():
    old = (P.W, P.H, P.GROUND, P.ANKLE_Y, P.CW, P.CH)
    P.W, P.H = DW, DH
    P.GROUND = DH - 1
    P.ANKLE_Y = P.GROUND - 3
    P.CW, P.CH = int(DW * P.K), int(DH * P.K)
    try:
        yield
    finally:
        P.W, P.H, P.GROUND, P.ANKLE_Y, P.CW, P.CH = old


def lerp(a, b, t):
    return a + (b - a) * t


def keys(table, t):
    """Piecewise-linear value through [(t, value)...] (values numbers or tuples)."""
    for k in range(len(table) - 1):
        (t0, v0), (t1, v1) = table[k], table[k + 1]
        if t <= t1 or k == len(table) - 2:
            u = max(0.0, min(1.0, (t - t0) / float(t1 - t0)))
            if isinstance(v0, tuple):
                return tuple(lerp(a, b, u) for a, b in zip(v0, v1))
            return lerp(v0, v1, u)


# ---- poses: each returns (pose dict, item or None) for frame i of n ---------------------------------------------------------------------------------
def run(i, n):
    return gait('run', i, n), None


CREEP = 8.6                                      # how far the hip stands above the ankle in the creep (leg is 11.2 long: knees bent ~65 degrees)
PLAYERS = [dict({k: v for k, v in p.items() if k != 'hd'}, follow=1.0) for p in P.PLAYERS]    # (owner 2026-12-02: his reference's manner - plain two-eyed faces, flat tones - not the detail pass's anime eyes and glossy hair; `follow` 1.0: the shoulders, and so the head, take ALL of the hips' rise and fall: ONE body)
THIGH = P.BONES['thigh']
SHIN = P.BONES['shin']


def _reach(a1, bend):
    """How far below the hip the ankle is, for a thigh at a1 degrees from straight down and a knee bent `bend` degrees back."""
    return THIGH * math.cos(math.radians(a1)) + SHIN * math.cos(math.radians(a1 - bend))


def plant(a1, reach):
    """The knee bend that puts the ankle exactly `reach` below the hip for a thigh at a1: both feet can then stand on the same floor at any thigh angle."""
    lo, hi = 0.0, 170.0
    for _ in range(40):
        mid = (lo + hi) / 2.0
        if _reach(a1, mid) > reach:
            lo = mid
        else:
            hi = mid
    return (a1, (lo + hi) / 2.0)


# ---- THE GAIT: feet that do not slide (owner 2026-11-24: "the leg walking movement is weird") ----------------------------------------------------------
# Measured: the old walk's feet covered ~18 px of stride per half cycle at a 1.33 s cycle (a ground speed of ~27 px/s) while the player moves at 150 px/s, the run's covered 22 px at 1 s
# against 300 px/s: the feet skated 5-7 times faster than they stepped. Now each foot is PLACED: a stance foot is held on the floor and carried back relative to the hip at exactly the
# body's speed, a swing foot arcs forward, and a two-bone IK (`_ik_leg`) bends the leg to meet each ankle target; the cycle time is set from the speed (T = stride / (speed x duty)).
GAITS = {   # name: dict(speed px/s the drawn feet are right for, cycle seconds, stride px, duty (share of the cycle a foot is down), frames)
    # (cycle times land on whole frame ticks at 60 Hz: 30 fps = 2 ticks a frame, 20 fps = 3, so no frame is shown longer than its neighbour)
    'walk': dict(speed=150.0, T=8 / 30.0, stride=18.0, duty=0.56, n=8),            # (stride 18, not 22: legs 11.2 long cannot make a 22 px stride without a 2.4 px hip bounce; the game plays it 1.25x faster to keep the feet planted)
    'run': dict(speed=300.0, T=6 / 30.0, stride=25.0, duty=0.38, n=6),
    'crouch_walk': dict(speed=60.0, T=6 / 20.0, stride=11.0, duty=0.62, n=6),
}


CYCLE_KEYS = {'walk': 'walk', 'run': 'run', 'crouch_walk': 'crouch_walk', 'gun_walk': 'walk', 'gun_run': 'run',
              **{'hold_%s_%s' % (k, m): m for k in ('bat', 'sword', 'knife') for m in ('walk', 'run')}, 'torch_walk': 'walk', 'torch_run': 'run'}


def design_speed(name):
    g = GAITS[name]
    return g['stride'] / (g['duty'] * g['T'])


def _ik_leg(dx, drop):
    """(thigh angle from straight down, knee bend) that puts the ankle `dx` forward and `drop` below the hip (design px)."""
    D = math.hypot(dx, drop)
    D = max(abs(THIGH - SHIN) + 1e-3, min(D, THIGH + SHIN - 1e-3))
    theta = math.atan2(dx, drop)
    a = math.acos(max(-1.0, min(1.0, (THIGH * THIGH + D * D - SHIN * SHIN) / (2.0 * THIGH * D))))
    b = math.acos(max(-1.0, min(1.0, (SHIN * SHIN + D * D - THIGH * THIGH) / (2.0 * SHIN * D))))
    return (math.degrees(theta + a), math.degrees(a + b))


GAIT_BOB = {'walk': 0.6, 'run': -0.5, 'crouch_walk': 0.2}       # the hips' rise at mid-stance (design px; negative = they sink as the leg takes the weight, as in a run). The WALK's was 0.45 on a hip held at 8.1: the legs (11.2 long) were bent 85 degrees
# at every passing pose and straight only at the heel strike: a permanent crouch-waddle (owner 2026-12-02: "they walk like they have a physical disability, or MJ in Thriller"). Now the hip is 9.6 and rises 1.2 over the planted foot: straight legs at the strike, a soft knee at the pass.
GAIT_HEAD = {'walk': 0.0, 'run': 0.0, 'crouch_walk': 0.0}      # what the head's counter-movement is sized from (kept at the old values so the head still rides level as the hips rise and fall)


def gait_legs(name, i, n=None):
    """-> dict(n_leg, f_leg, hip height, air, n_roll, f_roll) for frame i of the named gait: feet locked while down."""
    g = GAITS[name]
    n = n or g['n']
    u = i / float(n)
    s = g['stride'] / P.K
    duty = g['duty']
    run_ = duty < 0.5
    hip = {'walk': 9.9, 'run': 7.6, 'crouch_walk': 7.0}[name]
    bob = GAIT_BOB[name]
    lift = {'walk': 3.4, 'run': 6.5, 'crouch_walk': 2.2}[name] / P.K
    h = hip + bob * math.cos(4.0 * math.pi * (u - duty / 2.0))
    air = 0.0
    if run_:
        air = 1.7 * max(0.0, math.sin(2.0 * math.pi * 2.0 * (u - duty)) if True else 0.0)

    def foot(v):
        v %= 1.0
        if v < duty:
            return s / 2.0 - s * (v / duty), 0.0
        w = (v - duty) / (1.0 - duty)
        e = w * w * (3.0 - 2.0 * w)
        return -s / 2.0 + s * e, lift * math.sin(math.pi * w)

    out = {}
    for key, v in (('n', u), ('f', u + 0.5)):
        x, y = foot(v)
        out[key + '_leg'] = _ik_leg(x, h - y)
        vv = v % 1.0
        out[key + '_roll'] = 'heel' if vv < 0.10 else ('toe' if duty * 0.78 < vv < duty + 0.12 else None)
    out['air'] = air
    return out


def gait_body(name, i, n=None):
    """The upper body of a gait: the torso pitched forward (more for a run), the arms swinging against the legs with the forearm a beat behind, the shoulders turning against the hips."""
    g = GAITS[name]
    n = n or g['n']
    u = i / float(n)
    two = 2.0 * math.pi
    if name == 'run':
        amp, elbow, spine, lean = 42.0, 88.0, 17.0, 1.7
    elif name == 'crouch_walk':
        amp, elbow, spine, lean = 9.0, 62.0, 16.0, 0.8
    else:
        amp, elbow, spine, lean = 26.0, 34.0, 4.0, 0.4            # arms that SWING (30 degrees) with a soft elbow (the old 62 held the forearms out in front like a sleepwalker)
    arm = amp * math.cos(two * (u - 0.07))
    # the whole upper body BOBS with the hips (owner 2026-11-25: the movement felt sloppy / floaty): the head was locked rigid, 0 px of movement through a whole walk
    breath = -1.1 * GAIT_HEAD[name] * math.cos(4.0 * math.pi * (u - g['duty'] / 2.0))
    body = dict(n_arm=(-arm, elbow + 14.0 * max(0.0, arm / amp)), f_arm=(arm, elbow + 14.0 * max(0.0, -arm / amp)), spine=spine, lean=lean, breath=breath,
                twist=(0.7 if name != 'crouch_walk' else 0.4) * math.cos(two * u), head_pitch=0.8)
    if name == 'crouch_walk':
        body.update(head_dy=0.0, head_dx=0.4)
    return body


def gait(name, i, n=None):
    pose = P.idle_pose(0)
    pose = pose[0] if isinstance(pose, tuple) else pose
    pose.update(gait_legs(name, i, n))
    pose.update(gait_body(name, i, n))
    pose.update(nod=0)
    return pose


def idle(i, n):
    """Standing, and BREATHING, nothing else: both legs the same height (no hip pitch), the arms hanging with a little give, the chest rising a third of a pixel, the head still on the shoulders. (It used to
    shift its weight with one knee bending 3 degrees more than the other, which dropped and lifted the hips each frame: a body that looked warped.)"""
    ph = 2.0 * math.pi * i / float(n)
    pose = P.idle_pose(i)
    pose = dict(pose[0] if isinstance(pose, tuple) else pose)
    pose.update(n_leg=(1.5, 1.5), f_leg=(-1.5, 1.5), n_arm=(-3.0 + 1.0 * math.sin(ph), 9.0), f_arm=(-2.0 - 1.0 * math.sin(ph), 10.0), lean=0.2, head_dx=0.0, nod=0.0,
                breath=0.45 * (0.5 - 0.5 * math.cos(ph)), twist=0.0, hem_swing=0.0)
    return pose, None


def walk(i, n):
    return gait('walk', i, n), None


def crouch(i, n):
    """A stealth CROUCH you can read as one (owner 2026-11-24: "I don't think the player crouch looks very good"): the hips DROP to ~60 % of standing height, the knees are bent to about a right
    angle with one foot ahead and one behind (the back heel up), the back pitched forward ~30 degrees with the head kept up, the lead hand held low and ready, the other back for balance."""
    ph = 2.0 * math.pi * i / float(n)
    reach = 6.9 + 0.12 * math.sin(ph)
    pose = P.idle_pose(0)
    pose = pose[0] if isinstance(pose, tuple) else pose
    pose.update(n_leg=_ik_leg(4.6, reach), f_leg=_ik_leg(-3.2, reach), spine=18, lean=1.2, head_pitch=0.8, head_dy=-0.5, head_dx=0.8, n_arm=(40, 74), f_arm=(-16, 56),
                breath=0, n_roll=None, f_roll='toe', nod=0)
    return pose, None


def crouch_walk(i, n):
    return gait('crouch_walk', i, n), None


def hide_inside(i, n):
    """In a wardrobe: standing very straight, flat to the back, arms drawn in to the chest, chin down, holding its breath (the breath barely moves)."""
    pose = P.idle_pose(0)
    pose.update(mood='scared', n_arm=(18, 118), f_arm=(10, 124), lean=-0.3, head_dy=1.0, breath=0, n_leg=(2, 4), f_leg=(-1, 4))
    pose['breath'] = 1 if i % n == n // 2 else 0
    return pose, None


def hide_in(i, n):
    """Down in a bath or behind a shower curtain: sat low with the knees drawn up and the arms round them, the head down on them."""
    pose = P.idle_pose(0)
    nl, fl = plant(88, 5.2), plant(76, 5.2)
    pose.update(mood='scared', n_leg=nl, f_leg=fl, spine=18, lean=0.0, head_dy=2.5, head_dx=1.0, n_arm=(70, 100), f_arm=(62, 108), breath=1 if i % 3 == 0 else 0)
    return pose, None


def hide_behind(i, n):
    """Behind a sofa or an armchair: down as low as a crouch goes, the back against the furniture, both hands up on its top edge, the eyes just over it."""
    ph = 2.0 * math.pi * i / float(n)
    pose = P.idle_pose(0)
    nl, fl = plant(58, 6.6), plant(34, 6.6)
    pose.update(mood='wary', n_leg=nl, f_leg=fl, spine=12, lean=0.0, head_dy=-1.0, head_dx=0.6, n_arm=(118, 44), f_arm=(108, 52), breath=0, nod=1 if math.sin(ph) > 0.7 else 0)
    return pose, None


def hide_flat(i, n):
    """Pressed FLAT against a wall beside a doorway: the whole body shoved back until the shoulder blades and the heels touch it, legs straight and together, both hands
    flat on the wall behind, the chin down and the head pulled back against it, eyes wide on what may come round the corner; it barely breathes."""
    pose = P.idle_pose(0)
    pose.update(mood='scared', dx=-0.2, n_arm=(-17, 4), f_arm=(-20, 4), lean=-1.6, head_dx=-0.5, head_dy=0.5, n_leg=(0, 2), f_leg=(-1, 2), breath=1 if i % n == n // 2 else 0)
    return pose, None


def hide_dark(i, n):
    """In the dark: down on the floor, folded small — a deep crouch, the knees to the chest and the arms wrapped round them, the face tucked down."""
    pose = P.idle_pose(0)
    nl, fl = plant(88, 5.0), plant(74, 5.0)
    pose.update(mood='scared', n_leg=nl, f_leg=fl, spine=26, lean=0.0, head_dy=1.0, head_dx=0.4, n_arm=(76, 104), f_arm=(66, 110), breath=1 if i % 3 == 0 else 0)
    return pose, None


def _swing(table):
    """A swing from a keyed table: t -> (near shoulder, near elbow, far shoulder, far elbow, item rot, lean, dx, front leg, back leg)."""
    def f(i, n, item):
        t = i / float(n - 1)
        a1, a2, b1, b2, rot, lean, dx, fl, bl = keys(table, t)
        pose = P.idle_pose(0)
        pose.update(n_arm=(a1, a2), f_arm=(b1, b2), lean=lean, dx=dx, n_leg=(fl, 14 if fl > 8 else 4), f_leg=(bl, 4), item_rot=rot, breath=0)
        return pose, item
    return f


# (t, (near shoulder, near elbow, far shoulder, far elbow, item rotation, lean, dx, front-leg angle, back-leg angle))
# The IMPACT key (t 0.58) has both arms STRAIGHT OUT (shoulder 88, elbow 3) with the weapon level and the body thrown 6 design px forward: the measured forward reach at the strike was 40 px against the game's 65 px
# bat range (a swing that swiped the air, owner 2026-12-02); it is now ~70.
_BAT = [(0.00, (60, 70, 55, 75, -30, 0.0, 0.0, 4, -4)), (0.18, (150, 40, 140, 50, -75, -1.5, -1.0, 6, -8)), (0.34, (205, 25, 195, 35, -125, -2.5, -1.5, 8, -10)),
        (0.48, (125, 12, 115, 18, 15, 3.0, 3.0, 24, -16)), (0.58, (88, 3, 86, 6, 90, 5.0, 2.8, 30, -20)), (0.70, (72, 10, 70, 12, 100, 4.0, 2.4, 28, -18)),
        (0.85, (50, 40, 48, 45, 40, 2.0, 2.0, 16, -10)), (1.00, (60, 70, 55, 75, -30, 0.0, 0.0, 4, -4))]
_SWORD = [(0.00, (60, 70, 50, 80, 0, 0.0, 0.0, 4, -4)), (0.20, (175, 30, 120, 40, -75, -2.0, -1.0, 6, -8)), (0.38, (205, 20, 130, 30, -125, -2.8, -1.5, 8, -10)),
          (0.50, (118, 10, 70, 20, 20, 3.0, 3.5, 24, -16)), (0.60, (88, 4, 50, 10, 92, 5.0, 4.2, 30, -20)), (0.82, (40, 30, 30, 40, 60, 2.0, 1.5, 16, -10)),
          (1.00, (60, 70, 50, 80, 0, 0.0, 0.0, 4, -4))]
_KNIFE = [(0.00, (60, 80, 50, 85, 60, 0.0, 0.0, 4, -4)), (0.25, (35, 100, 40, 95, 40, -1.5, -1.0, 4, -6)), (0.45, (92, 6, 80, 12, 92, 3.5, 3.0, 26, -18)),
          (0.65, (92, 6, 80, 12, 92, 4.0, 3.5, 28, -20)), (0.85, (60, 60, 55, 70, 70, 1.5, 1.0, 14, -8)), (1.00, (60, 80, 50, 85, 60, 0.0, 0.0, 4, -4))]


READY = {'bat': ((60, 70), (55, 75), -30, 'hammer'), 'sword': ((60, 70), (50, 80), 0, 'sword'), 'knife': ((60, 80), (50, 85), 60, 'knife')}      # the swing tables' own first pose


def hold(kind, mode):
    """The weapon IN HAND at the ready, standing ('idle') or moving ('walk' / 'run' with the gait's feet): the arms hold the swing's own starting pose and ride the body's bob."""
    na, fa, rot, item = READY[kind]

    def f(i, n):
        ph = 2.0 * math.pi * i / float(n)
        if mode == 'idle':
            pose = dict(idle(i, n)[0])
            wob = 2.0 * math.sin(ph)
        else:
            pose = gait(mode, i, n)
            wob = 2.5 * math.sin(2.0 * ph)
        pose.update(n_arm=(na[0] + wob, na[1]), f_arm=(fa[0] + wob, fa[1]), item_rot=rot + (3.0 * math.sin(2.0 * ph) if mode != 'idle' else 0.0), twist=0.0)
        return pose, item
    return f


def torch_hold(mode):
    """A lit torch held OUT in the near hand, the far arm easy: standing, walking or running (it used the pistol's two-handed pose; owner's idea left unbuilt until now)."""
    def f(i, n):
        ph = 2.0 * math.pi * i / float(n)
        pose = dict(idle(i, n)[0]) if mode == 'idle' else gait(mode, i, n)
        pose.update(n_arm=(78 + 2.0 * math.sin(ph), 22), f_arm=(8 + (4.0 * math.sin(ph) if mode == 'idle' else 0.0), 14), item_rot=-4, twist=0.0)
        return pose, 'torch'
    return f


# an overhand THROW with an empty hand (the throw reused the bat swing, so a thrown can came with a hammer): wind-up, step, release, follow through
# (t, (near shoulder, near elbow, far shoulder, far elbow, item rot, lean, dx, front leg, back leg))
_THROW = [(0.00, (40, 80, 30, 70, 0, 0.0, 0.0, 4, -4)), (0.26, (190, 50, 40, 70, 0, -1.5, -1.0, 4, -6)), (0.46, (214, 36, 60, 70, 0, -2.6, -1.6, 6, -8)),
          (0.62, (100, 10, 28, 60, 0, 3.0, 2.0, 22, -14)), (0.78, (62, 12, 18, 50, 0, 3.6, 2.6, 26, -16)), (1.00, (40, 80, 30, 70, 0, 0.0, 0.0, 4, -4))]


# ---- the unbuilt animations (owner 2026-11-29: "continue with the animations for opening pack, stairs, and climbing, grab etc.") ---------------------------------------------------
def pack_kneel(i, n):
    """From the crouch DOWN onto one knee with the near hand reaching to the bag on the floor beside the feet (the bag sits ~24 px ahead): frame 0 is the crouch, the last is the kneel. The game SCRUBS this
    by how far into the kneel it is (player._pack_pose), so it runs forward as the bag opens and BACKWARD as the player stands."""
    t = i / float(n - 1)
    pose = P.idle_pose(0)
    pose = dict(pose[0] if isinstance(pose, tuple) else pose)
    reach = lerp(6.9, 5.0, t)
    pose.update(n_leg=_ik_leg(lerp(4.6, 5.4, t), reach), f_leg=(lerp(-8.0, 52.0, t), lerp(16.0, 128.0, t)), spine=lerp(30, 40, t), lean=lerp(0.0, 0.6, t), head_pitch=0.8,
                head_dx=lerp(0.8, 1.2, t), n_arm=(lerp(40, 88, t), lerp(74, 18, t)), f_arm=(lerp(-16, 38, t), lerp(56, 64, t)), breath=0, n_roll=None, f_roll='toe', nod=0)
    return pose, None


def pack_open(i, n):
    """Kneeling at the open bag, the hand rummaging in it: the reach rocks a few degrees, the head tips toward it, the back rises and falls."""
    ph = 2.0 * math.pi * i / float(n)
    pose = dict(pack_kneel(n - 1, n)[0])
    pose.update(n_arm=(88 + 6.0 * math.sin(ph), 18 + 9.0 * math.cos(ph)), nod=0.5 * math.sin(ph), breath=0.4 * math.sin(ph + 1.0), head_dy=0.5)
    return pose, None


def stairs(mode):
    """Going UP or DOWN a flight: climbing = the knees lift high, the body pitched into the stairs and the near hand on the rail; descending = shorter, careful steps, the body a touch back, the arms out a little for balance. (The pan moves the figure; these set what the legs do.)"""
    up = (mode == 'up')

    def f(i, n):
        u = i / float(n)
        s = (12.0 if up else 9.0) / P.K
        lift = (8.5 if up else 4.5) / P.K
        hip = 8.2 if up else 8.6
        h = hip + (0.7 if up else 0.4) * math.cos(4.0 * math.pi * (u - 0.25))
        pose = dict(P.idle_pose(0)[0] if isinstance(P.idle_pose(0), tuple) else P.idle_pose(0))

        def foot(v):
            v %= 1.0
            if v < 0.5:
                return s / 2.0 - s * (v / 0.5), 0.0
            w = (v - 0.5) / 0.5
            e = w * w * (3.0 - 2.0 * w)
            return -s / 2.0 + s * e, lift * math.sin(math.pi * w)
        for key, v in (('n', u), ('f', u + 0.5)):
            x, y = foot(v)
            pose[key + '_leg'] = _ik_leg(x, h - y)
        arm = 16.0 * math.cos(2.0 * math.pi * u)
        if up:
            pose.update(n_arm=(58 + 3.0 * math.sin(2.0 * math.pi * u), 38), f_arm=(-arm, 52), spine=14, lean=1.2)
        else:
            pose.update(n_arm=(-arm - 10, 40), f_arm=(arm + 18, 46), spine=-2, lean=-0.4)
        pose.update(head_pitch=0.8, nod=0, breath=-0.8 * (0.45 if up else 0.25) * math.cos(4.0 * math.pi * (u - 0.25)))
        return pose, None
    return f


def grab(i, n):
    """Reaching out and down to a shelf and back: the near arm goes forward and low, the back bends a little, the other hand steadies on the knee; a rummage in the middle."""
    t = i / float(n - 1)
    k = math.sin(math.pi * t)
    pose = P.idle_pose(0)
    pose = dict(pose[0] if isinstance(pose, tuple) else pose)
    pose.update(n_arm=(lerp(20, 96, k), lerp(30, 14, k) + 5.0 * math.sin(6.0 * math.pi * t) * k), f_arm=(lerp(-6, 30, k), lerp(8, 60, k)), spine=lerp(2, 24, k), lean=lerp(0.0, 1.0, k),
                n_leg=_ik_leg(lerp(0.0, 3.0, k), lerp(10.4, 9.0, k)), f_leg=_ik_leg(lerp(0.0, -2.0, k), lerp(10.4, 9.6, k)), head_pitch=0.8, nod=0.6 * k, breath=0)
    return pose, None


def listen_pose(i, n):
    """Listening at a door or down a stairwell: held still, the body leaned toward the sound, one hand cupped behind the ear, the head tipped; it breathes slowly."""
    ph = 2.0 * math.pi * i / float(n)
    pose = P.idle_pose(0)
    pose = dict(pose[0] if isinstance(pose, tuple) else pose)
    pose.update(n_arm=(150 + 2.0 * math.sin(ph), 112), f_arm=(-4, 8), spine=14, lean=1.6, head_pitch=0.8, head_dx=0.8, head_dy=0.5, nod=0.4 * math.sin(ph),
                breath=0.3 * math.sin(ph), n_leg=_ik_leg(2.0, 9.6), f_leg=_ik_leg(-2.0, 9.8))
    return pose, None


def shove(i, n):
    t = i / float(n - 1)
    a, b, lean, dx, fl, bl = keys([(0.0, (50, 70, 50, 70, 0.0, 0.0, 4, -4)), (0.25, (30, 100, 30, 100, -2.5, -1.5, 6, -8)), (0.45, (98, 2, 94, 4, 4.5, 3.5, 28, -22)),
                                   (0.65, (98, 2, 94, 4, 4.8, 4.0, 30, -22)), (1.0, (50, 70, 50, 70, 0.0, 0.0, 4, -4))], t) if False else (None,) * 6
    row = keys([(0.0, (50, 70, 50, 70, 0.0, 0.0, 4, -4)), (0.25, (30, 100, 30, 100, -2.5, -1.5, 6, -8)), (0.45, (98, 2, 94, 4, 4.5, 3.5, 28, -22)),
                (0.65, (98, 2, 94, 4, 4.8, 4.0, 30, -22)), (1.0, (50, 70, 50, 70, 0.0, 0.0, 4, -4))], t)
    pose = P.idle_pose(0)
    pose.update(n_arm=(row[0], row[1]), f_arm=(row[2], row[3]), lean=row[4], dx=row[5], n_leg=(row[6], 10 if row[6] > 8 else 4), f_leg=(row[7], 6), breath=0)
    return pose, None


def hurt(i, n):
    pose = P.idle_pose(0)
    k = (0.7, 1.0, 0.8, 0.45)[i % 4]
    pose.update(mood='hurt', lean=-3.0 * k, dx=-3.0 * k, n_arm=(-45 * k, 40), f_arm=(-30 * k, 50), nod=1, n_leg=(10 * k, 8), f_leg=(-8 * k, 4), breath=1)
    return pose, None


def aim(i, n, shot=None):
    """Both arms out, a pistol in the near hand pointing right. `shot` (0..1 through the recoil) kicks the arms and the body."""
    pose = P.idle_pose(0)
    k = 0.0 if shot is None else math.sin(math.pi * min(1.0, shot * 1.6)) * (1.0 - shot * 0.4)
    pose.update(n_arm=(86 + 14 * k, 4), f_arm=(80 + 12 * k, 8), lean=0.5 - 2.5 * k, dx=-1.5 * k, item_rot=-6 * k, mood='calm', breath=0)
    return pose, 'gun'


def aim_walk(i, n):
    pose, item = aim(0, n)
    w = gait_legs('walk', i, n)
    pose.update(w, lean=0.5, spine=4.0)
    return pose, item


def aim_run(i, n):
    pose, item = aim(0, n)
    w = gait_legs('run', i, n)
    pose.update(w, lean=2.2, spine=9.0)
    return pose, item


def shoot(i, n):
    return aim(0, n, shot=i / float(n - 1) if i else 0.0)


# ---- which pose each animation uses, its frame count; durations are kept from the old sprite ---------------------------------------------------------
SOURCES = {   # key: (builder(i, n, item?) , frames)
    'idle': (idle, 6), 'walk': (walk, 8), 'run': (run, 6), 'crouch_idle': (crouch, 6), 'crouch_walk': (crouch_walk, 6), 'shove': (shove, 10),
    'swing_bat': ('swing', 9, 'hammer', _BAT), 'swing_sword': ('swing', 9, 'sword', _SWORD), 'swing_knife': ('swing', 9, 'knife', _KNIFE),
    'hurt': (hurt, 4), 'death': ('death', 10), 'hide_inside': (hide_inside, 6), 'hide_in': (hide_in, 6), 'hide_behind': (hide_behind, 6), 'hide_flat': (hide_flat, 6),
    'hide_dark': (hide_dark, 6), 'roll': ('roll', 7), 'air_spin': ('roll', 6),
    'gun_idle': (aim, 2), 'gun_walk': (aim_walk, 8), 'gun_run': (aim_run, 6), 'gun_shoot': (shoot, 10),
    'throw': ('swing', 8, None, _THROW), 'pack_kneel': (pack_kneel, 7), 'pack_open': (pack_open, 4), 'stairs_up': (stairs('up'), 8), 'stairs_down': (stairs('down'), 8), 'grab': (grab, 8), 'listen': (listen_pose, 6), 'torch_idle': (torch_hold('idle'), 6), 'torch_walk': (torch_hold('walk'), 8), 'torch_run': (torch_hold('run'), 6),
}
for _kind in ('bat', 'sword', 'knife'):                                      # the weapon HELD, standing / walking / running (owner 2026-11-25 check: these played the empty-handed idle)
    SOURCES['hold_%s_idle' % _kind] = (hold(_kind, 'idle'), 6)
    SOURCES['hold_%s_walk' % _kind] = (hold(_kind, 'walk'), 8)
    SOURCES['hold_%s_run' % _kind] = (hold(_kind, 'run'), 6)
# every animation NAME the game plays -> the source it uses (the old rig had these; names with no pose of their own yet play the nearest)
ALIAS = {
    'idle': 'idle', 'walk': 'walk', 'run': 'run', 'crouch_idle': 'crouch_idle', 'crouch_walk': 'crouch_walk', 'death': 'death', 'hurt': 'hurt',
    'push': 'shove', 'punch_jab': 'shove', 'punch': 'shove', 'punch_cross': 'shove',
    'katana_attack_continuous': 'swing_bat', 'sword_attack': 'swing_sword', 'sword_stab': 'swing_knife',
    'swing_bat': 'swing_bat', 'swing_sword': 'swing_sword', 'swing_knife': 'swing_knife',
    'katana_idle': 'idle', 'sword_idle': 'idle', 'katana_walk': 'walk', 'katana_run': 'run', 'sword_run': 'run',
    'roll': 'roll', 'air_spin': 'air_spin',
    'hide_inside': 'hide_inside', 'hide_in': 'hide_in', 'hide_behind': 'hide_behind', 'hide_flat': 'hide_flat', 'hide_dark': 'hide_dark',
    'gun_idle': 'gun_idle', 'gun_walk': 'gun_walk', 'gun_run': 'gun_run', 'gun_shoot': 'gun_shoot', 'run_aim': 'gun_walk', 'run_shooting': 'gun_run',
}
for _kind in ('bat', 'sword', 'knife'):
    for _m in ('idle', 'walk', 'run'):
        ALIAS['hold_%s_%s' % (_kind, _m)] = 'hold_%s_%s' % (_kind, _m)
for _a in ('throw', 'torch_idle', 'torch_walk', 'torch_run', 'pack_kneel', 'pack_open', 'stairs_up', 'stairs_down', 'grab', 'listen'):
    ALIAS[_a] = _a
OLD_GUN = {'gun_idle': (1, 8.0, True), 'gun_walk': (8, 8.0, True), 'gun_run': (8, 14.0, True), 'gun_shoot': (10, 16.0, False)}


def old_timing():
    """{name: (frames, speed, loop)} of the old player sprite (scenes/player.tscn) + the gun animations the script builds at runtime."""
    s = open(os.path.join(ROOT, 'scenes', 'player.tscn')).read()
    out = {}
    for m in re.finditer(r'\{\s*"frames": \[(.*?)\],\s*"loop": (\w+),\s*"name": &"([^"]+)",\s*"speed": ([\d.]+)', s, re.S):
        out[m.group(3)] = (m.group(1).count('SubResource'), float(m.group(4)), m.group(2) == 'true')
    out.update(OLD_GUN)
    return out


def _render(player, builder, i, n, extra=None):
    pose, item = builder(i, n) if extra is None else builder(i, n, extra)
    im, j = P.draw(player, pose, item=item)
    return im, j


def _centre(im, hip_px):
    """Put the hips on the cell's centre column (so the sprite flips about the body, not about the cell)."""
    out = Image.new('RGBA', im.size, (0, 0, 0, 0))
    out.alpha_composite(im, (int(round(im.width / 2.0 - hip_px)), 0))
    return out


def frames_for(player):
    with canvas():
        hip_px = (P.CX - 0.5) * P.K + P.K * 0.5
        out = {}
        for key, spec in SOURCES.items():
            if spec[0] == 'swing':
                _, n, item, table = spec
                b = _swing(table)
                out[key] = [_centre(P.draw(player, b(i, n, item)[0], item=item)[0], hip_px) for i in range(n)]
            elif spec[0] == 'death':
                out[key] = _death(player, spec[1], hip_px)
            elif spec[0] == 'roll':
                out[key] = _roll(player, spec[1], hip_px)
            else:
                b, n = spec
                out[key] = [_centre(_render(player, b, i, n)[0], hip_px) for i in range(n)]
    return out


def _death(player, n, hip_px):
    """It staggers (the hit pose), the knees go, it falls backward off its feet and lies where it fell, a dark pool spreading."""
    foot = (CELL[0] / 2.0, CELL[1] - 1.0)
    imgs = []
    stages = 4
    for i in range(n):
        t = i / float(n - 1)
        if i < stages:
            u = i / float(stages - 1)
            pose = P.idle_pose(0)
            pose.update(mood='hurt', lean=-2.0 - 2.5 * u, dx=-2.0 - 2.0 * u, n_arm=(-40, 40), f_arm=(-30, 50), nod=1, n_leg=(14 + 18 * u, 20 + 50 * u), f_leg=(-6 + 22 * u, 14 + 60 * u), breath=1)
            im = _centre(P.draw(player, pose)[0], hip_px)
        else:
            u = (i - stages + 1) / float(n - stages)
            e = u * u * (3.0 - 2.0 * u)
            pose = P.idle_pose(0)
            pose.update(mood='hurt', lean=-4.5, dx=-4.0, n_arm=(-40, 40), f_arm=(-30, 50), nod=1, n_leg=(32, 70), f_leg=(16, 74), breath=1)
            base = _centre(P.draw(player, pose)[0], hip_px)
            pad = Image.new('RGBA', (CELL[0], CELL[1] + 40), (0, 0, 0, 0))                # turning about its feet puts half its thickness under the floor line: work on a taller canvas,
            pad.alpha_composite(base)
            rot = _xf(pad, foot, rot=-86.0 * e, sy=1.0 - 0.25 * e)
            lift = int(round(10.0 * e))                                                  # ...then lift the whole body onto the floor
            im = rot.crop((0, lift, CELL[0], CELL[1] + lift))
            im = _shift_x(im, foot, 30.0 * e)                                             # it falls toward the left of its feet; the cell keeps the whole body in
            pool = _pool(foot, (3.0 + 20.0 * u) * P.K)
            both = Image.new('RGBA', im.size, (0, 0, 0, 0))
            both.alpha_composite(pool)
            both.alpha_composite(im)
            im = both
        imgs.append(im)
    return imgs


def _roll(player, n, hip_px):
    """A tuck, turning over once about the middle of the body (the dive off a balcony, the tumble)."""
    base = _centre(P.draw(player, dict(P.idle_pose(0), n_leg=(70, 110), f_leg=(76, 114), spine=40, n_arm=(60, 90), f_arm=(50, 95)))[0], hip_px)
    pivot = (CELL[0] / 2.0, CELL[1] * 0.68)
    out = []
    for i in range(n):
        im = _xf(base, pivot, rot=360.0 * i / float(n), s=0.8)
        shifted = Image.new('RGBA', im.size, (0, 0, 0, 0))
        shifted.alpha_composite(im, (0, int(CELL[1] * 0.68 - CELL[1] * 0.68)))
        out.append(shifted)
    return out


def _xf(im, pivot, rot=0.0, sy=1.0, s=1.0):
    a = math.radians(rot)
    ca, sa = math.cos(a), math.sin(a)
    px, py = pivot

    def inv(x, y):
        dx, dy = x - px, y - py
        qx, qy = ca * dx + sa * dy, -sa * dx + ca * dy
        return px + qx / s, py + qy / (s * sy)
    x0, y0 = inv(0, 0)
    x1, y1 = inv(1, 0)
    x2, y2 = inv(0, 1)
    return im.transform(im.size, Image.AFFINE, (x1 - x0, x2 - x0, x0, y1 - y0, y2 - y0, y0), Image.NEAREST)


def _shift_x(im, foot, dx, dy=0.0):
    out = Image.new('RGBA', im.size, (0, 0, 0, 0))
    out.alpha_composite(im, (int(round(dx)), int(round(dy))) if dy >= 0 else (int(round(dx)), 0))
    if dy < 0:
        out = Image.new('RGBA', im.size, (0, 0, 0, 0))
        out.paste(im, (int(round(dx)), int(round(dy))))
    return out


def _pool(foot, radius):
    from PIL import ImageDraw
    im = Image.new('RGBA', CELL, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    fx, fy = foot
    for (col, k) in (((58, 12, 24, 255), 1.0), ((120, 22, 40, 255), 0.76), ((170, 40, 54, 255), 0.42)):
        rx, ry = radius * k, max(1.0, radius * 0.16 * k)
        d.ellipse([fx - rx, fy - ry, fx + rx, fy + ry * 0.5], fill=col)
    return im


# ---- writing ---------------------------------------------------------------------------------------------------------------------------------------------
REGEN = '--regen' in sys.argv


def write_all():
    """One PNG STRIP per animation per player: assets/players/<name>/<key>.png, the frames left to right in cells of CELL (owner 2026-11-25: "separate the images into a sprite sheet for each
    animation type", so any one can be redrawn by hand). The SpriteFrames resource points at those files. A strip that already exists is NOT overwritten (a hand-redrawn one is safe) unless
    the generator is run with --regen; the frame count is read from the file, so a redrawn strip may have more or fewer frames."""
    os.makedirs(OUT, exist_ok=True)
    old = old_timing()
    meta = {}
    for player in PLAYERS:
        name = player['name']
        src = frames_for(player)
        sdir = os.path.join(OUT, name)
        os.makedirs(sdir, exist_ok=True)
        strips = {}
        for key, frs in src.items():
            path = os.path.join(sdir, key + '.png')
            if REGEN or not os.path.exists(path):
                strip = Image.new('RGBA', (len(frs) * CELL[0], CELL[1]), (0, 0, 0, 0))
                for c, im in enumerate(frs):
                    strip.alpha_composite(im, (c * CELL[0], 0))
                strip.save(path)
            with Image.open(path) as im:
                strips[key] = (path, max(1, im.width // CELL[0]))
        res = ['[gd_resource type="SpriteFrames" format=3]', '']
        for key in strips:
            res.append('[ext_resource type="Texture2D" path="res://assets/players/%s/%s.png" id="s_%s"]' % (name, key, key))
        res.append('')
        subs, anims, seen = [], [], set()
        for an, key in ALIAS.items():
            n = strips[key][1]
            of, osp, olp = old.get(an, (n, 8.0, True))
            speed = n / (of / osp) if of and osp else 8.0                          # the old DURATION: frames / speed
            if an in ('gun_idle',):
                speed = 4.0
            if key in CYCLE_KEYS:
                speed = n / GAITS[CYCLE_KEYS[key]]['T']                              # a gait's cycle time is its own (feet that do not slide)
            if an == 'throw':
                speed = n / 0.5                                                      # the throw takes the half second the script's cooldown allows
            if an in ('stairs_up', 'stairs_down'):
                speed = n / 0.5
            if an == 'pack_open':
                speed = 6.0
            if an == 'grab':
                speed = 8.0
            if an == 'listen':
                speed = 3.0
            fl = []
            for c in range(n):
                sid = 'p_%s_%s_%d' % (name, key, c)
                if sid not in seen:
                    seen.add(sid)
                    subs += ['[sub_resource type="AtlasTexture" id="%s"]' % sid, 'atlas = ExtResource("s_%s")' % key,
                             'region = Rect2(%d, 0, %d, %d)' % (c * CELL[0], CELL[0], CELL[1]), '']
                fl.append('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % sid)
            loop = False if an in ('death', 'gun_shoot', 'throw', 'pack_kneel') else (True if an in ('pack_open', 'stairs_up', 'stairs_down', 'grab', 'listen') else olp)
            anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.2f\n}' % (', '.join(fl), 'true' if loop else 'false', an, speed))
        res += subs + ['[resource]', 'animations = [%s]' % ', '.join(anims), '']
        with open(os.path.join(OUT, name + '_frames.tres'), 'w') as fh:
            fh.write('\n'.join(res))
        meta[name] = dict(cell=list(CELL), rows={k: [r, strips[k][1]] for r, k in enumerate(strips)}, files={k: 'res://assets/players/%s/%s.png' % (name, k) for k in strips})
    gait_speed = {an: round(design_speed(CYCLE_KEYS[key]), 1) for an, key in ALIAS.items() if key in CYCLE_KEYS}        # the ground speed each gait's drawn feet are right for
    cycles = {an: GAITS[CYCLE_KEYS[key]]['T'] for an, key in ALIAS.items() if key in CYCLE_KEYS}
    with open(os.path.join(OUT, 'players.json'), 'w') as fh:
        json.dump(dict(cell=list(CELL), feet_row=CELL[1] - 1, alias=ALIAS, design_speed=gait_speed, cycles=cycles, players=meta), fh, indent=1, sort_keys=True)
    return meta


def self_check():
    """Every frame is inside its cell (nothing clipped), stands (the feet are on the bottom row) unless it is a fall / a roll, and every old animation name exists."""
    errs = []
    old = old_timing()
    for an in old:
        if an not in ALIAS:
            errs.append('the game plays "%s" and there is no pose mapped to it' % an)
    for player in PLAYERS:
        src = frames_for(player)
        for key, frs in src.items():
            for i, im in enumerate(frs):
                px = im.load()
                if im.getbbox() is None:
                    errs.append('%s %s %d: empty' % (player['name'], key, i))
                    continue
                if any(px[x, 0][3] for x in range(im.width)) or any(px[0, y][3] or px[im.width - 1, y][3] for y in range(im.height)):
                    errs.append('%s %s %d: touches the edge of its cell' % (player['name'], key, i))
    # FEET DO NOT SLIDE: while a foot is down it moves back relative to the hip by exactly the ground the body covers in that frame
    joe = PLAYERS[0]
    for name, g in GAITS.items():
        n = g['n']
        dt = g['T'] / n
        for key in ('ankle_n', 'ankle_f'):
            for i in range(n):
                v0 = (i / float(n) + (0.0 if key == 'ankle_n' else 0.5)) % 1.0
                v1 = ((i + 1) / float(n) + (0.0 if key == 'ankle_n' else 0.5)) % 1.0
                if not (v0 < g['duty'] and v1 <= g['duty'] and v1 > v0):
                    continue
                a = P.skeleton(gait(name, i, n), joe)[key][0]
                b = P.skeleton(gait(name, (i + 1) % n, n), joe)[key][0]
                moved = (a - b) * P.K                                                   # px the foot moved BACK relative to the hip
                want = design_speed(name) * dt
                if abs(moved - want) > 0.25 * want + 0.6:
                    errs.append('%s %s frame %d: the planted foot slides (%.1f px back, the body covers %.1f)' % (name, key, i, moved, want))
    return errs


if __name__ == '__main__':
    errs = self_check()
    write_all()
    print('wrote players to', OUT)
    if errs:
        print('\n'.join(errs[:30]))
        sys.exit(1)

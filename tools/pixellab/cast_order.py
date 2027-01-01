#!/usr/bin/env python3
"""THE PIXEL LAB PASS FOR ALL FOUR, READY TO SEND (round 61). Owner, 2026-12-25, of the three drawn in-house (tools/art/cast.py): "it's clear they suffer from some of those disabled joints that we had before ... we'll
have to go through pixel lab to get clear and clean animation sprites".

What it holds:
  * the EIGHT STILLS of Vivianne, Amina and Alex, standing, seen from each way: their agreed designs drawn on Joe's own approved turn, on the same 64 x 64 canvas with the feet on row 57. With all eight supplied the service
    draws nothing and stores them exactly as they are (0.25 generations each, measured on Joe), and every take after that moves THEM, not something like them;
  * EVERY TAKE each of them needs: the ones Joe has (his own words and views, tools/pixellab/joe_anims.py, so the four move alike) and the ones nobody has yet, him included (a weapon held and swung, the gun, the torch,
    the throw, the shove, the lash, the roll, the listen, the knock, the rope, three ways of hiding);
  * what it costs. `plan` prints it. NOTHING is spent by anything here without --go, and nothing is sent without the owner's yes (Tier 1 since 2026-12-28).

    python3 tools/pixellab/cast_order.py stills                      writes docs/art_reference/cast_pixellab/<who>/char/input_<direction>.png, and the turn sheet beside them
    python3 tools/pixellab/cast_order.py --check                     fails when the stills on disk are not what the drawings make, or a take is not fit to send (in the gate)
    python3 tools/pixellab/cast_order.py plan [who [take ...]]       what would be sent, and the count
    python3 tools/pixellab/cast_order.py store who [--go]            step 1: store one of them with the service        (0.25; Joe is stored already)
    python3 tools/pixellab/cast_order.py run who take ... [--go]     step 2: their takes, one job at a time            (about 1 each; a take whose answer is saved is never paid for twice)

THE WORDS are the movement only: a thing or a place that is named is drawn into the picture (measured on Joe's searches), so a weapon is "a closed fist" and the game lays its own drawing of the weapon in it, as it does for the
neighbours (assets/neighbours/held.png). The head stays up: a bent head comes back squashed. Nothing sent names the game or anybody."""
import argparse
import os
import re
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path[:0] = [HERE, os.path.join(REPO, 'tools', 'art')]
import anim_assemble as AA  # noqa: E402
import cast as C  # noqa: E402
import cast_parts as CP  # noqa: E402
import joe_anims as JA  # noqa: E402
import joe_gait as G  # noqa: E402
import neighbours as NB  # noqa: E402

OUT = os.path.join(REPO, 'docs', 'art_reference', 'cast_pixellab')
WHO = ('vivianne', 'amina', 'alex')
VIEWS = {'south': 's', 'south-east': 'se', 'east': 'e', 'north-east': 'ne', 'north': 'n'}
MIRRORED = {'north-west': 'north-east', 'west': 'east', 'south-west': 'south-east'}
DOWN = CP.FEET - G.FEET_ROW                                              # a still's row in the drawing cell (feet on 59) under its row on the service's canvas (57)
DESCRIPTION = {
    'vivianne': 'a young woman with long loose blonde hair, a belted dark green coat to the calf over a beige roll-neck jumper, dark trousers and brown boots, arms at the sides; pixel art character for a side-scroller',
    'amina': 'a woman with black hair in two round buns high on the head tied with coral ribbons and small white earrings, a short open red jacket with buttons over an orange top, a plain black knee-length skirt, bare brown legs and brown ankle boots, arms at the sides; pixel art character for a side-scroller',
    'alex': 'a bald man in a plain blue short-sleeved shirt with one cream and orange stripe across the chest, bare brown forearms, dark grey trousers, tan boots and a few keys at the front of the hip, arms at the sides; pixel art character for a side-scroller',
}
HAIR = ', the long loose hair swinging with the body'                    # Vivianne's own words after each take's (the service gave even Joe's short hair a stream when he ran: "a good idea though for the girls")

# ---- the takes Joe has: his recipes as they stand ---------------------------------------------------------------------------------------------------------
GAITS = {'walk_se': ('walking', 'south-east', 'the walk'), 'run_se': ('running', 'south-east', 'the run'), 'walk_e': ('walking', 'east', 'the walk seen from the side: a landing of the stairs')}


def _had():
    out = {k: {'how': 'action', 'action': a, 'dir': d, 'note': note} for k, (a, d, note) in GAITS.items()}
    for src in sorted({spec['src'] for spec in AA.CLIPS.values()}):
        out[src] = dict(JA.RECIPES[src])
    return out


# ---- the takes nobody has yet ----------------------------------------------------------------------------------------------------------------------------
def _new(d, text, note, low=False):
    return {'how': 'custom', 'dir': d, 'frames': 8, 'keep_first': False, 'seed': 1, 'text': text, 'note': note, 'low': low}


# What Vivianne's takes taught (2026-12-28): the wordings of her second takes, which everybody after her gets the first time.
SLASH = 'pulling one closed fist back beside the shoulder with the elbow bent, then sweeping that arm down and forward until it is straight out in front at waist height, one foot stepping forward, the chest and face kept turned the same way the whole time, then drawing back upright'
CLIMB = 'hanging with both arms straight up above the head, one hand letting go and gripping lower down in front of the face, then the other hand doing the same, over and over, the knees bent and the feet together'
DYING = 'bending forward at the waist with the shoulders dropped, both forearms folded tight across the stomach and the knees sagging, staying bent over and swaying slightly, breathing heavily'
STRIDE = {'how': 'skeleton', 'dir': 'south-east', 'id': 'walking', 'motion': {'stride': 1.2, 'arm_swing': 1.2, 'leg_extension': 0.5}, 'note': 'the walk on their own skeleton, stride and arms turned up'}

TWO = 'both arms reaching forward at the height of the belly with the elbows bent, both closed fists pressed together well out in front of the body, to the right of the chest and clear of it'      # (under the chin, the first time: whatever they hold crossed the face)
NEW = {
    'hold_idle': _new('south-east', 'lifting one arm bent at the elbow until the closed fist is held up beside the shoulder, then staying on guard with the fist raised, the knees slightly bent, the head held up',
                      'a blade or a bat in hand, standing'),
    'hold_walk': _new('south-east', 'walking forward with steady strides, one arm bent at the elbow with the closed fist held up beside the shoulder the whole time, the other arm swinging at the side, the head held up', 'the same, walking'),
    'hold_run': _new('south-east', 'running forward with long strides and leaning slightly forward, one closed fist held back beside the hip, the other arm pumping, the head held up', 'the same, running'),
    'hold2_idle': _new('south-east', 'standing on guard with ' + TWO + ', the knees slightly bent, breathing slightly, the head held up', 'a bat in both hands, standing (owner, round 70b: the heavy ones are held in two)'),
    'hold2_walk': _new('south-east', 'walking forward with steady strides with ' + TWO + ' the whole time, the head held up', 'the same, walking'),
    'hold2_run': _new('south-east', 'running forward with long strides with ' + TWO + ' the whole time, the head held up', 'the same, running'),
    'swing_heavy': _new('south-east', 'swinging both closed fists together from over the shoulder down and across the front of the body, the torso turning into the blow and one foot stepping forward, then drawing back upright, the head held up',
                        'the bat, the crowbar, the hammer: one heavy swing'),
    'swing_slash': _new('south-east', SLASH, 'the sword: a cut'),
    'swing_stab': _new('south-east', 'thrusting one closed fist straight forward at chest height with the arm fully stretched and one foot stepping forward, then pulling it back to the chest, the head held up', 'the knife: a stab'),
    'gun_idle': _new('south-east', 'standing with the feet apart, both arms stretched straight out in front at chest height with the hands together, holding steady, breathing slightly, the head held up', 'the pistol levelled'),
    'gun_walk': _new('south-east', 'walking forward with short careful steps, both arms stretched straight out in front at chest height with the hands together, the arms steady, the head held up', 'the pistol levelled, walking'),
    'gun_run': _new('south-east', 'running forward and leaning slightly forward, both hands together held close in front of the chest, the head held up', 'the pistol held in, running'),
    'gun_shoot': _new('south-east', 'both arms stretched straight out in front at chest height with the hands together, the hands jerking sharply upwards once and coming down level again, the shoulders pushed back, the head held up', 'a shot'),
    'torch_idle': _new('south-east', 'standing with one arm stretched out in front at chest height and the fist closed, the other arm hanging at the side, the head turning slightly from side to side', 'a light held out, standing'),
    'torch_walk': _new('south-east', 'walking forward with steady strides, one arm stretched out in front at chest height and the fist closed, the other arm swinging gently, the head held up', 'the same, walking'),
    'torch_run': _new('south-east', 'running forward with long strides, one arm stretched out in front and the fist closed, the other arm pumping, the head held up', 'the same, running'),
    'throw': _new('south-east', 'throwing overarm: drawing one closed fist back behind the head, stepping forward and whipping the arm over and forward with the hand opening, then coming back upright, the head held up', 'a tin, a bottle'),
    'kick': _new('south-east', 'kicking forward hard and low: one knee lifts up in front of the belly, then that leg shoots out straight ahead with the foot at knee height and the body leans back a little, both arms bent at the sides for balance, then the foot comes back down, standing upright, the head held up',
                 'the shove at something low on the floor (owner, round 77)'),
    'shove': _new('south-east', 'shoving forward hard with both open hands at chest height, the arms shooting out straight and one foot stepping forward with the body leaning into it, then stepping back upright, the head held up', 'the shove'),
    'lash': _new('south-east', 'lashing out in every direction, spinning once on the spot with both arms flung out wide, then settling with the knees bent, the head held up', 'the last strength: everything round them thrown off'),
    'roll': _new('south-east', 'diving forward into a tight roll over one shoulder with the body tucked into a ball, coming up onto both feet in a low crouch', 'the roll'),
    'listen': _new('north-east', 'leaning forward and to one side with one hand cupped behind the ear, holding very still, breathing slightly', 'an ear to it (turned toward it, back three-quarter view)'),
    'knock': _new('north-east', 'standing and lifting one closed fist to head height, tapping three times with small movements of the wrist, the other arm hanging', 'knocking'),
    'climb_down': _new('north', CLIMB, 'down from one balcony to the next, hand under hand'),
    'hide_flat': _new('south', 'standing very straight with both arms held out low and wide at the sides, the open palms turned backwards, the chin lifted and the head turned to one side, holding very still', 'hidden, pressed flat', True),
    'hide_curled': _new('south-east', 'sitting curled up small with the knees drawn up and both arms wrapped round them, the head up, holding very still', 'hidden, in the dark or low down', True),
    'hide_upright': _new('south', 'standing upright with both arms held tight against the body, holding very still, breathing shallowly', 'hidden, shut in', True),
}
BLOW = _new('south-east', 'both arms always together and both closed fists always pressed against each other, never parting: lifting the pressed fists up beside the ear with the elbows bent, then bringing them down hard until both arms are stretched out side by side in front of the belly, one foot stepping forward and the knees bending, the chest and face kept turned the same way', 'the heavy blow, both hands on it to the end (the first let go with one)')
# The owner, of the straight arm and the stiff fall (2026-12-28): "too long compared to the rest of the body", "needs to be a bit more organic". Everybody's again, the elbow bent and the body loose.
BENT = 'one arm raised in front with the elbow bent and close to the ribs and only the forearm pointing forward, the closed fist held a little in front of the chest at the height of the ribs'
TORCHES = {
    'torch_idle_n': _new('south-east', 'standing with %s, holding it steady, the other arm hanging at the side, breathing slightly, the head held up' % BENT, 'a light held out, standing, the elbow bent'),
    'torch_walk_n': _new('south-east', 'walking forward with steady strides, %s the whole time, the other arm swinging gently at the side, the head held up' % BENT, 'the same, walking'),
    'torch_run_n': _new('south-east', 'running forward with long strides, %s the whole time, the other arm pumping at the side, the head held up' % BENT, 'the same, running'),
}
STAB = _new('south-east', 'jabbing one closed fist forward at the height of the ribs, the elbow staying a little bent and the shoulder turning in behind it, one foot stepping forward, then pulling the fist back to the ribs, the head held up', 'the stab again: the first stretched his arm far too long')
TUMBLE = _new('north-east', 'tumbling loosely over sideways in the air, the knees bending up towards the chest and the back curling, one arm flung out wide and the other trailing behind, the body rolling and twisting as it goes over, then dropping feet first with the knees bent and one leg lower than the other, both arms waving above the head', 'over the banister, loose, not a plank')
# Taking the weapon off the back or the hip, and putting it away (the same frames backwards): the owner, round 71.
REACHES = {
    'draw_back': _new('south-east', 'first one hand reaching up and back over the shoulder on the left of the picture until the closed fist is behind the neck with the elbow pointing up, then that fist pulled up and forward over the shoulder and brought down until it is in front of the chest with the elbow bent, the feet staying where they are, the head held up', 'something long taken off the back'),
    'draw_gun': _new('south-east', 'first the arm on the left of the picture bending at the elbow so the closed fist lifts to the belt on the hip on the left of the picture, then that arm swinging forward and up until it is held out straight in front at chest height pointing to the right of the picture, the other arm hanging still at the side, the feet staying where they are, the head held up', 'the gun out of its holster on the near hip'),
    'draw_blade': _new('south-east', 'first the arm on the right of the picture reaching down across the front of the belly until the closed fist is at the belt on the hip on the left of the picture, then that forearm pulling back across and up until the closed fist is held in front of the chest on the right of the picture with the elbow bent, the other arm hanging still at the side, the feet staying where they are, the head held up', 'a knife across the body out of its sheath on the near hip'),
    'draw_hip': _new('south-east', 'first the arm on the right of the picture reaching down until the closed fist is at the belt on the hip, then that forearm lifting forward and up until the closed fist is held out in front of the chest with the elbow bent, the other arm hanging still at the side, the feet staying where they are, the head held up', 'something small taken off the hip, or out of a pocket'),
}
# Second takes, by person: what the first one got wrong, asked for again in clearer words (the first look, 2026-12-28).
GUN_ARM = {
    '_n': 'only the near arm moving, the one in front of the body on the left of the picture: first its elbow bends out to the left and its closed fist lifts to the hip, then that whole sleeve swings across the front of the chest and points straight to the right of the picture at shoulder height, covering the chest, the far arm hanging still and hidden behind the body, the feet staying where they are, the head held up',
    '_n2': 'first the elbow on the left of the picture pushing out backwards to the left with that closed fist at the waist, then that same arm pushed forward across the chest until it is straight out to the right of the picture at shoulder height, its sleeve in front of the chest, the other arm never lifted, the feet staying where they are, the head held up',
}
AGAIN = {'vivianne': {
    'walk_se_b': _new('south-east', 'walking forward with long relaxed strides, the arms hanging apart at the sides and swinging back and forth past the hips in turn, the hands far from each other, the coat swaying, the head held up',
                      'the walk again: the first clasped her hands at the belt'),
    'hold_idle_b': _new('south-east', 'lifting one arm bent at the elbow until the closed fist is held up beside the shoulder, then staying on guard with the fist raised, the knees slightly bent, the head held up',
                        'the ready stance again: the first never raised the fist'),
    'walk_se_c': dict(STRIDE),
    'swing_slash_b': _new('south-east', SLASH,
                          'the cut again: the first painted a white streak and turned her round'),
    'dying_idle_b': _new('south-east', DYING,
                         'dying, standing, again: the first only stood there'),
    'climb_down_b': _new('north', CLIMB,
                         'hand under hand again: the first never moved a hand'),
    'vault_over_n2': _new('north-east', 'falling over backwards in the air, the head going to the left and the feet to the right, the face to the sky, the knees bent up and the back curling, one arm flung out, then the legs swinging down and dropping feet first with the knees bent and both arms waving above the head', 'over the banister again: the first dived face down'),
    'hide_flat_b': _new('south', 'standing very straight and stiff with both arms straight down and slightly out from the sides, the open palms turned backwards, the chin lifted and the head turned to one side, holding very still',
                        'pressed flat again: the first had her hands on her hips'),
}, 'alex': {
    'vault_over_b': _new('north-east', 'rolling sideways through the air, the body lying level on its side with the head to the left and both legs together to the right, then the legs swinging down until the body hangs upright with both arms up', 'over the banister (the first dived the other way, a white band at the waist)'),
    'torch_run_b': _new('south-east', 'running fast with long strides, one arm held straight out in front at chest height the whole time and never lowered, the fist closed, the other arm pumping at the side', 'running with the torch (the first let the arm drop)'),
    'listen_b': _new('north-east', 'leaning forward a little, the near arm bent with the elbow out and the open hand cupped beside the ear, the far arm hanging straight down out of sight, holding still', 'listening (the first put the far arm under the chin, a beard)'),
}}
NAMED = r'\b(bat|crowbar|hammer|knife|sword|blade|gun|pistol|torch|light|weapon|bottle|tin|rope|door|wall|stairs?|rail|bannister|floor|ground|room|zombie|monster|game)\b'     # a thing or a place that is named is drawn


def takes(who):
    """{take: recipe} that `who` still needs, his own words with hers added."""
    out = {} if who == 'joe' else _had()
    out.update({k: dict(v) for k, v in NEW.items()})
    out.update({k: dict(v) for k, v in REACHES.items()})
    if who in ('amina', 'alex'):
        out['walk_se'] = dict(STRIDE)
        out['dying_idle'] = dict(out['dying_idle'], text=DYING)
    out.update({k: dict(v) for k, v in AGAIN.get(who, {}).items()})
    out.update({k: dict(v) for k, v in TORCHES.items()})
    out['vault_over_n'] = dict(TUMBLE)
    if who in ('amina', 'alex'):                                             # (the first raised the far arm)
        for tail, text in GUN_ARM.items(): out['draw_gun' + tail] = _new('south-east', text, 'the gun out of its holster on the near hip again: the first used the far arm')
    out['swing_heavy_n'] = dict(BLOW)
    if who != 'joe':
        out['swing_heavy_n2'] = _new('south-east', 'both closed fists pressed together the whole time, never apart: first both fists held up together over the shoulder on the left of the picture, beside the ear and behind the head, both elbows bent to that side; then both arms swept down together to the right of the picture until they are stretched out side by side in front of the belly, one foot stepping forward', 'the heavy blow again: the first held the hands either side of the head')
    if who == 'amina':                                                       # drawn a second time from the ground up (her legs were too short): each thing asked for once, in the words that worked
        for gone in ('torch_idle', 'torch_walk', 'torch_run', 'vault_over'): del out[gone]
        out['hurt2'] = _new('south-east', 'the head and shoulders jerking backwards and to one side, one foot stepping back, both arms lifting a little, the face blank and calm, then settling back upright', 'hurt')
        out['swing_stab'] = dict(STAB)
        out['hold_walk'] = _new('south-east', 'walking forward with steady strides, the arm on the right of the picture bent sharply at the elbow with the closed fist held up in front of the shoulder, that arm completely still in every frame, only the other arm swinging at the side, the head held up', 'a weapon in the fist, walking (the first never raised it)')
    if who == 'alex':
        out['search_ne_n'] = _new('north-east', 'the near arm stretched out to the right at chest height with the elbow a little bent, its hand moving slowly up, down and along, picking about, the far arm hanging straight down out of sight, the head still and held up, the feet staying where they are', 'searching something tall again: the first put the far hand under his chin, a beard')
    if who in ('joe', 'alex'):
        out['swing_stab_n'] = dict(STAB)
    if who != 'vivianne':
        out['torch_run_n2'] = _new('south-east', 'running forward with long strides, the arm on the right of the picture held out in front with the elbow bent and the closed fist in front of the chest, that arm completely still in every frame, only the other arm pumping behind the back, the chest turned the same way the whole time, the head held up', 'running with the torch again: the first swapped arms')
    if who in LOOKS:
        far = 'walking forward with long open strides, one foot planted far out in front and the other far behind on its toes at every step, '
        out['hold_walk_n'] = _new('south-east', far + 'the arm on the right of the picture bent sharply at the elbow with the closed fist held up in front of the shoulder, that arm completely still in every frame, only the other arm swinging at the side, the head held up', 'walking with a weapon up again: the first shuffled')
        out['hold2_walk_n'] = _new('south-east', far + TWO + ' the whole time, the head held up', 'walking with a bat in both hands again: the first shuffled')
        out['torch_walk_n2'] = _new('south-east', 'walking forward with long open strides, one foot planted far out in front and the other far behind on its toes at every step, the arm on the right of the picture held out in front with the elbow bent and the closed fist in front of the chest, that arm completely still in every frame, only the other arm swinging at the side, the head held up', 'walking with the torch again: the first shuffled')
    if who == 'vivianne':
        for r in out.values():
            if r['how'] == 'custom':
                r['text'] += HAIR
    return out


# ---- the stills ------------------------------------------------------------------------------------------------------------------------------------------
LOOKS = ('amina', 'alex')                                                    # drawn whole since round 84 (amina_look.py, alex_look.py), not on Joe's: the answers before that are in <who>_before/


def looked(who, direction):
    """The settled drawing on the service's canvas: the feet on its row, the chest over the middle Joe's is over."""
    import alex_look
    import amina_look
    side = MIRRORED.get(direction, direction)
    f = {'amina': amina_look, 'alex': alex_look}[who].picture(side).convert('RGBA'); f = f.crop(f.getbbox())
    mid = lambda im: (lambda b: (b[0] + b[2] - 1) / 2.0)(im.crop((0, im.getbbox()[1] + 15, im.width, im.getbbox()[1] + 30)).getbbox())
    out = Image.new('RGBA', (G.CANVAS, G.CANVAS), (0, 0, 0, 0))
    out.paste(f, (round(mid(G.turn_canvas(side)) - mid(f)), G.FEET_ROW + 1 - f.height))
    return out.transpose(Image.FLIP_LEFT_RIGHT) if direction in MIRRORED else out


def still(who, direction):
    """One of them, standing, from that side: the design (tools/art/cast.py) on Joe's own approved still, on the service's canvas."""
    if who in LOOKS: return looked(who, direction)
    src = G.turn_canvas(MIRRORED.get(direction, direction))
    g = np.full((CP.H, CP.W), '.', dtype='<U1')
    letters = CP._letters(src)
    for y, x in zip(*np.nonzero(letters != '.')):
        g[y + DOWN, x] = letters[y, x]
    view = VIEWS[MIRRORED.get(direction, direction)]
    if view == 'se':
        f = NB.parts(g)
        f.head = {(int(x), int(y)) for y, x in zip(*np.nonzero(g != '.')) if not f.r[y, x]}
        f.view = 'se'
    else:
        f = CP.standing(g, view)
    f.name, f.i, f.look = 'still', 0, ''
    f = C.rebuild(f, C.CAST[who]['build'])
    pic = C.paint(f, who, C.hang([f], 'idle')[0] if who == 'vivianne' else [])
    out = Image.new('RGBA', (G.CANVAS, G.CANVAS), (0, 0, 0, 0))
    out.paste(pic, (0, -DOWN))
    return out.transpose(Image.FLIP_LEFT_RIGHT) if direction in MIRRORED else out


DIRS = ('south', 'south-east', 'east', 'north-east', 'north', 'north-west', 'west', 'south-west')


def stills():
    return {(who, d): still(who, d) for who in WHO for d in DIRS}


def turn_sheet(made, zoom=5):
    """The four of them turning on the spot, Joe first: to look at."""
    out = Image.new('RGBA', (len(DIRS) * 40, 4 * 56), (96, 96, 104, 255))
    for j, who in enumerate(('joe',) + WHO):
        for i, d in enumerate(DIRS):
            im = G.turn_canvas(d) if who == 'joe' else made[(who, d)]
            out.alpha_composite(im.crop((12, 5, 52, 60)), (i * 40, j * 56))
    return out.resize((out.width * zoom, out.height * zoom), Image.NEAREST).convert('RGB')


def path_of(who, d):
    return os.path.join(OUT, who, 'char', 'input_%s.png' % d)


def faults(made):
    """What is not fit to send, as sentences."""
    out = []
    for (who, d), im in made.items():
        on = np.asarray(im)[:, :, 3] > 0
        ys, xs = np.nonzero(on)
        his = np.asarray(G.turn_canvas(d))[:, :, 3] > 0
        if ys.max() != G.FEET_ROW:
            out.append('%s %s: the feet are on row %d of the canvas, not %d' % (who, d, ys.max(), G.FEET_ROW))
        if xs.min() < 4 or xs.max() > G.CANVAS - 5 or ys.min() < 4:
            out.append('%s %s: too near the edge of the canvas' % (who, d))
        if abs(int(ys.min()) - int(np.nonzero(his)[0].min())) > 4:
            out.append('%s %s: not a person of about his height' % (who, d))
        if len(C.pieces(on, True)) != 1:
            out.append('%s %s: in %d pieces' % (who, d, len(C.pieces(on, True))))
    for who in ('joe',) + WHO:
        for name, r in takes(who).items():
            if r.get('retired'):
                out.append('%s %s: a take that was refused' % (who, name))
            if r['dir'] not in DIRS:
                out.append('%s %s: no such view as %s' % (who, name, r['dir']))
            if name in NEW and re.search(NAMED, r['text']):
                out.append('%s %s: names a thing (%s): it would be drawn' % (who, name, re.search(NAMED, r['text']).group(0)))
    return out


def count(who):
    t = takes(who)
    low = sum(1 for r in t.values() if r.get('low'))
    return (0.0 if who == 'joe' else 0.25), len(t) - low, low


# ---- sending ---------------------------------------------------------------------------------------------------------------------------------------------
def _as(who):
    """Point the machinery that made Joe's clips at one of the others: their stored character, their folder, their takes."""
    if who != 'joe':
        JA.CHARACTER_FILE = os.path.join(OUT, who, 'char', 'character.json')
    JA.OUT = os.path.join(OUT, who)
    JA.RECIPES = takes(who)


def do_plan(who, names):
    total = 0.0
    for w in ([who] if who else ['joe'] + list(WHO)):
        store, now, low = count(w)
        total += store + now + low
        print('%-9s %s%2d takes%s' % (w, 'store them 0.25, then ' if store else '(stored already) ', now, ', and %d low ones (hiding)' % low))
        if who:
            _as(w)
            for n in names or JA.RECIPES:
                r = JA.RECIPES[n]
                print('   %-16s %-10s %s\n   %-16s %-10s %s' % (n, r['dir'], r['note'], '', '', r.get('text') or 'the service\'s own "%s"' % (r.get('action') or r.get('id'))))
    print('all of it once: about %.0f generations; with the retakes Joe needed (about one in two again): about %.0f' % (total, total * 1.5))
    print('DRY RUN: nothing sent, nothing spent.')
    return 0


def main(argv):
    if argv[:1] == ['--check']:
        made = stills()
        bad = ['PROBLEM ' + f for f in faults(made)]
        for (who, d), im in made.items():
            p = path_of(who, d)
            if not os.path.exists(p) or (np.asarray(Image.open(p).convert('RGBA')) != np.asarray(im)).any():
                bad.append('STALE ' + os.path.relpath(p, REPO))
        for b in bad:
            print(b)
        print('the pixel lab order: %d stills, %d takes to make%s' % (len(made), sum(count(w)[1] + count(w)[2] for w in ('joe',) + WHO), ', %d faults' % len(bad) if bad else ''))
        return 1 if bad else 0
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    sub = ap.add_subparsers(dest='cmd', required=True)
    sub.add_parser('stills')
    p = sub.add_parser('plan')
    p.add_argument('who', nargs='?', choices=('joe',) + WHO)
    p.add_argument('takes', nargs='*')
    p = sub.add_parser('store')
    p.add_argument('who', choices=WHO)
    p.add_argument('--go', action='store_true')
    p = sub.add_parser('run')
    p.add_argument('who', choices=('joe',) + WHO)
    p.add_argument('takes', nargs='+')
    p.add_argument('--go', action='store_true')
    p.add_argument('--again', action='store_true', help='spend on a take that already has a saved (paid) answer')
    args = ap.parse_args(argv)
    if args.cmd == 'stills':
        made = stills()
        for (who, d), im in made.items():
            os.makedirs(os.path.dirname(path_of(who, d)), exist_ok=True)
            im.save(path_of(who, d))
        turn_sheet(made).save(os.path.join(OUT, 'turn.png'))
        print('\n'.join(faults(made)) or 'the eight stills of %s: %s' % (', '.join(WHO), os.path.relpath(OUT, REPO)))
        return 1 if faults(made) else 0
    if args.cmd == 'plan':
        for n in args.takes:
            if n not in takes(args.who):
                raise SystemExit('unknown take %s (have: %s)' % (n, ', '.join(takes(args.who))))
        return do_plan(args.who, args.takes)
    if args.cmd == 'store':
        if faults(stills()):
            raise SystemExit('the stills are not fit to send: run --check')
        G.turn_canvas = lambda d, _was=args.who: Image.open(path_of(_was, d)).convert('RGBA')      # (the same request that stored Joe, with their pictures and their words)
        G.DESCRIPTION = DESCRIPTION[args.who]
        return G.do_import(argparse.Namespace(out=os.path.join(OUT, args.who, 'char'), go=args.go, seed=1))
    _as(args.who)
    for n in args.takes:
        if n not in JA.RECIPES:
            raise SystemExit('unknown take %s (have: %s)' % (n, ', '.join(JA.RECIPES)))
    if not os.path.exists(JA.CHARACTER_FILE):
        raise SystemExit('%s is not stored with the service yet: `store %s` first' % (args.who, args.who))
    return JA.do_run(args.takes, args.go, args.again)


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

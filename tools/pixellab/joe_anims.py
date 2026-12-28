#!/usr/bin/env python3
"""JOE'S REMAINING ANIMATIONS through Pixel Lab on the STORED character (owner 2026-12-07: "moving up (N or NE/NW) ... searching nodes, hurt, dying (hunched over, holding their body as they can
still move), death, dead on floor, crouching down, crouch searching nodes, crouching to open the pack ... let's see what we can do with our tokens before it's no longer free").

The character is the one tools/pixellab/joe_gait.py imported (docs/art_reference/joe_gait_pixellab/char/character.json). Every recipe below is ONE job for ONE direction of it
(1 generation at this 64 x 64 canvas for an 8-frame clip). Three kinds:

  action    a website template action (`walking`, `running` ...; the service writes its own prompts and refuses a description: measured)       POST /animate-character, template_action
  template  a skeleton template clip by id (`falling-back-death`, `taking-punch`, `crouched-walking` ...; an unknown id is refused FREE with the list)   mode "template", template_animation_id
  custom    our own words, on PixMiniMax (`action_description`: the movement or pose only, no places or objects)                                   mode "pixminimax", action_description

    python3 tools/pixellab/joe_anims.py plan  [NAME ...]          # DRY RUN: prints each request and what it should cost; sends NOTHING (the default for every command that could spend)
    python3 tools/pixellab/joe_anims.py run   NAME ... --go       # one at a time (the trial allows one running job): submits, waits, saves EVERY response before anything is processed; skips a name already saved (paid), RESUMES one submitted but never saved (--again spends a second time)
    python3 tools/pixellab/joe_anims.py look  NAME ...            # free: a contact sheet of the raw frames and a looping GIF of each saved response

Responses are kept in docs/art_reference/joe_anims_pixellab/<name>/ (request_response.json, response.json, run.json) so the strips can always be rebuilt for free.
Nothing sent to the service names the game, its owner or anything but a plain description of a young man's clothes and the movement wanted."""
import argparse
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
import pixellab_client as PL  # noqa: E402
import joe_gait as G  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

CHARACTER_FILE = os.path.join(REPO, 'docs', 'art_reference', 'joe_gait_pixellab', 'char', 'character.json')
OUT = os.path.join(REPO, 'docs', 'art_reference', 'joe_anims_pixellab')

RECIPES = {
    # --- moving up: the website's walking template on the back (N) and the back three-quarter (NE; the engine flips it for NW) -------------------------------------------------------------------
    'walk_n':   {'how': 'action', 'action': 'walking', 'dir': 'north', 'note': 'moving straight up (away from the camera): toward a door, a balcony, a set-back piece, the stairs'},
    'walk_ne':  {'how': 'action', 'action': 'walking', 'dir': 'north-east', 'note': 'moving up and to the right (flipped for the left): the diagonal step up to a door'},
    # --- skeleton templates: RETIRED (owner 2026-12-07 on the first three, "too light and bright and not quite what Joe looks like ... they look like fake versions"). Measured on the saved
    # responses: the three come back with 23-37 % of their pixels OFF Joe's palette and a mean luminance of 109-121 against the agreed Joe's 103.6, while every PixMiniMax clip (the walks, the
    # run, search, the dying walk) comes back 0 % off the palette and within 4 of his brightness. Template mode re-renders the character; PixMiniMax keeps the stored one. Kept on disk as the
    # evidence; `run` refuses them (retired) and the strips are never built from them. The replacements are the custom clips below (death, hurt, crouch_walk).
    'death_t':  {'how': 'template', 'id': 'falling-back-death', 'dir': 'south-east', 'retired': True, 'note': 'RETIRED: off-model (template mode)'},
    'hurt_t':   {'how': 'template', 'id': 'taking-punch', 'dir': 'south-east', 'retired': True, 'note': 'RETIRED: off-model (template mode)'},
    'crouchwalk_t': {'how': 'template', 'id': 'crouched-walking', 'dir': 'south-east', 'retired': True, 'note': 'RETIRED: off-model (template mode)'},
    # --- our own words ----------------------------------------------------------------------------------------------------------------------------------------------------------------------
    'search':   {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                 'text': 'leaning slightly forward and reaching out with one hand, rummaging with small repeated hand movements, the other arm held close to the body',
                 'note': 'searching a shelf or a drawer, standing'},
    'dying_walk': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                   'text': 'hunched over, clutching the stomach with one hand, staggering forward slowly with small shuffling steps',
                   'note': 'dying: hunched, holding the body, can still move'},
    'dying_idle': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                   'text': 'hunched over, one hand pressed against the stomach, the other arm hanging, swaying slightly from side to side, breathing heavily, standing in place',
                   'note': 'dying, standing still: hunched, holding the body'},
    'crouch_down': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                    'text': 'crouching down from standing: bending the knees and lowering the body smoothly into a low crouch, hands coming forward for balance, ending fully crouched and still',
                    'note': 'crouching down (a one-shot; the engine plays it backwards to stand up)'},
    'crouch_search': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                      'text': 'crouched low on bent knees, leaning forward and reaching one hand out and down, rummaging with small repeated hand movements, the other hand resting on the knee',
                      'note': 'searching a low shelf or a drawer, crouched'},
    # (the first crouch_search came back with the head bent forward and squashed on seven of its nine frames - the owner: "problems with the head and face. They look squished, and the hair isn't great" -
    # and the agreed-head pin cannot be laid on a bent-over head (it would delete the shoulders): so the retry keeps the head UP)
    'crouch_search2': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 2,
                       'text': 'crouched low on bent knees with the back straight and the head held up, one hand reaching forward and down to the floor, rummaging with small repeated hand movements',
                       'note': 'searching a low shelf or a drawer, crouched, head up (the retry)'},
    # (retries for clips that came back nearly STATIC: the crouch-walk's frames 5-8 and the open pack's frames 1-8 are the same picture; and the hurt's face went to a shout: owner wants the face kept)
    'crouch_walk2': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 3,
                     'text': 'creeping forward in a deep crouch, the knees bent low and the back bent forward, taking slow exaggerated steps with the legs clearly alternating, one foot lifting and placing ahead of the other',
                     'note': 'crouch-walk, a clear step (the retry)'},
    'hurt2':   {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 2,
                'text': 'flinching sharply from a blow, the torso jerking backwards and to one side while the face stays blank and calm, then settling back upright',
                'note': 'hurt, the face kept (the retry)'},
    'pack_open2': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 2,
                   'text': 'kneeling on one knee, leaning forward, both hands moving up and down in front of the knees as if sorting through a bag, the head bobbing slightly as they look down',
                   'note': 'kneeling at the open pack, more movement (the retry)'},
    'pack_kneel': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                   'text': 'kneeling down on one knee, lowering the body, leaning forward with both hands reaching in front of the knees',
                   'note': 'kneeling to open the pack (a one-shot)'},
    'pack_open': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                  'text': 'kneeling on one knee, leaning forward, both hands busy in front of the knees with small repeated movements, glancing down',
                  'note': 'kneeling at the open pack (a loop)'},
    # --- round 53i (owner 2026-12-08, playing the clips): "crouching to open the bag, a bit of a jump from crouching to the bag opening ... a frame missing or the transition is not clean"; "when the bag is open Joe moves
    # his arms a lot quickly like doing a choo choo train motion ... off putting and too quick"; "when searching Joe has this motion with his hand that frankly looks like he is jerking it. It should look like
    # scavenging, and I think for this, rotating to NW/NE would be preferable rather than having Joe seemingly always look forward toward the player. We need dynamic movement now we have animation sprites."
    # The pack's two clips were two SEPARATE generations (so the open pack's body never matched where the kneel ended: 56-83 % of the pixels differ), and the open one was asked for "both hands moving up and
    # down" (the retry for a nearly static first take) at 6 fps. The fix is ONE take that does the descent AND the slow sort, cut in two where the body is already kneeling - the join is two neighbouring frames
    # of the same generation. The two searches are asked for in the back three-quarter (north-east) view, the way Joe faces the shelf (the engine flips it for the left).
    'search_ne': {'how': 'custom', 'dir': 'north-east', 'frames': 8, 'keep_first': False, 'seed': 1,
                  'text': 'standing and reaching forward with both hands, slowly feeling and sorting through things in front of the body, the head tilting down and turning slightly from side to side as they look, small gentle movements',
                  'note': 'searching a shelf or a drawer, standing, turned toward it (back three-quarter view; the engine flips it for the left)'},
    'crouch_search_ne': {'how': 'custom', 'dir': 'north-east', 'frames': 8, 'keep_first': False, 'seed': 1,
                         'text': 'crouched low on bent knees with the back straight, both hands reaching forward and down, slowly feeling and sorting through things in front of the feet, the head tilting down and turning slightly, small gentle movements',
                         'note': 'searching a low shelf or a drawer, crouched, turned toward it (back three-quarter view)'},
    'pack_calm': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 1, 'retired': True,
                  'text': 'lowering down onto one knee and leaning forward with the head bowed, then both hands resting low in front of the knees, slowly lifting and lowering one hand to look through a bag, calm and unhurried',
                  'note': 'RETIRED: calm and one take, but the head bowed into a hair-bowl on seven of its nine frames (the agreed head cannot be laid on a bent head; the owner has refused that look before). Kept as the evidence.'},
    'pack_calm2': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 1,
                   'text': 'lowering down onto one knee, then kneeling upright with the back straight and the head held up, both hands resting low in front of the knees, slowly lifting and lowering one hand, calm and unhurried',
                   'note': 'kneeling at the pack: the descent AND a slow sort in ONE take, the head up (the agreed head pins on all nine frames); cut into the kneel (frames 0-3) and the loop (3-8 and back)'},
    # --- the replacements for the retired template clips: PixMiniMax keeps the stored character's own palette (measured, above) ----------------------------------------------------------------
    'death':    {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                 'text': 'falling over backwards, the body toppling and landing flat on the back on the ground, arms flung out, then lying completely still',
                 'note': 'death: falls backwards and lies still (its last frame is also the body on the floor)'},
    # The owner rejected 'death' above (2026-12-07: "I am not fond of the death one with the jumping back, I like how the temp asset dies, where it falls to its knees then keels over and falls forward on the
    # floor. It's simple, not dramatic, and brutal"): the template's own death is a stagger, a drop onto the knees, a topple FORWARD and a body flat on its face, head to the right.
    'death_f':  {'how': 'custom', 'dir': 'east', 'frames': 8, 'keep_first': False,
                 'text': 'staggering, the knees giving way and sinking down onto the knees with the head drooping, then toppling forward and falling flat on the face on the ground, arms limp, then lying completely still',
                 'note': 'death, the template\'s way: to the knees, then forward onto the floor (profile view)'},
    'death_f_se': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                   'text': 'staggering, the knees giving way and sinking down onto the knees with the head drooping, then toppling forward and falling flat on the face on the ground, arms limp, then lying completely still',
                   'note': 'death, the template\'s way, in the three-quarter view the idle is drawn in'},
    'hurt':     {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                 'text': 'recoiling from a blow, the head and shoulders snapping back and to the side, flinching with a grimace, then straightening up again',
                 'note': 'hurt: a flinch'},
    'crouch_walk': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False,
                    'text': 'walking in a low crouch with the knees bent, the body lowered and leaning forward, moving carefully with small steps',
                    'note': 'crouch-walk'},
    # --- round 53o (owner 2026-12-09: "Both, but in the appropriate order for correct work" - the second half: Joe's stairs walks, to fit a sprite animation into the stairs transition). The pan moves him straight up
    # or straight down the screen along a flight (never sideways), so the two views are the BACK (north: he climbs away from the camera, as `walk_up` already does) and the FRONT (south: he comes down toward it), the two
    # narrowest drawings of him - a stance the width of his hips, which is what the stairwell's mouth can hold (the post's inner edge is 15 px beside the column he stands on, `StairPan.SPAWN_*_BOTTOM` against
    # `*_POST_X_*`; whatever is drawn past it is cut, round 53n). The words are the movement only (no stairs, no rail: a
    # description of a place is drawn into the picture - measured on the search clips), and each asks for the knee lift / the drop that makes a flight read as a flight and not a floor walk.
    'stairs_up':   {'how': 'custom', 'dir': 'north', 'frames': 8, 'keep_first': False, 'seed': 1,
                    'text': 'climbing, lifting each knee high and stepping up with every stride, the whole body rising a little with each step, the arms swinging gently, steady and unhurried',
                    'note': 'going UP a flight, back view: the knee lifted and the foot placed higher with each stride (played scrubbed by the height climbed)'},
    'stairs_down': {'how': 'custom', 'dir': 'south', 'frames': 8, 'keep_first': False, 'seed': 1,
                    'text': 'stepping down carefully, lowering one foot down ahead of the body and bending the knee to take each drop, the body sinking a little with every step, the arms held slightly out for balance',
                    'note': 'going DOWN a flight, front view: a careful drop onto each step (played scrubbed by the height descended)'},
    # --- round 53q (owner 2026-12-10: "the animation for jumping over the balcony at the stairwell, the leap over the bannister next to the staircase. N rotation to move up, grab the top of the bannister and then
    # vault over it, asset, now in NE or NW rotation depending on left or right stairwell, falls down behind the railing ... don't worry yet about the landing animation"). TWO takes, because the view changes at the
    # top of the vault (the way the climb's landing turns from N to NE): the BACK view reaches, grips and hauls the body over; the BACK THREE-QUARTER view (the engine flips it for the left stairwell) goes over and
    # drops. The walk up to the rail is `walk_up` already. The words are the movement only: no rail, no stairs, no well (a described place is drawn into the picture - measured on the search clips).
    'vault_up':   {'how': 'custom', 'dir': 'north', 'frames': 8, 'keep_first': False, 'seed': 1,
                   'text': 'reaching both hands up and out in front and gripping, then hauling the whole body upward, the knees lifting, swinging both legs up and over to the right, the body rising and turning sideways as it goes over the top',
                   'note': 'the banister vault, part 1, back view: reach, grip, haul the body up and swing the legs over to the right'},
    'vault_over': {'how': 'custom', 'dir': 'north-east', 'frames': 8, 'keep_first': False, 'seed': 1,
                   'text': 'tipping sideways over the top until the body is horizontal in the air, then letting go and dropping straight down, the arms flying up above the head, the legs trailing below the body, falling fast',
                   'note': 'the banister vault, part 2, back three-quarter view (flipped for the left stairwell): over the top, let go, drop'},
    # --- round 53r (owner 2026-12-10, after 53q: "Might as well try to tie up the stairs entirely while we're at it eh, and that's the leap"): the vault's LANDING, deferred in 53q. In the view the idle and the crouch are
    # drawn in (south-east: he lands upright and facing the camera, as the old crouch did), ONE take: a standing start, the knees taking the impact, the body low, then straightening. The words keep the head UP and
    # the back straight (a bent head is what made the first crouch-search and the first pack take come back as a hair-bowl: the agreed head cannot be laid on it) and say nothing of a floor or a place.
    'vault_land': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 1,
                   'text': 'landing from a drop onto both feet, the knees bending sharply to take the impact and the body dropping low with the back straight and the head held up, one hand touching down for balance, then rising slowly back to standing',
                   'note': 'the banister vault\'s LANDING: the knees take the impact, a low squat, then standing up (south-east view, the idle\'s own)'},
    # --- round 53s (owner 2026-12-10, on the landing's back burner: "Screw it, do the falling on the arse and getting up to idle. That sounds like a cute animation to have in place. Let's try it"): the landing of a fall
    # that HURTS (the squat above stays for one that does not): in the idle's view, he drops onto his backside, sits a moment with his hands behind him, then pushes himself up to standing. The head is held UP (see
    # the note above: a bowed head comes back as a hair-bowl the agreed head cannot be laid on) and nothing names a floor or a place. The last job the trial's balance paid for (1.75 -> 0.75): no retry.
    'vault_fall': {'how': 'custom', 'dir': 'south-east', 'frames': 8, 'keep_first': False, 'seed': 1,
                   'text': 'falling back and sitting down hard on the backside with the legs out in front, both hands pressed down behind for support and the head held up, then pushing up with both hands, getting the feet under the body and rising to standing',
                   'note': 'the banister vault\'s LANDING when the fall hurts: he sits down hard on his backside, hands behind him, then pushes himself up to standing (south-east view, the idle\'s own)'},
}

DESCRIPTION_NOTE = 'the stored character keeps its own look: no description is sent'


def character_id():
    return json.load(open(CHARACTER_FILE, encoding='utf-8'))['character_id']


def body_for(name):
    r = RECIPES[name]
    body = {'character_id': character_id(), 'directions': [r['dir']], 'seed': r.get('seed', 1)}
    if r['how'] == 'action':
        body.update({'template_action': r['action'], 'mode': 'pixminimax', 'keep_first_frame': r.get('keep_first', True)})
    elif r['how'] == 'template':
        body.update({'template_animation_id': r['id'], 'mode': 'template'})
        body.pop('seed')                                    # (template mode does not honour a seed: measured on the walking template)
    elif r['how'] == 'skeleton':                            # a template clip on their own skeleton, with the site's motion sliders (stride, arm_swing, posture, leg_extension): 2-4 generations
        body.update({'template_animation_id': r['id'], 'mode': 'skeleton-v3', 'motion_adjustments': r['motion']})
    else:
        body.update({'action_description': r['text'], 'mode': 'pixminimax', 'frame_count': r.get('frames', 8), 'keep_first_frame': r.get('keep_first', True)})
        if r.get('pose'):
            body['initial_pose'] = r['pose']
    return body


def folder(name):
    return os.path.join(OUT, name)


def do_plan(names):
    for n in names:
        print('%-14s %s' % (n, RECIPES[n]['note']))
        print('   POST /animate-character ::', json.dumps(G.summary(body_for(n))))
    print('estimated cost: about %d generation(s) (1 each for a template clip or an 8-frame clip at this canvas; 16 frames would be 2)' % len(names))
    print('DRY RUN: nothing sent, nothing spent. `run NAME ... --go` sends.')
    return 0


def submit_with_retry(body, wait_total=1200):
    """One job at a time: the trial account answers 429 ("too many running jobs") while another of ours runs, so wait and ask again (a 429 is never charged)."""
    t0 = time.time()
    while True:
        try:
            return PL.request('POST', '/animate-character', body)
        except PL.PixelLabError as err:
            if 'HTTP 429' in str(err) and time.time() - t0 < wait_total:
                time.sleep(20)
                continue
            raise


def wait_for(name, job, body, group):
    """Poll one job to the end and save its response BEFORE anything else touches it."""
    t0 = time.time()
    while time.time() - t0 < 1800:
        try:
            st = PL.request('GET', '/background-jobs/' + job)
        except PL.PixelLabError as err:
            print('%s poll error: %s' % (name, str(err)[:200]))
            time.sleep(8)
            continue
        status = (st or {}).get('status')
        if status == 'completed':
            G.save_json(os.path.join(folder(name), 'response.json'), st)
            G.save_json(os.path.join(folder(name), 'run.json'), {'endpoint': '/animate-character', 'job': job, 'params': G.summary(body), 'usage': st.get('usage'), 'animation_group_id': group})
            print('%-14s completed after %d s; usage %s' % (name, int(time.time() - t0), st.get('usage')))
            return True
        if status in ('failed', 'error', 'cancelled'):
            print('%-14s %s: %s' % (name, status, json.dumps(st)[:400]))
            return False
        time.sleep(8)
    print('%-14s STILL RUNNING after 30 min: job %s (its id is in request_response.json; `run` resumes it)' % (name, job))
    return False


def do_run(names, go, again):
    """SERIAL, because the trial allows one running job: for each name, skip it when its response is saved (it was PAID for; --again spends a second time), RESUME a submitted job
    whose response was never saved (no second charge), else submit it and wait."""
    if not go:
        return do_plan(names)
    before = PL.balance()
    print('balance before:', PL.describe_balance(before))
    for n in names:
        if RECIPES[n].get('retired'):
            print('%-14s RETIRED (off-model; see the note above RECIPES): not sent' % n)
            continue
        d = folder(n)
        os.makedirs(d, exist_ok=True)
        done_file, sent_file = os.path.join(d, 'response.json'), os.path.join(d, 'request_response.json')
        if os.path.exists(done_file) and not again:
            print('%-14s already saved (paid for): skipped' % n)
            continue
        body = body_for(n)
        if os.path.exists(sent_file) and not os.path.exists(done_file) and not again:
            sent = json.load(open(sent_file, encoding='utf-8'))
            jobs = sent.get('background_job_ids') or []
            if jobs:
                print('%-14s resuming job %s (already submitted; no second charge)' % (n, jobs[0]))
                wait_for(n, jobs[0], body, sent.get('animation_group_id'))
                continue
        try:
            resp = submit_with_retry(body)
        except PL.PixelLabError as err:
            print('%-14s REFUSED: %s' % (n, str(err)[:700]))            # (a 422 costs nothing)
            continue
        G.save_json(sent_file, resp)                                      # saved BEFORE anything else
        jobs = resp.get('background_job_ids') or []
        if not jobs:
            print('%-14s no job in the answer: %s' % (n, json.dumps(resp)[:300]))
            continue
        print('%-14s submitted: job %s' % (n, jobs[0]))
        wait_for(n, jobs[0], body, resp.get('animation_group_id'))
    after = PL.balance()
    print('balance after: ', PL.describe_balance(after))
    print('SPENT: %.2f generations' % (PL.generations_left(before) - PL.generations_left(after)))
    return 0


def raw_frames(name):
    resp = json.load(open(os.path.join(folder(name), 'response.json'), encoding='utf-8'))
    return [PL.from_b64(it).convert('RGBA') for it in G.image_list(resp)]


def do_look(names, scale=5):
    for n in names:
        frames = raw_frames(n)
        w, h = frames[0].size
        cols = min(len(frames), 5)
        rows = (len(frames) + cols - 1) // cols
        sheet = Image.new('RGBA', (cols * w * scale, rows * h * scale), (96, 96, 104, 255))
        dr = ImageDraw.Draw(sheet)
        gif = []
        for i, f in enumerate(frames):
            big = f.resize((w * scale, h * scale), Image.NEAREST)
            sheet.alpha_composite(big, ((i % cols) * w * scale, (i // cols) * h * scale))
            dr.text(((i % cols) * w * scale + 3, (i // cols) * h * scale + 3), str(i), fill=(255, 255, 0, 255))
            bg = Image.new('RGBA', big.size, (96, 96, 104, 255))
            bg.alpha_composite(big)
            gif.append(bg.convert('P', palette=Image.ADAPTIVE))
        sheet.convert('RGB').save(os.path.join(folder(n), 'look_sheet.png'))
        gif[0].save(os.path.join(folder(n), 'look.gif'), save_all=True, append_images=gif[1:], duration=110, loop=0, disposal=2)
        print('%-14s %d frames of %d x %d -> %s' % (n, len(frames), w, h, os.path.join(folder(n), 'look_sheet.png')))
    return 0


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    sub = ap.add_subparsers(dest='cmd', required=True)
    for cmd in ('plan', 'run', 'look'):
        p = sub.add_parser(cmd)
        p.add_argument('names', nargs='*')
        if cmd == 'run':
            p.add_argument('--go', action='store_true')
            p.add_argument('--again', action='store_true', help='spend on a recipe that already has a saved (paid) response')
    args = ap.parse_args(argv)
    names = args.names or sorted(RECIPES)
    for n in names:
        if n not in RECIPES:
            raise SystemExit('unknown recipe %s (have: %s)' % (n, ', '.join(sorted(RECIPES))))
    if args.cmd == 'plan':
        return do_plan(names)
    if args.cmd == 'look':
        return do_look(names)
    return do_run(names, args.go, args.again)


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except PL.PixelLabError as err:
        print('ERROR:', err)
        sys.exit(1)

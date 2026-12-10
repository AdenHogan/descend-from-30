#!/usr/bin/env python3
"""JOE'S SE WALK AND SE RUN through Pixel Lab's STORED-CHARACTER route (owner 2026-12-07: "a complete walking animation using SE rotation, and a run animation, again with SE ...
the risk is I worry that a run could look goofy, but let's see. Then we wire those into the game").

Two paid steps, then a free rebuild; every response is saved the moment it arrives (BEFORE any processing), so a bug after a paid job cannot lose the frames.

  1. `import`   `POST /v2/create-character-v3` in REFERENCE mode: the picked south sprite is the `reference_image` and the other seven hand-fixed directions are `direction_images`
                ("each is used exactly as drawn ... if every direction is covered nothing is generated: the character is imported for 0.25 generations"). The result is Joe, exactly as the
                owner approved him, as a character stored on Pixel Lab's side, which `animate-character` can then move. Spends 0.25.
  2. `animate`  `POST /v2/animate-character` for the SOUTH-EAST direction only (the 3/4 view the game plays standing, flipped for left) with one of the website's template actions
                (`walking`, `running`, `full sprinting`: 8 frames each, on PixMiniMax or v3). 64 x 64 at 8 frames = about 1 generation.
  3. `--from-response` rebuilds the frames, the strip sheet and the GIFs from a saved response and spends nothing.

    python3 tools/pixellab/joe_gait.py import  --out DIR                                  # DRY RUN: writes the eight canvases, prints the request, spends NOTHING
    python3 tools/pixellab/joe_gait.py import  --out DIR --go                             # 0.25 generations; writes DIR/character.json
    python3 tools/pixellab/joe_gait.py animate --out DIR --character-file C/character.json --action walking             # DRY RUN
    python3 tools/pixellab/joe_gait.py animate --out DIR --character-file C/character.json --action walking --go       # about 1 generation
    python3 tools/pixellab/joe_gait.py animate --out DIR --from-response DIR/response.json                              # rebuild, spends nothing

Nothing sent to the service names the game, its owner or anything but the pixels and a plain description of a young man's clothes."""
import argparse
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(REPO, 'tools', 'art'))
import pixellab_client as PL  # noqa: E402
import joe_turnaround as T  # noqa: E402
import walk_test as W  # noqa: E402
from PIL import Image  # noqa: E402

PICK = os.path.join(REPO, 'docs', 'art_reference', 'joe_turn_pixellab', 'pick')        # the owner-approved turn: turn_<direction>.png, one 20 x 48 canvas, boots on the bottom row
CANVAS, FEET_ROW = 64, 57                                                              # the turn's canvas: every direction on one 64 x 64, boots on row 57 (the same offset for all eight)
DESCRIPTION = ('a young man with swept blond hair, an olive-green field jacket over a brown knitted jumper with a row of buttons, blue jeans and black boots, '
               'arms at his sides; pixel art character for a side-scroller')
ACTIONS = {'walking': 'walking', 'running': 'running', 'sprint': 'full sprinting', 'full-sprinting': 'full sprinting'}   # the website's template actions (8 frames each)


def turn_canvas(direction):
    """One picked still on the shared 64 x 64 canvas: the SAME offset for all eight, so the views keep the alignment the turn gave them (south-east lands exactly where the quick walk's input did)."""
    still = Image.open(os.path.join(PICK, 'turn_%s.png' % direction)).convert('RGBA')
    out = Image.new('RGBA', (CANVAS, CANVAS), (0, 0, 0, 0))
    out.alpha_composite(still, ((CANVAS - still.width) // 2, FEET_ROW + 1 - still.height))
    return out


def save_json(path, obj):
    with open(path, 'w', encoding='utf-8') as fh:
        json.dump(obj, fh, indent=1)


def summary(body):
    return {k: ('<image>' if k in ('reference_image', 'custom_start_frame', 'end_frame') else
                ('<images: %s>' % ','.join(sorted(v)) if k == 'direction_images' else v)) for k, v in body.items()}


# ---- step 1: import the turn as a stored character ----------------------------------------------------------------------------------------------------
def do_import(args):
    os.makedirs(args.out, exist_ok=True)
    canvases = {d: turn_canvas(d) for d in T.DIRS}
    for d, c in canvases.items():
        c.save(os.path.join(args.out, 'input_%s.png' % d))
    body = {'description': DESCRIPTION, 'reference_image': PL.to_b64(canvases['south']),
            'direction_images': {d: PL.to_b64(c) for d, c in canvases.items() if d != 'south'},
            'n_directions': 8, 'view': 'side', 'template_id': 'mannequin', 'no_background': True, 'seed': args.seed}
    print('REQUEST POST /create-character-v3 ::', json.dumps(summary(body)))
    if not args.go:
        print('DRY RUN: nothing sent, nothing spent (the eight canvases are in %s). Add --go (the service says 0.25 generations when every direction is supplied).' % args.out)
        return 0
    before = PL.balance()
    print('balance before:', PL.describe_balance(before))
    resp = PL.request('POST', '/create-character-v3', body)
    save_json(os.path.join(args.out, 'request_response.json'), resp)                    # saved BEFORE anything else
    cid, job = resp.get('character_id'), resp.get('background_job_id')
    print('character', cid, 'job', job, 'usage at submission:', resp.get('usage'))
    save_json(os.path.join(args.out, 'character.json'), {'character_id': cid, 'job': job, 'seed': args.seed})
    t0 = time.time()
    done = PL.wait(job, every=4.0, timeout=900.0, log=print)
    print('completed in %d s; usage:' % int(time.time() - t0), done.get('usage'))
    save_json(os.path.join(args.out, 'response.json'), done)
    after = PL.balance()
    print('balance after: ', PL.describe_balance(after))
    spent = PL.generations_left(before) - PL.generations_left(after)
    print('SPENT: %.2f generations' % spent)
    try:
        save_json(os.path.join(args.out, 'character_record.json'), PL.request('GET', '/characters/%s' % cid))     # free: what the service stored
    except PL.PixelLabError as err:
        print('(could not read the stored character back: %s)' % err)
    save_json(os.path.join(args.out, 'run.json'), {'endpoint': '/create-character-v3', 'job': job, 'character_id': cid, 'params': summary(body), 'usage': done.get('usage'),
                                                   'generations_before': PL.generations_left(before), 'generations_after': PL.generations_left(after)})
    print('DONE')
    return 0


# ---- step 2: animate one direction ---------------------------------------------------------------------------------------------------------------------
def image_list(resp):
    """The frames of a finished job, whatever the service called the list: `last_response.images` (the quick walk's shape), else any list of image objects in `last_response`."""
    last = (resp or {}).get('last_response') or {}
    cands = []
    for key in ('images', 'frames'):
        if isinstance(last.get(key), list):
            cands.append(last[key])
    for v in last.values():
        if isinstance(v, list) and v and isinstance(v[0], (dict, str)):
            cands.append(v)
    for lst in cands:
        out = []
        for it in lst:
            if isinstance(it, dict) and isinstance(it.get('base64'), str):
                out.append(it)
            elif isinstance(it, str) and len(it) > 200:
                out.append(it)
        if out:
            return out
    raise PL.PixelLabError('no frames in last_response (keys: %s)' % sorted(last))


def frame_diffs(frames):
    """Pixels (alpha >= 128, or colour changed) that differ between frame i and frame i+1, plus the wrap pairs: how clean each join of the loop is."""
    def diff(a, b):
        pa, pb = a.load(), b.load()
        return sum(1 for y in range(a.height) for x in range(a.width) if (pa[x, y][3] >= 128) != (pb[x, y][3] >= 128) or (pa[x, y][3] >= 128 and pa[x, y][:3] != pb[x, y][:3]))
    steps = [diff(frames[i], frames[i + 1]) for i in range(len(frames) - 1)]
    return steps, diff(frames[-1], frames[0]), diff(frames[-1], frames[1]) if len(frames) > 2 else None


def body_widths(frames):
    """The widest the figure is, per frame (the wobble the quick SE walk had: the near sleeve changing length)."""
    out = []
    for f in frames:
        b = T.solid_bbox(f)
        out.append(b[2] - b[0] if b else 0)
    return out


def foot_spread(img):
    """How far apart the two boots stand in one frame (native px; 0 when they overlap into one): the dark pixels in the figure's lowest 38 % of rows, grouped by column, two groups = two boots.
    (Not walk_assemble.boot_step, which looks at the lowest five rows only: a runner's back foot is off the floor.)"""
    b = T.solid_bbox(img)
    if not b:
        return 0.0
    px = img.load()
    top = b[1] + int((b[3] - b[1]) * 0.62)
    cols = sorted({x for y in range(top, b[3]) for x in range(img.width) if px[x, y][3] >= 128 and sum(px[x, y][:3]) < 110})
    groups = []
    for x in cols:
        if groups and x - groups[-1][-1] <= 1:
            groups[-1].append(x)
        else:
            groups.append([x])
    if len(groups) < 2:
        return 0.0
    c = [(g[0] + g[-1]) / 2.0 for g in groups]
    return c[-1] - c[0]


# ---- the head: the agreed Joe's, pinned on every frame --------------------------------------------------------------------------------------------------
# Owner 2026-12-07, of the first run: "Legs and body movement are good, I don't like the hair becoming floofy when running. Makes the hair look a bit longer on Joe than I'd like (a good idea
# for the girls when we make those assets)". The service draws a runner's hair streaming back, wider and longer than the agreed Joe's. His WALK frames already carry the agreed head pixel for pixel;
# the run's do not, so the agreed head is laid over every frame, positioned by the eyes (two 2 x 2 black blocks that move with the head), after clearing whatever hair, skin or stray pixel the service
# drew above the chin. The body, the neck and everything from the chin's row down stay exactly as drawn. `--no-pin` shows the frames as the service drew them.
HEAD_BELOW = 5                  # the agreed head runs from its first row to 5 rows below the top row of its eyes (the chin's row); the hair is its top 5 rows above them
HEAD_ROLES = set('cmnrshkipl')  # the palette letters (tools/art/joe_clean.py) that are hair, skin or the eyes; the clothes are a b g e j o and the jeans d f q t
EYE_PIXELS = 8                  # the agreed head's eyes: two 2 x 2 blocks of pure black
MAX_STRAY = 8                   # pixels of NOT-head colours above the chin a frame may lose to the pin before it is called a fault (a hand, a collar) and the build stops


def _letters():
    T.palette()                 # (selects Joe's palette in joe_clean)
    import joe_clean as J
    return {tuple(v): k for k, v in J.PAL.items() if v}


def eye_anchor(img):
    """(x, y, n): the top-left corner and the pixel count of the eyes - the two biggest 4-connected blocks of pure black in the figure's top 14 rows, each at least 4 pixels (a stray black pixel
    touching an eye, which the service drew once, is part of it) - or None when there are not two such blocks."""
    b = T.solid_bbox(img)
    if not b:
        return None
    px = img.load()
    todo = {(x, y) for y in range(b[1], min(img.height, b[1] + 14)) for x in range(img.width) if px[x, y][3] >= 128 and px[x, y][:3] == (0, 0, 0)}
    blocks = []
    while todo:
        seed = todo.pop()
        block, stack = [seed], [seed]
        while stack:
            cx, cy = stack.pop()
            for n in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                if n in todo:
                    todo.discard(n)
                    block.append(n)
                    stack.append(n)
        blocks.append(block)
    blocks = sorted((bl for bl in blocks if len(bl) >= 4), key=len, reverse=True)[:2]
    if len(blocks) < 2:
        return None
    pts = blocks[0] + blocks[1]
    return (min(p[0] for p in pts), min(p[1] for p in pts), len(pts))


def agreed_head():
    """The agreed Joe's south-east still on the shared canvas: the source of the head, and where its eyes are."""
    ref = turn_canvas('south-east')
    eye = eye_anchor(ref)
    if eye is None or eye[2] != EYE_PIXELS:
        raise ValueError('the agreed still has %s eye pixels, expected %d' % (eye[2] if eye else 0, EYE_PIXELS))
    return ref, eye, T.solid_bbox(ref)[1]


def pin_head(img, shift=(0, 0)):
    """`img` with the agreed head laid on it, and what that did: {'dx', 'dy', 'cleared_head', 'cleared_other', 'changed'}. `shift` moves the head off its eyes (the self-test uses it to prove the check can fail)."""
    lets = _letters()
    ref, ref_eye, ref_top = agreed_head()
    ea = eye_anchor(img)
    if ea is None:
        raise ValueError('cannot find both eyes on this frame (two blocks of black, 4 pixels or more each): the head cannot be placed')
    dx, dy = ea[0] - ref_eye[0] + shift[0], ea[1] - ref_eye[1] + shift[1]
    out = img.copy()
    po, pr = out.load(), ref.load()
    top, chin = T.solid_bbox(img)[1], ea[1] + HEAD_BELOW
    cleared_head = cleared_other = 0
    for y in range(min(top, ref_top + dy), chin + 1):
        for x in range(out.width):
            if po[x, y][3] < 128:
                continue
            if lets.get(po[x, y][:3]) in HEAD_ROLES:
                cleared_head += 1
                po[x, y] = (0, 0, 0, 0)
            elif y < chin:                      # (on the chin's own row the collar beside the jaw is the BODY's and stays)
                cleared_other += 1
                po[x, y] = (0, 0, 0, 0)
    if cleared_other > MAX_STRAY:
        raise ValueError('the pin would delete %d non-head pixels above the chin (limit %d): a hand or a collar is up by the face, look at this frame' % (cleared_other, MAX_STRAY))
    for y in range(ref_top, ref_eye[1] + HEAD_BELOW + 1):
        for x in range(ref.width):
            if pr[x, y][3] >= 128:
                po[x + dx, y + dy] = pr[x, y]
    a, b = img.load(), out.load()
    changed = sum(1 for y in range(img.height) for x in range(img.width) if a[x, y] != b[x, y] and (a[x, y][3] >= 128 or b[x, y][3] >= 128))
    return out, {'dx': dx, 'dy': dy, 'cleared_head': cleared_head, 'cleared_other': cleared_other, 'changed': changed}


# ---- the face: an expression for the frames whose story needs one ----------------------------------------------------------------------------------------------
# Owner 2026-12-10, of the fall onto his backside: "The eyes when hitting the ground. Should close and have a pained open mouth." The agreed head is two 2 x 2 black eyes and NO mouth (the face is skin),
# pinned unchanged on every frame; so an expression is the agreed head with its eyes and mouth redrawn, in the palette's own colours and at the same places relative to the eyes on every frame it is asked for -
# never the service's own face (a head it draws shut-eyed would be a different Joe). Eyes SHUT: each 2 x 2 block keeps its lower row (a dash, the lid line) and its upper row is the face's light skin.
# A mouth is pure black (the eyes' own black), put on the skin below the eyes: (x from the eyes' left column, width, height). Everything else of the head is left exactly as the pin laid it.
FACE_EYE_X = (0, 4)             # the eyes' left columns from the eye anchor: two blocks, 2 wide each, 4 columns apart
FACE_LID = 'k'                  # an eye shut: the block's upper row becomes this skin (the agreed face's light skin), the lower row stays black
FACE_MOUTH_ROW = 3              # the mouth's top row, from the eyes' top row: the skin runs 3 rows below the eyes (the chin's row is the 5th)
FACE_SKIN = 'ki'                # the only colours a mouth may be put on (the face's two skins): a mouth over hair, the collar or an outline means the head is not where the eyes say
FACES = {
    'shut': {'eyes': 'shut', 'mouth': None},         # eyes shut, mouth as the agreed face has it (none): a wince
    'yell': {'eyes': 'shut', 'mouth': (2, 3, 2)},    # eyes shut, the mouth wide open: the cry at the impact
    'ow': {'eyes': 'shut', 'mouth': (3, 2, 2)},      # eyes shut, the mouth open less: the cry fading
}


def face(img, state):
    """`img` (a frame with the agreed head pinned on it) with the face drawn as FACES[state], and no other pixel changed. Raises ValueError when the head is not the agreed head where the eyes say it is (no
    two 2 x 2 eyes 4 columns apart, or a mouth that would land on anything but the face's skin): a face is never drawn on a head the pin did not lay."""
    spec = FACES[state]
    ea = eye_anchor(img)
    if ea is None or ea[2] != EYE_PIXELS:
        raise ValueError('face %r: no agreed head on this frame (its eyes are not two 2 x 2 blocks of pure black)' % state)
    ex, ey = ea[0], ea[1]
    T.palette()
    import joe_clean as J
    lets = _letters()
    out = img.copy()
    px = out.load()
    for bx in FACE_EYE_X:
        for dx in (0, 1):
            for dy in (0, 1):
                if px[ex + bx + dx, ey + dy][:3] != (0, 0, 0):
                    raise ValueError('face %r: the eyes are not where the agreed head has them (4 columns apart)' % state)
    if spec['eyes'] == 'shut':
        for bx in FACE_EYE_X:
            for dx in (0, 1):
                px[ex + bx + dx, ey] = tuple(J.PAL[FACE_LID]) + (255,)
    if spec['mouth']:
        mx, mw, mh = spec['mouth']
        for dy in range(mh):
            for dx in range(mw):
                x, y = ex + mx + dx, ey + FACE_MOUTH_ROW + dy
                if lets.get(px[x, y][:3]) not in tuple(FACE_SKIN) or px[x, y][3] < 128:
                    raise ValueError('face %r: the mouth would land on something that is not the face\'s skin (%d, %d): the head is not where the eyes say' % (state, x, y))
                px[x, y] = (0, 0, 0, 255)
    return out


def frames_from_response(resp, pin=True):
    """Everything a build needs from one saved job response, free: the raw frames, the palette-snapped ones, the head-pinned ones and the settled frames (the walk stays on the spot, the boots on one row)."""
    raw = [PL.from_b64(i) for i in image_list(resp)]
    pal = T.palette()
    snapped = [T.snap(f, pal) for f in raw]
    pinned, reports = [], []
    for f in snapped:
        if pin:
            g, rep = pin_head(f)
        else:
            g, rep = f, None
        pinned.append(g)
        reports.append(rep)
    return {'raw': raw, 'snapped': snapped, 'pinned': pinned, 'settled': W.settle(pinned), 'reports': reports}


def process(resp, out_dir, label, pin=True):
    got = frames_from_response(resp, pin=pin)
    raw, snapped, pinned, settled = got['raw'], got['snapped'], got['pinned'], got['settled']
    print('%d frames came back, sizes %s' % (len(raw), sorted({f.size for f in raw})))
    off = sum(1 for f, s in zip(raw, snapped) for y in range(f.height) for x in range(f.width)
              if f.getpixel((x, y))[3] >= 128 and f.getpixel((x, y))[:3] != s.getpixel((x, y))[:3])
    solid = sum(1 for f in raw for y in range(f.height) for x in range(f.width) if f.getpixel((x, y))[3] >= 128)
    print("pixels not already on Joe's palette: %d of %d (%.1f %%)" % (off, solid, 100.0 * off / max(1, solid)))
    if pin:
        print('the agreed head pinned on each frame (pixels changed per frame): %s   (hair/skin pixels cleared %s, other pixels cleared %s)' % (
            [r['changed'] for r in got['reports']], [r['cleared_head'] for r in got['reports']], [r['cleared_other'] for r in got['reports']]))
    for i, (r, s) in enumerate(zip(raw, settled)):
        r.save(os.path.join(out_dir, 'raw_%02d.png' % i))
        s.save(os.path.join(out_dir, 'frame_%02d.png' % i))
    tidied, _ = T.tidy(settled)
    T.make_sheet(tidied, [str(i) for i in range(len(tidied))], 6, '%s, settled on the spot, palette-snapped%s; x6' % (label, ', agreed head pinned' if pin else '')).save(os.path.join(out_dir, 'sheet.png'))
    if pin:                                              # before (as the service drew it) over after (pinned), so any change can be vetoed
        before, _ = T.tidy(W.settle(snapped))
        sh_a = T.make_sheet(before, [str(i) for i in range(len(before))], 4, 'AS DRAWN by the service; x4')
        sh_b = T.make_sheet(tidied, [str(i) for i in range(len(tidied))], 4, 'THE AGREED HEAD PINNED; x4')
        both = Image.new('RGBA', (max(sh_a.width, sh_b.width), sh_a.height + sh_b.height), (122, 122, 122, 255))
        both.alpha_composite(sh_a, (0, 0))
        both.alpha_composite(sh_b, (0, sh_a.height))
        both.save(os.path.join(out_dir, 'sheet_pin_before_after.png'))
    W.write_gif(settled, os.path.join(out_dir, 'loop.gif'))
    steps, wrap0, _ = frame_diffs(settled)
    print('changed pixels frame to frame:', steps)
    print('loop join (last -> first): %s px (ordinary neighbours: %d-%d)' % (wrap0, min(steps), max(steps)))
    spreads = [foot_spread(f) for f in settled]
    print('figure widths per frame:', body_widths(settled), '  heights:', [T.solid_bbox(f)[3] - T.solid_bbox(f)[1] for f in settled if T.solid_bbox(f)])
    print('the two boots stand apart (px native) per frame: %s   widest %.1f' % (spreads, max(spreads)))
    return len(raw)


def selftest():
    """The pin is checked against the two paid responses, and the checks are shown to be able to FAIL (mutation): exit 1 on any problem."""
    here = os.path.join(REPO, 'docs', 'art_reference', 'joe_gait_pixellab')
    bad = []

    def check(cond, label):
        print('  %s  %s' % ('PASS' if cond else 'FAIL', label))
        if not cond:
            bad.append(label)
    ref, ref_eye, ref_top = agreed_head()
    for name in ('walk_s1', 'run_s1'):
        resp = json.load(open(os.path.join(here, name, 'response.json'), encoding='utf-8'))
        got = frames_from_response(resp, pin=True)
        n = len(got['snapped'])
        changed = [r['changed'] for r in got['reports']]
        if name == 'walk_s1':
            check(all(c == 0 for c in changed), 'walk: the service already drew the agreed head, so the pin changes nothing (changed per frame %s)' % changed)
            moved = [pin_head(f, shift=(1, 0))[1]['changed'] for f in got['snapped']]
            check(all(c > 0 for c in moved), 'walk: the same check FAILS when the head is laid one pixel off its eyes (changed %s)' % moved)
        else:
            check(any(c > 0 for c in changed), 'run: the pin changes the hair the service drew (changed per frame %s)' % changed)
        # in every pinned frame the agreed head is there pixel for pixel, and the rows above the chin hold nothing but it
        ok_head = True
        ok_clean = True
        for f in got['pinned']:
            ea = eye_anchor(f)
            dx, dy = ea[0] - ref_eye[0], ea[1] - ref_eye[1]
            pr, pf = ref.load(), f.load()
            for y in range(ref_top, ref_eye[1] + HEAD_BELOW + 1):
                for x in range(ref.width):
                    if pr[x, y][3] >= 128 and pf[x + dx, y + dy] != pr[x, y]:
                        ok_head = False
            mine = {(x + dx, y + dy) for y in range(ref_top, ref_eye[1] + HEAD_BELOW + 1) for x in range(ref.width) if pr[x, y][3] >= 128}
            top, chin = T.solid_bbox(f)[1], ea[1] + HEAD_BELOW
            for y in range(top, chin):
                for x in range(f.width):
                    if pf[x, y][3] >= 128 and (x, y) not in mine:
                        ok_clean = False
        check(ok_head, '%s: every pinned frame carries the agreed head pixel for pixel (%d frames)' % (name, n))
        check(ok_clean, '%s: nothing but the agreed head is above the chin' % name)
        raw_hair = sum(1 for f in got['snapped'] for y in range(f.height) for x in range(f.width) if f.getpixel((x, y))[3] >= 128)
        check(raw_hair > 0, '%s: the frames are not empty' % name)
    print('JOE GAIT PIN: %s' % ('FAILED (%d)' % len(bad) if bad else 'all checks passed'))
    return 1 if bad else 0


def do_animate(args):
    os.makedirs(args.out, exist_ok=True)
    if args.from_response:
        process(json.load(open(args.from_response, encoding='utf-8')), args.out, args.action or 'gait', pin=not args.no_pin)
        print('DONE (from the saved response; nothing spent)')
        return 0
    if not args.character and args.character_file:
        args.character = json.load(open(args.character_file, encoding='utf-8'))['character_id']
    if not args.character:
        raise SystemExit('--character (or --character-file) is required unless --from-response')
    action = ACTIONS[args.action]
    # a template action animates the character's stored rotation and writes its own prompts: the service REFUSES `subject_description` / `initial_pose` / `action_description` with it (422, measured)
    body = {'character_id': args.character, 'template_action': action, 'mode': args.mode, 'directions': [args.direction], 'seed': args.seed,
            'keep_first_frame': not args.drop_first}
    if args.palette:
        pal = T.palette()
        body['target_palette'] = {'colors': ['#%02x%02x%02x' % tuple(c[:3]) for c in pal]}
    print('REQUEST POST /animate-character ::', json.dumps(summary(body)))
    if not args.go:
        print('DRY RUN: nothing sent, nothing spent. Add --go.')
        return 0
    before = PL.balance()
    print('balance before:', PL.describe_balance(before))
    resp = PL.request('POST', '/animate-character', body)
    save_json(os.path.join(args.out, 'request_response.json'), resp)                    # saved BEFORE anything else
    jobs = resp.get('background_job_ids') or []
    print('jobs', jobs, 'directions', resp.get('directions'), 'group', resp.get('animation_group_id'), 'note', resp.get('note'))
    if not jobs:
        raise PL.PixelLabError('animate-character answered without a job: %s' % json.dumps(resp)[:400])
    t0 = time.time()
    done = PL.wait(jobs[0], every=5.0, timeout=1500.0, log=print)
    print('completed in %d s; usage:' % int(time.time() - t0), done.get('usage'))
    save_json(os.path.join(args.out, 'response.json'), done)                            # saved BEFORE any processing
    after = PL.balance()
    print('balance after: ', PL.describe_balance(after))
    print('SPENT: %.2f generations' % (PL.generations_left(before) - PL.generations_left(after)))
    save_json(os.path.join(args.out, 'run.json'), {'endpoint': '/animate-character', 'job': jobs[0], 'params': summary(body), 'usage': done.get('usage'),
                                                   'animation_group_id': resp.get('animation_group_id'),
                                                   'generations_before': PL.generations_left(before), 'generations_after': PL.generations_left(after)})
    process(done, args.out, args.action, pin=not args.no_pin)
    print('DONE')
    return 0


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    sub = ap.add_subparsers(dest='cmd', required=True)
    a = sub.add_parser('import', help='store the approved turn as a Pixel Lab character (0.25 generations)')
    a.add_argument('--out', required=True)
    a.add_argument('--seed', type=int, default=1)
    a.add_argument('--go', action='store_true')
    b = sub.add_parser('animate', help='one template action for one direction of a stored character (about 1 generation)')
    b.add_argument('--out', required=True)
    b.add_argument('--character')
    b.add_argument('--character-file', help='the character.json an import wrote')
    b.add_argument('--action', default='walking', choices=sorted(ACTIONS))
    b.add_argument('--direction', default='south-east', choices=T.DIRS)
    b.add_argument('--mode', default='pixminimax', choices=['pixminimax', 'v3'])
    b.add_argument('--seed', type=int, default=1)
    b.add_argument('--drop-first', action='store_true', help='store exactly the generated frames (the reference start frame is stripped); the default keeps it as frame 0, like the quick walks')
    b.add_argument('--palette', action='store_true', help="hand the service Joe's 20 colours as target_palette")
    b.add_argument('--go', action='store_true')
    b.add_argument('--from-response')
    b.add_argument('--no-pin', action='store_true', help='show the frames as the service drew them (by default the agreed head is pinned on every frame)')
    sub.add_parser('selftest', help='check the head pin against the two saved responses (free)')
    args = ap.parse_args(argv)
    if args.cmd == 'selftest':
        return selftest()
    return do_import(args) if args.cmd == 'import' else do_animate(args)


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except PL.PixelLabError as err:
        print('ERROR:', err)
        sys.exit(1)

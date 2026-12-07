#!/usr/bin/env python3
"""JOE'S OTHER ANIMATIONS AS GAME SPRITES (owner 2026-12-07: moving up N / NE, searching, hurt, dying "hunched over, holding their body", death, dead on the floor, crouching down, crouch searching,
crouching to open the pack - "let's see what we can do with our tokens before it's no longer free"; then of the first clips: "too light and bright and not quite what Joe looks like ... they look like fake
versions. Need to stick to the original more", and of a crouch sheet: "problems with the head and face. They look squished, and the hair isn't great").

Builds, from the PAID responses already saved under docs/art_reference/joe_anims_pixellab/ (this script never calls the service and spends nothing), the strips the game plays:

    assets/players/joe_v2/clip_<name>.png   one strip per animation (108 x 108 cells, the same cell, scale and hip column as the walks: tools/pixellab/walk_assemble.py)
    assets/players/joe_v2/clips.json        the numbers: frames, pace, loop or one-shot, how the overlay drives it, the pose key the game asks for
    assets/players/joe_v2/clips_preview.png every strip on grey, to look at

    python3 tools/pixellab/anim_assemble.py            # write them
    python3 tools/pixellab/anim_assemble.py --check    # exit 1 if what is on disk is not what the saved responses build, or a clip fails the ON-MODEL gate, or the gate's own self-test fails

THE ON-MODEL GATE (the owner's "stick to the original", measured): Pixel Lab's skeleton-TEMPLATE clips (`mode: template`: falling-back-death, taking-punch, crouched-walking) re-render the character and came
back 23-37 % of their pixels OFF Joe's palette and 6-16 grey levels brighter than the agreed Joe (mean luminance 109-121 against 103.6) - the "too light and bright ... fake versions". Every PixMiniMax clip
(`mode: pixminimax`, which keeps the stored character) comes back on his palette to the pixel and within 4 of his brightness. `onmodel()` measures a response's RAW frames (before any palette snap) and a build
REFUSES a clip with more than OFF_MAX of its pixels off the palette or a mean luminance further than LUM_MAX from the agreed still's. `selftest()` proves the gate can fail: the retired template death must be refused.

THE HEAD: where the service kept Joe's head (the eyes are two blocks of black the agreed head's eyes can be matched to) the agreed head is laid over it exactly as the run's is (tools/pixellab/joe_gait.py
`pin_head`), which also removes the service's hair noise; a frame whose eyes cannot be matched (or whose pin would delete a shoulder: a head bent between them) keeps the service's own, and the report counts them.
Back views (moving up) have no face to pin and keep what the service drew."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(REPO, 'tools', 'art'))
import pixellab_client as PL  # noqa: E402
import joe_turnaround as T  # noqa: E402
import walk_test as W  # noqa: E402
import joe_gait as G  # noqa: E402
import walk_assemble as WA  # noqa: E402
from PIL import Image  # noqa: E402

SRC = os.path.join(REPO, 'docs', 'art_reference', 'joe_anims_pixellab')
OUT = os.path.join(REPO, 'assets', 'players', 'joe_v2')
CELL, SCALE, HIP_COL = WA.CELL, WA.SCALE, WA.HIP_COL
AGREED = os.path.join(REPO, 'assets', 'players', 'joe_v2', 'native_right.png')
OFF_MAX = 0.02                  # the share of a clip's pixels that may be off Joe's palette (every PixMiniMax clip measured 0.00; the template clips 0.23-0.37)
LUM_MAX = 12.0                  # how far a clip's mean luminance may be from the agreed Joe's (PixMiniMax clips: within 4; the template clips: 6-16 brighter, the death 18)

# name = the animation key the overlay plays (a template animation's own name, or a POSE the player script asks for); src = the saved response folder; frames = which of its frames, in order;
# loop / fps; drive "own" = the overlay's own clock (a gait: rate by ground speed when `gait`), "main" = scrubbed by how far the template's animation of that name has got (the pack's kneel, the death);
# pin = lay the agreed head; anchor "settle" = the figure stays on the spot (a walk), "raw" = the service's own placement under ONE offset (a figure that crouches, kneels or falls moves inside its frames).
CLIPS = {
    'walk_up':      {'src': 'walk_n', 'frames': list(range(8)), 'loop': True, 'fps': 12.0, 'drive': 'own', 'pin': False, 'anchor': 'settle',
                     'what': 'moving UP, straight (away from the camera): toward a door, a balcony, a set-back piece'},
    'walk_up_diag': {'src': 'walk_ne', 'frames': list(range(8)), 'loop': True, 'fps': 12.0, 'drive': 'own', 'pin': False, 'anchor': 'settle',
                     'what': 'moving UP and to the right (the engine flips it for the left): the diagonal step toward a door, a flight of stairs'},
    'grab':         {'src': 'search', 'frames': list(range(1, 9)), 'loop': True, 'fps': 10.0, 'drive': 'own', 'pin': True, 'anchor': 'settle',
                     'what': 'searching a shelf or a drawer, standing: the hand reaches in and out'},
    'dying_idle':   {'src': 'dying_idle', 'frames': list(range(1, 9)), 'loop': True, 'fps': 6.0, 'drive': 'own', 'pin': True, 'anchor': 'settle',
                     'what': 'dying, standing still: hunched, a hand pressed to the stomach, swaying'},
    'dying_walk':   {'src': 'dying_walk', 'frames': list(range(1, 9)), 'loop': True, 'fps': 8.0, 'drive': 'own', 'pin': True, 'anchor': 'settle', 'gait': True,
                     'what': 'dying, moving: hunched, holding the body, staggering with small steps'},
    'crouch_down':  {'src': 'crouch_down', 'frames': list(range(9)), 'loop': False, 'fps': 16.0, 'drive': 'own', 'pin': True, 'anchor': 'raw',
                     'what': 'crouching down from standing (a one-shot; the owner picked this sheet)'},
    'crouch_idle':  {'src': 'crouch_down', 'frames': [8], 'loop': True, 'fps': 1.0, 'drive': 'own', 'pin': True, 'anchor': 'raw',
                     'what': 'crouched and still: the last frame of crouching down, held'},
    'crouch_grab':  {'src': 'crouch_search2', 'frames': list(range(2, 9)), 'loop': True, 'fps': 6.0, 'drive': 'own', 'pin': True, 'anchor': 'raw',
                     'what': 'searching crouched: low, the head up, a hand reaching to the shelf or the floor'},
    'pack_kneel':   {'src': 'pack_kneel', 'frames': list(range(9)), 'loop': False, 'fps': 12.0, 'drive': 'scrub', 'pin': True, 'anchor': 'raw',
                     'what': 'kneeling to open the pack: scrubbed by how far into the kneel the player is'},
    'pack_open':    {'src': 'pack_open2', 'frames': list(range(1, 9)), 'loop': True, 'fps': 6.0, 'drive': 'own', 'pin': True, 'anchor': 'raw',
                     'what': 'kneeling at the open pack: the hands busy'},
    'crouch_walk':  {'src': 'crouch_walk2', 'frames': list(range(3, 9)), 'loop': True, 'fps': 8.0, 'drive': 'own', 'pin': True, 'anchor': 'settle', 'gait': True,
                     'what': 'creeping along in a crouch: a hunched, bent-kneed step (frames 3-8 of the clip close the loop as cleanly as its own neighbours do)'},
    'hurt':         {'src': 'hurt2', 'frames': [1, 2, 4, 5, 6, 7, 8], 'loop': True, 'fps': 12.0, 'drive': 'main', 'pin': True, 'anchor': 'raw',
                     'what': 'hurt: the torso jerks back and to the side and settles (frame 3 of the clip, a streak of hair across the screen, is left out)'},
    # The first Pixel Lab death ('death': falls over BACKWARDS, arms flung out) was rejected by the owner 2026-12-07: "I like how the temp asset dies, where it falls to its knees then keels over and falls
    # forward on the floor. It's simple, not dramatic, and brutal." The second (`death_f`, the EAST / profile view) was that fall, but the owner asked for it to start in the SOUTH-EAST rotation instead:
    # "it would be better if it starts with Joe/player still in the SW/SE rotation rather than E/W. Visually it would look better and match the idle." This is that (`death_f_se`, the same wording, the
    # south-east view): frame 0 is Joe standing in the idle's own three-quarter pose, so the fall begins exactly where the idle stood; then the knees buckle, a drop onto the knees, a topple forward and a
    # body flat on its face, head to the right. The template's own death (10 frames at 7 fps) keeps the timing - this strip is scrubbed by how far the template's has got, which the script's DEATH_BEAT agrees with.
    'death':        {'src': 'death_f_se', 'frames': list(range(0, 9)), 'loop': False, 'fps': 7.0, 'drive': 'main', 'pin': False, 'anchor': 'raw', 'ground': 'frame',
                     'what': 'death, the template\'s way, from the idle\'s own south-east pose: the knees buckle, a drop onto the knees, a topple forward and a body flat on its face, head to the right; the last frame is the body on the floor'},
}
GREY = (122, 122, 122, 255)


def load_response(src):
    path = os.path.join(SRC, src, 'response.json')
    if not os.path.exists(path):
        return None
    return json.load(open(path, encoding='utf-8'))


def raw_frames(resp):
    return [PL.from_b64(i) for i in G.image_list(resp)]


def _lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def agreed_luminance():
    img = Image.open(AGREED).convert('RGBA')
    px = img.load()
    vals = [_lum(px[x, y]) for y in range(img.height) for x in range(img.width) if px[x, y][3] >= 128]
    return sum(vals) / len(vals)


def onmodel(frames):
    """(off-palette share, mean luminance, agreed luminance) of RAW frames: how far the service's own drawing is from the agreed Joe, before any palette snap can hide it."""
    letters = G._letters()
    n = off = 0
    tot = 0.0
    for f in frames:
        px = f.load()
        for y in range(f.height):
            for x in range(f.width):
                p = px[x, y]
                if p[3] >= 128:
                    n += 1
                    tot += _lum(p)
                    if p[:3] not in letters:
                        off += 1
    return off / max(1, n), tot / max(1, n), agreed_luminance()


def onmodel_problem(frames, label):
    """'' when the frames are on-model, else the sentence saying why not."""
    off, lum, ref = onmodel(frames)
    if off > OFF_MAX:
        return '%s: %.0f %% of its pixels are off Joe\'s palette (limit %.0f %%): the service re-drew the character (template mode?)' % (label, off * 100, OFF_MAX * 100)
    if abs(lum - ref) > LUM_MAX:
        return '%s: mean luminance %.1f against the agreed Joe\'s %.1f (limit %.0f): too light / too dark to be Joe' % (label, lum, ref, LUM_MAX)
    return ''


def prepare(spec, resp):
    """The clip's frames, in order: palette-snapped, the agreed head pinned where it fits. Returns (frames, pinned count, unpinned frame numbers)."""
    pal = T.palette()
    raw = raw_frames(resp)
    out, pinned, kept = [], 0, []
    for i in spec['frames']:
        f = T.snap(raw[i], pal)
        if spec['pin']:
            try:
                f, _rep = G.pin_head(f)
                pinned += 1
            except ValueError:
                kept.append(i)                    # the eyes cannot be matched, or a head bent between the shoulders: this frame keeps the service's own head
        out.append(f)
    return out, pinned, kept


def snapped_ref(resp):
    """The source's own frame 0 (the figure standing at rest), palette-snapped: where a crouch, a kneel or a fall is anchored."""
    return T.snap(raw_frames(resp)[0], T.palette())


def cells_raw(frames, ref, ground='clip'):
    """The service's own placement under ONE offset for the whole clip: the hip column from `ref` (the source's own frame 0, the figure STANDING, so a crouch, a kneel or a fall lands where the idle stood),
    the lowest row of the whole clip on the cell's bottom row. A figure that crouches, kneels or falls moves INSIDE its frames, so nothing is re-centred per frame.
    `ground` 'frame' puts EACH frame's own lowest row on the bottom row instead: for a clip in which some part of the body is on the floor in every frame (a fall to the knees and onto the face), where the
    service draws a lying body a few pixels lower than the standing boots and one offset for the whole clip would hold the kneeling frames in the air."""
    hip = W.upper_centre(ref) + 0.5
    ox = int(round(HIP_COL - hip * SCALE))
    bigs = [f.resize((int(round(f.width * SCALE)),) * 2, Image.NEAREST) for f in [ref] + list(frames)]
    low = max(WA.solid_rows(b)[1] for b in bigs)
    oy = (CELL - 1) - low
    out = []
    for i, big in enumerate(bigs[1:]):
        cell = Image.new('RGBA', (CELL, CELL), (0, 0, 0, 0))
        cell.paste(big, (ox, (CELL - 1) - WA.solid_rows(big)[1] if ground == 'frame' else oy), big.getchannel('A'))
        before = sum(1 for v in big.getchannel('A').tobytes() if v >= 128)
        after = sum(1 for v in cell.getchannel('A').tobytes() if v >= 128)
        assert before == after, 'frame %d: the figure is cut by the cell (%d of %d pixels kept)' % (i, after, before)
        out.append(cell)
    return out, ox, oy


def build():
    """Everything this script writes: {file name: PIL image or JSON-able dict}, and the report lines."""
    files, meta, report, strips = {}, {}, [], []
    for name, spec in CLIPS.items():
        resp = load_response(spec['src'])
        if resp is None:
            report.append('%-13s SKIPPED: no saved response for %s' % (name, spec['src']))
            continue
        problem = onmodel_problem(raw_frames(resp), spec['src'])
        if problem:
            raise SystemExit('REFUSED (the on-model gate): ' + problem)
        frames, pinned, kept = prepare(spec, resp)
        if spec['anchor'] == 'settle':
            frames = W.settle(frames)
            cells, ox, oy = WA.cell_frames(frames)
        else:
            cells, ox, oy = cells_raw(frames, snapped_ref(resp), spec.get('ground', 'clip'))
        fname = 'clip_%s.png' % name
        files[fname] = WA.strip(cells)
        strips.append(files[fname])
        entry = {'file': fname, 'what': spec['what'], 'source': spec['src'], 'source_frames': spec['frames'], 'job': resp.get('id'), 'frames': len(frames), 'fps': spec['fps'],
                 'loop': spec['loop'], 'drive': spec['drive'], 'pinned': pinned, 'offset': [ox, oy]}
        if spec.get('gait'):
            step = max(G.foot_spread(f) for f in frames)
            entry['step_native'] = step
            entry['design_speed'] = round(WA.STEPS_PER_LOOP * step * SCALE * spec['fps'] / len(frames), 1)
        meta[name] = entry
        report.append('%-13s %d frames at %4.1f fps %-7s %-4s head pinned on %d of %d frames%s' % (
            name, len(frames), spec['fps'], 'loop' if spec['loop'] else 'once', spec['drive'], pinned, len(frames) if spec['pin'] else 0,
            ('  (kept the service\'s own head on frames %s)' % kept) if kept else ''))
    prev = Image.new('RGBA', (max(s.width for s in strips), CELL * len(strips)), GREY)
    for r, s in enumerate(strips):
        prev.alpha_composite(s, (0, r * CELL))
    files['clips_preview.png'] = prev
    files['clips.json'] = {'cell': [CELL, CELL], 'scale': SCALE, 'hip_column': HIP_COL, 'facing': 'right', 'clips': meta,
                           'note': 'name = the animation the overlay plays: a template animation\'s own name (grab, crouch_idle, pack_kneel, pack_open, hurt, death ...) or a POSE the player script asks for '
                                   '(walk_up, walk_up_diag, dying_idle, dying_walk, crouch_down, crouch_grab). drive "main" = scrubbed by the template animation of the same name; "own" = its own clock '
                                   '(a gait, `design_speed`, is played at |velocity| / that). All frames face RIGHT; the engine flips them for left.'}
    return files, report


def selftest():
    """The gate must be able to FAIL: the retired template death is refused, a PixMiniMax clip passes. Exit code 0 = fine."""
    bad = []

    def check(cond, label):
        print('  %s  %s' % ('PASS' if cond else 'FAIL', label))
        if not cond:
            bad.append(label)

    template = load_response('death_t')
    good = load_response('search')
    if template is None or good is None:
        print('  FAIL  the saved responses the self-test needs are missing (death_t, search)')
        return 1
    check(onmodel_problem(raw_frames(template), 'death_t') != '', 'the template-mode death is REFUSED (the gate can fail)')
    check(onmodel_problem(raw_frames(good), 'search') == '', 'a PixMiniMax clip (search) passes')
    t_off, t_lum, ref = onmodel(raw_frames(template))
    g_off, g_lum, _ = onmodel(raw_frames(good))
    check(t_off > OFF_MAX and abs(t_lum - ref) > LUM_MAX, 'the template death fails BOTH measures (%.0f %% off the palette, luminance %.1f against %.1f)' % (t_off * 100, t_lum, ref))
    check(g_off <= OFF_MAX and abs(g_lum - ref) <= LUM_MAX, 'the PixMiniMax clip passes both (%.0f %% off, luminance %.1f)' % (g_off * 100, g_lum))
    for name, spec in CLIPS.items():
        if spec['src'].endswith('_t'):
            check(False, '%s is built from a template-mode clip (%s)' % (name, spec['src']))
    return 1 if bad else 0


def main(argv):
    check = '--check' in argv
    files, report = build()
    stale = []
    for name, obj in files.items():
        path = os.path.join(OUT, name)
        if isinstance(obj, dict):
            ok = os.path.exists(path) and json.load(open(path, encoding='utf-8')) == json.loads(json.dumps(obj))
            if not check:
                with open(path, 'w', encoding='utf-8') as fh:
                    json.dump(obj, fh, indent=1)
        else:
            ok = WA.same_image(path, obj)
            if not check:
                obj.save(path)
        if not ok:
            stale.append(name)
    # a clip taken out of the table must not leave its strip (or its Godot .import) behind: the overlay loads whatever clips.json names, but a stray file is still an asset nobody can account for
    def built(f):
        return (f[:-len('.import')] if f.endswith('.import') else f) in files
    orphans = sorted(f for f in (os.listdir(OUT) if os.path.isdir(OUT) else []) if f.startswith('clip_') and f.endswith(('.png', '.png.import')) and not built(f))
    for f in orphans:
        if not check:
            os.remove(os.path.join(OUT, f))
            print('removed the orphan %s (no clip of the table builds it)' % f)
    for line in report:
        print(line)
    if check:
        if orphans:
            print('JOE CLIPS: orphan files nothing builds (%s) - run: python3 tools/pixellab/anim_assemble.py' % ', '.join(orphans))
            return 1
        if selftest() != 0:
            return 1
        if stale:
            print('JOE CLIPS: stale (%s) - run: python3 tools/pixellab/anim_assemble.py' % ', '.join(stale))
            return 1
        print('JOE CLIPS: assets/players/joe_v2/clip_* are what the saved Pixel Lab responses build, and every clip passes the on-model gate (%d files)' % len(files))
        return 0
    print('wrote %d files to %s' % (len(files), OUT))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

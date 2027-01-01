#!/usr/bin/env python3
"""JOE'S PIXEL LAB WALKS AND RUN AS GAME SPRITES (owner 2026-12-07: "could you provide the two walking gifs inside the game scene ... Frankly I don't mind having both as available
sprites, better to have and not need than need and not have"; then "a complete walking animation using SE rotation, and a run animation, again with SE ... Then we wire those into the game").

Builds, from the PAID responses already saved under docs/art_reference/ (this script never calls the service and spends nothing), the strips the game can play:

    assets/players/joe_v2/walk_se.png    the quick-look 3/4 walk (facing right; the engine flips it for left)            <- joe_walk_pixellab/se
    assets/players/joe_v2/walk_e.png     the quick-look side-profile walk (facing right)                                  <- joe_walk_pixellab/e
    assets/players/joe_v2/walk_se2.png   THE SE WALK: Pixel Lab's own walking template on the stored character, 8 frames   <- joe_gait_pixellab/walk_s1
    assets/players/joe_v2/run_se.png     THE SE RUN: the running template on the stored character, 8 frames, the agreed head pinned (tools/pixellab/joe_gait.py)   <- joe_gait_pixellab/run_s1
    assets/players/joe_v2/walk.json      the numbers: cell, scale, hip column, and for each strip its frames, pace and the ground speed its drawn feet are right for
    assets/players/joe_v2/walk_preview.png   every strip on grey, to look at

    python3 tools/pixellab/walk_assemble.py            # write them
    python3 tools/pixellab/walk_assemble.py --check    # exit 1 if what is on disk is not what the saved responses build (the gate runs this), or if the head pin's own self-test fails

The two quick-look strips are NINE frames, the loop the owner watched in the GIFs: frame 0 is the standing sprite that was fed in, 1-8 the generated walk (the standing frame closes the loop best:
tools/pixellab/walk_gifs.py). The stored-character strips are EIGHT frames, the service's own looping template (no standing frame). Every frame is the settled, palette-snapped one `walk_test.py`
makes (re-centred on the first frame's upper body, feet on one row), then drawn the way every Joe frame is (tools/art/joe_sheet.py `to_cell`): x1.75 nearest-neighbour in a 108 x 108 cell, the
body's centre on the hip column (54, so flip_h turns him about himself) and the lowest row of the boots on the cell's bottom row. Nothing is redrawn or recoloured here, only placed.
The one edit is the RUN's head (tools/pixellab/joe_gait.py `pin_head`): the agreed Joe's head is laid over the service's, because it draws a runner's hair streaming back (owner: "I don't like the
hair becoming floofy when running"). His walk frames already carry that head pixel for pixel, so the same pin changes nothing there.

THE FEET: a walk is right for one ground speed. The step is the widest the two boots stand apart over the loop (measured off the frames, below); a loop is two steps, so at a pace of `fps` frames
a second the feet are right for `2 x step x fps / frames`. scripts/hand_drawn_overlay.gd plays each strip at |velocity| / that, within the same 0.3-1.8 limits every other gait has
(scripts/player.gd `_sync_gait_cadence`). The two quick-look strides are SHORT against the game's 150 px/s walk, so their legs run fast and the feet still skate; the stored-character walk has
roughly twice the stride (docs/PIXELLAB.md "Joe's walk and run in the game")."""
import io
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
import joe_tidy as JT  # noqa: E402
import joe_look as JL  # noqa: E402
from PIL import Image  # noqa: E402

SRC = os.path.join(REPO, 'docs', 'art_reference', 'joe_walk_pixellab')
GAIT = os.path.join(REPO, 'docs', 'art_reference', 'joe_gait_pixellab')
OUT = os.path.join(REPO, 'assets', 'players', 'joe_v2')
CELL, SCALE, HIP_COL = 108, 1.75, 54            # tools/art/joe_sheet.py's own: every Joe frame is drawn at this scale in this cell with the body's centre on this column
MS = 110                                        # one frame of the quick-look walks, as the GIFs showed it
FRAMES = 9                                      # the quick-look strips: 0 = the standing sprite that was fed in, 1-8 = the walk
STEPS_PER_LOOP = 2
GREY = (122, 122, 122, 255)
# key -> the strip: its file, what it is, where its frames come from (kind 'quick' = joe_walk_pixellab/<dir>, 'gait' = joe_gait_pixellab/<dir>, both a saved paid response) and its pace in frames a second
WALKS = {
    'se': {'file': 'walk_se.png', 'what': 'the 3/4 view (south-east): the Joe the game plays standing, flipped for left', 'kind': 'quick', 'dir': 'se', 'fps': 1000.0 / MS},
    'e': {'file': 'walk_e.png', 'what': 'the side profile (east): the clearer stride, less of the face and chest', 'kind': 'quick', 'dir': 'e', 'fps': 1000.0 / MS},
    'se2': {'file': 'walk_se2.png', 'what': 'the 3/4 view (south-east) walking template on the stored character: eight frames, the service\'s own loop, about twice the stride of the quick-look walks',
            'kind': 'gait', 'dir': 'walk_s1', 'fps': 12.0},
}
RUNS = {
    'se': {'file': 'run_se.png', 'what': 'the 3/4 view (south-east) running template on the stored character: eight frames, the agreed head pinned on every frame', 'kind': 'gait', 'dir': 'run_s1', 'fps': 14.0},
}


def settled_frames(view):
    """The nine settled, palette-snapped 64 x 64 frames of one saved response (walk_test.process, without the files it also writes)."""
    resp = json.load(open(os.path.join(SRC, view, 'response.json'), encoding='utf-8'))
    raw = [PL.from_b64(i) for i in resp['last_response']['images']]
    assert len(raw) == FRAMES, '%s: %d frames came back, expected %d' % (view, len(raw), FRAMES)
    pal = T.palette()
    return W.settle([T.snap(f, pal) for f in raw]), resp


def solid_rows(img):
    box = T.solid_bbox(img)
    return box[1], box[3] - 1


def cell_frames(frames):
    """The frames in the game's cell. One offset for the whole walk (the settled frames share an anchor), so nothing wobbles."""
    hip = W.upper_centre(frames[0]) + 0.5               # the body's middle, as a pixel EDGE (the cell's hip column is the line between pixels 53 and 54)
    big0 = frames[0].resize((int(round(frames[0].width * SCALE)),) * 2, Image.NEAREST)
    ox = int(round(HIP_COL - hip * SCALE))
    oy = (CELL - 1) - solid_rows(big0)[1]               # the lowest row of the boots is the cell's bottom row
    out = []
    for i, f in enumerate(frames):
        big = f.resize((int(round(f.width * SCALE)),) * 2, Image.NEAREST)
        assert solid_rows(big)[1] == solid_rows(big0)[1], 'frame %d: the feet are not on frame 0\'s row' % i
        cell = Image.new('RGBA', (CELL, CELL), (0, 0, 0, 0))
        cell.paste(big, (ox, oy), big.getchannel('A'))
        before = sum(1 for v in big.getchannel('A').tobytes() if v >= 128)
        after = sum(1 for v in cell.getchannel('A').tobytes() if v >= 128)
        assert before == after, 'frame %d: the figure is cut by the cell (%d of %d pixels kept)' % (i, after, before)
        out.append(cell)
    return out, ox, oy


def boot_step(frames):
    """The widest the two boots stand apart over the loop, in native pixels: the dark pixels of the lowest five rows, grouped by column; two groups = two boots."""
    best = 0.0
    for f in frames:
        px = f.load()
        bot = solid_rows(f)[1]
        cols = sorted({x for y in range(bot - 4, bot + 1) for x in range(f.width) if px[x, y][3] >= 128 and sum(px[x, y][:3]) < 90})
        groups = []
        for x in cols:
            if groups and x - groups[-1][-1] <= 1:
                groups[-1].append(x)
            else:
                groups.append([x])
        if len(groups) >= 2:
            c = [(g[0] + g[-1]) / 2.0 for g in groups]
            best = max(best, c[-1] - c[0])
    return best


def strip(cells):
    s = Image.new('RGBA', (CELL * len(cells), CELL), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        s.alpha_composite(c, (i * CELL, 0))
    return s


def frames_of(spec):
    """(settled frames, the saved job response) of one strip: the quick-look strips as they were always built, the stored-character ones through joe_gait (palette snap, the agreed head pinned, settled)."""
    if spec['kind'] == 'quick':
        return settled_frames(spec['dir'])
    resp = json.load(open(os.path.join(GAIT, spec['dir'], 'response.json'), encoding='utf-8'))
    return G.frames_from_response(resp, pin=True)['settled'], resp


def build():
    """Everything this script writes: {file name: PIL image or JSON-able dict}."""
    files, meta, rows = {}, {'walks': {}, 'runs': {}}, []
    for group, table in (('walks', WALKS), ('runs', RUNS)):
        for key, spec in table.items():
            frames, resp = frames_of(spec)
            cells, ox, oy = cell_frames(frames)
            name, fps, n = spec['file'], float(spec['fps']), len(frames)
            files[name] = strip(cells)
            rows.append(files[name])
            quick = spec['kind'] == 'quick'
            step = boot_step(frames) if quick else max(G.foot_spread(f) for f in frames)     # (the quick walks keep the measure they were built with)
            step_px = step * SCALE
            meta[group][key] = {'file': name, 'what': spec['what'], 'job': resp.get('id'), 'seed': (resp.get('last_response') or {}).get('seed'),
                                'frames': n, 'fps': round(fps, 4), 'step_native': step, 'step_px': round(step_px, 2),
                                'design_speed': round(STEPS_PER_LOOP * step_px * fps / n, 1), 'offset': [ox, oy]}
    fps = 1000.0 / MS
    prev = Image.new('RGBA', (max(s_.width for s_ in rows), CELL * len(rows)), GREY)
    for r, s_ in enumerate(rows):
        prev.alpha_composite(s_, (0, r * CELL))
    files['walk_preview.png'] = prev
    files['walk.json'] = {
        'cell': [CELL, CELL], 'scale': SCALE, 'hip_column': HIP_COL, 'facing': 'right', 'frames': FRAMES, 'ms': MS, 'fps': round(fps, 4),
        'loop': 'the quick-look strips: frames 0-8, 0 is the standing sprite that was fed in, 1-8 the generated walk (8 -> 0 closes best); the stored-character strips are eight looping frames',
        'steps_per_loop': STEPS_PER_LOOP,
        'walks': meta['walks'], 'runs': meta['runs'],
        'note': 'design_speed = the ground speed (px/s) the drawn feet are right for at the strip\'s own pace: 2 steps x the widest the boots stand apart (px) x fps / frames. frames and fps are per strip (the top-level ones are the quick-look strips\' own). '
                'The quick-look strides are short against the game\'s 150 px/s walk; the stored-character walk and run have about twice the stride.',
    }
    for k, v in files.items():
        if k.endswith('.png') and 'preview' not in k: files[k] = JT.tidy(v)          # (the stray tuft)
    return files


def same_image(path, img):
    if not os.path.exists(path):
        return False
    a = Image.open(path).convert('RGBA')
    return a.size == img.size and a.tobytes() == img.convert('RGBA').tobytes()


def main(argv):
    check = '--check' in argv
    files = build()
    stale = []
    for name, obj in files.items():
        path = os.path.join(OUT, name)
        if isinstance(obj, dict):
            ok = os.path.exists(path) and json.load(open(path, encoding='utf-8')) == json.loads(json.dumps(obj))
            if not check:
                with open(path, 'w', encoding='utf-8') as fh:
                    json.dump(obj, fh, indent=1)
        else:
            ok = JL.same(name, obj)
            if not check:
                JL.save(name, obj)
        if not ok:
            stale.append(name)
    if check:
        if G.selftest() != 0:
            return 1
        if stale:
            print('JOE WALKS: stale (%s) - run: python3 tools/pixellab/walk_assemble.py' % ', '.join(stale))
            return 1
        print('JOE WALKS: assets/players/joe_v2/walk_* are what the saved Pixel Lab responses build (%d files)' % len(files))
        return 0
    for group in ('walks', 'runs'):
        for k, m in files['walk.json'][group].items():
            print('%-4s %-5s %d frames at %.2f fps: step %.1f px native, %.2f px in game, feet right for %.1f px/s' % (group[:-1], k, m['frames'], m['fps'], m['step_native'], m['step_px'], m['design_speed']))
    print('wrote %d files to %s' % (len(files), OUT))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

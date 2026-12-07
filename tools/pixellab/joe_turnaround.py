#!/usr/bin/env python3
"""JOE'S 360 TURN through Pixel Lab (owner 2026-12-07: "build a full 360 turn for the player character ... with a 360 we have the characters back too for
elements such as moving towards balconies and staircases for transitions ... no rotate means no sprite to actually move"; the walk comes AFTER the turn).

Sends the AGREED standing Joe (`assets/players/joe_v2/native_right.png`, 18 x 46, the game's own right-facing 3/4 view; NOT a walk frame) to
`POST /v2/generate-8-rotations-v3` on a 64 x 64 canvas (Pixel Lab's smallest canvas that fits him, their advice), labelled `south-east`, and, by default,
also gives it his mirror as `south-west` (the engine already flips Joe for left; it also lets us name the camera: `view = side`, the side-scroller). The two
sprites you send come back exactly as sent; the other six directions are drawn to match them. Output: the raw frames, the same frames snapped to Joe's real
palette and feet-aligned, and two contact sheets (docs/PIXELLAB.md).

    python3 tools/pixellab/joe_turnaround.py --out DIR                # DRY RUN: writes the input, prints the request, spends NOTHING
    python3 tools/pixellab/joe_turnaround.py --out DIR --go           # spends generations (the balance before / after is printed)
    python3 tools/pixellab/joe_turnaround.py --out DIR --from-response DIR/response.json    # rebuild the sheets from a saved response, spends nothing

Everything it learns is saved the moment it arrives (`response.json` first, THEN any processing), so a bug after a paid job cannot lose the frames."""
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
import joe_clean as J  # noqa: E402
from PIL import Image, ImageDraw, ImageOps  # noqa: E402

STILL = os.path.join(REPO, 'assets', 'players', 'joe_v2', 'native_right.png')   # the agreed Joe, 18 x 46, facing RIGHT (the game's own facing)
DIRS = ['south', 'south-east', 'east', 'north-east', 'north', 'north-west', 'west', 'south-west']   # the API's cycle; frame 0 is `first_frame_direction`
SHORT = {'south': 'S', 'south-east': 'SE', 'east': 'E', 'north-east': 'NE', 'north': 'N', 'north-west': 'NW', 'west': 'W', 'south-west': 'SW'}
MIRROR = {'south-east': 'south-west', 'south-west': 'south-east', 'east': 'west', 'west': 'east', 'north-east': 'north-west', 'north-west': 'north-east',
          'south': 'south', 'north': 'north'}
DESCRIPTION = ('a young man with swept blond hair, an olive-green field jacket over a brown knitted jumper with a row of buttons, blue jeans and black boots, '
               'arms at his sides; pixel art character for a side-scroller')


def order_from(first):
    """The directions of the returned frames, in order (frame 0 is `first`, then on round the API's cycle)."""
    i = DIRS.index(first)
    return DIRS[i:] + DIRS[:i]


def build_input(canvas, bottom):
    """Joe on a transparent canvas x canvas, centred, his feet `bottom` rows above the canvas floor."""
    joe = Image.open(STILL).convert('RGBA')
    im = Image.new('RGBA', (canvas, canvas), (0, 0, 0, 0))
    im.alpha_composite(joe, ((canvas - joe.width) // 2, canvas - joe.height - bottom))
    return im


# ---- Joe's palette ------------------------------------------------------------------------------------------------------------------------------------
def palette():
    J.use_palette('portrait')
    return [tuple(v) for v in J.PAL.values() if v is not None]


def _dist(a, b):
    """A perceptual-ish ('redmean') colour distance."""
    rm = (a[0] + b[0]) / 2.0
    dr, dg, db = a[0] - b[0], a[1] - b[1], a[2] - b[2]
    return (2 + rm / 256.0) * dr * dr + 4 * dg * dg + (2 + (255 - rm) / 256.0) * db * db


def snap(img, pal):
    """Every pixel with alpha >= 128 becomes the nearest colour of Joe's palette, fully opaque; the rest is transparent."""
    src = img.convert('RGBA')
    out = Image.new('RGBA', src.size, (0, 0, 0, 0))
    sp, dp = src.load(), out.load()
    cache = {}
    for y in range(src.height):
        for x in range(src.width):
            r, g, b, a = sp[x, y]
            if a < 128:
                continue
            c = cache.get((r, g, b))
            if c is None:
                c = min(pal, key=lambda p: _dist((r, g, b), p))
                cache[(r, g, b)] = c
            dp[x, y] = c + (255,)
    return out


def solid_bbox(img):
    return img.getchannel('A').point(lambda v: 255 if v >= 128 else 0).getbbox()


def tidy(frames, margin=1):
    """Crop every frame to its figure and set them on ONE canvas: feet on the last row, the figure's box centred. Returns (frames, (w, h))."""
    boxes = [solid_bbox(f) for f in frames]
    boxes = [b if b else (0, 0, 1, 1) for b in boxes]
    w = max(b[2] - b[0] for b in boxes) + 2 * margin
    h = max(b[3] - b[1] for b in boxes) + margin
    out = []
    for f, b in zip(frames, boxes):
        c = Image.new('RGBA', (w, h), (0, 0, 0, 0))
        c.alpha_composite(f.crop(b), ((w - (b[2] - b[0])) // 2, h - (b[3] - b[1])))
        out.append(c)
    return out, (w, h)


# ---- the sheets ---------------------------------------------------------------------------------------------------------------------------------------
def make_sheet(frames, labels, scale, title, bg=(122, 122, 122, 255), pad=10):
    w = max(f.width for f in frames)
    h = max(f.height for f in frames)
    cw, top = w * scale + pad, 32
    sheet = Image.new('RGBA', (pad + len(frames) * cw, top + h * scale + pad), bg)
    d = ImageDraw.Draw(sheet)
    d.text((pad, 4), title, fill=(255, 255, 255, 255))
    for i, (f, lab) in enumerate(zip(frames, labels)):
        x = pad + i * cw
        d.text((x, 18), lab, fill=(255, 235, 140, 255))
        sheet.alpha_composite(f.resize((f.width * scale, f.height * scale), Image.NEAREST), (x, top + (h - f.height) * scale))
    return sheet


def process(resp, first, out_dir, still_canvas):
    """From a saved job response: the raw frames, the snapped + aligned frames and the sheets. Frames are reordered into the turntable order S, SE, E, NE, N, NW, W, SW."""
    last = resp.get('last_response') or {}
    images = last.get('images')
    if not images or len(images) != 8:
        raise PL.PixelLabError('expected 8 images in last_response.images, got %r (keys %s)' % (None if images is None else len(images), sorted(last)))
    raw = {d: PL.from_b64(img) for d, img in zip(order_from(first), images)}
    names = list(DIRS)
    raw_frames = [raw[d] for d in names]
    labels = [SHORT[d] for d in names]
    for d in names:
        raw[d].save(os.path.join(out_dir, 'raw_%s.png' % d))
    print('raw sizes:', {SHORT[d]: raw[d].size for d in names})
    pal = palette()
    snapped = [snap(f, pal) for f in raw_frames]
    tidied, size = tidy(snapped)
    for d, f in zip(names, tidied):
        f.save(os.path.join(out_dir, 'turn_%s.png' % d))
    print('tidied canvas', size)
    # the raw frames cropped to their figure only for viewing (true colours, no palette snap)
    raw_boxed, _ = tidy([f.convert('RGBA') for f in raw_frames])
    make_sheet(raw_boxed, labels, 6, 'RAW as returned (true colours), cropped to the figure; x6').save(os.path.join(out_dir, 'sheet_raw.png'))
    make_sheet(tidied, labels, 8, 'SNAPPED to Joe\'s palette, feet-aligned; x8').save(os.path.join(out_dir, 'sheet_snapped.png'))
    # the turntable at true size (x2) for a sense of scale beside the agreed still
    ref = Image.open(STILL).convert('RGBA')
    strip = make_sheet([ref] + tidied, ['agreed'] + labels, 3, 'TRUE SIZE (x3): the agreed Joe, then the turn')
    strip.save(os.path.join(out_dir, 'sheet_true_size.png'))
    # how much of the two given sprites came back as sent (they should be exact)
    for d in (first, MIRROR[first]):
        sent = Image.open(os.path.join(out_dir, 'input_%s.png' % d)) if os.path.exists(os.path.join(out_dir, 'input_%s.png' % d)) else None
        if sent is not None and sent.size == raw[d].size:
            a, b = sent.convert('RGBA').load(), raw[d].load()
            same = sum(1 for y in range(sent.height) for x in range(sent.width) if a[x, y] == b[x, y])
            print('  %s: %d of %d pixels identical to what was sent' % (SHORT[d], same, sent.width * sent.height))
    return size


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--out', required=True, help='an empty or new folder for the files')
    ap.add_argument('--canvas', type=int, default=64, help='canvas size: 64 is the smallest that fits Joe (their advice: the smallest that fits)')
    ap.add_argument('--bottom', type=int, default=6, help='empty rows under the feet on the canvas')
    ap.add_argument('--direction', default='south-east', choices=DIRS, help='which way the agreed still faces on the canvas (the 3/4 view facing right = south-east)')
    ap.add_argument('--seed', type=int, default=1, help='0 = random; any other number repeats')
    ap.add_argument('--description', default=DESCRIPTION)
    ap.add_argument('--no-mirror-hint', action='store_true', help='send only the one sprite (then the camera view is the service\'s guess: `view` needs a second sprite)')
    ap.add_argument('--go', action='store_true', help='actually call the service (spends generations); without it nothing is sent')
    ap.add_argument('--from-response', help='rebuild the sheets from a saved response.json instead of calling the service')
    args = ap.parse_args(argv)
    os.makedirs(args.out, exist_ok=True)

    first = args.direction
    if args.from_response:
        resp = json.load(open(args.from_response, encoding='utf-8'))
        process(resp, first, args.out, args.canvas)
        print('DONE (from the saved response; nothing spent)')
        return 0

    canvas = build_input(args.canvas, args.bottom)
    canvas.save(os.path.join(args.out, 'input_%s.png' % first))
    body = {'first_frame': PL.to_b64(canvas), 'first_frame_direction': first, 'description': args.description, 'no_background': True, 'seed': args.seed}
    given = {}
    if not args.no_mirror_hint:
        other = MIRROR[first]
        mirrored = ImageOps.mirror(canvas)
        mirrored.save(os.path.join(args.out, 'input_%s.png' % other))
        given[other] = PL.to_b64(mirrored)
        body['direction_images'] = given
        body['view'] = 'side'
    summary = {k: (v if k not in ('first_frame', 'direction_images') else '<image%s>' % ('s: ' + ','.join(given) if k == 'direction_images' else '')) for k, v in body.items()}
    print('REQUEST POST /generate-8-rotations-v3 ::', json.dumps(summary))
    if not args.go:
        print('DRY RUN: nothing was sent and nothing spent (the input is in %s). Add --go to call the service.' % args.out)
        return 0

    before = PL.balance()
    print('balance before:', PL.describe_balance(before))
    job, usage = PL.submit('/generate-8-rotations-v3', body)
    print('job', job, 'usage reported at submission:', usage)
    t0 = time.time()
    resp = PL.wait(job, every=4.0, timeout=900.0, log=print)
    print('completed in %d s; usage:' % int(time.time() - t0), resp.get('usage'))
    with open(os.path.join(args.out, 'response.json'), 'w', encoding='utf-8') as fh:
        json.dump(resp, fh)                                   # saved BEFORE any processing
    after = PL.balance()
    print('balance after: ', PL.describe_balance(after))
    print('SPENT: %.1f generations' % (PL.generations_left(before) - PL.generations_left(after)))
    with open(os.path.join(args.out, 'run.json'), 'w', encoding='utf-8') as fh:
        json.dump({'endpoint': '/generate-8-rotations-v3', 'job': job, 'params': summary, 'usage': resp.get('usage'),
                   'generations_before': PL.generations_left(before), 'generations_after': PL.generations_left(after)}, fh, indent=1)
    process(resp, first, args.out, args.canvas)
    print('DONE')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except PL.PixelLabError as err:
        print('ERROR:', err)
        sys.exit(1)

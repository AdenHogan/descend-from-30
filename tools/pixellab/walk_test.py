#!/usr/bin/env python3
"""A FIRST LOOK AT MOVEMENT through Pixel Lab (owner 2026-12-07: "I'd like to see movement from the perspective of SE and also E ... the side profile lacks the definition and detail of
the SE/SW"). Animates ONE sprite of Joe's turn (the agreed SE still, or the chosen E) with `POST /v2/animate-pixminimax`: the sprite goes onto the same 64 x 64 canvas the turn
used (feet on row 57), the service draws `--frames` frames of a walk in place, and this script saves the raw response first, then builds the frames (palette-snapped to Joe's real
colours, each one re-centred on the first so the walk stays in place, feet on one row), a strip sheet and a GIF.

    python3 tools/pixellab/walk_test.py --out DIR --sprite PNG --facing south-east             # DRY RUN: writes the input, prints the request, spends NOTHING
    python3 tools/pixellab/walk_test.py --out DIR --sprite PNG --facing south-east --go        # about 1 generation (their spec: 64 x 64, 8 frames)
    python3 tools/pixellab/walk_test.py --out DIR --from-response DIR/response.json            # rebuild the frames and GIF from a saved response, spends nothing

This is the cheap quick look, NOT the final method: the stored-character route (docs/PIXELLAB.md, "Movement: the route") gives loops that match across all eight directions."""
import argparse
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pixellab_client as PL  # noqa: E402
import joe_turnaround as T  # noqa: E402
from PIL import Image  # noqa: E402

CANVAS, FEET_ROW = 64, 57                       # the turn's canvas: the agreed Joe stands with his feet on row 57
SUBJECT = 'a young man with swept blond hair, an olive-green field jacket over a brown knitted jumper, blue jeans and black boots'
POSE = 'standing upright, arms relaxed at his sides'
PROMPT = ('walking in place at a steady pace, a full looping stride, the left foot forward then the right foot forward, arms swinging gently, '
          'the body staying centred on the spot')
GREY = (122, 122, 122, 255)


def to_canvas(img, canvas=CANVAS, feet_row=FEET_ROW):
    """The figure cropped and set on a transparent canvas x canvas, centred, its lowest row on `feet_row` (the agreed Joe lands exactly where the turn put him)."""
    box = T.solid_bbox(img)
    fig = img.crop(box)
    out = Image.new('RGBA', (canvas, canvas), (0, 0, 0, 0))
    out.alpha_composite(fig, ((canvas - fig.width) // 2, feet_row + 1 - fig.height))
    return out


def upper_centre(img):
    """x of the middle of the figure's upper body (the top 60 % of its rows): the part of a walker that stays on the spot."""
    box = T.solid_bbox(img)
    if not box:
        return None
    px = img.load()
    y1 = box[1] + int((box[3] - box[1]) * 0.6)
    xs = [x for y in range(box[1], y1) for x in range(img.width) if px[x, y][3] >= 128]
    return (min(xs) + max(xs)) / 2.0 if xs else (box[0] + box[2]) / 2.0


def settle(frames):
    """Each frame shifted (whole pixels only) so its upper body sits where the first frame's does and its lowest row is the first frame's: the walk stays on the spot."""
    ref_x = upper_centre(frames[0])
    ref_b = T.solid_bbox(frames[0])[3]
    out = []
    for f in frames:
        b = T.solid_bbox(f)
        if not b:
            out.append(f)
            continue
        dx = int(round(ref_x - upper_centre(f)))
        dy = ref_b - b[3]
        c = Image.new('RGBA', f.size, (0, 0, 0, 0))
        c.alpha_composite(f, (dx, dy))
        out.append(c)
    return out


def write_gif(frames, path, scale=4, ms=110):
    flat = []
    for f in frames:
        bg = Image.new('RGBA', f.size, GREY)
        bg.alpha_composite(f)
        flat.append(bg.convert('RGB').resize((f.width * scale, f.height * scale), Image.NEAREST).convert('P', palette=Image.ADAPTIVE, colors=64))
    flat[0].save(path, save_all=True, append_images=flat[1:], duration=ms, loop=0, disposal=2)


def process(resp, out_dir):
    last = resp.get('last_response') or {}
    images = last.get('images')
    if not images:
        raise PL.PixelLabError('no images in last_response (keys: %s)' % sorted(last))
    raw = [PL.from_b64(i) for i in images]
    print('%d frames came back, sizes %s' % (len(raw), sorted({f.size for f in raw})))
    pal = T.palette()
    snapped = [T.snap(f, pal) for f in raw]
    off = sum(1 for f, s in zip(raw, snapped) for y in range(f.height) for x in range(f.width)
              if f.getpixel((x, y))[3] >= 128 and f.getpixel((x, y))[:3] != s.getpixel((x, y))[:3])
    solid = sum(1 for f in raw for y in range(f.height) for x in range(f.width) if f.getpixel((x, y))[3] >= 128)
    print('pixels not already on Joe\'s palette: %d of %d (%.1f %%)' % (off, solid, 100.0 * off / max(1, solid)))
    settled = settle(snapped)
    for i, (r, s) in enumerate(zip(raw, settled)):
        r.save(os.path.join(out_dir, 'raw_%02d.png' % i))
        s.save(os.path.join(out_dir, 'walk_%02d.png' % i))
    tidied, size = T.tidy(settled)
    T.make_sheet(tidied, [str(i) for i in range(len(tidied))], 6, 'WALK, settled on the spot, palette-snapped; x6').save(os.path.join(out_dir, 'sheet_walk.png'))
    write_gif(settled, os.path.join(out_dir, 'walk.gif'))
    heights = [T.solid_bbox(f)[3] - T.solid_bbox(f)[1] for f in settled if T.solid_bbox(f)]
    print('figure heights per frame:', heights)
    return len(raw)


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--out', required=True)
    ap.add_argument('--sprite', help='the 64 x 64 (or any size) sprite to animate; it is re-set on the turn canvas')
    ap.add_argument('--facing', default='south-east', choices=T.DIRS, help='which way the sprite faces (the service reads it as a caption)')
    ap.add_argument('--frames', type=int, default=8, help='a multiple of 4, 4-40')
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--prompt', default=PROMPT)
    ap.add_argument('--go', action='store_true')
    ap.add_argument('--from-response')
    args = ap.parse_args(argv)
    os.makedirs(args.out, exist_ok=True)
    if args.from_response:
        process(json.load(open(args.from_response, encoding='utf-8')), args.out)
        print('DONE (from the saved response; nothing spent)')
        return 0
    if not args.sprite:
        raise SystemExit('--sprite is required unless --from-response')
    canvas = to_canvas(Image.open(args.sprite).convert('RGBA'))
    canvas.save(os.path.join(args.out, 'input.png'))
    body = {'first_frame': PL.to_b64(canvas), 'description': args.prompt, 'frame_count': args.frames, 'seed': args.seed, 'no_background': True,
            'direction': args.facing, 'view': 'side', 'subject_description': SUBJECT, 'initial_pose': POSE}
    print('REQUEST POST /animate-pixminimax ::', json.dumps({k: ('<image>' if k == 'first_frame' else v) for k, v in body.items()}))
    if not args.go:
        print('DRY RUN: nothing sent, nothing spent (the input is in %s). Add --go.' % args.out)
        return 0
    before = PL.balance()
    print('balance before:', PL.describe_balance(before))
    job, usage = PL.submit('/animate-pixminimax', body)
    print('job', job, 'usage at submission:', usage)
    t0 = time.time()
    resp = PL.wait(job, every=5.0, timeout=1200.0, log=print)
    print('completed in %d s; usage:' % int(time.time() - t0), resp.get('usage'))
    with open(os.path.join(args.out, 'response.json'), 'w', encoding='utf-8') as fh:
        json.dump(resp, fh)                                   # saved BEFORE any processing
    after = PL.balance()
    print('balance after: ', PL.describe_balance(after))
    print('SPENT: %.2f generations' % (PL.generations_left(before) - PL.generations_left(after)))
    process(resp, args.out)
    print('DONE')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except PL.PixelLabError as err:
        print('ERROR:', err)
        sys.exit(1)

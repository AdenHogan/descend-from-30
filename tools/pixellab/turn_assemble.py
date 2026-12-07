#!/usr/bin/env python3
"""ASSEMBLE JOE'S CHOSEN 360 TURN from saved Pixel Lab responses (owner 2026-12-07: "seed 2 is best with the North model of seed 1"). Spends NOTHING
and never calls the service: it reads the `response.json` files that `joe_turnaround.py` saved, takes a base run, lets other runs override single
directions, applies a few small objective fixes, and writes the frames and sheets.

    python3 tools/pixellab/turn_assemble.py --out DIR \\
        --base docs/art_reference/joe_turn_pixellab/seed2/response.json \\
        --use north=docs/art_reference/joe_turn_pixellab/seed1/response.json --retone north   # [--no-fix] to see the choice exactly as drawn

THE FIXES (rules, so a re-run is reproducible; `--no-fix` skips them all; each prints how many pixels it changed):
  - UNBUCKLE (back views NE, N, NW): the belt buckle (Joe's gold, palette letter `s`) belongs on the FRONT only, so every gold pixel BELOW THE HEAD
    (rows from the figure's top + HEAD_ROWS down: the hair keeps its gold highlights) is repainted with the colour of the nearest solid non-gold pixel
    (the one above it first: the jacket hem's brown).
  - CROWN TUFT (every view): a top row at most 3 px wide that stands above a row at least 3 px wider is a stray tuft, not hair: it is deleted.
  - RETONE (only the directions named with `--retone`): a view taken from another run than the base has that run's hair tone. Hair is Joe's tan (`c`) in the
    base run, so in the named view, inside the head rows, light blond (`m`) becomes tan (`c`) and tan becomes dark tan (`n`): the same two-tone shading, one
    step darker, so the back of the head matches the three-quarter backs either side of it.
Everything else (the flat back of the jacket, the angled arms on NE / NW, the figure heights, the feet) is REPORTED by the sheets, not changed: those are
the owner's calls. `sheet_before_after.png` shows every direction as drawn (top row) and as fixed (bottom row) so any fix can be vetoed."""
import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import joe_turnaround as T  # noqa: E402
from PIL import Image  # noqa: E402

BACK = ('north-east', 'north', 'north-west')
HEAD_ROWS = 14                                   # rows from the figure's top that are head, neck and collar (the jacket starts at +12 / +13)
HAIR_ROWS = 11                                   # rows from the figure's top that are hair or face (the neck starts at +11)
BUCKLE = (214, 176, 80)                          # Joe's palette letter `s`: the belt buckle's gold (also a hair highlight, which is why only rows below the head are touched)
HAIR = {'m': (226, 184, 112), 'c': (186, 140, 78), 'n': (136, 98, 52)}     # Joe's hair tones: light blond, tan (the base), dark tan
RETONE = {HAIR['m']: HAIR['c'], HAIR['c']: HAIR['n']}


def frames_of(path, first='south-east'):
    """{direction: raw 64 x 64 frame} from one saved response (the frames come back in the order `order_from(first)`)."""
    resp = json.load(open(path, encoding='utf-8'))
    images = (resp.get('last_response') or {}).get('images') or []
    if len(images) != 8:
        raise T.PL.PixelLabError('%s: expected 8 images, found %d' % (path, len(images)))
    return {d: T.PL.from_b64(img) for d, img in zip(T.order_from(first), images)}


def figure_top(img):
    box = T.solid_bbox(img)
    return box[1] if box else 0


def unbuckle(img):
    """Repaint every buckle-gold pixel below the head with the nearest solid non-gold neighbour (above, then left, right, below, then a wider look). Returns (image, pixels changed)."""
    out = img.copy().convert('RGBA')
    px = out.load()
    w, h = out.size
    floor_row = figure_top(img) + HEAD_ROWS
    gold = [(x, y) for y in range(floor_row, h) for x in range(w) if px[x, y][3] >= 128 and px[x, y][:3] == BUCKLE]
    changed = 0
    for (x, y) in gold:
        repl = None
        for r in range(1, 4):
            for dx, dy in ((0, -r), (-r, 0), (r, 0), (0, r)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 128 and px[nx, ny][:3] != BUCKLE:
                    repl = px[nx, ny]
                    break
            if repl:
                break
        if repl:
            px[x, y] = repl
            changed += 1
    return out, changed


def row_width(img, y):
    px = img.load()
    return sum(1 for x in range(img.width) if px[x, y][3] >= 128)


def drop_tuft(img):
    """Delete a stray tuft: a top row at most 3 px wide standing above a row at least 3 px wider (repeated while it holds). Returns (image, pixels removed)."""
    out = img.copy().convert('RGBA')
    px = out.load()
    removed = 0
    while True:
        box = T.solid_bbox(out)
        if not box:
            break
        y = box[1]
        w0, w1 = row_width(out, y), row_width(out, y + 1)
        if w0 > 3 or w1 < w0 + 3:
            break
        for x in range(out.width):
            if px[x, y][3] >= 128:
                px[x, y] = (0, 0, 0, 0)
                removed += 1
    return out, removed


def retone_hair(img):
    """Shift the hair one tone darker inside the head rows (light blond -> tan, tan -> dark tan). Returns (image, pixels changed)."""
    out = img.copy().convert('RGBA')
    px = out.load()
    top = figure_top(img)
    changed = 0
    for y in range(top, top + HAIR_ROWS):
        for x in range(out.width):
            if px[x, y][3] >= 128 and px[x, y][:3] in RETONE:
                r, g, b = RETONE[px[x, y][:3]]
                px[x, y] = (r, g, b, 255)
                changed += 1
    return out, changed


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--out', required=True)
    ap.add_argument('--base', required=True, help='the run whose frames are used unless overridden')
    ap.add_argument('--use', action='append', default=[], metavar='DIRECTION=RESPONSE', help='take this one direction from another run (repeatable)')
    ap.add_argument('--retone', action='append', default=[], metavar='DIRECTION', help='match this direction\'s hair to the base run (repeatable; for a direction taken from another run)')
    ap.add_argument('--first', default='south-east', help='the direction of the first frame in every run (the runs all used south-east)')
    ap.add_argument('--no-fix', action='store_true')
    args = ap.parse_args(argv)
    os.makedirs(args.out, exist_ok=True)
    for d in args.retone:
        if d not in T.DIRS:
            raise SystemExit('--retone wants a direction, got %r' % d)

    chosen = frames_of(args.base, args.first)
    base_name = os.path.basename(os.path.dirname(os.path.abspath(args.base)))
    source = {d: base_name for d in T.DIRS}
    for spec in args.use:
        d, _, path = spec.partition('=')
        if d not in T.DIRS or not path:
            raise SystemExit('--use wants DIRECTION=RESPONSE, got %r' % spec)
        chosen[d] = frames_of(path, args.first)[d]
        source[d] = os.path.basename(os.path.dirname(os.path.abspath(path)))
    print('sources:', {T.SHORT[d]: source[d] for d in T.DIRS})

    pal = T.palette()
    drawn, fixed = [], []
    for d in T.DIRS:
        img = T.snap(chosen[d], pal)
        drawn.append(img)
        if not args.no_fix:
            notes = []
            img, n = drop_tuft(img)
            if n:
                notes.append('crown tuft: %d px removed' % n)
            if d in args.retone:
                img, n = retone_hair(img)
                notes.append('hair retoned: %d px' % n)
            if d in BACK:
                img, n = unbuckle(img)
                notes.append('buckle: %d gold px repainted' % n)
            print('  %-11s %s' % (d, '; '.join(notes) if notes else 'no fix needed'))
        img.save(os.path.join(args.out, 'raw_%s.png' % d))
        fixed.append(img)
    tidied, size = T.tidy(fixed)
    drawn_t, _ = T.tidy(drawn)
    for d, f in zip(T.DIRS, tidied):
        f.save(os.path.join(args.out, 'turn_%s.png' % d))
    labels = [T.SHORT[d] for d in T.DIRS]
    ref = Image.open(T.STILL).convert('RGBA')
    pick = '%s%s' % (base_name, ''.join(' + %s from %s' % (T.SHORT[d], source[d]) for d in T.DIRS if source[d] != base_name))
    T.make_sheet(tidied, labels, 8, 'THE PICK (%s)%s, palette-exact, feet-aligned; x8' % (pick, '' if not args.no_fix else ', AS DRAWN')).save(os.path.join(args.out, 'sheet_pick.png'))
    T.make_sheet([ref] + tidied, ['agreed'] + labels, 3, 'TRUE SIZE (x3): the agreed Joe, then the pick').save(os.path.join(args.out, 'sheet_true_size.png'))
    if not args.no_fix:
        top_row = T.make_sheet(drawn_t, labels, 6, 'AS DRAWN by the service (x6)')
        bottom_row = T.make_sheet(tidied, labels, 6, 'AS FIXED (x6): the tuft, the buckle on the back views, the back of the head\'s tone')
        both = Image.new('RGBA', (top_row.width, top_row.height + bottom_row.height), (122, 122, 122, 255))
        both.alpha_composite(top_row, (0, 0))
        both.alpha_composite(bottom_row, (0, top_row.height))
        both.save(os.path.join(args.out, 'sheet_before_after.png'))
    print('canvas', size, '; figure heights (rows):', {T.SHORT[d]: (T.solid_bbox(f)[3] - T.solid_bbox(f)[1]) for d, f in zip(T.DIRS, tidied)})
    print('DONE')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except T.PL.PixelLabError as err:
        print('ERROR:', err)
        sys.exit(1)

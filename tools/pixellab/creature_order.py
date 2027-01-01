"""THE CREATURES, ANIMATED BY PIXEL LAB (round 86). Each creature's own standing frame (assets/monsters, drawn by tools/art/creatures.py, the designs the owner picked) goes in as the first frame and
the service moves it: the look stays ours, only the motion is new. Answers are kept in docs/art_reference/creatures_pixellab/<kind>/<take>.json and never asked for twice.

    python3 tools/pixellab/creature_order.py                       what would be sent (a dry run)
    python3 tools/pixellab/creature_order.py --go [kind_take ...]  send it (1 generation a take, measured on the cast)
    python3 tools/pixellab/creature_order.py --sheet out.png [kind_take ...]
"""
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path[:0] = [HERE]
import pixellab_client as C                                              # noqa: E402

OUT = os.path.join(ROOT, 'docs', 'art_reference', 'creatures_pixellab')
PAD = 24                                                                 # room round the figure for a reach or a lunge

SUBJECT = {
    'standard': 'a hunched grey creature on two thin bent legs, a huge open mouth down its front, long thin dark arms',
    'big': 'a huge round dark blue deep-sea creature walking on many thick tentacle legs, a wide jaw of long white teeth, a glowing lure on a stalk over its head',
    'crawler': 'a low heavy blob of red and pale flesh with a round toothed mouth at its front end',
    'longarm': 'a low heap of dark red roots with a thick pale ribbed cable arching out of it and splitting into three long tendrils',
    'spitter': 'a walking plant: a striped ivory and purple bulb with green petals, carried on thin woody spider-like legs',
    'bulb': 'a giant rooted plant: a striped ivory and purple bulb with a closed green bud on top and broad leaves round its base',
}
TAKES = {
    'standard_walk': (12, True, 'It shambles forward on the spot, a slow heavy limping walk: each leg lifts clearly off the floor, swings through and plants, the body sinks onto the planted leg and rocks, the long arms swing loose and late behind the movement.'),
    'standard_attack': (12, True, 'It rears back and up with both long arms raised high, then throws its whole weight forward and claws down hard in front of itself, mouth wide, and drags itself back upright to where it started.'),
    'big_walk': (12, True, 'It hauls itself forward on the spot on its tentacle legs: they lift, reach and plant one after another in a rolling wave, the huge body heaves up and sinks with every step, the glowing lure swings on its stalk.'),
    'big_attack': (12, True, 'It leans back, its jaw gapes enormously wide, then it lunges forward and snaps the jaw shut with a jolt through the whole body, and settles back to where it started.'),
    'crawler_walk': (12, True, 'It drags itself forward on the spot like a slug: the front end stretches out low and long, grips, then the back bunches up into a high hump and slides in after it, the flesh wobbling.'),
    'crawler_attack': (12, True, 'It squashes down flat and wide, then the front end rears up off the floor with its round mouth gaping open and bites forward, then slumps back down into the shape it started in.'),
    'longarm_walk': (12, True, 'It drags itself forward on the spot: the pale arching cable reaches out ahead, its tendrils grip the floor and pull taut, and the heap of roots behind slides and bunches up after it.'),
    'longarm_attack': (12, True, 'The thick ribbed cable draws back and hunches up over the heap, then swings over and slams down onto the floor just in front of it, its three tendrils splaying out on the floor; it keeps its thickness, its ribs and its curve the whole time and never goes straight; then it lifts and curls back to where it started.'),
    'spitter_walk': (12, True, 'It scuttles forward on the spot like a spider: the thin woody legs lift, reach and tap down in turn, the bulb they carry bobs and sways, the petals tremble.'),
    'spitter_attack': (12, True, 'The bulb tips back and swells, the green petals spring wide open like a flower, it jolts forward once, and the petals fold shut again to where they started.'),
    'bulb_attack': (12, True, 'The bulb swells and shudders, the closed bud on top bursts open into a wide flower of green petals, it jolts, and the petals fold slowly shut again.'),
}


def frames_of(kind):
    """{animation: [pictures]} as the game has them (assets/monsters/<kind>_frames.tres)."""
    t = open(os.path.join(ROOT, 'assets', 'monsters', kind + '_frames.tres')).read()
    ext = {b: a for a, b in re.findall(r'path="res://([^"]+)" id="([^"]+)"', t)}
    sub = {}
    for name, body in re.findall(r'\[sub_resource type="AtlasTexture" id="([^"]+)"\](.*?)(?=\n\[)', t, re.S):
        x, y, w, h = [int(float(v)) for v in re.search(r'Rect2\(([^)]+)\)', body)[1].split(',')]
        sub[name] = (ext[re.search(r'atlas = ExtResource\("([^"]+)"\)', body)[1]], (x, y, x + w, y + h))
    out = {}
    for m in re.finditer(r'"frames": \[(.*?)\],\s*"loop".*?"name": &"([^"]+)"', t, re.S):
        out[m[2]] = [Image.open(os.path.join(ROOT, sub[q][0])).convert('RGBA').crop(sub[q][1]) for q in re.findall(r'SubResource\("([^"]+)"\)', m[1]) if q in sub]
    return out


def first(kind):
    """Its first standing frame with room round it: PAD over and beside, a few rows under."""
    im = frames_of(kind)['Idle'][0]
    im = im.crop(im.getbbox())
    w, h = min(256, (im.width + 2 * PAD + 7) // 8 * 8), min(256, (im.height + PAD + 8 + 7) // 8 * 8)
    c = Image.new('RGBA', (w, h))
    c.paste(im, ((w - im.width) // 2, h - 8 - im.height))
    return c


def path(take):
    kind, name = take.rsplit('_', 1)
    return os.path.join(OUT, kind, name + '.json')


def body(take):
    n, loop, words = TAKES[take]
    kind = take.rsplit('_', 1)[0]
    im = C.to_b64(first(kind))
    b = {'first_frame': im, 'description': words, 'frame_count': n, 'seed': 86, 'no_background': True, 'subject_description': SUBJECT[kind], 'view': 'side'}
    if loop:
        b['last_frame'] = im
    if kind != 'bulb':
        b['direction'] = 'east'
    return b


def images(take):
    return [C.from_b64(i).convert('RGBA') for i in json.load(open(path(take)))['last_response']['images']]


def run(take):
    if os.path.exists(path(take)):
        return take, 'kept'
    slip = path(take)[:-5] + '.job'                                      # the ticket of a take that is being made: a run cut off half-way collects it next time instead of paying twice
    os.makedirs(os.path.dirname(slip), exist_ok=True)
    try:
        if os.path.exists(slip):
            job = open(slip).read().strip()
        else:
            job, _ = C.submit('/animate-pixminimax', body(take))
            open(slip, 'w').write(job)
        ans = C.wait(job)
    except Exception as e:                                               # a refused take must not lose the others
        return take, 'FAILED: %s' % str(e)[:300]
    json.dump(ans, open(path(take), 'w'))
    os.remove(slip)
    return take, 'ok'


def sheet(out, takes):
    rows = [(t, images(t)) for t in takes if os.path.exists(path(t))]
    w = max(i.width for _, r in rows for i in r)
    o = Image.new('RGB', (w * 7, sum(r[0].height + 14 for _, r in rows)), (70, 80, 76))
    y = 0
    for t, r in rows:
        ImageDraw.Draw(o).text((3, y), '%s (%d)' % (t, len(r)), fill='yellow')
        for k in range(7):
            im = r[k * (len(r) - 1) // 6]
            o.paste(im, (k * w, y + 14), im)
        y += r[0].height + 14
    o.save(out)


def main(a):
    named = [t for t in a if t in TAKES] or list(TAKES)
    if '--sheet' in a:
        return sheet(a[a.index('--sheet') + 1], named)
    if '--go' not in a:
        for t in named:
            print(t, first(t.rsplit('_', 1)[0]).size, 'kept' if os.path.exists(path(t)) else 'to ask')
        return
    with ThreadPoolExecutor(3) as ex:
        for r in ex.map(run, named):
            print(*r, flush=True)
    print(C.describe_balance(C.balance()))


if __name__ == '__main__':
    main(sys.argv[1:])

"""THE CREATURES' MOTION FROM PIXEL LAB, LAID INTO THE GAME'S STRIPS (round 89; the owner picked which: "Yes put those in, and keep our Bloated attack. I love this new look for the servant").

`dress(name, sets, cell)` is called by tools/art/creatures.py on what it has just drawn and puts the service's frames (tools/pixellab/creature_order.py, docs/art_reference/creatures_pixellab) in place of
some of it. The cell, the floor row, the frame counts and the seconds stay the game's:

    the Deep, the three Bloated, the Chimera, the Pod    their Walk (every other strip is ours)
    the Chimera                                    its Attack: the cable slams twice, once a blow
    the Servant, the Overgrown, the Rot Servant    everything: they live in the low crouch their claw-down ends in, and fall forward on to their faces
"""
import os
import sys

from PIL import Image

sys.path[:0] = [os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'pixellab')]
import creature_order as O                                                # noqa: E402

WALKS = {k: range(12) for k in ('big', 'crawler', 'crawler_rotten', 'crawler_half', 'longarm')}
WALKS['spitter'] = range(12)
LOW_KINDS = tuple(O.LOW)
UP = 3                                                                    # px the crouch is lifted: its near hand is drawn 4 rows lower than its near foot, and the floor is one row
# the claw-down, from the crouch and back to it: (the take's frame, px the body has gone forward). Frame 4 is the blow (creatures.py STRIKE_FRAME): the whole body goes with the arms, and the claws land in
# the player instead of in front of them
CLAW = ((11, -3), (2, -6), (4, -8), (5, 8), (7, 26), (7, 26), (8, 21), (8, 14), (8, 7), (8, 2))
CLAW_OF = {'overgrown': ((11, -3), (2, -6), (4, -8), (5, 8), (7, 30), (7, 30), (8, 24), (9, 16), (10, 8), (10, 2))}
# the Chimera's two blows: up, over and down (frame 4, 0.77 s), half up again and down harder (frame 7, 1.09 s): (the take's frame, px forward). The heap stays: only what is past it is moved
SLAM = ((1, 0), (2, 0), (3, 0), (4, 0), (5, 11), (11, 8), (2, 4), (6, 31), (8, 20), (11, 6))


def _clean(im, least=14):
    """Solid or nothing, and no crumb floating off the body (a smear's leavings)."""
    im = im.copy()
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    seen = set()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] and (x, y) not in seen:
                lump, todo = [], [(x, y)]
                seen.add((x, y))
                while todo:
                    p = todo.pop()
                    lump.append(p)
                    for q in ((p[0] + i, p[1] + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
                        if 0 <= q[0] < w and 0 <= q[1] < h and q not in seen and px[q][3]:
                            seen.add(q)
                            todo.append(q)
                if len(lump) < least:
                    for p in lump:
                        px[p] = (0, 0, 0, 0)
    return im


def _at(im, cell, dx, dy):
    out = Image.new('RGBA', cell, (0, 0, 0, 0))
    out.paste(im, (int(round(dx)), int(round(dy))), im)
    return out


def _from_idle(name, take, cell, idle):
    """A take that began on the game's own standing frame: laid so that frame lies exactly on itself."""
    ims = O.images('%s_%s' % (name, take))
    a, b = idle.getbbox(), ims[0].getbbox()
    return [_at(_clean(im), cell, a[0] - b[0], a[1] - b[1]) for im in ims]


def _low(name, cell):
    """{'Idle', 'Walk', 'Attack', 'Rise'} of a kind that lives in the crouch."""
    mid = cell[0] // 2 - O.LOW_MID[name]

    def lay(im, dx=0, steady=False):                                      # (every take has its floor 8 rows up from its bottom)
        im = _clean(im)
        below = im.getbbox()[3] - (im.height - 8)                         # rows it goes under the floor by: a crouch's near hand
        dy = cell[1] - (im.height - 8) - (UP if steady else max(0, min(below - 1, 8)))
        return _at(im, cell, mid + dx, dy)
    blow = O.images(name + '_attack')
    return {'Idle': [lay(im, steady=True) for im in O.images(name + '_lurk')[0:12:2]],
            'Walk': [lay(im, steady=True) for im in O.images(name + '_prowl')[:12]],
            'Attack': [lay(blow[i], dx) for i, dx in CLAW_OF.get(name, CLAW)]}


LIES = 0                                                                  # px ahead of the cell's middle that the middle of the lying body is (150 px of it in a 162 px cell): it falls forward, and its feet slide back as it goes


def _ground(name, cell):
    """(px the crouch is laid at, px the lying body is laid at) for a picture made on creature_order.py's CELL."""
    up = (cell[0] - O.CELL[0]) // 2 + O.BACK
    b = _clean(O.images(name + '_fall')[-1]).getbbox()
    return up, cell[0] // 2 + LIES - (b[0] + b[2]) // 2


def _on_floor(im, cell, dx):
    im = _clean(im)
    below = im.getbbox()[3] - 120                                         # a near hand drawn under the floor row; or the body up off it as it pitches over (it does not hang there)
    return _at(im, cell, dx, cell[1] - 120 - (min(below, UP + 2) if below > 0 else 0))


def _risen(name, cell):
    """The get-up (creatures.py RISE): lying, two twitches, and the service's 17 pictures over the 18 frames the game gives it."""
    ims = O.images(name + '_rise')
    up, flat = _ground(name, cell)
    first = next(i for i, im in enumerate(ims) if _differs(im, ims[0]) > 60)
    out = [_on_floor(ims[i], cell, flat) for i in (0, first, min(first + 1, len(ims) - 1))]
    first = next(i for i, im in enumerate(ims) if _differs(im, ims[0]) > 400) - 1      # (it lies there stirring for some of them: the game gives a get-up a second and a bit)
    for i in range(18):
        u = i / 17.0
        out.append(_on_floor(ims[int(round(first + u * (16 - first)))], cell, flat + (up - flat) * u))
    return out


def _differs(a, b):
    from PIL import ImageChops
    d = ImageChops.difference(a.convert('RGB'), b.convert('RGB')).convert('L')
    return sum(1 for v in d.tobytes() if v > 24)


FALL = (None, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12)                         # Death's twelve frames: the flash of the blow, then it pitches over


def _fallen(name, cell, hit, flash, lay):
    ims = O.images(name + '_fall')
    up, flat = _ground(name, cell)
    out = [flash(hit, 0.35)]
    for i in range(1, 12):
        u = min(1.0, max(0.0, (i - 2) / 5.0))                             # its feet go out from behind it between frames 2 and 7, where it lands
        out.append(lay(i, _on_floor(ims[FALL[i]], cell, up + (flat - up) * u)))
    return out


def dress(name, sets, cell, lay=None, xform=None, flash=None):
    """The strips `creatures.build` made, with the service's in place. `lay(i, body)` = Death frame i's puddle with the body set down on it, `xform` / `flash` = its own squash and white flash."""
    d = dict(sets)
    if name in WALKS:
        d['Walk'] = [_from_idle(name, 'walk', cell, d['Idle'][0])[i] for i in WALKS[name]]
    if name == 'spitter':                                                 # its first frame, our standing one, trails a bunch of roots the service then left out (shown, it flickered once a step):
        a, b = d['Walk'][0], d['Walk'][1]                                  # the legs on that side are the next frame's, a step further on
        box = (0, 64, 84, cell[1])
        a.paste((0, 0, 0, 0), box)
        part = b.crop(box)
        a.paste(part, (4, 64), part)
    if name == 'longarm':
        d['Attack'] = [_reach(im, px, cell) for im, px in ((_from_idle(name, 'attack', cell, d['Idle'][0])[i], px) for i, px in SLAM)]
    if name in LOW_KINDS:
        d.update(_low(name, cell))
        d['Rise'] = _risen(name, cell)
        idle, foot = d['Idle'], (cell[0] / 2.0, cell[1] - 1.0)
        d['Hit'] = [flash(xform(idle[(i + 1) % 6], foot, dx=dx, sx=1.0 + (1.0 - sy) * 0.6, sy=sy, rot=rot), fl) if fl else xform(idle[(i + 1) % 6], foot, dx=dx, sy=sy, rot=rot)
                    for i, (dx, sy, rot, fl) in enumerate(((-6, 0.90, -4.0, 0.55), (-10, 0.84, -2.7, 0.32), (-6, 0.92, -1.3, 0.10), (-2, 0.97, 0.0, 0.0)))]
        d['Death'] = _fallen(name, cell, d['Hit'][1], flash, lay)
        d['Dead_Dead'] = [d['Death'][-1]]
    return [(an, d[an]) for an, _ in sets]


def _reach(im, px, cell):
    """The Chimera's slam, drawn `px` further out: the heap (left of the cell's middle + 20) stays where it is and the cable is stretched from there to its tips."""
    if px <= 0:
        return im
    x0 = cell[0] // 2 + 20
    x1 = im.getbbox()[2]
    out = Image.new('RGBA', cell, (0, 0, 0, 0))
    out.paste(im.crop((0, 0, x0, cell[1])), (0, 0))
    out.paste(im.crop((x0, 0, x1, cell[1])).resize((x1 - x0 + px, cell[1]), Image.NEAREST), (x0, 0))
    return out

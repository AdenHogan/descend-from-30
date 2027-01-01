"""TURNED AWAY FROM US (the back three-quarter view: walking off, searching a shelf, an ear to a door, knocking). Two corrections, made on the service's true-pixel frames before they are laid in their cells
(owner, 2027-01-01, before Amina was animated):
  eyes      "Alex and Vivianne, their eyes are a bit too left. It looks like they are looking behind them at the player": ONE clean eye at the FRONT of the face, as Joe's and Amina's is, and Alex's brow with it.
            It also mends the frames in which the service broke an eye up or drew a second one.
  shoulder  "reduce the left shoulder a fraction on Joe, Alex and Amina... a bit too prominent and angular": the far shoulder slopes off the neck, a pixel less a row, in place of a square corner.
Alex's and Amina's own are drawn so (alex_look.py, amina_look.py)."""

STRIPS = ('clip_walk_up_diag', 'clip_grab_up', 'clip_crouch_grab_up', 'arm_listen', 'arm_knock')      # (upright or crouched; a body tumbling over a rail is left alone)
EYE = (0, 0, 0)
SKIN = {'vivianne': ('f3c9a6', 'dc9484', 'dca07c')}            # the first is the plain one
BROW = {}
JACKET = {'joe': ('3c321c', '76683a', '584c2a')}               # the first is its dark edge
SLOPE = (4, 3, 2, 1)                                                         # how far in from the far arm the silhouette starts, row by row from the collar
BARE = (2, 1, 0, 0)                                                          # ... when the arm is hidden and it is the back alone


def _rgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def _near(c, hexes, far=40): return c[3] >= 128 and any(sum(abs(a - b) for a, b in zip(c, _rgb(h))) <= far for h in hexes)


def eyes(f, who):
    if who not in SKIN: return f
    f = f.copy(); px = f.load(); box = f.getbbox()
    if not box: return f
    skin = _rgb(SKIN[who][0]) + (255,)
    black = [(x, y) for y in range(box[1] + 4, min(box[1] + 14, f.height)) for x in range(box[0], box[2]) if px[x, y][3] >= 128 and max(px[x, y][:3]) <= 45]
    if len(black) < 2: return f
    ys = [y for _x, y in black]; top = (min(ys) + max(ys)) // 2 if max(ys) - min(ys) > 1 else min(ys)
    left = min(x for x, _y in black)
    brow = [(x, y) for y in range(top - 3, top) for x in range(left - 1, box[2]) if who in BROW and _near(px[x, y], (BROW[who],), 12)]
    for q in black + brow: px[q] = skin
    def front(y):
        x = left
        while x + 1 < f.width and x + 1 <= left + 3 and _near(px[x + 1, y], SKIN[who]): x += 1
        return x
    x = min(front(top), front(top + 1)) - 1
    for q in ((x, top), (x + 1, top), (x, top + 1), (x + 1, top + 1)): px[q] = EYE + (255,)
    if brow:
        y = max(y for _x, y in brow)
        if y >= top - 1: y = top - 2
        for bx in (x, x + 1): px[bx, y] = _rgb(BROW[who]) + (255,)
    return f


def shoulder(f, who):
    if who not in JACKET: return f
    f = f.copy(); px = f.load(); box = f.getbbox()
    if not box: return f
    mine = lambda x, y: _near(px[x, y], JACKET[who], 12)
    top = next((y for y in range(box[1] + 8, min(box[1] + 24, f.height - 8)) if sum(mine(x, y) for x in range(box[0], box[2])) >= 7), None)
    if top is None: return f
    left = lambda y: next((x for x in range(box[0], box[2]) if px[x, y][3] >= 128), None)
    edge = min(left(y) for y in range(top + 4, top + 7))
    for k, d in enumerate(BARE if left(top + 2) == edge else SLOPE):
        x = left(top + k)
        if x is None or x >= edge + d or not mine(x, top + k): continue
        px[x, top + k] = (0, 0, 0, 0)                                        # (a pixel a row, never more: a fraction)
        if mine(x + 1, top + k): px[x + 1, top + k] = _rgb(JACKET[who][0]) + (255,)
    return f


def better(f, who, strip=''):
    f = eyes(f, who)
    return f if 'crouch' in strip else shoulder(f, who)                      # (bent over, the back slopes already)

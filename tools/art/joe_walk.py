"""JOE'S WALK (hand-posed, not a rig): the standing grid with ONLY the legs re-posed per frame (rows 34-45) and the head/torso/hem dropped 1 px on the two 'down' frames. Body, coat, hair, face and hands are the base's own pixels.
Eight frames, left-foot-first then right: contact, down, passing, up (x2). Writes assets/players/joe_v2/walk.png (cells, 8 x 108), walk_native.png, walk_preview.gif (x6 on grey), walk.json."""
import os, sys, json
from PIL import Image
import joe_clean as J
import joe_sheet as S

TOP = 34      # first leg row; rows 32-33 are the pelvis and stay as drawn
FOOT = 44     # the two boot rows


def leg_rows(kind, dx, lift):
    """Rows 34..45 for one leg as {row: (col_start, text)}; kind 'A' (near leg, cols 5-7, toe at 3) or 'B' (cols 11-13)."""
    x0 = 5 if kind == 'A' else 11
    body_end = FOOT - 1 - lift                         # last shaft row
    out = {}
    span = max(1, body_end - TOP + 1)
    for r in range(TOP, body_end + 1):
        sh = int(round(dx * (r - TOP + 1) / (span + 1)))
        out[r] = (x0 + sh, 'fdd')
    sh = dx
    fx = x0 - 2 + sh if kind == 'A' else x0 + sh - 1
    t1, t2 = ('lllll', 'llll') if kind == 'A' else ('lll', 'lll')
    out[FOOT - lift] = (fx, t1)
    out[FOOT + 1 - lift] = (fx, t2)
    return out


def pose(base, a, b, bob):
    rows = S.sink(base, 1) if bob else list(base)
    g = [list(r) for r in rows]
    for r in range(TOP, len(g)):
        g[r] = ['.'] * len(g[0])
    for kind, (dx, lift) in (('B', b), ('A', a)):         # the near leg (A) is drawn last
        for r, (c, txt) in leg_rows(kind, dx, lift).items():
            for i, ch in enumerate(txt):
                if 0 <= c + i < len(g[r]):
                    g[r][c + i] = ch
    return [''.join(r) for r in g]


def walk_grids():
    base = J.refined()
    #            leg A (dx, lift)  leg B (dx, lift)  bob
    seq = [((-2, 0), (2, 0), True),      # contact: A reaches forward (left), B trails
           ((-1, 0), (1, 1), True),      # down: weight on A, B's heel lifts
           ((0, 0), (-1, 2), False),     # passing: B swings through
           ((1, 0), (-2, 1), False),     # up: A pushes back, B reaches
           ((2, 0), (-2, 0), True),      # contact, other foot
           ((1, 1), (-1, 0), True),
           ((-1, 2), (0, 0), False),
           ((-2, 1), (1, 0), False)]
    return [pose(base, a, b, bob) for a, b, bob in seq]


def write(palette='portrait'):
    J.use_palette(palette)
    grids = walk_grids()
    nat = [S.flip(S.native(g)) for g in grids]
    cells = [S.to_cell(n) for n in nat]
    w, h = nat[0].size
    S.strip(nat, w, h).save(os.path.join(S.OUT, 'walk_native.png'))
    S.strip(cells, S.CELL, S.CELL).save(os.path.join(S.OUT, 'walk.png'))
    fr = []
    for n in nat:
        bg = Image.new('RGBA', (w + 8, h + 4), (122, 122, 122, 255))
        bg.alpha_composite(n, (4, 2))
        fr.append(bg.resize(((w + 8) * 8, (h + 4) * 8), Image.NEAREST).convert('P', palette=Image.ADAPTIVE))
    fr[0].save(os.path.join(S.OUT, 'walk_preview.gif'), save_all=True, append_images=fr[1:], duration=100, loop=0, disposal=2)
    json.dump({'frames': 8, 'cell': [S.CELL, S.CELL], 'fps': 10, 'facing': 'right'}, open(os.path.join(S.OUT, 'walk.json'), 'w'))
    return len(cells)


if __name__ == '__main__':
    print(write(sys.argv[1] if len(sys.argv) > 1 else 'portrait'), 'walk frames')

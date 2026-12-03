"""JOE'S WALK (hand-posed, not a rig): the standing grid with ONLY the legs re-posed per frame (rows 34-45) and the head/torso/hem dropped 1 px on the two 'down' frames. Body, coat, hair, face and hands are the base's own pixels.
Eight frames, left-foot-first then right: contact, down, passing, up (x2). Writes assets/players/joe_v2/walk.png (cells, 8 x 108), walk_native.png, walk_preview.gif (x6 on grey), walk.json."""
import os, sys, json
from PIL import Image
import joe_clean as J
import joe_sheet as S

TOP = 34      # first leg row; rows 32-33 are the pelvis and stay as drawn
FOOT = 44     # the two boot rows


# per-row x offsets (rows 34..43; negative = forward = left) and how far the leg is lifted. A real knee: the swinging leg's thigh goes forward, the shin comes back under it.
REACH = ([0, 0, -1, -1, -1, -1, -2, -2, -2, -2], 0)       # heel strike, leg straight out in front
FWD = ([0, 0, 0, -1, -1, -1, -1, -1, -1, -1], 0)          # weight taking over, a little ahead
MID = ([0] * 10, 0)                                        # standing straight under the hip
PUSH = ([0, 0, 0, 0, 1, 1, 1, 1, 1, 1], 1)                # pushing off behind, heel rising
TRAIL = ([0, 0, 0, 1, 1, 1, 2, 2, 2, 2], 0)               # trailing, toe still down
SWING = ([0, -1, -2, -2, -2, -2, -1, -1, 0, 0], 2)         # passing: knee forward, foot tucked up under it
SWREACH = ([0, -1, -1, -1, -2, -2, -2, -2, -2, -2], 1)    # swinging out to the next heel strike


def leg_rows(kind, pose_, _unused=None):
    """Rows 34..45 for one leg: {row: (col_start, text)}; 'A' = near leg (cols 5-7, toe at the left), 'B' = far leg (cols 11-13). The foot hangs from the shaft's LAST row, so it can never float off it."""
    offs, lift = pose_
    x0 = 5 if kind == 'A' else 11
    last = FOOT - 1 - lift
    out = {}
    for r in range(TOP, last + 1):
        out[r] = (x0 + offs[r - TOP], 'fdd')
    ox = offs[last - TOP]
    fx = x0 + ox - 2 if kind == 'A' else x0 + ox - 1
    t1, t2 = ('lllll', 'llll') if kind == 'A' else ('lll', 'lll')
    out[last + 1] = (fx, t1)
    out[last + 2] = (fx, t2)
    return out


def pose(base, a, b, bob):
    rows = S.sink(base, 1) if bob else list(base)
    g = [list(r) for r in rows]
    for r in range(TOP, len(g)):
        g[r] = ['.'] * len(g[0])
    for kind, lp in (('B', b), ('A', a)):                  # the near leg (A) is drawn last
        for r, (c, txt) in leg_rows(kind, lp).items():
            for i, ch in enumerate(txt):
                if 0 <= c + i < len(g[r]):
                    g[r][c + i] = ch
    return [''.join(r) for r in g]


def walk_grids():
    base = J.refined()
    #            leg A (dx, lift)  leg B (dx, lift)  bob
    seq = [(REACH, TRAIL, True),            # contact: the near leg's heel strikes, the far leg trails
           (FWD, PUSH, True),               # down: weight over the near leg, the far heel rising
           (MID, SWING, False),             # passing: the far knee swings through
           (PUSH, SWREACH, False),          # up: near leg pushes off, the far leg reaches
           (TRAIL, REACH, True),            # contact, other foot
           (PUSH, FWD, True),
           (SWING, MID, False),
           (SWREACH, PUSH, False)]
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

"""OPENABLE FURNITURE (owner round 34 — "in This War of Mine, when you search a piece of furniture, many
pieces of furniture change appearance when you're done. The drawer opens, a door swings open").

The module art is baked, so an "opened" look is a PATCH: a small sprite sheet laid over the art once
the node on that furniture has been searched. For every opening in OPENINGS this tool reads the FINAL
module PNG (run 1, and the aged _r2 / _r3 looks, so a patch always matches the art it sits on), draws
the furniture with its drawer pulled out / door swung open in TRUE perspective, and writes

    assets/rooms/open/<art>__<anchor>[_r2|_r3].png   FRAMES frames side by side (the opening animation;
                                                      the last frame is the rest state)
    assets/rooms/open/open_meta.json                 {art: {anchor: {x, y, w, h, frames, kind}}}

KINDS (round 45c — every one plays the moment the player PRESSES interact on the node, scripts/interactable.gd on_search_begin):
    drawer      pulled out toward the camera, its open top and side shown          door_h     a hinged door swung open on its edge
    door_drop   an oven-style door lowered on its bottom hinge                     lid        a lid lifted on its back hinge
    topple      a small standing thing (glass, jar, candlestick) tips over         shift      a small thing shoved / slid / knocked off
    screen_off  a screen collapses to a line, a dot, dead glass                    look       the room draws the thing open itself (pixlib.swap: a lid, a packed box)
`sound` = what it sounds like when that is not what it is drawn as (scripts/node_reaction.gd KIND_SOUNDS; `shift` = its material's own sound, `arm` = none but the needle's).

Only pixels that CHANGE are opaque, so the patch sits on the art like a decal. scripts/open_furniture.gd
plays it when loot_ui marks the anchor searched (and shows the last frame for one already searched).

Geometry. The room is drawn from a camera at the ceiling line (art y 0) over the room's middle (x 160):
a point drawn at (X, Y) on a piece's FRONT plane that is E px nearer the camera lands at
(160 + (X-160)*s, Y*s), s = (BASE+E)/BASE (pixlib.pp, relative to the front plane). A hinged door, a
drop-down oven door and a drawer front are all flat rectangles moved through that map; each is warped
by the homography of its four projected corners (warp()), so a door foreshortens, grows toward the
camera and is seen from the side it really is — no hand-drawn quads (the fridge door's old failure).

Run:  python3 tools/art/openables.py            (build_all.py does NOT call it: it reads the finished art,
                                                 so run it AFTER build_all.py)
      python3 tools/art/openables.py --preview  (also writes docs/art_reference/open_furniture.png)
"""
import json
import math
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE_ = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE_)
import wardrobe_inside  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
ROOMS = os.path.join(ROOT, 'assets', 'rooms')
OUT = os.path.join(ROOMS, 'open')
VPX = 160.0                    # the DESIGN canvas's vanishing point (docs/MODULE_WIDTH.md): every spec below is authored on the 320 px design canvas
import pixlib as PX  # noqa: E402
PAD = PX.PAD                   # a module is the central 240 columns; the art is padded back to 320 for the maths and cropped again
W_DESIGN = PX.W
H_DESIGN = PX.H
FRAMES = 3                     # opening animation frames; the last is the rest state
RUN_SUFFIX = {1: '', 2: '_r2', 3: '_r3'}


def P(X, Y, E, base):
    """Front-plane point (X, Y) brought E px nearer the camera -> art coords."""
    s = (base + E) / float(base)
    return (VPX + (X - VPX) * s, Y * s)


# --- warping ---------------------------------------------------------------------------------------
def _homography(src, dst):
    a, b = [], []
    for (x, y), (u, v) in zip(src, dst):
        a.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); b.append(u)
        a.append([0, 0, 0, x, y, 1, -v * x, -v * y]); b.append(v)
    h = np.linalg.solve(np.array(a, float), np.array(b, float))
    return np.append(h, 1.0).reshape(3, 3)


def warp(canvas, src, quad, soft=False):
    """Paste `src` (a PIL RGBA image) onto `canvas` as the quad (TL, TR, BR, BL) of art coords —
    nearest-neighbour through the inverse homography, so it stays pixel art and never leaves holes.
    `soft`: a face squeezed to a third of its width takes the mean of what falls in each pixel (a door swung nearly edge-on: nearest-neighbour dropped and doubled its lines into dots)."""
    w, h = src.size
    H = _homography([(0, 0), (w, 0), (w, h), (0, h)], quad)
    Hi = np.linalg.inv(H)
    xs = [p[0] for p in quad]; ys = [p[1] for p in quad]
    x0, x1 = int(math.floor(min(xs))), int(math.ceil(max(xs)))
    y0, y1 = int(math.floor(min(ys))), int(math.ceil(max(ys)))
    sp = src.load()
    cp = canvas.load()
    for y in range(max(0, y0), min(canvas.height, y1 + 1)):
        for x in range(max(0, x0), min(canvas.width, x1 + 1)):
            if soft:
                got = []
                for (sx, sy) in _SUBS:
                    u, v, q = Hi @ np.array([x + sx, y + sy, 1.0])
                    u, v = u / q, v / q
                    if 0 <= u < w and 0 <= v < h:
                        got.append(sp[int(u), int(v)])
                if len(got) >= 8:
                    cp[x, y] = tuple(int(round(sum(g[i] for g in got) / float(len(got)))) for i in range(3)) + (255,)
                continue
            u, v, q = Hi @ np.array([x + 0.5, y + 0.5, 1.0])
            u, v = u / q, v / q
            if 0 <= u < w and 0 <= v < h:
                px = sp[int(u), int(v)]
                if px[3]:
                    cp[x, y] = px[:3] + (255,)


_SUBS = [((i + 0.5) / 4.0, (j + 0.5) / 4.0) for j in range(4) for i in range(4)]


def shade(c, k):
    return tuple(max(0, min(255, int(round(v * k)))) for v in c[:3]) + (255,)


def darken(cp, x, y, k):
    """A shadow on one pixel: what is there, darker - or, on the clear ground round a furniture sprite, the shadow itself."""
    c_ = cp[x, y]
    cp[x, y] = tuple(int(v * k) for v in c_[:3]) + (255,) if c_[3] == 255 else (0, 0, 0, min(150, c_[3] + int(255 * (1.0 - k))))


def mean_colour(img, rect):
    x0, y0, x1, y1 = rect
    px = [img.getpixel((x, y)) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1) if img.getpixel((x, y))[3]]
    if not px:
        return (90, 70, 50, 255)
    return tuple(int(sum(p[i] for p in px) / len(px)) for i in range(3)) + (255,)


def poly(canvas, pts, col):
    ImageDraw.Draw(canvas).polygon([(round(x), round(y)) for (x, y) in pts], fill=col)


def line(canvas, a, b, col):
    ImageDraw.Draw(canvas).line([(round(a[0]), round(a[1])), (round(b[0]), round(b[1]))], fill=col)


def rect_fill(canvas, x0, y0, x1, y1, col):
    ImageDraw.Draw(canvas).rectangle([x0, y0, x1, y1], fill=col)


# --- interiors ---------------------------------------------------------------------------------------
def _wardrobe_interior(canvas, rect, body):
    """The inside of a wardrobe (tools/art/wardrobe_inside.py - shared with the planned wardrobe piece)."""
    px = canvas.load()
    x0, y0, x1, y1 = rect

    def put(x, y, col):
        if 0 <= x < canvas.width and 0 <= y < canvas.height:
            px[x, y] = col
    wardrobe_inside.draw(put, rect, body)


LOOK = [1]                                                        # which of the three looks is being drawn (build_one): what is inside ages with the furniture it is in


def _drawn(canvas, fn):
    """Draw `fn` with the rooms' own kit (a pixlib canvas) over a PIL picture - an open cupboard here holds the same tins, plates and bleach as the cupboard that stands open in the room (props3d)."""
    cv = PX.Canvas(w=canvas.width, h=canvas.height, bg=(0, 0, 0, 0), seed=11)
    fn(cv)
    img = cv.img
    if LOOK[0] > 1:
        k = PX.DECAY[LOOK[0]]['furn']
        r, g, b_, a_ = img.split()
        img = Image.merge('RGBA', [ch.point(lambda v: int(v * k)) for ch in (r, g, b_)] + [a_])
    canvas.alpha_composite(img)


def fill_cavity(canvas, rect, kind, body):
    """The dark / lit space a door or an oven front hides. `body` = the furniture's own mean colour."""
    import props3d as P3
    import propkit as K
    x0, y0, x1, y1 = rect
    if kind == 'fridge':
        _drawn(canvas, lambda c: P3.fridge_inside(c, x0, y0, x1, y1))
        return
    if kind == 'oven':                                             # the oven: a black box, its side walls and floor just catching the light, two wire racks, a roasting tin on the lower one
        def oven(c):
            for y in range(y0, y1 + 1):
                c.hline(x0, x1, y, shade((40, 35, 33), 0.62 + 0.55 * (y - y0) / float(max(1, y1 - y0))))
            c.vline(x0, y0, y1, (24, 21, 20)); c.vline(x1, y0 + 1, y1, (62, 56, 52)); c.hline(x0, x1, y0, (16, 14, 14))
            h = y1 - y0
            for (k, f) in enumerate((0.36, 0.72)):
                y = y0 + int(round(h * f))
                for x in range(x0 + 1, x1):
                    c.put(x, y, (134, 128, 122) if (x - x0) % 3 else (92, 87, 83))
                c.hline(x0 + 1, x1 - 1, y + 1, (22, 19, 18))
                if k and h >= 13 and x1 - x0 >= 14:
                    a, b_ = x0 + 4, x1 - 5
                    c.hline(a, b_, y - 3, (126, 122, 118)); c.hline(a + 1, b_ - 1, y - 2, (54, 50, 48)); c.hline(a + 1, b_ - 1, y - 1, (84, 80, 77))
        _drawn(canvas, oven)
        return
    if kind == 'lit':                                              # a microwave: its lamp on, pale enamel walls, the glass plate and a covered bowl on it
        def lit(c):
            for y in range(y0, y1 + 1):
                c.hline(x0, x1, y, shade((232, 220, 176), 1.0 - 0.16 * (y - y0) / float(max(1, y1 - y0))))
            c.hline(x0, x1, y0, (186, 172, 130)); c.vline(x0, y0, y1, (246, 238, 204)); c.vline(x1, y0, y1, (176, 162, 122))
            c.hline(x0 + 1, x1 - 1, y1, (164, 150, 112))
            for k in range(3):
                c.put(x1 - 2, y0 + 3 + 2 * k, (150, 136, 100))
            mx = (x0 + x1) // 2
            c.hline(mx - 5, mx + 5, y1 - 1, (150, 176, 176)); c.hline(mx - 4, mx + 4, y1 - 2, (214, 232, 228))
            K.frustum(c, mx + 0.5, y1 - 6, y1 - 2, 3.6, 2.4, (92, 124, 160), ry_t=1.0, ry_b=0.6, inner=(196, 120, 60), rim=(150, 178, 206))
        _drawn(canvas, lit)
        return
    if kind == 'wardrobe':
        _wardrobe_interior(canvas, rect, body)
        return
    if kind == 'basin':                                            # under a bathroom basin
        _drawn(canvas, lambda c: P3.under_basin(c, x0, y0, x1, y1, shade(body, 0.80)))
        return
    if kind in ('clock', 'clock_case'):                                            # a tall clock's case: the weights and the pendulum hanging in the dark
        case_only = kind == 'clock_case'                                 # (the laid-out clock's pendulum is a live detail, swinging in front of this)

        def clock(c):
            for y in range(y0, y1 + 1):
                c.hline(x0, x1, y, shade(body, 0.16 + 0.10 * (y - y0) / float(max(1, y1 - y0))))
            c.vline(x1, y0, y1, shade(body, 0.36)); c.hline(x0, x1, y0, shade(body, 0.10))
            mx = (x0 + x1) // 2
            for (dx, n) in ((-3, 0.42), (3, 0.56)):
                e = y0 + int((y1 - y0) * n)
                if x0 < mx + dx < x1:
                    c.vline(mx + dx, y0 + 1, e - 7, (112, 96, 60))
                    for y in range(e - 6, e + 1):
                        c.put(mx + dx - 1, y, (226, 194, 112)); c.put(mx + dx, y, (176, 142, 66)); c.put(mx + dx + 1, y, (110, 84, 36))
            if not case_only:
                c.vline(mx, y0 + 1, y1 - 7, (206, 176, 104))
                K.sphere(c, mx + 0.5, y1 - 5.5, 2.6, 2.6, (206, 168, 82), gloss=True)
        _drawn(canvas, clock)
        return
    if kind == 'plates':                                           # a china cabinet: plates stood along the back of each shelf, cups in front of the last
        def china(c):
            for y in range(y0, y1 + 1):
                c.hline(x0, x1, y, shade(body, 0.24 if y > y0 + 1 else 0.12))
            c.vline(x0, y0, y1, shade(body, 0.14)); c.vline(x1, y0, y1, shade(body, 0.34))
            n = max(1, (y1 - y0 + 1) // 12)
            for k in range(n):
                y = y0 + (y1 - y0 + 1) * (k + 1) // n - 1
                d = min(9, (y1 - y0 + 1) // n - 3)
                d -= 1 - d % 2
                x = x0 + 1 + d // 2
                while x + d // 2 <= x1 - 1:
                    P3.plate_up(c, x, y - 1, d)
                    x += d + 1
                P3.shelf_board(c, x0, x1, y, shade(body, 0.72))
        _drawn(canvas, china)
        return
    shelves = 0 if y1 - y0 < 13 else 1 if y1 - y0 < 30 else 2     # a cupboard: the body's own wood in shadow, food on its boards ('linen' = towels and sheets)
    if kind == 'linen':
        def linen(c):
            for y in range(y0, y1 + 1):
                c.hline(x0, x1, y, shade(body, 0.40 if y > y0 + 1 else 0.24))
            c.vline(x0, y0, y1, shade(body, 0.28)); c.vline(x1, y0, y1, shade(body, 0.54))
            h = (y1 + 1 - y0) / float(shelves + 1)
            cols = [(127, 156, 180), (216, 207, 184), (184, 112, 122), (150, 164, 130)]
            for k in range(shelves + 1):
                y = y0 + int(round(h * (k + 1)))
                for i in range(max(1, int((h - 4) // 3))):
                    P3.towel_folded(c, x0 + 2, x1 - 2 - (i % 2), y - 1 - 3 * i, cols[(i + k) % 4] + (255,))
                if k < shelves:
                    P3.shelf_board(c, x0, x1, y, shade(body, 0.86))
        _drawn(canvas, linen)
        return
    _drawn(canvas, lambda c: P3.cupboard(c, x0, y0, x1, y1, shade(body, 0.24), shade(body, 0.74), shelves=shelves, seed=x0 + y0))


# --- the three motions -------------------------------------------------------------------------------
def draw_drawer(canvas, base_img, rect, f, depth, base, holds='linen', side_col=None):
    """A drawer pulled out `depth*f` px toward the camera: its front warped nearer (bigger, lower), the box's open top (we look down on what it `holds`) and the side that faces the room's middle."""
    x0, y0, x1, y1 = rect
    X0, X1, Y0, Y1 = float(x0), float(x1 + 1), float(y0), float(y1 + 1)
    k = depth * f
    body = mean_colour(base_img, rect)
    face = base_img.crop((x0, y0, x1 + 1, y1 + 1))
    # the gap the drawer left: dark, so a rounding sliver of the old front never shows through
    rect_fill(canvas, x0, y0, x1, y1, shade(body, 0.16))
    y_lo = Y1 - 1.0                                                 # (the box is a little shallower than its front)
    sx = X1 - 1.0 if X1 <= VPX else X0 if X0 >= VPX else None       # left of the middle its RIGHT side shows, right of it the left one, across the middle neither
    if sx is not None:
        side_q = [P(sx, Y0, 0, base), P(sx, Y0, k, base), P(sx, y_lo, k, base), P(sx, y_lo, 0, base)]
        poly(canvas, side_q, shade(side_col or body, 0.58))
        line(canvas, side_q[0], side_q[1], shade(side_col or body, 0.92))
    top_q = [P(X0, Y0, 0, base), P(X1, Y0, 0, base), P(X1, Y0, k, base), P(X0, Y0, k, base)]
    poly(canvas, [top_q[0], P(X1 - 1.0, Y0, 0, base), P(X1 - 1.0, Y0, k, base), top_q[3]], shade(body, 0.20))      # the inside of the box
    d = int(round(top_q[3][1] - top_q[0][1]))
    if d >= 3:
        full = max(4, int(round(P(X0, Y0, depth, base)[1] - Y0)))
        import props3d
        inside = props3d.drawer_inside(x1 - x0 + 1, full, holds, body, seed=x0)
        if LOOK[0] > 1:
            q = PX.DECAY[LOOK[0]]['furn']
            r_, g_, b_, a_ = inside.split()
            inside = Image.merge('RGBA', [ch.point(lambda v: int(v * q)) for ch in (r_, g_, b_)] + [a_])
        warp(canvas, inside.crop((0, full - d, inside.width, full)), top_q)      # (what is at the front of it comes out first)
    line(canvas, top_q[0], (top_q[1][0] - 1, top_q[1][1]), shade(body, 0.10))      # the carcass's own shade over the back of it
    quad = [P(X0, Y0, k, base), P(X1, Y0, k, base), P(X1, Y1, k, base), P(X0, Y1, k, base)]
    warp(canvas, face, quad)
    a, b = quad[0], quad[1]                                         # the top edge of the front, seen from above
    line(canvas, (a[0] + 0.5, a[1]), (b[0] - 1.0, b[1]), shade(body, 1.22))
    cp = canvas.load()
    yy = int(round(quad[3][1])) + 1                                 # its shade on what is below it
    for (dy, q) in ((0, 0.52), (1, 0.74)):
        if yy + dy < canvas.height:
            for x in range(max(0, int(round(quad[3][0])) + 1), min(canvas.width, int(round(quad[2][0])))):
                darken(cp, x, yy + dy, q)


# A swung door comes this much of its width out into the room. (The whole width, as the room's own scale has it, brought a fridge's door down into the lane the player walks: the floor is drawn
# deeper than it is wide.)
DOOR_OUT = 0.6


def angle_for(rect, hinge, base, swing):
    """How far a door must be swung to be seen `swing` of its width across at rest: 0.3 = its front, narrowed to a third at its hinge; -0.3 = right round, its inner side showing beyond the hinge.
    (A door hung on the side away from the middle of the room gets there at 35 degrees, one hung on the near side only at 110: the room's own perspective.)"""
    x0, _y0, x1, _y1 = rect
    w = float(x1 + 1 - x0)
    for a in range(10, 151):
        r = math.radians(a)
        if hinge == 'l':
            d = P(x0 + w * math.cos(r), 0, w * math.sin(r) * DOOR_OUT, base)[0] - x0
        else:
            d = (x1 + 1) - P(x1 + 1 - w * math.cos(r), 0, w * math.sin(r) * DOOR_OUT, base)[0]
        if d <= swing * w:
            return a
    return 150


def door_inside(w, h, body, cavity, hinge):
    """The inner side of a door, `w` x `h`, its hinge edge on the left for a door hung on the left: a ledge all round a sunk panel in the body's own wood; a fridge's is a white liner with bottles and
    eggs in its racks; an oven's is black enamel."""
    def draw(c):
        import props3d as P3
        x1, y1 = w - 1, h - 1
        if cavity == 'fridge':
            c.rect(0, 0, x1, y1, (206, 216, 214)); c.rect(1, 1, x1 - 1, y1 - 1, (232, 238, 236))
            for (k, y) in enumerate(range(h // 3, h + h // 6, max(9, h // 3))):
                y = min(y, y1 - 2)
                if w >= 9:
                    P3.bottle(c, 3 + w // 6, y, ((90, 130, 90), (196, 84, 66), (232, 226, 206))[k % 3] + (255,), h=min(9, h // 4), r=1.4, shadow=False)
                    P3.packet(c, w // 2, y, max(3, w // 4), min(7, h // 5), ((232, 224, 200), (96, 130, 170), (226, 196, 88))[k % 3] + (255,))
                c.hline(1, x1 - 1, y, (150, 164, 164)); c.hline(1, x1 - 1, y + 1, (246, 250, 248))
        else:
            wood = (58, 54, 52) if cavity == 'oven' else shade(body, 0.70)
            c.rect(0, 0, x1, y1, wood)
            c.hline(0, x1, 0, shade(wood, 1.24)); c.hline(0, x1, y1, shade(wood, 0.62))
            if w >= 7 and h >= 9:
                m = 2 if w < 14 else 3
                c.rect(m, m, x1 - m, y1 - m, shade(wood, 0.84))
                c.hline(m, x1 - m, m, shade(wood, 0.58)); c.vline(m, m, y1 - m, shade(wood, 0.66))
                c.hline(m, x1 - m, y1 - m, shade(wood, 1.20)); c.vline(x1 - m, m, y1 - m, shade(wood, 1.10))
            for y in (h // 5, h - 1 - h // 5):                     # the hinges
                c.vline(0, y - 1, y + 1, (150, 140, 110))
    cv = PX.Canvas(w=w, h=h, bg=(0, 0, 0, 0), seed=3)
    draw(cv)
    img = cv.img
    if LOOK[0] > 1:
        k = PX.DECAY[LOOK[0]]['furn']
        r_, g_, b_, a_ = img.split()
        img = Image.merge('RGBA', [ch.point(lambda v: int(v * k)) for ch in (r_, g_, b_)] + [a_])
    return img if hinge == 'l' else img.transpose(Image.FLIP_LEFT_RIGHT)


def draw_door_h(canvas, base_img, rect, f, max_angle, base, hinge='l', cavity='dark'):
    """A hinged door swung `max_angle*f` degrees toward the camera about its left / right edge. While it is still short of edge-on to us we see its front; once it has gone past, its inner side."""
    x0, y0, x1, y1 = rect
    X0, X1, Y0, Y1 = float(x0), float(x1 + 1), float(y0), float(y1 + 1)
    w = X1 - X0
    body = mean_colour(base_img, rect)
    face = base_img.crop((x0, y0, x1 + 1, y1 + 1))
    fill_cavity(canvas, (x0, y0, x1, y1), cavity, body)
    ang = math.radians(max_angle * f)
    e = w * math.sin(ang) * DOOR_OUT
    dx = w * math.cos(ang)
    if hinge == 'l':
        fx = X0 + dx
        quad = [P(X0, Y0, 0, base), P(fx, Y0, e, base), P(fx, Y1, e, base), P(X0, Y1, 0, base)]
    else:
        fx = X1 - dx
        quad = [P(fx, Y0, e, base), P(X1, Y0, 0, base), P(X1, Y1, 0, base), P(fx, Y1, e, base)]
    if quad[1][0] < quad[0][0]:                                      # past edge-on: its inner side
        face = door_inside(int(w), int(Y1 - Y0), body, cavity, hinge)
    warp(canvas, face, quad, soft=abs(quad[1][0] - quad[0][0]) < 0.72 * w)
    free = quad[1] if hinge == 'l' else quad[0]                      # the door's edge: its thickness, lit
    freeb = quad[2] if hinge == 'l' else quad[3]
    line(canvas, free, (freeb[0], freeb[1] - 1), shade(body, 0.46))
    cp = canvas.load()                                               # its shade on the floor under its free corner
    ya, yb = sorted((int(round(quad[3][1])), int(round(quad[2][1]))))
    if yb >= 100:
        xa, xb = sorted((quad[3][0], quad[2][0]))
        for x in range(int(round(xa)), int(round(xb)) + 1):
            t = (x - quad[3][0]) / (quad[2][0] - quad[3][0]) if abs(quad[2][0] - quad[3][0]) > 0.5 else 1.0
            y = int(round(quad[3][1] + (quad[2][1] - quad[3][1]) * t))
            for (dy, q) in ((0, 0.62), (1, 0.80)):
                if 100 <= y + dy < canvas.height and 0 <= x < canvas.width:
                    darken(cp, x, y + dy, q)


def draw_door_drop(canvas, base_img, rect, f, max_angle, base, cavity='oven'):
    """A drop-down door (an oven) hinged on its bottom edge, lowered `max_angle*f` degrees from upright."""
    x0, y0, x1, y1 = rect
    X0, X1, Y0, Y1 = float(x0), float(x1 + 1), float(y0), float(y1 + 1)
    h = Y1 - Y0
    body = mean_colour(base_img, rect)
    face = base_img.crop((x0, y0, x1 + 1, y1 + 1))
    fill_cavity(canvas, (x0 + 1, y0, x1 - 1, y1), cavity, body)
    ang = math.radians(max_angle * f)
    top_y = Y1 - h * math.cos(ang)
    e = h * math.sin(ang)
    quad = [P(X0, top_y, e, base), P(X1, top_y, e, base), P(X1, Y1, 0, base), P(X0, Y1, 0, base)]
    # the front's own frame stays; only what the door covered is replaced
    warp(canvas, face, quad)
    line(canvas, quad[0], quad[1], shade(body, 0.5))


# --- things that move without opening (owner round 45c: "search a table and a glass falls over… search a computer and the screen turns off") ---
def _dist(a, b):
    return math.sqrt(sum((a[i] - b[i]) ** 2 for i in range(3)))


def _aged(col, x, y, base_img, ref, mask, reach=30):
    """`col`, a colour of the first look at (x, y), as that spot's later look shows it: the wall, the wood and the floor each age by their own amount, so it is read off the nearest pixel that had the same
    colour on the first look (else off the object's own)."""
    bp, rp = base_img.load(), ref.load()
    best = (x, y)
    for d in range(1, reach):
        hit = None
        for (sx, sy) in ((x - d, y), (x + d, y), (x, y - d), (x, y + d)):
            if 0 <= sx < base_img.width and 0 <= sy < base_img.height and (sx, sy) not in mask and rp[sx, sy][3] and _dist(rp[sx, sy], col) <= 20:
                hit = (sx, sy)
                break
        if hit:
            best = hit
            break
    a, b = bp[best], rp[best]
    return tuple(max(0, min(255, int(round(col[i] * (min(1.25, a[i] / float(b[i])) if b[i] else 1.0))))) for i in range(3))


def _vacate(canvas, base_img, spec, ref):
    """The object's pixels {(x, y): colour}, taken off the picture: where it stood we see what the room had drawn behind it (pixlib.part)."""
    bp, cp = base_img.load(), canvas.load()
    mask = {q: bp[q] for q in spec['seen']}
    for (x, y) in mask:
        col = spec['behind'][(x, y)]
        cp[x, y] = (col if ref is None else _aged(col, x, y, base_img, ref, mask)) + (255,)
    return mask


def _nearer(canvas, base_img, spec):
    """What was drawn after the object stands in front of it, and still does wherever it has gone."""
    bp, cp = base_img.load(), canvas.load()
    for q in spec.get('over', ()):
        cp[q] = bp[q]


def _paint_moved(canvas, mask, dx, dy, deg, pivot):
    """The object, turned `deg` degrees (clockwise on screen) about `pivot` and moved by (dx, dy). Sampled through the inverse transform
    with four sub-pixel taps (any hit paints), so a 1 px stick — a candlestick, a lamp's stem — stays one piece through a tilt instead of
    breaking into dots; at an exact multiple of 90 degrees the taps all agree and nothing grows."""
    if not mask:
        return
    th = math.radians(deg)
    c, s = math.cos(th), math.sin(th)
    px_, py_ = pivot
    xs = [p[0] for p in mask]; ys = [p[1] for p in mask]
    reach = int(math.ceil(max(max(xs) - min(xs), max(ys) - min(ys)) + 2))
    cp = canvas.load()
    taps = [(0.5, 0.5)] if abs(deg) % 90.0 < 1e-6 else [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)]
    for y in range(max(0, int(py_ + dy) - reach - 2), min(canvas.height, int(py_ + dy) + reach + 3)):
        for x in range(max(0, int(px_ + dx) - reach - 2), min(canvas.width, int(px_ + dx) + reach + 3)):
            hit = None
            for (tx, ty) in taps:
                ux, uy = (x + tx) - dx - px_, (y + ty) - dy - py_
                sx = ux * c + uy * s + px_                                # the inverse turn
                sy = -ux * s + uy * c + py_
                col = mask.get((int(math.floor(sx)), int(math.floor(sy))))
                if col is not None:
                    hit = col
                    break
            if hit is not None:
                cp[x, y] = hit[:3] + (255,)


def lying(mask, sign):
    """How far a thing tips before it lies still, and the corner it tips on: (degrees, (x, y)). It comes to rest on the next side of its outline that holds its weight: a tin on its side (90), a wine
    glass on its foot's rim and its bowl's, a candelabrum on its foot and an arm - less than a quarter turn. (Until round 59 everything turned 90 degrees about its box: the candelabrum lay with its
    foot in the air.) `sign`: 1 = it falls to the right."""
    pts = sorted({(sign * x, -y) for (px_, py_) in mask for x in (px_, px_ + 1) for y in (py_, py_ + 1)})       # y up, and the way it falls = +x
    hull = []
    for part in (pts, pts[::-1]):                                                             # the outline, anticlockwise
        side = []
        for q in part:
            while len(side) >= 2 and (side[-1][0] - side[-2][0]) * (q[1] - side[-2][1]) - (side[-1][1] - side[-2][1]) * (q[0] - side[-2][0]) <= 0:
                side.pop()
            side.append(q)
        hull += side[:-1]
    low = min(q[1] for q in hull)
    start = max((q for q in hull if q[1] == low), key=lambda q: q[0])
    k = hull.index(start)
    mx = sign * (sum(x for (x, _y) in mask) / float(len(mask)) + 0.5)
    my = -(sum(y for (_x, y) in mask) / float(len(mask)) + 0.5)
    for i in range(len(hull)):
        (ax, ay), (bx, by) = hull[(k + i) % len(hull)], hull[(k + i + 1) % len(hull)]
        size = math.hypot(bx - ax, by - ay)
        t = ((mx - ax) * (bx - ax) + (my - ay) * (by - ay)) / size
        if size >= 2.5 and 0.0 < t < size:
            return (math.degrees(math.atan2(by - ay, bx - ax)), (sign * start[0], -start[1]))
    return (90.0, (sign * start[0], -start[1]))


def draw_topple(canvas, base_img, spec, f, ref=None):
    """A small thing standing on a surface tips over (a glass, a jar, a candlestick) on the bottom corner it falls toward, its lowest point on the surface all the way down."""
    mask = _vacate(canvas, base_img, spec, ref)
    sign = 1.0 if spec.get('dir', 'r') == 'r' else -1.0
    rest, (px_, py_) = lying(mask, sign)
    turn = sign * rest * (f ** 1.6)
    s, c = math.sin(math.radians(turn)), math.cos(math.radians(turn))
    low = max((x - px_) * s + (y - py_) * c for (mx, my) in mask for x in (mx, mx + 1) for y in (my, my + 1))
    _paint_moved(canvas, mask, 0.0, -low, turn, (px_, py_))
    _nearer(canvas, base_img, spec)


def draw_shift(canvas, base_img, spec, f, idx, ref=None):
    """A small thing shoved, slid, dropped or SWUNG. Either one move over the animation - by (dx, dy), turned `deg`, with a `hump` that lifts it on the way (something knocked off a shelf) - or, with
    `path`, an explicit (dx, dy, deg) for every frame (a hanging garment swinging, a rocker rocking: the last entry is where it rests). `pivot` is what it turns about: its 'center', its 'top' (hung from
    a rail) or its 'bottom' (stood on the floor)."""
    mask = _vacate(canvas, base_img, spec, ref)
    xs = [p[0] for p in mask]; ys = [p[1] for p in mask]
    cx = (min(xs) + max(xs) + 1) / 2.0
    cy = {'top': float(min(ys)), 'bottom': float(max(ys) + 1)}.get(spec.get('pivot', 'center'), (min(ys) + max(ys) + 1) / 2.0)
    path = spec.get('path')
    if path:
        mdx, mdy, mdeg = path[max(0, min(idx, len(path) - 1))]
        _paint_moved(canvas, mask, round(mdx), round(mdy), mdeg, (cx, cy))
    else:
        lift = -spec.get('hump', 0.0) * 4.0 * f * (1.0 - f)
        _paint_moved(canvas, mask, round(spec.get('dx', 0) * f), round(spec.get('dy', 0) * f + lift), spec.get('deg', 0.0) * f, (cx, cy))
    _nearer(canvas, base_img, spec)


def draw_look(canvas, base_img, cells, ref=None):
    """The thing itself drawn open by the room (pixlib.swap), one frame of it."""
    cp = canvas.load()
    for (x, y), col in cells.items():
        cp[x, y] = (col if ref is None else _aged(col, x, y, base_img, ref, cells)) + (255,)


def draw_screen_off(canvas, base_img, rect, f, glass=(14, 18, 20)):
    """A screen going off, old-set style: the picture collapses to a bright band, a line, a dot — and sits dead (4 frames: f = .25 .5 .75 1)."""
    x0, y0, x1, y1 = rect
    w, h = x1 - x0 + 1, y1 - y0 + 1
    dark = tuple(glass) + (255,)
    rect_fill(canvas, x0, y0, x1, y1, dark)
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    if f <= 0.26:                                                    # the picture squashes toward the middle, over-bright
        face = base_img.crop((x0, y0, x1 + 1, y1 + 1))
        bh = max(2, int(round(h * 0.34)))
        sq = face.resize((w, bh), Image.NEAREST)
        sp = sq.load()
        for y in range(bh):
            for x in range(w):
                p = sp[x, y]
                sp[x, y] = tuple(min(255, int(p[i] + (255 - p[i]) * 0.45)) for i in range(3)) + (255,)
        canvas.paste(sq, (x0, int(round(cy - bh / 2.0))))
    elif f <= 0.51:                                                  # a thin white line
        yy = int(round(cy))
        rect_fill(canvas, x0, yy, x1, yy, (232, 244, 240, 255))
        if h > 5:
            rect_fill(canvas, x0 + w // 5, yy - 1, x1 - w // 5, yy - 1, (92, 120, 116, 255))
            rect_fill(canvas, x0 + w // 5, yy + 1, x1 - w // 5, yy + 1, (92, 120, 116, 255))
    elif f <= 0.76:                                                  # a dot that fades
        xx, yy = int(round(cx)), int(round(cy))
        rect_fill(canvas, xx - 1, yy, xx, yy, (226, 240, 236, 255))
        rect_fill(canvas, xx - 2, yy, xx - 2, yy, (70, 92, 90, 255))
        rect_fill(canvas, xx + 1, yy, xx + 1, yy, (70, 92, 90, 255))
    else:                                                            # dead glass: a faint diagonal sheen
        sheen = tuple(min(255, v + 16) for v in glass) + (255,)
        for y in range(h):
            for x in range(w):
                if 0 <= (x - y * 1.2 - w * 0.3) % (w * 0.9) < max(2, w * 0.12):
                    canvas.putpixel((x0 + x, y0 + y), sheen)


# --- the openings --------------------------------------------------------------------------------------
# art -> anchor -> HOW it opens. WHERE it is said by the drawing itself: the room names the front that opens (pixlib.opens), the thing that tips or slides (pixlib.part) or draws the thing open (pixlib.swap).
# (Round 59: every one of these carried a rectangle typed by hand off a finished picture, and a table of how far each had moved since. Half of them no longer lay on their furniture.)
#   drawer      depth = how far it comes out, holds = what is in it (props3d.drawer_inside)
#   door_h      hinge 'l' / 'r', cavity = what is behind it (fill_cavity), swing = how it is seen at rest (angle_for: 0.30 = its front, narrowed to a third; -0.30 = right round, its inner side)
#   door_drop   angle (an oven's)                              lid      drawn open by the room
#   topple      dir 'l' / 'r' (how far it turns is worked out from its shape: lying)                                  shift    dx, dy, deg, hump, or path + pivot
#   screen_off  glass = the colour of the dead glass
SCREEN = (14, 18, 20)
OPENINGS = {
    'bedroom': {
        'anchor_bedside': dict(kind='drawer', depth=9, base=105, holds='odds'),
        'anchor_floor_underbed': dict(kind='look', sound='drawer'),
        'anchor_wall_right_upper': dict(kind='door_h', base=104, hinge='l', cavity='wardrobe'),
        'anchor_wall_right_lower': dict(kind='drawer', depth=10, base=104, holds='clothes'),
    },
    'bedroom_b': {
        'anchor_bedroom_desk': dict(kind='screen_off', glass=SCREEN),
        'anchor_bedroom_desk_drawer': dict(kind='drawer', depth=9, base=108, holds='papers'),
        'anchor_floor_underbed': dict(kind='look', sound='drawer'),
    },
    'bedroom_c': {
        'anchor_bedroom_wardrobe': dict(kind='door_h', base=105, hinge='l', cavity='wardrobe'),
        'anchor_bedroom_pill_cabinet': dict(kind='drawer', depth=6, base=105, holds='medicine'),
        'anchor_bedroom_med_trolley': dict(kind='look', sound='lid'),                                # the first-aid box on its lower tray
    },
    'bedroom_d': {
        'anchor_bedroom_boxes': dict(kind='look', sound='lid'),
    },
    'bedroom_e': {
        'anchor_bedroom_dollhouse': dict(kind='topple', dir='r'),                                  # the tower of blocks beside the dolls' house, falling behind the rocking horse
        'anchor_bedroom_rocking_horse': dict(kind='shift', pivot='bottom', path=[(0, 0, 7), (0, 0, -6), (0, 0, 4), (0, 0, -2), (0, 0, 0)]),
        'anchor_bed_pillow': dict(kind='topple', dir='r'),
        'anchor_bedroom_small_wardrobe': dict(kind='door_h', swing=-0.30, base=105, hinge='r', cavity='wardrobe'),
    },
    'living_room': {
        'anchor_centre_coffeetable': dict(kind='topple', dir='l'),
    },
    'living_room_b': {
        'anchor_centre_sofaleft': dict(kind='look', sound='screen_off'),
    },
    'living_room_c': {
        'anchor_centre_sofaleft': dict(kind='screen_off', glass=(10, 11, 14)),
    },
    'living_room_d': {
        'anchor_living_tea_table': dict(kind='look', sound='lid'),
    },
    'dining_room': {
        'anchor_right_upperdrawers': dict(kind='drawer', depth=9, base=104, holds='cutlery'),
        'anchor_right_lowerdrawers': dict(kind='door_h', swing=-0.30, base=104, hinge='r', cavity='plates'),
    },
    'dining_room_b': {
        'anchor_right_lowerdrawers': dict(kind='drawer', depth=7, base=104, holds='linen'),
        'anchor_table_left': dict(kind='topple', dir='l'),                                        # the vase of tulips, across the plate
        'anchor_dining_record_player': dict(kind='look', sound='arm'),
    },
    'dining_room_c': {
        'anchor_dining_cabinet_cupboard': dict(kind='door_h', base=105, hinge='l', cavity='linen', strip=True),
        'anchor_dining_grandfather_clock': dict(kind='door_h', swing=-0.30, base=105, hinge='l', cavity='clock'),
        'anchor_dining_candelabra': dict(kind='topple', dir='l'),
        'anchor_right_upperdrawers': dict(kind='drawer', depth=7, base=104, holds='cutlery'),
    },
    'dining_room_e': {
        'anchor_table_left': dict(kind='topple', dir='r'),
        'anchor_right_upperdrawers': dict(kind='drawer', depth=4, base=104, holds='linen'),
    },
    'bathroom_b': {
        'anchor_bathroom_vanity': dict(kind='door_h', base=105, hinge='l', cavity='basin'),
        'anchor_bathroom_radio_stool': dict(kind='screen_off', glass=(24, 20, 16)),
    },
    'bathroom_c': {
        'anchor_bathroom_champagne': dict(kind='look', sound='shift'),
        'anchor_bathroom_towel_stand': dict(kind='shift', pivot='top', path=[(0, 0, 6), (0, 0, -5), (0, 0, 3), (0, 0, -2), (0, 0, 0)]),
    },
    'bathroom_e': {
        'anchor_bathroom_frosted_cabinet': dict(kind='door_h', swing=-0.30, base=104, hinge='r', cavity='linen'),
        'anchor_bathroom_hamper': dict(kind='look', sound='lid'),
    },
    'kitchen': {
        'anchor_centre_fridge': dict(kind='door_h', base=105, hinge='l', cavity='fridge'),
        'anchor_centre_oven': dict(kind='door_drop', angle=72, base=107),
    },
    'kitchen_b': {
        'anchor_centre_oven': dict(kind='door_drop', angle=70, base=107),
        'anchor_kitchen_formica_table': dict(kind='shift', sound='topple', dx=9, deg=32, hump=3),
        'anchor_kitchen_larder': dict(kind='topple', dir='l'),
    },
    'kitchen_c': {
        'anchor_centre_oven': dict(kind='door_h', swing=-0.30, base=106, hinge='r', cavity='oven'),
        'anchor_kitchen_dresser_drawer': dict(kind='drawer', depth=6, base=105, holds='linen'),
        'anchor_kitchen_pine_table': dict(kind='topple', dir='l'),
    },
    'kitchen_d': {
        'anchor_kitchen_microwave': dict(kind='door_h', swing=-0.30, base=104, hinge='l', cavity='lit'),
        'anchor_kitchen_pizza_boxes': dict(kind='look', sound='lid'),
    },
    'kitchen_e': {
        'anchor_centre_oven': dict(kind='door_drop', angle=70, base=107),
        'anchor_kitchen_bag_table': dict(kind='topple', dir='l'),
        'anchor_kitchen_buried_counter': dict(kind='topple', dir='r'),
        'anchor_kitchen_cat_tins': dict(kind='shift', dx=9, deg=180, hump=2.5),
    },
    'study': {
        'anchor_centre_desk': dict(kind='topple', dir='l'),
    },
    'study_b': {
        'anchor_centre_desk': dict(kind='screen_off', glass=SCREEN),
        'anchor_study_desk_drawer': dict(kind='drawer', depth=8, base=105, holds='files'),
    },
    'study_d': {
        'anchor_study_radio': dict(kind='screen_off', glass=(24, 20, 16)),                       # the tuning scale goes dark
        'anchor_study_handset': dict(kind='shift', pivot='bottom', path=[(0, 0, 8), (1, 0, -6), (2, 0, 3), (2, 0, 0)]),
    },
    'study_e': {
        'anchor_study_trestle': dict(kind='topple', dir='r'),
    },
}


DEFAULT_FRAMES = {'topple': 4, 'screen_off': 4, 'shift': 4}


def render(art_img, spec, f, ref=None):
    cv = art_img.copy()
    kind = spec['kind']
    if ('look' in spec) != (kind == 'look'):
        raise SystemExit('the table says %s, the drawing %s a look of its own (pixlib.swap)' % (kind, 'draws' if 'look' in spec else 'does not draw'))
    if kind == 'look':
        draw_look(cv, art_img, spec['look'][max(0, int(round(f * len(spec['look']))) - 1)], ref)
    elif kind == 'drawer':
        draw_drawer(cv, art_img, spec['rect'], f, spec['depth'], spec['base'], spec.get('holds', 'linen'))
    elif kind == 'door_h':
        hinge = spec.get('hinge', 'l')
        draw_door_h(cv, art_img, spec['rect'], f, angle_for(spec['rect'], hinge, spec['base'], spec.get('swing', 0.30)), spec['base'], hinge, spec.get('cavity', 'dark'))
    elif kind == 'door_drop':
        draw_door_drop(cv, art_img, spec['rect'], f, spec['angle'], spec['base'])
    elif kind == 'topple':
        draw_topple(cv, art_img, spec, f, ref)
    elif kind == 'shift':
        nfr = len(spec['path']) if spec.get('path') else int(spec.get('frames', DEFAULT_FRAMES['shift']))
        draw_shift(cv, art_img, spec, f, int(round(f * nfr)) - 1, ref)
    elif kind == 'screen_off':
        draw_screen_off(cv, art_img, spec['rect'], f, spec.get('glass', SCREEN))
    else:
        raise SystemExit('unknown opening kind %r' % kind)
    if 'rect' in spec:
        _nearer(cv, art_img, spec)
    return cv


def _design_canvas(img):
    """A module-width picture on the design canvas (the module is its central columns)."""
    cv = Image.new('RGBA', (W_DESIGN, H_DESIGN), (0, 0, 0, 0))
    cv.paste(img, (PAD, 0))
    return cv


PARTS_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'open_parts')      # written by the room's own drawing (pixlib.opens / pixlib.part)
_parts = {}


def _cells(rows):
    return [(x + PAD, y) for (y, x0, x1) in rows for x in range(x0, x1 + 1)]


def _colours(rows):
    """Rows of [y, x0, x1, the colours one after another as hex] (module coordinates) as {(x, y): (r, g, b)} on the design canvas."""
    out = {}
    for (y, x0, x1, hx) in rows:
        for i, x in enumerate(range(x0, x1 + 1)):
            out[(x + PAD, y)] = tuple(int(hx[6 * i + 2 * k:6 * i + 2 * k + 2], 16) for k in range(3))
    return out


def _told_by_drawing(art_name, anchor):
    """What the room's drawing says moves at this anchor, on the design canvas: {'rect': …} for a front that opens (pixlib.opens); {'seen', 'behind', 'over'} for a thing that tips or slides (pixlib.part);
    {'look': one {pixel: colour} a frame} for a thing the room draws open itself (pixlib.swap)."""
    if art_name not in _parts:
        path = os.path.join(PARTS_DIR, art_name + '.json')
        _parts[art_name] = json.load(open(path)) if os.path.exists(path) else {}
    p = _parts[art_name].get(anchor)
    if p is None:
        raise SystemExit('%s %s: the drawing names nothing that opens here (pixlib.opens / part / swap)' % (art_name, anchor))
    if 'rect' in p:
        x0, y0, x1, y1 = p['rect']
        return {'rect': (x0 + PAD, y0, x1 + PAD, y1), 'over': _cells(p.get('over', []))}
    if 'frames' in p:
        return {'look': [_colours(rows) for rows in p['frames']]}
    behind = _colours(p['rows'])
    return {'seen': sorted(behind), 'behind': behind, 'over': _cells(p.get('over', []))}


def _window_sides():
    if not _sides:
        _sides.update(json.load(open(os.path.join(ROOMS, 'window_sides.json'))))
    return _sides


_sides = {}


def build_one(art_name, run, anchor, spec):
    path = os.path.join(ROOMS, art_name + RUN_SUFFIX[run] + '.png')
    if not os.path.exists(path):
        return None
    LOOK[0] = run
    spec = dict(spec, **_told_by_drawing(art_name, anchor))

    def finished(suffix):
        img = Image.open(os.path.join(ROOMS, art_name + suffix + '.png')).convert('RGBA')
        if spec.get('strip'):                                       # a piece of the balcony strip: it is a picture of its own, laid over the room
            lay_ = Image.open(os.path.join(ROOMS, art_name + suffix + '_strip.png')).convert('RGBA')
            img.alpha_composite(lay_)
        return _design_canvas(img)
    base = finished(RUN_SUFFIX[run])
    ref = finished('') if run != 1 else None
    nfr = len(spec['look']) if spec.get('look') else len(spec['path']) if spec.get('path') else int(spec.get('frames', DEFAULT_FRAMES.get(spec['kind'], FRAMES)))
    fracs = [(i + 1) / float(nfr) for i in range(nfr)]
    frames = [render(base, spec, f, ref) for f in fracs]
    bp = base.load()
    x0 = y0 = 10 ** 6
    x1 = y1 = -1
    for fr in frames:
        fp = fr.load()
        for y in range(base.height):
            for x in range(base.width):
                if fp[x, y] != bp[x, y]:
                    x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
    if x1 < 0:
        raise SystemExit('%s %s: the opened look changes nothing' % (art_name, anchor))
    if x0 < PAD or y0 < 0 or x1 >= base.width - PAD or y1 >= base.height:
        raise SystemExit('%s %s: bounds %s (the module is design x %d..%d)' % (art_name, anchor, (x0, y0, x1, y1), PAD, base.width - PAD - 1))
    side = _window_sides()[art_name]                                # (the window is drawn over the room: a door swung or a flap folded behind it would lose its edge)
    cx = PAD + (int(side[1:]) if side[1:].isdigit() else PX.WIN_INSET if side[0] == 'L' else W_DESIGN - 2 * PAD - PX.WIN_INSET)
    hid = [(x - PAD, y) for fr in frames for (a, t, b, u) in PX.WIN_FRAME for y in range(t, u + 1) for x in range(cx + a, cx + b + 1) if fr.getpixel((x, y)) != bp[x, y]]
    if hid and not spec.get('strip'):                               # (a balcony's room has no window of its own)
        raise SystemExit('%s %s: opened, %d of its pixels are behind the window, first %s' % (art_name, anchor, len(hid), hid[0]))
    w, h = x1 - x0 + 1, y1 - y0 + 1
    sheet = Image.new('RGBA', (w * nfr, h), (0, 0, 0, 0))
    sp = sheet.load()
    for k, fr in enumerate(frames):
        fp = fr.load()
        for y in range(h):
            for x in range(w):
                if fp[x0 + x, y0 + y] != bp[x0 + x, y0 + y]:
                    sp[k * w + x, y] = fp[x0 + x, y0 + y]
    name = '%s__%s%s.png' % (art_name, anchor, RUN_SUFFIX[run])
    sheet.save(os.path.join(OUT, name))
    return {'x': x0 - PAD, 'y': y0, 'w': w, 'h': h, 'frames': nfr, 'kind': spec.get('sound', spec['kind'])}, frames[-1], base      # (module coordinates: x is the design x less the pad)


FAILED = []


def main():
    global OUT
    check = '--check' in sys.argv
    real_out = OUT
    if check:
        import tempfile
        OUT = tempfile.mkdtemp(prefix='openables_')
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    preview = []
    for art, anchors in OPENINGS.items():
        for anchor, spec in anchors.items():
            for run in (1, 2, 3):
                try:
                    r = build_one(art, run, anchor, spec)
                except SystemExit as e:
                    FAILED.append('%s (run %d)' % (e, run))
                    continue
                if r is None:
                    continue
                m, last, base = r
                if run == 1:
                    meta.setdefault(art, {})[anchor] = m
                    preview.append((art + ' ' + anchor, base, last, m))
    # the drawing, the table and the room's nodes name the same things
    for fn in sorted(os.listdir(PARTS_DIR)):
        for anchor in json.load(open(os.path.join(PARTS_DIR, fn))):
            if anchor not in OPENINGS.get(fn[:-5], {}):
                FAILED.append('%s %s: the drawing says it opens, the table does not say how' % (fn[:-5], anchor))
    for art, anchors in OPENINGS.items():
        nodes = set(re.findall(r'\[node name="(anchor_\w+)"', open(os.path.join(ROOT, 'scenes', 'Room_Modules', art + '.tscn')).read()))
        for anchor in anchors:
            if anchor not in nodes:
                FAILED.append('%s %s: the room has no such node to search' % (art, anchor))
    if FAILED:
        print('OPENABLES: %d openings are wrong:' % len(FAILED))
        for f in FAILED:
            print('  ', f)
        sys.exit(1)
    with open(os.path.join(OUT, 'open_meta.json'), 'w') as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
    # an opening that was dropped must not leave its sheet (or its .import — the engine would draw the cached texture) behind
    wanted = {'open_meta.json'}
    for art, anchors in meta.items():
        for anchor in anchors:
            for run in (1, 2, 3):
                wanted.add('%s__%s%s.png' % (art, anchor, RUN_SUFFIX[run]))
    for fn in sorted(os.listdir(OUT)):
        base = fn[:-len('.import')] if fn.endswith('.import') else fn
        if base not in wanted and not check:
            os.remove(os.path.join(OUT, fn))
            print('removed stale', fn)
    if check:
        bad = []
        for fn in sorted(set(os.listdir(OUT)) | set(os.listdir(real_out))):
            if fn.endswith('.import'):
                continue
            a, b = os.path.join(OUT, fn), os.path.join(real_out, fn)
            if not (os.path.exists(a) and os.path.exists(b)) or open(a, 'rb').read() != open(b, 'rb').read():
                bad.append(fn)
        if bad:
            print('OPENABLES: stale or missing — run: python3 tools/art/openables.py  (%s)' % ', '.join(bad[:6]))
            sys.exit(1)
        print('openables current (%d files)' % len(os.listdir(OUT)))
        return
    print('wrote %d openings to %s' % (sum(len(v) for v in meta.values()), OUT))
    if '--preview' in sys.argv:
        sheet_preview(preview)


def sheet_preview(items, zoom=4):
    cells = []
    for (title, base, last, m) in items:
        pad = 16
        x0, y0 = max(PAD, m['x'] + PAD - pad), max(0, m['y'] - pad)             # (the preview crops the design canvas; m is in module coordinates)
        x1, y1 = min(W_DESIGN - PAD, m['x'] + PAD + m['w'] + pad), min(144, m['y'] + m['h'] + pad)
        a = base.crop((x0, y0, x1, y1)).resize(((x1 - x0) * zoom, (y1 - y0) * zoom), Image.NEAREST)
        b = last.crop((x0, y0, x1, y1)).resize(((x1 - x0) * zoom, (y1 - y0) * zoom), Image.NEAREST)
        cell = Image.new('RGBA', (a.width * 2 + 8, a.height + 14), (24, 24, 26, 255))
        cell.paste(a, (0, 14)); cell.paste(b, (a.width + 8, 14))
        ImageDraw.Draw(cell).text((2, 1), title, fill=(230, 220, 190))
        cells.append(cell)
    cols = 2
    rows = (len(cells) + cols - 1) // cols
    cw = max(c.width for c in cells); ch = max(c.height for c in cells)
    sheet = Image.new('RGBA', (cols * (cw + 6) + 6, rows * (ch + 6) + 6), (14, 14, 16, 255))
    for i, c in enumerate(cells):
        sheet.paste(c, (6 + (i % cols) * (cw + 6), 6 + (i // cols) * (ch + 6)))
    out = os.path.join(ROOT, 'docs', 'art_reference', 'open_furniture.png')
    sheet.convert('RGB').save(out)
    print('wrote', out)


if __name__ == '__main__':
    main()

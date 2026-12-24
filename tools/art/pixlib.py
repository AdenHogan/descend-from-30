"""Tiny pixel-art drawing kit for the room-module mockups (tools/art/*.py).

Everything is drawn at NATIVE resolution (1 image px = 1 world px; the game camera zooms ~3x with
nearest filtering), with hard edges only — no anti-aliasing. Art is authored FLAT / neutrally lit
(docs/ART_REQUIREMENTS.md rule 2): gentle form shading and soft contact shadows only, never a baked
directional light — the engine's 2D lights do that.

Module geometry (docs/blueprints — the locked room template, docs/Y_PLANES.md):
  320 x 144 px. Wall/floor seam (skirting) at y ~100. Room floor line = local 128; the player's
  feet = 129. The balcony plane (study/dining modules) is feet 104.
  Runtime WALL WINDOWS may appear at L (50..94, 10..66) or R (226..270, 10..66) — on the
  wallpaper band above the chair rail. Keep wall decor out of those boxes.
"""
from PIL import Image, ImageChops
import random
import zlib

W, H = 320, 144          # the DESIGN canvas every generator draws on (vanishing point x 160)
# THE MODULE FRAME (owner round 49h: "modules are 20-25% too wide"): a module is the central MW columns of the design canvas, so the perspective (floor,
# set-back pieces, lean buckets) stays valid — module x = design x - PAD, and a piece in the outer PAD columns is out of the room. finish_module crops
# every export to the frame; PAD 0 = the old 320 px module. docs/MODULE_WIDTH.md.
import os as _os
PAD = int(_os.environ.get('DFT_PAD', '40'))            # (experiment switch while the width change is built: docs/MODULE_WIDTH.md)
MW = W - 2 * PAD         # the exported module width
WIN_INSET = int(_os.environ.get('DFT_WIN_INSET', '54'))           # module-space inset of the runtime wall windows (room.MODULE_WINDOW_INSET)


def frame(img):
    """The module's columns of a design-canvas image."""
    return img if PAD == 0 and img.width == MW else img.crop((PAD, 0, PAD + MW, img.height))


def to_module(pts):
    """A set / dict of design (x, y) pixels in module space, the ones outside the frame dropped."""
    if isinstance(pts, dict):
        return {(x - PAD, y): v for (x, y), v in pts.items() if PAD <= x < PAD + MW}
    return {(x - PAD, y) for (x, y) in pts if PAD <= x < PAD + MW}

# LIGHT FIXTURES (owner round 14 — lamps on desks / drawers / coffee tables + ceiling lights, lit for
# real in the evening and at night): the lamp helpers in furn.py draw a fixture AND register its bulb
# here; finish_module collects them from the render and writes them into the module scene as a
# `Lights` container (scripts/apartment_lights.gd turns them on, off, flickering or cutting out).
# moved()/shifted() push their offset so a lamp drawn inside a moved piece lands where it's drawn.
LIGHT_KINDS = ('table', 'desk', 'floor', 'lava', 'lantern', 'pendant', 'bulb', 'flush', 'tube', 'chandelier')
LIGHTS = []
_LIGHT_OFF = [(0, 0)]


def light(x, y, kind):
    assert kind in LIGHT_KINDS, kind
    ox, oy = _LIGHT_OFF[-1]
    LIGHTS.append((int(round(x + ox)), int(round(y + oy)), kind))


ANIMS = []          # small live details drawn by scripts/module_anim.gd: (x, y, kind, fall, colour hex)


def anim(x, y, kind, fall=0, color='f2efe4', w=1, h=1):
    """A small ANIMATED detail at (x, y) in the art (owner round 19 — "a sprite animation showing a
    bottle of milk… dripping… active storytelling"). Kinds (scripts/module_anim.gd):
      drip   — a drop swells at (x, y), falls `fall` px and splashes
      blink  — a w×h light blinking (a standby LED, a cursor)
      static — a w×h TV screen of snow, now and then a rolling bar
      spin   — a glint going round an ellipse w×h (a record still turning)
      drop   — like drip but slow and single (an IV drip chamber)
    Moves with set-back pieces like a light."""
    ox, oy = _LIGHT_OFF[-1]
    ANIMS.append((int(round(x + ox)), int(round(y + oy)), kind, int(fall), color, int(w), int(h)))


def push_light_offset(dx, dy):
    ox, oy = _LIGHT_OFF[-1]
    _LIGHT_OFF.append((ox + dx, oy + dy))


def pop_light_offset():
    _LIGHT_OFF.pop()


# WHAT MOVES WHEN A SPOT IS SEARCHED (round 59). tools/art/openables.py draws a drawer sliding out, a door swinging, a mug tipping over, by patching the finished picture. It used to be told where by hand
# (a rectangle and the colours to look for), so every time the art under it was redrawn the wrong thing moved. Now the code that draws the thing says so, and finish_module writes it beside the tools.
OPEN_PARTS = {}


def opens(anchor, x0, y0, x1, y1):
    """The front that opens when `anchor` is searched - a drawer, a door, a lid, a screen - named where it is drawn. Moves with set-back / moved pieces like a light."""
    ox, oy = _LIGHT_OFF[-1]
    OPEN_PARTS[anchor] = {'rect': (int(round(x0 + ox)), int(round(y0 + oy)), int(round(x1 + ox)), int(round(y1 + oy)))}


def settled(c):
    """Everything that opens so far stands in the room: what is drawn from here on is nearer to us, and a drawer or a door that comes out goes BEHIND it (a table in front of a sideboard, a tablecloth
    in front of an oven)."""
    for p in OPEN_PARTS.values():
        if 'rect' in p and 'then' not in p:
            p['then'] = c.img.copy()


FRONTS = []                                       # the front that opens on a LIBRARY piece, in the piece's own coordinates (furnlib.render notes it, furn_embed.lay(opens=…) gives it to the room)


def front(x0, y0, x1, y1, **how):
    """A library piece's draw code says which of its faces is the one that opens (its first call counts), and HOW, in the words of tools/art/openables.py: kind='drawer' (depth, holds),
    'door_h' (hinge, swing, cavity), 'door_drop' (angle), 'screen_off' (glass). furnlib.build_piece draws the laid-out piece's opening from it; a painted room that lays the piece names its anchor
    (furn_embed.lay(opens='anchor_…')) and opens the same face."""
    FRONTS.append((int(x0), int(y0), int(x1), int(y1), dict(how)))


def _registers(back=None):
    """Everything drawing something notes about it (lights, live details, floor pieces, set-backs): a copy, or put a copy back."""
    if back is None:
        return (list(LIGHTS), list(ANIMS), list(FLOOR_PIECES), list(SETBACKS), list(FRONTS))
    LIGHTS[:], ANIMS[:], FLOOR_PIECES[:], SETBACKS[:], FRONTS[:] = back


def _alone(c, fn):
    """What `fn` draws, by itself on a clear canvas, with nothing it registers kept."""
    kept = _registers()
    alone = Canvas(w=c.w, h=c.h, bg=(0, 0, 0, 0), seed=11)
    fn(alone)
    _registers(kept)
    return alone


def part(c, anchor, fn):
    """Draw `fn(canvas)` - the thing that tips, slides or swings when `anchor` is searched - and note which pixels are it (its solid ones; its shadow stays where it is), what it stands in front of, and
    (once the room is finished) what is drawn after it: that stands nearer, and stays in front of it wherever it goes.
    Draw it on the room's own canvas, never inside a set-back layer: it must be where it is finally seen."""
    alone = _alone(c, fn)
    solid = [(x, y) for y in range(c.h) for x in range(c.w) if alone.px[x, y][3] >= 200]
    behind = {q: c.px[q] for q in solid}
    fn(c)
    OPEN_PARTS[anchor] = {'px': {q: c.px[q] for q in solid}, 'behind': behind, 'then': c.img.copy()}


def swap(c, anchor, fn, frames=3):
    """Draw `fn(canvas, 0)` - a box shut, a lid down - and note what the same drawing looks like opened, `fn(canvas, t)` for t up to 1: the thing itself drawn open, not a patch guessed over it.
    On the room's own canvas, like part()."""
    before = c.img.copy()
    opened = []
    for k in range(frames):
        t = (k + 1) / float(frames)
        cv = Canvas(w=c.w, h=c.h, bg=(0, 0, 0, 0), seed=11)
        cv.img = before.copy(); cv.px = cv.img.load()
        kept = _registers()
        fn(cv, t)
        _registers(kept)
        opened.append(cv.img)
    fn(c, 0.0)
    OPEN_PARTS[anchor] = {'frames': opened, 'then': c.img.copy()}


def _write_open_parts(name, parts, img, root):
    """tools/art/open_parts/<name>.json (module coordinates): a rect as it is; a part as the rows of it that are still SEEN in the finished picture (what stands in front of it stays put) with the colours
    behind it; a swap as the rows that change in each frame; and `over`, the pixels near it that were drawn after it."""
    import json
    import os
    out = {}
    px = img.load()

    def runs(cells):
        """{(x, y): '#hex' or ''} as rows [y, x0, x1, the colours one after another]"""
        rows = []
        for (y, x) in sorted((y, x) for (x, y) in cells):
            hx = cells[(x, y)]
            if rows and rows[-1][0] == y and rows[-1][2] == x - PAD - 1:
                rows[-1][2] = x - PAD
                rows[-1][3] += hx
            else:
                rows.append([y, x - PAD, x - PAD, hx])
        return rows
    hexed = lambda col: '%02x%02x%02x' % tuple(col[:3])

    def over(cells, then):
        """What was drawn after it, as far as it could fall: rows [y, x0, x1]."""
        xs, ys = [q[0] for q in cells], [q[1] for q in cells]
        r = max(max(xs) - min(xs), max(ys) - min(ys)) + 6
        tp = then.load()
        near = {(x, y): '' for y in range(max(0, min(ys) - r), min(img.height, max(ys) + r)) for x in range(max(0, min(xs) - r), min(img.width, max(xs) + r)) if px[x, y] != tp[x, y]}
        return [q[:3] for q in runs(near)]
    for an, p in sorted(parts.items()):
        if 'rect' in p:
            x0, y0, x1, y1 = p['rect']
            out[an] = {'rect': [x0 - PAD, y0, x1 - PAD, y1]}
            if 'then' in p:
                nearer = over([(x0, y0), (x1, y1)], p['then'])
                if nearer:
                    out[an]['over'] = nearer
            continue
        if 'frames' in p:
            tp = p['then'].load()
            fr = []
            for im in p['frames']:
                ip = im.load()
                fr.append({(x, y): hexed(ip[x, y]) for y in range(img.height) for x in range(img.width) if ip[x, y] != tp[x, y] and px[x, y] == tp[x, y] and ip[x, y][3]})
            if not fr[-1]:
                raise SystemExit('%s: %s looks the same opened as shut' % (name, an))
            out[an] = {'frames': [runs(f) for f in fr]}
            continue
        seen = {q: hexed(p['behind'][q]) for q, col in p['px'].items() if px[q] == col}
        if not seen:
            raise SystemExit('%s: %s has a part that moves, and none of it is seen' % (name, an))
        out[an] = {'rows': runs(seen), 'over': over(seen, p['then'])}
    path = os.path.join(root, 'tools', 'art', 'open_parts', name + '.json')
    if not out:
        if os.path.exists(path):
            os.remove(path)
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write('{\n' + ',\n'.join(' %s: %s' % (json.dumps(an), json.dumps(v, separators=(',', ':'))) for an, v in out.items()) + '\n}\n')


SEAM_Y = 100        # wall meets floor (top of the skirting shadow)
FLOOR_Y = 128       # the room floor line (feet 129)
WIN_L = (PAD + WIN_INSET - 22, 10, PAD + WIN_INSET + 22, 66)          # room.MODULE_WINDOW_Y 262 = local 38; pane 44x52 + frame (DESIGN coordinates)
WIN_R = (PAD + MW - WIN_INSET - 22, 10, PAD + MW - WIN_INSET + 22, 66)


def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3)) + (255,)


def shade(c, f):
    """f < 1 darker, > 1 lighter (toward white)."""
    if f <= 1.0:
        return tuple(int(c[i] * f) for i in range(3)) + (255,)
    return mix(c, (255, 255, 255, 255), f - 1.0)


# FLAT PIECES — things lying flat ON the floor (rugs, a pelt): the breach-room nest (tools/art/nest.py)
# draws a drag trail over them but not over upright furniture. Wrap the drawing in `with flat_piece(c):`;
# the pixels it changed are recorded per canvas, and the nest trusts the ones still showing in the
# finished art (anything drawn on top later — a sofa on the rug — stays upright).
FLAT_PIECES = {}


class flat_piece:
    def __init__(self, c):
        self.c = c

    def __enter__(self):
        self.before = self.c.img.copy()
        return self.c

    def __exit__(self, *exc):
        a, b = self.before.load(), self.c.img.load()
        rec = FLAT_PIECES.setdefault(id(self.c), {})
        for y in range(self.c.h):
            for x in range(self.c.w):
                if a[x, y] != b[x, y]:
                    rec[(x, y)] = b[x, y]
        return False


class Canvas:
    def __init__(self, w=W, h=H, bg=(0, 0, 0, 0), seed=1):
        self.img = Image.new('RGBA', (w, h), bg)
        self.px = self.img.load()
        self.w, self.h = w, h
        self.rng = random.Random(seed)
        self.pre_floor = None          # the canvas as it was just before its floor went down (persp)
        self.marks = set()             # wall MARKS (wall_mark): stains / grease / smears, not hung decor
        self.mark_cols = {}            # ...and the colour each left there: a mark a cupboard was drawn over since is no mark any more (room_cast)

    # --- primitives (all inclusive of x0..x1, y0..y1) ---
    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            if len(c) == 4 and c[3] < 255:
                if c[3] == 0:
                    return
                bg = self.px[x, y]
                a = c[3] / 255.0
                self.px[x, y] = tuple(int(round(bg[i] * (1 - a) + c[i] * a)) for i in range(3)) + (max(bg[3], c[3]),)
            else:
                self.px[x, y] = c

    def rect(self, x0, y0, x1, y1, c):
        for y in range(max(0, y0), min(self.h - 1, y1) + 1):
            for x in range(max(0, x0), min(self.w - 1, x1) + 1):
                self.put(x, y, c)

    def hline(self, x0, x1, y, c):
        self.rect(x0, y, x1, y, c)

    def vline(self, x, y0, y1, c):
        self.rect(x, y0, x, y1, c)

    def box(self, x0, y0, x1, y1, fill, outline=None):
        self.rect(x0, y0, x1, y1, fill)
        if outline is not None:
            self.hline(x0, x1, y0, outline)
            self.hline(x0, x1, y1, outline)
            self.vline(x0, y0, y1, outline)
            self.vline(x1, y0, y1, outline)

    def ellipse(self, cx, cy, rx, ry, c):
        """A filled ellipse. Its reach is what it always was, but its four TIPS are filled (round 59: the plain test leaves one lone pixel at the top, the foot and each side of anything this
        small, so plates, bowls, knobs and stains came out as four-pointed stars). A dot of one pixel's radius stays the little cross it is."""
        xs = [x for x in range(int(cx - rx), int(cx + rx) + 1) if abs(x - cx) <= max(rx, 0.5)]
        ys = [y for y in range(int(cy - ry), int(cy + ry) + 1) if abs(y - cy) <= max(ry, 0.5)]
        if not xs or not ys:
            return
        mx, my = max(abs(x - cx) for x in xs), max(abs(y - cy) for y in ys)
        pad = 0.35 if max(mx, my) >= 1.5 else 0.0
        ax, ay = max(mx + pad, 0.5), max(my + pad, 0.5)
        for y in ys:
            for x in xs:
                if ((x - cx) / ax) ** 2 + ((y - cy) / ay) ** 2 <= 1.0:
                    self.put(x, y, c)

    def poly(self, pts, c):
        """Filled polygon (scanline, even-odd)."""
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            n = len(pts)
            for i in range(n):
                (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % n]
                if ya == yb:
                    continue
                if (y >= min(ya, yb)) and (y < max(ya, yb)):
                    xs.append(xa + (y - ya) * (xb - xa) / (yb - ya))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(int(round(xs[i])), int(round(xs[i + 1])) + 1):
                    self.put(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.put(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def dither(self, x0, y0, x1, y1, c, density=0.5, pattern='checker'):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if pattern == 'checker':
                    on = (x + y) % 2 == 0 if density >= 0.5 else (x % 2 == 0 and y % 2 == 0)
                else:
                    on = self.rng.random() < density
                if on:
                    self.put(x, y, c)

    def shadow(self, cx, cy, rx, ry, alpha=70):
        """Soft contact shadow under an object (allowed by the brief)."""
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                d = ((x - cx) / max(rx, 0.5)) ** 2 + ((y - cy) / max(ry, 0.5)) ** 2
                if d <= 1.0:
                    a = int(alpha * (1.0 - d) ** 0.6)
                    self.put(x, y, (20, 14, 12, a))

    def save(self, path, preview_path=None, scale=4):
        self.img.save(path)
        if preview_path:
            self.img.resize((self.w * scale, self.h * scale), Image.NEAREST).save(preview_path)


class wall_mark:
    """`with wall_mark(c):` — what's drawn inside is a MARK on the wall (a stain, grease over the hob,
    a smear of blood), not something hung on it: check_wall_decor lets furniture stand in front of it
    (grease runs up behind the cupboards; a smear goes down behind the sideboard)."""

    def __init__(self, c):
        self.c = c

    def __enter__(self):
        self.before = self.c.img.copy()
        return self.c

    def __exit__(self, *a):
        from PIL import ImageChops
        diff = ImageChops.difference(self.before.convert('RGB'), self.c.img.convert('RGB'))
        bb = diff.getbbox()
        if bb:
            dp = diff.load()
            for y in range(bb[1], bb[3]):
                for x in range(bb[0], bb[2]):
                    if dp[x, y] != (0, 0, 0):
                        self.c.marks.add((x, y))
                        self.c.mark_cols[(x, y)] = self.c.img.getpixel((x, y))
        return False


def check_wall_decor(pre_floor, bare, final, min_px=4, gap=2, marks=()):
    """Round 23 (owner: "the poster is behind the tv, which is very strange, people wouldn't do that in
    real life"): everything hung on the wall before the floor went down — posters, frames, clocks,
    notes, shelves of ornaments — must stay FULLY in view: nothing drawn afterwards (furniture, a TV,
    a wardrobe's top) may cover any of it. Returns [(bbox, covered_px, total_px)] for each piece
    (8-connected decor region above the seam) that something covers."""
    if pre_floor is None:
        return []
    pp, bp, fp = pre_floor.load(), bare.load(), final.load()
    mask = [[pp[x, y] != bp[x, y] and (x, y) not in marks for y in range(SEAM_Y)] for x in range(W)]
    seen = [[False] * SEAM_Y for _ in range(W)]
    out = []
    for x0 in range(W):
        for y0 in range(SEAM_Y):
            if not mask[x0][y0] or seen[x0][y0]:
                continue
            stack, comp = [(x0, y0)], []
            seen[x0][y0] = True
            while stack:
                x, y = stack.pop()
                comp.append((x, y))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < W and 0 <= ny < SEAM_Y and mask[nx][ny] and not seen[nx][ny]:
                            seen[nx][ny] = True
                            stack.append((nx, ny))
            # ...and not crammed: nothing drawn later within `gap` px of it on the wall (a poster
            # butted up against a TV's edge reads as tucked behind it)
            cs = set(comp)
            ring = set()
            for (x, y) in comp:
                for dx in range(-gap, gap + 1):
                    for dy in range(-gap, gap + 1):
                        q = (x + dx, y + dy)
                        if q not in cs and 0 <= q[0] < W and 0 <= q[1] < SEAM_Y - 8:
                            ring.add(q)
            hits = [q for q in comp if fp[q[0], q[1]] != pp[q[0], q[1]]]
            hits += [q for q in ring if fp[q[0], q[1]] != pp[q[0], q[1]] and not mask[q[0]][q[1]]]
            covered = len(hits)
            if covered >= min_px:
                xs = [p_[0] for p_ in comp]
                ys = [p_[1] for p_ in comp]
                hx = [q[0] for q in hits]
                hy = [q[1] for q in hits]
                out.append(((min(xs), min(ys), max(xs), max(ys)), covered, len(comp),
                            (min(hx), min(hy), max(hx), max(hy))))
    return out


def check_window_boxes(full, wall_only, sides='LR'):
    """The runtime wall windows must land on bare wall: every pixel inside the box of each side the room allows (`sides` 'L', 'R' or 'LR' — a module variant may
    declare the ONE wall its window is on, docs/MODULE_WIDTH.md) must equal the wall-only render. Returns [] when clean, else a list of offending (box, x, y)."""
    bad = []
    for name, (x0, y0, x1, y1) in (('L', WIN_L), ('R', WIN_R)):
        if name not in sides:
            continue
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if full.getpixel((x, y)) != wall_only.getpixel((x, y)):
                    bad.append((name, x, y))
    return bad


# WHERE THE WINDOW HANGS (round 59). The box above is the GLASS; what is hung is its frame, four pixels wider each way, and a sill (assets/city/window_frame_*.png). A cabinet, two mirrors, a
# cupboard and a television had their edges sliced off by it. So every room is asked with the window's real shape: it hangs in the usual place, or as few pixels along the wall as leave
# everything the room keeps there whole. Only the sill's own rows may hide something: the back edge of what stands under it (a worktop, a headboard).
WIN_FRAME = ((-26, 8, 25, 65), (-27, 66, 26, 69))      # the frame, then the sill, round the middle of the glass (x), in module rows
WIN_SILL_ROW = 66
WIN_GLASS_ROW = 38                                     # the middle of the glass (room.MODULE_WINDOW_Y); cityscape.self_check holds these numbers against the frame as it is drawn
WIN_SLIDE = 8                                          # the furthest along the wall from the usual place


def window_cut(full, wall_only, cx, opened=()):
    """The room's own pixels that a window with its glass centred on column cx would cover: (above the sill, behind the sill). `opened` = the pixels its boxes and lids reach when they are searched: not one of
    those may be behind the window at all."""
    fp, wp = full.load(), wall_only.load()
    cells = [(x, y) for (dx0, y0, dx1, y1) in WIN_FRAME for y in range(y0, y1 + 1) for x in range(cx + dx0, cx + dx1 + 1)]
    cut = [q for q in cells if fp[q] != wp[q]]
    return [q for q in cut if q[1] < WIN_SILL_ROW] + [q for q in cells if q in opened], [q for q in cut if q[1] >= WIN_SILL_ROW]


def opened_cells(parts):
    """Every pixel that what opens in a room draws somewhere else than it was shut (swap)."""
    out = set()
    for p in parts.values():
        then = p['then'].load() if 'frames' in p else None
        for im in p.get('frames', ()):
            box = ImageChops.difference(im.convert('RGB'), p['then'].convert('RGB')).getbbox()
            px = im.load()
            out.update((x, y) for y in range(box[1], box[3]) for x in range(box[0], box[2]) if px[x, y] != then[x, y])
    return out


def hang_window(full, wall_only, side, opened=()):
    """-> (the column of the glass's middle, the pixels it still slices off): see WIN_FRAME. `side` = 'L' or 'R'. Clear wall comes first, then a pixel of wall to spare each side, then the usual place."""
    home = PAD + WIN_INSET if side == 'L' else PAD + MW - WIN_INSET

    def worth(dx):
        above, behind = window_cut(full, wall_only, home + dx, opened)
        crowded = bool(above or behind or any(any(window_cut(full, wall_only, home + dx + d, opened)) for d in (-1, 1)))
        return (len(above), len(behind), crowded, abs(dx), dx)
    dx = min(range(-WIN_SLIDE, WIN_SLIDE + 1), key=worth)
    return home + dx, window_cut(full, wall_only, home + dx, opened)[0]


EDGE_COLS = (PAD + 3, PAD + MW - 4)   # module_walls samples each wall face from exactly these columns — furniture
                         # there smears along the side wall


def check_edge_columns(full, wall_only):
    """The partition/end-wall faces are painted from the module's edge columns (scripts/module_walls.gd
    _column: x 3 and W-4, rows 0..99). Furniture there would be smeared along the side wall, so those
    columns of the wall rows must be bare wall. Returns [] when clean."""
    bad = []
    for x in EDGE_COLS:
        for y in range(0, SEAM_Y):
            if full.getpixel((x, y)) != wall_only.getpixel((x, y)):
                bad.append((x, y))
    return bad


def save_floor_strip(floor_fn, name, root, seed=1, level=None):
    """Export the module's FLOOR ALONE (rows SEAM_Y..H-1, no furniture/shadows):
      assets/rooms/<name>_floor.png      — the floor exactly as the art shows it (perspective), 320x44:
                                           what the blueprint tool compares the art against;
      assets/rooms/<name>_floor_ext.png  — the same floor running FLOOR_EXT_M px past each edge, which
                                           scripts/module_walls.gd lays where the room's floor runs on
                                           to an end wall's base line (nothing standing near the edge is
                                           ever carried on).
    `level` 2/3 adds that run's floor grime (the run looks). Returns the FLAT floor rows, which must
    repeat every 32px (the pattern the perspective is sampled from)."""
    import os
    if getattr(floor_fn, '_flat', None) is None:
        raise SystemExit('%s: wrap the floor function in @persp (pixlib) — floors are drawn in perspective' % name)
    dirt = (58, 46, 34)
    c = Canvas(seed=seed)
    floor_fn(c)
    strip = c.img.crop((PAD, SEAM_Y, PAD + MW, H))
    flat = Canvas(seed=seed)
    _PERSP_DEPTH[0] += 1                  # a floor built from another's (lr.floor) draws flat too
    try:
        floor_fn._flat(flat)
    finally:
        _PERSP_DEPTH[0] -= 1
    if level is not None:
        _floor_grime(strip, 0, level, dirt)
    suffix = '' if level is None else '_r%d' % level
    strip.save(os.path.join(root, 'assets', 'rooms', name + suffix + '_floor.png'))
    ext = floor_ext(flat.img, level, dirt)
    ext.save(os.path.join(root, 'assets', 'rooms', name + suffix + '_floor_ext.png'))
    if ext.crop((FLOOR_EXT_M, 0, FLOOR_EXT_M + MW, H - SEAM_Y)).tobytes() != strip.tobytes():
        raise SystemExit('%s%s: the extended floor does not match the art\'s own floor' % (name, suffix))
    return flat.img.crop((PAD, SEAM_Y, PAD + MW, H))


# --- FLOORS IN PERSPECTIVE (owner round 14 — a tile floor "looks like an optical illusion where you're
# standing on glass… the tiles go directly down and not along what would be a flat surface"): every
# module floor is drawn FLAT (a pattern repeating every 32px, rows already taller toward the viewer),
# then each floor row is remapped toward the module's vanishing point — the horizon is the ceiling
# (y 0) and the vanishing point the module centre, the perspective module_walls and setback() use — so
# tile / board seams CONVERGE up the screen like a real floor: at row y art column x shows flat column
# VP + (x − VP)·(1 + PERSP_K·(SEAM/y − 1)) (_persp_sx; PERSP_K 1 would be the full SEAM/y). `persp(floor_fn)` wraps a floor function; nested calls draw flat (a variant
# floor built from another's). finish_module also exports <name>_floor_ext.png: the same perspective
# floor FLOOR_EXT_M px past each edge, which module_walls lays where a room's floor runs on to an END
# wall's base line (between two rooms the join is fixed at the module edge).
PERSP_K = 0.55                      # how much of the full convergence the floor takes: the art's
                                    # vanishing point is the MODULE's centre but the player stands
                                    # anywhere, so at full strength a floor at the module's edge leaned
                                    # ~58° (sheared diagonal stripes); ~0.55 reads flat without that
FLOOR_EXT_M = 96                    # a multiple of 32, so the periodic floor grime lines up
                                    # (module_walls.FLOOR_EXT_M: keep in step)
_PERSP_DEPTH = [0]


def _persp_sx(x, y):
    """The FLAT floor column shown at art column x on floor row y (perspective toward VP_X)."""
    return VP_X + (x - VP_X) * (1.0 + PERSP_K * (SEAM_Y / float(y) - 1.0))


def persp(fn):
    if getattr(fn, '_flat', None) is not None:
        return fn

    def wrapped(c):
        if _PERSP_DEPTH[0] > 0:
            return fn(c)
        if getattr(c, 'pre_floor', None) is None:           # wall + decor, before anything stands on the floor
            c.pre_floor = c.img.copy()
        _PERSP_DEPTH[0] += 1
        try:
            flat = Canvas(bg=(0, 0, 0, 0))
            flat.rng = c.rng
            fn(flat)
        finally:
            _PERSP_DEPTH[0] -= 1
        fp_ = flat.px
        for y in range(H):
            for x in range(W):
                if y < SEAM_Y:
                    p_ = fp_[x, y]
                    if p_[3]:
                        c.put(x, y, p_)
                    continue
                sx = int(round(_persp_sx(x, y)))
                p_ = fp_[min(max(sx, 0), W - 1), y]
                if p_[3]:
                    c.put(x, y, p_)
    wrapped._flat = fn
    wrapped.__name__ = getattr(fn, '__name__', 'floor')
    return wrapped


def floor_ext(flat_img, grime_level=None, dirt=(58, 46, 34)):
    """The perspective floor rows (SEAM_Y..H-1) from module x −M to MW+M (design x PAD−M .. PAD+MW+M), from a FLAT periodic floor image."""
    M = FLOOR_EXT_M
    fp_ = flat_img.load()
    out = Image.new('RGBA', (MW + 2 * M, H - SEAM_Y), (0, 0, 0, 0))
    op = out.load()
    for y in range(SEAM_Y, H):
        for xe in range(MW + 2 * M):
            x = xe - M + PAD
            sx = int(round(_persp_sx(x, y)))
            if not 0 <= sx < W:
                sx = sx % 32 + 128                        # the flat floor repeats every 32px
            op[xe, y - SEAM_Y] = fp_[sx, y]
    if grime_level is not None:
        _floor_grime(out, 0, grime_level, dirt)
    return out


def floor_is_periodic(strip, period=32):
    """True when the floor-only image repeats every `period` px horizontally."""
    w, h = strip.size
    for y in range(h):
        for x in range(w - period):
            if strip.getpixel((x, y)) != strip.getpixel((x + period, y)):
                return False
    return True


# --- 2:1 pixel ISOMETRIC boxes (clean angled furniture) -------------------------------------
# A piece turned three-quarters (its front facing lower-left) is built from boxes in 2:1 iso:
# every edge steps exactly 2px across per 1px up/down — no jaggy slopes. Axes (per unit):
#   W = (2, 1)   along the piece's width  (its front edge runs down-right)
#   D = (2, -1)  into its depth           (front → back runs up-right)
#   height in plain pixels, up the screen.
ISO_W = (2, 1)
ISO_D = (2, -1)


def iso_pt(ox, oy, w, d, h):
    return (ox + ISO_W[0] * w + ISO_D[0] * d, oy + ISO_W[1] * w + ISO_D[1] * d - h)


def iso_box(c, ox, oy, w0, w1, d0, d1, h0, h1, top, front, side, faces=('top', 'front', 'side')):
    """A box from (w0,d0,h0) to (w1,d1,h1). Draws the three faces a lower-left-facing piece shows:
    FRONT (the d0 plane, facing lower-left), SIDE (the w1 plane, facing lower-right) and TOP."""
    P = lambda w, d, h: iso_pt(ox, oy, w, d, h)
    if 'side' in faces and side is not None:
        c.poly([P(w1, d0, h0), P(w1, d1, h0), P(w1, d1, h1), P(w1, d0, h1)], side)
    if 'front' in faces and front is not None:
        c.poly([P(w0, d0, h0), P(w1, d0, h0), P(w1, d0, h1), P(w0, d0, h1)], front)
    if 'top' in faces and top is not None:
        c.poly([P(w0, d0, h1), P(w1, d0, h1), P(w1, d1, h1), P(w0, d1, h1)], top)


def outline_layer(img, color):
    """1px outer outline around everything opaque on a transparent layer (a clean silhouette)."""
    px = img.load()
    w, h = img.size
    add = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 255:
                    add.append((x, y))
                    break
    for (x, y) in add:
        px[x, y] = color


def rrect(c, x0, y0, x1, y1, col, r=2):
    """Filled rectangle with rounded corners (radius r, pixel-art style — stepped, no AA)."""
    for y in range(y0, y1 + 1):
        inset = 0
        dy = min(y - y0, y1 - y)
        if dy < r:
            inset = r - dy
            if r >= 3 and dy == r - 1:
                inset = 1
        c.hline(x0 + inset, x1 - inset, y, col)


# --- SET-BACK FURNITURE WITH DEPTH (owner round 14 — "the drawers, chests, wardrobes, bookshelves,
# they look so flat against the back wall. It just looks like a picture… there needs to be reality and
# weight to things even in pixel form") -----------------------------------------------------------
# A piece against the back wall is drawn as before (its FRONT face), on its own layer, then brought
# FORWARD `depth` px and its silhouette EXTRUDED back to the wall toward the room's vanishing point —
# the horizon is the ceiling (y 0) and each module's vanishing point is its centre (x 160), the same
# perspective module_walls draws the partitions in. So a chest shows its TOP (lit), and the side
# facing the middle of the room (the shadowed side darker); plinths, cornices, legs and mouldings
# carry through because it is the edge pixels that are extruded. Its back lands exactly on the
# wall/floor seam (y 100). Anchors on the piece and lamps drawn on it move with it (finish_module).
TOP_RAKE = 1.8          # tops get a little more depth than the true perspective, so they read
SETBACKS = []           # [(opaque-pixel set of the piece as drawn, depth)] — collected per build
VP_X = W // 2


DEPTH_GAIN = 1.6        # owner round 15 ("I am still seeing items flat against the wall"): every
DEPTH_MAX = 11          # set-back piece stands this much further out than first drawn (3 → 5, 4 → 6,
                        # 5 → 8, 7 → 11); 11 keeps the step-up stand zone (rows 102-114) clear


def setback_depth(depth, forward=0):
    if depth <= 0:
        return 0
    return max(depth, min(DEPTH_MAX - forward, int(round(depth * DEPTH_GAIN))))


def setback(c, fn, depth=5, top=None, x_range=None, vpx=VP_X, rake=None, forward=0, plain_side=False):
    """Draw `fn` (a set-back piece, base on the seam) with real depth — see above.
    depth   — how far forward its front comes (px of floor): ~3 shelves, 5 chests, 6-7 wardrobes.
    top     — the y of its top surface: anything drawn above it (a lamp, a vase, a photo) sits ON
              the piece and is not extruded. Default: the highest opaque pixel.
    x_range — (x0, x1) limit what counts as the piece's body (e.g. to leave out a cord).
    rake    — the top's extra depth (default TOP_RAKE); less keeps a tall piece's top off a window box.
    forward — stand it this much further out from the wall first (a box in front of a counter that
              itself came forward); depth 0 + forward = a plain move forward, no extrusion.
    plain_side — its side is one panel (a cupboard, a chest, a wardrobe): see _side_colours. Off for a thing
              whose courses run round the corner (brickwork, a stack of papers, a banded trunk)."""
    rake = TOP_RAKE if rake is None else rake
    want = setback_depth(depth, forward)
    oy0 = _LIGHT_OFF[-1][1]
    for d in range(want, depth - 1, -1):          # the gained depth, backed off if its top would rake
        n0 = len(LIGHTS)                          # into a window box / a side-wall sample column
        na0 = len(ANIMS)
        ext, lyr_img, opaque = _setback_render(fn, d, top, x_range, vpx, rake, forward, plain_side)
        if d <= depth or _setback_clear(ext, lyr_img, d + forward):
            break
        del LIGHTS[n0:]
        del ANIMS[na0:]
    shift = d + forward
    # THINGS STANDING ON TOP (owner round 19 — "items on top of dressers… are 2D shapes and very close
    # to the front edge"): anything drawn above `top` stands ON the top surface, so it only comes
    # forward to the MIDDLE of that surface (half the shift), not to its front lip — and it gets
    # volume: a lit left edge, a shaded right edge, and a small shadow cast on the top behind it.
    on_top = shift // 2 if (top is not None and shift > 1) else shift
    for i in range(n0, len(LIGHTS)):
        lx, ly, lk = LIGHTS[i]
        if top is not None and ly - oy0 - shift < top:
            LIGHTS[i] = (lx, ly - (shift - on_top), lk)
    for i in range(na0, len(ANIMS)):                  # a live detail ON the top moves like the art there
        a_ = ANIMS[i]
        if top is not None and a_[1] - oy0 - shift < top:
            ANIMS[i] = (a_[0], a_[1] - (shift - on_top)) + tuple(a_[2:])
    SETBACKS.append((opaque, shift, top if top is not None else -1, on_top))
    c.img.alpha_composite(ext)
    moved = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    if top is None or on_top == shift:
        moved.paste(lyr_img, (0, shift), lyr_img)
    else:
        body = lyr_img.copy()
        above = lyr_img.copy()
        bp, ap = body.load(), above.load()
        for y in range(H):
            for x in range(W):
                if y < top:
                    bp[x, y] = (0, 0, 0, 0)
                else:
                    ap[x, y] = (0, 0, 0, 0)
        moved.paste(body, (0, shift), body)
        _check_overhang(above, ext, body, top, shift, on_top)
        _on_top_volume(above, top)
        moved.paste(above, (0, on_top), above)
        _on_top_shadow(c, above, top, on_top)
    c.img.alpha_composite(moved)
    c.px = c.img.load()
    return shift


FLOOR_PIECES = []       # (name, kind, set of art px) per thing standing / lying on the FLOOR (owner round 34: "the
                        # knocked over chair is clipped by the table legs"): kind 'feet' = a standing piece's
                        # contact with the floor (a table leg's foot, a chair's four feet), 'lying' = a toppled
                        # piece's WHOLE silhouette. Two of them may never share a pixel — finish_module refuses.
OVERHANGS = []          # (x0, x1, y, surface x0, x1) per thing on top that pokes past the surface — finish_module refuses


def _check_overhang(above, ext, body, top, shift, on_top):
    """Owner round 22 ("items half on half off furniture… it's problematic"): every thing standing on
    a set-back piece's top must rest wholly ON the top surface AS DRAWN — the extruded top recedes
    toward the vanishing point, so near its edges less of it is there than the flat piece suggests.
    Every column of an object's lowest row must have the piece (its extrusion or its shifted body)
    right under it."""
    ap, ep, bp = above.load(), ext.load(), body.load()

    def piece_at(x, y):
        if not (0 <= x < W and 0 <= y < H):
            return False
        if ep[x, y][3] >= 200:
            return True
        by = y - shift
        return 0 <= by < H and bp[x, by][3] >= 200
    seen = set()
    for y0 in range(top - 1, max(-1, top - 4), -1):
        for x0 in range(W):
            if ap[x0, y0][3] < 200 or (x0, y0) in seen:
                continue
            comp, stack = [], [(x0, y0)]
            seen.add((x0, y0))
            while stack:
                x, y = stack.pop()
                comp.append((x, y))
                for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    q = (x + dx, y + dy)
                    if 0 <= q[0] < W and 0 <= q[1] < top and q not in seen and ap[q][3] >= 200:
                        seen.add(q)
                        stack.append(q)
            low = max(y for (_, y) in comp)
            if low < top - 3:
                continue                                    # hangs on the wall above, not standing on it
            base = sorted({x for (x, y) in comp if y == low})
            off = [x for x in base if not (piece_at(x, low + on_top + 1) or piece_at(x, low + on_top + 2))]
            if off:
                OVERHANGS.append((base[0], base[-1], low, off[0], off[-1]))


def _on_top_volume(img, top):
    """Give the things standing on a piece some body: in every horizontal run of an object, the
    left pixel is lit and the right one shaded (light from the top left), so a vase or a frame reads
    as a thing, not a cut-out."""
    px = img.load()
    for y in range(top):
        x = 0
        while x < W:
            if px[x, y][3] < 200:
                x += 1
                continue
            x1 = x
            while x1 + 1 < W and px[x1 + 1, y][3] >= 200:
                x1 += 1
            if x1 - x >= 3:
                px[x1, y] = shade(px[x1, y], 0.72)
                px[x1 - 1, y] = shade(px[x1 - 1, y], 0.88)
            if x1 - x >= 4:
                px[x, y] = shade(px[x, y], 1.12)
            x = x1 + 1


def _on_top_shadow(c, above, top, on_top):
    """The shadow each thing on top casts back and to the right across the top surface."""
    ap = above.load()
    cp = c.img.load()
    for x in range(W):
        if ap[x, top - 1][3] >= 200:
            for (dx, dy) in ((1, 0), (2, 0), (1, -1), (2, -1), (3, -1)):
                qx, qy = x + dx, top - 1 + on_top + dy
                if 0 <= qx < W and 0 <= qy < H and not (ap[qx - 0, qy - on_top][3] if 0 <= qy - on_top < H else 0):
                    p = cp[qx, qy]
                    cp[qx, qy] = tuple(int(v * 0.82) for v in p[:3]) + (p[3],)


def _setback_clear(ext, lyr_img, shift):
    ep, lp = ext.load(), lyr_img.load()
    for (x0, y0, x1, y1) in (WIN_L, WIN_R):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if ep[x, y][3] or (0 <= y - shift and lp[x, y - shift][3]):
                    return False
    for x in EDGE_COLS:
        for y in range(0, SEAM_Y):
            if ep[x, y][3] or (0 <= y - shift and lp[x, y - shift][3]):
                return False
    return True


def _side_colours(sp, body, vpx, own=None):
    """The colour of each row of a piece's SIDE PANEL, {(x, y): colour}, for the vertical edges that turn away from us. A carcass's side is ONE material: a board, a painted panel, a
    sheet of enamel. Taken row by row from just inside the front's edge, it was striped with the front's own door gaps, drawer lines, shelves and dark insides (round 59: a linen
    cupboard one could see through, a white dresser with grey bands down its flank). So each straight edge takes ONE colour - the face's own, or its stile's where the face beside it is
    an opening - and only what truly runs round the corner keeps its own rows: the worktop / cornice at the top of the edge and the plinth / feet at its foot. `own` = the
    side's colour given outright, for a thing whose edge is another material than its face (a stretched canvas)."""
    runs = {}
    for (x, y) in body:
        s_ = 1 if (x + 1, y) not in body and x < vpx else (-1 if (x - 1, y) not in body and x > vpx else 0)
        if s_:
            runs.setdefault((x, s_), []).append(y)
    out = {}

    def lum(c_):
        return 0.3 * c_[0] + 0.59 * c_[1] + 0.11 * c_[2]

    def near(a, b):
        return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2]) <= 40

    def kin(a, b):
        """The same material in another light (a stile's shaded edge and the face beside it) - not a brown book beside a red crate."""
        na, nb = float(sum(a)) or 1.0, float(sum(b)) or 1.0
        return sum(abs(a[i] / na - b[i] / nb) for i in range(3)) < 0.12

    def most(x, run, s_, inset, shaded=False):
        """The colour this column has most often down the run (tones within a shade of each other count together), and how often. The ink of an outline is not a colour.
        `shaded`: a face that darkens from top to foot has no tone twice, so take the one with the most like it - a label stuck near its edge is not what it is made of."""
        count = {}
        for y in run:
            q = (x - s_ * inset, y)
            if q in body and sum(sp[q[0], q[1]][:3]) > 70:
                c_ = sp[q[0], q[1]][:3]
                count[c_] = count.get(c_, 0) + 1
        if not count:
            return None, 0
        alike = lambda c_: sum(v for (o_, v) in count.items() if near(o_, c_))
        best_ = max(sorted(count), key=alike if shaded else (lambda c_: count[c_]))
        return best_, alike(best_)

    def parts(x, run, s_):
        """One edge can belong to two things standing on each other (a red crate on a green one, a dresser's rack on its cupboard): cut it where the stile changes colour for good."""
        segs = []
        for y in run:
            c_ = sp[x - s_, y][:3] if (x - s_, y) in body else None
            if segs and (c_ is None or segs[-1][0] is None or near(segs[-1][0], c_)):
                segs[-1][1].append(y)
            else:
                segs.append([c_, [y]])
        big = [g for g in segs if len(g[1]) >= 0.35 * len(run)]
        if len(big) < 2:
            return [run]
        cut = big[1][1][0]
        return [[y for y in run if y < cut], [y for y in run if y >= cut]]
    for ((x, s_), ys) in runs.items():
        ys.sort()
        k = 0
        while k < len(ys):
            j = k
            while j + 1 < len(ys) and ys[j + 1] == ys[j] + 1:
                j += 1
            whole = ys[k:j + 1]
            k = j + 1
            if len(whole) < 9:
                continue                                       # a cornice's end, a rounded corner, a foot: its own colour
            for run in parts(x, whole, s_):
                main = own[:3] if own is not None else None
                for shaded in (False, True):
                    if main is not None:
                        break
                    (stile, n1), (face, n2) = most(x, run, s_, 1, shaded), most(x, run, s_, 2, shaded)
                    if face is not None and n2 >= 0.4 * len(run) and (stile is None or n1 < 0.4 * len(run) or (kin(face, stile) and lum(face) >= 0.8 * lum(stile))):
                        main = face
                    elif stile is not None and n1 >= 0.3 * len(run):
                        main = stile
                if main is None:
                    continue                                   # no one colour to be had: leave it as drawn

                def its_own(y):                                # is this row the carcass itself (its stile or its face), or something laid over / under it?
                    return own is not None or any((x - s_ * n_, y) in body and near(sp[x - s_ * n_, y], main) for n_ in (1, 2))
                band = max(4, len(run) // 3)
                lo = next((i for i in range(min(band, len(run) - 2)) if all(its_own(run[i + n_]) for n_ in range(3))), 0)                     # the worktop's edge, a cap: down to where the carcass itself begins
                hi = len(run) - 1 - next((i for i in range(min(band, len(run) - 2)) if all(its_own(run[-1 - i - n_]) for n_ in range(3))), 0)   # the plinth: up from the foot to its last row
                for i in range(lo, hi + 1):
                    out[(x, run[i])] = main + (255,)
    return out


def _setback_render(fn, depth, top, x_range, vpx, rake, forward, plain_side=False, above=False):
    lyr = Canvas(bg=(0, 0, 0, 0), seed=11)
    push_light_offset(0, depth + forward)
    try:
        fn(lyr)
    finally:
        pop_light_offset()
    sp = lyr.px
    opaque = set()
    for y in range(H):
        for x in range(W):
            if sp[x, y][3] == 255:
                opaque.add((x, y))
    back = SEAM_Y + forward                        # where its back stands
    body = set()
    ytop = top if top is not None else min((y for (x, y) in opaque), default=0)
    for (x, y) in opaque:
        if y >= ytop and (x_range is None or x_range[0] <= x <= x_range[1]):
            body.add((x, y))
    if top is not None and not above:              # what stands ON the piece is drawn after it, with TopFace: drawn inside it, the raked top cuts it in two at its foot (round 59: 36 of them were)
        over = sorted((y, x) for (x, y) in opaque if y < top and (x_range is None or x_range[0] <= x <= x_range[1]))
        if over:
            raise ValueError('a set-back piece draws %d px above its own top (row %d; the highest at x %d, y %d): draw what stands on it afterwards with TopFace, or lower `top`' % (
                len(over), top, over[0][1], over[0][0]))
    k = back / float(back + depth)                 # the back face's scale toward the vanishing point
    ky = 1 - (1 - k) * rake                    # a touch more rake on the tops so they read
    # the outline: the darkest colour ON THE PIECE'S OWN EDGE (round 19: the darkest pixel anywhere
    # picked up a jar's shadow inside an open fridge and outlined the fridge in red)
    edge_px = [(x, y) for (x, y) in body
               if any((x + dx, y + dy) not in body for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    outline_col = min((sp[x, y] for (x, y) in (edge_px or body)), key=lambda p_: p_[0] + p_[1] + p_[2]) if body else (0, 0, 0, 255)

    def inward(x, y, dx, dy):
        # the face colour: step in past the outline to the body's own colour
        for n_ in (2, 1, 0):
            q_ = (x + dx * n_, y + dy * n_)
            if q_ in body:
                return sp[q_[0], q_[1]]
        return sp[x, y]
    sides = _side_colours(sp, body, vpx, plain_side if isinstance(plain_side, tuple) else None) if plain_side else {}
    best = {}                                      # output pixel -> (t, colour): nearest wins
    for (x, y) in body:
        up = (x, y - 1) not in body
        lft = (x - 1, y) not in body
        rgt = (x + 1, y) not in body
        if up:
            col = shade(inward(x, y, 0, 1), 1.12)          # the top, lit from above
        elif rgt and x < vpx:
            col = shade(sides.get((x, y)) or inward(x, y, -1, 0), 0.62)         # a right-facing side: away from the light
        elif lft and x > vpx:
            col = shade(sides.get((x, y)) or inward(x, y, 1, 0), 0.80)          # a left-facing side: toward it
        else:
            col = shade(sp[x, y], 0.66)
        py = y + depth + forward
        mag = ((x - vpx) ** 2 + py ** 2) ** 0.5 * (1 - k) * rake
        n = int(mag * 2) + 2
        for i in range(1, n + 1):
            t = i / float(n)
            q = (int(round(vpx + (x - vpx) * (1 - t * (1 - k)))), int(round(py * (1 - t * (1 - ky)))))
            if 0 <= q[0] < W and 0 <= q[1] < H and (q not in best or best[q][0] > t):
                best[q] = (t, col)
    ext = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ep = ext.load()
    for (q, (t, col)) in best.items():
        ep[q[0], q[1]] = col[:3] + (255,)
    front = {(x, y + depth + forward) for (x, y) in opaque}
    for q in best:                                 # re-outline the new silhouette (top + side)
        for (dx, dy) in ((0, -1), (-1, 0), (1, 0)):
            nq = (q[0] + dx, q[1] + dy)
            if nq not in best and nq not in front:
                ep[q[0], q[1]] = outline_col[:3] + (255,)
                break
    return ext, lyr.img, opaque


# --- A TRUE-PERSPECTIVE BOX (owner round 15 — "this toilet looks like it is painted onto the
# background"): for pieces whose shape matters (a toilet, a basin, a bath), describe it in WALL
# coordinates (x, y as if drawn flat on the back wall; y 100 = the floor) plus how far it stands
# out from the wall (depth d, px of floor), and project: a point d px out is scaled by (100 + d) / 100
# about the vanishing point (VP_X, the ceiling line y 0). So a floor-standing piece's feet land on
# y 100 + d, its top shows (we look down on it), and the side facing the room's middle shows.
class TopFace:
    """The TOP of a piece that came forward, as a place to draw ON (round 59). `setback` (and the furniture library's `_lean`) lays the body `shift` px forward and joins its front edge to
    the wall: what lies IN that surface - a basin let into a worktop, the rings of a hob, a runner - belongs to neither the body nor the things standing on it, and was drawn as a strip on
    the front edge (a kitchen's sink was a lit line across the lip) or stood up on the back one. Points are given as (x, t): x in wall coordinates, t = 0 at the front edge, 1 against the
    wall. `top`, `shift`, `rake` = what the setback was given / returned."""

    def __init__(self, top, shift, rake=1.0, vpx=VP_X, forward=0):
        back = float(SEAM_Y + forward)
        self.k = back / (back + shift)
        self.front = float(top + shift + forward)                      # the screen row of the front edge (the body's own first row)
        self.back = self.front * (1 - (1 - self.k) * rake)             # ... and of the edge at the wall
        self.vpx = vpx

    def row(self, t):
        return int(round(self.front - t * (self.front - self.back)))

    def x_at(self, x, y):
        t = (self.front - y) / max(1e-6, self.front - self.back)
        return int(round(self.vpx + (x - self.vpx) * (1 - t * (1 - self.k))))

    def rows(self, t0=0.0, t1=1.0):
        """The screen rows of the band t0 (near) .. t1 (far), far one first; the front lip's own row and the outline behind the back edge are never in it."""
        import math
        hi = min(int(math.ceil(self.front)) - 1, int(round(self.front - t0 * (self.front - self.back))) - (1 if t0 <= 0 else 0))
        lo = max(int(math.ceil(self.back)), int(round(self.front - t1 * (self.front - self.back))))
        return list(range(lo, hi + 1))

    def fill(self, c, x0, x1, t0, t1, col):
        for y in self.rows(t0, t1):
            c.hline(self.x_at(x0, y), self.x_at(x1, y), y, col)


def side_by_side(fn, jobs):
    """fn(job) for every job, their results in order, up to four at a time: the big generators (furn_build, corridor) take a minute or two on one core. Every job draws from its own seed,
    so how many run at once changes nothing. ART_JOBS=1, or a system that cannot fork (Windows), draws them one after another. `fn` is a module's own top-level function."""
    import multiprocessing
    jobs = list(jobs)
    n = int(_os.environ.get('ART_JOBS', min(4, _os.cpu_count() or 1)))
    if n > 1 and len(jobs) > 4 and 'fork' in multiprocessing.get_all_start_methods():
        with multiprocessing.get_context('fork').Pool(n) as pool:
            for r in pool.imap(fn, jobs, chunksize=1):
                yield r
    else:
        for j in jobs:
            yield fn(j)


def pp(x, y, d, vpx=VP_X):
    """Wall-coord point (x, y) brought d px out from the back wall → art coords (floats)."""
    s = (SEAM_Y + d) / float(SEAM_Y)
    return (vpx + (x - vpx) * s, y * s)


def door_quad(hinge_x, y_top, y_bot, width, angle_deg, front_d, vpx=VP_X, closed_dir=-1):
    """A HINGED DOOR in true perspective (owner round 34: "the fridge door is lacking proportion").
    The piece's FRONT plane is at art coords (x, y_top..y_bot) — already set back `front_d` px — and
    the door hangs on its edge at `hinge_x`. `angle_deg` = how far it is swung from CLOSED (closed lies
    along the front plane toward `closed_dir`, -1 = the door closes leftward off a right hinge).
    The free edge is `width*sin(a)` NEARER the camera and `width*cos` out sideways; a point `e` nearer
    scales about the vanishing point by (SEAM+front_d+e)/(SEAM+front_d) — so the free edge is TALLER and
    LOWER than the hinge edge, and the whole door foreshortens.  Returns {x0, x1, n, top0, bot0, top1,
    bot1} (columns x0..x1; the hinge column's / free column's top + bottom y)."""
    import math
    a = math.radians(angle_deg)
    dx = closed_dir * width * math.cos(a)               # closed (a=0) lies along closed_dir; 180 lies flat the other way
    e = width * math.sin(a)
    base = float(SEAM_Y + front_d)
    s = (base + e) / base
    fx = vpx + ((hinge_x + dx) - vpx) * s
    return {'x0': hinge_x, 'x1': int(round(fx)), 'n': abs(int(round(fx)) - hinge_x) + 1,
            'top0': y_top, 'bot0': y_bot, 'top1': y_top * s, 'bot1': y_bot * s, 's': s, 'dir': 1 if fx >= hinge_x else -1}


def quad_cols(c, src, q):
    """Paste the flat image `src` (authored at the door's final pixel width n) onto canvas `c` as the
    quad from door_quad: column by column from the hinge edge (src col 0) to the free edge (src col
    n-1), each squeezed vertically to its own top..bottom (linear in x). Nearest-neighbour, so it
    stays pixel art."""
    n, d = q['n'], q['dir']
    sp = src.img.load()
    sw, sh = src.w, src.h
    for j in range(n):
        t = j / float(max(1, n - 1))
        top = q['top0'] + (q['top1'] - q['top0']) * t
        bot = q['bot0'] + (q['bot1'] - q['bot0']) * t
        x = q['x0'] + d * j
        sx = min(sw - 1, int(round(t * (sw - 1))))
        y0, y1 = int(round(top)), int(round(bot))
        for y in range(y0, y1 + 1):
            v = (y - top) / max(1e-6, (bot - top))
            sy = min(sh - 1, max(0, int(v * sh)))
            px_ = sp[sx, sy]
            if px_[3]:
                c.put(x, y, px_)


def _ip(p_):
    return (int(round(p_[0])), int(round(p_[1])))


def pbox(c, x0, y0, x1, y1, d0, d1, front, top=None, side=None, out=None, vpx=VP_X):
    """A box: wall-coord rect x0..x1 × y0..y1 filling depths d0..d1 out from the wall. Draws the
    side facing the vanishing point, the top, then the front; `out` outlines the silhouette.
    Returns the projected corners {'fl','fr','fbl','fbr','bl','br'} (front-top-left, front-top-right,
    front-bottom-left, front-bottom-right, back-top-left, back-top-right) for decoration."""
    top = top if top is not None else shade(front, 1.12)
    side = side if side is not None else shade(front, 0.72)
    fl, fr = _ip(pp(x0, y0, d1, vpx)), _ip(pp(x1, y0, d1, vpx))
    fbl, fbr = _ip(pp(x0, y1, d1, vpx)), _ip(pp(x1, y1, d1, vpx))
    bl, br = _ip(pp(x0, y0, d0, vpx)), _ip(pp(x1, y0, d0, vpx))
    bbl, bbr = _ip(pp(x0, y1, d0, vpx)), _ip(pp(x1, y1, d0, vpx))
    if x1 < vpx:                                   # left of the middle: its right side shows
        c.poly([br, fr, fbr, bbr], side)
    elif x0 > vpx:                                 # right of the middle: its left side shows
        c.poly([bl, fl, fbl, bbl], side)
    c.poly([bl, br, fr, fl], top)
    c.rect(fl[0], fl[1], fbr[0], fbr[1], front)
    if out is not None:
        c.line(bl[0], bl[1], br[0], br[1], out)
        c.line(fl[0], fl[1], bl[0], bl[1], out)
        c.line(fr[0], fr[1], br[0], br[1], out)
        if x1 < vpx:
            c.line(br[0], br[1], bbr[0], bbr[1], out)
            c.line(bbr[0], bbr[1], fbr[0], fbr[1], out)
        elif x0 > vpx:
            c.line(bl[0], bl[1], bbl[0], bbl[1], out)
            c.line(bbl[0], bbl[1], fbl[0], fbl[1], out)
        c.hline(fl[0], fr[0], fl[1], out)
        c.hline(fbl[0], fbr[0], fbl[1], out)
        c.vline(fl[0], fl[1], fbl[1], out)
        c.vline(fr[0], fr[1], fbr[1], out)
    return {'fl': fl, 'fr': fr, 'fbl': fbl, 'fbr': fbr, 'bl': bl, 'br': br}


def pellipse(c, cx, y, d0, d1, rx, col, vpx=VP_X):
    """A flat horizontal ellipse (a seat, a basin rim, a stool top) at wall-height y, spanning depths
    d0..d1 out from the wall, rx wide (wall coords), seen from above in perspective."""
    dm = (d0 + d1) / 2.0
    ccx, _ = pp(cx, y, dm, vpx)
    ya, yb = pp(cx, y, d0, vpx)[1], pp(cx, y, d1, vpx)[1]
    s = (SEAM_Y + dm) / float(SEAM_Y)
    c.ellipse(ccx, (ya + yb) / 2.0, rx * s, max(0.6, (yb - ya) / 2.0), col)
    return (ccx, (ya + yb) / 2.0, rx * s, (yb - ya) / 2.0)


def _setback_anchor(ax, ay):
    """How far an anchor at (ax, ay) moves: the depth of the set-back piece it sits on (0 if none)."""
    for (opaque, depth, top, on_top) in SETBACKS:
        if (ax, ay) in opaque:
            return on_top if (top >= 0 and ay < top) else depth
    return 0


# --- one entry point for every module script -------------------------------------------------
BALCONY_BOX = (PAD + 4, 0, PAD + 96, H - 1)      # where a balcony-capable module's balcony doors go (study/dining): module x 4..96


# The BACK (scavenge) PLANE (scripts/room.gd BACK_PLANE_RISE / back_plane_spot.gd): the player steps
# up to stand at a set-back piece with its feet at local y 115 (world 339), centred on the cluster of
# its spawned 'bp' nodes (nodes within BACK_SPOT_CLUSTER px share a spot). Set-back furniture stands
# at ~101, front furniture at ~114-118 — so a column that is NOT bare floor all the way through rows
# BP_ROWS is a front piece standing exactly where the player would stand (owner round 13b: "wherever
# you're placing these higher up furnitures, y planes will need to be developed to allow the player
# to move up and scavenge"). Rugs start lower, set-back shadows stop higher, so neither trips it.
BP_ROWS = range(102, 115)
BP_HALF_W = 13                  # the player's half-width up there: MEASURED — the idle body is 28-30px
                                # wide (collision capsule r 13) x the plane's 0.89 scale ~ 25-26px
BP_CLUSTER = 40                 # room.gd BACK_SPOT_CLUSTER


def _bp_centres(anchors):
    xs = sorted(ax for (an, ax, ay, fl_) in anchors if 'bp' in fl_)
    centres = set(xs)
    for i in range(len(xs)):                        # any spawned sub-cluster: centres in between too
        for j in range(i + 1, len(xs)):
            if all(xs[k + 1] - xs[k] <= BP_CLUSTER for k in range(i, j)):
                centres.add((xs[i] + xs[j]) / 2.0)
    return centres


BP_FEET_ROW = 115                # the player's feet up there (local y)


STAND_ROWS = (BP_ROWS.start, BP_FEET_ROW + 3)      # rows of a step-up spot's stand zone, feet and a little below (local y)


def stand_bands(anchors):
    """The columns of every step-up spot's stand zone (a 1 px margin either side), as (lo, hi) — what nothing lying or standing on the floor
    may occupy in the zone's rows (STAND_ROWS): the character's sprite is drawn over ALL baked art, so a body, a dropped bag or a plank
    there is walked over (owner round 36i / 36k). Used by the nest overlays (bodies, dropped things) and the run looks' floor debris."""
    bands = sorted((max(0, int(cx) - BP_HALF_W - 1), min(MW - 1, int(cx) + BP_HALF_W + 1)) for cx in _bp_centres(anchors))
    merged = []
    for lo, hi in bands:
        if merged and lo <= merged[-1][1] + 1:
            merged[-1] = (merged[-1][0], max(merged[-1][1], hi))
        else:
            merged.append((lo, hi))
    return merged


def check_back_plane_floor_pieces(anchors):
    """A piece lying or standing ON THE FLOOR in front of a back-plane spot is a drawing the player walks OVER: the player sprite is above
    all the room art, so a toppled chair across the stand zone is overdrawn by the character (owner round 36i: "the character walked over
    the chair, clearly demonstrating that it was still a drawn on asset. We cannot have any clipping through or over items"). A LYING
    piece (its whole silhouette is registered) may not touch the columns of the stand zone at any row from the zone's top down; a standing
    piece's FEET may not be in front of the player's feet row within those columns. Returns [(piece, spot x, n_px)]."""
    bad = []
    for cx in sorted(_bp_centres(anchors)):
        lo, hi = int(cx) - BP_HALF_W, int(cx) + BP_HALF_W
        for (name, kind, pts) in FLOOR_PIECES:
            if kind == 'lying':
                hit = [p for p in pts if lo <= p[0] <= hi and p[1] >= BP_ROWS.start]
            else:
                hit = [p for p in pts if lo <= p[0] <= hi and p[1] > BP_FEET_ROW]
            if hit:
                bad.append((name, int(cx), len(hit)))
    return bad


def check_back_plane_clear(img, floor_img, anchors):
    centres = _bp_centres(anchors)
    bad = []
    for cx in sorted(centres):
        for x in range(int(cx) - BP_HALF_W, int(cx) + BP_HALF_W + 1):
            if 0 <= x < W and all(img.getpixel((x, y)) != floor_img.getpixel((x, y)) for y in BP_ROWS):
                bad.append((int(cx), x))
                break
    return bad


# A FRONT node is reached from the walking line, so it sits no higher than about the player's head (owner round 33: the gilt
# bathroom's mirror node, at y 48, "is too high for the standard Y plane"). Step-up ("bp") nodes may go up to the node line, 40.
FRONT_NODE_MIN_Y = 66


def register_floor_piece(name, kind, pixels):
    ox, oy = _LIGHT_OFF[-1]                      # a piece drawn inside furn.moved() / a shifted layer registers where it is finally SEEN (docs/MODULE_WIDTH.md)
    if ox or oy:
        pixels = {(x + ox, y + oy) for (x, y) in pixels}
    FLOOR_PIECES.append((name, kind, set(pixels)))


def _remove_asset(fp):
    """Delete a generated PNG and its Godot .import file together — an orphaned .import makes ResourceLoader.exists() say yes to a file
    that is gone, and the engine then draws the OLD texture from its cache (found when dining E's chair was moved: its over layer lived on)."""
    import os
    for f in (fp, fp + '.import'):
        if os.path.exists(f):
            os.remove(f)


# THE WALKING LINE (owner round 45b: "player standing on the… things that are flat on the floor", "the chair is way too close so it looks like
# player is clipping through", "polish requires items have physical presence instead of something that is walked over"): the player (feet row
# 129, the LANE) and every enemy draw over ALL baked art, so anything standing or lying on the lane reads as walked over / clipped through.
# So a piece registered as standing / lying on the floor is either entirely BEHIND the walking band — its lowest row is LANE_CLEAR_ROW (122) or
# higher up — or entirely IN FRONT of it — its highest row is LANE_FRONT_ROW (131) or lower down, and then finish_module cuts it out as a
# COLOURED overlay (`<name>_over.png`, `_over_r2.png`, `_over_r3.png` — one per look, cut from that look's own finished art so the dust and
# darkening match) which scripts/room.gd lays above the actors (`OverArt`), so the player walks BEHIND it. Anything straddling the band is
# refused. (Dropped objects in the nest overlays follow the same rule: tools/art/nest.py OBJECT_BASE_MAX.)
LANE_ROW = 129
LANE_CLEAR_ROW = 122
LANE_FRONT_ROW = 131


def _lane_violations(pieces):
    """[(name, kind, lowest row, highest row)] of the pieces that stand or lie ON the walking band."""
    bad = []
    for (pn, kind, pts) in pieces:
        if pts:
            low = max(q[1] for q in pts)
            high = min(q[1] for q in pts)
            if low > LANE_CLEAR_ROW and high < LANE_FRONT_ROW:
                bad.append((pn, kind, low, high))
    return bad


def _over_of(pieces):
    px = set()
    for (_name, _kind, pts) in pieces:
        if pts and min(q[1] for q in pts) >= LANE_FRONT_ROW:
            px |= pts
    return px


def _write_over(root, name, suffix, pixels):
    """assets/rooms/<name>_over<suffix>.png — the art's own pixels where an over piece is, transparent elsewhere; no pixels = no file.
    `suffix` is '' (first look), '_r2' or '_r3': the cut comes from that look's finished art on disk."""
    import os
    fp = os.path.join(root, 'assets', 'rooms', name + '_over' + suffix + '.png')
    if not pixels:
        _remove_asset(fp)
        return
    src = Image.open(os.path.join(root, 'assets', 'rooms', name + suffix + '.png')).convert('RGBA')
    im = Image.new('RGBA', src.size, (0, 0, 0, 0))
    for (x, y) in pixels:                                  # module-space pixels
        if 0 <= x < src.width and 0 <= y < src.height:
            im.putpixel((x, y), src.getpixel((x, y)))
    im.save(fp)


def check_floor_pieces():
    """Pieces that touch the floor must not occupy the same floor: a toppled chair lying across a table
    leg's foot, two chairs on one spot. Returns the offending pairs [(a, b, n_px, first_px)]."""
    bad = []
    for i, (na, ka, pa) in enumerate(FLOOR_PIECES):
        for (nb, kb, pb) in FLOOR_PIECES[i + 1:]:
            if ka == 'feet' and kb == 'feet':
                continue                      # two standing pieces' feet never need to be compared
            both = pa & pb
            if both:
                bad.append((na, nb, len(both), min(both)))
    return bad


def _diff_layer(before, after):
    """The pixels `after` changed from `before` (a drawing step's own contribution), as a transparent RGBA layer."""
    lay = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    n = 0
    for y in range(H):
        for x in range(W):
            p_ = after.getpixel((x, y))
            if p_ != before.getpixel((x, y)):
                lay.putpixel((x, y), p_)
                n += 1
    return lay, n


def finish_module(name, room_type, seed, wall_fn, floor_fn, build_fn, anchors, strip_fn=None, per_run=None,
                  front_fn=None, front_strip_fn=None, window='LR'):
    """Render, check and export one module variant, and write its scene.

    wall_fn(c)  — the bare wall (wall + decay): the reference the window/edge checks compare to.
    floor_fn(c) — the floor alone (exported as <name>_floor.png, must repeat every 32px).
    build_fn(c) — everything (wall, floor, furniture) EXCEPT the balcony-strip furniture.
    strip_fn(c) — balcony-capable rooms only: the furniture standing in the balcony strip
                  (x 4..96); exported separately as <name>_strip.png so room.gd can hide it (and
                  its nodes) on a balcony slot.
    anchors     — [(node_name, x, y, flags)], flags 'bp' back plane / 's' balcony strip.
    front_fn / front_strip_fn — pieces drawn IN FRONT OF THE WINDOW (owner round 36e: "there is never anything blocking part
                  or all of the view of the windows"). They are exported as their own layers, <name>_front.png and
                  <name>_front_strip.png (the strip one hides with the strip on a balcony slot), which room.gd draws ABOVE the
                  runtime window, so a table / wardrobe may stand across a window. Everything else (the checks, the nodes, the
                  nest overlays, the blueprints) sees them as part of the room; ONLY the runtime-window-box rule is waived for
                  them (the Art itself still keeps its window boxes bare — the window is drawn over it).
    per_run     — optional per_run(run): called before REBUILDING the module for runs 2 and 3 (and
                  with 1 after), so furniture can change between runs (a chair knocked back and
                  bloodied — chair3d.RUN). The run looks then age THOSE images, and every node is
                  checked to still sit on something drawn in them. None = the run looks age run 1.
    """
    import os
    import sys
    from modscene import write_scene, BALCONY_TYPES, ROOT
    LIGHTS.clear()
    ANIMS.clear()
    main = Canvas(seed=seed)
    build_fn(main)
    main_lights = list(LIGHTS)
    main_anims = list(ANIMS)
    LIGHTS.clear()
    SETBACKS.clear()
    OVERHANGS.clear()
    FLOOR_PIECES.clear()
    OPEN_PARTS.clear()
    full = Canvas(seed=seed)
    build_fn(full)
    n_main = len(LIGHTS)
    n_pm = len(FLOOR_PIECES)                       # registered floor pieces of the room proper …
    if strip_fn is not None:
        strip_fn(full)
    n_ps = len(FLOOR_PIECES)                       # … and of the balcony strip (it only exists on a slot with no balcony)
    strip_lights = LIGHTS[n_main:]
    n_after_strip = len(LIGHTS)
    nofront = full.img.copy()                      # everything except the front layers: what the window-box rule judges
    front_img, front_strip_img = None, None
    if front_fn is not None:
        snap = full.img.copy()
        front_fn(full)
        front_img, n_fp = _diff_layer(snap, full.img)
        if not n_fp:
            front_img = None
    if front_strip_fn is not None:
        snap = full.img.copy()
        front_strip_fn(full)
        front_strip_img, n_fs = _diff_layer(snap, full.img)
        if not n_fs:
            front_strip_img = None
    front_lights = LIGHTS[n_after_strip:]
    open_parts = dict(OPEN_PARTS)                  # (the later runs' looks build the room again)
    # nodes on a set-back piece come forward with it (setback())
    anchors = [(an, ax, ay + _setback_anchor(ax, ay), fl_) for (an, ax, ay, fl_) in anchors]
    lights = [(x, y, k, '') for (x, y, k) in main_lights] + [(x, y, k, 's') for (x, y, k) in strip_lights] \
        + [(x, y, k, '') for (x, y, k) in front_lights]
    bare = Canvas(seed=seed)
    wall_fn(bare)
    bare_floor = Canvas(seed=seed)
    wall_fn(bare_floor)
    floor_fn(bare_floor)
    errs = []
    hidden = check_wall_decor(full.pre_floor, bare.img, full.img, marks=full.marks)
    for (bb, cov, tot, hb) in hidden:
        msg = 'wall decor %s is covered / crowded by something drawn later (%d px, at %s) — hang it clear' % (bb, cov, hb)
        if os.environ.get('DECOR_REPORT'):
            print('  DECOR %s: %s' % (name, msg))
        else:
            errs.append(msg)
    for (na, nb, n_, at) in check_floor_pieces():
        msg = 'floor pieces clip: %s and %s share %d px (first at %s) — stand them apart' % (na, nb, n_, at)
        if os.environ.get('CLIP_REPORT'):
            print('  CLIP %s: %s' % (name, msg))
        else:
            errs.append(msg)
    for (pn, spot, n_) in check_back_plane_floor_pieces(anchors):
        msg = '%s lies / stands where the player steps up at x%d (%d px) — the character would walk over it; move it clear of the spot' % (pn, spot, n_)
        if os.environ.get('CLIP_REPORT'):
            print('  CLIP %s: %s' % (name, msg))
        else:
            errs.append(msg)
    for (pn, kind, low, high) in _lane_violations(FLOOR_PIECES):
        msg = ('%s (%s) stands / lies on the walking band (rows %d..%d; lane 129): move it back so its lowest row is %d or higher up, or fully in '
               'front (highest row %d or lower down) — owner round 45b: "player standing on the paint cans… the chair is way too close so it looks '
               'like player is clipping through"') % (pn, kind, high, low, LANE_CLEAR_ROW, LANE_FRONT_ROW)
        if os.environ.get('CLIP_REPORT'):
            print('  LANECLEAR %s: %s' % (name, msg))
        else:
            errs.append(msg)
    if os.environ.get('LANE_REPORT'):
        # audit: every piece registered as lying / standing on the floor, with the rows it covers
        for (pn, kind, pts) in FLOOR_PIECES:
            ys_ = [q[1] for q in pts]
            xs_ = [q[0] for q in pts]
            print('  LANE %s: %s (%s) rows %d..%d x %d..%d' % (name, pn, kind, min(ys_), max(ys_), min(xs_), max(xs_)))
    if os.environ.get('LANE_REPORT'):
        # everything drawn that is NOT bare floor and NOT flat (a rug, a stain, a shadow) in the rows from just below the lane-clear line to a
        # little past the lane — registered or not. These are the things the player walks over; the registered ones are refused above, this
        # lists the unregistered ones (bags, boxes, bins, tins drawn straight onto the canvas)
        import nest as _nest
        b_, flat_, _clear = _nest._masks(full.img, bare_floor.img, FLAT_PIECES.get(id(full), {}))
        pts_ = [(x, y) for y in range(LANE_CLEAR_ROW + 1, 139) for x in range(8, W - 8) if not b_[x][y] and not flat_[x][y]]
        if pts_:
            print('  LANEBAND %s: %d px of standing art in rows %d..138, x %d..%d, rows %d..%d' % (
                name, len(pts_), LANE_CLEAR_ROW + 1, min(p[0] for p in pts_), max(p[0] for p in pts_), min(p[1] for p in pts_), max(p[1] for p in pts_)))
    if os.environ.get('FRONT_REPORT'):
        # everything drawn (not floor) in front of a step-up spot's player, below the feet row: rugs / shadows / marks show up too — a list to LOOK at
        for cx in sorted(_bp_centres(anchors)):
            n_ = 0
            for x in range(int(cx) - BP_HALF_W, int(cx) + BP_HALF_W + 1):
                for y in range(BP_FEET_ROW + 1, 134):
                    if 0 <= x < W and full.img.getpixel((x, y)) != bare_floor.img.getpixel((x, y)):
                        n_ += 1
            print('  FRONT %s spot x%d: %d drawn px below the feet row' % (name, int(cx), n_))
    bad = check_window_boxes(nofront, bare.img, window)
    if bad:
        errs.append('furniture inside a runtime window box: %s' % bad[:6])
    win_x = None
    if window in ('L', 'R'):
        win_x, sliced = hang_window(nofront, bare.img, window, opened_cells(open_parts))
        if sliced:
            errs.append('the window frame slices what stands / hangs beside it wherever it goes along its wall (best x %d: %d px, columns %d..%d, rows %d..%d) - make room for it' % (
                win_x - PAD, len(sliced), min(q[0] for q in sliced) - PAD, max(q[0] for q in sliced) - PAD, min(q[1] for q in sliced), max(q[1] for q in sliced)))
    edge = check_edge_columns(full.img, bare.img)
    if edge:
        errs.append('furniture in the side-wall sample columns: %s' % edge[:6])
    if room_type in BALCONY_TYPES:
        x0, y0, x1, y1 = BALCONY_BOX
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if main.img.getpixel((x, y)) != bare_floor.img.getpixel((x, y)):
                    errs.append('balcony strip (x %d..%d) must be bare in the main art — put it in strip_fn: (%d,%d)' % (x0, x1, x, y))
                    break
            else:
                continue
            break
    elif strip_fn is not None:
        errs.append('only balcony-capable rooms have a strip')
    holes = [(x, y) for y in range(H) for x in range(PAD, PAD + MW) if main.img.getpixel((x, y))[3] != 255]
    if holes:
        errs.append('transparent pixels in the art (they show the grey placeholder in game): %s' % holes[:6])
    fl = save_floor_strip(floor_fn, name, ROOT, seed=seed)
    if not floor_is_periodic(fl):
        errs.append('the (flat) floor must repeat every 32px')
    # nodes: on furniture, below the window line, the right side of the strip, enough in front
    n_front = 0
    n_main = 0
    for (an, ax, ay, fl_) in anchors:
        in_strip = 's' in fl_.replace('bp', '')
        if ay < 40:
            errs.append('%s: y %d is above the window line (>= 40)' % (an, ay))
        if 'bp' not in fl_ and ay < FRONT_NODE_MIN_Y:
            errs.append('%s: a FRONT node at y %d is out of reach from the walking line (>= %d) — lower it onto what stands '
                        'there, or make it a step-up ("bp") node' % (an, ay, FRONT_NODE_MIN_Y))
        if not (PAD + 6 <= ax <= PAD + MW - 6):
            errs.append('%s: x %d is outside the module frame (design x %d..%d)' % (an, ax, PAD + 6, PAD + MW - 6))
        ref = full if (in_strip or front_fn is not None or front_strip_fn is not None) else main
        if ref.img.getpixel((ax, ay)) == bare_floor.img.getpixel((ax, ay)):
            errs.append('%s at (%d,%d) is not on anything drawn' % (an, ax, ay))
        if room_type in BALCONY_TYPES:
            if in_strip and ax > PAD + 96:
                errs.append('%s: a strip node must sit in x <= %d' % (an, PAD + 96))
            if not in_strip and ax <= PAD + 100:
                errs.append('%s: in the balcony strip — flag it "s"' % an)
        if not in_strip:
            n_main += 1
            if 'bp' not in fl_:
                n_front += 1
    if n_main < 2:
        errs.append('needs >= 2 nodes outside the balcony strip (ANCHOR_RANGES min)')
    if n_front < 2:
        errs.append('needs >= 2 FRONT nodes (reachable from the walking line) — owner round 10')
    for (lx, ly, lk, lf) in lights:
        if not (PAD <= lx < PAD + MW and 0 <= ly < H):
            errs.append('light fixture %s at (%d,%d) is outside the module frame (design x %d..%d)' % (lk, lx, ly, PAD, PAD + MW - 1))
    for a_ in main_anims:
        if not (PAD <= a_[0] < PAD + MW and 0 <= a_[1] < H):
            errs.append('live detail %s at (%d,%d) is outside the module frame' % (a_[2], a_[0], a_[1]))
    if os.environ.get('FLAT_REPORT'):               # audit: pieces standing on the seam with no depth
        runs_, cur_ = [], []
        for x in range(W):
            up = all(full.img.getpixel((x, y)) != bare_floor.img.getpixel((x, y)) for y in (96, 97, 98))
            fwd = any(full.img.getpixel((x, y)) != bare_floor.img.getpixel((x, y)) for y in (104, 105))
            if up and not fwd:
                cur_.append(x)
            elif cur_:
                runs_.append(cur_); cur_ = []
        if cur_:
            runs_.append(cur_)
        runs_ = [(r[0], r[-1]) for r in runs_ if len(r) >= 3]
        if runs_:
            print('FLAT %s: %s' % (name, runs_))
    if OVERHANGS:
        if os.environ.get('OVERHANG_REPORT'):
            print('OVERHANG %s: %s' % (name, sorted(set(OVERHANGS))))
        else:
            errs.append('something stands half off the piece it is on (base x0..x1 at y, unsupported x0..x1): %s' % sorted(set(OVERHANGS))[:6])
        OVERHANGS.clear()
    bp = check_back_plane_clear(full.img, bare_floor.img, anchors)
    if bp and os.environ.get('BP_REPORT'):          # audit mode: list every module, don't stop
        print('BP %s run 1: %s' % (name, bp))
        bp = []
    if bp:
        errs.append('front furniture stands where the player would step up to a back-plane spot '
                    '(spot x, blocked column): %s' % bp)
    if os.environ.get('FRAME_PREVIEW'):               # design-canvas picture + nodes / lights for tools/art/frame_view.py (viewing a room against the module frame without exporting anything)
        import json as _json
        _d = os.environ['FRAME_PREVIEW']
        os.makedirs(_d, exist_ok=True)
        full.img.save(os.path.join(_d, name + '.png'))
        _json.dump({'anchors': anchors, 'lights': lights, 'anims': [list(a_) for a_ in main_anims], 'errors': errs}, open(os.path.join(_d, name + '.json'), 'w'))
    if errs and os.environ.get('FRAME_REPORT'):          # audit: list what does not fit the frame, write nothing more, carry on with the next room
        print('FRAME %s: %d problems' % (name, len(errs)))
        for e_ in errs:
            print('   ' + e_)
        return full
    if errs:
        sys.exit(name + ':\n  ' + '\n  '.join(errs))
    # ---- from here on everything is MODULE space (the frame's columns); the checks above ran on the whole design canvas
    anchors_d = anchors
    anchors = [(an, ax - PAD, ay, fl_) for (an, ax, ay, fl_) in anchors_d]
    lights = [(x - PAD, y, k, f_) for (x, y, k, f_) in lights]
    main_anims = [(a_[0] - PAD,) + tuple(a_[1:]) for a_ in main_anims]
    _write_open_parts(name, open_parts, full.img, ROOT)
    out = os.path.join(ROOT, 'assets', 'rooms', name + '.png')
    prev = os.path.join(ROOT, 'docs', 'art_reference', 'modules')
    frame(main.img).save(out)
    frame(full.img).resize((MW * 4, H * 4), Image.NEAREST).save(os.path.join(prev, name + '_x4.png'))
    if strip_fn is not None:
        s = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        for y in range(H):
            for x in range(W):
                p = nofront.getpixel((x, y))
                if p != main.img.getpixel((x, y)):
                    s.putpixel((x, y), p)
        frame(s).save(os.path.join(ROOT, 'assets', 'rooms', name + '_strip.png'))
    over_main = to_module(_over_of(FLOOR_PIECES[:n_pm]))
    over_by_look = {'': over_main, '_r2': over_main, '_r3': over_main}      # (a run look that rebuilds its furniture overrides its own below)
    if _over_of(FLOOR_PIECES[n_pm:n_ps]):
        sys.exit(name + ': a balcony-strip piece reaches below the lane row — an over layer for the strip is not built yet (tools/art/pixlib.py _over_of)')
    for (suffix, lay) in (('_front', front_img), ('_front_strip', front_strip_img)):
        fp = os.path.join(ROOT, 'assets', 'rooms', name + suffix + '.png')
        if lay is not None:
            frame(lay).save(fp)
        else:
            _remove_asset(fp)
    _node_overlay(frame(full.img), anchors, os.path.join(prev, 'nodes', name + '_nodes.png'))
    import nest                                   # the BREACH-ROOM look of this module (tools/art/nest.py)
    nest.write(name, frame(full.img), frame(bare_floor.img), seed, ROOT, to_module(FLAT_PIECES.get(id(full), {})), keep_clear=stand_bands(anchors))
    per_level = {}

    def _no_strip(img):                           # the room on a balcony slot: its strip's furniture gone, what is drawn in front of the nodes still there
        if strip_fn is None:
            return None
        out = frame(img)
        if front_img is not None:
            out.alpha_composite(frame(front_img))
        return out
    look1 = (frame(full.img), _no_strip(main.img), to_module(FLAT_PIECES.get(id(full), {})), to_module(full.mark_cols))
    cast_looks = {1: look1, 2: look1, 3: look1}
    if per_run is not None:
        for lv in (2, 3):
            per_run(lv)
            FLOOR_PIECES.clear()
            mr = Canvas(seed=seed)
            build_fn(mr)
            n_pm_r = len(FLOOR_PIECES)
            fr = Canvas(seed=seed)
            build_fn(fr)
            k0 = len(FLOOR_PIECES)
            if strip_fn is not None:
                strip_fn(fr)
            k1 = len(FLOOR_PIECES)
            # a run look may knock a piece somewhere else: the same lane rule, and its own over pieces
            for (pn, kind, low, high) in _lane_violations(FLOOR_PIECES):
                sys.exit('%s: run %d look: %s (%s) stands / lies on the walking band (rows %d..%d)' % (name, lv, pn, kind, high, low))
            over_by_look['_r%d' % lv] = to_module(_over_of(FLOOR_PIECES[:n_pm_r]))
            per_level[lv] = (frame(mr.img), frame(fr.img))
            if win_x is not None and window_cut(fr.img, bare.img, win_x)[0]:
                sys.exit('%s: in the run-%d look the window frame slices something (%s)' % (name, lv, window_cut(fr.img, bare.img, win_x)[0][:4]))
            cast_looks[lv] = (frame(fr.img), _no_strip(mr.img), to_module(FLAT_PIECES.get(id(fr), {})), to_module(fr.mark_cols))
            for (an, ax, ay, fl_) in anchors_d:
                ref = fr if 's' in fl_.replace('bp', '') else mr
                if ref.img.getpixel((ax, ay)) == bare_floor.img.getpixel((ax, ay)):
                    sys.exit('%s: %s at (%d,%d) is not on anything drawn in the run-%d look' % (name, an, ax, ay, lv))
            bp = check_back_plane_clear(fr.img, bare_floor.img, anchors_d)
            if bp and os.environ.get('BP_REPORT'):
                print('BP %s run %d: %s' % (name, lv, bp))
                bp = []
            if bp:
                sys.exit('%s: in the run-%d look, front furniture stands where the player would step up '
                         'to a back-plane spot (spot x, blocked column): %s' % (name, lv, bp))
        per_run(1)
    import growth_map                             # where vegetation may grow here (tools/art/growth_map.py)
    growth_map.write(name, [frame(full.img)] + [v[1] for v in per_level.values()], frame(bare_floor.img), ROOT)
    import baked_objects                          # what the picture is made of, measured (tools/art/baked_objects.py): the flat-drawing audit reads it
    baked_objects.write(name, frame(full.img), frame(bare_floor.img), ROOT, frame(main.img))
    import room_cast                              # the shadows its furniture throws on the wall and leaves under its feet (tools/art/room_cast.py), a layer of its own
    room_cast.write(name, cast_looks, frame(bare_floor.img), WIN_INSET, ROOT)
    runs = run_looks(name, ROOT, frame(main.img), frame(nofront), frame(bare.img), frame(bare_floor.img), floor_fn, seed, strip_fn is not None,
                     per_level=per_level, keep_clear=stand_bands(anchors))
    for look, px_ in over_by_look.items():
        _write_over(ROOT, name, look, px_)
    sheet = Image.new('RGBA', (MW * 2, H * 2 * 3), (0, 0, 0, 255))
    for i, im in enumerate((frame(full.img), runs[2], runs[3])):
        sheet.paste(im.resize((MW * 2, H * 2), Image.NEAREST), (0, H * 2 * i))
    os.makedirs(os.path.join(prev, 'runs'), exist_ok=True)
    sheet.save(os.path.join(prev, 'runs', name + '_runs.png'))
    _note_window_side(name, window if win_x is None or win_x - PAD in (WIN_INSET, MW - WIN_INSET) else '%s%d' % (window, win_x - PAD))
    write_scene(name, room_type, anchors, strip=strip_fn is not None, lights=lights, anims=main_anims)
    print('wrote', name, '(%d nodes, %d front, %d lights)' % (len(anchors), n_front, len(lights)))
    return full


def _note_window_side(name, window):
    """assets/rooms/window_sides.json: which wall(s) a baked module variant keeps bare for the runtime window ('L', 'R' or 'LR'), and the column its middle hangs on where that is not the
    usual one ('L59': hang_window); the game takes a flat's window from it (WorldState.window_side_of / window_x_of)."""
    import json
    import os
    from modscene import ROOT as _R
    path = os.path.join(_R, 'assets', 'rooms', 'window_sides.json')
    import shared_json
    shared_json.update(path, lambda data: data.update({name: window}), lambda data: json.dumps(data, indent=1, sort_keys=True) + '\n')


def _node_overlay(img, anchors, path):
    import os
    from PIL import ImageDraw
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im = img.convert('RGBA')
    im = im.resize((im.width * 4, im.height * 4), Image.NEAREST)
    d = ImageDraw.Draw(im)
    for (an, x, y, fl_) in anchors:
        c = (80, 160, 255) if 'bp' in fl_ else (255, 200, 40)
        if 's' in fl_.replace('bp', ''):
            c = (120, 230, 120)
        d.ellipse((x * 4 - 9, y * 4 - 9, x * 4 + 9, y * 4 + 9), outline=c, width=3)
        d.text((x * 4 + 11, y * 4 - 6), an.replace('anchor_', ''), fill=c)
    im.save(path)


# --- the runs: the same room, more ruined -----------------------------------------------------
# Run 2 (afternoon) and run 3 (night) show the SAME furniture in a worse state: the building has
# been rotting since the morning. Generated from the variant's own layers so every variant gets it:
#   wall  — darker, damp blooms with tide lines, cracks, peeled paper, (run 3) holes to the lath,
#           black mould, blood;
#   floor — periodic grime (identical in the floor-only export, so the doorway wedges match) plus
#           debris + stains on the room's own floor;
#   furniture — a little darker and dustier.
# Written as <name>_r2 / _r3 (.png, _floor.png, _strip.png); room._apply_run_art swaps them in.
DECAY = {2: dict(wall=0.93, furn=0.95, floor=0.95, damp=2, cracks=2, peel=1, holes=0, blood=1,
                 mould=0.0, debris=7, stains=2, grime=0.10),
         3: dict(wall=0.85, furn=0.88, floor=0.88, damp=4, cracks=5, peel=3, holes=2, blood=3,
                 mould=0.35, debris=16, stains=5, grime=0.22)}


def _mul(p, f):
    return (int(p[0] * f), int(p[1] * f), int(p[2] * f), p[3])


def _floor_grime(img, y0, level, dirt):
    """A 32px-periodic grime + darken over the floor rows (applied identically to the room art's
    visible floor and to the floor-only export)."""
    d = DECAY[level]
    px = img.load()
    w, h = img.size
    for y in range(y0, h):
        for x in range(w):
            p = px[x, y]
            if p[3] == 0:
                continue
            p = _mul(p, d['floor'])
            k = (x * 11 + y * 7 + (y * y) % 3) % 32
            if k < int(32 * d['grime']):
                p = (int(p[0] * 0.8 + dirt[0] * 0.2), int(p[1] * 0.8 + dirt[1] * 0.2), int(p[2] * 0.8 + dirt[2] * 0.2), p[3])
            px[x, y] = p


def run_looks(name, root, main_img, full_img, bare_wall_img, bare_floor_img, floor_fn, seed, has_strip,
              per_level=None, keep_clear=(), debris_y0=103):
    import os
    W = main_img.width                       # the MODULE's width (the images handed in are already framed)
    out = {}
    for level in (2, 3):
        d = DECAY[level]
        rng = random.Random(zlib.crc32(("%s:%d:%d" % (name, level, seed)).encode()))
        # this run's own furniture (per_run rebuilds), else run 1's
        base_main, base_full = (per_level or {}).get(level, (main_img, full_img))
        # masks from the layers: WALL = visible bare wall (y < 100), FLOOR = visible bare floor
        m = base_main.copy()
        f = base_full.copy()
        mp, fp = m.load(), f.load()
        wall_px = bare_wall_img.load()
        floor_px = bare_floor_img.load()
        is_wall = [[False] * H for _ in range(W)]
        is_floor = [[False] * H for _ in range(W)]
        mo, fo = base_main.load(), base_full.load()
        in_strip = [[fo[x, y] != mo[x, y] for y in range(H)] for x in range(W)]
        for y in range(H):
            for x in range(W):
                if y < SEAM_Y and mp[x, y] == wall_px[x, y]:
                    is_wall[x][y] = True
                elif y >= SEAM_Y and mp[x, y] == floor_px[x, y]:
                    is_floor[x][y] = True
        # base tone: walls darker, furniture a little darker (floor via the periodic grime)
        for img, pxs in ((m, mp), (f, fp)):
            for y in range(H):
                for x in range(W):
                    if is_wall[x][y] and pxs[x, y] == wall_px[x, y]:
                        pxs[x, y] = _mul(pxs[x, y], d['wall'])
                    elif not is_floor[x][y] or pxs[x, y] != floor_px[x, y]:
                        pxs[x, y] = _mul(pxs[x, y], d['furn'])
        dirt = (58, 46, 34)
        for img in (m, f):
            fl_img = img.crop((0, SEAM_Y, W, H))
            _floor_grime(fl_img, 0, level, dirt)
            fl_px = fl_img.load()
            px = img.load()
            for y in range(SEAM_Y, H):
                for x in range(W):
                    if is_floor[x][y] and px[x, y] == floor_px[x, y]:
                        px[x, y] = fl_px[x, y - SEAM_Y]
        cv = Canvas(seed=seed)
        cv.img = m
        cv.px = mp
        cf = Canvas(seed=seed)
        cf.img = f
        cf.px = fp

        def on_wall(x, y):
            return 8 <= x <= W - 9 and 6 <= y < SEAM_Y - 1 and is_wall[x][y]

        def put_both(x, y, col):
            if on_wall(x, y):
                cv.put(x, y, col)
                if not in_strip[x][y]:
                    cf.put(x, y, col)

        def floor_put(x, y, col):
            if 0 <= x < W and SEAM_Y + 2 <= y < H and is_floor[x][y]:
                cv.put(x, y, col)
                if not in_strip[x][y]:
                    cf.put(x, y, col)

        base_wall = wall_px[W // 2, 40]
        damp = _mul(base_wall, 0.74)
        tide = _mul(base_wall, 0.6)
        plaster = mix(base_wall, (206, 196, 172, 255), 0.45)
        import math

        def blob(cx0, cy0, rx, ry):
            """An irregular organic outline: radius wobbles with angle (never a clean ellipse)."""
            ph = [rng.random() * 6.28 for _ in range(3)]

            def inside(x, y):
                ang = math.atan2((y - cy0) / ry, (x - cx0) / rx)
                k = 1.0 + 0.28 * math.sin(3 * ang + ph[0]) + 0.16 * math.sin(5 * ang + ph[1]) + 0.08 * math.sin(9 * ang + ph[2])
                return (((x - cx0) / rx) ** 2 + ((y - cy0) / ry) ** 2) ** 0.5 / k
            return inside
        # damp (owner round 14 — the dotted outlines read as scribbles): a FILLED water stain,
        # brown-yellow, darkest in the tide line where it dried, a fainter older ring inside, weeping
        # a run or two down from its lowest edge; most start near the ceiling
        stain_c = mix(base_wall, (118, 96, 58, 255), 0.55)
        tide_c = mix(base_wall, (84, 64, 38, 255), 0.62)
        for _ in range(d['damp']):
            sx, sy = rng.randrange(20, W - 20), rng.randrange(6, 44)
            rx, ry = rng.randrange(10, 22), rng.randrange(6, 12)
            f_ = blob(sx, sy, rx, ry)
            low = {}
            for y in range(sy - 2 * ry, sy + 2 * ry + 1):
                for x in range(sx - 2 * rx, sx + 2 * rx + 1):
                    dd = f_(x, y)
                    if dd <= 0.84:
                        a_ = 110 if abs(dd - 0.55) < 0.06 else 62 + int(34 * dd)
                        put_both(x, y, stain_c[:3] + (a_,))
                    elif dd <= 1.0:
                        put_both(x, y, tide_c[:3] + (130 if dd < 0.94 else 80,))
                    if dd <= 1.0:
                        low[x] = max(low.get(x, -1), y)
            for _k in range(rng.randrange(1, 3)):
                if not low:
                    break
                rx_ = rng.choice(sorted(low)[len(low) // 4: 3 * len(low) // 4 + 1] or sorted(low))
                ln = rng.randrange(6, 16)
                for jj in range(ln):
                    t_ = jj / float(ln)
                    put_both(rx_, low[rx_] + 1 + jj, tide_c[:3] + (int(120 * (1 - t_)) + 20,))
                    if jj < ln // 2:
                        put_both(rx_ + 1, low[rx_] + 1 + jj, stain_c[:3] + (int(60 * (1 - t_)),))
        # cracks: jagged random walks, mostly downward, with a light lip on one side
        for _ in range(d['cracks']):
            x, y = rng.randrange(14, W - 14), rng.randrange(8, 50)
            for k in range(rng.randrange(10, 30)):
                put_both(x, y, _mul(base_wall, 0.45))
                if k % 4 == 2:
                    put_both(x + 1, y, mix(base_wall, (230, 222, 205, 255), 0.25))
                x += rng.choice((-1, 0, 1, 1))
                y += rng.choice((1, 1, 0))
        # torn wallpaper (owner round 14 — the old peeled strip read as a floating white "sock"): a
        # ragged patch torn to the plaster, the paper's pale torn core along its edge, and one corner
        # of the paper curling off the wall, its back to us, with a shadow under it
        core = mix(base_wall, (236, 230, 212, 255), 0.55)
        patch = mix(base_wall, (206, 196, 172, 255), 0.38)
        for _ in range(d['peel']):
            cx0, cy0 = rng.randrange(20, W - 20), rng.randrange(16, 80)
            f_ = blob(cx0, cy0, rng.randrange(6, 10), rng.randrange(5, 8))
            inside = set()
            for y in range(cy0 - 16, cy0 + 17):
                for x in range(cx0 - 20, cx0 + 21):
                    if f_(x, y) <= 1.0 and on_wall(x, y):
                        inside.add((x, y))
            if len(inside) < 20:
                continue
            for (x, y) in inside:
                put_both(x, y, mix(patch, (150, 132, 96, 255), 0.3) if (x * 7 + y * 3) % 9 == 0 else patch)
            for (x, y) in inside:
                for (nx, ny) in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if (nx, ny) not in inside:
                        put_both(nx, ny, core if (nx + ny) % 3 else mix(core, base_wall, 0.4))
            top_ = min(y for (x, y) in inside)
            fx = max(x for (x, y) in inside if y <= top_ + 2) - 1
            for jj in range(5):
                for ii in range(5 - jj):
                    put_both(fx - ii + 1, top_ + jj + 1, _mul(patch, 0.72))
            for jj in range(4):
                for ii in range(4 - jj):
                    put_both(fx - ii, top_ + jj, (224, 214, 190, 255) if ii else (246, 240, 224, 255))
        # holes knocked through to the lath (run 3): a dark cavity with the laths running across
        # it, a ragged broken-plaster rim all round, the top inner edge in shadow, cracks out
        for _ in range(d['holes']):
            cx0, cy0 = rng.randrange(24, W - 24), rng.randrange(22, 72)
            rx, ry = rng.randrange(5, 8), rng.randrange(5, 7)
            f_ = blob(cx0, cy0, rx, ry)
            hole = set()
            for y in range(cy0 - 2 * ry, cy0 + 2 * ry + 1):
                for x in range(cx0 - 2 * rx, cx0 + 2 * rx + 1):
                    if f_(x, y) <= 1.0:
                        hole.add((x, y))
            for (x, y) in hole:
                lath = (y - cy0) % 5 == 1                               # a thin lath now and then
                put_both(x, y, (74, 56, 40, 255) if lath else (22, 17, 14, 255))
                if (x, y - 1) not in hole:
                    put_both(x, y, (14, 10, 8, 255))                      # the top inner edge in shadow
            for (x, y) in hole:
                for (nx, ny) in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1), (x + 1, y + 1)):
                    if (nx, ny) not in hole and (nx * 3 + ny) % 4:
                        put_both(nx, ny, plaster)
            for _k in range(3):                                          # cracks radiating out
                a_ = rng.uniform(0, 6.28)
                for r_ in range(rx + 2, rx + rng.randrange(5, 10)):
                    put_both(int(cx0 + math.cos(a_) * r_), int(cy0 + math.sin(a_) * r_ * 0.8), _mul(base_wall, 0.5))
        # grime: the lower wall darkens toward the skirting (hands, damp, soot)
        for y in range(70, SEAM_Y - 6):
            a_ = int(90 * d['grime'] * (y - 70) / 24.0)
            for x in range(8, W - 8):
                if (x + y) % 2 == 0:
                    put_both(x, y, (30, 24, 18, a_))
        # black mould creeping along the top
        if d['mould'] > 0:
            for _ in range(3):
                x0 = rng.randrange(8, W - 60)
                for y in range(6, 6 + rng.randrange(10, 22)):
                    for x in range(x0, x0 + rng.randrange(30, 60)):
                        if rng.random() < d['mould'] * (1.0 - (y - 6) / 24.0):
                            put_both(x, y, (38, 46, 34, 150))
        # blood (owner round 14 — the old smear read as little red hooks): the corridor's own decals
        # (tools/art/corridor_decals.py — handprints, smears, spatter, a slide down the wall), laid
        # only on bare wall so they sit BEHIND the furniture; the night gets the worst of it
        dec_dir = os.path.join(root, 'assets', 'corridor', 'decals')
        # (smears and the slide-down read wrong in a room — a snake, a red pillar — so rooms get
        # handprints, spatter and claw marks)
        pool = ['hand_1', 'hand_2', 'spatter_1'] if level == 2 else \
            ['hand_3', 'spatter_2', 'hand_2', 'spatter_1', 'claws_1', 'hand_1']
        picks = [pool[rng.randrange(len(pool))] for _ in range(d['blood'])]
        for nm in picks:
            pth = os.path.join(dec_dir, nm + '.png')
            if not os.path.exists(pth):
                continue
            dimg = Image.open(pth).convert('RGBA')
            dw, dh = dimg.size
            dp = dimg.load()
            best_pos, best_n = None, -1
            for _try in range(14):                           # the spot showing the most of it
                if nm.startswith('slide'):
                    ox, oy = rng.randrange(8, W - dw - 8), SEAM_Y - 6 - dh
                else:
                    ox, oy = rng.randrange(8, W - dw - 8), rng.randrange(24, max(25, SEAM_Y - dh - 8))
                n_ = sum(1 for yy in range(0, dh, 2) for xx in range(0, dw, 2)
                         if dp[xx, yy][3] and on_wall(ox + xx, oy + yy))
                if n_ > best_n:
                    best_pos, best_n = (ox, oy), n_
            ox, oy = best_pos
            for yy in range(dh):
                for xx in range(dw):
                    pp = dp[xx, yy]
                    if pp[3]:
                        put_both(ox + xx, oy + yy, pp)
        # floor: stains + debris (plaster chunks, paper, glass)
        for _ in range(d['stains']):
            sx, sy = rng.randrange(10, W - 10), rng.randrange(106, 140)
            rx, ry = rng.randrange(4, 10), rng.randrange(1, 3)
            col = rng.choice([(58, 20, 18, 140), (40, 34, 26, 120)])
            for y in range(sy - ry, sy + ry + 1):
                for x in range(sx - rx, sx + rx + 1):
                    if ((x - sx) / rx) ** 2 + ((y - sy) / max(ry, 1)) ** 2 <= 1.0:
                        floor_put(x, y, col)
        for _ in range(d['debris']):
            x, y = rng.randrange(6, W - 6), rng.randrange(debris_y0, 142)       # (a SHELL — furniture placed at runtime — keeps it in front of the step-up rows: debris_y0 119)
            kind = rng.random()
            if STAND_ROWS[0] - 2 <= y <= STAND_ROWS[1] and any(lo - 6 <= x <= hi for (lo, hi) in keep_clear):
                continue                                          # nothing lying where the player steps up (the rng draws above stay in step)
            if kind < 0.5:
                for (dx, dy) in ((0, 0), (1, 0), (0, -1), (2, 0)):
                    floor_put(x + dx, y + dy, plaster)
                floor_put(x + 1, y + 1, _mul(plaster, 0.6))
            elif kind < 0.8:
                for dx in range(5):
                    floor_put(x + dx, y, (214, 208, 190, 255))
                    floor_put(x + dx, y + 1, (190, 184, 166, 255))
            else:
                floor_put(x, y, (200, 220, 222, 255))
                floor_put(x + 2, y + 1, (160, 180, 184, 255))
        # write
        suffix = '_r%d' % level
        m.save(os.path.join(root, 'assets', 'rooms', name + suffix + '.png'))
        save_floor_strip(floor_fn, name, root, seed=seed, level=level)
        if has_strip:
            s = Image.new('RGBA', (W, H), (0, 0, 0, 0))
            spx = s.load()
            for y in range(H):
                for x in range(W):
                    if base_full.getpixel((x, y)) != base_main.getpixel((x, y)):
                        spx[x, y] = fp[x, y]
            s.save(os.path.join(root, 'assets', 'rooms', name + suffix + '_strip.png'))
        out[level] = f
    return out

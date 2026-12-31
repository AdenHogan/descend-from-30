"""THE CITY OUTSIDE (owner round 28 — "the windows in apartments look pretty simple… stick some city scape in the
background… pixel rain that loops as an animation behind the window, and also on the balcony in the night run…
small pixel fires and explosions on those buildings in the distance").

One place draws the city seen from the building, and it is ONE city (round 59, "ONE CITY" below: the opening's sky and buildings):

  draw_city(c, box, run, at)    paints the panorama's stretch from column `at` into a Canvas box — the WINDOW and STAIRWELL views here, the
                                balcony's in tools/art/balcony.py, the lobby's way out in tools/art/lobby_exit.py — and returns where its
                                fires / blasts / smoke plumes can sit (always a roof or a chimney);
  near_row(run, w, h, at)       the roofs and trees across the way for the same opening: a see-through picture of its own, which the game slides
                                faster and lifts as you go down the building (scripts/city_view.gd);
  window_frame(run)             the window's frame + sill + glass sheen (transparent glass hole);
  fire / explosion / smoke / rain / splash strips   the small looping animations the game plays on top
                                (scripts/city_fx.gd builds SpriteFrames from these horizontal strips).

Everything is authored at native size and drawn with hard pixels. The game never tints or scales these — only the
exposure (scripts/city_fx.gd) so they read in the night-dark CanvasModulate.

Writes assets/city/*.png + assets/city/city_meta.json + a contact sheet docs/art_reference/city/city_views.png.
Run:  python3 tools/art/cityscape.py, then tools/art/balcony.py and tools/art/lobby_exit.py (they look out on the same city).
Check: python3 tools/art/outside_check.py (in the gate): a change to the opening's sky or buildings changes these too.
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from PIL import Image  # noqa: E402
from pixlib import WIN_FRAME, WIN_GLASS_ROW, Canvas, hexc, mix, shade  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'city')

# ---- the window's glass (the node's pane; scripts/apartment_window.gd PANE_HALF_*) ---------------------------
GLASS_W, GLASS_H = 44, 52
VARIANTS = 4
# PARALLAX (owner round 33 — "walking past the window, the image in the background is static… extend the city image a little and
# then allow for the view to pan slightly as you go left to right and back"): every view is drawn PAN px wider than its glass on
# each side; the game clips it to the glass and slides it up to PAN px with the player (scripts/city_view.gd).
PAN = 8
VIEW_W = GLASS_W + 2 * PAN

# ---- ONE CITY (round 59) ---------------------------------------------------------------------------------------------------------
# The town outside a window is the town the OPENING shows: its skies (opening_sky.py: a pewter morning with a straw break low down, a smoke-dimmed
# afternoon, a charcoal night lit from underneath by the fires, no moon and no stars) and its buildings (opening_city.py: slab blocks with access decks,
# towers, brick terraces, a gasholder, cooling towers, a works chimney), taken through the same grade. It used to be a skyline of its own - flat boxes under
# a clear blue sky, a violet dusk and a starry night with rain falling out of it.
#
# There is ONE panorama, and every opening in the building looks out on a stretch of it, so two windows side by side see the same church. It stands in
# three rows with the air between them: BACK (tall, almost lost in the haze), MAIN (where the fires, the blasts and the smoke are) and NEAR (roofs and tree
# tops across the way), which is a picture of its own: the game slides it faster than the rest as you walk past, and lifts it as you go down the building.
import opening_city as OC  # noqa: E402
import opening_garden as OG  # noqa: E402
import opening_sky as OS  # noqa: E402

PANO_W = 320
MAST_H = 40                         # a tower this tall carries a mast
FOOT = 5                            # the street is this far under a view's bottom edge
NEAR_PAN = 14                       # how much wider the near row is drawn than its opening, each side (PAN for the rest)
NEAR_LIFT = 9                       # the near row is drawn this far past its bottom edge: it may be lifted this much
HAZE = {'back': ('far', 0.82), 'main': ('far', 0.44), 'near': ('mid', 0.10)}          # whose colour of the opening's, how much of it
NIGHT_HAZE = {'back': 0.34, 'main': 0.12, 'near': 0.0}   # by night there is less to see through: the nearer a row, the blacker it stands against the glow


def _t(x, w, h, mat='grey'):
    return ('tower', x, {'w': w, 'h': h, 'mat': mat})


def _s(x, w, h, mat='grey'):
    return ('slab', x, {'w': w, 'h': h, 'mat': mat})


def _r(x, n, uw, uh):
    return ('terrace', x, {'n': n, 'uw': uw, 'uh': uh})


BACK_ROW = [_s(-14, 30, 25, 'concrete'), _t(14, 12, 37, 'glass'), _t(25, 11, 30, 'grey'), _t(70, 12, 33, 'grey'), _t(81, 14, 42, 'glass'), _s(94, 24, 27, 'concrete'),
            _t(128, 12, 36, 'concrete'), _t(139, 13, 30, 'glass'), _s(151, 22, 24), _t(200, 12, 34, 'glass'), _t(211, 12, 44, 'grey'), _t(222, 13, 31, 'concrete'),
            _t(262, 12, 33, 'concrete'), _t(273, 13, 45, 'glass'), _s(296, 26, 26), _t(314, 14, 38, 'glass')]
MAIN_ROW = [_s(-10, 28, 19, 'brick'), _t(17, 13, 26, 'glass'), ('cooling', 42, {'w': 15, 'h': 25}), ('cooling', 58, {'w': 13, 'h': 21}), _s(68, 24, 19, 'cream'), _t(93, 12, 29, 'glass'),
            ('chapel', 111, {}), _s(137, 28, 17, 'brick'), _t(166, 13, 31, 'concrete'), ('gasholder', 182, {'w': 26, 'fh': 24, 'dh': 14}), _s(210, 24, 21, 'dbrick'), _t(235, 13, 28, 'glass'),
            _s(250, 21, 17, 'cream'), ('stack', 287, {'h': 38}), _s(293, 28, 19, 'brick')]
NEAR_ROW = [_r(-20, 4, 10, 10), ('trees', 21, {'n': 3}), _r(38, 3, 11, 9), ('flat', 73, {'w': 27, 'h': 13, 'mat': 'dbrick'}), ('trees', 101, {'n': 2}), _r(112, 5, 10, 10), ('flat', 164, {'w': 24, 'h': 15, 'mat': 'concrete'}),
            _r(190, 3, 10, 9), ('trees', 221, {'n': 3}), _r(240, 4, 11, 10), ('flat', 286, {'w': 26, 'h': 12, 'mat': 'brick'}), _r(314, 4, 10, 10)]


def chapel(c, rng, pl, x, ground):
    """A parish church across the roofs: a tower with a spire, the nave's slate roof running back from it."""
    col, hi, lo = OC.m3('grey')
    roof = OC.r3('slate')
    c.rect(x + 7, ground - 13, x + 23, ground, col)
    c.vline(x + 23, ground - 13, ground, lo)
    for k in range(7):                                                                      # the nave's roof, course by course
        c.hline(x + 7, x + 24 - k, ground - 13 - k, roof[0] if k % 2 else roof[1])
    for wx in range(x + 10, x + 22, 4):
        c.vline(wx, ground - 10, ground - 6, OC.WINDOW)
    c.rect(x, ground - 24, x + 6, ground, shade(col, 0.96))
    c.vline(x, ground - 24, ground, hi)
    c.vline(x + 6, ground - 24, ground, lo)
    c.hline(x - 1, x + 7, ground - 24, hi)
    c.vline(x + 3, ground - 21, ground - 18, shade(lo, 0.7))
    c.put(x + 3, ground - 15, hexc('d8d2bc'))
    for k in range(13):                                                                     # the spire, lit on its left
        hw = int(round(3.4 * (1.0 - k / 13.0)))
        c.hline(x + 3 - hw, x + 3 + hw, ground - 25 - k, roof[0])
        c.put(x + 3 - hw, ground - 25 - k, roof[1])
        if hw:
            c.put(x + 3 + hw, ground - 25 - k, roof[2])
    c.vline(x + 3, ground - 40, ground - 38, shade(lo, 0.8))


def flat_roof(c, rng, pl, x, ground, w, h, mat, lit_p):
    """A low flat-roofed building near at hand, seen from above its parapet: the coping, the felt behind it, a stair hut, a tank, an aerial."""
    col, hi, lo = OC.m3(mat)
    top = ground - h
    felt = hexc('6f7273')
    c.rect(x, top - 3, x + w - 1, top, felt)                                                 # the roof itself, a sliver of it: the eye is above it
    c.hline(x + 1, x + w - 2, top - 3, shade(felt, 1.16))
    c.rect(x, top, x + w - 1, ground, col)
    c.hline(x, x + w - 1, top, shade(hi, 1.12))
    c.hline(x, x + w - 1, top + 1, shade(lo, 0.86))
    c.vline(x, top + 1, ground, hi)
    c.vline(x + w - 1, top + 1, ground, lo)
    hx = x + rng.randrange(3, max(4, w - 12))
    c.rect(hx, top - 7, hx + 6, top - 2, shade(col, 0.92))
    c.vline(hx + 6, top - 7, top - 2, lo)
    c.hline(hx - 1, hx + 7, top - 8, shade(hi, 1.05))
    c.rect(hx + 2, top - 5, hx + 3, top - 2, shade(lo, 0.62))
    ax = x + (w - 4 if hx < x + w // 2 else 3)
    c.vline(ax, top - 10, top - 3, shade(lo, 0.6))
    c.hline(ax - 2, ax + 2, top - 9, shade(lo, 0.6))
    c.hline(ax - 1, ax + 1, top - 7, shade(lo, 0.6))
    for wy in range(top + 4, ground - 2, 5):
        for wx in range(x + 3, x + w - 3, 5):
            c.rect(wx, wy, wx + 1, wy + 1, OC.WINDOW)
            c.hline(wx, wx + 1, wy + 2, shade(hi, 1.05))
            if rng.random() < lit_p:
                pl.lit.append((wx, wy, 2, 2))


def treetops(c, rng, x, ground, n):
    """The street's planes between the roofs: round crowns, lit from the left."""
    for k in range(n):
        cx, r = x + 3 + k * 6 + rng.randrange(-1, 2), 4.6 + rng.random() * 1.6
        cy = ground - 9 - rng.randrange(0, 4)
        c.vline(cx, cy + 2, ground, hexc('4a3a2c'))
        OG.foliage(c, [OG.Mass(cx + r * 0.4, cy + 1, r * 0.72, r * 0.62, k + 0.5), OG.Mass(cx - r * 0.4, cy, r * 0.72, r * 0.66, k + 1.5), OG.Mass(cx, cy - r * 0.35, r * 0.8, r * 0.7, k + 3.0)],
                   OG.OAK, rng, (cx, cy, r, r), leaves=OG.SMALL_LEAVES, dense=0.4)


WALL_H = 9                            # taller than the clear stem of any tree on the near row


def garden_walls(c, w, ground):
    """The back-garden walls along the foot of the near row, behind its houses and trees: a tree stands in front of a wall and not on the haze, and a gap between
    two houses has an end to it. Old brick, a pale coping that catches the light, a shaded foot, a pier every so often, a gate now and then."""
    face, lit, dark = OC.m3('dbrick')
    top = ground - WALL_H
    c.rect(0, top + 1, w - 1, ground, shade(face, 0.86))
    for y in range(top + 3, ground + 1, 2):                                                  # its courses, joints offset row by row
        for x in range((y // 2) % 2 * 2, w, 5):
            c.put(x, y, shade(dark, 0.94))
    c.hline(0, w - 1, top + 1, shade(dark, 0.86))                                            # the shadow under the coping
    c.hline(0, w - 1, top, shade(lit, 1.10))
    c.hline(0, w - 1, ground, shade(dark, 0.72))
    for x in range(9, w, 23):                                                                # its piers, a cap on each
        c.rect(x, top - 1, x + 2, ground, face)
        c.vline(x, top, ground, lit)
        c.vline(x + 2, top, ground, dark)
        c.hline(x - 1, x + 3, top - 1, shade(lit, 1.14))
    for x in range(40, w, 69):                                                               # a garden door
        c.rect(x, top + 2, x + 3, ground, hexc('3f5a52'))
        c.vline(x, top + 2, ground, hexc('58786c'))
        c.vline(x + 3, top + 2, ground, hexc('2b3f3a'))
        c.hline(x, x + 3, top + 2, hexc('6d8c7e'))


def _city_row(name, plan, w, h, ground, run, seed, columns=(), shift=0):
    """One row of the panorama at this time of day: drawn, graded with the opening's grade, sunk in its haze, its lamps lit last."""
    rng = random.Random(seed)                                                                # the row's own: the same buildings in all three runs
    c = Canvas(w, h, seed=7)
    pl = OC.Plan()
    lit_p = {1: 0.03, 2: 0.12, 3: 0.26}[run] * {'back': 0.4, 'main': 1.0, 'near': 1.2}[name]
    if name == 'near':
        garden_walls(c, w, ground)
    for (kind, x, p) in plan:
        x += shift
        if kind == 'chapel':
            chapel(c, rng, pl, x, ground)
        elif kind == 'flat':
            flat_roof(c, rng, pl, x, ground, p['w'], p['h'], p['mat'], lit_p)
        elif kind == 'trees':
            treetops(c, rng, x, ground, p['n'])
        else:
            OC.building(c, rng, pl, kind, x, ground, p, lit_p)
    if name == 'back':                                                                       # a mast on each of the tallest, for its red light at night
        for (kind, x, p) in plan:
            if kind == 'tower' and p['h'] >= MAST_H:
                c.vline(x + shift + 2, ground - p['h'] - 6, ground - p['h'] - 1, shade(OC.m3(p['mat'])[2], 0.9))
    img = c.img
    if run in OC.SMOKE:
        for (i, (rx, ry, tall_, fat)) in enumerate(columns):                                 # a column off a burning roof, bent by the wind
            OC.column(img, rx, ry, tall_, 0.9, fat, run, 60 + i * 13)
    g = OC.GRADE[run]
    OC._grade(img, g)
    whose, k = HAZE[name]
    k = NIGHT_HAZE[name] if run == 3 else k
    OC._haze(img, tuple(int(g[whose][0][i:i + 2], 16) for i in (0, 2, 4)), k)
    px = img.load()
    for (lx, ly, lw, lh) in pl.lit:
        for yy in range(ly, ly + lh):
            for xx in range(lx, lx + lw):
                if 0 <= xx < w and 0 <= yy < h and px[xx, yy][3]:
                    lamp = hexc(OC.LIT[run][0] if (xx + yy) % 5 else OC.LIT[run][1])
                    px[xx, yy] = mix(lamp, px[xx, yy], 0.55) if name == 'back' else lamp
    return img, pl


_PANO = {}


def panorama(run, h):
    """(picture, main row's Plan) — sky, back row and main row, PANO_W wide and `h` tall, the street FOOT rows under the bottom edge."""
    if (run, h) not in _PANO:
        ground = h - 1 + FOOT
        # the glow of what burns, behind the towers and well above the street, so that they stand black against it (a fire on a roof must have a roof to be seen on)
        fires = [(x, 2 * h - 46 - lift, power) for (x, lift, power) in ((40, 0, 1.0), (170, 10, 1.35), (300, 0, 0.9), (420, 12, 1.4), (560, 4, 1.2))] if run == 3 else None
        pic = OS.paint_sky(run, PANO_W * 2, 2 * h, fires=fires).resize((PANO_W, h), Image.NEAREST)
        sun = OS.SKY[run]['sun']
        if sun:                                                                             # halved, its disc came out a square block: drawn again at this size, round
            sx, sy, px = sun['x'] // 2, (2 * h + sun['dy']) // 2, pic.load()
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    if abs(dx) + abs(dy) < 4 and 0 <= sy + dy < h:
                        px[sx + dx, sy + dy] = hexc(sun['col'])
        smoke = [(134, ground - 36, 44, 1.7), (279, ground - 45, 40, 1.6)]
        back, far_pl = _city_row('back', BACK_ROW, PANO_W, ground + 1, ground, run, 401, columns=smoke if run == 3 else smoke[:1])
        main, pl = _city_row('main', MAIN_ROW, PANO_W, ground + 1, ground, run, 402, columns=[(241, ground - 28, 38, 1.6)])
        pic.alpha_composite(back.crop((0, 0, PANO_W, h)))
        pic.alpha_composite(main.crop((0, 0, PANO_W, h)))
        pl.fire += [p for p in far_pl.fire if p[1] < ground - 26]                             # the far towers may burn too, where they stand clear of the nearer row
        _PANO[(run, h)] = (pic, pl)
    return _PANO[(run, h)]


def draw_city(c, box, run, at):
    """The panorama's stretch from column `at`, painted into `box` = (x0, y0, x1, y1) of Canvas c. Returns {'fire': [...], 'blast': [...], 'smoke': [...],
    'beacon': [...]} in c's coordinates: where a fire / a distant explosion / a plume / an aircraft light may sit (the same places in all three runs)."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0 + 1, y1 - y0 + 1
    if not 0 <= at <= PANO_W - w:
        raise ValueError('a view %d wide does not fit the panorama at %d' % (w, at))
    pic, pl = panorama(run, h)
    c.img.paste(pic.crop((at, 0, at + w, h)), (x0, y0))
    c.px = c.img.load()

    def here(pts, m=4):
        return [(x0 + px_ - at, y0 + py_) for (px_, py_) in pts if at + m <= px_ < at + w - m and 6 <= py_ < h - 3]
    ground = h - 1 + FOOT
    roofs = here(pl.fire)
    tall = [(x, p['w'], ground - p['h']) for (kind, x, p) in BACK_ROW if kind == 'tower' and p['h'] >= MAST_H]
    smoking = [(x, ground - p['h']) for (kind, x, p) in MAIN_ROW if kind in ('stack', 'cooling')]
    if run > 1:                                                                              # (in the morning only what should smoke does)
        smoking += [(x + w_ // 2, top) for (x, w_, top) in tall]
    return {'fire': roofs, 'blast': [(px_, py_ + 5) for (px_, py_) in roofs], 'smoke': here(smoking),
            'beacon': [(x0 + x + 2 - at, y0 + top - 7) for (x, _w, top) in tall if at + PAN < x < at + w - PAN and top - 7 >= 1]}


def frame_shape(run):
    """The solid shape of a run's window round the middle of its glass, read off the drawing, in module rows: the frame, then the sill."""
    px = window_frame(run).load()
    rows = {}
    for y in range(FR_H):
        xs = [x for x in range(FR_W) if px[x, y][3] == 255]
        if xs:
            rows.setdefault((xs[0] - FR_CX, xs[-1] - FR_CX), []).append(y - FR_CY + WIN_GLASS_ROW)
    return tuple((a, min(ys), b, max(ys)) for ((a, b), ys) in sorted(rows.items(), key=lambda q: min(q[1])))


def self_check():
    """What must be true of the panorama whatever is drawn in it, and of the window it is seen through: a list of what is not."""
    bad = ['run %d: the window is drawn as %s, and the rooms are laid out round %s (pixlib.WIN_FRAME)' % (run, frame_shape(run), WIN_FRAME) for run in (1, 2, 3) if frame_shape(run) != WIN_FRAME]
    for run in (1, 2, 3):
        for (what, w, h, ats) in (('window', VIEW_W, GLASS_H, WINDOW_AT), ('stairwell', STAIR_W, STAIR_H, STAIR_AT), ('balcony', 93, 68, (BALCONY_AT,))):
            _pic, pl = panorama(run, h)
            ground = h - 1 + FOOT
            back, _ = _city_row('back', BACK_ROW, PANO_W, ground + 1, ground, run, 401)
            main, _ = _city_row('main', MAIN_ROW, PANO_W, ground + 1, ground, run, 402)
            solid = [back.load(), main.load()]
            for (x, y) in pl.fire:                                                           # a fire is ON something (one past the picture's ends is in no view)
                if 0 <= x < PANO_W and not any(px[x, yy][3] for px in solid for yy in (y + 1, y + 2)):
                    bad.append('run %d, %s: a fire at column %d, row %d with no roof under it' % (run, what, x, y))
            for at in ats:                                                                   # the near row has no sky under its trees, however high it is lifted
                near = near_row(run, w, h, at)
                px = near.load()
                gaps = [(x, y) for x in range(near.width) for y in range(near.height - WALL_H + 2, near.height) if px[x, y][3] < 255]
                if gaps:
                    bad.append('run %d, %s at %d: the near row is see-through at its foot in %d places, first %s' % (run, what, at, len(gaps), gaps[0]))
    return bad


def near_row(run, w, h, at):
    """The roofs and tree tops across the way for an opening `w` x `h` whose view starts at column `at`: its own see-through picture, NEAR_PAN - PAN wider each
    side and NEAR_LIFT taller at the foot, for the game to slide and lift."""
    extra = NEAR_PAN - PAN
    img, _ = _city_row('near', NEAR_ROW, PANO_W + 2 * extra, h + NEAR_LIFT + 2, h + NEAR_LIFT + 1, run, 403, shift=extra)
    return img.crop((at, 0, at + w + 2 * extra, h + NEAR_LIFT))


WINDOW_AT = (8, 84, 160, 236)         # which stretch of the panorama each window variant looks out on: cooling towers, the church, the gasholder, the works chimney
STAIR_AT = (24, 190)                  # …and each stairwell
BALCONY_AT = 92                       # …the balconies (tools/art/balcony.py)
EXIT_AT = 216                         # …the lobby's front doors (tools/art/lobby_exit.py)


def window_view(run, variant):
    c = Canvas(VIEW_W, GLASS_H, seed=variant)
    meta = draw_city(c, (0, 0, VIEW_W - 1, GLASS_H - 1), run, WINDOW_AT[variant])
    # the centred coordinates the game uses (the glass centre is the node origin, the view centred on it at rest)
    def cen(p):
        return [p[0] - VIEW_W // 2, p[1] - GLASS_H // 2]
    return c.img, {k: [cen(p) for p in v] for k, v in meta.items()}


# ---- the stairwell windows (owner round 31j) -------------------------------------------------------------------
# The stair art's glass is a HOLE (tools/art/stairwell.py); this city sits behind it (scripts/stair_window.gd). One size fits
# both stairs — the DOWN stair's wide three-light window and the UP stair's narrow sash (the sprite covers the rest). 78 tall
# so the rain sheet wraps seamlessly over its 13 frames (78/13 = 6, 39/13 = 3), like the balcony's.
STAIR_RAIN_W, STAIR_H = 72, 78       # the rain sheet: fixed on the glass (wider than the widest hole, 66)
STAIR_W = STAIR_RAIN_W + 2 * PAN      # the view: wider still, so it can pan (round 33)
STAIR_VARIANTS = 2                    # left / right stairwell look out on different stretches of the same city


def stair_view(run, variant):
    c = Canvas(STAIR_W, STAIR_H, seed=variant + 11)
    meta = draw_city(c, (0, 0, STAIR_W - 1, STAIR_H - 1), run, STAIR_AT[variant])
    def cen(p):
        return [p[0] - STAIR_W // 2, p[1] - STAIR_H // 2]
    return c.img, {k: [cen(p) for p in v] for k, v in meta.items()}


# ---- the window's frame --------------------------------------------------------------------------------------
FRAME_BORDER = 3
FR_W, FR_H = GLASS_W + 2 * FRAME_BORDER + 4, GLASS_H + 2 * FRAME_BORDER + 4 + 3      # +4: casing, +3: sill lip
FR_CX, FR_CY = FR_W // 2, FRAME_BORDER + 2 + GLASS_H // 2                            # the glass centre in the frame


def window_frame(run):
    """Sash frame with a cross of glazing bars, a casing, a stone sill, and the glass's sheen. The glass itself
    is left TRANSPARENT so the city + weather draw behind it."""
    c = Canvas(FR_W, FR_H, seed=run)
    wood = [hexc('eee8da'), hexc('cfc6b4'), hexc('6d6a66')][run - 1]
    wood_hi = shade(wood, 1.22)
    wood_lo = shade(wood, 0.72)
    sill = [hexc('c9c2b4'), hexc('a8a092'), hexc('55545a')][run - 1]
    gx0, gy0 = FR_CX - GLASS_W // 2, FR_CY - GLASS_H // 2
    gx1, gy1 = gx0 + GLASS_W - 1, gy0 + GLASS_H - 1
    # casing (outer) then the sash frame
    c.rect(1, 1, FR_W - 2, FR_H - 5, shade(wood, 0.9))
    c.hline(1, FR_W - 2, 1, wood_hi)
    c.vline(1, 1, FR_H - 5, wood_hi)
    c.vline(FR_W - 2, 2, FR_H - 5, wood_lo)
    c.rect(3, 3, FR_W - 4, FR_H - 7, wood)
    c.hline(3, FR_W - 4, 3, wood_hi)
    c.vline(3, 3, FR_H - 7, wood_hi)
    c.vline(FR_W - 4, 4, FR_H - 7, wood_lo)
    # the glass hole (transparent) + its inner bevel
    for y in range(gy0, gy1 + 1):
        for x in range(gx0, gx1 + 1):
            c.px[x, y] = (0, 0, 0, 0)
    c.hline(gx0 - 1, gx1 + 1, gy0 - 1, wood_lo)
    c.vline(gx0 - 1, gy0 - 1, gy1 + 1, wood_lo)
    c.hline(gx0 - 1, gx1 + 1, gy1 + 1, wood_hi)
    c.vline(gx1 + 1, gy0 - 1, gy1 + 1, wood_hi)
    # glazing bars: one vertical, one horizontal (upper third) — a classic two-over-two sash
    mx = FR_CX
    my = gy0 + GLASS_H * 2 // 5
    for dx in (-1, 0):
        c.vline(mx + dx, gy0, gy1, wood)
    c.vline(mx - 1, gy0, gy1, wood_hi)
    c.vline(mx, gy0, gy1, wood_lo)
    for dy in (-1, 0):
        c.hline(gx0, gx1, my + dy, wood)
    c.hline(gx0, gx1, my - 1, wood_hi)
    c.hline(gx0, gx1, my, wood_lo)
    # the stone sill: a step that juts out below
    c.rect(0, FR_H - 6, FR_W - 1, FR_H - 3, sill)
    c.hline(0, FR_W - 1, FR_H - 6, shade(sill, 1.25))
    c.hline(0, FR_W - 1, FR_H - 3, shade(sill, 0.75))
    c.hline(1, FR_W - 2, FR_H - 2, hexc('000000', 90))
    c.hline(2, FR_W - 3, FR_H - 1, hexc('000000', 45))
    # the lintel's shadow on the glass (fades down)
    for k in range(4):
        c.hline(gx0, gx1, gy0 + k, hexc('000000', 70 - 17 * k))
    # sheen: two diagonal streaks across the glass
    sheen = hexc('ffffff', 44 if run < 3 else 26)
    for off, w in ((9, 3), (17, 1)):
        for y in range(gy0 + 2, gy1 - 1):
            x = gx0 + off + int((y - gy0) * 0.55)
            for k in range(w):
                if gx0 <= x + k <= gx1 and abs(x + k - mx) > 1:
                    c.put(x + k, y, sheen)
    if run >= 2:                                                      # grime in the corners and along the sill
        for (x, y) in ((gx0, gy1), (gx1, gy1), (gx0 + 1, gy1 - 1), (gx1 - 1, gy1 - 1)):
            c.put(x, y, hexc('2a2118', 80 if run == 2 else 130))
        for x in range(gx0 + 2, gx1 - 1, 5):
            c.vline(x, gy1 - 3, gy1, hexc('2a2118', 50 if run == 2 else 90))
    if run == 3:                                                      # one pane cracked across, and taped
        cx0, cy0 = gx0 + 6, gy0 + 4
        pts = [(cx0, cy0), (cx0 + 4, cy0 + 3), (cx0 + 6, cy0 + 8), (cx0 + 11, cy0 + 10), (cx0 + 13, cy0 + 16)]
        for a, b in zip(pts, pts[1:]):
            c.line(a[0], a[1], b[0], b[1], hexc('e4ecf6', 105))
        c.line(cx0 + 4, cy0 + 3, cx0 + 9, cy0 + 1, hexc('e4ecf6', 80))
        c.line(cx0 + 6, cy0 + 8, cx0 + 1, cy0 + 12, hexc('e4ecf6', 80))
    return c.img


# ---- the animations (horizontal strips) -----------------------------------------------------------------------
def strip(frames):
    w, h = frames[0].size
    im = Image.new('RGBA', (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        im.paste(f, (i * w, 0))
    return im


FIRE_W, FIRE_H, FIRE_N = 9, 12, 6
FLAME = [hexc('a8241a'), hexc('e0561c'), hexc('f7962a'), hexc('ffd04a'), hexc('fff2b8')]


def fire_frames(FIRE_W=FIRE_W, FIRE_H=FIRE_H):
    """A small pixel blaze: a bed with licking tongues, red at the edge to a pale-yellow core; embers. 6 frames
    that loop (the tongues are driven by a travelling sine so the first and last frame join)."""
    rng = random.Random(41)
    frames = []
    for f in range(FIRE_N):
        c = Canvas(FIRE_W, FIRE_H, seed=f)
        cx = FIRE_W // 2
        for x in range(FIRE_W):
            d = abs(x - cx) / float(cx)
            base = (1.0 - d * d) * (FIRE_H - 4.0)
            wob = 0.8 + 0.25 * math.sin(2 * math.pi * f / FIRE_N + x * 1.3) + 0.12 * math.sin(2 * math.pi * 2 * f / FIRE_N + x * 2.1)
            h = int(round(base * wob))
            for k in range(h):
                y = FIRE_H - 1 - k
                u = k / float(max(1, h - 1))              # 0 at the bed .. 1 at the tip
                core = (1.0 - d) * (1.0 - u * 0.7)
                idx = 0 if core < 0.22 else 1 if core < 0.42 else 2 if core < 0.62 else 3 if core < 0.82 else 4
                if u > 0.85:
                    idx = max(0, idx - 1)
                c.put(x, y, FLAME[idx])
        for e in range(2):                                # an ember or two drifting up
            ex = cx + int(round(math.sin(2 * math.pi * (f / FIRE_N + e * 0.5)) * 2.5))
            ey = FIRE_H - FIRE_H * 3 // 4 - 1 - ((f * 2 + e * 3) % 4)
            c.put(ex, max(0, ey), hexc('ffb040', 200))
        frames.append(c.img)
    return strip(frames)


EXP_W, EXP_H, EXP_N = 20, 20, 10


def explosion_frames(size=20):
    """A distant blast: a white flash, a fireball that swells and cools, debris specks, then a dark smoke
    cloud that billows up and thins. 10 frames, played ONCE. Origin = the centre."""
    frames = []
    rng = random.Random(77)
    k = size / 20.0
    EXP_W = EXP_H = size
    blobs = [(rng.uniform(-3, 3) * k, rng.uniform(-3, 2) * k, rng.uniform(3.0, 5.0) * k) for _ in range(6)]
    debris = [(rng.uniform(0, 2 * math.pi), rng.uniform(3.5, 7.0) * k) for _ in range(9)]
    for f in range(EXP_N):
        c = Canvas(EXP_W, EXP_H, seed=f)
        cx, cy = EXP_W // 2, EXP_H // 2 + 1
        if f < 7:                                                     # the fireball
            t = f / 6.0
            grow = 0.35 + 0.65 * math.sin(min(1.0, t * 1.15) * math.pi / 2)
            best = {}
            for (bx, by, br) in blobs:
                r = br * grow * (1.0 - 0.25 * t)
                for y in range(EXP_H):
                    for x in range(EXP_W):
                        d = math.hypot(x - (cx + bx * grow), y - (cy + by * grow - t * 2))
                        if d <= r:
                            u = d / max(0.5, r)
                            heat = (1.0 - u) * (1.0 - t * 0.75)
                            idx = 0 if heat < 0.12 else 1 if heat < 0.3 else 2 if heat < 0.5 else 3 if heat < 0.72 else 4
                            best[(x, y)] = max(best.get((x, y), 0), idx)
            for (x, y), idx in best.items():
                c.px[x, y] = FLAME[idx]
            if f <= 1:                                                # the flash
                c.ellipse(cx, cy, (3 + f * 2) * k, (3 + f * 2) * k, hexc('fffbe0'))
                c.ellipse(cx, cy, (1 + f) * k, (1 + f) * k, hexc('ffffff'))
        if f >= 3:                                                    # smoke, growing and thinning
            t = (f - 3) / 6.0
            for k, (bx, by, br) in enumerate(blobs):
                r = br * (0.7 + 0.7 * t)
                px_, py_ = cx + bx * (1 + t), cy + by - (2 + t * 6) * k
                a = int(215 * (1.0 - t) ** 1.2)
                if a < 8:
                    continue
                for y in range(EXP_H):
                    for x in range(EXP_W):
                        d = math.hypot(x - px_, y - py_)
                        if d <= r and c.px[x, y][3] < 200:
                            shade_ = 0.55 + 0.25 * (1 - d / r)
                            g = int(46 * shade_ + 20)
                            c.put(x, y, (g + 10, g + 4, g, a))
        for (ang, dist) in debris:                                    # specks thrown out, falling
            if f >= 1 and f < 8:
                t = (f - 1) / 6.0
                dx = math.cos(ang) * dist * (0.5 + t)
                dy = math.sin(ang) * dist * (0.5 + t) + t * t * 6 * k
                x, y = int(round(cx + dx)), int(round(cy + dy))
                c.put(x, y, hexc('ffb44a') if f < 5 else hexc('6a3a26'))
        frames.append(c.img)
    return strip(frames)


SM_W, SM_H, SM_N = 14, 32, 10


def smoke_frames(run):
    """A plume off a roof or a chimney: billows born SOLID at the foot, rolling up and leaning downwind (the way the opening's big columns lean), swelling,
    thinning at the top. Three tones lit from the left; its colours are the opening's smoke. In the morning it is a works' steam. (It was rings of one grey,
    see-through from the start, so a plume seemed to begin in the air a little way over its roof.) Loops: each billow's life is offset evenly."""
    pal = {1: ('9aa2a5', 'bcc2c1', 'dadcd5'), 2: OC.SMOKE[2][1:], 3: ('17100d', '2a1b14', '46291b')}[run]
    pal = [hexc(h) for h in pal]
    frames = []
    puffs = 7
    for f in range(SM_N):
        c = Canvas(SM_W, SM_H, seed=f)
        lives = sorted((((f / float(SM_N)) + p) / float(puffs), p) for p in range(puffs))
        for (life, p) in list(reversed(lives)) + [(0.06, 0), (0.0, 0)]:                        # the oldest at the back, the newest last; and a root that never leaves the roof
            y = SM_H - 2.0 - life * (SM_H - 7)
            x = SM_W / 2.0 - 0.8 + 2.4 * life + math.sin(p * 2.4) * (0.2 + life * 1.1)
            r = 1.4 + life * 2.9
            a = 240 if life < 0.42 else 200 if life < 0.62 else 140 if life < 0.80 else 76
            for yy in range(SM_H):
                for xx in range(SM_W):
                    dx, dy = xx - x, yy - y
                    if math.hypot(dx, dy) > r + 0.35 * math.sin(xx * 1.9 + p * 3.0 + yy * 2.3):
                        continue
                    side = (-dx - dy * 0.8) / max(0.8, r)
                    c.px[xx, yy] = pal[2 if side > 0.45 else 1 if side > -0.45 else 0][:3] + (a,)
        frames.append(c.img)
    return strip(frames)


def rain_frames(w, h, n, near_n, far_n, near_len, far_len, seed, slant=3):
    """A looping sheet of rain, w x h, n frames. The NEAR layer falls h/n px a frame (one full wrap over the loop),
    the FAR layer half that speed (its pattern repeats every h/2) — so the first and last frame join exactly.
    Streaks slant (wind) `slant` px across per length."""
    rng = random.Random(seed)
    near = [(rng.randrange(w), rng.randrange(h)) for _ in range(near_n)]
    far = [(rng.randrange(w), rng.randrange(h // 2)) for _ in range(far_n)]
    frames = []
    for f in range(n):
        c = Canvas(w, h, seed=f)
        for (x, y0) in far:
            for rep in (0, 1):
                y = (y0 + rep * (h // 2) + f * (h // 2) // n) % h
                for j in range(far_len):
                    a = int(120 * (0.35 + 0.65 * j / float(max(1, far_len - 1))))
                    c.put((x + (j * slant) // max(1, far_len)) % w, (y + j) % h, (126, 150, 196, a))
        for (x, y0) in near:
            y = (y0 + f * h // n) % h
            for j in range(near_len):
                t = j / float(max(1, near_len - 1))
                a = int(235 * (0.28 + 0.72 * t))
                col = (206, 222, 250) if t > 0.7 else (164, 188, 232)
                c.put((x + (j * slant) // max(1, near_len)) % w, (y + j) % h, col + (a,))
        frames.append(c.img)
    return strip(frames)


def splash_frames():
    """A raindrop's ripple on wet tile: a small ellipse that opens and fades (4 frames, 9x5)."""
    frames = []
    for f in range(4):
        c = Canvas(9, 5, seed=f)
        rx, ry = 1.2 + f * 1.05, 0.6 + f * 0.35
        a = int(210 * (1 - f / 4.0))
        for y in range(5):
            for x in range(9):
                d = ((x - 4) / rx) ** 2 + ((y - 2) / ry) ** 2
                if 0.55 <= d <= 1.15:
                    c.put(x, y, (200, 218, 244, a))
        if f == 0:
            c.put(4, 1, (235, 244, 255, 230))
            c.put(4, 0, (235, 244, 255, 150))
        frames.append(c.img)
    return strip(frames)


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    sheet_rows = []
    for run in (1, 2, 3):
        row = []
        for v in range(VARIANTS):
            img, m = window_view(run, v)
            img.save(os.path.join(OUT, 'view_%d_%d.png' % (run, v)))
            meta['view_%d_%d' % (run, v)] = m
            near = near_row(run, VIEW_W, GLASS_H, WINDOW_AT[v])
            near.save(os.path.join(OUT, 'view_near_%d_%d.png' % (run, v)))
            row.append((img, near))
        for v in range(STAIR_VARIANTS):
            img, m = stair_view(run, v)
            img.save(os.path.join(OUT, 'stair_view_%d_%d.png' % (run, v)))
            meta['stair_view_%d_%d' % (run, v)] = m
            near_row(run, STAIR_W, STAIR_H, STAIR_AT[v]).save(os.path.join(OUT, 'stair_view_near_%d_%d.png' % (run, v)))
        window_frame(run).save(os.path.join(OUT, 'window_frame_%d.png' % run))
        smoke_frames(run).save(os.path.join(OUT, 'smoke_%d.png' % run))
        sheet_rows.append((run, row))
    fire_frames().save(os.path.join(OUT, 'fire.png'))
    fire_frames(6, 8).save(os.path.join(OUT, 'fire_s.png'))
    explosion_frames(16).save(os.path.join(OUT, 'explosion.png'))
    explosion_frames(12).save(os.path.join(OUT, 'explosion_s.png'))
    # window rain: 44x52, 13 frames (near: 4px a frame; far: 2px)
    rain_frames(GLASS_W, GLASS_H, 13, 15, 10, 6, 3, seed=5, slant=3).save(os.path.join(OUT, 'rain_window.png'))
    # balcony rain: the opening, 78 tall, 13 frames (near 6px, far 3px)
    rain_frames(80, 78, 13, 28, 18, 7, 4, seed=9, slant=4).save(os.path.join(OUT, 'rain_balcony.png'))
    # stairwell rain: 72x78, 13 frames (near 6px, far 3px) — behind the stair windows' glass
    rain_frames(STAIR_RAIN_W, STAIR_H, 13, 22, 14, 7, 4, seed=13, slant=3).save(os.path.join(OUT, 'rain_stair.png'))
    splash_frames().save(os.path.join(OUT, 'splash.png'))
    meta['_sizes'] = {'glass': [GLASS_W, GLASS_H], 'frame': [FR_W, FR_H], 'frame_glass_centre': [FR_CX, FR_CY],
                      'fire': [FIRE_W, FIRE_H, FIRE_N], 'fire_s': [6, 8, FIRE_N], 'explosion': [16, 16, EXP_N], 'explosion_s': [12, 12, EXP_N], 'smoke': [SM_W, SM_H, SM_N],
                      'rain_window': [GLASS_W, GLASS_H, 13], 'rain_balcony': [80, 78, 13],
                      'rain_stair': [STAIR_RAIN_W, STAIR_H, 13], 'stair_view': [STAIR_W, STAIR_H], 'splash': [9, 5, 4],
                      'view': [VIEW_W, GLASS_H], 'pan': PAN, 'near_pan': NEAR_PAN, 'near_lift': NEAR_LIFT}
    with open(os.path.join(OUT, 'city_meta.json'), 'w') as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
    preview(sheet_rows)
    print('city: %d window views, frames, fire / explosion / smoke / rain / splash strips' % (3 * VARIANTS))


def preview(rows):
    """docs/art_reference/city/city_views.png — every view in its frame, three runs x four variants, 5x, + the strips."""
    Z = 5
    pad = 6
    cell_w, cell_h = FR_W * Z + pad, FR_H * Z + pad
    im = Image.new('RGBA', (cell_w * VARIANTS + 400, cell_h * 3 + 40), (30, 30, 34, 255))
    for ri, (run, views) in enumerate(rows):
        fr = Image.open(os.path.join(OUT, 'window_frame_%d.png' % run)).convert('RGBA')
        for vi, (v, near) in enumerate(views):
            cell = Image.new('RGBA', (FR_W, FR_H), (0, 0, 0, 0))
            pane = v.crop((PAN, 0, PAN + GLASS_W, GLASS_H))
            pane.alpha_composite(near.crop((NEAR_PAN, 0, NEAR_PAN + GLASS_W, GLASS_H)))
            cell.paste(pane, (FR_CX - GLASS_W // 2, FR_CY - GLASS_H // 2))
            # a slice of rain + fire on the night ones, so the preview shows the animation's look
            if run == 3:
                rn = Image.open(os.path.join(OUT, 'rain_window.png')).convert('RGBA').crop((3 * GLASS_W, 0, 4 * GLASS_W, GLASS_H))
                cell.alpha_composite(rn, (FR_CX - GLASS_W // 2, FR_CY - GLASS_H // 2))
            cell.alpha_composite(fr)
            big = cell.resize((FR_W * Z, FR_H * Z), Image.NEAREST)
            im.alpha_composite(big, (vi * cell_w + 4, ri * cell_h + 4))
    sx = cell_w * VARIANTS + 12
    for si, name in enumerate(('fire', 'explosion', 'smoke_3')):
        s = Image.open(os.path.join(OUT, name + '.png')).convert('RGBA')
        z = 3 if name != 'explosion' else 2
        s = s.resize((s.width * z, s.height * z), Image.NEAREST)
        if s.width > 380:
            s = s.crop((0, 0, 380, s.height))
        im.alpha_composite(s, (sx, 6 + si * 130))
    d = os.path.join(ROOT, 'docs', 'art_reference', 'city')
    os.makedirs(d, exist_ok=True)
    im.save(os.path.join(d, 'city_views.png'))


if __name__ == '__main__':
    main()

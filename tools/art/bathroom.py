"""Bathroom module — every art VARIANT (320 x 144 native pixel art, the living room's style).

Run:  python3 tools/art/bathroom.py [variant ...]      (no args = all)
Out:  assets/rooms/bathroom[_<v>].png (+ _floor.png), scenes/Room_Modules/bathroom[_<v>].tscn,
      docs/art_reference/modules/bathroom[_<v>]_x4.png + nodes/…_nodes.png

Variants (owner round 10 — "that bath is way too long… a horse water trough"; round 18 — the fixtures
come forward toward the walking lane, see solid3d.py):
  a  classic   — a roll-top bath on claw feet out in the room, a pedestal basin under a mirrored
                 cabinet, a wicker basket, a heated towel rail, a corner shower (the one step-up).
  b  avocado   — the 70s suite: a panelled bath with a glass screen on its front edge, an avocado toilet
                 + vanity unit, brown flower tiles, orange lino, a mop bucket, a radio on a stool.
  c  gilded    — something silly: a GOLD roll-top on a leopard rug, a gold throne of a toilet, marble,
                 a gilt mirror over a washstand, a champagne bucket by the tub, a chandelier.
  d  wet room  — squalid: a bath with its curtain drawn (hanging INSIDE it), a washing machine spewing
                 clothes, a laundry basket beside it, a basin on iron brackets, black mould.
  e  pink 50s  — a tiled pink bath with its curtain drawn back, a pink suite, a linen cupboard (step-up).
Nodes sit on the fixtures; stand-at fixtures are FRONT nodes — only tall storage is back-plane ('bp').
"""
import math
import os
import random
import sys
sys.path.insert(0, os.path.dirname(__file__))
import pixlib as PX
from pixlib import persp, flat_piece
from pixlib import Canvas, hexc, shade, mix, W, H, finish_module, rrect, setback, pp, pbox
import props3d

# --- shared palette ---------------------------------------------------------------------------
PORC = hexc('e1e0d6')
PORC_DK = hexc('bdbcb1')
PORC_LT = hexc('f1f0e8')
PORC_OUT = hexc('6d6c64')
CHROME = hexc('aab0b2')
CHROME_DK = hexc('7a8083')
MIRROR = hexc('8b9aa0')
MIRROR_HI = hexc('b8c3c4')
IRON = hexc('3b3a38')
SEAM = hexc('2a2622')
GLASS = hexc('a9bcbe', 150)
BLOOD = hexc('4a1d1b', 150)
TOWELS = [hexc('6e7f95'), hexc('c26b5a'), hexc('d8cfb4'), hexc('7d9a7a'), hexc('b38a5a')]


# --- shared shape helpers ---------------------------------------------------------------------


def tiled_wall(c, top, tile, tile_dk, grout, trim, size=8, skirting=True):
    c.rect(0, top, W - 1, 93, tile)
    c.rect(0, top, W - 1, top + 2, trim)
    for y in range(top + 3, 94, size):
        c.hline(0, W - 1, y, grout)
    for x in range(0, W, size):
        c.vline(x, top + 3, 93, grout)
    for y in range(top + 4, 93, size * 2):
        c.dither(0, y, W - 1, y + 1, tile_dk, 0.5)
    if skirting:
        c.rect(0, 94, W - 1, 99, trim)
        c.hline(0, W - 1, 94, shade(trim, 1.15))
    c.hline(0, W - 1, 99, SEAM)


def crown(c, col, hi):
    c.rect(0, 0, W - 1, 4, col)
    c.hline(0, W - 1, 4, hi)
    c.hline(0, W - 1, 5, shade(col, 0.8))


# The fixtures stand OUT from the wall in true perspective (owner round 15: "this toilet looks like
# it is painted onto the background"): each is described in wall coordinates + how far it comes out
# (pixlib.pp / pbox / pellipse), so we look DOWN into a basin, onto a seat and a cistern lid, and the
# side facing the middle of the room shows.


def _bottle(c, x, base, h, body, cap):
    """A little bottle standing ON a shelf (`base` = its bottom row): three wide, lit on the left, dark on the right, a neck and a cap, a label."""
    for yy in range(base - h + 3, base + 1):
        c.put(x, yy, shade(body, 1.25))
        c.put(x + 1, yy, body)
        c.put(x + 2, yy, shade(body, 0.7))
    c.hline(x, x + 2, base - h // 2, hexc('ece6d6'))                            # a label band
    c.put(x + 1, base - h + 2, shade(body, 0.8))                                # the neck
    c.hline(x, x + 2, base - h + 1, cap)
    c.put(x, base - h + 1, shade(cap, 1.3))
    c.put(x + 1, base - h, cap)


def _tin(c, x, base, w, h, body, lid):
    """A round tin / jar on a shelf: a body in three tones and a lid whose top is lit."""
    for yy in range(base - h + 2, base + 1):
        for xx in range(x, x + w):
            u = (xx - x) / max(1.0, w - 1.0)
            c.put(xx, yy, shade(body, 1.2) if u < 0.25 else (body if u < 0.7 else shade(body, 0.72)))
    c.hline(x, x + w - 1, base - h + 1, lid)
    c.hline(x, x + w - 1, base - h, shade(lid, 1.25))


def _carton(c, x, base, w, h, body):
    """A small box on a shelf: a lit front, a darker side, a label stripe across it."""
    c.rect(x, base - h + 1, x + w - 2, base, body)
    c.vline(x + w - 1, base - h + 2, base, shade(body, 0.7))
    c.hline(x, x + w - 1, base - h, shade(body, 1.3))                          # the lit top edge
    c.hline(x, x + w - 2, base - h // 2, hexc('ece6d6'))
    c.put(x + 1, base - h // 2 + 1, shade(body, 0.6))


def mirror_cabinet(c, x0, y0, x1, y1, frame, frame_out, open_door=True):
    """A medicine cabinet on the wall (owner round 49f: "the bathroom cabinet is lacking detail and depth"): a carcass with a lit top and a darker side facing the room's vanishing point and a soft
    shadow on the wall, a recessed back with its own light and shade, two shelves with a lit edge and a shadow under them, and things STANDING on them (bottles, a tin, a carton, a tube), each with
    its own volume; the mirror door hung open from its left hinge, foreshortened, with a bevel, a sheen and a knob. The mirror keeps its colour so the shared glass pass (`_mirror_glass`) shades it."""
    wall_shadow = (0, 0, 0, 46)
    c.rect(x0 + 3, y1 + 1, x1 + 1, y1 + 3, wall_shadow)                          # the cabinet's shadow on the wall beneath it (the right side is the window's)
    side = shade(frame, 0.66)
    c.rect(x1 + 1, y0 - 2, x1 + 1, y1, side)                                                      # the side face, toward the vanishing point (a px deep: the runtime window's box starts two columns on)
    c.rect(x0 + 1, y0 - 2, x1 + 1, y0 - 1, shade(frame, 1.12))                                     # the lit top
    c.hline(x0 + 2, x1 + 1, y0 - 3, frame_out)
    c.box(x0, y0, x1, y1, frame, frame_out)
    c.hline(x0 + 1, x1 - 1, y0 + 1, shade(frame, 1.25))                         # the lit edge of the frame
    c.vline(x0 + 1, y0 + 1, y1 - 1, shade(frame, 1.15))
    c.vline(x1 - 1, y0 + 2, y1 - 1, shade(frame, 0.82))
    ix0, iy0, ix1, iy1 = x0 + 3, y0 + 3, x1 - 3, y1 - 3                          # the opening
    c.rect(ix0, iy0, ix1, iy1, hexc('3e3a35'))
    c.rect(ix0, iy0, ix1, iy0 + 1, hexc('2a2723'))                                # the top of the recess in shadow
    c.vline(ix0, iy0 + 2, iy1, hexc('4a4640'))                                    # the left inner wall catches the light
    c.vline(ix1, iy0 + 2, iy1, hexc('2e2b27'))
    third = (iy1 - iy0) // 3
    shelves = [iy0 + third + 1, iy0 + 2 * third + 2]
    for sy in shelves:
        c.hline(ix0, ix1, sy, shade(frame, 1.18))                                  # the shelf's lit top
        c.hline(ix0, ix1, sy + 1, shade(frame, 0.8))                               # its front edge
        c.hline(ix0 + 1, ix1 - 1, sy + 2, hexc('26231f'))                           # the shadow under it
    top_base, mid_base, low_base = shelves[0] - 1, shelves[1] - 1, iy1
    _bottle(c, ix0 + 2, top_base, 7, hexc('c8562e'), hexc('f4f2ec'))                # top shelf: an orange pill bottle, a tin, a blue bottle
    _tin(c, ix0 + 7, top_base, 5, 3, hexc('d8d2c0'), hexc('9aa8b0'))
    if ix0 + 16 <= ix1:                                                              # (a narrow cabinet — the 240 px baked bathroom's — leaves the right-hand things out)
        _bottle(c, ix0 + 14, top_base, 6, hexc('5a8ab0'), hexc('2a3a4a'))
    _carton(c, ix0 + 2, mid_base, 5, 6, hexc('e0d6a8'))                              # middle: a carton, a tube lying, a jar
    c.hline(ix0 + 8, ix0 + 12, mid_base, hexc('c8c4b8')); c.hline(ix0 + 8, ix0 + 12, mid_base - 1, hexc('ece6d6')); c.put(ix0 + 13, mid_base - 1, hexc('3a7ab0')); c.put(ix0 + 13, mid_base, hexc('3a7ab0'))
    if ix0 + 19 <= ix1:
        _tin(c, ix0 + 15, mid_base, 5, 4, hexc('6a9a82'), hexc('d8d2c0'))
    c.rect(ix0 + 2, low_base - 3, ix0 + 9, low_base, hexc('d9c38a'))               # bottom: a folded flannel and a roll of plasters
    c.hline(ix0 + 2, ix0 + 9, low_base - 3, hexc('ece0b0')); c.hline(ix0 + 2, ix0 + 9, low_base - 1, shade(hexc('d9c38a'), 0.8))
    if ix0 + 16 <= ix1:
        _tin(c, ix0 + 12, low_base, 4, 3, hexc('b0b4b8'), hexc('d84a4a'))
    if open_door:
        sgn = -1 if open_door == 'left' else 1
        hx = x0 if sgn < 0 else x1                                                  # the hinge edge
        fx = hx + sgn * 7                                                           # the free edge, swung out and foreshortened
        top_f, bot_f = y0 + 2, y1 - 2                                               # nearer to us = a touch shorter in this view
        c.poly([(hx, y0), (fx, top_f), (fx, bot_f), (hx, y1)], frame)
        c.line(hx, y0, fx, top_f, frame_out); c.line(hx, y1, fx, bot_f, frame_out); c.vline(fx, top_f, bot_f, frame_out)
        mg = (hx - sgn, y0 + 2), (fx + (-sgn), top_f + 2), (fx + (-sgn), bot_f - 2), (hx - sgn, y1 - 2)
        c.poly(list(mg), MIRROR)
        c.line(hx - sgn * 2, y1 - 6, fx - sgn * 2, top_f + 6, MIRROR_HI)           # a sheen across it
        c.vline(fx - sgn, top_f + 2, bot_f - 2, shade(frame, 1.2))                   # the door's thickness on the free edge
        for hy in (y0 + 5, y1 - 5):                                                  # two brass hinges
            c.put(hx, hy, hexc('c8a050')); c.put(hx - sgn, hy, hexc('e8d080'))
        c.put(fx - sgn, (top_f + bot_f) // 2, hexc('c8a050'))                         # the knob


def shower3d(c, x0, x1, top, tile, grout, depth=14, tray=PORC, tray_out=PORC_OUT, behind_glass=None):
    """A WALK-IN shower that stands out into the room (owner round 33 — "This shower glass is just flat against the wall, it
    should have geometry and stick out with the shower floor"): the tiled back wall, a TRAY coming `depth` px out (its lit top,
    its lip, a drain), the shower head on the wall — then a glass SIDE SCREEN on the tray's left edge running from the wall to
    the tray's front, in perspective, so everything behind it is seen through the glass. `behind_glass(c)` draws what stands
    inside (soap, mould) before the glass goes on. Returns where the bottles on the tray stand (for the node)."""
    c.rect(x0, top, x1, 99, tile)
    for y in range(top + 4, 99, 8):
        c.hline(x0, x1, y, grout)
    g = pbox(c, x0, 97, x1, 100, 0, depth, tray, shade(tray, 1.08), shade(tray, 0.75), tray_out)
    dr = _P3((x0 + x1) / 2.0, 97, depth * 0.55)                                     # the drain, mid-tray
    c.ellipse(dr[0], dr[1], 2.2, 0.8, shade(tray, 0.6))
    props3d.shower_set(c, x1 - 9, top + 6, top + 44)                                  # the riser + rose on the wall, its valve
    # two bottles stood on the tray against the back wall, at the right
    bx = x1 - 9
    for (dx, col, h) in ((0, hexc('5a8ab0'), 8), (4, hexc('e0c060'), 6)):
        b = _P3(bx + dx, 97, 3)
        c.rect(b[0] - 1, b[1] - h, b[0] + 1, b[1] - 1, col)
        c.vline(b[0] - 1, b[1] - h, b[1] - 1, shade(col, 1.2))
        c.rect(b[0] - 1, b[1] - h - 1, b[0], b[1] - h - 1, shade(col, 0.6))
    if behind_glass is not None:
        behind_glass(c)
    # the glass side screen: the plane x = x0 from the wall (depth 0) to the tray's front (depth), tray top up to `top`
    a0, a1 = _P3(x0, top, 0), _P3(x0, top, depth)
    b0, b1 = _P3(x0, 97, 0), _P3(x0, 97, depth)
    c.poly([a0, a1, b1, b0], GLASS)
    c.line(a0[0], a0[1], a1[0], a1[1], CHROME_DK)                                    # its top rail
    c.line(a1[0], a1[1], b1[0], b1[1], CHROME)                                       # the front edge, catching the light
    c.line(a1[0] + 1, a1[1], b1[0] + 1, b1[1], CHROME_DK)
    c.line(a0[0], a0[1], b0[0], b0[1], CHROME_DK)                                    # the wall channel
    for k in (0.35, 0.6):                                                            # two slanting reflections
        p0 = _P3(x0, top + (97 - top) * k, depth * 0.25)
        p1 = _P3(x0, top + (97 - top) * (k - 0.22), depth * 0.75)
        c.line(p0[0], p0[1], p1[0], p1[1], hexc('dde6e6'))
    return _P3(bx + 1, 97, 3)


# --- FIXTURES BROUGHT FORWARD (owner round 18: "the bathroom scene looks a bit more compact… the
# original design specifications had these items a little more closer to player, meaning we shouldn't
# always be needing to move up to a secondary plane to scavenge"). A toilet, a basin, a bath and a
# washing machine are things you STAND AT, so they come out from the wall toward the walking lane —
# 16-20 px of floor — and are drawn as real solids (tools/art/solid3d.py). Their nodes are FRONT nodes.
import solid3d as S3
from solid3d import P as _P3


def cistern3d(L, wcx, top, bottom, hw, d1, porc):
    """A close-coupled CISTERN (owner round 18: the box one "looks massive, like an air conditioner
    unit"): a rounded body a little narrower than the seat, stood on the back of the pan, and a LID
    that overhangs it all round — its lit top, its rounded front edge, the shadow line under it."""
    lit, dk = shade(porc, 1.12), shade(porc, 0.8)
    for i in range(int(bottom - (top + 2)) + 1):
        y = bottom - i
        plan = S3.rrect_plan(wcx - hw, wcx + hw, 0.0, d1, 2.5, 1.6)
        _shade_poly(L, [S3.P(x, y, d) for (x, d) in plan], lit, porc, dk)
    under = S3.rrect_plan(wcx - hw - 0.8, wcx + hw + 0.8, 0.0, d1 + 0.8, 3.0, 2.0)
    _shade_poly(L, [S3.P(x, top + 2, d) for (x, d) in under], shade(porc, 0.72), shade(porc, 0.66), shade(porc, 0.6))
    for y in (top + 1, top):
        _shade_poly(L, [S3.P(x, y, d) for (x, d) in under], shade(lit, 1.05), shade(porc, 1.06), shade(porc, 0.9))
    a_, b_ = S3.P(wcx - hw + 1, top, d1 + 0.6), S3.P(wcx + hw - 1, top, d1 + 0.6)
    L.hline(a_[0], b_[0], a_[1], shade(porc, 1.25))                                     # its lit front edge


def toilet3d(c, cx, **kw):
    """A toilet at screen x `cx`. It is drawn ONCE, straight on at the vanishing point's own x and then slid sideways to `cx` (owner round 48i: "the toilet has a poor looking bowl and a
    cistern that doesn't match in fit"): the room's perspective shears everything that stands out from the wall away from the middle - the bowl (12 px out) sat 7 px to the side of the
    cistern against the wall on a toilet near a module's edge, so the two never lined up. A fixture this small is seen head-on: one axis, the cistern centred over the bowl."""
    tmp = Canvas(c.w, c.h)
    _toilet3d_raw(tmp, S3.VP, **kw)
    bb = tmp.img.getbbox()
    if bb is None:
        return cx
    dx = int(round(cx - S3.VP))
    crop = tmp.img.crop(bb)
    x0, y0 = bb[0] + dx, bb[1]
    if x0 < 0:
        crop = crop.crop((-x0, 0, crop.width, crop.height))
        x0 = 0
    if x0 + crop.width > c.w:
        crop = crop.crop((0, 0, c.w - x0, crop.height))
    c.img.alpha_composite(crop, dest=(x0, y0))
    c.px = c.img.load()
    return cx


def _toilet3d_raw(c, cx, porc=PORC, out=PORC_OUT, lid_up=False, seat=None, lever=CHROME, cistern=True, crest=None):
    """A close-coupled toilet facing the room: the cistern against the wall (0..6 out), the bowl
    coming 20 px out toward us, its seat an oval seen from above, the pan narrowing to its foot."""
    seat = seat or porc
    wcx = S3.wall_x(cx, 12)
    lit, dk = shade(porc, 1.12), shade(porc, 0.78)
    foot = pp(wcx, 100, 12)
    c.shadow(foot[0], foot[1] + 1, 12, 2, 110)
    lay = S3.Layer()
    L = lay.c
    if cistern:
        cistern3d(L, wcx, 71, 84, 10.0, 5.6, porc)
    sl = S3.lerp_slices(100, 98, (6.8, 12.0, 4.6), (5.6, 12.0, 4.0))                                # a small flare at the foot ...
    sl += S3.lerp_slices(98, 85, (5.6, 12.0, 4.0), (9.4, 12.5, 7.2), ease=lambda t: t ** 0.85)     # ... and the pan opens like a bowl to the seat (a trapezoid from the front, not a drum)
    S3.lathe(L, wcx, sl, porc, lit, dk)
    lay.commit(c, out)
    if cistern:
        f = _P3(wcx + 7.6, 74, 5.8)
        c.rect(f[0] - 3, f[1], f[0], f[1] + 1, lever)                              # the flush lever
        c.put(f[0] + 1, f[1], shade(lever, 0.7))
        if crest is not None:                                                       # a moulded front panel + a crown
            a_, b_ = _P3(wcx - 7, 75, 5.7), _P3(wcx + 7, 82, 5.7)
            c.box(a_[0], a_[1], b_[0], b_[1], shade(porc, 1.02), shade(porc, 0.7))
            c.hline(a_[0] + 1, b_[0] - 1, a_[1] + 1, shade(porc, 1.2))
            m_ = ((a_[0] + b_[0]) // 2, (a_[1] + b_[1]) // 2)
            c.hline(m_[0] - 2, m_[0] + 2, m_[1] + 1, crest)
            for dx in (-2, 0, 2):
                c.put(m_[0] + dx, m_[1], crest)
            c.put(m_[0] - 2, m_[1] - 1, crest); c.put(m_[0] + 2, m_[1] - 1, crest); c.put(m_[0], m_[1] - 2, crest)
    # the seat, an oval from above
    ex, ey, erx, ery = S3.ell_geo(wcx, 84.5, 5.0, 20.0, 10.0)
    c.ellipse(ex, ey + 2, erx + 1, ery + 1, out)                                             # the seat has a THICKNESS: its underside shows below the rim
    S3.fill_ellipse_shaded(c, ex, ey + 1.5, erx, ery, shade(seat, 0.9), shade(seat, 0.72), shade(seat, 0.55))
    c.ellipse(ex, ey, erx + 1, ery + 1, out)
    S3.fill_ellipse_shaded(c, ex, ey, erx, ery, shade(seat, 1.12), seat, shade(seat, 0.82))
    if lid_up:
        ix, iy, irx, iry = S3.ell_geo(wcx, 84.5, 7.5, 18.0, 6.8)
        c.ellipse(ix, iy, irx, iry, shade(porc, 0.6))                           # the open pan
        c.ellipse(ix, iy + iry * 0.35, irx * 0.72, iry * 0.55, (96, 110, 100, 255))   # the water
        l0, l1 = _P3(wcx - 9.5, 70, 7.0), _P3(wcx + 9.5, 84, 7.0)
        rrect(c, l0[0], l0[1], l1[0], l1[1], out, 3)                             # the lid, up against the cistern
        rrect(c, l0[0] + 1, l0[1] + 1, l1[0] - 1, l1[1] - 1, seat, 3)
        c.hline(l0[0] + 3, l1[0] - 3, l0[1] + 2, shade(seat, 1.14))
    else:
        c.hline(int(ex - erx * 0.55), int(ex + erx * 0.2), int(round(ey - ery)) + 1, shade(seat, 1.22))
        c.hline(int(ex - erx * 0.7), int(ex + erx * 0.7), int(round(ey + ery)), shade(seat, 0.7))
    return wcx


BASIN_HALF = 9.0           # the basin's half-width in WALL units: a classic RECTANGULAR basin ~20 px across (owner: "they look like giant toilet bowls… a classic basin, rectangular, not oval, not as wide")
BASIN_D0, BASIN_D1 = 3.0, 15.0


def _basin_geo(wcx, rim=70):
    return S3.ell_geo(wcx, rim, BASIN_D0, BASIN_D1, BASIN_HALF)


def basin_axis(wcx, rim=70):
    """THE screen column a basin built at wall x `wcx` is symmetric about: the centre of its slab. Everything of the basin — column, slab, rim, tap, deck — is built about this one
    column, so both sides are the same by construction."""
    return int(round(_basin_geo(wcx, rim)[0]))


def basin_rows(wcx, rim=70):
    """The rows and columns a basin at wall x `wcx` is built on (`basin3d` and tools/art/symmetry_audit.py both read them): the axis `sx`, the slab's centre row `ry` and half-sizes
    `erx` / `ery` (the rim is a RECTANGLE about them), its back row `r_top`, front row `r_lip`, the underside's lowest row `r_bot`, the column's `foot` row and the back deck's top row `yt`."""
    ex_, ey_, erx_, ery_ = _basin_geo(wcx, rim)
    ry, erx, ery = int(round(ey_)), int(round(erx_)), max(3, int(round(ery_)))
    return dict(sx=basin_axis(wcx, rim), ry=ry, erx=erx, ery=ery, r_top=ry - ery, r_lip=ry + ery, r_bot=ry + ery + 5, foot=int(round(pp(wcx, 100, 8)[1])), yt=ry - ery - 4)


def basin3d(c, wcx, rim=70, porc=PORC, out=PORC_OUT, tap=CHROME, pedestal=True, inside=None, drip=False, things=None):
    """A classic basin coming ~12 px out from the wall, hung / stood on WALL x `wcx` (hang the mirror over the same x). (Owner round 49k: "those basins are enormously wide — they look like
    giant toilet bowls… a central column rising from the floor to hold the basin, a more classic rectangular style rather than the oval, and not as wide".) Built about ONE column `sx`
    = `basin_axis(wcx)` from integer row profiles, so every edge is a mirror image; only the SHADING is lit from the left. Top to bottom: a back upstand (the strip the taps and the
    tumbler stand on, a little wider than the slab, wholly ABOVE the rim), the SLAB — a rectangle seen from above, its front corners rounded a pixel, a rim two pixels thick round a
    rectangular opening (far wall lit, the floor in shade, overflow slot, plughole) — a tapering apron under it, and then either a CENTRAL COLUMN (a collar, a straight shaft with a
    highlight, a plinth on the floor) or a P-trap and a waste pipe running back to the wall, on two iron brackets. Returns (sx, spot) — the axis and the node spot of the things on the deck."""
    g = basin_rows(wcx, rim)
    sx, ry, erx, ery, r_top, r_lip, r_bot, foot = g['sx'], g['ry'], g['erx'], g['ery'], g['r_top'], g['r_lip'], g['r_bot'], g['foot']

    def tone(h_, dx):
        u = dx / float(max(1, h_))
        return shade(porc, 1.17) if u < -0.62 else (shade(porc, 1.06) if u < -0.2 else (porc if u < 0.3 else (shade(porc, 0.88) if u < 0.68 else shade(porc, 0.75))))

    def rows(L, y0, y1, hw_fn, tone_fn):
        for y in range(y0, y1 + 1):
            h_ = hw_fn(y)
            for x in range(sx - h_, sx + h_ + 1):
                L.put(x, y, tone_fn(h_, x - sx))

    # -- what hangs under a wall basin (drawn first: the slab covers its top): a P-trap, a pipe back to the wall and down it, two iron brackets
    if not pedestal:
        for side in (-1, 1):
            bx = sx + side * (erx - 3)
            c.rect(bx - 1, r_bot - 2, bx + 1, r_bot + 4, IRON)                          # a bracket's arm under each side of the slab, the same distance from the axis
            c.hline(bx - 1, bx + 1, r_bot + 4, shade(IRON, 1.5))
        wx = int(round(wcx))
        pipe = (shade(IRON, 1.5), IRON, shade(IRON, 0.75))                              # a 3-px pipe, lit on its left
        for k_, col_ in zip((-1, 0, 1), pipe):
            c.vline(sx + k_, r_bot, r_bot + 3, col_)                                  # the trap, straight down from the plughole
            c.vline(wx + k_, r_bot + 4, 99, col_)                                     # and down the wall to the floor
        c.rect(min(sx, wx) - 1, r_bot + 4, max(sx, wx) + 1, r_bot + 6, IRON)         # the run back to the wall
        c.hline(min(sx, wx) - 1, max(sx, wx) + 1, r_bot + 4, shade(IRON, 1.5))
        props3d.pipe_joint(c, wx, 91)                                                 # a joint on it, weeping rust
    else:
        c.shadow(sx, foot + 1, 8, 2, 100)

    lay = S3.Layer()
    L = lay.c
    # -- the back upstand: ABOVE the rim, 4 rows: a lit top, a two-row front face, a dark under-edge touching the rim's back
    dw = erx + 2
    yt = g['yt']
    for x in range(sx - dw, sx + dw + 1):
        u = (x - sx) / float(dw)
        k = 1.08 if u < -0.5 else (1.0 if u < 0.5 else 0.93)
        L.put(x, yt, shade(porc, 1.2 * k))
        L.put(x, yt + 1, shade(porc, 1.0 * k)); L.put(x, yt + 2, shade(porc, 0.86 * k))
        L.put(x, yt + 3, shade(porc, 0.62))

    # -- the central column (a collar under the apron, a straight shaft, a plinth on the floor) — or the slab alone on its brackets
    if pedestal:
        pl = 3                                                                      # rows of plinth at the foot

        def hw_col(y):
            if y <= r_bot + 2:
                return 4                                                            # the collar under the apron
            if y > foot - pl:
                return 6                                                            # the plinth, 13 wide
            return 3                                                                # the shaft, 7 wide
        rows(L, r_bot + 1, foot, hw_col, tone)
        for y in range(r_bot + 3, foot - pl):                                       # a highlight down the shaft
            L.put(sx - 1, y, shade(porc, 1.2))
        L.hline(sx - 6, sx + 6, foot - pl + 1, shade(porc, 1.14))                   # the plinth's lit top edge
        L.hline(sx - 3, sx + 3, r_bot + 3, shade(porc, 0.7))                        # the shadow the collar throws on the shaft

    # -- the apron: the slab's front face, tapering inward toward its underside
    def hw_apron(y):
        u = min(1.0, (y - r_lip) / float(max(1, r_bot - r_lip)))
        return erx - int(round(3 * u))
    rows(L, r_lip, r_bot, hw_apron, tone)
    for y in range(r_lip + 1, r_bot):                                               # a soft highlight down the lit side of the apron
        L.put(sx - int(round(hw_apron(y) * 0.6)), y, shade(porc, 1.22))
    L.hline(sx - erx + 2, sx + erx - 2, r_lip + 1, shade(porc, 0.72))              # the shadow under the lip

    # -- the rim: a rectangle (its front corners rounded a pixel), lit left, in shade right
    for y in range(ry - ery, ry + ery + 1):
        cut = 1 if y == ry + ery else 0
        for x in range(sx - erx + cut, sx + erx - cut + 1):
            u = (x - sx) / float(max(1, erx))
            L.put(x, y, shade(porc, 1.22) if u < -0.4 else (shade(porc, 1.1) if u < 0.25 else (shade(porc, 1.0) if u < 0.6 else shade(porc, 0.9))))
    # -- the opening: a rectangle inside a two-pixel rim, far wall lit, a mid band, the floor in shade
    inside = inside or shade(porc, 0.86)
    irx = erx - 2
    for y in range(ry - ery + 1, ry + ery):
        t = (y - ry) / float(max(1, ery))
        col = shade(inside, 1.14) if t < -0.4 else (inside if t < 0.35 else shade(inside, 0.8))
        cut = 1 if y == ry + ery - 1 else 0
        for x in range(sx - irx + cut, sx + irx - cut + 1):
            u = (x - sx) / float(max(1, irx))
            L.put(x, y, shade(col, 1.04) if u < -0.62 else (shade(col, 0.92) if u > 0.62 else col))
    L.hline(sx - 3, sx + 3, ry + ery - 2, shade(inside, 0.7))                          # the bowl's floor, a darker strip toward the front
    L.hline(sx - 1, sx + 1, ry - ery + 1, shade(inside, 0.45))                        # the overflow slot, high on the back wall
    L.put(sx, ry + 1, shade(porc, 0.3))                                                # the plughole
    L.hline(sx - erx + 3, sx + erx - 3, ry + ery, shade(porc, 1.26))                   # the lit front lip

    # -- taps on the deck: a mixer pillar on the axis with a spout over the bowl, and a hot and a cold cross-head the same distance either side
    base = yt + 1
    for dx, k in ((-1, 1.2), (0, 1.0), (1, 0.7)):                                      # the pillar, 3 wide, 5 tall
        L.vline(sx + dx, base - 5, base, shade(tap, k))
    L.hline(sx - 2, sx + 2, base - 6, shade(tap, 1.2)); L.hline(sx - 2, sx + 2, base - 5, shade(tap, 0.85))   # its head
    L.hline(sx - 1, sx + 1, base + 1, shade(tap, 0.8))                                 # the spout leaves the pillar low, 3 wide, and runs forward over the deck's face ...
    L.vline(sx, base + 2, r_top + 1, shade(tap, 0.7))
    L.hline(sx - 1, sx + 1, r_top + 2, shade(tap, 0.55))                               # ... to a wider tip hanging over the bowl
    for side, dot in ((-1, hexc('c84a4a')), (1, hexc('4a7ac8'))):
        hx = sx + side * 7
        L.hline(hx - 1, hx + 1, base - 2, shade(tap, 1.15))
        L.vline(hx, base - 1, base, shade(tap, 0.85))
        L.put(hx, base - 3, dot)
    lay.commit(c, out)

    spot = (sx, base)
    if things is not None:                                                         # what lives on the deck, at its left end
        spot = rim_things(c, sx - dw + 4, yt + 1, **things)
    if drip:                                                                       # a tap nobody will fix now
        PX.anim(sx, r_top + 4, 'drip', fall=max(2, ry + 2 - (r_top + 4)), color='c8dce4')
    return sx, spot


WATER_BLUE = hexc('5b90c2')                      # the water in every bath: a cool daylight blue (owner round 49f: "the tub water should be blue… real water")


def water3d(c, opening, plan, y, water=None, seed=1, ripple=None, tone_in=None):
    """Water in a bath, seen from above at the tub's own angle (owner round 49f: a flat green slab read as dirty paint). `plan` is the water's outline (x, d) at screen height `y` (a few px
    below the rim), `opening` the tub's opening on screen — the water is clipped to it. What makes it water rather than a coloured shape, all of it from the SAME plan so it sits in the
    bath's own perspective: a depth grade (a pale sky-glint far side → a deeper tone toward us, in four dithered steps), the far wall's reflection in the first rows under it, a 1-px bright
    meniscus where it meets the tub's walls, a slanting sheen, and rings spreading from `ripple` (x, d) — a drop from the tap — each fainter and wider than the last."""
    water = water or WATER_BLUE
    wall = tone_in or shade(water, 0.55)

    def _draw(l):
        S3.plan_poly(l, plan, y, water)
        pts = [S3.P(x, y, d) for (x, d) in plan]
        x0_, x1_ = min(p_[0] for p_ in pts), max(p_[0] for p_ in pts)
        y0_, y1_ = min(p_[1] for p_ in pts), max(p_[1] for p_ in pts)
        opaque = lambda x, yy: 0 <= x < W and 0 <= yy < H and l.px[x, yy][3] > 0
        sky = mix(water, hexc('d8e8f4'), 0.42)
        deep = shade(water, 0.74)
        top_of = {}
        for x in range(x0_, x1_ + 1):                                                  # each column's top edge (the far side) and the grade
            for yy in range(y0_, y1_ + 1):
                if opaque(x, yy):
                    top_of[x] = yy
                    break
        for yy in range(y0_, y1_ + 1):
            t = (yy - y0_) / max(1.0, float(y1_ - y0_))
            for x in range(x0_, x1_ + 1):
                if not opaque(x, yy):
                    continue
                band = min(3, int(t * 4.0))                                                # four hard bands, pale far side -> deep near side (no dither: a strip this thin turns to noise)
                col = mix(sky, deep, band / 3.0)
                dy_ = yy - top_of.get(x, yy)
                if dy_ < 1:
                    col = mix(col, wall, 0.55)                                           # the far wall's reflection, one row
                l.put(x, yy, col)
        edge = []
        for yy in range(y0_, y1_ + 1):                                                  # the meniscus: the water's own outline, but not its near edge (the lip hides that)
            for x in range(x0_, x1_ + 1):
                if opaque(x, yy) and (not opaque(x - 1, yy) or not opaque(x + 1, yy) or not opaque(x, yy - 1)):
                    edge.append((x, yy))
        for (x, yy) in edge:
            l.put(x, yy, shade(water, 1.42))
        rng = random.Random(seed)
        for k in range(3):                                                              # the sheen: short slanting dashes of reflected light
            sx = int(x0_ + (x1_ - x0_) * (0.24 + 0.24 * k) + rng.randint(-2, 2))
            sy = int(y0_ + (y1_ - y0_) * (0.30 + 0.16 * (k % 2)))
            for j in range(3 + (k % 2)):
                if opaque(sx + j, sy - (j + 1) // 2):
                    l.put(sx + j, sy - (j + 1) // 2, hexc('f2f8fc') if j == 1 else mix(sky, hexc('ffffff'), 0.6))
        if ripple is not None:
            for ri, rad in enumerate((3.5, 8.0, 12.5)):                                 # rings from a drop, in the bath's own plan: a continuous line, fainter as it widens
                seen_ = set()
                a_ = 0.0
                while a_ < math.tau:
                    q = S3.P(ripple[0] + rad * math.cos(a_), y, ripple[1] + rad * 0.7 * math.sin(a_))
                    if q not in seen_ and opaque(q[0], q[1]):
                        seen_.add(q)
                        l.put(q[0], q[1], mix(l.px[q[0], q[1]][:3], hexc('e4f2fa'), 0.50 - 0.14 * ri))
                    a_ += 0.05
    S3.masked(c, opening, _draw)


def bath3d(c, x0, x1, rim, d1=20, body=PORC, lit=PORC_LT, dk=PORC_DK, out=PORC_OUT, inside=None, water=None,
           panel=None, ripple=None, seed=1):
    """A built-in bath along the wall, its front 20 px out: x0..x1 is where its FRONT shows on screen.
    We look over the front rim INTO it: the far inner wall lit, the bottom, water if any. Returns
    (wall x0, wall x1) and the front face's screen corners."""
    wx0, wx1 = S3.wall_x(x0, d1), S3.wall_x(x1, d1)
    inside = inside or shade(body, 0.82)
    foot = pp((wx0 + wx1) / 2, 100, d1)
    c.shadow(foot[0], foot[1] + 1, (x1 - x0) // 2 + 3, 2, 110)
    f = pbox(c, wx0, rim, wx1, 100, 0, d1, body, lit, dk, out)
    op = S3.rrect_plan(wx0 + 4, wx1 - 4, 3, d1 - 3, 6, 3)
    opening = S3.plan_screen(op, rim)
    c.poly([(int(round(x)), int(round(y))) for (x, y) in opening], shade(inside, 1.1))   # the far inner wall
    bot = S3.rrect_plan(wx0 + 8, wx1 - 8, 5, d1 - 5, 6, 3)
    S3.masked(c, opening, lambda l: S3.plan_poly(l, bot, rim + 14, inside))              # the bottom
    if water is not None:
        wat = S3.rrect_plan(wx0 + 5, wx1 - 5, 3.5, d1 - 3.5, 6, 3)
        rp = None if ripple is None else ((wx0 + ripple[1]) if ripple[0] == 'l' else (wx1 - ripple[1]), d1 / 2.0)     # ('l' | 'r', how far in from that end): where the tap drips
        water3d(c, opening, wat, rim + 3, water, seed=seed, ripple=rp, tone_in=shade(inside, 0.9))
    a_, b_ = _P3(wx0 + 4, rim, d1 - 3), _P3(wx1 - 4, rim, d1 - 3)
    c.line(a_[0] + 3, a_[1], b_[0] - 3, b_[1], shade(lit, 1.05))                       # the near lip, lit
    return wx0, wx1, f


def bath_front(c, wx0, wx1, rim, d_from, d1=20, body=PORC, lit=PORC_LT, dk=PORC_DK, out=PORC_OUT):
    """Re-draw the parts of a bath IN FRONT of depth d_from (after a curtain has been hung inside it):
    the two end rims from d_from forward, the front rim, the front face — so the curtain's hem goes
    down INTO the tub, behind the front rim."""
    for (ea, eb) in ((wx0, wx0 + 4), (wx1 - 4, wx1)):
        c.poly([_P3(ea, rim, d_from), _P3(eb, rim, d_from), _P3(eb, rim, d1), _P3(ea, rim, d1)], lit)
    c.poly([_P3(wx0, rim, d1 - 3), _P3(wx1, rim, d1 - 3), _P3(wx1, rim, d1), _P3(wx0, rim, d1)], lit)
    fl, fbr = _P3(wx0, rim, d1), _P3(wx1, 100, d1)
    c.rect(fl[0], fl[1], fbr[0], fbr[1], body)
    for (ea, eb) in ((wx0, wx0 + 4), (wx1 - 4, wx1)):                              # rim inner edges
        q0, q1 = _P3(eb if ea == wx0 else ea, rim, d_from), _P3(eb if ea == wx0 else ea, rim, d1 - 3)
        c.line(q0[0], q0[1], q1[0], q1[1], shade(lit, 0.85))
    for (e_, seen) in ((wx0, wx0 > S3.VP), (wx1, wx1 < S3.VP)):                     # the END PANEL that shows (the one facing the room's middle): the hem is inside the tub, behind it
        if seen:
            c.poly([_P3(e_, rim, 0), _P3(e_, rim, d1), _P3(e_, 100, d1), _P3(e_, 100, 0)], dk)
            for (qa, qb) in ((_P3(e_, rim, 0), _P3(e_, rim, d1)), (_P3(e_, rim, 0), _P3(e_, 100, 0)), (_P3(e_, 100, 0), _P3(e_, 100, d1))):
                c.line(qa[0], qa[1], qb[0], qb[1], out)
    c.line(fl[0], fl[1], _P3(wx0, rim, d_from)[0], _P3(wx0, rim, d_from)[1], out)
    c.line(_P3(wx1, rim, d1)[0], fl[1], _P3(wx1, rim, d_from)[0], _P3(wx1, rim, d_from)[1], out)
    c.hline(fl[0], fbr[0], fl[1], out)
    c.hline(fl[0], fbr[0], fbr[1], out)
    c.vline(fl[0], fl[1], fbr[1], out)
    c.vline(fbr[0], fl[1], fbr[1], out)
    c.hline(fl[0] + 1, fbr[0] - 1, fl[1] + 1, shade(lit, 1.05))
    return fl, fbr


def shower_rail(c, wx0, wx1, rail_y, d_r, returns=True):
    """A chrome curtain rail over a bath: a rod along the tub at depth d_r, returning to the wall at
    both ends, a ceiling stay in the middle — clearly a RAIL (owner round 18: a pipe on the wall read
    as one, and the curtain looked higher than it)."""
    a_, b_ = _P3(wx0, rail_y, d_r), _P3(wx1, rail_y, d_r)
    if returns:
        for wx in (wx0, wx1):
            q0, q1 = _P3(wx, rail_y, 0), _P3(wx, rail_y, d_r)
            c.line(q0[0], q0[1], q1[0], q1[1], CHROME_DK)
            c.rect(q0[0] - 1, q0[1] - 1, q0[0] + 1, q0[1] + 1, CHROME_DK)          # the wall flange
    m = _P3((wx0 + wx1) / 2, rail_y, d_r)
    c.vline(m[0], 0, m[1], CHROME_DK)                                             # the ceiling stay
    c.hline(a_[0], b_[0], a_[1], CHROME)
    c.hline(a_[0], b_[0], a_[1] + 1, CHROME_DK)
    return a_[1]


def curtain_in_tub(c, wx0, wx1, rim, d_r, rail_y, col, closed_from, closed_to, bunch_at, d1=20, prints=None):
    """A shower curtain hanging from a rail INSIDE a bath (owner round 17/18: its bottom goes INTO the
    tub, not over its front): from just under the rail down past the rim — the front of the bath is
    re-drawn after it, so the hem disappears behind the front rim. `closed_from`..`closed_to` (wall x)
    is the drawn part, `bunch_at` the end its gathered folds hang at. It can only hang between the tub's
    two inner walls (round 59: drawn out to the OUTER edge, it hung down over the end of the bath)."""
    closed_from, closed_to = max(closed_from, wx0 + 4), min(closed_to, wx1 - 4)
    bunch_at = min(max(bunch_at, wx0 + 4), wx1 - 4)
    ry = _P3(wx0, rail_y, d_r)[1]
    top = ry + 2
    hem = _P3(wx0, rim + 10, d_r)[1]
    xa, xb = _P3(closed_from, rail_y, d_r)[0], _P3(closed_to, rail_y, d_r)[0]
    pleated_curtain(c, xa, xb, top, hem, col, period=7)
    for rx_ in range(xa, xb + 1, 7):                                              # rings ON the rail
        c.put(rx_, ry, shade(CHROME, 1.1)); c.put(rx_, ry + 2, CHROME_DK)
    bx = _P3(bunch_at, rail_y, d_r)[0]
    b0, b1 = (bx - 6, bx) if bunch_at > (closed_from + closed_to) / 2 else (bx, bx + 6)
    pleated_curtain(c, b0, b1, top, hem, shade(col, 0.92), period=2, rings=False, wave=0.5)
    return xa, xb, top, hem


def _shade_poly(c, pts, lit, mid, dk):
    """Fill a screen polygon in three vertical bands (lit left, dark right) of its own width."""
    from PIL import Image as _Im, ImageDraw as _ID
    xs = [p_[0] for p_ in pts]
    x0_, x1_ = min(xs), max(xs)
    m = _Im.new('L', (W, H), 0)
    _ID.Draw(m).polygon([(float(x), float(y)) for (x, y) in pts], fill=255)
    bb = m.getbbox()
    if bb is None:
        return
    mp = m.load()
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            if mp[x, y]:
                u = (x - x0_) / max(1.0, x1_ - x0_)
                c.put(x, y, lit if u < 0.22 else (mid if u < 0.78 else dk))


def clawfoot3d(c, cx, length, rim, porc, porc_lt, porc_dk, out, feet, inside, water=None, d0=5.0, d1=21.0,
               bubbles=None, ripple=None, seed=1):
    """A free-standing ROLL-TOP bath on claw feet, out in the room (d0..d1 from the wall): a stack of
    rounded slices swelling up to the rolled lip, the feet under it (the far pair behind), and we
    look down over the lip into it — the far inner wall lit, the water (or the bottom)."""
    wcx = S3.wall_x(cx, (d0 + d1) / 2)
    wx0, wx1 = wcx - length / 2.0, wcx + length / 2.0
    body_bot = rim + 15
    foot_c = pp(wcx, 100, (d0 + d1) / 2)
    c.shadow(foot_c[0], foot_c[1] + 1, int(length * 0.6), 3, 110)

    def _foot(fx, fd, col):
        a_, b_ = _P3(fx, body_bot - 1, fd), _P3(fx, 100, fd)
        c.rect(a_[0] - 1, a_[1], a_[0] + 1, b_[1] - 2, col)
        c.hline(b_[0] - 2, b_[0] + 2, b_[1] - 1, col)                         # the ball and claw
        c.hline(b_[0] - 3, b_[0] + 3, b_[1], shade(col, 0.8))
        c.put(b_[0] - 1, b_[1] - 2, shade(col, 1.3))
    for fx in (wx0 + 9, wx1 - 9):                                             # the far pair, behind
        _foot(fx, d0 + 3, shade(feet, 0.7))
    lay = S3.Layer()
    L = lay.c
    n = int(body_bot - rim)
    for i in range(n + 1):
        t = i / float(n)                                                       # 0 at the bottom, 1 at the lip
        e = t ** 0.45
        ix, idp = 7 * (1 - e), 3.5 * (1 - e)
        y = body_bot - (body_bot - rim) * t
        plan = S3.rrect_plan(wx0 + ix, wx1 - ix, d0 + idp, d1 - idp, 10, 5)
        col = porc if t > 0.35 else shade(porc, 0.86 + 0.4 * t)
        _shade_poly(L, [S3.P(x, y, d) for (x, d) in plan], shade(col, 1.1), col, shade(col, 0.8))
    lay.commit(c, out)
    lip = S3.rrect_plan(wx0 - 1, wx1 + 1, d0 - 0.5, d1 + 0.5, 11, 5.5)
    c.poly([S3.P(x, rim, d) for (x, d) in lip], out)
    lip2 = S3.rrect_plan(wx0, wx1, d0, d1, 10, 5)
    c.poly([S3.P(x, rim, d) for (x, d) in lip2], porc_lt)                      # the rolled lip
    op = S3.rrect_plan(wx0 + 4, wx1 - 4, d0 + 2.5, d1 - 2.5, 8, 3.5)
    opening = [S3.P(x, rim, d) for (x, d) in op]
    c.poly(opening, shade(inside, 1.15))                                      # the far inner wall
    if water is not None:
        wat = S3.rrect_plan(wx0 + 5, wx1 - 5, d0 + 3, d1 - 3, 8, 3.5)
        rp = None if ripple is None else ((wx0 + ripple[1]) if ripple[0] == 'l' else (wx1 - ripple[1]), (d0 + d1) / 2.0)
        water3d(c, opening, wat, rim + 2, water, seed=seed, ripple=rp, tone_in=shade(inside, 1.0))
    else:
        bot = S3.rrect_plan(wx0 + 9, wx1 - 9, d0 + 5, d1 - 5, 8, 3)
        S3.masked(c, opening, lambda l: S3.plan_poly(l, bot, rim + 13, inside))
    fr0, fr1 = S3.P(wx0 + 6, rim, d1 - 0.5), S3.P(wx1 - 6, rim, d1 - 0.5)
    c.hline(fr0[0], fr1[0], fr0[1], shade(porc_lt, 1.1))                       # the lip's lit front edge
    c.hline(fr0[0], fr1[0], fr0[1] + 2, shade(porc, 0.8))                      # its shadow under the roll
    for fx in (wx0 + 9, wx1 - 9):                                              # the near pair, in front
        _foot(fx, d1 - 3, feet)
    return wx0, wx1, opening


def vanity3d(c, x0, x1, top, d1=16, wood=hexc('c9b48a'), wood_dk=hexc('9a8660'), basin=None, basin_out=None, opens=None):
    """A vanity unit standing out from the wall (owner round 18: the first read as a plain box):
    a tiled upstand along the wall behind it, a worktop slab overhanging the cupboard with the basin
    SET INTO it (we look down into the bowl), two panelled doors — one swung open on a mess of
    bleach and sponges — over a recessed plinth."""
    basin = basin or AVO
    basin_out = basin_out or AVO_OUT
    top_col = hexc('e0d6c0')
    wx0, wx1 = S3.wall_x(x0, d1), S3.wall_x(x1, d1)
    foot = pp((wx0 + wx1) / 2, 100, d1 - 3)                                          # (the plinth stands back under the cupboard: the shadow lies at ITS foot, not at the worktop's edge)
    c.shadow(foot[0], foot[1] + 1, (x1 - x0) // 2 + 1, 2, 110)
    pbox(c, wx0 - 1, top - 5, wx1 + 1, top, 0, 1.5, hexc('d8cfb8'), hexc('efe8d8'), hexc('b9b09a'), wood_dk)   # the upstand
    pbox(c, wx0 + 1, 96, wx1 - 1, 100, 0, d1 - 3, hexc('3a3228'), None, hexc('2a241c'))            # the plinth, set back
    f = pbox(c, wx0, top + 2, wx1, 96, 0, d1 - 1, wood, top_col, shade(wood, 0.72), wood_dk)        # the cupboard
    g = pbox(c, wx0 - 1, top, wx1 + 1, top + 2, 0, d1, top_col, shade(top_col, 1.06), shade(top_col, 0.8), wood_dk)   # the worktop
    fl, fr, fbr = f['fl'], f['fr'], f['fbr']
    c.hline(g['fl'][0] + 1, g['fr'][0] - 1, g['fl'][1] + 1, shade(top_col, 1.12))       # its lit front edge
    wcx = (wx0 + wx1) / 2
    ex, ey, erx, ery = S3.ell_geo(wcx, top, 3.0, d1 - 3.0, (wx1 - wx0) / 2 - 5)
    c.ellipse(ex, ey, erx, ery, basin_out)
    c.ellipse(ex, ey, erx - 1, ery - 0.6, basin)
    c.ellipse(ex, ey + 0.5, erx - 3, ery - 1.5, shade(basin, 0.8))                    # the bowl, from above
    c.ellipse(ex, ey + ery * 0.3, erx - 5, max(0.8, ery - 2.5), shade(basin, 0.65))
    t0 = _P3(wcx, top - 6, 1.5)
    c.rect(t0[0] - 1, t0[1], t0[0] + 1, t0[1] + 5, CHROME)
    s_ = _P3(wcx, top - 5, 5)
    c.line(t0[0], t0[1], s_[0], s_[1], CHROME_DK)
    mid = (fl[0] + fr[0]) // 2
    d_top, d_bot = fl[1] + 2, fbr[1] - 2
    c.box(fl[0] + 2, d_top, mid - 1, d_bot, wood, wood_dk)                            # the left door, panelled (the baked room's opens when it is searched)
    PX.front(fl[0] + 2, d_top, mid - 1, d_bot, kind='door_h', hinge='l', swing=0.30, cavity='basin')
    if opens:
        PX.opens(opens, fl[0] + 2, d_top, mid - 1, d_bot)
    c.box(fl[0] + 5, d_top + 3, mid - 4, d_bot - 3, wood, wood_dk)
    c.hline(fl[0] + 6, mid - 5, d_top + 4, shade(wood, 1.12))
    c.rect(mid - 4, d_top + 6, mid - 3, d_top + 10, CHROME_DK)                        # its handle
    props3d.under_basin(c, mid + 1, d_top, fr[0] - 2, d_bot, wood)                     # the other stands open on what a bathroom keeps there
    c.poly([(fr[0], d_top), (fr[0] + 6, d_top + 3), (fr[0] + 6, d_bot + 2), (fr[0], d_bot)], wood)   # the door, swung out
    c.poly([(fr[0] + 1, d_top + 3), (fr[0] + 4, d_top + 5), (fr[0] + 4, d_bot - 1), (fr[0] + 1, d_bot - 3)], shade(wood, 0.9))
    c.line(fr[0], d_top, fr[0] + 6, d_top + 3, wood_dk)
    c.line(fr[0] + 6, d_top + 3, fr[0] + 6, d_bot + 2, wood_dk)
    return f


def washstand3d(c, x0, x1, top, d1=14):
    """A gilt washstand: a marble slab on cabriole legs, standing out from the wall, a gold basin set
    into the marble (we look down into it), a drawer in the apron, a perfume bottle."""
    wx0, wx1 = S3.wall_x(x0, d1), S3.wall_x(x1, d1)
    foot = pp((wx0 + wx1) / 2, 100, d1 / 2)
    c.shadow(foot[0], foot[1] + 1, (x1 - x0) // 2 + 2, 2, 100)
    for (lx, ld, col) in ((wx0 + 2, 1.5, GOLD_DK), (wx1 - 2, 1.5, GOLD_DK)):          # the back legs
        a_, b_ = _P3(lx, top + 4, ld), _P3(lx, 100, ld)
        c.line(a_[0], a_[1], b_[0], b_[1], col)
    f = pbox(c, wx0, top + 4, wx1, top + 10, 0, d1 - 1, hexc('f0ebe0'), None, shade(hexc('f0ebe0'), 0.8), GOLD_DK)   # the apron
    c.box(f['fl'][0] + 4, f['fl'][1] + 1, f['fr'][0] - 4, f['fbr'][1] - 1, hexc('f0ebe0'), GOLD_DK)   # a drawer
    mx = (f['fl'][0] + f['fr'][0]) // 2
    c.hline(mx - 1, mx + 1, (f['fl'][1] + f['fbr'][1]) // 2, GOLD)
    for (lx, sgn) in ((wx0 + 2, 1), (wx1 - 2, -1)):                                  # the front legs, cabriole
        a_, m_, b_ = _P3(lx, top + 10, d1 - 1.5), _P3(lx + 2 * sgn, 94, d1 - 1.5), _P3(lx, 100, d1 - 1.5)
        c.line(a_[0], a_[1], m_[0], m_[1], GOLD)
        c.line(m_[0], m_[1], b_[0], b_[1], GOLD)
        c.line(a_[0] + 1, a_[1], m_[0] + 1, m_[1], GOLD_DK)
    g = pbox(c, wx0 - 1, top, wx1 + 1, top + 3, 0, d1, MARBLE, shade(MARBLE, 1.05), MARBLE_DK, hexc('9a9486'))   # the marble slab
    c.hline(g['fl'][0] + 1, g['fr'][0] - 1, g['fl'][1] + 1, VEIN)
    wcx = (wx0 + wx1) / 2
    ex, ey, erx, ery = S3.ell_geo(wcx, top, 2.5, d1 - 2.5, 9)
    c.ellipse(ex, ey, erx, ery, GOLD_OUT)
    c.ellipse(ex, ey, erx - 1, ery - 0.5, GOLD)
    c.ellipse(ex, ey + 0.5, erx - 3, max(0.8, ery - 1.5), GOLD_DK)                     # the gold bowl
    t0 = _P3(wcx, top - 7, 1.5)
    c.rect(t0[0] - 1, t0[1], t0[0] + 1, t0[1] + 6, GOLD)
    s_ = _P3(wcx, top - 6, 5)
    c.line(t0[0], t0[1], s_[0], s_[1], GOLD_LT)
    pb = _P3(wx0 + 4, top, 5)
    c.shadow(pb[0] + 1, pb[1], 3, 0.8, 80)                                             # perfume: a cut-glass flask, amber in it, a gold stopper
    glass_ = hexc('c4d8de')
    c.rect(pb[0] - 1, pb[1] - 5, pb[0] + 2, pb[1] - 1, glass_); c.rect(pb[0], pb[1] - 3, pb[0] + 1, pb[1] - 1, hexc('d8a050'))
    c.vline(pb[0] - 1, pb[1] - 5, pb[1] - 1, shade(glass_, 1.3)); c.vline(pb[0] + 2, pb[1] - 5, pb[1] - 1, shade(glass_, 0.66)); c.hline(pb[0] - 1, pb[0] + 2, pb[1] - 1, shade(glass_, 0.6))
    c.hline(pb[0], pb[0] + 1, pb[1] - 6, GOLD_DK); c.hline(pb[0], pb[0] + 1, pb[1] - 7, GOLD_LT)
    return g


def washing_machine3d(c, x0, top=66, d1=11, body=hexc('e6e4dc'), out=hexc('6d6c64'), door_open=True):
    """A front-loader standing out from the wall (owner round 18: the first one was "a big blocky
    cube" with a small door on it). Its FACE is the washing machine: a control panel across the top
    (soap drawer, a little display, the programme dial), a big porthole — chrome bezel, rubber seal,
    the steel drum with its holes — filling most of the front; rounded corners, a kick plate; the
    side is shaded as a turned surface, and the door hangs wide open on its hinge."""
    wx0 = S3.wall_x(x0, d1)
    wx1 = wx0 + 26
    foot = pp((wx0 + wx1) / 2, 100, d1)
    c.shadow(foot[0], foot[1] + 1, 16, 2, 110)
    f = pbox(c, wx0, top, wx1, 100, 0, d1, body, shade(body, 1.05), shade(body, 0.74), out)
    fl, fr, fbr, bl = f['fl'], f['fr'], f['fbr'], f['bl']
    bb = S3.P(wx0, 100, 0)
    for x in range(bl[0] + 1, fl[0]):                     # the side: darker toward the wall
        t = (x - bl[0]) / max(1.0, fl[0] - bl[0])
        yt = int(round(bl[1] + (fl[1] - bl[1]) * t)) + 1
        yb = int(round(bb[1] + (fbr[1] - bb[1]) * t)) - 1
        c.vline(x, yt, yb, shade(body, 0.64 + 0.12 * t))
    sq = S3.P(wx0, top + 7, 0)
    c.line(sq[0], sq[1], fl[0], fl[1] + 7, shade(body, 0.56))           # the panel seam round the side
    for (px_, py_) in ((fl[0], fl[1]), (fr[0], fl[1]), (fl[0], fbr[1]), (fr[0], fbr[1])):   # rounded corners
        c.put(px_, py_, shade(body, 0.8))
    wdt = fr[0] - fl[0]
    py0 = fl[1] + 1                                                      # the control panel
    c.rect(fl[0] + 1, py0, fr[0] - 1, py0 + 6, shade(body, 0.95))
    c.hline(fl[0] + 1, fr[0] - 1, py0 + 7, shade(body, 0.7))
    c.rect(fl[0] + 3, py0 + 2, fl[0] + 10, py0 + 5, shade(body, 0.86))                    # the soap drawer
    c.hline(fl[0] + 5, fl[0] + 8, py0 + 4, shade(body, 0.6))
    c.rect(fl[0] + 13, py0 + 2, fl[0] + 17, py0 + 4, hexc('2a3a34'))                       # the display
    c.put(fl[0] + 14, py0 + 3, hexc('7ac08a'))
    dx_ = fr[0] - 5
    c.ellipse(dx_, py0 + 3, 2.6, 2.6, shade(body, 0.62))                                   # the programme dial
    c.ellipse(dx_, py0 + 3, 1.8, 1.8, hexc('c9c7c0'))
    c.put(dx_, py0 + 2, hexc('3a3a3a'))
    cx_ = (fl[0] + fr[0]) // 2                                            # the porthole — most of the face
    cy_ = (py0 + 8 + fbr[1] - 4) // 2
    r = int(round(wdt * 0.40))
    c.ellipse(cx_, cy_, r + 1, r + 1, shade(body, 0.72))
    c.ellipse(cx_, cy_, r, r, hexc('b9bec2'))                                             # chrome bezel
    c.ellipse(cx_ - 0.5, cy_ - 0.5, r - 1, r - 1, hexc('d9dde0'))
    c.ellipse(cx_, cy_, r - 2, r - 2, hexc('2a2c2e'))                                     # rubber seal
    c.ellipse(cx_, cy_, r - 3.5, r - 3.5, hexc('5a6064'))                                 # the drum
    c.ellipse(cx_ + 0.5, cy_ + 0.5, r - 5, r - 5, hexc('3e4448'))
    for k in range(-r + 5, r - 4, 3):
        for j in range(-r + 5, r - 4, 3):
            if k * k + j * j < (r - 5) ** 2:
                c.put(cx_ + k, cy_ + j, hexc('2e3236'))
    c.rect(fl[0] + 3, fbr[1] - 4, fr[0] - 3, fbr[1] - 2, shade(body, 0.86))              # the kick plate
    c.hline(fl[0] + 3, fr[0] - 3, fbr[1] - 4, shade(body, 0.7))
    if door_open:                                                         # swung wide on its hinge
        hx = cx_ - r
        c.rect(hx - 1, cy_ - 3, hx, cy_ + 3, hexc('8a8e92'))
        ex, ey = hx - 5, cy_ + 2
        c.ellipse(ex, ey, 5, r + 1, hexc('8a8e92'))
        c.ellipse(ex, ey, 3.8, r - 0.5, hexc('d9dde0'))
        c.ellipse(ex + 0.5, ey, 2.4, r - 2.5, hexc('7a8e96'))
        c.line(ex - 1, ey - r + 4, ex - 1, ey - 2, hexc('b8cad0'))
        c.rect(ex - 5, ey - 1, ex - 4, ey + 2, hexc('6a6e72'))
    return cx_, cy_, fl, fr, fbr


# ============================================================================================
# A — classic
# ============================================================================================
A_PAINT = hexc('9fa89a')
A_PAINT_TOP = hexc('8d9688')
A_TILE = hexc('c9cdc0')
A_TILE_DK = hexc('b4b8ab')
A_GROUT = hexc('8d9185')
A_TRIM = hexc('5d7d78')
A_MOS_A = hexc('d3d4cb')
A_MOS_B = hexc('3f4a4d')
A_MOS_G = hexc('9ea196')


def a_wall(c):
    c.rect(0, 0, W - 1, 93, A_PAINT)
    c.rect(0, 6, W - 1, 8, A_PAINT_TOP)
    c.dither(0, 9, W - 1, 13, A_PAINT_TOP, 0.5)
    crown(c, hexc('6f776b'), hexc('858d80'))
    tiled_wall(c, 40, A_TILE, A_TILE_DK, A_GROUT, A_TRIM)
    # decay: black mould from the ceiling corners and along the grout, a cracked tile
    mould_bloom(c, 3, 7, 34, 14, seed=11)
    mould_bloom(c, W - 4, 7, 32, 18, seed=12)
    c.line(150, 48, 158, 60, A_GROUT)                                    # a cracked tile
    c.line(158, 60, 155, 66, A_GROUT)


def mosaic_floor(c, a, b, g):
    c.rect(0, 100, W - 1, H - 1, a)
    rows = [100, 104, 109, 115, 122, 130, 139, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for x in range(0, W, 8):
            col = b if ((x // 8) % 4 == (r % 2) * 2) else a
            c.rect(x, y0, x + 7, y1, col)
            c.vline(x, y0, y1, g)
        c.hline(0, W - 1, y0, g)
    c.hline(0, W - 1, 100, shade(a, 0.55))
    c.hline(0, W - 1, 101, shade(a, 0.75))


@persp
def a_floor(c):
    mosaic_floor(c, A_MOS_A, A_MOS_B, A_MOS_G)


def hung_towel(c, x0, x1, top, bot, col, back_drop=3):
    """A towel folded over a bar (tools/art/props3d.py `hung_cloth`: one drawing for every towel)."""
    props3d.hung_cloth(c, x0, x1, top, bot, col, back=back_drop)


def a_build(c):
    a_wall(c)
    a_floor(c)
    mirror_cabinet(c, 51, 24, 70, 54, hexc('d6d2c4'), PORC_OUT, open_door='left')   # over the tap
    _mirror_glass(c, 'cabinet', dx=27)
    sx_, _ = basin3d(c, 74, rim=74, things={})                                  # (240 px module: the washing end moved in from the edge)
    c.ellipse(sx_ - 3, 78, 2, 1, BLOOD)
    toilet3d(c, 100)
    toilet_roll(c, 119, 80)                                              # the roll on its holder by the cistern
    # a short roll-top bath standing out in the room on its claw feet; the hand shower on the wall
    # over it, its hose hanging down to the tap end
    x0 = 112
    tp = hand_shower(c, S3.wall_x(166, 13) + 32, 80)                       # the riser and its hose, on the wall behind the tap end (the bath is 64 long about x 166)
    wx0, wx1, opening = clawfoot3d(c, 166, 64, 80, PORC, PORC_LT, PORC_DK, PORC_OUT, IRON, hexc('4d5a52'),
                                   water=WATER_BLUE, ripple=('r', 12), seed=11)
    standing_tap(c, tp)                                                   # the standing tap at the right end
    # a towel slung over the left end, hanging down its side; a streak of blood down the bath
    bath_towel(c, wx0)
    c.line(168, 102, 170, 112, BLOOD)
    import furn_embed as FE
    FE.lay(c, 'laundry_basket', 'cream', 211, 106)                         # the wash, against the wall (the library's own basket)
    def _inside(c_):
        mould_bloom(c_, 253, 97, 14, 7, seed=13, up=True)                # black mould along the shower's tray
        c_.rect(242, 56, 247, 62, hexc('d7c2a0'))                        # soap on the ledge
        c_.rect(240, 62, 249, 63, CHROME_DK)
    shower3d(c, 238, 264, 16, shade(A_TILE, 0.95), A_GROUT, behind_glass=_inside)
    import furn as F
    F.flush_light(c, 130)                                               # a ceiling dome
    return c


def a_bare(c):
    a_wall(c)


A_ANCHORS = [('anchor_basin_rim', 58, 74, ''), ('anchor_wall_sink', 69, 79, ''),
             ('anchor_centre_toilet', 99, 92, ''), ('anchor_bath_left', 148, 88, ''),
             ('anchor_bath_right', 184, 88, ''), ('anchor_floor_laundrybag', 221, 88, ''),
             ('anchor_wall_shower', 255, 96, '')]


# ============================================================================================
# B — avocado (the 70s suite)
# ============================================================================================
AVO = hexc('8a9a4a')
AVO_LT = hexc('a3b25e')
AVO_DK = hexc('6c7a38')
AVO_OUT = hexc('3f4822')
B_TILE = hexc('b8906a')          # brown-beige tiles with a flower motif
B_TILE_DK = hexc('a07b58')
B_GROUT = hexc('7a5e45')
B_FLOWER = hexc('d9a24a')
B_TRIM = hexc('6a4a30')
B_PAINT = hexc('d8b98a')
# round 47h: the seventies lino was a loud orange (saturation 0.68 over the whole floor) beside the olive suite; now an earthy sand-and-umber that lets the avocado be the one bright thing
B_LINO_A = hexc('a9825a')
B_LINO_B = hexc('8f6a46')
B_LINO_C = hexc('c29a6a')


def b_wall(c):
    c.rect(0, 0, W - 1, 93, B_PAINT)
    c.dither(0, 6, W - 1, 12, shade(B_PAINT, 0.9), 0.5)
    crown(c, hexc('9a7a58'), hexc('b89870'))
    tiled_wall(c, 34, B_TILE, B_TILE_DK, B_GROUT, B_TRIM, size=10)
    for y in range(37, 94, 20):                                        # a flower tile every other row
        for x in range(4 + ((y // 20) % 2) * 20, W, 40):
            c.put(x + 1, y + 3, B_FLOWER)
            for (dx, dy) in ((0, 2), (2, 2), (1, 1), (1, 3)):
                c.put(x + dx + 1, y + dy + 1, B_FLOWER)
            c.put(x + 2, y + 4, hexc('7a3a20'))
    # decay: a tile fallen off, a brown damp patch in the paint
    c.rect(150, 57, 158, 65, hexc('8a7a68'))
    c.dither(150, 57, 158, 65, hexc('6e6252'), 0.5)
    import furn as F
    F.ceiling_damp(c, 188, 226, 12, hexc('7a5a3a'), seed=41)


@persp
def b_floor(c):
    # orange lino: a repeating 16px geometric of squares-in-squares (repeats every 32px)
    c.rect(0, 100, W - 1, H - 1, B_LINO_A)
    rows = [100, 105, 111, 118, 126, 135, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for x in range(0, W, 16):
            col = B_LINO_B if ((x // 16) + r) % 2 else B_LINO_A
            c.rect(x, y0, x + 15, y1, col)
            c.rect(x + 5, y0 + (y1 - y0) // 3, x + 10, y1 - (y1 - y0) // 3, B_LINO_C)
        c.hline(0, W - 1, y0, shade(B_LINO_A, 0.8))
    c.hline(0, W - 1, 100, shade(B_LINO_A, 0.5))
    c.hline(0, W - 1, 101, shade(B_LINO_A, 0.72))


def pleated_curtain(c, x0, x1, top, bot, col, period=6, rings=True, wave=1.5):
    """A curtain hanging from a rail in soft vertical FOLDS (owner round 16: the flat panels "need
    fixing"): each fold lit on its crest and shadowed in its trough, the top scalloped between the
    rings, the hem swinging a little, a darker hem band. A tight `period` = a bunched-up curtain."""
    import math as _m
    for x in range(x0, x1 + 1):
        ph = ((x - x0) % period) / float(period)
        f = 0.80 + 0.30 * (0.5 + 0.5 * _m.cos(2 * _m.pi * ph))
        t = top + (1 if 0.3 < ph < 0.7 else 0)
        b = bot + int(round(wave * _m.sin(2 * _m.pi * (x - x0) / (period * 2.3))))
        c.vline(x, t, b, shade(col, f))
        c.vline(x, b - 2, b, shade(col, f * 0.86))
        c.put(x, b, shade(col, f * 0.7))
    if rings:
        for x in range(x0, x1 + 1, period):
            c.put(x, top - 1, CHROME)
            c.put(x, top, CHROME_DK)


def rim_things(c, x, base, mug=hexc('d9cfb8'), bottle=hexc('7ab0c8')):
    """What lives on a basin's rim / a worktop (owner round 33: the cabinet / shelf over the basin was a node up at y 48, out of
    reach from the walking line — its things are down here now): a tumbler with two toothbrushes, a pump bottle. (x, base) is
    where they stand; returns the node's spot on them."""
    c.shadow(x + 1, base + 1, 4, 1, 90)
    c.box(x - 3, base - 4, x - 1, base, mug, shade(mug, 0.6))                         # the tumbler
    c.line(x - 3, base - 5, x - 4, base - 8, hexc('d84a4a')); c.put(x - 4, base - 9, hexc('f4f2ec'))   # two toothbrushes
    c.line(x - 1, base - 5, x, base - 8, hexc('4a8ad8')); c.put(x, base - 9, hexc('f4f2ec'))
    c.box(x + 1, base - 5, x + 3, base, bottle, shade(bottle, 0.6))                    # the pump bottle
    c.vline(x + 2, base - 7, base - 6, CHROME_DK); c.hline(x + 2, x + 3, base - 7, CHROME_DK)
    return (x - 2, base - 2)


def vanity_things(c, x1, top, d1=16, **kw):
    """The tumbler and the pump bottle at the RIGHT end of a vanity's worktop, whose front right corner is at screen x `x1` (vanity3d's own numbers): placed on the slab in ITS
    perspective - round 59: a fixed offset from the unit's middle hung them in the air beside it wherever it did not stand at the far left of its room."""
    q = _P3(S3.wall_x(x1, d1) - 4.5, top, 5.0)
    return rim_things(c, q[0], q[1], **kw)


def hand_shower(c, wx1, rim, d=13.0):
    """The standing tap at the right end of a roll-top bath (wall x `wx1`, its lip at wall height `rim`) and the hand shower on the wall behind it: the riser on the wall straight
    behind the tap, the hose hanging in one slack curve from the riser's foot to the tap itself (round 59: it stopped in the air short of it)."""
    tp = _P3(wx1 - 3, rim, d)
    rx = int(round(wx1 - 3)) + 1                                                      # on the wall (depth 0) a wall x IS the screen x
    a_ = props3d.handset_rail(c, rx, 46, 72)
    b_ = (tp[0] + 1, tp[1] - 6)
    props3d.hose(c, a_, b_, (max(a_[0], b_[0]) + 7, (a_[1] + b_[1]) / 2.0 + 8))
    return tp


def foam3d(c, opening, rim, heaps):
    """Bubble bath: heaps of foam AFLOAT on the water (which lies 2 under the lip), each a little pile of round bubbles in the tub's perspective, lit on top, cool and shaded where it
    meets the water. `heaps` = (wall x, depth, how wide). Clipped to the tub's opening, so the near lip stands in front of it; at the far side it may rise two rows over the lip.
    (Round 59: it was six white starbursts, three of them sitting on the bath's rim.)"""
    mid = sum(p_[1] for p_ in opening) / float(len(opening))
    clip = [(p_[0], p_[1] - 2 if p_[1] < mid else p_[1]) for p_ in opening]
    lit, body, cool, dark = hexc('ffffff'), hexc('ece9f0'), hexc('c3cfdc'), hexc('93a8bd')

    def _bubble(l, bx, by, r):
        for yy in range(int(round(by - r)), int(round(by + r)) + 1):
            for xx in range(int(round(bx - r)), int(round(bx + r)) + 1):
                u, v = (xx - bx) / (r + 0.3), (yy - by) / (r + 0.3)
                if u * u + v * v > 1.0:
                    continue
                k = u * 0.55 + v * 0.95
                l.put(xx, yy, lit if k < -0.45 else (body if k < 0.35 else (cool if k < 0.8 else dark)))

    def _draw(l):
        for (hx, hd, w) in sorted(heaps, key=lambda h_: h_[1]):
            q = pp(hx, rim + 2, hd)
            l.ellipse(q[0], q[1], w + 1.0, 1.0, dark)                                  # where it lies on the water
            n = max(2, int(round(w / 1.7)))
            for (row, r) in ((0, 1.9), (1, 1.6), (2, 1.2)):                             # three courses, each shorter than the one under it
                m = n - row
                for i in range(max(0, m)):
                    f = (i + 0.5) / float(m) * 2.0 - 1.0
                    _bubble(l, q[0] + f * (w - 1.0 - row * 1.4), q[1] - 1.4 - row * 1.7 + 0.6 * abs(f), r)
    S3.masked(c, clip, _draw)


def standing_tap(c, tp):
    """The tap itself, over the lip (drawn after the bath): a stem and a spout reaching in over the water."""
    c.rect(tp[0] - 1, tp[1] - 6, tp[0] + 1, tp[1] - 1, CHROME)
    c.vline(tp[0] + 1, tp[1] - 6, tp[1] - 1, CHROME_DK)
    c.line(tp[0], tp[1] - 6, tp[0] - 4, tp[1] - 3, CHROME)
    c.put(tp[0] - 4, tp[1] - 2, CHROME_DK)


def toilet_roll(c, x, y, paper=hexc('ece6d6'), sheet=0.3):
    """A roll on a wall holder with its sheet hanging — one drawing for the baked bathrooms and the planned toilet (tools/art/props3d.py `toilet_roll`; `sheet` 0..1 = how much is
    pulled off: the planned toilet's searched roll unrolls)."""
    props3d.toilet_roll(c, x, y, paper, sheet)


def standing_rolls(c, x, base, n=3, paper=hexc('d8d2c2')):
    """Spare rolls stacked on the floor against the wall (tools/art/props3d.py `roll_stack`)."""
    props3d.roll_stack(c, x, base, n, paper)


def mop_bucket(c, x0, base):
    """A round red mop bucket standing a little out from the wall, the mop down in it and its pole leant back against the wall (tools/art/props3d.py `mop_bucket`: the kitchen's is the same drawing)."""
    props3d.mop_bucket(c, x0 + 11, 109, 9.0, 15, hexc('c0453a'), (x0 + 21.5, 50))


def b_build(c):
    b_wall(c)
    b_floor(c)
    # a round mirror over the vanity's tap
    import wall_art3d
    wall_art3d.round_mirror(c, 79.5, 38.5, 9.5, 7.5, hexc('9a8660'), crack=True)
    vanity3d(c, 46, 90, 72, opens='anchor_bathroom_vanity')                                              # (240 px module: the window is on the right, so the washing end can stand in from the edge)
    vanity_things(c, 90, 72, mug=hexc('e8a0b0'))
    toilet3d(c, 126, porc=AVO, out=AVO_OUT, lid_up=True, seat=hexc('d9cfa8'))
    toilet_roll(c, 148, 78)                                              # a roll on its holder by the cistern
    # the panelled bath along the wall, its front 20 px out, a glass screen standing on its front edge
    # at the tap end; a shaggy mat on the floor in front of it
    x0, x1, rim = 160, 236, 78
    tx = int(round(S3.wall_x(x0, 20)))
    wx0, wx1, f = bath3d(c, x0, x1, rim, body=AVO, lit=AVO_LT, dk=AVO_DK, out=AVO_OUT, inside=hexc('5f6a34'), water=WATER_BLUE, ripple=('l', 11), seed=13)
    bath_plumbing(c, tx, rim, 26)
    bath_panel_broken(c, f, AVO, AVO_LT, AVO_DK)
    bath_screen(c, wx0, rim)
    props3d.mat_tufted(c, 162, 226, 123, 129, hexc('d9a24a'))             # the shaggy mat, flat on the floor
    stool_radio3d(c, 258, opens='anchor_bathroom_radio_stool')                                                # a radio on a stool by the bath
    import furn as F
    F.flush_light(c, 150)
    return c


def b_bare(c):
    b_wall(c)


B_ANCHORS = [('anchor_bathroom_vanity', 64, 90, ''), ('anchor_bathroom_worktop', 93, 74, ''),
             ('anchor_bathroom_avocado_toilet', 124, 92, ''),
             ('anchor_bathroom_bath_taps', 184, 76, ''), ('anchor_bathroom_bath_panel', 200, 106, ''),
             ('anchor_bathroom_radio_stool', 260, 83, '')]


# ============================================================================================
# C — gilded (something silly)
# ============================================================================================
GOLD = hexc('d4a83a')
GOLD_LT = hexc('f0cf6a')
GOLD_DK = hexc('9a7424')
GOLD_OUT = hexc('5a4214')
MARBLE = hexc('e4ded2')
MARBLE_DK = hexc('cdc6b8')
VEIN = hexc('cfc7b8')
C_BLACK = hexc('26262a')
C_WHITE = hexc('dedad0')


def c_wall(c):
    c.rect(0, 0, W - 1, 93, MARBLE)
    rng = Canvas(seed=77).rng
    for i in range(9):                                                   # veins: long faint diagonals, each with a finer one leaving it (round 59: short squiggles read as worms)
        x, y = 8 + i * 36 + rng.randrange(-8, 9), rng.randrange(8, 24)
        tw = None
        for k in range(rng.randrange(30, 62)):
            if 6 <= x < W - 6 and 7 <= y < 92:
                c.put(x, y, VEIN); c.put(x + 1, y, shade(MARBLE, 0.965))
            if k == 14:
                tw = (x, y)
            x += rng.choice((0, 1, 0, -1, 1)) if (k // 9) % 2 else rng.choice((1, 1, 0))
            y += 1
        if tw:
            x, y = tw
            for k in range(rng.randrange(10, 22)):
                if 6 <= x < W - 6 and 7 <= y < 92 and k % 5 != 4:
                    c.put(x, y, shade(MARBLE, 0.945))
                x -= rng.choice((1, 1, 0)); y += rng.choice((1, 0, 1))
    for x in range(0, W, 40):                                            # marble slab joints
        c.vline(x + 20, 6, 93, MARBLE_DK)
    crown(c, GOLD_DK, GOLD)
    c.rect(0, 58, W - 1, 60, GOLD)                                       # a gold dado band
    c.hline(0, W - 1, 58, GOLD_LT)
    c.hline(0, W - 1, 61, GOLD_OUT)
    c.rect(0, 94, W - 1, 99, C_BLACK)
    c.hline(0, W - 1, 94, GOLD_DK)
    c.hline(0, W - 1, 99, SEAM)
    # decay: a streak of something down the marble; the gold band scratched
    c.line(212, 20, 214, 56, hexc('8a7a5a', 90))
    c.hline(120, 131, 59, GOLD_DK)


@persp
def c_floor(c):
    c.rect(0, 100, W - 1, H - 1, C_WHITE)
    rows = [100, 106, 114, 124, 136, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        for x in range(0, W, 16):
            if ((x // 16) + r) % 2:
                c.rect(x, y0, x + 15, y1, C_BLACK)
    c.hline(0, W - 1, 100, shade(C_WHITE, 0.5))
    c.hline(0, W - 1, 101, shade(C_WHITE, 0.72))


def _mirror_glass(c, kind, dx=0, dy=0):
    """Turn the flat mirror a baked bathroom just drew into glass with a moulding — the SAME passes the furniture library's `mirror_bath` piece applies after drawing these very fixtures
    (wall_art3d.glass_shade / bevel_frame; the round ones are wall_art3d.round_mirror), at the origin the piece uses for each kind: one drawing per thing."""
    import wall_art3d
    ox, oy = {'cabinet': (17, 24), 'gilt': (20, 15), 'tile': (20, 30)}[kind]
    ox, oy = ox + dx, oy + dy                                                   # (240 px module: where this room hangs its mirror)
    wall_art3d.glass_shade(c, ox, oy, 36, 36)
    if kind == 'tile':
        wall_art3d.bevel_frame(c, ox + 5, oy, ox + 29, oy + 22, hexc('7a8480'), 2)


def gilt_mirror(c, x0, y0, x1, y1):
    c.box(x0, y0, x1, y1, GOLD, GOLD_OUT)
    c.box(x0 + 2, y0 + 2, x1 - 2, y1 - 2, GOLD_DK)
    c.rect(x0 + 3, y0 + 3, x1 - 3, y1 - 3, MIRROR)
    c.line(x0 + 5, y1 - 5, x1 - 8, y0 + 5, MIRROR_HI)
    for (px, py) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):           # ornate corners
        c.rect(px - 1, py - 1, px + 1, py + 1, GOLD_LT)
    mx = (x0 + x1) // 2                                                  # a carved crest: a shell between two scrolls
    for (dy, a, b) in ((0, -7, 7), (-1, -6, 6), (-2, -4, 4), (-3, -3, 3), (-4, -2, 2), (-5, -1, 1)):
        c.hline(mx + a, mx + b, y0 + dy, GOLD if dy else GOLD_DK)
        c.put(mx + a, y0 + dy, GOLD_LT); c.put(mx + b, y0 + dy, GOLD_OUT)
    c.hline(mx - 1, mx + 1, y0 - 5, GOLD_LT)
    for dx in (-2, 0, 2):                                                # its flutes
        c.vline(mx + dx, y0 - 3 + abs(dx) // 2, y0 - 1, GOLD_DK)
    for (sx, d) in ((mx - 7, 1), (mx + 7, -1)):                          # the scrolls
        c.put(sx, y0 - 1, GOLD_LT); c.put(sx + d, y0 - 2, GOLD); c.put(sx - d, y0, GOLD_DK)


def champagne(c, x0, base, turned=0.0):
    """Champagne on ice, on its stand (tools/art/props3d.py `ice_bucket`)."""
    props3d.ice_bucket(c, x0 + 7.0, base, turned)


def gold_foam(c, wx0, wx1, opening):
    """What floats in the gold bath, baked room and planned piece alike: the bubble bath and the rubber duck in it."""
    foam3d(c, opening, 82, ((wx0 + 12, 9, 6), (wx0 + 23, 12, 7), (wx0 + 33, 8, 5), (wx0 + 14, 16, 5), (wx1 - 9, 10, 4)))
    dk_ = S3.P(wx1 - 13, 81, 15)
    rubber_duck(c, dk_[0] - 6, dk_[1] - 8)
    foam3d(c, opening, 82, ((wx1 - 17, 18, 3),))


def c_build(c):
    c_wall(c)
    c_floor(c)
    gilt_mirror(c, 58, 20, 82, 50)                                        # over the washstand's tap
    _mirror_glass(c, 'gilt', dx=34)
    washstand3d(c, 47, 79, 72)                                          # (240 px module: the window is on the right, the washstand stands in from the edge)
    # a gilt trinket dish at the slab's right end, a string of pearls spilling over its lip (owner round 33: the node used to sit
    # up on the mirror, too high to reach from the walking line — it's here now, at hand height)
    tq = _P3(S3.wall_x(79, 14), 72, 6)
    c.ellipse(tq[0], tq[1] - 1, 4, 1.5, GOLD_OUT)
    c.ellipse(tq[0], tq[1] - 1, 3, 1, GOLD)
    c.put(tq[0] - 1, tq[1] - 2, GOLD_LT)
    for (px_, py_) in ((-2, -2), (0, -2), (2, -1), (3, 0), (4, 1), (5, 2), (5, 3)):
        c.put(tq[0] + px_, tq[1] + py_, hexc('f4efe4'))
    toilet3d(c, 108, porc=GOLD, out=GOLD_OUT, seat=hexc('7a1f2a'), lever=GOLD_LT, crest=hexc('7a1f2a'))   # a red velvet seat
    import furn_embed as FE
    FE.lay(c, 'chandelier', 'gold', 146, 5, floor=False)
    # a leopard rug flat on the floor under the tub, then the GOLD roll-top out in the room
    rug = S3.rrect_plan(126, 200, 1, 27, 6, 4)
    with flat_piece(c):
        from PIL import Image as _Im, ImageDraw as _ID
        m_ = _Im.new('L', (W, H), 0)
        _ID.Draw(m_).polygon([tuple(S3.P(x, 100, d)) for (x, d) in rug], fill=255)
        mp_ = m_.load()
        props3d.leopard(c, {(x, y) for y in range(H) for x in range(W) if mp_[x, y]})
    wx0, wx1, opening = clawfoot3d(c, 166, 62, 82, GOLD, GOLD_LT, GOLD_DK, GOLD_OUT, GOLD_DK, hexc('6a5418'),
                                   water=mix(WATER_BLUE, hexc('d8e8f4'), 0.35), ripple=('r', 14), seed=12)
    gold_foam(c, wx0, wx1, opening)                                       # bubbles heaped on the water, a rubber duck afloat in them
    PX.swap(c, 'anchor_bathroom_champagne', lambda l, t: champagne(l, 211, 118, t))                                                # on its stand by the tub
    # a gold towel stand, a tall plant in a gold pot (right of the R window box: design x 249 on)
    FE.lay(c, 'towel_rail', 'gold', 229, 72, floor=False, override=dict(variants={'gold': {'k': 'gold', 'bare': True}}))
    import wall_art3d
    PX.part(c, 'anchor_bathroom_towel_stand', lambda l: wall_art3d.towel_on_stand(l, 229, 72))      # the towel on it swings when it is searched
    FE.lay(c, 'plant_floor', 'gilt', 250, 106, override=dict(variants={'gilt': {'kind': 'rubber', 'pot': 'gold'}}))
    return c


def c_bare(c):
    c_wall(c)


C_ANCHORS = [('anchor_bathroom_trinket_dish', 87, 75, ''), ('anchor_bathroom_washstand', 62, 80, ''),
             ('anchor_bathroom_gold_throne', 108, 92, ''), ('anchor_bathroom_gold_tub', 148, 92, ''),
             ('anchor_bathroom_bubbles', 182, 88, ''), ('anchor_bathroom_champagne', 222, 96, ''),
             ('anchor_bathroom_towel_stand', 236, 80, '')]


# ============================================================================================
# D — wet room (squalid)
# ============================================================================================
D_TILE = hexc('b9c2c0')
D_TILE_DK = hexc('a3aca9')
D_GROUT = hexc('6f7876')
D_TRIM = hexc('7a8480')
D_PAINT = hexc('8e948a')


# A RUBBER DUCK (owner round 48i: the ducks on the curtain and in the gold bath were yellow rectangles with an orange dot - "unreadable"). 12 x 10, facing right (flip= faces left):
# a round head with an eye and an orange beak, a body with a wing, an upturned tail, a dark outline. `printed` = the pattern on a shower curtain (cream with an olive outline so it
# reads on the pale-yellow plastic), otherwise the real thing in the gold bath (yellow).
DUCK = (
    ".....OOOO...",
    "....OYLLYO..",
    "....OYYEYOBB",
    "O...OYYYYOBO",
    "OO..OYYYYOO.",
    "OYOOYYYYYYO.",
    ".OYYYWWYYYSO",
    "..OYYWWYYYSO",
    "...OYYYYYSO.",
    "....OOOOOO..",
)
_DUCK_REAL = dict(O=hexc('6a4a10'), Y=hexc('f4cc26'), L=hexc('fff0a0'), S=hexc('c9981c'), W=hexc('e8b420'), B=hexc('e8782a'), E=hexc('2a2418'))
_DUCK_PRINT = dict(O=hexc('7a5214'), Y=hexc('f6cf2a'), L=hexc('ffee90'), S=hexc('cc9a1e'), W=hexc('e8b420'), B=hexc('ea7a28'), E=hexc('2a2418'))


def rubber_duck(c, x, y, printed=False, flip=False, fold=None):
    """Draw the duck with its top-left corner at (x, y). `fold` = (x0, period) of the pleated curtain it is printed on: a PRINT lies on the cloth, so it takes the cloth's folds -
    each column is lit / shaded like the fold it falls on (the same factor `pleated_curtain` uses) and a column in a fold's trough sits one row lower, so the ducks crinkle with the
    plastic instead of lying flat on top of it (owner round 48i: "they appear flat on what is looking like a crinkled curtain")."""
    import math as _m
    pal = _DUCK_PRINT if printed else _DUCK_REAL
    for r, row in enumerate(DUCK):
        for k, ch in enumerate(row):
            if ch not in pal:
                continue
            xx = x + (len(row) - 1 - k if flip else k)
            col = pal[ch]
            yy = y + r
            if fold is not None:
                ph = ((xx - fold[0]) % fold[1]) / float(fold[1])
                f = 0.80 + 0.30 * (0.5 + 0.5 * _m.cos(2 * _m.pi * ph))
                col = shade(col, f / 0.95)
                if 0.3 < ph < 0.7:
                    yy += 1
            c.put(xx, yy, col)


def _value_noise(rng, cell, w, h):
    """Smooth 0..1 noise over a w x h grid: random lattice points `cell` px apart, bilinearly blended (so a patch has a size, not a speckle)."""
    gw, gh = w // cell + 2, h // cell + 2
    lat = [[rng.random() for _ in range(gw)] for _ in range(gh)]
    out = [[0.0] * w for _ in range(h)]
    for y in range(h):
        gy, fy = divmod(y, cell)
        fy /= float(cell)
        for x in range(w):
            gx, fx = divmod(x, cell)
            fx /= float(cell)
            a = lat[gy][gx] * (1 - fx) + lat[gy][gx + 1] * fx
            b = lat[gy + 1][gx] * (1 - fx) + lat[gy + 1][gx + 1] * fx
            out[y][x] = a * (1 - fy) + b * fy
    return out


def grime_patch(c, x0, y0, x1, y1, col, seed=1, cover=0.5):
    """Dirt as a STAIN (owner round 48i: random-pixel dither read as noise beside the toilet and bath): smooth noise inside the box decides where it has settled and how heavily
    (a faint film, then a darker patch), drawn in the box's own corners and never as a lone pixel. `col` = (r, g, b) or an hexc colour; `cover` = roughly how much of the box."""
    rng = random.Random(seed)
    w, h = x1 - x0 + 1, y1 - y0 + 1
    if w < 2 or h < 2:
        return
    n1 = _value_noise(rng, 4, w, h)
    n2 = _value_noise(rng, 9, w, h)
    cut = 1.0 - cover
    cells = {}
    for yy in range(h):
        for xx in range(w):
            d = n1[yy][xx] * 0.45 + n2[yy][xx] * 0.55
            if d > cut:
                cells[(xx, yy)] = d
    base = tuple(col[:3])
    for (xx, yy), d in cells.items():
        nb = sum(1 for (ax, ay) in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (xx + ax, yy + ay) in cells)
        if nb < 2:
            continue
        a = int(24 + 70 * min(1.0, (d - cut) / max(0.05, 1.0 - cut)))
        c.put(x0 + xx, y0 + yy, base + (a,))


MOULD_REACH = 0.58                          # a bloom covers this much of the radii the callers name (they were written for sparse pixel dust; patches read far heavier)
MOULD_INK = (54, 56, 50)                    # a dull grey-black, not green: the owner read the old colour as "green looking slime"


def mould_bloom(c, sx, sy, rx, ry, seed=1, up=False):
    """Black mould spreading from a source point, drawn as PATCHES (owner round 48i: the old one scattered single pixels and read as dust / noise next to the toilet; then "the grime and
    green looking slime on the walls appears to be rather extreme"): a smooth two-scale noise decides where it has taken hold, how far it has crept from the source decides how thick it
    is - a dark mottled core, a damp halo round it, a faint stain at the edge - and a pass removes any pixel that has no neighbour, so it is never a speckle. Densest at the source,
    ragged at its edge, never a rectangle; small (MOULD_REACH) and dull (MOULD_INK) - it is a stain in a corner, not a flood."""
    import math as _m
    rx, ry = rx * MOULD_REACH, ry * MOULD_REACH
    rng = random.Random(seed)
    w, h = int(rx * 2) + 5, int(ry) + 5
    n1 = _value_noise(rng, 5, w, h)
    n2 = _value_noise(rng, 11, w, h)
    cells = {}
    for yy in range(h):
        for xx in range(w):
            dx = (xx - w / 2.0) / float(max(rx, 1.0))
            dy = yy / float(max(ry, 1.0))
            r = _m.sqrt(dx * dx + dy * dy)
            if r >= 1.15:
                continue
            d = (1.0 - r) * 1.7 + (n1[yy][xx] - 0.5) * 0.85 + (n2[yy][xx] - 0.5) * 1.1
            if d > 0.70:
                cells[(xx, yy)] = (3, d)               # the core: the mould itself
            elif d > 0.48:
                cells[(xx, yy)] = (2, d)               # the damp halo
            elif d > 0.34:
                cells[(xx, yy)] = (1, d)               # the stain at the edge
    keep = {}
    for (xx, yy), v in cells.items():
        nb = sum(1 for (ax, ay) in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (xx + ax, yy + ay) in cells)
        if nb >= 2:
            keep[(xx, yy)] = v
    for (xx, yy), (lvl, d) in keep.items():
        x = int(sx - w / 2.0 + xx)
        y = int(sy + (-yy if up else yy))
        t = n1[yy][xx]
        if lvl == 3:                                    # the core is mottled: darker where it has been there longest
            k = 0.78 + 0.4 * t
            col = tuple(min(255, int(ch * k)) for ch in MOULD_INK) + (215,)
        elif lvl == 2:
            col = MOULD_INK + (int(70 + 60 * t),)
        else:
            col = MOULD_INK + (int(26 + 30 * t),)
        c.put(x, y, col)


def d_wall(c):
    c.rect(0, 0, W - 1, 93, D_PAINT)
    crown(c, hexc('5e645c'), hexc('747a70'))
    tiled_wall(c, 30, D_TILE, D_TILE_DK, D_GROUT, D_TRIM, size=12)
    # heavy black mould: blooms up from the skirting and down from the ceiling
    # (owner round 17: the square blocks of dither read as noise) mould that GROWS: soft blooms
    # spreading out of the corners and down from the ceiling, densest at their source
    mould_bloom(c, 4, 8, 58, 22, seed=1)
    mould_bloom(c, 2, 92, 40, 24, seed=2, up=True)
    mould_bloom(c, 188, 7, 40, 10, seed=3)
    mould_bloom(c, W - 3, 92, 46, 34, seed=4, up=True)


def bath_towel(c, wx0):
    """A green towel slung over the left end of a roll-top bath."""
    e0 = _P3(wx0 + 2, 80, 13)
    props3d.towel_slung(c, e0[0] - 1, e0[0] + 9, e0[1] - 2, e0[1] + 13, TOWELS[3])


def bath_plumbing(c, tx, rim, top):
    """The bath's mixer on the wall over its tap end and the shower's riser standing on it (`tx` the tub's left end on the wall): the painted rooms and the planned bath alike."""
    props3d.shower_set(c, tx + 9, top, rim - 9, reach=7, to=1, valve=False)
    props3d.bath_taps(c, tx + 3, rim - 12)


def bath_screen(c, wx0, rim, d=19):
    """The glass screen on a bath's front edge at the tap end: a chrome frame lit on its left, the glass a little greener at the edge, two long reflections, its foot on the rim."""
    s0, s1 = _P3(wx0 + 2, 34, d), _P3(wx0 + 26, rim, d)
    for y in range(s0[1], s1[1]):
        for x in range(s0[0], s1[0] + 1):
            c.put(x, y, GLASS)
    for (x, k) in ((s0[0], 1.3), (s0[0] + 1, 0.7), (s1[0] - 1, 1.25), (s1[0], 0.62)):
        c.vline(x, s0[1], s1[1] - 1, shade(CHROME, k))
    c.hline(s0[0], s1[0], s0[1], shade(CHROME, 1.3)); c.hline(s0[0] + 1, s1[0] - 1, s0[1] + 1, shade(CHROME, 0.62)); c.hline(s0[0], s1[0], s1[1] - 1, shade(CHROME, 0.6))
    for (dx, n) in ((4, 26), (9, 15)):
        for i in range(n):
            c.put(s0[0] + dx + i // 3, s1[1] - 8 - i, hexc('e4ecec', 215 if dx == 4 else 120))


def bath_panel_broken(c, f, body, lit, dk):
    """A moulded bath panel, kicked in at one corner: the panel's own thickness round the hole, the tub's belly, a foot and a pipe in the dark behind."""
    fl, fr, fbr = f['fl'], f['fr'], f['fbr']
    c.box(fl[0] + 4, fl[1] + 4, fr[0] - 4, fbr[1] - 4, body, dk)
    c.hline(fl[0] + 5, fr[0] - 5, fl[1] + 5, shade(body, 1.14)); c.hline(fl[0] + 5, fr[0] - 5, fbr[1] - 5, shade(body, 0.86))
    bx, by = fl[0], fbr[1]
    edge = {}
    for i in range(10, 31):
        up = 12 - abs(i - 19) * (0.9 if i < 19 else 0.75)
        edge[i] = max(2, int(round(up)) + (1 if i % 5 == 2 else -1 if i % 7 == 3 else 0))
    for i, h in edge.items():
        for k in range(h):
            y = by - 1 - k
            v = 0.7 + 0.5 * k / 12.0
            c.put(bx + i, y, shade(hexc('241f1a'), v if k < h - 3 else v * 0.8))
        c.put(bx + i, by - 1 - h, shade(lit, 1.1)); c.put(bx + i, by - h, shade(body, 0.5))                      # the panel's torn edge, its thickness
    for i in range(13, 27):                                                                                   # the tub's belly in there
        for k in range(6, edge[i] - 1):
            c.put(bx + i, by - 1 - k, shade(mix(body, hexc('241f1a'), 0.62), 1.1 if k > 7 else 0.8))
    c.rect(bx + 17, by - 6, bx + 18, by - 1, hexc('5c554c')); c.hline(bx + 16, bx + 19, by - 1, hexc('6e665c'))    # its foot
    c.hline(bx + 12, bx + 27, by - 4, hexc('9a6238')); c.hline(bx + 12, bx + 27, by - 3, hexc('5e3a22'))          # a copper pipe
    for (x0_, y0_, n) in ((bx + 27, by - 12, 5), (bx + 11, by - 9, 4)):                                         # cracks running up from it
        for i in range(n):
            c.put(x0_ + (i // 2) * (1 if x0_ > bx + 19 else -1), y0_ - i, dk)


def curtain_ducks(c, xa, xb, top, hem, spots):
    """What is on the squalid bathroom's curtain: printed ducks (dx, dy, flipped), grime low down, a hand dragged down its edge."""
    for (dx, dy, fl_) in spots:
        rubber_duck(c, xa + dx, top + dy, printed=True, flip=fl_, fold=(xa, 7))
    grime_patch(c, xa, hem - 20, xb, hem - 8, hexc('7a7a4a'), seed=32, cover=0.28)
    props3d.hand_print(c, xa + 1, top + 38, BLOOD, drag=16, seed=9)


def curtain_fish(c, xa, top):
    """The pink bathroom's curtain, drawn right back: little pink fish on it."""
    for (dx, dy, fl_) in ((1, 12, False), (6, 27, True), (1, 43, False)):
        props3d.fish_print(c, xa + dx, top + dy, PINK_DK, flip=fl_)


@persp
def d_floor(c):
    # grey sheet vinyl, lifting in a seam line, a drain grate every 64px (periodic by 32)
    base = hexc('8a8f8a')
    c.rect(0, 100, W - 1, H - 1, base)
    for y in range(102, H):
        for x in range(W):
            k = (x * 5 + y * 11) % 32
            if k in (4, 21):
                c.put(x, y, shade(base, 0.9))
            elif k == 13:
                c.put(x, y, shade(base, 1.08))
    for x in range(0, W, 32):
        c.vline(x + 20, 102, H - 1, shade(base, 0.82))
    c.hline(0, W - 1, 100, shade(base, 0.5))
    c.hline(0, W - 1, 101, shade(base, 0.7))


def machine_laundry3d(c, cx, cy, floor_y, r):
    """The wash dragged half out of the machine (owner round 20: the first shirt "floated over empty
    space" in the drum): the wet load SLUMPED in the bottom of the drum — filling it up to a lumpy
    line, following the drum's curve, shaded darker where it presses against the steel — a sleeve
    hauled out over the rubber seal and down the front, the rest in a damp heap on the floor with a
    sock."""
    shirt, shirt_dk, shirt_lt = hexc('5e7a9a'), hexc('445a74'), hexc('7e98b6')
    red, red_dk = hexc('a0463c'), hexc('783228')
    rd = r - 3.5                                                          # the drum's inside
    def surf(x):                                                          # the load's lumpy top line
        return cy - 1 + round(1.4 * math.sin((x - cx) * 0.85 + 0.6) + 0.6 * math.sin((x - cx) * 2.1))
    for y in range(int(cy - rd), int(cy + rd) + 1):
        for x in range(int(cx - rd), int(cx + rd) + 1):
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if d2 > rd * rd or y < surf(x):
                continue
            edge = math.sqrt(d2) / rd                                     # 1 at the drum wall
            col = shirt_dk if edge > 0.82 else shirt
            if y == surf(x):
                col = shirt_lt                                            # the lit top of the load
            if (x - cx - 3) ** 2 + 2 * (y - cy - 2) ** 2 <= 4 and y > surf(x):
                col = red if y < cy + 3 else red_dk                       # a red sock in the load
            c.put(x, y, col)
    for x in range(int(cx - rd) + 1, int(cx + rd)):                      # its shadow on the drum above
        y = surf(x) - 1
        if (x - cx) ** 2 + (y - cy) ** 2 <= rd * rd:
            c.put(x, y, hexc('2a2e32'))
    c.line(cx - 4, cy + 2, cx - 1, cy + 3, shirt_dk)                      # creases
    c.line(cx + 2, cy + 4, cx + 5, cy + 3, shirt_dk)
    by = int(cy + rd)                                                     # a sleeve hauled out over the seal
    for k in range(4):
        c.line(cx - 3 + k, by - 2, cx - 4 + k, by + 9, shirt if k not in (0, 3) else (shirt_lt if k == 0 else shirt_dk))
    c.hline(cx - 3, cx, by + 1, shirt_dk)                                 # where it folds over the lip
    c.rect(cx - 4, by + 9, cx - 1, by + 10, shirt_dk)                     # its cuff
    fy = floor_y + 3
    import furn_props2                                                    # the rest of the wash on the floor: the library's heap of clothes (one drawing)
    furn_props2.clothes_pile(c, int(cx) - 23, fy + 3, {'a': 1, 'b': 0, 'c': 2})


def wicker_hamper3d(c, cx, d_c=7, top=78):
    """A wicker laundry hamper against the wall: a round woven body (lit left, shaded right, the
    weave in rows), its lid on top, a towel caught under it."""
    wk, wk_dk = hexc('c9b48a'), hexc('9a8660')
    wcx = S3.wall_x(cx, d_c)
    foot = pp(wcx, 100, d_c)
    c.shadow(foot[0], foot[1] + 1, 10, 2, 110)
    lay = S3.Layer()
    sl = S3.lerp_slices(100, top, (7.0, d_c, 5.0), (8.0, d_c, 5.6))
    S3.lathe(lay.c, wcx, sl, wk, shade(wk, 1.1), wk_dk)
    lay.commit(c, hexc('6a5638'))
    for i, y in enumerate(range(top + 2, 100, 3)):                                   # the weave
        ex, ey, erx, ery = S3.ell_geo(wcx, y, d_c - 5.4, d_c + 5.4, 7.6)
        c.hline(int(ex - erx + 1), int(ex + erx - 1), int(round(ey + ery)), shade(wk, 0.8))
    for k in range(-3, 4):
        ex, ey, erx, ery = S3.ell_geo(wcx, top, d_c - 5.6, d_c + 5.6, 8.0)
        x = int(round(ex + k * erx / 3.6))
        c.vline(x, int(round(ey + ery)) + 1, int(round(pp(wcx, 100, d_c + 5)[1])) - 1, shade(wk, 0.88))
    ex, ey, erx, ery = S3.ell_geo(wcx, top - 1, d_c - 6.2, d_c + 6.2, 8.8)
    c.ellipse(ex, ey + 1, erx, ery, hexc('6a5638'))                                   # the lid
    c.ellipse(ex, ey, erx, ery, shade(wk, 1.08))
    c.ellipse(ex, ey - 0.5, erx * 0.3, max(0.8, ery * 0.3), wk_dk)                    # its knob
    c.poly([(int(ex + erx * 0.2), int(ey + ery)), (int(ex + erx * 0.7), int(ey + ery) - 1), (int(ex + erx * 0.8), int(ey + ery) + 6), (int(ex + erx * 0.35), int(ey + ery) + 5)], TOWELS[1])   # a towel caught under it


def stool_radio3d(c, cx, d_c=6, opens=None):
    """A wooden stool against the wall with a transistor radio on it, its aerial up (`opens` = the anchor at which its dial goes dark)."""
    wood, wood_dk, wood_lt = hexc('9a7a52'), hexc('6a5436'), hexc('c09a6a')
    wcx = S3.wall_x(cx, d_c)
    foot = pp(wcx, 100, d_c)
    c.shadow(foot[0], foot[1] + 1, 10, 2, 110)
    for (lx, ld, col) in ((-6, d_c - 4, wood_dk), (6, d_c - 4, wood_dk), (-6.5, d_c + 4, wood), (6.5, d_c + 4, wood)):
        a_, b_ = _P3(wcx + lx * 0.85, 83, ld), _P3(wcx + lx, 100, ld)
        c.line(a_[0], a_[1], b_[0], b_[1], col)
        c.line(a_[0] + 1, a_[1], b_[0] + 1, b_[1], shade(col, 0.8))
    a_, b_ = _P3(wcx - 6, 93, d_c + 3), _P3(wcx + 6, 93, d_c + 3)                 # a stretcher
    c.line(a_[0], a_[1], b_[0], b_[1], wood_dk)
    pbox(c, wcx - 8, 81, wcx + 8, 83, d_c - 6, d_c + 6, wood, wood_lt, wood_dk, hexc('3a2a1a'))   # the seat
    f = pbox(c, wcx - 6, 72, wcx + 6, 81, d_c - 3, d_c + 2, hexc('3e3a36'), hexc('5a5650'), hexc('2a2622'), hexc('1a1614'))
    fl, fr, fbr = f['fl'], f['fr'], f['fbr']
    for y in range(fl[1] + 2, fbr[1] - 1, 2):                                         # the speaker grille
        c.hline(fl[0] + 2, fl[0] + 7, y, hexc('6a6660'))
    c.rect(fl[0] + 9, fl[1] + 2, fr[0] - 2, fl[1] + 4, hexc('d9c9a0'))                 # the tuning dial
    c.vline((fl[0] + 9 + fr[0] - 2) // 2, fl[1] + 2, fl[1] + 4, hexc('c0453a'))          # its needle
    PX.front(fl[0] + 9, fl[1] + 2, fr[0] - 2, fl[1] + 4, kind='screen_off', glass=(24, 20, 16))
    if opens:
        PX.opens(opens, fl[0] + 9, fl[1] + 2, fr[0] - 2, fl[1] + 4)
    c.ellipse(fr[0] - 3, fbr[1] - 3, 1.5, 1.5, CHROME)                               # the knob
    h0 = _P3(wcx - 4, 72, d_c - 0.5)
    h1 = _P3(wcx + 4, 72, d_c - 0.5)
    c.line(h0[0], h0[1], h0[0] + 1, h0[1] - 3, CHROME_DK)                             # the carry handle
    c.line(h0[0] + 1, h0[1] - 3, h1[0] - 1, h1[1] - 3, CHROME_DK)
    c.line(h1[0] - 1, h1[1] - 3, h1[0], h1[1], CHROME_DK)
    ae = _P3(wcx + 5, 72, d_c - 2)
    c.line(ae[0], ae[1], ae[0] + 7, ae[1] - 18, CHROME)                               # the aerial


def laundry_basket3d(c, cx, d_c=8, body=hexc('6a8aa8'), load=True):
    """A plastic laundry basket on the floor by the machine: an oval tub with slots, seen from a
    little above, washing heaped in it."""
    wcx = S3.wall_x(cx, d_c)
    foot = pp(wcx, 100, d_c)
    c.shadow(foot[0], foot[1] + 1, 12, 2, 110)
    lay = S3.Layer()
    sl = S3.lerp_slices(100, 86, (9.0, d_c, 5.0), (11.5, d_c, 6.5))
    S3.lathe(lay.c, wcx, sl, body)
    lay.commit(c, shade(body, 0.5))
    ex, ey, erx, ery = S3.ell_geo(wcx, 86, d_c - 6.5, d_c + 6.5, 11.5)
    for k in range(-3, 4):                                               # the slots round its side
        sx = int(round(ex + k * erx / 4.2))
        c.vline(sx, int(round(ey + ery)) + 2, int(round(ey + ery)) + 8, shade(body, 0.7))
    c.ellipse(ex, ey, erx, ery, shade(body, 1.2))                         # the rim
    c.ellipse(ex, ey, erx - 1.5, ery - 1, shade(body, 0.55))              # inside
    if load:
        for (dx, dy, rr, col) in ((-5, -2, 5, TOWELS[2]), (3, -3, 5, hexc('b9b4a4')), (-1, -5, 4, TOWELS[0]), (6, 0, 3, TOWELS[3])):
            c.ellipse(ex + dx, ey + dy, rr, rr * 0.6, col)
            c.put(int(ex + dx - rr * 0.4), int(ey + dy - rr * 0.3), shade(col, 1.15))
        c.line(int(ex + 8), int(ey - 1), int(ex + 12), int(ey + 6), TOWELS[0])   # a sleeve over the side
    return ex, ey


def d_build(c):
    d_wall(c)
    d_floor(c)
    # a cracked mirror tile over a small basin on iron brackets — the basin comes out to us
    c.box(46, 30, 70, 52, hexc('7a8480'), hexc('3a403e'))                 # over the tap
    c.rect(48, 32, 68, 50, MIRROR)
    c.line(50, 48, 65, 34, MIRROR_HI)
    c.line(55, 34, 61, 48, shade(MIRROR, 0.75)); c.line(61, 48, 66, 42, shade(MIRROR, 0.75))
    _mirror_glass(c, 'tile', dx=21)
    basin3d(c, 75, rim=74, pedestal=False, inside=hexc('b9b09a'), drip=True)   # (its own trap + waste pipe run back to the wall)
    grime_patch(c, 55, 77, 73, 80, hexc('8a7a5a'), seed=31, cover=0.55)  # grime in the basin
    mould_bloom(c, 93, 92, 12, 22, seed=14, up=True)                    # mould creeping up behind the pan
    standing_rolls(c, 122, 102)                                           # spare rolls by the pan
    toilet3d(c, 101, lid_up=True, seat=hexc('b9b4a4'))
    # the bath along the wall, its front 20 px out; the curtain hangs from its rail INSIDE the tub,
    # drawn nearly shut — one corner pulled aside, the dark tub behind
    x0, x1, rim = 130, 206, 80                                                # (240 px module: a shorter tub)
    wx0, wx1, f = bath3d(c, x0, x1, rim, inside=hexc('8a8a70'), water=WATER_BLUE, ripple=('l', 14), seed=14)
    d_r, rail_y = 11, 13
    shower_rail(c, wx0, wx1, rail_y, d_r)
    cur = hexc('c9c48a')
    xa, xb, top, hem = curtain_in_tub(c, wx0, wx1, rim, d_r, rail_y, cur, wx0 + 13, wx1, wx0 + 13)
    curtain_ducks(c, xa, xb, top, hem, ((10, 10, False), (30, 6, True), (20, 26, True), (38, 28, False)))
    fl, fbr = bath_front(c, wx0, wx1, rim, d_r)
    c.box(fl[0] + 4, fl[1] + 5, fbr[0] - 4, fbr[1] - 4, PORC, PORC_DK)       # the bath panel
    c.hline(fl[0] + 5, fbr[0] - 5, fl[1] + 6, PORC_LT)
    grime_patch(c, fl[0] + 1, fbr[1] - 6, fbr[0] - 1, fbr[1] - 1, hexc('8a8a70'), seed=33, cover=0.3)   # scum at its foot
    c.line(170, fl[1] + 8, 172, fl[1] + 18, BLOOD)
    # the washing machine standing out on the right, the wash dragged out onto the floor (240 px module: the laundry basket that stood beside it is gone)
    cx_, cy_, fl, fr, fbr = washing_machine3d(c, 244, top=68)
    machine_laundry3d(c, cx_, cy_, fbr[1], int(round((fr[0] - fl[0]) * 0.40)))
    import furn as F
    F.bare_bulb(c, 220, 22)
    return c


def d_bare(c):
    d_wall(c)


D_ANCHORS = [('anchor_bathroom_small_sink', 65, 78, ''), ('anchor_bathroom_grim_toilet', 101, 92, ''),
             ('anchor_bathroom_toilet_rolls', 125, 96, ''), ('anchor_bathroom_behind_curtain', 172, 70, ''),
             ('anchor_bathroom_curtain_corner', 146, 88, ''),
             ('anchor_bathroom_washer', 262, 86, '')]


# ============================================================================================
# E — pink 50s
# ============================================================================================
PINK = hexc('e0a8b4')
PINK_LT = hexc('efc4cc')
PINK_DK = hexc('c08894')
PINK_OUT = hexc('6a4048')
# Round 47h (owner: "this bathroom is a bit too pink with the tiling and also the bathtub"): the fifties suite is pink FIXTURES against MINT tile — the classic pairing, and complementary on the
# colour wheel — instead of pink on pink. Pink is now toilet / basin / tub / accents (~15 % of the room); the wall tile is a soft mint, the grout grey-green.
E_TILE = hexc('bcdcc8')
E_TILE_DK = hexc('a8c8b4')
E_GROUT = hexc('8fa898')
E_TUB_GROUT = hexc('b88a94')                 # the lines between the tub front's pink tiles
E_TRIM = hexc('26262a')


E_PAPER = hexc('e9dfca')
E_PAPER_DK = hexc('dccfb4')
E_PAPER_STEAM = hexc('d8c9a2')
E_TILE_NEW = hexc('cbe6d2')                  # a tile put in later: the mint never quite matches


def e_wall(c):
    """The fifties bathroom's wall (owner 2026-11-11: "take the pink bathroom… it just looks lifeless and underwhelming as a design"). It was bare plaster over plain tile. Somebody CHOSE this
    room once and has lived in it since: a printed paper over the tile (pink starbursts and mint dots on cream, its lengths' seams showing, yellowed by steam under the ceiling, one seam lifting),
    a pink-and-mint chequer border under the black capping tile, a few tiles replaced over the years in a mint that does not quite match, a cracked one, run marks under the pencil line and
    the grout gone dark along the skirting. All of it is SURFACE: nothing here stands where a piece might."""
    c.rect(0, 0, W - 1, 93, E_PAPER)
    for row, y in enumerate(range(11, 42, 8)):                                   # the print, staggered row to row
        off = 6 if row % 2 else 0
        for x in range(off + 3, W, 12):
            c.put(x, y, PINK_DK)
            for (dx, dy) in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                c.put(x + dx, y + dy, PINK)
            c.put(x + 6, y + 4, E_TILE_DK)
            c.put(x + 6, y + 3, E_TILE)
    for x in range(40, W, 54):                                                    # where the paper's lengths meet
        c.vline(x, 6, 43, E_PAPER_DK)
    c.dither(0, 6, W - 1, 9, E_PAPER_STEAM, 0.55)                                 # years of steam under the ceiling
    c.dither(0, 10, W - 1, 13, E_PAPER_STEAM, 0.22)
    c.poly([(94, 6), (99, 6), (97, 13), (94, 16)], hexc('cfc6b4'))                # a seam that has lifted: the plaster behind it, and the curl's shadow
    c.line(99, 6, 97, 13, hexc('a89a88'))
    c.line(97, 13, 94, 16, hexc('a89a88'))
    c.put(98, 12, hexc('f4ecd8'))
    crown(c, hexc('a89a88'), hexc('c0b4a0'))
    tiled_wall(c, 44, E_TILE, E_TILE_DK, E_GROUT, E_TRIM, size=8)
    for i, x in enumerate(range(0, W, 8)):                                        # the border: every other tile of the top course is pink
        if i % 2 == 0:
            c.rect(x + 1, 48, x + 7, 54, PINK_LT)
            c.hline(x + 1, x + 7, 54, PINK)
            c.put(x + 1, 48, hexc('f8dce2'))
    c.rect(0, 58, W - 1, 59, E_TRIM)                                            # a black pencil-tile line
    c.hline(0, W - 1, 60, shade(E_TILE, 0.86))                                    # and its shadow on the tile under it
    for (tx, ty) in ((5, 3), (6, 3), (17, 4), (23, 2), (12, 5)):                  # tiles replaced over the years
        x, y = tx * 8, 47 + ty * 8
        c.rect(x + 1, y + 1, x + 7, y + 7, E_TILE_NEW)
        c.hline(x + 1, x + 7, y + 1, hexc('dcf0e0'))
    x, y = 20 * 8, 47 + 3 * 8                                                     # one cracked corner to corner
    c.line(x + 1, y + 2, x + 4, y + 4, E_GROUT)
    c.line(x + 4, y + 4, x + 7, y + 7, E_GROUT)
    c.put(x + 5, y + 4, shade(E_GROUT, 0.8))
    for (x, n) in ((29, 9), (30, 5), (117, 12), (118, 6), (203, 8)):              # run marks: where the condensation comes down off the capping
        c.vline(x, 61, 61 + n, shade(E_TILE, 0.88))
    c.dither(0, 87, W - 1, 93, hexc('8a9c8c'), 0.22)                              # the bottom course has gone dull
    c.hline(0, W - 1, 87, shade(E_GROUT, 0.82))
    mould_bloom(c, 3, 7, 30, 12, seed=21)                                        # creeping from the corners
    mould_bloom(c, W - 4, 7, 26, 14, seed=22)


@persp
def e_floor(c):
    # black and white hexagon-ish mosaic: offset 8px blocks (repeats every 32px)
    c.rect(0, 100, W - 1, H - 1, hexc('e6e2d8'))
    rows = [100, 104, 109, 115, 122, 130, 139, 144]
    for r in range(len(rows) - 1):
        y0, y1 = rows[r], rows[r + 1] - 1
        off = 4 if r % 2 else 0
        for x in range(-8, W, 8):
            col = hexc('2e2e33') if ((x + 8) // 8 + r) % 4 == 0 else hexc('e6e2d8')
            c.rect(max(0, x + off), y0, min(W - 1, x + off + 7), y1, col)
            if 0 <= x + off < W:
                c.vline(x + off, y0, y1, hexc('b9b5ab'))
        c.hline(0, W - 1, y0, hexc('b9b5ab'))
    c.hline(0, W - 1, 100, hexc('7a766c'))


def e_build(c):
    e_wall(c)
    e_floor(c)
    # a round mirror with a pink frame over the pink basin's tap
    import wall_art3d
    wall_art3d.round_mirror(c, 58.5, 32.5, 10.7, 8.7, PINK_DK)
    basin3d(c, 75, rim=74, porc=PINK, out=PINK_OUT, things=dict(mug=hexc('e0d9b8'), bottle=hexc('c07a3a')))
    toilet3d(c, 104, porc=PINK, out=PINK_OUT, seat=hexc('26262a'))
    toilet_roll(c, 126, 78, hexc('efe8d8'))
    # a short pink tub on a tiled plinth, its front 20 px out; the curtain drawn back to the right end,
    # hanging from its rail INSIDE the tub
    x0, x1, rim = 130, 200, 80                                                # (240 px module: a shorter tub; the window is on the right)
    wx0, wx1, f = bath3d(c, x0, x1, rim, body=PINK, lit=PINK_LT, dk=shade(PINK, 0.8), out=PINK_OUT, water=WATER_BLUE, ripple=('l', 10), seed=15,
                         inside=hexc('b07a86'))
    tx = int(round(wx0))
    bath_plumbing(c, tx, rim, 24)
    d_r, rail_y = 11, 14
    shower_rail(c, wx0, wx1, rail_y, d_r)
    cur = hexc('efe8d8')
    xa, xb, top, hem = curtain_in_tub(c, wx0, wx1, rim, d_r, rail_y, cur, wx1 - 16, wx1, wx1)
    curtain_fish(c, xa, top)
    fl, fbr = bath_front(c, wx0, wx1, rim, d_r, body=PINK, lit=PINK_LT, dk=shade(PINK, 0.8), out=PINK_OUT)
    for y in range(fl[1] + 5, fbr[1], 6):                                             # the tiled plinth
        c.hline(fl[0] + 1, fbr[0] - 1, y, E_TUB_GROUT)
    for x in range(fl[0] + 6, fbr[0], 8):
        c.vline(x, fl[1] + 2, fbr[1] - 1, E_TUB_GROUT)
    c.line(166, fl[1] + 8, 168, fl[1] + 18, BLOOD)
    # a pink fluffy bath mat on the floor in front of it
    props3d.mat_tufted(c, 141, 191, 123, 129, PINK_LT)
    PX.swap(c, 'anchor_bathroom_hamper', lambda l, t: white_hamper(l, 219, 100, t))
    # the linen cupboard on the right (240 px module: the vanity stool that stood beside it is gone)
    setback(c, _linen_cupboard, depth=5, top=44, x_range=(241, 271), rake=1.0, plain_side=True)
    import furn as F
    F.flush_light(c, 120)
    return c


def white_hamper(c, cx, base, opened=0.0):
    """A square white cane hamper with a padded pink lid, a towel shut in it — one drawing for the pink bathroom and the planned hamper. Searched (`opened`), the lid stands up behind and the washing shows."""
    def _body(l):
        l.shadow(cx, base, 12, 2, 100)
        props3d.hamper_wicker(l, cx - 10, cx + 10, base - 18, base)
        if opened:
            return
        l.rect(cx - 12, base - 22, cx + 12, base - 19, PINK_DK)                     # the lid: padded, piped
        l.hline(cx - 12, cx + 12, base - 22, shade(PINK_DK, 1.2)); l.hline(cx - 12, cx + 12, base - 19, shade(PINK_DK, 0.72))
    top = base - 18 if opened else base - 22
    tf = PX.TopFace(top, setback(c, _body, depth=4, top=top, x_range=(cx - 12, cx + 12), plain_side=True), rake=PX.TOP_RAKE)
    if opened:
        q = props3d.top_quad(tf, cx - 10, cx + 10)
        props3d.mouth(c, q, hexc('efe8d8'), 'washing', seed=4, inside=hexc('9a9080'))
        props3d.lid_raised(c, q, 14, 25 + 72 * opened, PINK_DK, hexc('e6ddca'), frame=PINK_DK)
        return
    y = tf.row(0.5)
    mx = tf.x_at(cx, y)
    c.hline(mx - 2, mx + 2, y, shade(PINK_DK, 0.6)); c.hline(mx - 1, mx + 2, y - 1, shade(PINK_DK, 1.24))     # its button
    props3d.cloth_caught(c, cx - 1, tf.rows()[-1] + 4, w=9, n=7, col=TOWELS[0])


def folded_towels(c, x0, shelf):
    """The two piles of folded towels on a linen cupboard's top shelf (`x0` the cupboard's left edge, `shelf` the row they stand on), baked room and planned piece alike. Each is three
    rows: a lit fold, the cloth, a shaded underside. (Round 59: the taller pile stood higher than its opening, over the cupboard's own frame and top.)"""
    for (dx, k, col) in ((3, 0, TOWELS[1]), (3, 1, hexc('f4f0e6')), (15, 0, hexc('e9e2d2')), (15, 1, PINK)):
        props3d.towel_folded(c, x0 + dx, x0 + dx + 10, shelf - 3 * k, col)


def spare_rolls(c, x0, base, n=4):
    """Toilet rolls stood in a row on its lower shelf."""
    for k in range(n):
        props3d.roll_upright(c, x0 + 4 + k * 6, base)


def _linen_cupboard(c):
    x0, x1, top = 242, 270, 46
    body, body_dk, trim = hexc('efe8d8'), hexc('c9c0ae'), PINK_DK
    c.shadow(256, 100, 16, 2, 100)
    c.rect(x0 - 1, top - 2, x1 + 1, top, trim)                                  # the cornice
    c.hline(x0 - 1, x1 + 1, top - 2, shade(trim, 1.2))
    c.box(x0, top + 1, x1, 95, body, PINK_OUT)
    c.rect(x0 + 2, top + 3, x1 - 2, 70, hexc('b8aaa8'))                         # the open shelves
    c.rect(x0 + 2, 58, x1 - 2, 59, body)
    c.hline(x0 + 2, x1 - 2, 58, shade(body, 1.05))
    folded_towels(c, x0, 57)
    c.hline(x0 + 2, x1 - 2, 60, shade(hexc('b8aaa8'), 0.66)); c.hline(x0 + 2, x1 - 2, top + 3, shade(hexc('b8aaa8'), 0.66))      # each shelf's own shade
    spare_rolls(c, x0, 69)
    c.rect(x0 + 2, 70, x1 - 2, 71, body)
    PX.opens('anchor_bathroom_frosted_cabinet', (x0 + x1) // 2 + 1, 73, x1 - 2, 93)
    for (d0, d1) in ((x0 + 2, (x0 + x1) // 2 - 1), ((x0 + x1) // 2 + 1, x1 - 2)):   # two small doors
        c.box(d0, 73, d1, 93, body, body_dk)
        c.box(d0 + 2, 75, d1 - 2, 91, body, body_dk)
    c.put((x0 + x1) // 2 - 3, 83, CHROME); c.put((x0 + x1) // 2 + 3, 83, CHROME)
    for fx in (x0 + 1, x1 - 3):                                                 # bun feet
        c.rect(fx, 96, fx + 2, 99, PINK_OUT)


def e_bare(c):
    e_wall(c)


E_ANCHORS = [('anchor_bathroom_basin_rim', 58, 70, ''), ('anchor_wall_sink', 67, 80, ''),
             ('anchor_centre_toilet', 104, 92, ''), ('anchor_bathroom_pink_tub', 166, 92, ''),
             ('anchor_bathroom_hamper', 219, 88, ''), ('anchor_bathroom_pink_taps', 143, 72, ''),
             ('anchor_bathroom_frosted_cabinet', 256, 82, 'bp')]


# which wall's window box each variant keeps bare (docs/MODULE_WIDTH.md): the room's own end that has no fixture standing in the window's rows
WINDOW_SIDE = {'a': 'L', 'b': 'R', 'c': 'R', 'd': 'L', 'e': 'L'}


VARIANTS = {
    'a': ('bathroom', 41, a_bare, a_floor, a_build, A_ANCHORS),
    'b': ('bathroom_b', 42, b_bare, b_floor, b_build, B_ANCHORS),
    'c': ('bathroom_c', 43, c_bare, c_floor, c_build, C_ANCHORS),
    'd': ('bathroom_d', 44, d_bare, d_floor, d_build, D_ANCHORS),
    'e': ('bathroom_e', 45, e_bare, e_floor, e_build, E_ANCHORS),
}


if __name__ == '__main__':
    for v in (sys.argv[1:] or sorted(VARIANTS)):
        name, seed, bare, floor, build, anchors = VARIANTS[v]
        finish_module(name, 'bathroom', seed, bare, floor, build, anchors, window=WINDOW_SIDE.get(v, 'L'))

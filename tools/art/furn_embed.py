"""Lay a PLANNED piece's own sprite onto a BAKED module (owner round 48j: "every item needs to have depth… we really need consistency on this across the board").

A story room (the tutorial's flats, a breach, a gun cabinet…) is still a baked module — drawn by tools/art/bedroom_variants.py & co. — while an ordinary flat is laid from the furniture library
(data/furniture.json). Two drawings of one toy drift apart: the baked child's room kept a flat teddy, a flat toy shelf and a plain wardrobe long after the library's were redrawn. `lay` closes that:
a baked room asks for the library's piece by name and gets the very sprite the planner would use (same render, same finishing pass, same lean bucket), composited where the baked art wants it.

    furn_embed.lay(c, 'toy_shelf', 'a', x, feet_y)       x = the piece's front-left column (the planner's reference point R), feet_y = its feet row
"""
import copy
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import furnlib as FL
import pixlib


def _load_pieces():
    """Register every piece of the library — exactly the set furn_build renders (importing the module twice under one name is harmless)."""
    import furn_build  # noqa: F401  (registers the pieces; its main() only runs as a script)


def lay(c, pid, variant, x, feet_y, floor=True, override=None, live=True, opens=None, state=0.0, params=None):
    """Composite the library piece `pid` (variant name) onto canvas `c` with its front-left reference point at (x, feet_y). A floor piece registers its feet for the pipeline's clip checks
    (`floor=False` for one that stands on a bed or a table). `override` = attributes of a COPY of the piece to change for this room (`w`, `draw`): the same drawing at the width a baked
    corner allows (the kid's wardrobe, 28 wide, where a window box leaves no more); it still renders and finishes as the library's piece. `live` = what glows or moves on it (a lamp's light,
    a record's glint, a drip) is registered with the room, from the piece's own record. `opens` = the anchor whose search opens the piece's own front (pixlib.front in its draw code);
    `state` = the piece drawn open, 0..1 (pixlib.swap); `params` = drawing parameters of the variant to change here. Returns (sprite, info, (left, top))."""
    _load_pieces()
    pc = FL.REGISTRY[pid]
    if override:
        pc = copy.copy(pc)
        for k, v in override.items():
            setattr(pc, k, v)
    params = dict(pc.variants[variant], **(params or {}))
    bk = FL.bucket_of(x + pc.w / 2.0) if pc.bucketed else None
    xk = FL.LEAN_X[bk] if bk is not None else 160
    saved = pixlib._registers()                                                      # render() clears the module-wide lists a baked room is still filling
    try:
        spr, info = FL.render(pc, params, xk, state=state)
    finally:
        pixlib._registers(saved)
    left, top = int(x) - info['rx'], int(feet_y) - info['ry']
    flat = pixlib.flat_piece(c) if pc.plane == 'rug' else None                        # a rug lies flat: the dead may lie on it (nest.py)
    if flat:
        flat.__enter__()
    c.img.alpha_composite(spr, (max(0, left), max(0, top)), (max(0, -left), max(0, -top)))
    c.px = c.img.load()
    if flat:
        flat.__exit__()
    if opens:
        if 'front' not in info:
            raise SystemExit('%s: %s names no front that opens (pixlib.front)' % (opens, pid))
        dx0, dy0, dx1, dy1 = info['front']
        pixlib.opens(opens, x + dx0, feet_y + dy0, x + dx1, feet_y + dy1)
    if live:
        for li in FL._resolve(pc, pc.lights, params):
            pixlib.light(x + li['dx'], feet_y + li['dy'], li['kind'])
        for an in FL._resolve(pc, pc.anims, params):
            pixlib.anim(x + an['dx'], feet_y + an['dy'], an['kind'], an.get('fall', 0), an.get('color', 'f2efe4'), an.get('w', 1), an.get('h', 1))
    if floor and pc.plane in ('floor', 'front'):
        px = spr.load()
        pts = {(left + sx, top + sy) for sy in range(spr.height) for sx in range(spr.width)
               if px[sx, sy][3] >= 200 and sy >= info['ry'] + info.get('sb', 0) - 3}
        if pts:
            pixlib.register_floor_piece('%s at x%d' % (pid, x), 'feet', pts)
    return spr, info, (left, top)

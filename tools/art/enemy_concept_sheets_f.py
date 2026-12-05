#!/usr/bin/env python3
"""The concept sheets, part 6 (see enemy_concepts_f.py): THE SPITTER, round five - a plant bulb, rooted (big) and on spider legs (small) - against the shipped one, the colour change, the burst's arc
against the corridor, and the whole cast at one scale with them in it.

    python3 tools/art/enemy_concept_sheets_f.py OUT_DIR [bulb|flush|burst|cast|ab|gif|all]
        ->  concept_plant.png, concept_plant_flush.png, concept_plant_burst.png, concept_plant_cast.png, concept_plant_ab.png, plant_big.gif, plant_small.gif

The design is the owner's pick of both: B (the pod: ivory husk, a closed bud) asleep, turning into A (the bulb: plum skin, green leaves, lit acid) when it fires ("combine A and B, when a bulb and pod fire
at the enemy, have them change colour to the A model").  `ab` draws the two as first offered, for reference.

A PREVIEW ONLY: nothing the sheets show is wired into the game.  The GIFs are the point of the round, as the colour change, the burst and the turn to face forward are movements a still cannot show.
"""
import contextlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import enemy_concept_sheets as S1
import enemy_concepts_f as F
from PIL import Image, ImageDraw

S1.POSE_LABELS = ('idle (asleep)', 'alert (big) / walking (small)', 'wind-up (armed)', 'strike (the burst / the spit)')
BY = dict((p[0], p) for p in F.PLANTS)
BIG, SMALL = BY['pod_big'], BY['pod_small']                                                          # the combined design is drawn by the pod's functions with F.ARM on
NOTE_BIG = ("Asleep: a garlic-like husk bulb, ivory streaked with wine, a closed bud of dry olive sheaths on top, cracks dark, vines and roots over the floor it has lifted. No face. It notices you and starts to "
            "flush; winding up, plum floods over the husk, the sheaths turn leaf green and the cracks light; then the bud splits open and six globs are lobbed up. Spent, it drains back.")
NOTE_SMALL = ("The same plant on six woody legs, the roots it pulled from the floor dragging behind, the bud turned forward. It rears back as the colour floods in, then the bud snaps level and ONE glob "
              "is spat straight ahead.")
AB_LABELS = {'bulb_big': 'A   THE BULB  -  big, rooted', 'bulb_small': 'A   THE BULB  -  small, walking', 'pod_big': 'B   THE POD  -  big, rooted', 'pod_small': 'B   THE POD  -  small, walking'}
AB_NOTES = {
    'bulb_big': "A bulb the colour of a bruise, rooted in the floor with its roots lifting the tiles, vines wound round it. It opens into a flower: green petals round a bowl of boiling acid. No face. "
                "It swells and pulls its petals shut, then the crown flings open and four globs are lobbed up and out.",
    'bulb_small': "The same bulb turned to face forward and perched on six woody legs, the roots it pulled from the floor dragging behind. The flower is on its front. It rears back, then the crown snaps level "
                  "and ONE glob is spat straight ahead.",
    'pod_big': "A garlic-like bulb: ivory husk streaked with wine, peeling and splitting, and a CLOSED BUD on top made of dry olive sheaths. Same vines and roots. It swells and the bud clenches; "
               "then the bud splits wide open and six globs are lobbed up in a ring.",
    'pod_small': "The same husk bulb on the same six legs, the bud turned forward. The bud clenches, the body rears back, the bud splits open towards you and ONE glob is spat level.",
}


@contextlib.contextmanager
def armed(on):
    """Draw the pod's functions as the combined design (on) or as first designed, never armed (off)."""
    old = F.ARM[0]
    F.ARM[0] = on
    try:
        yield
    finally:
        F.ARM[0] = old


def cells(p):
    (nm, fn, key, k, wd, ht) = p
    return F.poses(fn, key, k, wd, ht)


def idle_size(cs):
    b = S1.bbox(cs[0])
    return (b[2] - b[0], b[3] - b[1])


def body_size(p):
    """The idle size of the plant WITHOUT its wall vines (the vines are scenery behind the big ones): what the body would be as a collision shape."""
    (nm, fn, key, k, wd, ht) = p
    F.VINES[0] = False
    try:
        b = F.measure(fn, key, k, wd, ht)
    finally:
        F.VINES[0] = True
    return (b[2] - b[0], b[3] - b[1])


def landing(p):
    """Where each glob of the big plant lands, in px either side of its body centre, how long it is in the air and how high it peaks: the arc `scripts/thrown_can.gd` would fly (gravity 1.44 x 980)."""
    (nm, fn, key, k, wd, ht) = p
    F.render_f(fn, key, k, None, False, 0.0, 1, wd, ht)
    x, y, gy, K, cx = F.RELEASE[key]
    h0 = (gy - y) * K
    fan = F.FAN_A if key == 'bulb' else F.FAN_B
    out = []
    for (vx, vy, r) in fan:
        t = (vy + math.sqrt(vy * vy + 2.0 * F.G_DESIGN * h0)) / F.G_DESIGN
        out.append((vx * t, t, h0 + vy * vy / (2.0 * F.G_DESIGN)))
    return h0, out


# ------------------------------------------------------------------------------------------------------------------------------------------------ the comparison sheet
def bulb_sheet(out):
    with armed(True):
        cb, cs_ = cells(BIG), cells(SMALL)
        sb, ss_ = body_size(BIG), body_size(SMALL)
        h0, land = landing(BIG)
        up_lo = min(v[1] for v in F.FAN_B)
        up_hi = max(v[1] for v in F.FAN_B)
        shipped = S1.shipped_cells('spitter')
        sh = idle_size(shipped)
        lo, hi = min(l[0] for l in land), max(l[0] for l in land)
        foot = ('NOW is the shipped spitter (with its own lunge and squash in the attack frames); the options are the drawn poses only. Unlit, one zoom (x2), so sizes are true to each other. Idle size in pixels '
                '(width x height; Joe is 80 tall; the big one counted WITHOUT the wall vines behind it, which are scenery): shipped %d x %d, big %d x %d, small %d x %d. '
                'This is your "combine A and B: when a bulb and pod fire, have them change colour to the A model": it sleeps as the POD (B - ivory husk, a closed bud of dry olive sheaths, the cracks dark) and when it '
                'fires it becomes the BULB (A - plum skin, leaf-green sheaths, the cracks lit with acid). The colour floods in over the husk as it winds up, holds through the burst and drains back as the bud closes, so '
                'it is a tell as well as a look: a plum bulb is a loaded one. In the game it would be baked into the wind-up frames, so no shader is needed; the colour-change sheet and the GIFs show it running. '
                'Drawn from your notes ("don\'t give it a face"; "a larger plant bulb creature that is rooted into the ground that fires out in a quick burst upwards using the same physics as our bottles and cans"; '
                '"the smaller one is the same design but perched on smaller spider like legs and turned around more so it can fire horizontally"): no eyes, no mouth, no head, nothing that faces you - a plant, with the '
                'building\'s own vines and leaves (the greens are the Overgrowth palette in growth.py, so a vine on the thing and a vine on the wall are the same vine). As I read "can be gotten past and must be dealt '
                'with": the big one is rooted and never moves, you can walk past it (as you can the spitter now), but the corridor around it is a hazard you have to cross or clear - a boss you kill or run the gauntlet '
                'of, not a wall. Its six globs leave the bud %d px above the floor on the thrown can\'s own gravity and come down in a patch from %d px to its left to %d px to its right, after up to %.1f s in the air, so '
                'the patch can be crossed between volleys. The can\'s own throw (600 up) would hit the corridor ceiling from that height, so the burst uses lower lobs (%d to %d up): see the arc diagram. The small one '
                'keeps the shipped spit (one level glob, 260 px/s, gone after 360 px). Shape rules (CLAUDE.md, creatures): a bulb rounder and wider than the bud it carries, a bud that is a dome wider than it is tall when '
                'shut and a wide flower when open (never one tube), no fluid ever drawn leaving a tip (the glob forms in the bud and is thrown as a separate ball), nothing between the small one\'s legs (the roots trail '
                'from the BACK), nothing pink, no pair of round dark marks. The glow in the acid is a post-pass of the preview (in the game, a small lamp like the Seam\'s, so it shows itself in a dark corridor). '
                'The size, the number of globs (four to six), the sleeping colour and the small one\'s legs are all open.'
                % ((sh[0], sh[1]) + sb + ss_ + (round(h0), -round(lo), round(hi), max(l[1] for l in land), up_lo, up_hi)))
        S1.section('SPITTER  -  round five (a plant: no face; a pod that turns bulb when it fires)',
                   [('NOW', 'the shipped one: a spiked ball on spider legs with a hose for a mouth.', shipped), ('THE BULB  -  big, rooted', NOTE_BIG, cb), ('THE BULB  -  small, walking', NOTE_SMALL, cs_)], 2,
                   os.path.join(out, 'concept_plant.png'), foot)


def ab_sheet(out):
    """The two designs as first offered (B never armed), for reference."""
    with armed(False):
        rows = []
        for nm in ('bulb_big', 'bulb_small', 'pod_big', 'pod_small'):
            rows.append((AB_LABELS[nm], AB_NOTES[nm], cells(BY[nm])))
        shipped = S1.shipped_cells('spitter')
        S1.section('SPITTER  -  round five, the two designs as first drawn (for reference: the pick is both)',
                   [('NOW', 'the shipped one: a spiked ball on spider legs with a hose for a mouth.', shipped)] + rows, 2, os.path.join(out, 'concept_plant_ab.png'),
                   'A and B as first offered, before they were combined. A opens into a flower and shows its acid; B keeps it shut inside a bud until it fires. Unlit, one zoom (x2).')


# ------------------------------------------------------------------------------------------------------------------------------------------------ the colour change
FLUSH_A = (None, -0.25, -0.5, -0.75, -1.0, 1.0)


def flush_sheet(out_path):
    """The wind-up as a strip: the colour floods in over the husk, the sheaths turn green, the cracks light - then the strike."""
    with armed(True):
        strips = []
        for (p, z) in ((BIG, 2), (SMALL, 3)):
            (nm, fn, key, k, wd, ht) = p
            ims = [F.render_f(fn, key, k, a, False, 0.25, 4, wd, ht) for a in FLUSH_A]
            ub = S1.union([S1.bbox(i) for i in ims])
            ims = [S1.up(i.crop((ub[0] - 4, ub[1] - 4, ub[2] + 4, ub[3] + 4)), z) for i in ims]
            strips.append(ims)
    PAD, HEAD = 10, 64
    W = max(sum(i.width for i in ims) + PAD * (len(ims) + 1) for ims in strips)
    H = HEAD + sum(max(i.height for i in ims) + 2 * PAD + 22 for ims in strips)
    im = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(im)
    d.text((14, 10), 'THE COLOUR CHANGE  -  asleep as the pod, armed as the bulb', font=S1.F_B(20), fill=S1.HEAD)
    d.text((14, 38), 'the wind-up in six frames: asleep, then the plum floods in over the husk, the sheaths turn from dry olive to leaf green and the cracks light up; the last frame is the strike (spent: the colour holds, the bud is open)',
           font=S1.F_R(12), fill=S1.DIM)
    y = HEAD
    labels = ('asleep', 'wind-up 25%', 'wind-up 50%', 'wind-up 75%', 'wind-up 100%', 'strike')
    for ims in strips:
        h = max(i.height for i in ims)
        x = PAD
        for i, (c, lab) in enumerate(zip(ims, labels)):
            im.alpha_composite(c, (x, y + PAD + h - c.height))
            d.text((x, y + PAD + h + 4), lab, font=S1.F_R(12), fill=S1.DIM)
            x += c.width + PAD
        d.rectangle([0, y + 2 * PAD + h + 20, W, y + 2 * PAD + h + 21], fill=S1.FLOORC)
        y += h + 2 * PAD + 22
    im.convert('RGB').save(out_path)
    print(out_path, im.size)


# ------------------------------------------------------------------------------------------------------------------------------------------------ the arc diagram
CEIL = 176                                                                                         # px of headroom above the feet line in a corridor (docs/Y_PLANES.md: feet 419, ceiling band from 243)
CAN_UP, CAN_SPEED = 600.0, 228.0                                                                    # scripts/thrown_can.gd's own throw


def panel(w_world, left, title, sub, z, ceil=True):
    """One corridor strip: returns (image, x_of_world_0, y_of_the_floor_line).  `ceil` draws the corridor's ceiling CEIL px above the feet line (a strip without it is just floor, for the level shot)."""
    PADT, PADB = 56, 40
    head = (CEIL + 24) if ceil else 96
    W, H = int(w_world * z), int(head * z) + PADT + PADB
    im = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(im)
    floor_y = H - PADB
    ceil_y = floor_y - CEIL * z
    if ceil:
        d.rectangle([0, 0, W, ceil_y], fill=(70, 64, 62, 255))
        d.rectangle([0, ceil_y - 2, W, ceil_y], fill=S1.FLOORC)
        d.text((W - 340, ceil_y + 6), 'corridor ceiling: %d px above the feet line' % CEIL, font=S1.F_R(11), fill=S1.DIM)
    d.rectangle([0, floor_y, W, H], fill=S1.FLOORC)
    d.text((14, 8), title, font=S1.F_B(17), fill=S1.HEAD)
    d.text((14, 30), sub, font=S1.F_R(12), fill=S1.DIM)
    return im, int(-left * z), floor_y


def arc_pts(rel_h, vx, vy, dt=0.025):
    """Points (x, height, t) of one lob from the release point to the floor, in world px."""
    pts, t = [], 0.0
    while True:
        h = rel_h + vy * t - 0.5 * F.G_DESIGN * t * t
        pts.append((vx * t, h, t))
        if h < 0 or t > 3.0:
            break
        t += dt
    return pts


def draw_arc(d, x0, floor_y, z, pts, col, r=2, every=1):
    for i, (x, h, t) in enumerate(pts):
        if i % every:
            continue
        X, Y = x0 + x * z, floor_y - max(0.0, h) * z
        d.ellipse([X - r, Y - r, X + r, Y + r], fill=col)


def burst_sheet(out_path, z=2):
    """Where the big plant's globs fly, against the corridor's ceiling, with Joe for size and the can's own throw for comparison; and the small one's level spit."""
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    joe = joe.crop(S1.bbox(joe))
    panels = []
    with armed(True):
        (nm, fn, key, k, wd, ht) = BIG
        h0, land = landing(BIG)
        x, y, gy, K, cx = F.RELEASE[key]
        spent = F.render_f(fn, key, k, 1.0, False, 0.25, 5, wd, ht, 3.0)                              # the strike pose, its globs already landed (so the arcs are the globs)
        sub = 'released %d px up; in the air %.2f to %.2f s; the highest lob peaks %d px above the floor (headroom %d px); lands %d px left to %d px right of the body' % (
            round(h0), min(l[1] for l in land), max(l[1] for l in land), round(max(l[2] for l in land)), CEIL, -round(min(l[0] for l in land)), round(max(l[0] for l in land)))
        im, x0, floor_y = panel(640, -320, 'THE BULB, big  -  the burst: a ring of six, lobbed up and out', sub, z)
        d = ImageDraw.Draw(im)
        im.alpha_composite(S1.up(spent, z), (int(x0 - cx * K * z), int(floor_y - gy * K * z)))
        jx = x0 - 240 * z
        im.alpha_composite(S1.up(joe, z), (int(jx - joe.width * z / 2), int(floor_y - joe.height * z)))
        d.text((jx - 40, floor_y + 6), 'JOE (80 px)', font=S1.F_B(12), fill=S1.INK)
        d.text((x0 - 24, floor_y + 6), 'the bulb', font=S1.F_B(12), fill=S1.HEAD)
        can = [p for p in arc_pts(h0, CAN_SPEED, CAN_UP) if p[1] <= CEIL + 2]                        # a can's own throw from here: it would hit the ceiling
        draw_arc(d, x0, floor_y, z, can, (226, 220, 206, 255), r=2, every=3)
        d.text((im.width - 392, floor_y - CEIL * z + 24), "a can's own throw (600 up) would hit the ceiling", font=S1.F_R(11), fill=S1.DIM)
        for (vx, vy, r) in F.FAN_B:                                                                  # the six lobs, on top of everything
            pts = arc_pts(h0, vx, vy)
            draw_arc(d, x0, floor_y, z, pts, (176, 255, 96, 255), r=2)
            xe = pts[-1][0]
            d.line([x0 + xe * z - 7, floor_y - 1, x0 + xe * z + 7, floor_y - 1], fill=(176, 255, 96, 255), width=3)
        panels.append(im)
        # the small one: one level glob, the shipped spit
        (nm, fn, key, k, wd, ht) = SMALL
        strike = F.render_f(fn, key, k, 1.0, False, 0.25, 5, wd, ht, 0.0)
        F.render_f(fn, key, k, None, False, 0.0, 1, wd, ht)
        rx, ry, gy, K, cx = F.RELEASE[key]
        h1 = (gy - ry) * K
        im, x0, floor_y = panel(760, -150, 'THE BULB, small  -  one glob, level (the shipped spit: 260 px/s, gone after 360 px)', 'it leaves the bud %d px above the floor; a dot every 0.1 s' % round(h1), z, ceil=False)
        d = ImageDraw.Draw(im)
        im.alpha_composite(S1.up(strike, z), (int(x0 - cx * K * z), int(floor_y - gy * K * z)))
        sx = x0 + (rx - cx) * K * z
        for j in range(1, 14):
            X, Y = sx + 26 * j * z, floor_y - h1 * z
            d.ellipse([X - 3, Y - 3, X + 3, Y + 3], fill=(176, 255, 96, 255))
        d.line([sx + 360 * z, floor_y - h1 * z - 16, sx + 360 * z, floor_y - h1 * z + 16], fill=S1.DIM, width=2)
        d.text((sx + 360 * z - 112, floor_y - h1 * z - 34), '360 px: gone', font=S1.F_R(11), fill=S1.DIM)
        jx = x0 + 430 * z
        im.alpha_composite(S1.up(joe, z), (int(jx - joe.width * z / 2), int(floor_y - joe.height * z)))
        d.text((jx - 40, floor_y + 6), 'JOE (80 px)', font=S1.F_B(12), fill=S1.INK)
        panels.append(im)
    W = max(p.width for p in panels)
    H = sum(p.height for p in panels) + 6 * (len(panels) - 1)
    sheet = Image.new('RGBA', (W, H), S1.FLOORC)
    y = 0
    for p in panels:
        sheet.alpha_composite(p, (0, y))
        y += p.height + 6
    sheet.convert('RGB').save(out_path)
    print(out_path, sheet.size)


# ------------------------------------------------------------------------------------------------------------------------------------------------ the cast
def cast_sheet(out_path, z=2):
    """The cast as it stands (the Seam is the shipped flyer, the Stretched the shipped long-arm) with the plant on the end, asleep and armed."""
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    items = [('JOE', joe, 0, False), ('STANDARD', S1.frame('standard', 'Idle', 0), 0, False), ('CRAWLER', S1.frame('crawler', 'Idle', 0), 0, False),
             ('THE DEEP', S1.frame('big', 'Idle', 0), 0, False), ('THE STRETCHED', S1.frame('longarm', 'Idle', 0), 0, False),
             ('SPITTER now', S1.frame('spitter', 'Idle', 0), 0, False), ('THE SEAM', S1.frame('flyer', 'Idle', 0), 30, False)]
    with armed(True):
        F.VINES[0] = False                                                                           # the wall vines are scenery: the cast shows the creature
        try:
            for (p, lab) in ((BIG, 'BULB big'), (SMALL, 'BULB small')):
                (nm, fn, key, k, wd, ht) = p
                items.append((lab + ' (asleep)', F.render_f(fn, key, k, None, False, 0.0, 1, wd, ht), 0, True))
                items.append((lab + ' (armed)', F.render_f(fn, key, k, -1.0, False, 0.25, 4, wd, ht), 0, True))
        finally:
            F.VINES[0] = True
    cut = []
    for name, im, lift, new in items:
        bb = S1.bbox(im)
        cut.append((name, S1.up(im.crop(bb), z), lift * z, new))
    GAP, PAD, LABH = 24, 16, 40
    meter = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
    slot = [max(c.width, int(meter.textlength(name, font=S1.F_B(13)))) for name, c, _, _ in cut]
    W = sum(slot) + GAP * len(cut) + PAD * 2
    H = 70 + max(c.height + l for _, c, l, _ in cut) + LABH
    out = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 12), 'THE CAST AS IT STANDS, with the plant on the end, asleep and armed  -  one scale (x%d), feet on one floor line, Joe for size (the big one without its wall vines)' % z, font=S1.F_B(17), fill=S1.HEAD)
    base = H - LABH
    d.rectangle([0, base, W, base + 2], fill=S1.FLOORC)
    x = PAD
    for (name, c, lift, new), sw in zip(cut, slot):
        out.alpha_composite(c, (x, base - c.height - lift))
        d.text((x, base + 8), name, font=S1.F_B(13), fill=S1.HEAD if new else S1.INK)
        x += sw + GAP
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


# ------------------------------------------------------------------------------------------------------------------------------------------------ the GIFs
A_SEQ = [-0.001, -0.2, -0.4, -0.6, -0.8, -1.0, -1.0, -1.0, 0.45, 1.0, 1.0, 1.0, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 0.3, 0.2, 0.12, 0.06, -0.001]
J0 = 8                                                                                             # the first frame of the strike: the globs leave here
DT = 0.075                                                                                         # seconds per attack frame (a GIF frame is 90 ms: the arc is a touch slow, which only helps it read)


def sequence(p):
    """One loop: 12 of idle (asleep, breathing), 12 of alert / walking (a first flush), then the attack - wind up (the colour floods in), hold, strike, the globs in flight and landing, the bud closing and
    the colour draining - and a breath of idle."""
    (nm, fn, key, k, wd, ht) = p
    fr = []
    with armed(True):
        for i in range(12):
            fr.append(F.render_f(fn, key, k, None, False, 0.0, i / 2.0, wd, ht))
        for i in range(12):
            fr.append(F.render_f(fn, key, k, None, True, i / 12.0, 1, wd, ht))
        for j, a in enumerate(A_SEQ):
            fr.append(F.render_f(fn, key, k, a, False, 0.25, 2.0 + 0.5 * j, wd, ht, max(0.0, (j - J0) * DT)))
        for i in range(4):
            fr.append(F.render_f(fn, key, k, None, False, 0.0, i / 2.0, wd, ht))
    return fr


def save_gif(frames, path, z=2, ms=90):
    ub = S1.union([S1.bbox(f) for f in frames])
    ub = (max(0, ub[0] - 6), max(0, ub[1] - 8), min(frames[0].width, ub[2] + 6), min(frames[0].height, ub[3] + 4))
    rgb = []
    for f in frames:
        bg = Image.new('RGBA', (ub[2] - ub[0], ub[3] - ub[1]), S1.WALL)
        d = ImageDraw.Draw(bg)
        d.rectangle([0, bg.height - 3, bg.width, bg.height], fill=S1.FLOORC)
        bg.alpha_composite(f.crop(ub))
        rgb.append(S1.up(bg, z).convert('RGB'))
    mosaic = Image.new('RGB', (rgb[0].width, rgb[0].height * len(rgb)))
    for i, f in enumerate(rgb):
        mosaic.paste(f, (0, i * f.height))
    pal = mosaic.quantize(colors=200, method=Image.MEDIANCUT, dither=Image.NONE)                              # ONE palette for every frame: a palette per frame shimmers
    ims = [f.quantize(palette=pal, dither=Image.NONE) for f in rgb]
    ims[0].save(path, save_all=True, append_images=ims[1:], duration=ms, loop=0, disposal=1)
    print(path, ims[0].size, len(ims), 'frames')


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else './'
    which = sys.argv[2:] or ['all']
    os.makedirs(out, exist_ok=True)
    if 'bulb' in which or 'all' in which:
        bulb_sheet(out)
    if 'flush' in which or 'all' in which:
        flush_sheet(os.path.join(out, 'concept_plant_flush.png'))
    if 'burst' in which or 'all' in which:
        burst_sheet(os.path.join(out, 'concept_plant_burst.png'))
    if 'cast' in which or 'all' in which:
        cast_sheet(os.path.join(out, 'concept_plant_cast.png'))
    if 'ab' in which or 'all' in which:
        ab_sheet(out)
    if 'gif' in which or 'all' in which:
        save_gif(sequence(BIG), os.path.join(out, 'plant_big.gif'))
        save_gif(sequence(SMALL), os.path.join(out, 'plant_small.gif'))

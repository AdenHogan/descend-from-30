#!/usr/bin/env python3
"""The concept sheets, part 6 (see enemy_concepts_f.py): THE SPITTER, round five - the plant: THE BULB, rooted (big), and THE POD, on spider legs (small) - against the shipped one, the colour change, the burst's arc
against the corridor, and the whole cast at one scale with them in it.

    python3 tools/art/enemy_concept_sheets_f.py OUT_DIR [bulb|flush|burst|cast|ab|gif|all]
        ->  concept_plant.png, concept_plant_flush.png, concept_plant_burst.png, concept_plant_cast.png, concept_plant_ab.png, plant_big.gif, plant_small.gif

The design is the owner's pick of both: B (ivory husk, a closed bud) asleep, turning into A (plum skin, green leaves, lit acid) when it fires ("combine A and B, when a bulb and pod fire
at the enemy, have them change colour to the A model").  `ab` draws the two as first offered, for reference.
Names (the owner, 2026-12-05): THE BULB is the big rooted one and THE POD the small walking one; 'A' and 'B' are the two first colourways.

Round 50z (the owner's answers): the big one is rooted and CANNOT be passed or pushed; fire does double damage (and the big one has extra health); its burst is FOUR bigger globs of mucus that leave a green
residue on the floor; both sizes stay ivory except when they attack; the small one's level glob leaves above a crouching player's head.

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
NOTE_BIG = ("Asleep: a garlic-like husk bulb, ivory streaked with wine, a closed bud of dry olive sheaths on top, cracks dark, vines and roots over the floor it has lifted. No face. It stays ivory when it "
            "notices you; only when it ATTACKS does plum flood over the husk, the sheaths turn leaf green and the cracks light, before the bud splits and four heavy globs of mucus are lobbed up. Spent, it drains back.")
NOTE_SMALL = ("The same plant on six longer woody legs, the roots it pulled from the floor dragging behind, the bud turned forward. Ivory while it walks. It rears back as the colour floods in, then the bud snaps "
              "level and ONE glob is spat straight ahead, over a crouching head.")
AB_LABELS = {'bulb_big': 'A   plum, open flower  -  big, rooted', 'bulb_small': 'A   plum, open flower  -  small, walking', 'pod_big': 'B   ivory husk, shut bud  -  big, rooted', 'pod_small': 'B   ivory husk, shut bud  -  small, walking'}
AB_NOTES = {
    'bulb_big': "A bulb the colour of a bruise, rooted in the floor with its roots lifting the tiles, vines wound round it. It opens into a flower: green petals round a bowl of boiling acid. No face. "
                "It swells and pulls its petals shut, then the crown flings open and four globs are lobbed up and out.",
    'bulb_small': "The same bulb turned to face forward and perched on six woody legs, the roots it pulled from the floor dragging behind. The flower is on its front. It rears back, then the crown snaps level "
                  "and ONE glob is spat straight ahead.",
    'pod_big': "A garlic-like bulb: ivory husk streaked with wine, peeling and splitting, and a CLOSED BUD on top made of dry olive sheaths. Same vines and roots. It swells and the bud clenches; "
               "then the bud splits wide open and a ring of globs is lobbed up (first drawn as six acid balls; this picture shows today's four mucus globs).",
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
    """Where each glob of the big plant lands, in px either side of its body centre, how long it is in the air and how high it peaks: the arc `scripts/thrown_can.gd` would fly (gravity 1.44 x 980),
    from the bud's mouth in the first strike frame."""
    (nm, fn, key, k, wd, ht) = p
    x, y, gy, K, cx = F.release_at(fn, key, k, wd, ht)
    h0 = (gy - y) * K
    out = []
    for (vx, vy, r) in F.FAN_B:
        t = (vy + math.sqrt(vy * vy + 2.0 * F.G_DESIGN * h0)) / F.G_DESIGN
        out.append(((x - cx) * K + vx * t, t, h0 + vy * vy / (2.0 * F.G_DESIGN)))
    return h0, out


# ------------------------------------------------------------------------------------------------------------------------------------------------ the comparison sheet
def bulb_sheet(out):
    with armed(True):
        cb, cs_ = cells(BIG), cells(SMALL)
        sb, ss_ = body_size(BIG), body_size(SMALL)
        h0, land = landing(BIG)
        _, ry, gy_s, K_s, _ = F.release_at(SMALL[1], SMALL[2], SMALL[3], SMALL[4], SMALL[5])
        h1 = (gy_s - ry) * K_s
        rg = 3.4 * K_s
        shipped = S1.shipped_cells('spitter')
        sh = idle_size(shipped)
        xs = sorted(l[0] for l in land)
        up_lo = min(v[1] for v in F.FAN_B)
        up_hi = max(v[1] for v in F.FAN_B)
        foot = ('NOW is the shipped spitter (with its own lunge and squash in the attack frames); the options are the drawn poses only. Unlit, one zoom (x2), so sizes are true to each other. Idle size in pixels '
                '(width x height; Joe is 80 tall; the big one counted WITHOUT the wall vines behind it, which are scenery): shipped %d x %d, big %d x %d, small %d x %d. '
                'YOUR ANSWERS, as drawn: (1) The big one CANNOT be passed or pushed: it is rooted and it blocks the corridor, so it has to be killed (a wired one needs a solid body across the whole walkable width and no push). '
                '(2) Fire does double damage to both sizes and the big one has extra health on top (so a molotov is the answer to it: they would have to be found and made); nothing about fire is drawn yet. '
                '(3) Four globs, bigger (about %d px across; the small one\'s glob is about %d), mucus rather than acid: lumpy and yellow-green, with bubbles, a dark fleck of clot, a wet highlight and a string or two hanging '
                'from the underside. Where they come down they leave a heap of green gloop on the floor (see the burst sheet and the GIF; whether it hurts, or how long it stays, is open). '
                '(4) Ivory when asleep, idle, alert or walking: the colour changes only when it attacks (the flush sheet shows it). (5) Size as you approved. '
                '(6) Where it grows: the big ones only from floor 12 down; the small ones higher up, rarely, and more often the further down (nothing is wired; see ENEMY_MOVEMENT.md). '
                '(7) The small one still spits one level glob (260 px/s, gone after 360 px) but it now stands taller on longer legs, so the glob leaves %d px above the floor and its lowest edge is %d px up: it clears a '
                'crouching head (%d px) and takes a standing one (%d px). The big one\'s globs leave the bud %d px up on the thrown can\'s own gravity and come down in four heaps at -%d, -%d, +%d and +%d px from its centre, '
                'after up to %.2f s in the air, the highest peaking %d px above the floor (the corridor\'s headroom is %d px); the lobs are %d to %d px/s up. '
                'Shape rules (CLAUDE.md, creatures): no face, nothing that faces you, no tube ending in a cap, no fluid ever joins a glob to the bud (a string only grows once the glob is clear of it) and none trails behind as a single '
                'thin tail, nothing between the small one\'s legs, nothing pink, no pair of round dark marks. The glow in the bud is a post-pass of the preview (in the game, a small lamp like the Seam\'s).'
                % ((sh[0], sh[1]) + sb + ss_ + (round(2 * 6.0 * K_s), round(2 * 3.4 * K_s), round(h1), round(h1 - rg), round(F.HEAD_CROUCH), round(F.HEAD_STAND), round(h0),
                                                  -round(xs[0]), -round(xs[1]), round(xs[2]), round(xs[3]), max(l[1] for l in land), round(max(l[2] for l in land)), CEIL, up_lo, up_hi)))
        S1.section('SPITTER  -  round five (THE BULB and THE POD: a plant with no face, ivory until it attacks)',
                   [('NOW', 'the shipped one: a spiked ball on spider legs with a hose for a mouth.', shipped), ('THE BULB  -  big, rooted', NOTE_BIG, cb), ('THE POD  -  small, walking', NOTE_SMALL, cs_)], 2,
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
    d.text((14, 10), 'THE COLOUR CHANGE  -  an ivory husk until it attacks, plum with a lit flower when it does', font=S1.F_B(20), fill=S1.HEAD)
    d.text((14, 38), 'ivory until it attacks: the wind-up in six frames - asleep, then the plum floods in over the husk, the sheaths turn from dry olive to leaf green and the cracks light up; the last frame is the strike (spent: the colour holds, the bud is open)',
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


def dashed(d, x0, x1, y, col, dash=10, gap=7, width=2):
    x = x0
    while x < x1:
        d.line([x, y, min(x + dash, x1), y], fill=col, width=width)
        x += dash + gap


def burst_sheet(out_path, z=2):
    """Where the big plant's globs fly and where they land (the heaps they leave), against the corridor's ceiling, with Joe for size and the can's own throw for comparison; and the small one's level spit
    against a crouching and a standing head."""
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    joe = joe.crop(S1.bbox(joe))
    panels = []
    with armed(True):
        (nm, fn, key, k, wd, ht) = BIG
        h0, land = landing(BIG)
        rx, ry, gy, K, cx = F.release_at(fn, key, k, wd, ht)
        spent = F.render_f(fn, key, k, 1.0, False, 0.25, 5, wd, ht, 3.0)                              # the strike pose, its globs long since landed: the heaps they left are in the picture
        xs = sorted(l[0] for l in land)
        sub = 'released %d px up; in the air %.2f to %.2f s; the highest peaks %d px above the floor (headroom %d px); the four heaps lie %d and %d px to the left of the body, %d and %d to the right' % (
            round(h0), min(l[1] for l in land), max(l[1] for l in land), round(max(l[2] for l in land)), CEIL, -round(xs[0]), -round(xs[1]), round(xs[2]), round(xs[3]))
        im, x0, floor_y = panel(760, -380, 'THE BULB, big  -  the burst: four heavy globs of mucus, lobbed up and out, and the residue they leave', sub, z)
        d = ImageDraw.Draw(im)
        im.alpha_composite(S1.up(spent, z), (int(x0 - cx * K * z), int(floor_y - gy * K * z)))
        jx = x0 - 290 * z
        im.alpha_composite(S1.up(joe, z), (int(jx - joe.width * z / 2), int(floor_y - joe.height * z)))
        d.text((jx - 40, floor_y + 6), 'JOE (80 px)', font=S1.F_B(12), fill=S1.INK)
        d.text((x0 - 24, floor_y + 6), 'the bulb', font=S1.F_B(12), fill=S1.HEAD)
        ox = (rx - cx) * K                                                                              # the bud's mouth is a hair off the body's centre
        can = [(ox + p[0], p[1], p[2]) for p in arc_pts(h0, CAN_SPEED, CAN_UP) if p[1] <= CEIL + 2]   # a can's own throw from here: it would hit the ceiling
        draw_arc(d, x0, floor_y, z, can, (226, 220, 206, 255), r=2, every=3)
        d.text((im.width - 392, floor_y - CEIL * z + 24), "a can's own throw (600 up) would hit the ceiling", font=S1.F_R(11), fill=S1.DIM)
        for (vx, vy, r) in F.FAN_B:                                                                      # the four lobs, on top of everything
            pts = [(ox + p[0], p[1], p[2]) for p in arc_pts(h0, vx, vy)]
            draw_arc(d, x0, floor_y, z, pts, (236, 246, 150, 255), r=2)
            xe = pts[-1][0]
            d.line([x0 + xe * z - 7, floor_y - 1, x0 + xe * z + 7, floor_y - 1], fill=(236, 246, 150, 255), width=3)
        panels.append(im)
        # the small one: one level glob, the shipped spit, over a crouching head
        (nm, fn, key, k, wd, ht) = SMALL
        rx, ry, gy, K, cx = F.release_at(fn, key, k, wd, ht)
        h1 = (gy - ry) * K
        rg = 3.4 * K
        strike = F.render_f(fn, key, k, F.A_RELEASE, False, 0.25, 5, wd, ht, 0.0)
        im, x0, floor_y = panel(760, -150, 'THE POD  -  one level glob (the shipped spit: %d px/s, gone after %d px), over a crouching head' % (F.SPIT_SPEED, F.SPIT_RANGE),
                                'it leaves the bud %d px above the floor and its lowest edge is %d px up; a crouching head reaches %d px, a standing one %d; one glob every 0.1 s, drawn at its real size' % (
                                    round(h1), round(h1 - rg), round(F.HEAD_CROUCH), round(F.HEAD_STAND)), z, ceil=False)
        d = ImageDraw.Draw(im)
        im.alpha_composite(S1.up(strike, z), (int(x0 - cx * K * z), int(floor_y - gy * K * z)))
        sx = x0 + (rx - cx) * K * z
        jx = x0 + 430 * z
        for hh, lab in ((F.HEAD_STAND, 'standing head %d px' % round(F.HEAD_STAND)), (F.HEAD_CROUCH, 'crouching head %d px' % round(F.HEAD_CROUCH))):
            dashed(d, sx + 20 * z, jx + 170 * z, floor_y - hh * z, (226, 220, 206, 255))
            d.text((jx + 40 * z, floor_y - hh * z - 16), lab, font=S1.F_R(11), fill=S1.DIM)
        for j in range(1, 14):
            X, Y = sx + F.SPIT_SPEED * 0.1 * j * z, floor_y - h1 * z
            d.ellipse([X - rg * z, Y - rg * z, X + rg * z, Y + rg * z], fill=(176, 255, 96, 255), outline=(12, 50, 14, 255), width=2)
        d.line([sx + F.SPIT_RANGE * z, floor_y - h1 * z - rg * z - 16, sx + F.SPIT_RANGE * z, floor_y - h1 * z + rg * z + 16], fill=S1.DIM, width=2)
        d.text((sx + F.SPIT_RANGE * z - 112, floor_y - h1 * z - rg * z - 34), '360 px: gone', font=S1.F_R(11), fill=S1.DIM)
        im.alpha_composite(S1.up(joe, z), (int(jx - joe.width * z / 2), int(floor_y - joe.height * z)))
        d.rectangle([jx + 130 * z, floor_y - F.HEAD_CROUCH * z, jx + 160 * z, floor_y], outline=(226, 220, 206, 255), width=2)
        d.text((jx - 40, floor_y + 6), 'JOE standing (80 px)', font=S1.F_B(12), fill=S1.INK)
        d.text((jx + 124 * z, floor_y + 6), 'crouching', font=S1.F_B(12), fill=S1.INK)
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
    items = [('JOE', joe, 0, False), ('THE SERVANT', S1.frame('standard', 'Idle', 0), 0, False), ('THE BLOATED', S1.frame('crawler', 'Idle', 0), 0, False),
             ('THE DEEP', S1.frame('big', 'Idle', 0), 0, False), ('THE STRETCHED', S1.frame('longarm', 'Idle', 0), 0, False),
             ('SPITTER now', S1.frame('spitter', 'Idle', 0), 0, False), ('THE SEAM', S1.frame('flyer', 'Idle', 0), 30, False)]
    with armed(True):
        F.VINES[0] = False                                                                           # the wall vines are scenery: the cast shows the creature
        try:
            for (p, lab) in ((BIG, 'THE BULB'), (SMALL, 'THE POD')):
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


TAIL = 14                                                                                          # the big plant's idle frames after the strike: its heaps stay for the first of them, then fade so the loop can restart


def sequence(p):
    """One loop: 12 of idle (asleep, breathing), 12 of alert / walking (still ivory), then the attack - wind up (the colour floods in), hold, strike, the globs in flight and landing, the bud closing and the
    colour draining - and a breath of idle (for the big plant, long enough to see the heaps it left, which then fade only so that the loop can restart: how long they stay in the game is open)."""
    (nm, fn, key, k, wd, ht) = p
    fr = []
    with armed(True):
        for i in range(12):
            fr.append(F.render_f(fn, key, k, None, False, 0.0, i / 2.0, wd, ht))
        for i in range(12):
            fr.append(F.render_f(fn, key, k, None, True, i / 12.0, 1, wd, ht))
        for j, a in enumerate(A_SEQ):
            fr.append(F.render_f(fn, key, k, a, False, 0.25, 2.0 + 0.5 * j, wd, ht, (j - J0) * DT if j >= J0 else None))
        big = p is BIG
        for i in range(TAIL if big else 4):
            t_fl = (len(A_SEQ) - J0 + i) * DT if big else None
            fade = 1.0 if i < TAIL - 6 else max(0.0, 1.0 - (i - (TAIL - 7)) / 6.0)
            fr.append(F.render_f(fn, key, k, None, False, 0.0, i / 2.0, wd, ht, t_fl, None, fade))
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

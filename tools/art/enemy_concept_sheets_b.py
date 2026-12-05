#!/usr/bin/env python3
"""The concept sheets, part 2 (see enemy_concepts_b.py): the flyer's three options, what each leaves behind when it dies, the Gullet's round two (the rejected bloom and the two new ones),
and the cast at one scale with them in it.

    python3 tools/art/enemy_concept_sheets_b.py OUT_DIR     ->  concept_flyer2.png, concept_flyer2_death.png, concept_gullet2.png, concept_cast2.png
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import enemy_concept_sheets as S1
import enemy_concepts as X
import enemy_concepts_b as XB
import enemy_concepts_c as XC
from PIL import Image, ImageDraw

HAZARD = {
    'seam': "It drops, and the rift tears open to its full length where it died: a slash of coloured light with lightning crackling along it that hangs in the air for about six seconds and hurts whatever stands in it. It thins and breaks up before it closes - that is the tell.",
}


def pose_cells(fn, key, k, wd, ht):
    return [XB.render_f(fn, key, k, atk, walking, ph, fr, wd, ht) for (_, atk, walking, ph, fr) in X.POSES]


def idle_size(cells):
    b = S1.bbox(cells[0])
    return (b[2] - b[0], b[3] - b[1])


def strip_sheet(title, rows, z, out_path, footer, labels):
    """rows: [(label, note, cells)] with any number of cells: one sheet, a row per option, a column per step."""
    PAD, LAB, HEADH = 10, 250, 58
    ub = S1.union([S1.bbox(c) for _, _, cells in rows for c in cells])
    cut = [(lab, note, [S1.up(c.crop(ub), z) for c in cells]) for lab, note, cells in rows]
    cw, chh = cut[0][2][0].size
    ncol = len(cut[0][2])
    W = LAB + ncol * (cw + PAD) + PAD
    foot_lines = S1.wrap(ImageDraw.Draw(Image.new('RGBA', (1, 1))), footer, S1.F_R(12), W - 28)
    rowh = chh + PAD * 2 + 6
    H = HEADH + rowh * len(cut) + 18 + 16 * len(foot_lines)
    out = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 10), title, font=S1.F_B(22), fill=S1.HEAD)
    for j in range(ncol):
        d.text((LAB + PAD + j * (cw + PAD) + 4, 36), labels[j], font=S1.F_R(13), fill=S1.DIM)
    y = HEADH
    for lab, note, cells in cut:
        d.rectangle([0, y + rowh - 3, W, y + rowh - 1], fill=S1.FLOORC)
        d.text((14, y + 12), lab, font=S1.F_B(17), fill=S1.INK)
        ty = y + 40
        for ln in S1.wrap(d, note, S1.F_R(12), LAB - 28):
            d.text((14, ty), ln, font=S1.F_R(12), fill=S1.DIM)
            ty += 15
        for j, c in enumerate(cells):
            out.alpha_composite(c, (LAB + PAD + j * (cw + PAD), y + PAD + 3))
        y += rowh
    for i, ln in enumerate(foot_lines):
        d.text((14, HEADH + rowh * len(cut) + 8 + 16 * i), ln, font=S1.F_R(12), fill=S1.DIM)
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


def roster2(out_path, z=2):
    """The cast as it stands, with the Seam hanging at head height and the three reptiles on the floor beside it."""
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    items = [('JOE', joe, 0), ('STANDARD', S1.frame('standard', 'Idle', 0), 0), ('CRAWLER', S1.frame('crawler', 'Idle', 0), 0), ('THE DEEP', S1.frame('big', 'Idle', 0), 0),
             ('STRETCHED', S1.frame('longarm', 'Idle', 0), 0), ('SPITTER now', S1.frame('spitter', 'Idle', 0), 0), ('FLYER now', S1.frame('flyer', 'Idle', 0), 30)]
    nm, fn, key, k, wd, ht = XB.FLYER2[0]
    items.append(('THE SEAM', XB.render_f(fn, key, k, None, False, 0.0, 1, wd, ht), 30))
    for (nm, fn, key, k, wd, ht), tag in zip(XC.SPIT3, ('A  BASILISK', 'B  FRILL', 'C  GILA')):
        items.append((tag, XC.render_c(fn, key, k, None, False, 0.0, 1, wd, ht), 0))
    cut = []
    for name, im, lift in items:
        bb = S1.bbox(im)
        cut.append((name, S1.up(im.crop(bb), z), lift * z // 1, name.split()[0] in ('A', 'B', 'C', 'THE') and name != 'THE DEEP' or name in ('FLYER now',)))
    GAP, PAD, LABH = 24, 16, 40
    meter = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
    # a slot is as wide as the wider of the sprite and its label, so a narrow sprite (the Seam) never runs its label into the next one
    slot = [max(c.width, int(meter.textlength(name, font=S1.F_B(13)))) for name, c, _, _ in cut]
    W = sum(slot) + GAP * len(cut) + PAD * 2
    H = 70 + max(c.height + l for _, c, l, _ in cut) + LABH
    out = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 12), 'THE CAST AS IT STANDS, with the Seam hung at head height and the three reptiles on the floor  -  one scale (x%d), feet on one floor line, Joe for size' % z, font=S1.F_B(17), fill=S1.HEAD)
    base = H - LABH
    d.rectangle([0, base, W, base + 2], fill=S1.FLOORC)
    x = PAD
    for (name, c, lift, new), sw in zip(cut, slot):
        out.alpha_composite(c, (x, base - c.height - lift))
        d.text((x, base + 8), name, font=S1.F_B(13), fill=S1.HEAD if new else S1.INK)
        x += sw + GAP
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


def reptile_sheet(out):
    """THE SPITTER, round three (the owner: "our theme can be more reptilian"): the shipped spitter against three reptiles."""
    rows, sizes = [], {}
    notes = {
        'basilisk': 'a long, low olive lizard on four splayed legs, a rust crest down its back, a pale pouch under its chin that swells and glows with the acid. It braces and lifts its head to fill, then throws it forward.',
        'frill': 'a hunched, upright thing on two thick legs with a long tail to balance it and a fan of skin behind the head: a dull ruff at rest, flared and lit green from inside when it rears to spit.',
        'gila': 'a squat, wide, armoured brute in the warning colours of a beaded lizard: black with orange beads, a ringed tail, the jaw swollen into a gland with the acid showing through. Slow and heavy.',
    }
    labels = {'basilisk': 'A   THE BASILISK', 'frill': 'B   THE FRILL', 'gila': 'C   THE GILA'}
    for (nm, fn, key, k, wd, ht) in XC.SPIT3:
        cells = pose_cells_c(fn, key, k, wd, ht)
        sizes[key] = idle_size(cells)
        rows.append((labels[key], notes[key], cells))
    shipped = S1.shipped_cells('spitter')
    ss = idle_size(shipped)
    foot = ('NOW is the shipped spitter (with its own lunge and squash in the attack frames); the options are the drawn poses only. Unlit, one zoom (x2), so sizes are true to each other. Idle size in pixels (width x height; Joe is 80 tall): '
            'shipped %d x %d, A %d x %d, B %d x %d, C %d x %d - all three are longer or lower than the old one, and the collision capsule would have to change with them. Drawn from your note ("our theme can be more reptilian") and '
            'the round-50t rules (no column with a cap, a head that is a head, no pink, the spit lobbed from an open jaw, nothing between the legs): these are animals, not people with an organ - the tell is the same in all three, '
            'a light under the skin that swells before it spits (the throat, the frill, the jaw). The Lantern, the Pouch and the Bloom are gone; their code stays in enemy_concepts_b.py. A is the plain reptile, with the least "body horror" '
            'in it: say how far to push it.' % ((ss[0], ss[1]) + sizes['basilisk'] + sizes['frill'] + sizes['gila']))
    S1.section('SPITTER  -  round three (the theme: reptilian)', [('NOW', 'the shipped one: a spiked ball on spider legs with a hose for a mouth.', shipped)] + rows, 2, os.path.join(out, 'concept_spitter3.png'), foot)


def pose_cells_c(fn, key, k, wd, ht):
    return [XC.render_c(fn, key, k, atk, walking, ph, fr, wd, ht) for (_, atk, walking, ph, fr) in X.POSES]


def seam_sheets(out):
    """THE SEAM, round two: the four poses against the shipped flyer, the opening as it comes at you (with six idle flickers under it), and what it leaves behind when it dies."""
    key, fn, k, wd, ht = 'seam', XB.seam, XB.FLYER2[0][3], XB.FLYER2[0][4], XB.FLYER2[0][5]
    cells = pose_cells(fn, key, k, wd, ht)
    shipped = S1.shipped_cells('flyer')
    ss, ms = idle_size(shipped), idle_size(cells)
    foot = ('NOW is the shipped flyer (with its own small lunge and squash in the attack frames); the Seam is the drawn poses only. Unlit, one zoom (x3), so sizes are true to each other. Idle size in pixels: shipped %d x %d, '
            'the Seam %d x %d (Joe is 80 tall; the rings and lightning of the strike reach well beyond that). Drawn from your notes: nothing flies round it any more; it is a black body (it takes no light) with the rift down the MIDDLE of it, '
            'and the light is the monster - closed, a hairline of colour with a bolt flickering off it now and then; near the player the body splits along the rift (the halves swing apart, so it gets WIDER), what is inside is bright and '
            'changes colour (ice, violet, mint, white-hot down the spine), lightning crosses the gap and leaves it, and the rings are the shriek. The string it hung from is gone (it read as a balloon): the point gathers a drop of light and lets it fall. '
            'The light is drawn on top of the body, not shaded into it: it is the part the game would light the room with.' % ((ss[0], ss[1]) + ms))
    S1.section('FLYER  -  THE SEAM, round two (the theme: a boundary that has failed)', [
        ('NOW', 'the shipped one: a fur ball that coils, then screams.', shipped),
        ('THE SEAM', 'a black drop with a rift down its middle. Closed it is a hairline of colour that crackles; at the player it splits, shows somewhere bright, throws lightning and shrieks.', cells),
    ], 3, os.path.join(out, 'concept_seam.png'), foot)
    steps = [(None, 'closed'), (-0.35, 'it sees you'), (-0.7, 'parting'), (-1.0, 'wide'), (0.7, 'splitting'), (1.0, 'the shriek')]
    opening = [XB.render_f(fn, key, k, atk, False, 0.25, 4 if atk is None else (4 if atk < 0 else 5), wd, ht) for atk, _ in steps]
    flick = [XB.render_f(fn, key, k, None, False, 0.0, f, wd, ht) for f in range(1, 7)]
    strip_sheet('FLYER  -  THE SEAM: how it opens as it comes at you, and how it crackles while it is closed', [
        ('AS IT COMES AT YOU', 'the attack, six steps: the wind-up is the rift starting to part, the strike is the shriek. The colour of the light changes down the rift and from frame to frame.', opening),
        ('CLOSED, CRACKLING', 'six idle frames: the same body; only the light moves (the hue, the flicker of the hairline, the bolts that jump off it and the drop at the point).', flick),
    ], 2, os.path.join(out, 'concept_seam_opening.png'),
        'Unlit, one zoom (x2). A PROPOSAL for how it would animate (nothing is built): idle and walk keep it closed; the Attack strip plays the top row. The hue cycling is the part you could not see in a still: '
        'in the game it would also cycle the light the Seam throws on the room.', [lab for _, lab in steps])
    death = [XB.render_death(XB.death_seam, 'seam', i) for i in range(6)]
    strip_sheet('FLYER  -  THE SEAM: what it leaves behind when it dies', [('THE SEAM', HAZARD['seam'], death)], 2, os.path.join(out, 'concept_seam_death.png'),
                'Six frames, unlit. A PROPOSAL for the owner to steer (nothing is built): the hazard numbers (about six seconds) are first guesses. It is telegraphed by the last frames before it hurts, and it can be avoided: step out of it. '
                'The white-out frame is where the room flashes (a light dying, not a bomb).', ('shudder', 'split + shriek', 'flash', 'burst', 'hazard', 'hazard fades'))


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else './'
    which = sys.argv[2:] or ['seam']
    os.makedirs(out, exist_ok=True)
    if 'seam' in which or 'all' in which:
        seam_sheets(out)
    if 'reptile' in which or 'all' in which:
        reptile_sheet(out)
    if 'cast' in which or 'all' in which:
        roster2(os.path.join(out, 'concept_cast3.png'))

#!/usr/bin/env python3
"""The concept sheets, part 5 (see enemy_concepts_e.py): THE TANGLE - a long-arm made of twisting cord - against the shipped long-arm, and the whole cast at one scale with them in it.

    python3 tools/art/enemy_concept_sheets_e.py OUT_DIR [tangle|cast|gif|all]   ->  concept_tangle.png, concept_tangle_cast.png, tangle_knot.gif, tangle_braid.gif

A PREVIEW ONLY: nothing the sheets show is wired into the game.  The GIFs are the point of the round: what is wanted is something that twists within itself, and a still cannot show a twist run.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import enemy_concept_sheets as S1
import enemy_concepts_e as E
from PIL import Image, ImageDraw

LABELS = {'knot': 'A   THE KNOT', 'braid': 'B   THE BRAID'}
NOTES = {
    'knot': "A HEAP of thick oxblood sinew: four fat cords coiled over each other, with a hot light in the gaps. Nothing in it is a head or a face. The coils turn and slide as it breathes and the twist runs along "
            "every cord. Three cords lift out of the heap and end in horn pincers; a fourth trails and frays. It cocks them back in three directions, then lashes all three out at three heights.",
    'braid': "ONE cable of four ivory tendons wound round a glowing heart, hunched like a drawn bow. The twist visibly runs along it and a strand lifts off now and then. The front comes apart into three "
             "pincer-tipped whips, the back into trailing ends. It coils, then stretches its whole body forward and lashes.",
}


def cells(fn, key, k, wd, ht):
    return E.poses(fn, key, k, wd, ht)


def idle_size(cs):
    b = S1.bbox(cs[0])
    return (b[2] - b[0], b[3] - b[1])


def tangle_sheet(out):
    rows, sizes = [], {}
    for (nm, fn, key, k, wd, ht) in E.TANGLES:
        cs = cells(fn, key, k, wd, ht)
        sizes[key] = idle_size(cs)
        rows.append((LABELS[key], NOTES[key], cs))
    shipped = S1.shipped_cells('longarm')
    ss = idle_size(shipped)
    foot = ('NOW is the shipped long-arm, the Stretched (drawn at its own scale; its attack frames include the lean it has in the game); the options are the drawn poses only. Unlit, one zoom (x2), so sizes are true to each other. '
            'Idle size in pixels (width x height; Joe is 80 tall): shipped %d x %d, A %d x %d, B %d x %d - and in the strike A reaches about %d px and B about %d px from its body, so the collision shape and the hurt zone would both change. '
            'Drawn from your note (the Mimics of Edge of Tomorrow, the sinew of Erebus; "no eyes, no mouth, just something that twists within itself and has no real distinct form but juts out these pincers that cause damage from far away"): '
            'no head, no face, no limbs in the usual sense - the whole body is cord. I have drawn it as the LONG-ARM (the strike is the point: three cords lashing out, pincers at the tips); if you meant the SPITTER, the same body '
            'would throw its spit from between the pincers - say so. The orange is a light in the body (in the game, a small lamp like the Seam\'s, so it would show itself in a dark corridor) and the sparks come off it, always single and '
            'never on the body. Nothing pink, no upright tube, nothing with a cap; the cords leave at different heights and angles and the strike is a fan of three. The GIFs show the twist run and the attack. '
            'Colours, the cord count, the size and which of the two (or a cross: the Braid\'s body with the Knot\'s coils) are all open.'
            % ((ss[0], ss[1]) + sizes['knot'] + sizes['braid'] + (reach('knot'), reach('braid'))))
    S1.section('LONG-ARM  -  the Tangle (cords that twist, pincers that reach)', [('NOW', 'the Stretched: a person gone wrong, long arms and a long neck.', shipped)] + rows, 2,
               os.path.join(out, 'concept_tangle.png'), foot)


def reach(key):
    """How far the strike's pincers are from the middle of the body, in pixels."""
    for (nm, fn, k_, k, wd, ht) in E.TANGLES:
        if k_ == key:
            im = E.render_e(fn, key, k, 1.0, False, 0.25, 5, wd, ht)
            idle = E.render_e(fn, key, k, None, False, 0.0, 1, wd, ht)
            b, b0 = S1.bbox(im), S1.bbox(idle)
            return int(b[2] - (b0[0] + b0[2]) / 2.0)
    return 0


def cast_sheet(out_path, z=2):
    """The cast as it stands (the Seam is the shipped flyer, the Stretched the shipped long-arm) with the two new cord creatures on the end."""
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    items = [('JOE', joe, 0, False), ('THE SERVANT', S1.frame('standard', 'Idle', 0), 0, False), ('THE BLOATED', S1.frame('crawler', 'Idle', 0), 0, False),
             ('THE DEEP', S1.frame('big', 'Idle', 0), 0, False), ('THE STRETCHED', S1.frame('longarm', 'Idle', 0), 0, False),
             ('SPITTER now', S1.frame('spitter', 'Idle', 0), 0, False), ('THE SEAM', S1.frame('flyer', 'Idle', 0), 30, False)]
    for (nm, fn, key, k, wd, ht) in E.TANGLES:
        items.append((LABELS[key], E.render_e(fn, key, k, None, False, 0.0, 1, wd, ht), 0, True))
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
    d.text((14, 12), 'THE CAST AS IT STANDS, with the two cord creatures on the end  -  one scale (x%d), feet on one floor line, Joe for size' % z, font=S1.F_B(17), fill=S1.HEAD)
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
def sequence(fn, key, k, wd, ht):
    """The frames of one loop: 12 of idle (the twist runs once round), 12 of the walk, then the attack - wind up (cocked back), hold, strike, hold, recover - and a breath of idle."""
    fr = []
    for i in range(12):
        fr.append(E.render_e(fn, key, k, None, False, 0.0, i / 2.0, wd, ht))
    for i in range(12):
        fr.append(E.render_e(fn, key, k, None, True, i / 12.0, 1, wd, ht))
    a_seq = [-0.001, -0.2, -0.4, -0.6, -0.8, -1.0, -1.0, -1.0, 0.45, 1.0, 1.0, 1.0, 0.8, 0.5, 0.2, -0.001]
    for j, a in enumerate(a_seq):
        fr.append(E.render_e(fn, key, k, a, False, 0.25, 2.0 + 0.5 * j, wd, ht))
    for i in range(4):
        fr.append(E.render_e(fn, key, k, None, False, 0.0, i / 2.0, wd, ht))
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
    if 'tangle' in which or 'all' in which:
        tangle_sheet(out)
    if 'cast' in which or 'all' in which:
        cast_sheet(os.path.join(out, 'concept_tangle_cast.png'))
    if 'gif' in which or 'all' in which:
        for (nm, fn, key, k, wd, ht) in E.TANGLES:
            save_gif(sequence(fn, key, k, wd, ht), os.path.join(out, 'tangle_%s.gif' % key))

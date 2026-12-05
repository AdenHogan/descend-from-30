#!/usr/bin/env python3
"""The concept sheets, part 7 (see enemy_concepts_g.py): THE CHIMERA (the owner's name for it) - the Knot and the Braid, the two cord creatures of round 50w, made one - against them and the shipped long-arm.

    python3 tools/art/enemy_concept_sheets_g.py OUT_DIR [board|attack|cast|gif|all]   ->  concept_tangle_c.png, concept_tangle_c_attack.png, concept_tangle_c_cast.png, tangle_cross.gif

A PREVIEW ONLY: nothing the sheets show is wired into the game.  The attack strip and the GIF are the point of the round: what was asked for is an ORDER (a red tendril strikes first, then a white), and a still
pose cannot show an order.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import enemy_concept_sheets as S1
import enemy_concept_sheets_e as SE
import enemy_concepts_e as E
import enemy_concepts_g as G
from PIL import Image, ImageDraw

LABEL_C = 'C   THE CHIMERA'
COLS = ('idle', 'walk', 'wind-up', 'strike   (C: the RED lash)', '(C: then the WHITE lash)')
NOTE_C = ("THE CHIMERA is the owner's name for the Knot and the Braid made one. The Knot's HEAP of fat oxblood coils with the Braid's ivory CABLE growing out of the middle of it (its strands wound round the same hot heart, a near coil lying over its base). NO CLAWS: every cord thins to a plain "
          "whip-point. Two lashes in order: both are cocked back for the wind-up, the RED tendril snaps out low and straight, and while it draws back the WHITE cable stretches forward and its longest whip comes over the top in an arc "
          "(the two shorter white ones trail behind it).")


def section_n(title, rows, z, out_path, footer):
    """`S1.section` for any number of poses (it assumes four): rows [(label, note, cells)] -> one sheet, a row per creature, a column per pose; a row with fewer cells leaves its last columns empty."""
    PAD, LAB, HEADH = 14, 250, 58
    n = max(len(r[2]) for r in rows)
    cut = [(lab, note, S1.cropped(cells, z)) for lab, note, cells in rows]
    colw = [max([r[2][i].width for r in cut if i < len(r[2])] or [0]) + PAD * 2 for i in range(n)]
    meter = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
    rowh = [max(max(c.height for c in r[2]) + PAD * 2 + 6, 40 + 17 * len(S1.wrap(meter, r[1], S1.F_R(13), LAB - 28)) + 16) for r in cut]
    W = LAB + sum(colw) + 6
    foot_lines = S1.wrap(meter, footer, S1.F_R(12), W - 28)
    H = HEADH + sum(rowh) + 18 + 16 * len(foot_lines)
    out = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 10), title, font=S1.F_B(22), fill=S1.HEAD)
    x = LAB
    for i, w in enumerate(colw):
        d.text((x + 10, 36), COLS[i], font=S1.F_R(14), fill=S1.DIM)
        x += w
    y = HEADH
    for (lab, note, cells), h in zip(cut, rowh):
        d.rectangle([0, y + h - 3, W, y + h - 1], fill=S1.FLOORC)
        d.rectangle([0, y, W, y], fill=S1.FLOORC)
        d.text((14, y + 12), lab, font=S1.F_B(17), fill=S1.HEAD if lab == LABEL_C else S1.INK)
        ty = y + 40
        for ln in S1.wrap(d, note, S1.F_R(13), LAB - 28):
            d.text((14, ty), ln, font=S1.F_R(13), fill=S1.DIM)
            ty += 17
        x = LAB
        for i, w in enumerate(colw):
            if i < len(cells):
                c = cells[i]
                out.alpha_composite(c, (x + (w - c.width) // 2, y + h - 8 - c.height))
            x += w
        y += h
    for i, ln in enumerate(foot_lines):
        d.text((14, HEADH + sum(rowh) + 8 + 16 * i), ln, font=S1.F_R(12), fill=S1.DIM)
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


def size_of(im):
    b = S1.bbox(im)
    return (b[2] - b[0], b[3] - b[1])


def reach_at(a):
    """How far the lash is from the middle of the body, in pixels (the idle pose's middle)."""
    name, fn, key, k, wd, ht = G.CROSS
    idle = S1.bbox(E.render_e(fn, key, k, None, False, 0.0, 1, wd, ht))
    lash = S1.bbox(E.render_e(fn, key, k, a, False, 0.25, 5, wd, ht))
    return int(lash[2] - (idle[0] + idle[2]) / 2.0)


def board(out):
    name, fn, key, k, wd, ht = G.CROSS
    shipped = S1.shipped_cells('longarm')
    rows = [('NOW', 'the Stretched you have now.', shipped)]
    sizes = {'now': size_of(shipped[0])}
    for (nm, f_, k_, kk, w_, h_) in E.TANGLES:
        cs = E.poses(f_, k_, kk, w_, h_)
        rows.append((SE.LABELS[k_], SE.NOTES[k_], cs))
        sizes[k_] = size_of(cs[0])
    cs_c = G.poses()
    rows.append((LABEL_C, NOTE_C, cs_c))
    sizes['c'] = size_of(cs_c[0])
    foot = ('One zoom (x2), unlit, so sizes are true to each other; the NOW row is drawn at its own scale and its attack frames include the lean it has in the game, the options are the drawn poses only. '
            'Idle size in pixels (width x height; Joe is 80 tall): the Stretched %d x %d, A %d x %d, B %d x %d, C %d x %d. In C the red lash reaches about %d px from the middle of the body and the white about %d px '
            '(A reached ~119, B ~155, the Stretched 69), so the collision shape and the hurt zone would both change, and the two lashes are two separate hits. '
            'Drawn from your note ("combine knot and braid. Remove the claws, make a red tendril strike first, then a white"): the Knot is the red heap and its tendrils, the Braid is the white cable and its whips; no pincer anywhere; '
            'no head, eye or mouth; nothing pink (oxblood and ivory); the orange is a light in the body (in the game, a small lamp like the Seam\'s) and the sparks are single and never on the body. '
            'The red lash is LOW and STRAIGHT, the white one comes OVER THE TOP: two heights, so a player has two different things to dodge. '
            'Open: the colours, the size and reach, whether the white should be the only whip that strikes (as drawn) or all three, and how long the gap between the two lashes is (no timing is set: the GIF just plays 90 ms a frame).'
            % ((sizes['now'][0], sizes['now'][1]) + sizes['knot'] + sizes['braid'] + sizes['c'] + (reach_at(G.A_RED), reach_at(G.A_WHITE))))
    section_n('LONG-ARM  -  A the Knot, B the Braid, and C THE CHIMERA: the two made one', rows, 2, os.path.join(out, 'concept_tangle_c.png'), foot)


def cast_sheet(out_path, z=2):
    """The cast as it stands (the Seam is the shipped flyer, the Stretched the shipped long-arm) with the three cord creatures on the end: A, B and C."""
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    items = [('JOE', joe, 0, False), ('THE SERVANT', S1.frame('standard', 'Idle', 0), 0, False), ('THE BLOATED', S1.frame('crawler', 'Idle', 0), 0, False),
             ('THE DEEP', S1.frame('big', 'Idle', 0), 0, False), ('THE STRETCHED', S1.frame('longarm', 'Idle', 0), 0, False),
             ('SPITTER now', S1.frame('spitter', 'Idle', 0), 0, False), ('THE SEAM', S1.frame('flyer', 'Idle', 0), 30, False)]
    for (nm, fn, key, k, wd, ht) in E.TANGLES + [G.CROSS]:
        items.append((LABEL_C if key == 'cross' else SE.LABELS[key], E.render_e(fn, key, k, None, False, 0.0, 1, wd, ht), 0, True))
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
    d.text((14, 12), 'THE CAST AS IT STANDS, with the three cord creatures on the end  -  one scale (x%d), feet on one floor line, Joe for size' % z, font=S1.F_B(17), fill=S1.HEAD)
    base = H - LABH
    d.rectangle([0, base, W, base + 2], fill=S1.FLOORC)
    x = PAD
    for (name, c, lift, new), sw in zip(cut, slot):
        out.alpha_composite(c, (x, base - c.height - lift))
        d.text((x, base + 8), name, font=S1.F_B(13), fill=S1.HEAD if new else S1.INK)
        x += sw + GAP
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


# ------------------------------------------------------------------------------------------------------------------------------------------------ the attack, in order
ORDER = ((G.A_WIND, '1  both cocked'), (0.12, '2  RED snaps out'), (G.A_RED, '3  RED at full reach'), (0.85, '4  RED draws back'), (1.15, '5  WHITE rises'),
         (G.A_WHITE, '6  WHITE at full reach'), (1.85, '7  WHITE draws back'), (2.20, '8  settling'), (None, '9  at rest'))


def attack_strip(out_path, z=2):
    """The nine moments of the attack, in order, in one picture: this is what `RED first, then WHITE` looks like."""
    name, fn, key, k, wd, ht = G.CROSS
    frames = [(label, E.render_e(fn, key, k, a, False, 0.25, 5 if a is not None else 1, wd, ht)) for a, label in ORDER]
    ub = S1.union([S1.bbox(f) for _, f in frames])
    ub = (max(0, ub[0] - 4), max(0, ub[1] - 4), min(frames[0][1].width, ub[2] + 4), min(frames[0][1].height, ub[3] + 4))
    cell = [(label, S1.up(f.crop(ub), z)) for label, f in frames]
    cw, ch = cell[0][1].size
    COLS_, PAD, LABH = 3, 12, 30
    rows_ = (len(cell) + COLS_ - 1) // COLS_
    W = COLS_ * (cw + PAD) + PAD
    H = 54 + rows_ * (ch + LABH + PAD) + 34
    out = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 10), 'THE ATTACK IN ORDER  -  THE CHIMERA: a RED tendril first, then a WHITE one', font=S1.F_B(20), fill=S1.HEAD)
    for i, (label, im) in enumerate(cell):
        x = PAD + (i % COLS_) * (cw + PAD)
        y = 54 + (i // COLS_) * (ch + LABH + PAD)
        d.rectangle([x, y + ch - 3, x + cw, y + ch], fill=S1.FLOORC)
        out.alpha_composite(im, (x, y))
        d.text((x + 4, y + ch + 6), label, font=S1.F_B(15), fill=S1.INK)
    d.text((14, H - 26), 'The red lash is the quick one (frames 2 to 3); the white one starts while the red is still coming back (frames 4 to 5). No timing is set: the GIF plays 90 ms a frame. Unlit, x%d.' % z, font=S1.F_R(12), fill=S1.DIM)
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


# ------------------------------------------------------------------------------------------------------------------------------------------------ the GIF
A_SEQ = [-0.001, -0.2, -0.4, -0.6, -0.8, -1.0, -1.0, -1.0, 0.12, 0.30, 0.45, 0.60, 0.80, 0.95, 1.10, 1.25, 1.40, 1.55, 1.75, 1.95, 2.15, 2.40]


def sequence():
    """12 frames of idle (the twist runs once round), 12 of the walk, then the attack - the wind-up, the red lash, the white one - and a breath of idle."""
    name, fn, key, k, wd, ht = G.CROSS
    fr = []
    for i in range(12):
        fr.append(E.render_e(fn, key, k, None, False, 0.0, i / 2.0, wd, ht))
    for i in range(12):
        fr.append(E.render_e(fn, key, k, None, True, i / 12.0, 1, wd, ht))
    for j, a in enumerate(A_SEQ):
        fr.append(E.render_e(fn, key, k, a, False, 0.25, 2.0 + 0.5 * j, wd, ht))
    for i in range(4):
        fr.append(E.render_e(fn, key, k, None, False, 0.0, i / 2.0, wd, ht))
    return fr


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else './'
    which = sys.argv[2:] or ['all']
    os.makedirs(out, exist_ok=True)
    if 'board' in which or 'all' in which:
        board(out)
    if 'attack' in which or 'all' in which:
        attack_strip(os.path.join(out, 'concept_tangle_c_attack.png'))
    if 'cast' in which or 'all' in which:
        cast_sheet(os.path.join(out, 'concept_tangle_c_cast.png'))
    if 'gif' in which or 'all' in which:
        SE.save_gif(sequence(), os.path.join(out, 'tangle_cross.gif'))

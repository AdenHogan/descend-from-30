#!/usr/bin/env python3
"""The concept sheets for the three weak enemies (see enemy_concepts.py): per enemy, the shipped one / option A / option B in four poses; the whole cast at one scale with Joe; the silhouettes.
    python3 tools/art/enemy_concept_sheets.py OUT_DIR"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import enemy_concepts as X
from PIL import Image, ImageDraw, ImageFont

R = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')) + os.sep
META = json.load(open(R + 'assets/monsters/monsters.json'))
BOLD = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
REG = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
OUT = './'


def frame(kind, anim, i):
    """One cell of a shipped monster's strip (assets/monsters/<kind>/<anim>.png)."""
    cw, ch = META[kind]['cell']
    im = Image.open(R + 'assets/monsters/%s/%s.png' % (kind, anim)).convert('RGBA')
    return im.crop((i * cw, 0, (i + 1) * cw, ch))


def bbox(im):
    return im.getchannel('A').point(lambda p: 255 if p > 8 else 0).getbbox()


def union(boxes):
    boxes = [b for b in boxes if b]
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def _font(path, n):
    try:
        return ImageFont.truetype(path, n)
    except OSError:
        return ImageFont.load_default()


WALL = (88, 80, 78, 255)
FLOORC = (62, 56, 56, 255)
INK = (240, 236, 226, 255)
DIM = (206, 200, 190, 255)
HEAD = (255, 224, 120, 255)
F_B = lambda n: _font(BOLD, n)
F_R = lambda n: _font(REG, n)
POSE_LABELS = ('idle', 'walk', 'wind-up', 'strike')


def concept(name_prefix):
    return [c for c in X.CONCEPTS if c[0].startswith(name_prefix)][0]


def shipped_cells(kind):
    return [frame(kind, 'Idle', 0), frame(kind, 'Walk', 3), frame(kind, 'Attack', 2), frame(kind, 'Attack', 4)]


def concept_cells(prefix):
    name, fn, key, k, wd = concept(prefix)
    return [X.render(fn, key, k, atk, walking, ph, fr, wd) for (_, atk, walking, ph, fr) in X.POSES]


def cropped(cells, z):
    ub = union([bbox(c) for c in cells])
    return [up(c.crop(ub), z) for c in cells]


def wrap(d, text, font, width):
    words, lines, cur = text.split(), [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if d.textlength(t, font=font) <= width:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def section(title, rows, z, out_path, footer):
    """rows: [(label, note, cells)] -> one sheet, a row per option, a column per pose."""
    PAD, LAB, HEADH = 14, 250, 58
    cut = [(lab, note, cropped(cells, z)) for lab, note, cells in rows]
    colw = [max(r[2][i].width for r in cut) + PAD * 2 for i in range(4)]
    dd_ = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
    rowh = [max(max(c.height for c in r[2]) + PAD * 2 + 6, 40 + 17 * len(wrap(dd_, r[1], F_R(13), LAB - 28)) + 16) for r in cut]       # (a row is at least as tall as its own note)
    W = LAB + sum(colw) + 6
    foot_lines = wrap(dd_, footer, F_R(12), W - 28)
    H = HEADH + sum(rowh) + 18 + 16 * len(foot_lines)
    out = Image.new('RGBA', (W, H), WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 10), title, font=F_B(22), fill=HEAD)
    x = LAB
    for i, w in enumerate(colw):
        d.text((x + 10, 36), POSE_LABELS[i], font=F_R(14), fill=DIM)
        x += w
    y = HEADH
    for (lab, note, cells), h in zip(cut, rowh):
        d.rectangle([0, y + h - 3, W, y + h - 1], fill=FLOORC)
        d.rectangle([0, y, W, y], fill=FLOORC)
        d.text((14, y + 12), lab, font=F_B(17), fill=INK)
        ty = y + 40
        for ln in wrap(d, note, F_R(13), LAB - 28):
            d.text((14, ty), ln, font=F_R(13), fill=DIM)
            ty += 17
        x = LAB
        for c, w in zip(cells, colw):
            out.alpha_composite(c, (x + (w - c.width) // 2, y + h - 8 - c.height))
            x += w
        y += h
    for i, ln in enumerate(foot_lines):
        d.text((14, HEADH + sum(rowh) + 8 + 16 * i), ln, font=F_R(12), fill=DIM)
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


def idle_of(kind=None, prefix=None):
    return shipped_cells(kind)[0] if kind else concept_cells(prefix)[0]


def roster(out_path, z=2):
    joe = Image.open(R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    keep = [('JOE', joe), ('STANDARD', frame('standard', 'Idle', 0)), ('CRAWLER', frame('crawler', 'Idle', 0)), ('THE DEEP', frame('big', 'Idle', 0))]
    rows = [
        ('NOW', 'as shipped', [('FLYER', frame('flyer', 'Idle', 0)), ('SPITTER', frame('spitter', 'Idle', 0)), ('STRETCHED (now)', frame('longarm', 'Idle', 0))]),
        ('OPTION A', 'Swarm / Gullet / One Arm', [('SWARM', idle_of(prefix='FLYER A')), ('GULLET', idle_of(prefix='SPITTER A')), ('ONE ARM', idle_of(prefix='LONGARM A'))]),
        ('OPTION B', 'Leech / Swallowed / Stretched', [('LEECH', idle_of(prefix='FLYER B')), ('SWALLOWED', idle_of(prefix='SPITTER B')), ('STRETCHED', idle_of(prefix='LONGARM B'))]),
    ]
    GAP, LABW, PAD = 26, 214, 14
    lines = []
    for lab, sub, tail in rows:
        items = keep + tail
        cut = []
        for name, im in items:
            bb = bbox(im)
            cut.append((name, up(im.crop((bb[0], bb[1], bb[2], bb[3])), z), name in [t[0] for t in tail]))
        lines.append((lab, sub, cut))
    W = LABW + max(sum(c.width for _, c, _ in cut) + GAP * len(cut) for _, _, cut in lines) + PAD
    LH = max(c.height for _, _, cut in lines for _, c, _ in cut) + 70
    H = 50 + LH * len(lines) + 30
    out = Image.new('RGBA', (W, H), WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 12), 'THE WHOLE CAST, side by side - one scale (x%d), feet on one floor line, Joe for size' % z, font=F_B(20), fill=HEAD)
    y = 50
    for lab, sub, cut in lines:
        base = y + LH - 40
        d.rectangle([0, base, W, base + 2], fill=FLOORC)
        d.text((14, base - 60), lab, font=F_B(18), fill=INK)
        d.text((14, base - 36), sub, font=F_R(12), fill=DIM)
        x = LABW
        for name, c, is_new in cut:
            out.alpha_composite(c, (x, base - c.height))
            d.text((x, base + 8), name, font=F_B(13), fill=HEAD if is_new else INK)
            x += c.width + GAP
        y += LH
    d.text((14, H - 22), 'the keepers (Joe, standard, crawler, the Deep) are the shipped art; only the last three on each line change', font=F_R(12), fill=DIM)
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


def silhouettes(out_path, z=2):
    items = [('STANDARD', frame('standard', 'Idle', 0)), ('CRAWLER', frame('crawler', 'Idle', 0)), ('THE DEEP', frame('big', 'Idle', 0)),
             ('FLYER now', frame('flyer', 'Idle', 0)), ('SPITTER now', frame('spitter', 'Idle', 0)), ('STRETCHED (now)', frame('longarm', 'Idle', 0)),
             ('SWARM', idle_of(prefix='FLYER A')), ('GULLET', idle_of(prefix='SPITTER A')), ('ONE ARM', idle_of(prefix='LONGARM A')),
             ('LEECH', idle_of(prefix='FLYER B')), ('SWALLOWED', idle_of(prefix='SPITTER B')), ('STRETCHED', idle_of(prefix='LONGARM B'))]
    cut = []
    for name, im in items:
        bb = bbox(im)
        c = im.crop(bb)
        a = c.getchannel('A').point(lambda p: 255 if p > 8 else 0)
        sil = Image.new('RGBA', c.size, (22, 20, 26, 255))
        sil.putalpha(a)
        cut.append((name, up(sil, z)))
    GAP, PAD = 30, 16
    lines = [cut[:6], cut[6:]]
    W = max(sum(c.width for _, c in ln) + GAP * len(ln) for ln in lines) + PAD * 2
    LH = max(c.height for ln in lines for _, c in ln) + 60
    H = 60 + LH * 2 + 20
    out = Image.new('RGBA', (W, H), (214, 208, 196, 255))
    d = ImageDraw.Draw(out)
    d.text((16, 10), 'SILHOUETTES - does any shape repeat?', font=F_B(18), fill=(30, 28, 34, 255))
    d.text((16, 32), 'top line: the shipped cast   |   bottom line: the six candidates (Swarm, Gullet, One Arm, Leech, Swallowed, Stretched)', font=F_R(12), fill=(70, 66, 70, 255))
    y = 60
    for ln in lines:
        base = y + LH - 36
        x = PAD
        for name, c in ln:
            out.alpha_composite(c, (x, base - c.height))
            d.text((x, base + 8), name, font=F_B(13), fill=(30, 28, 34, 255))
            x += c.width + GAP
        y += LH
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: python3 tools/art/enemy_concept_sheets.py OUT_DIR')
    OUT = os.path.join(sys.argv[1], '')
    os.makedirs(OUT, exist_ok=True)
    def foot(z, extra=''):
        return ('NOW is the shipped art (with its own small lunge and squash in the attack frames); the options are the drawn poses only. Everything is unlit, one zoom per sheet (x%d), '
                'so sizes are true to each other.' % z) + extra
    section('FLYER  -  three ways', [
        ('NOW', 'the shipped one: a fur ball that coils, then screams.', shipped_cells('flyer')),
        ('A   THE SWARM', 'a loose cloud of black flecks. For the strike it pulls itself into a screaming face, then comes apart again.', concept_cells('FLYER A')),
        ('B   THE LEECH', 'an eel-thin wet thing that swims through the air. Its front end is nothing but a ring of tiny teeth.', concept_cells('FLYER B')),
    ], 3, OUT + 'concept_flyer.png', foot(3, ' Both options are drawn a little bigger than the shipped flyer: a cloud and a face need a few more pixels to read.'))
    section('SPITTER  -  three ways', [
        ('NOW', 'the shipped one: a black furred sack on thin legs, a tube on its back.', shipped_cells('spitter')),
        ('A   THE GULLET', 'a stooped figure with a huge see-through throat. You watch the acid climb it before the spit.', concept_cells('SPITTER A')),
        ('B   THE SWALLOWED', 'a bloated glassy sack on stumpy legs. Something that used to be a person is half-dissolved inside it, still screaming.', concept_cells('SPITTER B')),
    ], 2, OUT + 'concept_spitter.png', foot(2))
    section('LONG-ARM  -  the Stretched, chosen', [
        ('NOW', 'THE STRETCHED, the shipped long-arm since round 50s: a pale, wet, hairless, baby-faced thing pulled gaunt and far too tall - a long neck, ribs under thin skin, claws that hang to the floor.', shipped_cells('longarm')),
        ('REJECTED   ONE ARM', 'short and wasted, with one enormous arm that is plainly somebody else\'s: stitched on, raw red, a spade of bone for a hand.', concept_cells('LONGARM A')),
    ], 2, OUT + 'concept_longarm.png', foot(2, ' The Stretched stands about 107 px: Joe is 80.'))
    roster(OUT + 'concept_cast.png')
    silhouettes(OUT + 'concept_silhouettes.png')

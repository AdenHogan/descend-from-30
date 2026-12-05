#!/usr/bin/env python3
"""The concept sheets, part 4 (see enemy_concepts_d.py): THE SPITTER, round four - violent, otherworldly, cruel - against the shipped one, and the whole cast at one scale with them in it.

    python3 tools/art/enemy_concept_sheets_d.py OUT_DIR [spitter4|cast|all]   ->  concept_spitter4.png, concept_cast4.png

A PREVIEW ONLY: nothing the sheets show is wired into the game.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import enemy_concept_sheets as S1
import enemy_concepts_d as D
from PIL import Image, ImageDraw

LABELS = {'grin': 'A   THE WEEPER', 'back': 'B   THE RIBJAW', 'dragger': 'C   THE DRAGGER'}
CRUEL, ALIEN, VIOLENT = 'CRUEL', 'OTHERWORLDLY', 'VIOLENT'
NOTES = {
    'grin': "%s.  A hunched, knuckle-walking thing the colour of a bruise. Its mouth is torn back past its eyes into a grin of too many small human teeth, and its own acid is eating through its face: the tear "
            "and the holes in its cheek glow, light leaks from the cracks in its skin. A second pair of small hands wring at its belly. It rears back, the jaw comes off its hinge, and it spits." % CRUEL,
    'back': "%s.  A drowned grey-blue person with NO mouth in its calm face and one human eye that never leaves you. The mouth is its CHEST: the ribs are the teeth, lit from inside, and they lock together "
            "when it is shut. It leans back, the chest opens like a jaw, and the acid is thrown out of it." % ALIEN,
    'dragger': "%s.  Half a person hauling itself along on two huge arms, the rest torn away at the waist: ribs through the flank with the acid showing between them, the spine trailing along the floor. "
               "It never shuts its mouth. It rears up on its arms, then slams down and spits." % VIOLENT,
}


def cells(fn, key, k, wd, ht):
    return D.poses(fn, key, k, wd, ht)


def idle_size(cs):
    b = S1.bbox(cs[0])
    return (b[2] - b[0], b[3] - b[1])


def spitter4_sheet(out):
    rows, sizes = [], {}
    for (nm, fn, key, k, wd, ht) in D.SPIT4:
        cs = cells(fn, key, k, wd, ht)
        sizes[key] = idle_size(cs)
        rows.append((LABELS[key], NOTES[key], cs))
    shipped = S1.shipped_cells('spitter')
    ss = idle_size(shipped)
    foot = ('NOW is the shipped spitter (with its own lunge and squash in the attack frames); the options are the drawn poses only. Unlit, one zoom (x2), so sizes are true to each other. Idle size in pixels '
            '(width x height; Joe is 80 tall): shipped %d x %d, A %d x %d, B %d x %d, C %d x %d - the ribjaw stands taller than Joe and the dragger is much longer and lower, so the collision capsule would change for both. '
            'Drawn from your note ("violent, otherworldly, and cruel"; before that "feel like silly aliens", and you liked the Deep for its teeth, the Stretched for a person gone wrong, the Seam for its light): no animal at all this time - '
            'each is a body that is wrong in one way you can read at once, and the tell is the same in all three: the green is a LIGHT inside the body that fills before it spits, so in the game it would be a small lamp on the thing '
            '(like the Seam) and a spitter in a dark corridor shows itself before it throws. The spit leaves an open jaw (or, for B, an opened chest) in a lobbed arc. Nothing hangs between the legs, nothing is a column with a cap, '
            'no pink. Colours, the faces and the wounds are all open: say which of the three to build, or which parts to cross (A\'s face on C\'s body, say).'
            % ((ss[0], ss[1]) + sizes['grin'] + sizes['back'] + sizes['dragger']))
    S1.section('SPITTER  -  round four (violent, otherworldly, cruel)', [('NOW', 'the shipped one: a spiked ball on spider legs with a hose for a mouth.', shipped)] + rows, 2,
               os.path.join(out, 'concept_spitter4.png'), foot)


def cast_sheet(out_path, z=2):
    """The cast as it stands (the Seam is the shipped flyer now, the Stretched the shipped long-arm) with the three spitter concepts on the end."""
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    items = [('JOE', joe, 0, False), ('STANDARD', S1.frame('standard', 'Idle', 0), 0, False), ('CRAWLER', S1.frame('crawler', 'Idle', 0), 0, False),
             ('THE DEEP', S1.frame('big', 'Idle', 0), 0, False), ('THE STRETCHED', S1.frame('longarm', 'Idle', 0), 0, False),
             ('SPITTER now', S1.frame('spitter', 'Idle', 0), 0, False), ('THE SEAM', S1.frame('flyer', 'Idle', 0), 30, False)]
    for (nm, fn, key, k, wd, ht) in D.SPIT4:
        items.append((LABELS[key], D.render_d(fn, key, k, None, False, 0.0, 1, wd, ht), 0, True))
    cut = []
    for name, im, lift, new in items:
        bb = S1.bbox(im)
        cut.append((name, S1.up(im.crop(bb), z), lift * z, new))
    GAP, PAD, LABH = 24, 16, 40
    meter = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
    slot = [max(c.width, int(meter.textlength(name, font=S1.F_B(13)))) for name, c, _, _ in cut]            # a slot is as wide as the wider of the sprite and its label
    W = sum(slot) + GAP * len(cut) + PAD * 2
    H = 70 + max(c.height + l for _, c, l, _ in cut) + LABH
    out = Image.new('RGBA', (W, H), S1.WALL)
    d = ImageDraw.Draw(out)
    d.text((14, 12), 'THE CAST AS IT STANDS, with the three new spitters on the end  -  one scale (x%d), feet on one floor line, Joe for size' % z, font=S1.F_B(17), fill=S1.HEAD)
    base = H - LABH
    d.rectangle([0, base, W, base + 2], fill=S1.FLOORC)
    x = PAD
    for (name, c, lift, new), sw in zip(cut, slot):
        out.alpha_composite(c, (x, base - c.height - lift))
        d.text((x, base + 8), name, font=S1.F_B(13), fill=S1.HEAD if new else S1.INK)
        x += sw + GAP
    out.convert('RGB').save(out_path)
    print(out_path, out.size)


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else './'
    which = sys.argv[2:] or ['all']
    os.makedirs(out, exist_ok=True)
    if 'spitter4' in which or 'all' in which:
        spitter4_sheet(out)
    if 'cast' in which or 'all' in which:
        cast_sheet(os.path.join(out, 'concept_cast4.png'))

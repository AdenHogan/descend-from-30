#!/usr/bin/env python3
"""THE ROSTER: one clean sheet with every enemy type on it (owner, 2026-12-05: "send a sheet with all enemy types on it now. Clean background all names and text in Arial font").

    python3 tools/art/enemy_roster_sheet.py OUT_DIR [--bg=light|grey|dark]        ->  OUT_DIR/enemy_roster.png   (the default, light; the others add the colour to the name)

One row, one scale (x2 on every sprite's own pixels, so the sizes are true to each other), feet on one invisible line, Joe at the left for size, a flat background and nothing else: each kind's name
and role are the owner's words (CLAUDE.md, Context rule 5). The Servant, the Deep, the Bloated and the Seam are the shipped art (the first frame of each Idle strip); the Chimera (wired in round 51c from this same drawing), the Pod (wired in 51d: the same) and the Bulb (wired in 51e: the same)
are the concept renderers' idle poses (the Pod and the Bulb ivory, as they are until they attack; the Bulb without the wall vines behind it, which are scenery). All seven kinds are in the game now; the sheet
is still drawn from the concept renderers for the last three, which are the very drawings the shipped strips were made from.

The text is ARIAL. The font files are Microsoft's and are NOT in the repository: put Arial.TTF and Arialbd.TTF in a folder and point ARIAL_DIR at it (or install them where the system looks:
msttcorefonts, a Mac / Windows font folder). Without them the sheet falls back to Liberation Sans and SAYS SO on the console and in the file name's report line.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import enemy_concept_sheets as S1
import enemy_concept_sheets_f as SF
import enemy_concepts_e as E
import enemy_concepts_f as F
import enemy_concepts_g as G
from PIL import Image, ImageDraw, ImageFont

Z = 2                                                  # one zoom for every sprite, nearest-neighbour
GAP, PAD, GAP_JOE = 56, 44, 96                         # between kinds, round the sheet, between Joe and the first kind
TITLE_H, FOOT_H = 104, 76
SEAM_LIFT = 30                                         # the Seam hangs above the floor line (px of its own cell; the cast sheets use the same)

ROSTER = (                                             # (name, role, which drawing): the owner's names and roles, 2026-12-05
    ('The Servant', 'Normal walker', 'standard'),
    ('The Deep', 'Large walker', 'big'),
    ('The Bloated', 'Crawler', 'crawler'),
    ('The Seam', 'Flyer', 'flyer'),
    ('The Chimera', 'Distance attacker', 'chimera'),
    ('The Pod', 'Plant walker', 'pod'),
    ('The Bulb', 'Larger plant', 'bulb'),
)
THEMES = {                                             # background, title, name, role / small print
    'grey': ((124, 124, 128), (255, 255, 255), (255, 255, 255), (232, 232, 234)),
    'light': ((240, 240, 240), (20, 20, 24), (20, 20, 24), (96, 96, 102)),
    'dark': ((40, 40, 44), (255, 255, 255), (248, 248, 248), (176, 176, 182)),
}


def _find_font(bold):
    """Arial from ARIAL_DIR or the usual places; None when it is not installed."""
    names = ('Arialbd.TTF', 'arialbd.ttf', 'Arial Bold.ttf') if bold else ('Arial.TTF', 'arial.ttf', 'Arial.ttf')
    for d in (os.environ.get('ARIAL_DIR', ''), '/usr/share/fonts/truetype/msttcorefonts', '/usr/share/fonts/truetype/arial', '/Library/Fonts',
              '/System/Library/Fonts/Supplemental', 'C:/Windows/Fonts'):
        if d:
            for n in names:
                p = os.path.join(d, n)
                if os.path.exists(p):
                    return p
    return None


def fonts():
    """(bold path, regular path, True when they are Arial)."""
    b, r = _find_font(True), _find_font(False)
    if b and r:
        return b, r, True
    lib = '/usr/share/fonts/truetype/liberation/LiberationSans-%s.ttf'
    return lib % 'Bold', lib % 'Regular', False


def sprite(which):
    """The idle pose of one kind as a full RGBA frame (the caller crops it)."""
    if which in ('standard', 'big', 'crawler', 'flyer'):
        return S1.frame(which, 'Idle', 0)
    if which == 'chimera':
        (nm, fn, key, k, wd, ht) = G.CROSS
        return E.render_e(fn, key, k, None, False, 0.0, 1, wd, ht)
    (nm, fn, key, k, wd, ht) = SF.SMALL if which == 'pod' else SF.BIG
    with SF.armed(True):
        F.VINES[0] = False                             # the wall vines are scenery: the roster shows the creature
        try:
            return F.render_f(fn, key, k, None, False, 0.0, 1, wd, ht)
        finally:
            F.VINES[0] = True


def sheet(out_path, theme='light'):
    bg, c_title, c_name, c_small = THEMES[theme]
    bold, reg, is_arial = fonts()
    f_title, f_sub = ImageFont.truetype(bold, 38), ImageFont.truetype(reg, 17)
    f_name, f_role = ImageFont.truetype(bold, 22), ImageFont.truetype(reg, 17)
    f_foot = ImageFont.truetype(reg, 15)
    joe = Image.open(S1.R + 'assets/players/joe_v2/idle.png').convert('RGBA').crop((0, 0, 108, 108))
    items = [('Joe', 'For scale', joe, 0)]
    for (name, role, which) in ROSTER:
        items.append((name, role, sprite(which), SEAM_LIFT if which == 'flyer' else 0))
    cut = []
    for name, role, im, lift in items:
        cut.append((name, role, S1.up(im.crop(S1.bbox(im)), Z), lift * Z))
    meter = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
    slot = [max(c.width, int(meter.textlength(n, font=f_name)), int(meter.textlength(r, font=f_role))) for n, r, c, _ in cut]
    W = PAD * 2 + sum(slot) + GAP * (len(cut) - 2) + GAP_JOE
    tallest = max(c.height + l for _, _, c, l in cut)
    H = TITLE_H + tallest + 24 + 62 + FOOT_H
    out = Image.new('RGBA', (W, H), bg + (255,))
    d = ImageDraw.Draw(out)
    d.text((PAD, 30), 'Enemy types', font=f_title, fill=c_title)
    d.text((PAD, 74), 'One scale, feet on one line, Joe for size', font=f_sub, fill=c_small)
    base = TITLE_H + tallest + 24                      # the floor line every sprite stands on (not drawn)
    x = PAD
    for i, ((name, role, c, lift), sw) in enumerate(zip(cut, slot)):
        cx = x + sw // 2
        out.alpha_composite(c, (cx - c.width // 2, base - c.height - lift))
        d.text((cx, base + 14), name, font=f_name, fill=c_name, anchor='ma')
        d.text((cx, base + 42), role, font=f_role, fill=c_small, anchor='ma')
        x += sw + (GAP_JOE if i == 0 else GAP)
    foot = 'In the game: the Servant, the Deep, the Bloated, the Seam, the Chimera, the Pod and the Bulb.'
    d.text((PAD, H - FOOT_H + 22), foot, font=f_foot, fill=c_small)
    out.convert('RGB').save(out_path)
    print('FONT: %s' % (('Arial (%s)' % os.path.basename(bold)) if is_arial else 'Arial NOT FOUND, fell back to Liberation Sans (set ARIAL_DIR)'))
    print(out_path, out.size)


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    out_dir = args[0] if args else './'
    theme = 'light'
    for a in sys.argv[1:]:
        if a.startswith('--bg='):
            theme = a.split('=', 1)[1]
    assert theme in THEMES, 'unknown --bg %r (light, grey or dark)' % theme
    os.makedirs(out_dir, exist_ok=True)
    sheet(os.path.join(out_dir, 'enemy_roster.png' if theme == 'light' else 'enemy_roster_%s.png' % theme), theme)

#!/usr/bin/env python3
"""THE TITLE MENU'S WORDS - PLAY / SETTINGS / EXIT in the LOGO'S OWN LETTERING (owner round 54b: "I am not fond of the font of the play game settings and exit text on the title
screen. They look too clean and modern and don't match with the font style of the games logo").

    python3 tools/art/title_menu.py           write assets/title/menu_*.png + menu_words.json
    python3 tools/art/title_menu.py --check   the committed files must be what this script draws, give or take rounding (the gate runs it)

WHY THE OLD ONES DID NOT MATCH: the menu was plain Aldrich in a cool grey - light strokes, wide letters, perfectly clean - while the logo's words are the same face SET COMPACT
(squeezed to 0.76 of its width, the vertical stems put back, slightly emboldened, tracked close), in the warm cream of the letters, WORN (fine grain, scratches, ragged edges).
Same family, a different animal.

SO THEY ARE THE LOGO'S LETTERS: the outlines come from tools/art/logo.py (`set_line` / `words_params`: the very geometry DESCEND and FROM are cut from), the colour is
`logo_text.WARM` and the dirt on it `DIRT_WARM`, and the wear is `logo_text.grunge_parts` at the logo's own SEED and AMOUNT - nothing here is a second opinion of how the logo's
type looks.  The wear is computed `WORK` times bigger than the picture and averaged down, so its grain sits at about the size it has on the logo on the title (sub-pixel pits that
read as a fine speckle, ragged edges, the odd chip).  The pictures are drawn at `SCALE` x the menu's pixels (a crisp edge on a large window) and shown at 1/SCALE by
scripts/title_word.gd, which tints them by the button's state (idle dim, hovered / focused bright, pressed blood).  No blood strikes: the logo above them carries those.

menu_words.json says where the ink sits in every picture (the left edge of the ink, the cap line, the baseline), so the script that draws them needs no number of its own.
Pure functions of the outlines and the fixed seed (numpy + scipy + PIL + shapely).
"""
import io
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import logo
import logo_text

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT_DIR = os.path.join(ROOT, 'assets', 'title')
WORDS = ('PLAY', 'SETTINGS', 'EXIT')                  # what the three buttons say (title_screen.tscn; tests/title_test.gd holds the scene to it)
CAP_PX = 28                                           # the height of the capitals in the MENU's pixels (DESCEND on the title is 47; the old Aldrich 34 px was 24)
SCALE = 2                                             # picture pixels per menu pixel
PAD = 3                                               # menu pixels of clear canvas round the ink (a worn edge, a bevel of light)
WORK = 3                                              # the wear is computed this many times bigger than the picture and averaged down (its grain's size on screen)
CHECK_MEAN = 0.6                                      # --check: mean absolute difference allowed per channel (rounding between library versions)
CHECK_FAR = 0.002                                     # ... and the share of pixels allowed to be off by more than 24
WEAR_MIN, WEAR_MAX = 0.012, 0.16                      # the share of the ink eaten away: worn, not clean and not ruined (the logo's words sit in between)


def file_name(word):
    return 'menu_%s.png' % word.lower()


def render(word):
    """-> (RGBA PIL image, info dict) for one word: the logo's letters, worn, in the logo's cream."""
    wp = logo.words_params()
    geom, (x0, x1) = logo.set_line(word, wp['track'], 'words')
    cap = logo.cap_height('words')
    k = CAP_PX * SCALE / cap                          # font units -> picture pixels
    pad = PAD * SCALE
    W = int(np.ceil((x1 - x0) * k)) + 2 * pad
    H = CAP_PX * SCALE + 2 * pad
    ox = x0 - pad / k                                 # the ink's left edge sits `pad` pixels in
    oy = -cap - pad / k                               # the cap line sits `pad` pixels down (the glyphs are y DOWN, baseline at 0)
    big = np.asarray(logo._mask(geom, W * WORK, H * WORK, k * WORK, ox, oy), np.float32) / 255.0
    parts = logo_text.grunge_parts(big, seed=logo_text.SEED, amount=logo_text.AMOUNT)
    gone = logo_text.sharpen(np.clip(parts['gone'], 0, 1), logo_text.SHARP_GAIN)
    wash = parts['wash']
    warm = np.array(logo_text.WARM, np.float32)
    dirt = np.array(logo_text.DIRT_WARM, np.float32)
    col = warm * (1 - wash[..., None]) + dirt * wash[..., None]
    alpha = big * (1 - gone)
    # average down with the colour premultiplied, so the worn edge never drags a dark fringe in
    pm = np.zeros(big.shape + (4,), np.float32)
    pm[..., :3] = col * alpha[..., None]
    pm[..., 3] = alpha
    small = pm.reshape(H, WORK, W, WORK, 4).mean(axis=(1, 3))
    a = small[..., 3]
    rgb = np.where(a[..., None] > 1e-4, small[..., :3] / np.maximum(a[..., None], 1e-4), 0.0)
    out = np.zeros((H, W, 4), np.uint8)
    out[..., :3] = np.clip(rgb + 0.5, 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8)
    ink = np.asarray(logo._mask(geom, W, H, k, ox, oy), np.float32) / 255.0
    cols = np.nonzero((out[..., 3] > 8).any(axis=0))[0]
    info = {'png': file_name(word), 'w': int(W), 'h': int(H), 'ink_x': int(cols.min()), 'cap_top': int(pad), 'baseline': int(pad + CAP_PX * SCALE),
            'wear': round(float(1.0 - (out[..., 3] / 255.0).sum() / max(ink.sum(), 1e-6)), 4)}
    return Image.fromarray(out, 'RGBA'), info


def sidecar(infos):
    return {'scale': SCALE, 'cap_px': CAP_PX, 'pad_px': PAD,
            'words': {w: {k: v for k, v in infos[w].items() if k != 'wear'} for w in WORDS}}


def png_bytes(im):
    b = io.BytesIO()
    im.save(b, 'PNG', optimize=True)
    return b.getvalue()


def all_outputs():
    """-> ({relative path: bytes}, {word: info})."""
    files, infos = {}, {}
    for w in WORDS:
        im, infos[w] = render(w)
        files['assets/title/' + file_name(w)] = png_bytes(im)
    files['assets/title/menu_words.json'] = (json.dumps(sidecar(infos), indent=1, sort_keys=True) + '\n').encode()
    return files, infos


def write_all():
    files, infos = all_outputs()
    os.makedirs(OUT_DIR, exist_ok=True)
    for rel, data in files.items():
        with open(os.path.join(ROOT, rel), 'wb') as f:
            f.write(data)
    for w in WORDS:
        print('%-9s %4d x %-3d  ink from x %d  wear %.1f %%' % (w, infos[w]['w'], infos[w]['h'], infos[w]['ink_x'], 100 * infos[w]['wear']))


def check():
    bad = []
    files, infos = all_outputs()
    for rel, data in files.items():
        p = os.path.join(ROOT, rel)
        if not os.path.exists(p):
            bad.append('missing %s' % rel)
        elif rel.endswith('.png'):
            a = np.asarray(Image.open(p).convert('RGBA')).astype(np.int16)
            b = np.asarray(Image.open(io.BytesIO(data)).convert('RGBA')).astype(np.int16)
            if a.shape != b.shape:
                bad.append('stale %s (size %s, drawn %s)' % (rel, a.shape[:2], b.shape[:2]))
            else:                                                     # the wear is procedural: allow rounding, refuse a different picture
                diff = np.abs(a - b)
                if diff.mean() > CHECK_MEAN or (diff.max(axis=2) > 24).mean() > CHECK_FAR:
                    bad.append('stale %s (mean diff %.2f)' % (rel, diff.mean()))
        elif open(p, 'rb').read() != data:
            bad.append('stale %s' % rel)
    for fn in sorted(os.listdir(OUT_DIR)) if os.path.isdir(OUT_DIR) else []:
        if not fn.endswith('.import') and 'assets/title/' + fn not in files:
            bad.append('extra assets/title/%s' % fn)
    for w in WORDS:                                                   # worn, not clean, not ruined; the cream is the logo's
        wear = infos[w]['wear']
        if not (WEAR_MIN <= wear <= WEAR_MAX):
            bad.append('%s is %.1f %% worn (the look wants %.1f .. %.1f %%)' % (w, 100 * wear, 100 * WEAR_MIN, 100 * WEAR_MAX))
        p = os.path.join(ROOT, 'assets', 'title', file_name(w))
        if os.path.exists(p):
            px = np.asarray(Image.open(p).convert('RGBA'))
            solid = px[px[..., 3] > 250][:, :3].astype(int)
            if len(solid) < 200:
                bad.append('%s has hardly any solid ink' % w)
            elif int(np.abs(np.median(solid, axis=0) - np.array(logo_text.WARM)).max()) > 14:
                bad.append('%s is not the logo\'s cream (median %s, the logo %s)' % (w, np.median(solid, axis=0).astype(int).tolist(), list(logo_text.WARM)))
    for face in logo.FACES:
        if not os.path.exists(logo.FACES[face]):
            bad.append('the %s typeface %s is missing' % (face, os.path.relpath(logo.FACES[face], ROOT)))
    return bad, infos


if __name__ == '__main__':
    if '--check' in sys.argv:
        problems, infos = check()
        if problems:
            print('TITLE MENU: FAIL')
            for p in problems:
                print('  ' + p)
            sys.exit(1)
        print('TITLE MENU: assets/title/menu_*.png are the logo\'s own lettering at the menu\'s size (%s)' % ', '.join('%s %.1f%% worn' % (w, 100 * infos[w]['wear']) for w in WORDS))
    else:
        write_all()

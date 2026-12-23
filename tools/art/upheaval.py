#!/usr/bin/env python3
"""ROOMS TURNED OVER (owner 2026-12-22: "if those items have physics and weight and are real distinct assets, couldn't they then be repopulated into rooms and allow for more distinct positioning
in apartments?"): furniture tipped, toppled, leaning and piled, for the flats somebody has already been through (scripts/upheaval.gd says which, and where in the room).

Every piece is the furniture library's own sprite, let go on the heap by the barricades' own solver (stair_barricade.Heap.settle): it lies on both sides of its centre of gravity or the generator
stops. HOME LOGIC: a mess may only lie in a room where EVERY piece of it could live (the rooms are read from data/furniture.json, never written here). Nothing with loose things standing in it is
tipped (a bookcase on its side with its books still in rows is wrong): chests, chairs, tables, trunks, boxes, a clock, a coat stand.

Out: assets/furniture/upheaval/<name>.png (as it lies), <name>_base.png (what is left once the loose pieces have come down: the ones that lie on the floor), <name>_pieces.png (the pieces side by
side) and upheaval.json {name: {rooms, w, h, falls, pieces}}. A mess with a loose piece on top (`falls`) comes down when something barges into it.

Run:  python3 tools/art/upheaval.py [--check] [--sheet out.png]
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image
import stair_barricade as sb
from stair_barricade import FLOOR, ROOT, Heap, piece

OUT = os.path.join(ROOT, 'assets', 'furniture', 'upheaval')
MAX_W, MAX_H = 80, 62
sb.MATERIAL = (('filing_cabinet', 'metal'), ('trolley', 'metal'), ('lamp', 'metal'), ('bucket', 'metal'), ('armchair', 'soft'), ('pouf', 'soft'), ('basket', 'soft'), ('bin_bags', 'soft'),
               ('suitcase', 'card'), ('box', 'card'), ('canvases', 'card'), ('', 'wood'))


def laid(name, turn):
    """`name!` = the piece without what stands on it (a kitchen table's bowl does not go over with it): everything above its widest row, the top, is left off."""
    if not name.endswith('!'):
        return piece(name, turn)
    img = sb.solid(Image.open(os.path.join(sb.FURN, name[:-1] + '.png')))
    a = img.getchannel('A').load()
    wide = [sum(1 for x in range(img.width) if a[x, y]) for y in range(img.height)]
    top = next(y for y, n in enumerate(wide) if n >= max(wide) - 4)
    img = img.crop((0, top, img.width, img.height))
    img.paste(img.crop((img.width - img.width // 2, 0, img.width, img.height)).transpose(Image.FLIP_LEFT_RIGHT), (0, 0))      # (the bowl's foot stands on the left half: the right half is clean)
    img = img.rotate(turn, expand=True)
    img = sb.relight(img.crop(img.getbbox()))
    img.info['mat'] = 'wood'
    return img


def heap(*floor_then_settled):
    """(sprite, turn, x from the middle[, 'up']) rows: the ones before the first settled one stand / lie on the floor, a row marked '+' is let go on them and comes down
    when something barges in; '=' is let go too, but wedged there for good (a box between a table's legs)."""
    h = Heap()
    for mark, name, turn, cx in floor_then_settled:
        if mark in '+=':
            h.settle(name, turn, cx)
        else:
            h.floor(laid(name, turn), cx)
    return h


MESS = {
    # bedrooms
    'chair_over':     [('.', 'chair_wood_ladder_dark_l', 90, 0)],
    'chest_case':     [('.', 'chest_drawers_dark_b3', 90, 0), ('+', 'suitcase_green', 0, 2)],
    'crate_chair':    [('.', 'crate_bedside_pine_b3', 90, 0), ('+', 'chair_wood_ladder_dark_l', -90, 2)],
    'nightstand_case': [('.', 'nightstand_wood_light_b3', -90, -8), ('.', 'suitcase_brown', 0, 16), ('+', 'chair_wood_spindle_oak_r', 90, -6)],
    'stool_case':     [('.', 'suitcase_tan', 0, 0), ('+', 'stool_dressing_oak_rose', 180, 0)],
    # living rooms, studies, dining rooms
    'armchair_over':  [('.', 'armchair_club_brown_l35', -90, 0)],
    'armchair_table': [('.', 'armchair_wing_green_l35', -90, -10), ('.', 'side_table_round_b3', 90, 21)],
    'coat_stand_down': [('.', 'coat_stand_navy', -90, 0)],
    'trunk_table':    [('.', 'trunk_leather_b3', 0, -8), ('+', 'side_table_drawer_b3', 90, -4)],
    'clock_down':     [('.', 'clock_grandfather_oak_b3', 90, 0)] ,
    'coffee_pouf':    [('.', 'coffee_table_pallet', 180, 0), ('+', 'pouf_teal', 90, 4)],
    'lamp_pouf':      [('.', 'pouf_mustard', 0, 14), ('+', 'lamp_floor_brass', -72, 0)],
    'cabinet_chair':  [('.', 'filing_cabinet_grey_b3', 90, -6), ('+', 'chair_office_left', 90, -2)],
    'easel_down':     [('.', 'easel_blank', -90, 0), ('+', 'box_cardboard_flat', 0, 6)],
    'boxes_down':     [('.', 'boxes_stack_open_b3', 90, -8), ('.', 'box_cardboard_flat', 0, 22)],
    'boxes_table':    [('.', 'boxes_stack_closed_b3', 0, -10), ('.', 'side_table_drawer_b3', -90, 18)],
    'stool_boxes':    [('.', 'box_cardboard_flat', 0, 8), ('+', 'stool_piano_walnut_green', 180, 8)],
    # kitchens
    'table_boxes':    [('.', 'table_kitchen_pine!', 180, 0), ('=', 'box_cardboard_flat', 0, 4)],
    'boxes_veg':   [('.', 'crate_veg_a', 0, 18), ('.', 'boxes_stack_closed_b3', 90, -12)],
    'table_edge':     [('.', 'table_kitchen_pine!', 90, -8), ('.', 'bin_bags_two', 0, 18)],
    # bathrooms
    'baskets_over':   [('.', 'laundry_basket_cream', 90, -8), ('.', 'bucket_mop_blue', 90, 14)],
    'basket_blue':    [('.', 'laundry_basket3d_plastic_b3', -90, 0)],
    'basket_down':    [('.', 'laundry_basket3d_wicker_b3', 90, 0)],
}


def rooms_of(names):
    items = json.load(open(os.path.join(ROOT, 'data', 'furniture.json')))['items']
    out = None
    for n in names:
        ids = [k for k in items if n == k or n.startswith(k + '_')]
        if not ids:
            raise SystemExit('UPHEAVAL: %s is no piece of the library' % n)
        r = set(items[max(ids, key=len)]['rooms'])
        out = r if out is None else out & r
    return sorted(out)


def build():
    files, table, bad = {}, {}, []
    for name, rows in MESS.items():
        h = heap(*rows)
        img = h.picture()
        rooms = rooms_of([r[1].rstrip('!') for r in rows])
        if not rooms:
            bad.append('%s: its pieces share no room of a home' % name)
        if img.width > MAX_W or img.height > MAX_H:
            bad.append('%s is %dx%d, over %dx%d' % (name, img.width, img.height, MAX_W, MAX_H))
        sheet, recs = h.record()
        for q, r in zip(recs, rows):
            q['loose'] = r[0] == '+'
            for k in ('back', 'plank', 'turn'):
                del q[k]
        box = h.img.getbbox()
        base = Heap()
        for q, r in zip(h.pieces, rows):
            if r[0] != '+':
                base.at(q['img'], q['x'], q['y'])
        files[name + '.png'], files[name + '_pieces.png'] = img, sheet
        falls = any(r[0] == '+' for r in rows)
        if falls:
            files[name + '_base.png'] = base.img.crop(box)
        table[name] = {'rooms': rooms, 'w': img.width, 'h': img.height, 'falls': falls, 'pieces': recs}
    return files, table, bad


def main():
    check = '--check' in sys.argv
    files, table, bad = build()
    os.makedirs(OUT, exist_ok=True)
    text = json.dumps(table, indent=1, sort_keys=True) + '\n'
    path = os.path.join(OUT, 'upheaval.json')
    for f, img in files.items():
        p = os.path.join(OUT, f)
        if not check:
            Image.frombytes('RGBA', img.size, img.tobytes()).save(p)
        elif not os.path.exists(p) or Image.open(p).convert('RGBA').tobytes() != img.tobytes():
            bad.append('out of date: ' + os.path.relpath(p, ROOT))
    if not check:
        open(path, 'w', encoding='utf8').write(text)
    elif not os.path.exists(path) or open(path, encoding='utf8').read() != text:
        bad.append('out of date: ' + os.path.relpath(path, ROOT))
    if '--sheet' in sys.argv:
        o = Image.new('RGB', (6 * 84, 4 * 80), (104, 92, 80))
        for i, n in enumerate(MESS):
            im = files[n + '.png']
            o.paste(im, ((i % 6) * 84 + 8, (i // 6) * 80 + 72 - im.height), im)
        o.resize((o.width * 3, o.height * 3), 0).save(sys.argv[sys.argv.index('--sheet') + 1])
    for r in ('bedroom', 'living_room', 'dining_room', 'study', 'kitchen', 'bathroom'):
        n = sum(r in t['rooms'] for t in table.values())
        if n < 2:
            bad.append('only %d for a %s' % (n, r))
    for b in bad:
        print('UPHEAVAL: ' + b)
    if not bad:
        print('upheaval current' if check else 'wrote %d messes: %s' % (len(table), {k: v['rooms'] for k, v in table.items()}))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())

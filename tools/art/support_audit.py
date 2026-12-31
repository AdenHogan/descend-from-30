#!/usr/bin/env python3
"""Floating-items audit (owner round 48i: "the pills are sort of suspended in the air over this dresser… We can't have floaty things. If it's an item it needs to physically
be on top of the furniture").

A 'top' piece (a lamp, a glass, a clock) stands ON a host piece's top slot. This tool takes every host variant x every top piece that may stand on it x the three places the
planner can put it along the slot (left end, middle, right end) and measures, from the rendered sprites, how many rows lie between the item's feet and the host's surface under
each of its feet columns. 0 = touching, -1 = sunk into the surface (fine), >= 1 = air.

    python3 tools/art/support_audit.py            report per host
    python3 tools/art/support_audit.py --check    exit 1 when a placement floats (median gap >= 2 rows, or a quarter of its feet over nothing)

It reads data/furniture.json + assets/furniture/*.png (so run furn_build.py first) and is in tools/run_all_tests.sh. The slot rows/columns it audits are the ones
furnlib._settle_slots measured, so a failure means the measurement, not the audit, is wrong for that host (a mirror standing behind the surface, a slot wider than the mantel...).

Two more ways a thing can hang in the air, added in round 59 after both were found by eye:
  LOOSE   a piece that stands, with a solid part joined neither to the rest of it nor to the floor (tubes that floated under an easel's tray). HUNG names the few whose part is fixed to the WALL.
  MOVING  a live part (scripts/module_anim.gd: the television's snow, the record going round, a cigarette's smoke) that is not on what it belongs to: the snow must have an edge of the
          set on all four sides of it, the record's mark must stay on the record. The laid-out pieces and the painted rooms alike (a painted room's are read from its scene).
"""
import glob
import json
import os
import re
import sys
from collections import Counter, defaultdict

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
D = json.load(open(os.path.join(ROOT, 'data', 'furniture.json')))['items']
_cache = {}


def img(name):
    if name not in _cache:
        im = Image.open(os.path.join(ROOT, 'assets', 'furniture', name + '.png')).convert('RGBA')
        _cache[name] = (im.load(), im.size)
    return _cache[name]


def solid(px, size, x, y, a=200):
    return 0 <= x < size[0] and 0 <= y < size[1] and px[x, y][3] >= a


def feet_cols(px, size):
    """The item's lowest solid row and the columns that touch it (or the row above)."""
    w, h = size
    low = max((y for y in range(h) for x in range(w) if px[x, y][3] >= 200), default=None)
    if low is None:
        return None, []
    return low, [x for x in range(w) if any(px[x, y][3] >= 200 for y in (low, low - 1))]


def tops_for(kinds):
    return [k for k, r in D.items() if r['plane'] == 'top' and set(r.get('on', [])) & set(kinds)]


def audit():
    rows = []
    for hk, hr in sorted(D.items()):
        for hv, hvar in hr['variants'].items():
            for sl in hvar.get('slots', []):
                if not sl.get('top'):
                    continue
                for hs in hvar['sprites']:
                    hpx, hsz = img(hs['file'])
                    for tk in tops_for(sl['kinds']):
                        tr = D[tk]
                        w = tr['w']
                        for tv, tvar in tr['variants'].items():
                            ts = tvar['sprites'][0]
                            tpx, tsz = img(ts['file'])
                            low, cols = feet_cols(tpx, tsz)
                            if low is None:
                                continue
                            for x in sorted({sl['dx0'], (sl['dx0'] + sl['dx1'] - w + 1) // 2, sl['dx1'] - w + 1}):
                                if x < sl['dx0'] or x + w - 1 > sl['dx1']:
                                    continue
                                ox_t, oy_t = x - ts['rx'], sl['dy'] - ts['ry']
                                gaps = []
                                for c in cols:
                                    hx, hy = ox_t + c + hs['rx'], oy_t + low + hs['ry']          # the feet pixel in the HOST sprite's own pixels
                                    g = 99
                                    if solid(hpx, hsz, hx, hy):
                                        g = -1
                                    else:
                                        for d in range(1, 16):
                                            if solid(hpx, hsz, hx, hy + d):
                                                g = d - 1
                                                break
                                    gaps.append(g)
                                gaps.sort()
                                rows.append((hk, hv, hs['file'], tk, tv, x, gaps[len(gaps) // 2], sum(1 for g in gaps if g == 99) / float(len(gaps))))
    return rows


# a standing piece's part that is fixed to the wall behind it, not to the piece
HUNG = {'toilet': "the paper's holder is on the wall", 'shower_walkin/glass': 'the shower set is on the wall', 'bath/tiled': 'the shower set is on the wall'}


def loose():
    """[(sprite, its loose part's box)]: a standing piece whose solid drawing falls into two, the other part off the floor."""
    out = []
    for pid, r in sorted(D.items()):
        if r['plane'] not in ('floor', 'top', 'wall', 'front'):
            continue
        for v, vr in r['variants'].items():
            if pid in HUNG or pid + '/' + v in HUNG:
                continue
            for sp in vr['sprites']:
                px, (w, h) = img(sp['file'])
                # solid, or a pane of glass (see-through and not dark: a shadow joins nothing)
                left = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] >= 200 or (px[x, y][3] >= 40 and sum(px[x, y][:3]) > 270)}
                parts = []
                while left:
                    todo = [left.pop()]
                    part = list(todo)
                    while todo:
                        x, y = todo.pop()
                        for n in [(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]:
                            if n in left:
                                left.remove(n)
                                todo.append(n)
                                part.append(n)
                    parts.append(part)
                if not parts:
                    continue
                base = max(y for part in parts for (_x, y) in part)
                parts.sort(key=len, reverse=True)
                for part in parts[1:]:
                    if max(y for (_x, y) in part) < base - 2 and any(px[q[0], q[1]][3] >= 200 for q in part):
                        xs, ys = [q[0] for q in part], [q[1] for q in part]
                        out.append((sp['file'], (min(xs), min(ys), max(xs), max(ys))))
    return out


def part_fault(px, size, a, x, y):
    """What is wrong with where one moving part sits on a picture ('' = nothing). `a` = its record, (x, y) = its origin on the picture."""
    def at(u, v):
        return px[u, v] if 0 <= u < size[0] and 0 <= v < size[1] else (0, 0, 0, 0)

    def apart(p, q):
        return max(abs(p[i] - q[i]) for i in range(3)) if p[3] >= 200 and q[3] >= 200 else 255 * (p[3] >= 200)

    def middle(l):
        return sorted(l)[len(l) // 2]
    k, w, h = a['kind'], int(a.get('w', 0)), int(a.get('h', 0))
    if k in ('static', 'tv'):
        edges = {'top': [apart(at(u, y), at(u, y - 1)) for u in range(x, x + w)], 'foot': [apart(at(u, y + h - 1), at(u, y + h)) for u in range(x, x + w)],
                 'left': [apart(at(x, v), at(x - 1, v)) for v in range(y, y + h)], 'right': [apart(at(x + w - 1, v), at(x + w, v)) for v in range(y, y + h)]}
        no = [n for n in edges if middle(edges[n]) < 6]
        return 'the picture tube has no edge at its %s' % ' or '.join(no) if no else ''
    if k == 'spin':
        ends = [at(x + dx, y + dy) for (dx, dy) in ((w, 0), (-w, 0), (0, h), (0, -h))]
        return '' if all(e[3] >= 200 and apart(e, ends[0]) <= 24 for e in ends) else 'its mark leaves the record'
    if k == 'lava':
        return '' if all(at(x + w // 2, v)[3] >= 200 for v in (y, y + h - 1)) else 'the lava is not in the glass'
    if k == 'pendulum':
        return '' if at(x, y)[3] >= 200 or at(x, y - 1)[3] >= 200 else 'the pendulum hangs from nothing'
    if k in ('smoke', 'drop', 'drip', 'blink'):
        return '' if any(at(x + dx, y + dy)[3] >= 200 for dx in (-1, 0, 1) for dy in (-1, 0, 1)) else 'it starts in the air'
    return ''


def moving():
    """[(where, kind, what is wrong)] for every live part of every laid-out piece and every painted room, and how many were looked at."""
    out, n = [], 0
    for pid, r in sorted(D.items()):
        for v, vr in r['variants'].items():
            for a in (vr.get('anims') or []):
                for sp in vr['sprites']:
                    px, size = img(sp['file'])
                    n += 1
                    why = part_fault(px, size, a, sp['rx'] + a['dx'], sp['ry'] + a['dy'])
                    if why:
                        out.append((sp['file'], a['kind'], why))
    for scene in sorted(glob.glob(os.path.join(ROOT, 'scenes', 'Room_Modules', '*.tscn'))):
        room = os.path.basename(scene)[:-5]
        art = os.path.join(ROOT, 'assets', 'rooms', room + '.png')
        nodes = re.findall(r'\[node name="anim_\d+"[^\]]*\]\n((?:(?!\[node).*\n)*)', open(scene).read())
        if not nodes or not os.path.exists(art):
            continue
        im = Image.open(art).convert('RGBA')
        strip = os.path.join(ROOT, 'assets', 'rooms', room + '_strip.png')
        if os.path.exists(strip):
            im.alpha_composite(Image.open(strip).convert('RGBA'))
        for body in nodes:
            pos = re.search(r'position = Vector2\(([-\d.]+), ([-\d.]+)\)', body)
            a = {'kind': re.search(r'metadata/kind = "(\w+)"', body).group(1)}
            for key in ('w', 'h'):
                m = re.search(r'metadata/%s = (\d+)' % key, body)
                a[key] = int(m.group(1)) if m else 0
            n += 1
            why = part_fault(im.load(), im.size, a, int(float(pos.group(1))) if pos else 0, int(float(pos.group(2))) if pos else 0)
            if why:
                out.append((room, a['kind'], why))
    return out, n


def main():
    check = '--check' in sys.argv
    rows = audit()
    bad = [r for r in rows if r[6] >= 2 or r[7] >= 0.25]
    if not check:
        per = defaultdict(Counter)
        for r in rows:
            per[r[0]]['all'] += 1
            if r in bad:
                per[r[0]]['bad'] += 1
        for hk in sorted(per):
            print('  %-16s %5d placements, %4d floating' % (hk, per[hk]['all'], per[hk]['bad']))
    seen = Counter((r[0], r[1], r[3]) for r in bad)
    for (hk, hv, tk), n in sorted(seen.items())[:40]:
        print('FLOATS: %s/%s carrying %s (%d placements)' % (hk, hv, tk, n))
    print('%s support audit: %d placements, %d float' % ('FAIL' if (check and bad) else 'ok', len(rows), len(bad)))
    off, (astray, looked) = loose(), moving()
    for (f, box) in off[:40]:
        print('LOOSE: %s has a part joined to nothing at %s' % (f, box))
    for (f, kind, why) in astray[:40]:
        print('MOVING: %s, its %s: %s' % (f, kind, why))
    print('FAIL %d loose, %d of %d moving parts astray' % (len(off), len(astray), looked) if (off or astray) else 'ok nothing loose, %d moving parts on what they belong to' % looked)
    if check and (bad or off or astray):
        sys.exit(1)


if __name__ == '__main__':
    main()

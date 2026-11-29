#!/usr/bin/env python3
"""Three alternative silhouettes for THE BIG ONE (owner 2026-11-29: "it looks like a diseased elephant... try some alternate ideas, focus on the menacing and scary"). A preview only:
    python3 tools/art/big_concepts.py OUT.png      ->  a contact sheet (idle / wind-up / strike per concept)
  A  THE KNUCKLE   a headless hunched hulk on two enormous arms, stunted legs dragging, ribs through its back; the attack raises both fists and pounds them down
  B  THE STILT     a tall stooped giant, narrow, arms that reach the floor, a fan of long fingers where a head would be; the attack whips an arm across
  C  THE HAND-CRAB a bloated sack walking on a dozen pale human arms; the attack rears on the back arms and stabs down with the front ones
"""
import math
import sys

import creatures as C
import creatures_hd as HD
import people as P
from creatures import blob, leg, step, veins, pal, one, glow, splat, drip, G

HIDE = pal('a08a58', '6a5632', '34281a', 'd8c490')          # jaundiced ochre: no other kind is yellow-brown
FAR = pal('6a5632', '3e3020', '1e160e', '8a7444')
BOIL = pal('cfc490', '8a8058', '4a4228', 'f0e8bc')
BONE = pal('d8ccb0', '968a70', '4c4432', 'f4ecd4')
PALE = pal('c0a8a0', '8a6e6a', '4a3436', 'e8d4cc')


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def aim(rest, wind, strike):
    a = C.ATK
    if a is None:
        return rest
    return lerp(rest, wind, -a) if a < 0 else lerp(rest, strike, a)


def knuckle(c, ph, pulse, walking, fr):
    a = C.ATK
    bob = 0.9 * math.sin(4 * math.pi * ph) if walking else 0.6 * pulse
    if a is not None:
        bob = -4.0 * (-a) if a < 0 else 2.4 * a
    tx, ty = 19.0, 23.0 + bob
    for k, (hx, home) in enumerate(((7.0, 8.0), (12.0, 14.0))):                          # stunted legs at the back, shuffling
        f = step(ph + 0.5 * k, home, 5.0 if walking else 0.0, 1.6)
        leg(c, (hx, ty + 11.0), (f[0], f[1] - 1), 2.4, 4.4, 3.4, FAR if k == 0 else HIDE, near=(k == 1))
    far_rest = step(ph + 0.5, 33.0, 9.0 if walking else 0.0, 5.0)
    near_rest = step(ph, 37.0, 9.0 if walking else 0.0, 5.0)
    far_h = aim((far_rest[0], far_rest[1] - 3.0), (27.0, ty - 19.0), (36.0, G - 3.0))
    near_h = aim((near_rest[0], near_rest[1] - 3.0), (31.0, ty - 21.0), (41.0, G - 3.0))
    leg(c, (tx + 5.0, ty - 4.0), far_h, 3.4, 5.6, 4.8, FAR, near=False)
    blob(c, far_h[0], far_h[1], 3.4, 3.2, FAR, wet=False)
    blob(c, tx, ty + 1.0, 13.0 + 0.5 * pulse, 12.0, HIDE)                                # the heap of its body
    blob(c, tx + 4.5, ty - 7.0, 9.0, 6.4, HIDE)                                          # the shoulders, hunched up over where a head would be
    blob(c, tx - 3.0, ty + 8.0, 9.0, 4.6, HIDE, wet=False)
    for i in range(5):                                                                    # ribs through the skin of its back
        x0, y0 = tx - 11.0 + i * 3.1, ty - 10.0 + 0.5 * (i - 2) ** 2 * 0.5
        C.P.limb(c, (x0, y0), (x0 - 3.0, y0 + 5.4), 1.4, BONE)
    C.P.limb(c, (tx - 13.0, ty - 7.0), (tx + 3.0, ty - 13.0), 1.2, BONE)                 # the spine under them
    glow(c, tx - 1.0, ty + 3.0, 2.8 + 1.0 * pulse, (200, 50, 70, 255))                   # something alive in it
    veins(c, [(tx - 1.0, ty + 3.0), (tx + 3.0, ty - 1.0), (tx + 6.0, ty + 2.0)], '3a1626')
    for i, (x, y, r) in enumerate(((tx + 1.0, ty - 3.0, 2.6), (tx - 7.0, ty + 3.0, 2.2), (tx + 8.0, ty + 5.0, 1.9))):
        blob(c, x, y, r + 0.6 * math.sin(2 * math.pi * (fr / 6.0) + i), r, BOIL)
    leg(c, (tx + 8.0, ty - 3.0), near_h, 3.6, 6.2, 5.2, HIDE)
    blob(c, near_h[0], near_h[1], 3.9, 3.6, HIDE, wet=False)
    for d in (-1.8, 0.0, 1.8):                                                            # knuckles
        c.rect(near_h[0] + d, near_h[1] + 2.4, near_h[0] + d + 0.8, near_h[1] + 3.2, P.rgb('1a1018'))
    if a is not None and a > 0.5:
        for dx, rr in ((-3.0, 3.0), (6.0, 2.4), (11.0, 3.2)):
            blob(c, 36.0 + dx, G - 1.2, rr, 1.4, pal('c8b8d8', '9888b0', '5a4a78', 'f0e8ff'), wet=False)


def stilt(c, ph, pulse, walking, fr):
    a = C.ATK
    bob = 0.6 * math.sin(4 * math.pi * ph) if walking else 0.4 * pulse
    if a is not None:
        bob = -2.0 * (-a) if a < 0 else 1.5 * a
    tx = 16.0
    ty = 22.0 + bob
    for k, hx in ((0, 14.0), (1, 19.0)):                                                  # long thin legs, bent the wrong way
        f = step(ph + 0.5 * k, 12.0 + 6.0 * k, 9.0 if walking else 0.0, 3.0)
        leg(c, (hx, ty + 10.0), (f[0], f[1] - 1), -4.0, 3.0, 2.2, FAR if k == 0 else HIDE, near=(k == 1))
    sh = (tx + 4.0, ty - 5.0)
    far_rest = (34.0, G - 2.0 + 1.5 * math.sin(2 * math.pi * (ph if walking else fr / 6.0)))
    far_h = aim(far_rest, (14.0, ty - 14.0), (40.0, G - 8.0))
    leg(c, sh, far_h, 3.0, 3.2, 2.4, FAR, near=False)
    blob(c, tx, ty + 2.0, 6.4 + 0.4 * pulse, 13.0, HIDE)                                  # a narrow, stooped torso
    blob(c, tx + 3.0, ty - 9.0, 5.4, 4.6, HIDE)                                           # the stoop
    for i in range(6):                                                                    # ribs, each one showing
        C.P.limb(c, (tx - 4.0, ty - 6.0 + i * 2.8), (tx + 3.0, ty - 5.0 + i * 2.8), 0.9, BONE)
    # no head: from the neck a fan of long fingers, each a different length, never still
    for i in range(7):
        ang = -2.2 + i * 0.28 + 0.12 * math.sin(2 * math.pi * (fr / 6.0) + i)
        ln = 7.0 + 4.0 * abs(math.sin(i * 1.9))
        x0, y0 = tx + 4.0, ty - 12.0
        mid = (x0 + 0.5 * ln * math.cos(ang), y0 + 0.5 * ln * math.sin(ang))
        tip = (x0 + ln * math.cos(ang + 0.35), y0 + ln * math.sin(ang + 0.35))
        C.P.limb(c, (x0, y0), mid, 1.5, PALE)
        C.P.limb(c, mid, tip, 1.0, PALE)
    near_rest = (30.0, G - 4.0 + 2.0 * math.sin(2 * math.pi * (ph if walking else fr / 6.0) + 1.0))
    near_h = aim(near_rest, (6.0, ty - 12.0), (43.0, ty + 8.0))
    leg(c, (tx + 6.0, ty - 4.0), near_h, 3.4, 3.8, 2.8, HIDE)
    for i in range(5):
        C.P.limb(c, near_h, (near_h[0] + 3.4 * math.cos(0.2 + i * 0.35), near_h[1] + 3.4 * math.sin(0.2 + i * 0.35)), 0.9, PALE)


def handcrab(c, ph, pulse, walking, fr):
    a = C.ATK
    bob = 0.7 * math.sin(4 * math.pi * ph) if walking else 0.5 * pulse
    cy = 22.0 + bob
    if a is not None:
        bob = -5.0 * (-a) if a < 0 else 2.0 * a
        cy = 22.0 + bob
    xs = [8.0 + i * 3.0 for i in range(10)]
    for i, x in enumerate(xs):
        front = x > 22.0
        rest = step(ph + (i % 2) * 0.5 + 0.07 * i, x + (3.0 if front else -1.0), 7.0 if walking else 0.0, 3.0)
        tgt_w = (x + 2.0, cy - 8.0) if front else (x - 2.0, G)
        tgt_s = (x + 18.0 + 1.5 * (i - 5), G - 5.0) if front else (x, G)
        hnd = aim(rest, tgt_w, tgt_s) if front else rest
        shade = FAR if i % 2 == 0 else PALE
        leg(c, (x, cy + 9.0), hnd, 3.0 if front else -2.4, 2.4, 1.7, shade, near=(i % 2 == 1))
        for d in (-1.2, 0.0, 1.2):                                                         # a hand: fingers, spread
            C.P.limb(c, hnd, (hnd[0] + d * 1.4, hnd[1] + 1.8), 0.8, shade)
    blob(c, 22.0, cy, 15.0 + 0.6 * pulse, 11.5 - 0.4 * pulse, HIDE)                       # the sack
    blob(c, 20.0, cy + 7.0, 12.0, 4.4, HIDE, wet=False)
    C.P.limb(c, (28.0, cy - 7.0), (30.0, cy + 6.0), 1.4, one('1a0610'))                    # a seam down the front of it, stitched
    for i in range(5):
        yy = cy - 5.0 + i * 2.6
        C.P.limb(c, (27.2, yy), (30.8, yy + 0.8), 0.9, one('d8ccb0'))
    for i, (x, y, r) in enumerate(((14.0, cy - 5.0, 3.0), (21.0, cy - 8.0, 2.4), (9.0, cy + 1.0, 2.2), (19.0, cy + 2.0, 2.6))):
        blob(c, x, y, r + 0.7 * math.sin(2 * math.pi * (fr / 6.0) + i * 1.3), r, BOIL)
    glow(c, 16.0, cy + 1.0, 2.4 + 1.0 * pulse, (200, 50, 70, 255))


def ram(c, ph, pulse, walking, fr):
    """D THE RAM: low, wide and ARMOURED — a back of overlapping bone plates over dark flesh, four short thick legs under it, a blunt bone boss at the front with no face, only a crack that glows. It is the only long, low, hard-shelled thing."""
    a = C.ATK
    bob = 0.5 * math.sin(4 * math.pi * ph) if walking else 0.4 * pulse
    hd = 0.0
    if a is not None:
        bob = -3.0 * (-a) if a < 0 else 1.5 * a
        hd = -4.5 * (-a) if a < 0 else 6.0 * a                                           # the head draws back, then drives forward
    cy = 34.0 + bob
    flesh = pal('4a2a24', '2c1814', '160a08', '7a4a40')
    for k, hx in ((0, 11.0), (1, 30.0)):                                                 # the far legs
        f = step(ph + 0.5 * k + 0.25, hx + 2.0, 5.0 if walking else 0.0, 1.8)
        C.P.limb(c, (hx + 2.0, cy + 6.0), (f[0], f[1] - 1), 6.6, FAR, near=False)
    blob(c, 22.0, cy + 4.0, 19.0, 7.0, flesh, wet=False)                                # the dark flesh under the shell
    for i in range(6):                                                                    # plates, back to front, each overlapping the one behind
        x = 7.0 + i * 5.4
        ry = 7.6 - 0.4 * abs(i - 2.0)
        blob(c, x, cy - 1.0 - 0.6 * (i == 2) , 5.0, ry, BONE, wet=False)
        C.P.limb(c, (x + 4.2, cy - ry + 1.0), (x + 4.4, cy + ry - 2.0), 1.0, one('3a3020'))   # the dark seam at the front edge of each plate
        C.P.limb(c, (x - 0.4, cy - ry + 0.6), (x + 0.8 + (1.0 if i % 2 else 0.0), cy - ry - 4.0 - (i % 3)), 1.5, BONE)    # a spine on each
    for i, (x, y) in enumerate(((10.0, cy - 4.0), (22.0, cy - 2.0), (31.0, cy - 5.0))):  # cracks in them, red inside
        C.P.limb(c, (x, y), (x + 1.4, y + 3.4), 0.9, one('b02840'))
    hx = 38.0 + hd
    blob(c, hx, cy + 0.5, 7.4, 7.2, BONE)                                                # the ram: a blunt boss
    blob(c, hx + 1.6, cy - 4.2, 5.6, 2.8, BONE, wet=False)                               # its brow
    C.P.limb(c, (hx + 3.0, cy - 4.0), (hx + 3.6, cy + 5.4), 1.8, one('1a0608'))          # the split where a face would be
    glow(c, hx + 3.3, cy + 0.6, 1.6 + 0.8 * pulse, (210, 50, 60, 255))
    for k, hx2 in ((0, 11.0), (1, 30.0)):                                                # the near legs
        f = step(ph + 0.5 * k, hx2, 5.0 if walking else 0.0, 2.0)
        C.P.limb(c, (hx2, cy + 6.0), (f[0], f[1] - 1), 7.4, HIDE)
        c.rect(f[0] - 3, f[1], f[0] + 3, f[1], P.rgb('1e160e'))
    if a is not None and a > 0.5:
        for dx, rr in ((-6.0, 3.0), (-11.0, 2.2), (46.0, 2.6)):
            blob(c, 22.0 + dx, G - 1.2, rr, 1.5, pal('c8b8d8', '9888b0', '5a4a78', 'f0e8ff'), wet=False)


CONCEPTS = (('A knuckle', knuckle), ('B stilt', stilt), ('C hand-crab', handcrab), ('D ram', ram))


def main(out):
    from PIL import Image
    rows = []
    for name, fn in CONCEPTS:
        frs = []
        with C.at_scale(2.0):
            for (atk, walking, ph, fr) in ((None, False, 0.0, 1), (None, True, 0.1, 2), (None, True, 0.6, 5), (-1.0, False, 0.25, 4), (1.0, False, 0.25, 5), (0.35, False, 0.25, 6)):
                c = P.Cel()
                C.ATK = atk
                try:
                    fn(c, ph, math.sin(2 * math.pi * fr / 6.0), walking, fr)
                finally:
                    C.ATK = None
                HD.grade(c.im, 'big')
                P._outline(c, (26, 14, 34), 0.8)
                HD.rim(c.im, 'big')
                frs.append(c.im)
        W = sum(f.width for f in frs)
        row = Image.new('RGBA', (W, frs[0].height), (70, 60, 50, 255))
        x = 0
        for f in frs:
            row.alpha_composite(f, (x, 0))
            x += f.width
        rows.append(row)
    sheet = Image.new('RGBA', (rows[0].width, sum(r.height for r in rows)), (70, 60, 50, 255))
    y = 0
    for r in rows:
        sheet.alpha_composite(r, (0, y))
        y += r.height
    sheet.resize((int(sheet.width * 1.3), int(sheet.height * 1.3)), Image.NEAREST).save(out)




def lineup(out):
    """The whole roster at the game's own scale, bottom-aligned: the five shipped kinds + the standard + a candidate."""
    from PIL import Image
    ims = []
    for k in ('standard', 'crawler', 'flyer', 'longarm', 'spitter', 'big'):
        im = Image.open('assets/monsters/%s/Idle.png' % k).convert('RGBA')
        cw = im.width // 6
        ims.append((k, im.crop((cw, 0, cw * 2, im.height))))
    for name, fn in CONCEPTS:
        with C.at_scale(2.0):
            c = P.Cel()
            fn(c, 0.0, 0.4, False, 1)
            HD.grade(c.im, 'big'); P._outline(c, (26, 14, 34), 0.8); HD.rim(c.im, 'big')
            ims.append((name, c.im))
    H = max(i.height for _, i in ims)
    W = sum(i.width for _, i in ims)
    sheet = Image.new('RGBA', (W, H), (70, 60, 50, 255))
    x = 0
    for k, i in ims:
        sheet.alpha_composite(i, (x, H - i.height)); x += i.width
    sheet.resize((int(W * 0.9), int(H * 0.9)), Image.NEAREST).save(out)


if __name__ == '__main__':
    (lineup if len(sys.argv) > 2 and sys.argv[2] == 'lineup' else main)(sys.argv[1])

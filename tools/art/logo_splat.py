#!/usr/bin/env python3
"""THE BLACK UNDERLAY of the logo's hand: an ink splat (owner round 50p).

THE BRIEF, in the owner's words.  2026-12-03: "a slightly thick pure black outline that just traces around the hand".  2026-12-04: "a bit more uneven and stylised like the left 4 dead outline
around 4. To be clear I am not asking you to just copy that logo, but use it as an inspiring reference"; and "I just don't want the hand to look too bland without a sort of black outline and I
just don't want that outline to be a boring outline. Boring is fine, but I'd like something with a little more care".  (Two earlier tries were not it: a ragged noisy edge and a grainy spray.)

WHAT IT DRAWS: ONE solid shape of PURE BLACK under the red print - the hand AND its drips - whose weight swings from a keyline (never thinner than `W_MIN` print px, so the hand always has
its outline) to fat swells and lobes, with smooth liquid edges (the big shapes are blurred and thresholded again, so lobes join with filleted necks), a few spills and spikes pulled out of it,
and a few drops flicked off.  Its weight is pushed towards the lower right (`FLOW`), away from the lettering.  The print is shown at 0.605 px per print px in the 2400 px logo.

THE RULES IT KEEPS (each is checked by tools/art/logo.py check_outline, so a change that breaks one fails the gate):
  * nothing but pure black (0, 0, 0) at full opacity, and a keyline of at least `FLOOR` print px all the way round the red print (drawn `KEEP` wide at the end, under every level);
  * the thumb side (the left `THUMB_SIDE` of the hand) gets the plain base only: the lettering sits there, so no lobes, spills or drops;
  * the heel's two free drips keep the plain `keyline` ring round them and the air below them clear: the title lets a drop swell and fall straight down from each tip (scripts/title_drips.gd);
  * the splat stays inside the logo canvas (the design reaches `REACH` print px beyond the red; the canvas leaves 93 on top, right and bottom, and what is drawn reaches about 60 at level 'splat' and 77 at 'big', measured; the gate keeps the ink 8 logo px clear of the edge).
The LAYOUT never sees it: the words, the 30 and the red print stay where they were (`info['core']` is the red print alone).

THREE LEVELS (the owner's trial sheets of 2026-12-04, shown over the opening's sky): 'uneven' (1: still an outline, thick and thin), 'splat' (2: lobes, spills, spikes and drops: the one in the game),
'big' (3: a big blot under the whole hand, the finger gaps filled).  One word, `LEVEL`, switches between them; then `python3 tools/art/logo.py`, `godot --headless --import`.

THE DRAWING IS A PURE FUNCTION of the red print, `SEED` and `LEVEL`.  The noise fields are laid on the padded array, so `PAD` is part of the drawing: change it and the splat is a different one.
"""
import numpy as np
from scipy import ndimage as ndi

LEVEL = 'splat'
SEED = 13
PAD = 202                      # print px added on every side before drawing (the splat reaches up to REACH beyond the red); part of the drawing, see above
REACH = 172.0                  # the farthest a lobe / spill / drop may be drawn beyond the red print's bounding box (the design's cap; the canvas check measures what is really there)
W_MIN, W_MAX = 16.0, 72.0      # the base's thickness is kept between these (print px)
FLOOR = 12.0                   # what the check demands of the keyline: ink all the way round the red print, at least this wide (print px)
KEEP = FLOOR + 1.0             # what the drawing enforces under every level and seed (a pixel more than the check measures, so the two distance transforms cannot disagree)
FLOW = (0.55, 0.83)            # the push direction (x, y): the weight leans to the lower right
THUMB_SIDE = 0.22              # the left share of the hand's width that is kept plain (the lettering sits over it)
TIP_HOLD, TIP_FADE = 110.0, 110.0          # the plain ring holds this close to a free drip's tip, and gives way to the base over the next TIP_FADE px
CORRIDOR_SIDE, CORRIDOR_ABOVE = 90.0, 170.0   # lobes, spills and drops keep this far (plus the drip's half-width) to the side of a free drip, from this far above its tip down
GRAVITY = np.array([0.0, 1.0])
LEVELS = {
    # w_mid / a_lo / a_mid / bias: the base's thickness (print px) and how much it swings (a long swell, a shorter one, a push to one side); then the lobes (how many, radius range), the spills (count,
    # length range), the spikes, the drop clusters and drops, and the smoothing's sigma
    'uneven': dict(w_mid=38, a_lo=22, a_mid=6, bias=14, lobes=0, lobe_r=(0, 0), tendrils=0, spikes=0, clusters=1, drops=3, sigma=10.0, tlen=(0, 0)),
    'splat': dict(w_mid=40, a_lo=24, a_mid=12, bias=18, lobes=8, lobe_r=(70, 100), tendrils=3, spikes=2, clusters=3, drops=14, sigma=14.0, tlen=(100, 140)),
    'big': dict(w_mid=64, a_lo=22, a_mid=12, bias=20, lobes=14, lobe_r=(84, 120), tendrils=6, spikes=4, clusters=4, drops=30, sigma=20.0, tlen=(105, 155)),
}


def _noise(shape, scale, rng):
    """Smooth unit-variance noise whose features are about `scale` px across."""
    h, w = shape
    g = rng.standard_normal((h // scale + 4, w // scale + 4)).astype(np.float32)
    z = ndi.zoom(g, scale, order=3)[:h, :w]
    return (z - z.mean()) / z.std()


def _disc(cov, cx, cy, rad):
    """Paint an anti-aliased disc into `cov` (max)."""
    h, w = cov.shape
    r = int(np.ceil(rad)) + 2
    x0, x1, y0, y1 = max(0, int(cx) - r), min(w, int(cx) + r + 1), max(0, int(cy) - r), min(h, int(cy) + r + 1)
    if x0 >= x1 or y0 >= y1:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1]
    d = np.hypot(xx - cx, yy - cy)
    cov[y0:y1, x0:x1] = np.maximum(cov[y0:y1, x0:x1], np.clip(rad + 0.5 - d, 0.0, 1.0))


def _tendril(big, small, p0, u, length, r0, r1, sag, bulb_end=True):
    """A streak pulled out of the blot: fat at its root, tapering, drooping a little, ending in a rounded bulb (or, with `bulb_end` off, in a point).  The fat part goes into `big` (it is blurred
    into the blot), the thin tail into `small` (crisp)."""
    n = max(4, int(length / 1.5))
    end = None
    for i in range(n + 1):
        t = i / n
        c = p0 + u * (t * length) + GRAVITY * (sag * t * t * length)
        r = r1 + (r0 - r1) * (1.0 - t) ** 0.9
        _disc(big if r >= 16.0 else small, c[0], c[1], r)
        end = c
    bulb = r1 * 1.7 + 3.0
    if bulb_end:
        _disc(small, end[0], end[1], bulb)
    return end, bulb


def _compose(a, black, rgb_black):
    """The red print over a black underlay of coverage `black` (0 .. 1).  Where the print's own edge is soft it blends into black rather than into the background."""
    al = a[..., 3].astype(np.float32) / 255.0
    ring = np.clip(black, 0.0, 1.0).astype(np.float32)
    cover = ring + al * (1.0 - ring)                                  # the print over the underlay
    rgb = np.array(rgb_black, np.float32)[None, None, :] * (ring * (1.0 - al))[..., None] + a[..., :3].astype(np.float32) * al[..., None]
    out = np.zeros(a.shape, np.uint8)
    out[..., :3] = np.clip(rgb / np.maximum(cover, 1e-4)[..., None], 0, 255).astype(np.uint8) * (cover > 0.002)[..., None]
    out[..., 3] = (np.clip(cover, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
    return out


def splat(arr, tips, keyline, rgb_black=(0, 0, 0), level=None, seed=SEED):
    """The red print `arr` (RGBA uint8) with its black underlay -> (the padded RGBA array, PAD).
    `tips` = the heel's free drips as logo_photo.drip_tips finds them, [{x, y, r}] in `arr`'s pixels; `keyline` = the plain ring's width round them (logo_photo.OUTLINE)."""
    P = LEVELS[level or LEVEL]
    rng = np.random.default_rng(seed)
    pad = PAD
    a = np.pad(arr, ((pad, pad), (pad, pad), (0, 0)))
    H, W = a.shape[:2]
    S = a[..., 3] >= 128
    d_out = ndi.distance_transform_edt(~S).astype(np.float32)             # px outside the hand (0 inside it)
    d_in = ndi.distance_transform_edt(S).astype(np.float32)               # px inside it
    gy, gx = np.gradient(ndi.gaussian_filter(d_out - d_in, 10))          # the outward normal, from the smoothed signed distance
    gn = np.hypot(gx, gy) + 1e-6
    nx, ny = (gx / gn).astype(np.float32), (gy / gn).astype(np.float32)
    del gx, gy, gn

    ys0, xs0 = np.nonzero(a[..., 3] > 6)
    bx0, bx1, by0, by1 = xs0.min(), xs0.max(), ys0.min(), ys0.max()
    box_d = lambda x, y: max(bx0 - x, x - bx1, by0 - y, y - by1, 0.0)    # how far a point is beyond the red print's bounding box

    # the heel's free drips: the plain ring round them, the air below them clear
    tips = [(t['x'] + pad, t['y'] + pad, t['r']) for t in tips]
    yy = np.arange(H, dtype=np.float32)[:, None]
    xx = np.arange(W, dtype=np.float32)[None, :]
    dtip = np.full((H, W), 1e9, np.float32)
    for tx, ty, _r in tips:
        dtip = np.minimum(dtip, np.hypot(xx - tx, yy - ty))
    win = np.clip(1.0 - (dtip - TIP_HOLD) / TIP_FADE, 0.0, 1.0)

    def in_corridor(x, y, rad=0.0):
        return any(abs(x - tx) < tr + CORRIDOR_SIDE + rad and y > ty - CORRIDOR_ABOVE for tx, ty, tr in tips)

    # the base: the ring, its thickness swinging between a keyline and a fat swell
    w = (P['w_mid'] + P['a_lo'] * _noise((H, W), 260, rng) + P['a_mid'] * _noise((H, W), 100, rng) + P['bias'] * (nx * FLOW[0] + ny * FLOW[1]))
    w = np.clip(w, W_MIN, W_MAX)
    w = w * (1.0 - win) + keyline * win
    big = np.clip(w + 0.5 - d_out, 0.0, 1.0)
    small = np.zeros((H, W), np.float32)

    # boundary points of the hand proper (not the drips): where lobes and streaks may grow
    thumb_x = bx0 + THUMB_SIDE * (bx1 - bx0)
    fat = ndi.distance_transform_edt(~(d_in > 45.0)) <= 45.0              # the hand opened by a 45 px disc: fingers and palm, no drips
    d_fat = ndi.distance_transform_edt(~fat)
    eys, exs = np.nonzero(S & (d_in <= 1.5) & (d_fat < 25.0) & (np.arange(W)[None, :] > thumb_x))      # not the thumb side: the lettering sits there
    key = rng.random(len(exs)) - 0.30 * (nx[eys, exs] * FLOW[0] + ny[eys, exs] * FLOW[1])                              # a lean towards the push direction
    order = np.argsort(key)
    cand = [(int(exs[i]), int(eys[i])) for i in order[:8000]]
    chosen = []

    def spaced(x, y, gap):
        return all((x - cx) ** 2 + (y - cy) ** 2 >= gap * gap for cx, cy in chosen)

    for x, y in cand:
        if len(chosen) >= P['lobes']:
            break
        if in_corridor(x, y, 20) or not spaced(x, y, 260):
            continue
        r = float(rng.uniform(*P['lobe_r']))
        c = float(rng.uniform(0.15, 0.45)) * r
        cx, cy = x + nx[y, x] * c, y + ny[y, x] * c
        over = box_d(cx, cy) + r - REACH
        if over > 0:
            r -= over
        if r < 34:
            continue
        chosen.append((x, y))
        _disc(big, cx, cy, r)
        if rng.random() < 0.6:                                             # a satellite swell beside it, so a lobe is not a perfect circle
            tx_, ty_ = -ny[y, x], nx[y, x]
            s = float(rng.choice([-1.0, 1.0])) * r * 0.9
            r2 = r * float(rng.uniform(0.45, 0.7))
            c2x, c2y = cx + tx_ * s, cy + ty_ * s
            if box_d(c2x, c2y) + r2 <= REACH and not in_corridor(c2x, c2y, r2):
                _disc(big, c2x, c2y, r2)

    ends = []
    tries = 0
    nt = 0
    while nt < P['tendrils'] and tries < 400:
        tries += 1
        x, y = cand[int(rng.integers(len(cand)))]
        n = np.array([nx[y, x], ny[y, x]], np.float64)
        if n[1] < -0.25 or in_corridor(x, y, 30) or not spaced(x, y, 190):
            continue                                                       # streaks run outward and down, never up
        u = n + 0.55 * GRAVITY + rng.normal(0, 0.18, 2)
        u /= np.hypot(*u)
        p0 = np.array([x, y], np.float64) + n * float(rng.uniform(4, 14))
        length = float(rng.uniform(*P['tlen']))
        while length > 40 and box_d(*(p0 + u * length)) > REACH - 16:
            length -= 4
        if length <= 40 or in_corridor(*(p0 + u * length), 25):
            continue
        end, bulb = _tendril(big, small, p0, u, length, float(rng.uniform(26, 40)) * (P['sigma'] / 13.0) ** 0.5, float(rng.uniform(5.0, 8.5)), float(rng.uniform(0.15, 0.4)))
        chosen.append((x, y))
        ends.append((end, u, bulb))
        nt += 1

    ns, tries = 0, 0
    while ns < P['spikes'] and tries < 400:
        tries += 1
        x, y = cand[int(rng.integers(len(cand)))]
        n = np.array([nx[y, x], ny[y, x]], np.float64)
        if n[1] < -0.35 or in_corridor(x, y, 30) or not spaced(x, y, 120):
            continue
        u = n + 0.25 * GRAVITY + rng.normal(0, 0.25, 2)
        u /= np.hypot(*u)
        p0 = np.array([x, y], np.float64) + n * float(rng.uniform(8, 26))
        length = float(rng.uniform(70, 125))
        while length > 36 and box_d(*(p0 + u * length)) > REACH - 8:
            length -= 4
        if length <= 36 or in_corridor(*(p0 + u * length), 25):
            continue
        _tendril(big, small, p0, u, length, float(rng.uniform(24, 34)), 1.2, 0.05, bulb_end=False)
        chosen.append((x, y))
        ns += 1

    # smooth the big shapes into one liquid blot (blur, then a crisp threshold: lobes merge with filleted necks)
    sig = P['sigma']
    g = ndi.gaussian_filter(big, sig)
    cov = np.clip((g - 0.5) * (1.25 * sig) + 0.5, 0.0, 1.0)
    cov = np.maximum(cov, small)

    # flicked drops: runs of them beyond each streak's tip, and clusters here and there, never touching the blot or the corridors below the drips
    d_blot = ndi.distance_transform_edt(cov < 0.5).astype(np.float32)

    def drop(x, y, r):
        iy, ix = int(round(y)), int(round(x))
        if not (0 <= iy < H and 0 <= ix < W) or d_blot[iy, ix] < r + 7 or box_d(x, y) + r > REACH + 6 or in_corridor(x, y, r):
            return False
        _disc(cov, x, y, r)
        return True
    for end, u, bulb in ends:
        s, r = bulb + float(rng.uniform(12, 24)), bulb * 0.75
        for _ in range(int(rng.integers(1, 4))):
            if not drop(end[0] + u[0] * s, end[1] + u[1] * s + GRAVITY[1] * 6, r):
                break
            s += r + float(rng.uniform(14, 26))
            r *= float(rng.uniform(0.6, 0.85))
    gys, gxs = np.nonzero((d_blot > 14) & (d_blot < 70) & (np.arange(H)[:, None] % 6 == 0) & (np.arange(W)[None, :] % 6 == 0) & (np.arange(W)[None, :] > thumb_x))
    if len(gxs):
        centres = [(int(gxs[i]), int(gys[i])) for i in rng.choice(len(gxs), min(P['clusters'], len(gxs)), replace=False)]
        per = max(1, P['drops'] // max(1, len(centres)))
        for cx, cy in centres:
            for _ in range(per * 3):
                if per <= 0:
                    break
                ang, off = rng.uniform(0, 2 * np.pi), abs(rng.normal(0, 38))
                r = float(np.clip(rng.lognormal(np.log(11.0), 0.55) * (1.0 - off / 130.0), 4.0, 24.0))
                if drop(cx + np.cos(ang) * off, cy + np.sin(ang) * off, r):
                    per -= 1
    # the keyline is a guarantee, not a result of tuning: a ring KEEP wide all the way round the hand and its drips, whatever the level's smoothing took off a thin tip
    cov = np.maximum(cov, np.clip(KEEP + 0.5 - d_out, 0.0, 1.0))
    return _compose(a, cov, rgb_black), pad

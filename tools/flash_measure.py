#!/usr/bin/env python3
"""A photosensitivity SCREEN of a frame capture (tools/flash_capture.sh): how much of the screen flashes, how often.

The yardstick is WCAG 2.3.1, "Three Flashes or Below Threshold" - the general flash and the red flash:

  * a FLASH is a pair of opposing changes in relative luminance of 0.1 (10 % of the maximum) or more, where the darker of the two is below 0.8;
  * it only counts where the flashing covers at least 25 % of a 10-degree field of view, which the standard's own worked example puts at
    341 x 256 px on a 1024 x 768 screen - 2.775 % of the screen - so that fraction of THIS capture's frame is the area that matters (and is a conservative
    reading: a window shown larger than the capture covers the same fraction of the screen);
  * more than THREE flashes in any one second fails.

How it is measured (a screen, not a certificate - PEAT / Harding FPA is the certified tool, and this is not one):
  * every frame's sRGB is turned into linear light, WCAG relative luminance Y = 0.2126 R + 0.7152 G + 0.0722 B, and averaged 2 x 2 (the eye integrates);
  * every PIXEL's Y over time is walked with a 0.1 hysteresis (a zig-zag): a TRANSITION is a reversal of at least 0.1 between two extremes - a flicker
    smaller than that is not counted, a slow swell is one transition however long it takes;
  * in each sliding one-second window, the number of transitions each pixel made is counted, and the answer is the LARGEST count that at least 2.775 %
    of the screen reached (the pixels are not required to touch - another reason it is conservative). Transitions T make T // 2 flashes (a flash = one
    opposing pair, so a 3 Hz strobe is 6 transitions a second and passes; 8 transitions - four flashes - fails).
  * the red flash: pixels whose linear R / (R + G + B) is at least 0.8 and whose red is plainly visible (linear R >= 0.1) - if too few of them ever
    exist, the red criterion cannot be reached at all.
  * and the plain figures a person can read: the biggest ONE-FRAME jump up and down (how much of the screen changed by >= 0.1 at once) and the whole
    frame's mean luminance range.

    flash_measure.py <frames dir> [--fps 60] [--from N] [--to M] [--csv out.csv] [--json]

    flash_measure.py --selftest      known flicker in, known verdict out (exit 1 if the screen itself is wrong)

Pure numpy + Pillow. Exit status 0 for a report (it is a screen, not a gate); `--json` prints one machine-readable line.
"""
import argparse
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

STEP = 0.1                 # the standard's 10 % of the maximum relative luminance
DARKER_BELOW = 0.8         # the darker image of the pair is below this
AREA_FRACTION = 0.25 * (341 * 256) / (1024 * 768)      # 25 % of a 10-degree field, as a fraction of the screen (2.775 %)
FLASHES_LIMIT = 3          # more than this in any one second fails
RED_RATIO = 0.8
RED_MIN = 0.1

_LUT = np.array([(c / 255.0) / 12.92 if (c / 255.0) <= 0.04045 else (((c / 255.0) + 0.055) / 1.055) ** 2.4 for c in range(256)], dtype=np.float32)
_W = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)


def _half(a):
    h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
    return a[:h, :w].reshape(h // 2, 2, w // 2, 2, *a.shape[2:]).mean(axis=(1, 3))


def load_frames(files):
    """Yield (Y, redfrac) per file: the half-size relative-luminance image and the saturated-red fraction of it."""
    for f in files:
        rgb = _LUT[np.asarray(Image.open(f).convert("RGB"))]            # H x W x 3 linear light
        rgb2 = _half(rgb)
        y = rgb2 @ _W
        s = rgb2.sum(axis=2)
        red = (rgb2[..., 0] >= RED_MIN) & (rgb2[..., 0] >= RED_RATIO * np.maximum(s, 1e-9))
        yield y.astype(np.float32), float(red.mean())


def measure(frames, fps=60, snap_at=-1):
    """`frames` yields (Y, saturated-red fraction) per frame - `load_frames` for a capture, anything of the same shape for a test."""
    win = None
    pivot = None
    direction = None
    prev = None
    trans_hist = []
    mean_y = []
    up_area = []
    down_area = []
    red_frac = []
    worst_k_by_t = []
    best_k = -1
    win_worst = None
    win_snap = None
    for t, (y, red) in enumerate(frames):
        mean_y.append(float(y.mean()))
        red_frac.append(red)
        if t == 0:
            shape = y.shape
            win = np.zeros(shape, np.int16)
            pivot = y.copy()
            direction = np.zeros(shape, np.int8)
            prev = y
            total_px = y.size
            up_area.append(0.0)
            down_area.append(0.0)
            trans_hist.append(np.zeros(shape, bool))
            worst_k_by_t.append(0)
            continue
        d = y - prev
        dark = np.minimum(y, prev) < DARKER_BELOW
        up_area.append(float(((d >= STEP) & dark).mean()))
        down_area.append(float(((d <= -STEP) & dark).mean()))
        prev = y
        old = pivot
        m0 = direction == 0
        mp = direction == 1
        mm = direction == -1
        r0 = m0 & (y - old >= STEP)
        f0 = m0 & (old - y >= STEP)
        ext_p = mp & (y > old)
        rev_p = mp & ~ext_p & (old - y >= STEP)
        ext_m = mm & (y < old)
        rev_m = mm & ~ext_m & (y - old >= STEP)
        move = r0 | f0 | ext_p | ext_m | rev_p | rev_m
        trans = (r0 | f0 | rev_p | rev_m) & (np.minimum(old, y) < DARKER_BELOW)
        new_dir = direction.copy()
        new_dir[r0 | rev_m] = 1
        new_dir[f0 | rev_p] = -1
        new_pivot = old.copy()
        new_pivot[move] = y[move]
        direction, pivot = new_dir, new_pivot
        win += trans
        trans_hist.append(trans)
        if t >= fps:
            win -= trans_hist[t - fps]
            trans_hist[t - fps] = None            # no longer needed: keep the memory flat
        # the largest k such that at least AREA_FRACTION of the screen made >= k transitions in this one-second window
        need = int(np.ceil(AREA_FRACTION * total_px))
        k = int(win.max()) if win.size else 0
        lo = 0
        # win values are small: scan down from the maximum
        while k > 0 and int((win >= k).sum()) < need:
            k -= 1
        worst_k_by_t.append(k)
        if k > best_k:
            best_k = k
            win_worst = win.copy()                    # the per-pixel counts of the worst window, for --map
        if t == snap_at:
            win_snap = win.copy()                     # ...or of the window ending at a frame the caller asked for (--map-at)
    n = len(mean_y)
    worst_k = max(worst_k_by_t) if worst_k_by_t else 0
    t_worst = int(np.argmax(worst_k_by_t)) if worst_k_by_t else 0
    return {
        "frames": n,
        "seconds": round(n / fps, 2),
        "fps": fps,
        "area_threshold_pct": round(AREA_FRACTION * 100.0, 3),
        "worst_transitions_in_1s": worst_k,
        "worst_flashes_in_1s": worst_k // 2,
        "worst_at_frame": t_worst,
        "limit_flashes": FLASHES_LIMIT,
        "verdict": "OVER the guideline" if worst_k // 2 > FLASHES_LIMIT else "under the guideline",
        "max_step_up_pct": round(max(up_area) * 100.0, 2),
        "max_step_up_frame": int(np.argmax(up_area)),
        "max_step_down_pct": round(max(down_area) * 100.0, 2),
        "max_step_down_frame": int(np.argmax(down_area)),
        "frames_with_step_over_threshold": int(sum(1 for u, dn in zip(up_area, down_area) if max(u, dn) >= AREA_FRACTION)),
        "mean_luminance_min": round(min(mean_y), 4),
        "mean_luminance_max": round(max(mean_y), 4),
        "max_saturated_red_pct": round(max(red_frac) * 100.0, 3),
        "red_flash_possible": max(red_frac) >= AREA_FRACTION,
        "_series": {"mean_y": mean_y, "up": up_area, "down": down_area, "k": worst_k_by_t},
        "_win_worst": win_snap if (snap_at >= 0 and win_snap is not None) else win_worst,
    }


def _synthetic(kind, n=180, fps=60, size=(54, 96)):
    """Frames of a known flicker, for the self-test (a screen that cannot fail is no screen)."""
    h, w = size
    t = np.arange(n) / fps
    for i in range(n):
        y = np.full((h, w), 0.02, np.float32)
        if kind == "strobe4_full":                      # the whole screen, black <-> white, 4 cycles a second
            y[:] = 1.0 if (t[i] * 4.0) % 1.0 < 0.5 else 0.02
        elif kind == "strobe3_full":                    # 3 cycles a second: the limit itself, which passes
            y[:] = 1.0 if (t[i] * 3.0) % 1.0 < 0.5 else 0.02
        elif kind == "strobe10_small":                  # 10 cycles a second, but over 1 % of the screen only
            y[:max(1, int(h * 0.1)), :max(1, int(w * 0.1))] = 1.0 if (t[i] * 10.0) % 1.0 < 0.5 else 0.02
        elif kind == "strobe10_quarter":                # 10 cycles a second over a quarter of the screen
            y[:, : w // 4] = 1.0 if (t[i] * 10.0) % 1.0 < 0.5 else 0.02
        elif kind == "ramp":                            # one slow swell to white and back down over 3 s: a single flash at most
            y[:] = 0.02 + 0.98 * max(0.0, 1.0 - abs(t[i] - 1.5) / 1.5)
        elif kind == "bright_strobe":                   # 10 cycles a second between 0.85 and 1.0 (both above 0.8: not a flash by the standard)
            y[:] = 1.0 if (t[i] * 10.0) % 1.0 < 0.5 else 0.85
        elif kind == "small_swing":                     # 10 cycles a second of 0.06 (below the 0.1 step)
            y[:] = 0.30 if (t[i] * 10.0) % 1.0 < 0.5 else 0.24
        elif kind == "red":                             # a saturated-red full screen strobing
            y[:] = 0.2 if (t[i] * 4.0) % 1.0 < 0.5 else 0.02
        red = 1.0 if kind == "red" else 0.0
        yield y, red


def selftest():
    """The screen's own checks: known flicker in, known verdict out. Returns the number of failures."""
    cases = [
        # kind, transitions at least, transitions at most, verdict
        ("strobe4_full", 8, 9, "OVER the guideline"),
        ("strobe3_full", 6, 7, "under the guideline"),
        ("strobe10_small", 0, 0, "under the guideline"),
        ("strobe10_quarter", 18, 21, "OVER the guideline"),
        ("ramp", 1, 2, "under the guideline"),
        ("bright_strobe", 0, 0, "under the guideline"),
        ("small_swing", 0, 0, "under the guideline"),
    ]
    bad = 0
    for kind, lo, hi, verdict in cases:
        r = measure(_synthetic(kind), 60)
        ok = lo <= r["worst_transitions_in_1s"] <= hi and r["verdict"] == verdict
        print("%s %-18s %2d transitions (%d..%d wanted), %s" % ("ok  " if ok else "FAIL", kind, r["worst_transitions_in_1s"], lo, hi, r["verdict"]))
        bad += 0 if ok else 1
    r = measure(_synthetic("red"), 60)
    ok = r["max_saturated_red_pct"] > 90.0 and r["red_flash_possible"]
    print("%s %-18s saturated red %.1f %% of the screen" % ("ok  " if ok else "FAIL", "red", r["max_saturated_red_pct"]))
    bad += 0 if ok else 1
    return bad


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("dir", nargs="?", default="")
    ap.add_argument("--selftest", action="store_true", help="run the screen's own checks on synthetic flicker and exit 1 if any fail")
    ap.add_argument("--fps", type=int, default=60)
    ap.add_argument("--from", dest="lo", type=int, default=0)
    ap.add_argument("--to", dest="hi", type=int, default=0)
    ap.add_argument("--csv", default="")
    ap.add_argument("--map-at", type=int, default=-1, help="with --map: the window ENDING at this frame instead of the worst one")
    ap.add_argument("--map", default="", help="write a PNG of WHERE the worst one-second window flashed: the frame, dimmed, with every pixel that made a transition tinted (more transitions = brighter red)")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return 1 if selftest() else 0
    if not a.dir:
        ap.error("a frames directory (or --selftest)")
    files = sorted(glob.glob(os.path.join(a.dir, "f*.png")))
    if not files:
        print("no frames (f*.png) in " + a.dir, file=sys.stderr)
        return 2
    files = files[a.lo:(a.hi or None)]
    if len(files) < a.fps + 2:
        print("need at least %d frames for a one-second window (have %d)" % (a.fps + 2, len(files)), file=sys.stderr)
        return 2
    r = measure(load_frames(files), a.fps, a.map_at)
    series = r.pop("_series")
    win_worst = r.pop("_win_worst")
    if a.map and win_worst is not None:
        frame = np.asarray(Image.open(files[min(a.map_at if a.map_at >= 0 else r["worst_at_frame"], len(files) - 1)]).convert("RGB")).astype(np.float32) * 0.45
        big = np.kron(np.minimum(win_worst, 8).astype(np.float32) / 8.0, np.ones((2, 2), np.float32))
        h, w = big.shape
        tint = np.zeros((h, w, 3), np.float32)
        tint[..., 0] = 255.0 * big
        tint[..., 1] = 60.0 * big
        out = np.clip(frame[:h, :w] + tint, 0, 255).astype(np.uint8)
        Image.fromarray(out).save(a.map)
    if a.csv:
        with open(a.csv, "w") as fh:
            fh.write("frame,mean_luminance,step_up_frac,step_down_frac,window_transitions_over_area\n")
            for i in range(len(series["mean_y"])):
                fh.write("%d,%.5f,%.5f,%.5f,%d\n" % (i + a.lo, series["mean_y"][i], series["up"][i], series["down"][i], series["k"][i]))
    if a.json:
        print(json.dumps(r))
        return 0
    print("%s: %d frames (%.1f s at %d fps)" % (a.dir, r["frames"], r["seconds"], r["fps"]))
    print("  worst one-second window, over >= %.2f %% of the screen: %d transitions = %d flashes (limit %d) at frame %d  ->  %s" % (
        r["area_threshold_pct"], r["worst_transitions_in_1s"], r["worst_flashes_in_1s"], r["limit_flashes"], r["worst_at_frame"], r["verdict"]))
    print("  biggest one-frame jump: %.2f %% of the screen up (frame %d), %.2f %% down (frame %d); frames whose jump alone covers the threshold: %d" % (
        r["max_step_up_pct"], r["max_step_up_frame"], r["max_step_down_pct"], r["max_step_down_frame"], r["frames_with_step_over_threshold"]))
    print("  whole-frame mean luminance %.4f .. %.4f;  saturated red at most %.3f %% of the screen (%s)" % (
        r["mean_luminance_min"], r["mean_luminance_max"], r["max_saturated_red_pct"], "the red criterion is reachable" if r["red_flash_possible"] else "far below the area that counts"))
    return 0


if __name__ == "__main__":
    sys.exit(main())

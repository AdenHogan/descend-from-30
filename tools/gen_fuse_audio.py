#!/usr/bin/env python3
"""The fuse box's electricity (owner 2026-12-07: "maybe add some crackles of electricity to show they are powering things up").

  fuse_seat.wav      ~0.3 s   a fuse pushed home: a solid thunk, the ping of brass in its clips, a short zap
  fuse_surge.wav     ~1.8 s   the lift's power coming on: a rising whine under a thickening crackle, a relay clunk, a hum settling
  fuse_crackle_0..2  ~0.2 s   a snap of arcing (three of them, so it never repeats): a cluster of clicks over a short buzz
  fuse_hum.wav       2.0 s    a SEAMLESS loop of mains hum (100 Hz and its harmonics, a slow breathing): the live box, heard close

Procedural and CC0, mono 22050 Hz 16-bit, deterministic, built with tools/audiolib.py so it obeys the audio audit's budgets (nothing above
~4.5 kHz, no clipping, no DC, a loop that meets itself exactly).  Run:  python3 tools/gen_fuse_audio.py   (needs numpy + scipy)  ->  assets/audio/room/
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audiolib  # noqa: E402

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "room")


def _click(rng, n_len, amp, decay):
    """One crack of arcing: a few ms of band-limited noise that dies at once."""
    n = int(SR * 0.012)
    t = np.arange(n) / SR
    x = audiolib.bp(rng.normal(0, 1, n), SR, 500.0, 4200.0, order=2) * np.exp(-t / decay)
    return amp * x / max(1e-9, np.abs(x).max())


def _clicks(rng, secs, times, amps=(0.4, 1.0)):
    """A bed of `secs` with a click at each time in `times` (seconds)."""
    out = np.zeros(int(SR * secs) + int(SR * 0.02))
    for at in times:
        i = int(SR * at)
        c = _click(rng, 0, rng.uniform(*amps), rng.uniform(0.0015, 0.004))
        out[i:i + len(c)] += c
    return out[:int(SR * secs)]


def _buzz(secs, f0, amp, decay, harmonics=7, f1=None):
    """The zzzt under a crackle: odd harmonics of a low note (a square-ish buzz), a hard attack, an exponential tail. f1 = a sweep's end note."""
    n = int(SR * secs)
    t = np.arange(n) / SR
    f = np.full(n, float(f0)) if f1 is None else float(f0) * (float(f1) / float(f0)) ** (t / secs)
    phase = 2.0 * np.pi * np.cumsum(f) / SR
    x = np.zeros(n)
    for h in range(1, harmonics * 2, 2):
        x += np.sin(h * phase) / h
    return amp * x * np.exp(-t / decay) * np.minimum(1.0, t / 0.002)


def _thump(secs, f0, f1, decay, amp):
    n = int(SR * secs)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t * 30.0)
    return amp * np.sin(2.0 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay) * np.minimum(1.0, t / 0.003)


def _ping(secs, f, decay, amp):
    n = int(SR * secs)
    t = np.arange(n) / SR
    return amp * np.sin(2.0 * np.pi * f * t) * np.exp(-t / decay)


def _lay(buf, x, at):
    i = int(SR * at)
    m = min(len(x), len(buf) - i)
    if m > 0:
        buf[i:i + m] += x[:m]


def crackle(seed):
    rng = np.random.default_rng(6100 + seed)
    secs = 0.2
    out = np.zeros(int(SR * secs))
    count = int(rng.integers(3, 7))
    times = np.sort(rng.uniform(0.0, 0.13, count))
    out += _clicks(rng, secs, times)
    _lay(out, _buzz(0.15, float(rng.uniform(110, 190)), 0.22, 0.05), 0.0)
    return audiolib.polish(out, SR, hi=4400.0, lo=90.0, peak=0.5, ms_in=2.0, ms_out=40.0)


def seat():
    rng = np.random.default_rng(6201)
    out = np.zeros(int(SR * 0.34))
    _lay(out, _thump(0.2, 140.0, 70.0, 0.055, 0.9), 0.0)
    _lay(out, _ping(0.12, 1250.0, 0.03, 0.25), 0.0)
    _lay(out, _ping(0.1, 1980.0, 0.022, 0.18), 0.004)
    _lay(out, _buzz(0.2, 150.0, 0.28, 0.07), 0.03)
    _lay(out, _clicks(rng, 0.2, np.sort(rng.uniform(0.0, 0.14, 6))), 0.03)
    return audiolib.polish(out, SR, hi=4400.0, lo=70.0, peak=0.55, ms_in=2.0, ms_out=60.0)


def surge():
    rng = np.random.default_rng(6301)
    secs = 1.9
    out = np.zeros(int(SR * secs))
    rise = 1.05
    n = int(SR * rise)
    t = np.arange(n) / SR
    swell = (t / rise) ** 1.7
    whine = _buzz(rise, 70.0, 1.0, 1e9, harmonics=6, f1=460.0) * swell
    out[:n] += 0.42 * whine
    # the crackle thickens as the power rises: from ~8 clicks a second to ~70
    times, at = [], 0.02
    while at < rise:
        times.append(at)
        rate = 8.0 + 62.0 * (at / rise) ** 1.6
        at += float(rng.exponential(1.0 / rate)) + 0.004
    out += _clicks(rng, secs, np.array(times), amps=(0.3, 0.9)) * 0.8
    # the relay clunks over, and what is left is the hum settling
    _lay(out, _thump(0.35, 120.0, 62.0, 0.09, 1.0), rise)
    _lay(out, _ping(0.15, 1500.0, 0.03, 0.22), rise)
    _lay(out, _buzz(0.25, 140.0, 0.35, 0.08), rise + 0.01)
    t2 = np.arange(int(SR * (secs - rise - 0.05))) / SR
    hum = (np.sin(2 * np.pi * 100.0 * t2) + 0.5 * np.sin(2 * np.pi * 200.0 * t2) + 0.25 * np.sin(2 * np.pi * 300.0 * t2)) * np.exp(-t2 / 0.45) * 0.22
    _lay(out, hum, rise + 0.05)
    return audiolib.polish(out, SR, hi=4400.0, lo=55.0, peak=0.6, ms_in=8.0, ms_out=160.0)


def hum():
    """A seamless loop: every partial is a whole number of cycles in the 2 s, so the end meets the start exactly."""
    secs = 2.0
    n = int(SR * secs)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k, a in ((1, 1.0), (2, 0.5), (3, 0.3), (5, 0.12), (7, 0.06)):
        x += a * np.sin(2 * np.pi * 100.0 * k * t + 0.7 * k)
    x *= 0.88 + 0.12 * np.sin(2 * np.pi * 0.5 * t)               # one slow breath per loop
    rng = np.random.default_rng(6401)
    x += 0.05 * audiolib.periodic_noise(n, rng, SR, lo=180.0, hi=1500.0)
    x = audiolib.lp(x, SR, 2200.0, order=2)
    x -= x.mean()
    return audiolib.normalise(x, 0.4)


def main():
    out = OUT
    if "--out" in sys.argv:
        out = sys.argv[sys.argv.index("--out") + 1]
    os.makedirs(out, exist_ok=True)
    for name, x in (("fuse_seat.wav", seat()), ("fuse_surge.wav", surge()), ("fuse_hum.wav", hum())):
        audiolib.write_wav(os.path.join(out, name), x, SR)
    for i in range(3):
        audiolib.write_wav(os.path.join(out, "fuse_crackle_%d.wav" % i), crackle(i), SR)
    print("wrote", out)


if __name__ == "__main__":
    main()

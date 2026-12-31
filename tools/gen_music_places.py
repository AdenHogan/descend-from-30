#!/usr/bin/env python3
"""MUSIC FOR PLACES AND MOMENTS (owner round 79: "The title and the game have the same music. Only breach rooms have different music. Let's do more"). Composed in code with tools/gen_music.py's own
instruments and rules (sines and band-limited saws, no noise bursts, every tail folded back over the head so a loop has no join), plus a felt piano, a bowed line, a kalimba and hand drums.

ONE TUNE RUNS THROUGH ALL OF IT, the way down: E - D - B, C - B - G (a stair, then the next flight). The title plays it whole, the afternoon in pieces, the rot bends it, the plants pluck it, the last floors
put it in the bass, the merchant's room warms it to a major key, a death plays it slowly, and the way out turns it round and climbs.

    python3 tools/gen_music_places.py [--only title,night,...] [--wav DIR]
What plays where is `Game.place_mood` (scripts/game.gd); docs/AUDIO.md "Which music, where".
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audiolib  # noqa: E402
import gen_music as gm  # noqa: E402
from gen_music import SR, m2f, sine, saw, tarr, pan, put, put_mono, smooth_env, fm_bell  # noqa: E402

# the stair: (midi, beats)
STAIR = [(76, 1.5), (74, 0.5), (71, 2.0), (72, 1.5), (71, 0.5), (67, 2.0)]


class Song:
    """A stereo loop of `bars` bars: `at(bar, beat)` places things; `wet` sends to one hall."""

    def __init__(self, bpm, bars, beats=4, seed=1):
        self.b = 60.0 / bpm
        self.beats = beats
        self.n = int(round(bars * beats * self.b * SR))
        self.dry = np.zeros((self.n + 14 * SR, 2))
        self.send = np.zeros(self.n + 8 * SR)
        self.rng = np.random.default_rng(seed)
        self.seed = seed

    def s(self, bar, beat=0.0):
        return int((bar * self.beats + beat) * self.b * SR)

    def add(self, x, bar, beat, gain, p=0.0, wet=0.5):
        s = self.s(bar, beat)
        put(self.dry, s, pan(x * gain, p))
        put_mono(self.send, s, x * gain * wet)

    def done(self, rms, hall=2.8, mix=0.6, lo=32.0, hi=8000.0, peak=-3.0, dark=1.0):
        wet = gm.reverb_stereo(self.send, hall, self.seed + 40, ((60, 400, hall * 1.15), (400, 2200, hall * 0.8 * dark), (2200, 5000, 0.7 * dark)))
        return gm.master(gm.circ_filter(gm.fold(gm.mix_wet(self.dry, wet, mix), self.n), lo, hi), rms, peak)


# ---------------------------------------------------------------------------------------------------------------- instruments
def piano(m, dur=3.5, soft=0.5):
    """A felt piano: a few slightly sharp partials, each dying faster than the one below, a soft hammer. `soft` 0..1 takes the top off."""
    f, n = m2f(m), int(dur * SR)
    t = tarr(n)
    y = np.zeros(n)
    for k in range(1, 9):
        fk = f * k * np.sqrt(1.0 + 0.0004 * k * k)
        if fk > 7000:
            break
        amp = (1.0 / k) * np.exp(-(k - 1) * (0.25 + 0.55 * soft))
        for det in (-0.35, 0.35):
            y += 0.5 * amp * np.sin(2 * np.pi * (fk + det * 0.5) * t + k) * np.exp(-t * (0.75 + 0.45 * k) * (f / 330.0) ** 0.35)
    env = np.minimum(t / 0.006, 1.0) * smooth_env(n, 0.0, min(0.5, dur * 0.3))
    knock = np.sin(2 * np.pi * 96 * t) * np.exp(-t / 0.018) * 0.12
    return (y + knock) * env


def bowed(m, dur, bright=900.0, vib=0.004, a=0.5, r=0.7, slide=0.0):
    """One bowed string (a pair a hair apart), vibrato arriving late; `slide` semitones it falls by over the note."""
    n = int((dur + r) * SR)
    t = tarr(n)
    f = m2f(m) * 2.0 ** (-slide * (t / t[-1]) ** 2 / 12.0) * (1.0 + vib * np.clip(t / 0.8 - 0.4, 0, 1) * np.sin(2 * np.pi * 5.1 * t))
    y = saw(f * 1.0015, n, 0.1) + saw(f * 0.9985, n, 0.6)
    return gm.sweep_lp(y, bright * (0.7 + 0.3 * smooth_env(n, a * 1.6, r))) * smooth_env(n, a, r) * 0.5


def pad(song, notes, bar, beats, gain, bright=700.0, a=1.2, r=1.6, wet=0.7, wob=0.0):
    """A chord held: each note two saws, one an ear."""
    n = int((beats * song.b + r) * SR)
    t = tarr(n)
    for i, m in enumerate(notes):
        f = m2f(m) * (1.0 + wob * np.sin(2 * np.pi * (0.21 + 0.07 * i) * t + i))
        e = smooth_env(n, a, r) * gain
        lp = bright * (0.75 + 0.25 * np.sin(2 * np.pi * t / (beats * song.b) - 1.2))
        for side in (-1, 1):
            y = gm.sweep_lp(saw(f * (1 + side * 0.0022), n, 0.13 * i + 0.3 * side), lp) * e
            put(song.dry, song.s(bar), pan(y, side * 0.7))
            put_mono(song.send, song.s(bar), y * wet * 0.5)


def bass(m, dur, bite=0.25, a=0.02, r=0.12):
    n = int((dur + r) * SR)
    y = sine(m2f(m), n) + bite * sine(m2f(m) * 2, n) + bite * 0.5 * sine(m2f(m) * 3, n)
    return y * smooth_env(n, a, r)


def kalimba(m, dur=1.6):
    n = int(dur * SR)
    t = tarr(n)
    f = m2f(m)
    y = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.5) + 0.35 * np.sin(2 * np.pi * f * 2.01 * t) * np.exp(-t / 0.2) + 0.16 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.05)
    return y * np.minimum(t / 0.003, 1.0) * smooth_env(n, 0.0, 0.2)


def rhodes(m, dur=2.6):
    n = int(dur * SR)
    t = tarr(n)
    f = m2f(m)
    y = np.sin(2 * np.pi * f * t + 0.9 * np.exp(-t / 0.5) * np.sin(2 * np.pi * f * t)) + 0.12 * np.sin(2 * np.pi * f * 7 * t) * np.exp(-t / 0.09)
    return y * np.minimum(t / 0.005, 1.0) * np.exp(-t / (dur * 0.5)) * smooth_env(n, 0, 0.3) * (1 + 0.12 * np.sin(2 * np.pi * 4.2 * t))


def drum(f0, drop, decay, dur=0.9):
    """A skin: a sine that falls onto its note, a second mode above it."""
    n = int(dur * SR)
    t = tarr(n)
    ph = np.cumsum(f0 + drop * np.exp(-t / 0.03)) / SR
    return (np.sin(2 * np.pi * ph) + 0.35 * np.sin(2 * np.pi * ph * 1.59) * np.exp(-t / (decay * 0.4))) * np.exp(-t / decay) * smooth_env(n, 0.001, 0.1)


def tick(f=1900.0, decay=0.018):
    n = int(0.12 * SR)
    t = tarr(n)
    return (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 1.47 * t)) * np.exp(-t / decay) * np.minimum(t / 0.001, 1.0)


def tune(song, notes, bar, voice, gain, p=0.0, up=0, stretch=1.0, wet=0.6, swell=0.0):
    b = 0.0
    for i, (m, beats) in enumerate(notes):
        song.add(voice(m + up, beats * stretch * song.b), bar, b * stretch + swell * song.rng.uniform(0, 0.05), gain * song.rng.uniform(0.88, 1.0), p, wet)
        b += beats


# ---------------------------------------------------------------------------------------------------------------- the songs
def title():
    """16 bars at 72: the tune alone on a piano, then with the building under it, then a second flight of it over the low strings."""
    s = Song(72, 16, seed=11)
    ch = [(40, [52, 59, 64, 67]), (36, [48, 55, 64, 67]), (33, [45, 52, 60, 64]), (35, [47, 54, 57, 63])] * 4
    for i, (b, c) in enumerate(ch):
        s.add(bass(b if b >= 35 else b + 12, 3.6 * s.b, 0.35, 0.05, 0.5), i, 0, 0.20 if i >= 4 else 0.12, wet=0.2)
        for k, m in enumerate([c[0], c[1], c[2], c[3], c[2], c[1], c[2], c[1]]):
            s.add(piano(m, 2.6, 0.8), i, k * 0.5, 0.10 * (1.0 if k else 1.25), -0.25, 0.5)
        if i >= 4:
            pad(s, [m + 12 for m in c[:3]], i, 4, 0.045 if i < 8 else 0.065, 900, 1.0, 1.4)
    pn = lambda m, d: piano(m, max(d * 1.5, 2.2), 0.35)
    second = [(79, 1.5), (78, 0.5), (76, 2), (76, 1.5), (74, 0.5), (72, 2), (72, 1.5), (71, 0.5), (69, 2), (71, 1), (69, 1), (66, 2)]
    tune(s, STAIR, 0, pn, 0.30, 0.15)
    tune(s, [(69, 1.5), (71, 0.5), (72, 2), (71, 4)], 2, pn, 0.27, 0.15)
    tune(s, STAIR, 4, pn, 0.30, 0.15)
    tune(s, [(69, 1.5), (71, 0.5), (76, 2), (75, 4)], 6, pn, 0.28, 0.15)
    bw = lambda m, d: bowed(m, d, 1500, a=0.25, r=0.5)
    tune(s, second, 8, bw, 0.13, -0.1, wet=0.8)
    tune(s, second, 8, pn, 0.16, 0.2, up=12)
    tune(s, STAIR, 12, bw, 0.12, -0.1, wet=0.8)
    tune(s, [(69, 1.5), (71, 0.5), (72, 2), (71, 4)], 14, pn, 0.24, 0.15)
    for bar in (4, 8, 12):
        s.add(drum(48, 60, 0.6, 1.6), bar, 0, 0.35, wet=0.8)
    return s.done(-18.5, 3.2, 0.55)


def afternoon():
    """The second character's floors: A minor, a low piano figure that will not sit still (5 against the 4 of the bar), the tune in scraps."""
    s = Song(76, 16, seed=21)
    ch = [[45, 52, 57, 60], [41, 53, 57, 60], [38, 53, 57, 62], [40, 52, 56, 59]]
    for i in range(16):
        c = ch[(i // 2) % 4]
        if i % 2 == 0:
            pad(s, [c[1], c[2], c[3], c[3] + 7 if (i // 2) % 4 != 3 else c[2] + 13], i, 8, 0.05, 620, 1.8, 2.2)
            s.add(bass(c[0] if c[0] > 39 else c[0] + 12, 7 * s.b, 0.4, 0.3, 1.0), i, 0, 0.13, wet=0.3)
    root = [45, 45, 41, 41, 50, 50, 52, 52] * 2
    k = 0
    while k * 0.625 < 64 - 0.1:
        bt = k * 0.625
        bar = int(bt // 4)
        m = root[bar] + [0, 7, 12, 7, 15 if root[bar] != 52 else 16][k % 5]
        s.add(piano(m, 1.4, 0.95), 0, bt, 0.10 + 0.04 * (k % 5 == 0), -0.3 + 0.12 * (k % 5), 0.35)
        k += 1
    pn = lambda m, d: piano(m, max(2.4, d * 1.6), 0.45)
    tune(s, STAIR[:3], 2, pn, 0.20, 0.3, up=5 - 12 + 12)
    tune(s, STAIR[3:], 5, pn, 0.18, 0.35, up=5)
    tune(s, STAIR[:3], 10, lambda m, d: bowed(m, d, 1100), 0.09, -0.35, up=-7, wet=0.9)
    tune(s, [(77, 3), (76, 5)], 14, pn, 0.16, 0.3)
    for i in range(16):
        s.add(drum(55, 40, 0.22, 0.6), i, 0, 0.13, wet=0.4)
        if i % 4 == 3:
            s.add(drum(62, 40, 0.18, 0.5), i, 2.5, 0.09, 0.2, 0.4)
    return s.done(-21.0, 2.6, 0.5)


def night():
    """The third: hardly there. A drone that leans, glass far up, something bowed a long way off, a slow heart every other bar."""
    s = Song(54, 12, seed=31)
    n, t = s.n, tarr(s.n)
    secs = s.n / SR
    for m, g, c in ((40, 0.12, 2), (47, 0.07, 3), (52, 0.05, 5), (53, 0.03, 1)):
        f = round(m2f(m) * secs) / secs
        lfo = 0.6 + 0.4 * np.sin(2 * np.pi * c * t / secs + m)
        for side in (-1, 1):
            y = (np.sin(2 * np.pi * (f + side * round(0.12 * secs) / secs) * t) + 0.4 * np.sin(4 * np.pi * f * t) + 0.16 * np.sin(6 * np.pi * f * t)) * lfo * g
            put(s.dry, 0, pan(y, side * 0.6))
    for bar, beat, m, p in ((0, 2, 88, .5), (1, 1, 83, -.5), (2, 3, 84, .2), (4, 0, 88, -.4), (4, 1.5, 86, .4), (4, 2, 83, .1), (6, 2, 89, .6), (7, 0, 83, -.6), (8, 3, 79, 0), (10, 0, 84, .5), (10, 1.5, 83, -.3), (10, 2, 79, .3)):
        s.add(fm_bell(m2f(m), 4.5, 1.1, 2.76), bar, beat, 0.055, p, 1.4)
    for bar, m, sl, p in ((3, 64, 1.0, -.7), (5, 59, 0.0, .7), (8, 65, 1.0, .5), (11, 52, 0.0, -.4)):
        s.add(bowed(m, 5.0, 700, 0.007, 1.8, 2.4, sl), bar, 0, 0.055, p, 1.5)
    for bar in range(0, 12, 2):
        s.add(drum(46, 26, 0.16, 0.6), bar, 0, 0.20, wet=0.35)
        s.add(drum(52, 26, 0.12, 0.5), bar, 0.42, 0.13, wet=0.35)
    return s.done(-22.5, 4.2, 0.8, hi=7000)


def rot():
    """Floors 20-13: three in a bar, seasick. A bellows organ whose pitch wanders, the tune bent flat, bubbles low down."""
    s = Song(63, 16, 3, seed=41)
    ch = [[38, 57, 62, 65], [37, 56, 61, 65], [36, 55, 60, 63], [38, 57, 61, 64]]
    for i in range(0, 16, 2):
        c = ch[(i // 2) % 4]
        pad(s, c[1:], i, 6, 0.05, 560, 0.9, 1.4, wob=0.0065)
        s.add(bass(c[0], 5.2 * s.b, 0.6, 0.3, 0.9), i, 0, 0.15, wet=0.3)
    for i in range(16):
        c = ch[(i // 2) % 4]
        for b in (1, 2):
            for m in c[1:3]:
                s.add(piano(m + 0.13 * s.rng.uniform(-1, 1), 0.9, 1.0), i, b + 0.03 * b, 0.065, -0.3 + 0.2 * b, 0.4)
    bend = lambda m, d: bowed(m, d, 950, 0.011, 0.2, 0.5, 0.45)
    tune(s, [(74, 1.5), (73, .5), (69, 1), (70, 1.5), (69, .5), (65, 1)], 2, bend, 0.085, 0.3, wet=0.9)
    tune(s, [(77, 1.5), (76, .5), (73, 1), (74, 1.5), (72, .5), (68, 1)], 6, bend, 0.08, -0.3, wet=0.9)
    tune(s, [(74, 1.5), (73, .5), (69, 1), (70, 1.5), (69, .5), (65, 1)], 10, lambda m, d: fm_bell(m2f(m) * 0.985, 2.4, 1.8, 1.41), 0.07, 0.4, wet=1.0)
    for _ in range(26):                                     # bubbles: a sine that jumps up as it bursts
        n = int(s.rng.uniform(0.07, 0.16) * SR)
        f = s.rng.uniform(110, 260) * (1 + 1.1 * (tarr(n) / tarr(n)[-1]) ** 2)
        s.add(sine(f, n) * np.hanning(n), 0, s.rng.uniform(0, 47), 0.10, s.rng.uniform(-.7, .7), 0.5)
    return s.done(-20.5, 2.4, 0.5, hi=6500)


def overgrown():
    """Floors 12-6: pretty, and wrong. Plucked wood in fives over a pad in fours, all of it in a key that never lands (F sharp, raised fourth)."""
    s = Song(84, 20, seed=51)
    ch = [[42, 54, 61, 68, 70], [44, 56, 60, 66, 70], [39, 58, 61, 66, 68], [41, 56, 60, 63, 71]]
    for i in range(0, 20, 5):
        c = ch[(i // 5) % 4]
        pad(s, c[1:], i, 20, 0.036, 760, 3.2, 3.5, wet=1.0)
        s.add(bass(c[0], 17 * s.b, 0.4, 1.5, 2.0), i, 0, 0.10, wet=0.3)
    pat = [0, 7, 14, 6, 9]
    for k in range(160):
        bt = k * 0.5
        sect = int(bt // 20)
        if (k * 7) % 11 in (3, 8):
            continue                                        # it breathes: gaps that never fall in the same place twice
        base = [66, 68, 63, 65][sect % 4]
        s.add(kalimba(base + pat[k % 5] + (12 if k % 13 == 0 else 0)), 0, bt + 0.02 * s.rng.uniform(0, 1), 0.075 * s.rng.uniform(0.6, 1), 0.7 * np.sin(k * 1.3), 0.7)
    kb = lambda m, d: kalimba(m, 2.4)
    tune(s, STAIR, 3, kb, 0.13, 0.0, up=2, wet=1.0)
    tune(s, STAIR, 13, lambda m, d: bowed(m, d, 1300, 0.006), 0.05, 0.2, up=-10, wet=1.1)
    for bar in (0, 5, 10, 15):
        s.add(drum(46, 30, 0.5, 1.4), bar, 0, 0.2, wet=0.9)
    return s.done(-21.0, 3.4, 0.65)


def last_floors():
    """Floors 5-1: a march, low. Skins in the dark, the tune underneath in the cellos, a note above it that creeps up and will not come down."""
    s = Song(80, 16, seed=61)
    roots = [37, 37, 37, 38, 37, 37, 40, 38] * 2
    for i, r in enumerate(roots):
        for b, g in ((0, 1.0), (1.5, 0.45), (2, 0.7), (3.5, 0.5)):
            s.add(drum(52, 80, 0.30, 0.9), i, b, 0.36 * g, -0.1, 0.5)
        if i % 2:
            for j in range(3):
                s.add(drum(84 + 10 * j, 60, 0.12, 0.5), i, 3 + j / 3.0, 0.15 + 0.03 * j, 0.4 - 0.4 * j, 0.6)
        for b in range(8):
            s.add(bowed(r + 12, 0.24, 520 + 25 * i, 0, 0.02, 0.07), i, b * 0.5, 0.13 * (1.0 if b % 4 == 0 else 0.62), 0.12, 0.25)
    low = lambda m, d: bowed(m, d, 1000, 0.004, 0.12, 0.4)
    for bar in (4, 12):
        tune(s, STAIR, bar, low, 0.15, -0.25, up=-27, wet=0.6)
        tune(s, STAIR, bar + 2, low, 0.15, -0.25, up=-26, wet=0.6)
    for i, m in enumerate([73, 74, 74, 75, 73, 74, 75, 77]):
        s.add(bowed(m, 2 * 4 * s.b - 0.8, 1500, 0.006, 1.6, 1.4), i * 2, 0, 0.034 + 0.003 * i, 0.5, 1.0)
    return s.done(-19.0, 2.6, 0.5)


def refuge():
    """The merchant, the maintenance room, the lift: somewhere the door shuts. G major with the kettle on; a music box remembers the tune and it is a kind one."""
    s = Song(70, 16, seed=71)
    ch = [[43, 59, 62, 66], [40, 59, 62, 67], [36, 59, 64, 67], [38, 57, 60, 66], [43, 59, 62, 66], [47, 57, 62, 66], [36, 60, 64, 67], [38, 60, 62, 66]] * 2
    for i, c in enumerate(ch):
        s.add(bass(c[0], 1.8 * s.b, 0.35, 0.02, 0.3), i, 0, 0.20, wet=0.15)
        s.add(bass(c[0] + 7, 0.9 * s.b, 0.35, 0.02, 0.2), i, 2.5, 0.12, wet=0.15)
        for b, g in ((0, 1.0), (1.5, 0.6), (3, 0.75)):
            for k, m in enumerate(c[1:]):
                s.add(rhodes(m), i, b + 0.018 * k, 0.085 * g, -0.2, 0.35)
        if i % 4 == 0:
            pad(s, c[1:], i, 16, 0.014, 800, 3, 3)
    box = lambda m, d: fm_bell(m2f(m), 2.6, 0.8, 4.0)
    kind = [(83, 1.5), (81, .5), (79, 2), (79, 1.5), (78, .5), (74, 2), (76, 1.5), (78, .5), (79, 2), (78, 3), (74, 1)]
    tune(s, kind, 4, box, 0.10, 0.35, wet=0.6)
    tune(s, kind, 12, lambda m, d: rhodes(m - 12, 3), 0.15, 0.2, wet=0.5)
    tune(s, kind, 12, box, 0.05, 0.4, wet=0.8)
    for i in range(16):
        s.add(tick(1500, 0.012), i, 1, 0.030, 0.3, 0.3)
        s.add(tick(1300, 0.012), i, 3, 0.030, 0.3, 0.3)
    return s.done(-21.0, 1.9, 0.4, hi=6500)


def hunted():
    """Several of them after you: the breach's key (E, the flat second) at a run. Skins and a bowed bass that never stops; the tune only as three falling stabs."""
    s = Song(126, 16, seed=81)
    ost = [40, 40, 47, 40, 41, 40, 46, 40]
    for i in range(16):
        lift = i / 15.0
        for b in range(8):
            s.add(bowed(ost[b] + (0 if i % 8 < 6 else 1), 0.15, 700 + 900 * lift, 0, 0.012, 0.05), i, b * 0.5, 0.20 * (1 if b % 2 == 0 else 0.72), 0.15 * (-1) ** b, 0.15)
        for b, g in ((0, 1), (0.75, .55), (1.5, .8), (2.5, .7), (3, .5)):
            s.add(drum(54, 95, 0.17, 0.5), i, b, 0.46 * g, 0, 0.2)
        for b in ((3.5, 3.75) if i % 4 != 3 else (2, 2.33, 2.66, 3, 3.33, 3.66)):
            s.add(drum(98 + 9 * b, 70, 0.10, 0.35), i, b, 0.20, 0.5 - 0.25 * b, 0.35)
        if i >= 4:
            for b in range(8):
                s.add(tick(1700, 0.010), i, b * 0.5 + 0.25, 0.022, -0.4, 0.2)
        if i % 4 == 0:
            for j, m in enumerate((64, 65, 71)):
                s.add(bowed(m, 1.1, 2200, 0.004, 0.02, 0.5), i, 0, 0.075, -0.5 + 0.5 * j, 0.8)
    st = lambda m, d: bowed(m, d, 2000, 0.004, 0.03, 0.2)
    for bar in (6, 10, 14):
        tune(s, [(76, .75), (74, .75), (71, 2.0)], bar, st, 0.10, 0.2, up=-12 if bar == 6 else 0, wet=0.7)
        tune(s, [(77, .75), (76, .75), (72, 2.0)], bar + 1, st, 0.09, -0.2, up=-12 if bar == 6 else 0, wet=0.7)
    return s.done(-17.0, 1.5, 0.3)


def after():
    """Somebody did not get out: the tune, slowly, on a piano in an empty room."""
    s = Song(56, 12, seed=91)
    ch = [[40, 52, 59], [36, 52, 60], [45, 52, 60], [47, 54, 59]] * 3
    for i, c in enumerate(ch):
        for k, m in enumerate(c):
            s.add(piano(m, 4.8, 0.9), i, k * 0.5, 0.15, -0.25, 0.7)
        s.add(piano(c[1] + 12 if i % 4 != 3 else 63, 3.5, 0.9), i, 2, 0.08, -0.1, 0.7)
        if i >= 4:
            pad(s, [m + 12 for m in c[1:]], i, 4, 0.028, 600, 1.6, 2.2)
    pn = lambda m, d: piano(m, 4.5, 0.55)
    tune(s, STAIR, 0, pn, 0.25, 0.15, wet=0.9)
    tune(s, [(69, 1.5), (71, .5), (72, 2), (71, 4)], 2, pn, 0.22, 0.15, wet=0.9)
    tune(s, STAIR, 4, pn, 0.25, 0.15, up=0, wet=0.9)
    tune(s, [(67, 1.5), (69, .5), (66, 6)], 6, pn, 0.20, 0.15, wet=0.9)
    tune(s, STAIR, 8, lambda m, d: bowed(m, d, 900, a=0.5), 0.07, 0.1, up=-12, wet=1.0)
    tune(s, [(64, 4)], 11, pn, 0.18, 0.1, wet=0.9)
    return s.done(-21.5, 3.6, 0.65)


def way_out():
    """The lobby, and getting out: the tune turned round. It climbs (G B C, B D E), C major under it, and more joins in as it goes."""
    s = Song(84, 16, seed=101)
    ch = [[36, 55, 60, 64], [43, 55, 59, 62], [45, 57, 60, 64], [41, 57, 60, 65]] * 4
    for i, c in enumerate(ch):
        pad(s, c[1:], i, 4, 0.035 + 0.02 * (i >= 8), 800 + 60 * i, 0.7, 1.2)
        s.add(bass(c[0], 3.4 * s.b, 0.4, 0.03, 0.4), i, 0, 0.18, wet=0.2)
        for k in range(8):
            m = [c[1], c[2], c[3], c[1] + 12, c[3], c[2], c[3], c[1] + 12][k]
            s.add(piano(m, 1.7, 0.6), i, k * 0.5, 0.09, 0.25 * np.sin(k), 0.4)
        if i >= 4:
            s.add(drum(54, 60, 0.28, 0.8), i, 0, 0.26, wet=0.4)
            s.add(drum(54, 60, 0.28, 0.8), i, 2.5, 0.14, wet=0.4)
    climb = [(67, 1.5), (71, .5), (72, 2), (71, 1.5), (74, .5), (76, 2), (76, 1.5), (77, .5), (79, 2), (77, 2), (74, 2)]
    pn = lambda m, d: piano(m, max(2.5, d * 1.5), 0.35)
    tune(s, climb, 0, pn, 0.24, 0.1)
    tune(s, climb, 4, lambda m, d: bowed(m, d, 1500, a=0.2), 0.09, -0.2, wet=0.8)
    tune(s, climb, 8, pn, 0.20, 0.15, up=12)
    tune(s, climb, 8, lambda m, d: bowed(m, d, 1700, a=0.2), 0.10, -0.2, wet=0.8)
    tune(s, climb, 12, lambda m, d: bowed(m, d, 1400, a=0.2), 0.09, -0.2, wet=0.8)
    tune(s, climb, 12, pn, 0.18, 0.15)
    return s.done(-19.0, 2.6, 0.5)


def fallen():
    """The moment of dying: a low skin, the last three notes of the stair, and the floor."""
    s = Song(60, 6, seed=111)
    s.add(drum(44, 90, 0.9, 2.6), 0, 0, 0.6, wet=0.9)
    for i, (m, b) in enumerate(((64, 0.1), (62, 0.9), (59, 1.8))):
        s.add(piano(m, 4.0, 0.7), 0, b, 0.34 - 0.03 * i, 0.1, 0.8)
        s.add(piano(m - 24, 4.0, 0.9), 0, b, 0.16, -0.1, 0.8)
    for m in (40, 47, 52, 53):
        s.add(bowed(m, 3.0, 600, 0.004, 0.6, 2.6, 0.5), 0, 1.0, 0.06, 0.0, 0.8)
    n = int(6.5 * SR)
    wet = gm.reverb_stereo(s.send, 3.0, 5, ((60, 400, 3.2), (400, 2200, 2.0), (2200, 5000, 0.6)))
    x = gm.mix_wet(s.dry, wet, 0.6)[:n]
    x[:, 0] = audiolib.hp(x[:, 0], SR, 34.0) if hasattr(audiolib, "hp") else x[:, 0]
    x[:, 1] = audiolib.hp(x[:, 1], SR, 34.0) if hasattr(audiolib, "hp") else x[:, 1]
    x *= smooth_env(n, 0.0, 2.0)[:, None]
    return gm.master(x, -19.0, -3.0)


def sting(notes, secs, rms, hall=2.0, peak=-3.0):
    """A one-shot: [(sound, at seconds, gain, pan, wet)] in a hall, faded out at its end."""
    s = Song(60, 4, seed=121)
    for x, at, g, p, w in notes:
        s.add(x, 0, at, g, p, w)
    n = int(secs * SR)
    wet = gm.reverb_stereo(s.send, hall, 7, ((60, 400, hall * 1.1), (400, 2200, hall * 0.8), (2200, 5000, 0.6)))
    x = gm.mix_wet(s.dry, wet, 0.6)[:n]
    x = np.stack([audiolib.hp(x[:, c], SR, 34.0) for c in (0, 1)], axis=1) * smooth_env(n, 0.0, secs * 0.4)[:, None]
    return gm.master(x, rms, peak)


def quest_new():
    """Somebody has asked something of you: the first flight of the stair, left hanging."""
    return sting([(piano(m, 2.6, 0.45), i * 0.19, 0.3, 0.1 * i, 0.7) for i, m in enumerate((64, 71, 74))] + [(fm_bell(m2f(83), 2.4, 0.8, 4.0), 0.57, 0.1, 0.3, 1.0), (bass(40, 1.6, 0.4, 0.02, 0.8), 0, 0.2, 0, 0.4)], 3.2, -20.0)


def quest_step():
    """What you are after has changed: two notes of it."""
    return sting([(piano(m, 1.8, 0.55), i * 0.17, 0.3, 0.1 * i, 0.6) for i, m in enumerate((71, 76))], 2.0, -22.0, 1.5)


def quest_done():
    """It is done: the stair climbed, onto a major chord."""
    return sting([(piano(m, 3.2, 0.35), i * 0.15, 0.27, 0.12 * i - 0.2, 0.7) for i, m in enumerate((67, 71, 74, 79))] + [(rhodes(m, 3.4), 0.6, 0.16, 0, 0.6) for m in (55, 62, 67, 71)]
                 + [(fm_bell(m2f(91), 2.6, 0.7, 4.0), 0.62, 0.08, 0.3, 1.0), (bass(43, 2.2, 0.4, 0.02, 0.9), 0.6, 0.24, 0, 0.4)], 4.0, -19.0)


def met():
    """The first of its kind to come for you: low strings leaning into the flat second, and a skin."""
    return sting([(drum(44, 90, 0.7, 2.0), 0.42, 0.5, 0, 0.8)] + [(bowed(m, 1.3, 1500, 0.006, 0.4, 1.0, -0.35), 0, 0.12, p, 0.8) for m, p in ((40, 0), (41, .3), (52, -.4), (53, .4), (59, -.6), (65, .6))], 3.4, -17.0, 2.4)


SONGS = {"title": (title, "title_loop"), "afternoon": (afternoon, "afternoon_loop"), "night": (night, "night_loop"), "rot": (rot, "rot_loop"), "overgrown": (overgrown, "overgrown_loop"),
         "last_floors": (last_floors, "last_floors_loop"), "refuge": (refuge, "refuge_loop"), "hunted": (hunted, "hunted_loop"), "after": (after, "after_loop"), "way_out": (way_out, "way_out_loop"),
         "fallen": (fallen, "fallen_hit"), "quest_new": (quest_new, "quest_new_hit"), "quest_step": (quest_step, "quest_step_hit"), "quest_done": (quest_done, "quest_done_hit"), "met": (met, "met_hit")}


def make(key, wav_dir=None):
    fn, name = SONGS[key]
    gm.encode(os.path.join(gm.OUT, name + ".ogg"), fn(), wav_dir, name)


if __name__ == "__main__":
    wav = sys.argv[sys.argv.index("--wav") + 1] if "--wav" in sys.argv else None
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else list(SONGS)
    with ProcessPoolExecutor(3) as ex:
        for f in [ex.submit(make, k, wav) for k in only]:
            f.result()

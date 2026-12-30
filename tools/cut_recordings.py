#!/usr/bin/env python3
"""The creatures' voices and the fire, CUT FROM RECORDINGS (round 60; the owner's yes to recorded sounds, 2026-12-24).

Until then every one of the things moaned with the same four synthesised moans at a different pitch, the plants included, and the fire was filtered noise. This file is the one place that says what each
sound is made of: which recording, which seconds of it, how far it is slowed or sped up, what is laid over it. `RECIPES` is the list to change when a sound is wrong.

WHERE THE RECORDINGS COME FROM. The FSD50K collection (Freesound's own open research set, https://zenodo.org/records/4060432), only the clips whose own licence is CC0 (public domain: a commercial game
may use them, changed or not, with no credit owed; we credit them all the same). Every clip's own page was read first: one that says it was built out of somebody else's sounds was left out, whatever its licence.
The recordings are NOT in the repository (70 MB): `CLIPS` names every one, and `--fetch` says how to get them again.

  python3 -I tools/cut_recordings.py --src <folder of <id>/<id>.wav> [name ...]   cut everything (or only the names given), print what was made, write the credits
  python3 tools/cut_recordings.py --check        THE GATE: every file in assets/audio/creatures and every recorded fire sound has a recipe and the other way round, and the credits are up to date
  python3 tools/cut_recordings.py --list         what each sound is made of
  python3 tools/cut_recordings.py --fetch        the addresses of the recordings (one at a time, with a pause: the host limits how often it may be asked)

HOW A SOUND IS MADE. Each layer is cut, given its own pitch (`rate`: under 1 = slower AND lower, which is what makes a throat bigger), filtered, brought to one loudness (the level of its loudest 0.3 s, weighted
the way the ear hears it: `loudness`) and mixed at the level the recipe gives it; the mix is put in one small hard room (the same for every creature: they are in the same building),
held under a peak ceiling with a soft limiter and brought to the loudness its EVENT is meant to have (`LOUD`), so the numbers in scripts/enemy_voice.gd are honest: 0 dB there is the same loudness for
every kind. Nobody could LISTEN to these when they were made: they were chosen and checked by measurement and by spectrogram (docs/AUDIO.md, "The recorded sounds"). The owner's ear is the test.

Needs numpy + scipy. The recordings are untrusted files: only their samples are read (the wave module), and the script is meant to be run with -I when it reads them.
"""
import hashlib
import os
import sys
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import numpy as np  # noqa: E402
from fractions import Fraction  # noqa: E402
from scipy import signal  # noqa: E402

import audiolib as al  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
LICENCE = os.path.join(AUDIO, "LICENSE.md")
SR = 22050                    # what the game's own one-shots are written at; nothing here needs more than 8 kHz
SRC_SR = 44100
CEILING = 0.79                # linear peak (-2 dBFS): the audit's budget is -0.5
CREST = 12.0                  # dB: how far a layer's peaks may stand over its own loudness
BEGIN, END = "<!-- recorded sounds: written by tools/cut_recordings.py -->", "<!-- end of the recorded sounds -->"

# How loud each event is meant to be: the K-weighted level of its loudest 0.3 s. (The synthesised moans these replace measured -11 to -12.5 and the shuffle -22.)
LOUD = {"idle": -14.0, "breath": -19.0, "spot": -11.5, "strike": -12.0, "hurt": -12.5, "death": -12.0, "creak": -19.0, "splat": -13.5, "blow": -12.5, "burst": -10.5, "shriek": -11.0, "slash": -11.0,
        "lash": -14.0, "cry": -14.0, "fret": -20.0, "giggle": -17.0, "effort": -16.5, "pain": -12.5, "hit": -11.5, "swing": -17.0, "fall": -13.5, "step": -19.0, "hand": -18.0, "far": -25.0, "loop": -17.0, "soft": -17.0, "fire": -11.0, "whoosh": -13.0}


def L(clip, t0, t1, rate=1.0, db=0.0, at=0.0, hp=60.0, lp=None, fin=0.006, fout=0.05, glide=None, clean=None, drive=0.0):
    """One layer: seconds t0..t1 of a recording at `rate`, `db` against the sound's first layer, starting `at` seconds in. glide=(r0, r1): the rate slides. clean=(a, b): the seconds of the same
    recording that hold only its background, taken out of the layer. drive = dB pushed into a soft limiter, which gives a very low voice the overtones a laptop's speakers can play."""
    return dict(clip=clip, t0=t0, t1=t1, rate=rate, db=db, at=at, hp=hp, lp=lp, fin=fin, fout=fout, glide=glide, clean=clean, drive=drive)


def R(event, *layers, room=-17.0, hi=7000.0, loop=None, loud=None, hall=False):
    """One sound. room = how far under the dry sound the room sits (None: none). loop = seconds of a seamless loop. hall: the room is the stairwell."""
    return dict(hall=hall, event=event, layers=layers, room=room, hi=hi, loop=loop, loud=LOUD[event] if loud is None else loud)


C = "creatures/"
F = "fire/"
B = "baby/"
P = "body/"           # people's own noises (round 78)
X = "fight/"          # what a blow does
H = "foley/"          # feet, hands, and the building itself
S = "story/"          # what somebody hears once

RECIPES = {
    # ---------------------------------------------------------------- people SCREAMING (owner: "it needs to be more of a real scream"): Mr Hale, down the stairwell; the neighbour in quest 006, a man or a woman
    S + "scream_far": R("pain", L(222589, 0.0, 1.66, 0.94, hp=140, fin=0.03, fout=0.14), room=-5.0, hi=4600.0, loud=-13.0, hall=True),
    S + "scream_man": R("pain", L(104035, 0.06, 3.30, 1.0, hp=120, fin=0.02, fout=0.4), room=-10.0, hi=5000.0, loud=-13.0),
    S + "scream_woman": R("pain", L(222537, 0.02, 2.66, 1.0, hp=160, fin=0.03, fout=0.3), room=-10.0, hi=5000.0, loud=-13.0),
    # ---------------------------------------------------------------- the SERVANT: a man's throat, tired and hollow
    C + "standard_idle_1": R("idle", L(196721, 0.20, 3.62, 0.92)),
    C + "standard_idle_2": R("idle", L(196718, 0.18, 2.30, 0.95)),
    C + "standard_idle_3": R("idle", L(196723, 0.03, 3.48, 0.88, hp=80)),
    C + "standard_idle_4": R("breath", L(396048, 0.30, 2.36, 0.84, fin=0.08, fout=0.25)),
    C + "standard_idle_5": R("breath", L(426229, 4.45, 5.65, 0.82, fin=0.25, fout=0.35, clean=(2.75, 3.10)), L(426229, 7.15, 8.25, 0.80, at=1.75, fin=0.25, fout=0.35, clean=(2.75, 3.10))),
    C + "standard_spot_1": R("spot", L(196720, 0.18, 0.98, 0.84, fout=0.12), L(218894, 6.12, 6.74, 0.80, db=-6)),
    C + "standard_spot_2": R("spot", L(196723, 0.03, 1.55, 1.04, hp=80, fout=0.25)),
    C + "standard_strike_1": R("strike", L(218895, 9.70, 10.14, 0.80)),
    C + "standard_strike_2": R("strike", L(218895, 0.00, 0.52, 0.86)),
    C + "standard_strike_3": R("strike", L(218894, 10.52, 11.24, 0.82)),
    C + "standard_hurt_1": R("hurt", L(218894, 0.00, 0.58, 0.84)),
    C + "standard_hurt_2": R("hurt", L(218894, 2.28, 2.62, 0.82)),
    C + "standard_hurt_3": R("hurt", L(218894, 4.02, 4.52, 0.84)),
    C + "standard_hurt_4": R("hurt", L(218894, 8.02, 8.32, 0.82)),
    C + "standard_death_1": R("death", L(166124, 0.34, 2.42, 0.82, fout=0.3)),
    C + "standard_death_2": R("death", L(166124, 2.46, 3.66, 0.78, fout=0.25), L(396048, 0.5, 2.3, 0.8, db=-9, at=0.9, fin=0.2, fout=0.4)),

    # ---------------------------------------------------------------- the OVERGROWN SERVANT: the same throat with its mouth full of leaves
    C + "overgrown_idle_1": R("idle", L(196718, 0.18, 2.30, 0.74, lp=1700), L(13837, 0.95, 1.90, 0.62, db=-9, at=0.5), L(411070, 0.40, 2.40, 1.0, db=-15, hp=500, fin=0.2, fout=0.4)),
    C + "overgrown_idle_2": R("idle", L(196721, 0.20, 3.00, 0.72, lp=1500, fout=0.3), L(354097, 0.55, 2.10, 0.7, db=-13, at=0.8, hp=150)),
    C + "overgrown_idle_3": R("breath", L(396048, 0.30, 2.36, 0.66, lp=2400, fin=0.1, fout=0.3), L(411070, 3.0, 5.2, 0.9, db=-9, hp=500, fin=0.3, fout=0.5)),
    C + "overgrown_spot_1": R("spot", L(196720, 0.18, 0.98, 0.68, lp=2200, fout=0.12), L(354095, 0.04, 0.55, 0.75, db=-5, hp=90)),
    C + "overgrown_wake_1": R("spot", L(354095, 0.04, 0.60, 0.62, hp=90), L(354098, 7.72, 8.75, 0.8, db=-2, at=0.22, hp=150), L(411070, 0.35, 1.95, 1.0, db=-3, hp=450, fout=0.4),
                              L(196721, 1.80, 3.50, 0.70, db=-4, at=0.35, lp=1500, fin=0.1, fout=0.3)),
    C + "overgrown_strike_1": R("strike", L(218895, 9.70, 10.14, 0.66, lp=2600), L(13837, 1.15, 1.75, 0.95, db=-6, hp=90)),
    C + "overgrown_strike_2": R("strike", L(218894, 10.52, 11.24, 0.68, lp=2600), L(354097, 1.90, 2.15, 0.8, db=-6, hp=120)),
    C + "overgrown_hurt_1": R("hurt", L(354095, 0.04, 0.45, 0.80, hp=90), L(218894, 0.00, 0.58, 0.68, db=-3, at=0.03, lp=2400)),
    C + "overgrown_hurt_2": R("hurt", L(354098, 6.44, 6.95, 0.85, hp=120), L(218894, 4.02, 4.52, 0.68, db=-3, at=0.03, lp=2400)),
    C + "overgrown_death_1": R("death", L(166124, 0.34, 2.42, 0.68, lp=1900, fout=0.3), L(354098, 7.72, 9.20, 0.75, db=-3, at=0.45, hp=120, fout=0.3), L(411070, 6.30, 8.20, 1.0, db=-7, at=1.0, hp=450, fin=0.1, fout=0.7)),

    # ---------------------------------------------------------------- the DEEP: a chest the size of a wardrobe
    C + "big_idle_1": R("idle", L(185069, 0.28, 2.34, 0.82, hp=70, drive=12)),
    C + "big_idle_2": R("idle", L(185069, 3.96, 5.98, 0.80, hp=70, drive=12)),
    C + "big_idle_3": R("idle", L(185069, 11.28, 13.86, 0.84, hp=70, drive=12)),
    C + "big_idle_4": R("idle", L(185069, 15.76, 17.56, 0.78, hp=70, drive=12)),
    C + "big_spot_1": R("spot", L(202072, 0.30, 2.62, 0.80, hp=75, fin=0.05, fout=0.2, drive=16), L(185069, 7.46, 9.36, 0.78, db=-3, at=0.35, hp=70, drive=12)),
    C + "big_strike_1": R("strike", L(202066, 3.06, 4.05, 0.78, hp=75, fout=0.2, drive=14), L(389615, 0.0, 1.0, 0.9, db=-3)),
    C + "big_strike_2": R("strike", L(202066, 4.42, 5.25, 0.74, hp=75, fout=0.2, drive=14), L(389617, 0.0, 1.0, 0.8, db=-3)),
    C + "big_hurt_1": R("hurt", L(345731, 0.92, 1.72, 0.86, hp=60, drive=8)),
    C + "big_hurt_2": R("hurt", L(389617, 0.0, 1.05, 0.76, hp=60, fout=0.2, drive=8), L(218895, 5.74, 6.18, 0.62, db=-4)),
    C + "big_death_1": R("death", L(320345, 2.92, 5.68, 0.80, hp=60, fout=0.4, drive=10), L(185069, 11.28, 13.86, 0.68, db=-4, at=1.0, hp=60, fin=0.2, fout=0.5, drive=10)),

    # ---------------------------------------------------------------- the BLOATED: a skin full of water, and something pig-like under it
    C + "crawler_idle_1": R("idle", L(426229, 4.45, 5.65, 0.52, fin=0.25, fout=0.6, clean=(2.75, 3.10)), L(167454, 0.98, 2.00, 0.46, db=-3, fin=0.05, fout=0.2), L(233173, 0.72, 1.60, 0.62, db=-7, at=1.2)),
    C + "crawler_idle_2": R("idle", L(426229, 7.15, 8.25, 0.46, fin=0.3, fout=0.7, clean=(2.75, 3.10)), L(167454, 3.30, 4.60, 0.50, db=-2, at=0.1, fout=0.2)),
    C + "crawler_idle_3": R("idle", L(233170, 0.0, 0.84, 0.64), L(167454, 0.30, 0.82, 0.7, db=-5, at=0.9)),
    C + "crawler_spot_1": R("spot", L(233171, 0.20, 1.12, 0.74), L(269111, 0.40, 1.60, 0.9, db=-9, hp=200)),
    C + "crawler_strike_1": R("strike", L(233172, 0.05, 1.10, 0.86), L(160350, 8.48, 9.30, 0.95, db=-7, hp=200)),
    C + "crawler_strike_2": R("strike", L(233170, 0.0, 0.84, 0.82), L(160350, 7.32, 7.94, 0.95, db=-7, hp=200)),
    C + "crawler_hurt_1": R("hurt", L(233173, 0.72, 1.45, 0.82), L(148972, 0.14, 0.60, 0.85, db=-6, hp=120)),
    C + "crawler_hurt_2": R("hurt", L(148972, 0.14, 0.60, 0.70, hp=120), L(233172, 0.05, 0.65, 0.95, db=-3)),
    C + "crawler_burst_1": R("burst", L(361030, 0.0, 0.60, 0.72, hp=45), L(360942, 0.0, 0.45, 0.85, db=-4, at=0.06), L(234235, 1.02, 1.25, 0.9, db=-10, at=0.02), L(209576, 0.06, 1.08, 0.72, db=-7, at=0.22, hp=90),
                             L(402402, 0.0, 0.32, 0.8, db=-9, at=0.38)),
    C + "crawler_burst_2": R("burst", L(360942, 0.0, 0.45, 0.68, hp=45), L(361030, 0.0, 0.60, 0.9, db=-3, at=0.08), L(234235, 3.52, 3.88, 0.85, db=-11, at=0.03), L(209576, 0.30, 1.08, 0.66, db=-7, at=0.30, hp=90)),

    # ---------------------------------------------------------------- the ROT SERVANT: the Servant's throat with something loose in it; it breathes IN when it has the scent
    C + "rotten_idle_1": R("idle", L(196721, 0.20, 3.00, 0.66, lp=2000, fout=0.3), L(167454, 0.98, 2.20, 0.60, db=-7, at=0.6, fout=0.2)),
    C + "rotten_idle_2": R("idle", L(196718, 0.18, 2.30, 0.68, lp=1900), L(209576, 0.30, 1.08, 0.60, db=-12, at=1.1, hp=90, fin=0.1, fout=0.3)),
    C + "rotten_idle_3": R("breath", L(396048, 0.30, 2.36, 0.60, lp=2200, fin=0.1, fout=0.3), L(167454, 3.30, 4.60, 0.55, db=-8, at=0.9, fout=0.3)),
    C + "rotten_sniff_1": R("breath", L(426229, 4.45, 5.65, 1.15, fin=0.12, fout=0.08, clean=(2.75, 3.10)), L(426229, 7.15, 8.25, 1.25, at=1.10, fin=0.10, fout=0.08, clean=(2.75, 3.10)), L(167454, 1.00, 1.60, 0.62, db=-6, at=2.0, fout=0.2), loud=-15.0),
    C + "rotten_spot_1": R("spot", L(196720, 0.18, 0.98, 0.60, lp=2600, fout=0.12), L(196723, 0.03, 1.55, 0.74, db=-3, at=0.35, hp=80, fout=0.4), L(167454, 1.00, 1.92, 0.7, db=-8, at=0.2)),
    C + "rotten_strike_1": R("strike", L(218895, 9.70, 10.14, 0.62, lp=2600), L(148972, 0.14, 0.60, 0.80, db=-8, at=0.1, hp=120)),
    C + "rotten_strike_2": R("strike", L(218894, 10.52, 11.24, 0.62, lp=2600), L(167454, 0.30, 0.82, 0.8, db=-6, at=0.15)),
    C + "rotten_hurt_1": R("hurt", L(218894, 0.00, 0.58, 0.64, lp=2600), L(148972, 0.14, 0.60, 0.72, db=-4, hp=120)),
    C + "rotten_hurt_2": R("hurt", L(218894, 4.02, 4.52, 0.62, lp=2600), L(148972, 0.14, 0.72, 0.64, db=-4, hp=120)),
    C + "rotten_death_1": R("death", L(166124, 0.34, 2.42, 0.62, lp=2000, fout=0.3), L(209576, 0.06, 1.08, 0.62, db=-6, at=1.3, hp=90, fout=0.3), L(167454, 3.30, 4.60, 0.5, db=-7, at=1.8, fout=0.5)),

    # ---------------------------------------------------------------- the ROT BLOATED: the Bloated with nothing in it but gas; it whistles, swells and goes (scripts/rot_burst.gd)
    C + "crawler_rotten_idle_1": R("idle", L(167454, 0.98, 2.20, 0.40, fout=0.3), L(426229, 4.45, 5.65, 0.70, db=-6, at=0.5, hp=300, fin=0.25, fout=0.5, clean=(2.75, 3.10))),
    C + "crawler_rotten_idle_2": R("idle", L(167454, 3.30, 4.60, 0.42, fout=0.3), L(233173, 0.72, 1.60, 0.52, db=-6, at=1.4)),
    C + "crawler_rotten_spot_1": R("spot", L(233171, 0.20, 1.12, 0.60), L(269111, 0.40, 1.60, 0.72, db=-7, hp=200)),
    C + "crawler_rotten_strike_1": R("strike", L(233172, 0.05, 1.10, 0.70), L(160350, 8.48, 9.30, 0.8, db=-7, hp=200)),
    C + "crawler_rotten_strike_2": R("strike", L(233170, 0.0, 0.84, 0.66), L(160350, 7.32, 7.94, 0.8, db=-7, hp=200)),
    C + "crawler_rotten_hurt_1": R("hurt", L(148972, 0.14, 0.72, 0.58, hp=120), L(233173, 0.72, 1.45, 0.66, db=-3)),
    C + "crawler_rotten_death_1": R("death", L(233171, 0.20, 1.12, 0.52, fout=0.2), L(148972, 0.14, 0.72, 0.55, db=-5, hp=120)),
    C + "crawler_rotten_swell_1": R("strike", L(167454, 1.00, 1.92, glide=(0.75, 1.75)), L(13837, 1.05, 1.92, glide=(0.8, 1.6), db=-5, hp=90)),
    C + "crawler_rotten_burst_1": R("burst", L(361030, 0.0, 0.60, 0.60, hp=45), L(360942, 0.0, 0.45, 0.70, db=-3, at=0.05), L(209576, 0.06, 1.08, 0.60, db=-5, at=0.18, hp=90), L(402402, 0.0, 0.32, 0.7, db=-8, at=0.45)),

    # ---------------------------------------------------------------- ...and its HALVES: the same voice, smaller and quicker
    C + "crawler_half_born_1": R("spot", L(233171, 0.20, 1.00, 1.42, fout=0.18), L(148972, 0.14, 0.72, 1.1, db=-7)),
    C + "crawler_half_born_2": R("spot", L(233172, 0.05, 1.05, 1.52, fout=0.18), L(148972, 0.14, 0.72, 1.2, db=-7)),
    C + "crawler_half_idle_1": R("idle", L(167454, 1.00, 2.20, 0.98)),
    C + "crawler_half_idle_2": R("idle", L(167454, 3.40, 4.90, 1.06, fout=0.15)),
    C + "crawler_half_strike_1": R("strike", L(160350, 11.82, 12.18, 0.92, hp=120), L(233170, 0.0, 0.60, 1.45, db=-4)),
    C + "crawler_half_strike_2": R("strike", L(160350, 12.86, 13.26, 0.95, hp=120), L(233173, 0.72, 1.40, 1.4, db=-4)),
    C + "crawler_half_death_1": R("splat", L(402402, 0.0, 0.42, 0.82), L(209576, 0.50, 0.78, 0.8, db=-3, at=0.12, hp=90)),
    C + "crawler_half_death_2": R("splat", L(361030, 0.0, 0.45, 1.15), L(209576, 0.06, 0.24, 0.8, db=-3, at=0.14, hp=90)),

    # ---------------------------------------------------------------- the SEAM: no throat at all, metal that sings (a piano's strings, and dry ice)
    C + "flyer_idle_1": R("idle", L(10332, 1.15, 3.12, 0.88, hp=200, fin=0.05, fout=0.3), loud=-17.0, room=-13.0),
    C + "flyer_idle_2": R("idle", L(10332, 3.72, 5.72, 0.84, hp=200, fin=0.05, fout=0.3), loud=-17.0, room=-13.0),
    C + "flyer_idle_3": R("idle", L(10332, 6.32, 7.98, 0.80, hp=200, fin=0.05, fout=0.3), loud=-17.0, room=-13.0),
    C + "flyer_spot_1": R("spot", L(10356, 1.05, 2.60, 1.0, hp=150, fin=0.1, fout=0.4), room=-13.0, loud=-14.0),
    C + "flyer_shriek_1": R("shriek", L(10347, 2.78, 3.68, 1.22, hp=150, fin=0.03, fout=0.02), L(433735, 12.40, 13.25, 1.12, db=-9, hp=250, fin=0.05, fout=0.1), room=-14.0),
    C + "flyer_shriek_2": R("shriek", L(10356, 2.92, 3.84, 1.25, hp=150, fin=0.03, fout=0.02), L(433735, 9.00, 9.85, 1.12, db=-9, hp=250, fin=0.05, fout=0.1), room=-14.0),
    C + "flyer_hurt_1": R("hurt", L(10360, 0.0, 0.75, 1.30, hp=200, fout=0.45), room=-14.0),
    C + "flyer_hurt_2": R("hurt", L(10360, 0.0, 0.65, 1.50, hp=200, fout=0.4), L(10332, 3.95, 4.40, 1.2, db=-6, hp=200, fout=0.2), room=-14.0),
    C + "flyer_slash_1": R("slash", L(10360, 0.0, 3.85, 0.86, hp=90, fout=0.8), L(396240, 1.55, 4.35, 1.0, db=-9, at=0.05, hp=150, fout=0.6), L(395361, 0.02, 0.60, 0.8, db=-6, hp=45), room=-12.0, hi=5600.0),
    C + "flyer_slash_loop": R("loop", L(396240, 1.60, 4.34, 1.0, hp=150), room=None, loop=2.2, loud=-22.0, hi=3800.0),

    # ---------------------------------------------------------------- the CHIMERA: many throats at once
    C + "longarm_idle_1": R("idle", L(220058, 1.40, 4.30, 0.84, fin=0.15, fout=0.4), L(196718, 0.18, 2.30, 0.72, db=-6, at=0.5), L(196721, 0.20, 2.60, 0.98, db=-10, at=0.9, fout=0.3)),
    C + "longarm_idle_2": R("idle", L(220058, 5.00, 7.60, 0.76, fin=0.15, fout=0.4), L(196723, 0.03, 2.60, 0.80, db=-9, at=0.4, hp=80, fout=0.3), L(166124, 0.34, 2.00, 0.74, db=-8, at=1.0, fout=0.3)),
    C + "longarm_idle_3": R("idle", L(196721, 0.20, 3.20, 0.70, fout=0.3), L(196718, 0.18, 2.30, 0.98, db=-4, at=0.35), L(220058, 8.40, 10.80, 0.90, db=-3, at=0.2, fin=0.2, fout=0.4)),
    C + "longarm_spot_1": R("spot", L(389708, 1.08, 2.96, 0.74, hp=70, fout=0.2), L(220058, 2.00, 3.80, 1.0, db=-5, fin=0.05, fout=0.4)),
    C + "longarm_strike_1": R("strike", L(389708, 1.90, 2.94, 0.92, hp=70, fout=0.15), L(234235, 2.62, 2.94, 0.85, db=-9, at=0.12), L(218895, 9.70, 10.14, 0.66, db=-4)),
    C + "longarm_strike_2": R("strike", L(389708, 1.10, 2.05, 0.90, hp=70, fout=0.15), L(234235, 3.52, 3.90, 0.85, db=-9, at=0.2), L(218894, 10.52, 11.24, 0.70, db=-4)),
    C + "longarm_lash_1": R("lash", L(59995, 0.0, 0.33, 0.88, hp=60), L(395339, 0.02, 0.32, 0.95, db=-5)),
    C + "longarm_lash_2": R("lash", L(59992, 0.0, 0.40, 0.70, hp=50), L(395336, 0.02, 0.50, 0.85, db=-6, at=0.05)),
    C + "longarm_hurt_1": R("hurt", L(218894, 0.00, 0.58, 0.72), L(218894, 4.02, 4.52, 0.92, db=-3, at=0.03), L(218895, 2.60, 3.00, 0.80, db=-3, at=0.06)),
    C + "longarm_hurt_2": R("hurt", L(218895, 0.00, 0.52, 0.72), L(218894, 2.28, 2.62, 0.95, db=-3, at=0.04), L(218894, 8.02, 8.32, 0.80, db=-3, at=0.02)),
    C + "longarm_death_1": R("death", L(166124, 0.34, 2.42, 0.72, fout=0.3), L(166124, 0.34, 2.42, 0.90, db=-3, at=0.22, fout=0.3), L(196721, 1.80, 3.60, 0.78, db=-4, at=0.1, fout=0.3),
                             L(220058, 8.80, 11.40, 0.80, db=-5, at=0.2, fin=0.1, fout=0.9)),

    # ---------------------------------------------------------------- the POD: a plant. It creaks, it opens, it spits
    C + "spitter_idle_1": R("creak", L(13837, 0.02, 1.92, 0.78, hp=90, fin=0.1, fout=0.2), hi=3600.0),
    C + "spitter_idle_2": R("creak", L(354097, 0.50, 2.15, 0.62, hp=100, lp=3200, fin=0.05, fout=0.2)),
    C + "spitter_strike_1": R("strike", L(13837, 1.05, 1.92, 1.12, hp=90), L(148972, 0.14, 0.72, 0.95, db=-2, at=0.36), loud=-15.0, hi=3600.0),
    C + "spitter_strike_2": R("strike", L(354097, 1.35, 2.15, 1.0, hp=120), L(148972, 0.14, 0.72, 0.85, db=-1, at=0.34), loud=-15.0, hi=3600.0),
    C + "spitter_spit_1": R("strike", L(352391, 1.14, 1.50, 0.84, hp=60), L(402402, 0.0, 0.25, 0.9, db=-8, at=0.01)),
    C + "spitter_spit_2": R("strike", L(352391, 1.14, 1.50, 0.74, hp=60), L(411034, 0.0, 0.18, 0.8, db=-9, at=0.05, hp=200)),
    C + "spitter_splat_1": R("splat", L(402402, 0.0, 0.42, 0.90), L(411034, 0.0, 0.75, 0.85, db=-7, at=0.05, hp=250), hi=4600.0),
    C + "spitter_splat_2": R("splat", L(361030, 0.0, 0.40, 1.25), L(411034, 0.30, 0.78, 0.9, db=-6, at=0.08, hp=250), hi=4600.0),
    C + "spitter_hurt_1": R("hurt", L(354095, 0.04, 0.45, 0.95, hp=90), L(148972, 0.14, 0.50, 1.0, db=-6, at=0.03), hi=4600.0),
    C + "spitter_hurt_2": R("hurt", L(354097, 1.88, 2.18, 0.72, hp=100, lp=4500), L(148972, 0.14, 0.50, 0.75, db=-6, at=0.03), hi=4600.0),
    C + "spitter_death_1": R("death", L(354098, 7.72, 8.95, 0.82, hp=100, fout=0.25), L(354095, 0.04, 0.60, 0.70, db=-2, hp=90), L(148972, 0.14, 0.72, 0.75, db=-6, at=0.45), L(411070, 7.20, 8.30, 0.9, db=-13, at=0.6, hp=500, fout=0.5), hi=3600.0),

    # ---------------------------------------------------------------- the BULB: a tree trunk with a stomach
    C + "bulb_idle_1": R("creak", L(13837, 0.02, 1.92, 0.52, hp=60, fin=0.15, fout=0.3), L(167454, 1.00, 1.90, 0.40, db=-7, at=1.0), hi=4600.0),
    C + "bulb_idle_2": R("creak", L(354098, 5.00, 6.70, 0.60, hp=100, fin=0.15, fout=0.3), L(13837, 0.90, 1.90, 0.46, db=-4, at=0.6), hi=3600.0),
    C + "bulb_swell_1": R("strike", L(167454, 1.00, 1.92, glide=(0.62, 1.12)), L(13837, 1.05, 1.92, glide=(0.7, 1.05), db=-4, hp=90)),
    C + "bulb_burst_1": R("burst", L(360942, 0.0, 0.45, 0.62, hp=45), L(361030, 0.0, 0.60, 0.8, db=-3, at=0.05), L(209576, 0.06, 1.08, 0.70, db=-7, at=0.18, hp=90), L(354095, 0.04, 0.5, 0.6, db=-8, hp=90)),
    C + "bulb_splat_1": R("splat", L(361030, 0.0, 0.45, 0.92), L(209576, 0.50, 0.78, 0.75, db=-3, at=0.10, hp=90)),
    C + "bulb_splat_2": R("splat", L(360942, 0.0, 0.40, 0.98), L(209576, 0.06, 0.24, 0.75, db=-3, at=0.10, hp=90)),
    C + "bulb_splat_3": R("splat", L(402402, 0.0, 0.42, 0.72), L(209576, 0.86, 1.10, 0.75, db=-2, at=0.10, hp=90)),
    C + "bulb_hurt_1": R("hurt", L(148972, 0.14, 0.72, 0.62, hp=80), L(354095, 0.04, 0.45, 0.68, db=-3, hp=90), hi=3600.0),
    C + "bulb_hurt_2": R("hurt", L(354098, 6.44, 6.95, 0.66, hp=100), L(148972, 0.14, 0.72, 0.56, db=-2, at=0.03, hp=80), hi=3600.0),
    C + "bulb_death_1": R("death", L(354098, 6.44, 9.30, 0.72, hp=80, fout=0.4), L(13837, 0.90, 1.92, 0.42, db=-3, at=0.3, hp=45), L(361030, 0.0, 0.60, 0.7, db=-4, at=1.1), L(209576, 0.06, 1.08, 0.62, db=-6, at=1.4, hp=80), hi=4600.0),

    # ---------------------------------------------------------------- a blow of any kind that LANDS on somebody
    C + "blow_1": R("blow", L(395361, 0.02, 0.55, 1.10, hp=55), L(413292, 4.86, 5.10, 0.80, db=-7, at=0.055, hp=150)),
    C + "blow_2": R("blow", L(395361, 0.02, 0.55, 0.98, hp=55), L(413292, 8.24, 8.50, 0.72, db=-7, at=0.065, hp=150)),
    C + "blow_3": R("blow", L(395361, 0.02, 0.55, 1.20, hp=55), L(413292, 13.02, 13.26, 0.85, db=-7, at=0.05, hp=150)),
    C + "blow_heavy_1": R("blow", L(395361, 0.02, 0.75, 0.72, hp=45), L(413292, 6.04, 6.30, 0.62, db=-9, at=0.09, hp=120), loud=-10.5),

    # ---------------------------------------------------------------- FIRE
    # quest 003 (scripts/quest_baby.gd): the baby, in the room with you, heard through a shut door (the same cries, dull and with the corridor round them), and settling on your shoulder
    B + "cry_0": R("cry", L(346663, 0.35, 4.35, 1.0, hp=160, fin=0.03, fout=0.25), room=-20.0),
    B + "cry_1": R("cry", L(346663, 5.70, 7.95, 1.0, hp=160, fin=0.03, fout=0.25), room=-20.0),
    B + "cry_2": R("cry", L(351770, 9.45, 11.95, 1.0, hp=160, fin=0.03, fout=0.3), room=-20.0),
    B + "cry_door_0": R("cry", L(346663, 0.35, 4.35, 1.0, hp=160, lp=1100, fin=0.03, fout=0.25), room=-9.0, hi=1500.0, loud=-18.0),
    B + "cry_door_1": R("cry", L(346663, 5.70, 7.95, 1.0, hp=160, lp=1100, fin=0.03, fout=0.25), room=-9.0, hi=1500.0, loud=-18.0),
    B + "cry_door_2": R("cry", L(351770, 9.45, 11.95, 1.0, hp=160, lp=1100, fin=0.03, fout=0.3), room=-9.0, hi=1500.0, loud=-18.0),
    # on the shoulder (round 77): giggles while they are carried, and a shout of joy at a roll, a jump, a kill
    B + "giggle_0": R("giggle", L(388407, 7.28, 8.34, 1.0, hp=160, fin=0.02, fout=0.12), room=-20.0),
    B + "giggle_1": R("giggle", L(388407, 0.26, 1.56, 1.0, hp=160, fin=0.02, fout=0.15), room=-20.0),
    B + "giggle_2": R("giggle", L(395197, 4.46, 5.86, 1.0, hp=160, fin=0.02, fout=0.12), room=-20.0),
    B + "giggle_3": R("giggle", L(395197, 9.08, 10.26, 1.0, hp=160, fin=0.02, fout=0.12), room=-20.0),
    B + "giggle_4": R("giggle", L(388407, 2.14, 3.46, 1.0, hp=160, fin=0.02, fout=0.15), room=-20.0),
    B + "whee_0": R("giggle", L(416667, 0.08, 1.78, 1.0, hp=160, fin=0.02, fout=0.2), room=-20.0),
    B + "whee_1": R("giggle", L(416657, 2.38, 4.40, 1.0, hp=200, fin=0.03, fout=0.4), room=-20.0),
    B + "fret_0": R("fret", L(151081, 9.15, 10.80, 1.0, hp=160, fin=0.05, fout=0.3), room=-20.0),
    B + "fret_1": R("fret", L(151081, 13.75, 14.95, 1.0, hp=160, fin=0.05, fout=0.3), room=-20.0),
    # ---------------------------------------------------------------- PEOPLE (round 78): one man and one woman; scripts/foley.gd gives each of the four a pitch of their own
    P + "m_effort_1": R("effort", L(218895, 2.62, 2.98, 1.05, hp=90, fout=0.08), room=-20.0),
    P + "m_effort_2": R("effort", L(218895, 6.92, 7.28, 1.05, hp=90, fout=0.08), room=-20.0),
    P + "m_effort_3": R("effort", L(218895, 8.30, 8.72, 1.06, hp=90, fout=0.08), room=-20.0),
    P + "m_effort_4": R("effort", L(218894, 8.04, 8.30, 1.02, hp=90, fout=0.08), room=-20.0),
    P + "m_effort_5": R("effort", L(218894, 12.80, 13.04, 1.02, hp=90, fout=0.08), room=-20.0),
    P + "m_heave_1": R("effort", L(218895, 11.12, 11.42, 1.00, hp=90, fout=0.08), loud=-14.5, room=-20.0),
    P + "m_heave_2": R("effort", L(218894, 9.18, 9.50, 1.00, hp=90, fout=0.08), loud=-14.5, room=-20.0),
    P + "m_heave_3": R("effort", L(399626, 0.55, 0.88, 1.00, hp=90, fout=0.08), loud=-14.5, room=-20.0),
    P + "m_hurt_1": R("pain", L(256603, 0.28, 0.92, 1.00, hp=90, fout=0.08), room=-20.0),
    P + "m_hurt_2": R("pain", L(256603, 3.62, 4.20, 1.00, hp=90, fout=0.08), room=-20.0),
    P + "m_hurt_3": R("pain", L(256603, 6.98, 7.58, 1.00, hp=90, fout=0.08), room=-20.0),
    P + "m_hurt_4": R("pain", L(344407, 0.16, 0.44, 1.00, hp=90, fout=0.08), room=-20.0),
    P + "m_death_1": R("pain", L(396799, 0.00, 1.84, 1.00, hp=90, fout=0.3), room=-20.0),
    P + "m_pant_1": R("effort", L(317478, 0.04, 1.78, 1.00, hp=110, fin=0.03, fout=0.15), loud=-19.0, room=-20.0, hi=3000.0),
    P + "m_pant_2": R("effort", L(317478, 2.46, 4.30, 1.00, hp=110, fin=0.03, fout=0.15), loud=-19.0, room=-20.0, hi=3000.0),
    P + "m_weak_1": R("effort", L(318083, 2.00, 2.98, 0.95, hp=90, fin=0.03, fout=0.2), loud=-18.0, room=-20.0),
    P + "m_weak_2": R("effort", L(318077, 0.36, 1.00, 0.95, hp=110, fin=0.02, fout=0.1), loud=-18.0, room=-20.0),
    P + "f_effort_1": R("effort", L(242622, 0.05, 0.36, 1.00, hp=150, fout=0.07), room=-20.0),
    P + "f_effort_2": R("effort", L(242623, 0.04, 0.32, 1.00, hp=150, fout=0.07), room=-20.0),
    P + "f_effort_3": R("effort", L(343964, 0.06, 0.40, 0.92, hp=150, fout=0.07), room=-20.0),
    P + "f_effort_4": R("effort", L(343920, 0.40, 0.60, 0.95, hp=150, fout=0.07), room=-20.0),
    P + "f_effort_5": R("effort", L(242622, 0.05, 0.36, 1.12, hp=150, fout=0.07), room=-20.0),
    P + "f_heave_1": R("effort", L(343960, 0.04, 0.30, 0.88, hp=150, fout=0.07), loud=-14.5, room=-20.0),
    P + "f_heave_2": R("effort", L(343964, 0.06, 0.40, 0.82, hp=150, fout=0.07), loud=-14.5, room=-20.0),
    P + "f_heave_3": R("effort", L(242623, 0.04, 0.32, 0.86, hp=150, fout=0.07), loud=-14.5, room=-20.0),
    P + "f_hurt_1": R("pain", L(343962, 0.00, 0.62, 0.95, hp=150, fout=0.07), room=-20.0),
    P + "f_hurt_2": R("pain", L(344028, 0.06, 0.62, 0.95, hp=150, fout=0.07), room=-20.0),
    P + "f_hurt_3": R("pain", L(242698, 0.08, 0.62, 1.00, hp=150, fout=0.07), room=-20.0),
    P + "f_hurt_4": R("pain", L(232472, 4.58, 4.90, 1.00, hp=150, fout=0.07), room=-20.0),
    P + "f_death_1": R("pain", L(343918, 4.88, 6.46, 0.94, hp=150, fout=0.4), room=-20.0),
    P + "f_pant_1": R("effort", L(235586, 2.50, 4.44, 0.95, hp=160, fin=0.03, fout=0.15), loud=-19.0, room=-20.0, hi=3400.0),
    P + "f_pant_2": R("effort", L(235586, 4.02, 5.18, 0.95, hp=160, fin=0.03, fout=0.12), loud=-19.0, room=-20.0, hi=3400.0),
    P + "f_weak_1": R("effort", L(384214, 8.90, 10.00, 0.95, hp=150, fin=0.05, fout=0.2), loud=-18.0, room=-20.0),
    P + "f_weak_2": R("effort", L(318078, 0.38, 0.98, 0.95, hp=160, fin=0.02, fout=0.1), loud=-18.0, room=-20.0),
    # ---------------------------------------------------------------- A BLOW: the air, what it lands on, who goes down
    X + "swing_knife_1": R("swing", L(59990, 0.00, 0.24, 1.15, hp=120, fout=0.06), loud=-20.0, room=-20.0),
    X + "swing_knife_2": R("swing", L(60007, 0.00, 0.24, 1.18, hp=120, fout=0.06), loud=-20.0, room=-20.0),
    X + "swing_knife_3": R("swing", L(395266, 0.00, 0.22, 1.05, hp=120, fout=0.06), loud=-20.0, room=-20.0),
    X + "swing_sword_1": R("swing", L(59992, 0.00, 0.26, 1.00, hp=120, fout=0.06), room=-20.0),
    X + "swing_sword_2": R("swing", L(380488, 1.06, 1.44, 1.05, hp=120, fout=0.06), room=-20.0),
    X + "swing_sword_3": R("swing", L(380488, 3.44, 3.78, 1.05, hp=120, fout=0.06), room=-20.0),
    X + "swing_sword_4": R("swing", L(60013, 0.00, 0.30, 0.95, hp=120, fout=0.06), room=-20.0),
    X + "swing_bat_1": R("swing", L(380488, 2.44, 2.84, 0.72, hp=80, fout=0.08), loud=-15.5, room=-20.0),
    X + "swing_bat_2": R("swing", L(380488, 1.06, 1.44, 0.70, hp=80, fout=0.08), loud=-15.5, room=-20.0),
    X + "swing_bat_3": R("swing", L(59992, 0.00, 0.26, 0.62, hp=80, fout=0.06), loud=-15.5, room=-20.0),
    X + "swing_bat_4": R("swing", L(395342, 0.00, 0.30, 0.75, hp=80, fout=0.08), loud=-15.5, room=-20.0),
    X + "claw_1": R("swing", L(60007, 0.00, 0.24, 0.80, hp=120, fout=0.06), loud=-16.0, room=-20.0),
    X + "claw_2": R("swing", L(59990, 0.00, 0.24, 0.74, hp=120, fout=0.06), loud=-16.0, room=-20.0),
    X + "claw_3": R("swing", L(395336, 0.05, 0.34, 0.80, hp=120, fout=0.06), loud=-16.0, room=-20.0),
    X + "blunt_1": R("hit", L(348243, 0.00, 0.30, 0.85, hp=45, db=0, at=0.0), L(395361, 0.05, 0.50, 0.95, hp=50, at=0.0, db=-3), L(147341, 2.30, 2.50, 0.75, hp=120, db=-7, at=0.015), room=-20.0),
    X + "blunt_2": R("hit", L(348243, 0.00, 0.30, 0.78, hp=45, db=0, at=0.0), L(395361, 0.05, 0.50, 1.05, hp=50, at=0.0, db=-3), L(147341, 5.28, 5.50, 0.72, hp=120, db=-7, at=0.015), room=-20.0),
    X + "blunt_3": R("hit", L(348243, 0.00, 0.30, 0.92, hp=45, db=0, at=0.0), L(395361, 0.05, 0.50, 0.88, hp=50, at=0.0, db=-4), L(147341, 4.18, 4.44, 0.70, hp=120, db=-6, at=0.015), room=-20.0),
    X + "blunt_4": R("hit", L(348243, 0.00, 0.30, 0.82, hp=45, db=0, at=0.0), L(187136, 0.34, 0.56, 0.90, hp=50, db=-3), L(147341, 1.74, 1.94, 0.75, hp=120, db=-6, at=0.015), room=-20.0),
    X + "blade_1": R("hit", L(379343, 1.86, 2.18, 0.80, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 0.95, hp=45, db=-5, at=0.0), L(402402, 0.00, 0.30, 0.90, hp=90, db=-5, at=0.02), room=-20.0, hi=3800.0),
    X + "blade_2": R("hit", L(379343, 4.30, 4.62, 0.78, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 1.00, hp=45, db=-5, at=0.0), L(402402, 0.00, 0.30, 1.05, hp=90, db=-5, at=0.02), room=-20.0, hi=3800.0),
    X + "blade_3": R("hit", L(379343, 5.16, 5.42, 0.76, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 0.90, hp=45, db=-5, at=0.0), L(411034, 0.00, 0.45, 0.90, hp=90, db=-7, at=0.02), room=-20.0, hi=3800.0),
    X + "stab_1": R("hit", L(379343, 3.54, 3.84, 1.05, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 1.25, hp=45, db=-7, at=0.0), L(402402, 0.00, 0.28, 1.25, hp=120, db=-5, at=0.01), loud=-13.5, room=-20.0, hi=3800.0),
    X + "stab_2": R("hit", L(379343, 1.86, 2.18, 1.12, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 1.30, hp=45, db=-7, at=0.0), L(411034, 0.00, 0.35, 1.20, hp=120, db=-6, at=0.01), loud=-13.5, room=-20.0, hi=3800.0),
    X + "stab_3": R("hit", L(379343, 5.16, 5.42, 1.10, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 1.20, hp=45, db=-7, at=0.0), L(402402, 0.00, 0.28, 1.10, hp=120, db=-5, at=0.01), loud=-13.5, room=-20.0, hi=3800.0),
    X + "wet_1": R("hit", L(402402, 0.00, 0.34, 0.72, hp=60), L(348243, 0.00, 0.30, 0.80, hp=45, db=-4, at=0.0), L(413645, 1.00, 1.35, 0.70, hp=80, db=-6, at=0.03), room=-20.0),
    X + "wet_2": R("hit", L(411034, 0.00, 0.60, 0.75, hp=60), L(348243, 0.00, 0.30, 0.75, hp=45, db=-4, at=0.0), room=-20.0),
    X + "wet_3": R("hit", L(402402, 0.00, 0.34, 0.60, hp=60), L(413645, 3.00, 3.40, 0.70, hp=80, db=-5, at=0.04), L(348243, 0.00, 0.30, 0.85, hp=45, db=-5, at=0.0), room=-20.0),
    X + "plant_1": R("hit", L(379343, 0.70, 1.10, 0.70, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 0.80, hp=45, db=-6, at=0.0), L(389805, 0.44, 0.60, 0.60, hp=90, db=-7, at=0.03), room=-20.0),
    X + "plant_2": R("hit", L(379343, 2.68, 3.04, 0.68, hp=110, db=0, at=0.0), L(348243, 0.00, 0.30, 0.85, hp=45, db=-6, at=0.0), L(389805, 0.70, 0.86, 0.60, hp=90, db=-7, at=0.03), room=-20.0),
    X + "plant_3": R("hit", L(147341, 5.82, 6.12, 0.62, hp=120, db=0, at=0.0), L(348243, 0.00, 0.30, 0.80, hp=45, db=-5, at=0.0), room=-20.0),
    X + "bullet_1": R("hit", L(348243, 0.00, 0.30, 1.10, hp=45, db=0, at=0.0), L(402402, 0.00, 0.30, 1.10, hp=90, db=-3, at=0.02), room=-20.0),
    X + "bullet_2": R("hit", L(348243, 0.00, 0.30, 1.20, hp=45, db=0, at=0.0), L(411034, 0.00, 0.40, 1.10, hp=90, db=-4, at=0.02), room=-20.0),
    X + "crack_1": R("hit", L(395423, 0.00, 0.50, 0.85, hp=100), L(147341, 2.30, 2.50, 0.60, hp=120, db=-3, at=0.015), loud=-14.0, room=-20.0, hi=3600.0),
    X + "crack_2": R("hit", L(147341, 6.54, 7.00, 0.62, hp=120, db=0, at=0.0), L(395423, 0.00, 0.40, 1.00, hp=100, db=-4), loud=-14.0, room=-20.0, hi=3300.0),
    X + "boot_1": R("hit", L(405705, 0.00, 0.40, 1.00, hp=45), L(348243, 0.00, 0.30, 0.75, hp=45, db=-3, at=0.0), room=-20.0),
    X + "boot_2": R("hit", L(348243, 0.00, 0.30, 0.70, hp=45, db=0, at=0.0), L(321810, 0.02, 0.30, 0.85, hp=80, db=-4), room=-20.0),
    X + "break_1": R("hit", L(389805, 0.44, 0.60, 0.80, hp=120, db=-8), L(395423, 0.00, 0.50, 0.70, hp=90), L(337233, 1.36, 2.00, 0.80, hp=200, db=-9, at=0.08), loud=-15.0, room=-20.0, hi=3000.0),
    X + "fall_1": R("fall", L(187136, 0.30, 0.86, 0.85, hp=45), room=-20.0),
    X + "fall_2": R("fall", L(346694, 0.44, 0.90, 0.78, hp=45), L(133282, 0.06, 0.76, 0.80, hp=45, db=-4), room=-20.0),
    X + "fall_3": R("fall", L(346693, 0.68, 1.20, 0.80, hp=45), room=-20.0),
    X + "fall_4": R("fall", L(346695, 0.58, 1.10, 0.76, hp=45), room=-20.0),
    X + "fall_big_1": R("fall", L(207824, 0.08, 0.60, 0.58, hp=35), L(346694, 0.44, 1.00, 0.55, hp=40, db=-3, at=0.03), loud=-11.0, room=-15.0),
    X + "fall_big_2": R("fall", L(332668, 0.00, 0.70, 0.70, hp=35), L(187136, 0.30, 0.86, 0.60, hp=40, db=-3, at=0.05), loud=-11.0, room=-15.0),
    # ---------------------------------------------------------------- FEET, HANDS and THE BUILDING
    H + "step_wood_1": R("step", L(405112, 0.10, 0.50, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_wood_2": R("step", L(405112, 1.12, 1.38, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_wood_3": R("step", L(405112, 3.12, 3.38, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_wood_4": R("step", L(405112, 6.48, 6.70, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_wood_5": R("step", L(405112, 7.30, 7.56, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_wood_6": R("step", L(405112, 8.76, 9.04, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_soft_1": R("step", L(405114, 0.04, 0.24, 0.95, hp=70, fout=0.05), hi=3200.0, room=-20.0),
    H + "step_soft_2": R("step", L(405114, 0.96, 1.20, 0.95, hp=70, fout=0.05), hi=3200.0, room=-20.0),
    H + "step_soft_3": R("step", L(405114, 2.34, 2.58, 0.95, hp=70, fout=0.05), hi=3200.0, room=-20.0),
    H + "step_soft_4": R("step", L(405114, 3.46, 3.68, 0.95, hp=70, fout=0.05), hi=3200.0, room=-20.0),
    H + "step_soft_5": R("step", L(390583, 0.14, 0.40, 1.00, hp=70, fout=0.05), hi=3200.0, room=-20.0),
    H + "step_hard_1": R("step", L(406678, 1.42, 1.68, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_hard_2": R("step", L(406678, 2.18, 2.48, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_hard_3": R("step", L(406678, 0.66, 0.96, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_hard_4": R("step", L(32646, 0.00, 0.40, 1.00, hp=70, fout=0.05), room=-20.0),
    H + "step_hard_5": R("step", L(422756, 0.02, 0.30, 0.95, hp=70, fout=0.05), room=-20.0),
    H + "step_stair_1": R("step", L(411540, 0.80, 1.30, 0.95, hp=70, fout=0.05), room=-13.0),
    H + "step_stair_2": R("step", L(411540, 0.28, 0.68, 0.95, hp=70, fout=0.05), room=-13.0),
    H + "step_stair_3": R("step", L(411540, 7.42, 7.80, 0.95, hp=70, fout=0.05), room=-13.0),
    H + "step_stair_4": R("step", L(411540, 11.18, 11.52, 0.95, hp=70, fout=0.05), room=-13.0),
    H + "drag_1": R("step", L(428981, 0.04, 0.44, 0.85, hp=70, fin=0.03, fout=0.12), hi=3000.0, room=-20.0),
    H + "drag_2": R("step", L(428981, 0.60, 1.10, 0.85, hp=70, fin=0.03, fout=0.12), hi=3000.0, room=-20.0),
    H + "drag_3": R("step", L(428981, 1.38, 2.10, 0.90, hp=70, fin=0.03, fout=0.12), hi=3000.0, room=-20.0),
    H + "drag_4": R("step", L(221650, 7.50, 8.10, 0.80, hp=70, fin=0.03, fout=0.12), hi=3000.0, room=-20.0),
    H + "heavy_step_1": R("step", L(207824, 0.08, 0.45, 0.62, hp=35), L(428981, 0.60, 1.00, 0.70, hp=60, db=-9, at=0.05), loud=-15.0, room=-15.0),
    H + "heavy_step_2": R("step", L(332668, 0.00, 0.45, 0.75, hp=35), L(428981, 0.04, 0.44, 0.70, hp=60, db=-9, at=0.05), loud=-15.0, room=-15.0),
    H + "slither_1": R("step", L(413645, 1.60, 2.30, 0.60, hp=70, fin=0.08, fout=0.2), hi=3500.0, room=-20.0),
    H + "slither_2": R("step", L(413645, 4.00, 4.70, 0.60, hp=70, fin=0.08, fout=0.2), hi=3500.0, room=-20.0),
    H + "slither_3": R("step", L(413645, 8.60, 9.30, 0.60, hp=70, fin=0.08, fout=0.2), hi=3500.0, room=-20.0),
    H + "cloth_1": R("hand", L(264653, 0.00, 0.46, 1.00, hp=130, fout=0.08), room=-20.0),
    H + "cloth_2": R("hand", L(264653, 0.00, 0.46, 1.18, hp=130, fout=0.08), room=-20.0),
    H + "cloth_3": R("hand", L(264653, 0.00, 0.46, 0.88, hp=130, fout=0.08), room=-20.0),
    H + "zip_1": R("hand", L(393454, 0.05, 0.95, 1.10, hp=130, fout=0.08), room=-20.0, loud=-21.0),
    H + "bandage_1": R("hand", L(389805, 0.44, 0.90, 0.90, hp=130, fout=0.08), L(405664, 0.16, 0.42, 0.90, hp=130, at=0.65, db=-4), room=-20.0),
    H + "pills_1": R("hand", L(398407, 0.20, 0.80, 1.00, hp=130, fout=0.08), L(418853, 0.92, 1.30, 1.00, hp=90, at=0.8, db=-2), room=-20.0),
    H + "kit_1": R("hand", L(393454, 0.05, 0.65, 1.30, hp=130, fout=0.08), L(389805, 0.70, 0.90, 0.90, hp=130, at=0.62), L(405664, 0.16, 0.42, 0.90, hp=130, at=1.0, db=-3), room=-20.0),
    H + "ice_1": R("hand", L(365554, 6.00, 6.50, 0.90, hp=130, fout=0.08), room=-20.0, loud=-20.0),
    H + "reload_1": R("hand", L(94122, 0.02, 0.20, 1.00, hp=130, fout=0.08), L(145209, 3.88, 4.04, 1.25, hp=150, at=0.24), L(145209, 4.42, 4.56, 1.25, hp=150, at=0.44), room=-20.0, hi=4200.0),
    H + "dry_1": R("hand", L(94122, 0.02, 0.20, 1.35, hp=130, fout=0.08), room=-20.0, loud=-20.0),
    H + "casing_1": R("hand", L(337233, 1.36, 2.10, 1.00, hp=300, fout=0.2), room=-20.0, loud=-26.0, hi=3600.0),
    H + "casing_2": R("hand", L(337233, 4.84, 5.60, 1.00, hp=300, fout=0.2), room=-20.0, loud=-26.0, hi=3600.0),
    H + "ratchet_1": R("hand", L(181634, 0.12, 0.66, 1.00, hp=130, fout=0.08), L(181634, 1.26, 1.70, 1.00, hp=130, at=0.6), room=-20.0),
    H + "grab_1": R("hand", L(405664, 0.16, 0.42, 0.60, hp=90, db=-6), L(264653, 0.00, 0.30, 1.30, hp=130, fout=0.08), room=-20.0, loud=-21.0),
    H + "grab_2": R("hand", L(264653, 0.05, 0.40, 1.40, hp=130, fout=0.08), room=-20.0, loud=-21.0),
    H + "far_thud_1": R("far", L(207824, 0.08, 0.60, 0.70, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "far_thud_2": R("far", L(187136, 0.30, 0.90, 0.70, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "far_thud_3": R("far", L(346693, 0.68, 1.50, 0.70, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "far_door_1": R("far", L(413274, 0.00, 1.00, 0.85, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "far_door_2": R("far", L(421478, 0.00, 1.20, 0.85, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "far_steps_1": R("far", L(411540, 1.38, 4.60, 0.85, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "far_shout_1": R("far", L(396799, 0.00, 1.60, 0.90, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "far_shout_2": R("far", L(344030, 0.05, 1.70, 0.85, hp=40, lp=600, fout=0.4), room=-5.0, hi=900.0),
    H + "creak_1": R("far", L(390124, 0.05, 1.60, 0.60, hp=90, lp=2200, fin=0.05, fout=0.3), room=-10.0, hi=2500.0, loud=-27.0),
    H + "creak_2": R("far", L(13837, 0.00, 1.20, 0.60, hp=90, lp=2200, fin=0.05, fout=0.3), room=-10.0, hi=2500.0, loud=-27.0),
    H + "creak_3": R("far", L(389699, 0.10, 1.60, 0.60, hp=90, lp=2200, fin=0.05, fout=0.3), room=-10.0, hi=2500.0, loud=-27.0),
    F + "fire_loop": R("loop", L(378639, 1.20, 14.40, 1.0, hp=140), L(234550, 1.00, 13.80, 0.95, db=-1, hp=110, lp=3000), room=None, loop=9.0, hi=5200.0),
    F + "blaze_loop": R("loop", L(387924, 1.00, 19.00, 0.92, hp=95), L(378639, 1.20, 14.40, 0.86, db=-2, hp=250), L(234550, 1.00, 13.80, 0.84, db=-2, hp=150), room=None, hi=8000.0, loop=10.0, loud=-15.0),
    F + "flame_catch_0": R("fire", L(398448, 0.0, 0.74, 0.74, hp=60, fout=0.3), L(386385, 0.0, 0.40, 0.8, db=-3, hp=45), loud=-13.0),
    F + "flame_catch_1": R("fire", L(376834, 0.62, 1.70, 1.15, hp=60, fin=0.02, fout=0.45), L(386379, 0.0, 0.30, 0.75, db=-4, hp=45), loud=-13.0),
    F + "flame_catch_2": R("fire", L(398448, 0.05, 0.74, 0.62, hp=60, fout=0.35), L(386379, 0.0, 0.30, 0.65, db=-3, hp=45), loud=-13.0, hi=5000.0),
    F + "molotov_ignite_0": R("fire", L(376834, 0.60, 1.95, 0.80, hp=45, fin=0.01, fout=0.8), L(386163, 0.0, 0.40, 0.72, db=0, hp=40), L(323496, 0.10, 1.95, 0.85, db=-5, hp=60, fin=0.05, fout=0.9), loud=-9.5),
    F + "molotov_ignite_1": R("fire", L(376834, 2.52, 3.85, 0.76, hp=45, fin=0.01, fout=0.8), L(386164, 0.0, 0.40, 0.70, db=0, hp=40), L(323496, 0.30, 1.95, 0.80, db=-5, hp=60, fin=0.05, fout=0.9), loud=-9.5),
    F + "molotov_whoosh_0": R("whoosh", L(124372, 0.55, 1.65, 1.70, hp=60, fin=0.12, fout=0.25)),
    F + "molotov_whoosh_1": R("whoosh", L(124372, 0.55, 1.65, 1.50, hp=60, fin=0.12, fout=0.25)),
    F + "molotov_whoosh_2": R("whoosh", L(124372, 0.55, 1.65, 1.95, hp=60, fin=0.12, fout=0.25)),
    F + "fire_douse_0": R("fire", L(405754, 0.90, 2.40, 0.86, hp=120, fout=0.7), L(21066, 3.00, 5.00, 1.0, db=-6, hp=150, fout=0.9), loud=-14.0, hi=4200.0),
    F + "fire_douse_1": R("fire", L(405753, 0.80, 2.40, 0.90, hp=120, fout=0.8), L(21066, 12.02, 14.0, 1.0, db=-6, hp=150, fout=0.9), loud=-14.0, hi=4000.0),
    F + "extinguisher_jet_0": R("fire", L(371839, 4.40, 6.05, 0.95, hp=90, fin=0.02, fout=0.35), L(155516, 4.05, 6.00, 0.85, db=-7, hp=150, fin=0.04, fout=0.6), loud=-14.0),
    F + "extinguisher_jet_1": R("fire", L(371839, 9.05, 10.95, 0.95, hp=90, fin=0.02, fout=0.35), L(155516, 0.60, 2.60, 0.85, db=-7, hp=150, fin=0.04, fout=0.6), loud=-14.0),
    F + "mist_loop": R("loop", L(119145, 3.00, 20.50, 0.92, hp=130, lp=5200), room=None, hi=6200.0, loop=8.0, loud=-20.0),
    F + "sprinkler_flood": R("fire", L(119145, 0.00, 5.00, 0.80, hp=60, lp=5200, fin=0.02, fout=2.4), L(387924, 0.00, 3.60, 0.62, db=-7, at=0.15, hp=60, lp=900, fin=0.6, fout=2.6), room=-12.0, hi=6200.0),
}

# Every recording used: who recorded it and what they called it.  (id -> uploader, title). `--fetch` adds nothing to this: a new id must be written here by hand, after reading its page.
CLIPS = {
    222589: ('queen_westeros', 'MAN SCREAM'),
    104035: ('RutgerMuller', 'Scream_aaa_shorter-1.aif'),
    222537: ('queen_westeros', 'WOMAN SCREAM'),
    32646: ('carrigsound', 'Step 9.wav'),
    59990: ('qubodup', 'swosh-03.flac'),
    60007: ('qubodup', 'Swipe Whoosh'),
    60013: ('qubodup', 'Clean Whoosh Sound'),
    94122: ('BMacZero', 'SingleBullet1.wav'),
    133282: ('animationIsaac', 'thump (on carpet)'),
    145209: ('lensflare8642', 'shotgun sounds'),
    147341: ('fuzzpapi', 'paprika_crush.wav'),
    181634: ('CapsLok', 'Tools Ratchet.wav'),
    187136: ('000600', 'BodyFall.wav'),
    207824: ('Macif', 'Thump.wav'),
    221650: ('abbahoot', 'Footstep Drag Indoors .wav'),
    232472: ('Reitanna', 'surprised gasps.wav'),
    235586: ('tcrocker68', 'Girl_Gasp_Heavy_Breathing.wav'),
    242622: ('Reitanna', 'grunt2.wav'),
    242623: ('Reitanna', 'grunt.wav'),
    242698: ('Reitanna', 'low OOOH.wav'),
    256603: ('Kodack', 'Male Grunts'),
    264653: ('Michael Klier', 'Bundeswehr Bag, Light, Heavy Movement, PROCESSED, 24bit96kHz_003.wav'),
    317478: ('Drkvixn91', 'Breathless Panting_2'),
    318077: ('Drkvixn91', 'Whimper_Gasp_1_Male'),
    318078: ('Drkvixn91', 'Whimper_Gasp_1_Female'),
    318083: ('Drkvixn91', 'Sigh_1_Male'),
    321810: ('mmasonghi', 'Blocking Arm With Hand'),
    332668: ('Reitanna', 'big thud2.wav'),
    337233: ('Anthousai', 'bullet shells - single - consolidated.wav'),
    343918: ('Reitanna', 'it hurts so good.wav'),
    343920: ('Reitanna', 'running pant.wav'),
    343960: ('Reitanna', "D'OH!.wav"),
    343962: ('Reitanna', 'AOOHa.wav'),
    343964: ('Reitanna', 'HEEH!.wav'),
    344028: ('Reitanna', 'cracky ah.wav'),
    344030: ('Reitanna', 'crazy crying.wav'),
    344407: ('jawbutch', 'Male Gasp 1.wav'),
    346693: ('Adam_N', 'Body fall_03.wav'),
    346694: ('Adam_N', 'Body fall_02.wav'),
    346695: ('Adam_N', 'Body fall_01.wav'),
    348243: ('newagesoup', 'PUNCH-BOXING-02.wav'),
    365554: ('Caitlin_100', 'Opening a bag of crisps and eating them.mp3'),
    379343: ('Leafs67', 'Carrot Crunching.wav'),
    380488: ('Pinball_Wiz', 'Sword Swipes'),
    384214: ('Vidrik', 'Woman moaning.wav'),
    389699: ('suspensiondigital', 'Door Open Mid.wav'),
    389805: ('krnash', 'Tearing Cotton Cloth.wav'),
    390124: ('XPLOman', 'Door Creak 01'),
    390583: ('jos1964', 'pasostapete2.wav'),
    393454: ('rafaelawho', 'ZIPPER 3.wav'),
    395266: ('deleted_user_6479820', 'Sword Movement Single 1'),
    395342: ('ihitokage', 'Woosh 7'),
    395423: ('ihitokage', 'Bone break/crack 4'),
    396799: ('scorpion67890', 'Male Death 2'),
    398407: ('Caitlin_100', 'Tablets being shaken in a tub'),
    399626: ('SoundsForHim', 'Male grunt.MP3'),
    405112: ('monte32', 'WoodType_1_Footstep_LeatherBoot.wav'),
    405114: ('monte32', 'WoodType_1_Footstep_Sneakers.wav'),
    405664: ('apinasaundi', 'found teippi 1.wav'),
    405705: ('apinasaundi', 'found matress hit.wav'),
    406678: ('tlcolbe', 'Male dress shoes_fast walk_draggingly slow.wav'),
    411540: ('myak12', 'footsteps on stairs.wav'),
    413274: ('Timmeh515', 'Door Slam'),
    413645: ('S_Beuting', 'Mixed Pickle.wav'),
    418853: ('Wizage', 'clean wet gulps.wav'),
    421478: ('vacuumfan7072', 'Back door slam.flac'),
    422756: ('KieranKeegan', 'Footsteps_Stone_2.wav'),
    428981: ('pollyschambers', 'Passos arrastados.wav'),
    151081: ('PickleJones', '01 baby crying winding down.wav'),
    388407: ('amccoy711', 'Baby Giggles.wav'),
    395197: ('bvaudio', 'Baby Laugh.mp3'),
    416667: ('FunWithSound', 'Baby Gibberish 32 (Excited).wav'),
    416657: ('FunWithSound', 'Baby Gibberish - Wee-Ooh.wav'),
    346663: ('Adam_N', 'Baby Cry.wav'),
    351770: ('kennysvoice', 'Fussy Baby FX.mp3'),
    10332: ('batchku', 'caged birds need H2o & light.aif'),
    10347: ('batchku', '4th dimension banshee death.aif'),
    10356: ('batchku', 'bad dental plan.aif'),
    10360: ('batchku', "fingernails won't save you 2.aif"),
    13837: ('adcbicycle', '4.wav'),
    21066: ('elonen', 'in_sauna_2.wav'),
    59992: ('qubodup', 'Swosh Sword Swing'),
    59995: ('qubodup', 'swosh-08.flac - "stick cutting air"'),
    119145: ('esperri', 'Shower.wav'),
    124372: ('lollosound', '23 FIACCOLA PASS.aiff'),
    148972: ('Adam_N', 'Squelch_4.wav'),
    155516: ('Planet-Leader', 'FireExtinguisher.wav'),
    160350: ('qubodup', 'Hiss.flac'),
    166124: ('Adam_N', 'Groan_male.wav'),
    167454: ('Kneedless', 'gurgle then slurp.wav'),
    185069: ('juryduty', 'dragonroar.wav'),
    196718: ('PaulMorek', 'SZ_Zombies_04.wav'),
    196720: ('PaulMorek', 'SZ_Zombies_02.wav'),
    196721: ('PaulMorek', 'SZ_Zombies_01.wav'),
    196723: ('PaulMorek', 'SZ_Zombies_05.wav'),
    202066: ('harleto', 'härg2.3.wav'),
    202072: ('harleto', 'härg9.0.wav'),
    209576: ('Zott820', 'Baste Gurgle'),
    218894: ('Halgrimm', 'human grunts 2'),
    218895: ('Halgrimm', 'human grunts 3'),
    220058: ('Hjaarlmarch', 'kargyraa Throat Singing'),
    233170: ('JarredGibb', 'Pig - Grunt 2 - 96kHz.wav'),
    233171: ('JarredGibb', 'Pig - Grunt 3 - 96kHz.wav'),
    233172: ('JarredGibb', 'Pig - Grunt 4 - 96kHz.wav'),
    233173: ('JarredGibb', 'Pig - Grunt 5 (deep) - 96kHz.wav'),
    234235: ('ProductionNow', 'Small Bones Breaking.wav'),
    234550: ('Electroviolence', 'Bonfire 2'),
    269111: ('VisualPony', 'Hissing'),
    320345: ('syrvive', 'Dino Hiss Dragon Roar'),
    323496: ('Spennnyyy', 'Dragon Breathing Fire'),
    345731: ('noahpardo', 'Deep Roar Burp.wav'),
    352391: ('noahpardo', 'NPX Breath and Spit "puh".wav'),
    354095: ('Bini_trns', 'Seven branches are breaking (short), close up, H6.wav'),
    354097: ('Bini_trns', 'rip of a rotten bough, close up, H6.wav'),
    354098: ('Bini_trns', 'rip of a rotten bough slowly, close up, cracking, H6.wav'),
    360942: ('gprosser', 'splat.ogg'),
    361030: ('gprosser', 'splat2.ogg'),
    371839: ('Iamgiorgio', 'J7_fire extinguisher.mp3'),
    376834: ('13GPanska_Bernard_David', '13GBernardD_benzin.wav'),
    378639: ('13FPanska_Kolar_Jan', 'fire_short.wav'),
    386163: ('ldezem', 'Gas furnace - Ignition tight'),
    386164: ('ldezem', 'Gas furnace - Ignition long'),
    386379: ('ldezem', 'Torch - Ignite flame on'),
    386385: ('ldezem', 'Torch - Ignite flame on soft'),
    387924: ('Aegersum', 'Fire -massive no cracking.wav'),
    389615: ('_stubb', 'Growl 4'),
    389617: ('_stubb', 'Growl 2'),
    389708: ('suspensiondigital', 'Large Angry Cats.wav'),
    395336: ('ihitokage', 'Woosh 10'),
    395339: ('ihitokage', 'Woosh 4'),
    395361: ('ihitokage', 'Hit 1'),
    396048: ('rezidentevil', 'hard breath.wav'),
    396240: ('weaveofkev', 'Welding_Electric Sparks.wav'),
    398448: ('brachern', 'Match Ignite (No Strike)'),
    402402: ('MattLeschuck', 'splatter.wav'),
    405753: ('davidh4976', 'sizzle4-water-into-hot-pan.wav'),
    405754: ('davidh4976', 'sizzle3-water-into-hot-pan.wav'),
    411034: ('anvil278', 'SpitintoSinkSplat.wav'),
    411070: ('Hjkloom11', 'Crumpling Leaves'),
    413292: ('Timmeh515', 'Fist Hitting Hand'),
    426229: ('derjuli', 'zombie breath'),
    433735: ('Voices_Of_Marz', 'TiffanyMarzVO_Shrieker_Screeching_Screaming_Nazgul_Demon_Voice.wav'),
}


# ---------------------------------------------------------------------------------------------------------------- loudness (ITU-R BS.1770's K weighting)
def _kweight(x, sr):
    g, q, fc = 3.999843853973347, 0.7071752369554196, 1681.974450955533
    k = np.tan(np.pi * fc / sr)
    vh = 10 ** (g / 20)
    vb = vh ** 0.4996667741545416
    a0 = 1 + k / q + k * k
    y = signal.lfilter([(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0], x)
    fc, q = 38.13547087602444, 0.5003270373238773
    k = np.tan(np.pi * fc / sr)
    a0 = 1 + k / q + k * k
    return signal.lfilter([1, -2, 1], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0], y)


def loudness(x, sr=SR, win=0.3):
    """The K-weighted level of the loudest `win` seconds, dB."""
    y = _kweight(x, sr) ** 2
    n = max(1, min(int(win * sr), len(y)))
    c = np.concatenate([[0.0], np.cumsum(y)])
    return -0.691 + 10 * np.log10(((c[n:] - c[:-n]) / n).max() + 1e-12)


def gain(x, dbs):
    return x * 10 ** (dbs / 20.0)


# ---------------------------------------------------------------------------------------------------------------- one layer
_cache = {}


def load(src, clip):
    if clip not in _cache:
        with wave.open(os.path.join(src, str(clip), "%d.wav" % clip)) as w:
            assert w.getsampwidth() == 2 and w.getframerate() == SRC_SR, "clip %d is not 16-bit 44.1 kHz" % clip
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768.0
            _cache[clip] = x.reshape(-1, w.getnchannels()).mean(axis=1)
    return _cache[clip]


def _denoise(x, noise, amount=1.6, floor=0.16):
    """Take a steady background out of a cut: a soft spectral gate against the mean spectrum of `noise`. Gentle on purpose (a floor of -16 dB, smoothed over time and pitch): a hard one leaves chirps."""
    n, hop = 1024, 256
    _, _, z = signal.stft(x, SRC_SR, nperseg=n, noverlap=n - hop)
    _, _, zn = signal.stft(noise, SRC_SR, nperseg=n, noverlap=n - hop)
    prof = np.sqrt((np.abs(zn) ** 2).mean(axis=1, keepdims=True))
    m = np.abs(z)
    g = np.clip(1.0 - (amount * prof / (m + 1e-12)) ** 2, floor ** 2, 1.0) ** 0.5
    g = signal.convolve2d(g, np.ones((5, 7)) / 35.0, mode="same", boundary="symm")
    _, y = signal.istft(z * g, SRC_SR, nperseg=n, noverlap=n - hop)
    return y[:len(x)] if len(y) >= len(x) else np.pad(y, (0, len(x) - len(y)))


def layer(src, spec):
    x = load(src, spec["clip"])
    a, b = int(spec["t0"] * SRC_SR), min(int(spec["t1"] * SRC_SR), len(x))
    assert b - a > 400, "clip %d has nothing at %.2f..%.2f" % (spec["clip"], spec["t0"], spec["t1"])
    y = x[a:b] - x[a:b].mean()
    if spec["clean"] is not None:
        y = _denoise(y, x[int(spec["clean"][0] * SRC_SR):int(spec["clean"][1] * SRC_SR)])
    pad = np.zeros(4096)
    y = np.concatenate([pad, y, pad])
    if spec["hp"]:
        y = al.hp(y, SRC_SR, spec["hp"], order=3)
    if spec["glide"] is not None:
        # a sliding rate: walk through the source with a step that goes from r0 to r1, on a band-limited copy
        r0, r1 = spec["glide"]
        y = al.lp(y, SRC_SR, SR * 0.45 / max(r0, r1, 1.0), order=8)[len(pad):-len(pad)]
        secs = len(y) / SRC_SR / (0.5 * (r0 + r1))
        n = int(secs * SR)
        step = np.linspace(r0, r1, n) * SRC_SR / SR
        pos = np.cumsum(step) - step[0]
        y = np.interp(pos[pos < len(y) - 1], np.arange(len(y)), y)
    else:
        fr = Fraction(SR / (SRC_SR * spec["rate"])).limit_denominator(240)
        y = signal.resample_poly(y, fr.numerator, fr.denominator)
        cut = int(round(len(pad) * fr.numerator / fr.denominator))
        y = y[cut:-cut]
    if spec["lp"]:
        y = al.lp(y, SR, spec["lp"], order=4)
    y = al.fade(y, SR, spec["fin"] * 1000.0, min(spec["fout"], len(y) / SR * 0.6) * 1000.0)
    if spec["drive"]:
        y = np.tanh(gain(y, spec["drive"]) / (np.abs(y).max() + 1e-9))
    for _ in range(3):                                         # a crack is all peak: held to CREST dB over its own loudness, or it alone decides how quiet the whole sound must be
        y = limit(gain(y, -loudness(y)), 10 ** (CREST / 20.0))
    return gain(y, -loudness(y))


_ir = None


def room_ir():
    """One small hard place for all of them: a concrete corridor with a carpet (half a second, darker as it dies)."""
    global _ir
    if _ir is None:
        _ir = al.schroeder_ir(SR, np.random.default_rng(6030), secs=0.75, pre_ms=11.0, bands=((110, 500, 0.62), (500, 2200, 0.46), (2200, 5200, 0.22)))
    return _ir


def hall_ir():
    """The stairwell: thirty floors of bare concrete, heard from a flat (two and a half seconds)."""
    return al.schroeder_ir(SR, np.random.default_rng(6031), secs=2.6, pre_ms=38.0, bands=((110, 500, 2.4), (500, 2200, 2.0), (2200, 5200, 0.9)))


def limit(x, ceiling=CEILING, knee=0.62):
    """Leaves everything under `knee` x the ceiling alone and rounds the rest off under it."""
    k = ceiling * knee
    a = np.abs(x)
    over = a > k
    y = x.copy()
    y[over] = np.sign(x[over]) * (k + (ceiling - k) * np.tanh((a[over] - k) / (ceiling - k)))
    return y


def to_loudness(x, target):
    """Bring x to the target loudness under the peak ceiling. A sound that is all attack cannot get there without being crushed: it stops at 9 dB over what its peak allows."""
    g = target - loudness(x)
    g = min(g, 20 * np.log10(CEILING / (np.abs(x).max() + 1e-9)) + 9.0)
    for _ in range(12):
        y = limit(gain(x, g))
        miss = target - loudness(y)
        if abs(miss) < 0.1 or (miss > 0 and g > 20 * np.log10(CEILING / (np.abs(x).max() + 1e-9)) + 8.9):
            break
        g += miss * 0.8
    return y


def loop_of(x, secs):
    """A seamless loop: `secs` of x whose last stretch is cross-faded (equal power) into what came before its first sample."""
    n = int(secs * SR)
    f = min(int(1.2 * SR), len(x) - n)
    assert f > SR // 4, "not enough sound for a %.1f s loop" % secs
    y = x[f:f + n].copy()
    t = np.linspace(0.0, np.pi / 2.0, f)
    y[-f:] = y[-f:] * np.cos(t) + x[:f] * np.sin(t)
    return y


def even(x, win=0.4, amount=0.7):
    """Levels a texture's slow swells, so its loop does not pump."""
    n = int(win * SR)
    env = np.sqrt(np.maximum(signal.fftconvolve(x * x, np.hanning(n) / np.hanning(n).sum(), mode="same"), 1e-10))
    return x * (np.median(env) / env) ** amount


def make(src, name):
    r = RECIPES[name]
    parts = [(int(s["at"] * SR), gain(layer(src, s), s["db"])) for s in r["layers"]]
    if r["loop"]:
        n = min(len(p) for _, p in parts)
        x = sum(even(p)[:n] for _, p in parts)
    else:
        n = max(at + len(p) for at, p in parts)
        x = np.zeros(n)
        for at, p in parts:
            x[at:at + len(p)] += p
    if r["room"] is not None:
        tail = np.zeros(int((2.4 if r["hall"] else 0.55) * SR))
        dry = np.concatenate([x, tail])
        wet = al.reverb(dry, SR, hall_ir() if r["hall"] else room_ir())
        x = dry + wet * (al.rms(dry) / (al.rms(wet) + 1e-12)) * 10 ** (r["room"] / 20.0)
    if r["loop"]:
        x = loop_of(x, r["loop"])
        k = np.concatenate([x, x, x])                          # (filtered as a ring, so the join stays a join)
        k = al.lp(al.hp(k, SR, 35.0), SR, r["hi"], order=6)
        x = k[len(x):2 * len(x)]
    else:
        pad = np.zeros(int(0.05 * SR))
        x = al.lp(al.hp(np.concatenate([pad, x, pad]), SR, 35.0), SR, r["hi"], order=6)[len(pad):-len(pad)]
        e = np.sqrt(np.maximum(signal.fftconvolve(x * x, np.ones(256) / 256, mode="same"), 0.0))
        live = np.nonzero(e > e.max() * 10 ** (-46 / 20.0))[0]
        first = np.nonzero(e > e.max() * 10 ** (-34 / 20.0))[0][0]
        x = x[max(0, first - int(0.004 * SR)):min(len(x), live[-1] + int(0.03 * SR))]          # (it answers at once: no silence in front)
        x = al.fade(x, SR, 3.0, 45.0)
    return to_loudness(x - x.mean(), r["loud"])


# ---------------------------------------------------------------------------------------------------------------- credits + the gate
def used():
    out = {}
    for name, r in RECIPES.items():
        for s in r["layers"]:
            out.setdefault(s["clip"], []).append(name)
    return out


def credits():
    lines = [BEGIN, "",
             "**Recorded sounds (round 60).** `creatures/*.wav`, `fire/*.wav`, `baby/*.wav`, `body/*.wav`, `fight/*.wav`, `foley/*.wav` and `story/scream_*.wav` are cut, slowed, layered and levelled from the recordings below by `tools/cut_recordings.py` (its `RECIPES` say which seconds of which",
             "recording make each sound). All of them are **CC0 / public domain** (https://creativecommons.org/publicdomain/zero/1.0/), taken from the FSD50K collection of Freesound clips",
             "(https://zenodo.org/records/4060432). No credit is required; these people recorded the building's voices and are thanked for it.", "",
             "| Freesound clip | Recorded by | Called | Used in |", "|---|---|---|---|"]
    for clip, names in sorted(used().items()):
        who, title = CLIPS[clip]
        short = sorted({n.split("/")[-1].rsplit("_", 1)[0] if n.split("/")[-1].rsplit("_", 1)[-1].isdigit() else n.split("/")[-1] for n in names})
        lines.append("| %d | %s | %s | %s |" % (clip, who.replace("|", "/"), title.replace("|", "/"), ", ".join(short)))
    return "\n".join(lines + ["", END])


def write_credits():
    text = open(LICENCE, encoding="utf-8").read()
    block = credits()
    if BEGIN in text:
        text = text[:text.index(BEGIN)] + block + text[text.index(END) + len(END):]
    else:
        text = text.rstrip("\n") + "\n\n" + block + "\n"
    open(LICENCE, "w", encoding="utf-8").write(text)


def check():
    bad = []
    for clip in used():
        if clip not in CLIPS:
            bad.append("recording %d is used but not named in CLIPS" % clip)
    for clip in CLIPS:
        if clip not in used():
            bad.append("recording %d is named in CLIPS but nothing uses it" % clip)
    for name in RECIPES:
        if not os.path.exists(os.path.join(AUDIO, name + ".wav")):
            bad.append("%s.wav has a recipe and no file" % name)
    have = {C + f[:-4] for f in os.listdir(os.path.join(AUDIO, "creatures")) if f.endswith(".wav")} if os.path.isdir(os.path.join(AUDIO, "creatures")) else set()
    have |= {B + f[:-4] for f in os.listdir(os.path.join(AUDIO, "baby")) if f.endswith(".wav")}
    have |= {F + f[:-4] for f in os.listdir(os.path.join(AUDIO, "fire")) if f.endswith(".wav")}
    for d in (P, X, H):
        have |= {d + f[:-4] for f in os.listdir(os.path.join(AUDIO, d)) if f.endswith(".wav")}
    have |= {S + f[:-4] for f in os.listdir(os.path.join(AUDIO, S)) if f.startswith("scream") and f.endswith(".wav")}
    for name in sorted(have - set(RECIPES)):
        bad.append("%s.wav is there and no recipe says where it came from" % name)
    if not bad and credits() not in open(LICENCE, encoding="utf-8").read():
        bad.append("assets/audio/LICENSE.md's list of recordings is out of date: run the script once")
    for b in bad:
        print("  " + b)
    print("cut_recordings: %s (%d sounds out of %d recordings)" % ("OK" if not bad else "%d PROBLEMS" % len(bad), len(RECIPES), len(used())))
    return 1 if bad else 0


def main():
    args = sys.argv[1:]
    if "--check" in args:
        return check()
    if "--list" in args:
        for name, r in RECIPES.items():
            print("%-34s %s" % (name, "  +  ".join("%d %.2f-%.2f x%s %+d dB" % (s["clip"], s["t0"], s["t1"], s["rate"] if s["glide"] is None else "%.2f..%.2f" % s["glide"], s["db"]) for s in r["layers"])))
        return 0
    if "--fetch" in args:
        for clip in sorted(used()):
            print("https://freesound.org/s/%d/   (in FSD50K: clips/{dev,eval}/%d.wav)" % (clip, clip))
        return 0
    if "--src" not in args:
        print(__doc__)
        return 2
    i = args.index("--src")
    src = args[i + 1]
    names = [a for a in args[:i] + args[i + 2:] if not a.startswith("--")]
    todo = [n for n in RECIPES if not names or any(k in n for k in names)]
    for name in todo:
        x = make(src, name)
        path = os.path.join(AUDIO, name + ".wav")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        al.write_wav(path, x, SR)
        print("%-36s %5.2f s  loud %6.1f (%5.1f)  peak %5.1f  %s" % (name, len(x) / SR, loudness(x), RECIPES[name]["loud"], al.db(np.abs(x).max()), hashlib.md5(open(path, "rb").read()).hexdigest()[:8]))
    if all(c in CLIPS for c in used()):
        write_credits()
    else:
        print("credits NOT written: name these in CLIPS first:", sorted(c for c in used() if c not in CLIPS))
    return 0


if __name__ == "__main__":
    sys.exit(main())

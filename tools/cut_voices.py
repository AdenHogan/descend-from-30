#!/usr/bin/env python3
"""The neighbours' voices: NOISES THAT SOUND LIKE WORDS (the owner, 2026-12-26: "something like Dave the Diver. Noises that sound like words, recorded and inputted").

A voice is a folder of short pieces, assets/audio/voices/<voice>_NN.wav, and a row in assets/audio/voices/voices.json. scripts/babble.gd strings pieces together to the length of the line in the bubble,
so nobody ever says a real sentence and one voice does for every line there will ever be. Two ways to make one:

  A RECORDING OF SOMEBODY MAKING THE NOISES (what we want: docs/VOICES.md is the sheet to read from)
      python3 tools/cut_voices.py --noises my_recording.wav --voice w1
      Every noise with a gap of silence round it becomes one piece, whole. It replaces that voice's pieces; nothing else has to change.

  A STAND-IN, CUT FROM ORDINARY READING (what is in the game until then)
      python3 -I tools/cut_voices.py --stand-ins <folder with <reader>/a.mp3>
      Public-domain readings (`READERS`) are cut into single syllables, and only the syllables are kept, in no order: strung together at random they have a person's voice and no words.

  python3 tools/cut_voices.py --check     THE GATE: every piece has its row, every row its piece, every voice enough of them, all at one loudness

Either way each piece is trimmed, brought to one loudness and to its voice's own middle pitch, so the game can lay a tune over a line (up at the end of a question) instead of jumping about.
Needs numpy, scipy and ffmpeg. A recording is untrusted data: ffmpeg turns it into samples and only the samples are read.
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import numpy as np  # noqa: E402
from scipy import signal  # noqa: E402

import audiolib as al  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, ".."))
OUT = os.path.join(ROOT, "assets", "audio", "voices")
SR = 22050
KEEP = 26                      # pieces kept of a stand-in: enough that a line never repeats one
LEVEL = -21.0                  # dB RMS of every piece's loud part
LEAST = 12

# voice: (folder, who, what they were reading, where it is). All dedicated to the public domain (CC0 1.0) by LibriVox's readers: their own licence line was read on each item's page, 2026-12-26.
READERS = {
    "w1": ("cori", "Cori Samuel", "Frankenstein", "https://archive.org/details/frankenstein_cs_librivox"),
    "w2": ("ruth", "Ruth Golding", "The Haunted Man", "https://archive.org/details/haunted_man_rg_librivox"),
    "m1": ("phil", "Phil Benson", "The Experienced English Housekeeper", "https://archive.org/details/experienced_housekeeper_pb_librivox"),
    "m2": ("simon", "Simon Evers", "Buried Alive", "https://archive.org/details/buried_alive_1306_librivox"),
}


def read(path, seconds=300):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-t", str(seconds), "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"], capture_output=True, check=False).stdout
    return np.frombuffer(raw[:len(raw) // 2 * 2], dtype="<i2").astype(float) / 32768.0


def envelope(x, lo=300.0, hi=3000.0, ms=22.0):
    """How loud the voice is, moment by moment (dB, a value every 5 ms)."""
    y = al.bp(x, SR, lo, hi) ** 2
    n = int(ms / 1000 * SR)
    y = np.convolve(y, np.hanning(n) / np.hanning(n).sum(), "same")[::SR // 200]
    return 10 * np.log10(y + 1e-9)


def pitch(x):
    """The middle pitch of a piece (Hz) and how much of it is voiced (0-1)."""
    n, hop, f, good = 1024, 256, [], 0
    total = max(1, (len(x) - n) // hop + 1)
    y = al.lp(x, SR, 900.0)
    for i in range(0, max(1, len(x) - n + 1), hop):
        w = y[i:i + n]
        if len(w) < n:
            w = np.pad(w, (0, n - len(w)))
        w = w * np.hanning(n)
        a = np.fft.irfft(np.abs(np.fft.rfft(w, 2 * n)) ** 2)[:n]
        lo, hi = SR // 340, SR // 70
        k = lo + int(np.argmax(a[lo:hi]))
        if a[0] > 0 and a[k] / a[0] > 0.45:
            good += 1
            f.append(SR / k)
    return (float(np.median(f)) if f else 0.0), good / total


def trim(x, under=-32.0):
    e = envelope(x)
    on = np.where(e > e.max() + under)[0]
    return x[max(0, (on[0] - 2)) * (SR // 200):min(len(e), on[-1] + 4) * (SR // 200)] if len(on) else x


def syllables(x):
    """[(start, end)] of the single syllables in a stretch of reading: from one dip in the loudness to the next, round one loud middle."""
    e = envelope(x)
    top = np.percentile(e, 95)
    peaks, _ = signal.find_peaks(e, height=top - 14, prominence=5.0, distance=18)
    out = []
    for i, p in enumerate(peaks[1:-1], 1):
        a = peaks[i - 1] + int(np.argmin(e[peaks[i - 1]:p]))
        b = p + int(np.argmin(e[p:peaks[i + 1]]))
        if 0.11 <= (b - a) / 200 <= 0.32 and e[p] - max(e[a], e[b]) >= 6.0:
            out.append((a * (SR // 200), b * (SR // 200)))
    return out


def noises(x):
    """[(start, end)] of the noises in a recording of somebody making them: whatever has a fifth of a second of quiet round it."""
    e = envelope(x)
    floor = np.percentile(e, 10)
    on = e > max(floor + 10.0, np.percentile(e, 97) - 34.0)
    out, start, quiet = [], None, 0
    for i, v in enumerate(on):
        if v:
            start = i if start is None else start
            quiet = 0
        elif start is not None:
            quiet += 1
            if quiet >= 40:
                out.append((start, i - quiet))
                start = None
    if start is not None:
        out.append((start, len(on) - 1))
    s = SR // 200
    return [(max(0, a - 4) * s, (b + 8) * s) for a, b in out if 0.07 <= (b - a) / 200 <= 1.6]


def tone(x):
    """What it sounds like, roughly (for choosing pieces that differ): how the loudness is spread over the pitch range, and the length."""
    s = np.abs(np.fft.rfft(x, 8192)) ** 2
    f = np.fft.rfftfreq(8192, 1 / SR)
    b = [10 * np.log10(s[(f >= lo) & (f < hi)].sum() + 1e-9) for lo, hi in ((150, 400), (400, 700), (700, 1100), (1100, 1700), (1700, 2500), (2500, 3800), (3800, 7000))]
    return np.append(np.array(b) - np.mean(b), len(x) / SR * 40)


def pieces(x, spans, keep):
    got = []
    for a, b in spans:
        y = x[a:b]
        f, voiced = pitch(y)
        if voiced >= (0.6 if keep else 0.0):
            got.append([y, f])
    mid = float(np.median([f for _, f in got if f > 0]) or 0.0)
    if keep:
        got = [g for g in got if 0.8 < g[1] / mid < 1.25]
        t = np.array([tone(g[0]) for g in got])
        chosen = [int(np.argmin(np.abs(t - np.median(t, axis=0)).sum(1)))]
        while len(chosen) < min(keep, len(got)):                    # the one least like any already taken
            d = np.min([np.abs(t - t[c]).sum(1) for c in chosen], axis=0)
            chosen.append(int(np.argmax(np.where(d > np.percentile(d, 92), 0, d))))          # (not the oddest of all: those are the bad cuts)
        got = [got[i] for i in chosen]
    out = []
    for y, f in got:
        if f > 0 and keep:                                         # its own pitch to the voice's middle one (a tune is laid over the line in the game)
            y = signal.resample(y, max(16, int(len(y) * f / mid)))
        y = al.hp(y, SR, 80.0)
        y = al.fade(y, SR, 9.0, 22.0)
        loud = np.sort(y ** 2)[len(y) // 2:].mean()
        y = np.clip(y * 10 ** (LEVEL / 20) / np.sqrt(loud + 1e-12), -0.89, 0.89)
        out.append((y, mid))
    return out


def table():
    p = os.path.join(OUT, "voices.json")
    return json.load(open(p, encoding="utf-8")) if os.path.exists(p) else {}


def write(voice, made, who):
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.startswith(voice + "_") and f.endswith(".wav"):
            os.remove(os.path.join(OUT, f))
    rows = []
    for i, (y, _) in enumerate(made):
        name = "%s_%02d" % (voice, i)
        al.write_wav(os.path.join(OUT, name + ".wav"), y, SR)
        rows.append({"f": name, "syl": max(1, int(round(len(y) / SR / 0.2))), "len": round(len(y) / SR, 3)})
    t = table()
    t[voice] = {"by": who, "hz": round(made[0][1], 1), "pieces": rows}
    json.dump(t, open(os.path.join(OUT, "voices.json"), "w", encoding="utf-8"), indent=1, sort_keys=True)
    print("%s: %d pieces, %.0f Hz, %.2f s each on average  (%s)" % (voice, len(rows), made[0][1], np.mean([r["len"] for r in rows]), who))


def check():
    import wave
    bad = []
    t = table()
    named = {r["f"] for v in t.values() for r in v["pieces"]}
    there = {f[:-4] for f in os.listdir(OUT) if f.endswith(".wav")}
    bad += ["%s.wav has no row" % f for f in sorted(there - named)] + ["%s has a row and no sound" % f for f in sorted(named - there)]
    for v, d in t.items():
        if len(d["pieces"]) < LEAST:
            bad.append("%s has only %d pieces (%d at least)" % (v, len(d["pieces"]), LEAST))
    if not {"w1", "w2", "m1", "m2"} <= set(t):
        bad.append("one of the four voices is gone")
    for f in sorted(there & named):
        w = wave.open(os.path.join(OUT, f + ".wav"))
        y = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2") / 32768.0
        loud = 10 * np.log10(np.sort(y ** 2)[len(y) // 2:].mean() + 1e-12)
        if abs(loud - LEVEL) > 3.0:
            bad.append("%s is at %.0f dB, not %.0f" % (f, loud, LEVEL))
        if abs(y[0]) > 0.01 or abs(y[-1]) > 0.01:
            bad.append("%s starts or ends with a click" % f)
    print("\n".join(bad) if bad else "voices: %d, %d pieces, all in order" % (len(t), len(there)))
    return 1 if bad else 0


def main():
    a = sys.argv[1:]
    if "--check" in a:
        return check()
    if "--stand-ins" in a:
        src = a[a.index("--stand-ins") + 1]
        for v, (folder, who, book, _) in READERS.items():
            x = read(os.path.join(src, folder, "a.mp3"))[int(25 * SR):]               # (past the announcement)
            write(v, pieces(x, syllables(x), KEEP), "stand-in: %s, reading %s" % (who, book))
        return 0
    if "--noises" in a and "--voice" in a:
        x = read(a[a.index("--noises") + 1], 1200)
        got = pieces(x, noises(x), 0)
        if len(got) < LEAST:
            print("only %d noises found: leave about a second of quiet between them, or record more (docs/VOICES.md)" % len(got))
            return 1
        write(a[a.index("--voice") + 1], got, "recorded: " + os.path.basename(a[a.index("--noises") + 1]))
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main())

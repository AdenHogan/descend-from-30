#!/usr/bin/env python3
"""baby.py - the art of quest 003 "The Babysitter" (scripts/quest_baby.gd): a baby in a sling, as it hangs on the front of whoever carries it, and the pram it is found in.

  python3 tools/art/baby.py           write assets/quest/*.png
  python3 tools/art/baby.py --check   THE GATE: the files are what this script draws

`bundle.png` is drawn at the people's own grain (Joe and the neighbours are 1.75 screen px to a drawn px): scripts/baby_bundle.gd hangs it on the chest, over the body, so nobody's body is redrawn.
The pram is the corridor's own (assets/corridor/decals/pram.png, tools/art/corridor_props3d.py), with the baby laid in it.
"""
import os
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "quest")
PRAM = os.path.join(ROOT, "assets", "corridor", "decals", "pram.png")

TONES = {
    # the hat
    "1": "fff0b8", "2": "ecd284", "3": "c4a256",
    # the face: lit, plain, shaded; a shut eye; a cheek
    "f": "f6cfae", "g": "e2ae8a", "d": "b87f62", "e": "6b4438", "k": "eaa08a",
    # the blanket: lit, plain, shaded, its deepest fold, the stripe on it (lit and shaded)
    "a": "fbf7ec", "b": "dfd8c6", "c": "b3aa96", "x": "7f7766", "s": "8fb0c4", "t": "6d8ca0",
    # the sling's cloth
    "l": "a45f4c", "m": "7f4438", "n": "55292a",
}

# The sling goes over both shoulders and round the back; the baby sits high in it, facing in, asleep on the chest.
BUNDLE = [
    "l..........",
    "ml.1122....",
    ".l112223.m.",
    ".mfffggd.n.",
    ".lefgegdmm.",
    ".lkffggdmn.",
    "alafggdbcmn",
    "abaabbbcccn",
    "asabsbbtccx",
    "labsbbtbcxn",
    "lmaabbbccxn",
    ".lmmbbccnn.",
    "..lmmmnnn..",
]

# Lying in the pram, seen over its side: the hat and the face against the hood, the blanket drawn up to the chin.
IN_PRAM = [
    ".1122....",
    "112223...",
    "1fffgg...",
    "gefgeg.b.",
    "gkffgdabb",
    "babggabbb",
]
IN_PRAM_AT = (16, 10)


def draw(rows, im=None, at=(0, 0)):
    if im is None:
        im = Image.new("RGBA", (max(map(len, rows)), len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                h = TONES[ch]
                im.putpixel((at[0] + x, at[1] + y), (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255))
    return im


def build():
    pram = Image.open(PRAM).convert("RGBA")
    return {"bundle.png": draw(BUNDLE), "pram.png": pram.copy(), "pram_baby.png": draw(IN_PRAM, pram.copy(), IN_PRAM_AT)}


def main():
    bad = 0
    os.makedirs(OUT, exist_ok=True)
    for name, im in build().items():
        path = os.path.join(OUT, name)
        if "--check" in sys.argv:
            have = Image.open(path).convert("RGBA") if os.path.exists(path) else None
            if have is None or have.size != im.size or have.tobytes() != im.tobytes():
                print("  %s is not what baby.py draws" % name)
                bad += 1
        else:
            im.save(path)
    print("baby: %s" % ("OK" if not bad else "%d PROBLEMS" % bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

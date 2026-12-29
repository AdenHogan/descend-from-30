#!/usr/bin/env python3
"""baby.py - the art of quest 003 "The Babysitter" (scripts/quest_baby.gd): a baby in a carrier on somebody's back, as it is seen over their shoulder, and the pram it is found in.

  python3 tools/art/baby.py           write assets/quest/*.png
  python3 tools/art/baby.py --check   THE GATE: the files are what this script draws

`baby.png` is a strip of cells (ORDER), drawn at the people's own grain (Joe and the neighbours are 1.75 screen px to a drawn px): scripts/baby_bundle.gd hangs it at the shoulder, behind the body, so nobody's body is redrawn.
The pram is the corridor's own (assets/corridor/decals/pram.png, tools/art/corridor_props3d.py), with the baby laid in it.
"""
import os
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "quest")
PRAM = os.path.join(ROOT, "assets", "corridor", "decals", "pram.png")

TONES = {
    # the hood (the suit's own blue: on Vivianne a yellow one was lost in her hair)
    "1": "c6e6f2", "2": "93bdd4", "3": "5f87a4",
    # the face: lit, plain, shaded; a shut eye; a cheek
    "f": "f6cfae", "g": "e2ae8a", "d": "b87f62", "e": "14101a", "k": "eaa08a", "o": "7c2c34", "p": "e8868a", "P": "c25660", "w": "9fd4ea",
    # the blanket: lit, plain, shaded, its deepest fold, the stripe on it (lit and shaded)
    "a": "fbf7ec", "b": "dfd8c6", "c": "b3aa96", "x": "7f7766", "s": "8fb0c4", "t": "6d8ca0",
    # the sling's cloth
    "l": "a45f4c", "m": "7f4438", "n": "55292a",
}

# On somebody's back, in a carrier, facing the way they walk (they look to the right, so their back is on the left): the head comes over the shoulder, the carrier's cloth goes down behind it. Drawn
# UNDER the body (scripts/baby_bundle.gd), so the shoulder covers what it would. Owner, round 77: "on the characters back poking out from the shoulder, sort of like banjo and kazooie".
FACES = {
    "content": ["1ffffffgg", "1ffeffegg", "1ffeffegd", "1fkfffkgd", ".ffffoggd", "..fffggd."],
    "blink": ["1ffffffgg", "1ffffffgg", "1feeffeed", "1fkfffkgd", ".ffffoggd", "..fffggd."],
    "giggle": ["1ffffffgg", "1ffefffeg", "1fefefefe", "1fkoookgd", ".ffopoggd", "..fffggd."],
    "whee": ["1ffeffegg", "1ffeffegg", "1ffffffgd", "1fkoookgd", ".ffoPoggd", "..fooogd."],
    "fright": ["1feffefgg", "1ffeffegg", "1ffeffegd", "1ffffffgd", ".fffoogdd", "..fffggd."],
    "cry": ["1ffffffgg", "1feeffeed", "1fwffffwd", "1fwoooowd", ".foPPPogd", "..foooggd"[:9]],
}
HAT = [".12...23.", "12a122b33", ".1112223.", "111122223"]      # a hood with ears
BODY = {        # under the chin: the sleeves, the carrier
    "down": ["..sssstt...", ".lssssttm..", ".lmsssttmn.", ".llmmmmmnn.", ".lllmmmmnn.", ".llmmmmmnn.", "..lmmmmnn..", "...mmnnn..."],
    "up": ["..sssstt...", ".llssssttm.", ".lmsssttmn.", ".llmmmmmnn.", ".lllmmmmnn.", ".llmmmmmnn.", "..lmmmmnn..", "...mmnnn..."],
}
ARMS_UP = {(0, 2): "f", (0, 3): "f", (1, 3): "f", (0, 4): "s", (1, 4): "s", (0, 5): "s", (1, 5): "s", (0, 6): "s", (1, 6): "s", (1, 7): "s", (1, 8): "s", (1, 9): "s", (2, 9): "s", (12, 2): "g", (12, 3): "g", (11, 3): "g", (12, 4): "t", (11, 4): "t", (12, 5): "t", (11, 5): "t", (12, 6): "t", (11, 6): "t", (11, 7): "t", (11, 8): "t", (11, 9): "t", (10, 9): "t"}
CELL = (13, 20)
# from behind (up the stairs, over the wall): the back of the hat, the carrier square on the back, its straps over both shoulders
FROM_BEHIND = [
    "...12..23....", "...112233....", "..11122233...", "..11222233...", "..12222333...", "..22223333...", "...222333....", "...fsstg.....",
    "l.lsssstttm.m", "l.llmmmmmmn.m", ".lllmmmmmmnm.", "..llllmmmmn..", "..lmllmmnmn..", "..llmmmmmnn..", "..lmmmmmnnn..", "...mmmmnnn...",
]
# on the floor, alone (they came off, they did not fall hard): sat up in the carrier, both fists at the eyes, then the mouth wide open; and rolled up small while they bounce
SAT = [
    ["..12...23...", ".12a122b33..", "..1112223...", ".111122223..", ".1ffffffgg..", ".1feeffeed..", ".1fwffffwd..", ".1fwooowgd..", "..fffoogd...", "..sssstttt..", ".ssfsssftt..", ".lsssssttmn.", ".llmmmmmmnn.", "bbaammmmnbbc", ".bbb.nn.bbc."],
    ["..12...23...", ".12a122b33..", "..1112223...", ".111122223..", ".1ffffffgg..", ".1feeffeed..", "f1fwoooowdg.", "fsfoPPPogds.", ".sfoPPPogt..", ".ssfooogtt..", "..sssssttt..", ".lsssssttmn.", ".llmmmmmmnn.", "bbaammmmnbbc", ".bbb.nn.bbc."],
]
BALL = [".12.1122...", ".12a12233..", ".112222333.", "1fffgglllm.", "1feggllmmmn", ".fffgmmmmnn", ".sssttmmmnn", "..ssttmnnn.", "...abbcn..."]


def on_back(face, arms="down"):
    im = Image.new("RGBA", CELL, (0, 0, 0, 0))
    draw(BODY[arms], im, (1, 11))
    draw(HAT, im, (2, 1))
    draw(FACES[face], im, (2, 5))
    if arms == "up":
        for (x, y), ch in ARMS_UP.items():
            draw([ch], im, (x, y + 2))
    return im


# Lying in the pram, seen over its side: the hat and the face against the hood, the blanket drawn up to the chin.
IN_PRAM = [
    ".1122....",
    "112223...",
    "1fffgg...",
    "gdfgdg.b.",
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


ORDER = ["content", "blink", "giggle", "whee", "fright", "behind", "ball", "sat_0", "sat_1"]      # (baby_bundle.gd CELLS)


def build():
    pram = Image.open(PRAM).convert("RGBA")
    sheet = Image.new("RGBA", (CELL[0] * len(ORDER), CELL[1]), (0, 0, 0, 0))
    for i, k in enumerate(ORDER):
        sheet.paste({"behind": lambda: draw(FROM_BEHIND, Image.new("RGBA", CELL, (0, 0, 0, 0)), (0, 2)), "sat_0": lambda: draw(SAT[0], Image.new("RGBA", CELL, (0, 0, 0, 0)), (0, 5)),
                     "sat_1": lambda: draw(SAT[1], Image.new("RGBA", CELL, (0, 0, 0, 0)), (0, 5)), "ball": lambda: draw(BALL, Image.new("RGBA", CELL, (0, 0, 0, 0)), (1, 5)),
                     "whee": lambda: on_back("whee", "up")}.get(k, lambda: on_back(k))(), (i * CELL[0], 0))
    return {"baby.png": sheet, "pram.png": pram.copy(), "pram_baby.png": draw(IN_PRAM, pram.copy(), IN_PRAM_AT)}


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

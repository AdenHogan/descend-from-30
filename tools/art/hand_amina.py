#!/usr/bin/env python3
"""HAND-AUTHORED PIXEL FRAMES (owner 2026-12-02: "you're trying to squish the existing rig into a crouch position. This is the problem with coding the animations over making sprite sheets"; and "replicate the images I sent you,
but with our characters"). Each frame here is an EXPLICIT PIXEL MAP drawn by hand, 22 x 40 native pixels, facing right (the game flips it): not a posed skeleton. The look is the owner's reference: a narrow head of long hair framing a
tiny pale face with two black block eyes and no neck; a big soft jumper with a darker hem; thin legs; plain black shoes; flat tones in big clusters, no outline."""
import sys
from PIL import Image

W, H = 22, 40
PAL = {
    '.': None,
    'h': (106, 92, 130), 'H': (78, 66, 100), 'L': (140, 124, 164),           # hair: mid, dark, light
    's': (232, 224, 216), 'S': (170, 150, 150),                              # face (pale), shade
    'e': (8, 8, 10),                                                         # the eyes: black
    'm': (196, 150, 86), 'M': (124, 92, 56), 'N': (222, 180, 110), 'q': (138, 80, 52),   # jumper mid / dark / light / the hem's brown
    'k': (112, 100, 120),                                                    # shorts
    'p': (176, 144, 140), 'P': (140, 112, 112),                              # legs, shade
    'b': (10, 10, 12),                                                       # shoes
    'w': (226, 216, 212), 'x': (184, 150, 146),                              # the near hand, the far hand
}

HEAD = [
    ".......hhhhhhh........",
    "......hhhhhhhhh.......",
    ".....hhhhhhhhhhh......",
    ".....hhhLLhhhhhhh.....",
    ".....hhhhhhhhhhhh.....",
    ".....hhhhhhhssshh.....",
    ".....hhhhhssssshh.....",
    ".....hhhhheeseehh.....",
    ".....hhhhheeseehh.....",
    ".....hhhhhssssshh.....",
    ".....hhhhhssssshh.....",
    ".....hhhhhhsssshhh....",
    ".....hhhhhhhSShhhh....",
]
TORSO = [   # 17 rows: the jumper, arms hanging (the far arm's sleeve at the left, the near sleeve and its pale hand at the right)
    "....hhhmmmmmmmhhhh....",
    "...Mhhhmmmmmmmmmhh....",
    "..MMMhmmmmmmmmmmmmN...",
    "..MMMmmmmmmmmmmmmmmN..",
    "..MMMmmmmmmmmmmmmmmmN.",
    "..MMMmmmmmmmmmmmmmmmN.",
    "..MMMmmmNNmmmmmmmmmmN.",
    "..MMMmmmmmmmmmmmmmmmN.",
    "..MMMmmmmmmmmmmmmmmmN.",
    "..MMMmmmmmmmmmmmmmmmN.",
    "..MMMmmmmmmmmmmmmmmmN.",
    "..MMMMmmmmmmmmmmmmmmN.",
    "..MMMMqqmmmmmmmmmmmmN.",
    "..xMMqqqqqqqqqqqqqmmw.",
    "..xMMqqqqqqqqqqqqqqww.",
    "...M.qqqqqqqqqqqqq.w..",
    ".....qqqqqqqqqqqqq....",
]
LEGS = {   # 10 rows: shorts, two thin legs, black shoes
    'stand': [
        "......kkkkkkkkkk......",
        "......kkkkkkkkkk......",
        ".......pp...pp........",
        ".......pP...pP........",
        ".......pP...pP........",
        ".......pP...pP........",
        ".......pP...pP........",
        ".......pP...pP........",
        "......bbbb.bbbb.......",
        "......bbbb.bbbb.......",
    ],
}


def frame(rows):
    assert len(rows) == H, len(rows)
    for r in rows:
        assert len(r) == W, (len(r), r)
    return rows


def render(rows, scale=1):
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            c = PAL[ch]
            if c is not None:
                im.putpixel((x, y), c + (255,))
    return im.resize((W * scale, H * scale), Image.NEAREST) if scale > 1 else im


STAND = frame(HEAD + TORSO + LEGS['stand'])

if __name__ == '__main__':
    render(STAND, 12).save(sys.argv[1])

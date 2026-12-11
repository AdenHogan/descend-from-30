#!/usr/bin/env python3
"""Magnify and caption the stamina bar's raw pixels (written by tools/stamina_bar_sheet.gd) for the owner to look at.

  tools/stamina_bar_compose.py DIR sheet      -> DIR/stamina_bar_sheet.png   one captioned bar per row, nearest-neighbour x5 (what the game draws, bigger)
  tools/stamina_bar_compose.py DIR frames     -> DIR/frames/f0000.png ...    one captioned frame per tick of the scripted spell of play (an ffmpeg input)

The pixels are never touched but scaled up whole (no smoothing); the captions are drawn on the bigger picture, in a plain face. Pure Pillow; no game code is read.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

SCALE = 5
MARGIN = 6            # the tool's margin round a bar (tools/stamina_bar_sheet.gd MARGIN)
ROW_PITCH = 14        # ... and its row pitch
BAR_H = 5
W = 182               # BAR_W 170 + 2 * MARGIN
GROUND = (27, 25, 29)
INK = (226, 222, 214)
DIM = (150, 146, 140)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(size, bold=False):
    return ImageFont.truetype(FONT_BOLD if bold else FONT, size)


def row_box(i):
    """The 1x crop of row i: the bar plus the two pixels of glow round it, and a little air."""
    y = MARGIN + i * ROW_PITCH
    return (0, y - 4, W, y + BAR_H + 4)


def magnify(img):
    return img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)


def sheet(d):
    rows = [l.rstrip("\n") for l in open(os.path.join(d, "rows.txt"), encoding="utf-8") if l.strip()]
    a = Image.open(os.path.join(d, "sheet.png")).convert("RGB")
    c = Image.open(os.path.join(d, "sheet_calm.png")).convert("RGB")
    items = []                                           # (label, 1x crop)
    for i, label in enumerate(rows):
        items.append((label, a.crop(row_box(i))))
    calm_items = []
    for i, label in enumerate(rows):
        ca, cc = a.crop(row_box(i)), c.crop(row_box(i))
        if ImageChops.difference(ca, cc).getbbox() is not None:     # only the looks the "Reduce flashing" option changes
            calm_items.append(("Reduce flashing ON - " + label[0].lower() + label[1:], cc))
    head_h = 92
    label_h = 30
    gap = 12
    bar_h = items[0][1].height * SCALE
    block = label_h + bar_h + gap
    extra = (46 + block * len(calm_items)) if calm_items else 0
    total = head_h + block * len(items) + extra + 16
    out = Image.new("RGB", (W * SCALE, total), GROUND)
    dr = ImageDraw.Draw(out)
    dr.text((20, 16), "The stamina bar", font=font(30, True), fill=INK)
    dr.text((20, 58), "The real bar script, drawn at the game's own size and magnified x5 (nearest-neighbour).", font=font(15), fill=DIM)
    y = head_h
    for label, im in items:
        dr.text((20, y + 4), label, font=font(20), fill=INK)
        out.paste(magnify(im), (0, y + label_h))
        y += block
    if calm_items:
        dr.text((20, y + 8), "With the \"Reduce flashing\" option on", font=font(24, True), fill=INK)
        y += 46
        for label, im in calm_items:
            dr.text((20, y + 4), label, font=font(20), fill=INK)
            out.paste(magnify(im), (0, y + label_h))
            y += block
    out.save(os.path.join(d, "stamina_bar_sheet.png"))
    print("sheet: %d rows (+%d with reduce flashing) -> %s" % (len(items), len(calm_items), os.path.join(d, "stamina_bar_sheet.png")))


def frames(d):
    caps = [l.rstrip("\n") for l in open(os.path.join(d, "timeline.txt"), encoding="utf-8")]
    if caps and caps[-1] == "":
        caps.pop()
    out_dir = os.path.join(d, "frames")
    os.makedirs(out_dir, exist_ok=True)
    f = font(22)
    n = 0
    for i, cap in enumerate(caps):
        p = os.path.join(d, "t%04d.png" % i)
        if not os.path.exists(p):
            break
        im = Image.open(p).convert("RGB")
        big = magnify(im)
        canvas = Image.new("RGB", (big.width, big.height + 56), GROUND)
        canvas.paste(big, (0, 0))
        ImageDraw.Draw(canvas).text((20, big.height + 12), cap, font=f, fill=INK)
        canvas.save(os.path.join(out_dir, "f%04d.png" % i))
        n += 1
    print("frames: %d -> %s" % (n, out_dir))


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[2] not in ("sheet", "frames"):
        sys.exit(__doc__)
    {"sheet": sheet, "frames": frames}[sys.argv[2]](sys.argv[1])

"""The merchant, asked of Pixel Lab (round 87; owner: "Do the merchant in pixellab please. He's suffering there from the previous deformed features"). The cast's own front views are the style, so he is one of them:
the same pixels, the same height, the same square eyes. DRY unless --go. What was kept is docs/art_reference/merchant_pixellab.png, which tools/art/merchant_stall.py reads.

    python3 tools/pixellab/merchant_order.py <out dir> [--go]
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pixellab_client as c                                              # noqa: E402

REF = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'docs', 'art_reference')
LOOK = ("a shady back-alley street trader, full body, standing upright and facing the viewer straight on, symmetrical, arms hanging at his sides. Dark grey-green hoodie with the hood up, the top of his face in shadow, "
        "two small square black eyes, a faded red scarf wrapped over his nose and mouth. Long worn brown overcoat hanging open to the knees with bulging pockets, a few gold watches pinned inside one side of it. "
        "Dark jeans, brown boots, fingerless gloves, the straps of a big olive rucksack over his shoulders. Ordinary adult man, natural proportions")
STYLE = "simple chunky pixel art characters, plain square black eyes, no nose, flat clean shading in three or four tones, no dark outline, slim build, natural human proportions"


def fronts():
    """The front views of the cast at one pixel a pixel, each on 64 x 64."""
    out = []
    for name, k in (('alex_turn.png', 2), ('amina_turn.png', 2)):
        im = Image.open(os.path.join(REF, name)).convert('RGB')
        bg = im.getpixel((0, 0))
        small = im.crop((0, 0, im.width // 12 * 12, im.height // 12 * 12)).resize((im.width // 12, im.height // 12), Image.NEAREST)
        cols = [any(small.getpixel((x, y)) != bg for y in range(small.height)) for x in range(small.width)]
        runs, a = [], None
        for x, on in enumerate(cols + [False]):
            if on and a is None:
                a = x
            elif not on and a is not None:
                runs.append((a, x)); a = None
        a, b = runs[k]
        fig = small.crop((a, 0, b, small.height)).convert('RGBA')
        for y in range(fig.height):
            for x in range(fig.width):
                if fig.getpixel((x, y))[:3] == bg:
                    fig.putpixel((x, y), (0, 0, 0, 0))
        fig = fig.crop(fig.getbbox())
        cell = Image.new('RGBA', (64, 64))
        cell.paste(fig, ((64 - fig.width) // 2, 60 - fig.height))
        out.append(cell)
    return out


def main(argv):
    out = argv[1]
    os.makedirs(out, exist_ok=True)
    f = fronts()
    for i, im in enumerate(f):
        im.save(os.path.join(out, 'style_%d.png' % i))
    if '--go' not in argv:
        print('dry run:', LOOK)
        return
    img = [{"image": c.to_b64(i), "width": 64, "height": 64} for i in f]
    jobs = {'style': c.submit('/generate-with-style-v2', {"style_images": img, "description": LOOK, "style_description": STYLE, "no_background": True, "seed": 11}),
            'edit': c.submit('/edit-images-v2', {"method": "edit_with_text", "edit_images": img[:1], "image_size": {"width": 64, "height": 64}, "no_background": True, "seed": 5,
                                                 "description": "Keep his pose, height, proportions, and pixel style. Turn him into " + LOOK})}
    for name, j in jobs.items():
        r = c.wait(j[0])
        last = r.get('last_response', r) if isinstance(r, dict) else r
        ims = last.get('images') or [last['image']]
        for i, o in enumerate(ims):
            c.from_b64(o).save(os.path.join(out, '%s_%d.png' % (name, i)))
        print(name, len(ims))


if __name__ == '__main__':
    main(sys.argv)

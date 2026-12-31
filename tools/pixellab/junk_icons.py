"""The ten junk items' inventory icons (023-032) through Pixel Lab (owner 2026-12-31: "run those sneakers and the other junk items through pixellab... They are a bit squished").
Writes candidates to <out>/<id>_<seed>.png at the icon size (56 x 56, transparent). A DRY RUN unless --go. Spends one generation an image.

    python3 tools/pixellab/junk_icons.py <out> [--go] [--ids=030,032] [--seeds=1,2,3,4]"""
import os, sys
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(__file__))
import pixellab_client as c
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FROM = {"023": os.path.join(ROOT, "docs", "art_reference", "junk_icons", "023_shape.png")}

TAIL = ", worn and dirty, muted colours, one object centred, game inventory icon, no text, no logo"
WHAT = {
    "023": "a smashed green glass bottle base, only the short bottom third is left, a wide open crown of long jagged sharp glass spikes on top, no neck, green glass shards on the ground",
    "024": "an empty green glass beer bottle standing upright, long neck, plain torn cream paper label, a highlight down the glass",
    "025": "a thin old glossy gossip magazine, front cover facing the viewer, big smiling face photograph on the cover, red masthead bar, coloured blocks, bent corner, creased, staple spine",
    "026": "white folded paper chinese takeaway carton with wire handle and red pattern, lid open and empty, wooden chopsticks sticking out, next to a crushed foil tray, sauce stains",
    "027": "a completely dead dried out houseplant, bare brittle brown twigs and a few shrivelled brown crispy leaves drooping over a cracked orange terracotta pot, no green",
    "028": "a broken black television remote control, cracked casing, small grey and red rubber buttons, the battery cover missing, a wire sticking out",
    "029": "a messy pile of old paperwork, a thick stack of crumpled white and yellowed letters and envelopes at different angles held by a bulldog clip",
    "030": "a pair of old worn red canvas high-top sneakers standing side by side, white rubber toes and soles scuffed, loose white laces, full height, three quarter view",
    "031": "an empty open brown leather wallet, folded open, showing bare card slots and an empty note pocket, scuffed stitching",
    "032": "a wrecked broken umbrella turned inside out by the wind, black fabric torn into flapping rags, bare bent metal spokes, snapped shaft, curved wooden handle, lying diagonally",
}


def one(job):
    out, k, sd = job
    body = {"description": WHAT[k] + TAIL, "image_size": {"width": 56, "height": 56}, "no_background": True, "view": "side",
                  "outline": "single color black outline", "shading": "medium shading", "detail": "medium detail", "seed": sd}
    if k in FROM:                                   # its own shape asked for: words alone always gave a whole bottle
        body["init_image"] = c.to_b64(Image.open(FROM[k]).convert("RGBA")); body["init_image_strength"] = 120 + 60 * (sd % 4)
    r = c.request("POST", "/create-image-pixflux", body)
    c.from_b64(r["image"]).save(os.path.join(out, "%s_%d.png" % (k, sd)))
    return k, sd


def main(argv):
    out = argv[1]
    opt = dict(a[2:].split("=") for a in argv if a.startswith("--") and "=" in a)
    ids = opt.get("ids", ",".join(WHAT)).split(",")
    seeds = [int(x) for x in opt.get("seeds", "1,2,3,4").split(",")]
    jobs = [(out, k, s) for k in ids for s in seeds]
    if "--go" not in argv:
        print("dry run: %d generations" % len(jobs)); return
    os.makedirs(out, exist_ok=True)
    with ThreadPoolExecutor(4) as ex:
        print(list(ex.map(one, jobs)))


if __name__ == "__main__":
    main(sys.argv)

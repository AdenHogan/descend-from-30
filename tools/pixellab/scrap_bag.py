"""The Scrap Bag's inventory icon (item 037) through Pixel Lab (owner 2026-12-31: the hand-drawn one "looks like a coconut cocktail").
Writes candidates to <out>/scrap_<seed>.png at the icon size (56 x 56, transparent). A DRY RUN unless --go. Spends one generation a seed."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import pixellab_client as c

DESC = ("a small lumpy sack of salvage, torn grey canvas tied shut with wire, stuffed with twisted rusty metal scrap, "
        "a spring, a bent pipe and a cog poking out of the top, dirty and heavy, game inventory icon")

def main(argv):
    out = argv[1]
    go = "--go" in argv
    seeds = [int(a) for a in argv[2:] if a.isdigit()] or [1, 2, 3]
    os.makedirs(out, exist_ok=True)
    for sd in seeds:
        body = {"description": DESC, "image_size": {"width": 56, "height": 56}, "no_background": True, "view": "side",
                "outline": "single color black outline", "shading": "medium shading", "detail": "medium detail", "seed": sd}
        if not go:
            print("dry run:", body); continue
        resp = c.request("POST", "/create-image-pixflux", body)        # answers at once with the image (no background job)
        img = c.from_b64(resp["image"])
        img.save(os.path.join(out, "scrap_%d.png" % sd)); print("saved", sd)

if __name__ == "__main__":
    main(sys.argv)

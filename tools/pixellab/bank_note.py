"""The cash icon (item 033) through Pixel Lab: ONE twenty-pound note (owner 2026-12-31: "make it on pixellab please and don't worry about the stacked notes").
A made-up note, not a copy of the real one. `python3 bank_note.py <out> [seeds] [--guide <png>] --go`; a DRY RUN without --go. One generation a seed. The picks are 56 x 56 candidates; `item_icons.bank_notes` loads the chosen one."""
import sys, os, base64
sys.path.insert(0, os.path.dirname(__file__))
import pixellab_client as c

DESC = ("a single purple british twenty pound banknote lying flat, wide rectangle, large number 20 on the left, small pound sign, clear window strip with gold foil, "
        "oval portrait on the right, clean crisp edges, pale border, game inventory icon")

def main(argv):
    out, go, guide = argv[1], "--go" in argv, ""
    if "--guide" in argv:
        guide = argv[argv.index("--guide") + 1]
    os.makedirs(out, exist_ok=True)
    for sd in [int(a) for a in argv[2:] if a.isdigit()] or [1, 2, 3]:
        body = {"description": DESC, "image_size": {"width": 56, "height": 56}, "no_background": True, "view": "high top-down",
                "outline": "single color black outline", "shading": "medium shading", "detail": "medium detail", "seed": sd}
        if guide:
            body["init_image"] = {"type": "base64", "base64": base64.b64encode(open(guide, "rb").read()).decode()}
            body["init_image_strength"] = 350
        if not go:
            print("dry run:", sd, "guided" if guide else ""); continue
        c.from_b64(c.request("POST", "/create-image-pixflux", body)["image"]).save(os.path.join(out, "note_%s%d.png" % ("g" if guide else "", sd)))

if __name__ == "__main__":
    main(sys.argv)

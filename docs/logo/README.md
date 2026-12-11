# The logo — "Descend From 30"

Made in-house (owner round 48; the final look in round 48m) by `python3 tools/art/logo.py`:

| piece | file | what it does |
|---|---|---|
| the HAND | `tools/art/logo_photo.py` (+ `logo_src/hand_cut.png`) | the owner's own hand, cut out of their photograph, drawn as a print; the drips; the pure black outline round it all; where the drips end (`drip_tips`) |
| the LETTERING's wear | `tools/art/logo_text.py` | the grain, scratches, worn edges and the strikes of blood on the letters; carries the look to any size |
| the layout, outputs, gate | `tools/art/logo.py` | the two faces, the layout, every file below, `--check`, `--press` |

The files below are GENERATED — change the tools, never the files; `tools/art/logo.py --check` (in `tools/run_all_tests.sh`) fails on a stale or missing one.
**It is wired into the TITLE SCREEN** (`scenes/title_screen.tscn`) and the OPENING's title (`scripts/opening_exterior.gd`, round 48n); the run-1 cold-open title card (the black-screen fallback) and `project.godot`'s `icon`
still use the placeholders — see "Using it in the game" below.

![contact sheet](logo_sheet.png)

## What it is

**The bloodied handprint is the logo** (the owner: "if that doesn't work then the logo doesn't work"), and since round 48m **it is the owner's own hand**: they painted it in
blood paint and photographed it. It sits **directly behind the 30** — the hand's centre of mass on the middle of the numerals (`logo.py --check` holds it within a tenth of the 30's
size), the fingers rising above them, the heel and the drips hanging below. It is a **right hand with the thumb on the LEFT** (owner round 48e), so the thumb reaches toward DESCEND /
FROM and **tucks in UNDER DESCEND** by `TIP_REACH` 0.25 of the 30's height (owner round 48h: "okay with some of the handprint being behind descend a little"). Three drips hang from
the thumb side — two run down BEHIND THE M of FROM — and two from the heel; **no two end alike** (a tapering run, a bead on a neck, a falling droplet, a blunt lip, the original oval:
the owner noticed that identical ovals on every drip read as a stamp).
**A pure black outline traces the whole print** — the hand and its drips (owner 2026-12-03, "something has been bothering me about the title… a slightly thick pure black outline that just
traces around the hand… would help make the logo pop"): see "The outline" below. **On the title the two drips that hang in free air let a drop fall** (owner 2026-12-03, "maybe make the
blood drip from the hand too, just to see how it looks… one or two of those drip a little"): see "The drips" below.

**The type** (owner round 48m): **DESCEND FROM is Aldrich** (SIL OFL, Matthew Desmond: a squared, slightly technical capital with a strong M) and **the 30 is Barlow Condensed Bold**
(SIL OFL: its round 0 cannot be mistaken for the O of FROM, which Aldrich's squared 0 was). Barlow alone was "a bit like the Last of Us"; the other faces tried (Orbitron, Michroma, Archivo
Black, DM Serif Display, Alfa Slab, a stencil) were each either too wide ("the font spreads things out"), too western, or too far from the game's tone. **Aldrich is set COMPACT** so the
logo keeps Barlow's footprint: squeezed to 0.76 of its width (`WORDS_TARGET` 5.5 = DESCEND's width over cap height; `WORDS_XMIN` 0.64), the vertical stems put back by a sideways dilation
(`WORDS_STEM`, so the strokes do not go spindly — a plain squash does), slightly emboldened (`WORDS_EMBOLDEN`, Aldrich is light beside Barlow) and tracked close (`WORDS_TRACK`).
All of that is measured from the face in `logo.words_params()`, not hand-set. The logo is 1.65 : 1.

**The wear and the blood** (owner: "grimy with a bit of blood is nice"; "the little strikes of blood on the 30"): the lettering is worn like a printed title — FINE grain eaten out in
patches, a few vertical rub-scratches, ragged eroded edges, a faint dirty wash — the SAME on every letter. Over it, strikes of thrown blood (ragged swipes with a head and a broken tail,
spatter, a short run), drawn with a wet uneven edge, a darker pooled rim and three flat tones, **clipped to the letters** (where the letter was worn away the blood is gone too). The 30's
strikes are bigger than the words' (sized to their strokes). A first, chunkier wear "went too far".

**The print is a print, not a photograph** (the owner: "it looks goofy… like a real jpeg under the text"). What is REAL: the silhouette, the pressure (where the blood is thick and thin comes
from the photo's own large-scale shading), the palm's lines and the finger joints (the photo's high-pass detail, in blood tones — black ink lines were "a bit too much"). What is stylised:
no glare or gloss (one lighting glare on the palm was inpainted from the blood round it — it was an accident of the light, not a feature), six posterised blood tones in the game's own
ramp (`logo_print.THIN` .. `THICK`), a pooled darker rim on every edge, cel-shaded drips. Over-smoothing the fingers made them "deep fried… a photocopy of a photocopy", so they keep the
photo's fine detail. `logo_photo.stylise` documents every number.

**The source:** `tools/art/logo_src/hand_cut.png` (1748 x 2000 RGBA) is the photo cut out, made once by steered image work from the owner's 4000 x 3000 photograph turned upright: an AI
segmenter (rembg / isnet) for the outline, a colour rule that keeps only the blood and drops the pale skin fringe, the wrist (cut where the blood ends), the table showing through the finger
gaps and a few lumps of background, and a gentle smoothing of the outline. Nothing is invented — the pixels are the photo's. It is the only input; the photo itself is not in the repository.

## Variants and files (`assets/logo/`, all on transparent backgrounds)

| file | what | for |
|---|---|---|
| `logo_full_dark.png` (2400 px wide) / `_600.png` | the print behind the 30, cream worn letters with their strikes of blood | dark backgrounds — the title screen, a store banner |
| `logo_full_light.png` / `_600.png` | the same with ink words; the 30 stays cream inside an ink keyline so it reads over the blood *and* over the paper; the print is knocked out in a thin halo round the words | light backgrounds — press kit, documents |
| `logo_wordmark_dark|light` (`.svg` pure vector, `.png` 1600 px, `_600.png`) | DESCEND / FROM and the 30 in flat blood, no print, no wear | tight spaces, credits |
| `logo_layer_hand_dark.png` / `logo_layer_text_dark.png` (2400 px wide) | the dark logo as its TWO layers on one canvas — the print, and the worn lettering with its strikes of blood; stacked (hand under text) they are `logo_full_dark.png` exactly | the opening's title: the lettering fades in first, then the hand behind it |
| `mark_handprint.png` (1000 px) | the print alone, drips and black outline included | a sticker, a loading mark, a watermark |
| `logo_drips.json` | DATA, not art: where the heel's two free-hanging drips end in `logo_full_dark.png`'s own pixels (x, y, the foot's half-width), the outline's width and the drips' tones | the title's falling drops (`scripts/title_drips.gd`) |
| `icon.png` (512), `icon_1024.png`, `icon.ico` (16–256) | the print on a dark rounded tile with the 30 over its palm | app icon, favicon, store tile — reads at 64, the 30 still reads at 32 |

**Advertising renders:** `python3 tools/art/logo.py --press` writes the logo 6000 px wide (transparent + on the dark ground) to `docs/press/` (not in the gate: they are large). They are NOT a new
draw: the look is computed once at 2400 px — the picture the owner approved — and carried up (the letters' edges are re-cut from the vector outlines, the wear / blood maps are resampled and
re-sharpened, the hand is enlarged ~1.5x, its edge re-sharpened), so a press render is the same logo, only sharper. The hand cut-out is the ceiling: ~20 in wide at 300 dpi is its limit; a
bigger print needs a higher-resolution cut-out of the photograph.

**Social platforms crop to their own frames** (the owner's LinkedIn composer showed a square crop that cut off the D and the 0): the logo is 1.65 : 1, so for a feed or a profile post put it on a
square (1:1) or 1.91 : 1 canvas with a dark margin rather than posting the file as it is.

## The outline: an ink splat (owner 2026-12-03 / 2026-12-04, round 50p)

"I'd like a black outline around the hand. I think that would help make the logo pop a little more, like a slightly thick pure black outline that just traces around the hand." (2026-12-03.) A plain ring came first (20 print px, then 32 on
2026-12-04: "maybe a little thicker on that black line, so it's a bit more stylised and distinct as an outline that's part of the design"). Then they asked for three trials — "a bit more black, one that's more splotchy, and one that's more
just sort of big as if there sort of spray paint splotchy or whatever underneath it" — and, shown a heavier ring, a ragged-edged splotch and a grainy spray, redirected with a reference (the Left 4 Dead logo's blot behind its 4): "a bit more uneven and
stylised like the left 4 dead outline around 4. To be clear I am not asking you to just copy that logo, but use it as an inspiring reference". Their last word on it: "I just don't want the hand to look too bland without a sort of black outline and I just
don't want that outline to be a boring outline. Boring is fine, but I'd like something with a little more care … Oh that's really good." Nothing of the reference is copied: the idea is one solid blot under the subject.

**What is drawn** (`tools/art/logo_splat.py`, called from `logo_photo.print_image()`): ONE solid shape of **pure black `(0, 0, 0)` at full opacity** under the red print — the hand AND its drips — whose weight swings from a keyline to fat swells (the base is 16 .. 72 print px
thick, about 40 on average, pushed towards the lower right and away from the lettering), with smooth liquid edges (the big shapes are blurred and thresholded again, so lobes join with filleted necks), lobes, spills pulled out to a rounded drop, spikes and flicked drops (the
level's counts; the number actually placed depends on what fits). It is a pure function of the red print, `SEED` and `LEVEL`, so every run draws the same logo. The print is shown at 0.605 px per print px in the 2400 px logo and 0.185 again on the title: the keyline is never
thinner than 12 print px (enforced 13: **7 px in the logo, about 1.3 px on the title**), the base averages 24 px in the logo, and the black is 0.31 of the red print's area (504 000 print px against 1 639 000). The ink keeps 20 px or more clear of the canvas edges (right 20, bottom 37,
top 45 px; the gate asks 8).
**Three levels, one word** (`LEVEL` in `logo_splat.py`; the owner saw all three on the title and over the opening's sky): `'uneven'` (1: still an outline, thick and thin), **`'splat'` (2: lobes, spills, spikes and drops — the one in the game; the owner said "that's really good" of the set
without picking a number, so this is the middle one, the closest to the reference while staying a line of the design)**, `'big'` (3: a big blot under the whole hand, the finger gaps filled). To switch: change `LEVEL`, then `python3 tools/art/logo.py` and `godot --headless --import`. All three pass `check_outline`
(measured on their arrays; only `'splat'` has been through the real pipeline, the gate and the engine since adoption).
**What it will not do.** The thumb side (the left 22 % of the hand) gets the plain base only — the lettering sits there. The heel's two free drips keep the plain 32 px ring round them and the air below them clear, because the title lets a drop swell and fall straight down from each tip
(`scripts/title_drips.gd`; `logo_drips.json` did not change). **Where it shows:** the title's wall behind the hand is near-black (about RGB 5, 7, 11), so the black is quiet there by design — it reads where the lamp lights the wall under the hand; over the opening's sky, on the light logo, the icon
and the press renders it is fully visible.
**The layout does not see it.** `info['core']` is the red print's own alpha and every measurement (the words' clearances, the 30 over the palm, the canvas) reads that, so the lettering is exactly where it was (`logo_layer_text_dark.png`, the wordmarks and `logo_drips.json` are byte-identical to the
plain-ring version), the canvas is the same 2400 x 1452, and the underlay lies in the clear-space margin. The underlay is in every file that carries the print (the full logos, the hand layer, `mark_handprint.png` — now 1000 x 1231, it was 1272 with the plain ring and 1283 with none — and the icons); the wordmarks have no print.
`logo_photo.print_image()` returns `info['tips']` too — where the heel's two free drips end — which `logo.py` writes to `logo_drips.json` (`drips_json`: the
data the title's falling drops read; the picture itself is the source, so the data cannot disagree with what is drawn).
On near-black grounds it is quiet (black on near-black: the title's shade column and dark hall); it shows against anything lighter — a lamp's pool on a wall, paper, a store page — which is what it is for.

## The drips (owner 2026-12-03)

"Maybe make the blood drip from the hand too, just to see how it looks, the droplets you made I mean, if we can have one or two of those drip a little."
The title (only the title: the opening's card shows the still layers) animates the **two drips that hang in free air under the heel** — the `bead` (0.50 across the print) and the `oval` (0.625); the
thumb's three run down behind the lettering, where a falling drop would cross the words. Each lets a **drop swell at its foot** (2.0 s, from a speck), **let go and fall about 190 logo px** (35 px on the
title; 0.62 s, accelerating, stretching as it speeds) **fading out** as it goes, then waits 3 .. 7.5 s and does it again. The two begin on different beats (the first swell at 0.5 .. 1.5 s and at 4 .. 5 s)
and each draws its waits from its own seeded rng, so they never drip together and the title drips the same way every time it comes up.
- **Data:** `assets/logo/logo_drips.json`, written by `logo.py` (`drips_json`) from the picture itself via `logo_photo.drip_tips` (a window round each drip's start, its lowest inked pixel, its foot's
  half-width), so it cannot disagree with what is drawn: `image` (the picture's size; the script refuses data for another size), `ring` (the outline's width in the picture), `tones` (`body` =
  `LOOK['drip_colour']`, `edge` = `DRIP_EDGE`, `band` = `DRIP_BAND`, `ink` = `OUTLINE_RGB`: a drop is the SAME blood as the drip it hangs from) and `drips` [{style, x, y, r}] in `logo_full_dark.png`'s pixels.
- **The drop:** `scripts/title_drips.gd`, a child (`Menu/Logo/Drips`) made by `title_screen.gd`'s `_ready`, so it hides with the menu and scales with the picture. A teardrop 0.8 of the foot's width
  (`DROP_R`) drawn at runtime into a mip-mapped texture (4 x 4 sub-samples; about 30 ms for both, once, when the title is built): body, pooled darker edge, lit band, inside a black outline 0.7 of the
  hand's (`RING_SHARE`). The dials are consts at the top of the script (`WAIT_MIN/MAX`, `FIRST_MIN/SPREAD`, `GROW`, `FALL`, `FALL_PX`, `DROP_R`, `RING_SHARE`).
- **Off switch:** `TitleDrips.ENABLED = false` (one const at the top of `scripts/title_drips.gd`): no node is made and the title is what it was before the drips.
- **Tests:** `title_test` (the node exists exactly when `ENABLED`; each tip is on the print's blood; each drop's whole path is clear air — never across the lettering, another drip or the menu; the two beats
  differ; a drop begins a speck and has faded when its fall ends, never rises above its foot or falls past `FALL_PX`; it is drawn as blood inside pure black; hidden with the menu it neither runs nor
  draws) and `logo.py --check` ("The gate" below: the data cannot go stale).
- **Seen in engine captures only** (headless cannot see a drawn drop; round 50m's captures of the live title, 30 fps, show the swell, the let-go and the fade over the hall): the look is the owner's to judge.

## Colours

Cream `#eee6d6` · night ink `#18101c` · the hand runs from `#b42622` (thin) to `#5c0a10` (thick), strikes of blood `#8e1a1c` / `#621016`; the wordmark's flat 30 is the print's own mid tone
(`#841718`, `#761416` on paper); the outline is pure `#000000` (`logo_photo.OUTLINE_RGB`); the drips are body `#801118` (`LOOK['drip_colour']`), pooled edge `#42070d` (`DRIP_EDGE`), lit band `#b02420`
(`DRIP_BAND`). All are in `tools/art/logo.py` / `logo_photo.py` / `logo_print.py` / `logo_text.py`.

## Rules for using it

- Keep the **print directly behind the 30** (the hand's middle on the numerals' middle); do not recolour it brighter, flatten it, or clean up the drips.
- **Clear space**: 10 % of the 30's height on every side (the files already carry it).
- Do not stretch it or re-set the words in another font. The two faces' licences (`assets/fonts/logo/OFL.txt` Barlow, `OFL-Aldrich.txt`) travel with the fonts.
- The **black underlay stays**: do not recolour it, thin it to a plain line or leave it off (a hand without it is the look the owner moved on from, and a plain ring was "boring" to them); on near-black grounds it is quiet by design. The look is `logo_splat.py` (`LEVEL`, `SEED`, the level tables); the gate's bounds (`FLOOR`, `logo.py`'s `BLACK_SHARE` and `CANVAS_CLEAR`) are what a different look must still satisfy — change them together, then run `logo.py`. Changing `PAD` or `SEED` draws a different splat.
- The title's **drips are a try-out** ("just to see how it looks"): `TitleDrips.ENABLED = false` takes them off. If the print or the layout changes, run `logo.py` so `logo_drips.json` follows the picture
  (the gate fails on stale data) and a drop's path stays in clear air (`title_test` measures it).
- The studio credit lockup ("Mammoth Games") is not drawn yet.
- The **context rule** (CLAUDE.md "Context") holds: no cause, authority or preparation is named or drawn; the print is a *reaction*, the same bloody handprint the opening's cold open already shows.

## Using it in the game

**Wired (round 48e, owner: "add it without background to our title"; re-laid in round 48g; the final look in round 48m):** `scenes/title_screen.tscn` has `Menu/Logo`, a Sprite2D of
`assets/logo/logo_full_dark.png` (transparent, 2400 x 1452) at scale 0.185 (444 x 269 on the 1152 x 648 screen), centred on (262.6, 188) — the LEFT column, with Play / Settings / Exit
left-aligned under it, DESCEND's first letter on the same line as the buttons' text (x 51; `title_test` measures it from the texture's pixels) — drawn LINEAR + MIPMAPPED (`texture_filter = 4`; the
PNG's import has `mipmaps/generate=true` — the project default is nearest, which would shred a 2400 px image shrunk 5x), above a soft dark shade column (`Menu/Root/LeftShade`) so it reads over the
live hallway behind it (docs/OPENING.md "The title"). `title_test` locks it. **The menu is the logo's lettering** (round 48n set it in plain Aldrich to match DESCEND FROM; round 54b, the owner: "too clean and modern and don't match with the font style of the games logo", made the words
the logo's own compact, worn cream letters — `tools/art/title_menu.py` → `assets/title/menu_*.png`, painted by `scripts/title_word.gd`; docs/OPENING.md "The menu"): Play / Settings / Exit, 28 px capitals, the first letter on the same line as DESCEND's (x 51).
Those pictures live in `assets/title/`, NOT in `assets/logo/` (`logo.py --check` refuses any extra file there); `title_menu.py --check` guards that folder the same way.

**The handprint's drips (round 50m):** `Menu/Logo/Drips` is made by `title_screen.gd` from `TitleDrips` (`scripts/title_drips.gd`) when `TitleDrips.ENABLED`; see "The drips". It is a child of the Logo sprite, so
it hides with the menu (the profile screen over the hall) and its drops are in the logo's own pixels; a falling drop stays about 35 px under the heel, in clear air, nowhere near the buttons.

**The opening's title (round 48n, owner: "no background just the text and hand, fade in text first, then fade in the hand behind it"):** `scripts/opening_exterior.gd`'s `Title` is the two layers above (hand behind, a soft shadow made from the lettering's own shape, then the lettering) at 600 px wide over the sky at the top of the climb — see docs/OPENING.md "The opening's title".

Still on the placeholders, and not touched without a word from the owner: `scripts/hallway.gd` / `scripts/intro_overlay.gd` (the run-1 title card, and the black-screen fallback title if the exterior art is ever missing) and `project.godot` (`config/icon="res://icon.svg"` is Godot's default). The suites to re-run after wiring another
place: `title_test`, `opening_test`, `run_bookends_test`, `tutorial_test`.

## The gate (`logo.py --check`)

Every file present and matching what the tools draw (PNGs within a rounding tolerance: mean diff <= 0.6, <= 0.2 % of pixels off by > 24), none extra, the full logos / wordmarks / mark really
transparent, a square icon, both typefaces and their licences present, the hand cut-out present; the composition (the print directly behind the 30, rising above it and hanging below it, >= 55 %
of the numerals over it, DESCEND >= 0.12 and FROM <= 0.30 of the 30's height from the 30, the thumb tucked 0.02 .. 0.30 under DESCEND, the whole logo no wider than 1.75 : 1); the hand in proportion
(width / height 0.60 .. 0.95) and not widening toward its foot; the blood tones not a cartoon red (saturation x value <= 0.60); **the black underlay** (`check_outline`: at least 150 000 pixels of it past the red print's edge, every one exactly (0, 0, 0); black ALL the way round the red print, at least `logo_splat.FLOOR` (12) print px wide; its area 0.12 .. 0.80 of the red print's;
the hand layer's ink at least 8 px from the canvas's top, right and bottom edges); **the drips' data** (`logo_drips.json` describes the logo's own size, lists at least two drips, has the four tones — the ink pure black, the body
the tone the picture's drip is really drawn in, within 12 — and each tip lies on the print's blood with the black ring under it and clear air below that). A run takes about a minute (the hand is drawn
once, then the lettering's look). Needs `pip install fonttools shapely scipy scikit-image pillow numpy` in a fresh container.

## History (what each rejected look taught)

A pixel-art print with a brick-tower 30 — "AI crap"; a flat vector print beside the words — "incorrect"; a flat red print behind the 30 — "some ww2 / cold war spy thriller"; a procedural
print (round 48, rebuilt twice: foam, plastic wrap, then a fine print) — "still very far from good"; an AI edit of the owner's photo — "goofy… needs to be stylised"; a fully stylised cel hand
with black crease lines — "too much… shrivelled like they've been in water too long"; an over-smoothed hand — "deep fried… a photocopy of a photocopy"; a heavily grimed lettering — "went too far";
Barlow Condensed alone — "a bit like the Last of Us"; Orbitron / Michroma / Archivo Black / DM Serif at their natural width — "spreads things out a bit too much"; Aldrich's own 0 — "looks too much like
the O in FROM". The look that stands: the owner's own hand, drawn as a print with its real detail; Aldrich words set compact + Barlow's 30; fine worn lettering with a few strikes of blood.
Round 50m, the owner on the title: "something has been bothering me… I'd like a black outline around the hand… to make the logo pop a little more" — a slightly thick pure black outline now traces the
hand and its drips, and the layout does not move. Round 50o (2026-12-04), the owner on the title: "maybe a little thicker on that black line, so it's a bit more stylised and distinct as an outline that's part of the design" — 20 -> 32 print px (about 12 -> 19 px in the logo, 2.2 -> 3.6 px on the title). Round 50p (2026-12-04), the owner asked for three trials (more black / splotchy / big and spray-like) and a plain thicker ring, a ragged edge and grainy spray were each not it: a ragged edge read as dirt and a grain as a smudge, and a ring however thick was still "boring". What worked, after the owner's Left 4 Dead reference, was ONE solid smooth-edged blot whose weight swings from a keyline to fat lobes with a few spills and drops — "a little more care" without a noisy edge; the keyline floor, the clear thumb side and the clear air under the free drips are what keep it a line of the design.

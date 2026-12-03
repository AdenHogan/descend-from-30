# Joe — the first hand-drawn sprite (owner 2026-12-03)

The first asset in the owner's reference style (the "squat, soft, simple" look of the Reddit reference, *not* the procedural rig). It was built by editing the reference's own pixel grid, then the owner
edited it himself, then it was cleaned pixel by pixel (see `tools/art/joe_clean.py`: every change from his edit is listed there with its reason).

**Source of truth:** `tools/art/joe_owner_edit.json` (his edit, an exact 18 x 46 grid + 20-colour palette) + `tools/art/joe_clean.py` (the audited cleanup, crotch, hem and hand fixes -> `refined()`).
`tools/art/joe_sheet.py` turns that grid into the files below. Never hand-edit the PNGs: change the grid and regenerate.

## Files (`assets/players/joe_v2/` — NOT the strips the game loads, which are still `assets/players/joe/`)

| file | what | for |
|---|---|---|
| `native_left.png` | 18 x 46, **facing left**, exactly as drawn | an outside pixel-animation service |
| `native_right.png` | 18 x 46, mirrored to **face right** (the game's own facing; the engine flips for left) | the same |
| `cell.png` | 108 x 108 game cell: x2, nearest-neighbour, hips on column 54, lowest boot pixel on row 107 | the game |
| `idle_native.png` | 8-frame idle strip at native size (8 x 18 x 46), facing right | an outside service / Aseprite |
| `idle.png` | 8-frame idle strip in game cells (864 x 108) | the game |
| `idle_preview.png` | the idle strip on grey | a look only |
| `palette.hex` | the 20 colours, one hex per line (grid-letter order a-t) | any pixel tool |
| `idle.json` | frame order + suggested timing | the engine / a tool |

## The spec an animator must keep

- **Native size 18 x 46**, one pixel = one pixel (no anti-aliasing, no sub-pixel moves, no blur): everything is whole pixels.
- **20 colours** only (`palette.hex`); shading is *flat tone steps in big clusters* (a lit side to the right, a shade to the left, one deep tone underneath), never gradients or noise.
- **Anchors:** hips on the centre column (native pelvis centre 9.5 -> cell column 54 after x2), the lowest boot pixel on the last row. Feet must not move in an idle.
- **No outline.** Edges are made by the tones themselves (the dark far sleeve, the dark hem underside, the belt).
- **The face** is two black 2 x 2 eye blocks and a pale stripe; no brows, no nose, no mouth (a blink is the top row of each eye block becoming skin).
- The drawing is of Joe *facing left*; the game wants *facing right* (`native_right.png`).

## The idle (a first try, by me)

8 frames, suggested 330 ms each (130 ms for the blink) = ~2.4 s a cycle: `up, up, up, up_blink, down, down, down, down`. *Down* = the head, torso and hem sink ONE native pixel (2 px in the cell) over the fixed pelvis
and legs, the belt and the hem's flare overlapping the top of the jeans; *blink* = the eyes' top row closes to skin, leaving a thin line. Subtle on purpose ("a slight move up and down with blinking").

## What is NOT done / decisions for the owner

1. **Size.** At x2 the new Joe is **92 px tall in the cell; the current in-game Joe is 67 px** (measured), so the new sprite is 37 % taller than the player is now. The collision shape, the camera and the
   enemy / door proportions were all tuned to 67. x1 (46 px) is too small; x1.5 (69 px) matches the old height but gives uneven pixel blocks. x2 is the clean choice and probably wants the player's collision
   and sprite offsets rechecked; it is also closer to the enemies' size (about 100 px).
2. **Not wired into the game.** `assets/players/joe/idle.png` (what the game loads) is untouched, so nothing in-game changed. Wiring only the idle in would put a 92 px hand-drawn Joe's idle next to the
   old 67 px procedural Joe's walk: every animation (walk, run, crouch, swings, hurt, death...) needs drawing in this style first.
3. **Only Joe**, only standing and idle. The other three characters would be variants of this build (their own hair, skin and clothes).
4. The far hand, the leg flare at the left boot and the left boot being wider than the right come straight from the reference and were left as drawn.

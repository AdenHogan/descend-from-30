# Joe — the first hand-drawn sprite (owner 2026-12-03)

The first asset in the owner's reference style (the "squat, soft, simple" look of the Reddit reference, *not* the procedural rig). It was built by editing the reference's own pixel grid, then the owner
edited it himself, then it was cleaned pixel by pixel (see `tools/art/joe_clean.py`: every change from his edit is listed there with its reason).

**Source of truth:** `tools/art/joe_owner_edit.json` (his edit, an exact 18 x 46 grid + 20-colour palette) + `tools/art/joe_clean.py` (the audited cleanup, crotch, hem, hand and sleeve-edge fixes -> `refined()`).
`tools/art/joe_sheet.py` turns that grid into the files below. Never hand-edit the PNGs: change the grid and regenerate.

## Files (`assets/players/joe_v2/` — NOT the strips the game loads, which are still `assets/players/joe/`)

| file | what | for |
|---|---|---|
| `native_left.png` | 18 x 46, **facing left**, exactly as drawn | an outside pixel-animation service |
| `native_right.png` | 18 x 46, mirrored to **face right** (the game's own facing; the engine flips for left) | the same |
| `cell.png` | 108 x 108 game cell: **x1.5**, nearest-neighbour, hips on column 54, lowest boot pixel on row 107 (69 px tall) | the game |
| `idle_native.png` | 8-frame idle strip at native size (8 x 18 x 46), facing right | an outside service / Aseprite |
| `idle.png` | 8-frame idle strip in game cells (864 x 108) | the game |
| `idle_preview.png` | the idle strip on grey | a look only |
| `palette.hex` | the 20 colours, one hex per line (grid-letter order a-t) | any pixel tool |
| `idle.json` | frame order + suggested timing | the engine / a tool |

## Colours (owner 2026-12-03: "adjust the colours")

The sheet is now in **Joe's real colours from his AI temp portrait** (`assets/Health_Bar/blond_man - 1 - Healthy.png`: an olive-brown jacket over a warm brown knit); the mustard coat and grey undershirt were the reference's colours, kept
for the test and still available (`python3 tools/art/joe_sheet.py reference`). ONLY the coat and the undershirt changed: every pixel and every shading step is the same.

| tone | was (reference) | now (portrait) |
|---|---|---|
| coat | `bd955d` mustard | `76683a` olive |
| coat folds / lapels / seams | `9c6d49` | `584c2a` |
| deep: far sleeve, hem underside | `6b522e` | `3c321c` |
| hem band | `7d4a36` | `5c4028` warm brown |
| undershirt | `9ca2aa` grey | `885838` knit brown |
| undershirt shade / rib light | `6a707c` / `c4cad0` | `643e28` / `ac7c56` |

In the corridor the olive coat stands out against the dark wood panelling and the tan and red doors (the mustard one nearly matched the tan doors).

## The spec an animator must keep

- **Native size 18 x 46**, one pixel = one pixel (no anti-aliasing, no sub-pixel moves, no blur): everything is whole pixels.
- **20 colours** only (`palette.hex`); shading is *flat tone steps in big clusters* (a lit side to the right, a shade to the left, one deep tone underneath), never gradients or noise.
- **Anchors:** hips on the centre column (native pelvis centre 9.5 -> cell column 54 after x1.5), the lowest boot pixel on the last row. Feet must not move in an idle.
- **No outline.** Edges are made by the tones themselves (the dark far sleeve, the dark hem underside, the belt).
- **The face** is two black 2 x 2 eye blocks and a pale stripe; no brows, no nose, no mouth (a blink is the top row of each eye block becoming skin).
- The drawing is of Joe *facing left*; the game wants *facing right* (`native_right.png`).

## The idle (a first try, by me)

8 frames, suggested 330 ms each (130 ms for the blink) = ~2.4 s a cycle: `up, up, up, up_blink, down, down, down, down`. *Down* = the head, torso and hem sink ONE native pixel (2 px in the cell) over the fixed pelvis
and legs, the belt and the hem's flare overlapping the top of the jeans; *blink* = the eyes' top row closes to skin, leaving a thin line. Subtle on purpose ("a slight move up and down with blinking").

## In the game (owner 2026-12-03: "let's test it")

`PlayerRig.hand_drawn_joe` (`scripts/player_rig.gd`, **true by default**) builds Joe's SpriteFrames from this sheet when the game loads him: the 8-frame idle plays, and every OTHER animation keeps the procedural Joe's name, loop flag, speed,
frame count and per-frame durations but shows the standing frame (no walk / run / crouch / swing / hurt / death art is drawn yet), so no script timer or `animation_finished` wait changes. Joe is the opening character of a
new game with the tutorial on. Set the flag to `false` to get the procedural Joe back. Tested by `tests/hand_drawn_joe_test.gd` (names, counts, loops, speeds, durations, the same feet line, the other three untouched); `player_rig_test`
turns the flag off (it is about the procedural rig). Capture steps: `handjoe:off|on`, `newjoe`.

**Seen in the real game** (xvfb captures, the hallway): the scale matches the old Joe, the feet are on the carpet line, the olive coat reads against the wood and the doors, the idle bobs and blinks, and he flips to face left when walking left (real key input).
**He slid when he walked** (this was the first overlay, idle only) and his swings / hurt / death do not animate: that is the standing frame by design until those frames exist. Since round 53g he walks and runs in Pixel Lab strips (see "In the game (round 50l)" below).

## What is NOT done / decisions for the owner

1. **Size (decided by the owner, 2026-12-03: "we can't have it bigger, it's already kind of big in game").** The sheet is written at **x1.5**: the sprite is **69 px tall in the cell; the current in-game Joe is 67 px**
   (measured), so the height is unchanged to within 2 px. (x2 would have been 92 px, 37 % taller; x1 is 46 px, too small.) The trade: x1.5 is a non-integer scale, so the pixel blocks alternate 1 and 2 px wide
   (a few fine details such as the leg highlights are a hair uneven) — the same way the rest of the game's art is drawn (the old rig draws a design pixel at 1.5 px). It is also **wider**: 27 px against the old 21,
   because the coat and both arms are visible; the collision shape is separate from the sprite, but it is worth a look in the game.
2. **Wired in as a test, not finished.** See above: only the idle is hand-drawn; every other animation shows the standing frame. Every animation (walk, run, crouch, swings, hurt, death...) needs drawing in this style.
3. **Only Joe**, only standing and idle. The other three characters would be variants of this build (their own hair, skin and clothes).
4. The far hand, the leg flare at the left boot and the left boot being wider than the right come straight from the reference and were left as drawn.

## In the game (round 50l)
Every character is on the original template sprite. Joe's hand-drawn SHEETS play as an overlay (`scripts/hand_drawn_overlay.gd`) for the animations drawn so far — the **idle** (hand-drawn), and since round 53g the **walk and the run** (Pixel Lab, on a stored character, with Joe's agreed head pinned onto every frame: `docs/PIXELLAB.md` "Joe's walk and run on the stored character"; `PlayerRig.joe_walk` / `joe_run`); crouch, the held-weapon / gun / torch poses, swings, hurt and death still show the template. Add each new animation as a strip in `assets/players/joe_v2/` and a line in `HandDrawnOverlay.joe_frames()`.

## The parts rig (round 50l)
`tools/art/joe_rig.py` cuts the agreed Joe into 17 numbered PARTS (1 hair, 2 face, 3 eyes, 4 neck, 5 collar, 6 torso/knit, 7 arm-L, 8 hand-L, 9 arm-R, 10 hand-R, 11 lower coat, 12 belt, 13 seat, 14 leg-L, 15 leg-R, 16 foot-L, 17 foot-R; L/R = the PICTURE's left/right).
`docs/art_reference/joe_rig_parts.png` is the labelled sheet. A frame = moves of whole parts: `python3 tools/art/joe_rig.py frame out.png "7:2,0 8:2,0" [hidden parts]` (part:dx,dy; +x right, +y down). Parts move whole and land on top in the draw order (`DEFAULT_ORDER`); nothing is clipped. Composing with no moves is asserted to equal the original.
- **The base is the agreed Joe, untouched** (`orig_rows()`; the sheet asserts the parts add back up to it). What the rig does to it is two short, explicit lists:
  - `NEUTRAL = {10: (-1, 3)}` — the neutral POSE: hand-R (10) sits 3 rows lower and 1 left of where the agreed Joe has it (it was too high for the arm's length), so it hangs at hand-L's level. Every frame starts from this.
  - `EXTRAS = [(part, row, col, letter)]` — pixels a part GAINS, in base coordinates (they move with the part, and may sit on a cell another part uses in the base). Today: (9, 24, 16) so the sleeve's right edge runs down to meet the lowered hand
    (without it a one-pixel notch cut the sleeve off above the hand, owner 2026-12-03); (9, 27, 15) and (9, 28, 15), which sit under the hand and only show if it is moved away or hidden. With the hand hidden, the sleeve therefore ends one pixel
    lower on its right than the agreed Joe does — say so if a frame wants it back.
- `check_joints()` (run by the sheet) fails if an arm stops short of its hand — the cell above each hand's top row must be its own arm's. It is checked on the neutral pose only (a frame may move a hand away on purpose).

## The coat beside the left arm (round 50m)
Owner 2026-12-03: "improve the colouring on that left arm for the original joe image, just so the dark shadow between the jacket and the arm aren't so apparent". Joe's own left arm is the PICTURE's right one (rig part 9, "blue 9" on the parts sheet).
Down the coat's edge beside its sleeve ran a one-pixel column of the sleeve's near-black, unbroken from the shoulder to the hem (picture column 14, rows 18-29 - the pixels the rig calls part 11, lower coat), so the lit olive jacket met a hard dark line.
`joe_clean.COAT_BESIDE_SLEEVE` (12 cells, asserted to be that near-black before it recolours it) gives them the coat's OWN colours: the fold shade `b` on rows 18-25 (the jacket now steps lit olive -> shade -> sleeve) and the hem band's brown `j` on rows 26-29.
**The sleeve itself (part 9) is not touched** - the dark mass beside the jacket is two columns wide where it was three. If it still reads too dark, the next step is the sleeve's own colour (say so).
Regenerated from the grid: `assets/players/joe_v2/` (the idle strip, the stills: 12 base cells; 42 px of the 108 px cell, 336 of the strip), `docs/art_reference/joe_native.png` / `joe_x16.png` / `joe_rig_parts.png`, and the snapshots of the two hand-made walk
frames in `tools/art/joe_walk_frames.json` (the same 12 cells in `orig`, `f1` and `f2`, so a frame built from them keeps the colouring; `orig` is asserted to equal the agreed Joe). The palette and `idle.json` are unchanged. In the game the idle overlay shows it; the walk and run (round 53g) are Pixel Lab's, with this agreed head pinned on.

## Joe's clips (round 53h, 2026-12-07; BUILT, the game's default for those states; seen in captures, not yet by the owner walking)
The owner's list: "moving up (N or NE/NW) ... searching nodes, hurt, dying (hunched over, holding their body, as they can still move), death, dead on floor, crouching down, crouch searching nodes, crouching to open the pack; hiding is low priority".
Twenty-one strips in `assets/players/joe_v2/clip_*.png` (round 53o added `stairs_up` and `stairs_down`, round 53q `vault_up` and `vault_over`, round 53r `vault_land`, round 53s `vault_fall`) (108 x 108 cells at x1.75, hips on column 54, facing RIGHT - the engine flips them for left - the lowest opaque row of every frame is 107, except the death, which is grounded frame by frame, and the vault's two strips, whose figure leaves the floor line by design, and the one frame of `vault_fall` where he is tipping back off his feet), described by `clips.json` and
previewed by `clips_preview.png`. All are BUILT, never hand-edited: `python3 tools/pixellab/anim_assemble.py` rebuilds them from the saved paid responses in `docs/art_reference/joe_anims_pixellab/` (it never calls the service); `--check` is in the gate ("joe clips").
How they were made, what was measured and what was rejected: `docs/PIXELLAB.md` "Joe's clips" (round 53h).

| Clip | When the game draws it | Frames / rate | Driven by |
| --- | --- | --- | --- |
| `walk_up` | a scripted move straight UP the screen (>= 60 degrees off the lane): into a door, up to the balcony or a set-back piece, up out of the lobby (the stair pan's flights no longer use it: `stairs_up`, below) | 8 @ 12 | its own clock |
| `walk_up_diag` | the same, 20-60 degrees (the back three-quarter; the flip turns it for the left); and (round 53o) the first stretch of the stair climb's landing walk, NE / NW | 8 @ 12 | its own clock; on the stairs SCRUBBED by his x along the landing walk |
| `stairs_up` | round 53o (wired per FLOOR in 53p): the stair-pan flights on the floor he LEAVES - the climb's first flight, the descent's first flight and its approach: his back view, drawn climbing (the knee lifted onto each step; round 53p erased 22 stray blue pixels from frames 0, 2 and 7) | 8 @ 12 | SCRUBBED by the height climbed (`StairPan._stagger_y`): one pass of the strip per TWO steps - it alternates its feet |
| `stairs_down` | round 53o (wired per FLOOR in 53p): the flights on the floor he ARRIVES on - the descent's second flight, the climb's second and third: his front view, drawn descending (a careful drop onto each step) | 8 @ 12 | SCRUBBED by the height descended: one pass per STEP (it is one foot's step), the figure MIRRORED on every other step so the other foot leads |
| `vault_up` | round 53q (owner: "N rotation to move up, grab the top of the bannister and then vault over it"): the banister vault's climb, on the floor he LEAVES - his back view reaching out and up for the rail, the spring, the body rolling over the top to the horizontal (legs to the right; flipped for a left-hand stairwell) | 9 @ 16, once | SCRUBBED over `VAULT_UP_TIME` (0.56 s) by `StairPan._vault`; the BODY stays on its feet line - the cells carry the rise (the strip is placed raw: the figure leaves the floor line) |
| `vault_over` | round 53q ("now in NE or NW rotation depending on left or right stairwell, falls down behind the railing"): the drop - the north-east view, the body horizontal over the rail with the arms up, then sinking (mirrored, NW, at a left-hand stairwell) | 5 @ 16, once | SCRUBBED from the frame the body lets go to the one it is wholly behind the rail on (`StairPan.vault_swap_y`, about 0.2 s); then the upright idle, out of sight behind the hidden band |
| `vault_land` | round 53r (owner: "Might as well try to tie up the stairs entirely while we're at it eh, and that's the leap"): the banister vault's LANDING, in the idle's own south-east view - the knees taking the impact, a low squat with a hand down and the head up, then rising to the idle's standing pose (the same drawing at either stairwell: the old crouch was not mirrored either) | 9 @ 16, once | SCRUBBED over `VAULT_LAND_DRAWN_TIME` (0.56 s) by `StairPan._vault` from the touchdown; the body stays still (the feet are on row 107 of every cell), the sprite's scale is not touched (the old squash is not applied under it), and the pose is cleared on the pan's last frame, when the idle returns |
| `vault_fall` | round 53s (owner: "Screw it, do the falling on the arse and getting up to idle. That sounds like a cute animation to have in place. Let's try it"): the banister vault's LANDING when the fall hurts, in the idle's own south-east view - he tips back off his feet (the one frame in the air), sits down hard on his backside with the legs out in front and a hand behind him - his eyes SHUT and his mouth open in pain on the frames that hit the ground (frames 2-5: a yell, then an "ow", then the eyes alone as it passes; the owner's note: "If we can change one thing. The eyes when hitting the ground. Should close and have a pained open mouth"; `joe_gait.face` laid over the pinned head by `anim_assemble.py`, `FACES` in `joe_gait.py` - the agreed head has no mouth, so a face is the only thing that adds one; every other frame of every strip keeps the agreed head byte for byte, and `--check` proves it) - pulls the legs in, pushes himself up and stands in the idle's own standing pose (the same drawing at either stairwell) | 9 @ 16, once | SCRUBBED over `VAULT_FALL_DRAWN_TIME` (1.2 s: slower than the strip's own 0.56 s so that a fall, a sit and a getting up can be read) by `StairPan._vault` from the touchdown, whenever the injury is applied (`vault_hurts`: any injury outside god mode - every real jump); `vault_land` is the landing of a fall that does not hurt. The strip is about 66 px wide against the idle's 30, so the body is carried up to 22 px AWAY from the post while he sits and is back on the arrival spot by the last frame (`VAULT_FALL_SLIDE`); the sprite's scale is not touched (no squash), the feet are on row 107 of every cell but the tipping frame's, and the pose is cleared on the pan's last frame, when the idle returns |
| `grab` | searching, standing, before the loot panel has named its node (the template's own animation name; in play always replaced by `grab_up`) | 8 @ 10 | its own clock |
| `grab_up` | searching, standing, TURNED toward the node (the back three-quarter, flipped for the left): the arms come out, then he feels slowly along it | 13 (an intro of 3, then 10 that repeat) @ 5 | its own clock; the overlay plays the intro once, then repeats from frame 3 (`loop_from` in `clips.json`) |
| `crouch_down` | the moment he goes down into a crouch (once) | 9 @ 16 | its own clock, once |
| `crouch_idle` | crouched and still, after the going down | 1 | held |
| `crouch_grab` | searching while crouched, before the panel has named its node | 7 @ 6 | its own clock |
| `crouch_grab_up` | searching while crouched, turned toward the node (the back three-quarter, flipped for the left) | 10 @ 4 | its own clock |
| `crouch_walk` | creeping in a crouch | 6 @ 8 | his speed (design speed 86.3 px/s, set in `clips.json`) |
| `pack_kneel` | kneeling to the pack (the pack's `_pack_k`, 0 -> 1): stand, a step back, the lowering, kneeling | 4 | SCRUBBED to how far down he is, so it follows the real timing |
| `pack_open` | kneeling at the open pack: a slow sort, the first clip's last frame first | 10 @ 4 (6 frames and back) | its own clock |
| `dying_idle` | below the dying line, standing still: hunched, a hand pressed to the stomach, swaying | 8 @ 6 | its own clock |
| `dying_walk` | the same, moving (he can still move): faces the way he staggers | 8 @ 8 | his speed (design speed 45.5 px/s) |
| `hurt` | the template's hurt animation | 7 | scrubbed by the template's own progress ("main") |
| `death` | the template's death, from the idle's own south-east pose: the knees buckle, a drop onto the knees, then he keels over and falls FORWARD on his face | 9 @ 7, once | scrubbed by the template's own progress ("main") |

**The death (owner 2026-12-07):** the first death clip fell backwards with a jump and the owner did not like it: "I like how the temp asset dies, where it falls to its knees then keels over and falls forward on the floor. It's simple, not dramatic, and brutal." It was replaced by
a clip made from that wording (`death_f`, the profile view); the backwards one is kept on disk as `death` in the art reference, rejected, and is not built. **Then the owner asked for it to START in the south-east / south-west rotation, not east / west:** "with that death animation, I think it would
be better if it starts with Joe/player still in the SW/SE rotation rather than E/W. Visually it would look better and match the idle." The same wording was run again on the south-east view (`death_f_se`, one generation) and that is now the clip: its frame 0 is Joe standing in the idle's own three-quarter
pose (kept, so the fall begins exactly where the idle stood: nine frames, not eight), then the knees go, he drops onto them, topples forward and lies flat on his face, head to the right; the engine flips it for a death facing left. The profile `death_f` stays in the art reference, unbuilt.
**Dead on the floor (round 53i; the owner's list: "dead on floor"):** the body a later character recovers (`scripts/player_corpse.gd`) is Joe's death clip's LAST cell - the picture the fall ends on, lying flat on his face, head to the right - instead of the placeholder rectangle and circle. `PlayerCorpse.character` is set where the body is placed
(`WorldState.spawn_player_corpse_into`, from `run_character` of the run that died), `face_left` from the record's new `"left"` key (`Game.game_over` writes the dying player's facing; records from before this round have no key and lie facing right), `body_texture()` is that cell for Joe only (`HandDrawnOverlay.clip_frame("death")`; the other three characters keep the slumped
placeholder until they have art, and `PlayerRig.joe_clips = false` brings it back for Joe too), `body_rect()` is a 108 px square with its bottom edge ON the floor line and the hips on x 0 - the cell's lowest row is its last, so he lies on the floor, never floating or sunk - the SAME rect for a fall facing either way; a fall facing left is that picture MIRRORED about the hips (`draw_set_transform` with a scale of -1 on x, then put back), never a rect with a negative width: the engine keeps such a rect's left edge where
it is and only flips the picture, so the first version drew a body that fell facing left one whole cell (108 px) too far right - found in an engine capture, while the headless numbers (which had asserted that very rect) all passed. The body glows a little brighter and bluer when the
player is near, as the placeholder did. `tests/corpse_art_test.gd` checks the picture, whose it is, the rect on the floor line both ways, the record, the spawn and what was actually drawn (the box and whether it was mirrored; the mirror itself is a drawing call a headless run cannot see - only a capture shows it); `tests/run_bookends_test.gd` checks that a real `game_over` records the way they fell (mutation-checked, see the status log).
**The pack and the search (round 53i, owner 2026-12-08, playing them):** *"crouching to open the bag, there appears to be a bit of a jump from crouching to the bag opening ... either a frame is missing or the transition is not clean"*; *"when the bag is open Joe moves his arms a lot quickly like doing a choo choo train motion. It's off putting and too quick"*;
*"when searching Joe has this motion with his hand that frankly looks like he is jerking it. It should look like scavenging, and I think for this, rotating to NW/NE would be preferable rather than having Joe seemingly always look forward toward the player. We need dynamic movement now we have animation sprites."*
**Causes (measured on the built cells):** the kneel and the open pack were two separate generations, so every frame of the open pack differed from the kneel's last by 56-83 % of the picture (the body was somewhere else); the open pack had been asked for "both hands moving up and down" (the retry for a first take that
was nearly still), played at 6 fps and popped 73 % at its loop seam: 440 % of the picture a second at its peak; the search was the south-east reach at 10 fps (801 % a second) facing the camera. **What was done:** ONE take (`pack_calm2`: lowering onto one knee, then kneeling upright with the head up, a hand slowly lifting and lowering; the agreed head
pins on all nine frames) is cut in two where the body is already kneeling - the kneel is its frames 0-3, the open pack its frames 3-8 forwards and back at 4 fps (a ping-pong, so the seam is an ordinary step), and the join is the SAME picture (0.0 % apart); the open pack peaks at 58 % a second. The first calm take (`pack_calm`, "head bowed") was refused:
the head bowed into a hair-bowl on seven of nine frames and the agreed head cannot be laid on it. The two searches are new takes in the north-east view (`search_ne`, `crouch_search_ne`: "reaching forward with both hands, slowly feeling and sorting ... small gentle movements"), played at 5 and 4 fps (147 and 164 % a second); the
standing one has a 3-frame intro (the reach starts) that plays once, then the rest repeats (`loop_from`). **In the game** (`scripts/player.gd`, `scripts/loot_ui.gd`): when the loot panel opens on a node it tells the player (`face_search_node`); while he stands still and the panel is open he turns to face the node (the sprite
flips toward it; a node within 6 px of his own x leaves his facing alone; a held walking key or a roll in progress keeps its own facing - the turn is for a player standing still) and `grab_up` / `crouch_grab_up` play; without a node, or once the panel is shut, nothing is remembered and the old reach plays. **The calm gate** (`tools/pixellab/anim_assemble.py`, in the gate as "joe clips"): a clip that carries on from another must start
within 8 % of where the other ended (`JOINS`), and a `calm` clip's loop (its seam included) may change at most 200 % of the picture a second (`RATE_MAX`); its self-test rebuilds the refused clips from the responses still on disk and shows the gate REFUSES all three, that the seam is measured, and that the clips under the owner's notes
are held to it (mutation-checked: 12 breaks, all caught - two of them only after the self-test was given a check of its own for the seam and for the required clips). Four generations were spent (3 + the head-up retry): 6.75 of 40 are left.
**The side-profile walk and the plain walk as poses (round 53o):** `walk.json`'s own "e" strip is also kept on the overlay under the name `walk_side` (`HandDrawnOverlay._add_gait(sf, "walk_side", "walks", "e")`), and the game's own walk strip (the south-east 3/4 view) under the name `walk_down_diag` - nothing but the stair pan's landing walks ask for them, SCRUBBED by his x along the walk. The climb turns from his back view (N) through the back three-quarter (NE / NW, the clips' `walk_up_diag`) into the profile (E / W, `walk_side`) as he walks behind the wall; the descent is its inverse - his front view (S) down the flights, and on the landing the profile (W / E, `walk_side`) as he comes out from behind the post, then the front three-quarter (SW / SE, `walk_down_diag`), then the S flight (`docs/Y_PLANES.md` "A stairs clip"). The game's own walk is still the south-east strip, untouched.
**How a pose reaches the screen:** the overlay draws the clip of the template animation's own name (`grab`, `crouch_idle`, `pack_*`, `hurt`, `death`), or a POSE the player script asks for (`HandDrawnOverlay.set_pose(name, ttl, scrub)`; it lapses by itself after `ttl`, so a script that stops asking
puts the template back): `walk_up` / `walk_up_diag` from `PlayerRig.up_pose(direction)` (the scripted moves `approach_door`, `walk_out_through`, `walk_up_and_out`, the balcony and back-plane steps), `stairs_up` / `stairs_down` from the stair pan's flights, `walk_up` then `vault_up` then `vault_over` then `vault_fall` (a fall that hurts - every real jump) or `vault_land` (one that does not) from the banister vault (`StairPan._vault`, rounds 53q, 53r and 53s: `docs/Y_PLANES.md` "Banister vault") and, in the same order and from the same four strips, from a balcony JUMP (`BalconyPan.pan_down`, round 54a: `docs/Y_PLANES.md` "THE BALCONY"; the rope keeps the old hop and slide), `walk_up_diag` then `walk_side` from the climb's landing walk and `walk_side` then `walk_down_diag` from the descent's (`PlayerRig.set_pose(sprite, name, ttl, scrub)` with an exact fraction: `docs/Y_PLANES.md` "A stairs clip"), `crouch_down` / `crouch_grab` / `crouch_grab_up` from the crouch
code, `grab_up` from the standing search, `dying_idle` / `dying_walk` from the dying branch, `pack_kneel` / `pack_open` from `_pack_pose`. `PlayerRig.joe_clips = false` is the one-line way back to the walk, run and idle only (the template shows for everything else). The other three characters have none of this: they are still the template.
**Not done:** the hiding sprites (low priority, the owner); the join between the banister vault's two takes (the climb ends horizontal seen from behind, the drop begins horizontal face up: a quick change of pose, seen in capture only); the other three characters' fallen bodies (still the placeholder rectangle and circle: they have no death clip yet); the new pack and search clips and the fallen body have been seen in real-engine captures only (xvfb, in the corridor: the pack and both searches as GIFs; the body lying either way, its screen extents measured against the mirror's prediction to within a pixel) and never in play by the owner - their pace, the turn and the crouched search's hunch are the owner's eye to give; there is no turn FRAME between the camera-facing idle and the back three-quarter reach (he turns in one step); Alex, Vivianne and Amina need their own sets (Joe's recipes in `tools/pixellab/joe_anims.py` are the starting point).

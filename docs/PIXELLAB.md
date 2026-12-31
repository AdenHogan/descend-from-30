# Pixel Lab (AI pixel-art service) — connected; Joe's 360 turn run; what is next

**STATUS 2026-12-07: CONNECTED and USED.** The owner's order of work: (1) a full **360 turn** of the first player character — the BACK matters (moving
towards balconies and staircases for transitions), the sides are what he moves along; (2) ONLY THEN movement animations built from the turned model
("no rotate means no sprite to actually move"). The hand-made walk frames 1-3 are **set aside** by the owner ("forget the work you previously did"):
`tools/art/joe_walk_frames.json` stays on disk, unused.
**Since then:** the owner PICKED the turn (seed 2 for every direction, with seed 1's NORTH) and asked to SEE movement from the SE view and from the E
profile, worried the profile would look bland: both were generated, one generation each ("Movement quick look" below). **Then (round 53g) a complete SE walk and an SE run
were made on a stored character and wired into the game as Joe's default walk and run** ("Joe's walk and run on the stored character" below). Trial balance after round 53g: **31.75 of 40
generations left**; **then (round 53h) Joe's other animations were made the same way - moving up, searching, crouching, the dying walk, hurt, the pack, the death - and wired in as the game's default for those states ("Joe's clips" below). 21 generations spent: 10.75 of 40 left (read from the service, 2026-12-07; the 21st was the death redone in the south-east view, below).** **Then (round 53i) the pack and the two turned searches took 4 more; then (round 53o, 2026-12-09) Joe's STAIRS walks - his back view climbing a flight and his front view coming down one - took 2: `stairs_up` and `stairs_down`, wired into the stair pan and scrubbed by the body ("Joe's clips", below). 4.75 of 40 left.** The climb's landing TURN (N, then NW / NE, then W / E) needed no generation: it reuses the NE walk and the side-profile walk already built. **Then (round 53q, 2026-12-10) the banister VAULT took 2 more - `vault_up` (his back view reaching for the rail and hauling himself over it) and `vault_over` (the north-east view, going over and down behind it) - wired into the stair pan's jump ("Joe's clips", below). 2.75 of 40 left (read from the service after the second job).** **Then (round 53r, 2026-12-10) the vault's LANDING took 1 more - `vault_land` (the south-east view: the knees take the impact, a low squat with a hand down, then rising) - wired into the same jump ("Joe's clips", below). 1.75 of 40 left (read from the service after the job).** **Then (round 53s, 2026-12-10) the landing of a FALL THAT HURTS took 1 more - `vault_fall` (the south-east view: he tips back off his feet, sits down hard on his backside with a hand behind him, then pushes himself up to standing) - wired into the same jump ("Joe's clips", below). 0.75 of 40 left (read from the service after the job): no further clip is affordable until the owner subscribes.**

SPEC = read from Pixel Lab's own public files on 2026-12-07 (`https://api.pixellab.ai/v2/openapi.json`, 149 paths, version "dev"; `/v2/llms.txt`);
MEASURED = seen in a real call that day; WEB = their web pages through a fetch agent, not re-checked. Plan names and prices are NOT known (their pricing
page returned 404; "The order for all four" below has what other sites say): the owner is on the FREE trial (40 generations, $0 credit) and will subscribe if the results are good.

## Connection (set up)

- ONE API token works for REST and the hosted MCP (`https://www.pixellab.ai/account`). The owner saved it on Claude's secure card (`request_credential`) as a
  NETWORK SECRET for host `api.pixellab.ai` on their personal "Default" cloud environment: the session's proxy adds it to requests for that host, so **our
  code sends no Authorization header** and the token is in no file, no commit, no environment variable. (If a token is ever pasted into a chat, regenerate it.)
  MEASURED: `GET /v2/balance` answers `{credits: {usd: 0.0}, subscription: {type: generations, status: trial, plan: null, generations: 40, total: 40}}`.
- `tools/pixellab/pixellab_client.py` — a standard-library client: `balance`, `job <id>`, `submit` / `wait` for the async jobs, `to_b64` / `from_b64`
  (Pillow). On a machine of your own, `export PIXELLAB_TOKEN=...` and the same code works.
- The hosted MCP (`claude mcp add pixellab https://api.pixellab.ai/mcp -t http -H "Authorization: Bearer <token>"`, WEB: 120+ tools) is only for Claude Code
  on the owner's own computer; it does NOT reach a cloud session, and the REST client does everything we need.
- REST basics (SPEC): base `https://api.pixellab.ai/v2`; an async call answers with a `background_job_id` and `usage` (the generations charged); poll
  `GET /v2/background-jobs/{id}` until `status == completed` (frames in `last_response`); images are
  `{"type": "base64", "base64": "<raw base64 PNG>", "format": "png"}`; errors: 401 bad token, 402 no credit, 422 bad request, 429 too many concurrent jobs.

## The 360 turn (what was run) — `tools/pixellab/joe_turnaround.py`

`POST /v2/generate-8-rotations-v3` (SPEC: a reference frame up to 256 x 256; `first_frame_direction`; `direction_images` = sprites you already drew, returned
EXACTLY as sent; `view` is only used with them; the frames come back clockwise from the first direction in the cycle south, south-east, east, north-east,
north, north-west, west, south-west). Pixel Lab's own Rotate page (the owner's screenshot): canvas 16 / 32 / 64 / 128, "the smallest that still fits"; to
improve a result, generate a few, pick the easiest to fix, do very rough manual fixes, feed them back.

The script sends the AGREED standing Joe (`assets/players/joe_v2/native_right.png`, 18 x 46, the game's right-facing 3/4 view = `south-east`) centred on a
64 x 64 transparent canvas (feet 6 rows above the canvas floor), plus his MIRROR as `south-west` (the engine already flips Joe for left; it also lets us name
the camera: `view = side`, the side-scroller), a one-line description of his clothes, `no_background` and a seed. **A DRY RUN by default; `--go` spends.**
`--from-response` rebuilds every file from a saved response and spends nothing. The raw response is saved BEFORE any processing.

MEASURED (four runs, seeds 1-4, 2026-12-07):

- **Cost: 1 generation per run** (the trial went 40 -> 36 after the four), **88-92 s** each, 8 frames of 64 x 64.
- The two sprites sent (SE, SW) came back **pixel-identical** (4096 of 4096) in every run.
- **Every generated pixel was already one of Joe's 20 palette colours** (100 % in every view): the palette snap changes nothing (the script still snaps).
- The figures are 46-48 px tall (a hair tuft adds 1-2) and the feet row differs by 1 px between views, so the frames are cropped and FEET-ALIGNED on one
  canvas afterwards (20 x 49 in the first run).
- Gold (the buckle's colour, which the hair highlights share) pixels over the whole figure on the BACK views NE / N / NW: seed 1: 6 / 7 / 5; seed 2: 7 / 7 / 6; seed 3:
  67 / 12 / 68, all hair highlight; **seed 4: 0 / 0 / 0**. The agreed front has 2. (CORRECTED by the fix pass: counted below the head only, seed 2's NE and NW have
  NONE, so those were all hair highlight; seed 1's N has 2, a real buckle.)
- The candidates: `docs/art_reference/joe_turn_pixellab/compare_seeds.png` (a row per seed, then a MIX); each `seedN/` holds `response.json` (the paid
  output), `run.json` and `sheet_snapped.png`. Rebuild the frames: `python3 tools/pixellab/joe_turnaround.py --out DIR --from-response
  docs/art_reference/joe_turn_pixellab/seedN/response.json`. **Seed 1:** the most faithful front and sides (buttons, open jacket), a PLAIN back with a buckle.
  **Seed 2:** oddly angled arms on NE / NW, a big hair dome. **Seed 3:** arms flared away from the body in front view, very thin profiles. **Seed 4:** a dark
  horizontal line across the upper back, no buckle, back hair a darker tan, natural profiles, a wider face in front. The bottom row of the sheet is a MIX
  (S, E, W from seed 1; NE, N, NW from seed 4), which reads as one character.

Still wrong in every candidate (to fix by hand, then re-run): the back of the jacket is a large, almost flat olive area (the rule: no flat drawings); a stray
hair pixel on top of seed 1's S and N views; the E / W legs (two boots overlapping) and the pelvis position are unchecked against a walk.

## The owner's pick and its fix pass (2026-12-07) — `tools/pixellab/turn_assemble.py`

The owner: "seed 2 is best with the North model of seed 1". `turn_assemble.py` builds exactly that from the SAVED responses (it never calls the service) and applies
four rule-based fixes (`--no-fix` shows it as drawn; every fix prints its pixel count): the buckle is removed from the BACK views below the head only (hair
highlights share the buckle's gold, so rows above figure top + 14 are never touched), a stray crown tuft is deleted, and a view taken from another run has its hair
retoned to the base run's (light blond -> tan, tan -> dark tan inside the head rows).

    python3 tools/pixellab/turn_assemble.py --out DIR --base docs/art_reference/joe_turn_pixellab/seed2/response.json \
        --use north=docs/art_reference/joe_turn_pixellab/seed1/response.json --retone north

MEASURED: S, SE, E, W, SW need no fix. **NE and NW have no gold below the head** (the 7 / 6 gold pixels counted on seed 2's back views earlier were hair
highlights, which the fix leaves alone). N (seed 1's) lost a 2-pixel crown tuft and a 2-pixel buckle and had 89 hair pixels moved one tone darker so the back of the
head matches the tan of NE / NW. Figure heights then: 46 rows front and side, 47 on the three back views (the hair dome is a row taller). The result:
`docs/art_reference/joe_turn_pixellab/pick/` (`turn_<direction>.png`, the sheet, the true-size sheet next to the agreed Joe, and `sheet_before_after.png` — every
direction as drawn above and as fixed below, so any fix can be vetoed). NOT changed, the owner's calls: the big flat olive BACK of the jacket (the "no flat drawings"
rule), seed 2's angled arms on NE / NW, the E / W legs.

## Movement quick look — `animate-pixminimax` from the SE sprite and from the E sprite (MEASURED 2026-12-07)

The owner asked for a walk from the SE view (the 3/4 Joe the game plays, flipped for left) AND from the E profile. `tools/pixellab/walk_test.py` sets one sprite on the
64 x 64 canvas (feet on row 57) and calls `POST /animate-pixminimax` (`description` a looping in-place walk, `frame_count` 8, `direction`, `view` side, a
`subject_description` of his clothes only, `initial_pose`, seed 1, `no_background`); a DRY RUN by default, `--go` spends, `--from-response` rebuilds, the raw response is
saved before any processing. `tools/pixellab/walk_gifs.py` builds the GIFs (one per walk, both side by side, a stacked sheet).

- **Cost: 1 generation per walk** (47 s for SE, 57 s for E; the trial went 36 -> 34). The job returns frame_count + 1 images: index 0 is the input unchanged, then the 8
  generated frames.
- **Joe's palette, without being asked:** 0 of 4652 (SE) and 0 of 3548 (E) solid pixels were off it. Figures are 45-47 px tall (the input is 46), so the script
  re-centres every frame on the first one's upper body (whole pixels only) and feet-aligns it.
- **The loop is not promised and not clean.** Pixels that change across the loop point 8 -> 1: SE 285, E 223, against 67-271 (SE) and 95-360 (E) between ordinary
  neighbouring frames. The standing input closes the SE loop best (8 -> 0: 57 px), so the GIFs loop frames 0-8.
- **The read** (the owner's question, from the frames): **E is not bland.** It keeps the hair lock, the jacket flap and the brown placket edge, and it has by far the
  clearer stride (wide legs, a swinging arm); it loses the second eye and the open chest. SE keeps the face and the chest detail, but its legs overlap towards the camera so
  the stride is short and the arms do the work, and the body width wobbles from frame to frame (the near sleeve changes length). Neither is a finished walk.
- Files: `docs/art_reference/joe_walk_pixellab/` — `se/` and `e/` hold the paid `response.json`, the input and the run log; `joe_walk_SE.gif`, `joe_walk_E.gif`,
  `walk_se_vs_e.gif`, `walk_se_vs_e_sheet.png`.
- Not tried: `last_frame` (an end pose: handing it the same pose as the first frame should close the loop), other seeds, `drift_threshold`, and the stored-character route below.

## Joe's walks in the game (round 53b, 2026-12-07; BUILT, opt-in; the owner has only seen them in captures)

The owner approved the fixes to the 360 Joe ("They look very good") and is taking the walking GIFs to friends. Then: "could you provide the two walking gifs inside the game scene ... Frankly I don't mind having both as available sprites, better to have and not need than need and not have."
Both walks are therefore in the game, switched OFF (the template's walk still plays):

- **Files** (`assets/players/joe_v2/`, all written by `python3 tools/pixellab/walk_assemble.py` from the two saved paid responses in `docs/art_reference/joe_walk_pixellab/`; it never calls the service and spends nothing; `--check` is in the gate): `walk_se.png`, `walk_e.png` (9 frames each, 108 px cells), `walk.json` (cell, scale, hip column, pace, and per walk the ground speed its feet are right for), `walk_preview.png`.
  Frame 0 is the standing sprite that was fed in, 1-8 the generated walk: the loop the owner watched (8 -> 0 closes best). Each frame is the settled, palette-snapped one `walk_test.py` makes, drawn the way every Joe frame is (x1.75 nearest, 108 px cell, the body's middle on the hip column so the flip turns him about himself, boots on the bottom row): nothing redrawn or recoloured.
- **Switch:** `PlayerRig.joe_walk` = `""` (default) / `"se"` / `"e"`; `HandDrawnOverlay.set_walk(player, mode)` changes a live Joe. The overlay draws the `walk` only for the plain walk (a held weapon, a gun, a torch, run, crouch-walk, stairs are still the template's poses).
- **Cadence:** the feet are right for `2 x step x fps / 9`: SE 9 native px a step = 31.8 px/s, E 15 px = 53.0 px/s at the GIFs' 110 ms a frame. The game walks at 150 px/s, so the overlay plays the walk at |velocity| / that within the usual 0.3-1.8 limits (`scripts/player.gd` `_sync_gait_cadence`): both sit at the 1.8x cap (about 16 frames a second) and the feet still skate (SE about 60 %, E about 35 % of the walking speed). The strides are short; that is the clip, not a bug. Options if the owner wants it fixed: a longer-stride clip (`last_frame`, another seed, or the stored-character route), or a slower walk speed.
- **Seen:** engine captures only (`tools/joe_walk_gifs.sh OUT_DIR [se e off]`: floor 12, the real lighting, right then left; the GIFs were sent). In the captures the E profile is the more convincing walk, as the first look said; SE shows the face but the legs barely move in x.
- **Tests:** `tests/hand_drawn_joe_test.gd` (51 checks): the default draws no walk; each strip's geometry frame by frame; the overlay draws the walk and hides the template; the playback rate; a gun in hand is still the template's pose; `PlayerRig.joe_walk` reaches a fresh Joe.

## Joe's walk and run on the stored character (round 53g, 2026-12-07; BUILT, the game's DEFAULT; MEASURED)

The owner's ask: "a complete walking animation using SE rotation, and a run animation, again with SE ... the risk is I worry that a run could look goofy, but let's see. Then we wire those into the game. If I can walk around and test this, it would be huge."
Their verdict on the sheets: "Legs and body movement are good, I don't like the hair becoming floofy when running ... a good idea though for the girls when we make those assets."

**The route, run for real** (`tools/pixellab/joe_gait.py`; a DRY RUN by default, `--go` spends, `--from-response` rebuilds from a saved response; the paid responses are kept in `docs/art_reference/joe_gait_pixellab/`):

1. `POST /create-character-v3` in REFERENCE mode: `reference_image` = our hand-fixed SOUTH still, `direction_images` = the other seven hand-fixed stills, `view` side, `template_id` mannequin, `n_directions` 8, a 64 x 64 canvas
   with the feet on row 57 (every still on the same canvas and offset). With ALL eight supplied the service draws nothing and "imports" them: **0.25 generations**, 17 s, character `cea8b441-cb6a-44e3-bfa5-43fc716253f6`.
   The saved canvas for SE is pixel-identical to the quick walk's input.
2. `POST /animate-character` with `template_action` **`walking`** and **`running`** (the template ids the service accepts; `full sprinting` also exists, not run), `mode` pixminimax (the default; v3 is the other),
   `directions: ["south-east"]`: **1 generation each**, **8 frames on a 76 x 76 canvas** (the response calls them `template_phase: loop`) (`keep_first_frame` did NOT add a ninth frame in template mode). The service returned its own seed, not the one we sent
   (template mode does not honour ours).
3. **Measured rules.** A template action REFUSES `subject_description`, `initial_pose` and `action_description` (422, free: "it animates the character's rotation and writes its own prompts"), so our wording cannot
   steer it. `motion_adjustments` (stride, arm_swing 0-1.5; posture, leg_extension 0-1) exist only with `mode: "skeleton-v3"` and a `template_animation_id` (2-4 generations; NOT tried).
   Colour: MEASURED, no palette drift in template mode either: 0 of 3925 solid pixels (walk) and 0 of 4173 (run) came back off Joe's palette, before any snap (the snap is kept as a guard).
4. **Spent: 2.25 generations** (34.0 -> 33.75 -> 32.75 -> 31.75). No credit, no plan: the owner subscribes if they like the result.

**What the service drew, and the one thing we fixed.** The WALK keeps Joe's head exactly as agreed (pixel for pixel on every frame). The RUN redrew the head with hair streaming back, which made his short hair read long
(the owner's note). `tools/pixellab/joe_gait.py` therefore PINS THE HEAD on every frame of both gaits: it finds the two eyes (the two largest 2 x 2 black blocks), aligns the agreed head by them, clears the hair / skin / eye
pixels the service drew above the chin and pastes the agreed head rows back (`pin_head`; `HEAD_BELOW` 5 rows below the eyes; the pixels it may clear are the hair, skin and eye colours, plus a handful of strays above the chin;
anything else on a frame is left alone). Self-test (`python3 tools/pixellab/joe_gait.py selftest`, in the gate through `walk_assemble.py --check`): the walk's pin changes 0 pixels (it was already the agreed head), a head shifted
one pixel makes the pin change 57 pixels a frame (so the check can fail), and every run frame carries the agreed head and nothing else above the chin. The raw frames and a before / after sheet are kept
(`run_s1/sheet_pin_before_after.png`). **Flowing hair is a good idea for the GIRLS' assets** (the owner's note), not for Joe.

**In the game** (`scripts/hand_drawn_overlay.gd`, `scripts/player_rig.gd`): `PlayerRig.joe_walk = "se2"` and `PlayerRig.joe_run = "se"` are the defaults (`""` for either is the way back to the template's pose);
`HandDrawnOverlay.set_gait(player, walk, run)` changes a live Joe. The strips are `assets/players/joe_v2/walk_se2.png` (8 frames) and `run_se.png` (8 frames), 108 px cells like every Joe frame (x1.75 nearest, the body's middle on
the hip column so the flip turns him about himself, boots on the bottom row), written by `walk_assemble.py` from the saved responses (it never calls the service; `--check` is in the gate), numbers in `walk.json`.

- **Cadence.** The feet are right for `2 x step x fps / frames`: the walk's widest boot gap is 19 native px (33.25 px), played at 12 fps = **99.8 px/s**; the run's 29 px (50.75 px) at 14 fps = **177.6 px/s**. The game walks at 150 and
  sprints at 300, so the overlay plays the walk at **1.5x** and the run at **1.69x** (`|velocity| / design speed`, within the usual 0.3-1.8 limits). Both stay under the 1.8x cap, so the feet skate far less than the quick-look walks
  (which sat at the cap and skated 35-60 %): about a third of the walk's speed and a little over two fifths of the run's are still not matched to the ground. A script that owns the body (a door approach, the walk out of a flat,
  the stair pan: `is_cutscene` / `escaping`, velocity zero) plays the strip at a steady 1.0x instead of crawling at the 0.3x floor.
- **When they play.** Joe with NOTHING equipped (`HUD.selected_slot` -1, the default) walks in the new walk and sprints in the new run. A held weapon, a gun, a torch, crouch-walking and the stairs are still the template's
  poses (`hold_*`, `katana_*`, `gun_*`, `torch_*`).
- **The walk's one wide stride.** The walk's boot gap per frame is [7.0, 4.5, 0.0, 13.0, 19.0, 16.0, 9.0, 0.0] native px: ONE wide phase in the loop, so a hard-eyed player may read a slight limp in motion. The owner said the
  legs and body were good on the sheets; whether it reads as a limp walking is for them to judge in the game (the numbers are in `walk.json`; the run's gap is [5.0, 18.0, 29.0, 21.0, 6.5, 11.0, 24.0, 13.5], wider and more even).
- **Tests.** `tests/hand_drawn_joe_test.gd` (117 checks): the defaults, then every strip (walk se / e / se2, run se) frame by frame (boots on row 107, nothing cut at the edges, the body's middle within 3 px of the hip
  column), the overlay draws and hides the template, the rate at the game's speed, at half speed and at the 0.3 floor, a scripted move plays at 1.0, the template's poses are not drawn, both at once, a nonsense strip name, the
  `""` way back, a fresh Joe taking `joe_walk = "e"` / `joe_run = ""`. Mutation-checked, each break shown failing and then restored (`git diff` clean): scripted moves not recognised -> the "plays at its own pace" and "walk out of a flat" checks fail on every strip; the run off by default -> 3 failures (the defaults, "idle, walk and run are hand-drawn", `set_walk` keeps the run); the cadence ignored (always 1.0) -> the game's-speed, half-speed, 0.3-floor and let-go checks fail.
- **Seen:** engine captures only (`tools/joe_walk_gifs.sh OUT_DIR [se2 run se e off runoff]`: floor 12, the real lighting, right then left, the run holds `move_right+sprint`), then by the owner walking.
- **Steam's AI-content disclosure** still applies to all of this and is the owner's decision before anything generated ships.

## Joe's clips (round 53h, 2026-12-07; BUILT, the game's default for those states; MEASURED)

The owner's list: "moving up (N or NE/NW) ... searching nodes, hurt, dying (hunched over, holding their body, as they can still move), death, dead on floor, crouching down, crouch searching nodes, crouching to open the pack ... let's see what we can do with our tokens before it's no longer free" (hiding sprites: low priority).

**The route** (`tools/pixellab/joe_anims.py`; `plan` is a dry run and the default, `run NAME --go` spends ONE job at a time because the trial allows one running job, `look` is free): `POST /animate-character` on the stored character `cea8b441-cb6a-44e3-bfa5-43fc716253f6`, one direction a job, 1 generation for an 8-frame
clip at 64 x 64. EVERY response is saved before anything is processed (`docs/art_reference/joe_anims_pixellab/<name>/`: `request_response.json`, `response.json`, `run.json`, a contact sheet and a GIF), so the strips can always be rebuilt for free. Three kinds of recipe:
`action` (the website's `walking` template, for the north and north-east views), `template` (a skeleton template clip by id) and `custom` (PixMiniMax with our own `action_description`: the movement or pose only, "no places or objects"; no description of the character is sent, the stored character keeps its own look).
Nothing sent to the service names the game, its owner or anything but a plain description of a movement.

**The measured finding: template mode is OFF-MODEL, PixMiniMax keeps the stored character.** The first three clips (a template death, hurt and crouch-walk) came back "too light and bright and not quite what Joe looks like ... they look like fake versions" (the owner). Measured on the saved responses:
the three template clips have **23-37 % of their pixels off Joe's palette and a mean luminance of 109-121** against the agreed Joe's 103.6, while every PixMiniMax clip (the walks, the run, search, the dying walk ...) comes back **0 % off the palette and within 4 of his brightness**. Template mode re-renders the character, PixMiniMax keeps the stored one.
So the template clips are RETIRED (kept on disk as the evidence; `joe_anims.py run` refuses them) and the replacements are custom PixMiniMax clips. **`tools/pixellab/anim_assemble.py` has the gate** (`OFF_MAX 0.02` of the pixels off the palette, `LUM_MAX 12` from the agreed lightness): a clip that fails it is not built, its `--check` runs a self-test that shows the gate REFUSING
the retired template death and accepting a PixMiniMax clip, and it is in `tools/run_all_tests.sh` ("joe clips"; a hand-edited strip and an orphan strip nobody builds both fail it - shown).

**What was run (21 generations: 18 jobs on the stored character, 3 template trials, billed at about a cent each, one generation's worth apiece):**

| Clip | Recipe | Result |
| --- | --- | --- |
| `walk_up`, `walk_up_diag` | `walking` on NORTH and NORTH-EAST | built as they came (8 frames each); the east view is not needed, the engine flips the north-east for the north-west |
| `grab` (standing search) | custom `search` | built; 8 of 8 frames carry the agreed head |
| `dying_idle`, `dying_walk` | custom: hunched, a hand pressed to the stomach, swaying / staggering with small shuffling steps | built |
| `crouch_down` | custom | **the owner's pick**: of two contact sheets they marked this one ("the screenshot with a red cross is the one I like"); the other sheet was the crouch search with the squashed heads (next row) |
| `crouch_grab` | `crouch_search2` (seed 2, "back straight and the head held up") | the first try had the head bent forward and squashed on 7 of 9 frames ("problems with the head and face. They look squished, and the hair isn't great"); a bent head cannot take the head pin (it would delete the shoulders), so the retry kept the head UP |
| `crouch_walk` | `crouch_walk2` (seed 3, "slow exaggerated steps ... clearly alternating") | the first try's frames 5-8 were one picture |
| `hurt` | `hurt2` (seed 2, "the face stays blank and calm") | the first try's face went to a shout; the owner wants the face kept |
| `pack_kneel`, `pack_open` | round 53i: custom `pack_calm2` ("lowering down onto one knee, then kneeling upright with the back straight and the head held up ... slowly lifting and lowering one hand, calm and unhurried"), ONE take cut in two; before that `pack_kneel` + `pack_open2` (seed 2, "both hands moving up and down ... sorting through a bag"), two takes the owner refused (a jump at the join, "a choo choo train"); `pack_calm` ("head bowed") was refused for its hair-bowl head | the agreed head pins on all 9 frames of `pack_calm2`; its loop peaks at 58 % a second against the refused 440 |
| `grab_up`, `crouch_grab_up` | round 53i: custom `search_ne`, `crouch_search_ne` (north-east view, seed 1: "standing and reaching forward with both hands, slowly feeling and sorting through things in front of the body ..."; the crouched one "back straight, both hands reaching forward and down") | profile-ish back three-quarter faces, so the agreed-head pin (made for the south-east face) cannot be laid and the service's own head is kept (as in `walk_up_diag`) |
| `stairs_up`, `stairs_down` | round 53o (owner: "fit a sprite animation in there for traversing stairs"; "Both, but in the appropriate order for correct work"): custom `stairs_up` (NORTH, seed 1: "climbing, lifting each knee high and stepping up with every stride, the whole body rising a little with each step, the arms swinging gently, steady and unhurried") and `stairs_down` (SOUTH, seed 1: "stepping down carefully, lowering one foot down ahead of the body and bending the knee to take each drop, the body sinking a little with every step, the arms held slightly out for balance"); one generation each; the words are the movement only - no stairs, no rail (a described place is drawn into the picture, measured on the search clips) | built as they came, frames 1-8 (frame 0 of a take is the stored character's own still); no agreed-head pin on either (a back view has no face; the front view's head is the service's own). **MEASURED off the strips, and it set the pan's numbers:** the back view alternates its feet, so one pass of the strip is TWO steps; the front view is ONE foot's step (the left knee goes up and down, the right foot only shuffles), so one pass is ONE step and the pan MIRRORS the figure on every other step so the other foot leads (a first wiring that took both as "a pass per two steps" played the front view with the same foot every step). **Round 53p:** which view a flight shows follows the FLOOR, not the direction (the floor he leaves: `stairs_up`, the back view; the floor he arrives on: `stairs_down`, the front view), so no generation was needed; and `stairs_up` carried 22 stray jeans-blue pixels (frames 0, 2, 7: the owner saw the strip between the left arm and the torso) that the palette snap kept, now erased by `STRAYS` in `anim_assemble.py` and refused by its `stray_problems` gate. Not yet played by the owner |
| `vault_up`, `vault_over` | round 53q (owner: "the animation for jumping over the balcony at the stairwell, the leap over the bannister next to the staircase. N rotation to move up, grab the top of the bannister and then vault over it, asset, now in NE or NW rotation depending on left or right stairwell, falls down behind the railing ... don't worry yet about the landing animation just yet"): custom `vault_up` (NORTH, seed 1: "reaching both hands up and out in front and gripping, then hauling the whole body upward, the knees lifting, swinging both legs up and over to the right, the body rising and turning sideways as it goes over the top") and `vault_over` (NORTH-EAST, seed 1: "tipping sideways over the top until the body is horizontal in the air, then letting go and dropping straight down, the arms flying up above the head, the legs trailing below the body, falling fast"); one generation each; the words are the movement only - no rail, no well (a described place is drawn into the picture) | `vault_up` built whole (frames 0-8: standing, both arms out and then up, the spring - the boots leave the ground on frame 4 - the body rolling over to the horizontal, back to us, legs to the right). `vault_over` from frame 4 (frames 0-3 are the north-east still tipping back, which `vault_up` has already done): what came back is the body horizontal and FACE UP with the arms raised, sinking a little - not the straight drop the words asked for - which is enough, because only the stretch above the rail is ever seen (the pan's hidden band takes the rest). Both are placed RAW (the service's own placement: the figure rises and tips inside the cells, so the pan keeps the BODY on its feet line for the climb), and are scrubbed by the pan (`StairPan._vault`). The stray-speck gate refused `vault_up` (6 and 4 blue pixels under the chin of frames 7 and 8, where an erased hole would show the scene through the figure): they are PAINTED OVER with the colour around them (`FILLS` in `anim_assemble.py`, count-checked, with its own self-test) instead of erased. The join between the two takes is prone-seen-from-behind to face-up, both horizontal with the head to the left: a quick change of pose, judged in capture only |
| `vault_land` | round 53r (owner, answering whether to spend what was left on a retry or on the landing: "Might as well try to tie up the stairs entirely while we're at it eh, and that's the leap"): custom `vault_land` (SOUTH-EAST, seed 1, the idle's own view: "landing from a drop onto both feet, the knees bending sharply to take the impact and the body dropping low with the back straight and the head held up, one hand touching down for balance, then rising slowly back to standing"); one generation; the words are the movement only - no floor, no stairwell | built whole (frames 0-8): standing, the knees buckling, a low squat held for three frames (2-4: one hand down, the head up), then rising to standing. Placed RAW (the service's own placement: the feet stay on row 107 in every frame, the crown on row 27 at both ends - one row above the idle's 28) and head-pinned to the agreed head on the five frames where he is upright enough for it (the service's own head is kept on frames 2-5, where he is bowed); no fill needed - the stray-speck gate passed it as it came. Scrubbed over 0.56 s by `StairPan._vault` from the frame the body touches down; its first and last frames are the idle's own standing pose, so the hand-over is seamless. The squat is 47 px wide (-21 to +26 around the hip column) against the idle's 30 (+-15), wider than the stairwell's mouth, so the post's hard border cuts the part beyond it (`docs/Y_PLANES.md` "Banister vault") |
| `vault_fall` | round 53s (owner, on the squat's back burner and then: "Screw it, do the falling on the arse and getting up to idle. That sounds like a cute animation to have in place. Let's try it"): custom `vault_fall` (SOUTH-EAST, seed 1, the idle's own view: "falling back and sitting down hard on the backside with the legs out in front, both hands pressed down behind for support and the head held up, then pushing up with both hands, getting the feet under the body and rising to standing"); one generation (job `74448ccd-8f4d-475f-9818-65a5d796a68c`, 25 s; 1.75 -> 0.75 of 40 left); the words are the movement only - no floor, no stairwell - and keep the head UP (a bowed head comes back as a hair-bowl the agreed head cannot be laid on, the lesson of `vault_land`) | built whole (frames 0-8): standing, tipping back off his feet (frame 1, the one frame in the air: its lowest pixel on row 98), sitting down hard with the legs out to the right and a hand behind him (2-5), pulling the legs in (6), pushing up in a crouch (7), standing (8). Placed RAW (the feet on row 107 in every frame but the tip's, the crown on row 27 at both ends - one row above the idle's 28) and head-pinned on all nine frames, then FACED on frames 2-5 (the owner's next note: "If we can change one thing. The eyes when hitting the ground. Should close and have a pained open mouth" - a script edit of the pinned head, NO generation spent: `joe_gait.face` shuts the eyes by turning the upper row of each 2 x 2 eye block to skin and lays a pure-black mouth - a 3 x 2 yell on frames 2-3, a 2 x 2 "ow" on frame 4, the shut eyes alone on frame 5 - which is 10 / 8 / 4 pixels off the plain pinned head; the agreed head has no mouth, and the faces are listed per frame in `clips.json` under `faces`; the other five frames keep the agreed head byte for byte); no fill needed - the stray-speck gate passed it as it came. Scrubbed over 1.2 s (`VAULT_FALL_DRAWN_TIME`: the strip's own 0.56 s is too quick to read a fall, a sit and a getting up) by `StairPan._vault` from the touchdown; its first and last frames are the idle's own standing pose. The sitting figure is about 66 px wide (-31 to +36 around the hip column over frames 2-7) against the idle's 30, far wider than the stairwell's mouth, so the BODY is carried up to 22 px away from the post while he sits and is back on the arrival spot by the last frame (`VAULT_FALL_SLIDE`; `docs/Y_PLANES.md` "Banister vault") |
| `death` | `death_f_se` (south-east view, the same wording: "sinking onto the knees ... toppling forward and falling flat on the face") | the first death fell BACKWARDS and the owner rejected it: "I am not fond of the death one with the jumping back, I like how the temp asset dies, where it falls to its knees then keels over and falls forward on the floor. It's simple, not dramatic, and brutal." The retry (`death_f`, the profile view) was that fall, and the owner then asked for it to start in the south-east rotation to match the idle: "it would be better if it starts with Joe/player still in the SW/SE rotation rather than E/W". `death_f_se` is built from all nine frames (frame 0 = the idle's own pose); `death_f` stays in the art reference, unbuilt. |

**Round 54a - no new generation:** the vault's four strips (`walk_up`, `vault_up`, `vault_over`, then `vault_fall` / `vault_land`) are also the balcony JUMP's drawings (the owner: "That fall animation and drop down, can you implement it into the balcony drop too. We'll fit rope animations in another time"); the rope descent still has none, and is the next clip the owner will want when a generation is affordable (1.0 each, 0.75 left).

**The strips** (`anim_assemble.py`, from the saved responses; `assets/players/joe_v2/clip_*.png`, `clips.json`, `clips_preview.png`): 108 x 108 cells at x1.75 nearest, the hips on column 54, facing right, the lowest opaque row of every frame 107 (the death is grounded frame by frame, `ground: "frame"`: a clip-wide offset
left the kneeling frames four rows above the lying ones); the agreed head is pinned onto the frames where it fits (`pinned` in `clips.json`: 8 of 8 on the standing clips, 9 of 9 on `crouch_down` / `pack_kneel`, 7 of 7 on `hurt`, 2 of 6 on `crouch_walk`; 0 on the two back views, the crouch search and the death, where there is no face to pin or the head is bent or fallen);
the clips that came back nearly still were trimmed to the frames that move (`source_frames`, e.g. `hurt` drops frame 3). Each strip is checked cell by cell by `tests/hand_drawn_joe_test.gd` (boots on row 107, no frame cut by its cell, the upright body's middle within 3 px of the hip column), and that check is shown failing on a synthetic bad strip.

**Not run (kept for later, 0.75 generations left after round 53s spent 1 on the vault's backside landing, round 53r 1 on its squat landing, round 53q 2 on the vault and round 53o 2 on the stairs walks; 0.75 pays for NO clip (1.0 each), so a retry of either vault take - `vault_over` came back face up rather than dropping - waits for the owner's subscription too; the descent's landing TURN - side view, then the front three-quarter, then the S flight, the climb's inverse - needed none: it is built from the strips already here):** the hiding sprites (low priority, the owner), `full sprinting`, and every other character - Alex, Vivianne and Amina each need their own stored
character (0.25 generations when all eight stills are supplied, as for Joe) and their own clips (about 1 generation a clip): a subscription is the right way to do those, and the recipes in `joe_anims.py` are the starting point. **Steam's AI-content disclosure** still applies to everything generated and is the owner's decision before it ships.

## All four, made and in the game (rounds 69e and 70, 2026-12-28)

The owner bought Tier 1, said yes to Vivianne, then to Amina, Alex and Joe's missing moves. **175.75 generations spent, 1,824.25 of 2,000 left** (then; about 1,308 left after round 77, which bought the kick for all four: 4 generations, no retakes). Nothing is waiting for the service.
- **`tools/pixellab/cast_assemble.py`** builds everybody's strips from the saved, paid answers (`--check` in the gate). Vivianne's, Amina's and Alex's idles are still `tools/art/cast.py`'s, the same drawings as the stills that were sent; their walks and runs have their own `walk.json`.
- **What they hold** is `tools/pixellab/cast_grips.py`: `ARMS` is every clip with an arm in it (weapon up / the three blows / gun / torch / throw / shove / the turn / roll / listen / knock / hiding), which hand holds the thing and which way it points, frame by frame. The fist is FOUND on the drawing (skin that is not the face), so a new take needs no numbers. It goes into each person's `arms.json`; the thing itself is `assets/neighbours/held.png`, the same drawings the neighbours hold (a torch was added). Look at all of it: `python3 tools/pixellab/cast_grips.py alex out.png`.
- **In the engine**: `PlayerRig.play_as(sprite, drawn, template, seconds)` is the one way an armed move is played; `HandDrawnOverlay.carry(item)` puts the thing in the fist; `held_point` is where the torch's light comes from. A blow plays once in exactly the weapon's cooldown and hurries through its wind-up (`BLOW_EASE`), because the hit lands on the press.
- **Second takes** (`cast_order.py` `AGAIN`; which one is used: `INSTEAD` / `OTHER`): Vivianne seven, Amina's flinch, Alex's banister, torch run and listening. A frame or two dropped here and there (`cast_grips.py` `INSTEAD`).
- **Words that worked:** say what the ARM does ("bent at the elbow until the closed fist is held up beside the shoulder"), not where the fist is. "slashing" and "flinching from a blow" paint a white swipe. "hunched" does nothing; "bending forward at the waist with both forearms folded tight across the stomach" does. The walk is the template on their own skeleton (`STRIDE`), 3 generations each.
- **Made, not in the game:** `climb_down` (hand under hand; the balcony rope keeps its old look; Alex's has yellow hands and needs a retake first).
- **Not quite right:** Vivianne and Amina stand flat to a wall with their arms at their sides, where Joe and Alex spread their hands. Only Joe has a pained face on the hard landing.
- **Round 70b (the owner's look review): 1,721 of 2,000 left.** Every take of Amina's made again on longer legs (`cast.py` `legs: 1`: 15 of her 44 rows; Joe's are 12 of 46; the pictures sent for a take ARE the proportions of its answer, so a figure is made right before anything is ordered). The bats and the golf club in two hands
  (`hold2_*`, `swing_heavy_n` / `_n2`; `BOTH` in `cast_grips.py` = the front fist of the pair). The fall over the banister as a loose tumble (`TUMBLE`), carried on from the height the climb left the body (`anim_assemble.CARRIES_ON`). Alex's far sleeve a lighter brown (`cast.REPAINT`).
  Words that worked: "both closed fists pressed together the whole time, never apart"; "that arm completely still in every frame, only the other arm swinging"; "first ... then ..." for a blow. "over his head" puts one hand each side of the head.
- **Round 71, put away and taken out.** Four reaches each (`draw_back`, `draw_gun` with the near hand, `draw_blade` across the body, `draw_hip` = a pocket); 1,701 of 2,000 left. Amina and Alex raised the far arm for the gun; what worked: "first the elbow on the left of the picture pushing out backwards ... then that same arm pushed forward across the chest ..., the other arm never lifted". `assets/neighbours/stowed.png` is held.png's things whole and sheathed (`neighbours.py` `STOWED`, `ON_BACK`, `ON_HIP`); `assets/players/<who>_v2/wear.json` (built by `cast_assemble.py` `worn`) is where each sits on every frame
- **Round 72, the same in the tumbles and on the body.** No new takes: everybody's death already ends face down. A frame that is not upright cannot be measured from its top down, so `SPINES` in `cast_assemble.py` holds where the neck meets the back and the waist, read by eye. **A new take of a roll, a vault or a death needs its rows there read again.**
  of every upright strip, found from the drawing: the ONE place to move them. `_fits` is the rule (clear of the head, off the floor, against the body, no more than a short end sticking out) and the build fails without a place that keeps it; `wear_arm.png` is the near arm where it passes the hip, laid over the holster. A strip with no row there (lying, rolling, over the banister) shows neither. The engine: `HandDrawnOverlay.wear` / `_place_worn`, `player.gd` `_wear_tick` / `_reach` / `_reach_tick`. A new long or small weapon goes in `ON_BACK` or `ON_HIP`. The fire extinguisher has no drawing in the hand yet.
- Three jobs run at once on Tier 1, 16 to 45 s each. `SPENT` counts the others running beside it: read the balance.

## The order for all four (round 61; all of it made since, above)

Owner, 2026-12-25: "we'll have to go through pixel lab to get clear and clean animation sprites". Everything that pass needs is prepared, so it can start the day there is credit:

- **The three designs as eight stills each**: `docs/art_reference/cast_pixellab/<who>/char/input_<direction>.png` (the four turning on the spot: `cast_pixellab/turn.png`). They are the figures in the game (`tools/art/cast.py`) drawn on Joe's own approved turn, on his canvas,
  feet on the same row. With all eight supplied the service draws nothing and stores them as they are (0.25 of a generation each, as measured on Joe), so every take after that moves THEM.
- **`tools/pixellab/cast_order.py`** holds the whole order and sends nothing without `--go`: `plan` prints it, `store <who>` is step 1, `run <who> <take ...>` step 2 (one job at a time; a take whose answer is saved is never paid for twice; it uses the machinery that made Joe's).
  `--check` is in the gate: it fails when a still is not what the drawings make any more, or when a take names a thing or a place (what is named gets drawn).

| | Takes | |
|---|---|---|
| Vivianne, Amina, Alex | 22 each | what Joe already has, in his own words and views (Vivianne's add her hair swinging) |
| all four | 20 each | what nobody has: a weapon held (standing, walking, running), the heavy swing, the cut, the stab, the gun levelled / walking / running / fired, the torch (three), the throw, the shove, the lash, the roll, listening, knocking, the rope |
| all four | 3 each | three ways of hiding (low priority, the owner) |

**About 159 generations for one of everything, about 240 with retakes** (Joe needed about one in two again). A weapon is never drawn by the service: the take is a closed fist, and the game lays its own drawing in it, as it does for the neighbours (`assets/neighbours/held.png`).
**What a plan costs (READ off pixellab.ai, 2026-12-28; the plans only show in a rendered page, `/#checkout`):** Tier 1 $12 a month (10, 9.5, 9 in later months), 2,000 generations, images to 320 x 320; Tier 2 $24, 5,000, to 512 x 512, up to 10 jobs at once; Tier 3 $50, 10,000, 20 at once.
The API and commercial use are in all of them, and the user owns the output (never to train a model). A full refund, less fees, within 30 days if fewer than 50 generations are used. NOT stated: how many jobs at once on Tier 1, whether unused generations carry over. **Tier 1 was the recommendation: this order is about an eighth of its month.**

**After the takes come back** the road is Joe's: `anim_assemble.py` (the agreed head pinned, the on-model gate), then into `assets/players/<who>_v2/` over the hand-made strips of the same names. The game needs no change for the strips that exist; each new pose needs the template's animation name (or a pose the
player script asks for) and the fist's place in each frame.

## Next (mine, in the owner's order)

1. ~~The owner picks a base~~ DONE (seed 2 + seed 1's north); the rule-based fix pass is DONE (above), the owner may veto any fix. 2. Optionally feed the fixed S and N back
(up to 6 sprites can be given) as `direction_images` so the in-between views are redrawn to match, at 1 generation a run. 3. Store the final eight as stills
(`assets/players/joe_v2/turn/` once approved: S / N for balconies and stairs, SE / E for walking), the pelvis column fixed for the walk. 4. The owner chooses the walking
view (SE, E, or both: the game could play E walking and SE standing), then movement by the route below.

## Movement: the route (recommended to the owner 2026-12-07; RUN for the SE walk and run in round 53g — see the section above for what was measured)

1. **`POST /create-character-v3`, REFERENCE mode**: `reference_image` = the fixed SOUTH view (the model is trained around a south-facing input; the result is
   persisted as a stored character), `direction_images` = our other hand-fixed directions ("each is used exactly as drawn", v3 draws only what is left out),
   `view = side`, 64 x 64. Cost `ceil(w*h*8 / 65536)` = **1 generation** at 64 x 64.
2. **`POST /animate-character`** with that `character_id`; `directions` = all eight (or only the ones the game uses). Modes: `template` (skeleton-based from a
   template id, **1 generation per direction**; the spec's list starts angry, attack, attack-back / -left / -right, backflip, bark, breathing-idle, cross-punch,
   crouched-walking, ... and does not spell out the rest — walk / run to be confirmed); `skeleton-v3` (beta: the same templates on the character's OWN skeleton,
   "colours hold closer to the character", 2-4 generations and 2-3 min per direction); `v3` / `pixminimax` (custom `action_description`; `pixminimax` 64 x 64 at
   8 frames = 1 generation per direction).
3. **Colour.** The MCP tool guide (WEB) lists a `palette` / `target_palette` option (`{"colors": [Joe's 20 hex colours]}`) for the modes v3, pixminimax, skeleton-v3 and
   pro, but NOT for `template` mode. The standalone pixminimax call above needed none (every pixel came back on Joe's palette), so the first test of the character route
   should simply MEASURE it; if template mode drifts, snap the frames with our own palette snap (`joe_turnaround.snap`) or `/reduce-colors`.
4. Download the frames; our script crops, feet-aligns and sets the pelvis column; judge each NEXT TO the agreed Joe ("every frame is still redrawn, so small
   details can shift"). Stored characters live on Pixel Lab's side (the `/characters` endpoints list and export them): keep our own copy of every frame.

Cost against the trial: the character is 1; one template animation in all eight directions is about 8 (skeleton-v3 about 16-32); so the 34 left cover the
character plus a few animations, NOT the whole set for four characters (that is what a subscription is for). The first real animation shows the true price.

## Endpoints worth knowing for the animation step (SPEC; only `animate-pixminimax` has been run)

| Endpoint | What it does | Limits / cost |
| --- | --- | --- |
| `POST /animate-with-skeleton-v3` (beta) | A whole clip from ONE first frame plus a skeleton per frame (18 humanoid joints, x / y as 0-1 fractions) — we can SPECIFY the pose; `POST /estimate-skeleton` derives joints from an image | first frame up to 256 x 256; 3-15 frames; 3 frames = 2 generations, 8 = 3, 15 = 4; 2-3 min |
| `POST /animate-with-text-v3` | A clip from a first frame and a sentence | 4-16 frames; width x height x frames <= 524,288; the guide says 8 frames for a walk |
| `POST /animate-pixminimax` | Text animation, 4-40 frames | 64 x 64 at 8 frames = 1 generation |
| `POST /interpolation-v2` | The in-betweens of two keyframes ("walking forward" is its own example) | 14 in-betweens when the longer side <= 64 px; 10 generations (about $0.08); a failed job costs nothing |
| `POST /reduce-colors` | Snaps SEVERAL frames onto ONE shared palette (`palette_image` = the game's colours) | total <= 512 x 512 px of frames |
| `POST /rotate` | The older single-direction rotate (sync, 16-128 px, from / to direction and view) | not used: v3 does all eight and keeps our sprites fixed |
| `/resize`, `/correct-pixelart`, `/unzoom`, `/remove-background` | Clean-up | resize 16-200 px, 1 generation |
| `POST /create-character-v3`, `POST /animate-character` | THE ROUTE FOR MOVEMENT (the section above) | see above |

## Honest notes

- Joe is **18 x 46 px**; the models want 16-128 px canvases, so he sits on one shared canvas at native scale and what comes back is cropped and feet-aligned by
  our own script. Style drift is the risk for the ANIMATIONS (the turn kept his palette exactly); judge every candidate NEXT TO the agreed Joe.
- **Steam's AI-content disclosure** applies to anything generated and kept — the owner decides before it ships.
- WEB, ToS "Last Updated 2026-10-30": the user owns the outputs and may use them commercially; no training other models on them; programmatic use only
  through the official API. The ToS also points at an Open RAIL-M licence (text unread).
- The owner's context rules hold for anything it draws (`CLAUDE.md` "Context"): no flat drawings, British English, no authority / cause.
- Not known: plan names and prices; the other directions' walks and runs (the walk and run are SOUTH-EAST only; the engine flips it for left; the back and back-three-quarter views exist only as the WALKING clips `walk_up` / `walk_up_diag`, round 53h); `skeleton-v3`'s
  `motion_adjustments`; how `full sprinting` looks; whether a subscription changes the quality. The `animate-character` response shape and the `walking` / `running` templates are now measured (the section above).

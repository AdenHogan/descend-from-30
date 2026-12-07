# Pixel Lab (AI pixel-art service) — connected; Joe's 360 turn run; what is next

**STATUS 2026-12-07: CONNECTED and USED.** The owner's order of work: (1) a full **360 turn** of the first player character — the BACK matters (moving
towards balconies and staircases for transitions), the sides are what he moves along; (2) ONLY THEN movement animations built from the turned model
("no rotate means no sprite to actually move"). The hand-made walk frames 1-3 are **set aside** by the owner ("forget the work you previously did"):
`tools/art/joe_walk_frames.json` stays on disk, unused.
**Since then:** the owner PICKED the turn (seed 2 for every direction, with seed 1's NORTH) and asked to SEE movement from the SE view and from the E
profile, worried the profile would look bland: both were generated, one generation each ("Movement quick look" below). **Then (round 53g) a complete SE walk and an SE run
were made on a stored character and wired into the game as Joe's default walk and run** ("Joe's walk and run on the stored character" below). Trial balance: **31.75 of 40
generations left**.

SPEC = read from Pixel Lab's own public files on 2026-12-07 (`https://api.pixellab.ai/v2/openapi.json`, 149 paths, version "dev"; `/v2/llms.txt`);
MEASURED = seen in a real call that day; WEB = their web pages through a fetch agent, not re-checked. Plan names and prices are NOT known (their pricing
page returned 404): the owner is on the FREE trial (40 generations, $0 credit) and will subscribe if the results are good.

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
- Not known: plan names and prices; the other directions' walks and runs (only SOUTH-EAST was animated: the engine flips it for left, and the back / front views are for balconies and stairs); `skeleton-v3`'s
  `motion_adjustments`; how `full sprinting` looks; whether a subscription changes the quality. The `animate-character` response shape and the `walking` / `running` templates are now measured (the section above).

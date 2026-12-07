# Pixel Lab (AI pixel-art service) — connected; Joe's 360 turn run; what is next

**STATUS 2026-12-07: CONNECTED and USED.** The owner's order of work: (1) a full **360 turn** of the first player character — the BACK matters (moving
towards balconies and staircases for transitions), the sides are what he moves along; (2) ONLY THEN movement animations built from the turned model
("no rotate means no sprite to actually move"). The hand-made walk frames 1-3 are **set aside** by the owner ("forget the work you previously did"):
`tools/art/joe_walk_frames.json` stays on disk, unused.
**Since then:** the owner PICKED the turn (seed 2 for every direction, with seed 1's NORTH) and asked to SEE movement from the SE view and from the E
profile, worried the profile would look bland: both were generated, one generation each ("Movement quick look" below). Trial balance: **34 of 40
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

## Next (mine, in the owner's order)

1. ~~The owner picks a base~~ DONE (seed 2 + seed 1's north); the rule-based fix pass is DONE (above), the owner may veto any fix. 2. Optionally feed the fixed S and N back
(up to 6 sprites can be given) as `direction_images` so the in-between views are redrawn to match, at 1 generation a run. 3. Store the final eight as stills
(`assets/players/joe_v2/turn/` once approved: S / N for balconies and stairs, SE / E for walking), the pelvis column fixed for the walk. 4. The owner chooses the walking
view (SE, E, or both: the game could play E walking and SE standing), then movement by the route below.

## Movement: the route (SPEC, untested — recommended to the owner 2026-12-07, after the turn is accepted)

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
- Not known: plan names and prices; the `animate-character` response shape and how the `walking` template looks (the standalone pixminimax response is measured above);
  the MCP tool guide (`/mcp/docs`) was read for the animation modes only.

# Handoff — read this first in a new session

**One page. REWRITE it at the end of each session (never append — the log is `docs/STATUS_LOG.md`).** Written 2026-12-04, after round 50q.

## Where things stand

- `main` holds everything (last code commit when this was written: see `git log -3`). Last round: **50q** (2026-12-04) — the stair chaser no longer blinks out while you are still on screen: it keeps walking at the stairwell through the pan (`grep -n "Round 50q" docs/STATUS_LOG.md`). Before it **50p** — the logo's black outline became an ink splat, level 2 of three (`grep -n "Round 50p" docs/STATUS_LOG.md`), **50o** — the plain ring a little thicker, and **50n** — the exit noise and loose code. Before that, **50m**: dead bodies keep their size on re-entry, the flyer and the spit glob smaller, a chaser reaches you 4-8 s after the stairs, the logo's black outline, the title's two drips, Joe's coat beside the left sleeve (`grep -n "Round 50m" docs/STATUS_LOG.md`).
- **Gate:** round 50q (the stair chaser's last steps: `enemy_zombie_standard.gd`, one line of `stairwell.gd`, a test, a capture step) ran import, the 17 art / audit checks and 17 suites (`banister building_floors enemy_* flat_follow floor_adopt revisit run_arc softlock stair_* transition*`): `---- 17 suites, 0 bad ----`, exit 0, no leak line - see its log entry. Round 50p (the logo) ran the art / audit checks and `title opening profile_ui bookends` (4 suites, 0 bad). The FULL `SUITE_TIMEOUT=900 tools/run_all_tests.sh` last ran on the final tree of round 50n: import, the art / audit checks, `---- 92 suites, 0 bad ----`, exit 0, and no suite log ends with a leak line (68 of the 92 did before). Not run since: the other 75 suites after 50q's change (the shared core is not in its diff), the `tools/*.tscn` scenes outside the gate (bot runs, captures, the economy / balance / audit reports) and anything on real audio hardware.
- **Exit noise is now a gate failure** (CLAUDE.md Robustness rule 8): a suite that ends with `ObjectDB instances leaked at exit` / `N resources still in use at exit` is reported `NOISE`. Before round 50n 68 of the 92 suites did. `godot --headless --verbose res://tests/x.tscn` names what leaked.
- `CLAUDE.md` is rules + pointers only. The log is `docs/STATUS_LOG.md`: **grep it, never read it whole.**

## The player art in one screen

| What | State |
|---|---|
| All four characters | back on the ORIGINAL TEMPLATE sprite (`PlayerRig.use_character_art = false`; the four procedural rigs stay on disk, `player_rig_test` switches them on) |
| Joe, idle | hand-drawn sheet (`assets/players/joe_v2/idle.png`, 8 frames, x1.75) plays as an overlay (`scripts/hand_drawn_overlay.gd`) whenever the template's current animation name has a strip. Owner: "the idle actually looks really good". Round 50m: the near-black column down the coat's edge beside the picture-right sleeve is now the coat's own shade (12 cells, `joe_clean.COAT_BESIDE_SLEEVE`) |
| Joe, walk | being HAND-MADE: `tools/art/joe_walk_frames.json` = `{orig, f1, f2}`, frames 1 and 2 accepted. **Next: frame 3 (the passing pose), then 4**; frames 5-8 mirror 1-4 (the template's walk is 4 distinct poses). NOT wired into the game. The GENERATED walk (v1-v7, rejected seven times) was deleted in round 50n (`tools/art/joe_walk.py` and `assets/players/joe_v2/walk*`; they are in git history) |
| Joe's parts rig | `tools/art/joe_rig.py`: 17 numbered parts, sheet `docs/art_reference/joe_rig_parts.png`, `python3 tools/art/joe_rig.py frame out.png "7:2,0 8:2,0" [hidden parts]`. The owner gives notes as part numbers ("move 4 two pixels right"). `docs/JOE_SPRITE.md` |
| Run, crouch, swings, hurt, death; Vivianne, Alex, Amina | NOT started: one animation at a time, Joe first, then the other three |

**To wire the walk once it is finished:** write the 8 frames as `assets/players/joe_v2/walk.png` (108 px cells, `joe_sheet.py`), add the strip in `HandDrawnOverlay.joe_frames()` under the template's walk animation name (see the walk check in `tests/hand_drawn_joe_test.gd`; the template's walk runs at about 6 fps in the scene — re-measure), and update that test (it asserts ONLY idle is drawn and that a walk hides the overlay).

## How the owner works on a frame (learned the hard way)

- Notes arrive in pixels or as a circled screenshot. **A circled region is the truth.** "Left / right" is ambiguous — the picture's, or Joe's own seen from behind ("your other left"). When unsure, ask or follow the circle; never guess. (Round 50m read "that left arm" as Joe's own left = the PICTURE's right one, rig part 9, "blue 9"; if the owner meant the other arm, say so and look at that side's edge before editing.)
- "Move the arm" = move the WHOLE arm + hand as one unclipped piece. Never remove a pixel the owner did not ask to remove ("why have you made half of the hand disappear").
- Frame 1 stays close to the agreed Joe; the belt, seat and crotch are agreed — the lower body must not drift from the torso ("it looks like a magic trick to cut the man in half"). Never redraw the agreed asset.
- Always show a candidate NEXT TO the base Joe. Check each change against the owner's note and the reference, not against the previous go.
- Why not generated: it failed on straight knees, legs driven by the opposite side's motion, and the pelvis row overwritten by the hem. Hand-editing from the owner's notes against the template's walk works.

## The owner's direction (their words, condensed)

- Animations "piecemeal, one by one, Joe first"; "this should not be a code-made situation… we want sprite sheets that run their sprite animation, so we can meticulously check what does and doesn't work."
- Furniture must have physical shape, weight, shadow and depth; stealth, hiding, noise and lighting are one system; hiding places reusable as cover later; prompts never overwhelming.
- Rooms "storied and authored like this was a place someone lived in"; nothing placed "without reason".
- Use the strong model for "the complicated stuff and art stuff with a fresh pair of eyes", fixing bugs met on the way.
- The title: "the enemies look pretty fantastic on that title screen now"; the logo wants to "pop" (the black outline); the drips are "just to see how it looks".

## Waiting on the owner (do not decide these)

1. **Frame 3 notes** (then 4), and the walk's foot timing.
2. **Enemies "still aren't scary enough"** (title-screen screenshot). The size half was a bug (the title used old 62 px art) and is fixed. For the rest: **change the look first, or the attacks?** Not answered.
3. **Round 50m / 50p try-outs, judged by them in the game:** the logo's black outline, now an INK SPLAT (round 50p, `tools/art/logo_splat.py`: a solid blot under the hand whose weight swings from a keyline to fat lobes, with a few spills and flicked drops; the owner's reference was the Left 4 Dead logo's blot, "a little more care", "that's really good" — they named no number, so I adopted **level 2 of three**. Too small or too much: `LEVEL = 'uneven'` (1, still an outline) or `'big'` (3, a big blot) in `logo_splat.py`, then `python3 tools/art/logo.py`, `godot --headless --import`; both pass the gate's check. On the title's near-black wall it is quiet by design; it shows over the opening's sky, on the light logo, the mark and the icon) and the title's drips (`TitleDrips.ENABLED = false` in `scripts/title_drips.gd` takes them off; they were shown as a GIF from engine captures); Joe's arm (12 pixels — if the dark still reads too much, the next step is the sleeve's own colour); the stair follower's 4-8 s window and its moan (first guesses, unheard — `WorldState.STAIR_FOLLOW_MIN/MAX_DELAY`), and, since round 50q, its last steps at the stairwell while you go down (it keeps walking, then fades: `enemy_zombie_standard.FOLLOW_RUN_FADE` 0.25 s; seen in captures only).
4. **Round 50n:** 16 small public helpers with no caller anywhere were kept on purpose (listed in the round 50n log entry — `settings_manager.reset_action` / `actions_using`, `world_state.save_exists` …); say if they should go.
5. Carried over from the 2026-11-12 handoff, **not re-checked since**: rooms with nowhere to hide (a hide piece in living room 100 %, bathroom 60 %, bedroom 40 %, study 10 %, dining room 0 %, kitchen 0 %; reliable doorways need a planner rule that re-lays every room); the baked story rooms (breach, burnt, the dead, tutorial flats, the gun-cabinet lodge) are one picture with nothing to hide behind; the balance package A-F (`BALANCE_AUDIT_2026-11-04.md`); ambush from hiding; the furniture / module-width eyeball pass; a wetroom with no basin (7-12 of 40 plans).

## Owed (small, mine)

- A test that hiding beside the FRONT door can never touch the flat's exit trigger (~4 px of margin).
- Re-laid bodies: a recorded kill is only `standard` or `big`, so a crawler's / spitter's / flyer's body comes back as the standard husk, and no body keeps its facing (`scripts/corpse_sprite.gd`). Worth a record field if the owner notices.
- Joe at x1.75, the title's monsters, the drips and the splat outline have been judged from captures only; nothing in 49s / 49t (shade, torch, darkness) has been seen on a real monitor; no bot sweep since the descent ramp; night difficulty without a torch is unmeasured.
- The `tools/*.tscn` scenes (bot runs, captures, reports) are outside the gate and were not checked for exit noise (they share `Game`'s exit fix, so they should be quiet).
- The OPEN rows in `docs/BUG_LEDGER.md`.

## Gotchas

- **Stale display scales are a bug class.** The monsters are 116 px cells at scene scale 1; a hard-coded x2 / x3 left from the old small art made the bodies (x3), the spit glob (x2) and — as art, not code — the flyer too big. When art is regenerated at a new cell size, grep the scripts that show it for `scale = Vector2(`. Bodies are laid ONLY by `CorpseSprite.lay` (`corpse_scale_test` fails a builder that hard-codes a scale).
- **A coroutine still pending at quit, or when its node is freed, leaks its stack in Godot 4.6** (round 50n): a delayed free / game-over is `create_timer(t).timeout.connect(method)`, never `await …timeout`; `room._after_modules_ready` splits its frame wait the same way (its tail is `_build_modules_after_frame`). A test `await`s every coroutine it calls (an un-awaited test function runs none of its checks — `gun_combat_test` did this for two checks) and waits a PROCESS frame, not only physics frames, before freeing a flat.
- `S.native(...)` (`joe_sheet`) needs `J.use_palette('portrait')` first, or it renders in the REFERENCE palette.
- A pixel a part must own on a cell another part also uses is an EXTRA in `joe_rig.py`, never an edit of the base grid (the base must stay the agreed Joe — the sheet asserts it). A recolour of the agreed Joe goes in `joe_clean.py` (asserted before it recolours), then regenerate: `joe_sheet.write_all('portrait')`, the `docs/art_reference` exports, `joe_rig.sheet(...)`, and the same cells in `joe_walk_frames.json`.
- The logo: `python3 tools/art/logo.py` regenerates `assets/logo` + `docs/logo` incl. `logo_drips.json` (about a minute); `--check` is in the gate. The black underlay (`tools/art/logo_splat.py`) is NOT in `info['core']` (the layout reads the red print only) — keep it that way; `SEED` and `PAD` are part of its drawing (change one and it is a different splat), `LEVEL` is the one-word switch, and the keyline floor (`FLOOR` / `KEEP`) is enforced by the drawing and measured by `check_outline`.
- Animation captures: `XDG_DATA_HOME=... xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 30 res://tools/scene_capture.tscn -- --out=DIR --steps="scene:res://scenes/title_screen.tscn,w:3,rec:270:2"` (exact simulated time; `--headless` hangs on `frame_post_draw`).
- Capture steps for a chase: `chaser:<dx>[:clear]` in `tools/scene_capture.gd` puts a standard enemy `dx` WORLD px from the player, already chasing (`:clear` removes the floor's other enemies first), then `a:move_up` takes the stairs (stairs are `move_up`, NOT `interact`). **Two captures of the same sequence are not pixel-identical** (the building's light flicker moves a few thousand pixels a frame): compare a before / after with a threshold (summed RGB difference > 30), never `==`.
- **A Tween made with `create_tween()` halts while its node is out of the tree.** Anything that parks a node on the tree root and animates it (the stair chaser's last steps, `enemy_zombie_standard._start_follow_run`) must end that animation on the node's `tree_exiting` as well as at its natural end, or the node is left half-way and visible.
- A test that checks the procedural rig's geometry must require `PlayerRig.use_character_art` (`balcony_test` found out).
- Older, still true as far as known: a flat's root is a Node2D at (-1, -1) though `room.gd` says `extends Node` (tests read `global_position`); `[interact]` is polled twice a frame, so make an `Input.action_press` in a process frame and `InteractArbiter.claim()` spends a press; `GradientTexture2D.get_image()` is empty until rendered; a "this bad thing is refused" test must assert the REASON.
- Fresh container: `python3 -m pip install --break-system-packages --ignore-installed pillow fonttools shapely scipy scikit-image` before any art check; `tools/art/corridor_decals.py` deletes the decals' `.import` files (restore with `git checkout`); run godot with its own `XDG_DATA_HOME`; one godot at a time; `SUITE_TIMEOUT=900` for the full gate; a background gate's `EXIT n` line (not the wrapper's own exit code) is the result.
- A parse error in a test or probe script makes its scene load but never `quit()` — it "hangs" until the timeout; check for one before blaming the engine. A probe that filters output with `grep` can hide the very `SCRIPT ERROR` that explains a "clean" result (round 50n's first timer probes were invalid for exactly that reason).

## How the owner wants reports

Short. British English. Say which suites ran and which did not. No mention of the backup branch. Commit and push to `main` at each finished piece.

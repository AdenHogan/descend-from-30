# Handoff — read this first in a new session

**One page. REWRITE it at the end of each session (never append — the log is `docs/STATUS_LOG.md`).** Written 2026-12-03, after round 50l.

## Where things stand

- `main` holds everything (last code / art commit when this was written: `478535c5`). Last round: **50l** (2026-12-03) — every character back on the template sprite, Joe's hand-drawn idle plays over it, Joe's walk is being made BY HAND frame by frame; `grep -n "Round 50l" docs/STATUS_LOG.md`.
- **Full gate: 91 suites, 0 bad, exit 0** (`SUITE_TIMEOUT=900 tools/run_all_tests.sh`, started on `a88c58c7`; the last commit changed only the rig tool, its sheet and a doc, which no suite reads — not re-run on it). Read the gate's `EXIT n` line in its log: a background wrapper's own exit code is just its last command.
- `CLAUDE.md` is rules + pointers only. The log is `docs/STATUS_LOG.md`: **grep it, never read it whole.**

## The player art in one screen

| What | State |
|---|---|
| All four characters | back on the ORIGINAL TEMPLATE sprite (`PlayerRig.use_character_art = false`; the four procedural rigs stay on disk, `player_rig_test` switches them on) |
| Joe, idle | hand-drawn sheet (`assets/players/joe_v2/idle.png`, 8 frames, x1.75) plays as an overlay (`scripts/hand_drawn_overlay.gd`) whenever the template's current animation name has a strip. Owner: "the idle actually looks really good" |
| Joe, walk | being HAND-MADE: `tools/art/joe_walk_frames.json` = `{orig, f1, f2}`, frames 1 and 2 accepted. **Next: frame 3 (the passing pose), then 4**; frames 5-8 mirror 1-4 (the template's walk is 4 distinct poses). NOT wired into the game. The GENERATED walk (`joe_walk.py`, v1-v7) was rejected seven times; its files `assets/players/joe_v2/walk*.png / .gif / .json` are unreferenced leftovers |
| Joe's parts rig | `tools/art/joe_rig.py`: 17 numbered parts, sheet `docs/art_reference/joe_rig_parts.png`, `python3 tools/art/joe_rig.py frame out.png "7:2,0 8:2,0" [hidden parts]`. The owner gives notes as part numbers ("move 4 two pixels right"). `docs/JOE_SPRITE.md` |
| Run, crouch, swings, hurt, death; Vivianne, Alex, Amina | NOT started: one animation at a time, Joe first, then the other three |

**To wire the walk once it is finished:** write the 8 frames as `assets/players/joe_v2/walk.png` (108 px cells, `joe_sheet.py`), add the strip in `HandDrawnOverlay.joe_frames()` under the template's walk animation name (see the walk check in `tests/hand_drawn_joe_test.gd`; the template's walk runs at about 6 fps in the scene — re-measure), and update that test (it asserts ONLY idle is drawn and that a walk hides the overlay).

## How the owner works on a frame (learned the hard way)

- Notes arrive in pixels or as a circled screenshot. **A circled region is the truth.** "Left / right" is ambiguous — the picture's, or Joe's own seen from behind ("your other left"). When unsure, ask or follow the circle; never guess.
- "Move the arm" = move the WHOLE arm + hand as one unclipped piece. Never remove a pixel the owner did not ask to remove ("why have you made half of the hand disappear").
- Frame 1 stays close to the agreed Joe; the belt, seat and crotch are agreed — the lower body must not drift from the torso ("it looks like a magic trick to cut the man in half"). Never redraw the agreed asset.
- Always show a candidate NEXT TO the base Joe. Check each change against the owner's note and the reference, not against the previous go.
- Why not generated: it failed on straight knees, legs driven by the opposite side's motion, and the pelvis row overwritten by the hem. Hand-editing from the owner's notes against the template's walk works.

## The owner's direction (their words, condensed)

- Animations "piecemeal, one by one, Joe first"; "this should not be a code-made situation… we want sprite sheets that run their sprite animation, so we can meticulously check what does and doesn't work."
- Furniture must have physical shape, weight, shadow and depth; stealth, hiding, noise and lighting are one system; hiding places reusable as cover later; prompts never overwhelming.
- Rooms "storied and authored like this was a place someone lived in"; nothing placed "without reason".
- Use the strong model for "the complicated stuff and art stuff with a fresh pair of eyes", fixing bugs met on the way.

## Waiting on the owner (do not decide these)

1. **Frame 3 notes** (then 4), and the walk's foot timing.
2. **Enemies "still aren't scary enough"** (title-screen screenshot). The size half was a bug (the title used old 62 px art) and is fixed. For the rest: **change the look first, or the attacks?** Not answered.
3. Carried over from the 2026-11-12 handoff, **not re-checked since**: rooms with nowhere to hide (a hide piece in living room 100 %, bathroom 60 %, bedroom 40 %, study 10 %, dining room 0 %, kitchen 0 %; reliable doorways need a planner rule that re-lays every room); the baked story rooms (breach, burnt, the dead, tutorial flats, the gun-cabinet lodge) are one picture with nothing to hide behind; the balance package A-F (`BALANCE_AUDIT_2026-11-04.md`); ambush from hiding; the furniture / module-width eyeball pass; a wetroom with no basin (7-12 of 40 plans).

## Owed (small, mine)

- A test that hiding beside the FRONT door can never touch the flat's exit trigger (~4 px of margin).
- Joe at x1.75 and the title's monsters have been judged from captures only; nothing in 49s / 49t (shade, torch, darkness) has been seen on a real monitor; no bot sweep since the descent ramp; night difficulty without a torch is unmeasured.
- The OPEN rows in `docs/BUG_LEDGER.md`.

## Gotchas

- `S.native(...)` (`joe_sheet`) needs `J.use_palette('portrait')` first, or it renders in the REFERENCE palette.
- A pixel a part must own on a cell another part also uses is an EXTRA in `joe_rig.py`, never an edit of the base grid (the base must stay the agreed Joe — the sheet asserts it).
- A test that checks the procedural rig's geometry must require `PlayerRig.use_character_art` (`balcony_test` found out).
- Older, still true as far as known: a flat's root is a Node2D at (-1, -1) though `room.gd` says `extends Node` (tests read `global_position`); `[interact]` is polled twice a frame, so make an `Input.action_press` in a process frame and `InteractArbiter.claim()` spends a press; `GradientTexture2D.get_image()` is empty until rendered; a "this bad thing is refused" test must assert the REASON.
- Fresh container: `python3 -m pip install --break-system-packages --ignore-installed pillow fonttools shapely scipy scikit-image` before any art check; `tools/art/corridor_decals.py` deletes the decals' `.import` files (restore with `git checkout`); run godot with its own `XDG_DATA_HOME`; one godot at a time; `SUITE_TIMEOUT=900` for the full gate.

## How the owner wants reports

Short. British English. Say which suites ran and which did not. No mention of the backup branch. Commit and push to `main` at each finished piece.

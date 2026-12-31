# DF30 — Floor 30 Tutorial (scripted, first run only)

> **Status: agreed design (owner spec, this session).** Supersedes the loose
> "Tutorial Flow" in GAME_DESIGN_DOC.md. Placeholder dialogue text is
> written by code for now; the owner rewrites the final lines later.

## Principles
- **Diegetic + guided (1C):** the player is gently herded, not free to skip.
  Control teaching is blood-text on the walls (see `blood_text.gd`); story
  beats and nudges are **player dialogue prompts** (first-person one-liners).
- **Deterministic, not RNG:** tutorial combat is hand-tuned so the pacing
  always lands (fixed hit counts, fixed durability). No luck in the tutorial.
- First run only (`WorldState.is_first_run`). From run 2 Floor 30 is normal.

## Round 67: what a first playtest changed (BUILT; seen in engine captures, unplayed) - READ THIS FIRST
Owner, after Jenny played (new to games, reads slowly): the instructions were not easy or quick to read, nor intuitive; lines went away before she had read them; she did not know what to do after the first shove, that F
switches, or that the weapon had to be searched for. Where the sections below differ, this one is right.

- **Two voices, two places.** What the CHARACTER says is in the bubble and holds no instructions. What the PLAYER should do now is on **the card** (`scripts/tutorial_card.gd`): top centre, one job at a time, the buttons drawn as
  they look, a short title, one line of why. A tick when it is done. An arrow points at the place, or at the edge of the screen it is past; the switch cards also put a ring round the COMBAT / SCAVENGE chip.
- **The card never keeps its own idea of progress.** Every frame it asks the place the player is in (group `tutorial_guide`, `tutorial_task()` in `hallway.gd` and `room.gd`) what is true now. A new job = a row in `TASKS` + a case there.
- **Every line in the tutorial waits for a press** (`TutorialManager.say`): the game stops, "Click / Press [A] / Tap to continue". They queue, never repeat back to back, never come up over the menu, and cannot be thrown away in
  the first 0.35 s (`min_read_ms`). Esc puts a line away. Outside the tutorial `say` is still a passing line.
- **The words follow the device in use** (keyboard + mouse, pad, touch), at once, on the card, the bubble and the wall. Bindings are live. PlayStation pads get their shapes.
- **3003, step by step:** shove (only a shove answers) > switch to scavenge (only the switch answers) > she hangs back 10 s, or until a spot has been searched; the spots glow from across the flat, the arrow goes from one to the next >
  the club > switch to combat > swing > the backpack > patch up (bandages put in hand; waits until it is done) > her key > out.
- **She cannot kill a learner.** Caught while searching: one blow, only while better than Injured, then the shove is taught again. Her blows stop costing health once Wounded (`tutorial_mercy`). First run, 3003 only.
- **The wall:** two short words and a boxed key over each door, lower than before, none touching (`tutorial_guide_test` measures them).
- **Test:** `tests/tutorial_guide_test.tscn` walks all of it with real key events.

## Player dialogue prompts (new system)
A small first-person speech line shown briefly (own UI, not the wall text).
`HUD.show_dialogue(text)` / driven by the tutorial state machine. Placeholder
lines below in «guillemets» are temporary.

> **Editing the dialogue:** every tutorial line lives in ONE place — the
> `LINES` dictionary at the top of `scripts/tutorial_manager.gd`. Rewrite the
> string values freely (keep the keys); nothing else needs touching. Keys are
> grouped by beat: `opener_*`, `3003_*`, `3002_entry`, `3004_hint`,
> `hall_*`, `stairs_*`.

## Opener (cold open — EVERY run, not just the first)
Gated by `WorldState.opener_seen` (reset by `new_game()` / `advance_run()` / F7, and SAVED, so
Continue never replays it). New Game fades the menu to black first, so the cold open starts
from black with no hard cut.
1. **Black screens** (`scripts/intro_overlay.gd`), each its OWN screen, over ONE bloody
   handprint that stays put through the title and the time card (owner's call):
   a. **Title** — «DESCEND FROM 30» in gory red, on its own (run 1 only).
   b. **Time card** — the big time-of-day word in its own colour (MORNING gold / AFTERNOON
      orange / NIGHT blue — the Transition time-card look the owner preferred) drifting up,
      with the character's name and the time subtitle under it.
   c. **The line** — on CLEAN black (the handprint fades out WITH the time card — owner: the red
      was overwhelming behind the text): the CHARACTER'S OWN cue (round 37 — Joe's banging, Alex's far
      scream, Vivianne's meow, Amina's growling stomach), then their line + [any key], then the black
      lifts on the hallway. **Joe is always the tutorial's character** (docs/CHARACTER_STORIES.md).
   A key during (a)/(b) hurries that screen to its fade (never skips it). Waits while a
   Transition still covers the screen. Runs 2/3 open on (b) — the death/escape end card hands
   straight to it (`Transition.to_run_start`), no separate time card.
2. **Visible lockout** (`hallway.start_opener_lockout()`) — only for the characters who ARE locked out
   (Joe, Amina; round 37): the player — on screen, not black — steps up and bangs on their own door 3001
   (`player.knock_door`), gets no answer, and says their lockout lines (`hallway.opener_config()`): Joe in
   the tutorial = remember the 3003 spare key; Joe without it = «no time for a spare key»; a later run =
   locked out + a nod to how the previous character's story ended. Alex and Vivianne aren't locked out:
   one line as they set off. Every run then begins its personal quest (banner + journal), docs/CHARACTER_STORIES.md.
Any key / mouse click advances every beat. SFX are placeholder impacts. See
THREE_RUN_ARC.md → "Run bookends" for the matching END card.

## Wall text (blood scrawl) — rules
- (Round 67: over the doors at y 283-287, two lines each, see the top of this page.) ONE `BloodText` node per hint, never across a door, never at the ceiling
  (locked by `run_bookends_test` and `tutorial_guide_test`). Current six: Move (3001↔elevator), Run (3002↔3001), Enter
  (3003↔3002), Listen (3004↔3003), Strike/Stance (3005↔3004), Rest (stairwell↔3005).
- Keys are LIVE: write `{action}` (e.g. `[{sprint}]`, `{move}`) and the wall shows the player's
  CURRENT binding (shortest label: `A`, `RMB`) — a rebound key never leaves the wall lying.
- Drawn SUPERSAMPLED with a thin outline so it's crisp at the ~2.75× game zoom (it used to be
  rasterised tiny then blown up — "hear" read "hoar").
- Prompt hints follow the same rule: any-key prompts say `[continue]`; teaching prompts name
  the real key (`TutorialManager.key(action)` → "Right-click", "Space").

## Stairwell gating + herding (1C)
(Simplified from the earlier 4-stage gate — this is what's built.) The Floor 30 down-stairwell
is HARD-blocked only until the 3003 spare key is in hand (`TutorialManager.stair_stage()`):
1. **"key"** — 3003 neighbour still up → «3003 isn't downstairs, I need the spare key» and
   herd the player to **3003's door**.
2. **"open"** — key in hand: the player MAY descend at any time. Descending is a ONE-WAY
   choice (end the tutorial early / leave apartments unsearched), so the first use of the
   stairs says «stairs_choice» and a second use within 4s commits (the descent is the
   seamless stair pan to 29, like any floor). On the first run 29 → 30 is refused
   («no_return»).

## 3003 — the scripted first apartment
Layout: living room / kitchen / bedroom (real anchored modules). This
apartment teaches, in order: **push (defence) → search → weapon → combat →
healing**. The whole sequence is a scripted state machine with gameplay
pauses at each teaching beat (`get_tree().paused` + a dialogue prompt).

1. **Enter.** The neighbour is a **BODY ON THE FLOOR** — one of the flat's dead (the same lying-body rig as the other flats' risers,
   `enemy_zombie_standard.start_riser`, flagged `riser_scripted` so it never wakes on its own) — a little way in from the back wall
   (`room.TUT_BODY_INSET`, clear of the camera edge + the HUD portrait), head toward the room. **Scavenge nodes are hidden.**
2. **The wake-up scene (owner round 36c — "an unstoppable moment where the player is locked in place for their dialogue and the
   animation of the enemy getting up").** Within `TUT_WAKE_RANGE` (135 px) of the body the scene (`room._tut_wake_scene`, step `WAKE`)
   takes over: the player is HELD (`player.hold_for_scene` — rooted, facing her, camera eased to the midpoint so both are in frame),
   a still beat; she twitches (1.6 s) and rises stiffly (2.8 s — `TUTORIAL_TWITCH_TIME` / `TUTORIAL_RISE_TIME`, slower than the
   ordinary riser so it can be WATCHED), and as she rises the player says her name again, «Mrs Delacroix?» (`3003_name`) — the
   scene's ONLY new line (the existing curiosity line «Mrs Delacroix…? you okay back there?» still plays on the way in, at ~200 px);
   then the player is handed back and she closes in at normal pace. Every exit hands the player back (the neighbour
   dying / vanishing, the room leaving the tree, a 9 s timeout forces her up). A neighbour who was already up when you left earlier is
   stood at the back, frozen, and uses the old curiosity beat. Locked by `tutorial_test._test_3003_wake_scene`.
3. **The lunge.** The beat fires the instant she reaches attack range
   (30px — tight, so the taught push always connects) → scripted bite →
   **gameplay PAUSES** → prompt to **PUSH** («It's on me — shove it back!»).
   Push before any weapon exists (the defensive fallback).
4. **Player pushes.** Real knockback + a **double-length stagger** (~5s,
   twice a normal push) so the player can turn and start searching.
5. **Gameplay PAUSES** for dialogue «I need something to fight back with —
   search the room!». This turns the player toward scavenging.
6. **The three scavenge nodes reveal**, laid out **along the retreat path**
   (back → entrance), searched under pressure in this order:
   - Node 1 (met first, nearest the encounter) → **junk** (spikes panic —
     a wasted search as she nears).
   - Node 2 (mid-apartment) → **health item** (bandages / first aid).
   - Node 3 (nearest the entrance) → **golf club**, already **low
     durability**.
7. **Timed slow shamble.** After the stagger she pursues at a slow shamble
   (~35 px/s vs the normal 40), moaning as she closes — paced against three
   3s searches + walking + a little player thinking time (~17s), so she is
   **almost on the player seconds before the golf club comes up**.
8. **Gameplay PAUSES** for dialogue «Swing until it goes down.» →
   **scripted combat, NO RNG:** the 3003 zombie dies in **exactly 2 golf-club
   hits** (no knockdown/instakill rolls). 2 hits spends 2 of the club's uses.
9. **On death the zombie yields the key to 3002.** Now holding a low-durability
   club, dialogue prompts the player to **heal**: «I'm hurt — patch myself up
   with those bandages.» (introduces the heal/consumable flow).
   **Under the packless rule (real New Game; docs/BACKPACK.md) a step comes first:** the player has only 2
   pockets (club + bandages — the panicked-search node is an empty search), so the key can't be taken:
   pause «my hands are full… there's a backpack by the door» → the backpack by 3003's entrance pulses → taking
   it opens the inventory (pause «That's better…», hinting the pack key / quick wheel) → THEN the heal beat.

## Golf-club durability risk/reward (tutorial-tailored)
- Tutorial golf club durability = **6 uses**. Budgeted across the whole path:
  - 3003 zombie = 2 hits → **4 left**.
  - 3004 **barricade removal = 2 uses** (tool-assisted) → **2 left**. This is
    deliberate — it teaches that durability also drains on barricades, not
    just on swings. (Remove it bare-handed to save the club, at the cost of
    time + stamina — an emergent option, not signposted.)
  - At the hallway choice the club is at **2**: **force the 3004 lock** (−1,
    take the room, ~1 use left) OR **fight the corridor zombie** (−2, the
    club **breaks**, room lost). Push is always the weaponless out.
- (Earlier design used 4 uses and exempted the barricade; bumped to 6 so the
  barricade's durability cost is visible while the choice stays a clean 2.)

## 3004 approach beat
- After 3003 is cleared, the first time the player walks past the still-
  barricaded 3004 the game **PAUSES** and they note it can be torn down —
  «probably faster if I pry at it with a weapon» — teaching the removal action
  and foreshadowing its durability cost. One-shot (`hallway.gd`).

## Forcing is channeled, not instant (game-wide)
- Forcing a **door** or a **lock** now takes **`FORCE_TIME` = 2s** (a heave,
  not a snap): a progress line counts down, it's loud from the first frame,
  and any other action (move/attack/push/switch/listen) or walking away
  **cancels** it with no durability spent. A key still opens instantly. This
  is general (`door.gd`), not tutorial-only.

## Hallway / stairwell scripted zombie (IMPLEMENTED)
- **Removing the 3004 barricade is the noise lesson**: every plank rip throws
  a warm **sound-wave ping** at the door (arcs rolling out either side — the
  loud counterpart to the listen system's soft red ripples; round 22 replaced
  the old jagged orange starburst), plus a burst on the final crash.
  `listen_overlay.noise_ping()` — reusable for any future "you are being loud"
  moment. The boards themselves come off one at a time as you work
  (`barricade_boards.gd`: strain, splinters, a board flying off, a segmented
  bar over the door — no countdown).
- Once barricade work starts, a zombie **walks in from the left stairs**
  (drawn by the noise), but **holds at a distance** (`tutorial_hold_x`),
  facing the player — visible menace, no pressure yet.
- The moment the barricade falls: **gameplay PAUSES** for the choice line —
  «this club's nearly spent, enough for ONE more job: force 3004 and take the
  room, OR put the thing down and take what it's carrying. Not both.» — then
  the zombie is released at a slow shamble:
  - **Force the 3004 lock** with the club (1 use → 1 left) → take the room,
    but too little club left to kill the zombie (2 hits needed).
  - **Fight the zombie** (2 hits → the club **breaks**) → 3004 stays locked,
    but the zombie **drops a Bank Notes bundle** — so fighting still pays out.
    The door-vs-enemy risk/reward is real; neither path is empty-handed.
  - **Push** remains the weaponless out either way.
- The zombie is scripted (deterministic 2-hit kill, no RNG), keyed
  `30hall:tutorial` so the kill persists.

## Apartment roles
| Apt | State | Tutorial content |
|---|---|---|
| 3001 | sealed | — (never enterable) |
| 3002 | locked (3003 key) | **reward room** — conservative loot only: cash (weighted heaviest), ice pack, first aid kit; NO weapons/keys/toolbox (nothing that defuses the club-durability lesson). Entry line is the earliest descent mention. |
| 3003 | open | scripted encounter; scavenge + attack info. **No descent talk here** — the kill dialogue is the key realization («this isn't my spare key — it's for 3002»). |
| 3004 | barricaded+locked | **no** info inside (optional, forced-entry loot) |
| 3005 | open | **guaranteed Hammer (002)** on the first run, so the player descends to 29 with a real weapon (their club may be broken/low). Interior info TBD. |

**First-run generosity:** the tutorial's scripted kind drops (3002 reward
pool, the 3005 hammer, the corridor zombie's cash) are all
`is_first_run`-gated. From run 2 on, Floor-30 apartments 3002–3005 are plain
RNG seeding like any other floor.

## Mandatory path
Hallway (movement text) → 3003 (scripted: see zombie → weapon → kill → key)
→ 3002 (unlock, scavenge, info) → 3004 (remove barricade → noise + stairwell
zombie → choice) → 3005 (open, info) → stairs unlock → descend to 29.

## Implementation staging
- **v1 (this pass):** dialogue-prompt UI (`HUD.show_dialogue`); TutorialManager
  (state machine, autoload, first-run/floor-30 only); stairs gate + herding;
  3003 scripted encounter — back-spawn idle zombie; curiosity dialogue;
  attack → **pause → push intro** → longer post-push freeze; **pause →** "find
  a weapon" → delayed 3-node reveal (junk/health/club); timed slow approach;
  **pause →** "attack" → deterministic 2-hit zombie; low-durability club;
  key on kill; **pause →** heal prompt.
- **v2 (BUILT):** 3004 barricade → orange noise pings → corridor zombie with
  hold-then-release + the force-lock-vs-fight choice; staged stairs gate along
  the full path; 3002 reward room + entry line. **Remaining:** 3005 interior
  info; owner-authored final dialogue.
- Final dialogue/wall text is owner-authored; code ships placeholders.

## Transitions & depth (BUILT — was "planned")
- **Depth approach-walk** (`player.approach_door` / `knock_door`) — used by door entry and the
  opener knock.
- **Door enter/exit** fade (`Transition.to_scene`).
- **Seamless stairs everywhere**: every floor 30 → lobby pans (StairPan), no fade — see
  CLAUDE.md. The first-run 30 → 29 descent is a pan like any other.

## Testing the tutorial (DEV)
- **F7** toggles the first-run tutorial on/off and drops you into a fresh
  Floor 30 hallway so the change takes effect at once. Turning it **ON**
  resets the 3003 encounter (`WorldState.dev_reset_tutorial()`) so the
  scripted sequence replays from the top; **OFF** makes Floor 30 a normal
  procedural floor (no stairs gate, no scripted neighbour). Your inventory /
  wallet / upgrades are left as-is. Gated by `DEV_MODE` — off for release.

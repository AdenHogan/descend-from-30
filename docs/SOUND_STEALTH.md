# DF30 — Sound & Stealth (Listen System)

> **Status: agreed design, implemented v1.** Decided in session 2026-07-20.
> Supersedes the GDD's "Audio / Listen System (Phase 1)" sketch and the
> earlier idea of a free-roaming TLOU-style listen mode (deliberately
> DROPPED — see Design rationale).

## Design rationale (owner decision)

Sound is a first-class mechanic — as key as combat and scavenging, usable
during both modes. But **sound itself lives under the hood**: floors are one
screen tall and a few screens wide, so a roaming echo-location mode would
only duplicate what ambient audio and the screen already tell the player.
Player-facing listening is **anchored**: press R at an apartment door or a
down-stairwell to answer the one question eyes can't — *what's behind this
door / below these stairs?*

## Under-the-hood noise model

Every player action has a loudness with a hearing radius. Zombies inside the
radius are alerted (`alert_to_noise` opens their detection range for the
duration). Sight detection is unchanged — noise **extends** how far away you
can be noticed, never shrinks it.

| Action | Level (design) | Radius (px) | Duration |
|---|---|---|---|
| Standing still | 0 | — | — |
| Crouch movement | 2/10 | 45 | while moving |
| Scavenge-mode movement | 3/10 | 70 | while moving |
| Walking | 5/10 | 120 | while moving |
| Running | 7/10 | 240 | while moving |
| Forcing a door / lock | 10/10 | 420 | 4s |
| Barricade removal | 10/10 | 420 | continuous |
| Gunshot | max | 2000 (whole floor) | 6s |

Constants: `WorldState.NOISE_RADIUS`; emitter: `WorldState.emit_noise(pos,
radius, duration)`. New noisy actions (thrown cans, breaking glass) should
route through `emit_noise` — never hand-roll zombie loops.

Enemies also make sound the player can hear off-screen (shuffling, moaning)
— **audio assets are an open task**; the model works without them but the
player's half of the loop needs the SFX pass.

## Anchored listen (R)

- **Where:** apartment doors (all states except sealed 3001) and
  **down**-stairwells. Prompt appended to door text: `[R] Listen`.
- Works in BOTH combat and scavenge modes.
- **Rooted + real time:** the player holds still for ~3s and CAN be hit.
  ANY break cancels the listen immediately with **no report** — taking
  damage, pressing a movement key, clicking to move, an action (attack/
  push/interact/mode-toggle), or entering a room/stairwell. Only holding
  still to the end delivers the read. (A new player scene also defensively
  clears any lingering overlay, so entering a room mid-listen can't leave
  the grey stuck on.)
- **Presentation:** screen fades to grey (TLOU-style desaturation) with a
  focus vignette — lighter near the player/screen centre, near-dark at the
  edges (reduced extended visibility while focusing). Organic red echo
  pings (wobbly pressure-ripple rings, not clean circles) pulse at the
  door/stairwell. **Ping tempo = proximity**: faster when enemies sit nearer
  the apartment entrance, slower when deeper inside. Silence = no pings.
  Breach rooms ping darker/heavier.
- **Report:** after the listen, colour returns and a dialogue box shows the
  player's read — one line from a FIXED vocabulary so players learn exactly
  what each phrasing means:

| Category | Meaning | Apartment line | Stairwell line |
|---|---|---|---|
| none | 0 | "...Silent. Nothing moving in there." | "Nothing moving down there." |
| one | 1 | "Something's shuffling in there. Just one, I think." | "Something's moving below. Just one, I think." |
| few | 2–3 | "More than one... two, maybe three." | "A few of them below. I can hear them pacing." |
| many | 4+ | "It's crawling in there. Too many." | "The floor below is crawling with them." |
| big | breach/boss | "Something big is moving in there... and it's not alone." | "Something heavy is dragging around down there." |

  Future categories reserved: NPCs, new monster types (slot into the same
  fixed-vocabulary pattern).
- **Truthful reads:** categories come from the same deterministic seeds that
  spawn enemies (`get_apartment_zombie_count`, `get_floor_zombie_count`,
  breach door state), minus recorded kills in that apartment/floor.
- **How close to the door (2026-12-26, a playtest: "text that says whether an enemy sounds close also"):** a second line says where the nearest
  one really stands, from the spawner's own seeds and the things' remembered places (`flat_nearest_gap`): within 110 px of where you come in
  "Something's right behind the door.", within 240 (the first room) "It sounds close." / "One of them sounds close.", else "Further in, though. Not by
  the door." (`LISTEN_NEAR_LINES`, placeholders). The pings follow the same measure (a random number before). Not placed: one out on the balcony, a
  body that will get up (it makes no sound), a quest's or a rescue's own; an Overgrown Servant is heard where it stood before it took root.

## Listen ambush ("sometimes, not always")

Focusing is dangerous. On listen start, one random roll:
- **18%** — if a living zombie exists on the floor beyond 240px, it is
  silently alerted and shuffles over through the darkened edges; the player
  meets it as colour returns. They have time to fight — it's a cautionary
  tale, not a death sentence.
- **8%** — only if NO living zombies remain on the floor (hallway scenes
  only): one standard zombie spawns at the dark screen edge (~500px out)
  already alerted.
- Otherwise: nothing. Unpredictability is the point — never make it a
  ritual the player can pre-clear.

## Key changes

- **R = Listen** (GDD-canon restored). **Rest moved to T.**

## Audio v1 (implemented)

`assets/audio/` (licenses in its LICENSE.md — all CC0):
- **Footsteps** (Kenney): carpet for crouch/scavenge, concrete for walk/run;
  cadence + volume per gait mirror the noise table.
- **The creatures' voices** (recorded since round 60, a set of its own for every
  kind: `scripts/enemy_voice.gd`, `AUDIO.md` "The recorded sounds"): a positional
  `AudioStreamPlayer2D` on each. An idle sound at random intervals (3–14 s for a
  Servant), at most three at once; audible 420 px (a plant) to 800 px (the Deep),
  the off-screen presence signal that replaces roaming listen. They also say so
  when they see you, strike, are hurt and die.
- **Gunshot** (synth), **barricade plank rips + door-force impacts + lock
  latch** (Kenney), **listen heartbeat** (synth, swells with the grey).

**Round 46:** the whole audio set was audited and cleaned of static, a Master limiter and a Music bus were added, the exploration music was recomposed, and a pulse-pounding
breach-room track plays while a breach flat's dead stand — see `AUDIO.md`.

## Open tasks

- **Audio upgrade:** the creatures and the fire are recorded (round 60); still
  synthesised: the gunshot, the heartbeat, the shuffles, the glass, the storm;
  ambient building tone per time-of-day.
  (The shuffle/drag footfalls while zombies walk are BUILT — `enemy_steps.gd`,
  generated scuffs in `assets/audio/zombie/shuffle_*.wav`.)
- **Art:** listen animations — cupping ear at a door / leaning over the
  stairwell rail (placeholder: crouch idle).
- **Later:** thrown-can distraction routes through `emit_noise`; directional
  noise investigation (walk to noise point rather than to player) if
  non-player noise sources arrive.

## Testing

`tests/listen_noise_test.tscn` — noise radii ordering, emit_noise range
gating, category thresholds, kill subtraction, nearness determinism,
lobby edge case.


## Round 39 change — a noise tells the dead WHERE, not where you are (`NPC_AI.md`, "What changed against SOUND_STEALTH.md")
`WorldState.emit_noise` now calls `alert_to_noise(duration, pos)` with the noise's SOURCE. A zombie walks to that spot, looks about (4 s) and gives
up; it chases only what it sees. Callers that pass no source (the stairwell muster after a pry, the far-zombie pulls in `player.gd`) keep the old
"it knows" behaviour. `emit_noise(pos, radius, duration, cross_floor=false)` lets a source stay on its own floor (a survivor's gunshot / scream / bang).
The radii in this document are unchanged; what a noise DOES to a zombie is not.


## Round 49o change — hiding and noise are one system (`STEALTH_SPACES.md`)
The radii in this document are unchanged. A hidden player is silent and invisible to the dead's sight radius; coming out keeps the stance (crouched = `crouch` 45 px, standing = `walk` 120 px), so a dead thing that has just passed hears a standing step and turns round, and does not hear a crouched one; a wardrobe's door adds 40 px of noise on the way out. Sight is still a full circle (no facing): a dead thing within 100 px sees you the moment you are out.

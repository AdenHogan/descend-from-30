# Enemy kinds and how they move (round 49v — BUILT v1; the LOOK and the FEEL unseen by the owner in play)

Owner, 2026-11-17: "ideally we want them moving differently, each enemy type", the crawler as "the blob… pulsates, undulates, moves along the floor toward the player",
and the old bug-like crawler as "a flying enemy that hovers, moves close, moves up and down making melee hard, but gunplay can take it down, otherwise the player
needs to crouch under to pass, and run away". Then, of a first jelly with eyes: "too cute… we need horror, no face, no discernible features, something pulsating,
blisters popping, pink almost flesh-like blobbiness, as it grimly grossly moves toward the player."

**The names (owner, 2026-12-05)** - what we call each kind in design talk, docs and concept sheets (the player-facing rule in `CLAUDE.md`, "the things", is unchanged):

| name | role | kind in code | state |
|---|---|---|---|
| the **Servant** | normal walker | `standard` | wired |
| the **Deep** | large walker | `big` | wired |
| the **Bloated** | crawler | `crawler` | wired |
| the **Seam** | flyer | `flyer` | wired (round 50u) |
| the **Chimera** | distance attacker: the Knot and the Braid made one (round 50y's C) | the `longarm` slot | wired (round 51c) |
| the **Pod** | plant walker (small, on legs) | the `spitter` slot | wired (round 51d) |
| the **Bulb** | the larger plant (big, rooted) | a new kind: `bulb` (`enemy_zombie_bulb.gd`, base `enemy_plant.gd`) | wired (round 51e) |

| kind | script | the thing | how it moves (the art and the AI) |
|---|---|---|---|
| standard | `enemy_zombie_standard.gd` | **the Servant** (the husk) | upright shamble |
| crawler | `enemy_zombie_crawler.gd` | **the Bloated** (the blob) — a low heap of wet pink lobes, no face, no front | the heap flows: a wave runs through it, it humps forward; lobes swell and sink out of step; blisters rise, burst and spit; the old pounce / wall-nest rules are unchanged; **when it dies it bursts into two halves (round 51b, below)** |
| crawler_half | `enemy_zombie_crawler_half.gd` | **the Bloated's half** - the same heap at 0.7 of its size (no face, a round toothed mouth that opens on the strike), two of them from every dead Bloated | the same hump, quicker (62 px/s, its Walk strip at 15 fps); a 0.5 s bite wind-up; a shorter coil and a faster leap; one hit kills it |
| flyer | `enemy_zombie_flyer.gd` | **the Seam** (round 50u, BUILT v1; the owner's pick of the three concepts, theme *dimensional boundary failure*) — a heavy black drop with a rift of colour-cycling light down its middle; no limbs, no eyes, nothing orbiting it | hangs a little under head height, bobs, is kicked about by random twitches, lurches in surges; inside 190 px it stops and SHRIEKS (the rift parts, the rings spread), then LUNGES held wide open and bites where it lands; it is a real LIGHT (the stealth code reads it), the TORCH BEAM burns it, and it dies in the air and leaves a SLASH of light that burns for ~6 s; see below. Art: `tools/art/creatures_seam.py` |
| big | `enemy_zombie_big.gd` | **the Deep** (the bulk) | heavy four-legged lumber |
| longarm | `enemy_zombie_longarm.gd` | **the Chimera** (round 51c, BUILT v1; the owner's pick of round 50y's concept C): a low heap of oxblood coils with a pale ribbed cable arched over it, no face, no eyes, no claws, every cord a plain taper; its whips already lie 131 px out when it idles. It REPLACED **the Stretched** (round 50s: a pale, gaunt, baby-faced thing pulled far too tall, a chopping two-armed strike, PLACEHOLDER art, ~107 px, `ATTACK_RANGE` 62; its drawing is still `stretch()` in `tools/art/creatures.py`, unused) | a slow crawl (24 px/s; the drawn stride is 10 design px = `WALK_DESIGN_SPEED` 21) that sees 190 px; from 151 px it begins its COMBO: the RED tendril lashes low and straight (lands 0.77 s in, reaches 151 px), then the WHITE one comes over the top in an arc (lands 1.09 s in, reaches 180 px), 1 damage each, then a 0.24 s pause while the lashes retract - see "The long-arm - the Chimera" below. The concepts it was made from: round 50w (the Knot and the Braid, `tools/art/enemy_concepts_e.py`) and round 50y (C, `tools/art/enemy_concepts_g.py`; sheets `tools/art/enemy_concept_sheets_e.py` / `_g.py`) |
| spitter | `enemy_zombie_spitter.gd` | **the Pod** (round 51d, BUILT v1; the owner's pick of rounds 50x-50z): a small walking PLANT - an ivory husk streaked with wine on six woody legs, the roots it pulled out of the floor trailing behind it, a shut bud of dry sheaths that floods plum and splits open into a lime flower to spit; no face; 102 x 77 px. It REPLACED the Gullet (the heap: a spiked ball on spider legs with a hose for a mouth, rejected as phallic; its drawing is still `gullet()` in `tools/art/creatures.py`, unused) after the rejected redesigns of rounds 50t-50w (the reptiles, the Weeper / Ribjaw / Dragger; code in `enemy_concepts_c.py` / `_d.py`). **The Bulb** (the big rooted one) is the same plant and is concept only: NOT wired yet (round 51e) | stands off and spits: it kites (backs off under 110 px, a quarter faster), 30 px/s on a drawn stride of 9 design px (`WALK_DESIGN_SPEED` 21.6), sees 320 px, spits from 300 px every 1.6 s; the spit leaves the bud 17.1 px in front of the body, 53.9 px up, level on the player's floor line (over a crouching head, into a standing one); fire does double damage; it shrivels on death and is always passable. See "The spitter - the plant" below |

## The flyer — the Seam (round 50u; BUILT v1, the LOOK and the FEEL seen in engine captures only)

Owner, 2026-12-05, choosing it from the three concepts: "For our flyer, I really like the Seam. I think the things flying around it aren't needed. Instead, we can have bits of light or lightning flash from it, and when it gets close to
player it opens that vertical slice in the middle, become wider and shriek. And it will be full of bright colour and light, this can play with our dynamic lighting." And: "maybe explodes on death which gives the player an additional
hazard to watch for"; "we could actually use the flashlight as a weapon against the Seam". A heavy black teardrop (`tools/art/creatures_seam.py`) cut by a rift of colour-cycling light; bolts and glints flash off it, a bead of light falls
from its point; the rift parts and rings spread when it shrieks. Mass ~29 x 41 px (37 wide shrieking; Joe is 80 tall), in a 136 x 76 cell at scale 1.5 — `tests/flyer_test` holds it under 55 % (65 % shrieking) of a standing zombie's height
and its light under 125 %.

- **Height**: `HOVER_BASE` 35 px ± `HOVER_AMP` 16 px on a bob of `HOVER_RATE` 2.3 rad/s, plus TWITCHES (a random kick every 0.25-0.9 s that decays) and a sideways wobble, so its height and position are never the same twice.
  Heights are of the sprite's LOWEST drawn pixel (what `EnemyFeet` lifts: the falling bead of Idle frame 0), which hangs `MASS_DROP` 9 px under the mass: 35 / 41 / 29 are the old ball's 44 / 50 / 38 less 9, so the mass sits where the ball's
  underside did. The SPRITE is lifted and thrown about; the collision box stays on the floor, because every feet measurement reads it (`EnemyFeet`, the shadow, the plane checks).
- **SURGES**: `SPEED` is rewritten every frame (0.25-1.75 x 56), so it lurches in bursts and stalls.
- **THE DIVE**: inside `DIVE_RANGE` 190 px (and outside its bite reach) it stops and SHRIEKS for 0.7 s (the tell: the Attack frames, the rift opening; a recorded shriek of its own since round 60, `docs/AUDIO.md`), then
  LUNGES at you at 340 px/s for 0.55 s, held wide open on the strike frame (it does NOT spin any more), and bites where it lands; the rift then closes (the Attack plays on from the strike frame). 3.4 s cooldown; a hit, a shove, the torch or
  death ends it. The state names `"scream"` / `"spin"` are kept (`"spin"` is the lunge).
- **Melee**: `can_be_meleed()` is true only while it is at or below `MELEE_MAX_H` 41 px. `player._do_melee_attack` skips a target that answers false. A bullet always lands.
- **Its bite**: a standing player is always in reach; a crouching one (or a rolling one — the roll sets `is_crouching`) is bitten only while it is below `CROUCH_STRIKE_H` 29 px.
- **Passing**: solid to a standing player, passable (a collision exception) to a crouching one — crouch and go under.
- **Its box**: 40 x 40 (it was 56 x 40: the old ball's bulk), the same bottom, so the feet are unchanged. The player's swing is measured to the collision EDGE (`player._zombie_body_radius`) and its own bite from the box's half-width
  (`_attack_reach`): both reaches to a Seam are 8 px shorter measured from its middle than they were to the ball.
- Fragile (40 % of a standard's health: 1-3 hp), senses from 220 px.
- **ITS LIGHT** (`SeamLight`, a real `PointLight2D` on the soft round cookie, counted by `LightSense` like any lamp: it gained `cookie_at` for the torch's reach test, `Stealth` is untouched): closed, a dim cold glow (energy 0.35, reach ~90 px) that lights its own bay; shrieking, the bay (1.2, ~170 px),
  swelling over 0.7 s and settling over 0.7 s — never a jump. Its colour goes round ice -> lilac -> mint once in `LIGHT_LAP` 2.4 s (the same `hue_at` the slash uses). The sprite is UNSHADED (a `CanvasItemMaterial` in the scene): it is the
  light, so the night's grade does not dim it. A dead one is not a light. In a night corridor with its lights out a Seam 46 px from the player lights them (`Stealth.light_on`), and shrieking it puts them out of the dark: the dead see them as
  far as in a lit corridor (`tests/seam_test` `light`). `docs/TORCH_AND_DARK.md` section 9.
- **THE TORCH IS ITS WEAPON**: while the lit beam's own cookie covers its body (`LightSense.cookie_at` >= `BEAM_MIN` 0.12: the cone's shape, NOT its strength, so it works by day) it takes `BEAM_DAMAGE` 2 every `BEAM_TICK` 0.45 s
  (a normal blow is 1: `receive_damage(2, "light")`, a flinch each time, the dive broken, and none starts into a torch), and the battery runs `TORCH_DRAIN_X` 3 times as fast (`Player.torch_burn`). Facing away, out of the torch's reach, hanging
  far above its cone, or the torch off: nothing. Nothing else reacts to the beam.
- **ITS DEATH**: it does not fall. It splits, goes up in light and comes apart in the AIR where it hung (the Death strip; `z_index` 1 until a world scene's corpse sorter layers it like any body), the burst lights the bay (+1.3 for 0.8 s), and 0.25 s in a **SLASH**
  is left where its body was (`scripts/seam_slash.gd`): it tears open (0.4 s), stands crackling (4.5 s), then THINS and BREAKS UP (1.2 s: the tell that it is nearly gone) — ~6.1 s, its own strips (`Form` / `Slash` / `Fade`) and light. It burns on
  the FIRE'S OWN NUMBERS (`WorldState.FIRE_BURN_INTERVAL` 2.2 s of staying in it, half a stage a tick; sprinting through takes none; a roll lands nothing; walking across costs nothing): only INSIDE what is drawn — the player's capsule
  against the slash's real length (39 px) and width in that frame (`data/seam_slash.json`, written by `creatures.py` with the strips, so what is drawn and what hurts are the same figures; its last two Fade frames hurt nothing), a crouched body
  passes under one that hangs high. When the Death strip ends its mark — a scorch on the floor and a hairline of dim light (`Dead_Dead`) — fades in under it, drawn `CorpseDepth.DROP` 4 px low like every body (the flyer rewrites its sprite's place every frame, so `_apply_height` carries the drop itself once it is down: without it a re-laid mark sat 4 px
  lower than the one that fell); the kill is recorded as the `"flyer"` kind (`corpse_kind`), so `CorpseSprite` lays that mark again, unshaded, where it lay.
- **REDUCE FLASHING** (`SettingsManager.reduce_flashing`, the check box in the settings menu, saved): its colours go round 2.5 x slower, the burst of its death is capped at 0.6 x, and the slash's standing crackle runs at half speed (the lifetime
  is the same). Either way the LIGHT only ramps (its colour never steps); what crackles frame to frame is the small drawing at its own rate (Idle 6 fps, Walk 9 fps x the surge, ~16 at the top). Round 53f measured it against the WCAG
  2.3.1 flash guideline (`docs/FLASHING.md`): the Seam sits AT the limit (3 flashes in a second) with the option off or on, and its flicker is its own sprite strips, which the option does not touch.
- **Where**: corridors only. `WorldState.enemy_type_for` turns `FLYER_SHARE` (0.4) of the crawler slots into `zombie_flyer` (seeded, so a pan backdrop and its live commit agree). Breach rooms,
  revenants and the like still lay blobs (`room.gd` maps `crawler`).
- **Looked at for CLAUDE.md rule 10** (round 50u: 1x contact sheets of EVERY frame of Idle / Walk / Attack / Hit / Death / Dead_Dead and of the slash's Form / Slash / Fade, then 3x of Idle 0, Attack 2 and 4, Death 3 and Hit 2): the mass is a
  rounded dark-violet drop about as wide as it is tall (~29 x 40 px), nothing upright of one width ending in a cap or an opening, no pink anywhere (ice / lilac / mint light on dark violet), the rift is a jagged bolt of light and not a slit with
  lips, the shriek is a burst of arcs and rays round the mass, the death is a white orb that splits the drop into two dark wedges and scatters, the slash is a thin jagged crack of light. The one thing for the owner's eye: a 1-3 px dashed
  bead of light hangs under the drop's point in Idle / Walk (it was in the concept the owner chose).

## The long-arm — the Chimera (round 51c; BUILT v1, the LOOK seen in engine captures, the FEEL unplayed)

Owner, 2026-12-06, on the concept they had chosen (round 50y's C): "Wire it all yeah." The brief it answers (rounds 50w / 50y): a body of twisting sinew with no eyes and no mouth and NO CLAWS; the Knot and the Braid made one;
a RED tendril strikes first and then a WHITE one. It replaced the Stretched in the `longarm` slot (the slot's script, scene, group and spawn rules are unchanged: `enemy_zombie_longarm.gd`, group "longarm", `LONGARM_CHANCE`).

**What it is.** A low heap of oxblood coils (~60 px wide) with a pale ribbed cable arched over it (~70 px up), the cable ending in a splay of plain tapered cords; no face, no eyes, no claws. Two lashes come out of the
heap, one after the other: a RED tendril that runs low and straight along the floor (quick), then the WHITE one, which rises behind the arch and comes over the top in an arc (slower, longer). At rest its whips already
lie 131 px out along the floor. It is slow, so its threat is the reach: every swing of it lands from beyond a bat's length, and stepping back ONE step is not safe.

| | the Chimera | notes |
|---|---|---|
| health | 5 (the Servant's 3 + 2) | a heap of cords; the Stretched was +1 |
| speed | 24 px/s | the drawn stride is 10 design px = `WALK_DESIGN_SPEED` 21 (a Servant 40, the Deep 25, the player 150) |
| sight | 190 px | as far as the white lash reaches, and a little further (a Servant 100) |
| body | a capsule on the HEAP: radius 30, height 64 | the lashes are not solid; the player's melee is measured to the capsule's edge |
| the combo begins | when the player is within 151 px (`RED_REACH`) | +8 px on floors 25 and below (the descent ramp, `_reach_bonus`), exactly like every other reach |
| RED blow | lands 0.77 s into the combo, reaches 151 px | 1 damage (`ATTACK_DAMAGE`; 2 while it burns) |
| WHITE blow | lands 1.09 s into the combo, reaches 180 px | 1 damage (2 while it burns) |
| pause after | 0.24 s (`RECOVER_AFTER`) | the two retract frames play out with it standing still: the window a player who dodged both has to hit back in |
| shove | from the contact reach (the heap's half-width + 13 + 7) | NOT the lashes' length: `strike_reach()` is overridden so the player cannot shove it from 150 px away |

**What you see is what hits.** The reaches are the drawn tips: `RED_TIP` 144 px (Attack frame 4, measured from the heap's centre, which is the cell's centre and the node's origin) and `WHITE_TIP` 173 px (frame 7), plus the
player's 13 px half-width, minus a 6 px overlap (the last few pixels of a tip are a hairline). The Attack strip's per-frame seconds are `ATTACK_SECS['longarm']` in `tools/art/creatures.py`
(0.20, 0.20, 0.20, 0.05, 0.12, 0.10, 0.10, 0.12, 0.12, 0.12): frames 0-2 the wind-up (the lashes draw in, the arch rears and splays), 3-4 the red lash flies out and is at full length at 0.77 s, 5-7 the white lash lifts over and is at full
length at 1.09 s, 8-9 retract (the 0.24 s pause). `tests/chimera_test` reads the tips and the seconds off the real strips and SpriteFrames, so redrawing the creature moves the numbers or fails the test, and
`tools/art/anim_consistency.py` checks that frame 7 ends at 1.09 s.

**The combo is one attack state.** The base's attack branch runs the whole 1.09 s (`ATTACK_WIND` = `WHITE_BLOW_AT`) and delivers the WHITE blow when it runs out (`_deliver_attack`); the RED blow lands on the way (`_physics_process`,
checked BEFORE the base so a long frame still lands them in order). A hit that stops the attack stops the rest of the combo and the next combo starts afresh; a survivor in its reach takes ONE blow, at the end (the base's
`deliver_ally_attack`), not two. A player standing between 151 and 180 px takes the white blow only; beyond 180 px, none. Backing off BEFORE the red lash lands, or rolling through it, is the answer; backing off one step after it is not.
Crouching does not dodge either lash (the white one comes down at its far end, 37 px above the floor there; the red tip is 25 px up), so there is no ducking rule.

**Art.** `tools/art/creatures.py` kind `chimera` (a lazy adapter to `enemy_concepts_g.cross_c`: the drawing stays in the concept module, one drawing per thing), `chimera_glow` (the embers' post-pass, the `GLOW` hook the Seam
uses; the glow is BAKED into the strips - it is not a `PointLight2D`, so the stealth code does not read it as a light), grade `cross` (`tools/art/creatures_hd.py`), scale 1.4, cell 364 x 114 centred on the heap (`CHIMERA_CX`: the whips reach out of the
right half and the strip is mirrored when it faces left), the spill's stride `SPILL_STRIDE` 10 (the concept's walk used 7: the heap slid). Strips: Idle 6, Walk 12, Attack 10, Hit 4, Death 12, Dead_Dead 1
(`assets/monsters/longarm/`, `longarm_frames.tres`, `monsters.json`).

**Tested.** `tests/chimera_test.tscn` (numbers against the real strips; both blows against a stub player; the shove in a real corridor; a live combo against the real player; backing off between the reaches and beyond the white
tip; a hit mid-combo that must leave no stale blow), with a control for each guard. `enemy_variety_test` (the longarm's reach row), `crowd_push_test` (the shove reach), `enemy_cadence_test`, `breach_test`,
`flat_follow_test` and the other suites that spawn a long-arm were run for the wiring (the log entry lists them).

**Judgement calls for the owner** (every number is a first guess): two blows of 1 damage each (a combo that lands both costs 2); the 0.24 s pause rather than none; no crouch rule; speed 24 (it is slow on purpose); sight 190 px;
+2 health; the shove treated as a hand's length; the descent ramp's +8 reach applies to both lashes (on floor 12 the red reach is 159 px and the white 188 px).
**Not done:** no balance re-measure (fight odds, `docs/NPC_BALANCE.md`, the descent bot: the reach is much longer than the Stretched's 62 px, so these numbers are STALE for the long-arm); its own voice since round 60 (`docs/AUDIO.md` "The recorded sounds");
a Chimera recorded dead is re-laid on re-entry as the standard husk (`CorpseSprite` has no long-arm body: the same as the Stretched and the Bloated); no `PointLight2D`.

## The spitter - the plant (rounds 50x-50z; the POD is BUILT, round 51d; the BULB is BUILT, round 51e; its spawn rules and the molotov parts, rounds 51e / 51f)

Owner, 2026-12-05: "I actually am starting to hate that it has a face. Don't give it a face. We need two versions of the spitter. A larger more boss like one that can be gotten past and must be dealt with. The spitter should be plant like
we discussed long ago about making the building look more delayed [decayed] and covered in vines as the play continues. The larger one should be like a larger plant bulb creature that is rooted into the ground that fires out in a quick burst upwards
using the same physics as our bottles and cans. The smaller one, our moving spitter, is the same design but is perched on smaller spider like legs and it is turned around more so it can fire horizontally." Two were drawn (A the Bulb: plum skin,
green sheaths, an open lime flower over a bowl of acid; B the Pod: an ivory husk, a closed bud of dry sheaths). The owner: "Those look amazing" and "Combine A and B, when a bulb and pod fire at the enemy, have them change colour to the A model." (Names since 2026-12-05: **the Bulb** is the big rooted one and **the Pod** the small walking one; "A the Bulb" and "B the Pod" above were the two colourways of the first draw.)

**Round 51d - THE POD IS WIRED** (BUILT v1; the LOOK seen in engine captures, the FEEL unplayed). Owner, 2026-12-06: "Wire it all yeah." The spitter slot's creature is now the Pod; the Bulb followed in round 51e (the block below this one).

| | the Pod | notes |
|---|---|---|
| look | 102 x 77 px (drawn at 1.6), feet on the cell's last row | the strips are made from the concept's own drawing (`enemy_concepts_f.pod_b_small`) by `tools/art/creatures.py` kind `spitter` (lazy adapter `pod`, tones `podw` in `creatures_hd.py`, cell 192 x 102 centred on the BODY: `POD_CX`) |
| health, speed, sight | the floor's health (a breach leader's is doubled, as before); 30 px/s | the drawn stride is 9 design px = `WALK_DESIGN_SPEED` 21.6; kiting is unchanged (backs off under 110 px, a quarter faster) |
| spit | range 300, one spit every 1.6 s (the cycle: see "The Pod's cycle" below; `SPIT_COOLDOWN` 1.5 is the guard under it), 1 damage (2 from a gun cabinet's key carrier) | the shipped `spit_projectile` (260 px/s sideways; LOBBED since round 53b - see "The Pod's spit" below - and it ends in a splat): the glob is the generator's own sheet (`assets/monsters/spit.png`), so the strips carry no globs and no gloop |
| where it leaves | 17.1 px in front of the body, 53.9 px up (`MUZZLE_DX`, `MUZZLE_HEIGHT`) | measured off the bud in Attack frame 4 (the pose of the concept's release instant, a = 0.45) by `pod_muzzle` into `assets/monsters/monsters.json` ("muzzle"); `tests/pod_test` checks the script against it |
| crouching | dodges it: the glob's lowest edge is 45.9 px up, a crouching head is 43 | the owner's "it should be higher than the player crouch remember"; a standing head is 59, so standing takes it; the shot is laid out on the PLAYER'S floor line (`_player_feet_y`), as the old one was laid at their body, so a Pod a lane off still shoots level |
| the tell | wind-up frames 0-2 flood plum over the husk and clench the bud (the lamp brightens); frame 3 the bud splits; frame 4 the release pose; the spit leaves as frame 4 ends (0.80 s), **on the open petals: the strip then PLAYS ON (frame 5 the rosette at its widest, 6-9 the petals closing; round 53b, second note - "The Pod's cycle")** | baked into the strips (no shader); the lamp (the acid in the bowl) is baked too: NO `PointLight2D`, so the stealth code does not read it as a light |
| fire | doubles: a burn tick costs 2 health, not 1 (`enemy_plant.gd` `FIRE_DAMAGE`) | the base's `burn_tick` keeps the cadence and the kill; every fire source that calls it doubles (a floor's fire, a flat's, a weapon set alight) |
| death | SHRIVELS: 12 frames (1.2 s) of the husk drying toward the tones of a dead leaf as it sags and leans over (`_shrivel_frame`, `_wither`), no pool, no fall; `Dead_Dead` is a dry husk 35 px tall | the body takes its collision away like any body's; it was never solid alive (`_make_passable_to_player` every frame), so the corridor never closes on it |
| body | a capsule on the body: radius 24, height 64, bottom 45 px below the origin | was radius 26 x height 90 (the Gullet's); melee is measured to the capsule's edge |
| recorded | its kill is recorded as "spitter" (`corpse_kind`), so a floor or a flat entered again lays the dry husk (`CorpseSprite.SCENES`), not a person | |

`tests/pod_test.tscn` (44 checks: numbers against the real strips, SpriteFrames and monsters.json; the shot fired for real at a stand-in player, standing and crouching, and from a lane off; fire against a Servant as the control;
the death and the recorded kind; passable alive against a Servant in a real corridor), mutation-checked with seven breaks. **Judgement calls for the owner:** the kiting, ranges, cooldown and 1 damage are the old spitter's, unchanged; its
speed stays 30 px/s; the capsule is smaller than the old one; the shrivel is a drying and a sag of the idle drawing, not a hand-drawn death (the flower does not fold on its own); it creaks, spits and splats with recordings of its own since round 60 (`docs/AUDIO.md`).
**Not done when 51d landed (the next block did the spawn ramp, the Bulb and the molotov parts):** no balance re-measure (fight odds, `docs/NPC_BALANCE.md`, the descent bot).

**Round 51e - THE BULB IS WIRED, and WHERE THE PLANTS GROW; round 51f - THE MOLOTOV PARTS** (BUILT v1; the LOOK seen in engine captures, the FEEL unplayed; every number a first guess for the owner to steer). Owner, 2026-12-06: "Wire it all yeah", on top of "Bulb only from floor 12 down",
"make sure that Molotov parts are on the floor, at least two of each part in case they are spawning in apartments on the other side of the large one ... obviously don't make it too easy to find and put together" and "defeating a plant enemy, they shrivel up and that's fine. Player can walk past them."

| | the Bulb | notes |
|---|---|---|
| look | 189 x 124 px, feet on the 419 line from its own origin (374) | the strips are the concept's own drawing (`enemy_concepts_f.pod_b_big`) made by `tools/art/creatures.py` kind `bulb`: Idle = asleep (ivory), Walk = alert (the same husk, the bud lifting a little: the owner's "sleeping, moving, idle, just not attack"), Attack = the wind-up and the burst, Hurt, Death |
| it never moves | `SPEED` 0, never turns to face anyone; sight 300 px (alert), winds up inside 200 px | the base's chase brain is replaced by `_ai_override` (stand, face front, watch or wind up) |
| the wall | cannot be passed, pushed, knocked down, staggered or made passable: a shove, a roll, fire, the stair-mode landing, the make-way of a shove aimed at its neighbour - none opens the corridor | `_make_passable_to_player` / `receive_push` / `_knockdown` / `make_way` do nothing; the player's own pass-through nets (the anti-stuck net, the hiding place's phase: `player.gd`) leave it alone through `keeps_player_out()`. Its capsule is radius 46, bottom 45 px below the origin. It is killable by anyone (fists included) and never strikes a body standing against it |
| health | the Servant's health on its floor x 2 + 6 | 12-16 on floor 12, 18-22 on floor 1 (the Deep is 6-20, a corridor boss x1.6 + 6). A gun takes it like the Deep's (head 3, body 2, never an instant kill); it does not flinch mid-burst (a hit blinks it but the wind-up carries on) |
| the burst | wind-up 1.0 s (plum floods the husk, the sheaths turn green, the cracks light: the TELL), the bud splits and FOUR globs leave on the frame the strip shows the release, 0.35 s of the flower closing, then a 3.0 s cooldown | the Attack strip's frame 4 ends at 1.0 s (`ATTACK_STRIKE`, checked by the test) |
| the globs | `scripts/mucus_glob.gd`: lobbed from the bud's mouth (3.2 px in front of the body, 72.7 px up, read off the drawing into `monsters.json`) on the cans' own gravity (1411 px/s^2), launch (vx, vy) = (-300, 300), (-167, 395), (160, 388), (286, 306) px/s: they come down **176 and 115 px to its left and 115 and 176 px to its right** | 1 damage each that bursts on the player (x2 while the Bulb burns); a roll slips through; a glob lands against a corridor wall, not through it. **The safe places are against the body (within ~72 px of its centre: the globs go over) and beyond ~197 px**; the ring between is where they land |
| the gloop | each glob leaves a heap (`scripts/gloop.gd`, the concept's own puddle) that **slows the walk to half** while a foot is in it (`scripts/ground_slow.gd`; no damage; a roll is not slowed), lies 25 s, fades over 3 s | not remembered: a floor entered again has none. "What it does" was left to us; a toll on the way in and out, not a wall |
| fire | doubles: a burn tick costs 2 (`enemy_plant.gd` `FIRE_DAMAGE`, as the Pod's) | the owner's "with the pod and bulb, fire should double damage" |
| death | SHRIVELS (the Pod's shrivel, `enemy_plant.gd`) and the corridor opens; its kill is recorded as "bulb" (`corpse_kind`, `CorpseSprite.SCENES["bulb"]`), so a floor entered again lays the dry husk where it stood | "Player can walk past them": nothing solid is left |

**Where plants grow** (the owner's rule: the big ones only from 12 down, the small ones higher up as well, rare at the top and commoner lower):

- **The Pod** keeps the spitter's slot (`WorldState.SPITTER_CHANCE`, [band][run]): LOW floors 1-10 0 / 0.11 / 0.17, MID 11-20 0 / 0.08 / 0.14, HIGH 21-29 0 / 0.04 / 0.09 (runs 1 / 2 / 3). The table was INVERTED before (the ranged spitter owned the top at night); run 1 has none anywhere, so the first run's taste is unchanged.
- **The Bulb** is `scripts/plant_sites.gd` (`PlantSites`). Floors **12 down to 2** only (floor 1 is the last step into the lobby: a wall there would end a run on a lottery; the corridor boss is exempt from it too). **Never** on a haven (a floor the player helped a survivor on),
  a charred floor, a floor with a corridor boss, or a floor with survivors in its corridor (they treat every "zombie" as a threat and the Bulb never fights back at them). A chance per floor by run, **0.15 / 0.25 / 0.35** (placeholders). It stands at a MIDPOINT between two doors
  (never in front of one: a player stepping out of a flat is put at the door's x, so nobody is born inside the body): **633 or 763 on a floor you arrive on from the left stair (odd floors, you step off at 188), 380 / 507 / 633 / 763 on a floor you arrive on from the right (even floors, 1162)** -
  a whole fan from the stair you arrive by. All whole pixels (the floor remembers a body to the pixel).
- **Decided once and kept.** The first time anything asks (a stair pan's backdrop or the live floor) the answer is written to `WorldState.bulb_sites["floor:run"]` = {"x", "parts"} (saved; cleared by a new game and by `advance_run`), so a backdrop and its commit agree, a re-entry agrees, and a rest that shifts the building does
  NOT move a rooted plant. `plant_rule` (set by the real `Game.new_game()` only, like `survivor_rule`; an old save inherits `survivor_rule`) turns it on; `WorldState.dev_bulb` is the dev / test override (-1 the rule decides, 0 never, 1 forces the chance and the rule but never the geometry).
- **Nothing else is born inside it:** the floor's Servants seeded within **90 px** of a Bulb are skipped (a few fewer on a Bulb floor), and the corridor boss would be (it never meets one: a boss floor holds no Bulb).

**The molotov parts (round 51f): the Bulb's floor can always be finished.** On every floor that has a Bulb, **two Empty Bottles (024) and two Torn Clothes (009)** lie on the corridor floor (the recipe's `is_bottle` and rag, `Crafting.RECIPES`; never the Broken Bottle 023), laid ONCE (the site's record says
so: a part taken is never laid again) **on the side of the Bulb the player arrives from** - within the stretch from the stair end (265 / 1105, the zombies' own span) to 217 px short of the Bulb (outside the glob ring), so they can be fetched without being hit and without passing it. "Not too easy": they are spread (at least 26 px apart,
never a pile), the two kinds are shuffled along the floor, none lies on a door's own line (a flat's, the lift, the maintenance door), and a seeded pick means no floor is laid the same. The premade molotov (039) keeps its pool weights; the flats on the arrival side may hold more, those beyond the Bulb cannot be reached.

**Tests:** `tests/bulb_test.tscn` (the body, the wall, the burst, the globs, the gloop, the fire and the death, against the real strips and the real player; mutation-checked with 19 breaks, all caught) and `tests/plant_site_test.tscn` (the rules, the chance by run, the spot geometry, each exclusion with a control floor that HAS a Bulb, the decision kept across
a re-roll / a rest / a save / a new run, the parts plan, the keep-out and the Bulb on the real floor live and as a pan's backdrop, and the real player walking from the stair to all four parts and being held by the real Bulb: the control with the Bulb gone walks on through); `enemy_variety_test` covers the Pod's table and the Bulb's settle line.

**Judgement calls for the owner:** the three chances; the gloop is a slow and nothing more; no Bulb on floor 1; a Bulb floor has no survivors, boss, haven or husk; the Servants near it are skipped; the melee pocket against its body is safe (it cannot strike a body standing against it);
a climber arriving from below steps off on the far side of the Bulb from the parts, but never needs to pass it (they go back down by the stair they came up). **Not done:** no balance re-measure (`docs/NPC_BALANCE.md`, the descent bot: `tools/bot_run` sets only `survivor_rule`, so bots meet no Bulb); (its creaks, burst and splats are recordings of its own since round 60:
`docs/AUDIO.md`); no `PointLight2D`; a save made while standing inside a would-be Bulb spot is not guarded (the physics pushes the player out).

**Round 50z, their answers to the open questions** (each is built in the concept; the Pod's are wired by the round 51d block above, the Bulb's by the round 51e block below): "I actually meant can't. So push would be useless. Additionally, with the pod and bulb, fire should double damage. The bulb needs to have additional health too.
This would also shakeup the item meta, requiring players to find and create molotovs." / "Four would be good, for the big one, they should be bigger, mucusey and gross, and potentially leave a green residue on the floor." / "Correct, sleeping, moving, idle, just not attack." /
"Fantastic" (the size) / "Yes that is good, but potentially, we can include smaller ones higher up less frequently to more frequently, and the big ones only from 12 and down." / "Horizontal is fine, but it should be higher than the player crouch remember".

- **One creature, two sizes, two colourways.** It is B's ivory husk (streaked with wine, dark cracks, a shut bud of dry olive sheaths) in EVERY state except the attack: asleep, idle, alert, walking. `arm_of` (0 .. 1 armed) is 0 unless it is attacking; while it winds up,
  plum floods in over the husk in patches (a second skin, so it spreads like a bruise), the sheaths turn leaf green, the cracks light acid-lime and the bud clenches; on the strike the bud splits open into A's flower and throws; spent, the colour holds, then drains back to ivory
  as the bud closes. It is a TELL as well as a look. In the game it would be baked into the wind-up frames (the strips are prerendered), no shader. (Round 50x flushed it 0.35 when it had seen you; "just not attack" removed that.) Art: `tools/art/enemy_concepts_f.py`; sheets: `tools/art/enemy_concept_sheets_f.py`.
- **THE BULB (big, rooted, boss-like): it can NOT be passed or pushed.** Never moves; 189 x 110 px idle (the shipped spitter is 78 x 78, Joe 80), the bud's mouth 73 px above the floor. A wired one has to block the corridor completely (a solid body on every plane the player can walk on at its spot, and a shove
  that does nothing to it) so it MUST be killed: **extra health**, and **fire does double damage** (to both sizes) - so molotovs have to be found and made, a shake-up of the item meta the owner wants. Because the corridor stays impassable until it dies, it must also ALWAYS be killable
  (robustness rule 6: every state has a way out) - e.g. melee alone can finish it and a molotov's parts are findable on every floor that has one; not decided, and what a floor guarantees of a molotov's parts has not been checked. **The burst is FOUR mucus globs**, lobbed up and out on `scripts/thrown_can.gd`'s own gravity
  (GRAVITY_SCALE 1.44 = 1411 px/s^2; `FAN_B`: an outer flat lob and an inner high one each side, 300-395 px/s up, 0.60-0.71 s in the air, peaking 105-128 px above the floor - the corridor's headroom is 176 - and landing 155 and 98 px to its left and 96 and 157 px to its right - the CONCEPT's numbers: the wired fan is a little wider, 176 and 115 px each side, see the round 51e block). Each is a lumpy
  yellow-green clot about 19 px across (bubbles, dark flecks, a wet highlight, a string or two hanging from the underside once it is clear of the bud). **Where they land they leave a heap of green gloop on the floor** (spreads in about 0.1 s, then stays; the preview GIF fades it only so its loop can restart).
  What the gloop does was left to us and is answered in round 51e: it SLOWS the walk (x0.5), no damage, 25 s.
- **THE POD (small, walking):** the same plant on six woody legs (`tools/art/growth.py`'s wood and leaf greens, so a vine on it and a vine on the wall are the same vine), the roots it pulled out of the floor trailing from the back, the bud turned forward 54 degrees and snapping to 80 to throw one glob (the shipped `spit_projectile`:
  260 px/s sideways; it was LEVEL until round 53b, now lobbed - see "The Pod's spit" below). **102 x 77 px idle** (it was 94 x 61: longer legs, the body lifted, so that the shot is high enough). The glob (radius 5.4 px, about 11 across) leaves **53.7 px above the floor** and its lowest edge is 48.2 px up: it clears a crouching head (43 px, `HEAD_HEIGHT_CROUCH`)
  and hits a standing one (59 px, `HEAD_HEIGHT_STAND`) - the owner: "it should be higher than the player crouch". The shot goes through `spit()` and not `throw()`: `throw()` applies the can's gravity even at vy 0 (the round-50x GIF's glob sagged and vanished after ~0.3 s).
- **THE POD'S CYCLE: THE GLOB LEAVES ON THE OPEN PETALS (round 53b, the owner's second note, after the lob: "the pod attack, the glob coming out and the attack movement on the sprite, they aren't exact. The petals open, and then close. There is a fraction of a second in delay before the actual attack happens meaning the glob comes out when the petals are closed. There's just a timing mismatch, but otherwise it looks fantastic").** Traced live, tick by tick (a Pod 250 px from the real standing player, floor 12): the glob and the **cut** were the same tick. The Attack strip is timed so frame 4 (the open fan) ENDS as the 0.8 s attack beat delivers the spit (`ATTACK_STRIKE`; unchanged), but the base AI switches to Walk in the tick a blow is delivered, so the petals - open for only frames 3-4 - snapped SHUT in the tick the glob appeared, and the strip's own frames 5-9 (the rosette at its widest, then the petals closing) never played at all. And the 1.6 s cooldown made **every second beat a feint**: a whole wind-up that opened the petals and let nothing out (spits at 0.80 s, 2.43 s, 4.07 s, 5.70 s with a feint between each). Both were the owner's "open, then close, then the glob". **Now one cycle is 1.6 s (`CYCLE`):** the 0.8 s wind-up (the base's attack beat, unchanged), the spit as the petals burst open (the strip is put back on `RECOVER_FRAME` 5 in the same tick the base cuts it, so Walk is never drawn), the strip PLAYING ON through the rosette and the closing to its shut last frame, and the bud resting shut out the rest of the cycle (state "attack" for `CYCLE - ATTACK_WIND` = 0.8 s: a shove or a hit still takes it, as in a wind-up); then the chase logic starts the next wind-up IN THAT TICK (no tick of Walk between them). **Every opening lets a spit out**; the gap between spits is 1.6 s (it was 1.63 s: 98 ticks; now exactly 96 ticks = 1.60 s). `monsters.json` -> `spitter.open` ([3, 8]: the frames the petals are open in, from `ATK_PHASES`) is what `tests/pod_test.gd` reads: the spit leaves with the strip on an OPEN frame, the strip is never cut after it, it reaches its shut last frame, wind-ups equal spits, the gap is the cycle, and a shove in the rest sets it free. **Not changed:** the art, the strike frame's timing, the muzzle, the kiting, the range, the damage, the lob. **One edge left:** a spit's cooldown (`SPIT_COOLDOWN` 1.5 s) still bites a wind-up that a shove or a hit restarted within ~0.7 s of the last spit, so that one beat is a feint (the Pod is rarely close enough to be shoved unless cornered).
- **THE POD'S SPIT IS LOBBED, AND IT SPLATS (round 53b; the owner, from the creature GIFs: "the blast comes horizontally but the attack opening is more diagonal, so it looks like the attack is clipping ... arc the attack up and down similar to its larger version. Also the glob of green from that enemy, it just disappears, and seemingly has no animation for when it connects with the hit box"):** the glob leaves the mouth (17.1 forward, 53.9 up, as before) RISING at 24 degrees, the way the open bud points, at the same 260 px/s sideways, tops out, and comes down to 64 px above the floor when it has flown to where the player stood when it was spat (chest and head to a standing player, a hand's breadth over a crouching one); gravity is whatever makes that true for the distance (a far target a lazy arc, a near one a short sharp one). It is flown analytically (as the Bulb's lobs are), so where the picture is is where the hit is, and its nose follows its flight. **What the arc changes and does not:** a player who stands still is hit standing and missed crouching exactly as with the level shot (`tests/pod_test.gd` has the numbers); it is NOT aimed ahead, so a player walking AT the Pod can pass under the top of the arc and a crouch-walk away from it is hit once far enough off (the Bulb's lobs are dodged the same way); a roll goes under it. The hit is a circle (9 px) against the body box (`feet_position()` / `head_top_position()`), not a distance to a point. **Where it ends it SPLATS** (`scripts/spit_splat.gd`, the picture `assets/monsters/spit_hit.png` drawn by `tools/art/creatures.py` `write_spit_hit`, numbers in `monsters.json` -> `spitter.splat`): on a person (BODY, 0.5 s, a child of the player so it moves with them, drawn over them) it flattens, bursts into a ragged star, throws drops back the way it came and sags into two runs; on the floor (FLOOR, 2 s, z 0 like a corpse or the gloop) it squashes into a thin wet film with a crown of drops landing as spots, and thins away. Purely cosmetic: it slows no one (the Bulb's gloop is the slowing thing). Not handled: a lob that comes down beyond a flat's end wall splashes past the wall (the level shot flew on past it too). The alternative the owner offered, turning the bud's strike pose so its opening faces level, was not taken: it would mean redrawing the Attack strip; the lob matches the drawing as it is.
- **Where it grows (the owner's rule; no numbers given - WIRED in round 51e, the numbers are in its block):** the big ones only from floor 12 down (`Overgrowth.GROWTH_TOP_FLOOR` is 12), the small ones higher up as well, rare at the top and commoner the further down. The range is **12 -> 1**: the overgrowth ramps all the way down (the Green is floors 12-6, the Nest 5-1;
  `docs/OVERGROWTH.md`), and round 50x wrongly said "12-6".
- **Death (the owner, 2026-12-05): "defeating a plant enemy, they shrivel up and that's fine. Player can walk past them."** Both shrivel on death (a death animation: the husk dries and curls, the flower folds and wilts - not drawn yet) and the body stops blocking: no collision, the corridor opens. (Built: `enemy_plant.gd` shrivels both; a Bulb's heaps lie their own 25 s and fade whether it is alive or not.)
- **The Bulb's floor and the molotov parts (the owner's answer to "can it always be killed?", 2026-12-05):** "make sure that Molotov parts are on the floor, at least two of each part in case they are spawning in apartments on the other side of the large one. We need to make sure that players have access, though obviously don't make it too easy to find and put together." A molotov is crafted from an `is_bottle` item (the Empty Bottle 024, never the Broken Bottle 023) and Torn Clothes 009 (`Crafting.RECIPES`). So on EVERY floor with a Bulb: **at least two Empty Bottles and two Torn Clothes lie on the corridor floor, on the side of the Bulb the player arrives from** (a flat beyond it cannot be reached), findable but not trivial (out of sight from the arrival stair, not heaped together - how hidden is the owner's dial). The guarantee needs a test that can FAIL (every Bulb floor, every seed: both parts, two of each, reachable without passing the Bulb). The premade molotov (039) keeps its pool weights. BUILT in rounds 51e / 51f (`scripts/plant_sites.gd`, the last block of the 51e section below).
- **Looked at for CLAUDE.md rule 10:** every pose of both sizes at native 1x on contact sheets rendered from the final code (idle, alert, half and full wind-up, the strike frames, the fade; the small one's 8 walk frames), the strike frames at 4x and the globs, strings and heaps at 2x-4x: no head, eye or mouth anywhere, nothing pink, no single-width upright tube with a cap
  (the shut bud is a dome wider than it is tall, the open one a wide rosette), no fluid leaving a tip (each glob is a separate ball, a string hangs from its underside and never from the bud), the heaps are rounded mounds, nothing between the small one's legs. **One thing for the owner's eye:**
  the shut bud on the small one sits at the front of its body and is the one shape that could be read as a head (segmented, featureless, and it opens into a flower).
- **What a wired one needed (all of it done as of rounds 51d / 51e):** for the big one a solid blocking body (no push) with its own capsule and hurt zone (~1.4x Joe's height and ~2.4x his width), extra health, a fire multiplier, four `thrown_can`-style lob projectiles (the 176 px headroom limits the peak) and a residue area; for the small one `spit_projectile` raised to leave 53.7 px up, a feet row and a `WALK_DESIGN_SPEED`;
  for both a lamp for the acid (the Seam's `GLOW` hook), the colour change baked into the wind-up frames, an entry in `CorpseSprite.SCENES`, and the spawn rules above (`Overgrowth.level` and the floor).

## The Bloated splits when it dies (owner idea 2026-12-05; BUILT v1, round 51b - the numbers are first guesses and the LOOK and FEEL are unseen by the owner in play)

Owner: "I've had a thought with the crawler blob, when it dies it should explode into two smaller, weaker, but faster and more dangerous halves. Easy to kill because of their effectively one hit to kill, but still they are dangerous. That would differentiate that enemy design from the standard enemy." Then: "Do the bloated split yes. Then I believe our enemies will be all good and ready."

**What happens.** A Bloated that dies - to a swing, a shot, a burn tick, anything that reaches `_die()` - bursts: `enemy_zombie_crawler.gd` `_die()` then `_burst_into_halves()`. Its Death strip is a burst now (a white swell, the heap tears, 13 gobbets thrown on arcs, the puddle spreads: `tools/art/creatures.py` `_burst_frame`), and at the same instant two HALVES (`scenes/enemy_zombie_crawler_half.tscn`, `scripts/enemy_zombie_crawler_half.gd`) are born in the puddle, one either side of the heap (1 px, then thrown outward for `EMERGE_TIME` 0.6 s at `EMERGE_SPEED` 220 px/s, dying away as the square of the time left: about 44 px), in the Hit pose (the strip's first two frames are a pale flash), unable to act while they are thrown but never immune - a hit in that window kills one. They carry what the heap knew (that it was hunting, and where it last saw the player), squeal (their voice x1.6), then chase.

| | the Bloated | a half |
|---|---|---|
| hit points | its seeded HP x 0.55 (2 on floor 12) | **1**: any hit kills; a blade's 40 % "hangs on at 1 HP" roll is switched off |
| crawl | 26 px/s on the hump (0.25-1.75 x) | **62** px/s on the same hump (a Servant walks at 40, the player at 150) |
| bite | 2 stages, 0.8 s wind-up | **1 stage**, **0.5 s** wind-up (a pair bites one after the other, a beat apart, since round 60: `docs/ENEMY_TUNING.md`) |
| reach | contact floor 60 (+8 from floor 25 down) | contact floor 48 (+8) |
| pounce | from 130 px; coil 0.55 s, leap 0.26 s at 330 px/s, wait 3.6 s, bite 0.25 s after landing | from 120 px; coil **0.35 s**, leap 0.22 s at **380** px/s, wait **2.6 s**, bite **0.2 s** |
| sight | 130 | 150 |
| body | 76 x 30 px drawn at rest (82 x 30 walking, 93 x 32 at the strike), box 80 x 60 | 0.7 of that: 53 x 21 at rest (59 x 21 walking, 65 x 23 at the strike), box 56 x 36 - the same feet line (collision bottom +45, drawn feet 44) |
| strips | Walk 9 fps; Attack timed to 0.8 s | its own six (`ooze_half`); Walk 15 fps (its 12-frame wave in 0.8 s, so the surge keeps in step); Attack timed to 0.5 s (`ATTACK_STRIKE`, checked by `anim_consistency.py`); its Death is the old slump and a smaller puddle |

**The rules** (each has a check in `tests/bloated_split_test.tscn`, which was mutation-checked: breaking each guard in turn turned it red):

- **Keyless.** A half has no `spawn_key`: no kill record, no memory. Leave the floor and come back and the halves are gone (the Bloated's own kill is remembered); `stairwell._capture_follower` skips any keyless body (a keyless follower would have marked `followed_away[""]`); a flat's followers are chosen by scene name and origin, so a half cannot follow through a door either.
- **Final.** It never bursts (`bursts_into_halves` false) and rolls no loot (`rolls_loot` false: the heap that burst rolled its own). It does **count as a kill** (`run_kills`): a Bloated and its two halves are three felled, so +1 Valour per 8 felled gives a quarter-Valour more than before - the owner's call.
- **Capped.** At most `HALF_CAP` **8** live halves on a floor; past it the Bloated simply dies.
- **Safe.** No burst as the tutorial's scripted one. Dead on a wall or a ceiling (burnt, bled) it comes down first, as a blow has always brought it down, and bursts on the floor (round 59). On a balcony the halves are born on the balcony (`ENEMY_PLANE.place`); dead mid-step, body and halves take the nearer line (`EnemyPlane.lay_down`).
- **Fire needs no special case.** A half born into flames catches, is passable while alight, and dies at its first burn tick (1 HP); a burning half still bites double.
- Every number is a named constant at the top of `enemy_zombie_crawler_half.gd` (`HALF_*`, `EMERGE_*`), plus `HALF_COUNT` / `HALF_CAP` in the Bloated's script.

**Looked at for CLAUDE.md rule 10:** every frame of the half's six strips and of the Bloated's new Death at native 1x and 2x on contact sheets (the half's idle, walk, wind-up, lunge, strike, hit and slump; the burst's swell, tear, flight and puddle): rounded heaps, a round toothed mouth that only opens on the strike (as the Bloated's does), no tube, cap, slit or fluid leaving a tip - the gobbets are separate round balls thrown on arcs from the whole heap, never from one point.

**Not done / not measured:** nothing re-measured the fight odds, `docs/NPC_BALANCE.md` or the descent bot (`docs/BOT_RUNS.md`) - every Bloated now costs up to three kills and a brood, and those tables were measured without it. A Bloated recorded dead is still re-laid on re-entry as the standard husk (`CorpseSprite` has no crawler body; the recorded `type` stays "standard" - the puddle is what fell). The halves do not persist across a floor change (decided: keyless) - say if they should wait on the floor for you. For the owner's eye: for about 0.3 s after the burst a half is the same dark oxblood as the puddle it came out of and is easy to lose (the pale flash is only the Hit strip's first two frames). The first-guess numbers above are the owner's to steer after a playtest.

## Not done / owner's call

- No playtest: the bob rate, the heights, the 0.4 share and the speed are first guesses; so are the Seam's light numbers, the beam's damage and drain, the slash's length and the shriek's pitch (a placeholder: no shriek is recorded).
- The collision box is on the floor, so a standing player is stopped by an invisible block under the flyer when it is high; the alternative is raising the box (every feet measurement would then need a flyer exception).
- Art is placeholder for the blob (its Hit / Attack / Death are derived from the same drawing: squash, drive forward, slump and spread); the Seam's drawing is the owner's pick, its Hit is the idle frames flashed white.
- The Seam's flinch under the beam is the Hit strip; no drawn "closing against the light" pose.

## The dive roll (player; owner 2026-11-17 — BUILT v1, the FEEL unplayed)

"A forward roll when running and press crouch… it rolls the player lower so they dive under things. Fully wipes out the stamina bar, just like a push would… roll past an enemy
without taking damage, but it's not a big distance, so if they mis-roll they could end up in a pack of enemies or too close to another enemy with no stamina. Risk v reward."

- **Input**: sprint held + a direction held + the crouch key (`crouch_toggle`). Anything less and the key just toggles the crouch. Not in scavenge stance, hiding, mid-swing / shove / hit, on a balcony or in a cutscene.
- **Cost**: the same as a shove — `WorldState.push_cost()` (16 points of the 100-point bar; Joe 12, Alex 18 — round 54c, `docs/STAMINA.md`), and like a shove it needs that cost PLUS a sliver (`StaminaRules.can_pay`), so a roll can never be what empties the bar. There is no pause before stamina starts back any more: nothing refills it above the reserve line but rest and items. A roll noise as loud as a run.
- **Distance / time**: `ROLL_DISTANCE` 118 px in `ROLL_TIME` 0.46 s, committed (no steering, no stopping), the sheet's 7-frame `roll` stretched to fit.
- **Nothing lands**: `_begin_hit` refuses while `is_rolling`; no swing, shot or shove from inside it. The dead within reach become passable for the whole roll (`_roll_pass_through`; an enemy's `_try_resolidify` waits while the player rolls),
  and firm up again once you are clear — end a roll INSIDE a pack and you are stood among them with an empty bar.
- **Low**: the roll sets `is_crouching`, so a flyer's bite passes over you and the flyer lets you through; the roll ends standing.
- Placeholder: the `roll` frames are the people rig's tuck (`tools/art/player_rigs.py`); no roll sound, no dust, no HUD hint yet. `tests/roll_test` covers the rules.

## Motion review (2026-11-21)

Finding: every kind's Walk played at one fixed 9 fps, but the kinds move at 15-40 px/s, so the drawn feet slid on the floor. The ground a drawn stride covers is `2 x stride x scale / 1.33 s`
(`creatures.step`): standard 27 px/s (moves at 40: ~1.5x too fast), big 15 (25), longarm 9 (38: ~4x), spitter 18 (30).
Fix: `enemy_zombie_standard._sync_walk_cadence` (and the same in `enemy_zombie_big.gd`, which does not extend it) plays a Walk at `|velocity.x| / WALK_DESIGN_SPEED`, clamped 0.3-2.4; an Attack / Hit / Idle plays at 1.0.

| kind | speed | `WALK_DESIGN_SPEED` | cadence at full speed | how it moves, differently from the rest |
|---|---|---|---|---|
| standard | 40 | 27 | 1.48x | upright shamble; steps quicken and slow with its speed |
| big | 25 | 15 | 1.67x | heavy: slow four-legged lumber |
| longarm | 38 | 19 (drawn stride 5 -> 10) | 2.0x | long, wide arm-strides |
| spitter | 30 | 18 | 1.67x | slow stalk, stops to spit |
| crawler (blob) | 26 mean | own rate | - | no feet: it HUMPS - speed follows its drawn wave (`_hump`: 0.25-1.75 x, mean 1), then pounces |
| flyer | 56 base | 56 | 0.3-2.4x | surges, twitches, shriek + lunge dive; its lightning crackles faster in a surge |

`tests/enemy_cadence_test` pins the cadence band for every kind and the blob's hump (mean = its old crawl speed).

Not done / owner's call: a standard's own stumble or stagger gait (it would change the commonest enemy's timing); a footstep sound per kind; the longarm's stride 10 is a first try (look at it moving); speeds themselves are unchanged.

## The bodies (round 59; owner 2026-12-23: "what does need fixing is the dead body of enemies. The asset is unfinished"; 2026-12-24, of the first try: "a bit too angular looking especially at the legs so it just looks a bit shapey and rectangular", "it looks like it has shoes")

- **What was wrong first:** the Servant's and the Deep's body was the standing figure tipped over about its feet, so everything that swung under the floor row was cut off, beside a puddle nobody lay in; the Bloated's puddle ran off its cell; the Chimera was a smear.
- **What was wrong second:** drawn lying down, they were straight bones end to end in flat fills, with dark blocks for feet, square stumps and a pool with a ruled edge.
- **The brush** (`tools/art/creatures.py`): `flow` (a smooth line through points, each with its own half-width), `soft` (one form along it that swells, narrows and bends, lit as one round thing; `over=` casts its shadow on what it lies on). **Limbs and bodies are drawn
  with it, never with `limb` bone by bone.** `bare_foot` / `stood` (a round heel, an arch, a big toe and two smaller ones), `claws`, `_bead` (a small round light), `_crease` (a fold in slack skin). `_puddle` has a near edge as well as a far one, and `set_down` darkens it right under the body.
  A lying body gets no blue rim light from under it (`creatures_hd.rim(under=False)`).
- **The bodies:** `husk_dead` (the Servant on its back, one leg out along the floor, one sunk behind it, an arm flung past the neck; the Overgrown one lies on its own crushed bush), `bulk_dead`, `ooze_dead`, `chimera_dead`; the last four frames of a fall are that very drawing (`fallen`).
- **The falls:** the Servant's knees fold, it sits, it falls back (its getting up played backwards: `GOES_DOWN`). The Deep topples on to its face, its tentacles go out from under it and its lights go out one by one, the lure last (`SINKS`, `BULK_*`: every line of it is given twice, standing and lying).
  The Bloated's skin comes down out of the burst (`BURST_FALLS`), and its gobbets land all over the floor, not on a line. The Chimera still sinks as a picture.
- **The living ones changed too:** the Servant and the Overgrown Servant stand and walk on the same bare feet and soft legs (each foot was a flat dark slab). The Deep's two front tentacles taper; nothing else about the living was touched.
- **The one that gets up** (`husk_rise`, the 21-frame **Rise** strip) IS the dead body until its hand twitches up off its hip, so nobody can tell which of them will. It lies 112-116 px long: `RISER_HEELS` (`enemy_zombie_standard.gd`) and `RISER_W` (`nest.py`) are measured off the strip and `breach_test` fails when they are not.
- **The things that lie in rooms and corridors** from the start are the Servant's own `Dead_Dead` picture (`nest.py`, `corridor_decals.py`); the residents beside them are `tools/art/residents_dead.py` (eight people in what they had on at home; they were a bought pack's 33 px figure doubled).
  About half the rooms with a dead resident have a Servant beside them (35 of 60).
- A killed Bloated or Chimera lies as ITSELF when you come back to a floor (`corpse_kind`). `corpse_scale_test` fails if a body touches its cell's sides, floats, or is missing more than its share of the living figure. The Pod, the Bulb and the Seam were right and were not touched.
- **After changing a body:** `python3 tools/art/creatures.py --regen` (about 35 s), then `tools/art/build_all.py` and `tools/art/corridor_decals.py` (both hold pictures of it), then the import.

## Low things are kicked (round 77)

Owner, killed by a Bloated: *"I was in crouch but I couldn't tell if I was pushing it back or not... as that enemy is low down, the push animation should be a kick."* Two faults were measured: a push while crouched played NO animation (the crouch was asked first), and the shove moved a Bloated 9 px.
- **Which:** whatever is drawn no higher than `KICK_UNDER` 52 px over the floor (`player.lies_low`, read off the drawing, no list of kinds): the Bloated, its halves, the Rot Bloated, anything still lying. Never a person, never what flies.
- **What:** the same button, price and rules as a shove. It stands the player up, takes 0.5 s instead of 0.8, sends the thing about 40 px (`KICK_SPEED`) with a hop and a thud.
- A shove from a crouch now stands the player up too, for every kind. Checked in `crowd_push_test` over seven kinds. The fights were not re-measured (`tools/fight_lab.tscn`).

## They move like animals (round 89; owner 2027-01-01: "it looks feral. I think it should walk like that too"; BUILT, seen in captures, unplayed)

Motion by Pixel Lab (`tools/pixellab/creature_order.py`), put into the strips by `tools/art/creatures_moved.py`, which `tools/art/creatures.py --regen` calls: never edit a strip by hand.

- **The three Servants** (Servant, Overgrown, Rot) live in the low crouch of their attack: they wait in it (`lurk`), prowl in it (`prowl`), rear up and bring both claws down (`attack`), and get up into it (`rise`).
- **They fall FORWARD, on to their faces, like the player** (`fall`), and lie with the head the way they were facing. `RISER_HEELS` in `enemy_zombie_standard.gd` is where the toes of a lying one are; the dead ones painted in breached rooms (`tools/art/nest.py` `_servant_dead`) are the same picture.
- **New walks:** Deep, Bloated, Rot Bloated, the halves, Chimera, Pod. **The attacks of the Bloated, Pod, Bulb and Deep are ours, kept** (the owner's pick). The Chimera's slam is new.
- Each kind's `WALK_DESIGN_SPEED` is the speed its new steps were drawn for, so the feet keep time with the floor.

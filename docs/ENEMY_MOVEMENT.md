# Enemy kinds and how they move (round 49v — BUILT v1; the LOOK and the FEEL unseen by the owner in play)

Owner, 2026-11-17: "ideally we want them moving differently, each enemy type", the crawler as "the blob… pulsates, undulates, moves along the floor toward the player",
and the old bug-like crawler as "a flying enemy that hovers, moves close, moves up and down making melee hard, but gunplay can take it down, otherwise the player
needs to crouch under to pass, and run away". Then, of a first jelly with eyes: "too cute… we need horror, no face, no discernible features, something pulsating,
blisters popping, pink almost flesh-like blobbiness, as it grimly grossly moves toward the player."

| kind | script | the thing | how it moves (the art and the AI) |
|---|---|---|---|
| standard | `enemy_zombie_standard.gd` | the husk | upright shamble |
| crawler | `enemy_zombie_crawler.gd` | **the blob** — a low heap of wet pink lobes, no face, no front | the heap flows: a wave runs through it, it humps forward; lobes swell and sink out of step; blisters rise, burst and spit; the old pounce / wall-nest rules are unchanged |
| flyer | `enemy_zombie_flyer.gd` | **the Seam** (round 50u, BUILT v1; the owner's pick of the three concepts, theme *dimensional boundary failure*) — a heavy black drop with a rift of colour-cycling light down its middle; no limbs, no eyes, nothing orbiting it | hangs a little under head height, bobs, is kicked about by random twitches, lurches in surges; inside 190 px it stops and SHRIEKS (the rift parts, the rings spread), then LUNGES held wide open and bites where it lands; it is a real LIGHT (the stealth code reads it), the TORCH BEAM burns it, and it dies in the air and leaves a SLASH of light that burns for ~6 s; see below. Art: `tools/art/creatures_seam.py` |
| big | `enemy_zombie_big.gd` | the bulk | heavy four-legged lumber |
| longarm | `enemy_zombie_longarm.gd` | **the stretched** (round 50s; PLACEHOLDER art, the owner's brief: *a deformed human, nothing like the other three; pale and baby-faced, the Alien Resurrection Newborn as MOOD only*) — a pale, hairless, wet-skinned thing pulled gaunt and far too tall: a long neck, a big bald domed head with a human eye and a mouth too wide, ribs under thin skin, veins showing blue, two splits across the belly, a tail stub, clawed hands that hang to the floor; ~107 px against Joe's 80 | an ordinary shamble on a long stride (drawn stride 12 design px = `WALK_DESIGN_SPEED` 36); the strike is a chop — both arms rise over its head (the tell), the near one comes down and forward, the hand ending 69 px in front of it (`ATTACK_RANGE` 62). **Round 50w: the owner calls this art "not great" and asked for a body of twisting cord with pincers that reach (Edge of Tomorrow, Erebus); two concepts, the Knot (a heap of rope coils) and the Braid (a twisted cable that stretches), are drawn in `tools/art/enemy_concepts_e.py` (sheets: `tools/art/enemy_concept_sheets_e.py`), NOTHING wired and not picked. **Round 50y: the owner asked for the two combined, no claws, a red tendril striking first and then a white; C is drawn in `tools/art/enemy_concepts_g.py` (sheets: `tools/art/enemy_concept_sheets_g.py`): the Knot's heap with the Braid's cable growing out of it, every cord a plain taper, a LOW straight red lash (~110 px) and then a white one OVER THE TOP (~139 px), so a wired one needs a hurt zone at two heights.** If one is built, its strike is three cords lashing about 119 px (Knot) or 155 px (Braid) from the body against this one's 69, so `ATTACK_RANGE`, the hurt zone and the capsule all change, and its ember light is a lamp like the Seam's.** |
| spitter | `enemy_zombie_spitter.gd` | the heap (the shipped art: a spiked ball on spider legs with a hose for a mouth). **Redesign pending (rounds 50t-50x, concept sheets only, NOTHING wired). Round 50x is the current direction: a PLANT with no face, see "The spitter - the plant" below; what follows is the history.** Rejected so far: the Gullet (the first, the bloom, read as phallic; the Lantern and the Pouch "aren't great"), then the three reptiles of round 50t (the Basilisk, the Frill, the Gila: "too dinosaur like, and not very horror monster"; their code stays in `enemy_concepts_c.py`). **Round 50v, to the owner's brief "violent, otherworldly, and cruel", no animal at all (ALL THREE REJECTED in round 50w: "None of those options work"; the slot is open again):** **A the Weeper** (cruel: a hunched, bruise-coloured thing with a torn grin of small human teeth, its face eaten by its own acid; 57 x 60 px), **B the Ribjaw** (otherworldly: a drowned grey-blue person with no mouth and one human eye whose CHEST is the mouth, the ribs its teeth; 40 x 90, taller than Joe), **C the Dragger** (violent: half a person on two huge arms, ribs torn through the flank with the acid showing between them, the spine trailing; 128 x 61) against the shipped spitter's 78 x 78 (Joe is 80). On all three the acid is a LIGHT in the body that fills before it spits (in the game a small lamp, like the Seam's), thrown from an open jaw (B: an opened chest) in a lobbed arc. A wired one would need a new collision capsule and its own feet row. Art: `tools/art/enemy_concepts_d.py`; sheets: `tools/art/enemy_concept_sheets_d.py` | stands and spits (as shipped). The round-50x plant: the BIG one is rooted and never moves (it lobs a ring of globs straight up and out); the SMALL one walks on six woody legs and spits level |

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
- **THE DIVE**: inside `DIVE_RANGE` 190 px (and outside its bite reach) it stops and SHRIEKS for 0.7 s (the tell: the Attack frames, the rift opening; the standard moan pitched up to 1.35 — a placeholder, no shriek is recorded), then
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
  is the same). Either way the LIGHT only ramps (its colour never steps); what crackles frame to frame is the small drawing at its own rate (Idle 6 fps, Walk 9 fps x the surge, ~16 at the top). No flash rate has been
  measured against any guideline.
- **Where**: corridors only. `WorldState.enemy_type_for` turns `FLYER_SHARE` (0.4) of the crawler slots into `zombie_flyer` (seeded, so a pan backdrop and its live commit agree). Breach rooms,
  revenants and the like still lay blobs (`room.gd` maps `crawler`).
- **Looked at for CLAUDE.md rule 10** (round 50u: 1x contact sheets of EVERY frame of Idle / Walk / Attack / Hit / Death / Dead_Dead and of the slash's Form / Slash / Fade, then 3x of Idle 0, Attack 2 and 4, Death 3 and Hit 2): the mass is a
  rounded dark-violet drop about as wide as it is tall (~29 x 40 px), nothing upright of one width ending in a cap or an opening, no pink anywhere (ice / lilac / mint light on dark violet), the rift is a jagged bolt of light and not a slit with
  lips, the shriek is a burst of arcs and rays round the mass, the death is a white orb that splits the drop into two dark wedges and scatters, the slash is a thin jagged crack of light. The one thing for the owner's eye: a 1-3 px dashed
  bead of light hangs under the drop's point in Idle / Walk (it was in the concept the owner chose).

## The spitter - the plant (round 50x; CONCEPT ONLY, nothing wired)

Owner, 2026-12-05: "I actually am starting to hate that it has a face. Don't give it a face. We need two versions of the spitter. A larger more boss like one that can be gotten past and must be dealt with. The spitter should be plant like
we discussed long ago about making the building look more delayed [decayed] and covered in vines as the play continues. The larger one should be like a larger plant bulb creature that is rooted into the ground that fires out in a quick burst upwards
using the same physics as our bottles and cans. The smaller one, our moving spitter, is the same design but is perched on smaller spider like legs and it is turned around more so it can fire horizontally." Two were drawn (A the Bulb: plum skin,
green sheaths, an open lime flower over a bowl of acid; B the Pod: an ivory husk, a closed bud of dry sheaths). The owner: "Those look amazing" and "Combine A and B, when a bulb and pod fire at the enemy, have them change colour to the A model."

- **One creature, two sizes, two colourways.** Asleep it is B (ivory husk streaked with wine, dark cracks, a shut bud of dry olive sheaths). `arm_of` (0 asleep .. 1 armed) drives the change: 0.35 when it has seen you; while it winds up, plum floods in over the
  husk in patches (a second skin, so it spreads like a bruise), the sheaths turn leaf green, the cracks light acid-lime and the bud clenches; on the strike the bud splits open into A's flower and throws; spent, the colour holds, then drains back to ivory as the
  bud closes. It is a TELL as well as a look. In the game it would be baked into the wind-up frames (the strips are prerendered), no shader. Art: `tools/art/enemy_concepts_f.py`; sheets: `tools/art/enemy_concept_sheets_f.py`.
- **BIG (rooted, boss-like):** never moves; 189 x 110 px idle (the shipped spitter is 78 x 78, Joe 80), the bud's mouth 74 px above the floor. The burst is a ring of six globs lobbed up and out on `scripts/thrown_can.gd`'s own gravity
  (GRAVITY_SCALE 1.44 = 1411 px/s^2): lobs of 322-369 px/s up, 0.62-0.68 s in the air, peaking 122 px above the floor and landing from 83 px to its left to 80 px to its right. A can's own throw (600 up, 228 across) from that height would peak ~201 px up
  and hit the corridor's 176 px ceiling, so the lobs are lower. "Can be gotten past and must be dealt with" is read as: rooted and passable, like the spitter now, but its stretch of corridor is a hazard patch - cross it between volleys or kill it. Not confirmed.
- **SMALL (walking):** the same plant on six woody legs (`tools/art/growth.py`'s wood and leaf greens, so a vine on it and a vine on the wall are the same vine), the roots it pulled out of the floor trailing from the back, the bud turned forward 54 degrees and snapping to 80
  to throw one level glob (the shipped `spit_projectile`: 260 px/s, gone after 360 px; a crouch dodges it). 94 x 61 px idle, release 39 px above the floor.
- **Looked at for CLAUDE.md rule 10:** every pose of both sizes at native 1x on one contact sheet (idle, alert, wind-up half and full, strike, strike fading, and the small one's 8-frame walk) and the sheets at 2x-4x: no head, eye or mouth anywhere, nothing pink,
  no single-width upright tube with a cap (the shut bud is a dome wider than it is tall, the open one a wide flower), no fluid leaving a tip (each glob forms in the bud and is thrown as a separate ball), nothing between the small one's legs. **One thing for the owner's eye:**
  the shut bud on the small one sits at the front of its body and is the one shape that could be read as a head (segmented, featureless, and it opens into a flower).
- **A wired one needs:** its own capsule and hurt zone (the big one is ~1.4x Joe's height and ~2.4x his width), a `thrown_can`-style lob projectile for the ring (the corridor's 176 px headroom limits the peak), a feet row, a `WALK_DESIGN_SPEED` for the walker, a lamp for the acid
  (the Seam's `GLOW` hook), the colour change baked into the wind-up frames, an entry in `CorpseSprite.SCENES`, and a decision on WHERE it grows (the owner's "covered in vines as the play continues" suggests the overgrown floors, 12-6, growing with `Overgrowth.level` - not decided, not built).

## Not done / owner's call

- No playtest: the bob rate, the heights, the 0.4 share and the speed are first guesses; so are the Seam's light numbers, the beam's damage and drain, the slash's length and the shriek's pitch (a placeholder: no shriek is recorded).
- The collision box is on the floor, so a standing player is stopped by an invisible block under the flyer when it is high; the alternative is raising the box (every feet measurement would then need a flyer exception).
- Art is placeholder for the blob (its Hit / Attack / Death are derived from the same drawing: squash, drive forward, slump and spread); the Seam's drawing is the owner's pick, its Hit is the idle frames flashed white.
- The Seam's flinch under the beam is the Hit strip; no drawn "closing against the light" pose.

## The dive roll (player; owner 2026-11-17 — BUILT v1, the FEEL unplayed)

"A forward roll when running and press crouch… it rolls the player lower so they dive under things. Fully wipes out the stamina bar, just like a push would… roll past an enemy
without taking damage, but it's not a big distance, so if they mis-roll they could end up in a pack of enemies or too close to another enemy with no stamina. Risk v reward."

- **Input**: sprint held + a direction held + the crouch key (`crouch_toggle`). Anything less and the key just toggles the crouch. Not in scavenge stance, hiding, mid-swing / shove / hit, on a balcony or in a cutscene.
- **Cost**: the same as a shove — `WorldState.push_cost()` (a full bar for a one-charge character) and `push_recovery_delay()` before stamina starts back; it needs `push_min_stamina()` to begin. A roll noise as loud as a run.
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

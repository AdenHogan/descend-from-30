# The neighbours' bodies (round 60)

**BUILT v1.** Everybody alive in the building but the player: the people behind locked doors (`docs/RESIDENTS.md`), the survivors in corridors and flats
(`docs/NPC_AI.md`), the quests' own (`docs/QUESTS.md`). Owner, 2026-12-24: "Do all the still to do", of the living residents and survivors that "keep the old
bought art until the NPC overhaul", and "not the pixel lab ones": nothing here was asked of Pixel Lab. The figures are drawn by `tools/art/neighbours.py` on Joe's
own frames, already bought and saved in `docs/art_reference/`, so they move exactly as he does and stand beside him as one cast. Seen in engine captures; the feel
of them (speeds, timing) is unplayed.

## Who they are

| Id | Who | |
|---|---|---|
| 1 | a woman with her hair up, a teal cardigan | dealt to anybody |
| 2 | bald, a grey beard, a brown cardigan over checks | dealt to anybody |
| 3 | receding, a goatee, a red dressing gown over striped pyjamas | dealt to anybody |
| 4 | long black hair, a striped jumper | dealt to anybody |
| 5 | an orange beanie, a beard, a green check shirt | dealt to anybody |
| 6 | a grey hood up, tracksuit bottoms | dealt to anybody |
| 7 | a mustard headscarf, a long purple dress | dealt to anybody |
| 8 | a cloud of curls, a yellow jumper, a denim skirt | dealt to anybody |
| 9 | glasses, a white shirt, a red tie | dealt to anybody |
| 10 | cropped white hair and beard, a waistcoat, shirtsleeves | dealt to anybody |
| 11 | a heavy black fringe, a T-shirt with a band across it | dealt to anybody |
| 12 | a red bob, a green jumper, an apron | dealt to anybody |
| 21 / 22 / 23 / 24 | Ethel, her husband, Johnny, the maintenance worker | the quests' own: never dealt to anybody else |

Ids 1-6 are in saved games: **never renumber**. Who may be anybody is written once, in `PEOPLE` / `POOL` of the art script; the game reads it back with
`NeighbourRig.pool()` (`WorldState` and `SurvivorPlan` have no list of their own any more). Anybody can carry anything: what is held is drawn in the hand, so there is no
"look with the stick in its art" now.

**Adding a person:** a head in `tools/art/neighbour_heads.py` (from the front, `HEADS`, and from behind, `BACKS`), a row in `PEOPLE` (skin, hair, what is worn, a build), run
`python3 tools/art/neighbours.py`. It refuses (`--check`, in the gate) a frame that is in pieces, off the floor, cut by its cell, next to nothing, a person who is not 41-51 pixels
tall beside a Joe of 46, and two people more than 45 % alike.

## What they can do

`assets/neighbours/<id>.png`, a row an animation, 64 x 60 a cell, drawn at 1.75 as Joe is; `neighbours.json` has the timings, the ground speed each step is right for, where the fist is in
every frame, where the head's top is.

| Pose | When |
|---|---|
| Idle, Step (45 px/s), Walk (100), Run (178) | standing; the step is chosen from the speed they move at and its pace set so that the feet keep time with the floor; stepping back without turning, it runs backwards |
| Guard, Advance, Charge, Swing | something in the hand, one of the things near: standing with it up, coming on with it up, the blow (it lands on the frame the arm is down, whatever wind-up the script gives) |
| Aim, Shoot | a gun, both hands |
| Down, Crouch, Cower | getting down into hiding and up again; the arms over the head when there is nowhere left to go |
| Hurt, Wounded, Limp, Death, Slump | hit; tending a wound; walking with one; falling; a sitting man going over where he sits |
| Sit, Kneel | the patient; the one who mourns |
| Shout, Plead, Give, Offer | calling for help (or shaking a weapon at you); begging; handing something over; a deal held out |
| Wait, Knock | at the lift with their back to us, now and then looking up at the number over the doors; a fist on them |

What they hold (`held.png`): knife, hammer, sword, gun, golf club, the three bats, drawn at every fifteen degrees, the middle of it on the drawn fist. A bat, a club or a sword is in the hand the whole
time; a knife, a hammer or a gun is in a pocket until it is wanted.

**Round 68 (owner: "unproportional body parts and limbs... horrors from the thing"):** the wind-up of a blow was the widest frames of Joe's run stood up straight, both arms out sideways from a squashed chest: it is an upright body with one arm raised over the head now, for all sixteen. The shout no longer
holds an arm straight out behind the shoulder; the hand held out is a column narrower and shaded; a band across the chest is two rows, not four. The maintenance worker lost his broad build and his yellow band (a yellow collar instead).

## The rig (`scripts/neighbour_rig.gd`)

`NeighbourRig.make(look, item)` is the figure; its parent stands on the floor line. `pose(anim)` (it finds its own way: down before a crouch, up before standing, a blow plays through, being hurt and dying do not
wait), `stride(speed, ready, hurt)`, `swing(lands_after)`, `fall(sitting, found)`, `face(dir)`, `show_held(on)`, `head_top()`: what hangs over a head hangs from the head, never from a raised arm.
Locked by `tests/neighbour_test` (every person, every frame, both ways round); the scripts that use it by `survivor_ai_test`, `resident_npc_test`, `quest_test`.

To look at one in the real light: the capture step `npc:<role>:<weapon|->:<look>:<dx|@x>[:<pose>]` or `resident:<temper>:<weapon|->:<look>:<dx>` (`tools/scene_capture.gd`).

## Whose arms they are (round 61)

Owner, 2026-12-25: "because it's you doing them and not pixel lab, it's clear they suffer from some of those disabled joints". The arms of round 60's fighting and calling poses had been laid by hand. They are Joe's own now, cut from frames he
already has: a guard, a blow and a charge from his run, a levelled gun and a pointing arm from a fist thrown forward in it, arms held up from his climb over the banister (`raised_arms`, `lift` in the script). Guard, Advance, Charge, Swing,
Aim, Shoot, Knock, Shout, Plead and Cower are all rebuilt that way. A waving hand stops beside the head, never above it. Still laid by hand: the arm of the one who waits at the lift with their back to us. **No new hand-made arm poses**: what Joe's frames cannot give waits for Pixel Lab.

## What changed in how they behave (small, all from the taller bodies)

- Running away is faster: survivors 150 px/s (was 100), residents 142 (was 95). At 100 a grown person's run looked like wading. Coming at you is the 95 it was (`resident_npc.CHARGE`).
- A resident who threatens you stands still for about a second and shakes what they hold; it used to walk on through the line.
- A survivor with a gun gives ground facing the thing, gun up; they used to turn their back to it.
- The one who waits at the lift stands in front of the doors with their back to us (x 1046; it stood 45 px to the left and beat on the wall), and turns round to talk.

## Not done

- Voices. They shout in text only.
- What a trader holds out is not in the hand (`palms` in `neighbours.json` has the place for it).
- Turning round is at once: there is no turning frame.
- The people lying dead in rooms are `tools/art/residents_dead.py`'s eight, not these fifteen; a survivor who is killed lies as themself.

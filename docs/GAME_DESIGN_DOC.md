# DF30 — Game Design Doc

> **Canonical, reconciled GDD.** Originally converted from `DF30__GAME_DESIGN_DOC.docx` (the owner's Word
> original, which describes the *early* game and is now historical). **Reconciled with the build on
> 2026-10-10** against the per-system docs and the CLAUDE.md status log.
>
> **How to read it.** Each section says what the game *is now*, tagged **BUILT**, **PARTIAL** or
> **NOT BUILT**, and points at the doc that holds the detail. Where the original GDD said something
> different, the change is recorded in [What changed since the original GDD](#what-changed-since-the-original-gdd).
> What is still to do (leaving narrative to the owner) is in [Outstanding work](#outstanding-work-non-narrative).
> When docs conflict: `STORE_DESIGN.md` and `THREE_RUN_ARC.md` supersede this file; this file supersedes
> nothing — it is the map, the per-system docs are the territory.

---

## 1. Game overview

**Working title:** Descend From 30 (studio credit: Mammoth Games).

A 2D side-scrolling roguelike set in a 30-floor apartment building during a zombie outbreak. The player
descends floor by floor, scavenging, avoiding or fighting what they meet, and spending a small, always-too-small
supply of stamina, items and nerve. **Pillars:**

- **Pressure, not power fantasy.** Zombies are slow but you are fragile; groups are to be avoided; every weapon wears out.
- **Cozy horror.** Warm lamp-light pools against a cool, deep dark; ordinary homes gone wrong. The look is
  *lit by real 2D lights* — the night run is near-black and enemies lurk unseen.
- **Three runs, one building.** A session is three characters over one persistently decaying building
  (morning → afternoon → night). Your earlier characters' choices, deaths and looting are still there for the next one.
- **Sectional identity.** The building is sicker the lower you go and worse the later you come. Floors 21–29 are a
  faded hotel, 11–20 residential, 1–10 institutional; the enemy mix, the dilapidation, the lighting and the
  growth all follow depth and run.
- **Sound is a mechanic.** Everything you do has a loudness; listening at a door or stairwell is the one thing eyes cannot do.
- **Every choice is a trade-off:** safety vs access, combat vs exploration, a key vs a slot, a weapon's last uses
  vs a barricade.
- **It is happening NOW (owner, round 47i).** The event is brand new and sudden — one day, morning to night. Nobody is
  prepared, nobody is in charge, nobody has a name for it yet. The art and text may show *reaction* (panic, blood, a
  barricade of furniture made in a hurry, a HELP sheet, boards nailed up today) and ordinary life interrupted; they never
  show *preparation* (stockpiles, go-bags, supply lists, a survivors' radio room, a map of a safe zone), *authority*
  (evacuation / curfew / quarantine notices, rescue teams' marks, news headlines about it) or *elapsed time* (tally marks,
  MISSING posters, "NO FOOD"). Locked for the art by `tools/art/context_audit.py` (in the gate).

Tech: Godot 4.6, GL Compatibility renderer, GDScript. Targets keyboard + mouse, gamepad, and Android touch
(the owner playtests on an Android phone through the editor; an exported APK is untried).

## 2. Core loop and the session

**Per floor:** arrive → read the corridor (listen at doors and stairs) → decide which apartments to risk →
scavenge, fight, push past, or avoid → spend what you found (heal, repair, craft) → find the way down
(stairs, balcony, elevator) → descend. **Every 5th floor (25/20/15/10/5)** the merchant waits in the elevator;
**every 3rd floor (3…27)** has a maintenance room with a workbench and a fuse box.

**Per session (BUILT — `THREE_RUN_ARC.md`):**

| Run | Time of day | Notes |
|---|---|---|
| 1 | Morning | Bright, lighting barely intrudes; tutorial on Floor 30 (Joe, always). Rarer enemy types appear only on the low floors; no corridor bosses. |
| 2 | Afternoon | Dusk light; infestation has migrated upward; more locks gone, more breaches; fires have climbed a floor; corridor bosses begin. |
| 3 | Night | Near-black; storm; the worst of everything. Its character's end is the end of the playthrough. |

- A run ends when its character **exits through the lobby door** (escape) or **dies**. Either triggers the time
  skip (`WorldState.advance_run()`): a **fresh character** (inventory, health, stamina, wallet balance wiped; upgrades taken from the merchant are kept)
  inherits the **decayed world on the same master seed** — loot depletion, kills' aftermath, opened doors and fire
  scars persist; enemies re-shuffle; locks loosen; more breaches and barricades; fire climbs.
- A session casts **3 of 4 characters**, one per run, in a seeded order (Joe always opens the tutorial run).
  The session ends when the **third** character concludes; the end screen scores the whole playthrough and offers
  one permanent perk (see §5.6).
- Every run **ends** on a card (YOU DIED / YOU SURVIVED, with the run's stats) and **begins** with the same cold
  open: an exterior shot of the tower (three looks — morning / dusk / night — that show *this playthrough's* burnt
  floors), the time card, the character's own line, and the lockout at 3001. Loading a save replays the exterior
  in the save's run. (`OPENING.md`, `TUTORIAL.md`.)
- **Escaping** is a choice: at the lobby door the character *scraps their kit for Valour* or *leaves one upgraded
  weapon by the door* for a future game, then walks out into a white card. Tone: the ambiguous horror-movie ending.

## 3. Tutorial — Floor 30, first run only (BUILT; `TUTORIAL.md`)

Scripted, completable, mostly diegetic. 3001 is sealed forever; 3002 locked; 3003 open; 3004 barricaded + locked;
3005 open. Beats: cold-open lockout → the neighbour in 3003 is a **body that gets up** (a held cutscene, then the
lunge) → **push** → find a weapon (three hidden nodes: junk, bandages, a 6-use golf club) → deterministic 2-hit kill →
the neighbour drops the 3002 key → heal prompt → the **backpack** beat (the pockets overload, the pack is found) →
a stair gate (staged: key → apartments → barricade choice → open) → 3004's barricade is torn down (loud — a corridor
zombie comes from the left stairs and holds until it falls) → *force the lock vs. kill it and snap the club* → 3005
gives a guaranteed Hammer → descend to 29 (one-way on the first run).

- **Round 67:** what to DO is on a card at the top of the screen with the buttons drawn for the device in use, an arrow to the place; every line waits for a press; the neighbour cannot kill a learner.
- Prompts are player-speech dialogue (`HUD.show_dialogue`) and gameplay-pausing teaching beats
  (`TutorialManager`); every line lives in `TutorialManager.LINES`. Wall hints are handwritten blood-text
  (`blood_text.gd`), not popups.
- From run 2 Floor 30 is plain procedural seeding and carries the cold open only. All scripted drops are
  `is_first_run`-gated.
- The original GDD's "forced back to 3003 / forced damage / forced door choice" railroading was deliberately
  replaced by soft herding at the stairs plus the above beats.

## 4. Player systems

### 4.1 Movement, planes and stamina (BUILT)
Side-scroll walk / sprint / crouch on a fixed **feet line (419)**; **depth planes** the player steps between:
the **back plane** (step up to furniture in a flat), the **balcony plane**, and door approach / exit walks.
**Stamina is a depletable resource, like health (round 54c; `STAMINA.md`)** — a 100-point bar that running (3 a second), a combat-pace walk (1 a second),
swings (7 / 10 / 13 by weapon), shoves (16), the dive roll, a rope climb (12) and tearing a flat door's boards (a shove's worth, half with a tool) spend, and that only **rest**
and **items** (the Ice Pack, 25 points a use) refill. The bottom 20 points are the **reserve**: in it, and only in the scavenge stance, the bar refills (4 a second, up to the
line) so the character is never stranded with an unusable bar; running the bar to zero is a **collapse** (about 3 seconds down, the things still reach you). Each character
bends the numbers (Joe cheap shoves, Vivianne a deeper reserve and cheaper running, Alex cheap swings and dear shoves, Amina cheap running). It is a modifier-fold stat (never written directly). **Rest (T):** once
per merchant-floor grant it refills stamina and *the building shifts* (enemies reseed); pried stairwell crossings cost
a rest slot (`STAIR_BARRICADES.md`). Click-to-move / click-to-scavenge, an approach-walk to doors, a Y-pin that
keeps the player on the plane, and an **anti-stuck valve** (holding into a body for 0.5 s phases you through it)
guarantee the player can never be walled in.

### 4.2 Combat (BUILT)
- **Melee** (hammer, golf club, katana, knife, etc.) — a landed swing costs 1 durability; reach is measured
  horizontally with a plane tolerance; hurt enemies blink and are passable but never immune. A knife does 2, a sword 3, a blunt
  weapon 3 and a knockdown (round 60: a blade did 1; `ENEMY_TUNING.md`).
- **Gun** — bullets stack 40 to a slot, an 18-round magazine, a worn-mark system (8 marks, one per 6 rounds),
  reload-on-use, headshots, damaged-gun inaccuracy; gunfire is the loudest thing in the game.
- **Push** — shoves **one** enemy; the Big zombie is passable for a moment instead of stunned; anything that can
  strike you can be shoved and a shove opens the way through the crowd it was aimed into.
- **Throwables** — Canned Food (can), Empty Bottle (shatters), Molotov (item 039: bursts into a splash fire).
  Cans and bottles are noise-and-distraction tools; the Molotov is a weapon.
- **Crowds** fight from ranked positions, not one blob; the player can always fight their way through. They **take turns** (round 60,
  `ENEMY_TUNING.md`): a body rests after its own blow, and the blows from one side fall on a beat (1 s at the top, 0.65 s at the bottom);
  from both sides they come twice as fast. A shove goes to the one whose blow is coming.
- Hits are not instant damage-to-death: the player has six visible health stages (Healthy → Dying), bites hurt,
  burning enemies hit twice as hard, and fire burns whoever goes through it, sprinting or not.

### 4.3 Health and healing (BUILT)
Bandages, ice packs, first-aid kits, painkillers and food heal by amounts that upgrades modify. Health shows as a
living portrait in the bottom-left: the character's own head, six stages (round 75, `docs/CHARACTERS.md` "The face in the corner").

### 4.4 Inventory, the backpack and crafting (BUILT — `BACKPACK.md`)
- **The backpack is an in-world item.** A new game's characters begin with **pockets only** (2 slots, one carried
  freely, a second overloads and halves max stamina) until the pack is found beside 3001 / in 3003; the pack gives **5
  slots + a locked 6th** (the Deep Pockets upgrade unlocks it). Once found it carries over to later characters in the playthrough.
- The pack opens by **kneeling**: a live (real-time) **ring** of the whole bag floats beside the player (on their left; the camera
  eases aside while it is open and back when it closes — `BACKPACK.md` "The frame", round 53k) — any hit
  slams it shut. Ring: click equip, right-click menu (Equip / Use / Drop), drag off the ring to drop, **drag one
  item onto another to craft** (Molotov = Empty Bottle + Torn Clothes; Rope = three Clothes). Items can be taken
  from a loot panel by double-click, E, or by dragging onto the pack button.
- **Item Codex** (journal tab): every item's durability and wear rules, a "???" until first found.
- 39 items (`data/Items.json` is the source of truth; `ITEMS_SHEET.md` is design reference), all with in-house 56×56
  icons and a hover tooltip.

### 4.5 Durability, repair and breakage (BUILT)
Weapons and tools wear and **stay as BROKEN items** (not deleted); a Toolbox (two uses) mends one at a workbench, and only there (round 87); forcing
doors and tearing barricades cost durability; a gun loses a mark per 6 rounds. What is in hand shows beside the
avatar: five pips are its condition (green → red), dim when put away.

### 4.6 The four characters (BUILT — `CHARACTERS.md`, `CHARACTER_STORIES.md`)
Joe (steady all-rounder; cheaper push + melee), Vivianne (endurance, quieter, slower sprint), Alex (exact hearing,
faster listening, cheaper melee — but ~20% more enemies), Amina (luck: better finds; −15% gun hit chance). Traits
are a modifier source in the same stat fold as upgrades. Each character **opens their run on their own cue and
carries a personal quest** (banner + journal). The cast/portraits/names are single-sourced in `WorldState`.

### 4.7 Controls, HUD and journal (BUILT — `CONTROLS.md`)
- One table (`scripts/input_scheme.gd`) builds the InputMap: keyboard + mouse, gamepad, Android touch, four bind
  slots per action, rebindable in Settings, **device-aware prompts** (`[{interact}]` tokens).
- No bottom bar: the HUD floats — the living avatar bottom-left in its stamina arc with what is in hand beside it, no frames (round 75), pack
  button bottom-right, notes + scrap top-right.
- **Journal** (click the portrait / J; round 95): a well-used exercise book lying open over the paused game. You (health, stamina out of its most, traits in numbers, the weapon in hand, upgrades, the day so far, a story behind
  "His story"), Quests (the people as photographs; what to do in one line), Map (ten floors to the open book, drawn in pencil as you see them; pointing at a door, a stair or a floor says what you have learned: heard, seen,
  places left to search, things left behind; `BuildingMap.learned`), Codex (a drawing until found).
- Dev F1 menu (god mode, warp, spawn item, set run / hazard / health, put any quest in any flat…).

## 5. Economy and progression (BUILT — `STORE_DESIGN.md`, `SCRAP_UPGRADES.md`, `PROGRESSION.md`, `PERKS.md`)

Five layers, all feeding **one stat fold** (`base × ∏mult + Σadd`, never direct writes):

1. **Bank Notes + Wallet.** Cash drops as notes; a Wallet item unlocks a counter; the balance is per-run, the
   unlock is cross-run. Dying leaves a **recoverable body** with your notes and kit for the next character.
2. **The Merchant** — one man, in the jammed elevator on floors 25/20/15/10/5 (sheltering when his floor burns).
   Each character's first visit to each merchant: **ONE offer of three upgrades** (pick one, persists across the whole
   arc; "take none" needs a second click), then the shop (seeded stock, a Legendary hold, buy and **sell** 3 items per
   visit). ~40 upgrades incl. drawbacks and the former "run boons" (owner round 48i: upgrades and boons were the same thing).
3. **Scrap + the workbench.** Charred apartments are the main scrap faucet (a scrap node there reads "[E] Take" and
   needs no search); the maintenance-room bench levels a weapon with eight levels (a plain cheap **Reinforce** at Lv2, then
   pick 1 of 2 per level, **Lv5 Legendary**, then Legendary + / ++ / +++), per-weapon **tuning** points, legendary names, **heirloom** tiers gated
   by lobby-door crossings, **special mods** (fire, wound, knockdown…), and **Salvage**.
4. **Boons** — the permanent tier (below): what Valour buys. (The old temporary run boons are ordinary merchant upgrades now.)
5. **Descent Valour** (permanent, the owner's design) — at the session's end each run is scored by depth (+ escape bonus +
   quests, residents aided, the dead felled, things searched, flats looted + what the kit scrapped for at the door); the player may
   buy **one** upgrade taken that session, forever (max 10, tradeable for a 50% refund). Fortune's Favour tilts offers toward
   desirable perks.

The gun cabinet is an *unannounced* quest: a locked cabinet with a guaranteed Lv3 gun, its key carried by a tough
spitter in a breach room on the same floor, or pried with a crowbar (the glass smashes). **Floors 24 and down only, one a
floor at most, on about one floor in four** (owner round 45: two on floor 29 was "too much").

**Loot scales with depth (owner round 45):** the top floors pay less than the basement — a node is less likely to hold anything
(× 0.70 on floor 29, full from floor 15 down), gear is rarer (× 0.40 → 1.0), and one flat holds at most 1 piece of gear on
floors 25-29 and 2 on 17-24. Junk, food, medicine, money, ammo and crowbars are unchanged.

## 6. Enemies (BUILT — `THREE_RUN_ARC.md` escalation table)

The original GDD described one zombie and "other types introduced later". Now:

| Type | Role |
|---|---|
| Standard (the **Servant**) | Slow, pressure in groups. |
| Big (the **Deep**) | Heavy; cannot be stunned; passable after a push. Corridor bosses (runs 2–3) are tougher Bigs that drop fat loot. |
| Crawler (the **Bloated**) | Low, slow, fragile, double damage; **pounces**; "crawler nests" cling to walls/ceilings and drop. **BUILT v1 (round 51b, from the owner's 2026-12-05 idea): when it dies it bursts into two smaller, weaker, faster, more dangerous halves (one hit each; their own quicker bite and pounce) to set it apart from the standard walker - up to 8 live on a floor, not remembered when you leave, no stairs; the numbers are first guesses; see `docs/ENEMY_MOVEMENT.md`.** |
| Long Arm (the **Chimera**) | Reach threat. **BUILT v1 (round 51c; the owner's pick of round 50y's concept C, "Wire it all yeah"; the LOOK seen in engine captures, the FEEL unplayed):** a low heap of oxblood coils with a pale ribbed cable arched over it, no face, no claws. Slow (24 px/s), sees 190 px, 5 health; from 151 px it begins a COMBO: a RED tendril lashes low and straight (lands 0.77 s in, reaches 151 px), then a WHITE one comes over the top in an arc (lands 1.09 s in, reaches 180 px), 1 damage each, then a 0.24 s pause. Every reach is the drawn tip, read off the strips by `tests/chimera_test`. Back off BEFORE the red lash, or roll through it. The player's shove still needs a hand's length (its contact reach). Replaced the Stretched (round 50s). Look and numbers: `docs/ENEMY_MOVEMENT.md` "The long-arm - the Chimera". No balance re-measure yet (the reach is much longer than the Stretched's 62 px). |
| Spitter (the **Pod** and the **Bulb**) | Ranged, **kites**; crouching dodges the spit. **The Pod is BUILT v1 (round 51d; the owner's pick, "Wire it all yeah"; the LOOK seen in engine captures, the FEEL unplayed):** a small walking PLANT with no face - an ivory husk on six woody legs whose bud floods plum and splits open to spit one glob (leaving the bud 53.9 px up, LOBBED since round 53b: up out of the open bud, over, and down to chest height at the player, over a crouching head and into a standing one, and it splats on what it hits or on the floor); fire does DOUBLE damage; it shrivels when killed and can be walked past. **The Bulb is BUILT v1 (round 51e; "Wire it all yeah"; the LOOK seen in engine captures, the FEEL unplayed):** the big one, rooted in the ground, that can NOT be passed, pushed or made passable (it blocks the corridor and has to be killed: the Servant's health x2 + 6, fire does double) and lobs FOUR big mucus globs on the bottles' and cans' physics, coming down 176 and 115 px each side, that leave green gloop which slows the walk to half. **Where plants grow (BUILT, rounds 51e / 51f):** the Bulb only on floors 12 down to 2 (never floor 1, a haven, a husk, a boss floor or a floor with survivors; 0.15 / 0.25 / 0.35 a floor by run, a placeholder), decided once and kept so a rest cannot move it; the Pod in the spitter's slot, rare at the top (0.04 / 0.09 in runs 2 / 3) and commoner lower (0.11 / 0.17), none in run 1; and every Bulb floor has two Empty Bottles and two Torn Clothes lying on the corridor floor on the side you arrive from, outside its ring of globs, spread and mixed. The history: the Gullet, the three reptiles of round 50t ("too dinosaur like") and round 50v's Weeper / Ribjaw / Dragger ("None of those options work") were all rejected; the plant (round 50x) combines A, a plum flower, and B, an ivory husk: ivory in every state until it attacks. **Answered 2026-12-05 and built:** a killed plant shrivels and can be walked past, and every floor with a Bulb has two of each molotov part (Empty Bottle, Torn Clothes) on its corridor floor on the near side (findable, not trivial), so the Bulb can always be killed. Still the owner's: the chances, the gloop's effect, a balance re-measure. Look and numbers: `docs/ENEMY_MOVEMENT.md` "The spitter - the plant". |
| Flyer | **The Seam** (round 50u, BUILT v1; the owner's pick, theme *dimensional boundary failure*): a heavy black drop with a rift of colour-cycling light down it. Hangs a little under head height, lurches, and near you the rift parts wider and it shrieks, then lunges. It is a **real light** (a lone Seam is the only light in a dark corridor and the stealth code sees it), **the torch burns it** (a beam on it is a strong blow, the battery runs x3, by day too) and it **dies in the air, leaving a slash of light that burns for ~6 s** (the fire's own numbers). Accessibility: a **reduce-flashing** option. Look: `docs/ENEMY_MOVEMENT.md`, `docs/TORCH_AND_DARK.md` section 9; tests `seam_test`, `flyer_test`. |

- **Mix, not density:** per-(floor band × run) tables; the infestation **migrates upward** over the arc; LOW floors =
  the swarm, MID = bruisers, HIGH = ranged. A **run-opening grace** keeps floors 29–27 gentle every run: the TOUGH types are thinned there (`RUN_OPENING_EASE`) and, since round 41, the HEADCOUNT is capped too (at most 2 / 2 / 3 corridor dead on 29 / 28 / 27, and no stair enemies on 29–28, at most 1 on 27 — `OPENING_COUNT_CAP`, `OPENING_STAIR_CAP`).
- **Variants:** breach-room leaders (big / crawler nest / long-arm / spitter), **risers** (the dead who get up),
  **revenants** (a killed resident returns stronger in later runs), **stairwell enemies** (one population per staircase;
  rise head-first from the shaft), **followers** (the *same node* chases you across floors, and reaches you 4-8 s after you arrive - round 50m; into a flat after you, and out of it again when it has nothing left to do - round 53j), **doors left ajar** (sometimes, and then something may wander in - round 53j).
- Enemies fight on their own **plane** (floor vs. balcony), burn, remember their state across re-entry, and shuffle
  audibly. All seven kinds are distinct, wired and drawn in-house (rounds 50s-51f: the Servant, Deep, Bloated, Seam, Chimera, Pod and Bulb - `ENEMY_MOVEMENT.md`); an artist's pass would replace the drawings.

## 7. The world

### 7.1 Building and floors (BUILT)
30 floors + lobby, **corridor + 5 apartments** (Floor 30 has 4). **The whole building pans seamlessly 30 → lobby**
(no load screens): stairs pan between contiguous floors; the half-wall in a down stairwell can be **vaulted** (a hurt-risk
drop that lands on the floor below). Stair layout is a pure function of the floor.
- **Corridors** are painted per section / variant / dilapidation / run, dressed per floor (shoe racks, bikes, plants,
  notices), carry live **signs** (floor numbers, STAIRS, door plates), fire scars, wall **sconces** (the real light source),
  and horror marks that only accumulate across runs. Wall paper — memos, safety plates, missing flyers — is a shared kit.
- **Outside the windows** is one city (sky per run, towers, fires, blasts, pixel rain, parallax); the lobby door opens onto the street.
- **Overgrowth** follows depth and time (nothing wild above floor 12) — vines, ivy, ferns, moss, fungus; sways in the wind.

### 7.2 Apartments (BUILT)
Three modules side by side (bedroom, kitchen, bathroom, study, living room, dining room — **30 variants**, each with
run looks, lamps, live details like a dripping fridge or a TV, a window onto the city, a doorway saddle, and a back plane to step up to).
Layout is seeded and stable. **Searched furniture opens** (10 openings on the base modules). Burnt flats look burnt.
**Rooms are laid from a seed** (round 47, all six room types; `docs/FURNITURE.md`): a bare shell plus furniture-as-assets under data-driven logic (no bed in a kitchen); 5 styles a type, no two rooms alike. The story rooms (breach / burnt / the dead / tutorial / the gun-cabinet lodge) stay painted as one picture.
Rooms follow a **locked template** (`docs/blueprints/`) so outside artists can draw to it.

### 7.3 Doors (BUILT)
Open / locked (key) / weak (force, costs durability — a 2-second channel, loud from the first heave) / barricaded
(boards torn off one at a time) / breached (a torn-out doorway) — ten door styles by section. Door states decay across
runs (some locked flats open; more breaches). **What a flat holds follows its door** (round 56, `ITEMS_SHEET.md` "What a door is worth"): barricaded flats carry
twice the weapons and three times the building items and always one piece of gear; open flats half.

### 7.4 Residents (BUILT v1 — `RESIDENTS.md`)
Survivors behind LOCKED doors: **scared** (run, cower, beg), **hostile** (square up, threaten, attack), **trader** (swap
offers). They shout, can be fought, die, and return as revenants. **Since round 64 every one can be talked to:** each is short of one thing; bring it and they are a friend, owe a favour and are
still there in the next run; a trader's whole stock can be haggled over. Their lines are the owner's, in `data/npc_dialogue.json`.

### 7.4b Survivors, allies and the smarter dead (BUILT v1 — `NPC_AI.md`)
People the building still has, placed by context: armed **defenders** holding a stairwell or a door in the corridor, **waiters** by the
lift (bang in threes — the dead hear it), **hiders** crouched at the back of walk-in flats. Every one perceives → decides one of a few NAMED
behaviours → acts, and shows a **tell** over its head (`!` alert, `?` search, `…` fear). **Round 41 — they are theatre:** they swing and shoot at
the dead and the dead bite them, the hit animations all play, but **nothing is wounded and nothing dies from it** and they never run out of rounds
(`AllyCombat.performative`; the half-damage maths is kept behind the switch). **Since round 58 a fight ENDS: unhelped they
are overrun after ~26-40 s of it; helped in time they are saved and owe a favour - a flat guaranteed worth a look, or where they saw the thing you ask for, starred on the map.** A survivor's fate is the PLAYER's doing, never its own: the
exception is a **rescue** — a survivor shouting for help with three slow dead closing in; help them in time and they live (thanks in an item,
scrap or money), ignore them and the dead overrun them, a body later runs will find. **Round 42 — helping makes them permanent (HAVENS):** a
fighting defender the player backs up (two of the dead put down beside them mid-fight) and a rescued survivor stay in every later run, and
their place goes quiet — a helped defender's FLOOR has no corridor dead, no boss and empty staircases from the next run; a rescued hider's FLAT is a
safe room; a rescued survivor also patches the player up (once a run). An unaided survivor is re-rolled per run as before. The dead think a little too: a noise
tells them *where* (they investigate the source, search, give up), losing you sends them to your last-seen spot, a lunge alerts the dead beside
it, and they go for the nearer meal. Placeholder lines (the people are drawn since round 60: `NEIGHBOURS.md`).

### 7.5 The dead and breach rooms (BUILT)
**Since round 88 a breach is an onslaught**: the pack comes from the moment you are in, and more keep coming through the torn door (`docs/ENEMY_TUNING.md` 2c).
**Breach rooms only exist on floors 24 and down** (owner round 45), their packs are 30% smaller (3-6 bodies) and stand at the far end
from the front door, so you are never met on the threshold.
**Breach entrants (round 45b, every breach since round 88):** 3 to 6 more walk in through the torn-out front door, one after another, whether or not you are standing at it. The front door is a drawn wreck from the inside.
Breach rooms are "nests" with a story told in generated art (the door, the kill, the drag); an ordinary flat holds a body
10–22% of the time by run (searchable pockets); corridors have bodies; some bodies **rise**. Fire and breach rules agree
(a burnt breach has no boss).

### 7.6 Hazards (BUILT — `STAIR_BARRICADES.md`)
- **Barricade** — pry with a Crowbar (single-use, ~6 s, loud), or **by hand with no crowbar (18 s, same cost — never a dead end)**; both directions, costs a rest slot and shifts the building.
- **Horde** — a live-enemy stair block (v1; dev-cycle placeholder type).
- **Fire** — a spreading, deterministic sim that creeps within a run and **climbs the building across runs** (LIGHT →
  BLAZE → CHARRED), never on floors 27-30. A light fire is crossed for a burn; a BLAZE cannot be passed on foot: about three Extinguishers,
  a balcony, or one fuse in a maintenance room's **sprinkler panel** (floods one floor within five; `FIRE_SUPPRESSION.md`); charred apartments are
  the scrap faucet; the building warns you; the merchant shelters; flames are the licensed craftpix art, cleaned.

### 7.7 Traversal (BUILT)
Stairs (pan), **balcony descent** (rope/clothes lash or a jump), **banister vault**, **elevator** (maintenance room
fuse box takes 3 fuses → single-use, 5-floor jump in an animated car; `MAINTENANCE_ELEVATOR.md`), the backpack kneel from any plane.
Joe's own drawings (Pixel Lab clips, `JOE_SPRITE.md`) carry the **banister vault** (rounds 53q-53s: the climb, the drop, the
squat or backside-fall landing) and, since round 54a, the **balcony JUMP** with the very same clips (`Y_PLANES.md` "Round 54a");
the balcony's ROPE descent and its slip are still the stand-in (the owner: "We'll fit rope animations in another time").

### 7.8 Light, time and atmosphere (BUILT)
Real PointLight2D lighting on a time-of-day ambient (morning near-fully lit, afternoon dusk, night near-black), sconces
that flicker / blink / die, window and balcony light-beams, a player aura, fire light, storm + lightning + thunder at night,
and descent dimming. Ambient animation (swaying plants, dripping, exit-sign decay) per `MOTION.md`.
**Depth (round 49s, `LIGHT_AND_DEPTH.md`):** rooms and corridors keep shade where light does not reach, furniture and props cast shadows on the wall and (round 49t) on the floor,
a flat's window light pools at dusk and by night, every actor has a contact shadow. **The torch (round 49t, `TORCH_AND_DARK.md`):** the Torch is a real beam you switch on
and off, fed by Batteries; the night's own aura round the player is a small pool, so the dark is dark. **Round 59:** the corridors have relief again (ledges, doors set into the wall, lamps that wash it),
everything that stands has a dark strip under its feet, the painted story rooms throw shadows like the laid ones, the lift car is drawn and the lobby furnished. Every window, stairwell and balcony looks out on one city, the opening's own, three rows deep: the nearest roofs
slide faster as you pass and stand higher the lower you are. No brightness inside was changed.

## 8. Audio, listening and stealth (BUILT v1 — `SOUND_STEALTH.md`)

Sound lives under the hood: every action has a radius (crouch 45 → walk 120 → run 240 → forcing/barricade 420 →
gunshot whole floor). The one player-facing mode is **anchored Listen (R)** at an apartment door or down-stairwell: rooted ~3 s
in real time (any hit or movement cancels, no report), the world greys, red pings pulse faster the nearer the dead are,
and you get a deliberately vague report (a number only for Alex). The roaming "TLOU" listen mode was *dropped* by design.
**Hiding (BUILT v1, rounds 49o-49t and 52e — `STEALTH_SPACES.md`, `TORCH_AND_DARK.md`):** one `[interact]` press hides the player in a wardrobe, a bath, behind a shower curtain,
behind a sofa or an armchair, flat against the wall beside a doorway (on the side the dead are not coming from), or — at night, torch off — in a DARK ZONE (round 52e: a few drawn pools of black, one or two to a night floor or flat, where the lights really are out — and none while a true light is on the screen; the dark elsewhere makes you harder to see but is not a place to hide). A dead thing too
close when you commit has you; one further off shambles past; a searcher that lingers finds you. The dead see less far into the dark and further to a lit torch. PARTIAL: story
(baked) rooms have no furniture to hide in, corridors have only the dark zones, creeping behind furniture as cover and combat from cover are not built.
Audio is CC0: recorded (the creatures' voices, a set for each of the nine kinds, and the fire: **round 60**, `AUDIO.md` "The recorded sounds", unheard) or generated (shuffles, glass, storm, room hums, a tonal opening drone), with Kenney's footsteps and impacts. **Round 46 (`AUDIO.md`):** cleaned of static (pink noise under steep ceilings,
a Master limiter, a gate that measures every file), a recomposed stereo exploration loop, and a **pulse-pounding 140 BPM breach-room track** that takes over while a breach flat's dead stand.

## 9. Risk and resource design

Keys cost slots, weapons are also tools, the last uses of a weapon are a decision, noise near stairwells pulls the dead
across floors, a rest costs a window of safety, fire is both a threat and the biggest scrap faucet, and fresh characters
start with nothing but what the earlier runs left behind. *Pressure, not power fantasy.*

## 10. State model

- **Per-run:** inventory, health, stamina, wallet balance, scrap, the personal-quest stage, `has_backpack`
  (carried over once found), follower, kills/looted tallies.
- **Cross-run (the arc):** `master_seed`, door states, loot depletion, world drops, fire scars + dealt-with sources,
  active merchant upgrades, wallet unlock, player corpses, run chronicle, map memory, revenants, gun-cabinet states.
- **Profile (forever):** Valour, permanent perks, the codex, taught hints, best depth, tutorial-completed.
- All saves go through `WorldState.data_dir()`; persisted dicts use string keys; world generation derives from
  `hash(master_seed + purpose + floor/apartment + current_run)`.

## 11. Quests (status)

The quest list (`QUEST_LIST.md`) is the **design**. The engine now has a **data-driven quest framework** (`QUESTS.md`: `data/quests.json`,
seeded sites, conversations with need-checked choices and effects, outcomes that change the place in later runs, a Quests journal page) with
two quests on it, plus *character personal quests* and *world encounters* that overlap others. Still open: quest-room reservation from the
reshuffle, achievements, and the other quests.

| # | Quest | Status |
|---|---|---|
| 001 | Old Lady Ethel | BUILT v1 — flat quest on the framework; supplied → the turned + a half-strength kit, mercy → she mourns, then a revolver (`QUESTS.md`); placeholder lines |
| 002 | The Shopkeeper (save him on 25) | PARTIAL — the merchant exists on 25/20/15/10/5 **unconditionally**; the elevator-doors rescue, the "dead shopkeeper" hard-run branch and its achievement are not built |
| 003 | The Babysitter | **BUILT v1 (round 69)** — a baby in a pram on a floor 13-26: carry them (half stamina) to a parent 3-10 floors down and their floor is safe in later runs; leave them and the parent is waiting there (`QUESTS.md`) |
| 004 | Power the Elevator | **BUILT v1 (round 68)** — the maintenance worker at the lift on a floor 17-26: three fuses in instalments, one ride ten floors down, lost if you go more than three floors from him unpaid (`QUESTS.md`); placeholder lines |
| 005 | The Prepper | NOT BUILT. **KEPT (owner, 2026-12-26):** played as a joke: they were prepping for an entirely different disaster, started by the government, and do not rule out that the government unleashed a horde of monsters too (`QUEST_LIST.md`) |
| 006 | Into the Breach | **BUILT v1 (round 65)** — a breached flat on floors 7-23, a neighbour cornered at the far end, two or three Servants and a Deep making their way there, a clock, the key, the upgrade Improved Hearing (`QUESTS.md`) |
| 007 | Escort to Safety | **BUILT v1 (round 73, the design is a proposal)** — a neighbour on floors 10-26 walks with you to their own flat 4-6 floors down; one of two upgrades, a safe flat in later runs (`QUESTS.md`) |
| 008, 009, 011 | Stubs | Not designed |
| 010 | Johnny the Gun Guy | BUILT v1 — corridor quest on the framework, floors 10–20; 10 bullets → a Durable Hand Cannon, 20 more → Waste Not or Johnny's Eye, paid in **instalments on a ledger that lasts all three runs** (round 41); the gun is handed over once and never re-issued — a dead player's is lootable from the body (round 42; `QUESTS.md`) |
| — | The Gun Cabinet (unannounced) | BUILT |
| — | Personal quests (Joe/Vivianne/Alex/Amina) | BUILT v1 — one hook each; later stages open |

## 11b. Story mode — two concepts (NOT BUILT; deliberately deferred)

**Order of work (owner, 2026-10-21):** *missions and quests* first, then the **alpha test** and further development, and only
then a story mode. A story mode is **not the focus now**; the concepts are recorded here so nothing built in the meantime
closes a door on either. The two are alternatives — which one (or whether a blend) is the owner's call.

1. **The viral weapon test** (*Resident Evil*). Scientists have been using the building for a viral-weapon test. The dead are
   the result — a test, a leak, or both.
2. **The occult infestation** (*Hellraiser*). Some of the people in the building summoned occult, Lovecraftian nightmares,
   and they have invaded our world. The dead and what lies beneath them are that incursion.

**What this asks of the game today (the rule that keeps both doors open):** at ground level the event is sudden and
*unexplained*. Nothing the player sees now — a notice, a poster, a headline, a line of dialogue — may name a cause (a virus, a
lab, a cult, "the outbreak") or show anyone who knew it was coming. The cause is the story mode's to reveal.

*Suggestions only (mine, not decisions): both concepts have somewhere to land in what exists — the **depth biomes** (30–21 Hotel,
20–13 Rot, 12–6 Green, 5–1 Nest; §A5), the **overgrowth** system and the building's sectional decay read naturally as either a
sealed-off research programme or a thing coming up from below; the **maintenance rooms, fuse box and elevator** are a plausible
home for sealed floors or a ritual floor; the **quest framework** (`QUESTS.md`) and the journal's Quests page are how documents,
witnesses and the "who did this" thread would be delivered; and quest 005 (*The Prepper*) stays as a joke at its own expense (owner, 2026-12-26; §11): a crank who guessed wrong names no cause.*

## 12. Original demo scope (historical)

Original target: floors 30 → 28, one zombie, melee + push, inventory, bandages / weapons / keys, locked / forced doors,
a basic HUD — *excluding* advanced stealth, complex AI, multi-character, upgrades, narrative, quests, NPCs.
**Status:** exceeded on every line. Everything in the exclusion list is now built to some degree except a general
quest system and the deep narrative.

## What changed since the original GDD

| Original GDD said | Now |
|---|---|
| Death → new run from Apartment 3001 (Roommate ×2) | New run begins outside 3001 (never accessible) after an end card and a cold open; Joe's run is the tutorial |
| 4 inventory slots | **Pockets (2) until the backpack is found, then 5 + a locked 6th** |
| Upgrades "do not carry over"; choice of THREE; awarded every 5 floors | **Persist across the arc**; choice of **THREE** (again, round 48i), from the **merchant** at 25/20/15/10/5 (+ weapon upgrades at the bench, Valour-bought boons) |
| Tutorial forces the player back to 3003 / forced prompts | Soft, diegetic herding + paused teaching beats |
| One zombie type | Five corridor types + bosses, leaders, risers, revenants, stairwell enemies, followers |
| Listen = a free roaming sound view ("full stealth postponed") | **Anchored R-listen** at doors and stairwells; noise model built; roaming listen dropped |
| Door states open / locked / weak / barricaded | + **breached**; ten door styles; per-run decay |
| Floor 30 has 4 apartments (tutorial fixed) | Same, first run only |
| Inventory items "weapons, keys, consumables" | + scrap, bank notes, crafting parts, ammo, throwables, fuses, 39 items |
| Session ends on lobby exit or death | Same, but only the **third** character ends it; a mid-arc death leaves a recoverable corpse |
| Healing via consumables only | Same, plus rest (stamina only — the building shifts) |
| Stamina regenerates by itself (walk away and it fills) | **A depletable 100-point resource (round 54c, `STAMINA.md`)**: only rest and items refill it, apart from a small reserve refill (the bottom 20, scavenge stance only) so you are never stranded; running it to zero is a collapse |
| Demo excluded multi-character / upgrades / NPCs / quests | Built, except a general quest system |
| The building's paper and rooms told an outbreak story (EVACUATE / OUTBREAK front pages, a curfew and a quarantine notice, a stores list, a safe-zone map, tally marks, MISSING posters, a prepper's radio room) | **Removed** (round 47i): the event is sudden and happening now — the paper is the building's ordinary notices, the rooms are ordinary lives (a bedsit, a houseshare, a radio hobbyist's study); `context_audit.py` fails the gate if any of it returns |

## Outstanding work (non-narrative)

*Excludes everything the owner is writing or deciding as narrative: dialogue and lore (the tutorial's final lines,
`data/npc_dialogue.json`, journal/story text, finder thoughts, the cat/scream/meow lines, time-card wording, item lore,
the quest stories themselves and their later stages). The quest **mechanics** below are engineering and are listed.*

### A. Gameplay and systems still to build
1. **More quests on the framework** (`QUESTS.md` — 001 Ethel, 003 the Babysitter, 004 Power the Lift, 006 Into the Breach and 010 Johnny are built) — quest 005 and the mechanical halves of
   002 (rescue + hard-run branch); quest-room reservation
   from the building shift ("storied rooms" were never specified); an **achievements**
   system (the shopkeeper hard-run and the pack-less "ultra difficult" run are both specced as achievements).
2. **Barricade-keeper NPC** — seeded groundwork only.
3. **Weapon content** — the **hammer upgrade tree** (placeholder; the owner is writing it), more special mods, merchant-sold
   pre-upgraded weapons, the tier-5 character "dismantle" perk.
4. **Hazards** — fire spreading from door frames onto corridor walls; fire on the ceiling (dropped); fire reacting to
   overgrowth; a fire-elemental enemy (art exists); the horde stair block's own enemy type and tuning; melee noise pulling
   enemies across floors (currently quiet by design); a balcony-route hint when a stairwell is blocked.
5. **Enemies** — a distinct boss silhouette/behaviour; per-type AI beyond the spitter's kiting, the crawler's pounce and the shared
   investigate / search / spot / prey layer (`NPC_AI.md`; fear of fire and flanking built, `ENEMY_AI_TABLE.md`; nothing ever opens a door);
   **depth biomes** (30–21 Hotel, 20–13 Rot, 12–6 Green, 5–1 Nest, each with its own enemy variant — a proposal; the first variant is built, the **Overgrown Servant** on floors 12–6, round 59, and in the flats there since round 62, when every flat on those floors began to grow;
   **the Rot** is built since round 63, floors 20–13 and thinning to 10, with a Rot Servant and a Rot Bloated: `docs/ROT.md`; the Hotel and the Nest are not);
   growth in stairwells, in-run growth, light/shade plants.
6. **Backpack** — drag-to-reorder and stack-splitting on the ring, a quick-use subset, a rummage noise cost, a corpse that
   carries its backpack, a **pack-less mode** (the "ultra difficult" run).
7. **Residents** — voices, balcony-descent backdrop, searchable bodies. (What they hold is in the fist in every pose since round 60.)
8. **Economy** — merchant stock / salvage worth for the Molotov, tooltip/hint wording for throwables, perk effects shown on
   durability in the Codex.
9. **World** — per-floor decals on the lobby; hallway/lobby stair-sign polish; other module variants
   beyond A getting front-layer window furniture; the cat in apartments / the lobby. (Round 45c: every node already reacts at the press — a puff +
   a material sound — and 51 of the 205 have their own animation; the other 154 can be given one in `OPENINGS_45C`.)
10. **Y_PLANES §9** — the agreed placement-grid overlay for positioning things (spec locked, not built).
11. **Arrival hitch — measured in round 59** (`docs/STAIRWELL_LAYERS.md`; CPU only, on the cloud machine with a gate running beside it, so read them as slow): the stair pan builds the next floor in about 45 ms (three frames),
    because the floor you are leaving keeps the scene in memory; walking out of a flat reloads the corridor from disk, about 400 ms, under the door's black. Running costs 1.3 ms a frame in a corridor and 0.7 in a flat. Round 59's depth added
    nothing measurable to any of them (18 corridors and 36 flats, against the tree of round 58). If doors ever feel slow (a phone), hold the corridor's scene in memory; the risk is a resource changed at run time staying changed.

### B. Art still placeholder or missing (see `ART_REQUIREMENTS.md`)
The player's poses with something in the hand, the shove, the roll, listening, knocking, the rope and hiding (the template mannequin, for all four; everything else is drawn: Joe by Pixel Lab, Vivianne, Amina and Alex by code on his frames since round 61, `docs/CHARACTERS.md`; the Pixel Lab order that replaces the stand-ins
and fills the gaps is ready to send, `docs/PIXELLAB.md`);
the creatures' final art (all seven kinds are distinct and drawn in-house since rounds 50s-51f, so this is now an artist's pass, not a missing piece); the **merchant**'s body (reuses the player's sheet; the residents and survivors are fifteen people of their own since round 60, `docs/NEIGHBOURS.md`); the **game logo** (an in-house one is BUILT — `assets/logo/`, `docs/logo/README.md` — wired into the title screen in rounds 48e / 48g (the left column over a live hallway inside the building) and, since round 48n, the opening's title (two layers); whether the project icon uses it was not checked; the studio credit lockup is not drawn); the three
**escape stills** (`assets/escape/escape_<time>.png` — the slot exists, nothing in it); a cat; the maintenance **bench**
art; the extra survivors the art brief anticipates (up to ~8, now 4); per-section **grotesque** environment + enemy art;
final fire/FX (impact puffs, muzzle flash). All in-house art (rooms, corridors, icons, openings, fire, wall paper) was
made to be replaced by an artist working from the locked templates.

### C. Audio
The gunshot, the heartbeat and the shuffles are still synthetic (the creatures and the fire are recorded since round 60); the player makes no sound when hurt; an ambient building tone per time of day; listen
animation audio; resident voices; pack flap/slam, rummage; an opening music cue; more music moods on the claim system (`Game.music_claim` — a merchant, a rest, a boss, the lobby); a loudness / true-peak pass and volume sliders in Settings. (Drawer / door-open / node sounds are built — round 45c/d.)

### D. Platform and verification debt
- **Android:** the exported APK is untried (Godot export template, keystore, `gl_compatibility` on a device, low-end
  performance, haptics, `emulate_mouse_from_touch` device ids); touch sizes and `MIN_HOLD` are first guesses.
- **Gamepad:** never tested on a physical pad (stick feel, dead zones, glyph art, rumble).
- **Controls not built:** gyro (no aiming), a left-handed touch layout, per-button scaling, pinch-to-zoom.
- **Looks verified only headless / under xvfb** (need the owner's eye): the opening (three looks, garden, fog), wall art,
  openable furniture, burnt rooms, the journal, the pack ring, stairwell art, fire, corpse depth, the balcony, the touch
  layout, the HUD at the current zoom.
- **Balance needs a playtest:** scrap curve and Valour prices, upgrade / boon strengths, trait numbers, enemy tables, the
  molotov spawn weight, tutorial pacing, night visibility ("see in the dark" upgrades vs. a dark flat).
- **Stale docs:** (`PLAYTEST_CHECKLIST.md` was written again in round 60, for the game as it is.) `STORE_DESIGN.md`'s "out of scope v1: selling" and `MAINTENANCE_ELEVATOR.md`'s "open questions" were answered by
  later builds (selling, every-3rd-floor rooms, the clamped 5-floor ride) but their text was not edited.

### F. Deferred by the owner
**Story mode** (§11b): the viral-weapon-test and the occult-infestation concepts. Order: missions / quests → alpha test → story mode.

### E. What is *not* outstanding
Core loop, the three-run arc, tutorial structure, all five enemy types, the economy stack, fire / barricade hazards,
traversal (stairs, balcony, banister, elevator), listening and noise, lighting and time of day, journal and chronicle,
controls for three input families, the opening and the run bookends, saves. The suite (66 headless tests) locks them.

## Doc map

| Topic | Doc |
|---|---|
| Three-run arc, time skip, escalation, fires, balcony | `THREE_RUN_ARC.md` |
| Currency, merchant, shop, corpse recovery | `STORE_DESIGN.md` |
| Scrap, workbench, tuning, heirlooms, salvage | `SCRAP_UPGRADES.md` |
| Boons, Valour, permanent perks (generated table `PERKS.md`) | `PROGRESSION.md` |
| Maintenance room, fuses, elevator | `MAINTENANCE_ELEVATOR.md` |
| Stair barricades, hordes, cross-floor noise | `STAIR_BARRICADES.md`, `STAIRWELL_LAYERS.md` |
| Backpack, crafting, codex | `BACKPACK.md` |
| Sound and stealth | `SOUND_STEALTH.md` |
| Hiding places, the dark, the torch | `STEALTH_SPACES.md`, `TORCH_AND_DARK.md` |
| Shade, cast shadows, window pools | `LIGHT_AND_DEPTH.md` |
| Tutorial | `TUTORIAL.md` |
| Characters, personal quests | `CHARACTERS.md`, `CHARACTER_STORIES.md` |
| Residents | `RESIDENTS.md` |
| Survivors, ally combat, enemy intelligence | `NPC_AI.md` |
| NPC / quest numbers, balance findings, suggestions | `NPC_BALANCE.md` |
| Quests (design / how they run) | `QUEST_LIST.md` / `QUESTS.md` |
| Controls (kb/m, pad, touch) | `CONTROLS.md` |
| Opening / exterior | `OPENING.md` |
| Items | `ITEMS_SHEET.md` (reference), `data/Items.json` (source) |
| Y planes and dimensions | `Y_PLANES.md`, `ART_REQUIREMENTS.md`, `blueprints/` |
| Environment systems | `OVERGROWTH.md`, `MOTION.md`, `OPENABLE_FURNITURE.md` |

# Quests — the framework and the first four (BUILT v1, rounds 39 + 65 + 68)

> Owner brief: *"Let's start on quest mechanics, and populating our building with NPCs in contextually appropriate areas."*
> Design lives in `docs/QUEST_LIST.md` (outcomes + rewards per quest, the owner's words). This file is how they RUN.
> **Every `lines` / `label` / `journal` string in `data/quests.json` is a placeholder the owner rewrites** — the keys and
> structure are the contract. People: `docs/NPC_AI.md`. Code: `scripts/quests.gd` (the engine), `scripts/survivor.gd` (the people).

## The model

A quest is DATA (`data/quests.json`): a **giver** standing somewhere sensible, a set of **states**, and a **world** table saying what
the place looks like in later runs. The engine is a small static class, `Quests`.

```
quest := { number, title, kind: "corridor"|"flat", floors:[lo,hi],
           npc{…} | npcs{…}, giver, start, on_giver_died,
           states{ <name>: { journal, lines (or per run {"1":[…],"2":[…]}), choices:[ {label, need{ammo|item}, do[…]} ] } },
           talk_mourn{ run: [lines] },
           world{ <outcome>: { <run>: [ spec… ] } } }
```

### Where it happens (`Quests.site`)
Chosen **once per playthrough**, seeded on `master_seed + "questsite" + qid`, pinned in the quest's state — the same place in all three
runs. `corridor` quests pick a floor in their band and a post (the down-stair or beside a door); `flat` quests pick a floor and an
apartment whose door is **OPEN** (`seed_floor_door_states` pins which are open, and they stay open all arc — the player can always
get in). Both keep off merchant floors and **±3 floors of any fire origin**. A flat quest's flat gets no hider, no resident, no
ordinary dead (`Quests.is_quest_flat`); a corridor giver replaces that floor's random defender.

The fire clearance **relaxes in steps** (`FIRE_CLEARANCE_STEPS` 3 → 2 → 1 floors) rather than giving up: fire origins are ~12% of floors, and two of them
used to rule out a whole 10-floor band, silently dropping a quest from ~1 playthrough in 9. The last step still keeps two floors from an origin
(the worst a later run does there is a LIGHT fire). A giver is **protected until the first conversation** (`Quests.protects`): wounded, never killed.

### The conversation (`talk` / `choose`)
Talking to the giver (`[{interact}] Talk`) starts the quest (a **NEW QUEST** banner + a journal entry) and shows the state's line and its
**choices** as buttons in the speech bubble. A choice may **need** bullets (`{"ammo": 10}`) or an item (`{"item": "007"}`) — a
choice that can't be met is shown disabled with a hint ("need 10 bullets"). Choosing runs its **effects** in order:

| effect | does |
|---|---|
| `take_ammo:N` / `take_item:ID` | removes bullets (across stacks) / one item (fixes the selected slot) |
| `give_item:ID[:n]` / `give_gun:PRESET` | hands over an item / a built gun (`GUN_PRESETS`) |
| `upgrade:ID` | grants a quest-only upgrade (`Quests.UPGRADES` → folded by `WorldState._stat_mods_sources`; saved in `quest_upgrades`) |
| `kill:NPC` | `Survivor.mercy_kill()` on that quest person (the owner's "put him out of his misery") |
| `outcome:NAME` | records the outcome the later runs read |
| `complete` | marks the quest done (banner, `note_quest_completed` → Valour) |
| `ride` | (quest 004) the maintenance worker owes the player a lift ride |
| `banner:TEXT` / `flag:NAME` / `goto:STATE` | feedback line / a once-flag / move to a state |

**Paying in instalments (`pay`, round 41).** A choice can be a *payment* instead of a `need`:
`{"label": "Give bullets ({paid} of {goal})", "pay": {"ammo": 10, "ledger": "gun", "collect": "Take Johnny's gun", "more": "…{left} more…"}, "do": [...]}`.
Whatever bullets the player has (never more than is still owed) go onto a **ledger** in the quest's state (`WorldState.quests[qid].ledger`,
saved, so it outlives the time skips and every character); the button shows where you are, the journal says "(4 of 10 bullets given)",
and the giver says how many are still owed (`more`). The moment the goal is met the choice's `do` runs. The bullets are the giver's once
handed over — **but the instalment that would COMPLETE the price is refused whole while the reward will not fit the pockets** ("No room
to carry it — make space and come back."; nothing is taken, nothing is left waiting). Round 42, owner: *"rewarding someone's death with a
free weapon isn't what we do"* — a gun paid for but not yet collected would otherwise go to the next character if the payer died first.
A `pay` can ask for an item instead (round 68): `{"item": "020", "count": 3, "noun": ["fuse", "fuses"], "ledger": …}`. `complete` always runs last, so its banner reads the state the quest ends on.
(`pay.collect` — "Take Johnny's gun" — only serves a ledger completed before that rule.)

**Never half a trade.** Everything the player must hand over is checked first; if the quest is to GIVE a gun/item and it won't fit
(counting the slots the payment itself frees — `_slots_freed`), the WHOLE choice is refused ("No room to carry it.") and nothing is taken
(robustness rule 5). The giver **dying** (a zombie, a bad fight, the player's hand) moves the quest to its `on_giver_died` state for good,
with a **QUEST FAILED** banner if it had started.

**The quest box (round 68, owner: "too much text overall... It should be just north of centre").** `scripts/quest_banner.gd`: a kicker, the title and the state's `brief` (38 letters at most, `quest_test`); the journal keeps the full line. Its middle rests at y 252 of 648. It waits while a question is open or a bubble hangs
where it would go, and prompts step round it. [Talk] is not shown over a conversation already going on; a line stays 5 s (it was 14), and goes at once on "Not now".

### What persists (`WorldState.quests[qid]`, saved, string keys)
`{started, stage, outcome, done, flags{}, site{}}`, plus `quest_upgrades[]`; people are records in `WorldState.survivors` keyed
`q:<qid>:<npc>:r<run>`. `new_game` clears all of it. The journal's **Quests** page lists every begun quest with its current objective and a
done / failed marker (`Quests.journal_entries` → `character_panel._quest_bbcode`).

### Later runs (`world`, `populate_flat`, `settle_time_skip`)
Run 1 lays the quest's base people. **Runs 2 and 3 read the `world` table by the outcome** ("" = never resolved) and lay specs, each once:

| spec | lays |
|---|---|
| `{npc, mood}` | the person, alive, in that mood (`mourn` → a different line set) |
| `{body}` | the person dead, lying there |
| `{zombies, key}` | N of the dead (keys `q:<qid>:<key>:<i>`; a kill is remembered for good by `settle_time_skip`) |
| `{drop, half, key}` | an item drop, once (`half` = `ItemInstance.heal_scale 0.5` — heals half as much, shown "part used") |
| `{gun, key}` | a built gun drop, once |

## Built quests

### 010 — Johnny the Gun Guy (corridor, floors 10–20)
Johnny holds a post with his own gun (hp 10 — in the show he can't be hurt, see NPC_AI). **Ten bullets** → he hands you a **Durable
Hand Cannon** (`johnny` preset: Lv2, `G_durable`, 6 rounds). Then **twenty more** → he lets you pick one of two quest upgrades:
**Waste Not** (`Q_refund`, `gun_refund` +0.20: a shot has a 20% chance not to spend a round — folded with the gun's own Lucky Bullet in
`player._do_gun_attack`) or **Johnny's Eye** (`Q_crit`, `headshot_bonus` +0.10).

*Round 41 (owner): "we keep it at 10 and 20 but the bullets can carry over. Run 3 is the hardest so working with Johnny is an investment…
Johnny appears anywhere between floor 20 and floor 10 giving players a lot of spread to find ammo across those three runs, but also a lot
of opportunities to use the weapons provided by Johnny."* So: both prices are **instalments on a ledger that lasts the whole playthrough**
(states `offer` → `paid` → `pick` → `done`; ledgers `gun` 10 and `upgrade` 20), and his floor is 10–20 (above him is where you find ammo;
below him is where you use the gun — a floor-20 Johnny leaves nineteen floors to use it on). Johnny is re-created every run, so a payment
made in run 1 is still on his books in run 3. The upgrades are for the playthrough (`quest_upgrades`); **the gun is handed over once, to
the character who completes the price, and never again** (owner round 42: *"If a player dies with it, the run 2/3 players have the chance
to loot it from player 1's corpse… rewarding someone's death with a free weapon isn't what we do"*). It rides the dead character's body
like anything else they carried (`record_player_corpse` → looting it returns the very same Lv2 Durable Hand Cannon); Johnny's state stays
`paid`, so a later character is only ever offered the 20-bullet upgrade. A character who ESCAPES takes it out of the building with them (or
scraps / stashes it at the lobby door — the usual rules). "Not now" leaves the quest open; if you never pay he is simply still there in
later runs and gives nothing. In the show nothing can kill him; if he ever died the quest is `lost` (the legacy fight, `performative = false`).

### 001 — Old Lady Ethel (flat, floors 14–26)
Ethel (host, hp 4) begs; her bitten husband lies (patient — the dead don't go for the dying). Choices: **give a first aid kit**, **give
bandages**, **put him out of his misery**, **leave**.
- **Supplied** → run 1 she thanks you; **run 2** the couple have *turned* (two of the dead in the flat) and the kit is on the floor **at half
  strength** (heals 1 of 3 states, "part used"); run 3 the turned remain.
- **Mercy** → **run 2** Ethel is alive, *mourning* (her own lines) beside his body; **run 3** she is gone, both bodies lie there and a
  **revolver (5 of 6 rounds)** is on the floor.
- **Never helped** → by run 2 the couple have turned.

### 006 — Into the Breach (breach, floors 7–23; `scripts/quest_breach.gd`, round 65)
A third `kind`, **`breach`**: the site is a flat whose door is in pieces (one the building broke open itself, else one this quest breaks open; never a gun cabinet's floor or a two-room flat).
- **When.** It waits. The screams begin in the run in which somebody first comes to the floor (or steps out on the balcony above it), so nobody loses it on a floor they never reached. From then it is that run's event: walk away or die, and the next character finds a body in an ordinary breach.
- **The flat.** The neighbour is at the far end. Two Servants (three from run 2) and a **Deep** that leads them are between you, walking away: at half pace, noticing you at 0.6 of their sight (`EnemyMind.INTENT`), until something turns them. The Deep is nearest the door and carries the flat's key.
- **The clock.** 34 s of one of them being ON the neighbour (`HOLD`; the rescue clock of `Survivor._tick_peril`): about 40 s from the door if nobody interferes. Measured with a simple bot that only swings and backs off, 8 lives a weapon: a new hammer saved them 8 times of 8 with 15-33 s left and was nearly spent;
  a weaker weapon (item 014) broke first in 6 of 8. A knife alone against all of them is death.
- **After.** They live, the diary says to see if they are all right, and what they learnt lying still is **Improved Hearing** (`Q_ears`: listens 40% faster, hears the exact number, as the Super does). From then they are somebody you saved: a quiet flat, a favour owed, a patch-up in a later run.
- The neighbour has no `look` in the data on purpose: they are anybody, one of the building's ordinary faces, drawn per building.
- Every line is a placeholder. Tests: `breach_quest_test`.

### 004 — Power the Lift (lift, floors 17–26; `scripts/quest_lift.gd`, `scripts/lift_panel.gd`, round 68)
A fourth `kind`, **`lift`**: a corridor giver whose post is the lift. Never on a merchant's floor; no other quest shares it and the ride does not end beside a fire while any floor allows that. No waiter stands at his lift.
- **The man.** Works at an open fuse box between the lift and the stairs (the staff rooms' own board: `fuse_box.build_lift_box`; the only fuse box in the building outside a staff room), his back to us; calls out as you come near, turns round when you are close. The fuses you give him sit in it.
- **The deal.** Three fuses, a few at a time, on a ledger that lasts all three characters. Then the lift runs once: **ten floors down**, his voice over the car's speaker. It does not touch the staff rooms' fuse box or its charge.
- **The leash.** From your first word with him in a run until he is paid: a warning at exactly three floors away, and at four he is lost for good. A character who has not spoken to him yet is not held to it.
- **Lost.** Three of the things stand over his body that run. The fuses he had been given lie by him, no weapon does, and his box now takes fuses from the player: the ordinary ride, **five** floors either way. (The sheet says four; `MAINTENANCE_ELEVATOR.md`, later, settled on five for every ride. One rule was kept.)
- **Later runs.** He stays at his post. A ride nobody took waits for the next character; one that was taken costs the next character one fuse.
- **The fuses.** While he waits, a Fuse has twice its weight in a room's pool and a staff room +10 points, within three floors. Measured, that left three findable in one building of six with EVERY flat searched, so five more are hidden in walk-in flats nobody has been in
  (`HIDDEN`, dealt at the first talk of each run and topped back up to five): walk-in flats and staff rooms then held 5-8 in six buildings of six.
- Every line is a placeholder (`hail`, `leash_warning`, `speaker` and the states in `data/quests.json`). Tests: `lift_quest_test`.

### 003 — The Babysitter (baby, floors 13–26; `scripts/quest_baby.gd`, `baby_pram.gd`, `baby_bundle.gd`, round 69)
A fifth `kind`, **`baby`**: a walk-in flat with a pram in it and nobody there. Crying is heard at the door ([listen]) and through it as you pass. It does not draw the things.
- **The question** is put by the pram: take them, or leave them. A baby left behind can still be fetched until the parent has been met or the run is over.
- **Taken** (`carry`): max stamina halved (`QuestBaby.MOD`, a modifier, never a write). **They ride on the player's back, looking over the shoulder** (round 77; owner: *"on the characters back poking out from the shoulder, sort of like banjo and kazooie"*), cut by the stairs with the body, square on the back in every drawing seen from behind. They are having a lovely time:
  a giggle at the blows, a shout of joy at a roll, a leap or a thing going down, a fright when the player is hit (`BabyBundle._mood`; `tools/art/baby.py` draws the faces).
- **The player dies** (round 77; owner: *"Have it bounce off the character in this situation and cry on the floor alone a little distance from the character"*): `scripts/baby_dropped.gd`. They land about 74 px away on the side with room, unhurt, sit and cry until the screen changes; by the next run the parent has them (`settle`).

- **The parent** stands on a floor 3–10 below, seeded; if the player gets past them (lift, rope) they are put lower, so they cannot be missed. They take the baby, and patch the player up (5 health, a full breath): an addition to the sheet, so that a third character's help is worth something too.
- **Died carrying:** the parent found them. It counts as helped.
- **`safe`**, later runs: the parent patrols their own corridor with a gun and the baby. No enemies, no fire; every door on the floor is open; bandages, painkillers, four bullets and 12 scrap lie by the pram each run.
- **Left** (`left`, `told`): the parent is met on their way back up. In later runs (`gone`) they are in the flat, hostile without a word, on a leash the length of the flat. Killed, they leave their bat: legendary, 24 swings against the ordinary 8.
- Each of the parent's faces is one of the ordinary neighbours', dealt by the building. Every line is a placeholder. `quest_banner.gd` makes way when somebody asks a question.
- Of 150 buildings, 8 share a floor with another quest and 1 has the flat behind a broken door. Tests: `baby_quest_test`; the stairs with the baby carried: `BABY=1 tools/stair_border_check.sh`.

### 007 — Escort to Safety (walk, floors 10–26; `scripts/quest_walk.gd`, round 73)
A sixth `kind`, **`walk`**. The sheet had a title only: the design is ours, for the owner to change. A neighbour caught on the wrong floor asks to be walked to their own flat, an open one 4–6 floors down. Its floors are picked last, after every other quest's.
- **Walking with you.** They keep a step behind and come after you by stairs, doors, balcony and lift (`arrive`, `see_off`). A thing near: they get behind you, never past it, and never fight. [Talk]: wait here / come on.
- **Their breath** (`BREATH`, 16 s): spent only while a thing is ON them with you not standing between, and it comes back at half the pace. Out of it, they are lost for good and lie there in later runs.
- **Left behind:** leave a floor while one is on them and they wait there. The same past a barricade they cannot get by, or when you die: the next character can take them on.
- **Home.** On their floor they walk to their door by themselves. They patch you up and teach one of two things for the whole playthrough: **Soft Tread** (`Q_soft`, 25% less noise) or **Even Pace** (`Q_pace`, sprinting costs 20% less).
- **Later runs:** their flat is a safe one with them in it, a first aid's worth of patching up once a run, painkillers and three bullets put by.
- They open nothing and remove nothing. Every line is a placeholder. Tests: `walk_quest_test`; to look at it: the `walker:<stage>:<dx>` capture step.

## The owner's writing: `docs/writing/quest_text.xlsx` (`tools/quest_text.py`)
Every word of the built quests and the everyday lines, a sheet a quest, with a yellow column to write in, a story map, a sheet for new writing and the quests to come. `--write` makes it (never over one with writing in it), `--apply file.xlsx --dry` shows what would go in, `--apply file.xlsx` puts it in and prints what needs a person: words kept in scripts, story notes, new scenes. It refuses an unknown {word}, a quest box line over 38 letters, and a line the game has changed since.
A new quest, state or line needs its row in `STORY` (`--check`, in the gate). After applying, run `quest_test`, `survivor_ai_test` and the quest's own suite, then `--write` a fresh one.

## Testing a quest by hand: F1 → Quests (`scripts/quest_dev.gd`)
Pick the quest, the moment (the start, half-way, or a later run after a given ending), then a floor (Up / Down) and a flat; you are taken to its door. "Go to it as it is" visits the place the building chose. The quest begins again from nothing each time it is put somewhere.
A place that cannot hold it is greyed out with the reason (on fire, the shopkeeper's floor, a gun cabinet, another quest's flat, only two rooms or above floor 24 for a breach). It may go outside its own band of floors. What a giver asks for comes from F1 → Spawn Item. **A new quest needs its row in `QuestDev.MOMENTS`** (`dev_menu_test`).

## Not built yet

- **002 / 005 / 008 / 009 / 011** per `QUEST_LIST.md`; the general
  quest log beyond the journal page, quest-room reservation and achievements are still open (GDD §11).
- Choosing a quest option with a **gamepad or keyboard**: the options are buttons in the bubble (mouse / touch) and nothing focuses them.

Numbers (bullet supply vs Johnny's ask, his survival odds — the survival half is moot since round 41): `docs/NPC_BALANCE.md`. Locked by `tests/quest_test.gd` (site rules + 160-seed coverage, Johnny's trades incl. a full pack refusing the completing instalment whole, the gun never re-issued to a later character and lootable from the dead one's body, upgrades folding into the stat sheet,
Ethel's three outcomes across all three runs, kills remembered, the giver dying, save/load round-trip, the journal).

## What a quest flat sounds like (round 49i)
A flat quest may carry a `listen` line in `data/quests.json` (Ethel's is a placeholder): `Quests.listen_state(apt)` gives the people still alive in it and the dead still in it, and `WorldState.get_listen_report_for_apartment` says the line at the door instead of "silent". The report also hears a rescue under way and a hider (`listen_event_for_apartment`).

# DF30 — Items Sheet

> Converted from `DF30__ITEMS_SHEET.xlsx` (tabs: ITEMS, ROOM_SPAWN_POOLS).
> **NOTE:** the runtime source of truth is `data/Items.json` — this doc is the
> design reference. If they diverge, `data/Items.json` wins in-game; update
> both when changing item design.
>
> Item **031 Empty Wallet** is listed as junk here but is SUPERSEDED by
> `STORE_DESIGN.md`: the wallet becomes functional (unlocks the HUD wallet).
> Bank Notes are planned as a new id in the 03x range.

## ITEMS

| ID | Name | Properties | Durability / Use | Spawn rarity | Description |
|---|---|---|---|---|---|
| 001 | Knife | is_weapon, is_tool | 7 uses | 2.0 | Point sharp end away from user. The knife is a versatile weapon and tool, but its range is limited. |
| 002 | Hammer | is_weapon, is_tool, can_force_lock | 10 uses | 2.0 | Blunt object goes thwack. Hammers are durable tools that make short work of weak locks and zombie skulls. |
| 003 | Sword | is_weapon | 12 uses | 1.0 | Study the blade. Swords are uncommon but make light slicey work of the zombie menace! |
| 004 | Gun | is_weapon | 8 uses, needs ammo; wears one mark every 6 shots | 1.0 | Pew, pew, pew. Have you ever fired a gun before indoors? They make a lot of noise, and noise draws in enemies! |
| 005 | Canned Food | is_throwable | single use, throwable object | 3.0 | You might not be hungry, but a thrown can makes a lot of noise. Could be a useful distraction. |
| 006 | Bandages | is_health_item | single use, heals 2 states | 2.0 | Walk it off! For boo boos and scrapes, the trusty bandage can get you back on your feet. |
| 007 | First Aid Kit | is_health_item | single use, heals 3 states and restores 16 stamina | 1.0 | When a bandage just won't cut it, turn to the first aid kit. It could save your life. If you manage to find one! |
| 008 | Clothes | is_tool | single use | 3.0 | This is no time for fashion, but clothing could provide new opportunities for the descent. |
| 009 | Torn Clothes | is_health_item | single use, heals 1 state | 2.0 | This fabric is no good for making ropes, but they sure could come in handy as a bandage! |
| 010 | Painkillers | is_health_item | 2 uses, heals 1 state and restores 8 stamina each use | 2.0 | Not feeling your finest? Take a chill pill. Or an actual pill. Seriously, it will help. |
| 011 | Ice Pack | is_speed_boost | 2 uses, restores 25 stamina a use (round 54c: stamina is a resource - an Ice Pack is its medicine) | 2.0 | For light sprains and minor injuries, the faithful ice pack has helped many a swollen ankle. |
| 012 | Golf Club | is_weapon, can_force_lock | 7 uses | 1.0 | Get a hole in one… zombie skull! A sturdy club can bash brains and locks, no polo shirt required! |
| 013 | Cricket Bat | is_weapon, can_force_lock | 16 uses | 1.0 | This is no test match, this is survival, and a good cricket bat will make light work of wickets, locks, and skulls. |
| 014 | Baseball Bat | is_weapon, can_force_lock | 14 uses | 2.0 | Batter, batter, swing… The baseball bat is a quality blunt force instrument, perfect for bashing brains and doors. |
| 015 | Flashlight | is_tool | requires battery | 2.0 | Hey, who turned out the lights?! It's shocking that at the end of the world, some people didn't pay their electricity bill! |
| 016 | Bullets | is_ammo | per bullet | 2.0 | You can't pew, pew, pew without the metal and gunpowder. You need pew, you need ammo! |
| 017 | Aluminium Baseball Bat | is_weapon, can_force_lock | 20 uses | 1.0 | Light, sturdy and even more durable than a wooden bat. Aluminium is a real… home run! |
| 018 | Rope | is_tool | single use | 1.0 | You were home playing games, and now you're abseiling to the floor below. You really didn't think this through. |
| 019 | Toolbox | is_tool, can_repair | 2 uses (at a workbench only) | 1.0 | It's like a first aid kit but for items. Need to fix a circuit and get the power back on, or repair an item? YOU NEED TO HAVE YOUR TOOLS! |
| 020 | Fuse | is_tool | single use | 1.0 | Sometimes, a blown fuse is the difference between life and death. Fortunately all building circuit breakers use the same fuses! |
| 021 | Battery | is_tool | single use, holds charge state for power | 2.0 | Who would have thought that the humble battery could be so useful for powering up lights, and elevators. For a time… |
| 022 | Apartment Key | is_key | single use | — | There's a lot of trusting neighbours in this building. |
| 023 | Broken Bottle | is_junk | — | — | Useless junk. The jagged base of a smashed bottle — sharp enough to cut yourself on, not much else. |
| 024 | Empty Bottle | is_junk, is_throwable, is_bottle | — | — | Not much use as it is, but thrown it smashes on the first thing it hits — loud enough to draw the dead to the noise. There will be glass everywhere. |
| 025 | Old Magazine | is_junk | — | — | Useless junk. The crossword is half done. 6 down is Giraffe.. Why did they write Albania?!?!?! |
| 026 | Takeaway Boxes | is_junk | — | — | Useless junk. Whatever was in here, it's long gone. |
| 027 | Dead Plant | is_junk | — | — | Useless junk. Nobody was watering this before the apocalypse either. |
| 028 | Broken Remote | is_junk | — | — | Useless junk. No batteries, no signal, no use. |
| 029 | Pile of Paperwork | is_junk | — | — | Useless junk. Oh, okay, well, that's a lot of bank statements. Wow, that's a lot of debt! |
| 030 | Old Shoes | is_junk | — | — | Useless junk. Wrong size anyway. |
| 031 | Empty Wallet | is_junk → **becomes functional Wallet** | — | — | Useless junk. Money means nothing now. *(Superseded: see STORE_DESIGN.md — unlocks the HUD wallet.)* |
| 032 | Broken Umbrella | is_junk | — | — | Useless junk. Wasn't much use before the world ended either. |

## ROOM_SPAWN_POOLS

Spawn weights per room module (0 = never spawns there):

| ID | Name | bedroom | kitchen | bathroom | study | living_room | dining_room |
|---|---|---|---|---|---|---|---|
| 001 | Knife | 1 | 2 | 0 | 0 | 0 | 2 |
| 002 | Hammer | 1 | 1 | 0 | 1 | 2 | 1 |
| 003 | Sword | 1 | 0 | 0 | 1 | 1 | 0 |
| 004 | Gun | 1 | 0 | 0 | 1 | 1 | 0 |
| 005 | Canned Food | 0 | 3 | 0 | 0 | 0 | 3 |
| 006 | Bandages | 2 | 0 | 3 | 1 | 0 | 0 |
| 007 | First Aid Kit | 0 | 0 | 2 | 0 | 0 | 1 |
| 008 | Clothes | 3 | 0 | 1 | 0 | 1 | 0 |
| 009 | Torn Clothes | 2 | 0 | 1 | 0 | 1 | 1 |
| 010 | Painkillers | 1 | 0 | 2 | 1 | 0 | 0 |
| 011 | Ice Pack | 2 | 2 | 3 | 1 | 1 | 2 |
| 012 | Golf Club | 1 | 0 | 0 | 0 | 2 | 0 |
| 013 | Cricket Bat | 0 | 0 | 0 | 1 | 2 | 0 |
| 014 | Baseball Bat | 1 | 0 | 0 | 0 | 2 | 0 |
| 015 | Flashlight | 2 | 1 | 1 | 2 | 1 | 1 |
| 016 | Bullets | 1 | 0 | 0 | 1 | 1 | 1 |
| 017 | Aluminium Baseball Bat | 1 | 0 | 0 | 0 | 1 | 0 |
| 018 | Rope | 1 | 0 | 0 | 0 | 1 | 0 |
| 019 | Toolbox | 0 | 1 | 0 | 1 | 0 | 1 |
| 020 | Fuse | 0 | 0 | 0 | 2 | 1 | 0 |
| 021 | Battery | 2 | 1 | 1 | 3 | 1 | 1 |
| 022 | Apartment Key | 0 | 0 | 0 | 0 | 0 | 0 |
| 023 | Broken Bottle | 2 | 3 | 2 | 1 | 2 | 2 |
| 024 | Empty Bottle | 1 | 3 | 1 | 1 | 2 | 3 |
| 025 | Old Magazine | 3 | 0 | 2 | 3 | 3 | 1 |
| 026 | Takeaway Boxes | 1 | 3 | 0 | 1 | 2 | 3 |
| 027 | Dead Plant | 2 | 1 | 0 | 2 | 3 | 2 |
| 028 | Broken Remote | 2 | 0 | 0 | 2 | 3 | 1 |
| 029 | Pile of Paperwork | 1 | 0 | 0 | 4 | 1 | 2 |
| 030 | Old Shoes | 3 | 0 | 2 | 0 | 1 | 0 |
| 031 | Empty Wallet | 2 | 1 | 1 | 2 | 2 | 1 |
| 032 | Broken Umbrella | 1 | 0 | 0 | 1 | 2 | 1 |

> **Items added after this snapshot** (see `data/Items.json` — the runtime
> source of truth — for full flags + spawn weights):
> - **033 Bank Notes** (`is_money`) — see `docs/STORE_DESIGN.md`.
> - **034 Screwdriver** (`can_force_lock`, 5 uses).
> - **035 Crowbar** (`is_tool, is_crowbar`, single-use/consumed) — pries open a
>   barricaded stairwell; **not** a weapon. See `docs/STAIR_BARRICADES.md`.
> - **036 Fire Extinguisher** (`is_tool, is_extinguisher`, 5 uses) — groundwork
>   for the future fire hazard (put out a stairwell blaze). Not yet functional.
> - **037 Scrap Bag** (`is_scrap`) — see `docs/SCRAP_UPGRADES.md`.
> - **039 Molotov Cocktail** (`is_throwable, is_molotov`, single use, rarity 1, stacks x3 like a can) — a lit-rag bottle.
>   Thrown with the can's throw (either stance); it SMASHES on the first thing it touches (fragile, like the Empty
>   Bottle) and bursts into a splash fire (`MolotovFire`, ±105 px, ~12 s). CRAFTED from an Empty Bottle (024, never the
>   Broken Bottle 023) + one Torn Clothes (009) by dragging one onto the other in the backpack ring (`Crafting`), or found
>   premade (weights: kitchen/study/living/dining 1, bedroom/bathroom 0). See CLAUDE.md "MOLOTOV".
> - **038 Gun Cabinet Key** (`is_key`, single use, never spawns in a pool) — carried by the tough
>   spitter in a boss-less breach room; opens its floor's gun cabinet (target `cab:<apt>`, so it
>   never opens a front door). Icon: a small brass key on a manila tag (`tools/art/item_icons.py`). Also opens with
>   a Crowbar (035). See CLAUDE.md "THE GUN CABINET".

## What a door is worth (BUILT, round 56; owner 2026-12-22)

"I rarely need to go into barricaded flats meaning a balance change is needed. Less high profile items and weapons being found in unlocked apartments… certainly a higher percent chance of better loot and building loot in barricaded apartments."

The table is `WorldState.DOOR_LOOT`, by the door a flat had **before the player broke in** (`WorldState.door_was`, saved):

| Door | Weapons | Building items | Fuses | Junk | Least chance a node holds something | Extra gear over the floor's cap |
|---|---|---|---|---|---|---|
| Open | x1 (0.5 until 2026-12-26) | x0.5 | x0.25 | x1 | the run's own | 0 |
| Shut (force it) | x1.1 (0.75 until 2026-12-26) | x0.75 | x0.5 | x1 | the run's own | 0 |
| Locked | x1.25 | x1.25 | x1 | x0.8 | 50 % | 0 |
| **Barricaded** | **x2** | **x3** | **x1.75** | x0.4 | **62 %** | **+2** |
| Breached | x1 | x1 | x1 | x1 | the run's own | 0 (its leader carries the reward) |

- **Building items** = what is used on the building, not on the things in it: Fuse, Crowbar, Toolbox, Screwdriver, Fire Extinguisher, Rope (`is_building_item`).
- A barricaded flat that would have dealt no gear **always holds one piece** (`room._stock_barricaded_flat`), except a charred one. It is decided once and kept (`WorldState.flat_stock`, saved): a rest re-rolls the seed and must not deal a second.
- **2026-12-26** (owner: "we do need to increase the rates of weapons in those rooms too. Screwdrivers are not super common"): the weapon odds above; the Screwdriver's pool weight doubled (2 in kitchens, studies and dining rooms), never thinned by the door or by height, and it no longer takes a weapon's place under a flat's gear cap; weapons on floor 29 are 0.60 of full weight (0.40). **The first weapon:** every character after the tutorial finds one plain blunt weapon in one of floor 30's open flats (`room._arm_opening_flat`), even where the one before searched everything. Measure the top floors with `tools/opening_census.tscn`.
- A Crowbar is never made rarer; floors 28-29 keep the plain odds behind open doors (a fresh character arrives there with nothing).
- Fuses move behind barricades but the building's total stays level (about 27 expected over three runs, before and after).
- Once a run, the first barricaded flat the player walks up to gets a line saying it may be worth it (`door.gd`; placeholder wording).
- Measured, 150 real flats a row: a barricaded flat holds 2.1 weapons and 1.1 building items (90 % have a weapon, 67 % a building item); an open one 0.6 and 0.2 (40 % / 18 %); every flat paid 0.84 and 0.23 before.
- Re-measure: `godot --headless res://tools/door_loot_census.tscn -- --n=150 --only=barricaded` (the `breached` row is the plain odds every flat paid before). Pinned by `tests/door_loot_test`.

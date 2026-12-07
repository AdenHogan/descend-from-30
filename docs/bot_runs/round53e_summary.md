## need — 4 playthroughs

| run | n | deepest floor: min / median / mean / max | reached lobby | died | stuck/timeout | median time (s) | median kills |
|---|---|---|---|---|---|---|---|
| 1 | 4 | 20 / 22 / 22.5 / 25 | 0 | 4 | 0 | 774 | 36 |
| 2 | 4 | 20 / 22 / 22.0 / 25 | 0 | 4 | 0 | 844 | 38 |
| 3 | 4 | 22 / 24 / 23.5 / 25 | 0 | 4 | 0 | 487 | 32 |

Reach curve (characters that got AT LEAST as deep as each floor; 30 = everyone):

| run | floor ≤29 | floor ≤25 | floor ≤20 | floor ≤15 | floor ≤10 | floor ≤5 | floor ≤1 | lobby |
|---|---|---|---|---|---|---|---|---|
| 1 | 4 / 4 | 4 / 4 | 1 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 |
| 2 | 4 / 4 | 4 / 4 | 2 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 |
| 3 | 4 / 4 | 4 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 |

Deaths by floor: 4×f25, 1×f24, 1×f23, 2×f22, 1×f21, 3×f20

What stood near at death: spitter,standard ×3; flyer,standard ×2; standard ×2; crawler,standard ×1; longarm ×1; crawler,crawler_half ×1; crawler,flyer,standard ×1; crawler,longarm,standard ×1

Time alive before death: median 609 s, range 406–1207 s

Barricaded stairwells met: 6 across 12 character-runs (0.5 per run); 3 runs ended within 3 floors below their last one.

Kit wear (over 12 character-runs): first hammer broke by floor 28 (median, 5 runs); both hammers broke by floor 28 (5 runs); gun empty by floor 26 (9 runs).

Stage-hits absorbed per character-run: median 14 (min 11, max 21); first aids used: median 3. (Health is five stages and a first aid restores three, so a character that spends both kits and dies has absorbed 11.)

Merchant floors entered: f25 ×12, f20 ×3; upgrade picks taken: 7.

Upgrades taken: Second Wind ×1; Night Eyes ×1; Marathoner ×1; Brawler ×1; Rage ×1; Crushing Blows ×1; Catch Your Breath ×1

Hardest floors (stage-hits per entry, floors entered ≥3 times): f20 9.0/entry (3 entries, 3 deaths); f25 5.5/entry (12 entries, 4 deaths); f21 5.5/entry (4 entries, 1 deaths); f24 2.8/entry (8 entries, 1 deaths); f23 1.7/entry (7 entries, 1 deaths); f22 1.3/entry (6 entries, 2 deaths); f26 1.2/entry (12 entries, 0 deaths); f28 0.8/entry (12 entries, 0 deaths)

### need — scavenging

Over 12 character-runs the bot went into **220 apartments** and **20 maintenance rooms** (18.3 flats and 1.7 staff rooms per character).

Per flat: 21 s inside (median; 0–69), 3.8 nodes opened, 2.3 of them held something, 1.2 dead met at most at once; the bot took at least one hit in **21 of 220** (10%).

| run | flats | s inside (median) | nodes opened / flat | items shown / flat | dead met / flat | kills / flat | stage-hits / flat | flats with a hit |
|---|---|---|---|---|---|---|---|---|
| 1 | 53 | 44 | 6.3 | 3.06 | 1.5 | 1.7 | 0.13 | 11% |
| 2 | 83 | 28 | 4.1 | 2.57 | 1.3 | 1.4 | 0.33 | 9% |
| 3 | 84 | 14 | 1.9 | 1.57 | 1.0 | 1.0 | 0.19 | 8% |

By how the door stood: open — 168 flats, 0.10 hits, 1.2 kills, 1.2 dead met; shut (forceable) — 25 flats, 0.12 hits, 1.6 kills, 1.2 dead met; shut (locked) — 23 flats, 0.43 hits, 1.3 kills, 1.1 dead met; breached — 3 flats, 7.00 hits, 3.7 kills, 4.7 dead met; barricaded (forceable) — 1 flats, 0.00 hits, 0.0 kills, 0.0 dead met

How the flats ended: all searched ×199, ? ×19, left hurt ×1, warned off by a resident ×1

**What the nodes held** (537 items shown across 872 nodes opened — 62% of nodes held something):

Scrap Bag ×47 (taken 47); Torch ×43 (taken 0); Tinned Food ×40 (taken 1); Battery ×35 (taken 0); Bullets ×33 (taken 29); Clothes ×27 (taken 2); Bank Notes ×20 (taken 19); Bandages ×20 (taken 5); Hammer ×20 (taken 5); Broken Bottle ×20 (taken 0); Toolbox ×17 (taken 1); Ice Pack ×17 (taken 0); Torn Clothes ×17 (taken 2); Baseball Bat ×15 (taken 4)

Why things were left: bag full ×333, not worth a slot ×51

Finds per flat entered: weapons 0.30 · bullets 0.15 · first aid / bandages / painkillers 0.17 · keys 0.05 · scrap bags 0.21 · cash 0.09 · empty wallets 0.01 · crowbars 0.03 · fuses 0.06

| band | flats | items shown / flat | weapons / flat | bullets / flat | heals / flat |
|---|---|---|---|---|---|
| high 21-29 | 213 | 2.44 | 0.30 | 0.15 | 0.17 |
| mid 11-20 | 7 | 2.57 | 0.43 | 0.14 | 0.29 |

Doors the bot did NOT go through (239): barricaded ×90, needs a weapon with 3+ uses ×83, locked, no key, nothing to force it ×43, barricaded, weapon too worn ×8, breach room, unarmed ×8, too hurt to go in, nothing to heal with ×5, breach room, hurt ×2

**Economy per character** (end of the character's life): scrap median 24 (max 667), notes median 28 (max 209); workbench upgrades 17, tunings 0, salvaged 13; shop: 7 visits, 1 things bought, 25 notes spent, 0 sold.

What stopped a weapon going up a level at the bench: “Need 50 scrap — you have” ×9, “Need 30 scrap — you have” ×5, “Needs a spare Lv1 Gun.” ×5, “Needs a spare Lv1 bat, c” ×2

### need — coverage

Exercised: an apartment door entered ×221, a shut door forced open ×26, a locked door forced ×22, a key used on its door ×1, a barricaded door torn open ×1, a breach room entered ×3, a scavenge node searched ×884, an item taken from a node ×153, an item left on a node ×384, an item put down for a better one ×58, a world drop picked up ×71, a set-back node reached ×409, scrap taken from a burnt flat ×77, a maintenance room entered ×20, the fuse box used ×3, a fuse fitted ×4, the workbench opened ×20, a weapon upgraded ×17, a broken item salvaged ×13, the merchant's shop used ×7, something bought ×1, the gun reloaded from the bag ×10, a Molotov thrown ×2, a crowbar handed over ×6

**Never exercised in this configuration:** the elevator powered, the elevator ridden, a weapon tuned, something sold, something mended with a toolbox

### need — anomalies and engine errors

No anomaly was raised by the watcher or the bot in 4 playthroughs.

The run logs held no engine errors (SCRIPT ERROR / ERROR) beyond the exit-time leak notices.

## safe — 4 playthroughs

| run | n | deepest floor: min / median / mean / max | reached lobby | died | stuck/timeout | median time (s) | median kills |
|---|---|---|---|---|---|---|---|
| 1 | 4 | 20 / 22 / 22.5 / 25 | 0 | 4 | 0 | 739 | 36 |
| 2 | 3 | 23 / 24 / 24.0 / 25 | 0 | 3 | 0 | 529 | 27 |
| 3 | 3 | 22 / 24 / 23.7 / 25 | 0 | 3 | 0 | 401 | 26 |

Reach curve (characters that got AT LEAST as deep as each floor; 30 = everyone):

| run | floor ≤29 | floor ≤25 | floor ≤20 | floor ≤15 | floor ≤10 | floor ≤5 | floor ≤1 | lobby |
|---|---|---|---|---|---|---|---|---|
| 1 | 4 / 4 | 4 / 4 | 1 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 |
| 2 | 3 / 3 | 3 / 3 | 0 / 3 | 0 / 3 | 0 / 3 | 0 / 3 | 0 / 3 | 0 / 3 |
| 3 | 3 / 3 | 3 / 3 | 0 / 3 | 0 / 3 | 0 / 3 | 0 / 3 | 0 / 3 | 0 / 3 |

Deaths by floor: 3×f25, 3×f24, 1×f23, 1×f22, 1×f21, 1×f20

What stood near at death: standard ×3; crawler,flyer,standard ×2; flyer ×1; crawler,standard ×1; spitter,standard ×1; flyer,standard ×1; crawler,longarm,standard ×1

Time alive before death: median 519 s, range 389–1219 s

Barricaded stairwells met: 6 across 10 character-runs (0.6 per run); 3 runs ended within 3 floors below their last one.

Kit wear (over 10 character-runs): first hammer broke by floor 29 (median, 3 runs); both hammers broke by floor 29 (3 runs); gun empty by floor 25 (9 runs).

Stage-hits absorbed per character-run: median 14 (min 10, max 17); first aids used: median 3. (Health is five stages and a first aid restores three, so a character that spends both kits and dies has absorbed 11.)

Merchant floors entered: f25 ×10, f20 ×1; upgrade picks taken: 7.

Upgrades taken: Second Wind ×2; Marathoner ×2; Night Eyes ×1; Soft Soles ×1; Catch Your Breath ×1

Hardest floors (stage-hits per entry, floors entered ≥3 times): f25 5.1/entry (10 entries, 3 deaths); f23 3.0/entry (4 entries, 1 deaths); f26 2.4/entry (10 entries, 0 deaths); f22 2.0/entry (3 entries, 1 deaths); f24 1.6/entry (7 entries, 3 deaths); f27 0.9/entry (10 entries, 0 deaths); f29 0.4/entry (10 entries, 0 deaths); f28 0.2/entry (10 entries, 0 deaths)

### safe — scavenging

Over 10 character-runs the bot went into **158 apartments** and **14 maintenance rooms** (15.8 flats and 1.4 staff rooms per character).

Per flat: 22 s inside (median; 0–69), 3.8 nodes opened, 2.1 of them held something, 1.3 dead met at most at once; the bot took at least one hit in **15 of 158** (9%).

| run | flats | s inside (median) | nodes opened / flat | items shown / flat | dead met / flat | kills / flat | stage-hits / flat | flats with a hit |
|---|---|---|---|---|---|---|---|---|
| 1 | 52 | 44 | 6.5 | 3.08 | 1.5 | 1.8 | 0.15 | 13% |
| 2 | 48 | 21 | 3.8 | 1.98 | 1.3 | 1.4 | 0.08 | 4% |
| 3 | 58 | 11 | 1.5 | 1.24 | 1.0 | 0.9 | 0.41 | 10% |

By how the door stood: open — 122 flats, 0.23 hits, 1.3 kills, 1.3 dead met; shut (forceable) — 18 flats, 0.17 hits, 1.6 kills, 1.2 dead met; shut (locked) — 17 flats, 0.29 hits, 1.5 kills, 1.3 dead met; barricaded (forceable) — 1 flats, 0.00 hits, 0.0 kills, 0.0 dead met

How the flats ended: all searched ×142, ? ×15, warned off by a resident ×1

**What the nodes held** (346 items shown across 636 nodes opened — 54% of nodes held something):

Scrap Bag ×36 (taken 36); Torch ×26 (taken 1); Battery ×25 (taken 2); Bandages ×21 (taken 4); Tinned Food ×21 (taken 0); Bullets ×20 (taken 17); Clothes ×18 (taken 1); Ice Pack ×13 (taken 0); Toolbox ×12 (taken 0); Bank Notes ×11 (taken 10); Painkillers ×11 (taken 3); Baseball Bat ×11 (taken 2); Torn Clothes ×10 (taken 2); Broken Bottle ×10 (taken 0)

Why things were left: bag full ×209, not worth a slot ×33

Finds per flat entered: weapons 0.22 · bullets 0.13 · first aid / bandages / painkillers 0.23 · keys 0.03 · scrap bags 0.23 · cash 0.07 · empty wallets 0.00 · crowbars 0.03 · fuses 0.06

| band | flats | items shown / flat | weapons / flat | bullets / flat | heals / flat |
|---|---|---|---|---|---|
| high 21-29 | 158 | 2.19 | 0.22 | 0.13 | 0.23 |

Doors the bot did NOT go through (189): barricaded ×65, needs a weapon with 3+ uses ×57, too hurt to go in, nothing to heal with ×28, locked, no key, nothing to force it ×25, barricaded, weapon too worn ×8, breach room (avoided) ×6

**Economy per character** (end of the character's life): scrap median 29 (max 351), notes median 10 (max 126); workbench upgrades 12, tunings 0, salvaged 11; shop: 7 visits, 2 things bought, 40 notes spent, 0 sold.

What stopped a weapon going up a level at the bench: “Need 50 scrap — you have” ×6, “Needs a spare Lv1 Gun.” ×4, “Need 30 scrap — you have” ×3, “Needs a spare Lv1 bat, c” ×1

### safe — coverage

Exercised: an apartment door entered ×158, a shut door forced open ×19, a locked door forced ×17, a barricaded door torn open ×1, a scavenge node searched ×638, an item taken from a node ×104, an item left on a node ×242, an item put down for a better one ×39, a world drop picked up ×41, a set-back node reached ×293, scrap taken from a burnt flat ×42, a maintenance room entered ×14, the fuse box used ×4, a fuse fitted ×6, the workbench opened ×14, a weapon upgraded ×12, a broken item salvaged ×11, the merchant's shop used ×7, something bought ×2, the gun reloaded from the bag ×6, a crowbar handed over ×6

**Never exercised in this configuration:** a key used on its door, a breach room entered, the elevator powered, the elevator ridden, a weapon tuned, something sold, something mended with a toolbox, a Molotov thrown

### safe — anomalies and engine errors

| kind | occurrences | playthroughs | first example |
|---|---|---|---|
| DOOR_TIMEOUT | 1 | 1 | run 1 floor 21: floor 21 apt MAINT21: gave up at the door, stage walk, state open (door x=929, near=false) :: atk=false(cd=0.00) dying=false escaping=false pack= lash=false slide=["@CharacterBody2D@5031@1030[enemy_zombie_standard. |

The run logs held no engine errors (SCRIPT ERROR / ERROR) beyond the exit-time leak notices.

Runs that did not exit cleanly: safe_104 (exit -15, 1380 s)


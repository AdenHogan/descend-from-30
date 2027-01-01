# Enemy tuning: how fast a group kills you, what a weapon is worth, what is in the bag

**Status: BUILT v1 (round 60, 2026-12-24). Measured before and after; not yet played by a person.** Asked for by the owner ("Do all the still to do") from round 59's list: *breath, bag space, how fast a group kills you.*

Two ways of measuring, and every number here comes from one of them:

- **The fight lab** (`tools/fight_lab.tscn`): one kind, so many of them, on a bare floor, dozens of times. `godot --headless res://tools/fight_lab.tscn -- --only=stand,groups,kill,bar --floor=24 --trials=4 --kinds=standard,big --weapon=002`.
  About a minute a table; give each run its own `XDG_DATA_HOME` and three go at once.
- **The bots** (`tools/bot_sweep.py … --configs human`): whole playthroughs, three characters each (`docs/BOT_RUNS.md` "Round 60").

## 1. They take turns

**What was wrong.** Everything in reach wound up on its own clock and began again the frame its blow landed. Three Servants put a player who stood still from healthy to Dying 1.2 s after the first blow; no shove, roll or run fits into that, and three blows
on one beat look like one. A crowd was not frightening, it was over.

**The rule now** (`scripts/enemy_crowd.gd` "TAKING TURNS"; suite `enemy_turns_test`):

1. **A body rests after its own blow** (`attack_rest` per kind in `data/enemy_kinds.json`): it has struck, it is open. Its arms come back while it stands there; that end of every Attack drawing had been made long ago and never shown.
2. **The blows from one side fall on a beat.** A body begins only if its blow would land at least a beat from every other blow on its way from that side. Whoever has waited longest goes. The rest stand ready, facing you.
3. **The beat quickens with depth**: 1.0 s down to floor 25, then steadily to 0.65 s on floor 1.
4. **Two sides, two beats** (never both on one instant: 0.3 s apart at the least). Being surrounded is the danger, and a wall at your back is worth something.
5. A pounce, a dive and both of the Chimera's lashes are blows like any other. **A plant takes no turns** and holds nobody up. The tutorial's scripted neighbour, and anything fighting a survivor, are as they were.
6. **Your shove goes to the one whose blow is coming**, of those in front of you, before one that only stands nearer. (Not the Deep: a shove does not stop it.)

Nothing is stored: who is winding up and who has just struck is read off the bodies every frame, so there is no queue to get stuck in, and a blow that is stopped gives its place away at once.

**A player who does nothing: seconds from the first blow to Dying**

| | before | now, floor 24 | now, floor 4 |
|---|---|---|---|
| 1 Servant | 3.3 | 6.0 | 6.0 |
| 2 on one side | 1.6 | 3.9 | 3.0 |
| 3, 4 or 5 on one side | 1.2 to 1.0 | 3.9 | 2.7 |
| 2, one each side | 1.6 | 3.0 | 3.0 |
| 3 round you | 0.9 | 2.2 | 1.8 |
| 4 round you | 0.8 | 1.9 | 1.5 |
| 1 / 2 Overgrown | 2.0 / 1.0 | 3.6 / 1.9 | 3.6 / 1.8 |
| 1 / 2 Deep | 2.4 / 1.2 | 3.6 / 1.9 | |
| 1 / 2 Bloated | 1.6 / 0.8 | 3.2 / 2.0 | 3.2 / 1.7 |
| 2 / 4 halves of one | 1.1 / 0.7 | 4.0 / 3.9 | 2.8 / 2.7 |
| 1 / 2 Seams | 3.3 / 1.7 | 6.0 / 3.9 | 6.0 / 3.0 |
| 1 / 2 Chimeras | 2.7 / 2.7 | 3.4 / 3.4 | |
| 1 Pod | 6.4 | 6.4 | |

**The dials:** `BEAT_TOP` / `BEAT_BOTTOM` / `BEAT_TOP_FLOOR` and `CROSS_GAP` in `enemy_crowd.gd`; `attack_rest` per kind (the row and the script's `BLOW_REST`, held together by `enemy_kinds_test`); `PUSH_STRIKER_FIRST` in `player.gd`.
`CROSS_GAP` must stay under half the quickest beat, or a side that keeps a full beat leaves the other no moment to strike in (the suite checks it).

## 2. A blade is worth carrying

A knife and a sword both did **1**, against a blunt weapon's 3, and a blade's last blow also fails to finish a Servant four times in ten (that rule stays). So the rarest melee weapon in the building cost twice a hammer's breath a kill. **A knife does 2 now and a
sword 3** (`WEAPON_DAMAGE` in `player.gd`; the item card, the workbench's "+1 damage" and a survivor's half share all follow from it).

| breath a kill / kills in its whole life | floor 25 | floor 15 | floor 5 |
|---|---|---|---|
| Knife, before | 19 / 2.6 | 33 / 1.5 | 47 / 1.0 |
| **Knife, now** | **14 / 3.5** | **21 / 2.3** | **28 / 1.7** |
| Sword, before | 27 / 5.6 | 47 / 3.2 | 67 / 2.2 |
| **Sword, now** | **17 / 8.9** | **24 / 6.4** | **30 / 5.0** |
| Hammer (unchanged) | 13 / 10 | 22 / 6.0 | 30 / 4.3 |

What each is for now: a **knife** is cheap, quick, short and soon spent; a **sword** is quick and lasts; a **blunt weapon** is slow, reaches furthest, knocks down and forces locks.

**A person with a full bar of breath who swings, shoves when two are on them and backs off when they cannot swing: how many of 8 went down** (Servants; "round you" = split between both sides)

| | 1 | 2 | 3 | 4 | 5 | 2 round you | 3 round you | 4 round you |
|---|---|---|---|---|---|---|---|---|
| Hammer, floor 14: before | 0 | 0 | 0 | 2 | 4 | 0 | 0 | 3 |
| now | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 2 |
| Hammer, floor 3: before | 0 | 0 | 1 | 0 | 5 | 0 | 1 | 8 |
| now | 0 | 0 | 0 | 2 | 5 | 1 | 3 | 6 |
| Sword, floor 14: before | 0 | 2 | 5 | 8 | 8 | 6 | 7 | 8 |
| now | 0 | 0 | 0 | 0 | 2 | 1 | 3 | 5 |
| Sword, floor 3: before | 0 | 3 | 8 | 8 | 8 | 8 | 8 | 8 |
| now | 0 | 0 | 0 | 2 | 6 | 3 | 7 | 7 |
| Knife, floor 14: before | 0 | 7 | 8 | 8 | 8 | 6 | 8 | 8 |
| now | 0 | 1 | 5 | 8 | 8 | 1 | 4 | 8 |

Eight goes a cell: read the rows, not a single number. With a hammer the deep floors are as hard as they were and the middle ones a little kinder; with a blade the game is a different one; with nothing in the hand a single Servant still wins in the end.

**The other kinds, and mixed crowds** (hammer, floor 24, a full bar; `--kinds=standard+flyer` is a Servant with a Seam behind it): how many went down, and the stages of health it cost on average (5 is Dying)

| | before | now |
|---|---|---|
| 1 of any kind | 0 of 8 | 0 of 8 |
| 2 Deep | 3 of 8, 4.1 | 0 of 8, 2.8 |
| 2 Bloated | 5 of 8, 3.6 | 0 of 8, 0.0 |
| 2 Seams | 0 of 8, 0.4 | 0 of 8, 0.2 |
| 2 Servants and a Seam: one side / both sides | 0 of 16, 0.6 / 0 of 16, 0.7 | 0 of 16, 0.2 / 0 of 16, 0.6 |
| 2 Servants and 2 Seams: one side / both sides | 1 of 16, 1.9 / 6 of 16, 3.2 | 0 of 16, 1.2 / 6 of 16, 2.8 |
| 2 Chimeras, 2 Pods | 8 of 8 | 8 of 8 |

(The lab's person never walks up to something that strikes from further than their arm, so a pair that does always wins: read the last row as "do not stand there", not as a balance fault.) The mixed crowds were measured because the playthroughs' Seams bit twice as often for each one met
as before (31 blows from 44 Seams, 16 from 43): in the lab no mixture with a Seam in it costs more health than it did, rested or beginning with 20 breath (12 to 16 goes a cell), so that was who happened to meet them.

## 2b. Bats and swords (round 87)

Owner: "A sword attack should be faster than a bat attack... Damage though should be more for the bat... durability higher on a bat... that slow attack should really hinder it", and of a Cleave bat against three, "It felt a little unfair".
Bats: 4 damage, one swing in 1.25 s, the blow lands 0.4 s in. Sword: one in 0.45 s. Uses: sword 12, cricket bat 16, baseball 14, aluminium 20. A swing that catches several does half to all but the first (`SECOND_SHARE`).
Floor 14, cricket bat with Cleave, health stages lost (measured at 1.35 s a swing, before it was eased to 1.25):

| | before | after |
|---|---|---|
| two Servants and a Deep, one side | 0.0 | 0.3 |
| the same, both sides | 0.7 | 3.3 (down in 4 of 6) |
| three Servants, one side / both | - | 0.0 / 0.8 |
| four Servants, both sides | - | 2.3 |

Sword at 0.45 s: three on one side 0.2, four on one side 1.8, three on both 0.7.

## 2c. Each bat its own weight, and the breach onslaught (round 88)

**Bats** (`player.gd` `BATS`; supersedes the one bat row in 2b). Owner: "a cricket bat should definitely be slower than the aluminium baseball bat for example and much slower than the sword".

| | damage | seconds a swing |
|---|---|---|
| Sword | 3 | 0.45 |
| Aluminium bat | 4 | 1.05 |
| Baseball bat | 4 | 1.3 |
| Cricket bat | 5 | 1.6 |

The blow comes down 0.4 of the way through. The drawing is slow in the lift, 0.3 s in the strike, and the rest is spent gathering it up (`BAT_STRIKE`).

**The breach onslaught.** Owner: "I need that room to be an onslaught, they need to just come and not stop". In every ordinary breach flat (not quest 006's):
- From 0.6 s after the player is in, the whole pack knows where they are and keeps knowing (`room.gd` `_onslaught_tick`). They cross the room at 1.6 times their pace and fight at their own. The ones on the walls let go one after another.
- Each of the pack has a little more health (Servants +1, the Deep +2), and one that is knocked down always gets up, after 2 s instead of 3.
- 3 / 4 / 5 more come in through the torn door by run, one more from floor 12 down: the first after 9 s, then one about every 6 to 7 s, never more than 6 up at once. Standing at the door does not stop them: the crash comes 1.2 s ahead.
- Killed is killed, so the number is finite, and leaving is always possible.

`tools/breach_lab.tscn` measures it: the real flat, a fighter who stands and swings. Run 2, floor 20, Cleave and Reinforced on the bat:

| flat led by | before (cricket) | after (cricket) | after (aluminium) |
|---|---|---|---|
| a Deep, 2003 | 6 killed, **no blow taken** | 8 of 9, then down | 12 of 12, 2 stages lost |
| a Deep, 2004 | 4 killed, no blow taken | 7 of 8, then down | 10 of 10, 2 stages lost |

The fighter loses to a Chimera, a Pod or a nest both before and after: it never closes the distance, so those rows say nothing about a person. Dials: `WorldState.BREACH_ENTRANT*`, `BREACH_ALIVE_MAX`, `BREACH_RUSH`, and `BREACH_HP` in the two enemy scripts.

## 3. Breath

**What a run dies of is breath, not blows.** A bot spends about 400 breath in a life, 10 to 12 a kill, so a life has about 38 kills in it; of the nine things it meets on a floor it kills five or six, and that is seven or eight floors. It spends 55 to 60 % of its
life at the bottom of the bar (20 of 100, the part that comes back by itself), so the fight it mostly has is not the one measured above but this one:

**The same person, the same fight, beginning with 20 breath** (they go into the quiet stance and give ground until there is one swing in them again): how many of 8 went down

| | 1 | 2 | 3 | 4 | 5 | 2 round you | 3 round you | 4 round you |
|---|---|---|---|---|---|---|---|---|
| Hammer, floor 24: before | 0 | 0 | 0 | 0 | 4 | 0 | 1 | 8 |
| now | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 2 |
| Hammer, floor 14: before | 0 | 0 | 2 | 7 | 8 | 3 | 3 | 8 |
| now | 0 | 0 | 1 | 5 | 8 | 1 | 3 | 8 |
| *...if the bottom of the bar came back at 6 a second instead of 4* | 0 | 0 | 0 | 3 | 3 | 2 | 0 | 8 |
| Sword, floor 14: before | 0 | 6 | 8 | 8 | 8 | 8 | 8 | 8 |
| now | 0 | 0 | 2 | 6 | 8 | 7 | 8 | 8 |

So taking turns gives a rested player a fair fight and does little for a spent one: that is the stamina design doing what it was built to do (pick your fights, sneak, rest), and **nothing about breath was changed.** If play says it bites too hard, in this order:

1. `StaminaRules.REFILL_RATE` 4 -> 6: the row in italics. A swing comes back in 2.2 s instead of 3.3. It touches nothing above the reserve, so rests and Ice Packs are worth what they were.
2. A second rest slot on a merchant floor, or an Ice Pack that gives more: helps between fights, not in them. (Not measured.)
3. A deeper reserve (`RESERVE_LINE` 20 -> 30): two swings in hand instead of one, for a longer retreat. (Not measured.)

## 4. The bag

Round 59 found that three quarters of the last fights were fought with nothing to hit with, by characters who had walked past four to six melee weapons and taken one. Part of that was the bot: it put a second hammer below an empty gun, a fire extinguisher,
a wad of notes and any key. It packs like a person now (`tools/bot_loot.gd` `person_bag`: a spare weapon before anything but a first aid; what is only taking up room goes first), and the same five buildings were played both ways on the game as it was:

| 15 characters each | the bot's old bag | a person's bag |
|---|---|---|
| melee weapons seen / taken, a life (mean) | 5.8 / 2.1 | 5.9 / 3.1 |
| weapons left because the bag was full, in all | 55 | 42 |
| at the last blow: nothing left / a weapon and no breath / could fight | 8 / 4 / 3 | 7 / 3 / 5 |
| deepest floor: median, best | 23, 17 | 23, 17 |

**A better-packed bag does not get anybody deeper, because a second hammer is only worth something to somebody with the breath to swing it.** So the size of the bag is not the thing to change, and it was not. What still takes the room, by design: flat keys,
bank notes before the wallet, a gun with nothing to put in it (kept in the hope of bullets), an extinguisher.

## 5. Whole playthroughs

Ten buildings (seeds 501-505 and 511-515), a morning, an afternoon and a night character in each, played by the bot before and after: 30 lives each way. (The five by the old game with a person's bag are section 4's; `docs/BOT_RUNS.md` "Round 60" has every floor.)

| 30 lives each way | before | now |
|---|---|---|
| deepest floor: median / mean / best | 23 / 23.0 / 14 | 23 / 23.1 / **12** |
| at the last blow: nothing left to hit with | 15 | 16 |
| ...a weapon, and no breath to swing it | 8 | 11 |
| ...**could still fight** | **7** | **3** |
| from Wounded to down, the median | 0.6 s | 1.6 s |
| blows taken / kills a life (median) | 20 / 42 | 20 / 38 |
| breath spent / come back in the reserve / given back by rest and packs, a life (median) | 411 / 165 / 212 | 482 / 254 / 207 |
| share of a life at the bottom of the bar | 55 % | 58 % |

**Read it like this:** the game is not easier (the same floor, the same number of blows), but it is fairer. Dying with a weapon in hand and the breath to swing it, which is what a mobbing looks like, went from about one life in four to one in ten; the rest are spent when
they go down. So nothing was made harder to pay for it: the rule set before the measuring was "add pressure only if they get much deeper", and they do not. What moves the depth now is breath (section 3) and nothing else that was tried.

Thirty lives is still a small sample, and the bot does not sneak, hide or throw much. The "now" lives were played before the last correction: watching their last seconds showed a Seam that dived from close by biting half a second after a Servant (it told the others its bite would
land up to half a second later than it did), and the Bloated's pounce was 0.06 s out. Both say what happens now, and `enemy_turns_test` "word" holds every kind to it; "crowds" plays a dozen mixes of any kinds at any distance (208 were run when it was written, about 4,150 blows, none too close).

## 6. Left alone, and why

- **Breath comes back only by rest, items and the reserve** (`docs/STAMINA.md`), **keys and bank notes take a slot**, the bag holds what it holds: the owner's designs.
- **Nothing was made to hit harder or to have more health.** If a fight with a hammer feels too easy, the first dial is `BEAT_BOTTOM`, the second `attack_rest`; a lunge for the one whose turn it is could be built.

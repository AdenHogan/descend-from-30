# FLASHING - what the game flashes, and what "reduce flashing" does to it

**MEASURED (round 53f).** A photosensitivity *screen* of the two effects the option guards (the Seam, the fuse box) and of the floor's own fire as a baseline,
read off engine captures at the game's own 60 fps. **Nothing in the game was changed by this round**; the owner's choices are at the end.

Read this before touching `fuse_box_fx.gd`, `seam_slash.gd`, the Seam's burst / hue in `enemy_zombie_flyer.gd`, or `SettingsManager.reduce_flashing`.

## What the option touches

`SettingsManager.reduce_flashing` ("Reduce flashing lights", saved with the options, kept by "reset to defaults"). Three places read it (a grep of `scripts/` in round 53f - there are no others):

| reader | with the option on |
|---|---|
| `enemy_zombie_flyer.gd:186` (the Seam) | the death burst x0.6; its light's hue goes round 2.5x slower |
| `seam_slash.gd:148` (the slash it leaves) | the standing crackle at half speed; its light's lap 2.5x slower |
| `fuse_box_fx.gd` `_calm()` (the fuse box) | no white seat flash; the arc light 0.3x instead of 0.9x; the flash dies quicker; strikes fewer and longer (`REROLL` x2.2); the warm surge light x0.35 |

The Seam's own sprite strips (walk, shriek, strike) are **not** touched by the option. The tests pin the colours, the burst scale and the crackle speed (`seam_test`, `fuse_box_test`, `settings_test`);
until this round nobody had measured what a person actually sees, because a still cannot show a flicker.

## The yardstick (a screen, not a certificate)

WCAG 2.3.1 "Three Flashes or Below Threshold", the general flash and the red flash (`tools/flash_measure.py`):

* a FLASH is a pair of opposing changes in relative luminance of 0.1 or more (10 % of the maximum), the darker image below 0.8;
* it counts only where the flashing covers at least 25 % of a 10-degree field of view - the standard's own worked example is 341 x 256 px on a 1024 x 768 screen, **2.775 % of the screen** - so that
  fraction of the capture is the area that matters (conservative: a window shown larger than the capture covers the same fraction);
* more than **three flashes in any one second** fails. 7 transitions are 3 flashes and pass (right at the limit); 8 are 4 and fail.

How it reads a capture: every frame's sRGB becomes linear light, WCAG relative luminance (0.2126 R + 0.7152 G + 0.0722 B), averaged 2 x 2; each PIXEL's luminance over time is walked with a 0.1 hysteresis
(a TRANSITION is a reversal of at least 0.1 between two extremes - a small flicker is not counted, a slow swell is one transition however long it takes); in every sliding one-second window the answer is the
largest transition count that at least 2.775 % of the screen reached (the pixels need not touch - scattered flicker adds up, a second reason it errs on the safe side). Also printed: the biggest ONE-FRAME jump
up and down (how much of the screen changed by >= 0.1 at once), the frames whose jump alone covers the threshold, the whole frame's mean luminance range, and the largest area of saturated red.

It is **not** PEAT or Harding FPA (the certified tools). `flash_measure.py --selftest` feeds it known flicker with known verdicts (8 checks) and four deliberately broken copies of it each fail that self-test - it can say "over" and it can say "under".

## How it was captured

`tools/flash_capture.sh <seam|fuse|fire> <calm 0|1> <run 1|3> <out_dir>` drives `tools/scene_capture.tscn` (xvfb, `--rendering-driver opengl3`, **`--fixed-fps 60`**: one captured frame per game frame, exact game
time whatever the machine's speed; 1152 x 648). Two capture steps were added for it: `setting:<field>:<value>` (a `SettingsManager` field, in memory only - nothing is saved) and
`prop:<group>:<node path>:<property>:<value>` (set a property on a node of the scene, used to take the Seam's body or its light away).

* **seam** - floor 12, Joe unhurtable, a Seam sent at him (`chaser:110:clear:flyer`): 150 frames of its approach and shriek, then it is killed (`hit:flyer`) and 400 frames of the death burst and the slash standing (about 4.5 s)
  and thinning. The corridor has no fire in this capture (`dev_hazard_mode` 1: a floor's fire flickers too and would be counted with the Seam). **Run 3 = the night run with every light put out first** (`lightsout`):
  the Seam's own light is then the only thing changing, and the same change is a bigger swing on a dark screen - the worst case. Run 1 = day, the corridor lit.
* **fuse** - the maintenance room (floor 21), three fuses fitted by ONE press (`Room._fit_fuses`: seated 0.2 s apart, `SEAT_GAP`, then the 1.5 s surge `SURGE_TIME` 0.12 s after the last seat), then the live box
  striking for the rest of ~8 s. Run 3 = night (dark room), run 1 = day (lit room).
* **fire** - floor 12, night, the fire the run gives it and nothing else, 9 s: the baseline (the option does not touch it).

`tools/flash_report.sh <dir>` runs all nine captures and measures them (about 35 minutes on the cloud container, software rendering); frames are deleted once measured.

## Results (seed 8, one run of each)

Worst one-second window over >= 2.775 % of the screen, with the option **off / on**:

| capture | transitions -> flashes, off | transitions -> flashes, on | biggest one-frame jump up, off -> on | frames whose jump alone passes the area, off / on |
|---|---|---|---|---|
| Seam, night corridor (run 3) | 7 -> **3 (at the limit)** | 7 -> **3 (at the limit)** | 18.5 % -> 9.5 % | 1 / 1 |
| Seam, lit corridor (run 1) | 6 -> 3 | 5 -> 2 | 24.2 % -> 16.1 % | 8 / 2 |
| Fuse box, dark room (run 3) | 4 -> 2 | 0 -> 0 | 5.7 % -> 1.4 % | 1 / 0 |
| Fuse box, lit room (run 1) | 8 -> **4 (OVER)** | 1 -> 0 | 12.6 % -> 3.5 % | 9 / 1 |
| Floor fire alone (night, option does not apply) | 4 -> 2 | - | 0.9 % | 0 |

Saturated red never reaches the area that counts anywhere (at most 1.3 % of the screen, in the fire; 0.1 - 0.6 % in the Seam and the fuse box), so the red criterion cannot be reached.

## Reading it

1. **The fuse box's DEFAULT, in a lit room, goes over by one flash** (4 in a second, where 3 is the limit): three seat flashes 0.2 s apart (each about 4 - 5 % of the screen) and the surge's flare (12.6 %) are four events in about half a
   second, and the strikes that follow keep the window at 6 - 7 transitions. It is a one-off at power-up (one press with three fuses in the pack), but it is over. **With the option on it is 0 flashes in the lit room and in the dark** - the option does what it says here.
2. **The Seam is at the limit, with or without the option, at night** (7 transitions = 3 flashes; one more would fail), and 3 vs 2 by day. The option halves the single-frame jump of the death burst (18.5 -> 9.5 % at night, 24.2 -> 16.1 % by day),
   which is the biggest single change a player would see, but it does **not** change the Seam's flashes per second.
3. **Where the Seam's flicker is** (night corridor, the approach and the shriek, 150 frames, no kill): whole Seam 6 transitions (3 flashes); its body taken away (only the light left) 2 transitions (1 flash, largest jump 0.27 %);
   its light taken away (only the body left) 6 transitions (3 flashes). **The flicker is the Seam's own sprite**, the strips the option does not touch - its light is not the problem.
4. **The fire is no problem** (2 flashes, the largest jump under 1 % of the screen), and does not change with the option.

## Caveats

* A screen on one seed (8), one corridor (floor 12), one maintenance room (floor 21), software-rendered at a fixed 60 fps; the colours are the engine's, not a real monitor's. Window size scales the area honestly (it is a fraction of the frame), but nothing was seen on a real display.
* One Seam at a time and the burst by a scripted hit (`hit:flyer`), not by the torch's damage over time. Two Seams, a Seam beside a fire, a torch sweeping across a lit wall, a gunshot or a thrown Molotov next to one - **not measured**.
* The grep above finds the places that read the option; it does **not** prove nothing else in the game flashes (hit flashes, muzzle flash, the Molotov, the lift, the title) - nothing but the Seam, the slash, the fuse box and the floor's fire was captured.
* Run 2 (the afternoon) was not captured: runs 1 and 3 are the day and night extremes.

## What it would take, and what it would cost (the owner's call; none of it is built)

* **Fuse box default (one flash over).** Either (a) spread the seats - the fourth event (the surge) has to fall more than a second after the first, which on the event times alone is `SEAT_GAP` of about 0.45 s or more (an estimate from
  the event times, **not measured**; the cost is that three fuses take about a second to seat before the power comes on), or (b) make the seat lights smaller so a seat's pool stays under the 2.775 % area (they cover 3.9 - 5.2 % today; the
  cost is a less showy seat). Either needs `tools/flash_report.sh` re-run to prove it. Or leave it as it is: the option fixes it, it is one event, and the cheapest change is (c) below.
* **The Seam at the limit.** Slowing the Seam's shriek strip in "reduce flashing" mode would take it clearly under 3; the shriek is also the tell that a dive is coming, so this trades some readability for it.
* **(c) Make the option easy to find before the first flash.** The option lives in the settings menu; a player who needs it would only learn of it after a first fuse box or Seam. A photosensitivity line on first launch pointing at it
  (the usual practice, and what a storefront expects) costs one screen.

## Re-running it

```
tools/flash_report.sh /tmp/flash_out                       # all nine captures + the table, ~35 min
SEED=8 tools/flash_capture.sh seam 1 3 /tmp/frames         # one capture (PART=approach|nosprite|nolight splits the Seam's approach)
python3 tools/flash_measure.py /tmp/frames --csv /tmp/f.csv --map /tmp/f.png
python3 tools/flash_measure.py --selftest
```

One godot at a time (software rendering shares the machine). The capture tool reads and writes nothing of the player's (the test sandbox).

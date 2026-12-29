# Audio asset licenses

- `footsteps/`, `impacts/`, `doors/` — from Kenney's "Impact Sounds" and
  "RPG Audio" packs (https://kenney.nl/assets). **CC0 / public domain.**
- `zombie/moan_*.wav`, `gunshot.wav`, `heartbeat.wav` — procedurally
  synthesized placeholders made for this project (the moans were low-passed and trimmed to -2.5 dBFS in round 46 by `tools/audio_clean.py`). **CC0.** The four moans are played by
  nothing since round 60 (the creatures' voices are recordings now: "Recorded sounds" below); they are kept until the owner has heard the new ones.
- `music/dread_loop.ogg`, `music/breach_loop.ogg` — procedurally composed in code (`tools/gen_music.py`, round 46; sines and band-limited saws, no
  samples): the 32 s exploration bed (Em, 60 BPM, drone / pad / FM bells / wind, stereo, seamless) and the 27 s breach-room track (140 BPM, kick + sidechained
  sub + 16th-note ostinato + dissonant stabs + riser, stereo, seamless) made for this project. **CC0.** Replace with a real score later. (The first
  placeholder `dread_loop.ogg` — a loud mono wall — is in git history before round 46.)
- `ambience/thunder_*.wav`, `ambience/rain_loop.wav` — procedurally
  generated night-storm ambience for apartment windows (rolling thunder +
  a seamless rain loop) made for this project (`tools/gen_storm_audio.py`).
  **CC0.** Replace with recorded storm SFX later.
- `ambience/tv_static.wav`, `ambience/record_stuck.wav` — procedurally generated
  room ambience (a soft TV hiss; ten seconds of a lo-fi jazz record whose needle
  catches, scratches and jumps back) made for this project
  (`tools/gen_room_audio.py`). **CC0.**
- `impacts/glass_smash_*.wav` — procedurally generated glass smashes for thrown bottles (a crack, a
  bright noise burst and a cloud of decaying tinkles; `tools/gen_glass_audio.py`). **CC0.** Replace with
  a recorded smash later.
- `zombie/shuffle_*.wav` — procedurally generated zombie footfalls (a low thump, a band-passed noise drag,
  a wet creak on some; `tools/gen_zombie_steps.py`), played by `scripts/enemy_steps.gd`. **CC0.** Replace with
  recorded shuffles later.
- `cat/meow_*.wav`, `story/scream_far.wav`, `story/growl.wav` — procedurally generated placeholder cues for the four run openings
  and Vivianne's cat (three meows, a far scream muffled by distance, a stomach growl; source-filter synthesis,
  `tools/gen_story_audio.py`). **CC0.** Replace with recorded sounds later (docs/CHARACTER_STORIES.md).
- `room/*.wav` — procedurally generated sounds for searching a node (cloth rustle, paper crinkle, a ceramic / glass clink, a tin rattle, a drawer scraping out, a screen switching off, something tipping over and rolling; `tools/gen_node_audio.py`), played by `scripts/node_reaction.gd`. **CC0.** Replace with recorded foley later.

- `ui/*.wav` — procedurally generated desk sounds for the ledger menus (a sheet laid down, a page flicked, a pencil tap, a rubber stamp, a pen writing, tape, banknotes counted, two knuckle raps; pink noise under a steep ceiling, `tools/gen_ui_audio.py`), played by `scripts/ledger.gd` (docs/LEDGER_UI.md). **CC0.** Replace with recorded foley later.

- **Round 46 clean-up (`docs/AUDIO.md`):** every generated sound above now comes from generators built on `tools/audiolib.py` (pink noise under a steep ceiling, soft-limited,
  faded); `doors/metalLatch.ogg` and `impacts/knifeSlice*.ogg` (Kenney, CC0) were low-passed at 6 kHz and trimmed to -3 dBFS by `tools/audio_clean.py` (a re-encode; the
  untouched originals are in git history). `tools/audio_audit.py --check` is part of the gate.

<!-- recorded sounds: written by tools/cut_recordings.py -->

**Recorded sounds (round 60).** `creatures/*.wav`, `fire/*.wav` and `baby/*.wav` are cut, slowed, layered and levelled from the recordings below by `tools/cut_recordings.py` (its `RECIPES` say which seconds of which
recording make each sound). All of them are **CC0 / public domain** (https://creativecommons.org/publicdomain/zero/1.0/), taken from the FSD50K collection of Freesound clips
(https://zenodo.org/records/4060432). No credit is required; these people recorded the building's voices and are thanked for it.

| Freesound clip | Recorded by | Called | Used in |
|---|---|---|---|
| 10332 | batchku | caged birds need H2o & light.aif | flyer_hurt, flyer_idle |
| 10347 | batchku | 4th dimension banshee death.aif | flyer_shriek |
| 10356 | batchku | bad dental plan.aif | flyer_shriek, flyer_spot |
| 10360 | batchku | fingernails won't save you 2.aif | flyer_hurt, flyer_slash |
| 13837 | adcbicycle | 4.wav | bulb_death, bulb_idle, bulb_swell, crawler_rotten_swell, overgrown_idle, overgrown_strike, spitter_idle, spitter_strike |
| 21066 | elonen | in_sauna_2.wav | fire_douse |
| 59992 | qubodup | Swosh Sword Swing | longarm_lash |
| 59995 | qubodup | swosh-08.flac - "stick cutting air" | longarm_lash |
| 119145 | esperri | Shower.wav | mist_loop, sprinkler_flood |
| 124372 | lollosound | 23 FIACCOLA PASS.aiff | molotov_whoosh |
| 148972 | Adam_N | Squelch_4.wav | bulb_hurt, crawler_half_born, crawler_hurt, crawler_rotten_death, crawler_rotten_hurt, rotten_hurt, rotten_strike, spitter_death, spitter_hurt, spitter_strike |
| 151081 | PickleJones | 01 baby crying winding down.wav | fret |
| 155516 | Planet-Leader | FireExtinguisher.wav | extinguisher_jet |
| 160350 | qubodup | Hiss.flac | crawler_half_strike, crawler_rotten_strike, crawler_strike |
| 166124 | Adam_N | Groan_male.wav | longarm_death, longarm_idle, overgrown_death, rotten_death, standard_death |
| 167454 | Kneedless | gurgle then slurp.wav | bulb_idle, bulb_swell, crawler_half_idle, crawler_idle, crawler_rotten_idle, crawler_rotten_swell, rotten_death, rotten_idle, rotten_sniff, rotten_spot, rotten_strike |
| 185069 | juryduty | dragonroar.wav | big_death, big_idle, big_spot |
| 196718 | PaulMorek | SZ_Zombies_04.wav | longarm_idle, overgrown_idle, rotten_idle, standard_idle |
| 196720 | PaulMorek | SZ_Zombies_02.wav | overgrown_spot, rotten_spot, standard_spot |
| 196721 | PaulMorek | SZ_Zombies_01.wav | longarm_death, longarm_idle, overgrown_idle, overgrown_wake, rotten_idle, standard_idle |
| 196723 | PaulMorek | SZ_Zombies_05.wav | longarm_idle, rotten_spot, standard_idle, standard_spot |
| 202066 | harleto | härg2.3.wav | big_strike |
| 202072 | harleto | härg9.0.wav | big_spot |
| 209576 | Zott820 | Baste Gurgle | bulb_burst, bulb_death, bulb_splat, crawler_burst, crawler_half_death, crawler_rotten_burst, rotten_death, rotten_idle |
| 218894 | Halgrimm | human grunts 2 | longarm_hurt, longarm_strike, overgrown_hurt, overgrown_strike, rotten_hurt, rotten_strike, standard_hurt, standard_spot, standard_strike |
| 218895 | Halgrimm | human grunts 3 | big_hurt, longarm_hurt, longarm_strike, overgrown_strike, rotten_strike, standard_strike |
| 220058 | Hjaarlmarch | kargyraa Throat Singing | longarm_death, longarm_idle, longarm_spot |
| 233170 | JarredGibb | Pig - Grunt 2 - 96kHz.wav | crawler_half_strike, crawler_idle, crawler_rotten_strike, crawler_strike |
| 233171 | JarredGibb | Pig - Grunt 3 - 96kHz.wav | crawler_half_born, crawler_rotten_death, crawler_rotten_spot, crawler_spot |
| 233172 | JarredGibb | Pig - Grunt 4 - 96kHz.wav | crawler_half_born, crawler_hurt, crawler_rotten_strike, crawler_strike |
| 233173 | JarredGibb | Pig - Grunt 5 (deep) - 96kHz.wav | crawler_half_strike, crawler_hurt, crawler_idle, crawler_rotten_hurt, crawler_rotten_idle |
| 234235 | ProductionNow | Small Bones Breaking.wav | crawler_burst, longarm_strike |
| 234550 | Electroviolence | Bonfire 2 | blaze_loop, fire_loop |
| 269111 | VisualPony | Hissing | crawler_rotten_spot, crawler_spot |
| 320345 | syrvive | Dino Hiss Dragon Roar | big_death |
| 323496 | Spennnyyy | Dragon Breathing Fire | molotov_ignite |
| 345731 | noahpardo | Deep Roar Burp.wav | big_hurt |
| 346663 | Adam_N | Baby Cry.wav | cry, cry_door |
| 351770 | kennysvoice | Fussy Baby FX.mp3 | cry, cry_door |
| 352391 | noahpardo | NPX Breath and Spit "puh".wav | spitter_spit |
| 354095 | Bini_trns | Seven branches are breaking (short), close up, H6.wav | bulb_burst, bulb_hurt, overgrown_hurt, overgrown_spot, overgrown_wake, spitter_death, spitter_hurt |
| 354097 | Bini_trns | rip of a rotten bough, close up, H6.wav | overgrown_idle, overgrown_strike, spitter_hurt, spitter_idle, spitter_strike |
| 354098 | Bini_trns | rip of a rotten bough slowly, close up, cracking, H6.wav | bulb_death, bulb_hurt, bulb_idle, overgrown_death, overgrown_hurt, overgrown_wake, spitter_death |
| 360942 | gprosser | splat.ogg | bulb_burst, bulb_splat, crawler_burst, crawler_rotten_burst |
| 361030 | gprosser | splat2.ogg | bulb_burst, bulb_death, bulb_splat, crawler_burst, crawler_half_death, crawler_rotten_burst, spitter_splat |
| 371839 | Iamgiorgio | J7_fire extinguisher.mp3 | extinguisher_jet |
| 376834 | 13GPanska_Bernard_David | 13GBernardD_benzin.wav | flame_catch, molotov_ignite |
| 378639 | 13FPanska_Kolar_Jan | fire_short.wav | blaze_loop, fire_loop |
| 386163 | ldezem | Gas furnace - Ignition tight | molotov_ignite |
| 386164 | ldezem | Gas furnace - Ignition long | molotov_ignite |
| 386379 | ldezem | Torch - Ignite flame on | flame_catch |
| 386385 | ldezem | Torch - Ignite flame on soft | flame_catch |
| 387924 | Aegersum | Fire -massive no cracking.wav | blaze_loop, sprinkler_flood |
| 388407 | amccoy711 | Baby Giggles.wav | giggle |
| 389615 | _stubb | Growl 4 | big_strike |
| 389617 | _stubb | Growl 2 | big_hurt, big_strike |
| 389708 | suspensiondigital | Large Angry Cats.wav | longarm_spot, longarm_strike |
| 395197 | bvaudio | Baby Laugh.mp3 | giggle |
| 395336 | ihitokage | Woosh 10 | longarm_lash |
| 395339 | ihitokage | Woosh 4 | longarm_lash |
| 395361 | ihitokage | Hit 1 | blow, blow_heavy, flyer_slash |
| 396048 | rezidentevil | hard breath.wav | overgrown_idle, rotten_idle, standard_death, standard_idle |
| 396240 | weaveofkev | Welding_Electric Sparks.wav | flyer_slash, flyer_slash_loop |
| 398448 | brachern | Match Ignite (No Strike) | flame_catch |
| 402402 | MattLeschuck | splatter.wav | bulb_splat, crawler_burst, crawler_half_death, crawler_rotten_burst, spitter_spit, spitter_splat |
| 405753 | davidh4976 | sizzle4-water-into-hot-pan.wav | fire_douse |
| 405754 | davidh4976 | sizzle3-water-into-hot-pan.wav | fire_douse |
| 411034 | anvil278 | SpitintoSinkSplat.wav | spitter_spit, spitter_splat |
| 411070 | Hjkloom11 | Crumpling Leaves | overgrown_death, overgrown_idle, overgrown_wake, spitter_death |
| 413292 | Timmeh515 | Fist Hitting Hand | blow, blow_heavy |
| 416657 | FunWithSound | Baby Gibberish - Wee-Ooh.wav | whee |
| 416667 | FunWithSound | Baby Gibberish 32 (Excited).wav | whee |
| 426229 | derjuli | zombie breath | crawler_idle, crawler_rotten_idle, rotten_sniff, standard_idle |
| 433735 | Voices_Of_Marz | TiffanyMarzVO_Shrieker_Screeching_Screaming_Nazgul_Demon_Voice.wav | flyer_shriek |

<!-- end of the recorded sounds -->

## The neighbours' voices (stand-ins, `voices/`)
Single syllables cut by `tools/cut_voices.py` from recordings their readers dedicated to the public domain through LibriVox (CC0 1.0). Thank you to:

| voice | reader | from |
|---|---|---|
| w1 | Cori Samuel | *Frankenstein*, https://archive.org/details/frankenstein_cs_librivox |
| w2 | Ruth Golding | *The Haunted Man and the Ghost's Bargain*, https://archive.org/details/haunted_man_rg_librivox |
| m1 | Phil Benson | *The Experienced English Housekeeper*, https://archive.org/details/experienced_housekeeper_pb_librivox |
| m2 | Simon Evers | *Buried Alive*, https://archive.org/details/buried_alive_1306_librivox |

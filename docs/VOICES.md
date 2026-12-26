# The neighbours' voices: noises that sound like words (BUILT v1, round 65; UNHEARD by anyone, stand-in recordings)

> Owner, 2026-12-26: *"I have an idea for something like Dave the Diver. Noises that sound like words, recorded and inputted."*

Every speech bubble a neighbour shows is spoken in nonsense. `scripts/babble.gd` strings short recorded noises together to the length of the line: a noise for each beat of each word, a breath at a comma, a
longer one at a full stop, up at the end of a question, high and loud for a shout, low and close for someone hiding, one single noise for a blow. No line is ever recorded, so every line can be rewritten freely.

- **Four recorded voices, fifteen people.** Each person is one of the four, higher or lower (`Babble.WHO`). The same person saying the same line always says it the same way.
- **The playable characters are silent** for now: only the neighbours were asked for.
- Lines in brackets (*(holding their breath)*) and "..." are not spoken.
- One place each shows a bubble and speaks it: `Survivor._show`, `ResidentNpc._show`. The screams from quest 006's flat use it too.

## What is in the game now: stand-ins
Until the real ones are recorded, the four voices are cut from public-domain readings (LibriVox, CC0; named in `assets/audio/LICENSE.md`): single syllables only, in no order, so no words survive. They exist so the
system can be heard and judged. Replacing a voice replaces only its files.

## THE RECORDING SHEET (what to record)
One recording per voice. A phone in a quiet room with soft furnishings is good enough; hold it a hand's width from the mouth, slightly to one side. Four voices are wanted: **w1** a younger woman, **w2** an older woman,
**m1** a younger man, **m2** an older man. One person can do several if they change their voice.

1. Say each noise below **twice**, in an ordinary speaking voice, as if in the middle of a sentence. Not sung, not a cartoon.
2. Leave **about a second of silence** between noises. A mistake: pause and say it again (say which ones went wrong, and they can be cut).
3. Keep the same distance and loudness all the way through. No whispering or shouting: the game does both itself.

| one beat | two beats | three beats |
|---|---|---|
| mah, beh, doh, fen, nuh, gip, tor, lem, wuh, sar, hin, vay, bom, yeh, kess, roo | mobba, tenna, foosh-ka, lorrin, dappy, winnuh, sesh-o, garrum, noolie, vedda | mabbadah, tellowin, forrishay, wendalee, bozzanut, kerribo |

Then, if you like, a few that are nearly words: *"whuzzat"*, *"nono"*, *"heh"*, *"mm-hm"*, *"orright"*, *"plizz"*.

Give me the file (any format) and it goes in with one line:
`python3 tools/cut_voices.py --noises <file> --voice w1`

It finds the noises by the silence round them, trims them, brings them to one loudness and rebuilds the voice. `--check` is in the gate. Anybody who is recorded should agree to it being in a game that is sold.

Tests: `tests/babble_test`. Dials: `MOODS`, `GAP_*`, `TUNE_*`, `LONGEST`, `WHO` in `scripts/babble.gd`.

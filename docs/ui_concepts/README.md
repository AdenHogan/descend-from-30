# The interface, three directions (round 74: CONCEPTS, nothing in the game yet)

Owner: the interface is "bland"; "come up with some new versions of the UI that don't look so typically AI made"; the stamina bar "needs to be more apparent to the player and more colourful".
Pixel Lab `generate-ui-v2` at 512x384 with a drawn layout as the concept image: 25 generations a kit (1551.0 left). `*_kit.png` = the parts as drawn, the others = laid over a real frame.

1. **Door fittings** (enamel, brass; drawn 2x). One colour for the whole bar, green to red as it falls.
2. **Paper scraps** (our damask wallpaper, tape, plasters; 3x). Each cell its own colour, red to green.
3. **Lift panel** (steel, push buttons; 2x). A lit button is one shove; the two red ones are the reserve.

All three: the stance is an open hand / a fist, the bar is about 330-390 px by 60 against 150 by 5 now, one pixel font throughout. The owner picks; the look then goes in through `hud_stamina.paint()` and the HUD's own layout.

## 1-3 REJECTED by the owner; 4 is the answer (waiting for their pick)
Owner: "I don't like how blocky and woody these borders are looking. We can still have clean and clear without needing giant rectangular boxes to indicate what is what. I definitely like the more colourful looking stamina bar but these look a bit too much like a pressure valve system."
**4. Paint:** no frame, plate or slot anywhere: things stand free with a dark outline, words are outlined pixel type, stamina is a swipe of paint from behind the character's shoulder that dries up toward them. A = red to green along its length; B = one colour that turns with the level.
Never use the stroke's round red left end (CLAUDE.md, consistency rule 10): it is cut off. Tried and dropped: shoe prints (did not read at this size), a curve round the portrait (a rainbow, a dial). 1456.0 generations left.

## 5. The paint wrapped round the portrait, and new portraits (the owner's own turn of 4)
Owner, of a curved version seen half-made: "The arc curve, I like that, what about an intuitive arc that wraps around our UI avatar, which fyi we can also use pixellab to actually change and update finally."
- **Arc:** centre = the middle of the head, radius 34, brush 13 (art pixels, shown 2x), from the left shoulder (-217 degrees) over the top to the right one; the first 20 % is the reserve, in red. It empties back toward the left shoulder.
- **Portraits:** `portrait-character-pro` (character to portrait, 64 px, 15 generations each) from each one's own idle frame, so clothes and hair are theirs; Joe's hair shortened by `edit-images-v2` (10). The hurt stages are one edit of all four together (10 a stage), which keeps them a set. Healthy, injured (3) and dying (6) are made; 2, 4 and 5 are not. Some come back with a white line on the bottom row: `load` in `ui_portraits_edit.py` cures it.
- 1341.0 generations left.

## 6. The portraits again (waiting for the owner's pick); the portraits of 5 are REJECTED
Owner, of 5's portraits: "No, I don't like the front facing anime style." **A portrait is turned three quarters and is a grown-up, never front on, never anime.** (Nothing was said against the arc.)
`edit-images-v2` on all four at once (10 a style, 1311.0 left): 1 grounded and 2 noir from the game's old portraits, dressed in the clothes the animated characters wear; 3 from each one's own sprite head, in its blocks.

## 7. The game's own pixels (waiting for the owner); 6 is REJECTED, all three
Owner, of 6: "Nope don't like the weird designs of all of those. Need something more matching our style and not too overly AI designed." **No generated faces.** The portrait IS the character: the head and shoulders of their own idle frame at its true pixel size, shown at 6x; the six health stages, the arc, the fist / open hand and the key cap are drawn by code on big pixels too (`tools/pixellab/ui_mock_own.py`; no Pixel Lab generations). The money, scrap, item and pack icons are the game's existing ones.
**7b:** owner: "Move the arc a bit closer to the head so there's less dead space": radius 13.2 to 9.6 big pixels, and it is centred on each head (hair and bun included) instead of on the eyes.
**7c:** owner: "The last two especially are close to identical, we need to be very clear in difference with each level of health... keep the identity of what our temporary assets were like." Each stage has ONE signature, a shape and a colour of its own (`tools/pixellab/ui_stages.py`): clean / red gashes / purple black eye and a plaster / blood down half the face / white bandage over an eye, head sinking / ashen, slumped, the bandage soaked, eye shut. Share of the head and shoulders that changes from each stage to the next is printed by `ui_mock_own.py`; make it a test when this is built. Said no to: hair on end (Alex is bald), a plaster on the cheek (reads as teeth), a striped or plain grey-red band (a pirate, a visor).
**7d (`ui_stages2.py`, the one to build from):** owner's changes: Hurt = the black eye alone; Injured = the black eye AND the blood; Wounded unchanged ("looks good"); Severe = the bandage with the wound showing through and CLEAN clothes ("sort of looks like Joe is vomiting blood"); Dying = Severe blinking red (about once a second, under the flashing limit); Dead = drained of colour, slumped, eyes shut, shown when the timer runs out and they fall, for the moments before the fade. **The fist is gone** ("Popeye's hand... I don't think we need it"), and the open hand with it: the weapon in hand is bright when it is out and dim when it is put away. On a touch screen that weapon has to be the stance button (round 36d: it must read as a button).

## 8. In the game (round 75)

`8_in_the_game.gif` and `8_in_the_game.png`: engine captures of what was built from section 7. How it works: `docs/CHARACTERS.md` "The face in the corner", `docs/STAMINA.md` "The arc".

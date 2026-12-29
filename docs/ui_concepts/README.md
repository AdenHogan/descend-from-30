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

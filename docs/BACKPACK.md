# The backpack — inventory you open with your hands (owner round 26)

> "a image of a backpack as part of the UI, click it and the player does a bend down and open their
> backpack animation followed by an opening of a sub menu scroll wheel for inventory with live gameplay
> underneath so you can still be attacked."

**BUILT v1.** (Round 33: the separate hold-Tab QUICK WHEEL is GONE — the owner: "B and tab do the same job… remove tab
entirely"; its geometry lives on in `scripts/ring_geo.gd`.) The HUD has a small pixel backpack in the bottom-right corner
(`scripts/hud_pack_button.gd`, key **B**, rebindable in Settings → "Backpack"). Click it (or press B):

1. **Kneel** (`Player.PACK_KNEEL_TIME` 0.45 s): rooted, `crouch_idle` pose — just a crouch (round 33: the lean is gone,
   "just have the player crouch and the bag open/close beside on the floor") — and a placeholder pack
   (`scripts/held_pack.gd`) lies on the floor BESIDE them, on the side they face, its flap opening.
2. **Open** — the ring (`scripts/pack_wheel.gd`) floats beside them, on their LEFT while the camera steps aside ("The frame", below; above their head when no frame fits): EVERY slot of the bag — filled, EMPTY (a faint
   numbered outline) and, until the Deep Pockets upgrade, the **LOCKED** sixth (a padlock; hover says LOCKED) — even when the bag is empty, and dropping an item never shrinks it (round 33: "players can identify that
   there is always a locked slot"). **Real time** — no slow motion. Left-click = equip / unequip (on release);
   **right-click = an options menu** beside the slot (Equip / Unequip, Use when it's usable, Drop — one word a row); **drag an
   item off the ring and let go = drop it** at your feet (the middle says DROP); drag onto another item = craft (CRAFT / LOAD);
   **Delete** = drop the hovered one. **There is no help line** (round 48j: "way too much text"): the ring is drawn in the dark
   Lamplight look (`scripts/lamp.gd`, docs/LEDGER_UI.md) — a card per slot, a HELD tab on the one in hand, and ONE small card in the
   middle. While the ring is open every **world pill** (door / loot prompts)
   steps aside (`HUD._update_world_prompt`, faded out, back when it closes). The middle, **Esc**, **B**, or a click out in
   the world closes it.
3. **Stand** (0.3 s, still rooted and vulnerable).

**The cost / the risk**: it takes ~0.75 s down and up, rooted, on your knees. **Any hit slams the pack shut
at once** (`Player.receive_hit → end_pack(true)`: upright, hurt, "The pack slams shut.", no stand-up wait).
Moving, jumping, interacting, listening, resting, crouching or switching stance also gets you up. It refuses
to start mid-swing / mid-shove, listening, lashing, cutscene/dead/dying, or with a panel / loot / dialogue / journal open (`RingGeo.ui_block_reason`).

**From anywhere you can stand (owner round 36d: "players might try to access their inventory from anywhere")**: the bag also opens
stepped up at a back-plane spot and out on a balcony. The prop follows the plane's scale (`held_pack.depth`); the player stays on the plane
(`_move_locked` pins Y), and S while kneeling up there stands them up FIRST — the next S steps down as usual. Locked by `back_plane_test` + `pack_test`.

## The backpack as an ITEM (owner round 27 — BUILT)
"When a player begins a run they have no inventory. But on the floor next to apartment 3001 there will be a
backpack to pick up which will become the inventory."
- **The rule** (`WorldState.packless_rule`, saved; `Game.new_game()` turns it on, a plain `WorldState.new_game()`
  — every test — leaves it OFF so the classic five slots stay): each run starts with `has_backpack = false`
  (`new_game` + `advance_run`; saved). Without a pack `get_inventory_slots()` = `POCKET_SLOTS` (2): a third item
  is refused like any full inventory (nothing is silently lost). An old save has no keys = rule off.
- **What a pack-less character has:** `POCKET_SLOTS` (2) hold-able items, but only `FREE_CARRY` (1) comfortably —
  **a second item OVERLOADS them: max stamina is cut in half** (`get_max_stamina` × `OVERLOAD_STAMINA_MULT` 0.5, so
  every consumer — HUD bar, sprint, regen, exhaustion thresholds — follows), current stamina is cut down at once, and
  putting the second item down (or taking the pack) sends stamina **straight back to full**
  (`WorldState.is_overloaded` / `sync_overload`, run after every `HUD.refresh_inventory` and each player physics frame;
  a one-line notice each way; a load doesn't re-announce). No pack button, and the pack key refuses (`"no backpack"`; the pack key says "You don't have a pack."). **No pocket bar** (owner: "what are
  those black boxes at the top?" — the empty slots were noise): the in-hand box shows what they hold, number keys 1-2
  switch. The opt-in hotbar (`set_hotbar_visible`) is separate and unchanged.
- **The pickup** (`backpack_pickup.gd`, an Area2D built in code like `player_corpse.gd`; art = `PackArt`, the same
  rucksack pixel drawing as the HUD button): [E] / click → `WorldState.take_backpack()` → slots open out to the full
  bag, and the pack button + ring wake. Skipping it is legal — a pack-less run is
  the planned "ultra difficult" achievement (balance to follow).
- **Where:** every run after the first — on Floor 30's floor just right of 3001's door (`hallway.BACKPACK_X` 884,
  feet 419; laid out only while the character has none). **Run 1 (the tutorial): inside 3003** by the entrance,
  far from the neighbour (`room._spawn_tutorial_backpack`); Floor 30 stays clear that run.
- **The tutorial beat** (room.gd `TutStep.PACK`): 3003's panicked-search node is an EMPTY search under the rule (a
  magazine would eat a pocket), so the pockets fill with the bandages + the golf club. When the neighbour dies her
  key is on the floor and there's nowhere to put it: a paused **"overloaded"** beat (`3003_overloaded`; if a pocket
  happens to be free, `3003_backpack`) → the pack pulses (`highlight`) → taking it opens a paused **inventory-intro**
  beat (`pack_intro`, hinting the pack key) → then the usual heal beat. Grabbing the pack
  mid-fight defers the intro until the kill. Lines live in `TutorialManager.LINES`.
- **The floor pack is just the pack** (no outline / box — owner: the world prompt "Backpack [E] Pick up" says what it is).
- **The icon:** `hud_pack_button.gd` now draws the shared `PackArt` texture (16x20: grab loop, domed lid, two tan
  straps with brass buckles, front pocket with zip, bottle pockets) — replacing the code-drawn version that read as a
  Polaroid camera. The kneel prop (`held_pack.gd`) is still a separate placeholder.
- **Carry-over (owner round 37):** once ANY character takes the pack it stays found for the playthrough
  (`WorldState.backpack_found`, set by `take_backpack`, saved, reset by `new_game`); `advance_run` gives the next
  character `has_backpack = (not packless_rule) or backpack_found` — runs 2 and 3 simply have it on, and Floor 30 lays
  no pack beside 3001 for them. Nobody found it = pockets only again (docs/CHARACTER_STORIES.md).
- Locked by `backpack_test` (mutation-checked: dropping the empty-junk rule fails; the old `advance_run` reset became the carry-over, see `character_story_test`).
- Not built: a pack-less-run achievement, a corpse carrying its backpack (the next character just gets a fresh one),
  a rummage-sound / pickup-sound.

## Crafting from the ring (owner round 30 — BUILT)
"Crafting now / merging items will happen from the item wheel in the backpack. Players can drag items to items in the wheel."
- **Drag one wedge onto another** (`pack_wheel.gd`): a left-press that moves ≥ 8 px becomes a drag (`drag_k`); a press that
  never moves is still the plain click and EQUIPS on release (equip moved from press to release — `pack_test` clicks both).
  While dragging, the item is lifted (its wedge keeps only an outline), a ghost follows the pointer, and every wedge it can
  combine with glows **green** (a recipe that's only part-met glows **red** and the middle says why: "Needs 3 clothes.").
  Drop it on one to craft; drop it on nothing / off the ring cancels (nothing spent, the pack stays open).
- **Rules are DATA** in `scripts/crafting.gd` (`Crafting.RECIPES`; `plan(slot_a, slot_b)` previews, `craft(...)` does it).
  Each input is an item id or an `Items.json` flag and spends ONE unit. v1: **Molotov Cocktail** = Empty Bottle (`is_bottle`,
  not the broken one) + Torn Clothes; **Rope** = three Clothes (008) (drag two, the third is found elsewhere in the pack).
  If the result won't fit, the whole craft is undone (CLAUDE.md robustness rule 5). Held-slot index follows the craft.
- Locked by `molotov_test` (mutation-checked: broken bottles, drag-vs-click).

- **Loading a gun from the ring (owner round 45):** bullets dragged onto a gun in the ring now LOAD it (the gun glows green and the
  middle says "DROP TO LOAD" — `WorldState.ammo_gun_pair` finds which of the two is the gun, `load_gun_from_pack` does what the hotbar's
  drop does). It used to answer "Those don't go together" because only recipes were tried. A full magazine says so; nothing is spent.
  `molotov_test._test_ring_drag`.

## The pack beside a found item (owner round 36f — BUILT)
"If my inventory is full and I scavenge an item, I should be able to open the backpack while still in that scavenge UI… the search panel can move left and the item wheel show on the right… drag from the node to the wheel."
- A found item waiting in the loot panel (`loot_ui.can_share_screen()`: visible, has an item, not mid-search) no longer blocks the pack: `RingGeo.ui_block_reason` and `player.pack_blocked_reason` let it open. The ring opens above the kneeling player and, if that would cover the tag, is pushed along the row to the side of the tag with room — right of it, else left, else up or down (`loot_ui.ring_centre(half, base)`, round 48l: the tag now stands beside its NODE in the world, so the ring is moved, not the tag; it replaced round 36g's `ring_centre_x` / `PACK_SHIFT`); the whole ring always stays on the screen (the ring is 160 px in radius since round 48l); mid-search or "nothing found" still refuse. A "full" panel says "Open your pack and make room." (or, with the ring up, "Drag something off the ring (or onto this) to make room.").
- **Drag either way** (`loot_ui.swap_in`): a ring item dropped ON the panel, or the found item dropped ON a ring slot — if the bag has room it is simply taken; if it is full, that ring item is put down at the feet (`drop_at`, never lost) and the found one goes in.
- **Bug fixed: a ring slot lying over a scavenge node couldn't be dragged** — the room's click-to-search took the press first. An open ring (and its right-click menu) is now a HUD widget (`HUD.pointer_over_widget` → `pack_wheel.owns_point`), so the room, click-to-move and attacks all leave it alone.
- Standing from the pack after a low-node auto-crouch no longer brings the crouch back (`restore_stance` clears `_pack_was_crouching`).
- Locked by `pack_test._test_pack_beside_loot`.

## The frame: the ring beside the player, the camera steps aside (owner 2026-12-09 — BUILT)
"I'd like to reposition the item wheel when opening the pack to the side of the player. I notice when opening the pack because the camera is centred on player the player is in the middle of the screen as is the wheel and covers the top half of player. It would be nice to see wheel to the left and the player rummaging to the side… a smooth camera transition, maybe a tidy camera pan when opening and closing the pack?"
- **What you see.** Opening the pack, the camera slides while the player kneels until the picture — the ring, a gap, the player, the bag they kneel at — is centred on the screen: the ring on the player's LEFT (the owner's wish; the right only when the left cannot fit), the player right of centre rummaging, the ring at the MIDDLE of the screen's height (owner, on the first try, which put it level with the kneeling player's chest and so low that its disc touched the bottom edge: "in the centre of the screen and to the left. So not too high not too low"). Standing, a slam from a hit, a death, a scene change — any way out — the same spring takes the camera home. Stand up half way through the kneel (or kneel half way through the stand) and the camera turns round with no kink: the spring keeps its velocity, which a restarted tween cannot.
- **The spring.** `PackFrame.damp` is a critically damped spring (exact at any frame length, so a slow frame cannot blow it up): `OMEGA` 12 rad/s = half way in 0.14 s, 90 % in 0.32 s, 97 % in 0.45 s, the length of the kneel, so the ring appears as the pan lands. It never overshoots. The player steps it every RENDERED frame (`Player._process` → `_pack_cam_tick`), not the physics tick, so the pan is as smooth as the display. At rest it writes NOTHING to the camera, and when the pan is over it hands back the exact x it took.
- **The channel matters (measured in Godot 4.6).** The pan goes through the Camera2D's own `position.x`, which the engine clamps to the limits, NOT through `offset`, which is applied AFTER the clamp and passes the limits (offset -100 pinned at the left limit shows 100 px of void; position -100 shows none). So a pan can never show past the end of a room or a corridor, and it adds to, instead of fighting, the two things that already use `offset`: the tutorial's look-at (`_pan_camera_offset`, `hold_for_scene`) and the hide screen's push-in (`stealth_fx`). A room NARROWER than the view (the maintenance room: 416 against 419) is centred by the engine whatever the target, so it gets no pan (`PackFrame.centre_range`). The spring's variable is the EFFECTIVE shift from the unpanned, clamped centre (`player._pack_cam_tick`), so it can never wind up against a limit and leave a dead zone when the player walks away from a wall.
- **The layout** (`PackFrame.plan`, pure: no nodes). The ring on the LEFT is tried first; the picture [ring | `GAP` | player | bag] is centred on the screen as far as the room's slack allows; the pan is clipped to that slack (never past a limit); the ring is kept whole on the screen. Vertically the ring sits at the middle of the screen (`CENTRE_Y` 0.5, `PackFrame.frame_y`), whatever the height of the player in it. ONE vertical rule serves EVERY layout (`PackFrame.ring_y`): the wanted centre, moved just far enough that the WHOLE dark disc is on the screen, top and bottom (owner: "We don't want any clipping from the top or bottom of the camera"). The old layouts (above the head, beside a found item's tag) used to cut the disc off at the top and the bottom; they use it now, so they sit about 30 px lower than they did. Reaches shrink with the plane (a set-back or balcony player is drawn smaller). The ring is placed ONCE, when the pack has finished opening (`pack_wheel._show`), from the plan's END state, so it stands where it will be level with the player whether or not the camera has quite landed. Computed from the plan, mid-corridor at zoom 3 (a flat at 2.75): the camera moves 76 px of world (kneeling toward the right; 92 px toward the left), the player ends at 70-74 % of the screen width, the ring's dark disc spans screen x 261-697 and y 78-570 (of 648).
- **What it costs: the view to the right of the player shrinks while the pack is open** — in a corridor from 192 world px to 100-116, in a flat from 209 to 110-126. A thing coming from the right is seen later while they kneel (the pack is a risk by design: rooted, any hit slams it shut). The owner's call whether that matters. The pan is for the COMPOSITION (the whole picture centred), not for fit: with no pan at all the ring already fits on the left when they kneel toward the right (32 px clear of the edge) and needs only about 5 world px of pan when they kneel toward the left (computed at zoom 3), so a smaller pan is possible — the ring would then hug the left edge and the player stay near the middle — but it needs a new dial (a fraction of the way to the centred picture); none is built.
- **Mouse and the world.** Every mouse-to-world conversion reads `cam.get_screen_center_position()` (the camera's real centre, not its node position), so click-to-move, click-to-search and aiming stay right while the camera is panned (`hud.gd`, `dark_zones.gd`, `city_view.gd`).
- **Where the OLD layout stays** (ring above the head, no pan): a body search (a PAIR of rings, two 490 px discs cannot sit beside the player on a 1152 px screen; `HUD.body_ring.wants_pair()`), a found item's tag sharing the screen (it stands in the world and a pan would slide it away: `_loot_shares_screen()`), no camera, no wheel, and the rare spot where no frame fits (`plan.ok == false`). `body_ring.gd` and `pack_wheel.gd` now read ONE size (`RING_HALF`, `BACKDROP_R`) instead of two copies of the formula.
- **Dials** (`scripts/pack_frame.gd`): `OMEGA` (how brisk), `GAP` 14 (screen px between the ring and the nearest thing of the player's), `LEG_REACH` 22 / `BAG_REACH` 38 (world px the kneeling body / the bag reaches from the player's origin: measured off Joe's kneel in an engine capture at corridor zoom 3 and given a margin; the bag is drawn 18 px wide 24 px out), `CENTRE_Y` 0.5 (the ring's height as a fraction of the screen's), `EDGE` 2 (the margin `ring_y` keeps between the disc and the top / bottom edge).
- **Locked by** `tests/pack_frame_test.gd` (`-- --pure` runs the arithmetic alone, a few seconds): the spring, the limits mirrored against a REAL Camera2D (long, narrow and two-room rooms, and the position-vs-offset premise), the plan over every player position of a corridor / a three- and two-room flat / a narrow room, both facings, both planes, against a brute-force oracle, and on the REAL player in a real corridor and flat: where the camera lands, where the ring goes (the middle of the screen's height, its whole disc on the screen, in the old layouts too), nothing of the player under it, never past a limit on ANY frame, handed back exactly, a slam, an interruption, the `offset` untouched, the old layouts, and `Player._process` actually stepping it. Mutation-checked (see the round log).
- **NOT seen / NOT checked:** the FEEL of the pan on a real monitor (speed, whether it should start before the kneel is down); the reach constants against the other three characters' kneels (the same crouch pose, not measured separately); the touch layout (the thumb-stick, `TouchOverlay.STICK_CENTRE` (160, 484) / `STICK_R` 100, against the centred ring's dark disc: by the numbers the two edges are about 11 px apart mid-corridor (the ring's centre x is 479 whenever the picture can be centred; nearer a room's end it can sit further left, not computed), and the disc's edge is a soft fade; touch is synthetic-tested only and this has not been seen). An optional "reduce motion" setting was not added: the pan is a 0.45 s ease.

## Design notes
- **The player owns the state** (`pack_phase`: `""` / `kneel` / `open` / `stand`); the ring is a pure VIEW
  of it (`_process` shows it only in `open`), so it cannot desync, strand the game, or scale time. Any way
  out of play (death, a cutscene, escaping, a scene change) drops the ring within a frame.
- The ring's geometry and block rules are `scripts/ring_geo.gd` (`RingGeo.index_for` / `slot_position` /
  `ui_block_reason`) — what's left of the removed quick wheel.
- Number keys 1-5 and Q still equip / use while kneeling; attack / push are the ring's clicks.
- `HUD.action_key_name(action, fallback)` names the CURRENT binding for any hint (the wheel hint uses it too).

## Placeholder art — what's needed
**Joe has his own (round 53i):** `pack_kneel` (4 poses: stand, a step back, the lowering, kneeling - scrubbed by how far down he is) and `pack_open` (the kneeling pose he is left in, then a slow sort: 6 frames forwards and back at 4 fps) are ONE Pixel Lab take cut in two, so the open pack begins on the picture the kneel ends on (the owner had seen "a jump" and arms
"like a choo choo train" from the first two separate takes); `docs/JOE_SPRITE.md` has the numbers. The other three characters have **no bend-down / open-pack animation** in their sheets. v1 fakes it: crouch pose + a lean +
a code-drawn pack beside them. Real art wants a `kneel_down` (4-6 frames), `pack_open_loop` (rummaging, 4 frames),
`stand_up` (the reverse) and a proper pack sprite (closed / open) — drop them in `player.tscn` and swap
the `animated_sprite.play("crouch_idle")` calls in `Player._pack_tick` / `begin_pack`. The HUD button and the floor pack share the pixel `PackArt` drawing (`pack_art.gd`).

## Not built
- Drag-to-swap / reorder on the ring, and splitting stacks.
- A "quick-use" subset (the vision-board concept where favourites sit on the ring): the ring is the whole bag.
- ~~Removing the bottom strip~~ — DONE (owner round 26c): no bottom bar; the world fills the screen
  (`StairPan.HUD_BAR_H` 0). The hotbar itself is now hidden by default too (owner: "redundant if we have the wheel") — the pack IS the inventory,
  and the pack button is bottom-right; a loot item can be dragged onto it to take it.
- Stealth: opening the pack is silent. (A rummage noise is a possible cost.)
- A sound for the flap / the slam.

## The in-hand box (owner round 27)
The bottom-left "HAMMER 10 / 10 uses" text is gone, and so are two earlier looks (an outline ring, then a solid glossy
marble — "way too intrusive"). `hud_equip_box.gd` is a 76px little VIAL to the right of the name / mode / stamina
block: the equipped item's ICON inside dark glass holding a THIN, SMOKY, SEMI-TRANSPARENT liquid (never a solid fill —
it must not overwhelm the scene) whose COLOUR is the item's condition — ONE calm colour that drifts gradually with every
use: green (fresh) → yellow → orange → dark red → a faint grey smoke when BROKEN, with a crack over the icon
(`hud_equip_box.tint_for`, the single mapping; continuous, eased in real time). Things that don't wear (a bandage, a key)
sit in neutral slate; empty-handed = empty glass. The look is one canvas_item shader on the `Body` child (SDF shape, dark
glass, liquid that settles denser toward the walls and bottom, a bright lip catching light from the top-left, a soft gloss;
`density` is how much colour shows). **The icon is centred by its VISIBLE art** (`icon_offset`: the item icons aren't drawn centred in their 56x56 cells — a hammer sat low and left — so the box shifts each by its alpha bounds, whole pixels; locked for every item by `hud_wheel_test`). **The only number it ever shows is a gun's rounds** ("10/10" badge). Three shapes
(`HUD.set_equip_box_style`: `square` / `rounded` default / `circle`); `scene_capture` steps `eqstyle:` and `wear:` render
them. Locked by `hud_wheel_test`.

## The Codex (journal tab, owner round 27)
"An item codex that gives the details of durability per item so players can actually know by reading." The journal
(click the portrait) has a fourth tab, **Codex**: a legend of the box's colours, then EVERY item in sections (weapons /
tools / medical & supplies / keys / ammunition & cash / junk) with its icon, its durability ("10 uses", "Single use",
"8 wear marks (about 48 rounds)"), HOW it wears and what becomes of it when it runs out. `item_codex.gd` derives every
line from the real item data + the real rules (a landed swing spends 1 use; forcing spends 1; a barricade spends
`BARRICADE_COST` = door.gd's; a gun loses a mark per `GUN_SHOTS_PER_MARK` rounds; medical items spend a use only when
the heal happens; weapons/tools that run out stay BROKEN and a Toolbox rebuilds them, consumables are used up), so it
can't drift; `character_panel_test` checks every item is listed once with numbers from `Items.json`. The journal's
notebook tabs + pages were restyled as paper at the same time. Not built: discovery (every item is listed from the
start — a "???" until first found is easy to add), per-item lore, upgrades/perk effects on durability (the text is the
BASE value).

## Inventory flow (round 48h)

Three frictions the owner hit mid-playtest, all in one suite (`tests/inventory_flow_test.gd`):

- **Medical items stack, three to a slot** (`WorldState.MAX_MEDICAL_PER_SLOT`; item flag `is_medical` = a health item or the ice pack: bandages 006, first aid 007, torn clothes 009, painkillers 010, ice pack 011). The same item only, whole-strength units only (a half-used kit stands alone), never a weapon. Using a stack spends one dose and brings the next unit forward (`ItemInstance.spend_dose`). A dropped stack rejoins as a stack (`add_instance_to_inventory`); dragging one stack onto another in the ring or the hotbar pours units across (`merge_medical_slots`); a quest, a trade or a crafting recipe takes ONE unit; the merchant pays for every unit.
- **Found bullets load a carried gun when the pockets can't hold them** (`WorldState.take_found_ammo`): from the loot panel ([interact], double-click, drag onto the pack) and from a bundle lying on the floor. The panel's use key (`item_use`) and a drag onto the gun's wedge load the gun straight from the panel, even with room in the pack. What fits nowhere stays on the node / the floor with its new amount.
- **A dragged-out item lands on the side it was dragged to** (`HUD.drop_dir_for`: left or right of the player on screen; letting go right over them keeps the old short random toss). A thrown item leaves at 170-230 px/s and comes to rest ~80-155 px away; its saved position is where it came to rest.

## A found weapon, set beside the one in hand (owner round 48i)

> *"The player needs to know, without having to juggle inventory, which weapon is better, or more durable - that information should be more presentable."*

`scripts/item_compare.gd` (`ItemCompare`, locked by `item_compare_test`): a weapon that is NOT the one in hand shows its numbers against it, in three places - the **found-item panel** (a block under the description: "COMPARED WITH YOUR KNIFE", a melee weapon's rows are Damage / Speed / Reach / Stamina / Durability, a gun's Close hit / Magazine / Durability; a green ▲ or red ▼ delta, none where the two are level), the **floor-pickup pill** (one line of only what differs: `Sword   [Click] Take   ·   ▲ reach +18  ·  ▼ spd -1.3`) and the **pack ring** (the hovered slot's title card swaps its two stat lines for up to four compare rows). Every number is the SAME one combat reads: `player.gd`'s `WEAPON_DAMAGE / RANGES / COOLDOWN / stamina` tables plus the weapon's own workbench perks and tuning (`perk_add` / `perk_mult`), so what the card says is what the swing does; `weapon_kind` is checked against `player._get_weapon_type`. Like is set against like only (a blade / bat against a blade / bat, a gun against a gun; a gun and a knife have nothing to compare, so no card). An empty-handed player gets the weapon's own numbers. Other things fixed in the same pass: an **empty search** says one stable line ("Nothing." / "Just dust." ...) and closes instead of popping an empty panel (`LootUI.nothing_line`); the ring's right-click menu opens on the side of the slot the found-item panel is NOT on (it used to open under the panel).

## Looting a body (owner round 48i)

> *"Corpse recovery with two inventory rings side by side, drag items across, Arc Raiders style."*

A fallen character's body with things on it is searched on **two rings** (`scripts/body_ring.gd`, `BodyRing`; `body_ring_test`): [interact] or a click on the body kneels the player (the pack's own phase, so everything that closes the pack closes this) and opens the **pack ring on the right and the body's ring on the left**, level and both on screen (`BodyRing.pair_x` keeps the pair clear of the screen edges; `pack_wheel._show` asks for it when `HUD.body_ring.wants_pair()`).

| Do | Result |
|---|---|
| click an item on the body's ring, or drag it onto the pack ring | it moves to your pack, whole, with its wear / rounds / level / perks / count. A full pack: "Your pack is full." and it stays on the body |
| drag one of your items onto the body's ring | it is laid on the body (`WorldState.MAX_BODY_ITEMS` 8; "There is no room on the body.") |
| click the middle of the body's ring | take everything that fits |
| drag let go anywhere else | nothing happens (it never drops a body's things on the floor) |
| Esc / the pack key / a click in the world / a hit | the pack closes and the body's ring with it |

The body's contents live in `WorldState.player_corpses[key]`; the ring is only a view. Every move is one `WorldState` call (`take_body_item`, `put_body_item`, `take_body_all`, `loot_body_valuables`) that happens whole or not at all, so closing at ANY moment cannot lose or duplicate an item. **Notes and scrap need no slot** and are credited the moment the body is searched. A body with nothing left is spent: its record clears and its node frees itself (`player_corpse._process`). Interact again while searching takes nothing. **Fallbacks (the old take-everything-that-fits):** a character with only pockets (no pack to open), a pad as the device in use (the rings have no pad control yet), or a pack that cannot open right now (`pack_blocked_reason`). Not built: pad / keyboard selection on the body ring.

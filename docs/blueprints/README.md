# ROOM-MODULE BLUEPRINTS — the locked template

> Round 47: ordinary flats' BEDROOMS are no longer baked modules — they are a bare shell + seeded furniture pieces (`docs/FURNITURE.md`). The rules below (planes, kept-bare zones, node kinds) are still what the planner enforces, as data; the blueprints still show the baked modules (which story rooms keep).

**LOCKED** (owner round 13c): this folder is THE template for apartment room modules and their
scavenge nodes — for us and for any artist we bring in. It shows exactly where things may be drawn,
where the player stands and steps up, and where the nodes go. Every file here is **generated** from
the real rooms and checked by the pre-commit gate (`tools/run_all_tests.sh` runs
`python3 tools/gen_module_blueprint.py --check`): a room change that isn't reflected here, or a
step-up spot that something blocks, fails the gate. Never hand-edit these images — change the room,
then run `python3 tools/gen_module_blueprint.py`.

## What's here

| file | what it is | use it for |
|---|---|---|
| `template/module_template.png` | the blank module, annotated: every plane, every zone, the player to scale | read first: where things go |
| `template/module_template_balcony.png` | the same for balcony-capable rooms (study, dining room), with the balcony strip | those two room types |
| `template/module_guide_1x.png` | a **240 × 144 transparent guide layer**, pixel-exact | put it on a layer in your editor over your canvas |
| `template/module_guide_balcony_1x.png` | the guide layer with the balcony strip | study / dining room |
| `rooms/<type>/<module>_blueprint.png` | every existing room (30): its art dimmed, planes, nodes, light fixtures, step-up spots checked | worked examples, and a record of each room's node layout |
| `rooms/<type>/<type>_sheet.png` | a room type's five variants on one page | comparing variants |

## The canvas

- A module is exactly **240 × 144 px** (it was 320 until round 49h — owner: "modules are 20-25 % too wide"), origin top-left. Three sit side by side in an apartment;
  in the world a module sits at `(113 + slot × 240, 224)`, so **world y = local y + 224**. (Our own art tools draw each room on a 320 px DESIGN canvas whose vanishing point is x 160 and keep the
  central 240 columns — `docs/MODULE_WIDTH.md`; an outside artist simply delivers the 240 px module.)
- One art pixel = one game pixel (native scale, no upscaling). Fully **opaque** — no transparent
  pixels in the room art (they show as grey in game).
- The view is straight on, looking slightly down: depth recedes UP the screen (a table shows a top
  of ~5 px). Light from the top left, simple form shading, no painted light sources or glows — the
  engine adds real light (windows, lamps, fire) on top.
- The player is **58 px tall with a 28 px body** (measured from its sprite); enemies are taller.
  Doorways, furniture and headroom are sized around that.

## The Y planes (module-local; world = local + 224)

| local | world | plane |
|---:|---:|---|
| 0 | 224 | ceiling / back-wall top |
| 23 | 247 | interior doorway lintel |
| 8–69 | 232–293 | the WINDOW (frame rows 8–65, sill 66–69), on the left (frame x 28–79, sill 27–80) or the right (160–211, 159–212) — **bare wall** on the side the room keeps for it |
| 40 | 264 | node line — no STEP-UP (back-plane) node above it |
| 66 | 290 | FRONT node line — a node reached from the walking line sits no higher (about the player's head; `pixlib.FRONT_NODE_MIN_Y`, owner round 33) |
| 100 | 324 | wall / floor seam — where SET-BACK furniture stands |
| 20–100 | 244–324 | BALCONY DOORWAY (study / dining, on a balcony slot): x 8–92, sill on the seam |
| 64 | 288 | balcony handrail (the far edge of the balcony is 86 / 310) |
| 95 | 319 | BALCONY feet — actors out on the balcony (drawn × 0.74); `scripts/balcony_geo.gd` |
| 102–114 | 326–338 | STAND ZONE — bare floor in front of every back-plane node |
| 114–122 | 338–346 | FRONT furniture bases (sofas, beds, tables, chairs) |
| 115 | 339 | BACK PLANE feet — the player steps up here (drawn × 0.89) |
| 128 | 352 | interior floor |
| 129 | 353 | WALKING LANE feet — every actor stands here |
| 123–144 | 347–368 | the walking lane — keep clear; only flat things (rugs, stains) |
| 136 | 360 | front cut plane |
| 144 | 368 | module bottom |

## Kept bare (the art pipeline refuses the room otherwise)

- **The window's place**, on one side of the room: the frame (28,8)–(79,65) with its sill (27,66)–(80,69) on the
  left, or (160,8)–(211,65) with (159,66)–(212,69) on the right. Plain wall: the game hangs the window there, OVER the
  room's art, so whatever is under it loses that part. Behind the sill's four rows only, the back edge of what stands
  under the window (a worktop, a headboard) may be hidden. The pipeline slides a room's window up to 8 px along its
  wall to clear what hangs beside it, and refuses the room if that is not enough (`pixlib.WIN_FRAME`, `hang_window`);
  each room's own blueprint shows where its window hangs. (Until round 59 only the glass was kept clear, x ±22, and
  the frame sliced the edges off cabinets and mirrors.)
- **Wall-face sample columns** x 3 and x 236, rows 0–99: plain wall — the side walls are painted in
  perspective from these columns.
- **Balcony strip** (study, dining room only) x 4–96: the main art is bare wall and floor there; the
  strip's furniture is delivered as a separate layer, because on a balcony slot the BALCONY DOORWAY
  (`tools/art/balcony.py`, one shared piece with a morning / sunset / night look) is drawn there
  instead: a doorway in the back wall onto a loggia whose floor starts at the seam and recedes to a
  railing, the city beyond.
- **Stand zones**: rows 102–114, ±13 px either side of every back-plane step-up spot, bare floor.

## Scavenge nodes

Each node is a point ON a drawn piece of furniture, at y ≥ 40 (a FRONT node at y ≥ 66 — what hangs higher over a basin or a fixture that stands out from the wall is out of reach, so its things sit on the fixture). Three kinds:

- **FRONT** (gold) — on furniture standing out toward the lane; searched from the walking lane.
  **At least 2 per room.**
- **BACK PLANE** (blue) — on SET-BACK furniture against the wall (shelves, dressers, cabinets). The
  player steps up to it (feet 115). Nodes ≤ 40 px apart share one step-up spot, centred on the
  nodes that spawned — so keep **every front piece out of the stand zone** in front of them.
- **BALCONY STRIP** (green) — study / dining room only: on the strip's furniture (x 4–96).

A room typically has **5–8 nodes**; one visit activates only some of them (`room.gd`
ANCHOR_RANGES: 2–5, study and dining 2–4). Name each `anchor_<roomtype>_<thing>` (e.g.
`anchor_study_printer`) — loot is seeded by the name, so names are unique within a room type.

## Light fixtures

Draw lamps and ceiling lights **unlit** (a lampshade, a bulb on a flex, a tube) — the game lights
them. Every fixture has one point at its BULB (pale sun on the blueprints) with a kind: `table`,
`desk`, `floor`, `lava`, `lantern` (battery — works with the power off), `pendant`, `bulb`, `flush`,
`tube`, `chandelier`. In the afternoon and at night the game turns some of them on (seeded per flat —
never the same pattern twice; the night flickers and cuts out more; nothing in the morning; a burnt
flat has no power). Every room has at least one; ceiling lights hang from y 0–26, lamps stand on the
furniture they belong to (a chest, a desk, a bedside table) — never loose on the floor.

## Layout rules (owner rounds 9–13)

- **Spread it out**: one piece every ~45–55 px across the whole 240, so the nodes spread with it.
  Don't pile the furniture into one end. Leave a lamp or plant out rather than squeeze it in.
- **Loose things never stand alone mid-floor** (bags, boxes, bottles, toys, papers): against the wall
  or with the furniture they belong to (clothes at the foot of the bed, a basket on a table).
- **Seating faces something**: a room with a TV has the set centred on the back wall and the sofa
  facing it from in front, its back to us; without a TV the sofa faces the room and an armchair sits
  across the coffee table from it. Sofas are always drawn straight, full width. Turned armchairs and
  office chairs are built in 3D (`tools/art/chair3d.py`) so the angle is right.
- **Nothing that stands behind a front piece carries a node** — the player couldn't step up to it.
- **Stand-at fixtures come forward; tall storage stays a step-up** (owner round 18 — "the bathroom
  scene looks a bit more compact… these items a little more closer to the player, meaning we
  shouldn't always be needing to move up to a secondary plane to scavenge… some rooms have moving up
  to another scavenge plane, and some don't"). Things you use standing IN FRONT of them — a toilet, a
  basin, a bath, a washing machine, a vanity — reach 16–20 px out from the wall (their bases land in
  the 114–122 band) and are drawn as real solids (`tools/art/solid3d.py`); their nodes are FRONT
  nodes. Tall things you reach UP into against the wall — bookcases, wardrobes, dressers, a linen
  cupboard, a shower cubicle — stay set back, and their nodes are the step-up ones. So a room may have
  no step-up at all (bathrooms A–D — A's walk-in shower stands out into the room since round 33) or one (bathroom E's linen cupboard).
- **Situational foreground**: a thing out in the room must belong there — the bath on its feet, a
  champagne bucket BY the tub, a laundry basket BY the machine, a mat IN FRONT of the bath. Never a
  random piece standing alone mid-floor (the bathroom's clothes airer was removed for that).
- **Spread things along a top** (owner round 19): ornaments on a sideboard / dresser spread over its
  whole length — low things under a window slot, tall things clear of it — and stand on the MIDDLE of
  the top, not its front lip (the pipeline places anything drawn above a piece's `top` there).
- **Tell something** (owner round 19 — "active storytelling"): a room can show what happened in it — a
  knocked-over carton still dripping, a meal left mid-way, a child's height chart. Small animated
  details are marked with `pixlib.anim` (drip / drop / blink / static / spin) and played by
  `scripts/module_anim.gd`. Prefer one thing that went wrong (a cup on its side in its own spill) over a
  tidy row of objects on display (owner round 20).
- **Set-back pieces have depth** (owner round 14): draw the FRONT face; the pipeline
  (`pixlib.setback`) brings it forward a few px and extrudes a top and a side toward the module's
  centre, so leave ~5 px between a set-back piece and the window on the side facing the middle.
  An artist delivering finished art should draw that top and side in the same perspective (horizon
  at the ceiling, vanishing point at the module centre, x 120).
- No throws or blankets draped over sofas; fireplaces and other symmetric pieces are drawn
  mirror-exact.

## What an artist delivers, per room

1. `<type>_<variant>.png` — 240 × 144, opaque, drawn over the guide layer.
2. The FLOOR ALONE, drawn FLAT, rows 100–143 (240 × 44), repeating every 32 px across. The pipeline
   (`pixlib.persp`) puts it in perspective and exports `_floor.png` / `_floor_ext.png` (the end walls
   run it on past the module edge) — so a floor is authored flat and never drawn converging by hand.
3. Study / dining only: `<type>_<variant>_strip.png` — 240 × 144, transparent except the strip's
   furniture (x 4–96).
4. A node list: `name, x, y, kind` (front / back / strip), in the room's local pixels — and a light
   list: `x, y, kind` at each fixture's bulb (strip fixtures marked).
5. Optional: run-2 / run-3 versions of furniture that changes (a chair knocked over). The run looks
   (damp, cracks, mould, debris) are aged automatically by our pipeline from the run-1 art.

We bring the art in through the room pipeline (`tools/art/`, `pixlib.finish_module`), which checks
every rule above, writes the room scene, and then these blueprints are regenerated. The rest of the
art brief (tone, palette, lighting, naming) is `docs/ART_REQUIREMENTS.md`.

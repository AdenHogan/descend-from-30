# Descend From 30 - Art Requirements (v1)

A brief for contracting artists. Share this plus a few in-game screenshots. If anything
here is unclear, ask before starting a full set; a quick test frame saves re-work.

## The game in one paragraph

A 2D **side-scrolling** roguelike (Godot 4.6). You play survivors **descending a 30-floor
apartment building** during a zombie outbreak, scavenging apartments and fighting through
corridors, floor by floor, down to the lobby. One playthrough is **three characters** (a
morning, an afternoon and a night run) through the *same* building as it decays. Everything
plays on a **single flat walking plane** (the camera scrolls left and right; there is no
jumping or verticality in normal play).

## Tone: "cozy horror"

Warm, lived-in apartments turned dangerous. The dread comes mostly from **atmosphere, light
and decay**, but **blood and gore are welcome** as an element where a scene earns it (a
mauled corpse, a blood-slick floor, a spatter up a wall). Think: an ordinary building you
know, wrong. Grounded, slightly muted palette; strong, readable silhouettes.

## Art style: open

**Pixel art is one good fit but not the only one.** A painterly / cartoon full-art style
would suit this vibe just as well, for example *Valiant Hearts: The Great War*. Pitch
whichever style you are strongest in; what matters is the tone and readability set out here,
not the medium. (The current placeholders happen to be pixel art.) If you work in pixel art,
keep it pixel-perfect; if in full-art, deliver clean high-resolution art with transparent
backgrounds and we scale to fit.

---

## CRITICAL technical rules (read first, these prevent re-work)

1. **One feet baseline.** Every character and enemy stands on the **same floor line**.
   Author each sheet so the character's **feet sit at a fixed row within the frame**,
   identical across every frame and every character, and tell us that feet offset (or
   keep it at the very bottom of a tightly-cropped frame). Our current placeholder rigs
   were authored at different scales/paddings, so their drawn feet don't line up, the
   #1 thing to get right.

2. **Author art FLAT / neutrally lit, the engine does the lighting.** The game applies
   **real dynamic 2D lighting** on top of the art: warm ceiling-lamp pools, fire glow,
   cool moonlight, and darkness. So deliver art that is **evenly lit, near shadeless**,
   **no baked-in hard highlights or cast shadows** on characters/props. (A soft
   contact-shadow oval under the feet is fine and welcome.) Form-shading with gentle
   ambient volume is OK; directional "sun from top-left" baking is not, it fights the
   engine light. Every asset must still read when the only light on it is a **single
   warm pool in a near-black room** (our night runs).

3. **Author facing RIGHT.** The engine mirrors horizontally for left-facing. Avoid
   asymmetric details (text, single-shoulder bags) that look wrong flipped.

4. **Transparent background, no baked scenery.** Characters/props on their own
   transparent layer; never paint the corridor into a character sheet.

5. **Match the medium's discipline.** For **pixel art**: pixel-perfect, nearest-neighbour,
   integer frame sizes, crisp edges (no soft anti-aliased halos unless a glow is intended).
   For **full-art**: clean high-resolution art, transparent backgrounds, and we scale to fit.

6. **No flat drawings. Ever.** (Owner, round 48h: "We absolutely do not want any flat drawings anywhere. Even for wall art, there needs to be quality.")
   Rule 2 asks for *flat lighting* — no baked sun, no hard cast shadows — NOT for flat drawing. Every object must still read as a solid thing: its forms in
   several tones (a lit face, a shaded face, a darker contact edge, the material's own marks — grain, weave, sheen, creases), a visible top or thickness where
   it has one, a contact shadow where it touches something. A silhouette filled with one or two colours is a rejected delivery. Wall art is no exception: a
   framed picture has a bevelled moulding, a mat and a glass glint and casts a shadow on the wall; a paper notice has its tape or pins, curled corners, fold
   creases and print texture. Our own gate measures this (`tools/art/volume_audit.py`: a count of distinct tones, how much one colour covers, the tonal range) and
   rejects a sprite that fails — aim well above it. (In-house we bake a gentle upper-left light because the corridor's lamps are overhead; a contractor may use
   neutral ambient volume instead. Either is fine; a flat fill is not.)

---

## Canvas, scale & density

- The game renders **1152 × 648** (nearest-filter for pixel art).
- **Match the existing density.** Standard humanoids (player, zombies, NPCs) should read
  **~90-110 px tall on screen** standing. Author at a **tight native frame** (≈ 64 × 64
  for a normal human, larger for the Big Zombie/boss) and we scale in-engine, deliver
  native pixels + the intended scale factor.
  - The current player rig is 48², the zombie rigs 128² (mostly empty padding), please
    **don't** copy the padded 128² approach; use a tight crop with feet on the baseline.
- **Bigger creatures are taller, not lower**, the Big Zombie reads larger but its
  **feet still sit on the same floor line**.
- **Consistent character height (a live gameplay issue).** The current PLACEHOLDER player
  reads only ~56 px tall while the zombies are ~84-99 px, so the player is the odd one out,
  tall enemies (Long Arm, Spitter) tower and their attacks read as going over the player's
  head. New art must fix this: the **player and a standard zombie stand at roughly the same
  height**, with attack reach at a matching level; the Big is taller but proportioned so its
  hits still land. (Engine-side, the spit projectile and melee already connect regardless of
  the current mismatch; this is about how it *reads*.)

---

## World & scene dimensions (exact px)

These are the real in-engine sizes (measured from the scenes). The world uses a
**16 x 16 px tile grid at scale 1.0**, and everything shares **one feet/floor line
at world-Y 419** in the corridors. Author environment art to these footprints (native
px), or to a clean multiple of them, and tell us your tile size so we can slot it in.

| Scene / element        | Size (W x H px) | Tiles (16px) | Notes |
|------------------------|-----------------|--------------|-------|
| Screen / viewport      | **1152 x 648**  | 72 x 40.5    | Fixed render resolution (nearest-filter). |
| Corridor (mid-floors 1-29, `building_floors`) | **1120 x 192** | 70 x 12 | The main repeated set. Feet line Y 419; ceiling/floor band Y 243-435. Walkable X ~115-1235. Needs the decay-band + variety variants below. |
| Hallway (floor 30, tutorial) | **1120 x 192** | 70 x 12 | Same size as a corridor (band Y 243-435) so it stacks flush with floor 29 in the stair pan. |
| Lobby (ground floor)   | **1120 x 192**  | 70 x 12      | Bottom of the building; same band as a corridor; ONE stairwell (right). Grotesque decay band. |
| Apartment shell (`room`) | **992 x 160**   | 62 x 10      | The container an apartment's 3 modules sit inside; interior floor at Y 352. |
| Apartment room MODULE   | **240 x 144**   | 15 x 9       | One furnished room (bedroom / kitchen / bathroom / study / living / dining). **Three sit side by side** to make an apartment. This is the key modular unit, author each room type to exactly 240 x 144, feet/floor at the bottom. **Template + rules: `docs/blueprints/`.** |
| Maintenance room       | **416 x 176**   | 26 x 11      | Small safe utility room (workbench + fuse box). |
| Elevator car interior  | **192 x 160**   | 12 x 10      | The drawn car the player rides in (roomy enough for a 2nd occupant/NPC), centred in a full-screen dark shaft, so also supply the surrounding shaft/void treatment for the rest of the 1152 x 648 frame. |

- **Modules are the unit that repeats most**, so budget the anti-repetition variants
  (a few per room type) against this 240 x 144 footprint.
- **Corridors and the lobby span 1120px wide** but only the ~192px-tall band is on
  screen at once; author full-width strips (or tileable wall/floor/ceiling pieces we
  repeat) plus the door/stair/window/elevator fixtures that punctuate them.
- If you prefer to work larger and downscale, keep the **aspect ratios** above and the
  **feet-on-baseline** rule, and hand us the native size + intended scale.

---

## Asset list (by priority)

### Tier 0: brand / identity (do this first, it sets the look)
> **Update (owner round 48, final look round 48m): an in-house logo now exists** — `assets/logo/` (full logo, wordmark, the handprint alone, a square icon + `.ico`; PNG, plus a
> vector wordmark SVG, all on transparent backgrounds), built by `tools/art/logo.py`, with usage rules in `docs/logo/README.md`. It is the OWNER'S OWN bloodied handprint (photographed,
> cut out and drawn as a print, with drips that each end differently) directly behind a big 30, with DESCEND / FROM in Aldrich (set compact) beside it and the 30 in Barlow Condensed Bold,
> the lettering worn and flecked with a few strikes of blood. It is a working brand mark, not a commission: an artist is welcome to redraw it, keeping the brief below. The studio credit
> lockup (**Mammoth Games**) is not drawn yet. Wired into the title screen (round 48e / 48m); not yet the opening's title, the run-1 title card or the project icon.

- **Game logo / title wordmark** for **"Descend From 30"**, the single most visible
  piece of art (title screen, store page, marketing, app icon). The title screen today
  uses a plain pixel font (see the title screenshot) and needs a real designed logo.
  Deliver: (1) the **full logo** (any icon/mark + the wordmark), (2) a **wordmark-only**
  lockup, and (3) a small **square app-icon / favicon** mark that still reads at ~32-64px.
  Supply **light-on-dark and dark-on-light** versions on transparent backgrounds, and make
  it **scalable** (vector, or high-resolution raster). It should carry the cozy-horror tone
  (an ordinary building gone wrong; a sense of descent). Studio name for any credit lockup:
  **Mammoth Games**.

### Endings: the world OUTSIDE (owner's ask, a slot already built)
When a character escapes the building, the screen blooms white with **YOU SURVIVED** and the
run's stats, then **dissolves into a painting of the world outside**, then fades to black.
**Tone: the ambiguous horror-movie ending.** The survivor is out, but their fate is uncertain.
Not rescue, not doom: an empty street in hard daylight with smoke on the horizon, a small
figure walking away down a road of abandoned cars, a door swinging shut behind them. It's
quiet, it's open to interpretation, and something might still be out there.
- **Three stills, one per hour the character walked out into:** `escape_morning.png`,
  `escape_afternoon.png`, `escape_night.png`. These are the one exception to "author once,
  neutrally lit". They are full-screen stills outside the lighting system, so paint the time of
  day in.
- **Size:** 1152×648 (the screen), or native pixel art at 384×216 that we scale ×3. Opaque.
- **Drop-in:** put them in `assets/escape/`. The game picks them up automatically, and no code
  change is needed (`WorldState.escape_art`). Until they exist, the card goes straight to black.
- Optional later: a fourth still for the end of a whole three-run session (the last survivor).

### Tier 1: core actors (replace placeholders)
- **Player character** (full set). Animations: idle, walk, run, crouch-idle, crouch-walk,
  scavenge (searching a cupboard), **melee attack** (swing), **gun**: idle / walk / run /
  shoot, hurt/stagger, death, door-approach + knock (a step-up toward a door), balcony
  rope-lash + climb-down. Author neutral clothing (a scavenger/survivor). NOTE: the
  placeholder rig **already includes attack animation sheets** (melee swing + gun shoot) and
  the full walk/run/crouch/hurt/death cycles, use them as reference for timing/frame counts.
- **Multiple playable characters (future):** the health portraits + body shown are ONE
  character. We plan up to **~8 survivors, male and female body types**, each needing its
  own full body sprite set AND its own six health-state portraits.
- **Standard Zombie**, idle, walk, attack (lunge/grab), hit/stagger, death.
- **Big Zombie**, a **larger, heavier zombie with a heavy attack** (bulkier silhouette).
  (There is no separate "boss" asset, a corridor boss is just this Big rig, so it is NOT a
  distinct art item.)

### Tier 2: enemy variety (need DISTINCT silhouettes; today all five share one rig)
- **Crawler**, low to the ground, dragging itself (reads as *low* even in shadow).
- **Long-Arm**, elongated reaching arms (the long-reach threat).
- **Spitter**, ranged; also a small **spit projectile** sprite/anim.
- Each: idle, walk/move, attack, hit, death.

### Tier 3: NPCs
- **Merchant**, a shopkeeper who trades from inside the elevator car; **already in-game**
  (reuses the player sheet as a placeholder). Idle + a talk/gesture beat.
- **The neighbours (residents and survivors):** drawn in-house since round 60 (`docs/NEIGHBOURS.md`): fifteen people, 26 animations each, one sheet a person (64x60 cells, a row an
  animation, the feet on the cell's last row, the hips on column 32), on the player's own proportions. An artist can replace them a sheet at a time on the same grid.
- **More NPCs (future):** a barricade-keeper survivor and further story NPCs will need
  designing as the game grows, flag capacity for an expanding cast.

### Environment
- **Corridor / hallway set**, wall, baseboard/trim, ceiling, floor, **with VARIETY**. The
  player descends 30 floors; it must not feel like the same background 30 times. Need several
  **corridor variants** (layout / decor / wear) plus day-state & immersion differences so each
  stretch feels distinct (this is *separate* from the top-to-bottom decay bands below).
- **Apartment doors, by state**, closed, open, **locked**, **weak/damaged**,
  **barricaded**, **breached** (busted open). Same door, readable state changes.
  *Built (owner round 12, `tools/art/doors.py`):* ten doors, one horizontal strip each
  (`assets/doors/door_<name>.png`), **7 frames of 46×84** at native scale, bottom row on the
  corridor floor, casing included: 0 **closed** → 1-3 **opening** (the leaf, hinged LEFT, swings
  IN — its face narrows, its free edge shortens with depth, the flat's dark hall appears) → 4
  **open**, 5 **off its hinges**, 6 **kicked through**; plus `doorhole_<section>_<0..2>.png` (92×128 — the doorway TORN OUT, owner round 21b:
  102 rows of wall down to its foot on the door's floor line, then 26 rows of the door in pieces on the corridor floor), the
  wall broken back round a doorway-sized opening, its cut face showing, and the flat's hall visible through it in perspective. Keep leaves fairly LIGHT: the engine tints doors by state
  (warm = unlocked, reddish = locked).
  A commissioned door drops straight in if it keeps that strip layout.
- **Stairwells**, an *up* flight (visible steps) and a *down* shaft (dark opening).
- **Windows**, a stairwell window and an apartment **balcony** window/door (daylight
  comes through these; keep the glass able to read as lit).
- **Elevator**, corridor doors (closed/open) + the **interior car** (a small room the
  player rides in, roomy enough for the merchant).
- **Maintenance room**, small utility room: workbench, fuse box.
- **Lobby** (ground floor) and the **floor-30 hallway** (tutorial floor).
- **Apartment room modules**, bedroom, kitchen, bathroom, study, living room, dining
  room. Each a self-contained ~**240 px-wide** module (three sit side by side per
  apartment); furnish for scavenging. **Same anti-repetition rule as corridors:** a **few
  variations per room type** (not the same bathroom every time). **Work from the room
  template in `docs/blueprints/`** — it's locked: the exact canvas, every plane the player
  stands on, the zones that must stay bare, where scavenge nodes go, a transparent guide
  layer to draw over, the 30 existing rooms as worked examples, and what to deliver.

### Props
- Crate-stack **barricade** (blocks a stairwell), scavenge-anchor highlight, corpse,
  world-drop pickups, keys, wall-mounted fire extinguisher canister.

### UI / icons
- **38 inventory item icons** — BUILT in-house (round 25, `tools/art/item_icons.py` + `iconlib.py`):
  56×56 pixel art, shown 1:1 in the HUD slot and 2× in the loot panel; one top-left light, a darkened
  (not black) selective outline, cut out on transparency. An artist replacing them should keep that
  size, the transparent background and the "shape first, colour second, detail last" read.
  Contact sheets: `docs/art_reference/items/item_icons.png` (3×) and `item_icons_1x.png` (true size).
- HUD frame / slot art, a pixel display font is already in use (match its feel).

### FX
- Fire & smoke are currently **licensed sprite packs** (craftpix/Kenney), no bespoke
  fire needed yet, but a matching **impact/blood-hit** puff and a **muzzle flash** would
  help.

---

## Sectional identity: the descent DECAYS (a key pillar)

The infection is **worst at the bottom**, so the building should visibly rot the lower
you go. Please deliver corridor + door (and ideally room-dressing) variants across
**three bands**:

- **Floors 30-21 (top):** clean, intact, lived-in, an ordinary nice building.
- **Floors 20-11 (mid):** disturbed, damage, blood, disorder, things breaking down.
- **Floors 10-1 + lobby (bottom):** **grotesque**, heavy infection growth, biological
  corruption, ruin.

Descending should *feel* like sinking into something sick. Enemies can also pick up
per-band grime if budget allows.

**Current in-game corridor (owner round 12, `tools/art/corridor.py`):** three looks by
band — a faded hotel (21-29: teal damask, mahogany panels, red runner), tired residential
(11-20: mustard stripes, tongue-and-groove) and institutional (1-10: two-tone gloss, pipes,
checker lino) — each with three near-identical variants. On top: WEAR that worsens with depth
(damp, torn paper, holes, tags, pictures askew → missing → fallen, bin bags), the TIME SKIP
(runs 2/3 add more of the same + blood), and FIRE SCARS (soot/char over the stretch that
burned, kept across runs). Match that tone for any commissioned corridor art; previews in
`docs/art_reference/corridor/`.

## Time of day: the ENGINE handles it, not the art

Each run is Morning / Afternoon / Night. **We light and tint that dynamically** (morning
bright daylight; afternoon a cool dusk with warm interior pools; night near-black lit
only by lamps/fire). **Author each asset once, neutrally lit**, do **not** deliver
separate day/night versions unless we ask.

---

## Deliverables & naming

- **PNG**, transparent, nearest-filter-safe.
- Sprite sheets as **horizontal strips, one animation per row** (or per-file frames),
  either is fine, just be consistent and tell us the layout.
- For each animation give: **name, frame count, frame size, suggested fps, loop or
  one-shot**, and the **feet/pivot offset**.
- Naming: `subject_anim.png`, e.g. `player_walk.png`, `zombie_standard_attack.png`,
  `door_barricaded.png`, `corridor_wall_low.png`.
- First, a **palette swatch** + one **"hero" mock** of a lit corridor with a character
  in it, so we can lock the look before you produce full sets.

## Inventory items (36, for icons)

001 Knife · 002 Hammer · 003 Sword · 004 Gun · 005 Canned Food · 006 Bandages ·
007 First Aid Kit · 008 Clothes · 009 Torn Clothes · 010 Painkillers · 011 Ice Pack ·
012 Golf Club · 013 Cricket Bat · 014 Baseball Bat · 015 Flashlight · 016 Bullets ·
017 Aluminium Baseball Bat · 018 Rope · 019 Toolbox · 020 Fuse · 021 Battery ·
022 Apartment Key · 023 Broken Bottle · 024 Empty Bottle · 025 Old Magazine ·
026 Takeaway Boxes · 027 Dead Plant · 028 Broken Remote · 029 Pile of Paperwork ·
030 Old Shoes · 031 Empty Wallet · 032 Broken Umbrella · 033 Bank Notes ·
034 Screwdriver · 035 Crowbar · 036 Fire Extinguisher

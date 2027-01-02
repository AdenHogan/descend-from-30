extends Node

const ROOM_POOL = ["bedroom", "bathroom", "study", "kitchen", "living_room", "dining_room"]
# Balcony rooms live only in study/dining modules. A balcony must always have a
# balcony room directly below it (THREE_RUN_ARC balcony rule), so balconies are
# seeded per APARTMENT COLUMN (not per apartment): a fraction of columns are
# "balcony columns", and in one — the same seeded interior slot on EVERY floor —
# generation forces a study or dining room. Column-only seeding makes the balcony
# a continuous vertical stack, so every balcony (except floor 1) has one below.
const BALCONY_ROOMS = ["study", "dining_room"]
const BALCONY_GEO = preload("res://scripts/balcony_geo.gd")   # the balcony plane's numbers
const ModuleGeo = preload("res://scripts/module_geo.gd")      # the module width (docs/MODULE_WIDTH.md)
const BALCONY_COLUMN_CHANCE = 0.5
# Balconies come in vertical PAIRS, never stacks: a descendable "top" balcony has
# exactly one partner "bottom" balcony directly below it, and descending is
# one-and-done (the bottom is a dead-end, even if the seed puts another balcony
# further down). Tops in a column are spaced >= this many floors apart so pairs
# never touch — a bottom is never also a top.
const BALCONY_PAIR_PERIOD = 6
# Descending a balcony on a rope: the climb costs stamina (StaminaRules.CLIMB_COST), and doing it winded risks losing grip and falling the rest of the way (a lighter injury than a
# deliberate jump). Round 54c: the slip chance reads where the climb's cost comes OUT of - above the reserve (safe), out of the reserve (moderate), not payable at all (high).
const BALCONY_STAMINA_COST = StaminaRules.CLIMB_COST
const BALCONY_SLIP_CHANCE_MODERATE = 0.35
const BALCONY_SLIP_CHANCE_HIGH = 0.70
# A lashed rope stays tied to the balcony (persists), so re-descending — this run
# or a later one — needs no rope. Keyed "apartmentId:slot".
var roped_balconies: Dictionary = {}
# The no-rope jump warning is a one-time teach: it fires ONCE per run the first
# time the player tries a bare drop, then never again that run (per-run flag).
var balcony_jump_warned: bool = false
# The context line the first time the player enters each CHARRED (burnt-out) apartment (per apartment, per
# run — owner round 34: it used to be once per GAME, so by run 3 a gutted flat said nothing). Keys "apt:run".
var charred_intro_seen: Dictionary = {}
const CHARRED_INTRO_LINES := [
	"Gutted. The fire took everything in here — whatever's left is scrap, not worth a proper search.",
	"Burned right down to the studs. Anything that survived is just scrap now.",
	"Nothing in here came through that fire. Scrap and cinders, that's all it's good for.",
]


func charred_intro_line(apartment_id: String) -> String:
	return CHARRED_INTRO_LINES[posmod(hash(str(master_seed) + "charredline" + apartment_id), CHARRED_INTRO_LINES.size())]


## True (once) the first time a charred flat is entered this run — the caller says the line.
func take_charred_intro(apartment_id: String) -> bool:
	var k := apartment_id + ":" + str(current_run)
	if charred_intro_seen.has(k):
		return false
	charred_intro_seen[k] = true
	return true
# Transient hand-off across the descent scene swap: a hard landing sets this so
# the arriving player can flash the hurt pose. Consumed on arrival (room.gd).
var balcony_arrival_hurt: bool = false
# The injury a descent will spend AT TOUCHDOWN (BalconyPan applies it then, so
# the HP/portrait drop is synced with the hurt flare, not the fall's start).
var balcony_pending_injury: int = 0
const MAX_INVENTORY_SLOTS = 5
const SLOT_CAP = 7                    # the most a pack can ever hold: 5, +1 Deep Pockets, +1 Pack Mule — an offered slot is a GIVEN slot (owner playtest: Pack Mule "offered a 7th and gave nothing")
## Without a backpack a character can only hold what fits in their hands and pockets (docs/BACKPACK.md).
const POCKET_SLOTS = 2
## …but only ONE of those is carried comfortably: a second item without a backpack OVERLOADS the character —
## max stamina is cut to OVERLOAD_STAMINA_MULT while it lasts, and it snaps back the moment they're down to one
## (or take the pack). See `is_overloaded` / `sync_overload`.
const FREE_CARRY = 1
const OVERLOAD_STAMINA_MULT = 0.5

## THE BACKPACK RULE (owner round 27): when on (the real New Game turns it on), every character starts a
## run with NO inventory beyond `POCKET_SLOTS` items in their pockets, and the backpack lies on the floor
## of Floor 30 (beside 3001; the first run's is in 3003) — picking it up is what gives the full bag, the
## pack ring and the quick wheel. Off by default so a plain `new_game()` (every test) keeps the classic
## five slots; saved, so a Continue keeps its rule (an old save has none = off).
var packless_rule: bool = false
## Does this character carry a backpack? Per-run (a new character starts without one under the rule).
var has_backpack: bool = true
## A backpack found by ANY character stays found: every later character of the playthrough comes in with it
## already on their back (owner round 37: "if player 1 picks up the backpack, players 2 and 3 will just
## automatically have it equipped"). Per-playthrough (reset by new_game, saved); only meaningful under the rule.
var backpack_found: bool = false

## THE STORY RULE (owner round 37; docs/CHARACTER_STORIES.md): when on (the real New Game turns it on, like
## `packless_rule`), the four characters' personal openings run for real — Joe is always the tutorial's
## character, Alex's neighbour lies dead on floor 29, Vivianne's cat is about, a run's quest banner shows. Off by
## default so a plain `new_game()` (every test) keeps the random cast and an untouched building. Saved.
var story_rule: bool = false
## THE SURVIVOR RULE (owner round 39; docs/NPC_AI.md): when on (the real New Game turns it on, like `packless_rule` /
## `story_rule`), the building holds its survivors — corridor defenders and waiters, hiders in walk-in flats, the quests'
## people. Off by default so a plain `new_game()` (every test that builds a corridor with its own enemies) keeps a floor
## with ONLY what the test put there: a random bat-carrying defender fighting the test's zombies made enemy_variety_test
## flaky. Saved (an old save has none = off).
var survivor_rule: bool = false
## THE FOLLOW RULE (owner round 49m; below, "FLAT FOLLOWERS"): when on (the real New Game turns it on, like `survivor_rule`), the dead
## that are chasing you when you step into a flat may come in after you. Off by default for the same reason as the survivor rule - every
## test that walks into a flat with its own enemies about would otherwise meet a follower on a coin flip. Saved; a save made before this
## rule inherits `survivor_rule` (the real game's saves have it on), so the owner's existing games get followers too.
var follow_rule: bool = false
## THE PLANT RULE (round 51e; scripts/plant_sites.gd): when on (the real New Game turns it on, like `survivor_rule`), a corridor floor from 12 down to 2 may be held by a BULB - the rooted plant that
## cannot be passed or pushed - with the parts of a molotov lying on the floor for it. Off by default for the same reason as the survivor rule: every test that builds a corridor with its own enemies
## would otherwise meet one on a coin flip. Saved; a save made before this rule inherits `survivor_rule` (the real game's saves have it on), so the owner's existing games get plants too.
var plant_rule: bool = false
## Tests / tools only, never saved, never set by the game: -1 = the plant rule decides, 0 = never a Bulb, 1 = every floor the geometry rules allow (12..2, no haven / husk / boss / survivor) holds one.
var dev_bulb: int = -1
## Where each floor's Bulb stands THIS run: "floor:run" -> {"x": float (-1.0 = none here), "parts": bool (its molotov parts are on the floor)}. Decided the first time a floor is built and kept (a rooted plant does
## not move when the building shifts); cleared by new_game and the time skip. String keys only (JSON). Saved.
var bulb_sites: Dictionary = {}
## This playthrough casts Joe as its FIRST character (the tutorial's). Decided by new_game, saved with the cast.
var joe_opens: bool = false
## THIS run's personal quest: -1 = not begun, else the stage reached (0 = the opening objective). Per-run (reset by
## new_game / advance_run), saved. `run_story_flags` records the one-off beats this run (str keys, saved).
var run_story_stage: int = -1
var run_story_flags: Dictionary = {}
const MAX_AMMO_PER_SLOT = 40       # bullets stack in ONE slot (owner round 48i: "Screw it, let bullets stack. That's a better UI proposal" - it was 8, so a few clips took the bag)
const WORLD_DROP_SCRIPT := preload("res://scripts/world_drop.gd")   # REST_LIFT for live drops
const MAX_THROWABLE_PER_SLOT = 3   # cans / bottles held per slot (was one-and-done)
const MAX_MOLOTOV_PER_SLOT = 2     # a Molotov is a weapon, not a distraction: two to a slot (owner round 48i: "molotovs can stack up to two")
const MAX_FUSE_PER_SLOT = 3        # the elevator needs exactly 3 — one slot holds a full set
const MAX_MEDICAL_PER_SLOT = 3     # the same bandages / first aid kit / painkillers / ice pack share a slot (owner round 48h: "up to three… Not weapons though")
const CAN_SCAVENGE_BOOST = 1.18    # cans spawn 18% more, so they're a real option
const CLOTHES_BEDROOM_BOOST = 1.30 # clothes +30% in bedrooms (3 make a clothes-rope)

var master_seed: int = 0
var current_apartment_id: String = ""
var apartment_layouts: Dictionary = {}
var exit_spawn_x: float = 0.0
var stair_spawn_side: String = ""
var current_floor: int = 30
var stair_direction: String = ""
var spawn_source: String = ""
var is_first_run: bool = true
# --- PLAYER PROFILE -------------------------------------------------------
# Deliberately NOT part of savegame.json: the save is one playthrough, the
# profile is the person. It records that this player has already been taught the
# game, so pressing Play in the editor (or starting a fresh game) no longer
# replays the Floor 30 tutorial for someone who has seen it. Lives beside
# keybinds.cfg in user://.
const SLOT_COUNT := 3
var active_slot: int = 1

# Per-slot files. The SAVE is one playthrough; the PROFILE is the player behind
# it — runs attempted, runs survived, whether they have been taught the game —
# plus a small mirror of the save's headline facts (floor, which run of the
# arc) so the select screen can describe a slot without parsing its save JSON.
func profile_path(slot: int = -1) -> String:
	return data_dir() + "slot_%d_profile.cfg" % (active_slot if slot < 0 else slot)


func slot_save_path(slot: int = -1) -> String:
	return data_dir() + "slot_%d_save.json" % (active_slot if slot < 0 else slot)


# Where saves, profiles and keybinds live. A TEST or DEV-TOOL run (launched with a res://tests/
# or res://tools/ scene) gets its own sandbox folder, so running the suite never touches the
# player's real saves: profile_test / profile_ui_test DELETE slots, settings_test resets the
# keybinds, and most suites rewrite the profile (tutorial flag, Descent Valour, kept perks).
var _data_dir := ""


func data_dir() -> String:
	if _data_dir == "":
		_data_dir = "user://"
		for a in OS.get_cmdline_args():
			if a.begins_with("res://tests/") or a.begins_with("res://tools/"):
				_data_dir = "user://test_sandbox/"
				DirAccess.make_dir_recursive_absolute(_data_dir)
				break
	return _data_dir


var tutorial_completed: bool = false
var runs_made: int = 0
var runs_successful: int = 0
# Wall-clock time actually spent playing this profile. Ticks only while the HUD
# is up, so menus and the profile screen do not inflate it.
var playtime_seconds: float = 0.0
# Fate of each survivor in the three-run arc, indexed 0..2 (morning / afternoon
# / evening): "" not yet played, "alive" the one in progress, "survived" made it
# out, "dead" did not. This is what the three portrait boxes on a profile card
# read from.
var run_outcomes: Array = ["", "", ""]

# CROSS-RUN MEMORY / chronicle (owner: "connecting memory across the three runs"). One record
# per run (index 0..2): who the character was, their fate, how DEEP they got (records +
# permanent-upgrade hook), the world TRACES they left (doors forced, fires doused…), and the
# THOUGHTS collected about them (their own lore, unlocked when their body is recovered, plus the
# comments later characters leave on finding them). This is what makes the three descents feel
# like ONE connected story. Persisted in the save; the best depth is also written to the profile
# as a permanent record. Cleared by new_game.
var run_chronicle: Array = []          # of Dictionary, see _blank_chronicle_entry
var best_depth: int = 30               # deepest floor EVER reached (lowest number); profile record

# JOURNAL / diary stats (the character sheet the health-portrait button opens). Per-run tallies
# reset each character (new_game / advance_run); the map memory is cross-run within a playthrough.
var run_kills: int = 0                  # enemies this character has put down this run
var run_scavenged: int = 0             # items taken from scavenge anchors this run
var run_apartments_looted: Array = []  # distinct apartment ids this character has looted this run
var visited_floors: Dictionary = {}    # str(floor) -> true : the MAP's fog-of-war memory
var floors_enemy_seen: Dictionary = {} # str(floor) -> true : floors where the dead were sighted
# THE MAP'S DETAIL (owner round 48i: "it should show us what we've seen so far in the building"): where the dead / the living were LAST SEEN
# standing in a floor's corridor, and the flats the player has stood inside. Cross-run, saved, cleared by new_game (like the fog itself).
var map_sights: Dictionary = {}        # str(floor) -> {"dead": [x…], "people": [x…], "run": n}  (world x, snapped to 8 px, at most MAP_SIGHT_MAX each)
var map_entered: Dictionary = {}       # str(apartment id) -> true
const MAP_SIGHT_MAX := 14
# What hovering on the map tells (owner 2027-01-02: "information that the player has learned, like if they listened and heard monsters inside, or what loot might still be there"). Nothing here is
# a secret the player has not found out: `map_heard` is what a finished listen said, `map_flats` what was in a flat when they last stood in it. Cross-run, saved, cleared by new_game.
var map_heard: Dictionary = {}         # str(apartment id) or "below:" + str(floor) -> {"what": a _listen_category, "count": exact (-1 = only roughly), "who": "" | "someone" , "run": n}
var map_flats: Dictionary = {}         # str(apartment id) -> {"places": [names of what was still to search], "dead": n, "run": n}


## A listen that ran to its end (player.gd): `at` is the flat, or "below:<floor>".
func note_heard(at: String, report: Dictionary) -> void:
	var who := "someone" if str(report.get("resident", "")) != "" or str(report.get("event", "")) != "" else ""
	map_heard[at] = {"what": str(report.get("category", "none")), "count": int(report.get("count", 0)) if has_trait_flag("exact_hearing") and not bool(report.get("has_big", false)) else -1, "who": who, "run": current_run}
	if map_flats.has(at):
		map_flats[at].erase("dead")                # what they have just heard is newer than what they saw


## What is in a flat, as the player leaves it or opens the journal in it (room.gd). Seeing it is newer than having heard it.
func note_flat(apartment_id: String, places: Array, dead: int) -> void:
	map_flats[apartment_id] = {"places": places, "dead": dead, "run": current_run}
	map_heard.erase(apartment_id)


## The places in a flat the player has seen and not searched yet; -1 when they have never been in.
func flat_places_left(apartment_id: String) -> int:
	if not map_flats.has(apartment_id):
		return -1
	return Array(map_flats[apartment_id].get("places", [])).filter(func(n): return not is_anchor_searched(apartment_id, str(n))).size()


## The items the player knows are still in a flat: found and left in the drawer, or dropped on its floor.
func flat_left_behind(apartment_id: String) -> Array:
	var out: Array = []
	for k in searched_anchors:
		if String(k).begins_with(apartment_id + ":") and searched_anchors[k]:
			var id: String = str(get_anchor_item(apartment_id, String(k).trim_prefix(apartment_id + ":")))
			if id != "" and ItemData.items.has(id):
				out.append(id)
	for k in world_drops:
		if str(world_drops[k].get("apartment_id", "")) == apartment_id and ItemData.items.has(str(world_drops[k]["item_id"])):
			out.append(str(world_drops[k]["item_id"]))
	return out

const HEALTH_WORDS := ["Healthy", "Hurt", "Injured", "Wounded", "Severely Wounded", "Dying"]


func health_word() -> String:
	# player_health stores the 0..5 HealthState stage (player.gd writes it), so the diary can
	# show the condition in WORDS, matching the portrait.
	return HEALTH_WORDS[clampi(player_health, 0, HEALTH_WORDS.size() - 1)]


func note_kill() -> void:
	run_kills += 1


func note_scavenge(apartment: String) -> void:
	run_scavenged += 1
	if apartment != "" and not (apartment in run_apartments_looted):
		run_apartments_looted.append(apartment)


func note_floor_visited(floor_num: int) -> void:
	# The map remembers every floor this playthrough has set foot on (fog clears with descent).
	visited_floors[str(floor_num)] = true


func note_enemies_on_floor(floor_num: int) -> void:
	floors_enemy_seen[str(floor_num)] = true


## Remember who is standing in a floor's corridor right now (called on a slow cadence by the LIVE floor, never a backdrop): the live dead and the
## living people under `root`. What the player saw last is what the map shows, so a cleared corridor shows none.
func note_floor_sight(floor_num: int, root: Node) -> void:
	if floor_num < 0 or root == null or not is_instance_valid(root):
		return
	var dead: Array = []
	var people: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if root.is_ancestor_of(z) and not (("is_dead" in z) and z.is_dead) and not z.is_in_group("pan_scenery") and dead.size() < MAP_SIGHT_MAX:
			dead.append(snappedf(z.global_position.x, 8.0))
	for grp in ["survivor", "resident_npc"]:
		for p in get_tree().get_nodes_in_group(grp):
			if root.is_ancestor_of(p) and people.size() < MAP_SIGHT_MAX:
				people.append(snappedf(p.global_position.x, 8.0))
	map_heard.erase("below:" + str(floor_num))
	map_sights[str(floor_num)] = {"dead": dead, "people": people, "run": current_run}
	if not dead.is_empty():
		floors_enemy_seen[str(floor_num)] = true


func note_apartment_entered(apartment_id: String) -> void:
	if apartment_id != "":
		map_entered[apartment_id] = true


func scene_has_live_zombies(root: Node) -> bool:
	# Only zombies that belong to `root` (this floor's scene). During a stair pan the floor just
	# left is still in the tree, so the global group alone would credit ITS dead to this floor.
	for z in get_tree().get_nodes_in_group("zombie"):
		if root.is_ancestor_of(z) and not (("is_dead" in z) and z.is_dead):
			return true
	return false


func note_floor_arrival(root: Node, floor_num: int) -> void:
	# Everything a floor ARRIVAL records for the journal + cross-run memory — the ONE entry point
	# for every scene you can arrive in (corridors live or by stair pan, hallway 30, lobby 0).
	note_floor_reached(floor_num)          # deepest floor + the permanent best_depth record
	note_floor_visited(floor_num)          # clears this floor's fog on the journal map
	if scene_has_live_zombies(root):
		note_enemies_on_floor(floor_num)
	CharacterStory.on_floor_arrival(floor_num)   # a personal quest may turn on where you are (Joe's first descent)
	# (run boons are the MERCHANT's since round 33 — shop_ui.open queues one, not the arrival)


# ============================================================
# PROGRESSION tiers 2 + 3 (docs/PROGRESSION.md; data in progression.gd)
# ============================================================
# (Tier 2 — the old per-character RUN BOONS — is gone: the merchant now makes ONE offer of three from the merged pool
# (UPGRADE_POOL + Progression.RUN_BOONS) and every pick is kept for the whole arc. Old saves' boons are folded into active_upgrades on load.)
# Every perk ACQUIRED this session (merchant upgrades + run boons, any of the 3 runs) — the pool
# the end-of-session Descent Valour offer draws from. Game save; cleared by new_game only.
var session_perks: Array = []
# Tier 3 — DESCENT VALOUR: the PROFILE's permanent tier (saved in the profile, never wiped by a game).
var valour: int = 0                    # banked Descent Valour
var permanent_perks: Array = []        # perk ids kept forever (max Progression.PERMANENT_CAP)
var valour_offer: Array = []           # the unresolved end-of-session offer (survives a quit)
var last_valour: Dictionary = {}       # the last session's scoring: {"runs": [...], "total": n}
var _valour_scored_seed: int = 0       # master_seed already scored (never bank one session twice)


func note_perk_acquired(perk_id: String) -> void:
	if not (perk_id in session_perks):
		session_perks.append(perk_id)


# THE END OF A SESSION (the third character escaped or fell): score every run's depth into
# Descent Valour, bank it to the profile, and roll the offer — up to OFFER_COUNT perks drawn
# UNIFORMLY at random (no weighting) from the ones acquired this session, never one already
# permanent. Idempotent per playthrough. Returns {"runs": [{run, character, deepest, escaped,
# valour}], "total": n}.
# Tests only: a non-zero seed makes the end-of-game draw repeatable (0 = truly random, the game).
var offer_rng_seed: int = 0
# Tools only (tools/scene_capture --seed): a new game uses this seed instead of a random one, so a
# capture can be pointed at a known flat. 0 = random (the game never sets it).
var dev_seed: int = 0
var dev_overgrowth: float = -1.0            # DEV: >= 0 forces every floor's overgrowth level (F1 menu); -1 = the real curve (never saved)


func finish_session() -> Dictionary:
	if _valour_scored_seed == master_seed and not last_valour.is_empty():
		return last_valour
	# Anything the shopkeeper still holds, unclaimed, goes with the player to the next game — never lost.
	for data in handoff_items:
		carry_items.append(data)
	handoff_items = []
	_ensure_chronicle()
	var runs: Array = []
	var total := 0
	for i in 3:
		var e: Dictionary = run_chronicle[i]
		var escaped := String(e.get("outcome", "")) == "escaped"
		var deepest: int = 0 if escaped else int(e.get("deepest_floor", 30))
		var quests: int = int(e.get("quests_completed", 0))
		var npcs: int = int(e.get("npcs_aided", 0))
		var kills: int = int(e.get("kills", 0))
		var nodes: int = int(e.get("nodes", 0))
		var flats: int = int(e.get("flats", 0))
		var v: int = Progression.valour_for_run(deepest, escaped, quests, npcs, _door_valour_of(e), kills, nodes, flats)
		total += v
		runs.append({"run": i + 1, "character": String(e.get("character", "")), "deepest": deepest,
			"escaped": escaped, "quests": quests, "npcs": npcs, "kills": kills, "nodes": nodes, "flats": flats, "valour": v})
	valour += total
	var pool: Array = []
	for id in session_perks:
		if not (id in permanent_perks) and not Progression.perk_info(id).is_empty():
			pool.append(id)
	var rng := RandomNumberGenerator.new()
	if offer_rng_seed != 0:
		rng.seed = offer_rng_seed           # tests only: a repeatable draw
	else:
		rng.randomize()
	valour_offer = []
	var luck := get_perk_luck()
	if luck > 0.0:
		# Fortune's Favour: still ONLY perks selected this game — just likelier the coveted ones.
		valour_offer = Progression.weighted_draw(rng, pool, Progression.OFFER_COUNT, luck)
	else:
		while valour_offer.size() < Progression.OFFER_COUNT and not pool.is_empty():
			valour_offer.append(pool.pop_at(rng.randi() % pool.size()))
	last_valour = {"runs": runs, "total": total}
	_valour_scored_seed = master_seed
	save_profile()
	return last_valour


# Buy one perk from the offer to keep forever ("" on success). When the collection is FULL,
# `trade_out` names the permanent perk it replaces (refunded Progression.TRADE_REFUND of its cost).
func buy_permanent(perk_id: String, trade_out: String = "") -> String:
	if not (perk_id in valour_offer):
		return "That perk isn't on offer."
	var cost := Progression.perk_cost(perk_id)
	var refund := 0
	if trade_out != "":
		if not (trade_out in permanent_perks):
			return "You don't hold that perk."
		refund = Progression.trade_refund(trade_out)
	elif permanent_perks.size() >= Progression.PERMANENT_CAP:
		return "Your legacy is full — choose one to trade out."
	if valour + refund < cost:
		return "Needs %d Valour (you have %d)." % [cost, valour]
	permanent_perks.erase(trade_out)
	valour += refund - cost
	permanent_perks.append(perk_id)
	valour_offer = []                       # ONE purchase per session
	save_profile()
	return ""


# Walk away from the offer, keeping the Valour for a later session.
func decline_valour_offer() -> void:
	valour_offer = []
	save_profile()


# --- THE DOOR STASH (owner, round 3 — "a little like the Arc Raiders safe pocket") -----------
# Pressing to leave the lobby door, an escaping character's kit is SCRAPPED AT THE DOOR for Valour
# (Progression.door_valour — every weapon's worth by level, + DOOR_BRAVE_BONUS for leaving nothing
# behind: "brave the unknown"), or they LEAVE ONE item by the door, forfeiting that item's worth and
# the brave bonus (round 4: "a real hard choice"). A left item is STASHED FOR A
# FUTURE GAME SESSION — never handed to the next characters of THIS session. The next game's first
# character gets it free from the shopkeeper at their first merchant visit (floor 25), right after
# that visit's upgrade pick. It keeps its full state (level, perks, durability — an upgraded
# legendary weapon carries over as-is). Never lost: a skipped floor 25 → the next merchant visit;
# full pockets → he keeps it till there's room; several escapes → all stashed; unclaimed at the end
# of that game → it rolls to the one after.
var handoff_items: Array = []          # the stash the shopkeeper holds THIS game (game save)
var carry_items: Array = []            # stashed for the NEXT game (profile)
# Left at the door but NOT yet written to the profile: committed (commit_door_stash) only once the
# exit is past the point of no return, right beside the save that drops it from the pockets. Quit
# during the white card → the item is still in the last save's pockets and NOT in the stash (never
# duplicated, never lost). Transient — never saved.
var door_stash_pending: Array = []


# Inventory slots that can be left by the door: UPGRADED weapons only (owner, round 5 — "we don't
# want any old junk"). Lv1 weapons, tools, junk, keys and cash stay out of the stash.
func handoff_candidates() -> Array:
	var out: Array = []
	for i in inventory.size():
		if Progression.door_worth(inventory[i]) > 0:
			out.append(i)
	return out


# Leave the item in `slot` for whoever comes next. Returns its display name ("" = not allowed).
func leave_for_next(slot: int) -> String:
	if not (slot in handoff_candidates()):
		return ""
	var inst = inventory[slot]
	var label: String = _handoff_label(inst)
	var data: Dictionary = instance_to_dict(inst)
	inventory.remove_at(slot)
	door_stash_pending.append(data)         # for the NEXT game session — not this one's runs
	_ensure_chronicle()
	run_chronicle[clampi(current_run - 1, 0, 2)]["left_behind"] = label
	return label


func commit_door_stash() -> void:
	if door_stash_pending.is_empty():
		return
	carry_items.append_array(door_stash_pending)
	door_stash_pending = []
	save_profile()


func _handoff_label(inst) -> String:
	return inst.get_display_name() + (" " + inst.tier_label() if inst.level > 1 else "")


# THE DOOR, scored: the escaping character's kit (what's still in the pockets — a stashed item has
# already left them) is scrapped for Valour; `braved` (nothing left by the door) adds the brave
# bonus. Recorded in the chronicle for finish_session + the white card. Returns the Valour.
func note_door_scrap(braved: bool) -> int:
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(current_run - 1, 0, 2)]
	# Braving only counts when there was something worth keeping (an upgraded weapon) to give up.
	braved = braved and not handoff_candidates().is_empty()
	var v: int = Progression.DOOR_BRAVE_BONUS if braved else 0
	var melted: Array = []
	for inst in inventory:
		var w: int = Progression.door_worth(inst)
		if w > 0:
			v += w
			melted.append(inst.get_display_name())
	e["braved"] = braved
	e["door_valour"] = v
	e["door_scrapped"] = melted
	return v


func handoff_pending() -> bool:
	return not handoff_items.is_empty()


# The shopkeeper hands over what was left (called by the shop once THIS visit's upgrade is
# resolved). Everything that fits goes to the pockets; what doesn't stays with the merchant for a
# later visit. Returns {"given": [labels], "kept": [labels]}.
func collect_handoff_gifts() -> Dictionary:
	var out := {"given": [], "kept": []}
	var still: Array = []
	for data in handoff_items:
		var inst = instance_from_dict(data)
		inst.crossings += 1                 # it came through the lobby door into a later game
		if add_instance_to_inventory(inst):
			out["given"].append(_handoff_label(inst))
		else:
			still.append(data)
			out["kept"].append(_handoff_label(inst))
	handoff_items = still
	return out


# Quests + NPCs feed Descent Valour (owner). Quests aren't built yet — these are the hooks the
# quest system calls; each counts toward THIS run's score.
func note_quest_completed() -> void:
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(current_run - 1, 0, 2)]
	e["quests_completed"] = int(e.get("quests_completed", 0)) + 1


## Copy this run's tallies (the dead felled, things searched, flats looted) into its chronicle entry, where Descent Valour reads them.
## Called when the run ends (set_run_outcome), before advance_run wipes the counters; harmless to call again (the same numbers).
func stamp_run_tallies(run_index: int) -> void:
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(run_index, 0, 2)]
	e["kills"] = run_kills
	e["nodes"] = run_scavenged
	e["flats"] = run_apartments_looted.size()


func note_npc_aided() -> void:
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(current_run - 1, 0, 2)]
	e["npcs_aided"] = int(e.get("npcs_aided", 0)) + 1


# Trade a permanent perk out from the Legacy screen (frees a slot; refunds part of its cost).
func trade_out_permanent(perk_id: String) -> int:
	if not (perk_id in permanent_perks):
		return 0
	var refund := Progression.trade_refund(perk_id)
	permanent_perks.erase(perk_id)
	valour += refund
	save_profile()
	return refund


func _reset_run_journal_stats() -> void:
	run_kills = 0
	run_scavenged = 0
	run_apartments_looted = []


func _blank_chronicle_entry(character: String = "") -> Dictionary:
	return {
		"character": character,
		"outcome": "",             # "" pending / "fell" / "escaped"
		"deepest_floor": 30,       # descending, so LOWER = deeper; 30 = the start
		"recovered": false,        # has a later character reached this body + read their memory?
		"traces": [],              # world marks this character left (immersion)
		"thoughts": [],            # collected lore + later characters' comments about them
		"quests_completed": 0,     # Descent Valour counts these (docs/PROGRESSION.md)
		"npcs_aided": 0,
		"kills": 0,                # the dead felled this run (stamped when the run ends — set_run_outcome)
		"nodes": 0,                # things searched this run
		"flats": 0,                # distinct apartments looted this run
		"left_behind": "",         # the item they left by the door when they escaped (display name)
		"braved": false,           # escaped leaving nothing by the door → the brave bonus
		"door_valour": 0,          # what their kit scrapped for at the door (Progression.door_valour)
		"door_scrapped": [],       # the weapons that melted
	}


func _ensure_chronicle() -> void:
	while run_chronicle.size() < 3:
		run_chronicle.append(_blank_chronicle_entry())


func chronicle_entry(run_index: int) -> Dictionary:
	_ensure_chronicle()
	return run_chronicle[clampi(run_index - 1, 0, 2)]


func note_run_character() -> void:
	# Stamp the current run's chronicle slot with who's playing it (called on run start). Keeps a
	# character already recorded (a reload mid-run must not wipe accrued depth/traces/thoughts).
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(current_run - 1, 0, 2)]
	if String(e.get("character", "")) == "":
		e["character"] = current_character()
		e["deepest_floor"] = current_floor
		e["started_playtime"] = playtime_seconds    # the escape card's "time in the building"


# The world OUTSIDE the building for this escape (owner: post-game art by the artists). Drop-in:
# assets/escape/escape_<morning|afternoon|night>.png — the art for the hour this character walked
# out into. null when not painted yet (the escape card then goes straight to black).
const ESCAPE_ART_DIR := "res://assets/escape/"


func escape_art() -> Texture2D:
	var path: String = ESCAPE_ART_DIR + "escape_%s.png" % run_name(current_run).to_lower()
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


# The ESCAPE card's run summary (owner: "white fade contains stats and details of the run").
# [label, value] rows, only the facts that happened; `left_behind` = the handoff item's name.
func run_summary(left_behind: String = "") -> Array:
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(current_run - 1, 0, 2)]
	var out: Array = [["Descended", "all 30 floors"]]
	var secs: float = maxf(0.0, playtime_seconds - float(e.get("started_playtime", playtime_seconds)))
	if secs >= 1.0:
		@warning_ignore("integer_division")
		out.append(["Time in the building", "%d:%02d" % [int(secs) / 60, int(secs) % 60]])
	out.append(["Felled", str(run_kills)])
	out.append(["Searched", str(run_scavenged)])
	if not run_apartments_looted.is_empty():
		out.append(["Flats looted", str(run_apartments_looted.size())])
	var q: int = int(e.get("quests_completed", 0))
	var n: int = int(e.get("npcs_aided", 0))
	if q > 0:
		out.append(["Quests completed", str(q)])
	if n > 0:
		out.append(["Residents aided", str(n)])
	var door: int = _door_valour_of(e)
	if bool(e.get("braved", false)):
		out.append(["Braved the unknown", "left nothing behind"])
	var melted: Array = Array(e.get("door_scrapped", []))
	if not melted.is_empty():
		out.append(["Scrapped at the door", ", ".join(PackedStringArray(melted.slice(0, 2))) + (" +%d more" % (melted.size() - 2) if melted.size() > 2 else "")])
	if left_behind != "":
		out.append(["Left by the door", left_behind + " (for your next game)"])
	out.append(["Descent Valour", "+%d" % Progression.valour_for_run(0, true, q, n, door, run_kills, run_scavenged, run_apartments_looted.size())])
	return out


# A chronicle entry's door Valour (an older save recorded only "braved": score it as the bonus).
func _door_valour_of(e: Dictionary) -> int:
	if e.has("door_valour"):
		return int(e["door_valour"])
	return Progression.DOOR_BRAVE_BONUS if bool(e.get("braved", false)) else 0


func note_floor_reached(floor_num: int) -> void:
	# Descending: a lower number is deeper. Track it for this run + the all-time record.
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(current_run - 1, 0, 2)]
	if int(e.get("deepest_floor", 30)) > floor_num:
		e["deepest_floor"] = floor_num
	if floor_num < best_depth:
		best_depth = floor_num
		save_profile()             # a new all-time record — persist it (permanent-upgrade hook)


func add_run_trace(text: String) -> void:
	# Record a mark the current character left on the building (a forced door, a doused fire…),
	# so a later character can feel someone came before. De-duped; capped so it can't grow forever.
	if text == "":
		return
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(current_run - 1, 0, 2)]
	var traces: Array = e["traces"]
	if text in traces:
		return
	traces.append(text)
	if traces.size() > 12:
		traces.pop_front()


# Canonical character display names — the ONE source (the profile panel + the chronicle both
# read these, so a rename lands everywhere). Authored placeholders; owner rewrites freely.
const CHARACTER_NAMES := {
	"blond_man": "Joe",
	"dark_woman": "Amina",
	"bald_man": "Alex",
	"blond_woman": "Vivianne",
}


func character_display_name(cid: String) -> String:
	return String(CHARACTER_NAMES.get(cid, cid.capitalize().replace("_", " ")))


func make_finder_thought(dead_run: int) -> String:
	# The current character's comment on finding a predecessor's body — a small piece of the
	# connecting memory. Compares how deep they got to how deep I am, so the line means something.
	var e: Dictionary = chronicle_entry(dead_run)
	var them: String = character_display_name(String(e.get("character", "")))
	var their_depth: int = int(e.get("deepest_floor", 30))
	var my_depth: int = int(chronicle_entry(current_run).get("deepest_floor", 30))
	if their_depth < my_depth:
		return "%s got further than me — floor %d. I'll carry what they couldn't." % [them, their_depth]
	return "%s fell on floor %d. I won't stop where they did." % [them, their_depth]


func recover_run_memory(run_index: int, finder_thought: String = "") -> void:
	# A later character reached run_index's body: unlock that character's memory (so the chronicle
	# shows their full lore) and append the finder's comment about them.
	_ensure_chronicle()
	var e: Dictionary = run_chronicle[clampi(run_index - 1, 0, 2)]
	e["recovered"] = true
	if finder_thought != "" and not (finder_thought in e["thoughts"]):
		e["thoughts"].append(finder_thought)


func set_run_outcome(run_index: int, outcome: String) -> void:
	var i: int = clampi(run_index - 1, 0, 2)
	run_outcomes[i] = outcome
	# Mirror into the chronicle in its own words (fell / escaped), keeping depth/traces intact.
	_ensure_chronicle()
	stamp_run_tallies(i)
	if outcome == "dead":
		run_chronicle[i]["outcome"] = "fell"
	elif outcome == "survived":
		run_chronicle[i]["outcome"] = "escaped"
	save_profile()


func current_survivor_state() -> Array:
	# The array as the card should show it: the run in progress reads "alive"
	# even before it has an outcome of its own.
	var out: Array = run_outcomes.duplicate()
	var i: int = clampi(current_run - 1, 0, 2)
	if String(out[i]) == "":
		out[i] = "alive"
	return out
# First-run opener (locked-out cold open) — plays once at the start of run 1;
# reset by new_game() and the F7 dev tutorial reset so it can replay.
var opener_seen: bool = false
# Tutorial: the first Floor-29 apartment guarantees a melee weapon, once.
var tutorial_f29_weapon_granted: bool = false
var tutorial_zombie_spawned: bool = false
var last_exited_apartment: int = 0
var current_run: int = 1
var paradise_apartments: Array = []
var anchor_items: Dictionary = {}
# Pinned pickup amount for an anchor (money/ammo), keyed "apt:anchor". Used by
# the scripted tutorial rooms to hand out exact counts (e.g. "10 cash"); absent
# = roll a random bundle as normal.
var anchor_amounts: Dictionary = {}
var searched_anchors: Dictionary = {}
var opened_anchors: Dictionary = {}     # 'apt:anchor' → true once the player PRESSED interact on a node (its furniture opens / its things move then, not when the
									   # search ends; a search walked away from leaves the drawer open). Persists like searched_anchors; a save keeps it.
# True while the loot panel is open — the panel then owns input (take with E /
# click), so the room's anchor handling and the player's move/attack stand down.
var loot_open: bool = false
var player_health: int = 0
var is_dying: bool = false
var dying_timer: float = 0.0
var interaction_handled: bool = false
## THE TALK CLAIM (docs/NPC_AI.md): a survivor offering [Talk] holds the interact press for as long as the offer stands,
## so the door / lift / lobby door a few pixels behind them (a defender posts 56 px from a door; a waiter stands 45 px
## from the lift) does not take the SAME press and change the scene mid-sentence. Every E-poller that changes scene asks
## `TutorialManager.interact_guarded()`, which includes this. Time-based, so it does not depend on which node runs first.
var _talk_claim_msec: int = -100000
const TALK_CLAIM_MS := 160


func claim_interact_for_talk() -> void:
	_talk_claim_msec = Time.get_ticks_msec()


func interact_claimed_by_talk() -> bool:
	return Time.get_ticks_msec() - _talk_claim_msec < TALK_CLAIM_MS


var is_scavenge_mode: bool = false
var inventory: Array = []
var stamina: float = 100.0
var max_stamina: float = 100.0
var last_rest_floor: int = 30
var rest_available: bool = true
var rest_count: int = 0
# A crowbar crossing that had no banked rest to burn sets this: the NEXT
# merchant-floor rest is forfeited instead (so a crossing always costs exactly
# one rest opportunity, wherever it happens). Per-run; saved/loaded.
var rest_forfeit_pending: bool = false
# ADRENALINE (the Adrenaline Junkie upgrade, docs/STAMINA.md): seconds of free running left, and seconds until the next surge may start. Per-run and never saved - a load, a new
# game and a new character all start both at zero.
var surge_left: float = 0.0
var surge_cooldown: float = 0.0
# LAST GASP (the run boon): the first collapse after each rest does not happen. Armed at the start of a run and by every rest; spent by the collapse it cancels. Per-run; saved / loaded.
var last_gasp_armed: bool = true
var active_upgrades: Array = []
var available_upgrades: Array = []
var saved_player_x: float = 0.0
var saved_player_y: float = 0.0
# Was the player standing OUT on a balcony plane at save time? The plane is
# stateful on the player (held Y line + depth scale), and the saved Y alone
# can't re-establish it — restored in room.gd on load. Consumed on restore.
var saved_on_balcony_plane: bool = false
var killed_zombies: Dictionary = {}
var world_drops: Dictionary = {}  # "floor:x:y" -> {item_id, x, y, floor, target_apartment}
# PLAYER CORPSES — cross-run (STORE_DESIGN step 7). When a character dies, its wallet notes +
# inventory are recorded here at the death spot; the NEXT character can reach the body and loot
# it, so death is never a total economic wipe (recovery is a risk, not a refund). Keyed by the
# run that died (str) → {floor, scene, apartment_id, x, y, notes:int, items:Array(serialized)}.
# Survives advance_run (kept, not wiped) and save/load; cleared only by new_game.
var player_corpses: Dictionary = {}
# A fallen character's body once everything has been taken off it (round 72): it lies where it fell for the rest of the session, with nothing left to search. Same key and the same where-it-lies fields as its record had.
var player_remains: Dictionary = {}

# Dev tools
var god_mode: bool = false
# DEV (F2): CYCLE floor hazards one at a time (so they never overlap) —
#   0 off → 1 barricades → 2 hordes → 3 fire → back to 0 (seed defaults).
# Barricades (crowbar stairwell block), hordes (a stairwell packed with LIVE
# enemies) and fire (spreading blaze) are ALL built now. Session-only, like
# god_mode — not saved, reset by new_game.
# Hazards are now BARRICADES and FIRE only. Stairwell enemies are NOT a hazard — they're
# part of the normal enemy seeding (see stair_enemy_count), so they're not in this cycle.
const DEV_HAZARD_NONE := 0
const DEV_HAZARD_BARRICADE := 1
const DEV_HAZARD_FIRE := 2        # fire lv1: origin floor LIGHT only
const DEV_HAZARD_FIRE2 := 3       # fire lv2: origin BLAZE + both neighbours LIGHT
const DEV_HAZARD_FIRE3 := 4       # fire lv3: origin CHARRED + neighbours BLAZE + two-out LIGHT
const DEV_HAZARD_COUNT := 5
const DEV_HAZARD_NAMES := ["off", "barricades", "fire lv1", "fire lv2", "fire lv3"]
var dev_hazard_mode: int = DEV_HAZARD_NONE
# Debug aid (not a hazard): force a stairwell enemy on every stairwell, for testing the
# stair-enemy behaviour. Session-only, reset by new_game.
var dev_force_stair_enemies: bool = false
# When DEV fire is toggled on (F2), the floor it was pressed on becomes the single
# fire ORIGIN; dev fire_intensity spreads out from here by the age-distance model, so
# the dev cycle mirrors the real run-1/2/3 escalation. -1 = no dev origin.
var dev_fire_origin: int = -1
# A DEV message the next scene load should surface AFTER the god-mode reminder,
# so an F2 hazard toggle that rebuilds the floor isn't clobbered by it.
var pending_dev_feedback: String = ""

# --- Door system ---
enum DoorState {
	OPEN,
	SHUT_FORCEABLE,
	SHUT_LOCKED,
	BARRICADED_FORCEABLE,
	BARRICADED_LOCKED,
	BREACHED
}

var door_states: Dictionary = {}
var door_keys_consumed: Dictionary = {}
# flat -> the DoorState its door stood in before the player first opened, forced, unlocked or cleared it (cross-run, saved). What a flat holds follows this, not the door's state
# now: the door is always OPEN by the time the flat is built, which is why the barricade and the locked-door loot bonuses never paid out until 2026-12-22.
var door_was: Dictionary = {}
# flat -> [node, item] the guaranteed piece of a barricaded flat (`room._stock_barricaded_flat`), or [] when its own deal held gear: decided on the first visit and kept, so neither a rest
# (which re-rolls the seed) nor the next character can be given a second one (cross-run, saved)
var flat_stock: Dictionary = {}
var floor_states_seeded: Dictionary = {}
# Live (unkilled) zombie positions captured at save time, keyed by spawn_key.
var zombie_positions: Dictionary = {}

# Wallet: unlock is CROSS-RUN (persists over character death — see merchant doc);
# balance is PER-RUN (dies with the character / recoverable from the corpse later).
# NOTE: balance reset on run-advance is wired when the time-skip pass is built.
var wallet_unlocked: bool = false
var wallet_balance: int = 0
# CASH FOUND IN THE WORLD is 20% bigger (owner 2026-11-04: "increase cash drops by 20%"): a bundle rolled at a pickup - a node's, a
# body's, a zombie's - and a Big Zombie's / boss's money all pass through `cash_found`. Gifts, quest pay and the shop's prices are not
# "found" cash and are not scaled.
const CASH_FOUND_SCALE := 1.2


func cash_found(rolled: int) -> int:
	return maxi(int(round(float(rolled) * CASH_FOUND_SCALE)), 1)


# SCRAP (docs/SCRAP_UPGRADES.md) — the second currency, spent only at a maintenance-room
# workbench to upgrade the weapon you carry. A COUNTER like the wallet, never an inventory
# item: a Scrap Bag pickup (037) just adds to it. The counter appears once the first bag is
# found (scrap_unlocked — cross-run, like the wallet unlock); the BALANCE belongs to the
# character (per-run, reset by the time skip, recoverable from their corpse — totals merge).
var scrap_unlocked: bool = false
var scrap: int = 0
const SCRAP_BAG_NATURAL := Vector2i(7, 15)     # a bag found in ordinary scavenging (owner 2026-11-04: scrap outside burnt flats +10% - was 6..14, mean 10, now mean 11; the chance and the charred bag are unchanged)
const SCRAP_BAG_CHARRED := Vector2i(14, 30)    # a burnt-out apartment's salvage (the main faucet)
var barricade_progress: Dictionary = {}

# --- Heavy stairwell hordes (crowbar crossing) ----------------------------
# A fraction of DOWN-stairwells are packed wall-to-wall with the dead: not a
# fight you win, a blockage you pry through with a Crowbar (035). Seeded per
# (floor, run) so it's stable on re-entry and shifts between the three runs.
# Floor 30 (tutorial) and floor 1 (the last step into the lobby) are never
# blocked. Crossing one is a channeled pry that consumes the crowbar, forfeits
# your next rest, and shifts the building (enemies move) — see docs.
const STAIR_BLOCK_CHANCE := 0.18
# `str(floor)+":"+str(run)` -> true once its barricade has been pried open (per-run).
var stair_blocks_cleared: Dictionary = {}
# "floor:run" -> 0..1, how much of that staircase's barricade has been pulled away (stairwell.gd banks it as the work goes; the heap shows it from both floors). Per run, saved.
var stair_pry: Dictionary = {}
# "<flat>:<slot>:<mess>:<x>" -> how the loose pieces of a turned-over room's pile lie once something has barged into it: [[x, y, rotation], ...] (scripts/upheaval.gd). It lies so for the rest of the game.
var fallen_messes: Dictionary = {}
# What the survivors the player helped have told them (scripts/survivor_word.gd): {"spots": {flat: {kind, items, nodes, found, run, from}}, "notes": {str(floor): [what]}} (cross-run, saved)
var told: Dictionary = {}

# --- Cross-floor noise pull ------------------------------------------------
# Significant noise (gunfire / forcing — NOT running) made close to a stairwell
# carries through it: the dead SEEDED NEAR that stairwell on the adjacent floor
# rouse and gather there, so they're milling by the steps when you arrive. It
# deliberately can't vacuum a whole floor up the stairs — only the stairwell-side
# few are eligible, and only if the noise was made near the stairwell.
const STAIR_NOISE_PULL_MIN := 420.0        # >= door_work; run (240) stays under it
const LEFT_STAIR_ZONE_X := 360.0           # noise left of this is "at the left stairwell"
const RIGHT_STAIR_ZONE_X := 1010.0         # noise right of this is "at the right stairwell"
# A seeded zombie within this of a corridor end counts as seeded near that stair.
const STAIR_PULL_NEAR := 150.0
# "floor:run" -> true: the adjacent floor's stairwell-side dead are roused on arrival.
var pending_stair_pulls: Dictionary = {}

# --- Merchant / shop (docs/STORE_DESIGN.md) ---
const MERCHANT_FLOORS = [25, 20, 15, 10, 5]


# A MAINTENANCE room (docs/MAINTENANCE_ELEVATOR.md) sits by the elevator every third
# floor — its door is placed between the elevator and the right stairwell. Floors 3..27.
func is_maintenance_floor(floor_num: int) -> bool:
	return floor_num % 3 == 0 and floor_num >= 3 and floor_num <= 27


# Wall fire-extinguishers aren't on EVERY floor (like a real building — sometimes the
# nearest one is a floor or two away). Seeded per floor (stable across runs) so it's a
# fixed fact of the building, not a per-visit surprise. Maintenance floors NEVER have one
# (the door takes that wall) — it's on the player to go up/down for a canister.
const EXTINGUISHER_FLOOR_CHANCE := 0.6
func floor_has_extinguisher(floor_num: int) -> bool:
	if is_maintenance_floor(floor_num):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "extinguisher" + str(floor_num))
	return rng.randf() < EXTINGUISHER_FLOOR_CHANCE


func nearest_merchant_floor(floor_num: int) -> int:
	var best: int = int(MERCHANT_FLOORS[0])
	var bestd: int = 999
	for mf in MERCHANT_FLOORS:
		var dd: int = absi(int(mf) - floor_num)
		if dd < bestd:
			bestd = dd
			best = int(mf)
	return best


func fire_merchant_should_stock(merchant_floor: int) -> bool:
	# Crisis profiteering: if a fire is seeded anywhere in the arc, the merchant floor
	# NEAREST that fire always carries an extinguisher (marked up).
	for f in range(2, 30):
		if _fire_origin_seeded(f) and nearest_merchant_floor(f) == merchant_floor:
			return true
	return false
const LEGENDARY_HOLD_VISITS = 3

# Price bands per design: common 10-45, quality 80-150, legendary 300-500.
# VARIETY (owner 2026-11-04: "add better variety to shop items. Except for the bullets I never needed to buy anything"): the shelf
# used to be seven everyday finds and bullets. It now also stocks the things a descent runs short of and a flat rarely hands out -
# a Molotov, a Crowbar (skips a hand-prised barricade), a Torch, a Screwdriver (forces a lock), the two ingredients of a Molotov
# (Empty Bottle + Torn Clothes) and Clothes for a balcony line. NO BULLETS (same note): ammunition is only ever found.
const SHOP_COMMON = {
	"024": 10,   # Empty Bottle (throws like a can; with Torn Clothes it is a Molotov)
	"005": 15,   # Tinned Food
	"009": 15,   # Torn Clothes
	"008": 15,   # Clothes (three make a balcony line)
	"021": 20,   # Battery
	"006": 25,   # Bandages
	"034": 25,   # Screwdriver (forces a lock)
	"010": 30,   # Painkillers
	"011": 30,   # Ice Pack
	"039": 30,   # Molotov Cocktail
	"001": 40,   # Knife
	"015": 40,   # Torch
	"035": 45,   # Crowbar (pries one blocked stairwell)
}
const SHOP_QUALITY = {
	"018": 80,   # Rope
	"014": 90,   # Baseball Bat
	"002": 100,  # Hammer
	"013": 100,  # Cricket Bat
	"007": 110,  # First Aid Kit
	"019": 130,  # Toolbox
}
const SHOP_LEGENDARY = {
	"017": 350,  # Aluminium Baseball Bat
	"003": 400,  # Sword
}

var merchant_stock: Dictionary = {}  # "run:floor" -> Array of {item_id, price, band, sold} - never bullets (owner 2026-11-04); a save made before that has them dropped on load
# Legendary hold: an unpurchased Legendary stays in stock for the next
# LEGENDARY_HOLD_VISITS shop visits so a savings goal is always reachable.
var legendary_hold: Dictionary = {}  # {"item_id": String, "visits_left": int} when active
var legendary_just_purchased: bool = false

# --- Sound & listen system (docs/SOUND_STEALTH.md) ---
# Under-the-hood noise: every player action has a loudness radius; zombies
# inside the radius are alerted. Sight detection (each zombie's own
# DETECTION_RANGE) is unchanged — noise EXTENDS how far away you can be
# noticed, it never shrinks it.
const NOISE_RADIUS = {
	"crouch": 45.0,     # level ~2/10
	"scavenge": 70.0,   # level ~3/10
	"walk": 120.0,      # level ~5/10
	"run": 240.0,       # level ~7/10
	"door_work": 420.0, # level 10/10 — forcing doors/locks, barricade removal
	"gunshot": 2000.0,  # whole floor
}

# A noise this loud or louder yanks a can-distracted zombie back onto the player
# (running 240, door work 420, gunshot 2000). Quiet gaits — crouch/scavenge/walk
# (<= 120) — stay under it, so a thrown can reliably holds their attention.
const NOISE_BREAKS_DISTRACTION = 200.0


func _ready() -> void:
	load_profile()


func _process(delta: float) -> void:
	if HUD != null and HUD.visible:
		playtime_seconds += delta


func format_playtime(seconds: float) -> String:
	var t := int(seconds)
	@warning_ignore("integer_division")   # HH:MM:SS — integer truncation is intended
	return "%02d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60]


func load_profile() -> void:
	var cfg := ConfigFile.new()
	tutorial_completed = false
	runs_made = 0
	runs_successful = 0
	playtime_seconds = 0.0
	run_outcomes = ["", "", ""]
	valour = 0
	permanent_perks = []
	valour_offer = []
	last_valour = {}
	_valour_scored_seed = 0
	carry_items = []
	codex_seen = {}
	hints_taught = {}
	if cfg.load(profile_path()) == OK:
		tutorial_completed = bool(cfg.get_value("progress", "tutorial_completed", false))
		runs_made = int(cfg.get_value("stats", "runs_made", 0))
		runs_successful = int(cfg.get_value("stats", "runs_successful", 0))
		playtime_seconds = float(cfg.get_value("stats", "playtime_seconds", 0.0))
		run_outcomes = cfg.get_value("stats", "run_outcomes", ["", "", ""])
		best_depth = int(cfg.get_value("stats", "best_depth", 30))
		# The profile's permanent tier. (An early v1 banked "Legacy" points — carried over as Valour.)
		valour = int(cfg.get_value("valour", "points", cfg.get_value("legacy", "points", 0)))
		# Sanitise: known ids only, no duplicates, never over the cap (a hand-edited or old file).
		permanent_perks = []
		for id in Array(cfg.get_value("valour", "perks", [])):
			if not (id in permanent_perks) and not Progression.perk_info(String(id)).is_empty() \
					and permanent_perks.size() < Progression.PERMANENT_CAP:
				permanent_perks.append(String(id))
		valour_offer = Array(cfg.get_value("valour", "offer", []))
		last_valour = Dictionary(cfg.get_value("valour", "last", {}))
		_valour_scored_seed = int(cfg.get_value("valour", "scored_seed", 0))
		carry_items = Array(cfg.get_value("valour", "carry_items", []))
		for id in Array(cfg.get_value("codex", "seen", [])):
			codex_seen[String(id)] = true   # not filtered here: ItemData may not be ready this early
		for id in Array(cfg.get_value("hints", "taught", [])):
			hints_taught[String(id)] = true
		var old_carry: Dictionary = Dictionary(cfg.get_value("valour", "carry_item", {}))   # v1 key
		if not old_carry.is_empty():
			carry_items.append(old_carry)


func save_profile() -> void:
	var cfg := ConfigFile.new()
	cfg.load(profile_path())   # keep any other keys already stored
	cfg.set_value("progress", "tutorial_completed", tutorial_completed)
	cfg.set_value("stats", "runs_made", runs_made)
	cfg.set_value("stats", "runs_successful", runs_successful)
	cfg.set_value("stats", "playtime_seconds", playtime_seconds)
	cfg.set_value("stats", "run_outcomes", run_outcomes)
	cfg.set_value("stats", "best_depth", best_depth)
	if cfg.has_section("legacy"):
		cfg.erase_section("legacy")           # superseded by [valour]
	cfg.set_value("valour", "points", valour)
	cfg.set_value("valour", "perks", permanent_perks)
	cfg.set_value("valour", "offer", valour_offer)
	cfg.set_value("valour", "last", last_valour)
	cfg.set_value("valour", "scored_seed", _valour_scored_seed)
	if cfg.has_section_key("valour", "carry_item"):
		cfg.erase_section_key("valour", "carry_item")   # v1 single slot → carry_items
	cfg.set_value("valour", "carry_items", carry_items)
	cfg.set_value("codex", "seen", codex_seen.keys())
	cfg.set_value("hints", "taught", hints_taught.keys())
	# Mirror the headline save facts so the select screen can read one small
	# file per slot instead of loading three save games.
	cfg.set_value("resume", "has_save", FileAccess.file_exists(slot_save_path()))
	cfg.set_value("resume", "floor", current_floor)
	cfg.set_value("resume", "run", current_run)
	cfg.set_value("resume", "wallet", wallet_balance)
	cfg.set_value("resume", "scrap", scrap)
	cfg.set_value("resume", "seed", str(master_seed))         # which of a floor's corridors the slot's picture shows
	cfg.set_value("resume", "survivors", current_survivor_state())
	cfg.set_value("resume", "cast", [run_character(1), run_character(2), run_character(3)])      # whose faces the save slot shows
	cfg.save(profile_path())


func record_run_started() -> void:
	runs_made += 1
	save_profile()


func record_run_survived() -> void:
	runs_successful += 1
	save_profile()


const RUN_NAMES := ["Morning", "Afternoon", "Night"]


func run_name(run_index: int) -> String:
	# Three character runs per playthrough — morning, afternoon, night, matching
	# docs/THREE_RUN_ARC.md.
	var i: int = clampi(run_index - 1, 0, RUN_NAMES.size() - 1)
	return RUN_NAMES[i]


func slot_summary(slot: int) -> Dictionary:
	# Everything the profile-select screen needs about ONE slot, without
	# touching the save file or the currently loaded state.
	var out := {
		"slot": slot, "exists": false, "tutorial_completed": false,
		"runs_made": 0, "runs_successful": 0, "playtime_seconds": 0.0,
		"wallet": 0, "scrap": 0, "seed": 0, "survivors": ["", "", ""], "cast": [],
		"has_save": false, "floor": 0, "run": 1, "valour": 0, "permanent": 0,
	}
	var cfg := ConfigFile.new()
	var have_cfg := cfg.load(profile_path(slot)) == OK
	var have_save := FileAccess.file_exists(slot_save_path(slot))
	if not have_cfg and not have_save:
		return out            # genuinely empty slot: a NEW PLAYER lives here
	out["exists"] = true
	if have_cfg:
		out["tutorial_completed"] = bool(cfg.get_value("progress", "tutorial_completed", false))
		out["runs_made"] = int(cfg.get_value("stats", "runs_made", 0))
		out["runs_successful"] = int(cfg.get_value("stats", "runs_successful", 0))
		out["playtime_seconds"] = float(cfg.get_value("stats", "playtime_seconds", 0.0))
		out["wallet"] = int(cfg.get_value("resume", "wallet", 0))
		out["survivors"] = cfg.get_value("resume", "survivors", ["", "", ""])
		out["cast"] = cfg.get_value("resume", "cast", [])
		out["scrap"] = int(cfg.get_value("resume", "scrap", 0))
		out["seed"] = int(str(cfg.get_value("resume", "seed", "0")))
		out["floor"] = int(cfg.get_value("resume", "floor", 0))
		out["run"] = int(cfg.get_value("resume", "run", 1))
		out["valour"] = int(cfg.get_value("valour", "points", cfg.get_value("legacy", "points", 0)))
		out["permanent"] = Array(cfg.get_value("valour", "perks", [])).size()
	out["has_save"] = have_save
	if have_save and not (have_cfg and cfg.has_section_key("resume", "seed")):
		_summary_from_save(out, slot)             # a slot last written before the small file held all of this (the next save writes it)
	return out


## What the small file did not hold yet, read once out of the save itself.
func _summary_from_save(out: Dictionary, slot: int) -> void:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(slot_save_path(slot))) != OK or not (json.data is Dictionary):
		return
	var d: Dictionary = json.data
	out["scrap"] = int(d.get("scrap", 0))
	out["seed"] = int(d.get("master_seed", 0))
	var drawn_from: int = int(d.get("cast_seed", -1))
	out["cast"] = cast_of(int(out["seed"]) if drawn_from == -1 else drawn_from, bool(d.get("joe_opens", false)))
	var ends := outcomes_of(d.get("run_chronicle", []))
	if not ends.is_empty():
		var now: int = clampi(int(d.get("current_run", 1)) - 1, 0, 2)
		ends[now] = "alive" if ends[now] == "" else ends[now]
		out["survivors"] = ends


## How each of the three ended, by the playthrough's own chronicle ([] = it has none): a fresh playthrough starts a fresh one, so nobody from the last one is in it.
static func outcomes_of(chronicle) -> Array:
	if not (chronicle is Array) or chronicle.is_empty():
		return []
	var out := ["", "", ""]
	for i in range(mini(3, chronicle.size())):
		out[i] = {"fell": "dead", "escaped": "survived"}.get(String(chronicle[i].get("outcome", "")), "")
	return out


func use_slot(slot: int) -> void:
	active_slot = clampi(slot, 1, SLOT_COUNT)
	load_profile()


func delete_slot(slot: int) -> void:
	# Wipe a profile back to factory — the next New Game in it is a new player
	# and gets the tutorial again.
	for path in [profile_path(slot), slot_save_path(slot)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if slot == active_slot:
		load_profile()


func mark_tutorial_completed() -> void:
	# Called once the player leaves Floor 30 — they have been through it.
	if tutorial_completed:
		return
	tutorial_completed = true
	save_profile()


func set_tutorial_completed(done: bool) -> void:
	# Explicit override (the F7 dev toggle) so "treat me as a new player" is a
	# real, persistent choice rather than something that resets next launch.
	tutorial_completed = done
	save_profile()


func profile_status() -> String:
	return "returning player" if tutorial_completed else "new player"


# --- Run cast (which character plays each of the three runs) -------------------
# The four playable characters — health-portrait sets in
# assets/Health_Bar/<id> - N - Stage.png (hud.gd loads them). A playthrough CASTS THREE of
# the four, one per run, in a seeded RANDOM order (so any 3 of 4, no fixed order). Names /
# selectable profiles are a later job; for now it's a random draw per playthrough. Deterministic
# from master_seed, so the cast is stable across save/load and re-entry (master_seed persists).
# BUT `shift_building()` (a rest, a pried barricade) RE-ROLLS master_seed to re-shuffle the dead: that must
# never re-cast the characters (found by the descent bot, round 44: one shift changed the cast in 187 of 200 seeds
# and swapped the RUNNING character's name, portrait and stats mid-run). So a shift first LOCKS the cast to the
# seed it was drawn from (`cast_seed`); -1 = still following master_seed, which is every fresh game and every test.
const CHARACTERS := ["blond_man", "dark_woman", "bald_man", "blond_woman"]
const TUTORIAL_CHARACTER := "blond_man"     # Joe — the tutorial's character, always (round 37)


var cast_seed: int = -1                     # saved; -1 = the cast follows master_seed (see above)
var _cast_cache: Array = []
var _cast_cache_seed: int = -1
var _cast_cache_joe: bool = false


func run_cast() -> Array:
	# A shuffled pick of THREE of the four characters (Fisher-Yates, seeded by master_seed).
	# Cached per master_seed: every stat getter reads the run's character (traits fold), and
	# those run every physics frame — no need to re-shuffle each call. Returns a copy.
	# JOE OPENS (owner round 37: "lock it in that Joe is always the tutorial character"): a playthrough that
	# includes the tutorial (story rule on, tutorial not yet completed) casts Joe as its FIRST character; the other
	# two are still a seeded draw from the other three.
	var key: int = master_seed if cast_seed == -1 else cast_seed
	if _cast_cache_seed == key and _cast_cache_joe == joe_opens and not _cast_cache.is_empty():
		return _cast_cache.duplicate()
	_cast_cache = cast_of(key, joe_opens)
	_cast_cache_seed = key
	_cast_cache_joe = joe_opens
	return _cast_cache.duplicate()


static func cast_of(key: int, joe_first: bool) -> Array:
	var pool: Array = CHARACTERS.duplicate()
	if joe_first:
		pool.erase(TUTORIAL_CHARACTER)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(key) + "cast")
	for i in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t = pool[i]; pool[i] = pool[j]; pool[j] = t
	return ([TUTORIAL_CHARACTER] + pool.slice(0, 2)) if joe_first else pool.slice(0, 3)


func run_character(run: int) -> String:
	var cast: Array = run_cast()
	return String(cast[clampi(run - 1, 0, cast.size() - 1)])


func current_character() -> String:
	return run_character(current_run)


func new_game() -> void:
	# A NEW GAME is not a new PLAYER: only someone who has never finished the
	# tutorial gets taught it again.
	is_first_run = not tutorial_completed
	joe_opens = story_rule and is_first_run            # the tutorial's character opens the playthrough (set before any cast read)
	run_outcomes = ["", "", ""]                        # nobody in this playthrough has died or got out yet
	current_run = 1
	current_floor = 30
	record_run_started()
	master_seed = dev_seed if dev_seed != 0 else randi()
	cast_seed = -1                                     # a fresh playthrough draws a fresh cast (from this seed)
	apartment_layouts.clear()
	anchor_items.clear()
	anchor_amounts.clear()
	searched_anchors.clear()
	opened_anchors.clear()
	inventory.clear()
	has_backpack = not packless_rule
	backpack_found = false
	run_story_stage = -1
	run_story_flags.clear()
	_overloaded_last = false
	current_floor = 30
	current_run = 1
	player_health = 0
	is_dying = false
	dying_timer = 0.0
	is_scavenge_mode = false
	stamina = 100.0
	max_stamina = 100.0
	last_rest_floor = 30
	rest_available = true
	rest_count = 0
	rest_forfeit_pending = false
	reset_surge()
	last_gasp_armed = true
	active_upgrades.clear()
	available_upgrades.clear()
	# A new PLAYTHROUGH starts with no wallet / scrap (both used to survive a second New Game
	# in the same app session — the previous game's cash rode into the new one).
	wallet_unlocked = false
	wallet_balance = 0
	scrap_unlocked = false
	scrap = 0
	session_perks.clear()
	initialize_paradise_apartments()
	spawn_source = ""
	stair_spawn_side = ""
	stair_direction = ""
	exit_spawn_x = 0.0
	saved_player_x = 0.0
	saved_player_y = 0.0
	saved_on_balcony_plane = false
	opener_seen = false
	tutorial_f29_weapon_granted = false
	killed_zombies.clear()
	zombie_positions.clear()
	world_drops.clear()
	player_corpses.clear()
	player_remains.clear()
	run_chronicle.clear()          # a fresh playthrough starts a new chronicle (best_depth persists)
	_ensure_chronicle()
	_reset_run_journal_stats()     # journal tallies + map memory start blank
	visited_floors.clear()
	floors_enemy_seen.clear()
	map_sights.clear()
	map_entered.clear()
	map_heard.clear()
	map_flats.clear()
	roped_balconies.clear()
	balcony_jump_warned = false
	charred_intro_seen.clear()
	balcony_arrival_hurt = false
	balcony_pending_injury = 0
	door_states.clear()
	door_keys_consumed.clear()
	door_was.clear()
	flat_stock.clear()
	floor_states_seeded.clear()
	barricade_progress.clear()
	stair_blocks_cleared.clear()
	fallen_messes.clear()
	told.clear()
	stair_pry.clear()
	pending_stair_pulls.clear()
	barricade_keeper_state.clear()
	elevator_kit_placed.clear()
	bulb_sites.clear()
	gun_cabinets.clear()
	residents.clear()
	revenants.clear()
	survivors.clear()
	havens.clear()
	quests.clear()
	quest_upgrades.clear()
	elevator_powered = false
	elevator_fuses_loaded = 0
	fire_dealt_with.clear()
	floor_flooded.clear()
	fire_origin_flooded.clear()
	mist_said.clear()
	fire_warned.clear()
	fire_origin_x.clear()
	fire_cells.clear()
	fire_scars.clear()
	apartment_fire_out.clear()
	hazard_approach_warned.clear()
	pending_pry_arrival_floor = -1
	dev_force_stair_enemies = false
	if is_instance_valid(follower_node):
		follower_node.queue_free()
	follower_node = null
	follower_streak = 0
	followed_away.clear()
	doors_ajar.clear()
	door_visits.clear()
	flat_pending.clear()
	merchant_stock.clear()
	legendary_hold = {}
	legendary_just_purchased = false
	merchant_sales.clear()
	upgrade_offers.clear()
	god_mode = false
	dev_hazard_mode = DEV_HAZARD_NONE
	dev_fire_origin = -1
	pending_dev_feedback = ""
	note_run_character()           # stamp run 1's chronicle slot with its character
	# A character who ESCAPED at the end of the last game left something — the shopkeeper has it.
	door_stash_pending = []
	handoff_items = carry_items.duplicate(true)
	if not carry_items.is_empty():
		carry_items = []
		save_profile()
	stamina = get_max_stamina()    # (full - not 100: a permanent perk can lower the maximum, and stamina above it overfills the bar)


# Advance to the NEXT character run — THE TIME SKIP (docs/THREE_RUN_ARC.md). The
# character who was here has just concluded (exited the lobby OR died); the next
# one begins at Floor 30 a few hours later. Returns true if the ARC IS OVER (the
# third character just concluded — there is no run 4), so the caller shows the
# ending instead of loading a new run.
#
# Persistence split: a FRESH character (inventory, health, stamina, wallet
# BALANCE all wiped — nothing is carried out of the building), but the WORLD
# persists and DECAYS. Almost every escalation is already keyed on current_run —
# door-state weights, fire climbing (age = current_run-1), the merchant's nastier
# bargains — so bumping the run on the SAME master_seed reads the same building one
# run harder, no re-roll. What we do here is the stateful decay the run number
# alone can't express: mutate the doors the player left, and reshuffle the dead.
func advance_run() -> bool:
	if current_run >= RUN_NAMES.size():
		return true                         # run 3 has concluded → the arc is over

	current_run += 1
	record_run_started()                    # stats: the next character enters the building
	is_first_run = false                    # the TUTORIAL is run-1 only…
	opener_seen = false                     # …but every run opens on its own cold open

	# --- FRESH CHARACTER (per-run state, wiped) — mirrors new_game's character block.
	#     Cross-run rewards (active_upgrades, wallet UNLOCK) are deliberately KEPT. ---
	inventory.clear()
	has_backpack = (not packless_rule) or backpack_found   # pockets only — unless an earlier character already took the pack
	run_story_stage = -1                    # the new character's own quest begins at their opening
	run_story_flags.clear()
	_overloaded_last = false
	player_health = 0                       # player._ready re-derives max + fills to full
	is_dying = false
	dying_timer = 0.0
	is_scavenge_mode = false
	stamina = 100.0
	max_stamina = 100.0                     # upgrade modifier-fold re-applies on top
	current_floor = 30
	note_run_character()                    # stamp this run's chronicle slot with its character
	_reset_run_journal_stats()              # per-run diary tallies reset (map memory persists)
	last_rest_floor = 30
	rest_available = true
	rest_count = 0
	rest_forfeit_pending = false
	reset_surge()                           # a new character starts with no adrenaline running and none cooling down...
	last_gasp_armed = true                  # ...and with their Last Gasp (if they have one) ready
	wallet_balance = 0                      # per-run (recoverable from the corpse later)
	scrap = 0                               # per-run too (the corpse carries it; the unlock stays)
	available_upgrades.clear()
	upgrade_offers.clear()
	spawn_source = ""
	stair_spawn_side = ""
	stair_direction = ""
	exit_spawn_x = 0.0
	saved_player_x = 0.0
	saved_player_y = 0.0
	saved_on_balcony_plane = false
	last_exited_apartment = 0
	# A follower in transit / its streak belonged to the character who just left.
	if is_instance_valid(follower_node):
		follower_node.queue_free()
	follower_node = null
	follower_streak = 0
	followed_away.clear()
	doors_ajar.clear()                           # the doors the last character left open were shut by the hours that passed
	door_visits.clear()

	# --- THE BUILDING DECAYS (cross-run world, mutated in place; same master_seed) ---
	# Door access shifts: some locks loosen, more rooms breach (seeded per run). This
	# keeps the player-caused changes (opened/keyed doors) and decays from there.
	mutate_door_states_for_new_run()
	SurvivorWord.keep_doors()
	# The dead RESHUFFLE — hours passed, more wandered in. Clear kill/position memory so
	# every floor re-populates, and the run-salted spawn seed lands them in NEW spots.
	# Loot depletion PERSISTS: searched_anchors, world_drops and consumed keys are left
	# untouched, so an emptied building stays emptied (runs 2/3 inherit a looted map).
	_settle_revenants()            # a revenant killed this run stays dead (read before the kill memory goes)
	Quests.settle_time_skip()      # …and so does a quest's turned neighbour
	killed_zombies.clear()
	zombie_positions.clear()
	# Per-run world systems reset so they re-derive fresh for the new run.
	elevator_powered = false
	elevator_fuses_loaded = 0
	elevator_kit_placed.clear()
	bulb_sites.clear()                 # (the plants of the last run: this run's are decided afresh, keyed by the new run)
	stair_blocks_cleared.clear()
	stair_pry.clear()
	pending_stair_pulls.clear()
	pending_pry_arrival_floor = -1
	barricade_progress.clear()
	hazard_approach_warned.clear()
	# Fire climbs the building automatically (fire_intensity, age = current_run-1). Its
	# saved SPREAD snapshot is per-run, so drop it and let the new run re-derive. A source
	# fully dealt with (fire_dealt_with) STAYS dealt with across runs — never cleared here.
	fire_cells.clear()
	fire_origin_x.clear()
	apartment_fire_out.clear()
	# The merchant re-seeds per (floor, run); drop this run's transient shop state.
	merchant_stock.clear()
	legendary_hold = {}
	legendary_just_purchased = false
	merchant_sales.clear()
	# Per-run balcony / injury flags.
	roped_balconies.clear()
	balcony_jump_warned = false
	balcony_arrival_hurt = false
	balcony_pending_injury = 0
	# A fresh character starts at FULL stamina - of THEIR maximum. It was reset to a flat 100 above, before the upgrades fold in, so a character
	# carrying a max-stamina drawback (Pack Mule -25 %, Glass Cannon -30 %, Loadbearer -20 %) began at 100 of 75 until the first drain
	# (the descent bot's STAMINA_RANGE: "stamina 100.00 of 75.00" on floor 30 of run 2).
	stamina = get_max_stamina()
	return false


# --- Time of day (derived from the run) --------------------------------------
# Run 1 = Morning, 2 = Afternoon, 3 = Night — the fiction the time skip sells.
const TIME_SUBTITLES := [
	"The building stirs at first light.",
	"The heat and the noise have drawn them out.",
	"The dark belongs to them now.",
]


func time_of_day() -> String:
	return run_name(current_run)


# --- Ambient darkness + REAL 2D lighting -------------------------------------
# The world is lit for real now: wall-sconce PointLight2D lamps (scripts/floor_lighting.gd),
# the fire, and a faint player aura cast actual light POOLS. The old flat colour "filter"
# is gone — the CanvasModulate here is the AMBIENT DARKNESS those lights punch through,
# NOT a tint laid over already-lit art. Morning is bright enough to walk by; afternoon
# is golden and lower; NIGHT is genuinely dark (the lamps + fire ARE your light). And the
# DESCENT dims it further — the lower/sicker floors have more dead lamps and less ambient
# — for tension and sectional identity. Real light sources do the colouring; this only
# sets how dark the UNLIT world is and its faint cast.
# NIGHT is deliberately near-black: only the ceiling cones, fire, windows and the player's
# own aura light the scene, so enemies lurk unseen in the gaps until you're on them. The
# merchant's "Night Eyes" upgrade lifts this a little (see get_night_vision / ambient).
# MORNING is DAYTIME — near-fully lit, minimal shadow/gloom, the dynamic lighting barely
# intrudes. The lighting DESIGN only starts doing real work in the AFTERNOON (cool dusk,
# warm pools begin to matter) and dominates at NIGHT (near-black, only the lights reveal
# the scene). This staged ramp is the intended arc. (Owner 2026-11-29: "we need more increased gloom and dynamic lighting across the building. More flickering, more gloom" — this
# REVERSES the old "don't gloom out the morning": the morning and afternoon are darker (night was already near-black and stays at 0.07), so the lamps' pools matter from the first run. Was [0.95, 0.42, 0.07] / depth dim 0.28.)
const AMBIENT_BASE_BY_RUN := [0.80, 0.46, 0.07]   # morning / afternoon / night: unlit brightness
# The ambient FILL: morning is a NEUTRAL bright daylight (true colours, no gloom); afternoon
# and night go cool so the warm lamp pools read as COZY islands against a colder dark
# ("cozy horror" — safe amber pools, cold gloom between). Night is a deep cool blue.
const AMBIENT_CAST := [
	Color(0.93, 0.95, 0.98),   # morning: overcast, a touch cold (was neutral daylight: 1.00, 0.99, 0.96)
	Color(0.74, 0.79, 0.96),   # afternoon: cool dusk (lamps warm against it)
	Color(0.50, 0.60, 1.00),   # night: deep cool blue
]
const AMBIENT_DEPTH_DIM := [0.30, 0.34, 0.45]   # how much darker the very bottom is than the top, by run (0.45 in all three until round 87: the gloom belongs to the night)
# INSIDE A FLAT (round 87, owner: "apartments are pretty gloomy, we need more artificial light too, and more natural light from the windows... Our darkness should be atmospheric by design, not because we didn't
# appreciate our dynamic lighting"): homes have windows, so they are lighter than the corridor outside them and lose less of it on the way down. The night stays a night.
const FLAT_AMBIENT_BY_RUN := [0.88, 0.54, 0.09]
const FLAT_AMBIENT_CAST := [Color(1.00, 0.97, 0.92), Color(0.86, 0.82, 0.92), Color(0.50, 0.60, 1.00)]      # a day coming in; a warm dusk; moonlight
const FLAT_DEPTH_DIM := [0.20, 0.25, 0.28]


func infection_depth(floor_num: int) -> float:
	# 0.0 at the top (floor 30), 1.0 at the very bottom (floor 1 and the lobby, floor 0).
	return clampf((30.0 - float(floor_num)) / 29.0, 0.0, 1.0)


func time_modulate_color() -> Color:
	# The faint hue of the ambient light this run (before it's dimmed by run/depth) — the
	# time-of-day cast the title card and any tint-only reader can use.
	var i: int = clampi(current_run - 1, 0, AMBIENT_CAST.size() - 1)
	return AMBIENT_CAST[i]


func ambient_color(floor_num: int = -1, flat: bool = false) -> Color:
	# The CanvasModulate the real lights show through: the per-run cast, dimmed by the run
	# (night darkest) and by DEPTH (the failing lower building is darker). The "Night Eyes"
	# upgrade lifts the dark a little, most at night. Alpha stays 1.
	var f: int = floor_num if floor_num >= 0 else current_floor
	var i: int = clampi(current_run - 1, 0, AMBIENT_CAST.size() - 1)
	var base: float = (FLAT_AMBIENT_BY_RUN if flat else AMBIENT_BASE_BY_RUN)[i] * (1.0 - infection_depth(f) * (FLAT_DEPTH_DIM if flat else AMBIENT_DEPTH_DIM)[i])
	base += get_night_vision() * 0.05 * float(current_run - 1)   # +0 run1, +0.05 run2, +0.10 run3 per point
	var c: Color = (FLAT_AMBIENT_CAST if flat else AMBIENT_CAST)[i]
	return Color(minf(c.r * base, 1.0), minf(c.g * base, 1.0), minf(c.b * base, 1.0), 1.0)


# --- Player aura + Night-vision upgrade --------------------------------------
# The player carries a faint personal light (player._setup_player_light) so they're never a
# pure black silhouette — a small bubble that also REVEALS an enemy lurking in the dark when
# you get close (the jump scare). It's a touch brighter/wider as the runs darken, and the
# "Night Eyes" merchant upgrade widens it a lot — most on run 3 (night), where seeing in the
# dark matters — and lifts the ambient (above).
func get_night_vision() -> float:
	return _upgrade_stat_add("night_vision")


func player_aura_energy() -> float:
	# Faint by DAY (the scene is already lit — a strong aura would wash the player out);
	# it's the personal light that matters at NIGHT.
	var i: int = clampi(current_run - 1, 0, 2)
	# NIGHT (round 49t — owner: "turning off the flashlight in those dark zones would be real dark in a night run"): the aura was 0.62 over a 269 px radius, which lit the
	# whole screen round the player and left the dark nothing to hide; it is a small dim pool now (0.36 over 160 px: you see your own footing and what is about to touch
	# you) and the TORCH is how you see further (player.gd "THE TORCH"). Morning and afternoon are unchanged.
	var base: float = [0.10, 0.40, 0.36][i]   # morning: barely any aura (it's daytime)
	return base + get_night_vision() * (0.9 if current_run >= 3 else 0.4)


func player_aura_scale() -> float:
	var i: int = clampi(current_run - 1, 0, 2)
	var base: float = [1.3, 1.7, 1.25][i]
	return base + get_night_vision() * (1.7 if current_run >= 3 else 0.8)


func apply_time_tint(scene: Node, floor_num: int = -1) -> void:
	# Set the WORLD's ambient darkness (real lights punch through it). A CanvasModulate
	# multiplies the default 2D canvas only — never the HUD or another CanvasLayer — so it
	# darkens the level without dulling the UI. Idempotent: reuse the node if a scene calls
	# this more than once (e.g. a floor woken from a pan backdrop). `floor_num` defaults to
	# the current floor; pass it explicitly for a backdrop being built for another floor.
	if scene == null:
		return
	var f: int = floor_num if floor_num >= 0 else current_floor
	var cm := scene.get_node_or_null("WorldGrade") as CanvasModulate
	if cm == null:
		cm = CanvasModulate.new()
		cm.name = "WorldGrade"
		scene.add_child(cm)
	cm.color = ambient_color(f, "ROOM_FEET_Y" in scene)      # (a flat or a maintenance room)


# Where the current character is, in words, for the end card ("on Floor 17", "in flat
# 1703 on Floor 17", "in the Lobby").
func place_in_words(scene_path: String = "") -> String:
	if scene_path.ends_with("room.tscn") and current_apartment_id != "":
		return "in flat %s on Floor %d" % [current_apartment_id, current_floor]
	if current_floor <= 0:
		return "in the Lobby"
	return "on Floor %d" % current_floor


func on_floor_arrived(floor_num: int) -> void:
	# Reaching any floor below 30 means the tutorial has been played through.
	if floor_num < 30 and floor_num > 0:
		mark_tutorial_completed()
	if floor_num in MERCHANT_FLOORS:
		# A pending crossing forfeit eats this merchant floor's rest grant instead
		# of banking it — that's the "costs a rest slot" for a crossing made with
		# no rest in hand.
		if rest_forfeit_pending:
			rest_forfeit_pending = false
		else:
			rest_available = true
	seed_floor_door_states(floor_num)
	QuestLift.on_floor(floor_num)
	QuestWalk.on_floor(floor_num)


# ITEM CODEX discovery (owner: a "???" entry until you've found the thing). PROFILE state — it
# outlives characters and playthroughs, like best_depth. Keyed by item id (strings already).
var codex_seen: Dictionary = {}


func item_discovered(item_id: String) -> bool:
	return codex_seen.has(item_id)


## ONE-TIME HINTS (owner round 33: "players can have it once in tutorial, one followed by the other. Doesn't always need both
## when descending"). A hint id here has been taught — shown long enough or used — so it never shows again. PROFILE state,
## like the codex: a returning player isn't re-taught.
var hints_taught: Dictionary = {}


func hint_taught(id: String) -> bool:
	return hints_taught.has(id)


func note_hint_taught(id: String) -> void:
	if id == "" or hints_taught.has(id):
		return
	hints_taught[id] = true
	save_profile()


## Record that the player has held / looted / been shown this item. Saves the profile only the
## first time an id is seen (at most ~40 times ever), so it's cheap to call from any pickup path.
func note_item_seen(item_id: String) -> void:
	if item_id == "" or codex_seen.has(item_id) or not ItemData.items.has(item_id):
		return
	codex_seen[item_id] = true
	save_profile()


func add_to_inventory(item_id: String, amount: int = 0) -> bool:
	var ok: bool = _add_to_inventory(item_id, amount)
	if ok:
		note_item_seen(item_id)
		CharacterStory.on_item_gained(item_id)   # Amina's quest is food
	return ok


## How many rounds of `item_id` the pockets can still take: the free slots (a stack to a slot) plus the room left in the stacks already carried.
func ammo_pack_room(item_id: String) -> int:
	var capacity: int = (get_inventory_slots() - inventory.size()) * MAX_AMMO_PER_SLOT
	for instance in inventory:
		if instance.item_id == item_id:
			capacity += MAX_AMMO_PER_SLOT - instance.count
	return maxi(capacity, 0)


## Would a pickup go in RIGHT NOW? Read-only, and the same answer `_add_to_inventory` / `add_key_to_inventory` / `add_instance_to_inventory` / `take_found_ammo` would give (tests/click_claim_test holds it to them, item by item).
## Used where several pickups lie together: the one that can be taken answers before one that would only say "Inventory full." (round 59).
func has_room_for(item_id: String, amount: int = 0, target_apartment: String = "", instance_data: Dictionary = {}) -> bool:
	var slot_free: bool = inventory.size() < get_inventory_slots()
	if target_apartment != "":
		for held in inventory:
			if held.target_apartment == target_apartment:
				return true
		return slot_free
	if slot_free:
		return true                                  # (bullets too: what does not all fit goes into a gun or stays, but some of it is taken)
	if not instance_data.is_empty():
		var inst = instance_from_dict(instance_data)
		for held in inventory:
			if medical_stacks(held, inst) or _plain_stack_joins(held, inst):
				return true
		return false
	var data: Dictionary = ItemData.get_item(item_id)
	if item_id == "031" and not wallet_unlocked:
		return true
	if data.get("is_scrap", false):
		return true
	if item_id == "031" or data.get("is_money", false):
		if wallet_unlocked:
			return true
		return inventory.any(func(held): return held.item_id == "033")
	if data.get("is_ammo", false):
		return ammo_pack_room(item_id) > 0 or not guns_with_room().is_empty()
	var cap := 0
	if data.get("is_throwable", false):
		cap = throwable_cap(item_id)
	elif data.get("is_fuse", false):
		cap = MAX_FUSE_PER_SLOT
	elif data.get("is_medical", false):
		return inventory.any(func(held): return held.item_id == item_id and held.count < MAX_MEDICAL_PER_SLOT and held.heal_scale >= 0.999)
	return inventory.any(func(held): return held.item_id == item_id and held.count < cap)


func _add_to_inventory(item_id: String, amount: int = 0) -> bool:
	# Bank Notes stack: all money shares ONE slot ("Bank Notes xN"). An existing
	# stack absorbs pickups without consuming a slot. `amount` <= 0 rolls a small
	# scavenge bundle (5-15); sources with bigger bundles (Big Zombie, dense-tier
	# anchors) pass an explicit amount.
	# The Wallet (031) never enters the inventory: picking it up converts it
	# straight into the wallet HUD (no "use" step — the freed slot IS the reward).
	# Works even with a full inventory. If already unlocked (persists across runs),
	# a found wallet is just someone's cash: pocket a small bundle instead.
	if item_id == "031":
		if wallet_unlocked:
			return add_to_inventory("033", cash_found(5 + randi() % 11))
		unlock_wallet()
		return true
	# A Scrap Bag never takes a slot: it's emptied straight into the scrap counter (works with
	# a full inventory). `amount` <= 0 rolls an ordinary bag; charred-room bags pass theirs.
	if ItemData.get_item(item_id).get("is_scrap", false):
		add_scrap(amount if amount > 0 else SCRAP_BAG_NATURAL.x + randi() % (SCRAP_BAG_NATURAL.y - SCRAP_BAG_NATURAL.x + 1))
		return true
	if ItemData.get_item(item_id).get("is_money", false):
		var add_amount = amount
		if add_amount <= 0:
			add_amount = cash_found(5 + randi() % 11)
		if wallet_unlocked:
			wallet_balance += add_amount
			HUD.update_wallet()
			return true
		# First-run: picking up cash (wallet still locked, so it eats a slot) is
		# the moment to hint the wallet exists to be found. Non-pausing one-shot.
		if is_first_run:
			TutorialManager.say_once("first_cash", TutorialManager.LINES["first_cash"])
		for instance in inventory:
			if instance.item_id == item_id:
				instance.count += add_amount
				return true
		if inventory.size() >= get_inventory_slots():
			return false
		var money = ItemInstance.new()
		money.setup(item_id)
		money.count = add_amount
		inventory.append(money)
		return true
	# Bullets stack up to MAX_AMMO_PER_SLOT per slot: fill existing stacks
	# first, then open new slots. All-or-nothing — a bundle that can't fully
	# fit is refused, so no bullets silently vanish.
	if ItemData.get_item(item_id).get("is_ammo", false):
		var add_amount = max(amount, 1)
		if ammo_pack_room(item_id) < add_amount:
			return false
		for instance in inventory:
			if add_amount <= 0:
				break
			if instance.item_id == item_id and instance.count < MAX_AMMO_PER_SLOT:
				var fill = min(MAX_AMMO_PER_SLOT - instance.count, add_amount)
				instance.count += fill
				add_amount -= fill
		while add_amount > 0:
			var stack = ItemInstance.new()
			stack.setup(item_id)
			stack.count = min(add_amount, MAX_AMMO_PER_SLOT)
			add_amount -= stack.count
			inventory.append(stack)
		return true
	# Throwable cans stack up to MAX_THROWABLE_PER_SLOT in one slot, so carrying a
	# few and using them to herd enemies is a real strategy, not a one-shot.
	if ItemData.get_item(item_id).get("is_throwable", false):
		for instance in inventory:
			if instance.item_id == item_id and instance.count < throwable_cap(item_id):
				instance.count += 1
				return true
		if inventory.size() >= get_inventory_slots():
			return false
		var can = ItemInstance.new()
		can.setup(item_id)
		can.count = 1
		inventory.append(can)
		return true
	# Fuses stack up to MAX_FUSE_PER_SLOT (3) in one slot — a full set of three
	# fits a single slot so powering the elevator never demands your whole bag.
	if ItemData.get_item(item_id).get("is_fuse", false):
		for instance in inventory:
			if instance.item_id == item_id and instance.count < MAX_FUSE_PER_SLOT:
				instance.count += 1
				return true
		if inventory.size() >= get_inventory_slots():
			return false
		var fuse = ItemInstance.new()
		fuse.setup(item_id)
		fuse.count = 1
		inventory.append(fuse)
		return true
	# Medical items stack up to MAX_MEDICAL_PER_SLOT of the SAME item in one slot (owner round 48h: "let bandages stack in inventory now, up to three. If it's
	# the same med item, it can stack. That's fair. Not weapons though."). A half-strength kit (quest 001's) never takes another.
	if ItemData.get_item(item_id).get("is_medical", false):
		for held in inventory:
			if held.item_id == item_id and held.count < MAX_MEDICAL_PER_SLOT and held.heal_scale >= 0.999:
				held.count += 1
				return true
		if inventory.size() >= get_inventory_slots():
			return false
		var med = ItemInstance.new()
		med.setup(item_id)
		med.count = 1
		inventory.append(med)
		return true
	if inventory.size() >= get_inventory_slots():
		return false
	var instance = ItemInstance.new()
	instance.setup(item_id)
	inventory.append(instance)
	return true


## How many of this throwable share a slot: cans and bottles three, a Molotov two.
func throwable_cap(item_id: String) -> int:
	return MAX_MOLOTOV_PER_SLOT if ItemData.get_item(item_id).get("is_molotov", false) else MAX_THROWABLE_PER_SLOT


func get_ammo_total() -> int:
	var total = 0
	for instance in inventory:
		if ItemData.get_item(instance.item_id).get("is_ammo", false):
			total += instance.count
	return total


func consume_ammo(count: int = 1) -> bool:
	# Spends bullets across stacks, freeing slots that empty out. Keeps the
	# HUD's selected slot pointing at the same item when indices shift.
	if get_ammo_total() < count:
		return false
	var remaining = count
	for i in range(inventory.size() - 1, -1, -1):
		if remaining <= 0:
			break
		if ItemData.get_item(inventory[i].item_id).get("is_ammo", false):
			var take = min(inventory[i].count, remaining)
			inventory[i].count -= take
			remaining -= take
			if inventory[i].count <= 0:
				inventory.remove_at(i)
				if HUD.selected_slot == i:
					HUD.selected_slot = -1
				elif HUD.selected_slot > i:
					HUD.selected_slot -= 1
	HUD.refresh_inventory()
	return true


func fuse_count() -> int:
	# Total fuses carried across any slots (they stack to 3, but a straggler could
	# sit in a second slot).
	var total := 0
	for instance in inventory:
		if ItemData.get_item(instance.item_id).get("is_fuse", false):
			total += instance.count
	return total


func consume_fuses(count: int) -> bool:
	# Spends `count` fuses across stacks (fitting them into the fuse box), freeing
	# slots that empty. All-or-nothing. Mirrors consume_ammo's slot bookkeeping.
	if fuse_count() < count:
		return false
	var remaining := count
	for i in range(inventory.size() - 1, -1, -1):
		if remaining <= 0:
			break
		if ItemData.get_item(inventory[i].item_id).get("is_fuse", false):
			var take: int = min(inventory[i].count, remaining)
			inventory[i].count -= take
			remaining -= take
			if inventory[i].count <= 0:
				inventory.remove_at(i)
				if HUD.selected_slot == i:
					HUD.selected_slot = -1
				elif HUD.selected_slot > i:
					HUD.selected_slot -= 1
	HUD.refresh_inventory()
	return true


func swap_inventory_slots(a: int, b: int) -> void:
	if a < 0 or a >= inventory.size() or b < 0 or b >= inventory.size() or a == b:
		return
	var tmp = inventory[a]
	inventory[a] = inventory[b]
	inventory[b] = tmp
	if HUD.selected_slot == a:
		HUD.selected_slot = b
	elif HUD.selected_slot == b:
		HUD.selected_slot = a


func move_inventory_slot_to_end(from: int) -> void:
	if from < 0 or from >= inventory.size() - 1:
		return
	var was_selected = HUD.selected_slot == from
	var inst = inventory[from]
	inventory.remove_at(from)
	inventory.append(inst)
	if was_selected:
		HUD.selected_slot = inventory.size() - 1
	elif HUD.selected_slot > from:
		HUD.selected_slot -= 1


func remove_from_inventory(slot_index: int) -> void:
	if slot_index >= 0 and slot_index < inventory.size():
		inventory.remove_at(slot_index)


func count_clothes() -> int:
	var n := 0
	for inst in inventory:
		if ItemData.get_item(inst.item_id).get("is_clothes", false):
			n += 1
	return n


func has_descent_rope() -> bool:
	# A balcony descent needs a Rope (018) OR three Clothes (008, one slot each).
	# There is NO crafted intermediate — the clothes are knotted at the balcony.
	for inst in inventory:
		if ItemData.get_item(inst.item_id).get("is_rope", false):
			return true
	return count_clothes() >= 3


func consume_descent_rope() -> bool:
	# Spend the descent materials at the lash: a Rope if carried, else 3 Clothes.
	# Returns false (and consumes nothing) if neither is available.
	for i in range(inventory.size()):
		if ItemData.get_item(inventory[i].item_id).get("is_rope", false):
			inventory.remove_at(i)
			return true
	if count_clothes() < 3:
		return false
	var removed := 0
	for i in range(inventory.size() - 1, -1, -1):
		if removed >= 3:
			break
		if ItemData.get_item(inventory[i].item_id).get("is_clothes", false):
			inventory.remove_at(i)
			removed += 1
	return true


# Scrap in an apartment anchor: 0 = none, else the bag's amount. Its OWN seeded RNG (never the
# room's loot sequence, so adding scrap shifted no other roll). A CHARRED ruin is the main faucet —
# most anchors hold a big bag (the fire's risk/reward); an ordinary room only rarely turns one up,
# and only in an anchor that rolled nothing else.
const SCRAP_CHANCE_CHARRED := 0.75
const SCRAP_CHANCE_NATURAL := 0.07


func scrap_bag_for_anchor(apartment_id: String, anchor_name: String, charred: bool) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "scrap" + apartment_id + anchor_name + str(current_run))
	var band: Vector2i = SCRAP_BAG_CHARRED if charred else SCRAP_BAG_NATURAL
	if rng.randf() >= (SCRAP_CHANCE_CHARRED if charred else SCRAP_CHANCE_NATURAL):
		return 0
	return rng.randi_range(band.x, band.y)


func add_scrap(amount: int) -> void:
	if amount <= 0:
		return
	var first := not scrap_unlocked
	scrap_unlocked = true
	scrap += amount
	HUD.update_scrap()
	if first:
		HUD.show_feedback("Scrap +%d — salvage for a workbench (maintenance rooms, every 3 floors)." % amount)
	else:
		HUD.show_feedback("Scrap +%d" % amount)


# Why the item in `slot` can't be broken down right now ("" = it can). A loaded gun's rounds must
# fit back in the pockets — add_to_inventory adds NOTHING when a stack doesn't fully fit, so
# salvaging a full gun with no room used to delete every round.
func salvage_blocker(slot: int) -> String:
	if slot < 0 or slot >= inventory.size():
		return "Nothing there."
	var inst = inventory[slot]
	if not Salvage.can_salvage(inst):
		return "That can't be broken down."
	var rounds: int = inst.mag_count
	if rounds > 0:
		var room: int = (get_inventory_slots() - inventory.size() + 1) * MAX_AMMO_PER_SLOT
		for other in inventory:
			if other != inst and other.item_id == "016":
				room += MAX_AMMO_PER_SLOT - other.count
		if rounds > room:
			return "No room for its %d loaded rounds — make space first." % rounds
	return ""


# Break the item in `slot` down for scrap at a workbench (Salvage — values/rules there). A loaded
# gun's rounds come back as loose bullets first. Returns the scrap gained (0 = can't salvage).
func salvage_item(slot: int) -> int:
	if salvage_blocker(slot) != "":
		return 0
	var inst = inventory[slot]
	var gained: int = Salvage.value_of(inst)
	if gained <= 0:
		return 0
	var rounds: int = inst.mag_count
	inventory.remove_at(slot)
	if rounds > 0:
		add_to_inventory("016", rounds)
	add_scrap(gained)
	HUD.refresh_inventory()
	return gained


# THE WORKBENCH ACTION: level the weapon in `slot` up by one. `perk_id` is one of its two offered
# perks when it has a tree ("" when that level has none). Spends the scrap (an heirloom step's
# scrap was already paid in instalments — forge_heirloom) and consumes the spare the step needs;
# the weapon keeps every perk it had. A level-up does NOT mend it: the durability CEILING rises, what is left does not
# (owner 2026-11-04 - wear is paid for with a Toolbox, or with scrap at the REPAIR tab: repair_weapon). Reaching Lv5 makes
# it LEGENDARY: it earns a title. Returns "" on success, else the reason it can't.
func upgrade_weapon(slot: int, perk_id: String = "") -> String:
	if slot < 0 or slot >= inventory.size():
		return "Nothing there."
	var inst = inventory[slot]
	var chk: Dictionary = WeaponUpgrades.check(inst, inventory, scrap)
	if not chk["ok"]:
		return chk["reason"]
	var choices: Array = WeaponUpgrades.next_choices(inst)
	if not choices.is_empty() and not (perk_id in choices):
		return "Pick one of the two upgrades."
	var to: int = inst.level + 1
	if choices.is_empty():
		perk_id = WeaponUpgrades.auto_perk(inst.item_id, to)     # the plain first step carries its own perk; every other no-choice level none
	if chk["heirloom"]:
		inst.forge_paid = maxi(0, inst.forge_paid - int(WeaponUpgrades.step_cost(to)["scrap"]))
	else:
		scrap -= int(chk["scrap"])
		var feed: int = int(chk["feed_index"])
		if feed >= 0:
			inventory.remove_at(feed)       # stripped for parts (its own state is discarded)
	inst.level = to
	if perk_id != "":
		inst.perks.append(perk_id)
	if inst.level >= WeaponUpgrades.LEGENDARY_LEVEL and inst.title == "":
		inst.title = WeaponUpgrades.generate_title(inst,
			str(master_seed) + "title" + inst.item_id + str(current_run) + str(inst.perks))
		inst.forged_by = "%s:%d" % [current_character(), current_run]
		add_run_trace("Forged %s" % inst.get_display_name())
	HUD.update_scrap()
	HUD.refresh_inventory()
	return ""


# REPAIR AT THE BENCH (round 87): one use of a Toolbox mends one worn, broken or damaged weapon in full. "" on success, else why not (also what the bench says in red).
func repair_weapon(slot: int) -> String:
	if slot < 0 or slot >= inventory.size():
		return "Nothing there."
	var inst = inventory[slot]
	var err: String = WeaponUpgrades.repair_error(inst, toolbox_uses())
	if err != "":
		return err
	# the emptiest Toolbox first, so two part-used ones never both sit in the pack
	var kit: ItemInstance = null
	for other in inventory:
		if ItemInstance.is_toolbox_data(other.get_data()) and not other.is_depleted and (kit == null or other.current_durability < kit.current_durability):
			kit = other
	kit.use()
	if kit.is_depleted:
		inventory.erase(kit)
		HUD.selected_slot = -1
	inst.repair_full()
	HUD.refresh_inventory()
	return ""


## How many repairs the Toolboxes in the pack hold between them.
func toolbox_uses() -> int:
	var n := 0
	for inst in inventory:
		if ItemInstance.is_toolbox_data(inst.get_data()) and not inst.is_depleted:
			n += maxi(0, inst.current_durability)
	return n


# HEIRLOOM INSTALMENT: pour up to `amount` scrap into a legendary weapon's next heirloom tier. The
# scrap rides the weapon (forge_paid) — lose the weapon, lose it. Paid in full AND crossed the door
# enough times → the tier is ready: the bench offers its special mods. Returns "" on success.
func forge_heirloom(slot: int, amount: int) -> String:
	if slot < 0 or slot >= inventory.size():
		return "Nothing there."
	var inst = inventory[slot]
	if not WeaponUpgrades.can_upgrade(inst.item_id) or inst.level < WeaponUpgrades.LEGENDARY_LEVEL:
		return "Only a legendary weapon can be forged further."
	if inst.level >= WeaponUpgrades.MAX_LEVEL:
		return "Fully upgraded."
	var owed: int = int(WeaponUpgrades.step_cost(inst.level + 1)["scrap"]) - inst.forge_paid
	var pay: int = mini(mini(amount, scrap), owed)
	if owed > 0 and pay <= 0:
		return "No scrap to put in."
	inst.forge_paid += maxi(0, pay)
	scrap -= maxi(0, pay)
	HUD.update_scrap()
	# Paid AND crossed: with nothing to choose it completes now; otherwise the bench offers the tier's
	# two special mods and the player picks (upgrade_weapon).
	if WeaponUpgrades.check(inst, inventory, scrap)["ok"] and WeaponUpgrades.next_choices(inst).is_empty():
		return upgrade_weapon(slot, "")
	return ""


# Rename a legendary weapon. "" on success, else why not.
func rename_weapon(slot: int, text: String) -> String:
	if slot < 0 or slot >= inventory.size():
		return "Nothing there."
	var inst = inventory[slot]
	if inst.level < WeaponUpgrades.LEGENDARY_LEVEL:
		return "Only a legendary weapon earns a name."
	var t: String = WeaponUpgrades.clean_title(text)
	if t == "":
		return "Give it a name (letters and numbers)."
	inst.title = t
	HUD.refresh_inventory()
	return ""


func unlock_wallet() -> void:
	wallet_unlocked = true
	# Absorb any carried Bank Notes stack into the wallet, freeing its slot.
	for i in range(inventory.size() - 1, -1, -1):
		if ItemData.get_item(inventory[i].item_id).get("is_money", false):
			wallet_balance += inventory[i].count
			inventory.remove_at(i)
	HUD.refresh_inventory()
	HUD.update_wallet()
	HUD.show_feedback("Wallet acquired — cash no longer takes a slot.")


func get_money_total() -> int:
	var total = wallet_balance
	for instance in inventory:
		if ItemData.get_item(instance.item_id).get("is_money", false):
			total += instance.count
	return total


func spend_money(cost: int) -> bool:
	# Shop-ready: debits wallet first, then any carried stack. False if short.
	if get_money_total() < cost:
		return false
	var remaining = cost
	var from_wallet = min(wallet_balance, remaining)
	wallet_balance -= from_wallet
	remaining -= from_wallet
	if remaining > 0:
		for i in range(inventory.size() - 1, -1, -1):
			if ItemData.get_item(inventory[i].item_id).get("is_money", false):
				var take = min(inventory[i].count, remaining)
				inventory[i].count -= take
				remaining -= take
				if inventory[i].count <= 0:
					inventory.remove_at(i)
				if remaining <= 0:
					break
	HUD.refresh_inventory()
	HUD.update_wallet()
	return true


func get_merchant_stock(floor_num: int) -> Array:
	# Stock is rolled once per (run, floor) visit, then persisted — purchases
	# mutate the stored entries, and reloading a save can't reroll the shop.
	var key = str(current_run) + ":" + str(floor_num)
	if merchant_stock.has(key):
		return merchant_stock[key]

	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "merchant" + str(floor_num) + str(current_run))
	var stock: Array = []

	# Legendary slot resolves first: an active hold overrides the roll so the
	# held item keeps appearing until its window runs out or it's purchased.
	var legendary_id = ""
	if int(legendary_hold.get("visits_left", 0)) > 0:
		legendary_id = legendary_hold["item_id"]
		legendary_hold["visits_left"] = int(legendary_hold["visits_left"]) - 1
	else:
		var chance = 0.25 if legendary_just_purchased else 0.35
		legendary_just_purchased = false
		if rng.randf() < chance:
			var ids = SHOP_LEGENDARY.keys()
			legendary_id = ids[rng.randi() % ids.size()]
			legendary_hold = {"item_id": legendary_id, "visits_left": LEGENDARY_HOLD_VISITS}

	# Fire extinguisher (036): the merchant sometimes carries one; near a seeded fire the
	# NEAREST merchant floor ALWAYS does, marked up — profiting off the crisis. When it's
	# stocked it takes a COMMON slot, so the shop still never exceeds 6 wares.
	var fire_crisis := fire_merchant_should_stock(floor_num)
	var want_ext := fire_crisis or rng.randf() < 0.30

	# Max 6 slots per visit: a legendary claims one, squeezing the commons.
	var common_count = 3 if legendary_id != "" else 3 + (rng.randi() % 2)
	var quality_count = 1 + (rng.randi() % 2)
	# NO BULLETS ON THE SHELF (owner, 2026-11-04, after a full descent: "remove bullets from the shop. We can't have bullets be
	# so acquirable"): round 49f made one common slot an always-there bundle; that slot goes back to the ordinary wares.
	# The extinguisher still takes a common slot when he has one.
	var ordinary_count: int = maxi(common_count - (1 if want_ext else 0), 1)
	stock.append_array(_roll_shop_band(SHOP_COMMON, ordinary_count, "common", rng))
	stock.append_array(_roll_shop_band(SHOP_QUALITY, quality_count, "quality", rng))
	if legendary_id != "":
		stock.append({
			"item_id": legendary_id,
			"price": SHOP_LEGENDARY[legendary_id],
			"band": "legendary",
			"sold": false,
		})
	if want_ext:
		stock.append({"item_id": "036", "price": (55 if fire_crisis else 35), "band": "common", "sold": false})

	merchant_stock[key] = stock
	return stock


func _roll_shop_band(pool: Dictionary, count: int, band: String, rng: RandomNumberGenerator) -> Array:
	# Sample without replacement so one visit never shows duplicate wares.
	var ids = pool.keys()
	var result: Array = []
	for i in range(min(count, ids.size())):
		var pick = rng.randi() % ids.size()
		var item_id = ids[pick]
		ids.remove_at(pick)
		result.append({
			"item_id": item_id,
			"price": pool[item_id],
			"band": band,
			"sold": false,
		})
	return result


## Ammo + a gun, in either order, is a LOAD (owner round 45: dragging bullets onto the gun in the pack ring said "Those don't go together" -
## the ring only knew crafting). ONE rule for the hotbar drag and the pack ring. Returns the gun of such a pair, else null.
func ammo_gun_pair(a, b) -> ItemInstance:
	if a == null or b == null:
		return null
	var da: Dictionary = a.get_data()
	var db: Dictionary = b.get_data()
	if bool(da.get("is_ammo", false)) and is_gun_instance(b):
		return b
	if bool(db.get("is_ammo", false)) and is_gun_instance(a):
		return a
	return null


# --- THE TORCH (owner 2026-11-10: "we need to get the flashlight working now… I know the batteries and flashlights aren't working yet… the flashlight can be a natural light
# source for darkness. Turning off the flashlight in those dark zones would be real dark in a night run") ------------------------------------------------------------
# The Torch (015) is a light you hold: in hand, the use key (or the attack key) switches it on and off; lit, it throws a real cone of light the way you face and runs its
# battery down. A Battery (021) is one refill. The light is the player's (player.gd "THE TORCH"); these are the item's numbers and its one loading rule.
const TORCH_FULL := 180.0          # seconds of light in a fresh battery
const TORCH_FOUND := 0.5           # the share of a battery a found torch still holds
const TORCH_LOW := 0.15            # under this share the beam stutters (the warning)
const TORCH_SWAP_BELOW := 0.9      # a battery is only swapped into a torch holding less than this share (a fresh one is never wasted on a nearly-full torch)


func is_torch_instance(inst) -> bool:
	return inst != null and bool(inst.get_data().get("is_torch", false))


func is_battery_instance(inst) -> bool:
	return inst != null and bool(inst.get_data().get("is_battery", false))


## 0..1: how much of a battery the torch holds.
func torch_fraction(inst) -> float:
	if not is_torch_instance(inst):
		return 0.0
	return clampf(float(inst.charge) / TORCH_FULL, 0.0, 1.0)


## A battery + a torch, in either order, is a LOAD (the pack ring's drag and the hotbar's — the same shape as `ammo_gun_pair`). Returns the torch of such a pair, else null.
func battery_torch_pair(a, b) -> ItemInstance:
	if is_battery_instance(a) and is_torch_instance(b):
		return b
	if is_battery_instance(b) and is_torch_instance(a):
		return a
	return null


## The slot of a carried battery, or -1.
func battery_slot() -> int:
	for i in range(inventory.size()):
		if is_battery_instance(inventory[i]):
			return i
	return -1


## The torch a battery would go into: the one in hand if it wants one, else the emptiest carried torch that does. Null when no torch wants a battery.
func torch_wanting_battery() -> ItemInstance:
	var held = get_instance_at(HUD.selected_slot) if HUD.selected_slot >= 0 and HUD.selected_slot < inventory.size() else null
	if is_torch_instance(held) and torch_fraction(held) < TORCH_SWAP_BELOW:
		return held
	var best: ItemInstance = null
	for inst in inventory:
		if is_torch_instance(inst) and torch_fraction(inst) < TORCH_SWAP_BELOW and (best == null or inst.charge < best.charge):
			best = inst
	return best


## Put one carried Battery into `torch`. {"loaded": bool, "msg": text}. The battery is spent only when it goes in: a torch that is still nearly full keeps
## what it has and the battery stays in the pack (robustness rule 5: nothing of the player's is destroyed for nothing).
func load_torch_battery(torch: ItemInstance) -> Dictionary:
	if not is_torch_instance(torch):
		return {"loaded": false, "msg": "That doesn't take a battery."}
	if torch_fraction(torch) >= TORCH_SWAP_BELOW:
		return {"loaded": false, "msg": "The torch's battery is still good."}
	var at: int = battery_slot()
	if at < 0:
		return {"loaded": false, "msg": "No battery to put in."}
	inventory.remove_at(at)
	if HUD.selected_slot == at:
		HUD.selected_slot = -1
	elif HUD.selected_slot > at:
		HUD.selected_slot -= 1                    # the hand keeps pointing at the same item when the indices shift
	torch.charge = TORCH_FULL
	HUD.refresh_inventory()
	return {"loaded": true, "msg": "Fresh battery in the torch."}


## Is this item THE gun (item 004)? An exact name, not "contains gun": the Gun Cabinet Key's name does, and bullets dragged onto it used to "load" it.
func is_gun_instance(inst) -> bool:
	return inst != null and String(inst.get_data().get("name", "")).to_lower() == "gun"


## Load `gun` from the pack and say what happened. {"loaded": n, "msg": text}.
func load_gun_from_pack(gun: ItemInstance) -> Dictionary:
	var loaded: int = reload_gun(gun)
	var msg: String
	if loaded > 0:
		msg = "Loaded %d — mag %d/%d." % [loaded, gun.mag_count, gun.get_mag_cap()]
	else:
		msg = "Magazine full." if gun.mag_count >= gun.get_mag_cap() else "No bullets to load."
	return {"loaded": loaded, "msg": msg}


func reload_gun(gun: ItemInstance) -> int:
	# Moves bullets from inventory stacks into the gun's magazine, up to its
	# cap (smaller when damaged). Returns rounds loaded.
	var space = gun.get_mag_cap() - gun.mag_count
	if space <= 0:
		return 0
	var available = get_ammo_total()
	var to_load = min(space, available)
	if to_load <= 0:
		return 0
	consume_ammo(to_load)
	gun.mag_count += to_load
	HUD.refresh_inventory()
	return to_load


## FOUND ROUNDS (owner round 48h: "If I find bullets, and my inventory is full, but my gun in my inventory is not fully loaded, I have to drop an item from
## inventory to add the bullets then drag them to the gun to load it, then re-pick up the item I dropped… I should just be able to drag or press my buttons to
## autoload the gun"). A gun the character carries is somewhere bullets can go without a pocket. The guns with room in the magazine: the one in hand first,
## then pack order. A worn-out (broken) gun can't fire, so it isn't offered.
func guns_with_room() -> Array:
	var out: Array = []
	var held = get_instance_at(HUD.selected_slot) if HUD.selected_slot >= 0 and HUD.selected_slot < inventory.size() else null
	for inst in inventory:
		if is_gun_instance(inst) and not inst.is_depleted and inst.get_mag_cap() - inst.mag_count > 0:
			if inst == held:
				out.push_front(inst)
			else:
				out.append(inst)
	return out


## Put up to `n` found bullets into magazines - `only_gun`, or the guns with room in order. {"n": rounds loaded, "gun": the first gun that took any}.
func load_found_rounds(n: int, only_gun = null) -> Dictionary:
	var left: int = n
	var gone := 0
	var first = null
	var targets: Array = []
	if only_gun != null:
		if is_gun_instance(only_gun) and not only_gun.is_depleted:
			targets = [only_gun]
	else:
		targets = guns_with_room()
	for g in targets:
		if left <= 0:
			break
		var put: int = mini(g.get_mag_cap() - g.mag_count, left)
		if put > 0:
			g.mag_count += put
			left -= put
			gone += put
			if first == null:
				first = g
	if gone > 0:
		HUD.refresh_inventory()
	return {"n": gone, "gun": first}


## Take a bundle of found bullets: into the pockets if it all fits (as ever), else into the magazines of the guns carried first, and what is left into the
## pockets if THAT fits. {"left": rounds that went nowhere (they stay where they were - nothing is ever destroyed), "to_gun", "to_pack", "msg"}.
func take_found_ammo(item_id: String, amount: int) -> Dictionary:
	var n: int = maxi(amount, 1)
	if add_to_inventory(item_id, n):
		return {"left": 0, "to_gun": 0, "to_pack": n, "msg": ""}
	var res: Dictionary = load_found_rounds(n)
	var to_gun: int = int(res["n"])
	if to_gun > 0:
		note_item_seen(item_id)                     # (the codex counts bullets that went straight into a gun as found)
	var left: int = n - to_gun
	var to_pack := 0
	if to_gun > 0 and left > 0 and add_to_inventory(item_id, left):
		to_pack = left
		left = 0
	var msg := ""
	if to_gun > 0:
		var g = res["gun"]
		msg = "Loaded %d — mag %d/%d." % [to_gun, g.mag_count, g.get_mag_cap()]
		if to_pack > 0:
			msg += " The other %d are in your pack." % to_pack
		elif left > 0:
			msg += " %d more won't fit — the pack is full." % left
	return {"left": left, "to_gun": to_gun, "to_pack": to_pack, "msg": msg}


## MEDICAL STACKS: can `incoming` (an item on its way in) join the stack `held`? The same medical item, both at whole strength, and the two together
## within MAX_MEDICAL_PER_SLOT. (The stack's FRONT unit may be part-used; the incoming one must be whole.)
func medical_stacks(held, incoming) -> bool:
	if held == null or incoming == null or held == incoming or held.item_id != incoming.item_id:
		return false
	if not ItemData.get_item(held.item_id).get("is_medical", false):
		return false
	if held.heal_scale < 0.999 or not incoming.is_whole():
		return false
	return held.count + incoming.count <= MAX_MEDICAL_PER_SLOT


## Drag one medical stack onto another of the same item: move whole units from the back of `from` until `to` is full (or `from` has no whole unit to spare).
## Returns the units moved. An emptied slot is removed.
func merge_medical_slots(from: int, to: int) -> int:
	if from == to or from < 0 or to < 0 or from >= inventory.size() or to >= inventory.size():
		return 0
	var a = inventory[from]
	var b = inventory[to]
	if a.item_id != b.item_id or not ItemData.get_item(a.item_id).get("is_medical", false):
		return 0
	if a.heal_scale < 0.999 or b.heal_scale < 0.999:
		return 0
	var spare: int = a.count if a.is_whole() else a.count - 1        # a part-used front unit stays where it is
	var moved: int = mini(spare, MAX_MEDICAL_PER_SLOT - b.count)
	if moved <= 0:
		return 0
	a.count -= moved
	b.count += moved
	if a.count <= 0:
		inventory.remove_at(from)
		if HUD.selected_slot == from:
			HUD.selected_slot = -1
		elif HUD.selected_slot > from:
			HUD.selected_slot -= 1
	HUD.refresh_inventory()
	return moved


# --- Selling to the merchant (max SELL_LIMIT_PER_VISIT items per visit) ---
# Owner round 49f: "10 cash for each item is poor incentive to sell. We don't want to give more than they cost to
# buy, but still we can improve those rates" and "one of those guns is a lvl 4. There's no way they should both be
# equally 10". So: every item has a notional SHOP VALUE (what the merchant would charge for a plain one - the real
# shop price where he stocks it, `ITEM_VALUE` where he does not), he pays a FRACTION of it, and for a weapon that
# fraction climbs with the weapon's level (a worked-on weapon is worth more) and falls with wear - but never reaches
# the shop value (`SELL_FRACTION_CAP` < 1), so selling and re-buying is never a profit.
const SELL_LIMIT_PER_VISIT = 3
const SELL_JUNK_PRICE = 6
const SELL_ROUND_PRICE = 2                  # per bullet
const SELL_FRACTION = 0.45                  # of the shop value, for a plain one
const SELL_FRACTION_PER_LEVEL = 0.07        # added per weapon level above 1
const SELL_FRACTION_CAP = 0.85              # a Lv8 heirloom still sells for less than a new one costs
const SELL_FALLBACK = 8                     # an item with no value on record
const SELL_WORN_FLOOR = 0.5                 # a broken weapon still fetches this share of its worth
var merchant_sales: Dictionary = {}  # "run:floor" -> items sold this visit

# What the merchant WOULD charge for a plain one of these - the base of what he pays. Items he stocks use their shop price.
const ITEM_VALUE = {
	"004": 160,   # Gun
	"012": 60,    # Golf Club
	"020": 45,    # Fuse
	"036": 35,    # Fire Extinguisher
	"016": 5,     # a round (he no longer sells them; this is only what a round is worth if one is ever priced)
}   # (Torch, Screwdriver, Crowbar, Molotov and Clothes were here; SHOP_COMMON carries their price now - the same numbers - so there is one source)


func get_sales_remaining(floor_num: int) -> int:
	var key = str(current_run) + ":" + str(floor_num)
	return SELL_LIMIT_PER_VISIT - int(merchant_sales.get(key, 0))


## What the merchant would charge for a plain one of `item_id` (0 = he has no idea).
func item_shop_value(item_id: String) -> int:
	if SHOP_COMMON.has(item_id):
		return int(SHOP_COMMON[item_id])
	if SHOP_QUALITY.has(item_id):
		return int(SHOP_QUALITY[item_id])
	if SHOP_LEGENDARY.has(item_id):
		return int(SHOP_LEGENDARY[item_id])
	return int(ITEM_VALUE.get(item_id, 0))


## What he pays for ONE plain, whole `item_id` (a Lv1 weapon, a single bandage, a single round). 0 = not for sale.
func get_sell_price(item_id: String) -> int:
	var d = ItemData.get_item(item_id)
	if d.get("is_key", false) or d.get("is_money", false):
		return 0  # not sellable
	if d.get("is_ammo", false):
		return SELL_ROUND_PRICE
	if d.get("is_junk", false):
		return SELL_JUNK_PRICE
	var value: int = item_shop_value(item_id)
	if value <= 0:
		return SELL_FALLBACK
	return maxi(int(round(value * SELL_FRACTION)), 5)


## What he pays for THIS item as it is: a stack pays for every unit; a weapon pays by its LEVEL and by what is left of it.
func sell_price_of(inst) -> int:
	if inst == null:
		return 0
	var each: int = get_sell_price(inst.item_id)
	if each <= 0:
		return 0
	var d: Dictionary = inst.get_data()
	if d.get("is_ammo", false) or d.get("is_medical", false):
		return each * maxi(1, inst.count)
	if WeaponUpgrades.can_upgrade(inst.item_id):
		var value: int = item_shop_value(inst.item_id)
		if value <= 0:
			return each
		var frac: float = clampf(SELL_FRACTION + SELL_FRACTION_PER_LEVEL * float(maxi(0, inst.level - 1)), SELL_FRACTION, SELL_FRACTION_CAP)
		var worn := 1.0
		var max_d: int = inst.get_max_durability()
		if max_d > 0:
			var left: float = 0.0 if inst.is_depleted else clampf(float(inst.current_durability) / float(max_d), 0.0, 1.0)
			worn = SELL_WORN_FLOOR + (1.0 - SELL_WORN_FLOOR) * left
		return maxi(int(round(float(value) * frac * worn)), 5)
	return each


## Why `slot` can't be sold right now ("" = it can). A loaded gun's rounds go back into the pack first, so they must fit
## (robustness rule 5: nothing the player owns is destroyed silently).
func sell_blocker(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= inventory.size():
		return "Nothing there."
	var inst = inventory[slot_index]
	if sell_price_of(inst) <= 0:
		return "He won't buy that."
	var rounds: int = inst.mag_count
	if rounds > 0:
		var room: int = (get_inventory_slots() - inventory.size() + 1) * MAX_AMMO_PER_SLOT
		for other in inventory:
			if other != inst and other.item_id == "016":
				room += MAX_AMMO_PER_SLOT - other.count
		if rounds > room:
			return "Unload it first - no room for its %d rounds." % rounds
	return ""


func sell_item(slot_index: int, floor_num: int) -> bool:
	if slot_index < 0 or slot_index >= inventory.size():
		return false
	if get_sales_remaining(floor_num) <= 0:
		return false
	if sell_blocker(slot_index) != "":
		return false
	var instance = inventory[slot_index]
	var price: int = sell_price_of(instance)
	var rounds: int = instance.mag_count
	inventory.remove_at(slot_index)
	if rounds > 0:
		add_to_inventory("016", rounds)
	if HUD.selected_slot == slot_index:
		HUD.selected_slot = -1
	elif HUD.selected_slot > slot_index:
		HUD.selected_slot -= 1
	if wallet_unlocked:
		wallet_balance += price
	else:
		add_to_inventory("033", price)
	var key = str(current_run) + ":" + str(floor_num)
	merchant_sales[key] = int(merchant_sales.get(key, 0)) + 1
	HUD.refresh_inventory()
	HUD.update_wallet()
	return true


# --- UPGRADES (docs/STORE_DESIGN.md step 6) -------------------------------
# Free pick-1-of-2 at each merchant visit; persist across all three runs.
# ARCHITECTURE: upgrades are modifier lists, NEVER direct writes to stats.
# Each stat's effective value = base * (product of mults) + (sum of adds),
# multiplicative first then additive, then a stat-specific clamp. Owned ids
# live in `active_upgrades` (cross-run persistence block).
#
# mods entries: {"<stat>": {"mult": x}} and/or {"<stat>": {"add": y}}.
# `w` = how OFTEN the merchant offers it (rarity weight); `d` = DESIRABILITY 1-5 (owner, round 6 — how
# much a player wants it: 5 = coveted). `d` only matters under perk luck (Fortune's Favour), which
# tilts every offer toward high-`d` perks (Progression.desire_weight). Every perk must carry both
# (progression_test checks); the readable table is docs/PERKS.md (generated — tools/perk_table).
# Drawbacks simply carry both a beneficial and a costly mod; legibility is
# absolute — the description states both halves.
const UPGRADE_POOL = {
	# ---- Stamina (weighted common — the bread-and-butter pick) ----
	# Round 54c (docs/STAMINA.md): the bar is 100 points that come back ONLY from rest and items, so a point is worth far more than it was - the max-stamina steps are smaller (+10 / +20 /
	# +35) and the regen perks only speed the RESERVE refill (the bottom of the bar, in the scavenge stance), so they are worth less. The reserve, the combat walk, the shove, the Ice
	# Packs and the fall each have a perk of their own now.
	"U_stam_s": {"name": "Second Wind", "desc": "+10 max stamina", "w": 6, "d": 2, "drawback": false, "mods": {"max_stamina": {"add": 10}}},
	"U_stam_m": {"name": "Marathoner", "desc": "+20 max stamina", "w": 4, "d": 3, "drawback": false, "mods": {"max_stamina": {"add": 20}}},
	"U_stam_l": {"name": "Iron Lungs", "desc": "+35 max stamina", "w": 2, "d": 4, "drawback": false, "mods": {"max_stamina": {"add": 35}}},
	"U_regen_s": {"name": "Quick Recovery", "desc": "Your reserve refills 25% faster", "w": 5, "d": 1, "drawback": false, "mods": {"stamina_regen": {"mult": 1.25}}},
	"U_regen_m": {"name": "Deep Breaths", "desc": "Your reserve refills 50% faster", "w": 3, "d": 2, "drawback": false, "mods": {"stamina_regen": {"mult": 1.5}}},
	"U_sprint_s": {"name": "Efficient Stride", "desc": "-20% sprint stamina cost", "w": 4, "d": 2, "drawback": false, "mods": {"sprint_drain": {"mult": 0.8}}},
	"U_sprint_m": {"name": "Featherfoot", "desc": "-35% sprint stamina cost", "w": 2, "d": 3, "drawback": false, "mods": {"sprint_drain": {"mult": 0.65}}},
	"U_reserve_s": {"name": "Steady Breath", "desc": "+8 reserve stamina (the part that refills by itself)", "w": 4, "d": 3, "drawback": false, "mods": {"reserve_line": {"add": 8}}},
	"U_reserve_m": {"name": "Deep Reserve", "desc": "+16 reserve stamina (the part that refills by itself)", "w": 2, "d": 4, "drawback": false, "mods": {"reserve_line": {"add": 16}}},
	"U_walk": {"name": "Easy Pace", "desc": "Walking in combat stance costs half the stamina", "w": 3, "d": 3, "drawback": false, "mods": {"walk_cost": {"mult": 0.5}}},
	"U_brace": {"name": "Brace", "desc": "Shoves cost 25% less stamina", "w": 3, "d": 3, "drawback": false, "mods": {"push_cost": {"mult": 0.75}}},
	"U_cold": {"name": "Cold Hands", "desc": "Ice Packs restore 50% more stamina", "w": 3, "d": 3, "drawback": false, "mods": {"ice_potency": {"mult": 1.5}}},
	# ---- Inventory (weighted more common per the doc) ----
	"U_slot": {"name": "Deep Pockets", "desc": "+1 inventory slot", "w": 7, "d": 5, "drawback": false, "mods": {"inventory_slots": {"add": 1}}},
	# ---- Movement ----
	"U_speed_s": {"name": "Fleet", "desc": "+10% move speed", "w": 4, "d": 3, "drawback": false, "mods": {"move_speed": {"mult": 1.10}}},
	"U_speed_m": {"name": "Sprinter's Legs", "desc": "+18% move speed", "w": 2, "d": 4, "drawback": false, "mods": {"move_speed": {"mult": 1.18}}},
	# ---- Melee ----
	"U_melee_s": {"name": "Strong Arm", "desc": "+1 melee damage", "w": 4, "d": 3, "drawback": false, "mods": {"melee_damage": {"add": 1}}},
	"U_melee_m": {"name": "Crushing Blows", "desc": "+2 melee damage", "w": 2, "d": 4, "drawback": false, "mods": {"melee_damage": {"add": 2}}},
	"U_push": {"name": "Bruiser", "desc": "+40% push force", "w": 3, "d": 2, "drawback": false, "mods": {"push_force": {"mult": 1.4}}},
	# ---- Guns ----
	"U_head_s": {"name": "Steady Aim", "desc": "+8% headshot chance", "w": 4, "d": 2, "drawback": false, "mods": {"headshot_bonus": {"add": 0.08}}},
	"U_head_m": {"name": "Marksman", "desc": "+15% headshot chance", "w": 2, "d": 4, "drawback": false, "mods": {"headshot_bonus": {"add": 0.15}}},
	"U_acc": {"name": "Trigger Discipline", "desc": "+12% hit (body) chance", "w": 3, "d": 3, "drawback": false, "mods": {"body_bonus": {"add": 0.12}}},
	"U_mag_s": {"name": "Extended Mag", "desc": "+6 magazine capacity", "w": 3, "d": 2, "drawback": false, "mods": {"mag_capacity": {"add": 6}}},
	"U_mag_m": {"name": "Drum Mag", "desc": "+12 magazine capacity", "w": 1, "d": 3, "drawback": false, "mods": {"mag_capacity": {"add": 12}}},
	# ---- Utility ----
	"U_listen": {"name": "Keen Ear", "desc": "-30% listen time", "w": 3, "d": 2, "drawback": false, "mods": {"listen_speed": {"mult": 0.7}}},
	"U_heal": {"name": "Field Medic", "desc": "Healing items restore +1 state", "w": 3, "d": 4, "drawback": false, "mods": {"heal_bonus": {"add": 1}}},
	"U_soft": {"name": "Soft Landing", "desc": "A fall (a balcony jump, the banister) hurts one state less", "w": 3, "d": 4, "drawback": false, "mods": {"fall_ease": {"add": 1}}},
	"U_scav_s": {"name": "Scavenger", "desc": "+8% scavenge find rate", "w": 4, "d": 3, "drawback": false, "mods": {"scavenge_bonus": {"add": 0.08}}},
	"U_scav_m": {"name": "Sticky Fingers", "desc": "+15% scavenge find rate", "w": 2, "d": 4, "drawback": false, "mods": {"scavenge_bonus": {"add": 0.15}}},
	"U_quiet_s": {"name": "Soft Soles", "desc": "-20% movement noise", "w": 4, "d": 2, "drawback": false, "mods": {"noise_mult": {"mult": 0.8}}},
	"U_quiet_m": {"name": "Ghost", "desc": "-40% movement noise", "w": 2, "d": 4, "drawback": false, "mods": {"noise_mult": {"mult": 0.6}}},
	"U_tinker": {"name": "Tinkerer", "desc": "Dismantling at a workbench yields 1.6x the scrap", "w": 3, "d": 4, "drawback": false, "mods": {"salvage_yield": {"mult": 1.6}}},
	"U_nightvision": {"name": "Night Eyes", "desc": "See much further in the dark (matters most at night)", "w": 3, "d": 4, "drawback": false, "mods": {"night_vision": {"add": 1.0}}},
	# The META perk (owner, round 6): the offers you meet lean toward the perks worth keeping (their
	# `d` desirability) — merchant pairs, run boons and the end-of-game Valour offer alike.
	"U_fortune": {"name": "Fortune's Favour", "desc": "Offers lean toward the perks worth keeping", "w": 1, "d": 4, "drawback": false, "mods": {"perk_luck": {"add": 1.0}}},
	# ---- Drawbacks (rarer; both halves stated — legibility is absolute) ----
	"U_db_slotstam": {"name": "Pack Mule", "desc": "+1 inventory slot, but -25% max stamina", "w": 1, "d": 4, "drawback": true, "mods": {"inventory_slots": {"add": 1}, "max_stamina": {"mult": 0.75}}},
	"U_db_glass": {"name": "Glass Cannon", "desc": "+2 melee damage, but -30% max stamina", "w": 2, "d": 2, "drawback": true, "mods": {"melee_damage": {"add": 2}, "max_stamina": {"mult": 0.7}}},
	"U_db_speedquiet": {"name": "Reckless Dash", "desc": "+20% move speed, but +40% movement noise", "w": 2, "d": 2, "drawback": true, "mods": {"move_speed": {"mult": 1.2}, "noise_mult": {"mult": 1.4}}},
	"U_db_headslow": {"name": "Aim Down", "desc": "+18% headshot chance, but -20% move speed", "w": 2, "d": 1, "drawback": true, "mods": {"headshot_bonus": {"add": 0.18}, "move_speed": {"mult": 0.8}}},
	"U_db_quietweak": {"name": "Careful Steps", "desc": "-40% movement noise, but -1 melee damage", "w": 2, "d": 1, "drawback": true, "mods": {"noise_mult": {"mult": 0.6}, "melee_damage": {"add": -1}}},
	"U_db_scavloud": {"name": "Rummager", "desc": "+15% scavenge rate, but +30% movement noise", "w": 2, "d": 2, "drawback": true, "mods": {"scavenge_bonus": {"add": 0.15}, "noise_mult": {"mult": 1.3}}},
	"U_db_magstam": {"name": "Loadbearer", "desc": "+12 magazine capacity, but -20% max stamina", "w": 1, "d": 2, "drawback": true, "mods": {"mag_capacity": {"add": 12}, "max_stamina": {"mult": 0.8}}},
	# The id keeps its old name (saves and kept perks name it); the perk is new (round 54c): once the bar is in the reserve a run costs NOTHING for 10 s, then it wears off for 60 s.
	"U_db_regenslow": {"name": "Adrenaline Junkie", "desc": "Running in the reserve is free for 10 s (then 60 s to recover), but -15% move speed", "w": 2, "d": 3, "drawback": true, "mods": {"adrenaline": {"add": 1.0}, "move_speed": {"mult": 0.85}}},
}

# Per-visit upgrade offer state (seeded pairs; resolution persists per visit).
var upgrade_offers: Dictionary = {}  # "run:floor" -> {"offer": [id,id,id], "resolved": bool}


# ============================================================
# CHARACTER TRAITS — each run's character plays differently
# ============================================================
# The run's character (current_character()) is ANOTHER MODIFIER SOURCE in the same fold as
# upgrades — `mods` use the exact UPGRADE_POOL shape, so every stat getter picks them up and
# upgrades STACK on top (never direct writes). `flags` are qualitative skills a getter can't
# express (e.g. exact hearing). `perks` / `flaws` are the player-facing lines the journal shows —
# keep them in step with `mods` (legibility is absolute, same rule as drawback upgrades).
# Balance: every character has a clear identity; three trade a strength for a real weakness,
# the Tenant is the steady all-rounder with modest perks and none.
const CHARACTER_TRAITS := {
	"blond_man": {   # The Tenant — all-rounder, the brawler's stamina: cheap shoves (about two more from a bar) and cheap swings, one emergency shove like everyone
		"tagline": "Steady all-rounder. Shoves and swings for longer.",
		"perks": ["Shoves cost a quarter less stamina", "Melee swings cost 15% less stamina"],
		"flaws": [],
		"mods": {"push_cost": {"mult": 0.75}, "melee_cost": {"mult": 0.85}},
		"flags": [],
	},
	"blond_woman": {  # The Neighbour — endurance + quiet, but not quick: a deeper reserve (two emergency shoves), cheaper running
		"tagline": "Endures and moves quietly — but she's no sprinter.",
		"perks": ["Sprinting drains 20% less stamina", "A deeper emergency reserve: nearly twice the size", "Moves 15% quieter"],
		"flaws": ["Sprints 12% slower"],
		"mods": {"sprint_drain": {"mult": 0.80}, "reserve_line": {"add": 16.0},
			"noise_mult": {"mult": 0.85}, "sprint_speed": {"mult": 0.88}},
		"flags": [],
	},
	"bald_man": {     # The Super — knows every pipe and floorboard; the building doesn't like him: swings cheaply, shoves dear
		"tagline": "Knows this building by sound. It knows him too.",
		"perks": ["Hears the EXACT number of enemies behind doors and down the stairs",
			"Listens 25% faster", "Melee swings cost 30% less stamina"],
		"flaws": ["Unlucky: about 20% more enemies on each floor", "Shoves cost about 12% more stamina"],
		"mods": {"listen_speed": {"mult": 0.75}, "melee_cost": {"mult": 0.70}, "push_cost": {"mult": 1.125},
			"enemy_count": {"mult": 1.20}},
		"flags": ["exact_hearing"],
	},
	"dark_woman": {   # The Nurse — lucky hands, shaky aim, steady breath: a run costs her a third less
		"tagline": "Lucky hands, shaky aim.",
		"perks": ["Running costs a third less stamina", "Scavenge spots hold something 8% more often", "Rare finds are likelier, junk rarer"],
		"flaws": ["15% lower chance to hit with a gun"],
		"mods": {"sprint_drain": {"mult": 2.0 / 3.0}, "scavenge_bonus": {"add": 0.08}, "loot_luck": {"add": 1.0},
			"body_bonus": {"add": -0.15}},
		"flags": [],
	},
}


func character_traits(cid: String = "") -> Dictionary:
	return CHARACTER_TRAITS.get(cid if cid != "" else current_character(), {})


func has_trait_flag(flag: String) -> bool:
	if flag in character_traits().get("flags", []):
		return true
	for id in quest_upgrades:                              # (quest 006 teaches the Super's ear)
		if flag in Quests.UPGRADES.get(id, {}).get("flags", []):
			return true
	return false


func _stat_mods_sources() -> Array:
	# Every modifier source in the fold: owned upgrades + the run's character traits.
	var out: Array = []
	for id in active_upgrades:                             # tier 1: everything the merchant gave (upgrades and the former boons alike)
		out.append(Progression.perk_info(id).get("mods", {}))
	out.append(character_traits().get("mods", {}))
	for id in permanent_perks:                             # tier 3: the profile's permanent perks
		out.append(Progression.perk_info(id).get("mods", {}))
	for id in quest_upgrades:                              # earned from a quest (scripts/quests.gd)
		out.append(Quests.UPGRADES.get(id, {}).get("mods", {}))
	if QuestBaby.carrying():                               # (quest 003: half the bar while the baby is on you)
		out.append(QuestBaby.MOD)
	return out


func _upgrade_stat_mult(stat: String) -> float:
	# (Name kept for its many callers — it now folds upgrades AND character traits.)
	var m = 1.0
	for mods in _stat_mods_sources():
		var mod = mods.get(stat, {})
		if mod.has("mult"):
			m *= float(mod["mult"])
	return m


func _upgrade_stat_add(stat: String) -> float:
	var a = 0.0
	for mods in _stat_mods_sources():
		var mod = mods.get(stat, {})
		if mod.has("add"):
			a += float(mod["add"])
	return a


func _apply_stat(stat: String, base: float) -> float:
	# Documented order: multiplicative first, then additive.
	return base * _upgrade_stat_mult(stat) + _upgrade_stat_add(stat)


func get_max_stamina() -> float:
	# The bar always has room for the reserve AND one shove above it, whatever drawbacks stack on it (Pack Mule, Glass Cannon and Loadbearer together would otherwise leave a bar
	# the reserve alone filled). It was `max(…, 20.0)` before round 54c.
	var m: float = maxf(_apply_stat("max_stamina", StaminaRules.BAR), get_reserve_line() + push_cost())
	return m * OVERLOAD_STAMINA_MULT if is_overloaded() else m


## Carrying more than one item with no backpack.
func is_overloaded() -> bool:
	return not has_backpack and inventory.size() > FREE_CARRY


var _overloaded_last: bool = false


## Keep stamina in step with the load: called after every inventory change (HUD.refresh_inventory) and each
## physics frame by the player, so it can never be missed. Becoming overloaded cuts stamina down to the halved
## maximum at once; putting the load down (or taking a pack) gives the bar its SIZE back and nothing else - round 54c: it used to send
## stamina straight back up to FULL, a free refill for anyone who dropped a bag, now that the bar only refills by rest and items.
func sync_overload() -> void:
	var now: bool = is_overloaded()
	if now == _overloaded_last:
		return
	_overloaded_last = now
	if now:
		stamina = minf(stamina, get_max_stamina())
		HUD.show_feedback("Overloaded - your stamina is halved. Put something down, or find a bag.")
	else:
		HUD.show_feedback("Lighter - you can breathe again.")
	HUD.update_stamina(stamina, get_max_stamina())

func get_inventory_slots() -> int:
	if not has_backpack:
		return POCKET_SLOTS
	return int(clamp(MAX_INVENTORY_SLOTS + _upgrade_stat_add("inventory_slots"), 1, SLOT_CAP))

## Pockets full and a backpack somewhere to be found? (The tutorial's "overloaded" beat.)
func pockets_full() -> bool:
	return not has_backpack and inventory.size() >= POCKET_SLOTS


## The character takes up the backpack: the slots open out to the full bag and the pack UI wakes.
func take_backpack() -> void:
	if has_backpack:
		return
	has_backpack = true
	backpack_found = true                   # …and it stays found: the next characters start with it equipped
	HUD.refresh_inventory()
	HUD.update_backpack_state()


## Tearing a barricade off with bare hands (door.gd) stops the reserve refilling while it lasts. A moment, not a switch: whatever ends the work, the refill is back by itself.
var _refill_hold_msec: int = -100000


func hold_refill() -> void:
	_refill_hold_msec = Time.get_ticks_msec()


func refill_held() -> bool:
	return Time.get_ticks_msec() - _refill_hold_msec < 150


func get_stamina_regen_mult() -> float: return _upgrade_stat_mult("stamina_regen")      # (round 54c: it speeds up the RESERVE refill - the only refill there is)
func get_sprint_drain_mult() -> float: return _upgrade_stat_mult("sprint_drain")        # (the RUN's cost only: a combat walk has its own, `walk_cost`)


## THE STAMINA NUMBERS (docs/STAMINA.md): every figure is a dial in `StaminaRules`; a character's trait or an upgrade folds on top through the ordinary stat fold (base x mults + adds).
## The reserve line: where the emergency section of the bar ends (Vivianne +16, Steady Breath +8, Deep Reserve +16) - at most half the bar, however they stack (StaminaRules.RESERVE_MAX).
func get_reserve_line() -> float:
	return StaminaRules.clamp_line(_apply_stat("reserve_line", StaminaRules.RESERVE_LINE))


## At or under the reserve line right now?
func stamina_in_reserve() -> bool:
	return StaminaRules.in_reserve(stamina, get_reserve_line())


## What a shove costs (and the dive roll): the Tenant 12, the Super 18, everyone else 16; Brace takes a quarter off.
func push_cost() -> float:
	return StaminaRules.PUSH_COST * _upgrade_stat_mult("push_cost")


## What one swing of this weapon type costs, before the workbench's own perk (the player multiplies that in: it needs the item). The Tenant -15 %, the Super -30 %.
func swing_cost(weapon_type: String) -> float:
	return StaminaRules.swing_base(weapon_type) * get_melee_cost_mult()


## Stamina a second while running (the Neighbour 2.4, the Nurse 2) and while walking at the combat pace (Easy Pace halves it).
func get_run_drain() -> float:
	return StaminaRules.RUN_DRAIN * get_sprint_drain_mult()


func get_walk_drain() -> float:
	return StaminaRules.WALK_DRAIN * _upgrade_stat_mult("walk_cost")


## The reserve refill, points a second (scavenge stance only; Quick Recovery and kin speed it up).
func get_refill_rate() -> float:
	return StaminaRules.REFILL_RATE * get_stamina_regen_mult()


## Seconds on the floor after running out of breath.
func get_collapse_time() -> float:
	return StaminaRules.COLLAPSE_TIME * _upgrade_stat_mult("collapse_time")


## What one use of an Ice Pack restores (Cold Hands: half as much again).
func get_ice_points() -> float:
	return StaminaRules.ICE_PACK_POINTS * _upgrade_stat_mult("ice_potency")


## ADRENALINE (the Adrenaline Junkie upgrade; docs/STAMINA.md): a run that starts - or runs on - in the reserve costs nothing for SURGE_TIME seconds, then it wears off and needs SURGE_COOLDOWN
## before it can begin again. The clock runs here (the player ticks it every physics frame, whatever else it is doing); the bar reads `surge_left` to glow and flicker.
func has_adrenaline() -> bool:
	return _upgrade_stat_add("adrenaline") > 0.0


func tick_surge(delta: float) -> void:
	if surge_left <= 0.0 and surge_cooldown <= 0.0:
		return
	var step: Array = StaminaRules.surge_step(surge_left, surge_cooldown, delta)
	surge_left = float(step[0])
	surge_cooldown = float(step[1])


## A run is under way (the player says so): start a surge if one may start. True when it did.
func try_start_surge() -> bool:
	if not has_adrenaline() or not StaminaRules.can_start_surge(surge_left, surge_cooldown, stamina, get_reserve_line()):
		return false
	surge_left = StaminaRules.SURGE_TIME
	return true


## Is running free right now? (A surge is on and the bar is in the reserve: climb back over the line and the run costs again, though the surge keeps counting down.)
func run_is_free() -> bool:
	return StaminaRules.free_run(surge_left, stamina, get_reserve_line())


func reset_surge() -> void:
	surge_left = 0.0
	surge_cooldown = 0.0


## LAST GASP (the run boon): the first collapse after each rest does not happen - the character stays on their feet on one point. Spent here; a rest (or a new run) arms it again.
func has_last_gasp() -> bool:
	return _upgrade_stat_add("last_gasp") > 0.0


func take_last_gasp() -> bool:
	if not last_gasp_armed or not has_last_gasp():
		return false
	last_gasp_armed = false
	return true


## SOFT LANDING: the injury a drop (the banister, a balcony jump or slip) deals after the upgrade takes its states off - never under zero.
func get_fall_ease() -> int:
	return maxi(0, int(_upgrade_stat_add("fall_ease")))


func fall_injury(raw: int) -> int:
	return maxi(0, raw - get_fall_ease())


## May `cost` be paid right now without reaching zero? (God mode pays nothing and is never refused.)
func can_pay_stamina(cost: float) -> bool:
	return god_mode or StaminaRules.can_pay(stamina, cost)
func get_move_speed_mult() -> float: return _upgrade_stat_mult("move_speed")
func get_melee_damage_bonus() -> int: return int(_upgrade_stat_add("melee_damage"))
func get_push_mult() -> float: return _upgrade_stat_mult("push_force")
func get_headshot_bonus() -> float: return _upgrade_stat_add("headshot_bonus")
func get_body_bonus() -> float: return _upgrade_stat_add("body_bonus")
func get_gun_mag_bonus() -> int: return int(_upgrade_stat_add("mag_capacity"))
func get_listen_speed_mult() -> float: return _upgrade_stat_mult("listen_speed")
func get_heal_bonus() -> int: return int(_upgrade_stat_add("heal_bonus"))
func get_scavenge_bonus() -> float: return _upgrade_stat_add("scavenge_bonus")
func get_noise_mult() -> float: return _upgrade_stat_mult("noise_mult")
func get_melee_cost_mult() -> float: return _upgrade_stat_mult("melee_cost")
func get_sprint_speed_mult() -> float: return _upgrade_stat_mult("sprint_speed")
func get_enemy_count_mult() -> float: return _upgrade_stat_mult("enemy_count")
func get_loot_luck() -> float: return _upgrade_stat_add("loot_luck")
func get_salvage_yield_mult() -> float: return _upgrade_stat_mult("salvage_yield")
func get_perk_luck() -> float: return maxf(0.0, _upgrade_stat_add("perk_luck"))


## THE MERCHANT'S OFFER (owner round 48i: "upgrades and boons are the same thing to a player… offer three options with only one selectable"):
## ONE offer of `Progression.MERCHANT_OFFER` (3) distinct perks from the merged pool — the merchant's upgrades (weight `w`) and the
## former run boons (`Progression.BOON_WEIGHT`) — none already owned or kept for good. Whatever is picked is kept for the whole arc.
## Seeded per (playthrough, run, floor) so a reload can't re-roll it; fewer than three left → the offer is that many; none → empty.
func get_upgrade_offer(floor_num: int) -> Array:
	var key = str(current_run) + ":" + str(floor_num)
	if upgrade_offers.has(key):
		var held: Dictionary = upgrade_offers[key]
		return held.get("offer", held.get("pair", []))             # "pair" = a save from before the offer grew to three
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "upgrade" + str(floor_num) + str(current_run))
	var candidates: Array = []
	for id in Progression.offer_pool():
		if not (id in active_upgrades or id in permanent_perks):   # a permanent perk is always on
			candidates.append(id)
	var luck := get_perk_luck()
	var offer: Array = []
	if luck > 0.0:
		# Fortune's Favour: the same rarity weights, tilted toward desirable perks.
		offer = Progression.weighted_draw(rng, candidates, Progression.MERCHANT_OFFER, luck, Progression.offer_weight)
	else:
		var pool: Array = []
		for id in candidates:
			for i in range(Progression.offer_weight(id)):
				pool.append(id)
		while offer.size() < Progression.MERCHANT_OFFER and not pool.is_empty():
			var pick = pool[rng.randi() % pool.size()]
			offer.append(pick)
			pool = pool.filter(func(x): return x != pick)         # no dup in the same offer
	upgrade_offers[key] = {"offer": offer, "resolved": false}
	return offer


func is_upgrade_offer_resolved(floor_num: int) -> bool:
	var key = str(current_run) + ":" + str(floor_num)
	return upgrade_offers.get(key, {}).get("resolved", false)


func resolve_upgrade_offer(floor_num: int, chosen_id: String) -> void:
	var key = str(current_run) + ":" + str(floor_num)
	if not upgrade_offers.has(key):
		get_upgrade_offer(floor_num)
	upgrade_offers[key]["resolved"] = true
	if chosen_id != "" and chosen_id not in active_upgrades:
		var bar_before: float = get_max_stamina()
		active_upgrades.append(chosen_id)
		note_perk_acquired(chosen_id)
		# A bigger bar comes with the points it adds (a perk that says "+30" hands you 30, not an empty 30: stamina only refills by rest and items now); a smaller bar cuts
		# whatever stood above it.
		stamina = clampf(stamina + maxf(get_max_stamina() - bar_before, 0.0), 0.0, get_max_stamina())


func emit_noise(pos: Vector2, radius: float, duration: float = 1.0, cross_floor: bool = true) -> void:
	# Central noise event: every living zombie within the radius is alerted
	# (their detection range opens up for the duration — see alert_to_noise).
	# A loud enough noise near a stairwell also carries to the adjacent floors — but only the PLAYER's noise does:
	# `cross_floor` is false for a survivor's shot or a hider's scream (docs/NPC_AI.md), which the floor hears and
	# the neighbouring floors do not.
	if cross_floor:
		note_cross_floor_pull(pos, radius)
	var tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for z in tree.get_nodes_in_group("zombie"):
		if not z.is_dead and z.has_method("alert_to_noise"):
			if z.global_position.distance_to(pos) <= radius:
				z.alert_to_noise(duration, pos)      # WHERE the noise was — not where the player is (EnemyMind)
				# Loud enough (running / forcing a door / gunfire) also snaps a
				# can-distracted zombie back onto the player; quiet gaits don't.
				if radius >= NOISE_BREAKS_DISTRACTION and z.has_method("break_distraction"):
					z.break_distraction()


func emit_distraction(pos: Vector2, radius: float = 700.0, duration: float = 6.0) -> void:
	# A thrown can (docs/GAME_DESIGN_DOC + QUEST/design): a loud landing that
	# OVERRIDES all standard-zombie aggro — every non-boss in earshot turns
	# and walks to the sound, staying fixated for `duration` (the can's life).
	# Bosses (big zombies) ignore it entirely.
	var tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for z in tree.get_nodes_in_group("zombie"):
		if z.is_dead:
			continue
		if z.is_in_group("big_zombie"):
			continue
		if z.has_method("be_distracted") and z.global_position.distance_to(pos) <= radius:
			z.be_distracted(pos, duration)


# --- Listen reads (press R at a door / down-stairwell) ---
# Reports are TRUE: they come from the same seeds that spawn the enemies,
# minus anything already killed there. Categories are a fixed vocabulary so
# players learn exactly what each line means.

func _listen_category(count: int, has_big: bool) -> String:
	if has_big:
		return "big"
	if count <= 0:
		return "none"
	elif count == 1:
		return "one"
	elif count <= 3:
		return "few"
	return "many"


const LISTEN_LINES_APARTMENT = {
	"none": "...Silent. Nothing moving in there.",
	"one": "Something's shuffling in there. Just one, I think.",
	"few": "More than one... two, maybe three.",
	"many": "It's crawling in there. Too many.",
	"big": "Something big is moving in there... and it's not alone.",
}
# What a breach room's leader sounds like through the door.
const BREACH_LISTEN_LINES = {
	"big": "Something big is moving in there... and it's not alone.",
	"crawlers": "Scratching. On the walls... on the ceiling. Lots of them.",
	"longarm": "Something scraping along the walls in there. Something long.",
	"spitter": "Wet coughing... spitting. And more of them behind it.",
}
const LISTEN_LINES_BELOW = {
	"none": "Nothing moving down there.",
	"one": "Something's moving below. Just one, I think.",
	"few": "A few of them below. I can hear them pacing.",
	"many": "The floor below is crawling with them.",
	"big": "Something heavy is dragging around down there.",
}


# NEIGHBOURS' EVENTS heard through a door (owner playtest: "I pressed R on a room, the prompt said silent inside, but when I went in an NPC was being attacked by two enemies").
# The ordinary count is the flat's own dead; the people in it — a rescue under way, a hider holding their breath, a quest's couple — are not in it, so the report
# said "silent" over a room with a survivor and three of the dead walking at them. (The player's inner voice; placeholders until the owner writes them.)
const LISTEN_LINES_EVENT = {
	"rescue": "Someone's screaming in there. Begging. And the things are on them.",
	"rescue_clear": "Someone sobbing in there, quietly. Still alive.",
	"hider": "Someone in there, holding their breath. Trying not to be heard.",
}


## Does this flat's room lay the ORDINARY roll of dead (`get_apartment_zombie_count`)? Mirrors room.gd's spawn chain: a quest's flat, a resident's, a
## flat with a rescue under way, a safe room you earned, a burning or burnt one all lay their own people / dead (or none) instead (the tutorial's flats keep the roll, as before). The
## listen report used to read the raw roll, so Ethel's flat — which holds no ordinary dead at all — answered "three in there".
func flat_lays_ordinary_dead(apt_id: String) -> bool:
	var f := _apartment_floor(apt_id)
	var col := int(apt_id.substr(apt_id.length() - 2))
	if apartment_fire_stage(f, col) in [FIRE_CHARRED, FIRE_BLAZE]:
		return false
	if Quests.is_quest_flat(apt_id) or not resident_for(apt_id).is_empty():
		return false
	var rec: Dictionary = SurvivorPlan.hider_for(apt_id)
	if not rec.is_empty() and SurvivorPlan.rescue_status(rec) == "open" and not bool(rec.get("dead", false)):
		return false
	return not haven_flat(apt_id)


## {kind: "" | "rescue" | "hider" | "quest", dead: the dead that event holds (not in the ordinary count), line: what it sounds like ("" = nothing to say)}.
func listen_event_for_apartment(apt_id: String) -> Dictionary:
	var out := {"kind": "", "dead": 0, "line": ""}
	var qs: Dictionary = Quests.listen_state(apt_id)
	if int(qs["people"]) > 0 or int(qs["dead"]) > 0:
		out["kind"] = "quest"
		out["dead"] = int(qs["dead"])
		out["line"] = str(qs["line"])
		return out
	var rec: Dictionary = SurvivorPlan.hider_for(apt_id)
	if rec.is_empty() or bool(rec.get("dead", false)):
		return out
	match SurvivorPlan.rescue_status(rec):
		"open":
			out["kind"] = "rescue"
			out["dead"] = SurvivorPlan.rescue_remaining(rec)
			out["line"] = LISTEN_LINES_EVENT["rescue"] if int(out["dead"]) > 0 else LISTEN_LINES_EVENT["rescue_clear"]
		"lost":
			pass                                  # a body now — nothing left to hear
		_:
			out["kind"] = "hider"
			out["line"] = LISTEN_LINES_EVENT["hider"]
	return out


const _COUNT_WORDS := ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]


func _count_word(n: int) -> String:
	return _COUNT_WORDS[n] if n >= 0 and n < _COUNT_WORDS.size() else str(n)


func _exact_listen_line(count: int, where: String) -> String:
	# The Super's EXACT hearing: the report is already TRUE (same seed as the spawner, minus the
	# killed) — he just says the number instead of a vague category.
	if where == "below":
		if count <= 0:
			return "Nothing moving down there. Not a thing."
		return "%s on the floor below. I can hear every one of them." % _count_word(count)
	if count <= 0:
		return "...Silent. Nothing in there — I'm sure of it."
	return "%s in there. I can count every step." % _count_word(count)


func get_listen_report_for_apartment(apt_id: String) -> Dictionary:
	# Someone holed up in there (a resident — they keep the dead out, so no zombies): a voice, not a count.
	if not resident_for(apt_id).is_empty():
		var alive := has_live_resident(apt_id)
		return {
			"count": 0, "has_big": false, "category": _listen_category(0, false),
			"line": resident_listen_line(apt_id) if alive else LISTEN_LINES_APARTMENT[_listen_category(0, false)],
			"nearness": get_listen_nearness("apartment", apt_id),
			"resident": resident_for(apt_id).get("temper", "") if alive else "",
		}
	var breached := get_door_state(apt_id) == DoorState.BREACHED
	var qb: Dictionary = QuestBreach.listen(apt_id) if breached else {}
	if not qb.is_empty():                              # quest 006: the neighbour in there is what you hear
		var said: String = str(qb["line"])
		if has_trait_flag("exact_hearing") and int(qb["dead"]) > 0:
			said = _exact_listen_line(int(qb["dead"]), "apartment") + " " + said
		return {"count": int(qb["dead"]), "has_big": bool(qb["big"]), "category": _listen_category(int(qb["dead"]), bool(qb["big"])), "line": said,
			"nearness": get_listen_nearness("apartment", apt_id), "event": "quest"}
	var has_big = breached
	var count: int
	if has_big:
		# Breach rooms are horde + leader by construction — read as many + big.
		count = 4
	else:
		count = (get_apartment_zombie_count(apt_id) if flat_lays_ordinary_dead(apt_id) else 0) + (0 if revenant_for(apt_id).is_empty() else 1)
	for key in killed_zombies:
		if str(key).begins_with("rescue:"):
			continue                                     # the dead a rescue sent at someone were never in the ordinary count (listen_event_for_apartment counts them while they are alive)
		var entry = killed_zombies[key]
		if entry.get("apartment_id", "") == apt_id and str(entry.get("scene", "")).contains("room"):
			count -= 1
			if entry.get("type", "") == "big":
				has_big = false
	if breached and killed_zombies.has(breach_leader_key(apt_id)):
		has_big = false                          # whatever led it is dead
	count = max(count, 0)
	var ev := listen_event_for_apartment(apt_id) if not breached else {"kind": "", "dead": 0, "line": ""}
	count += int(ev["dead"])                             # the dead a rescue / a quest holds are in there too
	var category = _listen_category(count, has_big)
	var line: String = LISTEN_LINES_APARTMENT[category]
	if str(ev["line"]) != "" and (int(ev["dead"]) > 0 or count == 0):
		line = str(ev["line"])                           # someone is in there — say so, rather than "silent" (or a bare count of the dead on them)
	if breached and has_big:
		line = BREACH_LISTEN_LINES.get(breach_leader(apt_id), line)
	# A breach room's count is a stand-in (horde + boss by construction), so even exact hearing
	# keeps the "something big" read there rather than state a number it can't know.
	if has_trait_flag("exact_hearing") and not has_big:
		if str(ev["line"]) != "" and count == 0:
			line = str(ev["line"])                       # (nothing of the dead to count — just the person)
		else:
			line = _exact_listen_line(count, "apartment")
			if str(ev["line"]) != "":
				line += " " + str(ev["line"])            # (the Super counts them AND hears the person)
	return {
		"count": count,
		"has_big": has_big,
		"category": category,
		"line": line,
		"near_line": flat_near_line(apt_id, count),   # its own key, like fire_line: the count line above is a fixed table other code matches
		"nearness": get_listen_nearness("apartment", apt_id),
		"event": str(ev["kind"]),
	}


func get_listen_report_for_floor_below() -> Dictionary:
	var below = current_floor - 1
	if below < 1:
		return {"count": 0, "has_big": false, "category": "none",
			"line": "...The lobby. Almost out.", "nearness": 0.5}
	var count = get_floor_zombie_count(below)
	for key in killed_zombies:
		var entry = killed_zombies[key]
		if int(entry.get("floor", -1)) == below and str(entry.get("scene", "")).contains("building_floors"):
			count -= 1
	count = max(count, 0)
	var category = _listen_category(count, false)
	var line: String = LISTEN_LINES_BELOW[category]
	if has_trait_flag("exact_hearing"):
		line = _exact_listen_line(count, "below")
	return {
		"count": count,
		"has_big": false,
		"category": category,
		"line": line,
		"fire_line": fire_warning_line(below),   # its own key: the count line above is a fixed table other code matches
		"nearness": get_listen_nearness("floor_below", str(below)),
	}


## How close to the way in the nearest thing REALLY is, 0..1 (1 = right behind the door): it drives the ping tempo, and `flat_near_line` puts it into words. (It was a random number until
## 2026-12-26; a playtest: "text that says whether an enemy sounds close also, that way it can give the player a little awareness of what might be on the other side".)
func get_listen_nearness(kind: String, id: String) -> float:
	var gap: float = flat_nearest_gap(id) if kind == "apartment" else _below_nearest_gap(int(id))
	return 0.0 if gap == INF else clampf(1.0 - (gap - LISTEN_AT_DOOR) / LISTEN_FAR, 0.0, 1.0)


const LISTEN_AT_DOOR := 110.0      # px from where the player will stand: within an arm's length or two of the door
const LISTEN_CLOSE := 240.0        # the first room
const LISTEN_FAR := 500.0          # px past the door at which the pings are at their slowest
# PLACEHOLDER lines, the owner's to word.
const LISTEN_NEAR_LINES := {"door": "Something's right behind the door.", "close": "It sounds close.", "close_many": "One of them sounds close.", "far": "Further in, though. Not by the door."}


## Px from where the player arrives by the door of flat `apt` to the nearest thing standing in it now; INF when there is none to place (an empty flat, or only a rescue's or a quest's own).
## The same seeds as `room.gd`'s spawner, the killed left out, one met before where it was left. One out on the balcony is out of earshot of the door.
func flat_nearest_gap(apt: String) -> float:
	var at_x: float = 140.0 if get_entrance_side(apt) == "left" else ModuleGeo.right_x(apartment_span(apt)) - 23.0       # (room.ARRIVAL_X_LEFT / _arrival_x_right: listen_noise_test holds them together)
	var f := _apartment_floor(apt)
	var best := INF
	var spots: Array = []                        # [key, x]
	var out_there := -1
	if get_door_state(apt) == DoorState.BREACHED:
		if not QuestBreach.listen(apt).is_empty():
			return INF
		for e in get_breached_room_enemies(apt, 150.0, flat_x_hi(apt), 321.0):
			spots.append(e["position"])
	elif flat_lays_ordinary_dead(apt):
		var count := get_apartment_zombie_count(apt)
		if count > 0:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(master_seed) + "aptpos" + apt)
			spots = get_zombie_positions(count, rng, 150.0, flat_x_hi(apt), 321.0)
			out_there = balcony_spawn_pick(apt, spots.size())
	for i in spots.size():
		var pos: Vector2 = spots[i]
		var key := str(f) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
		if killed_zombies.has(key):
			continue
		var x: float = pos.x
		if zombie_positions.has(key):
			if bool(zombie_positions[key].get("plane", false)):
				continue
			x = float(zombie_positions[key].get("x", x))
		elif i == out_there:
			continue
		best = minf(best, absf(x - at_x))
	var r := revenant_for(apt)
	if not r.is_empty() and not killed_zombies.has(revenant_key(apt)):
		best = minf(best, absf(float(zombie_positions.get(revenant_key(apt), r).get("x", 600.0)) - at_x))
	return best


## What that sounds like, "" when there is nothing to place. `count` = how many are heard in there.
func flat_near_line(apt: String, count: int) -> String:
	var gap := flat_nearest_gap(apt)
	if count <= 0 or gap == INF:
		return ""
	if gap <= LISTEN_AT_DOOR:
		return LISTEN_NEAR_LINES["door"]
	if gap <= LISTEN_CLOSE:
		return LISTEN_NEAR_LINES["close" if count == 1 else "close_many"]
	return LISTEN_NEAR_LINES["far"]


## The same for the floor below, from the foot of the stairs (`building_floors._spawn_zombies`' seed).
func _below_nearest_gap(floor_num: int) -> float:
	var count := get_floor_zombie_count(floor_num)
	var rng := RandomNumberGenerator.new()
	rng.seed = (master_seed ^ (floor_num * 2246822519) ^ (current_run * 40503)) & 0xFFFFFFFF
	var at_x: float = 148.0 if canonical_stair_arrival_side(floor_num) == "left" else 1202.0
	var best := INF
	for pos in get_zombie_positions(count, rng, 265.0, 1105.0, 388.0):
		var key := str(floor_num) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
		if not killed_zombies.has(key) and not followed_away.has(key):
			best = minf(best, absf(float(zombie_positions.get(key, {"x": pos.x}).get("x", pos.x)) - at_x))
	return best


func mark_shop_item_sold(floor_num: int, stock_index: int) -> void:
	var key = str(current_run) + ":" + str(floor_num)
	if not merchant_stock.has(key):
		return
	if stock_index < 0 or stock_index >= merchant_stock[key].size():
		return
	var entry = merchant_stock[key][stock_index]
	entry["sold"] = true
	if entry["band"] == "legendary":
		legendary_hold = {}
		legendary_just_purchased = true


func get_item_id_at(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= inventory.size():
		return ""
	return inventory[slot_index].item_id


func get_instance_at(slot_index: int) -> ItemInstance:
	if slot_index < 0 or slot_index >= inventory.size():
		return null
	return inventory[slot_index]


func dev_reset_tutorial() -> void:
	# DEV (F7): wipe the 3003 encounter's progress so the scripted tutorial
	# replays from scratch — clears the neighbour's killed/position record and
	# 3003's seeded/searched anchors so the three nodes re-seed fresh. Leaves
	# the rest of the run (inventory, wallet, upgrades) untouched.
	opener_seen = false
	tutorial_f29_weapon_granted = false
	killed_zombies.erase("3003:tutorial")
	killed_zombies.erase("30hall:tutorial")
	zombie_positions.erase("3003:tutorial")
	apartment_layouts.erase("3003")
	for k in anchor_items.keys():
		if String(k).begins_with("3003:"):
			anchor_items.erase(k)
	for k in searched_anchors.keys():
		if String(k).begins_with("3003:"):
			searched_anchors.erase(k)
	for k in opened_anchors.keys():
		if String(k).begins_with("3003:"):
			opened_anchors.erase(k)


func mark_anchor_searched(apartment_id: String, anchor_name: String) -> void:
	var key = apartment_id + ":" + anchor_name
	searched_anchors[key] = true
	SurvivorWord.note_searched(apartment_id, anchor_name)


func is_anchor_searched(apartment_id: String, anchor_name: String) -> bool:
	var key = apartment_id + ":" + anchor_name
	return searched_anchors.get(key, false)


## The player pressed interact on this node: its furniture opens now (open_furniture.gd), whether or not the search is finished.
func note_anchor_opened(apartment_id: String, anchor_name: String) -> void:
	opened_anchors[apartment_id + ":" + anchor_name] = true


## Open = pressed on, or searched (a node searched before this existed counts).
func is_anchor_opened(apartment_id: String, anchor_name: String) -> bool:
	var key = apartment_id + ":" + anchor_name
	return opened_anchors.get(key, false) or searched_anchors.get(key, false)


func _get_apartment_rng(apartment_id: String) -> RandomNumberGenerator:
	var apt_rng := RandomNumberGenerator.new()
	apt_rng.seed = hash(str(master_seed) + apartment_id)
	return apt_rng


func get_entrance_side(apartment_id: String) -> String:
	var apt_rng = _get_apartment_rng(apartment_id)
	return "left" if apt_rng.randi() % 2 == 0 else "right"


func get_apartment_layout(apartment_id: String) -> Array:
	if apartment_layouts.has(apartment_id):
		return apartment_layouts[apartment_id]
	var apt_rng = _get_apartment_rng(apartment_id)
	apt_rng.randi()
	var pool = ROOM_POOL.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j = apt_rng.randi() % (i + 1)
		var temp = pool[i]
		pool[i] = pool[j]
		pool[j] = temp
	var layout = [pool[0], pool[1], pool[2]]
	if _seeded_two_room(apartment_id):
		layout = _two_room_layout(pool, apt_rng)
	# Balcony column: force a balcony room (study/dining) at the seeded slot so it
	# stacks continuously down the building. Other slots keep their rolled types;
	# non-balcony apartments are untouched (identical to the old generation).
	var bal_slot = balcony_slot_in_apartment(apartment_id)
	if bal_slot >= 0 and not (layout[bal_slot] in BALCONY_ROOMS):
		var existing = -1
		for k in range(3):
			if layout[k] in BALCONY_ROOMS:
				existing = k
				break
		if existing >= 0:
			# A balcony room already rolled elsewhere — just swap it into the slot.
			var t = layout[bal_slot]
			layout[bal_slot] = layout[existing]
			layout[existing] = t
		else:
			# None rolled — drop in a seeded study/dining (still three distinct).
			layout[bal_slot] = BALCONY_ROOMS[apt_rng.randi() % BALCONY_ROOMS.size()]
	apartment_layouts[apartment_id] = layout
	return layout


# TWO-ROOM FLATS (owner round 49f: "I like the idea of two room apartments mixed among the three room seeds, so the building has more variety"). About three flats in ten have two rooms
# instead of three: a pure function of the GAME's seed (`fire_seed`: a rest re-rolls `master_seed`, and walls do not move while you sleep) and the flat's number (never of the run, so a flat is the same size all three runs). Never on Floor 30 (the tutorial's flats are fixed),
# never in a balcony column (a balcony pair stacks down the building and its slot is one of three), and never breached (the breach pack is laid out for a long flat: `_may_breach`).
const TWO_ROOM_CHANCE := 0.30


func _seeded_two_room(apartment_id: String) -> bool:
	if apartment_id == "" or _apartment_floor(apartment_id) >= 30:
		return false
	if is_balcony_column(_apartment_column(apartment_id)):
		return false
	if int(door_states.get(apartment_id, -1)) == DoorState.BREACHED:
		return false                       # (a rest re-rolls the rooms and may move the balcony column: a flat already broken into keeps its three)
	return float(posmod(hash(str(fire_seed()) + "aptspan" + apartment_id), 10000)) / 10000.0 < TWO_ROOM_CHANCE


## Two rooms from the shuffled pool — and a home has somewhere to sleep or sit: when neither a bedroom nor a living room was dealt, the second is one of them.
func _two_room_layout(pool: Array, rng: RandomNumberGenerator) -> Array:
	var l: Array = [pool[0], pool[1]]
	if not ("bedroom" in l or "living_room" in l):
		l[1] = ["bedroom", "living_room"][rng.randi() % 2]
	return l


## Where the dead's range ends on the right in a flat (room.gd `_x_hi`): 1030 for three rooms, 710 for two.
func flat_x_hi(apartment_id: String) -> float:
	return ModuleGeo.right_x(apartment_span(apartment_id)) - 43.0


## How many rooms (modules) a flat has: 3, or 2 for the two-room ones.
func apartment_span(apartment_id: String) -> int:
	if apartment_id == "":
		return 3
	return get_apartment_layout(apartment_id).size()


## Can this flat's door be breached? Floors 24 and below (BREACH_TOP_FLOOR) and only a three-room flat — the breach pack, its far-end placement and the nest story are laid out for the long one.
func _may_breach(apartment_id: String) -> bool:
	return _fits_breach(apartment_id) and not QuestBaby.keeps_whole(_apartment_floor(apartment_id)) and not QuestWalk.keeps_whole(_apartment_floor(apartment_id))


## The building's half of that rule. A door ALREADY broken in answers only to this: a quest that settles on its floor later stops new ones, it does not mend the old (round 86: a load did).
func _fits_breach(apartment_id: String) -> bool:
	return _apartment_floor(apartment_id) <= BREACH_TOP_FLOOR and apartment_span(apartment_id) >= 3


func _apartment_column(apartment_id: String) -> int:
	# Apartment ids are floor + "0" + column (e.g. "2603" -> column 3). Columns are
	# what stack vertically, so the balcony seed keys off the column alone.
	if apartment_id == "":
		return -1
	return int(apartment_id) % 10


func is_balcony_column(col: int) -> bool:
	if col < 0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "balconycol" + str(col))
	return rng.randf() < BALCONY_COLUMN_CHANCE


func balcony_slot_for_column(col: int) -> int:
	# Which interior slot (0-2) is the balcony for this column. Column-only seed =>
	# identical on every floor => the balcony stack lines up vertically.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "balconyslot" + str(col))
	return rng.randi() % 3


func _balcony_top_offset(col: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "balconytop" + str(col))
	return rng.randi() % BALCONY_PAIR_PERIOD


func _floor_is_balcony_top(floor_num: int, col: int) -> bool:
	# A descendable balcony: needs an apartment directly below (floor >= 2) and is
	# never on the tutorial floor (30). Tops sit every BALCONY_PAIR_PERIOD floors.
	if col < 0 or not is_balcony_column(col):
		return false
	if floor_num < 2 or floor_num >= 30:
		return false
	return (floor_num - _balcony_top_offset(col)) % BALCONY_PAIR_PERIOD == 0


func _floor_is_balcony_bottom(floor_num: int, col: int) -> bool:
	# The partner directly below a top — the landing, not itself descendable.
	return _floor_is_balcony_top(floor_num + 1, col)


func balcony_slot_in_apartment(apartment_id: String) -> int:
	# The balcony slot for this apartment (art shown on both halves of a pair), or
	# -1 if it has no balcony. Floor 30 never has balconies, so its layouts also
	# stay untouched by the balcony-conform in get_apartment_layout.
	var col := _apartment_column(apartment_id)
	if col < 0:
		return -1
	var floor_num := _apartment_floor(apartment_id)
	if floor_num == 30:
		return -1
	if _floor_is_balcony_top(floor_num, col) or _floor_is_balcony_bottom(floor_num, col):
		return balcony_slot_for_column(col)
	return -1


# Which of an apartment's seeded zombies starts OUT ON its balcony (index into the room's spawn
# positions), or -1. Deterministic per (apartment, run) so the live room, the BalconyPan backdrop
# and the balcony listen all agree. Only apartments that have a balcony.
const BALCONY_SPAWN_CHANCE := 0.4

func balcony_spawn_pick(apartment_id: String, count: int) -> int:
	if count <= 0 or balcony_slot_in_apartment(apartment_id) < 0:
		return -1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "balconyspawn" + apartment_id + str(current_run))
	if rng.randf() >= BALCONY_SPAWN_CHANCE:
		return -1
	return rng.randi() % count


# Is something standing out on this apartment's balcony right now? What a balcony listen from the
# floor above can pick out. Memory wins (a zombie that stepped up / down since); otherwise the seeded
# pick, if it's still alive. Burnt rooms and breaches hold nobody out there.
func apartment_balcony_occupied(apartment_id: String) -> bool:
	if balcony_slot_in_apartment(apartment_id) < 0:
		return false
	var f := _apartment_floor(apartment_id)
	var col := _apartment_column(apartment_id)
	if get_door_state(apartment_id) == DoorState.BREACHED or apartment_fire_stage(f, col) in [FIRE_BLAZE, FIRE_CHARRED]:
		return false
	var count := get_apartment_zombie_count(apartment_id)
	if count <= 0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "aptpos" + apartment_id)
	var positions: Array = get_zombie_positions(count, rng, 150.0, flat_x_hi(apartment_id), 321.0)
	var pick := balcony_spawn_pick(apartment_id, positions.size())
	for i in range(positions.size()):
		var pos: Vector2 = positions[i]
		var key := str(f) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
		if killed_zombies.has(key):
			continue
		if zombie_positions.has(key):
			if bool(zombie_positions[key].get("plane", false)):
				return true
		elif i == pick:
			return true
	return false


func is_balcony_slot(apartment_id: String, slot: int) -> bool:
	return balcony_slot_in_apartment(apartment_id) == slot


func apartment_window_side(apartment_id: String, slot: int) -> String:
	# Which wall a NON-balcony module's window sits on — "left" or "right". Seeded per
	# (apartment, slot) and NOT per run: a window is a physical feature of the room, so it
	# stays put across the three runs and every re-entry. The two positions exist so a future
	# module art pass can pick which side(s) carry a window (one / both / none) to vary the
	# room look; today each non-balcony module gets exactly one, at this seeded side.
	# Deterministic (docs/… seeding convention): hash(master_seed + purpose + apt + slot).
	var h := hash(str(master_seed) + "aptwindow" + apartment_id + ":" + str(slot))
	return "left" if (h % 2) == 0 else "right"


## Which wall the window of the module whose scene is `scene_path` is on, "left" / "right". A BAKED module keeps its window box bare on ONE side only (the
## 240 px frame has no room for both — `tools/art/pixlib.finish_module(window=)`, written to `assets/rooms/window_sides.json`), so the runtime window goes where the art
## left it; a scene the table does not know (a planned shell, a test fixture) falls back to the old seeded side. A planned room is asked with the BAKED module it
## would be as a story room (`Room.baked_scene_for`), so a flat's window does not change wall when it turns into a breach room in a later run.
const WINDOW_SIDES_PATH := "res://assets/rooms/window_sides.json"
var _window_sides: Dictionary = {}
var _window_sides_loaded: bool = false


## What the table says of a room's window: "L" / "R" (which wall), "L59" (and the column its middle hangs on, where that is not the usual one), "" for a scene it does not know.
func _baked_window(art_name: String) -> String:
	if not _window_sides_loaded:
		_window_sides_loaded = true
		if FileAccess.file_exists(WINDOW_SIDES_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(WINDOW_SIDES_PATH))
			if parsed is Dictionary:
				_window_sides = parsed
	return str(_window_sides.get(art_name, ""))


func baked_window_side(art_name: String) -> String:
	var w := _baked_window(art_name)
	return "" if w.begins_with("LR") else {"L": "left", "R": "right"}.get(w.left(1), "")


func window_side_of(scene_path: String, apartment_id: String, slot: int) -> String:
	var side := baked_window_side(scene_path.get_file().get_basename())
	return side if side != "" else apartment_window_side(apartment_id, slot)


## The column of the module (0 = its left edge) the middle of that window hangs on. A PAINTED room says so itself (`tools/art/pixlib.hang_window`, round 59): the usual place is right for the glass, but the
## frame round it is wider and sliced the edge off a cabinet, two mirrors, a cupboard and a television, so a room hangs its window the few pixels along that leave them whole.
func window_x_of(scene_path: String, apartment_id: String, slot: int) -> float:
	var at := _baked_window(scene_path.get_file().get_basename()).substr(1)
	if at.is_valid_int():
		return float(at)
	return ModuleGeo.WINDOW_INSET if window_side_of(scene_path, apartment_id, slot) == "left" else float(ModuleGeo.WIDTH) - ModuleGeo.WINDOW_INSET


func module_variant_index(apartment_id: String, slot: int, room_type: String, count: int) -> int:
	# Which ART VARIANT of a room type a module shows (room.MODULE_VARIANTS) — seeded per
	# (apartment, slot, type) and NOT per run: the furniture is a physical feature of the flat, so
	# it stays put across the three runs (the runs change its CONDITION — room._apply_run_art).
	# The live room and a balcony-pan backdrop of it agree because both ask here.
	if count <= 1:
		return 0
	var idx := _raw_module_variant_index(apartment_id, slot, room_type, count)
	# The living room that holds the GUN CABINET is only ever shown where a cabinet may be (gun_cabinet_slot: floors 24 and
	# down, one a floor — owner round 45); anywhere else the hash's pick of that variant becomes a different living room.
	if room_type == "living_room" and idx == _cabinet_variant_index() and idx >= 0 and gun_cabinet_slot(apartment_id) != slot:
		var h := hash(str(master_seed) + "modvariant_nocabinet" + apartment_id + ":" + str(slot))
		return (idx + 1 + absi(h) % (count - 1)) % count
	return idx


# The hash's own pick (what module_variant_index returned before the cabinet rule) — gun_cabinet_slot starts from it.
func _raw_module_variant_index(apartment_id: String, slot: int, room_type: String, count: int) -> int:
	if count <= 1:
		return 0
	var h := hash(str(master_seed) + "modvariant" + apartment_id + ":" + str(slot) + ":" + room_type)
	return absi(h) % count


func is_balcony_descendable(apartment_id: String, slot: int) -> bool:
	# Only the TOP of a pair descends; its partner below is a dead-end. This is what
	# makes descent one-and-done and never a stack.
	var col := _apartment_column(apartment_id)
	if col < 0 or balcony_slot_for_column(col) != slot:
		return false
	return _floor_is_balcony_top(_apartment_floor(apartment_id), col)


func stair_down_side(floor_num: int) -> String:
	# THE SINGLE SOURCE OF TRUTH for the building's stair geometry: which side of a
	# floor the DOWN staircase (to floor-1) is on. The UP staircase is the other side.
	#
	# This is a PURE FUNCTION OF THE FLOOR NUMBER — it does NOT depend on how you
	# arrived (stair / warp / balcony / elevator / door), on the building seed, or on
	# any mutable state. That is deliberate and load-bearing: the descent is a connected
	# zig-zag, so the staircase between floor N and N-1 is ONE physical thing, seen as
	# "down" from N and "up" from N-1. For that to hold, down_side must alternate every
	# floor (down_side(N) == up_side(N-1) == opposite(down_side(N-1))). Parity gives that
	# for free and can never drift. building_floors._apply_stair_visuals / _enable_stair_
	# triggers / the stair player-spawn all derive from THIS, so the floor's stairwells
	# are identical no matter how the player got there. Flip the parity here (one line)
	# if the whole building ever reads mirrored; nothing else encodes the side.
	return "right" if floor_num % 2 == 1 else "left"


func canonical_stair_arrival_side(floor_num: int) -> String:
	# Which side a normal STAIR descent lands you ON at this floor: the UP-stair side
	# (you came down the staircase from above, which at this floor is the way back up).
	# It is exactly the opposite of stair_down_side, kept as a named helper because
	# balcony drops / warps read "the side I arrive on". Derived, so it can never
	# disagree with stair_down_side.
	return "left" if stair_down_side(floor_num) == "right" else "right"


func _apartment_floor(apartment_id: String) -> int:
	# floor + "0" + column, e.g. "2603" -> floor 26 (int / 100).
	if apartment_id == "":
		return -1
	@warning_ignore("integer_division")   # "2603" -> 26: integer truncation is intended
	return int(apartment_id) / 100


func balcony_below(apartment_id: String) -> String:
	# The apartment directly below (same column, one floor down). Continuity means
	# it also has a balcony at the same slot. "" if there's no apartment below
	# (floor 1 sits over the lobby).
	var floor_num := _apartment_floor(apartment_id)
	var col := _apartment_column(apartment_id)
	if floor_num <= 1 or col < 0:
		return ""
	return str(floor_num - 1) + "0" + str(col)


func balcony_key(apartment_id: String, slot: int) -> String:
	return apartment_id + ":" + str(slot)


func is_balcony_roped(apartment_id: String, slot: int) -> bool:
	return roped_balconies.has(balcony_key(apartment_id, slot))


## A rope tied to the banister of a floor's down stairwell (stairwell.gd): kept with the balconies' ropes, so it is saved, and gone with the next character, as theirs are.
func is_stair_roped(floor_num: int) -> bool:
	return roped_balconies.has("stair:%d" % floor_num)


func rope_stair(floor_num: int) -> void:
	roped_balconies["stair:%d" % floor_num] = true


func rope_balcony(apartment_id: String, slot: int) -> void:
	roped_balconies[balcony_key(apartment_id, slot)] = true


func balcony_slip_chance() -> float:
	# Chance of losing grip mid-climb, from where the climb's cost would come OUT of (recover before you go): from above the reserve = safe; out of the reserve, but payable = a
	# moderate chance; not payable in full = high. (It read the bar's fraction until round 54c.)
	if StaminaRules.can_pay_above_reserve(stamina, BALCONY_STAMINA_COST, get_reserve_line()):
		return 0.0
	elif StaminaRules.can_pay(stamina, BALCONY_STAMINA_COST):
		return BALCONY_SLIP_CHANCE_MODERATE
	return BALCONY_SLIP_CHANCE_HIGH


func descend_from_balcony(apartment_id: String) -> String:
	# Move world state down one floor, into the apartment below via its balcony.
	# Returns the target apartment id, or "" if there's nothing below. Entering
	# from inside, a locked/barricaded door is opened from within (never a soft
	# block — you're already in the room).
	var below := balcony_below(apartment_id)
	if below == "":
		return ""
	current_floor = _apartment_floor(apartment_id) - 1
	current_apartment_id = below
	spawn_source = "balcony"
	# Set the stair state to exactly what a normal STAIR descent to this floor
	# produces, so the corridor you step out into shows the correct (and STABLE)
	# stairwells — not the floor above's, and not something that depends on how
	# you reached the balcony. See building_floors._apply_stair_visuals (the
	# zig-zag arrangement is arrival-driven by design; this makes a balcony drop
	# a canonical descent arrival).
	stair_spawn_side = canonical_stair_arrival_side(current_floor)
	stair_direction = "down"
	var state = get_door_state(below)
	if state in [DoorState.SHUT_LOCKED, DoorState.SHUT_FORCEABLE,
			DoorState.BARRICADED_FORCEABLE, DoorState.BARRICADED_LOCKED]:
		_note_door_was(below, DoorState.OPEN)
		door_states[below] = DoorState.OPEN
	on_floor_arrived(current_floor)
	return below


func get_floor_zombie_count(floor_num: int) -> int:
	# The floor's base count, scaled by the run character's luck (The Super draws busier
	# floors). Counts are small ints, so ×1.2 would round away to nothing: the fractional part
	# becomes a SEEDED chance of one extra (2 × 1.2 = 2.4 → 3 on 40% of floors). Deterministic
	# per (floor, run), so the spawner, a stair-pan backdrop and the listen report all agree.
	if haven_floor(floor_num):
		return 0                       # a helped survivor's floor: quiet from the next run on (havens)
	var base := _base_floor_zombie_count(floor_num)
	var mult := get_enemy_count_mult()
	if base <= 0 or is_equal_approx(mult, 1.0):
		return base
	var scaled := float(base) * mult
	var whole := int(floor(scaled))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "enemyluck" + str(floor_num) + str(current_run))
	if rng.randf() < scaled - float(whole):
		whole += 1
	return _opening_capped(floor_num, maxi(whole, 0))        # (the busy character's extra one never undoes the opening cap)


func _base_floor_zombie_count(floor_num: int) -> int:
	return _opening_capped(floor_num, _rolled_floor_zombie_count(floor_num))


func _rolled_floor_zombie_count(floor_num: int) -> int:
	var rng = RandomNumberGenerator.new()
	rng.seed = (master_seed ^ (floor_num * 1000003)) & 0xFFFFFFFF
	var roll = rng.randf()
	if floor_num == 1:
		if roll < 0.05:
			return 0
		elif roll < 0.1:
			return 10
		else:
			return rng.randi() % 10 + 1
	elif floor_num <= 14:
		if roll < 0.08:
			return 0
		elif roll < 0.12:
			return 10
		elif roll < 0.18:
			return 6
		else:
			return rng.randi() % 5 + 1
	else:
		if roll < 0.08:
			return 0
		elif roll < 0.11:
			return 10
		elif roll < 0.17:
			return rng.randi() % 2 + 4
		else:
			return rng.randi() % 3 + 1


# --- Enemy variety across the arc (docs/THREE_RUN_ARC.md, escalation lever) ----
# The infestation MIGRATES UPWARD as the day wears on. Non-standard types — the Big
# Zombie (heavy), plus the Crawler (fast/fragile swarmer), Long Arm (long reach) and
# Spitter (ranged) — start DEEP in the building and rare, reach the middle floors by
# the afternoon, and are common even up high by night. This governs the MIX only,
# never the count (density stays realistic — see get_floor_zombie_count; no cramming).
#
# Bands by floor NUMBER (the descent runs 30->1, so "low" = deep, near the lobby,
# where the outbreak began and is worst): LOW 1-10, MID 11-20, HIGH 21-29. Floor 30
# is the tutorial hallway (its own scene) and never reads this. Indexed [band][run-1].
#
# HEAVY_CHANCE is the Big Zombie's own column (kept as its own table — several systems
# and tests read it directly). TYPE_CHANCE adds the three lighter types. TUNE HERE:
# these are the run-to-run difficulty knobs. Per (band,run) the four chances plus
# HEAVY_CHANCE must stay under 1.0 (the remainder is a plain standard).
# Each type also carries a BAND FLAVOUR so the building doesn't feel the same top to
# bottom (intelligent spread, not a uniform scale): the heavy and the crawler swarm
# concentrate DEEP (LOW); the long-arm bruiser owns the MIDDLE; the spitter slot (the Pod, round
# 51e) is rare up top and thickens with every band down — it no longer inverts — so by night the
# lower floors read as the thickest mix and the upper floors as the lightest (the big ROOTED plant,
# the Bulb, is not in this table: scripts/plant_sites.gd places it, 12 down). Run 1 is left as tuned
# (LOW-only taste); the growth is in runs 2 & 3, and no single type dominates
# (peaks flattened) so a fight reads as a MIX. TUNE the four tables here.
const HEAVY_CHANCE := [
	[0.06, 0.14, 0.20],   # LOW  (1-10): apex predator, deep + climbing (was the dominant one; trimmed for variety)
	[0.00, 0.08, 0.14],   # MID  (11-20)
	[0.00, 0.03, 0.08],   # HIGH (21-29): the heavy stays rarest up top
]
# The Crawler is FRONT-LOADED: it's the early swarm that's already spread through the
# WHOLE building by run 1 (~1 crawler per 3 standards, every band — owner's 3:1 call),
# then its SHARE eases as runs 2/3 bring the tougher types in for variety. So unlike the
# others it is NOT monotonic across runs — run 1 is deliberately its peak.
const CRAWLER_CHANCE := [
	[0.25, 0.18, 0.22],   # LOW  : run-1 swarm (3:1) stays DEEP where the outbreak is worst
	[0.25, 0.14, 0.16],   # MID  : run-1 3:1 holds through the mid floors; MID stays long-arm-led later
	[0.12, 0.10, 0.14],   # HIGH : run-1 TOP is mostly regulars — crawler only OCCASIONAL up here
]
const LONGARM_CHANCE := [
	[0.00, 0.12, 0.18],   # LOW
	[0.00, 0.12, 0.18],   # MID: the reach bruiser OWNS the middle floors
	[0.00, 0.05, 0.10],   # HIGH
]
# The POD (round 51e; owner 2026-12-06: "Pod also higher up, rare at the top, commoner lower"): the small plant walker holds the spitter's slot, and the plants grow where the building is oldest - so
# this table is no longer inverted (it was: the old ranged spitter owned the top at night). Rare up top, thicker with every band down; run 1 has none anywhere (the first run's taste is unchanged).
const SPITTER_CHANCE := [
	[0.00, 0.11, 0.17],   # LOW:  the commonest the Pod gets
	[0.00, 0.08, 0.14],   # MID
	[0.00, 0.04, 0.09],   # HIGH: rare up top
]
# Roll order (rarest / nastiest first). The spawner maps these ids to scenes.
const _MIX_TABLES := {
	"zombie_big": HEAVY_CHANCE,
	"zombie_spitter": SPITTER_CHANCE,
	"zombie_longarm": LONGARM_CHANCE,
	"zombie_crawler": CRAWLER_CHANCE,
}
const _MIX_ORDER := ["zombie_big", "zombie_spitter", "zombie_longarm", "zombie_crawler"]


func _floor_band(floor_num: int) -> int:
	if floor_num <= 10:
		return 0
	elif floor_num <= 20:
		return 1
	return 2


# THE DESCENT RAMP (owner round 49n: "we don't need to change the data on the tutorial or even the first five levels of descent... incrementally
# increase so it doesn't go from easy to deathly difficult in the space of one floor... by the time a player reaches floor 25 shit has gotten
# tough"). The round-49l/49m balance cuts (wider enemy reach, flat followers, fewer / smaller bullet finds, rarer one-charge toolboxes) are
# the "hard" numbers; the numbers they replaced are the "easy" ones. A floor's RAMP is how far along the two it is: 0 on floor 30 (the
# tutorial) and floor 29 = the old numbers exactly, 1 on floor 25 and below = the new ones, a straight line between (28 = .25, 27 = .5, 26 = .75).
# Every ramped number below is `lerp(old, new, ramp)` or `old + (new - old) * ramp` and nothing else, so one function says what the rest of
# the game does. A pure function of the FLOOR - never of the run or the seed - so a floor reads the same from a pan backdrop, a fade, a save.
# Deliberately NOT ramped (the first thing a player meets there is the same either way): the workbench rework (the first bench is on floor 27
# and its Lv2 step is the plain Reinforce), the merchant's wares (the first lift is floor 25 = ramp 1), the shop's variety, cash and scrap finds.
const RAMP_EASY_FLOOR := 29     # this floor and above: the old numbers
const RAMP_FULL_FLOOR := 25     # this floor and below: the new numbers
const REACH_BONUS_PX := 8.0     # every melee type's extra reach at full ramp (round 49m)
const TOOLBOX_POOL_DEEP := 0.5  # a node pool's toolbox weight at full ramp (was 1)
const TOOLBOX_CHARGES := 2      # a toolbox mends twice, wherever it is found (round 87, the owner: "take that down to just two uses, otherwise repair kits and one weapon become super OP"; it was 3 down to 1 by floor)
const MAINT_TOOLBOX_EASY := 0.36    # a maintenance node's chance of a toolbox at ramp 0 ...
const MAINT_TOOLBOX_DEEP := 0.18    # ... and at full ramp (the fuse / scrap / notes shares keep their widths either way)
# THE SHOVE COSTS STAMINA, FROM THE FIRST FLOOR (owner rounds 49q / 49r: "it needs to be baked in from go otherwise players will feel a bait and switch for no reason, like they are being
# nerfed in real time"): the same rule on floor 30, in the tutorial and on every floor below, NOT on the descent ramp. Round 54c replaced "a shove takes the whole bar" with a
# POINT price (`push_cost()` below: 16, five from a full bar and an emergency sixth out of the reserve) - docs/STAMINA.md.
# Tests and A/B bot sweeps force a ramp on EVERY floor (0 = the old rules, 1 = the new): -1 = off. Never saved, never set by the game.
var dev_ramp_override: float = -1.0


func descent_ramp(floor_num: int) -> float:
	if dev_ramp_override >= 0.0:
		return clampf(dev_ramp_override, 0.0, 1.0)
	return clampf(float(RAMP_EASY_FLOOR - floor_num) / float(RAMP_EASY_FLOOR - RAMP_FULL_FLOOR), 0.0, 1.0)


func reach_bonus_for(floor_num: int) -> float:
	return REACH_BONUS_PX * descent_ramp(floor_num)


func toolbox_pool_scale(floor_num: int) -> float:
	return lerpf(1.0, TOOLBOX_POOL_DEEP, descent_ramp(floor_num))


func maintenance_toolbox_share(floor_num: int) -> float:
	return lerpf(MAINT_TOOLBOX_EASY, MAINT_TOOLBOX_DEEP, descent_ramp(floor_num))


# --- Run-opening grace (fresh-character start) --------------------------------
# The descent ALWAYS starts at floor 30 and goes down, so floors 29 / 28 / 27 are the OPENING
# stretch of EVERY run — where a brand-new character (inventory / health / wallet reset on the
# time skip) has NO gear yet. Runs 2/3 otherwise make the top floors boss-capable + heavy, which
# drops a fresh player straight into a wall (owner: "moving to run 2 immediately bumping into a
# boss level enemy is too punishing"). So the opening floors get a difficulty DAMPENER: NO
# corridor boss, and the tough types you need a WEAPON for (heavy / long-arm / spitter) are
# scaled DOWN — leaving mostly plain standards + the fragile crawler for the first few floors,
# so the player can find a weapon before the wall. The crawler is left at full: it's the intended
# early swarm and is killable barehanded (push / fists). Applies to every run (it's about the
# fresh start, not the run number); run 1's top is already gentle so it barely changes there.
const RUN_OPENING_EASE := {29: 0.30, 28: 0.55, 27: 0.80}   # tough-type multiplier per opening floor (1.0 below)


func run_opening_ease(floor_num: int) -> float:
	# 1.0 = full strength; < 1.0 on the run-opening floors (also the "no boss here" marker).
	return float(RUN_OPENING_EASE.get(floor_num, 1.0))


# THE OPENING FLOORS ARE ALSO CAPPED IN HEADCOUNT (owner round 41, after a phone playtest where nobody got past floor 28 —
# tools/ probe: a bot with a hammer failed floors 29-27 one life in four, and the corridor is one lane, so every dead one
# between you and the stairs is a forced fight). The type ease above only thinned the TOUGH types; this caps how MANY. Every
# run (the fresh character is the same weak character in each). A cap, not a rebalance: the seeded roll still happens, the
# result is clamped, so every other floor and every other seed's numbers are exactly what they were.
const OPENING_COUNT_CAP := {29: 2, 28: 2, 27: 3}      # most dead the corridor may hold (no 10-dead floors up here)
const OPENING_STAIR_CAP := {29: 0, 28: 0, 27: 1}      # most the dead on a staircase (the shaft of this floor's DOWN stairs)


# ...AND SO ARE THEIR FLATS (owner 2026-12-26, a playtest: "way too many servant enemies on the 30th as she was still getting used to controls. So she kept dying on 30 and 29"). The caps above
# only ever held the CORRIDORS: a flat up there rolled like any other, up to ten in a room, and on floor 30 the flats are all there is. The most that may stand in one flat, every run; a body
# that would get up (`apartment_riser`) counts as one of them.
const OPENING_FLAT_CAP := {30: 1, 29: 2, 28: 2, 27: 3}


func _opening_capped(floor_num: int, count: int) -> int:
	return mini(count, int(OPENING_COUNT_CAP[floor_num])) if OPENING_COUNT_CAP.has(floor_num) else count


func heavy_chance(floor_num: int) -> float:
	# Per-zombie probability that a corridor slot on this floor, this run, is a heavy.
	var r: int = clampi(current_run - 1, 0, 2)
	return HEAVY_CHANCE[_floor_band(floor_num)][r]


## The share of the crawler slots that hold a FLYER (a hovering thing) instead of a blob on the floor.
const FLYER_SHARE := 0.4


func enemy_type_for(floor_num: int, spawn_key: String) -> String:
	# Which enemy type fills ONE corridor slot — a pure function of (floor, position,
	# run), so it's identical between a pan backdrop and its live commit, stable across
	# re-entry, and reshuffles when the run advances (the spawn_key already carries the
	# run salt via its position). Walks the special types in a fixed order, accumulating
	# their per-(band,run) chances; the leftover probability is a plain standard. Returns
	# a type id the spawner maps to a scene.
	var band: int = _floor_band(floor_num)
	var r: int = clampi(current_run - 1, 0, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "etype" + spawn_key + str(current_run))
	var roll: float = rng.randf()
	# Run-opening grace: on the fresh-start floors (29/28/27) ALL special types (heavy, long-arm,
	# spitter AND crawler) are scaled down, so the opening is mostly plain standards — a gearless
	# character isn't walled, and two crawlers landing side-by-side on the 2nd floor down is
	# highly unlikely (owner ask). The deeper floors keep their full swarm.
	var open_ease: float = run_opening_ease(floor_num)
	var acc: float = 0.0
	for id in _MIX_ORDER:
		acc += _MIX_TABLES[id][band][r] * open_ease
		if roll < acc:
			if id == "zombie_crawler" and rng.randf() < FLYER_SHARE:
				return "zombie_flyer"        # a share of the crawler slots are FLYERS instead (docs/ENEMY_MOVEMENT.md)
			return id
	return "zombie_standard"


# --- Corridor BOSS (runs 2 & 3 only) -----------------------------------------
# As the building gets harder, a floor may hold ONE roaming BOSS — a tougher Big
# Zombie loose in the corridor (not a breach-room boss). It drops NO key (it guards
# nothing), but it drops BETTER loot than an ordinary kill. Per-FLOOR (at most one),
# seeded per (floor, run) so it's stable on re-entry and identical backdrop↔live.
# LOW-favoured (the apex roams deep) but present up the building by night. TUNE HERE.
const BOSS_CHANCE := [
	[0.00, 0.12, 0.20],   # LOW  (1-10)
	[0.00, 0.08, 0.16],   # MID  (11-20)
	[0.00, 0.05, 0.12],   # HIGH (21-29)
]
# The good-loot pool a corridor boss can drop (besides its always-money bundle),
# weighted so genuinely strong finds (a gun, a first-aid kit) are the rarer rolls.
const BOSS_LOOT_POOL := [
	["016", 22],   # Bullets
	["007", 18],   # First Aid Kit
	["036", 14],   # Fire Extinguisher
	["035", 12],   # Crowbar
	["017", 12],   # Aluminium Baseball Bat
	["003", 10],   # Sword
	["013", 8],    # Cricket Bat
	["004", 4],    # Gun (the jackpot)
]


func floor_boss_chance(floor_num: int) -> float:
	var r: int = clampi(current_run - 1, 0, 2)
	return BOSS_CHANCE[_floor_band(floor_num)][r]


func floor_has_boss(floor_num: int) -> bool:
	# Deterministic per (floor, run). Floor 1 and 30 are exempt (the last step into the
	# lobby and the tutorial hallway are never boss floors).
	if floor_num <= 1 or floor_num >= 30:
		return false
	# Run-opening grace: no corridor boss on the fresh-start floors (27-29) — a gearless
	# character shouldn't meet a boss on the first floors of a run. First boss is floor 26.
	if run_opening_ease(floor_num) < 1.0:
		return false
	if haven_floor(floor_num):
		return false                   # (havens: nothing roams a helped survivor's floor)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "floorboss" + str(floor_num) + str(current_run))
	return rng.randf() < floor_boss_chance(floor_num)


func boss_loot_item(spawn_key: String) -> String:
	# Deterministic per boss (its spawn_key + run) so the drop is stable if you retreat
	# and return before killing it. Weighted pick from BOSS_LOOT_POOL.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "bossloot" + spawn_key + str(current_run))
	var total: int = 0
	for entry in BOSS_LOOT_POOL:
		total += int(entry[1])
	var roll: int = rng.randi() % total
	var acc: int = 0
	for entry in BOSS_LOOT_POOL:
		acc += int(entry[1])
		if roll < acc:
			return String(entry[0])
	return String(BOSS_LOOT_POOL[0][0])


func get_apartment_zombie_count(apartment_id: String) -> int:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "zombies" + apartment_id)
	var roll = rng.randf()
	var n: int
	if roll < 0.30:
		return 0
	elif roll < 0.33:
		n = 10
	else:
		n = rng.randi() % 4 + 1
	return mini(_scaled_to_span(n, apartment_id), int(OPENING_FLAT_CAP.get(_apartment_floor(apartment_id), 99)))


## The dead of a flat are dealt for a three-room flat (150..1030 px); a TWO-room flat is 320 px shorter, so the same count would crowd it (owner round 49f: "build in those
## not done items"). The roll above is drawn EXACTLY as before — a three-room flat's count is unchanged, a two-room flat's is that count x 2/3 rounded, never below one
## (1, 2, 3, 4, 10 become 1, 1, 2, 3, 7: the same dead per metre of floor).
func _scaled_to_span(n: int, apartment_id: String) -> int:
	var span: int = apartment_span(apartment_id)
	if span >= 3 or n <= 0:
		return n
	return maxi(1, int(round(float(n) * float(span) / 3.0)))


# --- Stairwell hazards: barricades (crowbar). Stairwell ENEMIES are NOT a hazard —
# they're part of normal enemy seeding (see stair_enemy_count). ------------------

func _stair_barricade_seeded(floor_num: int) -> bool:
	# Raw seed roll for a BARRICADE on this stairwell (no cleared/dev gates).
	if floor_num >= 30 or floor_num <= 1:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "stairblock" + str(floor_num) + str(current_run))
	return rng.randf() < STAIR_BLOCK_CHANCE


func is_stair_blocked(floor_num: int) -> bool:
	# True when the staircase indexed by `floor_num` (its down-stair) is barricaded
	# — the crowbar hazard. Seeded per (floor, run); floor 30 (tutorial) and floor 1
	# (final step to the lobby) are exempt; cleared once pried.
	if floor_num >= 30 or floor_num <= 1:
		return false
	if is_stair_block_cleared(floor_num):
		return false
	# DEV cycle is one hazard at a time: barricade mode forces all, any other
	# active mode (horde/fire) forces no barricades.
	if dev_hazard_mode == DEV_HAZARD_BARRICADE:
		return true
	if dev_hazard_mode != DEV_HAZARD_NONE:
		return false
	if is_stair_fire(floor_num):
		return false   # a fire on this floor overrides a barricade (no doubling up)
	if is_floor_flooded(floor_num) or int(fire_dealt_with.get(str(floor_num), 0)) == current_run:
		return false   # ...and putting it out must not conjure one up where the flames stood
	return _stair_barricade_seeded(floor_num)


func stair_enemy_count(floor_num: int) -> int:
	# How many standard enemies happen to be seeded ON this staircase — part of the
	# world's NORMAL enemy population, NOT a hazard (hazards are barricades + fire only).
	# Mostly none, sometimes one, occasionally a couple (which is naturally a tougher
	# crossing — emergent, not a mechanic). Deterministic per (choke, run). Floor 30
	# (tutorial) and floor 1 exempt. Not gated by the dev hazard cycle; `dev_force_stair_
	# enemies` forces one for testing.
	if floor_num >= 30 or floor_num <= 1:
		return 0
	if haven_floor(floor_num) or haven_floor(floor_num - 1):
		return 0                       # a staircase is seen from the two floors it joins: a haven's two are empty (havens)
	if dev_force_stair_enemies:
		return 1                       # (a dev / test switch is literal: one on every eligible stairwell, barricaded or not)
	if is_stair_blocked(floor_num):
		return 0                       # a BARRICADED staircase is full of debris — nothing lurks, rises or comes up it (owner playtest: "this enemy managed to come up the barricaded stairs")
	if stair_in_fire(floor_num):
		return 0                       # …and nobody waits on a BURNING one (round 59: two Servants stood in a stairwell's fire until it killed them)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "stairenemycount" + str(floor_num) + str(current_run))
	var r := rng.randf()
	var n := 3
	if r < 0.60:
		n = 0
	elif r < 0.86:
		n = 1
	elif r < 0.97:
		n = 2
	return mini(n, int(OPENING_STAIR_CAP[floor_num])) if OPENING_STAIR_CAP.has(floor_num) else n      # the opening floors are gentler


# --- Hazard 3: fire ---------------------------------------------------------
# A fire that breaks out at a stairwell and SPREADS — both ACROSS a floor within
# a run (see fire_field.gd) and UP/DOWN the building ACROSS runs if the source is
# never put out. The run-1 outbreak seeds a set of ORIGIN floors; from each live
# origin the fire climbs one floor per run and every reached floor gains a stage
# per run (light -> blaze -> charred). Dealing with (fully extinguishing) an
# origin stops its whole chain for good. Laziness in an early run costs big.
const FIRE_ORIGIN_CHANCE := 0.12   # floors that catch fire in the run-1 outbreak
# NO FIRE EVER ON FLOORS 27-30 (owner 2026-12-22: "No need for a new run to start in the gates of hell, that's just not fair"): the building's fires live on these floors and
# never creep past them - and it is what keeps the BLAZE wall fair, because the first maintenance room (27) is always above every fire.
const FIRE_FLOOR_TOP := 26
const FIRE_FLOOR_BOTTOM := 2
const FIRE_ORIGIN_RUN := 1         # the outbreak run (age = current_run - this)
const FIRE_LIGHT := 0     # a small fire near the stairwell (spreads if left)
const FIRE_BLAZE := 1     # most of the floor alight
const FIRE_CHARRED := 2   # burnt-out ruin (no active fire, no loot)

# FIRE DAMAGE — what fire does to the PLAYER, one set of numbers that every fire reads (the corridor's, an apartment's, a Molotov splash).
# Owner round 49d: "within seconds my run was over… I was standing just visibly out of reach of the fire, but it still caused damage… cut it by
# half and the speed of taking damage too… confined to a box directly within the fire, not the outer licks… and running through takes none."
#   • a burn TICK lands every FIRE_BURN_INTERVAL seconds of standing in the flames and is HALF a health stage (FIRE_BURN_POINTS_PER_STAGE ticks make
#     one: Player.receive_burn), so a stage costs 4.4 s in the fire — it was a whole stage every 1.1 s, five stages in five and a half seconds;
#   • it only lands INSIDE the fire: FIRE_BURN_INSET px in from each end of what is drawn (the tapering licks at the ends hurt nothing), and
#     nowhere there is no fire drawn (beside a door, in the stairwell's keep-out) — FireField.fire_hot_at / ApartmentFire.fire_hot_at;
#   • THE TOLL (owner 2026-12-22, replacing round 49d's free sprint: "A light fire, yes, we can run through it but burn damage will hit for the toll"): the FIRST touch of flame burns
#     at once, then every FIRE_BURN_INTERVAL while you stay in it, running or not, rolling or not. The clock runs on whether you are in the flames or not, so dashing across two patches
#     inside one interval costs one tick and dithering at an edge cannot cost more than standing in it. One rule for a corridor, a flat and a Molotov splash: scripts/burn_clock.gd.
#   • a BLAZE in a corridor cannot be crossed at all (FireField.hold).
const FIRE_BURN_INTERVAL := 2.2
const FIRE_BURN_POINTS_PER_STAGE := 2
const FIRE_BURN_INSET := 14.0

# Cross-run: origin floor (str) -> the run it was FULLY put out. Absent = still
# burning/spreading. Persisted (it's the whole point of the escalation).
var fire_dealt_with: Dictionary = {}


func _fire_origin_seeded(floor_num: int) -> bool:
	# Stable across the arc (NOT per-run): this floor is where a fire broke out in
	# the run-1 outbreak. Only floors FIRE_FLOOR_BOTTOM..FIRE_FLOOR_TOP ever catch.
	if floor_num > FIRE_FLOOR_TOP or floor_num < FIRE_FLOOR_BOTTOM:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(fire_seed()) + "fireorigin" + str(floor_num))
	return rng.randf() < FIRE_ORIGIN_CHANCE


## The seed every fire is drawn from: the playthrough's FIRST seed. `shift_building` (a rest, a pried barricade) re-rolls master_seed to re-shuffle the dead, and the fires used to
## be re-dealt with it - a rest put a blaze out, or lit one on a floor just passed. A fire does not move because somebody slept (the same lock the cast has: `cast_seed`).
func fire_seed() -> int:
	return master_seed if cast_seed == -1 else cast_seed


func _fire_origin_dead(floor_num: int, as_it_began: bool = false) -> bool:
	# An origin the player has already put out no longer spreads or re-ignites
	# (this run or any later one). Absent from the dict = still live.
	return fire_dealt_with.has(str(floor_num)) and not (as_it_began and int(fire_dealt_with[str(floor_num)]) == current_run)


## Did the staircase going DOWN from this floor stand in the fire when the run began? Its top does in a light fire that broke out there, or in a blaze, which has the whole corridor; its foot does when the
## floor below was lit at the stairs you arrive by (a blaze keeps those clear). Judged on the fire as it BEGAN, so that putting it out never conjures anybody up where the flames stood.
func stair_in_fire(floor_num: int) -> bool:
	var top: int = fire_intensity(floor_num, true)
	if top == FIRE_BLAZE or (top == FIRE_LIGHT and fire_spawn_kind(floor_num) == FIRE_SPAWN_DOWN):
		return true
	return fire_intensity(floor_num - 1, true) == FIRE_LIGHT and fire_spawn_kind(floor_num - 1) == FIRE_SPAWN_ARRIVAL


## `as_it_began`: before anything was put out THIS run (stair_in_fire).
func fire_intensity(floor_num: int, as_it_began: bool = false) -> int:
	# The fire stage on this floor THIS run: -1 none, else LIGHT/BLAZE/CHARRED.
	# Each live origin contributes `age - distance` (clamped to CHARRED); a floor
	# takes the worst contribution reaching it. `age` = runs since the outbreak, so
	# the front creeps one floor further out and one stage hotter every run.
	if floor_num >= 30 or floor_num <= 1:
		return -1
	if is_floor_flooded(floor_num) and not as_it_began:
		return -1               # the sprinklers put this floor out for the run
	if dev_hazard_mode == DEV_HAZARD_FIRE or dev_hazard_mode == DEV_HAZARD_FIRE2 or dev_hazard_mode == DEV_HAZARD_FIRE3:
		# Dev fire: a SINGLE origin (the floor F2 was pressed on), with the LEVEL chosen
		# straight from the F2 scroll instead of the run counter — lv1 (DEV_HAZARD_FIRE)
		# = origin LIGHT only; lv2 (DEV_HAZARD_FIRE2) = origin BLAZE + both neighbours
		# LIGHT; lv3 (DEV_HAZARD_FIRE3) = origin CHARRED + neighbours BLAZE + two-out
		# LIGHT. `front` is the same age-distance the real outbreak uses (front 0 = run 1,
		# 1 = run 2, 2 = run 3), so each level mirrors real escalation without needing to
		# advance the run. (Fallback if no origin was recorded: the origin's own stage.)
		var front: int = 0
		if dev_hazard_mode == DEV_HAZARD_FIRE2:
			front = 1
		elif dev_hazard_mode == DEV_HAZARD_FIRE3:
			front = 2
		if dev_fire_origin < 0:
			return mini(front, FIRE_CHARRED)
		var d_stage: int = front - absi(floor_num - dev_fire_origin)
		if d_stage < 0:
			return -1
		return mini(d_stage, FIRE_CHARRED)
	if dev_hazard_mode != DEV_HAZARD_NONE:
		return -1               # some other dev hazard is forced; no fire
	if floor_num > FIRE_FLOOR_TOP or floor_num < FIRE_FLOOR_BOTTOM:
		return -1               # (after the dev branch: F2 may still light any floor to look at it)
	var age: int = current_run - FIRE_ORIGIN_RUN
	if age < 0:
		return -1
	var best: int = -1
	for d in range(0, age + 1):
		for o in [floor_num - d, floor_num + d]:
			if not _fire_origin_seeded(o) or _fire_origin_dead(o, as_it_began):
				continue
			# an origin the SPRINKLERS drowned: its own fire is over for good, and it feeds no new floor - but the floors it had already lit burn on
			var drowned: bool = fire_origin_flooded.has(str(o)) and not (as_it_began and int(fire_origin_flooded[str(o)]) == current_run)
			if drowned and (d == 0 or d > int(fire_origin_flooded[str(o)]) - FIRE_ORIGIN_RUN):
				continue
			var stage: int = min(age - d, FIRE_CHARRED)
			if stage > best:
				best = stage
			if d == 0:
				break        # floor itself: don't double-count
	return best


# --- fire suppression (docs/FIRE_SUPPRESSION.md) ----------------------------
# The SPRINKLER panel in every maintenance room: one fuse floods one floor within FLOOD_RADIUS of the room. It deals with THAT floor's fire (its flats too) and with no other's:
# flooding an origin ends the origin and stops it lighting anything new, while the neighbours it already lit keep burning. A floor the fire only crept onto can catch again next
# run from its still-burning source - the rule the extinguisher has always had.
const FLOOD_RADIUS := 5
var floor_flooded: Dictionary = {}            # "floor:run" -> true. Saved.
var mist_said: Dictionary = {}                # "floor:run" -> true: the line on walking into it; transient
var fire_origin_flooded: Dictionary = {}      # origin floor (str) -> the run it was flooded in. Saved, cross-run.


func is_floor_flooded(floor_num: int) -> bool:
	return floor_flooded.get(str(floor_num) + ":" + str(current_run), false)


## The floors the panel in the room on `here` can reach, top first.
func flood_floors(here: int) -> Array:
	var out: Array = []
	for f in range(mini(29, here + FLOOD_RADIUS), maxi(FIRE_FLOOR_BOTTOM, here - FLOOD_RADIUS) - 1, -1):
		out.append(f)
	return out


## Why floor `target` cannot be flooded from `here`, or "" when it can (the player's fuse is asked last, so the panel can still show the map to someone without one).
func flood_refusal(here: int, target: int) -> String:
	if absi(target - here) > FLOOD_RADIUS:
		return "Out of reach. The pipes only run five floors."
	if is_floor_flooded(target):
		return "Already flooded."
	var st := fire_intensity(target)
	if st < 0:
		return "Nothing burning there."
	if st >= FIRE_CHARRED:
		return "Burnt out. There's nothing left to save."
	if fuse_count() < 1:
		return "It needs a fuse."
	return ""


## Spend ONE fuse and flood `target`. False (and nothing spent) when flood_refusal gives a reason.
func flood_floor(here: int, target: int) -> bool:
	if flood_refusal(here, target) != "":
		return false
	var burned := fire_intensity(target)
	if not consume_fuses(1):
		return false
	if _fire_origin_seeded(target):
		fire_origin_flooded[str(target)] = current_run
	floor_flooded[str(target) + ":" + str(current_run)] = true
	fire_cells.erase(_fire_cells_key(target))
	# what burned there still shows: a blaze blackens the whole corridor, a small fire the stretch it stood in
	if burned >= FIRE_BLAZE:
		fire_scars[str(target)] = 7
	else:
		note_fire_scar(target, get_fire_origin_x(target))
	return true


# --- fire placement + spread into apartments -------------------------------
# Where a floor's fire breaks out, seeded per floor: 40% at the DOWN stairwell
# (the way you're heading), 40% MID-hallway, 20% at your ARRIVAL stairwell (a
# nasty surprise to spawn into). building_floors resolves this to an x on first
# build and persists it (a fire doesn't teleport between visits).
const FIRE_SPAWN_DOWN := 0
const FIRE_SPAWN_MID := 1
const FIRE_SPAWN_ARRIVAL := 2
# Apartment door x's on a floor (apt 1..5, right→left in the corridor). Used to
# spread the fire into apartments by proximity to its origin.
const APARTMENT_X := {1: 829.0, 2: 696.0, 3: 570.0, 4: 444.0, 5: 316.0}
var fire_origin_x: Dictionary = {}    # floor(str) -> resolved origin x (per arc, saved)
# The fire's live SPREAD per (floor, run): "floor:run" -> per-cell state array, so
# leaving and re-entering a floor keeps the fire where it got to (not reset to
# spawn). Saved; cleared on a building shift (the layout re-rolls).
var fire_cells: Dictionary = {}
# The player fully doused an APARTMENT's interior fire this run: "floor:apt:run" -> true.
# Keeps it out on re-entry THIS run. Cross-run, the apartment re-derives its stage from
# the (still-burning) corridor source — so dousing one room without killing the source
# means it comes back worse next run, same "douse a path vs kill the source" rule as the
# corridor. Saved; cleared on a building shift (the fire layout re-rolls).
var apartment_fire_out: Dictionary = {}


func _fire_cells_key(floor_num: int) -> String:
	return str(floor_num) + ":" + str(current_run)


# A snapshot is only valid for the fire STAGE it was taken at: {"stage": s, "cells": [...]}. If the
# floor's stage has changed since (the dev hazard menu switching lv1 → lv2 in one run, or anything
# else that re-derives the stage), restoring the old spread would overwrite the new stage's
# ignition pattern — a BLAZE came back as the lv1 patch. `stage` -1 = any (old saves stored a
# bare array; those keep restoring as before).
func has_fire_cells(floor_num: int, stage: int = -1) -> bool:
	var rec = fire_cells.get(_fire_cells_key(floor_num), null)
	if rec == null:
		return false
	if rec is Dictionary and stage >= 0 and int(rec.get("stage", -1)) != stage:
		return false
	return true


func get_fire_cells(floor_num: int) -> Array:
	var rec = fire_cells.get(_fire_cells_key(floor_num), [])
	if rec is Dictionary:
		return Array(rec.get("cells", []))
	return Array(rec)


func set_fire_cells(floor_num: int, states: Array, stage: int = -1) -> void:
	fire_cells[_fire_cells_key(floor_num)] = {"stage": stage, "cells": states}


func fire_spawn_kind(floor_num: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(fire_seed()) + "firespawnkind" + str(floor_num))
	var r := rng.randf()
	if r < 0.40:
		return FIRE_SPAWN_DOWN
	elif r < 0.80:
		return FIRE_SPAWN_MID
	return FIRE_SPAWN_ARRIVAL


func get_fire_origin_x(floor_num: int) -> float:
	# The resolved x of this floor's fire; mid-hallway until building_floors sets it.
	return float(fire_origin_x.get(str(floor_num), 675.0))


func set_fire_origin_x(floor_num: int, x: float) -> void:
	# Persist the FIRST time the floor's fire is built, so it stays put across
	# visits/runs (a physical fire doesn't move to a different spot next time).
	if not fire_origin_x.has(str(floor_num)):
		fire_origin_x[str(floor_num)] = x


func apartment_rank(floor_num: int, apt_index: int) -> int:
	# How near this apartment is to the fire's origin (0 = nearest), by door x.
	var ox := get_fire_origin_x(floor_num)
	var target := absf(float(APARTMENT_X.get(apt_index, 675.0)) - ox)
	var rank := 0
	for a in APARTMENT_X:
		if absf(float(APARTMENT_X[a]) - ox) < target:
			rank += 1
	return rank


func apartment_fire_stage(floor_num: int, apt_index: int) -> int:
	# Fire stage AT/IN an apartment: -1 none, else LIGHT/BLAZE/CHARRED. The corridor
	# fire creeps into apartments by PROXIMITY to its origin and escalates with the
	# floor — a CHARRED floor is a total ruin (every apartment charred: lost scavenge
	# + death trap); otherwise apartment rank r is `floor_stage - r` (nearest catches
	# first, one apartment further per stage). Putting the source out stops it.
	var fs := fire_intensity(floor_num)
	if fs < 0:
		return -1
	if fs >= FIRE_CHARRED:
		return FIRE_CHARRED
	var stage := fs - apartment_rank(floor_num, apt_index)
	return stage if stage >= 0 else -1


func is_apartment_charred(floor_num: int, apt_index: int) -> bool:
	return apartment_fire_stage(floor_num, apt_index) == FIRE_CHARRED


func is_apartment_burning(floor_num: int, apt_index: int) -> bool:
	return apartment_fire_stage(floor_num, apt_index) in [FIRE_LIGHT, FIRE_BLAZE]


func _apartment_fire_key(floor_num: int, apt_index: int) -> String:
	return str(floor_num) + ":" + str(apt_index) + ":" + str(current_run)


func is_apartment_fire_out(floor_num: int, apt_index: int) -> bool:
	# The player fully doused this apartment's interior fire this run.
	return apartment_fire_out.get(_apartment_fire_key(floor_num, apt_index), false)


func mark_apartment_fire_out(floor_num: int, apt_index: int) -> void:
	apartment_fire_out[_apartment_fire_key(floor_num, apt_index)] = true


func apartment_active_fire_stage(floor_num: int, apt_index: int) -> int:
	# The stage to actually SPAWN/render inside the apartment: the derived stage, unless
	# the player has doused it out this run (then -1, no interior fire). A CHARRED ruin is
	# NOT "out" — it stays charred (no fire, but a burnt husk); only active LIGHT/BLAZE
	# fire can be doused.
	var st := apartment_fire_stage(floor_num, apt_index)
	if st in [FIRE_LIGHT, FIRE_BLAZE] and is_apartment_fire_out(floor_num, apt_index):
		return -1
	return st


func is_stair_fire(floor_num: int) -> bool:
	# True when this FLOOR is on fire this run (origin OR spread). Kept as the
	# public predicate; barricade/horde defer to it so hazards never double up.
	return fire_intensity(floor_num) >= 0


func fire_stage(floor_num: int) -> int:
	# The stage of the fire on this floor (call only when is_stair_fire is true;
	# clamps a no-fire floor up to LIGHT so callers never index out of range).
	return max(fire_intensity(floor_num), 0)


# FIRE APPROACH WARNING (owner follow-up): the building tells you a fire is coming BEFORE you walk into
# it — heard through the floor at the down stairwell (the listen report) and, once per floor per run,
# smelt as you step up to the steps. Worded by the stage of the fire on the floor below.
const FIRE_WARN_LINES := {
	FIRE_LIGHT: "Smoke. A thin, bitter thread of it, drifting up the stairwell.",
	FIRE_BLAZE: "Heat on the stairs. Something below is burning — hard. I won't get through that on foot.",
	FIRE_CHARRED: "Cold ash on the air. Whatever burned down there burned out.",
}
var fire_warned: Dictionary = {}          # "floor:run" -> true; transient (a load simply warns once more)


func fire_warning_line(floor_below: int) -> String:
	var st: int = fire_intensity(floor_below)
	return "" if st < 0 else str(FIRE_WARN_LINES.get(st, ""))


## One-shot per (floor, run): the warning for the floor under `floor_num`, or "" (none, or already given).
func take_fire_warning(floor_num: int) -> String:
	var key := "%d:%d" % [floor_num, current_run]
	if fire_warned.has(key):
		return ""
	var line := fire_warning_line(floor_num - 1)
	if line != "":
		fire_warned[key] = true
	return line


# FIRE SCARS — fire leaves its mark on the building. Which thirds of a floor's corridor have ever
# burned this arc (bit 1 left / 2 middle / 4 right, split at these world x's), recorded from the
# fire's cells (burning OR burnt out / doused) by building_floors. Cross-run: the soot and char
# stay after the fire is out, and after the time skip (the fire's per-run spread is wiped, the
# walls aren't). Saved; cleared only by new_game. building_floors shows the matching
# assets/corridor/fire_<zone>.png over the corridor.
const FIRE_SCAR_SPLITS := [488.0, 861.0]
var fire_scars: Dictionary = {}


func note_fire_scar(floor_num: int, world_x: float) -> void:
	var bit := 1 if world_x < FIRE_SCAR_SPLITS[0] else (2 if world_x < FIRE_SCAR_SPLITS[1] else 4)
	var k := str(floor_num)
	fire_scars[k] = int(fire_scars.get(k, 0)) | bit


func fire_scar_zone(floor_num: int) -> String:
	# "" (never burned), "l", "m", "r", "lm", "mr", or "all" (both ends, or everything).
	match int(fire_scars.get(str(floor_num), 0)):
		0:
			return ""
		1:
			return "l"
		2:
			return "m"
		4:
			return "r"
		3:
			return "lm"
		6:
			return "mr"
	return "all"


func mark_fire_dealt_with(floor_num: int) -> void:
	# The player FULLY put out the fire on this floor. It only halts the chain if
	# this floor is the SOURCE (an origin) — dousing a spread floor without killing
	# the source lets it creep back next run (deal with the source). Recorded
	# cross-run so that origin never re-ignites or escalates again.
	if _fire_origin_seeded(floor_num) and not _fire_origin_dead(floor_num):
		fire_dealt_with[str(floor_num)] = current_run


func is_floor_charred(floor_num: int) -> bool:
	# A charred fire floor is a dead husk — future room/anchor seeding should skip
	# loot here (hook for the run-3 "no resources" ruin).
	return fire_intensity(floor_num) == FIRE_CHARRED


func is_stair_block_cleared(floor_num: int) -> bool:
	return stair_blocks_cleared.get(str(floor_num) + ":" + str(current_run), false)


func clear_stair_block(floor_num: int) -> void:
	stair_blocks_cleared[str(floor_num) + ":" + str(current_run)] = true
	stair_pry.erase(str(floor_num) + ":" + str(current_run))


func stair_pry_done(floor_num: int) -> float:
	return clampf(float(stair_pry.get(str(floor_num) + ":" + str(current_run), 0.0)), 0.0, 1.0)


func bank_stair_pry(floor_num: int, done: float) -> void:
	stair_pry[str(floor_num) + ":" + str(current_run)] = clampf(done, 0.0, 1.0)


func note_cross_floor_pull(pos: Vector2, radius: float) -> void:
	# Record which adjacent floors' stairwell-side dead should rouse, if this noise
	# is loud enough AND made near a stairwell. Called from emit_noise so every loud
	# source (gunfire, forcing, a crowbar pry) funnels through one gate. Running and
	# quieter gaits fall under STAIR_NOISE_PULL_MIN and never pull.
	if radius < STAIR_NOISE_PULL_MIN:
		return
	if pos.x > LEFT_STAIR_ZONE_X and pos.x < RIGHT_STAIR_ZONE_X:
		return   # made mid-corridor, not by a stairwell — no cross-floor carry
	if current_floor < 1 or current_floor > 29:
		return   # only procedural floors seed cross-floor hordes (30 = tutorial)
	for adj in [current_floor - 1, current_floor + 1]:
		if adj >= 1 and adj <= 29:
			pending_stair_pulls[str(adj) + ":" + str(current_run)] = true


func has_stair_pull(floor_num: int) -> bool:
	return pending_stair_pulls.get(str(floor_num) + ":" + str(current_run), false)


func consume_stair_pull(floor_num: int) -> void:
	pending_stair_pulls.erase(str(floor_num) + ":" + str(current_run))


func has_crowbar() -> bool:
	for instance in inventory:
		if ItemData.get_item(instance.item_id).get("is_crowbar", false):
			return true
	return false


func consume_crowbar() -> bool:
	# Spend one Crowbar (single-use, no durability — it's gone on use). Keeps the
	# HUD's selected slot pointing at the same item when indices shift.
	for i in range(inventory.size()):
		if ItemData.get_item(inventory[i].item_id).get("is_crowbar", false):
			inventory.remove_at(i)
			if HUD.selected_slot == i:
				HUD.selected_slot = -1
			elif HUD.selected_slot > i:
				HUD.selected_slot -= 1
			HUD.refresh_inventory()
			return true
	return false


func shift_building() -> void:
	# The building decays and its dead wander: re-roll the master seed and drop the
	# cached apartment layouts + anchor rolls so floors re-generate. This is the
	# SAME shift a rest performs (player._reseed_zombies delegates here) — enemies
	# move. On its own it carries NO stamina heal; the rest path adds that.
	if cast_seed == -1:
		cast_seed = master_seed                        # the characters do not change because the building did
	master_seed = randi()
	apartment_layouts.clear()
	anchor_items.clear()
	# The building rearranged: pending cross-floor pulls are stale now. The FIRES are not: they stay on their floors, as big and as beaten back as they were (fire_seed) —
	# wiping their spread here put a blaze back at full strength behind a player who had spent a canister on it.
	pending_stair_pulls.clear()
	# The seed re-rolled, so the old "left this floor" slots no longer map to anything.
	followed_away.clear()
	doors_ajar.clear()
	door_visits.clear()
	# Normal zombie memory/kills are keyed by seeded POSITION, so the re-rolled seed
	# orphans them (they naturally re-populate). But stair enemies and followers are keyed
	# by a POSITION-INDEPENDENT slot (`<floor>:stairwell:<choke>:<i>` / `followerR:<floor>`),
	# so a stale "killed"/remembered entry would wrongly suppress or mis-place the re-rolled
	# one after a shift — an enemy vanishing. Drop those slots so they re-populate cleanly.
	for k in killed_zombies.keys():
		var ks := str(k)
		if ks.contains(":stairwell:") or ks.contains(":flat_in:") or ks.begins_with("followerR:") or ks.begins_with("boss:"):
			killed_zombies.erase(k)
	for k in zombie_positions.keys():
		var kp := str(k)
		if kp.contains(":stairwell:") or kp.contains(":flat_in:") or kp.begins_with("followerR:") or kp.begins_with("boss:"):
			zombie_positions.erase(k)             # (a follower that came into a flat: the flat is a new one after the shift, and its origin slot is open again)
	retarget_cabinet_keys()          # the cabinets were dealt again: a cabinet key in the pack follows its floor's cabinet (or says it has none)


# Set when a pried crossing commits: the floor you ARRIVE on (floor_num-1). The
# destination corridor reads this to mill that floor's stairwell-side horde right
# at the stairwell you step out of, then clears it. -1 = normal arrival.
var pending_pry_arrival_floor: int = -1

# Cross-floor FOLLOWER: an enemy chasing you onto the stairs comes WITH you — the SAME
# node, not a copy. Captured on the departing floor (stairwell._capture_follower →
# enemy.begin_follow parks the live node on the SceneTree root, which survives both the
# seamless pan's adopt and a fade's change_scene), then re-homed into the arrival floor
# and set emerging (building_floors._spawn_follower). `follower_node` holds that live node
# in transit — TRANSIENT (a live ref, never saved; saves only happen at rest/merchant, so
# it's always null at save time). `follower_streak` counts how many floors it has chased
# you across in a row (the "whole way down" chase); reset when the chain breaks.
# `followed_away` holds the spawn_keys of enemies that LEFT their floor by following you,
# so their origin-floor slot never re-spawns a duplicate. SAVED (unlike follower_node): the
# follower lives on as a resident of the floor it reached, so a load must not re-seed it.
var follower_node: Node = null
var follower_streak: int = 0
var followed_away: Dictionary = {}

# THE STAIR FOLLOWER'S DELAY (owner 2026-12-03, a playtest: "when going upstairs or down, the enemy disappears off screen… it is scripted to follow you up, which incidentally happens far too quickly.
# That following up stairs should be a bit slower to occur so you think you're safe and then it comes. Not immediately"). A chaser on your heels when you take the stairs still comes with you (the same
# node, above), but it reaches the floor you arrive on only after this many seconds OF THAT FLOOR'S TIME: long enough to walk off believing you left it behind, short enough that it is still a chase.
# One roll per (floor, slot, run) on a fixed seed - the same answer on every reload (building_floors `_spawn_follower` rolls it, `_tick_follower` counts it down).
const STAIR_FOLLOW_MIN_DELAY := 4.0
const STAIR_FOLLOW_MAX_DELAY := 8.0


func stair_follow_delay(floor_num: int, origin: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "stairfollow" + str(floor_num) + origin + str(current_run))
	return rng.randf_range(STAIR_FOLLOW_MIN_DELAY, STAIR_FOLLOW_MAX_DELAY)

# How much stamina you have LEFT after wrenching a barricade open — a small
# exhausted floor (fraction of max), never a refresh. Tune the drain here.
const PRY_EXHAUST_FRACTION := 0.1


func cross_blocked_stair(choke_floor: int, arrival_floor: int, by_hand: bool = false) -> void:
	# Commit a crossing of a choked stairwell (blocks BOTH directions). `choke_floor` is the staircase's index (the upper
	# floor's down-stair); `arrival_floor` is the floor you step out onto (choke_floor-1 descending, current+1 ascending).
	# Opens the stairwell for the run either way. WHAT IT COSTS depends on how it was done (owner round 48i: "the building
	# shift shouldn't happen if the player has the crowbar too, because we already have it for if the player does so with bare
	# hands"; the pry itself is already long and loud on the departure floor):
	#   * CROWBAR - the crowbar (spent by the caller) was the price. Nothing else changes: the building does not shift, no rest slot
	#     is lost, you are not spent, nobody is mustered on the arrival floor; the caller takes the ordinary stair crossing.
	#   * BARE HANDS - the long, loud way, and the heavy one: the building shifts (enemies move — NO heal, so it is deliberately not
	#     billed as a rest), it costs one rest slot, you arrive SPENT (the OPPOSITE of a rest) and the arrival floor's dead are roused
	#     and converging on the stairwell you tore open (building_floors, `pending_pry_arrival_floor`).
	clear_stair_block(choke_floor)
	if not by_hand:
		return
	shift_building()
	# Cost exactly one rest opportunity: burn a banked rest if you have one, else
	# forfeit the next merchant-floor rest. Never both — a crossing is one slot.
	if rest_available:
		rest_available = false
	else:
		rest_forfeit_pending = true
	# Drain stamina to an exhausted floor. min() so it can only ever lower it
	# (a crossing never refreshes stamina or health), and the destination floor
	# reads WorldState.stamina on load so the bar comes up empty.
	stamina = minf(stamina, get_max_stamina() * PRY_EXHAUST_FRACTION)
	pending_pry_arrival_floor = arrival_floor
	add_run_trace("Tore a barricade apart with bare hands")


# --- Barricade keeper (STORY GROUNDWORK — full NPC/quest is a later pass) ----
# Some barricades were put up by a living survivor who is still on the floor and
# won't let you tear their wall down — a narrative beat (talk / threaten / maybe
# a fight) rather than a plain crowbar job. This is the deterministic predicate +
# the persisted resolution state future systems will hang off; nothing spawns an
# NPC or drives dialogue yet. Seeded per (floor, run): only an ACTIVE barricade
# can have a keeper, and a fraction of those do.
const BARRICADE_KEEPER_CHANCE := 0.30
# "floor:run" -> narrative state: "" not yet met, "met", "hostile", "cleared".
# Persisted per run.
var barricade_keeper_state: Dictionary = {}

# First-approach hazard warning (a one-time "danger ahead" beat): "floor:run:side"
# -> true once shown. Session-only UX, reset by new_game (not saved).
var hazard_approach_warned: Dictionary = {}

# A fire extinguisher mounted by the elevator on merchant floors (safety kit).
# "floor:run" -> true once placed, so it isn't re-spawned after being taken.
# Persisted per run.
var elevator_kit_placed: Dictionary = {}

# GUN CABINETS (owner round 20 — "a quest without saying it"): apartment id -> {"opened": "key" |
# "pry", "taken": bool}. Cross-run (a cabinet you opened stays open), saved, cleared by new_game.
var gun_cabinets: Dictionary = {}

# Elevator power. The building's lift runs on 3 fuses fitted at a maintenance-room
# fuse box (docs/MAINTENANCE_ELEVATOR.md). It's a single rationed charge: once
# powered the corridor elevator can be ridden ONCE (5 floors up/down), then it
# goes dark until 3 more fuses are fitted. Persists within a run (saved), reset by
# new_game. Not tied to a floor — you energised the whole shaft.
var elevator_powered: bool = false
# Fuses fitted into the box so far (0..3). Accumulates across visits — you can fit
# what you have and come back with the rest. At 3 the elevator powers on.
var elevator_fuses_loaded: int = 0
# How many floors one ride jumps, and the clamp bounds (lobby..hallway).
const ELEVATOR_JUMP := 5
const ELEVATOR_FUSES_NEEDED := 3
const ELEVATOR_MIN_FLOOR := 1
const ELEVATOR_MAX_FLOOR := 29


func power_elevator() -> void:
	elevator_powered = true


func fit_fuses_from_inventory() -> int:
	# Fit as many carried fuses as the box still needs; returns how many went in.
	# When the box fills (3) the elevator powers on. Called from the fuse box [E].
	if elevator_powered:
		return 0
	var need := ELEVATOR_FUSES_NEEDED - elevator_fuses_loaded
	var have := fuse_count()
	var fit: int = min(need, have)
	if fit <= 0:
		return 0
	consume_fuses(fit)
	elevator_fuses_loaded += fit
	if elevator_fuses_loaded >= ELEVATOR_FUSES_NEEDED:
		power_elevator()
	return fit


func can_ride_elevator() -> bool:
	return elevator_powered


func consume_elevator_power() -> void:
	# Spent on a ride: the lift goes dark until 3 more fuses are fitted.
	elevator_powered = false
	elevator_fuses_loaded = 0


func elevator_destination(direction: int) -> int:
	# direction: -1 = down (descend, toward the lobby), +1 = up. Clamped so a jump
	# near the ends lands on the last reachable floor instead of overshooting.
	var dest := current_floor + direction * ELEVATOR_JUMP
	return clampi(dest, ELEVATOR_MIN_FLOOR, ELEVATOR_MAX_FLOOR)


func hazard_warned(floor_num: int, side: String) -> bool:
	return hazard_approach_warned.get(str(floor_num) + ":" + str(current_run) + ":" + side, false)


func mark_hazard_warned(floor_num: int, side: String) -> void:
	hazard_approach_warned[str(floor_num) + ":" + str(current_run) + ":" + side] = true


func barricade_has_keeper(floor_num: int) -> bool:
	# A keeper exists only where a barricade currently stands (is_stair_blocked
	# already handles the floor-30/1 exemptions, the cleared state and the dev
	# override), and only for a seeded fraction of those.
	if not is_stair_blocked(floor_num):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "barricadekeeper" + str(floor_num) + str(current_run))
	return rng.randf() < BARRICADE_KEEPER_CHANCE


func get_barricade_keeper_state(floor_num: int) -> String:
	return barricade_keeper_state.get(str(floor_num) + ":" + str(current_run), "")


func set_barricade_keeper_state(floor_num: int, state: String) -> void:
	barricade_keeper_state[str(floor_num) + ":" + str(current_run)] = state


# Zombies must never end up stacked on top of each other — a huddle should read
# as a GROUP, not as one body hiding the others. Keep at least this much space
# between neighbours (roughly a body width).
const MIN_ZOMBIE_GAP := 74.0


func get_zombie_positions(count: int, rng: RandomNumberGenerator, min_x: float, max_x: float, y: float) -> Array:
	var xs: Array[float] = []
	var huddle = rng.randf() < 0.4
	if huddle and count > 1:
		var center_x = rng.randf_range(min_x + 100, max_x - 100)
		var radius = rng.randf_range(40, 120)
		for i in range(count):
			xs.append(clampf(center_x + rng.randf_range(-radius, radius), min_x, max_x))
	else:
		for i in range(count):
			xs.append(rng.randf_range(min_x, max_x))
	xs = _space_out(xs, min_x, max_x)
	var positions = []
	for x in xs:
		positions.append(Vector2(x, y))
	return positions


# --- Living-enemy memory ---------------------------------------------------
# A floor's zombies are re-seeded from the master seed every visit, so without
# this a zombie mid-chase snaps back to its spawn the moment you step onto the
# stairs or into an apartment — the "theme-park ride" reset. record_zombie
# snapshots a LIVE zombie's position/facing/health/alert into zombie_positions
# (keyed by its stable seed-derived spawn_key); apply_saved_zombie re-applies it
# onto a freshly spawned instance. Dead zombies are covered by killed_zombies;
# pan-backdrop scenery zombies are skipped so they can't overwrite real memory
# with their seeded pose. Position-only memory already existed for manual saves
# + apartments; this generalises it to every floor transition and every scene.
## `at`: remember it standing THERE instead of where it is (a stair follower that never got out, building_floors `_leave_pending_follower`: it is hidden, wherever it was parked).
func record_zombie(z: Node, at: Vector2 = Vector2.INF) -> void:
	if z == null or not is_instance_valid(z):
		return
	if z.is_dead or z.spawn_key == "" or z.is_in_group("pan_scenery"):
		return
	if z.is_in_group("stair_enemy") and bool(z.get("stair_mode")):
		return          # still on the stairs: seeded there again, from either floor (round 33 — building_floors.stair_enemy_here)
	var facing := false
	var spr = z.get_node_or_null("AnimatedSprite2D")
	if spr != null:
		facing = spr.flip_h
	var here: Vector2 = z.global_position if at == Vector2.INF else at
	if at == Vector2.INF and z.get("stair_mode") == true:
		here.y = float(z.get("_stair_plane_y"))      # coming out of a stairwell as the game is saved: remembered on the corridor, never half way up the steps
	var rec := {
		"x": snappedf(here.x, 1.0),
		"y": snappedf(here.y, 1.0),
		"facing": facing,
		"hp": z.current_hp,
		"alert": z.alert_timer,
	}
	# The balcony plane (scripts/enemy_plane.gd): remember WHICH line it was on. Mid-step it's
	# recorded as having arrived (never mid-air — there's no gravity to settle it on return).
	var climb = z.get("_plane_climb")
	var on_plane: bool = bool(z.get("on_balcony_plane")) if z.get("on_balcony_plane") != null else false
	if climb != null and int(climb) != 0:
		on_plane = int(climb) > 0
		rec["y"] = snappedf(float(z._plane_floor_y) - (BALCONY_GEO.RISE if on_plane else 0.0), 1.0)
	if z.has_meta("stair_floor"):
		rec["floor"] = int(z.get_meta("stair_floor"))     # a staircase enemy: which floor it stepped off onto (building_floors)
	if on_plane:
		rec["plane"] = true
		rec["plane_cx"] = float(z.balcony_center_x)
		rec["plane_floor_y"] = float(z._plane_floor_y)
	zombie_positions[z.spawn_key] = rec


# Re-apply a remembered zombie onto a fresh instance. Returns true if there was
# memory (so the caller can skip its fresh-spawn settle). Safe on old saves that
# stored x/y only — the extra fields default. Call after the zombie exists (its
# AnimatedSprite2D child is present from instantiate()).
func apply_saved_zombie(z: Node) -> bool:
	if z == null or z.spawn_key == "" or not zombie_positions.has(z.spawn_key):
		return false
	var s = zombie_positions[z.spawn_key]
	z.global_position = Vector2(
		float(s.get("x", z.global_position.x)),
		float(s.get("y", z.global_position.y)))
	if s.has("facing"):
		var spr = z.get_node_or_null("AnimatedSprite2D")
		if spr != null:
			spr.flip_h = bool(s["facing"])
	if s.has("hp"):
		z.current_hp = int(s["hp"])
	if s.has("alert"):
		z.alert_timer = float(s["alert"])
	if bool(s.get("plane", false)) and z.has_method("place_on_balcony"):
		z.place_on_balcony(float(s.get("plane_cx", z.global_position.x)), float(s.get("plane_floor_y", z.global_position.y + BALCONY_GEO.RISE)))
	return true


func _space_out(xs: Array[float], min_x: float, max_x: float) -> Array[float]:
	# Deterministic de-overlap: sort, push each neighbour right until it clears
	# the one before, then if that ran past the end, push the whole run back left.
	# Order-preserving and seed-stable, so spawn keys stay reproducible.
	if xs.size() < 2:
		return xs
	xs.sort()
	for i in range(1, xs.size()):
		if xs[i] - xs[i - 1] < MIN_ZOMBIE_GAP:
			xs[i] = xs[i - 1] + MIN_ZOMBIE_GAP
	var overflow: float = xs[xs.size() - 1] - max_x
	if overflow > 0.0:
		for i in range(xs.size()):
			xs[i] -= overflow
		# If the corridor simply cannot fit them all, spread evenly instead of
		# letting the front of the line pile up outside it.
		if xs[0] < min_x:
			var span: float = max_x - min_x
			var gap: float = span / float(maxi(xs.size() - 1, 1))
			for i in range(xs.size()):
				xs[i] = min_x + gap * float(i)
	return xs


func get_corpse_positions_for_floor(floor_num: int, scene_path: String, apartment_id: String = "") -> Array:
	var result = []
	for key in killed_zombies:
		var data = killed_zombies[key]
		# Tolerate partial entries (legacy saves / test fixtures) that omit scene
		# or coords — same defensiveness as get_world_drops_for_floor.
		if int(data.get("floor", -999)) == floor_num and str(data.get("scene", "")) == scene_path:
			if apartment_id != "" and data.get("apartment_id", "") != apartment_id:
				continue
			result.append({"pos": Vector2(data.get("x", 0.0), data.get("y", 0.0)), "type": data.get("type", "standard")})
	return result


func initialize_paradise_apartments() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "paradise")
	var count = rng.randi() % 3 + 1
	var all_apartments = []
	for floor_num in range(2, 30):
		for apt in ["01", "02", "03", "04", "05"]:
			all_apartments.append(str(floor_num) + apt)
	for i in range(all_apartments.size() - 1, 0, -1):
		var j = rng.randi() % (i + 1)
		var temp = all_apartments[i]
		all_apartments[i] = all_apartments[j]
		all_apartments[j] = temp
	paradise_apartments = all_apartments.slice(0, count)


func is_paradise_apartment(apartment_id: String) -> bool:
	return apartment_id in paradise_apartments


func get_room_type_for_anchor(anchor_name: String, apartment_id: String) -> String:
	var layout = get_apartment_layout(apartment_id)
	for room_type in layout:
		var anchors = get_anchors_for_room(room_type)
		if anchor_name in anchors:
			return room_type
	return ""


func get_anchors_for_room(room_type: String) -> Array:
	match room_type:
		"bedroom":
			return ["anchor_wall_left", "anchor_floor_underbed", "anchor_wall_right_lower", "anchor_bed_pillow", "anchor_wall_right_upper", "anchor_bedside"]
		"bathroom":
			return ["anchor_wall_sink", "anchor_basin_rim", "anchor_centre_toilet", "anchor_bath_left", "anchor_bath_right", "anchor_wall_shower", "anchor_floor_laundrybag"]
		"kitchen":
			return ["anchor_centre_fridge", "anchor_right_trashcan", "anchor_left_cupboard", "anchor_centre_cupboard", "anchor_centre_oven", "anchor_right_sink", "anchor_right_sinkcupboard"]
		"dining_room":
			return ["anchor_table_left", "anchor_table_right", "anchor_right_upperdrawers", "anchor_right_lowerdrawers"]
		"living_room":
			return ["anchor_left_bookshelf_upper", "anchor_centre_sofaleft", "anchor_centre_sofaright", "anchor_right_chair", "anchor_centre_coffeetable", "anchor_left_bookshelf_lower"]
		"study":
			return ["anchor_centre_bookcaseupper", "anchor_centre_bookcaselower", "anchor_centre_desk", "anchor_right_shelf"]
	return []


# Spawn-weight multiplier per item rarity (PROPERTY_SPAWN_RARITY: 1 = rare … 4 = junk) at full
# loot luck. A lucky character's pools lean toward rare kit and away from junk; unlucky = 1.0.
const LUCK_RARITY_WEIGHT := {1: 1.6, 2: 1.2, 3: 1.0, 4: 0.55}


func luck_weight(rarity: int) -> float:
	var luck: float = clampf(get_loot_luck(), 0.0, 1.0)
	if luck <= 0.0:
		return 1.0
	return lerpf(1.0, float(LUCK_RARITY_WEIGHT.get(rarity, 1.0)), luck)


# LOOT BY DEPTH (owner round 45, on floor 29: "more than three hammers… two knives, a baseball bat, a golf club, three fuses, two
# toolboxes, a screwdriver, two crowbars… two level 3 weapons. This is too much for level 29… Not sparse, but not plentiful").
# The pools and the per-node chance were the same at the top as in the basement, so the first floors out-paid the hardest ones. A
# floor's DEPTH runs 0 (floor 29 and up) to 1 (floor 15 and down): up top a node is less likely to hold anything
# (`loot_chance_scale`), the GEAR in the pool (weapons, fuses, toolbox, screwdriver, extinguisher) is rarer (`loot_gear_scale`), and one
# flat only ever hands out a few pieces of gear (`loot_gear_cap`). Junk, food, medicine, money and ammo are left alone, as are
# the crowbar (the barricade tool — a stairwell must stay passable) and the keys. Pure functions of the floor; the rolls stay seeded.
const LOOT_DEPTH_SPAN := 14.0           # floors from 29 down to full loot
const LOOT_CHANCE_TOP := 0.70           # × the per-node chance on floor 29
const LOOT_GEAR_TOP := 0.60             # × a gear item's weight on floor 29 (0.40 until 2026-12-26: seven buildings in eight had no weapon behind an open door there)
const LOOT_GEAR_CAP_TOP := 1            # gear pieces one flat may hold: floors 25-29
const LOOT_GEAR_CAP_UPPER := 2          # floors 17-24; deeper = no cap


func loot_depth(floor_num: int) -> float:
	return clampf(float(29 - floor_num) / LOOT_DEPTH_SPAN, 0.0, 1.0)


func loot_chance_scale(floor_num: int) -> float:
	return lerpf(LOOT_CHANCE_TOP, 1.0, loot_depth(floor_num))


func loot_gear_scale(floor_num: int) -> float:
	return lerpf(LOOT_GEAR_TOP, 1.0, loot_depth(floor_num))


func loot_gear_cap(floor_num: int) -> int:
	if floor_num >= 25:
		return LOOT_GEAR_CAP_TOP
	if floor_num >= 17:
		return LOOT_GEAR_CAP_UPPER
	return 99


## Gear = what makes a character stronger rather than what keeps them going: any weapon, a fuse, a toolbox, the extinguisher.
## (The crowbar is deliberately NOT gear here — see above — and nor, since 2026-12-26, is the screwdriver.)
func is_gear_item(item_id: String) -> bool:
	var d: Dictionary = ItemData.get_item(item_id)
	if d.is_empty() or d.get("is_crowbar", false) or (d.get("can_force_lock", false) and not d.get("is_weapon", false)):
		return false                 # (the crowbar and the screwdriver OPEN things: they are never thinned up top, and never take the place of a weapon under a flat's cap)
	return bool(d.get("is_weapon", false) or d.get("is_fuse", false) or d.get("can_repair", false) \
			or d.get("is_extinguisher", false))


# WHAT A DOOR IS WORTH (owner 2026-12-22: "I rarely need to go into barricaded flats meaning a balance change is needed. Less high profile items and weapons being found in
# unlocked apartments. They can still be there but certainly a higher percent chance of better loot and building loot in barricaded apartments"). By the door the flat had BEFORE the
# player broke in (`door_was`):
#   gear   x the weight of weapons        build  x the weight of BUILDING items (`is_building_item`)        junk  x the weight of junk
#   fuse   the same for Fuses: moved behind barricades, but the building's total stays level (owner 2026-12-22: "not enough that players have more potential to ride the elevators")
#   chance the least share of nodes that hold anything (0 = the run's own)        cap  extra gear pieces on top of the floor's cap (`loot_gear_cap`)
# 2026-12-26 (owner: "we do need to increase the rates of weapons in those rooms too"): the weapons behind open and shut doors were 0.5 / 0.75 of the plain odds; the building items stay thinned.
# A barricaded flat that would have dealt no gear at all always holds one piece (`room._stock_barricaded_flat`): nobody tears a barricade down for nothing.
# A breached flat keeps the plain odds: its leader carries the reward. Floors 28-29 keep the plain odds behind open doors: a fresh character arrives there with nothing.
const DOOR_LOOT := {
	"open": {"gear": 1.0, "build": 0.5, "fuse": 0.25, "junk": 1.0, "chance": 0.0, "cap": 0},
	"shut": {"gear": 1.1, "build": 0.75, "fuse": 0.5, "junk": 1.0, "chance": 0.0, "cap": 0},
	"locked": {"gear": 1.25, "build": 1.25, "fuse": 1.0, "junk": 0.8, "chance": 0.50, "cap": 0},
	"barricaded": {"gear": 2.0, "build": 3.0, "fuse": 1.75, "junk": 0.4, "chance": 0.62, "cap": 2},
	"breached": {"gear": 1.0, "build": 1.0, "fuse": 1.0, "junk": 1.0, "chance": 0.0, "cap": 0},
}
const DOOR_LOOT_GRACE_FLOOR := 28


func _note_door_was(apartment_id: String, new_state: int) -> void:
	var old: int = get_door_state(apartment_id)
	if old != new_state and old != DoorState.OPEN and not door_was.has(apartment_id):
		door_was[apartment_id] = old


## The flat on floor 30 where this run's character finds a first weapon (room._arm_opening_flat): one of the open ones, "" in the tutorial (it hands out its own).
const OPENING_ARMS := ["002", "012", "013", "014"]      # hammer, golf club, cricket bat, baseball bat: plain, blunt, common


func opening_arm_flat() -> String:
	if is_first_run:
		return ""
	var open: Array = ["3002", "3003", "3004", "3005"].filter(func(a): return get_door_state(a) == DoorState.OPEN and apartment_fire_stage(30, int(a.right(1))) < 0)
	return "" if open.is_empty() else str(open[posmod(hash(str(master_seed) + "armflat" + str(current_run)), open.size())])


func door_loot_tier(apartment_id: String) -> String:
	var now: int = get_door_state(apartment_id)
	if now == DoorState.BREACHED:
		return "breached"
	match int(door_was.get(apartment_id, now)):
		DoorState.BARRICADED_FORCEABLE, DoorState.BARRICADED_LOCKED:
			return "barricaded"
		DoorState.SHUT_LOCKED:
			return "locked"
		DoorState.SHUT_FORCEABLE:
			return "shut"
	return "open"


func door_loot(apartment_id: String, key: String) -> float:
	var row: Dictionary = DOOR_LOOT[door_loot_tier(apartment_id)]
	var v := float(row[key])
	if v < 1.0 and key in ["gear", "build", "fuse"] and _apartment_floor(apartment_id) >= DOOR_LOOT_GRACE_FLOOR:
		return 1.0
	return v


## What you use on the BUILDING rather than on the things in it: fuses, the crowbar, toolboxes, screwdrivers, extinguishers, rope.
func is_building_item(item_id: String) -> bool:
	var d: Dictionary = ItemData.get_item(item_id)
	return bool(d.get("is_fuse", false) or d.get("is_crowbar", false) or d.get("can_repair", false) or d.get("can_force_lock", false) or d.get("is_extinguisher", false)) \
			and not bool(d.get("is_weapon", false)) or item_id == "018"


## A pool weight's share for the flat's door. The crowbar is never made rarer (a stairwell must stay passable).
func door_loot_weight(apartment_id: String, item_id: String) -> float:
	var d: Dictionary = ItemData.get_item(item_id)
	if d.get("is_fuse", false):
		return door_loot(apartment_id, "fuse")
	if is_building_item(item_id):
		var b := door_loot(apartment_id, "build")
		return maxf(b, 1.0) if d.get("is_crowbar", false) or d.get("can_force_lock", false) else b      # (what opens a way is never made rarer)
	if d.get("is_weapon", false):
		return door_loot(apartment_id, "gear")
	if d.get("is_junk", false):
		return door_loot(apartment_id, "junk")
	return 1.0


func get_items_for_anchor(anchor_name: String, apartment_id: String, room_type: String = "") -> Array:
	# room_type: the module the node lives in, when the caller knows it (room.gd does). A module ART
	# VARIANT places its own nodes on its own furniture under names of its own, which the fixed
	# per-type name list below can't know — without this they'd silently never hold loot.
	if room_type == "":
		room_type = get_room_type_for_anchor(anchor_name, apartment_id)
	if room_type == "":
		return []
	var valid_items = []
	var spawn_pools = ItemData.room_spawn_pools
	for item_name in spawn_pools:
		var pool = spawn_pools[item_name]
		var weight = float(pool.get(room_type, 0))
		if weight <= 0.0:
			continue
		var item_id = ItemData.get_item_id_by_name(item_name)
		if item_id == "":
			continue
		# Cans get the CAN_SCAVENGE_BOOST. The pool is integer-copy based, so the
		# fractional part becomes one extra copy at that probability — seeded per
		# anchor so re-entering the room is stable. Every other item's weight is a
		# whole number, so its frac is 0 and it behaves exactly as before.
		if item_id == "005":
			weight *= CAN_SCAVENGE_BOOST
		elif item_id == "008" and room_type == "bedroom":
			# Bedrooms are the place to find clothes — bump the odds there so
			# gathering three (for a clothes-rope) isn't a slog.
			weight *= CLOTHES_BEDROOM_BOOST
		# Character LUCK (The Nurse): rare finds likelier, junk rarer. Pool contents only, so
		# the seeded draw at the call site stays deterministic.
		weight *= luck_weight(int(ItemData.get_item(item_id).get("rarity", 3)))
		# Depth: gear is rarer up top (see LOOT BY DEPTH). Pool contents only, like luck — the seeded draw stays deterministic.
		if is_gear_item(item_id):
			weight *= loot_gear_scale(_apartment_floor(apartment_id))
		# The toolbox is half as common from floor 25 down (the descent ramp: the full weight above, a straight line between).
		if item_id == "019":
			weight *= toolbox_pool_scale(_apartment_floor(apartment_id))
		if item_id == "020":
			weight *= QuestLift.fuse_boost(_apartment_floor(apartment_id))      # (quest 004: he is waiting for them)
		weight *= door_loot_weight(apartment_id, item_id)            # what the door was worth breaking down for
		var whole = int(floor(weight))
		for i in range(whole):
			valid_items.append(item_id)
		var frac = weight - float(whole)
		if frac > 0.0:
			var rng = RandomNumberGenerator.new()
			rng.seed = hash(str(master_seed) + "canfrac" + apartment_id + anchor_name + item_id)
			if rng.randf() < frac:
				valid_items.append(item_id)
	return valid_items


# High enemy density means the player will likely burn through weapons and ammo
# in the fight, so weight the pool toward weapons and bullets, and thin out junk.
# `tier` scales the effect: 0 = quiet room (no change), 1-3 = increasing density.
# Deterministic — only changes pool contents, not the RNG draw sequence at the call site.
func get_items_for_anchor_weighted(anchor_name: String, apartment_id: String, tier: int, room_type: String = "") -> Array:
	var base = get_items_for_anchor(anchor_name, apartment_id, room_type)
	if tier <= 0 or base.is_empty():
		return base

	var extra_combat_copies = tier        # weapons/ammo duplicated this many times
	var keep_junk = tier < 3              # at the highest tier, drop junk entirely

	var weighted = []
	for item_id in base:
		var d = ItemData.get_item(item_id)
		if d.get("is_junk", false):
			# Thin junk: include roughly half (or none at top tier).
			if keep_junk and (weighted.size() % 2 == 0):
				weighted.append(item_id)
			continue
		weighted.append(item_id)
		if d.get("is_weapon", false) or d.get("is_ammo", false):
			for i in range(extra_combat_copies):
				weighted.append(item_id)

	# Guard against an all-junk room thinning to empty.
	if weighted.is_empty():
		return base
	return weighted


func set_anchor_item(apartment_id: String, anchor_name: String, item_id: String) -> void:
	var key = apartment_id + ":" + anchor_name
	anchor_items[key] = item_id


func get_anchor_item(apartment_id: String, anchor_name: String) -> String:
	var key = apartment_id + ":" + anchor_name
	return anchor_items.get(key, "")


func clear_anchor_item(apartment_id: String, anchor_name: String) -> void:
	var key = apartment_id + ":" + anchor_name
	anchor_items.erase(key)
	anchor_amounts.erase(key)


func set_anchor_amount(apartment_id: String, anchor_name: String, amount: int) -> void:
	anchor_amounts[apartment_id + ":" + anchor_name] = amount


func get_anchor_amount(apartment_id: String, anchor_name: String) -> int:
	# 0 = unset (roll a random bundle).
	return int(anchor_amounts.get(apartment_id + ":" + anchor_name, 0))


# ============================================================
# DOOR SYSTEM
# ============================================================

func _get_door_weights(run_num: int) -> Array:
	match run_num:
		1: return [0, 40, 28, 14, 10, 8]
		2: return [0, 30, 24, 16, 12, 18]
		3: return [0, 22, 20, 16, 12, 30]
	return [0, 40, 28, 14, 10, 8]


# BREACH ROOMS ONLY FROM FLOOR 24 DOWN (owner round 45: "breaches only really begin to appear from floors 24 and down" — the
# opening floors are a fresh character's first look at the building, and a breach flat costs ~10x the health of any other). A
# breach that a roll (or a later run's decay) would put higher up is just a door that is shut and forceable.
const BREACH_TOP_FLOOR := 24


func _no_high_breach(floor_num: int, state: int, apartment_id: String = "") -> int:
	if state == DoorState.BREACHED and (floor_num > BREACH_TOP_FLOOR or (apartment_id != "" and apartment_span(apartment_id) < 3)):
		return DoorState.SHUT_FORCEABLE
	return state


## An old save may hold a breach above the line (or in a two-room flat); it becomes a shut door the way a new roll would (called by load).
func _drop_high_breaches() -> void:
	for apt in door_states.keys():
		if int(door_states[apt]) == DoorState.BREACHED and not _fits_breach(str(apt)):
			door_states[apt] = DoorState.SHUT_FORCEABLE


func _pick_door_state(rng: RandomNumberGenerator, weights: Array) -> int:
	var total = 0
	for w in weights:
		total += w
	var roll = rng.randi() % total
	var cumulative = 0
	for i in range(weights.size()):
		cumulative += weights[i]
		if roll < cumulative:
			return i
	return DoorState.SHUT_FORCEABLE


func seed_floor_door_states(floor_num: int) -> void:
	# Floor 30 is the tutorial floor — door states are hardcoded, never randomised
	if floor_num == 30:
		if not door_states.has("3002"):
			door_states["3002"] = DoorState.SHUT_LOCKED
		if not door_states.has("3003"):
			door_states["3003"] = DoorState.OPEN
		if not door_states.has("3004"):
			door_states["3004"] = DoorState.BARRICADED_LOCKED
		if not door_states.has("3005"):
			door_states["3005"] = DoorState.OPEN
		floor_states_seeded[30] = true
		return

	if floor_states_seeded.get(floor_num, false):
		return
	floor_states_seeded[floor_num] = true

	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "doors" + str(floor_num) + str(current_run))

	var apartments = []
	for i in range(1, 6):
		apartments.append(str(floor_num) + "0" + str(i))

	for i in range(apartments.size() - 1, 0, -1):
		var j = rng.randi() % (i + 1)
		var temp = apartments[i]
		apartments[i] = apartments[j]
		apartments[j] = temp

	var open_count = 1 + (rng.randi() % 2)
	for i in range(open_count):
		var apt_id = apartments[i]
		if not door_states.has(apt_id):
			door_states[apt_id] = DoorState.OPEN

	var weights = _get_door_weights(current_run)
	for i in range(open_count, apartments.size()):
		var apt_id = apartments[i]
		if not door_states.has(apt_id):
			door_states[apt_id] = _no_high_breach(floor_num, _pick_door_state(rng, weights), apt_id)
	_ensure_cabinet_key_room(floor_num)


func get_door_state(apartment_id: String) -> int:
	var floor_num = int(apartment_id.left(apartment_id.length() - 2))
	seed_floor_door_states(floor_num)
	return door_states.get(apartment_id, DoorState.SHUT_FORCEABLE)


func set_door_state(apartment_id: String, state: int) -> void:
	# A locked door about to open: settle whether someone lives behind it FIRST — the pick needs the
	# door still locked (resident_for), and the player walks in right after.
	if door_states.get(apartment_id, -1) in [DoorState.SHUT_LOCKED, DoorState.BARRICADED_LOCKED] \
			and not (state in [DoorState.SHUT_LOCKED, DoorState.BARRICADED_LOCKED]):
		resident_for(apartment_id)
	_note_door_was(apartment_id, state)
	door_states[apartment_id] = state


func consume_key_for_apartment(apartment_id: String) -> void:
	door_keys_consumed[apartment_id] = true
	set_door_state(apartment_id, DoorState.OPEN)


func mutate_door_states_for_new_run() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "mutate" + str(current_run))

	for apt_id in door_states.keys():
		var state = door_states[apt_id]
		var roll = rng.randf()
		var may_breach: bool = _may_breach(str(apt_id))     # (the roll is drawn either way: the sequence is unchanged)

		match state:
			DoorState.SHUT_FORCEABLE:
				if roll < 0.15 and may_breach:
					door_states[apt_id] = DoorState.BREACHED
			DoorState.SHUT_LOCKED:
				if roll < 0.12:
					if may_breach:
						door_states[apt_id] = DoorState.BREACHED
				elif roll < 0.14:
					door_states[apt_id] = DoorState.SHUT_FORCEABLE
			DoorState.BARRICADED_FORCEABLE:
				if roll < 0.20:
					door_states[apt_id] = DoorState.SHUT_FORCEABLE
				elif roll < 0.25 and may_breach:
					door_states[apt_id] = DoorState.BREACHED
			DoorState.BARRICADED_LOCKED:
				if roll < 0.15:
					door_states[apt_id] = DoorState.SHUT_LOCKED
				elif roll < 0.20 and may_breach:
					door_states[apt_id] = DoorState.BREACHED
			DoorState.OPEN:
				pass
			DoorState.BREACHED:
				pass

	floor_states_seeded.clear()
	barricade_progress.clear()


func is_locked_apartment(apartment_id: String) -> bool:
	var state = get_door_state(apartment_id)
	return state == DoorState.SHUT_LOCKED or state == DoorState.BARRICADED_LOCKED


func was_key_opened(apartment_id: String) -> bool:
	return door_keys_consumed.get(apartment_id, false)


const BREACH_PACK_FACTOR := 0.7          # of the original 4..9 (owner round 45: -30%)
const BREACH_PACK_MIN := 3


func get_breached_room_enemies(apartment_id: String, min_x: float, max_x: float, y: float) -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "breached" + apartment_id + str(current_run))

	# Owner round 45: "reduce enemy number in breaches by 30%" — the roll (4..9) is drawn as before, then scaled, so a slot that
	# still exists keeps its place and its spawn key (a kill recorded in an earlier game still matches).
	var raw_count: int = 4 + (rng.randi() % 6)
	var count: int = maxi(BREACH_PACK_MIN, roundi(float(raw_count) * BREACH_PACK_FACTOR))

	var enemies = []
	# The layout below was tuned for a 320 px module (a flat 880 px between the dead's limits); a 240 px module makes the flat 25 % shorter, so the pack's own extent shrinks by the
	# same ratio and still sits at the far end — otherwise it would reach back towards the door (the draws are the same, only the scale changes: a spawn key still matches).
	var k: float = float(ModuleGeo.WIDTH) / 320.0
	var center_x = rng.randf_range(min_x + 60.0 * k, min_x + 200.0 * k)
	var spread = rng.randf_range(60.0 * k, 200.0 * k)
	# Owner round 45: "I entered a breach and immediately five enemies… were walking like a conga line straight toward me". The pack
	# always stood at the LEFT end, so a flat entered from the left put the player down among them (a standard senses 100 px, and a
	# lunge alerts every body within 170 — one sighting started the whole line). It now lives at the FAR end from the front door:
	# the layout above is mirrored for a left-hand entrance, so the nearest body is ~490 px (> every detection range but the spitter's
	# 320) from where the player arrives, and they come only once you've crossed the room — or made a noise.
	var from_left: bool = get_entrance_side(apartment_id) == "left"

	for i in range(count):
		var pos_x = clamp(center_x + rng.randf_range(-spread, spread), min_x, max_x)
		if from_left:
			pos_x = (min_x + max_x) - pos_x
		enemies.append({
			"type": "zombie_standard",
			"position": Vector2(pos_x, y)
		})

	return enemies


# ============================================================
# THE DEAD (owner round 21c — "sporadically there should be bodies across the building found on floors
# and in apartments"): the residents who didn't make it, as art, never enemies. Seeded per place + run,
# so a flat or a corridor looks the same every visit in a run; more of them later in the day.
#   * a BREACHED flat tells what happened in it (room.gd breach_nest_roles): the front door's room
#     shows the flight, and the resident was caught either further into that room or in the next.
#   * an ORDINARY flat now and then has one of the dead in one room (apartment_corpse).
#   * a corridor may have one or two lying by the wall (corridor_decals.dead_plan).
const APARTMENT_CORPSE_CHANCE := {1: 0.10, 2: 0.16, 3: 0.22}
# What the dead had on them (room.gd _setup_dead_bodies): often nothing — they ran with what they had.
const DEAD_EMPTY_CHANCE := 0.5
const DEAD_POCKETS := {"033": 5, "031": 3, "006": 3, "010": 2, "009": 2, "015": 1, "001": 1, "016": 1, "030": 1, "021": 1}
const DEAD_SEARCH_LINES := [
	"You go through a stranger's pockets. You try not to look at their face.",
	"Sorry. I'm sorry.",
	"Their eyes are open. You close them first.",
	"You feel sick. You search anyway.",
	"Somebody's mum. Somebody's kid. You check the pockets.",
	"Nobody's coming back for this. You tell yourself that twice.",
]


func dead_body_loot(apartment_id: String, anchor_name: String) -> Dictionary:
	# {} = empty pockets, else {"item": id} — seeded per body, stable
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "deadloot" + apartment_id + anchor_name)
	if rng.randf() < DEAD_EMPTY_CHANCE:
		return {}
	var total := 0
	for k in DEAD_POCKETS:
		total += int(DEAD_POCKETS[k])
	var r := rng.randi_range(1, total)
	for k in DEAD_POCKETS:
		r -= int(DEAD_POCKETS[k])
		if r <= 0:
			return {"item": k}
	return {}


func dead_search_line(anchor_name: String) -> String:
	return DEAD_SEARCH_LINES[posmod(hash(str(master_seed) + anchor_name + str(current_floor)), DEAD_SEARCH_LINES.size())]


func breach_story_split(apartment_id: String) -> bool:
	# true = fled the door's room and was caught in the NEXT one; false = caught in the door's room
	return posmod(hash(str(master_seed) + "breach_story" + apartment_id), 100) < 55


func apartment_corpse(apartment_id: String) -> Dictionary:
	# {} or {"slot": 0..2, "side": "l"/"r"}: one of the dead in an ordinary flat this run. Never in a
	# breached flat (it has its own story), a blazing or charred one (burnt corpses there), or on
	# Floor 30's first morning (the tutorial flats).
	var f := _apartment_floor(apartment_id)
	if f <= 0 or f >= 30 or get_door_state(apartment_id) == DoorState.BREACHED:
		return {}
	var col := int(apartment_id.substr(apartment_id.length() - 2))
	if apartment_fire_stage(f, col) in [FIRE_BLAZE, FIRE_CHARRED]:
		return {}
	var h := posmod(hash(str(master_seed) + "apt_dead" + apartment_id + str(current_run)), 10000)
	if float(h) / 10000.0 >= float(APARTMENT_CORPSE_CHANCE.get(current_run, 0.1)):
		return {}
	@warning_ignore("integer_division")
	return {"slot": (h / 7) % apartment_span(apartment_id), "side": "l" if (h / 3) % 2 == 0 else "r"}


# ============================================================
# RESIDENTS (owner round 32 — "populate some of the locked door rooms with NPCs. We want them to shout
# at the player when inside demanding the player leaves, moving towards, running around, even
# threatening with weapons. If player scavenges items, NPCs can beg not to, might get violent, or offer
# to trade"). A survivor holed up behind a LOCKED door (scripts/resident_npc.gd). Picked per (flat, run)
# while the door is still locked — `set_door_state` settles it the moment the lock gives — and kept in
# `residents` (saved; a new run is a new key, so a new roll). Their lines: data/npc_dialogue.json.
# ============================================================
const RESIDENT_CHANCE := {1: 0.45, 2: 0.35, 3: 0.25}     # of the still-LOCKED flats, per run (survivors dwindle)
const RESIDENT_TEMPERS := {
	1: {"scared": 45, "trader": 30, "hostile": 25},
	2: {"scared": 35, "trader": 30, "hostile": 35},
	3: {"scared": 25, "trader": 25, "hostile": 50},
}
const RESIDENT_HP := {"scared": 3, "trader": 4, "hostile": 5}
const RESIDENT_HOSTILE_WEAPONS := ["014", "013", "017", "012", "002", "001"]
const RESIDENT_SIDE_WEAPONS := ["001", "002", "014"]     # what a scared / trader resident might keep to hand
# What a resident has to trade (and what's in their pockets): id -> [weight, min amount, max amount].
const RESIDENT_GOODS := {
	"006": [5, 0, 0], "007": [2, 0, 0], "010": [4, 0, 0], "005": [4, 0, 0], "016": [4, 3, 6],
	"011": [2, 0, 0], "021": [2, 0, 0], "034": [2, 0, 0], "018": [1, 0, 0], "020": [1, 0, 0],
	"019": [1, 0, 0], "035": [1, 0, 0], "036": [1, 0, 0],
}
var residents: Dictionary = {}     # "apt:run" -> record (see _roll_resident), or {"none": true}
var dev_residents: int = 0         # F1: 0 = normal, 1 = every locked flat, 2 scared, 3 hostile, 4 trader (not saved)
const DEV_RESIDENT_TEMPERS := ["", "", "scared", "hostile", "trader"]


func _resident_key(apartment_id: String) -> String:
	return "%s:%d" % [apartment_id, current_run]


## A flat where a resident could be: a LOCKED door (still locked — see set_door_state), never Floor 30
## (the tutorial's fixed rooms + the opener's 3001), never a flat on fire.
func resident_eligible(apartment_id: String) -> bool:
	var f := _apartment_floor(apartment_id)
	if f <= 0 or f >= 30:
		return false
	if not is_locked_apartment(apartment_id):
		return false
	if revenants.has(apartment_id):
		return false                 # the one who lived here is back, and not as themselves
	return apartment_fire_stage(f, int(apartment_id.substr(apartment_id.length() - 2))) < 0


## The resident of this flat this run ({} = nobody). Stable once settled, whatever the door does after.
func resident_for(apartment_id: String) -> Dictionary:
	var k := _resident_key(apartment_id)
	if residents.has(k):
		var r: Dictionary = residents[k]
		if not r.get("none", false):
			return r
		if dev_residents == 0 or not resident_eligible(apartment_id):
			return {}
	var friend := ResidentWord.still_there(apartment_id)
	if not friend.is_empty() and apartment_fire_stage(_apartment_floor(apartment_id), int(apartment_id.right(2))) < 0:
		residents[k] = friend
		return friend
	if not resident_eligible(apartment_id):
		return {}
	var rec := _roll_resident(apartment_id)
	residents[k] = rec if not rec.is_empty() else {"none": true}
	return rec


## A living resident (not killed this run).
func has_live_resident(apartment_id: String) -> bool:
	var r := resident_for(apartment_id)
	return not r.is_empty() and not bool(r.get("dead", false))


func _roll_resident(apartment_id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "resident" + apartment_id + str(current_run))
	rng.randi()        # near-identical keys seed near-identical first draws (see apartment_riser): skip one
	var run := clampi(current_run, 1, 3)
	if rng.randf() >= float(RESIDENT_CHANCE[run]) and dev_residents == 0:
		return {}
	var temper: String = DEV_RESIDENT_TEMPERS[clampi(dev_residents, 0, 4)]
	if temper == "":
		temper = _weighted_key(RESIDENT_TEMPERS[run], rng)
	var weapon := ""
	match temper:
		"hostile":
			weapon = RESIDENT_HOSTILE_WEAPONS[rng.randi() % RESIDENT_HOSTILE_WEAPONS.size()]
		"scared":
			if rng.randf() < 0.35:
				weapon = "001"
		_:
			if rng.randf() < 0.5:
				weapon = RESIDENT_SIDE_WEAPONS[rng.randi() % RESIDENT_SIDE_WEAPONS.size()]
	var looks: Array = NeighbourRig.pool()
	var look: int = looks[rng.randi() % looks.size()]
	var goods: Array = []
	var n_goods: int = (1 + rng.randi() % 2) if temper == "trader" else (1 if rng.randf() < 0.5 else 0)
	for i in n_goods:
		var w := {}
		for id in RESIDENT_GOODS:
			w[id] = int(RESIDENT_GOODS[id][0])
		var gid := _weighted_key(w, rng)
		var lo: int = RESIDENT_GOODS[gid][1]
		var hi: int = RESIDENT_GOODS[gid][2]
		goods.append({"id": gid, "amount": rng.randi_range(lo, hi) if hi > 0 else 0})
	var rec := {
		"temper": temper, "look": look, "weapon": weapon, "goods": goods,
		"hp": int(RESIDENT_HP[temper]), "dead": false, "x": -1.0, "spot": rng.randf(),
		"violent": false, "warned": 0, "traded": false, "met": 0,
		"lash": rng.randf() < 0.4,        # a scared one who snaps when cornered
		"turn": rng.randf() < 0.5,        # a trader who turns on you if robbed after an offer
		"searches": 0,
	}
	rec["script"] = _pick_resident_script(temper, rng)
	return rec


## The owner's SCRIPTED residents (npc_dialogue.json "scripts.<temper>.<run>": id -> [enter, 1st search, 2nd
## search]): one per resident, never one already given to another resident this run while unused ones remain.
## "" = no scripts for this temper / run (the line pools apply).
func _pick_resident_script(temper: String, rng: RandomNumberGenerator) -> String:
	var pool = resident_lines().get("scripts", {}).get(temper, {}).get(str(clampi(current_run, 1, 3)), {})
	if not (pool is Dictionary) or pool.is_empty():
		return ""
	var ids: Array = pool.keys()
	ids.sort()
	var used := {}
	var suffix := ":%d" % current_run
	for k in residents:
		if str(k).ends_with(suffix) and residents[k] is Dictionary:
			used[str(residents[k].get("script", ""))] = true
	var free: Array = ids.filter(func(i): return not used.has(str(i)))
	var from: Array = free if not free.is_empty() else ids
	return str(from[rng.randi() % from.size()])


## A resident's three scripted lines ([] = none).
func resident_script_lines(rec: Dictionary) -> Array:
	var id := str(rec.get("script", ""))
	if id == "":
		return []
	var l = resident_lines().get("scripts", {}).get(str(rec.get("temper", "")), {}).get(str(clampi(current_run, 1, 3)), {}).get(id, [])
	return l if l is Array and l.size() >= 3 else []


func _weighted_key(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in weights:
		total += int(weights[k])
	var r := rng.randi_range(1, maxi(total, 1))
	for k in weights:
		r -= int(weights[k])
		if r <= 0:
			return str(k)
	return str(weights.keys()[0])


## Write back the live state of a resident (resident_npc.gd calls this as it changes).
func update_resident(apartment_id: String, fields: Dictionary) -> void:
	var k := _resident_key(apartment_id)
	if not residents.has(k) or residents[k].get("none", false):
		return
	for f in fields:
		residents[k][f] = fields[f]


static var _resident_lines: Dictionary = {}

## The resident dialogue (data/npc_dialogue.json), loaded once. Owner-authored.
static func resident_lines() -> Dictionary:
	if _resident_lines.is_empty():
		var path := "res://data/npc_dialogue.json"
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				_resident_lines = parsed
	return _resident_lines


## What you hear at the door of a flat with someone alive in it ("" = nothing special).
func resident_listen_line(apartment_id: String) -> String:
	if not has_live_resident(apartment_id):
		return ""
	var t: String = resident_for(apartment_id).get("temper", "scared")
	return str(resident_lines().get("listen", {}).get(t, "Someone's in there. Alive."))


# SURVIVORS (owner round 39 — "populate the building with NPCs in contextually appropriate areas… some may be
# cowering, others may also have weapons like our player, and use their AI to fight… half damage of the player").
# Who is alive in the corridors and the open flats, and where: scripts/survivor_plan.gd rolls and SETTLES a record
# per (place, run) into this dict (saved, cleared by new_game); scripts/survivor.gd is the person. Their moves and
# fights are docs/NPC_AI.md. A killed survivor stays dead for the run (and is remembered by the quest system).
var survivors: Dictionary = {}     # "f17:defender:r1" / "1703:hider:r1" -> record (SurvivorPlan._roll), or {"none": true}
var dev_survivors: int = 0         # F1: 0 = normal, 1 = every eligible slot holds one, 2 = …and every eligible place has a RESCUE on (not saved)


## Write back what a survivor is doing so re-entry, a pan backdrop and a save all see the same person.
func update_survivor(key: String, fields: Dictionary) -> void:
	if not survivors.has(key) or survivors[key].get("none", false):
		return
	for f in fields:
		survivors[key][f] = fields[f]


# HAVENS (owner round 42 — "if you help them they should persist… in run 3 that floor should be a safe haven with no enemies. Helping
# survivors helps the player and helps the building"). A place whose survivor the PLAYER stood by — a fighting one they backed up
# (`Survivor._helped`), or one shouting for help they saved (`Survivor._rescued`) — is remembered here for the rest of the
# playthrough (cross-run, saved, cleared by new_game). From the NEXT run on (`current_run > run`, never the run it was earned in: the
# floor's dead are already seeded), a corridor haven's floor holds NO corridor dead, no stair enemies on its two staircases and no
# boss, and a flat haven (a rescued hider's) holds none of the dead inside. The survivor themselves is scripts/survivor_plan.gd's job.
# Only the player's intervention writes here — never a survivor's own fight, never the player arriving late (NPC_AI.md).
var havens: Dictionary = {}        # "f26" (a corridor floor) / "1703" (a flat) -> {"run", "kind": "post"|"rescue", "floor", "apt", "snap"}


## Remember a helped place. The first record for a place wins; false = nothing recorded (already held, or no run left to be quiet for).
func note_haven(place: String, info: Dictionary) -> bool:
	if place == "" or havens.has(place) or current_run >= RUN_NAMES.size():
		return false
	var h := info.duplicate(true)
	h["run"] = current_run
	havens[place] = h
	return true


func haven_info(place: String) -> Dictionary:
	var h = havens.get(place, {})
	return h if h is Dictionary else {}


## Is this corridor floor a safe haven NOW (earned in an earlier run)?
func haven_floor(floor_num: int) -> bool:
	var h := haven_info("f%d" % floor_num)
	return (not h.is_empty() and current_run > int(h.get("run", 99))) or QuestBaby.safe_floor(floor_num)


## The same for one flat (a rescued hider's).
func haven_flat(apartment_id: String) -> bool:
	var h := haven_info(apartment_id)
	return (not h.is_empty() and current_run > int(h.get("run", 99))) or QuestBaby.safe_floor(_apartment_floor(apartment_id)) or QuestWalk.safe_flat(apartment_id)


# QUESTS (owner round 39 — "let's start on quest mechanics"; scripts/quests.gd, data/quests.json, docs/QUESTS.md).
# Cross-run, saved, cleared by new_game: what each quest is up to, what the player chose, where it happens. The
# upgrades a quest grants (`Quests.UPGRADES`) fold into every stat getter like a merchant upgrade does.
var quests: Dictionary = {}          # qid -> {"started", "stage", "outcome", "done", "flags", "site"} (string keys only)
var quest_upgrades: Array = []       # ids of Quests.UPGRADES earned this playthrough


func get_gun_refund() -> float: return clampf(_upgrade_stat_add("gun_refund"), 0.0, 0.9)


# REVENANTS (owner round 32b — "if you fight and kill a resident, they will respawn in a subsequent run as a
# crawler or spitter, but let's punish the player by making them 20% faster and 20% more health"). A
# resident killed in run 1 or 2 is remembered by its flat (cross-run, saved); from the next run on, room.gd
# lays a crawler or a spitter (seeded per flat) where they fell, ×1.2 speed and ×1.2 health
# (enemy.make_revenant), until it's killed — a kill sticks across runs (_settle_revenants at the time skip).
const REVENANT_SPEED_MULT := 1.2
const REVENANT_HP_MULT := 1.2
var revenants: Dictionary = {}     # apt -> {"type": crawler|spitter, "x", "since": run, "slain": bool, "seen_run"}


## Called by resident_npc._die: the flat remembers who died in it (only if there's a run still to come).
func note_resident_killed(apartment_id: String, x: float) -> void:
	if current_run >= 3 or revenants.has(apartment_id):
		return
	var kinds := ["crawler", "spitter"]
	revenants[apartment_id] = {
		"type": kinds[posmod(hash(str(master_seed) + "revenant" + apartment_id), kinds.size())],
		"x": x, "since": current_run + 1, "slain": false, "seen_run": 0,
	}


## The revenant waiting in this flat this run ({} = none): from the run after the killing, until slain.
func revenant_for(apartment_id: String) -> Dictionary:
	var r = revenants.get(apartment_id, {})
	if not (r is Dictionary) or r.is_empty() or bool(r.get("slain", false)):
		return {}
	if current_run < int(r.get("since", 99)):
		return {}
	return r


func revenant_key(apartment_id: String) -> String:
	return "revenant:" + apartment_id


## At the time skip: a revenant killed this run stays dead for good.
func _settle_revenants() -> void:
	for apt in revenants:
		if killed_zombies.has(revenant_key(apt)):
			revenants[apt]["slain"] = true


# RISERS (owner round 22 — "if we have dead neighbours, maybe we can watch some of them get up and be
# enemies too? Like our neighbour in the tutorial… get up and reanimate as player gets closer"). In some
# flats with one of the dead, the body is a real zombie lying there: the art draws the story WITHOUT the
# body (nest role "rise", its spot in nest_meta.json "riser") and room.gd lays a standard zombie in it
# (enemy_zombie_standard.start_riser), which gets up as the player comes close. More as the arc goes on.
const RISER_CHANCE := {1: 0.35, 2: 0.45, 3: 0.55}


func apartment_riser(apartment_id: String) -> bool:
	if apartment_corpse(apartment_id).is_empty():
		return false
	if not resident_for(apartment_id).is_empty():
		return false                 # someone living here: the body stays a body (no zombies in with them)
	if get_apartment_zombie_count(apartment_id) >= int(OPENING_FLAT_CAP.get(_apartment_floor(apartment_id), 99)):
		return false                 # an opening floor's flat is full already: the body stays a body
	# through an RNG: a bare hash of this key is correlated with apartment_corpse's (near-identical
	# strings), which made risers all but vanish on some seeds
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "apt_riser" + apartment_id + str(current_run))
	return rng.randf() < float(RISER_CHANCE.get(current_run, 0.35))


## The riser's spawn key (memory / kills) — per flat + run, like its story.
func riser_key(apartment_id: String) -> String:
	return "%d:riser:%s:%d" % [_apartment_floor(apartment_id), apartment_id, current_run]


# GUN CABINETS — a quest without saying it (owner round 20)
# ============================================================
# Living room E has a locked gun cabinet (anchor_living_gun_cabinet). Inside: a GUARANTEED Lv3 gun.
# It opens with ITS key or a crowbar (spent). The key is carried by a SPITTER in a breach room on
# the same floor — that room has no big boss; the spitter has double HP and its spit hits twice as
# hard (crouch under the spits to get close). Nothing tells the player this: the locked cabinet says
# it needs a key or a crowbar, and the key names the cabinet when it turns up.
# Runs 2 / 3: someone else may have got there first — the glass is smashed and it's empty.
const GUN_CABINET_ANCHOR := "anchor_living_gun_cabinet"
const GUN_CABINET_SCENE := "res://scenes/Room_Modules/living_room_e.tscn"
const CABINET_KEY_PREFIX := "cab:"
const CABINET_KEY_ITEM := "038"                          # the Gun Cabinet Key (its own item + icon)
const CABINET_WEAPON := "004"                              # the Gun
const CABINET_LEVEL := 4              # Reinforced (Lv2) + two picks (Lv3, Lv4)
const CABINET_ROUNDS := 6                                  # a few left in the magazine
const CABINET_LOOTED_CHANCE := {2: 0.30, 3: 0.35}         # per run: someone broke in since
const CABINET_KEY_DAMAGE_MULT := 2


# WHERE CABINETS MAY BE (owner round 45: "floor 29 and there are two apartments with gun cabinets. This is too much"): only floors
# CABINET_TOP_FLOOR and down (a cabinet's key is carried by a spitter in a breach room, and breaches start there), at most ONE a
# floor (a seeded pick among the flats whose living room would show it), and only on CABINET_FLOOR_CHANCE of the floors that
# could — roughly one floor in four holds a Lv3 gun, not two flats in one corridor.
const CABINET_TOP_FLOOR := 24
const CABINET_FLOOR_CHANCE := 0.6


func _cabinet_variant_index() -> int:
	var variants: Array = load("res://scripts/room.gd").MODULE_VARIANTS.get("living_room", [])
	return variants.find(GUN_CABINET_SCENE)


# The living-room slot whose art HASHED to the cabinet variant (before the one-a-floor / height rules), or -1.
func _raw_cabinet_slot(apartment_id: String) -> int:
	var variants: Array = load("res://scripts/room.gd").MODULE_VARIANTS.get("living_room", [])
	var idx := variants.find(GUN_CABINET_SCENE)
	if idx < 0:
		return -1
	var layout: Array = get_apartment_layout(apartment_id)
	for i in range(layout.size()):
		if layout[i] == "living_room" and _raw_module_variant_index(apartment_id, i, "living_room", variants.size()) == idx:
			return i
	return -1


# The living-room slot showing the gun cabinet in this apartment, or -1. A pure function of the
# seed (the layout + module variant), so the live room, a backdrop and the door seeding all agree.
func gun_cabinet_slot(apartment_id: String) -> int:
	var floor_num := _apartment_floor(apartment_id)
	if floor_num < 1 or floor_num > CABINET_TOP_FLOOR:
		return -1                                    # (the tutorial's fixed rooms on floor 30 are above the line)
	var raw := _raw_cabinet_slot(apartment_id)
	if raw < 0:
		return -1
	var candidates: Array = []
	for i in range(1, 6):
		var apt := str(floor_num) + "0" + str(i)
		if _raw_cabinet_slot(apt) >= 0:
			candidates.append(apt)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "cabinetfloor" + str(floor_num))
	if rng.randf() >= CABINET_FLOOR_CHANCE:
		return -1
	if candidates.is_empty():
		return -1                                    # (a flat this floor does not have)
	return raw if candidates[rng.randi() % candidates.size()] == apartment_id else -1


func has_gun_cabinet(apartment_id: String) -> bool:
	return gun_cabinet_slot(apartment_id) >= 0


func gun_cabinets_on_floor(floor_num: int) -> Array:
	var out: Array = []
	for i in range(1, 6):
		var apt := str(floor_num) + "0" + str(i)
		if has_gun_cabinet(apt):
			out.append(apt)
	return out


# Someone else got to it: from run 2 each run rolls (seeded per cabinet + run); once broken into it
# stays broken into. A burnt-out (charred) flat's cabinet is gone too.
func gun_cabinet_looted_by_others(apartment_id: String) -> bool:
	var floor_num := _apartment_floor(apartment_id)
	if is_apartment_charred(floor_num, int(apartment_id.substr(apartment_id.length() - 2))):
		return true
	for r in range(2, current_run + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(master_seed) + "cabinetlooted" + apartment_id + str(r))
		if rng.randf() < float(CABINET_LOOTED_CHANCE.get(r, 0.0)):
			return true
	return false


# "none" | "locked" | "open" (key) | "smashed" (crowbar) | "open_empty" | "smashed_empty" (you took
# the gun) | "looted" (someone else got there first: smashed, the long guns gone too, a drawer dumped).
func gun_cabinet_state(apartment_id: String) -> String:
	if not has_gun_cabinet(apartment_id):
		return "none"
	var rec: Dictionary = gun_cabinets.get(apartment_id, {})
	var how := String(rec.get("opened", ""))
	var base := "open" if how == "key" else "smashed"
	if bool(rec.get("taken", false)):
		return base + "_empty"
	if gun_cabinet_looted_by_others(apartment_id):
		return "looted"
	if how == "":
		return "locked"
	return base


func gun_cabinet_holds_weapon(apartment_id: String) -> bool:
	return gun_cabinet_state(apartment_id) in ["locked", "open", "smashed"]


# Open it: "key" (spends its key) or "pry" (spends a crowbar). Returns "" on success, else why not.
func open_gun_cabinet(apartment_id: String, how: String) -> String:
	if gun_cabinet_state(apartment_id) != "locked":
		return "It's already open."
	if how == "key":
		var slot := _find_cabinet_key(apartment_id)
		if slot < 0:
			return "You don't have its key."
		inventory.remove_at(slot)                    # the key stays in the lock
		if HUD.selected_slot == slot:
			HUD.selected_slot = -1
		elif HUD.selected_slot > slot:
			HUD.selected_slot -= 1
		HUD.refresh_inventory()
	elif how == "pry":
		if not consume_crowbar():
			return "You need a crowbar."
	else:
		return "?"
	gun_cabinets[apartment_id] = {"opened": how, "taken": false}
	return ""


func note_gun_cabinet_taken(apartment_id: String) -> void:
	var rec: Dictionary = gun_cabinets.get(apartment_id, {})
	rec["taken"] = true
	if not rec.has("opened"):
		rec["opened"] = "pry"
	gun_cabinets[apartment_id] = rec


func _find_cabinet_key(apartment_id: String) -> int:
	for i in range(inventory.size()):
		if inventory[i].target_apartment == CABINET_KEY_PREFIX + apartment_id:
			return i
	return -1


func has_cabinet_key(apartment_id: String) -> bool:
	return _find_cabinet_key(apartment_id) >= 0


# The weapon inside — built the same way every time (seeded per cabinet): the Gun at Lv4 (Reinforced, then one of
# each of two levels' perks already chosen), full wear, a few rounds in the magazine.
func gun_cabinet_weapon(apartment_id: String) -> ItemInstance:
	var inst := ItemInstance.new()
	inst.setup(CABINET_WEAPON)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "cabinetweapon" + apartment_id)
	while inst.level < CABINET_LEVEL:
		var choices: Array = WeaponUpgrades.next_choices(inst)
		inst.level += 1
		if not choices.is_empty():
			inst.perks.append(choices[rng.randi() % choices.size()])
		elif WeaponUpgrades.auto_perk(inst.item_id, inst.level) != "":
			inst.perks.append(WeaponUpgrades.auto_perk(inst.item_id, inst.level))
	if inst.get_max_durability() > 0:
		inst.current_durability = inst.get_max_durability()
	inst.mag_count = mini(CABINET_ROUNDS, inst.get_mag_cap())
	return inst


# The breach room on this floor whose SPITTER carries this cabinet's key ("" = none: the cabinet
# is crowbar-only — floor 30, an old save's floor, or more cabinets than breach rooms). Breach rooms
# on the floor are dealt out to its still-locked cabinets in a seeded order.
func cabinet_key_room(cabinet_apt: String) -> String:
	var floor_num := _apartment_floor(cabinet_apt)
	if floor_num < 1 or floor_num >= 30 or gun_cabinet_state(cabinet_apt) != "locked":
		return ""
	var cabinets := gun_cabinets_on_floor(floor_num)
	var rooms: Array = []
	for i in range(1, 6):
		var apt := str(floor_num) + "0" + str(i)
		if not (apt in cabinets) and get_door_state(apt) == DoorState.BREACHED:
			rooms.append(apt)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "cabinetkeyroom" + str(floor_num))
	for i in range(rooms.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = rooms[i]
		rooms[i] = rooms[j]
		rooms[j] = t
	var k := 0
	for cab in cabinets:
		if gun_cabinet_state(cab) != "locked":
			continue
		if k >= rooms.size():
			return ""
		if cab == cabinet_apt:
			return rooms[k]
		k += 1
	return ""


# The cabinet whose key this breach room's spitter carries ("" = an ordinary breach room + boss).
func cabinet_for_key_room(room_apt: String) -> String:
	var floor_num := _apartment_floor(room_apt)
	if floor_num < 1 or floor_num >= 30:
		return ""
	for cab in gun_cabinets_on_floor(floor_num):
		if cabinet_key_room(cab) == room_apt:
			return cab
	return ""


# A floor with a gun cabinet always seeds at least one breach room for the key's carrier (called
# once, when the floor's doors are first seeded). Never the cabinet's own flat.
func _ensure_cabinet_key_room(floor_num: int) -> void:
	if floor_num < 1 or floor_num >= 30:
		return
	var cabinets := gun_cabinets_on_floor(floor_num)
	if cabinets.is_empty():
		return
	var others: Array = []
	for i in range(1, 6):
		var apt := str(floor_num) + "0" + str(i)
		if apt in cabinets:
			continue
		if door_states.get(apt, -1) == DoorState.BREACHED:
			return
		if not _may_breach(apt):
			continue                                       # a two-room flat is never breached
		others.append(apt)
	if others.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "cabinetbreach" + str(floor_num))
	door_states[others[rng.randi() % others.size()]] = DoorState.BREACHED


# How a key reads — a door key names its flat; a cabinet key names the cabinet.
func key_display(target: String) -> String:
	return key_name(target) + " — " + key_where(target)


## What a key IS, short: the name a ring's card puts over the place (`key_where`).
func key_name(target: String) -> String:
	return "Gun cabinet key" if target.begins_with(CABINET_KEY_PREFIX) else "Flat key"


## The flat a key is for — "2402" — whichever kind it is.
func key_flat(target: String) -> String:
	return target.substr(CABINET_KEY_PREFIX.length()) if target.begins_with(CABINET_KEY_PREFIX) else target


## WHERE a key opens, in the building's own numbers and always with the floor (owner round 48l: a card read "Apt 2" and the cabinet was not there — a key must say the floor AND the flat,
## in full, and be right): "floor 24, flat 2402".
func key_where(target: String) -> String:
	var flat := key_flat(target)
	var f := _apartment_floor(flat)
	return ("floor %d, flat %s" % [f, flat]) if f > 0 else ("flat " + flat)


## A cabinet key whose cabinet is not there to open any more (the building was rearranged, someone broke into it, it was already opened): it opens nothing. A flat key always has its flat.
func key_is_dead(target: String) -> bool:
	return target.begins_with(CABINET_KEY_PREFIX) and gun_cabinet_state(key_flat(target)) != "locked"


## The building shifts when the player rests (`shift_building` re-rolls the seed, so the floors' cabinets are dealt again). A cabinet key already in the pack named a flat of the OLD
## deal — where it now says "flat 2402" there may be nothing. Each carried cabinet key whose cabinet moved is re-pointed at the locked cabinet now on the SAME FLOOR (the same flat if it
## holds one); a key whose floor has none stays as it is — `key_is_dead` says so, plainly. Returns how many were re-pointed.
func retarget_cabinet_keys() -> int:
	var moved := 0
	for inst in inventory:
		var tgt: String = str(inst.target_apartment)
		if not tgt.begins_with(CABINET_KEY_PREFIX) or not key_is_dead(tgt):
			continue
		var flat := key_flat(tgt)
		var f := _apartment_floor(flat)
		var best := ""
		for cab in gun_cabinets_on_floor(f):
			if gun_cabinet_state(cab) != "locked":
				continue
			if cab == flat or best == "":
				best = cab
				if cab == flat:
					break
		if best != "":
			inst.target_apartment = CABINET_KEY_PREFIX + best
			moved += 1
	return moved


# Which item a key is: a cabinet key (target "cab:<apt>") is the Gun Cabinet Key, else the Apartment Key.
func key_item_for(target: String) -> String:
	return CABINET_KEY_ITEM if target.begins_with(CABINET_KEY_PREFIX) else "022"


# The short tag on the key's inventory slot.
func key_tag(target: String) -> String:
	if target.begins_with(CABINET_KEY_PREFIX):
		return "C" + target.substr(CABINET_KEY_PREFIX.length())
	return target


# ============================================================
# BREACH ROOM LEADERS (owner round 21 — "spices up breach rooms by not just making them big enemy
# and pack of enemies")
# ============================================================
# Every breach room has a LEADER in slot 0 that carries the room's key — no longer always a big
# zombie. Seeded per room + run (the building changes between runs):
#   big      — the classic: a big zombie + a pack of standards
#   crawlers — a CRAWLER NEST: a tough crawler leads a pack of crawlers, about half of them CLINGING
#              to the walls and ceiling when you walk in — they drop down on you (crawler.start_on_wall)
#   longarm  — a tough long-arm leads standards + a couple more long-arms
#   spitter  — a tough spitter (spits hit for 2) hangs back behind a pack of standards
# The gun cabinet's key room is always the spitter (its key is the cabinet's).
const BREACH_LEADERS := ["big", "crawlers", "longarm", "spitter"]
const BREACH_LEADER_WEIGHTS := {1: [55, 25, 20, 0], 2: [35, 30, 20, 15], 3: [25, 30, 25, 20]}
const BREACH_LEADER_HP_MULT := 2          # a non-big leader: twice its type's HP
const BREACH_WALL_CRAWLER_CHANCE := 0.55  # a nest crawler that starts up on the wall / ceiling
const BREACH_SPAWN_Y := 321.0             # get_breached_room_enemies' spawn line


func breach_leader(apartment_id: String) -> String:
	if cabinet_for_key_room(apartment_id) != "":
		return "spitter"
	var run := clampi(current_run, 1, 3)
	var w: Array = BREACH_LEADER_WEIGHTS[run]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "breachleader" + apartment_id + str(current_run))
	var total := 0
	for v in w:
		total += int(v)
	var roll := rng.randi() % maxi(1, total)
	for i in range(w.size()):
		roll -= int(w[i])
		if roll < 0:
			return BREACH_LEADERS[i]
	return "big"


# The enemy type in slot `i` of a breach room ("big" / "standard" / "crawler" / "longarm" /
# "spitter"). Slot 0 is the leader.
func breach_slot_type(apartment_id: String, i: int) -> String:
	var leader := breach_leader(apartment_id)
	if i == 0:
		return {"crawlers": "crawler"}.get(leader, leader)
	match leader:
		"crawlers":
			return "crawler"
		"longarm":
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(master_seed) + "breachpack" + apartment_id + str(i) + str(current_run))
			return "longarm" if rng.randf() < 0.3 else "standard"
	return "standard"


# A crawler-nest crawler that starts up on the wall / ceiling (never the leader).
func breach_on_wall(apartment_id: String, i: int) -> bool:
	if i == 0 or breach_slot_type(apartment_id, i) != "crawler":
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "breachwall" + apartment_id + str(i) + str(current_run))
	return rng.randf() < BREACH_WALL_CRAWLER_CHANCE


# BREACH ENTRANTS (owner round 45b: "we should also add one or two enemies coming in from the breach itself"; round 88: "I need that room to be an onslaught, they need to just come and not stop... We absolutely need
# enemies to come into breach rooms"): EVERY breach flat draws more in off the corridor through its torn-out front door, one after another, locked on, until they have all come. A pure function of (seed, flat, run):
# the same flat sends the same ones on every visit of a run, each dies for good under its own key, and the number is finite, so the room can be won.
const BREACH_ENTRANTS := {1: 3, 2: 4, 3: 5}
const BREACH_ENTRANTS_LOW := 12               # ...and one more from this floor down
const BREACH_ENTRANT_FIRST_DELAY := 9.0       # seconds after the flat is entered (the pack gets to them first) ...
const BREACH_ENTRANT_GAP := 6.0               # ... then this much later for each of the next, plus up to 1.5 s of jitter
const BREACH_ENTRANT_CRAWLER := 0.3           # from the third on, from run 2: how often it is a Bloated
const BREACH_ALIVE_MAX := 6                   # with this many up and after them already, the next waits outside
const BREACH_RUSH := 1.6                      # the pack's pace across the room...
const BREACH_RUSH_TO := 110.0                 # ...until it is this close: the fight itself is at their own pace


func breach_entrants(apartment_id: String) -> int:
	return int(BREACH_ENTRANTS[clampi(current_run, 1, 3)]) + (1 if _apartment_floor(apartment_id) <= BREACH_ENTRANTS_LOW else 0)


func breach_entrant_kind(apartment_id: String, i: int) -> String:
	if i < 2 or current_run < 2:
		return "standard"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "breachentrantkind" + apartment_id + str(i) + str(current_run))
	return "crawler" if rng.randf() < BREACH_ENTRANT_CRAWLER else "standard"


func breach_entrant_key(apartment_id: String, i: int) -> String:
	return str(_apartment_floor(apartment_id)) + ":breach_in:" + apartment_id + ":" + str(i)


func breach_entrant_delay(apartment_id: String, i: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "breachentrantdelay" + apartment_id + str(i) + str(current_run))
	return BREACH_ENTRANT_FIRST_DELAY + BREACH_ENTRANT_GAP * float(i) + rng.randf_range(0.0, 1.5)


# FLAT FOLLOWERS (owner round 49m: "enemies following us into apartments. Not always, but improve enemy AI so they are actually threatening. This will tie
# into the stealth mechanic we need to input with time"): the dead that are ACTIVELY chasing you - on your heels, inside FLAT_FOLLOW_RANGE of the player as
# they step through a door - may come in after you. NOT every chaser: each (chaser, flat, run) rolls once on a fixed seed (the same answer on every reload;
# `FLAT_FOLLOW_CHANCE`), and at most `FLAT_FOLLOW_MAX` follow. The tie to stealth is the gate: only something that has actually NOTICED you (a chase or a
# bite in progress, not an investigation of a noise) follows, so shutting a door on a dead one that never saw you leaves it where it was - when stealth
# gets its time mechanic (a chase that is lost with distance and time), it plugs in here, at `capture_flat_followers`.
# Captured at the door as plain data (`flat_pending`) and taken by the room that loads next. NOTHING is mutated at the door: the chaser stays remembered in
# the corridor where it stood, so leaving before it arrives costs nothing - it is still out there. When it does walk in (room.gd `_follower_enters`), its
# corridor slot is marked `followed_away` (no duplicate) and it lives under its own `<floor>:flat_in:<flat>:<origin>:<kind>` memory key, killed or
# remembered like any other body in the flat.
const FLAT_FOLLOW_CHANCE := {1: 0.5, 2: 0.6, 3: 0.7}
const FLAT_FOLLOW_MAX := 2
const FLAT_FOLLOW_RANGE := 170.0
const FLAT_FOLLOW_KINDS := ["standard", "crawler", "longarm", "rotten", "crawler_rotten"]    # not the big (no follow), not the spitter (a turret in a short flat)
const FLAT_FOLLOW_MIN_DELAY := 1.5
const FLAT_FOLLOW_MAX_DELAY := 4.5
const FLAT_FOLLOW_GAP := 0.9
var flat_pending: Array = []                 # TRANSIENT: [{origin, kind, hp, delay}] captured at the door, taken by the room that loads next


## The kind of a chaser that is able to follow ("" = cannot): the standard family, by the scene it came from.
func flat_follow_kind(z: Node) -> String:
	if z == null or not is_instance_valid(z) or not z.has_method("begin_follow"):
		return ""
	var kind := str(z.scene_file_path).get_file().get_basename().trim_prefix("enemy_zombie_")
	return kind if kind in FLAT_FOLLOW_KINDS else ""


## The slot a chaser comes from: the first slot it ever spawned in (a stair follower keeps its origin), else its own key.
func flat_follow_origin(z: Node) -> String:
	var o := str(z.get("follow_origin"))
	return o if o != "" else str(z.get("spawn_key"))


func flat_follow_key(apt_id: String, origin: String, kind: String) -> String:
	return "%s%s:%s" % [flat_follow_prefix(apt_id), origin.replace(":", "_"), kind]


func flat_follow_prefix(apt_id: String) -> String:
	return "%d:flat_in:%s:" % [_apartment_floor(apt_id), apt_id]


## Is this flat one a follower may come into? The ordinary flats only: not the tutorial, not floor 30 (its own scripted corridor), not a breach flat (it
## has its own entrants), and none of the flats that lay their own people instead of the ordinary dead (a quest's, a resident's, a rescue's, a haven, a
## burning or burnt one - `flat_lays_ordinary_dead`).
func flat_follow_allowed(apt_id: String) -> bool:
	if not follow_rule or is_first_run:
		return false
	var f := _apartment_floor(apt_id)
	if f < 1 or f > 29:
		return false
	if get_door_state(apt_id) == DoorState.BREACHED:
		return false
	return flat_lays_ordinary_dead(apt_id)


## One roll per (chaser, flat, run), on a fixed seed: reloading the save or stepping out and in again gives the same answer.
func flat_follows(apt_id: String, origin: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "flatfollow" + apt_id + origin + str(current_run))
	# x the descent ramp: none on floor 29 (and 30), a quarter of the chance on 28 ... the full chance from floor 25 down.
	return rng.randf() < float(FLAT_FOLLOW_CHANCE[clampi(current_run, 1, 3)]) * descent_ramp(_apartment_floor(apt_id))


## Called by the door at the moment the player steps through it (after the walk up to the door, before the fade). Fills `flat_pending` with the chasers
## that will come in after them and returns how many. A pure read of the corridor: nothing is changed there.
func capture_flat_followers(apt_id: String, player: Node2D) -> int:
	flat_pending.clear()
	if not flat_follow_allowed(apt_id) or not is_instance_valid(player) or get_tree() == null:
		return 0
	var found: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(z) or z.get("is_dead") == true:
			continue
		var kind := flat_follow_kind(z)
		if kind == "" or z.get("stair_mode") == true:
			continue
		var riser = z.get("riser_phase")                      # (only the crawler has a wall_mode; get() of a property a script does not have is null)
		var wall = z.get("wall_mode")
		if (riser != null and str(riser) != "") or (wall != null and str(wall) != ""):
			continue                                          # lying as a riser, or clinging to a wall: not chasing anyone yet
		if not (str(z.get("state")) in ["chase", "attack"]):
			continue                                          # it has not noticed them (or lost them): nothing follows
		var prey = z.get("prey")
		if prey != null and is_instance_valid(prey) and not prey.is_in_group("player"):
			continue                                          # busy with a survivor
		if absf(float(z.global_position.y) - float(player.global_position.y)) > 48.0:
			continue
		var gap := absf(float(z.global_position.x) - float(player.global_position.x))
		var origin := flat_follow_origin(z)
		if gap > FLAT_FOLLOW_RANGE or origin == "" or followed_away.has(origin) or not flat_follows(apt_id, origin):
			continue
		found.append({"origin": origin, "kind": kind, "hp": int(z.get("current_hp")), "gap": gap, "speed": float(z.get("SPEED"))})
	found.sort_custom(func(a, b): return float(a["gap"]) < float(b["gap"]))
	for i in range(mini(found.size(), FLAT_FOLLOW_MAX)):
		var f: Dictionary = found[i]
		flat_pending.append({
			"origin": f["origin"], "kind": f["kind"], "hp": f["hp"],
			"delay": clampf(float(f["gap"]) / maxf(float(f["speed"]), 1.0), FLAT_FOLLOW_MIN_DELAY, FLAT_FOLLOW_MAX_DELAY) + FLAT_FOLLOW_GAP * float(i),
		})
	return flat_pending.size()


## The followers the room that just loaded should expect (and forgets them: a second room never sees the same ones).
func take_flat_followers() -> Array:
	var out: Array = flat_pending.duplicate(true)
	flat_pending.clear()
	return out


# THE WAY OUT (owner 2026-12-07, a playtest of the hiding places: "the enemy does successfully pass the player who is hidden but as it is close to the door to the apartment, the enemy just stops after
# slightly clearing the sofa… the enemy should leave the apartment through the door and go out into the hallway. When the player leaves the apartment, the enemy will be near but not right outside, it's
# not fair otherwise. A little clearance is required."): scripts/follower_exit.gd walks a door entrant that has nothing left to do back out through its door. All the corridor keeps of it is its slot open again
# (`followed_away` erased) and the ordinary living-enemy memory (`zombie_positions`) standing it FLAT_EXIT_CLEAR_MIN..MAX px along the corridor from that door - so nothing new is saved.
const FLAT_EXIT_CLEAR_MIN := 230.0           # past a standard's sight (DETECTION_RANGE 100; a lit torch doubles it) and a stride more: stepping out is never into its arms
const FLAT_EXIT_CLEAR_MAX := 330.0
const FLAT_EXIT_APART := 70.0                # ... and not on top of a body already out there
const CORRIDOR_STAND_MIN := 265.0            # the band the corridor's own dead stand in (building_floors._spawn_zombies): clear of both stairwells
const CORRIDOR_STAND_MAX := 1105.0


## Where something that has left the flat whose door is at `door_x` stands in the corridor of `floor_num`: a seeded FLAT_EXIT_CLEAR_MIN..MAX off along the corridor, on a seeded side (the
## other side if that one has no room), never in a Bulb, never on a body already out there. NAN = nowhere (it stays in the flat).
func flat_exit_x(origin: String, door_x: float, floor_num: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "flatexit" + origin + str(current_run))
	var gap := rng.randf_range(FLAT_EXIT_CLEAR_MIN, FLAT_EXIT_CLEAR_MAX)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	for extra in [0.0, 60.0, 120.0]:
		for s in [side, -side]:
			var x: float = door_x + s * (gap + extra)
			if x < CORRIDOR_STAND_MIN or x > CORRIDOR_STAND_MAX or not PlantSites.keeps_clear(floor_num, x):
				continue
			if _body_out_there(floor_num, x):
				continue
			return x
	return NAN


func _body_out_there(floor_num: int, x: float) -> bool:
	var prefix := "%d:" % floor_num
	for k in zombie_positions.keys():
		var key := str(k)
		if not key.begins_with(prefix) or key.contains(":flat_in:") or killed_zombies.has(key):
			continue
		if absf(float(zombie_positions[k].get("x", -9999.0)) - x) < FLAT_EXIT_APART:
			return true
	return false


## A door entrant has left the flat (`apt_id`, whose door stands at corridor x `door_x`): its corridor slot `origin` is open again and remembers it standing out there, facing away from the door,
## as hurt as it is, not on anyone. False = no room to stand it (nothing was changed).
func record_flat_exit(origin: String, kind: String, hp: int, door_x: float, apt_id: String) -> bool:
	var x := flat_exit_x(origin, door_x, _apartment_floor(apt_id))
	if is_nan(x):
		return false
	var settled: Dictionary = load("res://scripts/building_floors.gd").ENEMY_SETTLED_Y
	followed_away.erase(origin)
	zombie_positions[origin] = {
		"x": snappedf(x, 1.0),
		"y": float(settled.get("zombie_" + kind, 370.0)),
		"facing": x < door_x,                # (flip_h: true = looking left) away from the door it came out of
		"hp": maxi(hp, 1),
		"alert": 0.0,
	}
	return true


# DOORS LEFT AJAR (owner 2026-12-07: "we always see the door close. There should be random occasions where the player doesn't close the door. When that happens, there should be a chance for an
# enemy on that floor to be able to enter the apartment, similar with our breach rooms. Only if the door is left open, not if the door closes… a door left open doesn't automatically mean an enemy will
# waltz in, but there should be a potential of it happening so when a door is ajar, the player should always wonder and worry if something will appear behind them."):
#   • ONE roll per VISIT of an ordinary flat (`flat_follow_allowed`: the real New Game's `follow_rule`, never the tutorial, floor 30, a breach, a quest's or a resident's flat), on a fixed seed:
#     did the player leave the door open behind them? `DOOR_AJAR_CHANCE`. The door then STAYS ajar in the corridor (door.gd draws it ajar, about a third of the doorway open, and it does not latch) until the next visit rolls again.
#   • only a flat whose door IS ajar can let anything in: a second roll (`AJAR_ENTRANT_CHANCE`, x the descent ramp, as for the followers) says whether something on the floor comes; it is the NEAREST
#     idle thing in the corridor within AJAR_REACH of the door (a chaser is a follower's business, not this), so a cleared floor lets nothing in. A shut door never does: no roll, no entrant.
#   • it is not a chase: it walks in AJAR_FIRST_DELAY..+AJAR_DELAY_SPREAD seconds after the player is well clear of the door (room.gd `_ajar_tick`, like a breach's entrants), with the door's creak
#     and no words, UNAWARE: it comes to look just inside (AJAR_PEEK px), and whatever it then notices - the player in its sight, a noise - decides the rest (docs/NPC_AI.md); nothing it notices and
#     it goes back out the way it came (FollowerExit).
const DOOR_AJAR_CHANCE := 0.22                       # of a flat's visits
const AJAR_ENTRANT_CHANCE := {1: 0.35, 2: 0.45, 3: 0.55}    # of an ajar visit (x the descent ramp)
const AJAR_REACH := 900.0                            # how far along the corridor from the door something can be and still come (the corridor is 1120 wide)
const AJAR_FIRST_DELAY := 8.0                        # seconds (after the player is clear of the door) before it comes ...
const AJAR_DELAY_SPREAD := 14.0                      # ... plus up to this much more
const AJAR_PEEK := 150.0                             # how far in from the door it comes to look
var doors_ajar: Dictionary = {}                      # SAVED, per run: {str(flat id): true} the doors left open the last time the player came out of them
var door_visits: Dictionary = {}                     # SAVED, per run: {str(flat id): n} how many times the player has walked in (the visit number a roll is keyed on)


func door_is_ajar(apt_id: String) -> bool:
	return doors_ajar.has(apt_id)


## Did the player leave the door of `apt_id` open on this visit? A pure function of (seed, flat, run, visit): the same answer on every reload.
func door_left_ajar(apt_id: String, visit: int) -> bool:
	if not flat_follow_allowed(apt_id):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "doorajar" + apt_id + str(current_run) + str(visit))
	return rng.randf() < DOOR_AJAR_CHANCE


## With the door open, does something on the floor come in? (A second roll on its own seed; the descent ramp keeps the top floors quiet.)
func ajar_lets_one_in(apt_id: String, visit: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "ajarentrant" + apt_id + str(current_run) + str(visit))
	return rng.randf() < float(AJAR_ENTRANT_CHANCE[clampi(current_run, 1, 3)]) * descent_ramp(_apartment_floor(apt_id))


func ajar_entry_delay(apt_id: String, visit: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "ajardelay" + apt_id + str(current_run) + str(visit))
	return AJAR_FIRST_DELAY + rng.randf_range(0.0, AJAR_DELAY_SPREAD)


## The origin slot of `z` if it could wander in through an open door, else "": an ordinary idle member of the standard family, one of this floor's own slots (a stair follower or a boss has no place
## here to be set down again), not already out of its slot, not already in the flat.
func ajar_candidate(z: Node, apt_id: String) -> String:
	if not is_instance_valid(z) or z.get("is_dead") == true or z.get("tutorial_scripted") == true or z.is_in_group("pan_scenery"):
		return ""
	var kind := flat_follow_kind(z)
	if kind == "" or z.get("stair_mode") == true:
		return ""
	var riser = z.get("riser_phase")
	var wall = z.get("wall_mode")
	if (riser != null and str(riser) != "") or (wall != null and str(wall) != ""):
		return ""
	if str(z.get("state")) != "idle":
		return ""                            # on someone (a follower's business), hurt, down or dormant: not wandering in
	var prey = z.get("prey")
	if prey != null and is_instance_valid(prey):
		return ""
	var origin := flat_follow_origin(z)
	if origin == "" or followed_away.has(origin) or not FollowerExit.native(origin, apt_id):
		return ""
	var key := flat_follow_key(apt_id, origin, kind)
	if killed_zombies.has(key) or zombie_positions.has(key):
		return ""
	return origin


## The player has just stepped through the door of flat `apt_id` (door.gd `_step_through`, after the chasers are captured; the corridor is still live, `exit_spawn_x` is the door's x there). Counts
## the visit, rolls whether the door is left open and, if it is, whether something comes: it is added to `flat_pending` (marked `ajar`) for the room that loads next. Nothing in the corridor is changed.
func note_door_entry(apt_id: String) -> void:
	if not flat_follow_allowed(apt_id):
		return
	var visit: int = int(door_visits.get(apt_id, 0)) + 1
	door_visits[apt_id] = visit
	if not door_left_ajar(apt_id, visit):
		doors_ajar.erase(apt_id)
		return
	doors_ajar[apt_id] = true
	if not ajar_lets_one_in(apt_id, visit) or get_tree() == null:
		return
	var taken: Dictionary = {}
	for rec in flat_pending:
		taken[str(rec.get("origin", ""))] = true
	var best: Node = null
	var best_origin := ""
	var best_gap := 0.0
	for z in get_tree().get_nodes_in_group("zombie"):
		var origin := ajar_candidate(z, apt_id)
		if origin == "" or taken.has(origin):
			continue
		var gap := absf(float(z.global_position.x) - exit_spawn_x)
		if gap > AJAR_REACH:
			continue                                  # too far along the corridor to hear the door or to come
		if best == null or gap < best_gap or (gap == best_gap and origin < best_origin):
			best = z
			best_origin = origin
			best_gap = gap
	if best == null:
		return
	flat_pending.append({"origin": best_origin, "kind": flat_follow_kind(best), "hp": int(best.get("current_hp")), "delay": ajar_entry_delay(apt_id, visit), "ajar": true})


# The leader's memory key (slot 0's spawn key) — its kill record says the leader's dead.
func breach_leader_key(apartment_id: String) -> String:
	var list: Array = get_breached_room_enemies(apartment_id, 150.0, flat_x_hi(apartment_id), BREACH_SPAWN_Y)
	if list.is_empty():
		return ""
	var pos: Vector2 = list[0]["position"]
	return str(_apartment_floor(apartment_id)) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))


# What the leader carries: the cabinet's key in the gun cabinet's key room, else a door key.
func breach_key_target(apartment_id: String) -> String:
	var cab := cabinet_for_key_room(apartment_id)
	if cab != "":
		return CABINET_KEY_PREFIX + cab
	return get_breached_boss_key_target(apartment_id)


# ============================================================
# KEY SYSTEM
# ============================================================

func get_key_target_for_anchor(floor_num: int, anchor_name: String) -> String:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "key" + str(floor_num) + anchor_name)
	
	# Build candidates — only locked rooms that actually need a key
	var candidates = []
	for f in range(max(2, floor_num - 5), min(29, floor_num + 5) + 1):
		for i in range(1, 6):
			var apt = str(f) + "0" + str(i)
			var state = get_door_state(apt)
			if state == DoorState.SHUT_LOCKED or state == DoorState.BARRICADED_LOCKED:
				candidates.append(apt)
	
	if candidates.is_empty():
		# Fallback — pick a nearby floor apt, hope for the best
		var offset = 4 + (rng.randi() % 2)
		var direction = 1 if rng.randf() < 0.5 else -1
		var target_floor = clamp(floor_num + (offset * direction), 2, 29)
		return str(target_floor) + "0" + str((rng.randi() % 5) + 1)
	
	return candidates[rng.randi() % candidates.size()]

func should_anchor_spawn_key(apartment_id: String, anchor_name: String) -> bool:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "keyspawn" + apartment_id + anchor_name)
	# Base 3% per anchor. High-density apartments raise this — clearing a horde
	# should carry a real (if modest) shot at a key, below a breached/boss room's
	# guaranteed boss key but enough to make the fight worth attempting.
	var chance = 0.03
	var zcount = get_apartment_zombie_count(apartment_id)
	if zcount >= 10:
		chance = 0.10
	elif zcount >= 3:
		chance = 0.06
	return rng.randf() < chance


func add_key_to_inventory(target_apartment: String) -> bool:
	# Refuse if a key for this apartment already exists
	for instance in inventory:
		if instance.target_apartment == target_apartment:
			return true  # already have it — silently succeed, don't duplicate
	if inventory.size() >= get_inventory_slots():
		return false
	var instance = ItemInstance.new()
	instance.setup_key(key_item_for(target_apartment), target_apartment)
	inventory.append(instance)
	return true


func set_anchor_key(apartment_id: String, anchor_name: String, target_apartment: String) -> void:
	var key = apartment_id + ":" + anchor_name
	anchor_items[key] = "KEY:" + target_apartment


func get_anchor_key_target(apartment_id: String, anchor_name: String) -> String:
	var key = apartment_id + ":" + anchor_name
	var val = anchor_items.get(key, "")
	if val.begins_with("KEY:"):
		return val.substr(4)
	return ""


func is_anchor_a_key(apartment_id: String, anchor_name: String) -> bool:
	var key = apartment_id + ":" + anchor_name
	return anchor_items.get(key, "").begins_with("KEY:")


func get_breached_boss_key_target(apartment_id: String) -> String:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "bosskey" + apartment_id)
	var floor_num = int(apartment_id.left(apartment_id.length() - 2))
	
	# Build a list of locked apartments to target
	var candidates = []
	for f in range(max(2, floor_num - 5), min(29, floor_num + 5) + 1):
		for i in range(1, 6):
			var apt = str(f) + "0" + str(i)
			var state = get_door_state(apt)
			if state == DoorState.SHUT_LOCKED or state == DoorState.BARRICADED_LOCKED or state == DoorState.BARRICADED_FORCEABLE:
				candidates.append(apt)
	
	if candidates.is_empty():
		# Fallback — just pick any locked-ish apt on a nearby floor
		var offset = 1 + (rng.randi() % 3)
		var target_floor = clamp(floor_num + offset, 2, 29)
		return str(target_floor) + "0" + str((rng.randi() % 5) + 1)
	
	return candidates[rng.randi() % candidates.size()]


# ============================================================
# WORLD DROPS
# ============================================================
# Persisted pickups — boss drops (inventory full), zombie loot, discarded items.

# Returns the key the drop was filed under (nudged off an occupied spot) — a caller that also
# spawns the live pickup must give it THIS key, or picking it up would clear the wrong record.
# The world scene a node lives in: its nearest ANCESTOR instantiated from a file (the floor /
# apartment root) — not get_tree().current_scene, which is a different scene while a pan backdrop
# is live and null mid scene-change (the backdrop bug class). Falls back to the current scene.
# The world-scene NODE a node belongs to: its nearest ancestor instanced from a scene file (a
# floor, a room, a backdrop). Unlike world_scene_of (a path), this tells a live floor apart from a
# pan backdrop of the same scene hanging underneath it.
func owning_scene_root(node: Node) -> Node:
	var n: Node = node.get_parent() if node != null else null
	while n != null and n != get_tree().root:
		if n.scene_file_path != "":
			return n
		n = n.get_parent()
	return null


func world_scene_of(node: Node) -> String:
	var n: Node = node.get_parent() if node != null else null
	while n != null and n != get_tree().root:
		if n.scene_file_path != "":
			return n.scene_file_path
		n = n.get_parent()
	var cs = get_tree().current_scene
	return cs.scene_file_path if cs != null else ""


func add_world_drop(item_id: String, pos: Vector2, floor_num: int, extra: Dictionary = {}) -> String:
	var key = str(floor_num) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
	# Two drops on the same spot used to share a key, so the second silently REPLACED the first
	# (drop two spare guns in one place → one came back). Nudge along until the key is free.
	var guard := 0
	while world_drops.has(key) and guard < 64:
		pos.x += 1.0
		guard += 1
		key = str(floor_num) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
	# The scene defaults to the current one — looked up only when the caller didn't name it
	# (an eager default crashed when current_scene was null mid scene-change).
	var scene_path: String = String(extra["scene"]) if extra.has("scene") else \
		(get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "")
	world_drops[key] = {
		"item_id": item_id,
		"x": snappedf(pos.x, 1.0),
		"y": snappedf(pos.y, 1.0),
		"floor": floor_num,
		"scene": scene_path,
		"apartment_id": extra.get("apartment_id", current_apartment_id),
		"target_apartment": extra.get("target_apartment", ""),
		"amount": extra.get("amount", 0),
		# A DISCARDED item remembers exactly what it was (instance_to_dict) — picking it back up
		# returns that same weapon, not a fresh one. Empty for ordinary loot.
		"instance": extra.get("instance", {}),
		"rested": true,       # written by code that registers the RESTED floor position (see heal_legacy_drop)
	}
	return key


## Put an item on the floor from `who` (the player): REGISTERED in world_drops (so it's remembered) AND spawned
## live in the scene `who` stands in, tossed out so it visibly drops — a discard used to only register, so the
## item vanished until the scene was re-entered. `extra` is add_world_drop's (amount / instance / target_apartment).
## Returns the drop's key.
func drop_item_from(who: Node2D, item_id: String, extra: Dictionary = {}, dir_x: float = 0.0) -> String:
	var feet: float = who.global_position.y + 33.0
	var cs = who.get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape is CapsuleShape2D:
		feet = who.global_position.y + cs.position.y + (cs.shape as CapsuleShape2D).height * 0.5
	elif cs != null and cs.shape is RectangleShape2D:
		feet = who.global_position.y + cs.position.y + (cs.shape as RectangleShape2D).size.y * 0.5
	var rest_lift: float = WORLD_DROP_SCRIPT.REST_LIFT
	var sgn: float = signf(dir_x)
	# A drop with a DIRECTION (an item dragged out of the pack to one side, owner round 48h) is thrown that way, clear of whatever lies at the player's feet.
	var at := Vector2(who.global_position.x + (sgn * 70.0 if sgn != 0.0 else randf_range(-20.0, 20.0)), feet - rest_lift)
	var ex: Dictionary = extra.duplicate()
	ex["scene"] = world_scene_of(who)
	var key: String = add_world_drop(item_id, at, current_floor, ex)
	var parent: Node = who.get_parent()
	if parent == null or not is_instance_valid(parent):
		return key
	var drop = preload("res://scenes/world_drop.tscn").instantiate()
	drop.item_id = item_id
	drop.amount = int(ex.get("amount", 0))
	drop.instance_data = ex.get("instance", {})
	drop.drop_key = key
	drop.target_apartment = ex.get("target_apartment", "")
	parent.add_child(drop)
	drop.toss(who.global_position + Vector2(0.0, -10.0), feet, sgn if sgn != 0.0 else (-1.0 if randf() < 0.5 else 1.0), sgn != 0.0)
	# toss() settles at the floor line; the registered position is the rested one.
	return key


func remove_world_drop(drop_key: String) -> void:
	world_drops.erase(drop_key)


## A drop saved by an OLD build was registered where its owner stood (the player's / the zombie's ORIGIN), not
## on the floor — so it came back hanging in the air with its name on it and nothing dead beside it (owner round 34:
## a Flashlight ~33 px above the floor in a flat). Records written since carry "rested": true. An unmarked record whose
## y is exactly one of those origin lines is lifted down onto the scene's floor line, once. (Anything else — a
## balcony drop, a wall-mounted extinguisher — is left alone.)
const LEGACY_FLOAT := {
	"room": {"rest": 346.0, "origins": [304.0, 308.0, 321.0]},                 # standard / big settled origin, player origin
	"floor": {"rest": 412.0, "origins": [370.0, 374.0, 386.0]},               # corridor: standard / big, player origin
}


func heal_legacy_drop(data: Dictionary) -> bool:
	if data.get("rested", false):
		return false
	var scene: String = String(data.get("scene", ""))
	var kind := "room" if scene.ends_with("room.tscn") else ("floor" if (scene.ends_with("building_floors.tscn") \
			or scene.ends_with("hallway.tscn") or scene.ends_with("lobby.tscn")) else "")
	if kind == "":
		data["rested"] = true
		return false
	var fix: Dictionary = LEGACY_FLOAT[kind]
	var y: float = float(data.get("y", 0.0))
	var healed := false
	for o in fix["origins"]:
		if absf(y - float(o)) <= 1.5:
			data["y"] = float(fix["rest"])
			healed = true
			break
	data["rested"] = true
	return healed


func get_world_drops_for_floor(floor_num: int, scene_path: String = "", apartment_id: String = "") -> Dictionary:
	var result: Dictionary = {}
	for key in world_drops:
		var data = world_drops[key]
		heal_legacy_drop(data)
		if data["floor"] != floor_num:
			continue
		# Scene filtering — a drop belongs to the scene it was made in. Older saves
		# may lack a "scene" field; treat those as floor-only (legacy behaviour).
		if scene_path != "" and data.get("scene", "") != "" and data["scene"] != scene_path:
			continue
		# Apartment filtering — only applied when caller passes an apartment_id
		# (i.e. inside a room). Hallways/lobbies pass "" and skip this check.
		if apartment_id != "" and data.get("apartment_id", "") != apartment_id:
			continue
		result[key] = data
	return result


# ============================================================
# PLAYER CORPSE — recover a fallen character's notes + items (STORE_DESIGN step 7)
# ============================================================

# Player origin → feet (collision-bottom): capsule offset 2 + half-height 31 (docs/Y_PLANES.md —
# "player origin 386 → feet 419"). Used to ground corpses saved before `feet` positions existed.
const PLAYER_FEET_OFFSET := 33.0


func record_player_corpse(floor_num: int, scene: String, apartment: String, pos: Vector2, face_left: bool = false) -> void:
	# `pos` is the player's FEET (player.feet_position()) so the body lies on the floor line.
	# Snapshot the dying character's wallet notes + carried items at the death spot, keyed by
	# the run that died, so the NEXT character can loot it. Money folds into `notes` (it's
	# literally on the corpse); everything else is the serialized inventory (durability/mag/
	# count preserved). Called from game_over BEFORE advance_run wipes per-run state.
	var notes: int = wallet_balance
	var items: Array = []
	for entry in _serialize_inventory():
		if ItemData.get_item(entry["item_id"]).get("is_money", false):
			notes += int(entry.get("count", 1))   # a loose Bank Notes stack (wallet still locked)
		else:
			items.append(entry)
	player_remains.erase(str(current_run))
	player_corpses[str(current_run)] = {
		"floor": floor_num,
		"scene": scene,
		"apartment_id": apartment,
		"x": snappedf(pos.x, 1.0),
		"y": snappedf(pos.y, 1.0),
		"feet": true,             # y is the FEET line (older records stored the origin)
		"left": face_left,        # which way they faced when they fell (the body is drawn mirrored for left; older records: right)
		"notes": notes,
		"scrap": scrap,           # their scrap total — MERGES into the finder's on recovery
		"items": items,
		"hand": str(get_item_id_at(HUD.selected_slot)),   # what they had out: of two long weapons, this is the one on their back (`body_worn`)
	}


func get_player_corpse_for(floor_num: int, scene: String, apartment: String = "") -> Dictionary:
	# The corpse record (plus its key) whose floor/scene(/apartment) match HERE, else {}.
	# A corridor query (apartment == "") must not match an apartment corpse, and vice-versa.
	for key in player_corpses:
		var data = player_corpses[key]
		if not _lies_here(data, floor_num, scene, apartment):
			continue
		return {"key": key, "data": data}
	return {}


func _lies_here(data: Dictionary, floor_num: int, scene: String, apartment: String) -> bool:
	if int(data.get("floor", -999)) != floor_num:
		return false
	if scene != "" and str(data.get("scene", "")) != "" and str(data.get("scene", "")) != scene:
		return false
	return str(data.get("apartment_id", "")) == apartment


## What a body on the floor still wears, by place (`HandDrawnOverlay.worn_of`): off the things that are really on it, so a weapon taken from it is gone from its back the same moment.
func body_worn(key: String) -> Dictionary:
	var rec: Dictionary = player_corpses.get(key, {})
	return HandDrawnOverlay.worn_of((rec.get("items", []) as Array).map(func(e): return str(e["item_id"])), str(rec.get("hand", "")))


## Everything has been taken off a body: its record goes, the body stays where it lies.
func _spend_body(key: String) -> void:
	var rec: Dictionary = player_corpses[key]
	player_corpses.erase(key)
	player_remains[key] = {}
	for f in ["floor", "scene", "apartment_id", "x", "y", "feet", "left"]:
		if rec.has(f):
			player_remains[key][f] = rec[f]


func loot_body_valuables(key: String) -> Dictionary:
	# The part of looting a body that needs no slot: its NOTES credit to the wallet (or are pocketed as a Bank Notes stack if the wallet is somehow still locked), its SCRAP merges
	# into yours (a counter - never two separate "bags"). Only what was actually taken leaves the body (a full pocket must never destroy cash). Returns {notes, notes_left, scrap}.
	if not player_corpses.has(key):
		return {"notes": 0, "notes_left": 0, "scrap": 0}
	var data = player_corpses[key]
	var notes: int = int(data.get("notes", 0))
	var credited := 0
	if notes > 0:
		if wallet_unlocked:
			wallet_balance += notes
			HUD.update_wallet()
			credited = notes
		elif add_to_inventory("033", notes):   # no wallet yet - take the cash as a stack
			credited = notes
		data["notes"] = notes - credited
	var scrap_found: int = int(data.get("scrap", 0))
	if scrap_found > 0:
		add_scrap(scrap_found)
		data["scrap"] = 0
	player_corpses[key] = data
	return {"notes": credited, "notes_left": int(data.get("notes", 0)), "scrap": scrap_found}


func recover_player_corpse(key: String) -> Dictionary:
	# Loot the fallen character: credit its notes to the wallet (or pocket them if the wallet is
	# somehow still locked), then restore as many items as fit — each rebuilt as an ItemInstance
	# so its saved durability/mag/count survive (never re-rolled). Items that don't fit STAY on
	# the corpse for a return trip; the record clears only when the body is empty. Returns a
	# summary {notes, items_taken, items_left}.
	if not player_corpses.has(key):
		return {"notes": 0, "items_taken": 0, "items_left": 0}
	var vals: Dictionary = loot_body_valuables(key)
	var data = player_corpses[key]
	var leftover: Array = []
	var taken := 0
	for entry in data.get("items", []):
		if inventory.size() < get_inventory_slots():
			# Rebuilt exactly as it was carried — durability, magazine, workbench level + perks.
			inventory.append(instance_from_dict(entry))
			taken += 1
		else:
			leftover.append(entry)
	data["items"] = leftover
	HUD.refresh_inventory()
	var notes_left: int = int(data.get("notes", 0))
	if leftover.is_empty() and notes_left <= 0:
		_spend_body(key)                       # body emptied — clear the record
	else:
		player_corpses[key] = data             # partial: whatever didn't fit stays for a return trip
	return {"notes": int(vals["notes"]), "notes_left": notes_left, "scrap": int(vals["scrap"]),
		"items_taken": taken, "items_left": leftover.size()}


# --- Looting a body ITEM BY ITEM (owner round 48i: "two rings side by side, drag items across, Arc Raiders style" — scripts/body_ring.gd is the view) ---
const MAX_BODY_ITEMS := 8              # what a body can hold: what a character carried (6) plus a little room to leave things on it

func body_items(key: String) -> Array:
	# The item records still on the body (copies of the dictionaries - the ring only reads them).
	if not player_corpses.has(key):
		return []
	return (player_corpses[key].get("items", []) as Array).duplicate(true)


func _settle_body(key: String) -> void:
	# A body with nothing left on it (no items, no notes, no scrap): the record clears and it stops being an interactable. It still lies there (`player_remains`).
	if not player_corpses.has(key):
		return
	var d = player_corpses[key]
	if (d.get("items", []) as Array).is_empty() and int(d.get("notes", 0)) <= 0 and int(d.get("scrap", 0)) <= 0:
		_spend_body(key)


func take_body_item(key: String, idx: int) -> Dictionary:
	# Move ONE item from the body into the pack. Nothing is destroyed: if it does not fit it stays on the body and says why. Returns {ok, name, why}.
	if not player_corpses.has(key):
		return {"ok": false, "name": "", "why": "There is nothing there."}
	var items: Array = player_corpses[key].get("items", [])
	if idx < 0 or idx >= items.size():
		return {"ok": false, "name": "", "why": ""}
	var inst = instance_from_dict(items[idx])
	var nm: String = inst.get_display_name()
	if not add_instance_to_inventory(inst):
		return {"ok": false, "name": nm, "why": "Your pack is full."}
	items.remove_at(idx)
	player_corpses[key]["items"] = items
	_settle_body(key)
	HUD.refresh_inventory()
	return {"ok": true, "name": nm, "why": ""}


func take_body_all(key: String) -> Dictionary:
	# Everything that fits, notes and scrap first (they take no slot), then the items in order. Returns recover_player_corpse's summary.
	return recover_player_corpse(key)


func put_body_item(key: String, slot: int) -> Dictionary:
	# Lay ONE item from the pack on the body (the other way across the two rings). The record keeps its full state (durability, magazine, level, perks, count).
	if not player_corpses.has(key):
		return {"ok": false, "name": "", "why": "There is nothing there."}
	var inst = get_instance_at(slot) if slot >= 0 and slot < inventory.size() else null
	if inst == null:
		return {"ok": false, "name": "", "why": ""}
	var items: Array = player_corpses[key].get("items", [])
	if items.size() >= MAX_BODY_ITEMS:
		return {"ok": false, "name": inst.get_display_name(), "why": "There is no room on the body."}
	var nm: String = inst.get_display_name()
	items.append(instance_to_dict(inst))
	player_corpses[key]["items"] = items
	if HUD.selected_slot > slot:
		HUD.selected_slot -= 1
	elif HUD.selected_slot == slot:
		HUD.selected_slot = -1
	remove_from_inventory(slot)
	HUD._update_slot_highlights()
	HUD.refresh_inventory()
	return {"ok": true, "name": nm, "why": ""}


func spawn_player_corpse_into(parent: Node, floor_num: int, scene: String, apartment: String = "") -> void:
	# Place every fallen character's body that belongs HERE, searched ones too. Idempotent — never two of the same corpse
	# (a passive stair-pan backdrop and its go_live can both call in; the group guard dedupes).
	for lot in [player_corpses, player_remains]:
		for key in lot:
			if _lies_here(lot[key], floor_num, scene, apartment):
				_place_body(parent, str(key), lot[key])


func _place_body(parent: Node, key: String, data: Dictionary) -> void:
	for existing in get_tree().get_nodes_in_group("player_corpse"):
		if str(existing.get("corpse_key")) == key and not existing.is_queued_for_deletion():
			return
	var corpse = load("res://scripts/player_corpse.gd").new()
	corpse.corpse_key = key
	corpse.character = run_character(int(key)) if key.is_valid_int() else ""      # (their body is drawn from their own death clip, set before it enters the tree)
	corpse.face_left = bool(data.get("left", false))
	# Corpses saved before feet-positioning stored the player's ORIGIN (~33px above the floor);
	# ground them rather than drop them, so no remembered body is lost or left floating.
	var y := float(data.get("y", 0.0))
	if not bool(data.get("feet", false)):
		y += PLAYER_FEET_OFFSET
	corpse.global_position = Vector2(float(data.get("x", 0.0)), y)
	parent.add_child(corpse)


# ============================================================
# ZOMBIE LOOT
# ============================================================
# ~18% chance on standard zombie death. Biased toward consumables.

const ZOMBIE_LOOT_POOL = [
	"006", "006", "006",  # Bandages      weight 3   (healing only: the common one)
	"011", "011",         # Ice Pack      weight 2   (stamina only: the other common one)
	"009", "009",         # Torn Clothes  weight 2
	"010",                # Painkillers   weight 1   (heal AND give stamina back, so they are the rarer finds: owner 2026-12-25)
	"007",                # First Aid Kit weight 1
	"033", "033", "033",  # Bank Notes    weight 3 (bundle rolled at pickup)
]
const ZOMBIE_LOOT_CHANCE = 0.18


## The loot a standard zombie drops ({} = none). `pos` must be the RESTED floor position (feet - REST_LIFT) — it is
## what gets REGISTERED, so a re-entry puts the item back on the floor. (It used to be the zombie's origin, ~49 px up:
## the item hung in the air, named and collectable, with no body near it — owner round 34.) `key` is the registry key
## the live drop must carry so picking it up forgets the record.
func roll_zombie_loot(pos: Vector2, floor_num: int, scene_path: String = "") -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(master_seed) + "zloot" + str(snappedf(pos.x, 1.0)) + str(floor_num))
	if rng.randf() > ZOMBIE_LOOT_CHANCE:
		return {}
	var item_id = ZOMBIE_LOOT_POOL[rng.randi() % ZOMBIE_LOOT_POOL.size()]
	var extra: Dictionary = {}
	if scene_path != "":
		extra["scene"] = scene_path
	var key: String = add_world_drop(item_id, pos, floor_num, extra)
	return {"id": item_id, "key": key}


# ============================================================
# SAVE / LOAD
# ============================================================

func save_game(scene_path: String, record_live_zombies: bool = true) -> void:
	# Snapshot live zombie state in the current scene so reloading can't be used
	# to reset an encounter (save-scum lure exploit). Same path the floor
	# transitions use (enemy _exit_tree -> record_zombie), so a save captures
	# exactly what a walk-away would. `record_live_zombies` is false when saving
	# ACROSS a time skip (advance_run just cleared the roster): the scene still on
	# screen belongs to the character who just left, so its zombies must NOT be
	# recorded into the fresh run.
	var tree = Engine.get_main_loop() as SceneTree
	if tree and record_live_zombies:
		for z in tree.get_nodes_in_group("zombie"):
			record_zombie(z)
	var save_data = {
		"scene_path": scene_path,
		"master_seed": master_seed,
		"cast_seed": cast_seed,
		"current_floor": current_floor,
		"current_apartment_id": current_apartment_id,
		"spawn_source": spawn_source,
		"stair_spawn_side": stair_spawn_side,
		"stair_direction": stair_direction,
		"exit_spawn_x": exit_spawn_x,
		"is_first_run": is_first_run,
		"opener_seen": opener_seen,
		"packless_rule": packless_rule,
		"has_backpack": has_backpack,
		"backpack_found": backpack_found,
		"story_rule": story_rule,
		"survivor_rule": survivor_rule,
		"follow_rule": follow_rule,
		"plant_rule": plant_rule,
		"bulb_sites": bulb_sites,
		"joe_opens": joe_opens,
		"run_story_stage": run_story_stage,
		"run_story_flags": run_story_flags,
		"session_perks": session_perks,
		"handoff_items": handoff_items,
		"current_run": current_run,
		"player_health": player_health,
		"is_dying": is_dying,
		"dying_timer": dying_timer,
		"is_scavenge_mode": is_scavenge_mode,
		"stamina": stamina,
		"max_stamina": max_stamina,
		"last_rest_floor": last_rest_floor,
		"rest_available": rest_available,
		"rest_count": rest_count,
		"rest_forfeit_pending": rest_forfeit_pending,
		"last_gasp_armed": last_gasp_armed,
		"paradise_apartments": paradise_apartments,
		"anchor_items": anchor_items,
		"searched_anchors": searched_anchors,
		"opened_anchors": opened_anchors,
		"apartment_layouts": apartment_layouts,
		"active_upgrades": active_upgrades,
		"inventory": _serialize_inventory(),
		"tutorial_zombie_spawned": tutorial_zombie_spawned,
		"last_exited_apartment": last_exited_apartment,
		"saved_player_x": saved_player_x,
		"saved_player_y": saved_player_y,
		"saved_on_balcony_plane": saved_on_balcony_plane,
		"killed_zombies": killed_zombies,
		# An enemy that followed you off a floor must not re-spawn there after a load (it lives on
		# as a resident of the floor it followed you to — that'd be a duplicate).
		"followed_away": followed_away,
		"doors_ajar": doors_ajar,
		"door_visits": door_visits,
		"world_drops": world_drops,
		"player_corpses": player_corpses,
		"player_remains": player_remains,
		"run_chronicle": run_chronicle,
		"run_kills": run_kills,
		"run_scavenged": run_scavenged,
		"run_apartments_looted": run_apartments_looted,
		"visited_floors": visited_floors,
		"floors_enemy_seen": floors_enemy_seen,
		"map_sights": map_sights,
		"map_entered": map_entered,
		"map_heard": map_heard,
		"map_flats": map_flats,
		"roped_balconies": roped_balconies,
		"balcony_jump_warned": balcony_jump_warned,
		"door_states": door_states,
		"door_keys_consumed": door_keys_consumed,
		"door_was": door_was,
		"flat_stock": flat_stock,
		"floor_states_seeded": floor_states_seeded,
		"stair_blocks_cleared": stair_blocks_cleared,
		"stair_pry": stair_pry,
		"fallen_messes": fallen_messes,
		"told": told,
		"pending_stair_pulls": pending_stair_pulls,
		"barricade_keeper_state": barricade_keeper_state,
		"elevator_kit_placed": elevator_kit_placed,
		"gun_cabinets": gun_cabinets,
		"residents": residents,
		"revenants": revenants,
		"survivors": survivors,
		"havens": havens,
		"quests": quests,
		"quest_upgrades": quest_upgrades,
		"elevator_powered": elevator_powered,
		"elevator_fuses_loaded": elevator_fuses_loaded,
		"fire_dealt_with": fire_dealt_with,
		"floor_flooded": floor_flooded,
		"fire_origin_flooded": fire_origin_flooded,
		"fire_origin_x": fire_origin_x,
		"fire_cells": fire_cells,
		"fire_scars": fire_scars,
		"apartment_fire_out": apartment_fire_out,
		"zombie_positions": zombie_positions,
		"wallet_unlocked": wallet_unlocked,
		"wallet_balance": wallet_balance,
		"scrap_unlocked": scrap_unlocked,
		"scrap": scrap,
		"barricade_progress": barricade_progress,
		"merchant_stock": merchant_stock,
		"legendary_hold": legendary_hold,
		"legendary_just_purchased": legendary_just_purchased,
		"merchant_sales": merchant_sales,
		"upgrade_offers": upgrade_offers,
	}
	save_profile()   # keep the slot summary (floor / run) in step with the save
	# Written beside the old save and swapped in whole: a crash or a power cut while writing leaves the last good save, never half of one.
	var part: String = slot_save_path() + ".part"
	var file = FileAccess.open(part, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(save_data))
	var whole: bool = file.get_error() == OK
	file.close()
	if not whole:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(part))        # (a full disk)
		return
	DirAccess.rename_absolute(ProjectSettings.globalize_path(part), ProjectSettings.globalize_path(slot_save_path()))


func load_game() -> String:
	if not FileAccess.file_exists(slot_save_path()):
		return ""
	var file = FileAccess.open(slot_save_path(), FileAccess.READ)
	if not file:
		return ""
	var json = JSON.new()
	var error = json.parse(file.get_as_text())
	file.close()
	if error != OK:
		return ""
	var data = json.get_data()
	master_seed = data["master_seed"]
	cast_seed = int(data.get("cast_seed", -1))         # (a save from before the lock follows master_seed, as it always did)
	current_floor = data["current_floor"]
	current_apartment_id = data["current_apartment_id"]
	spawn_source = data["spawn_source"]
	stair_spawn_side = data["stair_spawn_side"]
	stair_direction = data["stair_direction"]
	exit_spawn_x = data["exit_spawn_x"]
	is_first_run = data["is_first_run"]
	# Old saves predate this flag: treat their opener as already seen (never replay a cold open
	# on Continue — a save made mid-tutorial used to replay the whole title card).
	opener_seen = bool(data.get("opener_seen", true))
	packless_rule = bool(data.get("packless_rule", false))
	has_backpack = bool(data.get("has_backpack", true))
	backpack_found = bool(data.get("backpack_found", has_backpack and packless_rule))
	story_rule = bool(data.get("story_rule", false))
	survivor_rule = bool(data.get("survivor_rule", false))
	follow_rule = bool(data.get("follow_rule", survivor_rule))
	plant_rule = bool(data.get("plant_rule", survivor_rule))
	bulb_sites = data.get("bulb_sites", {}) if data.get("bulb_sites", {}) is Dictionary else {}
	joe_opens = bool(data.get("joe_opens", false))
	run_story_stage = int(data.get("run_story_stage", -1))
	run_story_flags = Dictionary(data.get("run_story_flags", {}))
	# Older saves predate the session record: rebuild it from what's still visible.
	handoff_items = Array(data.get("handoff_items", []))
	door_stash_pending = []            # an uncommitted door choice belongs to the abandoned timeline
	var old_handoff: Dictionary = Dictionary(data.get("handoff_item", {}))   # v1 save: one item
	if not old_handoff.is_empty():
		handoff_items.append(old_handoff)
	var old_boons: Array = Array(data.get("run_boons", []))        # a save from before the merge: the character's boons become upgrades
	session_perks = Array(data.get("session_perks", Array(data.get("active_upgrades", [])) + old_boons))
	current_run = data["current_run"]
	player_health = data["player_health"]
	is_dying = data["is_dying"]
	dying_timer = data["dying_timer"]
	is_scavenge_mode = data["is_scavenge_mode"]
	stamina = data["stamina"]
	max_stamina = data["max_stamina"]
	last_rest_floor = data["last_rest_floor"]
	rest_available = data["rest_available"]
	rest_count = data["rest_count"]
	rest_forfeit_pending = data.get("rest_forfeit_pending", false)
	last_gasp_armed = bool(data.get("last_gasp_armed", true))      # (a save from before the boon: armed)
	reset_surge()                                                  # the adrenaline clock is never saved: a load starts it at rest
	paradise_apartments = data["paradise_apartments"]
	anchor_items = data["anchor_items"]
	searched_anchors = data["searched_anchors"]
	opened_anchors = data.get("opened_anchors", {})
	apartment_layouts = data["apartment_layouts"]
	active_upgrades = data["active_upgrades"]
	for id in old_boons:                         # the former per-character boons are upgrades now (kept for the arc)
		if not (id in active_upgrades):
			active_upgrades.append(id)
	tutorial_zombie_spawned = data["tutorial_zombie_spawned"]
	last_exited_apartment = data["last_exited_apartment"]
	saved_player_x = data["saved_player_x"]
	saved_player_y = data["saved_player_y"]
	saved_on_balcony_plane = bool(data.get("saved_on_balcony_plane", false))
	killed_zombies = data["killed_zombies"]
	followed_away = data.get("followed_away", {})
	doors_ajar = data.get("doors_ajar", {})
	door_visits = data.get("door_visits", {})
	world_drops = data.get("world_drops", {})
	player_corpses = data.get("player_corpses", {})
	player_remains = data.get("player_remains", {})
	run_chronicle = data.get("run_chronicle", [])
	var ends := outcomes_of(run_chronicle)
	if not ends.is_empty():
		run_outcomes = ends                     # (a profile from before round 87 still held the last playthrough's three deaths)
	_ensure_chronicle()
	run_kills = int(data.get("run_kills", 0))
	run_scavenged = int(data.get("run_scavenged", 0))
	run_apartments_looted = data.get("run_apartments_looted", [])
	visited_floors = data.get("visited_floors", {})
	floors_enemy_seen = data.get("floors_enemy_seen", {})
	map_sights = Dictionary(data.get("map_sights", {}))
	map_entered = Dictionary(data.get("map_entered", {}))
	map_heard = Dictionary(data.get("map_heard", {}))
	map_flats = Dictionary(data.get("map_flats", {}))
	roped_balconies = data.get("roped_balconies", {})
	balcony_jump_warned = data.get("balcony_jump_warned", false)
	door_states = data["door_states"]
	_drop_high_breaches()
	door_keys_consumed = data["door_keys_consumed"]
	door_was = data.get("door_was", {})
	flat_stock = data.get("flat_stock", {})
	stair_blocks_cleared = data.get("stair_blocks_cleared", {})
	stair_pry = data.get("stair_pry", {})
	fallen_messes = data.get("fallen_messes", {})
	told = data.get("told", {})
	pending_stair_pulls = data.get("pending_stair_pulls", {})
	barricade_keeper_state = data.get("barricade_keeper_state", {})
	elevator_kit_placed = data.get("elevator_kit_placed", {})
	gun_cabinets = data.get("gun_cabinets", {})
	residents = data.get("residents", {}) if data.get("residents", {}) is Dictionary else {}
	revenants = data.get("revenants", {}) if data.get("revenants", {}) is Dictionary else {}
	survivors = data.get("survivors", {}) if data.get("survivors", {}) is Dictionary else {}
	havens = data.get("havens", {}) if data.get("havens", {}) is Dictionary else {}
	quests = data.get("quests", {}) if data.get("quests", {}) is Dictionary else {}
	quest_upgrades = data.get("quest_upgrades", []) if data.get("quest_upgrades", []) is Array else []
	elevator_powered = bool(data.get("elevator_powered", false))
	elevator_fuses_loaded = int(data.get("elevator_fuses_loaded", 0))
	fire_dealt_with = data.get("fire_dealt_with", {})
	floor_flooded = data.get("floor_flooded", {}) if data.get("floor_flooded", {}) is Dictionary else {}
	fire_origin_flooded = data.get("fire_origin_flooded", {}) if data.get("fire_origin_flooded", {}) is Dictionary else {}
	fire_origin_x = data.get("fire_origin_x", {})
	fire_cells = data.get("fire_cells", {})
	fire_scars = {}
	var scars = data.get("fire_scars", {})
	if scars is Dictionary:
		for k in scars:
			fire_scars[str(k)] = int(scars[k])      # JSON brings the bitmask back as a float
	apartment_fire_out = data.get("apartment_fire_out", {})
	# JSON round-trips all dictionary keys as strings; this dict is keyed by int
	# floor numbers, so convert keys back or every loaded game re-seeds its floors.
	zombie_positions = data.get("zombie_positions", {})
	wallet_unlocked = data.get("wallet_unlocked", false)
	wallet_balance = int(data.get("wallet_balance", 0))
	scrap_unlocked = bool(data.get("scrap_unlocked", false))
	scrap = int(data.get("scrap", 0))
	floor_states_seeded = {}
	for k in data["floor_states_seeded"]:
		floor_states_seeded[int(k)] = data["floor_states_seeded"][k]
	barricade_progress = data.get("barricade_progress", {})
	# JSON round-trips ints as floats; normalise so loaded stock is
	# type-identical to freshly generated stock.
	merchant_stock = {}
	for k in data.get("merchant_stock", {}):
		var entries: Array = []
		for e in data["merchant_stock"][k]:
			# A save made while the shelf still held a bundle of bullets (before 2026-11-04) loses it here - the stock is
			# rebuilt as a whole on load, so every index the shop and mark_shop_item_sold use afterwards agrees.
			if str(e["item_id"]) == "016":
				continue
			var entry := {
				"item_id": str(e["item_id"]),
				"price": int(e["price"]),
				"band": str(e["band"]),
				"sold": bool(e["sold"]),
			}
			entries.append(entry)
		merchant_stock[k] = entries
	legendary_hold = data.get("legendary_hold", {})
	if not legendary_hold.is_empty():
		legendary_hold["visits_left"] = int(legendary_hold.get("visits_left", 0))
	legendary_just_purchased = bool(data.get("legendary_just_purchased", false))
	merchant_sales = data.get("merchant_sales", {})
	upgrade_offers = data.get("upgrade_offers", {})
	_deserialize_inventory(data["inventory"])
	_overloaded_last = is_overloaded()      # a saved load is not "becoming" overloaded (no notice)
	return data["scene_path"]


func delete_save() -> void:
	if FileAccess.file_exists(slot_save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_save_path()))


# ONE item's full state as JSON-safe data, and back. Used by the save, a corpse, and a dropped
# item — so a weapon keeps its durability / magazine / damage / workbench level + perks wherever it
# goes, never re-rolled or reset.
func instance_to_dict(instance) -> Dictionary:
	return {
		"item_id": instance.item_id,
		"current_durability": instance.current_durability,
		"is_depleted": instance.is_depleted,
		"target_apartment": instance.target_apartment,
		"count": instance.count,
		"mag_count": instance.mag_count,
		"is_damaged": instance.is_damaged,
		"shots_since_mark": instance.shots_since_mark,
		"level": instance.level,
		"wv": WeaponUpgrades.WORKBENCH_VERSION,
		"perks": instance.perks.duplicate(),
		"title": instance.title,
		"forged_by": instance.forged_by,
		"crossings": instance.crossings,
		"forge_paid": instance.forge_paid,
		"heal_scale": instance.heal_scale,
		"charge_cap": instance.charge_cap,
		"charge": instance.charge,
	}


func instance_from_dict(entry: Dictionary) -> ItemInstance:
	var instance = ItemInstance.new()
	instance.item_id = entry["item_id"]
	instance.current_durability = int(entry.get("current_durability", 0))
	instance.is_depleted = bool(entry.get("is_depleted", false))
	instance.target_apartment = entry.get("target_apartment", "")
	instance.count = int(entry.get("count", 1))
	instance.mag_count = int(entry.get("mag_count", 0))
	instance.is_damaged = bool(entry.get("is_damaged", false))
	instance.level = int(entry.get("level", 1))
	instance.perks = Array(entry.get("perks", []))
	# A save from before the plain first step (Lv2 = Reinforced, round 48i) counted its first PICK as Lv2: every level from there moves up one - same perks, same legendary / heirloom standing - and the
	# weapon gets the Reinforced step it never paid for. (Only a save older than THAT step: the tuning points a version-2 weapon carried are not read
	# any more - round 49m folded them into the picks; nothing is refunded, they were never bought with scrap.)
	if int(entry.get("wv", 1)) < WeaponUpgrades.REINFORCE_STEP_VERSION and instance.level >= 2 and WeaponUpgrades.can_upgrade(instance.item_id):
		instance.level += 1
		var plain: String = WeaponUpgrades.auto_perk(instance.item_id, WeaponUpgrades.REINFORCE_LEVEL)
		if plain != "" and not (plain in instance.perks):
			instance.perks.push_front(plain)
	instance.title = String(entry.get("title", ""))
	instance.forged_by = String(entry.get("forged_by", ""))
	instance.crossings = int(entry.get("crossings", 0))
	instance.forge_paid = int(entry.get("forge_paid", 0))
	instance.heal_scale = clampf(float(entry.get("heal_scale", 1.0)), 0.1, 1.0)
	instance.shots_since_mark = int(entry.get("shots_since_mark", 0))
	# A toolbox's own ceiling (round 49n). A save from before it: the toolbox it had was made single use (round 49l) or with the data's 3 - its ceiling is what it holds.
	instance.charge_cap = int(entry.get("charge_cap", 0))
	if instance.charge_cap <= 0 and ItemInstance.is_toolbox_data(instance.get_data()):
		instance.charge_cap = maxi(1, instance.current_durability)
	if ItemInstance.is_toolbox_data(instance.get_data()):
		instance.charge_cap = mini(instance.charge_cap, TOOLBOX_CHARGES)            # (one saved with three holds two)
		instance.current_durability = mini(instance.current_durability, instance.charge_cap)
	# A torch's battery (round 49t). A save from before torches worked holds none: it gets what a found torch has.
	if bool(instance.get_data().get("is_torch", false)):
		instance.charge = clampf(float(entry.get("charge", TORCH_FULL * TORCH_FOUND)), 0.0, TORCH_FULL)
	# Guns had no durability before they wore (-1 = "runs on ammo"): an old save's gun is as new.
	if instance.current_durability < 0 and instance.get_max_durability() > 0:
		instance.current_durability = instance.get_max_durability()
	# A weapon never holds more than its ceiling (round 49f made Reinforced +15%, was x1.5: a save from before it could be over).
	if instance.get_max_durability() > 0 and instance.current_durability > instance.get_max_durability():
		instance.current_durability = instance.get_max_durability()
	return instance


# Put a specific, already-built item back in a free slot (a picked-up drop keeps its state).
## A dropped stack of bullets / throwables joins a held stack of the SAME item when the two fit one slot together.
func _plain_stack_joins(held, incoming) -> bool:
	if held.item_id != incoming.item_id:
		return false
	var d: Dictionary = ItemData.get_item(held.item_id)
	var cap := 0
	if d.get("is_ammo", false):
		cap = MAX_AMMO_PER_SLOT
	elif d.get("is_throwable", false):
		cap = throwable_cap(held.item_id)
	return cap > 0 and held.count + incoming.count <= cap


func add_instance_to_inventory(instance) -> bool:
	if instance == null:
		return false
	for held in inventory:
		if medical_stacks(held, instance):          # a dropped stack of bandages rejoins the bandages in the pack
			held.count += instance.count
			return true
		if _plain_stack_joins(held, instance):      # ...and so does a dropped stack of bullets / cans / Molotovs
			held.count += instance.count
			return true
	if inventory.size() >= get_inventory_slots():
		return false
	inventory.append(instance)
	return true


func _serialize_inventory() -> Array:
	var result = []
	for instance in inventory:
		result.append(instance_to_dict(instance))
	return result


func _deserialize_inventory(data: Array) -> void:
	inventory.clear()
	for entry in data:
		inventory.append(instance_from_dict(entry))

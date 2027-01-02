extends CharacterBody2D

const SPEED = 150.0
const SPRINT_SPEED = 300.0
const CROUCH_SPEED = 60.0
const SCAVENGE_SPEED = 80.0
const PUSH_DURATION = 0.8
const PUSH_RANGE = 40.0
# LOW THINGS ARE KICKED (owner round 77, killed by a Bloated: "I couldn't tell if I was pushing it back or not... as that enemy is low down, the push animation should be a kick"). The same button, price and rules;
# it is quicker than the shove and sends them further.
const KICK_DURATION := 0.5
const KICK_SPEED := 430.0          # ... about 40 px along the floor, where a shove is 9 (the shove's own 9 px was the "couldn't tell")
const KICK_UNDER := 52.0           # px over the floor: drawn no higher than this is low (a person is 85-90)
const KICK_HOP := 9.0
const PUSH_BEHIND_PENALTY := 40.0   # a push prefers the enemy in front of you over one behind
const PUSH_FORCE = 100.0
const PUSH_STRIKE_SLACK := 6.0       # anything within its OWN strike reach (+ this) can be shoved, however far back in a crowd it stands
const PUSH_STRIKER_FIRST := 45.0     # px: of those in front, the one whose blow is on its way is shoved before one that only stands nearer (three crowd ranks: enemy_crowd.GAP)
const PUSH_SPENT_PENALTY := 500.0    # an enemy already reeling from a shove is picked last — another shove on it is wasted
const PUSH_MAKE_WAY_RANGE := 90.0    # a shove also lets the player slip past the rest of the line this close on that side
const MODE_SWITCH_TIME = 0.3      # the weapon comes off the back or the hip in this (0.2 until round 71: too short to see)
const TORCH_REACH_TIME := 0.3     # the torch out of a pocket and back; it does not stop the player: any move or blow cuts it short

const DEV_MODE = true
# F1 item spawning is now a typed prompt (dev_item_prompt.gd) — pick any item by
# number instead of cycling. F2 (dev_force_hazards) CYCLES floor hazards one at a
# time (WorldState.dev_hazard_mode: off → barricades → fire lv1 → fire lv2 → fire
# lv3 → off), so each can be tested in a vacuum without overlap. Stairwell ENEMIES
# are NOT a hazard — they're normal enemy seeding (WorldState.stair_enemy_count).

# Stamina (round 54c: a RESOURCE, not a timer - docs/STAMINA.md; every number is a dial in scripts/stamina_rules.gd, folded with the character's and the upgrades' modifiers in WorldState)
# Running, walking at the combat pace, swinging, shoving and the dive roll SPEND it; rest, an Ice Pack and - in the scavenge stance only - the reserve refill give it back. Run or walk it to ZERO
# and the character COLLAPSES: no movement for a few seconds while the things can still reach them (`is_exhausted`, `_begin_collapse`, `_exhausted_tick`). A swing, a shove, a roll or a climb can
# never take the bar to zero (cost + a sliver, StaminaRules.can_pay), so a collapse only ever comes from running out of breath, never from fighting.
# THE DIVE ROLL (owner 2026-11-17: "a forward roll when running and press crouch… it rolls the player lower so they dive under things. Fully wipes out the stamina bar, just
# like a push would… roll past an enemy without taking damage, but it's not a big distance, so if they mis-roll they could end up in a pack of enemies or too close to another
# enemy with no stamina. Risk v reward"). Sprint + move + the crouch key: a short low forward roll. NOTHING can hurt you while it lasts, the dead let you through, a flyer passes
# over you (you are low), and it costs what a shove costs (WorldState.push_cost(), round 54c: it was the whole bar). Docs: docs/ENEMY_MOVEMENT.md "The dive roll".
const ROLL_TIME := 0.46
const ROLL_DISTANCE := 118.0               # px: not a big distance
var is_rolling := false
var _roll_t := 0.0
var _roll_dir := 1.0
var _roll_was_crouching := false

var is_exhausted := false                  # out of breath: down on the floor, no movement, the things can still reach us (WorldState.get_collapse_time() seconds)
var exhaust_timer: float = 0.0

# Weapon attack
const WEAPON_RANGES = {
	"knife": 32.0,
	"sword": 50.0,
	"bat": 65.0
}
# A knife 2 and a sword 3 (round 60; both were 1). At 1 a blade needed 4.7 swings for a floor-15 Servant (a blade's last blow also fails to finish it four times in ten) against a hammer's 1.7: the rare sword cost
# 47 breath a kill to the hammer's 22 and lost to three Servants, a kitchen knife killed one and a half in its whole life and lost to two (tools/fight_lab.tscn `kill`, `groups --weapon=`; docs/ENEMY_TUNING.md).
# Now the three cost about the same breath a kill and differ in what they are like: a knife is cheap, quick, short and soon spent; a sword is quick and lasts; a blunt weapon is slow, reaches furthest and knocks down.
const WEAPON_DAMAGE = {
	"knife": 2,
	"sword": 3,
	"bat": 3
}
const WEAPON_COOLDOWN = {
	"knife": 0.3,
	"sword": 0.45,
	"bat": 0.8
}
# A real BAT (cricket, baseball, aluminium) is swung in two hands (round 87, owner: a sword "should be faster than a bat attack as it is lighter, damage though should be more for the bat... durability higher on a
# bat... But that slow attack should really hinder it"). The blunt family's row above stays the hammer's and the golf club's; a Servant strikes about once a second, so a bat that misses is a blow taken.
# Round 88 (owner: "A cricket bat should definitely be slower than the aluminium baseball bat for example and much slower than the sword"): each bat its own weight. [damage, seconds from one blow to the next]
const BATS := {
	"aluminium baseball bat": [4, 1.05],
	"baseball bat": [4, 1.3],
	"cricket bat": [5, 1.6]
}
const BAT_STRIKE := 0.3            # seconds of the blow itself, once it comes down: the weight is in the lift before it and the gathering after, never a slow-motion strike
const SECOND_SHARE := 0.5          # what a sweep (Sweeping Blow, Cleave) has left for the second body it meets, rounded up
const BAT_LANDS := 0.4             # ...of that is the lift over the shoulder: the blow falls on the drawing's third frame of five, not on the press. Whatever hits them while it is up there stops it


static func is_heavy_bat(d: Dictionary) -> bool:
	return BATS.has(str(d.get("name", "")).to_lower())


## What one blow with this weapon does, and how long before the next, before perks. Everything that fights with, shows or measures a melee weapon asks these two.
static func blow_damage(kind: String, d: Dictionary) -> int:
	return int(BATS[str(d["name"]).to_lower()][0]) if is_heavy_bat(d) else int(WEAPON_DAMAGE.get(kind, 1))


static func blow_time(kind: String, d: Dictionary) -> float:
	return float(BATS[str(d["name"]).to_lower()][1]) if is_heavy_bat(d) else float(WEAPON_COOLDOWN.get(kind, 0.5))
const GUN_KICK_TIME := 0.4         # how long the drawn hands jump and settle after a shot
const GUN_RANGE_CLOSE = 120.0
const GUN_RANGE_MID = 250.0

var is_attacking: bool = false
var attack_cooldown_timer: float = 0.0
# ATTACK INPUT BUFFER (owner: "equip item and attack should never have hiccups"). An attack
# press that arrives while a swing is still cooling down, or while the stance is switching,
# used to be silently DROPPED. Now it's held for a short window and fires the moment the
# player can swing — so a press is never lost to timing.
const ATTACK_BUFFER_TIME := 0.35
var _attack_buffered_until: float = -1.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

enum HealthState {HEALTHY, HURT, INJURED, WOUNDED, SEVERELY_WOUNDED, DYING}
var health_state: HealthState = HealthState.HEALTHY

var is_crouching = false
var is_kick := false               # the shove under way is a kick
var is_running = false          # actively sprint-moving this frame (a dark hiding spot and a Seam's slash read it; fire does not: BurnClock)
var burn_points: int = 0        # fire ticks not yet worth a health stage (receive_burn: two make one)

# --- ANTI-STUCK SAFETY NET (owner: "there can be NO blockages preventing a player from
# moving otherwise the gameplay is destroyed"). The flat plane pins Y (_move_locked), so a
# solid body dead ahead — a live/burning zombie or boss at a door, a re-solidify jam, a
# corpse that somehow stayed solid, a crowd — is an absolute wall the player can't slide
# around. This GUARANTEES escape, universally and independent of any enemy's own passable
# API (the big zombie/boss has none): if the player is trying to walk but hasn't moved for
# STUCK_UNJAM_TIME, the PLAYER adds a collision exception to every nearby body so it slides
# straight through, then drops each exception the instant that body is clear. Never permanent.
const STUCK_UNJAM_TIME := 0.5     # seconds of zero progress while trying to move → phase through
const UNJAM_ADD_RANGE := 90.0     # only phase bodies this close (the thing actually pinning you)
const UNJAM_CLEAR_RANGE := 58.0   # re-solidify a phased body once it's this far horizontally
const UNJAM_PROGRESS := 3.0       # net px from the reference x that count as "moving" (a ±0.6 px/frame jitter never reaches it)
var _stuck_time: float = 0.0
var _unjam_ref_x: float = 0.0     # where the player was the last time they made real progress (or stopped trying to move)
var _phased_bodies: Array = []    # bodies the player is currently phasing through
var _hide_phased: Array = []      # the ones among them a HIDDEN player let through (they also got an exception on their own side: Player._hide_phase)
var is_pushing = false
var _hold_cam_tween: Tween = null
# The pack's camera pan (pack_frame.gd): while the pack is open the camera steps aside so the ring sits LEFT of the player. The spring's state: how far (world px) the camera centre
# stands from where it would with no pan (negative = left, so the player is slid right of centre), its speed, the camera's own local x (handed back EXACTLY when the pan is over),
# and whether the pan has the camera at all (at rest nothing is ever written to it).
var _pack_cam_s: float = 0.0
var _pack_cam_v: float = 0.0
var _pack_cam_base: float = 0.0
var _pack_cam_live: bool = false
var _push_hint_at: float = -10.0       # when "can't shove while searching" was last said (rate limit)
var push_timer = 0.0
var is_hit = false
var hit_flash_timer = 0.0
const HIT_FLASH_DURATION = 0.5

var is_dying = false
var dying_timer = 0.0
const DYING_TIME = 8.0
const DEATH_BEAT = 2.0   # seconds the death animation plays before the game-over screen
# The jet's reach, wave by wave: [seconds after the spray starts, px AHEAD of the nozzle]. Each wave
# douses from EXTINGUISH_BEHIND behind the player to that far ahead — the fire is beaten back from
# the nozzle outward. Total = the old single blast (radius 130 centred 45 ahead: 85 behind, 175 ahead).
const EXTINGUISH_WAVES := [[0.35, 60.0], [0.7, 120.0], [1.0, 175.0]]
const EXTINGUISH_BEHIND := 85.0
var is_dead = false

var is_switching_mode = false
var mode_switch_timer = 0.0

# Depth approach-walk framework: for 2D-hallway depth, the player steps UP the
# screen (−Y) toward a door before entering (or to knock). While a cutscene
# move runs, normal control/input is suspended. Art (knock/enter frames) comes
# later; this is the movement scaffold. See docs/TUTORIAL.md.
# Small on purpose: the player's feet should reach the line where the door
# meets the floor, not float up into the doorway (playtest — 26 was too high).
const APPROACH_DEPTH = 12.0     # how far "into" the hallway (up) the player steps
const APPROACH_TIME = 0.35
const BACK_STEP_TIME = 0.28     # stepping up to / down from set-back furniture (the back plane)
const EXIT_WALK_SPEED = 90.0    # walking out of an apartment: ONE steady walk into the doorway and through it (px/s) …
const EXIT_WALK_MIN_TIME = 0.42 # … never shorter than this (a player already at the door still takes a beat to go through) …
const EXIT_STEP_SHARE = 0.60    # … stepping up to the door's depth over the first 60% of the path (a diagonal), level after that,
const EXIT_FADE_SHARE = 0.55    # … and fading into the corridor's dark over the last 55% of it
# Melee reach is HEIGHT-INDEPENDENT: the corridor is one plane, but the rigs have
# different ORIGINS (player ~388, zombies ~370-374 — feet all on 419), so a euclidean
# distance folds an ~18px vertical gap into every range check and shortens reach. We gate
# on HORIZONTAL distance with this vertical tolerance instead — big enough to cover any
# rig-origin gap, small enough to still exclude a genuinely off-plane enemy (a corridor
# zombie while you're up on a balcony, or one still lurking in the stair shaft).
const MELEE_PLANE_TOLERANCE = 48.0
const KNOCK_PAUSE = 0.5
var is_cutscene: bool = false
var untouchable: bool = false          # no blow lands (stairwell.gd, while a pried barricade comes down around a held player)
# Set when the player commits to leaving the building (lobby door): from here the escape can't be
# undone by a stray hit or the dying countdown — it would otherwise run BOTH the death flow and the
# exit flow at once.
var escaping: bool = false
# Balcony descent (THREE_RUN_ARC): lashing a rope is a timed, SILENT channel the
# player stands still for — and can be interrupted by a hit. Once lashed the rope
# stays as a permanent balcony fixture (WorldState.roped_balconies).
const BALCONY_LASH_TIME = 2.5
var is_lashing: bool = false
var _lash_cancel: bool = false
# A no-rope jump takes a deliberate second press (with a warning first).
const BALCONY_JUMP_CONFIRM_WINDOW = 4.0
var _jump_confirm_time: float = 0.0
# The balcony is a real walkable SPACE (2.5D): W steps the player up onto its
# own plane (higher Y line, sprite slightly smaller for depth), where they can
# move left/right between the rails; S steps back inside. Descent (rope/jump)
# is only offered ON the plane. It is NOT a safe island: enemies climb up too.
# The numbers are the balcony's own (scripts/balcony_geo.gd — owner round 14: the balcony is a loggia
# behind an opening in the back wall, its floor at the wall/floor seam, so the step up goes further
# UP and BACK than it used to: feet 353 → 319, drawn at 0.74).
const BalconyGeo = preload("res://scripts/balcony_geo.gd")
const BALCONY_PLANE_RISE = BalconyGeo.RISE
const BALCONY_PLANE_SCALE = BalconyGeo.SCALE
const BALCONY_HALF_WIDTH = BalconyGeo.HALF_WIDTH
const BALCONY_STEP_TIME = 0.4
var on_balcony_plane: bool = false
var back_spot: Node = null          # the BACK (scavenge) plane spot we're stepped up to (back_plane_spot.gd)
# THE TORCH (owner 2026-11-10: "get the flashlight working… for now using the gun animations, and then the flashlight can be a natural light source for darkness"; docs/TORCH_AND_DARK.md).
# The Torch (015) in hand + the use key = a real cone of light the way we face (a PointLight2D: it lights the wall, the floor and whatever stands in it, like every other light),
# held in the gun's aiming pose. Lit, it runs its battery down (ItemInstance.charge, WorldState.TORCH_FULL seconds); a Battery (021) refills it. A lit torch in the dark is also
# what the dead see you by (Stealth.sight_scale) — switching it off is how you disappear.
const TORCH_ENERGY_BY_RUN := [0.5, 1.0, 1.55]     # additive, like every light: barely needed by day, the thing you see by at night
const TORCH_SCALE := 0.95                         # x the 256 px cookie reach = ~243 world px of beam
const TORCH_COLOR := Color(1.0, 0.95, 0.82)
const TORCH_LENS := Vector2(9.0, -7.0)            # the lens from our origin, facing right (the aiming pose's hands)
const TORCH_REACH := 9.0                          # fist to lens on the drawn torch, held.png px
const TORCH_HUD_EVERY := 1.0                      # how often the in-hand vial is redrawn as the battery runs down
var torch_on: bool = false
var _torch_light: PointLight2D = null
var _torch_inst: ItemInstance = null              # the torch that is lit
var _torch_hud_t := 0.0

# STEALTH (docs/STEALTH_SPACES.md): hidden inside a wardrobe / cupboard (stealth_spot.gd). `conceal` is what the dead's sight reads (Stealth.conceal_of).
var conceal: String = "none"        # Stealth.NONE / COVER / HIDDEN
var hide_spot: Node = null          # the hiding place we are in
var _hide_fx: Node = null           # the washed-out screen (stealth_fx.gd)
const HIDE_STEP_TIME = 0.3          # sliding to the middle of the piece
const HIDE_GRACE_MSEC = 250         # the press that hides us must not also bring us out
var _hide_doomed_by: Node = null    # a dead thing too close when we hid: it saw us go in, and finds us when _hide_doomed_t runs out
var _hide_doomed_t := 0.0
var _hide_msec := -100000
var _hide_return_y := 0.0           # THE walking line while a piece (the bath) has the player risen off it, or climbing back down; 0 = on the line (never a half-way y: see enter_hide)
var _hide_tween: Tween = null       # the climb in / the climb out: only one at a time
var _hide_was_crouching := false    # the stance before a STANDING hiding place (a doorway's wall) stood us up
var _back_return_y := 0.0           # the walking line to step back down to
var _back_base_scale := Vector2.ONE
var _back_stepping := false         # mid step-up / step-down tween
var _overlay: Node = null            # the character's hand-drawn overlay (scripts/hand_drawn_overlay.gd; all four have one since round 61), found on first use; stays null when their drawings are switched off
var _crouch_down_t := 0.0            # seconds of the crouching-down drawing still to show (Joe's overlay), counted from the moment the stance begins
var _was_crouching := false
var _search_node: Node2D = null     # the node whose loot panel is open (loot_ui.open tells us): Joe stands turned toward it for the search (owner 2026-12-08)
const SEARCH_TURN_DEADZONE := 6.0   # px: a node this close to Joe's own x leaves his facing as it was
var balcony_plane_y: float = 0.0
var balcony_center_x: float = 0.0
var _plane_return_y: float = 0.0
var _plane_base_scale: Vector2 = Vector2.ONE
var _plane_base_pos: Vector2 = Vector2.ZERO

# Audio (docs/SOUND_STEALTH.md audio pass). Carpet steps for the quiet
# gaits, concrete for the loud ones — the sound mirrors the noise model.
const GUNSHOT_STREAM = preload("res://assets/audio/gunshot.wav")
const MELEE_THUNK = [
	preload("res://assets/audio/impacts/impactWood_medium_000.ogg"),
	preload("res://assets/audio/impacts/impactWood_medium_001.ogg"),
	preload("res://assets/audio/impacts/impactWood_medium_002.ogg"),
]
const MELEE_SLICE = [
	preload("res://assets/audio/impacts/knifeSlice.ogg"),
	preload("res://assets/audio/impacts/knifeSlice2.ogg"),
]
# Step cadence (s) and loudness (dB) per gait — tuned to the noise radii.
const FOOTSTEP_INTERVAL = {"crouch": 0.55, "scavenge": 0.50, "walk": 0.38, "run": 0.26}
const FOOTSTEP_VOLUME = {"crouch": -22.0, "scavenge": -16.0, "walk": -10.0, "run": -5.0}
var footstep_player: AudioStreamPlayer2D = null
var gunshot_player: AudioStreamPlayer2D = null
var melee_player: AudioStreamPlayer2D = null
var footstep_timer: float = 0.0
const ACHE_GAP := Vector2(9.0, 16.0)
var _ache_t: float = 4.0

# Click-to-move (playtest feedback): LMB sets a walk target. Keyboard input
# always overrides. In scavenge mode a far anchor click walks + auto-loots;
# in combat mode clicking a far zombie walks over and swings once.
var move_target_x: float = 0.0
var has_move_target: bool = false
var run_to := false                    # the clicked place is run to, not walked
const RUN_TO_KEEPS := 0.2              # ... until this share of the breath is left
var pending_anchor: Node = null
var pending_attack: Node = null
var auto_stance_was_crouching: bool = false
var auto_stance_changed: bool = false

# Listen (docs/SOUND_STEALTH.md): rooted, real-time, interruptible by damage.
const LISTEN_DURATION = 3.0
const LISTEN_AMBUSH_ALERT_CHANCE = 0.18
const LISTEN_AMBUSH_SPAWN_CHANCE = 0.08
var is_listening: bool = false
var listen_timer: float = 0.0
var listen_report_line: String = ""
var _listen_report: Dictionary = {}

# The BACKPACK (docs/BACKPACK.md): click the pack (or its key) → kneel → the pack opens and its ring
# is the inventory → stand. The world does NOT slow: rooted and low, real time, so anything that
# reaches you gets a free hit and slams the pack shut. pack_wheel.gd is the view + input; the
# state lives here so every "is the player free?" rule sees it.
const PACK_KNEEL_TIME := 0.45
const PACK_STAND_TIME := 0.3
const HELD_PACK := preload("res://scripts/held_pack.gd")
var pack_phase: String = ""              # "" | "kneel" | "open" | "stand"
var pack_timer: float = 0.0
var _pack_was_crouching: bool = false
var _pack_base_x: float = 0.0
var _pack_feet_dy: float = 33.0          # feet below the sprite's origin (skew pivots there)
var _pack_prop: Node2D = null
var _pack_k_at_stand: float = 0.0        # the lean when the stand-up began
var _pack_stand_total: float = PACK_STAND_TIME
var _pack_k: float = 0.0                 # how far down the lean is (0 upright .. 1 fully at the pack)


func _ready() -> void:
	add_to_group("player")
	WorldState.loot_open = false  # defensive: never carry a stuck loot lock into a new scene
	WorldState.interaction_handled = false       # ...nor the last place's spent press (a character who died mid-search left it on for the next one)
	# ACTOR LAYER (z 1) — the player, like enemies, always renders above the
	# corridor backdrop (walls, static doors, the merchant's elevator doors,
	# and future dynamic door art at z 0). Keep new door/entrance visuals at
	# z 0 and they'll sit behind bodies automatically.
	z_index = 1
	_setup_player_light()
	BabyBundle.on_player(self)                    # (quest 003: seen only while there is a baby to carry)
	PlayerRig.apply(self, animated_sprite, WorldState.current_character())       # the new characters' sprites (scripts/player_rig.gd); a no-op if a character has no art
	GroundShadow.attach(self, animated_sprite)        # the contact shadow under the feet (scripts/ground_shadow.gd)
	DarkSpot.ensure(self)                             # the dark itself is a place to hide (scripts/dark_spot.gd): one per player, always where they are
	_setup_gun_animations()
	add_child(BuildingSounds.new())
	footstep_player = AudioStreamPlayer2D.new()
	footstep_player.name = "FootstepPlayer"
	footstep_player.max_distance = 500.0
	add_child(footstep_player)
	gunshot_player = AudioStreamPlayer2D.new()
	gunshot_player.name = "GunshotPlayer"
	gunshot_player.stream = GUNSHOT_STREAM
	gunshot_player.volume_db = -4.0
	gunshot_player.max_distance = 2500.0
	add_child(gunshot_player)
	melee_player = AudioStreamPlayer2D.new()
	melee_player.name = "MeleePlayer"
	melee_player.volume_db = -6.0
	melee_player.max_distance = 500.0
	add_child(melee_player)
	# Entering a room/stairs while listening frees the old player node; make
	# sure a lingering grey overlay is cleared for this fresh scene.
	if HUD.listen_overlay != null:
		HUD.listen_overlay.abort()
	health_state = HealthState.values()[WorldState.player_health]
	is_dying = WorldState.is_dying
	dying_timer = WorldState.dying_timer
	if health_state == HealthState.DYING and not is_dying:       # (a save made in the death beat: the last step of health always means dying, or they could neither live nor die)
		is_dying = true
		WorldState.is_dying = true
	HUD.update_portrait(health_state)
	HUD.update_mode_indicator()
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	HUD.refresh_inventory()
	# God mode no longer flares "God Mode ON" on every scene load (it clobbered
	# other feedback and spammed on room/stairwell entry). The F3 toggle still
	# announces ON/OFF when you change it. If a DEV action queued a message for
	# after a rebuild (e.g. the F2 hazard toggle), surface it now.
	if WorldState.pending_dev_feedback != "":
		HUD.show_feedback(WorldState.pending_dev_feedback)
		WorldState.pending_dev_feedback = ""


func _physics_process(delta: float) -> void:
	# (Round 77, owner: "I don't mean the player character should turn red": the figure is never tinted; the avatar's face flashes, scripts/hud_avatar.gd.) The hurt beat must wear off whatever state we're in — it used to tick
	# only on the normal-movement path below, so a hit taken while dying, listening, switching
	# stance or mid-cutscene (door approach, stair/balcony step) left the player SOLID RED until
	# that state ended (the whole dying countdown). Ticked first, before any early return.
	if is_hit:
		hit_flash_timer -= delta
		if hit_flash_timer <= 0:
			is_hit = false
			animated_sprite.modulate = Color(1, 1, 1, 1)
	_carry_tick()
	_torch_tick(delta)
	WorldState.tick_surge(delta)          # the Adrenaline Junkie clock runs in every state - hiding, collapsed, mid-switch - not only while the legs move
	if is_dead:
		return

	# Anything else that takes over the body (a door's approach walk, a lash, a listen, the pack, a scripted scene) ends the hiding: the screen and the camera must never
	# be left washed out and zoomed while the player is somewhere else.
	if hide_spot != null and (is_cutscene or escaping or is_lashing or is_listening or pack_phase != "") \
			and Time.get_ticks_msec() - _hide_msec >= HIDE_GRACE_MSEC:
		leave_hide()
	# The plane keeper: out of the tub, with nothing climbing us down any more, we are ON the walking line. Whatever stopped the climb (a scene
	# event, a killed tween), the player never keeps a plane the floor does not have.
	if hide_spot == null and _hide_return_y != 0.0 and (_hide_tween == null or not _hide_tween.is_valid() or not _hide_tween.is_running()):
		_hide_landed()
	# A scripted approach/knock owns the body — skip normal control. Escaping = the same, for good.
	if is_cutscene or escaping:
		return

	# Lashing a rope: rooted and silent, vulnerable to a hit (which cancels it).
	if is_lashing:
		velocity.x = 0
		_move_locked()
		return

	if is_dying:
		if not Transition.busy:                                  # (never behind a fade: the player is about to be freed with the scene, and the game over with them)
			dying_timer -= delta
		WorldState.dying_timer = dying_timer
		if dying_timer <= 0:
			_die()
		var dying_direction = Input.get_axis("move_left", "move_right")
		velocity.x = dying_direction * CROUCH_SPEED * 0.5
		if dying_direction != 0.0 and not is_dead:
			animated_sprite.flip_h = dying_direction < 0.0      # (they face the way they stagger)
		if not is_dead:
			_set_pose("dying_walk" if dying_direction != 0.0 else "dying_idle")      # Joe's hunched, holding-the-body drawings (hand_drawn_overlay.gd); everyone else's sprite plays on as it did
		_move_locked()
		return

	if is_exhausted:
		_exhausted_tick(delta)         # out of breath: down on the floor for a few seconds, no movement, the things can still reach us (docs/STAMINA.md)
		return

	if is_switching_mode:
		mode_switch_timer -= delta
		_reach_tick(delta)
		velocity.x = 0
		_move_locked()
		if mode_switch_timer <= 0:
			is_switching_mode = false
			_reach_clip = ""
			WorldState.is_scavenge_mode = !WorldState.is_scavenge_mode
			animated_sprite.play("idle")
			HUD.update_mode_indicator()
		return

	if pack_phase != "":
		_pack_tick(delta)
		return

	if is_listening:
		_set_pose("listen")
		# Rooted and vulnerable — the world keeps moving while you focus.
		# ANY break (movement, or an action) cancels the listen immediately
		# with NO report. Only holding still to the end delivers the read.
		if Input.get_axis("move_left", "move_right") != 0 \
				or Input.is_action_just_pressed("interact") \
				or Input.is_action_just_pressed("mode_toggle") \
				or Input.is_action_just_pressed("attack") \
				or Input.is_action_just_pressed("push"):
			_cancel_listen()
			return
		velocity.x = 0
		_move_locked()
		listen_timer -= delta
		if listen_timer <= 0:
			_finish_listen()
		return

	if Input.is_action_just_pressed("mode_toggle"):
		request_mode_toggle()
		return

	if is_rolling:
		_roll_t -= delta
		_roll_pass_through()
		if _roll_t <= 0.0:
			_end_roll()
	if Input.is_action_just_pressed("crouch_toggle") and hide_spot == null and not is_rolling:       # (hidden, you stay down: the stance is the hiding)
		if can_start_roll():
			_start_roll()                          # running + crouch = the dive roll
		else:
			is_crouching = !is_crouching

	_blow_tick(delta)
	if attack_cooldown_timer > 0:
		attack_cooldown_timer -= delta
		if attack_cooldown_timer <= 0:
			is_attacking = false
	_try_buffered_attack()          # a press queued mid-swing / mid-switch fires as soon as it can

	var direction = Input.get_axis("move_left", "move_right")
	# Click-to-move: keyboard always overrides; otherwise steer toward the
	# clicked point and resolve any queued anchor-loot / zombie-attack there.
	if direction != 0:
		_clear_move_target()
	elif has_move_target:
		var dx = move_target_x - global_position.x
		if abs(dx) <= 8.0:
			if hide_spot == null:                 # (hidden, a click on something right beside us brings us out first - the hiding's own block, below - and THEN we have arrived)
				_arrive_at_move_target()
		else:
			direction = signf(dx)
	# Stepped up at set-back furniture (the BACK plane): a LANE along the wall (round 87, owner: "there should have been more Y plane space up there to allow Alex to move across... so he's not going up
	# coming down going up coming down"). Left / right walk along it from cupboard to cupboard, S steps down, and so does walking on against its end for a moment; a click off it steps down, then walks.
	if back_spot != null:
		if not is_instance_valid(back_spot):
			_drop_back_plane()
		elif Input.is_action_just_pressed("move_down"):
			# (an open loot panel is left first: a full inventory once trapped the player up here, S ignored while the panel was open)
			get_tree().call_group("loot_ui", "leave")
			exit_back_plane()
			direction = 0
		elif has_move_target and not _target_on_back_spot():
			exit_back_plane(true)
			direction = 0
		else:
			if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
				get_tree().call_group("loot_ui", "leave")
			var lane: Vector2 = back_spot.lane
			if direction != 0 and (global_position.x <= lane.x + 0.5 if direction < 0 else global_position.x >= lane.y - 0.5):
				_lane_end_t += delta
				if _lane_end_t >= LANE_END_HOLD:
					exit_back_plane()                  # walked off the end of it: down, and on along the floor
				direction = 0
			elif direction != 0:
				_lane_end_t = 0.0
				back_spot = back_spot.nearest_to(global_position.x)
	# Hidden inside a piece of furniture (stealth_spot.gd): not a walking plane either, and nothing moves us — ONE more press of [interact] brings us out (owner round 49q), or a click
	# elsewhere (click-to-move) walks us out. The walking keys, an attack, a shove and the stance toggle do NOTHING in there: a hidden player holding still is the whole point.
	if hide_spot != null:
		if not is_instance_valid(hide_spot):
			leave_hide()
		elif Time.get_ticks_msec() - _hide_msec < HIDE_GRACE_MSEC:
			pass            # the press that brought us in is still "just pressed" for a frame or two: it must not take us straight out again (the pack had the same bug)
		elif _hide_doomed_by != null:
			# A dead thing was too close when we dived in: it saw us go. Nothing brings us out of this beat (no second chance — owner round 49q), and then it has us.
			_hide_phase()
			_hide_doomed_t -= delta
			if _hide_doomed_t <= 0.0:
				var by = _hide_doomed_by
				_hide_doomed_by = null
				found_hiding(by if is_instance_valid(by) else null)
		elif Input.is_action_just_pressed("interact"):
			InteractArbiter.claim()         # this press is spent on coming out: the hiding place must not take it again in this frame's idle step, nor the door beside it
			leave_hide(false, true)
		elif has_move_target:
			leave_hide(true, true)
		else:
			_hide_phase()
		direction = 0
	# A run needs breath in the bar - anything above zero. It is spent a frame at a time (`_stamina_tick`) and the bar running out IS the collapse, so there is no floor to hover on.
	var can_sprint_stamina = WorldState.stamina > 0.0 or WorldState.god_mode
	var is_sprinting = Input.is_action_pressed("sprint") and not is_crouching and can_sprint_stamina
	# A double click / tap (or, searching, a right click) on the floor RUNS there, in either stance - as in This War of Mine (owner 2026-12-31). It never runs anybody into the ground: short of breath it walks the rest.
	if run_to and has_move_target and not is_crouching and (WorldState.stamina > WorldState.get_max_stamina() * RUN_TO_KEEPS or WorldState.god_mode):
		is_sprinting = true

	if not WorldState.is_scavenge_mode:
		if Input.is_action_just_pressed("push") and not is_pushing and hide_spot == null:
			# The HUD gate is for a mouse button (RMB) pressed ON a widget. A touch / pad press arrives as an action whose
			# pointer is wherever the last tap emulated a mouse — on a phone that is the PUSH button itself, so gating
			# there made PUSH dead (owner phone playtest). Headless can't see it (`_is_mouse_over_hud` is false there).
			if not push_blocked_by_hud(SettingsManager.last_device, _is_mouse_over_hud()):
				_do_push()
	elif Input.is_action_just_pressed("push") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):      # (searching, a right click on the floor runs there)
		# Shoving is a combat move. Say so instead of doing nothing (a touch player has no other clue why PUSH is dead).
		var now_s: float = Time.get_ticks_msec() / 1000.0
		if now_s - _push_hint_at > 2.0:
			_push_hint_at = now_s
			HUD.show_feedback("Can't shove while searching — press {mode_toggle} for combat.")

	if is_pushing:
		push_timer -= delta
		if push_timer <= 0:
			is_pushing = false

	WorldState.sync_overload()      # a load with no backpack halves the stamina bar the same frame
	# Actively running (sprint gait, moving).
	is_running = is_sprinting and direction != 0 and (WorldState.stamina > 0 or WorldState.god_mode)
	_stamina_tick(delta, direction, is_sprinting)
	if is_exhausted:                # that step used the last of the breath: down this frame, not the next
		velocity.x = 0
		_move_locked()
		return

	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true

	var current_speed = SPEED
	if WorldState.is_scavenge_mode:
		current_speed = SCAVENGE_SPEED
	elif is_sprinting and WorldState.stamina > 0:
		current_speed = SPRINT_SPEED * WorldState.get_sprint_speed_mult()   # The Neighbour runs slower
	elif is_crouching:
		current_speed = CROUCH_SPEED
	current_speed *= WorldState.get_move_speed_mult()
	current_speed *= GROUND_SLOW.mult()                # a sticky floor (the Bulb's gloop, scripts/gloop.gd) slows a walker; 1.0 anywhere else

	# JOE'S OWN DRAWINGS where the template has none (hand_drawn_overlay.gd `set_pose`): the crouching-down plays through once when the stance begins (while they are still), a crouched search reaches low.
	var pose := ""
	if is_crouching and not _was_crouching and not is_rolling:
		_crouch_down_t = _overlay_seconds("crouch_down")
	elif not is_crouching or direction != 0:
		_crouch_down_t = 0.0
	if _was_crouching and not is_crouching and not is_rolling:
		_stand_up_t = _overlay_seconds("crouch_down") * STAND_UP_RATE
	elif is_crouching or direction != 0:
		_stand_up_t = 0.0
	if is_crouching or direction != 0:
		_dip_t = 0.0
	_crouch_down_t = maxf(_crouch_down_t - delta, 0.0)
	_stand_up_t = maxf(_stand_up_t - delta, 0.0)
	_dip_t = maxf(_dip_t - delta, 0.0)
	_was_crouching = is_crouching
	# SEARCHING TOWARD THE THING (owner 2026-12-08: "rotating to NW/NE would be preferable rather than having Joe seemingly always look forward toward the player. We need dynamic movement now we have
	# animation sprites"): while the loot panel is open on a node and he stands still, Joe turns to face it - the sprite flips toward it, and his back three-quarter drawings play (`grab_up`, `crouch_grab_up`)
	var search_turned := false
	if not WorldState.loot_open:
		_search_node = null
	elif _search_node != null and is_instance_valid(_search_node) and direction == 0 and not is_rolling:
		var dx: float = _search_node.global_position.x - global_position.x
		if absf(dx) > SEARCH_TURN_DEADZONE:
			animated_sprite.flip_h = dx < 0.0
		search_turned = true
	var hide_anim: String = PlayerRig.hide_anim(hide_spot) if hide_spot != null and is_instance_valid(hide_spot) else ""
	if is_rolling:
		_play_roll_anim()
	elif hide_anim != "" and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(hide_anim):
		animated_sprite.play(hide_anim)   # hidden: the pose for THIS hiding place (wardrobe, bath, behind a sofa, flat to a wall, the dark)
	elif is_crouching:
		if direction == 0:
			animated_sprite.play("crouch_idle")
			if _crouch_down_t > 0.0:
				pose = "crouch_down"                       # (down first, then the hands go in: a low thing is seen to be got down to)
			elif WorldState.loot_open:
				pose = "crouch_grab_up" if search_turned else "crouch_grab"         # searching a low shelf or a drawer, crouched (turned toward it when it is known)
		else:
			animated_sprite.play("crouch_walk")
	elif WorldState.loot_open and direction == 0 and PlayerRig.has(animated_sprite, "grab"):
		animated_sprite.play("grab")                  # searching a shelf / a drawer: the hand reaches in and rummages
		if search_turned:
			pose = "grab_up"                          # ... turned toward it, feeling slowly along it (Joe's back three-quarter drawing; the template's own plays for anyone else)
	elif is_pushing:
		animated_sprite.play("punch_jab")
		velocity.x = 0
	elif is_hit:
		pass
	elif is_attacking:
		pass
	else:
		var equipped_weapon = _get_equipped_weapon_type()
		if torch_on:
			equipped_weapon = "torch"
		elif WorldState.is_scavenge_mode:
			equipped_weapon = ""             # put away: they stand and walk with their hands free
		# a lit torch is held out in its own pose (it used the gun's until round 50a)
		if direction == 0:
			match equipped_weapon:
				"sword", "knife", "bat": PlayerRig.play_as(animated_sprite, _held_pose() + "_idle", PlayerRig.hold_anim(animated_sprite, equipped_weapon, "idle"))
				"gun": PlayerRig.play_as(animated_sprite, "gun_idle", "gun_idle")
				"torch": PlayerRig.play_as(animated_sprite, "torch_idle", PlayerRig.torch_anim(animated_sprite, "idle"))
				_: animated_sprite.play("idle")
		elif is_sprinting and WorldState.stamina > 0:
			match equipped_weapon:
				"sword", "knife", "bat": PlayerRig.play_as(animated_sprite, _held_pose() + "_run", PlayerRig.hold_anim(animated_sprite, equipped_weapon, "run"))
				"gun": PlayerRig.play_as(animated_sprite, "gun_run", "gun_run")
				"torch": PlayerRig.play_as(animated_sprite, "torch_run", PlayerRig.torch_anim(animated_sprite, "run"))
				_: animated_sprite.play("run")
		else:
			match equipped_weapon:
				"sword", "knife", "bat": PlayerRig.play_as(animated_sprite, _held_pose() + "_walk", PlayerRig.hold_anim(animated_sprite, equipped_weapon, "walk"))
				"gun": PlayerRig.play_as(animated_sprite, "gun_walk", "gun_walk")
				"torch": PlayerRig.play_as(animated_sprite, "torch_walk", PlayerRig.torch_anim(animated_sprite, "walk"))
				_: animated_sprite.play("walk")

	if pose == "" and hide_spot != null:
		pose = PlayerRig.hide_pose(hide_spot)       # (a character with no such drawing keeps the crouch or the stand)
	if _reach_clip != "" and (pose != "" or direction != 0 or is_attacking or is_pushing or is_rolling or is_hit):
		_reach_clip = ""                            # (a torch half out of the pocket: whatever they do next comes first)
	if not _reach_tick(delta):
		if pose == "" and not is_crouching and direction == 0 and (_stand_up_t > 0.0 or _dip_t > 0.0) and not (WorldState.loot_open or is_attacking or is_pushing or is_rolling or is_hit):
			_set_pose("crouch_down", 0.2, _dip_depth())       # back up again (the same drawings, the other way), or down and up for something taken off the floor
		else:
			_set_pose(pose)
	if is_rolling:
		velocity.x = _roll_dir * ROLL_DISTANCE / ROLL_TIME      # a committed roll: no steering, no stopping
	elif is_pushing:
		velocity.x = move_toward(velocity.x, 0, SPEED * 2)
	elif direction != 0:
		velocity.x = direction * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
	_move_locked()

	if back_spot != null and is_instance_valid(back_spot):
		global_position = Vector2(clampf(global_position.x, back_spot.lane.x, back_spot.lane.y), _back_return_y - back_spot.rise)
	# On the balcony plane: held to the balcony's own line, clamped between the
	# rails (its X collision bounds), free to move left/right; S steps back in.
	if on_balcony_plane:
		global_position.y = balcony_plane_y
		global_position.x = clampf(global_position.x,
			balcony_center_x - BALCONY_HALF_WIDTH, balcony_center_x + BALCONY_HALF_WIDTH)
		if Input.is_action_just_pressed("move_down"):
			exit_balcony_plane()

	# Movement noise (under the hood — docs/SOUND_STEALTH.md): louder gaits
	# are audible further. Zombies whose sight misses you can still hear you.
	if direction != 0 and not is_pushing:
		var noise_key = "walk"
		if is_crouching:
			noise_key = "crouch"
		elif WorldState.is_scavenge_mode:
			noise_key = "scavenge"
		elif is_sprinting and WorldState.stamina > 0:
			noise_key = "run"
		WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS[noise_key] * WorldState.get_noise_mult(), 0.5)
		footstep_timer -= delta
		if footstep_timer <= 0.0:
			footstep_timer = FOOTSTEP_INTERVAL[noise_key]
			footstep_player.stream = Foley.one(Foley.step_set(noise_key, _in_flat()))
			footstep_player.volume_db = FOOTSTEP_VOLUME[noise_key]
			footstep_player.pitch_scale = randf_range(0.92, 1.08)
			footstep_player.play()
	else:
		footstep_timer = 0.0
	_ache(delta)
	_sync_gait_cadence()


## The loot panel has opened on `node` (loot_ui.open): Joe turns toward it for the search. Ignored when it is not a 2D node; forgotten by the next frame the panel is shut.
func face_search_node(node: Node) -> void:
	_search_node = node as Node2D
	if _search_node != null:
		auto_stance_for_anchor(_search_node.global_position.y)


# GETTING DOWN TO LOW THINGS (round 87; owner: "if a node is low, then the player must crouch to scavenge it. We need the player to get into the habit... I am totally okay with clicking space to search auto
# crouches the character, and even stands them up after taking or not taking, but it needs to have the animation at least"). Anything below the hip is searched from a crouch, wherever it is and however
# the search was started (every one of them comes through `face_search_node`), and they stand up again when it shuts. What is taken in one press off the floor is a dip: down and up.
const LOW_BELOW := 5.0                     # px under the body's origin: the hip, 28 px over the floor
const STAND_UP_RATE := 0.7                 # of the time going down took
const DIP_TIME := 0.5
var _stand_up_t := 0.0
var _dip_t := 0.0


func is_low(y: float) -> bool:
	return y > global_position.y + LOW_BELOW


## Something at height `y` was just taken without a search panel: down for it and up again, if it is low and they are on their feet. Moving off cuts it short.
func dip_for(y: float) -> void:
	if is_low(y) and not is_crouching and not is_rolling and hide_spot == null and pack_phase == "":
		_dip_t = DIP_TIME


## How far down they are (0..1) in the stand-up or the dip.
func _dip_depth() -> float:
	if _dip_t > 0.0:
		return sin((_dip_t / DIP_TIME) * PI)
	return clampf(_stand_up_t / maxf(_overlay_seconds("crouch_down") * STAND_UP_RATE, 0.01), 0.0, 1.0)


## Ask the hand-drawn overlay (scripts/hand_drawn_overlay.gd) to draw the clip `name` instead of the template's animation for `ttl` seconds, again with every call ("" = no pose, at once); `scrub` >= 0 shows
## it at exactly that fraction of its length. A no-op when there is no overlay (the character's drawings are switched off): the template sprite plays on as it always did.
func _set_pose(name: String, ttl: float = 0.2, scrub: float = -1.0) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		_overlay = get_node_or_null("HandDrawnOverlay")
		if _overlay == null:
			return
	_overlay.set_pose(StringName(name), ttl, scrub)


## What the drawn hands hold this frame: the lit torch, else the weapon in the selected slot (a blow that breaks or spends it keeps it in the fist until the blow is over).
const HELD_BY_TYPE := HandDrawnOverlay.HELD_BY_TYPE


func _carry_tick() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		_overlay = get_node_or_null("HandDrawnOverlay")
		if _overlay == null:
			return
	var kind := _get_equipped_weapon_type()
	var selected := _held_id(kind) if kind != "" else ""
	_wear_tick(selected)
	if is_cutscene or is_dead or is_dying or escaping or hide_spot != null:
		_reach_clip = ""                        # (something else has the body)
	if _reach_clip != "":
		_overlay.carry(_reach_item)
	elif torch_on:
		_overlay.carry("torch")
	elif is_attacking:
		if selected != "":
			_overlay.carry(selected)             # (a blow that spends the weapon keeps it in the fist until the blow is over)
	else:
		_overlay.carry("" if WorldState.is_scavenge_mode else selected)      # searching, both hands are free: it is on the back or the hip


## Which drawing stands for the weapon in the selected slot: its own, else its type's.
func _held_id(kind: String) -> String:
	return _drawn_id(str(WorldState.get_item_id_at(HUD.selected_slot)), kind)


func _drawn_id(id: String, kind: String) -> String:
	return HandDrawnOverlay.drawn_id(id, kind)


## A bat, a cricket bat or a golf club is held in both hands (owner, round 70b); a blade or a hammer in one. The list is tools/art/neighbours.py TWO_HANDED.
func _two_handed() -> bool:
	return NeighbourRig.meta()["held"]["two_handed"].has(_held_id(_get_equipped_weapon_type()))


## A sword is carried out in front, low and pointing ahead, like a fencer's (owner, round 90: "a lower angle and more sticking forward like a fencer"): the two-handed stance's own strips, the blade a step flatter (HandDrawnOverlay.turn_of).
func _held_pose() -> String:
	return "hold2" if _two_handed() or _held_id(_get_equipped_weapon_type()) == HandDrawnOverlay.LEVELLED else "hold"


## The drawing of a blow: the two-handed swing is for what is held in two hands (a hammer comes down in one, as the sword's cut does).
func _held_blow(weapon_type: String) -> String:
	return "swing_sword" if weapon_type == "bat" and not _two_handed() else "swing_" + weapon_type


## How long the overlay's clip of that name takes to play through, seconds (0.0 when there is no overlay or no such clip).
func _overlay_seconds(name: String) -> float:
	if _overlay == null or not is_instance_valid(_overlay):
		_overlay = get_node_or_null("HandDrawnOverlay")
	return _overlay.clip_seconds(StringName(name)) if _overlay != null else 0.0


## The walk / run / crouch-walk plays at the rate its drawn feet match the ground speed (owner 2026-11-24: the leg movement looked wrong - the feet slid): scale = |velocity| / the
## speed the art is right for (PlayerRig.design_speed). Any other animation plays at its own rate.
var _gait_synced := false


func _sync_gait_cadence() -> void:
	if animated_sprite == null or is_rolling:
		return
	var d: float = PlayerRig.design_speed(String(animated_sprite.animation))
	if d > 0.0:
		animated_sprite.speed_scale = clampf(absf(velocity.x) / d, 0.3, 1.8)
		_gait_synced = true
	elif _gait_synced:
		animated_sprite.speed_scale = 1.0
		_gait_synced = false


## ONE FRAME OF STAMINA (docs/STAMINA.md, scripts/stamina_rules.gd). Running and walking at the COMBAT pace spend it; the SCAVENGE stance refills the reserve (and only the reserve: up to the
## line); nothing else touches it - a crouch-walk and a stand in combat stance neither cost nor refill. A step that takes the bar to ZERO is the collapse. God mode pays and collapses nothing.
func _stamina_tick(delta: float, direction: float, sprinting: bool) -> void:
	if WorldState.god_mode:
		return
	var before: float = WorldState.stamina
	var spent := false
	if direction != 0 and sprinting:
		WorldState.try_start_surge()             # ADRENALINE: a run in the reserve, with the perk and off cooldown, starts the surge...
		if not WorldState.run_is_free():         # ...and while it lasts (and the bar stays in the reserve) the run costs nothing
			spent = true
			WorldState.stamina = StaminaRules.drain(WorldState.stamina, WorldState.get_run_drain(), delta)
	elif direction != 0 and not is_pushing and not is_crouching and not WorldState.is_scavenge_mode:
		spent = true
		WorldState.stamina = StaminaRules.drain(WorldState.stamina, WorldState.get_walk_drain(), delta)
	elif WorldState.is_scavenge_mode and not WorldState.refill_held():
		WorldState.stamina = StaminaRules.refill(WorldState.stamina, WorldState.get_reserve_line(), WorldState.get_refill_rate(), delta)
	if WorldState.stamina != before:
		HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	if spent and StaminaRules.is_collapse(WorldState.stamina):
		_begin_collapse()


## The rope climb's price (StaminaRules.CLIMB_COST): never the last point - a climb is not a collapse.
func _pay_climb() -> void:
	WorldState.stamina = StaminaRules.after_climb(WorldState.stamina, WorldState.BALCONY_STAMINA_COST)
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())


## Out of breath: the character goes down. No movement, no swing, no shove, no stance change for `get_collapse_time()` seconds (the reserve refills meanwhile, as in the scavenge stance),
## the things can still reach them - and they get up in the SCAVENGE stance with what came back. Not a death and not a hit: nothing is lost but the seconds.
func _begin_collapse() -> void:
	if is_exhausted or WorldState.god_mode or is_dead or is_dying:
		return
	if WorldState.take_last_gasp():          # the run boon: the first collapse after each rest does not happen
		_last_gasp()
		return
	is_exhausted = true
	exhaust_timer = WorldState.get_collapse_time()
	is_running = false
	is_pushing = false
	push_timer = 0.0
	is_attacking = false
	attack_cooldown_timer = 0.0
	_blow = {}
	_attack_buffered_until = -1.0
	_clear_move_target()
	velocity.x = 0
	Foley.say(self, "pant")
	HUD.show_feedback("Out of breath!", true)


## LAST GASP: the breath that would have floored the character is spent instead. They stay on their feet on ONE point, drop out of the run and into the scavenge stance (so the reserve
## starts to refill at once, and a run for it is not on the cards), and keep control: nothing is lost but the boon, until the next rest.
func _last_gasp() -> void:
	WorldState.stamina = StaminaRules.SLIVER
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	is_running = false
	if not WorldState.is_scavenge_mode:
		WorldState.is_scavenge_mode = true
		HUD.update_mode_indicator()
	Foley.say(self, "pant")
	HUD.show_feedback("Last gasp - still on your feet.", true)


func _exhausted_tick(delta: float) -> void:
	exhaust_timer -= delta
	var throat = get_node_or_null("Throat")
	if throat == null or not throat.playing:
		Foley.say(self, "pant")
	var before: float = WorldState.stamina
	WorldState.stamina = StaminaRules.refill(WorldState.stamina, WorldState.get_reserve_line(), WorldState.get_refill_rate(), delta)
	if WorldState.stamina != before:
		HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	velocity.x = 0
	_move_locked()
	_exhausted_pose()
	if exhaust_timer <= 0.0:
		_end_collapse()


func _end_collapse() -> void:
	is_exhausted = false
	exhaust_timer = 0.0
	if not WorldState.is_scavenge_mode:
		WorldState.is_scavenge_mode = true          # up on their feet in the slow, quiet stance: a run for it is not on the cards
		HUD.update_mode_indicator()
	_set_pose("")
	animated_sprite.play("idle")


## THE COLLAPSE'S LOOK is a PLACEHOLDER (docs/STAMINA.md "Art"): Joe's doubled-over drawing (the dying clip's hold) and, for everyone else, the template's crouch. A real "exhausted"
## clip is a Pixel Lab job once the owner subscribes (one generation for Joe, about five for the cast).
func _exhausted_pose() -> void:
	_set_pose("dying_idle")
	var frames: SpriteFrames = animated_sprite.sprite_frames
	if frames != null and frames.has_animation("crouch_idle") and animated_sprite.animation != "crouch_idle":
		animated_sprite.play("crouch_idle")


## True when a sprinting, moving player may dive-roll right now: it needs the same bar a shove needs.
func can_start_roll() -> bool:
	if is_rolling or is_crouching or is_attacking or is_pushing or is_hit or is_dead or is_dying or is_exhausted or is_cutscene or on_balcony_plane or hide_spot != null:
		return false
	if WorldState.is_scavenge_mode or pack_phase != "" or is_listening or is_switching_mode or escaping:
		return false
	if not Input.is_action_pressed("sprint") or Input.get_axis("move_left", "move_right") == 0.0:
		return false
	return WorldState.can_pay_stamina(WorldState.push_cost())


func _start_roll() -> void:
	Foley.say(self, "effort")
	Foley.at(get_parent(), "cloth", global_position, -8.0, 0.8)
	Foley.later(get_parent(), 0.16, "fall", global_position, -19.0, 1.15)
	_roll_dir = signf(Input.get_axis("move_left", "move_right"))
	if _roll_dir == 0.0:
		_roll_dir = -1.0 if animated_sprite.flip_h else 1.0
	is_rolling = true
	_roll_t = ROLL_TIME
	_roll_was_crouching = is_crouching
	is_crouching = true                          # LOW: a flyer's bite passes over a crouching body, and it is the crouch the flyer lets through
	is_running = false
	animated_sprite.flip_h = _roll_dir < 0.0
	_clear_move_target()
	if not WorldState.god_mode:
		WorldState.stamina = StaminaRules.pay(WorldState.stamina, WorldState.push_cost())
		HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS["run"] * WorldState.get_noise_mult(), 0.5)
	_roll_pass_through()


## The dead within the roll's reach let the roller through (every frame of it: an enemy never firms up while `is_rolling`; afterwards it does once you are clear - enemy._try_resolidify).
func _roll_pass_through() -> void:
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and z.has_method("_make_passable_to_player") and absf(z.global_position.x - global_position.x) < ROLL_DISTANCE + 90.0:
			z._make_passable_to_player()


func _end_roll() -> void:
	if not is_rolling:
		return
	is_rolling = false
	is_crouching = false                         # up on their feet (a roll ends standing; the stance toggle is unchanged by it)
	animated_sprite.speed_scale = 1.0


## The roll animation, stretched so one turn takes exactly ROLL_TIME (the old sprite has none: it falls back to the crouch).
func _play_roll_anim() -> void:
	var frames: SpriteFrames = animated_sprite.sprite_frames
	if frames != null and frames.has_animation("roll"):
		var n: int = frames.get_frame_count("roll")
		var fps: float = maxf(0.1, frames.get_animation_speed("roll"))
		animated_sprite.speed_scale = (float(n) / fps) / ROLL_TIME
		if animated_sprite.animation != "roll":
			animated_sprite.play("roll")
	else:
		animated_sprite.play("crouch_walk")


func _move_locked() -> void:
	# FLAT WALKING PLANE: there is no gravity — the player only moves horizontally. Enemies
	# (a run-3 crowd, a boss at a door) may block sideways, but must NEVER push the player off
	# the floor line: move_and_slide's depenetration rides the player UP onto a crowd (a
	# Y-plane break — stranded on top of enemies). Hold Y to where it was before the slide.
	# Used by EVERY move path (idle, walk, listen, mode-switch, lashing, dying) so no state
	# leaks the plane. Balcony/cutscene manage Y themselves, so skip the pin for them.
	var y := global_position.y
	var from_x := global_position.x
	# "Trying to move" = commanded horizontal velocity, and NOT already dealing with the blocker
	# via combat (attack/push have their own means to clear it, so the net stays out of fights).
	var wants_move := absf(velocity.x) > 1.0 and not is_pushing and not is_attacking and not is_cutscene
	move_and_slide()
	if not on_balcony_plane and not is_cutscene:
		global_position.y = y
		_hold_at_blaze(from_x)
	_update_unjam(wants_move)


## A BLAZE cannot be crossed on foot (FireField.hold): walking, sprinting and rolling all stop at the edge of the heat.
const TOO_HOT_LINES := ["The flames are too hot to pass.", "Too hot. I can't get through that.", "No. Those flames are too hot to pass."]
const TOO_HOT_EVERY := 6.0
const RUN_BACK_LINE := "It's all round me. Back the way I came!"
var _fire_safe_x: float = INF        # the last x stood at outside a blaze's flames on this floor
var _fire_safe_field: Node = null
var _too_hot_msec: int = -100000


func _hold_at_blaze(from_x: float) -> void:
	var field := _my_fire_field()
	if field == null or not field.has_method("hold") or field.get_parent() != get_parent() or field.walls().is_empty():
		_fire_safe_field = null
		return
	if field != _fire_safe_field:
		_fire_safe_field = field
		_fire_safe_x = INF
	var to_x := global_position.x
	var got: float = field.hold(from_x, to_x, _fire_safe_x)
	var was_out: bool = not _in_blaze(field, from_x)
	if was_out:
		_fire_safe_x = from_x
	if not is_equal_approx(got, to_x):
		global_position.x = got
		velocity.x = 0.0
		_clear_move_target()
		if Time.get_ticks_msec() - _too_hot_msec > int(TOO_HOT_EVERY * 1000.0):
			_too_hot_msec = Time.get_ticks_msec()
			HUD.show_speech(TOO_HOT_LINES[randi() % TOO_HOT_LINES.size()], 3.0)
	elif was_out and _in_blaze(field, to_x):
		HUD.show_speech(RUN_BACK_LINE, 2.5)


func _in_blaze(field: Node, x: float) -> bool:
	for w in field.walls():
		if x > w.x and x < w.y:
			return true
	return false


func _update_unjam(wants_move: bool) -> void:
	# Release every body the player has cleared (or that's gone) so it turns solid again the
	# instant it's no longer the thing pinning the player — the net is momentary, never a
	# permanent walk-through.
	for i in range(_phased_bodies.size() - 1, -1, -1):
		var b = _phased_bodies[i]
		if not is_instance_valid(b):
			_phased_bodies.remove_at(i)
			continue
		if absf(b.global_position.x - global_position.x) > UNJAM_CLEAR_RANGE:
			remove_collision_exception_with(b)
			if b in _hide_phased:
				b.remove_collision_exception_with(self)       # (the other half of a hidden player's pass-through exception, _hide_phase)
				_hide_phased.erase(b)
			_phased_bodies.remove_at(i)
	# Genuinely stuck? (trying to move, but no NET horizontal progress since the last time it made some.) A real wall
	# (corridor end) trips this too but has no zombie nearby to phase, so it's a harmless no-op.
	# Progress is measured against a REFERENCE x, not frame to frame: pinned between a solid body and a defender's endless fight the
	# player jitters ±0.6 px a frame (depenetration against the body, the slide back out), which beat the old "moved < 0.5 this frame"
	# test every other frame, kept the timer at zero and so kept the net from ever firing (the descent bot's 30-75 s pins, round 49f).
	# A jitter never gets the player UNJAM_PROGRESS px from where they were; a real walk (slowest 42 px/s) does it in a tenth of a second.
	if wants_move:
		if absf(global_position.x - _unjam_ref_x) >= UNJAM_PROGRESS:
			_unjam_ref_x = global_position.x
			_stuck_time = 0.0
		else:
			_stuck_time += get_physics_process_delta_time()
		if _stuck_time >= STUCK_UNJAM_TIME:
			for z in get_tree().get_nodes_in_group("zombie"):
				if not is_instance_valid(z) or not (z is PhysicsBody2D):
					continue
				if z.has_method("keeps_player_out") and z.keeps_player_out():
					continue                      # the Bulb is a wall that has to be KILLED (it never fights a body standing against it): "stuck" against it is not a jam to phase out of
				if absf(z.global_position.x - global_position.x) <= UNJAM_ADD_RANGE:
					# Added EVERY stuck frame, not once: a zombie takes the exception off ITSELF when it re-solidifies
					# (enemy_zombie_standard._try_resolidify / the big one remove the mutual exception once the player is horizontally
					# clear of its body), and the old "already in my list" test then never phased it again — the player stood pinned for
					# good (found by the descent bot in god mode: stuck timer 30 s and counting). Adding twice is harmless.
					# (Do not ask get_collision_exceptions() whether it is still there: it resolves every excepted RID to an object and
					# logs "Parameter body is null" once per freed zombie, per call — 2469 lines in one bot run.)
					add_collision_exception_with(z)
					if not (z in _phased_bodies):
						_phased_bodies.append(z)
	else:
		_stuck_time = 0.0


func _setup_player_light() -> void:
	# A FAINT personal aura so the player is never a black silhouette in an unlit
	# stretch — just enough to read their own footing, not enough to light the room
	# (the wall sconces + fire do that). Real PointLight2D, so it plays with the
	# ambient darkness like every other light.
	var aura := PointLight2D.new()
	aura.name = "PlayerAura"
	aura.texture = load("res://scripts/floor_lighting.gd").light_texture()
	aura.color = Color(1.0, 0.94, 0.82)
	aura.energy = WorldState.player_aura_energy()
	aura.texture_scale = WorldState.player_aura_scale()
	aura.position = Vector2(0, -10)
	add_child(aura)


func _setup_gun_animations() -> void:
	# Gun animations are built at runtime from the character-template sheets so
	# the hand-tuned SpriteFrames in player.tscn stays untouched. An art pass
	# can bake these into the scene later; the has_animation guard makes that a
	# safe no-op here. Sheets: shoot 2H = 10 frames, running aiming = 8 frames.
	var frames = animated_sprite.sprite_frames
	if frames.has_animation("gun_shoot"):
		return
	var shoot_tex = preload("res://assets/2D-Pixel-Art-Character-Template/Shooting (two-handed)/player shoot 2H 48x48.png")
	var aim_tex = preload("res://assets/2D-Pixel-Art-Character-Template/Shooting (running and aiming)/Player Running Aiming 48x48.png")

	frames.add_animation("gun_idle")
	frames.set_animation_loop("gun_idle", true)
	frames.set_animation_speed("gun_idle", 8.0)
	frames.add_frame("gun_idle", _atlas_frame(shoot_tex, 0))

	frames.add_animation("gun_walk")
	frames.set_animation_loop("gun_walk", true)
	frames.set_animation_speed("gun_walk", 8.0)
	for i in range(8):
		frames.add_frame("gun_walk", _atlas_frame(aim_tex, i))

	frames.add_animation("gun_run")
	frames.set_animation_loop("gun_run", true)
	frames.set_animation_speed("gun_run", 14.0)
	for i in range(8):
		frames.add_frame("gun_run", _atlas_frame(aim_tex, i))

	frames.add_animation("gun_shoot")
	frames.set_animation_loop("gun_shoot", false)
	frames.set_animation_speed("gun_shoot", 16.0)
	for i in range(10):
		frames.add_frame("gun_shoot", _atlas_frame(shoot_tex, i))


func _atlas_frame(sheet: Texture2D, index: int) -> AtlasTexture:
	var atlas = AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(index * 48, 0, 48, 48)
	return atlas


func _get_equipped_weapon_type() -> String:
	var slot = HUD.selected_slot
	if slot < 0 or slot >= WorldState.inventory.size():
		return ""
	var item_data = ItemData.get_item(WorldState.get_item_id_at(slot))
	if not item_data.get("is_weapon", false):
		return ""
	return _get_weapon_type(item_data)


func _get_weapon_type(item_data: Dictionary) -> String:
	return HandDrawnOverlay.weapon_kind(item_data)


func _get_weapon_damage_type(weapon_type: String) -> String:
	match weapon_type:
		"knife", "sword": return "blade"
		"bat": return "bludgeon"
		"gun": return "bullet"
	return "blunt"


# The balcony plane: the player only fights what shares its line (room floor vs balcony — see
# scripts/enemy_plane.gd). A zombie on the floor under the balcony can't be hit from it, and can't
# hit back, until one of you steps to the other line.
const ENEMY_PLANE := preload("res://scripts/enemy_plane.gd")
const EnemyFeet := preload("res://scripts/enemy_feet.gd")
const GROUND_SLOW := preload("res://scripts/ground_slow.gd")          # a sticky floor slows walking (round 51e: the Bulb's gloop)
func _same_plane(zombie: Node) -> bool:
	return ENEMY_PLANE.same_plane(zombie, self)


# HURT enemies (scripts/enemy_hurt.gd) — blinking, can't attack, passable. A swing/shot prefers an
# unhurt one in reach; hitting hurt ones in a row misses a little more each time (5%, then 10%).
const HURT_PRIORITY_PENALTY := 1000.0
const HURT_MISS_STEP := 0.05
const HURT_MISS_MAX := 0.10
var _hurt_streak: int = 0

func _is_hurt(zombie: Node) -> bool:
	return zombie != null and zombie.has_method("is_hurt") and zombie.is_hurt()


# A RISER still lying there (enemy_zombie_standard.start_riser) looks like one of the dead: a swing,
# shot or shove goes to anything standing first, so a fight beside a body doesn't wake it by accident.
const LYING_PRIORITY_PENALTY := 2000.0

func _lying_penalty(zombie: Node) -> float:
	return LYING_PRIORITY_PENALTY if zombie != null and zombie.has_method("is_riser_down") and zombie.is_riser_down() else 0.0

func _hurt_miss_chance() -> float:
	return minf(HURT_MISS_MAX, HURT_MISS_STEP * float(_hurt_streak))

func _hurt_miss(target: Node, roll: float = -1.0) -> bool:
	if not _is_hurt(target):
		_hurt_streak = 0
		return false
	_hurt_streak += 1
	return (randf() if roll < 0.0 else roll) < _hurt_miss_chance()


## Everything a swing / shot / shove can land on: the dead, plus any living RESIDENT (resident_npc.gd —
## kept out of the "zombie" group so no zombie system touches it).
func _combat_targets() -> Array:
	return get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("resident_target")


func _zombie_body_radius(zombie: Node) -> float:
	# Melee range is measured to the target's collision EDGE, not its centre.
	# The boss capsule (radius 35) is wider than a knife's whole range (32), so
	# centre-to-centre checks made small weapons physically unable to hit it.
	var shape_node = zombie.get_node_or_null("CollisionShape2D")
	if shape_node:
		# Measure to the target's real horizontal half-extent so reach is consistent
		# across rigs. The Crawler is a WIDE, LOW box (RectangleShape2D) — without this
		# it fell back to 10 and a swing needed you ~30px closer than its body implied.
		if shape_node.shape is CapsuleShape2D:
			return shape_node.shape.radius
		if shape_node.shape is RectangleShape2D:
			return shape_node.shape.size.x * 0.5
	return 10.0

## What one swing of this weapon costs THIS character, in points (docs/STAMINA.md): the weapon type's price, then the character's trait (the Tenant -15 %, the Super -30 %), then the
## workbench perk Featherweight. The swing pays it and Second Wind gives it back, so both read this ONE function.
func _swing_cost(instance: ItemInstance, weapon_type: String) -> float:
	return WorldState.swing_cost(weapon_type) * instance.perk_mult("stamina")


func _do_melee_attack(instance: ItemInstance, slot_index: int) -> void:
	if is_attacking or is_rolling or is_exhausted:
		return
	var item_data = instance.get_data()
	var weapon_type = _get_weapon_type(item_data)
	if weapon_type == "" or weapon_type == "gun":
		return
	if instance.is_depleted:
		HUD.show_feedback("It's broken — mend it at a workbench, with a toolbox.", true)
		return
	var stamina_cost: float = _swing_cost(instance, weapon_type)
	# A swing is paid in points (a knife 7, a sword 10, a bat 13 - all under a shove) and needs its cost + a sliver in the bar: a swing can never be what empties it.
	if not WorldState.can_pay_stamina(stamina_cost):
		HUD.show_feedback("Too winded to swing.", true)
		return

	if not WorldState.god_mode:
		WorldState.stamina = StaminaRules.pay(WorldState.stamina, stamina_cost)
		HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())

	is_attacking = true
	attack_cooldown_timer = blow_time(weapon_type, item_data) * instance.perk_mult("cooldown")   # tuning: Handling
	PlayerRig.play_as(animated_sprite, _held_blow(weapon_type), PlayerRig.swing_anim(animated_sprite, weapon_type), attack_cooldown_timer,
		Vector2(attack_cooldown_timer * BAT_LANDS, BAT_STRIKE) if is_heavy_bat(item_data) else Vector2.ZERO)      # the weapon in hand (knife / sword / bat), or the old single swing
	Foley.effort(self)
	if is_heavy_bat(item_data):
		_blow = {"weapon": instance, "slot": slot_index, "t": attack_cooldown_timer * BAT_LANDS}
		return
	_land_blow(instance, slot_index)


# A heavy bat on its way up (round 87; owner, of three ambushers and a bat with Cleave: "didn't take a single hit of damage despite there being three enemies. It felt a little unfair"). {} when nothing is.
var _blow: Dictionary = {}


func _blow_tick(delta: float) -> void:
	if _blow.is_empty():
		return
	var w: ItemInstance = _blow["weapon"]
	if not is_attacking or is_hit or is_rolling or is_pushing or is_dead or is_dying or is_cutscene or not WorldState.inventory.has(w):
		_blow = {}                            # knocked out of it, or it is no longer in their hands
		return
	_blow["t"] = float(_blow["t"]) - delta
	if float(_blow["t"]) <= 0.0:
		var slot: int = _blow["slot"]
		_blow = {}
		_land_blow(w, slot)


## The blow falls: whatever is in front of them and in reach NOW.
func _land_blow(instance: ItemInstance, slot_index: int) -> void:
	var item_data = instance.get_data()
	var weapon_type = _get_weapon_type(item_data)
	Foley.swing(self, weapon_type)            # the air, hit or miss: what it lands on speaks for itself below
	var attack_range = WEAPON_RANGES.get(weapon_type, 40.0) + instance.perk_add("reach")      # tuning: Reach
	var damage: int = blow_damage(weapon_type, item_data) + WorldState.get_melee_damage_bonus() \
		+ int(instance.perk_add("damage"))       # workbench perk (Heavy Head) + tuning (Weight)
	damage = max(damage, 1)
	var damage_type = _get_weapon_damage_type(weapon_type)
	var hit_something = false
	var zombies = _combat_targets()
	# Gather every zombie in range and within the facing arc, then strike ONE at
	# random. A single swing must never clear a bunched group — each hit lands on
	# one enemy, so hordes stay a real threat.
	# One swing strikes ONE enemy — the NEAREST valid one, so you never hit a
	# boss behind the zombie that's currently mauling you. (Was random pick.)
	var target: Node = null
	var target_dist: float = 99999.0
	var second: Node = null                   # the next-nearest, for a Sweeping Blow
	var second_dist: float = 99999.0
	for zombie in zombies:
		if zombie.is_dead:
			continue
		# Range gate: edge distance (centre minus body radius) so small weapons can
		# reach the boss's wide capsule. Priority: RAW centre distance — using edge
		# distance for priority handed the boss a radius-sized head start, so it
		# stole hits from standards visibly in front of it.
		# HEIGHT-INDEPENDENT: gate on HORIZONTAL edge distance + a vertical tolerance, so
		# the rigs' ~18px origin gap (feet all on 419) can't shorten reach or miss. An enemy
		# genuinely off this plane (balcony / mid-stair) is excluded by the tolerance.
		var dx = zombie.global_position.x - global_position.x
		var dy = absf(zombie.global_position.y - global_position.y)
		if dy > MELEE_PLANE_TOLERANCE or not _same_plane(zombie):
			continue
		if zombie.has_method("can_be_meleed") and not zombie.can_be_meleed():
			continue          # a flyer up in the high half of its bob: the swing goes under it
		var edge_dist = absf(dx) - _zombie_body_radius(zombie)
		if edge_dist <= attack_range:
			var facing_right = not animated_sprite.flip_h
			if (facing_right and dx > -16.0) or (not facing_right and dx < 16.0):
				# Priority = an UNHURT enemy first (a hurt one is blinking, can't attack and can be
				# slipped past — work through the pack), then nearest by horizontal edge distance.
				var key: float = edge_dist + (HURT_PRIORITY_PENALTY if _is_hurt(zombie) else 0.0) + _lying_penalty(zombie)
				if zombie.has_method("receive_damage") and key < target_dist:
					second = target
					second_dist = target_dist
					target_dist = key
					target = zombie
				elif zombie.has_method("receive_damage") and key < second_dist:
					second = zombie
					second_dist = key
	if target != null and _hurt_miss(target):
		# Hammering a hurt enemy again and again costs a little accuracy (up to +10%).
		HUD.show_feedback("Missed.")
		target = null
		second = null
	if target != null:
		target.receive_damage(_perk_blow(instance, target, damage), damage_type)
		Foley.hit(target, weapon_type)
		hit_something = true
		_weapon_mods_on_hit(instance, target)
		# Sweeping Blow: the same swing also catches the next enemy in reach.
		if second != null and instance.has_perk_flag("sweep") and not second.is_dead:
			second.receive_damage(maxi(1, ceili(_perk_blow(instance, second, damage) * SECOND_SHARE)), damage_type)
			Foley.hit(second, weapon_type, -10.0)
			_weapon_mods_on_hit(instance, second)

	# Mended: a killing blow doesn't wear the weapon.
	var free_blow: bool = target != null and target.is_dead and not WeaponUpgrades.procs(instance, "kill_mend").is_empty()
	if hit_something and free_blow:
		HUD.refresh_inventory()
	elif hit_something:
		instance.use()
		if instance.is_depleted:
			# Broken weapons now STAY in inventory as a repairable item (item
			# 12) — deselect so we don't keep swinging a broken tool.
			var weapon_name = item_data.get("name", "Weapon")
			if HUD.selected_slot == slot_index:
				HUD.selected_slot = -1
			HUD.refresh_inventory()
			Foley.at(get_parent(), "break", global_position, -7.0)
			HUD.show_feedback(weapon_name + " broke — mend it at a workbench, with a toolbox.")
		else:
			HUD.refresh_inventory()


# SPECIAL MODS (docs/SCRAP_UPGRADES.md "Special mods") — what a LANDED hit does beyond its damage,
# rolled per mod at its chance (which grows with the weapon's heirloom tier): set it alight, open a
# wound, knock it flat (ordinary enemies only — not a big/boss), shove it; a KILL can refund stamina
# (Mended — a killing blow costs no durability — is applied where the swing wears the weapon.)
# `roll` is injectable so tests can force the dice.
func _weapon_mods_on_hit(instance: ItemInstance, target: Node, roll: Callable = Callable()) -> void:
	if instance == null or target == null or not is_instance_valid(target):
		return
	var dice: Callable = roll
	if not dice.is_valid():
		dice = func() -> float: return randf()
	var killed: bool = ("is_dead" in target) and target.is_dead
	if not killed:
		for m in WeaponUpgrades.procs(instance, "ignite"):
			if dice.call() < m[1] and WeaponAffliction.ignite(target):
				HUD.show_feedback("It catches fire.")
				break
		for m in WeaponUpgrades.procs(instance, "bleed"):
			if dice.call() < m[1]:
				WeaponAffliction.bleed(target)
				break
		for m in WeaponUpgrades.procs(instance, "knockdown"):
			if dice.call() < m[1] and target.has_method("_knockdown") and not target.is_in_group("big_zombie") \
					and ("state" in target) and target.state != "knockdown":
				target._knockdown()
				break
		if not WeaponUpgrades.procs(instance, "shove").is_empty() and target.has_method("receive_push"):
			target.receive_push(signf(target.global_position.x - global_position.x) * PUSH_FORCE * WorldState.get_push_mult())
	else:
		# SECOND WIND (the workbench proc): a kill has its chance to give back what the swing cost - a swing's worth, never more (a shot costs nothing, so a gun's kill gives back a knife's swing).
		for m in WeaponUpgrades.procs(instance, "kill_stamina"):
			if dice.call() < m[1]:
				restore_stamina(_swing_cost(instance, StaminaRules.wind_weapon(_get_weapon_type(instance.get_data()))))
				HUD.show_feedback("Second wind.")
			break


# A melee blow's damage after the weapon's perks: Skull Splitter can drop an ORDINARY enemy
# outright (never a big/boss).
func _perk_blow(instance: ItemInstance, target: Node, damage: int) -> int:
	var execute: float = instance.perk_add("execute")
	if execute > 0.0 and not target.is_in_group("big_zombie") and randf() < execute:
		HUD.show_feedback("Skull split.")
		return 999
	return damage


# How far a shot from this gun is heard. A Silencer drops it to footstep level.
func gunshot_noise_radius(instance: ItemInstance) -> float:
	if instance != null and instance.has_perk_flag("silenced"):
		return WorldState.NOISE_RADIUS["walk"]
	return WorldState.NOISE_RADIUS["gunshot"]


func _do_gun_attack(instance: ItemInstance, _slot_index: int) -> void:
	if is_rolling:
		return
	# Guns fire from their MAGAZINE (18, or 10 damaged). Loose bullets stay
	# in inventory until loaded — press the use key on the equipped gun.
	if instance.is_depleted:
		HUD.show_feedback("The gun's worn out — mend it at a workbench, with a toolbox.", true)
		return
	if instance.mag_count <= 0:
		if WorldState.get_ammo_total() > 0:
			HUD.show_feedback("Magazine empty — use the gun to reload.")
		else:
			HUD.show_feedback("No ammo.")
		Foley.at(get_parent(), "dry", global_position, -8.0)
		return
	if is_attacking:
		return
	var zombies = _combat_targets()
	var nearest: Node = null
	var nearest_dist: float = 9999.0
	var nearest_key: float = 9999.0
	for zombie in zombies:
		if zombie.is_dead or not _same_plane(zombie):
			continue
		var dist = global_position.distance_to(zombie.global_position)
		var diff = zombie.global_position.x - global_position.x
		var facing_right = not animated_sprite.flip_h
		if (facing_right and diff > -16.0) or (not facing_right and diff < 16.0):
			# Unhurt first (a small lean — never past a much nearer target), then nearest.
			var key: float = dist + (HURT_PRIORITY_PENALTY if _is_hurt(zombie) else 0.0) + _lying_penalty(zombie)
			if key < nearest_key:
				nearest_key = key
				nearest_dist = dist
				nearest = zombie
	if nearest == null:
		HUD.show_feedback("Nothing in sight.")
		return
	# Only now commit the shot — no target means no ammo spent.
	is_attacking = true
	attack_cooldown_timer = 0.65 * instance.perk_mult("gun_cooldown")     # special mod: Quick Hands
	# Lucky Bullet: sometimes the round isn't spent.
	# Every round actually expended wears the gun (a mark per 6 shots — docs/SCRAP_UPGRADES.md).
	var worn_out := false
	var refund: float = instance.perk_add("free_shot") + WorldState.get_gun_refund()      # Lucky Bullet + a quest's "Waste Not"
	if not (refund > 0.0 and randf() < refund):
		instance.mag_count -= 1
		worn_out = instance.register_shot() and instance.is_depleted
	HUD.refresh_inventory()
	PlayerRig.play_as(animated_sprite, "gun_shoot", "gun_shoot", minf(attack_cooldown_timer, GUN_KICK_TIME))
	gunshot_player.pitch_scale = randf_range(0.95, 1.05)
	gunshot_player.volume_db = -20.0 if instance.has_perk_flag("silenced") else -4.0
	gunshot_player.play()
	var drawn = PlayerRig.overlay_of(animated_sprite)
	if drawn != null:
		MuzzleFlash.fire(drawn.held, instance.has_perk_flag("silenced"))
	Foley.later(get_parent(), 0.35, "casing", feet_position(), -4.0)
	var outcome = _calculate_gun_outcome(nearest_dist, instance.is_damaged, instance)
	if outcome != "miss" and _hurt_miss(nearest):
		outcome = "miss"
	match outcome:
		"headshot": HUD.show_feedback("Headshot!")
		"body": HUD.show_feedback("Body shot.")
		"miss": HUD.show_feedback("Missed.")
	if worn_out:
		HUD.show_feedback("The gun's worn out — mend it at a workbench, with a toolbox.", true)
	if nearest.has_method("receive_hit_from_gun"):
		nearest.receive_hit_from_gun(outcome)
	if outcome != "miss":
		Foley.hit(nearest, "bullet")
		_gun_perk_followthrough(instance, nearest)
		_weapon_mods_on_hit(instance, nearest)
	# Gunfire is LOUD (GDD: noise draws enemies) — whole-floor noise event. (A Silencer isn't.)
	var silenced: bool = instance.has_perk_flag("silenced")
	WorldState.emit_noise(global_position, gunshot_noise_radius(instance), 1.0 if silenced else 6.0)


const BLAST_RADIUS := 70.0


# What a LANDED shot does beyond its target, from the gun's perks: Through-and-Through also
# hits the next enemy behind it; Bigger Bang blasts everything close to it.
func _gun_perk_followthrough(instance: ItemInstance, target: Node) -> void:
	if instance.has_perk_flag("pierce"):
		var dir: float = signf(target.global_position.x - global_position.x)
		var behind: Node = null
		var best := 99999.0
		for z in get_tree().get_nodes_in_group("zombie"):
			if z == target or z.is_dead:
				continue
			var past: float = (z.global_position.x - target.global_position.x) * dir
			if past > 0.0 and past < best and absf(z.global_position.y - target.global_position.y) <= MELEE_PLANE_TOLERANCE \
					and _same_plane(z):
				best = past
				behind = z
		if behind != null and behind.has_method("receive_hit_from_gun"):
			behind.receive_hit_from_gun("body")
	if instance.has_perk_flag("blast"):
		for z in get_tree().get_nodes_in_group("zombie"):
			if z == target or z.is_dead or not z.has_method("receive_damage"):
				continue
			if z.global_position.distance_to(target.global_position) <= BLAST_RADIUS:
				z.receive_damage(1, "blast")


func _calculate_gun_outcome(distance: float, damaged: bool = false, instance: ItemInstance = null) -> String:
	# Rebalanced after playtest: headshots (instant kill) are RARE now.
	# Upgrades and rare/legendary guns will buff these odds later; a damaged
	# gun (used to force a door) shoots markedly worse until repaired.
	var head: float
	var body: float
	if distance <= GUN_RANGE_CLOSE:
		head = 0.25; body = 0.60
	elif distance <= GUN_RANGE_MID:
		head = 0.08; body = 0.52
	else:
		head = 0.02; body = 0.23
	if damaged:
		head *= 0.5
		body *= 0.65
	# Upgrades (Steady Aim, Marksman, Trigger Discipline) and — later — rare
	# guns sharpen the odds.
	# The gun's own workbench perks (Aim Assist) stack in the same fold.
	var perk_head: float = instance.perk_add("headshot") if instance != null else 0.0
	var perk_body: float = instance.perk_add("body") if instance != null else 0.0
	head = clamp(head + WorldState.get_headshot_bonus() + perk_head, 0.0, 0.95)
	body = clamp(body + WorldState.get_body_bonus() + perk_body, 0.0, 1.0 - head)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + str(Time.get_ticks_msec()))
	var roll = rng.randf()
	if roll < head: return "headshot"
	elif roll < head + body: return "body"
	return "miss"


func _do_push() -> void:
	if is_rolling or is_exhausted:
		return
	# THE SHOVE IS A POINT PRICE, ON EVERY FLOOR (round 54c; owner rounds 49q / 49r made it the same rule on floor 30 and the tutorial as on floor 5): `WorldState.push_cost()` (16; the
	# Tenant 12, the Super 18) and the cost + a sliver in the bar - so a shove is five from a full bar and ONE more out of the reserve, and never the thing that empties it.
	if not WorldState.can_pay_stamina(WorldState.push_cost()):
		HUD.show_feedback("I need my wind back to shove.", true)
		return
	if not WorldState.god_mode:
		WorldState.stamina = StaminaRules.pay(WorldState.stamina, WorldState.push_cost())
		HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	is_pushing = true
	is_crouching = false           # it is done standing, whatever they were doing (a shove from a crouch showed nothing at all: owner round 77, "all felt a bit non responsive")
	_crouch_down_t = 0.0
	_set_pose("")
	var target = push_target()
	is_kick = target != null and lies_low(target)
	push_timer = KICK_DURATION if is_kick else PUSH_DURATION
	PlayerRig.play_as(animated_sprite, "kick" if is_kick else "shove", "punch_jab", push_timer)
	Foley.say(self, "heave")
	Foley.at(get_parent(), "claw", global_position, -16.0, 0.8)
	if target == null:
		return
	# ONE body per push (owner round 9: "push should never mass stun, only ever one by one" — a
	# shove into a packed crowd used to stagger every enemy in range at once). A crowd has to be
	# worked through, and it gets its hits in while you do.
	var push_dir = signf(target.global_position.x - global_position.x)
	if push_dir == 0.0:
		push_dir = -1.0 if animated_sprite.flip_h else 1.0
	animated_sprite.flip_h = push_dir < 0.0
	if target.has_method("receive_push"):
		var took: bool = not _push_spent(target)
		target.receive_push(push_dir * PUSH_FORCE * WorldState.get_push_mult())
		if is_kick and took:
			_kick_lands(target, push_dir)
		else:
			Foley.at(get_parent(), "boot", target.global_position, -13.0, 0.9)      # two hands in the chest
	_make_way_through(target, push_dir)


## Is this something down on the floor - the Bloated, its halves, anything lying there - so that a shove would go over it? Read off what is DRAWN, against the height of a standing person: no list of kinds.
func lies_low(target: Node) -> bool:
	var spr = target.get("animated_sprite")
	if not (spr is AnimatedSprite2D) or not (target is Node2D) or not target.is_in_group("zombie") or target.get("_h") != null:
		return false                                # (a person is never kicked, nor what flies)
	return EnemyFeet.collision_bottom(target) - EnemyFeet.drawn_top(spr) < KICK_UNDER


## The boot lands: the thing hops back off the floor, with a thump, so it plainly went somewhere.
func _kick_lands(target: Node2D, dir: float) -> void:
	target.velocity.x = dir * KICK_SPEED * WorldState.get_push_mult()
	Foley.at(get_parent(), "boot", target.global_position, -5.0)
	var spr: AnimatedSprite2D = target.animated_sprite
	var rest: Vector2 = spr.offset
	var tw := spr.create_tween()
	tw.tween_property(spr, "offset", rest + Vector2(0.0, -KICK_HOP / absf(spr.scale.y)), 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(spr, "offset", rest, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func push_target():
	# The single enemy a push would land on: the nearest body (by HORIZONTAL edge distance — height-
	# independent, so the ~18px origin gap between rigs and the wide low Crawler never dodge it) on my
	# plane within PUSH_RANGE, preferring the side I'm facing. null when nothing is in reach.
	var best = null
	var best_score := INF
	var facing := -1.0 if animated_sprite.flip_h else 1.0
	for zombie in _combat_targets():
		if not is_instance_valid(zombie) or (("is_dead" in zombie) and zombie.is_dead):
			continue
		var dx = zombie.global_position.x - global_position.x
		var dy = absf(zombie.global_position.y - global_position.y)
		if dy > MELEE_PLANE_TOLERANCE or not _same_plane(zombie):
			continue
		var edge_dist = absf(dx) - _zombie_body_radius(zombie)
		if edge_dist > PUSH_RANGE and not _can_strike_me(zombie, dx):
			continue
		var score: float = edge_dist + (0.0 if signf(dx) == facing or dx == 0.0 else PUSH_BEHIND_PENALTY) + _lying_penalty(zombie) \
			+ (PUSH_SPENT_PENALTY if _push_spent(zombie) else 0.0) - (PUSH_STRIKER_FIRST if signf(dx) == facing and _mid_swing(zombie) else 0.0)
		if score < best_score:
			best_score = score
			best = zombie
	return best


func _can_strike_me(zombie: Node, dx: float) -> bool:
	# It can hurt me from where it stands (a body back in a crowd, a long arm) → the shove reaches it too.
	return zombie.has_method("strike_reach") and absf(dx) <= zombie.strike_reach() + PUSH_STRIKE_SLACK


## Its blow is on its way (and shoving it would stop it): a body in the middle of its attack. (The Deep cannot be stopped by a shove: it is only the nearest or it is not.)
func _mid_swing(zombie: Node) -> bool:
	return zombie.has_method("blows_due") and not zombie.is_in_group("big_zombie") and not zombie.blows_due().is_empty()


func _push_spent(zombie: Node) -> bool:
	return zombie.has_method("push_spent") and zombie.push_spent()


## A shove opens the way through the whole line it was aimed into (owner round 36e: a crowd walled a push-only player in —
## the front body staggered, the next ones stayed solid). Only the TARGET is shoved / stunned (one body per push stands);
## the others on that side, within PUSH_MAKE_WAY_RANGE, simply stop blocking until the player is past them.
func _make_way_through(target: Node, side: float) -> void:
	for zombie in _combat_targets():
		if zombie == target or not is_instance_valid(zombie) or (("is_dead" in zombie) and zombie.is_dead):
			continue
		if not zombie.has_method("make_way") or not _same_plane(zombie):
			continue
		var dx: float = zombie.global_position.x - global_position.x
		if signf(dx) != side or absf(dx) > PUSH_MAKE_WAY_RANGE:
			continue
		if absf(zombie.global_position.y - global_position.y) > MELEE_PLANE_TOLERANCE:
			continue
		zombie.make_way()


func request_mode_toggle() -> bool:
	# Public: start the scavenge↔combat switch (same as pressing F). Called by
	# the HUD mode button so mouse players don't need the key.
	if is_switching_mode or is_dead or is_dying or is_listening or is_cutscene or is_exhausted:
		return false
	if WorldState.loot_open:
		return false
	_clear_move_target()
	is_switching_mode = true
	mode_switch_timer = MODE_SWITCH_TIME
	var kind := _get_equipped_weapon_type()
	var has_thing: bool = kind != "" or WorldState.get_item_id_at(HUD.selected_slot) != ""
	if torch_on or (has_thing and _reach(_held_id(kind) if kind != "" else "", not WorldState.is_scavenge_mode, MODE_SWITCH_TIME)):
		animated_sprite.play("idle")                 # the hand goes to the back, the hip or a pocket (a lit torch just stays where it is)
	else:
		animated_sprite.play("air_spin")             # nothing to take out: the old turn on the spot
	return true


# --- TAKING IT OUT AND PUTTING IT AWAY (round 71; the owner: "if long melee can be holstered on the back, guns and knives on the hip, then switch to combat pulls the weapon from the stored
# position"; anything else comes out of a pocket). The drawn reaches (over the shoulder, the gun with the near hand, a blade across the body, a pocket) are scrubbed, forwards to take it out and backwards to put it away. What is worn where: `_carry_tick`.
var _reach_clip := ""
var _reach_item := ""
var _reach_away := false
var _reach_t := 0.0
var _reach_secs := 0.0


## Start a reach for `what` (an item id of held.png, "torch", or "" for a thing nobody has drawn: an empty hand in a pocket). False when this character has no such drawing.
func _reach(what: String, away: bool, secs: float) -> bool:
	var held: Dictionary = NeighbourRig.meta()["held"]
	var clip := "draw_back" if held["back"].has(what) else ("draw_gun" if what == "004" else ("draw_blade" if held["hip"].has(what) else "draw_hip"))
	if _overlay_seconds(clip) <= 0.0:
		return false
	_reach_clip = clip
	_reach_item = what
	_reach_away = away
	_reach_t = 0.0
	_reach_secs = secs
	Foley.at(get_parent(), "cloth", global_position, -15.0)
	return true


## One frame of it; false when there is none (or it has just ended).
func _reach_tick(delta: float) -> bool:
	if _reach_clip == "":
		return false
	_reach_t += delta
	var u: float = clampf(_reach_t / _reach_secs, 0.0, 1.0)
	if u >= 1.0 and not is_switching_mode:
		_reach_clip = ""
		return false
	_set_pose(_reach_clip, 0.2, 1.0 - u if _reach_away else u)
	return true


## What is worn while it is not in the hand (`HandDrawnOverlay.worn_of`: a body on the floor goes by the same rule).
func _wear_tick(selected: String) -> void:
	var on := HandDrawnOverlay.worn_of(WorldState.inventory.map(func(inst): return str(inst.item_id)), selected)
	if on != _overlay.worn:
		_overlay.wear(on["back"], on["hip"])


func approach_door(door_global: Vector2, on_arrive: Callable = Callable()) -> void:
	# Step up toward the door (depth), then run on_arrive (typically the scene
	# transition). Used on apartment entry so the player visibly walks in.
	if is_cutscene:
		return
	is_cutscene = true
	_clear_move_target()
	velocity = Vector2.ZERO
	var target = Vector2(door_global.x, global_position.y - APPROACH_DEPTH)
	animated_sprite.flip_h = target.x < global_position.x
	animated_sprite.play("walk")
	_set_pose(PlayerRig.up_pose(target - global_position), APPROACH_TIME + 0.25)      # up to the door: Joe's back view (or back three-quarter) walk
	var tw = create_tween()
	tw.tween_property(self, "global_position", target, APPROACH_TIME)
	await tw.finished
	_set_pose("")
	animated_sprite.play("idle")
	is_cutscene = false
	if on_arrive.is_valid() and not is_dead:
		on_arrive.call()


## Has something taken the hands or the eyes off a long job (a flat's boards, a forced door, a stairwell's barricade)? One rule for all of them: a blow, death, a swing, a shove, a roll,
## a change of stance, listening, being winded, the pack, a search, a hiding place, a scene that moves the body.
func hands_taken() -> bool:
	return is_dead or escaping or is_cutscene or is_hit or is_attacking or is_pushing or is_rolling or is_switching_mode or is_listening or is_exhausted \
			or pack_phase != "" or WorldState.loot_open or hide_spot != null


## Hold the player still for a scripted scene (the tutorial neighbour getting up): rooted, facing `face_x`, no walk target, idle.
## Always paired with release_hold() — room.gd's scene lets go on every exit path, and a freed player takes it with them.
func hold_for_scene(face_x: float, look_x: float = INF) -> void:
	is_cutscene = true
	_clear_move_target()
	velocity = Vector2.ZERO
	animated_sprite.flip_h = face_x < global_position.x
	animated_sprite.play("idle")
	# `look_x`: ease the camera toward the point halfway between the player and what the scene is about, so both are in frame
	# (the camera is limit-clamped, so it can never show past a wall).
	if look_x != INF:
		_pan_camera_offset((look_x - global_position.x) * 0.5)


func release_hold() -> void:
	is_cutscene = false
	_pan_camera_offset(0.0)


func _pan_camera_offset(to_x: float) -> void:
	var cam = get_node_or_null("Camera2D")
	if cam == null:
		return
	if _hold_cam_tween != null and _hold_cam_tween.is_valid():
		_hold_cam_tween.kill()
	_hold_cam_tween = create_tween()
	_hold_cam_tween.tween_property(cam, "offset:x", to_x, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func can_walk_out() -> bool:
	return not (is_cutscene or is_dead or is_dying or escaping)


func walk_out_through(threshold: Vector2, beyond: Vector2, on_done: Callable = Callable()) -> void:
	# Leave an apartment through its drawn front door: ONE continuous walk from where the player stands, up to the door's depth and on
	# through the opening into the dark beyond, fading as the corridor swallows us - then on_done (the scene change). The step up to the
	# door's depth (a few px: the lane is a little nearer than the door's mid-depth) is spread along the path as a diagonal, never a
	# beat of its own (owner round 45b: "the player reaches the end and then sort of moves up slightly to leave an apartment. This is
	# clunky"). `threshold` only says what depth to be at; the walk never steps back. Untouchable meanwhile, like the lobby escape.
	if not can_walk_out():
		if on_done.is_valid():
			on_done.call()
		return
	is_cutscene = true
	escaping = true
	_clear_move_target()
	velocity = Vector2.ZERO
	animated_sprite.flip_h = beyond.x < global_position.x
	animated_sprite.play("walk")
	var from := global_position
	var to := Vector2(beyond.x, threshold.y)
	var dur := maxf(EXIT_WALK_MIN_TIME, absf(to.x - from.x) / EXIT_WALK_SPEED)
	_set_pose(PlayerRig.up_pose(to - from), dur + 0.2)
	var tw = create_tween()
	tw.tween_method(func(u: float) -> void:
		global_position = Vector2(lerpf(from.x, to.x, u), lerpf(from.y, to.y, smoothstep(0.0, EXIT_STEP_SHARE, u))), 0.0, 1.0, dur)
	tw.parallel().tween_property(self, "modulate", Color(0.05, 0.04, 0.05, 0.0), dur * EXIT_FADE_SHARE).set_delay(dur * (1.0 - EXIT_FADE_SHARE))
	await tw.finished
	if on_done.is_valid():
		on_done.call()


## THE WAY OUT (lobby exit, owner round 29 — "walk up into it, like the balcony"): slide along the lane to the
## doorway's centre, then UP the steps and into the vestibule — the feet climb `rise` px while the body shrinks with
## distance (`depth`, the same about-the-feet scale the balcony uses) and brightens as it walks into the light.
## `on_done` runs when the body is in the doorway (the white card takes over). Untouchable meanwhile.
func walk_up_and_out(doorway_x: float, rise: float, depth: float, on_done: Callable = Callable()) -> void:
	if not can_walk_out():
		if on_done.is_valid():
			on_done.call()
		return
	is_cutscene = true
	escaping = true
	_clear_move_target()
	velocity = Vector2.ZERO
	_remember_plane_sprite()
	animated_sprite.flip_h = doorway_x < global_position.x
	animated_sprite.play("walk")
	var slide: float = absf(doorway_x - global_position.x) / maxf(1.0, SPEED)
	var tw = create_tween()
	if slide > 0.02:
		tw.tween_property(self, "global_position:x", doorway_x, minf(slide, 0.9))
	var up_time := 1.25
	tw.tween_callback(func() -> void:
		animated_sprite.flip_h = false
		_set_pose("walk_up", up_time + 0.3))                  # the climb up the steps: Joe's back view
	tw.tween_property(self, "global_position:y", global_position.y - rise, up_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_method(_set_plane_depth, 1.0, depth, up_time)
	tw.parallel().tween_property(self, "modulate", Color(1.7, 1.7, 1.8, 1.0), up_time).set_delay(up_time * 0.35)
	await tw.finished
	animated_sprite.play("idle")
	if on_done.is_valid():
		on_done.call()


func knock_door(door_global: Vector2, on_done: Callable = Callable()) -> void:
	# Step up to a door, knock (placeholder pause + SFX later), and — when there's
	# no answer — step back down to the main plane. Framework for sealed/locked
	# doors and the opener; not auto-wired yet.
	if is_cutscene:
		return
	is_cutscene = true
	_clear_move_target()
	velocity = Vector2.ZERO
	var start := Vector2(global_position.x, _leave_the_floor())
	var target = Vector2(door_global.x, start.y - APPROACH_DEPTH)
	animated_sprite.flip_h = target.x < global_position.x
	animated_sprite.play("walk")
	var tw = create_tween()
	tw.tween_property(self, "global_position", target, APPROACH_TIME)
	await tw.finished
	animated_sprite.play("idle")
	_set_pose("knock", 0.44 + KNOCK_PAUSE)
	# Knock: a couple of quick raps (placeholder — wood impact).
	for i in range(2):
		if melee_player != null:
			melee_player.stream = MELEE_THUNK.pick_random()
			melee_player.pitch_scale = randf_range(0.9, 1.05)
			melee_player.play()
		await get_tree().create_timer(0.22).timeout
	await get_tree().create_timer(KNOCK_PAUSE).timeout
	animated_sprite.play("walk")
	var tw2 = create_tween()
	tw2.tween_property(self, "global_position", start, APPROACH_TIME)
	await tw2.finished
	animated_sprite.play("idle")
	is_cutscene = false
	if on_done.is_valid():
		on_done.call()


func set_move_target(x: float, anchor: Node = null) -> void:
	move_target_x = x
	has_move_target = true
	run_to = false
	pending_anchor = anchor
	pending_attack = null


func _clear_move_target() -> void:
	has_move_target = false
	pending_anchor = null
	pending_attack = null


const LANE_END_HOLD := 0.22
var _lane_end_t := 0.0


func _arrive_at_move_target() -> void:
	has_move_target = false
	if pending_anchor != null and is_instance_valid(pending_anchor) \
			and pending_anchor.get("back_spot") != null and not pending_anchor.back_spot.same_lane(back_spot):
		# A node set back on the furniture: step up to it first, then search it.
		var node = pending_anchor
		pending_anchor = null
		pending_attack = null
		enter_back_plane(node.back_spot, node)
		return
	if pending_anchor != null and is_instance_valid(pending_anchor):
		WorldState.interaction_handled = false
		pending_anchor.try_interact()
	elif pending_attack != null and is_instance_valid(pending_attack) and not pending_attack.is_dead:
		animated_sprite.flip_h = pending_attack.global_position.x < global_position.x
		var slot = HUD.selected_slot
		if slot >= 0 and slot < WorldState.inventory.size():
			var instance = WorldState.get_instance_at(slot)
			if instance.get_data().get("is_weapon", false):
				_do_melee_attack(instance, slot)
	pending_anchor = null
	pending_attack = null


func auto_stance_for_anchor(anchor_y: float) -> void:
	# Low anchors crouch you automatically; a crouched player stands for high
	# ones. Original stance restores when the loot panel closes.
	auto_stance_changed = false
	auto_stance_was_crouching = is_crouching
	if is_low(anchor_y) and not is_crouching:
		is_crouching = true
		auto_stance_changed = true
	elif anchor_y < global_position.y - 25.0 and is_crouching:
		is_crouching = false
		auto_stance_changed = true


func restore_stance() -> void:
	# After an auto-stance scavenge, always return to STANDING idle (playtest:
	# auto-crouching for a low item used to leave the player stuck crouched,
	# especially across back-to-back low searches).
	if auto_stance_changed:
		is_crouching = false
		auto_stance_changed = false
		if pack_phase != "":
			_pack_was_crouching = false      # (the pack was opened while the panel was up: standing from it must not bring the crouch back)


func _mouse_world_pos() -> Vector2:
	var cam = get_node_or_null("Camera2D")
	if cam == null:
		return global_position
	return cam.get_screen_center_position() + \
		(get_viewport().get_mouse_position() - get_viewport().get_visible_rect().size / 2) / cam.zoom


func _unhandled_input(event: InputEvent) -> void:
	# Items: the mouse wheel / shoulder buttons step through what you carry (room.gd takes the wheel first
	# when several scavenge nodes are in reach — it marks that event handled, so it never reaches here).
	if not (is_dead or is_dying or is_cutscene or is_switching_mode or is_listening or WorldState.loot_open or pack_phase != ""):
		if event.is_action_pressed("item_next") and not event.is_echo():
			HUD.cycle_item(1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("item_prev") and not event.is_echo():
			HUD.cycle_item(-1)
			get_viewport().set_input_as_handled()
			return
	# Ground click-to-move. In scavenge, room.gd consumes anchor clicks first;
	# in combat, a default-LMB attack consumes the click in _input before it
	# reaches here — so LMB only walks you when it ISN'T bound to attack
	# (e.g. attack rebound to a mouse side button). Works in both modes.
	if is_dead or is_dying or is_switching_mode or is_listening or is_cutscene or WorldState.loot_open:
		return
	if event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or (event.button_index == MOUSE_BUTTON_RIGHT and WorldState.is_scavenge_mode)):
		if _is_mouse_over_hud():
			return
		set_move_target(_mouse_world_pos().x)
		run_to = event.double_click or event.button_index == MOUSE_BUTTON_RIGHT


# --- Backpack (kneel → open → stand) ------------------------------------------------------------
## Why the player can't get down to the pack right now, or "" when they can.
func pack_blocked_reason() -> String:
	if not WorldState.has_backpack:
		return "no backpack"
	if pack_phase != "":
		return "already at the pack"
	if is_dead or is_dying or is_cutscene or escaping or is_lashing or is_listening:
		return "not in play"
	if is_switching_mode or is_attacking or is_pushing:
		return "busy"
	if WorldState.loot_open and not _loot_shares_screen():
		return "loot is open"
	return ""


## A found item waiting in the loot panel (nothing mid-search) — the pack may open beside it to make room (owner round 36f).
func _loot_shares_screen() -> bool:
	for m in get_tree().get_nodes_in_group("loot_ui"):
		if is_instance_valid(m) and m.visible and m.has_method("can_share_screen") and m.can_share_screen():
			return true
	return false


# --- The pack's frame: the camera steps aside while the pack is open (owner 2026-12-09; pack_frame.gd is the arithmetic, docs/BACKPACK.md "The frame") ----------------------------

const PACK_WHEEL := preload("res://scripts/pack_wheel.gd")       # the ring's own size (RING_HALF, BACKDROP_R, SCREEN_LIMIT): one source, read here as constants


## Driven every RENDERED frame (not the physics tick) so the pan is as smooth as the display is.
func _process(delta: float) -> void:
	_pack_cam_tick(delta)


## The player's own camera, or null (a bare test rig, a scene that gave them none).
func _pack_cam() -> Camera2D:
	return get_node_or_null("Camera2D") as Camera2D


## Does this pack get a frame? Not with no wheel to draw, not for a body search (a PAIR of rings cannot sit beside the player on this screen: body_ring.gd keeps its pair above them) and not with
## a found item sharing the screen (its tag stands in the world, and a pan would slide the world from under it).
func _pack_frame_wanted() -> bool:
	if pack_phase == "" or _pack_cam() == null or HUD.pack_wheel == null:
		return false
	if HUD.body_ring != null and HUD.body_ring.wants_pair():
		return false
	return not _loot_shares_screen()


## PackFrame's inputs, read live off the camera (nothing cached, so a zoom or limit change — the hide screen's push-in, a re-fit — changes the answer next frame).
func _pack_frame_inputs(cam: Camera2D) -> Dictionary:
	var vp: Viewport = cam.get_viewport()
	var w: float = vp.get_visible_rect().size.x if vp != null else HUD.SCREEN_W
	var half_view: float = w / cam.zoom.x * 0.5
	var applied: float = (cam.position.x - _pack_cam_base) if _pack_cam_live else 0.0      # what the pan has added to the camera's own place
	var dir: float = -1.0 if animated_sprite.flip_h else 1.0
	var depth: float = 1.0
	if is_instance_valid(_pack_prop):
		dir = float(_pack_prop.direction)
		depth = float(_pack_prop.depth)
	return {
		"px": global_position.x, "target_x": cam.global_position.x - applied,
		"lo": float(cam.limit_left) + half_view, "hi": float(cam.limit_right) - half_view,
		"zoom": cam.zoom.x, "offset_x": cam.offset.x, "screen_w": w,
		"facing": dir, "depth": depth,
		"ring_r": PACK_WHEEL.BACKDROP_R, "ring_half": PACK_WHEEL.RING_HALF,
	}


## The frame for the pack as it stands (PackFrame.plan's answer), or {ok: false}.
func pack_frame_plan() -> Dictionary:
	var cam: Camera2D = _pack_cam()
	if cam == null or not _pack_frame_wanted():
		return {"ok": false, "shift": 0.0}
	return PackFrame.plan(_pack_frame_inputs(cam))


## Where the pack ring goes (screen px), or Vector2.INF for "no frame — put it where it always went". The wheel asks the moment the pack has opened (pack_wheel.gd `_show`). The answer is the
## pan's END state, not wherever the spring has got to, so the ring stands exactly where it will be level with the player whether or not the camera has quite landed.
func pack_frame_ring_centre() -> Vector2:
	var plan: Dictionary = pack_frame_plan()
	if not bool(plan.get("ok", false)):
		return Vector2.INF
	return Vector2(float(plan["ring_x"]), PackFrame.frame_y(PACK_WHEEL.BACKDROP_R, HUD.SCREEN_H))      # the middle of the screen, left of the player


## One frame of the pan: a spring toward the frame while the pack is open, back to rest when it is not (any way out — a stand, a slam, a death — lands in the same place).
## The camera is moved through its own `position.x`, which the engine clamps to the limits, so a pan can never show past the end of a room (and so it adds to, instead of fighting, the
## camera's `offset` the tutorial's look-at and the hide screen's push-in use). At rest it writes NOTHING, and when the pan is over it hands back the exact x it took.
func _pack_cam_tick(delta: float) -> void:
	var cam: Camera2D = _pack_cam()
	if cam == null:
		_pack_cam_s = 0.0
		_pack_cam_v = 0.0
		_pack_cam_live = false
		return
	var want: float = 0.0
	if _pack_frame_wanted():
		var plan: Dictionary = PackFrame.plan(_pack_frame_inputs(cam))
		if bool(plan.get("ok", false)):
			want = float(plan["shift"])
	if not _pack_cam_live:
		if want == 0.0:
			return                                                  # at rest, nothing to frame: the camera is not touched
		_pack_cam_live = true
		_pack_cam_base = cam.position.x
		_pack_cam_s = 0.0
		_pack_cam_v = 0.0
	var st: Vector2 = PackFrame.damp(_pack_cam_s, _pack_cam_v, want, PackFrame.OMEGA, delta)
	_pack_cam_s = st.x
	_pack_cam_v = st.y
	if PackFrame.at_rest(_pack_cam_s, _pack_cam_v, want):
		_pack_cam_s = want
		_pack_cam_v = 0.0
		if want == 0.0:
			cam.position.x = _pack_cam_base                         # over: exactly the camera it was
			_pack_cam_live = false
			return
	var a: Dictionary = _pack_frame_inputs(cam)
	var span: Vector2 = PackFrame.centre_range(float(a["lo"]), float(a["hi"]))
	var cx0: float = PackFrame.centre_for(float(a["target_x"]), float(a["lo"]), float(a["hi"]))
	var clamped: float = clampf(_pack_cam_s, span.x - cx0, span.y - cx0)        # inside the slack the room has (a re-fit or a zoom may have moved it since the plan)
	if not is_equal_approx(clamped, _pack_cam_s):
		_pack_cam_s = clamped
		_pack_cam_v = 0.0
	cam.position.x = _pack_cam_base + (cx0 + _pack_cam_s - float(a["target_x"]))


func begin_pack() -> bool:
	if pack_blocked_reason() != "":
		return false
	_clear_move_target()
	velocity.x = 0.0
	_pack_was_crouching = is_crouching
	_pack_begun_msec = Time.get_ticks_msec()
	_pack_base_x = animated_sprite.position.x
	_pack_feet_dy = maxf(feet_position().y - animated_sprite.global_position.y, 0.0)
	pack_phase = "kneel"
	pack_timer = PACK_KNEEL_TIME
	_pack_pose()
	_pack_prop = HELD_PACK.new()
	_pack_prop.direction = -1.0 if animated_sprite.flip_h else 1.0
	# The bag opens from ANYWHERE the player can stand — up at set-back furniture or out on the balcony too (owner round 36d:
	# "players might try to access their inventory from anywhere"). Those planes draw the player a touch smaller; the bag follows.
	var depth: float = 1.0
	if back_spot != null and _back_base_scale.y > 0.0:
		depth = animated_sprite.scale.y / _back_base_scale.y
	elif on_balcony_plane and _plane_base_scale.y > 0.0:
		depth = animated_sprite.scale.y / _plane_base_scale.y
	depth = clampf(depth, 0.5, 1.0)
	_pack_prop.depth = depth
	_pack_prop.position = Vector2(_pack_prop.direction * 24.0 * depth, WorldState.PLAYER_FEET_OFFSET)
	add_child(_pack_prop)
	Foley.at(get_parent(), "zip", global_position, -9.0)
	return true


## Leave the pack. A slam (a hit) drops the stand-up entirely — you are upright and hurt at once;
## otherwise it is a short, still-vulnerable stand.
func end_pack(slam: bool = false) -> void:
	if pack_phase == "":
		return
	if slam:
		_pack_finish()
		HUD.show_feedback("The pack slams shut.")
	elif pack_phase != "stand":
		Foley.at(get_parent(), "cloth", global_position, -11.0)
		pack_phase = "stand"
		_pack_k_at_stand = _pack_k
		_pack_stand_total = PACK_STAND_TIME * maxf(_pack_k, 0.05)      # stand up from wherever the lean had got to
		pack_timer = _pack_stand_total
		if is_instance_valid(_pack_prop):
			_pack_prop.close()


func _pack_finish() -> void:
	pack_phase = ""
	pack_timer = 0.0
	is_crouching = _pack_was_crouching
	_pack_lean(0.0)
	if is_instance_valid(_pack_prop):
		_pack_prop.queue_free()
	_pack_prop = null


## How far into the kneel (0..1) — it times the bag opening and the stand-up. No lean: owner round 33 ("just have
## the player crouch and the bag open and close beside them on the floor"). The sprite stays as it was.
func _pack_lean(k: float) -> void:
	_pack_k = clampf(k, 0.0, 1.0)
	animated_sprite.skew = 0.0
	animated_sprite.position.x = _pack_base_x


## On a gamepad, A picks the wedge the right stick is on — it must not also stand the player up.
func _pad_is_choosing_in_pack() -> bool:
	return HUD.pack_wheel != null and HUD.pack_wheel.has_method("pad_selecting") and HUD.pack_wheel.pad_selecting()


## [interact] is also what kneels the player over a fallen character's body (player_corpse.gd), and one press is "just pressed" in the idle frame that opened the pack AND
## in the next physics step when that frame had none (a render rate above the physics rate; the headless loop): the same press then stood them straight up again.
## Round 49n: a press within PACK_OPEN_GRACE_MSEC of the pack opening is the press that opened it (no hand closes a pack that fast on purpose).
const PACK_OPEN_GRACE_MSEC := 150
var _pack_begun_msec: int = -100000


func _press_opened_the_pack() -> bool:
	return Time.get_ticks_msec() - _pack_begun_msec < PACK_OPEN_GRACE_MSEC


func _pack_tick(delta: float) -> void:
	_clear_move_target()
	velocity.x = 0.0
	_move_locked()
	if pack_phase != "stand" and (Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right") \
			or (Input.is_action_just_pressed("interact") and not _pad_is_choosing_in_pack() and not _press_opened_the_pack()) \
			or Input.is_action_just_pressed("mode_toggle") or Input.is_action_just_pressed("crouch_toggle") \
			or Input.is_action_just_pressed("listen") or Input.is_action_just_pressed("rest") \
			or ((back_spot != null or on_balcony_plane) and Input.is_action_just_pressed("move_down"))):
		end_pack(false)              # any other intent = get up (a key that moves you also walks on next frame)
	match pack_phase:
		"kneel":
			pack_timer -= delta
			var k: float = 1.0 - clampf(pack_timer / PACK_KNEEL_TIME, 0.0, 1.0)
			_pack_lean(k)
			if is_instance_valid(_pack_prop):
				_pack_prop.set_open(clampf((k - 0.35) / 0.65, 0.0, 1.0))
			if pack_timer <= 0.0:
				pack_phase = "open"
		"open":
			_pack_lean(1.0)
			if is_instance_valid(_pack_prop):
				_pack_prop.set_open(1.0)
		"stand":
			pack_timer -= delta
			_pack_lean(clampf(pack_timer / _pack_stand_total, 0.0, 1.0) * _pack_k_at_stand)
			if pack_timer <= 0.0:
				_pack_finish()
	if pack_phase != "":
		_pack_pose()


## At the pack the player is drawn by their own strips when the sprite has them: the kneel is SCRUBBED by how far into the kneel they are (so it runs forward as the bag opens and backward as they
## stand, whatever interrupts it), the open pack is a looping rummage; a sprite without them keeps the crouch.
func _pack_pose() -> void:
	if not (PlayerRig.has(animated_sprite, "pack_kneel") and PlayerRig.has(animated_sprite, "pack_open")):
		animated_sprite.play("crouch_idle")
		# Joe's own kneel (scrubbed by how far into it they are, as below) and open pack (hand_drawn_overlay.gd); the template sprite keeps the crouch
		_set_pose("pack_open" if pack_phase == "open" else "pack_kneel", 0.2, -1.0 if pack_phase == "open" else _pack_k)
		return
	if pack_phase == "open":
		if animated_sprite.animation != "pack_open" or not animated_sprite.is_playing():
			animated_sprite.play("pack_open")
		return
	if animated_sprite.animation != "pack_kneel":
		animated_sprite.animation = "pack_kneel"
	animated_sprite.pause()
	animated_sprite.frame = int(round(_pack_k * float(animated_sprite.sprite_frames.get_frame_count("pack_kneel") - 1)))


func start_listen(source_pos: Vector2, report: Dictionary) -> void:
	# Anchored listen at a door or down-stairwell. Rooted for the duration,
	# real time — listening while something shuffles toward you is on you.
	if is_listening or is_dead or is_dying or is_switching_mode:
		return
	_clear_move_target()
	is_listening = true
	listen_timer = LISTEN_DURATION * WorldState.get_listen_speed_mult()
	listen_report_line = report.get("line", "")
	_listen_report = report
	if str(report.get("near_line", "")) != "":
		listen_report_line += "\n" + str(report["near_line"])   # how close to the door the nearest one really is
	if str(report.get("fire_line", "")) != "":
		listen_report_line += "\n" + str(report["fire_line"])   # a fire below is heard through the floor too
	velocity.x = 0
	# The ear-cupping lean (its own strip); a sprite without one keeps the crouch.
	animated_sprite.play("listen" if PlayerRig.has(animated_sprite, "listen") else "crouch_idle")
	HUD.listen_overlay.begin(source_pos, report)
	_roll_listen_ambush()


func _finish_listen() -> void:
	is_listening = false
	HUD.listen_overlay.finish(listen_report_line)
	if _listen_report.has("at"):
		WorldState.note_heard(str(_listen_report["at"]), _listen_report)          # the map keeps what was heard
	animated_sprite.play("idle")


func _cancel_listen() -> void:
	# Took a hit mid-listen: colour snaps back, no report — you lost focus.
	is_listening = false
	HUD.listen_overlay.abort()


func _roll_listen_ambush() -> void:
	# Sometimes — not always — focusing invites trouble (docs/SOUND_STEALTH.md).
	# Prefer waking a distant leftover; only very rarely conjure one at the
	# dark screen edge, and only in hallway scenes where that reads fairly.
	var roll = randf()
	var any_living = false
	var far_zombies: Array = []
	for zombie in get_tree().get_nodes_in_group("zombie"):
		if not zombie.is_dead:
			any_living = true
			if global_position.distance_to(zombie.global_position) > 240.0:
				far_zombies.append(zombie)
	if not far_zombies.is_empty() and roll < LISTEN_AMBUSH_ALERT_CHANCE:
		far_zombies.pick_random().alert_to_noise(10.0)
	elif not any_living and roll < LISTEN_AMBUSH_SPAWN_CHANCE and WorldState.current_floor < 30:       # (never on the warm-up floor: its corridor is empty, and this filled it)
		var scene_path: String = WorldState.world_scene_of(self)       # the floor I'm ON (rule 3)
		if scene_path.contains("building_floors") or scene_path.contains("hallway"):
			var zombie = preload("res://scenes/enemy_zombie_standard.tscn").instantiate()
			var side = 1.0 if randf() < 0.5 else -1.0
			# Inside the corridor's walls (the old 50..1300 clamp could drop it past an end wall) and
			# standing on the floor line from frame 0 (standard origin 370 = feet 419).
			zombie.global_position = Vector2(clamp(global_position.x + side * 500.0, 265.0, 1105.0), 370.0)
			get_parent().add_child(zombie)
			zombie.alert_to_noise(10.0)


func restore_stamina(amount: float) -> void:
	WorldState.stamina = min(WorldState.stamina + amount, WorldState.get_max_stamina())
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())


func do_rest() -> void:
	if not WorldState.rest_available:
		HUD.show_feedback("Need to descend further to rest.")
		return
	WorldState.rest_available = false
	WorldState.rest_count += 1
	WorldState.last_rest_floor = WorldState.current_floor
	WorldState.stamina = WorldState.get_max_stamina()
	WorldState.last_gasp_armed = true       # a rest arms the Last Gasp boon again...
	WorldState.reset_surge()                # ...and settles the adrenaline clock (no surge running, none cooling down)
	HUD.update_stamina(WorldState.stamina, WorldState.get_max_stamina())
	_reseed_zombies()
	HUD.show_feedback("You rest. The building shifts.")


func _reseed_zombies() -> void:
	# The rest-time building shift. Same reseed the crowbar crossing uses, factored
	# into WorldState.shift_building; do_rest() adds the stamina heal on top.
	WorldState.shift_building()


func _input(event: InputEvent) -> void:
	if is_dead or is_dying or is_cutscene:
		return
	if is_switching_mode:
		# Nothing else is processed mid-switch — but an attack press is BUFFERED (not dropped)
		# so it swings the instant the weapon is out.
		if event.is_action_pressed("attack") and not _is_pointer_click(event) \
				and _selected_weapon_instance() != null:
			_buffer_attack(MODE_SWITCH_TIME)
			get_viewport().set_input_as_handled()
		return
	if is_listening:
		# A click (like keyboard movement/actions in _physics_process) breaks
		# the listen with no report; nothing else is processed while focused.
		if event is InputEventMouseButton and event.pressed:
			_cancel_listen()
		return
	if pack_phase != "":
		# Kneeling at the pack: no swings or shoves (the clicks are the ring's), but the number keys
		# and Q still work — you can equip / use straight from the bag.
		if event.is_action_pressed("attack") or event.is_action_pressed("push"):
			return

	# SEARCHING, Space is the search (round 84): what it would search or take has it, and a press straight after one (somebody tapping their way through a cupboard) does nothing else.
	if WorldState.is_scavenge_mode and event.is_action("search") and event.is_action_pressed("attack") and hide_spot == null:
		if WorldState.loot_open or InteractArbiter.search_target(self) != null:
			_searched_msec = Time.get_ticks_msec()
			return
		if Time.get_ticks_msec() - _searched_msec < SEARCH_SPENT_MSEC:
			return

	# The fire extinguisher SPRAYS on the attack key (default Space) in EITHER mode —
	# "use what's in your hand". It's not a weapon, so it never swings; handling it here
	# and consuming the event keeps the attack key from also swinging, and works in
	# scavenge mode too (where the combat swing below is disabled). Q (item_use), the
	# double-click and the right-click "use" still work as before.
	# (A POINTER click doesn't: with attack on the left mouse button, a click on the ground has to stay
	# click-to-move — the key / pad button sprays, and so do Q and the right-click menu.)
	if event.is_action_pressed("attack") and not _is_pointer_click(event):
		var sel := HUD.selected_slot
		if sel >= 0 and sel < WorldState.inventory.size():
			var sel_inst = WorldState.get_instance_at(sel)
			if sel_inst != null and (sel_inst.get_data().get("is_extinguisher", false) or (sel_inst.get_data().get("is_molotov", false) and not (WorldState.is_scavenge_mode and event.is_action("search") and not _something_to_hit()))):
				use_item(sel)
				get_viewport().set_input_as_handled()
				return

	# Attack is a rebindable action (default Space, can live on a mouse side button —
	# see SettingsManager). All the rules live in _handle_attack_press.
	if event.is_action_pressed("attack"):
		if _handle_attack_press(event):
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("item_slot_1"): HUD.select_slot(0)
	elif event.is_action_pressed("item_slot_2"): HUD.select_slot(1)
	elif event.is_action_pressed("item_slot_3"): HUD.select_slot(2)
	elif event.is_action_pressed("item_slot_4"): HUD.select_slot(3)
	elif event.is_action_pressed("item_slot_5"): HUD.select_slot(4)
	elif event.is_action_pressed("item_use"):
		var slot = HUD.selected_slot
		if slot >= 0 and slot < WorldState.inventory.size():
			use_item(slot)
	elif event.is_action_pressed("rest"):
		do_rest()
	elif event.is_action_pressed("whistle"):
		_whistle()


## Is there anything close enough that the search key could mean a blow? One that is up and near, or one asleep within a few steps.
func _something_to_hit() -> bool:
	if Stealth.threat_near(self):
		return true
	for z in get_tree().get_nodes_in_group("zombie"):
		if z is Node2D and z.get("is_dead") != true and absf(z.global_position.x - global_position.x) <= 140.0 and InteractArbiter.world_of(z) == InteractArbiter.world_of(self):
			return true
	return false


const SEARCH_SPENT_MSEC := 700
var _searched_msec: int = -100000

const WHISTLE_RADIUS := 420.0        # a whistle carries as far as door work (WorldState.NOISE_RADIUS), a little under a gunshot's whole floor
const WHISTLE_WINDOW := 10.0         # whistles inside this many seconds are "too much"...
const WHISTLE_SAFE := 2              # ...the third one in the window gives a hider away: the nearest thing in earshot finds them
var _whistles: Array = []


## WHISTLE (owner 2026-12-13): call the things over. In the open it is a noise at the player - everything in earshot goes to WHERE it was (EnemyMind.hear), and the cross-floor
## pull applies. From a HIDING PLACE it is a lure: the ones that hear it walk through the place you hide and on past it (Stealth.pass_by) without finding you - the way to
## clear a path or pull a crowd off a door, so stealth has a use of its own. There is NO cooldown: whistle too often from cover (a third time inside WHISTLE_WINDOW) and the
## nearest thing in earshot works out where it comes from and finds you.
func _whistle() -> void:
	if is_dead or is_dying or is_cutscene or is_exhausted or is_switching_mode or pack_phase != "":
		return
	var now_s: float = Time.get_ticks_msec() / 1000.0
	_whistles = _whistles.filter(func(t): return now_s - float(t) < WHISTLE_WINDOW)
	_whistles.append(now_s)
	if hide_spot != null:
		var near: Node = null
		for z in Stealth.threats(self):
			var d: float = absf(z.global_position.x - global_position.x)
			if d <= WHISTLE_RADIUS:
				if near == null or d < absf(near.global_position.x - global_position.x):
					near = z
				Stealth.pass_by(z, self)
		if _whistles.size() > WHISTLE_SAFE and near != null:
			_whistles.clear()
			found_hiding(near)
			return
		HUD.show_feedback("You whistle, low. Something shuffles past.")
	else:
		WorldState.emit_noise(global_position, WHISTLE_RADIUS, 4.0)
		HUD.show_feedback("You whistle.")


# --- Attack press handling (one place for every rule) ---------------------------------------
# Past hiccups this replaces (owner: "pressing Space does nothing until I re-equip"):
#  • A KEY press was dropped whenever the mouse sat in the bottom HUD band — and right after
#    clicking an inventory slot to equip, it ALWAYS does. Only a POINTER click is HUD-gated now.
#  • In scavenge mode a weapon + Space did nothing at all. Now Space DRAWS the weapon
#    (switches to combat) and swings the moment the stance lands.
#  • Presses during a swing's cooldown or a stance switch were lost. Now they're buffered.
#  • Mouse SIDE buttons (rebindable attack) were treated as pointer clicks; they now act like
#    a key, as the attack binding always intended.

## Where a speech bubble's tail touches: just over the top of the head, measured up from the FEET (an origin differs per rig; the feet line is the one plane every actor shares), so the
## bubble sits on the person and not far above them (owner round 49q: "it's still far too high, I don't like how disconnected it is from everything below"). A crouch, a kneel at the pack
## and a hiding place are lower; the back plane and the balcony draw the player smaller (`_set_plane_depth`) and the head follows.
const HEAD_HEIGHT_STAND := 59.0       # world px from the feet to the top of the head, standing (measured: origin -26, feet +33)
const HEAD_HEIGHT_CROUCH := 43.0      # crouching / kneeling / hidden (origin -10)
func head_top_position() -> Vector2:
	var h: float = HEAD_HEIGHT_CROUCH if (is_crouching or pack_phase != "") else HEAD_HEIGHT_STAND        # (hidden = crouched, except standing flat against a doorway's wall)
	var depth: float = 1.0
	if back_spot != null and _back_base_scale.y > 0.0:
		depth = animated_sprite.scale.y / _back_base_scale.y
	elif on_balcony_plane and _plane_base_scale.y > 0.0:
		depth = animated_sprite.scale.y / _plane_base_scale.y
	var f := feet_position()
	return Vector2(f.x, f.y - h * clampf(depth, 0.5, 1.0))


const ENEMY_FEET := preload("res://scripts/enemy_feet.gd")           # the drawn top of a sprite's art (the measure the tells hang on too)

## Where the top of the DRAWN head is (world px): what a speech bubble, a prompt or a mark over the head stands on (owner round 54b: "text boxes when the player is speaking… usually overlap the head
## of the player"). `head_top_position` above is the BODY's height - the shots' hit-box reads it, and it was measured on the template rig (59 px) - but Joe is DRAWN 80 px tall, and a bubble hung on
## 59 covered his whole face. This reads the highest opaque pixel of the sprite that is on screen (Joe's overlay while it draws, else the template's) through its own scale, so a crouch, a kneel at
## the pack, a vault and the back plane's / the balcony's smaller figure carry it with them. With no art to read it is `head_top_position`.
func drawn_head_top_position() -> Vector2:
	var spr: AnimatedSprite2D = animated_sprite
	var ov = get_node_or_null("HandDrawnOverlay")
	if ov is AnimatedSprite2D and is_instance_valid(ov) and (ov as AnimatedSprite2D).visible:
		spr = ov
	var y: float = ENEMY_FEET.drawn_top_world(spr)
	if not is_finite(y):
		return head_top_position()
	return Vector2(feet_position().x, y)


## +1 when the figure faces right, -1 left (the way the sprite is turned).
func facing_sign() -> float:
	return -1.0 if animated_sprite != null and animated_sprite.flip_h else 1.0


func feet_position() -> Vector2:
	# Where the player's FEET touch the floor (collision-bottom) — the plane every actor stands on
	# (419 in a corridor). Things left where the player stood (their corpse) are placed by feet,
	# never by origin: the origin sits ~33px above the floor.
	var cs = get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape is CapsuleShape2D:
		return Vector2(global_position.x, global_position.y + cs.position.y + cs.shape.height * 0.5)
	return global_position + Vector2(0, WorldState.PLAYER_FEET_OFFSET)


func _is_pointer_click(event: InputEvent) -> bool:
	# A click that POINTS at something (left/right/middle). Side buttons (4/5) are not pointers —
	# a rebound attack on them behaves exactly like a key.
	return event is InputEventMouseButton and event.button_index in [
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]


static func hud_blocks_attack(pointer: bool, over_hud: bool) -> bool:
	# Only a POINTER click on the HUD is blocked (clicking a slot must never swing). A key or
	# side-button attack is NEVER blocked by where the mouse happens to rest.
	return pointer and over_hud


func _selected_weapon_instance():
	var sel: int = HUD.selected_slot
	if sel < 0 or sel >= WorldState.inventory.size():
		return null
	var inst = WorldState.get_instance_at(sel)
	if inst == null or not inst.get_data().get("is_weapon", false):
		return null
	return inst


func _handle_attack_press(event: InputEvent) -> bool:
	# Returns true when the press was used (consumed). Unused pointer clicks fall through to
	# click-to-move / click-to-scavenge.
	if WorldState.loot_open:
		return false
	if hide_spot != null:
		return not _is_pointer_click(event)     # hidden: a key press is swallowed (you hold still in there); a pointer click falls through to click-to-move, which walks you out
	var pointer := _is_pointer_click(event)
	if hud_blocks_attack(pointer, _is_mouse_over_hud() if pointer else false):
		return false
	var weapon = _selected_weapon_instance()
	if WorldState.is_scavenge_mode:
		# A pointer click in scavenge mode is click-to-scavenge/move, never a swing. A KEY attack
		# with a weapon in hand draws it: switch to combat and swing as soon as the stance lands.
		if pointer or weapon == null:
			return false
		if event.is_action("search") and not _something_to_hit():
			return false                  # the search key with nothing to search: it only becomes a blow when there is something near to hit
		if request_mode_toggle():
			_buffer_attack(MODE_SWITCH_TIME)
			return true
		return false
	if pointer and not _has_attack_target():
		return false                      # empty-ground click → click-to-move
	if is_attacking and not pointer and weapon != null:
		_buffer_attack(0.0)               # mid-swing: queue the next swing instead of dropping it
		return true
	_do_attack_action(pointer)
	return true


func _buffer_attack(extra: float) -> void:
	_attack_buffered_until = Time.get_ticks_msec() / 1000.0 + ATTACK_BUFFER_TIME + extra


func _try_buffered_attack() -> void:
	if _attack_buffered_until < 0.0:
		return
	if Time.get_ticks_msec() / 1000.0 > _attack_buffered_until:
		_attack_buffered_until = -1.0      # window closed — a stale press never fires late
		return
	if is_attacking or is_switching_mode or WorldState.is_scavenge_mode or is_dead or is_dying \
			or is_cutscene or is_listening or WorldState.loot_open or hide_spot != null:
		return                             # not yet — keep waiting inside the window
	_attack_buffered_until = -1.0
	if _selected_weapon_instance() != null:
		_do_attack_action(false)


const EXTINGUISHER_SPRAY := preload("res://scripts/extinguisher_spray.gd")
var _jet_no := 0          # counts the canister jets, so a blaze's cell takes one jet once (FireField.spray_span)
var _hissed_jet := -2     # the last of them that was heard landing on flames
const HELD_EXTINGUISHER := preload("res://scripts/held_extinguisher.gd")


func _spawn_extinguisher_spray(dir: float) -> void:
	# A placeholder canister in the player's HANDS (follows the player) plus the retardant
	# jet from its nozzle, blowing toward the fire the player faces.
	var can = HELD_EXTINGUISHER.new()
	can.direction = dir
	can.position = Vector2(dir * 10.0, 2.0)        # at the hands (child of the player, ~waist)
	add_child(can)
	FireSound.jet(self)
	var spray = EXTINGUISHER_SPRAY.new()
	spray.direction = dir
	# Into the player's OWN scene (never current_scene: the wrong scene mid-pan, null mid-change).
	get_parent().add_child(spray)
	spray.global_position = global_position + Vector2(dir * 18.0, 0.0)     # from the nozzle, over the fire


## Put out everything burning over world-x [x0, x1] in `field`'s scene: the fire's cells (the
## stairwell's fire is its cells), the door-frame flames (separate decals — left alone they read
## as fire you "can't put out"), and any enemy set alight by a fire weapon. Floor-fire burning on
## an enemy goes out by itself once its ground is doused.
## `jet` >= 0: one jet of a canister, which only beats a BLAZE back a step (FireField.spray_span); -1 puts the span out outright.
func douse_span(field: Node, x0: float, x1: float, jet: int = -1) -> void:
	# Molotov splash fires (MolotovFire) are beaten out by the same jet — they live in the player's own scene, with or without a
	# corridor fire field.
	for mf in get_tree().get_nodes_in_group("molotov_fire"):
		if is_instance_valid(mf) and mf.get_parent() == get_parent() and mf.global_position.x + mf.extent() >= x0 and mf.global_position.x - mf.extent() <= x1:
			mf.douse()
	var has_field: bool = field != null and is_instance_valid(field)
	if not has_field and not is_inside_tree():
		return
	if has_field:
		var mid := (x0 + x1) * 0.5
		if jet != _hissed_jet and field.has_method("flame_near") and float(field.flame_near(mid)) <= (x1 - x0) * 0.5:
			_hissed_jet = jet                    # (one jet, one hiss, however many of its waves reach the flames)
			FireSound.doused(get_parent(), Vector2(mid, global_position.y))
		if jet >= 0 and field.has_method("spray_span"):
			field.spray_span(x0, x1, jet)
		elif field.has_method("extinguish_span"):
			field.extinguish_span(x0, x1)
		else:
			field.extinguish_at((x0 + x1) * 0.5, (x1 - x0) * 0.5)
	var root: Node = field.get_parent() if has_field else get_parent()
	for d in get_tree().get_nodes_in_group("door_fire"):
		if is_instance_valid(d) and d.get_parent() == root and d.global_position.x >= x0 and d.global_position.x <= x1:
			if has_field and jet >= 0 and field.has_method("burning_near") and field.burning_near(d.global_position.x, 44.0) and field.stage == WorldState.FIRE_BLAZE:
				continue                 # the blaze beside that door still stands: so do the flames on its frame
			d.queue_free()
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and WorldState.owning_scene_root(z) == root \
				and z.global_position.x >= x0 and z.global_position.x <= x1:
			WeaponAffliction.douse(z)


func _throw_can(slot_index: int) -> void:
	# Scavenge-only distraction. Reuses the sword-swing anim for the throw
	# motion; the can flies the length of a room and its landing pulls aggro.
	var thrown_data: Dictionary = WorldState.inventory[slot_index].get_data()
	var is_molotov: bool = thrown_data.get("is_molotov", false)
	if not WorldState.is_scavenge_mode and not is_molotov:     # a Molotov is a weapon: it flies in either stance
		HUD.show_feedback("Switch to scavenge to throw.", true)
		return
	if is_attacking:
		return
	is_attacking = true
	attack_cooldown_timer = 0.5
	Foley.effort(self)
	Foley.swing(self, "bat", -15.0)
	PlayerRig.play_as(animated_sprite, "throw", PlayerRig.throw_anim(animated_sprite), attack_cooldown_timer)
	var dir = -1.0 if animated_sprite.flip_h else 1.0
	var inst_thrown = WorldState.inventory[slot_index]
	var is_bottle: bool = inst_thrown.get_data().get("is_bottle", false)
	var can
	if is_molotov:
		can = preload("res://scenes/thrown_molotov.tscn").instantiate()
		add_sibling(can)                      # into the scene the player stands in (never current_scene — it is the wrong one mid-pan)
	else:
		can = (preload("res://scenes/thrown_bottle.tscn") if is_bottle else preload("res://scenes/thrown_can.tscn")).instantiate()
		get_tree().current_scene.add_child(can)
	can.launch(dir, global_position + Vector2(dir * 20.0, -10.0))
	# Spend one from the stack; keep the slot (and selection) if more remain.
	var inst = WorldState.inventory[slot_index]
	if inst.count > 1:
		inst.count -= 1
	else:
		WorldState.remove_from_inventory(slot_index)
		HUD.selected_slot = -1
	HUD.refresh_inventory()
	if is_molotov:
		HUD.show_feedback("Molotov away — mind the flames.")
	else:
		HUD.show_feedback("Bottle thrown — listen for the smash." if is_bottle else "Can thrown — that'll draw them.")


func _do_attack_action(from_mouse: bool) -> void:
	if is_exhausted:
		return                          # on the floor, gasping: no swing, no shot, no throw
	var slot = HUD.selected_slot
	if slot < 0 or slot >= WorldState.inventory.size():
		HUD.show_feedback("No weapon selected.", true)
		return
	var instance = WorldState.get_instance_at(slot)
	var item_data = instance.get_data()
	if not item_data.get("is_weapon", false):
		HUD.show_feedback("No weapon selected.", true)
		return
	var weapon_type = _get_weapon_type(item_data)
	if weapon_type == "gun":
		_do_gun_attack(instance, slot)
		return
	# Melee: a mouse attack can click a distant zombie to walk over and swing;
	# a key/side-button attack just swings at whatever's in front.
	if from_mouse:
		var clicked = _zombie_under_cursor()
		var reach = WEAPON_RANGES.get(weapon_type, 40.0) + instance.perk_add("reach") + 40.0
		if clicked != null and global_position.distance_to(clicked.global_position) > reach:
			var approach = clicked.global_position.x - signf(clicked.global_position.x - global_position.x) * reach * 0.6
			set_move_target(approach)
			pending_attack = clicked
			return
	_do_melee_attack(instance, slot)


func _has_attack_target() -> bool:
	# Is there something a mouse-click should SWING at right now? A zombie under
	# the cursor, or one within reach in the facing direction. If not, the click
	# should move instead.
	var slot = HUD.selected_slot
	if slot < 0 or slot >= WorldState.inventory.size():
		return false
	var item_data = WorldState.get_instance_at(slot).get_data()
	if not item_data.get("is_weapon", false):
		return false
	if _zombie_under_cursor() != null:
		return true
	var weapon_type = _get_weapon_type(item_data)
	var reach = GUN_RANGE_MID if weapon_type == "gun" else WEAPON_RANGES.get(weapon_type, 40.0) + 24.0
	var facing_right = not animated_sprite.flip_h
	for zombie in get_tree().get_nodes_in_group("zombie"):
		if zombie.is_dead:
			continue
		var diff = zombie.global_position.x - global_position.x
		if (facing_right and diff > -16.0) or (not facing_right and diff < 16.0):
			if global_position.distance_to(zombie.global_position) <= reach:
				return true
	return false


func _zombie_under_cursor() -> Node:
	var mouse_world = _mouse_world_pos()
	var best: Node = null
	var best_dist = 45.0
	for zombie in get_tree().get_nodes_in_group("zombie"):
		if zombie.is_dead:
			continue
		var d = zombie.global_position.distance_to(mouse_world)
		if d < best_dist:
			best_dist = d
			best = zombie
	return best


## Is a push press swallowed because the pointer sits on a HUD widget? Only a MOUSE press can be (RMB on a slot); a touch / pad
## press arrives as an action with no pointer of its own — on a phone the emulated pointer is the PUSH button itself.
static func push_blocked_by_hud(device: String, over_hud: bool) -> bool:
	return device == "kbm" and over_hud


func _is_mouse_over_hud() -> bool:
	# There is no HUD bar any more (owner round 26c): the pointer is "over the HUD" only when it is on a real
	# widget — a slot, the pack, the mode toggle, the portrait, the boon badge, an open context menu.
	var screen_h = get_viewport().get_visible_rect().size.y
	# Headless (tests) has a degenerate viewport rect; without this every click
	# reads as "over the HUD" and click-to-move can't be regression-tested.
	if screen_h < 200.0:
		return false
	return HUD.pointer_over_widget(get_viewport().get_mouse_position())


# The fire in the scene the PLAYER is standing in. A stair-pan / balcony backdrop builds another
# floor or apartment — fire and all — in the same tree, so "the first fire_field" could be the one
# a floor away (a spray on a balcony doused the flat below). Both hang off their scene's root, as
# the player does, so match the parent; fall back to any only if none shares it.
func _my_fire_field() -> Node:
	var any: Node = null
	for f in get_tree().get_nodes_in_group("fire_field"):
		if not is_instance_valid(f):
			continue
		if f.get_parent() == get_parent():
			return f
		if any == null:
			any = f
	return any


## Is a Molotov splash fire (in this scene) within `reach` px of the player — something the extinguisher can put out.
func _molotov_fire_near(reach: float) -> bool:
	for mf in get_tree().get_nodes_in_group("molotov_fire"):
		if is_instance_valid(mf) and mf.get_parent() == get_parent() and mf.is_burning() \
				and absf(mf.global_position.x - global_position.x) <= reach + mf.extent():
			return true
	return false


func use_item(slot_index: int) -> void:
	if is_dead or escaping:
		return
	if slot_index < 0 or slot_index >= WorldState.inventory.size():
		return
	var instance = WorldState.get_instance_at(slot_index)
	if instance == null:
		return
	var item_data = instance.get_data()
	if item_data.is_empty():
		return

	if item_data["is_health_item"]:
		# Field Medic upgrade bumps every heal by +1 state.
		var heals = instance.base_heals() + WorldState.get_heal_bonus()
		# Don't burn a use of the item if we're already at full health.
		var breath: float = instance.heal_breath()      # (read before the dose is spent: a stack hands its next unit forward)
		if heal(heals):
			Foley.at(get_parent(), Foley.use_set(str(item_data.get("name", ""))), global_position, -7.0)
			if breath > 0.0:
				restore_stamina(breath)
			if instance.spend_dose():          # a stack hands its next unit forward; true = nothing left
				WorldState.remove_from_inventory(slot_index)
				HUD.selected_slot = -1
			HUD.refresh_inventory()
	elif item_data["is_speed_boost"]:
		if WorldState.stamina >= WorldState.get_max_stamina() - 0.01 and not WorldState.god_mode:
			HUD.show_feedback("I'm not winded.")       # a use must not be burned on a full bar (the same rule as a bandage at full health)
			return
		restore_stamina(WorldState.get_ice_points())
		Foley.at(get_parent(), "ice", global_position, -7.0)
		HUD.show_feedback("Stamina restored.")
		if instance.spend_dose():
			WorldState.remove_from_inventory(slot_index)
			HUD.selected_slot = -1
		HUD.refresh_inventory()
	elif item_data.get("is_weapon", false) and _get_weapon_type(item_data) != "gun":
		HUD.selected_slot = slot_index
		HUD._update_slot_highlights()
		HUD.show_feedback("Equipped.")
	elif item_data.get("is_weapon", false) and _get_weapon_type(item_data) == "gun":
		# First use equips; using the ALREADY-equipped gun reloads it.
		if HUD.selected_slot == slot_index:
			var loaded = WorldState.reload_gun(instance)
			if loaded > 0:
				Foley.at(get_parent(), "reload", global_position, -7.0)
				HUD.show_feedback("Loaded %d — mag %d/%d." % [loaded, instance.mag_count, instance.get_mag_cap()])
			elif instance.mag_count >= instance.get_mag_cap():
				HUD.show_feedback("Magazine full.")
			else:
				HUD.show_feedback("No bullets to load.")
		else:
			HUD.selected_slot = slot_index
			HUD._update_slot_highlights()
			HUD.show_feedback("Equipped — mag %d/%d." % [instance.mag_count, instance.get_mag_cap()])
	elif item_data.get("is_torch", false):
		# The torch: the first use takes it in hand and switches it on; using the one in hand switches it off / on.
		if HUD.selected_slot != slot_index:
			HUD.selected_slot = slot_index
			HUD._update_slot_highlights()
			if not torch_on:
				toggle_torch()
		else:
			toggle_torch()
	elif item_data.get("is_battery", false):
		var wants: ItemInstance = WorldState.torch_wanting_battery()
		if wants == null:
			var any_torch := false
			for other in WorldState.inventory:
				any_torch = any_torch or WorldState.is_torch_instance(other)
			HUD.show_feedback("The torch's battery is still good." if any_torch else "A battery. A torch would take it.")
		else:
			var res: Dictionary = WorldState.load_torch_battery(wants)
			HUD.show_feedback(String(res["msg"]), not bool(res["loaded"]))
	elif item_data.get("is_throwable", false):
		_throw_can(slot_index)
	elif item_data.get("is_extinguisher", false):
		# Fire Extinguisher (036): a jet of retardant that blows OVER the fire, then the
		# flames drop out ~1s later (doused, not instant) leaving rising black smoulder.
		var field = _my_fire_field()
		if (field == null or not field.any_burning()) and not _molotov_fire_near(200.0):
			HUD.show_feedback("Nothing to put out here.")
			return
		var dir := -1.0 if animated_sprite.flip_h else 1.0
		_spawn_extinguisher_spray(dir)
		instance.use()
		if instance.is_depleted:
			WorldState.remove_from_inventory(slot_index)
			if HUD.selected_slot == slot_index:
				HUD.selected_slot = -1
		HUD.refresh_inventory()
		WorldState.emit_noise(global_position, WorldState.NOISE_RADIUS["scavenge"], 1.0)
		HUD.show_feedback("Spraying the extinguisher...")
		# The jet BEATS THE FIRE BACK from the nozzle outward over ~1s — the flames nearest go out
		# first, then the next stretch, then the far end — instead of the whole blast snapping
		# out at once. Anchored where it was fired (the jet stays where it was sprayed).
		var nozzle_x := global_position.x
		var t_prev := 0.0
		_jet_no += 1
		var jet := _jet_no
		var lit_before: int = field.burning_count() if field != null and field.has_method("burning_count") else 0
		for wave in EXTINGUISH_WAVES:
			await get_tree().create_timer(float(wave[0]) - t_prev).timeout
			t_prev = float(wave[0])
			if not is_inside_tree():
				return
			var a := nozzle_x - dir * EXTINGUISH_BEHIND
			var b := nozzle_x + dir * float(wave[1])
			douse_span(field, minf(a, b), maxf(a, b), jet)
		var still: bool = field != null and is_instance_valid(field) and field.any_burning()
		if still and field.has_method("walls") and field.stage == WorldState.FIRE_BLAZE and field.burning_count() >= lit_before:
			HUD.show_feedback("The flames drop, but they hold. This will take a lot more.")
		else:
			HUD.show_feedback("You beat back the flames." if still else "The fire's out.")
	elif item_data.get("is_tool", false) and item_data.get("can_repair", false):
		# A Toolbox mends nothing in the hand: it is used at a workbench (WorldState.repair_weapon, round 87).
		HUD.show_feedback("Mending needs a workbench. There's one in every maintenance room.")
	elif item_data.get("is_key", false):
		var target = instance.target_apartment
		if target != "":
			HUD.show_feedback(WorldState.key_display(target))
		else:
			HUD.show_feedback("Flat Key")
	elif item_data.get("is_clothes", false):
		# No crafting — three clothes are knotted AT a balcony during the lash.
		HUD.show_feedback("Knot three together for a line down a balcony or a stairwell (have %d)." % WorldState.count_clothes())
	elif item_data.get("is_rope", false):
		# Descending is done AT a balcony (see room.gd, balcony descent).
		HUD.show_feedback("Tie this to a balcony or a stairwell's banister to climb down.")
	elif item_data["is_junk"]:
		HUD.show_feedback("Nothing happens.")
	else:
		HUD.show_feedback("Not implemented yet.")


func heal(states: int) -> bool:
	if health_state == HealthState.HEALTHY:
		HUD.show_feedback("Already healthy.")
		return false
	var new_state = max(int(health_state) - states, int(HealthState.HEALTHY))
	health_state = new_state as HealthState
	WorldState.player_health = health_state
	if is_dying and health_state < HealthState.DYING:
		is_dying = false
		WorldState.is_dying = false
		WorldState.dying_timer = 0.0
	_update_hud()
	HUD.show_feedback("Used item.")
	return true


## Struck while searching, the player comes up fighting: the stance is combat from that moment (as in This War of Mine; owner 2026-12-31), so the next press hits back. Not in the
## tutorial before it has taught the stances, and not under an open search panel (that is left first).
func _guard_up() -> void:
	if not WorldState.is_scavenge_mode or WorldState.loot_open or TutorialManager.stairs_locked():
		return
	is_switching_mode = false
	_reach_clip = ""
	WorldState.is_scavenge_mode = false
	HUD.update_mode_indicator()


## True when the hit LANDED (nothing lands on a rolling player): whoever threw it knows to make the sound of it (EnemyVoice.blow).
func receive_hit(amount: int = 1) -> bool:
	if not _begin_hit():
		return false
	_guard_up()
	take_damage(amount)
	return true


## One tick of fire (WorldState "FIRE DAMAGE"): the same reaction as any hit — the flash, the hurt pose, the pack slammed shut — but
## worth only half a health stage, so it takes FIRE_BURN_POINTS_PER_STAGE ticks to drop the portrait one stage.
## `through_roll`: a dive roll is under a swing, not under a fire - the flames' toll lands on a rolling player too (it just does not break the roll). True when it landed.
func receive_burn(through_roll: bool = false) -> bool:
	if through_roll and is_rolling:
		if is_dead or is_dying or escaping or WorldState.god_mode:
			return false
		hit_flash_timer = HIT_FLASH_DURATION
	elif not _begin_hit():
		return false
	burn_points += 1
	if burn_points >= WorldState.FIRE_BURN_POINTS_PER_STAGE:
		burn_points = 0
		take_damage(1)
	return true


## In a flat (boards underfoot), rather than a corridor, a landing or the lobby.
func _in_flat() -> bool:
	return WorldState.world_scene_of(self).ends_with("/room.tscn")


## Badly hurt, they are heard to be: a groan or a wince now and then, never from a hiding place.
func _ache(delta: float) -> void:
	if health_state < HealthState.SEVERELY_WOUNDED or is_dead or hide_spot != null or is_listening:
		return
	_ache_t -= delta
	if _ache_t <= 0.0:
		_ache_t = randf_range(ACHE_GAP.x, ACHE_GAP.y)
		Foley.say(self, "weak")


## The start every hit shares: false when nothing can land (dead / dying / out the door / god mode), else the reaction (the figure's hurt pose; the red is the avatar's).
func _begin_hit() -> bool:
	if is_dead or is_dying or escaping or untouchable:
		return false
	if is_rolling:
		return false          # nothing lands on a rolling player (the dive roll's whole point)
	if WorldState.god_mode:
		return false
	if is_listening:
		_cancel_listen()
	if pack_phase != "":
		end_pack(true)        # a hit slams the pack shut and knocks you upright
	if conceal != Stealth.NONE:
		leave_hide()          # a hit throws you out of the wardrobe
	if is_lashing:
		_lash_cancel = true   # a hit knocks you off the rope job
	is_hit = true
	hit_flash_timer = HIT_FLASH_DURATION
	Foley.say(self, "hurt")
	animated_sprite.play("hurt")
	return true


func flash_hurt() -> void:
	# The VISUAL of a hit (the hurt pose, the avatar's red flash) with NO damage — used on a hard
	# balcony landing to show the drop hurt, when the HP was already spent during
	# the descent. is_hit holds the hurt frame for HIT_FLASH_DURATION (see the
	# `elif is_hit: pass` in _physics_process), then it reverts on its own.
	if is_dead or is_dying:
		return
	is_hit = true
	hit_flash_timer = HIT_FLASH_DURATION
	Foley.say(self, "hurt")
	animated_sprite.play("hurt")


func enter_balcony_plane(center_x: float, below_apartment: String = "", slot: int = 0) -> void:
	# Step UP into the balcony space (depth walk): a short owned move onto the
	# balcony's own Y line, sprite scaled down a touch. Not an invincibility
	# nook — zombies follow the player up (see enemy Y-pursuit).
	if on_balcony_plane or hide_spot != null or is_cutscene or is_dead or is_dying or is_lashing or is_listening:
		return
	is_cutscene = true
	_clear_move_target()
	balcony_center_x = center_x
	_plane_return_y = _leave_the_floor()
	balcony_plane_y = _plane_return_y - BALCONY_PLANE_RISE
	_remember_plane_sprite()
	# Load the floor below the instant we're out here, so it's visible under us
	# "in motion" while deciding — not popped in on landing. Freed on step-back.
	if below_apartment != "" and BalconyPan.can_pan():
		BalconyPan.prefetch(below_apartment, slot)
	var t = create_tween().set_parallel(true)
	t.tween_property(self, "global_position", Vector2(
		clampf(global_position.x, center_x - BALCONY_HALF_WIDTH, center_x + BALCONY_HALF_WIDTH),
		balcony_plane_y), BALCONY_STEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_method(_set_plane_depth, 1.0, BALCONY_PLANE_SCALE, BALCONY_STEP_TIME)
	_set_pose("walk_up", BALCONY_STEP_TIME + 0.2)             # stepping up onto the balcony: Joe's back view
	await t.finished
	_set_pose("")
	is_cutscene = false
	on_balcony_plane = true		# (what they can do from here is balcony_zone.gd's standing prompt)


func enter_back_plane(spot: Node, then_search: Node = null) -> void:
	# Step UP into the scene to stand at set-back furniture (back_plane_spot.gd): a short owned move
	# to the spot's x, up `spot.rise` onto the back line, sprite a touch smaller (same depth as a
	# balcony). Enemies still reach you up here (it isn't a separate combat plane — a step back, not
	# a hiding place). Optionally search a node the moment we arrive (a click on it from below).
	if spot == null or not is_instance_valid(spot) or back_spot != null or on_balcony_plane or hide_spot != null:      # (hidden, the walking keys do nothing: W is one of them)
		return
	if is_cutscene or is_dead or is_dying or is_lashing or is_listening or is_switching_mode:
		return
	var line := _leave_the_floor()
	is_cutscene = true
	_back_stepping = true
	_clear_move_target()
	velocity = Vector2.ZERO
	_back_return_y = line
	_back_base_scale = animated_sprite.scale
	var t = create_tween().set_parallel(true)
	t.tween_property(self, "global_position", Vector2(clampf(global_position.x, spot.global_position.x - spot.half_span - 10.0, spot.global_position.x + spot.half_span + 10.0), _back_return_y - spot.rise),
		BACK_STEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(animated_sprite, "scale", _back_base_scale * spot.plane_scale, BACK_STEP_TIME)
	_set_pose("walk_up", BACK_STEP_TIME + 0.2)                # stepping up to a set-back piece: Joe's back view
	await t.finished
	_set_pose("")
	_back_stepping = false
	is_cutscene = false
	if not is_instance_valid(spot):
		_drop_back_plane()
		return
	back_spot = spot
	_lane_end_t = 0.0
	if then_search != null and is_instance_valid(then_search) and then_search.has_method("try_interact"):
		WorldState.interaction_handled = false
		then_search.set("is_in_range", true)   # reach is re-checked each frame; this frame it's ours
		then_search.try_interact()


func exit_back_plane(keep_target: bool = false) -> void:
	# S (or a click elsewhere): step back DOWN to the walking line. keep_target carries a pending
	# click-to-move / click-to-scavenge on through once we've landed.
	if back_spot == null or _back_stepping:
		return
	back_spot = null
	is_cutscene = true
	_back_stepping = true
	var keep := keep_target and has_move_target
	var tx := move_target_x
	var ta = pending_anchor
	_clear_move_target()
	var t = create_tween().set_parallel(true)
	t.tween_property(self, "global_position", Vector2(global_position.x, _back_return_y), BACK_STEP_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(animated_sprite, "scale", _back_base_scale, BACK_STEP_TIME)
	await t.finished
	_back_stepping = false
	is_cutscene = false
	if keep:
		set_move_target(tx, ta if (ta != null and is_instance_valid(ta)) else null)


## The torch in hand (the selected item, if it is a torch), or null.
func torch_in_hand() -> ItemInstance:
	var inst = WorldState.get_instance_at(HUD.selected_slot)
	return inst if WorldState.is_torch_instance(inst) else null


## Is our torch throwing light right now? (What the dead's sight and the dark hiding place ask — Stealth.torch_lit.)
func torch_lit() -> bool:
	return torch_on and _torch_light != null and is_instance_valid(_torch_light) and _torch_light.visible


## The torch's beam while it is lit (what burns a Seam: scripts/enemy_zombie_flyer.gd asks for it), else null.
func torch_beam() -> PointLight2D:
	return _torch_light if torch_lit() else null


## The beam on a thing that burns drains the battery faster: `seconds` of charge, taken now (a battery that runs out is noticed by the next `_torch_tick`, which puts the torch out and says so).
func torch_burn(seconds: float) -> void:
	if torch_on and _torch_inst != null:
		_torch_inst.charge = maxf(0.0, _torch_inst.charge - maxf(0.0, seconds))


## Switch the torch in hand on or off. A dead torch takes a carried battery by itself (one press: swap it and light it); with none it says so. Returns whether it is now lit.
func toggle_torch() -> bool:
	var inst := torch_in_hand()
	if inst == null or is_dead or is_dying or is_cutscene or escaping or hide_spot != null:
		return false
	if torch_on:
		_torch_off()
		_reach("torch", true, TORCH_REACH_TIME)
		HUD.show_feedback("Torch off.")
		_torch_click()
		return false
	if inst.charge <= 0.0:
		var res: Dictionary = WorldState.load_torch_battery(inst)
		if not bool(res["loaded"]):
			HUD.show_feedback("The torch is dead. It needs a battery.", true)
			_torch_click(0.7)
			return false
		HUD.show_feedback(String(res["msg"]))
	torch_on = true
	_reach("torch", false, TORCH_REACH_TIME)
	_torch_inst = inst
	_torch_hud_t = 0.0
	if _torch_light == null or not is_instance_valid(_torch_light):
		var l := PointLight2D.new()
		l.name = "TorchBeam"
		l.texture = load("res://scripts/floor_lighting.gd").torch_texture()
		l.texture_scale = TORCH_SCALE
		l.color = TORCH_COLOR
		add_child(l)
		_torch_light = l
	_torch_light.visible = true
	_torch_aim(1.0)
	_torch_click()
	Stealth.forget_light(self)
	HUD._update_equipped_chip()
	return true


func _torch_off() -> void:
	torch_on = false
	_torch_inst = null
	if _torch_light != null and is_instance_valid(_torch_light):
		_torch_light.visible = false
	Stealth.forget_light(self)
	if HUD != null:
		HUD._update_equipped_chip()


func _torch_click(pitch: float = 1.0) -> void:
	var path := "res://assets/audio/room/switch_0.wav"
	if not ResourceLoader.exists(path) or not is_inside_tree():
		return
	var ap := AudioStreamPlayer2D.new()
	ap.stream = load(path)
	ap.volume_db = -14.0
	ap.pitch_scale = pitch
	ap.finished.connect(ap.queue_free)
	add_child(ap)
	ap.play()


## Point the beam the way we face, from the hands, at the run's strength (x `gain`: the stutter of a dying battery).
func _torch_aim(gain: float) -> void:
	if _torch_light == null or not is_instance_valid(_torch_light):
		return
	var left: bool = animated_sprite.flip_h
	_torch_light.position = Vector2(-TORCH_LENS.x if left else TORCH_LENS.x, TORCH_LENS.y + (10.0 if is_crouching else 0.0))
	if _overlay != null and is_instance_valid(_overlay):
		var lens = _overlay.held_point(TORCH_REACH) if torch_on else null      # a drawn torch: the light comes out of the end of it
		if lens != null:
			_torch_light.position = lens
	_torch_light.rotation = PI if left else 0.0
	_torch_light.energy = float(TORCH_ENERGY_BY_RUN[clampi(WorldState.current_run - 1, 0, 2)]) * gain


## Every physics frame: a lit torch follows the hands, runs its battery down, stutters when it is nearly spent and dies when it is; it goes out the moment it is no
## longer the thing in hand (put away, dropped, sold, a body's ring), or we die / hide / are taken over for good.
func _torch_tick(delta: float) -> void:
	if not torch_on:
		return
	var inst := torch_in_hand()
	if inst == null or inst != _torch_inst or is_dead or is_dying or escaping or hide_spot != null:
		_torch_off()
		return
	inst.charge = maxf(0.0, inst.charge - delta)
	if inst.charge <= 0.0:
		_torch_off()
		_torch_click(0.7)
		HUD.show_feedback("The torch dies. It needs a battery.", true)
		return
	var gain := 1.0
	if WorldState.torch_fraction(inst) < WorldState.TORCH_LOW:
		# a dying battery: the beam drops out in short stutters (whole steps, no smooth pulse)
		var beat: int = int(Time.get_ticks_msec() / 90)
		gain = 0.35 if (hash(beat) % 7) < 2 else 1.0
	_torch_aim(gain)
	_torch_hud_t += delta
	if _torch_hud_t >= TORCH_HUD_EVERY:
		_torch_hud_t = 0.0
		HUD._update_equipped_chip()


## Slip into a hiding place (stealth_spot.gd) — ONE press of [interact], in any stance (owner round 49q: "when a player hops into hiding, it should be automatic, not a move up or
## down or anything like that, just a hide prompt"). You can hide from the dead that are chasing you, but not from one that is TOO CLOSE when you commit — inside its attack
## reach and one more length (Stealth.too_close): it sees you go in, and after a beat of dread (Stealth.DISCOVER_DELAY) it has found you. Returns whether we are (about to be) hidden.
func enter_hide(spot: Node) -> bool:
	if spot == null or not is_instance_valid(spot) or hide_spot != null or back_spot != null or on_balcony_plane:
		return false
	if is_cutscene or is_dead or is_dying or is_lashing or is_listening or is_switching_mode or pack_phase != "" or escaping:
		return false
	var close: Array = Stealth.too_close(self)
	_hide_doomed_by = close[0] if not close.is_empty() else null
	_hide_doomed_t = Stealth.DISCOVER_DELAY if not close.is_empty() else 0.0
	_clear_move_target()
	velocity = Vector2.ZERO
	if spot.has_method("prepare"):
		spot.prepare(self)            # (a doorway settles which side of its wall hides us from what is coming)
	_hide_was_crouching = is_crouching
	is_crouching = spot.get("stands") != true          # down, crouched — except flat against a doorway's wall, where we stand straight
	if torch_on:
		_torch_off()                  # nobody hides with a light on
	hide_spot = spot
	var face = spot.get("face_dir")
	if face != null and int(face) != 0:
		animated_sprite.flip_h = int(face) < 0          # pressed beside a doorway: back to the wall, facing the room
	conceal = Stealth.HIDDEN          # from this frame on the dead cannot see us (the slide into the piece is a beat, not a window to be seen in)
	_hide_fx = StealthFx.begin(self)
	_hide_msec = Time.get_ticks_msec()
	# THE walking line is stored ONCE. A quick re-entry (in, out, in again within the climb) used to read the half-way y of the climb back down as the line,
	# so coming out put the player on a new plane that was never the floor, and they walked the whole flat on it (owner's playtest, round 49o).
	if _hide_return_y == 0.0:
		_hide_return_y = global_position.y
	_kill_hide_tween()
	var rise: float = spot.rise_for(_hide_return_y) if spot.has_method("rise_for") else 0.0     # into the tub: the feet stand IN the piece, not in front of it
	if spot.has_method("on_hide_begin"):
		spot.on_hide_begin()
	var tw := create_tween().set_parallel(true)
	_hide_tween = tw
	var into_x: float = float(spot.hide_x()) if spot.has_method("hide_x") else spot.global_position.x
	tw.tween_property(self, "global_position:x", into_x, HIDE_STEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if absf(global_position.y - (_hide_return_y - rise)) > 0.5:      # up into the tub, or (a wardrobe, entered while still climbing down from a tub) back to the line
		tw.tween_property(self, "global_position:y", _hide_return_y - rise, HIDE_STEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return true


func _kill_hide_tween() -> void:
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	_hide_tween = null


## Back on the walking line, exactly: the one place the hide plane is given up.
func _hide_landed() -> void:
	if hide_spot == null and _hide_return_y != 0.0:
		global_position.y = _hide_return_y
	if hide_spot == null:
		_hide_return_y = 0.0
	_hide_tween = null


## Come out. `keep_target` carries a pending click-to-move on (a click while hidden brings us out and walks).
## `voluntary` = the player chose to come out (not thrown out by a hit or a search): a wardrobe door is not silent (the piece's own `exit_noise`: a wardrobe's door 40 px, a bath's water 55), and
## if the dead are within a normal footstep's reach they are told to stay low — the way out is the same noise model as every other step (crouch 45 px, walk 120 px).
func leave_hide(keep_target: bool = false, voluntary: bool = false) -> void:
	if hide_spot == null and conceal == Stealth.NONE:
		return
	var spot = hide_spot
	hide_spot = null
	conceal = Stealth.NONE
	if spot != null and is_instance_valid(spot) and spot.get("stands") == true:
		is_crouching = _hide_was_crouching        # (stood flat against a wall: they come away in the stance they went in with)
	_hide_doomed_by = null
	_hide_doomed_t = 0.0
	if _hide_fx != null and is_instance_valid(_hide_fx):
		_hide_fx.end()
	_hide_fx = null
	if not keep_target:
		_clear_move_target()
	if spot != null and is_instance_valid(spot) and spot.has_method("on_hide_end"):
		spot.on_hide_end()
	_kill_hide_tween()                  # (the climb in may still be running: one tween at a time, or two fight over y)
	if _hide_return_y != 0.0:
		if absf(global_position.y - _hide_return_y) > 0.5:      # climb back down out of the tub onto the walking line
			var back := create_tween()
			_hide_tween = back
			back.tween_property(self, "global_position:y", _hide_return_y, HIDE_STEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			back.tween_callback(_hide_landed)
		else:
			_hide_landed()
	if voluntary:
		if spot != null and is_instance_valid(spot) and spot.has_method("exit_noise"):
			var r: float = spot.exit_noise()
			if r > 0.0:
				WorldState.emit_noise(global_position, r * WorldState.get_noise_mult(), 0.4)
		if not Stealth.dead_within(self, WorldState.NOISE_RADIUS["walk"] * WorldState.get_noise_mult()).is_empty():
			HUD.show_feedback("They're close. Stay low.")


## The dead that walk past a hidden player pass THROUGH the place they hide: the player's body must not wall them in (they would stand pressed against it, blind, for ever).
## Same mutual exception the anti-stuck net uses, released by it once they are clear (`_update_unjam`).
func _hide_phase() -> void:
	for z in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(z) or not (z is PhysicsBody2D):
			continue
		if z.has_method("keeps_player_out") and z.keeps_player_out():
			continue                              # a rooted wall (the Bulb) is not walked through by anyone, hidden or not
		if absf(z.global_position.x - global_position.x) <= Stealth.PHASE_RANGE:
			add_collision_exception_with(z)
			z.add_collision_exception_with(self)
			if not (z in _phased_bodies):
				_phased_bodies.append(z)
			if not (z in _hide_phased):
				_hide_phased.append(z)


## A searching dead thing has found the hiding place (Stealth.tick_finding): out we come, and it is on us.
func found_hiding(by: Node) -> void:
	if hide_spot == null:
		return
	leave_hide()
	HUD.show_feedback("It's found me.", true)
	if by != null and is_instance_valid(by) and by is Node2D:
		EnemyMind.spotted(by, self)
		by.set("_seen_x", global_position.x)


## Every step UP off the floor (the furniture's row, a balcony) asks here for the line to come back down to, and never reads the body's own y: coming out of a bath it is on its way down for a third of a
## second, and that half-way height was taken for the floor (round 49o by one route, round 59 by this one: the rest of the flat was walked 17 px up in the air). The climb down ends here: the new step has the body.
func _leave_the_floor() -> float:
	var y: float = lane_position().y
	_kill_hide_tween()
	_hide_return_y = 0.0
	return y


func _drop_back_plane() -> void:
	# The spot went away under us (scene teardown): land on the walking line at once.
	back_spot = null
	global_position.y = _back_return_y
	animated_sprite.scale = _back_base_scale


func _target_on_back_spot() -> bool:
	# A click-to-scavenge on anything that can be searched from along this lane is walked to up here.
	if pending_anchor == null or not is_instance_valid(pending_anchor):
		return false
	if pending_anchor.get("back_spot") != null:
		return pending_anchor.back_spot.same_lane(back_spot)
	return pending_anchor.global_position.x >= back_spot.lane.x and pending_anchor.global_position.x <= back_spot.lane.y


func lane_position() -> Vector2:
	# Where to SAVE the player: always on the walking line — a save made up at set-back furniture (or
	# mid-step) loads standing on the floor in front of it, never floating on a plane that isn't there.
	if back_spot != null or _back_stepping:
		return Vector2(global_position.x, _back_return_y)
	if _hide_return_y != 0.0:
		return Vector2(global_position.x, _hide_return_y)         # a save made in the tub (or climbing out of it) loads on the floor beside it
	return global_position


func exit_balcony_plane() -> void:
	if not on_balcony_plane or is_cutscene or is_lashing:
		return
	on_balcony_plane = false
	# Stepped back inside without descending — deload the floor below.
	BalconyPan.clear_prefetch()
	is_cutscene = true
	_clear_move_target()
	var t = create_tween().set_parallel(true)
	t.tween_property(self, "global_position",
		Vector2(global_position.x, _plane_return_y), BALCONY_STEP_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_method(_set_plane_depth, BALCONY_PLANE_SCALE, 1.0, BALCONY_STEP_TIME)
	await t.finished
	is_cutscene = false


func _remember_plane_sprite() -> void:
	_plane_base_scale = animated_sprite.scale
	_plane_base_pos = animated_sprite.position


# Draw the player at depth `s` (1 = the walking lane): the sprite shrinks about its FEET, so the drawn
# feet stay on the line the body stands on (scaling about the origin floated them — 9px at 0.74).
# Public-ish: BalconyPan drives it too (the rail is further back still).
func _set_plane_depth(s: float) -> void:
	animated_sprite.scale = _plane_base_scale * s
	animated_sprite.position.y = _plane_base_pos.y + (BalconyGeo.PLAYER_FEET_OFF - _plane_base_pos.y) * (1.0 - s)


func restore_balcony_plane(center_x: float) -> void:
	# Re-establish the balcony-plane state after a LOAD. Unlike arrive_/enter_,
	# the saved Y is ALREADY the balcony line (the plane held the body there while
	# saved), so there is NO step-up: adopt the current Y as the plane line, put
	# the corridor return line one RISE below it, and re-apply the depth scale.
	# Without this the loaded player sits at the balcony Y but off-plane, and normal
	# depth movement drifts them onto the default line.
	# The line is the balcony's, not whatever Y the save held — a save from before the balcony moved
	# (round 14) carries the old, lower line.
	balcony_center_x = center_x
	global_position.x = clampf(global_position.x, center_x - BALCONY_HALF_WIDTH, center_x + BALCONY_HALF_WIDTH)
	balcony_plane_y = BalconyGeo.FEET - BalconyGeo.PLAYER_FEET_OFF
	_plane_return_y = balcony_plane_y + BALCONY_PLANE_RISE
	global_position.y = balcony_plane_y
	_remember_plane_sprite()
	_set_plane_depth(BALCONY_PLANE_SCALE)
	on_balcony_plane = true


func arrive_on_balcony_plane(center_x: float) -> void:
	# Land straight ONTO the lower balcony's plane after a descent (the drop
	# already carried the body here, so no step-up tween). Same end state as
	# enter_balcony_plane: on the balcony's own Y line, sprite scaled, free to
	# move left/right between the rails; S drops back onto the corridor.
	balcony_center_x = center_x
	global_position.x = clampf(global_position.x,
		center_x - BALCONY_HALF_WIDTH, center_x + BALCONY_HALF_WIDTH)
	_plane_return_y = global_position.y                 # corridor line for S
	balcony_plane_y = global_position.y - BALCONY_PLANE_RISE
	global_position.y = balcony_plane_y
	_remember_plane_sprite()
	_set_plane_depth(BALCONY_PLANE_SCALE)
	on_balcony_plane = true


func begin_balcony_descent(apartment_id: String, slot: int, _from_global: Vector2) -> void:
	# Triggered by W at a balcony zone (balcony_zone.gd). Rope (carried or already
	# lashed) = a stamina climb with a slip risk when tired; no rope = a jump for
	# heavier guaranteed injury.
	if is_dead or is_dying or is_cutscene or is_lashing or is_listening:
		return
	# Descent is only offered ON the balcony plane (you must step out first) and
	# works in EITHER mode (like a door or the stairs). Only a descendable (top)
	# balcony leads anywhere — its partner below is a dead-end.
	if not on_balcony_plane:
		return
	if not WorldState.is_balcony_descendable(apartment_id, slot):
		return
	if WorldState.balcony_below(apartment_id) == "":
		HUD.show_feedback("Nothing below — this is the ground floor.")
		return
	if WorldState.is_balcony_roped(apartment_id, slot):
		_do_balcony_descent(apartment_id, slot, false)   # the rope is already there
		return
	if WorldState.has_descent_rope():
		_lash_and_descend(apartment_id, slot)
	else:
		# No rope and not enough clothes — jumping is a real risk, so make it a
		# DELIBERATE second press: first press warns, a second within the window
		# commits to the jump.
		var now = Time.get_ticks_msec() / 1000.0
		# A jump always needs a DELIBERATE second press within the window (1-3 HP,
		# never on a stray tap). But the teaching dialogue box is a one-time thing:
		# shown ONCE per run, then never again — later arms get only a brief toast.
		if now - _jump_confirm_time > BALCONY_JUMP_CONFIRM_WINDOW:
			_jump_confirm_time = now
			if not WorldState.balcony_jump_warned:
				WorldState.balcony_jump_warned = true
				HUD.show_dialogue("Long drop without a rope — press again to risk the jump.", "", false, 1.6)
			else:
				HUD.show_feedback("Press again to jump.")
			return
		_jump_confirm_time = 0.0
		_do_balcony_descent(apartment_id, slot, true)     # confirmed — jump


## True while a first press at the rail has asked "press again to jump" and the window to confirm it is still open.
func balcony_jump_armed() -> bool:
	return _jump_confirm_time > 0.0 and Time.get_ticks_msec() / 1000.0 - _jump_confirm_time <= BALCONY_JUMP_CONFIRM_WINDOW


func _lash_and_descend(apartment_id: String, slot: int) -> void:
	if not await tie_line("the balcony"):
		return
	WorldState.rope_balcony(apartment_id, slot)
	_do_balcony_descent(apartment_id, slot, false)


## Tie a line to something (a balcony's rail, a stairwell's banister). True = it is tied and what it was made of is spent.
func tie_line(to: String) -> bool:
	# Silent, timed — you stand still and can be interrupted by a hit. Materials
	# (a Rope, or 3 Clothes knotted on the spot) are spent only on completion.
	is_lashing = true
	_lash_cancel = false
	_clear_move_target()
	HUD.show_feedback("Lashing a line to %s…" % to)
	Foley.at(self, "cloth", global_position, -9.0, 0.9)
	Foley.later(self, BALCONY_LASH_TIME * 0.5, "cloth", global_position, -9.0, 0.8)
	Foley.later(self, BALCONY_LASH_TIME * 0.9, "creak", global_position, -13.0, 1.2)
	var t := 0.0
	while t < BALCONY_LASH_TIME:
		if _lash_cancel or is_dead or is_dying:
			is_lashing = false
			HUD.show_feedback("Interrupted.")
			return false
		await get_tree().process_frame
		t += get_process_delta_time()
	is_lashing = false
	# The line is now tied for good — spend the materials.
	if not WorldState.consume_descent_rope():
		return false   # materials vanished mid-lash (dropped?) — no free descent
	HUD.selected_slot = -1
	HUD.refresh_inventory()
	return true


## The climb down a tied line: its breath is paid, and what a slip costs comes back (0 = none). Read before the cost is paid (round 54c).
func climb_line() -> int:
	var slip_chance: float = WorldState.balcony_slip_chance()
	_pay_climb()
	if randf() >= slip_chance:
		return 0
	HUD.show_feedback("Lost your grip!")
	return slip_injury()


## What a drop costs in injury states. A deliberate jump hurts, but not brutally - one or two knocks; a slip off the rope is a single knock. Soft Landing takes a state off either.
func jump_injury() -> int:
	return WorldState.fall_injury(randi_range(1, 2))


func slip_injury() -> int:
	return WorldState.fall_injury(1)


func _do_balcony_descent(apartment_id: String, slot: int, is_jump: bool) -> void:
	# Committing to the drop — clear any lingering warning so it never carries
	# over into the pan or the floor below.
	HUD.hide_dialogue()
	var injury := 0
	if is_jump:
		injury = jump_injury()
	else:
		injury = climb_line()
	var target = WorldState.descend_from_balcony(apartment_id)
	if target == "":
		return
	HUD.update_floor_label()
	on_balcony_plane = false
	# The injury is spent AT THE LANDING (synced with the hurt flare), NOT now —
	# so the HP/portrait don't drop early while the body is still falling. The pan
	# applies it at touchdown; the fade fallback (no pan) applies it on the spot.
	var hurt := injury > 0 and not WorldState.god_mode
	if BalconyPan.can_pan():
		WorldState.balcony_pending_injury = injury if hurt else 0
		BalconyPan.pan_down(target, slot, not is_jump)
	else:
		if hurt:
			take_damage(injury)
		WorldState.balcony_arrival_hurt = hurt
		Transition.to_scene("res://scenes/room.tscn")


func take_damage(amount: int = 1) -> void:
	if escaping:
		return            # out the door — nothing in the building can hurt them now
	if conceal != Stealth.NONE:
		leave_hide()      # (a fall, a drop: damage that did not come through _begin_hit)
	for i in range(amount):
		if health_state < HealthState.DYING:
			health_state = (health_state + 1) as HealthState
			WorldState.player_health = health_state
	if health_state == HealthState.DYING:
		is_dying = true
		WorldState.is_dying = true
		dying_timer = DYING_TIME
		WorldState.dying_timer = DYING_TIME
	_update_hud()


func _die() -> void:
	if escaping:
		return
	leave_hide()
	var baby = get_node_or_null("Baby")
	if QuestBaby.carrying() and baby != null and get_node_or_null("../BabyDropped") == null:
		BabyDropped.off(self, baby.global_position if baby.visible else global_position, baby.scale if baby.visible else Vector2.ONE * BabyBundle.GRAIN, -1.0 if animated_sprite.flip_h else 1.0)
	is_dead = true
	is_dying = false
	Foley.say(self, "death")
	Game.music_fell()
	Foley.later(get_parent(), 0.6, "fall", global_position, -7.0, 0.95)
	WorldState.is_dying = false
	WorldState.dying_timer = 0.0
	_set_pose("")
	animated_sprite.play("death")
	# The death animation plays out, then the game-over screen. A plain connection, NOT `await …timeout`:
	# a coroutine still waiting on a SceneTreeTimer at quit leaks that timer ("ObjectDB instances leaked").
	get_tree().create_timer(DEATH_BEAT).timeout.connect(_after_death_beat)


func _after_death_beat() -> void:
	Game.game_over()


func _update_hud() -> void:
	HUD.update_portrait(health_state)


# --- DEV tools (driven by the F1 dev menu, scripts/dev_menu.gd) --------------
# These public methods hold the actual dev actions; the menu buttons call them.
# (They used to be scattered F1-F8 handlers in _input — consolidated into one menu.)
func dev_toggle_god() -> bool:
	WorldState.god_mode = not WorldState.god_mode
	HUD.show_feedback("DEV: God Mode " + ("ON" if WorldState.god_mode else "OFF"))
	return WorldState.god_mode


func dev_set_health_state(idx: int) -> void:
	health_state = clampi(idx, 0, HealthState.DYING) as HealthState
	WorldState.player_health = health_state
	if health_state == HealthState.DYING:
		is_dying = true
		WorldState.is_dying = true
		dying_timer = DYING_TIME
		WorldState.dying_timer = DYING_TIME
	else:
		is_dying = false
		WorldState.is_dying = false
	_update_hud()
	HUD.show_feedback("DEV: Health = " + HealthState.keys()[health_state])


func dev_wallet_cash() -> void:
	if not WorldState.wallet_unlocked:
		WorldState.unlock_wallet()
	WorldState.add_to_inventory("033", 500)
	HUD.refresh_inventory()
	HUD.show_feedback("DEV: Wallet + 500 Bank Notes")


func dev_apply_hazard(mode: int) -> void:
	# Set a floor hazard DIRECTLY (the old F2 cycled; the menu picks) and rebuild the
	# floor so it applies here. Fire modes seed a single origin on this floor.
	WorldState.dev_hazard_mode = mode
	var is_fire := mode == WorldState.DEV_HAZARD_FIRE or mode == WorldState.DEV_HAZARD_FIRE2 or mode == WorldState.DEV_HAZARD_FIRE3
	WorldState.dev_fire_origin = WorldState.current_floor if is_fire else -1
	WorldState.floor_flooded.clear()               # a fire asked for here must show, sprinklers or no
	WorldState.pending_dev_feedback = "DEV: Hazard → %s" % WorldState.DEV_HAZARD_NAMES[mode]
	var path := get_tree().current_scene.scene_file_path
	if path.ends_with("building_floors.tscn"):
		WorldState.saved_player_x = global_position.x
		WorldState.saved_player_y = global_position.y
		get_tree().call_deferred("reload_current_scene")
	else:
		HUD.show_feedback(WorldState.pending_dev_feedback)


func dev_set_run(run: int) -> void:
	# Jump straight to a run (time of day) and rebuild the floor. Replaces the old F8,
	# which the Godot editor steals as "Stop" (closing the game) — hence the menu.
	WorldState.current_run = clampi(run, 1, 3)
	WorldState.fire_cells.clear()
	WorldState.saved_player_x = global_position.x
	WorldState.saved_player_y = global_position.y
	HUD.update_floor_label()
	HUD.show_feedback("DEV: Run %d — rebuilding floor" % WorldState.current_run)
	if get_tree().current_scene.scene_file_path.ends_with("building_floors.tscn"):
		get_tree().call_deferred("reload_current_scene")


func dev_toggle_tutorial() -> void:
	_dev_toggle_tutorial()


func _dev_toggle_tutorial() -> void:
	# DEV: flip the first-run tutorial on/off and drop into a fresh Floor
	# 30 so the change takes effect immediately. Turning it ON resets the 3003
	# encounter so the scripted sequence replays from the top; turning it OFF
	# makes Floor 30 a normal procedural floor (no gate, no scripted neighbour).
	WorldState.is_first_run = not WorldState.is_first_run
	# Write the PROFILE too, so the choice sticks across restarts instead of
	# being undone the next time you press Play. Tutorial ON = "treat me as a new
	# player"; OFF = "I've seen it".
	WorldState.set_tutorial_completed(not WorldState.is_first_run)
	if WorldState.is_first_run:
		WorldState.dev_reset_tutorial()
	# Land in the Floor 30 hallway via the standard arrival path.
	WorldState.current_floor = 30
	WorldState.spawn_source = "stair"
	WorldState.stair_spawn_side = "left"
	WorldState.stair_direction = "down"
	WorldState.on_floor_arrived(30)
	if TutorialManager.has_method("cancel"):
		TutorialManager.cancel()  # drop any pending prompt / unpause
	HUD.update_floor_label()
	HUD.show_feedback("DEV: Tutorial %s — profile: %s" % [
		"ON" if WorldState.is_first_run else "OFF", WorldState.profile_status()])
	get_tree().change_scene_to_file("res://scenes/hallway.tscn")

extends CharacterBody2D

const EnemyFeet = preload("res://scripts/enemy_feet.gd")

# Base zombie stats. These are instance VARS (not consts) so a subclass enemy type
# (crawler / long-arm / spitter — each `extends` this script) can override them in
# _ready() to differentiate itself. Defaults are the standard zombie's values, so a
# plain standard behaves exactly as before. No other script reads these statically.
const ENEMY_CROWD := preload("res://scripts/enemy_crowd.gd")
const CROWD_BACKOFF_SLACK := 6.0   # px inside my crowd spot before I shuffle back
const CROWD_BACKOFF_SPEED := 0.5   # × my speed while shuffling back
const CORPSE_LINGER := 300.0    # seconds a body lies in the world before it goes (a re-entry re-lays it from the kill record)
var _crowd_bonus: float = 0.0      # extra reach my crowd rank gave the attack in progress
var SPEED := 40.0
var DETECTION_RANGE := 100.0
# MELEE REACH (owner round 49m: "extend the range of enemy attack a little bit. We need encounters to be more dangerous"). Every melee type reaches
# `WorldState.REACH_BONUS_PX` (8) further on the harder floors: standard 30 -> 38, long-arm 62 -> 70, big 55 -> 63 (its contact floor was above its
# designed 50), crawler 60 -> 68 (contact floor again). Round 49n ("we don't need to change... even the first five levels of descent"): the bonus is
# a RAMP by the enemy's floor (`WorldState.reach_bonus_for`: none on floor 30 and 29, a quarter on 28 ... all 8 px from floor 25 down) and the
# designed ranges below are the ORIGINAL ones. The player's own reach is untouched (a hammer 65, a push 40), so a swing still out-ranges the bite.
const STANDARD_ATTACK_RANGE := 30.0
var ATTACK_RANGE := STANDARD_ATTACK_RANGE
# Damage one landed hit deals to the player (before the on-fire ×2). Overridable so a
# subclass can hit harder — the Crawler is slow but strikes for DOUBLE.
var ATTACK_DAMAGE := 1
# The wind-up of a bite, in seconds: the blow lands when it runs out (the Attack art's strike frame ends on the same beat: tools/art/creatures.py `ATTACK_STRIKE`, checked by
# anim_consistency.py). A kind that bites quicker than the standard's 0.8 s sets its own (the Bloated's half: 0.5) and its strip is timed to match.
var ATTACK_WIND := 0.8
var BLOW_REST := 0.7                # after its own blow, before it may begin another: it has struck, it is open (enemy_crowd.gd "TAKING TURNS"; `attack_rest` in data/enemy_kinds.json)
var blow_ago := 99.0                # seconds since its last blow came down (landed or not)
const FOLLOW_THROUGH := 0.35        # the end of every Attack strip: the arms coming back (tools/art/creatures.py: a strip is the kind's wind-up + this). It takes no step while they do
var waited_frame := -999             # the last physics frame on which it was in reach with its swing ready and held for its turn (enemy_crowd.is_waiting)

# On fire: a zombie standing in flame catches, gets a flame overlay, and its
# attacks hit for DOUBLE (a burning corpse lunging at you is far worse). Toggled
# by building_floors._process as it moves in and out of the fire.
const ENEMY_FIRE := preload("res://scripts/enemy_fire.gd")
const BODY_SMOKE := preload("res://scripts/body_smoke.gd")
var on_fire: bool = false: set = _set_on_fire
var _fire_fx = null
# Set alight by a WEAPON (a Fuel-Soaked / Incendiary mod — WeaponAffliction): the floor's fire
# bookkeeping resets on_fire from the fire field every frame, so while this is set it can't put
# the weapon's fire out. Cleared when the burn runs out or I die.
var weapon_lit: bool = false


var _burn_acc: float = 0.0
const BURN_INTERVAL := 1.5           # fire damage-over-time cadence (in flame)


func _set_on_fire(v: bool) -> void:
	if v == on_fire:
		return
	if not v and weapon_lit and not is_dead:
		return                         # a weapon-set fire burns on until WeaponAffliction ends it
	on_fire = v
	if not v:
		_burn_acc = 0.0
	elif not is_dead:
		# A burning enemy never physically WALLS the player: a cluster of zombies dying in a
		# corridor fire used to pack solid and block the way (owner's soft-lock). While alight
		# it's passable — still a ranged/contact threat, just not a wall — so you can push/dash
		# through the gauntlet. It re-solidifies once the flames go out (_try_resolidify).
		_make_passable_to_player()
	if v and _fire_fx == null:
		_fire_fx = ENEMY_FIRE.new()
		_fire_fx.position = Vector2(0, -6)
		add_child(_fire_fx)
		FireSound.caught(self)
		if not is_dead and riser_phase == "":
			EnemyVoice.say(self, "hurt")          # (it feels it)
	elif not v and _fire_fx != null:
		_fire_fx.queue_free()
		_fire_fx = null


func make_burnt_corpse() -> void:
	# Spawn straight into a dead, smouldering state — no AI, no collision, no loot. Used
	# for a BLAZE-stage apartment where everyone already burned to death (room.gd).
	is_dead = true
	state = "dead"
	z_index = 0                    # a corpse lies on the floor layer, under the living
	set_physics_process(false)
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	if animated_sprite:
		animated_sprite.play("Death")
		# settle on the final (dead-on-the-ground) frame, not the standing first frame
		animated_sprite.animation_finished.connect(
			func(): if is_instance_valid(animated_sprite): animated_sprite.pause(),
			CONNECT_ONE_SHOT)
	var sm = BODY_SMOKE.new()
	sm.position = Vector2(0, -6)
	add_child(sm)


func burn_tick(delta: float) -> void:
	# Standing in fire burns me: accumulate and take a QUIET hit on a cadence (no
	# flinch, no knockdown — I keep shambling, alight) until the flames kill me. Same
	# rule as the player: if fire hurts them, it hurts me. Driven by building_floors.
	if is_dead:
		return
	_burn_acc += delta
	if _burn_acc >= BURN_INTERVAL:
		_burn_acc = 0.0
		current_hp -= 1
		if current_hp <= 0:
			_die()
const PUSH_FRICTION = 0.85
const HIT_DURATION = 2
const RECOVER_DURATION = 0.5
const KNOCKDOWN_DURATION = 3.0
const BREACH_KNOCKDOWN = 2.0

# --- Tutorial (scripted 3003 zombie) --------------------------------------
# The first-run neighbour is hand-tuned, not RNG: it starts frozen facing the
# back wall, closes at normal pace once released (the menacing first advance),
# dies in exactly two golf-club swings, and after the scripted push takes a
# DOUBLE-length stagger then a slow shamble — paced so the player can search
# all three nodes (3s each + walking + thinking, ~17s) and the neighbour
# arrives just as the golf club comes up. See room.gd / docs/TUTORIAL.md.
const TUTORIAL_SHAMBLE_SPEED = 35.0
const TUTORIAL_HITS_TO_DIE = 2
# Post-push recover: hit slide (2s) + this = ~5s total, double a normal push.
const TUTORIAL_PUSH_FREEZE = 3.0
var tutorial_scripted: bool = false
var tutorial_frozen: bool = false    # idle until the script releases it
var tutorial_shamble: bool = false   # after the scripted push: slow pursuit
var tutorial_long_recover: bool = false
var tutorial_hits: int = 0
var tutorial_mercy: bool = false     # the neighbour of the first lesson: her blows stop costing health once the player is Wounded
const TUTORIAL_MERCY_HEALTH := 3
# While frozen, a hold point >= 0 makes the zombie WALK there first, then wait
# facing the player — the barricade beat's "arrive on scene but keep distance
# until the barricade is down" behaviour (docs/TUTORIAL.md).
var tutorial_hold_x: float = -1.0
# Key drop (tutorial neighbour yields the 3002 key on death — matching the big
# zombie's drop pattern).
var drops_key: bool = false
var key_target_apartment: String = ""
var key_dropped: bool = false
# Tutorial corridor zombie: a guaranteed Bank Notes bundle on death, so
# choosing to FIGHT it (instead of forcing 3004) isn't walking away empty —
# the door-vs-enemy risk/reward stays real, both paths pay out.
var tutorial_cash_drop: int = 0

var animated_sprite: AnimatedSprite2D
var player: Node2D = null
var state = "idle"
var state_timer = 0.0
var spawn_key: String = ""
# The floor this enemy belongs to, for its seeded HP roll. A stair-pan backdrop builds the
# NEXT floor while current_floor is still this one, so the spawner sets it explicitly —
# otherwise the same enemy rolled different HP depending on whether you arrived by stairs
# or by a fade. -1 = WorldState.current_floor (the live spawn, where they're the same).
var hp_floor: int = -1

var max_hp: int = 3
var current_hp: int = 3
var is_dead: bool = false
var corpse_kind: String = "standard"   # what a kill of this body is RECORDED as (CorpseSprite.kind_of lays it again on re-entry): every kind that has no body art of its own dies "standard"
var hurt_blink: bool = true            # false = the art carries its own hurt flash (the Seam's Hit strip); EnemyHurt.blink leaves it alone
var rolls_loot: bool = true            # false = its death rolls no consumable (a Bloated's half: the heap that burst already rolled, and a brood is not a harvest)
# The corridor walking line this zombie spawned on (stair enemies re-ground onto it).
var base_walk_y: float = 0.0
# THE BALCONY PLANE (scripts/enemy_plane.gd): which line I'm on in an apartment. I only fight what
# shares my plane; I step up after a player out on the balcony and down after one who left it.
const ENEMY_PLANE := preload("res://scripts/enemy_plane.gd")
const ENEMY_HURT := preload("res://scripts/enemy_hurt.gd")
var on_balcony_plane: bool = false
var balcony_center_x: float = 0.0
@warning_ignore("unused_private_class_variable")
var _plane_floor_y: float = 0.0
@warning_ignore("unused_private_class_variable")
var _plane_climb: int = 0                 # +1 stepping up, -1 stepping down, 0 settled
@warning_ignore("unused_private_class_variable")
var _plane_idle_t: float = randf_range(3.0, 10.0)
@warning_ignore("unused_private_class_variable")
var _plane_scale0: Vector2 = Vector2.ZERO
@warning_ignore("unused_private_class_variable")
var _plane_pos0: Vector2 = Vector2.ZERO
# HURT (scripts/enemy_hurt.gd): a hit that doesn't kill stuns me for HURT_TIME — I blink white,
# can't attack, and can be slipped past — but I'm never immune: every hit still lands.
const HURT_TIME := 0.5
const SHOW_HIT_TIME := 0.24            # a survivor's pretend blow: one quick white flash
var hurt_timer: float = 0.0
var _hurt_stun: bool = false     # the current "hit" state is a HURT stun (not a push stagger)
var passable_to_player: bool = false
# Gunfire (and future noise sources) override detection range while this runs.
var alert_timer: float = 0.0
# THE DEAD THINK A LITTLE (scripts/enemy_mind.gd, docs/NPC_AI.md). A noise that carries its source position makes me
# INVESTIGATE that spot and SEARCH it, instead of knowing where the player is across the whole floor:
#   _alert_positional — every alert running was a positional one, so detection stays at my sight range
#   mind — "" | "investigate" (walking to mind_x) | "search" (looking about for mind_t)
#   prey — whom I am going for: the player or a survivor (null = nobody)
var _alert_positional: bool = false
var prey: Node2D = null
var mind: String = ""
var mind_x: float = 0.0
var mind_t: float = 0.0
var _seen_x: float = 0.0               # where I last had the player in sight
var _seen_valid: bool = false
var _look_t: float = 0.0
var _spread_cd: float = 0.0
var ai_tell: AiTell = null            # the "!" / "?" over my head
# FIRE SENSE (scripts/fire_sense.gd; only a kind whose row in data/enemy_kinds.json lists the trait): "" | "hold" | "retreat" | "panic"
var fire_mode: String = ""
var _fire_t: float = 0.0
var _fire_x: float = NAN              # the nearest flame it last felt
var _fire_dir: float = 0.0            # the way a panicking body runs
var _panic_t: float = 0.0
var _fire_swing: bool = false         # it was already swinging when this frame began
var flank := Flank.new()              # swing round / the long way (scripts/flank.gd); does nothing for a kind without the traits
var TELL_LIFT := 92.0
# Thrown-can distraction: overrides chase; the zombie walks to the sound and
# stays fixated on it for distraction_timer seconds (the can's whole life). While
# distracted it ignores the player's proximity entirely — only a loud noise
# (break_distraction) pulls it off. When the timer runs out (the can despawns)
# normal aggro resumes.
var is_distracted: bool = false
var distraction_target: Vector2 = Vector2.ZERO
var distraction_timer: float = 0.0


# --- A single enemy on the stairs -------------------------------------------
# A stairwell enemy is a STANDARD zombie that spawns on the stairs (at the stair
# TRIGGER x — exactly where the player stands to use them — never guessed) and walks
# onto the corridor when the player nears. It mirrors which way the stairs run:
#   DOWN shaft (dark, Hallway_Staircase_*): it lurks BELOW the plane, sliced by the
#     player's own mouth cut so only its head/shoulders show, and RISES up appearing
#     head-first (StairPan.SHRED_SHADER, the same slice the player descends through).
#   UP stairwell (visible yellow steps, Lobby_*): it stands UP the visible steps ABOVE
#     the plane (whole, just depth-scaled — the steps are visible, so no slice) and
#     walks DOWN.
#
# ROBUSTNESS (this is where earlier versions softlocked): while on the stairs the enemy
# has its body collision OFF, so it can never shove or wall off the player; but it is
# ALWAYS a normal, killable, pushable zombie (attacks are distance-based on the "zombie"
# group, not collision, so it can still be hit). A hit/push/can drops it straight into
# normal AI. And it ALWAYS reaches the plane and hands off — there is no state it can be
# stranded in unkillable.
# Cross-floor follow: an enemy that chased you onto the stairs and came WITH you to the
# next floor — the SAME node, parked on the SceneTree root during the transition then
# re-homed into the arrival floor. `is_follower` marks it (chase-chain tracking);
# `left_floor` tells _exit_tree NOT to record it on the floor it just left; `_in_transit`
# is true only while it's parked between floors (frozen, hidden, out of groups).
var is_follower: bool = false
# The seed slot this enemy ORIGINALLY spawned in (set on its first follow, kept through a chain),
# so its resident key on each floor it lands on is unique — see building_floors._follower_res_key.
var follow_origin: String = ""
# Seconds before this parked follower reaches the floor you are on (owner 2026-12-03: "that following up stairs should be a bit slower to occur so you think you're safe and then it comes.
# Not immediately"). -1 = not rolled yet (the floor it arrives on rolls it, WorldState.stair_follow_delay); it counts down on a live floor, and what is left of it travels with the node.
var follow_due: float = -1.0
var left_floor: bool = false
var _in_transit: bool = false


# The chaser's last steps (round 50q: it used to blink out of existence the moment you took the stairs, with you still on screen): see begin_follow's `run_to_x`.
const FOLLOW_RUN_FADE := 0.25          # seconds it takes to go dark as it steps into the shaft
var _follow_run: Tween = null


func begin_follow(run_to_x: float = NAN) -> void:
	# Take this live node OUT of the current floor and park it on the SceneTree root so it
	# survives the scene teardown (both the pan's adopt and a fade's change_scene). Frozen,
	# and out of every group so nothing on the old floor touches it in transit - and HIDDEN,
	# unless `run_to_x` (the stairwell's x) says where it is going: then it is seen to keep
	# shambling at the steps while you go down and to go dark in the shaft (`_start_follow_run`).
	if follow_origin == "":
		follow_origin = spawn_key
	var seen: bool = is_visible_in_tree()
	var at: Vector2 = global_position
	follow_due = -1.0                 # (a fresh capture: the floor it arrives on rolls how long it takes)
	is_follower = true
	left_floor = true
	_in_transit = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	visible = false
	if is_in_group("zombie"):
		remove_from_group("zombie")
	if is_in_group("stair_enemy"):
		remove_from_group("stair_enemy")
	var root = get_tree().root
	var p = get_parent()
	if p != null and p != root:
		p.remove_child(self)          # _exit_tree fires; left_floor makes it skip recording
		root.add_child(self)          # parked on root — survives the scene change
		global_position = at          # (it keeps standing where it was: a visible run starts from here)
	if seen and not is_nan(run_to_x):
		_start_follow_run(run_to_x)


## Keep walking at the stairwell (face it, Walk at the cadence its speed makes), then go dark in the shaft. It is still FROZEN and in no group (nothing can see, hit or be bitten by it): only its sprite and x move.
## It ends however the trip does: it gets there, or whatever ends its stay on the tree root (the arrival floor re-homing it, a new game freeing it) - `tree_exiting` - and so it can never be left standing visible.
func _start_follow_run(to_x: float) -> void:
	end_follow_run()
	visible = true
	var dist: float = absf(to_x - global_position.x)
	if animated_sprite != null:
		animated_sprite.flip_h = to_x < global_position.x
		if dist > 1.0:
			animated_sprite.play("Walk")
			animated_sprite.speed_scale = clampf(SPEED / WALK_DESIGN_SPEED, 0.3, 2.4)
	_follow_run = create_tween()
	if dist > 1.0:
		_follow_run.tween_property(self, "global_position:x", to_x, dist / maxf(SPEED, 1.0))
	if animated_sprite != null:
		_follow_run.tween_property(animated_sprite, "modulate:a", 0.0, FOLLOW_RUN_FADE)
	_follow_run.tween_callback(end_follow_run)
	if not tree_exiting.is_connected(end_follow_run):
		tree_exiting.connect(end_follow_run, CONNECT_ONE_SHOT)


## The chaser's last steps are over: out of sight again, as a parked follower is until `end_follow_transit` lets it out of the arrival stairwell. Safe to call at any time.
func end_follow_run() -> void:
	if _follow_run != null and _follow_run.is_valid():
		_follow_run.kill()
	_follow_run = null
	if _in_transit:
		visible = false
		if animated_sprite != null:
			animated_sprite.modulate.a = 1.0


## The long way round (Flank): out of the corridor by one stairwell, to come out of the other later (building_floors.take_long_way). The node stays on this floor, frozen, hidden and in no group,
## already standing at the stairwell it will come from - so leaving the floor meanwhile remembers it THERE, not lost.
func begin_long_way(to: Vector2) -> void:
	_in_transit = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	visible = false
	global_position = to
	WorldState.record_zombie(self)         # (out of the "zombie" group, a save would not find it)
	remove_from_group("zombie")


func end_follow_transit() -> void:
	# Back onto a live floor: un-freeze, re-join the groups, refresh the player ref (a fade
	# built a brand-new player instance). The caller has already reparented us into the
	# floor and will position + re-enter stairwell mode (emerge).
	end_follow_run()                   # (its stair walk, if it was still going, is over)
	_in_transit = false
	follow_due = -1.0                  # (it has arrived: nothing is pending any more)
	left_floor = false
	visible = true
	set_physics_process(true)
	if not is_in_group("zombie"):
		add_to_group("zombie")
	if not is_in_group("stair_enemy"):
		add_to_group("stair_enemy")
	player = get_tree().get_first_node_in_group("player")
var stair_mode: bool = false
var _stair_up: bool = false            # true = UP stairwell (above the plane, comes DOWN); false = DOWN shaft (below the plane, rises UP)
var _stair_plane_y: float = 391.0      # corridor standing line (where it steps off)
var _stair_over_y: float = 375.0       # just ABOVE the plane — it climbs to here (clearing the step) then steps DOWN
var _stair_rest_y: float = 401.0       # where it waits on the steps
var _stair_bob_amp: float = 0.0        # how far it drifts up/down while waiting
var _stair_cut_y: float = 1.0e9        # DOWN shaft: the player's mouth cut (feet-first slice); UP: inert
var _stair_top_clip: float = -1.0e9    # UP stairs: nothing drawn above the opening's top (the flight runs on behind the wall)
var _stair_phase: String = "idle"      # idle → rise → stepdown → (normal AI)
var _stair_face_flip: bool = false
var _stair_mat: ShaderMaterial = null
var _stair_base_scale: Vector2 = Vector2.ONE
# Idle behaviour: not a metronome — it mostly waits, sometimes shuffles a step up or
# down, sometimes swipes at nothing, on random timers. Purely cosmetic.
var _stair_idle_action: String = "pause"
var _stair_idle_timer: float = 0.0
var _stair_react_timer: float = -1.0   # < 0 = not yet roused; once the player's near it counts down, then it emerges
var stair_eager: bool = true           # seeded: eager rouses at the normal range; passive only when the player's right on it
const STAIR_ACTIVATE_RANGE := 150.0    # EAGER: player this close in X rouses it — close, but not point-blank
const STAIR_ACTIVATE_RANGE_PASSIVE := 74.0  # PASSIVE: only stirs when the player is right on it (or a noise pulls it)
const STAIR_REACT_MAX := 0.7           # small random rouse delay — prompt, with a touch of variation (never a long, slow wait)
const STAIR_IDLE_SPEED := 9.0          # a slow shuffle while waiting
const STAIR_RISE_SPEED := 24.0         # climbing the steps toward the plane (deliberately unhurried)
const STAIR_STEPDOWN_SPEED := 18.0     # the final step DOWN off the stairwell onto the plane
# Knocked off the stairs mid-flight (a hit, a shove, a can): it gets back onto the floor line BRISKLY (owner round 33 — one
# "floated slowly through the scene from above down to the y plane"; it used to stay wherever it was).
const STAIR_SETTLE_SPEED := 160.0
var _stair_settling := false
const STAIR_STEP_CLEARANCE := 16.0     # how far above the plane it climbs before stepping down (the "over the top")
const STAIR_DEPTH_SPAN := 44.0         # how far off the plane counts as "fully in the shaft"
const STAIR_ALIGHT_HASTE := 2.2        # it comes off the stairs this much faster when it is burning
# A BODY DOES NOT HANG WHERE IT WAS KILLED (round 59: a Servant killed up the flight lay across the stairwell in mid-air, and one killed in the shaft was laid under the floor when the corridor was
# built again). Killed on the flight you can see, or within STAIR_BODY_LANDS of the top of a shaft, it comes down on the landing. Killed deeper, it goes back down the stairs, out of sight, and lies
# at the foot of them on the floor BELOW. What it was carrying always lands on the landing in front of the player.
const STAIR_BODY_LANDS := 16.0
const STAIR_BODY_GRAVITY := 900.0
const STAIR_BODY_GONE := 110.0         # this far down the shaft nothing of it can be seen again
var stair_foot_x := -1.0               # the x of the foot of these stairs on the floor below (building_floors sets it for one waiting down a shaft); -1 = it always lands here
var _stair_drop := ""                  # a dead body on the stairs: "land" / "down" while it falls
var _stair_drop_v := 0.0


func enter_stairwell_mode(rest_y: float, plane_y: float, bob_amp: float, cut_y: float,
		on_left: bool, is_up: bool, top_clip: float = -1.0e9) -> void:
	stair_mode = true
	_stair_top_clip = top_clip
	_stair_up = is_up
	_stair_plane_y = plane_y
	_stair_over_y = plane_y - STAIR_STEP_CLEARANCE
	_stair_rest_y = rest_y
	_stair_bob_amp = bob_amp
	_stair_cut_y = cut_y
	_stair_face_flip = not on_left      # left stairwell faces right (toward the corridor), right faces left
	_stair_phase = "idle"
	_stair_idle_action = "pause"
	_stair_idle_timer = randf_range(0.3, 1.4)   # desync so a row of them never moves in lockstep
	_stair_react_timer = -1.0
	base_walk_y = plane_y               # once it steps off, its corridor line is the standing plane
	global_position.y = rest_y
	# In the shaft depth: draw BEHIND the player (who's on the corridor plane) so the
	# player passes in FRONT of it. Restored to the actor layer when it steps off.
	z_index = 0
	# Body collision OFF while on the stairs: it can NEVER block or shove the player
	# (the softlock in earlier builds). It's still killable — attacks are distance-based.
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	if animated_sprite != null:
		_stair_base_scale = animated_sprite.scale
		if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(animated_sprite.animation):      # ...nor breathe in step: three in one pose read as copies
			animated_sprite.set_frame_and_progress(randi() % maxi(1, animated_sprite.sprite_frames.get_frame_count(animated_sprite.animation)), randf())
	_apply_stair_slice()
	_update_stair_draw()


func _apply_stair_slice() -> void:
	# DOWN shaft only: the player's own feet-first mouth cut (clip_dir +1, cut_y at the
	# mouth) — sunk below the plane it shows only its head/shoulders, revealing head-first
	# as it rises, exactly the slice the player descends through. The UP stairwell has
	# VISIBLE steps, so the enemy is drawn whole (no slice), just depth-scaled.
	if animated_sprite == null:
		return
	if _stair_mat == null:
		var sh := Shader.new()
		sh.code = StairPan.SHRED_SHADER
		_stair_mat = ShaderMaterial.new()
		_stair_mat.shader = sh
		_stair_mat.set_shader_parameter("clip_dir", 1.0)
	if _stair_up:
		# The UP flight is visible, so no feet cut — only the opening's top: a head that reaches past the lintel goes BEHIND
		# the wall (owner round 31k), never over the ceiling. shaft_top discards everything above it.
		_stair_mat.set_shader_parameter("cut_y", 1.0e9)
		_stair_mat.set_shader_parameter("shaft_top", _stair_top_clip)
	else:
		_stair_mat.set_shader_parameter("cut_y", _stair_cut_y)
		_stair_mat.set_shader_parameter("shaft_top", -1.0e9)
	animated_sprite.material = _stair_mat


func _update_stair_draw() -> void:
	# Depth scale from the player's constant, eased by how far OFF the plane it sits
	# (below it in a down shaft, above it on up steps): full size at the plane, shrinking
	# to DOWN_DEPTH_SCALE when fully back in the shaft.
	if animated_sprite == null:
		return
	var depth: float = clampf(absf(global_position.y - _stair_plane_y) / STAIR_DEPTH_SPAN, 0.0, 1.0)
	var s: float = lerpf(1.0, StairPan.DOWN_DEPTH_SCALE, depth)
	animated_sprite.scale = _stair_base_scale * s


func _exit_stairwell_mode() -> void:
	# Back to an ordinary corridor zombie: drop the slice, restore full size. It stays
	# passable until the normal AI's _try_resolidify makes it solid once the player is
	# clear — so it never re-solidifies while overlapping the player.
	if not stair_mode:
		return
	stair_mode = false
	_stair_phase = "done"
	z_index = 1                         # back on the actor layer, like every other zombie
	# Restore body collision (was off on the stairs), then go passable-until-clear so it
	# never re-solidifies while overlapping the player (normal _try_resolidify finishes it).
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	passable_to_player = false
	_make_passable_to_player()
	# Off the line (knocked off the steps before it finished stepping down)? Settle onto it now — keeping the shaft's cut until
	# it's there, so a body coming up from below never shows its legs through the floor.
	_stair_settling = absf(global_position.y - _stair_plane_y) > 0.5
	if animated_sprite != null and is_instance_valid(animated_sprite):
		if animated_sprite.material == _stair_mat and (not _stair_settling or _stair_up):
			animated_sprite.material = null
		animated_sprite.scale = _stair_base_scale


## Back onto the floor line after leaving the stairs early (see STAIR_SETTLE_SPEED). Returns true while still settling.
func _stair_settle_tick(delta: float) -> bool:
	if not _stair_settling:
		return false
	global_position.y = move_toward(global_position.y, _stair_plane_y, STAIR_SETTLE_SPEED * delta)
	if absf(global_position.y - _stair_plane_y) <= 0.5:
		global_position.y = _stair_plane_y
		_stair_settling = false
		if animated_sprite != null and animated_sprite.material == _stair_mat:
			animated_sprite.material = null
		return false
	return true


## Dead on the stairs: which way the body goes (see STAIR_BODY_LANDS). Called once, as it dies; nothing happens to one that was standing on the floor.
func _fall_off_the_stairs() -> void:
	if stair_mode:
		_exit_stairwell_mode()              # burnt or bled to death on the steps: off them the way a blow takes it off them
	if not _stair_settling:
		return
	_stair_drop = "down" if not _stair_up and stair_foot_x >= 0.0 and global_position.y - _stair_plane_y > STAIR_BODY_LANDS else "land"
	_stair_drop_v = 0.0


func _stair_drop_tick(delta: float) -> void:
	# (`position`, not `global_position`: the player may take the stairs before it has landed, and it goes with its own floor through the pan.)
	if _stair_drop == "":
		return
	_stair_drop_v += STAIR_BODY_GRAVITY * delta
	if _stair_drop == "down":
		position.y += _stair_drop_v * delta               # the lip's cut hides it as it goes
		if position.y - _stair_plane_y >= STAIR_BODY_GONE:
			_stair_drop = ""
			visible = false
		return
	position.y = move_toward(position.y, _stair_plane_y, maxf(_stair_drop_v, STAIR_SETTLE_SPEED) * delta)
	if absf(position.y - _stair_plane_y) <= 0.5:
		position.y = _stair_plane_y
		_stair_drop = ""
		_stair_settling = false
		if animated_sprite != null and animated_sprite.material == _stair_mat:
			animated_sprite.material = null


## Where a body comes to rest, for the record: {x, y, floor}. Off the stairs that is simply where it died.
func _resting_place() -> Dictionary:
	var at := {"x": global_position.x, "y": global_position.y, "floor": WorldState.current_floor}
	if _stair_drop != "":
		at["y"] = _stair_plane_y
	if _stair_drop == "down":
		at["x"] = stair_foot_x
		at["floor"] = WorldState.current_floor - 1
	return at


func _process(_delta: float) -> void:
	# Keep the WORLD-SPACE stair slice aligned to this floor's world offset. During a
	# seamless pan the floor (our parent) is shifted by a whole floor-height, so a fixed
	# world cut would mis-clip and the enemy would vanish; re-anchor the cut to the parent's
	# offset every frame so a backdrop stair enemy stays correctly sliced as it scrolls in.
	# Skipped during the step-off sweep (which animates cut_y itself) and for UP stairwells
	# (no slice). When the floor sits at origin (live) this just holds the cut at its value.
	if not stair_mode or _stair_mat == null:
		return
	var off: float = 0.0
	var p = get_parent()
	if p is Node2D:
		off = p.global_position.y
	if _stair_up:
		_stair_mat.set_shader_parameter("shaft_top", off + _stair_top_clip)   # the lintel line rides the floor through a pan
		return
	if _stair_phase == "stepdown":
		return
	_stair_mat.set_shader_parameter("cut_y", off + _stair_cut_y)


func _stair_tick(delta: float) -> bool:
	# Returns true while stairwell mode still owns this zombie (skip normal AI). Any real
	# engagement — a hit, push, knockdown, attack, or a can — drops it straight into the
	# normal machine (so a shove/kill on the stairs reads correctly, never a softlock).
	if player == null:
		player = get_tree().get_first_node_in_group("player")   # a woken backdrop enemy has none yet
	if state in ["hit", "recovering", "knockdown", "attack", "distracted"]:
		_exit_stairwell_mode()
		return false
	velocity.x = 0.0
	match _stair_phase:
		"idle":
			# Wait on the steps with unpredictable idle behaviour. The player getting close
			# (or gunfire) ROUSES it — but not instantly: a random delay means sometimes it
			# comes straight for you, sometimes it lingers a beat first (the jump scare).
			var rouse_range: float = STAIR_ACTIVATE_RANGE if stair_eager else STAIR_ACTIVATE_RANGE_PASSIVE
			var near: bool = player != null \
				and absf(player.global_position.x - global_position.x) <= rouse_range
			if on_fire:
				_stair_phase = "rise"                   # alight: out of there, at once (nothing stands still in a fire)
				return true
			if _stair_react_timer < 0.0 and (near or alert_timer > 0.0):
				_stair_react_timer = randf_range(0.0, STAIR_REACT_MAX)
			if _stair_react_timer >= 0.0:
				_stair_react_timer -= delta
				if _stair_react_timer <= 0.0:
					_stair_phase = "rise"
					return true
			_stair_idle_behaviour(delta)
			return true
		"rise":
			# Climb the steps and CLEAR the top — up to just ABOVE the plane (over_y), the
			# same "fully move up, over the step" the player does before stepping down. The
			# DOWN-shaft mouth cut reveals it head-first as it rises; it grows to full size.
			global_position.y = move_toward(global_position.y, _stair_over_y, STAIR_RISE_SPEED * (STAIR_ALIGHT_HASTE if on_fire else 1.0) * delta)
			if animated_sprite != null:
				animated_sprite.play("Walk")
				if player != null:
					animated_sprite.flip_h = player.global_position.x < global_position.x
				else:
					animated_sprite.flip_h = _stair_face_flip
			_update_stair_draw()
			if absf(global_position.y - _stair_over_y) <= 0.5:
				global_position.y = _stair_over_y
				_stair_phase = "stepdown"
			return true
		"stepdown":
			# The final step DOWN off the stairwell onto the standard plane (the player's
			# "once over the step, move down slightly" beat). On the DOWN shaft the mouth
			# cut sweeps off the feet AS it steps down, so the last of the slice fades in
			# with the motion rather than popping. It stops AT the plane — never below.
			global_position.y = move_toward(global_position.y, _stair_plane_y, STAIR_STEPDOWN_SPEED * (STAIR_ALIGHT_HASTE if on_fire else 1.0) * delta)
			if _stair_mat != null and not _stair_up:
				var prog: float = 1.0
				if not is_equal_approx(_stair_plane_y, _stair_over_y):
					prog = clampf((global_position.y - _stair_over_y) / (_stair_plane_y - _stair_over_y), 0.0, 1.0)
				_stair_mat.set_shader_parameter("cut_y", lerpf(_stair_cut_y, _stair_plane_y + 140.0, prog))
			if animated_sprite != null:
				animated_sprite.play("Walk")
			_update_stair_draw()
			if absf(global_position.y - _stair_plane_y) <= 0.5:
				global_position.y = _stair_plane_y
				_exit_stairwell_mode()
				state = "chase"
				return false                    # this frame: run normal AI (it chases)
			return true
	return false


func _stair_idle_behaviour(delta: float) -> void:
	# Natural, unscripted waiting: mostly stands, sometimes shuffles a step up or down its
	# stretch, sometimes swipes at nothing — picked at random on random timers, so it never
	# reads as a metronome loop. Bounded to a small band so it never wanders off the steps.
	_stair_idle_timer -= delta
	if _stair_idle_timer <= 0.0:
		var r: float = randf()
		if r < 0.5:
			_stair_idle_action = "pause"
			_stair_idle_timer = randf_range(0.8, 2.4)
		elif r < 0.68:
			_stair_idle_action = "up"
			_stair_idle_timer = randf_range(0.4, 1.1)
		elif r < 0.86:
			_stair_idle_action = "down"
			_stair_idle_timer = randf_range(0.4, 1.1)
		else:
			_stair_idle_action = "air"      # swipe at thin air
			_stair_idle_timer = randf_range(0.6, 0.9)
			if animated_sprite != null:
				animated_sprite.play("Attack")
				animated_sprite.flip_h = _stair_face_flip
	var lo: float = _stair_rest_y - _stair_bob_amp
	var hi: float = _stair_rest_y + _stair_bob_amp
	match _stair_idle_action:
		"up":
			global_position.y = maxf(global_position.y - STAIR_IDLE_SPEED * delta, lo)
			if animated_sprite != null:
				animated_sprite.play("Walk")
				animated_sprite.flip_h = _stair_face_flip
		"down":
			global_position.y = minf(global_position.y + STAIR_IDLE_SPEED * delta, hi)
			if animated_sprite != null:
				animated_sprite.play("Walk")
				animated_sprite.flip_h = _stair_face_flip
		"air":
			pass                            # let the Attack swing play out in place
		_:
			if animated_sprite != null:
				animated_sprite.play("Idle")
				animated_sprite.flip_h = _stair_face_flip
	_update_stair_draw()


func be_distracted(pos: Vector2, duration: float = 6.0) -> void:
	if riser_phase != "":
		if riser_phase == "lying" and not riser_scripted:   # the can wakes it; it gets up rather than wandering off lying down
			riser_phase = "twitch"
			_riser_t = 0.0
		return
	if is_dead or state in ["hit", "recovering", "knockdown"]:
		return
	is_distracted = true
	distraction_target = pos
	distraction_timer = duration
	alert_timer = 0.0  # the can wins over prior gunfire/sight aggro
	state = "distracted"
	animated_sprite.play("Walk")


func break_distraction() -> void:
	# A loud enough noise (running, forcing a door, gunfire — see emit_noise)
	# snaps a can-distracted zombie back onto the player. Quiet movement won't.
	if not is_distracted:
		return
	is_distracted = false
	distraction_timer = 0.0
	state = "chase"
	animated_sprite.play("Walk")

# ITS VOICE (scripts/enemy_voice.gd: what each kind sounds like, and who may cut whom off). Off-screen presence: the player HEARS it before seeing it (docs/SOUND_STEALTH.md: this is why a
# roaming listen isn't needed).
var moan_player: AudioStreamPlayer2D = null       # its mouth
var moan_timer: float = 0.0
var voice_pitch: float = 1.0                      # each body its own, so a crowd never choruses
var voice_kind: String = ""
var voice_moment: String = ""                     # what it said last, and when
var voice_ms: int = -100000


# A breach room's LEADER (owner round 21) that isn't a big zombie — a crawler, a long-arm, a spitter:
# twice its type's HP, carries the room's key, a darker, bloodier look. Call after it's in the tree.
func make_breach_leader(key_target: String) -> void:
	drops_key = key_target != ""
	key_target_apartment = key_target
	max_hp *= WorldState.BREACH_LEADER_HP_MULT
	current_hp = max_hp
	add_to_group("breach_leader")
	modulate = Color(0.95, 0.72, 0.68)


## ONE OF A BREACH'S (round 88, docs/ENEMY_TUNING.md "The breach onslaught"; room.gd `_onslaught_tick`): tougher than its kind, gets up when it is knocked down instead of sometimes dying of it, and hurries while the
## player is still a way off. `rush` is its pace across the room (1 = its own).
var BREACH_HP := 1
var breach_body := false
var rush := 1.0


func make_breach_body() -> void:
	breach_body = true
	max_hp += BREACH_HP
	current_hp = max_hp


func _pace() -> float:
	return rush if rush > 1.0 and is_instance_valid(player) and absf(player.global_position.x - global_position.x) > WorldState.BREACH_RUSH_TO else 1.0


## A REVENANT (WorldState "REVENANTS"): a resident the player killed, back a run later — faster and
## tougher than its kind. Called after _ready (its kind has set SPEED / max_hp). Health rounds UP, so a
## 1-hp crawler comes back with 2.
func make_revenant() -> void:
	SPEED *= WorldState.REVENANT_SPEED_MULT
	max_hp = int(ceil(max_hp * WorldState.REVENANT_HP_MULT))
	current_hp = max_hp
	add_to_group("revenant")


## A noise reached me. With a `source` (WorldState.emit_noise passes it) I go and INVESTIGATE the spot — I don't
## learn where the player is. Without one (the dead mustered at a pried stairwell, a pull from above) I know, as before.
func alert_to_noise(duration: float = 6.0, source: Vector2 = Vector2.INF) -> void:
	var was_active := alert_timer > 0.0
	alert_timer = max(alert_timer, duration)
	if source.is_finite():
		if not was_active:
			_alert_positional = true
		EnemyMind.hear(self, source.x)
	else:
		_alert_positional = false

## Spitters shoot at the player only; every other type will bite a survivor that is the nearer meal.
func allows_survivor_prey() -> bool:
	return true


# ---------------------------------------------------------------------------------------------
# A RISER (owner round 22 — "if we have dead neighbours, maybe we can watch some of them get up and
# be enemies too? Like our neighbour in the tutorial… get up and reanimate as player gets closer").
# room.gd lays one where a flat's story left its body (WorldState.apartment_riser): on its back,
# stiff, no body collision, no AI, no moans. When the player comes near — or it's hit, shoved,
# distracted, or a loud noise goes off — it twitches, then sits up all of a piece (the old horror-film
# sit-up), draws its feet in, stands, and comes for you. DRAWN since round 59 (the art's "Rise" strip,
# tools/art/creatures.py husk_rise: lying, two twitches, then the getting up); before that the standing
# picture was turned on its side and squashed, and the pixels with it. Never stuck: each of those wakes it, a hit or a shove brings
# it up at once, and it's never remembered lying down (a dormant riser isn't recorded, so it lies
# there again on return; a risen one is remembered standing, like any other).
# ---------------------------------------------------------------------------------------------
const RISER_HEELS := 73.0         # lying on its front, its toes are this far behind where it will stand (and its fingers 75 in front of it: creatures_moved.py LIES)
const RISER_FEET := 49.0          # origin → feet (collision-bottom), measured (docs/Y_PLANES.md)
const RISE_ANIM := "Rise"
const RISE_FIRST := 3             # the strip's first frame of getting up: 0 is lying there, 1 and 2 a twitch
const RISER_RANGE := 105.0        # |dx| that stirs it (+ a seeded jitter)
const RISER_RISE_TIME := 1.3
const TUTORIAL_RISE_TIME := 2.8      # the tutorial neighbour: slow enough to WATCH her get up
const TUTORIAL_TWITCH_TIME := 1.6
const RISER_WAKE_LINES := ["It's moving.", "...That one's not dead.", "It's getting up."]
var riser_phase: String = ""      # "" | "lying" | "twitch" | "rise"
var riser_scripted: bool = false  # the tutorial neighbour: it never wakes on its own — room.gd calls tutorial_wake()
var _riser_rise_time := RISER_RISE_TIME
signal rose                       # it is on its feet (a riser finished getting up)
var _riser_dir := 1.0             # the way its head lies (+1 = +x)
var _riser_t := 0.0
var _riser_range := RISER_RANGE
var _riser_twitch := 0.7
var _riser_dy := 0.0              # lying this far off its standing line (the art's spot); 0 once up
var _riser_pos0 := Vector2.ZERO


func start_riser(head_dir: float, seed_text: String, lie_dy: float = 0.0) -> void:
	if animated_sprite == null or is_dead:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	riser_phase = "lying"
	_riser_dir = 1.0 if head_dir >= 0.0 else -1.0
	_riser_range = RISER_RANGE + rng.randf_range(-35.0, 25.0)
	_riser_twitch = rng.randf_range(0.45, 1.2)
	_riser_dy = clampf(lie_dy, -24.0, 12.0)
	_riser_pos0 = animated_sprite.position
	state = "dormant"
	velocity = Vector2.ZERO
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	z_index = 0                                   # on the floor, under the living
	animated_sprite.stop()
	animated_sprite.flip_h = _riser_dir < 0.0     # (it lies on its front, its head the way it will face: round 89)
	_riser_pose(1.0, 0.0)
	add_to_group("riser")


func is_riser_down() -> bool:
	return riser_phase == "lying" or riser_phase == "twitch"


## k = 1 lying .. 0 upright; jerk = how far a twitch has gone (0..1).
func _riser_pose(k: float, jerk: float) -> void:
	if animated_sprite.animation != RISE_ANIM:
		animated_sprite.animation = RISE_ANIM
	var up: int = animated_sprite.sprite_frames.get_frame_count(RISE_ANIM) - RISE_FIRST
	if k >= 1.0:
		animated_sprite.frame = 0 if jerk < 0.25 else (1 if jerk < 0.75 else 2)
	else:
		animated_sprite.frame = RISE_FIRST + clampi(int((1.0 - k) * float(up)), 0, up - 1)
	animated_sprite.position = _riser_pos0 + Vector2(0.0, _riser_dy * k)


func _riser_tick(delta: float) -> void:
	_riser_t += delta
	match riser_phase:
		"lying":
			if player == null or not is_instance_valid(player):
				player = get_tree().get_first_node_in_group("player")
			var near: bool = is_instance_valid(player) and ENEMY_PLANE.same_plane(self, player) \
				and absf(player.global_position.x - global_position.x) < _riser_range
			if not riser_scripted and (near or alert_timer > 0.0):
				riser_phase = "twitch"
				_riser_t = 0.0
		"twitch":
			# a few jerks of a hand, not all of them as big, still between
			var beat := fmod(_riser_t, 0.34)
			var big := int(_riser_t / 0.34) % 3 != 1
			_riser_pose(1.0, 0.0 if beat > 0.15 else (1.0 if big and beat > 0.05 and beat < 0.11 else 0.5))
			if _riser_t >= _riser_twitch:
				_riser_begin_rise()
		"rise":
			var k := clampf(_riser_t / _riser_rise_time, 0.001, 1.0)
			_riser_pose(1.0 - k, 0.0)                        # (slow off the floor, slow into place: the drawing's own timing, RISE_KEYS)
			if k >= 1.0:
				_riser_up()


func _riser_begin_rise() -> void:
	riser_phase = "rise"
	_riser_t = 0.0
	EnemyVoice.arrive(self, 0.8)
	if not riser_scripted and is_instance_valid(player) and absf(player.global_position.x - global_position.x) < 260.0:
		HUD.show_feedback(RISER_WAKE_LINES[posmod(hash(spawn_key), RISER_WAKE_LINES.size())])


## Up: an ordinary zombie from here on, coming for you (passable until you're clear — never lodges you).
func _riser_up() -> void:
	if riser_phase == "":
		return
	riser_phase = ""
	_riser_dy = 0.0
	_riser_pose(0.0, 0.0)
	animated_sprite.position = _riser_pos0
	remove_from_group("riser")
	z_index = 1
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	passable_to_player = false
	_make_passable_to_player()
	state = "chase"
	alert_timer = maxf(alert_timer, 8.0)
	animated_sprite.play("Walk")
	rose.emit()


## THE TUTORIAL WAKE (owner round 36c): the neighbour lies on the floor like one of the flats' dead until room.gd's scripted
## scene says so — then a long, clearly visible twitch and a slow, stiff rise (the ordinary riser's 0.7 s / 1.3 s was too quick
## to see). She comes up as the scripted neighbour (slow approach, 2-hit death).
func tutorial_wake() -> void:
	if riser_phase != "lying":
		return
	tutorial_frozen = false
	_riser_rise_time = TUTORIAL_RISE_TIME
	_riser_twitch = TUTORIAL_TWITCH_TIME
	riser_phase = "twitch"
	_riser_t = 0.0

func _ready() -> void:
	# ACTOR LAYER: player + enemies render one z-layer above the corridor
	# backdrop (walls, static doors, the merchant's elevator doors, and any
	# future dynamic door art at z 0), so nothing on the wall ever clips over
	# a living body. Backdrop stays at z 0; actors at z 1.
	z_index = 1
	animated_sprite = $AnimatedSprite2D
	animated_sprite.play("Idle")
	EnemyFeet.lift_sprite(self, animated_sprite)   # drawn feet on the player's line, alive or dead (round 33)
	GroundShadow.attach(self, animated_sprite)     # the contact shadow under the feet (scripts/ground_shadow.gd)
	ai_tell = AiTell.attach(self, TELL_LIFT, animated_sprite)    # over the DRAWN head (TELL_LIFT is only the fallback for art that cannot be read)
	player = get_tree().get_first_node_in_group("player")
	base_walk_y = global_position.y
	add_to_group("zombie")
	_set_hp_from_floor()
	_register_zombie_exceptions()
	moan_player = EnemyVoice.open(self)

func _register_zombie_exceptions() -> void:
	# Swarm fix: zombies ignore collisions with each other (mutually), so a group
	# converges and overlaps instead of queueing behind the front one. No layer or
	# mask changes anywhere — walls, player, doors, stairs all untouched.
	for other in get_tree().get_nodes_in_group("zombie"):
		if other != self and other is PhysicsBody2D:
			add_collision_exception_with(other)
			other.add_collision_exception_with(self)

func _make_passable_to_player() -> void:
	# A staggered/knocked-down zombie stops blocking the player, so the push
	# mechanic lets you shove past. Uses collision exceptions, not layers.
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	# Only a physics body can take a collision exception (a scene/test may put a plain node in
	# the player group) — and never a freed one.
	if is_instance_valid(player) and player is PhysicsBody2D and not passable_to_player:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
		passable_to_player = true

func _try_resolidify() -> void:
	if is_instance_valid(player) and player.get("is_rolling") == true:
		return          # a rolling player passes through everything (player.gd: the dive roll)
	# Restore solidity only once the player is clear, so the zombie never
	# re-solidifies while overlapping the player (which would jam both bodies).
	# Different planes (room floor vs balcony) never collide — the lines overlap in space.
	if is_instance_valid(player) and not ENEMY_PLANE.same_plane(self, player):
		_make_passable_to_player()
		return
	if on_fire:
		_make_passable_to_player()   # burning enemies stay passable so a fire cluster can't wall the player
		return
	if not passable_to_player or not is_instance_valid(player) or not (player is PhysicsBody2D):
		return
	# Re-solidify only once the player is HORIZONTALLY clear of my body — a flat 26px
	# center distance re-solidified while a WIDE body (the crawler is 80px wide) still
	# overlapped the player, and the physics engine then hard-separated them; with the
	# player's Y pinned that ejection shoved it sideways and could lodge it (a softlock).
	# Clear = my half-width + the player's half-width + margin, measured on X only.
	if absf(global_position.x - player.global_position.x) > _resolidify_clearance():
		remove_collision_exception_with(player)
		player.remove_collision_exception_with(self)
		passable_to_player = false


func _resolidify_clearance() -> float:
	# Horizontal gap at which my collision shape and the player's are guaranteed apart.
	var half := 20.0
	var cs = get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape != null:
		var shp = cs.shape
		if shp is RectangleShape2D:
			half = shp.size.x * 0.5
		elif shp is CapsuleShape2D or shp is CircleShape2D:
			half = shp.radius
	return half + 13.0 + 8.0    # + player capsule half-width (13) + margin

func _set_hp_from_floor() -> void:
	var floor_num = hp_floor if hp_floor >= 0 else WorldState.current_floor
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + str(global_position) + str(floor_num))
	var base = lerp(7.0, 1.0, float(floor_num - 1) / 29.0)
	var variance = rng.randi() % 3 - 1
	max_hp = clamp(int(base) + variance, 1, 8)
	current_hp = max_hp

func receive_push(force: float) -> void:
	if riser_phase != "":
		_riser_up()
	if stair_mode:
		_exit_stairwell_mode()   # a shove pulls it off the stairs into normal handling
	# Already reeling from a PUSH → no re-push. A hurt stun (a blow just landed) CAN be shoved —
	# that's how a Home Run / shove mod follows its own hit.
	if (state == "hit" and not _hurt_stun) or state == "recovering" or state == "knockdown" or is_dead:
		return
	_hurt_stun = false
	velocity.x = clamp(force, -200.0, 200.0)
	state = "hit"
	state_timer = HIT_DURATION
	animated_sprite.play("Hit")
	_make_passable_to_player()


## How far from the player's centre I can actually HURT them right now (my reach plus the extra my crowd rank gives).
## The player's push uses it: anything that can strike you can be shoved (owner round 36e — a body standing back in a
## crowd hit from beyond the shove's own reach, so push alone could never touch it).
func strike_reach() -> float:
	if not is_instance_valid(player):
		return _attack_reach()
	return _attack_reach() + ENEMY_CROWD.reach_bonus(ENEMY_CROWD.rank(self, player))


## Already reeling from a push (receive_push would ignore another): a shove aimed here is wasted.
func push_spent() -> bool:
	return (state == "hit" and not _hurt_stun) or state == "recovering" or state == "knockdown" or is_dead


## The player shouldered a shove into the line I'm standing in: I'm not shoved or stunned, but for now I don't wall them in
## (the usual "passable until the player is clear" rule re-solidifies me once they are past).
func make_way() -> void:
	if is_dead or riser_phase != "" or stair_mode:
		return
	_make_passable_to_player()


func tutorial_release() -> void:
	# room.gd releases the frozen neighbour into its slow approach.
	tutorial_frozen = false


func tutorial_stagger() -> void:
	# The scripted push: a real knockback (so the shove visibly connects even
	# if the player's own push whiffed on range), then a double-length recover,
	# then the slow shamble. Passable while staggered so the player can slip by.
	if state != "hit" and player != null:
		# The player's _do_push didn't reach it — apply the shove ourselves.
		var push_dir = signf(global_position.x - player.global_position.x)
		velocity.x = (push_dir if push_dir != 0.0 else 1.0) * 180.0
		state = "hit"
		state_timer = HIT_DURATION
		animated_sprite.play("Hit")
	tutorial_long_recover = true
	tutorial_shamble = true
	_make_passable_to_player()


# ENEMY REACH, measured like the player's melee (player._do_melee_attack): HORIZONTAL distance with
# a vertical plane tolerance — never the euclidean distance between ORIGINS, which folds the rigs'
# inherent origin gap (player 386 vs standard 370 / others 374) into every check and quietly cut
# each enemy's reach. And never shorter than CONTACT: a wide body (the 80px crawler) is stopped by
# collision 53px from the player, so a 30px centre-to-centre range meant it could NEVER hit a solid
# player. Reach = max(designed ATTACK_RANGE, contact + the standard's own 7px past contact).
const PLANE_REACH_TOLERANCE := 48.0   # same as the player's MELEE_PLANE_TOLERANCE
const PLAYER_HALF_WIDTH := 13.0       # the player's capsule radius
const REACH_PAST_CONTACT := 7.0       # a body's floor: its contact (radius + the player's 13) + 7 past it

func is_hurt() -> bool:
	return hurt_timer > 0.0 or state == "knockdown"


## A blow that only LOOKS like one (a survivor's — scripts/ally_combat.gd `performative`): the white blink for a beat and
## nothing else. No damage, no stun, no knock-down, no noise: the dead one goes on with whatever it was doing, so a fight
## around a survivor stays a lively scuffle instead of a stun-lock, and nothing it does changes what is alive.
func show_hit() -> void:
	if is_dead or stair_mode or riser_phase != "":
		return
	ENEMY_HURT.blink(self, SHOW_HIT_TIME)


func place_on_balcony(cx: float, floor_y: float) -> void:
	ENEMY_PLANE.place(self, cx, floor_y)


func _body_half_width() -> float:
	var cs = get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape != null:
		if cs.shape is RectangleShape2D:
			return cs.shape.size.x * 0.5
		if cs.shape is CapsuleShape2D or cs.shape is CircleShape2D:
			return cs.shape.radius
	return 10.0

func _reach_to_player() -> float:
	# Horizontal gap to the player, or INF when they're genuinely off this plane (the other side of
	# the balcony line, or mid-step between the two).
	if not is_instance_valid(player):
		return INF
	if not ENEMY_PLANE.same_plane(self, player):
		return INF
	if absf(player.global_position.y - global_position.y) > PLANE_REACH_TOLERANCE:
		return INF
	return absf(player.global_position.x - global_position.x)

# --- its turn in a crowd (enemy_crowd.gd "TAKING TURNS") ---
## Does it take turns with the others at all? (A plant spits from across the room on its own cycle.)
func keeps_turn() -> bool:
	return true


## The seconds after it begins its attack at which each blow of it lands.
func swing_blows() -> Array:
	return [ATTACK_WIND]


## The seconds until each blow it has already begun comes down (none when it is not mid-swing).
func blows_due() -> Array:
	return [state_timer] if state == "attack" else []


func _attack_reach() -> float:
	return maxf(ATTACK_RANGE, _body_half_width() + PLAYER_HALF_WIDTH + REACH_PAST_CONTACT) + _reach_bonus()


## How far from the player's centre this body STRIKES (the public form of `_attack_reach`; `strike_reach` below is the player's SHOVE range, a different thing). A flat's wall clamp reads it
## so a player standing at an end is never out of reach of what is after them (`Room._contain_the_dead`).
func attack_reach() -> float:
	return _attack_reach()


## The descent ramp's extra reach for the floor this body belongs to (the floor it was seeded on - a pan backdrop's frozen dead read their own).
## The spitter overrides it to 0: its ATTACK_RANGE is a 300 px SPIT range, not a melee reach.
func _reach_bonus() -> float:
	return WorldState.reach_bonus_for(hp_floor if hp_floor >= 0 else WorldState.current_floor)


# The MOMENT an attack lands (end of the attack windup). Overridable: the standard
# (and crawler / long-arm) strike in melee; the spitter overrides this to launch a
# projectile instead. Base = a melee hit if the player is still within reach.
func _deliver_attack(distance: float) -> void:
	Foley.at(get_parent(), "claw", global_position, -12.0)          # its arm through the air, whether or not it finds anybody
	if distance <= _attack_reach() + _crowd_bonus:
		if player and player.has_method("receive_hit"):
			var hit: int = ATTACK_DAMAGE * (2 if on_fire else 1)
			if tutorial_mercy and WorldState.player_health >= TUTORIAL_MERCY_HEALTH:
				hit = 0
			if player.receive_hit(hit):
				EnemyVoice.blow(player, hit)


func receive_damage(amount: int, damage_type: String) -> void:
	if riser_phase != "":
		_riser_up()              # hit where it lies: it's up NOW (a kill never leaves it half-risen)
	if stair_mode:
		_exit_stairwell_mode()   # a hit pulls it off the stairs; it's never unkillable
	# NOT immune while knocked down (it used to shrug off every hit for 3s) — a hit always lands.
	if is_dead:
		return
	# Scripted combat: no luck. Exactly two golf-club hits put the neighbour
	# down, no knockdown/instakill rolls, whatever the weapon's raw damage.
	if tutorial_scripted:
		tutorial_hits += 1
		if tutorial_hits >= TUTORIAL_HITS_TO_DIE:
			_die()
		else:
			ENEMY_HURT.blink(self, HURT_TIME)
			state = "hit"
			state_timer = HIT_DURATION
			animated_sprite.play("Hit")
			EnemyVoice.say(self, "hurt")
		return
	current_hp -= amount
	if current_hp <= 0:
		if damage_type == "blade":
			var rng = RandomNumberGenerator.new()
			rng.seed = hash(str(WorldState.master_seed) + str(global_position) + str(Time.get_ticks_msec()))
			if rng.randf() < 0.6:
				_die()
				return
			else:
				current_hp = 1
		else:
			_die()
			return
	_hurt()
	if damage_type == "bludgeon" and state != "knockdown":
		var rng = RandomNumberGenerator.new()
		rng.seed = hash(str(WorldState.master_seed) + str(global_position) + str(Time.get_ticks_msec()))
		if rng.randf() < 0.55:
			_knockdown()
			return


# A hit that didn't kill: blink white and stagger — no attacking for HURT_TIME, passable like a
# pushed enemy. A knocked-down enemy stays down (its own timer), still blinking, still hittable.
func _hurt() -> void:
	hurt_timer = HURT_TIME
	ENEMY_HURT.blink(self, HURT_TIME)
	EnemyVoice.say(self, "hurt")
	_make_passable_to_player()
	if state == "knockdown":
		return
	state = "hit"
	_hurt_stun = true
	state_timer = HURT_TIME
	velocity.x = 0.0
	animated_sprite.play("Hit")

func _knockdown() -> void:
	state = "knockdown"
	state_timer = KNOCKDOWN_DURATION if not breach_body else BREACH_KNOCKDOWN
	velocity.x = 0
	animated_sprite.play("Hit")
	_make_passable_to_player()

func _exit_tree() -> void:
	# A riser still lying there is never remembered: it's lying there again on return. One getting up
	# is remembered standing.
	if is_riser_down():
		return
	if riser_phase == "rise":
		_riser_up()
	# Leaving this floor (stairs, apartment door, save/quit): remember where I am,
	# facing which way, how hurt — so returning doesn't reset me to my seeded
	# spawn. record_zombie skips the dead (killed_zombies has those), keyless, and
	# pan-backdrop scenery. Guard the autoload in case this fires during shutdown.
	# It FOLLOWED the player off this floor (captured as a cross-floor follower): it's
	# gone from here, so do not leave a memory of it on this floor.
	if left_floor:
		return
	# NEVER record a stair enemy that's still on the steps at its mid-shaft y — it would
	# come back as a plain zombie floating in the air, solid, and lodge the player. Snap
	# it to the stand line so it's remembered standing on the corridor. (An already-
	# emerged one is on the floor; the restore path also re-grounds stair enemies.)
	if stair_mode:
		# A staircase enemy still on the steps isn't remembered at all (round 33): it's still on the stairs — seen from the floor
		# above in the shaft or from below on the flight — and is seeded there again. Recording it "standing on the corridor"
		# made it appear on one floor while the other still showed it on the stairs.
		if is_in_group("stair_enemy"):
			return
		global_position.y = _stair_plane_y
	if is_instance_valid(WorldState):
		WorldState.record_zombie(self)


func _die() -> void:
	if ai_tell != null and is_instance_valid(ai_tell):
		ai_tell.clear()
	prey = null
	if riser_phase != "":
		_riser_up()
	is_dead = true
	EnemyVoice.say(self, "death")
	Foley.fall(self)
	_fall_off_the_stairs()
	ENEMY_PLANE.lay_down(self)
	WorldState.note_kill()          # journal stat: enemies felled this run
	if is_inside_tree():
		get_tree().call_group("survivor", "on_dead_down", self)     # a defender fighting nearby has been helped (Survivor.on_dead_down)
	# A follower that dies breaks the chase chain; make sure it's never left dangling as
	# the in-transit reference either.
	if is_follower:
		if is_instance_valid(WorldState) and WorldState.follower_node == self:
			WorldState.follower_node = null
		if is_instance_valid(WorldState):
			WorldState.follower_streak = 0
	if on_fire:                    # died alight → the corpse smoulders (smoke, not flame)
		var sm = BODY_SMOKE.new()
		sm.position = Vector2(0, -6)
		add_child(sm)
	on_fire = false                # the flames go out the instant it dies (clears the fx)
	state = "dead"
	velocity.x = 0
	z_index = 0                    # drop to the FLOOR layer — a corpse must lie UNDER the
								   # living (player/enemies at z1), never over the player's legs
	animated_sprite.play("Death")
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	if spawn_key != "" and not WorldState.killed_zombies.has(spawn_key):
		var rests := _resting_place()
		WorldState.killed_zombies[spawn_key] = {
			"x": snappedf(float(rests["x"]), 1.0),
			"y": snappedf(float(rests["y"]), 1.0),
			"floor": int(rests["floor"]),
			"scene": WorldState.world_scene_of(self),   # the floor it's IN, not current_scene
			"apartment_id": WorldState.current_apartment_id,
			"type": corpse_kind
		}

	# Tutorial neighbour yields the 3002 key on death (its scripted reward);
	# it doesn't also roll the random consumable drop.
	if drops_key and key_target_apartment != "" and not key_dropped:
		key_dropped = true
		_drop_key()
		await animated_sprite.animation_finished
		animated_sprite.pause()
		_vanish_later()
		return

	# Tutorial corridor zombie: guaranteed cash instead of the random roll.
	if tutorial_cash_drop > 0:
		_drop_tutorial_cash()
		await animated_sprite.animation_finished
		animated_sprite.pause()
		_vanish_later()
		return

# Roll for loot drop — 18% chance, consumables only. REGISTERED at the rested floor position (not the
# zombie's origin, which hung the item in the air on re-entry) and tossed out of the corpse to land on it.
	var feet_y := _drop_feet_y()
	var rest := Vector2(global_position.x, feet_y - WORLD_DROP.REST_LIFT)
	var loot: Dictionary = WorldState.roll_zombie_loot(rest, WorldState.current_floor, WorldState.world_scene_of(self)) if rolls_loot else {}
	if not loot.is_empty():
		var drop_scene = preload("res://scenes/world_drop.tscn")
		var drop = drop_scene.instantiate()
		drop.item_id = String(loot["id"])
		drop.drop_key = String(loot["key"])
		get_parent().add_child(drop)
		# Fly out of the corpse, bounce, and settle on the floor near it (not floating).
		drop.toss(Vector2(global_position.x, _drop_line_y()), feet_y, 1.0 if randf() < 0.5 else -1.0)
 
	await animated_sprite.animation_finished
	animated_sprite.pause()
	_vanish_later()


## A body lies where it fell for CORPSE_LINGER seconds, then goes. A plain signal connection, NOT
## `await …timeout`: a coroutine still waiting on a SceneTreeTimer when the game quits leaks that
## timer (and everything its locals hold) — Godot prints it as "ObjectDB instances leaked at exit".
## The connection dies with the body, exactly as the old coroutine did.
func _vanish_later() -> void:
	get_tree().create_timer(CORPSE_LINGER).timeout.connect(queue_free)


func _drop_tutorial_cash() -> void:
	# Register the drop (for persistence) AND spawn the visible pickup now —
	# same pattern the big zombie uses for its cash bundle. Persist at the RESTED floor
	# position so a re-entry loads it on the floor (not floating), then toss the live one.
	var feet := _drop_feet_y()
	var rest = Vector2(global_position.x, feet - WORLD_DROP.REST_LIFT)
	var cash_key: String = WorldState.add_world_drop("033", rest, WorldState.current_floor, {"amount": tutorial_cash_drop})
	var drop = preload("res://scenes/world_drop.tscn").instantiate()
	drop.item_id = "033"
	drop.amount = tutorial_cash_drop
	drop.drop_key = cash_key
	get_parent().add_child(drop)
	drop.toss(global_position, feet, 1.0 if randf() < 0.5 else -1.0)
	HUD.show_feedback("It was carrying cash — grab it.")


const WORLD_DROP := preload("res://scripts/world_drop.gd")   # for REST_LIFT (rest position)


func _drop_line_y() -> float:
	# The body's own line - or, killed on the stairs, the landing's: what it carried is never lost down a shaft or left hanging over the steps.
	return _stair_plane_y if _stair_drop != "" else global_position.y


func _drop_feet_y() -> float:
	# The floor line this rig's feet rest on (collision-bottom) — where a drop should settle.
	var cs = get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape is CapsuleShape2D:
		return _drop_line_y() + cs.position.y + (cs.shape as CapsuleShape2D).height * 0.5
	if cs != null and cs.shape is RectangleShape2D:
		return _drop_line_y() + cs.position.y + (cs.shape as RectangleShape2D).size.y * 0.5
	return _drop_line_y() + 49.0


func _drop_key() -> void:
	var added = WorldState.add_key_to_inventory(key_target_apartment)
	if added:
		HUD.show_feedback(WorldState.key_display(key_target_apartment) + " found!")
	else:
		# Full pockets: the key lands LIVE on the floor by the corpse (it was only registered, mid-air,
		# with no pickup — invisible until re-entry; the tutorial's 3002 key gates the stairs).
		var feet := _drop_feet_y()
		var dk: String = WorldState.add_world_drop(WorldState.key_item_for(key_target_apartment), Vector2(global_position.x, feet - WORLD_DROP.REST_LIFT),
			WorldState.current_floor, {"target_apartment": key_target_apartment, "scene": WorldState.world_scene_of(self)})
		var kd = preload("res://scenes/world_drop.tscn").instantiate()
		kd.item_id = WorldState.key_item_for(key_target_apartment)
		kd.target_apartment = key_target_apartment
		kd.drop_key = dk
		get_parent().add_child(kd)
		kd.toss(global_position, feet, 1.0)
		HUD.show_feedback("Key dropped nearby — inventory full.", true)


func receive_hit_from_gun(outcome: String) -> void:
	if is_dead:
		return
	if stair_mode:
		_exit_stairwell_mode()   # shot on the stairs → drops onto the corridor, killable
	match outcome:
		"headshot":
			_die()
		"body":
			receive_damage(2, "bullet")
		"miss":
			pass

## Hook for enemy TYPES with their own tactics (spitter kiting, crawler pounce): called each frame the
## enemy is in chase/idle with a live player, BEFORE the standard approach/attack choice. Return true if it
## handled the frame (it must then set velocity + animation itself); the base returns false = no change.
func _ai_override(_reach: float, _distance: float, _detection: float) -> bool:
	return false


# WALK CADENCE (owner 2026-11-21, the motion review): every kind's Walk plays at one fixed rate, but the kinds move at 15-40 px/s, so the feet slid (a standard's
# planted foot is dragged ~1.5x too fast, a long arm's ~4x). The Walk now plays at the rate its drawn stride covers the ground at the speed the body is really going:
# speed_scale = |velocity.x| / WALK_DESIGN_SPEED (the speed the drawing's stride is right for: 2 x stride x scale / 1.33 s), clamped. Slower = a slower shamble, a surge = quicker steps.
var WALK_DESIGN_SPEED := 24.0         # (its prowl: a planted hand goes back 2.5 px a frame at 9 frames a second)
var SYNC_CADENCE := true               # false for a kind that sets its own rate (the blob's hump, the flyer's shiver)
var _cadence_set := false


func _sync_walk_cadence() -> void:
	if animated_sprite == null or is_dead:
		return
	if not SYNC_CADENCE or stair_mode or tutorial_scripted or str(get("wall_mode")) not in ["", "<null>"]:
		return
	if animated_sprite.animation == "Walk":
		animated_sprite.speed_scale = clampf(absf(velocity.x) / WALK_DESIGN_SPEED, 0.3, 2.4)
		_cadence_set = true
	elif _cadence_set:
		animated_sprite.speed_scale = 1.0              # an Attack / Hit / Idle plays at its own rate
		_cadence_set = false


func _physics_process(delta: float) -> void:
	if is_dead:
		_stair_drop_tick(delta)
		return

	if riser_phase != "":
		_riser_tick(delta)       # lying there / getting up: no AI, no moaning (it's one of the dead)
		if alert_timer > 0:
			alert_timer -= delta
		return

	if alert_timer > 0:
		alert_timer -= delta
		if alert_timer <= 0:
			_alert_positional = false
	_spread_cd = maxf(0.0, _spread_cd - delta)

	EnemyVoice.tick(self, delta)
	EnemySteps.tick(self, delta, voice_pitch * 0.9, EnemySteps.DEFAULT_DB, "slither" if EnemyVoice.kind_of(self) in Foley.WET.slice(0, 3) else "")

	# Stairwell horde: while idle up in the shaft, run the shuffle/slice; it returns
	# false the frame it commits to coming down, so normal AI takes over seamlessly.
	if stair_mode and _stair_tick(delta):
		move_and_slide()
		return
	_stair_settle_tick(delta)

	if hurt_timer > 0.0:
		hurt_timer -= delta
	blow_ago += delta
	# The balcony plane: a step up/down owns the frame; otherwise keep other-plane bodies apart.
	if ENEMY_PLANE.tick(self, delta):
		return
	if is_instance_valid(player) and not ENEMY_PLANE.same_plane(self, player):
		_make_passable_to_player()

	FireSense.before(self, delta)

	match state:
		"knockdown":
			velocity.x = 0
			state_timer -= delta
			if state_timer <= 0:
				var rng = RandomNumberGenerator.new()
				rng.seed = hash(str(WorldState.master_seed) + str(global_position) + str(Time.get_ticks_msec()))
				if breach_body or rng.randf() < 0.6:
					state = "chase"
					animated_sprite.play("Walk")
				else:
					_die()
		"hit":
			velocity.x *= PUSH_FRICTION
			state_timer -= delta
			if state_timer <= 0:
				_hurt_stun = false
				state = "recovering"
				# Scripted push: double-length recover so the player can turn
				# and start searching before the shamble begins.
				state_timer = TUTORIAL_PUSH_FREEZE if tutorial_long_recover else RECOVER_DURATION
				tutorial_long_recover = false
				animated_sprite.play("Idle")
		"recovering":
			velocity.x = move_toward(velocity.x, 0, SPEED)
			state_timer -= delta
			if state_timer <= 0:
				state = "chase"
		"attack":
			velocity.x = 0
			state_timer -= delta
			if state_timer <= 0:
				var at_player := not EnemyMind.prey_is_ally(self)
				if not at_player:
					EnemyMind.deliver_ally_attack(self, ATTACK_DAMAGE * (2 if on_fire else 1))   # the bite was for a survivor
				else:
					_deliver_attack(_reach_to_player())
				blow_ago = 0.0
				state = "chase"
				if at_player and keeps_turn() and not tutorial_scripted:
					animated_sprite.speed_scale = 1.0          # the strip plays on: its arms come back (FOLLOW_THROUGH, below)
				else:
					animated_sprite.play("Walk")
		"distracted":
			_try_resolidify()
			distraction_timer -= delta
			if distraction_timer <= 0.0:
				# The can's gone quiet (it despawns about now) — normal aggro
				# resumes next frame via the chase block.
				is_distracted = false
				state = "chase"
				animated_sprite.play("Walk")
			else:
				var to_can = distraction_target.x - global_position.x
				if abs(to_can) <= 20.0:
					# At the can: loiter, fixated on the sound. The player walking
					# up does NOT pull it back — only a loud noise does.
					velocity.x = 0
					animated_sprite.flip_h = distraction_target.x < global_position.x
					animated_sprite.play("Idle")
				else:
					var dir = signf(to_can)
					velocity.x = dir * SPEED
					animated_sprite.flip_h = dir < 0
					animated_sprite.play("Walk")
		"chase", "idle":
			_try_resolidify()
			# Scripted zombie: stays put until the script releases it, then
			# closes in at a slow, telegraphed pace so the player can scavenge.
			# With a hold point set it first walks THERE (arriving on scene),
			# then waits facing the player — visible menace, held at distance.
			if tutorial_scripted and tutorial_frozen:
				if tutorial_hold_x >= 0.0 and absf(global_position.x - tutorial_hold_x) > 6.0:
					var hold_dir = signf(tutorial_hold_x - global_position.x)
					velocity.x = hold_dir * SPEED
					animated_sprite.flip_h = hold_dir < 0
					animated_sprite.play("Walk")
				else:
					velocity.x = 0
					if player == null:
						player = get_tree().get_first_node_in_group("player")
					if player != null:
						animated_sprite.flip_h = player.global_position.x < global_position.x
					animated_sprite.play("Idle")
				move_and_slide()
				return
			if player == null:
				player = get_tree().get_first_node_in_group("player")
			if player != null:
				# Scripted neighbour: normal pace on the first advance (menace),
				# slow shamble after the push (paced for the three searches).
				var move_speed = SPEED * _pace()
				if tutorial_scripted and tutorial_shamble:
					move_speed = TUTORIAL_SHAMBLE_SPEED
				var distance = global_position.distance_to(player.global_position)
				# A noise that carried its source (_alert_positional) tells me WHERE, not who/where-now: my sight stays
				# normal and I go and look (EnemyMind). Only a source-less alert still means "I know".
				# (My sight reaches as far as the LIGHT ON THEM lets it: less into the dark, further to a lit torch — Stealth.sight_scale, 1.0 whenever they are plainly lit.)
				var effective_detection = DETECTION_RANGE * Stealth.sight_scale(player) * EnemyMind.sight_scale(self) if (alert_timer <= 0 or _alert_positional) else 2000.0
				if tutorial_scripted:
					effective_detection = 2000.0  # always aware once released
				# STEALTH (docs/STEALTH_SPACES.md): a player hiding in furniture (or crouched behind cover) is simply outside my sight — whatever my alert — and a
				# search that ends at their hiding place can find them (Stealth.tick_finding).
				var concealed: bool = (not tutorial_scripted) and Stealth.sight_blocked(self, player)
				if concealed:
					effective_detection = -1.0
					if mind == "" and alert_timer > 0.0 and not _alert_positional:
						Stealth.lose_track(self, player)         # locked on with no source (a follower): it cannot find what it cannot see — it looks about where it stands
				Stealth.tick_finding(self, player, delta)
				# CROWD SPACING (enemy_crowd.gd): my rank on my side of the player sets where I stand,
				# so a pack fans out into distinct bodies; ranks 1-3 still strike from their spot.
				var reach := _reach_to_player()
				if concealed:
					reach = INF
				var crank: int = -1 if tutorial_scripted else ENEMY_CROWD.rank(self, player)
				var stand: float = ENEMY_CROWD.stand_distance(crank, _attack_reach())
				# The nearer meal: a survivor in sight and closer than the player (docs/NPC_AI.md).
				var ally: Node2D = null if tutorial_scripted else EnemyMind.pick_prey(self, DETECTION_RANGE, reach, distance <= effective_detection)
				var was_state: String = state
				if ally != null:
					EnemyMind.tick_ally(self, ally, move_speed, ATTACK_WIND)
				elif _ai_override(reach, distance, effective_detection):
					pass   # a subclass with its own tactics (spitter kiting, crawler pounce) owns this frame
				elif blow_ago < FOLLOW_THROUGH and animated_sprite.animation == &"Attack" and keeps_turn() and not tutorial_scripted:
					state = "chase"
					velocity.x = 0           # it has just struck: the end of the Attack strip plays out where it stands
				elif crank > 0 and reach < stand - CROWD_BACKOFF_SLACK:
					# too close for my place (a stack): shuffle back, still facing the player
					state = "chase"
					var face = sign(player.global_position.x - global_position.x)
					velocity.x = -face * move_speed * CROWD_BACKOFF_SPEED
					animated_sprite.flip_h = face < 0
					animated_sprite.play("Walk")
				elif reach <= _attack_reach() + ENEMY_CROWD.reach_bonus(crank) and not tutorial_scripted and not ENEMY_CROWD.my_turn(self, player):
					# In reach, and not its turn (it has just struck, or another's blow is on its way): it stands there facing them, ready.
					waited_frame = Engine.get_physics_frames()
					state = "chase"
					velocity.x = 0
					animated_sprite.flip_h = player.global_position.x < global_position.x
					animated_sprite.play("Idle")
				elif reach <= _attack_reach() + ENEMY_CROWD.reach_bonus(crank):
					_crowd_bonus = ENEMY_CROWD.reach_bonus(crank)
					state = "attack"
					state_timer = ATTACK_WIND
					# It strikes FACING them (owner 2026-12-07, from the creature GIFs: "the chimera is the wrong way round"). The flip was only ever set by the walking branches, so a body that began its swing without
					# having walked at the player - one already in reach where it stood, like a Chimera (its lash is longer than its sight), or one the player has since walked past - swung with its back to them.
					animated_sprite.flip_h = player.global_position.x < global_position.x
					animated_sprite.play("Attack")
					EnemyVoice.say(self, "strike")
				elif crank > ENEMY_CROWD.MAX_ATTACK_RANK and reach <= stand and distance <= effective_detection:
					# deep in the pack: hold my place, facing the player, until one opens up
					state = "chase"
					velocity.x = 0
					animated_sprite.flip_h = player.global_position.x < global_position.x
					animated_sprite.play("Idle")
				elif distance <= effective_detection:
					state = "chase"
					var direction = sign(player.global_position.x - global_position.x)
					velocity.x = direction * move_speed
					animated_sprite.flip_h = direction < 0
					animated_sprite.play("Walk")
				else:
					# Out of sight. If I WAS on them, go to where I last saw them and look; if I heard something, go
					# to it and look (EnemyMind); otherwise stand as before.
					if state == "chase" and _seen_valid and mind == "":
						if concealed:
							Stealth.pass_by(self, player)         # a hidden player: carry on THROUGH the place they hide, look about on the far side
						else:
							EnemyMind.lose(self)
					if not EnemyMind.idle_tick(self, delta, move_speed):
						if not FollowerExit.tick(self, delta, move_speed):         # nothing left to do near the door it came in by: it goes back out (FollowerExit)
							state = "idle"
							velocity.x = 0
							animated_sprite.play("Idle")
				# What I'm going for, and the "!" when I commit to a chase from standing.
				if ally != null:
					prey = ally
					_seen_x = ally.global_position.x          # lose a survivor and it hunts the last-seen spot too
					_seen_valid = true
				elif state == "chase" or state == "attack":
					prey = player
					_seen_x = player.global_position.x
					_seen_valid = true
					if was_state == "idle":
						EnemyMind.spotted(self, player)
				else:
					prey = null
	flank.tick(self, delta)
	FireSense.after(self, delta)
	move_and_slide()
	ENEMY_PLANE.hold(self)
	_sync_walk_cadence()

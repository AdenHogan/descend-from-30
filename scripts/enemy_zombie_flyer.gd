extends "res://scripts/enemy_zombie_standard.gd"

# The Flyer (owner 2026-11-17: "a flying enemy that hovers, moves close, moves up and down making melee hard, but gunplay can take it down, otherwise the player needs to crouch under to pass, and run away").
# Redrawn as THE SEAM in round 50u (owner 2026-12-05: "For our flyer, I really like the Seam… bits of light or lightning flash from it, and when it gets close to player it opens that vertical slice in the middle, become
# wider and shriek. And it will be full of bright colour and light, this can play with our dynamic lighting… the Seam would potentially be the only light source, and could affect a player using stealth in the dark…
# we could use the flashlight as a weapon against the Seam"). A heavy black drop that NEVER holds still, with a rift of colour-cycling light down it. docs/ENEMY_MOVEMENT.md, docs/TORCH_AND_DARK.md "The Seam".
#   - HOVER + TWITCH: it bobs (`HOVER_AMP`) and is kicked about by twitches (random impulses that decay), so its height and its sideways wobble are never the same twice.
#   - SURGES: its chase speed comes in bursts and stalls (SPEED is rewritten every frame), so it lurches at you rather than walks.
#   - THE DIVE: inside `DIVE_RANGE` it stops and SHRIEKS (`SCREAM_TIME`, the tell: sprint away or crouch) - the rift parts, the light swells, the rings spread - then LUNGES at you at `DIVE_SPEED`, held wide open on the
#     strike frame (it does not spin any more), and bites where it lands. One dive per `DIVE_COOLDOWN`; a hit, a shove or the torch ends it. (The state names "scream" / "spin" are kept; "spin" is the lunge.)
#   - ITS LIGHT: it carries a real PointLight2D (closed: a dim cold glow that lights its own bay; shrieking: the whole bay), its colour going round ice -> lilac -> mint. The stealth code reads it like any lamp
#     (LightSense), so in a dark corridor the Seam is the only light there and a player in it is a player in the light. Its sprite is UNSHADED (it is the light: the night does not dim it).
#   - THE TORCH: the beam is its weapon. While the player's torch beam covers it (the cone's own shape, by day as by night) it takes `BEAM_DAMAGE` every `BEAM_TICK` s (a flinch each time, the dive broken) and the
#     battery drains `TORCH_DRAIN_X` times as fast.
#   - ITS DEATH: it does not fall. It splits, goes up in light and comes apart in the AIR where it hung, and leaves a SLASH of light there (scripts/seam_slash.gd: ~6 s, hurts whoever stands in it); what lies on the
#     floor afterwards is a scorch and a hairline of dim light (Dead_Dead; recorded as the "flyer" kind, so it is laid again on re-entry).
#   - MELEE: a swing reaches it only on the low half of the bob (`can_be_meleed`, asked by player._do_melee_attack). A BULLET always lands.
#   - ITS BITE: a standing player is always in reach; a crouching (or rolling) one is bitten only while it is low (`CROUCH_STRIKE_H`).
#   - PASSING: solid to a standing player, passable to a crouching one - crouch (or roll) and go under.
# Same AI as every other kind (this extends the standard); the collision box stays ON the floor (every feet measurement reads it), the SPRITE is lifted and thrown about.

const SEAM_SLASH := preload("res://scenes/seam_slash.tscn")
const SLASH_SCRIPT := preload("res://scripts/seam_slash.gd")        # (the slash's own hues and lap: ONE colour cycle for the Seam and what it leaves)
const FLOOR_LIGHTING := preload("res://scripts/floor_lighting.gd")

# HEIGHTS are of the sprite's LOWEST drawn pixel above the floor line (what EnemyFeet lifts: Idle frame 0). The old ball's lowest pixel WAS its underside (44 / 50 / 38); the Seam's lowest pixel is the bead that hangs
# MASS_DROP px under its mass, so the same footing for the mass (hovering a little under head height, a swing reaching it on the low half of its bob, a bite finding a crouched player only on a dive) is that much lower.
const MASS_DROP := 9.0             # px: the drawn mass's underside is this far above the lowest drawn pixel (rows 66 / 75 of the 76-row cell)
const HOVER_BASE := 44.0 - MASS_DROP        # px of air under the body, level (the old ball's 44, less MASS_DROP = 35)
const HOVER_AMP := 16.0            # the bob: ± this
const HOVER_RATE := 2.3            # rad / s
const TWITCH_KICK := 11.0          # px: how hard a twitch throws it
const MELEE_MAX_H := 50.0 - MASS_DROP       # a swing reaches it only while it is this low or lower (the old 50, less MASS_DROP = 41)
const CROUCH_STRIKE_H := 38.0 - MASS_DROP   # a crouching player is bitten only while it is this low or lower (the old 38, less MASS_DROP = 29)
const FALL_SPEED := 260.0          # px / s: its mark drops to the floor when the body has gone
const BASE_SPEED := 56.0
const DIVE_RANGE := 190.0          # the dive starts when the gap is inside this...
const SCREAM_TIME := 0.7           # ...it shrieks for this long (the tell)...
const DIVE_TIME := 0.55            # ...then lunges at you for this long
const DIVE_SPEED := 340.0
const DIVE_COOLDOWN := 3.4
const STRIKE_FRAME := 4            # the Attack frame it is held on through the lunge (creatures.STRIKE_FRAME): the rift wide open, the rings out
const BODY_DY := 8.0               # px: the drawn body's centre is this far BELOW the sprite's centre (the cell is drawn with the body's centre at row 46 of 76)

# its light
const LIGHT_REACH_CLOSED := 90.0   # px (the cookie's reach): a dim glow that lights its own bay
const LIGHT_REACH_OPEN := 170.0    # ...the whole bay when it shrieks
const LIGHT_E_CLOSED := 0.35
const LIGHT_E_OPEN := 1.2
const LIGHT_LAP := SLASH_SCRIPT.LIGHT_LAP      # s for the colour to go once round its three hues, ice -> lilac -> mint (x2.5 with "reduce flashing")
const GLOW_UP := 0.7               # s the light takes to swell to a shriek (smooth: no strobe)
const GLOW_DOWN := 0.7             # ...and to settle again
const FLASH_E := 1.3               # the burst of its death adds this to its light for a moment...
const FLASH_TIME := 0.8            # ...and it fades over this long

# the torch (docs/TORCH_AND_DARK.md "The Seam as a light source")
const BEAM_MIN := 0.12             # how much of the torch's cookie must fall on it for the beam to count as ON it
const BEAM_TICK := 0.45            # s of the beam on it between each burn...
const BEAM_DAMAGE := 2             # ...worth this much (a normal blow is 1: "a very damaging move, more than a normal melee or gun shot")
const TORCH_DRAIN_X := 3.0         # the battery runs this many times as fast while the beam is on it

const DEATH_SLASH_DELAY := 0.25    # s after the kill that the slash tears open (the white-out frame)

var _t := 0.0
var _h := HOVER_BASE               # the height drawn now
var _twitch := Vector2.ZERO        # the current kick (x, y px), decaying
var _twitch_cd := 0.4
var _sprite_p0 := Vector2.ZERO
var _phase := Vector2.ZERO         # this one's own phases, so a group does not move as one
var dive: String = ""              # "" | "scream" | "spin" (the lunge)
var _dive_t := 0.0
var _dive_cd := 1.2
var _dive_dir := 1.0
var _light: PointLight2D = null
var _glow := 0.0                   # 0 = closed .. 1 = shrieking: where its light is between the two
var _flash := 0.0                  # the burst of its death, 1 -> 0
var _in_beam := false              # the torch's beam is on it right now
var _beam_t := 0.0                 # seconds of beam since the last burn
var _death_hold := false           # dying: it hangs where it was while it comes apart
var slash: Node2D = null           # the SeamSlash it left (null until it dies)
var _mat: Material = null          # the sprite's own material, from the scene: UNSHADED (it is the light, so the night's grade and the lamps do not touch it)


func _ready() -> void:
	super()
	SPEED = BASE_SPEED
	WALK_DESIGN_SPEED = BASE_SPEED          # its light crackles faster in a surge, slower in a stall
	DETECTION_RANGE = 220.0
	ATTACK_RANGE = 34.0
	ATTACK_DAMAGE = 1
	max_hp = maxi(1, int(round(max_hp * 0.4)))
	current_hp = max_hp
	corpse_kind = "flyer"                   # its kill is recorded as its own kind: what lies on the floor is the scorch, not a husk
	hurt_blink = false                      # the Hit strip carries its own white flash, and the blink would take its unshaded material off
	add_to_group("flyer")
	_phase = Vector2(randf() * TAU, randf() * TAU)
	_t = randf() * 10.0
	_sprite_p0 = animated_sprite.position
	_mat = animated_sprite.material             # (CorpseSprite lays its mark with the same material, from the same scene)
	_make_light()
	_h = target_height()
	_apply_height()
	_light_tick(0.0)


func _make_light() -> void:
	_light = PointLight2D.new()
	_light.name = "SeamLight"
	_light.texture = FLOOR_LIGHTING.light_texture()                 # the soft round cookie every lamp, fire and window fill uses
	_light.energy = LIGHT_E_CLOSED
	_light.texture_scale = LIGHT_REACH_CLOSED / 128.0               # (the cookie is 256 px: its radius is 128 at scale 1)
	_light.color = SLASH_SCRIPT.hue_at(_phase.x / TAU)
	add_child(_light)


## Where the drawn body's centre is, in the world: what its light sits on, the torch is judged against and the slash is left at.
func body_centre() -> Vector2:
	return animated_sprite.global_position + Vector2(0.0, BODY_DY)


## Where the bob is wanting the body to be right now (px above the floor); 0 once it is dead.
func target_height() -> float:
	if is_dead:
		return 0.0
	return HOVER_BASE + HOVER_AMP * sin(_t * HOVER_RATE + _phase.x) + 0.4 * _twitch.y


## The height the body is drawn at.
func height() -> float:
	return _h


## Asked by the player's swing: false = the swing goes under it (it is up in the high half of its bob).
func can_be_meleed() -> bool:
	return is_dead or _h <= MELEE_MAX_H


func _apply_height() -> void:
	if animated_sprite == null:
		return
	var wob_x: float = 4.0 * sin(_t * 7.3 + _phase.y) + 2.5 * sin(_t * 13.1) if not is_dead else 0.0
	# A body that lies is drawn CorpseDepth.DROP px lower than the row it lies on (round 48h); the sorter does it ONCE, by moving the sprite, and this puts the sprite back where it wants it every frame - so the drop
	# is carried here, once the mark is on the floor (in the air, coming apart, it hangs where it was). Without it a mark laid again from its record sat 4 px lower than the one that fell (seam_test).
	var drop: float = CorpseDepth.DROP if (is_dead and not _death_hold and has_meta("cd_dropped")) else 0.0
	animated_sprite.position = Vector2(_sprite_p0.x + wob_x + (_twitch.x if not is_dead else 0.0), _sprite_p0.y - _h + drop)


func _physics_process(delta: float) -> void:
	if not is_dead:
		_t += delta
		_twitch_cd -= delta
		if _twitch_cd <= 0.0:                                   # a twitch: a random kick that dies away
			_twitch_cd = randf_range(0.25, 0.9)
			_twitch = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * TWITCH_KICK
		_twitch = _twitch.move_toward(Vector2.ZERO, 38.0 * delta)
		_dive_cd = maxf(0.0, _dive_cd - delta)
		if dive == "":                                          # it lurches: bursts and stalls (the dive sets its own speed)
			var surge: float = 0.5 + 0.5 * sin(_t * 3.1 + _phase.x) * sin(_t * 1.7 + _phase.y)
			SPEED = BASE_SPEED * (0.25 + 1.5 * surge * surge)
		if animated_sprite.material == null and _mat != null:   # (anything that cleared it - a stairwell slice, a blink - must not leave the light shaded)
			animated_sprite.material = _mat
		_beam_tick(delta)
		_h = move_toward(_h, target_height(), 150.0 * delta)
	else:
		_end_dive(false, false)
		if not _death_hold:                                     # (while it comes apart it hangs; its mark then drops to the floor)
			_h = move_toward(_h, target_height(), FALL_SPEED * delta)
	super(delta)
	_apply_height()
	_light_tick(delta)
	# crouch (or roll) and go under: a crouching player passes through its body (a standing one is stopped by it)
	if not is_dead and is_instance_valid(player) and player is PhysicsBody2D and player.get("is_crouching") == true:
		_make_passable_to_player()


# --------------------------------------------------------------------------------------------------------------------------------------------------- its light
## Every frame: where the light is (on the body), how big and how bright (closed -> shrieking, smoothly; the burst of its death on top), and what colour (round and round, slowly).
func _light_tick(delta: float) -> void:
	if _light == null or not is_instance_valid(_light):
		return
	var shriek: bool = not is_dead and (dive == "scream" or dive == "spin")
	var rate: float = 1.0 / (GLOW_UP if shriek else GLOW_DOWN)
	_glow = move_toward(_glow, 1.0 if shriek else 0.0, delta * rate)
	_flash = maxf(0.0, _flash - delta / FLASH_TIME)
	var calm: bool = SettingsManager.reduce_flashing
	var e: float = lerpf(LIGHT_E_CLOSED, LIGHT_E_OPEN, _glow)
	var reach: float = lerpf(LIGHT_REACH_CLOSED, LIGHT_REACH_OPEN, _glow)
	if _flash > 0.0:
		e += FLASH_E * (0.6 if calm else 1.0) * smoothstep(0.0, 1.0, _flash)
		reach *= 1.0 + 0.25 * _flash
	if is_dead and _flash <= 0.0:
		e = 0.0                                                 # the dead are not lights (its slash is)
	_light.energy = e
	_light.visible = e > 0.01
	_light.texture_scale = reach / 128.0
	_light.position = animated_sprite.position + Vector2(0.0, BODY_DY)
	_light.color = SLASH_SCRIPT.hue_at(_phase.x / TAU + _t / (LIGHT_LAP * (2.5 if calm else 1.0)))


# --------------------------------------------------------------------------------------------------------------------------------------------------- the torch
## Is the torch's beam on it, and what does that do: while it covers the body it burns it (a hit of BEAM_DAMAGE every BEAM_TICK s: it flinches, the dive is broken) and the battery drains TORCH_DRAIN_X times faster.
func _beam_tick(delta: float) -> void:
	var beam: PointLight2D = null
	if is_instance_valid(player) and player.has_method("torch_beam"):
		beam = player.torch_beam()
	_in_beam = beam != null and LightSense.cookie_at(beam, body_centre()) >= BEAM_MIN
	if not _in_beam:
		_beam_t = maxf(0.0, _beam_t - delta)
		return
	player.torch_burn(delta * (TORCH_DRAIN_X - 1.0))
	_beam_t += delta
	if _beam_t >= BEAM_TICK:
		_beam_t -= BEAM_TICK
		receive_damage(BEAM_DAMAGE, "light")


## Is the torch's beam on it right now? (A test and the capture tool ask.)
func in_beam() -> bool:
	return _in_beam


# --------------------------------------------------------------------------------------------------------------------------------------------------- the dive
## THE DIVE: shriek (the tell), then lunge at the player held on the strike frame, and bite where it lands.
func _ai_override(reach: float, distance: float, detection: float) -> bool:
	var dt := get_physics_process_delta_time()
	if is_dead or wall_mode_blocks() or hurt_timer > 0.0 or state == "hit" or state == "knockdown":
		_end_dive(false, false)
		return false
	match dive:
		"scream":
			_dive_t -= dt
			velocity.x = 0.0
			if _dive_t <= 0.0:
				dive = "spin"
				_dive_t = DIVE_TIME
				animated_sprite.pause()                          # held wide open on the strike frame through the lunge
				animated_sprite.frame = STRIKE_FRAME
			return true
		"spin":
			_dive_t -= dt
			velocity.x = _dive_dir * DIVE_SPEED
			animated_sprite.flip_h = _dive_dir < 0.0
			var landed: bool = reach <= _attack_reach()
			if _dive_t <= 0.0 or landed:
				if landed:
					_deliver_attack(reach)                           # it bites where it lands
				blow_ago = 0.0
				_end_dive(true)
				state = "recovering"
				state_timer = 0.5
				velocity.x = 0.0
			return true
	if _in_beam:
		return false                                             # the light holds it off: it does not start a shriek into a torch
	if _dive_cd <= 0.0 and distance <= detection and reach < INF and reach <= DIVE_RANGE and reach > _attack_reach() + 4.0 and is_instance_valid(player) \
			and FireSense.path_clear(self, signf(player.global_position.x - global_position.x), DIVE_RANGE) \
			and ENEMY_CROWD.my_turn(self, player, [SCREAM_TIME + _lunge_time()]):          # (one of a pair lunges at a time, a beat apart: enemy_crowd.gd "TAKING TURNS")
		dive = "scream"
		_dive_t = SCREAM_TIME
		_dive_dir = signf(player.global_position.x - global_position.x)
		if _dive_dir == 0.0:
			_dive_dir = 1.0
		animated_sprite.flip_h = _dive_dir < 0.0
		animated_sprite.play("Attack")
		velocity.x = 0.0
		_scream()
		return true
	return false


## A dive is a blow on its way from the shriek on (enemy_crowd.gd "TAKING TURNS").
func blows_due() -> Array:
	match dive:
		"scream":
			return [_dive_t + _lunge_time()]
		"spin":
			return [minf(_dive_t + DIVE_JOINS, _lunge_time())]
	return super()


## How long the lunge will really take from here: it bites the moment it reaches them, so from close by that is much sooner than the whole lunge (as the Bloated's `_leap_time`; round 60: a playthrough's last seconds
## showed a Seam's bite half a second after a Servant's, from the same side).
const DIVE_JOINS := 0.03         # s: the frame between the shriek and the lunge and the one it arrives on (measured)
func _lunge_time() -> float:
	return clampf((_reach_to_player() - _attack_reach()) / DIVE_SPEED, 0.0, DIVE_TIME) + DIVE_JOINS


func wall_mode_blocks() -> bool:
	return tutorial_scripted or stair_mode


func _scream() -> void:
	EnemyVoice.say(self, "shriek")


## Stop diving (a hit, a shove, the dive done, death). `cool` = start the cooldown; `animate` = put the art back too (a hit has already put the Hit frames on: leave them). A lunge that ends of itself lets the
## rift CLOSE (the Attack's recovery frames play on from the strike frame it was held on); anything else goes back to the Walk.
func _end_dive(cool: bool, animate: bool = true) -> void:
	if dive == "" and not cool:
		return
	var was := dive
	if dive != "" and cool:
		_dive_cd = DIVE_COOLDOWN
	dive = ""
	if animated_sprite != null and animate and not is_dead:
		animated_sprite.play("Attack" if was == "spin" else "Walk")


func _deliver_attack(distance: float) -> void:
	if is_instance_valid(player) and player.get("is_crouching") == true and _h > CROUCH_STRIKE_H:
		return                      # it passes over a crouching player: the bite finds nothing
	super(distance)


# --------------------------------------------------------------------------------------------------------------------------------------------------- its death
## It dies in the air: it hangs where it was while it splits, goes up in light and comes apart (the Death strip), its burst lights the bay, and where it hung the rift is left TORN OPEN as a slash of light
## (SeamSlash). When the Death strip ends its mark - a scorch and a hairline of dim light - settles on the floor under it.
func _die() -> void:
	if is_dead:
		return
	var at: Vector2 = body_centre()
	_death_hold = true
	_flash = 1.0
	_end_dive(false, false)
	super()
	z_index = 1                          # (the base drops a body to the floor layer: this one is LIGHT coming apart in the air, drawn over whoever stands in it; its mark goes down when it settles. In a world scene the
										# CorpseDepth sorter then takes the layer, as for any body: just over a player level with it, under one standing in front)
	if is_instance_valid(animated_sprite):
		animated_sprite.animation_finished.connect(_on_death_finished, CONNECT_ONE_SHOT)
	_leave_slash(at)


func _leave_slash(at: Vector2) -> void:
	var host: Node = get_parent()
	if host == null or not is_inside_tree():
		return
	var s: Node2D = SEAM_SLASH.instantiate()
	host.add_child(s)
	s.global_position = at
	s.begin(DEATH_SLASH_DELAY)
	slash = s


func _on_death_finished() -> void:
	if not is_instance_valid(animated_sprite):
		return
	_death_hold = false
	_h = 0.0
	z_index = 0                          # the mark lies on the floor, under the living
	animated_sprite.play("Dead_Dead")
	_apply_height()
	animated_sprite.modulate.a = 0.0                             # the mark fades in on the floor where the body has gone
	create_tween().tween_property(animated_sprite, "modulate:a", 1.0, 0.5)

extends "res://scripts/enemy_zombie_crawler.gd"

# THE ROT BLOATED (round 63): the Bloated on the floors that have gone off (20-13, scripts/enemy_variants.gd). It has nothing left in it to come out as two halves. What it has is gas:
#
#   SWELLS, BURSTS   killed, it does not burst at once: it swells where it lies for RotBurst.SWELL seconds and then goes, and whoever is still standing over it takes a stage of damage (scripts/rot_burst.gd). Step back,
#                    or roll. What was in it lies on the boards for a while and slows whoever wades through.
#   FIRE CLEANS IT   killed alight, the gas has burnt off: it only dies.
#   SLOWER           than a Bloated on the crawl, a little tougher, and its coil before the leap is longer. The bite is the Bloated's.

const HP_SCALE := 1.3
const BURST := preload("res://scripts/rot_burst.gd")


func _ready() -> void:
	super()
	SPEED = 21.0
	pounce_wind = 0.7
	max_hp = int(ceil(max_hp * HP_SCALE))
	current_hp = max_hp
	bursts_into_halves = false
	corpse_kind = "crawler_rotten"
	add_to_group("crawler_rotten")


func _die() -> void:
	var blows: bool = not is_dead and not on_fire and is_inside_tree() and not stair_mode and not tutorial_scripted
	super()                                      # dead, recorded and out of the way at once, whatever happens to the picture: a save, a door or a fire in the next half second loses nothing
	if not blows:
		return
	var b := BURST.new()
	b.setup(animated_sprite)
	b.position = position + Vector2(0.0, EnemyFeet.collision_bottom(self))
	get_parent().add_child(b)
	get_parent().move_child(b, get_index())      # (what it leaves lies UNDER its skin)

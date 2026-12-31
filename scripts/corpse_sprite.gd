class_name CorpseSprite
extends RefCounted

# A BODY IS THE SIZE IT FELL (owner 2026-12-03, playtest, with a screenshot of a stair pan and a bathroom: "there's an issue with dead bodies expanding in size when entering rooms or going up stairs.
# massive visual bug"). A floor, a flat, the lobby and floor 30 are REBUILT from the record every time you enter them — or pan to them — and every body in one is laid again from its saved kill. Each of the four
# builders laid it at a hard-coded x3, the scale of the OLD art (48 px cells drawn at 3). The monsters are drawn at x1 now (116 px cells, assets/monsters, tools/art/creatures.py), so a thing that fell at its own
# size, with its blood pool drawn into the same sprite, came back THREE TIMES as big — and a flat's body, lifted by the x3 maths, floated up the wall.
#
# ONE way to lay a body, for all four builders. Nothing here is a number of its own: the size is READ off the enemy's own scene (its sprite's scale), the feet off its own collision box, the lift from the
# same EnemyFeet that lifts a living sprite — so a body can only ever be the size and the place of the thing that died, whatever the art is drawn at (tests/corpse_scale_test.gd lets one die live and compares).
#
# A laid body also lies exactly as a live one does (owner round 48h, CorpseDepth): drawn DROP px lower than the row it lies on, and in front of whoever stands level with it. A corridor's re-laid bodies were the one
# kind that skipped both — they stayed under the player's legs and sat a few px off the live body — so they are in the sorter's `room_corpse` group now, like a flat's.

const EnemyFeet := preload("res://scripts/enemy_feet.gd")

const SCENES := {
	"standard": "res://scenes/enemy_zombie_standard.tscn",
	"big": "res://scenes/enemy_zombie_big.tscn",
	"crawler": "res://scenes/enemy_zombie_crawler.tscn",         # round 59: the Bloated's empty skin and the Chimera's slack heap are drawn bodies now, so they lie as themselves (they used to come back as a Servant's)
	"longarm": "res://scenes/enemy_zombie_longarm.tscn",
	"overgrown": "res://scenes/enemy_zombie_overgrown.tscn",     # round 59: the Servant the plants have taken lies in its leaves
	"rotten": "res://scenes/enemy_zombie_rotten.tscn",           # round 63: the floors that have gone off
	"crawler_rotten": "res://scenes/enemy_zombie_crawler_rotten.tscn",
	"flyer": "res://scenes/enemy_zombie_flyer.tscn",     # round 50u: the Seam leaves its own mark (a scorch and a hairline of light), not a husk
	"spitter": "res://scenes/enemy_zombie_spitter.tscn",     # round 51d: the Pod leaves its dry husk (the end of its shrivel), not a person
	"bulb": "res://scenes/enemy_zombie_bulb.tscn",           # round 51e: the Bulb leaves its dry husk too (and it blocks nothing: the body is a floor decal)
}

static var _kinds: Dictionary = {}     # a SCENES key -> {"frames": SpriteFrames, "scale": Vector2, "feet": float, "material": Material (null for a body drawn lit like any other)}


## The body a recorded kill's `type` lays: its own scene's kind where it has one (every kind has, since round 59; a Bloated's half is keyless and never recorded); an unknown type lies "standard".
static func kind_of(type: String) -> String:
	return type if SCENES.has(type) else "standard"


static func _kind(type: String) -> Dictionary:
	var k := kind_of(type)
	if not _kinds.has(k):
		var inst: Node = (load(SCENES[k]) as PackedScene).instantiate()
		var spr := inst.get_node("AnimatedSprite2D") as AnimatedSprite2D
		_kinds[k] = {"frames": spr.sprite_frames, "scale": spr.scale, "feet": EnemyFeet.collision_bottom(inst), "material": spr.material}
		inst.free()
	return _kinds[k]


## The scale a body is drawn at: the sprite scale of the creature's own scene (what its living sprite is drawn at).
static func body_scale(type: String) -> Vector2:
	return _kind(type)["scale"]


## The body's feet row below its origin (its collision box's bottom): where it stands, and so where it lies.
static func feet(type: String) -> float:
	return float(_kind(type)["feet"])


## A sprite in the pose a recorded kill lies in, at the creature's own size, NOT yet placed. A standard body (and the Seam's mark) is the looping one-frame "Dead_Dead"; the big one has none, so it is the last
## frame of its "Death", paused. It is drawn with the material its living sprite has (the Seam's is unshaded: it is light, so a mark of it glows in a dark corridor as it did when it fell).
static func make(type: String) -> AnimatedSprite2D:
	var info := _kind(type)
	var frames: SpriteFrames = info["frames"]
	var c := AnimatedSprite2D.new()
	c.scale = info["scale"]
	c.material = info["material"]
	c.sprite_frames = frames
	if kind_of(type) == "big":
		c.animation = "Death"
		c.frame = frames.get_frame_count("Death") - 1
	else:
		c.animation = "Dead_Dead"
		c.autoplay = "Dead_Dead"
	return c


## Lay the body of a recorded kill into `parent` (a world scene's root). `pos` is the record's own position: where the dead creature's origin WAS (its global position when it died). It lies where the live
## body lay: its drawn feet on the player's row (the lift EnemyFeet gives a living sprite), then DROP lower like every dead thing (CorpseDepth); and it is in the sorter's group with its feet row, so the
## sorter draws it in front of a player level with it. A record is in the frame the scene's root lives in, so the root's own offset is taken off (a flat's root sits at (-1, -1): without this every body in a
## flat lay one pixel up and left of the one that died); a pan backdrop's holder is NOT part of that frame, so its offset still carries the body a floor away. Returns the sprite.
static func lay(parent: Node, type: String, pos: Vector2) -> AnimatedSprite2D:
	var corpse := make(type)
	var below: float = feet(type)
	var lift: float = roundf(EnemyFeet.drawn_bottom(corpse) - (below - EnemyFeet.PLAYER_DRAWN_ABOVE_COLLISION))
	var frame: Vector2 = (parent as Node2D).position if parent is Node2D else Vector2.ZERO
	corpse.position = pos - Vector2(0.0, lift) - frame
	CorpseDepth.drop_body(corpse)                  # (once: it leaves a mark, so the sorter does not drop it again)
	corpse.set_meta("feet_y", pos.y + below)
	corpse.add_to_group("room_corpse")
	corpse.z_index = 0
	parent.add_child(corpse)
	return corpse

extends Node2D

# A barricaded stairwell's heap: furniture out of the flats, wedged across the opening. PURELY decorative - the pry action lives on the stairwell trigger behind it (stairwell.gd).
# Spawned by building_floors at each active stairwell and told its `choke_floor`; it keeps itself visible ONLY while that stairwell is actually barricaded (is_stair_blocked), so the heap
# can never disagree with the block: it goes the instant it's pried, and a dev F2 toggle shows / hides it live. z 0 (backdrop) so actors at z 1 pass in front.
#
# The art (owner 2026-12-22, replacing three procedural crates): tools/art/stair_barricade.py -> assets/corridor/barricade/. Three heaps, each in a WIDE shape and a STEPS shape; which
# one is a pure function of the building and the choke, so a stair keeps its heap for the whole game and both its ends show the same furniture.

# A DOWN stairwell has a banister beside its steps (stairwell.gd), and since round 54c a barricade must not hide it: the way over the pile is the jump (docs/STAIR_BARRICADES.md). So the
# heap there is a narrow stack ON THE STEPS, its centre STEPS_SHIFT px off the stair trigger toward the wall, leaving the banister's zone (24..56 px from the trigger) in plain view.
# The up stairwells have no banister and take the wide heap.
const STEPS_SHIFT := 4.0
const STEPS_MAX_W := 50.0        # the generator refuses a steps heap wider than this
const HEAPS := ["a", "b", "c"]
const ART := {
	"a_wide": preload("res://assets/corridor/barricade/a_wide.png"), "a_steps": preload("res://assets/corridor/barricade/a_steps.png"),
	"b_wide": preload("res://assets/corridor/barricade/b_wide.png"), "b_steps": preload("res://assets/corridor/barricade/b_steps.png"),
	"c_wide": preload("res://assets/corridor/barricade/c_wide.png"), "c_steps": preload("res://assets/corridor/barricade/c_steps.png"),
}

var choke_floor: int = -1   # set by building_floors; -1 = always visible (tests)
var on_steps: bool = false  # the narrow stack on the steps of a down stairwell (set by building_floors)


func _ready() -> void:
	z_index = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("barricade_prop")
	_sync_visible()


func _process(_delta: float) -> void:
	_sync_visible()


func _sync_visible() -> void:
	visible = choke_floor < 0 or WorldState.is_stair_blocked(choke_floor)


## (`fire_seed`: the game's own seed. A rest re-rolls `master_seed`, and the furniture must not change while the player sleeps.)
func heap_name() -> String:
	var k: int = posmod(hash(str(WorldState.fire_seed()) + "stair_heap" + str(choke_floor)), HEAPS.size())
	return HEAPS[k] + ("_steps" if on_steps else "_wide")


## The heap's box in the prop's own coordinates: centred on x, standing on the origin (placed at floor level). Add `global_position` for the world's.
func extent() -> Rect2:
	var s: Vector2 = ART[heap_name()].get_size()
	return Rect2(-floorf(s.x / 2.0), -s.y, s.x, s.y)


func _draw() -> void:
	var box := extent()
	# a contact shadow: two soft bands on the floor under the front row
	draw_rect(Rect2(box.position.x + 1.0, -1.0, box.size.x - 2.0, 3.0), Color(0.0, 0.0, 0.0, 0.34))
	draw_rect(Rect2(box.position.x + 5.0, 2.0, box.size.x - 10.0, 1.0), Color(0.0, 0.0, 0.0, 0.20))
	draw_texture_rect(ART[heap_name()], box, false)

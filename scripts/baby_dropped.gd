class_name BabyDropped
extends Sprite2D

# Whoever had the baby on their back has died (player.gd `_die`; owner, round 77: "The baby just disappeared. Have it bounce off the character in this situation and cry on the floor alone a little distance
# from the character"). They come off the shoulder rolled up small, bounce, sit up and cry until the screen changes. Nothing can touch them: they are in no group and on no layer, nothing here hurts them,
# and by the next run the parent has found them (QuestBaby.settle).

const AWAY := 74.0                              # how far from the body they end up ...
const ROOM := 46.0                              # ... or at least this, where a wall is nearer
const FLIGHT := [[0.46, 26.0], [0.26, 11.0], [0.16, 4.0]]        # each bounce: how long, how high
const SAT_UP := 0.25
const CELL_FOOT := 10.0                         # the cell's foot under its middle, drawn px

var floor_y := 0.0
var _from := Vector2.ZERO
var _to := 0.0
var _t := 0.0
var _cry_t := 0.0
var cries := 0


static func off(player: Node2D, from: Vector2, k: Vector2, facing: float) -> BabyDropped:
	var b := BabyDropped.new()
	b.name = "BabyDropped"
	b.texture = BabyBundle.TEX
	b.hframes = BabyBundle.FACES.size()
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.scale = k
	b.z_index = 1
	b.floor_y = player.feet_position().y
	player.get_parent().add_child(b)
	b.global_position = from
	b._from = from
	b._to = _where(player, -facing)
	b.flip_h = b._to < from.x                   # (they face the way they came: back at whoever had them)
	b._pose()
	return b


## Behind them if there is room, else in front: never into a wall.
static func _where(player: Node2D, dir: float) -> float:
	var x: float = player.global_position.x
	var best := x
	for d in [dir, -dir]:
		var free: float = _free(player, d)
		if free >= AWAY:
			return x + d * AWAY
		if free > absf(best - x):
			best = x + d * maxf(free, 0.0)
	return best if absf(best - x) >= ROOM else x + dir * minf(ROOM, maxf(absf(best - x), 0.0))


static func _free(player: Node2D, d: float) -> float:
	var q := PhysicsRayQueryParameters2D.create(player.global_position, player.global_position + Vector2(d * (AWAY + 14.0), 0.0), 1)
	var skip: Array[RID] = [player.get_rid()]
	for z in player.get_tree().get_nodes_in_group("zombie"):
		if z is CollisionObject2D:
			skip.append(z.get_rid())
	q.exclude = skip
	var hit := player.get_world_2d().direct_space_state.intersect_ray(q)
	return AWAY + 14.0 if hit.is_empty() else absf(hit["position"].x - player.global_position.x) - 14.0


func flight_time() -> float:
	return FLIGHT.reduce(func(a, f): return a + float(f[0]), 0.0)


func landed() -> bool:
	return _t >= flight_time()


func _process(delta: float) -> void:
	_t += delta
	_pose()
	if _t < flight_time() + SAT_UP:
		return
	_cry_t -= delta
	if _cry_t <= 0.0:
		cries += 1
		_cry_t = QuestBaby.cry(get_parent(), global_position, false) + randf_range(0.3, 0.9)


func _pose() -> void:
	var foot: float = floor_y - CELL_FOOT * scale.y
	var t := _t
	for i in FLIGHT.size():
		var span: float = FLIGHT[i][0]
		if t < span:
			var u: float = t / span
			var start: float = _from.y if i == 0 else foot
			global_position = Vector2(lerpf(_from.x, _to, _t / flight_time()), lerpf(start, foot, u * u if i == 0 else 0.0) - float(FLIGHT[i][1]) * 4.0 * u * (1.0 - u))
			frame = BabyBundle.FACES["ball"]
			rotation = snappedf(_t * 9.0 * signf(_to - _from.x), PI * 0.5)
			return
		t -= span
	global_position = Vector2(_to, foot)
	rotation = 0.0
	frame = BabyBundle.FACES["sat_0" if t < SAT_UP or fposmod(t, 0.5) < 0.22 else "sat_1"]

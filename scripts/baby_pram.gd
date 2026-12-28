extends Node2D

# THE PRAM (quest 003 "The Babysitter", scripts/quest_baby.gd): a baby on their own in somebody's flat, crying. [interact] asks the question; two answers. Taken, it is an empty pram and the flat is quiet.

const EMPTY := preload("res://assets/quest/pram.png")
const WITH_BABY := preload("res://assets/quest/pram_baby.png")
const UI_FONT := preload("res://assets/fonts/PixelOperator8.ttf")
const REACH := 46.0
const CONTACT := 40.0                             # the art's row the wheels stand on (dressing.json `contact`)
const FIRST_CRY := 0.7
const CRY_GAP := Vector2(2.2, 5.0)

var _sprite: Sprite2D = null
var _bubble: PanelContainer = null
var _answers: SpeechAnswers = null
var _cry_t := FIRST_CRY
var cries := 0


static func add_to(room: Node, x: float, feet: float) -> Node2D:
	var p := new()
	p.name = "BabyPram"
	p.position = Vector2(x, feet)
	room.add_child(p)
	return p


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = false
	_sprite.offset = Vector2(-EMPTY.get_width() * 0.5, -CONTACT)
	add_child(_sprite)
	add_to_group(InteractArbiter.GROUP)
	add_to_group("baby_pram")
	_build_bubble()
	_draw_it()


func _draw_it() -> void:
	_sprite.texture = WITH_BABY if QuestBaby.in_pram() else EMPTY


func _build_bubble() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Speech"
	layer.layer = 2
	add_child(layer)
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.86)
	sb.border_color = Color(0.88, 0.8, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(7)
	_bubble.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	_bubble.add_child(vb)
	var label := Label.new()
	label.name = "Line"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UI_FONT)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(230, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = QuestBaby.pram_line()
	vb.add_child(label)
	_answers = SpeechAnswers.new()
	_answers.chosen.connect(answer)
	vb.add_child(_answers)
	_bubble.visible = false
	layer.add_child(_bubble)
	_bubble.add_to_group("hud_widget_extra")          # (a click on an answer is not also a swing)
	_bubble.add_to_group("speech_bubble")


func _process(delta: float) -> void:
	if QuestBaby.in_pram():
		_cry_t -= delta
		if _cry_t <= 0.0:
			_cry_t = QuestBaby.cry(get_parent(), global_position + Vector2(0, -30), false) + randf_range(CRY_GAP.x, CRY_GAP.y)
			cries += 1
	if has_choices() and (_gap() > REACH * 2.4 or WorldState.loot_open):
		_hush()
	_update_prompt()
	if has_choices():
		_bubble.reset_size()
		var head := get_global_transform_with_canvas() * Vector2(0, -CONTACT - 9.0)
		var vp := get_viewport().get_visible_rect().size
		var sz := _bubble.size
		_bubble.position = Vector2(clampf(head.x - sz.x * 0.5, 8.0, vp.x - sz.x - 8.0), clampf(head.y - sz.y, 8.0, vp.y - sz.y - 8.0))


func _update_prompt() -> void:
	var near: bool = interact_ready() and InteractArbiter.answers(self, true)
	if near and not has_choices():
		HUD.show_world_prompt(self, "[{interact}] " + QuestBaby.pram_prompt(), global_position + Vector2(0, -CONTACT - 16.0))
	else:
		HUD.hide_world_prompt(self)
	_answers.light_for_pad()
	if near and Input.is_action_just_pressed("interact") and not TutorialManager.interact_guarded() and InteractArbiter.take(self, true):
		if has_choices() and _answers.pick != -1:
			answer(_answers.pick)
		else:
			ask()


func _input(event: InputEvent) -> void:
	if _answers.step_from(event):
		get_viewport().set_input_as_handled()


## (QuestBanner makes way for it.)
func has_choices() -> bool:
	return _answers.open


func ask() -> void:
	if not QuestBaby.in_pram():
		return
	_answers.offer(QuestBaby.pram_choices())
	_bubble.visible = true
	_bubble.reset_size()


func answer(i: int) -> void:
	if not has_choices():
		return
	_hush()
	if i == 0:
		QuestBaby.take()
		_draw_it()
	else:
		QuestBaby.leave()


func _hush() -> void:
	_answers.close()
	_bubble.visible = false


func _gap() -> float:
	var p = get_tree().get_first_node_in_group("player")
	return INF if p == null else absf(p.global_position.x - global_position.x)


func interact_ready() -> bool:
	return QuestBaby.in_pram() and _gap() < REACH and not WorldState.loot_open


func interact_x() -> float:
	return global_position.x


func interact_rank() -> int:
	return InteractArbiter.RANK_TALK


func _exit_tree() -> void:
	HUD.hide_world_prompt(self)

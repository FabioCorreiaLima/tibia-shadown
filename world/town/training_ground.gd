extends Node2D
class_name TrainingGround
## The training corner of the town: a fenced patch with straw dummies. While
## the player stands inside, their weapon attacks and every spell their level
## allows fire at the dummies, so damage and spells can be tried without a
## stage. Nothing here gives experience, loot or costs life.

signal training_changed(active: bool)

var player: Node2D
var area := Rect2()
var _active := false
var _book: StageSpellBook


## `layout` is the "training" entry of hub_layout.json:
## {"area": [x, y, w, h], "dummies": [[x, y], ...]}.
func setup(layout: Dictionary, player_node: Node2D) -> void:
	player = player_node
	var rect: Array = layout.get("area", [])
	if rect.size() == 4:
		area = Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
	_build_ground()
	for pos in layout.get("dummies", []):
		var dummy := TrainingDummy.new()
		dummy.name = "Dummy_%d" % get_child_count()
		dummy.position = Vector2(float(pos[0]), float(pos[1]))
		add_child(dummy)


func is_active() -> bool:
	return _active


func spell_book() -> StageSpellBook:
	return _book


func _build_ground() -> void:
	if area.size == Vector2.ZERO:
		return
	var ground := Polygon2D.new()
	ground.name = "Ground"
	ground.color = Color(0.45, 0.32, 0.18, 0.28)
	ground.polygon = PackedVector2Array([
		area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	ground.z_index = -1
	add_child(ground)
	var fence := Line2D.new()
	fence.name = "Fence"
	fence.width = 2.0
	fence.default_color = Color("#7A5632")
	fence.closed = true
	fence.points = ground.polygon
	fence.z_index = -1
	add_child(fence)
	var title := Label.new()
	title.name = "Title"
	title.text = "Campo de treino"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#F4E2A0"))
	title.add_theme_color_override("font_outline_color", Color("#0C0806"))
	title.add_theme_constant_override("outline_size", 5)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.scale = Vector2(0.5, 0.5)
	title.size = Vector2(240, 24)
	title.position = Vector2(area.get_center().x - 60, area.position.y - 14)
	title.z_index = 20
	add_child(title)


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or area.size == Vector2.ZERO:
		return
	var inside := area.has_point(player.global_position)
	if inside != _active:
		set_active(inside)


func set_active(on: bool) -> void:
	if on == _active:
		return
	_active = on
	var abilities := player.get_node_or_null("Abilities")
	if abilities != null:
		abilities.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		_start_spells()
	else:
		_stop_spells()
	training_changed.emit(on)


## Every spell the character's level allows, up to the spell slots.
func _start_spells() -> void:
	_book = StageSpellBook.new()
	_book.name = "TrainingSpellBook"
	add_child(_book)
	_book.setup(player)
	for spell in _book.vocation_spells():
		if _book.learned.size() >= _book.slot_count():
			break
		_book.learn(spell)


func _stop_spells() -> void:
	if _book == null:
		return
	_book.stop()
	_book.queue_free()
	_book = null

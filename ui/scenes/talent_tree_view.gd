extends Control
## Draws the talent tree: one icon per node, joined to its parent by a line.
## Lines and borders turn gold when a talent is owned, light up when it can
## be taken next and stay dark while its parent is still missing.

signal node_selected(node_id: String)

const NODE_SIZE := 54.0
const ROW_HEIGHT := 92.0
const LINE_OWNED := Color("#E9C46A")
const LINE_OPEN := Color("#A8843E")
const LINE_LOCKED := Color("#3A332C")
const LINE_SHADOW := Color(0.04, 0.03, 0.02, 0.9)
const BORDER_OPEN := Color("#8EE08A")

var spent: Array = []
var level: int = 1
var selected: String = ""
var _buttons: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(250.0, ROW_HEIGHT * _rows() + 8.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for n in TalentTree.nodes():
		var node_id := str(n["id"])
		var button := Button.new()
		button.name = "Talent_" + node_id
		button.custom_minimum_size = Vector2(NODE_SIZE, NODE_SIZE)
		button.size = Vector2(NODE_SIZE, NODE_SIZE)
		button.icon = TalentTree.icon_for(node_id)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.focus_mode = Control.FOCUS_ALL
		button.tooltip_text = str(n["title"])
		button.pressed.connect(_on_pressed.bind(node_id))
		add_child(button)
		_buttons[node_id] = button
	resized.connect(_layout)
	_layout()


func _rows() -> int:
	return int(TalentTree.data().get("rows", 5))


func _cols() -> int:
	return int(TalentTree.data().get("columns", 5))


func center_of(node_id: String) -> Vector2:
	var n := TalentTree.get_node_def(node_id)
	var cell_w := size.x / float(_cols())
	return Vector2(cell_w * (float(n["col"]) + 0.5), ROW_HEIGHT * (float(n["row"]) + 0.5) + 4.0)


func refresh(new_spent: Array, new_level: int, new_selected: String) -> void:
	spent = new_spent
	level = new_level
	selected = new_selected
	for node_id in _buttons:
		var button: Button = _buttons[node_id]
		var reason := TalentTree.block_reason(node_id, spent, level)
		var owned := reason == "owned"
		var open := reason == "" or reason == "points" or reason == "level"
		var border := LINE_OWNED if owned else (BORDER_OPEN if reason == "" else (LINE_OPEN if open else LINE_LOCKED))
		var fill := Color("#2E2A22") if owned else Color("#1C1916")
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var box := StyleBoxFlat.new()
			box.bg_color = fill.lightened(0.12) if state in ["hover", "focus"] else fill
			box.border_color = Color.WHITE if node_id == selected else border
			box.set_border_width_all(4 if node_id == selected else 3)
			box.set_corner_radius_all(8)
			box.set_content_margin_all(6)
			box.shadow_color = Color(0, 0, 0, 0.5)
			box.shadow_size = 3
			button.add_theme_stylebox_override(state, box)
		button.modulate = Color.WHITE if owned or reason == "" else (Color(0.78, 0.78, 0.78) if open else Color(0.42, 0.42, 0.42))
	queue_redraw()


func _layout() -> void:
	for node_id in _buttons:
		var button: Button = _buttons[node_id]
		button.position = center_of(node_id) - Vector2(NODE_SIZE, NODE_SIZE) * 0.5
	queue_redraw()


func _draw() -> void:
	for n in TalentTree.nodes():
		var parent := str(n["parent"])
		if parent.is_empty():
			continue
		var node_id := str(n["id"])
		var a := center_of(parent)
		var b := center_of(node_id)
		var mid_y := a.y + ROW_HEIGHT * 0.5
		var points := PackedVector2Array([a, Vector2(a.x, mid_y), Vector2(b.x, mid_y), b])
		var color := LINE_LOCKED
		if spent.has(node_id):
			color = LINE_OWNED
		elif spent.has(parent):
			color = LINE_OPEN
		draw_polyline(points, LINE_SHADOW, 9.0)
		draw_polyline(points, color, 5.0)


func _on_pressed(node_id: String) -> void:
	node_selected.emit(node_id)

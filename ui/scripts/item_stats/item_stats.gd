class_name ItemStats
extends VBoxContainer
## The attributes of an item, two side by side to save height. A long one takes
## a line of its own, under the short ones.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const LONGEST_IN_PAIR := 22
const FONT_SIZE := 13

var _pairs := GridContainer.new()


func _init() -> void:
	add_theme_constant_override("separation", 3)
	_pairs.columns = 2
	_pairs.add_theme_constant_override("h_separation", 12)
	_pairs.add_theme_constant_override("v_separation", 3)
	add_child(_pairs)


func add(title: String, value: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	var label := PixelUI.make_label(title, FONT_SIZE, PixelUI.MUTED_TEXT, false)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(label)
	var amount := PixelUI.make_label(value, FONT_SIZE, color, false)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(amount)
	if title.length() + value.length() <= LONGEST_IN_PAIR:
		_pairs.add_child(row)
	else:
		add_child(row)

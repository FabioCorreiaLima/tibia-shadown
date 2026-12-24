class_name HudChargeBar
extends ProgressBar
## The wide bar of the stage HUD: it fills with the experience monsters drop
## and opens the spell choice when full. At its end is the level of this hunt,
## which starts at 1 and goes up with every choice (not the character's).

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const FILL := Color("#2F8FEA")
const FILL_TIME := 0.18

var _level_label: Label
var _filling: Tween


func _init() -> void:
	name = "ChargeBar"
	custom_minimum_size = Vector2(0, 28)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_percentage = false
	PixelUI.style_progress_bar(self, FILL)
	_level_label = HudParts.outlined_label(20, PixelUI.INK)
	_level_label.name = "LevelLabel"
	_level_label.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_level_label.offset_left = -60
	_level_label.offset_right = -10
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_level_label)


func show_charge(current: float, target: float, charges: int) -> void:
	max_value = target
	_level_label.text = str(charges + 1)
	if _filling != null:
		_filling.kill()
	if current < value or not is_inside_tree():
		value = current
		return
	_filling = create_tween()
	_filling.tween_property(self, "value", current, FILL_TIME)

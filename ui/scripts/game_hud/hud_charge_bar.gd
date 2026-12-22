class_name HudChargeBar
extends ProgressBar
## The wide bar of the stage HUD: it fills with the experience monsters drop
## and opens the spell choice when full. The character's level is at its end.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _count_label: Label
var _level_label: Label


func _init() -> void:
	name = "ChargeBar"
	custom_minimum_size = Vector2(0, 24)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_percentage = false
	PixelUI.style_progress_bar(self, PixelUI.BLUE)
	_level_label = HudParts.outlined_label(16, PixelUI.INK)
	_level_label.name = "LevelLabel"
	_level_label.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_level_label.offset_left = -60
	_level_label.offset_right = -8
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_level_label)
	_count_label = HudParts.centered_over(self, HudParts.outlined_label(11, Color("#FFF4D0"), 4))
	_count_label.name = "ChargeLabel"


func show_charge(current: float, target: float, charges: int, max_charges: int) -> void:
	max_value = target
	value = target if charges >= max_charges else current
	_count_label.text = "Magias %d/%d" % [charges, max_charges]
	_level_label.text = str(int(SaveManager.get_class_stat(ClassManager.current_class.id, "level", 1)))

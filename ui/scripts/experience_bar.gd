class_name ExperienceBar
extends ProgressBar
## Experience inside the current level, as the server counts it.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const PER_LEVEL_STEP := 5


func _init(height: float = 18.0) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PixelUI.style_progress_bar(self, PixelUI.GREEN)
	custom_minimum_size = Vector2(0, height)


func show_level(class_id: String, level: int) -> void:
	max_value = maxi(level, 1) * PER_LEVEL_STEP
	value = float(SaveManager.get_class_stat(class_id, "xp", 0))

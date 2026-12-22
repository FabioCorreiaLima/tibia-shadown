extends Node
class_name ExperienceManager
## The experience of the vials during a hunt, which opens the choices of power.
## The level of the character is the server's: it says what the hunt was worth
## at the end, so nothing here is saved.

signal experience_updated(current_experience: float, target_experience: float)
signal level_up(new_level: int)

const TARGET_EXPERIENCE_GROWTH := 5.0

var current_experience := 0.0
var current_level := 1
var target_experience := 1.0

func _ready() -> void:
	GameEvents.experience_vial_collected.connect(on_experience_vial_collected)
	_load_progress()

func _load_progress() -> void:
	var class_id := _current_class_id()
	if class_id.is_empty():
		return
	var saved_level := int(SaveManager.get_class_stat(class_id, "level", 1))
	var saved_xp := float(SaveManager.get_class_stat(class_id, "xp", 0))
	current_level = saved_level
	current_experience = saved_xp
	target_experience = saved_level * TARGET_EXPERIENCE_GROWTH
	experience_updated.emit(current_experience, target_experience)

func _current_class_id() -> String:
	var class_obj := ClassManager.current_class
	if class_obj == null:
		return ""
	return str(class_obj.id)

func increment_experience(number: float) -> void:
	current_experience = minf(current_experience + number, target_experience)
	experience_updated.emit(current_experience, target_experience)
	
	if current_experience >= target_experience:
		current_level += 1
		target_experience += TARGET_EXPERIENCE_GROWTH
		current_experience = 0
		experience_updated.emit(current_experience, target_experience)
		level_up.emit(current_level)

func on_experience_vial_collected(number: float) -> void:
	increment_experience(number)

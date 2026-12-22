extends Node

const PLAYER_CLASSES = {
	'knight': 'res://entities/player/classes/knight.tres',
	'paladin': 'res://entities/player/classes/paladin.tres',
	'sorcerer': 'res://entities/player/classes/sorcerer.tres',
	'druid': 'res://entities/player/classes/druid.tres'
}

var current_class: PlayerClass = preload("res://entities/player/classes/knight.tres")
var current_vocation_data: VocationData = preload("res://entities/player/vocations/knight.tres")

func set_class(class_id: String) -> void:
	if not PLAYER_CLASSES.has(class_id):
		push_error("Unknown or unavailable player class: %s" % class_id)
		return
	var loaded_class := load(PLAYER_CLASSES[class_id]) as PlayerClass
	if loaded_class == null:
		push_error("Could not load player class: %s" % class_id)
		return
	current_class = loaded_class
	current_vocation_data = loaded_class.vocation_data
	if current_vocation_data == null:
		push_error("Player class '%s' has no VocationData resource." % class_id)


## The picture of a class, or null when there is no such class.
func portrait_of(class_id: String) -> Texture2D:
	if not PLAYER_CLASSES.has(class_id):
		return null
	return (load(PLAYER_CLASSES[class_id]) as PlayerClass).portrait()

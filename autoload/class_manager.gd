extends Node
## The class of the character in play.

const PLAYER_CLASSES := {
	"knight": "res://entities/player/classes/knight.tres",
	"paladin": "res://entities/player/classes/paladin.tres",
	"sorcerer": "res://entities/player/classes/sorcerer.tres",
	"druid": "res://entities/player/classes/druid.tres",
}

var current_class: PlayerClass = load(PLAYER_CLASSES["knight"])
var current_vocation_data: VocationData:
	get:
		return current_class.vocation_data


func set_class(class_id: String) -> void:
	if not PLAYER_CLASSES.has(class_id):
		push_error("Unknown or unavailable player class: %s" % class_id)
		return
	current_class = load(PLAYER_CLASSES[class_id]) as PlayerClass


## The picture of a class, or null when there is no such class.
func portrait_of(class_id: String) -> Texture2D:
	if not PLAYER_CLASSES.has(class_id):
		return null
	return (load(PLAYER_CLASSES[class_id]) as PlayerClass).portrait()

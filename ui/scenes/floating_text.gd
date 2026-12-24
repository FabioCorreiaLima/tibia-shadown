class_name FloatingText
extends Node2D
## A number that pops over whoever was hit, rises and vanishes.

const SCENE_PATH := "res://ui/scenes/floating_text.tscn"
const HEAL_COLOR := Color("#8EE08A")
const PLAYER_HURT_COLOR := Color("#FF6B5E")
## With this many on the screen nobody reads one more, and a weak phone feels it.
const MOST_AT_ONCE := 40

static var _showing := 0

@onready var label: Label = $Label


## Shows a hit's damage at this point of the world, in the color of its element.
## Does nothing where the scene has no layer over the characters.
static func show_damage(tree: SceneTree, at: Vector2, amount: float, element: int = -1) -> void:
	show_text(tree, at, str(maxi(roundi(amount), 1)), Elements.COLORS[element] if element >= 0 else Color.WHITE)


static func show_text(tree: SceneTree, at: Vector2, words: String, color := Color.WHITE) -> void:
	var foreground := tree.get_first_node_in_group(Groups.FOREGROUND_LAYER)
	if foreground == null or _showing >= MOST_AT_ONCE:
		return
	var text: FloatingText = load(SCENE_PATH).instantiate()
	foreground.add_child(text)
	text.global_position = at
	text.modulate = color
	text.start(words)


func _enter_tree() -> void:
	_showing += 1


func _exit_tree() -> void:
	_showing -= 1


func start(text: String) -> void:
	label.text = text
	var rise := create_tween().set_trans(Tween.TRANS_CUBIC)
	rise.tween_property(self, "global_position", global_position + Vector2.UP * 16, 0.3).set_ease(Tween.EASE_OUT)
	rise.tween_property(self, "global_position", global_position + Vector2.UP * 48, 0.5).set_ease(Tween.EASE_IN)
	rise.parallel().tween_property(self, "scale", Vector2.ZERO, 0.5).set_ease(Tween.EASE_IN)
	rise.tween_callback(queue_free)

	var pop := create_tween().set_trans(Tween.TRANS_CUBIC)
	pop.tween_property(self, "scale", Vector2.ONE * 1.5, 0.15).set_ease(Tween.EASE_OUT)
	pop.tween_property(self, "scale", Vector2.ONE, 0.15).set_ease(Tween.EASE_IN)

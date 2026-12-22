class_name ArenaRing
extends Node2D
## A ring under a fighter's feet: blue for this player, red for the opponent.
## Two of the same vocation look alike.

const OWN := Color("#3FA9FF")
const OPPONENT := Color("#FF5A4A")

var _color := OWN


func _init(is_own: bool) -> void:
	name = "ArenaRing"
	_color = OWN if is_own else OPPONENT
	show_behind_parent = true
	scale = Vector2(1.0, 0.5)


func _draw() -> void:
	draw_circle(Vector2.ZERO, 14.0, Color(_color, 0.25))
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 32, _color, 2.0, true)

class_name ArenaMark
extends Node2D
## The warning on the ground before a spell explodes there: a circle that fills up.

var _radius := 0.0
var _delay := 1.0
var _elapsed := 0.0
var _color := Color.WHITE
var _look: Dictionary = {}


## `is_own` marks are gold; the opponent's are red, to be left in time.
func setup(at: Vector2, rule: Dictionary, look: Dictionary, is_own: bool) -> void:
	position = at
	z_index = -1
	_radius = float(rule.get("radius", 90))
	_delay = float(rule.get("delay", 900)) / 1000.0
	_look = look
	_color = Color("#FFD766") if is_own else Color("#FF5A4A")


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed < _delay:
		return
	var parent := get_parent()
	SpellVisuals.play(parent, _look, _look.get("center", ""), position + Vector2(0, -10))
	SpellVisuals.ring(parent, _look, position, _radius * 0.55)
	SpellVisuals.ring(parent, _look, position, _radius * 0.95, 0.03)
	CombatSfx.play(self, "explosion", global_position)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, _radius, Color(_color, 0.12))
	draw_circle(Vector2.ZERO, _radius * clampf(_elapsed / _delay, 0.0, 1.0), Color(_color, 0.22))
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color(_color, 0.9), 2.0, true)

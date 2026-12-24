class_name ArenaBolt
extends Node2D
## A spell flying across the arena. It only shows the way: the server says if it hit.

const CHEST := Vector2(0, -12)

var side := 0
var spell := ""
var _velocity := Vector2.ZERO
var _left := 0.0
var _map: DuelArenaMap


func setup(cast: Dictionary, rule: Dictionary, look: Dictionary, map: DuelArenaMap) -> void:
	side = int(cast["by"])
	spell = str(cast["spell"])
	_map = map
	position = cast["from"]
	var direction := (cast["to"] - cast["from"] as Vector2).normalized()
	_velocity = direction * float(rule.get("speed", 260))
	_left = float(rule.get("range", 320))
	var sprite := SpellVisuals.play(self, look, look.get("projectile", ""), CHEST, direction.angle(), 0.0, true)
	if sprite != null:
		sprite.scale = Vector2.ONE * (0.75 if spell == ArenaSpells.ATTACK else float(look.get("size", 1.0)))


func _process(delta: float) -> void:
	position += _velocity * delta
	_left -= _velocity.length() * delta
	if _left <= 0.0 or _map.is_wall(position):
		queue_free()

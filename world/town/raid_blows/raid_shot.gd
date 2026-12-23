class_name RaidShot
extends Node2D
## The arrow or bolt of another player on its way to a monster of the invasion.
## It follows its target, because the server already said that it hit.

const SPEED := 350.0
const SIZE := 0.75
## Many land at once: small bursts leave the monster in sight.
const BURST_SIZE := 0.5

var _target: RaidInvader
## Where on the target it lands.
var _spot := Vector2.ZERO
var _art: Dictionary
var _goal := Vector2.ZERO


## `art` is what ArenaSpells.art gives.
func setup(from: Vector2, target: RaidInvader, art: Dictionary) -> void:
	position = from
	_target = target
	_spot = target.any_hit_point()
	_art = art
	_aim()
	var look: Dictionary = art["look"]
	var sprite := SpellVisuals.play(self, look, look["projectile"], Vector2.ZERO, 0.0, 0.0, true)
	if sprite != null:
		sprite.scale = Vector2.ONE * SIZE


## The burst where a blow lands.
static func land(layer: Node, at: Vector2, art: Dictionary) -> void:
	var burst := SpellVisuals.play(layer, art["look"], art["look"].get("hit", ""), at)
	if burst != null:
		burst.scale = Vector2.ONE * BURST_SIZE
	CombatSfx.play(layer, art["impact"], at, CombatSfx.ENEMY_OFFSET_DB)


func _process(delta: float) -> void:
	_aim()
	position = position.move_toward(_goal, SPEED * delta)
	if position.is_equal_approx(_goal):
		land(get_parent(), position, _art)
		queue_free()


## A target that already fell leaves the shot going to where it was.
func _aim() -> void:
	if is_instance_valid(_target):
		_goal = _target.global_position + _spot
	rotation = position.angle_to_point(_goal)

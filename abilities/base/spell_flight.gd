class_name SpellFlight
extends RefCounted
## The drawing of a projectile. It may leave the line the shot follows ("path"
## of its look); what the shot hits is the same.

const WEAVE_WIDTH := 12.0
const WEAVE_SPEED := 16.0
const LOB_HEIGHT := 0.45
const SPIN_SPEED := 22.0
const TAIL_STEP := 0.05
const TAIL_SCALE := 0.8
const TAIL_ALPHA := 0.5
const MUZZLE_DISTANCE := 12.0

var _shot: Node2D
var _look: Dictionary
var _sprite: AnimatedSprite2D
var _length: float
var _elapsed := 0.0
var _tail_clock := 0.0


## `length`: how far the shot has to go.
func _init(shot: Node2D, look: Dictionary, direction: Vector2, length: float) -> void:
	_shot = shot
	_look = look
	_length = maxf(length, 1.0)
	_sprite = SpellVisuals.play(shot, look, look["projectile"], SpellVisuals.CHEST, direction.angle(), 0.0, true)
	if _sprite != null:
		_sprite.scale = Vector2.ONE * float(look.get("size", 1.0))
	if look.has("flash"):
		SpellVisuals.play(shot.get_parent(), look, look["flash"],
			shot.global_position + SpellVisuals.CHEST + direction * MUZZLE_DISTANCE, direction.angle())


## Draws the shot where it is now, `left` away from its target.
func advance(delta: float, direction: Vector2, left: float) -> void:
	if _sprite == null:
		return
	_elapsed += delta
	_sprite.position = SpellVisuals.CHEST + _off_the_line(direction, left)
	if _look.has("spin"):
		_sprite.rotation += SPIN_SPEED * delta
	else:
		_sprite.rotation = direction.angle()
	_tail_clock -= delta
	if _look.has("tail") and _tail_clock <= 0.0:
		_tail_clock = TAIL_STEP
		_leave_copy()


func _off_the_line(direction: Vector2, left: float) -> Vector2:
	match _look.get("path", ""):
		"weave":
			return direction.orthogonal() * sin(_elapsed * WEAVE_SPEED) * WEAVE_WIDTH
		"lob":
			return Vector2.UP * sin(clampf(left / _length, 0.0, 1.0) * PI) * _length * LOB_HEIGHT
	return Vector2.ZERO


func _leave_copy() -> void:
	var copy := SpellVisuals.play(_shot.get_parent(), _look, _look["projectile"],
		_shot.global_position + _sprite.position, _sprite.rotation, 0.0, true)
	if copy != null:
		copy.scale = _sprite.scale * TAIL_SCALE
		copy.modulate.a = TAIL_ALPHA
		PixelEffect.end_after(copy, 0.0)

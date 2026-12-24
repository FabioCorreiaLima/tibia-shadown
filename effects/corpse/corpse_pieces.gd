class_name CorpsePieces
extends Node2D
## A drawing cut in squares that fall apart on the ground or go up like smoke.
## It stands exactly where the drawing was, so the first frame looks the same.

const ACROSS := 7
const GRAVITY := 900.0
const BOUNCE := 0.3
const RISE_SECONDS := 0.5
## How far a piece goes up before it is gone, in the game's pixels.
const RISE := 26.0

var _texture: Texture2D
var _cell := 1.0
var _rising := false
var _elapsed := 0.0
## Each piece: the part of the drawing it is, how far it went and how it moves.
var _parts: Array[Rect2] = []
var _moved := PackedVector2Array()
var _speed := PackedVector2Array()
var _ground := PackedFloat32Array()
var _wait := PackedFloat32Array()


## `drawn` is the part of the texture with the creature, whose feet are its bottom.
func setup(body: AnimatedSprite2D, texture: Texture2D, drawn: Rect2, rising: bool) -> void:
	_texture = texture
	_rising = rising
	transform = body.transform
	if body.flip_h:
		scale.x *= -1.0
	modulate = body.modulate
	texture_filter = body.texture_filter
	position += body.transform.basis_xform(body.offset - texture.get_size() * 0.5)
	_cell = maxf(ceilf(drawn.size.x / ACROSS), 1.0)
	var rows := ceili(drawn.size.y / _cell)
	for i in ACROSS * rows:
		var part := Rect2(drawn.position + Vector2(i % ACROSS, floori(i / float(ACROSS))) * _cell, Vector2.ONE * _cell).intersection(drawn)
		if not part.has_area():
			continue
		var aside := (part.get_center().x - drawn.get_center().x) / drawn.size.x
		_parts.append(part)
		_moved.append(Vector2.ZERO)
		_speed.append(Vector2(aside * 110.0 + randf_range(-25.0, 25.0), randf_range(-70.0, 0.0)) / absf(scale.y))
		# The head goes up first, but not row by row.
		_wait.append((i / float(ACROSS * rows) * 0.6 + randf() * 0.4) * RISE_SECONDS)
		# A little in front of the feet or behind them.
		_ground.append(drawn.end.y - part.end.y + _cell * randf_range(-0.7, 0.7))


func _process(delta: float) -> void:
	_elapsed += delta
	for i in _parts.size():
		if _rising:
			_rise(i, delta)
		else:
			_drop(i, delta)
	queue_redraw()


func _drop(i: int, delta: float) -> void:
	_speed[i].y += GRAVITY / absf(scale.y) * delta
	_moved[i] += _speed[i] * delta
	if _moved[i].y >= _ground[i] and _speed[i].y > 0.0:
		_moved[i].y = _ground[i]
		_speed[i] = Vector2(_speed[i].x * 0.4, -_speed[i].y * BOUNCE)


func _rise(i: int, delta: float) -> void:
	if _elapsed > _wait[i]:
		_moved[i] += Vector2(sin(_elapsed * 9.0 + i) * 14.0, -50.0) / absf(scale.y) * delta


func _draw() -> void:
	for i in _parts.size():
		var alpha := clampf(1.0 + _moved[i].y * absf(scale.y) / RISE, 0.0, 1.0) if _rising else 1.0
		draw_texture_rect_region(_texture, Rect2(_parts[i].position + _moved[i], _parts[i].size), _parts[i], Color(1, 1, 1, alpha))

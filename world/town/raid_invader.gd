extends EntityBase
class_name RaidInvader
## A monster of the world invasion, standing in town. The server owns its
## place and its life: a hit here only asks the server, and the life bar
## follows what the server sends back.

signal hit_sent(invader_id: int)

## Seconds between two hits sent for this invader (the server takes 3 a second).
const SEND_GAP := 0.34

var invader_id := 0
var _hp := 1.0
var _max := 1.0
var _bar_fill: Polygon2D
var _bar_width := 26.0
var _bar_top := -30.0
var _body: Node2D
var _last_sent := -10.0
## What weapons hit, around its feet.
var _hurt_box := Rect2()


func _init() -> void:
	super._init()
	base_max_health = 1000.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_build_body()
	super._ready()
	add_to_group(Groups.ENEMY)
	add_to_group(&"raid_invader")


func set_life(hp: float, max_hp: float) -> void:
	_hp = maxf(0.0, hp)
	_max = maxf(1.0, max_hp)
	_refresh_bar()


func life() -> float:
	return _hp


## A weapon or spell hit: asks the server and shows the blow. The life only
## drops when the server says so.
func apply_damage(amount: float) -> float:
	if amount <= 0.0 or _hp <= 0.0:
		return 0.0
	_play_hit_feedback()
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_sent >= SEND_GAP:
		_last_sent = now
		NetworkManager.send_raid_hit(invader_id)
		hit_sent.emit(invader_id)
	return amount


## Some point of the body, from its feet, for a blow to land on.
func any_hit_point() -> Vector2:
	var middle := _hurt_box.grow_individual(-_hurt_box.size.x * 0.25, -_hurt_box.size.y * 0.25, -_hurt_box.size.x * 0.25, -_hurt_box.size.y * 0.25)
	return Vector2(randf_range(middle.position.x, middle.end.x), randf_range(middle.position.y, middle.end.y))


func _on_area_entered(area: Area2D) -> void:
	if area is HitboxComponent:
		take_damage(float((area as HitboxComponent).damage))


func _build_body() -> void:
	_body = Node2D.new()
	_body.name = "Visuals"
	add_child(_body)
	visual_root = _body
	var shadow := Polygon2D.new()
	shadow.color = Color(0, 0, 0, 0.3)
	shadow.polygon = _ellipse(Vector2(0, 9), 11.0, 4.0, 14)
	_body.add_child(shadow)
	# A hunched shade with two horns and burning eyes: the invaders' own look.
	var cloak := Polygon2D.new()
	cloak.color = Color("#3B2350")
	cloak.polygon = PackedVector2Array([
		Vector2(-11, 8), Vector2(-9, -6), Vector2(-5, -15), Vector2(0, -18),
		Vector2(5, -15), Vector2(9, -6), Vector2(11, 8), Vector2(6, 5), Vector2(0, 9), Vector2(-6, 5)])
	_body.add_child(cloak)
	var hood := Polygon2D.new()
	hood.color = Color("#24142F")
	hood.polygon = _ellipse(Vector2(0, -11), 6.5, 5.5, 12)
	_body.add_child(hood)
	for side in [-1.0, 1.0]:
		var horn := Polygon2D.new()
		horn.color = Color("#C9B79C")
		horn.polygon = PackedVector2Array([
			Vector2(side * 4, -15), Vector2(side * 7, -15), Vector2(side * 10, -23)])
		_body.add_child(horn)
		var eye := Polygon2D.new()
		eye.color = Color("#FF8A3D")
		eye.polygon = _ellipse(Vector2(side * 2.5, -11), 1.4, 1.0, 8)
		_body.add_child(eye)

	_add_hit_areas(8.0, Vector2(22, 30), -5.0)
	_add_life_bar(26.0, -30.0)


## The body that stops spells and the area weapons hit.
func _add_hit_areas(body_radius: float, hurt_size: Vector2, hurt_y: float) -> void:
	_hurt_box = Rect2(Vector2(0, hurt_y) - hurt_size * 0.5, hurt_size)
	var shape := CircleShape2D.new()
	shape.radius = body_radius
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	var hurt := Area2D.new()
	hurt.name = "HurtArea"
	hurt.collision_layer = 0
	hurt.collision_mask = 4
	var hurt_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = hurt_size
	hurt_shape.shape = rect
	hurt_shape.position = Vector2(0, hurt_y)
	hurt.add_child(hurt_shape)
	hurt.area_entered.connect(_on_area_entered)
	add_child(hurt)


func _add_life_bar(width: float, top: float) -> void:
	_bar_width = width
	_bar_top = top
	var back := Polygon2D.new()
	back.name = "LifeBack"
	back.color = Color(0.05, 0.03, 0.03, 0.85)
	back.polygon = _bar_shape(width)
	back.z_index = 20
	add_child(back)
	_bar_fill = Polygon2D.new()
	_bar_fill.name = "LifeFill"
	_bar_fill.color = Color("#D9483B")
	_bar_fill.z_index = 21
	add_child(_bar_fill)
	_refresh_bar()


func _refresh_bar() -> void:
	if _bar_fill != null:
		_bar_fill.polygon = _bar_shape(_bar_width * clampf(_hp / _max, 0.0, 1.0))


func _bar_shape(filled: float) -> PackedVector2Array:
	var left := -_bar_width * 0.5
	return PackedVector2Array([Vector2(left, _bar_top), Vector2(left + filled, _bar_top),
		Vector2(left + filled, _bar_top + 3.0), Vector2(left, _bar_top + 3.0)])


static func _ellipse(center: Vector2, rx: float, ry: float, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in steps:
		var a := TAU * i / float(steps)
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return points

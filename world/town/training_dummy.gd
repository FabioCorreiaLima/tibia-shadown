extends EntityBase
class_name TrainingDummy
## A straw dummy in the town's training ground. It never moves, never fights
## back and never breaks: each hit only shows the damage, and the label above
## it adds up the damage of the last few seconds.

const WINDOW_SECONDS := 5.0
const FLOATING_TEXT := preload("res://ui/scenes/floating_text.tscn")
const WOOD := Color("#6B4A2B")

var _hits: Array = []   # [time, amount]
var _total_label: Label
var _body: Node2D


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
	add_to_group(&"training_dummy")


func _build_body() -> void:
	_body = Node2D.new()
	_body.name = "Visuals"
	add_child(_body)
	visual_root = _body
	_add_part(WOOD, _box(-2, -6, 2, 10)) # post
	_add_part(WOOD, _box(-12, -14, 12, -11)) # arms
	_add_part(Color("#D9B45A"), PackedVector2Array([Vector2(-7, -20), Vector2(7, -20), Vector2(8, -4), Vector2(-8, -4)])) # straw
	var head := PackedVector2Array()
	for i in 12:
		head.append(Vector2.from_angle(TAU * i / 12.0) * 5.0 + Vector2(0, -25))
	_add_part(Color("#E7CB7C"), head)
	_add_part(Color("#B23A2E"), _box(-2, -14, 2, -10)) # target mark
	_build_collision()
	_build_total_label()
	_refresh_total()


func _add_part(color: Color, points: PackedVector2Array) -> void:
	var part := Polygon2D.new()
	part.color = color
	part.polygon = points
	_body.add_child(part)


func _box(left: float, top: float, right: float, bottom: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)])


func _build_collision() -> void:
	var shape := CircleShape2D.new()
	shape.radius = 8.0
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	# Weapon attacks hit through HitboxComponent areas, like on monsters.
	var hurt := Area2D.new()
	hurt.name = "HurtArea"
	hurt.collision_layer = 0
	hurt.collision_mask = 4
	var hurt_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 34)
	hurt_shape.shape = rect
	hurt_shape.position = Vector2(0, -10)
	hurt.add_child(hurt_shape)
	hurt.area_entered.connect(_on_area_entered)
	add_child(hurt)


## The damage added up, floating over the dummy.
func _build_total_label() -> void:
	_total_label = Label.new()
	_total_label.name = "DamageTotal"
	_total_label.add_theme_font_size_override("font_size", 14)
	_total_label.add_theme_color_override("font_color", Color("#FFE9A8"))
	_total_label.add_theme_color_override("font_outline_color", Color("#0C0806"))
	_total_label.add_theme_constant_override("outline_size", 5)
	_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_total_label.scale = Vector2(0.5, 0.5)
	_total_label.size = Vector2(200, 20)
	_total_label.position = Vector2(-50, -46)
	_total_label.z_index = 20
	add_child(_total_label)


func _on_area_entered(area: Area2D) -> void:
	if area is HitboxComponent:
		take_damage(float((area as HitboxComponent).damage))


## Shows the damage and keeps the dummy whole.
func apply_damage(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	_hits.append([_now(), amount])
	_show_number(amount)
	_play_hit_feedback()
	_refresh_total()
	return amount


## Damage dealt in the last WINDOW_SECONDS seconds.
func recent_damage() -> float:
	var total := 0.0
	for hit in _hits:
		total += float(hit[1])
	return total


func _process(_delta: float) -> void:
	var cutoff := _now() - WINDOW_SECONDS
	var dropped := false
	while not _hits.is_empty() and float(_hits[0][0]) < cutoff:
		_hits.pop_front()
		dropped = true
	if dropped:
		_refresh_total()


func _refresh_total() -> void:
	if _total_label == null:
		return
	var total := recent_damage()
	_total_label.text = "%d de dano em %d s" % [roundi(total), int(WINDOW_SECONDS)] if total > 0.0 else "Boneco de treino"


func _show_number(amount: float) -> void:
	var layer := get_tree().get_first_node_in_group(Groups.FOREGROUND_LAYER)
	if layer == null:
		return
	var text := FLOATING_TEXT.instantiate() as Node2D
	layer.add_child(text)
	text.global_position = global_position + Vector2(randf_range(-6, 6), -30)
	text.start("%d" % roundi(amount) if is_equal_approx(amount, roundf(amount)) else "%0.1f" % amount)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

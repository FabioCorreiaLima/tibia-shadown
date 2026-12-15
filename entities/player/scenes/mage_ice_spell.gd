extends Node2D
class_name MageIceSpell

const MAGE_TEXTURE: Texture2D = preload("res://entities/player/sprites/mage.png")
const FRAME_SIZE := Vector2(64.0, 64.0)
const FRAME_COUNT := 8
const IMPACT_FRAME := 4
const IMPACT_RADIUS := 16.0
const ANIMATION_SPEED := 12.0
const RING_DARK := Color(0.07, 0.1, 0.16, 0.96)
const RING_ICE := Color(0.42, 0.85, 1.0, 0.9)

static var _spell_frames_cache: SpriteFrames

var _impact_offsets: Array[Vector2] = []
var _damage := 8
var _visual_scale := 0.75
var _struck: Dictionary = {}
var _ring_radius := 0.0
var _ring_width := 0.0
var _ring_damage_applied := false
var _remaining_impacts := 0
var _impacted_cells: Dictionary = {}

func configure(
	impact_offsets: Array[Vector2],
	damage: int,
	struck: Dictionary,
	visual_scale: float,
	ring_radius: float = 0.0,
	ring_width: float = 0.0
) -> void:
	_impact_offsets = impact_offsets
	_damage = damage
	_struck = struck
	_visual_scale = visual_scale
	_ring_radius = ring_radius
	_ring_width = ring_width

func _ready() -> void:
	if _impact_offsets.is_empty():
		push_error("Mage ice spell requires at least one impact cell.")
		queue_free()
		return

	_remaining_impacts = _impact_offsets.size()
	queue_redraw()
	var frames := _make_spell_frames()
	for offset in _impact_offsets:
		var visual := AnimatedSprite2D.new()
		visual.sprite_frames = frames
		visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visual.scale = Vector2.ONE * _visual_scale
		visual.position = offset + Vector2(0.0, -26.0 * _visual_scale)
		visual.frame_changed.connect(
			_on_impact_frame_changed.bind(offset, visual)
		)
		visual.animation_finished.connect(_on_impact_animation_finished)
		add_child(visual)
		visual.play("fall")

func _on_impact_frame_changed(offset: Vector2, impact_visual: AnimatedSprite2D) -> void:
	var impact_id := impact_visual.get_instance_id()
	if _impacted_cells.has(impact_id):
		return
	if impact_visual.frame != IMPACT_FRAME:
		return
	_impacted_cells[impact_id] = true

	if _ring_radius > 0.0 and not _ring_damage_applied:
		_ring_damage_applied = true
		_damage_ring()
	_damage_cell(offset)

func _damage_cell(offset: Vector2) -> void:
	var impact_radius_squared := IMPACT_RADIUS * IMPACT_RADIUS
	var impact_position := global_position + offset
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if impact_position.distance_squared_to(enemy.global_position) > impact_radius_squared:
			continue
		_damage_enemy(enemy)

func _damage_ring() -> void:
	var half_width := _ring_width * 0.5
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var distance := global_position.distance_to(enemy.global_position)
		if absf(distance - _ring_radius) > half_width:
			continue
		_damage_enemy(enemy)

func _damage_enemy(enemy: Node2D) -> void:
	var enemy_id := enemy.get_instance_id()
	if _struck.has(enemy_id):
		return
	var health_component := enemy.get_node_or_null("HealthComponent") as HealthComponent
	if health_component == null:
		push_error("Mage ice spell found an enemy without a HealthComponent.")
		return
	_struck[enemy_id] = true
	health_component.damage(_damage)

func _on_impact_animation_finished() -> void:
	_remaining_impacts -= 1
	if _remaining_impacts <= 0:
		queue_free()

func _draw() -> void:
	if _ring_radius <= 0.0 or _ring_width <= 0.0:
		return
	draw_arc(
		Vector2.ZERO,
		_ring_radius,
		0.0,
		TAU,
		128,
		RING_DARK,
		_ring_width + 8.0,
		true
	)
	draw_arc(
		Vector2.ZERO,
		_ring_radius,
		0.0,
		TAU,
		128,
		RING_ICE,
		maxf(2.0, _ring_width * 0.4),
		true
	)

func _make_spell_frames() -> SpriteFrames:
	if _spell_frames_cache != null:
		return _spell_frames_cache
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("fall")
	frames.set_animation_speed("fall", ANIMATION_SPEED)
	frames.set_animation_loop("fall", false)
	for index in range(FRAME_COUNT):
		var frame := AtlasTexture.new()
		frame.atlas = MAGE_TEXTURE
		frame.region = Rect2(Vector2(index * FRAME_SIZE.x, 1600.0), FRAME_SIZE)
		frames.add_frame("fall", frame)
	_spell_frames_cache = frames
	return _spell_frames_cache

extends Node2D
class_name MageIceSpell

## The basic attack of the Sorcerer (fire) and the Druid (ice): bolts drop
## on a pattern of cells and hurt what stands there. The sheets are drawn by
## tools/sprites/spell_fx/build.py: 48 px frames, the drop lands on frame 3
## and the ground is 8 px above the bottom of the frame.
const ICE_SHEET := "res://abilities/spells/druid/effects/icicle.png"
const FIRE_SHEET := "res://abilities/spells/sorcerer/effects/meteor.png"
const IMPACT_FRAME := 3
const GROUND_FROM_CENTER := 16.0
const IMPACT_RADIUS := 16.0
const ANIMATION_SPEED := 12.0
const RING_DARK := Color(0.07, 0.1, 0.16, 0.96)
const RING_ICE := Color(0.42, 0.85, 1.0, 0.9)

static var _spell_frames_cache: Dictionary = {}
var _sheet := ICE_SHEET
var _ring_color := RING_ICE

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
	ring_width: float = 0.0,
	sheet: String = ICE_SHEET,
	ring_color: Color = RING_ICE
) -> void:
	_sheet = sheet
	_ring_color = ring_color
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
		visual.position = offset + Vector2(0.0, -GROUND_FROM_CENTER * _visual_scale)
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
	if _impacted_cells.is_empty():
		CombatSfx.play(self, "impact_fire" if _sheet == FIRE_SHEET else "impact_ice", global_position + offset)
	_impacted_cells[impact_id] = true

	if _ring_radius > 0.0 and not _ring_damage_applied:
		_ring_damage_applied = true
		_damage_ring()
	_damage_cell(offset)

func _damage_cell(offset: Vector2) -> void:
	var impact_radius_squared := IMPACT_RADIUS * IMPACT_RADIUS
	var impact_position := global_position + offset
	for node in get_tree().get_nodes_in_group(Groups.ENEMY):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if impact_position.distance_squared_to(enemy.global_position) > impact_radius_squared:
			continue
		_damage_enemy(enemy)

func _damage_ring() -> void:
	var half_width := _ring_width * 0.5
	for node in get_tree().get_nodes_in_group(Groups.ENEMY):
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
		_ring_color,
		maxf(2.0, _ring_width * 0.4),
		true
	)

func _make_spell_frames() -> SpriteFrames:
	if _spell_frames_cache.has(_sheet):
		return _spell_frames_cache[_sheet]
	var texture := load(_sheet) as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("fall")
	frames.set_animation_speed("fall", ANIMATION_SPEED)
	frames.set_animation_loop("fall", false)
	var side := float(texture.get_height())
	for index in range(int(texture.get_width() / side)):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(Vector2(index * side, 0.0), Vector2(side, side))
		frames.add_frame("fall", frame)
	_spell_frames_cache[_sheet] = frames
	return frames

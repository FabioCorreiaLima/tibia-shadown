extends Node2D
class_name OrbitSpell
## The spinning ring of a vocation's Exori spell. Once chosen in a stage it
## never stops: pieces (swords, arrows, fireballs or ice shards) go round the
## player, and every `hit_interval` seconds everything inside the ring takes
## the spell's damage. The ring grows when the player picks more area.

const SPIN_SPEED := 2.4               # turns of the ring, in radians a second
const PIECE_GAP := 34.0               # world pixels between pieces on the ring
const MIN_PIECES := 4
const MAX_PIECES := 32

## Per vocation: the piece sheet, which way it points in the sheet, the
## sheet played on an enemy that is hit, and the colour of the faint trail.
const LOOKS := {
	"knight": {"cls": "knight", "piece": "orbit_blade", "hit": "slash_hit", "trail": Color(0.85, 0.9, 1.0, 0.28)},
	"paladin": {"cls": "paladin", "piece": "orbit_arrow", "hit": "spear_hit", "trail": Color(1.0, 0.86, 0.4, 0.28)},
	"sorcerer": {"cls": "sorcerer", "piece": "fx/fireball", "hit": "fire_hit", "trail": Color(1.0, 0.5, 0.2, 0.3)},
	"druid": {"cls": "druid", "piece": "fx/ice_shard", "hit": "ice_hit", "trail": Color(0.55, 0.85, 1.0, 0.3)},
}

var spell: SpellData
var caster: EntityBase
var radius := 48.0
var hit_interval := 1.5
var _look: Dictionary = {}
var _pieces: Array[AnimatedSprite2D] = []
var _angle := 0.0
var _hit_left := 0.3


static func look_for(spell_data: SpellData) -> Dictionary:
	if spell_data == null:
		return {}
	var path := spell_data.resource_path
	for cls in LOOKS.keys():
		if path.contains("/spells/%s/" % cls):
			return LOOKS[cls]
	# Copies made in a stage lose their path; the name still says the class.
	match spell_data.spell_name:
		"exori arco": return LOOKS["paladin"]
		"exori flam": return LOOKS["sorcerer"]
		"exori frigo": return LOOKS["druid"]
	return LOOKS["knight"]


func configure(spell_data: SpellData, owner_entity: EntityBase, ring_radius: float, look: Dictionary) -> void:
	spell = spell_data
	caster = owner_entity
	radius = ring_radius
	hit_interval = maxf(0.25, spell_data.cooldown)
	_look = look
	if is_inside_tree():
		_rebuild_pieces()


func _ready() -> void:
	z_index = 2
	_rebuild_pieces()


func _rebuild_pieces() -> void:
	for p in _pieces:
		if is_instance_valid(p):
			p.queue_free()
	_pieces.clear()
	if _look.is_empty():
		return
	var frames := PixelEffect.frames(SpellVisuals.sheet_path(_look, _look["piece"]), true)
	if frames == null:
		return
	var count := clampi(roundi(TAU * radius / PIECE_GAP), MIN_PIECES, MAX_PIECES)
	for i in count:
		var piece := AnimatedSprite2D.new()
		piece.sprite_frames = frames
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		piece.play()
		add_child(piece)
		_pieces.append(piece)
	_place_pieces()
	queue_redraw()


func _process(delta: float) -> void:
	_angle = wrapf(_angle + SPIN_SPEED * delta, 0.0, TAU)
	_place_pieces()
	_hit_left -= delta
	if _hit_left <= 0.0:
		_hit_left = hit_interval
		_hit_inside()


func _place_pieces() -> void:
	var count := _pieces.size()
	for i in count:
		var a := _angle + TAU * float(i) / float(count)
		var piece := _pieces[i]
		piece.position = Vector2(cos(a), sin(a)) * radius + Vector2(0, -10)
		# Each piece points along the way it travels round the circle.
		piece.rotation = a + PI / 2.0


func _hit_inside() -> void:
	if spell == null or caster == null or not is_instance_valid(caster):
		return
	if bool(caster.get("_is_dead")):
		return
	var center := global_position
	var reach := radius + 14.0
	for node in get_tree().get_nodes_in_group(Groups.ENEMY):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if center.distance_to(enemy.global_position) > reach:
			continue
		if enemy.has_method("take_damage"):
			caster.damage_dealt.emit(spell.spell_name, enemy.call("take_damage", spell.damage * caster.damage_multiplier, spell.element))
			if _look.has("hit"):
				SpellVisuals.play(get_tree().current_scene, _look, _look["hit"], enemy.global_position + Vector2(0, -10))


func _draw() -> void:
	if _look.is_empty():
		return
	# A thin trail where the pieces run, so the ring reads as one spell.
	draw_arc(Vector2(0, -10), radius, 0.0, TAU, clampi(int(radius / 3.0), 24, 160), _look["trail"], 2.0)

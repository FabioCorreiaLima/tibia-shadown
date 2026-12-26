class_name SpellOrbit
extends Node2D
## What shows around the caster while a field lasts: a disc of power that turns
## on the ground ("field") and pieces that turn at the edge ("orbit"), as the
## look (SpellLooks) says. It covers what the field hurts and opens up when the
## field gets bigger. One stays through the casts that follow each other.

const NODE_NAME := "Field"
const PIECES := 5
const TURNS_PER_SECOND := 0.45
## The middle of the pieces, as a share of the field's radius.
const REACH := 0.75
const FADE_SECONDS := 0.25
const OPEN_SECONDS := 0.5
## The next cast has this long to come before the field fades.
const PATIENCE := 0.4
## The floor and who stands on it still show through the disc.
const DISC_ALPHA := 0.6

var _look: Dictionary
var _cast: Node
var _radius := 0.0
var _alone := 0.0
var _disc: AnimatedSprite2D
var _ring := Node2D.new()


## Shows the field of this cast around someone, or passes to it the one already there.
static func put_on(who: Node2D, look: Dictionary, radius: float, cast: Node) -> void:
	var orbit := who.get_node_or_null(NODE_NAME) as SpellOrbit
	if orbit != null and orbit._look != look:
		orbit.name = NODE_NAME + "_old"
		orbit._leave()
		orbit = null
	if orbit == null:
		orbit = SpellOrbit.new(look)
		who.add_child(orbit)
	orbit._keep(radius, cast)


## Whether this cast is the one holding the field around someone.
static func is_held_by(who: Node2D, cast: Node) -> bool:
	var orbit := who.get_node_or_null(NODE_NAME) as SpellOrbit
	return orbit != null and orbit._cast == cast


func _init(look: Dictionary) -> void:
	name = NODE_NAME
	_look = look
	if look.has("field"):
		_disc = SpellVisuals.play(self, look, look["field"], Vector2.ZERO, 0.0, 0.0, true)
		if _disc != null:
			_disc.z_index = SpellVisuals.GROUND_LAYER
			_disc.modulate.a = DISC_ALPHA
			if look.has("field_frame"):
				_disc.stop()
				_disc.frame = look["field_frame"]
	_ring.position = SpellVisuals.CHEST if _disc == null else Vector2.ZERO
	add_child(_ring)
	if look.has("orbit"):
		# A piece that follows the turn.
		var pieces: int = look.get("pieces", PIECES)
		for i in pieces:
			var piece := SpellVisuals.play(_ring, look, look["orbit"], Vector2.ZERO, TAU * float(i) / pieces + PI / 2.0, 0.0, true)
			if piece != null:
				piece.scale = Vector2.ONE * float(look.get("size", 1.0))


func _ready() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE_SECONDS)


func _process(delta: float) -> void:
	_ring.rotation += TAU * TURNS_PER_SECOND * delta
	if _disc != null:
		_disc.rotation = _ring.rotation
	_alone = 0.0 if is_instance_valid(_cast) else _alone + delta
	if _alone > PATIENCE:
		_leave()


func _keep(radius: float, cast: Node) -> void:
	_cast = cast
	create_tween().tween_method(_spread, _radius, radius, OPEN_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _spread(radius: float) -> void:
	_radius = radius
	if _disc != null:
		_disc.scale = Vector2.ONE * radius * 2.0 / _disc.sprite_frames.get_frame_texture("default", 0).get_width()
	for i in _ring.get_child_count():
		(_ring.get_child(i) as Node2D).position = Vector2.from_angle(TAU * float(i) / _ring.get_child_count()) * radius * REACH


func _leave() -> void:
	set_process(false)
	var end := create_tween()
	end.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	end.tween_callback(queue_free)

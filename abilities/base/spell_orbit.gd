class_name SpellOrbit
extends Node2D
## The pieces that turn around the caster while a field lasts, at the edge of
## what it hurts. The look (SpellLooks) names the sheet ("orbit").

const PIECES := 5
const TURNS_PER_SECOND := 0.45
## The middle of the pieces, as a share of the field's radius.
const REACH := 0.75
const FADE_SECONDS := 0.25


func _init(look: Dictionary, radius: float) -> void:
	position = SpellVisuals.CHEST
	# A piece that strikes outwards points away from the caster; the others follow the turn.
	var facing := 0.0 if look.get("outward", false) else PI / 2.0
	var pieces: int = look.get("pieces", PIECES)
	for i in pieces:
		var angle := TAU * float(i) / pieces
		var piece := SpellVisuals.play(self, look, look["orbit"], Vector2.from_angle(angle) * radius * REACH, angle + facing, 0.0, true)
		if piece != null:
			piece.scale = Vector2.ONE * float(look.get("size", 1.0))


func _ready() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE_SECONDS)


func _process(delta: float) -> void:
	rotation += TAU * TURNS_PER_SECOND * delta

class_name LastingEffect
extends AnimatedSprite2D
## A shield or a status around someone: comes, stays for a while and goes
## (see SpellVisuals.play_lasting).

var _parts: Array = []
var _hit_sheet := ""
var _life := 0.0


func last(parts: Array, seconds: float) -> void:
	_parts = parts
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 2
	animation_finished.connect(_on_part_finished)
	play(parts[0])
	var stay := create_tween()
	stay.tween_interval(maxf(seconds, 0.6))
	stay.tween_callback(play.bind(parts[2]))


## A shield flashes when a blow gets to whoever is inside it.
func answer_hits(who: Node2D, hit_sheet: String) -> void:
	if not who is EntityBase:
		return
	_hit_sheet = hit_sheet
	_life = (who as EntityBase).current_health
	(who as EntityBase).health_changed.connect(_on_life_changed)


func _on_life_changed(current: float, _maximum: float) -> void:
	if current < _life:
		SpellVisuals.play(self, {"cls": ""}, _hit_sheet, Vector2.ZERO)
	_life = current


func _on_part_finished() -> void:
	if animation == _parts[0]:
		play(_parts[1])
	else:
		queue_free()

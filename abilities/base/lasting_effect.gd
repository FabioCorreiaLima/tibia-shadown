class_name LastingEffect
extends AnimatedSprite2D
## A shield or a status around someone: comes, stays for a while and goes
## (LastingEffect.put_on).

## The three sheets of each kind: how it comes, stays and goes.
const PARTS := {"shield": ["raise", "bubble", "break"], "status": ["start", "loop", "end"]}
## Middle of the effect above the feet of someone this tall.
const CENTER_Y := {"shield": -16.0, "status": -24.0}
const FIGURE_HEIGHT := 48.0
const NODE_NAME := "Lasting_"

## The frames of each effect, built once.
static var _frames: Dictionary[String, SpriteFrames] = {}

var _parts: Array = []
var _hit_sheet := ""
var _life := 0.0


## Puts a "shield" or a "status" around someone for the given seconds. Casting
## it again while it is up starts it over.
static func put_on(who: Node2D, kind: String, effect: String, seconds: float) -> LastingEffect:
	var old := who.get_node_or_null(NODE_NAME + effect)
	if old != null:
		old.name = NODE_NAME + effect + "_old"
		old.queue_free()
	var size := _size_for(who)
	var sprite := LastingEffect.new()
	sprite.name = NODE_NAME + effect
	sprite.sprite_frames = _frames_of(effect, PARTS[kind])
	sprite.scale = Vector2.ONE * size
	sprite.position = Vector2(0.0, float(CENTER_Y[kind]) * size)
	who.add_child(sprite)
	sprite.last(PARTS[kind], seconds)
	if kind == "shield":
		sprite.answer_hits(who, SpellVisuals.SHARED_PREFIX + effect + "_hit")
	return sprite


static func is_on(who: Node2D, effect: String) -> bool:
	return who.has_node(NODE_NAME + effect)


## Bosses are drawn bigger and say how big (BossBase.figure_size).
static func _size_for(who: Node2D) -> float:
	var figure: Variant = who.get("figure_size")
	return maxf((figure as Vector2).y / FIGURE_HEIGHT, 1.0) if figure is Vector2 else 1.0


static func _frames_of(effect: String, parts: Array) -> SpriteFrames:
	if _frames.has(effect):
		return _frames[effect]
	var out := SpriteFrames.new()
	for i in parts.size():
		out.add_animation(parts[i])
		out.set_animation_loop(parts[i], i == 1)
		out.set_animation_speed(parts[i], PixelEffect.FPS)
		PixelEffect.add_sheet(out, parts[i], "%s%s_%s.png" % [SpellVisuals.SHARED_DIR, effect, parts[i]])
	_frames[effect] = out
	return out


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

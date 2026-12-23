class_name EnemyFigure
extends RefCounted
## How big a monster stands on the screen. Every drawing came in its own size, so
## the size is not a number kept for each one: a monster belongs to one of these
## classes and its drawing is measured to fill it, feet on the ground.
## The player is about 40 pixels tall.

## Height of the drawn figure, standing and facing the viewer.
const HEIGHTS := {
	"tiny": 18.0,    # small slimes
	"small": 32.0,   # beasts, slimes, dwarves
	"medium": 40.0,  # as tall as the player
	"large": 50.0,   # riders, golems, bears
	"huge": 62.0,    # dragons and giants
}
## The feet go a little below the monster's position, in the middle of its shadow.
const FEET := 2.0

## The size of the drawing and where its middle goes, in the game's pixels.
var scale := 1.0
var sprite_y := 0.0
## The monster compared with a medium one: its shadow follows it.
var bulk := 1.0

static var _measured: Dictionary = {}


## `standing` is the animation whose first frame is measured.
static func of(frames: SpriteFrames, standing: StringName, size: String) -> EnemyFigure:
	var key := "%d|%s|%s" % [frames.get_instance_id(), standing, size]
	if not _measured.has(key):
		_measured[key] = _measure(frames, standing, size)
	return _measured[key]


static func _measure(frames: SpriteFrames, standing: StringName, size: String) -> EnemyFigure:
	var figure := EnemyFigure.new()
	var height: float = HEIGHTS[size]
	figure.bulk = height / HEIGHTS["medium"]
	var texture := frames.get_frame_texture(standing, 0) if frames.has_animation(standing) else null
	if texture == null:
		push_error("A monster has no '%s' to be measured." % standing)
		return figure
	var drawn := texture.get_image().get_used_rect()
	if not drawn.has_area():
		return figure
	figure.scale = height / drawn.size.y
	figure.sprite_y = FEET - (drawn.end.y - texture.get_height() * 0.5) * figure.scale
	return figure

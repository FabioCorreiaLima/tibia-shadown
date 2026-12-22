class_name PrizeWheel
extends Control
## The drawn wheel: one slice for each prize, with its picture and amount, and a
## pointer at the top. spin_to() turns it until a slice is under the pointer.

const SIDE := 300.0
const SPIN_SECONDS := 3.6
const TURNS := 5
const ICON := 40.0
const EDGE := Color("#D9A441")
const LINE := Color("#1A120C")
const COLORS: Array[Color] = [Color("#7A2E2E"), Color("#2B3F63")]
## Points of the arc of one slice.
const ARC_POINTS := 12

## Each {icon: Texture2D, text: String}.
var _slices: Array[Dictionary] = []
var _angle := 0.0


func _init(slices: Array[Dictionary]) -> void:
	_slices = slices
	custom_minimum_size = Vector2(SIDE, SIDE)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The slice under the pointer.
func slice_at_pointer() -> int:
	return posmod(roundi(-_angle / _slice_angle()), _slices.size())


## Shows this slice under the pointer, with no turning.
func stop_at(index: int) -> void:
	_turn(-index * _slice_angle())


## Turns for SPIN_SECONDS and stops at this slice, not always at its middle.
func spin_to(index: int) -> void:
	var off_center := randf_range(-0.35, 0.35) * _slice_angle()
	var target := -index * _slice_angle() + off_center - TURNS * TAU
	var tween := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_method(_turn, fposmod(_angle, TAU), target, SPIN_SECONDS)


func _slice_angle() -> float:
	return TAU / maxi(_slices.size(), 1)


func _turn(angle: float) -> void:
	_angle = angle
	queue_redraw()


func _draw() -> void:
	var center := size / 2.0
	var radius := minf(size.x, size.y) / 2.0 - 14.0
	for i in _slices.size():
		_draw_slice(center, radius, i)
	draw_set_transform(Vector2.ZERO)
	draw_arc(center, radius, 0.0, TAU, 64, LINE, 9.0, true)
	draw_arc(center, radius, 0.0, TAU, 64, EDGE, 5.0, true)
	draw_circle(center, 20.0, LINE)
	draw_circle(center, 16.0, EDGE)
	draw_set_transform(center - Vector2(0, radius))
	draw_colored_polygon(PackedVector2Array([Vector2(-15, -14), Vector2(15, -14), Vector2(0, 19)]), LINE)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -11), Vector2(10, -11), Vector2(0, 12)]), Color.WHITE)
	draw_set_transform(Vector2.ZERO)


## Drawn as if at the top, then turned into its place.
func _draw_slice(center: Vector2, radius: float, index: int) -> void:
	var half := _slice_angle() / 2.0
	draw_set_transform(center, _angle + index * _slice_angle())
	var points := PackedVector2Array([Vector2.ZERO])
	for p in ARC_POINTS + 1:
		points.append(Vector2.UP.rotated(lerpf(-half, half, float(p) / ARC_POINTS)) * radius)
	draw_colored_polygon(points, COLORS[index % COLORS.size()])
	draw_line(Vector2.ZERO, points[1], LINE, 3.0)
	var slice := _slices[index]
	var icon := slice["icon"] as Texture2D
	if icon != null:
		var art := icon.get_size() * (ICON / maxf(icon.get_width(), icon.get_height()))
		draw_texture_rect(icon, Rect2(Vector2(-art.x / 2.0, -radius * 0.68 - art.y / 2.0), art), false)
	var font := get_theme_default_font()
	var width := radius * 0.7
	var baseline := Vector2(-width / 2.0, -radius + 24.0)
	draw_string_outline(font, baseline, str(slice["text"]), HORIZONTAL_ALIGNMENT_CENTER, width, 16, 5, LINE)
	draw_string(font, baseline, str(slice["text"]), HORIZONTAL_ALIGNMENT_CENTER, width, 16, Color.WHITE)

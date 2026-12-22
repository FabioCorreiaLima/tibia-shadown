extends Control
## The spell's stars on an upgrade card: the ones it has (gold), the one this
## choice gives (glowing) and the ones still to come (dark). Drawn as shapes,
## so it doesn't depend on the font having a star sign.

const STAR_SIZE := 13.0
const GAP := 2.0
const GOLD := Color("#F2C14E")
const EMPTY := Color(0.16, 0.14, 0.12, 0.9)
const OUTLINE := Color("#2A1E10")

var stars_now := 0
var stars_next := 0
var stars_max := 0
var _time := 0.0


func setup(now: int, next: int, most: int) -> void:
	stars_now = now
	stars_next = next
	stars_max = most
	custom_minimum_size = Vector2(most * STAR_SIZE + maxi(most - 1, 0) * GAP, STAR_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The upgrade screen pauses the game; the new star keeps glowing.
	process_mode = Node.PROCESS_MODE_ALWAYS
	queue_redraw()


func _process(delta: float) -> void:
	if stars_next > stars_now:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var width := stars_max * STAR_SIZE + maxi(stars_max - 1, 0) * GAP
	var x := (size.x - width) * 0.5
	for i in stars_max:
		var center := Vector2(x + i * (STAR_SIZE + GAP) + STAR_SIZE * 0.5, size.y * 0.5)
		var fill := EMPTY
		var growth := 1.0
		if i < stars_now:
			fill = GOLD
		elif i < stars_next:
			var glow := 0.5 + 0.5 * sin(_time * 6.0)
			fill = GOLD.lerp(Color.WHITE, 0.45 * glow)
			growth = 1.0 + 0.18 * glow
		_draw_star(center, STAR_SIZE * 0.5 * growth, fill)


func _draw_star(center: Vector2, radius: float, fill: Color) -> void:
	var points := PackedVector2Array()
	for k in 10:
		var r := radius if k % 2 == 0 else radius * 0.45
		var angle := -PI * 0.5 + k * PI / 5.0
		points.append(center + Vector2(cos(angle), sin(angle)) * r)
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, OUTLINE, 1.0)

extends RefCounted
class_name SpellPatterns
## How the pieces of an area spell move, so two areas of the same class never
## look alike. Only the drawing: who gets hurt is the circle of the spell.
## A look (SpellLooks.LOOKS) names its pattern, the sheet of its "piece" and
## how much bigger it is drawn ("size").

const TURN_SECONDS := 0.38
const BURST_SECONDS := 0.3
const RAIN_SECONDS := 0.4
const RAY_SECONDS := 0.3
const SPIRAL_SECONDS := 0.45
## The blade of a sweep, and the fainter copies behind it.
const SWEEP_COPIES := 6
const SWEEP_GAP := 0.2
const BURST_PIECES := 12
const WHIRL_PIECES := 8
const WHIRL_SECONDS := 0.6
const RAYS := 6
const CROSS_RAYS := 4
const PIECES_PER_RAY := 4
const SPIRAL_PIECES := 20
const SPIRAL_TURNS := 2.0


## What fills the circle of an area: the pattern of the look, or two rings of
## pieces when it has none. `seconds` is how long a wave takes to grow.
static func fill(parent: Node, look: Dictionary, center: Vector2, radius: float, seconds: float = BURST_SECONDS) -> void:
	if look.has("base"):
		_blast(parent, look, look["base"], center, radius, true)
	match look.get("pattern", ""):
		"": _rings(parent, look, center, radius)
		"sweep": _sweep(parent, look, center, radius)
		"burst": _burst(parent, look, center, radius)
		"rain": _rain(parent, look, center, radius)
		"rays": _rays(parent, look, center, radius, RAYS, randf() * TAU)
		"cross": _rays(parent, look, center, radius, CROSS_RAYS, 0.0)
		"spiral": _spiral(parent, look, center, radius)
		"blast": _blast(parent, look, look["piece"], center, radius, look.get("under", false))
		"whirl": _whirl(parent, look, center, radius)
		"swell": _swell(parent, look, center, radius, seconds)
		_: push_error("Unknown spell pattern: %s" % look["pattern"])


static func _rings(parent: Node, look: Dictionary, center: Vector2, radius: float) -> void:
	SpellVisuals.ring(parent, look, center, radius * 0.55)
	SpellVisuals.ring(parent, look, center, radius * 0.95, 0.03)


## One long blade that goes all the way round.
static func _sweep(parent: Node, look: Dictionary, center: Vector2, radius: float) -> void:
	var pivot := Node2D.new()
	pivot.position = center + SpellVisuals.CHEST
	pivot.rotation = randf() * TAU
	parent.add_child(pivot)
	for i in SWEEP_COPIES:
		var blade := _piece(pivot, look, Vector2(radius * 0.55, 0.0), 0.0, 0.0, true)
		if blade == null:
			break
		blade.scale = Vector2.ONE * radius * 0.9 / _width(blade)
		blade.position = blade.position.rotated(-SWEEP_GAP * i)
		blade.rotation = -SWEEP_GAP * i
		blade.modulate.a = 1.0 - float(i) / SWEEP_COPIES
	var turn := pivot.create_tween()
	turn.tween_property(pivot, "rotation", pivot.rotation + TAU, TURN_SECONDS)
	turn.tween_property(pivot, "modulate:a", 0.0, 0.1)
	turn.tween_callback(pivot.queue_free)


## Pieces thrown from the middle to the edge, all at once.
static func _burst(parent: Node, look: Dictionary, center: Vector2, radius: float) -> void:
	for i in BURST_PIECES:
		var way := Vector2.from_angle(TAU * float(i) / BURST_PIECES)
		var piece := _piece(parent, look, center + SpellVisuals.CHEST + way * 10.0, way.angle(), 0.0, true)
		if piece == null:
			return
		var flight := piece.create_tween()
		flight.tween_property(piece, "position", center + SpellVisuals.CHEST + way * radius, BURST_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		flight.tween_property(piece, "modulate:a", 0.0, 0.12)
		flight.tween_callback(piece.queue_free)


## Pieces that leave the middle turning, like a tornado that opens.
static func _whirl(parent: Node, look: Dictionary, center: Vector2, radius: float) -> void:
	var pivot := Node2D.new()
	pivot.position = center + SpellVisuals.CHEST
	parent.add_child(pivot)
	for i in WHIRL_PIECES:
		var way := Vector2.from_angle(TAU * float(i) / WHIRL_PIECES)
		var piece := _piece(pivot, look, way * radius * 0.15, way.angle(), 0.0, true)
		if piece == null:
			break
		piece.create_tween().tween_property(piece, "position", way * radius * 0.9, WHIRL_SECONDS)
	var turn := pivot.create_tween()
	turn.tween_property(pivot, "rotation", TAU, WHIRL_SECONDS)
	turn.tween_property(pivot, "modulate:a", 0.0, 0.15)
	turn.tween_callback(pivot.queue_free)


## Pieces that land here and there, one after the other.
static func _rain(parent: Node, look: Dictionary, center: Vector2, radius: float) -> void:
	var count := clampi(roundi(radius / 10.0), 7, 14)
	for i in count:
		# Golden angle: scattered, but never two on the same spot nor an empty side.
		var at := Vector2.from_angle(i * 2.4) * radius * sqrt((i + 0.5) / count) * 0.92
		_piece(parent, look, center + at, 0.0, randf() * RAIN_SECONDS)


## Lines of pieces that open from the middle outwards.
static func _rays(parent: Node, look: Dictionary, center: Vector2, radius: float, rays: int, start: float) -> void:
	for ray in rays:
		var way := Vector2.from_angle(start + TAU * float(ray) / rays)
		for i in PIECES_PER_RAY:
			var share := (i + 1.0) / PIECES_PER_RAY
			_piece(parent, look, center + way * radius * share * 0.95, 0.0, RAY_SECONDS * (share - 1.0 / PIECES_PER_RAY))


static func _spiral(parent: Node, look: Dictionary, center: Vector2, radius: float) -> void:
	for i in SPIRAL_PIECES:
		var share := (i + 1.0) / SPIRAL_PIECES
		var at := Vector2.from_angle(share * SPIRAL_TURNS * TAU) * radius * sqrt(share) * 0.95
		_piece(parent, look, center + at, 0.0, SPIRAL_SECONDS * share)


## One explosion as big as the area.
static func _blast(parent: Node, look: Dictionary, sheet: String, center: Vector2, radius: float, under: bool) -> void:
	var piece := SpellVisuals.play(parent, look, sheet, center if under else center + SpellVisuals.CHEST)
	if piece == null:
		return
	piece.scale = Vector2.ONE * radius * 2.0 / _width(piece)
	if under:
		piece.z_index = SpellVisuals.GROUND_LAYER


## A ring that grows with the wave.
static func _swell(parent: Node, look: Dictionary, center: Vector2, radius: float, seconds: float) -> void:
	var piece := _piece(parent, look, center, 0.0, 0.0, true)
	if piece == null:
		return
	piece.scale = Vector2.ONE * 0.3
	var growth := piece.create_tween()
	growth.tween_property(piece, "scale", Vector2.ONE * radius * 2.0 / _width(piece), seconds)
	growth.tween_property(piece, "modulate:a", 0.0, 0.2)
	growth.tween_callback(piece.queue_free)


static func _piece(parent: Node, look: Dictionary, at: Vector2, angle: float, delay: float = 0.0, loop: bool = false) -> AnimatedSprite2D:
	var piece := SpellVisuals.play(parent, look, look["piece"], at, angle, delay, loop)
	if piece != null:
		piece.scale = Vector2.ONE * float(look.get("size", 1.0))
	return piece


static func _width(piece: AnimatedSprite2D) -> float:
	return float(piece.sprite_frames.get_frame_texture("default", 0).get_width())

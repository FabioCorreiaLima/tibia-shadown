extends Node2D
class_name StageAtmosphere
## The weather and floating specks of a stage, set by its layout
## ("weather" and "particles" in world/stages/*/layouts/<id>.json):
##   weather    "rain": rain over the visible area, its looping sound on the
##              AMBIENT bus, and now and then a lightning flash with thunder
##   particles  "dust", "embers", "fireflies", "snow", "spores", "souls",
##              "sparkles", "petals" or "bubbles": slow specks drifting over the stage
## The node follows the camera, so the effects always cover the screen, and
## the particles live in world space, so they don't slide when the camera moves.

const RAIN_SOUND := preload("res://audio/ambient/rain_loop.ogg")
const THUNDER_SOUND := preload("res://audio/ambient/thunder.ogg")
const AMBIENT_BUS := &"AMBIENT"
## Rain volume: loud enough to be heard, well under the attacks and hits.
const RAIN_VOLUME_DB := -15.0
const THUNDER_VOLUME_DB := -9.0
## Seconds between lightning flashes, picked at random in this range.
const LIGHTNING_EVERY := Vector2(14.0, 30.0)

## colour, amount per 100k px² of screen, lifetime, speed, size in px, glow
const SPECKS := {
	"dust": [Color(0.95, 0.9, 0.78, 0.35), 6.0, 7.0, 6.0, 1.0, false],
	"embers": [Color(1.0, 0.55, 0.2, 0.9), 7.0, 4.0, 22.0, 1.0, true],
	"fireflies": [Color(0.85, 1.0, 0.45, 0.9), 3.0, 6.0, 8.0, 1.0, true],
	"snow": [Color(1.0, 1.0, 1.0, 0.85), 14.0, 8.0, 16.0, 1.5, false],
	"spores": [Color(0.6, 1.0, 0.35, 0.7), 6.0, 7.0, 7.0, 1.0, true],
	"souls": [Color(0.45, 1.0, 0.75, 0.8), 5.0, 5.0, 14.0, 1.5, true],
	"sparkles": [Color(0.8, 0.9, 1.0, 0.9), 5.0, 3.0, 4.0, 1.0, true],
	"bubbles": [Color(0.7, 0.95, 1.0, 0.6), 6.0, 6.0, 20.0, 1.2, true],
	"petals": [Color(1.0, 0.75, 0.85, 0.85), 4.0, 8.0, 12.0, 1.5, false],
}

var weather := ""
var particles := ""
var rain: CPUParticles2D
var specks: CPUParticles2D
var rain_player: AudioStreamPlayer
var thunder_player: AudioStreamPlayer
var flashes := 0
var _next_flash := 0.0
var _rng := RandomNumberGenerator.new()


func setup(weather_kind: String, particle_kind: String) -> void:
	weather = weather_kind
	particles = particle_kind


func _ready() -> void:
	name = "StageAtmosphere"
	z_index = 40
	_rng.randomize()
	if weather == "rain":
		_build_rain()
	if SPECKS.has(particles):
		_build_specks(particles)
	_fit_to_view()
	get_viewport().size_changed.connect(_fit_to_view)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		global_position = camera.get_screen_center_position()
	if weather == "rain":
		_next_flash -= delta
		if _next_flash <= 0.0:
			_flash()


## The visible area in world units, so effects cover the screen at any zoom.
func view_size() -> Vector2:
	var size := get_viewport().get_visible_rect().size
	var camera := get_viewport().get_camera_2d()
	if camera != null and camera.zoom.x > 0.0:
		size /= camera.zoom
	return size


func _fit_to_view() -> void:
	var size := view_size() + Vector2(64, 64)
	var area := size.x * size.y
	if rain != null:
		rain.emission_rect_extents = Vector2(size.x * 0.6, 4.0)
		rain.position = Vector2(-20.0, -size.y * 0.5 - 10.0)
		rain.amount = clampi(int(area / 900.0), 60, 500)
	if specks != null:
		var spec: Array = SPECKS[particles]
		specks.emission_rect_extents = size * 0.5
		specks.amount = clampi(int(area / 100000.0 * float(spec[1]) * 10.0), 8, 160)


func _build_rain() -> void:
	rain = CPUParticles2D.new()
	rain.name = "Rain"
	rain.local_coords = false
	rain.texture = _streak_texture()
	rain.lifetime = 0.7
	rain.preprocess = 0.7
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.direction = Vector2(-0.22, 1.0)
	rain.spread = 3.0
	rain.gravity = Vector2(0, 300)
	rain.initial_velocity_min = 420.0
	rain.initial_velocity_max = 520.0
	rain.particle_flag_align_y = true
	rain.color = Color(0.82, 0.9, 1.0, 0.75)
	add_child(rain)
	rain_player = AudioStreamPlayer.new()
	rain_player.name = "RainSound"
	var loop := RAIN_SOUND.duplicate() as AudioStreamOggVorbis
	loop.loop = true
	rain_player.stream = loop
	rain_player.volume_db = RAIN_VOLUME_DB
	rain_player.bus = _bus()
	rain_player.autoplay = true
	add_child(rain_player)
	thunder_player = AudioStreamPlayer.new()
	thunder_player.name = "ThunderSound"
	thunder_player.stream = THUNDER_SOUND
	thunder_player.volume_db = THUNDER_VOLUME_DB
	thunder_player.bus = _bus()
	add_child(thunder_player)
	_next_flash = _rng.randf_range(LIGHTNING_EVERY.x * 0.5, LIGHTNING_EVERY.y * 0.5)


func _build_specks(kind: String) -> void:
	var spec: Array = SPECKS[kind]
	specks = CPUParticles2D.new()
	specks.name = "Specks"
	specks.local_coords = false
	specks.texture = _dot_texture(bool(spec[5]))
	specks.lifetime = float(spec[2])
	specks.preprocess = float(spec[2])
	specks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	specks.spread = 180.0
	specks.gravity = Vector2.ZERO
	var speed := float(spec[3])
	specks.initial_velocity_min = speed * 0.5
	specks.initial_velocity_max = speed
	specks.scale_amount_min = float(spec[4]) * 0.6
	specks.scale_amount_max = float(spec[4])
	match kind:
		"embers", "souls", "bubbles":
			specks.direction = Vector2(0, -1)
			specks.spread = 25.0
		"snow", "petals":
			specks.direction = Vector2(-0.3, 1)
			specks.spread = 20.0
			specks.angular_velocity_min = -60.0
			specks.angular_velocity_max = 60.0
	var fade := Gradient.new()
	var c: Color = spec[0]
	fade.set_color(0, Color(c, 0.0))
	fade.set_color(1, Color(c, 0.0))
	fade.add_point(0.2, c)
	fade.add_point(0.8, c)
	specks.color_ramp = fade
	add_child(specks)


func _flash() -> void:
	_next_flash = _rng.randf_range(LIGHTNING_EVERY.x, LIGHTNING_EVERY.y)
	flashes += 1
	var tint := get_parent().get_node_or_null("StageTint") as CanvasModulate
	if tint == null:
		tint = get_tree().current_scene.get_node_or_null("StageTint") as CanvasModulate
	if tint != null:
		var base := tint.color
		var tween := create_tween()
		tween.tween_property(tint, "color", Color(1.35, 1.35, 1.5), 0.06)
		tween.tween_property(tint, "color", base, 0.12)
		tween.tween_property(tint, "color", Color(1.2, 1.2, 1.35), 0.05)
		tween.tween_property(tint, "color", base, 0.5)
	if thunder_player != null:
		get_tree().create_timer(_rng.randf_range(0.4, 1.6)).timeout.connect(thunder_player.play)


func _bus() -> StringName:
	return AMBIENT_BUS if AudioServer.get_bus_index(AMBIENT_BUS) >= 0 else &"Master"


static func _streak_texture() -> Texture2D:
	var img := Image.create(2, 10, false, Image.FORMAT_RGBA8)
	for y in 10:
		for x in 2:
			img.set_pixel(x, y, Color(1, 1, 1, (0.3 + 0.7 * float(y) / 9.0) * (1.0 if x == 0 else 0.45)))
	return ImageTexture.create_from_image(img)


static func _dot_texture(soft: bool) -> Texture2D:
	var size := 5 if soft else 2
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var mid := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d: float = Vector2(x - mid, y - mid).length() / maxf(mid, 0.5)
			var a: float = 1.0 if not soft else clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

class_name PortalGate
extends Node2D
## The drawing of the town portal: the gate standing over a rune circle. A
## trip gives it the colour of the stage and lights one rune a second.

const GATE_SCALE := 1.25
const GATE_CENTER := Vector2(0, -26)
const CIRCLE_SCALE := Vector2(1.7, 0.8)
const CIRCLE_CENTER := Vector2(0, 14)
## The runes light up on the ground, in front of the circle.
const RUNE_SPACING := 30.0
const RUNES_Y := 42.0
const LIGHTS := {
	"arcane": Color("#B48CF0"), "verdant": Color("#7ED88A"),
	"ember": Color("#F09A5A"), "tide": Color("#6CC8F0"),
}

var theme := ""
var _gate: AnimatedSprite2D
var _circle: AnimatedSprite2D
var _glow: PointLight2D
var _runes: Node2D
var _lighting: Tween


func _ready() -> void:
	_circle = PixelEffect.add(self, _loop("rune_circle", PortalEffects.DEFAULT_THEME), CIRCLE_CENTER)
	_circle.name = "Circle"
	_circle.scale = CIRCLE_SCALE
	_circle.z_index = 0
	_gate = PixelEffect.add(self, _loop("portal_idle", PortalEffects.DEFAULT_THEME), GATE_CENTER)
	_gate.name = "Gate"
	_gate.scale = Vector2.ONE * GATE_SCALE
	_gate.z_index = 0
	_gate.animation_finished.connect(_gate.play.bind("idle"))
	_glow = PointLight2D.new()
	_glow.texture = _light_texture()
	_glow.energy = 0.6
	_glow.position = GATE_CENTER
	add_child(_glow)
	_runes = Node2D.new()
	_runes.name = "Runes"
	_runes.position = Vector2(0, RUNES_Y)
	add_child(_runes)
	show_theme(PortalEffects.DEFAULT_THEME)


## Opens the gate in another colour.
func show_theme(new_theme: String) -> void:
	if theme == new_theme:
		return
	theme = new_theme
	_glow.color = LIGHTS[theme]
	_circle.sprite_frames = _loop("rune_circle", theme)
	_circle.play()
	_gate.sprite_frames = _gate_frames(theme)
	_gate.play("open")


## Lights the runes one by one over the countdown.
func light_runes(seconds: float) -> void:
	clear_runes()
	_lighting = create_tween()
	for i in PortalEffects.GLYPHS:
		_lighting.tween_callback(_light_rune.bind(i))
		_lighting.tween_interval(seconds / PortalEffects.GLYPHS)


func clear_runes() -> void:
	if _lighting != null:
		_lighting.kill()
	for rune in _runes.get_children():
		rune.queue_free()


func _light_rune(index: int) -> void:
	var at := Vector2((index - (PortalEffects.GLYPHS - 1) / 2.0) * RUNE_SPACING, 0)
	PortalEffects.play(_runes, "%s_rune_%d" % [theme, index + 1], at, true).z_index = 0


static func _loop(sheet: String, of_theme: String) -> SpriteFrames:
	return PixelEffect.frames(PortalEffects.path("%s_%s" % [of_theme, sheet]), true)


static func _gate_frames(of_theme: String) -> SpriteFrames:
	var out := SpriteFrames.new()
	for part in ["open", "idle"]:
		out.add_animation(part)
		out.set_animation_loop(part, part == "idle")
		out.set_animation_speed(part, PixelEffect.FPS)
		PixelEffect.add_sheet(out, part, PortalEffects.path("%s_portal_%s" % [of_theme, part]))
	return out


## A soft round light.
static func _light_texture() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 160
	texture.height = 160
	return texture

class_name PortalGate
extends Node2D
## The town portal: a stone arch with a whirl turning inside and a rune circle
## at its steps. A trip gives them the colour of the stage and lights one rune
## a second.

const ARCH := preload("res://world/town/art/portal_arch.png")
const WHIRL := preload("res://world/town/art/portal_whirl.png")
## The colour of the picture, while nobody is leaving.
const REST_THEME := "tide"
const TURN_SECONDS := 9.0
const CHANGE_SECONDS := 0.5
const CIRCLE_SCALE := Vector2(1.7, 0.8)
const CIRCLE_CENTER := Vector2(0, 14)
## The runes light up on the ground, in front of the circle.
const RUNE_SPACING := 30.0
const RUNES_Y := 42.0
const LIGHTS := {
	"arcane": Color("#B48CF0"), "verdant": Color("#7ED88A"),
	"ember": Color("#F09A5A"), "tide": Color("#4CB4FF"),
}

var theme := ""
var _circle: AnimatedSprite2D
var _whirl: Sprite2D
var _glow: PointLight2D
var _runes: Node2D
var _lighting: Tween


## `art` tells where the opening of the arch is: {arch: top left of the
## picture, center: middle of the opening}, from the foot of the steps.
func setup(art: Dictionary) -> void:
	var center := _point(art.get("center", [0, -64]))
	_whirl = _sprite("Whirl", WHIRL, center)
	_whirl.create_tween().set_loops().tween_property(_whirl, "rotation", TAU, TURN_SECONDS).from(0.0)
	_sprite("Arch", ARCH, _point(art.get("arch", [0, 0])) + ARCH.get_size() / 2.0)
	_circle = PixelEffect.add(self, _circle_frames(REST_THEME), CIRCLE_CENTER)
	_circle.name = "Circle"
	_circle.scale = CIRCLE_SCALE
	# On the ground: under whoever stands on it.
	_circle.z_index = -1
	_glow = PointLight2D.new()
	_glow.texture = _light_texture()
	_glow.energy = 0.6
	_glow.position = center
	add_child(_glow)
	_runes = Node2D.new()
	_runes.name = "Runes"
	_runes.position = Vector2(0, RUNES_Y)
	add_child(_runes)
	show_theme(REST_THEME)


## Turns the whirl to another colour.
func show_theme(new_theme: String) -> void:
	if theme == new_theme:
		return
	theme = new_theme
	_glow.color = LIGHTS[theme]
	_circle.sprite_frames = _circle_frames(theme)
	_circle.play()
	create_tween().tween_property(_whirl, "modulate", LIGHTS[theme], CHANGE_SECONDS)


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


func _sprite(node_name: String, texture: Texture2D, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = at
	add_child(sprite)
	return sprite


static func _point(pair: Array) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))


static func _circle_frames(of_theme: String) -> SpriteFrames:
	return PixelEffect.frames(PortalEffects.path("%s_rune_circle" % of_theme), true)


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

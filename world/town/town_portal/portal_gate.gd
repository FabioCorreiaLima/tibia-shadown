class_name PortalGate
extends Node2D
## The drawing of the town portal: a stone arch with a whirl turning inside
## and a rune circle at its steps. It is dark until a stage gives it a colour.

const ARCH := preload("res://world/town/art/portal_arch.png")
const WHIRL := preload("res://world/town/art/portal_whirl.png")
const ASLEEP := Color("#26344A")
const TURN_SECONDS := 9.0
const CHANGE_SECONDS := 0.5
const CIRCLE_SCALE := Vector2(1.7, 0.8)
const CIRCLE_CENTER := Vector2(0, 14)
## The runes lie on the ground, in front of the circle.
const RUNE_SPACING := 30.0
const RUNES_Y := 42.0
const LIGHTS := {
	"arcane": Color("#B48CF0"), "verdant": Color("#7ED88A"),
	"ember": Color("#F09A5A"), "tide": Color("#4CB4FF"),
}

## The colours it is open in, or "" while it sleeps.
var theme := ""
var _circle: AnimatedSprite2D
var _whirl: Sprite2D
var _glow: PointLight2D
var _runes: Node2D


## `art` tells where the opening of the arch is: {arch: top left of the
## picture, center: middle of the opening}, from the foot of the steps.
func setup(art: Dictionary) -> void:
	var center := _point(art.get("center", [0, -64]))
	_whirl = _sprite("Whirl", WHIRL, center)
	_whirl.create_tween().set_loops().tween_property(_whirl, "rotation", TAU, TURN_SECONDS).from(0.0)
	_sprite("Arch", ARCH, _point(art.get("arch", [0, 0])) + ARCH.get_size() / 2.0)
	_circle = PixelEffect.add(self, PixelEffect.frames(PortalEffects.path("%s_rune_circle" % PortalEffects.DEFAULT_THEME), true), CIRCLE_CENTER)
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
	_whirl.modulate = ASLEEP


## Nobody picked a hunt: a dark whirl and nothing lit.
func sleep() -> void:
	theme = ""
	_light_up(false)
	_change_whirl(ASLEEP)


## Opens in the colour of a stage, with its runes on the ground.
func wake(new_theme: String) -> void:
	theme = new_theme
	_light_up(true)
	_change_whirl(LIGHTS[theme])
	_glow.color = LIGHTS[theme]
	_circle.sprite_frames = PixelEffect.frames(PortalEffects.path("%s_rune_circle" % theme), true)
	_circle.play()
	for i in PortalEffects.GLYPHS:
		var at := Vector2((i - (PortalEffects.GLYPHS - 1) / 2.0) * RUNE_SPACING, 0)
		PortalEffects.play(_runes, "%s_rune_%d" % [theme, i + 1], at, true).z_index = 0


func _light_up(on: bool) -> void:
	_glow.visible = on
	_circle.visible = on
	for rune in _runes.get_children():
		rune.queue_free()


func _change_whirl(color: Color) -> void:
	create_tween().tween_property(_whirl, "modulate", color, CHANGE_SECONDS)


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

class_name RaidPortal
extends Node2D
## The red portal of the invasion: it opens in the middle of the square when the
## last monster falls and leads to the boss. The town asks who comes close
## whether to go in, because the trip costs stamina.

const WHIRL := preload("res://world/town/art/portal_whirl.png")
const THEME := "ember"
const COLOR := Color("#FF5A3C")
const TURN_SECONDS := 5.0
const WHIRL_AT := Vector2(0, -38)
const WHIRL_SCALE := Vector2(0.62, 0.62)
const OPEN_SECONDS := 0.6

var boss_name := ""


func _init(boss_title: String) -> void:
	name = "RaidPortal"
	boss_name = boss_title
	var circle := PixelEffect.add(self, PixelEffect.frames(PortalEffects.path("%s_rune_circle" % THEME), true), Vector2.ZERO)
	circle.name = "Circle"
	circle.scale = Vector2(1.7, 0.8)
	circle.z_index = -1
	circle.play()
	var whirl := Sprite2D.new()
	whirl.name = "Whirl"
	whirl.texture = WHIRL
	whirl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	whirl.position = WHIRL_AT
	whirl.modulate = COLOR
	add_child(whirl)
	var glow := PointLight2D.new()
	glow.texture = PortalGate.light_texture()
	glow.color = COLOR
	glow.energy = 0.9
	glow.position = WHIRL_AT
	add_child(glow)
	add_child(TownSprites.name_tag(boss_name, Color("#FFB49A"), -90.0))


func _ready() -> void:
	var whirl := $Whirl as Sprite2D
	whirl.create_tween().set_loops().tween_property(whirl, "rotation", TAU, TURN_SECONDS).from(0.0)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(whirl, "scale", WHIRL_SCALE, OPEN_SECONDS).from(Vector2.ZERO)

class_name LootDrop
extends Node2D
## An item a monster dropped, lying on the ground. Walking near it picks it up.
## This is only the picture: the server puts the item in the bag when the stage
## ends, picked up or not.

const PICKUP_RADIUS := 42.0
const ICON_SIZE := 22.0
## Seconds on the ground before it can be picked up, so the drop is seen.
const SETTLE_SECONDS := 0.5
const FLY_SPEED := 320.0

var item_id := ""
var quantity := 1
## What makes this piece better than the ordinary item; empty for a common one.
var quality: Dictionary = {}
var _age := 0.0
var _picked := false


func setup(id: String, qty: int, from: Vector2, to: Vector2) -> void:
	item_id = id
	quantity = qty
	position = from
	var hop := create_tween()
	hop.tween_property(self, "position", to, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _ready() -> void:
	add_to_group(&"loot_drop")
	var icon := Sprite2D.new()
	icon.name = "Icon"
	icon.texture = ItemDatabase.icon(item_id)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if icon.texture != null:
		icon.scale = Vector2.ONE * ICON_SIZE / maxf(icon.texture.get_width(), 1.0)
	icon.position.y = -ICON_SIZE * 0.5
	add_child(icon)
	var label := Label.new()
	label.name = "ItemName"
	var item_name := str(ItemDatabase.get_item(item_id).get("name", item_id))
	label.text = "%s x%d" % [item_name, quantity] if quantity > 1 else item_name
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", ItemDatabase.rarity_color(ItemDatabase.rarity_of(quality)))
	label.add_theme_color_override("font_outline_color", Color("#140E16"))
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(120, 12)
	label.position = Vector2(-60, 1)
	add_child(label)


func _process(delta: float) -> void:
	_age += delta
	if _age < SETTLE_SECONDS:
		return
	var player := Groups.first_player(self)
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if not _picked:
		_picked = distance <= PICKUP_RADIUS
		return
	if distance < 6.0:
		queue_free()
		return
	global_position = global_position.move_toward(player.global_position, FLY_SPEED * delta)

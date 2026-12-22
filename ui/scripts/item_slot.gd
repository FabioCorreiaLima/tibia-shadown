class_name ItemSlot
extends Button
## A square inventory slot: sunken stone with a bronze rim, the item icon,
## a rarity-coloured edge and the stack count.  Empty equipment slots show a
## faint silhouette of what goes there.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT_TEXTURE: Texture2D = preload("res://ui/art/fantasy/item_slot.png")

const WEAR_GOOD := Color("#8EE08A")
const WEAR_LOW := Color("#F07A6A")

var item_id := ""
var quantity := 0
var placeholder := ""
var selected := false:
	set(value):
		selected = value
		queue_redraw()

## Shows the padlock of an item the player locked.
var locked := false:
	set(value):
		locked = value
		_lock_mark.visible = value

## What the server rolled for this piece; empty for a common one.
var quality: Dictionary = {}:
	set(value):
		quality = value
		queue_redraw()

## Bar at the bottom with the uses left, from 0 to 1; hidden while as good as new.
var wear := 1.0:
	set(value):
		wear = value
		queue_redraw()

## Drag and drop: what this slot holds ({} = nothing to drag), and who
## handles an item dropped on it (called with the dragged slot's drag_source).
var drag_source: Dictionary = {}:
	set(value):
		drag_source = value
		# An item in hand is dragged by itself; an empty slot lets the finger
		# scroll the list it is in.
		mouse_filter = Control.MOUSE_FILTER_PASS if value.is_empty() else Control.MOUSE_FILTER_STOP
var drop_target: Callable = Callable()

var _icon: TextureRect
var _qty_label: Label
var _lock_mark: Control


func _init(slot_size: float = 56.0) -> void:
	custom_minimum_size = Vector2(slot_size, slot_size)
	focus_mode = Control.FOCUS_ALL
	clip_contents = false
	var style := StyleBoxTexture.new()
	style.texture = SLOT_TEXTURE
	style.texture_margin_left = 8
	style.texture_margin_right = 8
	style.texture_margin_top = 8
	style.texture_margin_bottom = 8
	for state in ["normal", "pressed", "disabled", "hover"]:
		add_theme_stylebox_override(state, style)
	var hover := style.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.35, 1.25, 1.1)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("focus", _focus_ring())

	_icon = TextureRect.new()
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.offset_left = 7
	_icon.offset_top = 7
	_icon.offset_right = -7
	_icon.offset_bottom = -7
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_qty_label = Label.new()
	_qty_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_qty_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_qty_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_qty_label.offset_right = -5
	_qty_label.offset_bottom = -2
	_qty_label.add_theme_font_size_override("font_size", 13)
	_qty_label.add_theme_color_override("font_color", Color("#F2E4C4"))
	_qty_label.add_theme_color_override("font_outline_color", Color("#0C0806"))
	_qty_label.add_theme_constant_override("outline_size", 4)
	_qty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_qty_label)

	_lock_mark = PixelUI.make_pixel_icon("lock", Vector2(16, 16))
	_lock_mark.name = "Lock"
	_lock_mark.position = Vector2(4, 4)
	_lock_mark.visible = false
	add_child(_lock_mark)


static func _focus_ring() -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color("#F2D27A")
	ring.set_border_width_all(2)
	return ring


func set_item(new_item_id: String, new_quantity: int = 1, new_placeholder: String = "", new_quality: Dictionary = {}) -> void:
	quality = new_quality
	item_id = new_item_id
	quantity = new_quantity
	placeholder = new_placeholder
	if not item_id.is_empty():
		_icon.texture = ItemDatabase.icon(item_id)
		_icon.modulate = Color.WHITE
		tooltip_text = str(ItemDatabase.get_item(item_id).get("name", ""))
	elif not placeholder.is_empty():
		_icon.texture = ItemDatabase.icon(ItemDatabase.SLOT_PLACEHOLDER.get(placeholder, ""))
		_icon.modulate = Color(0.0, 0.0, 0.0, 0.45)
		tooltip_text = ItemDatabase.SLOT_NAMES.get(placeholder, "")
	else:
		_icon.texture = null
		tooltip_text = ""
	_qty_label.text = str(quantity) if quantity > 1 else ""
	queue_redraw()


## The character's own copy: how worn down it is.
func show_own_copy() -> void:
	var most := ItemDatabase.max_durability(item_id)
	wear = float(ApiClient.uses_left(item_id)) / most if most > 0 else 1.0


func _draw() -> void:
	var rect := Rect2(Vector2(3, 3), size - Vector2(6, 6))
	if not item_id.is_empty():
		var rarity := ItemDatabase.rarity_of(quality)
		var color := ItemDatabase.rarity_color(rarity)
		draw_rect(rect, Color(color, 0.14 if rarity == "common" else 0.28), true)
		if rarity != "common":
			draw_rect(rect, color, false, 3.0)
	if not item_id.is_empty() and wear < 1.0:
		_draw_wear_bar()
	if selected:
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color("#F2D27A"), false, 3.0)



## Red all the way when nothing is left, so a broken item stands out.
func _draw_wear_bar() -> void:
	var bar := Rect2(5, size.y - 8, size.x - 10, 4)
	draw_rect(bar, Color("#1A0F0A") if wear > 0.0 else WEAR_LOW)
	bar.size.x *= wear
	draw_rect(bar, WEAR_GOOD if wear > 0.25 else WEAR_LOW)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_id.is_empty() or drag_source.is_empty():
		return null
	var preview := TextureRect.new()
	preview.texture = ItemDatabase.icon(item_id)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.custom_minimum_size = size * 0.9
	preview.size = size * 0.9
	preview.modulate = Color(1, 1, 1, 0.85)
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = -preview.size * 0.5
	set_drag_preview(holder)
	return {"item_slot_drag": true, "source": drag_source.duplicate(), "item_id": item_id}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return drop_target.is_valid() and data is Dictionary and bool(data.get("item_slot_drag", false))


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if drop_target.is_valid():
		drop_target.call(data.get("source", {}))

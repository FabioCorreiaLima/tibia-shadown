class_name IconCard
extends PanelContainer
## A line of a window as a card: a picture, a title with details beside it and,
## at the foot, what it costs and the button. Build one with for_item(),
## for_art() or for_player() and add what it needs.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const PICTURE := 52.0
const FIGURE := 72.0
const GOOD := Color("#8EE08A")
const BAD := Color("#F07A6A")
const MEDALS: Array[Color] = [Color("#FFD766"), Color("#D5DCE4"), Color("#D8955A")]

var _column: VBoxContainer
var _row: HBoxContainer
var _details: VBoxContainer
var _foot: HBoxContainer


func _init(picture: Control, title: String, title_color: Color = PixelUI.LIGHT_TEXT) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", FantasySkin.card_style())
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 8)
	add_child(_column)
	_row = _line()
	_column.add_child(_row)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(picture)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_details.add_theme_constant_override("separation", 3)
	_row.add_child(_details)
	add_text(title, title_color, 16)


## A piece of an item, with its name in the color of its rarity. Touching the
## picture opens its information under the card; `suffix` goes after the name.
static func for_item(item_id: String, quantity: int = 1, suffix: String = "", quality: Dictionary = {}) -> IconCard:
	var slot := item_slot(item_id, quantity, PICTURE, quality)
	var item_name := str(ItemDatabase.get_item(item_id).get("name", item_id))
	var card := IconCard.new(slot, item_name + suffix, ItemDatabase.rarity_color(ItemDatabase.rarity_of(quality)))
	slot.pressed.connect(func() -> void: ItemInfo.toggle(card, item_id, "", quality))
	return card


## One of the pictures of ArtIcons.
static func for_art(meaning: String, title: String, title_color: Color = PixelUI.GOLD) -> IconCard:
	return IconCard.new(PixelUI.make_icon(ArtIcons.texture(meaning), PICTURE), title, title_color)


## Another character: the figure of the vocation with its place or role written
## over the feet, the name with the level, and the vocation.
static func for_player(row: Dictionary, badge: String, is_own: bool, badge_color: Color = PixelUI.LIGHT_TEXT) -> IconCard:
	var vocation := str(row.get("vocation") if row.get("vocation") != null else "").to_lower()
	var title := "%s (%d)" % [row.get("name", ""), int(row.get("level", 1))]
	var card := IconCard.new(_figure(vocation, badge, badge_color), title, PixelUI.GOLD if is_own else PixelUI.LIGHT_TEXT)
	if not vocation.is_empty():
		card.add_text("Vocação: %s" % ItemDatabase.VOCATION_NAMES.get(vocation, vocation.capitalize()))
	return card


static func _figure(vocation: String, badge: String, badge_color: Color) -> Control:
	var face := ClassManager.portrait_of(vocation)
	var figure := PixelUI.make_icon(face if face != null else ArtIcons.texture("person"), FIGURE)
	if badge.is_empty():
		return figure
	var tag := Label.new()
	tag.name = "Badge"
	tag.text = badge
	tag.add_theme_font_size_override("font_size", 16)
	tag.add_theme_color_override("font_color", badge_color)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.03, 0.8)
	style.set_corner_radius_all(4)
	style.content_margin_left = 6
	style.content_margin_right = 6
	tag.add_theme_stylebox_override("normal", style)
	figure.add_child(tag)
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return figure


## The color of a place in a table: gold, silver and bronze for the first three.
static func place_color(place: int) -> Color:
	return MEDALS[place - 1] if place >= 1 and place <= MEDALS.size() else PixelUI.LIGHT_TEXT


static func item_slot(item_id: String, quantity: int, side: float, quality: Dictionary = {}) -> ItemSlot:
	var slot := ItemSlot.new(side)
	slot.name = "Info_%s" % item_id
	slot.set_item(item_id, quantity, "", quality)
	return slot


## An item that is spent, with how many the bag has of what is needed; touching
## it opens its information under this card.
func item_count(item_id: String, needed: int) -> HBoxContainer:
	var has := PlayerInventory.count_free(item_id)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var slot := item_slot(item_id, 1, 40.0)
	slot.pressed.connect(func() -> void: ItemInfo.toggle(self, item_id))
	box.add_child(slot)
	var count := PixelUI.make_label("%d/%d" % [has, needed], 16, GOOD if has >= needed else BAD, false)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(count)
	return box


func add_text(text: String, color: Color = PixelUI.MUTED_TEXT, font_size: int = 14) -> Label:
	var label := PixelUI.make_label(text, font_size, color, false)
	_details.add_child(label)
	return label


## Draws a line of this color around the card.
func set_outline(color: Color) -> void:
	var line := Panel.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = color
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	# Over the frame of the card, outside its margins.
	style.expand_margin_left = 13.0
	style.expand_margin_right = 13.0
	style.expand_margin_top = 10.0
	style.expand_margin_bottom = 13.0
	line.add_theme_stylebox_override("panel", style)
	add_child(line)


func add_detail(control: Control) -> void:
	_details.add_child(control)


## "33 de 40" beside a bar that turns red near the end.
func add_bar(amount: int, most: int, color: Color = PixelUI.GREEN) -> void:
	var line := _line()
	var bar := ProgressBar.new()
	bar.max_value = maxi(most, 1)
	bar.value = amount
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	PixelUI.style_progress_bar(bar, color)
	line.add_child(bar)
	var label := PixelUI.make_label("%d de %d" % [amount, most], 14, PixelUI.LIGHT_TEXT, false)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(label)
	_details.add_child(line)


## How many uses are left, green while there are plenty.
func add_uses(left: int, most: int) -> void:
	add_bar(left, most, PixelUI.GREEN if left * 4 > most else PixelUI.RED)


## A picture or a number at the end of the first line.
func add_side(control: Control) -> void:
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(control)


## A price at the foot, in red when the character has less than it.
func add_price(icon: String, amount: int, has: int) -> void:
	add_foot(_price_pill(icon, amount, has))


## The same price under the title, for a card without a foot.
func add_price_detail(icon: String, amount: int, has: int) -> void:
	var pill := _price_pill(icon, amount, has)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_detail(pill)


static func _price_pill(icon: String, amount: int, has: int) -> PanelContainer:
	return PixelUI.make_pill(icon, PixelUI.make_label(str(amount), 16, PixelUI.GOLD if has >= amount else BAD, false))


## Something at the foot, from the left.
func add_foot(control: Control) -> void:
	_foot_line().add_child(control)


## Two answers side by side, under the rest.
func add_choices(first: Button, second: Button) -> void:
	for button: Button in [first, second]:
		button.custom_minimum_size = Vector2(0, 40)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_foot(button)


## A button at the foot, on the right; on a card without a price, beside the title.
func add_action(button: Button) -> void:
	button.custom_minimum_size = Vector2(100, 40)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _foot == null:
		add_side(button)
		return
	var foot := _foot_line()
	if foot.get_node_or_null("Space") == null:
		var space := Control.new()
		space.name = "Space"
		space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(space)
	foot.add_child(button)


func _foot_line() -> HBoxContainer:
	if _foot == null:
		_foot = _line()
		_foot.add_theme_constant_override("separation", 12)
		_column.add_child(_foot)
	return _foot


static func _line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	return line

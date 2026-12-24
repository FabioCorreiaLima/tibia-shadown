class_name ItemCard
extends RefCounted
## Builders for the item cards shared by the bag, the market and the profile:
## a full detail card with stats and actions, and a compact listing row.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")


const GOOD := Color("#8EE08A")
const BAD := Color("#F07A6A")
const PROTECTION := Color("#8FD3F0")
const ELEMENT := Color("#F0A65E")


## What to do while no item is chosen, in place of its detail card.
static func hint(text: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FantasySkin.card_style(true))
	card.add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))
	return card


## actions: Array of {label, kind ("green"/"red"/"gold"/"navy"), callback, disabled,
## price_icon ("gold"/"gem", for a button with a price)}
## `quality` is what makes this piece better than the ordinary item.
static func detail(item_id: String, quantity: int = 1, actions: Array = [], note: String = "", quality: Dictionary = {}) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FantasySkin.card_style())
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	card.add_child(content)

	content.add_child(_detail_header(item_id, quantity, quality))
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = Color(ItemDatabase.rarity_color(ItemDatabase.rarity_of(quality)), 0.6)
	content.add_child(line)
	var worn_id := _worn_instead_of(item_id, quality)
	content.add_child(_stats_grid(item_id, quality, worn_id))
	if not ItemDatabase.attributes(worn_id).is_empty():
		content.add_child(PixelUI.make_label("Comparado com %s, que você usa." % str(ItemDatabase.get_item(worn_id).get("name", "")), 12, PixelUI.MUTED_TEXT, false))
	var description := str(ItemDatabase.get_item(item_id).get("desc", ""))
	if not description.is_empty():
		content.add_child(PixelUI.make_label("\"%s\"" % description, 13, PixelUI.MUTED_TEXT, false))
	if not note.is_empty():
		content.add_child(PixelUI.make_label(note, 14, PixelUI.GOLD, false))
	if not actions.is_empty():
		content.add_child(_actions_row(actions))
	return card


## Big slot with the name, the rarity and the type beside it.
static func _detail_header(item_id: String, quantity: int, quality: Dictionary) -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_item_slot(item_id, quantity, 64.0, quality))
	var rarity := ItemDatabase.rarity_of(quality)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(names)
	names.add_child(PixelUI.make_label(str(ItemDatabase.get_item(item_id).get("name", "?")), 18, ItemDatabase.rarity_color(rarity), false))
	# Only equipment has rarities; a potion is just a potion.
	var kind := ItemDatabase.type_name(item_id)
	names.add_child(PixelUI.make_label(
		"%s  •  %s" % [ItemDatabase.rarity_name(rarity), kind] if ItemDatabase.is_equipment(item_id) else kind,
		13, PixelUI.MUTED_TEXT, false
	))
	return header


## The picture of the item; the card around it takes the touches.
static func _item_slot(item_id: String, quantity: int, side: float, quality: Dictionary) -> ItemSlot:
	var slot := ItemSlot.new(side)
	slot.set_item(item_id, quantity, "", quality)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.focus_mode = Control.FOCUS_NONE
	return slot


## The item the character wears in this one's place, or empty when it is this
## one or a piece just like it.
static func _worn_instead_of(item_id: String, quality: Dictionary) -> String:
	var slot := str(ItemDatabase.get_item(item_id).get("slot", ""))
	var worn_id := str(PlayerInventory.equipped(slot)) if not slot.is_empty() else ""
	return worn_id if worn_id != item_id or PlayerInventory.equipped_quality(slot) != quality else ""


static func _stats_grid(item_id: String, quality: Dictionary, worn_id: String) -> GridContainer:
	var item := ItemDatabase.get_item(item_id)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	var worn := {}
	if not worn_id.is_empty():
		worn = ItemDatabase.attributes(worn_id, PlayerInventory.equipped_quality(str(item.get("slot", ""))))
	_add_compared_stats(grid, item_id, ItemDatabase.attributes(item_id, quality), worn, quality)
	if Elements.KEYS.has(item.get("element", "")):
		_stat(grid, "Elemento", Elements.NAMES[Elements.KEYS.find(item["element"])], ELEMENT)
	if int(item.get("hands", 1)) == 2:
		_stat(grid, "Mãos", "Duas mãos", PixelUI.LIGHT_TEXT)
	if item.has("bonus"):
		_stat(grid, "Bônus", str(item["bonus"]), GOOD)
	if ItemDatabase.skill(item_id) > 0:
		_stat(grid, "Dano", "+%d%% pela habilidade" % roundi(ItemDatabase.skill(item_id) * PlayerInventory.DAMAGE_PER_SKILL * 100.0), GOOD)
	if item.has("effect"):
		_stat(grid, "Efeito", str(item["effect"]), PROTECTION)
	if item.has("protects"):
		_stat(grid, "Protege de", Elements.shares_text(item["protects"]), PROTECTION)
	if int(item.get("imbuement_slots", 0)) > 0:
		_stat(grid, "Encantos", str(int(item["imbuement_slots"])), PixelUI.LIGHT_TEXT)
	if ItemDatabase.is_equipment(item_id):
		_add_requirements(grid, item_id)
	if ApiClient.forge_tier(item_id) > 0:
		_stat(grid, "Sua forja", "+%d" % ApiClient.forge_tier(item_id), GOOD)
	if ItemDatabase.max_durability(item_id) > 0:
		_stat(grid, "Usos", uses_text(item_id), BAD if ApiClient.is_broken(item_id) else PixelUI.LIGHT_TEXT)
	var enchantments := ApiClient.enchantments_using(item_id)
	if not enchantments.is_empty():
		_stat(grid, "Encanta", ", ".join(enchantments), GOOD)
	if ItemDatabase.dust(item_id) > 0:
		_stat(grid, "Vira pó", str(ItemDatabase.dust(item_id)), PixelUI.LIGHT_TEXT)
	return grid


## "32 de 40", or "0 de 40 (consertar)" once it is out of use.
static func uses_text(item_id: String) -> String:
	var text := "%d de %d" % [ApiClient.uses_left(item_id), ItemDatabase.max_durability(item_id)]
	return text + " (consertar)" if ApiClient.is_broken(item_id) else text


## Numbers are compared with what is worn in the same slot. What the piece
## gained over the ordinary item is in the color of its rarity, on its own line.
static func _add_compared_stats(grid: GridContainer, item_id: String, mine: Dictionary, worn: Dictionary, quality: Dictionary) -> void:
	var item := ItemDatabase.get_item(item_id)
	if item.has("damage"):
		_stat(grid, "Dano", str(item["damage"]) + _diff_text(mine, worn, "damage"), _diff_color(mine, worn, "damage"))
	for pair in [["attack", "Ataque"], ["defense", "Defesa"], ["armor", "Armadura"], ["range", "Alcance"]]:
		if item.has(pair[0]):
			_stat(grid, pair[1], str(int(mine[pair[0]])) + _diff_text(mine, worn, pair[0]), _diff_color(mine, worn, pair[0]))
			var gained := ItemDatabase.quality_bonus(item_id, quality, pair[0])
			if gained > 0:
				var rarity := ItemDatabase.rarity_of(quality)
				_stat(grid, "", "+%d por ser %s" % [gained, ItemDatabase.rarity_name(rarity).to_lower()], ItemDatabase.rarity_color(rarity))


## Level and vocation, in red when this character does not meet them.
static func _add_requirements(grid: GridContainer, item_id: String) -> void:
	var problem := str(PlayerInventory.equip_problem(item_id))
	_stat(grid, "Nível", "%d+" % int(ItemDatabase.get_item(item_id).get("level", 1)), BAD if problem.begins_with("Requer") else PixelUI.LIGHT_TEXT)
	_stat(grid, "Vocação", ItemDatabase.vocation_text(item_id), BAD if problem.begins_with("Só") else PixelUI.LIGHT_TEXT)


## Side by side; more than three go two to a line, so the words fit on a phone.
static func _actions_row(actions: Array) -> GridContainer:
	var row := GridContainer.new()
	row.columns = 2 if actions.size() > 3 else maxi(actions.size(), 1)
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	for action in actions:
		var button := PixelUI.make_button(str(action.get("label", "")), Vector2(0, 42))
		PixelUI.skin_button(button, str(action.get("kind", "red")))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = bool(action.get("disabled", false))
		button.name = str(action.get("name", "Action"))
		if action.has("price_icon"):
			PixelUI.add_price_icon(button, str(action["price_icon"]))
		var callback: Callable = action.get("callback", Callable())
		if callback.is_valid():
			button.pressed.connect(callback)
		row.add_child(button)
	return row


## A compact row: slot, name in rarity colour, key stat, and a price on the right.
static func listing(item_id: String, quantity: int, price_text: String, selected: bool, on_press: Callable, quality: Dictionary = {}) -> PanelContainer:
	var card := _listing_card(selected, on_press)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var slot := _item_slot(item_id, quantity, 48.0, quality)
	slot.selected = selected
	row.add_child(slot)
	row.add_child(_listing_text(item_id, quality))
	if not price_text.is_empty():
		var price := PixelUI.make_label(price_text, 14, PixelUI.GOLD, false)
		var price_row := PixelUI.with_icon("gold", price)
		price_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(price_row)
	TapCard.let_taps_through(card)
	return card


static func _listing_card(selected: bool, on_press: Callable) -> TapCard:
	var card := TapCard.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_listing(card, selected)
	if on_press.is_valid():
		card.tapped.connect(on_press)
	else:
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_default_cursor_shape = Control.CURSOR_ARROW
	return card


## Marks or unmarks a listing row that is already on the screen.
static func mark(card: Control, selected: bool) -> void:
	_style_listing(card, selected)
	for slot in card.find_children("*", "ItemSlot", true, false):
		(slot as ItemSlot).selected = selected


static func _style_listing(card: Control, selected: bool) -> void:
	var style := FantasySkin.card_style(selected)
	if selected:
		style.modulate_color = Color(1.45, 1.25, 0.9)
	card.add_theme_stylebox_override("panel", style)


static func _listing_text(item_id: String, quality: Dictionary) -> VBoxContainer:
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	text.add_child(_one_line(str(ItemDatabase.get_item(item_id).get("name", "?")), 15, ItemDatabase.rarity_color(ItemDatabase.rarity_of(quality))))
	var stat := ItemDatabase.key_stat(item_id, quality)
	text.add_child(_one_line(ItemDatabase.type_name(item_id) + ("" if stat.is_empty() else "  •  " + stat), 12, PixelUI.MUTED_TEXT))
	if ItemDatabase.is_equipment(item_id):
		text.add_child(_one_line("Nível %d  •  %s" % [int(ItemDatabase.get_item(item_id).get("level", 1)), ItemDatabase.vocation_text(item_id)], 12, PixelUI.MUTED_TEXT))
	return text


## A few words at the end of a listing row, where the price would be.
static func add_tag(card: PanelContainer, text: String) -> void:
	var tag := PixelUI.make_label(text, 13, PixelUI.MUTED_TEXT, false)
	tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.get_child(0).add_child(tag)


## A label that ends in "..." instead of growing or breaking the line.
static func _one_line(text: String, font_size: int, color: Color) -> Label:
	var label := PixelUI.make_label(text, font_size, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


static func _diff_text(mine: Dictionary, worn: Dictionary, key: String) -> String:
	if worn.is_empty() or not mine.has(key):
		return ""
	var diff := float(mine[key]) - float(worn.get(key, 0.0))
	if is_zero_approx(diff):
		return ""
	return "  (%s%d)" % ["+" if diff > 0.0 else "", int(round(diff))]


static func _diff_color(mine: Dictionary, worn: Dictionary, key: String) -> Color:
	if worn.is_empty() or not mine.has(key):
		return PixelUI.LIGHT_TEXT
	var diff := float(mine[key]) - float(worn.get(key, 0.0))
	if is_zero_approx(diff):
		return PixelUI.LIGHT_TEXT
	return GOOD if diff > 0.0 else BAD


static func _stat(grid: GridContainer, label_text: String, value_text: String, color: Color) -> void:
	var l := PixelUI.make_label(label_text, 13, PixelUI.MUTED_TEXT, false)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	grid.add_child(l)
	var v := PixelUI.make_label(value_text, 13, color, false)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(v)

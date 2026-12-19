class_name ItemCard
extends RefCounted
## Builders for the item cards shared by the bag, the market and the profile:
## a full detail card with stats and actions, and a compact listing row.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")


## actions: Array of {label, kind ("green"/"red"/"gold"/"navy"), callback, disabled}
static func detail(item_id: String, quantity: int = 1, actions: Array = [], note: String = "") -> PanelContainer:
	var item := ItemDatabase.get_item(item_id)
	var rarity_color := ItemDatabase.rarity_color(item_id)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FantasySkin.card_style())
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	# header: big slot + name, rarity and type
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	v.add_child(header)
	var slot := ItemSlot.new(64.0)
	slot.set_item(item_id, quantity)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.focus_mode = Control.FOCUS_NONE
	header.add_child(slot)

	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(names)
	names.add_child(PixelUI.make_label(str(item.get("name", "?")), 18, rarity_color, false))
	names.add_child(PixelUI.make_label(
		"%s  •  %s" % [ItemDatabase.rarity_name(item_id), ItemDatabase.type_name(item_id)],
		13, PixelUI.MUTED_TEXT, false
	))

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = Color(rarity_color, 0.6)
	v.add_child(line)

	# stats
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	v.add_child(grid)
	# Numbers are compared with what is worn in the same slot.
	var worn_slot := str(item.get("slot", ""))
	var worn_id := str(PlayerInventory.equipped(worn_slot)) if not worn_slot.is_empty() else ""
	var worn := ItemDatabase.attributes(worn_id) if not worn_id.is_empty() and worn_id != item_id else {}
	var mine := ItemDatabase.attributes(item_id)
	if item.has("damage"):
		_stat(grid, "Dano", str(item["damage"]) + _diff_text(mine, worn, "damage"), _diff_color(mine, worn, "damage"))
	for pair in [["attack", "Ataque"], ["defense", "Defesa"], ["armor", "Armadura"], ["range", "Alcance"]]:
		if item.has(pair[0]):
			_stat(grid, pair[1], str(int(item[pair[0]])) + _diff_text(mine, worn, pair[0]), _diff_color(mine, worn, pair[0]))
	if item.has("element"):
		_stat(grid, "Elemento", str(item["element"]), Color("#F0A65E"))
	if int(item.get("hands", 1)) == 2:
		_stat(grid, "Mãos", "Duas mãos", PixelUI.LIGHT_TEXT)
	if item.has("bonus"):
		_stat(grid, "Bônus", str(item["bonus"]), Color("#8EE08A"))
	if item.has("effect"):
		_stat(grid, "Efeito", str(item["effect"]), Color("#8FD3F0"))
	if item.has("protection"):
		_stat(grid, "Proteção", str(item["protection"]), Color("#8FD3F0"))
	if int(item.get("imbuement_slots", 0)) > 0:
		_stat(grid, "Encantos", str(int(item["imbuement_slots"])), PixelUI.LIGHT_TEXT)
	if ItemDatabase.is_equipment(item_id):
		var needed := int(item.get("level", 1))
		var problem := str(PlayerInventory.equip_problem(item_id))
		var bad := Color("#F07A6A")
		_stat(grid, "Nível", "%d+" % needed, bad if problem.begins_with("Requer") else PixelUI.LIGHT_TEXT)
		_stat(grid, "Vocação", ItemDatabase.vocation_text(item_id), bad if problem.begins_with("Só") else PixelUI.LIGHT_TEXT)
	if not worn.is_empty():
		v.add_child(PixelUI.make_label("Comparado com %s, que você usa." % str(ItemDatabase.get_item(worn_id).get("name", "")), 12, PixelUI.MUTED_TEXT, false))

	var desc := PixelUI.make_label("\"%s\"" % str(item.get("desc", "")), 13, PixelUI.MUTED_TEXT, false)
	v.add_child(desc)

	if not note.is_empty():
		v.add_child(PixelUI.make_label(note, 14, PixelUI.GOLD, false))

	if not actions.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		for action in actions:
			var btn := PixelUI.make_button(str(action.get("label", "")), Vector2(0, 42))
			PixelUI.skin_button(btn, str(action.get("kind", "red")))
			btn.disabled = bool(action.get("disabled", false))
			btn.name = str(action.get("name", "Action"))
			var callback: Callable = action.get("callback", Callable())
			if callback.is_valid():
				btn.pressed.connect(callback)
			row.add_child(btn)
	return card


## A compact row: slot, name in rarity colour, key stat, and a price on the right.
static func listing(item_id: String, quantity: int, price_text: String, selected: bool, on_press: Callable) -> PanelContainer:
	var item := ItemDatabase.get_item(item_id)
	var card := PanelContainer.new()
	var style := FantasySkin.card_style(selected)
	if selected:
		style.modulate_color = Color(1.45, 1.25, 0.9)
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if on_press.is_valid():
				on_press.call()
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var slot := ItemSlot.new(48.0)
	slot.set_item(item_id, quantity)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.focus_mode = Control.FOCUS_NONE
	slot.selected = selected
	row.add_child(slot)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var name_lbl := PixelUI.make_label(str(item.get("name", "?")), 15, ItemDatabase.rarity_color(item_id), false)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(name_lbl)
	var sub := PixelUI.make_label(
		"%s  •  %s" % [ItemDatabase.type_name(item_id), ItemDatabase.key_stat(item_id)],
		12, PixelUI.MUTED_TEXT, false
	)
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(sub)

	if not price_text.is_empty():
		var price := HBoxContainer.new()
		price.add_theme_constant_override("separation", 4)
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(price)
		var coin := PixelUI.make_pixel_icon("gold", Vector2(18, 18))
		price.add_child(coin)
		var price_lbl := PixelUI.make_label(price_text, 14, PixelUI.GOLD, false)
		price_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.add_child(price_lbl)
	return card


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
	return Color("#8EE08A") if diff > 0.0 else Color("#F07A6A")


static func _stat(grid: GridContainer, label_text: String, value_text: String, color: Color) -> void:
	var l := PixelUI.make_label(label_text, 13, PixelUI.MUTED_TEXT, false)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	grid.add_child(l)
	var v := PixelUI.make_label(value_text, 13, color, false)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(v)

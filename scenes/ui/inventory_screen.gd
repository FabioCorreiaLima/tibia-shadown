extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

var inventory_items: Array[Dictionary] = [
	{"id": "red_potion", "title": "Poção de Vida", "icon": "potion", "qty": 3, "desc": "Recupera 150 de vida instantâneo."},
	{"id": "mana_potion", "title": "Poção de Mana", "icon": "mana", "qty": 1, "desc": "Recupera 80 de mana instantâneo."},
	{"id": "antidote", "title": "Antídoto", "icon": "antidote", "qty": 0, "desc": "Cura envenenamento."},
	{"id": "rope", "title": "Corda", "icon": "rope", "qty": 1, "desc": "Útil para escapar de armadilhas."},
	{"id": "torch", "title": "Tocha", "icon": "torch", "qty": 5, "desc": "Ilumina áreas escuras por 60s."},
]


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Mochila",
		_on_back,
		Vector2(540.0, 740.0),
		"Itens: %d / 20" % _total_qty()
	)
	var body: VBoxContainer = shell["body"]

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for item in inventory_items:
		list.add_child(_make_item_card(item))


func _total_qty() -> int:
	var total := 0
	for item in inventory_items:
		total += int(item["qty"])
	return total


func _make_item_card(item: Dictionary) -> Control:
	var qty := int(item["qty"])
	var card := PixelUI.make_panel(
		PixelUI.PEACH_CARD if qty > 0 else PixelUI.PEACH_CARD_ALT,
		Vector2(0, 0),
		Color("#C48A2C")
	)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	row.add_child(PixelUI.make_pixel_icon(str(item["icon"]), Vector2(24, 24)))

	var title_lbl := PixelUI.make_label(str(item["title"]), 16, PixelUI.INK, false)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)

	var qty_lbl := PixelUI.make_label(
		"x%d" % qty,
		14,
		Color("#FFD66B") if qty > 0 else PixelUI.MUTED_TEXT,
		false
	)
	qty_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(qty_lbl)

	var desc := PixelUI.make_label(str(item["desc"]), 13, PixelUI.MUTED_TEXT, false)
	v.add_child(desc)
	return card


func _on_back() -> void:
	back_pressed.emit()

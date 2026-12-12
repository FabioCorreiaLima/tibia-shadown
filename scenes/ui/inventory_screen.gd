extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")

var inventory_items: Array[Dictionary] = [
	{"id": "red_potion", "title": "Poção de Vida", "icon": "potion", "qty": 3, "desc": "Recupera 150 de vida instantâneo."},
	{"id": "mana_potion", "title": "Poção de Mana", "icon": "mana", "qty": 1, "desc": "Recupera 80 de mana instantâneo."},
	{"id": "antidote", "title": "Antídoto", "icon": "antidote", "qty": 0, "desc": "Cura envenenamento."},
	{"id": "rope", "title": "Corda", "icon": "rope", "qty": 1, "desc": "Útil para escapar de armadilhas."},
	{"id": "torch", "title": "Tocha", "icon": "torch", "qty": 5, "desc": "Ilumina áreas escuras por 60s."},
]

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0, 0, 0, 0.6)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PixelUI.make_panel(PEACH, Vector2(340, 660), INK)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var title := PixelUI.make_label("Mochila", 24, INK, true)
	content.add_child(title)

	var count_lbl := PixelUI.make_label("Itens: %d / 20" % _total_qty(), 16, Color("#6F5B5A"), true)
	content.add_child(count_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for item in inventory_items:
		list.add_child(_make_item_card(item))

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(filler)

	var back_btn := PixelUI.make_button("Voltar", Vector2(0, 46))
	back_btn.pressed.connect(_on_back)
	content.add_child(back_btn)

func _total_qty() -> int:
	var total := 0
	for item in inventory_items:
		total += item["qty"]
	return total

func _make_item_card(item: Dictionary) -> Control:
	var card := PixelUI.make_panel(Color("#F7D8BF"), Vector2(0, 0), Color("#68414A"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var icon := _make_pixel_icon(item["icon"], Vector2(24, 24))
	row.add_child(icon)
	var title_lbl := PixelUI.make_label(item["title"], 16, INK, true)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)
	var qty_lbl := PixelUI.make_label("x%d" % item["qty"], 14, GOLD, true)
	row.add_child(qty_lbl)
	var desc := PixelUI.make_label(item["desc"], 13, Color("#5A4646"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	return card

func _make_pixel_icon(icon_name: String, icon_size: Vector2) -> Control:
	var icon := Control.new()
	var script := preload("res://scripts/ui/pixel_icon.gd")
	icon.set_script(script)
	icon.set("icon_name", icon_name)
	icon.custom_minimum_size = icon_size
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _on_back() -> void:
	back_pressed.emit()

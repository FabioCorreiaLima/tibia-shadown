extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")
const RED := Color("#B85354")

var enemies: Array[Dictionary] = [
	{"name": "Esqueleto", "family": "Morto-vivo", "hp": 120, "dmg": 12, "element": "Físico", "icon": "skull"},
	{"name": "Slime", "family": "Elemental", "hp": 60, "dmg": 8, "element": "Terra", "icon": "bag"},
	{"name": "Arqueiro", "family": "Humanoide", "hp": 90, "dmg": 14, "element": "Físico", "icon": "person"},
	{"name": "Mago do Mato", "family": "Humanoide", "hp": 70, "dmg": 16, "element": "Energia", "icon": "person"},
	{"name": "Espírito de Fogo", "family": "Elemental", "hp": 85, "dmg": 18, "element": "Fogo", "icon": "skull"},
	{"name": "Chefe da Caverna", "family": "Chefe", "hp": 500, "dmg": 25, "element": "Fogo", "icon": "boss"},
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

	var title := PixelUI.make_label("Bestiário", 24, INK, true)
	content.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for enemy in enemies:
		list.add_child(_make_enemy_card(enemy))

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(filler)

	var back_btn := PixelUI.make_button("Voltar", Vector2(0, 46))
	back_btn.pressed.connect(_on_back)
	content.add_child(back_btn)

func _make_enemy_card(enemy: Dictionary) -> Control:
	var card := PixelUI.make_panel(Color("#F7D8BF"), Vector2(0, 0), Color("#68414A"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var icon := _make_pixel_icon(enemy["icon"], Vector2(24, 24))
	row.add_child(icon)
	var name_lbl := PixelUI.make_label(enemy["name"], 16, INK, true)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)
	var family_lbl := PixelUI.make_label(enemy["family"], 12, Color("#6F5B5A"), true)
	row.add_child(family_lbl)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stats.add_child(PixelUI.make_label("HP %d" % enemy["hp"], 13, RED, true))
	stats.add_child(PixelUI.make_label("DMG %d" % enemy["dmg"], 13, GOLD, true))
	stats.add_child(PixelUI.make_label(enemy["element"], 13, INK, true))
	v.add_child(stats)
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

extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

var enemies: Array[Dictionary] = [
	{"name": "Esqueleto", "family": "Morto-vivo", "hp": 120, "dmg": 12, "element": "Físico", "icon": "skull"},
	{"name": "Slime", "family": "Elemental", "hp": 60, "dmg": 8, "element": "Terra", "icon": "bag"},
	{"name": "Arqueiro", "family": "Humanoide", "hp": 90, "dmg": 14, "element": "Físico", "icon": "person"},
	{"name": "Mago do Mato", "family": "Humanoide", "hp": 70, "dmg": 16, "element": "Energia", "icon": "person"},
	{"name": "Espírito de Fogo", "family": "Elemental", "hp": 85, "dmg": 18, "element": "Fogo", "icon": "skull"},
	{"name": "Chefe da Caverna", "family": "Chefe", "hp": 500, "dmg": 25, "element": "Fogo", "icon": "boss"},
]


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Bestiário",
		_on_back,
		Vector2(540.0, 740.0),
		"Criaturas registradas nas arenas"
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

	for enemy in enemies:
		list.add_child(_make_enemy_card(enemy))


func _make_enemy_card(enemy: Dictionary) -> Control:
	var is_boss := str(enemy["family"]) == "Chefe"
	var card := PixelUI.make_panel(
		Color("#3A1A26") if is_boss else PixelUI.PEACH_CARD,
		Vector2(0, 0),
		PixelUI.RED if is_boss else Color("#C48A2C")
	)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	row.add_child(PixelUI.make_pixel_icon(str(enemy["icon"]), Vector2(24, 24)))

	var name_lbl := PixelUI.make_label(str(enemy["name"]), 16, PixelUI.INK, false)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)

	var family_lbl := PixelUI.make_label(str(enemy["family"]), 12, PixelUI.MUTED_TEXT, false)
	family_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(family_lbl)

	# HFlowContainer wraps the stats on narrow screens; labels keep their
	# natural width (autowrap off) so they never collapse to one letter per line.
	var stats := HFlowContainer.new()
	stats.add_theme_constant_override("h_separation", 12)
	stats.add_theme_constant_override("v_separation", 2)
	for stat_text in [
		["HP %d" % int(enemy["hp"]), Color("#FF8A7A")],
		["DMG %d" % int(enemy["dmg"]), Color("#FFD66B")],
		["Elem: %s" % str(enemy["element"]), PixelUI.INK],
	]:
		var stat_lbl := PixelUI.make_label(stat_text[0], 13, stat_text[1], false)
		stat_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		stats.add_child(stat_lbl)
	v.add_child(stats)
	return card


func _on_back() -> void:
	back_pressed.emit()

extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")

var missions: Array[Dictionary] = [
	{"title": "Derrotar 10 monstros", "desc": "Vença qualquer combinação de inimigos na caça.", "progress": 7, "target": 10, "reward": 120},
	{"title": "Coletar 50 frascos de experiência", "desc": "Reúna os frascos roxos espalhados pelos cenários.", "progress": 50, "target": 50, "reward": 200},
	{"title": "Alcançar o nível 5", "desc": "Evolua seu personagem até o nível 5.", "progress": 3, "target": 5, "reward": 300},
	{"title": "Derrotar um chefe", "desc": "Enfrente e vença o chefão da caverna.", "progress": 0, "target": 1, "reward": 500},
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

	var title := PixelUI.make_label("Missões", 24, INK, true)
	content.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for mission in missions:
		list.add_child(_make_mission_card(mission))

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(filler)

	var back_btn := PixelUI.make_button("Voltar", Vector2(0, 46))
	back_btn.pressed.connect(_on_back)
	content.add_child(back_btn)

func _make_mission_card(mission: Dictionary) -> Control:
	var card := PixelUI.make_panel(Color("#F7D8BF"), Vector2(0, 0), Color("#68414A"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var title_lbl := PixelUI.make_label(mission["title"], 16, INK, true)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)
	var reward_lbl := PixelUI.make_label("%d" % mission["reward"], 14, GOLD, true)
	row.add_child(reward_lbl)
	var desc := PixelUI.make_label(mission["desc"], 13, Color("#5A4646"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.max_value = mission["target"]
	bar.value = mission["progress"]
	bar.show_percentage = false
	v.add_child(bar)
	return card

func _on_back() -> void:
	back_pressed.emit()

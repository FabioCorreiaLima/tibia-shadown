extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

var missions: Array[Dictionary] = [
	{"title": "Derrotar 10 monstros", "desc": "Vença qualquer combinação de inimigos na caça.", "progress": 7, "target": 10, "reward": 120},
	{"title": "Coletar 50 frascos de experiência", "desc": "Reúna os frascos roxos espalhados pelos cenários.", "progress": 50, "target": 50, "reward": 200},
	{"title": "Alcançar o nível 5", "desc": "Evolua seu personagem até o nível 5.", "progress": 3, "target": 5, "reward": 300},
	{"title": "Derrotar um chefe", "desc": "Enfrente e vença o chefão da caverna.", "progress": 0, "target": 1, "reward": 500},
]


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Missões",
		_on_back,
		Vector2(540.0, 740.0),
		"Complete objetivos para ganhar ouro"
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

	for mission in missions:
		list.add_child(_make_mission_card(mission))


func _make_mission_card(mission: Dictionary) -> Control:
	var done: bool = int(mission["progress"]) >= int(mission["target"])
	var card := PixelUI.make_panel(
		Color("#16331F") if done else PixelUI.PEACH_CARD,
		Vector2(0, 0),
		Color("#8EE08A") if done else Color("#C48A2C")
	)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	var title_lbl := PixelUI.make_label(str(mission["title"]), 16, PixelUI.INK, false)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)

	var reward_lbl := PixelUI.make_label("+%d ouro" % int(mission["reward"]), 14, Color("#FFD66B"), false)
	reward_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(reward_lbl)

	var desc := PixelUI.make_label(str(mission["desc"]), 13, PixelUI.MUTED_TEXT, false)
	v.add_child(desc)

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 8)
	v.add_child(progress_row)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = float(mission["target"])
	bar.value = float(mission["progress"])
	bar.show_percentage = false
	PixelUI.style_progress_bar(bar, PixelUI.GREEN if done else PixelUI.GOLD)
	progress_row.add_child(bar)

	var prog_lbl := PixelUI.make_label(
		"%d/%d" % [int(mission["progress"]), int(mission["target"])],
		12,
		Color("#8EE08A") if done else PixelUI.INK,
		false
	)
	prog_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	progress_row.add_child(prog_lbl)
	return card


func _on_back() -> void:
	back_pressed.emit()

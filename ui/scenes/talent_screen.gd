extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

const TreeView = preload("res://ui/scenes/talent_tree_view.gd")

var _spent_talents: Array = []
var _level: int = 1
var _selected: String = ""
var _points_label: Label
var _tree: Control
var _detail_icon: TextureRect
var _detail_title: Label
var _detail_desc: Label
var _detail_cost: Label
var _detail_status: Label
var _detail_button: Button
var _spell_grid: GridContainer


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Árvore de Talentos",
		_on_back,
		Vector2(580.0, 760.0),
		"Pontos disponíveis: 0"
	)
	_points_label = shell["subtitle"]
	var body: VBoxContainer = shell["body"]

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	var hint := PixelUI.make_label("Cada talento precisa do talento acima dele.", 12, PixelUI.MUTED_TEXT, false)
	content.add_child(hint)

	_tree = TreeView.new()
	_tree.name = "TalentTreeView"
	_tree.node_selected.connect(_select)
	content.add_child(_tree)

	content.add_child(PixelUI.make_label("Magias da Vocação", 17, PixelUI.INK, false))
	_spell_grid = GridContainer.new()
	_spell_grid.columns = 1
	_spell_grid.add_theme_constant_override("h_separation", 8)
	_spell_grid.add_theme_constant_override("v_separation", 6)
	_spell_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_spell_grid)

	body.add_child(_build_detail())

	_populate_spells(_spell_grid)
	_load_talents()
	_select(_first_open())

	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_columns)
		_update_columns()


func _build_detail() -> Control:
	var card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#A8843E"))
	card.name = "TalentDetail"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(44, 44)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_detail_icon)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(titles)
	_detail_title = PixelUI.make_label("", 16, PixelUI.INK, false)
	titles.add_child(_detail_title)
	_detail_cost = PixelUI.make_label("", 12, Color("#E9C46A"), false)
	titles.add_child(_detail_cost)

	_detail_desc = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	v.add_child(_detail_desc)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	v.add_child(footer)
	_detail_status = PixelUI.make_label("", 12, PixelUI.INK, false)
	_detail_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_detail_status)
	_detail_button = PixelUI.make_button("Adquirir", Vector2(110, 36), true)
	_detail_button.name = "AcquireButton"
	_detail_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_detail_button.pressed.connect(_acquire_selected)
	footer.add_child(_detail_button)
	return card


func _update_columns() -> void:
	if get_viewport() == null:
		return
	# Two spell columns only when the modal has room for them (max width 580).
	var wide := get_viewport().get_visible_rect().size.x >= 660.0
	if _spell_grid != null:
		_spell_grid.columns = 2 if wide else 1


func _populate_spells(grid: GridContainer) -> void:
	var vocation := ClassManager.current_vocation_data
	if vocation == null:
		return
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	var save_spells: Array = SaveManager.get_class_stat(class_id, "unlocked_spells", [])

	for spell in vocation.spells:
		if spell == null:
			continue
		var unlocked: bool = save_spells.has(spell.spell_name) or spell.unlocked_by_default
		var card := PixelUI.make_panel(
			PixelUI.PEACH_CARD if unlocked else PixelUI.PEACH_CARD_ALT,
			Vector2(0, 0),
			Color("#A8843E")
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		if spell.icon != null:
			var icon: TextureRect = PixelUI.make_icon(spell.icon, 32)
			if not unlocked:
				icon.modulate = Color(0.55, 0.55, 0.55, 0.85)
			row.add_child(icon)

		var name_lbl := PixelUI.make_label(spell.display_name, 14, PixelUI.INK, false)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var lvl_lbl := PixelUI.make_label("Nv.%d" % spell.level_required, 12, PixelUI.MUTED_TEXT, false)
		lvl_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(lvl_lbl)

		var cost_lbl := PixelUI.make_label("%d MP" % int(spell.mana_cost), 12, Color("#8FD3F0"), false)
		cost_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(cost_lbl)

		var status_lbl := PixelUI.make_label(
			"Liberada" if unlocked else "Bloq.",
			12,
			Color("#8EE08A") if unlocked else PixelUI.RED,
			false
		)
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(status_lbl)

		grid.add_child(card)


func _first_open() -> String:
	for n in TalentTree.nodes():
		if TalentTree.block_reason(str(n["id"]), _spent_talents, _level).is_empty():
			return str(n["id"])
	var all := TalentTree.nodes()
	return str(all[0]["id"]) if all.size() > 0 else ""


func _select(node_id: String) -> void:
	_selected = node_id
	_refresh()


func _refresh() -> void:
	var free := maxi(0, TalentTree.points_for_level(_level) - TalentTree.spent_points(_spent_talents))
	_points_label.text = "Pontos disponíveis: %d" % free
	_tree.refresh(_spent_talents, _level, _selected)
	var n := TalentTree.get_node_def(_selected)
	if n.is_empty():
		return
	_detail_icon.texture = TalentTree.icon_for(_selected)
	_detail_title.text = str(n["title"])
	_detail_desc.text = str(n["desc"])
	_detail_cost.text = "%d pt  ·  Nível %d" % [int(n["cost"]), int(n["level"])]
	var reason := TalentTree.block_reason(_selected, _spent_talents, _level)
	var text := "Disponível"
	var color := Color("#8EE08A")
	match reason:
		"owned":
			text = "Adquirido"
			color = Color("#E9C46A")
		"parent":
			text = "Precisa de %s" % str(TalentTree.get_node_def(str(n["parent"])).get("title", ""))
			color = PixelUI.MUTED_TEXT
		"level":
			text = "Requer nível %d" % int(n["level"])
			color = PixelUI.RED
		"points":
			text = "Pontos insuficientes"
			color = PixelUI.MUTED_TEXT
	_detail_status.text = text
	_detail_status.add_theme_color_override("font_color", color)
	_detail_button.text = "Adquirido" if reason == "owned" else "Adquirir"
	_detail_button.disabled = not reason.is_empty()


func _acquire_selected() -> void:
	if not TalentTree.block_reason(_selected, _spent_talents, _level).is_empty():
		return
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	if class_id.is_empty():
		return
	_spent_talents.append(_selected)
	SaveManager.set_class_stat(class_id, "spent_talents", _spent_talents.duplicate())
	PixelUI.show_toast(self, "Talento adquirido: %s" % str(TalentTree.get_node_def(_selected)["title"]), PixelUI.GREEN)
	_select(_first_open() if _first_open() != "" else _selected)


func _load_talents() -> void:
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	if class_id.is_empty():
		return
	_level = int(SaveManager.get_class_stat(class_id, "level", 1))
	var saved: Variant = SaveManager.get_class_stat(class_id, "spent_talents", [])
	var clean := TalentTree.sanitize(saved if saved is Array else [], _level)
	_spent_talents = clean
	if not saved is Array or clean != saved:
		SaveManager.set_class_stat(class_id, "spent_talents", clean.duplicate())


func _on_back() -> void:
	back_pressed.emit()

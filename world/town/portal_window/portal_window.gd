class_name PortalWindow
extends TownWindow
## Portal window: one tab per kind of trip, stage cards, danger level choice.


## Danger level the player last picked for each stage, by stage id.
var _danger_choice: Dictionary = {}


## The portal has one button per kind of trip: Caçar for the hunting
## grounds, and Desafio once stages of that kind exist.
func open_portal(mode: String = "hunt") -> void:
	var shell: Dictionary = _hub.open_modal("Portal", "Escolha para onde ir", Vector2(560, 760))
	var body: VBoxContainer = shell["body"]
	var modes := portal_modes()
	if modes.size() > 1:
		body.add_child(_mode_tabs(modes, mode, shell["close"]))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for stage in StageRegistry.all():
		if _stage_mode(stage) == mode:
			list.add_child(_stage_card(stage, shell["close"]))


func _mode_tabs(modes: Array, current: String, close: Callable) -> HBoxContainer:
	var tabs := HBoxContainer.new()
	tabs.name = "PortalModes"
	tabs.add_theme_constant_override("separation", 6)
	for entry in modes:
		var tab := Button.new()
		tab.name = "Mode_%s" % entry["id"]
		tab.text = entry["title"]
		tab.custom_minimum_size = Vector2(120, 40)
		FantasySkin.apply_button(tab, "gold" if entry["id"] == current else "navy", 15)
		tab.pressed.connect(func() -> void:
			close.call()
			open_portal(entry["id"])
		)
		tabs.add_child(tab)
	return tabs


## One stage: title, description, danger level (once unlocked) and the way in.
func _stage_card(stage: Dictionary, close: Callable) -> PanelContainer:
	var stage_id := str(stage["id"])
	var available := StageRegistry.is_available(stage)
	var needed_level := int(stage.get("level", 1))
	var strong_enough := PlayerInventory.player_level() >= needed_level
	var card := PanelContainer.new()
	card.name = "Stage_%s" % stage_id
	card.add_theme_stylebox_override("panel", FantasySkin.card_style(available))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(_preview(stage))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	var title := str(stage["title"])
	if stage_id == ApiClient.daily_boss_stage_id():
		title += " (chefe do dia)"
	text.add_child(PixelUI.make_label(title, 18, PixelUI.GOLD if available else PixelUI.MUTED_TEXT, false))
	text.add_child(PixelUI.make_label(str(stage["description"]), 13, PixelUI.LIGHT_TEXT if available else PixelUI.MUTED_TEXT, false))
	if available and strong_enough and ApiClient.danger_unlocked_for(stage_id) > 0:
		text.add_child(_danger_button(stage_id))
	var go := _go_button(available, strong_enough, needed_level)
	if not go.disabled:
		go.pressed.connect(func() -> void:
			close.call()
			_hub.begin_departure(stage, _danger_for(stage_id))
		)
	row.add_child(go)
	return card


## The picture of the stage with the button that opens its information.
func _preview(stage: Dictionary) -> Control:
	var picture := StageInfoWindow.make_preview(str(stage["id"]))
	var btn := Button.new()
	btn.name = "Info"
	btn.text = "? Informações"
	btn.custom_minimum_size = Vector2(130, 36)
	FantasySkin.apply_button(btn, "navy", 14)
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	btn.position -= Vector2(6, 6)
	btn.pressed.connect(func() -> void: _hub.windows.stage_info.open_stage_info(stage))
	picture.add_child(btn)
	return picture


## The danger level picked for a stage, never above what is unlocked.
func _danger_for(stage_id: String) -> int:
	return mini(int(_danger_choice.get(stage_id, 0)), ApiClient.danger_unlocked_for(stage_id))


## Each press moves to the next unlocked danger level, then back to normal.
func _danger_button(stage_id: String) -> Button:
	var btn := Button.new()
	btn.name = "Danger"
	btn.custom_minimum_size = Vector2(0, 32)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.tooltip_text = "Toque para trocar o nível de perigo"
	FantasySkin.apply_button(btn, "red", 13)
	btn.text = danger_label(_danger_for(stage_id))
	btn.pressed.connect(func() -> void:
		_danger_choice[stage_id] = (_danger_for(stage_id) + 1) % (ApiClient.danger_unlocked_for(stage_id) + 1)
		btn.text = danger_label(_danger_for(stage_id))
	)
	return btn


func _go_button(available: bool, strong_enough: bool, needed_level: int) -> Button:
	var btn := Button.new()
	btn.name = "Go"
	btn.custom_minimum_size = Vector2(96, 44)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.disabled = not (available and strong_enough)
	if not available:
		btn.text = "Em breve"
	elif not strong_enough:
		btn.text = "Nível %d" % needed_level
	else:
		btn.text = "Entrar"
	FantasySkin.apply_button(btn, "navy" if btn.disabled else "green", 14 if btn.disabled else 16)
	return btn


## The trips the portal offers: always Caçar, and Desafio when the stage list
## has challenge stages.
static func portal_modes() -> Array:
	var modes := [{"id": "hunt", "title": "Caçar"}]
	for stage in StageRegistry.all():
		if _stage_mode(stage) == "challenge":
			modes.append({"id": "challenge", "title": "Desafio"})
			break
	return modes


static func _stage_mode(stage: Dictionary) -> String:
	return str(stage.get("mode", "hunt"))


## The text on a stage's danger button.
func danger_label(level: int) -> String:
	if level <= 0:
		return "Perigo: normal"
	return "Perigo %d: monstros +%d%%, experiência +%d%%" % [
		level,
		roundi(float(ApiClient.danger_rules.get("monsterHealthPerLevel", 0.3)) * 100.0 * level),
		roundi(float(ApiClient.danger_rules.get("experiencePerLevel", 0.25)) * 100.0 * level),
	]

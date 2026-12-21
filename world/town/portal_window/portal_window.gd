class_name PortalWindow
extends RefCounted
## Portal window: one tab per kind of trip, stage cards, danger level choice.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node
## Danger level the player last picked for each stage, by stage id.
var _danger_choice: Dictionary = {}


func _init(hub: Node) -> void:
	_hub = hub


## The portal has one button per kind of trip: Caçar for the hunting
## grounds, and Desafio once stages of that kind exist.
func open_portal(mode: String = "hunt") -> void:
	var shell: Dictionary = _hub.open_modal("Portal", "Escolha para onde ir", Vector2(560, 760))
	var body: VBoxContainer = shell["body"]
	var modes := portal_modes()
	if modes.size() > 1:
		var tabs := HBoxContainer.new()
		tabs.name = "PortalModes"
		tabs.add_theme_constant_override("separation", 6)
		body.add_child(tabs)
		for entry in modes:
			var tab := Button.new()
			tab.name = "Mode_%s" % entry["id"]
			tab.text = entry["title"]
			tab.custom_minimum_size = Vector2(120, 40)
			FantasySkin.apply_button(tab, "gold" if entry["id"] == mode else "navy", 15)
			tab.pressed.connect(func() -> void:
				shell["close"].call()
				open_portal(entry["id"])
			)
			tabs.add_child(tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var level := PlayerInventory.player_level()
	for stage in StageRegistry.all():
		if _stage_mode(stage) != mode:
			continue
		var available := StageRegistry.is_available(stage)
		var card := PanelContainer.new()
		card.name = "Stage_%s" % str(stage["id"])
		card.add_theme_stylebox_override("panel", FantasySkin.card_style(available))
		list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 2)
		row.add_child(text)
		var stage_title := str(stage["title"])
		if str(stage["id"]) == ApiClient.daily_boss_stage_id():
			stage_title += " (chefe do dia)"
		text.add_child(PixelUI.make_label(stage_title, 18, PixelUI.GOLD if available else PixelUI.MUTED_TEXT, false))
		text.add_child(PixelUI.make_label(str(stage["description"]), 13, PixelUI.LIGHT_TEXT if available else PixelUI.MUTED_TEXT, false))
		var stage_id := str(stage["id"])
		var unlocked := ApiClient.danger_unlocked_for(stage_id)
		var choice := {"danger": mini(int(_danger_choice.get(stage_id, 0)), unlocked)}
		if available and unlocked > 0 and level >= int(stage.get("level", 1)):
			var danger_btn := Button.new()
			danger_btn.name = "Danger"
			danger_btn.custom_minimum_size = Vector2(0, 32)
			danger_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			danger_btn.tooltip_text = "Toque para trocar o nível de perigo"
			FantasySkin.apply_button(danger_btn, "red", 13)
			danger_btn.text = danger_label(int(choice["danger"]))
			danger_btn.pressed.connect(func() -> void:
				choice["danger"] = (int(choice["danger"]) + 1) % (unlocked + 1)
				_danger_choice[stage_id] = choice["danger"]
				danger_btn.text = danger_label(int(choice["danger"]))
			)
			text.add_child(danger_btn)
		var btn := Button.new()
		btn.name = "Go"
		btn.custom_minimum_size = Vector2(96, 44)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not available:
			btn.text = "Em breve"
			btn.disabled = true
			FantasySkin.apply_button(btn, "navy", 14)
		elif level < int(stage.get("level", 1)):
			btn.text = "Nível %d" % int(stage["level"])
			btn.disabled = true
			FantasySkin.apply_button(btn, "navy", 14)
		else:
			btn.text = "Entrar"
			FantasySkin.apply_button(btn, "green", 16)
			btn.pressed.connect(func() -> void:
				shell["close"].call()
				_hub.begin_departure(stage, int(choice["danger"]))
			)
		row.add_child(btn)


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

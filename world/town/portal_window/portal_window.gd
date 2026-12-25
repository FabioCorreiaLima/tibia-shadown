class_name PortalWindow
extends TownWindow
## Where the portal should open to, asked by the guard: one tab per kind of
## trip, stage cards, danger level choice.

## Danger level the player last picked for each stage, by stage id.
var _danger_choice: Dictionary = {}


## The portal has one button per kind of trip: Caçar for the hunting
## grounds, and Desafio once stages of that kind exist.
func open_portal(mode: String = "hunt") -> void:
	var shell: Dictionary = _hub.desk.open_modal("Portal", _subtitle(), Vector2(560, 760))
	var body: VBoxContainer = shell["body"]
	var modes := portal_modes()
	if modes.size() > 1:
		body.add_child(PixelUI.make_tabs(modes.map(func(entry: Dictionary) -> Array: return [entry["id"], entry["title"]]), mode, "Mode", func(picked: String) -> void:
			shell["close"].call()
			open_portal(picked)
		))
	var list := _add_list(body, "StageList")
	for stage in StageRegistry.all():
		if _stage_mode(stage) == mode:
			list.add_child(_stage_card(stage, shell["close"]))


## What a trip costs, once the server said it.
func _subtitle() -> String:
	var price := ApiClient.stamina.cost(StaminaApi.STAGE)
	if price <= 0:
		return "Escolha a fase e depois entre no portal"
	return "Cada fase gasta %d de stamina. Você tem %d." % [price, ApiClient.stamina.points()]


## One stage: its picture, what it is and the buttons that pick it.
func _stage_card(stage: Dictionary, close: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Stage_%s" % stage["id"]
	card.add_theme_stylebox_override("panel", FantasySkin.card_style(StageRegistry.is_available(stage)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(_preview(stage))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	row.add_child(_stage_texts(stage))
	row.add_child(_stage_trips(stage, close))
	return card


## Title, description and, once unlocked, the danger level.
func _stage_texts(stage: Dictionary) -> VBoxContainer:
	var stage_id := str(stage["id"])
	var available := StageRegistry.is_available(stage)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 2)
	var title := str(stage["title"])
	if stage_id == ApiClient.daily.boss_stage_id():
		title += " (chefe do dia)"
	texts.add_child(PixelUI.make_label(title, 18, PixelUI.GOLD if available else PixelUI.MUTED_TEXT, false))
	texts.add_child(PixelUI.make_label(str(stage["description"]), 13, PixelUI.LIGHT_TEXT if available else PixelUI.MUTED_TEXT, false))
	if available and _is_strong_enough(stage):
		if ApiClient.danger.unlocked_for(stage_id) > 0:
			texts.add_child(_danger_button(stage_id))
		else:
			texts.add_child(_danger_progress(stage_id))
	return texts


## The button that picks the stage and, when it can be picked, the offline hunt.
func _stage_trips(stage: Dictionary, close: Callable) -> VBoxContainer:
	var trips := VBoxContainer.new()
	trips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trips.add_theme_constant_override("separation", 6)
	var go := _go_button(stage)
	trips.add_child(go)
	if go.disabled:
		return trips
	go.pressed.connect(func() -> void:
		close.call()
		_hub.trips.choose_stage(stage, _danger_for(str(stage["id"])))
	)
	var offline := _offline_button()
	offline.pressed.connect(func() -> void:
		close.call()
		_hub.trips.choose_stage(stage, 0, true)
	)
	trips.add_child(offline)
	return trips


static func _is_strong_enough(stage: Dictionary) -> bool:
	return PlayerInventory.player_level() >= int(stage.get("level", 1))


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
	return mini(int(_danger_choice.get(stage_id, 0)), ApiClient.danger.unlocked_for(stage_id))


## How far the character is from opening the danger of a stage.
static func _danger_progress(stage_id: String) -> Label:
	var text := "Perigo abre com %d vitórias: %d/%d" % [
		ApiClient.danger.wins_to_open(), ApiClient.danger.wins_for(stage_id), ApiClient.danger.wins_to_open()]
	var label := PixelUI.make_label(text, 13, PixelUI.MUTED_TEXT, false)
	label.name = "DangerProgress"
	return label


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
		_danger_choice[stage_id] = (_danger_for(stage_id) + 1) % (ApiClient.danger.unlocked_for(stage_id) + 1)
		btn.text = danger_label(_danger_for(stage_id))
	)
	return btn


func _go_button(stage: Dictionary) -> Button:
	var available := StageRegistry.is_available(stage)
	var strong_enough := _is_strong_enough(stage)
	var btn := Button.new()
	btn.name = "Go"
	btn.custom_minimum_size = Vector2(96, 44)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rested := ApiClient.stamina.has_enough(StaminaApi.STAGE)
	btn.disabled = not (available and strong_enough and rested)
	if not available:
		btn.text = "Em breve"
	elif not strong_enough:
		btn.text = "Nível %d" % int(stage.get("level", 1))
	elif not rested:
		btn.text = "Sem stamina"
	else:
		btn.text = "Escolher"
	FantasySkin.apply_button(btn, "navy" if btn.disabled else "green", 14 if btn.disabled else 16)
	return btn


## The character hunts there alone, at normal danger, while the player is away.
func _offline_button() -> Button:
	var btn := Button.new()
	btn.name = "GoOffline"
	btn.disabled = not ApiClient.unlocks.is_unlocked(UnlocksApi.OFFLINE_HUNT)
	btn.text = "Offline: nível %d" % ApiClient.unlocks.level_for(UnlocksApi.OFFLINE_HUNT) if btn.disabled else "Caçar offline"
	btn.custom_minimum_size = Vector2(96, 38)
	FantasySkin.apply_button(btn, "navy", 13)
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
	return "Perigo %d: vida dos monstros +%d%%, dano +%d%%, experiência +%d%%" % [
		level,
		roundi(float(ApiClient.danger.rules.get("monsterHealthPerLevel", 0.3)) * 100.0 * level),
		roundi(float(ApiClient.danger.rules.get("monsterDamagePerLevel", 0.15)) * 100.0 * level),
		roundi(float(ApiClient.danger.rules.get("experiencePerLevel", 0.25)) * 100.0 * level),
	]

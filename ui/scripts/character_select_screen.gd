extends Control

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const HUB_SCENE := "res://world/town/hub_world.tscn"
const LOGIN_SCENE := "res://ui/scenes/LoginScreen.tscn"
const CharacterForm = preload("res://ui/scripts/character_form.gd")

signal character_selected(character_data: Dictionary)
signal close_pressed

@export var background_art: Texture2D
@export var character_portrait: Texture2D
@export var pixel_font: Font
@export var panel_frame_art: Texture2D

var characters: Array[Dictionary] = []
var _selected_index := -1
var _modal: PanelContainer
var _character_grid: GridContainer
var _confirm_button: Button
var _back_button: Button
var _create_button: Button
var _card_panels: Array[PanelContainer] = []
var _last_clicked_index := -1
var _last_click_time_msec := 0
var _create_overlay: Control
var _create_form
var _create_confirm: Button
var _empty_label: Label


func _ready() -> void:
	var safe_area := PixelUI.prepare_screen(self, background_art, pixel_font)
	_build_modal(safe_area)
	resized.connect(_update_responsive_layout)
	call_deferred("_update_responsive_layout")
	if not ApiClient.is_logged_in():
		# The game only plays through the server, so without a session the
		# player goes back to sign in.
		get_tree().change_scene_to_file.call_deferred(LOGIN_SCENE)
		return
	_load_server_characters()


func set_characters(new_characters: Array[Dictionary]) -> void:
	characters = new_characters.duplicate(true)
	if not is_inside_tree() or _character_grid == null:
		return
	_rebuild_character_list()


func _build_modal(safe_area: MarginContainer) -> void:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe_area.add_child(center)

	_modal = PixelUI.make_panel(
		PixelUI.PEACH,
		Vector2(300.0, 360.0),
		PixelUI.INK,
		panel_frame_art
	)
	_modal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(_modal)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	_modal.add_child(content)

	_build_title(content)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(0.25, 0.15, 0.19, 0.25)
	content.add_child(divider)
	_build_list(content)
	_build_footer(content)


func _build_title(content: VBoxContainer) -> void:
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	content.add_child(title_row)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	title_row.add_child(title_box)
	title_box.add_child(PixelUI.make_label("Selecione o personagem", 22, PixelUI.INK, false))
	title_box.add_child(PixelUI.make_label("Toque para escolher e clique em Jogar", 13, PixelUI.MUTED_TEXT, false))
	var close_button := PixelUI.make_button("X", Vector2(40, 40))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(_close)
	title_row.add_child(close_button)


## The characters, with the message for when there are none above them.
func _build_list(content: VBoxContainer) -> void:
	_empty_label = PixelUI.make_label("", 14, PixelUI.GOLD, false)
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.visible = false
	content.add_child(_empty_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_character_grid = GridContainer.new()
	_character_grid.columns = 1
	_character_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_character_grid.add_theme_constant_override("h_separation", 10)
	_character_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_character_grid)


func _build_footer(content: VBoxContainer) -> void:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	content.add_child(footer)
	_back_button = PixelUI.make_button("Voltar", Vector2(100, 48))
	_back_button.pressed.connect(_close)
	footer.add_child(_back_button)
	_create_button = PixelUI.make_button("+ Criar", Vector2(100, 48), true)
	_create_button.pressed.connect(_create_character)
	footer.add_child(_create_button)
	_confirm_button = PixelUI.make_button("Jogar", Vector2(120, 48), true)
	_confirm_button.disabled = true
	_confirm_button.pressed.connect(_confirm_selection)
	footer.add_child(_confirm_button)


func _update_responsive_layout() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	if _modal != null:
		var modal_w := clampf(vp.x - 28.0, 270.0, 740.0)
		var modal_h := clampf(vp.y - 36.0, 320.0, 820.0)
		_modal.custom_minimum_size = Vector2(modal_w, modal_h)
	if _character_grid != null:
		_character_grid.columns = 2 if vp.x >= 680.0 else 1


func _rebuild_character_list() -> void:
	for child in _character_grid.get_children():
		child.queue_free()
	_card_panels.clear()

	if characters.is_empty():
		_selected_index = -1
		_update_footer()
		return
	if _selected_index >= characters.size() or _selected_index < 0:
		_selected_index = 0

	for index in range(characters.size()):
		_character_grid.add_child(_character_card(characters[index], index))

	_refresh_card_styles()
	_update_footer()


func _character_card(data: Dictionary, index: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(_on_card_gui_input.bind(index))
	_card_panels.append(card)

	var card_content := HBoxContainer.new()
	card_content.add_theme_constant_override("separation", 10)
	card_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(card_content)
	card_content.add_child(_character_portrait(data))
	card_content.add_child(_character_details(data))
	return card


func _character_portrait(data: Dictionary) -> PanelContainer:
	var icon := character_portrait
	if data.get("icon") is Texture2D:
		icon = data["icon"] as Texture2D

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(60, 60)
	portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("#0E0C0A")
	frame_style.border_color = PixelUI.GOLD_LINE
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(6)
	frame_style.content_margin_left = 4.0
	frame_style.content_margin_top = 4.0
	frame_style.content_margin_right = 4.0
	frame_style.content_margin_bottom = 4.0
	portrait_frame.add_theme_stylebox_override("panel", frame_style)

	if icon != null:
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(48, 48)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.texture = icon
		if data.get("portrait_region") is Rect2:
			var atlas := AtlasTexture.new()
			atlas.atlas = icon
			atlas.region = data["portrait_region"]
			portrait.texture = atlas
		portrait_frame.add_child(portrait)
	else:
		var portrait_fallback := PixelUI.make_label("?", 24, PixelUI.LIGHT_TEXT, true)
		portrait_fallback.custom_minimum_size = Vector2(48, 48)
		portrait_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait_frame.add_child(portrait_fallback)
	return portrait_frame


## A class to choose from (has class_id) or a character of the account.
func _character_details(data: Dictionary) -> VBoxContainer:
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 2)
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if data.has("class_id"):
		var title_lbl := PixelUI.make_label(str(data.get("name", "Aventureiro")), 18, PixelUI.INK)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_child(title_lbl)

		var class_lbl := PixelUI.make_label(
			"Vocação: %s" % str(data.get("vocation", "Aventureiro")),
			14,
			PixelUI.SELECTED
		)
		class_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_child(class_lbl)

		var desc_lbl := PixelUI.make_label(
			str(data.get("description", "Escolha esta classe para iniciar a aventura.")),
			13,
			PixelUI.MUTED_TEXT
		)
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_child(desc_lbl)
	else:
		details.add_child(PixelUI.make_label(
			"%s (Nv. %s)" % [str(data.get("name", "Aventureiro")), str(data.get("level", 1))],
			17,
			PixelUI.INK
		))
		details.add_child(PixelUI.make_label("Mundo: %s" % str(data.get("world", "Tenebra")), 13, PixelUI.MUTED_TEXT))
		details.add_child(PixelUI.make_label("Vocação: %s" % str(data.get("vocation", "Paladin")), 13, PixelUI.SELECTED))
	return details


func _on_card_gui_input(event: InputEvent, index: int) -> void:
	var pressed := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
	if not pressed:
		return

	var now := Time.get_ticks_msec()
	var is_double_tap := (_last_clicked_index == index and (now - _last_click_time_msec) <= 450)
	_last_clicked_index = index
	_last_click_time_msec = now

	_select_character(index)
	if is_double_tap:
		_confirm_selection()


func _select_character(index: int) -> void:
	_selected_index = index
	_refresh_card_styles()
	_update_footer()


func _refresh_card_styles() -> void:
	for index in range(_card_panels.size()):
		var is_selected := index == _selected_index
		var fill := Color("#4A3618") if is_selected else PixelUI.PEACH_CARD
		var border := PixelUI.GOLD if is_selected else Color("#A8843E")
		_card_panels[index].add_theme_stylebox_override("panel", _card_style(fill, border, 4 if is_selected else 2))


func _update_footer() -> void:
	var has_selection := _selected_index >= 0 and _selected_index < characters.size()
	_confirm_button.disabled = not has_selection


## Reads this account's characters from the server.
func _load_server_characters() -> void:
	_empty_label.visible = true
	_empty_label.text = "Carregando seus personagens..."
	var listed: Dictionary = await ApiClient.list_players()
	if not listed.get("ok", false):
		_empty_label.text = "Não foi possível falar com o servidor. Volte e tente de novo."
		set_characters([])
		return
	var servers := {}
	var worlds: Dictionary = await ApiClient.list_servers()
	if worlds.get("ok", false):
		for w in worlds.data.get("items", []):
			servers[_num(w.get("id"))] = str(w.get("name", ""))
	var portraits := {}
	for entry in _available_player_classes():
		portraits[entry["class_id"]] = entry
	var found: Array[Dictionary] = []
	for p in listed.data.get("items", []):
		var class_id: String = await ApiClient.class_for_player(p)
		var look: Dictionary = portraits.get(class_id, {})
		found.append({
			"player": p,
			"class_id": class_id,
			"name": str(p.get("name", "Personagem")),
			"vocation": str(look.get("vocation", class_id.capitalize())),
			"description": str(look.get("description", "")),
			"icon": look.get("icon"),
			"portrait_region": look.get("portrait_region", Rect2()),
			"level": maxi(1, _num(p.get("level"))),
			"world": servers.get(_num(p.get("serverId")), "Tenebra"),
		})
	_empty_label.visible = found.is_empty()
	_empty_label.text = "Você ainda não tem personagens. Toque em + Criar."
	set_characters(found)


## Loads the chosen character's save from the server and enters the town.
func _confirm_selection() -> void:
	if _selected_index < 0 or _selected_index >= characters.size():
		return
	var selected := characters[_selected_index]
	var class_id := str(selected.get("class_id", "knight"))
	if not ClassManager.PLAYER_CLASSES.has(class_id):
		push_error("Unknown player class selected: %s" % class_id)
		return
	_confirm_button.disabled = true
	PixelUI.show_toast(self, "Carregando personagem do servidor...", PixelUI.PEACH)
	ApiClient.select_player(selected.get("player", {}))
	ClassManager.set_class(class_id)
	var synced: Dictionary = await ApiClient.sync_active_player(class_id)
	if not synced.get("ok", false):
		_confirm_button.disabled = false
		PixelUI.show_toast(self, "Não foi possível carregar o personagem: %s" % str(synced.get("error", "")), PixelUI.TERRACOTTA)
		return
	SaveManager.set_player_name(str(selected.get("name", "")))
	var summary := selected.duplicate()
	summary.erase("icon")
	character_selected.emit(summary)
	get_tree().root.set_meta("selected_character", summary)
	get_tree().change_scene_to_file(HUB_SCENE)


## Opens a panel, in the game's style, to create another character.
func _create_character() -> void:
	if _create_overlay != null:
		return
	_create_overlay = Control.new()
	_create_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_create_overlay)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_create_overlay.add_child(shade)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_create_overlay.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var vp := get_viewport_rect().size
	var panel := PixelUI.make_panel(PixelUI.PEACH, Vector2(clampf(vp.x - 28.0, 260.0, 440.0), 0), PixelUI.INK, panel_frame_art)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(PixelUI.make_label("Novo personagem", 22, PixelUI.GOLD, true))
	_create_form = CharacterForm.new()
	box.add_child(_create_form)
	_create_form.load_worlds()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var cancel := PixelUI.make_button("Cancelar", Vector2(0, 46))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_close_create)
	row.add_child(cancel)
	_create_confirm = PixelUI.make_button("Criar", Vector2(0, 46), true)
	_create_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_create_confirm.pressed.connect(_submit_create)
	row.add_child(_create_confirm)
	center.custom_minimum_size = vp


func _submit_create() -> void:
	var problem: String = _create_form.problem()
	if not problem.is_empty():
		PixelUI.show_toast(self, problem, PixelUI.TERRACOTTA)
		return
	_create_confirm.disabled = true
	var created: Dictionary = await ApiClient.create_player(
		_create_form.character_name(), _create_form.selected_class, _create_form.server_id())
	_create_confirm.disabled = false
	if not created.get("ok", false):
		var message := str(created.get("error", ""))
		if int(created.get("status", 0)) == 409:
			message = "Esse nome de personagem já está em uso."
		elif int(created.get("status", 0)) == 0:
			message = "Não foi possível falar com o servidor."
		PixelUI.show_toast(self, message, PixelUI.TERRACOTTA)
		return
	_close_create()
	PixelUI.show_toast(self, "Personagem criado!", PixelUI.GREEN)
	await _load_server_characters()
	for i in characters.size():
		if _num(characters[i].get("player", {}).get("id")) == _num(created.data.get("id")):
			_select_character(i)


## A number from the server, or 0 when it sent none.
func _num(value: Variant) -> int:
	return int(value) if value is int or value is float else 0


func _close_create() -> void:
	if _create_overlay != null:
		_create_overlay.queue_free()
	_create_overlay = null
	_create_form = null


func _close() -> void:
	ApiClient.logout()
	close_pressed.emit()
	get_tree().change_scene_to_file("res://ui/scenes/LoginScreen.tscn")


func _card_style(fill: Color, outline: Color, border_width: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_top = 8.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 8.0
	return style


func _available_player_classes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for class_id in ClassManager.PLAYER_CLASSES:
		var player_class := load(ClassManager.PLAYER_CLASSES[class_id]) as PlayerClass
		if player_class == null:
			push_error("Could not load player class: %s" % class_id)
			continue
		if not _class_has_attack_animation(player_class):
			push_warning("Skipping player class without an attack animation: %s" % class_id)
			continue
		var texture := load(player_class.texture_path) as Texture2D
		var portrait_region := player_class.texture_region
		if class_id == "soldier":
			portrait_region = Rect2(34, 30, 32, 40)
		elif portrait_region.size == Vector2.ZERO and texture != null:
			portrait_region = Rect2(Vector2.ZERO, texture.get_size())
		result.append({
			"class_id": class_id,
			"name": player_class.title,
			"vocation": player_class.title,
			"description": player_class.description,
			"icon": texture,
			"portrait_region": portrait_region,
			"level": SaveManager.get_class_stat(class_id, "level", 1),
			"world": "Tenebra",
		})
	return result


func _class_has_attack_animation(player_class: PlayerClass) -> bool:
	if player_class == null:
		return false
	if not player_class.sprite_frames_path.is_empty():
		var frames := load(player_class.sprite_frames_path) as SpriteFrames
		if frames != null:
			for animation_name in frames.get_animation_names():
				if str(animation_name).begins_with("attack"):
					return true
	return not player_class.attack_texture_path.is_empty() and ResourceLoader.exists(player_class.attack_texture_path)

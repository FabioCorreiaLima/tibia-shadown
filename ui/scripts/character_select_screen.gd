extends Control

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const HUB_SCENE := "res://world/town/hub_world.tscn"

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


func _ready() -> void:
	var safe_area := PixelUI.prepare_screen(self, background_art, pixel_font)
	_build_modal(safe_area)
	resized.connect(_update_responsive_layout)
	call_deferred("_update_responsive_layout")
	if characters.is_empty():
		set_characters(_available_player_classes())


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

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	content.add_child(title_row)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	title_row.add_child(title_box)

	var title := PixelUI.make_label("Selecione o personagem", 22, PixelUI.INK, false)
	title_box.add_child(title)
	title_box.add_child(PixelUI.make_label("Toque para escolher e clique em Jogar", 13, PixelUI.MUTED_TEXT, false))

	var close_button := PixelUI.make_button("X", Vector2(40, 40))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(_close)
	title_row.add_child(close_button)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(0.25, 0.15, 0.19, 0.25)
	content.add_child(divider)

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
		var data := characters[index]
		var icon := character_portrait
		if data.get("icon") is Texture2D:
			icon = data["icon"] as Texture2D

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
		card_content.add_child(portrait_frame)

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

		card_content.add_child(details)
		_character_grid.add_child(card)

	_refresh_card_styles()
	_update_footer()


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


func _confirm_selection() -> void:
	if _selected_index < 0 or _selected_index >= characters.size():
		return
	var selected := characters[_selected_index]
	if selected.has("class_id"):
		var class_id := str(selected["class_id"])
		if not ClassManager.PLAYER_CLASSES.has(class_id):
			push_error("Unknown player class selected: %s" % class_id)
			return
		ClassManager.set_class(class_id)
	character_selected.emit(selected)
	get_tree().root.set_meta("selected_character", selected)
	if ApiClient.is_logged_in() and selected.has("class_id"):
		await _connect_character(str(selected["class_id"]))
	get_tree().change_scene_to_file(HUB_SCENE)


## Links the chosen class to a character on the server and loads its save.
func _connect_character(class_id: String) -> void:
	_confirm_button.disabled = true
	PixelUI.show_toast(self, "Carregando personagem do servidor...", PixelUI.PEACH)
	var preferred := SaveManager.get_player_name()
	if preferred.strip_edges().is_empty():
		preferred = str(ApiClient.user.get("name", "Aventureiro"))
	var linked: Dictionary = await ApiClient.ensure_player_for_class(class_id, preferred)
	if linked.get("ok", false):
		var synced: Dictionary = await ApiClient.sync_active_player()
		if not synced.get("ok", false):
			PixelUI.show_toast(self, "Save do servidor indisponível, usando o local.", PixelUI.GOLD)
	else:
		PixelUI.show_toast(self, "Sem personagem no servidor: %s" % str(linked.get("error", "")), PixelUI.GOLD)
	_confirm_button.disabled = false


## Abre seleção de vocação para criar um novo personagem
func _create_character() -> void:
	var vocations := _get_available_vocations()
	if vocations.is_empty():
		PixelUI.show_toast(self, "Nenhuma vocação disponível.", PixelUI.TERRACOTTA)
		return

	# Criar modal de seleção de vocação
	var dialog := ConfirmationDialog.new()
	dialog.title = "Criar Novo Personagem"
	dialog.ok_button_text = "Criar"
	dialog.cancel_button_text = "Cancelar"

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(320, 220)

	var label := PixelUI.make_label("Escolha a vocação:", 16, PixelUI.INK, false)
	vbox.add_child(label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(hbox)

	var selected_id := vocations[0]["id"]

	for v in vocations:
		var btn := PixelUI.make_button(v["title"], Vector2(85, 34))
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var is_first := v["id"] == selected_id
		if is_first:
			btn.add_theme_color_override("font_color", PixelUI.GOLD)
			btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(func(cid: String): selected_id = cid; _update_vocation_buttons(hbox, cid, vocations))
		hbox.add_child(btn)

	dialog.add_child(vbox)

	var confirmed := await dialog.popup_centered().await_confirmed()
	if not confirmed:
		return

	var chosen_id := selected_id

	var preferred := SaveManager.get_player_name()
	if preferred.strip_edges().is_empty():
		preferred = str(ApiClient.user.get("name", "Aventureiro"))

	_confirm_button.disabled = true
	_create_button.disabled = true
	PixelUI.show_toast(self, "Criando personagem %s..." % chosen_id.capitalize(), PixelUI.PEACH)

	var linked: Dictionary = await ApiClient.ensure_player_for_class(chosen_id, preferred)
	if linked.get("ok", false):
		var synced: Dictionary = await ApiClient.sync_active_player()
		# Recarregar lista de personagens
		var listed := await ApiClient.list_players()
		if listed.ok:
			var new_chars: Array[Dictionary] = []
			for p in listed.data.get("items", []):
				new_chars.append({
					"name": p.get("name", "Personagem"),
					"vocation": p.get("vocation", "Aventureiro"),
					"class_id": p.get("vocationId", 0),
					"level": p.get("level", 1),
					"world": "Tenebra",
				})
			set_characters(new_chars)
			PixelUI.show_toast(self, "Personagem criado com sucesso!", PixelUI.GREEN)
		else:
			PixelUI.show_toast(self, "Personagem criado, mas não foi possível listar.", PixelUI.GOLD)
	else:
		PixelUI.show_toast(self, "Erro: %s" % str(linked.get("error", "")), PixelUI.TERRACOTTA)

	_confirm_button.disabled = false
	_create_button.disabled = false

func _update_vocation_buttons(container: Node, selected_id: String, vocations: Array[Dictionary]) -> void:
	for child in container.get_children():
		if child is Button:
			var is_selected := child.text == _vocation_title_for_id(selected_id, vocations)
			child.add_theme_color_override("font_color", PixelUI.GOLD if is_selected else PixelUI.INK)
			child.add_theme_font_size_override("font_size", 16 if is_selected else 14)

func _vocation_title_for_id(class_id: String, vocations: Array[Dictionary]) -> String:
	for v in vocations:
		if v["id"] == class_id:
			return v["title"]
	return class_id.capitalize()

func _get_available_vocations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var class_ids := ["knight", "paladin", "sorcerer", "druid"]
	var titles := ["Knight", "Paladin", "Sorcerer", "Druid"]
	for i in range(class_ids.size()):
		result.append({"id": class_ids[i], "title": titles[i]})
	return result

func _close() -> void:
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

extends Control


const PixelUI = preload("res://scripts/ui/pixel_ui.gd")
const HUB_SCENE := "res://scenes/ui/MainHubScreen.tscn"

signal character_selected(character_data: Dictionary)
signal close_pressed

# Assign the castle background and character portrait sheet in the Inspector.
@export var background_art: Texture2D
@export var character_portrait: Texture2D
@export var pixel_font: Font
@export var panel_frame_art: Texture2D

var characters: Array[Dictionary] = []
var _selected_index := -1
var _character_list: VBoxContainer
var _confirm_button: Button
var _back_button: Button

func _ready() -> void:
	var safe_area := PixelUI.prepare_screen(self, background_art, pixel_font)
	_build_modal(safe_area)
	if characters.is_empty():
		set_characters(_available_player_classes())

func set_characters(new_characters: Array[Dictionary]) -> void:
	characters = new_characters.duplicate(true)
	if not is_inside_tree() or _character_list == null:
		return
	_rebuild_character_list()

func _build_modal(safe_area: MarginContainer) -> void:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe_area.add_child(center)

	var modal_width := minf(480.0, get_viewport_rect().size.x - 32.0)
	var modal_height := minf(820.0, get_viewport_rect().size.y - 56.0)
	var modal := PixelUI.make_panel(
		PixelUI.PEACH,
		Vector2(maxf(modal_width, 280.0), maxf(modal_height, 440.0)),
		PixelUI.INK,
		panel_frame_art
	)
	modal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	modal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(modal)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	modal.add_child(content)
	var title_row := HBoxContainer.new()
	content.add_child(title_row)
	var title := PixelUI.make_label("Selecione o personagem", 24, PixelUI.INK, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := PixelUI.make_button("X", Vector2(56, 56))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.pressed.connect(_close)
	title_row.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_character_list = VBoxContainer.new()
	_character_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_character_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_character_list)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	content.add_child(footer)
	_back_button = PixelUI.make_button("Voltar", Vector2(108, 64))
	_back_button.pressed.connect(_close)
	footer.add_child(_back_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	_confirm_button = PixelUI.make_button("Jogar", Vector2(132, 64), true)
	_confirm_button.disabled = true
	_confirm_button.pressed.connect(_confirm_selection)
	footer.add_child(_confirm_button)

func _rebuild_character_list() -> void:
	for child in _character_list.get_children():
		child.queue_free()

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
		var is_selected: bool = index == _selected_index
		var border_color := Color("#D6A94E") if is_selected else PixelUI.INK
		var card := PixelUI.make_button("", Vector2(0, 82))
		card.add_theme_stylebox_override(
			"hover",
			_card_style(Color("#E2B59D"), border_color)
		)
		card.add_theme_stylebox_override(
			"pressed",
			_card_style(PixelUI.SELECTED, border_color)
		)
		card.add_theme_stylebox_override(
			"normal",
			_card_style(
				PixelUI.SELECTED if is_selected else Color("#D5A08F"),
				border_color
			)
		)
		var card_inset := MarginContainer.new()
		card_inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card_inset.add_theme_constant_override("margin_left", 9)
		card_inset.add_theme_constant_override("margin_top", 6)
		card_inset.add_theme_constant_override("margin_right", 9)
		card_inset.add_theme_constant_override("margin_bottom", 6)
		card_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(card_inset)

		var card_content := HBoxContainer.new()
		card_content.add_theme_constant_override("separation", 8)
		card_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_inset.add_child(card_content)

		var portrait_frame := PanelContainer.new()
		portrait_frame.custom_minimum_size = Vector2(56, 56)
		portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var frame_style := StyleBoxFlat.new()
		frame_style.bg_color = Color("#65464A")
		frame_style.border_color = border_color
		frame_style.set_border_width_all(3)
		frame_style.content_margin_left = 2.0
		frame_style.content_margin_top = 2.0
		frame_style.content_margin_right = 2.0
		frame_style.content_margin_bottom = 2.0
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
			var portrait_fallback := PixelUI.make_label("A", 24, PixelUI.INK, true)
			portrait_fallback.custom_minimum_size = Vector2(48, 48)
			portrait_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
			portrait_frame.add_child(portrait_fallback)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if data.has("class_id"):
			details.add_child(PixelUI.make_label(str(data.get("name", "Aventureiro")), 18, PixelUI.INK))
			details.add_child(PixelUI.make_label(
				"Classe: %s" % str(data.get("vocation", "Aventureiro")),
				14,
				PixelUI.INK
			))
			details.add_child(PixelUI.make_label(
				str(data.get("description", "Escolha esta classe para iniciar a aventura.")),
				13,
				PixelUI.INK
			))
		else:
			details.add_child(PixelUI.make_label(
				"%s (%s)" % [str(data.get("name", "Aventureiro")), str(data.get("level", 1))],
				17,
				PixelUI.INK
			))
			details.add_child(PixelUI.make_label("Mundo: %s" % str(data.get("world", "Tenebra")), 13, PixelUI.INK))
			details.add_child(PixelUI.make_label("Vocação: %s" % str(data.get("vocation", "Paladin")), 13, PixelUI.INK))
		card_content.add_child(details)
		card.pressed.connect(_select_character.bind(index))
		_character_list.add_child(card)
	_update_footer()

func _select_character(index: int) -> void:
	_selected_index = index
	_confirm_selection()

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
	get_tree().change_scene_to_file(HUB_SCENE)

func _close() -> void:
	close_pressed.emit()
	get_tree().change_scene_to_file("res://scenes/ui/LoginScreen.tscn")

func _card_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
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
			"level": 1,
			"world": "Local",
			"vocation": player_class.title,
			"description": player_class.description,
			"icon": texture,
			"portrait_region": portrait_region
		})
	return result

func _class_has_attack_animation(player_class: PlayerClass) -> bool:
	if not player_class.sprite_frames_path.is_empty():
		var frames := load(player_class.sprite_frames_path) as SpriteFrames
		if frames == null:
			push_error("Could not load player animation resource: %s" % player_class.sprite_frames_path)
			return false
		for animation_name in frames.get_animation_names():
			if str(animation_name).begins_with("attack"):
				return true
		return false
	return not player_class.attack_texture_path.is_empty()

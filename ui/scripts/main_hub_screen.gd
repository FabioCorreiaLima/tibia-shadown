extends Control

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const MapCarouselPreviewScript: Script = preload("res://ui/scripts/map_carousel_preview.gd")
const STAGE_OPTIONS: Array[Dictionary] = [
	{
		"title": "Inferno de Lich",
		"description": "Arena clássica com ondas variadas de monstros.",
		"scene": "res://world/arena/main.tscn"
	},
	{
		"title": "Floresta Sombria",
		"description": "Esqueleto, slime, arqueiro e mago do mato, e espírito de fogo.",
		"scene": "res://world/stages/dark_forest.tscn"
	},
	{
		"title": "Ruínas Antigas",
		"description": "Soldado esqueleto, slime sombrio, espírito da terra, fogo e arqueiro.",
		"scene": "res://world/stages/ancient_ruins.tscn"
	},
	{
		"title": "Cavernas Geladas",
		"description": "Slime, espírito, arqueiro e espírito de fogo do gelo; o chefe vem depois.",
		"scene": "res://world/stages/ice_caverns.tscn"
	}
]
const NAV_TABS: Array[String] = ["Personagem", "Mochila", "Batalha", "Defesa", "Itens"]
const LOGO_STAR: Texture2D = preload("res://ui/art/fonts_pack/uı-logos/uı-logos/u229.png")
const LOGO_TROPHY: Texture2D = preload("res://ui/art/fonts_pack/uı-logos/uı-logos/u239.png")
const LOGO_LOCK: Texture2D = preload("res://ui/art/fonts_pack/uı-logos/uı-logos/u244.png")
const LOGO_BELL: Texture2D = preload("res://ui/art/fonts_pack/uı-logos/uı-logos/u250.png")
const LOGO_DISCORD: Texture2D = preload("res://ui/art/fonts_pack/uı-logos/uı-logos/u251.png")
const PROFILE_SCREEN: PackedScene = preload("res://ui/scenes/profile_screen.tscn")
const MISSIONS_SCREEN: PackedScene = preload("res://ui/scenes/missions_screen.tscn")
const SHOP_SCREEN: PackedScene = preload("res://ui/scenes/shop_screen.tscn")
const INVENTORY_SCREEN: PackedScene = preload("res://ui/scenes/inventory_screen.tscn")
const BESTIARY_SCREEN: PackedScene = preload("res://ui/scenes/bestiary_screen.tscn")
const TALENT_SCREEN: PackedScene = preload("res://ui/scenes/talent_screen.tscn")
const CHAT_PANEL: PackedScene = preload("res://ui/scenes/chat_panel.tscn")
const DUAL_SCREEN: PackedScene = preload("res://ui/scenes/dual_screen.tscn")

signal shortcut_pressed(shortcut_name: String)
signal navigation_selected(tab_name: String)
signal hunt_pressed

@export var background_art: Texture2D
@export var avatar_texture: Texture2D
@export var shortcut_icons: Dictionary = {}
@export var pixel_font: Font

var character_data: Dictionary = {
	"name": "Aventureiro",
	"level": 1,
	"world": "Local",
	"vocation": "Aventureiro"
}
var _shell: Control
var _mode_label: Label
var _area_title: Label
var _area_description: Label
var _map_preview: MapCarouselPreview
var _selected_stage_scene := "res://world/arena/main.tscn"
var _mode_buttons: Dictionary = {}
var _nav_buttons: Array[Button] = []
var _rail_boxes: Array[VBoxContainer] = []
var _rail_buttons: Array[Button] = []
var _currency_value_label: Label
var _gems_value_label: Label
var _active_modal: Node = null


func _ready() -> void:
	if get_tree().root.has_meta("selected_character"):
		character_data = get_tree().root.get_meta("selected_character")
	var safe_area := PixelUI.prepare_screen(self, background_art, pixel_font)
	_build_hub(safe_area)
	shortcut_pressed.connect(_on_shortcut_pressed)
	navigation_selected.connect(_on_navigation_selected)
	resized.connect(_update_responsive_layout)
	call_deferred("_update_responsive_layout")


func set_character(data: Dictionary) -> void:
	character_data = data.duplicate(true)
	if is_inside_tree():
		_refresh_header()


func _build_hub(safe_area: MarginContainer) -> void:
	var outer_center := CenterContainer.new()
	outer_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe_area.add_child(outer_center)

	_shell = Control.new()
	_shell.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	outer_center.add_child(_shell)

	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 8)
	_shell.add_child(layout)

	layout.add_child(_build_header())

	var center_scroll := ScrollContainer.new()
	center_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(center_scroll)

	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 8)
	center_scroll.add_child(columns)

	columns.add_child(_build_shortcut_rail(
		["Stats", "Missões", "Mercado", "NPCs", "Chefes", "Premium"],
		["stats", "missions", "market", "npc", "boss", "premium"]
	))

	var main_column := VBoxContainer.new()
	main_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	main_column.add_theme_constant_override("separation", 8)
	columns.add_child(main_column)

	main_column.add_child(_build_area_section())

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	main_column.add_child(modes)
	for mode in ["Caça", "Treino"]:
		var mode_button := PixelUI.make_button(mode, Vector2(0, 42))
		mode_button.add_theme_font_size_override("font_size", 16)
		mode_button.pressed.connect(_select_mode.bind(mode))
		_mode_buttons[mode] = mode_button
		modes.add_child(mode_button)

	var mode_panel := PixelUI.make_dark_panel(Vector2(0, 0))
	main_column.add_child(mode_panel)
	var mode_content := VBoxContainer.new()
	mode_content.add_theme_constant_override("separation", 3)
	mode_content.add_child(PixelUI.make_label("Modo selecionado", 16, PixelUI.GOLD, false))
	_mode_label = PixelUI.make_label(
		"Enfrente ondas de monstros e fortaleça seu personagem.",
		13,
		Color("#E8E2F0"),
		false
	)
	mode_content.add_child(_mode_label)
	mode_panel.add_child(mode_content)

	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 8)
	main_column.add_child(actions_row)

	var challenge := PixelUI.make_button("Desafio", Vector2(0, 46))
	challenge.pressed.connect(func() -> void: shortcut_pressed.emit("Desafio"))
	actions_row.add_child(challenge)

	var hunt := PixelUI.make_button("Iniciar caça", Vector2(0, 54), true)
	hunt.add_theme_font_size_override("font_size", 19)
	hunt.pressed.connect(_start_hunt)
	actions_row.add_child(hunt)

	_select_mode("Caça")

	columns.add_child(_build_shortcut_rail(
		["Correio", "Classif.", "Talentos", "Chat", "Dupla", "Evento"],
		["mail", "rank", "talent", "chat", "events", "event"]
	))

	layout.add_child(_build_bottom_navigation())


func _update_responsive_layout() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return

	var pad_x := clampf(vp.x * 0.06, 20.0, 56.0)
	var pad_y := clampf(vp.y * 0.04, 20.0, 48.0)
	var target_w := clampf(vp.x - pad_x, 290.0, 760.0)
	var target_h := clampf(vp.y - pad_y, 380.0, 960.0)
	if _shell != null:
		_shell.custom_minimum_size = Vector2(target_w, target_h)

	var is_wide := target_w >= 540.0
	var rail_w := 74.0 if is_wide else 58.0
	var rail_btn_h := 56.0 if is_wide else 50.0
	for rail in _rail_boxes:
		rail.custom_minimum_size.x = rail_w
	for btn in _rail_buttons:
		btn.custom_minimum_size = Vector2(rail_w, rail_btn_h)

	if _map_preview != null:
		# taller map in portrait so the hub doesn't leave a gap above the tabs
		var preview_h := clampf(target_h * (0.40 if target_h > target_w * 1.4 else 0.22), 120.0, 400.0)
		_map_preview.custom_minimum_size.y = preview_h


func _build_header() -> Control:
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 6)

	var identity := PixelUI.make_panel(PixelUI.PEACH, Vector2(0, 0))
	header.add_child(identity)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	identity.add_child(row)

	var avatar_frame := PanelContainer.new()
	avatar_frame.custom_minimum_size = Vector2(54, 54)
	avatar_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	avatar_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("#0E0C0A")
	frame_style.border_color = PixelUI.GOLD_LINE
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(6)
	frame_style.content_margin_left = 3.0
	frame_style.content_margin_top = 3.0
	frame_style.content_margin_right = 3.0
	frame_style.content_margin_bottom = 3.0
	avatar_frame.add_theme_stylebox_override("panel", frame_style)
	row.add_child(avatar_frame)

	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(44, 44)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if avatar_texture != null:
		avatar.texture = avatar_texture
	elif character_data.get("icon") is Texture2D:
		var class_texture := character_data["icon"] as Texture2D
		var portrait := AtlasTexture.new()
		portrait.atlas = class_texture
		var selected_region: Rect2 = character_data.get(
			"portrait_region",
			Rect2(Vector2.ZERO, class_texture.get_size())
		)
		portrait.region = selected_region
		avatar.texture = portrait
	else:
		var idle_sheet := load("res://entities/player/sprites/skins/soldier_idle.png") as Texture2D
		var portrait := AtlasTexture.new()
		portrait.atlas = idle_sheet
		portrait.region = Rect2(34, 30, 32, 40)
		avatar.texture = portrait
	avatar_frame.add_child(avatar)

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 2)
	details.add_child(PixelUI.make_label("", 18, Color("#8EE08A")))
	details.add_child(PixelUI.make_label("", 13, PixelUI.MUTED_TEXT))

	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 6)
	var level_label := PixelUI.make_label("", 13, PixelUI.INK)
	level_label.custom_minimum_size.x = 46
	level_row.add_child(level_label)

	var experience := ProgressBar.new()
	experience.custom_minimum_size = Vector2(0, 10)
	experience.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	experience.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	experience.max_value = 100
	experience.value = 15
	experience.show_percentage = false
	PixelUI.style_progress_bar(experience, PixelUI.GREEN)
	level_row.add_child(experience)
	details.add_child(level_row)
	row.add_child(details)

	var change_btn := PixelUI.make_button("Trocar", Vector2(68, 36))
	change_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	change_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	change_btn.add_theme_font_size_override("font_size", 13)
	change_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://ui/scenes/CharacterSelectScreen.tscn")
	)
	row.add_child(change_btn)

	details.set_meta("header_labels", details.get_children())
	_refresh_header_labels(details)

	var resources := HBoxContainer.new()
	resources.add_theme_constant_override("separation", 6)
	var currency := SaveManager.get_meta_upgrade_currency()
	var gems_text := str(ApiClient.gems) if ApiClient.gems >= 0 else "-"
	for resource in [["energy", "25/25"], ["gem", gems_text], ["gold", str(currency)]]:
		var tile := _resource_tile(resource[0], resource[1], resource[0] == "gold")
		resources.add_child(tile)
	# Gems live on the server; ask for the latest count and show it when it comes.
	if not ApiClient.gems_changed.is_connected(_on_gems_changed):
		ApiClient.gems_changed.connect(_on_gems_changed)
	if ApiClient.has_active_player():
		ApiClient.refresh_gems()
	header.add_child(resources)
	return header


func _on_gems_changed(gems: int) -> void:
	if _gems_value_label != null and is_instance_valid(_gems_value_label):
		_gems_value_label.text = str(gems) if gems >= 0 else "-"


func _refresh_header() -> void:
	for node in get_children():
		_refresh_header_in_tree(node)
	if _currency_value_label != null:
		_currency_value_label.text = str(SaveManager.get_meta_upgrade_currency())


func _refresh_header_in_tree(node: Node) -> void:
	if node.has_meta("header_labels"):
		_refresh_header_labels(node)
	for child in node.get_children():
		_refresh_header_in_tree(child)


func _refresh_header_labels(details: VBoxContainer) -> void:
	var labels: Array = details.get_meta("header_labels", [])
	if labels.size() < 3:
		return
	var name_value := str(character_data.get("name", "Aventureiro"))
	var world_value := str(character_data.get("world", "Tenebra"))
	var level_value := str(character_data.get("level", 1))
	labels[0].text = name_value
	labels[1].text = "Mundo: %s" % world_value
	labels[2].get_child(0).text = "Nv. %s" % level_value


func _resource_tile(icon_name: String, value: String, is_gold: bool = false) -> Control:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tile_style := StyleBoxFlat.new()
	tile_style.bg_color = Color("#0E0C0A")
	tile_style.border_color = PixelUI.GOLD_LINE
	tile_style.set_border_width_all(2)
	tile_style.set_corner_radius_all(10)
	tile_style.content_margin_left = 8.0
	tile_style.content_margin_top = 5.0
	tile_style.content_margin_right = 8.0
	tile_style.content_margin_bottom = 5.0
	tile.add_theme_stylebox_override("panel", tile_style)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(_make_pixel_icon(icon_name, Vector2(18, 18)))
	var value_label := PixelUI.make_label(value, 14, PixelUI.LIGHT_TEXT, true)
	value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_gold:
		_currency_value_label = value_label
	if icon_name == "gem":
		_gems_value_label = value_label
	row.add_child(value_label)
	tile.add_child(row)
	return tile


func _build_area_section() -> Control:
	var panel := PixelUI.make_dark_panel()
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 6)
	panel.add_child(section)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	section.add_child(header_row)

	# area name on a red title plaque, like a banner over the map
	var plaque := PanelContainer.new()
	plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plaque.add_theme_stylebox_override("panel", FantasySkin.plaque_style())
	header_row.add_child(plaque)
	_area_title = PixelUI.make_label("", 19, PixelUI.LIGHT_TEXT, true)
	_area_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_area_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	plaque.add_child(_area_title)

	var status_lbl := PixelUI.make_label("Pronto", 13, Color("#9FE0A7"), true)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	header_row.add_child(status_lbl)

	_map_preview = MapCarouselPreviewScript.new() as MapCarouselPreview
	_map_preview.stage_count = STAGE_OPTIONS.size()
	_map_preview.custom_minimum_size = Vector2(0, 156)
	_map_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_preview.stage_changed.connect(_on_stage_selected)
	section.add_child(_map_preview)

	_area_description = PixelUI.make_label("", 13, PixelUI.LIGHT_TEXT, false)
	_area_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	section.add_child(_area_description)

	_map_preview.show_stage(0)
	return panel


func _build_shortcut_rail(names: Array[String], marks: Array[String]) -> VBoxContainer:
	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 58
	rail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rail.add_theme_constant_override("separation", 5)
	_rail_boxes.append(rail)

	for index in range(names.size()):
		var shortcut_name := names[index]
		var icon_name := marks[index]
		var button := PixelUI.make_button("", Vector2(58, 52))
		PixelUI.skin_button(button, "navy")
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.tooltip_text = shortcut_name

		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 2)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)

		var icon_texture: Texture2D
		var configured_icon: Variant = shortcut_icons.get(shortcut_name)
		if configured_icon is Texture2D:
			icon_texture = configured_icon as Texture2D
		else:
			icon_texture = _shortcut_logo(shortcut_name)

		if icon_texture != null:
			var icon := TextureRect.new()
			icon.texture = icon_texture
			icon.custom_minimum_size = Vector2(20, 20)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_child(icon)
		else:
			content.add_child(_make_pixel_icon(icon_name, Vector2(20, 20)))

		var name_label := PixelUI.make_label(shortcut_name, 10, PixelUI.LIGHT_TEXT, true)
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.clip_text = true
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(name_label)

		button.pressed.connect(func() -> void: shortcut_pressed.emit(shortcut_name))
		_rail_buttons.append(button)
		rail.add_child(button)
	return rail


func _shortcut_logo(shortcut_name: String) -> Texture2D:
	match shortcut_name:
		"Stats":
			return LOGO_STAR
		"Classif.":
			return LOGO_TROPHY
		"Premium":
			return LOGO_LOCK
		"Amigos":
			return LOGO_DISCORD
		"Evento":
			return LOGO_BELL
	return null


func _build_bottom_navigation() -> HBoxContainer:
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 5)
	for tab_name in NAV_TABS:
		var button := PixelUI.make_button("", Vector2(0, 56))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = tab_name

		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 2)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)

		content.add_child(_make_pixel_icon(_navigation_icon(tab_name), Vector2(22, 22)))
		var label := PixelUI.make_label(tab_name, 11, PixelUI.LIGHT_TEXT, true)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)

		button.pressed.connect(_select_navigation.bind(tab_name))
		_nav_buttons.append(button)
		navigation.add_child(button)
	_highlight_navigation("Batalha")
	return navigation


func _select_mode(mode: String) -> void:
	for mode_name in _mode_buttons:
		var button: Button = _mode_buttons[mode_name]
		PixelUI.skin_button(button, "gold" if mode_name == mode else "red")
	_mode_label.text = (
		"Enfrente ondas de monstros e fortaleça seu personagem."
		if mode == "Caça"
		else "Pratique seus movimentos antes de voltar à arena."
	)


func _highlight_navigation(tab_name: String) -> void:
	for index in range(_nav_buttons.size()):
		var is_selected: bool = NAV_TABS[index] == tab_name
		PixelUI.skin_button(_nav_buttons[index], "gold" if is_selected else "red")
		# tab labels sit on top of the button art; dark text on the gold tab
		for label in _nav_buttons[index].find_children("*", "Label", true, false):
			(label as Label).add_theme_color_override(
				"font_color", Color("#3A1C06") if is_selected else PixelUI.LIGHT_TEXT
			)
			(label as Label).add_theme_constant_override("outline_size", 0 if is_selected else 3)


func _select_navigation(tab_name: String) -> void:
	_highlight_navigation(tab_name)
	navigation_selected.emit(tab_name)


func _start_hunt() -> void:
	hunt_pressed.emit()
	get_tree().change_scene_to_file(_selected_stage_scene)


func _on_stage_selected(index: int) -> void:
	if index < 0 or index >= STAGE_OPTIONS.size():
		push_error("Selected arena index is out of range: %d" % index)
		return
	var stage: Dictionary = STAGE_OPTIONS[index]
	_selected_stage_scene = str(stage["scene"])
	if _area_title != null:
		_area_title.text = str(stage["title"])
	if _area_description != null:
		_area_description.text = str(stage["description"])


func _make_pixel_icon(icon_name: String, icon_size: Vector2) -> Control:
	return PixelUI.make_pixel_icon(icon_name, icon_size)


func _navigation_icon(tab_name: String) -> String:
	match tab_name:
		"Personagem":
			return "person"
		"Mochila":
			return "bag"
		"Batalha":
			return "battle"
		"Defesa":
			return "shield"
		"Itens":
			return "items"
	return "items"


func _on_shortcut_pressed(shortcut_name: String) -> void:
	match shortcut_name:
		"Stats": _open_modal(PROFILE_SCREEN)
		"Missões": _open_modal(MISSIONS_SCREEN)
		"Mercado": _open_modal(SHOP_SCREEN)
		"Mochila": _open_modal(INVENTORY_SCREEN)
		"Chefes": _open_modal(BESTIARY_SCREEN)
		"Talentos": _open_modal(TALENT_SCREEN)
		"Chat": _open_chat()
		"Dupla": _open_dual()
		_: _show_soon("%s em desenvolvimento" % shortcut_name)


func _on_navigation_selected(tab_name: String) -> void:
	match tab_name:
		"Personagem":
			_open_modal(PROFILE_SCREEN)
		"Mochila":
			_open_modal(INVENTORY_SCREEN)
		"Defesa":
			_open_modal(TALENT_SCREEN)
		"Itens":
			_open_modal(SHOP_SCREEN)


func _close_active_modal() -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
		_active_modal = null
	_refresh_header()


func _open_modal(screen_scene: PackedScene) -> void:
	_close_active_modal()
	var screen := screen_scene.instantiate()
	_active_modal = screen
	if screen.has_signal("back_pressed"):
		screen.back_pressed.connect(_close_active_modal)
	add_child(screen)


func _show_soon(message: String) -> void:
	PixelUI.show_toast(self, message)


func _open_dual() -> void:
	_open_modal(DUAL_SCREEN)


func _open_chat() -> void:
	_close_active_modal()
	var chat := CHAT_PANEL.instantiate()
	_active_modal = chat
	if chat.has_signal("back_pressed"):
		chat.back_pressed.connect(_close_active_modal)
	add_child(chat)

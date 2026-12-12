extends Control

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")
const PixelIconScript: Script = preload("res://scripts/ui/pixel_icon.gd")
const MapCarouselPreviewScript: Script = preload("res://scripts/ui/map_carousel_preview.gd")
const STAGE_OPTIONS: Array[Dictionary] = [
	{
		"title": "Inferno de Lich",
		"description": "Arena clássica com ondas variadas de monstros.",
		"scene": "res://scenes/main/main.tscn"
	},
	{
		"title": "Floresta Sombria",
		"description": "Esqueleto, slime, arqueiro e mago do mato, e espírito de fogo.",
		"scene": "res://scenes/stages/dark_forest.tscn"
	},
	{
		"title": "Ruínas Antigas",
		"description": "Soldado esqueleto, slime sombrio, espírito da terra, fogo e arqueiro.",
		"scene": "res://scenes/stages/ancient_ruins.tscn"
	},
	{
		"title": "Cavernas Geladas",
		"description": "Slime, espírito, arqueiro e espírito de fogo do gelo; o chefe vem depois.",
		"scene": "res://scenes/stages/ice_caverns.tscn"
	}
]
const NAV_TABS: Array[String] = ["Personagem", "Mochila", "Batalha", "Defesa", "Itens"]
const LOGO_STAR: Texture2D = preload("res://assets/image/uı-fonts/uı-logos/uı-logos/u229.png")
const LOGO_TROPHY: Texture2D = preload("res://assets/image/uı-fonts/uı-logos/uı-logos/u239.png")
const LOGO_LOCK: Texture2D = preload("res://assets/image/uı-fonts/uı-logos/uı-logos/u244.png")
const LOGO_BELL: Texture2D = preload("res://assets/image/uı-fonts/uı-logos/uı-logos/u250.png")
const LOGO_DISCORD: Texture2D = preload("res://assets/image/uı-fonts/uı-logos/uı-logos/u251.png")
const PROFILE_SCREEN: PackedScene = preload("res://scenes/ui/profile_screen.tscn")
const MISSIONS_SCREEN: PackedScene = preload("res://scenes/ui/missions_screen.tscn")
const SHOP_SCREEN: PackedScene = preload("res://scenes/ui/shop_screen.tscn")
const INVENTORY_SCREEN: PackedScene = preload("res://scenes/ui/inventory_screen.tscn")
const BESTIARY_SCREEN: PackedScene = preload("res://scenes/ui/bestiary_screen.tscn")
const TALENT_SCREEN: PackedScene = preload("res://scenes/ui/talent_screen.tscn")
const CHAT_PANEL: PackedScene = preload("res://scenes/ui/chat_panel.tscn")
const DUAL_SCREEN: PackedScene = preload("res://scenes/ui/dual_screen.tscn")

signal shortcut_pressed(shortcut_name: String)
signal navigation_selected(tab_name: String)
signal hunt_pressed

# Connect the final portrait, map preview, and shortcut icon textures in the Inspector.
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
var _mode_label: Label
var _area_title: Label
var _area_description: Label
var _map_preview: MapCarouselPreview
var _selected_stage_scene := "res://scenes/main/main.tscn"
var _mode_buttons: Dictionary = {}
var _nav_buttons: Array[Button] = []

func _ready() -> void:
	if get_tree().root.has_meta("selected_character"):
		character_data = get_tree().root.get_meta("selected_character")
	var safe_area := PixelUI.prepare_screen(self, background_art, pixel_font)
	_build_hub(safe_area)
	shortcut_pressed.connect(_on_shortcut_pressed)
	navigation_selected.connect(_on_navigation_selected)

func set_character(data: Dictionary) -> void:
	character_data = data.duplicate(true)
	if is_inside_tree():
		_refresh_header()

func _build_hub(safe_area: MarginContainer) -> void:
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 4)
	safe_area.add_child(layout)
	layout.add_child(_build_header())

	var center_scroll := ScrollContainer.new()
	center_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(center_scroll)

	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 6)
	center_scroll.add_child(columns)
	columns.add_child(_build_shortcut_rail(
		["Stats", "Missões", "Mercado", "NPCs", "Chefes", "Premium"],
		["stats", "missions", "market", "npc", "boss", "premium"]
	))

	var main_column := VBoxContainer.new()
	main_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.custom_minimum_size.x = 200
	main_column.add_theme_constant_override("separation", 6)
	columns.add_child(main_column)
	main_column.add_child(_build_area_section())

	var challenge := PixelUI.make_button("Desafio", Vector2(0, 46), true)
	challenge.pressed.connect(func() -> void: shortcut_pressed.emit("Desafio"))
	main_column.add_child(challenge)

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	main_column.add_child(modes)
	for mode in ["Caça", "Treino"]:
		var mode_button := PixelUI.make_button(mode, Vector2(0, 48))
		mode_button.add_theme_font_size_override("font_size", 17)
		mode_button.pressed.connect(_select_mode.bind(mode))
		_mode_buttons[mode] = mode_button
		modes.add_child(mode_button)

	var mode_panel := PixelUI.make_dark_panel(Vector2(0, 82))
	main_column.add_child(mode_panel)
	var mode_content := VBoxContainer.new()
	mode_content.add_child(PixelUI.make_label("Modo de caça", 18, PixelUI.PEACH, true))
	_mode_label = PixelUI.make_label(
		"Enfrente ondas de monstros e fortaleça seu personagem.",
		15,
		Color("#F5E9E0"),
		true
	)
	mode_content.add_child(_mode_label)
	mode_panel.add_child(mode_content)

	var hunt := PixelUI.make_button("Iniciar caça", Vector2(0, 54), true)
	hunt.add_theme_font_size_override("font_size", 18)
	hunt.pressed.connect(_start_hunt)
	main_column.add_child(hunt)
	_select_mode("Caça")

	columns.add_child(_build_shortcut_rail(
		["Correio", "Classif.", "Talentos", "Chat", "Evento"],
		["mail", "rank", "talent", "chat", "event"]
	))
	layout.add_child(_build_bottom_navigation())

func _build_header() -> Control:
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	var identity := PixelUI.make_panel(PixelUI.PEACH, Vector2(0, 64))
	header.add_child(identity)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	identity.add_child(row)

	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(50, 50)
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
		var idle_sheet := load("res://assets/player/skins/soldier_idle.png") as Texture2D
		var portrait := AtlasTexture.new()
		portrait.atlas = idle_sheet
		portrait.region = Rect2(34, 30, 32, 40)
		avatar.texture = portrait
	row.add_child(avatar)

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(PixelUI.make_label("", 19, Color("#34764C")))
	details.add_child(PixelUI.make_label("", 15))
	var level_row := HBoxContainer.new()
	var level_label := PixelUI.make_label("", 14)
	level_label.custom_minimum_size.x = 52
	level_row.add_child(level_label)
	var experience := ProgressBar.new()
	experience.custom_minimum_size = Vector2(0, 8)
	experience.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	experience.max_value = 100
	experience.value = 0
	experience.show_percentage = false
	level_row.add_child(experience)
	details.add_child(level_row)
	row.add_child(details)
	# Populate after the row is complete so the name, world, and level stay aligned.
	details.set_meta("header_labels", details.get_children())
	_refresh_header_labels(details)

	var resources := HBoxContainer.new()
	resources.add_theme_constant_override("separation", 4)
	var currency := 0
	if SaveManager.save_data.has("player") and SaveManager.save_data["player"].has("meta_upgrade_currency"):
		currency = SaveManager.save_data["player"]["meta_upgrade_currency"]
	for resource in [["energy", "0/25"], ["gem", "0"], ["gold", str(currency)]]:
		resources.add_child(_resource_tile(resource[0], resource[1]))
	header.add_child(resources)
	return header

func _refresh_header() -> void:
	for node in get_children():
		_refresh_header_in_tree(node)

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
	labels[1].text = world_value
	labels[2].get_child(0).text = "Nv. %s" % level_value

func _resource_tile(icon_name: String, value: String) -> Control:
	var tile := PixelUI.make_panel(Color("#614B55"), Vector2(0, 42), PixelUI.INK)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tile_style := StyleBoxFlat.new()
	tile_style.bg_color = Color("#614B55")
	tile_style.border_color = PixelUI.INK
	tile_style.set_border_width_all(2)
	tile_style.content_margin_left = 4.0
	tile_style.content_margin_top = 3.0
	tile_style.content_margin_right = 4.0
	tile_style.content_margin_bottom = 3.0
	tile.add_theme_stylebox_override("panel", tile_style)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	var icon := _make_pixel_icon(icon_name, Vector2(20, 20))
	row.add_child(icon)
	var value_label := PixelUI.make_label(value, 13, Color("#FFF0D7"), true)
	value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(value_label)
	tile.add_child(row)
	return tile

func _build_area_section() -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 2)
	_area_title = PixelUI.make_label("", 23, PixelUI.PEACH, true)
	section.add_child(_area_title)
	section.add_child(PixelUI.make_label("Pronto para jogar", 15, Color("#9FE0A7"), true))

	_map_preview = MapCarouselPreviewScript.new() as MapCarouselPreview
	_map_preview.stage_count = STAGE_OPTIONS.size()
	_map_preview.custom_minimum_size = Vector2(0, 156)
	_map_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_preview.stage_changed.connect(_on_stage_selected)
	section.add_child(_map_preview)
	_area_description = PixelUI.make_label("", 13, Color("#FFF0D7"), true)
	_area_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	section.add_child(_area_description)
	_map_preview.show_stage(0)
	return section

func _build_shortcut_rail(names: Array[String], marks: Array[String]) -> VBoxContainer:
	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 56
	rail.add_theme_constant_override("separation", 3)
	for index in range(names.size()):
		var shortcut_name := names[index]
		var icon_name := marks[index]
		var button := PixelUI.make_button("", Vector2(56, 56))
		button.tooltip_text = shortcut_name
		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.add_theme_constant_override("separation", 1)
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
			icon.custom_minimum_size = Vector2(22, 22)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_child(icon)
		else:
			content.add_child(_make_pixel_icon(icon_name, Vector2(22, 22)))
		var name_label := PixelUI.make_label(shortcut_name, 11, Color("#FFF0D7"), true)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(name_label)
		button.pressed.connect(func() -> void: shortcut_pressed.emit(shortcut_name))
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
		"Talentos":
			return null
		"Chat":
			return null
	return null

func _build_bottom_navigation() -> HBoxContainer:
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 4)
	for tab_name in NAV_TABS:
		var button := PixelUI.make_button("", Vector2(0, 60))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = tab_name
		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.add_theme_constant_override("separation", 0)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)
		content.add_child(_make_pixel_icon(_navigation_icon(tab_name), Vector2(24, 24)))
		var label := PixelUI.make_label(tab_name, 11, Color("#FFF0D7"), true)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)
		button.pressed.connect(_select_navigation.bind(tab_name))
		_nav_buttons.append(button)
		navigation.add_child(button)
	_select_navigation("Batalha")
	return navigation

func _select_mode(mode: String) -> void:
	for mode_name in _mode_buttons:
		var button: Button = _mode_buttons[mode_name]
		var fill := PixelUI.SELECTED if mode_name == mode else PixelUI.TERRACOTTA
		button.add_theme_stylebox_override("normal", PixelUI._button_style(fill, PixelUI.INK))
	_mode_label.text = (
		"Enfrente ondas de monstros e fortaleça seu personagem."
		if mode == "Caça"
		else "Pratique seus movimentos antes de voltar à arena."
	)

func _select_navigation(tab_name: String) -> void:
	navigation_selected.emit(tab_name)
	for index in range(_nav_buttons.size()):
		var is_selected: bool = NAV_TABS[index] == tab_name
		var fill := Color("#F4C33D") if is_selected else PixelUI.TERRACOTTA
		var outline := Color("#6F481C") if is_selected else PixelUI.INK
		_nav_buttons[index].add_theme_stylebox_override(
			"normal",
			PixelUI._button_style(fill, outline)
		)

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
	var icon := Control.new()
	icon.set_script(PixelIconScript)
	icon.set("icon_name", icon_name)
	icon.custom_minimum_size = icon_size
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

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
		if tab_name == "Personagem":
			_open_modal(PROFILE_SCREEN)

	func _open_modal(screen_scene: PackedScene) -> void:
		var screen := screen_scene.instantiate()
		screen.back_pressed.connect(func() -> void: screen.queue_free())
		add_child(screen)

	func _show_soon(message: String) -> void:
		var toast := PixelUI.make_label(message, 16, Color.WHITE, true)
		toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		toast.add_theme_constant_override("outline_size", 2)
		toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		toast.offset_top = -120
		add_child(toast)
		var tween := create_tween()
		tween.tween_property(toast, "modulate:a", 0.0, 1.2).set_delay(2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: toast.queue_free())

func _open_dual() -> void:
	var dual := DUAL_SCREEN.instantiate()
	add_child(dual)

	func _open_chat() -> void:
		var chat := CHAT_PANEL.instantiate()
		add_child(chat)

class_name MenuWindow
extends TownWindow
## The town's menu: everything about the character in one place, so the screen
## has one button for all of it. A GM also finds the bans here. To add a line:
## one entry in _entries().

const INVENTORY_SCREEN := preload("res://ui/scenes/inventory_screen.tscn")
const PROFILE_SCREEN := preload("res://ui/scenes/profile_screen.tscn")
const TALENT_SCREEN := preload("res://ui/scenes/talent_screen.tscn")
const OPTIONS_SCREEN := preload("res://ui/scenes/options_menu.tscn")
const CHARACTER_SELECT := "res://ui/scenes/CharacterSelectScreen.tscn"
const COLUMNS := 2
const TILE := Vector2(0, 92)
const PICTURE := 40.0


func open_menu() -> void:
	var shell: Dictionary = _hub.desk.open_modal("Menu", "", Vector2(440, 640))
	var scroll := TouchScroll.new(0, GridContainer.new())
	var grid := scroll.content as GridContainer
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	(shell["body"] as VBoxContainer).add_child(scroll)
	for entry: Array in _entries():
		grid.add_child(_tile(entry[0], entry[1], entry[2], func() -> void:
			shell["close"].call()
			(entry[3] as Callable).call()
		))


## [name of the button, text, picture (ArtIcons), what it opens]
func _entries() -> Array:
	var entries := [
		["BagButton", "Mochila", "trade", _hub.desk.open_screen.bind(INVENTORY_SCREEN)],
		["CharacterButton", "Personagem", "person", _hub.desk.open_screen.bind(PROFILE_SCREEN)],
		["TalentsButton", "Talentos", "talents", _hub.desk.open_screen.bind(TALENT_SCREEN)],
		["SkillsButton", "Treino", "training", _hub.windows.skills.open_skills],
		["QuestsButton", "Missões", "tasks", _hub.windows.quests.open_quests],
		["FriendsButton", TownHud.with_waiting("Amigos", ApiClient.friends.waiting), "guild", _hub.windows.friends.open_friends],
		["ItemsButton", "Itens e filtro", "catalog", _hub.windows.items.open_catalog],
		["VipButton", "VIP", "gem", _hub.windows.vip.open_vip],
		["UpdatesButton", "Novidades", "portal", _hub.windows.updates.open_updates],
		["OptionsButton", "Opções", "options", _hub.desk.open_screen.bind(OPTIONS_SCREEN)],
		["FeedbackButton", "Enviar feedback", "feedback", _hub.desk.open_feedback],
		["SwitchCharacterButton", "Trocar personagem", "switch", ScreenTransition.transition_to_scene.bind(CHARACTER_SELECT)],
	]
	if ApiClient.is_gm():
		entries.append(["BansButton", "Banimentos (GM)", "bans", _hub.windows.bans.open_bans])
	return entries


func _tile(tile_name: String, text: String, picture: String, on_tap: Callable) -> TapCard:
	var tile := TapCard.new()
	tile.name = tile_name
	tile.accessibility_name = text
	tile.custom_minimum_size = TILE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", FantasySkin.card_style())
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(PixelUI.make_icon(ArtIcons.texture(picture), PICTURE))
	column.add_child(PixelUI.make_label(text, 16, PixelUI.LIGHT_TEXT, true))
	tile.add_child(column)
	TapCard.let_taps_through(tile)
	tile.tapped.connect(on_tap)
	return tile
